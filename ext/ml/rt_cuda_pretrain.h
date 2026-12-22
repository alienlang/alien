#ifndef ALIEN_ML_RT_CUDA_PRETRAIN_H
#define ALIEN_ML_RT_CUDA_PRETRAIN_H

/* -------------------------------------------------------------------------
 * 4-GPU LLM pretraining support verbs (Wave 3 stream B2, lib/ml/llm_pretrain_4gpu.aln)
 *
 * Every verb is stream ordered and CUDA-Graph capturable once warmed up eagerly:
 *
 *   PT_PREPARE                         load the PTX module below (before any capture)
 *   PT_LT_GEMM ep A B D M N K ta tb alpha beta bias aux
 *                                      cuBLASLt D[M,N] = epilogue(alpha * op(A) @ op(B) + beta * D)
 *                                      on row-major operands addressed by xform tensor tokens
 *                                      ("<handle>+<element offset>"), so weights can live inside one
 *                                      flat per-layer slot. Reuses the S6 cuBLASLt handle, heuristic
 *                                      cache and autotuner (rt_cublaslt.h). A, B, D (and bias/aux) share
 *                                      one f32 or bf16 dtype; every pointer must be 256-byte aligned.
 *                                      ep: none bias gelu gelu_aux dgelu gelu_bias gelu_aux_bias
 *                                      dgelu_bgrad (GELU is cuBLASLt's tanh approximation).
 *   PT_LN_BWD dy x w dres dx dx2 dw M D eps accum_dw
 *                                      weight-only LayerNorm backward over [M, D] rows with the mean and
 *                                      rstd recomputed from the f32 pre-norm input x: dx (f32) = dres +
 *                                      rstd * (g - mean(g) - xhat * mean(g * xhat)), g = dy * w, plus an
 *                                      optional bf16 copy dx2 and dw (f32, accumulated when accum_dw = 1,
 *                                      zeroed first otherwise). dy and w may be f32 or bf16.
 *   PT_NORM_BWD mode dy x w inv dres dx dx2 dw M D eps accum_dw
 *                                      register-cached LayerNorm (mode ln) / RMSNorm (mode rms) backward for
 *                                      D <= 2048 (warp per row, x row in registers; dw is reduced in a fixed
 *                                      order, per CTA then across CTAs, so it is bit-deterministic);
 *                                      inv = saved f32 inv_rms (rms only, optional: recomputed when 0).
 *                                      The per-CTA dw partial buffer is per CUDA stream (the default
 *                                      stream's is allocated by PT_PREPARE; another stream's by its first
 *                                      eager PT_NORM_BWD, so run one there before capturing on it); replay
 *                                      a captured graph on its capture stream, not concurrently with eager
 *                                      PT_NORM_BWD calls on that stream.
 *   PT_XENT logits tgt dlogits nll loss N V scale
 *                                      two-pass fused cross-entropy (one CTA per row): online max/sum-exp,
 *                                      then dlogits = scale * (softmax - onehot) / N (in place allowed) and
 *                                      nll[row]; loss[0] = mean(nll) reduced in a fixed order
 *   PT_NORM_EXPORT state out           moves a registered S9 optimizer state's pending NO_FINALIZE grad-norm partials
 *                                      (f64 acc_sq, u32 acc_inf) into f64 out[0..1] and re-arms them
 *   PT_NORM_DUMMY in sub z             z[0] = f32(sqrt(in[0] - sub[0])) (NaN when in[1] or sub[1] flags
 *                                      inf/NaN); in/sub are f64[2] (sub may be 0), z is f32[1]
 *   PT_SUMSQ x n buf                   buf[0] += sum(x^2) in f64 and buf[1] = 1 on inf/NaN (x f32|bf16)
 *   PT_ROPE_TABLE cos sin P half theta  NeoX RoPE tables [P, half] in f32 exactly like PyTorch:
 *                                      cos/sin(p * (1 / theta^(j / half)))
 *   PT_COPY dst src n                  stream-ordered copy of n elements between same-dtype token views
 *   PT_AR_RANGE pg token n op stream [wait_eid [done_eid]]
 *                                      in-place NCCL all-reduce of a token range on group pg's comm lane,
 *                                      stream-ordered with the compute stream (0) or queued on the lane after
 *                                      wait_eid (1); done_eid is recorded on the lane after it; not capturable
 *   PT_RESOURCES                       live slots / graphs / events / optimizer lists / process groups /
 *                                      epoch depth (leak checks)
 *   PT_INIT dst R C ld row_off col_off gcols seed scale bias
 *                                      deterministic on-device init of an [R, C] (row stride ld) view:
 *                                      bias + scale * u, u in [-1, 1) hashed from (seed, global index
 *                                      (row_off + r) * gcols + col_off + c), so shards match the full tensor
 *
 * Together NORM_EXPORT / NCCL all-reduce / NORM_DUMMY turn a sharded (ZeRO-1 or tensor-parallel)
 * gradient set into one global clip_grad_norm_: GRAD_NORM(NO_FINALIZE) over the local shard,
 * export, all-reduce(sum) the f64 pair, then a finalizing GRAD_NORM over a one-element list holding
 * z publishes total_norm = |z|, found_inf and clip_coef exactly like a local GRAD_NORM would, and
 * keeps the S9 host step-order bookkeeping intact.
 * ------------------------------------------------------------------------- */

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

/* f32 kernel scalars: a finite double beyond FLT_MAX (e.g. 1e39) would round to +-inf in the launch
 * parameters and turn every output into inf/NaN while the verb reports OK (persist-asan C4 F-P1). */
/* 0x1.ffffffp127 = FLT_MAX + half an f32 ulp: the smallest magnitude that rounds to inf (ties go to even, i.e. up). */
#define RT_PT_F32_OK(v) (isfinite(v) && fabs(v) < 0x1.ffffffp127)

#define PT_PARSE_ARGS(n)                                                                  \
    XfArg A[8];                                                                           \
    memset(A, 0, sizeof(A));                                                              \
    for (int ai = 0; ai < (n) && ai < 8; ++ai)                                            \
        if (!rt_xf_arg(st, toks[3 + ai], &A[ai], errcode, errbuf, errsz)) return false;

#define RT_PT_MAX_PART 32 /* > 15 user + default + comm streams, with STREAM_FREE churn reclaimed */

typedef struct {
    CUmodule mod;
    CUfunction fn_ln_bwd, fn_norm_export, fn_norm_dummy, fn_sumsq, fn_sumsq_part, fn_sumsq_fin, fn_init, fn_rope;
    CUfunction fn_norm_k[6], fn_rms_vec4_k24, fn_xent, fn_xent_smem, fn_xent_reduce, fn_dw_reduce;
    CUfunction fn_rope_gqa_fwd, fn_rope_gqa_bwd;
    CUfunction fn_emb_hist_push, fn_emb_hist_rebase, fn_emb_dedup_clear, fn_emb_dedup_mark;
    CUfunction fn_emb_lazy_catchup, fn_emb_lazy_step, fn_emb_lazy_flush;
    bool xent_smem_ok;
    /* Per-CTA dw partial rows of PT_NORM_BWD (part_rows x 2048 f32), one buffer per CUDA stream: a single
     * shared buffer let PT_NORM_BWD calls on two streams overwrite each other's partials (silently wrong dw).
     * Eager calls and captured graphs never share a buffer (C4 X-6): the driver can hand a destroyed stream's
     * CUstream to the next STREAM_CREATE, so a fresh stream found the dead stream's entry and its eager calls
     * raced replays of graphs captured there. ptr is eager-only; a capture promotes it to gptr. */
    struct {
        CUstream stream;
        CUdeviceptr ptr;   /* eager partials of this stream, never baked into a graph */
        CUdeviceptr gptr;  /* partials of every graph captured on this stream */
        RtGraphUses guses; /* captures that baked gptr in (C4 X-1) */
    } part[RT_PT_MAX_PART];
    int n_part;
    int part_rows;
    CUdeviceptr gretired[RT_PT_MAX_PART]; /* graph partials of entries handed to another stream */
    RtGraphUses gretired_uses[RT_PT_MAX_PART];
    int n_gretired;
    int sumsq_cap; /* per-stream deterministic PT_SUMSQ scratch: sumsq_cap f64 sums + sumsq_cap u32 flags */
} RtPretrainCtx;

#define RT_PT_PART_COLS 8192u /* dw partial row width: max D of PT_NORM_BWD / deterministic PT_LN_BWD */

/* Bytes of one stream's partial buffer: part_rows x RT_PT_PART_COLS f32 dw partials, then the deterministic
 * PT_SUMSQ scratch (sumsq_cap f64 partial sums + sumsq_cap u32 non-finite flags). Every user runs in stream
 * order on the buffer's own stream, so the regions never race (persist-asan C4 X-6 per-stream rule). */
