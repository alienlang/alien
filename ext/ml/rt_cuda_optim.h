#ifndef ALIEN_ML_RT_CUDA_OPTIM_H
#define ALIEN_ML_RT_CUDA_OPTIM_H

#include <float.h>
#include <stddef.h>

#include "rt_common.h"
#include "rt_cuda_train_fused.h"

/* -------------------------------------------------------------------------
 * Built-in PTX 7.0 Multi-Tensor Optimizer, Global L2 Grad-Clip & GradScaler
 * Engine (sm_80 / sm_90, 0 spills, 100% stream-ordered, CUDA-Graph-capturable)
 *
 * A packed device descriptor maps every CTA to one (tensor, chunk) pair, so a
 * whole model (K tensors, any sizes, 64-bit element offsets) is updated by ONE
 * launch per op, and graph replay performs zero host allocations:
 *
 *   OPTIM_MULTI_GRAD_NORM  K grads -> f64 global sum((g * inv_scale)^2) + inf/NaN
 *                          flag; the last CTA (ticket) publishes total_norm,
 *                          found_inf and clip_coef = min(max/(norm+1e-6), 1)
 *                          into the GPU-resident state and re-arms the
 *                          accumulators for the next replay.
 *   OPTIM_MULTI_ADAMW      GradScaler unscale + found_inf skip + global clip +
 *                          Adam/AdamW (+ optional fused zero-grad) for all K
 *                          tensors; the last CTA advances the GPU-resident step /
 *                          bias-correction powers and runs the GradScaler
 *                          growth/backoff update (torch._amp_update_scale_).
 *                          AMP lists update f32 master weights and write the RNE
 *                          bf16 model copy in the same pass (bf16 grads).
 *   OPTIM_MULTI_SGD        Same fusion for SGD + momentum/dampening/nesterov/wd.
 *   OPTIM_MULTI_ZERO       Zeros all K grad buffers (f32 or bf16) in one launch.
 *   OPTIM_PACK_LIST        Packs host handle tuples into the reusable descriptor.
 *
 * Element arithmetic mirrors PyTorch 2.x foreach AdamW / SGD / clip_grad_norm_ /
 * GradScaler rounding step by step (explicit .rn mul/add/div/sqrt, fma exactly
 * where nvcc contracts ATen's a + b * c, clip_coef = reciprocal(norm + 1e-6) *
 * max_norm like Tensor.__rtruediv__), with host-precision (f64) bias correction
 * like PyTorch's default capturable=False path. Betas must stay constant over a
 * run (bias-correction powers are carried as running products in the state).
 * The global norm is bit-deterministic (fixed-order per-CTA partials).
 *
 * CUDA_ADAMW_FUSED_STEP uses OPTIM_MULTI_ADAMW's operands and always applies
 * decoupled weight decay. CUDA_CLIP_GRAD_NORM_FUSED uses OPTIM_MULTI_GRAD_NORM's
 * operands. It stages the clip coefficient without rewriting gradients: pass
 * USE_NORM (flag 1) to the AdamW step to apply it and honor nonfinite skipping.
 *
 * Step-order contract (host-enforced per state for USE_NORM launches): per step,
 * run GRAD_NORM over every list (all but the last with NO_FINALIZE), then the
 * optimizer over every list (all but the last with NO_ADVANCE). USE_SCALER and
 * SCALER_UPDATE require USE_NORM (GRAD_NORM is the inf/NaN detector).
 *
 * Descriptor layout (private device allocation owned by the list, never a slot
 * handle; u64 words):
 *   [0..7]   header: magic|kind<<32, n_tensors, n_blocks, chunk, stride=8, 64, blk_off, 0
 *   [8..]    tensor table, 64 B per tensor: numel, ptr0..ptr4, wd(f64 bits, <0 = default), 0
 *            (+ one all-zero dummy entry so an empty list still launches one CTA)
 *   [blk..]  block table, one u64 per CTA: (tensor_idx << 32) | chunk_idx
 *   [part..] one f64 grad-norm partial per CTA (device scratch, not uploaded)
 * A descriptor released while a live CUDA Graph captured it is parked until
 * that graph is freed, so replays never read recycled VRAM.
 *
 * GPU-resident state (one f32 CUDA slot of 64 lanes = 256 B, byte offsets):
 *    0 f64 acc_sq        8 u32 acc_inf      12 u32 norm_ticket
 *   16 f32 total_norm   20 f32 found_inf    24 f32 clip_coef    28 u32 opt_ticket
 *   32 f64 beta1_pow    40 f64 beta2_pow    48 f32 step         52 f32 scale
 *   56 u32 growth_tracker   60 u32 growth_interval   64 f64 growth_factor
 *   72 f32 norm_sq      76 u32 skipped_steps        80 f64 backoff_factor
 *   88 f64 lr (used with the LR_FROM_STATE flag)
 * ------------------------------------------------------------------------- */

#define RT_OPTIM_MAX_LISTS 256
#define RT_OPTIM_MAX_STATES 64
#define RT_OPTIM_MAX_TENSORS 65536
#define RT_OPTIM_STATE_LANES 64
#define RT_OPTIM_THREADS 256u
#define RT_OPTIM_MAGIC 0x4F50544DULL

enum { RT_OPTIM_KIND_G = 1, RT_OPTIM_KIND_ADAM = 2, RT_OPTIM_KIND_AMP = 3, RT_OPTIM_KIND_SGD = 4 };

/* Optimizer launch flags (OPTIM_MULTI_ADAMW / OPTIM_MULTI_SGD). */
/* USE_NORM skips the whole step (no param/moment update, step not advanced,
 * skipped_steps++) whenever GRAD_NORM saw an inf/NaN grad, i.e. GradScaler.step
 * semantics, even when the scaler itself is not used. */
#define RT_OPTIM_F_USE_NORM      1u   /* honour found_inf skip + clip_coef from GRAD_NORM */
#define RT_OPTIM_F_USE_SCALER    2u   /* unscale grads by 1/scale (GPU-resident scale)   */
#define RT_OPTIM_F_DECOUPLED     4u   /* AdamW decoupled wd (ADAMW) / nesterov (SGD)     */
#define RT_OPTIM_F_ZERO_GRAD     8u   /* zero the grads in the same pass                 */
#define RT_OPTIM_F_SCALER_UPDATE 16u  /* last CTA runs the GradScaler growth/backoff     */
#define RT_OPTIM_F_LR_FROM_STATE 32u  /* read lr (f64) from state instead of the param   */
#define RT_OPTIM_F_NO_ADVANCE    64u  /* skip step advance / scaler update (multi-list)  */
#define RT_OPTIM_F_ALL           127u
/* Grad-norm flags (OPTIM_MULTI_GRAD_NORM). */
#define RT_OPTIM_N_USE_SCALER    1u
#define RT_OPTIM_N_NO_FINALIZE   2u   /* accumulate only (multi-list norm)               */
#define RT_OPTIM_N_ALL           3u

/* -------------------------------------------------------------------------
 * Training-step span kernels (OPTIM_TRAIN_*), a separate PTX module for flat-layout trainers that keep FP32
 * master weights / Adam moments and FP32 or BF16 gradients:
 *
 *   OPTIM_TRAIN_SPANS_NEW <n> -> <id>; OPTIM_TRAIN_SPANS_FREE <id>
 *       Mints / frees a span list in the private registry (its table is a private device allocation, never a slot).
 *   OPTIM_TRAIN_SPANS <id> <first> <k> {<p> <g> <m> <v> <shadow|0> <count> <gkind> <mask|0> <rowlen>}*k
 *       Sets spans [first, first + k) of list id (at most 27 per command; unpacks the list) (count % 4 == 0; gkind 0 = FP32 grads, 1 = BF16 grads, 2 = FP32 embedding grads whose rows
 *       of rowlen elements are read only when their bit is set in the i32 row mask, all others being exactly 0;
 *       optional BF16 copy of the updated weights).
 *   OPTIM_TRAIN_SPANS_PACK <id>
 *       Requires every span set and live and no written range (p, m, v, shadow) overlapping any other operand of
 *       the list; uploads the table after a stream sync. Not during capture.
 *   OPTIM_TRAIN_SPAN_SUMSQ <id> <state>
 *       state[1] += sum over the gkind 0 / 1 spans of g^2 (the XFORM optimizer state f32[8] of XFORM_OPT_BEGIN).
 *   OPTIM_TRAIN_EMBED_BWD <dout> <ids> <prev> <grad> <mask> <m> <d> <v>
 *       Row-sparse embedding backward without a full zero fill: zeroes the grad rows (and mask bits) of the
 *       previous call's tokens (prev, i64 [m]), then grad[ids[t]] += dout[t] (FP32 atomics, ids outside [0, v)
 *       skipped, like XFORM_EMBED_BWD), sets the touched rows' mask bits and stores ids into prev. The grad and
 *       mask start zeroed; prev starts with any valid ids.
 *   OPTIM_TRAIN_EMBED_SUMSQ <grad> <ids> <m> <d> <v> <state>
 *       state[1] += sum of grad[r]^2 over the distinct rows r in ids (the only nonzero embedding grad rows).
 *   OPTIM_TRAIN_SPAN_ADAMW <id> <state> <lr> <b1> <b2> <eps> <wd> <max_norm>
 *       XFORM_ADAMW over every span: identical element arithmetic and clip_coef = min(1, max_norm /
 *       (sqrt(state[1]) + 1e-6)), step size state[2] and sqrt bias correction state[3]. Both span ops require a
 *       packed list whose operands are still live and disjoint from the state; under capture they register every
 *       operand with the graph (checked before each replay) and park the table while the graph lives.
 *   OPTIM_TRAIN_SPLITK_REDUCE <parts> <nsplit> <n> <out>
 *       out[i] = sum_s parts[s * n + i] (FP32 partial products of a split-K GEMM) into an FP32 or BF16 out.
 */
/* Pure-Alien PTX emitted into build-time overlay rt_cuda_optim_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_cuda_optim.aln;
 * RT_TRAIN_OPT_MODULE [6 entries] + RT_CUDA_OPTIM_PTX [6 entries], PTX 7.0 sm_80,
 * 0 .local, 0 spills, 0 B stack). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_optim_ptx.h"
#endif

/* -------------------------------------------------------------------------
 * Host-side list registry + module loader
 * ------------------------------------------------------------------------- */

typedef struct {
    bool in_use;
    bool packed;
    int kind;
    int arity;
    int n_tensors;       /* declared tensor count */
    int n_added;         /* complete tuples appended so far */
    uint64_t *handles;   /* n_tensors * arity tensor handles */
    double *wd;          /* per-tensor weight-decay override (< 0 = launch default) */
    /* Private device descriptor (never exposed as a slot handle, so no user
     * RPC can free, overwrite or epoch-drop it): header + tensor table + block
     * table + f64 per-CTA norm partials. */
    CUdeviceptr desc_dev;
    size_t desc_alloc;
    uint64_t desc_bytes;
    uint64_t blk_off;    /* byte offset of the block table inside the descriptor */
    uint64_t part_off;   /* byte offset of the per-CTA f64 norm partials */
    uint64_t graph_mask; /* CUDA Graph ids (bits 1..63) captured with this descriptor */
    uint64_t chunk;
    uint64_t total_numel;
    uint32_t n_blocks;
    RtDtype grad_dt;
} RtOptimList;

/* A GPU-resident state minted by OPTIM_STATE_NEW plus host-side step-order
 * bookkeeping: each finalizing GRAD_NORM opens a new norm round; a USE_NORM
 * optimizer launch must consume a fresh, fully finalized round, and the
 * advancing (non-NO_ADVANCE) launch closes it. This rejects mis-ordered
 * multi-list sequences that would read already-advanced step / scale values,
 * stale found_inf / clip_coef, or leak un-finalized norm partials. */
typedef struct {
    uint64_t h;
    uint64_t norm_round;
    uint64_t adv_round;
    uint64_t step_ub;    /* upper bound on device img.step; exact while step_exact is true */
    bool norm_pending;   /* NO_FINALIZE partials accumulated but not yet published */
    bool step_exact;     /* true iff no skippable USE_NORM advance since last exact sync */
} RtOptimStateReg;

/* Descriptor released while a live CUDA Graph may still replay kernels that
 * read it: kept out of the allocator pool until all those graphs are freed. */
typedef struct {
    CUdeviceptr dev;
    size_t alloc;
    uint64_t graph_mask;
} RtOptimZombie;

/* OPTIM_TRAIN_* (RT_TRAIN_OPT_MODULE in rt_cuda_optim_ptx.h), lazy-loaded. */
typedef struct {
    CUmodule mod;
    CUfunction adamw, sumsq, reduce, eclear, escatter, esumsq;
} RtTrainOpt;

/* One optimizer span of an OPTIM_TRAIN span list: operand handles (p, g, m, v, shadow, mask; 0 = absent), their
 * element offsets, the device address and size each slot had when the span was set, count, gkind and rowlen. */
enum { RT_TS_P, RT_TS_G, RT_TS_M, RT_TS_V, RT_TS_SHADOW, RT_TS_MASK, RT_TS_NOPS };
typedef struct {
    uint64_t h[RT_TS_NOPS];
    int64_t off[RT_TS_NOPS];
    CUdeviceptr base[RT_TS_NOPS];
    int64_t numel[RT_TS_NOPS];
    int64_t count, gkind, rowlen;
    bool set;
} RtTrainSpanRec;

/* A span list minted by OPTIM_TRAIN_SPANS_NEW. Its packed table lives in a private device allocation (never a
 * slot handle); a descriptor captured by a live CUDA Graph is parked until that graph is freed. */
typedef struct {
    bool in_use, packed;
    int n;
    RtTrainSpanRec *recs;
    CUdeviceptr dev;
    size_t alloc;
    uint64_t bytes;
    uint64_t graph_mask;
} RtTrainSpanList;

#define RT_TRAIN_MAX_LISTS 16

typedef struct {
    RtState *st;
    RtTrainFused train;
    RtTrainOpt topt;
    RtTrainSpanList tspans[RT_TRAIN_MAX_LISTS];
    CUfunction fn_gnorm_f32;
    CUfunction fn_gnorm_bf16;
    CUfunction fn_adamw_f32;
    CUfunction fn_adamw_amp;
    CUfunction fn_sgd_f32;
    CUfunction fn_zero;
    RtOptimList lists[RT_OPTIM_MAX_LISTS];
    RtOptimStateReg states[RT_OPTIM_MAX_STATES];
    RtOptimZombie *zombies;
    int n_zombies;
    int cap_zombies;
    CUdeviceptr multi_step_dev;
    size_t multi_step_alloc;
} RtOptimCtx;

static void rt_optim_err(char *errcode, const char *code, char *errbuf, size_t errsz, const char *msg) {
    if (errcode) strcpy(errcode, code);
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg);
}
#define O_ERR(c, m) rt_optim_err(errcode, (c), errbuf, errsz, (m))

/* Frees a list's host arrays and clears it (the descriptor must already be
 * released with rt_optim_release_desc). */
static void rt_optim_list_reset(RtOptimList *l) {
    free(l->handles);
    free(l->wd);
    memset(l, 0, sizeof(*l));
}

