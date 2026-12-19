/* Gate Z LD_PRELOAD Steady-State Allocation Interposer + Per-Hook Positive Control.
 * Intercepts 8 explicit runtime/driver allocation entry points when armed via `vlm_gate_z_arm(1)`:
 *   [0] cudaMalloc       [1] cudaMallocAsync   [2] cudaMallocManaged
 *   [3] cudaHostAlloc    [4] cudaMallocHost
 *   [5] cuMemAlloc_v2    [6] cuMemCreate       [7] cuMemMap
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>

static _Atomic int g_armed = 0;
static _Atomic uint64_t g_hooks[8] = {0, 0, 0, 0, 0, 0, 0, 0};

void vlm_gate_z_arm(int on) {
    if (on) {
        for (int i = 0; i < 8; ++i) atomic_store(&g_hooks[i], 0);
    }
    atomic_store(&g_armed, on);
}

void vlm_gate_z_hook_counts(uint64_t out[8]) {
    if (!out) return;
    for (int i = 0; i < 8; ++i) out[i] = atomic_load(&g_hooks[i]);
}

uint64_t vlm_gate_z_counts(uint64_t *dev, uint64_t *pin, uint64_t *drv) {
    uint64_t h[8];
    vlm_gate_z_hook_counts(h);
    uint64_t a = h[0] + h[1] + h[2];
    uint64_t b = h[3] + h[4];
    uint64_t c = h[5] + h[6] + h[7];
    if (dev) *dev = a;
    if (pin) *pin = b;
    if (drv) *drv = c;
    return a + b + c;
}

typedef int (*fn_cudaMalloc)(void **, size_t);
typedef int (*fn_cudaMallocAsync)(void **, size_t, void *);
typedef int (*fn_cudaMallocManaged)(void **, size_t, unsigned int);
typedef int (*fn_cudaHostAlloc)(void **, size_t, unsigned int);
typedef int (*fn_cudaMallocHost)(void **, size_t);
typedef int (*fn_cuMemAlloc_v2)(unsigned long long *, size_t);
typedef int (*fn_cuMemCreate)(unsigned long long *, size_t, const void *, unsigned long long);
typedef int (*fn_cuMemMap)(unsigned long long, size_t, size_t, unsigned long long, unsigned long long);

int cudaMalloc(void **p, size_t sz) {
    static fn_cudaMalloc real_fn = NULL;
    if (!real_fn) real_fn = (fn_cudaMalloc)dlsym(RTLD_NEXT, "cudaMalloc");
    if (atomic_load(&g_armed)) atomic_fetch_add(&g_hooks[0], 1);
    return real_fn(p, sz);
}
int cudaMallocAsync(void **p, size_t sz, void *st) {
    static fn_cudaMallocAsync real_fn = NULL;
    if (!real_fn) real_fn = (fn_cudaMallocAsync)dlsym(RTLD_NEXT, "cudaMallocAsync");
    if (atomic_load(&g_armed)) atomic_fetch_add(&g_hooks[1], 1);
    return real_fn(p, sz, st);
}
int cudaMallocManaged(void **p, size_t sz, unsigned int fl) {
    static fn_cudaMallocManaged real_fn = NULL;
    if (!real_fn) real_fn = (fn_cudaMallocManaged)dlsym(RTLD_NEXT, "cudaMallocManaged");
    if (atomic_load(&g_armed)) atomic_fetch_add(&g_hooks[2], 1);
    return real_fn(p, sz, fl);
}
int cudaHostAlloc(void **p, size_t sz, unsigned int fl) {
    static fn_cudaHostAlloc real_fn = NULL;
    if (!real_fn) real_fn = (fn_cudaHostAlloc)dlsym(RTLD_NEXT, "cudaHostAlloc");
    if (atomic_load(&g_armed)) atomic_fetch_add(&g_hooks[3], 1);
    return real_fn(p, sz, fl);
}
int cudaMallocHost(void **p, size_t sz) {
    static fn_cudaMallocHost real_fn = NULL;
    if (!real_fn) real_fn = (fn_cudaMallocHost)dlsym(RTLD_NEXT, "cudaMallocHost");
    if (atomic_load(&g_armed)) atomic_fetch_add(&g_hooks[4], 1);
    return real_fn(p, sz);
}
int cuMemAlloc_v2(unsigned long long *p, size_t sz) {
    static fn_cuMemAlloc_v2 real_fn = NULL;
    if (!real_fn) real_fn = (fn_cuMemAlloc_v2)dlsym(RTLD_NEXT, "cuMemAlloc_v2");
    if (atomic_load(&g_armed)) atomic_fetch_add(&g_hooks[5], 1);
    return real_fn(p, sz);
}
int cuMemCreate(unsigned long long *h, size_t sz, const void *prop, unsigned long long fl) {
    static fn_cuMemCreate real_fn = NULL;
    if (!real_fn) real_fn = (fn_cuMemCreate)dlsym(RTLD_NEXT, "cuMemCreate");
    if (atomic_load(&g_armed)) atomic_fetch_add(&g_hooks[6], 1);
    return real_fn(h, sz, prop, fl);
}
int cuMemMap(unsigned long long ptr, size_t sz, size_t off, unsigned long long h, unsigned long long fl) {
    static fn_cuMemMap real_fn = NULL;
    if (!real_fn) real_fn = (fn_cuMemMap)dlsym(RTLD_NEXT, "cuMemMap");
    if (atomic_load(&g_armed)) atomic_fetch_add(&g_hooks[7], 1);
    return real_fn(ptr, sz, off, h, fl);
}
