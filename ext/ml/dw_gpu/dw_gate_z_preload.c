/* dw_gate_z_preload.c -- Gate Z Layer 1/2 interposer & -DDW_ABI18_SHIM_ONLY C11 ABI adapter. */
#ifdef DW_ABI18_SHIM_ONLY
#include "alien_dw_gpu_cuda.h"
#include <stdatomic.h>
extern int dw_vec_ivfpq_load_prebuilt_packed(const uint64_t *a);
extern int dw_vec_graph_load_packed(const uint64_t *a);
int32_t dw_atomic_load_i32(const int32_t *p) { return atomic_load_explicit((const _Atomic int32_t *)p, memory_order_acquire); }
void dw_atomic_store_i32(int32_t *p, int32_t v) { atomic_store_explicit((_Atomic int32_t *)p, v, memory_order_release); }
int dw_vec_ivfpq_load_prebuilt(DwEngine *e, uint32_t nl, uint32_t ms, uint32_t mt, uint32_t pn, uint32_t im,
    const float *ct, uint64_t cl, const float *cb, uint64_t cbl, const uint32_t *of, uint64_t ol,
    const uint32_t *ln, uint64_t ll, const uint8_t *cd, uint64_t cdl, const uint32_t *id, uint64_t idl) {
  const uint64_t a[18] = {(uint64_t)(uintptr_t)e, nl, ms, mt, pn, im, (uint64_t)(uintptr_t)ct, cl,
      (uint64_t)(uintptr_t)cb, cbl, (uint64_t)(uintptr_t)of, ol, (uint64_t)(uintptr_t)ln, ll,
      (uint64_t)(uintptr_t)cd, cdl, (uint64_t)(uintptr_t)id, idl};
  return dw_vec_ivfpq_load_prebuilt_packed(a);
}
int dw_vec_graph_load(DwEngine *e, uint32_t deg, uint32_t lm, uint32_t nu, uint32_t ne, uint32_t ent,
    const uint32_t *adj, uint64_t al, const uint32_t *lo, uint64_t ol, const uint32_t *rp, uint64_t rl,
    const uint32_t *ci, uint64_t cl, const uint32_t *ni, uint64_t nl, const uint32_t *dp, uint64_t dl) {
  const uint64_t a[18] = {(uint64_t)(uintptr_t)e, deg, lm, nu, ne, ent, (uint64_t)(uintptr_t)adj, al,
      (uint64_t)(uintptr_t)lo, ol, (uint64_t)(uintptr_t)rp, rl, (uint64_t)(uintptr_t)ci, cl,
      (uint64_t)(uintptr_t)ni, nl, (uint64_t)(uintptr_t)dp, dl};
  return dw_vec_graph_load_packed(a);
}
#else
/* Layer 1 hooks: malloc, calloc, realloc, posix_memalign, aligned_alloc, memalign, valloc, pvalloc, mmap,
 * cudaMalloc*, cudaHostAlloc, cudaHostRegister, cuMemAlloc*, cuMemHostAlloc, cuMemHostRegister_v2,
 * cuMemCreate, cuMemMap, cuMemAddressReserve, cuModuleLoadData[Ex]. */
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include <dlfcn.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>
#include <sys/types.h>

static _Atomic int g_gate_z_armed = 0;
static _Atomic uint64_t g_host_allocs = 0, g_cuda_allocs = 0;
static void* g_host_callers[8];
static size_t g_host_sizes[8];
static __thread int t_in_hook = 0;