/* True iff any CUDA Graph id in mask is still live. */
static bool rt_optim_graphs_live(RtState *st, uint64_t mask) {
    for (int g = 1; g < RT_MAX_CGRAPHS && g < 64; ++g) {
        if ((mask & (1ULL << g)) && st->cgraphs[g].in_use) return true;
    }
    return false;
}

/* Returns zombie descriptors whose graphs have all been freed to the pool. */
static void rt_optim_reap_zombies(RtState *st, RtOptimCtx *cx) {
    for (int i = 0; i < cx->n_zombies;) {
        if (!rt_optim_graphs_live(st, cx->zombies[i].graph_mask)) {
            rt_cuda_free_dev(st, cx->zombies[i].dev, cx->zombies[i].alloc);
            cx->zombies[i] = cx->zombies[--cx->n_zombies];
        } else {
            ++i;
        }
    }
}

/* Releases a list's private descriptor: back to the pool (after a stream sync)
 * unless a live CUDA Graph captured it, in which case it becomes a zombie that
 * is reaped once those graphs are freed (no graph replay can read reused VRAM). */
static void rt_optim_release_desc(RtState *st, RtOptimCtx *cx, RtOptimList *l) {
    if (!l->desc_dev) return;
    if (st->active_bytes >= l->desc_bytes) st->active_bytes -= l->desc_bytes;
    else st->active_bytes = 0;
    bool parked = false;
    if (rt_optim_graphs_live(st, l->graph_mask)) {
        if (cx->n_zombies == cx->cap_zombies) {
            if (cx->cap_zombies >= 0 && cx->cap_zombies <= INT_MAX / 2) {
                int nc = cx->cap_zombies ? cx->cap_zombies * 2 : 16;
                size_t zbytes = 0;
                if (!__builtin_mul_overflow((size_t)nc, sizeof(RtOptimZombie), &zbytes)) {
                    RtOptimZombie *nz = (RtOptimZombie *)realloc(cx->zombies, zbytes);
                    if (nz) { cx->zombies = nz; cx->cap_zombies = nc; }
                }
            }
        }
        if (cx->n_zombies < cx->cap_zombies) {
            cx->zombies[cx->n_zombies].dev = l->desc_dev;
            cx->zombies[cx->n_zombies].alloc = l->desc_alloc;
            cx->zombies[cx->n_zombies].graph_mask = l->graph_mask;
            cx->n_zombies++;
            parked = true;
        }
        /* If the zombie table cannot grow, leak the (small) descriptor rather
         * than hand VRAM a live graph still reads back to the allocator. */
        if (!parked) parked = true;
    }
    if (!parked) {
        if (!st->poisoned && st->cu.stream) (void)rt_cuda_sync(st);
        rt_cuda_free_dev(st, l->desc_dev, l->desc_alloc);
    }
    l->desc_dev = 0;
    l->desc_alloc = 0;
    l->desc_bytes = 0;
    l->graph_mask = 0;
    l->packed = false;
}

/* Frees the host registry plus every private descriptor / zombie. Installed as
 * st->cu.optim_ctx_free and called by rt_cuda_shutdown after all CUDA Graph
 * execs are destroyed (memory is returned with cuMemFree directly because the
 * allocator pool may already be drained). */
static void rt_cuda_optim_ctx_free(void *p) {
    RtOptimCtx *cx = (RtOptimCtx *)p;
    if (!cx) return;
    RtState *st = cx->st;
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool cu_ok = st && st->cu.loaded && !st->poisoned && !cap_blocked;
    for (int i = 0; i < RT_OPTIM_MAX_LISTS; ++i) {
        RtOptimList *l = &cx->lists[i];
        if (cu_ok && l->desc_dev && st->cu.cuMemFree_v2) st->cu.cuMemFree_v2(l->desc_dev);
        if (l->in_use) rt_optim_list_reset(l);
    }
    for (int i = 0; i < cx->n_zombies; ++i) {
        if (cu_ok && cx->zombies[i].dev && st->cu.cuMemFree_v2) st->cu.cuMemFree_v2(cx->zombies[i].dev);
    }
    if (cu_ok && cx->multi_step_dev && st->cu.cuMemFree_v2) st->cu.cuMemFree_v2(cx->multi_step_dev);
    if (cx->train.mod) {
        if (cu_ok && st->cu.cuModuleUnload) st->cu.cuModuleUnload(cx->train.mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)cx->train.mod);
    }
    if (cx->topt.mod) {
        if (cu_ok && st->cu.cuModuleUnload) st->cu.cuModuleUnload(cx->topt.mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)cx->topt.mod);
    }
    for (int i = 0; i < RT_TRAIN_MAX_LISTS; ++i) {
        if (cu_ok && cx->tspans[i].dev && st->cu.cuMemFree_v2) st->cu.cuMemFree_v2(cx->tspans[i].dev);
        free(cx->tspans[i].recs);
    }
    free(cx->zombies);
    free(cx);
}

static RtOptimCtx *rt_optim_ctx(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded) {
        O_ERR("ERR_NO_CUDA", "training and optimizer verbs require the CUDA backend");
        return NULL;
    }
    if (!st->cu.optim_ctx) {
        RtOptimCtx *cx = (RtOptimCtx *)calloc(1, sizeof(RtOptimCtx));
        if (!cx) {
            O_ERR("ERR_OOM", "optim context allocation failed");
            return NULL;
        }
        cx->st = st;
        st->cu.optim_ctx = cx;
        st->cu.optim_ctx_free = rt_cuda_optim_ctx_free;
    }
    return (RtOptimCtx *)st->cu.optim_ctx;
}

static bool rt_cuda_ensure_optim_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtOptimCtx *cx = rt_optim_ctx(st, errcode, errbuf, errsz);
    if (!cx) return false;
    if (st->cu.optim_mod) return true;
    if (st->cu.is_capturing) {
        /* Module loading is not a stream op and must not run inside a capture. */
        O_ERR("ERR_INVALID_ARG", "optim PTX module not loaded yet: issue an OPTIM_* setup call before CGRAPH_BEGIN");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    O_ERR("ERR_NO_CUDA", "optim: built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_OPTIM_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleLoadDataEx(optim) failed: %d", r);
        return false;
    }
    bool ok = true;
    ok = ok && st->cu.cuModuleGetFunction(&cx->fn_gnorm_f32, mod, "alien_optim_gnorm_f32") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&cx->fn_gnorm_bf16, mod, "alien_optim_gnorm_bf16") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&cx->fn_adamw_f32, mod, "alien_optim_adamw_f32") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&cx->fn_adamw_amp, mod, "alien_optim_adamw_amp_bf16") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&cx->fn_sgd_f32, mod, "alien_optim_sgd_f32") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&cx->fn_zero, mod, "alien_optim_zero") == CUDA_SUCCESS;
    if (!ok) {
        st->cu.cuModuleUnload(mod);
        O_ERR("ERR_CUDA", "cuModuleGetFunction(optim) failed");
        return false;
    }
    st->cu.optim_mod = mod;
    return true;
#endif
}

static int rt_optim_kind_arity(int kind) {
    switch (kind) {
        case RT_OPTIM_KIND_G: return 1;
        case RT_OPTIM_KIND_ADAM: return 4;
        case RT_OPTIM_KIND_AMP: return 5;
        case RT_OPTIM_KIND_SGD: return 3;
        default: return 0;
    }
}

static int rt_optim_parse_kind(const char *s) {
    if (strcmp(s, "G") == 0) return RT_OPTIM_KIND_G;
    if (strcmp(s, "ADAM") == 0) return RT_OPTIM_KIND_ADAM;
    if (strcmp(s, "AMP") == 0) return RT_OPTIM_KIND_AMP;
    if (strcmp(s, "SGD") == 0) return RT_OPTIM_KIND_SGD;
    return 0;
}

/* Pointer word (1-based inside the 64 B tensor entry) of each tuple's grad. */
static uint32_t rt_optim_grad_word(int kind) {
    return kind == RT_OPTIM_KIND_G ? 1u : 2u;
}

/* Expected dtype of tuple member j for a list kind (DT_F32 / DT_BF16), or -1
 * when G lists accept either f32 or bf16 grads (uniform per list). */
static int rt_optim_member_dtype(int kind, int j) {
    if (kind == RT_OPTIM_KIND_G) return -1;
    if (kind == RT_OPTIM_KIND_AMP && (j == 1 || j == 4)) return (int)DT_BF16;
    return (int)DT_F32;
}

static RtOptimList *rt_optim_get_list(RtState *st, const char *tok, char *errcode, char *errbuf, size_t errsz) {
    RtOptimCtx *cx = rt_optim_ctx(st, errcode, errbuf, errsz);
    if (!cx) return NULL;
    int lid = 0;
    if (!rt_parse_int(tok, &lid) || lid <= 0 || lid >= RT_OPTIM_MAX_LISTS || !cx->lists[lid].in_use) {
        O_ERR("ERR_INVALID_ARG", "invalid optimizer list id");
        return NULL;
    }
    return &cx->lists[lid];
}

static int rt_optim_cmp_u64(const void *a, const void *b) {
    uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
    return (x > y) - (x < y);
}

/* Validates every tuple of a list (live CUDA slots, dtypes, equal numel,
 * all buffers distinct) and returns the grad dtype. */
static bool rt_optim_validate_list(RtState *st, RtOptimList *l, RtDtype *out_grad_dt,
                                   char *errcode, char *errbuf, size_t errsz) {
    size_t nptr = (size_t)l->n_tensors * (size_t)l->arity;
    uint64_t *ptrs = (uint64_t *)malloc((nptr > 0 ? nptr : 1) * sizeof(uint64_t));
    if (!ptrs) { O_ERR("ERR_OOM", "optim validate alloc failed"); return false; }
    RtDtype gdt = DT_F32;
    bool ok = true;
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    for (int t = 0; t < l->n_tensors && ok; ++t) {
        int64_t numel = -1;
        for (int j = 0; j < l->arity; ++j) {
            uint64_t hh = l->handles[(size_t)t * (size_t)l->arity + (size_t)j];
            RtSlot *s = rt_lookup_handle(st, hh);
            if (!s || !s->is_cuda || s->dev_ptr == 0) {
                if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "optim list tensor %d member %d is not a live CUDA slot", t, j);
                ok = false; break;
            }
            for (int k = 0; cx && k < RT_OPTIM_MAX_STATES; ++k) {
                if (cx->states[k].h == hh) {
                    if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
                    snprintf(errbuf, errsz, "optim list tensor %d member %d is an optimizer state handle", t, j);
                    ok = false; break;
                }
            }
            if (!ok) break;
            int want = rt_optim_member_dtype(l->kind, j);
            if (want < 0) {
                if (s->dtype != DT_F32 && s->dtype != DT_BF16) {
                    if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
                    snprintf(errbuf, errsz, "optim G list tensor %d must be f32 or bf16", t);
                    ok = false; break;
                }
                if (t == 0) gdt = s->dtype;
                else if (s->dtype != gdt) {
                    if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
                    snprintf(errbuf, errsz, "optim G list mixes f32 and bf16 grads (tensor %d)", t);
                    ok = false; break;
                }
            } else if ((int)s->dtype != want) {
                if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "optim list tensor %d member %d has the wrong dtype", t, j);
                ok = false; break;
            }
            if (j == 0) numel = s->numel;
            else if (s->numel != numel) {
                if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "optim list tensor %d members disagree on numel", t);
                ok = false; break;
            }
            ptrs[(size_t)t * (size_t)l->arity + (size_t)j] = (uint64_t)s->dev_ptr;
        }
    }
    if (ok && nptr > 1) {
        qsort(ptrs, nptr, sizeof(uint64_t), rt_optim_cmp_u64);
        for (size_t i = 1; i < nptr; ++i) {
            if (ptrs[i] == ptrs[i - 1]) {
                O_ERR("ERR_INVALID_ARG", "optim list repeats a buffer (all tuple members must be distinct)");
                ok = false; break;
            }
        }
    }
    free(ptrs);
    if (ok) {
        if (l->kind == RT_OPTIM_KIND_AMP) gdt = DT_BF16;
        else if (l->kind != RT_OPTIM_KIND_G) gdt = DT_F32;
        *out_grad_dt = gdt;
    }
    return ok;
}

/* Re-checks at launch time that every tensor slot baked into the (private)
 * descriptor is still live: a slot keeps its device address for its whole
 * lifetime and freed handles fail the generation check, so a freed or
 * reallocated buffer is refused instead of corrupted on the GPU. */
static bool rt_optim_check_live(RtState *st, RtOptimList *l, char *errcode, char *errbuf, size_t errsz) {
    if (!l->packed || !l->desc_dev) {
        O_ERR("ERR_INVALID_ARG", "optim list is not packed (OPTIM_PACK_LIST)");
        return false;
    }
    size_t n = (size_t)l->n_tensors * (size_t)l->arity;
    for (size_t i = 0; i < n; ++i) {
        RtSlot *s = rt_lookup_handle(st, l->handles[i]);
        if (!s || !s->is_cuda) {
            if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "optim list tensor %zu member %zu was freed; repack the list",
                     i / (size_t)l->arity, i % (size_t)l->arity);
            return false;
        }
    }
    return true;
}

/* Returns the live CUDA state slot for handle h iff it was minted by OPTIM_STATE_NEW. */
static RtSlot *rt_optim_state_by_handle(RtState *st, uint64_t h, RtOptimStateReg **out_reg,
                                        char *errcode, char *errbuf, size_t errsz) {
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    RtOptimStateReg *reg = NULL;
    if (cx && h != 0) {
        for (int i = 0; i < RT_OPTIM_MAX_STATES; ++i) {
            if (cx->states[i].h == h) { reg = &cx->states[i]; break; }
        }
    }
    RtSlot *s = reg ? rt_lookup_any(st, h) : NULL;
    if (!s || !s->is_cuda || s->dtype != DT_F32 || s->numel < RT_OPTIM_STATE_LANES) {
        O_ERR("ERR_INVALID_ARG", "optim state must be a CUDA f32 slot from OPTIM_STATE_NEW");
        return NULL;
    }
    if (out_reg) *out_reg = reg;
    return s;
}

/* Only handles minted by OPTIM_STATE_NEW (and still live) are accepted, so an
 * ordinary f32 tensor can never be mistaken for (and corrupted as) the state. */
static RtSlot *rt_optim_state_slot(RtState *st, const char *tok, RtOptimStateReg **out_reg,
                                   char *errcode, char *errbuf, size_t errsz) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) {
        O_ERR("ERR_INVALID_ARG", "optim state must be a CUDA f32 slot from OPTIM_STATE_NEW");
        return NULL;
    }
    return rt_optim_state_by_handle(st, h, out_reg, errcode, errbuf, errsz);
}

/* GradScaler scale must be a normal f32 whose f32 reciprocal is finite. */
static bool rt_optim_scale_ok(double scale) {
    float f = (float)scale;
    return isfinite(scale) && f >= FLT_MIN && isfinite(f) && isfinite((float)(1.0 / (double)f));
}

static bool rt_optim_parse_f64(const char *s, double *out) {
    if (!s || !*s) return false;
    char *end = NULL;
    errno = 0;
    double v = strtod(s, &end);
    if (!end || *end != '\0' || errno == ERANGE) return false;
    *out = v;
    return true;
}

