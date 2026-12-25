#ifndef ALIEN_ML_RT_CUDA_PRETRAIN_H
#define ALIEN_ML_RT_CUDA_PRETRAIN_H

/* Stream-ordered pretraining verbs (contracts: kernels/rt_w2g_pretrain_leaves.aln). Warm them before capture.
 * W2G owns tensor validation and launch policy; W8F owns stream retirement and tuning plans.
 * PT_NORM_EXPORT -> global sum -> PT_NORM_DUMMY preserves the optimizer's NO_FINALIZE protocol. */
/* Pure-Alien PTX overlay (rt_cuda_pretrain_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_pretrain*.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80..sm_103a). */
#include "rt_common.h"

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_pretrain_ptx.h"
#endif

#define PT_ERR(code, ...)                                                   \
    do {                                                                    \
        if (errcode) snprintf(errcode, 64, "%s", (code));                   \
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, __VA_ARGS__);      \
    } while (0)

/* Pinned C-ABI structs matching ext/ml/kernels/rt_w2g_pretrain_leaves.aln (w2gp_as_*). */
typedef struct { uint64_t ptr; int64_t avail, dt, present; } W2gPtArg;
typedef struct { int64_t p0, p1, p2, p3, p4, p5, p6, p7, p8, p9, p10, p11; } W2gPtIn;
typedef struct { int64_t v0, v1, v2, v3, v4, v5, v6, v7; } W2gPtOut;
_Static_assert(sizeof(W2gPtArg) == 32 && offsetof(W2gPtArg, present) == 24 &&
                   sizeof(W2gPtIn) == 96 && offsetof(W2gPtIn, p11) == 88 &&
                   sizeof(W2gPtOut) == 64 && offsetof(W2gPtOut, v0) == 0 && offsetof(W2gPtOut, v1) == 8 &&
                   offsetof(W2gPtOut, v2) == 16 && offsetof(W2gPtOut, v3) == 24 && offsetof(W2gPtOut, v4) == 32 &&
                   offsetof(W2gPtOut, v5) == 40 && offsetof(W2gPtOut, v6) == 48 && offsetof(W2gPtOut, v7) == 56,
               "W2gPt ABI layout mismatch");

#ifndef ALIEN_ML_HAVE_W8F_SHAMPOO_PRETRAIN_LEAVES
#error "rt_cuda_pretrain.h requires -DALIEN_ML_HAVE_W8F_SHAMPOO_PRETRAIN_LEAVES and rt_w8f_shampoo_pretrain_leaves_b.o"
#endif
#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W2G_LEAVES)
#error "rt_cuda_pretrain.h requires -DALIEN_ML_HAVE_W2G_LEAVES and rt_w2g_pretrain_leaves.o when built with generated PTX"
#endif

#ifdef ALIEN_ML_HAVE_W2G_LEAVES
#define PT_ERR_ARGS errcode, errbuf, errsz
#define PT_FAIL(...) do { PT_ERR(__VA_ARGS__); return -1; } while (0)
#define PT_REJECT(...) do { PT_ERR(__VA_ARGS__); return false; } while (0)
#define PT_ZERO(...) do { PT_ERR(__VA_ARGS__); return 0; } while (0)
#define PT_IN(x) (const uint8_t *)&(x), (int64_t)sizeof(x)
#define PT_OUT(x) (uint8_t *)&(x), (int64_t)sizeof(x)
#define PT_LAUNCH(fn, gx, bx, smem, what, ...) \
    rt_pt_launch(st, fn, gx, bx, smem, (void *[]){__VA_ARGS__}, what, PT_ERR_ARGS)

typedef struct { int64_t gx, bx, smem, flags, fn, partial, clear, reduce; } W2gPtLaunch;
_Static_assert(sizeof(W2gPtLaunch) == 64 && offsetof(W2gPtLaunch, reduce) == 56, "PT launch layout");
#define PT_SRC const uint8_t *, int64_t
#define PT_DST uint8_t *, int64_t
#define PT_LEAF(name, ...) extern __attribute__((visibility("hidden"))) int64_t w2gp_as_##name(__VA_ARGS__)
PT_LEAF(capacity, int64_t, PT_DST);
PT_LEAF(backward, int64_t, PT_SRC, PT_SRC, PT_DST);
PT_LEAF(xent_launch, int64_t, int64_t, PT_SRC, PT_DST);
PT_LEAF(sumsq_addresses, int64_t, int64_t, PT_SRC, PT_DST);
PT_LEAF(emb_launch, PT_SRC, PT_SRC, PT_DST);
PT_LEAF(f32_ok, int64_t);
PT_LEAF(bytes_overlap, int64_t, int64_t, int64_t, int64_t);
PT_LEAF(part_bytes, int64_t, int64_t);
PT_LEAF(epilogue, PT_SRC, PT_DST);
PT_LEAF(lt_gemm_validate, PT_SRC, PT_SRC, PT_DST);
PT_LEAF(ln_bwd_validate, PT_SRC, PT_SRC, PT_DST);
PT_LEAF(norm_bwd_validate, PT_SRC, PT_SRC, PT_DST);
PT_LEAF(xent_validate, PT_SRC, PT_SRC, PT_DST);
PT_LEAF(sumsq_validate, PT_SRC, PT_SRC, PT_DST);
PT_LEAF(init_validate, PT_SRC, PT_SRC, PT_DST);
PT_LEAF(rope_table_validate, PT_SRC, PT_DST);
PT_LEAF(copy_validate, PT_SRC, int64_t);
PT_LEAF(norm_validate, int64_t, int64_t, int64_t, int64_t);
PT_LEAF(rope_gqa_validate, PT_SRC, PT_SRC, PT_DST);
PT_LEAF(emb_hist_bounds, int64_t, int64_t, int64_t, int64_t);
PT_LEAF(emb_validate, PT_SRC, PT_SRC, PT_DST);
#undef PT_LEAF
#undef PT_SRC
#undef PT_DST

extern int64_t w8f_pt_classify_verb(const uint8_t *verb, int64_t vlen, int64_t ntoks, uint8_t *out, int64_t olen);
extern int64_t w8f_pt_part_manage(uint8_t *part, int64_t plen, uint8_t *gret, int64_t grlen, uint8_t *gret_uses,
                                  int64_t gulen, const uint8_t *cgraphs, int64_t cgl, const uint8_t *slive, int64_t sll,
                                  uint8_t *out_free, int64_t flen, uint8_t *io, int64_t iol);
extern int64_t w8f_pt_lt_cache_find(const uint8_t *ent, int64_t el, int64_t ne, int64_t st, const uint8_t *k, int64_t kl, uint8_t *o, int64_t ol);
extern int64_t w8f_pt_lt_tune_plan(const uint8_t *in, int64_t ilen);
extern int64_t w8f_pt_lt_best_score(const uint8_t *scores, int64_t slen, int64_t cnt);
extern int64_t w8f_pt_find_optim_state(const uint8_t *st, int64_t sl, int64_t n, int64_t strd, int64_t hoff, int64_t tgt);
extern int64_t w8f_pt_emb_hist_push_plan(const uint8_t *in, int64_t ilen, int64_t max_hist, int64_t rel_steps);
extern int64_t w8f_pt_launch_grid_plan(int64_t kind, int64_t a, int64_t b, int64_t cap, uint8_t *out, int64_t olen);

static inline int64_t w2gp_f64_bits(double v) {
    uint64_t u = 0;
    memcpy(&u, &v, sizeof(u));
    return (int64_t)u;
}
static bool rt_pt_parse_xf(RtState *st, char **toks, int n, XfArg *A, W2gPtArg *wargs, CUdeviceptr *ptrs,
                           char *errcode, char *errbuf, size_t errsz) {
    memset(A, 0, (size_t)n * sizeof(*A));
    for (int i = 0; i < n; ++i) {
        if (!rt_xf_arg(st, toks[i], &A[i], PT_ERR_ARGS)) return false;
        if (ptrs) ptrs[i] = rt_xf_p(&A[i]);
        if (wargs) wargs[i] = (W2gPtArg){(uint64_t)A[i].ptr, A[i].avail, (int64_t)A[i].dt, A[i].present ? 1 : 0};
    }
    return true;
}
static bool w2gp_fail(int64_t rc, const char *verb, char *errcode, char *errbuf, size_t errsz) {
    const char *code = (rc == -1) ? "ERR_PARSE" : ((rc == -3) ? "ERR_DTYPE" : "ERR_INVALID_ARG");
    PT_REJECT(code, "%s: validation failed (%d)", verb, (int)rc);
}

#define RT_PT_F32_OK(v) (w2gp_as_f32_ok(w2gp_f64_bits(v)) != 0)
#define RT_PT_MAX_PART 32 /* > 15 user + default + comm streams, with STREAM_FREE churn reclaimed */
#define RT_PT_PART_COLS 8192u /* dw partial row width: max D of PT_NORM_BWD / deterministic PT_LN_BWD */

typedef struct {
    CUstream stream;
    CUdeviceptr ptr;   /* eager partials of this stream, never baked into a graph */
    CUdeviceptr gptr;  /* partials of every graph captured on this stream */
    RtGraphUses guses; /* captures that baked gptr in (C4 X-1) */
} RtPtPartEntry;