static size_t rt_pt_part_bytes(const RtPretrainCtx *cx) {
    return (size_t)cx->part_rows * RT_PT_PART_COLS * sizeof(float) + (size_t)cx->sumsq_cap * sizeof(double) +
           (size_t)cx->sumsq_cap * sizeof(unsigned int);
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

/* Outside capture: frees retired graph partials no live graph can replay into, and demotes an unreferenced
 * graph buffer back to eager use (or frees it when the stream already has an eager buffer). cuMemFree waits
 * for queued work; CGRAPH_FREE / LRU eviction synchronized every replay of a graph that is gone. */
static void rt_pt_reclaim(RtState *st, RtPretrainCtx *cx) {
    for (int i = 0; i < cx->n_gretired;) {
        if (rt_cgraph_uses_live(st, cx->gretired_uses[i])) {
            ++i;
            continue;
        }
        rt_cuda_free_quiesced(st, cx->gretired[i]);
        cx->gretired[i] = cx->gretired[cx->n_gretired - 1];
        cx->gretired_uses[i] = cx->gretired_uses[cx->n_gretired - 1];
        cx->n_gretired--;
    }
    for (int i = 0; i < cx->n_part; ++i) {
        if (!cx->part[i].gptr || rt_cgraph_uses_live(st, cx->part[i].guses)) continue;
        if (cx->part[i].ptr) rt_cuda_free_quiesced(st, cx->part[i].gptr);
        else cx->part[i].ptr = cx->part[i].gptr;
        cx->part[i].gptr = 0;
        cx->part[i].guses = (RtGraphUses){0, 0};
    }
}

/* The current stream's PT_NORM_BWD partial buffer. Eager calls get the stream's eager buffer, allocated on first
 * use (never during capture). A capture uses the stream's graph buffer, promoted from the eager buffer that
 * CGRAPH_BEGIN synchronized, so a stream must run one eager PT_NORM_BWD before capturing it there. Entries of
 * destroyed streams are handed to new streams; a graph buffer still referenced by a live graph is retired first
 * (C4 X-1: any live graph used to block reuse, so 31 stream cycles under one unrelated long-lived graph ended in
 * ERR_OOM for the rest of the session). */
static CUdeviceptr rt_pt_part(RtState *st, RtPretrainCtx *cx, char *errcode, char *errbuf, size_t errsz) {
    int e = -1;
    for (int i = 0; i < cx->n_part && e < 0; ++i)
        if ((cx->part[i].ptr || cx->part[i].gptr) && cx->part[i].stream == st->cu.stream) e = i;
    if (st->cu.is_capturing) {
        if (e < 0) {
            PT_ERR("ERR_CAPTURE", "PT_NORM_BWD/PT_LN_BWD/PT_SUMSQ: run one eagerly on this stream before CUDA Graph capture");
            return 0;
        }
        if (!cx->part[e].gptr) {
            cx->part[e].gptr = cx->part[e].ptr;
            cx->part[e].ptr = 0;
            cx->part[e].guses = (RtGraphUses){0, 0};
        }
        rt_cgraph_note_use(st, &cx->part[e].guses);
        return cx->part[e].gptr;
    }
    rt_pt_reclaim(st, cx);
    if (e < 0) {
        for (int i = 0; i < cx->n_part && e < 0; ++i) {
            if (!cx->part[i].ptr && !cx->part[i].gptr) {
                e = i;
            } else if (!rt_pt_stream_live(st, cx->part[i].stream) &&
                       (!cx->part[i].gptr || cx->n_gretired < RT_PT_MAX_PART)) {
                /* STREAM_FREE synchronized the dead stream: its eager buffer is idle and keeps serving here. */
                if (cx->part[i].gptr) {
                    cx->gretired[cx->n_gretired] = cx->part[i].gptr;
                    cx->gretired_uses[cx->n_gretired++] = cx->part[i].guses;
                    cx->part[i].gptr = 0;
                    cx->part[i].guses = (RtGraphUses){0, 0};
                }
                e = i;
            }
        }
        if (e < 0) {
            if (cx->n_part >= RT_PT_MAX_PART) {
                PT_ERR("ERR_OOM", "PT_NORM_BWD used on too many streams (max %d)", RT_PT_MAX_PART);
                return 0;
            }
            e = cx->n_part++;
        }
        cx->part[e].stream = st->cu.stream;
    }
    if (cx->part[e].ptr) return cx->part[e].ptr;
    CUdeviceptr p = 0;
    if (st->cu.cuMemAlloc_v2(&p, rt_pt_part_bytes(cx)) != CUDA_SUCCESS || !p) {
        PT_ERR("ERR_OOM", "pretrain dw partial buffer allocation failed");
        return 0;
    }
    cx->part[e].ptr = p;
    return p;
}

/* Loads the module once (never during capture: module loads are not capturable). */
static RtPretrainCtx *rt_pt_ctx(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.pretrain) return (RtPretrainCtx *)st->cu.pretrain;
    if (!st->is_cuda || !st->cu.loaded) {
        PT_ERR("ERR_NO_CUDA", "pretrain verbs require a CUDA session");
        return NULL;
    }
    if (st->cu.is_capturing) {
        PT_ERR("ERR_CAPTURE", "run PT_PREPARE (or one eager pretrain verb) before CUDA Graph capture");
        return NULL;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)rt_cuda_pretrain_teardown;
    PT_ERR("ERR_NO_CUDA", "pretrain built without generated PTX overlay");
    return NULL;
#else
    RtPretrainCtx *cx = (RtPretrainCtx *)calloc(1, sizeof(*cx));
    if (!cx) {
        PT_ERR("ERR_OOM", "pretrain ctx alloc failed");
        return NULL;
    }
    CUresult r = st->cu.cuModuleLoadDataEx(&cx->mod, RT_CUDA_PRETRAIN_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !cx->mod) {
        free(cx);
        PT_ERR("ERR_CUDA", "cuModuleLoadDataEx(pretrain) failed: %d", (int)r);
        return NULL;
    }
    static const char *const names[] = {"alien_pt_ln_bwd", "alien_pt_norm_export", "alien_pt_norm_dummy",
                                        "alien_pt_sumsq", "alien_pt_sumsq_part", "alien_pt_sumsq_fin",
                                        "alien_pt_init", "alien_pt_rope_table"};
    CUfunction *fns[] = {&cx->fn_ln_bwd, &cx->fn_norm_export, &cx->fn_norm_dummy, &cx->fn_sumsq,
                         &cx->fn_sumsq_part, &cx->fn_sumsq_fin, &cx->fn_init, &cx->fn_rope};
    for (size_t i = 0; i < sizeof(names) / sizeof(names[0]); ++i) {
        if (st->cu.cuModuleGetFunction(fns[i], cx->mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(cx->mod);
            free(cx);
            PT_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", names[i]);
            return NULL;
        }
    }
    static const char *const knames[6] = {"alien_pt_norm_bwd_k4", "alien_pt_norm_bwd_k8", "alien_pt_norm_bwd_k16",
                                          "alien_pt_norm_bwd_k24", "alien_pt_norm_bwd_k32", "alien_pt_norm_bwd_k64"};
    for (int i = 0; i < 9; ++i) {
        CUfunction *f = i < 6 ? &cx->fn_norm_k[i] : (i == 6 ? &cx->fn_xent : (i == 7 ? &cx->fn_xent_reduce : &cx->fn_dw_reduce));
        const char *nm = i < 6 ? knames[i] : (i == 6 ? "alien_pt_xent" : (i == 7 ? "alien_pt_xent_reduce" : "alien_pt_dw_reduce"));
        if (st->cu.cuModuleGetFunction(f, cx->mod, nm) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(cx->mod);
            free(cx);
            PT_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", nm);
            return NULL;
        }
    }
    if (st->cu.cuModuleGetFunction(&cx->fn_rms_vec4_k24, cx->mod, "alien_pt_rms_bwd_vec4_k24") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&cx->fn_xent_smem, cx->mod, "alien_pt_xent_smem") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&cx->fn_rope_gqa_fwd, cx->mod, "alien_pt_rope_gqa_fwd_v4") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&cx->fn_rope_gqa_bwd, cx->mod, "alien_pt_rope_gqa_bwd_v4") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&cx->fn_emb_hist_push, cx->mod, "alien_pt_emb_hist_push") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&cx->fn_emb_hist_rebase, cx->mod, "alien_pt_emb_hist_rebase") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&cx->fn_emb_dedup_clear, cx->mod, "alien_pt_emb_dedup_clear") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&cx->fn_emb_dedup_mark, cx->mod, "alien_pt_emb_dedup_mark") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&cx->fn_emb_lazy_catchup, cx->mod, "alien_pt_emb_lazy_catchup") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&cx->fn_emb_lazy_step, cx->mod, "alien_pt_emb_lazy_step") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&cx->fn_emb_lazy_flush, cx->mod, "alien_pt_emb_lazy_flush") != CUDA_SUCCESS) {
        st->cu.cuModuleUnload(cx->mod);
        free(cx);
        PT_ERR("ERR_CUDA", "cuModuleGetFunction(pretrain fast entries) failed");
        return NULL;
    }
    if (st->cu.cuFuncSetAttribute &&
        st->cu.cuFuncSetAttribute(cx->fn_xent_smem, 8 /* MAX_DYNAMIC_SHARED_SIZE_BYTES */, 131072) == CUDA_SUCCESS) {
        (void)st->cu.cuFuncSetAttribute(cx->fn_xent_smem, 9 /* PREFERRED_SHARED_MEMORY_CARVEOUT */, 100);
        cx->xent_smem_ok = true;
    }
    int sms = st->cu.xform_sm_count > 0 ? st->cu.xform_sm_count : 108;
    cx->part_rows = 2 * sms;
    cx->sumsq_cap = 4 * sms;
    /* The default stream's partial buffer is allocated up front, so PT_PREPARE keeps warming it for capture. */
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    cx->part[0].stream = ss ? ss->default_stream : st->cu.stream;
    if (st->cu.cuMemAlloc_v2(&cx->part[0].ptr, rt_pt_part_bytes(cx)) != CUDA_SUCCESS) {
        st->cu.cuModuleUnload(cx->mod);
        free(cx);
        PT_ERR("ERR_OOM", "pretrain partial buffer allocation failed");
        return NULL;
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
#endif
}

/* True iff two device byte ranges [a0, a0 + ab) and [b0, b0 + bb) overlap. */
static bool rt_pt_bytes_overlap(CUdeviceptr a0, uint64_t ab, CUdeviceptr b0, uint64_t bb) {
    if (!a0 || !b0 || ab == 0 || bb == 0) return false;
    uint64_t ua = (uint64_t)a0, ub = (uint64_t)b0;
    return (ua <= ub) ? ((ub - ua) < ab) : ((ua - ub) < bb);
}

