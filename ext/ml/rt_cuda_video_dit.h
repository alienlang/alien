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
    int64_t used, m, n, k, ep, wt, cdt, adt, lda, ldb, ldc;
} RtVdPlanKey;

typedef struct {
    RtLtOp op;
    RtLtLayout la, lb, lc;
    RtLtAlgo algo;
    size_t ws;
} RtVdPlan;

typedef struct {
    CUmodule mod;
    CUfunction fn[RT_VD_NFN];
    RtVdPlanKey keys[RT_VD_PLANS];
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
_Static_assert(sizeof(RtVdPlanKey) == 88 && offsetof(RtVdPlanKey, ldc) == 80 && RT_VD_PLANS == 96 &&
               RT_LT_NONE == 1 && RT_LT_BIAS == 4 && RT_LT_GELU_BIAS == 36 &&
               CUDA_R_32F == 0 && CUDA_R_16BF == 14 && CUBLAS_OP_N == 0 && CUBLAS_OP_T == 1,
               "RtVdPlanKey & Lt constants must match VdPlanKey");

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
extern int64_t vd_as_classify_verb(const uint8_t *v, int64_t vlen, int64_t ntoks);
extern int64_t vd_as_verb_schema(int64_t vi, const uint8_t *ep, int64_t eplen, uint8_t *out, int64_t olen);
extern int64_t vd_as_pack_kargs(int64_t vi, const uint8_t *req, int64_t rlen, const uint8_t *out, int64_t olen,
                                int64_t flt_bits, uint8_t *kb, int64_t kblen);
extern int64_t vd_as_lt_cache_plan(const uint8_t *keys, int64_t klen, const uint8_t *rkey, int64_t rklen,
                                   uint8_t *desc, int64_t dlen);
extern int64_t vd_as_filmstrip_plan(const uint8_t *cfg, int64_t clen, uint8_t *blits, int64_t blen);

typedef struct { RtSlot *s; uint64_t h, off; } RtVdPtr;

static CUdeviceptr rt_vd_dev(const RtVdPtr *p) {
    return p->s ? p->s->dev_ptr + (CUdeviceptr)(p->off * rt_dtype_size(p->s->dtype)) : 0;
}

/* Parses "<handle>[+<offset>]" via Alien-S vd_as_parse_ptr and populates RtVdPtr + RtVdSlotDesc. */
static void rt_vd_resolve(RtState *st, const char *tok, RtVdPtr *p, RtVdSlotDesc *d) {
    *p = (RtVdPtr){0}; *d = (RtVdSlotDesc){0};
    RtVdPtrTok pt = {0};
    if (vd_as_parse_ptr((const uint8_t *)tok, (int64_t)strlen(tok), (uint8_t *)&pt, (int64_t)sizeof(pt)) != 0) {
        d->dtype = -2; return;
    }
    p->h = pt.handle; p->off = pt.off; d->off = pt.off; d->has_plus = pt.has_plus;
    if (pt.handle == 0) { d->dtype = -1; return; }
    p->s = rt_lookup_handle(st, pt.handle);
    if (!p->s || !p->s->is_cuda || !p->s->dev_ptr) { p->s = NULL; d->dtype = -2; return; }
    d->slot_id = (uint64_t)(uintptr_t)p->s; d->dev_ptr = (uint64_t)rt_vd_dev(p);
    d->numel = (uint64_t)p->s->numel; d->dtype = (int64_t)p->s->dtype;
}

static bool rt_vd_float(const char *s, double *out) {
    char *end = NULL; *out = strtod(s, &end);
    return end && end != s && *end == '\0' && isfinite(*out);
}

/* Unified wire-schema parse, handle resolution, float checks, and vd_as_plan validation for all VD_* verbs. */
static bool rt_vd_prep(RtState *st, int vi, const char *verb, char **a, RtVdPlanReq *req, RtVdPlanOut *out,
                       RtVdPtr ps[10], double flts[2], int32_t sch[40], char *errcode, char *errbuf, size_t errsz) {
    const char *vn = verb ? verb : "VD";
    memset(req, 0, sizeof(*req)); memset(out, 0, sizeof(*out));
    req->verb = vi;
    for (int i = 0; i < 10; ++i) req->p[i].dtype = -1;
    const uint8_t *ep = (vi == 1) ? (const uint8_t *)a[0] : NULL;
    if (vd_as_verb_schema(vi, ep, ep ? (int64_t)strlen(a[0]) : 0, (uint8_t *)sch, 160) != 0) {
        RT_VD_ERR("ERR_INVALID_ARG", "%s: schema failed", vn); return false;
    }
    if (vi == 1) req->d[0] = sch[3];
    for (int i = 0; i < sch[0]; ++i) rt_vd_resolve(st, a[sch[12 + i]], &ps[i], &req->p[i]);
    for (int i = 0; i < sch[2]; ++i)
        if (!rt_parse_i64(a[sch[21 + i]], &req->d[sch[30 + i]])) {
            RT_VD_ERR("ERR_INVALID_ARG", "%s: invalid integer args", vn); return false;
        }
    for (int k = 0; k < 2; ++k) {
        int ai = sch[4 + k * 3], di = sch[5 + k * 3], rule = sch[6 + k * 3];
        if (ai >= 0) {
            bool ok = rt_vd_float(a[ai], &flts[k]) && (rule == 0 || (rule == 1 ? flts[k] >= 0.0 : flts[k] > 0.0));
            req->d[di] = ok ? 1 : 0;
        }
    }
    if (sch[10] >= 0) req->d[sch[10]] = st->cu.is_capturing ? 1 : 0;
    if (sch[11] >= 0) req->d[sch[11]] = getenv("ALIEN_VD_CONV_NARROW") != NULL ? 1 : 0;
    if (vd_as_plan((const uint8_t *)req, (int64_t)sizeof(*req), (uint8_t *)out, (int64_t)sizeof(*out)) == 0) return true;
    RT_VD_ERR("ERR_INVALID_ARG", "%s: invalid args, bounds, alignment or alias", vn);
    return false;
}

static bool rt_vd_capture(RtState *st, const RtVdPtr *ps, int n, char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[16]; int c = 0;
    for (int i = 0; i < n && c < 16; ++i) if (ps[i].s) hs[c++] = ps[i].h;
    return rt_cuda_flash_capture_slots(st, hs, c, errcode, errbuf, errsz);
}

static bool rt_vd_lt_ready(const struct RtCublasLt *lt) {
    return lt && lt->handle && lt->op_create && lt->op_set && lt->op_destroy &&
           lt->layout_create && lt->layout_destroy && lt->heuristic && lt->matmul;
}

static void rt_vd_plan_free(struct RtCublasLt *lt, RtVdPlan *p) {
    if (lt) {
        if (p->lc && lt->layout_destroy) lt->layout_destroy(p->lc);
        if (p->lb && lt->layout_destroy) lt->layout_destroy(p->lb);
        if (p->la && lt->layout_destroy) lt->layout_destroy(p->la);
        if (p->op && lt->op_destroy) lt->op_destroy(p->op);
    }
    *p = (RtVdPlan){0};
}

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
static void rt_vd_teardown(void *vst) {
    RtState *st = (RtState *)vst; RtVdState *vd = (RtVdState *)st->cu.vdit;
    if (!vd) return;
    for (int i = 0; i < RT_VD_PLANS && st->cublaslt; ++i)
        if (vd->keys[i].used) rt_vd_plan_free(st->cublaslt, &vd->plans[i]);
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
    RT_VD_ERR("ERR_NO_CUDA", "Video DiT built without generated PTX overlay"); return false;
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
    static const int cfn[4] = {RT_VD_CONV, RT_VD_CONV_BLK, RT_VD_CONV_WIDE, RT_VD_CONV_WIDE_BLK};
    for (int i = 0; r == CUDA_SUCCESS && set_attr && i < 4; ++i)
        r = set_attr(vd->fn[cfn[i]], 8, i < 2 ? RT_VD_CONV_SMEM : RT_VD_CONVW_SMEM);
    if (r != CUDA_SUCCESS || !set_attr) {
        if (vd->mod) st->cu.cuModuleUnload(vd->mod);
        free(vd); RT_VD_ERR("ERR_CUDA", "loading the VD PTX module or conv shared memory opt-in failed: %d", r);
        return false;
    }
    for (int i = 0; i < 4; ++i) (void)set_attr(vd->fn[cfn[i]], 9, 100);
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

/* cuBLASLt GEMM driver (validation in vd_as_plan, cache lookup/eviction/dims in vd_as_lt_cache_plan). */
static cublasStatus_t rt_vd_matmul(RtState *st, RtLtStreamWs *sw, const RtVdPlan *p, const RtLtAlgo *algo, size_t ws,
                                   CUdeviceptr a, CUdeviceptr b, CUdeviceptr c) {
    const float alpha = 1.0f, beta = 0.0f;
    return st->cublaslt->matmul(st->cublaslt->handle, p->op, &alpha, (const void *)(uintptr_t)b, p->la,
                                (const void *)(uintptr_t)a, p->lb, &beta, (void *)(uintptr_t)c, p->lc,
                                (void *)(uintptr_t)c, p->lc, algo, (void *)(uintptr_t)sw->workspace, ws, st->cu.stream);
}

static float rt_vd_time_algo(RtState *st, RtLtStreamWs *sw, const RtVdPlan *p, const RtLtHeuristic *h,
                             CUdeviceptr a, CUdeviceptr b, CUdeviceptr c) {
    CudaApi *cu = &st->cu; float ms = INFINITY;
    if (rt_vd_matmul(st, sw, p, &h->algo, h->workspace_size, a, b, c) != CUBLAS_STATUS_SUCCESS ||
        cu->cuEventRecord(cu->ev_start, cu->stream) != CUDA_SUCCESS) return INFINITY;
    for (int i = 0; i < 3; ++i)
        if (rt_vd_matmul(st, sw, p, &h->algo, h->workspace_size, a, b, c) != CUBLAS_STATUS_SUCCESS) return INFINITY;
    return (cu->cuEventRecord(cu->ev_stop, cu->stream) == CUDA_SUCCESS &&
            cu->cuEventSynchronize(cu->ev_stop) == CUDA_SUCCESS &&
            cu->cuEventElapsedTime(&ms, cu->ev_start, cu->ev_stop) == CUDA_SUCCESS) ? ms : INFINITY;
}

static int rt_vd_gemm(RtState *st, const RtVdPlanReq *req, const RtVdPlanOut *out, const RtVdPtr ps[10],
                      char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!rt_vd_lt_ready(lt)) {
        RT_VD_ERR("ERR_UNSUPPORTED", "VD_GEMM: cuBLASLt unavailable");
        return -1;
    }
    RtVdPlanKey rkey = {0, req->d[4], req->d[5], req->d[6], req->d[0], req->d[7], out->aux1, out->aux0,
                        req->d[1], req->d[2], req->d[3]};
    CUdeviceptr pa = rt_vd_dev(&ps[0]), pb = rt_vd_dev(&ps[1]), pbias = rt_vd_dev(&ps[2]), pc = rt_vd_dev(&ps[3]);
    RtLtStreamWs *sw = rt_lt_stream_ws(st, errcode, errbuf, errsz);
    if (!sw) return -1;
    RtVdState *vd = (RtVdState *)st->cu.vdit;
    int64_t cd[13] = {0};
    int64_t hit = vd_as_lt_cache_plan((const uint8_t *)vd->keys, (int64_t)sizeof(vd->keys),
                                      (const uint8_t *)&rkey, (int64_t)sizeof(rkey), (uint8_t *)cd, 104);
    if (hit < 0) { RT_VD_ERR("ERR_INTERNAL", "VD_GEMM cache plan failed"); return -1; }
    int64_t slot = cd[0];
    if (!hit) {
        if (st->cu.is_capturing) {
            RT_VD_ERR("ERR_CAPTURE", "VD_GEMM shape %dx%dx%d is cold", (int)rkey.m, (int)rkey.n, (int)rkey.k);
            return -1;
        }
        RtVdPlan np = {0};
        int32_t ta = (int32_t)cd[2], tb = (int32_t)cd[3];
        uint32_t ep = (uint32_t)cd[4]; void *bp = (void *)(uintptr_t)pbias;
        RtLtLayout *lays[3] = {&np.la, &np.lb, &np.lc};
        cudaDataType_t ldt[3] = {(cudaDataType_t)cd[6], (cudaDataType_t)cd[6], (cudaDataType_t)cd[5]};
        int64_t lds[3] = {rkey.ldb, rkey.lda, rkey.ldc};
        cublasStatus_t s = lt->op_create(&np.op, CUBLAS_COMPUTE_32F, CUDA_R_32F);
        if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(np.op, RT_LT_DESC_TRANSA, &ta, sizeof(ta));
        if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(np.op, RT_LT_DESC_TRANSB, &tb, sizeof(tb));
        if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(np.op, RT_LT_DESC_EPILOGUE, &ep, sizeof(ep));
        if (s == CUBLAS_STATUS_SUCCESS && pbias) s = lt->op_set(np.op, RT_LT_DESC_BIAS_POINTER, &bp, sizeof(bp));
        for (int i = 0; s == CUBLAS_STATUS_SUCCESS && i < 3; ++i)
            s = lt->layout_create(lays[i], ldt[i], (uint64_t)cd[7 + i * 2], (uint64_t)cd[8 + i * 2], lds[i]);
        RtLtHeuristic cand[24]; int count = 0, best = -1; float best_ms = INFINITY;
        if (s == CUBLAS_STATUS_SUCCESS)
            s = lt->heuristic(lt->handle, np.op, np.la, np.lb, np.lc, np.lc, lt->pref, 24, cand, &count);
        bool tune = st->cu.has_batch_events && (double)rkey.m * rkey.n * rkey.k >= 1.0e8;
        for (int i = 0; s == CUBLAS_STATUS_SUCCESS && i < count; ++i) {
            if (cand[i].state != CUBLAS_STATUS_SUCCESS || cand[i].workspace_size > RT_LT_WORKSPACE_BYTES) continue;
            if (!tune) { best = i; break; }
            float ms = rt_vd_time_algo(st, sw, &np, &cand[i], pa, pb, pc);
            if (best < 0 || ms < best_ms) { best = i; best_ms = ms; }
        }
        if (best < 0) {
            rt_vd_plan_free(lt, &np);
            RT_VD_ERR("ERR_UNSUPPORTED", "no cuBLASLt plan for VD_GEMM (status %d)", s);
            return -1;
        }
        np.algo = cand[best].algo; np.ws = cand[best].workspace_size;
        if (vd->keys[slot].used) rt_vd_plan_free(lt, &vd->plans[slot]);
        vd->keys[slot] = rkey; vd->plans[slot] = np;
    }
    vd->keys[slot].used = (int64_t)(++vd->clock);
    if (!rt_vd_capture(st, ps, 4, errcode, errbuf, errsz)) return -1;
    void *bp = (void *)(uintptr_t)pbias;
    cublasStatus_t s = pbias ? lt->op_set(vd->plans[slot].op, RT_LT_DESC_BIAS_POINTER, &bp, sizeof(bp))
                             : CUBLAS_STATUS_SUCCESS;
    if (s == CUBLAS_STATUS_SUCCESS)
        s = rt_vd_matmul(st, sw, &vd->plans[slot], &vd->plans[slot].algo, vd->plans[slot].ws, pa, pb, pc);
    if (s != CUBLAS_STATUS_SUCCESS) { RT_VD_ERR("ERR_CUDA", "VD_GEMM cublasLtMatmul failed: %d", s); return -1; }
    st->cublas_calls++;
    return 1;
}

/* Flow-matching schedule & UniPC coefficients (libm f32/f64 transcendentals; step order in vd_as_unipc_order). */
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
    volatile float hh = -h, hp1 = expm1f(hh), bh = expm1f(hh), hpk = hp1 / hh - 1.0f, b1 = hpk * 1.0f / bh;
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
    *u = (RtVdUni){.sig = s->sig[k], .g = (float)g, .cfg = nb == 2 ? 1u : 0u};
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

/* Unified launcher for all 17 CUDA kernel verbs (vi in 2..17, 25) via vd_as_pack_kargs. */
static int rt_vd_launch_verb(RtState *st, int vi, const char *verb, const RtVdPlanReq *req, RtVdPlanOut *out,
                             const RtVdPtr ps[10], const double flts[2], const int32_t sch[40],
                             char *errcode, char *errbuf, size_t errsz) {
    RtVdUni uni = {0};
    if (sch[39] & 4) {
        RtVdSched s; rt_vd_sched((int)req->d[7], flts[1], &s);
        rt_vd_unipc_params(&s, (int)req->d[8], flts[0], (int)req->d[5], &uni);
    }
    float fv = (sch[39] & 2) ? (float)sqrt((double)req->d[3]) : (float)flts[0];
    uint32_t fb = 0; memcpy(&fb, &fv, 4);
    uint64_t kb[18] = {0};
    int64_t pk = vd_as_pack_kargs(vi, (const uint8_t *)req, (int64_t)sizeof(*req), (const uint8_t *)out,
                                  (int64_t)sizeof(*out), (int64_t)fb, (uint8_t *)kb, (int64_t)sizeof(kb));
    int64_t np = pk & 255, ss = (pk >> 8) & 255, sk = (pk >> 16) & 255;
    if (pk < 0 || np < 1 || np > 16) {
        RT_VD_ERR("ERR_INTERNAL", "%s: kargs pack failed", verb ? verb : "VD");
        return -1;
    }
    void *params[16];
    for (int64_t i = 0; i < np; ++i) params[i] = &kb[i];
    if (sk == 1) params[ss] = &out->conv; else if (sk == 2) params[ss] = &uni;
    if (sch[1] > 0 && !rt_vd_capture(st, ps, sch[1], errcode, errbuf, errsz)) return -1;
    return rt_vd_launch(st, (int)out->fn, (unsigned)out->gx, (unsigned)out->gy, (unsigned)out->bx,
                        (unsigned)out->smem, params, errcode, errbuf, errsz);
}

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
    uint64_t gp[7] = {0};
    if (!rgb || !len || vd_as_gif_plan((int64_t)F, (int64_t)H, (int64_t)W, (uint8_t *)gp, 56) != 0) return NULL;
    size_t fpx = (size_t)gp[0], trgb = (size_t)gp[2], ws_sz = (size_t)gp[3], fb_sz = (size_t)gp[4];
    size_t step = (size_t)gp[5], ns = (size_t)gp[6], scr_sz = 6144u + ns * 4u, out_n = 0;
    size_t cap = ((size_t)1u << 20) < 801u + fb_sz ? 801u + fb_sz : ((size_t)1u << 20);
    uint8_t *smp = (uint8_t *)malloc(ns * 4u), *scr = (uint8_t *)malloc(scr_sz);
    uint8_t *ws = (uint8_t *)malloc(ws_sz), *fbuf = (uint8_t *)malloc(fb_sz), *out = (uint8_t *)malloc(cap), pal[768];
    int64_t wh = ((int64_t)W << 32) | (int64_t)H;
    int64_t wh_d = ((int64_t)W << 32) | ((int64_t)H << 16) | (int64_t)(delay & 0xffffu);
    bool ok = smp && scr && ws && fbuf && out &&
              vd_as_gif_sample(rgb, (int64_t)trgb, smp, (int64_t)(ns * 4u), (int64_t)step, (int64_t)ns) == 0 &&
              vd_as_gif_median_cut(smp, (int64_t)(ns * 4u), pal, 768, scr, (int64_t)scr_sz) > 0 &&
              vd_as_gif_lut(pal, 768, ws, (int64_t)ws_sz) == 0 &&
              vd_as_gif_header(pal, 768, out, (int64_t)cap, wh) == 800;
    if (ok) out_n = 800u;
    for (uint32_t f = 0; ok && f < F; ++f) {
        int64_t fn = 0; size_t need = 0;
        ok = vd_as_gif_dither(rgb + (size_t)f * fpx * 3u, (int64_t)(fpx * 3u), ws, (int64_t)ws_sz, wh) == 0 &&
             (fn = vd_as_gif_lzw_frame(ws, (int64_t)ws_sz, fbuf, (int64_t)fb_sz, wh_d)) > 0 &&
             !__builtin_add_overflow(out_n, (size_t)fn + 1u, &need);
        if (ok && need > cap) {
            size_t nc = cap; while (nc < need) nc = (nc > SIZE_MAX / 2u) ? need : nc * 2u;
            uint8_t *np = (uint8_t *)realloc(out, nc); if (!np) ok = false; else { out = np; cap = nc; }
        }
        if (ok) { memcpy(out + out_n, fbuf, (size_t)fn); out_n += (size_t)fn; }
    }
    if (ok) out[out_n++] = 0x3Bu;
    free(smp); free(scr); free(ws); free(fbuf);
    if (!ok) { free(out); return NULL; }
    *len = out_n; return out;
}

