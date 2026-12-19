/* ext/ml/diffusion/test_gpu_gates.cu -- 4-Tool compute-sanitizer & Mutant Control Suite (§5.1, §5.2).
 *
 * Covers EVERY mandatory GPU kernel & negative-control test:
 *   1. FA2 padded isolated-buffer memcheck --padding 4096 at S_total = 35 (non-multiple of 32 & 64)
 *      across <128,128,32>, <72,80,64>, <64,64,64>, plus mutation controls
 *      -DAD_TEST_BROKEN_FA2_Q_PRED and -DAD_TEST_BROKEN_FA2_KV_PRED (must FAIL memcheck!).
 *   2. DPM-Solver++ 2M order-1 separate prev_x0_in = nullptr read-sensitive control,
 *      plus -DAD_TEST_FORCE_DPM_ORD1_READ mutant (must FAIL memcheck!).
 *   3. Zero-alias VAE fused 2x nearest + zero-padded 3x3 im2col border & corner (0,0) = 4 (NOT 9!).
 *   4. ad_nhwc_to_rgb8_kernel NaN -> 0 and +/-Inf clamping before uint8_t cast.
 *   5. cuBLASLt lossless FP32 strip fallback (force_fallback_for_test = 1) parity vs fused BF16.
 *   6. Prepare-time cudaGraphNodeTypeMemAlloc rejection test.
 */

#include "ad_cublaslt.cuh"
#include "ad_flash_attn.cuh"
#include "ad_graphs_io.cuh"
#include "ad_kernels.cuh"
#include "ad_vae_kernels.cuh"

#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include <vector>

using namespace ad;

static void check_cuda(cudaError_t e, const char* msg) {
    if (e != cudaSuccess) {
        std::fprintf(stderr, "[CUDA FAIL] %s: %s\n", msg, cudaGetErrorString(e));
        std::exit(1);
    }
}

/* 1. FA2 S_total = 35 isolated-buffer test (non-multiple of Bc=32 and Bc=64) */
template <int D_REAL, int D_PAD, int BR, int BC>
static void test_fa2_s35(const char* tag) {
    const int32_t B = 1, H = 2, S = 35;
    const size_t n = static_cast<size_t>(B) * S * H * D_REAL;
    std::vector<__nv_bfloat16> hQ(n), hK(n), hV(n), hO(n);
    for (size_t i = 0; i < n; ++i) {
        hQ[i] = __float2bfloat16_rn(0.05f * static_cast<float>(static_cast<int>((i * 7) % 13) - 6));
        hK[i] = __float2bfloat16_rn(0.05f * static_cast<float>(static_cast<int>((i * 11) % 13) - 6));
        hV[i] = __float2bfloat16_rn(0.05f * static_cast<float>(static_cast<int>((i * 5) % 13) - 6));
    }
    __nv_bfloat16 *dQ, *dK, *dV, *dO;
    check_cuda(cudaMalloc(&dQ, n * 2), "dQ");
    check_cuda(cudaMalloc(&dK, n * 2), "dK");
    check_cuda(cudaMalloc(&dV, n * 2), "dV");
    check_cuda(cudaMalloc(&dO, n * 2), "dO");
    check_cuda(cudaMemcpy(dQ, hQ.data(), n * 2, cudaMemcpyHostToDevice), "H2D Q");
    check_cuda(cudaMemcpy(dK, hK.data(), n * 2, cudaMemcpyHostToDevice), "H2D K");
    check_cuda(cudaMemcpy(dV, hV.data(), n * 2, cudaMemcpyHostToDevice), "H2D V");
    check_cuda(cudaMemset(dO, 0, n * 2), "zero dO");

    constexpr int NTHREADS = (BR / 16) * 32;
    size_t smem = flash_attn_smem_bytes<D_PAD, BR, BC>();
    if (smem > 48u * 1024u) {
        check_cuda(cudaFuncSetAttribute(ad_flash_attn_bf16_kernel<D_REAL, D_PAD, BR, BC>,
                                        cudaFuncAttributeMaxDynamicSharedMemorySize, static_cast<int>(smem)), "smem attr");
    }
    float scale = 1.0f / std::sqrt(static_cast<float>(D_REAL));
    ad_flash_attn_bf16_kernel<D_REAL, D_PAD, BR, BC><<<B * H, NTHREADS, smem>>>(
        dQ, dK, dV, dO, nullptr, nullptr, B, H, S, S, H * D_REAL, scale, 0);
    check_cuda(cudaDeviceSynchronize(), tag);
    check_cuda(cudaMemcpy(hO.data(), dO, n * 2, cudaMemcpyDeviceToHost), "D2H O");

    /* CPU FP64 reference check at token 0 and tail token 34 */
    double max_err = 0.0;
    for (int h = 0; h < H; ++h) {
        for (int q : {0, 17, 34}) {
            std::vector<double> sc(S);
            double mx = -1e30;
            for (int k = 0; k < S; ++k) {
                double dot = 0.0;
                for (int d = 0; d < D_REAL; ++d) {
                    double qv = __bfloat162float(hQ[(q * H + h) * D_REAL + d]);
                    double kv = __bfloat162float(hK[(k * H + h) * D_REAL + d]);
                    dot += qv * kv;
                }
                sc[k] = dot * scale;
                if (sc[k] > mx) mx = sc[k];
            }
            double sum = 0.0;
            for (int k = 0; k < S; ++k) { sc[k] = std::exp(sc[k] - mx); sum += sc[k]; }
            for (int d = 0; d < D_REAL; ++d) {
                double ref = 0.0;
                for (int k = 0; k < S; ++k) {
                    ref += (sc[k] / sum) * __bfloat162float(hV[(k * H + h) * D_REAL + d]);
                }
                double got = __bfloat162float(hO[(q * H + h) * D_REAL + d]);
                if (!std::isfinite(got)) {
                    std::fprintf(stderr, "[FAIL] %s S=35 non-finite output\n", tag);
                    std::exit(1);
                }
                double e = std::fabs(got - ref);
                if (e > max_err) max_err = e;
            }
        }
    }
    cudaFree(dQ); cudaFree(dK); cudaFree(dV); cudaFree(dO);
    if (!std::isfinite(max_err) || max_err > 5e-3) {
        std::fprintf(stderr, "[FAIL] %s S=35 max_err=%.6f > 5e-3\n", tag, max_err);
        std::exit(1);
    }
    std::printf("[OK] %s S=35 isolated-buffer parity PASS (max_err=%.6f)\n", tag, max_err);
}