static bool rt_pt_launch(RtState *st, CUfunction fn, unsigned gx, unsigned bx, unsigned smem, void **params,
                         const char *what, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, bx, 1u, 1u, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        PT_ERR("ERR_CUDA", "%s launch failed: %d", what, (int)r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

/* Parses the PT_LT_GEMM epilogue name into the cuBLASLt epilogue value and its operand needs. */
static bool rt_pt_epilogue(const char *name, RtLtEpilogue *ep, bool *bias_in, bool *bias_out, bool *aux_in,
                           bool *aux_out) {
    static const struct {
        const char *name;
        unsigned ep;
        bool bias_in, bias_out, aux_in, aux_out;
    } t[] = {
        {"none", 1u, false, false, false, false},          {"bias", 4u, true, false, false, false},
        {"gelu", 32u, false, false, false, false},         {"gelu_aux", 160u, false, false, false, true},
        {"dgelu", 192u, false, false, true, false},        {"gelu_bias", 36u, true, false, false, false},
        {"gelu_aux_bias", 164u, true, false, false, true}, {"dgelu_bgrad", 208u, false, true, true, false},
    };
    for (size_t i = 0; i < sizeof(t) / sizeof(t[0]); ++i) {
        if (strcmp(t[i].name, name) == 0) {
            *ep = (RtLtEpilogue)t[i].ep;
            *bias_in = t[i].bias_in;
            *bias_out = t[i].bias_out;
            *aux_in = t[i].aux_in;
            *aux_out = t[i].aux_out;
            return true;
        }
    }
    return false;
}

/* PT_LT_GEMM ep A B D M N K ta tb alpha beta bias aux */
static bool rt_pt_lt_gemm(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 13) {
        PT_ERR("ERR_PARSE", "PT_LT_GEMM expects ep A B D M N K ta tb alpha beta bias aux");
        return false;
    }
    RtLtKey key;
    memset(&key, 0, sizeof(key));
    bool bias_in = false, bias_out = false, aux_in = false, aux_out = false;
    if (!rt_pt_epilogue(toks[3], &key.ep, &bias_in, &bias_out, &aux_in, &aux_out)) {
        PT_ERR("ERR_PARSE", "PT_LT_GEMM: unknown epilogue '%s'", toks[3]);
        return false;
    }
    XfArg a, b, d, bias, aux;
    if (!rt_xf_arg(st, toks[4], &a, errcode, errbuf, errsz) || !rt_xf_arg(st, toks[5], &b, errcode, errbuf, errsz) ||
        !rt_xf_arg(st, toks[6], &d, errcode, errbuf, errsz) || !rt_xf_arg(st, toks[14], &bias, errcode, errbuf, errsz) ||
        !rt_xf_arg(st, toks[15], &aux, errcode, errbuf, errsz))
        return false;
    double alpha = 0.0, beta = 0.0;
    if (!rt_xf_int(toks[7], 1, XF_MAX_DIM, &key.m) || !rt_xf_int(toks[8], 1, XF_MAX_DIM, &key.n) ||
        !rt_xf_int(toks[9], 1, XF_MAX_DIM, &key.k) || !rt_xf_int(toks[10], 0, 1, &key.ta) ||
        !rt_xf_int(toks[11], 0, 1, &key.tb) || !rt_xf_f64(toks[12], &alpha) || !rt_xf_f64(toks[13], &beta) ||
        !RT_PT_F32_OK(alpha) || !RT_PT_F32_OK(beta)) {
        PT_ERR("ERR_PARSE", "PT_LT_GEMM: bad M/N/K/ta/tb/alpha/beta");
        return false;
    }
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) {
        PT_ERR("ERR_UNSUPPORTED", "PT_LT_GEMM requires a physical CUDA backend");
        return false;
    }
    if (!a.present || (a.dt != DT_F32 && a.dt != DT_BF16)) {
        PT_ERR("ERR_DTYPE", "PT_LT_GEMM: A must be an f32 or bf16 CUDA tensor");
        return false;
    }
    key.dtype = a.dt;
    int mask = key.dtype == DT_F32 ? XF_F32 : XF_BF16;
    int64_t mk = (int64_t)key.m * key.k, kn = (int64_t)key.k * key.n, mn = (int64_t)key.m * key.n;
    int64_t aux_ld = (aux_in || aux_out) ? (((int64_t)key.n + 7) & ~INT64_C(7)) : 0;
    int64_t aux_len = (int64_t)key.m * aux_ld;
    if (!rt_xf_need(&a, true, mask, mk, "A", errcode, errbuf, errsz) ||
        !rt_xf_need(&b, true, mask, kn, "B", errcode, errbuf, errsz) ||
        !rt_xf_need(&d, true, mask, mn, "D", errcode, errbuf, errsz) ||
        !rt_xf_need(&bias, bias_in || bias_out, mask, key.n, "bias", errcode, errbuf, errsz) ||
        !rt_xf_need(&aux, aux_in || aux_out, mask, aux_len, "aux", errcode, errbuf, errsz))
        return false;
    if ((!(bias_in || bias_out) && bias.present) || (!(aux_in || aux_out) && aux.present)) {
        PT_ERR("ERR_INVALID_ARG", "PT_LT_GEMM: epilogue '%s' takes no %s operand", toks[3], bias.present ? "bias" : "aux");
        return false;
    }
    const XfArg *ops[5] = {&a, &b, &d, &bias, &aux};
    for (int i = 0; i < 5; ++i) {
        if (ops[i]->present && (ops[i]->ptr % 256u) != 0) {
            PT_ERR("ERR_INVALID_ARG", "PT_LT_GEMM: operand %d is not 256-byte aligned", i);
            return false;
        }
    }
    /* Outputs (D, and bias/aux when written) must not overlap any other operand. */
    int64_t ext[5] = {mk, kn, mn, key.n, aux_len};
    bool writes[5] = {false, false, true, bias_out, aux_out};
    for (int i = 0; i < 5; ++i) {
        if (!writes[i] || !ops[i]->present) continue;
        for (int j = 0; j < 5; ++j) {
            if (j == i || !ops[j]->present) continue;
            if (rt_xf_overlaps(ops[i], ext[i], ops[j], ext[j])) {
                PT_ERR("ERR_INVALID_ARG", "PT_LT_GEMM: output operand %d overlaps operand %d", i, j);
                return false;
            }
        }
    }
    if (beta != 0.0 && key.ep != (RtLtEpilogue)1u && key.ep != (RtLtEpilogue)4u) {
        PT_ERR("ERR_INVALID_ARG", "PT_LT_GEMM: beta != 0 is only supported with the none/bias epilogues");
        return false;
    }
    if (!st->cublaslt && !st->cu.is_capturing && !rt_cublaslt_init(st, errbuf, errsz)) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        return false;
    }
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt) {
        PT_ERR("ERR_CAPTURE", "cuBLASLt is not initialized; run PT_LT_GEMM once before CUDA Graph capture");
        return false;
    }
    /* Slot views of the token pointers for the S6 helpers (with full dtype/numel metadata). */
    size_t esz = rt_dtype_size(key.dtype);
    RtSlot va = {.in_use = true, .is_cuda = true, .dtype = key.dtype, .dev_ptr = a.ptr,
                 .numel = mk, .nbytes = (size_t)mk * esz, .alloc_bytes = (size_t)mk * esz};
    RtSlot vb = {.in_use = true, .is_cuda = true, .dtype = key.dtype, .dev_ptr = b.ptr,
                 .numel = kn, .nbytes = (size_t)kn * esz, .alloc_bytes = (size_t)kn * esz};
    RtSlot vbias = {.in_use = bias.present, .is_cuda = true, .dtype = key.dtype, .dev_ptr = bias.ptr,
                    .numel = key.n, .nbytes = (size_t)key.n * esz, .alloc_bytes = (size_t)key.n * esz};
    RtSlot vaux = {.in_use = aux.present, .is_cuda = true, .dtype = key.dtype, .dev_ptr = aux.ptr,
                   .numel = aux_len, .nbytes = (size_t)aux_len * esz, .alloc_bytes = (size_t)aux_len * esz};
    RtSlot *pbias = bias.present ? &vbias : NULL, *paux = aux.present ? &vaux : NULL;
    RtLtEntry *hit = NULL, *oldest = &lt->entries[0];
    for (int i = 0; i < RT_LT_CACHE_SIZE; ++i) {
        RtLtEntry *e = &lt->entries[i];
        if (e->used && rt_lt_key_equal(e->key, key)) {
            hit = e;
            break;
        }
        if (e->used < oldest->used) oldest = e;
    }
    if (!hit && st->cu.is_capturing) {
        PT_ERR("ERR_CAPTURE", "PT_LT_GEMM shape is cold; run it once before CUDA Graph capture");
        return false;
    }
    /* Split-K partials and the autotuner's trial outputs live in the current stream's cuBLASLt workspace
     * (persist-asan C2 per-stream RtLtStreamWs): one workspace shared by every stream let PT_LT_GEMMs on two
     * S11 streams (or one racing an LT_GEMM) add up each other's partial sums. */
    RtLtStreamWs *sw = rt_lt_stream_ws(st, errcode, errbuf, errsz);
    if (!sw) return false;
    if (!hit) {
        const RtSlot *heur_only = rt_lt_should_tune_now(st, false) ? NULL : &va;
        if (!rt_lt_entry_prepare_ex(st, sw, oldest, key, &va, &vb, heur_only, pbias, paux, aux_ld,
                                    errcode, errbuf, errsz))
            return false;
        hit = oldest;
        if (!hit->tune_done) hit->hot_calls = 1;
    } else if (!rt_lt_maybe_tune_hot(st, sw, hit, false, &va, &vb, NULL, pbias, paux, errcode, errbuf, errsz)) {
        return false;
    }
    /* Zero-extra-VRAM in-place autotuning for beta == 0 forward shapes (covers > 128 MiB outputs like lm_head). */
    if (!hit->tune_done && !st->cu.is_capturing && beta == 0.0 && rt_lt_ep_forward(key.ep) &&
        st->cu.has_batch_events && !rt_sym_gemm_no_stall_cache(st) &&
        (double)key.m * (double)key.n * (double)key.k >= 1.0e8) {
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
                const float fa_t = (float)alpha, fb_t = 0.0f;
                void *out_t = (void *)(uintptr_t)d.ptr;
                for (int ci = 0; ci < cnt; ++ci) score[ci] = INFINITY;
                for (int ci = 0; ci < cnt; ++ci) {
                    if (cands[ci].state != CUBLAS_STATUS_SUCCESS || cands[ci].workspace_size > RT_LT_WORKSPACE_BYTES)
                        continue;
                    for (int w = 0; w < 6; ++w)
                        (void)lt->matmul(lt->handle, hit->op, &fa_t, (const void *)(uintptr_t)b.ptr, hit->first,
                                         (const void *)(uintptr_t)a.ptr, hit->second, &fb_t, out_t, hit->out, out_t,
                                         hit->out, &cands[ci].algo, (void *)(uintptr_t)sw->workspace,
                                         cands[ci].workspace_size, st->cu.stream);
                    (void)st->cu.cuStreamSynchronize(st->cu.stream);
                    break;
                }
                const int nreps = ((double)key.m * (double)key.n * (double)key.k >= 1.0e11) ? 6 : 4;
                for (int pass = 0; pass < 2; ++pass) {
                    for (int k = 0; k < cnt; ++k) {
                        int ci = pass == 0 ? k : (cnt - 1 - k);
                        if (cands[ci].state != CUBLAS_STATUS_SUCCESS || cands[ci].workspace_size > RT_LT_WORKSPACE_BYTES)
                            continue;
                        if (pass == 1 && !isfinite(score[ci])) continue;
                        cublasStatus_t ts = CUBLAS_STATUS_SUCCESS;
                        for (int w = 0; w < 3 && ts == CUBLAS_STATUS_SUCCESS; ++w)
                            ts = lt->matmul(lt->handle, hit->op, &fa_t, (const void *)(uintptr_t)b.ptr, hit->first,
                                            (const void *)(uintptr_t)a.ptr, hit->second, &fb_t, out_t, hit->out, out_t,
                                            hit->out, &cands[ci].algo, (void *)(uintptr_t)sw->workspace,
                                            cands[ci].workspace_size, st->cu.stream);
                        float ms = INFINITY;
                        if (ts == CUBLAS_STATUS_SUCCESS &&
                            st->cu.cuEventRecord(st->cu.ev_start, st->cu.stream) == CUDA_SUCCESS) {
                            for (int r = 0; r < nreps && ts == CUBLAS_STATUS_SUCCESS; ++r)
                                ts = lt->matmul(lt->handle, hit->op, &fa_t, (const void *)(uintptr_t)b.ptr, hit->first,
                                                (const void *)(uintptr_t)a.ptr, hit->second, &fb_t, out_t, hit->out,
                                                out_t, hit->out, &cands[ci].algo, (void *)(uintptr_t)sw->workspace,
                                                cands[ci].workspace_size, st->cu.stream);
                            if (ts == CUBLAS_STATUS_SUCCESS &&
                                st->cu.cuEventRecord(st->cu.ev_stop, st->cu.stream) == CUDA_SUCCESS &&
                                st->cu.cuEventSynchronize(st->cu.ev_stop) == CUDA_SUCCESS) {
                                (void)st->cu.cuEventElapsedTime(&ms, st->cu.ev_start, st->cu.ev_stop);
                            }
                        }
                        if (pass == 0) score[ci] = isfinite(ms) ? ms : INFINITY;
                        else score[ci] = isfinite(ms) ? (score[ci] + ms) : INFINITY;
                    }
                }
                int best = -1;
                float best_ms = INFINITY;
                for (int ci = 0; ci < cnt; ++ci) {
                    if (isfinite(score[ci]) && (best < 0 || score[ci] < best_ms)) { best = ci; best_ms = score[ci]; }
                }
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
        const float fa = (float)alpha, fb = (float)beta;
        void *out = (void *)(uintptr_t)d.ptr;
        status = lt->matmul(lt->handle, hit->op, &fa, (const void *)(uintptr_t)b.ptr, hit->first,
                            (const void *)(uintptr_t)a.ptr, hit->second, &fb, out, hit->out, out, hit->out,
                            &hit->algo, (void *)(uintptr_t)sw->workspace, hit->workspace_size, st->cu.stream);
    }
    if (status != CUBLAS_STATUS_SUCCESS) {
        PT_ERR("ERR_CUDA", "PT_LT_GEMM cublasLtMatmul failed: status=%d", (int)status);
        return false;
    }
    st->cublas_calls++;
    return true;
}

