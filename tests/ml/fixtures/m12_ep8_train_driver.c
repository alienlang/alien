/* Host-only mock-CUDA regression driver for ext/ml/rt_cuda_ep8_train.h.
 * Drives the real rt_ep8t_moe_ep_fwd and rt_ep8t_moe_ep_bwd (alien_ml_rt.c compiled in with main renamed)
 * on a CPU host using host-memory device buffers and value-checked kernel/cuBLAS stubs.
 * Covers:
 *   1. All 16 combinations of optional async memcpy symbols (HtoDAsync, DtoHAsync, DtoDAsync, DtoD_v2),
 *      value-checking every copy end-to-end and verifying fail-closed ERR_CUDA when no D2D symbol exists.
 *   2. Mid-forward failure after step 5 (combine launch and expert GEMM), verifying all 6 comm-cache
 *      buffers are freed, subsequent backward rejects with ERR_INVALID_ARG, and later fwd+bwd recover.
 *   3. Backward rank-mismatch rejection (ERR_INVALID_ARG) and rank-matched recovery.
 *   4. Warm and cold persistent OOM sweeps (k = 1..40), verifying 0 leaks and clean recovery.
 * Usage: ep8_driver --inproc | --all | --mask N | --fail-combine N | --fail-gemm N | --rank-mismatch N | --oom N
 */
#define main alien_ml_rt_daemon_main
#include "alien_ml_rt.c"
#undef main
#include <sys/wait.h>

static long g_live, g_nalloc, g_nfree;
static int n_h2d_sync, n_d2h_sync, n_d2d_sync, n_h2d_async, n_d2h_async, n_d2d_async, n_launch, n_gemm;
static int g_fail_fn = 0;      /* kernel id whose launch fails */
static int g_fail_gemm_at = 0; /* 1-based GemmEx call index that fails */
static unsigned g_salt = 1;
static int g_fail;

#define CK(cond, ...) do { if (!(cond)) { g_fail++; fprintf(stderr, "EP8T FAIL line %d: %s: ", __LINE__, #cond); \
    fprintf(stderr, __VA_ARGS__); fprintf(stderr, "\n"); } } while (0)

static long g_alloc_fail_from = 0; /* persistent OOM from this allocation index on (0 = off) */
static long g_alloc_calls = 0;
static int g_cold_oom = 0;