void ag_gatez_arm(int on) {
  if (on) {
    atomic_store_explicit(&g_host_allocs, 0, memory_order_release);
    atomic_store_explicit(&g_cuda_allocs, 0, memory_order_release);
  }
  atomic_store_explicit(&g_gate_z_armed, on ? 1 : 0, memory_order_release);
}
uint64_t ag_gatez_host_allocs(void) { return atomic_load_explicit(&g_host_allocs, memory_order_acquire); }
uint64_t ag_gatez_cuda_allocs(void) { return atomic_load_explicit(&g_cuda_allocs, memory_order_acquire); }
void* ag_gatez_host_caller(int i) { return (i >= 0 && i < 8) ? g_host_callers[i] : NULL; }
size_t ag_gatez_host_size(int i) { return (i >= 0 && i < 8) ? g_host_sizes[i] : 0; }
const char* ag_gatez_host_caller_so(int i) {
  if (i < 0 || i >= 8 || !g_host_callers[i]) return "?";
  Dl_info info; t_in_hook = 1; int ok = dladdr(g_host_callers[i], &info); t_in_hook = 0;
  return (ok && info.dli_fname) ? info.dli_fname : "?";
}

static inline void note_host(void* ra, size_t sz) {
  if (atomic_load_explicit(&g_gate_z_armed, memory_order_acquire) && !t_in_hook) {
    uint64_t idx = atomic_fetch_add_explicit(&g_host_allocs, 1, memory_order_relaxed);
    if (idx < 8) { g_host_callers[idx] = ra; g_host_sizes[idx] = sz; }
  }
}
static inline void note_cuda(void) {
  if (atomic_load_explicit(&g_gate_z_armed, memory_order_acquire) && !t_in_hook)
    atomic_fetch_add_explicit(&g_cuda_allocs, 1, memory_order_relaxed);
}

#define GZ_HOST(ret, name, sig, sz_expr, call) \
  ret name sig { \
    static ret (*real_fn) sig = NULL; \
    if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, #name); t_in_hook = 0; } \
    note_host(__builtin_return_address(0), (sz_expr)); \
    return real_fn call; \
  }
#define GZ_CUDA(name, sig, call) \
  int name sig { \
    static int (*real_fn) sig = NULL; \
    if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, #name); t_in_hook = 0; } \
    note_cuda(); \
    return real_fn call; \
  }

void* calloc(size_t nm, size_t sz) {
  static void* (*real_fn)(size_t, size_t) = NULL;
  static char boot_buf[4096];
  if (!real_fn) {
    if (t_in_hook) return boot_buf;
    t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "calloc"); t_in_hook = 0;
  }
  note_host(__builtin_return_address(0), nm * sz);
  return real_fn(nm, sz);
}

GZ_HOST(void*, malloc, (size_t n), n, (n))
GZ_HOST(void*, realloc, (void* p, size_t n), n, (p, n))
GZ_HOST(int, posix_memalign, (void** mp, size_t al, size_t sz), sz, (mp, al, sz))
GZ_HOST(void*, aligned_alloc, (size_t al, size_t sz), sz, (al, sz))
GZ_HOST(void*, memalign, (size_t al, size_t sz), sz, (al, sz))
GZ_HOST(void*, valloc, (size_t n), n, (n))
GZ_HOST(void*, pvalloc, (size_t n), n, (n))
GZ_HOST(void*, mmap, (void* a, size_t l, int pr, int fl, int fd, off_t o), l, (a, l, pr, fl, fd, o))
GZ_CUDA(cudaMalloc, (void** p, size_t n), (p, n))
GZ_CUDA(cudaMallocAsync, (void** p, size_t n, void* st), (p, n, st))
GZ_CUDA(cudaHostAlloc, (void** p, size_t n, unsigned int f), (p, n, f))
GZ_CUDA(cudaMallocHost, (void** p, size_t n), (p, n))
GZ_CUDA(cudaHostRegister, (void* p, size_t n, unsigned int f), (p, n, f))
GZ_CUDA(cudaMallocManaged, (void** p, size_t n, unsigned int f), (p, n, f))
GZ_CUDA(cudaMallocPitch, (void** p, size_t* pitch, size_t w, size_t h), (p, pitch, w, h))
GZ_CUDA(cuMemAlloc_v2, (uint64_t* p, size_t n), (p, n))
GZ_CUDA(cuMemAllocAsync, (uint64_t* p, size_t n, void* st), (p, n, st))
GZ_CUDA(cuMemAllocHost_v2, (void** p, size_t n), (p, n))
GZ_CUDA(cuMemHostAlloc, (void** p, size_t n, unsigned int f), (p, n, f))
GZ_CUDA(cuMemHostRegister_v2, (void* p, size_t n, unsigned int f), (p, n, f))
GZ_CUDA(cuMemAllocManaged, (uint64_t* p, size_t n, unsigned int f), (p, n, f))
GZ_CUDA(cuMemAllocPitch_v2, (uint64_t* p, size_t* pitch, size_t w, size_t h, unsigned int esz), (p, pitch, w, h, esz))
GZ_CUDA(cuMemCreate, (uint64_t* h, size_t n, const void* prop, uint64_t f), (h, n, prop, f))
GZ_CUDA(cuMemMap, (uint64_t ptr, size_t n, size_t off, uint64_t h, uint64_t f), (ptr, n, off, h, f))
GZ_CUDA(cuMemAddressReserve, (uint64_t* ptr, size_t n, size_t align, uint64_t addr, uint64_t f), (ptr, n, align, addr, f))
GZ_CUDA(cuModuleLoadData, (void** m, const void* img), (m, img))
GZ_CUDA(cuModuleLoadDataEx, (void** m, const void* img, unsigned int n, void* o, void** ov), (m, img, n, o, ov))

