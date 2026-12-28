/* dw_gate_z_preload.c -- Linker surface of the Gate Z interposer & the -DDW_ABI18_SHIM_ONLY C11 ABI adapter.
 * The two 18-argument adapters stay C because export-c and Typed Alien-S both cap a signature at 16
 * parameters, and the preload hooks stay C for RTLD_NEXT, thread-local re-entry, and callback signatures. */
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
#include <stddef.h>
#include <stdint.h>
#include <sys/types.h>

/* All accounting lives in dw_gate_z_leaves.aln over this 256-byte state slice; the word indices are
 * documented there ([1] host, [2] CUDA, [3] CUPTI on, [4] CUPTI ok, [5..7] callbacks/memory2/errors,
 * [28..31] fault injection). This file keeps only the linker-facing surface. */
#define HIDDEN __attribute__((visibility("hidden")))
extern HIDDEN int64_t dw_gz_arm(void *, int64_t, int64_t); extern HIDDEN int64_t dw_gz_get(void *, int64_t, int64_t);
extern HIDDEN int64_t dw_gz_set(void *, int64_t, int64_t, int64_t); extern HIDDEN int64_t dw_gz_caller(void *, int64_t, int64_t, int64_t);
extern HIDDEN int64_t dw_gz_note_host(void *, int64_t, int64_t, int64_t, int64_t); extern HIDDEN int64_t dw_gz_note_cuda(void *, int64_t, int64_t);
extern HIDDEN int64_t dw_gz_cbuf_req(void *, int64_t); extern HIDDEN int64_t dw_gz_cbuf_done(void *, int64_t, int64_t, int64_t);
extern HIDDEN int64_t dw_gz_rec(void *, int64_t, const void *, int64_t); extern HIDDEN int64_t dw_gz_cb(void *, int64_t, int64_t, int64_t, int64_t);
extern HIDDEN int64_t dw_gz_check_rc(void *, int64_t, int64_t, int64_t, int64_t); extern HIDDEN int64_t dw_gz_cupti_reset(void *, int64_t);
extern HIDDEN int64_t dw_gz_inject(void *, int64_t, int64_t, int64_t, int64_t, int64_t);
static _Alignas(8) uint64_t g_st[32];
static __thread int t_in_hook = 0;
#define L(f, ...) f(g_st, (int64_t)sizeof g_st, ##__VA_ARGS__)

void ag_gatez_arm(int on) { L(dw_gz_arm, on); }
uint64_t ag_gatez_host_allocs(void) { return (uint64_t)L(dw_gz_get, 1); }
uint64_t ag_gatez_cuda_allocs(void) { return (uint64_t)L(dw_gz_get, 2); }
void* ag_gatez_host_caller(int i) { return (void*)(uintptr_t)L(dw_gz_caller, i, 0); }
size_t ag_gatez_host_size(int i) { return (size_t)L(dw_gz_caller, i, 1); }
const char* ag_gatez_host_caller_so(int i) {
  void* ra = ag_gatez_host_caller(i);
  if (!ra) return "?";
  Dl_info info; t_in_hook = 1; int ok = dladdr(ra, &info); t_in_hook = 0;
  return (ok && info.dli_fname) ? info.dli_fname : "?";
}
static inline void note_host(void* ra, size_t sz) { L(dw_gz_note_host, (int64_t)(uintptr_t)ra, (int64_t)sz, t_in_hook); }
static inline void note_cuda(void) { L(dw_gz_note_cuda, t_in_hook); }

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

static uint8_t g_cbufs[4][262144] __attribute__((aligned(16)));
static cupti_next_fn g_fn_next = NULL;
static cupti_flush_fn g_fn_flush = NULL;
static cupti_drop_fn g_fn_drop = NULL;

static void gz_cbuf_req(uint8_t** b, size_t* s, size_t* m) {
  int64_t i = L(dw_gz_cbuf_req);
  *b = i < 0 ? NULL : g_cbufs[i]; *s = i < 0 ? 0 : sizeof(g_cbufs[i]); *m = 0;
}
static void gz_cbuf_done(void* ctx, uint32_t sid, uint8_t* b, size_t sz, size_t vsz) {
  (void)ctx; (void)sid; (void)sz;
  uint32_t* rec = NULL; int st = 0, idx = -1;
  while (g_fn_next && (st = g_fn_next(b, vsz, &rec)) == 0) dw_gz_rec(g_st, sizeof g_st, rec, rec ? 8 : 0);
  for (int i = 0; i < 4; ++i) if (b == g_cbufs[i]) idx = i;
  L(dw_gz_cbuf_done, idx, st);
}
static void gz_cupti_cb(void* ud, unsigned dom, unsigned id, const void* data) {
  (void)ud;
  if (data && L(dw_gz_get, 3)) L(dw_gz_cb, dom, id, *(const unsigned*)data);
}
int ag_gatez_cupti_init(void) {
  if (L(dw_gz_get, 4)) return 1;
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
  if (ok) L(dw_gz_set, 4, 1);
  return ok;
}
void ag_gatez_cupti_arm(int on) {
  int inj = (int)L(dw_gz_get, 28); if (!L(dw_gz_get, 4) && !inj) return;
  if (on) {
    L(dw_gz_cupti_reset);
    t_in_hook = 1; int fr = inj ? (int)L(dw_gz_get, 29) : g_fn_flush(1); t_in_hook = 0;
    L(dw_gz_check_rc, fr, 0, 0);
    L(dw_gz_set, 3, 1);
  } else {
    t_in_hook = 1; size_t dr = inj ? (size_t)L(dw_gz_get, 31) : 0;
    int fr = inj ? (int)L(dw_gz_get, 29) : g_fn_flush(1), drc = inj ? (int)L(dw_gz_get, 30) : g_fn_drop(NULL, 0, &dr);
    t_in_hook = 0; L(dw_gz_check_rc, fr, drc, (int64_t)dr); L(dw_gz_set, 3, 0);
  }
}
void ag_gatez_cupti_inject_rc(int on, int fr, int drc, uint64_t dr) { L(dw_gz_inject, on, fr, drc, (int64_t)dr); }
uint64_t ag_gatez_cupti_cbs(void) { return (uint64_t)L(dw_gz_get, 5); }
uint64_t ag_gatez_cupti_mem2(void) { return (uint64_t)L(dw_gz_get, 6); }
uint64_t ag_gatez_cupti_errs(void) { return (uint64_t)L(dw_gz_get, 7); }
#endif