/* PT_LN_BWD dy x w dres dx dx2 dw M D eps accum_dw */
static bool rt_pt_ln_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 11) {
        PT_ERR("ERR_PARSE", "PT_LN_BWD expects dy x w dres dx dx2 dw M D eps accum_dw");
        return false;
    }
    PT_PARSE_ARGS(7)
    int M = 0, D = 0, accum = 0;
    double eps = 0.0;
    if (!rt_xf_int(toks[10], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[11], 1, 8192, &D) ||
        !rt_xf_f64(toks[12], &eps) || !(eps >= 0.0) || !RT_PT_F32_OK(eps) || !rt_xf_int(toks[13], 0, 1, &accum)) {
        PT_ERR("ERR_PARSE", "PT_LN_BWD: bad M/D (D <= 8192)/eps/accum");
        return false;
    }
    int64_t MD = (int64_t)M * D;
    if (!rt_xf_need(&A[0], true, XF_FLOAT, MD, "dy", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_F32, MD, "x", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_FLOAT, D, "w", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], false, XF_F32, MD, "dres", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], true, XF_F32, MD, "dx", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[5], false, XF_BF16, MD, "dx2", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[6], false, XF_F32, D, "dw", errcode, errbuf, errsz))
        return false;
    /* dx may alias dres exactly (in-place residual-gradient update); nothing else may overlap outputs. */
    const XfArg *outs[3] = {&A[4], &A[5], &A[6]};
    int64_t no[3] = {MD, MD, D};
    for (int i = 0; i < 3; ++i) {
        if (!outs[i]->present) continue;
        for (int j = 0; j < 7; ++j) {
            if (&A[j] == outs[i] || !A[j].present) continue;
            int64_t ej = (j == 2 || j == 6) ? D : MD;
            if (!rt_xf_overlaps(outs[i], no[i], &A[j], ej)) continue;
            if (i == 0 && j == 3 && A[3].ptr == A[4].ptr) continue;
            PT_ERR("ERR_INVALID_ARG", "PT_LN_BWD: output %d overlaps tensor %d", i, j);
            return false;
        }
    }
    RtPretrainCtx *cx = rt_pt_ctx(st, errcode, errbuf, errsz);
    if (!cx) return false;
    const bool det_dw = A[6].present && st->deterministic;
    CUdeviceptr det_part = 0;
    if (det_dw && !(det_part = rt_pt_part(st, cx, errcode, errbuf, errsz))) return false;
    if (A[6].present && !accum && !rt_xf_memset0(st, &A[6], D, errcode, errbuf, errsz)) return false;
    int flags = (A[0].dt == DT_BF16 ? 1 : 0) | (A[2].dt == DT_BF16 ? 2 : 0) | (A[6].present ? 4 : 0) | (det_dw ? 8 : 0);
    float feps = (float)eps;
    CUdeviceptr p[7];
    for (int i = 0; i < 7; ++i) p[i] = rt_xf_p(&A[i]);
    CUdeviceptr dw_arg = det_dw ? det_part : p[6];
    void *params[11] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &dw_arg, &M, &D, &feps, &flags};
    int64_t groups = ((int64_t)M + 7) / 8;
    int64_t cap = cx->part_rows;
    int gx_i = (int)(groups < cap ? groups : cap);
    unsigned gx = (unsigned)gx_i;
    unsigned smem = A[6].present ? (unsigned)D * 4u : 0u;
    if (!rt_pt_launch(st, cx->fn_ln_bwd, gx, 256u, smem, params, "PT_LN_BWD", errcode, errbuf, errsz)) return false;
    if (!det_dw) return true;
    void *rparams[4] = {&dw_arg, &gx_i, &D, &p[6]};
    return rt_pt_launch(st, cx->fn_dw_reduce, (unsigned)((D + 255) / 256), 256u, 0u, rparams, "PT_LN_BWD dw reduce",
                        errcode, errbuf, errsz);
}

/* Resolves a raw slot handle that must be a CUDA slot of dtype dt with at least n elements. */
static RtSlot *rt_pt_slot(RtState *st, const char *tok, RtDtype dt, int64_t n, const char *name,
                          char *errcode, char *errbuf, size_t errsz) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) {
        PT_ERR("ERR_PARSE", "%s: bad handle '%s'", name, tok);
        return NULL;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->dev_ptr || s->dtype != dt || s->numel < n) {
        PT_ERR("ERR_INVALID_ARG", "%s: needs a live CUDA slot of dtype %d with >= %" PRId64 " elements", name, (int)dt, n);
        return NULL;
    }
    return s;
}

/* PT_NORM_EXPORT state out | PT_NORM_DUMMY in sub z */
static bool rt_pt_norm(RtState *st, bool dummy, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != (dummy ? 6 : 5)) {
        PT_ERR("ERR_PARSE", dummy ? "PT_NORM_DUMMY expects in sub z" : "PT_NORM_EXPORT expects state out");
        return false;
    }
    RtPretrainCtx *cx = rt_pt_ctx(st, errcode, errbuf, errsz);
    if (!cx) return false;
    if (!dummy) {
        uint64_t sh = 0;
        RtSlot *state = (rt_parse_u64(toks[3], &sh) ? rt_lookup_any(st, sh) : NULL);
        if (!state || !state->is_cuda || !state->dev_ptr || state->dtype != DT_F32 || state->numel < 64) {
            PT_ERR("ERR_INVALID_ARG", "state: needs a live CUDA f32[>=64] slot"); return false;
        }
        RtSlot *out = rt_pt_slot(st, toks[4], DT_F64, 2, "out", errcode, errbuf, errsz);
        if (!out) return false;
        if ((state->dev_ptr & 7u) != 0) {
            PT_ERR("ERR_INVALID_ARG", "PT_NORM_EXPORT: state must be 8-byte aligned");
            return false;
        }
        if (state == out || rt_pt_bytes_overlap(state->dev_ptr, 16u, out->dev_ptr, 16u)) {
            PT_ERR("ERR_INVALID_ARG", "PT_NORM_EXPORT: state and out alias");
            return false;
        }
        /* Only a registered S9 state with NO_FINALIZE partials pending may be exported; the finalizing
         * GRAD_NORM over the one-element z list then closes the norm round. */
        RtOptimCtx *ocx = (RtOptimCtx *)st->cu.optim_ctx;
        RtOptimStateReg *reg = NULL;
        for (int i = 0; ocx && i < RT_OPTIM_MAX_STATES; ++i) {
            if (ocx->states[i].h == sh) {
                reg = &ocx->states[i];
                break;
            }
        }
        if (!rt_optim_cgraph_norm_pending(st, reg, false, errcode, errbuf, errsz)) return false;
        CUdeviceptr ps = state->dev_ptr, po = out->dev_ptr;
        void *params[2] = {&ps, &po};
        if (!rt_pt_launch(st, cx->fn_norm_export, 1u, 32u, 0u, params, "PT_NORM_EXPORT", errcode, errbuf, errsz))
            return false;
        return rt_optim_cgraph_norm_pending(st, reg, true, errcode, errbuf, errsz);
    }
    RtSlot *in = rt_pt_slot(st, toks[3], DT_F64, 2, "in", errcode, errbuf, errsz);
    if (!in) return false;
    RtSlot *sub = NULL;
    if (strcmp(toks[4], "0") != 0 && !(sub = rt_pt_slot(st, toks[4], DT_F64, 2, "sub", errcode, errbuf, errsz)))
        return false;
    RtSlot *z = rt_pt_slot(st, toks[5], DT_F32, 1, "z", errcode, errbuf, errsz);
    if (!z) return false;
    if (z == in || (sub && z == sub) || rt_pt_bytes_overlap(z->dev_ptr, 4u, in->dev_ptr, 16u) ||
        (sub && rt_pt_bytes_overlap(z->dev_ptr, 4u, sub->dev_ptr, 16u))) {
        PT_ERR("ERR_INVALID_ARG", "PT_NORM_DUMMY: z overlaps input");
        return false;
    }
    CUdeviceptr pi = in->dev_ptr, psub = sub ? sub->dev_ptr : (CUdeviceptr)0, pz = z->dev_ptr;
    void *params[3] = {&pi, &psub, &pz};
    return rt_pt_launch(st, cx->fn_norm_dummy, 1u, 32u, 0u, params, "PT_NORM_DUMMY", errcode, errbuf, errsz);
}

/* PT_SUMSQ x n buf */
static bool rt_pt_sumsq(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 6) {
        PT_ERR("ERR_PARSE", "PT_SUMSQ expects x n buf");
        return false;
    }
    XfArg x;
    int64_t n = 0;
    if (!rt_xf_arg(st, toks[3], &x, errcode, errbuf, errsz)) return false;
    if (!rt_parse_i64(toks[4], &n) || n < 0) {
        PT_ERR("ERR_PARSE", "PT_SUMSQ: bad n");
        return false;
    }
    if (!rt_xf_need(&x, true, XF_FLOAT, n, "x", errcode, errbuf, errsz)) return false;
    RtSlot *buf = rt_pt_slot(st, toks[5], DT_F64, 2, "buf", errcode, errbuf, errsz);
    if (!buf) return false;
    if (rt_pt_bytes_overlap(x.ptr, (uint64_t)n * (uint64_t)rt_dtype_size(x.dt), buf->dev_ptr, 16u)) {
        PT_ERR("ERR_INVALID_ARG", "PT_SUMSQ: x overlaps buf");
        return false;
    }
    RtPretrainCtx *cx = rt_pt_ctx(st, errcode, errbuf, errsz);
    if (!cx) return false;
    if (n == 0) return true;
    CUdeviceptr px = x.ptr, pb = buf->dev_ptr;
    int bf = x.dt == DT_BF16 ? 1 : 0;
    long long nn = (long long)n;
    int64_t blocks = (n + 255) / 256;
    int64_t cap = cx->sumsq_cap;
    int gx_i = (int)(blocks < cap ? blocks : cap);
    unsigned gx = (unsigned)gx_i;
    if (st->deterministic) {
        CUdeviceptr part = rt_pt_part(st, cx, errcode, errbuf, errsz);
        if (!part) return false;
        CUdeviceptr psum = part + (CUdeviceptr)cx->part_rows * RT_PT_PART_COLS * sizeof(float);
        CUdeviceptr pbad = psum + (CUdeviceptr)cx->sumsq_cap * sizeof(double);
        void *pparams[5] = {&px, &nn, &bf, &psum, &pbad};
        if (!rt_pt_launch(st, cx->fn_sumsq_part, gx, 256u, 0u, pparams, "PT_SUMSQ part", errcode, errbuf, errsz))
            return false;
        void *fparams[4] = {&psum, &pbad, &gx_i, &pb};
        return rt_pt_launch(st, cx->fn_sumsq_fin, 1u, 32u, 0u, fparams, "PT_SUMSQ fin", errcode, errbuf, errsz);
    }
    void *params[4] = {&px, &nn, &bf, &pb};
    return rt_pt_launch(st, cx->fn_sumsq, gx, 256u, 0u, params, "PT_SUMSQ", errcode, errbuf, errsz);
}

/* PT_INIT dst R C ld row_off col_off gcols seed scale bias */
static bool rt_pt_init(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 10) {
        PT_ERR("ERR_PARSE", "PT_INIT expects dst R C ld row_off col_off gcols seed scale bias");
        return false;
    }
    XfArg d;
    if (!rt_xf_arg(st, toks[3], &d, errcode, errbuf, errsz)) return false;
    int64_t R = 0, C = 0, ld = 0, ro = 0, co = 0, gc = 0;
    uint64_t seed = 0;
    double scale = 0.0, bias = 0.0;
    if (!rt_parse_i64(toks[4], &R) || !rt_parse_i64(toks[5], &C) || !rt_parse_i64(toks[6], &ld) ||
        !rt_parse_i64(toks[7], &ro) || !rt_parse_i64(toks[8], &co) || !rt_parse_i64(toks[9], &gc) ||
        !rt_parse_u64(toks[10], &seed) || !rt_xf_f64(toks[11], &scale) || !rt_xf_f64(toks[12], &bias) ||
        R < 0 || C < 0 || ld < C || ro < 0 || co < 0 || gc < co + C || !RT_PT_F32_OK(scale) || !RT_PT_F32_OK(bias) ||
        R > XF_MAX_DIM || C > XF_MAX_DIM || ld > XF_MAX_DIM || ro > XF_MAX_DIM || co > XF_MAX_DIM ||
        gc > XF_MAX_DIM) {
        /* Every operand <= 2^30 keeps (R - 1) * ld + C, R * C and (row_off + R) * gcols + col_off + C < 2^62. */
        PT_ERR("ERR_PARSE", "PT_INIT: bad R/C/ld/row_off/col_off/gcols/seed/scale/bias");
        return false;
    }
    int64_t ext = (R == 0 || C == 0) ? 0 : (R - 1) * ld + C;
    if (!rt_xf_need(&d, true, XF_FLOAT, ext, "dst", errcode, errbuf, errsz)) return false;
    RtPretrainCtx *cx = rt_pt_ctx(st, errcode, errbuf, errsz);
    if (!cx) return false;
    if (ext == 0) return true;
    CUdeviceptr pd = d.ptr;
    long long r_ = (long long)R, c_ = (long long)C, ld_ = (long long)ld, ro_ = (long long)ro, co_ = (long long)co,
              gc_ = (long long)gc;
    unsigned long long seed_ = (unsigned long long)seed;
    float fs = (float)scale, fb = (float)bias;
    int flags = d.dt == DT_BF16 ? 1 : 0;
    void *params[11] = {&pd, &r_, &c_, &ld_, &ro_, &co_, &gc_, &seed_, &fs, &fb, &flags};
    int64_t blocks = (R * C + 255) / 256;
    int64_t cap = 8 * (int64_t)(st->cu.xform_sm_count > 0 ? st->cu.xform_sm_count : 108);
    unsigned gx = (unsigned)(blocks < cap ? blocks : cap);
    return rt_pt_launch(st, cx->fn_init, gx, 256u, 0u, params, "PT_INIT", errcode, errbuf, errsz);
}

