/* Zero-CUDA-header C11 CUDA Driver API shim (dlopen("libcuda.so.1")) for Pure-Alien Hopper Batch 1 & 2.
 * Uses CUDA 12.5+ CUlibrary (once-per-process condvar-serialized load into fixed 8-slot table), full
 * entry-to-return PTHREAD_CANCEL_DISABLE (deferred POSIX cancellation only), per-(kernel, dev) >48KB
 * SMEM opt-in cache, exact CUresult propagation (Batch 1), and pinned cuMemFreeAsync cleanup.
 */
#ifndef _POSIX_C_SOURCE
#define _POSIX_C_SOURCE 200809L
#endif
#include <dlfcn.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
typedef int CUresult, CUdevice;
typedef void *CUcontext, *CUlibrary, *CUkernel, *CUfunction, *CUstream;
enum { CU_OK = 0, CU_ERR_NOT_INIT = 3, CU_ERR_CTX_DEAD = 709, MIN_DRV_VER = 12050, MAX_MODS = 8, MAX_FNS = 48, MAX_ARCH = 32, MAX_SMEM_C = 64 };
#define H100_HIDDEN __attribute__((visibility("hidden")))
#define H100_EXPORT __attribute__((visibility("default")))
#ifdef ALIEN_H100_BATCH1
#define H100_TAG "alien_h100_batch1"
#elif defined(ALIEN_H100_DRV_ONLY)
#define H100_TAG "alien_gpu_drv"
#else
#define H100_TAG "alien_h100_batch2"
#endif
#if defined(ALIEN_H100_BATCH1) || defined(ALIEN_H100_DRV_ONLY)
#define H100_UNSUP_RC (-801)
static int32_t drv_err(CUresult rc) { return rc > 0 ? -(int32_t)rc : -999; } static int32_t drv_chk(CUresult rc) { return rc > 0 ? -(int32_t)rc : H100_UNSUP_RC; }
#else
#define H100_UNSUP_RC (-2)
static int32_t drv_err(CUresult rc) { (void)rc; return -10; } static int32_t drv_chk(CUresult rc) { (void)rc; return H100_UNSUP_RC; }
#endif
static pthread_mutex_t g_mu = PTHREAD_MUTEX_INITIALIZER; static pthread_cond_t g_cv = PTHREAD_COND_INITIALIZER; static void *g_lib = NULL; static CUcontext g_prim_ctx = NULL; static int g_tried = 0, g_quiet = 0;
static pthread_mutex_t g_reg_mu = PTHREAD_MUTEX_INITIALIZER; static pthread_cond_t g_reg_cv = PTHREAD_COND_INITIALIZER; static _Alignas(8) unsigned char g_reg_buf[8192];
static _Thread_local CUcontext t_alloc_ctx = NULL;
static CUresult (*f_init)(unsigned), (*f_drv_ver)(int *), (*f_ctx_dev)(int *);
static CUresult (*f_ctx_get)(CUcontext *), (*f_ctx_pop)(CUcontext *), (*f_ctx_push)(CUcontext);
static CUresult (*f_ctx_id)(CUcontext, unsigned long long *), (*f_stream_ctx)(CUstream, CUcontext *);
static CUresult (*f_prim_ret)(CUcontext *, CUdevice), (*f_dev_attr)(int *, int, CUdevice);
static CUresult (*f_lib_load)(CUlibrary *, const void *, int *, void **, unsigned, int *, void **, unsigned);
static CUresult (*f_lib_get_kern)(CUkernel *, CUlibrary, const char *);
static CUresult (*f_launch)(CUfunction, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, CUstream, void **, void **);
static CUresult (*f_alloc_async)(uint64_t *, size_t, CUstream), (*f_free_async)(uint64_t, CUstream);
static CUresult (*f_memset_d8)(uint64_t, unsigned char, size_t, CUstream), (*f_kern_attr)(int, int, CUkernel, CUdevice);
static CUresult (*f_tmap_2d)(void *, int, uint32_t, void *, const uint64_t *, const uint64_t *, const uint32_t *, const uint32_t *, int, int, int, int);
typedef struct { CUcontext ctx; unsigned long long cid; CUresult err; int8_t pushed; } CtxGuard;
typedef struct { CUlibrary lib; int32_t n_fns; int8_t loading; char fn_names[MAX_FNS][64]; CUkernel kerns[MAX_FNS]; } LibSlot;
typedef struct { unsigned long long cid; int32_t is_sm90a; uint64_t tick; } ArchSlot;
typedef struct { CUkernel kern; CUdevice dev; uint32_t smem; } SmemSlot;
static LibSlot g_libs[MAX_MODS]; static ArchSlot g_arch[MAX_ARCH]; static SmemSlot g_smem[MAX_SMEM_C];
static int32_t g_n_arch = 0, g_n_smem = 0; static uint64_t g_tick = 0;
static int cancel_off(void) { int o = 0; (void)pthread_setcancelstate(PTHREAD_CANCEL_DISABLE, &o); return o; }
static void cancel_on(int o) { int tmp = 0; (void)pthread_setcancelstate(o, &tmp); }
static void log_err(const char *op, int32_t rc) { if (!g_quiet) fprintf(stderr, H100_TAG ": %s failed (CUresult=%d)\n", op, rc); }
static void load_sym(void *dst, const char *a, const char *b) { void *p = dlsym(g_lib, a); if (!p && b) p = dlsym(g_lib, b); memcpy(dst, &p, sizeof(p)); }
static void cu_load_syms_locked(void) {
    if (g_tried) return;
    g_tried = 1; const char *q = getenv("ALIEN_H100_QUIET"); g_quiet = (q && q[0] == '1') ? 1 : 0;
    g_lib = dlopen("libcuda.so.1", RTLD_LAZY | RTLD_LOCAL); if (!g_lib) g_lib = dlopen("libcuda.so", RTLD_LAZY | RTLD_LOCAL);
    if (!g_lib) return;
    const struct { void *dst; const char *a, *b; } tab[] = {
        {&f_init, "cuInit", NULL}, {&f_drv_ver, "cuDriverGetVersion", NULL}, {&f_ctx_dev, "cuCtxGetDevice", NULL},
        {&f_ctx_get, "cuCtxGetCurrent", NULL}, {&f_ctx_push, "cuCtxPushCurrent_v2", "cuCtxPushCurrent"},
        {&f_ctx_pop, "cuCtxPopCurrent_v2", "cuCtxPopCurrent"}, {&f_ctx_id, "cuCtxGetId", NULL},
        {&f_stream_ctx, "cuStreamGetCtx", NULL}, {&f_prim_ret, "cuDevicePrimaryCtxRetain", NULL},
        {&f_dev_attr, "cuDeviceGetAttribute", NULL}, {&f_lib_load, "cuLibraryLoadData", NULL},
        {&f_lib_get_kern, "cuLibraryGetKernel", NULL}, {&f_launch, "cuLaunchKernel", NULL},
        {&f_alloc_async, "cuMemAllocAsync", NULL}, {&f_free_async, "cuMemFreeAsync", NULL},
        {&f_memset_d8, "cuMemsetD8Async", NULL}, {&f_kern_attr, "cuKernelSetAttribute", NULL},
        {&f_tmap_2d, "cuTensorMapEncodeTiled", NULL}};
    for (size_t i = 0; i < sizeof(tab) / sizeof(tab[0]); ++i) load_sym(tab[i].dst, tab[i].a, tab[i].b);
}
static int ctx_leave(CtxGuard *g) {
    if (!g->pushed) return 1;
    g->pushed = 0; CUcontext tmp = NULL; CUresult rc = f_ctx_pop ? f_ctx_pop(&tmp) : -10;
    if (rc != CU_OK) { g->err = rc; log_err("cuCtxPopCurrent", rc); return 0; }
    return 1;
}
static int ctx_bind(CUstream stream, CtxGuard *g, int need_id) {
    memset(g, 0, sizeof(*g));
    pthread_mutex_lock(&g_mu); cu_load_syms_locked(); pthread_mutex_unlock(&g_mu);
    if (!f_ctx_get) return 0;
    CUcontext cur = NULL, tgt = NULL; CUresult rc = f_ctx_get(&cur);
    if (rc == CU_ERR_NOT_INIT && f_init && (rc = f_init(0u)) == CU_OK) rc = f_ctx_get(&cur);
    if (rc != CU_OK) { g->err = rc; log_err("cuCtxGetCurrent", rc); return 0; }
    if ((uintptr_t)stream > 2u) {
        if (!f_stream_ctx || (rc = f_stream_ctx(stream, &tgt)) != CU_OK || !tgt) { g->err = rc; log_err("cuStreamGetCtx", rc ? rc : -10); return 0; }
    } else if (!(tgt = cur)) {
        pthread_mutex_lock(&g_mu);
        if (!g_prim_ctx && f_prim_ret) { if ((rc = f_prim_ret(&g_prim_ctx, 0)) != CU_OK) g_prim_ctx = NULL; }
        tgt = g_prim_ctx; pthread_mutex_unlock(&g_mu);
    }
    if (!tgt) { g->err = rc; log_err("cuDevicePrimaryCtxRetain", rc ? rc : -2); return 0; }
    if (tgt != cur) { if (!f_ctx_push || (rc = f_ctx_push(tgt)) != CU_OK) { g->err = rc; log_err("cuCtxPushCurrent", rc ? rc : -10); return 0; } g->pushed = 1; }
    g->ctx = tgt; if (!need_id) return 1;
    unsigned long long cid = 0;
    if (!f_ctx_id || (rc = f_ctx_id(tgt, &cid)) != CU_OK) { (void)ctx_leave(g); g->err = f_ctx_id ? rc : 0; log_err("cuCtxGetId", f_ctx_id ? rc : -2); return 0; }
    g->cid = cid; return 1;
}
static void purge_arch_locked(unsigned long long cid) {
    for (int32_t i = 0; i < g_n_arch; ) if (g_arch[i].cid == cid) g_arch[i] = g_arch[--g_n_arch]; else ++i;
}
static int32_t cu_check_sm90a_i(void *stream) {
    CtxGuard g = {0}; int dver = 0;
    if (!ctx_bind((CUstream)stream, &g, 1)) return drv_chk(g.err);
    CUresult vr = f_drv_ver ? f_drv_ver(&dver) : 999;
    if (vr != CU_OK) { (void)ctx_leave(&g); log_err("cuDriverGetVersion", vr); return drv_err(vr); }
    if (dver < MIN_DRV_VER) { (void)ctx_leave(&g); log_err("cuDriverGetVersion", dver); return H100_UNSUP_RC; }
    pthread_mutex_lock(&g_mu);
    for (int32_t i = 0; i < g_n_arch; ++i) if (g_arch[i].cid == g.cid) {
        g_arch[i].tick = ++g_tick; int32_t ok = g_arch[i].is_sm90a; pthread_mutex_unlock(&g_mu); return ctx_leave(&g) ? (ok ? 0 : H100_UNSUP_RC) : drv_err(g.err);
    }
    pthread_mutex_unlock(&g_mu);
    CUdevice dev = 0; int maj = 0, min_cc = 0;
    CUresult r = (f_ctx_dev && f_dev_attr) ? f_ctx_dev(&dev) : 999;
    if (r == CU_OK) r = f_dev_attr(&maj, 75, dev);
    if (r == CU_OK) r = f_dev_attr(&min_cc, 76, dev);
    if (r != CU_OK) { (void)ctx_leave(&g); log_err("cuDeviceGetAttribute", r); return drv_err(r); }
    int32_t ok = (maj == 9 && min_cc == 0) ? 1 : 0, dst = -1;
    pthread_mutex_lock(&g_mu);
    for (int32_t i = 0; i < g_n_arch; ++i) if (g_arch[i].cid == g.cid) { dst = i; break; }
    if (dst < 0) {
        dst = g_n_arch < MAX_ARCH ? g_n_arch++ : 0;
        if (dst == 0 && g_n_arch == MAX_ARCH) for (int32_t i = 1; i < MAX_ARCH; ++i) if (g_arch[i].tick < g_arch[dst].tick) dst = i;
    }
    g_arch[dst] = (ArchSlot){.cid = g.cid, .is_sm90a = ok, .tick = ++g_tick};
    pthread_mutex_unlock(&g_mu); return ctx_leave(&g) ? (ok ? 0 : H100_UNSUP_RC) : drv_err(g.err);
}
static int64_t cu_pin_mod_i(int32_t mod_id, const char *ptx, void *stream) {
    CtxGuard g = {0};
    if (mod_id <= 0 || mod_id >= MAX_MODS || !ctx_bind((CUstream)stream, &g, 1)) { (void)ctx_leave(&g); return drv_err(g.err); }
    pthread_mutex_lock(&g_mu);
    while (!g_libs[mod_id].lib && g_libs[mod_id].loading) pthread_cond_wait(&g_cv, &g_mu);
    if (g_libs[mod_id].lib) { pthread_mutex_unlock(&g_mu); return ctx_leave(&g) ? (int64_t)mod_id : drv_err(g.err); }
    if (!ptx || !ptx[0]) { pthread_mutex_unlock(&g_mu); return ctx_leave(&g) ? 0 : drv_err(g.err); }
    if (!f_lib_load) { pthread_mutex_unlock(&g_mu); (void)ctx_leave(&g); return drv_err(0); }
    g_libs[mod_id].loading = 1; pthread_mutex_unlock(&g_mu);
    char elog[2048] = {0}; int opts[2] = {5, 6}; void *vals[2] = {(void *)elog, (void *)(uintptr_t)sizeof(elog)};
    CUlibrary lib = NULL; CUresult rc = f_lib_load(&lib, ptx, opts, vals, 2u, NULL, NULL, 0u);
    pthread_mutex_lock(&g_mu);
    if (rc == CU_OK && lib) { g_libs[mod_id].lib = lib; g_libs[mod_id].n_fns = 0; }
    g_libs[mod_id].loading = 0; pthread_cond_broadcast(&g_cv); pthread_mutex_unlock(&g_mu);
    if (rc != CU_OK || !lib) {
        (void)ctx_leave(&g); log_err("cuLibraryLoadData", rc); elog[sizeof(elog) - 1] = '\0';
        if (elog[0] && !g_quiet) { (void)fwrite(elog, 1, strlen(elog), stderr); (void)fputc('\n', stderr); }
        return drv_err(rc);
    }
    return ctx_leave(&g) ? (int64_t)mod_id : drv_err(g.err);
}
static CUresult ensure_smem_optin(CUkernel kern, uint32_t smem) {
    CUdevice dev = 0; CUresult sr = (f_ctx_dev && f_kern_attr) ? f_ctx_dev(&dev) : 999;
    if (sr != CU_OK) return sr;
    pthread_mutex_lock(&g_mu);
    for (int32_t i = 0; i < g_n_smem; ++i) if (g_smem[i].kern == kern && g_smem[i].dev == dev) {
        if (g_smem[i].smem >= smem) { pthread_mutex_unlock(&g_mu); return CU_OK; }
        if ((sr = f_kern_attr(8, (int)smem, kern, dev)) == CU_OK) { g_smem[i].smem = smem; }
        pthread_mutex_unlock(&g_mu); return sr;
    }
    if ((sr = f_kern_attr(8, (int)smem, kern, dev)) == CU_OK && g_n_smem < MAX_SMEM_C)
        g_smem[g_n_smem++] = (SmemSlot){.kern = kern, .dev = dev, .smem = smem};
    pthread_mutex_unlock(&g_mu); return sr;
}
static CUkernel lookup_kern(int64_t tok, const char *fn_name, CUresult *grc) {
    CUkernel k = NULL; *grc = CU_OK; pthread_mutex_lock(&g_mu); LibSlot *s = &g_libs[tok];
    for (int32_t j = 0; s->lib && j < s->n_fns; ++j) if (!strcmp(s->fn_names[j], fn_name)) { k = s->kerns[j]; break; }
    if (s->lib && !k && s->n_fns < MAX_FNS && (*grc = f_lib_get_kern(&k, s->lib, fn_name)) == CU_OK && k) {
        strncpy(s->fn_names[s->n_fns], fn_name, 63); s->fn_names[s->n_fns][63] = '\0'; s->kerns[s->n_fns++] = k;
    }
    pthread_mutex_unlock(&g_mu); return k;
}
static int32_t cu_set_attr_i(int64_t tok, const char *fn, int32_t attr, int32_t val, void *st) {
    CtxGuard g = {0}; CUresult grc = CU_OK, sr = 999; CUdevice dev = 0;
    if (tok <= 0 || tok >= MAX_MODS || !fn || !ctx_bind((CUstream)st, &g, 1) || !f_lib_get_kern || !f_kern_attr || !f_ctx_dev) { (void)ctx_leave(&g); return drv_err(g.err); }
    CUkernel kern = lookup_kern(tok, fn, &grc); if (!kern) { (void)ctx_leave(&g); log_err("cuLibraryGetKernel", grc ? grc : -10); return drv_err(grc); }
    if ((sr = f_ctx_dev(&dev)) == CU_OK) sr = (attr == 8 && val > 0) ? ensure_smem_optin(kern, (uint32_t)val) : f_kern_attr(attr, val, kern, dev);
    int left = ctx_leave(&g); if (sr != CU_OK) { log_err("cuKernelSetAttribute", sr); return drv_err(sr); } return left ? 0 : drv_err(g.err);
}
static int32_t cu_launch_i(int64_t tok, const char *fn, uint32_t gx, uint32_t gy, uint32_t gz, uint32_t bx, uint32_t by, uint32_t bz, uint32_t smem, void *st, void *params) {
    CtxGuard g = {0}; CUresult grc = CU_OK;
    if (tok <= 0 || tok >= MAX_MODS || !fn || !params || !ctx_bind((CUstream)st, &g, 1) || !f_launch || !f_lib_get_kern) { (void)ctx_leave(&g); return drv_err(g.err); }
    CUkernel kern = lookup_kern(tok, fn, &grc); if (!kern) { (void)ctx_leave(&g); log_err("cuLibraryGetKernel", grc ? grc : -10); return drv_err(grc); }
    if (smem > 49152u) { CUresult sr = ensure_smem_optin(kern, smem); if (sr != CU_OK) { (void)ctx_leave(&g); log_err("cuKernelSetAttribute", sr); return drv_err(sr); } }
    CUresult rc = f_launch((CUfunction)kern, gx, gy, gz, bx, by, bz, smem, (CUstream)st, (void **)params, NULL);
    if (rc == CU_ERR_CTX_DEAD) { pthread_mutex_lock(&g_mu); purge_arch_locked(g.cid);
        for (int32_t i = 0; i < g_n_smem; ) if (g_smem[i].kern == kern) g_smem[i] = g_smem[--g_n_smem]; else ++i;
        pthread_mutex_unlock(&g_mu); }
    int left = ctx_leave(&g); if (rc != CU_OK) { log_err("cuLaunchKernel", rc); return drv_err(rc); } return left ? 0 : drv_err(g.err);
}
static uint64_t cu_alloc_async_i(uint64_t bytes, void *stream) {
    CtxGuard g = {0}; uint64_t dptr = 0;
    if (!ctx_bind((CUstream)stream, &g, 0) || !f_alloc_async || !f_free_async) { (void)ctx_leave(&g); return 0ULL; }
    CUresult rc = f_alloc_async(&dptr, (size_t)bytes, (CUstream)stream); int left = ctx_leave(&g);
    if (rc != CU_OK) { log_err("cuMemAllocAsync", rc); return 0ULL; }
    if (!left) {
        if (dptr) {
            CUcontext cur = NULL; int pushed = (!f_ctx_get || f_ctx_get(&cur) != CU_OK || cur != g.ctx) && f_ctx_push && f_ctx_push(g.ctx) == CU_OK;
            CUresult fr = f_free_async(dptr, (CUstream)stream);
            if (pushed && f_ctx_pop) { CUcontext tmp = NULL; (void)f_ctx_pop(&tmp); }
            if (fr != CU_OK) log_err("cuMemFreeAsync(rollback)", fr);
        }
        return 0ULL;
    }
    if (dptr) t_alloc_ctx = g.ctx;
    return dptr;
}
static int32_t cu_free_async_i(uint64_t dptr, void *stream) {
    CtxGuard g = {0}; CUcontext sctx = t_alloc_ctx, cur = NULL; t_alloc_ctx = NULL;
    if (!dptr) return 0;
    if (!f_free_async) return drv_err(0);
    if (sctx) {
        if (!f_ctx_get || f_ctx_get(&cur) != CU_OK || cur != sctx) { if (!f_ctx_push || f_ctx_push(sctx) != CU_OK) { log_err("cuCtxPushCurrent(free)", -10); return drv_err(0); } g.pushed = 1; }
    } else if (!ctx_bind((CUstream)stream, &g, 0)) { (void)ctx_leave(&g); return drv_err(g.err); }
    CUresult rc = f_free_async(dptr, (CUstream)stream); int left = ctx_leave(&g);
    if (rc != CU_OK) { log_err("cuMemFreeAsync", rc); return drv_err(rc); }
    return left ? 0 : drv_err(g.err);
}
static int32_t cu_memset_d8_i(uint64_t dptr, uint32_t val, uint64_t nbytes, void *stream) {
    CtxGuard g = {0}; if (!nbytes) return 0;
    if (!ctx_bind((CUstream)stream, &g, 0) || !f_memset_d8) { (void)ctx_leave(&g); return drv_err(g.err); }
    CUresult rc = f_memset_d8(dptr, (unsigned char)(val & 0xFFu), (size_t)nbytes, (CUstream)stream); int left = ctx_leave(&g);
    if (rc != CU_OK) { log_err("cuMemsetD8Async", rc); return drv_err(rc); }
    return left ? 0 : drv_err(g.err);
}
static int32_t cu_tma_2d_u8_i(void *tmap, uint64_t base, uint64_t rows, uint64_t cols, uint32_t br, uint32_t bc, void *st) {
    CtxGuard g = {0}; if (!tmap || !base || !ctx_bind((CUstream)st, &g, 0) || !f_tmap_2d) { (void)ctx_leave(&g); return drv_err(g.err); }
    uint64_t gd[2] = {cols, rows}, gs[1] = {cols}; uint32_t bd[2] = {bc, br}, es[2] = {1u, 1u};
    CUresult rc = f_tmap_2d(tmap, 0, 2u, (void *)(uintptr_t)base, gd, gs, bd, es, 0, 3, 2, 0); int left = ctx_leave(&g);
    if (rc != CU_OK) { log_err("cuTensorMapEncodeTiled", rc); return -1; }
    return left ? 0 : drv_err(g.err);
}
#define H100_WRAP(T, EXPR) do { int _o = cancel_off(); T _r = (EXPR); cancel_on(_o); return _r; } while (0)
H100_HIDDEN int32_t h100_cu_check_sm90a(void *st) { H100_WRAP(int32_t, cu_check_sm90a_i(st)); }
H100_HIDDEN int64_t h100_cu_pin_mod(int32_t m, const char *p, void *st) { H100_WRAP(int64_t, cu_pin_mod_i(m, p, st)); }
H100_HIDDEN int32_t h100_cu_unpin_mod(int64_t tok) { (void)tok; return 0; }
H100_HIDDEN int32_t h100_cu_launch(int64_t t, const char *fn, uint32_t gx, uint32_t gy, uint32_t gz, uint32_t bx, uint32_t by, uint32_t bz, uint32_t sm, void *st, void *pp) { H100_WRAP(int32_t, cu_launch_i(t, fn, gx, gy, gz, bx, by, bz, sm, st, pp)); }
H100_HIDDEN int32_t h100_cu_set_attr(int64_t t, const char *fn, int32_t a, int32_t v, void *st) { H100_WRAP(int32_t, cu_set_attr_i(t, fn, a, v, st)); }
H100_HIDDEN uint64_t h100_cu_alloc_async(uint64_t b, void *st) { H100_WRAP(uint64_t, cu_alloc_async_i(b, st)); }
H100_HIDDEN int32_t h100_cu_free_async(uint64_t d, void *st, int64_t tok) { (void)tok; H100_WRAP(int32_t, cu_free_async_i(d, st)); }
H100_HIDDEN int32_t h100_cu_memset_d8_async(uint64_t d, uint32_t v, uint64_t n, void *st) { H100_WRAP(int32_t, cu_memset_d8_i(d, v, n, st)); }
H100_HIDDEN int32_t h100_cu_tma_encode_2d_u8(void *tm, uint64_t b, uint64_t r, uint64_t c, uint32_t br, uint32_t bc, void *st) { H100_WRAP(int32_t, cu_tma_2d_u8_i(tm, b, r, c, br, bc, st)); }
H100_HIDDEN void *h100_cu_reg_mu(void) { return &g_reg_mu; }
H100_HIDDEN void *h100_cu_reg_cv(void) { return &g_reg_cv; }
H100_HIDDEN void *h100_cu_reg_buf(void) { return g_reg_buf; }
H100_HIDDEN int32_t h100_cu_cancel_off(void) { return (int32_t)cancel_off(); }
H100_HIDDEN void h100_cu_cancel_on(int32_t old) { cancel_on((int)old); }
#ifdef ALIEN_H100_BATCH1
extern H100_HIDDEN int32_t h100_b1_flash_decode_impl(const void *, const void *, const void *, const int32_t *, void *, float *, float *, const int32_t *, float, void *);
extern H100_HIDDEN int32_t h100_b1_qkv_rope_fwd_impl(const void *, const float *, const float *, const void *, const void *, void *, void *, void *, float *, float *, const int32_t *, void *);
extern H100_HIDDEN int32_t h100_b1_qkv_rope_bwd_impl(const uint64_t *, int64_t, const int32_t *, void *);
extern H100_HIDDEN int32_t h100_b1_kvq_decode_impl(const uint64_t *, const int32_t *, float, void *);
H100_EXPORT int alien_h100_flash_decode(const void *Q, const void *K, const void *V, const int32_t *bt, void *O, float *po, float *pl, int B, int Hq, int Hkv, int Tkv, int S, int ps, int mp, int np, float sc, int f16, int pg, void *st) { int32_t d[10] = {B, Hq, Hkv, Tkv, S, ps, mp, np, f16, pg}; return h100_b1_flash_decode_impl(Q, K, V, bt, O, po, pl, d, sc, st); }
H100_EXPORT int alien_h100_qkv_rope_fwd(const void *qkv, const float *cs, const float *sn, const void *wq, const void *wk, void *qo, void *ko, void *vo, float *qr, float *kr, int nt, int hq, int hkv, int D, int hqk, int sr, void *st) { int32_t d[6] = {nt, hq, hkv, D, hqk, sr}; return h100_b1_qkv_rope_fwd_impl(qkv, cs, sn, wq, wk, qo, ko, vo, qr, kr, d, st); }
H100_EXPORT int alien_h100_qkv_rope_bwd(const void *qkv, const float *cs, const float *sn, const void *wq, const void *wk, const float *qr, const float *kr, const void *dq, const void *dk, const void *dv, void *dqkv, void *dwq, void *dwk, float *dwp, int64_t dwpe, int nt, int hq, int hkv, int D, int hqk, void *st) { uint64_t p[14] = {(uintptr_t)qkv, (uintptr_t)cs, (uintptr_t)sn, (uintptr_t)wq, (uintptr_t)wk, (uintptr_t)qr, (uintptr_t)kr, (uintptr_t)dq, (uintptr_t)dk, (uintptr_t)dv, (uintptr_t)dqkv, (uintptr_t)dwq, (uintptr_t)dwk, (uintptr_t)dwp}; int32_t d[5] = {nt, hq, hkv, D, hqk}; return h100_b1_qkv_rope_bwd_impl(p, dwpe, d, st); }
H100_EXPORT int alien_h100_kvq_decode(const void *Q, const void *kc, const void *vc, const float *ks, const float *vs, const int32_t *bt, const int32_t *cl, void *O, float *po, float *pl, int B, int Hq, int Hkv, int mb, int np, int S, float sc, int fp8, void *st) { uint64_t p[10] = {(uintptr_t)Q, (uintptr_t)kc, (uintptr_t)vc, (uintptr_t)ks, (uintptr_t)vs, (uintptr_t)bt, (uintptr_t)cl, (uintptr_t)O, (uintptr_t)po, (uintptr_t)pl}; int32_t d[7] = {B, Hq, Hkv, mb, np, S, fp8}; return h100_b1_kvq_decode_impl(p, d, sc, st); }
#elif !defined(ALIEN_H100_DRV_ONLY)
extern H100_HIDDEN int32_t h100_b2_varlen_fa_impl(const uint16_t *, const uint16_t *, const uint16_t *, const int32_t *, uint16_t *, int32_t, int32_t, int32_t, int32_t, int32_t, int32_t, const int64_t *, float, int32_t, void *);
H100_EXPORT int32_t alien_h100_embed_varlen_fa_bf16(const uint16_t *Q, const uint16_t *K, const uint16_t *V, const int32_t *cu, uint16_t *O, int32_t B, int32_t Hq, int32_t Hkv, int32_t D, int32_t tt, int32_t msl, int64_t qs, int64_t ks, int64_t vs, float sc, int32_t c, void *st) { int64_t st3[3] = {qs, ks, vs}; return h100_b2_varlen_fa_impl(Q, K, V, cu, O, B, Hq, Hkv, D, tt, msl, st3, sc, c, st); }
#endif
