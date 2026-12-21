#ifndef ALIEN_ML_RT_CUDA_FLUX_H
#define ALIEN_ML_RT_CUDA_FLUX_H

/* -------------------------------------------------------------------------
 * FLUX.1 rectified-flow MMDiT + AutoencoderKL decoder kernels (Wave 5)
 *
 *   MMDiT: fused gated-residual + LayerNorm + AdaLN-Zero modulation, per-head QK RMSNorm + 3-axis
 *   interleaved RoPE scattered straight into FlashAttention-2's BHSD layout (the text/image concat is a
 *   row offset), BHSD -> token-major attention output (written in place into the single-block
 *   [attn | mlp] concat buffer), strided cuBLASLt GEMMs with bias / GELU-tanh epilogues and per-shape
 *   timed plans, the bf16 Euler step and the timestep / RoPE tables.
 *   VAE decoder: GroupNorm(32) (+SiLU) on NHWC, implicit-GEMM 3x3 / 1x1 convolution (bf16 mma.sync,
 *   4-stage cp.async, no im2col: zero-bordered padded inputs turn every tap into a constant row offset),
 *   nearest 2x upsample, mid-block attention softmax, conv_out fused with the image postprocess to RGB8.
 *   Every eager bf16 rounding of the reference pipeline is reproduced (see the device source).
 *
 * RPC verbs (rt_cuda_flux_try_dispatch). Pointer tokens are "<handle>" or "<handle>+<element offset>",
 * "0" = absent; every access is bounds-checked against its slot.
 *   FX_PREPARE                                         load the module (before CUDA Graph capture)
 *   FX_GEMM ep A lda B ldb bias C ldc M N K wt         C = A x (wt ? B^T : B) (+bias, gelu-tanh); ep none|bias|gelu_bias
 *   FX_LN_MOD x ldx y ldy gate shift scale out ldo T D eps
 *                                                      x = bf16(x + bf16(gate*y)); out = bf16(bf16(LN(x)*bf16(1+scale))+shift)
 *   FX_QKNORM_ROPE qkv ld qw kw cos sin Q K V T H S s0 eps
 *   FX_BHSD_TO_TOK O out ldo H S
 *   FX_ATTN_TOK Q K V out ldo H S scale                D=128 FlashAttention-2 BHSD [H,S,128] -> strided token-major [S, ldo]
 *   FX_EW op a b y n bcast                             op 0 silu, 1 add (b broadcast every bcast), 2 copy
 *   FX_EULER lat v n sigma sigma_next
 *   FX_UNPACK lat out h w cp scale shift              packed latents -> padded NHWC, z = x / scale + shift
 *   FX_GN x out gamma beta P W C pad silu eps
 *   FX_CONV in wt bias res out H W Cin Cout taps
 *   FX_UPSAMPLE in out H W C
 *   FX_SOFTMAX s p rows cols scale
 *   FX_CONV_OUT in wt bias rgb img H W C
 *   FX_WREORDER src dst Cout Cin taps Cpad
 *   FX_COMPARE a b n                                   -> "n= rel_l2= cos= mean_abs= max_abs= psnr255= *_eN=" (sync)
 *   FX_TPROJ out sigma | FX_ROPE_TABLE cos sin n_txt hp wp | FX_SAVE_PNG rgb H W path   (synchronous)
 * Launch verbs are stream-ordered and CUDA-Graph capturable once their module, scratch and GEMM plans
 * are warm (run the pipeline once eagerly before CGRAPH_BEGIN).
 *
 * Pure-Alien PTX overlay (rt_cuda_flux_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_flux*.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80..sm_103a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_flux_ptx.h"
#endif

#define RT_FLX_ERR(code, ...) do { snprintf(errcode, 64, "%s", (code)); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)

enum {
    RT_FLX_LN_MOD, RT_FLX_QKNORM_ROPE, RT_FLX_QKNORM_ROPE_INPLACE, RT_FLX_BHSD_TO_TOK, RT_FLX_EW, RT_FLX_EULER,
    RT_FLX_UNPACK, RT_FLX_GN_STATS, RT_FLX_GN_FINALIZE, RT_FLX_GN_APPLY, RT_FLX_CONV, RT_FLX_CONV64, RT_FLX_UPSAMPLE,
    RT_FLX_SOFTMAX, RT_FLX_CONV_OUT, RT_FLX_WREORDER, RT_FLX_COMPARE, RT_FLX_PAD_ZERO, RT_FLX_NFN
};

#define RT_FLX_PLANS 160
#define RT_FLX_CONV_SMEM (4 * 16384)
#define RT_FLX_ATTN_BM128_SMEM (5 * 16384)
#define RT_FLX_ATTN_BM64_SMEM (4 * 16384)


typedef struct {
    uint64_t used;
    int m, n, k, ep, wt, cdt;
    int64_t lda, ldb, ldc;
    RtLtOp op;
    RtLtLayout la, lb, lc;
    RtLtAlgo algo;
    size_t ws;
} RtFlxPlan;

typedef struct {
    CUmodule mod;
    CUmodule attn_mod;
    CUfunction fn[RT_FLX_NFN];
    CUfunction attn_fn_bm128;
    CUfunction attn_fn_bm64;
    RtFlxPlan plans[RT_FLX_PLANS];
    uint64_t clock;
    CUdeviceptr scratch; /* GroupNorm partials + stats, parity partials */
    size_t scratch_bytes;
} RtFlxState;

/* A device pointer token: "<handle>" or "<handle>+<element offset>"; "0" = absent. */
typedef struct {
    RtSlot *s;
    uint64_t h, off;
} RtFlxPtr;

static CUdeviceptr rt_flx_dev(const RtFlxPtr *p) {
    return p->s ? p->s->dev_ptr + (CUdeviceptr)(p->off * rt_dtype_size(p->s->dtype)) : 0;
}