/* PT_ROPE_TABLE cos sin P half theta (cos/sin: f32 slots of >= P*half elements) */
static bool rt_pt_rope_table(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 5) {
        PT_ERR("ERR_PARSE", "PT_ROPE_TABLE expects cos sin P half theta");
        return false;
    }
    int P = 0, half = 0;
    double theta = 0.0;
    if (!rt_xf_int(toks[5], 1, 1 << 20, &P) || !rt_xf_int(toks[6], 1, 4096, &half) || !rt_xf_f64(toks[7], &theta) ||
        !(theta > 1.0) || !RT_PT_F32_OK(theta)) {
        PT_ERR("ERR_PARSE", "PT_ROPE_TABLE: bad P/half/theta");
        return false;
    }
    int64_t n = (int64_t)P * half;
    if (n > XF_MAX_DIM) {
        PT_ERR("ERR_INVALID_ARG", "PT_ROPE_TABLE: P * half exceeds %d", XF_MAX_DIM);
        return false;
    }
    RtSlot *c = rt_pt_slot(st, toks[3], DT_F32, n, "cos", errcode, errbuf, errsz);
    RtSlot *sn = c ? rt_pt_slot(st, toks[4], DT_F32, n, "sin", errcode, errbuf, errsz) : NULL;
    if (!sn) return false;
    if (c == sn || rt_pt_bytes_overlap(c->dev_ptr, (uint64_t)n * 4u, sn->dev_ptr, (uint64_t)n * 4u)) {
        PT_ERR("ERR_INVALID_ARG", "PT_ROPE_TABLE: cos and sin alias");
        return false;
    }
    RtPretrainCtx *cx = rt_pt_ctx(st, errcode, errbuf, errsz);
    if (!cx) return false;
    CUdeviceptr pc = c->dev_ptr, ps = sn->dev_ptr;
    float ft = (float)theta;
    void *params[5] = {&pc, &ps, &P, &half, &ft};
    unsigned gx = (unsigned)((n + 255) / 256 < 1024 ? (n + 255) / 256 : 1024);
    return rt_pt_launch(st, cx->fn_rope, gx, 256u, 0u, params, "PT_ROPE_TABLE", errcode, errbuf, errsz);
}

/* PT_COPY dst src n: stream-ordered copy of n elements between token views of one dtype. */
static bool rt_pt_copy(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 6) {
        PT_ERR("ERR_PARSE", "PT_COPY expects dst src n");
        return false;
    }
    XfArg d, sv;
    int64_t n = 0;
    if (!rt_xf_arg(st, toks[3], &d, errcode, errbuf, errsz) || !rt_xf_arg(st, toks[4], &sv, errcode, errbuf, errsz))
        return false;
    if (!rt_parse_i64(toks[5], &n) || n < 0) {
        PT_ERR("ERR_PARSE", "PT_COPY: bad n");
        return false;
    }
    if (!d.present || !sv.present || d.dt != sv.dt || d.avail < n || sv.avail < n) {
        PT_ERR("ERR_INVALID_ARG", "PT_COPY: dst/src must be live CUDA views of one dtype with >= n elements");
        return false;
    }
    if (rt_xf_overlaps(&d, n, &sv, n)) {
        PT_ERR("ERR_INVALID_ARG", "PT_COPY: dst and src overlap");
        return false;
    }
    if (n == 0) return true;
    CUresult r = st->cu.cuMemcpyDtoDAsync_v2(d.ptr, sv.ptr, (size_t)n * rt_dtype_size(d.dt), st->cu.stream);
    if (r != CUDA_SUCCESS) {
        PT_ERR("ERR_CUDA", "PT_COPY cuMemcpyDtoDAsync failed: %d", (int)r);
        return false;
    }
    return true;
}

/* PT_NORM_BWD mode dy x w inv dres dx dx2 dw M D eps accum_dw  (mode ln | rms; D <= 2048; inv optional f32 [M]) */
static bool rt_pt_norm_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 13) {
        PT_ERR("ERR_PARSE", "PT_NORM_BWD expects mode dy x w inv dres dx dx2 dw M D eps accum_dw");
        return false;
    }
    int rms = 0;
    if (strcmp(toks[3], "rms") == 0) rms = 1;
    else if (strcmp(toks[3], "ln") != 0) {
        PT_ERR("ERR_PARSE", "PT_NORM_BWD: mode must be ln or rms");
        return false;
    }
    XfArg A[8];
    memset(A, 0, sizeof(A));
    for (int ai = 0; ai < 8; ++ai)
        if (!rt_xf_arg(st, toks[4 + ai], &A[ai], errcode, errbuf, errsz)) return false;
    int M = 0, D = 0, accum = 0;
    double eps = 0.0;
    if (!rt_xf_int(toks[12], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[13], 1, 2048, &D) ||
        !rt_xf_f64(toks[14], &eps) || !(eps >= 0.0) || !RT_PT_F32_OK(eps) || !rt_xf_int(toks[15], 0, 1, &accum)) {
        PT_ERR("ERR_PARSE", "PT_NORM_BWD: bad M/D (D <= 2048)/eps/accum");
        return false;
    }
    int64_t MD = (int64_t)M * D;
    /* A: 0 dy, 1 x, 2 w, 3 inv, 4 dres, 5 dx, 6 dx2, 7 dw */
    if (!rt_xf_need(&A[0], true, XF_FLOAT, MD, "dy", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_F32, MD, "x", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_FLOAT, D, "w", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], false, XF_F32, M, "inv", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], false, XF_F32, MD, "dres", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[5], true, XF_F32, MD, "dx", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[6], false, XF_BF16, MD, "dx2", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[7], false, XF_F32, D, "dw", errcode, errbuf, errsz))
        return false;
    if (A[3].present && !rms) {
        PT_ERR("ERR_INVALID_ARG", "PT_NORM_BWD: inv is only meaningful for rms");
        return false;
    }
    const int outs[3] = {5, 6, 7};
    for (int oi = 0; oi < 3; ++oi) {
        int i = outs[oi];
        if (!A[i].present) continue;
        int64_t ei = i == 7 ? D : MD;
        for (int j = 0; j < 8; ++j) {
            if (j == i || !A[j].present) continue;
            int64_t ej = (j == 2 || j == 7) ? D : (j == 3 ? M : MD);
            if (!rt_xf_overlaps(&A[i], ei, &A[j], ej)) continue;
            if (i == 5 && j == 4 && A[4].ptr == A[5].ptr) continue; /* dx may alias dres exactly */
            PT_ERR("ERR_INVALID_ARG", "PT_NORM_BWD: output %d overlaps tensor %d", i, j);
            return false;
        }
    }
    RtPretrainCtx *cx = rt_pt_ctx(st, errcode, errbuf, errsz);
    if (!cx) return false;
    CUdeviceptr part = rt_pt_part(st, cx, errcode, errbuf, errsz);
    if (!part) return false;
    if (A[7].present && !accum && !rt_xf_memset0(st, &A[7], D, errcode, errbuf, errsz)) return false;
    static const int ks[6] = {4, 8, 16, 24, 32, 64};
    int ki = 0;
    while (ki < 5 && ks[ki] * 32 < D) ++ki;
    int flags = (A[0].dt == DT_BF16 ? 1 : 0) | (A[2].dt == DT_BF16 ? 2 : 0) | (A[7].present ? 4 : 0) | (rms ? 8 : 0) |
                (A[3].present ? 16 : 0);
    float feps = (float)eps;
    CUdeviceptr p[8];
    for (int i = 0; i < 8; ++i) p[i] = rt_xf_p(&A[i]);
    void *params[12] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &part, &M, &D, &feps, &flags};
    int64_t groups = ((int64_t)M + 7) / 8;
    int64_t cap = cx->part_rows;
    int gx = (int)(groups < cap ? groups : cap);
    bool rms_vec4 = rms && A[3].present && D <= 768 && (D & 3) == 0 &&
                    (((p[1] | p[4] | p[5]) & 15ull) == 0) &&
                    ((p[0] & (A[0].dt == DT_BF16 ? 7ull : 15ull)) == 0) &&
                    ((p[6] & 7ull) == 0);
    CUfunction nfn = rms_vec4 ? cx->fn_rms_vec4_k24 : cx->fn_norm_k[ki];
    unsigned nsmem = rms_vec4 ? ((unsigned)D * 9u * 4u) : ((unsigned)D * 8u);
    if (!rt_pt_launch(st, nfn, (unsigned)gx, 256u, nsmem, params, "PT_NORM_BWD", errcode, errbuf, errsz))
        return false;
    if (!A[7].present) return true;
    void *rparams[4] = {&part, &gx, &D, &p[7]};
    return rt_pt_launch(st, cx->fn_dw_reduce, (unsigned)((D + 255) / 256), 256u, 0u, rparams, "PT_NORM_BWD dw reduce",
                        errcode, errbuf, errsz);
}

/* PT_XENT logits tgt dlogits nll loss N V scale  (dlogits optional, may alias logits exactly) */
static bool rt_pt_xent(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 8) {
        PT_ERR("ERR_PARSE", "PT_XENT expects logits tgt dlogits nll loss N V scale");
        return false;
    }
    XfArg A[5];
    memset(A, 0, sizeof(A));
    for (int ai = 0; ai < 5; ++ai)
        if (!rt_xf_arg(st, toks[3 + ai], &A[ai], errcode, errbuf, errsz)) return false;
    int N = 0, V = 0;
    double scale = 0.0;
    if (!rt_xf_int(toks[8], 1, XF_MAX_DIM, &N) || !rt_xf_int(toks[9], 1, XF_MAX_DIM, &V) ||
        !rt_xf_f64(toks[10], &scale) || !RT_PT_F32_OK(scale)) {
        PT_ERR("ERR_PARSE", "PT_XENT: bad N/V/scale");
        return false;
    }
    int64_t NV = (int64_t)N * V;
    if (!rt_xf_need(&A[0], true, XF_FLOAT, NV, "logits", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_IDX, N, "targets", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], false, XF_FLOAT, NV, "dlogits", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], true, XF_F32, N, "nll", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], true, XF_F32, 1, "loss", errcode, errbuf, errsz))
        return false;
    if (A[2].present && (A[2].dt != A[0].dt || (A[2].ptr != A[0].ptr && rt_xf_overlaps(&A[2], NV, &A[0], NV)))) {
        PT_ERR("ERR_INVALID_ARG", "PT_XENT: dlogits must match the logits dtype and alias them exactly or not at all");
        return false;
    }
    int64_t ext[5] = {NV, N, NV, N, 1};
    const int outs[3] = {2, 3, 4};
    for (int oi = 0; oi < 3; ++oi) {
        int i = outs[oi];
        if (!A[i].present) continue;
        for (int j = 0; j < 5; ++j) {
            if (j == i || !A[j].present || (i == 2 && j == 0)) continue;
            if (rt_xf_overlaps(&A[i], ext[i], &A[j], ext[j])) {
                PT_ERR("ERR_INVALID_ARG", "PT_XENT: output %d overlaps tensor %d", i, j);
                return false;
            }
        }
    }
    RtPretrainCtx *cx = rt_pt_ctx(st, errcode, errbuf, errsz);
    if (!cx) return false;
    bool vec = A[0].dt == DT_BF16 && (V % 8) == 0 && (A[0].ptr % 16u) == 0 && (!A[2].present || (A[2].ptr % 16u) == 0);
    int flags = (A[0].dt == DT_BF16 ? 1 : 0) | (A[1].dt == DT_I32 ? 2 : 0) | (A[2].present ? 4 : 0) | (vec ? 8 : 0);
    float fs = (float)scale;
    CUdeviceptr p[5];
    for (int i = 0; i < 5; ++i) p[i] = rt_xf_p(&A[i]);
    void *params[8] = {&p[0], &p[1], &p[2], &p[3], &N, &V, &fs, &flags};
    bool use_smem = cx->xent_smem_ok && vec && V <= 65536;
    CUfunction xfn = use_smem ? cx->fn_xent_smem : cx->fn_xent;
    unsigned xsmem = use_smem ? (unsigned)((size_t)V * 2u) : 0u;
    if (!rt_pt_launch(st, xfn, (unsigned)N, 512u, xsmem, params, "PT_XENT", errcode, errbuf, errsz)) return false;
    void *rparams[3] = {&p[3], &p[4], &N};
    return rt_pt_launch(st, cx->fn_xent_reduce, 1u, 256u, 0u, rparams, "PT_XENT reduce", errcode, errbuf, errsz);
}

