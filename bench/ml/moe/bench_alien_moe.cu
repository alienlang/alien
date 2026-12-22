/* AlienMoE Pure-OSS Benchmark Harness (A100 sm_80 & H100 sm_90a).
 * Measures cold-L2 decode (B = 1, 8, 32 with >= 128 MB L2 flush) and
 * prefill (B = 128, 512, 2048) across Qwen3-30B-A3B, Qwen3-235B-A22B,
 * DeepSeek-V3/R1, and Mixtral-8x7B in BF16, FP8-W8A8, FP8-W8A16, and W4A16.
 */
#include "alien_moe_cuda.h"
#include <algorithm>
#include <cuda_runtime.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <vector>

#define CHECK_CUDA(x) do { cudaError_t _e = (x); if (_e != cudaSuccess) { \
    fprintf(stderr, "CUDA ERR %s:%d: %s\n", __FILE__, __LINE__, cudaGetErrorString(_e)); exit(1); } } while(0)

__global__ void l2_flush_kernel(uint32_t *buf, size_t n, uint32_t seed) {
    size_t idx = (size_t)blockIdx.x * blockDim.x + threadIdx.x;
    size_t stride = (size_t)gridDim.x * blockDim.x;
    for (size_t i = idx; i < n; i += stride) buf[i] = (uint32_t)i ^ seed;
}

static size_t dtype_w_bytes(uint64_t E, uint64_t N, uint64_t K, int32_t dtype) {
    if (dtype == AMOE_DTYPE_BF16) return (size_t)(E * N * K * 2ull);
    if (dtype == AMOE_DTYPE_W4A16) return (size_t)(E * N * (K >> 1));
    return (size_t)(E * N * K);
}

static size_t dtype_s_bytes(uint64_t E, uint64_t N, uint64_t K, int32_t dtype, int32_t fp8_mode) {
    if (dtype == AMOE_DTYPE_BF16) return 0;
    if (dtype == AMOE_DTYPE_W4A16) return (size_t)(E * N * (K >> 7) * 4ull);
    if (fp8_mode == AMOE_FP8_SCALE_BLOCK_128) return (size_t)(E * (N >> 7) * (K >> 7) * 4ull);
    return (size_t)(E * N * 4ull);
}

struct Geom {
    const char *name;
    int32_t E, K, D, I, Is, rmode, ng, tkg;
};

/* Row accounting: main() fails closed unless at least one row was measured and none failed to create. */
static int g_measured_rows = 0, g_failed_rows = 0;