/* Default per-CTA chunk (elements, multiple of 1024). A100 sweep over GPT-4L
 * (3.3M) and GPT-12L (98M), f32 and AMP: 8192 is best or within noise of the
 * best everywhere (1024: +45% / +28%, 65536: +75% on small models). */
static uint64_t rt_optim_auto_chunk(uint64_t total) {
    (void)total;
    return 8192;
}

static bool rt_optim_pack(RtState *st, RtOptimList *l, uint64_t chunk_req,
                          char *payload, size_t payload_sz,
                          char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_PACK_LIST is not allowed during CUDA Graph capture");
        return false;
    }
    if (l->n_added != l->n_tensors) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "optim list has %d of %d tensors", l->n_added, l->n_tensors);
        return false;
    }
    RtDtype gdt = DT_F32;
    if (!rt_optim_validate_list(st, l, &gdt, errcode, errbuf, errsz)) return false;
    uint64_t total = 0;
    for (int t = 0; t < l->n_tensors; ++t) {
        RtSlot *s = rt_lookup_handle(st, l->handles[(size_t)t * (size_t)l->arity]);
        total += (uint64_t)s->numel;
    }
    uint64_t chunk = chunk_req ? chunk_req : rt_optim_auto_chunk(total);
    if (chunk < 1024 || chunk > (1ULL << 24) || (chunk % 1024) != 0) {
        O_ERR("ERR_INVALID_ARG", "optim chunk must be a multiple of 1024 in [1024, 2^24]");
        return false;
    }
    uint64_t nblk = 0;
    for (int t = 0; t < l->n_tensors; ++t) {
        RtSlot *s = rt_lookup_handle(st, l->handles[(size_t)t * (size_t)l->arity]);
        uint64_t nc = ((uint64_t)s->numel + chunk - 1) / chunk;
        if (nc > 0xFFFFFFFFULL) {
            O_ERR("ERR_INVALID_ARG", "optim tensor has too many chunks");
            return false;
        }
        nblk += nc;
    }
    bool dummy = (nblk == 0);
    if (dummy) nblk = 1;
    if (nblk > 0x7FFFFFFFULL) {
        O_ERR("ERR_INVALID_ARG", "optim list needs more than 2^31-1 CTAs; raise the chunk");
        return false;
    }
    uint64_t tens_words = ((uint64_t)l->n_tensors + 1ULL) * 8ULL;
    uint64_t words = 8ULL + tens_words + nblk;          /* uploaded part */
    uint64_t part_off = words * 8ULL;                   /* f64 partials follow (device-only) */
    uint64_t desc_bytes = part_off + nblk * 8ULL;
    uint64_t *host = (uint64_t *)calloc((size_t)words, sizeof(uint64_t));
    if (!host) { O_ERR("ERR_OOM", "optim descriptor host alloc failed"); return false; }
    uint64_t blk_off = (8ULL + tens_words) * 8ULL;
    host[0] = RT_OPTIM_MAGIC | ((uint64_t)l->kind << 32);
    host[1] = (uint64_t)l->n_tensors;
    host[2] = nblk;
    host[3] = chunk;
    host[4] = 8;
    host[5] = 64;
    host[6] = blk_off;
    uint64_t b = 0;
    for (int t = 0; t < l->n_tensors; ++t) {
        uint64_t *e = host + 8 + (size_t)t * 8;
        RtSlot *s0 = rt_lookup_handle(st, l->handles[(size_t)t * (size_t)l->arity]);
        e[0] = (uint64_t)s0->numel;
        for (int j = 0; j < l->arity; ++j) {
            RtSlot *s = rt_lookup_handle(st, l->handles[(size_t)t * (size_t)l->arity + (size_t)j]);
            e[1 + j] = (uint64_t)s->dev_ptr;
        }
        double wd = l->wd ? l->wd[t] : -1.0;
        memcpy(&e[6], &wd, sizeof(double));
        uint64_t nc = ((uint64_t)s0->numel + chunk - 1) / chunk;
        for (uint64_t c = 0; c < nc; ++c) host[8 + tens_words + b++] = ((uint64_t)t << 32) | c;
    }
    {
        /* Zero-numel dummy entry (index n_tensors) with wd = -1. */
        double wd = -1.0;
        memcpy(&host[8 + (size_t)l->n_tensors * 8 + 6], &wd, sizeof(double));
    }
    if (dummy) host[8 + tens_words] = ((uint64_t)l->n_tensors << 32);

    if (desc_bytes > RT_MAX_SLOT_BYTES) {
        free(host);
        O_ERR("ERR_INVALID_ARG", "optim descriptor too large");
        return false;
    }
    /* Release a previous descriptor of this list (parked if a live graph uses it). */
    rt_optim_release_desc(st, (RtOptimCtx *)st->cu.optim_ctx, l);
    CUdeviceptr dev = 0;
    size_t alloc = 0;
    if (!rt_cuda_alloc_dev(st, (size_t)desc_bytes, &dev, &alloc)) {
        free(host);
        O_ERR("ERR_OOM", "optim descriptor device allocation failed");
        return false;
    }
    CUresult r = rt_cuda_sync(st);
    if (r == CUDA_SUCCESS) r = st->cu.cuMemcpyHtoD_v2(dev, host, (size_t)words * sizeof(uint64_t));
    free(host);
    if (r != CUDA_SUCCESS) {
        rt_cuda_free_dev(st, dev, alloc);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "optim descriptor upload failed: %d", r);
        return false;
    }
    st->active_bytes += (size_t)desc_bytes;
    if (st->active_bytes > st->peak_bytes) st->peak_bytes = st->active_bytes;
    l->packed = true;
    l->desc_dev = dev;
    l->desc_alloc = alloc;
    l->desc_bytes = desc_bytes;
    l->blk_off = blk_off;
    l->part_off = part_off;
    l->graph_mask = 0;
    l->chunk = chunk;
    l->total_numel = total;
    l->n_blocks = (uint32_t)nblk;
    l->grad_dt = gdt;
    snprintf(payload, payload_sz, "%u %" PRIu64 " %" PRIu64 " %" PRIu64, l->n_blocks, total, chunk, desc_bytes);
    return true;
}

static bool rt_optim_launch(RtState *st, CUfunction fn, RtOptimList *l, void **params, const char *what,
                            char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(fn, l->n_blocks, 1u, 1u, RT_OPTIM_THREADS, 1u, 1u, 0,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "%s launch failed: %d", what, r);
        return false;
    }
    /* Remember graphs that baked this descriptor in (see rt_optim_release_desc). */
    if (st->cu.is_capturing && st->cu.capturing_gid > 0 && st->cu.capturing_gid < 64) {
        l->graph_mask |= 1ULL << st->cu.capturing_gid;
    }
    st->cuda_launches++;
    return true;
}

/* Host step-order rules for an optimizer launch (see RtOptimStateReg). The
 * scaler needs GRAD_NORM's inf/NaN detection, so USE_SCALER / SCALER_UPDATE
 * require USE_NORM; a USE_NORM launch needs a fresh, fully finalized norm. */
static bool rt_optim_check_round(const RtOptimStateReg *reg, uint32_t flags,
                                 char *errcode, char *errbuf, size_t errsz) {
    if ((flags & (RT_OPTIM_F_USE_SCALER | RT_OPTIM_F_SCALER_UPDATE)) && !(flags & RT_OPTIM_F_USE_NORM)) {
        O_ERR("ERR_INVALID_ARG", "USE_SCALER / SCALER_UPDATE require USE_NORM (GRAD_NORM provides found_inf)");
        return false;
    }
    if (!(flags & RT_OPTIM_F_USE_NORM)) return true;
    if (reg->norm_pending) {
        O_ERR("ERR_INVALID_ARG", "GRAD_NORM partials (NO_FINALIZE) are not finalized: the finalizing GRAD_NORM must be the last norm launch");
        return false;
    }
    if (reg->norm_round == reg->adv_round) {
        O_ERR("ERR_INVALID_ARG", "no fresh GRAD_NORM since this state last advanced: run GRAD_NORM every step and make the "
                     "advancing optimizer launch the step's last (others NO_ADVANCE)");
        return false;
    }
    return true;
}

static bool rt_optim_check_step_ceiling(RtState *st, RtSlot *state, RtOptimStateReg *reg, uint32_t flags, char *ec, char *eb, size_t esz);
static int rt_optim_cgraph_slot(RtState *st, uint64_t sh, bool create, char *ec, char *eb, size_t esz) {
    if (!st->cu.is_capturing || st->cu.capturing_gid <= 0 || st->cu.capturing_gid >= RT_MAX_CGRAPHS) return -2;
    RtCudaGraph *cg = &st->cgraphs[st->cu.capturing_gid];
    for (uint8_t i = 0; i < cg->n_optim_adv; ++i) if (cg->optim_state_h[i] == sh) return (int)i;
    if (!create) return -3;
    if (cg->n_optim_adv >= 4u) { rt_optim_err(ec, "ERR_CAPTURE", eb, esz, "raw CGRAPH supports at most 4 optimizer states"); return -1; }
    uint8_t n = cg->n_optim_adv++;
    cg->optim_state_h[n] = sh; cg->optim_req[n] = 0u; cg->optim_adv[n] = 0u; cg->optim_skip[n] = 0u; cg->optim_norm[n] = 0u;
    return (int)n;
}
static bool rt_optim_cgraph_opt_step(RtState *st, const RtOptimStateReg *reg, uint32_t flags, bool commit, char *ec, char *eb, size_t esz) {
    if ((flags & (RT_OPTIM_F_USE_SCALER | RT_OPTIM_F_SCALER_UPDATE)) && !(flags & RT_OPTIM_F_USE_NORM)) {
        rt_optim_err(ec, "ERR_INVALID_ARG", eb, esz, "USE_SCALER / SCALER_UPDATE require USE_NORM"); return false;
    }
    int idx = rt_optim_cgraph_slot(st, reg->h, commit, ec, eb, esz);
    if (idx == -1) return false;
    if (idx == -2) return (!commit && (flags & RT_OPTIM_F_USE_NORM)) ? rt_optim_check_round(reg, flags, ec, eb, esz) : true;
    RtCudaGraph *cg = &st->cgraphs[st->cu.capturing_gid];
    uint8_t nf = (idx >= 0) ? cg->optim_norm[idx] : 0u;
    if (!commit) {
        if (idx < 0 && cg->n_optim_adv >= 4u) { rt_optim_err(ec, "ERR_CAPTURE", eb, esz, "raw CGRAPH supports at most 4 optimizer states"); return false; }
        if (flags & RT_OPTIM_F_USE_NORM) {
            if (nf & 1u) { rt_optim_err(ec, "ERR_INVALID_ARG", eb, esz, "GRAD_NORM partials (NO_FINALIZE) are not finalized"); return false; }
            if (!(nf & 2u)) {
                if (nf & 8u) { rt_optim_err(ec, "ERR_INVALID_ARG", eb, esz, "no fresh GRAD_NORM since this state last advanced"); return false; }
                if (!rt_optim_check_round(reg, flags, ec, eb, esz)) return false;
            }
        }
        return true;
    }
    uint32_t req = cg->optim_adv[idx] + 1u;
    if (req > cg->optim_req[idx]) cg->optim_req[idx] = req;
    if (!(flags & RT_OPTIM_F_NO_ADVANCE)) cg->optim_adv[idx]++;
    if (flags & RT_OPTIM_F_USE_NORM) {
        cg->optim_skip[idx] |= 1u;
        if (nf & 2u) { if (!(flags & RT_OPTIM_F_NO_ADVANCE)) cg->optim_norm[idx] = (uint8_t)((nf & ~2u) | 8u); }
        else { cg->optim_norm[idx] = (uint8_t)(nf | 4u | ((flags & RT_OPTIM_F_NO_ADVANCE) ? 0u : 8u)); }
    }
    return true;
}
/* Validates/records PT_NORM_EXPORT pending-partials consumption (kernel zeroes state accumulators). */
static bool rt_optim_cgraph_norm_pending(RtState *st, RtOptimStateReg *reg, bool commit, char *ec, char *eb, size_t esz) {
    if (!reg) { rt_optim_err(ec, "ERR_INVALID_ARG", eb, esz, "PT_NORM_EXPORT: state has no pending NO_FINALIZE grad-norm partials"); return false; }
    if (!st->cu.is_capturing) {
        if (!reg->norm_pending) { rt_optim_err(ec, "ERR_INVALID_ARG", eb, esz, "PT_NORM_EXPORT: state has no pending NO_FINALIZE grad-norm partials"); return false; }
        if (commit) { reg->norm_pending = false; reg->adv_round = reg->norm_round; }
        return true;
    }
    int idx = rt_optim_cgraph_slot(st, reg->h, false, ec, eb, esz);
    if (idx == -1) return false;
    if (idx == -2) {
        if (reg->norm_pending) return true;
        rt_optim_err(ec, "ERR_INVALID_ARG", eb, esz, "PT_NORM_EXPORT: state has no pending NO_FINALIZE grad-norm partials"); return false;
    }
    RtCudaGraph *cg = &st->cgraphs[st->cu.capturing_gid];
    uint8_t nf = (idx >= 0) ? cg->optim_norm[idx] : 0u;
    if (nf & 8u) {
        if (!(nf & 1u)) { rt_optim_err(ec, "ERR_INVALID_ARG", eb, esz, "PT_NORM_EXPORT: state has no pending NO_FINALIZE grad-norm partials"); return false; }
        if (commit) cg->optim_norm[idx] = (uint8_t)((nf & ~3u) | 8u);
        return true;
    }
    if (!reg->norm_pending) {
        rt_optim_err(ec, "ERR_INVALID_ARG", eb, esz, "PT_NORM_EXPORT: state has no pending NO_FINALIZE grad-norm partials"); return false;
    }
    if (!commit) {
        if (idx < 0 && cg->n_optim_adv >= 4u) { rt_optim_err(ec, "ERR_CAPTURE", eb, esz, "raw CGRAPH supports at most 4 optimizer states"); return false; }
        return true;
    }
    idx = rt_optim_cgraph_slot(st, reg->h, true, ec, eb, esz);
    if (idx >= 0) cg->optim_norm[idx] = (uint8_t)((cg->optim_norm[idx] & ~3u) | 16u | 8u);
    return true;
}
/* Records a successful optimizer launch in the step-order bookkeeping. */
static void rt_optim_note_opt(RtOptimStateReg *reg, uint32_t flags) {
    if (!(flags & RT_OPTIM_F_NO_ADVANCE)) { if (flags & RT_OPTIM_F_USE_NORM) { reg->adv_round = reg->norm_round; reg->step_exact = false; } reg->step_ub++; }
}

