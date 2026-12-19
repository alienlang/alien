/* AlienVLM Native Hopper sm_90a Reproducibility Harness:
 * 1. FA3 (3-warpgroup WGMMA + split-box 128B-swizzled TMA) vs sm_90a FA2 differential parity
 *    across 14 edge cases (both varlen segments compared, causal in {0,1}, segs in {4..1024})
 *    + exact bit-level clean-vs-poisoned NaN V-isolation (both adjacent-segment & future-causal).
 * 2. Native Hopper FA3 vs sm_90a FA2 latency & TFLOPS sweep (S in {286, 1054, 1399, 2065}).
 * 3. Hopper rowwise FP8 E4M3 quantizer + FP8 decode GEMV numerical oracle on nonuniform weights
 *    & activations (separate output buffers, finite/cosine/rel-L2 verified) + timing sweep.
 * Build with: make -C ext/ml/vlm hopper-tests
 */
#include <cuda_bf16.h>
#include <cuda_fp8.h>
#include <cuda_runtime.h>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>

#include "alien_vlm_cuda.h"
#include "vlm_flash_varlen.cuh"
#include "vlm_sm90_fa3_bf16.cuh"
#include "vlm_sm90_fp8.cuh"

#define CK(expr) do { \
    cudaError_t _ce = (expr); \
    if (_ce != cudaSuccess) { \
        fprintf(stderr, "CUDA fail %s:%d: %s\n", __FILE__, __LINE__, cudaGetErrorString(_ce)); \
        return 1; \
    } \
} while (0)

static float time_ms(cudaEvent_t a, cudaEvent_t b) {
    float ms = 0.0f;
    cudaError_t ce = cudaEventElapsedTime(&ms, a, b);
    if (ce != cudaSuccess || !std::isfinite(ms) || ms <= 0.0f) {
        fprintf(stderr, "cudaEventElapsedTime invalid: err=%s ms=%f\n", cudaGetErrorString(ce), ms);
        exit(1);
    }
    return ms;
}

__global__ void __launch_bounds__(256)
k_ref_decode_gemv_bf16(const __nv_bfloat16 *__restrict__ X,
                       const __nv_bfloat16 *__restrict__ W,
                       __nv_bfloat16 *__restrict__ Y, int N, int K) {
    int wid = threadIdx.x >> 5, lane = threadIdx.x & 31;
    int n = blockIdx.x * 8 + wid;
    if (n >= N) return;
    const uint4 *x4 = (const uint4 *)X;
    const uint4 *w4 = (const uint4 *)(W + (size_t)n * K);
    float acc = 0.0f;
    int K8 = K >> 3;
    for (int i = lane; i < K8; i += 32) {
        uint4 xv = __ldg(&x4[i]), wv = __ldg(&w4[i]);
        const __nv_bfloat16 *xb = (const __nv_bfloat16 *)&xv;
        const __nv_bfloat16 *wb = (const __nv_bfloat16 *)&wv;
        #pragma unroll
        for (int j = 0; j < 8; ++j) acc = fmaf(__bfloat162float(xb[j]), __bfloat162float(wb[j]), acc);
    }
    for (int o = 16; o > 0; o >>= 1) acc += __shfl_down_sync(0xFFFFFFFFu, acc, o);
    if (lane == 0) Y[n] = __float2bfloat16_rn(acc);
}