/* Resolves a pointer token, checking the dtype (dt < 0: any float/u8) and that `need` elements fit. */
static bool rt_flx_ptr(RtState *st, const char *tok, bool optional, int dt, uint64_t need, RtFlxPtr *p) {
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

static bool rt_flx_dims(char **a, int n, int64_t *out, int64_t lo, int64_t hi) {
    for (int i = 0; i < n; ++i) {
        int64_t v = 0;
        if (!rt_parse_i64(a[i], &v) || v < lo || v > hi) return false;
        out[i] = v;
    }
    return true;
}

static bool rt_flx_float(const char *s, double *out) {
    char *end = NULL;
    *out = strtod(s, &end);
    return end && end != s && *end == '\0' && isfinite(*out);
}

/* Records the slots a captured launch uses so CGRAPH_RUN can refuse replays over freed handles. */
static bool rt_flx_capture(RtState *st, const RtFlxPtr *ps, int n, char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[16];
    int c = 0;
    for (int i = 0; i < n && c < 16; ++i)
        if (ps[i].s) hs[c++] = ps[i].h;
    return rt_cuda_flash_capture_slots(st, hs, c, errcode, errbuf, errsz);
}

static void rt_flx_teardown(void *vst) {
    RtState *st = (RtState *)vst;
    RtFlxState *fx = (RtFlxState *)st->cu.flux;
    if (!fx) return;
    struct RtCublasLt *lt = st->cublaslt;
    for (int i = 0; i < RT_FLX_PLANS && lt; ++i) {
        RtFlxPlan *p = &fx->plans[i];
        if (p->lc) lt->layout_destroy(p->lc);
        if (p->lb) lt->layout_destroy(p->lb);
        if (p->la) lt->layout_destroy(p->la);
        if (p->op) lt->op_destroy(p->op);
    }
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    bool cu_ok = st->cu.loaded && !st->poisoned && !cap_blocked;
    if (cu_ok && fx->scratch && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(fx->scratch);
    if (fx->attn_mod) {
        if (cu_ok && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(fx->attn_mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)fx->attn_mod);
    }
    if (fx->mod) {
        if (cu_ok && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(fx->mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)fx->mod);
    }
    free(fx);
    st->cu.flux = NULL;
    st->cu.flux_teardown = NULL;
}

static bool rt_flx_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.flux && ((RtFlxState *)st->cu.flux)->mod && st->cublaslt) return true;
    if (!rt_l3_supported(st)) {
        RT_FLX_ERR("ERR_UNSUPPORTED", "FX kernels require an sm_80+ NVIDIA CUDA device");
        return false;
    }
    if (st->cu.is_capturing) {
        RT_FLX_ERR("ERR_CAPTURE", "run FX_PREPARE before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)rt_flx_teardown;
    RT_FLX_ERR("ERR_NO_CUDA", "FX kernels built without generated PTX overlay");
    return false;
#else
    static const char *const names[RT_FLX_NFN] = {
        "fx_ln_mod", "fx_qknorm_rope", "fx_qknorm_rope_inplace", "fx_bhsd_to_tok", "fx_ew", "fx_euler", "fx_unpack",
        "fx_gn_stats", "fx_gn_finalize", "fx_gn_apply", "fx_conv_igemm", "fx_conv_igemm_bk64", "fx_upsample2x",
        "fx_softmax_rows", "fx_conv_out_rgb", "fx_wreorder", "fx_compare", "fx_pad_zero"};
    RtFlxState *fx = (RtFlxState *)calloc(1, sizeof(*fx));
    if (!fx) {
        RT_FLX_ERR("ERR_OOM", "could not allocate FX state");
        return false;
    }
    CUresult r = st->cu.cuModuleLoadDataEx(&fx->mod, RT_FLUX_PTX, 0, NULL, NULL);
    for (int i = 0; r == CUDA_SUCCESS && i < RT_FLX_NFN; ++i) r = st->cu.cuModuleGetFunction(&fx->fn[i], fx->mod, names[i]);
    if (r != CUDA_SUCCESS) {
        if (fx->mod) st->cu.cuModuleUnload(fx->mod);
        free(fx);
        RT_FLX_ERR("ERR_CUDA", "loading the FX PTX module failed: %d", r);
        return false;
    }
    typedef CUresult (*RtFlxSetAttr)(CUfunction, int, int);
    RtFlxSetAttr set_attr = NULL;
    if (st->cu.dl_handle) {
        void *sym = dlsym(st->cu.dl_handle, "cuFuncSetAttribute");
        memcpy(&set_attr, &sym, sizeof(set_attr));
    }
    /* 8 = MAX_DYNAMIC_SHARED_SIZE_BYTES (4-stage 64 KiB conv pipeline), 9 = PREFERRED_SHARED_MEMORY_CARVEOUT. */
    if (!set_attr || set_attr(fx->fn[RT_FLX_CONV], 8, RT_FLX_CONV_SMEM) != CUDA_SUCCESS ||
        set_attr(fx->fn[RT_FLX_CONV64], 8, RT_FLX_CONV_SMEM) != CUDA_SUCCESS) {
        st->cu.cuModuleUnload(fx->mod);
        free(fx);
        RT_FLX_ERR("ERR_UNSUPPORTED", "the FX conv kernel needs a 64 KiB dynamic shared memory opt-in");
        return false;
    }
    (void)set_attr(fx->fn[RT_FLX_CONV], 9, 100);
    (void)set_attr(fx->fn[RT_FLX_CONV64], 9, 100);
    r = st->cu.cuModuleLoadDataEx(&fx->attn_mod, RT_FLUX_ATTN_PTX, 0, NULL, NULL);
    if (r == CUDA_SUCCESS) r = st->cu.cuModuleGetFunction(&fx->attn_fn_bm128, fx->attn_mod, "fx_flash_fwd_tok_bm128_d128");
    if (r == CUDA_SUCCESS) r = st->cu.cuModuleGetFunction(&fx->attn_fn_bm64, fx->attn_mod, "fx_flash_fwd_tok_bm64_d128");
    if (r != CUDA_SUCCESS ||
        set_attr(fx->attn_fn_bm128, 8, RT_FLX_ATTN_BM128_SMEM) != CUDA_SUCCESS ||
        set_attr(fx->attn_fn_bm64, 8, RT_FLX_ATTN_BM64_SMEM) != CUDA_SUCCESS) {
        if (fx->attn_mod) st->cu.cuModuleUnload(fx->attn_mod);
        st->cu.cuModuleUnload(fx->mod);
        free(fx);
        RT_FLX_ERR("ERR_CUDA", "loading the FX D=128 FlashAttention PTX module failed: %d", r);
        return false;
    }
    (void)set_attr(fx->attn_fn_bm128, 9, 100);
    (void)set_attr(fx->attn_fn_bm64, 9, 100);
    st->cu.flux = fx;
    st->cu.flux_teardown = rt_flx_teardown;
    if (!st->cublaslt && !rt_cublaslt_init(st, errbuf, errsz)) {
        rt_flx_teardown(st);
        strcpy(errcode, "ERR_CUDA");
        return false;
    }
    /* Pre-create the auxiliary stream and warm its dedicated cuBLASLt workspace before any capture. */
    if (!rt_cu_aux_ensure(st, errcode, errbuf, errsz)) {
        rt_flx_teardown(st);
        return false;
    }
    {
        CUstream saved = st->cu.stream;
        st->cu.stream = st->cu.aux_stream;
        RtLtStreamWs *aux_ws = rt_lt_stream_ws(st, errcode, errbuf, errsz);
        st->cu.stream = saved;
        if (!aux_ws) {
            rt_flx_teardown(st);
            return false;
        }
    }
    return true;
#endif
}

static int rt_flx_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, unsigned smem, void **params,
                        char *errcode, char *errbuf, size_t errsz) {
    RtFlxState *fx = (RtFlxState *)st->cu.flux;
    CUresult r = st->cu.cuLaunchKernel(fx->fn[fn], gx, gy, 1u, bx, 1u, 1u, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_FLX_ERR("ERR_CUDA", "FX kernel %d launch failed: %d", fn, r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static unsigned rt_flx_blocks(uint64_t threads, unsigned per) {
    return (unsigned)((threads + per - 1u) / per);
}

/* Grows the shared scratch (outside capture only). */
static bool rt_flx_scratch(RtState *st, size_t bytes, char *errcode, char *errbuf, size_t errsz) {
    RtFlxState *fx = (RtFlxState *)st->cu.flux;
    if (fx->scratch_bytes >= bytes) return true;
    if (st->cu.is_capturing) {
        RT_FLX_ERR("ERR_CAPTURE", "FX scratch is cold (%zu bytes); run the shape once before CUDA Graph capture", bytes);
        return false;
    }
    size_t cap = bytes < ((size_t)1 << 20) ? ((size_t)1 << 20) : bytes;
    CUdeviceptr p = 0;
    if (st->cu.cuMemAlloc_v2(&p, cap) != CUDA_SUCCESS) {
        RT_FLX_ERR("ERR_OOM", "FX scratch allocation of %zu bytes failed", cap);
        return false;
    }
    if (fx->scratch) {
        (void)rt_cuda_sync(st);
        st->cu.cuMemFree_v2(fx->scratch);
    }
    fx->scratch = p;
    fx->scratch_bytes = cap;
    st->cuda_allocs++;
    return true;
}

/* ---------------------------------------------------------------------------------------------------------------
 * FX_GEMM ep A lda B ldb bias C ldc M N K wt
 *   C[M,N] (ldc) = A[M,K] (lda) x op(B) (+ bias[N], gelu-tanh) with wt=1: B is a [N,K] weight (ldb), wt=0: B is a
 *   [K,N] matrix (ldb). A/B bf16, C bf16 or f32, f32 accumulation. ep: none | bias | gelu_bias.
 * ------------------------------------------------------------------------------------------------------------- */
static RtFlxPlan *rt_flx_plan_find(RtFlxState *fx, const RtFlxPlan *key) {
    for (int i = 0; i < RT_FLX_PLANS; ++i) {
        RtFlxPlan *p = &fx->plans[i];
        if (p->used && p->m == key->m && p->n == key->n && p->k == key->k && p->ep == key->ep && p->wt == key->wt &&
            p->cdt == key->cdt && p->lda == key->lda && p->ldb == key->ldb && p->ldc == key->ldc)
            return p;
    }
    return NULL;
}

static cublasStatus_t rt_flx_matmul(RtState *st, RtLtStreamWs *sw, const RtFlxPlan *p, const RtLtAlgo *algo, size_t ws,
                                   CUdeviceptr a, CUdeviceptr b, CUdeviceptr c) {
    struct RtCublasLt *lt = st->cublaslt;
    const float alpha = 1.0f, beta = 0.0f;
    return lt->matmul(lt->handle, p->op, &alpha, (const void *)(uintptr_t)b, p->la, (const void *)(uintptr_t)a, p->lb,
                      &beta, (void *)(uintptr_t)c, p->lc, (void *)(uintptr_t)c, p->lc, algo,
                      (void *)(uintptr_t)sw->workspace, ws, st->cu.stream);
}

/* Times one candidate (5 back-to-back runs after 2 warm runs); INFINITY on any failure. */
static float rt_flx_time_algo(RtState *st, RtLtStreamWs *sw, const RtFlxPlan *p, const RtLtHeuristic *h,
                             CUdeviceptr a, CUdeviceptr b, CUdeviceptr c) {
    CudaApi *cu = &st->cu;
    float ms = INFINITY;
    for (int i = 0; i < 2; ++i)
        if (rt_flx_matmul(st, sw, p, &h->algo, h->workspace_size, a, b, c) != CUBLAS_STATUS_SUCCESS) return INFINITY;
    if (cu->cuEventRecord(cu->ev_start, cu->stream) != CUDA_SUCCESS) return INFINITY;
    for (int i = 0; i < 5; ++i)
        if (rt_flx_matmul(st, sw, p, &h->algo, h->workspace_size, a, b, c) != CUBLAS_STATUS_SUCCESS) return INFINITY;
    if (cu->cuEventRecord(cu->ev_stop, cu->stream) != CUDA_SUCCESS || cu->cuEventSynchronize(cu->ev_stop) != CUDA_SUCCESS ||
        cu->cuEventElapsedTime(&ms, cu->ev_start, cu->ev_stop) != CUDA_SUCCESS) return INFINITY;
    return ms;
}

static bool rt_flx_plan_make(RtState *st, RtLtStreamWs *sw, RtFlxPlan *key, CUdeviceptr a, CUdeviceptr b, CUdeviceptr c,
                            CUdeviceptr bias, char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    RtFlxState *fx = (RtFlxState *)st->cu.flux;
    int32_t ta = key->wt ? CUBLAS_OP_T : CUBLAS_OP_N, tb = CUBLAS_OP_N;
    uint32_t ep = key->ep == 0 ? RT_LT_NONE : (key->ep == 1 ? RT_LT_BIAS : RT_LT_GELU_BIAS);
    cudaDataType_t cdt = key->cdt == DT_F32 ? CUDA_R_32F : CUDA_R_16BF;
    void *bp = (void *)(uintptr_t)bias;
    cublasStatus_t s = lt->op_create(&key->op, CUBLAS_COMPUTE_32F, CUDA_R_32F);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(key->op, RT_LT_DESC_TRANSA, &ta, sizeof(ta));
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(key->op, RT_LT_DESC_TRANSB, &tb, sizeof(tb));
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(key->op, RT_LT_DESC_EPILOGUE, &ep, sizeof(ep));
    if (s == CUBLAS_STATUS_SUCCESS && bias) s = lt->op_set(key->op, RT_LT_DESC_BIAS_POINTER, &bp, sizeof(bp));
    if (s == CUBLAS_STATUS_SUCCESS)
        s = lt->layout_create(&key->la, CUDA_R_16BF, key->wt ? (uint64_t)key->k : (uint64_t)key->n,
                              key->wt ? (uint64_t)key->n : (uint64_t)key->k, key->ldb);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->layout_create(&key->lb, CUDA_R_16BF, (uint64_t)key->k, (uint64_t)key->m, key->lda);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->layout_create(&key->lc, cdt, (uint64_t)key->n, (uint64_t)key->m, key->ldc);
    RtLtHeuristic cand[48];
    int count = 0;
    RtLtPreference pref = rt_gemm_fp32_reduction() ? lt->pref : (lt->pref16 ? lt->pref16 : lt->pref);
    if (s == CUBLAS_STATUS_SUCCESS)
        s = lt->heuristic(lt->handle, key->op, key->la, key->lb, key->lc, key->lc, pref, 48, cand, &count);
    int best = -1;
    float best_ms = INFINITY;
    bool tune = !st->cu.is_capturing && st->cu.has_batch_events && (double)key->m * key->n * key->k >= 1.0e8;
    /* Unbiased forward + reverse timing passes cancel monotonic power/thermal clock drift. */
    float score[48];
    for (int i = 0; i < count; ++i) score[i] = INFINITY;
    if (tune && s == CUBLAS_STATUS_SUCCESS) {
        if (st->cu.aux_forked && st->cu.cuStreamSynchronize) {
            if (st->cu.aux_saved_stream) (void)st->cu.cuStreamSynchronize(st->cu.aux_saved_stream);
            if (st->cu.aux_stream) (void)st->cu.cuStreamSynchronize(st->cu.aux_stream);
        }
        for (int i = 0; i < count; ++i) {
            if (cand[i].state != CUBLAS_STATUS_SUCCESS || cand[i].workspace_size > RT_LT_WORKSPACE_BYTES) continue;
            for (int w = 0; w < 16; ++w)
                (void)rt_flx_matmul(st, sw, key, &cand[i].algo, cand[i].workspace_size, a, b, c);
            (void)st->cu.cuStreamSynchronize(st->cu.stream);
            break;
        }
        for (int i = 0; i < count; ++i) {
            if (cand[i].state != CUBLAS_STATUS_SUCCESS || cand[i].workspace_size > RT_LT_WORKSPACE_BYTES) continue;
            score[i] = rt_flx_time_algo(st, sw, key, &cand[i], a, b, c);
        }
        for (int i = count - 1; i >= 0; --i) {
            if (!isfinite(score[i])) continue;
            float r = rt_flx_time_algo(st, sw, key, &cand[i], a, b, c);
            score[i] = isfinite(r) ? (score[i] + r) : INFINITY;
        }
    }
    for (int i = 0; s == CUBLAS_STATUS_SUCCESS && i < count; ++i) {
        if (cand[i].state != CUBLAS_STATUS_SUCCESS || cand[i].workspace_size > RT_LT_WORKSPACE_BYTES) continue;
        if (!tune) { best = i; break; }
        if (best < 0 || score[i] < best_ms) { best = i; best_ms = score[i]; }
    }
    if (best < 0) {
        if (key->lc) lt->layout_destroy(key->lc);
        if (key->lb) lt->layout_destroy(key->lb);
        if (key->la) lt->layout_destroy(key->la);
        if (key->op) lt->op_destroy(key->op);
        RT_FLX_ERR("ERR_UNSUPPORTED", "no cuBLASLt plan for FX_GEMM %dx%dx%d ep %d (status %d)", key->m, key->n, key->k,
                  key->ep, s);
        return false;
    }
    key->algo = cand[best].algo;
    key->ws = cand[best].workspace_size;
    RtFlxPlan *slot = &fx->plans[0];
    for (int i = 0; i < RT_FLX_PLANS; ++i) {
        if (!fx->plans[i].used) { slot = &fx->plans[i]; break; }
        if (fx->plans[i].used < slot->used) slot = &fx->plans[i];
    }
    if (slot->used) {
        if (slot->lc) lt->layout_destroy(slot->lc);
        if (slot->lb) lt->layout_destroy(slot->lb);
        if (slot->la) lt->layout_destroy(slot->la);
        if (slot->op) lt->op_destroy(slot->op);
    }
    key->used = ++fx->clock;
    *slot = *key;
    return true;
}

static int rt_flx_gemm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtFlxState *fx = (RtFlxState *)st->cu.flux;
    RtFlxPlan key;
    memset(&key, 0, sizeof(key));
    key.ep = strcmp(a[0], "none") == 0 ? 0 : strcmp(a[0], "bias") == 0 ? 1 : strcmp(a[0], "gelu_bias") == 0 ? 2 : -1;
    int64_t d[7];
    if (key.ep < 0 || !rt_flx_dims(a + 7, 1, &d[0], 1, INT32_MAX) || !rt_flx_dims(a + 8, 4, &d[1], 0, INT32_MAX) ||
        !rt_flx_dims(a + 2, 1, &key.lda, 1, INT32_MAX) || !rt_flx_dims(a + 4, 1, &key.ldb, 1, INT32_MAX) ||
        d[1] < 1 || d[2] < 1 || d[3] < 1 || (d[4] != 0 && d[4] != 1)) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_GEMM expects ep(none|bias|gelu_bias) A lda B ldb bias C ldc M N K wt");
        return -1;
    }
    key.ldc = d[0];
    key.m = (int)d[1];
    key.n = (int)d[2];
    key.k = (int)d[3];
    key.wt = (int)d[4];
    RtFlxPtr A, B, Bi, C;
    uint64_t needa = 0, needb = 0, needc = 0;
    bool ov = __builtin_mul_overflow((uint64_t)(key.m - 1), (uint64_t)key.lda, &needa) ||
              __builtin_add_overflow(needa, (uint64_t)key.k, &needa) ||
              __builtin_mul_overflow((uint64_t)((key.wt ? key.n : key.k) - 1), (uint64_t)key.ldb, &needb) ||
              __builtin_add_overflow(needb, (uint64_t)(key.wt ? key.k : key.n), &needb) ||
              __builtin_mul_overflow((uint64_t)(key.m - 1), (uint64_t)key.ldc, &needc) ||
              __builtin_add_overflow(needc, (uint64_t)key.n, &needc);
    bool ok = !ov && key.lda >= key.k && key.ldc >= key.n && key.ldb >= (key.wt ? key.k : key.n) &&
              rt_flx_ptr(st, a[1], false, DT_BF16, needa, &A) &&
              rt_flx_ptr(st, a[3], false, DT_BF16, needb, &B) &&
              rt_flx_ptr(st, a[5], key.ep == 0, DT_BF16, (uint64_t)key.n, &Bi) &&
              rt_flx_ptr(st, a[6], false, -1, needc, &C) &&
              (C.s->dtype == DT_BF16 || (C.s->dtype == DT_F32 && key.ep == 0)) && C.s != A.s && C.s != B.s &&
              (!Bi.s || C.s != Bi.s) && (key.ep == 0) == (Bi.s == NULL);
    if (!ok) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_GEMM: pointer, dtype, bounds or alias error (C must be a distinct slot)");
        return -1;
    }
    key.cdt = (int)C.s->dtype;
    CUdeviceptr pa = rt_flx_dev(&A), pb = rt_flx_dev(&B), pc = rt_flx_dev(&C), pbias = rt_flx_dev(&Bi);
    if ((pa | pb | pc | pbias) & 15u) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_GEMM operands must be 16-byte aligned");
        return -1;
    }
    RtLtStreamWs *sw = rt_lt_stream_ws(st, errcode, errbuf, errsz);
    if (!sw) return -1;
    RtFlxPlan *p = rt_flx_plan_find(fx, &key);
    if (!p) {
        if (st->cu.is_capturing) {
            RT_FLX_ERR("ERR_CAPTURE", "FX_GEMM shape %dx%dx%d is cold; run it before CUDA Graph capture", key.m, key.n, key.k);
            return -1;
        }
        if (!rt_flx_plan_make(st, sw, &key, pa, pb, pc, pbias, errcode, errbuf, errsz)) return -1;
        p = rt_flx_plan_find(fx, &key);
    }
    p->used = ++fx->clock;
    RtFlxPtr all[4] = {A, B, Bi, C};
    if (!rt_flx_capture(st, all, 4, errcode, errbuf, errsz)) return -1;
    struct RtCublasLt *lt = st->cublaslt;
    void *bp = (void *)(uintptr_t)pbias;
    cublasStatus_t s = pbias ? lt->op_set(p->op, RT_LT_DESC_BIAS_POINTER, &bp, sizeof(bp)) : CUBLAS_STATUS_SUCCESS;
    if (s == CUBLAS_STATUS_SUCCESS) s = rt_flx_matmul(st, sw, p, &p->algo, p->ws, pa, pb, pc);
    if (s != CUBLAS_STATUS_SUCCESS) {
        RT_FLX_ERR("ERR_CUDA", "FX_GEMM cublasLtMatmul failed: %d", s);
        return -1;
    }
    st->cublas_calls++;
    return 1;
}