#define PT_LT_OFF(F, O) (offsetof(RtLtKey, F) == (O))
_Static_assert(sizeof(RtPtPartEntry) == 40 && offsetof(RtPtPartEntry, stream) == 0 &&
                   offsetof(RtPtPartEntry, ptr) == 8 && offsetof(RtPtPartEntry, gptr) == 16 &&
                   offsetof(RtPtPartEntry, guses) == 24 &&
                   sizeof(RtGraphUses) == 16 && offsetof(RtGraphUses, first) == 0 &&
                   offsetof(RtGraphUses, last) == 8 &&
                   sizeof(RtLtKey) == 48 && PT_LT_OFF(m, 0) && PT_LT_OFF(n, 4) && PT_LT_OFF(k, 8) &&
                   PT_LT_OFF(ta, 12) && PT_LT_OFF(tb, 16) && PT_LT_OFF(lda, 20) && PT_LT_OFF(ldb, 24) &&
                   PT_LT_OFF(ldc, 28) && PT_LT_OFF(dtype, 32) && PT_LT_OFF(ep, 36) && PT_LT_OFF(tf32, 40) &&
                   PT_LT_OFF(acc, 44) &&
                   sizeof(RtLtEntry) >= 56 && offsetof(RtLtEntry, used) == 0 && offsetof(RtLtEntry, key) == 8 &&
                   RT_MAX_CGRAPHS == 258 && sizeof(RtCudaGraph) <= 65535 &&
                   sizeof(((RtCudaGraph *)0)->in_use) == 1 && sizeof(((RtCudaGraph *)0)->cap_seq) == 8 &&
                   sizeof(CUdeviceptr) == 8 && sizeof(CUstream) == 8 &&
                   RT_PT_MAX_PART == 32 && RT_PT_PART_COLS == 8192u,
               "RtPretrain W8F ABI layout/constants mismatch");
#undef PT_LT_OFF

typedef struct {
    CUmodule mod;
    CUfunction fn_ln_bwd, fn_norm_export, fn_norm_dummy, fn_sumsq, fn_sumsq_part, fn_sumsq_fin, fn_init, fn_rope;
    CUfunction fn_norm_k[6], fn_rms_vec4_k24, fn_xent, fn_xent_smem, fn_xent_reduce, fn_dw_reduce;
    CUfunction fn_rope_gqa_fwd, fn_rope_gqa_bwd;
    CUfunction fn_emb_hist_push, fn_emb_hist_rebase, fn_emb_dedup_clear, fn_emb_dedup_mark;
    CUfunction fn_emb_lazy_catchup, fn_emb_lazy_step, fn_emb_lazy_flush;
    bool xent_smem_ok;
    /* Never share eager partials with a graph: CUDA may reuse a destroyed stream's handle. */
    RtPtPartEntry part[RT_PT_MAX_PART];
    int n_part;
    int part_rows;
    CUdeviceptr gretired[RT_PT_MAX_PART]; /* graph partials of entries handed to another stream */
    RtGraphUses gretired_uses[RT_PT_MAX_PART];
    int n_gretired;
    int sumsq_cap; /* per-stream deterministic PT_SUMSQ scratch: sumsq_cap f64 sums + sumsq_cap u32 flags */
} RtPretrainCtx;

/* Validate with the warm allocation's actual limits, or the exact capacity PT_PREPARE would use. */
static bool rt_pt_limits(RtState *st, W2gPtOut *limits) {
    const RtPretrainCtx *cx = st->cu.pretrain;
    if (!cx) return !w2gp_as_capacity(st->cu.xform_sm_count, PT_OUT(*limits));
    limits->v0 = cx->part_rows;
    limits->v1 = cx->sumsq_cap;
    return true;
}

static void rt_cuda_pretrain_teardown(void *vst) {
    RtState *st = (RtState *)vst;
    RtPretrainCtx *cx = (RtPretrainCtx *)st->cu.pretrain;
    if (!cx) return;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    bool cu_ok = st->cu.loaded && !st->poisoned && !cap_blocked;
    for (int i = 0; i < cx->n_part; ++i) {
        if (cu_ok && cx->part[i].ptr && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(cx->part[i].ptr);
        if (cu_ok && cx->part[i].gptr && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(cx->part[i].gptr);
    }
    for (int i = 0; i < cx->n_gretired; ++i)
        if (cu_ok && cx->gretired[i] && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(cx->gretired[i]);
    if (cx->mod) {
        if (cu_ok && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(cx->mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)cx->mod);
    }
    free(cx);
    st->cu.pretrain = NULL;
    st->cu.pretrain_teardown = NULL;
}

/* True while s can still queue work: the current, default or comm stream, or a STREAM_CREATE stream that
 * STREAM_FREE (which synchronizes before destroying) has not destroyed. */
static bool rt_pt_stream_live(const RtState *st, CUstream s) {
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    if (!ss || s == st->cu.stream || s == ss->default_stream || rt_streams_is_comm(ss, s))
        return true;
    for (int i = 1; i < RT_MAX_STREAMS; ++i)
        if (ss->stream_used[i] && ss->streams[i] == s) return true;
    return false;
}

/* Outside capture, reclaim retired partials no live graph can replay into. During capture, promote
 * only a warmed buffer. The stream was synchronized at capture begin, and before stream destruction. */
static CUdeviceptr rt_pt_part(RtState *st, RtPretrainCtx *cx, char *errcode, char *errbuf, size_t errsz) {
    uint8_t slive[RT_PT_MAX_PART] = {0};
    if (!st->cu.is_capturing) {
        for (int i = 0; i < cx->n_part; ++i) slive[i] = rt_pt_stream_live(st, cx->part[i].stream) ? 1u : 0u;
    }
    int64_t cgm = (int64_t)((uint64_t)sizeof(RtCudaGraph) | ((uint64_t)offsetof(RtCudaGraph, in_use) << 16) |
                            ((uint64_t)offsetof(RtCudaGraph, cap_seq) << 32));
    CUdeviceptr to_free[RT_PT_MAX_PART * 2];
    W2gPtOut io = {.v0 = cx->n_part, cx->n_gretired, (int64_t)(uintptr_t)st->cu.stream, st->cu.is_capturing ? 1 : 0, cgm};
    int64_t act = w8f_pt_part_manage((uint8_t *)cx->part, (int64_t)sizeof(cx->part), (uint8_t *)cx->gretired,
                                     (int64_t)sizeof(cx->gretired), (uint8_t *)cx->gretired_uses,
                                     (int64_t)sizeof(cx->gretired_uses), (const uint8_t *)st->cgraphs,
                                     (int64_t)sizeof(st->cgraphs), slive, (int64_t)sizeof(slive), PT_OUT(to_free), PT_OUT(io));
    if (act != -1 && act != -3) {
        cx->n_gretired = (int)io.v3;
        for (int64_t i = 0; i < io.v4; ++i) rt_cuda_free_quiesced(st, to_free[i]);
    }
    if (act == -1)
        PT_ZERO("ERR_CAPTURE", "PT_NORM_BWD/PT_LN_BWD/PT_SUMSQ: run one eagerly on this stream before CUDA Graph capture");
    if (act < 0) PT_ZERO("ERR_OOM", "PT_NORM_BWD used on too many streams (max %d)", RT_PT_MAX_PART);
    cx->n_part = (int)io.v2;
    int e = (int)io.v0;
    if (act == 1) {
        rt_cgraph_note_use(st, &cx->part[e].guses);
        return (CUdeviceptr)io.v1;
    }
    if (act == 2) return (CUdeviceptr)io.v1;
    CUdeviceptr p = 0;
    int64_t bytes = w2gp_as_part_bytes(cx->part_rows, cx->sumsq_cap);
    if (bytes <= 0 || st->cu.cuMemAlloc_v2(&p, bytes) != CUDA_SUCCESS || !p)
        PT_ZERO("ERR_OOM", "pretrain dw partial buffer allocation failed");
    cx->part[e].ptr = p;
    return p;
}

/* Loads the module once (never during capture: module loads are not capturable). */
static RtPretrainCtx *rt_pt_ctx(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.pretrain) return (RtPretrainCtx *)st->cu.pretrain;
    if (!st->is_cuda || !st->cu.loaded) PT_ZERO("ERR_NO_CUDA", "pretrain verbs require a CUDA session");
    if (st->cu.is_capturing)
        PT_ZERO("ERR_CAPTURE", "run PT_PREPARE (or one eager pretrain verb) before CUDA Graph capture");
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)rt_cuda_pretrain_teardown;
    PT_ZERO("ERR_NO_CUDA", "pretrain built without generated PTX overlay");
#else
    RtPretrainCtx *cx = (RtPretrainCtx *)calloc(1, sizeof(*cx));
    if (!cx) PT_ZERO("ERR_OOM", "pretrain ctx alloc failed");
    CUresult r = st->cu.cuModuleLoadDataEx(&cx->mod, RT_CUDA_PRETRAIN_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !cx->mod) {
        free(cx);
        PT_ZERO("ERR_CUDA", "cuModuleLoadDataEx(pretrain) failed: %d", (int)r);
    }
    static const char *const k_names[28] = {
        "alien_pt_ln_bwd",          "alien_pt_norm_export",      "alien_pt_norm_dummy",     "alien_pt_sumsq",
        "alien_pt_sumsq_part",      "alien_pt_sumsq_fin",        "alien_pt_init",           "alien_pt_rope_table",
        "alien_pt_norm_bwd_k4",     "alien_pt_norm_bwd_k8",      "alien_pt_norm_bwd_k16",   "alien_pt_norm_bwd_k24",
        "alien_pt_norm_bwd_k32",    "alien_pt_norm_bwd_k64",     "alien_pt_xent",           "alien_pt_xent_reduce",
        "alien_pt_dw_reduce",       "alien_pt_rms_bwd_vec4_k24", "alien_pt_xent_smem",      "alien_pt_rope_gqa_fwd_v4",
        "alien_pt_rope_gqa_bwd_v4", "alien_pt_emb_hist_push",    "alien_pt_emb_hist_rebase","alien_pt_emb_dedup_clear",
        "alien_pt_emb_dedup_mark",  "alien_pt_emb_lazy_catchup", "alien_pt_emb_lazy_step",  "alien_pt_emb_lazy_flush"};
    CUfunction *fns[28] = {
        &cx->fn_ln_bwd,         &cx->fn_norm_export,      &cx->fn_norm_dummy,      &cx->fn_sumsq,
        &cx->fn_sumsq_part,     &cx->fn_sumsq_fin,        &cx->fn_init,            &cx->fn_rope,
        &cx->fn_norm_k[0],      &cx->fn_norm_k[1],        &cx->fn_norm_k[2],       &cx->fn_norm_k[3],
        &cx->fn_norm_k[4],      &cx->fn_norm_k[5],        &cx->fn_xent,            &cx->fn_xent_reduce,
        &cx->fn_dw_reduce,      &cx->fn_rms_vec4_k24,     &cx->fn_xent_smem,       &cx->fn_rope_gqa_fwd,
        &cx->fn_rope_gqa_bwd,   &cx->fn_emb_hist_push,    &cx->fn_emb_hist_rebase, &cx->fn_emb_dedup_clear,
        &cx->fn_emb_dedup_mark, &cx->fn_emb_lazy_catchup, &cx->fn_emb_lazy_step,   &cx->fn_emb_lazy_flush};
    for (int i = 0; i < 28; ++i) {
        if (st->cu.cuModuleGetFunction(fns[i], cx->mod, k_names[i]) != CUDA_SUCCESS) {
            PT_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", k_names[i]);
            goto ctx_fail;
        }
    }
    if (st->cu.cuFuncSetAttribute &&
        st->cu.cuFuncSetAttribute(cx->fn_xent_smem, 8 /* MAX_DYNAMIC_SHARED_SIZE_BYTES */, 131072) == CUDA_SUCCESS) {
        (void)st->cu.cuFuncSetAttribute(cx->fn_xent_smem, 9 /* PREFERRED_SHARED_MEMORY_CARVEOUT */, 100);
        cx->xent_smem_ok = true;
    }
    W2gPtOut limits;
    if (w2gp_as_capacity(st->cu.xform_sm_count, PT_OUT(limits))) {
        PT_ERR("ERR_INVALID_ARG", "pretrain partial buffer size overflow");
        goto ctx_fail;
    }
    cx->part_rows = limits.v0;
    cx->sumsq_cap = limits.v1;
    /* The default stream's partial buffer is allocated up front, so PT_PREPARE keeps warming it for capture. */
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    cx->part[0].stream = ss ? ss->default_stream : st->cu.stream;
    if (st->cu.cuMemAlloc_v2(&cx->part[0].ptr, limits.v2) != CUDA_SUCCESS || !cx->part[0].ptr) {
        PT_ERR("ERR_OOM", "pretrain partial buffer allocation failed");
        goto ctx_fail;
    }
    cx->n_part = 1;
    st->cu.pretrain = cx;
    st->cu.pretrain_teardown = rt_cuda_pretrain_teardown;
    /* Pre-create aux_stream + its cuBLASLt workspace on physical CUDA so PT_STREAM_FORK is graph-ready. */
    if (!st->cu.is_mock) {
        char aec[64] = {0}, aeb[160] = {0};
        if (rt_cu_aux_ensure(st, aec, aeb, sizeof(aeb))) {
            if (!st->cublaslt) (void)rt_cublaslt_init(st, aeb, sizeof(aeb));
            if (st->cublaslt) {
                CUstream saved = st->cu.stream;
                st->cu.stream = st->cu.aux_stream;
                (void)rt_lt_stream_ws(st, aec, aeb, sizeof(aeb));
                st->cu.stream = saved;
            }
        }
    }
    return cx;
ctx_fail:
    st->cu.cuModuleUnload(cx->mod);
    free(cx);
    return NULL;
#endif
}

static bool rt_pt_launch(RtState *st, CUfunction fn, unsigned gx, unsigned bx, unsigned smem, void **params,
                         const char *what, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, bx, 1u, 1u, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        PT_REJECT("ERR_CUDA", "%s launch failed: %d", what, (int)r);
    }
    st->cuda_launches++;
    return true;
}

