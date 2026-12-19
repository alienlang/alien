/* Indirect DSO per-path positive controls for Gate 4 zero-allocation verification.
 * Exercises each allocation layer independently from inside a dlopen'd DSO:
 *   1. Host libc malloc
 *   2. CUDA Runtime cudaMalloc
 *   3. Direct CUDA Driver cuMemAlloc_v2
 *   4. Indirect CUDA Driver lookup via cuGetProcAddress_v2 (verifying distinct
 *      ABI/stream variants preserve distinct pointers and are individually counted)
 */
#include <cuda.h>
#include <cuda_runtime.h>
#include <pthread.h>
#include <stdlib.h>

typedef CUresult (*fn_alloc_v2_t)(CUdeviceptr *, size_t);

#ifdef __cplusplus
extern "C" {
#endif

int amoe_dso_ctrl_host(void) {
    void *volatile h = malloc(64);
    if (!h) return 1;
    ((volatile char *)h)[0] = 1;
    free((void *)h);
    return 0;
}

int amoe_dso_ctrl_cudart(void) {
    void *d1 = NULL;
    if (cudaMalloc(&d1, 64) != cudaSuccess) return 1;
    cudaFree(d1);
    return 0;
}

int amoe_dso_ctrl_driver(void) {
    CUdeviceptr dp1 = 0;
    if (cuMemAlloc_v2(&dp1, 64) != CUDA_SUCCESS) return 1;
    cuMemFree_v2(dp1);
    return 0;
}

int amoe_dso_ctrl_getproc(void) {
    void *p_v3010 = NULL, *p_v3020 = NULL, *p_async_leg = NULL, *p_async_pt = NULL;
    CUdriverProcAddressQueryResult st = CU_GET_PROC_ADDRESS_SUCCESS;
    if (cuGetProcAddress_v2("cuMemAlloc", &p_v3010, 3010, 0, &st) != CUDA_SUCCESS || !p_v3010) return 1;
    if (cuGetProcAddress_v2("cuMemAlloc", &p_v3020, 3020, 0, &st) != CUDA_SUCCESS || !p_v3020) return 2;
    if (p_v3010 == p_v3020) return 3; /* Distinct ABI versions must remain distinct wrapped pointers. */
    if (cuGetProcAddress_v2("cuMemAllocAsync", &p_async_leg, 11020, 1, &st) != CUDA_SUCCESS || !p_async_leg) return 4;
    if (cuGetProcAddress_v2("cuMemAllocAsync", &p_async_pt,  11020, 2, &st) != CUDA_SUCCESS || !p_async_pt)  return 5;
    if (p_async_leg == p_async_pt) return 6; /* Legacy vs per-thread default-stream variants stay distinct. */
    CUdeviceptr dp2 = 0;
    if (((fn_alloc_v2_t)p_v3020)(&dp2, 64) != CUDA_SUCCESS) return 7;
    cuMemFree_v2(dp2);
    return 0;
}

static void *amoe_conc_worker(void *arg) {
    int *rc = (int *)arg;
    *rc = 0;
    if (cudaSetDevice(0) != cudaSuccess) { *rc = 10; return NULL; }
    for (int it = 0; it < 4; ++it) {
        void *p3010 = NULL, *p3020 = NULL, *pl = NULL, *pp = NULL;
        CUdriverProcAddressQueryResult st = CU_GET_PROC_ADDRESS_SUCCESS;
        if (cuGetProcAddress_v2("cuMemAlloc", &p3010, 3010, 0, &st) != CUDA_SUCCESS || !p3010) { *rc = 1; return NULL; }
        if (cuGetProcAddress_v2("cuMemAlloc", &p3020, 3020, 0, &st) != CUDA_SUCCESS || !p3020) { *rc = 2; return NULL; }
        if (p3010 == p3020) { *rc = 3; return NULL; }
        if (cuGetProcAddress_v2("cuMemAllocAsync", &pl, 11020, 1, &st) != CUDA_SUCCESS || !pl) { *rc = 4; return NULL; }
        if (cuGetProcAddress_v2("cuMemAllocAsync", &pp, 11020, 2, &st) != CUDA_SUCCESS || !pp) { *rc = 5; return NULL; }
        if (pl == pp) { *rc = 6; return NULL; }
        CUdeviceptr dp = 0;
        if (((fn_alloc_v2_t)p3020)(&dp, 64) != CUDA_SUCCESS) { *rc = 7; return NULL; }
        cuMemFree_v2(dp);
    }
    return NULL;
}

int amoe_dso_ctrl_concurrent(void) {
    pthread_t th[4];
    int rcs[4] = {0, 0, 0, 0};
    int started = 0;
    for (int i = 0; i < 4; ++i) {
        if (pthread_create(&th[i], NULL, amoe_conc_worker, &rcs[i]) != 0) {
            for (int j = 0; j < started; ++j) pthread_join(th[j], NULL);
            return 11;
        }
        ++started;
    }
    for (int i = 0; i < started; ++i) pthread_join(th[i], NULL);
    for (int i = 0; i < started; ++i) if (rcs[i] != 0) return rcs[i];
    return 0;
}

#ifdef __cplusplus
}
#endif
