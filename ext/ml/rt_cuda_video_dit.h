#ifndef ALIEN_ML_RT_CUDA_VIDEO_DIT_H
#define ALIEN_ML_RT_CUDA_VIDEO_DIT_H

/* -------------------------------------------------------------------------
 * Thin C11 CUDA driver wrapper for Wan2.2-TI2V-5B 3D-DiT denoiser + causal 3D video VAE
 * decoder kernels (Wave 5, sm_80+).
 *
 * Pure-CPU image/video codecs (IEEE CRC-32, PNG encoder, GIF89a O(N log K) median-cut,
 * 64^3 palette LUT, Bayer 4x4 ordered dither, open-addressing LZW, filmstrip box-filter blit),
 * pointer-token parsing, UniPC step order, 3D/sub-pixel conv geometry + DupUp3D residual
 * validation, and launch validation/grid planning across all VD_* verbs live in freestanding
 * Typed Alien-S (ext/ml/kernels/rt_video_dit_leaves.aln).
 * Pure-Alien PTX overlay (rt_cuda_video_dit_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_video_dit*.aln.
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <stddef.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_video_dit_ptx.h"
#endif

#define RT_VD_ERR(code, ...) do { snprintf(errcode, 64, "%s", (code)); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)

enum {
    RT_VD_LN_MOD, RT_VD_QKNORM_ROPE, RT_VD_BHSD_TO_TOK, RT_VD_EW, RT_VD_EW32, RT_VD_PATCHIFY, RT_VD_UNIPC,
    RT_VD_VAE_PREP, RT_VD_TO_PADDED, RT_VD_RMSN, RT_VD_CONV, RT_VD_UPSAMPLE, RT_VD_DUPUP, RT_VD_SOFTMAX,
    RT_VD_UNPATCH_RGB, RT_VD_WREORDER, RT_VD_COMPARE, RT_VD_CONV_BLK, RT_VD_CONV_WIDE, RT_VD_CONV_WIDE_BLK,
    RT_VD_CONV_SMALL, RT_VD_WPHASE, RT_VD_NFN
};

#define RT_VD_PLANS 96
#define RT_VD_CONV_SMEM (4 * 16384)
#define RT_VD_CONVW_SMEM (3 * 49152)
#define RT_VD_MAX_STEPS 1000

typedef struct {
    uint64_t used;
    int m, n, k, ep, wt, cdt, adt;
    int64_t lda, ldb, ldc;
    RtLtOp op;
    RtLtLayout la, lb, lc;
    RtLtAlgo algo;
    size_t ws;
} RtVdPlan;

typedef struct {
    CUmodule mod;
    CUfunction fn[RT_VD_NFN];
    RtVdPlan plans[RT_VD_PLANS];
    uint64_t clock;
    CUdeviceptr scratch;
    size_t scratch_bytes;
} RtVdState;

typedef struct {
    float sig, g, cA, cB, cC, rc0, rc1, rkc, pA, pB, pC, rkp;
    uint32_t cfg, corr, ocorr, opred;
} RtVdUni;

typedef struct {
    uint32_t Mv, pitch, fp, W, H, Cin, Cout, kt, kh, kw, lo, hi, cb, rft, rcin, osh, opy, opx;
    int32_t ob;
} RtVdConv;

/* Pinned flat layouts matching struct-layout definitions in rt_video_dit_leaves.aln. */
typedef struct {
    uint64_t slot_id, dev_ptr, off, numel;
    int64_t dtype, has_plus;
} RtVdSlotDesc;

typedef struct {
    int64_t verb, d[12];
    RtVdSlotDesc p[10];
} RtVdPlanReq;

typedef struct {
    int64_t status, fn, gx, gy, bx, smem;
    int64_t aux0, aux1, aux2, aux3;
    RtVdConv conv;
    uint32_t pad0;
} RtVdPlanOut;

typedef struct { uint64_t handle, off; int64_t has_plus; } RtVdPtrTok;
typedef struct { int64_t sw, f, h, w, sc, x0, y0; } RtVdBlitCfg;

_Static_assert(sizeof(RtVdConv) == 76 && offsetof(RtVdConv, ob) == 72, "RtVdConv must match VdConv");
_Static_assert(sizeof(RtVdSlotDesc) == 48 && offsetof(RtVdSlotDesc, dtype) == 32 &&
               offsetof(RtVdSlotDesc, has_plus) == 40, "RtVdSlotDesc must match VdSlot");
_Static_assert(sizeof(RtVdPlanReq) == 584 && offsetof(RtVdPlanReq, p) == 104,
               "RtVdPlanReq must match VdReqHdr + 10*VdSlot");
_Static_assert(sizeof(RtVdPlanOut) == 160 && offsetof(RtVdPlanOut, aux0) == 48 &&
               offsetof(RtVdPlanOut, conv) == 80, "RtVdPlanOut must match VdPlanOut + VdConv");
_Static_assert(sizeof(RtVdPtrTok) == 24 && offsetof(RtVdPtrTok, has_plus) == 16, "RtVdPtrTok must match VdPtrTok");
_Static_assert(sizeof(RtVdBlitCfg) == 56 && offsetof(RtVdBlitCfg, y0) == 48, "RtVdBlitCfg must match VdBlitCfg");

#ifndef ALIEN_ML_HAVE_W2E_LEAVES
#error "rt_cuda_video_dit.h requires -DALIEN_ML_HAVE_W2E_LEAVES and rt_video_dit_leaves.o"
#endif
extern int64_t vd_as_parse_ptr(const uint8_t *tok, int64_t tok_len, uint8_t *out, int64_t out_len);
extern int64_t vd_as_unipc_order(int64_t steps, int64_t k);
extern int64_t vd_as_gif_plan(int64_t nf, int64_t nh, int64_t nw, uint8_t *out, int64_t out_len);
extern int64_t vd_as_gif_sample(const uint8_t *rgb, int64_t rgb_len, uint8_t *smp, int64_t smp_len, int64_t step, int64_t ns);
extern int64_t vd_as_gif_median_cut(uint8_t *px, int64_t px_len, uint8_t *pal, int64_t pal_len, uint8_t *scr, int64_t scr_len);
extern int64_t vd_as_gif_lut(const uint8_t *pal, int64_t pal_len, uint8_t *ws, int64_t ws_len);
extern int64_t vd_as_gif_header(const uint8_t *pal, int64_t pal_len, uint8_t *out, int64_t out_len, int64_t wh);
extern int64_t vd_as_gif_dither(const uint8_t *fr, int64_t fr_len, uint8_t *ws, int64_t ws_len, int64_t wh);
extern int64_t vd_as_gif_lzw_frame(uint8_t *ws, int64_t ws_len, uint8_t *out, int64_t out_len, int64_t wh_d);
extern int64_t vd_as_filmstrip_blit(uint8_t *strip, int64_t strip_len, const uint8_t *src, int64_t src_len, const uint8_t *cfg, int64_t cfg_len);
extern int64_t vd_as_plan(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);

typedef struct { RtSlot *s; uint64_t h, off; } RtVdPtr;

static CUdeviceptr rt_vd_dev(const RtVdPtr *p) {
    return p->s ? p->s->dev_ptr + (CUdeviceptr)(p->off * rt_dtype_size(p->s->dtype)) : 0;
}

static void rt_vd_req_init(RtVdPlanReq *req, int verb) {
    memset(req, 0, sizeof(*req));
    req->verb = verb;
    for (int i = 0; i < 10; ++i) req->p[i].dtype = -1;
}

/* Parses "<handle>[+<offset>]" via Alien-S vd_as_parse_ptr and populates RtVdPtr + RtVdSlotDesc. */
static void rt_vd_resolve(RtState *st, const char *tok, RtVdPtr *p, RtVdSlotDesc *d) {
    memset(p, 0, sizeof(*p));
    memset(d, 0, sizeof(*d));
    RtVdPtrTok pt = {0, 0, 0};
    if (vd_as_parse_ptr((const uint8_t *)tok, (int64_t)strlen(tok), (uint8_t *)&pt, (int64_t)sizeof(pt)) != 0) {
        d->dtype = -2;
        return;
    }
    p->h = pt.handle; p->off = pt.off; d->off = pt.off; d->has_plus = pt.has_plus;
    if (pt.handle == 0) { d->dtype = -1; return; }
    p->s = rt_lookup_handle(st, pt.handle);
    if (!p->s || !p->s->is_cuda || !p->s->dev_ptr) { p->s = NULL; d->dtype = -2; return; }
    d->slot_id = (uint64_t)(uintptr_t)p->s;
    d->dev_ptr = (uint64_t)rt_vd_dev(p);
    d->numel = (uint64_t)p->s->numel;
    d->dtype = (int64_t)p->s->dtype;
}