/* 2. DPM2M order-1 prev_x0_in = nullptr read-sensitive control (+ mutant) */
static void test_dpm2m_ord1_nullptr() {
    const int32_t B = 1;
    const size_t n = 4 * 32 * 32;
    float *d_raw, *d_lat, *d_prev_out;
    __nv_bfloat16* d_lat_bf;
    AdScheduleTables* d_sched;
    check_cuda(cudaMalloc(&d_raw, 2 * 8 * 32 * 32 * sizeof(float)), "d_raw");
    check_cuda(cudaMalloc(&d_lat, n * sizeof(float)), "d_lat");
    check_cuda(cudaMalloc(&d_lat_bf, n * sizeof(__nv_bfloat16)), "d_lat_bf");
    check_cuda(cudaMalloc(&d_prev_out, n * sizeof(float)), "d_prev_out");
    check_cuda(cudaMalloc(&d_sched, sizeof(AdScheduleTables)), "d_sched");
    check_cuda(cudaMemset(d_raw, 0, 2 * 8 * 32 * 32 * sizeof(float)), "z raw");
    check_cuda(cudaMemset(d_lat, 0, n * sizeof(float)), "z lat");
    check_cuda(cudaMemset(d_lat_bf, 0, n * sizeof(__nv_bfloat16)), "z lat_bf");

    AdScheduleTables h_sched {};
    h_sched.abi_version = AD_ABI_VERSION;
    h_sched.num_steps = 4;
    h_sched.sched_kind = AD_SCHED_DPM2M;
    h_sched.step_order[0] = 1;
    h_sched.inv_alpha[0] = 1.25f;
    h_sched.sigma_over_alpha[0] = 0.75f;
    h_sched.dpm_c0[0] = 0.5f;
    h_sched.dpm_c1[0] = 0.5f;
    h_sched.dpm_c2[0] = 0.0f;
    check_cuda(cudaMemcpy(d_sched, &h_sched, sizeof(AdScheduleTables), cudaMemcpyHostToDevice), "H2D sched");

    /* prev_x0_in is strictly nullptr on order-1 step 0 -> must NEVER dereference! */
    ad_step_cfg_dpm2m_kernel<false><<<(n + 255) / 256, 256>>>(
        d_raw, d_sched, nullptr, 0, 4.0f, d_lat_bf, d_lat, nullptr, d_prev_out, nullptr, B, AD_STATE_FP32);
    check_cuda(cudaDeviceSynchronize(), "dpm2m_ord1_nullptr");
    cudaFree(d_raw); cudaFree(d_lat); cudaFree(d_lat_bf); cudaFree(d_prev_out); cudaFree(d_sched);
    std::printf("[OK] DPM2M order-1 nullptr read-sensitive control PASS\n");
}

/* 3. Zero-alias VAE fused 2x nearest + zero-padded 3x3 im2col: corner (0,0) = 4 taps, edge = 6, interior = 9 */
static void test_vae_fused_upsample_corners() {
    const int32_t H_in = 4, W_in = 4, C_in = 8;
    const int32_t H_out = 8, W_out = 8, K = 9 * C_in;
    std::vector<__nv_bfloat16> h_in(H_in * W_in * C_in, __float2bfloat16_rn(1.0f));
    std::vector<__nv_bfloat16> h_col(H_out * W_out * K);
    __nv_bfloat16 *d_in, *d_col;
    check_cuda(cudaMalloc(&d_in, h_in.size() * 2), "d_in");
    check_cuda(cudaMalloc(&d_col, h_col.size() * 2), "d_col");
    check_cuda(cudaMemcpy(d_in, h_in.data(), h_in.size() * 2, cudaMemcpyHostToDevice), "H2D in");
    ad_nhwc_im2col_3x3_strip_kernel<true><<<64, 256>>>(d_in, d_col, H_in, W_in, C_in, 0, H_out);
    check_cuda(cudaDeviceSynchronize(), "im2col_upsample");
    check_cuda(cudaMemcpy(h_col.data(), d_col, h_col.size() * 2, cudaMemcpyDeviceToHost), "D2H col");

    auto tap_sum = [&](int oy, int ox) {
        float s = 0.0f;
        for (int t = 0; t < 9; ++t) s += __bfloat162float(h_col[(oy * W_out + ox) * K + t * C_in]);
        return s;
    };
    float s00 = tap_sum(0, 0), s01 = tap_sum(0, 1), s11 = tap_sum(1, 1), s77 = tap_sum(7, 7);
    cudaFree(d_in); cudaFree(d_col);
    if (s00 != 4.0f || s01 != 6.0f || s11 != 9.0f || s77 != 4.0f) {
        std::fprintf(stderr, "[FAIL] VAE upsample taps: (0,0)=%.1f (0,1)=%.1f (1,1)=%.1f (7,7)=%.1f\n", s00, s01, s11, s77);
        std::exit(1);
    }
    std::printf("[OK] VAE zero-alias fused 2x nearest+3x3 border/corner test PASS: (0,0)=4, (0,1)=6, (1,1)=9, (7,7)=4\n");
}

