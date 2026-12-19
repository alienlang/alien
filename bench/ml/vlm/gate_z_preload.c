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

static void *vlm_resolve_sym(_Atomic uintptr_t *slot, const char *name) {
    uintptr_t p = atomic_load_explicit(slot, memory_order_acquire);
    if (!p) {
        void *sym = dlsym(RTLD_NEXT, name);
        if (sym) {
            p = (uintptr_t)sym;
            atomic_store_explicit(slot, p, memory_order_release);
        }
    }
    return (void *)p;
}

int cudaMalloc(void **p, size_t sz) {
    static _Atomic uintptr_t slot = 0;
    fn_cudaMalloc real_fn = (fn_cudaMalloc)vlm_resolve_sym(&slot, "cudaMalloc");
    if (!real_fn) return 3;
    if (atomic_load(&g_armed)) atomic_fetch_add(&g_hooks[0], 1);
    return real_fn(p, sz);
}
int cudaMallocAsync(void **p, size_t sz, void *st) {
    static _Atomic uintptr_t slot = 0;
    fn_cudaMallocAsync real_fn = (fn_cudaMallocAsync)vlm_resolve_sym(&slot, "cudaMallocAsync");
    if (!real_fn) return 3;
    if (atomic_load(&g_armed)) atomic_fetch_add(&g_hooks[1], 1);
    return real_fn(p, sz, st);
}
int cudaMallocManaged(void **p, size_t sz, unsigned int fl) {
    static _Atomic uintptr_t slot = 0;
    fn_cudaMallocManaged real_fn = (fn_cudaMallocManaged)vlm_resolve_sym(&slot, "cudaMallocManaged");
    if (!real_fn) return 3;
    if (atomic_load(&g_armed)) atomic_fetch_add(&g_hooks[2], 1);
    return real_fn(p, sz, fl);
}
int cudaHostAlloc(void **p, size_t sz, unsigned int fl) {
    static _Atomic uintptr_t slot = 0;
    fn_cudaHostAlloc real_fn = (fn_cudaHostAlloc)vlm_resolve_sym(&slot, "cudaHostAlloc");
    if (!real_fn) return 3;
    if (atomic_load(&g_armed)) atomic_fetch_add(&g_hooks[3], 1);
    return real_fn(p, sz, fl);
}
int cudaMallocHost(void **p, size_t sz) {
    static _Atomic uintptr_t slot = 0;
    fn_cudaMallocHost real_fn = (fn_cudaMallocHost)vlm_resolve_sym(&slot, "cudaMallocHost");
    if (!real_fn) return 3;
    if (atomic_load(&g_armed)) atomic_fetch_add(&g_hooks[4], 1);
    return real_fn(p, sz);
}
int cuMemAlloc_v2(unsigned long long *p, size_t sz) {
    static _Atomic uintptr_t slot = 0;
    fn_cuMemAlloc_v2 real_fn = (fn_cuMemAlloc_v2)vlm_resolve_sym(&slot, "cuMemAlloc_v2");
    if (!real_fn) return 3;
    if (atomic_load(&g_armed)) atomic_fetch_add(&g_hooks[5], 1);
    return real_fn(p, sz);
}
int cuMemCreate(unsigned long long *h, size_t sz, const void *prop, unsigned long long fl) {
    static _Atomic uintptr_t slot = 0;
    fn_cuMemCreate real_fn = (fn_cuMemCreate)vlm_resolve_sym(&slot, "cuMemCreate");
    if (!real_fn) return 3;
    if (atomic_load(&g_armed)) atomic_fetch_add(&g_hooks[6], 1);
    return real_fn(h, sz, prop, fl);
}
int cuMemMap(unsigned long long ptr, size_t sz, size_t off, unsigned long long h, unsigned long long fl) {
    static _Atomic uintptr_t slot = 0;
    fn_cuMemMap real_fn = (fn_cuMemMap)vlm_resolve_sym(&slot, "cuMemMap");
    if (!real_fn) return 3;
    if (atomic_load(&g_armed)) atomic_fetch_add(&g_hooks[7], 1);
    return real_fn(ptr, sz, off, h, fl);
}
