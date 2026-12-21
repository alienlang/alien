#ifndef ALIEN_ML_RT_CUDA_VIDEO_DIT_H
#define ALIEN_ML_RT_CUDA_VIDEO_DIT_H

/* -------------------------------------------------------------------------
 * Wan2.2-TI2V-5B text-to-video kernels: 3D-DiT denoiser + causal 3D video VAE decoder (Wave 5)
 *
 *   DiT: fused residual (gated or plain) + f32 LayerNorm + AdaLN modulation / FP32 affine norm, QK RMSNorm across
 *   all heads + interleaved-pair 3-axis (t, h, w) RoPE scattered straight into FlashAttention-2's BHSD layout
 *   (batched classifier-free guidance is a batch row offset), BHSD -> token rows, patchify of the f32 latents,
 *   strided cuBLASLt GEMMs (bf16 with bias / GELU-tanh epilogues, or full-precision f32 for the time embedder) with
 *   per-shape timed plans, and the unpatchify + CFG + UniPC (bh2, flow prediction) latent update in one kernel.
 *   VAE decoder: latent denormalization, causal-video RMS norm (+ SiLU) into zero-bordered padded layouts,
 *   implicit-GEMM convolution covering causal 3x3x3, per-frame 3x3, causal temporal (3,1,1) and pointwise kernels
 *   (bf16 mma.sync, 4-stage cp.async, no im2col: every tap is a constant row offset and rows outside the valid
 *   window read as zero, which yields the causal time padding), nearest 2x spatial upsample fused with the causal
 *   2x temporal interleave, DupUp3D residual shortcuts, mid-block attention softmax and the 2x2 output
 *   unpatchify fused with the RGB8 postprocess. Every eager bf16 rounding of the reference pipeline is reproduced.
 *
 * RPC verbs (rt_cuda_video_dit_try_dispatch). Pointer tokens are "<handle>" or "<handle>+<element offset>", "0" =
 * absent; every access is bounds-checked against its slot, element counts are overflow-checked, written ranges may
 * not alias their inputs, and 16-byte alignment is enforced where kernels use vector accesses.
 *   VD_PREPARE                                             load the module (before CUDA Graph capture)
 *   VD_GEMM ep A lda B ldb bias C ldc M N K wt             C = A x (wt ? B^T : B) (+bias, gelu-tanh); ep none|bias|gelu_bias
 *   VD_LN_MOD x ldx y ldy res ga gb norm sha shb sca scb out ldo T D eps
 *   VD_QKNORM_ROPE src ld qoff koff voff qw kw cos sin Q K V R S H eps
 *   VD_BHSD_TO_TOK O out ldo H S B | VD_EW op a b y n bcast | VD_EW32 op a yf yb n
 *   VD_PATCHIFY lat out C T Hl Wl nb
 *   VD_UNIPC P ldp lat last mprev mprev2 mcur vel C T Hl Wl nb g steps k shift
 *   VD_VAE_PREP lat mean std out C P | VD_TO_PADDED in bias out T H W Cin Cp | VD_RMSN x gamma out T H W C pad silu
 *   VD_CONV in wt bias res out mode T H W Cin Cout cb rft rcin
 *                                                          mode 0 causal 3x3x3, 1 per-frame 3x3, 2 causal (3,1,1), 3 1x1x1,
 *                                                          4..7 sub-pixel phase of a nearest-2x-upsampled 3x3 conv;
 *                                                          cb = K channel block; rft = fused DupUp3D residual factor
 *   VD_UPSAMPLE cur tc out Tin H W C temporal sp | VD_DUPUP in out Tin H W Cin Cout ft | VD_SOFTMAX s p rows cols scale
 *   VD_UNPATCH_RGB in rgb img F H W Cp | VD_WREORDER src dst Cout Cin taps Cpad cb | VD_WPHASE src dst Cout Cin Cpad
 *   VD_COMPARE a b n                                       -> "n= rel_l2= cos= mean_abs= max_abs= psnr255= *_eN=" (sync)
 *   VD_TPROJ out steps k shift | VD_SCHED steps shift | VD_ROPE_TABLE cos sin f h w            (synchronous)
 *   VD_SAVE_PNG rgb H W path | VD_SAVE_GIF rgb F H W fps path | VD_FILMSTRIP a b F H W n scale path   (synchronous)
 * Launch verbs are stream-ordered and CUDA-Graph capturable once their module, scratch and GEMM plans are warm (run
 * the pipeline once eagerly before CGRAPH_BEGIN). File paths are confined by rt_path_guard.h.
 *
 * Pure-Alien PTX overlay (rt_cuda_video_dit_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_video_dit*.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_90a/sm_100a/sm_103a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_video_dit_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_video_dit*.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_video_dit_ptx.h"
#endif

#define RT_VD_ERR(code, ...) do { snprintf(errcode, 64, "%s", (code)); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)

enum {
    RT_VD_LN_MOD, RT_VD_QKNORM_ROPE, RT_VD_BHSD_TO_TOK, RT_VD_EW, RT_VD_EW32, RT_VD_PATCHIFY, RT_VD_UNIPC,
    RT_VD_VAE_PREP, RT_VD_TO_PADDED, RT_VD_RMSN, RT_VD_CONV, RT_VD_UPSAMPLE, RT_VD_DUPUP, RT_VD_SOFTMAX,
    RT_VD_UNPATCH_RGB, RT_VD_WREORDER, RT_VD_COMPARE, RT_VD_CONV_BLK, RT_VD_CONV_WIDE, RT_VD_CONV_WIDE_BLK, RT_VD_CONV_SMALL, RT_VD_WPHASE, RT_VD_NFN
};

#define RT_VD_PLANS 96
#define RT_VD_CONV_SMEM (4 * 16384)
#define RT_VD_CONVW_SMEM (3 * 49152)
#define RT_VD_CONVS_SMEM (4 * 10240)
#define RT_VD_MAX_STEPS 1000
#define RT_VD_ABSENT 0xffffffffu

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
    CUdeviceptr scratch; /* parity partials */
    size_t scratch_bytes;
} RtVdState;

/* Kernel parameter blocks (layouts match the device structs). */
typedef struct {
    float sig, g, cA, cB, cC, rc0, rc1, rkc, pA, pB, pC, rkp;
    uint32_t cfg, corr, ocorr, opred;
} RtVdUni;

typedef struct {
    uint32_t Mv, pitch, fp, W, H, Cin, Cout, kt, kh, kw, lo, hi, cb, rft, rcin, osh, opy, opx;
    int32_t ob;
} RtVdConv;

/* A device pointer token: "<handle>" or "<handle>+<element offset>"; "0" = absent. */
typedef struct {
    RtSlot *s;
    uint64_t h, off;
} RtVdPtr;

static CUdeviceptr rt_vd_dev(const RtVdPtr *p) {
    return p->s ? p->s->dev_ptr + (CUdeviceptr)(p->off * rt_dtype_size(p->s->dtype)) : 0;
}

/* Resolves a pointer token, checking the dtype (dt < 0: f32/bf16/u8) and that `need` elements fit after the offset. */
static bool rt_vd_ptr(RtState *st, const char *tok, bool optional, int dt, uint64_t need, RtVdPtr *p) {
    char buf[64];
    const char *plus = strchr(tok, '+');
    memset(p, 0, sizeof(*p));
    if (strlen(tok) >= sizeof(buf)) return false;
    if (plus) {
        memcpy(buf, tok, (size_t)(plus - tok));
        buf[plus - tok] = '\0';
        if (!rt_parse_u64(buf, &p->h) || !rt_parse_u64(plus + 1, &p->off)) return false;
    } else if (!rt_parse_u64(tok, &p->h)) {
        return false;
    }
    if (p->h == 0) return optional && !plus;
    p->s = rt_lookup_handle(st, p->h);
    if (!p->s || !p->s->is_cuda || !p->s->dev_ptr) return false;
    if (dt >= 0 && (int)p->s->dtype != dt) return false;
    if (dt < 0 && p->s->dtype != DT_F32 && p->s->dtype != DT_BF16 && p->s->dtype != DT_U8) return false;
    return p->off <= (uint64_t)p->s->numel && need <= (uint64_t)p->s->numel - p->off;
}

/* Two pointers alias when they share a slot (any overlap of a written range is refused). */
static bool rt_vd_same(const RtVdPtr *a, const RtVdPtr *b) { return a->s && a->s == b->s; }

static bool rt_vd_dims(char **a, int n, int64_t *out, int64_t lo, int64_t hi) {
    for (int i = 0; i < n; ++i) {
        int64_t v = 0;
        if (!rt_parse_i64(a[i], &v) || v < lo || v > hi) return false;
        out[i] = v;
    }
    return true;
}

static bool rt_vd_float(const char *s, double *out) {
    char *end = NULL;
    *out = strtod(s, &end);
    return end && end != s && *end == '\0' && isfinite(*out);
}

/* Overflow-checked product of n factors (false on overflow). */
static bool rt_vd_mul(uint64_t *out, int n, const uint64_t *f) {
    uint64_t acc = 1;
    for (int i = 0; i < n; ++i)
        if (__builtin_mul_overflow(acc, f[i], &acc)) return false;
    *out = acc;
    return true;
}

static bool rt_vd_aligned(const RtVdPtr *ps, int n) {
    for (int i = 0; i < n; ++i)
        if (rt_vd_dev(&ps[i]) & 15u) return false;
    return true;
}

/* Records the slots a captured launch uses so CGRAPH_RUN can refuse replays over freed handles. */
static bool rt_vd_capture(RtState *st, const RtVdPtr *ps, int n, char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[16];
    int c = 0;
    for (int i = 0; i < n && c < 16; ++i)
        if (ps[i].s) hs[c++] = ps[i].h;
    return rt_cuda_flash_capture_slots(st, hs, c, errcode, errbuf, errsz);
}

static void rt_vd_plan_free(struct RtCublasLt *lt, RtVdPlan *p) {
    if (p->lc) lt->layout_destroy(p->lc);
    if (p->lb) lt->layout_destroy(p->lb);
    if (p->la) lt->layout_destroy(p->la);
    if (p->op) lt->op_destroy(p->op);
    p->lc = p->lb = p->la = NULL;
    p->op = NULL;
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
    free(vd);
    st->cu.vdit = NULL;
    st->cu.vdit_teardown = NULL;
}

#endif