static bool rt_vd_float(const char *s, double *out) {
    char *end = NULL;
    *out = strtod(s, &end);
    return end && end != s && *end == '\0' && isfinite(*out);
}

static bool rt_vd_i64s(char **a, int n, int64_t *out) {
    for (int i = 0; i < n; ++i) if (!rt_parse_i64(a[i], &out[i])) return false;
    return true;
}

static bool rt_vd_run_plan(const RtVdPlanReq *req, RtVdPlanOut *out, const char *msg,
                           char *errcode, char *errbuf, size_t errsz) {
    memset(out, 0, sizeof(*out));
    if (vd_as_plan((const uint8_t *)req, (int64_t)sizeof(*req), (uint8_t *)out, (int64_t)sizeof(*out)) == 0) return true;
    RT_VD_ERR("ERR_INVALID_ARG", "%s", msg);
    return false;
}

static bool rt_vd_capture(RtState *st, const RtVdPtr *ps, int n, char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[16]; int c = 0;
    for (int i = 0; i < n && c < 16; ++i) if (ps[i].s) hs[c++] = ps[i].h;
    return rt_cuda_flash_capture_slots(st, hs, c, errcode, errbuf, errsz);
}

static void rt_vd_plan_free(struct RtCublasLt *lt, RtVdPlan *p) {
    if (p->lc) lt->layout_destroy(p->lc);
    if (p->lb) lt->layout_destroy(p->lb);
    if (p->la) lt->layout_destroy(p->la);
    if (p->op) lt->op_destroy(p->op);
    p->lc = p->lb = p->la = NULL; p->op = NULL;
}

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
static void rt_vd_teardown(void *vst) {
    RtState *st = (RtState *)vst;
    RtVdState *vd = (RtVdState *)st->cu.vdit;
    if (!vd) return;
    for (int i = 0; i < RT_VD_PLANS && st->cublaslt; ++i)
        if (vd->plans[i].used) rt_vd_plan_free(st->cublaslt, &vd->plans[i]);
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    bool cu_ok = st->cu.loaded && !st->poisoned && !cap_blocked;
    if (cu_ok && vd->scratch && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(vd->scratch);
    if (vd->mod) {
        if (cu_ok && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(vd->mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)vd->mod);
    }
    free(vd); st->cu.vdit = NULL; st->cu.vdit_teardown = NULL;
}
#endif

static bool rt_vd_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.vdit && ((RtVdState *)st->cu.vdit)->mod) return true;
    if (!rt_l3_supported(st)) { RT_VD_ERR("ERR_UNSUPPORTED", "VD kernels require an sm_80+ NVIDIA CUDA device"); return false; }
    if (st->cu.is_capturing) { RT_VD_ERR("ERR_CAPTURE", "run VD_PREPARE before CUDA Graph capture"); return false; }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_VD_ERR("ERR_NO_CUDA", "Video DiT built without generated PTX overlay");
    return false;
#else
    static const char *const names[RT_VD_NFN] = {
        "vd_ln_mod", "vd_qknorm_rope", "vd_bhsd_to_tok", "vd_ew", "vd_ew32", "vd_patchify", "vd_unipc", "vd_vae_prep",
        "vd_to_padded", "vd_rmsn", "vd_conv_igemm", "vd_upsample", "vd_dupup", "vd_softmax_rows", "vd_unpatch_rgb",
        "vd_wreorder", "vd_compare", "vd_conv_igemm_blk", "vd_conv_igemm_wide", "vd_conv_igemm_wide_blk", "vd_conv_igemm_small", "vd_wphase"};
    RtVdState *vd = (RtVdState *)calloc(1, sizeof(*vd));
    if (!vd) { RT_VD_ERR("ERR_OOM", "could not allocate VD state"); return false; }
    CUresult r = st->cu.cuModuleLoadDataEx(&vd->mod, RT_VDIT_PTX, 0, NULL, NULL);
    for (int i = 0; r == CUDA_SUCCESS && i < RT_VD_NFN; ++i) r = st->cu.cuModuleGetFunction(&vd->fn[i], vd->mod, names[i]);
    typedef CUresult (*RtVdSetAttr)(CUfunction, int, int);
    RtVdSetAttr set_attr = NULL;
    if (r == CUDA_SUCCESS && st->cu.dl_handle) {
        void *sym = dlsym(st->cu.dl_handle, "cuFuncSetAttribute");
        memcpy(&set_attr, &sym, sizeof(set_attr));
    }
    if (r != CUDA_SUCCESS || !set_attr || set_attr(vd->fn[RT_VD_CONV], 8, RT_VD_CONV_SMEM) != CUDA_SUCCESS ||
        set_attr(vd->fn[RT_VD_CONV_BLK], 8, RT_VD_CONV_SMEM) != CUDA_SUCCESS ||
        set_attr(vd->fn[RT_VD_CONV_WIDE], 8, RT_VD_CONVW_SMEM) != CUDA_SUCCESS ||
        set_attr(vd->fn[RT_VD_CONV_WIDE_BLK], 8, RT_VD_CONVW_SMEM) != CUDA_SUCCESS) {
        if (vd->mod) st->cu.cuModuleUnload(vd->mod);
        free(vd);
        RT_VD_ERR("ERR_CUDA", "loading the VD PTX module or conv shared memory opt-in failed: %d", r);
        return false;
    }
    (void)set_attr(vd->fn[RT_VD_CONV], 9, 100); (void)set_attr(vd->fn[RT_VD_CONV_BLK], 9, 100);
    (void)set_attr(vd->fn[RT_VD_CONV_WIDE], 9, 100); (void)set_attr(vd->fn[RT_VD_CONV_WIDE_BLK], 9, 100);
    if (!st->cublaslt && !rt_cublaslt_init(st, errbuf, errsz)) {
        if (vd->mod) st->cu.cuModuleUnload(vd->mod);
        free(vd); strcpy(errcode, "ERR_CUDA"); return false;
    }
    st->cu.vdit = vd; st->cu.vdit_teardown = rt_vd_teardown;
    return true;
#endif
}

