/* AlienMoE Track A (m40 alien_moe_gate_dispatch) Benchmark on A100 & H100. */
#include "alien_moe_cuda.h"
#include <algorithm>
#include <cuda_runtime.h>
#include <stdio.h>
#include <stdlib.h>
#include <vector>

#define CHECK_CUDA(x) do { cudaError_t _e = (x); if (_e != cudaSuccess) { \
    fprintf(stderr, "CUDA ERR %s:%d: %s\n", __FILE__, __LINE__, cudaGetErrorString(_e)); exit(1); } } while(0)

struct M40Shape { const char *name; int32_t N, D, E, K, rmode, ng, tkg; };

int main() {
    cudaDeviceProp prop{}; CHECK_CUDA(cudaGetDeviceProperties(&prop, 0));
    printf("AlienMoE m40 gate_dispatch Benchmark on %s (sm_%d%d)\n", prop.name, prop.major, prop.minor);
    M40Shape shapes[] = {
        {"Mixtral_N4096_D4096_E8_K2",      4096, 4096,  8, 2, AMOE_ROUTER_SOFTMAX,       0, 0},
        {"RecSys_N4096_D1024_E16_K2",      4096, 1024, 16, 2, AMOE_ROUTER_SOFTMAX,       0, 0},
        {"QwenMoE_N4096_D2048_E64_K4",     4096, 2048, 64, 4, AMOE_ROUTER_SOFTMAX,       0, 0},
        {"DeepSeekV3_N2048_D7168_E256_K8", 2048, 7168,256, 8, AMOE_ROUTER_SIGMOID_GROUP, 8, 4},
    };
    cudaStream_t st; CHECK_CUDA(cudaStreamCreateWithFlags(&st, cudaStreamNonBlocking));
    cudaEvent_t ev0, ev1; CHECK_CUDA(cudaEventCreate(&ev0)); CHECK_CUDA(cudaEventCreate(&ev1));

    for (auto &s : shapes) {
        AlienMoeConfig c{};
        c.struct_size = sizeof(c); c.abi_version = ALIEN_MOE_ABI_VERSION;
        c.device_id = 0; c.max_tokens = s.N; c.num_experts = s.E; c.top_k = s.K;
        c.hidden_dim = s.D; c.moe_inter_dim = 0; c.shared_inter_dim = 0;
        c.dtype = AMOE_DTYPE_BF16; c.router_mode = s.rmode;
        c.n_group = s.ng; c.topk_group = s.tkg;
        c.renorm = 1; c.dispatch_only = 1; c.routed_scaling_factor = 1.0f; c.norm_eps = 1e-6f;
        AlienMoeEngine *eng = nullptr;
        if (alien_moe_create(&c, nullptr, 0, &eng) != AMOE_OK) { fprintf(stderr, "create failed\n"); exit(1); }

        size_t M = (size_t)s.N * s.K;
        void *dx, *dl, *dxp; int32_t *di, *dc, *doff, *dsm; float *dw, *dwp, *daux;
        CHECK_CUDA(cudaMalloc(&dx, (size_t)s.N * s.D * 2));
        CHECK_CUDA(cudaMalloc(&dl, (size_t)s.N * s.E * 2));
        CHECK_CUDA(cudaMalloc(&di, M * 4)); CHECK_CUDA(cudaMalloc(&dw, M * 4));
        CHECK_CUDA(cudaMalloc(&dc, (size_t)s.E * 4)); CHECK_CUDA(cudaMalloc(&doff, (size_t)(s.E + 1) * 4));
        CHECK_CUDA(cudaMalloc(&dsm, M * 4)); CHECK_CUDA(cudaMalloc(&dwp, M * 4));
        CHECK_CUDA(cudaMalloc(&dxp, M * s.D * 2)); CHECK_CUDA(cudaMalloc(&daux, 16));
        CHECK_CUDA(cudaMemset(dx, 0x3c, (size_t)s.N * s.D * 2));
        CHECK_CUDA(cudaMemset(dl, 0x3c, (size_t)s.N * s.E * 2));

        auto run_once = [&]() {
            if (alien_moe_gate_dispatch(eng, dx, (size_t)s.N * s.D * 2, dl, (size_t)s.N * s.E * 2, 1,
                s.N, 0.01f, di, M * 4, dw, M * 4, dc, (size_t)s.E * 4, doff, (size_t)(s.E + 1) * 4,
                dsm, M * 4, dwp, M * 4, dxp, M * s.D * 2, daux, 16, st) != AMOE_OK) exit(1);
        };
        for (int i = 0; i < 10; ++i) run_once();
        CHECK_CUDA(cudaStreamSynchronize(st));

        /* Eager median */
        std::vector<float> te(50);
        for (int i = 0; i < 50; ++i) {
            CHECK_CUDA(cudaEventRecord(ev0, st));
            run_once();
            CHECK_CUDA(cudaEventRecord(ev1, st));
            CHECK_CUDA(cudaEventSynchronize(ev1));
            CHECK_CUDA(cudaEventElapsedTime(&te[i], ev0, ev1));
        }
        std::sort(te.begin(), te.end());

        /* CUDA Graph median */
        cudaGraph_t gr = nullptr; cudaGraphExec_t gex = nullptr;
        CHECK_CUDA(cudaStreamBeginCapture(st, cudaStreamCaptureModeGlobal));
        run_once();
        CHECK_CUDA(cudaStreamEndCapture(st, &gr));
        CHECK_CUDA(cudaGraphInstantiate(&gex, gr, nullptr, nullptr, 0));
        for (int i = 0; i < 10; ++i) CHECK_CUDA(cudaGraphLaunch(gex, st));
        CHECK_CUDA(cudaStreamSynchronize(st));
        std::vector<float> tg(50);
        for (int i = 0; i < 50; ++i) {
            CHECK_CUDA(cudaEventRecord(ev0, st));
            CHECK_CUDA(cudaGraphLaunch(gex, st));
            CHECK_CUDA(cudaEventRecord(ev1, st));
            CHECK_CUDA(cudaEventSynchronize(ev1));
            CHECK_CUDA(cudaEventElapsedTime(&tg[i], ev0, ev1));
        }
        std::sort(tg.begin(), tg.end());
        printf("%-32s : eager=%7.2f us | cgraph=%7.2f us\n", s.name, te[25] * 1e3f, tg[25] * 1e3f);

        cudaGraphExecDestroy(gex); cudaGraphDestroy(gr);
        cudaFree(dx); cudaFree(dl); cudaFree(di); cudaFree(dw); cudaFree(dc);
        cudaFree(doff); cudaFree(dsm); cudaFree(dwp); cudaFree(dxp); cudaFree(daux);
        alien_moe_destroy(eng);
    }
    cudaEventDestroy(ev0); cudaEventDestroy(ev1); cudaStreamDestroy(st);
    return 0;
}