static bool rt_vd_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.vdit && ((RtVdState *)st->cu.vdit)->mod) return true;
    if (!rt_l3_supported(st)) {
        RT_VD_ERR("ERR_UNSUPPORTED", "VD kernels require an sm_80+ NVIDIA CUDA device");
        return false;
    }
    if (st->cu.is_capturing) {
        RT_VD_ERR("ERR_CAPTURE", "run VD_PREPARE before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_VD_ERR("ERR_NO_CUDA", "Video DiT built without generated PTX overlay");
    return false;
#else
    static const char *const names[RT_VD_NFN] = {
        "vd_ln_mod", "vd_qknorm_rope", "vd_bhsd_to_tok", "vd_ew", "vd_ew32", "vd_patchify", "vd_unipc", "vd_vae_prep",
        "vd_to_padded", "vd_rmsn", "vd_conv_igemm", "vd_upsample", "vd_dupup", "vd_softmax_rows", "vd_unpatch_rgb",
        "vd_wreorder", "vd_compare", "vd_conv_igemm_blk", "vd_conv_igemm_wide", "vd_conv_igemm_wide_blk", "vd_conv_igemm_small", "vd_wphase"};
    RtVdState *vd = (RtVdState *)calloc(1, sizeof(*vd));
    if (!vd) {
        RT_VD_ERR("ERR_OOM", "could not allocate VD state");
        return false;
    }
    CUresult r = st->cu.cuModuleLoadDataEx(&vd->mod, RT_VDIT_PTX, 0, NULL, NULL);
    for (int i = 0; r == CUDA_SUCCESS && i < RT_VD_NFN; ++i) r = st->cu.cuModuleGetFunction(&vd->fn[i], vd->mod, names[i]);
    typedef CUresult (*RtVdSetAttr)(CUfunction, int, int);
    RtVdSetAttr set_attr = NULL;
    if (r == CUDA_SUCCESS && st->cu.dl_handle) {
        void *sym = dlsym(st->cu.dl_handle, "cuFuncSetAttribute");
        memcpy(&set_attr, &sym, sizeof(set_attr));
    }
    /* 8 = MAX_DYNAMIC_SHARED_SIZE_BYTES (4-stage 64 KiB conv pipeline), 9 = PREFERRED_SHARED_MEMORY_CARVEOUT. */
    if (r != CUDA_SUCCESS || !set_attr || set_attr(vd->fn[RT_VD_CONV], 8, RT_VD_CONV_SMEM) != CUDA_SUCCESS ||
        set_attr(vd->fn[RT_VD_CONV_BLK], 8, RT_VD_CONV_SMEM) != CUDA_SUCCESS ||
        set_attr(vd->fn[RT_VD_CONV_WIDE], 8, RT_VD_CONVW_SMEM) != CUDA_SUCCESS ||
        set_attr(vd->fn[RT_VD_CONV_WIDE_BLK], 8, RT_VD_CONVW_SMEM) != CUDA_SUCCESS) {
        if (vd->mod) st->cu.cuModuleUnload(vd->mod);
        free(vd);
        RT_VD_ERR("ERR_CUDA", "loading the VD PTX module or the 64 KiB conv shared memory opt-in failed: %d", r);
        return false;
    }
    (void)set_attr(vd->fn[RT_VD_CONV], 9, 100);
    (void)set_attr(vd->fn[RT_VD_CONV_BLK], 9, 100);
    (void)set_attr(vd->fn[RT_VD_CONV_WIDE], 9, 100);
    (void)set_attr(vd->fn[RT_VD_CONV_WIDE_BLK], 9, 100);
    if (!st->cublaslt && !rt_cublaslt_init(st, errbuf, errsz)) {
        if (vd->mod) st->cu.cuModuleUnload(vd->mod);
        free(vd);
        strcpy(errcode, "ERR_CUDA");
        return false;
    }
    st->cu.vdit = vd;
    st->cu.vdit_teardown = rt_vd_teardown;
    return true;
#endif
}

static int rt_vd_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, unsigned smem, void **params,
                        char *errcode, char *errbuf, size_t errsz) {
    RtVdState *vd = (RtVdState *)st->cu.vdit;
    if (gx == 0u || gy == 0u || gy > 65535u) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD kernel %d grid overflow or empty launch", fn);
        return -1;
    }
    CUresult r = st->cu.cuLaunchKernel(vd->fn[fn], gx, gy, 1u, bx, 1u, 1u, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_VD_ERR("ERR_CUDA", "VD kernel %d launch failed: %d", fn, r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* Grid size for `threads` work items at `per` per CTA, or 0 when it exceeds the 2^31-1 grid limit. */
static unsigned rt_vd_blocks(uint64_t threads, unsigned per) {
    uint64_t b = (threads + per - 1u) / per;
    return b > 0x7fffffffULL ? 0u : (unsigned)b;
}

/* Grows the shared scratch (outside capture only). */
static bool rt_vd_scratch(RtState *st, size_t bytes, char *errcode, char *errbuf, size_t errsz) {
    RtVdState *vd = (RtVdState *)st->cu.vdit;
    if (vd->scratch_bytes >= bytes) return true;
    if (st->cu.is_capturing) {
        RT_VD_ERR("ERR_CAPTURE", "VD scratch is cold (%zu bytes); run the shape once before CUDA Graph capture", bytes);
        return false;
    }
    size_t cap = bytes < ((size_t)1 << 20) ? ((size_t)1 << 20) : bytes;
    CUdeviceptr p = 0;
    if (st->cu.cuMemAlloc_v2(&p, cap) != CUDA_SUCCESS) {
        RT_VD_ERR("ERR_OOM", "VD scratch allocation of %zu bytes failed", cap);
        return false;
    }
    if (vd->scratch) {
        (void)rt_cuda_sync(st);
        st->cu.cuMemFree_v2(vd->scratch);
    }
    vd->scratch = p;
    vd->scratch_bytes = cap;
    st->cuda_allocs++;
    return true;
}

/* ---------------------------------------------------------------------------------------------------------------
 * VD_GEMM ep A lda B ldb bias C ldc M N K wt
 *   C[M,N] (ldc) = A[M,K] (lda) x op(B) (+ bias[N], gelu-tanh); wt=1: B is a [N,K] weight (ldb), wt=0: B is [K,N].
 *   bf16 A/B -> bf16 C (any ep) or f32 C (ep none); f32 A/B -> f32 C (ep none | bias, f32 bias), full-precision f32
 *   compute (never TF32). f32 accumulation everywhere. ep: none | bias | gelu_bias.
 * ------------------------------------------------------------------------------------------------------------- */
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

/* Times one candidate (3 back-to-back runs after a warm run); INFINITY on any failure. */
static float rt_vd_time_algo(RtState *st, RtLtStreamWs *sw, const RtVdPlan *p, const RtLtHeuristic *h,
                             CUdeviceptr a, CUdeviceptr b, CUdeviceptr c) {
    CudaApi *cu = &st->cu;
    float ms = INFINITY;
    if (rt_vd_matmul(st, sw, p, &h->algo, h->workspace_size, a, b, c) != CUBLAS_STATUS_SUCCESS ||
        cu->cuEventRecord(cu->ev_start, cu->stream) != CUDA_SUCCESS) return INFINITY;
    for (int i = 0; i < 3; ++i)
        if (rt_vd_matmul(st, sw, p, &h->algo, h->workspace_size, a, b, c) != CUBLAS_STATUS_SUCCESS) return INFINITY;
    if (cu->cuEventRecord(cu->ev_stop, cu->stream) != CUDA_SUCCESS || cu->cuEventSynchronize(cu->ev_stop) != CUDA_SUCCESS ||
        cu->cuEventElapsedTime(&ms, cu->ev_start, cu->ev_stop) != CUDA_SUCCESS) return INFINITY;
    return ms;
}

static cublasStatus_t rt_vd_plan_describe(struct RtCublasLt *lt, RtVdPlan *key, CUdeviceptr bias) {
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
    if (s == CUBLAS_STATUS_SUCCESS)
        s = lt->layout_create(&key->la, adt, key->wt ? (uint64_t)key->k : (uint64_t)key->n,
                              key->wt ? (uint64_t)key->n : (uint64_t)key->k, key->ldb);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->layout_create(&key->lb, adt, (uint64_t)key->k, (uint64_t)key->m, key->lda);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->layout_create(&key->lc, cdt, (uint64_t)key->n, (uint64_t)key->m, key->ldc);
    return s;
}

static bool rt_vd_plan_make(RtState *st, RtLtStreamWs *sw, RtVdPlan *key, CUdeviceptr a, CUdeviceptr b, CUdeviceptr c,
                            CUdeviceptr bias, char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    RtVdState *vd = (RtVdState *)st->cu.vdit;
    cublasStatus_t s = rt_vd_plan_describe(lt, key, bias);
    RtLtHeuristic cand[24];
    int count = 0;
    if (s == CUBLAS_STATUS_SUCCESS)
        s = lt->heuristic(lt->handle, key->op, key->la, key->lb, key->lc, key->lc, lt->pref, 24, cand, &count);
    int best = -1;
    float best_ms = INFINITY;
    bool tune = st->cu.has_batch_events && (double)key->m * key->n * key->k >= 1.0e8;
    for (int i = 0; s == CUBLAS_STATUS_SUCCESS && i < count; ++i) {
        if (cand[i].state != CUBLAS_STATUS_SUCCESS || cand[i].workspace_size > RT_LT_WORKSPACE_BYTES) continue;
        if (!tune) { best = i; break; }
        float ms = rt_vd_time_algo(st, sw, key, &cand[i], a, b, c);
        if (best < 0 || ms < best_ms) { best = i; best_ms = ms; }
    }
    if (best < 0) {
        rt_vd_plan_free(lt, key);
        RT_VD_ERR("ERR_UNSUPPORTED", "no cuBLASLt plan for VD_GEMM %dx%dx%d ep %d (status %d)", key->m, key->n, key->k,
                  key->ep, s);
        return false;
    }
    key->algo = cand[best].algo;
    key->ws = cand[best].workspace_size;
    RtVdPlan *slot = &vd->plans[0];
    for (int i = 0; i < RT_VD_PLANS; ++i) {
        if (!vd->plans[i].used) { slot = &vd->plans[i]; break; }
        if (vd->plans[i].used < slot->used) slot = &vd->plans[i];
    }
    if (slot->used) rt_vd_plan_free(lt, slot);
    key->used = ++vd->clock;
    *slot = *key;
    return true;
}

/* Parses and validates the VD_GEMM operands into key / A, B, bias, C. */
static bool rt_vd_gemm_args(RtState *st, char **a, RtVdPlan *key, RtVdPtr *A, RtVdPtr *B, RtVdPtr *Bi, RtVdPtr *C) {
    memset(key, 0, sizeof(*key));
    key->ep = strcmp(a[0], "none") == 0 ? 0 : strcmp(a[0], "bias") == 0 ? 1 : strcmp(a[0], "gelu_bias") == 0 ? 2 : -1;
    int64_t d[5];
    if (key->ep < 0 || !rt_vd_dims(a + 7, 1, &d[0], 1, INT32_MAX) || !rt_vd_dims(a + 8, 3, &d[1], 1, INT32_MAX) ||
        !rt_vd_dims(a + 11, 1, &d[4], 0, 1) || !rt_parse_i64(a[2], &key->lda) || !rt_parse_i64(a[4], &key->ldb) ||
        key->lda < 1 || key->ldb < 1 || key->lda > INT32_MAX || key->ldb > INT32_MAX)
        return false;
    key->ldc = d[0];
    key->m = (int)d[1];
    key->n = (int)d[2];
    key->k = (int)d[3];
    key->wt = (int)d[4];
    uint64_t needb = key->wt ? (uint64_t)(key->n - 1) * key->ldb + key->k : (uint64_t)(key->k - 1) * key->ldb + key->n;
    if (key->lda < key->k || key->ldc < key->n || key->ldb < (key->wt ? key->k : key->n) ||
        !rt_vd_ptr(st, a[1], false, -1, (uint64_t)(key->m - 1) * key->lda + key->k, A))
        return false;
    int adt = (int)A->s->dtype;
    if (adt != DT_BF16 && adt != DT_F32) return false;
    key->adt = adt;
    if (!rt_vd_ptr(st, a[3], false, adt, needb, B) ||
        !rt_vd_ptr(st, a[6], false, -1, (uint64_t)(key->m - 1) * key->ldc + key->n, C))
        return false;
    key->cdt = (int)C->s->dtype;
    bool cfg_ok = adt == DT_BF16 ? (key->cdt == DT_BF16 || (key->cdt == DT_F32 && key->ep == 0))
                                 : (key->cdt == DT_F32 && key->ep != 2);
    return cfg_ok && rt_vd_ptr(st, a[5], key->ep == 0, key->cdt, (uint64_t)key->n, Bi) &&
           (key->ep == 0) == (Bi->s == NULL) && !rt_vd_same(C, A) && !rt_vd_same(C, B) && !rt_vd_same(C, Bi);
}

static int rt_vd_gemm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtVdState *vd = (RtVdState *)st->cu.vdit;
    RtVdPlan key;
    RtVdPtr A = {0}, B = {0}, Bi = {0}, C = {0};
    if (!rt_vd_gemm_args(st, a, &key, &A, &B, &Bi, &C)) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_GEMM expects ep(none|bias|gelu_bias) A lda B ldb bias C ldc M N K wt: pointer, "
                  "dtype, bounds or alias error (C must be a distinct slot)");
        return -1;
    }
    CUdeviceptr pa = rt_vd_dev(&A), pb = rt_vd_dev(&B), pc = rt_vd_dev(&C), pbias = rt_vd_dev(&Bi);
    if ((pa | pb | pc | pbias) & 15u) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_GEMM operands must be 16-byte aligned");
        return -1;
    }
    RtLtStreamWs *sw = rt_lt_stream_ws(st, errcode, errbuf, errsz);
    if (!sw) return -1;
    RtVdPlan *p = rt_vd_plan_find(vd, &key);
    if (!p) {
        if (st->cu.is_capturing) {
            RT_VD_ERR("ERR_CAPTURE", "VD_GEMM shape %dx%dx%d is cold; run it before CUDA Graph capture", key.m, key.n, key.k);
            return -1;
        }
        if (!rt_vd_plan_make(st, sw, &key, pa, pb, pc, pbias, errcode, errbuf, errsz)) return -1;
        p = rt_vd_plan_find(vd, &key);
    }
    p->used = ++vd->clock;
    RtVdPtr all[4] = {A, B, Bi, C};
    if (!rt_vd_capture(st, all, 4, errcode, errbuf, errsz)) return -1;
    struct RtCublasLt *lt = st->cublaslt;
    void *bp = (void *)(uintptr_t)pbias;
    cublasStatus_t s = pbias ? lt->op_set(p->op, RT_LT_DESC_BIAS_POINTER, &bp, sizeof(bp)) : CUBLAS_STATUS_SUCCESS;
    if (s == CUBLAS_STATUS_SUCCESS) s = rt_vd_matmul(st, sw, p, &p->algo, p->ws, pa, pb, pc);
    if (s != CUBLAS_STATUS_SUCCESS) {
        RT_VD_ERR("ERR_CUDA", "VD_GEMM cublasLtMatmul failed: %d", s);
        return -1;
    }
    st->cublas_calls++;
    return 1;
}