/* Parses the PT_LT_GEMM epilogue name into the cuBLASLt epilogue value and its operand needs. */
static bool rt_pt_epilogue(const char *name, RtLtEpilogue *ep, bool *bias_in, bool *bias_out, bool *aux_in,
                           bool *aux_out) {
    W2gPtOut o = {0};
    if (!w2gp_as_epilogue((const uint8_t *)name, (int64_t)strlen(name), PT_OUT(o))) return false;
    *ep = (RtLtEpilogue)(unsigned)o.v0;
    *bias_in = (o.v1 != 0);
    *bias_out = (o.v2 != 0);
    *aux_in = (o.v3 != 0);
    *aux_out = (o.v4 != 0);
    return true;
}

static inline RtSlot rt_pt_slot_view(RtDtype dt, size_t esz, bool present, CUdeviceptr ptr, int64_t n) {
    return (RtSlot){.in_use = present, .is_cuda = true, .dtype = dt, .dev_ptr = ptr,
                    .numel = n, .nbytes = (size_t)n * esz, .alloc_bytes = (size_t)n * esz};
}

/* Validate before cold context creation so user errors cannot allocate, load or poison a capture. */
static RtPretrainCtx *rt_pt_validated(RtState *st, int64_t rc, const char *verb, char *errcode, char *errbuf, size_t errsz) {
    if (!rc) return rt_pt_ctx(st, PT_ERR_ARGS);
    w2gp_fail(rc, verb, PT_ERR_ARGS);
    return NULL;
}

/* Shared cuBLASLt matmul call for PT_LT_GEMM tuning & dispatch. */
static inline cublasStatus_t rt_pt_lt_mm(struct RtCublasLt *lt, const RtLtEntry *hit, float fa, float fb,
                                         const XfArg *ops, const RtLtStreamWs *sw, const RtLtAlgo *algo, size_t ws,
                                         CUstream stream) {
    void *out = (void *)(uintptr_t)ops[2].ptr;
    return lt->matmul(lt->handle, hit->op, &fa, (const void *)(uintptr_t)ops[1].ptr, hit->first,
                      (const void *)(uintptr_t)ops[0].ptr, hit->second, &fb, out, hit->out, out, hit->out,
                      algo, (void *)(uintptr_t)sw->workspace, ws, stream);
}

static cublasStatus_t rt_pt_lt_mm_rep(struct RtCublasLt *lt, const RtLtEntry *hit, float fa, const XfArg *ops,
                                      const RtLtStreamWs *sw, const RtLtHeuristic *c, int n, CUstream stream) {
    cublasStatus_t ts = CUBLAS_STATUS_SUCCESS;
    for (int i = 0; i < n && ts == CUBLAS_STATUS_SUCCESS; ++i)
        ts = rt_pt_lt_mm(lt, hit, fa, 0.0f, ops, sw, &c->algo, c->workspace_size, stream);
    return ts;
}