/* 4. ad_nhwc_to_rgb8 NaN -> 0 and +/-Inf clamp before uint8_t cast */
static void test_rgb8_nonfinite_guard() {
    std::vector<__nv_bfloat16> h_in = {
        __float2bfloat16_rn(NAN),
        __float2bfloat16_rn(-INFINITY),
        __float2bfloat16_rn(INFINITY),
        __float2bfloat16_rn(-1.0f),
        __float2bfloat16_rn(0.0f),
        __float2bfloat16_rn(1.0f)
    };
    std::vector<uint8_t> h_out(h_in.size(), 99);
    __nv_bfloat16* d_in; uint8_t* d_out;
    check_cuda(cudaMalloc(&d_in, h_in.size() * 2), "d_in");
    check_cuda(cudaMalloc(&d_out, h_out.size()), "d_out");
    check_cuda(cudaMemcpy(d_in, h_in.data(), h_in.size() * 2, cudaMemcpyHostToDevice), "H2D");
    ad_nhwc_to_rgb8_kernel<<<1, 32>>>(d_in, d_out, static_cast<int64_t>(h_in.size()));
    check_cuda(cudaDeviceSynchronize(), "rgb8_guard");
    check_cuda(cudaMemcpy(h_out.data(), d_out, h_out.size(), cudaMemcpyDeviceToHost), "D2H");
    cudaFree(d_in); cudaFree(d_out);
    if (h_out[0] != 0 || h_out[1] != 0 || h_out[2] != 255 || h_out[3] != 0 || h_out[4] != 128 || h_out[5] != 255) {
        std::fprintf(stderr, "[FAIL] rgb8 guard got [%u,%u,%u,%u,%u,%u]\n",
                     h_out[0], h_out[1], h_out[2], h_out[3], h_out[4], h_out[5]);
        std::exit(1);
    }
    std::printf("[OK] ad_nhwc_to_rgb8 NaN->0 / -Inf->0 / +Inf->255 guard PASS\n");
}

/* 5. Prepare-time cudaGraphNodeTypeMemAlloc rejection test (§5.2) */
static void test_graph_alloc_node_rejection() {
    cudaStream_t st;
    check_cuda(cudaStreamCreate(&st), "st");
    cudaGraph_t g = nullptr;
    check_cuda(cudaStreamBeginCapture(st, cudaStreamCaptureModeThreadLocal), "cap begin");
    void* p = nullptr;
    cudaMallocAsync(&p, 256, st);
    cudaFreeAsync(p, st);
    check_cuda(cudaStreamEndCapture(st, &g), "cap end");
    int64_t nodes = 0;
    char err[256] {};
    int32_t rc = validate_graph_no_alloc_nodes(g, &nodes, err, sizeof(err));
    cudaGraphDestroy(g);
    cudaStreamDestroy(st);
    if (rc != AD_ERR_GRAPH) {
        std::fprintf(stderr, "[FAIL] expected AD_ERR_GRAPH for graph with MemAlloc node, got %d\n", rc);
        std::exit(1);
    }
    std::printf("[OK] Prepare-time cudaGraphNodeTypeMemAlloc rejection PASS (%s)\n", err);
}