static CUresult s_alloc(CUdeviceptr *p, size_t n) {
    g_alloc_calls++;
    if (g_alloc_fail_from && g_alloc_calls >= g_alloc_fail_from) return (CUresult)2; /* CUDA_ERROR_OUT_OF_MEMORY */
    size_t r = (n + 255u) & ~(size_t)255u;
    void *q = aligned_alloc(256, r ? r : 256);
    if (!q) return (CUresult)2;
    memset(q, 0xA5, r ? r : 256);
    *p = (CUdeviceptr)(uintptr_t)q;
    g_live++; g_nalloc++;
    return CUDA_SUCCESS;
}
static CUresult s_free(CUdeviceptr p) { if (p) { free((void *)(uintptr_t)p); g_live--; g_nfree++; } return CUDA_SUCCESS; }
static CUresult s_memset8(CUdeviceptr p, unsigned char v, size_t n, CUstream s) {
    (void)s; memset((void *)(uintptr_t)p, v, n); return CUDA_SUCCESS;
}
static CUresult s_memset32(CUdeviceptr p, unsigned int v, size_t n, CUstream s) {
    (void)s; uint32_t *w = (uint32_t *)(uintptr_t)p; for (size_t i = 0; i < n; ++i) w[i] = v; return CUDA_SUCCESS;
}
static CUresult s_sync(CUstream s) { (void)s; return CUDA_SUCCESS; }
static CUresult s_h2d(CUdeviceptr d, const void *s, size_t n) { memcpy((void *)(uintptr_t)d, s, n); n_h2d_sync++; return CUDA_SUCCESS; }
static CUresult s_d2h(void *d, CUdeviceptr s, size_t n) { memcpy(d, (const void *)(uintptr_t)s, n); n_d2h_sync++; return CUDA_SUCCESS; }
static CUresult s_d2d(CUdeviceptr d, CUdeviceptr s, size_t n) {
    memmove((void *)(uintptr_t)d, (const void *)(uintptr_t)s, n); n_d2d_sync++; return CUDA_SUCCESS;
}
static CUresult s_h2d_a(CUdeviceptr d, const void *s, size_t n, CUstream st) {
    (void)st; memcpy((void *)(uintptr_t)d, s, n); n_h2d_async++; return CUDA_SUCCESS;
}
static CUresult s_d2h_a(void *d, CUdeviceptr s, size_t n, CUstream st) {
    (void)st; memcpy(d, (const void *)(uintptr_t)s, n); n_d2h_async++; return CUDA_SUCCESS;
}
static CUresult s_d2d_a(CUdeviceptr d, CUdeviceptr s, size_t n, CUstream st) {
    (void)st; memmove((void *)(uintptr_t)d, (const void *)(uintptr_t)s, n); n_d2d_async++; return CUDA_SUCCESS;
}
static uintptr_t g_ev = 0x100;
static CUresult s_ev_create(CUevent *e, unsigned f) { (void)f; *e = (CUevent)(g_ev += 0x10); return CUDA_SUCCESS; }
static CUresult s_ev_record(CUevent e, CUstream s) { (void)e; (void)s; return CUDA_SUCCESS; }
static CUresult s_ev_sync(CUevent e) { (void)e; return CUDA_SUCCESS; }
static CUresult s_ev_destroy(CUevent e) { (void)e; return CUDA_SUCCESS; }
static CUresult s_mod_load(CUmodule *m, const void *img, unsigned n, CUjit_option *o, void **v) {
    (void)img; (void)n; (void)o; (void)v; *m = (CUmodule)(uintptr_t)0xC0DE; return CUDA_SUCCESS;
}
static const char *const k_names[14] = {
    "ep8t_route_fwd", "ep8t_route_bwd", "ep8t_aux_loss_calc", "ep8t_auxfree_bias_upd",
    "ep8t_build_perm", "ep8t_gather_rows_bf16", "ep8t_copy_spans_bf16",
    "ep8t_combine_fwd_bf16", "ep8t_combine_bwd_bf16", "ep8t_scatter_dx_bf16",
    "ep8t_w4_dequant_bf16", "ep8t_w4_quant_g128", "ep8t_swiglu_fwd_bf16", "ep8t_swiglu_bwd_bf16"};