/* VD_LN_MOD x ldx y ldy res ga gb norm sha shb sca scb out ldo T D eps */
static int rt_vd_ln_mod(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t ld[3], md[2], td[2];
    double eps = 0.0;
    bool ok = rt_vd_dims(a + 1, 1, &ld[0], 1, INT32_MAX) && rt_vd_dims(a + 3, 1, &ld[1], 0, INT32_MAX) &&
              rt_vd_dims(a + 4, 1, &md[0], 0, 2) && rt_vd_dims(a + 7, 1, &md[1], 0, 2) &&
              rt_vd_dims(a + 13, 1, &ld[2], 0, INT32_MAX) && rt_vd_dims(a + 14, 2, td, 1, 1 << 24) && td[1] <= 4096 &&
              !(td[1] & 7) && rt_vd_float(a[16], &eps) && eps >= 0.0 && (md[0] | md[1]) != 0 && ld[0] >= td[1];
    uint64_t T = ok ? (uint64_t)td[0] : 1, D = ok ? (uint64_t)td[1] : 8;
    RtVdPtr X = {0}, Y = {0}, Ga = {0}, Gb = {0}, Sha = {0}, Shb = {0}, Sca = {0}, Scb = {0}, O = {0};
    ok = ok && rt_vd_ptr(st, a[0], false, DT_BF16, (T - 1) * (uint64_t)ld[0] + D, &X) &&
         rt_vd_ptr(st, a[2], md[0] == 0, DT_BF16, md[0] ? (T - 1) * (uint64_t)ld[1] + D : 0, &Y) &&
         rt_vd_ptr(st, a[5], md[0] != 1, DT_F32, D, &Ga) && rt_vd_ptr(st, a[6], md[0] != 1, DT_BF16, D, &Gb) &&
         rt_vd_ptr(st, a[8], md[1] == 0, DT_F32, D, &Sha) && rt_vd_ptr(st, a[9], md[1] != 1, DT_BF16, D, &Shb) &&
         rt_vd_ptr(st, a[10], md[1] == 0, DT_F32, D, &Sca) && rt_vd_ptr(st, a[11], md[1] != 1, DT_BF16, D, &Scb) &&
         rt_vd_ptr(st, a[12], md[1] == 0, DT_BF16, md[1] ? (T - 1) * (uint64_t)ld[2] + D : 0, &O) &&
         (md[0] == 0 || (ld[1] >= td[1] && !rt_vd_same(&Y, &X) && !rt_vd_same(&Y, &Gb) && !rt_vd_same(&Y, &Shb) && !rt_vd_same(&Y, &Scb))) &&
         (md[1] == 0 || (ld[2] >= td[1] && !rt_vd_same(&O, &X) && !rt_vd_same(&O, &Y) && !rt_vd_same(&O, &Gb) && !rt_vd_same(&O, &Shb) && !rt_vd_same(&O, &Scb)));
    RtVdPtr all[9] = {X, Y, Ga, Gb, Sha, Shb, Sca, Scb, O};
    if (!ok || !rt_vd_aligned(all, 9) || ((ld[0] | ld[1] | ld[2]) & 7)) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_LN_MOD expects x ldx y ldy res(0|1|2) ga gb norm(0|1|2) sha shb sca scb out ldo "
                  "T D(<=4096, %%8) eps: pointer, dtype, bounds, alignment or alias error");
        return -1;
    }
    CUdeviceptr p[9];
    for (int i = 0; i < 9; ++i) p[i] = rt_vd_dev(&all[i]);
    uint32_t ux = (uint32_t)ld[0], uy = (uint32_t)ld[1], uo = (uint32_t)ld[2], ur = (uint32_t)md[0];
    uint32_t un = (uint32_t)md[1], uD = (uint32_t)D;
    float fe = (float)eps;
    if (!rt_vd_capture(st, all, 9, errcode, errbuf, errsz)) return -1;
    void *params[] = {&p[0], &ux, &p[1], &uy, &ur, &p[2], &p[3], &un, &p[4], &p[5], &p[6], &p[7], &p[8], &uo, &uD, &fe};
    return rt_vd_launch(st, RT_VD_LN_MOD, (unsigned)T, 1u, 128u, 0u, params, errcode, errbuf, errsz);
}

/* Parses a column offset token: -1 = absent, else 0 <= off. */
static bool rt_vd_coloff(const char *s, uint32_t *out) {
    int64_t v = 0;
    if (!rt_parse_i64(s, &v) || v < -1 || v > INT32_MAX) return false;
    *out = v < 0 ? RT_VD_ABSENT : (uint32_t)v;
    return true;
}

/* VD_QKNORM_ROPE src ld qoff koff voff qw kw cos sin Q K V R S H eps */
static int rt_vd_qknorm_rope(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[4];
    uint32_t off[3];
    double eps = 0.0;
    bool ok = rt_vd_dims(a + 1, 1, &d[0], 1, INT32_MAX) && rt_vd_coloff(a[2], &off[0]) && rt_vd_coloff(a[3], &off[1]) &&
              rt_vd_coloff(a[4], &off[2]) && rt_vd_dims(a + 12, 3, &d[1], 1, INT32_MAX) && d[3] <= 24 &&
              (d[3] * 16) % 32 == 0 && d[1] % d[2] == 0 && rt_vd_float(a[15], &eps) && eps >= 0.0 &&
              (off[0] != RT_VD_ABSENT || off[1] != RT_VD_ABSENT) && !(d[0] & 7);
    uint64_t R = ok ? (uint64_t)d[1] : 1, S = ok ? (uint64_t)d[2] : 1, H = ok ? (uint64_t)d[3] : 1, D = H * 128;
    for (int i = 0; ok && i < 3; ++i) ok = off[i] == RT_VD_ABSENT || ((off[i] & 7) == 0 && off[i] + D <= (uint64_t)d[0]);
    RtVdPtr Src = {0}, Qw = {0}, Kw = {0}, Co = {0}, Si = {0}, Q = {0}, K = {0}, V = {0};
    bool rope = ok && strcmp(a[7], "0") != 0;
    ok = ok && rt_vd_ptr(st, a[0], false, DT_BF16, (R - 1) * (uint64_t)d[0] + (uint64_t)d[0], &Src) &&
         rt_vd_ptr(st, a[5], off[0] == RT_VD_ABSENT, DT_BF16, D, &Qw) &&
         rt_vd_ptr(st, a[6], off[1] == RT_VD_ABSENT, DT_BF16, D, &Kw) &&
         rt_vd_ptr(st, a[7], true, DT_F32, S * 128, &Co) && rt_vd_ptr(st, a[8], !rope, DT_F32, S * 128, &Si) &&
         rt_vd_ptr(st, a[9], off[0] == RT_VD_ABSENT, DT_BF16, R * D, &Q) &&
         rt_vd_ptr(st, a[10], off[1] == RT_VD_ABSENT, DT_BF16, R * D, &K) &&
         rt_vd_ptr(st, a[11], off[2] == RT_VD_ABSENT, DT_BF16, R * D, &V) &&
         (off[0] == RT_VD_ABSENT) == (Q.s == NULL) && (off[1] == RT_VD_ABSENT) == (K.s == NULL) &&
         (off[2] == RT_VD_ABSENT) == (V.s == NULL) && (Co.s == NULL) == (Si.s == NULL) && !rt_vd_same(&Q, &Src) &&
         !rt_vd_same(&K, &Src) && !rt_vd_same(&V, &Src) && !rt_vd_same(&Q, &K) && !rt_vd_same(&Q, &V) &&
         !rt_vd_same(&K, &V) && !rt_vd_same(&Q, &Qw) && !rt_vd_same(&Q, &Kw) && !rt_vd_same(&K, &Qw) &&
         !rt_vd_same(&K, &Kw) && !rt_vd_same(&V, &Qw) && !rt_vd_same(&V, &Kw);
    RtVdPtr all[8] = {Src, Qw, Kw, Co, Si, Q, K, V};
    if (!ok || !rt_vd_aligned(all, 8) || R > 0x7fffffffULL) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_QKNORM_ROPE expects src ld qoff koff voff qw kw cos sin Q K V R S H(<=24) eps: "
                  "pointer, dtype, bounds, alignment or alias error");
        return -1;
    }
    CUdeviceptr p[8];
    for (int i = 0; i < 8; ++i) p[i] = rt_vd_dev(&all[i]);
    uint32_t uld = (uint32_t)d[0], uS = (uint32_t)S, uH = (uint32_t)H;
    float fe = (float)eps;
    if (!rt_vd_capture(st, all, 8, errcode, errbuf, errsz)) return -1;
    void *params[] = {&p[0], &uld, &off[0], &off[1], &off[2], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7],
                      &uS, &uH, &fe};
    return rt_vd_launch(st, RT_VD_QKNORM_ROPE, (unsigned)R, 1u, (unsigned)(H * 16), 0u, params, errcode, errbuf, errsz);
}