/* PT_LT_GEMM ep A B D M N K ta tb alpha beta bias aux */
static bool rt_pt_lt_gemm(RtState *st, char **toks, char *errcode, char *errbuf, size_t errsz) {
    RtLtKey key;
    memset(&key, 0, sizeof(key));
    bool bias_in = false, bias_out = false, aux_in = false, aux_out = false;
    if (!rt_pt_epilogue(toks[3], &key.ep, &bias_in, &bias_out, &aux_in, &aux_out))
        PT_REJECT("ERR_PARSE", "PT_LT_GEMM: unknown epilogue '%s'", toks[3]);
    char *xf_toks[5] = {toks[4], toks[5], toks[6], toks[14], toks[15]};
    XfArg ops[5];
    W2gPtArg wargs[5];
    if (!rt_pt_parse_xf(st, xf_toks, 5, ops, wargs, NULL, PT_ERR_ARGS)) return false;
    double alpha = 0.0, beta = 0.0;
    if (!rt_xf_int(toks[7], 1, XF_MAX_DIM, &key.m) || !rt_xf_int(toks[8], 1, XF_MAX_DIM, &key.n) ||
        !rt_xf_int(toks[9], 1, XF_MAX_DIM, &key.k) || !rt_xf_int(toks[10], 0, 1, &key.ta) ||
        !rt_xf_int(toks[11], 0, 1, &key.tb) || !rt_xf_f64(toks[12], &alpha) || !rt_xf_f64(toks[13], &beta) ||
        !RT_PT_F32_OK(alpha) || !RT_PT_F32_OK(beta))
        PT_REJECT("ERR_PARSE", "PT_LT_GEMM: bad M/N/K/ta/tb/alpha/beta");
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock)
        PT_REJECT("ERR_UNSUPPORTED", "PT_LT_GEMM requires a physical CUDA backend");
    W2gPtIn win = {.p0 = key.m, key.n, key.k, key.ta, key.tb, w2gp_f64_bits(alpha), w2gp_f64_bits(beta),
                   (int64_t)(unsigned)key.ep, bias_in ? 1 : 0, bias_out ? 1 : 0, aux_in ? 1 : 0, aux_out ? 1 : 0};
    W2gPtOut wout = {0};
    int64_t vrc = w2gp_as_lt_gemm_validate(PT_IN(wargs), PT_IN(win), PT_OUT(wout));
    if (vrc != 0) return w2gp_fail(vrc, "PT_LT_GEMM", PT_ERR_ARGS);
    key.dtype = (RtDtype)wout.v0;
    int64_t mk = wout.v1, kn = wout.v2, aux_ld = wout.v4, aux_len = wout.v5;
    if (!st->cublaslt && !st->cu.is_capturing && !rt_cublaslt_init(st, errbuf, errsz)) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        return false;
    }
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt) PT_REJECT("ERR_CAPTURE", "cuBLASLt is not initialized; run PT_LT_GEMM once before CUDA Graph capture");
    /* Slot views of the token pointers for the S6 helpers (with full dtype/numel metadata). */
    size_t esz = rt_dtype_size(key.dtype);
    RtSlot va = rt_pt_slot_view(key.dtype, esz, true, ops[0].ptr, mk);
    RtSlot vb = rt_pt_slot_view(key.dtype, esz, true, ops[1].ptr, kn);
    RtSlot vbias = rt_pt_slot_view(key.dtype, esz, ops[3].present, ops[3].ptr, key.n);
    RtSlot vaux = rt_pt_slot_view(key.dtype, esz, ops[4].present, ops[4].ptr, aux_len);
    RtSlot *pbias = ops[3].present ? &vbias : NULL, *paux = ops[4].present ? &vaux : NULL;
    key = rt_lt_packed_defaults(key);
    W2gPtOut co = {.v0 = -1, -1};
    if (w8f_pt_lt_cache_find((const uint8_t *)lt->entries, (int64_t)sizeof(lt->entries), RT_LT_CACHE_SIZE,
                             (int64_t)sizeof(lt->entries[0]), PT_IN(key), PT_OUT(co)) != 0 ||
        co.v1 < 0 || co.v1 >= RT_LT_CACHE_SIZE)
        PT_REJECT("ERR_INTERNAL", "PT_LT_GEMM: cuBLASLt cache lookup failed");
    RtLtEntry *hit = (co.v0 >= 0 && co.v0 < RT_LT_CACHE_SIZE) ? &lt->entries[co.v0] : NULL;
    RtLtEntry *oldest = &lt->entries[co.v1];
    if (!hit && st->cu.is_capturing)
        PT_REJECT("ERR_CAPTURE", "PT_LT_GEMM shape is cold; run it once before CUDA Graph capture");
    /* Split-K partials and autotuning outputs must be private to the current stream. */
    RtLtStreamWs *sw = rt_lt_stream_ws(st, PT_ERR_ARGS);
    if (!sw) return false;
    if (!hit) {
        const RtSlot *heur_only = rt_lt_should_tune_now(st, false) ? NULL : &va;
        if (!rt_lt_entry_prepare_ex(st, sw, oldest, key, &va, &vb, heur_only, pbias, paux, aux_ld, PT_ERR_ARGS))
            return false;
        hit = oldest;
        if (!hit->tune_done) hit->hot_calls = 1;
    } else if (!rt_lt_maybe_tune_hot(st, sw, hit, false, &va, &vb, NULL, pbias, paux, PT_ERR_ARGS)) {
        return false;
    }
    /* Zero-extra-VRAM in-place autotuning for beta == 0 forward shapes (covers > 128 MiB outputs like lm_head). */
    int64_t tfl = (hit->tune_done ? 1 : 0) | (st->cu.is_capturing ? 2 : 0) | (rt_lt_ep_forward(key.ep) ? 4 : 0) |
                  (st->cu.has_batch_events ? 8 : 0) | (rt_sym_gemm_no_stall_cache(st) ? 16 : 0);
    W2gPtOut tin = {.v0 = tfl, w2gp_f64_bits(beta), key.m, key.n, key.k};
    int64_t nreps64 = w8f_pt_lt_tune_plan(PT_IN(tin));
    if (nreps64 > 0) {
        hit->tune_done = true;
        if (st->cu.aux_forked && st->cu.cuStreamSynchronize) {
            if (st->cu.aux_saved_stream) (void)st->cu.cuStreamSynchronize(st->cu.aux_saved_stream);
            if (st->cu.aux_stream) (void)st->cu.cuStreamSynchronize(st->cu.aux_stream);
        }
        if (rt_lt_bind_aux(lt, hit->op, pbias, paux) == CUBLAS_STATUS_SUCCESS) {
            RtLtHeuristic cands[RT_LT_PREPARE_CANDIDATES];
            int cnt = 0;
            if (rt_lt_heuristics(lt, hit, cands, RT_LT_PREPARE_CANDIDATES, &cnt) == CUBLAS_STATUS_SUCCESS && cnt > 1) {
                float score[RT_LT_PREPARE_CANDIDATES];
                const float fa_t = (float)alpha;
                for (int ci = 0; ci < cnt; ++ci) score[ci] = INFINITY;
                for (int ci = 0; ci < cnt; ++ci) {
                    if (cands[ci].state != CUBLAS_STATUS_SUCCESS || cands[ci].workspace_size > RT_LT_WORKSPACE_BYTES)
                        continue;
                    (void)rt_pt_lt_mm_rep(lt, hit, fa_t, ops, sw, &cands[ci], 6, st->cu.stream);
                    (void)st->cu.cuStreamSynchronize(st->cu.stream);
                    break;
                }
                const int nreps = (int)nreps64;
                for (int pass = 0; pass < 2; ++pass) {
                    for (int k = 0; k < cnt; ++k) {
                        int ci = pass == 0 ? k : (cnt - 1 - k);
                        if (cands[ci].state != CUBLAS_STATUS_SUCCESS || cands[ci].workspace_size > RT_LT_WORKSPACE_BYTES)
                            continue;
                        if (pass == 1 && !isfinite(score[ci])) continue;
                        cublasStatus_t ts = rt_pt_lt_mm_rep(lt, hit, fa_t, ops, sw, &cands[ci], 3, st->cu.stream);
                        float ms = INFINITY;
                        if (ts == CUBLAS_STATUS_SUCCESS &&
                            st->cu.cuEventRecord(st->cu.ev_start, st->cu.stream) == CUDA_SUCCESS &&
                            rt_pt_lt_mm_rep(lt, hit, fa_t, ops, sw, &cands[ci], nreps, st->cu.stream) == CUBLAS_STATUS_SUCCESS &&
                            st->cu.cuEventRecord(st->cu.ev_stop, st->cu.stream) == CUDA_SUCCESS &&
                            st->cu.cuEventSynchronize(st->cu.ev_stop) == CUDA_SUCCESS) {
                            (void)st->cu.cuEventElapsedTime(&ms, st->cu.ev_start, st->cu.ev_stop);
                        }
                        score[ci] = isfinite(ms) ? (pass == 0 ? ms : score[ci] + ms) : INFINITY;
                    }
                }
                int64_t best = w8f_pt_lt_best_score(PT_IN(score), cnt);
                if (best >= 0) {
                    hit->algo = cands[best].algo;
                    hit->workspace_size = cands[best].workspace_size;
                    rt_lt_cache_no_workspace(lt, hit, cands, 0, cnt);
                }
            }
        }
    }
    hit->used = ++lt->clock;
    cublasStatus_t status = rt_lt_bind_aux(lt, hit->op, pbias, paux);
    if (status == CUBLAS_STATUS_SUCCESS) {
        status = rt_pt_lt_mm(lt, hit, (float)alpha, (float)beta, ops, sw, &hit->algo, hit->workspace_size, st->cu.stream);
    }
    if (status != CUBLAS_STATUS_SUCCESS)
        PT_REJECT("ERR_CUDA", "PT_LT_GEMM cublasLtMatmul failed: status=%d", (int)status);
    st->cublas_calls++;
    return true;
}

static bool rt_pt_need_toks(int ntoks, int want, const char *verb, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks >= want) return true;
    PT_REJECT("ERR_PARSE", "%s expects %d tokens", verb, want);
}

