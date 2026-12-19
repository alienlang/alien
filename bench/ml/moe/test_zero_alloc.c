/* AlienMoE Gate 4: Zero-Allocation Steady-State Verification Harness.
 * Uses ELF global symbol interposition (-rdynamic + dlsym(RTLD_NEXT, ...)) to
 * intercept malloc/calloc/realloc/posix_memalign/cudaMalloc/cudaMallocAsync/
 * cudaHostAlloc/cuMemAlloc_v2 across BOTH the executable AND all loaded shared
 * libraries (libalien_moe, libcudart, libcuda). Includes an indirect DSO
 * positive control (dlopen'd shared library) proving allocations originating
 * inside shared libraries are caught, then asserts strictly 0 allocations across
 * 100 steady-state eager rounds and 100 CUDA Graph replays covering forward,
 * forward_routed, and gate_dispatch (armed through stream synchronization).
 */
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include "alien_moe_cuda.h"
#include <cuda.h>
#include <cuda_runtime.h>
#include <dlfcn.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static atomic_int g_armed = 0;
static atomic_int g_host_hits = 0;
static atomic_int g_cudart_hits = 0;
static atomic_int g_driver_hits = 0;
static atomic_int g_getproc_hits = 0;
static __thread int t_in_hook = 0;

static void reset_hits(void) {
    atomic_store(&g_host_hits, 0);
    atomic_store(&g_cudart_hits, 0);
    atomic_store(&g_driver_hits, 0);
    atomic_store(&g_getproc_hits, 0);
}
static int total_hits(void) {
    return atomic_load(&g_host_hits) + atomic_load(&g_cudart_hits) +
           atomic_load(&g_driver_hits) + atomic_load(&g_getproc_hits);
}

/* Tiny static fallback for calloc during initial dlsym bootstrap. */
static uint8_t g_boot_buf[16384];
static atomic_size_t g_boot_off = 0;

typedef void *(*fn_malloc_t)(size_t);
typedef void *(*fn_calloc_t)(size_t, size_t);
typedef void *(*fn_realloc_t)(void *, size_t);
typedef int (*fn_posix_memalign_t)(void **, size_t, size_t);
typedef void (*fn_free_t)(void *);
typedef cudaError_t (*fn_cudaMalloc_t)(void **, size_t);
typedef cudaError_t (*fn_cudaMallocAsync_t)(void **, size_t, cudaStream_t);
typedef cudaError_t (*fn_cudaMallocFromPoolAsync_t)(void **, size_t, cudaMemPool_t, cudaStream_t);
typedef cudaError_t (*fn_cudaHostAlloc_t)(void **, size_t, unsigned int);
typedef cudaError_t (*fn_cudaMallocManaged_t)(void **, size_t, unsigned int);
typedef CUresult (*fn_cuMemAlloc_v2_t)(CUdeviceptr *, size_t);
typedef CUresult (*fn_cuMemAllocAsync_t)(CUdeviceptr *, size_t, CUstream);
typedef CUresult (*fn_cuMemAllocFromPoolAsync_t)(CUdeviceptr *, size_t, CUmemoryPool, CUstream);
typedef CUresult (*fn_cuMemCreate_t)(CUmemGenericAllocationHandle *, size_t, const CUmemAllocationProp *, unsigned long long);
typedef CUresult (*fn_cuMemAddressReserve_t)(CUdeviceptr *, size_t, size_t, CUdeviceptr, unsigned long long);
typedef CUresult (*fn_cuMemMap_t)(CUdeviceptr, size_t, size_t, CUmemGenericAllocationHandle, unsigned long long);
typedef CUresult (*fn_cuMemAllocHost_v2_t)(void **, size_t);
typedef CUresult (*fn_cuMemHostAlloc_t)(void **, size_t, unsigned int);
typedef CUresult (*fn_cuMemAllocManaged_t)(CUdeviceptr *, size_t, unsigned int);
typedef CUresult (*fn_cuGetProcAddress_t)(const char *, void **, int, cuuint64_t);
typedef CUresult (*fn_cuGetProcAddress_v2_t)(const char *, void **, int, cuuint64_t, CUdriverProcAddressQueryResult *);