enum { K_ROUTE_FWD = 1, K_GATHER = 6, K_COMBINE_FWD = 8 };
static CUresult s_get_fn(CUfunction *f, CUmodule m, const char *name) {
    (void)m;
    for (int i = 0; i < 14; ++i) if (strcmp(name, k_names[i]) == 0) { *f = (CUfunction)(uintptr_t)(i + 1); return CUDA_SUCCESS; }
    return (CUresult)500;
}
static CUresult s_mod_unload(CUmodule m) { (void)m; return CUDA_SUCCESS; }
static unsigned char pat(size_t i) { return (unsigned char)((i * 131u + 7u + g_salt * 29u) & 0xFFu); }
static CUresult s_launch(CUfunction f, unsigned gx, unsigned gy, unsigned gz, unsigned bx, unsigned by, unsigned bz,
                         unsigned sh, CUstream s, void **p, void **extra) {
    (void)gx; (void)gy; (void)gz; (void)bx; (void)by; (void)bz; (void)sh; (void)s; (void)extra;
    int id = (int)(uintptr_t)f;
    n_launch++;
    if (g_fail_fn && id == g_fail_fn) return (CUresult)700;
    if (id == K_ROUTE_FWD) {
        int32_t *cnt = (int32_t *)(uintptr_t)(*(CUdeviceptr *)p[5]);
        int32_t *ids = (int32_t *)(uintptr_t)(*(CUdeviceptr *)p[3]);
        uint32_t T = *(uint32_t *)p[7], E = *(uint32_t *)p[8], K = *(uint32_t *)p[9];
        for (uint32_t t = 0; t < T; ++t)
            for (uint32_t k = 0; k < K; ++k) {
                uint32_t e = (t * 3u + k) % E;
                cnt[e]++;
                ids[t * K + k] = (int32_t)e;
            }
    } else if (id == K_GATHER) {
        unsigned char *d = (unsigned char *)(uintptr_t)(*(CUdeviceptr *)p[2]);
        uint32_t tot = *(uint32_t *)p[3], D = *(uint32_t *)p[4];
        size_t n = (size_t)tot * (size_t)D * 2u;
        for (size_t i = 0; i < n; ++i) d[i] = pat(i);
    }
    return CUDA_SUCCESS;
}
static cublasStatus_t b_math(cublasHandle_t h, cublasMath_t m) { (void)h; (void)m; return CUBLAS_STATUS_SUCCESS; }
static cublasStatus_t b_gemm(cublasHandle_t h, cublasOperation_t ta, cublasOperation_t tb, int m, int n, int k,
                             const void *al, const void *A, cudaDataType_t at, int lda, const void *B,
                             cudaDataType_t bt, int ldb, const void *be, void *C, cudaDataType_t ct, int ldc,
                             cublasComputeType_t cpt, cublasGemmAlgo_t alg) {
    (void)h; (void)ta; (void)tb; (void)m; (void)n; (void)k; (void)al; (void)A; (void)at; (void)lda; (void)B;
    (void)bt; (void)ldb; (void)be; (void)C; (void)ct; (void)ldc; (void)cpt; (void)alg;
    n_gemm++;
    if (g_fail_gemm_at && n_gemm == g_fail_gemm_at) return (cublasStatus_t)13;
    return CUBLAS_STATUS_SUCCESS;
}
static cublasStatus_t b_gemm_b(cublasHandle_t h, cublasOperation_t ta, cublasOperation_t tb, int m, int n, int k,
                               const void *al, const void *A, cudaDataType_t at, int lda, long long sa,
                               const void *B, cudaDataType_t bt, int ldb, long long sb, const void *be, void *C,
                               cudaDataType_t ct, int ldc, long long sc, int bc, cublasComputeType_t cpt,
                               cublasGemmAlgo_t alg) {
    (void)h; (void)ta; (void)tb; (void)m; (void)n; (void)k; (void)al; (void)A; (void)at; (void)lda; (void)sa;
    (void)B; (void)bt; (void)ldb; (void)sb; (void)be; (void)C; (void)ct; (void)ldc; (void)sc; (void)bc;
    (void)cpt; (void)alg;
    n_gemm++;
    if (g_fail_gemm_at && n_gemm == g_fail_gemm_at) return (cublasStatus_t)13;
    return CUBLAS_STATUS_SUCCESS;
}