/* LN has no inv operand. Both PTX signatures end in (dw_or_partial, M, D, eps, flags). */
static bool rt_pt_backward(RtState *st, char **toks, int ntoks, bool ln, char *errcode, char *errbuf, size_t errsz) {
    const char *verb = ln ? "PT_LN_BWD" : "PT_NORM_BWD";
    if (!rt_pt_need_toks(ntoks, ln ? 14 : 16, verb, PT_ERR_ARGS)) return false;
    int rms = !ln && !strcmp(toks[3], "rms");
    if (!ln && !rms && strcmp(toks[3], "ln")) PT_REJECT("ERR_PARSE", "PT_NORM_BWD: mode must be ln or rms");
    int dw = ln ? 6 : 7, M, D, accum;
    XfArg args[8];
    W2gPtArg views[8];
    CUdeviceptr p[8];
    if (!rt_pt_parse_xf(st, toks + (ln ? 3 : 4), dw + 1, args, views, p, PT_ERR_ARGS)) return false;
    char **dims = toks + (ln ? 10 : 12);
    double eps;
    int limit = ln ? 8192 : 2048;
    if (!rt_xf_int(dims[0], 1, XF_MAX_DIM, &M) || !rt_xf_int(dims[1], 1, limit, &D) ||
        !rt_xf_f64(dims[2], &eps) || !rt_xf_int(dims[3], 0, 1, &accum))
        PT_REJECT("ERR_PARSE", "%s: bad M/D (D <= %d)/eps/accum", verb, limit);
    W2gPtOut caps, grid;
    if (!rt_pt_limits(st, &caps)) PT_REJECT("ERR_INVALID_ARG", "%s: launch grid overflow", verb);
    W2gPtIn in = ln ? (W2gPtIn){.p0 = M, D, w2gp_f64_bits(eps), accum, st->deterministic, caps.v0}
                    : (W2gPtIn){.p0 = rms, M, D, w2gp_f64_bits(eps), accum, caps.v0};
    W2gPtLaunch plan;
    int64_t rc = w2gp_as_backward(ln, (const uint8_t *)views, (dw + 1) * sizeof(*views), PT_IN(in), PT_OUT(plan));
    RtPretrainCtx *cx = rt_pt_validated(st, rc, verb, PT_ERR_ARGS);
    if (!cx) return false;
    CUdeviceptr part = p[dw];
    if (plan.partial && !(part = rt_pt_part(st, cx, PT_ERR_ARGS))) return false;
    if (plan.clear && !rt_xf_memset0(st, &args[dw], D, PT_ERR_ARGS)) return false;
    if (w8f_pt_launch_grid_plan(0, plan.gx, D, cx->part_rows, PT_OUT(grid)))
        PT_REJECT("ERR_INVALID_ARG", "%s: launch grid overflow", verb);
    int gx = grid.v0, flags = plan.flags;
    float feps = (float)eps;
    CUfunction fn = plan.fn == 7 ? cx->fn_ln_bwd : (plan.fn == 6 ? cx->fn_rms_vec4_k24 : cx->fn_norm_k[plan.fn]);
    void *params[12];
    for (int i = 0; i < dw; ++i) params[i] = &p[i];
    params[dw] = &part;
    params[dw + 1] = &M;
    params[dw + 2] = &D;
    params[dw + 3] = &feps;
    params[dw + 4] = &flags;
    if (!rt_pt_launch(st, fn, gx, plan.bx, plan.smem, params, verb, PT_ERR_ARGS)) return false;
    return !plan.reduce || PT_LAUNCH(cx->fn_dw_reduce, grid.v1, 256, 0, ln ? "PT_LN_BWD dw reduce" : "PT_NORM_BWD dw reduce",
                                    &part, &gx, &D, &p[dw]);
}

static bool rt_pt_ln_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    return rt_pt_backward(st, toks, ntoks, true, PT_ERR_ARGS);
}
static bool rt_pt_norm_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    return rt_pt_backward(st, toks, ntoks, false, PT_ERR_ARGS);
}

/* Resolves a raw slot handle that must be a CUDA slot of dtype dt with at least n elements. */
static RtSlot *rt_pt_slot(RtState *st, const char *tok, RtDtype dt, int64_t n, const char *name,
                          char *errcode, char *errbuf, size_t errsz) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) PT_ZERO("ERR_PARSE", "%s: bad handle '%s'", name, tok);
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->dev_ptr || s->dtype != dt || s->numel < n)
        PT_ZERO("ERR_INVALID_ARG", "%s: needs a live CUDA slot of dtype %d with >= %" PRId64 " elements", name, (int)dt, n);
    return s;
}

/* PT_NORM_EXPORT state out | PT_NORM_DUMMY in sub z */
static bool rt_pt_norm(RtState *st, bool dummy, char **toks, char *errcode, char *errbuf, size_t errsz) {
    RtPretrainCtx *cx = rt_pt_ctx(st, PT_ERR_ARGS);
    if (!cx) return false;
    if (!dummy) {
        uint64_t sh = 0;
        RtSlot *state = (rt_parse_u64(toks[3], &sh) ? rt_lookup_any(st, sh) : NULL);
        if (!state || !state->is_cuda || !state->dev_ptr || state->dtype != DT_F32 || state->numel < 64)
            PT_REJECT("ERR_INVALID_ARG", "state: needs a live CUDA f32[>=64] slot");
        RtSlot *out = rt_pt_slot(st, toks[4], DT_F64, 2, "out", PT_ERR_ARGS);
        if (!out) return false;
        if (w2gp_as_norm_validate(0, (int64_t)state->dev_ptr, (int64_t)out->dev_ptr, 0) != 0)
            PT_REJECT("ERR_INVALID_ARG", "PT_NORM_EXPORT: state misaligned or aliases out");
        /* Only a registered S9 state with NO_FINALIZE partials pending may be exported; the finalizing
         * GRAD_NORM over the one-element z list then closes the norm round. */
        RtOptimCtx *ocx = (RtOptimCtx *)st->cu.optim_ctx;
        int64_t ri = ocx ? w8f_pt_find_optim_state((const uint8_t *)ocx->states, (int64_t)sizeof(ocx->states),
                                                   RT_OPTIM_MAX_STATES, (int64_t)sizeof(ocx->states[0]),
                                                   (int64_t)offsetof(RtOptimStateReg, h), (int64_t)sh)
                         : -1;
        RtOptimStateReg *reg = ri >= 0 ? &ocx->states[ri] : NULL;
        if (!rt_optim_cgraph_norm_pending(st, reg, false, PT_ERR_ARGS)) return false;
        if (!PT_LAUNCH(cx->fn_norm_export, 1, 32, 0, "PT_NORM_EXPORT", &state->dev_ptr, &out->dev_ptr)) return false;
        return rt_optim_cgraph_norm_pending(st, reg, true, PT_ERR_ARGS);
    }
    RtSlot *in = rt_pt_slot(st, toks[3], DT_F64, 2, "in", PT_ERR_ARGS);
    if (!in) return false;
    RtSlot *sub = NULL;
    if (strcmp(toks[4], "0") != 0 && !(sub = rt_pt_slot(st, toks[4], DT_F64, 2, "sub", PT_ERR_ARGS))) return false;
    RtSlot *z = rt_pt_slot(st, toks[5], DT_F32, 1, "z", PT_ERR_ARGS);
    if (!z) return false;
    if (w2gp_as_norm_validate(1, (int64_t)in->dev_ptr, sub ? (int64_t)sub->dev_ptr : 0, (int64_t)z->dev_ptr) != 0)
        PT_REJECT("ERR_INVALID_ARG", "PT_NORM_DUMMY: z overlaps input");
    CUdeviceptr psub = sub ? sub->dev_ptr : 0;
    return PT_LAUNCH(cx->fn_norm_dummy, 1, 32, 0, "PT_NORM_DUMMY", &in->dev_ptr, &psub, &z->dev_ptr);
}

/* PT_SUMSQ x n buf */
static bool rt_pt_sumsq(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_pt_need_toks(ntoks, 6, "PT_SUMSQ", PT_ERR_ARGS)) return false;
    XfArg x;
    W2gPtArg wx;
    int64_t n = 0;
    if (!rt_pt_parse_xf(st, toks + 3, 1, &x, &wx, NULL, PT_ERR_ARGS)) return false;
    if (!rt_parse_i64(toks[4], &n) || n < 0) PT_REJECT("ERR_PARSE", "PT_SUMSQ: bad n");
    RtSlot *buf = rt_pt_slot(st, toks[5], DT_F64, 2, "buf", PT_ERR_ARGS);
    if (!buf) return false;
    W2gPtOut caps;
    if (!rt_pt_limits(st, &caps)) PT_REJECT("ERR_INVALID_ARG", "PT_SUMSQ: launch grid/scratch overflow");
    W2gPtIn win = {.p0 = n, (int64_t)buf->dev_ptr, caps.v1};
    W2gPtOut wout = {0}, go = {0};
    int64_t vrc = w2gp_as_sumsq_validate(PT_IN(wx), PT_IN(win), PT_OUT(wout));
    RtPretrainCtx *cx = rt_pt_validated(st, vrc, "PT_SUMSQ", PT_ERR_ARGS);
    if (!cx || !n) return cx != NULL;
    if (w8f_pt_launch_grid_plan(1, wout.v1, cx->part_rows, cx->sumsq_cap, PT_OUT(go)) != 0)
        PT_REJECT("ERR_INVALID_ARG", "PT_SUMSQ: launch grid/scratch overflow");
    int bf = wout.v0, gx = go.v0;
    if (!st->deterministic) return PT_LAUNCH(cx->fn_sumsq, gx, 256, 0, "PT_SUMSQ", &x.ptr, &n, &bf, &buf->dev_ptr);
    CUdeviceptr part = rt_pt_part(st, cx, PT_ERR_ARGS);
    if (!part) return false;
    W2gPtOut addr;
    if (w2gp_as_sumsq_addresses(part, cx->sumsq_cap, PT_IN(go), PT_OUT(addr)))
        PT_REJECT("ERR_INVALID_ARG", "PT_SUMSQ: launch grid/scratch overflow");
    return PT_LAUNCH(cx->fn_sumsq_part, gx, 256, 0, "PT_SUMSQ part", &x.ptr, &n, &bf, &addr.v0, &addr.v1) &&
           PT_LAUNCH(cx->fn_sumsq_fin, 1, 32, 0, "PT_SUMSQ fin", &addr.v0, &addr.v1, &gx, &buf->dev_ptr);
}