/* PT_AR_RANGE pg token n op stream [wait_eid [done_eid]]: in-place NCCL all-reduce of n elements of a token
 * view, stream-ordered with the active compute stream (stream 0: no events needed) or queued on group pg's comm
 * lane (stream 1). Since persist-dist C2 every group has its own lane, so stream 1 is NOT ordered after the
 * compute stream or other groups' async collectives: pass wait_eid (an event recorded on the compute stream,
 * another lane's done event, or sid -1, which covers every queued async collective) to order it after them.
 * done_eid (C5) is recorded on the lane right after the all-reduce, so another group's async collective on the
 * same buffer can wait for exactly this one (like the NCCL_*_ASYNC done_eid). Not capturable (S7 policy). */
static bool rt_pt_ar_range(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks < 3 + 5 || ntoks > 3 + 7) {
        PT_ERR("ERR_PARSE", "PT_AR_RANGE expects pg token n op stream [wait_eid [done_eid]]");
        return false;
    }
    if (st->cu.is_capturing) {
        PT_ERR("ERR_CAPTURE", "PT_AR_RANGE is not allowed during CUDA Graph capture");
        return false;
    }
    int pg_id = 0, sid = 0, wait_eid = 0, done_eid = 0;
    int64_t n = 0;
    if (!rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[5], &n) || n < 0 || !rt_parse_int(toks[7], &sid) ||
        (sid != 0 && sid != 1) || (ntoks >= 9 && (!rt_parse_int(toks[8], &wait_eid) || wait_eid < 0)) ||
        (ntoks >= 10 && (!rt_parse_int(toks[9], &done_eid) || done_eid < 0))) {
        PT_ERR("ERR_PARSE", "PT_AR_RANGE: bad pg/n/stream/wait_eid/done_eid");
        return false;
    }
    XfArg x;
    if (!rt_xf_arg(st, toks[4], &x, errcode, errbuf, errsz) ||
        !rt_xf_need(&x, true, XF_FLOAT, n, "buf", errcode, errbuf, errsz))
        return false;
    ncclRedOp_t nop = ncclSum;
    ncclDataType_t ndt = ncclFloat32;
    if (!rt_streams_parse_nccl_op(toks[6], &nop, errcode, errbuf, errsz)) return false;
    if (!rt_dtype_to_nccl(x.dt, &ndt)) {
        PT_ERR("ERR_INVALID_ARG", "PT_AR_RANGE: unsupported dtype");
        return false;
    }
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded) {
        PT_ERR("ERR_INVALID_ARG", "PT_AR_RANGE requires an active nccl process group");
        return false;
    }
    if (n == 0 && wait_eid == 0 && done_eid == 0) return true;
    /* persist-dist C5: both forms run as a tracked async submission on the group's own comm lane (C2), so
     * every later host wait that depends on it is comm-aware and bounded (C3 H3). Stream 0 joins the lane
     * to the compute stream both ways (stream-ordered with the surrounding kernels); stream 1 queues on
     * the lane only after the optional wait event. n == 0 with events keeps the event ordering (no NCCL op). */
    return rt_streams_lane_allreduce_range(st, pg_id, x.ptr, (size_t)n, x.dt, ndt, nop, wait_eid, done_eid, sid == 0,
                                           errcode, errbuf, errsz);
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
static bool rt_pt_rope_gqa(RtState *st, bool bwd, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 11) {
        PT_ERR("ERR_PARSE", bwd ? "PT_ROPE_GQA_BWD expects dQ dK dV cos sin dqkv M S Hq Hkv D"
                                : "PT_ROPE_GQA_FWD expects qkv cos sin Q K V M S Hq Hkv D");
        return false;
    }
    XfArg A[6];
    memset(A, 0, sizeof(A));
    for (int i = 0; i < 6; ++i)
        if (!rt_xf_arg(st, toks[3 + i], &A[i], errcode, errbuf, errsz)) return false;
    int M = 0, S = 0, Hq = 0, Hkv = 0, D = 0;
    if (!rt_xf_int(toks[9], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[10], 1, XF_MAX_DIM, &S) ||
        !rt_xf_int(toks[11], 1, 256, &Hq) || !rt_xf_int(toks[12], 1, Hq, &Hkv) ||
        !rt_xf_int(toks[13], 8, 256, &D) || (D & 7) != 0) {
        PT_ERR("ERR_PARSE", "PT_ROPE_GQA: bad M/S/Hq/Hkv/D (requires D >= 8 and D %% 8 == 0)");
        return false;
    }
    int64_t half = D / 2, nq = (int64_t)M * Hq * D, nkv = (int64_t)M * Hkv * D;
    int64_t nqkv = (int64_t)M * (Hq + 2 * Hkv) * D, ncs = (int64_t)S * half;
    if (!bwd) {
        if (!rt_xf_need(&A[0], true, XF_BF16, nqkv, "qkv", errcode, errbuf, errsz) ||
            !rt_xf_need(&A[1], true, XF_F32, ncs, "cos", errcode, errbuf, errsz) ||
            !rt_xf_need(&A[2], true, XF_F32, ncs, "sin", errcode, errbuf, errsz) ||
            !rt_xf_need(&A[3], true, XF_BF16, nq, "Q", errcode, errbuf, errsz) ||
            !rt_xf_need(&A[4], true, XF_BF16, nkv, "K", errcode, errbuf, errsz) ||
            !rt_xf_need(&A[5], true, XF_BF16, nkv, "V", errcode, errbuf, errsz))
            return false;
        int64_t ext[6] = {nqkv, ncs, ncs, nq, nkv, nkv};
        for (int i = 3; i < 6; ++i)
            for (int j = 0; j < 6; ++j)
                if (i != j && rt_xf_overlaps(&A[i], ext[i], &A[j], ext[j])) {
                    PT_ERR("ERR_INVALID_ARG", "PT_ROPE_GQA_FWD: output %d overlaps operand %d", i, j);
                    return false;
                }
    } else {
        if (!rt_xf_need(&A[0], true, XF_F32, nq, "dQ", errcode, errbuf, errsz) ||
            !rt_xf_need(&A[1], true, XF_F32, nkv, "dK", errcode, errbuf, errsz) ||
            !rt_xf_need(&A[2], true, XF_F32, nkv, "dV", errcode, errbuf, errsz) ||
            !rt_xf_need(&A[3], true, XF_F32, ncs, "cos", errcode, errbuf, errsz) ||
            !rt_xf_need(&A[4], true, XF_F32, ncs, "sin", errcode, errbuf, errsz) ||
            !rt_xf_need(&A[5], true, XF_BF16, nqkv, "dqkv", errcode, errbuf, errsz))
            return false;
        int64_t ext[6] = {nq, nkv, nkv, ncs, ncs, nqkv};
        for (int j = 0; j < 5; ++j)
            if (rt_xf_overlaps(&A[5], ext[5], &A[j], ext[j])) {
                PT_ERR("ERR_INVALID_ARG", "PT_ROPE_GQA_BWD: dqkv overlaps operand %d", j);
                return false;
            }
    }
    RtPretrainCtx *cx = rt_pt_ctx(st, errcode, errbuf, errsz);
    if (!cx) return false;
    CUdeviceptr p[6];
    for (int i = 0; i < 6; ++i) p[i] = rt_xf_p(&A[i]);
    if (!bwd) {
        if (((p[0] | p[3] | p[4] | p[5]) & 7ull) != 0 || ((p[1] | p[2]) & 15ull) != 0) {
            PT_ERR("ERR_INVALID_ARG", "PT_ROPE_GQA_FWD: misaligned pointer for vectorized loads");
            return false;
        }
    } else {
        if (((p[0] | p[1] | p[2] | p[3] | p[4]) & 15ull) != 0 || (p[5] & 7ull) != 0) {
            PT_ERR("ERR_INVALID_ARG", "PT_ROPE_GQA_BWD: misaligned pointer for vectorized loads");
            return false;
        }
    }
    void *params[11] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &M, &S, &Hq, &Hkv, &D};
    return rt_pt_launch(st, bwd ? cx->fn_rope_gqa_bwd : cx->fn_rope_gqa_fwd, (unsigned)((M + 3) / 4), 256u, 0u, params,
                        bwd ? "PT_ROPE_GQA_BWD" : "PT_ROPE_GQA_FWD", errcode, errbuf, errsz);
}

/* Checks eager step/base bounds so history overflow fails closed instead of silently skipping. */
static bool rt_pt_emb_check_hist_eager(RtState *st, CUdeviceptr p_state, CUdeviceptr p_hist,
                                       int max_hist, bool need_pos, const char *verb,
                                       char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing || st->cu.is_mock) return true;
    if (!st->cu.cuStreamSynchronize || !st->cu.cuMemcpyDtoH_v2) return true;
    if (st->cu.cuStreamSynchronize(st->cu.stream) != CUDA_SUCCESS) {
        PT_ERR("ERR_CUDA", "%s: stream sync failed before history bounds check", verb);
        return false;
    }
    float cur_f = 0.0f;
    int ebase = 0;
    if (st->cu.cuMemcpyDtoH_v2(&cur_f, p_state, sizeof(cur_f)) != CUDA_SUCCESS ||
        st->cu.cuMemcpyDtoH_v2(&ebase, p_hist, sizeof(ebase)) != CUDA_SUCCESS) {
        PT_ERR("ERR_CUDA", "%s: failed reading history bounds", verb);
        return false;
    }
    if (!isfinite(cur_f) || cur_f < 0.0f || cur_f >= 2147483648.0f || ebase < 0) {
        PT_ERR("ERR_INVALID_ARG", "%s: embedding history overflow (step=%g base=%d max_hist=%d); call PT_EMB_LAZY_FLUSH",
               verb, (double)cur_f, ebase, max_hist);
        return false;
    }
    int cur = (int)cur_f;
    int64_t rel = (int64_t)cur - (int64_t)ebase;
    if (rel < (need_pos ? 1 : 0) || rel >= (int64_t)max_hist) {
        PT_ERR("ERR_INVALID_ARG", "%s: embedding history overflow (step=%d base=%d max_hist=%d); call PT_EMB_LAZY_FLUSH",
               verb, cur, ebase, max_hist);
        return false;
    }
    return true;
}