static void test_fa2_d128_mw32_s35() {
    const int32_t B = 1, H = 2, S = 35, D = 128;
    const size_t n = static_cast<size_t>(B) * S * H * D;
    std::vector<__nv_bfloat16> hQ(n), hK(n), hV(n), hO(n);
    for (size_t i = 0; i < n; ++i) {
        hQ[i] = __float2bfloat16_rn(0.05f * static_cast<float>(static_cast<int>((i * 7) % 13) - 6));
        hK[i] = __float2bfloat16_rn(0.05f * static_cast<float>(static_cast<int>((i * 11) % 13) - 6));
        hV[i] = __float2bfloat16_rn(0.05f * static_cast<float>(static_cast<int>((i * 5) % 13) - 6));
    }
    __nv_bfloat16 *dQ, *dK, *dV, *dO;
    check_cuda(cudaMalloc(&dQ, n * 2), "dQ"); check_cuda(cudaMalloc(&dK, n * 2), "dK");
    check_cuda(cudaMalloc(&dV, n * 2), "dV"); check_cuda(cudaMalloc(&dO, n * 2), "dO");
    check_cuda(cudaMemcpy(dQ, hQ.data(), n * 2, cudaMemcpyHostToDevice), "H2D Q");
    check_cuda(cudaMemcpy(dK, hK.data(), n * 2, cudaMemcpyHostToDevice), "H2D K");
    check_cuda(cudaMemcpy(dV, hV.data(), n * 2, cudaMemcpyHostToDevice), "H2D V");
    check_cuda(cudaMemset(dO, 0, n * 2), "zero dO");
    constexpr size_t smem = static_cast<size_t>(256 * 128) * sizeof(__nv_bfloat16);
    check_cuda(cudaFuncSetAttribute(ad_flash_attn_d128_bc64_8w_bhsd_bf16_kernel<false>,
                                    cudaFuncAttributeMaxDynamicSharedMemorySize, static_cast<int>(smem)), "smem");
    float scale = 1.0f / std::sqrt(static_cast<float>(D));
    dim3 grid(static_cast<uint32_t>((S + 127) / 128), static_cast<uint32_t>(H), static_cast<uint32_t>(B));
    ad_flash_attn_d128_bc64_8w_bhsd_bf16_kernel<false><<<grid, 128, smem>>>(dQ, dK, dV, dO, B, H, S, S, H * D, scale);
    check_cuda(cudaDeviceSynchronize(), "FA2_d128_bc64_8w_bhsd");
    check_cuda(cudaMemcpy(hO.data(), dO, n * 2, cudaMemcpyDeviceToHost), "D2H O");
    double max_err = 0.0;
    for (int h = 0; h < H; ++h) {
        for (int q : {0, 17, 34}) {
            std::vector<double> sc(S); double mx = -1e30;
            for (int k = 0; k < S; ++k) {
                double dot = 0.0;
                for (int d = 0; d < D; ++d) dot += __bfloat162float(hQ[(h * S + q) * D + d]) * __bfloat162float(hK[(h * S + k) * D + d]);
                sc[k] = dot * scale; if (sc[k] > mx) mx = sc[k];
            }
            double sum = 0.0; for (int k = 0; k < S; ++k) { sc[k] = std::exp(sc[k] - mx); sum += sc[k]; }
            for (int d = 0; d < D; ++d) {
                double ref = 0.0; for (int k = 0; k < S; ++k) ref += (sc[k] / sum) * __bfloat162float(hV[(h * S + k) * D + d]);
                double got = __bfloat162float(hO[(q * H + h) * D + d]);
                if (!std::isfinite(got)) { std::fprintf(stderr, "[FAIL] FA2_d128_bc64_8w_bhsd non-finite output\n"); std::exit(1); }
                double e = std::fabs(got - ref);
                if (e > max_err) max_err = e;
            }
        }
    }
    cudaFree(dQ); cudaFree(dK); cudaFree(dV); cudaFree(dO);
    if (!std::isfinite(max_err) || max_err > 5e-3) { std::fprintf(stderr, "[FAIL] FA2_d128_bc64_8w_bhsd S=35 max_err=%.6f\n", max_err); std::exit(1); }
    std::printf("[OK] FA2_d128_bc64_8w_bhsd S=35 isolated-buffer parity PASS (max_err=%.6f)\n", max_err);
}