/* FX_LN_MOD x ldx y ldy gate shift scale out ldo T D eps */
static int rt_flx_ln_mod(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t ld[3], td[2];
    double eps = 0.0;
    if (!rt_flx_dims(a + 1, 1, &ld[0], 1, INT32_MAX) || !rt_flx_dims(a + 3, 1, &ld[1], 0, INT32_MAX) ||
        !rt_flx_dims(a + 8, 1, &ld[2], 0, INT32_MAX) || !rt_flx_dims(a + 9, 2, td, 1, 1 << 24) || td[1] > 4096 ||
        (td[1] & 7) || !rt_flx_float(a[11], &eps) || eps < 0.0 || !isfinite((float)eps)) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_LN_MOD expects x ldx y ldy gate shift scale out ldo T D(<=4096, %%8) eps");
        return -1;
    }
    uint64_t T = (uint64_t)td[0], D = (uint64_t)td[1];
    RtFlxPtr X, Y, G, Sh, Sc, O;
    bool ok = ld[0] >= td[1] && rt_flx_ptr(st, a[0], false, DT_BF16, (T - 1) * (uint64_t)ld[0] + D, &X) &&
              rt_flx_ptr(st, a[2], true, DT_BF16, T ? (T - 1) * (uint64_t)ld[1] + D : 0, &Y) &&
              rt_flx_ptr(st, a[4], true, DT_BF16, D, &G) && rt_flx_ptr(st, a[5], true, DT_BF16, D, &Sh) &&
              rt_flx_ptr(st, a[6], true, DT_BF16, D, &Sc) &&
              rt_flx_ptr(st, a[7], true, DT_BF16, T ? (T - 1) * (uint64_t)ld[2] + D : 0, &O) &&
              (Y.s == NULL) == (G.s == NULL) && (Sh.s == NULL) == (Sc.s == NULL) && (Sh.s == NULL) == (O.s == NULL) &&
              (Y.s || Sh.s) && (!Y.s || (ld[1] >= td[1] && (Y.s != X.s || Y.off == X.off))) &&
              (!G.s || (X.s != G.s && X.s != Sh.s && X.s != Sc.s)) &&
              (!O.s || (ld[2] >= td[1] && O.s != X.s && O.s != Y.s && O.s != G.s && O.s != Sh.s && O.s != Sc.s));
    if (!ok) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_LN_MOD: pointer, dtype, bounds or alias error");
        return -1;
    }
    CUdeviceptr px = rt_flx_dev(&X), py = rt_flx_dev(&Y), pg = rt_flx_dev(&G), psh = rt_flx_dev(&Sh), psc = rt_flx_dev(&Sc),
                po = rt_flx_dev(&O);
    uint32_t ux = (uint32_t)ld[0], uy = (uint32_t)ld[1], uo = (uint32_t)ld[2], uD = (uint32_t)D;
    float fe = (float)eps;
    if (((px | py | pg | psh | psc | po) & 15u) || ((ux | uy | uo) & 7u)) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_LN_MOD rows must be 16-byte aligned");
        return -1;
    }
    RtFlxPtr all[6] = {X, Y, G, Sh, Sc, O};
    if (!rt_flx_capture(st, all, 6, errcode, errbuf, errsz)) return -1;
    void *params[] = {&px, &ux, &py, &uy, &pg, &psh, &psc, &po, &uo, &uD, &fe};
    return rt_flx_launch(st, RT_FLX_LN_MOD, (unsigned)T, 1u, 128u, 0u, params, errcode, errbuf, errsz);
}