static size_t rt_vd_fmt_advance(size_t o, size_t psz, int r) {
    return (r <= 0 || o >= psz) ? o : ((size_t)r < psz - o ? o + (size_t)r : psz);
}

static int rt_vd_sched_verb(char **a, char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    int64_t n = 0; double shift = 0.0;
    if (!rt_parse_i64(a[0], &n) || n < 1 || n > 200 || !rt_vd_float(a[1], &shift) || shift <= 0.0) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_SCHED expects steps(1..200) shift(>0)"); return -1;
    }
    RtVdSched s; rt_vd_sched((int)n, shift, &s);
    size_t o = psz ? rt_vd_fmt_advance(0, psz, snprintf(payload, psz, "steps=%d t=", (int)n)) : 0;
    for (int i = 0; i < (int)n && o < psz; ++i)
        o = rt_vd_fmt_advance(o, psz, snprintf(payload + o, psz - o, i ? ",%lld" : "%lld", (long long)s.ts[i]));
    if (o < psz) o = rt_vd_fmt_advance(o, psz, snprintf(payload + o, psz - o, " sigma="));
    for (int i = 0; i <= (int)n && o < psz; ++i)
        o = rt_vd_fmt_advance(o, psz, snprintf(payload + o, psz - o, i ? ",%.8f" : "%.8f", s.sig[i]));
    return 1;
}