/* PT_INIT dst R C ld row_off col_off gcols seed scale bias */
static bool rt_pt_init(RtState *st, char **toks, char *errcode, char *errbuf, size_t errsz) {
    XfArg d;
    W2gPtArg wd;
    if (!rt_pt_parse_xf(st, toks + 3, 1, &d, &wd, NULL, PT_ERR_ARGS)) return false;
    int64_t R = 0, C = 0, ld = 0, ro = 0, co = 0, gc = 0;
    uint64_t seed = 0;
    double scale = 0.0, bias = 0.0;
    if (!rt_parse_i64(toks[4], &R) || !rt_parse_i64(toks[5], &C) || !rt_parse_i64(toks[6], &ld) ||
        !rt_parse_i64(toks[7], &ro) || !rt_parse_i64(toks[8], &co) || !rt_parse_i64(toks[9], &gc) ||
        !rt_parse_u64(toks[10], &seed) || !rt_xf_f64(toks[11], &scale) || !rt_xf_f64(toks[12], &bias))
        PT_REJECT("ERR_PARSE", "PT_INIT: bad R/C/ld/row_off/col_off/gcols/seed/scale/bias");
    W2gPtIn win = {.p0 = R, C, ld, ro, co, gc, w2gp_f64_bits(scale), w2gp_f64_bits(bias), st->cu.xform_sm_count};
    W2gPtOut wout = {0};
    int64_t vrc = w2gp_as_init_validate(PT_IN(wd), PT_IN(win), PT_OUT(wout));
    RtPretrainCtx *cx = rt_pt_validated(st, vrc, "PT_INIT", PT_ERR_ARGS);
    if (!cx || !wout.v0) return cx != NULL;
    float fs = (float)scale, fb = (float)bias;
    int flags = (int)wout.v2;
    return PT_LAUNCH(cx->fn_init, wout.v1, 256, 0, "PT_INIT", &d.ptr, &R, &C, &ld, &ro, &co, &gc, &seed, &fs, &fb, &flags);
}

/* PT_ROPE_TABLE cos sin P half theta (cos/sin: f32 slots of >= P*half elements) */
static bool rt_pt_rope_table(RtState *st, char **toks, char *errcode, char *errbuf, size_t errsz) {
    int P = 0, half = 0;
    double theta = 0.0;
    if (!rt_xf_int(toks[5], 1, 1 << 20, &P) || !rt_xf_int(toks[6], 1, 4096, &half) || !rt_xf_f64(toks[7], &theta))
        PT_REJECT("ERR_PARSE", "PT_ROPE_TABLE: bad P/half/theta");
    W2gPtIn win = {.p0 = P, half, w2gp_f64_bits(theta)};
    W2gPtOut wout = {0};
    int64_t vrc = w2gp_as_rope_table_validate(PT_IN(win), PT_OUT(wout));
    if (vrc != 0) return w2gp_fail(vrc, "PT_ROPE_TABLE", PT_ERR_ARGS);
    RtSlot *c = rt_pt_slot(st, toks[3], DT_F32, wout.v0, "cos", PT_ERR_ARGS);
    RtSlot *sn = c ? rt_pt_slot(st, toks[4], DT_F32, wout.v0, "sin", PT_ERR_ARGS) : NULL;
    if (!sn) return false;
    win.p3 = (int64_t)c->dev_ptr;
    win.p4 = (int64_t)sn->dev_ptr;
    if (c == sn || w2gp_as_rope_table_validate(PT_IN(win), PT_OUT(wout)) != 0)
        PT_REJECT("ERR_INVALID_ARG", "PT_ROPE_TABLE: cos and sin alias");
    RtPretrainCtx *cx = rt_pt_ctx(st, PT_ERR_ARGS);
    if (!cx) return false;
    float ft = (float)theta;
    return PT_LAUNCH(cx->fn_rope, wout.v1, wout.v2, 0, "PT_ROPE_TABLE", &c->dev_ptr, &sn->dev_ptr, &P, &half, &ft);
}

/* PT_COPY dst src n: stream-ordered copy of n elements between token views of one dtype. */
static bool rt_pt_copy(RtState *st, char **toks, char *errcode, char *errbuf, size_t errsz) {
    XfArg ops[2];
    W2gPtArg wargs[2];
    int64_t n = 0;
    if (!rt_pt_parse_xf(st, toks + 3, 2, ops, wargs, NULL, PT_ERR_ARGS)) return false;
    if (!rt_parse_i64(toks[5], &n) || n < 0) PT_REJECT("ERR_PARSE", "PT_COPY: bad n");
    int64_t vrc = w2gp_as_copy_validate(PT_IN(wargs), n);
    if (vrc != 0) return w2gp_fail(vrc, "PT_COPY", PT_ERR_ARGS);
    if (n == 0) return true;
    CUresult r = st->cu.cuMemcpyDtoDAsync_v2(ops[0].ptr, ops[1].ptr, (size_t)n * rt_dtype_size(ops[0].dt), st->cu.stream);
    if (r != CUDA_SUCCESS) PT_REJECT("ERR_CUDA", "PT_COPY cuMemcpyDtoDAsync failed: %d", (int)r);
    return true;
}

/* PT_XENT logits tgt dlogits nll loss N V scale  (dlogits optional, may alias logits exactly) */
static bool rt_pt_xent(RtState *st, char **toks, char *errcode, char *errbuf, size_t errsz) {
    XfArg A[5];
    W2gPtArg wargs[5];
    CUdeviceptr p[5];
    if (!rt_pt_parse_xf(st, toks + 3, 5, A, wargs, p, PT_ERR_ARGS)) return false;
    int N = 0, V = 0;
    double scale = 0.0;
    if (!rt_xf_int(toks[8], 1, XF_MAX_DIM, &N) || !rt_xf_int(toks[9], 1, XF_MAX_DIM, &V) || !rt_xf_f64(toks[10], &scale))
        PT_REJECT("ERR_PARSE", "PT_XENT: bad N/V/scale");
    W2gPtIn win = {.p0 = N, V, w2gp_f64_bits(scale), 1};
    W2gPtOut wout = {0};
    int64_t vrc = w2gp_as_xent_validate(PT_IN(wargs), PT_IN(win), PT_OUT(wout));
    RtPretrainCtx *cx = rt_pt_validated(st, vrc, "PT_XENT", PT_ERR_ARGS);
    if (!cx) return false;
    W2gPtLaunch plan;
    if (w2gp_as_xent_launch(N, cx->xent_smem_ok, PT_IN(wout), PT_OUT(plan)))
        PT_REJECT("ERR_INVALID_ARG", "PT_XENT: launch grid overflow");
    int flags = plan.flags;
    float fs = (float)scale;
    return PT_LAUNCH(plan.fn ? cx->fn_xent_smem : cx->fn_xent, plan.gx, plan.bx, plan.smem, "PT_XENT",
                     &p[0], &p[1], &p[2], &p[3], &N, &V, &fs, &flags) &&
           PT_LAUNCH(cx->fn_xent_reduce, plan.reduce, 256, 0, "PT_XENT reduce", &p[3], &p[4], &N);
}

/* PT_AR_RANGE: non-capturable. Wait/done event ids order the group lane with other async collectives. */
static bool rt_pt_ar_range(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) PT_REJECT("ERR_CAPTURE", "PT_AR_RANGE is not allowed during CUDA Graph capture");
    int pg_id = 0, sid = 0, wait_eid = 0, done_eid = 0;
    int64_t n = 0;
    if (!rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[5], &n) || n < 0 || !rt_parse_int(toks[7], &sid) ||
        (sid != 0 && sid != 1) || (ntoks >= 9 && (!rt_parse_int(toks[8], &wait_eid) || wait_eid < 0)) ||
        (ntoks >= 10 && (!rt_parse_int(toks[9], &done_eid) || done_eid < 0)))
        PT_REJECT("ERR_PARSE", "PT_AR_RANGE: bad pg/n/stream/wait_eid/done_eid");
    XfArg x;
    if (!rt_xf_arg(st, toks[4], &x, PT_ERR_ARGS) ||
        !rt_xf_need(&x, true, XF_FLOAT, n, "buf", PT_ERR_ARGS))
        return false;
    ncclRedOp_t nop = ncclSum;
    ncclDataType_t ndt = ncclFloat32;
    if (!rt_streams_parse_nccl_op(toks[6], &nop, PT_ERR_ARGS)) return false;
    if (!rt_dtype_to_nccl(x.dt, &ndt)) PT_REJECT("ERR_INVALID_ARG", "PT_AR_RANGE: unsupported dtype");
    RtDistGroup *pg = rt_dist_get_group(pg_id, PT_ERR_ARGS);
    if (!pg) return false;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded)
        PT_REJECT("ERR_INVALID_ARG", "PT_AR_RANGE requires an active nccl process group");
    if (n == 0 && wait_eid == 0 && done_eid == 0) return true;
    /* persist-dist C5: both forms run as a tracked async submission on the group's own comm lane (C2), so
     * every later host wait that depends on it is comm-aware and bounded (C3 H3). Stream 0 joins the lane
     * to the compute stream both ways (stream-ordered with the surrounding kernels); stream 1 queues on
     * the lane only after the optional wait event. n == 0 with events keeps the event ordering (no NCCL op). */
    return rt_streams_lane_allreduce_range(st, pg_id, x.ptr, (size_t)n, x.dt, ndt, nop, wait_eid, done_eid, sid == 0, PT_ERR_ARGS);
}