/* Dims: W = 1 (pg_id -1), T = 8, D = I = 128, E = 4, K = 2, R = 0. */
enum { T_ = 8, D_ = 128, I_ = 128, E_ = 4, K_ = 2, TK_ = T_ * K_, PLAN = 3 };
typedef struct {
    uint64_t x, rtr, gc, gs, uc, us, dc, ds, probs, ids, wts, perm, inv, ret, outy, aux, gcnt, dy, dx, dw;
} Slots;
static uint64_t mk(RtState *st, RtDtype dt, int64_t n) {
    uint64_t h = 0; char eb[256];
    int s = rt_alloc_slot(st, dt, n, &h, eb, sizeof eb);
    if (s < 0) { fprintf(stderr, "alloc slot failed: %s\n", eb); exit(3); }
    return h;
}
static void mk_slots(RtState *st, Slots *S) {
    S->x = mk(st, DT_BF16, T_ * D_); S->rtr = mk(st, DT_BF16, E_ * D_);
    S->gc = mk(st, DT_U32, E_ * I_ * (D_ >> 3)); S->gs = mk(st, DT_F32, E_ * I_ * (D_ >> 7));
    S->uc = mk(st, DT_U32, E_ * I_ * (D_ >> 3)); S->us = mk(st, DT_F32, E_ * I_ * (D_ >> 7));
    S->dc = mk(st, DT_U32, E_ * D_ * (I_ >> 3)); S->ds = mk(st, DT_F32, E_ * D_ * (I_ >> 7));
    S->probs = mk(st, DT_F32, T_ * E_); S->ids = mk(st, DT_I32, TK_); S->wts = mk(st, DT_F32, TK_);
    S->perm = mk(st, DT_I32, TK_); S->inv = mk(st, DT_I32, TK_); S->ret = mk(st, DT_BF16, TK_ * D_);
    S->outy = mk(st, DT_BF16, T_ * D_); S->aux = mk(st, DT_F32, 1); S->gcnt = mk(st, DT_I32, E_);
    S->dy = mk(st, DT_BF16, T_ * D_); S->dx = mk(st, DT_BF16, T_ * D_); S->dw = mk(st, DT_F32, E_ * D_);
}
static void free_slots(RtState *st, Slots *S) {
    uint64_t *hs = (uint64_t *)S;
    for (size_t i = 0; i < sizeof(Slots) / sizeof(uint64_t); ++i) rt_free_slot_idx(st, rt_handle_slot(hs[i]));
}
static char g_sbuf[80][32];
static char *num(int i, uint64_t v) { snprintf(g_sbuf[i], sizeof g_sbuf[i], "%llu", (unsigned long long)v); return g_sbuf[i]; }
static char *str_(int i, const char *v) { snprintf(g_sbuf[i], sizeof g_sbuf[i], "%s", v); return g_sbuf[i]; }

static int do_fwd(RtState *st, Slots *S, int cache_bwd, char *payload, char *ec) {
    char *a[37]; char eb[512];
    a[0] = str_(0, "-1"); a[1] = str_(1, "1"); a[2] = num(2, PLAN); a[3] = num(3, (uint64_t)cache_bwd);
    a[4] = num(4, S->x); a[5] = num(5, S->rtr); a[6] = str_(6, "0");
    a[7] = num(7, S->gc); a[8] = num(8, S->gs); a[9] = num(9, S->uc); a[10] = num(10, S->us);
    a[11] = num(11, S->dc); a[12] = num(12, S->ds);
    for (int i = 13; i <= 18; ++i) a[i] = str_(i, "0");
    a[19] = num(19, S->probs); a[20] = num(20, S->ids); a[21] = num(21, S->wts); a[22] = num(22, S->perm);
    a[23] = num(23, S->inv); a[24] = num(24, S->ret); a[25] = num(25, S->outy); a[26] = num(26, S->aux);
    a[27] = num(27, S->gcnt);
    a[28] = num(28, T_); a[29] = num(29, D_); a[30] = num(30, I_); a[31] = num(31, E_); a[32] = num(32, K_);
    a[33] = str_(33, "0"); a[34] = str_(34, "0"); a[35] = str_(35, "1"); a[36] = str_(36, "0.01");
    payload[0] = 0; ec[0] = 0; eb[0] = 0;
    g_salt++;
    return rt_ep8t_moe_ep_fwd(st, a, payload, 64, ec, eb, sizeof eb);
}
static int do_bwd(RtState *st, Slots *S, char *ec) {
    char *a[40]; char eb[512];
    a[0] = str_(40, "-1"); a[1] = str_(41, "2"); a[2] = num(42, PLAN);
    a[3] = num(43, S->x); a[4] = num(44, S->rtr); a[5] = num(45, S->dy);
    a[6] = num(46, S->gc); a[7] = num(47, S->gs); a[8] = num(48, S->uc); a[9] = num(49, S->us);
    a[10] = num(50, S->dc); a[11] = num(51, S->ds);
    for (int i = 12; i <= 17; ++i) a[i] = str_(40 + i, "0");
    a[18] = num(58, S->probs); a[19] = num(59, S->ids); a[20] = num(60, S->wts); a[21] = num(61, S->perm);
    a[22] = num(62, S->ret); a[23] = num(63, S->dx); a[24] = num(64, S->dw);
    for (int i = 25; i <= 30; ++i) a[i] = str_(40 + i, "0");
    a[31] = num(71, T_); a[32] = num(72, D_); a[33] = num(73, I_); a[34] = num(74, E_); a[35] = num(75, K_);
    a[36] = str_(76, "0"); a[37] = str_(77, "0"); a[38] = str_(78, "1"); a[39] = str_(79, "0.01");
    ec[0] = 0; eb[0] = 0;
    return rt_ep8t_moe_ep_bwd(st, a, ec, eb, sizeof eb);
}