/* FX_QKNORM_ROPE_INPLACE qkv ld qw kw cos sin T H S s0 eps  (in-place Q+K norm+RoPE, V untouched) */
static int rt_flx_qknorm_rope_inplace(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[5];
    double eps = 0.0;
    if (!rt_flx_dims(a + 1, 1, &d[0], 1, INT32_MAX) || !rt_flx_dims(a + 6, 4, &d[1], 0, 1 << 22) || d[1] < 1 ||
        d[1] > 65535 || d[2] < 1 || d[2] > 256 || d[3] < 1 || d[1] + d[4] > d[3] || !rt_flx_float(a[10], &eps) ||
        eps < 0.0 || !isfinite((float)eps) || d[0] < 2 * 128 * d[2] || (d[0] & 7)) {
        RT_FLX_ERR("ERR_INVALID_ARG",
                   "FX_QKNORM_ROPE_INPLACE expects qkv ld(%%8) qw kw cos sin T(<=65535) H S s0 eps (s0 + T <= S)");
        return -1;
    }
    uint64_t T = (uint64_t)d[1], H = (uint64_t)d[2], S = (uint64_t)d[3];
    RtFlxPtr P[5];
    bool ok = rt_flx_ptr(st, a[0], false, DT_BF16, (T - 1) * (uint64_t)d[0] + 2 * H * 128, &P[0]) &&
              rt_flx_ptr(st, a[2], false, DT_BF16, 128, &P[1]) && rt_flx_ptr(st, a[3], false, DT_BF16, 128, &P[2]) &&
              rt_flx_ptr(st, a[4], false, DT_F32, S * 128, &P[3]) && rt_flx_ptr(st, a[5], false, DT_F32, S * 128, &P[4]);
    if (!ok || P[0].s == P[1].s || P[0].s == P[2].s || P[0].s == P[3].s || P[0].s == P[4].s) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_QKNORM_ROPE_INPLACE: pointer, dtype, bounds or alias error");
        return -1;
    }
    CUdeviceptr p[5];
    for (int i = 0; i < 5; ++i) p[i] = rt_flx_dev(&P[i]);
    if ((p[0] | p[1] | p[2] | p[3] | p[4]) & 15u) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_QKNORM_ROPE_INPLACE requires 16-byte aligned operands");
        return -1;
    }
    uint32_t uld = (uint32_t)d[0], uT = (uint32_t)T, uH = (uint32_t)H, us0 = (uint32_t)d[4];
    float fe = (float)eps;
    if (!rt_flx_capture(st, P, 5, errcode, errbuf, errsz)) return -1;
    void *params[] = {&p[0], &uld, &p[1], &p[2], &p[3], &p[4], &uT, &uH, &us0, &fe};
    return rt_flx_launch(st, RT_FLX_QKNORM_ROPE_INPLACE, rt_flx_blocks(2 * H, 16u), (unsigned)T, 256u, 0u, params,
                         errcode, errbuf, errsz);
}

/* FX_QKNORM_ROPE qkv ld qw kw cos sin Q K V T H S s0 eps */
static int rt_flx_qknorm_rope(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[5];
    double eps = 0.0;
    if (!rt_flx_dims(a + 1, 1, &d[0], 1, INT32_MAX) || !rt_flx_dims(a + 9, 4, &d[1], 0, 1 << 22) || d[1] < 1 ||
        d[2] < 1 || d[2] > 256 || d[3] < 1 || d[1] + d[4] > d[3] || !rt_flx_float(a[13], &eps) || eps < 0.0 ||
        !isfinite((float)eps) || d[0] < 3 * 128 * d[2] || (d[0] & 3)) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_QKNORM_ROPE expects qkv ld qw kw cos sin Q K V T H S s0 eps (s0 + T <= S)");
        return -1;
    }
    uint64_t T = (uint64_t)d[1], H = (uint64_t)d[2], S = (uint64_t)d[3];
    RtFlxPtr P[9];
    bool ok = rt_flx_ptr(st, a[0], false, DT_BF16, (T - 1) * (uint64_t)d[0] + 3 * H * 128, &P[0]) &&
              rt_flx_ptr(st, a[2], false, DT_BF16, 128, &P[1]) && rt_flx_ptr(st, a[3], false, DT_BF16, 128, &P[2]) &&
              rt_flx_ptr(st, a[4], false, DT_F32, S * 128, &P[3]) && rt_flx_ptr(st, a[5], false, DT_F32, S * 128, &P[4]);
    for (int i = 6; ok && i < 9; ++i) ok = rt_flx_ptr(st, a[i], false, DT_BF16, H * S * 128, &P[i - 1]);
    if (!ok || P[5].s == P[6].s || P[5].s == P[7].s || P[6].s == P[7].s) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_QKNORM_ROPE: pointer, dtype, bounds or alias error");
        return -1;
    }
    for (int i = 5; i < 8; ++i) {
        for (int j = 0; j < 5; ++j) {
            if (P[i].s == P[j].s) {
                RT_FLX_ERR("ERR_INVALID_ARG", "FX_QKNORM_ROPE: outputs must not alias inputs");
                return -1;
            }
        }
    }
    CUdeviceptr p[8];
    for (int i = 0; i < 8; ++i) p[i] = rt_flx_dev(&P[i]);
    if (((p[0] | p[1] | p[2] | p[5] | p[6] | p[7]) & 7u) || ((p[3] | p[4]) & 15u)) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_QKNORM_ROPE requires 8-byte aligned bf16 and 16-byte aligned cos/sin operands");
        return -1;
    }
    uint32_t uld = (uint32_t)d[0], uT = (uint32_t)T, uH = (uint32_t)H, uS = (uint32_t)S, us0 = (uint32_t)d[4];
    float fe = (float)eps;
    if (!rt_flx_capture(st, P, 8, errcode, errbuf, errsz)) return -1;
    void *params[] = {&p[0], &uld, &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &uT, &uH, &uS, &us0, &fe};
    return rt_flx_launch(st, RT_FLX_QKNORM_ROPE, rt_flx_blocks(T * 3 * H, 8u), 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* FX_BHSD_TO_TOK O out ldo H S */
static int rt_flx_bhsd_to_tok(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[3];
    RtFlxPtr O, Out;
    uint64_t hs = 0, need_o = 0, need_out = 0, chunks = 0;
    if (!rt_flx_dims(a + 2, 3, d, 1, INT32_MAX) || (d[0] & 7) || d[0] < 128 * d[1] ||
        __builtin_mul_overflow((uint64_t)d[1], (uint64_t)d[2], &hs) ||
        __builtin_mul_overflow(hs, 128u, &need_o) ||
        __builtin_mul_overflow(hs, 16u, &chunks) ||
        __builtin_mul_overflow((uint64_t)(d[2] - 1), (uint64_t)d[0], &need_out) ||
        __builtin_add_overflow(need_out, 128u * (uint64_t)d[1], &need_out) ||
        ((chunks + 255u) / 256u) > 0x7fffffffu ||
        !rt_flx_ptr(st, a[0], false, DT_BF16, need_o, &O) ||
        !rt_flx_ptr(st, a[1], false, DT_BF16, need_out, &Out) || O.s == Out.s ||
        ((rt_flx_dev(&O) | rt_flx_dev(&Out)) & 15u)) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_BHSD_TO_TOK expects O out ldo H S (aligned, distinct)");
        return -1;
    }
    CUdeviceptr po = rt_flx_dev(&O), pt = rt_flx_dev(&Out);
    uint32_t uld = (uint32_t)d[0], uH = (uint32_t)d[1], uS = (uint32_t)d[2];
    RtFlxPtr all[2] = {O, Out};
    if (!rt_flx_capture(st, all, 2, errcode, errbuf, errsz)) return -1;
    void *params[] = {&po, &pt, &uld, &uH, &uS};
    return rt_flx_launch(st, RT_FLX_BHSD_TO_TOK, rt_flx_blocks((uint64_t)d[1] * d[2] * 16, 256u), 1u, 256u, 0u, params,
                        errcode, errbuf, errsz);
}