/* PT_RESOURCES: payload "slots=N graphs=N events=N lists=N groups=N epoch=N" (leak checks). */
static bool rt_pt_resources(RtState *st, char *payload, size_t psz) {
    int graphs = 0, events = 0, lists = 0, groups = 0;
    for (int i = 1; i < RT_MAX_CGRAPHS; ++i) graphs += st->cgraphs[i].in_use ? 1 : 0;
    if (st->streams_state) {
        RtCudaStreamsState *ss = (RtCudaStreamsState *)st->streams_state;
        for (int i = 1; i < RT_MAX_EVENTS; ++i) events += ss->event_used[i] ? 1 : 0;
    }
    if (st->cu.optim_ctx) {
        RtOptimCtx *ocx = (RtOptimCtx *)st->cu.optim_ctx;
        for (int i = 1; i < RT_OPTIM_MAX_LISTS; ++i) lists += ocx->lists[i].in_use ? 1 : 0;
    }
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) groups += rt_dist_group_live(i) ? 1 : 0;
    snprintf(payload, psz, "slots=%d graphs=%d events=%d lists=%d groups=%d epoch=%d", st->active_handles, graphs,
             events, lists, groups, st->epoch_depth);
    return true;
}

/* PT_ROPE_GQA_FWD qkv cos sin Q K V M S Hq Hkv D  and  PT_ROPE_GQA_BWD dQ dK dV cos sin dqkv M S Hq Hkv D */
static bool rt_pt_rope_gqa(RtState *st, bool bwd, char **toks, char *errcode, char *errbuf, size_t errsz) {
    XfArg A[6];
    W2gPtArg wargs[6];
    CUdeviceptr p[6];
    if (!rt_pt_parse_xf(st, toks + 3, 6, A, wargs, p, PT_ERR_ARGS)) return false;
    int M = 0, S = 0, Hq = 0, Hkv = 0, D = 0;
    if (!rt_xf_int(toks[9], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[10], 1, XF_MAX_DIM, &S) ||
        !rt_xf_int(toks[11], 1, 256, &Hq) || !rt_xf_int(toks[12], 1, Hq, &Hkv) || !rt_xf_int(toks[13], 8, 256, &D))
        PT_REJECT("ERR_PARSE", "PT_ROPE_GQA: bad M/S/Hq/Hkv/D (requires D >= 8 and D %% 8 == 0)");
    W2gPtIn win = {.p0 = bwd ? 1 : 0, M, S, Hq, Hkv, D};
    W2gPtOut wout = {0};
    int64_t vrc = w2gp_as_rope_gqa_validate(PT_IN(wargs), PT_IN(win), PT_OUT(wout));
    RtPretrainCtx *cx = rt_pt_validated(st, vrc, bwd ? "PT_ROPE_GQA_BWD" : "PT_ROPE_GQA_FWD", PT_ERR_ARGS);
    if (!cx) return false;
    return PT_LAUNCH(wout.v2 ? cx->fn_rope_gqa_bwd : cx->fn_rope_gqa_fwd, wout.v0, wout.v1, 0,
                     bwd ? "PT_ROPE_GQA_BWD" : "PT_ROPE_GQA_FWD", &p[0], &p[1], &p[2], &p[3], &p[4], &p[5],
                     &M, &S, &Hq, &Hkv, &D);
}

/* Checks eager step/base bounds so history overflow fails closed instead of silently skipping. */
static bool rt_pt_emb_check_hist_eager(RtState *st, CUdeviceptr p_state, CUdeviceptr p_hist,
                                       int max_hist, bool need_pos, const char *verb,
                                       char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing || st->cu.is_mock || !st->cu.cuStreamSynchronize || !st->cu.cuMemcpyDtoH_v2) return true;
    if (st->cu.cuStreamSynchronize(st->cu.stream) != CUDA_SUCCESS)
        PT_REJECT("ERR_CUDA", "%s: stream sync failed before history bounds check", verb);
    uint32_t cur_u32 = 0;
    int ebase = 0;
    if (st->cu.cuMemcpyDtoH_v2(&cur_u32, p_state, sizeof(cur_u32)) != CUDA_SUCCESS ||
        st->cu.cuMemcpyDtoH_v2(&ebase, p_hist, sizeof(ebase)) != CUDA_SUCCESS)
        PT_REJECT("ERR_CUDA", "%s: failed reading history bounds", verb);
    if (!w2gp_as_emb_hist_bounds(cur_u32, ebase, max_hist, need_pos))
        PT_REJECT("ERR_INVALID_ARG", "%s: embedding history overflow (base=%d max_hist=%d); call PT_EMB_LAZY_FLUSH",
                  verb, ebase, max_hist);
    return true;
}

/* PT_EMB_HIST_PUSH state hist lr wd max_hist */
static bool rt_pt_emb_hist_push(RtState *st, char **toks, char *errcode, char *errbuf, size_t errsz) {
    XfArg A[2];
    W2gPtArg wargs[2];
    CUdeviceptr p[2];
    if (!rt_pt_parse_xf(st, toks + 3, 2, A, wargs, p, PT_ERR_ARGS)) return false;
    double lr = 0.0, wd = 0.0;
    int max_hist = 0;
    if (!rt_xf_f64(toks[5], &lr) || !rt_xf_f64(toks[6], &wd) || !rt_xf_int(toks[7], 2, 1 << 20, &max_hist))
        PT_REJECT("ERR_PARSE", "PT_EMB_HIST_PUSH: bad lr/wd/max_hist");
    W2gPtIn win = {.p0 = 0, w2gp_f64_bits(lr), w2gp_f64_bits(wd), w2gp_f64_bits(1.0 - lr * wd), max_hist};
    W2gPtOut wout = {0};
    int64_t rc = w2gp_as_emb_launch(PT_IN(wargs), PT_IN(win), PT_OUT(wout));
    RtPretrainCtx *cx = rt_pt_validated(st, rc, "PT_EMB_HIST_PUSH", PT_ERR_ARGS);
    if (!cx) return false;
    uint64_t hist_h = rt_slot_handle(st, A[1].slot), tstate_h = rt_slot_handle(st, A[0].slot);
    RtEmbHistSlot *es = NULL;
    RtCudaGraph *cap_cg = st->cu.is_capturing ? &st->cgraphs[st->cu.capturing_gid] : NULL;
    if (!cap_cg) {
        es = rt_emb_hist_find(st, hist_h, true);
        if (!es) PT_REJECT("ERR_OOM", "PT_EMB_HIST_PUSH: lazy embedding history tracker table full");
        if (!rt_pt_emb_check_hist_eager(st, p[0], p[1], max_hist, true, "PT_EMB_HIST_PUSH", PT_ERR_ARGS))
            return false;
    }
    W2gPtOut pin = {.v0 = cap_cg ? 1 : 0, cap_cg ? cap_cg->emb_hist_pushes : 0, cap_cg ? (int64_t)cap_cg->emb_hist_handle : 0,
                    cap_cg ? (int64_t)cap_cg->emb_tstate_handle : 0, cap_cg ? cap_cg->emb_hist_cap : 0,
                    (int64_t)hist_h, (int64_t)tstate_h, 0};
    int64_t prc = w8f_pt_emb_hist_push_plan(PT_IN(pin), max_hist, es ? es->rel_steps : 0);
    if (prc) PT_REJECT("ERR_INVALID_ARG", "PT_EMB_HIST_PUSH: %s", prc == -1 ?
        "mismatched embedding history handle/cap within CUDA Graph" : prc == -2 ?
        "CUDA Graph captures >= max_hist pushes without flush (EMB_HIST_FULL)" :
        "lazy embedding history full (EMB_HIST_FULL); call PT_EMB_LAZY_FLUSH");
    float decay = (float)(1.0 - lr * wd);
    if (!PT_LAUNCH(cx->fn_emb_hist_push, wout.v0, wout.v2, 0, "PT_EMB_HIST_PUSH", &p[0], &p[1], &decay, &max_hist)) return false;
    if (cap_cg) {
        cap_cg->emb_hist_handle = hist_h;
        cap_cg->emb_tstate_handle = tstate_h;
        cap_cg->emb_hist_cap = max_hist;
        cap_cg->emb_hist_pushes++;
    } else if (es) {
        es->tstate_handle = tstate_h;
        es->max_hist = max_hist;
        es->rel_steps++;
    }
    return true;
}