static void bench_one(const Geom &g, int32_t dtype, int32_t fp8_mode, const char *dname,
                      const std::vector<int32_t> &batches, uint32_t *flush_buf, size_t flush_elems) {
    int32_t max_b = 2048;
    AlienMoeConfig c{};
    c.struct_size = (uint32_t)sizeof(c);
    c.abi_version = ALIEN_MOE_ABI_VERSION;
    c.device_id = 0;
    c.max_tokens = max_b;
    c.num_experts = g.E;
    c.top_k = g.K;
    c.hidden_dim = g.D;
    c.moe_inter_dim = g.I;
    c.shared_inter_dim = g.Is;
    c.dtype = dtype;
    c.router_mode = g.rmode;
    c.fp8_scale_mode = fp8_mode;
    c.renorm = 1;
    c.n_group = g.ng;
    c.topk_group = g.tkg;
    c.dispatch_only = 0;
    c.routed_scaling_factor = 1.0f;
    c.norm_eps = 1e-6f;

    AlienMoeEngine *eng = nullptr;
    if (alien_moe_create(&c, nullptr, 0, &eng) != AMOE_OK) {
        fprintf(stderr, "create failed %s %s\n", g.name, dname);
        ++g_failed_rows;
        return;
    }

    size_t bwgu = dtype_w_bytes(g.E, 2 * g.I, g.D, dtype);
    size_t bwd  = dtype_w_bytes(g.E, g.D, g.I, dtype);
    size_t bsgu = dtype_s_bytes(g.E, 2 * g.I, g.D, dtype, fp8_mode);
    size_t bsd  = dtype_s_bytes(g.E, g.D, g.I, dtype, fp8_mode);
    size_t bwsgu = g.Is ? dtype_w_bytes(1, 2 * g.Is, g.D, dtype) : 0;
    size_t bwsd  = g.Is ? dtype_w_bytes(1, g.D, g.Is, dtype) : 0;
    size_t bssgu = g.Is ? dtype_s_bytes(1, 2 * g.Is, g.D, dtype, fp8_mode) : 0;
    size_t bssd  = g.Is ? dtype_s_bytes(1, g.D, g.Is, dtype, fp8_mode) : 0;

    void *dwgu = nullptr, *dwd = nullptr, *dsgu = nullptr, *dsd = nullptr;
    void *dwsgu = nullptr, *dwsd = nullptr, *dssgu = nullptr, *dssd = nullptr;
    CHECK_CUDA(cudaMalloc(&dwgu, bwgu)); CHECK_CUDA(cudaMemset(dwgu, 0x3c, bwgu));
    CHECK_CUDA(cudaMalloc(&dwd, bwd));   CHECK_CUDA(cudaMemset(dwd, 0x3c, bwd));
    if (bsgu) { CHECK_CUDA(cudaMalloc(&dsgu, bsgu)); CHECK_CUDA(cudaMemset(dsgu, 0x3f, bsgu)); }
    if (bsd)  { CHECK_CUDA(cudaMalloc(&dsd, bsd));   CHECK_CUDA(cudaMemset(dsd, 0x3f, bsd)); }
    if (bwsgu) { CHECK_CUDA(cudaMalloc(&dwsgu, bwsgu)); CHECK_CUDA(cudaMemset(dwsgu, 0x3c, bwsgu)); }
    if (bwsd)  { CHECK_CUDA(cudaMalloc(&dwsd, bwsd));   CHECK_CUDA(cudaMemset(dwsd, 0x3c, bwsd)); }
    if (bssgu) { CHECK_CUDA(cudaMalloc(&dssgu, bssgu)); CHECK_CUDA(cudaMemset(dssgu, 0x3f, bssgu)); }
    if (bssd)  { CHECK_CUDA(cudaMalloc(&dssd, bssd));   CHECK_CUDA(cudaMemset(dssd, 0x3f, bssd)); }

    AlienMoeWeights w{}; w.struct_size = sizeof(w); w.abi_version = ALIEN_MOE_ABI_VERSION;
    w.w_gate_up = dwgu; w.w_gate_up_bytes = bwgu; w.s_gate_up = dsgu; w.s_gate_up_bytes = bsgu;
    w.w_down = dwd; w.w_down_bytes = bwd; w.s_down = dsd; w.s_down_bytes = bsd;
    w.w_shared_gu = dwsgu; w.w_shared_gu_bytes = bwsgu; w.s_shared_gu = dssgu; w.s_shared_gu_bytes = bssgu;
    w.w_shared_down = dwsd; w.w_shared_down_bytes = bwsd; w.s_shared_down = dssd; w.s_shared_down_bytes = bssd;
    if (alien_moe_set_weights(eng, &w) != AMOE_OK) { fprintf(stderr, "set_weights failed\n"); exit(1); }

    void *dx, *dl, *dy;
    CHECK_CUDA(cudaMalloc(&dx, (size_t)max_b * g.D * 2));
    CHECK_CUDA(cudaMalloc(&dl, (size_t)max_b * g.E * 4));
    CHECK_CUDA(cudaMalloc(&dy, (size_t)max_b * g.D * 2));
    CHECK_CUDA(cudaMemset(dx, 0x3c, (size_t)max_b * g.D * 2));
    /* Balanced deterministic logits so realistic expert fan-out occurs. */
    std::vector<float> h_log((size_t)max_b * g.E);
    for (int b = 0; b < max_b; ++b)
        for (int e = 0; e < g.E; ++e)
            h_log[(size_t)b * g.E + e] = (float)(((b * 7 + e * 13) % g.E)) * 0.01f;
    CHECK_CUDA(cudaMemcpy(dl, h_log.data(), h_log.size() * 4, cudaMemcpyHostToDevice));

    cudaStream_t st; CHECK_CUDA(cudaStreamCreateWithFlags(&st, cudaStreamNonBlocking));
    cudaEvent_t ev0, ev1; CHECK_CUDA(cudaEventCreate(&ev0)); CHECK_CUDA(cudaEventCreate(&ev1));

    for (int32_t B : batches) {
        int is_decode = (B <= 32);
        int warmup = 5, iters = is_decode ? 30 : 15;
        for (int i = 0; i < warmup; ++i) {
            if (alien_moe_forward(eng, dx, (size_t)B * g.D * 2, dl, (size_t)B * g.E * 4, 0,
                                  dy, (size_t)B * g.D * 2, B, st) != AMOE_OK) exit(1);
        }
        CHECK_CUDA(cudaStreamSynchronize(st));

        std::vector<float> times_ms(iters);
        for (int i = 0; i < iters; ++i) {
            if (is_decode) {
                l2_flush_kernel<<<256, 256, 0, st>>>(flush_buf, flush_elems, (uint32_t)i);
                CHECK_CUDA(cudaStreamSynchronize(st));
            }
            CHECK_CUDA(cudaEventRecord(ev0, st));
            if (alien_moe_forward(eng, dx, (size_t)B * g.D * 2, dl, (size_t)B * g.E * 4, 0,
                                  dy, (size_t)B * g.D * 2, B, st) != AMOE_OK) exit(1);
            CHECK_CUDA(cudaEventRecord(ev1, st));
            CHECK_CUDA(cudaEventSynchronize(ev1));
            CHECK_CUDA(cudaEventElapsedTime(&times_ms[i], ev0, ev1));
        }
        std::sort(times_ms.begin(), times_ms.end());
        float med_ms = times_ms[iters / 2];
        double flops = 2.0 * (double)B * (double)g.K * (3.0 * (double)g.D * (double)g.I)
                     + 2.0 * (double)B * (3.0 * (double)g.D * (double)g.Is);
        double tflops = (flops / (med_ms * 1e-3)) / 1e12;
        double active_e = (double)((B * g.K < g.E) ? (B * g.K) : g.E);
        double w_elem_b = (dtype == AMOE_DTYPE_BF16) ? 2.0 : ((dtype == AMOE_DTYPE_W4A16) ? 0.5 : 1.0);
        double active_w_bytes = active_e * 3.0 * (double)g.D * (double)g.I * w_elem_b
                              + (g.Is ? (3.0 * (double)g.D * (double)g.Is * w_elem_b) : 0.0);
        double bw_gbs = (active_w_bytes / (med_ms * 1e-3)) / 1e9;
        printf("%-13s %-10s B=%-4d : %8.3f ms | %6.1f TFLOPS | %7.1f GB/s eff-W\n",
               g.name, dname, B, med_ms, tflops, bw_gbs);
        ++g_measured_rows;
    }

    cudaEventDestroy(ev0); cudaEventDestroy(ev1); cudaStreamDestroy(st);
    cudaFree(dx); cudaFree(dl); cudaFree(dy);
    cudaFree(dwgu); cudaFree(dwd); if (dsgu) cudaFree(dsgu); if (dsd) cudaFree(dsd);
    if (dwsgu) cudaFree(dwsgu); if (dwsd) cudaFree(dwsd);
    if (dssgu) cudaFree(dssgu); if (dssd) cudaFree(dssd);
    alien_moe_destroy(eng);
}