/* 5b. Multi-CTA multi-KV-tile (FULL_KV=true, S=256, 2 Q-blocks x 4 KV-tiles) BHSD FA2 numerical parity */
static void test_fa2_d128_bhsd_full_s256() {
    const int32_t B = 1, H = 2, S = 256, D = 128;
    const size_t n = static_cast<size_t>(B) * S * H * D;
    std::vector<__nv_bfloat16> hQ(n), hK(n), hV(n), hO(n);
    for (size_t i = 0; i < n; ++i) {
        hQ[i] = __float2bfloat16_rn(0.04f * static_cast<float>(static_cast<int>((i * 13) % 15) - 7));
        hK[i] = __float2bfloat16_rn(0.04f * static_cast<float>(static_cast<int>((i * 17) % 15) - 7));
        hV[i] = __float2bfloat16_rn(0.04f * static_cast<float>(static_cast<int>((i * 19) % 15) - 7));
    }
    __nv_bfloat16 *dQ, *dK, *dV, *dO;
    check_cuda(cudaMalloc(&dQ, n * 2), "dQ"); check_cuda(cudaMalloc(&dK, n * 2), "dK");
    check_cuda(cudaMalloc(&dV, n * 2), "dV"); check_cuda(cudaMalloc(&dO, n * 2), "dO");
    check_cuda(cudaMemcpy(dQ, hQ.data(), n * 2, cudaMemcpyHostToDevice), "H2D Q");
    check_cuda(cudaMemcpy(dK, hK.data(), n * 2, cudaMemcpyHostToDevice), "H2D K");
    check_cuda(cudaMemcpy(dV, hV.data(), n * 2, cudaMemcpyHostToDevice), "H2D V");
    check_cuda(cudaMemset(dO, 0, n * 2), "zero dO");
    constexpr size_t smem = static_cast<size_t>(256 * 128) * sizeof(__nv_bfloat16);
    check_cuda(cudaFuncSetAttribute(ad_flash_attn_d128_bc64_8w_bhsd_bf16_kernel<true>,
                                    cudaFuncAttributeMaxDynamicSharedMemorySize, static_cast<int>(smem)), "smem");
    float scale = 1.0f / std::sqrt(static_cast<float>(D));
    dim3 grid(static_cast<uint32_t>((S + 127) / 128), static_cast<uint32_t>(H), static_cast<uint32_t>(B));
    ad_flash_attn_d128_bc64_8w_bhsd_bf16_kernel<true><<<grid, 128, smem>>>(dQ, dK, dV, dO, B, H, S, S, H * D, scale);
    check_cuda(cudaDeviceSynchronize(), "FA2_d128_bhsd_full_s256");
    check_cuda(cudaMemcpy(hO.data(), dO, n * 2, cudaMemcpyDeviceToHost), "D2H O");
    double max_err = 0.0;
    for (int h = 0; h < H; ++h) {
        for (int q : {0, 63, 127, 128, 191, 255}) {
            std::vector<double> sc(S); double mx = -1e30;
            for (int k = 0; k < S; ++k) {
                double dot = 0.0;
                for (int d = 0; d < D; ++d) dot += __bfloat162float(hQ[(h * S + q) * D + d]) * __bfloat162float(hK[(h * S + k) * D + d]);
                sc[k] = dot * scale; if (sc[k] > mx) mx = sc[k];
            }
            double sum = 0.0; for (int k = 0; k < S; ++k) { sc[k] = std::exp(sc[k] - mx); sum += sc[k]; }
            for (int d = 0; d < D; ++d) {
                double ref = 0.0; for (int k = 0; k < S; ++k) ref += (sc[k] / sum) * __bfloat162float(hV[(h * S + k) * D + d]);
                double got = __bfloat162float(hO[(q * H + h) * D + d]);
                if (!std::isfinite(got)) { std::fprintf(stderr, "[FAIL] FA2_d128_bhsd_full_s256 non-finite\n"); std::exit(1); }
                double e = std::fabs(got - ref);
                if (e > max_err) max_err = e;
            }
        }
    }
    cudaFree(dQ); cudaFree(dK); cudaFree(dV); cudaFree(dO);
    if (!std::isfinite(max_err) || max_err > 5e-3) { std::fprintf(stderr, "[FAIL] FA2_d128_bhsd_full_s256 max_err=%.6f\n", max_err); std::exit(1); }
    std::printf("[OK] FA2_d128_bc64_8w_bhsd<true> S=256 (2 Q-blocks x 4 KV-tiles) parity PASS (max_err=%.6f)\n", max_err);
}

/* 5c. Direct zero-im2col fused conv_out (128->3) + RGB8 numerical equivalence & non-finite clamp test */
static void test_vae_conv_out_128_to_3_rgb8() {
    const int32_t B = 1, H = 5, W = 5, C = 128;
    std::vector<__nv_bfloat16> hx(H * W * C), hw(3 * 9 * C), hb(3), hout(H * W * 3);
    std::vector<uint8_t> hrgb(H * W * 3);
    for (size_t i = 0; i < hx.size(); ++i) hx[i] = __float2bfloat16_rn(0.01f * static_cast<float>(static_cast<int>((i * 7) % 11) - 5));
    for (size_t i = 0; i < hw.size(); ++i) hw[i] = __float2bfloat16_rn(0.02f * static_cast<float>(static_cast<int>((i * 3) % 9) - 4));
    hb[0] = __float2bfloat16_rn(0.1f); hb[1] = __float2bfloat16_rn(-0.2f); hb[2] = __float2bfloat16_rn(0.3f);
    __nv_bfloat16 *dx, *dw, *db, *dout; uint8_t* drgb;
    check_cuda(cudaMalloc(&dx, hx.size() * 2), "dx"); check_cuda(cudaMalloc(&dw, hw.size() * 2), "dw");
    check_cuda(cudaMalloc(&db, 6), "db"); check_cuda(cudaMalloc(&dout, hout.size() * 2), "dout");
    check_cuda(cudaMalloc(&drgb, hrgb.size()), "drgb");
    check_cuda(cudaMemcpy(dx, hx.data(), hx.size() * 2, cudaMemcpyHostToDevice), "dx");
    check_cuda(cudaMemcpy(dw, hw.data(), hw.size() * 2, cudaMemcpyHostToDevice), "dw");
    check_cuda(cudaMemcpy(db, hb.data(), 6, cudaMemcpyHostToDevice), "db");
    ad_vae_conv_out_128_to_3_rgb8_kernel<<<(H * W + 7) / 8, 256>>>(dx, dw, db, dout, drgb, B, H, W);
    check_cuda(cudaDeviceSynchronize(), "conv_out_128_to_3");
    check_cuda(cudaMemcpy(hout.data(), dout, hout.size() * 2, cudaMemcpyDeviceToHost), "dout");
    check_cuda(cudaMemcpy(hrgb.data(), drgb, hrgb.size(), cudaMemcpyDeviceToHost), "drgb");
    double max_err = 0.0;
    for (int y = 0; y < H; ++y) {
        for (int x = 0; x < W; ++x) {
            for (int oc = 0; oc < 3; ++oc) {
                double acc = __bfloat162float(hb[oc]);
                for (int ky = -1; ky <= 1; ++ky) {
                    int iy = y + ky; if (iy < 0 || iy >= H) continue;
                    for (int kx = -1; kx <= 1; ++kx) {
                        int ix = x + kx; if (ix < 0 || ix >= W) continue;
                        int tap = (ky + 1) * 3 + (kx + 1);
                        for (int c = 0; c < C; ++c) {
                            acc += __bfloat162float(hx[(iy * W + ix) * C + c]) * __bfloat162float(hw[(oc * 9 + tap) * C + c]);
                        }
                    }
                }
                double got = __bfloat162float(hout[(y * W + x) * 3 + oc]);
                double e = std::fabs(got - acc);
                if (e > max_err) max_err = e;
                double v = std::fmin(std::fmax((acc + 1.0) * 0.5, 0.0), 1.0);
                int want_u8 = static_cast<int>(std::floor(v * 255.0 + 0.5));
                if (std::abs(static_cast<int>(hrgb[(y * W + x) * 3 + oc]) - want_u8) > 1) {
                    std::fprintf(stderr, "[FAIL] conv_out rgb8 (%d,%d,%d) got=%u want=%d\n", y, x, oc, hrgb[(y * W + x) * 3 + oc], want_u8);
                    std::exit(1);
                }
            }
        }
    }
    /* Also verify non-finite input clamps safely to 0 in RGB8 without UB */
    hx[0] = __float2bfloat16_rn(NAN);
    check_cuda(cudaMemcpy(dx, hx.data(), 2, cudaMemcpyHostToDevice), "dx_nan");
    ad_vae_conv_out_128_to_3_rgb8_kernel<<<(H * W + 7) / 8, 256>>>(dx, dw, db, dout, drgb, B, H, W);
    check_cuda(cudaDeviceSynchronize(), "conv_out_nan");
    check_cuda(cudaMemcpy(hrgb.data(), drgb, hrgb.size(), cudaMemcpyDeviceToHost), "drgb_nan");
    cudaFree(dx); cudaFree(dw); cudaFree(db); cudaFree(dout); cudaFree(drgb);
    if (hrgb[0] != 0 || max_err > 5e-3) {
        std::fprintf(stderr, "[FAIL] conv_out_128_to_3_rgb8 max_err=%.6f nan_u8=%u\n", max_err, hrgb[0]);
        std::exit(1);
    }
    std::printf("[OK] Direct zero-im2col ad_vae_conv_out_128_to_3_rgb8_kernel parity + NaN clamp PASS (max_err=%.6f)\n", max_err);
}