/* FX_EW op a b y n bcast   (op 0 silu, 1 add, 2 copy; n and bcast multiples of 8) */
static int rt_flx_ew(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[3];
    RtFlxPtr A, B, Y;
    bool ok = rt_flx_dims(a, 1, &d[0], 0, 2) && rt_flx_dims(a + 4, 2, &d[1], 0, INT64_MAX / 4) && d[1] > 0 &&
              !(d[1] & 7) && !(d[2] & 7) && rt_flx_ptr(st, a[1], false, DT_BF16, (uint64_t)d[1], &A) &&
              rt_flx_ptr(st, a[2], d[0] != 1, DT_BF16, d[2] ? (uint64_t)d[2] : (uint64_t)d[1], &B) &&
              rt_flx_ptr(st, a[3], false, DT_BF16, (uint64_t)d[1], &Y) && (d[0] != 1 || B.s) &&
              (Y.s != A.s || Y.off == A.off) &&
              (!B.s || (d[2] == 0 ? (Y.s != B.s || Y.off == B.off) : Y.s != B.s)) &&
              !((rt_flx_dev(&A) | rt_flx_dev(&B) | rt_flx_dev(&Y)) & 15u);
    if (!ok) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_EW expects op(0 silu|1 add|2 copy) a b y n bcast (n, bcast %% 8 == 0)");
        return -1;
    }
    CUdeviceptr pa = rt_flx_dev(&A), pb = rt_flx_dev(&B), py = rt_flx_dev(&Y);
    uint32_t op = (uint32_t)d[0];
    uint64_t n8 = (uint64_t)d[1] / 8, bc = (uint64_t)d[2];
    RtFlxPtr all[3] = {A, B, Y};
    if (!rt_flx_capture(st, all, 3, errcode, errbuf, errsz)) return -1;
    void *params[] = {&op, &pa, &pb, &py, &n8, &bc};
    return rt_flx_launch(st, RT_FLX_EW, rt_flx_blocks(n8, 256u), 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* FX_EULER lat v n sigma sigma_next   (lat = bf16(lat + bf16((f32(next) - f32(sigma)) * v))) */
static int rt_flx_euler(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t n = 0;
    double s0 = 0.0, s1 = 0.0;
    RtFlxPtr L, V;
    if (!rt_flx_dims(a + 2, 1, &n, 8, INT64_MAX / 4) || (n & 7) || !rt_flx_float(a[3], &s0) || !rt_flx_float(a[4], &s1) ||
        !rt_flx_ptr(st, a[0], false, DT_BF16, (uint64_t)n, &L) || !rt_flx_ptr(st, a[1], false, DT_BF16, (uint64_t)n, &V) ||
        L.s == V.s || ((rt_flx_dev(&L) | rt_flx_dev(&V)) & 15u)) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_EULER expects lat v n sigma sigma_next");
        return -1;
    }
    CUdeviceptr pl = rt_flx_dev(&L), pv = rt_flx_dev(&V);
    uint64_t n8 = (uint64_t)n / 8;
    float dt = (float)s1 - (float)s0;
    RtFlxPtr all[2] = {L, V};
    if (!rt_flx_capture(st, all, 2, errcode, errbuf, errsz)) return -1;
    void *params[] = {&pl, &pv, &n8, &dt};
    return rt_flx_launch(st, RT_FLX_EULER, rt_flx_blocks(n8, 256u), 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* FX_UNPACK lat out h w cp scale shift   (h, w = latent height/width, even) */
static int rt_flx_unpack(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[3];
    double sc = 0.0, sh = 0.0;
    RtFlxPtr L, O;
    if (!rt_flx_dims(a + 2, 3, d, 2, 1 << 14) || (d[0] & 1) || (d[1] & 1) || d[2] < 16 || !rt_flx_float(a[5], &sc) ||
        sc == 0.0 || !rt_flx_float(a[6], &sh) ||
        !rt_flx_ptr(st, a[0], false, DT_BF16, (uint64_t)d[0] * d[1] * 4, &L) ||
        !rt_flx_ptr(st, a[1], false, DT_BF16, (uint64_t)(d[0] + 2) * (d[1] + 2) * d[2], &O) || L.s == O.s) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_UNPACK expects lat out h w cp(>=16) scale shift");
        return -1;
    }
    CUdeviceptr pl = rt_flx_dev(&L), po = rt_flx_dev(&O);
    uint32_t uh = (uint32_t)d[0], uw = (uint32_t)d[1], ucp = (uint32_t)d[2];
    float inv = 1.0f / (float)sc, fsh = (float)sh;
    RtFlxPtr all[2] = {L, O};
    if (!rt_flx_capture(st, all, 2, errcode, errbuf, errsz)) return -1;
    void *params[] = {&pl, &po, &uh, &uw, &ucp, &inv, &fsh};
    return rt_flx_launch(st, RT_FLX_UNPACK, rt_flx_blocks((uint64_t)uh * uw * 16, 256u), 1u, 256u, 0u, params, errcode,
                        errbuf, errsz);
}

/* Zeroes the border + slack rows of the padded [(H+2)(W+2)+8, C] buffer at po. */
static int rt_flx_pad_zero(RtState *st, CUdeviceptr po, uint32_t H, uint32_t W, uint32_t C, char *errcode, char *errbuf,
                           size_t errsz) {
    void *params[] = {&po, &H, &W, &C};
    uint64_t n = (2ull * (W + 2u) + 2ull * H + 8u) * (C / 8u);
    return rt_flx_launch(st, RT_FLX_PAD_ZERO, rt_flx_blocks(n, 256u), 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* FX_GN x out gamma beta P W C pad silu eps   (32 groups; x plain [P, C]; out plain or zero-bordered padded) */
static int rt_flx_gn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[5] = {0, 0, 0, 0, 0};
    double eps = 0.0;
    RtFlxPtr X, O, G, B;
    bool ok = rt_flx_dims(a + 4, 3, d, 1, 1 << 26) && rt_flx_dims(a + 7, 2, &d[3], 0, 1) && rt_flx_float(a[9], &eps) &&
              eps >= 0.0 && isfinite((float)eps) && d[2] >= 32 && d[2] <= 2048 && (d[2] & 31) == 0 && (256 % (d[2] / 8)) == 0 &&
              d[0] % d[1] == 0;
    uint64_t P = ok ? (uint64_t)d[0] : 0, C = ok ? (uint64_t)d[2] : 0, Wd = ok ? (uint64_t)d[1] : 1;
    uint64_t rows = ok ? (d[3] ? (P / Wd + 2) * (Wd + 2) + 8 : P) : 0;
    ok = ok && rt_flx_ptr(st, a[0], false, DT_BF16, P * C, &X) && rt_flx_ptr(st, a[1], false, DT_BF16, rows * C, &O) &&
         rt_flx_ptr(st, a[2], false, DT_BF16, C, &G) && rt_flx_ptr(st, a[3], false, DT_BF16, C, &B) &&
         X.s != O.s && O.s != G.s && O.s != B.s &&
         !((rt_flx_dev(&X) | rt_flx_dev(&O) | rt_flx_dev(&G) | rt_flx_dev(&B)) & 15u);
    if (!ok) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_GN expects x out gamma beta P W C(32..2048) pad(0|1) silu(0|1) eps");
        return -1;
    }
    uint32_t rpb = (uint32_t)(16384 / C), nblk = (uint32_t)((P + rpb - 1) / rpb);
    if (!rt_flx_scratch(st, ((size_t)nblk * 96 + 256) * sizeof(float), errcode, errbuf, errsz)) return -1;
    RtFlxState *fx = (RtFlxState *)st->cu.flux;
    CUdeviceptr px = rt_flx_dev(&X), po = rt_flx_dev(&O), pg = rt_flx_dev(&G), pb = rt_flx_dev(&B);
    CUdeviceptr part = fx->scratch, stats = fx->scratch + (CUdeviceptr)nblk * 96 * sizeof(float);
    uint32_t uP = (uint32_t)P, uC = (uint32_t)C, uW = (uint32_t)Wd, upad = (uint32_t)d[3], usilu = (uint32_t)d[4];
    float fe = (float)eps;
    RtFlxPtr all[4] = {X, O, G, B};
    if (!rt_flx_capture(st, all, 4, errcode, errbuf, errsz)) return -1;
    void *p1[] = {&px, &uP, &uC, &rpb, &part};
    void *p2[] = {&part, &nblk, &stats, &fe};
    void *p3[] = {&px, &uP, &uW, &uC, &stats, &pg, &pb, &po, &upad, &usilu};
    if (rt_flx_launch(st, RT_FLX_GN_STATS, nblk, 1u, 256u, 0u, p1, errcode, errbuf, errsz) < 0 ||
        rt_flx_launch(st, RT_FLX_GN_FINALIZE, 32u, 1u, 256u, 0u, p2, errcode, errbuf, errsz) < 0 ||
        (upad && rt_flx_pad_zero(st, po, (uint32_t)(P / Wd), uW, uC, errcode, errbuf, errsz) < 0)) return -1;
    return rt_flx_launch(st, RT_FLX_GN_APPLY, rt_flx_blocks(P * (C / 8), 256u), 1u, 256u, 0u, p3, errcode, errbuf, errsz);
}

/* FX_CONV in wt bias res out H W Cin Cout taps   (taps 9: in padded [(H+2)(W+2)+8, Cin]; taps 1: in plain [H*W, Cin]) */
static int rt_flx_conv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[5];
    RtFlxPtr I, Wt, Bi, R, O;
    bool ok = rt_flx_dims(a + 5, 5, d, 1, 1 << 20) && (d[4] == 9 || d[4] == 1) && (d[2] & 31) == 0 && (d[3] & 7) == 0;
    uint64_t H = ok ? (uint64_t)d[0] : 0, Wd = ok ? (uint64_t)d[1] : 0, Cin = ok ? (uint64_t)d[2] : 0;
    uint64_t Cout = ok ? (uint64_t)d[3] : 0, taps = ok ? (uint64_t)d[4] : 0;
    uint64_t in_rows = taps == 9 ? (H + 2) * (Wd + 2) + 8 : H * Wd;
    uint64_t pitch64 = taps == 9 ? Wd + 2 : Wd;
    uint64_t mv64 = H * pitch64;
    /* CUDA grid.y hardware ceiling is 65535 blocks of 128 output pixels (Mv <= 8,388,480). */
    ok = ok && mv64 > 0 && mv64 < UINT32_MAX && ((mv64 + 127u) / 128u) <= 65535u &&
         rt_flx_ptr(st, a[0], false, DT_BF16, in_rows * Cin, &I) &&
         rt_flx_ptr(st, a[1], false, DT_BF16, Cout * taps * Cin, &Wt) && rt_flx_ptr(st, a[2], false, DT_BF16, Cout, &Bi) &&
         rt_flx_ptr(st, a[3], true, DT_BF16, H * Wd * Cout, &R) && rt_flx_ptr(st, a[4], false, DT_BF16, H * Wd * Cout, &O) &&
         O.s != I.s && O.s != Wt.s && O.s != Bi.s && (!R.s || R.s != O.s || R.off == O.off) &&
         !((rt_flx_dev(&I) | rt_flx_dev(&Wt) | rt_flx_dev(&Bi) | rt_flx_dev(&R) | rt_flx_dev(&O)) & 15u);
    if (!ok) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_CONV expects in wt bias res out H W Cin(%%32) Cout(%%8) taps(9|1)");
        return -1;
    }
    CUdeviceptr pi = rt_flx_dev(&I), pw = rt_flx_dev(&Wt), pb = rt_flx_dev(&Bi), pr = rt_flx_dev(&R), po = rt_flx_dev(&O);
    uint32_t pitch = (uint32_t)(taps == 9 ? Wd + 2 : Wd), Mv = (uint32_t)(H * pitch);
    uint32_t uW = (uint32_t)Wd, uCin = (uint32_t)Cin, uCout = (uint32_t)Cout, ut = (uint32_t)taps;
    RtFlxPtr all[5] = {I, Wt, Bi, R, O};
    if (!rt_flx_capture(st, all, 5, errcode, errbuf, errsz)) return -1;
    void *params[] = {&pi, &pw, &pb, &pr, &po, &Mv, &pitch, &uW, &uCin, &uCout, &ut};
    int conv_fn = ((Cin & 63u) == 0u) ? RT_FLX_CONV64 : RT_FLX_CONV;
    return rt_flx_launch(st, conv_fn, rt_flx_blocks(Cout, 128u), rt_flx_blocks(Mv, 128u), 128u, RT_FLX_CONV_SMEM, params,
                        errcode, errbuf, errsz);
}