static fn_malloc_t real_malloc = NULL;
static fn_calloc_t real_calloc = NULL;
static fn_realloc_t real_realloc = NULL;
static fn_posix_memalign_t real_posix_memalign = NULL;
static fn_free_t real_free = NULL;
static fn_cudaMalloc_t real_cudaMalloc = NULL;
static fn_cudaMallocAsync_t real_cudaMallocAsync = NULL;
static fn_cudaMallocFromPoolAsync_t real_cudaMallocFromPoolAsync = NULL;
static fn_cudaHostAlloc_t real_cudaHostAlloc = NULL;
static fn_cudaMallocManaged_t real_cudaMallocManaged = NULL;
static fn_cuMemAlloc_v2_t real_cuMemAlloc_v2 = NULL;
static fn_cuMemAllocAsync_t real_cuMemAllocAsync = NULL;
static fn_cuMemAllocFromPoolAsync_t real_cuMemAllocFromPoolAsync = NULL;
static fn_cuMemCreate_t real_cuMemCreate = NULL;
static fn_cuMemAddressReserve_t real_cuMemAddressReserve = NULL;
static fn_cuMemMap_t real_cuMemMap = NULL;
static fn_cuMemAllocHost_v2_t real_cuMemAllocHost_v2 = NULL;
static fn_cuMemHostAlloc_t real_cuMemHostAlloc = NULL;
static fn_cuMemAllocManaged_t real_cuMemAllocManaged = NULL;
static _Atomic(void *) real_cuGetProcAddress = NULL;
static _Atomic(void *) real_cuGetProcAddress_v2 = NULL;

static void init_hooks(void) {
    if (real_malloc) return;
    t_in_hook = 1;
    real_malloc = (fn_malloc_t)dlsym(RTLD_NEXT, "malloc");
    real_calloc = (fn_calloc_t)dlsym(RTLD_NEXT, "calloc");
    real_realloc = (fn_realloc_t)dlsym(RTLD_NEXT, "realloc");
    real_posix_memalign = (fn_posix_memalign_t)dlsym(RTLD_NEXT, "posix_memalign");
    real_free = (fn_free_t)dlsym(RTLD_NEXT, "free");
    t_in_hook = 0;
}