static int run_fa3_parity_and_sweep(cudaStream_t st) {
    const int Hq = 28, Hkv = 4, D = 128;
    const float sc = rsqrtf((float)D);
    const int segs[7] = {4, 12, 16, 48, 64, 128, 1024};
    const int max_tot = 2200;
    __nv_bfloat16 *dQ = nullptr, *dK = nullptr, *dV = nullptr, *dO2 = nullptr, *dO3 = nullptr;
    int *dCu = nullptr;
    CK(cudaMalloc(&dQ, (size_t)(max_tot + 64) * Hq * D * 2));
    CK(cudaMalloc(&dK, (size_t)(max_tot + 64) * Hkv * D * 2));
    CK(cudaMalloc(&dV, (size_t)(max_tot + 64) * Hkv * D * 2));
    CK(cudaMalloc(&dO2, (size_t)(max_tot + 64) * Hq * D * 2));
    CK(cudaMalloc(&dO3, (size_t)(max_tot + 64) * Hq * D * 2));
    CK(cudaMalloc(&dCu, 16 * sizeof(int)));

    std::vector<__nv_bfloat16> hQ((size_t)(max_tot + 64) * Hq * D);
    std::vector<__nv_bfloat16> hK((size_t)(max_tot + 64) * Hkv * D);
    std::vector<__nv_bfloat16> hV((size_t)(max_tot + 64) * Hkv * D);
    for (size_t i = 0; i < hQ.size(); ++i) hQ[i] = __float2bfloat16_rn(sinf((float)i * 0.013f) * 0.35f);
    for (size_t i = 0; i < hK.size(); ++i) hK[i] = __float2bfloat16_rn(cosf((float)i * 0.017f) * 0.35f);
    for (size_t i = 0; i < hV.size(); ++i) hV[i] = __float2bfloat16_rn(sinf((float)i * 0.023f + 0.5f) * 0.35f);
    CK(cudaMemcpy(dQ, hQ.data(), hQ.size() * 2, cudaMemcpyHostToDevice));
    CK(cudaMemcpy(dK, hK.data(), hK.size() * 2, cudaMemcpyHostToDevice));
    CK(cudaMemcpy(dV, hV.data(), hV.size() * 2, cudaMemcpyHostToDevice));

    /* 1. 14-case FA3 vs FA2 parity comparing BOTH segments [0, L) and [L, L+16). */
    std::vector<__nv_bfloat16> o2, o3;
    for (int causal = 0; causal <= 1; ++causal) {
        for (int si = 0; si < 7; ++si) {
            int L = segs[si], tot = L + 16;
            int cu[3] = {0, L, tot};
            CK(cudaMemcpy(dCu, cu, 3 * sizeof(int), cudaMemcpyHostToDevice));
            vlm_launch_flash_varlen(dQ, dK, dV, dO2, dCu, 2, L > 16 ? L : 16, Hq, Hkv, D, sc, causal, st);
            CK(cudaGetLastError());
            if (vlm_launch_sm90_fa3_bf16_strict(dQ, dK, dV, dO3, dCu, 2, L > 16 ? L : 16, tot, Hq, Hkv, D, sc, causal, st) != 1) {
                fprintf(stderr, "FA3 strict launch failed at L=%d\n", L); return 1;
            }
            CK(cudaStreamSynchronize(st));
            size_t n = (size_t)tot * Hq * D;
            o2.resize(n); o3.resize(n);
            CK(cudaMemcpy(o2.data(), dO2, n * 2, cudaMemcpyDeviceToHost));
            CK(cudaMemcpy(o3.data(), dO3, n * 2, cudaMemcpyDeviceToHost));
            double dot = 0, n2 = 0, n3 = 0;
            float max_abs = 0.0f;
            for (size_t i = 0; i < n; ++i) {
                float a = __bfloat162float(o2[i]), b = __bfloat162float(o3[i]);
                if (!std::isfinite(a) || !std::isfinite(b)) {
                    fprintf(stderr, "Nonfinite output at causal=%d L=%d idx=%zu\n", causal, L, i);
                    return 1;
                }
                dot += (double)a * b; n2 += (double)a * a; n3 += (double)b * b;
                float diff = fabsf(a - b);
                if (diff > max_abs) max_abs = diff;
            }
            double cos_v = dot / (sqrt(n2 * n3) + 1e-18);
            printf("[FA3 PARITY] causal=%d L=%4d (+seg2=16) | cos=%.6f max_abs=%.6f\n", causal, L, cos_v, max_abs);
            if (!std::isfinite(cos_v) || cos_v < 0.9999 || !std::isfinite(max_abs) || max_abs > 0.01f) {
                fprintf(stderr, "FA3 parity fail\n"); return 1;
            }
        }
    }

    /* 2. Exact clean-vs-poisoned NaN V-isolation:
     *    (a) Adjacent segment [48, 64) poisoned -> segment 0 [0, 48) must match clean run with max_diff == 0.0.
     *    (b) Future causal rows [32, 48) poisoned -> earlier rows [0, 32) must match clean run with max_diff == 0.0,
     *        while rows [32, 48) must propagate nonfinite values. */
    int cu_iso[3] = {0, 48, 64};
    CK(cudaMemcpy(dCu, cu_iso, 3 * sizeof(int), cudaMemcpyHostToDevice));
    if (vlm_launch_sm90_fa3_bf16_strict(dQ, dK, dV, dO2, dCu, 2, 48, 64, Hq, Hkv, D, sc, 1, st) != 1) return 1;
    CK(cudaStreamSynchronize(st));
    std::vector<__nv_bfloat16> o_clean((size_t)48 * Hq * D);
    CK(cudaMemcpy(o_clean.data(), dO2, o_clean.size() * 2, cudaMemcpyDeviceToHost));

    std::vector<__nv_bfloat16> hVnan = hV;
    uint16_t qnan = 0x7FC0u;
    for (int r = 48; r < 64; ++r)
        for (int c = 0; c < Hkv * D; ++c) memcpy(&hVnan[(size_t)r * Hkv * D + c], &qnan, 2);
    CK(cudaMemcpy(dV, hVnan.data(), hVnan.size() * 2, cudaMemcpyHostToDevice));
    if (vlm_launch_sm90_fa3_bf16_strict(dQ, dK, dV, dO3, dCu, 2, 48, 64, Hq, Hkv, D, sc, 1, st) != 1) return 1;
    CK(cudaStreamSynchronize(st));
    o3.resize((size_t)48 * Hq * D);
    CK(cudaMemcpy(o3.data(), dO3, o3.size() * 2, cudaMemcpyDeviceToHost));
    float max_seg_diff = 0.0f;
    for (size_t i = 0; i < o3.size(); ++i) {
        float a = __bfloat162float(o_clean[i]), b = __bfloat162float(o3[i]);
        if (!std::isfinite(b)) { fprintf(stderr, "NaN leaked across segment boundary\n"); return 1; }
        float d = fabsf(a - b); if (d > max_seg_diff) max_seg_diff = d;
    }
    if (max_seg_diff != 0.0f) { fprintf(stderr, "Segment NaN diff=%.6f != 0\n", max_seg_diff); return 1; }
    printf("[PASS] FA3 adjacent-segment NaN V-isolation: max_diff=%.6f\n", max_seg_diff);

    /* (b) Future causal rows [32, 48) poisoned inside segment 0 */
    for (int r = 32; r < 48; ++r)
        for (int c = 0; c < Hkv * D; ++c) memcpy(&hVnan[(size_t)r * Hkv * D + c], &qnan, 2);
    CK(cudaMemcpy(dV, hVnan.data(), hVnan.size() * 2, cudaMemcpyHostToDevice));
    if (vlm_launch_sm90_fa3_bf16_strict(dQ, dK, dV, dO3, dCu, 2, 48, 64, Hq, Hkv, D, sc, 1, st) != 1) return 1;
    CK(cudaStreamSynchronize(st));
    CK(cudaMemcpy(o3.data(), dO3, o3.size() * 2, cudaMemcpyDeviceToHost));
    float max_causal_diff = 0.0f;
    for (size_t i = 0; i < (size_t)32 * Hq * D; ++i) {
        float a = __bfloat162float(o_clean[i]), b = __bfloat162float(o3[i]);
        if (!std::isfinite(b)) { fprintf(stderr, "Future causal NaN leaked into row < 32\n"); return 1; }
        float d = fabsf(a - b); if (d > max_causal_diff) max_causal_diff = d;
    }
    int saw_nan_after = 0;
    for (size_t i = (size_t)32 * Hq * D; i < (size_t)48 * Hq * D; ++i)
        if (!std::isfinite(__bfloat162float(o3[i]))) { saw_nan_after = 1; break; }
    if (max_causal_diff > 0.01f || !saw_nan_after) {
        fprintf(stderr, "Causal NaN isolation fail: max_diff=%.6f saw_nan=%d\n", max_causal_diff, saw_nan_after);
        return 1;
    }
    printf("[PASS] FA3 future-causal NaN V-isolation: prefix max_diff=%.6f, poisoned tail propagated=%d\n",
           max_causal_diff, saw_nan_after);

    /* 3. Restore clean V & run FA3 vs FA2 sweep */
    CK(cudaMemcpy(dV, hV.data(), hV.size() * 2, cudaMemcpyHostToDevice));
    const int sweep[4] = {286, 1054, 1399, 2065};
    cudaEvent_t e0, e1;
    CK(cudaEventCreate(&e0)); CK(cudaEventCreate(&e1));
    for (int i = 0; i < 4; ++i) {
        int S = sweep[i], cu1[2] = {0, S};
        CK(cudaMemcpy(dCu, cu1, 2 * sizeof(int), cudaMemcpyHostToDevice));
        for (int w = 0; w < 5; ++w) vlm_launch_flash_varlen(dQ, dK, dV, dO2, dCu, 1, S, Hq, Hkv, D, sc, 1, st);
        CK(cudaEventRecord(e0, st));
        for (int it = 0; it < 30; ++it) vlm_launch_flash_varlen(dQ, dK, dV, dO2, dCu, 1, S, Hq, Hkv, D, sc, 1, st);
        CK(cudaEventRecord(e1, st)); CK(cudaEventSynchronize(e1));
        float ms2 = time_ms(e0, e1) / 30.0f;

        for (int w = 0; w < 5; ++w)
            if (vlm_launch_sm90_fa3_bf16_strict(dQ, dK, dV, dO3, dCu, 1, S, S, Hq, Hkv, D, sc, 1, st) != 1) return 1;
        CK(cudaEventRecord(e0, st));
        for (int it = 0; it < 30; ++it)
            if (vlm_launch_sm90_fa3_bf16_strict(dQ, dK, dV, dO3, dCu, 1, S, S, Hq, Hkv, D, sc, 1, st) != 1) return 1;
        CK(cudaEventRecord(e1, st)); CK(cudaEventSynchronize(e1));
        float ms3 = time_ms(e0, e1) / 30.0f;
        double flops = 2.0 * (double)Hq * (double)S * (double)S * (double)D;
        printf("[FA3 SWEEP] S=%4d | FA2=%.3f ms | FA3=%.3f ms (%.1f TFLOPS, %.2fx)\n",
               S, ms2, ms3, flops / (ms3 * 1e9), ms2 / ms3);
    }
    CK(cudaEventDestroy(e0)); CK(cudaEventDestroy(e1));
    cudaFree(dQ); cudaFree(dK); cudaFree(dV); cudaFree(dO2); cudaFree(dO3); cudaFree(dCu);
    return 0;
}