/* FX_UPSAMPLE in out H W C   (plain [H*W, C] -> padded [(2H+2)(2W+2)+8, C] interior) */
static int rt_flx_upsample(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[3];
    RtFlxPtr I, O;
    if (!rt_flx_dims(a + 2, 3, d, 1, 1 << 16) || (d[2] & 7) ||
        !rt_flx_ptr(st, a[0], false, DT_BF16, (uint64_t)d[0] * d[1] * d[2], &I) ||
        !rt_flx_ptr(st, a[1], false, DT_BF16, ((uint64_t)(2 * d[0] + 2) * (2 * d[1] + 2) + 8) * d[2], &O) || I.s == O.s ||
        ((rt_flx_dev(&I) | rt_flx_dev(&O)) & 15u)) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_UPSAMPLE expects in out H W C(%%8)");
        return -1;
    }
    CUdeviceptr pi = rt_flx_dev(&I), po = rt_flx_dev(&O);
    uint32_t uH = (uint32_t)d[0], uW = (uint32_t)d[1], uC = (uint32_t)d[2];
    RtFlxPtr all[2] = {I, O};
    if (!rt_flx_capture(st, all, 2, errcode, errbuf, errsz)) return -1;
    void *params[] = {&pi, &po, &uH, &uW, &uC};
    if (rt_flx_pad_zero(st, po, 2u * uH, 2u * uW, uC, errcode, errbuf, errsz) < 0) return -1;
    return rt_flx_launch(st, RT_FLX_UPSAMPLE, rt_flx_blocks((uint64_t)d[0] * d[1] * 4 * (d[2] / 8), 256u), 1u, 256u, 0u,
                        params, errcode, errbuf, errsz);
}