static bool rt_optim_grad_norm(RtState *st, RtOptimList *l, RtSlot *state, RtOptimStateReg *reg,
                               float max_norm, uint32_t flags, char *errcode, char *errbuf, size_t errsz) {
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    if (!rt_optim_check_live(st, l, errcode, errbuf, errsz)) return false;
    if ((flags & ~RT_OPTIM_N_ALL) != 0) {
        O_ERR("ERR_INVALID_ARG", "unknown OPTIM_MULTI_GRAD_NORM flags");
        return false;
    }
    if (!(max_norm >= 0.0f) || isinf(max_norm)) {
        O_ERR("ERR_INVALID_ARG", "max_norm must be finite and >= 0 (0 = no clipping)");
        return false;
    }
    if (st->cu.is_capturing && rt_optim_cgraph_slot(st, reg->h, false, errcode, errbuf, errsz) == -3 &&
        st->cu.capturing_gid > 0 && st->cu.capturing_gid < RT_MAX_CGRAPHS &&
        st->cgraphs[st->cu.capturing_gid].n_optim_adv >= 4u) {
        O_ERR("ERR_CAPTURE", "raw CGRAPH supports at most 4 optimizer states");
        return false;
    }
    CUdeviceptr pblk = l->desc_dev + (CUdeviceptr)l->blk_off;
    CUdeviceptr ptens = l->desc_dev + 64;
    uint64_t chunk = l->chunk;
    CUdeviceptr pst = state->dev_ptr;
    uint32_t nb = l->n_blocks;
    uint32_t gword = rt_optim_grad_word(l->kind);
    CUdeviceptr ppart = l->desc_dev + (CUdeviceptr)l->part_off;
    void *params[9] = { &pblk, &ptens, &chunk, &pst, &nb, &gword, &max_norm, &flags, &ppart };
    CUfunction fn = (l->grad_dt == DT_BF16) ? cx->fn_gnorm_bf16 : cx->fn_gnorm_f32;
    if (!rt_optim_launch(st, fn, l, params, "OPTIM_MULTI_GRAD_NORM", errcode, errbuf, errsz)) return false;
    if (st->cu.is_capturing) {
        int idx = rt_optim_cgraph_slot(st, reg->h, true, errcode, errbuf, errsz);
        if (idx >= 0) {
            uint8_t *nf = &st->cgraphs[st->cu.capturing_gid].optim_norm[idx];
            *nf = (uint8_t)((*nf & ~3u) | ((flags & RT_OPTIM_N_NO_FINALIZE) ? 1u : 2u) | 8u);
        }
    } else if (flags & RT_OPTIM_N_NO_FINALIZE) {
        reg->norm_pending = true;
    } else {
        reg->norm_pending = false;
        reg->norm_round++;
    }
    return true;
}

static bool rt_optim_adamw(RtState *st, RtOptimList *l, RtSlot *state, RtOptimStateReg *reg,
                           double lr, double b1, double b2, double eps, double wd, uint32_t flags,
                           char *errcode, char *errbuf, size_t errsz) {
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    if (!rt_optim_check_live(st, l, errcode, errbuf, errsz)) return false;
    if (l->kind != RT_OPTIM_KIND_ADAM && l->kind != RT_OPTIM_KIND_AMP) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_MULTI_ADAMW needs an ADAM or AMP list");
        return false;
    }
    if ((flags & ~RT_OPTIM_F_ALL) != 0) {
        O_ERR("ERR_INVALID_ARG", "unknown OPTIM_MULTI_ADAMW flags");
        return false;
    }
    if (!isfinite(lr) || lr < 0.0 || !(b1 >= 0.0 && b1 < 1.0) || !(b2 >= 0.0 && b2 < 1.0) ||
        !(eps >= 0.0) || isinf(eps) || !(wd >= 0.0) || isinf(wd)) {
        O_ERR("ERR_INVALID_ARG", "bad AdamW hyperparameters");
        return false;
    }
    if (st->cu.is_capturing) {
        if (!rt_optim_cgraph_opt_step(st, reg, flags, false, errcode, errbuf, errsz) ||
            !rt_optim_check_step_ceiling(st, state, reg, flags, errcode, errbuf, errsz)) return false;
    } else if (!rt_optim_check_round(reg, flags, errcode, errbuf, errsz) ||
               !rt_optim_check_step_ceiling(st, state, reg, flags, errcode, errbuf, errsz)) return false;
    CUdeviceptr pblk = l->desc_dev + (CUdeviceptr)l->blk_off;
    CUdeviceptr ptens = l->desc_dev + 64;
    uint64_t chunk = l->chunk;
    CUdeviceptr pst = state->dev_ptr;
    uint32_t nb = l->n_blocks;
    void *params[11] = { &pblk, &ptens, &chunk, &pst, &nb, &flags, &lr, &b1, &b2, &eps, &wd };
    CUfunction fn = (l->kind == RT_OPTIM_KIND_AMP) ? cx->fn_adamw_amp : cx->fn_adamw_f32;
    if (!rt_optim_launch(st, fn, l, params, "OPTIM_MULTI_ADAMW", errcode, errbuf, errsz)) return false;
    if (st->cu.is_capturing) (void)rt_optim_cgraph_opt_step(st, reg, flags, true, errcode, errbuf, errsz);
    else rt_optim_note_opt(reg, flags);
    return true;
}

static bool rt_optim_sgd(RtState *st, RtOptimList *l, RtSlot *state, RtOptimStateReg *reg,
                         double lr, double mom, double damp, double wd, uint32_t flags,
                         char *errcode, char *errbuf, size_t errsz) {
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    if (!rt_optim_check_live(st, l, errcode, errbuf, errsz)) return false;
    if (l->kind != RT_OPTIM_KIND_SGD) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_MULTI_SGD needs an SGD list");
        return false;
    }
    if ((flags & ~RT_OPTIM_F_ALL) != 0) {
        O_ERR("ERR_INVALID_ARG", "unknown OPTIM_MULTI_SGD flags");
        return false;
    }
    if (!isfinite(lr) || lr < 0.0 || !(mom >= 0.0) || isinf(mom) || !isfinite(damp) ||
        !(wd >= 0.0) || isinf(wd) || ((flags & RT_OPTIM_F_DECOUPLED) && (mom <= 0.0 || damp != 0.0))) {
        O_ERR("ERR_INVALID_ARG", "bad SGD hyperparameters (nesterov needs momentum > 0 and dampening = 0)");
        return false;
    }
    if (st->cu.is_capturing) {
        if (!rt_optim_cgraph_opt_step(st, reg, flags, false, errcode, errbuf, errsz) ||
            !rt_optim_check_step_ceiling(st, state, reg, flags, errcode, errbuf, errsz)) return false;
    } else if (!rt_optim_check_round(reg, flags, errcode, errbuf, errsz) ||
               !rt_optim_check_step_ceiling(st, state, reg, flags, errcode, errbuf, errsz)) return false;
    CUdeviceptr pblk = l->desc_dev + (CUdeviceptr)l->blk_off;
    CUdeviceptr ptens = l->desc_dev + 64;
    uint64_t chunk = l->chunk;
    CUdeviceptr pst = state->dev_ptr;
    uint32_t nb = l->n_blocks;
    void *params[10] = { &pblk, &ptens, &chunk, &pst, &nb, &flags, &lr, &mom, &damp, &wd };
    if (!rt_optim_launch(st, cx->fn_sgd_f32, l, params, "OPTIM_MULTI_SGD", errcode, errbuf, errsz)) return false;
    if (st->cu.is_capturing) (void)rt_optim_cgraph_opt_step(st, reg, flags, true, errcode, errbuf, errsz);
    else rt_optim_note_opt(reg, flags);
    return true;
}

static bool rt_optim_zero(RtState *st, RtOptimList *l, char *errcode, char *errbuf, size_t errsz) {
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    if (!rt_optim_check_live(st, l, errcode, errbuf, errsz)) return false;
    CUdeviceptr pblk = l->desc_dev + (CUdeviceptr)l->blk_off;
    CUdeviceptr ptens = l->desc_dev + 64;
    uint64_t chunk = l->chunk;
    uint32_t word = rt_optim_grad_word(l->kind);
    uint32_t esize = (l->grad_dt == DT_BF16) ? 2u : 4u;
    void *params[5] = { &pblk, &ptens, &chunk, &word, &esize };
    return rt_optim_launch(st, cx->fn_zero, l, params, "OPTIM_MULTI_ZERO", errcode, errbuf, errsz);
}

/* Host image of the GPU-resident state (byte offsets documented above). */
typedef struct {
    double acc_sq;
    uint32_t acc_inf, norm_ticket;
    float total_norm, found_inf, clip_coef;
    uint32_t opt_ticket;
    double beta1_pow, beta2_pow;
    float step, scale;
    uint32_t growth_tracker, growth_interval;
    double growth_factor;
    float norm_sq;
    uint32_t skipped;
    double backoff_factor;
    double lr;
    uint8_t reserved[RT_OPTIM_STATE_LANES * 4 - 96];
} RtOptimStateImg;

_Static_assert(sizeof(RtOptimStateImg) == RT_OPTIM_STATE_LANES * 4, "optim state image size");
_Static_assert(offsetof(RtOptimStateImg, opt_ticket) == 28, "optim state opt_ticket offset");
_Static_assert(offsetof(RtOptimStateImg, beta1_pow) == 32, "optim state beta1_pow offset");
_Static_assert(offsetof(RtOptimStateImg, step) == 48, "optim state step offset");
_Static_assert(offsetof(RtOptimStateImg, scale) == 52, "optim state scale offset");
_Static_assert(offsetof(RtOptimStateImg, growth_factor) == 64, "optim state growth offset");
_Static_assert(offsetof(RtOptimStateImg, norm_sq) == 72, "optim state norm_sq offset");
_Static_assert(offsetof(RtOptimStateImg, skipped) == 76, "optim state skipped offset");
_Static_assert(offsetof(RtOptimStateImg, backoff_factor) == 80, "optim state backoff offset");
_Static_assert(offsetof(RtOptimStateImg, lr) == 88, "optim state lr offset");

static bool rt_optim_state_io(RtState *st, RtSlot *s, RtOptimStateImg *img, bool upload,
                              char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda) {
        if (!s || s->is_cuda || s->dtype != DT_F32 || s->numel < RT_OPTIM_STATE_LANES || !s->host_ptr) {
            O_ERR("ERR_INVALID_ARG", "CPU optim state must be an f32[64] slot");
            return false;
        }
        if (upload) memcpy(s->host_ptr, img, sizeof(*img));
        else memcpy(img, s->host_ptr, sizeof(*img));
        return true;
    }
    if (st->poisoned) { O_ERR("ERR_SESSION_POISONED", "session is poisoned"); return false; }
    if (st->cu.is_capturing) {
        O_ERR("ERR_INVALID_ARG", "optim state host I/O is not allowed during CUDA Graph capture");
        return false;
    }
    if (rt_cuda_sync(st) != CUDA_SUCCESS) {
        O_ERR("ERR_SESSION_POISONED", "CUDA sync before optim state I/O failed");
        return false;
    }
    CUresult r = upload ? st->cu.cuMemcpyHtoD_v2(s->dev_ptr, img, sizeof(*img))
                        : st->cu.cuMemcpyDtoH_v2(img, s->dev_ptr, sizeof(*img));
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "optim state %s failed: %d", upload ? "upload" : "download", r);
        return false;
    }
    return true;
}
static inline uint64_t rt_optim_decode_step(float s) {
    return (isfinite(s) && s >= 0.0f && s < 16777216.0f && floorf(s) == s) ? (uint64_t)s : 16777216ULL;
}
static bool rt_optim_refresh_step(RtState *st, RtSlot *sl, RtOptimStateReg *reg, RtOptimStateImg *out_img, char *ec, char *eb, size_t esz) {
    RtOptimStateImg img; if (!sl || !rt_optim_state_io(st, sl, &img, false, ec, eb, esz)) return false;
    reg->step_ub = rt_optim_decode_step(img.step);
    reg->step_exact = true; if (out_img) *out_img = img; return true;
}
static bool rt_optim_sync_inexact_steps(RtState *st, char *ec, char *eb, size_t esz) {
    if (!st || !st->is_cuda || st->cu.is_capturing || !st->cu.optim_ctx) return true;
    if (st->poisoned) { rt_optim_err(ec, "ERR_SESSION_POISONED", eb, esz, "session is poisoned"); return false; }
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    for (int i = 0; i < RT_OPTIM_MAX_STATES; ++i)
        if (cx->states[i].h && !cx->states[i].step_exact && cx->states[i].step_ub >= 16777216ULL) {
            RtSlot *sl = rt_lookup_any(st, cx->states[i].h);
            if (!sl) { cx->states[i].h = 0; continue; }
            if (!rt_optim_refresh_step(st, sl, &cx->states[i], NULL, ec, eb, esz)) return false;
        }
    return true;
}
static bool rt_optim_check_step_ceiling(RtState *st, RtSlot *state, RtOptimStateReg *reg, uint32_t flags, char *ec, char *eb, size_t esz) {
    if (!reg || reg->step_ub < 16777216ULL) return true;
    if (!st->cu.is_capturing && (!reg->step_exact || (flags & RT_OPTIM_F_USE_NORM))) {
        RtOptimStateImg img; if (!rt_optim_refresh_step(st, state, reg, &img, ec, eb, esz)) return false;
        if (reg->step_ub < 16777216ULL || ((flags & RT_OPTIM_F_USE_NORM) && img.found_inf != 0.0f && img.step == 16777216.0f)) return true;
    }
    rt_optim_err(ec, "ERR_INVALID_ARG", eb, esz, "optimizer step counter reached 2^24 float32 ceiling"); return false;
}
static bool rt_optim_cgraph_check_and_note(RtState *st, const RtCudaGraph *cg, int repeat, bool commit, char *ec, char *eb, size_t esz) {
    if (!cg || cg->n_optim_adv == 0 || repeat <= 0) return true;
    for (uint8_t i = 0; i < cg->n_optim_adv; ++i) {
        RtOptimStateReg *reg = NULL; RtSlot *sl = rt_lookup_any(st, cg->optim_state_h[i]);
        if (!sl || !rt_optim_state_by_handle(st, cg->optim_state_h[i], &reg, ec, eb, esz)) { if (commit) continue; return false; }
        uint8_t nf = cg->optim_norm[i];
        uint64_t add = (uint64_t)cg->optim_adv[i] * (uint64_t)repeat;
        if (commit) {
            if (add > 0) { reg->step_ub += add; if (cg->optim_skip[i]) reg->step_exact = false; }
            if (nf & 8u) {
                if (nf & 1u) reg->norm_pending = true;
                else if (nf & 2u) { reg->norm_pending = false; reg->norm_round++; }
                else { reg->norm_pending = false; reg->adv_round = reg->norm_round; }
            }
            continue;
        }
        if (nf & 16u) {
            if (!reg->norm_pending) {
                rt_optim_err(ec, "ERR_INVALID_ARG", eb, esz, "CGRAPH_LAUNCH: state has no pending NO_FINALIZE grad-norm partials"); return false;
            }
            if (repeat > 1 && (nf & 8u) && !(nf & 1u)) {
                rt_optim_err(ec, "ERR_INVALID_ARG", eb, esz, "CGRAPH_LAUNCH: repeat > 1 would reuse consumed pending GRAD_NORM"); return false;
            }
        }
        if (nf & 4u) {
            if (reg->norm_pending || reg->norm_round == reg->adv_round) {
                rt_optim_err(ec, "ERR_INVALID_ARG", eb, esz, "CGRAPH_LAUNCH: no fresh finalized GRAD_NORM for optimizer state"); return false;
            }
            if (repeat > 1 && (nf & 8u) && !(nf & 2u)) {
                rt_optim_err(ec, "ERR_INVALID_ARG", eb, esz, "CGRAPH_LAUNCH: repeat > 1 would reuse consumed GRAD_NORM"); return false;
            }
        }
        if (cg->optim_req[i] > 0) {
            uint64_t need = (uint64_t)cg->optim_adv[i] * (uint64_t)(repeat - 1) + (uint64_t)cg->optim_req[i];
            if (reg->step_ub + need > 16777216ULL) {
                if (!reg->step_exact && !rt_optim_refresh_step(st, sl, reg, NULL, ec, eb, esz)) return false;
                if (reg->step_ub + need > 16777216ULL) {
                    rt_optim_err(ec, "ERR_INVALID_ARG", eb, esz, "CGRAPH_LAUNCH: optimizer step counter would exceed 2^24 float32 ceiling"); return false;
                }
            }
        }
    }
    return true;
}