/* VD_BHSD_TO_TOK O out ldo H S B */
static int rt_vd_bhsd_to_tok(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[4];
    RtVdPtr O = {0}, Out = {0};
    bool ok = rt_vd_dims(a + 2, 4, d, 1, INT32_MAX) && !(d[0] & 7) && d[0] >= 128 * d[1];
    uint64_t f[4] = {ok ? (uint64_t)d[3] : 0, ok ? (uint64_t)d[1] : 0, ok ? (uint64_t)d[2] : 0, 128}, n = 0;
    uint64_t bs = 0, out_rows = 0, out_n = 0;
    ok = ok && rt_vd_mul(&n, 4, f) &&
         !__builtin_mul_overflow((uint64_t)d[3], (uint64_t)d[2], &bs) && bs >= 1u &&
         !__builtin_mul_overflow(bs - 1u, (uint64_t)d[0], &out_rows) &&
         !__builtin_add_overflow(out_rows, 128ULL * (uint64_t)d[1], &out_n) &&
         rt_vd_ptr(st, a[0], false, DT_BF16, n, &O) &&
         rt_vd_ptr(st, a[1], false, DT_BF16, out_n, &Out) &&
         !rt_vd_same(&O, &Out);
    RtVdPtr all[2] = {O, Out};
    if (!ok || !rt_vd_aligned(all, 2)) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_BHSD_TO_TOK expects O out ldo H S B (aligned, distinct, in bounds)");
        return -1;
    }
    CUdeviceptr po = rt_vd_dev(&O), pt = rt_vd_dev(&Out);
    uint32_t uld = (uint32_t)d[0], uH = (uint32_t)d[1], uS = (uint32_t)d[2], uB = (uint32_t)d[3];
    if (!rt_vd_capture(st, all, 2, errcode, errbuf, errsz)) return -1;
    void *params[] = {&po, &pt, &uld, &uH, &uS, &uB};
    return rt_vd_launch(st, RT_VD_BHSD_TO_TOK, rt_vd_blocks(n / 8, 256u), 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* VD_EW op a b y n bcast   (op 0 silu, 1 add, 2 copy; bf16; n and bcast multiples of 8) */
static int rt_vd_ew(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[3];
    RtVdPtr A = {0}, B = {0}, Y = {0};
    bool ok = rt_vd_dims(a, 1, &d[0], 0, 2) && rt_vd_dims(a + 4, 2, &d[1], 0, INT64_MAX / 4) && d[1] > 0 &&
              !(d[1] & 7) && !(d[2] & 7) && rt_vd_ptr(st, a[1], false, DT_BF16, (uint64_t)d[1], &A) &&
              rt_vd_ptr(st, a[2], d[0] != 1, DT_BF16, d[2] ? (uint64_t)d[2] : (uint64_t)d[1], &B) &&
              rt_vd_ptr(st, a[3], false, DT_BF16, (uint64_t)d[1], &Y) && (d[0] != 1 || B.s) &&
              (!rt_vd_same(&Y, &A) || Y.off == A.off) && (!rt_vd_same(&Y, &B) || (Y.off == B.off && d[2] == 0));
    RtVdPtr all[3] = {A, B, Y};
    if (!ok || !rt_vd_aligned(all, 3)) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_EW expects op(0 silu|1 add|2 copy) a b y n bcast (n, bcast %% 8 == 0)");
        return -1;
    }
    CUdeviceptr pa = rt_vd_dev(&A), pb = rt_vd_dev(&B), py = rt_vd_dev(&Y);
    uint32_t op = (uint32_t)d[0];
    uint64_t n8 = (uint64_t)d[1] / 8, bc = (uint64_t)d[2];
    if (!rt_vd_capture(st, all, 3, errcode, errbuf, errsz)) return -1;
    void *params[] = {&op, &pa, &pb, &py, &n8, &bc};
    return rt_vd_launch(st, RT_VD_EW, rt_vd_blocks(n8, 256u), 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* VD_EW32 op a yf yb n   (op 0: yf = silu(a) f32; op 1: yb = bf16(a); op 2: yf = a) */
static int rt_vd_ew32(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[2];
    RtVdPtr A = {0}, Yf = {0}, Yb = {0};
    bool ok = rt_vd_dims(a, 1, &d[0], 0, 2) && rt_vd_dims(a + 4, 1, &d[1], 1, INT64_MAX / 8) &&
              rt_vd_ptr(st, a[1], false, DT_F32, (uint64_t)d[1], &A) &&
              rt_vd_ptr(st, a[2], d[0] == 1, DT_F32, (uint64_t)d[1], &Yf) &&
              rt_vd_ptr(st, a[3], d[0] != 1, DT_BF16, (uint64_t)d[1], &Yb) &&
              (d[0] != 1 ? (Yf.s && !Yb.s && (!rt_vd_same(&Yf, &A) || Yf.off == A.off)) : (Yb.s && !Yf.s));
    if (!ok) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_EW32 expects op(0 silu|1 to_bf16|2 copy) a(f32) yf(f32|0) yb(bf16|0) n");
        return -1;
    }
    CUdeviceptr pa = rt_vd_dev(&A), pf = rt_vd_dev(&Yf), pb = rt_vd_dev(&Yb);
    uint32_t op = (uint32_t)d[0];
    uint64_t n = (uint64_t)d[1];
    RtVdPtr all[3] = {A, Yf, Yb};
    if (!rt_vd_capture(st, all, 3, errcode, errbuf, errsz)) return -1;
    void *params[] = {&op, &pa, &pf, &pb, &n};
    return rt_vd_launch(st, RT_VD_EW32, rt_vd_blocks(n, 256u), 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* VD_PATCHIFY lat out C T Hl Wl nb   (fp32 latents [C, T, Hl, Wl] -> bf16 rows [nb*S, 4C]) */
static int rt_vd_patchify(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[5];
    RtVdPtr L = {0}, O = {0};
    bool ok = rt_vd_dims(a + 2, 5, d, 1, 1 << 16) && !(d[2] & 1) && !(d[3] & 1) && d[4] <= 2 && (d[0] & 1) == 0;
    uint64_t f[4] = {ok ? (uint64_t)d[0] : 0, ok ? (uint64_t)d[1] : 0, ok ? (uint64_t)d[2] : 0, ok ? (uint64_t)d[3] : 0};
    uint64_t n = 0;
    ok = ok && rt_vd_mul(&n, 4, f) && n < ((uint64_t)1 << 40) && rt_vd_ptr(st, a[0], false, DT_F32, n, &L) &&
         rt_vd_ptr(st, a[1], false, DT_BF16, n * (uint64_t)d[4], &O) && ((rt_vd_dev(&O) & 7u) == 0);
    if (!ok) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_PATCHIFY expects lat(f32) out(bf16) C(even) T Hl(even) Wl(even) nb(1|2)");
        return -1;
    }
    CUdeviceptr pl = rt_vd_dev(&L), po = rt_vd_dev(&O);
    uint32_t u[5] = {(uint32_t)d[0], (uint32_t)d[1], (uint32_t)d[2], (uint32_t)d[3], (uint32_t)d[4]};
    RtVdPtr all[2] = {L, O};
    if (!rt_vd_capture(st, all, 2, errcode, errbuf, errsz)) return -1;
    void *params[] = {&pl, &po, &u[0], &u[1], &u[2], &u[3], &u[4]};
    return rt_vd_launch(st, RT_VD_PATCHIFY, rt_vd_blocks(n / 4, 256u), 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* ---------------------------------------------------------------------------------------------------------------
 * UniPC (bh2, flow prediction, predict-x0, order 2, lower_order_final) on the shifted flow-matching sigma schedule:
 * sigma_i = shift*s / (1 + (shift-1)*s), s = linspace(1, 1/1000, steps+1)[:-1] (f64), sigma_0 -= 1e-6 when it rounds
 * to 1, t_i = trunc(1000 * sigma_i), sigma_steps = 0; every coefficient in f32 as the reference computes it.
 * ------------------------------------------------------------------------------------------------------------- */
typedef struct {
    int steps;
    float sig[RT_VD_MAX_STEPS + 1];
    int64_t ts[RT_VD_MAX_STEPS];
} RtVdSched;

static void rt_vd_sched(int steps, double shift, RtVdSched *s) {
    s->steps = steps;
    double step = (1.0 / 1000.0 - 1.0) / (double)steps;
    for (int i = 0; i < steps; ++i) {
        double v = (double)i * step + 1.0;
        v = shift * v / (1.0 + (shift - 1.0) * v);
        if (i == 0 && fabs(v - 1.0) < 1e-6) v -= 1e-6;
        s->ts[i] = (int64_t)(v * 1000.0);
        s->sig[i] = (float)v;
    }
    s->sig[steps] = 0.0f;
}

static float rt_vd_lam(float sg) {
    volatile float al = 1.0f - sg;
    volatile float la = logf(al), ls = logf(sg);
    return la - ls;
}

typedef struct { float A, B, C, rk, r0, r1; } RtVdCo;

/* UniP / UniC coefficients from sigma_t = sig[ti], sigma_s0 = sig[si] (order 2 uses sig[oi]); solve = corrector. */
static RtVdCo rt_vd_coeffs(const RtVdSched *s, int ti, int si, int order, int oi, bool solve) {
    RtVdCo co = {0, 0, 0, 1.0f, 0, 0};
    volatile float st = s->sig[ti], ss = s->sig[si], ls = rt_vd_lam(ss);
    volatile float h = rt_vd_lam(st) - ls;
    volatile float hh = -h, hp1 = expm1f(hh), bh = expm1f(hh);
    volatile float hpk = hp1 / hh - 1.0f;
    volatile float b1 = hpk * 1.0f / bh;
    volatile float hpk2 = hpk / hh - 0.5f;
    volatile float b2 = hpk2 * 2.0f / bh;
    volatile float at = 1.0f - st;
    co.A = st / ss;
    co.B = at * hp1;
    co.C = at * bh;
    if (order == 2) co.rk = (rt_vd_lam(s->sig[oi]) - ls) / h;
    if (solve && order == 1) co.r1 = 0.5f;
    if (solve && order == 2) {
        /* rhos = solve([[1, 1], [rk, 1]], [b1, b2]) with partial pivoting (LAPACK sgesv order of operations). */
        float a11 = 1.0f, a12 = 1.0f, a21 = co.rk, a22 = 1.0f, y1 = b1, y2 = b2;
        if (fabsf(a21) > fabsf(a11)) {
            float t;
            t = a11; a11 = a21; a21 = t;
            t = a12; a12 = a22; a22 = t;
            t = y1; y1 = y2; y2 = t;
        }
        volatile float l = a21 / a11;
        volatile float u22 = a22 - l * a12, z2 = y2 - l * y1;
        volatile float x2 = z2 / u22;
        volatile float x1 = (y1 - a12 * x2) / a11;
        co.r0 = x1;
        co.r1 = x2;
    }
    return co;
}

/* Predictor order of step k (lower_order_final warm-up). */
static int rt_vd_order(int steps, int k) {
    int lower = k < 2 ? k : 2, o = steps - k < 2 ? steps - k : 2;
    return o < lower + 1 ? o : lower + 1;
}

static void rt_vd_unipc_params(const RtVdSched *s, int k, double g, int nb, RtVdUni *u) {
    memset(u, 0, sizeof(*u));
    u->sig = s->sig[k];
    u->g = (float)g;
    u->cfg = nb == 2 ? 1u : 0u;
    if (k > 0) {
        int oc = rt_vd_order(s->steps, k - 1);
        RtVdCo c = rt_vd_coeffs(s, k, k - 1, oc, k - 2, true);
        u->corr = 1u;
        u->ocorr = (uint32_t)oc;
        u->cA = c.A; u->cB = c.B; u->cC = c.C; u->rkc = c.rk; u->rc0 = c.r0; u->rc1 = c.r1;
    }
    int op = rt_vd_order(s->steps, k);
    RtVdCo p = rt_vd_coeffs(s, k + 1, k, op, k - 1, false);
    u->opred = (uint32_t)op;
    u->pA = p.A; u->pB = p.B; u->pC = p.C; u->rkp = p.rk;
}

/* Parses "steps k shift" style schedule arguments. */
static bool rt_vd_sched_args(char *steps_s, char *shift_s, int *steps, double *shift) {
    int64_t n = 0;
    if (!rt_parse_i64(steps_s, &n) || n < 1 || n > RT_VD_MAX_STEPS || !rt_vd_float(shift_s, shift) || *shift <= 0.0)
        return false;
    *steps = (int)n;
    return true;
}

/* VD_UNIPC P ldp lat last mprev mprev2 mcur vel C T Hl Wl nb g steps k shift */
static int rt_vd_unipc(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[7];
    double g = 1.0, shift = 1.0;
    int steps = 0;
    bool ok = rt_vd_dims(a + 1, 1, &d[0], 1, INT32_MAX) && rt_vd_dims(a + 8, 5, &d[1], 1, 1 << 16) && d[5] <= 2 &&
              !(d[3] & 1) && !(d[4] & 1) && rt_vd_float(a[13], &g) && rt_vd_sched_args(a[14], a[16], &steps, &shift) &&
              rt_vd_dims(a + 15, 1, &d[6], 0, steps - 1) && d[0] >= 4 * d[1];
    uint64_t f[4] = {ok ? (uint64_t)d[1] : 0, ok ? (uint64_t)d[2] : 0, ok ? (uint64_t)d[3] : 0, ok ? (uint64_t)d[4] : 0};
    uint64_t n = 0;
    ok = ok && rt_vd_mul(&n, 4, f) && n < ((uint64_t)1 << 40);
    uint64_t S = ok ? n / (4u * (uint64_t)d[1]) : 1, nb = ok ? (uint64_t)d[5] : 1;
    RtVdPtr P = {0}, L[5] = {{0}}, V = {0};
    ok = ok && rt_vd_ptr(st, a[0], false, DT_BF16, (nb * S - 1) * (uint64_t)d[0] + 4u * (uint64_t)d[1], &P);
    for (int i = 0; ok && i < 5; ++i) ok = rt_vd_ptr(st, a[2 + i], false, DT_F32, n, &L[i]);
    ok = ok && rt_vd_ptr(st, a[7], false, DT_BF16, n, &V);
    for (int i = 0; ok && i < 5; ++i)
        for (int j = i + 1; ok && j < 5; ++j)
            ok = !(rt_vd_same(&L[i], &L[j]) && L[i].off < L[j].off + n && L[j].off < L[i].off + n);
    if (!ok || rt_vd_same(&V, &P)) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_UNIPC expects P ldp lat last mprev mprev2 mcur vel C T Hl Wl nb(1|2) g steps k "
                  "shift: pointer, dtype, bounds or alias error");
        return -1;
    }
    RtVdSched sch;
    RtVdUni u;
    rt_vd_sched(steps, shift, &sch);
    rt_vd_unipc_params(&sch, (int)d[6], g, (int)nb, &u);
    CUdeviceptr pp = rt_vd_dev(&P), pv = rt_vd_dev(&V), pl[5];
    for (int i = 0; i < 5; ++i) pl[i] = rt_vd_dev(&L[i]);
    uint32_t uld = (uint32_t)d[0], uC = (uint32_t)d[1], uT = (uint32_t)d[2], uH = (uint32_t)d[3], uW = (uint32_t)d[4];
    RtVdPtr all[7] = {P, L[0], L[1], L[2], L[3], L[4], V};
    if (!rt_vd_capture(st, all, 7, errcode, errbuf, errsz)) return -1;
    void *params[] = {&pp, &uld, &uC, &uT, &uH, &uW, &u, &pl[0], &pl[1], &pl[2], &pl[3], &pl[4], &pv};
    return rt_vd_launch(st, RT_VD_UNIPC, rt_vd_blocks(n, 256u), 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* VD_VAE_PREP lat mean std out C P */
static int rt_vd_vae_prep(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[2];
    RtVdPtr L = {0}, M = {0}, S = {0}, O = {0};
    bool ok = rt_vd_dims(a + 4, 2, d, 1, (int64_t)1 << 31) && (uint64_t)d[0] * (uint64_t)d[1] < ((uint64_t)1 << 40) &&
              rt_vd_ptr(st, a[0], false, DT_F32, (uint64_t)d[0] * d[1], &L) &&
              rt_vd_ptr(st, a[1], false, DT_F32, (uint64_t)d[0], &M) && rt_vd_ptr(st, a[2], false, DT_F32, (uint64_t)d[0], &S) &&
              rt_vd_ptr(st, a[3], false, DT_BF16, (uint64_t)d[0] * d[1], &O);
    if (!ok) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_VAE_PREP expects lat(f32 [C, P]) mean(f32) std(f32) out(bf16 [P, C]) C P");
        return -1;
    }
    CUdeviceptr p[4] = {rt_vd_dev(&L), rt_vd_dev(&M), rt_vd_dev(&S), rt_vd_dev(&O)};
    uint32_t uC = (uint32_t)d[0], uP = (uint32_t)d[1];
    RtVdPtr all[4] = {L, M, S, O};
    if (!rt_vd_capture(st, all, 4, errcode, errbuf, errsz)) return -1;
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &uC, &uP};
    return rt_vd_launch(st, RT_VD_VAE_PREP, rt_vd_blocks((uint64_t)d[0] * d[1], 256u), 1u, 256u, 0u, params, errcode,
                        errbuf, errsz);
}

/* Padded element count T * (H+2) * (W+2) * C (0 on overflow). */
static uint64_t rt_vd_padded(uint64_t T, uint64_t H, uint64_t W, uint64_t C) {
    uint64_t f[4] = {T, H + 2, W + 2, C}, n = 0;
    return rt_vd_mul(&n, 4, f) ? n : 0;
}

static uint64_t rt_vd_plain(uint64_t T, uint64_t H, uint64_t W, uint64_t C) {
    uint64_t f[4] = {T, H, W, C}, n = 0;
    return rt_vd_mul(&n, 4, f) ? n : 0;
}

/* VD_TO_PADDED in bias out T H W Cin Cp */
static int rt_vd_to_padded(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[5];
    RtVdPtr I = {0}, B = {0}, O = {0};
    bool ok = rt_vd_dims(a + 3, 5, d, 1, 1 << 16) && !(d[3] & 7) && !(d[4] & 7) && d[4] >= d[3];
    uint64_t np = ok ? rt_vd_padded((uint64_t)d[0], (uint64_t)d[1], (uint64_t)d[2], (uint64_t)d[4]) : 0;
    uint64_t ni = ok ? rt_vd_plain((uint64_t)d[0], (uint64_t)d[1], (uint64_t)d[2], (uint64_t)d[3]) : 0;
    ok = ok && np && ni && rt_vd_ptr(st, a[0], false, DT_BF16, ni, &I) && rt_vd_ptr(st, a[1], true, DT_BF16, (uint64_t)d[3], &B) &&
         rt_vd_ptr(st, a[2], false, DT_BF16, np, &O) && !rt_vd_same(&O, &I) && !rt_vd_same(&O, &B);
    RtVdPtr all[3] = {I, B, O};
    if (!ok || !rt_vd_aligned(all, 3)) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_TO_PADDED expects in bias|0 out T H W Cin(%%8) Cp(%%8, >= Cin)");
        return -1;
    }
    CUdeviceptr p[3] = {rt_vd_dev(&I), rt_vd_dev(&B), rt_vd_dev(&O)};
    uint32_t u[5] = {(uint32_t)d[0], (uint32_t)d[1], (uint32_t)d[2], (uint32_t)d[3], (uint32_t)d[4]};
    if (!rt_vd_capture(st, all, 3, errcode, errbuf, errsz)) return -1;
    void *params[] = {&p[0], &p[1], &p[2], &u[0], &u[1], &u[2], &u[3], &u[4]};
    return rt_vd_launch(st, RT_VD_TO_PADDED, rt_vd_blocks(np / 8, 256u), 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* VD_RMSN x gamma out T H W C pad silu   (scale sqrt(C)) */
static int rt_vd_rmsn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[6];
    RtVdPtr X = {0}, G = {0}, O = {0};
    bool ok = rt_vd_dims(a + 3, 4, d, 1, 1 << 16) && rt_vd_dims(a + 7, 2, &d[4], 0, 1) && !(d[3] & 7) && d[3] <= 1024;
    uint64_t T = ok ? (uint64_t)d[0] : 0, H = ok ? (uint64_t)d[1] : 0, W = ok ? (uint64_t)d[2] : 0, C = ok ? (uint64_t)d[3] : 0;
    uint64_t no = ok ? (d[4] ? rt_vd_padded(T, H, W, C) : rt_vd_plain(T, H, W, C)) : 0, ni = ok ? rt_vd_plain(T, H, W, C) : 0;
    ok = ok && no && ni && rt_vd_ptr(st, a[0], false, DT_BF16, ni, &X) && rt_vd_ptr(st, a[1], false, DT_BF16, C, &G) &&
         rt_vd_ptr(st, a[2], false, DT_BF16, no, &O) && !rt_vd_same(&O, &X) && !rt_vd_same(&O, &G);
    RtVdPtr all[3] = {X, G, O};
    if (!ok || !rt_vd_aligned(all, 3)) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_RMSN expects x gamma out T H W C(%%8, <=1024) pad(0|1) silu(0|1)");
        return -1;
    }
    CUdeviceptr p[3] = {rt_vd_dev(&X), rt_vd_dev(&G), rt_vd_dev(&O)};
    uint32_t u[6] = {(uint32_t)T, (uint32_t)H, (uint32_t)W, (uint32_t)C, (uint32_t)d[4], (uint32_t)d[5]};
    float scale = (float)sqrt((double)C);
    if (!rt_vd_capture(st, all, 3, errcode, errbuf, errsz)) return -1;
    void *params[] = {&p[0], &p[1], &p[2], &u[0], &u[1], &u[2], &u[3], &u[4], &u[5], &scale};
    return rt_vd_launch(st, RT_VD_RMSN, rt_vd_blocks(no / C, 8u), 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* Conv geometry for mode 0 (causal 3x3x3 on padded), 1 (per-frame 3x3 on padded), 2 (causal (3,1,1) over frames
 * 1..T-1 of a plain input, frame 0 excluded), 3 (pointwise on plain), 4..7 (sub-pixel phase (py, px) = ((m-4) >> 1,
 * (m-4) & 1) of a nearest-2x-upsampled 3x3 conv: 2x2 taps on the padded low-resolution input, output 2H x 2W).
 * Returns false when a size overflows. */
static bool rt_vd_conv_geom(int mode, uint64_t T, uint64_t H, uint64_t W, uint64_t Cin, uint64_t Cout, RtVdConv *g,
                            uint64_t *in_n, uint64_t *out_n, uint64_t *taps) {
    bool pad = mode <= 1 || mode >= 4, phase = mode >= 4;
    uint64_t pitch = pad ? W + 2 : W, fp = pitch * (pad ? H + 2 : H), tout = mode == 2 ? T - 1 : T;
    if (T < (mode == 2 ? 2u : 1u) || fp > (mode == 0 ? 0x3fffffffULL : 0x7fffffffULL) || T * fp > 0x7fffff00ULL) return false;
    memset(g, 0, sizeof(*g));
    g->kt = mode == 0 || mode == 2 ? 3u : 1u;
    g->kh = g->kw = mode <= 1 ? 3u : (phase ? 2u : 1u);
    if (phase) {
        g->osh = 1u;
        g->opy = (uint32_t)(mode - 4) >> 1;
        g->opx = (uint32_t)(mode - 4) & 1u;
    }
    g->pitch = (uint32_t)pitch;
    g->fp = (uint32_t)fp;
    g->W = (uint32_t)W;
    g->H = (uint32_t)H;
    g->Cin = (uint32_t)Cin;
    g->Cout = (uint32_t)Cout;
    g->cb = (uint32_t)Cin;
    g->Mv = (uint32_t)(tout * fp);
    g->lo = mode == 2 ? (uint32_t)fp : 0u;
    g->hi = (uint32_t)(T * fp);
    g->ob = mode == 0 ? -2 * (int32_t)fp : (mode == 2 ? -(int32_t)fp : (phase ? (int32_t)(g->opy * pitch + g->opx) : 0));
    *taps = (uint64_t)g->kt * g->kh * g->kw;
    *in_n = pad ? rt_vd_padded(T, H, W, Cin) : rt_vd_plain(T, H, W, Cin);
    *out_n = rt_vd_plain(tout, H << g->osh, W << g->osh, Cout);
    return *in_n && *out_n;
}

/* Residual element count needed by a conv: plain out_n, or the DupUp3D source [Tsrc, Ho/2, Wo/2, rcin] of the Ho x Wo
 * output (0 = invalid). */
static uint64_t rt_vd_res_need(const RtVdConv *g, uint64_t tout, uint64_t out_n) {
    uint64_t ho = (uint64_t)g->H << g->osh, wo = (uint64_t)g->W << g->osh;
    if (g->rft == 0) return out_n;
    if ((ho & 1u) || (wo & 1u) || g->rcin == 0 || g->rcin % 8u || ((uint64_t)g->Cout * g->rft * 4u) % g->rcin ||
        (g->rft == 2 && !(tout & 1u)))
        return 0;
    return rt_vd_plain(g->rft == 2 ? (tout + 1) / 2 : tout, ho / 2u, wo / 2u, g->rcin);
}

/* VD_CONV in wt bias res out mode T H W Cin Cout cb rft rcin
 *   wt [Cout, Cin/cb, taps, cb] (VD_WREORDER with the same cb; 0 = Cin; phase modes: one VD_WPHASE phase slice),
 *   Cin % 32 == 0, Cout % 8 == 0;
 *   res 0 | plain [frames, H, W, Cout] (rft 0) | DupUp3D source [., H/2, W/2, rcin] (rft 1 | 2). */
static int rt_vd_conv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[9];
    RtVdPtr I = {0}, Wt = {0}, Bi = {0}, R = {0}, O = {0};
    RtVdConv g;
    uint64_t in_n = 0, out_n = 0, taps = 0;
    bool ok = rt_vd_dims(a + 5, 1, &d[0], 0, 7) && rt_vd_dims(a + 6, 5, &d[1], 1, 1 << 16) && (d[4] & 31) == 0 &&
              (d[5] & 7) == 0 && d[4] <= 8192 && d[5] <= 8192 && rt_vd_dims(a + 11, 1, &d[6], 0, 8192) &&
              rt_vd_dims(a + 12, 1, &d[7], 0, 2) && rt_vd_dims(a + 13, 1, &d[8], 0, 8192) &&
              rt_vd_conv_geom((int)d[0], (uint64_t)d[1], (uint64_t)d[2], (uint64_t)d[3], (uint64_t)d[4], (uint64_t)d[5],
                              &g, &in_n, &out_n, &taps);
    if (ok) {
        g.cb = d[6] ? (uint32_t)d[6] : g.Cin;
        g.rft = (uint32_t)d[7];
        g.rcin = (uint32_t)d[8];
        ok = (g.cb & 31u) == 0 && g.Cin % g.cb == 0;
    }
    uint64_t rn = ok ? rt_vd_res_need(&g, d[0] == 2 ? (uint64_t)d[1] - 1 : (uint64_t)d[1], out_n) : 0;
    ok = ok && rn && rt_vd_ptr(st, a[0], false, DT_BF16, in_n, &I) &&
         rt_vd_ptr(st, a[1], false, DT_BF16, (uint64_t)d[5] * taps * (uint64_t)d[4], &Wt) &&
         rt_vd_ptr(st, a[2], false, DT_BF16, (uint64_t)d[5], &Bi) && rt_vd_ptr(st, a[3], true, DT_BF16, rn, &R) &&
         rt_vd_ptr(st, a[4], false, DT_BF16, out_n, &O) && !rt_vd_same(&O, &I) && !rt_vd_same(&O, &Wt) &&
         !rt_vd_same(&O, &Bi) && (!rt_vd_same(&R, &O) || (R.off == O.off && g.rft == 0)) && (g.rft == 0 || R.s);
    RtVdPtr all[5] = {I, Wt, Bi, R, O};
    if (!ok || !rt_vd_aligned(all, 5)) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_CONV expects in wt bias res|0 out mode(0 c333|1 c133|2 time|3 point|4-7 phase) T H W "
                  "Cin(%%32) Cout(%%8) cb(0|%%32, divides Cin) rft(0 plain|1|2 DupUp3D) rcin: pointer, dtype, bounds, "
                  "alignment or alias error");
        return -1;
    }
    CUdeviceptr p[5];
    for (int i = 0; i < 5; ++i) p[i] = rt_vd_dev(&all[i]);
    if (!rt_vd_capture(st, all, 5, errcode, errbuf, errsz)) return -1;
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &g};
    /* Cout <= 32 without residual takes the small-N kernel; large convolutions (>= 4 waves of 128x256 tiles,
     * 64-channel K tiles) take the wide 8-warp kernel. */
    if (g.Cout <= 32 && !R.s && g.cb == g.Cin && g.osh == 0) {
        void *sp[] = {&p[0], &p[1], &p[2], &p[4], &g};
        return rt_vd_launch(st, RT_VD_CONV_SMALL, rt_vd_blocks(g.Mv, 128u), 1u, 128u, RT_VD_CONVS_SMEM, sp, errcode,
                            errbuf, errsz);
    }
    bool wide = getenv("ALIEN_VD_CONV_NARROW") == NULL && (g.cb & 63u) == 0 && (g.Cout & 255u) == 0 &&
                (uint64_t)rt_vd_blocks(g.Mv, 128u) * (g.Cout / 256u) >= 432u;
    bool blk = g.cb != g.Cin;
    if (wide)
        return rt_vd_launch(st, blk ? RT_VD_CONV_WIDE_BLK : RT_VD_CONV_WIDE, rt_vd_blocks(g.Mv, 128u), g.Cout / 256u,
                            256u, RT_VD_CONVW_SMEM, params, errcode, errbuf, errsz);
    return rt_vd_launch(st, blk ? RT_VD_CONV_BLK : RT_VD_CONV, rt_vd_blocks(g.Mv, 128u), rt_vd_blocks(g.Cout, 128u),
                        128u, RT_VD_CONV_SMEM, params, errcode, errbuf, errsz);
}