static int rt_vd_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, unsigned smem, void **params,
                        char *errcode, char *errbuf, size_t errsz) {
    RtVdState *vd = (RtVdState *)st->cu.vdit;
    if (gx == 0u || gy == 0u || gy > 65535u) { RT_VD_ERR("ERR_INVALID_ARG", "VD kernel %d grid overflow", fn); return -1; }
    CUresult r = st->cu.cuLaunchKernel(vd->fn[fn], gx, gy, 1u, bx, 1u, 1u, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { RT_VD_ERR("ERR_CUDA", "VD kernel %d launch failed: %d", fn, r); return -1; }
    st->cuda_launches++;
    return 1;
}

static bool rt_vd_scratch(RtState *st, size_t bytes, char *errcode, char *errbuf, size_t errsz) {
    RtVdState *vd = (RtVdState *)st->cu.vdit;
    if (vd->scratch_bytes >= bytes) return true;
    if (st->cu.is_capturing) { RT_VD_ERR("ERR_CAPTURE", "VD scratch is cold (%zu bytes)", bytes); return false; }
    size_t cap = bytes < ((size_t)1 << 20) ? ((size_t)1 << 20) : bytes;
    CUdeviceptr p = 0;
    if (st->cu.cuMemAlloc_v2(&p, cap) != CUDA_SUCCESS) { RT_VD_ERR("ERR_OOM", "VD scratch alloc failed"); return false; }
    if (vd->scratch) { (void)rt_cuda_sync(st); st->cu.cuMemFree_v2(vd->scratch); }
    vd->scratch = p; vd->scratch_bytes = cap; st->cuda_allocs++;
    return true;
}

/* ---------------------------------------------------------------------------
 * cuBLASLt GEMM driver (validation delegated to vd_as_plan verb 1)
 * ------------------------------------------------------------------------- */
static RtVdPlan *rt_vd_plan_find(RtVdState *vd, const RtVdPlan *key) {
    for (int i = 0; i < RT_VD_PLANS; ++i) {
        RtVdPlan *p = &vd->plans[i];
        if (p->used && p->m == key->m && p->n == key->n && p->k == key->k && p->ep == key->ep && p->wt == key->wt &&
            p->cdt == key->cdt && p->adt == key->adt && p->lda == key->lda && p->ldb == key->ldb && p->ldc == key->ldc)
            return p;
    }
    return NULL;
}

static cublasStatus_t rt_vd_matmul(RtState *st, RtLtStreamWs *sw, const RtVdPlan *p, const RtLtAlgo *algo, size_t ws,
                                   CUdeviceptr a, CUdeviceptr b, CUdeviceptr c) {
    struct RtCublasLt *lt = st->cublaslt;
    const float alpha = 1.0f, beta = 0.0f;
    return lt->matmul(lt->handle, p->op, &alpha, (const void *)(uintptr_t)b, p->la, (const void *)(uintptr_t)a, p->lb,
                      &beta, (void *)(uintptr_t)c, p->lc, (void *)(uintptr_t)c, p->lc, algo,
                      (void *)(uintptr_t)sw->workspace, ws, st->cu.stream);
}

static float rt_vd_time_algo(RtState *st, RtLtStreamWs *sw, const RtVdPlan *p, const RtLtHeuristic *h,
                             CUdeviceptr a, CUdeviceptr b, CUdeviceptr c) {
    CudaApi *cu = &st->cu; float ms = INFINITY;
    if (rt_vd_matmul(st, sw, p, &h->algo, h->workspace_size, a, b, c) != CUBLAS_STATUS_SUCCESS ||
        cu->cuEventRecord(cu->ev_start, cu->stream) != CUDA_SUCCESS) return INFINITY;
    for (int i = 0; i < 3; ++i)
        if (rt_vd_matmul(st, sw, p, &h->algo, h->workspace_size, a, b, c) != CUBLAS_STATUS_SUCCESS) return INFINITY;
    if (cu->cuEventRecord(cu->ev_stop, cu->stream) != CUDA_SUCCESS || cu->cuEventSynchronize(cu->ev_stop) != CUDA_SUCCESS ||
        cu->cuEventElapsedTime(&ms, cu->ev_start, cu->ev_stop) != CUDA_SUCCESS) return INFINITY;
    return ms;
}

static bool rt_vd_plan_make(RtState *st, RtLtStreamWs *sw, RtVdPlan *key, CUdeviceptr a, CUdeviceptr b, CUdeviceptr c,
                            CUdeviceptr bias, char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt; RtVdState *vd = (RtVdState *)st->cu.vdit;
    int32_t ta = key->wt ? CUBLAS_OP_T : CUBLAS_OP_N, tb = CUBLAS_OP_N;
    uint32_t ep = key->ep == 0 ? RT_LT_NONE : (key->ep == 1 ? RT_LT_BIAS : RT_LT_GELU_BIAS);
    cudaDataType_t cdt = key->cdt == DT_F32 ? CUDA_R_32F : CUDA_R_16BF;
    cudaDataType_t adt = key->adt == DT_F32 ? CUDA_R_32F : CUDA_R_16BF;
    void *bp = (void *)(uintptr_t)bias;
    cublasStatus_t s = lt->op_create(&key->op, CUBLAS_COMPUTE_32F, CUDA_R_32F);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(key->op, RT_LT_DESC_TRANSA, &ta, sizeof(ta));
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(key->op, RT_LT_DESC_TRANSB, &tb, sizeof(tb));
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(key->op, RT_LT_DESC_EPILOGUE, &ep, sizeof(ep));
    if (s == CUBLAS_STATUS_SUCCESS && bias) s = lt->op_set(key->op, RT_LT_DESC_BIAS_POINTER, &bp, sizeof(bp));
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->layout_create(&key->la, adt, key->wt ? (uint64_t)key->k : (uint64_t)key->n,
                                                          key->wt ? (uint64_t)key->n : (uint64_t)key->k, key->ldb);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->layout_create(&key->lb, adt, (uint64_t)key->k, (uint64_t)key->m, key->lda);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->layout_create(&key->lc, cdt, (uint64_t)key->n, (uint64_t)key->m, key->ldc);
    RtLtHeuristic cand[24]; int count = 0, best = -1; float best_ms = INFINITY;
    if (s == CUBLAS_STATUS_SUCCESS)
        s = lt->heuristic(lt->handle, key->op, key->la, key->lb, key->lc, key->lc, lt->pref, 24, cand, &count);
    bool tune = st->cu.has_batch_events && (double)key->m * key->n * key->k >= 1.0e8;
    for (int i = 0; s == CUBLAS_STATUS_SUCCESS && i < count; ++i) {
        if (cand[i].state != CUBLAS_STATUS_SUCCESS || cand[i].workspace_size > RT_LT_WORKSPACE_BYTES) continue;
        if (!tune) { best = i; break; }
        float ms = rt_vd_time_algo(st, sw, key, &cand[i], a, b, c);
        if (best < 0 || ms < best_ms) { best = i; best_ms = ms; }
    }
    if (best < 0) { rt_vd_plan_free(lt, key); RT_VD_ERR("ERR_UNSUPPORTED", "no cuBLASLt plan for VD_GEMM (status %d)", s); return false; }
    key->algo = cand[best].algo; key->ws = cand[best].workspace_size;
    RtVdPlan *slot = &vd->plans[0];
    for (int i = 0; i < RT_VD_PLANS; ++i) {
        if (!vd->plans[i].used) { slot = &vd->plans[i]; break; }
        if (vd->plans[i].used < slot->used) slot = &vd->plans[i];
    }
    if (slot->used) rt_vd_plan_free(lt, slot);
    key->used = ++vd->clock; *slot = *key;
    return true;
}

static int rt_vd_gemm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtVdPlanReq req; RtVdPlanOut out; RtVdPtr ps[4];
    rt_vd_req_init(&req, 1);
    req.d[0] = strcmp(a[0], "none") == 0 ? 0 : strcmp(a[0], "bias") == 0 ? 1 : strcmp(a[0], "gelu_bias") == 0 ? 2 : -1;
    if (!rt_parse_i64(a[2], &req.d[1]) || !rt_parse_i64(a[4], &req.d[2]) || !rt_vd_i64s(a + 7, 5, req.d + 3)) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_GEMM: invalid dimension arguments"); return -1;
    }
    rt_vd_resolve(st, a[1], &ps[0], &req.p[0]); rt_vd_resolve(st, a[3], &ps[1], &req.p[1]);
    rt_vd_resolve(st, a[5], &ps[2], &req.p[2]); rt_vd_resolve(st, a[6], &ps[3], &req.p[3]);
    if (!rt_vd_run_plan(&req, &out, "VD_GEMM: pointer, dtype, bounds, alignment or alias error", errcode, errbuf, errsz)) return -1;
    RtVdPlan key; memset(&key, 0, sizeof(key));
    key.ep = (int)req.d[0]; key.lda = req.d[1]; key.ldb = req.d[2]; key.ldc = req.d[3];
    key.m = (int)req.d[4]; key.n = (int)req.d[5]; key.k = (int)req.d[6]; key.wt = (int)req.d[7];
    key.adt = (int)out.aux0; key.cdt = (int)out.aux1;
    CUdeviceptr pa = rt_vd_dev(&ps[0]), pb = rt_vd_dev(&ps[1]), pbias = rt_vd_dev(&ps[2]), pc = rt_vd_dev(&ps[3]);
    RtLtStreamWs *sw = rt_lt_stream_ws(st, errcode, errbuf, errsz);
    if (!sw) return -1;
    RtVdState *vd = (RtVdState *)st->cu.vdit;
    RtVdPlan *p = rt_vd_plan_find(vd, &key);
    if (!p) {
        if (st->cu.is_capturing) { RT_VD_ERR("ERR_CAPTURE", "VD_GEMM shape %dx%dx%d is cold", key.m, key.n, key.k); return -1; }
        if (!rt_vd_plan_make(st, sw, &key, pa, pb, pc, pbias, errcode, errbuf, errsz)) return -1;
        p = rt_vd_plan_find(vd, &key);
    }
    p->used = ++vd->clock;
    if (!rt_vd_capture(st, ps, 4, errcode, errbuf, errsz)) return -1;
    struct RtCublasLt *lt = st->cublaslt; void *bp = (void *)(uintptr_t)pbias;
    cublasStatus_t s = pbias ? lt->op_set(p->op, RT_LT_DESC_BIAS_POINTER, &bp, sizeof(bp)) : CUBLAS_STATUS_SUCCESS;
    if (s == CUBLAS_STATUS_SUCCESS) s = rt_vd_matmul(st, sw, p, &p->algo, p->ws, pa, pb, pc);
    if (s != CUBLAS_STATUS_SUCCESS) { RT_VD_ERR("ERR_CUDA", "VD_GEMM cublasLtMatmul failed: %d", s); return -1; }
    st->cublas_calls++;
    return 1;
}