static bool rt_optim_parse_hex64(const char *s, uint64_t *out) {
    if (!s || !*s || s[0] == '+' || s[0] == '-') return false;
    if (s[0] == '0' && (s[1] == 'x' || s[1] == 'X')) s += 2;
    if (!*s) return false;
    char *end = NULL;
    errno = 0;
    unsigned long long v = strtoull(s, &end, 16);
    if (!end || *end != '\0' || errno == ERANGE) return false;
    *out = (uint64_t)v;
    return true;
}

static bool rt_optim_parse_hex32(const char *s, uint32_t *out) {
    uint64_t v = 0;
    if (!rt_optim_parse_hex64(s, &v) || v > 0xFFFFFFFFULL) return false;
    *out = (uint32_t)v;
    return true;
}

static RtSlot *rt_optim_state_slot_any(RtState *st, const char *tok, bool writable, RtOptimStateReg **out_reg,
                                       char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda) return rt_optim_state_slot(st, tok, out_reg, errcode, errbuf, errsz);
    uint64_t h = 0;
    if (out_reg) *out_reg = NULL;
    if (!rt_parse_u64(tok, &h)) {
        O_ERR("ERR_INVALID_ARG", "bad CPU optim state handle");
        return NULL;
    }
    RtSlot *s = rt_lookup_any(st, h);
    if (!s || s->is_cuda || s->dtype != DT_F32 || s->numel < RT_OPTIM_STATE_LANES || !s->host_ptr ||
        s->is_mmap || (writable && s->is_readonly)) {
        O_ERR("ERR_INVALID_ARG", "CPU optim state must be a writable f32[64] slot");
        return NULL;
    }
    return s;
}

/* -------------------------------------------------------------------------
 * RPC dispatcher. Returns 1 = handled OK, -1 = handled ERROR, 0 = unknown verb.
 * ------------------------------------------------------------------------- */

static int rt_cuda_train_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                       char *errcode, char *errbuf, size_t errsz) {
    if (strcmp(verb, "CUDA_CROSS_ENTROPY_FWD_BWD") == 0) {
        RtOptimCtx *cx = rt_optim_ctx(st, errcode, errbuf, errsz);
        return cx && rt_train_xent(st, &cx->train, toks, ntoks, errcode, errbuf, errsz) ? 1 : -1;
    }
    /* Reuse the XFORM fused backward kernels, including stride/alias validation. */
    bool swiglu = strcmp(verb, "CUDA_SWIGLU_BWD") == 0;
    if (!swiglu && strcmp(verb, "CUDA_RMSNORM_RESIDUAL_BWD") != 0) return 0;
    if (!st->is_cuda || !st->cu.loaded) {
        O_ERR("ERR_NO_CUDA", "fused backward requires the CUDA backend");
        return -1;
    }
    bool ok = swiglu ? rt_xf_swiglu_bwd(st, toks, ntoks, errcode, errbuf, errsz)
                     : rt_xf_rmsnorm_bwd(st, toks, ntoks, errcode, errbuf, errsz);
    return ok ? 1 : -1;
}

/* ---- OPTIM_TRAIN_* (training-step span kernels; RT_TRAIN_OPT_MODULE in rt_cuda_optim_ptx.h) ---- */

#define RT_TRAIN_SPAN_WORDS 8
#define RT_TRAIN_MAX_SPANS 4096

static bool rt_train_opt_ensure(RtState *st, RtOptimCtx *cx, char *errcode, char *errbuf, size_t errsz) {
    if (cx->topt.mod) return true;
    if (st->cu.is_capturing) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN_* module not loaded yet: issue OPTIM_TRAIN_SPANS before CGRAPH_BEGIN");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    O_ERR("ERR_NO_CUDA", "train_opt: built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, RT_TRAIN_OPT_MODULE, 0, NULL, NULL) != CUDA_SUCCESS || !mod) {
        O_ERR("ERR_CUDA", "cuModuleLoadDataEx(OPTIM_TRAIN) failed");
        return false;
    }
    RtTrainOpt t = {.mod = mod};
    if (st->cu.cuModuleGetFunction(&t.adamw, mod, "alien_train_span_adamw") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&t.sumsq, mod, "alien_train_span_sumsq") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&t.reduce, mod, "alien_train_splitk_reduce") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&t.eclear, mod, "alien_train_embed_clear") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&t.escatter, mod, "alien_train_embed_scatter") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&t.esumsq, mod, "alien_train_embed_sumsq") != CUDA_SUCCESS) {
        st->cu.cuModuleUnload(mod);
        O_ERR("ERR_CUDA", "cuModuleGetFunction(OPTIM_TRAIN) failed");
        return false;
    }
    cx->topt = t;
    return true;
#endif
}

static bool rt_train_opt_launch(RtState *st, CUfunction fn, unsigned gx, void **params, const char *what,
                                char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "%s launch failed: %d", what, r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_train_aligned(const XfArg *a, unsigned bytes) { return (a->ptr & (CUdeviceptr)(bytes - 1)) == 0; }

/* Span list named by tok (1 .. RT_TRAIN_MAX_LISTS - 1, minted by OPTIM_TRAIN_SPANS_NEW), or NULL. */
static RtTrainSpanList *rt_train_list(RtOptimCtx *cx, const char *tok, char *errcode, char *errbuf, size_t errsz) {
    int64_t id = 0;
    if (!rt_parse_i64(tok, &id) || id < 1 || id >= RT_TRAIN_MAX_LISTS || !cx->tspans[id].in_use) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN: unknown span list id");
        return NULL;
    }
    return &cx->tspans[id];
}

/* Releases a span list's device table: freed after a sync, or parked while a live CUDA Graph captured it. */
static void rt_train_release_desc(RtState *st, RtOptimCtx *cx, RtTrainSpanList *l) {
    if (!l->dev) return;
    RtOptimList tmp;
    memset(&tmp, 0, sizeof(tmp));
    tmp.desc_dev = l->dev;
    tmp.desc_alloc = l->alloc;
    tmp.desc_bytes = l->bytes;
    tmp.graph_mask = l->graph_mask;
    rt_optim_release_desc(st, cx, &tmp);
    l->dev = 0;
    l->alloc = 0;
    l->bytes = 0;
    l->graph_mask = 0;
    l->packed = false;
}

/* Records operand i of span r from an XfArg (absent operands keep handle 0). */
static void rt_train_note(RtTrainSpanRec *r, int i, const XfArg *a, uint64_t h) {
    r->h[i] = a->present ? h : 0;
    r->off[i] = a->present ? (int64_t)((a->ptr - a->slot->dev_ptr) / rt_dtype_size(a->dt)) : 0;
    r->base[i] = a->present ? a->slot->dev_ptr : 0;
    r->numel[i] = a->present ? a->slot->numel : 0;
}

/* Validates one span (p g m v shadow count gkind mask rowlen) and records it in r. */
static bool rt_train_span(RtState *st, char **t, RtTrainSpanRec *r, char *errcode, char *errbuf, size_t errsz) {
    XfArg a[RT_TS_NOPS];
    const int tokidx[RT_TS_NOPS] = {0, 1, 2, 3, 4, 7};
    uint64_t h[RT_TS_NOPS] = {0};
    int64_t count = 0, gkind = -1, rowlen = 0;
    for (int i = 0; i < RT_TS_NOPS; ++i) {
        if (!rt_xf_arg(st, t[tokidx[i]], &a[i], errcode, errbuf, errsz)) return false;
        if (a[i].present) {
            char hb[32];
            size_t hl = strcspn(t[tokidx[i]], "+");
            if (hl >= sizeof(hb)) return false;
            memcpy(hb, t[tokidx[i]], hl);
            hb[hl] = '\0';
            if (!rt_parse_u64(hb, &h[i])) return false;
        }
    }
    const XfArg *mask = &a[RT_TS_MASK];
    bool ok = rt_parse_i64(t[5], &count) && count > 0 && count % 4 == 0 && rt_parse_i64(t[6], &gkind) &&
              gkind >= 0 && gkind <= 2 && rt_parse_i64(t[8], &rowlen);
    /* gkind 2: FP32 rows of rowlen (% 4 == 0) gated by an i32/u32 row mask of ceil(rows / 32) words. */
    ok = ok && (gkind == 2 ? rowlen > 0 && rowlen % 4 == 0 && count < INT64_C(2147483648) && count % rowlen == 0 &&
                                 mask->present && (mask->dt == DT_I32 || mask->dt == DT_U32) &&
                                 mask->avail >= (count / rowlen + 31) / 32
                           : rowlen == 0 && !mask->present);
    for (int i = 0; ok && i < 4; ++i) {
        RtDtype want = (i == RT_TS_G && gkind == 1) ? DT_BF16 : DT_F32;  /* gkind 2 grads are FP32 */
        ok = a[i].present && a[i].dt == want && a[i].avail >= count &&
             rt_train_aligned(&a[i], want == DT_BF16 ? 8u : 16u);
    }
    const XfArg *sh = &a[RT_TS_SHADOW];
    ok = ok && (!sh->present || (sh->dt == DT_BF16 && sh->avail >= count && rt_train_aligned(sh, 8u)));
    if (!ok) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN_SPANS: span needs f32 p/m/v (16-byte aligned), f32 or bf16 grad (gkind 0/1/2), "
                     "optional bf16 shadow, count % 4 == 0 within every view, and for gkind 2 an i32 row mask with "
                     "rowlen % 4 == 0 dividing count");
        return false;
    }
    for (int i = 0; i < RT_TS_NOPS; ++i) rt_train_note(r, i, &a[i], h[i]);
    r->count = count;
    r->gkind = gkind;
    r->rowlen = rowlen;
    r->set = true;
    return true;
}

/* Byte range [lo, hi) of operand i of span r (empty for absent operands). */
static void rt_train_range(const RtTrainSpanRec *r, int i, uint64_t *lo, uint64_t *hi) {
    if (!r->h[i]) { *lo = *hi = 0; return; }
    uint64_t es = i == RT_TS_SHADOW || (i == RT_TS_G && r->gkind == 1) ? 2 : 4;
    uint64_t n = i == RT_TS_MASK ? (uint64_t)((r->count / r->rowlen + 31) / 32) : (uint64_t)r->count;
    *lo = (uint64_t)r->base[i] + (uint64_t)r->off[i] * es;
    *hi = *lo + n * es;
}

/* True iff every written range (p, m, v, shadow of every span) is disjoint from every other operand range of the
 * whole list and from the state slot. O(n^2) over at most 4096 spans, run only at pack and capture time. */
static bool rt_train_disjoint(const RtTrainSpanList *l, CUdeviceptr state_lo, CUdeviceptr state_hi) {
    const int outs[] = {RT_TS_P, RT_TS_M, RT_TS_V, RT_TS_SHADOW};
    for (int x = 0; x < l->n; ++x) {
        for (int oi = 0; oi < 4; ++oi) {
            uint64_t a0, a1;
            rt_train_range(&l->recs[x], outs[oi], &a0, &a1);
            if (a0 == a1) continue;
            if (state_hi > state_lo && a0 < (uint64_t)state_hi && (uint64_t)state_lo < a1) return false;
            for (int y = 0; y < l->n; ++y) {
                for (int j = 0; j < RT_TS_NOPS; ++j) {
                    if (x == y && j == outs[oi]) continue;
                    uint64_t b0, b1;
                    rt_train_range(&l->recs[y], j, &b0, &b1);
                    if (b0 < b1 && a0 < b1 && b0 < a1) return false;
                }
            }
        }
    }
    return true;
}

/* True iff the state range [lo, hi) is disjoint from every operand (read or written) of every span: the span kernels
 * read grads and masks while SUMSQ atomically updates the state. O(n); cross-span disjointness is checked at pack. */
static bool rt_train_state_disjoint(const RtTrainSpanList *l, CUdeviceptr lo, CUdeviceptr hi) {
    for (int x = 0; x < l->n; ++x) {
        for (int i = 0; i < RT_TS_NOPS; ++i) {
            uint64_t a0, a1;
            rt_train_range(&l->recs[x], i, &a0, &a1);
            if (a0 < a1 && a0 < (uint64_t)hi && (uint64_t)lo < a1) return false;
        }
    }
    return true;
}

/* True iff every operand slot of every span is still live at the device address and size it had when set. */
static bool rt_train_live(RtState *st, const RtTrainSpanList *l) {
    for (int x = 0; x < l->n; ++x) {
        for (int i = 0; i < RT_TS_NOPS; ++i) {
            if (!l->recs[x].h[i]) continue;
            RtSlot *s = rt_lookup_handle(st, l->recs[x].h[i]);
            if (!s || !s->is_cuda || s->dev_ptr != l->recs[x].base[i] || s->numel != l->recs[x].numel[i]) return false;
        }
    }
    return true;
}

/* OPTIM_TRAIN_SPANS_NEW <n>: mints an empty span list of n (1..4096) spans and returns its id. */
static int rt_train_spans_new(RtState *st, RtOptimCtx *cx, char **toks, int ntoks, char *payload, size_t payload_sz,
                              char *errcode, char *errbuf, size_t errsz) {
    int64_t n = 0;
    if (ntoks != 4 || !rt_parse_i64(toks[3], &n) || n < 1 || n > RT_TRAIN_MAX_SPANS || st->cu.is_capturing) {
        O_ERR("ERR_PARSE", "OPTIM_TRAIN_SPANS_NEW expects <n> (1..4096), outside capture");
        return -1;
    }
    for (int id = 1; id < RT_TRAIN_MAX_LISTS; ++id) {
        RtTrainSpanList *l = &cx->tspans[id];
        if (l->in_use) continue;
        if (l->dev) rt_train_release_desc(st, cx, l);
        free(l->recs);
        memset(l, 0, sizeof(*l));
        l->recs = (RtTrainSpanRec *)calloc((size_t)n, sizeof(RtTrainSpanRec));
        if (!l->recs) { O_ERR("ERR_OOM", "OPTIM_TRAIN_SPANS_NEW: host list"); return -1; }
        l->n = (int)n;
        l->in_use = true;
        snprintf(payload, payload_sz, "%d", id);
        return 1;
    }
    O_ERR("ERR_OOM", "OPTIM_TRAIN_SPANS_NEW: too many span lists");
    return -1;
}

/* OPTIM_TRAIN_SPANS <id> <first> <k> {p g m v shadow count gkind mask rowlen}*k: sets spans [first, first + k) of
 * list id (at most 27 per command); any change unpacks the list. */