/* VD_UPSAMPLE cur tc out Tin H W C temporal sp   (out padded [Tout, (sp H + 2)(sp W + 2), C], sp = 1 | 2) */
static int rt_vd_upsample(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[6];
    RtVdPtr Cu = {0}, Tc = {0}, O = {0};
    bool ok = rt_vd_dims(a + 3, 4, d, 1, 1 << 15) && rt_vd_dims(a + 7, 1, &d[4], 0, 1) && rt_vd_dims(a + 8, 1, &d[5], 1, 2) &&
              !(d[3] & 7);
    uint64_t Tin = ok ? (uint64_t)d[0] : 1, H = ok ? (uint64_t)d[1] : 1, W = ok ? (uint64_t)d[2] : 1, C = ok ? (uint64_t)d[3] : 8;
    uint64_t sp = ok ? (uint64_t)d[5] : 1;
    uint64_t Tout = ok && d[4] ? 1 + 2 * (Tin - 1) : Tin, no = ok ? rt_vd_padded(Tout, sp * H, sp * W, C) : 0;
    bool need_tc = ok && d[4] && Tin > 1;
    ok = ok && no && rt_vd_ptr(st, a[0], false, DT_BF16, rt_vd_plain(d[4] ? 1 : Tin, H, W, C), &Cu) &&
         rt_vd_ptr(st, a[1], !need_tc, DT_BF16, need_tc ? rt_vd_plain(Tin - 1, H, W, 2 * C) : 0, &Tc) &&
         rt_vd_ptr(st, a[2], false, DT_BF16, no, &O) && !rt_vd_same(&O, &Cu) && !rt_vd_same(&O, &Tc) &&
         (need_tc || !Tc.s);
    RtVdPtr all[3] = {Cu, Tc, O};
    if (!ok || !rt_vd_aligned(all, 3)) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_UPSAMPLE expects cur tc|0 out Tin H W C(%%8) temporal(0|1) sp(1|2)");
        return -1;
    }
    CUdeviceptr p[3] = {rt_vd_dev(&Cu), rt_vd_dev(&Tc), rt_vd_dev(&O)};
    uint32_t u[6] = {(uint32_t)Tout, (uint32_t)H, (uint32_t)W, (uint32_t)C, (uint32_t)d[4], (uint32_t)sp};
    if (!rt_vd_capture(st, all, 3, errcode, errbuf, errsz)) return -1;
    void *params[] = {&p[0], &p[1], &p[2], &u[0], &u[1], &u[2], &u[3], &u[4], &u[5]};
    return rt_vd_launch(st, RT_VD_UPSAMPLE, rt_vd_blocks(no / 8, 256u), 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* VD_DUPUP in out Tin H W Cin Cout ft   (DupUp3D shortcut, plain out [Tout, 2H, 2W, Cout]) */
static int rt_vd_dupup(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[6];
    RtVdPtr I = {0}, O = {0};
    bool ok = rt_vd_dims(a + 2, 5, d, 1, 1 << 15) && rt_vd_dims(a + 7, 1, &d[5], 1, 2) && !(d[4] & 7) &&
              (d[4] * d[5] * 4) % d[3] == 0;
    uint64_t Tin = ok ? (uint64_t)d[0] : 1, Tout = ok && d[5] == 2 ? 1 + 2 * (Tin - 1) : Tin;
    uint64_t no = ok ? rt_vd_plain(Tout, 2 * (uint64_t)d[1], 2 * (uint64_t)d[2], (uint64_t)d[4]) : 0;
    ok = ok && no && rt_vd_ptr(st, a[0], false, DT_BF16, rt_vd_plain(Tin, d[1], d[2], d[3]), &I) &&
         rt_vd_ptr(st, a[1], false, DT_BF16, no, &O) && !rt_vd_same(&O, &I);
    RtVdPtr all[2] = {I, O};
    if (!ok || !rt_vd_aligned(all, 2)) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_DUPUP expects in out Tin H W Cin Cout(%%8) ft(1|2) with Cin | Cout*ft*4");
        return -1;
    }
    CUdeviceptr p[2] = {rt_vd_dev(&I), rt_vd_dev(&O)};
    uint32_t u[6] = {(uint32_t)Tout, (uint32_t)d[1], (uint32_t)d[2], (uint32_t)d[3], (uint32_t)d[4], (uint32_t)d[5]};
    if (!rt_vd_capture(st, all, 2, errcode, errbuf, errsz)) return -1;
    void *params[] = {&p[0], &p[1], &u[0], &u[1], &u[2], &u[3], &u[4], &u[5]};
    return rt_vd_launch(st, RT_VD_DUPUP, rt_vd_blocks(no / 8, 256u), 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* VD_SOFTMAX s p rows cols scale   (f32 scores -> bf16 probabilities) */
static int rt_vd_softmax(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[2];
    double sc = 0.0;
    RtVdPtr S = {0}, P = {0};
    bool ok = rt_vd_dims(a + 2, 2, d, 1, 1 << 24) && !(d[1] & 3) && rt_vd_float(a[4], &sc) &&
              rt_vd_ptr(st, a[0], false, DT_F32, (uint64_t)d[0] * d[1], &S) &&
              rt_vd_ptr(st, a[1], false, DT_BF16, (uint64_t)d[0] * d[1], &P);
    RtVdPtr all[2] = {S, P};
    if (!ok || !rt_vd_aligned(all, 2) || d[0] > 0x7fffffff) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_SOFTMAX expects s(f32) p(bf16) rows cols(%%4) scale");
        return -1;
    }
    CUdeviceptr ps = rt_vd_dev(&S), pp = rt_vd_dev(&P);
    uint32_t uc = (uint32_t)d[1];
    float fs = (float)sc;
    if (!rt_vd_capture(st, all, 2, errcode, errbuf, errsz)) return -1;
    void *params[] = {&ps, &pp, &uc, &fs};
    return rt_vd_launch(st, RT_VD_SOFTMAX, (unsigned)d[0], 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* VD_UNPATCH_RGB in rgb img F H W Cp   (in [F, H, W, Cp >= 12]; rgb u8 / img f32|0 [F, 2H, 2W, 3]) */
static int rt_vd_unpatch_rgb(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[4];
    RtVdPtr I = {0}, R = {0}, M = {0};
    bool ok = rt_vd_dims(a + 3, 4, d, 1, 1 << 15) && d[3] >= 12 && !(d[3] & 7);
    uint64_t ni = ok ? rt_vd_plain((uint64_t)d[0], (uint64_t)d[1], (uint64_t)d[2], (uint64_t)d[3]) : 0;
    uint64_t no = ok ? rt_vd_plain((uint64_t)d[0], 2 * (uint64_t)d[1], 2 * (uint64_t)d[2], 3) : 0;
    ok = ok && ni && no && rt_vd_ptr(st, a[0], false, DT_BF16, ni, &I) && rt_vd_ptr(st, a[1], false, DT_U8, no, &R) &&
         rt_vd_ptr(st, a[2], true, DT_F32, no, &M);
    if (!ok) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_UNPATCH_RGB expects in rgb(u8) img(f32|0) F H W Cp(>=12, %%8)");
        return -1;
    }
    CUdeviceptr p[3] = {rt_vd_dev(&I), rt_vd_dev(&R), rt_vd_dev(&M)};
    uint32_t u[4] = {(uint32_t)d[0], (uint32_t)d[1], (uint32_t)d[2], (uint32_t)d[3]};
    RtVdPtr all[3] = {I, R, M};
    if (!rt_vd_capture(st, all, 3, errcode, errbuf, errsz)) return -1;
    void *params[] = {&p[0], &p[1], &p[2], &u[0], &u[1], &u[2], &u[3]};
    return rt_vd_launch(st, RT_VD_UNPATCH_RGB, rt_vd_blocks(no / 3, 256u), 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* VD_WREORDER src dst Cout Cin taps Cpad cb   ([Cout, Cin, taps] -> [Cout, Cpad/cb, taps, cb], zero padding; cb 0 = Cpad) */
static int rt_vd_wreorder(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[4];
    RtVdPtr S = {0}, D = {0};
    int64_t cb = 0;
    bool ok = rt_vd_dims(a + 2, 4, d, 1, 1 << 16) && d[2] <= 27 && d[3] >= d[1] && rt_vd_dims(a + 6, 1, &cb, 0, 1 << 16) &&
              (cb == 0 || (cb % 32 == 0 && d[3] % cb == 0)) &&
              rt_vd_ptr(st, a[0], false, DT_BF16, (uint64_t)d[0] * d[1] * d[2], &S) &&
              rt_vd_ptr(st, a[1], false, DT_BF16, (uint64_t)d[0] * d[2] * d[3], &D) && !rt_vd_same(&S, &D);
    if (!ok) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_WREORDER expects src dst Cout Cin taps(<=27) Cpad(>=Cin) cb(0 | %%32 dividing Cpad)");
        return -1;
    }
    CUdeviceptr ps = rt_vd_dev(&S), pd = rt_vd_dev(&D);
    uint32_t u[5] = {(uint32_t)d[0], (uint32_t)d[1], (uint32_t)d[2], (uint32_t)d[3], cb ? (uint32_t)cb : (uint32_t)d[3]};
    void *params[] = {&ps, &pd, &u[0], &u[1], &u[2], &u[3], &u[4]};
    return rt_vd_launch(st, RT_VD_WREORDER, rt_vd_blocks((uint64_t)d[0] * d[2] * d[3], 256u), 1u, 256u, 0u, params,
                        errcode, errbuf, errsz);
}

/* VD_WPHASE src dst Cout Cin Cpad   (3x3 weights [Cout, Cin, 3, 3] -> sub-pixel phase weights [4][Cout][4][Cpad]) */
static int rt_vd_wphase(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[3];
    RtVdPtr S = {0}, D = {0};
    bool ok = rt_vd_dims(a + 2, 3, d, 1, 1 << 16) && d[2] >= d[1] &&
              rt_vd_ptr(st, a[0], false, DT_BF16, (uint64_t)d[0] * d[1] * 9, &S) &&
              rt_vd_ptr(st, a[1], false, DT_BF16, (uint64_t)d[0] * d[2] * 16, &D) && !rt_vd_same(&S, &D);
    if (!ok) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_WPHASE expects src dst Cout Cin Cpad(>=Cin)");
        return -1;
    }
    CUdeviceptr ps = rt_vd_dev(&S), pd = rt_vd_dev(&D);
    uint32_t u[3] = {(uint32_t)d[0], (uint32_t)d[1], (uint32_t)d[2]};
    void *params[] = {&ps, &pd, &u[0], &u[1], &u[2]};
    return rt_vd_launch(st, RT_VD_WPHASE, rt_vd_blocks((uint64_t)d[0] * d[2] * 16, 256u), 1u, 256u, 0u, params, errcode,
                        errbuf, errsz);
}

static uint32_t rt_vd_dtcode(RtDtype dt) { return dt == DT_F32 ? 0u : (dt == DT_BF16 ? 1u : 2u); }

/* VD_COMPARE a b n -> rel_l2, cosine, mean/max abs diff and PSNR (peak 255) as key=value, plus integer-scaled
 * copies (*_e9 / psnr255_e6) for clients without float parsing (synchronous, outside capture). */
static int rt_vd_compare(RtState *st, char **a, char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    int64_t n = 0;
    RtVdPtr A = {0}, B = {0};
    if (!rt_vd_dims(a + 2, 1, &n, 1, INT64_MAX / 8) || !rt_vd_ptr(st, a[0], false, -1, (uint64_t)n, &A) ||
        !rt_vd_ptr(st, a[1], false, -1, (uint64_t)n, &B) || st->cu.is_capturing) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_COMPARE expects a b n (f32|bf16|u8, outside capture)");
        return -1;
    }
    const uint32_t nb = 512;
    if (!rt_vd_scratch(st, nb * 6 * sizeof(double), errcode, errbuf, errsz)) return -1;
    RtVdState *vd = (RtVdState *)st->cu.vdit;
    CUdeviceptr pa = rt_vd_dev(&A), pb = rt_vd_dev(&B), part = vd->scratch;
    uint32_t da = rt_vd_dtcode(A.s->dtype), db = rt_vd_dtcode(B.s->dtype);
    uint64_t un = (uint64_t)n;
    void *params[] = {&pa, &da, &pb, &db, &un, &part};
    if (rt_vd_launch(st, RT_VD_COMPARE, nb, 1u, 256u, 0u, params, errcode, errbuf, errsz) < 0) return -1;
    double host[512 * 6], acc[6] = {0, 0, 0, 0, 0, 0};
    if (st->cu.cuMemcpyDtoHAsync_v2(host, part, sizeof(host), st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuStreamSynchronize(st->cu.stream) != CUDA_SUCCESS) {
        RT_VD_ERR("ERR_CUDA", "VD_COMPARE readback failed");
        return -1;
    }
    for (uint32_t b = 0; b < nb; ++b)
        for (int k = 0; k < 6; ++k) acc[k] = k == 2 ? fmax(acc[k], host[b * 6 + k]) : acc[k] + host[b * 6 + k];
    double rel = acc[5] > 0.0 ? sqrt(acc[0] / acc[5]) : sqrt(acc[0]);
    double cosv = acc[4] > 0.0 && acc[5] > 0.0 ? acc[3] / sqrt(acc[4] * acc[5]) : (acc[0] == 0.0 ? 1.0 : 0.0);
    double mse = acc[0] / (double)n, mad = acc[1] / (double)n;
    double psnr = mse > 0.0 ? 10.0 * log10(255.0 * 255.0 / mse) : 999.0;
    snprintf(payload, psz,
             "n=%" PRId64 " rel_l2=%.6e cos=%.9f mean_abs=%.6e max_abs=%.6e psnr255=%.3f rel_l2_e9=%.0f cos_e9=%.0f "
             "mean_abs_e9=%.0f max_abs_e9=%.0f psnr255_e6=%.0f",
             n, rel, cosv, mad, acc[2], psnr, rel * 1e9, cosv * 1e9, mad * 1e9, acc[2] * 1e9, psnr * 1e6);
    return 1;
}

static bool rt_vd_upload_sync(RtState *st, CUdeviceptr dst, const void *src, size_t bytes) {
    return st->cu.cuMemcpyHtoDAsync_v2(dst, src, bytes, st->cu.stream) == CUDA_SUCCESS &&
           st->cu.cuStreamSynchronize(st->cu.stream) == CUDA_SUCCESS;
}

/* VD_TPROJ out steps k shift: f32 [256] timestep sinusoid [cos | sin](t * exp(-ln(1e4) i / 128)) of schedule step k
 * (t = trunc(1000 sigma_k) as f32, every product in f32, transcendental results correctly rounded; synchronous). */
static int rt_vd_tproj(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int steps = 0;
    double shift = 0.0;
    int64_t k = 0;
    RtVdPtr O = {0};
    if (!rt_vd_sched_args(a[1], a[3], &steps, &shift) || !rt_vd_dims(a + 2, 1, &k, 0, steps - 1) ||
        !rt_vd_ptr(st, a[0], false, DT_F32, 256, &O) || st->cu.is_capturing) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_TPROJ expects out(f32 >= 256) steps k shift (outside capture)");
        return -1;
    }
    RtVdSched s;
    rt_vd_sched(steps, shift, &s);
    float t = (float)s.ts[k], out[256];
    for (int i = 0; i < 128; ++i) {
        volatile float ex = (float)(-9.210340371976184) * (float)i;
        volatile float ex2 = ex / 128.0f;
        volatile float arg = t * (float)exp((double)ex2);
        out[i] = (float)cos((double)arg);
        out[128 + i] = (float)sin((double)arg);
    }
    if (!rt_vd_upload_sync(st, rt_vd_dev(&O), out, sizeof(out))) {
        RT_VD_ERR("ERR_CUDA", "VD_TPROJ upload failed");
        return -1;
    }
    return 1;
}

/* VD_SCHED steps shift -> "steps=N t=t0,t1,... sigma=s0,s1,..." (synchronous host computation) */
static size_t rt_vd_fmt_advance(size_t o, size_t psz, int r) {
    if (r <= 0 || o >= psz) return o;
    size_t n = (size_t)r;
    return n < psz - o ? o + n : psz;
}

static int rt_vd_sched_verb(char **a, char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    int steps = 0;
    double shift = 0.0;
    if (!rt_vd_sched_args(a[0], a[1], &steps, &shift) || steps > 200) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_SCHED expects steps(1..200) shift(>0)");
        return -1;
    }
    RtVdSched s;
    rt_vd_sched(steps, shift, &s);
    size_t o = 0;
    if (psz > 0) o = rt_vd_fmt_advance(o, psz, snprintf(payload, psz, "steps=%d t=", steps));
    for (int i = 0; i < steps && o < psz; ++i)
        o = rt_vd_fmt_advance(o, psz, snprintf(payload + o, psz - o, i ? ",%lld" : "%lld", (long long)s.ts[i]));
    if (o < psz) o = rt_vd_fmt_advance(o, psz, snprintf(payload + o, psz - o, " sigma="));
    for (int i = 0; i <= steps && o < psz; ++i)
        o = rt_vd_fmt_advance(o, psz, snprintf(payload + o, psz - o, i ? ",%.8f" : "%.8f", s.sig[i]));
    return 1;
}

