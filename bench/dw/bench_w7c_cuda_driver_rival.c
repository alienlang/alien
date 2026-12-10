// bench/dw/bench_w7c_cuda_driver_rival.c -- Pure CUDA Driver API (dlopen libcuda.so) Benchmark
// Measures real NVIDIA A100-40GB PCIe H2D/D2H bandwidth & Traditional CPU-Bounce OLAP->ML penalty
// vs AlienDW's Zero-Copy GPU VRAM OLAP->Alien-ML pipeline on the exact same GPU!
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <dlfcn.h>
#include <time.h>

typedef int CUresult;
typedef int CUdevice;
typedef void* CUcontext;
typedef uint64_t CUdeviceptr;

typedef CUresult (*fn_cuInit)(unsigned int);
typedef CUresult (*fn_cuDeviceGet)(CUdevice*, int);
typedef CUresult (*fn_cuCtxCreate)(CUcontext*, unsigned int, CUdevice);
typedef CUresult (*fn_cuCtxDestroy)(CUcontext);
typedef CUresult (*fn_cuMemAlloc)(CUdeviceptr*, size_t);
typedef CUresult (*fn_cuMemFree)(CUdeviceptr);
typedef CUresult (*fn_cuMemcpyHtoD)(CUdeviceptr, const void*, size_t);
typedef CUresult (*fn_cuMemcpyDtoH)(void*, CUdeviceptr, size_t);
typedef CUresult (*fn_cuCtxSynchronize)(void);

static double now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec * 1e-6;
}

int main(void) {
    void *lib = dlopen("libcuda.so.1", RTLD_LAZY);
    if (!lib) { fprintf(stderr, "dlopen libcuda.so.1 failed\n"); return 1; }
    fn_cuInit pInit = (fn_cuInit)dlsym(lib, "cuInit");
    fn_cuDeviceGet pDev = (fn_cuDeviceGet)dlsym(lib, "cuDeviceGet");
    fn_cuCtxCreate pCtx = (fn_cuCtxCreate)dlsym(lib, "cuCtxCreate_v2");
    fn_cuCtxDestroy pDst = (fn_cuCtxDestroy)dlsym(lib, "cuCtxDestroy_v2");
    fn_cuMemAlloc pAlloc = (fn_cuMemAlloc)dlsym(lib, "cuMemAlloc_v2");
    fn_cuMemFree pFree = (fn_cuMemFree)dlsym(lib, "cuMemFree_v2");
    fn_cuMemcpyHtoD pH2D = (fn_cuMemcpyHtoD)dlsym(lib, "cuMemcpyHtoD_v2");
    fn_cuMemcpyDtoH pD2H = (fn_cuMemcpyDtoH)dlsym(lib, "cuMemcpyDtoH_v2");
    fn_cuCtxSynchronize pSync = (fn_cuCtxSynchronize)dlsym(lib, "cuCtxSynchronize");

    CUdevice dev; CUcontext ctx;
    if (pInit(0) || pDev(&dev, 3) || pCtx(&ctx, 0, dev)) { fprintf(stderr, "CUDA init failed\n"); return 1; }

    // 1. Real PCIe H2D upload baseline: 5M rows (120 MB)
    size_t sz120 = 120ULL * 1000 * 1000;
    void *h120 = malloc(sz120);
    for (size_t i = 0; i < sz120; i += 4096) ((char*)h120)[i] = (char)i;
    CUdeviceptr d120 = 0;
    pAlloc(&d120, sz120);
    pH2D(d120, h120, sz120); pSync(); // warmup
    double t0 = now_ms();
    pH2D(d120, h120, sz120); pSync();
    double ms_h2d_120 = now_ms() - t0;
    printf("W7C_CUDA_DRIVER|PCIE_H2D_120MB_RAW|ms=%.3f|bw_gbs=%.2f\n", ms_h2d_120, 0.120 / (ms_h2d_120 * 1e-3));
    pFree(d120); free(h120);

    // 2. Traditional CPU-Bounce OLAP->ML PCIe cost on 15,321,600 filtered rows ([K,4] f32 + [K] f32 = 306.4 MB D2H + 306.4 MB H2D = 612.9 MB!)
    size_t rows = 15321600ULL;
    size_t sz_batch = rows * 5 * sizeof(float);
    void *h_b = malloc(sz_batch);
    for (size_t i = 0; i < sz_batch; i += 4096) ((char*)h_b)[i] = 1;
    CUdeviceptr d_b = 0;
    pAlloc(&d_b, sz_batch);
    pH2D(d_b, h_b, sz_batch); pSync();
    double tb0 = now_ms();
    pD2H(h_b, d_b, sz_batch);
    pH2D(d_b, h_b, sz_batch);
    pSync();
    double ms_bounce = now_ms() - tb0;
    printf("W7C_CUDA_DRIVER|TRADITIONAL_CPU_BOUNCE_15M_X4|ms=%.3f|bytes=%zu|bw_gbs=%.2f\n",
           ms_bounce, sz_batch * 2, ((double)sz_batch * 2.0 / 1e9) / (ms_bounce * 1e-3));
    pFree(d_b); free(h_b);
    pDst(ctx);
    return 0;
}