/* ---------------------------------------------------------------------------
 * Flow-matching schedule & UniPC coefficients (libm f32/f64 transcendentals;
 * integer step order delegated to Alien-S vd_as_unipc_order)
 * ------------------------------------------------------------------------- */
typedef struct { int steps; float sig[RT_VD_MAX_STEPS + 1]; int64_t ts[RT_VD_MAX_STEPS]; } RtVdSched;
typedef struct { float A, B, C, rk, r0, r1; } RtVdCo;

static void rt_vd_sched(int steps, double shift, RtVdSched *s) {
    s->steps = steps;
    double step = (1.0 / 1000.0 - 1.0) / (double)steps;
    for (int i = 0; i < steps; ++i) {
        double v = (double)i * step + 1.0;
        v = shift * v / (1.0 + (shift - 1.0) * v);
        if (i == 0 && fabs(v - 1.0) < 1e-6) v -= 1e-6;
        s->ts[i] = (int64_t)(v * 1000.0); s->sig[i] = (float)v;
    }
    s->sig[steps] = 0.0f;
}

static float rt_vd_lam(float sg) { volatile float al = 1.0f - sg, la = logf(al), ls = logf(sg); return la - ls; }

static RtVdCo rt_vd_coeffs(const RtVdSched *s, int ti, int si, int order, int oi, bool solve) {
    RtVdCo co = {0, 0, 0, 1.0f, 0, 0};
    volatile float st = s->sig[ti], ss = s->sig[si], ls = rt_vd_lam(ss), h = rt_vd_lam(st) - ls;
    volatile float hh = -h, hp1 = expm1f(hh), bh = expm1f(hh);
    volatile float hpk = hp1 / hh - 1.0f, b1 = hpk * 1.0f / bh;
    volatile float hpk2 = hpk / hh - 0.5f, b2 = hpk2 * 2.0f / bh, at = 1.0f - st;
    co.A = st / ss; co.B = at * hp1; co.C = at * bh;
    if (order == 2) co.rk = (rt_vd_lam(s->sig[oi]) - ls) / h;
    if (solve && order == 1) co.r1 = 0.5f;
    if (solve && order == 2) {
        float a11 = 1.0f, a12 = 1.0f, a21 = co.rk, a22 = 1.0f, y1 = b1, y2 = b2;
        if (fabsf(a21) > fabsf(a11)) {
            float t = a11; a11 = a21; a21 = t; t = a12; a12 = a22; a22 = t; t = y1; y1 = y2; y2 = t;
        }
        volatile float l = a21 / a11, u22 = a22 - l * a12, z2 = y2 - l * y1, x2 = z2 / u22, x1 = (y1 - a12 * x2) / a11;
        co.r0 = x1; co.r1 = x2;
    }
    return co;
}

static void rt_vd_unipc_params(const RtVdSched *s, int k, double g, int nb, RtVdUni *u) {
    memset(u, 0, sizeof(*u));
    u->sig = s->sig[k]; u->g = (float)g; u->cfg = nb == 2 ? 1u : 0u;
    if (k > 0) {
        int oc = (int)vd_as_unipc_order(s->steps, k - 1);
        RtVdCo c = rt_vd_coeffs(s, k, k - 1, oc, k - 2, true);
        u->corr = 1u; u->ocorr = (uint32_t)oc;
        u->cA = c.A; u->cB = c.B; u->cC = c.C; u->rkc = c.rk; u->rc0 = c.r0; u->rc1 = c.r1;
    }
    int op = (int)vd_as_unipc_order(s->steps, k);
    RtVdCo p = rt_vd_coeffs(s, k + 1, k, op, k - 1, false);
    u->opred = (uint32_t)op; u->pA = p.A; u->pB = p.B; u->pC = p.C; u->rkp = p.rk;
}

/* ---------------------------------------------------------------------------
 * Thin launch verb wrappers (all validation & grid planning in vd_as_plan)
 * ------------------------------------------------------------------------- */
static int rt_vd_launch_planned(RtState *st, const RtVdPlanOut *out, const RtVdPtr *ps, int nps, void **params,
                                char *errcode, char *errbuf, size_t errsz) {
    if (nps > 0 && !rt_vd_capture(st, ps, nps, errcode, errbuf, errsz)) return -1;
    return rt_vd_launch(st, (int)out->fn, (unsigned)out->gx, (unsigned)out->gy, (unsigned)out->bx,
                        (unsigned)out->smem, params, errcode, errbuf, errsz);
}