/* VD_ROPE_TABLE cos sin f h w: [f*h*w, 128] f32 tables, (t, h, w) axes of (44, 42, 42) dims, theta 1e4, pairs
 * repeat-interleaved, f64 math rounded once (synchronous). */
static int rt_vd_rope_table(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[3];
    RtVdPtr C = {0}, S = {0};
    if (!rt_vd_dims(a + 2, 3, d, 1, 1024) || st->cu.is_capturing) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_ROPE_TABLE expects cos sin f h w (each 1..1024, outside capture)");
        return -1;
    }
    uint64_t n = (uint64_t)(d[0] * d[1] * d[2]);
    if (!rt_vd_ptr(st, a[0], false, DT_F32, n * 128, &C) || !rt_vd_ptr(st, a[1], false, DT_F32, n * 128, &S) ||
        rt_vd_same(&C, &S)) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_ROPE_TABLE: tables must be distinct f32[f*h*w*128]");
        return -1;
    }
    float *hc = (float *)malloc(n * 128 * sizeof(float)), *hs = (float *)malloc(n * 128 * sizeof(float));
    static const int axes[3] = {44, 42, 42};
    for (uint64_t p = 0; hc && hs && p < n; ++p) {
        double pos[3] = {(double)(p / (uint64_t)(d[1] * d[2])), (double)((p / (uint64_t)d[2]) % (uint64_t)d[1]),
                         (double)(p % (uint64_t)d[2])};
        int col = 0;
        for (int ax = 0; ax < 3; ++ax) {
            for (int i = 0; i < axes[ax] / 2; ++i) {
                double f = 1.0 / pow(10000.0, (double)(2 * i) / (double)axes[ax]);
                float c = (float)cos(pos[ax] * f), s = (float)sin(pos[ax] * f);
                hc[p * 128 + col] = hc[p * 128 + col + 1] = c;
                hs[p * 128 + col] = hs[p * 128 + col + 1] = s;
                col += 2;
            }
        }
    }
    bool ok = hc && hs && rt_vd_upload_sync(st, rt_vd_dev(&C), hc, n * 128 * sizeof(float)) &&
              rt_vd_upload_sync(st, rt_vd_dev(&S), hs, n * 128 * sizeof(float));
    free(hc);
    free(hs);
    if (!ok) {
        RT_VD_ERR("ERR_CUDA", "VD_ROPE_TABLE allocation or upload failed");
        return -1;
    }
    return 1;
}