static RtState *new_state(int mask) {
    RtState *st = (RtState *)calloc(1, sizeof(RtState));
    if (!st) exit(4);
    st->is_cuda = true; st->cu.loaded = true; st->cu.is_mock = false;
    snprintf(st->sm_arch, sizeof st->sm_arch, "sm_80");
    st->cu.stream = (CUstream)(uintptr_t)0x7700;
    st->cu.cuMemAlloc_v2 = s_alloc; st->cu.cuMemFree_v2 = s_free;
    st->cu.cuMemsetD8Async = s_memset8; st->cu.cuMemsetD32Async = s_memset32;
    st->cu.cuStreamSynchronize = s_sync;
    st->cu.cuMemcpyHtoD_v2 = s_h2d; st->cu.cuMemcpyDtoH_v2 = s_d2h;
    st->cu.cuMemcpyHtoDAsync_v2 = (mask & 1) ? s_h2d_a : NULL;
    st->cu.cuMemcpyDtoHAsync_v2 = (mask & 2) ? s_d2h_a : NULL;
    st->cu.cuMemcpyDtoDAsync_v2 = (mask & 4) ? s_d2d_a : NULL;
    st->cu.cuMemcpyDtoD_v2 = (mask & 8) ? s_d2d : NULL;
    st->cu.cuEventCreate = s_ev_create; st->cu.cuEventRecord = s_ev_record;
    st->cu.cuEventSynchronize = s_ev_sync; st->cu.cuEventDestroy_v2 = s_ev_destroy;
    st->cu.cuModuleLoadDataEx = s_mod_load; st->cu.cuModuleGetFunction = s_get_fn;
    st->cu.cuModuleUnload = s_mod_unload; st->cu.cuLaunchKernel = s_launch;
    st->cublas.loaded = true; st->cublas.handle = (cublasHandle_t)(uintptr_t)0xB1A5;
    st->cublas.cublasSetMathMode = b_math; st->cublas.cublasGemmEx = b_gemm;
    st->cublas.cublasGemmStridedBatchedEx = b_gemm_b;
    return st;
}
static void end_state(RtState *st, Slots *S) {
    free_slots(st, S);
    rt_ep8t_shutdown(st);
    for (int i = 0; i < st->cu_pool_len; ++i) s_free(st->cu_pool[i].dev_ptr);
    st->cu_pool_len = 0;
    free(st);
}
static int pat_ok(CUdeviceptr p, size_t n) {
    const unsigned char *b = (const unsigned char *)(uintptr_t)p;
    for (size_t i = 0; i < n; ++i) if (b[i] != pat(i)) return 0;
    return 1;
}

static void reset_counters(void) {
    n_h2d_sync = n_d2h_sync = n_d2d_sync = n_h2d_async = n_d2h_async = n_d2d_async = n_launch = n_gemm = 0;
}