/* PT_EMB_HIST_PUSH state hist lr wd max_hist */
static bool rt_pt_emb_hist_push(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 5) {
        PT_ERR("ERR_PARSE", "PT_EMB_HIST_PUSH expects state hist lr wd max_hist");
        return false;
    }
    XfArg a_st, a_hist;
    if (!rt_xf_arg(st, toks[3], &a_st, errcode, errbuf, errsz) ||
        !rt_xf_arg(st, toks[4], &a_hist, errcode, errbuf, errsz))
        return false;
    double lr = 0.0, wd = 0.0;
    int max_hist = 0;
    if (!rt_xf_f64(toks[5], &lr) || !rt_xf_f64(toks[6], &wd) || !rt_xf_int(toks[7], 2, 1 << 20, &max_hist) ||
        !(lr >= 0.0) || !(wd >= 0.0) || !isfinite(lr) || !isfinite(wd) || !RT_PT_F32_OK(1.0 - lr * wd)) {
        PT_ERR("ERR_PARSE", "PT_EMB_HIST_PUSH: bad lr/wd/max_hist");
        return false;
    }
    if (!rt_xf_need(&a_st, true, XF_F32, 4, "state", errcode, errbuf, errsz) ||
        !rt_xf_need(&a_hist, true, XF_F32, (int64_t)max_hist * 4, "hist", errcode, errbuf, errsz))
        return false;
    if ((a_hist.ptr & 15u) != 0) {
        PT_ERR("ERR_INVALID_ARG", "PT_EMB_HIST_PUSH: hist must be 16-byte aligned");
        return false;
    }
    if (rt_xf_overlaps(&a_st, 4, &a_hist, (int64_t)max_hist * 4)) {
        PT_ERR("ERR_INVALID_ARG", "PT_EMB_HIST_PUSH: state overlaps hist");
        return false;
    }
    RtPretrainCtx *cx = rt_pt_ctx(st, errcode, errbuf, errsz);
    if (!cx) return false;
    uint64_t hist_h = rt_slot_handle(st, a_hist.slot);
    uint64_t tstate_h = rt_slot_handle(st, a_st.slot);
    CUdeviceptr ps = rt_xf_p(&a_st), ph = rt_xf_p(&a_hist);
    RtEmbHistSlot *es = NULL;
    RtCudaGraph *cap_cg = NULL;
    if (st->cu.is_capturing) {
        cap_cg = &st->cgraphs[st->cu.capturing_gid];
        if (cap_cg->emb_hist_pushes > 0 &&
            (cap_cg->emb_hist_handle != hist_h || cap_cg->emb_tstate_handle != tstate_h ||
             cap_cg->emb_hist_cap != max_hist)) {
            PT_ERR("ERR_INVALID_ARG", "PT_EMB_HIST_PUSH: mismatched embedding history handle/cap within CUDA Graph");
            return false;
        }
        if (cap_cg->emb_hist_pushes + 1 >= max_hist) {
            PT_ERR("ERR_INVALID_ARG",
                   "PT_EMB_HIST_PUSH: CUDA Graph captures >= max_hist pushes without flush (EMB_HIST_FULL)");
            return false;
        }
    } else {
        es = rt_emb_hist_find(st, hist_h, true);
        if (!es) {
            PT_ERR("ERR_OOM", "PT_EMB_HIST_PUSH: lazy embedding history tracker table full");
            return false;
        }
        if (!rt_pt_emb_check_hist_eager(st, ps, ph, max_hist, true, "PT_EMB_HIST_PUSH", errcode, errbuf, errsz))
            return false;
        if (es->rel_steps + 1 >= max_hist) {
            PT_ERR("ERR_INVALID_ARG",
                   "PT_EMB_HIST_PUSH: lazy embedding history full (EMB_HIST_FULL); call PT_EMB_LAZY_FLUSH");
            return false;
        }
    }
    float decay = (float)(1.0 - lr * wd);
    void *params[4] = {&ps, &ph, &decay, &max_hist};
    if (!rt_pt_launch(st, cx->fn_emb_hist_push, 1u, 32u, 0u, params, "PT_EMB_HIST_PUSH", errcode, errbuf, errsz))
        return false;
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

/* PT_EMB_LAZY_CATCHUP p m v sh ids fmask uniq last_step state hist M D V b1 b2 eps max_hist */
static bool rt_pt_emb_lazy_catchup(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 17) {
        PT_ERR("ERR_PARSE",
               "PT_EMB_LAZY_CATCHUP expects p m v sh ids fmask uniq last_step state hist M D V b1 b2 eps max_hist");
        return false;
    }
    XfArg A[10];
    memset(A, 0, sizeof(A));
    for (int i = 0; i < 10; ++i)
        if (!rt_xf_arg(st, toks[3 + i], &A[i], errcode, errbuf, errsz)) return false;
    int M = 0, D = 0, V = 0, max_hist = 0;
    double b1 = 0.0, b2 = 0.0, eps = 0.0;
    if (!rt_xf_int(toks[13], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[14], 1, XF_MAX_DIM, &D) ||
        !rt_xf_int(toks[15], 1, XF_MAX_DIM, &V) || !rt_xf_f64(toks[16], &b1) || !rt_xf_f64(toks[17], &b2) ||
        !rt_xf_f64(toks[18], &eps) || !rt_xf_int(toks[19], 2, 1 << 20, &max_hist) ||
        !(b1 >= 0.0 && b1 < 1.0) || !(b2 >= 0.0 && b2 < 1.0) || !(eps >= 0.0) || !RT_PT_F32_OK(eps)) {
        PT_ERR("ERR_PARSE", "PT_EMB_LAZY_CATCHUP: bad M/D/V/b1/b2/eps/max_hist");
        return false;
    }
    int64_t VD = (int64_t)V * D, nw = ((int64_t)V + 31) / 32, mh4 = (int64_t)max_hist * 4;
    if (!rt_xf_need(&A[0], true, XF_F32, VD, "p", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_F32, VD, "m", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_F32, VD, "v", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], false, XF_BF16, VD, "sh", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], true, XF_I64, M, "ids", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[5], true, XF_I32, nw, "fmask", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[6], true, XF_I32, (int64_t)M + 1, "uniq", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[7], true, XF_I32, V, "last_step", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[8], true, XF_F32, 4, "state", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[9], true, XF_F32, mh4, "hist", errcode, errbuf, errsz))
        return false;
    if ((A[9].ptr & 15u) != 0) {
        PT_ERR("ERR_INVALID_ARG", "PT_EMB_LAZY_CATCHUP: hist must be 16-byte aligned");
        return false;
    }
    {
        const int64_t ext[10] = {VD, VD, VD, VD, M, nw, (int64_t)M + 1, V, 4, mh4};
        const int outs[7] = {0, 1, 2, 3, 5, 6, 7};
        for (int oi = 0; oi < 7; ++oi) {
            int i = outs[oi];
            if (!A[i].present) continue;
            for (int j = 0; j < 10; ++j) {
                if (i != j && A[j].present && rt_xf_overlaps(&A[i], ext[i], &A[j], ext[j])) {
                    PT_ERR("ERR_INVALID_ARG", "PT_EMB_LAZY_CATCHUP: output %d overlaps operand %d", i, j);
                    return false;
                }
            }
        }
    }
    RtPretrainCtx *cx = rt_pt_ctx(st, errcode, errbuf, errsz);
    if (!cx) return false;
    CUdeviceptr p[10];
    for (int i = 0; i < 10; ++i) p[i] = rt_xf_p(&A[i]);
    if (!rt_pt_emb_check_hist_eager(st, p[8], p[9], max_hist, false, "PT_EMB_LAZY_CATCHUP", errcode, errbuf, errsz))
        return false;
    unsigned g_clr = (unsigned)((M + 255) / 256);
    if (g_clr > 64u) g_clr = 64u;
    void *pc[4] = {&p[5], &p[6], &M, &V};
    if (!rt_pt_launch(st, cx->fn_emb_dedup_clear, g_clr, 256u, 0u, pc, "PT_EMB_DEDUP_CLEAR", errcode, errbuf, errsz))
        return false;
    if (!st->cu.cuMemsetD32Async ||
        st->cu.cuMemsetD32Async(p[6], 0u, 1u, st->cu.stream) != CUDA_SUCCESS) {
        PT_ERR("ERR_CUDA", "PT_EMB_LAZY_CATCHUP: cuMemsetD32Async(uniq[0]) failed");
        return false;
    }
    void *pm[5] = {&p[4], &p[5], &p[6], &M, &V};
    if (!rt_pt_launch(st, cx->fn_emb_dedup_mark, g_clr, 256u, 0u, pm, "PT_EMB_DEDUP_MARK", errcode, errbuf, errsz))
        return false;
    float omb1 = (float)(1.0 - b1), fb2 = (float)b2, feps = (float)eps;
    unsigned gx = (unsigned)(M < 432 ? M : 432);
    void *params[15] = {&p[0], &p[1], &p[2], &p[3], &p[6], &p[7], &p[8], &p[9],
                        &M, &D, &V, &omb1, &fb2, &feps, &max_hist};
    return rt_pt_launch(st, cx->fn_emb_lazy_catchup, gx, 256u, 0u, params, "PT_EMB_LAZY_CATCHUP",
                        errcode, errbuf, errsz);
}

/* PT_EMB_LAZY_STEP p g m v sh uniq last_step state M D V lr wd b1 b2 eps max_norm */
static bool rt_pt_emb_lazy_step(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 17) {
        PT_ERR("ERR_PARSE", "PT_EMB_LAZY_STEP expects p g m v sh uniq last_step state M D V lr wd b1 b2 eps max_norm");
        return false;
    }
    XfArg A[8];
    memset(A, 0, sizeof(A));
    for (int i = 0; i < 8; ++i)
        if (!rt_xf_arg(st, toks[3 + i], &A[i], errcode, errbuf, errsz)) return false;
    int M = 0, D = 0, V = 0;
    double lr = 0.0, wd = 0.0, b1 = 0.0, b2 = 0.0, eps = 0.0, max_norm = 0.0;
    if (!rt_xf_int(toks[11], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[12], 1, XF_MAX_DIM, &D) ||
        !rt_xf_int(toks[13], 1, XF_MAX_DIM, &V) || !rt_xf_f64(toks[14], &lr) || !rt_xf_f64(toks[15], &wd) ||
        !rt_xf_f64(toks[16], &b1) || !rt_xf_f64(toks[17], &b2) || !rt_xf_f64(toks[18], &eps) ||
        !rt_xf_f64(toks[19], &max_norm) || !(lr >= 0.0) || !(wd >= 0.0) || !isfinite(lr) || !isfinite(wd) ||
        !RT_PT_F32_OK(1.0 - lr * wd) || !(b1 >= 0.0 && b1 < 1.0) || !(b2 >= 0.0 && b2 < 1.0) ||
        !(eps >= 0.0) || !RT_PT_F32_OK(eps) || !(max_norm >= 0.0) || !RT_PT_F32_OK(max_norm)) {
        PT_ERR("ERR_PARSE", "PT_EMB_LAZY_STEP: bad hyperparams");
        return false;
    }
    int64_t VD = (int64_t)V * D;
    if (!rt_xf_need(&A[0], true, XF_F32, VD, "p", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_F32, VD, "g", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_F32, VD, "m", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], true, XF_F32, VD, "v", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], false, XF_BF16, VD, "sh", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[5], true, XF_I32, (int64_t)M + 1, "uniq", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[6], true, XF_I32, V, "last_step", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[7], true, XF_F32, 4, "state", errcode, errbuf, errsz))
        return false;
    {
        const int64_t ext[8] = {VD, VD, VD, VD, VD, (int64_t)M + 1, V, 4};
        const int outs[5] = {0, 2, 3, 4, 6};
        for (int oi = 0; oi < 5; ++oi) {
            int i = outs[oi];
            if (!A[i].present) continue;
            for (int j = 0; j < 8; ++j) {
                if (i != j && A[j].present && rt_xf_overlaps(&A[i], ext[i], &A[j], ext[j])) {
                    PT_ERR("ERR_INVALID_ARG", "PT_EMB_LAZY_STEP: output %d overlaps operand %d", i, j);
                    return false;
                }
            }
        }
    }
    RtPretrainCtx *cx = rt_pt_ctx(st, errcode, errbuf, errsz);
    if (!cx) return false;
    CUdeviceptr p[8];
    for (int i = 0; i < 8; ++i) p[i] = rt_xf_p(&A[i]);
    float decay = (float)(1.0 - lr * wd), omb1 = (float)(1.0 - b1), fb2 = (float)b2;
    float omb2 = (float)(1.0 - b2), feps = (float)eps, fmn = (float)max_norm;
    unsigned gx = (unsigned)(M < 432 ? M : 432);
    void *params[17] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7],
                        &M, &D, &V, &decay, &omb1, &fb2, &omb2, &feps, &fmn};
    return rt_pt_launch(st, cx->fn_emb_lazy_step, gx, 256u, 0u, params, "PT_EMB_LAZY_STEP",
                        errcode, errbuf, errsz);
}