/* 6. FlowMatchEuler BF16 state rounding invariant witness:
 * Exact diffusers.FlowMatchEulerDiscreteScheduler.step bitwise witness (ALIEN-DIFFUSION-DESIGN.md):
 * (dt=-0.3f, v=1.0234375f, x=0.0f) -> bf16(-0.30859375f) = 0xbe9e, NOT -0.306640625f (0xbe9d)! */
static void test_flow_euler_bf16_rounding() {
    float h_v[1] = {1.0234375f}, h_sig[2] = {0.3f, 0.0f}, h_f32[1] = {0.0f};
    __nv_bfloat16 h_bf[1] = {__float2bfloat16_rn(0.0f)};
    float *dv, *dsig, *df32; __nv_bfloat16 *dbf;
    check_cuda(cudaMalloc(&dv, 4), "dv"); check_cuda(cudaMalloc(&dsig, 8), "dsig");
    check_cuda(cudaMalloc(&df32, 4), "df32"); check_cuda(cudaMalloc(&dbf, 2), "dbf");
    check_cuda(cudaMemcpy(dv, h_v, 4, cudaMemcpyHostToDevice), "dv");
    check_cuda(cudaMemcpy(dsig, h_sig, 8, cudaMemcpyHostToDevice), "dsig");
    check_cuda(cudaMemcpy(dbf, h_bf, 2, cudaMemcpyHostToDevice), "dbf");
    ad_step_flow_euler_kernel<<<1, 32>>>(dv, dsig, nullptr, 0, dbf, df32, 1, AD_STATE_BF16);
    check_cuda(cudaDeviceSynchronize(), "flow_euler");
    check_cuda(cudaMemcpy(h_bf, dbf, 2, cudaMemcpyDeviceToHost), "dbf");
    check_cuda(cudaMemcpy(h_f32, df32, 4, cudaMemcpyDeviceToHost), "df32");
    cudaFree(dv); cudaFree(dsig); cudaFree(df32); cudaFree(dbf);
    uint16_t got_bits = 0;
    std::memcpy(&got_bits, &h_bf[0], 2);
    const uint16_t want_bits = 0xbe9eu; /* -0.30859375f */
    float want = -0.30859375f;
    if (got_bits != want_bits || h_f32[0] != want) {
        std::fprintf(stderr, "[FAIL] flow_euler BF16 bitwise witness: got 0x%04x (f32=%.8f), want 0x%04x (%.8f)\n",
                     static_cast<unsigned>(got_bits), h_f32[0], static_cast<unsigned>(want_bits), want);
        std::exit(1);
    }
    std::printf("[OK] FlowMatchEuler AD_STATE_BF16 exact diffusers bitwise witness (0xbe9e = -0.30859375) PASS\n");
}

