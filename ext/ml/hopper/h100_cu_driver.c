/* Zero-CUDA-header C11 CUDA Driver API shim (dlopen("libcuda.so.1")) for Pure-Alien Hopper Batch 2.
 * Uses CUDA 12+ context-independent CUlibrary (cuLibraryLoadData + cuLibraryGetKernel) with
 * once-per-process per-slot condvar-serialized loading into a fixed 8-slot direct-indexed static
 * table (O(1) lookup, zero per-context cache, zero eviction, zero repeat loads, zero premature
 * unload of CUDA-Graph-captured kernels, zero dynamic metadata growth), full PTHREAD_CANCEL_DISABLE
 * coverage across every driver entrypoint (deferred cancellation only: PTHREAD_CANCEL_DEFERRED;
 * PTHREAD_CANCEL_ASYNCHRONOUS is unsupported per POSIX and CUDA Driver API), covering dlopen,
 * condvar wait, JIT load, kernel lookup, stderr diagnostics, and CtxGuard pop/rollback, plus
 * fail-closed CUDA>=12.5 & cuCtxGetId checks and thread-local pinned cuMemFreeAsync cleanup.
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
enum { CU_OK = 0, CU_ERR_NOT_INIT = 3, CU_ERR_CTX_DEAD = 709,
       MIN_DRV_VER = 12050, MAX_MODS = 8, MAX_FNS = 16, MAX_ARCH = 32 };
#define H100_HIDDEN __attribute__((visibility("hidden")))
#define H100_EXPORT __attribute__((visibility("default")))
static pthread_mutex_t g_mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t g_cv = PTHREAD_COND_INITIALIZER;
static void *g_lib = NULL; static CUcontext g_prim_ctx = NULL; static int g_tried = 0, g_quiet = 0;
static _Thread_local CUcontext t_alloc_ctx = NULL;
static CUresult (*f_init)(unsigned), (*f_drv_ver)(int *), (*f_ctx_dev)(int *);
static CUresult (*f_ctx_get)(CUcontext *), (*f_ctx_pop)(CUcontext *), (*f_ctx_push)(CUcontext);
static CUresult (*f_ctx_id)(CUcontext, unsigned long long *), (*f_stream_ctx)(CUstream, CUcontext *);
static CUresult (*f_prim_ret)(CUcontext *, CUdevice), (*f_dev_attr)(int *, int, CUdevice);
static CUresult (*f_lib_load)(CUlibrary *, const void *, int *, void **, unsigned, int *, void **, unsigned);
static CUresult (*f_lib_get_kern)(CUkernel *, CUlibrary, const char *);
static CUresult (*f_launch)(CUfunction, unsigned, unsigned, unsigned,
                            unsigned, unsigned, unsigned, unsigned, CUstream, void **, void **);
static CUresult (*f_alloc_async)(uint64_t *, size_t, CUstream), (*f_free_async)(uint64_t, CUstream);

typedef struct { CUcontext ctx; unsigned long long cid; int8_t pushed; } CtxGuard;
typedef struct {
    CUlibrary lib; int32_t n_fns; int8_t loading;
    char fn_names[MAX_FNS][64]; CUkernel kerns[MAX_FNS];
} LibSlot;
typedef struct { unsigned long long cid; int32_t is_sm90a; uint64_t tick; } ArchSlot;
static LibSlot g_libs[MAX_MODS]; static ArchSlot g_arch[MAX_ARCH];
static int32_t g_n_arch = 0; static uint64_t g_tick = 0;

static int cancel_off(void) { int o = 0; (void)pthread_setcancelstate(PTHREAD_CANCEL_DISABLE, &o); return o; }
static void cancel_on(int o) { (void)pthread_setcancelstate(o, NULL); }
static void log_err(const char *op, int32_t rc) {
    if (!g_quiet) fprintf(stderr, "alien_h100_batch2: %s failed (CUresult=%d)\n", op, rc);
}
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
        {&f_alloc_async, "cuMemAllocAsync", NULL}, {&f_free_async, "cuMemFreeAsync", NULL}};
    for (size_t i = 0; i < sizeof(tab) / sizeof(tab[0]); ++i) load_sym(tab[i].dst, tab[i].a, tab[i].b);
}

static int ctx_leave(CtxGuard *g) {
    if (!g->pushed) return 1;
    g->pushed = 0; CUcontext tmp = NULL;
    CUresult rc = f_ctx_pop ? f_ctx_pop(&tmp) : -10;
    if (rc != CU_OK) { log_err("cuCtxPopCurrent", rc); return 0; }
    return 1;
}

static int ctx_bind(CUstream stream, CtxGuard *g, int need_id) {
    memset(g, 0, sizeof(*g));
    pthread_mutex_lock(&g_mu); cu_load_syms_locked(); pthread_mutex_unlock(&g_mu);
    if (!f_ctx_get) return 0;
    CUcontext cur = NULL, tgt = NULL;
    CUresult rc = f_ctx_get(&cur);
    if (rc == CU_ERR_NOT_INIT && f_init && (rc = f_init(0u)) == CU_OK) rc = f_ctx_get(&cur);
    if (rc != CU_OK) { log_err("cuCtxGetCurrent", rc); return 0; }
    if ((uintptr_t)stream > 2u) {
        if (!f_stream_ctx || (rc = f_stream_ctx(stream, &tgt)) != CU_OK || !tgt) {
            log_err("cuStreamGetCtx", rc ? rc : -10); return 0;
        }
    } else if (!(tgt = cur)) {
        pthread_mutex_lock(&g_mu);
        if (!g_prim_ctx && f_prim_ret) {
            if (f_init) (void)f_init(0u);
            if ((rc = f_prim_ret(&g_prim_ctx, 0)) != CU_OK) g_prim_ctx = NULL;
        }
        tgt = g_prim_ctx; pthread_mutex_unlock(&g_mu);
    }
    if (!tgt) { log_err("cuDevicePrimaryCtxRetain", rc ? rc : -2); return 0; }
    if (tgt != cur) {
        if (!f_ctx_push || (rc = f_ctx_push(tgt)) != CU_OK) { log_err("cuCtxPushCurrent", rc ? rc : -10); return 0; }
        g->pushed = 1;
    }
    g->ctx = tgt;
    if (!need_id) return 1;
    unsigned long long cid = 0;
    if (!f_ctx_id || (rc = f_ctx_id(tgt, &cid)) != CU_OK) {
        (void)ctx_leave(g); log_err("cuCtxGetId", f_ctx_id ? rc : -2); return 0;
    }
    g->cid = cid; return 1;
}

static void purge_arch_locked(unsigned long long cid) {
    for (int32_t i = 0; i < g_n_arch; )
        if (g_arch[i].cid == cid) g_arch[i] = g_arch[--g_n_arch]; else ++i;
}

static int32_t cu_check_sm90a_i(void *stream) {
    CtxGuard g = {0};
    if (!ctx_bind((CUstream)stream, &g, 1)) return -2;
    int dver = 0; CUresult vr = f_drv_ver ? f_drv_ver(&dver) : -2;
    if (vr != CU_OK || dver < MIN_DRV_VER) { (void)ctx_leave(&g); log_err("cuDriverGetVersion", vr ? vr : dver); return -2; }
    pthread_mutex_lock(&g_mu);
    for (int32_t i = 0; i < g_n_arch; ++i)
        if (g_arch[i].cid == g.cid) {
            g_arch[i].tick = ++g_tick; int32_t ok = g_arch[i].is_sm90a;
            pthread_mutex_unlock(&g_mu); return (ctx_leave(&g) && ok) ? 0 : -2;
        }
    pthread_mutex_unlock(&g_mu);
    CUdevice dev = 0; int maj = 0, min_cc = 0;
    CUresult r = (f_ctx_dev && f_dev_attr) ? f_ctx_dev(&dev) : -2;
    if (r == CU_OK) r = f_dev_attr(&maj, 75, dev);
    if (r == CU_OK) r = f_dev_attr(&min_cc, 76, dev);
    if (r != CU_OK) { (void)ctx_leave(&g); log_err("cuDeviceGetAttribute", r); return -2; }
    int32_t ok = (maj == 9 && min_cc == 0) ? 1 : 0, dst = -1;
    pthread_mutex_lock(&g_mu);
    for (int32_t i = 0; i < g_n_arch; ++i) if (g_arch[i].cid == g.cid) { dst = i; break; }
    if (dst < 0) {
        dst = g_n_arch < MAX_ARCH ? g_n_arch++ : 0;
        if (dst == 0 && g_n_arch == MAX_ARCH)
            for (int32_t i = 1; i < MAX_ARCH; ++i) if (g_arch[i].tick < g_arch[dst].tick) dst = i;
    }
    g_arch[dst] = (ArchSlot){.cid = g.cid, .is_sm90a = ok, .tick = ++g_tick};
    pthread_mutex_unlock(&g_mu); return (ctx_leave(&g) && ok) ? 0 : -2;
}

static int64_t cu_pin_mod_i(int32_t mod_id, const char *ptx, void *stream) {
    CtxGuard g = {0};
    if (mod_id <= 0 || mod_id >= MAX_MODS || !ctx_bind((CUstream)stream, &g, 1)) { (void)ctx_leave(&g); return -10; }
    pthread_mutex_lock(&g_mu);
    while (!g_libs[mod_id].lib && g_libs[mod_id].loading) pthread_cond_wait(&g_cv, &g_mu);
    if (g_libs[mod_id].lib) { pthread_mutex_unlock(&g_mu); return ctx_leave(&g) ? (int64_t)mod_id : -10; }
    if (!ptx || !ptx[0]) { pthread_mutex_unlock(&g_mu); return ctx_leave(&g) ? 0 : -10; }
    if (!f_lib_load) { pthread_mutex_unlock(&g_mu); (void)ctx_leave(&g); return -10; }
    g_libs[mod_id].loading = 1;
    pthread_mutex_unlock(&g_mu);
    char elog[2048] = {0}; int opts[2] = {5, 6}; void *vals[2] = {(void *)elog, (void *)(uintptr_t)sizeof(elog)};
    CUlibrary lib = NULL; CUresult rc = f_lib_load(&lib, ptx, opts, vals, 2u, NULL, NULL, 0u);
    pthread_mutex_lock(&g_mu);
    if (rc == CU_OK && lib) { g_libs[mod_id].lib = lib; g_libs[mod_id].n_fns = 0; }
    g_libs[mod_id].loading = 0;
    pthread_cond_broadcast(&g_cv);
    pthread_mutex_unlock(&g_mu);
    if (rc != CU_OK || !lib) {
        (void)ctx_leave(&g); log_err("cuLibraryLoadData", rc); elog[sizeof(elog) - 1] = '\0';
        if (elog[0] && !g_quiet) { (void)fwrite(elog, 1, strlen(elog), stderr); (void)fputc('\n', stderr); }
        return -10;
    }
    return ctx_leave(&g) ? (int64_t)mod_id : -10;
}

static int32_t cu_launch_i(int64_t tok, const char *fn_name, uint32_t gx, uint32_t gy, uint32_t gz,
                           uint32_t bx, uint32_t by, uint32_t bz, uint32_t smem, void *stream, void *params) {
    CtxGuard g = {0};
    if (tok <= 0 || tok >= MAX_MODS || !fn_name || !params || !ctx_bind((CUstream)stream, &g, 1) || !f_launch || !f_lib_get_kern) {
        (void)ctx_leave(&g); return -10;
    }
    CUkernel kern = NULL; CUresult grc = CU_OK;
    pthread_mutex_lock(&g_mu);
    LibSlot *s = &g_libs[tok];
    if (s->lib) {
        for (int32_t j = 0; j < s->n_fns; ++j) if (!strcmp(s->fn_names[j], fn_name)) { kern = s->kerns[j]; break; }
        if (!kern && s->n_fns < MAX_FNS) {
            if ((grc = f_lib_get_kern(&kern, s->lib, fn_name)) == CU_OK && kern) {
                strncpy(s->fn_names[s->n_fns], fn_name, 63); s->fn_names[s->n_fns][63] = '\0'; s->kerns[s->n_fns++] = kern;
            }
        }
    }
    pthread_mutex_unlock(&g_mu);
    if (!kern) { (void)ctx_leave(&g); log_err("cuLibraryGetKernel", grc ? grc : -10); return -10; }
    CUresult rc = f_launch((CUfunction)kern, gx, gy, gz, bx, by, bz, smem, (CUstream)stream, (void **)params, NULL);
    if (rc == CU_ERR_CTX_DEAD) { pthread_mutex_lock(&g_mu); purge_arch_locked(g.cid); pthread_mutex_unlock(&g_mu); }
    int left = ctx_leave(&g);
    if (rc != CU_OK) { log_err("cuLaunchKernel", rc); return -10; }
    return left ? 0 : -10;
}

static uint64_t cu_alloc_async_i(uint64_t bytes, void *stream) {
    CtxGuard g = {0}; uint64_t dptr = 0;
    if (!ctx_bind((CUstream)stream, &g, 0) || !f_alloc_async || !f_free_async) { (void)ctx_leave(&g); return 0ULL; }
    CUresult rc = f_alloc_async(&dptr, (size_t)bytes, (CUstream)stream);
    int left = ctx_leave(&g);
    if (rc != CU_OK) { log_err("cuMemAllocAsync", rc); return 0ULL; }
    if (!left) {
        if (dptr) {
            CUcontext cur = NULL; int pushed = 0;
            if (!f_ctx_get || f_ctx_get(&cur) != CU_OK || cur != g.ctx)
                pushed = (f_ctx_push && f_ctx_push(g.ctx) == CU_OK) ? 1 : 0;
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
    if (!f_free_async) return -10;
    if (sctx) {
        if (!f_ctx_get || f_ctx_get(&cur) != CU_OK || cur != sctx) {
            if (!f_ctx_push || f_ctx_push(sctx) != CU_OK) { log_err("cuCtxPushCurrent(free)", -10); return -10; }
            g.pushed = 1;
        }
    } else if (!ctx_bind((CUstream)stream, &g, 0)) { (void)ctx_leave(&g); return -10; }
    CUresult rc = f_free_async(dptr, (CUstream)stream); int left = ctx_leave(&g);
    if (rc != CU_OK) { log_err("cuMemFreeAsync", rc); return -10; }
    return left ? 0 : -10;
}

H100_HIDDEN int32_t h100_cu_check_sm90a(void *st) { int o = cancel_off(); int32_t r = cu_check_sm90a_i(st); cancel_on(o); return r; }
H100_HIDDEN int64_t h100_cu_pin_mod(int32_t m, const char *p, void *st) { int o = cancel_off(); int64_t r = cu_pin_mod_i(m, p, st); cancel_on(o); return r; }
H100_HIDDEN int32_t h100_cu_unpin_mod(int64_t tok) { (void)tok; return 0; }
H100_HIDDEN int32_t h100_cu_launch(int64_t t, const char *fn, uint32_t gx, uint32_t gy, uint32_t gz,
                                   uint32_t bx, uint32_t by, uint32_t bz, uint32_t sm, void *st, void *pp) {
    int o = cancel_off(); int32_t r = cu_launch_i(t, fn, gx, gy, gz, bx, by, bz, sm, st, pp); cancel_on(o); return r;
}
H100_HIDDEN uint64_t h100_cu_alloc_async(uint64_t b, void *st) { int o = cancel_off(); uint64_t r = cu_alloc_async_i(b, st); cancel_on(o); return r; }
H100_HIDDEN int32_t h100_cu_free_async(uint64_t d, void *st, int64_t tok) { (void)tok; int o = cancel_off(); int32_t r = cu_free_async_i(d, st); cancel_on(o); return r; }
extern H100_HIDDEN int32_t h100_b2_varlen_fa_impl(
    const uint16_t *Q, const uint16_t *K, const uint16_t *V, const int32_t *cu_seqlens, uint16_t *O,
    int32_t B, int32_t Hq, int32_t Hkv, int32_t D, int32_t total_tok, int32_t max_seqlen,
    const int64_t *st3, float scale, int32_t is_causal, void *stream);
H100_EXPORT int32_t alien_h100_embed_varlen_fa_bf16(
    const uint16_t *Q, const uint16_t *K, const uint16_t *V, const int32_t *cu_seqlens, uint16_t *O,
    int32_t B, int32_t Hq, int32_t Hkv, int32_t D, int32_t total_tok, int32_t max_seqlen,
    int64_t q_stride_t, int64_t k_stride_t, int64_t v_stride_t, float scale, int32_t is_causal, void *stream) {
    int64_t st3[3] = {q_stride_t, k_stride_t, v_stride_t};
    return h100_b2_varlen_fa_impl(Q, K, V, cu_seqlens, O, B, Hq, Hkv, D, total_tok, max_seqlen, st3, scale, is_causal, stream);
}