/* FX_SOFTMAX s p rows cols scale   (f32 scores -> bf16 probabilities) */
static int rt_flx_softmax(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[2];
    double sc = 0.0;
    RtFlxPtr S, P;
    if (!rt_flx_dims(a + 2, 2, d, 1, 1 << 24) || (d[1] & 3) || !rt_flx_float(a[4], &sc) || !(sc > 0.0) ||
        !isfinite((float)sc) || !((float)sc > 0.0f) || !isfinite((float)sc * 1.4426950408889634f) ||
        !rt_flx_ptr(st, a[0], false, DT_F32, (uint64_t)d[0] * d[1], &S) ||
        !rt_flx_ptr(st, a[1], false, DT_BF16, (uint64_t)d[0] * d[1], &P) || ((rt_flx_dev(&S) | rt_flx_dev(&P)) & 15u)) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_SOFTMAX expects s(f32) p(bf16) rows cols(%%4) scale(>0)");
        return -1;
    }
    CUdeviceptr ps = rt_flx_dev(&S), pp = rt_flx_dev(&P);
    uint32_t uc = (uint32_t)d[1];
    float fs = (float)sc;
    RtFlxPtr all[2] = {S, P};
    if (!rt_flx_capture(st, all, 2, errcode, errbuf, errsz)) return -1;
    void *params[] = {&ps, &pp, &uc, &fs};
    return rt_flx_launch(st, RT_FLX_SOFTMAX, (unsigned)d[0], 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* FX_CONV_OUT in wt bias rgb img H W C   (in padded [(H+2)(W+2), C]; wt [3, 9, C]; rgb u8 [H*W*3]; img f32 | 0) */
static int rt_flx_conv_out(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[3];
    RtFlxPtr I, Wt, Bi, Rg, Im;
    bool ok = rt_flx_dims(a + 5, 3, d, 1, 1 << 16) && d[2] <= 256 && (d[2] & 7) == 0;
    uint64_t HW = ok ? (uint64_t)d[0] * d[1] : 0;
    ok = ok && rt_flx_ptr(st, a[0], false, DT_BF16, (uint64_t)(d[0] + 2) * (d[1] + 2) * d[2], &I) &&
         rt_flx_ptr(st, a[1], false, DT_BF16, 27 * (uint64_t)d[2], &Wt) && rt_flx_ptr(st, a[2], false, DT_BF16, 3, &Bi) &&
         rt_flx_ptr(st, a[3], false, DT_U8, HW * 3, &Rg) && rt_flx_ptr(st, a[4], true, DT_F32, HW * 3, &Im) &&
         Rg.s != I.s && Rg.s != Wt.s && Rg.s != Bi.s && (!Im.s || (Im.s != Rg.s && Im.s != I.s && Im.s != Wt.s && Im.s != Bi.s)) &&
         !((rt_flx_dev(&I)) & 15u);
    if (!ok) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_CONV_OUT expects in wt bias rgb(u8) img(f32|0) H W C(<=256, %%8)");
        return -1;
    }
    CUdeviceptr pi = rt_flx_dev(&I), pw = rt_flx_dev(&Wt), pb = rt_flx_dev(&Bi), pr = rt_flx_dev(&Rg), pm = rt_flx_dev(&Im);
    uint32_t uH = (uint32_t)d[0], uW = (uint32_t)d[1], uC = (uint32_t)d[2];
    RtFlxPtr all[5] = {I, Wt, Bi, Rg, Im};
    if (!rt_flx_capture(st, all, 5, errcode, errbuf, errsz)) return -1;
    void *params[] = {&pi, &pw, &pb, &pr, &pm, &uH, &uW, &uC};
    return rt_flx_launch(st, RT_FLX_CONV_OUT, rt_flx_blocks(HW, 32u), 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* FX_WREORDER src dst Cout Cin taps Cpad   ([Cout, Cin, taps] -> [Cout, taps, Cpad], zero padding) */
static int rt_flx_wreorder(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[4];
    RtFlxPtr S, D;
    if (!rt_flx_dims(a + 2, 4, d, 1, 1 << 16) || d[3] < d[1] ||
        !rt_flx_ptr(st, a[0], false, DT_BF16, (uint64_t)d[0] * d[1] * d[2], &S) ||
        !rt_flx_ptr(st, a[1], false, DT_BF16, (uint64_t)d[0] * d[2] * d[3], &D) || S.s == D.s) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_WREORDER expects src dst Cout Cin taps Cpad(>=Cin)");
        return -1;
    }
    CUdeviceptr ps = rt_flx_dev(&S), pd = rt_flx_dev(&D);
    uint32_t u[4] = {(uint32_t)d[0], (uint32_t)d[1], (uint32_t)d[2], (uint32_t)d[3]};
    void *params[] = {&ps, &pd, &u[0], &u[1], &u[2], &u[3]};
    return rt_flx_launch(st, RT_FLX_WREORDER, rt_flx_blocks((uint64_t)d[0] * d[2] * d[3], 256u), 1u, 256u, 0u, params,
                        errcode, errbuf, errsz);
}

static uint32_t rt_flx_dtcode(RtDtype dt) { return dt == DT_F32 ? 0u : (dt == DT_BF16 ? 1u : 2u); }

/* FX_COMPARE a b n -> rel_l2, cosine, mean/max abs diff and PSNR (peak 255) as key=value, plus integer-scaled
 * copies (*_e9 / psnr255_e6) for clients without float parsing (synchronous, outside capture). */
static int rt_flx_compare(RtState *st, char **a, char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    int64_t n = 0;
    RtFlxPtr A, B;
    if (!rt_flx_dims(a + 2, 1, &n, 1, INT64_MAX / 8) || !rt_flx_ptr(st, a[0], false, -1, (uint64_t)n, &A) ||
        !rt_flx_ptr(st, a[1], false, -1, (uint64_t)n, &B) || st->cu.is_capturing) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_COMPARE expects a b n (f32|bf16|u8, outside capture)");
        return -1;
    }
    const uint32_t nb = 512;
    if (!rt_flx_scratch(st, nb * 6 * sizeof(double), errcode, errbuf, errsz)) return -1;
    RtFlxState *fx = (RtFlxState *)st->cu.flux;
    CUdeviceptr pa = rt_flx_dev(&A), pb = rt_flx_dev(&B), part = fx->scratch;
    uint32_t da = rt_flx_dtcode(A.s->dtype), db = rt_flx_dtcode(B.s->dtype);
    uint64_t un = (uint64_t)n;
    void *params[] = {&pa, &da, &pb, &db, &un, &part};
    if (rt_flx_launch(st, RT_FLX_COMPARE, nb, 1u, 256u, 0u, params, errcode, errbuf, errsz) < 0) return -1;
    double host[512 * 6], acc[6] = {0, 0, 0, 0, 0, 0};
    if (st->cu.cuMemcpyDtoHAsync_v2(host, part, sizeof(host), st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuStreamSynchronize(st->cu.stream) != CUDA_SUCCESS) {
        RT_FLX_ERR("ERR_CUDA", "FX_COMPARE readback failed");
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

static float rt_flx_bf16_round(float x) {
    uint32_t u;
    memcpy(&u, &x, 4);
    u = (u + 0x7fffu + ((u >> 16) & 1u)) & 0xffff0000u;
    memcpy(&x, &u, 4);
    return x;
}

static bool rt_flx_upload_sync(RtState *st, CUdeviceptr dst, const void *src, size_t bytes) {
    return st->cu.cuMemcpyHtoDAsync_v2(dst, src, bytes, st->cu.stream) == CUDA_SUCCESS &&
           st->cu.cuStreamSynchronize(st->cu.stream) == CUDA_SUCCESS;
}

/* FX_TPROJ out sigma: the 256-wide timestep sinusoid of the pipeline's bf16 timestep chain
 * t = bf16(bf16(bf16(f32(sigma) * 1000) * (1/1000)) * 1000), flip_sin_to_cos, rounded to bf16 (synchronous). */
static int rt_flx_tproj(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    double sg = 0.0;
    RtFlxPtr O;
    if (!rt_flx_float(a[1], &sg) || !rt_flx_ptr(st, a[0], false, DT_BF16, 256, &O) || st->cu.is_capturing) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_TPROJ expects out(bf16 >= 256) sigma (outside capture)");
        return -1;
    }
    volatile float t0 = (float)sg * 1000.0f;
    volatile float t1 = rt_flx_bf16_round(t0) * (1.0f / 1000.0f);
    float t = rt_flx_bf16_round(rt_flx_bf16_round(t1) * 1000.0f);
    uint16_t out[256];
    for (int i = 0; i < 128; ++i) {
        volatile float ex = (float)(-9.210340371976184 * (double)(float)i);
        volatile float ex2 = ex / 128.0f;
        float f = (float)exp((double)ex2);
        volatile float arg = t * f;
        float c = rt_flx_bf16_round((float)cos((double)arg)), s = rt_flx_bf16_round((float)sin((double)arg));
        uint32_t uc, us;
        memcpy(&uc, &c, 4);
        memcpy(&us, &s, 4);
        out[i] = (uint16_t)(uc >> 16);
        out[128 + i] = (uint16_t)(us >> 16);
    }
    if (!rt_flx_upload_sync(st, rt_flx_dev(&O), out, sizeof(out))) {
        RT_FLX_ERR("ERR_CUDA", "FX_TPROJ upload failed");
        return -1;
    }
    return 1;
}

/* FX_ROPE_TABLE cos sin n_txt hp wp: [n_txt + hp*wp, 128] f32 tables, axes (16, 56, 56), theta 10000, ids
 * (0, 0, 0) for text and (0, row, col) for image tokens, f64 math rounded once (synchronous). */
static int rt_flx_rope_table(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[3];
    RtFlxPtr C, S;
    if (!rt_flx_dims(a + 2, 3, d, 0, 1 << 14) || d[1] < 1 || d[2] < 1 || st->cu.is_capturing) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_ROPE_TABLE expects cos sin n_txt hp wp (outside capture)");
        return -1;
    }
    uint64_t n = (uint64_t)(d[0] + d[1] * d[2]);
    if (!rt_flx_ptr(st, a[0], false, DT_F32, n * 128, &C) || !rt_flx_ptr(st, a[1], false, DT_F32, n * 128, &S)) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_ROPE_TABLE: tables must be f32[(n_txt + hp*wp) * 128]");
        return -1;
    }
    float *hc = (float *)malloc(n * 128 * sizeof(float)), *hs = (float *)malloc(n * 128 * sizeof(float));
    static const int axes[3] = {16, 56, 56};
    for (uint64_t p = 0; hc && hs && p < n; ++p) {
        double pos[3] = {0.0, 0.0, 0.0};
        if (p >= (uint64_t)d[0]) {
            pos[1] = (double)((p - (uint64_t)d[0]) / (uint64_t)d[2]);
            pos[2] = (double)((p - (uint64_t)d[0]) % (uint64_t)d[2]);
        }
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
    bool ok = hc && hs && rt_flx_upload_sync(st, rt_flx_dev(&C), hc, n * 128 * sizeof(float)) &&
              rt_flx_upload_sync(st, rt_flx_dev(&S), hs, n * 128 * sizeof(float));
    free(hc);
    free(hs);
    if (!ok) {
        RT_FLX_ERR("ERR_CUDA", "FX_ROPE_TABLE allocation or upload failed");
        return -1;
    }
    return 1;
}

/* PNG (8-bit RGB, zlib stored blocks) */
static uint32_t rt_flx_crc(uint32_t crc, const uint8_t *p, size_t n) {
    return rt_ieee_crc32_update(crc, p, n);
}

static void rt_flx_be32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v >> 24); p[1] = (uint8_t)(v >> 16); p[2] = (uint8_t)(v >> 8); p[3] = (uint8_t)v;
}

/* Builds the PNG image of rgb [h, w, 3] into a malloc'ed buffer (*len bytes). */
static uint8_t *rt_flx_png_encode(const uint8_t *rgb, uint32_t w, uint32_t h, size_t *len) {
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
    rt_flx_be32(q, 13); memcpy(q + 4, "IHDR", 4);
    rt_flx_be32(q + 8, w); rt_flx_be32(q + 12, h);
    q[16] = 8; q[17] = 2; q[18] = 0; q[19] = 0; q[20] = 0;
    rt_flx_be32(q + 21, rt_flx_crc(0, q + 4, 17)); q += 25;
    rt_flx_be32(q, (uint32_t)zlen); memcpy(q + 4, "IDAT", 4);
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
            uint8_t b = x == 0 ? 0 : rgb[y * (size_t)w * 3u + x - 1u];
            if (++x == row) { x = 0; ++y; }
            *zp++ = b;
            s1 = (s1 + b) % 65521u;
            s2 = (s2 + s1) % 65521u;
        }
    }
    rt_flx_be32(zp, (s2 << 16) | s1);
    rt_flx_be32(q + 8 + zlen, rt_flx_crc(0, q + 4, zlen + 4));
    q += 12 + zlen;
    rt_flx_be32(q, 0); memcpy(q + 4, "IEND", 4); rt_flx_be32(q + 8, rt_flx_crc(0, q + 4, 4));
    *len = total;
    return png;
}

/* FX_SAVE_PNG rgb H W path   (synchronous readback; path confined by rt_path_guard.h) */
static int rt_flx_save_png(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[2];
    RtFlxPtr R;
    if (!rt_flx_dims(a + 1, 2, d, 1, 1 << 15) || !rt_flx_ptr(st, a[0], false, DT_U8, (uint64_t)d[0] * d[1] * 3, &R) ||
        st->cu.is_capturing) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_SAVE_PNG expects rgb(u8) H W path (outside capture)");
        return -1;
    }
    size_t n = (size_t)d[0] * (size_t)d[1] * 3, len = 0;
    uint8_t *rgb = (uint8_t *)malloc(n), *png = NULL;
    bool ok = rgb && st->cu.cuMemcpyDtoHAsync_v2(rgb, rt_flx_dev(&R), n, st->cu.stream) == CUDA_SUCCESS &&
              st->cu.cuStreamSynchronize(st->cu.stream) == CUDA_SUCCESS;
    if (ok) png = rt_flx_png_encode(rgb, (uint32_t)d[1], (uint32_t)d[0], &len);
    free(rgb);
    if (!png) {
        RT_FLX_ERR("ERR_CUDA", "FX_SAVE_PNG readback or encode failed");
        return -1;
    }
    RtPathRef ref;
    const char *code = NULL, *msg = NULL;
    char tmp[NAME_MAX + 1];
    ok = rt_pg_resolve(st, a[3], true, &ref, &code, &msg);
    if (ok) {
        int fd = rt_pg_create_tmp(&ref, (unsigned long long)rt_fast_now_ns(), tmp, sizeof(tmp));
        size_t off = 0;
        while (fd >= 0 && off < len) {
            ssize_t w = write(fd, png + off, len - off);
            if (w < 0 && errno == EINTR) continue;
            if (w <= 0) break;
            off += (size_t)w;
        }
        bool wrote = fd >= 0 && off == len && fsync(fd) == 0;
        if (fd >= 0) close(fd);
        if (fd >= 0 && !wrote) unlinkat(ref.dirfd, tmp, 0);
        code = "ERR_IO";
        msg = fd < 0 ? "cannot create the PNG temp file" : "PNG write failed";
        ok = wrote && rt_pg_commit_tmp(&ref, tmp, &msg);
        rt_pg_release(&ref);
    }
    free(png);
    if (!ok) {
        RT_FLX_ERR(code ? code : "ERR_IO", "FX_SAVE_PNG: %s", msg ? msg : "failed");
        return -1;
    }
    return 1;
}

