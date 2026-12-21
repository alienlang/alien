/* Pure-OSS mock CUDA Driver API, cuBLASLt, and h100_cu_driver shim for GPU-free AlienVLM verification. */
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include <errno.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "vlm_cuda_mocks.h"

static int g_ctx_s = 1, g_st_s = 1, g_ev_s = 1, g_gr_s = 1, g_ge_s = 1, g_lt_s = 1;
CUcontext g_vlm_mock_ctx = (CUcontext)&g_ctx_s;
int g_vlm_mock_fail_h2d = 0;
int g_vlm_mock_fail_dev_props = 0;
int g_vlm_mock_eintr_left = 0;
int g_vlm_mock_vmm_active = 0;
CUdeviceptr g_vlm_mock_vmm_base = 0;
size_t g_vlm_mock_vmm_size = 0;
size_t g_vlm_mock_vmm_gran = (2u << 20);
unsigned long long g_vlm_mock_vmm_access_start = 3ULL;
unsigned long long g_vlm_mock_vmm_access_next = 3ULL;
int g_vlm_mock_vmm_access_calls = 0;
int g_vlm_mock_fail_sync_rc = 0;
int g_vlm_mock_fail_pop_rc = 0;
int g_vlm_mock_fail_ptr_attr_rc = 0;
int g_vlm_mock_launch_count = 0;
static CUcontext g_cur_ctx = (CUcontext)&g_ctx_s;

void vlm_mock_reset(void) {
    g_cur_ctx = g_vlm_mock_ctx;
    g_vlm_mock_fail_h2d = 0;
    g_vlm_mock_fail_dev_props = 0;
    g_vlm_mock_eintr_left = 0;
    g_vlm_mock_vmm_active = 0;
    g_vlm_mock_vmm_base = 0;
    g_vlm_mock_vmm_size = 0;
    g_vlm_mock_vmm_gran = (2u << 20);
    g_vlm_mock_vmm_access_start = 3ULL;
    g_vlm_mock_vmm_access_next = 3ULL;
    g_vlm_mock_vmm_access_calls = 0;
    g_vlm_mock_fail_sync_rc = 0;
    g_vlm_mock_fail_pop_rc = 0;
    g_vlm_mock_fail_ptr_attr_rc = 0;
    g_vlm_mock_launch_count = 0;
}

#ifdef VLM_MOCK_WRAP_PREAD
extern "C" {
extern ssize_t __real_pread(int fd, void *buf, size_t count, off_t offset);
ssize_t __wrap_pread(int fd, void *buf, size_t count, off_t offset) {
    if (g_vlm_mock_eintr_left > 0) { --g_vlm_mock_eintr_left; errno = EINTR; return -1; }
    return __real_pread(fd, buf, count, offset);
}
extern ssize_t __real_pread64(int fd, void *buf, size_t count, off_t offset);
ssize_t __wrap_pread64(int fd, void *buf, size_t count, off_t offset) {
    if (g_vlm_mock_eintr_left > 0) { --g_vlm_mock_eintr_left; errno = EINTR; return -1; }
    return __real_pread64(fd, buf, count, offset);
}
}
#endif