static int rt_train_spans_set(RtState *st, RtOptimCtx *cx, char **toks, int ntoks, char *errcode, char *errbuf,
                              size_t errsz) {
    int64_t first = -1, nn = 0;
    RtTrainSpanList *l = ntoks >= 6 ? rt_train_list(cx, toks[3], errcode, errbuf, errsz) : NULL;
    if (!l) {
        if (ntoks < 6) O_ERR("ERR_PARSE", "OPTIM_TRAIN_SPANS expects <id> <first> <k> ...");
        return -1;
    }
    if (!rt_parse_i64(toks[4], &first) || !rt_parse_i64(toks[5], &nn) || first < 0 || first >= l->n || nn < 1 ||
        nn > l->n - first || ntoks != 6 + 9 * nn || st->cu.is_capturing) {
        O_ERR("ERR_PARSE", "OPTIM_TRAIN_SPANS expects <id> <first> <k> with [first, first + k) inside the list and 9 tokens "
                     "per span, outside graph capture");
        return -1;
    }
    l->packed = false;
    for (int64_t i = 0; i < nn; ++i) {
        RtTrainSpanRec r;
        memset(&r, 0, sizeof(r));
        if (!rt_train_span(st, toks + 6 + 9 * i, &r, errcode, errbuf, errsz)) return -1;
        l->recs[first + i] = r;
    }
    return 1;
}

/* OPTIM_TRAIN_SPANS_PACK <id>: checks that every span is set, live and that no written range overlaps any other
 * operand of the list, then uploads the table into a private device allocation (after a stream sync). */
static int rt_train_spans_pack(RtState *st, RtOptimCtx *cx, char **toks, int ntoks, char *errcode, char *errbuf,
                               size_t errsz) {
    RtTrainSpanList *l = ntoks == 4 ? rt_train_list(cx, toks[3], errcode, errbuf, errsz) : NULL;
    if (!l || st->cu.is_capturing) {
        if (l || ntoks != 4) O_ERR("ERR_PARSE", "OPTIM_TRAIN_SPANS_PACK expects <id>, outside capture");
        return -1;
    }
    for (int x = 0; x < l->n; ++x) {
        if (!l->recs[x].set) { O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN_SPANS_PACK: unset span"); return -1; }
    }
    if (!rt_train_live(st, l) || !rt_train_disjoint(l, 0, 0)) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN_SPANS_PACK: a span operand was freed or reallocated, or a written range overlaps "
                     "another operand of the list");
        return -1;
    }
    uint64_t bytes = (uint64_t)l->n * RT_TRAIN_SPAN_WORDS * sizeof(uint64_t);
    uint64_t *w = (uint64_t *)calloc((size_t)l->n * RT_TRAIN_SPAN_WORDS, sizeof(uint64_t));
    if (!w) { O_ERR("ERR_OOM", "OPTIM_TRAIN_SPANS_PACK: host table"); return -1; }
    for (int x = 0; x < l->n; ++x) {
        const RtTrainSpanRec *r = &l->recs[x];
        uint64_t *e = w + (size_t)x * RT_TRAIN_SPAN_WORDS;
        for (int i = 0; i < RT_TS_NOPS; ++i) {
            uint64_t lo, hi;
            rt_train_range(r, i, &lo, &hi);
            if (i < RT_TS_MASK) e[i] = lo;
        }
        uint64_t mlo, mhi;
        rt_train_range(r, RT_TS_MASK, &mlo, &mhi);
        e[5] = (uint64_t)r->count;
        e[6] = (uint64_t)r->gkind | ((uint64_t)r->rowlen << 32);
        e[7] = r->gkind == 2 ? mlo : 0;
    }
    rt_optim_reap_zombies(st, cx);
    rt_train_release_desc(st, cx, l);
    CUdeviceptr dev = 0;
    size_t alloc = 0;
    if (!rt_cuda_alloc_dev(st, (size_t)bytes, &dev, &alloc)) {
        free(w);
        O_ERR("ERR_OOM", "OPTIM_TRAIN_SPANS_PACK: device table allocation failed");
        return -1;
    }
    CUresult r = rt_cuda_sync(st);
    if (r == CUDA_SUCCESS && !st->poisoned) r = st->cu.cuMemcpyHtoD_v2(dev, w, (size_t)bytes);
    else if (r == CUDA_SUCCESS) r = (CUresult)999; /* poisoned session: fail closed */
    free(w);
    if (r != CUDA_SUCCESS) {
        rt_cuda_free_dev(st, dev, alloc);
        O_ERR("ERR_CUDA", "OPTIM_TRAIN_SPANS_PACK: table upload failed");
        return -1;
    }
    st->active_bytes += (size_t)bytes;
    if (st->active_bytes > st->peak_bytes) st->peak_bytes = st->active_bytes;
    l->dev = dev;
    l->alloc = alloc;
    l->bytes = bytes;
    l->graph_mask = 0;
    l->packed = true;
    return 1;
}

/* OPTIM_TRAIN_SPANS_FREE <id> (outside capture; a table captured by a live graph is parked). */
static int rt_train_spans_free(RtState *st, RtOptimCtx *cx, char **toks, int ntoks, char *errcode, char *errbuf,
                               size_t errsz) {
    RtTrainSpanList *l = ntoks == 4 ? rt_train_list(cx, toks[3], errcode, errbuf, errsz) : NULL;
    if (!l || st->cu.is_capturing) {
        if (l || ntoks != 4) O_ERR("ERR_PARSE", "OPTIM_TRAIN_SPANS_FREE expects <id>, outside capture");
        return -1;
    }
    rt_train_release_desc(st, cx, l);
    free(l->recs);
    memset(l, 0, sizeof(*l));
    rt_optim_reap_zombies(st, cx);
    return 1;
}

/* Persistent grid for the span kernels: 16 CTAs of 256 threads per SM (8 resident per SM at a time). */
static unsigned rt_train_grid(RtState *st) {
    int sms = st->cu.xform_sm_count > 0 ? st->cu.xform_sm_count : 108;
    return (unsigned)(16 * sms);
}

/* During capture, registers every operand handle of the list with the graph (validated before each replay) and
 * marks the table as baked into that graph. */
static bool rt_train_capture(RtState *st, RtTrainSpanList *l, uint64_t state_h, char *errcode, char *errbuf,
                             size_t errsz) {
    if (!st->cu.is_capturing) return true;
    if (!rt_cuda_flash_capture_slots(st, &state_h, 1, errcode, errbuf, errsz)) return false;
    for (int x = 0; x < l->n; ++x)
        if (!rt_cuda_flash_capture_slots(st, l->recs[x].h, RT_TS_NOPS, errcode, errbuf, errsz)) return false;
    if (st->cu.capturing_gid > 0 && st->cu.capturing_gid < 64) l->graph_mask |= 1ULL << st->cu.capturing_gid;
    return true;
}

/* OPTIM_TRAIN_SPAN_SUMSQ <id> <state> and OPTIM_TRAIN_SPAN_ADAMW <id> <state> lr b1 b2 eps wd max_norm: the list
 * must be packed, every operand still live and disjoint from the f32 state slot (>= 8 lanes). */
static int rt_train_span_op(RtState *st, RtOptimCtx *cx, bool adamw, char **toks, int ntoks, char *errcode,
                            char *errbuf, size_t errsz) {
    XfArg state;
    double lr = 0, b1 = 0, b2 = 0, eps = 0, wd = 0, mn = 0;
    uint64_t state_h = 0;
    if (ntoks != (adamw ? 11 : 5)) {
        O_ERR("ERR_PARSE", adamw ? "OPTIM_TRAIN_SPAN_ADAMW expects <id> <state> "
                     "<lr> <b1> <b2> <eps> <wd> <max_norm>" : "OPTIM_TRAIN_SPAN_SUMSQ expects <id> <state>");
        return -1;
    }
    RtTrainSpanList *l = rt_train_list(cx, toks[3], errcode, errbuf, errsz);
    if (!l || !rt_xf_arg(st, toks[4], &state, errcode, errbuf, errsz)) return -1;
    if (adamw && (!rt_xf_f64(toks[5], &lr) || !rt_xf_f64(toks[6], &b1) || !rt_xf_f64(toks[7], &b2) ||
                  !rt_xf_f64(toks[8], &eps) || !rt_xf_f64(toks[9], &wd) || !rt_xf_f64(toks[10], &mn))) {
        O_ERR("ERR_PARSE", "OPTIM_TRAIN_SPAN_ADAMW: bad lr/b1/b2/eps/wd/max_norm");
        return -1;
    }
    if (adamw && (!isfinite(lr) || lr < 0.0 || !(b1 >= 0.0 && b1 < 1.0) || !(b2 >= 0.0 && b2 < 1.0) ||
                  !isfinite(eps) || eps < 0.0 || !isfinite(wd) || wd < 0.0 || !isfinite(mn) || mn < 0.0 ||
                  !isfinite((float)(1.0 - lr * wd)) || !isfinite((float)eps) || !isfinite((float)mn))) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN_SPAN_ADAMW: lr, eps, wd, max_norm must be finite (f32-safe) and >= 0 and 0 <= b1, b2 < 1");
        return -1;
    }
    if (!state.present || state.dt != DT_F32 || state.avail < 8 || !rt_parse_u64(toks[4], &state_h)) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN: state must be a whole f32 slot of >= 8");
        return -1;
    }
    if (!l->packed || !l->dev) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN: span list is not packed (OPTIM_TRAIN_SPANS_PACK)");
        return -1;
    }
    CUdeviceptr s_lo = state.ptr, s_hi = state.ptr + 8 * sizeof(float);
    if (!rt_train_live(st, l) || !rt_train_state_disjoint(l, s_lo, s_hi)) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN: a span operand was freed or reallocated since packing, or overlaps the state");
        return -1;
    }
    if (!rt_train_opt_ensure(st, cx, errcode, errbuf, errsz) ||
        !rt_train_capture(st, l, state_h, errcode, errbuf, errsz)) return -1;
    CUdeviceptr tp = l->dev, sp = state.ptr;
    int n = l->n;
    if (!adamw) {
        void *params[] = {&tp, &n, &sp};
        return rt_train_opt_launch(st, cx->topt.sumsq, rt_train_grid(st) / 4, params, "OPTIM_TRAIN_SPAN_SUMSQ",
                                   errcode, errbuf, errsz) ? 1 : -1;
    }
    float decay = (float)(1.0 - lr * wd), omb1 = (float)(1.0 - b1), fb2 = (float)b2, omb2 = (float)(1.0 - b2),
          feps = (float)eps, fmn = (float)mn;
    void *params[] = {&tp, &n, &sp, &decay, &omb1, &fb2, &omb2, &feps, &fmn};
    return rt_train_opt_launch(st, cx->topt.adamw, rt_train_grid(st), params, "OPTIM_TRAIN_SPAN_ADAMW",
                               errcode, errbuf, errsz) ? 1 : -1;
}

/* OPTIM_TRAIN_SPLITK_REDUCE <parts> <nsplit> <n> <out>: out = sum of nsplit f32 partials (n % 4 == 0). */
static int rt_train_splitk_reduce(RtState *st, RtOptimCtx *cx, char **toks, int ntoks, char *errcode, char *errbuf,
                                  size_t errsz) {
    XfArg parts, out;
    int64_t ns = 0, n = 0;
    if (ntoks != 7 || !rt_parse_i64(toks[4], &ns) || !rt_parse_i64(toks[5], &n)) {
        O_ERR("ERR_PARSE", "OPTIM_TRAIN_SPLITK_REDUCE expects <parts> <nsplit> <n> <out>");
        return -1;
    }
    if (!rt_xf_arg(st, toks[3], &parts, errcode, errbuf, errsz) || !rt_xf_arg(st, toks[6], &out, errcode, errbuf, errsz))
        return -1;
    if (ns < 1 || ns > 64 || n < 4 || n % 4 != 0 || !parts.present || parts.dt != DT_F32 ||
        parts.avail / ns < n || !rt_train_aligned(&parts, 16u) || !out.present ||
        (out.dt != DT_F32 && out.dt != DT_BF16) || out.avail < n ||
        !rt_train_aligned(&out, out.dt == DT_F32 ? 16u : 8u) ||
        rt_xf_overlaps(&out, n, &parts, ns * n)) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN_SPLITK_REDUCE: f32 parts of nsplit (1..64) * n, f32/bf16 out of n (n % 4 == 0), "
                     "aligned, disjoint memory");
        return -1;
    }
    if (!rt_train_opt_ensure(st, cx, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pp = parts.ptr, op = out.ptr;
    int nsplit = (int)ns, obf = out.dt == DT_BF16;
    void *params[] = {&pp, &nsplit, &n, &op, &obf};
    int64_t want = (n / 4 + 255) / 256;
    unsigned gx = (unsigned)(want < (int64_t)rt_train_grid(st) ? (want < 1 ? 1 : want) : rt_train_grid(st));
    return rt_train_opt_launch(st, cx->topt.reduce, gx, params, "OPTIM_TRAIN_SPLITK_REDUCE", errcode, errbuf, errsz)
               ? 1 : -1;
}

/* Parses <m> <d> <v> at toks[i..i+2]: 1 <= m, 4 <= d (d % 4 == 0), 1 <= v, all at most 2^31 - 4097 so the
 * kernels' 32-bit grid-stride loops (stride <= 4096 CTAs or 1024 elements) cannot wrap. */
#define RT_TRAIN_MDV_MAX (INT32_MAX - 4096)
static bool rt_train_mdv(char **toks, int i, int *m, int *d, int *v) {
    int64_t a = 0, b = 0, c = 0;
    if (!rt_parse_i64(toks[i], &a) || !rt_parse_i64(toks[i + 1], &b) || !rt_parse_i64(toks[i + 2], &c)) return false;
    if (a < 1 || b < 4 || b % 4 != 0 || c < 1 || a > RT_TRAIN_MDV_MAX || b > RT_TRAIN_MDV_MAX || c > RT_TRAIN_MDV_MAX)
        return false;
    *m = (int)a; *d = (int)b; *v = (int)c;
    return true;
}

/* OPTIM_TRAIN_EMBED_BWD <dout> <ids> <prev> <grad> <mask> <m> <d> <v> and
 * OPTIM_TRAIN_EMBED_SUMSQ <grad> <ids> <m> <d> <v> <state>. */
static int rt_train_embed(RtState *st, RtOptimCtx *cx, bool bwd, char **toks, int ntoks, char *errcode, char *errbuf,
                          size_t errsz) {
    XfArg a[5];
    int m = 0, d = 0, v = 0;
    int nt = bwd ? 5 : 2;  /* tensor operands before m d v */
    if (ntoks != (bwd ? 11 : 9) || !rt_train_mdv(toks, 3 + nt, &m, &d, &v)) {
        O_ERR("ERR_PARSE", bwd ? "OPTIM_TRAIN_EMBED_BWD expects <dout> <ids> <prev> <grad> <mask> <m> <d> <v>"
                         : "OPTIM_TRAIN_EMBED_SUMSQ expects <grad> <ids> <m> <d> <v> <state>");
        return -1;
    }
    for (int i = 0; i < nt; ++i)
        if (!rt_xf_arg(st, toks[3 + i], &a[i], errcode, errbuf, errsz)) return -1;
    if (!bwd && !rt_xf_arg(st, toks[8], &a[2], errcode, errbuf, errsz)) return -1;
    const XfArg *grad = bwd ? &a[3] : &a[0], *ids = &a[1];
    int64_t vd = (int64_t)v * d, md = (int64_t)m * d, mw = ((int64_t)v + 31) / 32;
    bool ok = grad->present && grad->dt == DT_F32 && grad->avail >= vd && rt_train_aligned(grad, 16u) &&
              ids->present && ids->dt == DT_I64 && ids->avail >= m && !rt_xf_overlaps(grad, vd, ids, m);
    if (bwd) {
        ok = ok && a[0].present && a[0].dt == DT_F32 && a[0].avail >= md && a[2].present &&
             a[2].dt == DT_I64 && a[2].avail >= m && a[4].present && (a[4].dt == DT_I32 || a[4].dt == DT_U32) &&
             a[4].avail >= mw;
        /* Written operands: prev, grad, mask must be byte-range disjoint from each other and from dout / ids. */
        const int64_t ext[5] = {md, m, m, vd, mw};
        for (int i = 2; ok && i < 5; ++i)
            for (int j = 0; ok && j < 5; ++j)
                if (i != j && rt_xf_overlaps(&a[i], ext[i], &a[j], ext[j])) ok = false;
    } else {
        ok = ok && a[2].present && a[2].dt == DT_F32 && a[2].avail >= 8 &&
             !rt_xf_overlaps(&a[2], 8, grad, vd) && !rt_xf_overlaps(&a[2], 8, ids, m);
    }
    if (!ok) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN_EMBED: f32 dout [m, d] and grad [v, d] (16-byte aligned), i64 ids / prev [m], "
                     "i32 mask [ceil(v / 32)], f32 state [8], distinct written slots");
        return -1;
    }
    if (!rt_train_opt_ensure(st, cx, errcode, errbuf, errsz)) return -1;
    unsigned gx = (unsigned)(m < 4096 ? m : 4096);
    if (!bwd) {
        CUdeviceptr gp = a[0].ptr, ip = a[1].ptr, sp = a[2].ptr;
        void *params[] = {&gp, &ip, &m, &d, &v, &sp};
        return rt_train_opt_launch(st, cx->topt.esumsq, gx, params, "OPTIM_TRAIN_EMBED_SUMSQ", errcode, errbuf,
                                   errsz) ? 1 : -1;
    }
    CUdeviceptr dp = a[0].ptr, ip = a[1].ptr, pp = a[2].ptr, gp = a[3].ptr, mp = a[4].ptr;
    void *clear[] = {&pp, &gp, &mp, &m, &d, &v};
    void *scatter[] = {&dp, &ip, &pp, &gp, &mp, &m, &d, &v};
    return rt_train_opt_launch(st, cx->topt.eclear, gx, clear, "OPTIM_TRAIN_EMBED_BWD clear", errcode, errbuf, errsz) &&
                   rt_train_opt_launch(st, cx->topt.escatter, gx, scatter, "OPTIM_TRAIN_EMBED_BWD scatter", errcode,
                                       errbuf, errsz)
               ? 1 : -1;
}