int main() {
    cudaDeviceProp prop{}; CHECK_CUDA(cudaGetDeviceProperties(&prop, 0));
    printf("AlienMoE Benchmark on %s (sm_%d%d, %d SMs)\n", prop.name, prop.major, prop.minor, prop.multiProcessorCount);
    size_t flush_elems = (160ull * 1024ull * 1024ull) / 4ull; /* 160 MB > 40 MB A100 & 50 MB H100 L2 */
    uint32_t *flush_buf = nullptr;
    CHECK_CUDA(cudaMalloc(&flush_buf, flush_elems * 4ull));

    Geom geoms[] = {
        {"Qwen3-30B",   128, 8, 2048,  768,    0, AMOE_ROUTER_SOFTMAX,       0, 0},
        {"Qwen3-235B",  128, 8, 4096, 1536,    0, AMOE_ROUTER_SOFTMAX,       0, 0},
        {"DeepSeek-V3", 256, 8, 7168, 2048, 2048, AMOE_ROUTER_SIGMOID_GROUP, 8, 4},
        {"Mixtral-8x7B",  8, 2, 4096,14336,    0, AMOE_ROUTER_SOFTMAX,       0, 0},
    };
    std::vector<int32_t> batches = {1, 8, 32, 128, 512, 2048};

    for (auto &g : geoms) {
        bench_one(g, AMOE_DTYPE_BF16, 0, "BF16", batches, flush_buf, flush_elems);
        bench_one(g, AMOE_DTYPE_FP8_E4M3, AMOE_FP8_SCALE_BLOCK_128, "FP8-B128", batches, flush_buf, flush_elems);
        bench_one(g, AMOE_DTYPE_W4A16, 0, "W4A16", batches, flush_buf, flush_elems);
    }
    cudaFree(flush_buf);
    if (g_failed_rows > 0 || g_measured_rows == 0) {
        fprintf(stderr, "FAIL bench-moe: measured_rows=%d failed_rows=%d (every geometry x dtype must create and time)\n",
                g_measured_rows, g_failed_rows);
        return 1;
    }
    printf("bench-moe: %d rows measured, 0 failed\n", g_measured_rows);
    return 0;
}