static int rt_vd_ln_mod(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtVdPlanReq req; RtVdPlanOut out; RtVdPtr ps[9]; double eps = 0.0;
    rt_vd_req_init(&req, 2);
    static const int pidx[9] = {0, 2, 5, 6, 8, 9, 10, 11, 12};
    for (int i = 0; i < 9; ++i) rt_vd_resolve(st, a[pidx[i]], &ps[i], &req.p[i]);
    if (!rt_parse_i64(a[1], &req.d[0]) || !rt_parse_i64(a[3], &req.d[1]) || !rt_parse_i64(a[4], &req.d[2]) ||
        !rt_parse_i64(a[7], &req.d[3]) || !rt_parse_i64(a[13], &req.d[4]) || !rt_vd_i64s(a + 14, 2, req.d + 5)) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_LN_MOD: invalid integer args"); return -1;
    }
    req.d[7] = (rt_vd_float(a[16], &eps) && eps >= 0.0) ? 1 : 0;
    if (!rt_vd_run_plan(&req, &out, "VD_LN_MOD: invalid args, bounds, alignment or alias", errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[9]; for (int i = 0; i < 9; ++i) p[i] = rt_vd_dev(&ps[i]);
    uint32_t ux = (uint32_t)req.d[0], uy = (uint32_t)req.d[1], uo = (uint32_t)req.d[4];
    uint32_t ur = (uint32_t)req.d[2], un = (uint32_t)req.d[3], uD = (uint32_t)req.d[6]; float fe = (float)eps;
    void *pr[] = {&p[0], &ux, &p[1], &uy, &ur, &p[2], &p[3], &un, &p[4], &p[5], &p[6], &p[7], &p[8], &uo, &uD, &fe};
    return rt_vd_launch_planned(st, &out, ps, 9, pr, errcode, errbuf, errsz);
}

static int rt_vd_qknorm_rope(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtVdPlanReq req; RtVdPlanOut out; RtVdPtr ps[8]; double eps = 0.0;
    rt_vd_req_init(&req, 3);
    static const int pidx[8] = {0, 5, 6, 7, 8, 9, 10, 11};
    for (int i = 0; i < 8; ++i) rt_vd_resolve(st, a[pidx[i]], &ps[i], &req.p[i]);
    if (!rt_vd_i64s(a + 1, 4, req.d) || !rt_vd_i64s(a + 12, 3, req.d + 4)) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_QKNORM_ROPE: invalid integer args"); return -1;
    }
    req.d[7] = (rt_vd_float(a[15], &eps) && eps >= 0.0) ? 1 : 0;
    if (!rt_vd_run_plan(&req, &out, "VD_QKNORM_ROPE: invalid args, bounds, alignment or alias", errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[8]; for (int i = 0; i < 8; ++i) p[i] = rt_vd_dev(&ps[i]);
    uint32_t uld = (uint32_t)req.d[0], uS = (uint32_t)req.d[5], uH = (uint32_t)req.d[6];
    uint32_t qo = (uint32_t)out.aux0, ko = (uint32_t)out.aux1, vo = (uint32_t)out.aux2; float fe = (float)eps;
    void *pr[] = {&p[0], &uld, &qo, &ko, &vo, &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &uS, &uH, &fe};
    return rt_vd_launch_planned(st, &out, ps, 8, pr, errcode, errbuf, errsz);
}

/* Executes standard launch verbs (4..7, 9..17, 25) via Alien-S vd_as_plan. */
static int rt_vd_exec_simple(RtState *st, int vi, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtVdPlanReq req; RtVdPlanOut out; RtVdPtr ps[5]; CUdeviceptr p[5] = {0}; uint32_t u[8] = {0};
    double flt_d = 0.0; float flt = 0.0f;
    rt_vd_req_init(&req, vi);
    int nps = 0, cap_n = 0;
    bool ok = true;
    switch (vi) {
        case 4: nps = cap_n = 2; ok = rt_vd_i64s(a + 2, 4, req.d); break;
        case 5: nps = cap_n = 3; for (int i = 0; i < 3; ++i) rt_vd_resolve(st, a[1 + i], &ps[i], &req.p[i]);
                ok = rt_parse_i64(a[0], &req.d[0]) && rt_vd_i64s(a + 4, 2, req.d + 1); break;
        case 6: nps = cap_n = 3; for (int i = 0; i < 3; ++i) rt_vd_resolve(st, a[1 + i], &ps[i], &req.p[i]);
                ok = rt_parse_i64(a[0], &req.d[0]) && rt_parse_i64(a[4], &req.d[1]); break;
        case 7: nps = cap_n = 2; ok = rt_vd_i64s(a + 2, 5, req.d); break;
        case 9: nps = cap_n = 4; ok = rt_vd_i64s(a + 4, 2, req.d); break;
        case 10: nps = cap_n = 3; ok = rt_vd_i64s(a + 3, 5, req.d); break;
        case 11: nps = cap_n = 3; ok = rt_vd_i64s(a + 3, 6, req.d); break;
        case 12: nps = cap_n = 5; ok = rt_vd_i64s(a + 5, 9, req.d);
                 req.d[9] = getenv("ALIEN_VD_CONV_NARROW") != NULL ? 1 : 0; break;
        case 13: nps = cap_n = 3; ok = rt_vd_i64s(a + 3, 6, req.d); break;
        case 14: nps = cap_n = 2; ok = rt_vd_i64s(a + 2, 6, req.d); break;
        case 15: nps = cap_n = 2; ok = rt_vd_i64s(a + 2, 2, req.d);
                 req.d[2] = rt_vd_float(a[4], &flt_d) ? 1 : 0; flt = (float)flt_d; break;
        case 16: nps = cap_n = 3; ok = rt_vd_i64s(a + 3, 4, req.d); break;
        case 17: nps = 2; ok = rt_vd_i64s(a + 2, 5, req.d); break;
        default: nps = 2; ok = rt_vd_i64s(a + 2, 3, req.d); break;
    }
    if (vi != 5 && vi != 6)
        for (int i = 0; i < nps; ++i) rt_vd_resolve(st, a[i], &ps[i], &req.p[i]);
    if (!ok || !rt_vd_run_plan(&req, &out, "VD launch: invalid args, bounds, alignment or alias", errcode, errbuf, errsz))
        return -1;
    for (int i = 0; i < nps; ++i) p[i] = rt_vd_dev(&ps[i]);
    for (int i = 0; i < 8; ++i) u[i] = (uint32_t)req.d[i];
    uint32_t ua0 = (uint32_t)out.aux0;
    uint64_t n8 = (uint64_t)req.d[1] / 8u, bc = (uint64_t)req.d[2], n64 = (uint64_t)req.d[1];
    switch (vi) {
        case 4:  { void *pr[] = {&p[0], &p[1], &u[0], &u[1], &u[2], &u[3]}; return rt_vd_launch_planned(st, &out, ps, cap_n, pr, errcode, errbuf, errsz); }
        case 5:  { void *pr[] = {&u[0], &p[0], &p[1], &p[2], &n8, &bc}; return rt_vd_launch_planned(st, &out, ps, cap_n, pr, errcode, errbuf, errsz); }
        case 6:  { void *pr[] = {&u[0], &p[0], &p[1], &p[2], &n64}; return rt_vd_launch_planned(st, &out, ps, cap_n, pr, errcode, errbuf, errsz); }
        case 7:  { void *pr[] = {&p[0], &p[1], &u[0], &u[1], &u[2], &u[3], &u[4]}; return rt_vd_launch_planned(st, &out, ps, cap_n, pr, errcode, errbuf, errsz); }
        case 9:  { void *pr[] = {&p[0], &p[1], &p[2], &p[3], &u[0], &u[1]}; return rt_vd_launch_planned(st, &out, ps, cap_n, pr, errcode, errbuf, errsz); }
        case 10: { void *pr[] = {&p[0], &p[1], &p[2], &u[0], &u[1], &u[2], &u[3], &u[4]}; return rt_vd_launch_planned(st, &out, ps, cap_n, pr, errcode, errbuf, errsz); }
        case 11: { float sc = (float)sqrt((double)req.d[3]); void *pr[] = {&p[0], &p[1], &p[2], &u[0], &u[1], &u[2], &u[3], &u[4], &u[5], &sc};
                   return rt_vd_launch_planned(st, &out, ps, cap_n, pr, errcode, errbuf, errsz); }
        case 12: { if (out.aux0) { void *sp[] = {&p[0], &p[1], &p[2], &p[4], &out.conv}; return rt_vd_launch_planned(st, &out, ps, cap_n, sp, errcode, errbuf, errsz); }
                   void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &out.conv}; return rt_vd_launch_planned(st, &out, ps, cap_n, pr, errcode, errbuf, errsz); }
        case 13: { void *pr[] = {&p[0], &p[1], &p[2], &ua0, &u[1], &u[2], &u[3], &u[4], &u[5]}; return rt_vd_launch_planned(st, &out, ps, cap_n, pr, errcode, errbuf, errsz); }
        case 14: { void *pr[] = {&p[0], &p[1], &ua0, &u[1], &u[2], &u[3], &u[4], &u[5]}; return rt_vd_launch_planned(st, &out, ps, cap_n, pr, errcode, errbuf, errsz); }
        case 15: { void *pr[] = {&p[0], &p[1], &u[1], &flt}; return rt_vd_launch_planned(st, &out, ps, cap_n, pr, errcode, errbuf, errsz); }
        case 16: { void *pr[] = {&p[0], &p[1], &p[2], &u[0], &u[1], &u[2], &u[3]}; return rt_vd_launch_planned(st, &out, ps, cap_n, pr, errcode, errbuf, errsz); }
        case 17: { void *pr[] = {&p[0], &p[1], &u[0], &u[1], &u[2], &u[3], &ua0}; return rt_vd_launch_planned(st, &out, NULL, 0, pr, errcode, errbuf, errsz); }
        default: { void *pr[] = {&p[0], &p[1], &u[0], &u[1], &u[2]}; return rt_vd_launch_planned(st, &out, NULL, 0, pr, errcode, errbuf, errsz); }
    }
}

static int rt_vd_unipc(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtVdPlanReq req; RtVdPlanOut out; RtVdPtr ps[7]; double g = 1.0, shift = 1.0;
    rt_vd_req_init(&req, 8);
    rt_vd_resolve(st, a[0], &ps[0], &req.p[0]);
    for (int i = 0; i < 6; ++i) rt_vd_resolve(st, a[2 + i], &ps[1 + i], &req.p[1 + i]);
    if (!rt_parse_i64(a[1], &req.d[0]) || !rt_vd_i64s(a + 8, 5, req.d + 1) ||
        !rt_parse_i64(a[14], &req.d[7]) || !rt_parse_i64(a[15], &req.d[8])) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_UNIPC: invalid integer args"); return -1;
    }
    req.d[6] = rt_vd_float(a[13], &g) ? 1 : 0;
    req.d[9] = (rt_vd_float(a[16], &shift) && shift > 0.0) ? 1 : 0;
    if (!rt_vd_run_plan(&req, &out, "VD_UNIPC: invalid args, bounds or alias", errcode, errbuf, errsz)) return -1;
    RtVdSched sch; RtVdUni u;
    rt_vd_sched((int)req.d[7], shift, &sch);
    rt_vd_unipc_params(&sch, (int)req.d[8], g, (int)req.d[5], &u);
    CUdeviceptr p[7]; for (int i = 0; i < 7; ++i) p[i] = rt_vd_dev(&ps[i]);
    uint32_t uld = (uint32_t)req.d[0], uC = (uint32_t)req.d[1], uT = (uint32_t)req.d[2], uH = (uint32_t)req.d[3], uW = (uint32_t)req.d[4];
    void *pr[] = {&p[0], &uld, &uC, &uT, &uH, &uW, &u, &p[1], &p[2], &p[3], &p[4], &p[5], &p[6]};
    return rt_vd_launch_planned(st, &out, ps, 7, pr, errcode, errbuf, errsz);
}