static int rt_train_opt_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                 size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    RtOptimCtx *cx = rt_optim_ctx(st, errcode, errbuf, errsz);
    if (!cx) return -1;
    if (!st->is_cuda || !st->cu.loaded) {
        O_ERR("ERR_NO_CUDA", "OPTIM_TRAIN_* requires a CUDA session");
        return -1;
    }
    /* The module targets sm_80 PTX; mock drivers and older devices are rejected before any driver call. */
    if (st->cu.is_mock || strncmp(st->sm_arch, "sm_", 3) != 0 || strtoul(st->sm_arch + 3, NULL, 10) < 80 ||
        !st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction || !st->cu.cuLaunchKernel ||
        !st->cu.cuMemcpyHtoD_v2 || !st->cu.cuModuleUnload) {
        O_ERR("ERR_UNSUPPORTED", "OPTIM_TRAIN_* requires a physical sm_80 or later device and a complete driver API");
        return -1;
    }
    if (strcmp(verb, "OPTIM_TRAIN_SPANS_NEW") == 0)
        return rt_train_opt_ensure(st, cx, errcode, errbuf, errsz)
                   ? rt_train_spans_new(st, cx, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz) : -1;
    if (strcmp(verb, "OPTIM_TRAIN_SPANS") == 0) return rt_train_spans_set(st, cx, toks, ntoks, errcode, errbuf, errsz);
    if (strcmp(verb, "OPTIM_TRAIN_SPANS_PACK") == 0) return rt_train_spans_pack(st, cx, toks, ntoks, errcode, errbuf, errsz);
    if (strcmp(verb, "OPTIM_TRAIN_SPANS_FREE") == 0) return rt_train_spans_free(st, cx, toks, ntoks, errcode, errbuf, errsz);
    if (strcmp(verb, "OPTIM_TRAIN_SPAN_SUMSQ") == 0) return rt_train_span_op(st, cx, false, toks, ntoks, errcode, errbuf, errsz);
    if (strcmp(verb, "OPTIM_TRAIN_SPAN_ADAMW") == 0) return rt_train_span_op(st, cx, true, toks, ntoks, errcode, errbuf, errsz);
    if (strcmp(verb, "OPTIM_TRAIN_SPLITK_REDUCE") == 0)
        return rt_train_splitk_reduce(st, cx, toks, ntoks, errcode, errbuf, errsz);
    if (strcmp(verb, "OPTIM_TRAIN_EMBED_BWD") == 0) return rt_train_embed(st, cx, true, toks, ntoks, errcode, errbuf, errsz);
    if (strcmp(verb, "OPTIM_TRAIN_EMBED_SUMSQ") == 0)
        return rt_train_embed(st, cx, false, toks, ntoks, errcode, errbuf, errsz);
    O_ERR("ERR_PARSE", "unknown OPTIM_TRAIN_* verb");
    return -1;
}