/* Exercises fwd (cache_bwd=2) + bwd + fwd (cache_bwd=1) + bwd under one symbol mask. */
static int run_mask(int mask) {
    int f0 = g_fail;
    reset_counters();
    long live0 = g_live;
    RtState *st = new_state(mask);
    Slots S; mk_slots(st, &S);
    char payload[64], ec[64];
    int frc = do_fwd(st, &S, 2, payload, ec);
    bool any_d2d = (mask & (4 | 8)) != 0;
    RtEp8tPlan *pl = &g_ep8t.plans[PLAN];
    if (!any_d2d) {
        CK(frc < 0 && strcmp(ec, "ERR_CUDA") == 0, "mask %d: no D2D symbol must fail closed (rc=%d ec=%s)", mask, frc, ec);
        CK(!pl->valid && pl->c_recv.ptr == 0 && pl->c_ret.ptr == 0, "mask %d: failed fwd left state", mask);
    } else {
        CK(frc == 1, "mask %d: fwd rc=%d ec=%s", mask, frc, ec);
        CK(strcmp(payload, "1") == 0, "mask %d: comm ckpt payload '%s'", mask, payload);
        CK(pl->valid && pl->has_comm_cache && pl->total_recv == TK_, "mask %d: plan state", mask);
        size_t nb = (size_t)TK_ * D_ * 2u;
        RtSlot *ret = rt_lookup_handle(st, S.ret);
        CK(pat_ok(ret->dev_ptr, nb), "mask %d: ws_ret != send pattern", mask);
        CK(pl->c_recv.ptr && pat_ok(pl->c_recv.ptr, nb), "mask %d: c_recv != send pattern", mask);
        CK(pl->c_ret.ptr && pat_ok(pl->c_ret.ptr, nb), "mask %d: c_ret != send pattern", mask);
        int32_t gsum = 0;
        for (int e = 0; e < E_; ++e) gsum += pl->global_counts[e];
        CK(gsum == TK_, "mask %d: counts readback sum %d", mask, gsum);
        RtSlot *gc = rt_lookup_handle(st, S.gcnt);
        CK(memcmp((void *)(uintptr_t)gc->dev_ptr, pl->global_counts, E_ * 4) == 0, "mask %d: gcnt_out", mask);
        int brc = do_bwd(st, &S, ec);
        CK(brc == 1, "mask %d: bwd rc=%d ec=%s", mask, brc, ec);
        CK(memcmp((void *)(uintptr_t)g_ep8t.scr[RT_EP8T_SCR_GCNT].ptr, pl->global_counts, E_ * 4) == 0,
           "mask %d: bwd gcnt upload", mask);
        frc = do_fwd(st, &S, 1, payload, ec);
        CK(frc == 1 && pl->has_cache && !pl->has_comm_cache, "mask %d: cache_bwd=1 fwd rc=%d", mask, frc);
        brc = do_bwd(st, &S, ec);
        CK(brc == 1, "mask %d: cache_bwd=1 bwd rc=%d ec=%s", mask, brc, ec);
        CK((mask & 4) ? (n_d2d_async > 0 && n_d2d_sync == 0) : (n_d2d_async == 0 && n_d2d_sync > 0),
           "mask %d: d2d path async=%d sync=%d", mask, n_d2d_async, n_d2d_sync);
        CK((mask & 2) ? (n_d2h_async > 0 && n_d2h_sync == 0) : (n_d2h_async == 0 && n_d2h_sync > 0),
           "mask %d: d2h path async=%d sync=%d", mask, n_d2h_async, n_d2h_sync);
        CK((mask & 1) ? n_h2d_async > 0 : (n_h2d_async == 0 && n_h2d_sync > 0),
           "mask %d: h2d path async=%d sync=%d", mask, n_h2d_async, n_h2d_sync);
        CK(n_launch > 0 && n_gemm > 0, "mask %d: no kernel launches (%d) or GEMMs (%d)", mask, n_launch, n_gemm);
    }
    end_state(st, &S);
    CK(g_live == live0, "mask %d: device leak %ld", mask, g_live - live0);
    return g_fail == f0 ? 0 : 1;
}