void *malloc(size_t n) {
    if (!real_malloc) init_hooks();
    if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_host_hits, 1);
    return real_malloc(n);
}
void *calloc(size_t nm, size_t sz) {
    if (!real_calloc) {
        if (t_in_hook) {
            size_t total = (nm * sz + 15u) & ~15u;
            size_t off = atomic_fetch_add(&g_boot_off, total);
            if (off + total <= sizeof(g_boot_buf)) {
                memset(g_boot_buf + off, 0, total);
                return g_boot_buf + off;
            }
            return NULL;
        }
        init_hooks();
    }
    if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_host_hits, 1);
    return real_calloc(nm, sz);
}
void *realloc(void *p, size_t n) {
    if (!real_realloc) init_hooks();
    if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_host_hits, 1);
    return real_realloc(p, n);
}
int posix_memalign(void **memptr, size_t alignment, size_t size) {
    if (!real_posix_memalign) init_hooks();
    if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_host_hits, 1);
    return real_posix_memalign(memptr, alignment, size);
}
void free(void *p) {
    if (!p) return;
    if ((uint8_t *)p >= g_boot_buf && (uint8_t *)p < g_boot_buf + sizeof(g_boot_buf)) return;
    if (!real_free) init_hooks();
    real_free(p);
}
cudaError_t cudaMalloc(void **p, size_t n) {
    if (!real_cudaMalloc) {
        t_in_hook = 1;
        real_cudaMalloc = (fn_cudaMalloc_t)dlsym(RTLD_NEXT, "cudaMalloc");
        t_in_hook = 0;
    }
    if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_cudart_hits, 1);
    return real_cudaMalloc(p, n);
}
cudaError_t cudaMallocAsync(void **p, size_t n, cudaStream_t st) {
    if (!real_cudaMallocAsync) {
        t_in_hook = 1;
        real_cudaMallocAsync = (fn_cudaMallocAsync_t)dlsym(RTLD_NEXT, "cudaMallocAsync");
        t_in_hook = 0;
    }
    if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_cudart_hits, 1);
    return real_cudaMallocAsync(p, n, st);
}
cudaError_t cudaHostAlloc(void **p, size_t n, unsigned int flags) {
    if (!real_cudaHostAlloc) {
        t_in_hook = 1;
        real_cudaHostAlloc = (fn_cudaHostAlloc_t)dlsym(RTLD_NEXT, "cudaHostAlloc");
        t_in_hook = 0;
    }
    if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_cudart_hits, 1);
    return real_cudaHostAlloc(p, n, flags);
}
CUresult cuMemAlloc_v2(CUdeviceptr *p, size_t n) {
    if (!real_cuMemAlloc_v2) {
        t_in_hook = 1;
        real_cuMemAlloc_v2 = (fn_cuMemAlloc_v2_t)dlsym(RTLD_NEXT, "cuMemAlloc_v2");
        t_in_hook = 0;
    }
    if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_driver_hits, 1);
    return real_cuMemAlloc_v2(p, n);
}
cudaError_t cudaMallocFromPoolAsync(void **p, size_t n, cudaMemPool_t pool, cudaStream_t st) {
    if (!real_cudaMallocFromPoolAsync) {
        t_in_hook = 1;
        real_cudaMallocFromPoolAsync = (fn_cudaMallocFromPoolAsync_t)dlsym(RTLD_NEXT, "cudaMallocFromPoolAsync");
        t_in_hook = 0;
    }
    if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_cudart_hits, 1);
    return real_cudaMallocFromPoolAsync(p, n, pool, st);
}
cudaError_t cudaMallocManaged(void **p, size_t n, unsigned int flags) {
    if (!real_cudaMallocManaged) {
        t_in_hook = 1;
        real_cudaMallocManaged = (fn_cudaMallocManaged_t)dlsym(RTLD_NEXT, "cudaMallocManaged");
        t_in_hook = 0;
    }
    if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_cudart_hits, 1);
    return real_cudaMallocManaged(p, n, flags);
}
CUresult cuMemAllocAsync(CUdeviceptr *p, size_t n, CUstream st) {
    if (!real_cuMemAllocAsync) {
        t_in_hook = 1;
        real_cuMemAllocAsync = (fn_cuMemAllocAsync_t)dlsym(RTLD_NEXT, "cuMemAllocAsync");
        t_in_hook = 0;
    }
    if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_driver_hits, 1);
    return real_cuMemAllocAsync(p, n, st);
}
CUresult cuMemAllocFromPoolAsync(CUdeviceptr *p, size_t n, CUmemoryPool pool, CUstream st) {
    if (!real_cuMemAllocFromPoolAsync) {
        t_in_hook = 1;
        real_cuMemAllocFromPoolAsync = (fn_cuMemAllocFromPoolAsync_t)dlsym(RTLD_NEXT, "cuMemAllocFromPoolAsync");
        t_in_hook = 0;
    }
    if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_driver_hits, 1);
    return real_cuMemAllocFromPoolAsync(p, n, pool, st);
}
CUresult cuMemCreate(CUmemGenericAllocationHandle *h, size_t n, const CUmemAllocationProp *prop, unsigned long long flags) {
    if (!real_cuMemCreate) {
        t_in_hook = 1;
        real_cuMemCreate = (fn_cuMemCreate_t)dlsym(RTLD_NEXT, "cuMemCreate");
        t_in_hook = 0;
    }
    if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_driver_hits, 1);
    return real_cuMemCreate(h, n, prop, flags);
}
CUresult cuMemAddressReserve(CUdeviceptr *ptr, size_t size, size_t align, CUdeviceptr addr, unsigned long long flags) {
    if (!real_cuMemAddressReserve) {
        t_in_hook = 1;
        real_cuMemAddressReserve = (fn_cuMemAddressReserve_t)dlsym(RTLD_NEXT, "cuMemAddressReserve");
        t_in_hook = 0;
    }
    if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_driver_hits, 1);
    return real_cuMemAddressReserve(ptr, size, align, addr, flags);
}
CUresult cuMemMap(CUdeviceptr ptr, size_t size, size_t off, CUmemGenericAllocationHandle h, unsigned long long flags) {
    if (!real_cuMemMap) {
        t_in_hook = 1;
        real_cuMemMap = (fn_cuMemMap_t)dlsym(RTLD_NEXT, "cuMemMap");
        t_in_hook = 0;
    }
    if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_driver_hits, 1);
    return real_cuMemMap(ptr, size, off, h, flags);
}
CUresult cuMemAllocHost_v2(void **p, size_t n) {
    if (!real_cuMemAllocHost_v2) {
        t_in_hook = 1;
        real_cuMemAllocHost_v2 = (fn_cuMemAllocHost_v2_t)dlsym(RTLD_NEXT, "cuMemAllocHost_v2");
        t_in_hook = 0;
    }
    if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_driver_hits, 1);
    return real_cuMemAllocHost_v2(p, n);
}
CUresult cuMemHostAlloc(void **p, size_t n, unsigned int flags) {
    if (!real_cuMemHostAlloc) {
        t_in_hook = 1;
        real_cuMemHostAlloc = (fn_cuMemHostAlloc_t)dlsym(RTLD_NEXT, "cuMemHostAlloc");
        t_in_hook = 0;
    }
    if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_driver_hits, 1);
    return real_cuMemHostAlloc(p, n, flags);
}
CUresult cuMemAllocManaged(CUdeviceptr *p, size_t n, unsigned int flags) {
    if (!real_cuMemAllocManaged) {
        t_in_hook = 1;
        real_cuMemAllocManaged = (fn_cuMemAllocManaged_t)dlsym(RTLD_NEXT, "cuMemAllocManaged");
        t_in_hook = 0;
    }
    if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_driver_hits, 1);
    return real_cuMemAllocManaged(p, n, flags);
}