static int rt_cuda_optim_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t payload_sz,
                                      char *errcode, char *errbuf, size_t errsz) {
    bool fused_adamw = false;
    if (strncmp(verb, "CUDA_", 5) == 0) {
        if (strcmp(verb, "CUDA_ADAMW_FUSED_STEP") == 0) {
            fused_adamw = true;
            verb = "OPTIM_MULTI_ADAMW";
        } else if (strcmp(verb, "CUDA_CLIP_GRAD_NORM_FUSED") == 0) {
            verb = "OPTIM_MULTI_GRAD_NORM";
        } else {
            payload[0] = '\0';
            return rt_cuda_train_try_dispatch(st, verb, toks, ntoks, errcode, errbuf, errsz);
        }
    } else if (strncmp(verb, "OPTIM_", 6) != 0) {
        return 0;
    }
    payload[0] = '\0';
    if (strncmp(verb, "OPTIM_TRAIN_", 12) == 0)
        return rt_train_opt_dispatch(st, verb, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz);
    bool is_state_verb = strcmp(verb, "OPTIM_STATE_NEW") == 0 || strcmp(verb, "OPTIM_STATE_READ") == 0 ||
                         strcmp(verb, "OPTIM_STATE_DUMP") == 0 || strcmp(verb, "OPTIM_STATE_RESTORE") == 0 ||
                         strcmp(verb, "OPTIM_STATE_SET") == 0;
    if (st->is_cuda || !is_state_verb) {
        if (!rt_cuda_ensure_optim_mod(st, errcode, errbuf, errsz)) return -1;
    }
    RtOptimCtx *cx = st->is_cuda ? (RtOptimCtx *)st->cu.optim_ctx : NULL;

    if (strcmp(verb, "OPTIM_LIST_NEW") == 0) {
        int n = 0;
        int kind = ntoks == 5 ? rt_optim_parse_kind(toks[3]) : 0;
        if (kind == 0 || !rt_parse_int(toks[4], &n) || n < 0 || n > RT_OPTIM_MAX_TENSORS) {
            O_ERR("ERR_PARSE", "OPTIM_LIST_NEW expects <G|ADAM|AMP|SGD> <n_tensors>");
            return -1;
        }
        int lid = -1;
        for (int i = 1; i < RT_OPTIM_MAX_LISTS; ++i) {
            if (!cx->lists[i].in_use) { lid = i; break; }
        }
        if (lid < 0) { O_ERR("ERR_OOM", "too many optimizer lists"); return -1; }
        RtOptimList *l = &cx->lists[lid];
        memset(l, 0, sizeof(*l));
        l->kind = kind;
        l->arity = rt_optim_kind_arity(kind);
        l->n_tensors = n;
        size_t nh = (size_t)n * (size_t)l->arity;
        l->handles = (uint64_t *)calloc(nh > 0 ? nh : 1, sizeof(uint64_t));
        l->wd = (double *)malloc((n > 0 ? (size_t)n : 1) * sizeof(double));
        if (!l->handles || !l->wd) {
            free(l->handles); free(l->wd);
            memset(l, 0, sizeof(*l));
            O_ERR("ERR_OOM", "optim list allocation failed");
            return -1;
        }
        for (int i = 0; i < n; ++i) l->wd[i] = -1.0;
        l->in_use = true;
        snprintf(payload, payload_sz, "%d", lid);
        return 1;
    }
    if (strcmp(verb, "OPTIM_LIST_ADD") == 0) {
        if (ntoks < 4) { O_ERR("ERR_PARSE", "OPTIM_LIST_ADD expects <lid> <handles...>"); return -1; }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l) return -1;
        int nh = ntoks - 4;
        if (nh % l->arity != 0 || l->n_added + nh / l->arity > l->n_tensors) {
            O_ERR("ERR_INVALID_ARG", "OPTIM_LIST_ADD handle count must be whole tuples within n_tensors");
            return -1;
        }
        size_t base = (size_t)l->n_added * (size_t)l->arity;
        for (int i = 0; i < nh; ++i) {
            uint64_t h = 0;
            if (!rt_parse_u64(toks[4 + i], &h) || !rt_lookup_handle(st, h)) {
                O_ERR("ERR_INVALID_ARG", "OPTIM_LIST_ADD got an invalid handle");
                return -1;
            }
            l->handles[base + (size_t)i] = h;
        }
        l->n_added += nh / l->arity;
        snprintf(payload, payload_sz, "%d", l->n_added);
        return 1;
    }
    if (strcmp(verb, "OPTIM_LIST_WD") == 0) {
        int start = 0;
        if (ntoks < 5 || !rt_parse_int(toks[4], &start)) {
            O_ERR("ERR_PARSE", "OPTIM_LIST_WD expects <lid> <start> <wd...>");
            return -1;
        }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l) return -1;
        if (l->packed) {
            O_ERR("ERR_INVALID_ARG", "OPTIM_LIST_WD must precede OPTIM_PACK_LIST (weight decay is baked into the descriptor)");
            return -1;
        }
        int nv = ntoks - 5;
        if (start < 0 || start > l->n_tensors || nv > l->n_tensors - start) {
            O_ERR("ERR_INVALID_ARG", "OPTIM_LIST_WD range out of bounds");
            return -1;
        }
        for (int i = 0; i < nv; ++i) {
            double w = 0.0;
            if (!rt_optim_parse_f64(toks[5 + i], &w) || isnan(w) || isinf(w)) {
                O_ERR("ERR_PARSE", "OPTIM_LIST_WD bad weight decay");
                return -1;
            }
            l->wd[start + i] = w < 0.0 ? -1.0 : w;
        }
        snprintf(payload, payload_sz, "%d", nv);
        return 1;
    }
    if (strcmp(verb, "OPTIM_PACK_LIST") == 0) {
        uint64_t chunk = 0;
        if (ntoks < 4 || ntoks > 5 || (ntoks == 5 && !rt_parse_u64(toks[4], &chunk))) {
            O_ERR("ERR_PARSE", "OPTIM_PACK_LIST expects <lid> [chunk]");
            return -1;
        }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l) return -1;
        if (!st->cu.is_capturing) rt_optim_reap_zombies(st, cx);
        return rt_optim_pack(st, l, chunk, payload, payload_sz, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "OPTIM_LIST_FREE") == 0) {
        if (ntoks != 4) { O_ERR("ERR_PARSE", "OPTIM_LIST_FREE expects <lid>"); return -1; }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l) return -1;
        if (st->cu.is_capturing) {
            O_ERR("ERR_INVALID_ARG", "OPTIM_LIST_FREE is not allowed during CUDA Graph capture");
            return -1;
        }
        rt_optim_release_desc(st, cx, l);
        rt_optim_list_reset(l);
        rt_optim_reap_zombies(st, cx);
        return 1;
    }
    if (strcmp(verb, "OPTIM_STATE_NEW") == 0) {
        double scale = 1.0, growth = 2.0, backoff = 0.5;
        int interval = 2000;
        if (ntoks != 7 || !rt_optim_parse_f64(toks[3], &scale) || !rt_optim_parse_f64(toks[4], &growth) ||
            !rt_optim_parse_f64(toks[5], &backoff) || !rt_parse_int(toks[6], &interval)) {
            O_ERR("ERR_PARSE", "OPTIM_STATE_NEW expects <init_scale> <growth_factor> <backoff_factor> <growth_interval>");
            return -1;
        }
        if (!rt_optim_scale_ok(scale) || !(growth > 1.0) || !isfinite(growth) ||
            !(backoff > 0.0 && backoff < 1.0) || interval <= 0) {
            O_ERR("ERR_INVALID_ARG", "bad GradScaler parameters");
            return -1;
        }
        if (st->is_cuda && st->cu.is_capturing) {
            O_ERR("ERR_INVALID_ARG", "OPTIM_STATE_NEW is not allowed during CUDA Graph capture");
            return -1;
        }
        int reg = -1;
        if (st->is_cuda) {
            for (int i = 0; i < RT_OPTIM_MAX_STATES && reg < 0; ++i) {
                if (cx->states[i].h == 0 || !rt_lookup_any(st, cx->states[i].h)) reg = i;
            }
            if (reg < 0) { O_ERR("ERR_OOM", "too many live optimizer states"); return -1; }
        }
        uint64_t h = 0;
        char ebuf[160] = {0};
        int slot = rt_alloc_slot_ex(st, DT_F32, RT_OPTIM_STATE_LANES, false, &h, ebuf, sizeof(ebuf));
        if (slot < 0) {
            if (errcode) strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "optim state alloc failed: %s", ebuf);
            return -1;
        }
        RtOptimStateImg img;
        memset(&img, 0, sizeof(img));
        img.clip_coef = 1.0f;
        img.beta1_pow = 1.0;
        img.beta2_pow = 1.0;
        img.scale = (float)scale;
        img.growth_interval = (uint32_t)interval;
        img.growth_factor = growth;
        img.backoff_factor = backoff;
        if (!rt_optim_state_io(st, &st->slots[slot], &img, true, errcode, errbuf, errsz)) {
            rt_free_slot_idx(st, slot);
            return -1;
        }
        st->slots[slot].is_optim_state = true;
        if (st->is_cuda) {
            memset(&cx->states[reg], 0, sizeof(cx->states[reg]));
            cx->states[reg].h = h; cx->states[reg].step_exact = true;
        }
        snprintf(payload, payload_sz, "%" PRIu64, h);
        return 1;
    }
    if (strcmp(verb, "OPTIM_STATE_READ") == 0) {
        if (ntoks != 4) { O_ERR("ERR_PARSE", "OPTIM_STATE_READ expects <state>"); return -1; }
        RtOptimStateReg *reg = NULL; RtSlot *s = rt_optim_state_slot_any(st, toks[3], false, &reg, errcode, errbuf, errsz);
        if (!s) return -1;
        RtOptimStateImg img;
        if (!rt_optim_state_io(st, s, &img, false, errcode, errbuf, errsz)) return -1;
        if (reg && !reg->step_exact) { reg->step_ub = rt_optim_decode_step(img.step); reg->step_exact = true; }
        /* fabs() strips the NaN sign bit so clients always see "nan", never "-nan". */
        double tn = isnan(img.total_norm) ? fabs((double)img.total_norm) : (double)img.total_norm;
        double cc = isnan(img.clip_coef) ? fabs((double)img.clip_coef) : (double)img.clip_coef;
        double nsq = isnan(img.norm_sq) ? fabs((double)img.norm_sq) : (double)img.norm_sq;
        snprintf(payload, payload_sz, "%.9g %.9g %.9g %.9g %.9g %u %u %.9g",
                 tn, (double)img.found_inf, cc, (double)img.step, (double)img.scale,
                 img.growth_tracker, img.skipped, nsq);
        return 1;
    }
    if (strcmp(verb, "OPTIM_STATE_DUMP") == 0) {
        if (ntoks != 4) { O_ERR("ERR_PARSE", "OPTIM_STATE_DUMP expects <state>"); return -1; }
        RtOptimStateReg *reg = NULL;
        RtSlot *s = rt_optim_state_slot_any(st, toks[3], false, &reg, errcode, errbuf, errsz);
        if (!s) return -1;
        RtOptimStateImg img;
        if (!rt_optim_state_io(st, s, &img, false, errcode, errbuf, errsz)) return -1;
        if (reg && !reg->step_exact) { reg->step_ub = rt_optim_decode_step(img.step); reg->step_exact = true; }
        uint32_t st_b = 0, sc_b = 0, ns_b = 0, tn_b = 0, cc_b = 0;
        uint64_t b1_b = 0, b2_b = 0, lr_b = 0, gf_b = 0, bf_b = 0, as_b = 0;
        memcpy(&st_b, &img.step, 4); memcpy(&sc_b, &img.scale, 4); memcpy(&ns_b, &img.norm_sq, 4); memcpy(&tn_b, &img.total_norm, 4); memcpy(&cc_b, &img.clip_coef, 4);
        memcpy(&b1_b, &img.beta1_pow, 8); memcpy(&b2_b, &img.beta2_pow, 8); memcpy(&as_b, &img.acc_sq, 8);
        memcpy(&lr_b, &img.lr, 8); memcpy(&gf_b, &img.growth_factor, 8); memcpy(&bf_b, &img.backoff_factor, 8);
        uint32_t nf = st->is_cuda ? (reg && reg->norm_pending ? 1u : (reg && reg->norm_round > reg->adv_round ? 2u : 0u)) : (uint32_t)(img.reserved[0] & 3u);
        snprintf(payload, payload_sz, "%08" PRIx32 " %016" PRIx64 " %016" PRIx64 " %08" PRIx32 " %016" PRIx64 " %u %u %016" PRIx64 " %016" PRIx64 " %u %08" PRIx32 " %08" PRIx32 " %u %08" PRIx32 " %016" PRIx64 " %u %u",
                 st_b, b1_b, b2_b, sc_b, lr_b, img.growth_tracker, img.growth_interval, gf_b, bf_b, img.skipped, ns_b, tn_b, img.found_inf != 0.0f ? 1u : 0u, cc_b, as_b, img.acc_inf ? 1u : 0u, nf);
        return 1;
    }
    if (strcmp(verb, "OPTIM_STATE_RESTORE") == 0) {
        uint32_t st_b = 0, sc_b = 0, ns_b = 0, tn_b = 0, cc_b = 0x3F800000u;
        uint64_t b1_b = 0, b2_b = 0, lr_b = 0, gf_b = 0, bf_b = 0, gt = 0, gi = 0, sk = 0, fi = 0, as_b = 0, ai = 0, nf = 0;
        if ((ntoks != 14 && ntoks != 17 && ntoks != 18 && ntoks != 20 && ntoks != 21) || !rt_optim_parse_hex32(toks[4], &st_b) || !rt_optim_parse_hex64(toks[5], &b1_b) ||
            !rt_optim_parse_hex64(toks[6], &b2_b) || !rt_optim_parse_hex32(toks[7], &sc_b) || !rt_optim_parse_hex64(toks[8], &lr_b) ||
            !rt_parse_u64(toks[9], &gt) || !rt_parse_u64(toks[10], &gi) || !rt_optim_parse_hex64(toks[11], &gf_b) ||
            !rt_optim_parse_hex64(toks[12], &bf_b) || !rt_parse_u64(toks[13], &sk) ||
            (ntoks == 17 && (!rt_optim_parse_hex32(toks[14], &ns_b) || !rt_parse_u64(toks[15], &fi) || !rt_optim_parse_hex32(toks[16], &cc_b) || fi > 1u)) ||
            (ntoks >= 18 && (!rt_optim_parse_hex32(toks[14], &ns_b) || !rt_optim_parse_hex32(toks[15], &tn_b) || !rt_parse_u64(toks[16], &fi) || !rt_optim_parse_hex32(toks[17], &cc_b) || fi > 1u)) ||
            (ntoks >= 20 && (!rt_optim_parse_hex64(toks[18], &as_b) || !rt_parse_u64(toks[19], &ai) || ai > 1u)) ||
            (ntoks == 21 && (!rt_parse_u64(toks[20], &nf) || nf > 2u)) ||
            gt > UINT32_MAX || gi == 0 || gi > UINT32_MAX || sk > UINT32_MAX) {
            O_ERR("ERR_PARSE", "OPTIM_STATE_RESTORE expects <state> and 10..17 OPTIM_STATE_DUMP fields");
            return -1;
        }
        RtOptimStateReg *reg = NULL;
        RtSlot *s = rt_optim_state_slot_any(st, toks[3], true, &reg, errcode, errbuf, errsz);
        if (!s) return -1;
        RtOptimStateImg img; memset(&img, 0, sizeof(img));
        memcpy(&img.step, &st_b, 4); memcpy(&img.scale, &sc_b, 4); memcpy(&img.norm_sq, &ns_b, 4); memcpy(&img.clip_coef, &cc_b, 4);
        memcpy(&img.beta1_pow, &b1_b, 8); memcpy(&img.beta2_pow, &b2_b, 8); memcpy(&img.acc_sq, &as_b, 8);
        memcpy(&img.lr, &lr_b, 8); memcpy(&img.growth_factor, &gf_b, 8); memcpy(&img.backoff_factor, &bf_b, 8);
        img.growth_tracker = (uint32_t)gt; img.growth_interval = (uint32_t)gi; img.skipped = (uint32_t)sk;
        img.found_inf = (float)fi; img.acc_inf = (uint32_t)ai;
        if (ntoks >= 18) memcpy(&img.total_norm, &tn_b, 4); else img.total_norm = fi ? INFINITY : sqrtf(img.norm_sq);
        if (ntoks < 21) nf = (img.acc_sq != 0.0 || img.acc_inf != 0u) ? 1u : 0u;
        img.reserved[0] = (uint8_t)nf;
        if (!isfinite(img.step) || img.step < 0.0f || img.step > 16777216.0f || floorf(img.step) != img.step ||
            !isfinite(img.beta1_pow) || img.beta1_pow < 0.0 || img.beta1_pow > 1.0 ||
            !isfinite(img.beta2_pow) || img.beta2_pow < 0.0 || img.beta2_pow > 1.0 ||
            !rt_optim_scale_ok((double)img.scale) || !isfinite(img.lr) || img.lr < 0.0 ||
            !isfinite(img.growth_factor) || !(img.growth_factor > 1.0) ||
            !isfinite(img.backoff_factor) || !(img.backoff_factor > 0.0 && img.backoff_factor < 1.0) ||
            (!ai && (isnan(img.acc_sq) || img.acc_sq < 0.0)) ||
            (!fi && (!isfinite(img.clip_coef) || img.clip_coef < 0.0f || isnan(img.norm_sq) || img.norm_sq < 0.0f || isnan(img.total_norm) || img.total_norm < 0.0f))) {
            O_ERR("ERR_INVALID_ARG", "OPTIM_STATE_RESTORE invalid field values");
            return -1;
        }
        if (!rt_optim_state_io(st, s, &img, true, errcode, errbuf, errsz)) return -1;
        if (reg) { reg->norm_pending = (nf == 1u); reg->norm_round = reg->adv_round + (nf == 2u ? 1u : 0u); reg->step_ub = rt_optim_decode_step(img.step); reg->step_exact = true; }
        return 1;
    }
    if (strcmp(verb, "OPTIM_STATE_SET") == 0) {
        if (ntoks == 8 && strcmp(toks[4], "step") == 0) {
            uint64_t step_n = 0;
            double b1 = 0.0, b2 = 0.0;
            if (!rt_parse_u64(toks[5], &step_n) || step_n > 16777215ULL ||
                !rt_optim_parse_f64(toks[6], &b1) || !rt_optim_parse_f64(toks[7], &b2) ||
                !(b1 >= 0.0 && b1 < 1.0) || !(b2 >= 0.0 && b2 < 1.0)) {
                O_ERR("ERR_INVALID_ARG", "OPTIM_STATE_SET step expects <N in 0..2^24-1> <beta1> <beta2>");
                return -1;
            }
            RtOptimStateReg *reg = NULL;
            RtSlot *s = rt_optim_state_slot_any(st, toks[3], true, &reg, errcode, errbuf, errsz);
            if (!s) return -1;
            RtOptimStateImg img;
            if (!rt_optim_state_io(st, s, &img, false, errcode, errbuf, errsz)) return -1;
            img.step = (float)step_n;
            img.beta1_pow = step_n == 0 ? 1.0 : pow(b1, (double)step_n);
            img.beta2_pow = step_n == 0 ? 1.0 : pow(b2, (double)step_n);
            img.acc_sq = 0.0; img.acc_inf = 0u; img.norm_ticket = 0u; img.opt_ticket = 0u; img.reserved[0] = 0u;
            if (!rt_optim_state_io(st, s, &img, true, errcode, errbuf, errsz)) return -1;
            if (reg) { reg->norm_pending = false; reg->adv_round = reg->norm_round; reg->step_ub = step_n; reg->step_exact = true; }
            return 1;
        }
        double v = 0.0;
        if (ntoks != 6 || !rt_optim_parse_f64(toks[5], &v) || !isfinite(v)) {
            O_ERR("ERR_PARSE", "OPTIM_STATE_SET expects <state> <lr|scale> <value> or step <N> <b1> <b2>");
            return -1;
        }
        RtSlot *s = rt_optim_state_slot_any(st, toks[3], true, NULL, errcode, errbuf, errsz);
        if (!s) return -1;
        RtOptimStateImg img;
        if (!rt_optim_state_io(st, s, &img, false, errcode, errbuf, errsz)) return -1;
        if (strcmp(toks[4], "lr") == 0 && v >= 0.0) {
            img.lr = v;
        } else if (strcmp(toks[4], "scale") == 0 && rt_optim_scale_ok(v)) {
            img.scale = (float)v;
        } else {
            O_ERR("ERR_INVALID_ARG", "OPTIM_STATE_SET field must be lr (>= 0), scale (> 0), or step");
            return -1;
        }
        return rt_optim_state_io(st, s, &img, true, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "OPTIM_MULTI_GRAD_NORM") == 0) {
        double max_norm = 0.0;
        uint64_t flags = 0;
        if (ntoks != 7 || !rt_optim_parse_f64(toks[5], &max_norm) || !rt_parse_u64(toks[6], &flags) || flags > 0xFFFFFFFFULL) {
            O_ERR("ERR_PARSE", "OPTIM_MULTI_GRAD_NORM expects <lid> <state> <max_norm> <flags>");
            return -1;
        }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l) return -1;
        RtOptimStateReg *reg = NULL;
        RtSlot *s = rt_optim_state_slot(st, toks[4], &reg, errcode, errbuf, errsz);
        if (!s) return -1;
        return rt_optim_grad_norm(st, l, s, reg, (float)max_norm, (uint32_t)flags, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "OPTIM_MULTI_ADAMW") == 0) {
        double lr = 0, b1 = 0, b2 = 0, eps = 0, wd = 0;
        uint64_t flags = 0;
        if (ntoks != 11 || !rt_optim_parse_f64(toks[5], &lr) || !rt_optim_parse_f64(toks[6], &b1) ||
            !rt_optim_parse_f64(toks[7], &b2) || !rt_optim_parse_f64(toks[8], &eps) ||
            !rt_optim_parse_f64(toks[9], &wd) || !rt_parse_u64(toks[10], &flags) || flags > 0xFFFFFFFFULL) {
            O_ERR("ERR_PARSE", "OPTIM_MULTI_ADAMW expects <lid> <state> <lr> <beta1> <beta2> <eps> <wd> <flags>");
            return -1;
        }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l) return -1;
        RtOptimStateReg *reg = NULL;
        RtSlot *s = rt_optim_state_slot(st, toks[4], &reg, errcode, errbuf, errsz);
        if (!s) return -1;
        if (fused_adamw) flags |= RT_OPTIM_F_DECOUPLED;
        return rt_optim_adamw(st, l, s, reg, lr, b1, b2, eps, wd, (uint32_t)flags, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "OPTIM_MULTI_SGD") == 0) {
        double lr = 0, mom = 0, damp = 0, wd = 0;
        uint64_t flags = 0;
        if (ntoks != 10 || !rt_optim_parse_f64(toks[5], &lr) || !rt_optim_parse_f64(toks[6], &mom) ||
            !rt_optim_parse_f64(toks[7], &damp) || !rt_optim_parse_f64(toks[8], &wd) ||
            !rt_parse_u64(toks[9], &flags) || flags > 0xFFFFFFFFULL) {
            O_ERR("ERR_PARSE", "OPTIM_MULTI_SGD expects <lid> <state> <lr> <momentum> <dampening> <wd> <flags>");
            return -1;
        }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l) return -1;
        RtOptimStateReg *reg = NULL;
        RtSlot *s = rt_optim_state_slot(st, toks[4], &reg, errcode, errbuf, errsz);
        if (!s) return -1;
        return rt_optim_sgd(st, l, s, reg, lr, mom, damp, wd, (uint32_t)flags, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "OPTIM_MULTI_ZERO") == 0) {
        if (ntoks != 4) { O_ERR("ERR_PARSE", "OPTIM_MULTI_ZERO expects <lid>"); return -1; }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l) return -1;
        return rt_optim_zero(st, l, errcode, errbuf, errsz) ? 1 : -1;
    }
    O_ERR("ERR_PARSE", "unknown OPTIM_* verb");
    return -1;
}

#undef O_ERR
#endif /* ALIEN_ML_RT_CUDA_OPTIM_H */