/* Optional Layer-2 CUPTI driver-callback + MEMORY2 activity monitor via dlopen. */
typedef int (*cupti_sub_fn)(void**, void (*)(void*, unsigned, unsigned, const void*), void*);
typedef int (*cupti_en_dom_fn)(unsigned, void*, unsigned);
typedef int (*cupti_reg_fn)(void (*)(uint8_t**, size_t*, size_t*), void (*)(void*, uint32_t, uint8_t*, size_t, size_t));
typedef int (*cupti_act_fn)(unsigned);
typedef int (*cupti_next_fn)(uint8_t*, size_t, uint32_t**);
typedef int (*cupti_flush_fn)(uint32_t);
typedef int (*cupti_drop_fn)(void*, uint32_t, size_t*);

static _Atomic int g_cupti_on = 0, g_cupti_ok = 0;
static _Atomic uint64_t g_cupti_cbs = 0, g_cupti_mem2 = 0, g_cupti_errs = 0;
static _Atomic int g_cbuf_used[4];
static uint8_t g_cbufs[4][262144] __attribute__((aligned(16)));
static cupti_next_fn g_fn_next = NULL;
static cupti_flush_fn g_fn_flush = NULL;
static cupti_drop_fn g_fn_drop = NULL;

static void gz_cbuf_req(uint8_t** b, size_t* s, size_t* m) {
  for (int i = 0; i < 4; ++i) {
    int e = 0;
    if (atomic_compare_exchange_strong(&g_cbuf_used[i], &e, 1)) { *b = g_cbufs[i]; *s = sizeof(g_cbufs[i]); *m = 0; return; }
  }
  atomic_fetch_add(&g_cupti_errs, 1); *b = NULL; *s = 0; *m = 0;
}
static void gz_cbuf_done(void* ctx, uint32_t sid, uint8_t* b, size_t sz, size_t vsz) {
  (void)ctx; (void)sid; (void)sz;
  uint32_t* rec = NULL; int st = 0;
  while (g_fn_next && (st = g_fn_next(b, vsz, &rec)) == 0) {
    if (rec && rec[0] == 49u && rec[1] == 1u && atomic_load(&g_cupti_on)) atomic_fetch_add(&g_cupti_mem2, 1);
  }
  if (st != 12) atomic_fetch_add(&g_cupti_errs, 1);
  for (int i = 0; i < 4; ++i) if (b == g_cbufs[i]) { atomic_store(&g_cbuf_used[i], 0); break; }
}
static void gz_cupti_cb(void* ud, unsigned dom, unsigned id, const void* data) {
  (void)ud;
  if (!atomic_load(&g_cupti_on) || !data || *(const unsigned*)data != 0u) return;
  if (dom == 1u && (id == 243u || id == 598u || id == 294u || id == 549u || id == 19u || id == 20u))
    atomic_fetch_add(&g_cupti_cbs, 1);
}
static void gz_cupti_check_rc(int flush_rc, int drop_rc, size_t dropped) {
  if (flush_rc != 0) atomic_fetch_add(&g_cupti_errs, 1);
  if (drop_rc != 0) atomic_fetch_add(&g_cupti_errs, 1);
  else if (dropped > 0) atomic_fetch_add(&g_cupti_errs, dropped);
}
int ag_gatez_cupti_init(void) {
  if (atomic_load(&g_cupti_ok)) return 1;
  t_in_hook = 1;
  void* h = dlopen("libcupti.so", RTLD_LAZY);
  if (!h) h = dlopen("libcupti.so.13", RTLD_LAZY);
  if (!h) h = dlopen("libcupti.so.12", RTLD_LAZY);
  if (!h) { t_in_hook = 0; return 0; }
  cupti_sub_fn sub = (cupti_sub_fn)dlsym(h, "cuptiSubscribe");
  cupti_en_dom_fn en = (cupti_en_dom_fn)dlsym(h, "cuptiEnableDomain");
  cupti_reg_fn reg = (cupti_reg_fn)dlsym(h, "cuptiActivityRegisterCallbacks");
  cupti_act_fn act = (cupti_act_fn)dlsym(h, "cuptiActivityEnable");
  g_fn_next = (cupti_next_fn)dlsym(h, "cuptiActivityGetNextRecord");
  g_fn_flush = (cupti_flush_fn)dlsym(h, "cuptiActivityFlushAll");
  g_fn_drop = (cupti_drop_fn)dlsym(h, "cuptiActivityGetNumDroppedRecords");
  void* sh = NULL;
  int ok = (sub && en && reg && act && g_fn_next && g_fn_flush && g_fn_drop &&
            sub(&sh, gz_cupti_cb, NULL) == 0 && en(1, sh, 1) == 0 &&
            reg(gz_cbuf_req, gz_cbuf_done) == 0 && act(49) == 0);
  t_in_hook = 0;
  if (ok) atomic_store(&g_cupti_ok, 1);
  return ok;
}
static int g_inj_on = 0, g_inj_fr = 0, g_inj_drc = 0; static size_t g_inj_dr = 0;
void ag_gatez_cupti_arm(int on) {
  int inj = g_inj_on; if (!atomic_load(&g_cupti_ok) && !inj) return;
  if (on) {
    atomic_store(&g_cupti_cbs, 0); atomic_store(&g_cupti_mem2, 0); atomic_store(&g_cupti_errs, 0);
    t_in_hook = 1; int fr = inj ? g_inj_fr : g_fn_flush(1); t_in_hook = 0;
    if (fr != 0) atomic_fetch_add(&g_cupti_errs, 1);
    atomic_store(&g_cupti_on, 1);
  } else {
    t_in_hook = 1; size_t dr = inj ? g_inj_dr : 0;
    int fr = inj ? g_inj_fr : g_fn_flush(1), drc = inj ? g_inj_drc : g_fn_drop(NULL, 0, &dr);
    t_in_hook = 0; gz_cupti_check_rc(fr, drc, dr); atomic_store(&g_cupti_on, 0);
  }
}
void ag_gatez_cupti_inject_rc(int on, int fr, int drc, uint64_t dr) { g_inj_on = on; g_inj_fr = fr; g_inj_drc = drc; g_inj_dr = (size_t)dr; }
uint64_t ag_gatez_cupti_cbs(void) { return atomic_load(&g_cupti_cbs); }
uint64_t ag_gatez_cupti_mem2(void) { return atomic_load(&g_cupti_mem2); }
uint64_t ag_gatez_cupti_errs(void) { return atomic_load(&g_cupti_errs); }
#endif