/* Per-ABI-variant / per-stream-mode exact function-pointer preserving trampolines for cuGetProcAddress.
 * Lock-free acquire read path + mutex-serialized immutable release publication + fail-closed exhaustion. */
static pthread_mutex_t g_tramp_mu = PTHREAD_MUTEX_INITIALIZER;
static atomic_int g_slot_exhausted = 0;
typedef CUresult (*fn_cuMemAlloc_v1_t)(unsigned int *, unsigned int);
typedef CUresult (*fn_cuMemAllocHost_v1_t)(void **, unsigned int);
#define AMOE_SLOTS 8
#define DEFINE_TRAMP_TABLE(NAME, RET, ARGS, CALL_ARGS, FNT) \
    static _Atomic(void *) g_real_##NAME[AMOE_SLOTS]; \
    static RET tramp_##NAME##_0 ARGS { if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_getproc_hits, 1); return ((FNT)atomic_load_explicit(&g_real_##NAME[0], memory_order_acquire)) CALL_ARGS; } \
    static RET tramp_##NAME##_1 ARGS { if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_getproc_hits, 1); return ((FNT)atomic_load_explicit(&g_real_##NAME[1], memory_order_acquire)) CALL_ARGS; } \
    static RET tramp_##NAME##_2 ARGS { if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_getproc_hits, 1); return ((FNT)atomic_load_explicit(&g_real_##NAME[2], memory_order_acquire)) CALL_ARGS; } \
    static RET tramp_##NAME##_3 ARGS { if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_getproc_hits, 1); return ((FNT)atomic_load_explicit(&g_real_##NAME[3], memory_order_acquire)) CALL_ARGS; } \
    static RET tramp_##NAME##_4 ARGS { if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_getproc_hits, 1); return ((FNT)atomic_load_explicit(&g_real_##NAME[4], memory_order_acquire)) CALL_ARGS; } \
    static RET tramp_##NAME##_5 ARGS { if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_getproc_hits, 1); return ((FNT)atomic_load_explicit(&g_real_##NAME[5], memory_order_acquire)) CALL_ARGS; } \
    static RET tramp_##NAME##_6 ARGS { if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_getproc_hits, 1); return ((FNT)atomic_load_explicit(&g_real_##NAME[6], memory_order_acquire)) CALL_ARGS; } \
    static RET tramp_##NAME##_7 ARGS { if (!t_in_hook && atomic_load(&g_armed)) atomic_fetch_add(&g_getproc_hits, 1); return ((FNT)atomic_load_explicit(&g_real_##NAME[7], memory_order_acquire)) CALL_ARGS; } \
    static void *const g_tramp_##NAME[AMOE_SLOTS] = { \
        (void *)tramp_##NAME##_0, (void *)tramp_##NAME##_1, (void *)tramp_##NAME##_2, (void *)tramp_##NAME##_3, \
        (void *)tramp_##NAME##_4, (void *)tramp_##NAME##_5, (void *)tramp_##NAME##_6, (void *)tramp_##NAME##_7 }; \
    static void *wrap_##NAME(void *real_fn) { \
        for (int i = 0; i < AMOE_SLOTS; ++i) { \
            void *cur = atomic_load_explicit(&g_real_##NAME[i], memory_order_acquire); \
            if (cur == real_fn) return g_tramp_##NAME[i]; \
            if (cur == NULL) break; \
        } \
        pthread_mutex_lock(&g_tramp_mu); \
        for (int i = 0; i < AMOE_SLOTS; ++i) { \
            void *cur = atomic_load_explicit(&g_real_##NAME[i], memory_order_acquire); \
            if (cur == real_fn) { pthread_mutex_unlock(&g_tramp_mu); return g_tramp_##NAME[i]; } \
            if (cur == NULL) { \
                atomic_store_explicit(&g_real_##NAME[i], real_fn, memory_order_release); \
                pthread_mutex_unlock(&g_tramp_mu); \
                return g_tramp_##NAME[i]; \
            } \
        } \
        pthread_mutex_unlock(&g_tramp_mu); \
        atomic_fetch_add(&g_slot_exhausted, 1); \
        fprintf(stderr, "FAIL-CLOSED: Gate 4 trampoline slot exhaustion in %s\n", #NAME); \
        abort(); \
    }

DEFINE_TRAMP_TABLE(alloc_v1, CUresult, (unsigned int *p, unsigned int n), (p, n), fn_cuMemAlloc_v1_t)
DEFINE_TRAMP_TABLE(alloc_v2, CUresult, (CUdeviceptr *p, size_t n), (p, n), fn_cuMemAlloc_v2_t)
DEFINE_TRAMP_TABLE(alloc_async, CUresult, (CUdeviceptr *p, size_t n, CUstream st), (p, n, st), fn_cuMemAllocAsync_t)
DEFINE_TRAMP_TABLE(alloc_pool, CUresult, (CUdeviceptr *p, size_t n, CUmemoryPool pl, CUstream st), (p, n, pl, st), fn_cuMemAllocFromPoolAsync_t)
DEFINE_TRAMP_TABLE(mem_create, CUresult, (CUmemGenericAllocationHandle *h, size_t n, const CUmemAllocationProp *pr, unsigned long long fl), (h, n, pr, fl), fn_cuMemCreate_t)
DEFINE_TRAMP_TABLE(mem_reserve, CUresult, (CUdeviceptr *p, size_t sz, size_t al, CUdeviceptr a, unsigned long long fl), (p, sz, al, a, fl), fn_cuMemAddressReserve_t)
DEFINE_TRAMP_TABLE(mem_map, CUresult, (CUdeviceptr p, size_t sz, size_t off, CUmemGenericAllocationHandle h, unsigned long long fl), (p, sz, off, h, fl), fn_cuMemMap_t)
DEFINE_TRAMP_TABLE(host_v1, CUresult, (void **p, unsigned int n), (p, n), fn_cuMemAllocHost_v1_t)
DEFINE_TRAMP_TABLE(host_v2, CUresult, (void **p, size_t n), (p, n), fn_cuMemAllocHost_v2_t)
DEFINE_TRAMP_TABLE(host_fl, CUresult, (void **p, size_t n, unsigned int fl), (p, n, fl), fn_cuMemHostAlloc_t)
DEFINE_TRAMP_TABLE(managed, CUresult, (CUdeviceptr *p, size_t n, unsigned int fl), (p, n, fl), fn_cuMemAllocManaged_t)

static void maybe_wrap_driver_proc(const char *sym, void **pfn, int cudaVersion) {
    if (!sym || !pfn || !*pfn) return;
    if (strcmp(sym, "cuMemAlloc") == 0) {
        *pfn = (cudaVersion >= 3020) ? wrap_alloc_v2(*pfn) : wrap_alloc_v1(*pfn);
    } else if (strcmp(sym, "cuMemAlloc_v2") == 0) {
        *pfn = wrap_alloc_v2(*pfn);
    } else if (strcmp(sym, "cuMemAllocAsync") == 0) {
        *pfn = wrap_alloc_async(*pfn);
    } else if (strcmp(sym, "cuMemAllocFromPoolAsync") == 0) {
        *pfn = wrap_alloc_pool(*pfn);
    } else if (strcmp(sym, "cuMemCreate") == 0) {
        *pfn = wrap_mem_create(*pfn);
    } else if (strcmp(sym, "cuMemAddressReserve") == 0) {
        *pfn = wrap_mem_reserve(*pfn);
    } else if (strcmp(sym, "cuMemMap") == 0) {
        *pfn = wrap_mem_map(*pfn);
    } else if (strcmp(sym, "cuMemAllocHost") == 0) {
        *pfn = (cudaVersion >= 3020) ? wrap_host_v2(*pfn) : wrap_host_v1(*pfn);
    } else if (strcmp(sym, "cuMemAllocHost_v2") == 0) {
        *pfn = wrap_host_v2(*pfn);
    } else if (strcmp(sym, "cuMemHostAlloc") == 0) {
        *pfn = wrap_host_fl(*pfn);
    } else if (strcmp(sym, "cuMemAllocManaged") == 0) {
        *pfn = wrap_managed(*pfn);
    }
}

static void *resolve_once_atomic(_Atomic(void *) *slot, const char *sym) {
    void *fn = atomic_load_explicit(slot, memory_order_acquire);
    if (fn) return fn;
    pthread_mutex_lock(&g_tramp_mu);
    fn = atomic_load_explicit(slot, memory_order_relaxed);
    if (!fn) {
        t_in_hook = 1;
        fn = dlsym(RTLD_NEXT, sym);
        t_in_hook = 0;
        if (!fn) { pthread_mutex_unlock(&g_tramp_mu); fprintf(stderr, "FATAL dlsym(%s)\n", sym); abort(); }
        atomic_store_explicit(slot, fn, memory_order_release);
    }
    pthread_mutex_unlock(&g_tramp_mu);
    return fn;
}

#undef cuGetProcAddress
CUresult cuGetProcAddress(const char *symbol, void **pfn, int cudaVersion, cuuint64_t flags) {
    fn_cuGetProcAddress_t real_fn = (fn_cuGetProcAddress_t)resolve_once_atomic(&real_cuGetProcAddress, "cuGetProcAddress");
    CUresult r = real_fn(symbol, pfn, cudaVersion, flags);
    if (r == CUDA_SUCCESS) maybe_wrap_driver_proc(symbol, pfn, cudaVersion);
    return r;
}

CUresult cuGetProcAddress_v2(const char *symbol, void **pfn, int cudaVersion, cuuint64_t flags,
                             CUdriverProcAddressQueryResult *symbolStatus) {
    fn_cuGetProcAddress_v2_t real_fn = (fn_cuGetProcAddress_v2_t)resolve_once_atomic(&real_cuGetProcAddress_v2, "cuGetProcAddress_v2");
    CUresult r = real_fn(symbol, pfn, cudaVersion, flags, symbolStatus);
    if (r == CUDA_SUCCESS) maybe_wrap_driver_proc(symbol, pfn, cudaVersion);
    return r;
}

#define MUST_CUDA(x) do { if ((x) != cudaSuccess) { fprintf(stderr, "CUDA FAIL line %d\n", __LINE__); return 99; } } while (0)

int main(int argc, char **argv) {
    init_hooks();
    int dso_host = 0, dso_cudart = 0, dso_driver = 0, dso_getproc = 0, dso_conc = 0;
    if (argc > 1 && argv[1] && argv[1][0] != '\0') {
        void *dl = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);
        if (!dl) { fprintf(stderr, "FAIL dlopen(%s): %s\n", argv[1], dlerror()); return 8; }
        int (*fn_h)(void) = (int (*)(void))dlsym(dl, "amoe_dso_ctrl_host");
        int (*fn_r)(void) = (int (*)(void))dlsym(dl, "amoe_dso_ctrl_cudart");
        int (*fn_d)(void) = (int (*)(void))dlsym(dl, "amoe_dso_ctrl_driver");
        int (*fn_g)(void) = (int (*)(void))dlsym(dl, "amoe_dso_ctrl_getproc");
        int (*fn_c)(void) = (int (*)(void))dlsym(dl, "amoe_dso_ctrl_concurrent");
        if (!fn_h || !fn_r || !fn_d || !fn_g || !fn_c) { fprintf(stderr, "FAIL dlsym(amoe_dso_ctrl_*)\n"); return 8; }
        MUST_CUDA(cudaFree(0));

        /* Run concurrent 4-thread control FIRST to exercise cold first-use atomic lookup + trampoline publication! */
        reset_hits(); atomic_store(&g_armed, 1); int rc_c = fn_c(); atomic_store(&g_armed, 0);
        dso_conc = atomic_load(&g_getproc_hits);
        reset_hits(); atomic_store(&g_armed, 1); int rc_h = fn_h(); atomic_store(&g_armed, 0);
        dso_host = atomic_load(&g_host_hits);
        reset_hits(); atomic_store(&g_armed, 1); int rc_r = fn_r(); atomic_store(&g_armed, 0);
        dso_cudart = atomic_load(&g_cudart_hits);
        reset_hits(); atomic_store(&g_armed, 1); int rc_d = fn_d(); atomic_store(&g_armed, 0);
        dso_driver = atomic_load(&g_driver_hits);
        reset_hits(); atomic_store(&g_armed, 1); int rc_g = fn_g(); atomic_store(&g_armed, 0);
        dso_getproc = atomic_load(&g_getproc_hits);
        dlclose(dl);
        if (rc_h != 0 || rc_r != 0 || rc_d != 0 || rc_g != 0 || rc_c != 0 ||
            dso_host < 1 || dso_cudart < 1 || dso_driver < 1 || dso_getproc < 1 || dso_conc < 16 ||
            atomic_load(&g_slot_exhausted) != 0) {
            fprintf(stderr, "FAIL per-path DSO positive controls: rc=(%d,%d,%d,%d,%d) hits=(host=%d,cudart=%d,driver=%d,getproc=%d,conc=%d)\n",
                    rc_h, rc_r, rc_d, rc_g, rc_c, dso_host, dso_cudart, dso_driver, dso_getproc, dso_conc);
            return 9;
        }
    }

    AlienMoeConfig c;
    memset(&c, 0, sizeof(c));
    c.struct_size = (uint32_t)sizeof(c);
    c.abi_version = ALIEN_MOE_ABI_VERSION;
    c.device_id = 0; c.max_tokens = 64; c.num_experts = 8; c.top_k = 2;
    c.hidden_dim = 256; c.moe_inter_dim = 256; c.shared_inter_dim = 128;
    c.dtype = AMOE_DTYPE_BF16; c.router_mode = AMOE_ROUTER_SOFTMAX;
    c.renorm = 1; c.routed_scaling_factor = 1.0f; c.norm_eps = 1e-6f;

    AlienMoeEngine *eng = NULL;
    if (alien_moe_create(&c, NULL, 0, &eng) != AMOE_OK) return 1;

    size_t bwgu = 8ull * 512 * 256 * 2, bwd = 8ull * 256 * 256 * 2;
    size_t bwsgu = 256ull * 256 * 2, bwsd = 256ull * 128 * 2;
    void *dwgu, *dwd, *dwsgu, *dwsd, *dx, *dl, *dy, *dxp;
    int32_t *didx, *dcnt, *doff, *dsm;
    float *dw, *dwp, *daux;
    MUST_CUDA(cudaMalloc(&dwgu, bwgu)); MUST_CUDA(cudaMalloc(&dwd, bwd));
    MUST_CUDA(cudaMalloc(&dwsgu, bwsgu)); MUST_CUDA(cudaMalloc(&dwsd, bwsd));
    MUST_CUDA(cudaMalloc(&dx, 64 * 256 * 2)); MUST_CUDA(cudaMalloc(&dl, 64 * 8 * 4));
    MUST_CUDA(cudaMalloc(&dy, 64 * 256 * 2)); MUST_CUDA(cudaMalloc(&dxp, 128 * 256 * 2));
    MUST_CUDA(cudaMalloc((void **)&didx, 128 * 4)); MUST_CUDA(cudaMalloc((void **)&dw, 128 * 4));
    MUST_CUDA(cudaMalloc((void **)&dcnt, 8 * 4)); MUST_CUDA(cudaMalloc((void **)&doff, 9 * 4));
    MUST_CUDA(cudaMalloc((void **)&dsm, 128 * 4)); MUST_CUDA(cudaMalloc((void **)&dwp, 128 * 4));
    MUST_CUDA(cudaMalloc((void **)&daux, 16));
    MUST_CUDA(cudaMemset(dwgu, 0, bwgu)); MUST_CUDA(cudaMemset(dwd, 0, bwd));
    MUST_CUDA(cudaMemset(dwsgu, 0, bwsgu)); MUST_CUDA(cudaMemset(dwsd, 0, bwsd));
    MUST_CUDA(cudaMemset(dx, 0, 64 * 256 * 2)); MUST_CUDA(cudaMemset(dl, 0, 64 * 8 * 4));
    MUST_CUDA(cudaMemset(didx, 0, 128 * 4)); MUST_CUDA(cudaMemset(dw, 0, 128 * 4));

    AlienMoeWeights w;
    memset(&w, 0, sizeof(w));
    w.struct_size = (uint32_t)sizeof(w); w.abi_version = ALIEN_MOE_ABI_VERSION;
    w.w_gate_up = dwgu; w.w_gate_up_bytes = bwgu;
    w.w_down = dwd; w.w_down_bytes = bwd;
    w.w_shared_gu = dwsgu; w.w_shared_gu_bytes = bwsgu;
    w.w_shared_down = dwsd; w.w_shared_down_bytes = bwsd;
    if (alien_moe_set_weights(eng, &w) != AMOE_OK) return 2;

    cudaStream_t st;
    MUST_CUDA(cudaStreamCreateWithFlags(&st, cudaStreamNonBlocking));

    /* Warmup all 3 launching entry points outside steady-state window. */
    for (int i = 0; i < 3; ++i) {
        if (alien_moe_forward(eng, dx, 16 * 512, dl, 16 * 32, 0, dy, 16 * 512, 16, st) != AMOE_OK) return 3;
        if (alien_moe_forward_routed(eng, dx, 16 * 512, didx, 32 * 4, dw, 32 * 4, dy, 16 * 512, 16, st) != AMOE_OK) return 3;
        if (alien_moe_gate_dispatch(eng, dx, 16 * 512, dl, 16 * 32, 0, 16, 0.01f,
                didx, 32 * 4, dw, 32 * 4, dcnt, 8 * 4, doff, 9 * 4,
                dsm, 32 * 4, dwp, 32 * 4, dxp, 32 * 512, daux, 16, st) != AMOE_OK) return 3;
    }
    MUST_CUDA(cudaStreamSynchronize(st));

    /* Direct positive control: prove ELF global interposition catches host + device allocs. */
    reset_hits();
    atomic_store(&g_armed, 1);
    void *volatile pc_h = malloc(64);
    if (pc_h) ((volatile char *)pc_h)[0] = 1;
    void *pc_d = NULL;
    MUST_CUDA(cudaMalloc(&pc_d, 64));
    atomic_store(&g_armed, 0);
    int pc_host = atomic_load(&g_host_hits);
    int pc_dev = atomic_load(&g_cudart_hits);
    free((void *)pc_h);
    cudaFree(pc_d);
    if (pc_host < 1 || pc_dev < 1) {
        fprintf(stderr, "FAIL direct positive control: host_hits=%d cudart_hits=%d\n", pc_host, pc_dev);
        return 9;
    }

    /* 100 steady-state eager rounds across ALL 3 entry points; armed through sync! */
    reset_hits();
    atomic_store(&g_armed, 1);
    for (int i = 0; i < 100; ++i) {
        if (alien_moe_forward(eng, dx, 16 * 512, dl, 16 * 32, 0, dy, 16 * 512, 16, st) != AMOE_OK) return 4;
        if (alien_moe_forward_routed(eng, dx, 16 * 512, didx, 32 * 4, dw, 32 * 4, dy, 16 * 512, 16, st) != AMOE_OK) return 4;
        if (alien_moe_gate_dispatch(eng, dx, 16 * 512, dl, 16 * 32, 0, 16, 0.01f,
                didx, 32 * 4, dw, 32 * 4, dcnt, 8 * 4, doff, 9 * 4,
                dsm, 32 * 4, dwp, 32 * 4, dxp, 32 * 512, daux, 16, st) != AMOE_OK) return 4;
    }
    MUST_CUDA(cudaStreamSynchronize(st));
    atomic_store(&g_armed, 0);
    int eager_hits = total_hits();

    /* Prepared CUDA Graph capturing ALL 3 entry points, replayed 100x; armed through sync! */
    cudaGraph_t gr = NULL; cudaGraphExec_t gex = NULL;
    MUST_CUDA(cudaStreamBeginCapture(st, cudaStreamCaptureModeGlobal));
    if (alien_moe_forward(eng, dx, 16 * 512, dl, 16 * 32, 0, dy, 16 * 512, 16, st) != AMOE_OK) return 5;
    if (alien_moe_forward_routed(eng, dx, 16 * 512, didx, 32 * 4, dw, 32 * 4, dy, 16 * 512, 16, st) != AMOE_OK) return 5;
    if (alien_moe_gate_dispatch(eng, dx, 16 * 512, dl, 16 * 32, 0, 16, 0.01f,
            didx, 32 * 4, dw, 32 * 4, dcnt, 8 * 4, doff, 9 * 4,
            dsm, 32 * 4, dwp, 32 * 4, dxp, 32 * 512, daux, 16, st) != AMOE_OK) return 5;
    MUST_CUDA(cudaStreamEndCapture(st, &gr));
    MUST_CUDA(cudaGraphInstantiate(&gex, gr, 0));

    reset_hits();
    atomic_store(&g_armed, 1);
    for (int i = 0; i < 100; ++i) {
        if (cudaGraphLaunch(gex, st) != cudaSuccess) return 6;
    }
    MUST_CUDA(cudaStreamSynchronize(st));
    atomic_store(&g_armed, 0);
    int graph_hits = total_hits();

    printf("GATE 4 ZERO-ALLOC (ELF-interpose ABI-preserving atomic direct=(%d,%d) dso=(host=%d,cudart=%d,driver=%d,getproc=%d,conc=%d) | 3 entry points, armed through sync): eager_100_allocs=%d, graph_100_allocs=%d\n",
           pc_host, pc_dev, dso_host, dso_cudart, dso_driver, dso_getproc, dso_conc, eager_hits, graph_hits);
    cudaGraphExecDestroy(gex); cudaGraphDestroy(gr); cudaStreamDestroy(st);
    alien_moe_destroy(eng);
    cudaFree(dwgu); cudaFree(dwd); cudaFree(dwsgu); cudaFree(dwsd);
    cudaFree(dx); cudaFree(dl); cudaFree(dy); cudaFree(dxp);
    cudaFree(didx); cudaFree(dw); cudaFree(dcnt); cudaFree(doff);
    cudaFree(dsm); cudaFree(dwp); cudaFree(daux);
    return (eager_hits == 0 && graph_hits == 0 && atomic_load(&g_slot_exhausted) == 0) ? 0 : 10;
}