/* Synchronous verbs: 18=COMPARE, 19=TPROJ, 21=ROPE_TABLE, 22=SAVE_PNG, 23=SAVE_GIF, 24=FILMSTRIP. */
static int rt_vd_run_sync(RtState *st, int vi, const char *verb, char **a, const RtVdPlanReq *req,
                          const RtVdPlanOut *out, const RtVdPtr ps[10], const double flts[2], char *payload,
                          size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (vi == 18) {
        const uint32_t nb = 512;
        if (!rt_vd_scratch(st, nb * 6 * sizeof(double), errcode, errbuf, errsz)) return -1;
        CUdeviceptr pa = rt_vd_dev(&ps[0]), pb = rt_vd_dev(&ps[1]), part = ((RtVdState *)st->cu.vdit)->scratch;
        uint32_t da = (uint32_t)out->aux0, db = (uint32_t)out->aux1; uint64_t un = (uint64_t)req->d[0];
        void *pr[] = {&pa, &da, &pb, &db, &un, &part};
        if (rt_vd_launch(st, RT_VD_COMPARE, nb, 1u, 256u, 0u, pr, errcode, errbuf, errsz) < 0) return -1;
        double host[512 * 6], acc[6] = {0};
        if (st->cu.cuMemcpyDtoHAsync_v2(host, part, sizeof(host), st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuStreamSynchronize(st->cu.stream) != CUDA_SUCCESS) {
            RT_VD_ERR("ERR_CUDA", "VD_COMPARE readback failed"); return -1;
        }
        for (uint32_t b = 0; b < nb; ++b)
            for (int k = 0; k < 6; ++k) acc[k] = k == 2 ? fmax(acc[k], host[b * 6 + k]) : acc[k] + host[b * 6 + k];
        double rel = acc[5] > 0.0 ? sqrt(acc[0] / acc[5]) : sqrt(acc[0]);
        double cosv = acc[4] > 0.0 && acc[5] > 0.0 ? acc[3] / sqrt(acc[4] * acc[5]) : (acc[0] == 0.0 ? 1.0 : 0.0);
        double mse = acc[0] / (double)req->d[0], mad = acc[1] / (double)req->d[0];
        double psnr = mse > 0.0 ? 10.0 * log10(255.0 * 255.0 / mse) : 999.0;
        snprintf(payload, psz,
                 "n=%" PRId64 " rel_l2=%.6e cos=%.9f mean_abs=%.6e max_abs=%.6e psnr255=%.3f "
                 "rel_l2_e9=%.0f cos_e9=%.0f mean_abs_e9=%.0f max_abs_e9=%.0f psnr255_e6=%.0f",
                 req->d[0], rel, cosv, mad, acc[2], psnr,
                 rel * 1e9, cosv * 1e9, mad * 1e9, acc[2] * 1e9, psnr * 1e6);
        return 1;
    }
    if (vi == 19) {
        RtVdSched s; rt_vd_sched((int)req->d[0], flts[0], &s);
        float t = (float)s.ts[req->d[2]], buf[256];
        for (int i = 0; i < 128; ++i) {
            volatile float ex = (float)(-9.210340371976184) * (float)i, ex2 = ex / 128.0f;
            volatile float arg = t * (float)exp((double)ex2);
            buf[i] = (float)cos((double)arg); buf[128 + i] = (float)sin((double)arg);
        }
        if (!rt_vd_upload_sync(st, rt_vd_dev(&ps[0]), buf, sizeof(buf))) {
            RT_VD_ERR("ERR_CUDA", "VD_TPROJ upload failed"); return -1;
        }
        return 1;
    }
    if (vi == 21) {
        uint64_t n = (uint64_t)out->aux0;
        float *hc = (float *)malloc(n * 128 * sizeof(float)), *hs = (float *)malloc(n * 128 * sizeof(float));
        static const int axes[3] = {44, 42, 42};
        for (uint64_t p = 0; hc && hs && p < n; ++p) {
            double pos[3] = {(double)(p / (uint64_t)(req->d[1] * req->d[2])),
                             (double)((p / (uint64_t)req->d[2]) % (uint64_t)req->d[1]),
                             (double)(p % (uint64_t)req->d[2])};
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
    size_t len = 0, n = (size_t)req->d[0] * (size_t)req->d[1] * (vi == 22 ? 3u : (size_t)req->d[2] * 3u);
    uint8_t *ha = rt_vd_download(st, &ps[0], n), *enc = NULL;
    uint8_t *hb = (vi == 24 && ps[1].s) ? rt_vd_download(st, &ps[1], n) : NULL;
    const char *path = a[vi == 22 ? 3 : (vi == 23 ? 5 : 7)];
    const char *code = (vi == 22) ? "ERR_CUDA" : "ERR_OOM";
    const char *msg = (vi == 23) ? "readback or GIF encode failed" : "readback or encode failed";
    if (vi == 22 && ha) enc = rt_vd_png_encode(ha, (uint32_t)req->d[1], (uint32_t)req->d[0], &len);
    else if (vi == 23 && ha)
        enc = rt_vd_gif_encode(ha, (uint32_t)req->d[0], (uint32_t)req->d[1], (uint32_t)req->d[2],
                               (uint32_t)out->aux0, &len);
    else if (vi == 24 && ha && (hb || !ps[1].s)) {
        uint32_t sw = (uint32_t)out->aux0, sh = (uint32_t)out->aux1; size_t ssz = (size_t)sw * sh * 3u;
        uint8_t *strip = (uint8_t *)malloc(ssz);
        int64_t fcfg[9] = {req->d[0], req->d[1], req->d[2], req->d[3], req->d[4],
                           sw, out->aux2, out->aux3, ps[1].s ? 1 : 0};
        RtVdBlitCfg blits[32];
        int64_t nb = vd_as_filmstrip_plan((const uint8_t *)fcfg, 72, (uint8_t *)blits, (int64_t)sizeof(blits));
        bool bok = strip && nb > 0;
        if (bok) memset(strip, 255, ssz);
        for (int64_t i = 0; bok && i < nb; ++i)
            bok = vd_as_filmstrip_blit(strip, (int64_t)ssz, (hb && (i & 1)) ? hb : ha,
                                       (int64_t)n, (const uint8_t *)&blits[i], 56) == 0;
        if (bok) enc = rt_vd_png_encode(strip, sw, sh, &len);
        free(strip);
    }
    free(ha); free(hb);
    bool ok = enc && rt_vd_write_file(st, path, enc, len, &code, &msg);
    free(enc);
    if (!ok) {
        RT_VD_ERR(code ? code : "ERR_IO", "%s: %s", verb ? verb : "VD", msg ? msg : "failed");
        return -1;
    }
    return 1;
}

static int rt_vd_run_verb(RtState *st, int vi, const char *verb, char **a, char *payload, size_t psz,
                          char *errcode, char *errbuf, size_t errsz) {
    if (vi == 0) return 1;
    RtVdPlanReq req; RtVdPlanOut out; RtVdPtr ps[10]; double flts[2] = {0.0, 0.0}; int32_t sch[40];
    if (!rt_vd_prep(st, vi, verb, a, &req, &out, ps, flts, sch, errcode, errbuf, errsz)) return -1;
    if (vi == 1) return rt_vd_gemm(st, &req, &out, ps, errcode, errbuf, errsz);
    if (sch[39] & 1) return rt_vd_launch_verb(st, vi, verb, &req, &out, ps, flts, sch, errcode, errbuf, errsz);
    return rt_vd_run_sync(st, vi, verb, a, &req, &out, ps, flts, payload, psz, errcode, errbuf, errsz);
}

static int rt_cuda_video_dit_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                          size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (!verb || strncmp(verb, "VD_", 3) != 0) return 0; /* never scan unrelated verbs */
    int64_t vid = vd_as_classify_verb((const uint8_t *)verb, (int64_t)strlen(verb), ntoks);
    if (vid == 0) return 0;
    payload[0] = '\0';
    if (vid == -1) { RT_VD_ERR("ERR_PARSE", "unknown VD verb"); return -1; }
    if (vid <= -100) { RT_VD_ERR("ERR_PARSE", "%s expects %d arguments", verb, (int)(-vid - 100)); return -1; }
    int vi = (int)(vid - 1); char **a = toks + 3;
    if (vi == 20) return rt_vd_sched_verb(a, payload, psz, errcode, errbuf, errsz);
    if (!rt_vd_ensure(st, errcode, errbuf, errsz)) return -1;
#ifdef ALIEN_ML_RT_CUDA_PROFILE_H
    RtProfSample *sample = NULL;
    if (st->prof_enabled && !st->cu.is_capturing && vi != 0 && vi < 18) {
        char name[RT_PROF_NAME_BYTES];
        if (vi == 12 || vi == 11)
            snprintf(name, sizeof(name), "%s %s %sx%sx%s %s>%s", verb, a[vi == 12 ? 5 : 7], a[vi == 12 ? 6 : 3],
                     a[vi == 12 ? 7 : 4], a[vi == 12 ? 8 : 5], a[vi == 12 ? 9 : 6], a[vi == 12 ? 10 : 8]);
        else snprintf(name, sizeof(name), "%s", verb);
        sample = rt_prof_begin(st, st->cu.stream, name, RT_PROF_UNKNOWN, RT_PROF_UNKNOWN, 1, false);
    }
    int r = rt_vd_run_verb(st, vi, verb, a, payload, psz, errcode, errbuf, errsz);
    if (sample) rt_prof_end(st, sample, r > 0);
    return r;
#else
    return rt_vd_run_verb(st, vi, verb, a, payload, psz, errcode, errbuf, errsz);
#endif
}

#endif /* ALIEN_ML_RT_CUDA_VIDEO_DIT_H */