/* Verifies a failure after step 5 frees all 6 comm-cache buffers and invalidates the plan. */
static int run_fail_after5(int mask, int which) {
    int f0 = g_fail;
    long live0 = g_live;
    RtState *st = new_state(mask);
    Slots S; mk_slots(st, &S);
    char payload[64], ec[64];
    int frc = do_fwd(st, &S, 2, payload, ec);
    CK(frc == 1, "warm fwd rc=%d", frc);
    if (which == 0) g_fail_fn = K_COMBINE_FWD; else { n_gemm = 0; g_fail_gemm_at = 2; }
    frc = do_fwd(st, &S, 2, payload, ec);
    g_fail_fn = 0; g_fail_gemm_at = 0;
    RtEp8tPlan *pl = &g_ep8t.plans[PLAN];
    CK(frc < 0, "injected fwd failure not reported");
    CK(pl->c_recv.ptr == 0 && pl->c_ret.ptr == 0 && pl->c_probs.ptr == 0 && pl->c_ids.ptr == 0 &&
       pl->c_wts.ptr == 0 && pl->c_perm.ptr == 0, "comm cache still held after failed fwd");
    int brc = do_bwd(st, &S, ec);
    CK(brc < 0 && strcmp(ec, "ERR_INVALID_ARG") == 0, "bwd after failed fwd must refuse (rc=%d)", brc);
    frc = do_fwd(st, &S, 2, payload, ec);
    CK(frc == 1 && pl->has_comm_cache, "recovery fwd rc=%d", frc);
    brc = do_bwd(st, &S, ec);
    CK(brc == 1, "recovery bwd rc=%d", brc);
    end_state(st, &S);
    CK(g_live == live0, "fail_after5 leak %ld", g_live - live0);
    return g_fail == f0 ? 0 : 1;
}

/* Verifies backward refuses a plan cached for a different rank. */
static int run_rank(int mask) {
    int f0 = g_fail;
    long live0 = g_live;
    RtState *st = new_state(mask);
    Slots S; mk_slots(st, &S);
    char payload[64], ec[64];
    int frc = do_fwd(st, &S, 2, payload, ec);
    CK(frc == 1, "fwd rc=%d", frc);
    g_ep8t.plans[PLAN].rank = 1;
    int brc = do_bwd(st, &S, ec);
    CK(brc < 0 && strcmp(ec, "ERR_INVALID_ARG") == 0, "rank-mismatched plan accepted (rc=%d)", brc);
    g_ep8t.plans[PLAN].rank = 0;
    brc = do_bwd(st, &S, ec);
    CK(brc == 1, "rank-matched bwd rc=%d", brc);
    end_state(st, &S);
    CK(g_live == live0, "rank leak %ld", g_live - live0);
    return g_fail == f0 ? 0 : 1;
}

/* Persistent cuMemAlloc OOM sweep across warm and cold comm-ckpt forwards. */
static int run_oom(int mask, int kmax) {
    int f0 = g_fail;
    for (int k = 1; k <= kmax; ++k) {
        long live0 = g_live;
        RtState *st = new_state(mask);
        Slots S; mk_slots(st, &S);
        char payload[64], ec[64];
        if (!g_cold_oom) {
            CK(do_fwd(st, &S, 0, payload, ec) == 1, "warm fwd");
            rt_ep8t_release_all_caches(st);
        }
        g_alloc_fail_from = g_alloc_calls + k;
        int rc = do_fwd(st, &S, 2, payload, ec);
        g_alloc_fail_from = 0;
        RtEp8tPlan *pl = &g_ep8t.plans[PLAN];
        bool any_c = pl->c_recv.ptr || pl->c_ret.ptr || pl->c_probs.ptr || pl->c_ids.ptr || pl->c_wts.ptr || pl->c_perm.ptr;
        bool all_c = pl->c_recv.ptr && pl->c_ret.ptr && pl->c_probs.ptr && pl->c_ids.ptr && pl->c_wts.ptr && pl->c_perm.ptr;
        if (rc == 1 && strcmp(payload, "1") == 0) { CK(pl->valid && pl->has_comm_cache && all_c, "k=%d cc ok but cache incomplete", k); }
        else if (rc == 1) { CK(pl->valid && !pl->has_comm_cache && !any_c, "k=%d cc fallback left buffers (payload %s)", k, payload); }
        else { CK(!pl->valid && !pl->has_comm_cache && !any_c, "k=%d failed fwd left comm buffers", k); }
        int r2 = do_fwd(st, &S, 2, payload, ec);
        CK(r2 == 1 && strcmp(payload, "1") == 0, "k=%d recovery fwd rc=%d payload=%s", k, r2, payload);
        CK(do_bwd(st, &S, ec) == 1, "k=%d recovery bwd", k);
        end_state(st, &S);
        CK(g_live == live0, "k=%d leak %ld", k, g_live - live0);
    }
    return g_fail == f0 ? 0 : 1;
}