extern "C" {
int cuInit(unsigned int flags) { (void)flags; return 0; }
int cuDeviceGet(int *dev, int ord) {
    if (g_vlm_mock_fail_dev_props || ord < 0 || !dev) return 101;
    *dev = ord; return 0;
}
int cuDeviceGetAttribute(int *pi, int attr, int dev) {
    if (g_vlm_mock_fail_dev_props || dev < 0 || !pi) return 101;
    if (attr == 75) *pi = 8;
    else if (attr == 76) *pi = 0;
    else if (attr == 16) *pi = 108;
    else if (attr == 97) *pi = 166912;
    else *pi = 0;
    return 0;
}
int cuDeviceTotalMem_v2(size_t *bytes, int dev) {
    if (g_vlm_mock_fail_dev_props || dev < 0 || !bytes) return 101;
    *bytes = 80ULL << 30; return 0;
}
int cuDevicePrimaryCtxRetain(CUcontext *pctx, int dev) {
    if (dev < 0 || !pctx) return 101;
    *pctx = g_vlm_mock_ctx; return 0;
}
int cuDevicePrimaryCtxRelease_v2(int dev) { return (dev >= 0) ? 0 : 101; }
int cuCtxGetCurrent(CUcontext *pctx) { if (pctx) *pctx = g_cur_ctx; return 0; }
int cuCtxSetCurrent(CUcontext ctx) { g_cur_ctx = ctx; return 0; }
int cuCtxPushCurrent_v2(CUcontext ctx) { g_cur_ctx = ctx; return 0; }
int cuCtxPopCurrent_v2(CUcontext *pctx) {
    if (g_vlm_mock_fail_pop_rc) return g_vlm_mock_fail_pop_rc;
    if (pctx) *pctx = g_cur_ctx;
    return 0;
}
int cuMemAlloc_v2(unsigned long long *dptr, size_t n) {
    if (!dptr) return 1;
    void *p = calloc(1, n ? n : 1);
    *dptr = (unsigned long long)(uintptr_t)p;
    return p ? 0 : 2;
}
int cuMemFree_v2(unsigned long long dptr) { free((void *)(uintptr_t)dptr); return 0; }
int cuMemHostAlloc(void **pp, size_t n, unsigned int fl) {
    (void)fl; if (!pp) return 1;
    *pp = calloc(1, n ? n : 1); return *pp ? 0 : 2;
}
int cuMemFreeHost(void *p) { free(p); return 0; }
int cuMemcpyHtoDAsync_v2(unsigned long long dst, const void *src, size_t n, void *st) {
    (void)st; if (g_vlm_mock_fail_h2d) return g_vlm_mock_fail_h2d;
    if (n && dst && src) memmove((void *)(uintptr_t)dst, src, n);
    return 0;
}
int cuMemcpyDtoHAsync_v2(void *dst, unsigned long long src, size_t n, void *st) {
    (void)st; if (n && dst && src) memmove(dst, (const void *)(uintptr_t)src, n);
    return 0;
}
int cuMemcpyDtoDAsync_v2(unsigned long long dst, unsigned long long src, size_t n, void *st) {
    (void)st; if (n && dst && src) memmove((void *)(uintptr_t)dst, (const void *)(uintptr_t)src, n);
    return 0;
}
int cuMemsetD8Async(unsigned long long dst, unsigned char v, size_t n, void *st) {
    (void)st; if (n && dst) memset((void *)(uintptr_t)dst, v, n);
    return 0;
}
int cuMemcpy2DAsync_v2(const void *pCopy, void *st) { (void)pCopy; (void)st; return 0; }
int cuStreamCreate(void **ps, unsigned int fl) { (void)fl; if (ps) *ps = &g_st_s; return 0; }
int cuStreamDestroy_v2(void *s) { (void)s; return 0; }
int cuStreamSynchronize(void *s) { (void)s; return g_vlm_mock_fail_sync_rc; }
int cuStreamIsCapturing(void *s, int *st) { (void)s; if (st) *st = 0; return 0; }
int cuStreamBeginCapture_v2(void *s, int m) { (void)s; (void)m; return 0; }
int cuStreamEndCapture(void *s, void **g) { (void)s; if (g) *g = &g_gr_s; return 0; }
int cuGraphInstantiateWithFlags(void **ge, void *g, unsigned long long fl) {
    (void)g; (void)fl; if (ge) *ge = &g_ge_s; return 0;
}
int cuGraphUpload(void *ge, void *s) { (void)ge; (void)s; return 0; }
int cuGraphLaunch(void *ge, void *s) { (void)ge; (void)s; return 0; }
int cuGraphExecDestroy(void *ge) { (void)ge; return 0; }
int cuGraphDestroy(void *g) { (void)g; return 0; }
int cuEventCreate(void **e, unsigned int fl) { (void)fl; if (e) *e = &g_ev_s; return 0; }
int cuEventDestroy_v2(void *e) { (void)e; return 0; }
int cuEventRecord(void *e, void *s) { (void)e; (void)s; return 0; }
int cuEventSynchronize(void *e) { (void)e; return 0; }
int cuEventElapsedTime(float *ms, void *a, void *b) { (void)a; (void)b; if (ms) *ms = 0.0f; return 0; }
CUresult cuPointerGetAttribute(void *data, CUpointer_attribute attr, CUdeviceptr ptr) {
    if (!data) return CUDA_ERROR_INVALID_VALUE;
    if (g_vlm_mock_fail_ptr_attr_rc) return (CUresult)g_vlm_mock_fail_ptr_attr_rc;
    if (g_vlm_mock_vmm_active &&
        (unsigned long long)ptr >= (unsigned long long)g_vlm_mock_vmm_base &&
        (unsigned long long)ptr < (unsigned long long)g_vlm_mock_vmm_base + (unsigned long long)g_vlm_mock_vmm_size) {
        if ((int)attr == 2) { *(unsigned int *)data = 2u; return CUDA_SUCCESS; }
        if ((int)attr == 9) { *(int *)data = 0; return CUDA_SUCCESS; }
        if ((int)attr == 8) { *(unsigned int *)data = 0u; return CUDA_SUCCESS; }
        if ((int)attr == 1) { *(CUcontext *)data = NULL; return CUDA_ERROR_INVALID_VALUE; }
        if ((int)attr == 17) { *(void **)data = NULL; return CUDA_ERROR_INVALID_VALUE; }
        if ((int)attr == 11) { *(unsigned long long *)data = (unsigned long long)g_vlm_mock_vmm_base; return CUDA_SUCCESS; }
        if ((int)attr == 12) { *(size_t *)data = g_vlm_mock_vmm_size; return CUDA_SUCCESS; }
        return CUDA_ERROR_INVALID_VALUE;
    }
    return CUDA_ERROR_INVALID_VALUE;
}
int cuMemGetAddressRange_v2(unsigned long long *pbase, size_t *psize, unsigned long long dptr) {
    if (pbase) *pbase = dptr;
    if (psize) *psize = 1ULL << 30;
    return 0;
}
CUresult cuMemPoolGetAccess(CUmemAccess_flags *flags, CUmemoryPool pool, CUmemLocation *loc) {
    (void)pool; (void)loc; if (flags) *flags = CU_MEM_ACCESS_FLAGS_PROT_READWRITE; return CUDA_SUCCESS;
}
CUresult cuMemGetAllocationGranularity(size_t *gran, const CUmemAllocationProp *prop, CUmemAllocationGranularity_flags opt) {
    (void)prop; (void)opt; if (gran) *gran = g_vlm_mock_vmm_gran; return CUDA_SUCCESS;
}
CUresult cuMemGetAccess(unsigned long long *flags, const CUmemLocation *loc, CUdeviceptr ptr) {
    (void)loc; (void)ptr;
    if (flags) *flags = (g_vlm_mock_vmm_access_calls++ == 0) ? g_vlm_mock_vmm_access_start : g_vlm_mock_vmm_access_next;
    return CUDA_SUCCESS;
}
CUresult cuTensorMapEncodeTiled(CUtensorMap *tmap, CUtensorMapDataType dt, uint32_t rk, void *ga, const uint64_t *gd,
                                const uint64_t *gs, const uint32_t *bd, const uint32_t *es,
                                CUtensorMapInterleave il, CUtensorMapSwizzle sw, CUtensorMapL2promotion l2,
                                CUtensorMapFloatOOBfill oob) {
    (void)dt; (void)rk; (void)ga; (void)gd; (void)gs; (void)bd; (void)es; (void)il; (void)sw; (void)l2; (void)oob;
    if (tmap) memset(tmap, 0, sizeof(*tmap));
    return CUDA_SUCCESS;
}
int64_t h100_cu_pin_mod(int32_t mod_id, const char *ptx, void *stream) {
    (void)stream; return (ptx && ptx[0]) ? (int64_t)mod_id : -1;
}
int32_t h100_cu_launch(int64_t tok, const char *fn, uint32_t gx, uint32_t gy, uint32_t gz,
                       uint32_t bx, uint32_t by, uint32_t bz, uint32_t sm, void *st, void *pp) {
    (void)fn; (void)gx; (void)gy; (void)gz; (void)bx; (void)by; (void)bz; (void)sm; (void)st; (void)pp;
    ++g_vlm_mock_launch_count;
    return (tok > 0) ? 0 : -1;
}
size_t cublasLtGetVersion(void) { return 120801u; }
int cublasLtCreate(void **h) { if (h) *h = &g_lt_s; return 0; }
int cublasLtDestroy(void *h) { (void)h; return 0; }
int cublasLtMatmulDescCreate(void **d, int c, int s) { (void)c; (void)s; if (d) *d = &g_lt_s; return 0; }
int cublasLtMatmulDescDestroy(void *d) { (void)d; return 0; }
int cublasLtMatmulDescSetAttribute(void *d, int a, const void *b, size_t sz) {
    (void)d; (void)a; (void)b; (void)sz; return 0;
}
int cublasLtMatrixLayoutCreate(void **l, int t, uint64_t r, uint64_t c, int64_t ld) {
    (void)t; (void)r; (void)c; (void)ld; if (l) *l = &g_lt_s; return 0;
}
int cublasLtMatrixLayoutDestroy(void *l) { (void)l; return 0; }
int cublasLtMatmulPreferenceCreate(void **p) { if (p) *p = &g_lt_s; return 0; }
int cublasLtMatmulPreferenceDestroy(void *p) { (void)p; return 0; }
int cublasLtMatmulPreferenceSetAttribute(void *p, int a, const void *b, size_t sz) {
    (void)p; (void)a; (void)b; (void)sz; return 0;
}
int cublasLtMatmulAlgoGetHeuristic(void *h, void *o, void *a, void *b, void *c, void *d,
                                   void *p, int req, void *arr, int *ret) {
    (void)h; (void)o; (void)a; (void)b; (void)c; (void)d; (void)p;
    if (arr && req > 0) memset(arr, 0, 96);
    if (ret) *ret = 1;
    return 0;
}
int cublasLtMatmul(void *h, void *c, const void *al, const void *A, void *Ad, const void *B, void *Bd,
                   const void *be, const void *C, void *Cd, void *D, void *Dd,
                   const void *algo, void *ws, size_t wssz, void *st) {
    (void)h; (void)c; (void)al; (void)A; (void)Ad; (void)B; (void)Bd; (void)be;
    (void)C; (void)Cd; (void)D; (void)Dd; (void)algo; (void)ws; (void)wssz; (void)st;
    return 0;
}
}