/* ---------------------------------------------------------------------------------------------------------------
 * Image / video files: PNG (8-bit RGB, zlib stored blocks), animated GIF89a (global 256-color median-cut palette,
 * 4x4 ordered dither, LZW), side-by-side filmstrip PNG. Paths are confined by rt_path_guard.h.
 * ------------------------------------------------------------------------------------------------------------- */
static uint32_t rt_vd_crc(uint32_t crc, const uint8_t *p, size_t n) {
    return rt_ieee_crc32_update(crc, p, n);
}

static void rt_vd_be32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v >> 24); p[1] = (uint8_t)(v >> 16); p[2] = (uint8_t)(v >> 8); p[3] = (uint8_t)v;
}

/* Builds the PNG image of rgb [h, w, 3] into a malloc'ed buffer (*len bytes). */
static uint8_t *rt_vd_png_encode(const uint8_t *rgb, uint32_t w, uint32_t h, size_t *len) {
    if (!rgb || !len || w == 0u || h == 0u) return NULL;
    size_t row = 0, raw = 0, nblk_hdr = 0, zlen = 0, total = 0;
    if (__builtin_mul_overflow((size_t)w, (size_t)3u, &row) ||
        __builtin_add_overflow(row, (size_t)1u, &row) ||
        __builtin_mul_overflow((size_t)h, row, &raw) ||
        raw > 0x7ffffff0u) return NULL;
    size_t nblk = (raw + 65534u) / 65535u;
    if (__builtin_mul_overflow(nblk, (size_t)5u, &nblk_hdr) ||
        __builtin_add_overflow(raw, nblk_hdr, &zlen) ||
        __builtin_add_overflow(zlen, (size_t)6u, &zlen) ||
        zlen > 0x7fffffffu ||
        __builtin_add_overflow(zlen, (size_t)57u, &total)) return NULL;
    uint8_t *png = (uint8_t *)malloc(total), *q = png;
    if (!png) return NULL;
    static const uint8_t sig[8] = {0x89, 'P', 'N', 'G', 0x0d, 0x0a, 0x1a, 0x0a};
    memcpy(q, sig, 8); q += 8;
    rt_vd_be32(q, 13); memcpy(q + 4, "IHDR", 4);
    rt_vd_be32(q + 8, w); rt_vd_be32(q + 12, h);
    q[16] = 8; q[17] = 2; q[18] = 0; q[19] = 0; q[20] = 0;
    rt_vd_be32(q + 21, rt_vd_crc(0, q + 4, 17)); q += 25;
    rt_vd_be32(q, (uint32_t)zlen); memcpy(q + 4, "IDAT", 4);
    uint8_t *z = q + 8, *zp = z + 2;
    z[0] = 0x78; z[1] = 0x01;
    uint32_t s1 = 1, s2 = 0;
    size_t done = 0, x = 0, y = 0;
    while (done < raw) {
        size_t n = raw - done < 65535 ? raw - done : 65535;
        zp[0] = done + n == raw ? 1 : 0;
        zp[1] = (uint8_t)n; zp[2] = (uint8_t)(n >> 8); zp[3] = (uint8_t)~n; zp[4] = (uint8_t)(~n >> 8);
        zp += 5;
        for (size_t i = 0; i < n; ++i, ++done) {
            uint8_t b = x == 0 ? 0 : rgb[y * w * 3 + x - 1];
            if (++x == 3u * (size_t)w + 1u) { x = 0; ++y; }
            *zp++ = b;
            s1 = (s1 + b) % 65521u;
            s2 = (s2 + s1) % 65521u;
        }
    }
    rt_vd_be32(zp, (s2 << 16) | s1);
    rt_vd_be32(q + 8 + zlen, rt_vd_crc(0, q + 4, zlen + 4));
    q += 12 + zlen;
    rt_vd_be32(q, 0); memcpy(q + 4, "IEND", 4); rt_vd_be32(q + 8, rt_vd_crc(0, q + 4, 4));
    *len = total;
    return png;
}

/* Writes buf to a confined path through a temp file + rename. */
static bool rt_vd_write_file(RtState *st, const char *path, const uint8_t *buf, size_t len, const char **code,
                             const char **msg) {
    RtPathRef ref;
    char tmp[NAME_MAX + 1];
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
    *code = "ERR_IO";
    *msg = fd < 0 ? "cannot create the temp file" : "write failed";
    bool ok = wrote && rt_pg_commit_tmp(&ref, tmp, msg);
    rt_pg_release(&ref);
    return ok;
}

/* Downloads n bytes of a u8 slot (synchronous). */
static uint8_t *rt_vd_download(RtState *st, const RtVdPtr *p, size_t n) {
    uint8_t *h = (uint8_t *)malloc(n ? n : 1);
    if (h && (st->cu.cuMemcpyDtoHAsync_v2(h, rt_vd_dev(p), n, st->cu.stream) != CUDA_SUCCESS ||
              st->cu.cuStreamSynchronize(st->cu.stream) != CUDA_SUCCESS)) {
        free(h);
        h = NULL;
    }
    return h;
}

/* VD_SAVE_PNG rgb H W path */
static int rt_vd_save_png(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[2];
    RtVdPtr R = {0};
    if (!rt_vd_dims(a + 1, 2, d, 1, 1 << 14) || !rt_vd_ptr(st, a[0], false, DT_U8, (uint64_t)d[0] * d[1] * 3, &R) ||
        st->cu.is_capturing) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_SAVE_PNG expects rgb(u8) H W path (outside capture)");
        return -1;
    }
    size_t len = 0;
    uint8_t *rgb = rt_vd_download(st, &R, (size_t)d[0] * (size_t)d[1] * 3), *png = NULL;
    if (rgb) png = rt_vd_png_encode(rgb, (uint32_t)d[1], (uint32_t)d[0], &len);
    free(rgb);
    const char *code = "ERR_CUDA", *msg = "readback or encode failed";
    bool ok = png && rt_vd_write_file(st, a[3], png, len, &code, &msg);
    free(png);
    if (!ok) {
        RT_VD_ERR(code ? code : "ERR_IO", "VD_SAVE_PNG: %s", msg ? msg : "failed");
        return -1;
    }
    return 1;
}

/* Median-cut palette over sampled pixels (packed 0xRRGGBB): fills pal[256 * 3]. */
typedef struct { uint32_t lo, hi; } RtVdBox;

static int rt_vd_cmp_ch;
static int rt_vd_cmp(const void *x, const void *y) {
    uint32_t a = (*(const uint32_t *)x >> (16 - 8 * rt_vd_cmp_ch)) & 255u, b = (*(const uint32_t *)y >> (16 - 8 * rt_vd_cmp_ch)) & 255u;
    return (int)a - (int)b;
}

static void rt_vd_box_range(const uint32_t *px, RtVdBox b, int *ch, int *range) {
    int mn[3] = {255, 255, 255}, mx[3] = {0, 0, 0};
    for (uint32_t i = b.lo; i < b.hi; ++i)
        for (int c = 0; c < 3; ++c) {
            int v = (int)((px[i] >> (16 - 8 * c)) & 255u);
            mn[c] = v < mn[c] ? v : mn[c];
            mx[c] = v > mx[c] ? v : mx[c];
        }
    *ch = 0;
    for (int c = 1; c < 3; ++c)
        if (mx[c] - mn[c] > mx[*ch] - mn[*ch]) *ch = c;
    *range = mx[*ch] - mn[*ch];
}

static void rt_vd_median_cut(uint32_t *px, uint32_t n, uint8_t *pal) {
    RtVdBox box[256];
    int nb = 1;
    box[0].lo = 0;
    box[0].hi = n;
    while (nb < 256) {
        int best = -1, bch = 0, brange = 0;
        for (int i = 0; i < nb; ++i) {
            int ch, range;
            if (box[i].hi - box[i].lo < 2) continue;
            rt_vd_box_range(px, box[i], &ch, &range);
            if (range > brange) { best = i; bch = ch; brange = range; }
        }
        if (best < 0) break;
        rt_vd_cmp_ch = bch;
        qsort(px + box[best].lo, box[best].hi - box[best].lo, sizeof(uint32_t), rt_vd_cmp);
        uint32_t mid = box[best].lo + (box[best].hi - box[best].lo) / 2;
        box[nb].lo = mid;
        box[nb].hi = box[best].hi;
        box[best].hi = mid;
        ++nb;
    }
    memset(pal, 0, 256 * 3);
    for (int i = 0; i < nb; ++i) {
        uint64_t s[3] = {0, 0, 0}, cnt = box[i].hi - box[i].lo;
        for (uint32_t j = box[i].lo; j < box[i].hi; ++j)
            for (int c = 0; c < 3; ++c) s[c] += (px[j] >> (16 - 8 * c)) & 255u;
        for (int c = 0; c < 3 && cnt; ++c) pal[i * 3 + c] = (uint8_t)((s[c] + cnt / 2) / cnt);
    }
}

/* Growable byte buffer for the GIF stream. */
typedef struct { uint8_t *p; size_t n, cap; bool bad; } RtVdBuf;

static void rt_vd_put(RtVdBuf *b, const void *src, size_t n) {
    if (b->bad || n == 0) return;
    size_t need = 0;
    if (__builtin_add_overflow(b->n, n, &need)) { b->bad = true; return; }
    if (need > b->cap) {
        size_t cap = b->cap ? b->cap : (size_t)1u << 20;
        while (cap < need) {
            if (cap > SIZE_MAX / 2u) { cap = need; break; }
            cap *= 2u;
        }
        uint8_t *p = (uint8_t *)realloc(b->p, cap);
        if (!p) { b->bad = true; return; }
        b->p = p;
        b->cap = cap;
    }
    memcpy(b->p + b->n, src, n);
    b->n = need;
}

typedef struct { RtVdBuf *out; uint8_t blk[256]; int nblk; uint32_t acc; int nbits; } RtVdBits;

static void rt_vd_bits(RtVdBits *w, uint32_t code, int width) {
    w->acc |= code << w->nbits;
    w->nbits += width;
    while (w->nbits >= 8) {
        w->blk[1 + w->nblk++] = (uint8_t)w->acc;
        w->acc >>= 8;
        w->nbits -= 8;
        if (w->nblk == 255) {
            w->blk[0] = 255;
            rt_vd_put(w->out, w->blk, 256);
            w->nblk = 0;
        }
    }
}

/* LZW dictionary: open-addressing hash of (prefix code << 8 | byte) + 1 -> code. */
#define RT_VD_LZW_HASH 8192u
typedef struct { uint32_t key[RT_VD_LZW_HASH]; uint16_t code[RT_VD_LZW_HASH]; } RtVdDict;

static uint32_t rt_vd_dict_slot(const RtVdDict *d, uint32_t key) {
    uint32_t h = (key * 2654435761u) >> 19;
    while (d->key[h] && d->key[h] != key) h = (h + 1u) & (RT_VD_LZW_HASH - 1u);
    return h;
}

/* GIF LZW (min code size 8) of n >= 1 palette indices, emitted as data sub-blocks (clear right after code 4095,
 * final clear + end-of-information as the widely used encoders do). */
static void rt_vd_lzw(RtVdBuf *out, RtVdDict *d, const uint8_t *idx, size_t n) {
    RtVdBits w;
    memset(&w, 0, sizeof(w));
    w.out = out;
    const uint8_t mcs = 8;
    rt_vd_put(out, &mcs, 1);
    int width = 9;
    uint32_t next = 258;
    memset(d->key, 0, sizeof(d->key));
    rt_vd_bits(&w, 256, width);
    uint32_t cur = idx[0];
    for (size_t i = 1; i < n; ++i) {
        uint32_t key = ((cur << 8) | idx[i]) + 1u, h = rt_vd_dict_slot(d, key);
        if (d->key[h]) { cur = d->code[h]; continue; }
        rt_vd_bits(&w, cur, width);
        d->key[h] = key;
        d->code[h] = (uint16_t)next;
        uint32_t c = next++;
        if (c >= (1u << width)) ++width;
        if (c == 4095u) {
            rt_vd_bits(&w, 256, width);
            memset(d->key, 0, sizeof(d->key));
            width = 9;
            next = 258;
        }
        cur = idx[i];
    }
    rt_vd_bits(&w, cur, width);
    rt_vd_bits(&w, 256, width);
    rt_vd_bits(&w, 257, 9);
    if (w.nbits > 0) rt_vd_bits(&w, 0, 8 - w.nbits);
    if (w.nblk > 0) {
        w.blk[0] = (uint8_t)w.nblk;
        rt_vd_put(out, w.blk, (size_t)w.nblk + 1);
    }
    const uint8_t z = 0;
    rt_vd_put(out, &z, 1);
}