/* ---------------------------------------------------------------------------
 * Synchronous comparison, schedule/RoPE/tproj upload, and Alien-S PNG/GIF/filmstrip I/O
 * ------------------------------------------------------------------------- */
static bool rt_vd_upload_sync(RtState *st, CUdeviceptr dst, const void *src, size_t bytes) {
    return st->cu.cuMemcpyHtoDAsync_v2(dst, src, bytes, st->cu.stream) == CUDA_SUCCESS &&
           st->cu.cuStreamSynchronize(st->cu.stream) == CUDA_SUCCESS;
}

static uint8_t *rt_vd_download(RtState *st, const RtVdPtr *p, size_t n) {
    uint8_t *h = (uint8_t *)malloc(n ? n : 1);
    if (h && (st->cu.cuMemcpyDtoHAsync_v2(h, rt_vd_dev(p), n, st->cu.stream) != CUDA_SUCCESS ||
              st->cu.cuStreamSynchronize(st->cu.stream) != CUDA_SUCCESS)) { free(h); h = NULL; }
    return h;
}

static bool rt_vd_write_file(RtState *st, const char *path, const uint8_t *buf, size_t len, const char **code, const char **msg) {
    RtPathRef ref; char tmp[NAME_MAX + 1];
    if (!rt_pg_resolve(st, path, true, &ref, code, msg)) return false;
    int fd = rt_pg_create_tmp(&ref, (unsigned long long)rt_fast_now_ns(), tmp, sizeof(tmp));
    size_t off = 0;
    while (fd >= 0 && off < len) {
        ssize_t w = write(fd, buf + off, len - off);
        if (w < 0 && errno == EINTR) continue;
        if (w <= 0) break;
        off += (size_t)w;
    }
    bool wrote = fd >= 0 && off == len && fsync(fd) == 0;
    if (fd >= 0) close(fd);
    if (fd >= 0 && !wrote) unlinkat(ref.dirfd, tmp, 0);
    *code = "ERR_IO"; *msg = fd < 0 ? "cannot create the temp file" : "write failed";
    bool ok = wrote && rt_pg_commit_tmp(&ref, tmp, msg);
    rt_pg_release(&ref);
    return ok;
}

static uint8_t *rt_vd_png_encode(const uint8_t *rgb, uint32_t w, uint32_t h, size_t *len) {
    return rt_png_encode_rgb(rgb, w, h, len);
}

static uint8_t *rt_vd_gif_encode(const uint8_t *rgb, uint32_t F, uint32_t H, uint32_t W, uint32_t delay, size_t *len) {
    if (!rgb || !len) return NULL;
    uint64_t gp[7] = {0};
    if (vd_as_gif_plan((int64_t)F, (int64_t)H, (int64_t)W, (uint8_t *)gp, (int64_t)sizeof(gp)) != 0) return NULL;
    size_t fpx = (size_t)gp[0], trgb = (size_t)gp[2], ws_sz = (size_t)gp[3], fb_sz = (size_t)gp[4];
    size_t step = (size_t)gp[5], ns = (size_t)gp[6], scr_sz = 6144u + ns * 4u;
    uint8_t *smp = (uint8_t *)malloc(ns * 4u), *scr = (uint8_t *)malloc(scr_sz);
    uint8_t *ws = (uint8_t *)malloc(ws_sz), *fbuf = (uint8_t *)malloc(fb_sz), pal[768];
    size_t cap = (size_t)1u << 20, out_n = 0;
    if (cap < 800u + fb_sz + 1u) cap = 800u + fb_sz + 1u;
    uint8_t *out = (uint8_t *)malloc(cap);
    bool ok = smp && scr && ws && fbuf && out;
    int64_t wh = ((int64_t)W << 32) | (int64_t)H;
    int64_t wh_d = ((int64_t)W << 32) | ((int64_t)H << 16) | (int64_t)(delay & 0xffffu);
    if (ok) ok = vd_as_gif_sample(rgb, (int64_t)trgb, smp, (int64_t)(ns * 4u), (int64_t)step, (int64_t)ns) == 0 &&
                 vd_as_gif_median_cut(smp, (int64_t)(ns * 4u), pal, 768, scr, (int64_t)scr_sz) > 0 &&
                 vd_as_gif_lut(pal, 768, ws, (int64_t)ws_sz) == 0 &&
                 vd_as_gif_header(pal, 768, out, (int64_t)cap, wh) == 800;
    if (ok) out_n = 800u;
    for (uint32_t f = 0; ok && f < F; ++f) {
        const uint8_t *fr = rgb + (size_t)f * fpx * 3u;
        int64_t fn = 0;
        ok = vd_as_gif_dither(fr, (int64_t)(fpx * 3u), ws, (int64_t)ws_sz, wh) == 0 &&
             (fn = vd_as_gif_lzw_frame(ws, (int64_t)ws_sz, fbuf, (int64_t)fb_sz, wh_d)) > 0;
        if (!ok) break;
        size_t need = 0;
        if (__builtin_add_overflow(out_n, (size_t)fn + 1u, &need)) { ok = false; break; }
        if (need > cap) {
            size_t nc = cap;
            while (nc < need) nc = (nc > SIZE_MAX / 2u) ? need : nc * 2u;
            uint8_t *np = (uint8_t *)realloc(out, nc);
            if (!np) { ok = false; break; }
            out = np; cap = nc;
        }
        memcpy(out + out_n, fbuf, (size_t)fn); out_n += (size_t)fn;
    }
    if (ok) out[out_n++] = 0x3Bu;
    free(smp); free(scr); free(ws); free(fbuf);
    if (!ok) { free(out); return NULL; }
    *len = out_n;
    return out;
}