/* Shared D=128 FlashAttention-2 launcher for BHSD (ldqkv==128) or strided QKV (ldqkv>128). */
static int rt_flx_attn_launch(RtState *st, CUdeviceptr pq, CUdeviceptr pk, CUdeviceptr pv, CUdeviceptr po,
                              uint32_t uldo, uint32_t uldqkv, uint32_t uH, uint32_t uS, float fsc,
                              char *errcode, char *errbuf, size_t errsz) {
    void *params[] = {&pq, &pk, &pv, &po, &uldo, &uldqkv, &uS, &fsc};
    RtFlxState *fx = (RtFlxState *)st->cu.flux;
    bool use_bm128 = (uS > 2048u);
    CUfunction fn = use_bm128 ? fx->attn_fn_bm128 : fx->attn_fn_bm64;
    unsigned gx = use_bm128 ? ((uS + 127u) / 128u) : ((uS + 63u) / 64u);
    unsigned smem = use_bm128 ? RT_FLX_ATTN_BM128_SMEM : RT_FLX_ATTN_BM64_SMEM;
    CUresult r = st->cu.cuLaunchKernel(fn, gx, (unsigned)uH, 1u, 128u, 1u, 1u, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_FLX_ERR("ERR_CUDA", "FX_ATTN launch failed: %d", (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* FX_ATTN_TOK Q K V out ldo H S scale  (BHSD Q/K/V [H,S,128] -> strided token-major out [S, ldo]) */
static int rt_flx_attn_tok(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[3];
    double sc = 0.0;
    RtFlxPtr Q, K, V, Out;
    uint64_t hs = 0, need_qkv = 0, need_out = 0;
    if (!rt_flx_dims(a + 4, 3, d, 1, 16777215) || d[1] > 256 || (d[0] & 7) || d[0] < 128 * d[1] ||
        !rt_flx_float(a[7], &sc) || !isfinite(sc) || !(sc > 0.0) ||
        !isfinite((float)sc) || !((float)sc > 0.0f) || !isfinite((float)sc * 1.4426950408889634f) ||
        __builtin_mul_overflow((uint64_t)d[1], (uint64_t)d[2], &hs) ||
        __builtin_mul_overflow(hs, 128u, &need_qkv) ||
        __builtin_mul_overflow((uint64_t)(d[2] - 1), (uint64_t)d[0], &need_out) ||
        __builtin_add_overflow(need_out, 128u * (uint64_t)d[1], &need_out) ||
        !rt_flx_ptr(st, a[0], false, DT_BF16, need_qkv, &Q) ||
        !rt_flx_ptr(st, a[1], false, DT_BF16, need_qkv, &K) ||
        !rt_flx_ptr(st, a[2], false, DT_BF16, need_qkv, &V) ||
        !rt_flx_ptr(st, a[3], false, DT_BF16, need_out, &Out) ||
        Out.s == Q.s || Out.s == K.s || Out.s == V.s ||
        ((rt_flx_dev(&Q) | rt_flx_dev(&K) | rt_flx_dev(&V)) & 15u) || (rt_flx_dev(&Out) & 3u)) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_ATTN_TOK expects Q K V out ldo(>=128*H,%%8) H(<=256) S scale(>0) (aligned, distinct)");
        return -1;
    }
    RtFlxPtr all[4] = {Q, K, V, Out};
    if (!rt_flx_capture(st, all, 4, errcode, errbuf, errsz)) return -1;
    return rt_flx_attn_launch(st, rt_flx_dev(&Q), rt_flx_dev(&K), rt_flx_dev(&V), rt_flx_dev(&Out),
                              (uint32_t)d[0], 128u, (uint32_t)d[1], (uint32_t)d[2], (float)sc, errcode, errbuf, errsz);
}

/* FX_ATTN_QKV QKV ldqkv out ldo H S scale  (strided [S, ldqkv] packed Q|K|V -> token-major out [S, ldo]) */
static int rt_flx_attn_qkv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t ldqkv = 0, d[3];
    double sc = 0.0;
    RtFlxPtr QKV, Out;
    uint64_t hd3 = 0, need_qkv = 0, need_out = 0;
    if (!rt_flx_dims(a + 1, 1, &ldqkv, 1, INT32_MAX) || !rt_flx_dims(a + 3, 3, d, 1, 16777215) ||
        d[1] > 256 || (ldqkv & 7) || ldqkv < 3 * 128 * d[1] || (d[0] & 7) || d[0] < 128 * d[1] ||
        !rt_flx_float(a[6], &sc) || !isfinite(sc) || !(sc > 0.0) ||
        !isfinite((float)sc) || !((float)sc > 0.0f) || !isfinite((float)sc * 1.4426950408889634f) ||
        __builtin_mul_overflow((uint64_t)d[1], 384u, &hd3) ||
        __builtin_mul_overflow((uint64_t)(d[2] - 1), (uint64_t)ldqkv, &need_qkv) ||
        __builtin_add_overflow(need_qkv, hd3, &need_qkv) ||
        __builtin_mul_overflow((uint64_t)(d[2] - 1), (uint64_t)d[0], &need_out) ||
        __builtin_add_overflow(need_out, 128u * (uint64_t)d[1], &need_out) ||
        !rt_flx_ptr(st, a[0], false, DT_BF16, need_qkv, &QKV) ||
        !rt_flx_ptr(st, a[2], false, DT_BF16, need_out, &Out) ||
        Out.s == QKV.s || (rt_flx_dev(&QKV) & 15u) || (rt_flx_dev(&Out) & 3u)) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_ATTN_QKV expects QKV ldqkv(>=384*H,%%8) out ldo(>=128*H,%%8) H(<=256) S scale(>0)");
        return -1;
    }
    RtFlxPtr all[2] = {QKV, Out};
    if (!rt_flx_capture(st, all, 2, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pq = rt_flx_dev(&QKV);
    uint64_t head_bytes = (uint64_t)d[1] * 128u * sizeof(uint16_t);
    return rt_flx_attn_launch(st, pq, pq + head_bytes, pq + 2u * head_bytes, rt_flx_dev(&Out),
                              (uint32_t)d[0], (uint32_t)ldqkv, (uint32_t)d[1], (uint32_t)d[2], (float)sc,
                              errcode, errbuf, errsz);
}

/* Returns 1 handled OK, -1 handled error, 0 not an FX_ verb. */
static int rt_cuda_flux_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                                     char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "FX_", 3) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"FX_PREPARE", 0}, {"FX_GEMM", 12}, {"FX_LN_MOD", 12}, {"FX_QKNORM_ROPE", 14}, {"FX_BHSD_TO_TOK", 5},
        {"FX_EW", 6}, {"FX_EULER", 5}, {"FX_UNPACK", 7}, {"FX_GN", 10}, {"FX_CONV", 10}, {"FX_UPSAMPLE", 5},
        {"FX_SOFTMAX", 5}, {"FX_CONV_OUT", 8}, {"FX_WREORDER", 6}, {"FX_COMPARE", 3}, {"FX_TPROJ", 2},
        {"FX_ROPE_TABLE", 5}, {"FX_SAVE_PNG", 4}, {"FX_ATTN_TOK", 8}, {"FX_QKNORM_ROPE_INPLACE", 11},
        {"FX_ATTN_QKV", 7}, {"FX_STREAM_FORK", 0}, {"FX_STREAM_USE", 1}, {"FX_STREAM_JOIN", 0},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i)
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    if (vi < 0) {
        RT_FLX_ERR("ERR_PARSE", "unknown FX verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_FLX_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_flx_ensure(st, errcode, errbuf, errsz)) return -1;
    char **a = toks + 3;
    switch (vi) {
        case 0: return 1;
        case 1: return rt_flx_gemm(st, a, errcode, errbuf, errsz);
        case 2: return rt_flx_ln_mod(st, a, errcode, errbuf, errsz);
        case 3: return rt_flx_qknorm_rope(st, a, errcode, errbuf, errsz);
        case 4: return rt_flx_bhsd_to_tok(st, a, errcode, errbuf, errsz);
        case 5: return rt_flx_ew(st, a, errcode, errbuf, errsz);
        case 6: return rt_flx_euler(st, a, errcode, errbuf, errsz);
        case 7: return rt_flx_unpack(st, a, errcode, errbuf, errsz);
        case 8: return rt_flx_gn(st, a, errcode, errbuf, errsz);
        case 9: return rt_flx_conv(st, a, errcode, errbuf, errsz);
        case 10: return rt_flx_upsample(st, a, errcode, errbuf, errsz);
        case 11: return rt_flx_softmax(st, a, errcode, errbuf, errsz);
        case 12: return rt_flx_conv_out(st, a, errcode, errbuf, errsz);
        case 13: return rt_flx_wreorder(st, a, errcode, errbuf, errsz);
        case 14: return rt_flx_compare(st, a, payload, psz, errcode, errbuf, errsz);
        case 15: return rt_flx_tproj(st, a, errcode, errbuf, errsz);
        case 16: return rt_flx_rope_table(st, a, errcode, errbuf, errsz);
        case 17: return rt_flx_save_png(st, a, errcode, errbuf, errsz);
        case 18: return rt_flx_attn_tok(st, a, errcode, errbuf, errsz);
        case 19: return rt_flx_qknorm_rope_inplace(st, a, errcode, errbuf, errsz);
        case 20: return rt_flx_attn_qkv(st, a, errcode, errbuf, errsz);
        case 21: return rt_cu_aux_fork(st, errcode, errbuf, errsz) ? 1 : -1;
        case 22: {
            int64_t w = 0;
            if (!rt_flx_dims(a, 1, &w, 0, 1)) {
                RT_FLX_ERR("ERR_INVALID_ARG", "FX_STREAM_USE expects 0 or 1");
                return -1;
            }
            return rt_cu_aux_use(st, (int)w, errcode, errbuf, errsz) ? 1 : -1;
        }
        default: return rt_cu_aux_join(st, errcode, errbuf, errsz) ? 1 : -1;
    }
}

#endif /* ALIEN_ML_RT_CUDA_FLUX_H */