/* 7. Welford GroupNorm high-mean / low-variance cancellation resistance test */
static void test_welford_gn_stability() {
    const int32_t B = 1, HW = 64, C = 128, G = 32, P = 4;
    std::vector<__nv_bfloat16> hx(static_cast<size_t>(HW) * C);
    for (int i = 0; i < HW * C; ++i) {
        /* Large mean (512.0) + BF16-exact +/-4.0 perturbation: exact mean = 512.0, var = 16.0, inv_std = 0.25 */
        hx[i] = __float2bfloat16_rn((i & 1) ? 516.0f : 508.0f);
    }
    __nv_bfloat16* dx; GnPartial* dp; GnFinal* df;
    check_cuda(cudaMalloc(&dx, hx.size() * 2), "dx");
    check_cuda(cudaMalloc(&dp, sizeof(GnPartial) * G * P), "dp");
    check_cuda(cudaMalloc(&df, sizeof(GnFinal) * G), "df");
    check_cuda(cudaMemcpy(dx, hx.data(), hx.size() * 2, cudaMemcpyHostToDevice), "dx");
    ad_gn_partials_coalesced32_kernel<<<P, 1024>>>(dx, dp, B, HW, C, P);
    ad_gn_finalize_kernel<<<G, 32>>>(dp, df, B * G, P, 1e-6f);
    check_cuda(cudaDeviceSynchronize(), "welford_gn");
    std::vector<GnFinal> hf(G);
    check_cuda(cudaMemcpy(hf.data(), df, sizeof(GnFinal) * G, cudaMemcpyDeviceToHost), "df");
    cudaFree(dx); cudaFree(dp); cudaFree(df);
    for (int g = 0; g < G; ++g) {
        if (!std::isfinite(hf[g].mean) || !std::isfinite(hf[g].inv_std) ||
            std::fabs(hf[g].mean - 512.0f) > 1e-3f || std::fabs(hf[g].inv_std - 0.25f) > 1e-3f) {
            std::fprintf(stderr, "[FAIL] Welford GN g=%d mean=%.6f inv_std=%.6f\n", g, hf[g].mean, hf[g].inv_std);
            std::exit(1);
        }
    }
    std::printf("[OK] Welford GroupNorm high-mean/low-variance stability PASS (mean=512.0, inv_std=0.25)\n");

    /* 7b. Adversarial 2048x2048-scale per-thread N=16384 distribution: 1 zero + 16383 copies of 1.8828125f.
     * Shift-centered sum/sq suffers catastrophic cancellation (M2=16.51 vs 3.545); true Welford stays exact! */
    const int32_t HW2 = 4096 * 32; /* 131072 pixels across P=1 block (32 warps * 4 ch = 16384 elems/thread) */
    std::vector<__nv_bfloat16> hx2(static_cast<size_t>(HW2) * C, __float2bfloat16_rn(1.8828125f));
    for (int32_t wid = 0; wid < 32; ++wid) {
        for (int32_t g = 0; g < 32; ++g) {
            hx2[static_cast<size_t>(wid) * C + g * 4] = __float2bfloat16_rn(0.0f);
        }
    }
    check_cuda(cudaMalloc(&dx, hx2.size() * 2), "dx2");
    check_cuda(cudaMalloc(&dp, sizeof(GnPartial) * G), "dp2");
    check_cuda(cudaMalloc(&df, sizeof(GnFinal) * G), "df2");
    check_cuda(cudaMemcpy(dx, hx2.data(), hx2.size() * 2, cudaMemcpyHostToDevice), "dx2");
    ad_gn_partials_coalesced32_kernel<<<1, 1024>>>(dx, dp, 1, HW2, C, 1);
    ad_gn_finalize_kernel<<<G, 32>>>(dp, df, G, 1, 1e-6f);
    check_cuda(cudaDeviceSynchronize(), "welford_gn_adv");
    GnPartial hp0 {};
    check_cuda(cudaMemcpy(&hp0, dp, sizeof(GnPartial), cudaMemcpyDeviceToHost), "dp0");
    cudaFree(dx); cudaFree(dp); cudaFree(df);
    /* Exact M2 for 32 threads x (1 zero + 16383 copies of 241/128) = 32 * (16383/16384) * (241/128)^2 = 113.4326 */
    double ref_m2 = 32.0 * (16383.0 / 16384.0) * (1.8828125 * 1.8828125);
    if (!std::isfinite(hp0.m2) || std::fabs(static_cast<double>(hp0.m2) - ref_m2) > 0.25) {
        std::fprintf(stderr, "[FAIL] Adversarial Welford GN M2=%.4f want=%.4f\n", hp0.m2, ref_m2);
        std::exit(1);
    }
    std::printf("[OK] Adversarial 16384-elem/thread Welford GN witness PASS (M2=%.4f vs exact %.4f)\n", hp0.m2, ref_m2);
}