static int rt_vd_compare(RtState *st, char **a, char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    RtVdPlanReq req; RtVdPlanOut out; RtVdPtr ps[2]; rt_vd_req_init(&req, 18);
    rt_vd_resolve(st, a[0], &ps[0], &req.p[0]); rt_vd_resolve(st, a[1], &ps[1], &req.p[1]);
    if (!rt_parse_i64(a[2], &req.d[0])) { RT_VD_ERR("ERR_INVALID_ARG", "VD_COMPARE: bad n"); return -1; }
    req.d[1] = st->cu.is_capturing ? 1 : 0;
    if (!rt_vd_run_plan(&req, &out, "VD_COMPARE expects a b n (f32|bf16|u8, outside capture)", errcode, errbuf, errsz)) return -1;
    const uint32_t nb = 512;
    if (!rt_vd_scratch(st, nb * 6 * sizeof(double), errcode, errbuf, errsz)) return -1;
    CUdeviceptr pa = rt_vd_dev(&ps[0]), pb = rt_vd_dev(&ps[1]), part = ((RtVdState *)st->cu.vdit)->scratch;
    uint32_t da = (uint32_t)out.aux0, db = (uint32_t)out.aux1; uint64_t un = (uint64_t)req.d[0];
    void *pr[] = {&pa, &da, &pb, &db, &un, &part};
    if (rt_vd_launch(st, RT_VD_COMPARE, nb, 1u, 256u, 0u, pr, errcode, errbuf, errsz) < 0) return -1;
    double host[512 * 6], acc[6] = {0, 0, 0, 0, 0, 0};
    if (st->cu.cuMemcpyDtoHAsync_v2(host, part, sizeof(host), st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuStreamSynchronize(st->cu.stream) != CUDA_SUCCESS) { RT_VD_ERR("ERR_CUDA", "VD_COMPARE readback failed"); return -1; }
    for (uint32_t b = 0; b < nb; ++b)
        for (int k = 0; k < 6; ++k) acc[k] = k == 2 ? fmax(acc[k], host[b * 6 + k]) : acc[k] + host[b * 6 + k];
    double rel = acc[5] > 0.0 ? sqrt(acc[0] / acc[5]) : sqrt(acc[0]);
    double cosv = acc[4] > 0.0 && acc[5] > 0.0 ? acc[3] / sqrt(acc[4] * acc[5]) : (acc[0] == 0.0 ? 1.0 : 0.0);
    double mse = acc[0] / (double)req.d[0], mad = acc[1] / (double)req.d[0];
    double psnr = mse > 0.0 ? 10.0 * log10(255.0 * 255.0 / mse) : 999.0;
    snprintf(payload, psz,
             "n=%" PRId64 " rel_l2=%.6e cos=%.9f mean_abs=%.6e max_abs=%.6e psnr255=%.3f rel_l2_e9=%.0f cos_e9=%.0f "
             "mean_abs_e9=%.0f max_abs_e9=%.0f psnr255_e6=%.0f",
             req.d[0], rel, cosv, mad, acc[2], psnr, rel * 1e9, cosv * 1e9, mad * 1e9, acc[2] * 1e9, psnr * 1e6);
    return 1;
}

static int rt_vd_tproj(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtVdPlanReq req; RtVdPlanOut out; RtVdPtr ps[1]; double shift = 0.0; rt_vd_req_init(&req, 19);
    rt_vd_resolve(st, a[0], &ps[0], &req.p[0]);
    if (!rt_parse_i64(a[1], &req.d[0]) || !rt_parse_i64(a[2], &req.d[2])) { RT_VD_ERR("ERR_INVALID_ARG", "VD_TPROJ: bad args"); return -1; }
    req.d[1] = (rt_vd_float(a[3], &shift) && shift > 0.0) ? 1 : 0; req.d[3] = st->cu.is_capturing ? 1 : 0;
    if (!rt_vd_run_plan(&req, &out, "VD_TPROJ expects out(f32 >= 256) steps k shift (outside capture)", errcode, errbuf, errsz)) return -1;
    RtVdSched s; rt_vd_sched((int)req.d[0], shift, &s);
    float t = (float)s.ts[req.d[2]], buf[256];
    for (int i = 0; i < 128; ++i) {
        volatile float ex = (float)(-9.210340371976184) * (float)i, ex2 = ex / 128.0f, arg = t * (float)exp((double)ex2);
        buf[i] = (float)cos((double)arg); buf[128 + i] = (float)sin((double)arg);
    }
    if (!rt_vd_upload_sync(st, rt_vd_dev(&ps[0]), buf, sizeof(buf))) { RT_VD_ERR("ERR_CUDA", "VD_TPROJ upload failed"); return -1; }
    return 1;
}

static size_t rt_vd_fmt_advance(size_t o, size_t psz, int r) {
    if (r <= 0 || o >= psz) return o;
    size_t n = (size_t)r; return n < psz - o ? o + n : psz;
}

static int rt_vd_sched_verb(char **a, char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    int64_t n = 0; double shift = 0.0;
    if (!rt_parse_i64(a[0], &n) || n < 1 || n > 200 || !rt_vd_float(a[1], &shift) || shift <= 0.0) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_SCHED expects steps(1..200) shift(>0)"); return -1;
    }
    RtVdSched s; rt_vd_sched((int)n, shift, &s);
    size_t o = psz > 0 ? rt_vd_fmt_advance(0, psz, snprintf(payload, psz, "steps=%d t=", (int)n)) : 0;
    for (int i = 0; i < (int)n && o < psz; ++i)
        o = rt_vd_fmt_advance(o, psz, snprintf(payload + o, psz - o, i ? ",%lld" : "%lld", (long long)s.ts[i]));
    if (o < psz) o = rt_vd_fmt_advance(o, psz, snprintf(payload + o, psz - o, " sigma="));
    for (int i = 0; i <= (int)n && o < psz; ++i)
        o = rt_vd_fmt_advance(o, psz, snprintf(payload + o, psz - o, i ? ",%.8f" : "%.8f", s.sig[i]));
    return 1;
}

static int rt_vd_rope_table(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtVdPlanReq req; RtVdPlanOut out; RtVdPtr ps[2]; rt_vd_req_init(&req, 21);
    rt_vd_resolve(st, a[0], &ps[0], &req.p[0]); rt_vd_resolve(st, a[1], &ps[1], &req.p[1]);
    if (!rt_vd_i64s(a + 2, 3, req.d)) { RT_VD_ERR("ERR_INVALID_ARG", "VD_ROPE_TABLE: bad dims"); return -1; }
    req.d[3] = st->cu.is_capturing ? 1 : 0;
    if (!rt_vd_run_plan(&req, &out, "VD_ROPE_TABLE: distinct f32[f*h*w*128] outside capture", errcode, errbuf, errsz)) return -1;
    uint64_t n = (uint64_t)out.aux0;
    float *hc = (float *)malloc(n * 128 * sizeof(float)), *hs = (float *)malloc(n * 128 * sizeof(float));
    static const int axes[3] = {44, 42, 42};
    for (uint64_t p = 0; hc && hs && p < n; ++p) {
        double pos[3] = {(double)(p / (uint64_t)(req.d[1] * req.d[2])), (double)((p / (uint64_t)req.d[2]) % (uint64_t)req.d[1]),
                         (double)(p % (uint64_t)req.d[2])};
        int col = 0;
        for (int ax = 0; ax < 3; ++ax)
            for (int i = 0; i < axes[ax] / 2; ++i, col += 2) {
                double f = 1.0 / pow(10000.0, (double)(2 * i) / (double)axes[ax]);
                hc[p * 128 + col] = hc[p * 128 + col + 1] = (float)cos(pos[ax] * f);
                hs[p * 128 + col] = hs[p * 128 + col + 1] = (float)sin(pos[ax] * f);
            }
    }
    bool ok = hc && hs && rt_vd_upload_sync(st, rt_vd_dev(&ps[0]), hc, n * 128 * sizeof(float)) &&
              rt_vd_upload_sync(st, rt_vd_dev(&ps[1]), hs, n * 128 * sizeof(float));
    free(hc); free(hs);
    if (!ok) { RT_VD_ERR("ERR_CUDA", "VD_ROPE_TABLE allocation or upload failed"); return -1; }
    return 1;
}