int main(int argc, char **argv) {
    unsetenv("ALIEN_ML_EP8_FORCE_REMAT");
    if (argc >= 3 && strcmp(argv[1], "--oom") == 0) return run_oom(atoi(argv[2]), 40);
    if (argc >= 3 && strcmp(argv[1], "--mask") == 0) return run_mask(atoi(argv[2]));
    if (argc >= 3 && strcmp(argv[1], "--fail-combine") == 0) return run_fail_after5(atoi(argv[2]), 0);
    if (argc >= 3 && strcmp(argv[1], "--fail-gemm") == 0) return run_fail_after5(atoi(argv[2]), 1);
    if (argc >= 3 && strcmp(argv[1], "--rank-mismatch") == 0) return run_rank(atoi(argv[2]));
    if (argc >= 2 && strcmp(argv[1], "--inproc") == 0) {
        int bad = 0;
        for (int m = 0; m < 16; ++m) bad += run_mask(m);
        bad += run_fail_after5(15, 0) + run_fail_after5(15, 1) + run_fail_after5(8, 0) + run_fail_after5(8, 1);
        bad += run_rank(15) + run_rank(8);
        bad += run_oom(15, 40) + run_oom(8, 40);
        g_cold_oom = 1;
        bad += run_oom(15, 40) + run_oom(8, 40);
        g_cold_oom = 0;
        printf("EP8T_SAFETY_%s masks=16 fail_after5=4 rank=2 oom=4x40 allocs=%ld frees=%ld live=%ld checks_failed=%d\n",
               bad ? "FAIL" : "PASS", g_nalloc, g_nfree, g_live, g_fail);
        return bad ? 1 : 0;
    }
    const char *cases[] = {"--mask", "--fail-combine", "--fail-gemm", "--rank-mismatch"};
    int sig_cnt = 0, bad = 0;
    for (int c = 0; c < 4; ++c) {
        for (int m = 0; m < 16; ++m) {
            if (c > 0 && m != 15 && m != 8) continue;
            fflush(NULL);
            pid_t pid = fork();
            if (pid == 0) {
                char mb[8]; snprintf(mb, sizeof mb, "%d", m);
                char *av[] = {argv[0], (char *)cases[c], mb, NULL};
                execv("/proc/self/exe", av);
                _exit(127);
            }
            int ws = 0; waitpid(pid, &ws, 0);
            if (WIFSIGNALED(ws)) { printf("EP8T_CASE %s %d SIGNAL %d\n", cases[c], m, WTERMSIG(ws)); sig_cnt++; }
            else if (WEXITSTATUS(ws) != 0) { printf("EP8T_CASE %s %d EXIT %d\n", cases[c], m, WEXITSTATUS(ws)); bad++; }
        }
    }
    printf("EP8T_ALL signals=%d failures=%d\n", sig_cnt, bad);
    return (sig_cnt || bad) ? 1 : 0;
}