/* PT_EMB_LAZY_FLUSH p m v sh last_step state hist D V b1 b2 eps max_hist */
static bool rt_pt_emb_lazy_flush(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 13) {
        PT_ERR("ERR_PARSE", "PT_EMB_LAZY_FLUSH expects p m v sh last_step state hist D V b1 b2 eps max_hist");
        return false;
    }
    XfArg A[7];
    memset(A, 0, sizeof(A));
    for (int i = 0; i < 7; ++i)
        if (!rt_xf_arg(st, toks[3 + i], &A[i], errcode, errbuf, errsz)) return false;
    int D = 0, V = 0, max_hist = 0;
    double b1 = 0.0, b2 = 0.0, eps = 0.0;
    if (!rt_xf_int(toks[10], 1, XF_MAX_DIM, &D) || !rt_xf_int(toks[11], 1, XF_MAX_DIM, &V) ||
        !rt_xf_f64(toks[12], &b1) || !rt_xf_f64(toks[13], &b2) || !rt_xf_f64(toks[14], &eps) ||
        !rt_xf_int(toks[15], 2, 1 << 20, &max_hist) ||
        !(b1 >= 0.0 && b1 < 1.0) || !(b2 >= 0.0 && b2 < 1.0) || !(eps >= 0.0) || !RT_PT_F32_OK(eps)) {
        PT_ERR("ERR_PARSE", "PT_EMB_LAZY_FLUSH: bad D/V/b1/b2/eps/max_hist");
        return false;
    }
    int64_t VD = (int64_t)V * D, mh4 = (int64_t)max_hist * 4;
    if (!rt_xf_need(&A[0], true, XF_F32, VD, "p", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_F32, VD, "m", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_F32, VD, "v", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], false, XF_BF16, VD, "sh", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], true, XF_I32, V, "last_step", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[5], true, XF_F32, 4, "state", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[6], true, XF_F32, mh4, "hist", errcode, errbuf, errsz))
        return false;
    if ((A[6].ptr & 15u) != 0) {
        PT_ERR("ERR_INVALID_ARG", "PT_EMB_LAZY_FLUSH: hist must be 16-byte aligned");
        return false;
    }
    {
        const int64_t ext[7] = {VD, VD, VD, VD, V, 4, mh4};
        const int outs[6] = {0, 1, 2, 3, 4, 6}; /* hist is mutated by fn_emb_hist_rebase */
        for (int oi = 0; oi < 6; ++oi) {
            int i = outs[oi];
            if (!A[i].present) continue;
            for (int j = 0; j < 7; ++j) {
                if (i != j && A[j].present && rt_xf_overlaps(&A[i], ext[i], &A[j], ext[j])) {
                    PT_ERR("ERR_INVALID_ARG", "PT_EMB_LAZY_FLUSH: output %d overlaps operand %d", i, j);
                    return false;
                }
            }
        }
    }
    RtPretrainCtx *cx = rt_pt_ctx(st, errcode, errbuf, errsz);
    if (!cx) return false;
    CUdeviceptr p[7];
    for (int i = 0; i < 7; ++i) p[i] = rt_xf_p(&A[i]);
    if (!rt_pt_emb_check_hist_eager(st, p[5], p[6], max_hist, false, "PT_EMB_LAZY_FLUSH", errcode, errbuf, errsz))
        return false;
    float omb1 = (float)(1.0 - b1), fb2 = (float)b2, feps = (float)eps;
    unsigned gx = (unsigned)(V < 432 ? V : 432);
    void *params[13] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6],
                        &D, &V, &omb1, &fb2, &feps, &max_hist};
    if (!rt_pt_launch(st, cx->fn_emb_lazy_flush, gx, 256u, 0u, params, "PT_EMB_LAZY_FLUSH",
                      errcode, errbuf, errsz))
        return false;
    void *rp[3] = {&p[5], &p[6], &max_hist};
    if (!rt_pt_launch(st, cx->fn_emb_hist_rebase, 1u, 32u, 0u, rp, "PT_EMB_HIST_REBASE",
                      errcode, errbuf, errsz))
        return false;
    uint64_t hist_h = rt_slot_handle(st, A[6].slot);
    if (st->cu.is_capturing) {
        RtCudaGraph *cap_cg = &st->cgraphs[st->cu.capturing_gid];
        if (cap_cg->emb_hist_handle == hist_h) cap_cg->emb_hist_pushes = 0;
    } else {
        rt_emb_hist_reset_handle(st, hist_h, false);
    }
    return true;
}

/* PT_EMB_HIST_STEPS hist -> returns tracked rel_steps since last flush/reset (O(1), no GPU sync). */
static bool rt_pt_emb_hist_steps(RtState *st, char **toks, int ntoks, char *payload, size_t psz,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 4) {
        PT_ERR("ERR_PARSE", "PT_EMB_HIST_STEPS expects hist");
        return false;
    }
    XfArg a_hist;
    if (!rt_xf_arg(st, toks[3], &a_hist, errcode, errbuf, errsz) || !a_hist.present || !a_hist.slot) {
        PT_ERR("ERR_INVALID_ARG", "PT_EMB_HIST_STEPS: invalid hist handle");
        return false;
    }
    uint64_t hist_h = rt_slot_handle(st, a_hist.slot);
    RtEmbHistSlot *es = rt_emb_hist_find(st, hist_h, false);
    snprintf(payload, psz, "%d", es ? es->rel_steps : 0);
    return true;
}

/* Returns 1 on success, -1 for a rejected request, and 0 for another verb. */
static int rt_cuda_pretrain_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                         size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "PT_", 3) != 0) return 0;
    bool ok;
    if (strcmp(verb, "PT_LT_GEMM") == 0) {
        ok = rt_pt_lt_gemm(st, toks, ntoks, errcode, errbuf, errsz);
    } else if (strcmp(verb, "PT_LN_BWD") == 0) {
        ok = rt_pt_ln_bwd(st, toks, ntoks, errcode, errbuf, errsz);
    } else if (strcmp(verb, "PT_NORM_EXPORT") == 0) {
        ok = rt_pt_norm(st, false, toks, ntoks, errcode, errbuf, errsz);
    } else if (strcmp(verb, "PT_NORM_DUMMY") == 0) {
        ok = rt_pt_norm(st, true, toks, ntoks, errcode, errbuf, errsz);
    } else if (strcmp(verb, "PT_SUMSQ") == 0) {
        ok = rt_pt_sumsq(st, toks, ntoks, errcode, errbuf, errsz);
    } else if (strcmp(verb, "PT_INIT") == 0) {
        ok = rt_pt_init(st, toks, ntoks, errcode, errbuf, errsz);
    } else if (strcmp(verb, "PT_ROPE_TABLE") == 0) {
        ok = rt_pt_rope_table(st, toks, ntoks, errcode, errbuf, errsz);
    } else if (strcmp(verb, "PT_COPY") == 0) {
        ok = rt_pt_copy(st, toks, ntoks, errcode, errbuf, errsz);
    } else if (strcmp(verb, "PT_NORM_BWD") == 0) {
        ok = rt_pt_norm_bwd(st, toks, ntoks, errcode, errbuf, errsz);
    } else if (strcmp(verb, "PT_XENT") == 0) {
        ok = rt_pt_xent(st, toks, ntoks, errcode, errbuf, errsz);
    } else if (strcmp(verb, "PT_AR_RANGE") == 0) {
        ok = rt_pt_ar_range(st, toks, ntoks, errcode, errbuf, errsz);
    } else if (strcmp(verb, "PT_RESOURCES") == 0) {
        if (ntoks != 3) {
            PT_ERR("ERR_PARSE", "PT_RESOURCES takes no arguments");
            return -1;
        }
        ok = rt_pt_resources(st, payload, psz);
    } else if (strcmp(verb, "PT_PREPARE") == 0) {
        if (ntoks != 3) {
            PT_ERR("ERR_PARSE", "PT_PREPARE takes no arguments");
            return -1;
        }
        ok = rt_pt_ctx(st, errcode, errbuf, errsz) != NULL;
    } else if (strcmp(verb, "PT_STREAM_FORK") == 0) {
        if (ntoks != 3) {
            PT_ERR("ERR_PARSE", "PT_STREAM_FORK takes no arguments");
            return -1;
        }
        ok = rt_cu_aux_fork(st, errcode, errbuf, errsz);
    } else if (strcmp(verb, "PT_STREAM_USE") == 0) {
        int w = -1;
        if (ntoks != 4 || !rt_xf_int(toks[3], 0, 1, &w)) {
            PT_ERR("ERR_PARSE", "PT_STREAM_USE expects 0 or 1");
            return -1;
        }
        ok = rt_cu_aux_use(st, w, errcode, errbuf, errsz);
    } else if (strcmp(verb, "PT_STREAM_JOIN") == 0) {
        if (ntoks != 3) {
            PT_ERR("ERR_PARSE", "PT_STREAM_JOIN takes no arguments");
            return -1;
        }
        ok = rt_cu_aux_join(st, errcode, errbuf, errsz);
    } else if (strcmp(verb, "PT_ROPE_GQA_FWD") == 0) {
        ok = rt_pt_rope_gqa(st, false, toks, ntoks, errcode, errbuf, errsz);
    } else if (strcmp(verb, "PT_ROPE_GQA_BWD") == 0) {
        ok = rt_pt_rope_gqa(st, true, toks, ntoks, errcode, errbuf, errsz);
    } else if (strcmp(verb, "PT_EMB_HIST_PUSH") == 0) {
        ok = rt_pt_emb_hist_push(st, toks, ntoks, errcode, errbuf, errsz);
    } else if (strcmp(verb, "PT_EMB_LAZY_CATCHUP") == 0) {
        ok = rt_pt_emb_lazy_catchup(st, toks, ntoks, errcode, errbuf, errsz);
    } else if (strcmp(verb, "PT_EMB_LAZY_STEP") == 0) {
        ok = rt_pt_emb_lazy_step(st, toks, ntoks, errcode, errbuf, errsz);
    } else if (strcmp(verb, "PT_EMB_LAZY_FLUSH") == 0) {
        ok = rt_pt_emb_lazy_flush(st, toks, ntoks, errcode, errbuf, errsz);
    } else if (strcmp(verb, "PT_EMB_HIST_STEPS") == 0) {
        ok = rt_pt_emb_hist_steps(st, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    } else {
        return 0;
    }
    return ok ? 1 : -1;
}

#undef PT_PARSE_ARGS
#undef PT_ERR

#endif /* ALIEN_ML_RT_CUDA_PRETRAIN_H */