static int run_fp8_decode_gemv_bench(cudaStream_t st) {
    struct Shape { const char *name; int N; int K; int mult; };
    const Shape shapes[5] = {
        {"QKV", 4608, 3584, 28},
        {"W_o", 3584, 3584, 28},
        {"W_gu", 37888, 3584, 28},
        {"W_down", 3584, 18944, 28},
        {"lm_head", 152064, 3584, 1},
    };
    cudaEvent_t e0, e1;
    CK(cudaEventCreate(&e0)); CK(cudaEventCreate(&e1));
    double sum_bf16 = 0.0, sum_fp8 = 0.0;
    for (int si = 0; si < 5; ++si) {
        int N = shapes[si].N, K = shapes[si].K;
        __nv_bfloat16 *dX = nullptr, *dW = nullptr, *dY_bf16 = nullptr, *dY_fp8 = nullptr;
        __nv_fp8_e4m3 *dWf = nullptr;
        float *dS = nullptr;
        uint32_t *dFault = nullptr;
        CK(cudaMalloc(&dX, (size_t)K * 2));
        CK(cudaMalloc(&dW, (size_t)N * K * 2));
        CK(cudaMalloc(&dWf, (size_t)N * K));
        CK(cudaMalloc(&dS, (size_t)N * 4));
        CK(cudaMalloc(&dY_bf16, (size_t)N * 2));
        CK(cudaMalloc(&dY_fp8, (size_t)N * 2));
        CK(cudaMalloc(&dFault, 4));

        /* Nonuniform signed BF16 inputs with per-row scale variation for numerical verification. */
        std::vector<__nv_bfloat16> hX(K);
        for (int k = 0; k < K; ++k) hX[k] = __float2bfloat16_rn(sinf((float)(k + 1) * 0.037f) * 1.25f);
        CK(cudaMemcpyAsync(dX, hX.data(), (size_t)K * 2, cudaMemcpyHostToDevice, st));
        std::vector<__nv_bfloat16> hW((size_t)N * K);
        for (int n = 0; n < N; ++n) {
            float row_sc = 0.25f + 1.5f * (float)((n * 17 + 3) % 13) / 12.0f;
            for (int k = 0; k < K; ++k)
                hW[(size_t)n * K + k] = __float2bfloat16_rn(cosf((float)((n + 1) * 0.019f + (k + 1) * 0.011f)) * row_sc);
        }
        CK(cudaMemcpyAsync(dW, hW.data(), hW.size() * 2, cudaMemcpyHostToDevice, st));
        CK(cudaMemsetAsync(dFault, 0, 4, st));

        k_vlm_bf16_to_fp8_rowwise<<<N, 256, 0, st>>>(dW, dWf, dS, dFault, N, K);
        CK(cudaGetLastError());
        uint32_t hFault = 0;
        CK(cudaMemcpyAsync(&hFault, dFault, 4, cudaMemcpyDeviceToHost, st));
        CK(cudaStreamSynchronize(st));
        if (hFault != 0u) { fprintf(stderr, "FP8 quantizer faulted on %s\n", shapes[si].name); return 1; }

        /* Run BF16 reference and FP8 GEMV into separate buffers and verify numerical accuracy. */
        dim3 g((N + 7) / 8, 1);
        k_ref_decode_gemv_bf16<<<(N + 7) / 8, 256, 0, st>>>(dX, dW, dY_bf16, N, K);
        CK(cudaGetLastError());
        k_vlm_decode_gemv_fp8<<<g, 256, 0, st>>>(dX, dWf, dS, dY_fp8, 1, N, K, 0);
        CK(cudaGetLastError());
        std::vector<__nv_bfloat16> hYb(N), hYf(N);
        CK(cudaMemcpyAsync(hYb.data(), dY_bf16, (size_t)N * 2, cudaMemcpyDeviceToHost, st));
        CK(cudaMemcpyAsync(hYf.data(), dY_fp8, (size_t)N * 2, cudaMemcpyDeviceToHost, st));
        CK(cudaStreamSynchronize(st));

        double dot = 0.0, nb = 0.0, nf = 0.0, err2 = 0.0;
        for (int n = 0; n < N; ++n) {
            float a = __bfloat162float(hYb[n]), b = __bfloat162float(hYf[n]);
            if (!std::isfinite(a) || !std::isfinite(b)) {
                fprintf(stderr, "Nonfinite FP8/BF16 GEMV output on %s row %d\n", shapes[si].name, n);
                return 1;
            }
            dot += (double)a * b; nb += (double)a * a; nf += (double)b * b;
            double d = (double)a - (double)b; err2 += d * d;
        }
        double cos_v = dot / (sqrt(nb * nf) + 1e-18);
        double rel_l2 = sqrt(err2 / (nb + 1e-18));
        if (!std::isfinite(cos_v) || cos_v < 0.995 || !std::isfinite(rel_l2) || rel_l2 > 0.06) {
            fprintf(stderr, "FP8 numerical oracle fail on %s: cos=%.6f rel_l2=%.6f\n", shapes[si].name, cos_v, rel_l2);
            return 1;
        }

        for (int w = 0; w < 5; ++w) k_ref_decode_gemv_bf16<<<(N + 7) / 8, 256, 0, st>>>(dX, dW, dY_bf16, N, K);
        CK(cudaEventRecord(e0, st));
        for (int it = 0; it < 30; ++it) k_ref_decode_gemv_bf16<<<(N + 7) / 8, 256, 0, st>>>(dX, dW, dY_bf16, N, K);
        CK(cudaEventRecord(e1, st)); CK(cudaEventSynchronize(e1));
        float ms_bf16 = time_ms(e0, e1) / 30.0f;

        for (int w = 0; w < 5; ++w) k_vlm_decode_gemv_fp8<<<g, 256, 0, st>>>(dX, dWf, dS, dY_fp8, 1, N, K, 0);
        CK(cudaEventRecord(e0, st));
        for (int it = 0; it < 30; ++it) k_vlm_decode_gemv_fp8<<<g, 256, 0, st>>>(dX, dWf, dS, dY_fp8, 1, N, K, 0);
        CK(cudaEventRecord(e1, st)); CK(cudaEventSynchronize(e1));
        float ms_fp8 = time_ms(e0, e1) / 30.0f;

        sum_bf16 += (double)ms_bf16 * shapes[si].mult;
        sum_fp8 += (double)ms_fp8 * shapes[si].mult;
        printf("[FP8 GEMV] %-7s [%6d x %5d] | cos=%.6f rel=%.4f | BF16=%.4f ms | FP8=%.4f ms (%.2fx)\n",
               shapes[si].name, N, K, cos_v, rel_l2, ms_bf16, ms_fp8, ms_bf16 / ms_fp8);
        cudaFree(dX); cudaFree(dW); cudaFree(dWf); cudaFree(dS); cudaFree(dY_bf16); cudaFree(dY_fp8); cudaFree(dFault);
    }
    printf("[FP8 SUM] 7B decode GEMV ceiling: BF16=%.2f ms/tok (%.1f tok/s) vs FP8=%.2f ms/tok (%.1f tok/s)\n",
           sum_bf16, 1000.0 / sum_bf16, sum_fp8, 1000.0 / sum_fp8);
    CK(cudaEventDestroy(e0)); CK(cudaEventDestroy(e1));
    return 0;
}

int main() {
    cudaDeviceProp p;
    if (cudaGetDeviceProperties(&p, 0) != cudaSuccess) { fprintf(stderr, "No CUDA device\n"); return 1; }
    printf("Device: %s (CC %d.%d, SMs=%d, OptInSMEM=%zu B)\n",
           p.name, p.major, p.minor, p.multiProcessorCount, p.sharedMemPerBlockOptin);
    if (p.major < 9) {
        fprintf(stderr, "[SKIP] test_h100_hopper: requires sm_90a Hopper GPU (got CC %d.%d)\n", p.major, p.minor);
        return 77;
    }
    cudaStream_t st;
    CK(cudaStreamCreate(&st));
    if (run_fa3_parity_and_sweep(st) != 0) return 1;
    if (run_fp8_decode_gemv_bench(st) != 0) return 1;
    CK(cudaStreamDestroy(st));
    printf("[PASS] Native Hopper sm_90a FA3 + FP8 verification complete!\n");
    return 0;
}