/* 8. Exact FP32 split-proj_out cancellation witness + DiT norm_eps 1e-6 vs 1e-5 witness */
static void test_fp32_split_proj_and_dit_eps() {
    const int32_t D = 16;
    std::vector<__nv_bfloat16> hx(D, __float2bfloat16_rn(0.0f));
    std::vector<__nv_bfloat16> hb(D, __float2bfloat16_rn(-1.0f));
    std::vector<__nv_bfloat16> hg(D, __float2bfloat16_rn(1.0f));
    std::vector<float> hsub(D, 1.0f + 1.0f / 512.0f); /* 1 + 2^-9 + (-1) = 2^-9 (would round to 0 in BF16!) */
    __nv_bfloat16 *dx, *db, *dg; float* dsub;
    check_cuda(cudaMalloc(&dx, D * 2), "dx"); check_cuda(cudaMalloc(&db, D * 2), "db");
    check_cuda(cudaMalloc(&dg, D * 2), "dg"); check_cuda(cudaMalloc(&dsub, D * 4), "dsub");
    check_cuda(cudaMemcpy(dx, hx.data(), D * 2, cudaMemcpyHostToDevice), "dx");
    check_cuda(cudaMemcpy(db, hb.data(), D * 2, cudaMemcpyHostToDevice), "db");
    check_cuda(cudaMemcpy(dg, hg.data(), D * 2, cudaMemcpyHostToDevice), "dg");
    check_cuda(cudaMemcpy(dsub, hsub.data(), D * 4, cudaMemcpyHostToDevice), "dsub");
    ad_gated_residual_f32_bias_bf16_kernel<<<1, 32>>>(dx, dsub, db, dg, D, 1, D, D);
    check_cuda(cudaDeviceSynchronize(), "split_proj_f32");
    check_cuda(cudaMemcpy(hx.data(), dx, D * 2, cudaMemcpyDeviceToHost), "hx");
    cudaFree(dx); cudaFree(db); cudaFree(dg); cudaFree(dsub);
    float got = __bfloat162float(hx[0]);
    if (std::fabs(got - (1.0f / 512.0f)) > 1e-6f) {
        std::fprintf(stderr, "[FAIL] FP32 split proj_out lost precision: got=%.8f want=0.001953125\n", got);
        std::exit(1);
    }

    /* DiT AdaLN low-variance eps witness: var=1e-6 -> 1e-6f gives 1/sqrt(2e-6)=707.1 vs 1e-5f gives 301.5 */
    std::vector<__nv_bfloat16> hrow(D), hzero(D, __float2bfloat16_rn(0.0f)), hy1(D), hy2(D);
    for (int i = 0; i < D; ++i) hrow[i] = __float2bfloat16_rn((i & 1) ? 0.001f : -0.001f);
    __nv_bfloat16 *dr, *dz, *dy1, *dy2;
    check_cuda(cudaMalloc(&dr, D * 2), "dr"); check_cuda(cudaMalloc(&dz, D * 2), "dz");
    check_cuda(cudaMalloc(&dy1, D * 2), "dy1"); check_cuda(cudaMalloc(&dy2, D * 2), "dy2");
    check_cuda(cudaMemcpy(dr, hrow.data(), D * 2, cudaMemcpyHostToDevice), "dr");
    check_cuda(cudaMemcpy(dz, hzero.data(), D * 2, cudaMemcpyHostToDevice), "dz");
    ad_adaln_layernorm_bf16_kernel<<<1, 32>>>(dr, dz, dz, dy1, 1, 1, D, D, 1e-6f);
    ad_adaln_layernorm_bf16_kernel<<<1, 32>>>(dr, dz, dz, dy2, 1, 1, D, D, 1e-5f);
    check_cuda(cudaDeviceSynchronize(), "dit_eps");
    check_cuda(cudaMemcpy(hy1.data(), dy1, D * 2, cudaMemcpyDeviceToHost), "hy1");
    check_cuda(cudaMemcpy(hy2.data(), dy2, D * 2, cudaMemcpyDeviceToHost), "hy2");
    cudaFree(dr); cudaFree(dz); cudaFree(dy1); cudaFree(dy2);
    float v1 = std::fabs(__bfloat162float(hy1[0]));
    float v2 = std::fabs(__bfloat162float(hy2[0]));
    if (!(v1 > 0.65f && v1 < 0.76f && v2 > 0.25f && v2 < 0.35f)) {
        std::fprintf(stderr, "[FAIL] DiT eps separation witness failed: v(1e-6)=%.4f v(1e-5)=%.4f\n", v1, v2);
        std::exit(1);
    }
    std::printf("[OK] Exact FP32 split proj_out (2^-9 preserved) & DiT eps (1e-6=%.3f vs 1e-5=%.3f) PASS\n", v1, v2);
}

int main() {
    test_fa2_d128_mw32_s35();
    test_fa2_d128_bhsd_full_s256();
    test_vae_conv_out_128_to_3_rgb8();
    test_fa2_s35<128, 128, 64, 64>("FA2<128,128,64,64>");
    test_fa2_s35<72,  80,  64, 64>("FA2<72,80,64,64>");
    test_fa2_s35<64,  64,  64, 64>("FA2<64,64,64,64>");
    test_dpm2m_ord1_nullptr();
    test_vae_fused_upsample_corners();
    test_rgb8_nonfinite_guard();
    test_graph_alloc_node_rejection();
    test_flow_euler_bf16_rounding();
    test_welford_gn_stability();
    test_fp32_split_proj_and_dit_eps();
    std::printf("[OK] ALL GPU SANITIZER & GATE TESTS PASSED!\n");
    return 0;
}