static int rt_vd_save_media(RtState *st, char **a, int v, char *errcode, char *errbuf, size_t errsz) {
    RtVdPlanReq req; RtVdPlanOut out; RtVdPtr ps[2] = {{0}, {0}}; rt_vd_req_init(&req, v);
    rt_vd_resolve(st, a[0], &ps[0], &req.p[0]);
    if (v == 22) {
        if (!rt_vd_i64s(a + 1, 2, req.d)) { RT_VD_ERR("ERR_INVALID_ARG", "VD_SAVE_PNG: bad dims"); return -1; }
        req.d[2] = st->cu.is_capturing ? 1 : 0;
        if (!rt_vd_run_plan(&req, &out, "VD_SAVE_PNG expects rgb(u8) H W path (outside capture)", errcode, errbuf, errsz)) return -1;
        size_t len = 0; uint8_t *rgb = rt_vd_download(st, &ps[0], (size_t)req.d[0] * (size_t)req.d[1] * 3u), *png = NULL;
        if (rgb) png = rt_vd_png_encode(rgb, (uint32_t)req.d[1], (uint32_t)req.d[0], &len);
        free(rgb);
        const char *code = "ERR_CUDA", *msg = "readback or encode failed";
        bool ok = png && rt_vd_write_file(st, a[3], png, len, &code, &msg); free(png);
        if (!ok) { RT_VD_ERR(code ? code : "ERR_IO", "VD_SAVE_PNG: %s", msg ? msg : "failed"); return -1; }
        return 1;
    }
    if (v == 23) {
        if (!rt_vd_i64s(a + 1, 4, req.d)) { RT_VD_ERR("ERR_INVALID_ARG", "VD_SAVE_GIF: bad dims"); return -1; }
        req.d[4] = st->cu.is_capturing ? 1 : 0;
        if (!rt_vd_run_plan(&req, &out, "VD_SAVE_GIF expects rgb F H W fps(1..100) path", errcode, errbuf, errsz)) return -1;
        size_t n = (size_t)req.d[0] * (size_t)req.d[1] * (size_t)req.d[2] * 3u, len = 0;
        uint8_t *rgb = rt_vd_download(st, &ps[0], n), *gif = NULL;
        if (rgb) gif = rt_vd_gif_encode(rgb, (uint32_t)req.d[0], (uint32_t)req.d[1], (uint32_t)req.d[2], (uint32_t)out.aux0, &len);
        free(rgb);
        const char *code = "ERR_OOM", *msg = "readback or GIF encode failed";
        bool ok = gif && rt_vd_write_file(st, a[5], gif, len, &code, &msg); free(gif);
        if (!ok) { RT_VD_ERR(code ? code : "ERR_IO", "VD_SAVE_GIF: %s", msg ? msg : "failed"); return -1; }
        return 1;
    }
    rt_vd_resolve(st, a[1], &ps[1], &req.p[1]);
    if (!rt_vd_i64s(a + 2, 5, req.d)) { RT_VD_ERR("ERR_INVALID_ARG", "VD_FILMSTRIP: bad dims"); return -1; }
    req.d[5] = st->cu.is_capturing ? 1 : 0;
    if (!rt_vd_run_plan(&req, &out, "VD_FILMSTRIP expects a b|0 F H W n(<=16, <=F) scale(1..4) path", errcode, errbuf, errsz)) return -1;
    uint32_t F = (uint32_t)req.d[0], H = (uint32_t)req.d[1], W = (uint32_t)req.d[2], cnt = (uint32_t)req.d[3], sc = (uint32_t)req.d[4];
    uint32_t sw = (uint32_t)out.aux0, sh = (uint32_t)out.aux1, fw = (uint32_t)out.aux2, fh = (uint32_t)out.aux3;
    size_t n = (size_t)F * H * W * 3u, ssz = (size_t)sw * sh * 3u, len = 0;
    uint8_t *ha = rt_vd_download(st, &ps[0], n), *hb = ps[1].s ? rt_vd_download(st, &ps[1], n) : NULL;
    uint8_t *strip = (uint8_t *)malloc(ssz), *png = NULL;
    if (ha && (hb || !ps[1].s) && strip) {
        memset(strip, 255, ssz);
        bool blit_ok = true;
        for (uint32_t i = 0; blit_ok && i < cnt; ++i) {
            uint32_t f = cnt > 1 ? (uint32_t)(((uint64_t)i * (F - 1) + (cnt - 1) / 2) / (cnt - 1)) : 0;
            RtVdBlitCfg c1 = {sw, f, H, W, sc, 8 + i * (fw + 8), 8};
            if (vd_as_filmstrip_blit(strip, (int64_t)ssz, ha, (int64_t)n, (const uint8_t *)&c1, (int64_t)sizeof(c1)) != 0)
                blit_ok = false;
            if (blit_ok && hb) {
                RtVdBlitCfg c2 = {sw, f, H, W, sc, 8 + i * (fw + 8), 16 + fh};
                if (vd_as_filmstrip_blit(strip, (int64_t)ssz, hb, (int64_t)n, (const uint8_t *)&c2, (int64_t)sizeof(c2)) != 0)
                    blit_ok = false;
            }
        }
        if (blit_ok) png = rt_vd_png_encode(strip, sw, sh, &len);
    }
    free(ha); free(hb); free(strip);
    const char *code = "ERR_OOM", *msg = "readback or encode failed";
    bool ok = png && rt_vd_write_file(st, a[7], png, len, &code, &msg); free(png);
    if (!ok) { RT_VD_ERR(code ? code : "ERR_IO", "VD_FILMSTRIP: %s", msg ? msg : "failed"); return -1; }
    return 1;
}

static int rt_vd_run_verb(RtState *st, int vi, char **a, char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    switch (vi) {
        case 0: return 1;
        case 1: return rt_vd_gemm(st, a, errcode, errbuf, errsz);
        case 2: return rt_vd_ln_mod(st, a, errcode, errbuf, errsz);
        case 3: return rt_vd_qknorm_rope(st, a, errcode, errbuf, errsz);
        case 8: return rt_vd_unipc(st, a, errcode, errbuf, errsz);
        case 18: return rt_vd_compare(st, a, payload, psz, errcode, errbuf, errsz);
        case 19: return rt_vd_tproj(st, a, errcode, errbuf, errsz);
        case 21: return rt_vd_rope_table(st, a, errcode, errbuf, errsz);
        case 22: case 23: case 24: return rt_vd_save_media(st, a, vi, errcode, errbuf, errsz);
        default: return rt_vd_exec_simple(st, vi, a, errcode, errbuf, errsz);
    }
}

static int rt_cuda_video_dit_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                          size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "VD_", 3) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"VD_PREPARE", 0}, {"VD_GEMM", 12}, {"VD_LN_MOD", 17}, {"VD_QKNORM_ROPE", 16}, {"VD_BHSD_TO_TOK", 6},
        {"VD_EW", 6}, {"VD_EW32", 5}, {"VD_PATCHIFY", 7}, {"VD_UNIPC", 17}, {"VD_VAE_PREP", 6}, {"VD_TO_PADDED", 8},
        {"VD_RMSN", 9}, {"VD_CONV", 14}, {"VD_UPSAMPLE", 9}, {"VD_DUPUP", 8}, {"VD_SOFTMAX", 5},
        {"VD_UNPATCH_RGB", 7}, {"VD_WREORDER", 7}, {"VD_COMPARE", 3}, {"VD_TPROJ", 4}, {"VD_SCHED", 2},
        {"VD_ROPE_TABLE", 5}, {"VD_SAVE_PNG", 4}, {"VD_SAVE_GIF", 6}, {"VD_FILMSTRIP", 8}, {"VD_WPHASE", 5},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i)
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    if (vi < 0) { RT_VD_ERR("ERR_PARSE", "unknown VD verb"); return -1; }
    if (ntoks != 3 + verbs[vi].nargs) { RT_VD_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs); return -1; }
    char **a = toks + 3;
    if (vi == 20) return rt_vd_sched_verb(a, payload, psz, errcode, errbuf, errsz);
    if (!rt_vd_ensure(st, errcode, errbuf, errsz)) return -1;
#ifdef ALIEN_ML_RT_CUDA_PROFILE_H
    RtProfSample *sample = NULL;
    if (st->prof_enabled && !st->cu.is_capturing && vi != 0 && vi < 18) {
        char name[RT_PROF_NAME_BYTES];
        if (vi == 12 || vi == 11)
            snprintf(name, sizeof(name), "%s %s %sx%sx%s %s>%s", verb, a[vi == 12 ? 5 : 7], a[vi == 12 ? 6 : 3],
                     a[vi == 12 ? 7 : 4], a[vi == 12 ? 8 : 5], a[vi == 12 ? 9 : 6], a[vi == 12 ? 10 : 8]);
        else
            snprintf(name, sizeof(name), "%s", verb);
        sample = rt_prof_begin(st, st->cu.stream, name, RT_PROF_UNKNOWN, RT_PROF_UNKNOWN, 1, false);
    }
    int r = rt_vd_run_verb(st, vi, a, payload, psz, errcode, errbuf, errsz);
    if (sample) rt_prof_end(st, sample, r > 0);
    return r;
#else
    return rt_vd_run_verb(st, vi, a, payload, psz, errcode, errbuf, errsz);
#endif
}

#endif /* ALIEN_ML_RT_CUDA_VIDEO_DIT_H */