/* Catchup and flush share the Adam hyperparameters and history check; only step uses lr/wd and clipping. */
static bool rt_pt_emb_lazy(RtState *st, char **toks, int op, const char *verb, char *errcode, char *errbuf, size_t errsz) {
    bool step = op == 2, flush = op == 3;
    int count = step ? 8 : (flush ? 7 : 10);
    XfArg a[10];
    W2gPtArg views[10];
    CUdeviceptr p[10];
    if (!rt_pt_parse_xf(st, toks + 3, count, a, views, p, PT_ERR_ARGS)) return false;
    char **s = toks + 3 + count;
    int M = 0, D, V, mh = 0;
    double b1, b2, eps, lr = 0, wd = 0, norm = 0;
    if ((!flush && !rt_xf_int(*s++, 1, XF_MAX_DIM, &M)) || !rt_xf_int(*s++, 1, XF_MAX_DIM, &D) ||
        !rt_xf_int(*s++, 1, XF_MAX_DIM, &V) || (step && (!rt_xf_f64(*s++, &lr) || !rt_xf_f64(*s++, &wd))) ||
        !rt_xf_f64(*s++, &b1) || !rt_xf_f64(*s++, &b2) || !rt_xf_f64(*s++, &eps) ||
        (step ? !rt_xf_f64(*s, &norm) : !rt_xf_int(*s, 2, 1 << 20, &mh)))
        PT_REJECT("ERR_PARSE", "%s: bad %s", verb, step ? "hyperparams" : (flush ? "D/V/b1/b2/eps/max_hist" : "M/D/V/b1/b2/eps/max_hist"));
    int64_t lb = w2gp_f64_bits(b1), rb = w2gp_f64_bits(b2), eb = w2gp_f64_bits(eps);
    double decay = 1.0 - lr * wd;
    W2gPtIn in = step ? (W2gPtIn){.p0 = op, M, D, V, w2gp_f64_bits(lr), w2gp_f64_bits(wd), w2gp_f64_bits(decay),
                                  lb, rb, eb, w2gp_f64_bits(norm)}
                      : flush ? (W2gPtIn){.p0 = op, D, V, lb, rb, eb, mh} : (W2gPtIn){.p0 = op, M, D, V, lb, rb, eb, mh};
    W2gPtOut plan;
    int64_t rc = w2gp_as_emb_launch((const uint8_t *)views, count * sizeof(*views), PT_IN(in), PT_OUT(plan));
    RtPretrainCtx *cx = rt_pt_validated(st, rc, verb, PT_ERR_ARGS);
    if (!cx) return false;
    if (plan.v3 >= 0 && !rt_pt_emb_check_hist_eager(st, p[plan.v3], p[plan.v3 + 1], mh, false, verb, PT_ERR_ARGS)) return false;
    float omb1 = (float)(1.0 - b1), fb2 = (float)b2, feps = (float)eps;
    if (plan.v1) {
        if (!PT_LAUNCH(cx->fn_emb_dedup_clear, plan.v1, plan.v2, 0, "PT_EMB_DEDUP_CLEAR", &p[5], &p[6], &M, &V)) return false;
        if (!st->cu.cuMemsetD32Async || st->cu.cuMemsetD32Async(p[6], 0u, 1u, st->cu.stream) != CUDA_SUCCESS)
            PT_REJECT("ERR_CUDA", "PT_EMB_LAZY_CATCHUP: cuMemsetD32Async(uniq[0]) failed");
        return PT_LAUNCH(cx->fn_emb_dedup_mark, plan.v1, plan.v2, 0, "PT_EMB_DEDUP_MARK", &p[4], &p[5], &p[6], &M, &V) &&
               PT_LAUNCH(cx->fn_emb_lazy_catchup, plan.v0, plan.v2, 0, verb, &p[0], &p[1], &p[2], &p[3], &p[6],
                         &p[7], &p[8], &p[9], &M, &D, &V, &omb1, &fb2, &feps, &mh);
    }
    if (!plan.v4) {
        float fd = (float)decay, omb2 = (float)(1.0 - b2), fmn = (float)norm;
        return PT_LAUNCH(cx->fn_emb_lazy_step, plan.v0, plan.v2, 0, verb, &p[0], &p[1], &p[2], &p[3], &p[4], &p[5],
                         &p[6], &p[7], &M, &D, &V, &fd, &omb1, &fb2, &omb2, &feps, &fmn);
    }
    if (!PT_LAUNCH(cx->fn_emb_lazy_flush, plan.v0, plan.v2, 0, verb, &p[0], &p[1], &p[2], &p[3], &p[4],
                   &p[5], &p[6], &D, &V, &omb1, &fb2, &feps, &mh) ||
        !PT_LAUNCH(cx->fn_emb_hist_rebase, plan.v4, 32, 0, "PT_EMB_HIST_REBASE", &p[5], &p[6], &mh)) return false;
    uint64_t hist_h = rt_slot_handle(st, a[6].slot);
    if (st->cu.is_capturing) {
        RtCudaGraph *cap_cg = &st->cgraphs[st->cu.capturing_gid];
        if (cap_cg->emb_hist_handle == hist_h) cap_cg->emb_hist_pushes = 0;
    } else {
        rt_emb_hist_reset_handle(st, hist_h, false);
    }
    return true;
}

/* PT_EMB_HIST_STEPS hist -> returns tracked rel_steps since last flush/reset (O(1), no GPU sync). */
static bool rt_pt_emb_hist_steps(RtState *st, char **toks, char *payload, size_t psz,
                                 char *errcode, char *errbuf, size_t errsz) {
    XfArg a_hist;
    if (!rt_xf_arg(st, toks[3], &a_hist, PT_ERR_ARGS) || !a_hist.present || !a_hist.slot)
        PT_REJECT("ERR_INVALID_ARG", "PT_EMB_HIST_STEPS: invalid hist handle");
    RtEmbHistSlot *es = rt_emb_hist_find(st, rt_slot_handle(st, a_hist.slot), false);
    snprintf(payload, psz, "%d", es ? es->rel_steps : 0);
    return true;
}

/* Returns 1 on success, -1 for a rejected request, and 0 for another verb. */
static int rt_cuda_pretrain_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                         size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (verb[0] != 'P' || verb[1] != 'T' || verb[2] != '_') return 0;
    W2gPtOut vo = {0};
    int64_t vid = w8f_pt_classify_verb((const uint8_t *)verb, (int64_t)strlen(verb), ntoks, PT_OUT(vo));
    if (vid == -2) PT_FAIL("ERR_PARSE", "%s expects %d..%d tokens (got %d)", verb, (int)vo.v1, (int)vo.v2, ntoks);
    int w;
    bool ok;
    switch (vid) {
        case 1: ok = rt_pt_lt_gemm(st, toks, PT_ERR_ARGS); break;
        case 2: ok = rt_pt_ln_bwd(st, toks, ntoks, PT_ERR_ARGS); break;
        case 3: case 4: ok = rt_pt_norm(st, vid == 4, toks, PT_ERR_ARGS); break;
        case 5: ok = rt_pt_sumsq(st, toks, ntoks, PT_ERR_ARGS); break;
        case 6: ok = rt_pt_init(st, toks, PT_ERR_ARGS); break;
        case 7: ok = rt_pt_rope_table(st, toks, PT_ERR_ARGS); break;
        case 8: ok = rt_pt_copy(st, toks, PT_ERR_ARGS); break;
        case 9: ok = rt_pt_norm_bwd(st, toks, ntoks, PT_ERR_ARGS); break;
        case 10: ok = rt_pt_xent(st, toks, PT_ERR_ARGS); break;
        case 11: ok = rt_pt_ar_range(st, toks, ntoks, PT_ERR_ARGS); break;
        case 12: ok = rt_pt_resources(st, payload, psz); break;
        case 13: ok = rt_pt_ctx(st, PT_ERR_ARGS) != NULL; break;
        case 14: ok = rt_cu_aux_fork(st, PT_ERR_ARGS); break;
        case 15:
            if (!rt_xf_int(toks[3], 0, 1, &w)) PT_FAIL("ERR_PARSE", "PT_STREAM_USE expects 0 or 1");
            ok = rt_cu_aux_use(st, w, PT_ERR_ARGS);
            break;
        case 16: ok = rt_cu_aux_join(st, PT_ERR_ARGS); break;
        case 17: case 18: ok = rt_pt_rope_gqa(st, vid == 18, toks, PT_ERR_ARGS); break;
        case 19: ok = rt_pt_emb_hist_push(st, toks, PT_ERR_ARGS); break;
        case 20: case 21: case 22: ok = rt_pt_emb_lazy(st, toks, vid - 19, verb, PT_ERR_ARGS); break;
        case 23: ok = rt_pt_emb_hist_steps(st, toks, payload, psz, PT_ERR_ARGS); break;
        default: return 0;
    }
    return ok ? 1 : -1;
}

#undef PT_IN
#undef PT_OUT
#undef PT_ERR_ARGS
#undef PT_FAIL
#undef PT_REJECT
#undef PT_ZERO
#undef PT_LAUNCH
#undef PT_ERR

#else /* Non-PTX CPU-only build: fail closed with ERR_NO_CUDA on all PT_* verbs (zero helper stubs). */
static inline int rt_cuda_pretrain_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                                size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)rt_streams_lane_allreduce_range;
    (void)rt_fp4_rmsnorm_wide_bf16;
    (void)rt_optim_cgraph_norm_pending;
    (void)st; (void)toks; (void)ntoks; (void)payload; (void)psz;
    if (!verb || strncmp(verb, "PT_", 3) != 0) return 0;
    strcpy(errcode, "ERR_NO_CUDA");
    snprintf(errbuf, errsz, "%s requires generated PTX and W2G leaves", verb);
    return -1;
}
#endif /* ALIEN_ML_HAVE_W2G_LEAVES */

#endif /* ALIEN_ML_RT_CUDA_PRETRAIN_H */