/* 64^3 nearest-palette lookup table. */
static void rt_vd_lut(const uint8_t *pal, uint8_t *lut) {
    for (int r = 0; r < 64; ++r)
        for (int g = 0; g < 64; ++g)
            for (int b = 0; b < 64; ++b) {
                int cr = r * 4 + 2, cg = g * 4 + 2, cb = b * 4 + 2, best = 0, bd = INT32_MAX;
                for (int i = 0; i < 256; ++i) {
                    int dr = cr - pal[i * 3], dg = cg - pal[i * 3 + 1], db = cb - pal[i * 3 + 2];
                    int dd = 3 * dr * dr + 4 * dg * dg + 2 * db * db;
                    if (dd < bd) { bd = dd; best = i; }
                }
                lut[(r << 12) | (g << 6) | b] = (uint8_t)best;
            }
}

static void rt_vd_gif_header(RtVdBuf *b, uint32_t W, uint32_t H, const uint8_t *pal) {
    uint8_t hd[13] = {'G', 'I', 'F', '8', '9', 'a', (uint8_t)W, (uint8_t)(W >> 8), (uint8_t)H, (uint8_t)(H >> 8), 0xF7, 0, 0};
    rt_vd_put(b, hd, 13);
    rt_vd_put(b, pal, 768);
    static const uint8_t loop[19] = {0x21, 0xFF, 0x0B, 'N', 'E', 'T', 'S', 'C', 'A', 'P', 'E', '2', '.', '0', 3, 1, 0, 0, 0};
    rt_vd_put(b, loop, 19);
}

/* Encodes frames rgb [F, H, W, 3] as a looping GIF (delay in 1/100 s). */
static uint8_t *rt_vd_gif_encode(const uint8_t *rgb, uint32_t F, uint32_t H, uint32_t W, uint32_t delay, size_t *len) {
    if (!rgb || !len || F == 0u || H == 0u || W == 0u || H > 65535u || W > 65535u) return NULL;
    size_t frame_px = 0, npx = 0, total_rgb = 0;
    if (__builtin_mul_overflow((size_t)H, (size_t)W, &frame_px) ||
        __builtin_mul_overflow((size_t)F, frame_px, &npx) ||
        __builtin_mul_overflow(npx, (size_t)3u, &total_rgb)) return NULL;
    (void)total_rgb;
    size_t step = npx / 600000u + 1u, ns = npx / step;
    if (ns == 0u || ns > UINT32_MAX || ns > SIZE_MAX / sizeof(uint32_t)) return NULL;
    uint32_t *smp = (uint32_t *)malloc(ns * sizeof(uint32_t));
    uint8_t *lut = (uint8_t *)malloc(1 << 18), *idx = (uint8_t *)malloc(frame_px), pal[768];
    RtVdDict *dict = (RtVdDict *)malloc(sizeof(RtVdDict));
    RtVdBuf b = {NULL, 0, 0, false};
    static const int bayer[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
    if (smp && lut && idx && dict) {
        for (size_t i = 0; i < ns; ++i) {
            const uint8_t *p = rgb + i * step * 3;
            smp[i] = ((uint32_t)p[0] << 16) | ((uint32_t)p[1] << 8) | p[2];
        }
        rt_vd_median_cut(smp, (uint32_t)ns, pal);
        rt_vd_lut(pal, lut);
        rt_vd_gif_header(&b, W, H, pal);
        for (uint32_t f = 0; f < F && !b.bad; ++f) {
            const uint8_t *fr = rgb + (size_t)f * H * W * 3;
            for (uint32_t y = 0; y < H; ++y)
                for (uint32_t x = 0; x < W; ++x) {
                    const uint8_t *p = fr + ((size_t)y * W + x) * 3;
                    int dth = (bayer[(y & 3) * 4 + (x & 3)] - 8) / 2, q[3];
                    for (int c = 0; c < 3; ++c) {
                        int v = p[c] + dth;
                        q[c] = (v < 0 ? 0 : (v > 255 ? 255 : v)) >> 2;
                    }
                    idx[(size_t)y * W + x] = lut[(q[0] << 12) | (q[1] << 6) | q[2]];
                }
            uint8_t gce[8] = {0x21, 0xF9, 4, 0x04, (uint8_t)delay, (uint8_t)(delay >> 8), 0, 0};
            uint8_t id[10] = {0x2C, 0, 0, 0, 0, (uint8_t)W, (uint8_t)(W >> 8), (uint8_t)H, (uint8_t)(H >> 8), 0};
            rt_vd_put(&b, gce, 8);
            rt_vd_put(&b, id, 10);
            rt_vd_lzw(&b, dict, idx, (size_t)H * W);
        }
        const uint8_t trailer = 0x3B;
        rt_vd_put(&b, &trailer, 1);
    }
    bool fail = !smp || !lut || !idx || !dict || b.bad;
    free(smp);
    free(lut);
    free(idx);
    free(dict);
    if (fail) {
        free(b.p);
        return NULL;
    }
    *len = b.n;
    return b.p;
}

/* VD_SAVE_GIF rgb F H W fps path   (looping animated GIF of u8 frames [F, H, W, 3]) */
static int rt_vd_save_gif(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[4];
    RtVdPtr R = {0};
    if (!rt_vd_dims(a + 1, 3, d, 1, 4096) || d[1] > 65535 || d[2] > 65535 || !rt_vd_dims(a + 4, 1, &d[3], 1, 100) ||
        !rt_vd_ptr(st, a[0], false, DT_U8, (uint64_t)d[0] * d[1] * d[2] * 3, &R) || st->cu.is_capturing) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_SAVE_GIF expects rgb(u8 [F, H, W, 3]) F H W fps(1..100) path (outside capture)");
        return -1;
    }
    size_t n = (size_t)d[0] * (size_t)d[1] * (size_t)d[2] * 3, len = 0;
    uint8_t *rgb = rt_vd_download(st, &R, n), *gif = NULL;
    uint32_t delay = (uint32_t)((100 + d[3] / 2) / d[3]);
    if (rgb) gif = rt_vd_gif_encode(rgb, (uint32_t)d[0], (uint32_t)d[1], (uint32_t)d[2], delay ? delay : 1, &len);
    free(rgb);
    const char *code = "ERR_OOM", *msg = "readback or GIF encode failed";
    bool ok = gif && rt_vd_write_file(st, a[5], gif, len, &code, &msg);
    free(gif);
    if (!ok) {
        RT_VD_ERR(code ? code : "ERR_IO", "VD_SAVE_GIF: %s", msg ? msg : "failed");
        return -1;
    }
    return 1;
}

/* Copies frame f of src (scaled down by sc with a box filter) into the strip at (x0, y0). */
static void rt_vd_blit(uint8_t *strip, uint32_t sw, const uint8_t *src, uint32_t f, uint32_t H, uint32_t W, uint32_t sc,
                       uint32_t x0, uint32_t y0) {
    const uint8_t *fr = src + (size_t)f * H * W * 3;
    for (uint32_t y = 0; y < H / sc; ++y)
        for (uint32_t x = 0; x < W / sc; ++x)
            for (int c = 0; c < 3; ++c) {
                uint32_t s = 0;
                for (uint32_t dy = 0; dy < sc; ++dy)
                    for (uint32_t dx = 0; dx < sc; ++dx) s += fr[(((size_t)y * sc + dy) * W + x * sc + dx) * 3 + c];
                strip[(((size_t)y0 + y) * sw + x0 + x) * 3 + c] = (uint8_t)((s + sc * sc / 2) / (sc * sc));
            }
}

/* VD_FILMSTRIP a b F H W n scale path   (n evenly spaced frames; row 1 = a, row 2 = b (or 0); 8-px gaps) */
static int rt_vd_filmstrip(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[5];
    RtVdPtr A = {0}, B = {0};
    bool ok = rt_vd_dims(a + 2, 3, d, 1, 4096) && rt_vd_dims(a + 5, 1, &d[3], 1, 16) && rt_vd_dims(a + 6, 1, &d[4], 1, 4) &&
              d[3] <= d[0] && d[1] % d[4] == 0 && d[2] % d[4] == 0 && !st->cu.is_capturing;
    uint64_t n = ok ? (uint64_t)d[0] * d[1] * d[2] * 3 : 0;
    ok = ok && rt_vd_ptr(st, a[0], false, DT_U8, n, &A) && rt_vd_ptr(st, a[1], true, DT_U8, n, &B);
    if (!ok) {
        RT_VD_ERR("ERR_INVALID_ARG", "VD_FILMSTRIP expects a b|0 F H W n(<=16, <=F) scale(1..4) path");
        return -1;
    }
    uint32_t F = (uint32_t)d[0], H = (uint32_t)d[1], W = (uint32_t)d[2], cnt = (uint32_t)d[3], sc = (uint32_t)d[4];
    uint32_t rows = B.s ? 2u : 1u, fw = W / sc, fh = H / sc, sw = cnt * fw + (cnt + 1) * 8, sh = rows * fh + (rows + 1) * 8;
    uint8_t *ha = rt_vd_download(st, &A, n), *hb = B.s ? rt_vd_download(st, &B, n) : NULL;
    uint8_t *strip = (uint8_t *)malloc((size_t)sw * sh * 3), *png = NULL;
    size_t len = 0;
    if (ha && (hb || !B.s) && strip) {
        memset(strip, 255, (size_t)sw * sh * 3);
        for (uint32_t i = 0; i < cnt; ++i) {
            uint32_t f = cnt > 1 ? (uint32_t)(((uint64_t)i * (F - 1) + (cnt - 1) / 2) / (cnt - 1)) : 0;
            rt_vd_blit(strip, sw, ha, f, H, W, sc, 8 + i * (fw + 8), 8);
            if (hb) rt_vd_blit(strip, sw, hb, f, H, W, sc, 8 + i * (fw + 8), 16 + fh);
        }
        png = rt_vd_png_encode(strip, sw, sh, &len);
    }
    free(ha);
    free(hb);
    free(strip);
    const char *code = "ERR_OOM", *msg = "readback or encode failed";
    ok = png && rt_vd_write_file(st, a[7], png, len, &code, &msg);
    free(png);
    if (!ok) {
        RT_VD_ERR(code ? code : "ERR_IO", "VD_FILMSTRIP: %s", msg ? msg : "failed");
        return -1;
    }
    return 1;
}

static int rt_vd_run_verb(RtState *st, int vi, char **a, char *payload, size_t psz, char *errcode, char *errbuf,
                          size_t errsz);

/* Returns 1 handled OK, -1 handled error, 0 not a VD_ verb. */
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
    if (vi < 0) {
        RT_VD_ERR("ERR_PARSE", "unknown VD verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_VD_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    char **a = toks + 3;
    if (vi == 20) return rt_vd_sched_verb(a, payload, psz, errcode, errbuf, errsz);
    if (!rt_vd_ensure(st, errcode, errbuf, errsz)) return -1;
    /* PROF_ENABLE 1 records every stream-ordered VD_ launch (outside capture) in the runtime's event profiler. */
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

/* Runs verb index vi (table order of rt_cuda_video_dit_try_dispatch). */
static int rt_vd_run_verb(RtState *st, int vi, char **a, char *payload, size_t psz, char *errcode, char *errbuf,
                          size_t errsz) {
    switch (vi) {
        case 0: return 1;
        case 1: return rt_vd_gemm(st, a, errcode, errbuf, errsz);
        case 2: return rt_vd_ln_mod(st, a, errcode, errbuf, errsz);
        case 3: return rt_vd_qknorm_rope(st, a, errcode, errbuf, errsz);
        case 4: return rt_vd_bhsd_to_tok(st, a, errcode, errbuf, errsz);
        case 5: return rt_vd_ew(st, a, errcode, errbuf, errsz);
        case 6: return rt_vd_ew32(st, a, errcode, errbuf, errsz);
        case 7: return rt_vd_patchify(st, a, errcode, errbuf, errsz);
        case 8: return rt_vd_unipc(st, a, errcode, errbuf, errsz);
        case 9: return rt_vd_vae_prep(st, a, errcode, errbuf, errsz);
        case 10: return rt_vd_to_padded(st, a, errcode, errbuf, errsz);
        case 11: return rt_vd_rmsn(st, a, errcode, errbuf, errsz);
        case 12: return rt_vd_conv(st, a, errcode, errbuf, errsz);
        case 13: return rt_vd_upsample(st, a, errcode, errbuf, errsz);
        case 14: return rt_vd_dupup(st, a, errcode, errbuf, errsz);
        case 15: return rt_vd_softmax(st, a, errcode, errbuf, errsz);
        case 16: return rt_vd_unpatch_rgb(st, a, errcode, errbuf, errsz);
        case 17: return rt_vd_wreorder(st, a, errcode, errbuf, errsz);
        case 18: return rt_vd_compare(st, a, payload, psz, errcode, errbuf, errsz);
        case 19: return rt_vd_tproj(st, a, errcode, errbuf, errsz);
        case 21: return rt_vd_rope_table(st, a, errcode, errbuf, errsz);
        case 22: return rt_vd_save_png(st, a, errcode, errbuf, errsz);
        case 23: return rt_vd_save_gif(st, a, errcode, errbuf, errsz);
        case 24: return rt_vd_filmstrip(st, a, errcode, errbuf, errsz);
        default: return rt_vd_wphase(st, a, errcode, errbuf, errsz);
    }
}

#endif /* ALIEN_ML_RT_CUDA_VIDEO_DIT_H */
