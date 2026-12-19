#ifndef ALIEN_ML_RT_PLAN_H
#define ALIEN_ML_RT_PLAN_H

#include "rt_common.h"
#include "rt_cuda_optim_guard.h" /* CR11-W3 */
#include "rt_cuda_cg_patch.h" /* CR11-W5 */

/* -------------------------------------------------------------------------
 * Daemon-Side Pre-Parsed Compiled Plans (PLAN_CREATE / PLAN_RUN / PLAN_FREE)
 *
 * Eliminates per-step ASCII serialization, socket bandwidth, and daemon-side
 * string tokenization/parsing by compiling an op sequence once into flat C
 * structs with precomputed last-use expiry lists.
 * ------------------------------------------------------------------------- */

#define RT_PLAN_MAX_OPS 16384
#ifndef RT_PLAN_MAX_IO
#define RT_PLAN_MAX_IO  4096
#endif
#define RT_PLAN_MAX_CG_BUFS (RT_PLAN_MAX_OPS + RT_PLAN_MAX_IO)
/* CR5-W1: the warm-up frees one buffer per op (plus the inputs) into cu_pool before capture. */
_Static_assert(RT_MAX_POOL >= RT_PLAN_MAX_OPS + RT_PLAN_MAX_IO,
               "cu_pool must hold a full plan's warm-up buffers so any plan can be graph-captured");

/* Per-session sink armed around one handle_plan_run call by fused bulk verbs. */
typedef struct {
    bool active, failed;
    int n_out, failed_at;
    uint64_t hs[RT_PLAN_MAX_IO];
    char code[64], msg[256];
} RtPlanSink;

/* Per-session non-aliasing scratch for plan compilation and execution (owned by RtState.plan_scratch). */
typedef struct {
    char *create_lines[RT_PLAN_MAX_OPS + 8];
    char *create_toks[RT_PLAN_MAX_IO + 16];
    RtPlanSink sink;
    char out_buf[RT_PLAN_MAX_IO * 22 + 16];
    CUdeviceptr slot_dst[RT_PLAN_MAX_IO];
    RtCudaCopy stage_copies[RT_PLAN_MAX_IO];
    RtCudaCopy out_copies[RT_PLAN_MAX_IO];
    RtSlot *run_in_slots[RT_PLAN_MAX_IO];
    uint64_t run_out_hs[RT_PLAN_MAX_IO];
    int run_donate_slots[RT_PLAN_MAX_IO];
    uint64_t run_reg_h[RT_PLAN_MAX_OPS];
    size_t run_arena_rec_nbytes[RT_PLAN_MAX_OPS];
} RtPlanScratch;

/* Per-session lazily allocated scratch for optional CUDA Graph plan capture (owned by
 * RtState.plan_capture_scratch; freed in rt_cleanup_all_ex and ffi_fork_drop_abandoned_ctxs). */
typedef struct {
    RtSlot in_slots[RT_PLAN_MAX_IO];
    RtSlot *in_slot_ptrs[RT_PLAN_MAX_IO];
    int detached_for_reg[RT_PLAN_MAX_OPS];
    bool is_out[RT_PLAN_MAX_OPS];
    uint64_t warm_reg_h[RT_PLAN_MAX_OPS];
    bool patch_in_ok[RT_PLAN_MAX_IO];
    bool patch_reg_ok[RT_PLAN_MAX_OPS];
    RtCgpBufDesc patch_desc[2 * RT_PLAN_MAX_IO];
    RtCgpInterval patch_iv[2 * RT_PLAN_MAX_IO];
    uint64_t patch_seg_alive_max[4 * RT_PLAN_MAX_IO];
    uint8_t patch_seg_has_alive[4 * RT_PLAN_MAX_IO];
} RtPlanCaptureScratch;

_Static_assert(((2 * RT_PLAN_MAX_IO) & ((2 * RT_PLAN_MAX_IO) - 1)) == 0,
               "2 * RT_PLAN_MAX_IO must be a power of 2 for patch segment tree scratch");

static inline RtPlanScratch *rt_plan_ensure_scratch(RtState *st) {
    if (!st) return NULL;
    if (st->plan_scratch) return (RtPlanScratch *)st->plan_scratch;
    if (RT_SCRATCH_OOM_HIT(0)) return NULL;
    RtPlanScratch *ps = (RtPlanScratch *)calloc(1, sizeof(*ps));
    if (!ps) return NULL;
    st->plan_scratch = ps;
    return ps;
}

static inline RtPlanCaptureScratch *rt_plan_ensure_capture_scratch(RtState *st) {
    if (!st) return NULL;
    if (st->plan_capture_scratch) return (RtPlanCaptureScratch *)st->plan_capture_scratch;
    if (RT_SCRATCH_OOM_HIT(1)) return NULL;
    RtPlanCaptureScratch *cs = (RtPlanCaptureScratch *)malloc(sizeof(*cs));
    if (!cs) return NULL;
    st->plan_capture_scratch = cs;
    return cs;
}

typedef enum {
    POP_FILL = 1,
    POP_ARANGE,
    POP_EW_UNARY,
    POP_EW_BINARY,
    POP_EW_TERNARY,
    POP_CAST,
    POP_COPY_STRIDED,
    POP_CONCAT2,
    POP_GEMM,
    POP_BMM,
    POP_BMM_EX,
    POP_REDUCE_AXIS,
    POP_GATHER,
    POP_SCATTER_ADD,
    POP_EMBEDDING_BAG,
    POP_EMBEDDING_BAG_BWD,
    POP_ROWWISE_ADAGRAD_STATE,
    POP_ROWWISE_ADAGRAD_PARAM,
    POP_JAGGED_TO_PADDED,
    POP_PADDED_TO_JAGGED,
    POP_ARGSORT,
    POP_BUCKETIZE,
    POP_UNIQUE_CONSECUTIVE,
    POP_HSTU_ATTN_FWD,
    POP_HSTU_ATTN_BWD,
    POP_TBE_FWD,
    POP_TBE_BWD_ADAGRAD,
    POP_TBE_QUANT_FWD,
    /* CR1-W2 begin */
    POP_INTERACT_DOT_FWD,
    POP_INTERACT_DOT_BWD,
    /* CR1-W2 end */
    /* CR1-W3 begin */
    POP_QGEMM,
    POP_GEMM_EPI,
    POP_LAYERNORM_FWD,
    POP_LAYERNORM_BWD,
    POP_EW_CHAIN,
    /* CR1-W3 end */
    POP_KERNEL_LAUNCH,
    POP_CPU_FUSED,
    POP_CPU_VERB,
    POP_PAGED_ATTN_APPEND,
    /* CR3-W1 begin */
    POP_ALLOC,
    POP_TOPK_F32,
    /* CR3-W1 end */
    POP_QGATHER,
    /* CR10-W1: cuBLASLt / fused mma GEMM + bias + activation (LT_GEMM inside PLAN_BEGIN ... PLAN_END). */
    POP_LT_GEMM,
    /* CR11-W3: device-side NaN/Inf guard and conditional (no-op on non-finite) optimizer steps. */
    POP_GRAD_FINITE_INIT,
    POP_GRAD_FINITE_CHECK,
    POP_ADAMW_GUARDED,
    POP_ADAGRAD_GUARDED,
    POP_GUARD_STEP_ADVANCE,
    /* Generic INT8 quantized inference matmul (W8A16, W8A8 static/dynamic). */
    POP_QUANT_MATMUL,
    /* Fused multi-tensor GPU/CPU AdamW step (reuses alien_optim_adamw_f32, 1 launch for K tensors). */
    POP_ADAMW_MULTI
} RtPlanOpKind;

typedef enum {
    REF_NONE = 0,
    REF_REG = 1,
    REF_INPUT = 2,
    REF_HANDLE = 3
} RtRefKind;

typedef struct {
    uint8_t kind;
    int32_t idx;
    uint64_t handle;
} RtPlanRef;

typedef struct {
    uint8_t arg_kind; /* 'r'=1, 'w'=2, 's'=3 */
    RtDtype dtype;
    RtPlanRef ref;    /* for 'r' / 'w' */
    AlienArg scalar;  /* for 's' */
    bool writes_ext;
} RtPlanKernelArg;

typedef struct {
    int kid;
    uint32_t gx, gy, gz, bx, by, bz;
    uint32_t smem_bytes;
    bool checked;
    int nargs;
    RtPlanKernelArg args[48];
} RtPlanKernelLaunch;

#define RT_CPU_FUSED_REGS 32
#define RT_CPU_FUSED_MAX_SUMS 2

typedef enum {
    CF_INPUT, CF_LITERAL, CF_SUM,
    CF_ADD, CF_SUB, CF_MUL, CF_DIV,
    CF_NEG, CF_ABS, CF_SQRT, CF_RSQRT, CF_RELU,
    CF_EXP, CF_TANH, CF_SIGMOID, CF_SILU, CF_GELU,
    CF_LITERAL64, CF_WIDEN, CF_NARROW
} RtCpuFusedOpcode;

/* The low bit denotes varying columns; the high bit denotes varying rows. */
enum { CF_SCALAR = 0, CF_COL = 1, CF_ROW = 2, CF_MATRIX = 3 };

typedef union { float f32; double f64; } RtCpuFusedValue;

typedef struct {
    uint8_t code, a, b, layout;
    bool wide, splat;
    uint8_t wide_sum_input; /* source register + 1 for a direct widened row sum */
    bool wide_sum_square;
    uint16_t input;
    RtCpuFusedValue literal;
    uint32_t tiles;
} RtCpuFusedInsn;

typedef struct {
    int64_t rows, cols;
    int count, n_row_insns;
    uint8_t row_insns[RT_CPU_FUSED_REGS];
    RtCpuFusedInsn insns[RT_CPU_FUSED_REGS];
} RtCpuFused;

typedef struct {
    int ntoks;
    int nrefs;
    uint8_t ref_pos[8];
    char toks[24][48];
} RtCpuVerbOp;

typedef struct {
    RtPlanOpKind kind;
    RtDtype dtype;
    char sub_op[24];
    RtPlanRef refs[8];
    AlienArg scalar;
    int64_t dims[8];
    int64_t shape[8];
    int64_t in_st[8];
    int64_t out_st[8];
    double fparams[4];
    RtPlanKernelLaunch *klaunch;
    /* CR1-W2 begin */
    const uint64_t *run_count_ptr;
    /* CR1-W2 end */
    /* CR1-W3 begin */
    RtEwChainSpec *ew_chain;
    /* CR1-W3 end */
    RtCpuFused *cpu_fused;
    RtCpuVerbOp *cpu_verb;
    /* CR2-W3 begin */
    /* Plan-owned device scratch for CUDA ops whose captured graph needs stable buffers
     * (TBE_BWD_ADAGRAD hash / gradient rows); NULL on the CPU backend. */
    RtCudaScratch *dscratch;
    /* CR2-W3 end */
    /* CR10-W1: POP_LT_GEMM route memo, decided by eager runs (the pre-capture warm-up included) and
     * replayed verbatim inside capture: 0 unknown, 1 cuBLASLt / fused mma, 2 cuBLAS + epilogue kernels. */
    int *lt_route;
    /* CR11-W3: literal hyperparameters of a guarded optimizer op (NULL for every other op). */
    RtOgCfg *og_cfg;
    /* Fused multi-tensor AdamW step descriptor & refs (POP_ADAMW_MULTI only). */
    struct RtPlanAdamwMulti *adamw_multi;
} RtPlanOp;

#define RT_PLAN_ADAMW_MULTI_MAX_K 512
#define RT_PLAN_ADAMW_MULTI_ALLOWED_FLAGS \
    (RT_OPTIM_F_DECOUPLED | RT_OPTIM_F_ZERO_GRAD | RT_OPTIM_F_LR_FROM_STATE | RT_OPTIM_F_NO_ADVANCE)

struct RtPlanAdamwMulti {
    RtPlanRef state_ref;
    int k;
    RtPlanRef *refs;        /* 4 * k refs: p, g, m, v */
    double lr, beta1, beta2, eps, wd;
    uint32_t flags;
    /* Capture-owned descriptor state (reads op->dscratch; never mutated by eager runs). */
    uint64_t *host_desc;
    size_t host_desc_bytes;
    uint64_t blk_off;
    uint64_t chunk;
    uint32_t n_blocks;
    bool desc_uploaded;
    bool desc_pending_flush;
    /* Eager-only descriptor state (separate from op->dscratch so eager runs never clobber a live graph). */
    RtCudaScratch eager_dscratch;
    uint64_t *eager_host_desc;
    size_t eager_host_desc_bytes;
    uint64_t eager_blk_off;
    uint64_t eager_chunk;
    uint32_t eager_n_blocks;
    bool eager_uploaded;
};

typedef struct {
    CUdeviceptr dev_ptr;
    size_t alloc_bytes;
} RtPlanCgBuf;

typedef struct {
    uint8_t *k, *v, *saved;
    size_t heads, head_bytes, head_stride;
} RtPlanKvUndo;

typedef struct {
    RtPlanKvUndo *entries;
    uint8_t *next;
    size_t used;
} RtPlanKvTxn;

struct RtCompiledPlan {
    int id;
    int n_inputs;
    int n_outputs;
    int n_ops;
    int *out_regs;
    int *expire_head;
    int *expire_next;
    RtPlanOp *ops;
    bool has_paged_append;
    /* Sized once from validated CPU pools; records are live only within PLAN_RUN. */
    RtPlanKvUndo *kv_undo;
    uint8_t *kv_undo_data;
    /* CUDA Graph auto-capture/replay state (torch.compile reduce-overhead parallel).
     * cgraph_enable is set at PLAN_CREATE when the plan is CUDA-safe and
     * ALIEN_ML_PLAN_CGRAPH != "0"; cg_disabled is sticky-set on any capture failure
     * and forces eager fall-back on every subsequent PLAN_RUN. */
    bool cgraph_enable;
    bool cg_captured;
    bool cg_disabled;
    bool cg_tf32;
    bool has_adamw_multi_in_ref;
    /* CR9-W3: compute epoch closed by the newest PLAN_RUN ASYNC replay (0 = none). Until a join proves it
     * complete, freeing the graph or its plan-owned buffers first joins the stream. */
    uint64_t cg_async_epoch;
    /* The stream that replay was queued on (always the session default stream: ASYNC is refused once
     * other streams exist) and whether it is still unjoined. A run, free or recapture of this plan on
     * any other stream first joins it, since the plan's staging, output and scratch buffers are single. */
    CUstream cg_async_stream;
    CUevent cg_async_ev;
    bool cg_async_ev_recorded;
    bool cg_async_pending;
    /* Set at PLAN_CREATE when a run updates caller-visible tensors in place (TBE_BWD_ADAGRAD on
     * non-register weights / accumulators): once its graph launched, a run is never retried. */
    bool cg_mutates_ext;
    /* Cached O(1) flags for POP_ALLOC ZERO_ONCE persistent scratch: has_zero_once is fixed at
     * PLAN_CREATE; zero_once_dirty is set on error/abort and cleared only by rt_plan_zero_once_reset. */
    bool has_zero_once;
    bool zero_once_dirty;
    uint64_t cg_captures;
    uint64_t cg_replays;
    /* CR5-W1: rerouted column-reduction launches of successful eager / capture runs (counted when
     * the run completes, so an abandoned capture and its eager rerun count once). */
    uint64_t colred_launches;
    /* CR1-W2 begin */
    uint64_t run_count;
    /* CR1-W2 end */
    /* Persistent CUDA Graph resources and per-input signature so a shape change
     * triggers a clean re-capture. All dev_ptrs are owned by the plan and freed
     * on rt_plan_free_struct via cuMemFree_v2 (never returned to the pool). */
    CUgraphExec cg_exec;
    int cg_n_in;
    RtPlanCgBuf cg_in_bufs[RT_PLAN_MAX_IO];
    size_t cg_in_nbytes[RT_PLAN_MAX_IO];
    int64_t cg_in_numel[RT_PLAN_MAX_IO];
    RtDtype cg_in_dtype[RT_PLAN_MAX_IO];
    int cg_n_out;
    RtPlanCgBuf cg_out_bufs[RT_PLAN_MAX_IO];
    size_t cg_out_nbytes[RT_PLAN_MAX_IO];
    int64_t cg_out_numel[RT_PLAN_MAX_IO];
    RtDtype cg_out_dtype[RT_PLAN_MAX_IO];
    int cg_n_scratch;
    RtPlanCgBuf cg_scratch_bufs[RT_PLAN_MAX_CG_BUFS];
    /* CR3-W1 begin */
    /* Zero-copy replay. A staged input is copied into the plan-owned cg_in_bufs[i] before every
     * replay; a bound input is read in place at the caller address captured in cg_in_ptrs[i],
     * so a replay may run only while that run's input slot still sits at exactly that address
     * (same signature, live handle). Graph-safe plans never write their inputs (see
     * rt_plan_is_cgraph_safe), so in-place reads match the staged snapshot bit for bit. */
    CUdeviceptr cg_in_ptrs[RT_PLAN_MAX_IO];
    bool cg_in_bound[RT_PLAN_MAX_IO];
    /* Bind policy: inputs whose caller address held for RT_PLAN_BIND_STREAK consecutive runs are
     * bound by one recapture; an input that later moves is recaptured staged and never bound
     * again, and a second move disables binding for the plan (at most 3 extra captures). */
    bool cg_bind_want[RT_PLAN_MAX_IO];
    bool cg_bind_never[RT_PLAN_MAX_IO];
    CUdeviceptr cg_last_ptr[RT_PLAN_MAX_IO];
    uint32_t cg_ptr_streak[RT_PLAN_MAX_IO];
    bool cg_bind_enable;
    bool cg_bind_pending;
    uint64_t cg_binds, cg_unbinds, cg_in_copies, cg_in_skipped;
    /* Captures forced by the bind policy (a pending bind or a moved bound input), as opposed to
     * captures caused by a first run or a signature change (cg_captures counts both). */
    uint64_t cg_bind_captures;
    /* Copy source of each replay output: cg_out_bufs[cg_out_src[j]]. A duplicate output entry
     * (two outputs naming one register) points at the entry that owns the buffer; ownership for
     * rt_plan_cg_destroy stays in cg_out_bufs (the duplicate's dev_ptr is 0). */
    int cg_out_src[RT_PLAN_MAX_IO];
    /* Remaining replay copies (staged inputs, outputs) go through one batch-copy launch per 128
     * (ALIEN_ML_PLAN_CG_BATCH_COPY=0 keeps one cuMemcpyDtoDAsync_v2 per buffer). */
    bool cg_bcopy_enable;
    uint64_t cg_copy_batches;
    /* CR3-W1 end */
    /* CR11-W5 begin */
    /* Zero-copy pointer patching (rt_cuda_cg_patch.h, opt-in: ALIEN_ML_PLAN_CG_PATCH=1, PLAN_CG_PATCH or
     * RT_DLPACK_RUN_CG_PATCH). Patch buffer b < cg_n_in is input b, the rest are outputs b - cg_n_in.
     * cg_zc_in / cg_zc_out mark the buffers this launch reads or writes in place at the caller's address;
     * cg_patch_release frees the staging buffers patching made idle once the first launch completed
     * (they are re-allocated on demand when a later launch has to stage). */
    RtCgPatch *cg_patch;
    bool cg_patch_enable;
    bool cg_patch_release;
    bool cg_zc_in[RT_PLAN_MAX_IO];
    bool cg_zc_out[RT_PLAN_MAX_IO];
    int cg_patch_n_in, cg_patch_n_out;
    uint64_t cg_patch_hits, cg_patch_fallbacks, cg_d2d_bytes_saved;
    uint64_t cg_patch_released;
    /* CR11-W5 end */
    /* CR1-W3 begin */
    /* Per-plan CPU static scratch arena state (greedy interval packing). */
    int *last_use;
    bool *is_out;
    bool arena_enable;
    bool arena_built;
    void *arena_buf;
    size_t arena_bytes;
    size_t *arena_off;
    size_t *arena_nbytes;
    int arena_n_in;
    size_t arena_in_nbytes[RT_PLAN_MAX_IO];
    int64_t arena_in_numel[RT_PLAN_MAX_IO];
    RtDtype arena_in_dtype[RT_PLAN_MAX_IO];
    uint64_t arena_runs;
    uint64_t arena_builds;
    uint64_t arena_last_host_allocs;
    uint64_t arena_sig_mismatches;
    bool arena_paused;
    uint64_t arena_steady_streak;
    int arena_last_n_in;
    size_t arena_last_in_nbytes[RT_PLAN_MAX_IO];
    int64_t arena_last_in_numel[RT_PLAN_MAX_IO];
    RtDtype arena_last_in_dtype[RT_PLAN_MAX_IO];
    /* CR1-W3 end */
};

/* A failed or aborted run (graph launch / replay, capture or eager op) may have stopped between the
 * TBE gradient accumulate / ZERO_ONCE kernel and its self-reset: force a re-zero before reuse. */
static void rt_plan_scratch_mark_dirty(RtCompiledPlan *pl) {
    if (!pl) return;
    if (pl->has_zero_once) pl->zero_once_dirty = true;
    for (int i = 0; pl->ops && i < pl->n_ops; ++i)
        if (pl->ops[i].dscratch) pl->ops[i].dscratch->dirty = true;
}

/* Strictly O(1): true iff any POP_ALLOC ZERO_ONCE persistent scratch in pl is marked dirty and
 * must be re-zeroed (by dropping the captured graph and running rt_plan_zero_once_reset) before
 * any CUDA Graph replay. */
static bool rt_plan_has_dirty_zero_once(const RtCompiledPlan *pl) {
    return pl && pl->zero_once_dirty;
}

/* CR9-W3: PLAN_RUN ASYNC may skip its join only on the session default stream with no user streams,
 * so the unjoined replay always sits on a stream that lives as long as the session. */
static bool rt_plan_async_allowed(const RtState *st) {
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    return st->is_cuda && !st->is_inproc && !st->has_user_streams && (!ss || st->cu.stream == ss->default_stream);
}

/* CR9-W3: joins pl's unjoined PLAN_RUN ASYNC replay on the stream that launched it (not only the
 * selected one). False when the join failed; the session is then poisoned and nothing is freed. */
static bool rt_plan_async_join(RtState *st, RtCompiledPlan *pl) {
    if (!pl->cg_async_pending) return true;
    /* CGRAPH_BEGIN drained every stream before the capture began. */
    if (st->cu.is_capturing) return true;
    bool ok = !st->poisoned && st->is_cuda && st->cu.loaded;
    if (ok && pl->cg_async_ev_recorded && pl->cg_async_ev && st->cu.cuEventSynchronize) {
        ok = (!st->is_inproc && !st->has_user_streams && !st->dlpack_stream_active &&
              pl->cg_async_stream == st->cu.stream && pl->cg_async_epoch <= st->comp_completed_epoch) ||
             (st->cu.cuEventSynchronize(pl->cg_async_ev) == CUDA_SUCCESS);
    } else if (ok && pl->cg_async_stream == st->cu.stream) {
        ok = (!st->is_inproc && !st->has_user_streams && !st->dlpack_stream_active &&
              pl->cg_async_epoch <= st->comp_completed_epoch) ||
             rt_cuda_sync(st) == CUDA_SUCCESS;
    } else if (ok) {
        ok = pl->cg_async_stream == NULL
            ? (st->cu.cuStreamSynchronize(NULL) == CUDA_SUCCESS)
            : rt_streams_sync_handle(st, pl->cg_async_stream, NULL, NULL, 0);
    }
    if (!ok) { st->poisoned = true; return false; }
    pl->cg_async_pending = false;
    pl->cg_async_stream = NULL;
    pl->cg_async_ev_recorded = false;
    pl->cg_async_epoch = 0;
    return true;
}

/* CR11-W5: joins every plan's unjoined async replay (rt_cu_pool_join, before pooled blocks go back
 * to the driver). False when a join failed (the session is then poisoned). */
static bool rt_plan_join_async_all(RtState *st) {
    if (!st || !st->plan_async_maybe) return true;
    for (int i = 0; i < RT_MAX_PLANS; ++i) {
        RtCompiledPlan *pl = st->plans[i];
        if (pl && pl->cg_async_pending && !rt_plan_async_join(st, pl)) return false;
    }
    if (!st->cu.is_capturing) st->plan_async_maybe = false;
    return true;
}

/* Orders stream after pl's pending async replay using zero-host-stall cuStreamWaitEvent when
 * stream matches (guarding against ABA CUstream handle pointer reuse), or joins on the host
 * via rt_plan_async_join when switching streams or when event wait is unavailable/fails. */
static bool rt_plan_async_wait_stream(RtState *st, RtCompiledPlan *pl, CUstream stream) {
    if (!pl->cg_async_pending || st->cu.is_capturing) return true;
    if (pl->cg_async_stream == stream && pl->cg_async_ev_recorded && pl->cg_async_ev &&
        st->cu.cuStreamWaitEvent) {
        if (st->cu.cuStreamWaitEvent(stream, pl->cg_async_ev, 0u) == CUDA_SUCCESS) {
            return true;
        }
    }
    return rt_plan_async_join(st, pl);
}

/* Single transition point for pl->cg_exec so st->live_plan_cgraph_count stays exact across
 * both PLAN_RUN and DLPack capture/destroy/quarantine paths. */
static inline void rt_plan_cg_set_exec(RtState *st, RtCompiledPlan *pl, CUgraphExec exec) {
    if (!pl) return;
    bool was = pl->cg_exec != NULL;
    bool now = exec != NULL;
    pl->cg_exec = exec;
    if (st && was != now) {
        if (now) st->live_plan_cgraph_count++;
        else if (st->live_plan_cgraph_count > 0) st->live_plan_cgraph_count--;
    }
}

/* Forgets every plan-owned graph buffer without freeing it: a poisoned session (or a failed join of
 * an async replay) may still have kernels touching them; the context release reclaims the memory. */
static void rt_plan_cg_quarantine(RtState *st, RtCompiledPlan *pl) {
    bool defer_handles = st && (st->cu.is_capturing || st->cu.capture_stuck || st->poisoned);
    rt_cgp_free(st, pl->cg_patch); /* CR11-W5: host tables and the template graph only, never the exec */
    pl->cg_patch = NULL;
    if (defer_handles && pl->cg_exec) (void)rt_cublas_defer_stuck_handle((void *)pl->cg_exec);
    rt_plan_cg_set_exec(st, pl, NULL);
    if (defer_handles && pl->cg_async_ev) (void)rt_cublas_defer_stuck_handle((void *)pl->cg_async_ev);
    pl->cg_async_ev = NULL;
    pl->cg_async_ev_recorded = false;
    if (defer_handles) {
        for (int i = 0; i < pl->cg_n_in; ++i)
            if (pl->cg_in_bufs[i].dev_ptr)
                (void)rt_cublas_defer_stuck_handle((void *)(uintptr_t)pl->cg_in_bufs[i].dev_ptr);
        for (int i = 0; i < pl->cg_n_out; ++i)
            if (pl->cg_out_bufs[i].dev_ptr)
                (void)rt_cublas_defer_stuck_handle((void *)(uintptr_t)pl->cg_out_bufs[i].dev_ptr);
        for (int i = 0; i < pl->cg_n_scratch; ++i)
            if (pl->cg_scratch_bufs[i].dev_ptr)
                (void)rt_cublas_defer_stuck_handle((void *)(uintptr_t)pl->cg_scratch_bufs[i].dev_ptr);
    }
    memset(pl->cg_in_bufs, 0, sizeof(pl->cg_in_bufs));
    memset(pl->cg_out_bufs, 0, sizeof(pl->cg_out_bufs));
    memset(pl->cg_scratch_bufs, 0, sizeof(pl->cg_scratch_bufs));
}

/* True iff pl holds any CUDA driver resource: a graph exec or template graph, an async replay event
 * or unjoined replay, graph buffers, or plan-owned device scratch. A plan holding none (never ran a
 * graph, no device scratch) has nothing to join, free or quarantine. */
static bool rt_plan_holds_cuda(const RtCompiledPlan *pl) {
    if (pl->cg_exec || pl->cg_async_ev || pl->cg_async_pending || (pl->cg_patch && pl->cg_patch->graph) ||
        pl->cg_n_in > 0 || pl->cg_n_out > 0 || pl->cg_n_scratch > 0) return true;
    /* CR2-W3: plan-owned persistent device scratch (TBE_BWD_ADAGRAD / ADAMW_MULTI) is cuMemFree'd too. */
    for (int i = 0; pl->ops && i < pl->n_ops; ++i) {
        if (pl->ops[i].dscratch && pl->ops[i].dscratch->ptr) return true;
        if (pl->ops[i].adamw_multi && pl->ops[i].adamw_multi->eager_dscratch.ptr) return true;
    }
    return false;
}

/* Releases every persistent CUDA Graph buffer + exec owned by `pl`. Safe to call
 * even when no capture ever succeeded (all fields are zero-initialized). Marks the
 * plan scratch dirty: a destroyed graph may have been aborted mid-run. Returns false when the
 * resources were quarantined instead (poisoned session), so PLAN_FREE can report it. */
static bool rt_plan_cg_destroy(RtState *st, RtCompiledPlan *pl) {
    if (!pl || !st) return true;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    /* CR9-W3: an async replay may still read or write the buffers cuMemFree'd below. A plan holding
     * no CUDA resource makes no driver call here, so an active or stuck capture never blocks its
     * release; outside capture a poisoned session still reports false so recapture paths bail. */
    bool was_async_pending = pl->cg_async_pending;
    bool clean = rt_plan_holds_cuda(pl) ? (!cap_blocked && rt_plan_async_join(st, pl) && !st->poisoned)
                                        : (cap_blocked || !st->poisoned);
    if (was_async_pending && !clean) st->plan_async_lost = true;
    pl->cg_async_pending = false;
    pl->cg_async_stream = NULL;
    pl->cg_async_ev_recorded = false;
    pl->cg_async_epoch = 0;
    bool had_exec = pl->cg_exec != NULL;
    rt_plan_scratch_mark_dirty(pl);
    if (!clean) rt_plan_cg_quarantine(st, pl);
    if (st->is_cuda && st->cu.loaded) {
        if (pl->cg_async_ev && !cap_blocked && st->cu.cuEventDestroy_v2) {
            (void)st->cu.cuEventDestroy_v2(pl->cg_async_ev);
            pl->cg_async_ev = NULL;
        }
        if (pl->cg_exec && st->cu.cuGraphExecDestroy) {
            (void)st->cu.cuGraphExecDestroy(pl->cg_exec);
        }
        if (st->cu.cuMemFree_v2) {
            for (int i = 0; i < pl->cg_n_in; ++i)
                if (pl->cg_in_bufs[i].dev_ptr) (void)st->cu.cuMemFree_v2(pl->cg_in_bufs[i].dev_ptr);
            for (int i = 0; i < pl->cg_n_out; ++i)
                if (pl->cg_out_bufs[i].dev_ptr) (void)st->cu.cuMemFree_v2(pl->cg_out_bufs[i].dev_ptr);
            for (int i = 0; i < pl->cg_n_scratch; ++i)
                if (pl->cg_scratch_bufs[i].dev_ptr) (void)st->cu.cuMemFree_v2(pl->cg_scratch_bufs[i].dev_ptr);
        }
    }
    rt_plan_cg_set_exec(st, pl, NULL);
    rt_cgp_free(st, pl->cg_patch); /* CR11-W5 */
    pl->cg_patch = NULL;
    memset(pl->cg_zc_in, 0, sizeof(pl->cg_zc_in));
    memset(pl->cg_zc_out, 0, sizeof(pl->cg_zc_out));
    pl->cg_patch_n_in = pl->cg_patch_n_out = 0;
    pl->cg_n_in = 0; pl->cg_n_out = 0; pl->cg_n_scratch = 0;
    /* CR3-W1: bound inputs belong to the caller and were never cuMemFree'd above (dev_ptr 0). */
    memset(pl->cg_in_ptrs, 0, sizeof(pl->cg_in_ptrs));
    memset(pl->cg_in_bound, 0, sizeof(pl->cg_in_bound));
    memset(pl->cg_out_src, 0, sizeof(pl->cg_out_src));
    memset(pl->cg_in_bufs, 0, sizeof(pl->cg_in_bufs));
    memset(pl->cg_out_bufs, 0, sizeof(pl->cg_out_bufs));
    memset(pl->cg_scratch_bufs, 0, sizeof(pl->cg_scratch_bufs));
    memset(pl->cg_in_nbytes, 0, sizeof(pl->cg_in_nbytes));
    memset(pl->cg_in_numel, 0, sizeof(pl->cg_in_numel));
    memset(pl->cg_in_dtype, 0, sizeof(pl->cg_in_dtype));
    memset(pl->cg_out_nbytes, 0, sizeof(pl->cg_out_nbytes));
    memset(pl->cg_out_numel, 0, sizeof(pl->cg_out_numel));
    memset(pl->cg_out_dtype, 0, sizeof(pl->cg_out_dtype));
    pl->cg_captured = false;
    pl->cg_tf32 = false;
    for (int i = 0; pl->ops && i < pl->n_ops; ++i) {
        if (pl->ops[i].adamw_multi) {
            pl->ops[i].adamw_multi->desc_uploaded = false;
            pl->ops[i].adamw_multi->desc_pending_flush = false;
        }
    }
    /* Retired cuBLASLt buffers of freed streams wait for the last live graph, which may be this one. */
    if (had_exec && clean) rt_cublaslt_reap_retired(st);
    return clean;
}

/* CR1-W3 begin */
#define RT_PLAN_ARENA_MAX_BYTES (2ULL * 1024ULL * 1024ULL * 1024ULL)

typedef struct {
    int op_idx;
    int end_idx;
    size_t raw_bytes;
    size_t aligned_bytes;
} RtArenaCand;

typedef struct {
    size_t offset;
    size_t size;
    int start_idx;
    int end_idx;
} RtArenaPlaced;

static int rt_plan_arena_cmp_cand(const void *a, const void *b) {
    const RtArenaCand *ca = (const RtArenaCand *)a;
    const RtArenaCand *cb = (const RtArenaCand *)b;
    if (ca->aligned_bytes != cb->aligned_bytes)
        return (ca->aligned_bytes > cb->aligned_bytes) ? -1 : 1;
    return (ca->op_idx < cb->op_idx) ? -1 : (ca->op_idx > cb->op_idx ? 1 : 0);
}

static void rt_plan_arena_destroy(RtState *st, RtCompiledPlan *pl) {
    if (!pl) return;
    if (pl->arena_buf && pl->arena_bytes > 0) {
        RT_ASAN_UNPOISON(pl->arena_buf, pl->arena_bytes);
    }
    if (st && pl->arena_bytes > 0) {
        if (st->arena_total_bytes >= pl->arena_bytes) st->arena_total_bytes -= pl->arena_bytes;
        else st->arena_total_bytes = 0;
    }
    free(pl->arena_buf);
    free(pl->arena_off);
    free(pl->arena_nbytes);
    pl->arena_buf = NULL;
    pl->arena_off = NULL;
    pl->arena_nbytes = NULL;
    pl->arena_bytes = 0;
    pl->arena_built = false;
    pl->arena_n_in = 0;
    memset(pl->arena_in_nbytes, 0, sizeof(pl->arena_in_nbytes));
    memset(pl->arena_in_numel, 0, sizeof(pl->arena_in_numel));
    memset(pl->arena_in_dtype, 0, sizeof(pl->arena_in_dtype));
}

static bool rt_plan_is_arena_safe(const RtCompiledPlan *pl) {
    if (!pl || pl->n_ops <= 0) return false;
    for (int i = 0; i < pl->n_ops; ++i) {
        RtPlanOpKind k = pl->ops[i].kind;
        if (k == POP_UNIQUE_CONSECUTIVE || k == POP_PADDED_TO_JAGGED) return false;
    }
    return true;
}

static bool rt_plan_arena_sig_match(const RtCompiledPlan *pl, RtSlot *const *in_slots, int ni) {
    if (!pl || !pl->arena_built || pl->arena_n_in != ni) return false;
    for (int i = 0; i < ni; ++i) {
        const RtSlot *s = in_slots[i];
        if (!s || s->is_cuda ||
            s->nbytes != pl->arena_in_nbytes[i] ||
            s->numel != pl->arena_in_numel[i] ||
            (int)s->dtype != (int)pl->arena_in_dtype[i]) return false;
    }
    return true;
}

static bool rt_plan_arena_last_sig_match(const RtCompiledPlan *pl, RtSlot *const *in_slots, int ni) {
    if (!pl || pl->arena_last_n_in != ni) return false;
    for (int i = 0; i < ni; ++i) {
        const RtSlot *s = in_slots[i];
        if (!s || s->is_cuda ||
            s->nbytes != pl->arena_last_in_nbytes[i] ||
            s->numel != pl->arena_last_in_numel[i] ||
            (int)s->dtype != (int)pl->arena_last_in_dtype[i]) return false;
    }
    return true;
}

static void rt_plan_arena_save_last_sig(RtCompiledPlan *pl, RtSlot *const *in_slots, int ni) {
    pl->arena_last_n_in = ni;
    for (int i = 0; i < ni; ++i) {
        pl->arena_last_in_nbytes[i] = in_slots[i]->nbytes;
        pl->arena_last_in_numel[i] = in_slots[i]->numel;
        pl->arena_last_in_dtype[i] = in_slots[i]->dtype;
    }
}

/* Greedy descending-size interval packing for CPU non-output plan intermediates.
 * Every placed block is 64-byte aligned and strictly disjoint from all overlapping
 * live intervals [op_idx, last_use[op_idx]]. Under RT_HAS_ASAN, inserts 64-byte
 * leading/trailing poisoned redzones around every block and poisons the arena on
 * creation so OOB and use-after-expiry trigger ASan use-after-poison. Disables
 * arena on build failure so oversized plans never retry O(n_ops^2) packing. */
static void rt_plan_arena_build(RtState *st, RtCompiledPlan *pl, RtSlot *const *in_slots,
                                int ni, const size_t *rec_nbytes) {
    if (!pl || !pl->arena_enable || !pl->last_use || !pl->is_out) return;
    rt_plan_arena_destroy(st, pl);
    int n = pl->n_ops;
    size_t *offs = (size_t *)malloc((size_t)(n > 0 ? n : 1) * sizeof(size_t));
    size_t *nbs = (size_t *)calloc((size_t)(n > 0 ? n : 1), sizeof(size_t));
    RtArenaCand *cands = (RtArenaCand *)malloc((size_t)(n > 0 ? n : 1) * sizeof(RtArenaCand));
    RtArenaPlaced *placed = (RtArenaPlaced *)malloc((size_t)(n > 0 ? n : 1) * sizeof(RtArenaPlaced));
    if (!offs || !nbs || !cands || !placed) {
        free(offs); free(nbs); free(cands); free(placed);
        pl->arena_enable = false;
        return;
    }
    int nc = 0;
    for (int i = 0; i < n; ++i) {
        offs[i] = SIZE_MAX;
        nbs[i] = rec_nbytes[i];
        if (!pl->is_out[i] && rec_nbytes[i] > 0) {
            size_t aligned = 0;
            if (__builtin_add_overflow(rec_nbytes[i], (size_t)63u, &aligned)) {
                free(offs); free(nbs); free(cands); free(placed);
                pl->arena_enable = false;
                return;
            }
            aligned &= ~(size_t)63u;
            if (aligned < 64u) aligned = 64u;
            if (__builtin_add_overflow(aligned, RT_ARENA_REDZONE, &aligned)) {
                free(offs); free(nbs); free(cands); free(placed);
                pl->arena_enable = false;
                return;
            }
            cands[nc].op_idx = i;
            cands[nc].end_idx = pl->last_use[i];
            cands[nc].raw_bytes = rec_nbytes[i];
            cands[nc].aligned_bytes = aligned;
            nc++;
        }
    }
    if (nc > 1) qsort(cands, (size_t)nc, sizeof(RtArenaCand), rt_plan_arena_cmp_cand);

    int np = 0;
    size_t total = 0;
    for (int ci = 0; ci < nc; ++ci) {
        int s = cands[ci].op_idx;
        int e = cands[ci].end_idx;
        size_t sz = cands[ci].aligned_bytes;
        size_t prev_end = RT_ARENA_REDZONE;
        size_t best_off = SIZE_MAX;
        size_t best_gap = SIZE_MAX;
        for (int pi = 0; pi < np; ++pi) {
            if (placed[pi].start_idx <= e && s <= placed[pi].end_idx) {
                if (placed[pi].offset >= prev_end) {
                    size_t gap = placed[pi].offset - prev_end;
                    if (gap >= sz && gap < best_gap) {
                        best_gap = gap;
                        best_off = prev_end;
                    }
                }
                size_t pend = placed[pi].offset + placed[pi].size;
                if (pend > prev_end) prev_end = pend;
            }
        }
        size_t chosen = (best_off != SIZE_MAX) ? best_off : prev_end;
        size_t block_end = 0;
        if (__builtin_add_overflow(chosen, sz, &block_end) || block_end > RT_PLAN_ARENA_MAX_BYTES) {
            free(offs); free(nbs); free(cands); free(placed);
            pl->arena_enable = false;
            return;
        }
        if (block_end > total) total = block_end;
        offs[s] = chosen;
        /* Insert into placed[] sorted by offset for linear gap scans. */
        int ins = np;
        while (ins > 0 && placed[ins - 1].offset > chosen) {
            placed[ins] = placed[ins - 1];
            ins--;
        }
        placed[ins].offset = chosen;
        placed[ins].size = sz;
        placed[ins].start_idx = s;
        placed[ins].end_idx = e;
        np++;
    }
    free(cands);
    free(placed);

    void *buf = NULL;
    if (total > 0) {
        if (posix_memalign(&buf, 64, total) != 0 || !buf) {
            free(offs); free(nbs);
            pl->arena_enable = false;
            return;
        }
        RT_ASAN_POISON(buf, total);
        if (st) st->arena_total_bytes += total;
    }
    pl->arena_buf = buf;
    pl->arena_bytes = total;
    pl->arena_off = offs;
    pl->arena_nbytes = nbs;
    pl->arena_n_in = ni;
    for (int i = 0; i < ni; ++i) {
        pl->arena_in_nbytes[i] = in_slots[i]->nbytes;
        pl->arena_in_numel[i] = in_slots[i]->numel;
        pl->arena_in_dtype[i] = in_slots[i]->dtype;
    }
    pl->arena_built = true;
    pl->arena_builds++;
}
/* CR1-W3 end */

static void rt_plan_free_struct(RtCompiledPlan *pl) {
    if (!pl) return;
    if (pl->ops) {
        for (int i = 0; i < pl->n_ops; ++i) {
            free(pl->ops[i].klaunch);
            /* CR1-W3 begin */
            free(pl->ops[i].ew_chain);
            /* CR1-W3 end */
            free(pl->ops[i].cpu_fused);
            free(pl->ops[i].cpu_verb);
            /* CR2-W3 begin */
            free(pl->ops[i].dscratch);
            free(pl->ops[i].lt_route); /* CR10-W1 */
            free(pl->ops[i].og_cfg); /* CR11-W3 */
            if (pl->ops[i].adamw_multi) {
                free(pl->ops[i].adamw_multi->refs);
                free(pl->ops[i].adamw_multi->host_desc);
                free(pl->ops[i].adamw_multi->eager_host_desc);
                free(pl->ops[i].adamw_multi);
            }
            /* CR2-W3 end */
        }
        free(pl->ops);
    }
    /* CR1-W3 begin */
    rt_plan_arena_destroy(NULL, pl);
    free(pl->last_use);
    free(pl->is_out);
    /* CR1-W3 end */
    free(pl->out_regs);
    free(pl->expire_head);
    free(pl->expire_next);
    free(pl->kv_undo);
    rt_cgp_free(NULL, pl->cg_patch); /* CR11-W5: host tables (rt_plan_cg_destroy already ran on CUDA) */
    free(pl);
}

/* State-aware plan free (destroys any persistent CUDA Graph resources first). */
static bool rt_plan_free_with_cg(RtState *st, RtCompiledPlan *pl) {
    if (!pl) return true;
    bool clean = rt_plan_cg_destroy(st, pl);
    /* CR2-W3 begin */
    if (pl->ops && st && st->is_cuda && st->cu.loaded) {
        bool any = false;
        for (int i = 0; i < pl->n_ops; ++i) {
            any = any || (pl->ops[i].dscratch && pl->ops[i].dscratch->ptr) ||
                  (pl->ops[i].adamw_multi && pl->ops[i].adamw_multi->eager_dscratch.ptr);
        }
        /* Eager runs may still have kernels reading the scratch in flight, on any stream they ran on. */
        if (any && clean && !st->cu.is_capturing && !st->cu.capture_stuck)
            clean = st->has_user_streams ? rt_streams_drain_all(st, false) : rt_cuda_sync(st) == CUDA_SUCCESS;
        /* A failed join leaves the scratch to the context release instead of freeing live memory. */
        for (int i = 0; i < pl->n_ops; ++i) {
            if (clean) {
                rt_cuda_scratch_release(st, pl->ops[i].dscratch);
                if (pl->ops[i].adamw_multi)
                    rt_cuda_scratch_release(st, &pl->ops[i].adamw_multi->eager_dscratch);
            } else {
                if (pl->ops[i].dscratch) pl->ops[i].dscratch->ptr = 0;
                if (pl->ops[i].adamw_multi) pl->ops[i].adamw_multi->eager_dscratch.ptr = 0;
            }
        }
    }
    /* CR2-W3 end */
    /* CR1-W3 begin */
    rt_plan_arena_destroy(st, pl);
    /* CR1-W3 end */
    rt_plan_free_struct(pl);
    return clean;
}

/* Returns true when every op in a plan is CUDA-Graph-capturable (static output
 * shapes, no host sync, no dynamic-size producers like UNIQUE_CONSECUTIVE). Also rejects any
 * KERNEL_LAUNCH that synchronously reads a checked error flag (host sync during
 * capture is forbidden on real NVIDIA drivers) or that writes to a non-plan slot
 * via `writes_ext` (capture must be side-effect-free w.r.t. caller handles). */
static bool rt_plan_is_cgraph_safe(const RtCompiledPlan *pl) {
    if (!pl) return false;
    for (int i = 0; i < pl->n_ops; ++i) {
        const RtPlanOp *op = &pl->ops[i];
        RtPlanOpKind k = op->kind;
        /* CR2-W3 begin: PADDED_TO_JAGGED (device binary search), HSTU_ATTN_FWD/BWD, TBE_FWD,
         * TBE_QUANT_FWD, INTERACT_DOT_FWD/BWD and GEMM_EPI are stream-ordered CUDA kernels now. */
        if (k == POP_UNIQUE_CONSECUTIVE
            /* CR1-W3 begin */
            || (k == POP_QGEMM && !rt_is_fp8(op->sub_op)) ||
            k == POP_LAYERNORM_FWD || k == POP_LAYERNORM_BWD || k == POP_EW_CHAIN
            /* CR1-W3 end */
            || (k == POP_QUANT_MATMUL && op->dims[3] == (int64_t)RT_QM_MODE_W8A8_DYNAMIC)
            || k == POP_CPU_FUSED || k == POP_CPU_VERB || k == POP_PAGED_ATTN_APPEND || k == POP_QGATHER) return false;
        /* The in-place TBE backward replays against its weight / accumulator buffers, so they
         * must be plan handles or registers: a plan input is copied into a capture-private
         * buffer and the update would never reach the caller's tensor. Stochastic rounding
         * derives its key from the run counter on the host, which a replay cannot advance. */
        if (k == POP_TBE_BWD_ADAGRAD &&
            (op->refs[0].kind == REF_INPUT || op->refs[1].kind == REF_INPUT ||
             op->dims[5] != 0 || op->refs[7].kind != REF_NONE || !op->dscratch)) return false;
        /* In-place LT_GEMM bgradb / drelu_bgrad dbias cannot be p: (rejected at PLAN_CREATE). */
        /* CR2-W3 end */
        if (k == POP_ADAMW_MULTI && (!op->adamw_multi || !op->dscratch)) return false;
        if (k == POP_KERNEL_LAUNCH) {
            if (!op->klaunch) return false;
            if (op->klaunch->checked) return false;
            for (int a = 0; a < op->klaunch->nargs; ++a)
                if (op->klaunch->args[a].writes_ext) return false;
        }
    }
    return true;
}

/* Verifies that every REF_HANDLE (and REF_HANDLE inside a KERNEL_LAUNCH arg) in a
 * plan is still live before we accept a captured-graph replay. Returns false if
 * the caller may have freed a handle since capture; the caller must then force a
 * recapture (or an eager fall-back). */
static bool rt_plan_ref_handles_live(RtState *st, const RtCompiledPlan *pl) {
    for (int i = 0; i < pl->n_ops; ++i) {
        const RtPlanOp *op = &pl->ops[i];
        for (int r = 0; r < (int)(sizeof(op->refs) / sizeof(op->refs[0])); ++r) {
            if (op->refs[r].kind == REF_HANDLE && !rt_lookup_handle(st, op->refs[r].handle))
                return false;
        }
        if (op->kind == POP_ADAMW_MULTI && op->adamw_multi) {
            const struct RtPlanAdamwMulti *am = op->adamw_multi;
            if (am->state_ref.kind == REF_HANDLE && !rt_lookup_handle(st, am->state_ref.handle))
                return false;
            for (int t = 0; t < am->k * 4; ++t) {
                if (am->refs[t].kind == REF_HANDLE && !rt_lookup_handle(st, am->refs[t].handle))
                    return false;
            }
        }
        if (op->kind == POP_KERNEL_LAUNCH && op->klaunch) {
            for (int a = 0; a < op->klaunch->nargs; ++a) {
                const RtPlanKernelArg *pa = &op->klaunch->args[a];
                if ((pa->arg_kind == 1 || pa->arg_kind == 2) &&
                    pa->ref.kind == REF_HANDLE &&
                    !rt_lookup_handle(st, pa->ref.handle))
                    return false;
            }
        }
    }
    return true;
}

/* CR11-W3: bit mask of the refs an op updates in place (TBE backward weights / accumulators, the
 * guard flag, guarded optimizer params / moments / accumulators and the step state). */
static unsigned rt_plan_inplace_mask(RtPlanOpKind k) {
    switch (k) {
        case POP_TBE_BWD_ADAGRAD: return 0x3u;
        case POP_GRAD_FINITE_INIT: return 0x1u;
        case POP_GRAD_FINITE_CHECK: return 0x2u;
        case POP_ADAMW_GUARDED: return 0xDu;
        case POP_ADAGRAD_GUARDED: return 0x5u;
        case POP_GUARD_STEP_ADVANCE: return 0x2u;
        default: return 0u;
    }
}

/* True when an op updates a non-register (caller-visible) tensor in place. */
static bool rt_plan_op_mutates_ext(const RtPlanOp *op) {
    if (op->kind == POP_ADAMW_MULTI && op->adamw_multi) {
        const struct RtPlanAdamwMulti *am = op->adamw_multi;
        if (am->state_ref.kind != REF_REG) return true;
        bool zg = (am->flags & RT_OPTIM_F_ZERO_GRAD) != 0;
        for (int t = 0; t < am->k; ++t) {
            const RtPlanRef *r = &am->refs[t * 4];
            if (r[0].kind != REF_REG || r[2].kind != REF_REG || r[3].kind != REF_REG ||
                (zg && r[1].kind != REF_REG))
                return true;
        }
        return false;
    }
    unsigned mask = rt_plan_inplace_mask(op->kind);
    if (op->kind == POP_LT_GEMM &&
        ((RtLtEpilogue)op->dims[5] == RT_LT_BGRADB || (RtLtEpilogue)op->dims[5] == RT_LT_DRELU_BGRAD))
        mask |= (1u << 2);
    for (int r = 0; r < 8; ++r)
        if ((mask & (1u << r)) && op->refs[r].kind != REF_REG) return true;
    return false;
}

/* True when a run updates caller-visible tensors in place: a TBE_BWD_ADAGRAD or guard op whose
 * updated tensors are not plan registers, or a KERNEL_LAUNCH writing a non-register buffer. */
static bool rt_plan_mutates_ext(const RtCompiledPlan *pl) {
    for (int i = 0; i < pl->n_ops; ++i) {
        const RtPlanOp *op = &pl->ops[i];
        if (rt_plan_op_mutates_ext(op)) return true;
        for (int a = 0; op->kind == POP_KERNEL_LAUNCH && op->klaunch && a < op->klaunch->nargs; ++a)
            if (op->klaunch->args[a].writes_ext) return true;
    }
    return false;
}

/* True when two slots share bytes: the same slot, or overlapping device allocations. */
static bool rt_plan_slots_alias(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    if (a == b) return true;
    if (!a->is_cuda || !b->is_cuda || !a->dev_ptr || !b->dev_ptr) return false;
    size_t na = a->nbytes ? a->nbytes : 1, nb = b->nbytes ? b->nbytes : 1;
    return a->dev_ptr < b->dev_ptr + nb && b->dev_ptr < a->dev_ptr + na;
}

/* True when a PLAN_RUN input shares bytes with a resident tensor the plan's TBE backward updates
 * in place. A graph reads each input from a snapshot copied before it runs, so an op after the
 * update would see the old values; such a run executes eagerly, like the CPU backend. */
static bool rt_plan_input_aliases_update(RtState *st, const RtCompiledPlan *pl,
                                         RtSlot *const *in_slots, int ni) {
    if (!pl->cg_mutates_ext) return false;
    for (int i = 0; i < pl->n_ops; ++i) {
        const RtPlanOp *op = &pl->ops[i];
        if (op->kind == POP_ADAMW_MULTI && op->adamw_multi) {
            const struct RtPlanAdamwMulti *am = op->adamw_multi;
            if (am->state_ref.kind == REF_HANDLE) {
                const RtSlot *ms = rt_lookup_handle(st, am->state_ref.handle);
                for (int k = 0; ms && k < ni; ++k)
                    if (rt_plan_slots_alias(in_slots[k], ms)) return true;
            }
            bool zg = (am->flags & RT_OPTIM_F_ZERO_GRAD) != 0;
            for (int t = 0; t < am->k; ++t) {
                for (int j = 0; j < 4; ++j) {
                    if (j == 1 && !zg) continue;
                    const RtPlanRef *rf = &am->refs[t * 4 + j];
                    const RtSlot *m = rf->kind == REF_HANDLE ? rt_lookup_handle(st, rf->handle) : NULL;
                    for (int k = 0; m && k < ni; ++k)
                        if (rt_plan_slots_alias(in_slots[k], m)) return true;
                }
            }
            continue;
        }
        unsigned mask = rt_plan_inplace_mask(op->kind); /* CR11-W3: guard ops too */
        if (op->kind == POP_LT_GEMM &&
            ((RtLtEpilogue)op->dims[5] == RT_LT_BGRADB || (RtLtEpilogue)op->dims[5] == RT_LT_DRELU_BGRAD))
            mask |= (1u << 2);
        for (int r = 0; r < 8; ++r) {
            if (!(mask & (1u << r))) continue;
            const RtSlot *m = op->refs[r].kind == REF_HANDLE ? rt_lookup_handle(st, op->refs[r].handle) : NULL;
            for (int k = 0; m && k < ni; ++k)
                if (rt_plan_slots_alias(in_slots[k], m)) return true;
        }
    }
    return false;
}

/* CR11-W5: zero-copy pointer patching opt-in (ALIEN_ML_PLAN_CG_PATCH=1) and the staging-buffer
 * release opt-out (ALIEN_ML_PLAN_CG_PATCH_RELEASE=0), read once per CUDA Graph plan. */
static void rt_plan_cgp_env(RtCompiledPlan *pl) {
    const char *pen = getenv("ALIEN_ML_PLAN_CG_PATCH");
    const char *ren = getenv("ALIEN_ML_PLAN_CG_PATCH_RELEASE");
    pl->cg_patch_enable = !pl->has_adamw_multi_in_ref && pen && pen[0] == '1' && pen[1] == '\0';
    pl->cg_patch_release = !(ren && ren[0] == '0' && ren[1] == '\0');
}

/* Formats the PLAN_INFO payload for the diagnostic RPC. */
static void rt_plan_info_payload(const RtCompiledPlan *pl, char *buf, size_t sz) {
    /* CR1-W3 begin */
    snprintf(buf, sz,
             "ops=%d cgraph=%d replays=%llu captures=%llu "
             "arena_bytes=%zu arena_runs=%llu arena_builds=%llu arena_last_host_allocs=%llu "
             "cg_bind=%d cg_binds=%llu cg_unbinds=%llu cg_in_copies=%llu cg_in_skipped=%llu cg_copy_batches=%llu "
             "cg_bind_captures=%llu colred=%llu",
             pl->n_ops, pl->cgraph_enable ? 1 : 0,
             (unsigned long long)pl->cg_replays,
             (unsigned long long)pl->cg_captures,
             pl->arena_bytes,
             (unsigned long long)pl->arena_runs,
             (unsigned long long)pl->arena_builds,
             (unsigned long long)pl->arena_last_host_allocs,
             pl->cg_bind_enable ? 1 : 0,
             (unsigned long long)pl->cg_binds,
             (unsigned long long)pl->cg_unbinds,
             (unsigned long long)pl->cg_in_copies,
             (unsigned long long)pl->cg_in_skipped,
             (unsigned long long)pl->cg_copy_batches,
             (unsigned long long)pl->cg_bind_captures,
             (unsigned long long)pl->colred_launches);
    /* CR1-W3 end */
    /* CR11-W5: zero-copy pointer patching counters. */
    size_t used = strlen(buf);
    if (used < sz)
        snprintf(buf + used, sz - used,
                 " cg_patch=%d cg_patch_live=%d cg_patch_in=%d cg_patch_out=%d cg_patch_opaque=%d cg_patch_hits=%llu "
                 "cg_patch_fallbacks=%llu cg_d2d_bytes_saved=%llu cg_patch_sets=%llu cg_patch_released=%llu",
                 pl->cg_patch_enable ? 1 : 0, pl->cg_patch ? 1 : 0, pl->cg_patch_n_in, pl->cg_patch_n_out,
                 pl->cg_patch ? pl->cg_patch->n_opaque : 0, (unsigned long long)pl->cg_patch_hits,
                 (unsigned long long)pl->cg_patch_fallbacks, (unsigned long long)pl->cg_d2d_bytes_saved,
                 (unsigned long long)(pl->cg_patch ? pl->cg_patch->node_sets : 0),
                 (unsigned long long)pl->cg_patch_released);
}

/* CR5-W1: frees parked cu_pool blocks above `keep` entries, after rt_cu_pool_join drained every
 * stream (a parked block may last have been used on any of them). PLAN_RUN calls it with
 * RT_POOL_EAGER_MAX once a run ends, so the capture reservation never outlives the run. No-op mid-capture or poisoned. */
static void rt_plan_pool_trim(RtState *st, int keep) {
    if (!st->is_cuda || st->cu.is_capturing || st->cu.capture_stuck || st->poisoned || !st->cu.cuMemFree_v2) return;
    if (st->cu_pool_len <= keep) {
        rt_cu_pool_enforce_cap(st); /* CR11-W5 */
        return;
    }
    if (!rt_cu_pool_join(st)) return; /* CR11-W5: async replays and an adopted caller stream too */
    while (st->cu_pool_len > keep) {
        CudaPoolEntry e = st->cu_pool[--st->cu_pool_len];
        st->cu_pool_bytes -= e.alloc_bytes;
        if (e.dev_ptr) (void)st->cu.cuMemFree_v2(e.dev_ptr);
    }
    rt_cu_pool_enforce_cap(st); /* CR11-W5: the byte cap too, once the warm-up reservation is gone */
}

/* CR5-W1: the cu_pool limit admitting all n pre-capture warm-up outputs (the capture's whole
 * simultaneous working set). Older parked blocks are evicted first when the table cannot hold
 * both, so the reservation holds however many blocks earlier work left parked. */
static int rt_plan_warmup_pool_limit(RtState *st, int n) {
    if (n > RT_MAX_POOL) n = RT_MAX_POOL;
    if (st->cu_pool_len > RT_MAX_POOL - n) rt_plan_pool_trim(st, RT_MAX_POOL - n);
    int lim = st->cu_pool_len + n;
    if (lim < RT_POOL_EAGER_MAX) lim = RT_POOL_EAGER_MAX;
    return lim < RT_MAX_POOL ? lim : RT_MAX_POOL;
}

static void rt_plans_free_all(RtState *st) {
    for (int i = 1; i < RT_MAX_PLANS; ++i) {
        if (st->plans[i]) {
            rt_plan_free_with_cg(st, st->plans[i]);
            st->plans[i] = NULL;
        }
    }
}

/* Fork-child host-only plan teardown: frees CPU heap structures without invoking any GPU driver API. */
static inline void rt_plans_fork_drop_all(RtState *st) {
    if (!st) return;
    for (int i = 1; i < RT_MAX_PLANS; ++i) {
        if (st->plans[i]) {
            rt_plan_free_struct(st->plans[i]);
            st->plans[i] = NULL;
        }
    }
}

/* Plan ids are (generation << RT_PLAN_SLOT_BITS) | slot, like slot handles: the
 * 23-bit generation keeps every id a positive int, and a stale or double-freed
 * id is refused instead of naming a plan created later in the same slot. */
#define RT_PLAN_SLOT_BITS 8
_Static_assert(RT_MAX_PLANS == (1 << RT_PLAN_SLOT_BITS), "plan id slot bits must cover RT_MAX_PLANS");

static int rt_plan_make_id(RtState *st, int slot) {
    st->plan_seq = (st->plan_seq + 1u) & 0x7FFFFFu;
    if (st->plan_seq == 0u) st->plan_seq = 1u;
    return (int)((st->plan_seq << RT_PLAN_SLOT_BITS) | (uint32_t)slot);
}

static RtCompiledPlan *rt_plan_lookup(RtState *st, int plan_id) {
    if (plan_id <= 0) return NULL;
    int slot = plan_id & (RT_MAX_PLANS - 1);
    if (slot <= 0) return NULL;
    RtCompiledPlan *pl = st->plans[slot];
    return (pl && pl->id == plan_id) ? pl : NULL;
}

static bool rt_plan_parse_ref(const char *tok, int n_inputs, int cur_op,
                              int *last_use, RtPlanRef *out,
                              char *errbuf, size_t errsz) {
    memset(out, 0, sizeof(*out));
    if (strncmp(tok, "r:", 2) == 0) {
        uint64_t r = 0;
        if (!rt_parse_u64(tok + 2, &r) || r >= (uint64_t)cur_op) {
            snprintf(errbuf, errsz, "invalid plan reg ref: %s", tok);
            return false;
        }
        out->kind = REF_REG;
        out->idx = (int32_t)r;
        if (last_use && cur_op > last_use[r]) last_use[r] = cur_op;
        return true;
    }
    if (strncmp(tok, "p:", 2) == 0) {
        uint64_t p = 0;
        if (!rt_parse_u64(tok + 2, &p) || p >= (uint64_t)n_inputs) {
            snprintf(errbuf, errsz, "invalid plan input ref: %s", tok);
            return false;
        }
        out->kind = REF_INPUT;
        out->idx = (int32_t)p;
        return true;
    }
    if (strncmp(tok, "h:", 2) == 0) {
        uint64_t h = 0;
        if (!rt_parse_u64(tok + 2, &h)) {
            snprintf(errbuf, errsz, "invalid plan handle ref: %s", tok);
            return false;
        }
        out->kind = REF_HANDLE;
        out->handle = h;
        return true;
    }
    snprintf(errbuf, errsz, "plan ref must start with r:, p:, or h:");
    return false;
}

static bool rt_plan_parse_opt_ref(const char *tok, int n_inputs, int cur_op,
                                  int *last_use, RtPlanRef *out,
                                  char *errbuf, size_t errsz) {
    if (strcmp(tok, "none") == 0) {
        memset(out, 0, sizeof(*out));
        out->kind = REF_NONE;
        return true;
    }
    return rt_plan_parse_ref(tok, n_inputs, cur_op, last_use, out, errbuf, errsz);
}

/* Successful ops publish a fresh slot. A register only refers backwards and
 * remains live through its last use; inputs are pinned by delaying donation
 * until commit (and during CUDA Graph capture in_slots points at synthetic
 * private RtSlot entries backed by pl->cg_in_bufs so caller slots are never
 * mutated and aliasing inputs stay distinct). Literal handles need a gen check. */
static inline RtSlot *rt_plan_resolve_slot(RtState *st, const RtPlanRef *ref,
                                           const uint64_t *reg_h, RtSlot *const *in_slots) {
    switch (ref->kind) {
        case REF_REG: return &st->slots[rt_handle_slot(reg_h[ref->idx])];
        case REF_INPUT: return in_slots[ref->idx];
        case REF_HANDLE: return rt_lookup_handle(st, ref->handle);
        default: return NULL;
    }
}

static bool rt_plan_parse_f64_tok(const char *tok, double *out) {
    AlienArg a;
    if (!rt_parse_scalar_val(DT_F64, tok, &a)) return false;
    *out = a.val.f64;
    return true;
}

/* Parse one bounded, topologically ordered f32 program. The physical layout of
 * an argument may broadcast into the result, but never in the other direction. */
static bool rt_plan_parse_cpu_fused(char **toks, int ntoks, int n_inputs,
                                    RtPlanOp *op, char *errbuf, size_t errsz) {
    static const char *const names[] = {
        "input", "lit", "sum", "add", "sub", "mul", "div", "neg", "abs",
        "sqrt", "rsqrt", "relu", "exp", "tanh", "sigmoid", "silu", "gelu",
        "lit64", "widen", "narrow"
    };
    _Static_assert(sizeof(names) / sizeof(*names) == CF_NARROW + 1, "CPU fused opcode table is incomplete");
    _Static_assert(RT_CPU_FUSED_REGS <= 32 && RT_CPU_FUSED_REGS + 3 < 64, "CPU fused plan token or mask overflow");
    RtCpuFused prog = {0};
    if (ntoks < 4 || ntoks > 3 + RT_CPU_FUSED_REGS ||
        !rt_parse_i64(toks[1], &prog.rows) || !rt_parse_i64(toks[2], &prog.cols) ||
        prog.rows <= 0 || prog.cols <= 0 ||
        (uint64_t)prog.rows > (RT_MAX_SLOT_BYTES / sizeof(float)) / (uint64_t)prog.cols ||
        (prog.rows > 1 && prog.cols % 16 != 0)) goto bad;
    prog.count = ntoks - 3;
    int sums = 0;
    for (int i = 0; i < prog.count; ++i) {
        char *fields[4] = {0}, *p = toks[i + 3];
        int nf = 0;
        do {
            if (nf == 4 || *p == '\0') goto bad;
            fields[nf++] = p;
            p = strchr(p, ':');
            if (p) *p++ = '\0';
        } while (p);
        unsigned code = 0;
        while (code < sizeof(names) / sizeof(*names) && strcmp(names[code], fields[0]) != 0) ++code;
        if (code >= sizeof(names) / sizeof(*names)) goto bad;
        RtCpuFusedInsn *ins = &prog.insns[i];
        ins->code = (uint8_t)code;
        uint64_t a, b, layout;
        if (code == CF_INPUT) {
            if (nf != 3 || !rt_parse_u64(fields[1], &a) || a >= (uint64_t)n_inputs ||
                !rt_parse_u64(fields[2], &layout) || layout > CF_MATRIX) goto bad;
            ins->input = (uint16_t)a;
            ins->layout = (uint8_t)layout;
        } else if (code == CF_LITERAL || code == CF_LITERAL64) {
            AlienArg lit;
            ins->wide = code == CF_LITERAL64;
            if (nf != 2 || !rt_parse_scalar_val(ins->wide ? DT_F64 : DT_F32, fields[1], &lit)) goto bad;
            if (ins->wide) ins->literal.f64 = lit.val.f64;
            else ins->literal.f32 = lit.val.f32;
        } else if (code == CF_SUM) {
            if (nf != 2 || !rt_parse_u64(fields[1], &a) || a >= (uint64_t)i ||
                prog.insns[a].layout != CF_MATRIX || ++sums > RT_CPU_FUSED_MAX_SUMS) goto bad;
            ins->a = (uint8_t)a;
            ins->layout = CF_ROW;
            ins->wide = prog.insns[a].wide;
            const RtCpuFusedInsn *operand = &prog.insns[a];
            bool square = operand->code == CF_MUL && operand->a == operand->b;
            const RtCpuFusedInsn *widen = square ? &prog.insns[operand->a] : operand;
            if (ins->wide && widen->code == CF_WIDEN && prog.insns[widen->a].code == CF_INPUT &&
                prog.insns[widen->a].layout == CF_MATRIX) {
                ins->wide_sum_input = widen->a + 1;
                ins->wide_sum_square = square;
            }
        } else {
            bool binary = code <= CF_DIV;
            bool activation = code >= CF_EXP && code <= CF_GELU;
            if (nf != (binary ? 4 : 3) || !rt_parse_u64(fields[1], &a) || a >= (uint64_t)i ||
                !rt_parse_u64(fields[nf - 1], &layout) || layout > CF_MATRIX) goto bad;
            unsigned needed = prog.insns[a].layout;
            ins->a = (uint8_t)a;
            ins->tiles = prog.insns[a].tiles;
            ins->wide = prog.insns[a].wide;
            if (binary) {
                if (!rt_parse_u64(fields[2], &b) || b >= (uint64_t)i || prog.insns[b].wide != ins->wide) goto bad;
                ins->b = (uint8_t)b;
                needed |= prog.insns[b].layout;
                ins->tiles |= prog.insns[b].tiles;
            }
            if (code == CF_WIDEN || code == CF_NARROW) {
                if (ins->wide != (code == CF_NARROW)) goto bad;
                ins->wide = !ins->wide;
            }
            if ((needed & layout) != needed || (activation && (ins->wide || (layout == CF_ROW && prog.rows >= 16))))
                goto bad;
            ins->layout = (uint8_t)layout;
            if (layout & CF_COL) {
                if (!(prog.insns[a].layout & CF_COL)) prog.insns[a].splat = true;
                if (binary && !(prog.insns[ins->b].layout & CF_COL)) prog.insns[ins->b].splat = true;
            }
        }
        if (ins->layout & CF_COL)
            ins->tiles |= UINT32_C(1) << i;
        else
            prog.row_insns[prog.n_row_insns++] = (uint8_t)i;
    }
    unsigned out = prog.insns[prog.count - 1].layout;
    if (prog.insns[prog.count - 1].wide || (out != CF_MATRIX && !(prog.rows == 1 && out == CF_COL))) goto bad;
    op->cpu_fused = malloc(sizeof(prog));
    if (!op->cpu_fused) {
        snprintf(errbuf, errsz, "could not allocate CPU fused program");
        return false;
    }
    *op->cpu_fused = prog;
    op->kind = POP_CPU_FUSED;
    return true;
bad:
    snprintf(errbuf, errsz, "invalid CPU_FUSED program");
    return false;
}

/* CR3-W1 begin */
/* ALLOC <dtype> <numel> [UNINIT|ZERO_ONCE]: allocates a plan register. Default (dims[1]=0) zeroes
 * on every run; UNINIT (dims[1]=1) skips zeroing; ZERO_ONCE (dims[1]=2) binds a plan-owned
 * persistent dscratch buffer on CUDA that is zeroed before capture (zero memset nodes inside the
 * CUDA Graph) and re-zeroed whenever marked dirty on error/abort (falling back to normal pooled
 * zero-init on eager or caller-captured runs). Kernels consuming a ZERO_ONCE buffer MUST restore
 * any read-before-write scratch state (such as self-resetting Last-CTA atomic counters) back to
 * zero before returning so consecutive CUDA Graph replays remain deterministic. Byte size overflow
 * is rejected at PLAN_CREATE. */
static bool rt_plan_parse_alloc(const RtState *st, char **toks, int ntoks, RtPlanOp *op, char *errbuf, size_t errsz) {
    size_t nbytes = 0, es = 0;
    if ((ntoks != 3 && ntoks != 4) || !rt_parse_dtype(toks[1], &op->dtype) || (es = rt_dtype_size(op->dtype)) == 0 ||
        !rt_parse_i64(toks[2], &op->dims[0]) || op->dims[0] < 0 ||
        __builtin_mul_overflow((size_t)op->dims[0], es, &nbytes) || nbytes > RT_MAX_SLOT_BYTES) {
        snprintf(errbuf, errsz, "bad plan ALLOC (expects ALLOC <dtype> <numel> [UNINIT|ZERO_ONCE])");
        return false;
    }
    if (ntoks == 4) {
        if (strcmp(toks[3], "UNINIT") == 0) {
            op->dims[1] = 1;
        } else if (strcmp(toks[3], "ZERO_ONCE") == 0) {
            op->dims[1] = 2;
            if (st && st->is_cuda && op->dims[0] > 0) {
                op->dscratch = (RtCudaScratch *)calloc(1, sizeof(RtCudaScratch));
                if (!op->dscratch) {
                    snprintf(errbuf, errsz, "OOM");
                    return false;
                }
            }
        } else {
            snprintf(errbuf, errsz, "bad plan ALLOC flag (expected UNINIT or ZERO_ONCE)");
            return false;
        }
    }
    op->kind = POP_ALLOC;
    return true;
}

/* TOPK_F32 <scores> <B> <N> <K> <idx-reg>: the indices land in a plan register (normally an ALLOC
 * i64[B*K]) so the op never writes a caller tensor and stays CUDA-Graph capturable. */
static bool rt_plan_parse_topk(const RtState *st, char **toks, int ntoks, int n_inputs, int cur_op, int *last_use,
                               RtPlanOp *op, char *errbuf, size_t errsz) {
    int64_t bn = 0, bk = 0;
    if (ntoks != 6 ||
        !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
        !rt_parse_i64(toks[2], &op->dims[0]) || !rt_parse_i64(toks[3], &op->dims[1]) ||
        !rt_parse_i64(toks[4], &op->dims[2]) ||
        !rt_plan_parse_ref(toks[5], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz)) {
        if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan TOPK_F32");
        return false;
    }
    if (op->refs[1].kind != REF_REG) {
        snprintf(errbuf, errsz, "plan TOPK_F32 indices must be a plan register (r:<i>, e.g. ALLOC i64 B*K)");
        return false;
    }
    if (op->refs[0].kind == REF_REG && op->refs[0].idx == op->refs[1].idx) {
        snprintf(errbuf, errsz, "plan TOPK_F32 scores and indices registers must be distinct");
        return false;
    }
    if (op->dims[0] < 0 || op->dims[1] < 0 || op->dims[2] < 0 || op->dims[2] > op->dims[1] ||
        op->dims[1] > INT32_MAX || op->dims[0] > INT32_MAX ||
        __builtin_mul_overflow(op->dims[0], op->dims[1], &bn) || __builtin_mul_overflow(op->dims[0], op->dims[2], &bk)) {
        snprintf(errbuf, errsz, "plan TOPK_F32 needs 0 <= K <= N < 2^31");
        return false;
    }
    if (st->is_cuda && op->dims[2] > RT_TOPK_CUDA_MAX_K) {
        snprintf(errbuf, errsz, "CUDA plan TOPK_F32 supports K <= %d", RT_TOPK_CUDA_MAX_K);
        return false;
    }
    op->kind = POP_TOPK_F32;
    return true;
}

/* Wraps a plan-owned persistent CUDA device buffer in a borrowed slot (is_external=true,
 * ext_free_fn=NULL) so rt_free_slot_idx releases the slot without recycling or freeing dev_ptr. */
static int rt_alloc_borrowed_cuda_slot(RtState *st, RtDtype dt, int64_t numel, size_t nbytes,
                                       CUdeviceptr dev_ptr, uint64_t *out_h, char *errbuf, size_t errsz) {
    int slot = st->free_slot_head ? st->free_slot_head : st->last_new_slot + 1;
    if (slot >= RT_MAX_SLOTS) {
        snprintf(errbuf, errsz, "slot table full");
        return -1;
    }
    RtSlot *s = &st->slots[slot];
    if (st->free_slot_head) st->free_slot_head = s->next_free;
    else st->last_new_slot = slot;
    s->gen = rt_advance_gen(s->gen == 0 ? st->handle_seed : s->gen);
    s->in_use = true;
    s->epoch = st->epoch_depth;
    s->dtype = dt;
    s->numel = numel;
    s->nbytes = nbytes;
    s->alloc_bytes = 0;
    s->is_cuda = true;
    s->is_kv_pool = false;
    s->is_vocab = false;
    s->arena_owned = false;
    s->is_mmap = false;
    s->mmap_writable = false;
    s->host_ptr = NULL;
    s->dev_ptr = dev_ptr;
    s->last_use_epoch = st->comp_epoch ? st->comp_epoch : 1u;
    s->flash_delta_ready = 0;
    s->flash_delta_o_ptr = 0;
    s->flash_delta_do_ptr = 0;
    s->flash_delta_self_ptr = 0;
    s->is_metal = false;
    s->metal_handle = 0;
    s->is_external = true;
    s->ext_free_fn = NULL;
    s->ext_free_ctx = NULL;
    s->dl_pin = NULL;
    st->active_handles++;
    st->active_bytes += nbytes;
    if (st->active_bytes > st->peak_bytes) st->peak_bytes = st->active_bytes;
    if (out_h) *out_h = rt_make_handle(slot, s->gen);
    return slot;
}

/* Re-zeroes every POP_ALLOC ZERO_ONCE persistent dscratch buffer on CUDA OUTSIDE graph capture
 * (after warm-up sync, before cuStreamBeginCapture_v2) so the captured graph needs 0 memset nodes
 * and starts its first launch with a guaranteed all-zero scratch buffer. */
static bool rt_plan_zero_once_reset(RtState *st, RtCompiledPlan *pl) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing || !pl || !pl->ops || !pl->has_zero_once)
        return true;
    bool any = false;
    char ec[64] = {0}, eb[128] = {0};
    for (int i = 0; i < pl->n_ops; ++i) {
        RtPlanOp *op = &pl->ops[i];
        if (op->kind != POP_ALLOC || op->dims[1] != 2 || op->dims[0] <= 0 || !op->dscratch) continue;
        size_t es = rt_dtype_size(op->dtype);
        size_t nbytes = 0;
        if (es == 0 || __builtin_mul_overflow((size_t)op->dims[0], es, &nbytes) || nbytes > RT_MAX_SLOT_BYTES) {
            op->dscratch->dirty = true;
            pl->zero_once_dirty = true;
            return false;
        }
        bool odd_half = (op->dtype == DT_BF16 || op->dtype == DT_F16) && ((op->dims[0] & 1) != 0);
        size_t zbytes = nbytes + (odd_half ? 2u : 0u);
        bool fresh = false;
        if (!rt_cuda_scratch_ensure(st, op->dscratch, zbytes, &fresh, ec, eb, sizeof(eb))) {
            op->dscratch->dirty = true;
            pl->zero_once_dirty = true;
            return false;
        }
        if (st->cu.cuMemsetD8Async(op->dscratch->ptr, 0, zbytes, st->cu.stream) != CUDA_SUCCESS) {
            op->dscratch->dirty = true;
            pl->zero_once_dirty = true;
            return false;
        }
        op->dscratch->dirty = false;
        any = true;
    }
    if (any && rt_cuda_sync(st) != CUDA_SUCCESS) {
        rt_plan_scratch_mark_dirty(pl);
        return false;
    }
    pl->zero_once_dirty = false;
    return true;
}

/* Executes ALLOC: default (dims[1]=0) zero-fills every run; UNINIT (dims[1]=1) skips zeroing;
 * ZERO_ONCE (dims[1]=2) uses plan-owned op->dscratch during plan warm-up/capture (0 memset nodes
 * recorded in CUDA Graphs) and normal pooled zero-init on eager or caller-captured runs. */
static bool rt_plan_exec_alloc(RtState *st, const RtPlanOp *op, uint64_t *out_h,
                               char *errcode, char *errbuf, size_t errsz) {
    if (op->dims[1] == 2 && st->is_cuda && op->dims[0] > 0 && op->dscratch &&
        (st->plan_warmup_dry || (st->cu.is_capturing && st->plan_own_capture))) {
        size_t es = rt_dtype_size(op->dtype);
        size_t nbytes = 0;
        if (es == 0 || __builtin_mul_overflow((size_t)op->dims[0], es, &nbytes) || nbytes > RT_MAX_SLOT_BYTES) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "plan ALLOC ZERO_ONCE byte size overflow");
            return false;
        }
        bool odd_half = (op->dtype == DT_BF16 || op->dtype == DT_F16) && ((op->dims[0] & 1) != 0);
        size_t zbytes = nbytes + (odd_half ? 2u : 0u);
        if (st->plan_warmup_dry && !st->cu.is_capturing) {
            bool fresh = false;
            if (!rt_cuda_scratch_ensure(st, op->dscratch, zbytes, &fresh, errcode, errbuf, errsz)) {
                op->dscratch->dirty = true;
                return false;
            }
            if (fresh || op->dscratch->dirty) {
                if (st->cu.cuMemsetD8Async(op->dscratch->ptr, 0, zbytes, st->cu.stream) != CUDA_SUCCESS) {
                    op->dscratch->dirty = true;
                    strcpy(errcode, "ERR_CUDA");
                    snprintf(errbuf, errsz, "plan ALLOC ZERO_ONCE initial zero fill failed");
                    return false;
                }
                op->dscratch->dirty = false;
            }
        } else {
            if (!op->dscratch->ptr || op->dscratch->bytes < zbytes || op->dscratch->dirty) {
                strcpy(errcode, "ERR_CUDA");
                snprintf(errbuf, errsz, "plan ALLOC ZERO_ONCE scratch not prepared before capture");
                return false;
            }
        }
        int bslot = rt_alloc_borrowed_cuda_slot(st, op->dtype, op->dims[0], nbytes,
                                                op->dscratch->ptr, out_h, errbuf, errsz);
        if (bslot < 0) {
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
            return false;
        }
        return true;
    }
    bool zero_init = (op->dims[1] != 1);
    int slot = rt_alloc_slot_ex(st, op->dtype, op->dims[0], zero_init, out_h, errbuf, errsz);
    if (slot < 0) {
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    RtSlot *s = &st->slots[slot];
    if (zero_init && st->is_cuda && s->nbytes > 0 &&
        st->cu.cuMemsetD8Async(s->dev_ptr, 0, s->nbytes, st->cu.stream) != CUDA_SUCCESS) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        rt_free_slot_idx(st, slot);
        *out_h = 0;
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "plan ALLOC zero fill failed");
        return false;
    }
    return true;
}

/* Executes TOPK_F32 on the session backend; the index register must still be live. */
static bool rt_plan_exec_topk(RtState *st, const RtPlanOp *op, const uint64_t *reg_h, RtSlot *const *in_slots,
                              uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sx = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
    RtSlot *si = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
    if (!sx || !si || !si->in_use) {
        strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
    }
    if (st->is_cuda) return rt_cuda_topk_f32(st, sx, op->dims[0], op->dims[1], op->dims[2], si, out_h, errcode, errbuf, errsz);
    return rt_op_topk_f32(st, sx, op->dims[0], op->dims[1], op->dims[2], si, out_h, errcode, errbuf, errsz);
}
/* CR3-W1 end */

/* CR10-W1 / CR12-W2 begin */
/* Parses "LT_GEMM ep A B bias|none M N K ta tb [odt]" (forward epilogues + bgradb),
 * "LT_GEMM drelu_bgrad A B dbias aux M N K ta tb [odt]", and
 * "LT_GEMM_ACC ep A B bias|none C_in M N K ta tb [odt]" (forward epilogues, beta=1.0). */
static bool rt_plan_parse_lt_gemm(RtState *st, char **toks, int ntoks, int n_inputs, int cur_op, int *last_use,
                                  RtPlanOp *op, char *errbuf, size_t errsz) {
    bool is_acc = strcmp(toks[0], "LT_GEMM_ACC") == 0;
    int tf32 = 0;
    RtLtEpilogue ep = ntoks >= 2 ? rt_lt_parse_epilogue_ex(toks[1], &tf32) : (RtLtEpilogue)0;
    bool is_fwd = rt_lt_ep_forward(ep);
    bool is_bgradb = !is_acc && ep == RT_LT_BGRADB;
    bool is_drelu = !is_acc && ep == RT_LT_DRELU_BGRAD;
    int base_toks = (is_acc || is_drelu) ? 11 : 10;
    int dim_off = (is_acc || is_drelu) ? 6 : 5;
    if (!(is_fwd || is_bgradb || is_drelu) || (ntoks != base_toks && ntoks != base_toks + 1) ||
        strlen(toks[1]) >= sizeof(op->sub_op) ||
        !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
        !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
        !rt_plan_parse_opt_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
        (is_acc && !rt_plan_parse_ref(toks[5], n_inputs, cur_op, last_use, &op->refs[3], errbuf, errsz)) ||
        (is_drelu && !rt_plan_parse_ref(toks[5], n_inputs, cur_op, last_use, &op->refs[4], errbuf, errsz)) ||
        !rt_parse_i64(toks[dim_off], &op->dims[0]) || !rt_parse_i64(toks[dim_off + 1], &op->dims[1]) ||
        !rt_parse_i64(toks[dim_off + 2], &op->dims[2]) || !rt_parse_i64(toks[dim_off + 3], &op->dims[3]) ||
        !rt_parse_i64(toks[dim_off + 4], &op->dims[4]) ||
        (ntoks == base_toks + 1 && !rt_parse_dtype(toks[base_toks], &op->dtype)) ||
        (ntoks == base_toks + 1 && op->dtype != DT_F32 && op->dtype != DT_BF16 && op->dtype != DT_F16)) {
        if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan %s", toks[0]);
        return false;
    }
    if (op->dims[0] <= 0 || op->dims[1] <= 0 || op->dims[2] <= 0 || op->dims[0] > INT_MAX ||
        op->dims[1] > INT_MAX || op->dims[2] > INT_MAX || (op->dims[3] & ~INT64_C(1)) || (op->dims[4] & ~INT64_C(1)) ||
        rt_lt_ep_takes_bias(ep) != (op->refs[2].kind != REF_NONE)) {
        snprintf(errbuf, errsz, "bad plan %s: positive M/N/K, 0/1 transposes, bias iff epilogue takes one", toks[0]);
        return false;
    }
    if ((is_bgradb || is_drelu) && op->refs[2].kind == REF_INPUT) {
        snprintf(errbuf, errsz, "plan %s: in-place dbias operand must be h: or r:, not p:", toks[0]);
        return false;
    }
    if (!(op->lt_route = (int *)calloc(1, sizeof(int))) ||
        (st->is_cuda && !(op->dscratch = (RtCudaScratch *)calloc(1, sizeof(RtCudaScratch))))) {
        free(op->lt_route);
        op->lt_route = NULL;
        snprintf(errbuf, errsz, "plan %s state allocation failed", toks[0]);
        return false;
    }
    op->kind = POP_LT_GEMM;
    op->dims[5] = (int64_t)ep;
    op->dims[6] = tf32;
    op->dims[7] = ntoks == base_toks + 1;
    strcpy(op->sub_op, toks[1]);
    return true;
}

/* Widens element i of a host f32 / bf16 / f16 buffer. */
static inline float rt_plan_lt_widen(const RtSlot *s, int64_t i) {
    if (s->dtype == DT_BF16) return rt_bf16_to_f32(((const uint16_t *)s->host_ptr)[i]);
    if (s->dtype == DT_F16) return rt_f16_to_f32(((const uint16_t *)s->host_ptr)[i]);
    return ((const float *)s->host_ptr)[i];
}

/* Stores float x into element i of a host f32 / bf16 / f16 buffer. */
static inline void rt_plan_lt_store(RtSlot *s, int64_t i, float x) {
    if (s->dtype == DT_BF16) ((uint16_t *)s->host_ptr)[i] = rt_f32_to_bf16(x);
    else if (s->dtype == DT_F16) ((uint16_t *)s->host_ptr)[i] = rt_f32_to_f16(x);
    else ((float *)s->host_ptr)[i] = x;
}

/* Exact CPU reference of POP_LT_GEMM / LT_GEMM_ACC (forward epilogues, optional C_in, bgradb, drelu_bgrad). */
static bool rt_plan_lt_gemm_cpu(RtState *st, RtLtEpilogue ep, const RtSlot *a, const RtSlot *b, RtSlot *bias,
                                const RtSlot *c_in, const RtSlot *aux, RtDtype odt, int64_t M, int64_t N, int64_t K,
                                bool ta, bool tb, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    int64_t mn = 0;
    bool is_bgrad = ep == RT_LT_BGRADB || ep == RT_LT_DRELU_BGRAD;
    bool need_aux = ep == RT_LT_DRELU_BGRAD;
    if (!a || !b || a->is_cuda || b->is_cuda || a->dtype != b->dtype ||
        (a->dtype != DT_F32 && a->dtype != DT_BF16 && a->dtype != DT_F16) ||
        (bias && (bias->is_cuda || (bias->dtype != DT_F32 && bias->dtype != DT_BF16 && bias->dtype != DT_F16))) ||
        (c_in && (c_in->is_cuda || (c_in->dtype != DT_F32 && c_in->dtype != DT_BF16 && c_in->dtype != DT_F16))))
        return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE", "LT_GEMM needs matching f32 / bf16 / f16 host A and B");
    if (rt_lt_ep_takes_bias(ep) != (bias != NULL) || (c_in && !rt_lt_ep_forward(ep)) ||
        (need_aux != (aux != NULL)) ||
        (is_bgrad && (bias == a || bias == b || bias == aux || bias->is_kv_pool ||
                      rt_slot_is_readonly(bias))) ||
        (bias && bias->numel < N) || __builtin_mul_overflow(M, N, &mn) || (c_in && c_in->numel < mn))
        return rt_op_err(errcode, errbuf, errsz, "SHAPE_MISMATCH", "LT_GEMM bias / shape mismatch");
    int64_t aux_ld = need_aux ? ((N + 127) & ~INT64_C(127)) : 0;
    int64_t aux_len = 0;
    if (need_aux && (aux->is_cuda || aux->dtype != DT_U8 ||
                     __builtin_mul_overflow(M, aux_ld / 8, &aux_len) || aux->numel < aux_len))
        return rt_op_err(errcode, errbuf, errsz, "SHAPE_MISMATCH", "LT_GEMM drelu_bgrad aux mismatch");
    int oslot = rt_alloc_slot_ex(st, odt, mn, false, out_h, errbuf, errsz);
    if (oslot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    uint64_t g_h = 0;
    if (!rt_gemm2_op(st, a, b, M, N, K, ta, tb, &g_h, errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, oslot);
        *out_h = 0;
        return false;
    }
    const RtSlot *g = &st->slots[rt_handle_slot(g_h)];
    RtSlot *out = &st->slots[oslot];
    if (is_bgrad) {
        rt_wpack_invalidate_slot(st, rt_make_handle((int)(bias - st->slots), bias->gen), bias->host_ptr);
    }
    if (ep == RT_LT_BGRADB) {
        for (int64_t i = 0; i < mn; ++i) rt_plan_lt_store(out, i, rt_plan_lt_widen(g, i));
        for (int64_t c = 0; c < N; ++c) {
            float acc = 0.0f;
            for (int64_t k = 0; k < K; ++k) acc += rt_plan_lt_widen(b, tb ? c * K + k : k * N + c);
            rt_plan_lt_store(bias, c, acc);
        }
    } else if (ep == RT_LT_DRELU_BGRAD) {
        const uint8_t *mask = (const uint8_t *)aux->host_ptr;
        int64_t row_bytes = aux_ld / 8;
        for (int64_t c = 0; c < N; ++c) {
            float acc = 0.0f;
            for (int64_t r = 0; r < M; ++r) {
                int64_t i = r * N + c;
                bool keep = ((mask[r * row_bytes + (c >> 3)] >> (c & 7)) & 1) != 0;
                float x = keep ? rt_plan_lt_widen(g, i) : 0.0f;
                rt_plan_lt_store(out, i, x);
                acc += x;
            }
            rt_plan_lt_store(bias, c, acc);
        }
    } else {
        RtGemmEpiAct act = rt_pr_lt_epi_act(ep);
        for (int64_t r = 0; r < M; ++r) {
            for (int64_t c = 0; c < N; ++c) {
                int64_t i = r * N + c;
                float x = rt_plan_lt_widen(g, i);
                if (bias) x = x + rt_plan_lt_widen(bias, c);
                if (c_in) x = x + rt_plan_lt_widen(c_in, i);
                if (act == RT_EPI_RELU) x = rt_relu_f32(x);
                else if (act == RT_EPI_SILU) x = rt_silu_f32(x);
                else if (act == RT_EPI_GELU_TANH) x = rt_gelu_tanh_f32(x);
                rt_plan_lt_store(out, i, x);
            }
        }
    }
    rt_free_slot_idx(st, rt_handle_slot(g_h));
    return true;
}

/* Runs one POP_LT_GEMM / LT_GEMM_ACC op on the session backend. */
static bool rt_plan_exec_lt_gemm(RtState *st, const RtPlanOp *op, const uint64_t *reg_h, RtSlot *const *in_slots,
                                 uint64_t *out_h, bool *mutated_ext, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sa = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
    RtSlot *sb = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
    RtSlot *sbias = op->refs[2].kind == REF_NONE ? NULL : rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
    RtSlot *scin = op->refs[3].kind == REF_NONE ? NULL : rt_plan_resolve_slot(st, &op->refs[3], reg_h, in_slots);
    RtSlot *saux = op->refs[4].kind == REF_NONE ? NULL : rt_plan_resolve_slot(st, &op->refs[4], reg_h, in_slots);
    if (!sa || !sb || (op->refs[2].kind != REF_NONE && !sbias) ||
        (op->refs[3].kind != REF_NONE && !scin) || (op->refs[4].kind != REF_NONE && !saux)) {
        strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
    }
    RtLtEpilogue ep = (RtLtEpilogue)op->dims[5];
    bool ok = st->is_cuda
        ? rt_cuda_op_lt_gemm(st, ep, (int)op->dims[6], op->dtype, sa, sb, sbias, scin, saux, op->dims[7] != 0,
                             op->dims[0], op->dims[1], op->dims[2], op->dims[3] != 0, op->dims[4] != 0,
                             op->lt_route, op->dscratch, out_h, errcode, errbuf, errsz)
        : rt_plan_lt_gemm_cpu(st, ep, sa, sb, sbias, scin, saux, op->dims[7] ? op->dtype : sa->dtype,
                              op->dims[0], op->dims[1], op->dims[2], op->dims[3] != 0, op->dims[4] != 0,
                              out_h, errcode, errbuf, errsz);
    if (ok && mutated_ext && rt_plan_op_mutates_ext(op) && !(st->is_cuda && (st->cu.is_capturing || st->plan_warmup_dry)))
        *mutated_ext = true;
    return ok;
}
/* CR10-W1 / CR12-W2 end */

/* CR11-W3 begin */
/* True for the guard plan verbs. */
static bool rt_plan_is_og_verb(const char *v) {
    return strcmp(v, "GRAD_FINITE_INIT") == 0 || strcmp(v, "GRAD_FINITE_CHECK") == 0 ||
           strcmp(v, "ADAMW_STEP_GUARDED") == 0 || strcmp(v, "ROWWISE_ADAGRAD_GUARDED") == 0 ||
           strcmp(v, "GRAD_GUARD_STEP_ADVANCE") == 0;
}

/* Parses n operand refs toks[0..n) into op->refs[first..). */
static bool rt_plan_og_refs(char **toks, int n, int first, int n_inputs, int cur_op, int *last_use, RtPlanOp *op,
                            char *errbuf, size_t errsz) {
    for (int i = 0; i < n; ++i)
        if (!rt_plan_parse_ref(toks[i], n_inputs, cur_op, last_use, &op->refs[first + i], errbuf, errsz)) return false;
    return true;
}

/* Parses the optional trailing inv_scale token (ref or literal) of a guarded optimizer line. */
static bool rt_plan_og_inv(const char *tok, int slot, int n_inputs, int cur_op, int *last_use, RtPlanOp *op,
                           char *errbuf, size_t errsz) {
    if (rt_og_is_ref_tok(tok)) return rt_plan_parse_ref(tok, n_inputs, cur_op, last_use, &op->refs[slot], errbuf, errsz);
    return rt_og_parse_inv_lit(tok, op->og_cfg);
}

/* ADAMW_STEP_GUARDED p g m v flag lr b1 b2 eps wd step|state [inv] / ROWWISE_ADAGRAD_GUARDED w g sum flag V D lr
 * wd eps [inv] / GRAD_GUARD_STEP_ADVANCE flag state b1 b2: refs, literals and their range checks. */
static bool rt_plan_og_parse_opt(char **toks, int ntoks, int n_inputs, int cur_op, int *last_use, RtPlanOp *op,
                                 char *errbuf, size_t errsz) {
    RtOgCfg *c = op->og_cfg;
    if (op->kind == POP_ADAMW_GUARDED) {
        if ((ntoks != 12 && ntoks != 13) || !rt_plan_og_refs(toks + 1, 5, 0, n_inputs, cur_op, last_use, op, errbuf, errsz) ||
            !rt_og_parse_adam_scalars(toks + 6, c) ||
            (rt_og_is_ref_tok(toks[11]) ? !rt_plan_parse_ref(toks[11], n_inputs, cur_op, last_use, &op->refs[5], errbuf, errsz)
                                       : !rt_parse_i64(toks[11], &c->step)) ||
            (ntoks == 13 && !rt_plan_og_inv(toks[12], 6, n_inputs, cur_op, last_use, op, errbuf, errsz)))
            return false;
        if (!rt_og_adam_cfg_ok(c) || (op->refs[5].kind == REF_NONE && (c->step < 1 || c->step > RT_OG_MAX_STATIC_STEP)))
            return false;
        rt_og_prepare_bias(c, op->refs[5].kind != REF_NONE);
        return rt_og_bias_ok(c);
    }
    if (op->kind == POP_ADAGRAD_GUARDED) {
        if ((ntoks != 10 && ntoks != 11) || !rt_plan_og_refs(toks + 1, 4, 0, n_inputs, cur_op, last_use, op, errbuf, errsz) ||
            !rt_og_parse_adagrad_scalars(toks + 5, c) ||
            (ntoks == 11 && !rt_plan_og_inv(toks[10], 4, n_inputs, cur_op, last_use, op, errbuf, errsz)))
            return false;
        return rt_og_adagrad_cfg_ok(c) && c->V >= 0 && c->D > 0 && c->D <= INT32_MAX;
    }
    if (ntoks != 5 || !rt_plan_og_refs(toks + 1, 2, 0, n_inputs, cur_op, last_use, op, errbuf, errsz) ||
        !rt_og_f64(toks[3], &c->beta1) || !rt_og_f64(toks[4], &c->beta2))
        return false;
    return c->beta1 >= 0.0 && c->beta1 < 1.0 && c->beta2 >= 0.0 && c->beta2 < 1.0;
}

/* Parses one guard plan line. In-place operands must be resident handles or plan registers: a plan input
 * is a per-run snapshot (a staged copy under CUDA Graph replay), so an update to it would be lost. */
static bool rt_plan_parse_og(char **toks, int ntoks, int n_inputs, int cur_op, int *last_use, RtPlanOp *op,
                             char *errbuf, size_t errsz) {
    const char *v = toks[0];
    bool ok;
    if (strcmp(v, "GRAD_FINITE_INIT") == 0) {
        op->kind = POP_GRAD_FINITE_INIT;
        ok = ntoks == 2 && rt_plan_og_refs(toks + 1, 1, 0, n_inputs, cur_op, last_use, op, errbuf, errsz);
    } else if (strcmp(v, "GRAD_FINITE_CHECK") == 0) {
        op->kind = POP_GRAD_FINITE_CHECK;
        ok = ntoks == 3 && rt_plan_og_refs(toks + 1, 2, 0, n_inputs, cur_op, last_use, op, errbuf, errsz);
    } else {
        op->kind = strcmp(v, "ADAMW_STEP_GUARDED") == 0      ? POP_ADAMW_GUARDED
                   : strcmp(v, "ROWWISE_ADAGRAD_GUARDED") == 0 ? POP_ADAGRAD_GUARDED
                                                                : POP_GUARD_STEP_ADVANCE;
        if (!(op->og_cfg = (RtOgCfg *)calloc(1, sizeof(RtOgCfg)))) {
            snprintf(errbuf, errsz, "plan %s state allocation failed", v);
            return false;
        }
        ok = rt_plan_og_parse_opt(toks, ntoks, n_inputs, cur_op, last_use, op, errbuf, errsz);
    }
    unsigned mask = rt_plan_inplace_mask(op->kind);
    for (int r = 0; ok && r < 8; ++r)
        if ((mask & (1u << r)) && op->refs[r].kind == REF_INPUT) {
            snprintf(errbuf, errsz, "plan %s: in-place operand %d must be an h: handle or r: register, not p:", v, r);
            ok = false;
        }
    if (!ok && !errbuf[0]) snprintf(errbuf, errsz, "bad plan %s operands or hyperparameters", v);
    if (!ok) {
        free(op->og_cfg);
        op->og_cfg = NULL;
    }
    return ok;
}

/* Runs one guard op; a guarded update of a caller tensor that executed marks the run as mutating. */
static bool rt_plan_exec_og(RtState *st, const RtPlanOp *op, const uint64_t *reg_h, RtSlot *const *in_slots,
                            uint64_t *out_h, bool *mutated_ext, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[8] = {0};
    for (int r = 0; r < 8; ++r) {
        if (op->refs[r].kind == REF_NONE) continue;
        if (!(s[r] = rt_plan_resolve_slot(st, &op->refs[r], reg_h, in_slots)))
            return rt_og_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale handle");
    }
    bool ok;
    if (op->kind == POP_GRAD_FINITE_INIT) {
        ok = rt_og_finite_init(st, s[0], out_h, errcode, errbuf, errsz);
    } else if (op->kind == POP_GRAD_FINITE_CHECK) {
        ok = rt_og_finite_check(st, s[0], s[1], out_h, errcode, errbuf, errsz);
    } else if (op->kind == POP_ADAMW_GUARDED) {
        RtOgAdamArgs a = {s[0], s[1], s[2], s[3], s[4], s[5], s[6]};
        ok = rt_og_adamw(st, &a, op->og_cfg, out_h, errcode, errbuf, errsz);
    } else if (op->kind == POP_ADAGRAD_GUARDED) {
        RtOgAdagradArgs a = {s[0], s[1], s[2], s[3], s[4]};
        ok = rt_og_adagrad(st, &a, op->og_cfg, out_h, errcode, errbuf, errsz);
    } else {
        ok = rt_og_step_advance(st, s[0], s[1], op->og_cfg->beta1, op->og_cfg->beta2, out_h, errcode, errbuf, errsz);
    }
    /* Only an executed (not recorded, not warm-up) update mutates caller state. */
    if (ok && mutated_ext && rt_plan_op_mutates_ext(op) && !(st->is_cuda && (st->cu.is_capturing || st->plan_warmup_dry)))
        *mutated_ext = true;
    return ok;
}
/* CR11-W3 end */

/* -------------------------------------------------------------------------
 * Multi-Tensor Fused AdamW (POP_ADAMW_MULTI / ADAMW_MULTI_STEP) + TF32 Plan Invalidation
 *
 * Updates K (param, grad, m, v) f32 tuples + GPU-resident step state in ONE
 * kernel launch (reusing alien_optim_adamw_f32 from rt_cuda_optim.h), with
 * zero per-replay H2D copies inside captured PLAN_RUN CUDA Graphs.
 * ------------------------------------------------------------------------- */

/* Invalidates live captured CUDA Graphs and POP_LT_GEMM route memos across all
 * compiled plans when SET_TF32 toggles st->tf32. */
static void rt_plan_on_tf32_change(RtState *st) {
    if (!st) return;
    for (int i = 1; i < RT_MAX_PLANS; ++i) {
        RtCompiledPlan *pl = st->plans[i];
        if (!pl) continue;
        (void)rt_plan_cg_destroy(st, pl);
        for (int j = 0; pl->ops && j < pl->n_ops; ++j) {
            if (pl->ops[j].lt_route) *pl->ops[j].lt_route = 0;
        }
    }
}

typedef struct {
    uint64_t base;
    uint64_t end;
    bool is_write;
} RtAdamwSpan;

static int rt_adamw_span_cmp(const void *a, const void *b) {
    const RtAdamwSpan *sa = (const RtAdamwSpan *)a;
    const RtAdamwSpan *sb = (const RtAdamwSpan *)b;
    if (sa->base != sb->base) return sa->base < sb->base ? -1 : 1;
    if (sa->end != sb->end) return sa->end < sb->end ? -1 : 1;
    return (int)sb->is_write - (int)sa->is_write;
}

static bool rt_adamw_multi_hyper_ok(double lr, double b1, double b2, double eps, double wd, uint32_t flags) {
    return (flags & ~RT_PLAN_ADAMW_MULTI_ALLOWED_FLAGS) == 0u &&
           isfinite(lr) && lr >= 0.0 &&
           b1 >= 0.0 && b1 < 1.0 &&
           b2 >= 0.0 && b2 < 1.0 &&
           isfinite(eps) && eps >= 0.0 &&
           isfinite(wd) && wd >= 0.0;
}

static bool rt_adamw_multi_validate_slots(RtState *st, RtSlot *state, uint64_t state_h, int k,
                                          RtSlot *const *slots, uint32_t flags,
                                          char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda) {
        if (state_h == 0 || !rt_optim_state_by_handle(st, state_h, NULL, errcode, errbuf, errsz))
            return false;
    } else {
        if (!state || state->is_cuda || state->dtype != DT_F32 ||
            state->numel < RT_OPTIM_STATE_LANES || !state->host_ptr) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "ADAMW_MULTI_STEP CPU state must be an f32[%d] slot", RT_OPTIM_STATE_LANES);
            return false;
        }
    }
    size_t max_spans = (size_t)k * 4u + 1u;
    RtAdamwSpan *spans = (RtAdamwSpan *)malloc(max_spans * sizeof(RtAdamwSpan));
    if (!spans) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "ADAMW_MULTI_STEP overlap check alloc failed");
        return false;
    }
    size_t ns = 0;
    uint64_t st_base = st->is_cuda ? (uint64_t)state->dev_ptr : (uint64_t)(uintptr_t)state->host_ptr;
    if (st->is_cuda && (st_base == 0 || (st_base & 15ULL) != 0ULL)) {
        free(spans);
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "ADAMW_MULTI_STEP state requires a 16-byte aligned CUDA buffer");
        return false;
    }
    spans[ns++] = (RtAdamwSpan){st_base, st_base + (uint64_t)state->nbytes, true};
    bool zg = (flags & RT_OPTIM_F_ZERO_GRAD) != 0;
    bool ok = true;
    for (int t = 0; t < k && ok; ++t) {
        RtSlot *sp = slots[t * 4 + 0];
        RtSlot *sg = slots[t * 4 + 1];
        RtSlot *sm = slots[t * 4 + 2];
        RtSlot *sv = slots[t * 4 + 3];
        if (!sp || !sg || !sm || !sv ||
            sp->is_cuda != st->is_cuda || sg->is_cuda != st->is_cuda ||
            sm->is_cuda != st->is_cuda || sv->is_cuda != st->is_cuda ||
            sp->dtype != DT_F32 || sg->dtype != DT_F32 || sm->dtype != DT_F32 || sv->dtype != DT_F32) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "ADAMW_MULTI_STEP tuple %d requires live f32 tensors on session backend", t);
            ok = false; break;
        }
        if (sp->numel != sg->numel || sp->numel != sm->numel || sp->numel != sv->numel) {
            strcpy(errcode, "SHAPE_MISMATCH");
            snprintf(errbuf, errsz, "ADAMW_MULTI_STEP tuple %d param/grad/m/v sizes differ", t);
            ok = false; break;
        }
        RtSlot *tu[4] = {sp, sg, sm, sv};
        for (int j = 0; j < 4; ++j) {
            if (tu[j]->nbytes == 0) continue;
            uint64_t b = st->is_cuda ? (uint64_t)tu[j]->dev_ptr : (uint64_t)(uintptr_t)tu[j]->host_ptr;
            if (b == 0) {
                strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "ADAMW_MULTI_STEP tuple %d has null buffer", t);
                ok = false; break;
            }
            if (st->is_cuda && (b & 15ULL) != 0ULL) {
                strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "ADAMW_MULTI_STEP tuple %d requires 16-byte aligned CUDA buffers", t);
                ok = false; break;
            }
            spans[ns++] = (RtAdamwSpan){b, b + (uint64_t)tu[j]->nbytes, (j != 1) || zg};
        }
    }
    if (ok && ns > 1) {
        qsort(spans, ns, sizeof(RtAdamwSpan), rt_adamw_span_cmp);
        uint64_t max_end = spans[0].end;
        uint64_t max_write_end = spans[0].is_write ? spans[0].end : 0;
        for (size_t i = 1; i < ns; ++i) {
            bool conflict = spans[i].is_write ? (spans[i].base < max_end) : (spans[i].base < max_write_end);
            if (conflict) {
                strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "ADAMW_MULTI_STEP updated tensor aliases another operand");
                ok = false; break;
            }
            if (spans[i].end > max_end) max_end = spans[i].end;
            if (spans[i].is_write && spans[i].end > max_write_end) max_write_end = spans[i].end;
        }
    }
    free(spans);
    return ok;
}

static bool rt_adamw_multi_build_desc(int k, RtSlot *const *slots, uint64_t **desc_out, size_t *bytes_out,
                                      uint64_t *blk_off_out, uint64_t *chunk_out, uint32_t *nblk_out,
                                      char *errcode, char *errbuf, size_t errsz) {
    uint64_t total = 0;
    for (int t = 0; t < k; ++t) total += (uint64_t)slots[t * 4]->numel;
    uint64_t chunk = (total <= 262144ULL) ? 4096ULL : 8192ULL;
    uint64_t nblk = 0;
    for (int t = 0; t < k; ++t) {
        uint64_t nc = ((uint64_t)slots[t * 4]->numel + chunk - 1ULL) / chunk;
        if (nc > 0xFFFFFFFFULL) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "ADAMW_MULTI_STEP tensor too large");
            return false;
        }
        nblk += nc;
    }
    bool dummy = (nblk == 0);
    if (dummy) nblk = 1;
    if (nblk > 0x7FFFFFFFULL) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "ADAMW_MULTI_STEP exceeds CTA grid limit");
        return false;
    }
    uint64_t tens_words = ((uint64_t)k + 1ULL) * 8ULL;
    uint64_t words = 8ULL + tens_words + nblk;
    size_t desc_bytes = (size_t)(words * 8ULL);
    uint64_t *buf = (uint64_t *)calloc((size_t)words, sizeof(uint64_t));
    if (!buf) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "ADAMW_MULTI_STEP descriptor alloc failed");
        return false;
    }
    uint64_t blk_off = (8ULL + tens_words) * 8ULL;
    buf[0] = RT_OPTIM_MAGIC | ((uint64_t)RT_OPTIM_KIND_ADAM << 32);
    buf[1] = (uint64_t)k;
    buf[2] = nblk;
    buf[3] = chunk;
    buf[4] = 8;
    buf[5] = 64;
    buf[6] = blk_off;
    double def_wd = -1.0;
    uint64_t b = 0;
    for (int t = 0; t < k; ++t) {
        uint64_t *e = buf + 8 + (size_t)t * 8;
        int64_t numel = slots[t * 4]->numel;
        e[0] = (uint64_t)numel;
        for (int j = 0; j < 4; ++j) e[1 + j] = (uint64_t)slots[t * 4 + j]->dev_ptr;
        memcpy(&e[6], &def_wd, sizeof(double));
        uint64_t nc = ((uint64_t)numel + chunk - 1ULL) / chunk;
        for (uint64_t c = 0; c < nc; ++c) buf[8 + tens_words + b++] = ((uint64_t)t << 32) | c;
    }
    memcpy(&buf[8 + (size_t)k * 8 + 6], &def_wd, sizeof(double));
    if (dummy) buf[8 + tens_words] = ((uint64_t)k << 32);
    *desc_out = buf;
    *bytes_out = desc_bytes;
    *blk_off_out = blk_off;
    *chunk_out = chunk;
    *nblk_out = (uint32_t)nblk;
    return true;
}

static void rt_adamw_multi_cpu(RtSlot *state, int k, RtSlot *const *slots,
                               double lr, double b1, double b2, double eps, double wd, uint32_t flags) {
    RtOptimStateImg img;
    memcpy(&img, state->host_ptr, sizeof(img));
    double lr_eff = (flags & RT_OPTIM_F_LR_FROM_STATE) ? img.lr : lr;
    double b1_pow = img.beta1_pow * b1;
    double b2_pow = img.beta2_pow * b2;
    float step_size = (float)(-(lr_eff / (1.0 - b1_pow)));
    float bc2s = (float)sqrt(1.0 - b2_pow);
    float omb1 = (float)(1.0 - b1);
    float neg_b1 = -(1.0f - omb1);
    bool small_lerp = fabsf(omb1) < 0.5f;
    float b2f = (float)b2;
    float omb2 = (float)(1.0 - b2);
    float epsf = (float)eps;
    bool has_wd = wd != 0.0;
    bool decoupled = (flags & RT_OPTIM_F_DECOUPLED) != 0;
    bool zg = (flags & RT_OPTIM_F_ZERO_GRAD) != 0;
    float wd_fac = decoupled ? (float)(1.0 - lr_eff * wd) : (float)wd;
    for (int t = 0; t < k; ++t) {
        float *P = (float *)slots[t * 4 + 0]->host_ptr;
        float *G = (float *)slots[t * 4 + 1]->host_ptr;
        float *M = (float *)slots[t * 4 + 2]->host_ptr;
        float *V = (float *)slots[t * 4 + 3]->host_ptr;
        int64_t n = slots[t * 4 + 0]->numel;
        for (int64_t i = 0; i < n; ++i) {
            float p = P[i], g = G[i], m = M[i], v = V[i];
            if (has_wd) {
                if (decoupled) p = p * wd_fac;
                else g = fmaf(wd_fac, p, g);
            }
            float diff = g - m;
            m = small_lerp ? fmaf(omb1, diff, m) : fmaf(diff, neg_b1, g);
            v = fmaf(omb2, g * g, v * b2f);
            float denom = sqrtf(v) / bc2s + epsf;
            p = fmaf(step_size, m / denom, p);
            P[i] = p; M[i] = m; V[i] = v;
            if (zg) G[i] = 0.0f;
        }
    }
    if (!(flags & RT_OPTIM_F_NO_ADVANCE)) {
        img.beta1_pow = b1_pow;
        img.beta2_pow = b2_pow;
        img.step += 1.0f;
        memcpy(state->host_ptr, &img, sizeof(img));
    }
}

/* Parses ADAMW_MULTI_STEP <state> <lr> <b1> <b2> <eps> <wd> <flags> <K> <p0> <g0> <m0> <v0> ... */
static bool rt_plan_parse_adamw_multi(RtState *st, char **toks, int ntoks, int n_inputs, int cur_op,
                                      int *last_use, RtPlanOp *op, bool *has_in_ref_out,
                                      char *errbuf, size_t errsz) {
    if (ntoks < 13) {
        snprintf(errbuf, errsz, "plan ADAMW_MULTI_STEP expects state lr b1 b2 eps wd flags K p0 g0 m0 v0 ...");
        return false;
    }
    RtPlanRef state_ref = {0};
    double lr = 0.0, b1 = 0.0, b2 = 0.0, eps = 0.0, wd = 0.0;
    uint64_t flags64 = 0;
    int k = 0;
    if (!rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &state_ref, errbuf, errsz) ||
        !rt_optim_parse_f64(toks[2], &lr) || !rt_optim_parse_f64(toks[3], &b1) ||
        !rt_optim_parse_f64(toks[4], &b2) || !rt_optim_parse_f64(toks[5], &eps) ||
        !rt_optim_parse_f64(toks[6], &wd) || !rt_parse_u64(toks[7], &flags64) ||
        !rt_parse_int(toks[8], &k) || k < 1 || k > RT_PLAN_ADAMW_MULTI_MAX_K ||
        ntoks != 9 + 4 * k || flags64 > UINT32_MAX ||
        !rt_adamw_multi_hyper_ok(lr, b1, b2, eps, wd, (uint32_t)flags64)) {
        if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan ADAMW_MULTI_STEP header or hyperparameters");
        return false;
    }
    if (state_ref.kind == REF_INPUT || (st->is_cuda && state_ref.kind != REF_HANDLE)) {
        snprintf(errbuf, errsz, "plan ADAMW_MULTI_STEP state must be a resident h: handle");
        return false;
    }
    bool zg = (((uint32_t)flags64) & RT_OPTIM_F_ZERO_GRAD) != 0;
    struct RtPlanAdamwMulti *am = (struct RtPlanAdamwMulti *)calloc(1, sizeof(*am));
    RtPlanRef *refs = (RtPlanRef *)calloc((size_t)k * 4u, sizeof(RtPlanRef));
    if (!am || !refs) {
        free(am); free(refs);
        snprintf(errbuf, errsz, "plan ADAMW_MULTI_STEP alloc failed");
        return false;
    }
    bool has_in_ref = false;
    for (int t = 0; t < k; ++t) {
        for (int j = 0; j < 4; ++j) {
            if (!rt_plan_parse_ref(toks[9 + t * 4 + j], n_inputs, cur_op, last_use, &refs[t * 4 + j], errbuf, errsz)) {
                free(am); free(refs);
                return false;
            }
            if (refs[t * 4 + j].kind == REF_INPUT) {
                if (j != 1 || zg) {
                    free(am); free(refs);
                    snprintf(errbuf, errsz, "plan ADAMW_MULTI_STEP updated operand cannot be p:");
                    return false;
                }
                has_in_ref = true;
            }
        }
    }
    if (st->is_cuda) {
        op->dscratch = (RtCudaScratch *)calloc(1, sizeof(RtCudaScratch));
        if (!op->dscratch) {
            free(am); free(refs);
            snprintf(errbuf, errsz, "plan ADAMW_MULTI_STEP scratch alloc failed");
            return false;
        }
    }
    am->state_ref = state_ref;
    am->k = k;
    am->refs = refs;
    am->lr = lr; am->beta1 = b1; am->beta2 = b2; am->eps = eps; am->wd = wd;
    am->flags = (uint32_t)flags64;
    op->kind = POP_ADAMW_MULTI;
    op->adamw_multi = am;
    if (has_in_ref_out && has_in_ref) *has_in_ref_out = true;
    return true;
}

/* Flushes any pending capture-time ADAMW_MULTI_STEP descriptors into their plan-owned
 * device scratch buffers right after cuStreamEndCapture and before the first cuGraphLaunch. */
static bool rt_plan_flush_adamw_descs(RtState *st, RtCompiledPlan *pl,
                                      char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !pl || !pl->ops) return true;
    for (int i = 0; i < pl->n_ops; ++i) {
        RtPlanOp *op = &pl->ops[i];
        if (op->kind != POP_ADAMW_MULTI || !op->adamw_multi || !op->adamw_multi->desc_pending_flush) continue;
        struct RtPlanAdamwMulti *am = op->adamw_multi;
        if (!op->dscratch || !op->dscratch->ptr || op->dscratch->bytes < am->host_desc_bytes || !am->host_desc) {
            strcpy(errcode, "ERR_INTERNAL");
            snprintf(errbuf, errsz, "ADAMW_MULTI_STEP capture scratch missing");
            return false;
        }
        CUresult r = st->cu.cuMemcpyHtoD_v2(op->dscratch->ptr, am->host_desc, am->host_desc_bytes);
        if (r != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "ADAMW_MULTI_STEP descriptor flush failed: %d", r);
            return false;
        }
        am->desc_pending_flush = false;
        am->desc_uploaded = true;
    }
    return true;
}

static bool rt_plan_exec_adamw_multi(RtState *st, const RtPlanOp *op, const uint64_t *reg_h,
                                     RtSlot *const *in_slots, uint64_t *out_h, bool *mutated_ext,
                                     char *errcode, char *errbuf, size_t errsz) {
    struct RtPlanAdamwMulti *am = op->adamw_multi;
    if (!am) {
        strcpy(errcode, "ERR_INTERNAL"); snprintf(errbuf, errsz, "missing ADAMW_MULTI_STEP config"); return false;
    }
    if (st->is_cuda && st->cu.is_capturing && !st->plan_own_capture) {
        strcpy(errcode, "ERR_CAPTURE");
        snprintf(errbuf, errsz, "plan ADAMW_MULTI_STEP does not support external CGRAPH_BEGIN capture");
        return false;
    }
    RtSlot *state = rt_plan_resolve_slot(st, &am->state_ref, reg_h, in_slots);
    if (!state) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale state handle"); return false; }
    uint64_t state_h = am->state_ref.kind == REF_HANDLE ? am->state_ref.handle : 0;
    RtSlot *slots_buf[RT_PLAN_ADAMW_MULTI_MAX_K * 4];
    for (int i = 0; i < am->k * 4; ++i) {
        slots_buf[i] = rt_plan_resolve_slot(st, &am->refs[i], reg_h, in_slots);
        if (!slots_buf[i]) {
            strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale ADAMW_MULTI_STEP handle"); return false;
        }
    }
    if (!rt_adamw_multi_validate_slots(st, state, state_h, am->k, slots_buf, am->flags, errcode, errbuf, errsz))
        return false;

    int oslot = rt_alloc_slot_ex(st, DT_U32, 1, false, out_h, errbuf, errsz);
    if (oslot < 0) {
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    RtSlot *out_s = &st->slots[oslot];
    if (!st->is_cuda) {
        *(uint32_t *)out_s->host_ptr = 0u;
        rt_adamw_multi_cpu(state, am->k, slots_buf, am->lr, am->beta1, am->beta2, am->eps, am->wd, am->flags);
        if (mutated_ext && rt_plan_op_mutates_ext(op)) *mutated_ext = true;
        return true;
    }
    if (!rt_cuda_ensure_optim_mod(st, errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, oslot); *out_h = 0; return false;
    }
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    uint64_t *desc = NULL;
    size_t desc_bytes = 0;
    uint64_t blk_off = 0, chunk = 0;
    uint32_t nblk = 0;
    if (!rt_adamw_multi_build_desc(am->k, slots_buf, &desc, &desc_bytes, &blk_off, &chunk, &nblk,
                                   errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, oslot); *out_h = 0; return false;
    }
    if (st->cu.cuMemsetD32Async(out_s->dev_ptr, 0u, 1u, st->cu.stream) != CUDA_SUCCESS) {
        free(desc); rt_free_slot_idx(st, oslot); *out_h = 0;
        strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "ADAMW_MULTI_STEP status zero failed");
        return false;
    }
    if (st->plan_warmup_dry) {
        bool fresh = false;
        bool ok = op->dscratch && rt_cuda_scratch_ensure(st, op->dscratch, desc_bytes, &fresh, errcode, errbuf, errsz);
        free(desc);
        if (!ok) { rt_free_slot_idx(st, oslot); *out_h = 0; return false; }
        am->desc_uploaded = false;
        am->desc_pending_flush = false;
        return true;
    }
    CUdeviceptr base_ptr = 0;
    uint64_t use_blk_off = 0, use_chunk = 0;
    uint32_t use_nblk = 0;
    if (st->cu.is_capturing) {
        if (!op->dscratch || !op->dscratch->ptr || op->dscratch->bytes < desc_bytes) {
            free(desc); rt_free_slot_idx(st, oslot); *out_h = 0;
            rt_cgraph_mark_failed(st);
            strcpy(errcode, "ERR_CAPTURE"); snprintf(errbuf, errsz, "ADAMW_MULTI_STEP capture scratch too small");
            return false;
        }
        free(am->host_desc);
        am->host_desc = desc;
        am->host_desc_bytes = desc_bytes;
        am->blk_off = blk_off;
        am->chunk = chunk;
        am->n_blocks = nblk;
        am->desc_uploaded = false;
        am->desc_pending_flush = true;
        base_ptr = op->dscratch->ptr;
        use_blk_off = am->blk_off;
        use_chunk = am->chunk;
        use_nblk = am->n_blocks;
    } else {
        /* Eager execution uses am->eager_dscratch, keeping capture-owned op->dscratch untouched. */
        bool same = am->eager_uploaded && am->eager_dscratch.ptr && am->eager_host_desc &&
                    am->eager_host_desc_bytes == desc_bytes &&
                    memcmp(am->eager_host_desc, desc, desc_bytes) == 0;
        if (!same) {
            bool fresh = false;
            if (!rt_cuda_scratch_ensure(st, &am->eager_dscratch, desc_bytes, &fresh, errcode, errbuf, errsz)) {
                free(desc); rt_free_slot_idx(st, oslot); *out_h = 0; return false;
            }
            if (rt_cuda_sync(st) != CUDA_SUCCESS ||
                st->cu.cuMemcpyHtoD_v2(am->eager_dscratch.ptr, desc, desc_bytes) != CUDA_SUCCESS) {
                free(desc); rt_free_slot_idx(st, oslot); *out_h = 0;
                strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "ADAMW_MULTI_STEP descriptor upload failed");
                return false;
            }
            free(am->eager_host_desc);
            am->eager_host_desc = desc;
            am->eager_host_desc_bytes = desc_bytes;
            am->eager_blk_off = blk_off;
            am->eager_chunk = chunk;
            am->eager_n_blocks = nblk;
            am->eager_uploaded = true;
        } else {
            free(desc);
        }
        base_ptr = am->eager_dscratch.ptr;
        use_blk_off = am->eager_blk_off;
        use_chunk = am->eager_chunk;
        use_nblk = am->eager_n_blocks;
    }
    CUdeviceptr pblk = base_ptr + (CUdeviceptr)use_blk_off;
    CUdeviceptr ptens = base_ptr + 64u;
    uint64_t ch = use_chunk;
    CUdeviceptr pst = state->dev_ptr;
    uint32_t nb = use_nblk;
    uint32_t fl = am->flags;
    double lr = am->lr, b1 = am->beta1, b2 = am->beta2, eps = am->eps, wd = am->wd;
    void *params[11] = { &pblk, &ptens, &ch, &pst, &nb, &fl, &lr, &b1, &b2, &eps, &wd };
    CUresult r = st->cu.cuLaunchKernel(cx->fn_adamw_f32, nb, 1u, 1u, RT_OPTIM_THREADS, 1u, 1u, 0,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, oslot); *out_h = 0;
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "ADAMW_MULTI_STEP launch failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    if (mutated_ext && rt_plan_op_mutates_ext(op) && !st->cu.is_capturing) *mutated_ext = true;
    return true;
}

/* Standalone RPC: V1 <req_id> ADAMW_MULTI_STEP <state_h> <lr> <b1> <b2> <eps> <wd> <flags> <K> <p0> <g0> <m0> <v0> ... */
RT_NOINLINE static void handle_adamw_multi_step(RtState *st, int fd, uint64_t req_id, char **toks, int ntoks) {
    if (ntoks < 15) {
        send_err(fd, req_id, 0, "ERR_PARSE", "ADAMW_MULTI_STEP expects state lr b1 b2 eps wd flags K p0 g0 m0 v0 ...");
        return;
    }
    uint64_t state_h = 0, flags64 = 0;
    double lr = 0.0, b1 = 0.0, b2 = 0.0, eps = 0.0, wd = 0.0;
    int k = 0;
    if (!rt_parse_u64(toks[3], &state_h) || !rt_optim_parse_f64(toks[4], &lr) ||
        !rt_optim_parse_f64(toks[5], &b1) || !rt_optim_parse_f64(toks[6], &b2) ||
        !rt_optim_parse_f64(toks[7], &eps) || !rt_optim_parse_f64(toks[8], &wd) ||
        !rt_parse_u64(toks[9], &flags64) || !rt_parse_int(toks[10], &k) ||
        k < 1 || k > RT_PLAN_ADAMW_MULTI_MAX_K || ntoks != 11 + 4 * k || flags64 > UINT32_MAX ||
        !rt_adamw_multi_hyper_ok(lr, b1, b2, eps, wd, (uint32_t)flags64)) {
        send_err(fd, req_id, 0, "ERR_PARSE", "bad ADAMW_MULTI_STEP arguments");
        return;
    }
    if (st->is_cuda && st->cu.is_capturing) {
        send_err(fd, req_id, 0, "ERR_CAPTURE", "standalone ADAMW_MULTI_STEP is not allowed during CGRAPH capture; use PLAN_CREATE or OPTIM_MULTI_ADAMW");
        return;
    }
    RtSlot *state = rt_lookup_handle(st, state_h);
    if (!state) { send_err(fd, req_id, 0, "ERR_STALE_HANDLE", "stale state handle"); return; }
    RtSlot *slots_buf[RT_PLAN_ADAMW_MULTI_MAX_K * 4];
    for (int i = 0; i < k * 4; ++i) {
        uint64_t h = 0;
        if (!rt_parse_u64(toks[11 + i], &h) || !(slots_buf[i] = rt_lookup_handle(st, h))) {
            send_err(fd, req_id, 0, "ERR_STALE_HANDLE", "stale ADAMW_MULTI_STEP handle");
            return;
        }
    }
    char errcode[64] = {0}, errbuf[256] = {0};
    if (!rt_adamw_multi_validate_slots(st, state, state_h, k, slots_buf, (uint32_t)flags64,
                                       errcode, errbuf, sizeof(errbuf))) {
        send_err(fd, req_id, 0, errcode[0] ? errcode : "ERR_INVALID_ARG", errbuf);
        return;
    }
    if (!st->is_cuda) {
        rt_adamw_multi_cpu(state, k, slots_buf, lr, b1, b2, eps, wd, (uint32_t)flags64);
        send_ok(fd, req_id, NULL);
        return;
    }
    if (!rt_cuda_ensure_optim_mod(st, errcode, errbuf, sizeof(errbuf))) {
        send_err(fd, req_id, 0, errcode[0] ? errcode : "ERR_CUDA", errbuf);
        return;
    }
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    uint64_t *desc = NULL;
    size_t desc_bytes = 0;
    uint64_t blk_off = 0, chunk = 0;
    uint32_t nblk = 0;
    if (!rt_adamw_multi_build_desc(k, slots_buf, &desc, &desc_bytes, &blk_off, &chunk, &nblk,
                                   errcode, errbuf, sizeof(errbuf))) {
        send_err(fd, req_id, 0, errcode[0] ? errcode : "ERR_OOM", errbuf);
        return;
    }
    if (rt_cuda_sync(st) != CUDA_SUCCESS) {
        free(desc); send_err(fd, req_id, 0, "ERR_CUDA", "CUDA sync failed before ADAMW_MULTI_STEP"); return;
    }
    if (cx->multi_step_alloc < desc_bytes) {
        if (cx->multi_step_dev) {
            (void)st->cu.cuMemFree_v2(cx->multi_step_dev);
            cx->multi_step_dev = 0;
            cx->multi_step_alloc = 0;
        }
        size_t alloc_sz = (desc_bytes + 4095u) & ~(size_t)4095u;
        if (st->cu.cuMemAlloc_v2(&cx->multi_step_dev, alloc_sz) != CUDA_SUCCESS) {
            free(desc); send_err(fd, req_id, 0, "ERR_OOM", "ADAMW_MULTI_STEP scratch alloc failed"); return;
        }
        cx->multi_step_alloc = alloc_sz;
        st->cuda_allocs++;
    }
    CUresult r = st->cu.cuMemcpyHtoD_v2(cx->multi_step_dev, desc, desc_bytes);
    free(desc);
    if (r != CUDA_SUCCESS) {
        send_err(fd, req_id, 0, "ERR_CUDA", "ADAMW_MULTI_STEP descriptor upload failed"); return;
    }
    CUdeviceptr pblk = cx->multi_step_dev + (CUdeviceptr)blk_off;
    CUdeviceptr ptens = cx->multi_step_dev + 64u;
    CUdeviceptr pst = state->dev_ptr;
    uint32_t fl = (uint32_t)flags64;
    void *params[11] = { &pblk, &ptens, &chunk, &pst, &nblk, &fl, &lr, &b1, &b2, &eps, &wd };
    r = st->cu.cuLaunchKernel(cx->fn_adamw_f32, nblk, 1u, 1u, RT_OPTIM_THREADS, 1u, 1u, 0,
                              st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        send_err(fd, req_id, 0, "ERR_CUDA", "ADAMW_MULTI_STEP launch failed"); return;
    }
    st->cuda_launches++;
    send_ok(fd, req_id, NULL);
}


static bool rt_plan_parse_op(RtState *st, char **toks, int ntoks,
                             int n_inputs, int cur_op, int *last_use,
                             RtPlanOp *op, char *errcode, char *errbuf, size_t errsz) {
    memset(op, 0, sizeof(*op));
    const char *v = toks[0];
    if (strcmp(v, "FILL") == 0) {
        if (ntoks != 4 || !rt_parse_dtype(toks[1], &op->dtype) ||
            !rt_parse_i64(toks[2], &op->dims[0]) ||
            !rt_parse_scalar_val(op->dtype, toks[3], &op->scalar)) {
            snprintf(errbuf, errsz, "bad plan FILL");
            return false;
        }
        op->kind = POP_FILL;
        return true;
    }
    /* CR3-W1 begin */
    if (strcmp(v, "ALLOC") == 0) return rt_plan_parse_alloc(st, toks, ntoks, op, errbuf, errsz);
    if (strcmp(v, "TOPK_F32") == 0)
        return rt_plan_parse_topk(st, toks, ntoks, n_inputs, cur_op, last_use, op, errbuf, errsz);
    /* CR3-W1 end */
    if (strcmp(v, "CPU_FUSED") == 0) {
        if (st->is_cuda) {
            snprintf(errbuf, errsz, "CPU_FUSED requires a CPU backend");
            return false;
        }
        return rt_plan_parse_cpu_fused(toks, ntoks, n_inputs, op, errbuf, errsz);
    }
    if (!st->is_cuda && rt_cpu_fused_is_plan_verb(v)) {
        if (ntoks < 2 || ntoks > 24) {
            snprintf(errbuf, errsz, "bad plan %s token count", v);
            return false;
        }
        RtCpuVerbOp *cv = (RtCpuVerbOp *)calloc(1, sizeof(*cv));
        if (!cv) {
            snprintf(errbuf, errsz, "plan %s OOM", v);
            return false;
        }
        cv->ntoks = ntoks;
        for (int ti = 0; ti < ntoks; ++ti) {
            size_t tlen = strlen(toks[ti]);
            if (tlen >= sizeof(cv->toks[0])) {
                free(cv);
                snprintf(errbuf, errsz, "plan %s token too long", v);
                return false;
            }
            if (ti > 0 && ((toks[ti][0] == 'p' || toks[ti][0] == 'r' || toks[ti][0] == 'h') && toks[ti][1] == ':')) {
                if (cv->nrefs >= 8 ||
                    !rt_plan_parse_ref(toks[ti], n_inputs, cur_op, last_use, &op->refs[cv->nrefs], errbuf, errsz)) {
                    free(cv);
                    if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan %s ref", v);
                    return false;
                }
                cv->ref_pos[cv->nrefs++] = (uint8_t)ti;
            } else {
                memcpy(cv->toks[ti], toks[ti], tlen + 1u);
            }
        }
        op->cpu_verb = cv;
        op->kind = POP_CPU_VERB;
        return true;
    }
    if (strcmp(v, "ARANGE") == 0) {
        if (ntoks != 3 || !rt_parse_dtype(toks[1], &op->dtype) ||
            !rt_parse_i64(toks[2], &op->dims[0])) {
            snprintf(errbuf, errsz, "bad plan ARANGE");
            return false;
        }
        op->kind = POP_ARANGE;
        return true;
    }
    if (strcmp(v, "EW_UNARY") == 0) {
        if (ntoks != 3 || strlen(toks[1]) >= sizeof(op->sub_op) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan EW_UNARY");
            return false;
        }
        op->kind = POP_EW_UNARY;
        strcpy(op->sub_op, toks[1]);
        return true;
    }
    if (strcmp(v, "EW_BINARY") == 0) {
        if (ntoks != 4 || strlen(toks[1]) >= sizeof(op->sub_op) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan EW_BINARY");
            return false;
        }
        op->kind = POP_EW_BINARY;
        strcpy(op->sub_op, toks[1]);
        return true;
    }
    if (strcmp(v, "EW_TERNARY") == 0) {
        if (ntoks != 5 || strcmp(toks[1], "where") != 0 ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan EW_TERNARY");
            return false;
        }
        op->kind = POP_EW_TERNARY;
        return true;
    }
    if (strcmp(v, "CAST") == 0) {
        if (ntoks != 3 || !rt_parse_dtype(toks[1], &op->dtype) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan CAST");
            return false;
        }
        op->kind = POP_CAST;
        return true;
    }
    if (strcmp(v, "COPY_STRIDED") == 0) {
        if (ntoks != 9 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_parse_i64(toks[2], &op->dims[0]) || op->dims[0] < 1 || op->dims[0] > 8 ||
            !rt_parse_i64(toks[3], &op->dims[1]) ||
            !rt_parse_i64(toks[6], &op->dims[2]) ||
            !rt_parse_i64(toks[7], &op->dims[3]) ||
            !parse_i64_csv(toks[4], (int)op->dims[0], op->shape) ||
            !parse_i64_csv(toks[5], (int)op->dims[0], op->in_st) ||
            !parse_i64_csv(toks[8], (int)op->dims[0], op->out_st)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan COPY_STRIDED");
            return false;
        }
        op->kind = POP_COPY_STRIDED;
        return true;
    }
    if (strcmp(v, "CONCAT2") == 0) {
        if (ntoks != 6 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_parse_i64(toks[3], &op->dims[0]) ||
            !rt_parse_i64(toks[4], &op->dims[1]) ||
            !rt_parse_i64(toks[5], &op->dims[2])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan CONCAT2");
            return false;
        }
        op->kind = POP_CONCAT2;
        return true;
    }
    if (strcmp(v, "GEMM") == 0) {
        if (ntoks != 8 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_parse_i64(toks[3], &op->dims[0]) || !rt_parse_i64(toks[4], &op->dims[1]) ||
            !rt_parse_i64(toks[5], &op->dims[2]) || !rt_parse_i64(toks[6], &op->dims[3]) ||
            !rt_parse_i64(toks[7], &op->dims[4])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan GEMM");
            return false;
        }
        op->kind = POP_GEMM;
        return true;
    }
    if (strcmp(v, "BMM") == 0) {
        if (ntoks != 9 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_parse_i64(toks[3], &op->dims[0]) || !rt_parse_i64(toks[4], &op->dims[1]) ||
            !rt_parse_i64(toks[5], &op->dims[2]) || !rt_parse_i64(toks[6], &op->dims[3]) ||
            !rt_parse_i64(toks[7], &op->dims[4]) || !rt_parse_i64(toks[8], &op->dims[5])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan BMM");
            return false;
        }
        op->kind = POP_BMM;
        return true;
    }
    if (strcmp(v, "BMM_EX") == 0) {
        AlienArg alpha_arg;
        if (!rt_bmm_ex_parse(toks, ntoks, op->dims, &op->dtype, &alpha_arg) ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan BMM_EX");
            return false;
        }
        int64_t mk = 0, bmk = 0, kn = 0, bkn = 0, mn = 0, bmn = 0;
        size_t out_bytes = 0;
        if ((op->dtype != DT_F32 && op->dtype != DT_BF16 && op->dtype != DT_F16) ||
            op->dims[0] < 0 || op->dims[1] < 0 || op->dims[2] < 0 || op->dims[3] < 0 ||
            op->dims[0] > INT_MAX || op->dims[1] > INT_MAX ||
            op->dims[2] > INT_MAX || op->dims[3] > INT_MAX ||
            __builtin_mul_overflow(op->dims[1], op->dims[3], &mk) ||
            __builtin_mul_overflow(op->dims[0], mk, &bmk) ||
            __builtin_mul_overflow(op->dims[3], op->dims[2], &kn) ||
            __builtin_mul_overflow(op->dims[0], kn, &bkn) ||
            __builtin_mul_overflow(op->dims[1], op->dims[2], &mn) ||
            __builtin_mul_overflow(op->dims[0], mn, &bmn) ||
            __builtin_mul_overflow((size_t)bmn, rt_dtype_size(op->dtype), &out_bytes) ||
            out_bytes > RT_MAX_SLOT_BYTES ||
            (op->dims[4] != 0 && op->dims[4] != 1) || (op->dims[5] != 0 && op->dims[5] != 1) ||
            !isfinite(alpha_arg.val.f32)) {
            snprintf(errbuf, errsz, "bad plan BMM_EX: invalid dims, transpose flags, out_dtype, or alpha");
            return false;
        }
        if (st && st->is_cuda && !(op->dscratch = (RtCudaScratch *)calloc(1, sizeof(RtCudaScratch)))) {
            snprintf(errbuf, errsz, "plan BMM_EX scratch allocation failed");
            return false;
        }
        op->kind = POP_BMM_EX;
        op->scalar = alpha_arg;
        return true;
    }
    if (strcmp(v, "REDUCE_AXIS") == 0) {
        if (ntoks != 6 || strlen(toks[1]) >= sizeof(op->sub_op) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_parse_i64(toks[3], &op->dims[0]) || !rt_parse_i64(toks[4], &op->dims[1]) ||
            !rt_parse_i64(toks[5], &op->dims[2])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan REDUCE_AXIS");
            return false;
        }
        op->kind = POP_REDUCE_AXIS;
        strcpy(op->sub_op, toks[1]);
        return true;
    }
    if (strcmp(v, "GATHER") == 0) {
        if (ntoks != 5 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_parse_i64(toks[3], &op->dims[0]) || !rt_parse_i64(toks[4], &op->dims[1])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan GATHER");
            return false;
        }
        op->kind = POP_GATHER;
        return true;
    }
    /* Dequantizing row gather from a packed GGML table (rt_qdecode.h). */
    if (strcmp(v, "QGATHER") == 0) {
        if (ntoks != 7 || strlen(toks[1]) >= sizeof(op->sub_op) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_parse_i64(toks[5], &op->dims[0]) || !rt_parse_i64(toks[6], &op->dims[1])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan QGATHER");
            return false;
        }
        op->kind = POP_QGATHER;
        strcpy(op->sub_op, toks[1]);
        return true;
    }
    if (strcmp(v, "SCATTER_ADD") == 0) {
        if (ntoks != 5 ||
            !rt_parse_i64(toks[1], &op->dims[0]) || !rt_parse_i64(toks[2], &op->dims[1]) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan SCATTER_ADD");
            return false;
        }
        op->kind = POP_SCATTER_ADD;
        return true;
    }
    if (strcmp(v, "EMBEDDING_BAG") == 0) {
        if (ntoks != 9 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_plan_parse_opt_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[3], errbuf, errsz) ||
            !rt_parse_i64(toks[5], &op->dims[0]) || !rt_parse_i64(toks[6], &op->dims[1]) ||
            !rt_parse_i64(toks[7], &op->dims[2]) || !rt_parse_i64(toks[8], &op->dims[3]) ||
            (op->dims[3] != 0 && op->dims[3] != 1)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan EMBEDDING_BAG");
            return false;
        }
        op->kind = POP_EMBEDDING_BAG;
        return true;
    }
    if (strcmp(v, "EMBEDDING_BAG_BWD") == 0) {
        if (ntoks != 9 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_plan_parse_opt_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[3], errbuf, errsz) ||
            !rt_parse_i64(toks[5], &op->dims[0]) || !rt_parse_i64(toks[6], &op->dims[1]) ||
            !rt_parse_i64(toks[7], &op->dims[2]) || !rt_parse_i64(toks[8], &op->dims[3]) ||
            (op->dims[3] != 0 && op->dims[3] != 1)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan EMBEDDING_BAG_BWD");
            return false;
        }
        op->kind = POP_EMBEDDING_BAG_BWD;
        return true;
    }
    if (strcmp(v, "ROWWISE_ADAGRAD_STATE") == 0) {
        if (ntoks != 7 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_parse_i64(toks[4], &op->dims[0]) || !rt_parse_i64(toks[5], &op->dims[1]) ||
            !rt_plan_parse_f64_tok(toks[6], &op->fparams[0])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan ROWWISE_ADAGRAD_STATE");
            return false;
        }
        op->kind = POP_ROWWISE_ADAGRAD_STATE;
        return true;
    }
    if (strcmp(v, "ROWWISE_ADAGRAD_PARAM") == 0) {
        if (ntoks != 9 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_parse_i64(toks[4], &op->dims[0]) || !rt_parse_i64(toks[5], &op->dims[1]) ||
            !rt_plan_parse_f64_tok(toks[6], &op->fparams[0]) ||
            !rt_plan_parse_f64_tok(toks[7], &op->fparams[1]) ||
            !rt_plan_parse_f64_tok(toks[8], &op->fparams[2])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan ROWWISE_ADAGRAD_PARAM");
            return false;
        }
        op->kind = POP_ROWWISE_ADAGRAD_PARAM;
        return true;
    }
    if (strcmp(v, "JAGGED_TO_PADDED") == 0) {
        if (ntoks != 8 || !rt_parse_dtype(toks[1], &op->dtype) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_parse_i64(toks[4], &op->dims[0]) || !rt_parse_i64(toks[5], &op->dims[1]) ||
            !rt_parse_i64(toks[6], &op->dims[2]) ||
            !rt_parse_scalar_val(op->dtype, toks[7], &op->scalar)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan JAGGED_TO_PADDED");
            return false;
        }
        op->kind = POP_JAGGED_TO_PADDED;
        return true;
    }
    if (strcmp(v, "PADDED_TO_JAGGED") == 0) {
        if (ntoks != 7 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_parse_i64(toks[3], &op->dims[0]) || !rt_parse_i64(toks[4], &op->dims[1]) ||
            !rt_parse_i64(toks[5], &op->dims[2]) || !rt_parse_i64(toks[6], &op->dims[3])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan PADDED_TO_JAGGED");
            return false;
        }
        op->kind = POP_PADDED_TO_JAGGED;
        return true;
    }
    if (strcmp(v, "ARGSORT") == 0) {
        if (ntoks != 6 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_parse_i64(toks[2], &op->dims[0]) || !rt_parse_i64(toks[3], &op->dims[1]) ||
            !rt_parse_i64(toks[4], &op->dims[2]) || !rt_parse_i64(toks[5], &op->dims[3]) ||
            (op->dims[3] != 0 && op->dims[3] != 1)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan ARGSORT");
            return false;
        }
        op->kind = POP_ARGSORT;
        return true;
    }
    if (strcmp(v, "BUCKETIZE") == 0) {
        if (ntoks != 4 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_parse_i64(toks[3], &op->dims[0]) ||
            (op->dims[0] != 0 && op->dims[0] != 1)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan BUCKETIZE");
            return false;
        }
        op->kind = POP_BUCKETIZE;
        return true;
    }
    if (strcmp(v, "UNIQUE_CONSECUTIVE") == 0) {
        if (ntoks != 2 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan UNIQUE_CONSECUTIVE");
            return false;
        }
        op->kind = POP_UNIQUE_CONSECUTIVE;
        return true;
    }
    if (strcmp(v, "HSTU_ATTN_FWD") == 0) {
        if (ntoks != 15 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[3], errbuf, errsz) ||
            !rt_plan_parse_opt_ref(toks[5], n_inputs, cur_op, last_use, &op->refs[4], errbuf, errsz) ||
            !rt_parse_i64(toks[6], &op->dims[0]) || !rt_parse_i64(toks[7], &op->dims[1]) ||
            !rt_parse_i64(toks[8], &op->dims[2]) || !rt_parse_i64(toks[9], &op->dims[3]) ||
            !rt_parse_i64(toks[10], &op->dims[4]) || !rt_parse_i64(toks[11], &op->dims[5]) ||
            !rt_plan_parse_f64_tok(toks[12], &op->fparams[0]) ||
            !rt_parse_i64(toks[13], &op->dims[6]) || !rt_parse_i64(toks[14], &op->dims[7])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan HSTU_ATTN_FWD");
            return false;
        }
        op->kind = POP_HSTU_ATTN_FWD;
        return true;
    }
    if (strcmp(v, "HSTU_ATTN_BWD") == 0) {
        if (ntoks != 16 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[3], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[5], n_inputs, cur_op, last_use, &op->refs[4], errbuf, errsz) ||
            !rt_plan_parse_opt_ref(toks[6], n_inputs, cur_op, last_use, &op->refs[5], errbuf, errsz) ||
            !rt_parse_i64(toks[7], &op->dims[0]) || !rt_parse_i64(toks[8], &op->dims[1]) ||
            !rt_parse_i64(toks[9], &op->dims[2]) || !rt_parse_i64(toks[10], &op->dims[3]) ||
            !rt_parse_i64(toks[11], &op->dims[4]) || !rt_parse_i64(toks[12], &op->dims[5]) ||
            !rt_plan_parse_f64_tok(toks[13], &op->fparams[0]) ||
            !rt_parse_i64(toks[14], &op->dims[6]) || !rt_parse_i64(toks[15], &op->dims[7])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan HSTU_ATTN_BWD");
            return false;
        }
        op->kind = POP_HSTU_ATTN_BWD;
        return true;
    }
    if (strcmp(v, "TBE_FWD") == 0) {
        if (ntoks != 10 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[3], errbuf, errsz) ||
            !rt_plan_parse_opt_ref(toks[5], n_inputs, cur_op, last_use, &op->refs[4], errbuf, errsz) ||
            !rt_parse_i64(toks[6], &op->dims[0]) || !rt_parse_i64(toks[7], &op->dims[1]) ||
            !rt_parse_i64(toks[8], &op->dims[2]) || !rt_parse_i64(toks[9], &op->dims[3]) ||
            (op->dims[3] != 0 && op->dims[3] != 1)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan TBE_FWD");
            return false;
        }
        op->kind = POP_TBE_FWD;
        return true;
    }
    if (strcmp(v, "TBE_BWD_ADAGRAD") == 0) {
        if (ntoks != 16 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[3], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[5], n_inputs, cur_op, last_use, &op->refs[4], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[6], n_inputs, cur_op, last_use, &op->refs[5], errbuf, errsz) ||
            !rt_plan_parse_opt_ref(toks[7], n_inputs, cur_op, last_use, &op->refs[6], errbuf, errsz) ||
            !rt_parse_i64(toks[8], &op->dims[0]) || !rt_parse_i64(toks[9], &op->dims[1]) ||
            !rt_parse_i64(toks[10], &op->dims[2]) ||
            !rt_plan_parse_f64_tok(toks[11], &op->fparams[0]) ||
            !rt_plan_parse_f64_tok(toks[12], &op->fparams[1]) ||
            !rt_plan_parse_f64_tok(toks[13], &op->fparams[2]) ||
            !rt_parse_i64(toks[14], &op->dims[3]) || !rt_parse_i64(toks[15], &op->dims[4]) ||
            (op->dims[3] != 0 && op->dims[3] != 1) || op->dims[4] != 1) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan TBE_BWD_ADAGRAD (plan mode requires in_place=1)");
            return false;
        }
        op->kind = POP_TBE_BWD_ADAGRAD;
        /* CR2-W3 begin */
        if (st->is_cuda && !(op->dscratch = (RtCudaScratch *)calloc(1, sizeof(RtCudaScratch)))) {
            snprintf(errbuf, errsz, "plan TBE_BWD_ADAGRAD scratch OOM");
            return false;
        }
        /* CR2-W3 end */
        return true;
    }
    if (strcmp(v, "TBE_QUANT_FWD") == 0) {
        if (ntoks != 12 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[3], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[5], n_inputs, cur_op, last_use, &op->refs[4], errbuf, errsz) ||
            !rt_plan_parse_opt_ref(toks[6], n_inputs, cur_op, last_use, &op->refs[5], errbuf, errsz) ||
            !rt_parse_i64(toks[7], &op->dims[0]) || !rt_parse_i64(toks[8], &op->dims[1]) ||
            !rt_parse_i64(toks[9], &op->dims[2]) || !rt_parse_tbe_quant_mode(toks[10], &op->dims[3]) ||
            !rt_parse_i64(toks[11], &op->dims[4]) || (op->dims[4] != 0 && op->dims[4] != 1)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan TBE_QUANT_FWD");
            return false;
        }
        op->kind = POP_TBE_QUANT_FWD;
        return true;
    }
    /* CR1-W2 begin */
    if (strcmp(v, "TBE_BWD_ADAGRAD_SR") == 0) {
        uint64_t sr_seed = 0, sr_step = 0;
        if (ntoks != 19 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[3], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[5], n_inputs, cur_op, last_use, &op->refs[4], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[6], n_inputs, cur_op, last_use, &op->refs[5], errbuf, errsz) ||
            !rt_plan_parse_opt_ref(toks[7], n_inputs, cur_op, last_use, &op->refs[6], errbuf, errsz) ||
            !rt_parse_i64(toks[8], &op->dims[0]) || !rt_parse_i64(toks[9], &op->dims[1]) ||
            !rt_parse_i64(toks[10], &op->dims[2]) ||
            !rt_plan_parse_f64_tok(toks[11], &op->fparams[0]) ||
            !rt_plan_parse_f64_tok(toks[12], &op->fparams[1]) ||
            !rt_plan_parse_f64_tok(toks[13], &op->fparams[2]) ||
            !rt_parse_i64(toks[14], &op->dims[3]) || !rt_parse_i64(toks[15], &op->dims[4]) ||
            !rt_parse_i64(toks[16], &op->dims[5]) ||
            !rt_parse_u64(toks[17], &sr_seed) ||
            (op->dims[3] != 0 && op->dims[3] != 1) || op->dims[4] != 1 ||
            (op->dims[5] != 0 && op->dims[5] != 1)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan TBE_BWD_ADAGRAD_SR (plan mode requires in_place=1)");
            return false;
        }
        /* Step token accepts either a plan ref (p:N / r:N / h:N to an i64 scalar)
         * or a literal starting step that auto-increments with pl->run_count. */
        if (strchr(toks[18], ':') != NULL) {
            if (!rt_plan_parse_ref(toks[18], n_inputs, cur_op, last_use, &op->refs[7], errbuf, errsz)) {
                if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan TBE_BWD_ADAGRAD_SR step ref");
                return false;
            }
            op->dims[7] = 0;
        } else {
            if (!rt_parse_u64(toks[18], &sr_step)) {
                snprintf(errbuf, errsz, "bad plan TBE_BWD_ADAGRAD_SR step");
                return false;
            }
            op->refs[7].kind = REF_NONE;
            op->dims[7] = (int64_t)sr_step;
        }
        op->dims[6] = (int64_t)sr_seed;
        op->kind = POP_TBE_BWD_ADAGRAD;
        /* CR2-W3 begin */
        if (st->is_cuda && !(op->dscratch = (RtCudaScratch *)calloc(1, sizeof(RtCudaScratch)))) {
            snprintf(errbuf, errsz, "plan TBE_BWD_ADAGRAD scratch OOM");
            return false;
        }
        /* CR2-W3 end */
        return true;
    }
    if (strcmp(v, "INTERACT_DOT_FWD") == 0) {
        if (ntoks != 6 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_parse_i64(toks[3], &op->dims[0]) || !rt_parse_i64(toks[4], &op->dims[1]) ||
            !rt_parse_i64(toks[5], &op->dims[2])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan INTERACT_DOT_FWD");
            return false;
        }
        op->kind = POP_INTERACT_DOT_FWD;
        return true;
    }
    if (strcmp(v, "INTERACT_DOT_BWD") == 0) {
        if (ntoks != 7 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_parse_i64(toks[4], &op->dims[0]) || !rt_parse_i64(toks[5], &op->dims[1]) ||
            !rt_parse_i64(toks[6], &op->dims[2])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan INTERACT_DOT_BWD");
            return false;
        }
        op->kind = POP_INTERACT_DOT_BWD;
        return true;
    }
    /* CR1-W2 end */
    /* Single-query CPU decode: append K/V to the supplied page, then attend over the prefix. */
    if (strcmp(v, "PAGED_ATTN_APPEND") == 0) {
        if (st->is_cuda || ntoks != 15) {
            snprintf(errbuf, errsz, "bad CPU plan PAGED_ATTN_APPEND");
            return false;
        }
        for (int i = 0; i < 8; ++i)
            if (!rt_plan_parse_ref(toks[1 + i], n_inputs, cur_op, last_use, &op->refs[i], errbuf, errsz))
                return false;
        const RtPlanRef *kp = &op->refs[3], *vp = &op->refs[4];
        if (kp->kind == REF_REG || vp->kind == REF_REG ||
            (kp->kind == vp->kind && (kp->kind == REF_INPUT ? kp->idx == vp->idx : kp->handle == vp->handle))) {
            snprintf(errbuf, errsz, "PAGED_ATTN_APPEND requires distinct input or resident pools");
            return false;
        }
        for (int i = 0; i < 5; ++i) {
            if (!rt_parse_i64(toks[9 + i], &op->dims[i]) || op->dims[i] < 1) {
                snprintf(errbuf, errsz, "bad PAGED_ATTN_APPEND geometry");
                return false;
            }
        }
        int64_t bs = op->dims[3], extent;
        if (op->dims[0] % op->dims[1] || bs > 64 || (bs & (bs - 1)) ||
            __builtin_mul_overflow(op->dims[2], bs, &extent) ||
            __builtin_mul_overflow(op->dims[0], op->dims[4], &extent) ||
            __builtin_mul_overflow(op->dims[1], op->dims[4], &extent)) {
            snprintf(errbuf, errsz, "invalid PAGED_ATTN_APPEND head or page geometry");
            return false;
        }
        AlienArg scale;
        if (!rt_parse_scalar_val(DT_F32, toks[14], &scale) || !(scale.val.f32 > 0) || !isfinite(scale.val.f32)) {
            snprintf(errbuf, errsz, "bad PAGED_ATTN_APPEND scale");
            return false;
        }
        op->fparams[0] = scale.val.f32;
        op->kind = POP_PAGED_ATTN_APPEND;
        return true;
    }
    /* CR1-W3 begin */
    if (strcmp(v, "QGEMM") == 0) {
        if (ntoks != 8 || strlen(toks[1]) >= sizeof(op->sub_op) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_parse_i64(toks[5], &op->dims[0]) ||
            !rt_parse_i64(toks[6], &op->dims[1]) ||
            !rt_parse_i64(toks[7], &op->dims[2])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan QGEMM");
            return false;
        }
        op->kind = POP_QGEMM;
        strcpy(op->sub_op, toks[1]);
        return true;
    }
    if (strcmp(v, "QUANT_MATMUL") == 0) {
        uint32_t qmode = 0;
        RtDtype odt = DT_F32;
        if (ntoks != 11 || !rt_qm_parse_mode(toks[1], &qmode) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_plan_parse_opt_ref(toks[5], n_inputs, cur_op, last_use, &op->refs[3], errbuf, errsz) ||
            !rt_plan_parse_opt_ref(toks[6], n_inputs, cur_op, last_use, &op->refs[4], errbuf, errsz) ||
            !rt_parse_i64(toks[7], &op->dims[0]) ||
            !rt_parse_i64(toks[8], &op->dims[1]) ||
            !rt_parse_i64(toks[9], &op->dims[2]) ||
            !rt_parse_dtype(toks[10], &odt)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan QUANT_MATMUL");
            return false;
        }
        op->kind = POP_QUANT_MATMUL;
        op->dtype = odt;
        op->dims[3] = (int64_t)qmode;
        return true;
    }
    if (rt_plan_is_og_verb(v)) /* CR11-W3 */
        return rt_plan_parse_og(toks, ntoks, n_inputs, cur_op, last_use, op, errbuf, errsz);
    if (strcmp(v, "LT_GEMM") == 0 || strcmp(v, "LT_GEMM_ACC") == 0) /* CR10-W1 / CR12-W2 */
        return rt_plan_parse_lt_gemm(st, toks, ntoks, n_inputs, cur_op, last_use, op, errbuf, errsz);
    if (strcmp(v, "GEMM_EPI") == 0) {
        RtGemmEpiAct act_chk;
        if (ntoks != 11 || strlen(toks[1]) >= sizeof(op->sub_op) ||
            !rt_parse_gemm_epi_act(toks[1], &act_chk) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_opt_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_plan_parse_opt_ref(toks[5], n_inputs, cur_op, last_use, &op->refs[3], errbuf, errsz) ||
            !rt_parse_i64(toks[6], &op->dims[0]) || !rt_parse_i64(toks[7], &op->dims[1]) ||
            !rt_parse_i64(toks[8], &op->dims[2]) || !rt_parse_i64(toks[9], &op->dims[3]) ||
            !rt_parse_i64(toks[10], &op->dims[4]) ||
            (op->dims[3] != 0 && op->dims[3] != 1) || (op->dims[4] != 0 && op->dims[4] != 1)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan GEMM_EPI");
            return false;
        }
        op->kind = POP_GEMM_EPI;
        strcpy(op->sub_op, toks[1]);
        return true;
    }
    if (strcmp(v, "LAYERNORM_FWD") == 0) {
        AlienArg eps_a;
        if (ntoks != 7 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_opt_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_parse_i64(toks[4], &op->dims[0]) || !rt_parse_i64(toks[5], &op->dims[1]) ||
            !rt_parse_scalar_val(DT_F32, toks[6], &eps_a)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan LAYERNORM_FWD");
            return false;
        }
        op->kind = POP_LAYERNORM_FWD;
        op->scalar = eps_a;
        return true;
    }
    if (strcmp(v, "LAYERNORM_BWD") == 0) {
        AlienArg eps_a;
        if (ntoks != 8 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_parse_i64(toks[4], &op->dims[0]) || !rt_parse_i64(toks[5], &op->dims[1]) ||
            !rt_parse_scalar_val(DT_F32, toks[6], &eps_a) ||
            !rt_parse_i64(toks[7], &op->dims[2]) || (op->dims[2] != 0 && op->dims[2] != 1)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan LAYERNORM_BWD");
            return false;
        }
        op->kind = POP_LAYERNORM_BWD;
        op->scalar = eps_a;
        return true;
    }
    if (strcmp(v, "EW_CHAIN") == 0) {
        int64_t nsteps = 0;
        if (ntoks < 4 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_parse_i64(toks[2], &nsteps) || nsteps < 1 || nsteps > RT_EW_CHAIN_MAX_STEPS ||
            ntoks != 3 + (int)nsteps) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan EW_CHAIN");
            return false;
        }
        RtEwChainSpec *spec = (RtEwChainSpec *)calloc(1, sizeof(RtEwChainSpec));
        if (!spec) { snprintf(errbuf, errsz, "OOM"); return false; }
        spec->n_steps = (int)nsteps;
        for (int s = 0; s < spec->n_steps; ++s) {
            if (!rt_ew_chain_parse_step(toks[3 + s], &spec->steps[s])) {
                free(spec);
                snprintf(errbuf, errsz, "bad plan EW_CHAIN step %d", s);
                return false;
            }
        }
        op->kind = POP_EW_CHAIN;
        op->ew_chain = spec;
        return true;
    }
    /* CR1-W3 end */
    if (strcmp(v, "KERNEL_LAUNCH") == 0) {
        if (ntoks < 10) {
            snprintf(errbuf, errsz, "bad plan KERNEL_LAUNCH");
            return false;
        }
        int64_t kid = 0, gx = 0, gy = 0, gz = 0, bx = 0, by = 0, bz = 0, chk = 0, nargs = 0;
        uint32_t dyn_smem = 0u;
        bool smem_ok = true;
        if (!rt_parse_i64(toks[1], &kid) || !rt_parse_i64(toks[2], &gx) ||
            !rt_parse_i64(toks[3], &gy) || !rt_parse_i64(toks[4], &gz) ||
            !rt_parse_i64(toks[5], &bx) || !rt_parse_i64(toks[6], &by) ||
            !rt_parse_i64(toks[7], &bz) || !rt_parse_i64(toks[8], &chk) ||
            !rt_parse_i64(toks[9], &nargs) ||
            kid <= 0 || kid >= RT_MAX_KERNELS || !st->kernels[kid].in_use ||
            (chk != 0 && chk != 1) || nargs < 0 || nargs > 48 ||
            (ntoks != 10 + (int)nargs &&
             !(ntoks == 11 + (int)nargs && (smem_ok = rt_parse_smem_opt(toks[10 + (int)nargs], &dyn_smem)))) ||
            !smem_ok ||
            gx < 1 || gx > (int64_t)UINT32_MAX || gy < 1 || gy > (int64_t)UINT32_MAX ||
            gz < 1 || gz > (int64_t)UINT32_MAX || bx < 1 || bx > (int64_t)UINT32_MAX ||
            by < 1 || by > (int64_t)UINT32_MAX || bz < 1 || bz > (int64_t)UINT32_MAX) {
            snprintf(errbuf, errsz, "bad plan KERNEL_LAUNCH header");
            return false;
        }
        if (dyn_smem > 0u &&
            !rt_cuda_kernel_validate_smem(st, &st->kernels[kid], dyn_smem, NULL, errcode, errbuf, errsz)) {
            return false;
        }
        RtPlanKernelLaunch *kl = (RtPlanKernelLaunch *)calloc(1, sizeof(RtPlanKernelLaunch));
        if (!kl) { snprintf(errbuf, errsz, "OOM"); return false; }
        kl->kid = (int)kid;
        kl->gx = (uint32_t)gx; kl->gy = (uint32_t)gy; kl->gz = (uint32_t)gz;
        kl->bx = (uint32_t)bx; kl->by = (uint32_t)by; kl->bz = (uint32_t)bz;
        kl->smem_bytes = dyn_smem;
        kl->checked = (chk != 0);
        kl->nargs = (int)nargs;
        for (int a = 0; a < (int)nargs; ++a) {
            const char *sp = toks[10 + a];
            if (!sp || sp[0] == '\0' || sp[1] != ':') {
                free(kl); snprintf(errbuf, errsz, "bad plan kernel arg"); return false;
            }
            const char *c2 = strchr(sp + 2, ':');
            if (!c2) { free(kl); snprintf(errbuf, errsz, "bad plan kernel arg dtype"); return false; }
            char dts[16];
            size_t dl = (size_t)(c2 - (sp + 2));
            if (dl == 0 || dl >= sizeof(dts)) { free(kl); snprintf(errbuf, errsz, "bad dtype"); return false; }
            memcpy(dts, sp + 2, dl); dts[dl] = '\0';
            RtDtype dt;
            if (!rt_parse_dtype(dts, &dt)) { free(kl); snprintf(errbuf, errsz, "bad dtype"); return false; }
            kl->args[a].dtype = dt;
            if (sp[0] == 's') {
                kl->args[a].arg_kind = 3;
                if (!rt_parse_scalar_val(dt, c2 + 1, &kl->args[a].scalar)) {
                    free(kl); snprintf(errbuf, errsz, "bad plan kernel scalar"); return false;
                }
            } else if (sp[0] == 'r' || sp[0] == 'w') {
                kl->args[a].arg_kind = (sp[0] == 'r') ? 1 : 2;
                if (!rt_plan_parse_ref(c2 + 1, n_inputs, cur_op, last_use, &kl->args[a].ref, errbuf, errsz)) {
                    free(kl); return false;
                }
                if (sp[0] == 'w' && kl->args[a].ref.kind != REF_REG) {
                    kl->args[a].writes_ext = true;
                }
            } else {
                free(kl); snprintf(errbuf, errsz, "bad plan kernel arg kind"); return false;
            }
        }
        /* CR5-W1: a rerouted column reduction keeps its partial sums in plan-owned scratch, so a
         * captured graph never replays into a pooled block that a later allocation reuses. */
        if (dyn_smem == 0u && st->is_cuda && st->kernels[kid].colred &&
            !(op->dscratch = (RtCudaScratch *)calloc(1, sizeof(RtCudaScratch)))) {
            free(kl); snprintf(errbuf, errsz, "OOM"); return false;
        }
        op->kind = POP_KERNEL_LAUNCH;
        op->klaunch = kl;
        return true;
    }
    snprintf(errbuf, errsz, "unsupported plan op: %s", v);
    return false;
}

/* PLAN_CREATE alone accepts h:<handle>:<dtype>:<numel>. Check and strip the
 * annotation once; the generation-checked reference guards the same slot at replay. */
static bool rt_plan_check_resident_refs(RtState *st, char **toks, int ntoks,
                                        char *errcode, char *errbuf, size_t errsz) {
    for (int i = 1; i < ntoks; ++i) {
        char *tok = toks[i];
        if (tok[0] != 'h' || tok[1] != ':') continue;
        char *dtype = strchr(tok + 2, ':');
        if (!dtype) continue;
        *dtype++ = '\0';
        char *count = strchr(dtype, ':');
        uint64_t h;
        int64_t numel;
        RtDtype dt;
        if (count) *count++ = '\0';
        if (!count || !rt_parse_u64(tok + 2, &h) || !rt_parse_dtype(dtype, &dt) ||
            !rt_parse_i64(count, &numel) || numel < 0)
            return rt_op_err(errcode, errbuf, errsz, "ERR_PARSE", "bad typed resident reference");
        const RtSlot *s = rt_lookup_handle(st, h);
        if (!s)
            return rt_op_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "invalid typed resident handle");
        if (s->dtype != dt || s->numel != numel) {
            strcpy(errcode, "BAD_SHAPE");
            snprintf(errbuf, errsz, "%s expected %s[%lld] for %s (actual dtype=%d, numel=%lld)",
                     toks[0], dtype, (long long)numel, tok, (int)s->dtype, (long long)s->numel);
            return false;
        }
    }
    return true;
}

static bool rt_plan_create_buf(RtState *st, const char *raw, size_t raw_len,
                               int *out_plan_id, int *failed_at,
                               char *errcode, char *errbuf, size_t errsz) {
    *failed_at = 0;
    if (!raw || raw_len == 0 || raw_len > RT_MAX_BLOB_READ_BYTES) {
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "invalid plan buffer length");
        return false;
    }
    if (memchr(raw, '\0', raw_len) || memchr(raw, '\r', raw_len)) {
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "NUL/CR not allowed in plan");
        return false;
    }
    int slot_id = -1;
    for (int i = 1; i < RT_MAX_PLANS; ++i) {
        if (!st->plans[i]) { slot_id = i; break; }
    }
    if (slot_id < 0) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "plan table full (max %d)", RT_MAX_PLANS - 1);
        return false;
    }
    RtPlanScratch *ps = rt_plan_ensure_scratch(st);
    if (!ps) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "plan scratch allocation failed");
        return false;
    }
    char *copy = (char *)malloc(raw_len + 1);
    if (!copy) { strcpy(errcode, "ERR_OOM"); return false; }
    memcpy(copy, raw, raw_len);
    copy[raw_len] = '\0';

    char **lines = ps->create_lines;
    int nlines = 0;
    char *p = copy;
    char *end = copy + raw_len;
    while (p < end) {
        char *nl = (char *)memchr(p, '\n', (size_t)(end - p));
        if (nl) *nl = '\0';
        if (*p != '\0') {
            if (nlines >= RT_PLAN_MAX_OPS + 4) {
                free(copy);
                strcpy(errcode, "ERR_PARSE");
                snprintf(errbuf, errsz, "plan exceeds max line limit");
                return false;
            }
            lines[nlines++] = p;
        }
        if (!nl) break;
        p = nl + 1;
    }
    if (nlines < 3) {
        free(copy);
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "plan too short");
        return false;
    }
    char **toks = ps->create_toks;
    int nt = split_ws(lines[0], toks, 8);
    uint64_t ni = 0;
    if (nt != 2 || strcmp(toks[0], "INPUTS") != 0 || !rt_parse_u64(toks[1], &ni) || ni > RT_PLAN_MAX_IO) {
        free(copy);
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "malformed INPUTS line");
        return false;
    }
    nt = split_ws(lines[1], toks, RT_PLAN_MAX_IO + 8);
    uint64_t no = 0;
    if (nt < 2 || strcmp(toks[0], "OUTPUTS") != 0 || !rt_parse_u64(toks[1], &no) ||
        no > RT_PLAN_MAX_IO || nt != (int)no + 2) {
        free(copy);
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "malformed OUTPUTS line");
        return false;
    }
    int *out_regs = (int *)malloc((no > 0 ? no : 1) * sizeof(int));
    if (!out_regs) { free(copy); strcpy(errcode, "ERR_OOM"); return false; }
    for (uint64_t i = 0; i < no; ++i) {
        uint64_t rv = 0;
        if (!rt_parse_u64(toks[2 + i], &rv) || rv >= RT_PLAN_MAX_OPS) {
            free(out_regs); free(copy); strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "bad output reg"); return false;
        }
        for (uint64_t j = 0; j < i; ++j) {
            if (out_regs[j] == (int)rv) {
                free(out_regs); free(copy); strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "duplicate output reg"); return false;
            }
        }
        out_regs[i] = (int)rv;
    }
    nt = split_ws(lines[2], toks, 8);
    uint64_t k = 0;
    if (nt != 2 || strcmp(toks[0], "NOPS") != 0 || !rt_parse_u64(toks[1], &k) ||
        k > RT_PLAN_MAX_OPS || (uint64_t)(nlines - 3) != k) {
        free(out_regs); free(copy); strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "malformed NOPS line"); return false;
    }
    for (uint64_t i = 0; i < no; ++i) {
        if ((uint64_t)out_regs[i] >= k) {
            free(out_regs); free(copy); strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "output reg out of range"); return false;
        }
    }

    RtCompiledPlan *pl = (RtCompiledPlan *)calloc(1, sizeof(RtCompiledPlan));
    RtPlanOp *ops = (RtPlanOp *)calloc(k > 0 ? k : 1, sizeof(RtPlanOp));
    int *expire_head = (int *)malloc((k > 0 ? k : 1) * sizeof(int));
    int *expire_next = (int *)malloc((k > 0 ? k : 1) * sizeof(int));
    int *last_use = (int *)malloc((k > 0 ? k : 1) * sizeof(int));
    bool *is_out = (bool *)calloc(k > 0 ? k : 1, sizeof(bool));
    if (!pl || !ops || !expire_head || !expire_next || !last_use || !is_out) {
        free(out_regs); free(copy); free(pl); free(ops); free(expire_head); free(expire_next); free(last_use); free(is_out);
        strcpy(errcode, "ERR_OOM"); return false;
    }
    pl->n_inputs = (int)ni;
    pl->n_outputs = (int)no;
    pl->n_ops = (int)k;
    pl->out_regs = out_regs;
    pl->ops = ops;
    pl->expire_head = expire_head;
    pl->expire_next = expire_next;
    for (uint64_t i = 0; i < k; ++i) { last_use[i] = (int)i; expire_head[i] = -1; expire_next[i] = -1; }
    for (uint64_t i = 0; i < no; ++i) is_out[out_regs[i]] = true;

    for (uint64_t i = 0; i < k; ++i) {
        int ont = split_ws(lines[3 + i], toks, RT_PLAN_MAX_IO + 16);
        if (ont <= 0) {
            free(last_use); free(is_out); free(copy); rt_plan_free_struct(pl);
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "empty plan op at %llu", (unsigned long long)i);
            return false;
        }
        if (!rt_plan_check_resident_refs(st, toks, ont, errcode, errbuf, errsz)) {
            *failed_at = (int)i;
            free(last_use); free(is_out); free(copy); rt_plan_free_struct(pl);
            return false;
        }
        errcode[0] = '\0';
        errbuf[0] = '\0';
        bool parsed_ok = strcmp(toks[0], "ADAMW_MULTI_STEP") == 0
            ? rt_plan_parse_adamw_multi(st, toks, ont, (int)ni, (int)i, last_use, &ops[i],
                                        &pl->has_adamw_multi_in_ref, errbuf, errsz)
            : rt_plan_parse_op(st, toks, ont, (int)ni, (int)i, last_use, &ops[i], errcode, errbuf, errsz);
        if (!parsed_ok) {
            *failed_at = (int)i;
            free(last_use); free(is_out); free(copy); rt_plan_free_struct(pl);
            if (!errcode[0]) strcpy(errcode, "ERR_PARSE");
            return false;
        }
        if (ops[i].kind == POP_PAGED_ATTN_APPEND) pl->has_paged_append = true;
        /* CR1-W2 begin */
        ops[i].run_count_ptr = &pl->run_count;
        /* CR1-W2 end */
    }
    free(copy);
    /* Reject POP_ALLOC ZERO_ONCE plan outputs before any rt_cuda_kernel_prepare_smem
     * call so pure plan validation failures leave no driver side effects (a later driver
     * refusal of cuFuncSetAttribute can still leave earlier kernels configured). */
    for (uint64_t i = 0; i < k; ++i) {
        if (ops[i].kind == POP_ALLOC && ops[i].dims[1] == 2) {
            if (is_out[i]) {
                *failed_at = (int)i;
                free(last_use); free(is_out); rt_plan_free_struct(pl);
                strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "plan ALLOC ZERO_ONCE cannot be a plan output");
                return false;
            }
            if (ops[i].dscratch) pl->has_zero_once = true;
        }
    }
    for (uint64_t i = 0; i < k; ++i) {
        if (ops[i].kind == POP_KERNEL_LAUNCH && ops[i].klaunch && ops[i].klaunch->smem_bytes > 0u) {
            errcode[0] = '\0';
            errbuf[0] = '\0';
            if (!rt_cuda_kernel_prepare_smem(st, &st->kernels[ops[i].klaunch->kid],
                                             ops[i].klaunch->smem_bytes, errcode, errbuf, errsz)) {
                *failed_at = (int)i;
                free(last_use); free(is_out); rt_plan_free_struct(pl);
                if (!errcode[0]) strcpy(errcode, "ERR_UNSUPPORTED");
                return false;
            }
        }
    }
    for (int i = (int)k - 1; i >= 0; --i) {
        if (!is_out[i]) {
            int lu = last_use[i];
            expire_next[i] = expire_head[lu];
            expire_head[lu] = i;
            if (ops[i].kind == POP_KERNEL_LAUNCH && ops[i].klaunch && !ops[i].klaunch->checked && lu == i) {
                ops[i].dims[7] = 1;
            }
        }
    }
    /* CR1-W3 begin */
    pl->last_use = last_use;
    pl->is_out = is_out;
    pl->arena_last_n_in = -1;
    if (!st->is_cuda && rt_plan_is_arena_safe(pl)) {
        const char *aen = getenv("ALIEN_ML_PLAN_ARENA");
        pl->arena_enable = !(aen && aen[0] == '0' && aen[1] == '\0');
    }
    /* CR1-W3 end */
    pl->id = rt_plan_make_id(st, slot_id);
    /* Enable CUDA Graph auto-capture on CUDA sessions for static-shape plans only
     * when explicitly opted in via ALIEN_ML_PLAN_CGRAPH=1. Default stays off so
     * existing callers (and byte-for-byte sync-count regression tests) are not
     * disturbed; high-level ml-compile-fast enables it when the reduce-overhead
     * path is desired. ALIEN_ML_PLAN_CGRAPH=0 unconditionally disables it. */
    if (st->is_cuda && st->cu.loaded && rt_cgraph_plan_supported(st) && rt_plan_is_cgraph_safe(pl)) {
        if (st->plan_cgraph_mode != 0) {
            pl->cgraph_enable = st->plan_cgraph_mode > 0;
        } else {
            const char *en = getenv("ALIEN_ML_PLAN_CGRAPH");
            pl->cgraph_enable = (en && en[0] == '1' && en[1] == '\0');
        }
    }
    pl->cg_mutates_ext = rt_plan_mutates_ext(pl);
    /* CR3-W1: zero-copy bound replay inputs (ALIEN_ML_PLAN_CG_BIND=0 keeps every input staged). */
    if (pl->cgraph_enable) {
        const char *ben = getenv("ALIEN_ML_PLAN_CG_BIND");
        pl->cg_bind_enable = !(ben && ben[0] == '0' && ben[1] == '\0');
        const char *cen = getenv("ALIEN_ML_PLAN_CG_BATCH_COPY");
        pl->cg_bcopy_enable = !(cen && cen[0] == '0' && cen[1] == '\0');
        rt_plan_cgp_env(pl); /* CR11-W5 */
        if (pl->has_adamw_multi_in_ref) pl->cg_patch_enable = false;
    }
    st->plans[slot_id] = pl;
    *out_plan_id = pl->id;
    return true;
}

/* Use the same f32 operation and exceptional-value rules as eager rt_ops: the activations are
 * rt_ops.h's one-lane helpers, equal to a lane of the vector tiles below and of eager EW_UNARY.
 * ReLU decides on the bit pattern (rt_relu_f32 / rt_relu_f64): the old isnan-guarded `a > 0`
 * select was if-converted into a signaling compare, raising FE_INVALID on a quiet-NaN lane. */
static inline float rt_cpu_fused_scalar(unsigned code, float a, float b) {
    switch (code) {
        case CF_ADD: return a + b;
        case CF_SUB: return a - b;
        case CF_MUL: return a * b;
        case CF_DIV: return a / b;
        case CF_NEG: return -a;
        case CF_ABS: return fabsf(a);
        case CF_SQRT: return sqrtf(a);
        case CF_RSQRT: return 1.0f / sqrtf(a);
        case CF_RELU: return rt_relu_f32(a);
        case CF_EXP: return rt_exp_f32(a);
        case CF_TANH: return rt_tanh_f32(a);
        case CF_SIGMOID: return rt_sigmoid_f32(a);
        case CF_SILU: return rt_silu_f32(a);
        case CF_GELU: return rt_gelu_f32(a);
        default: return 0.0f;
    }
}

static inline double rt_cpu_fused_scalar_wide(unsigned code, double a, double b) {
    switch (code) {
        case CF_ADD: return a + b;
        case CF_SUB: return a - b;
        case CF_MUL: return a * b;
        case CF_DIV: return a / b;
        case CF_NEG: return -a;
        case CF_ABS: return fabs(a);
        case CF_SQRT: return sqrt(a);
        case CF_RSQRT: return 1.0 / sqrt(a);
        case CF_RELU: return rt_relu_f64(a);
        default: return 0.0;
    }
}

static inline RtCpuFusedValue rt_cpu_fused_scalar_insn(const RtCpuFusedInsn *ins, const RtCpuFusedValue *r) {
    unsigned code = ins->code;
    if (code == CF_WIDEN) return (RtCpuFusedValue){.f64 = (double)r[ins->a].f32};
    if (code == CF_NARROW) return (RtCpuFusedValue){.f32 = (float)r[ins->a].f64};
    if (ins->wide)
        return (RtCpuFusedValue){.f64 = rt_cpu_fused_scalar_wide(code, r[ins->a].f64,
                                                              code <= CF_DIV ? r[ins->b].f64 : 0.0)};
    return (RtCpuFusedValue){.f32 = rt_cpu_fused_scalar(code, r[ins->a].f32,
                                                     code <= CF_DIV ? r[ins->b].f32 : 0.0f)};
}

#if defined(__AVX512F__)
/* Eager EW_UNARY's lane-wise kernels on one 16-column tile: each lane depends on its own input
 * alone (polynomial in range, trap-safe libm outside it), so tiles, scalar tail columns
 * (rt_cpu_fused_scalar) and eager agree bit for bit wherever a column falls. */
static inline __m512 rt_cpu_fused_activation(unsigned code, __m512 x) {
    switch (code) {
        case CF_EXP: return rt_avx512_exp_full_ps(x);
        case CF_TANH: return rt_avx512_tanh_ps(x);
        case CF_SIGMOID: return rt_avx512_sigmoid_ps(x);
        case CF_SILU: return rt_avx512_silu_ps(x);
        default: return rt_avx512_gelu_ps(x);
    }
}

/* Evaluate several independent tiles per dispatch, amortizing bytecode decode. */
#define RT_CPU_FUSED_TILES 4

typedef union {
    __m512 f32[RT_CPU_FUSED_TILES];
    struct { __m512d lo, hi; } f64[RT_CPU_FUSED_TILES];
} RtCpuFusedVec;

static inline __m512d rt_cpu_fused_vector_wide(unsigned code, __m512d a, __m512d b) {
    switch (code) {
        case CF_ADD: return _mm512_add_pd(a, b);
        case CF_SUB: return _mm512_sub_pd(a, b);
        case CF_MUL: return _mm512_mul_pd(a, b);
        case CF_DIV: return _mm512_div_pd(a, b);
        case CF_NEG:
            return _mm512_castsi512_pd(_mm512_xor_si512(_mm512_castpd_si512(a), _mm512_set1_epi64(INT64_MIN)));
        case CF_ABS:
            return _mm512_castsi512_pd(_mm512_and_si512(_mm512_castpd_si512(a), _mm512_set1_epi64(INT64_MAX)));
        case CF_SQRT: return _mm512_sqrt_pd(a);
        case CF_RSQRT: return _mm512_div_pd(_mm512_set1_pd(1.0), _mm512_sqrt_pd(a));
        default: return rt_avx512_relu_pd(a);
    }
}

/* Evaluate only the transitive tile dependencies of this sum or final output.
 * Row constants (including earlier reductions) already occupy their registers. */
static inline void rt_cpu_fused_tiles(const RtCpuFused *p, uint8_t result, int64_t col, int count,
                                     const float *const *src, RtCpuFusedVec *r) {
    uint32_t pending = p->insns[result].tiles;
    while (pending) {
        unsigned i = (unsigned)__builtin_ctz(pending);
        pending &= pending - 1;
        const RtCpuFusedInsn *ins = &p->insns[i];
        unsigned code = ins->code;
        if (code == CF_INPUT) {
            for (int k = 0; k < count; ++k) r[i].f32[k] = _mm512_loadu_ps(src[i] + col + 16 * k);
            continue;
        }
        if (code == CF_WIDEN) {
            for (int k = 0; k < count; ++k) {
                __m512 f = r[ins->a].f32[k];
                r[i].f64[k].lo = _mm512_cvtps_pd(_mm512_castps512_ps256(f));
                r[i].f64[k].hi = _mm512_cvtps_pd(_mm512_castps512_ps256(_mm512_shuffle_f32x4(f, f, 0x4e)));
            }
            continue;
        }
        if (code == CF_NARROW) {
            for (int k = 0; k < count; ++k) {
                __m512 lo = _mm512_castps256_ps512(_mm512_cvtpd_ps(r[ins->a].f64[k].lo));
                __m512 hi = _mm512_castps256_ps512(_mm512_cvtpd_ps(r[ins->a].f64[k].hi));
                r[i].f32[k] = _mm512_shuffle_f32x4(lo, hi, 0x44);
            }
            continue;
        }
        if (ins->wide) {
            for (int k = 0; k < count; ++k) {
                __m512d blo = code <= CF_DIV ? r[ins->b].f64[k].lo : _mm512_setzero_pd();
                __m512d bhi = code <= CF_DIV ? r[ins->b].f64[k].hi : _mm512_setzero_pd();
                r[i].f64[k].lo = rt_cpu_fused_vector_wide(code, r[ins->a].f64[k].lo, blo);
                r[i].f64[k].hi = rt_cpu_fused_vector_wide(code, r[ins->a].f64[k].hi, bhi);
            }
            continue;
        }
        const __m512 *a = r[ins->a].f32, *b = r[ins->b].f32;
        __m512 *out = r[i].f32;
#define CF_TILE_MAP(expr) do { for (int k = 0; k < count; ++k) out[k] = (expr); } while (0)
        switch (code) {
            case CF_ADD: CF_TILE_MAP(_mm512_add_ps(a[k], b[k])); break;
            case CF_SUB: CF_TILE_MAP(_mm512_sub_ps(a[k], b[k])); break;
            case CF_MUL: CF_TILE_MAP(_mm512_mul_ps(a[k], b[k])); break;
            case CF_DIV: CF_TILE_MAP(_mm512_div_ps(a[k], b[k])); break;
            case CF_NEG:
                CF_TILE_MAP(_mm512_castsi512_ps(_mm512_xor_si512(_mm512_castps_si512(a[k]), _mm512_set1_epi32(INT32_MIN))));
                break;
            case CF_ABS:
                CF_TILE_MAP(_mm512_castsi512_ps(_mm512_and_si512(_mm512_castps_si512(a[k]), _mm512_set1_epi32(INT32_MAX))));
                break;
            case CF_SQRT: CF_TILE_MAP(_mm512_sqrt_ps(a[k])); break;
            case CF_RSQRT: CF_TILE_MAP(_mm512_div_ps(_mm512_set1_ps(1.0f), _mm512_sqrt_ps(a[k]))); break;
            case CF_RELU: CF_TILE_MAP(rt_avx512_relu_ps(a[k])); break;
            default: CF_TILE_MAP(rt_cpu_fused_activation(code, a[k])); break;
        }
#undef CF_TILE_MAP
    }
}
static inline int rt_cpu_fused_tile_count(int64_t remaining) {
    int64_t full = remaining / 16;
    return (int)(full < RT_CPU_FUSED_TILES ? full : RT_CPU_FUSED_TILES);
}

/* Direct widened norm inputs avoid decoding the same load/cast/square program
 * twice. Keep the eager reduction's f64 summation order and the f32 cast. */
static inline double rt_cpu_fused_wide_sum(const float *in, int64_t n, bool square) {
    double sum = 0.0;
    int64_t j = 0;
    for (; j + 8 <= n; j += 8) {
        double lanes[8];
        __m512d x = _mm512_cvtps_pd(_mm256_loadu_ps(in + j));
        if (square) x = _mm512_mul_pd(x, x);
        _mm512_storeu_pd(lanes, x);
        for (int k = 0; k < 8; ++k) sum += lanes[k];
    }
    for (; j < n; ++j) {
        double x = (double)in[j];
        sum += square ? x * x : x;
    }
    return sum;
}
#endif

/* Scalar tail and portable fallback. Register writes round each graph node to
 * f32, just like the eager temporary buffers. */
static inline RtCpuFusedValue rt_cpu_fused_lane(const RtCpuFused *p, uint8_t result, int64_t col,
                                                 const float *const *src, RtCpuFusedValue *r) {
    uint32_t pending = p->insns[result].tiles;
    while (pending) {
        unsigned i = (unsigned)__builtin_ctz(pending);
        pending &= pending - 1;
        const RtCpuFusedInsn *ins = &p->insns[i];
        r[i] = ins->code == CF_INPUT ? (RtCpuFusedValue){.f32 = src[i][col]} : rt_cpu_fused_scalar_insn(ins, r);
    }
    return r[result];
}

/* Work is split into units of one row and `chunk` output columns (chunk == cols unless the
 * program has no row sums, see rt_plan_cpu_fused); `row_chunks` units cover one row. */
typedef struct {
    const RtCpuFused *prog;
    const float *inputs[RT_CPU_FUSED_REGS];
    float *out;
    int64_t chunk, row_chunks;
} RtCpuFusedTask;

/* Evaluates the row-level instructions of `row`, then its output columns [c0, c1). Every
 * column is a lane-wise function of its own inputs and the row values, so any 64-aligned split
 * of a row writes exactly the bits a whole-row pass would. */
static void rt_cpu_fused_row(const RtCpuFusedTask *task, int64_t row, int64_t c0, int64_t c1) {
    const RtCpuFused *p = task->prog;
    const uint8_t result = (uint8_t)(p->count - 1);
    const float *src[RT_CPU_FUSED_REGS];
    RtCpuFusedValue r[RT_CPU_FUSED_REGS];
#if defined(__AVX512F__)
    RtCpuFusedVec v[RT_CPU_FUSED_REGS];
#endif
    for (int i = 0; i < p->count; ++i) {
        if (p->insns[i].code == CF_INPUT) {
            unsigned mode = p->insns[i].layout;
            src[i] = task->inputs[i] + (mode == CF_MATRIX ? row * p->cols : mode == CF_ROW ? row : 0);
        }
    }
    for (int j = 0; j < p->n_row_insns; ++j) {
        unsigned i = p->row_insns[j];
        const RtCpuFusedInsn *ins = &p->insns[i];
#if defined(__AVX512F__)
        if (ins->wide_sum_input) {
            r[i].f64 = rt_cpu_fused_wide_sum(src[ins->wide_sum_input - 1], p->cols, ins->wide_sum_square);
        } else
#endif
        if (ins->code == CF_SUM && ins->wide) {
            /* Eager f64 sums contiguous axes in index order. Keep that order
             * even though the producer can compute a whole vector at once. */
            int64_t col = 0;
            double sum = 0.0;
#if defined(__AVX512F__)
            for (int count; (count = rt_cpu_fused_tile_count(p->cols - col)) > 0; col += 16 * count) {
                rt_cpu_fused_tiles(p, ins->a, col, count, src, v);
                for (int k = 0; k < count; ++k) {
                    double lanes[16];
                    _mm512_storeu_pd(lanes, v[ins->a].f64[k].lo);
                    _mm512_storeu_pd(lanes + 8, v[ins->a].f64[k].hi);
                    for (int j2 = 0; j2 < 16; ++j2) sum += lanes[j2];
                }
            }
#endif
            for (; col < p->cols; ++col) sum += rt_cpu_fused_lane(p, ins->a, col, src, r).f64;
            r[i].f64 = sum;
        } else if (ins->code == CF_SUM) {
            int64_t col = 0;
            float sum = 0.0f;
#if defined(__AVX512F__)
            if (p->cols >= 16) {
                __m512 acc = _mm512_setzero_ps();
                for (int count; (count = rt_cpu_fused_tile_count(p->cols - col)) > 0; col += 16 * count) {
                    rt_cpu_fused_tiles(p, ins->a, col, count, src, v);
                    for (int k = 0; k < count; ++k) acc = _mm512_add_ps(acc, v[ins->a].f32[k]);
                }
                sum = _mm512_reduce_add_ps(acc);
            }
#endif
            for (; col < p->cols; ++col) sum += rt_cpu_fused_lane(p, ins->a, col, src, r).f32;
            r[i].f32 = sum;
        } else if (ins->code == CF_INPUT) {
            r[i].f32 = *src[i];
        } else if (ins->code == CF_LITERAL || ins->code == CF_LITERAL64) {
            r[i] = ins->literal;
        } else {
            r[i] = rt_cpu_fused_scalar_insn(ins, r);
        }
#if defined(__AVX512F__)
        if (ins->splat) {
            for (int k = 0; k < RT_CPU_FUSED_TILES; ++k) {
                if (ins->wide) v[i].f64[k].lo = v[i].f64[k].hi = _mm512_set1_pd(r[i].f64);
                else v[i].f32[k] = _mm512_set1_ps(r[i].f32);
            }
        }
#endif
    }
    float *out = task->out + row * p->cols;
    int64_t col = c0;
#if defined(__AVX512F__)
    for (int count; (count = rt_cpu_fused_tile_count(c1 - col)) > 0; col += 16 * count) {
        rt_cpu_fused_tiles(p, result, col, count, src, v);
        for (int k = 0; k < count; ++k) _mm512_storeu_ps(out + col + 16 * k, v[result].f32[k]);
    }
#endif
    for (; col < c1; ++col) out[col] = rt_cpu_fused_lane(p, result, col, src, r).f32;
}

/* Runs one contiguous span of (row, column chunk) units per worker. */
static void rt_cpu_fused_worker(void *ctx, int tid, int nt) {
    const RtCpuFusedTask *task = ctx;
    const RtCpuFused *p = task->prog;
    const int64_t units = p->rows * task->row_chunks;
    const int64_t u0 = units * tid / nt, u1 = units * (tid + 1) / nt;
    for (int64_t u = u0; u < u1; ++u) {
        int64_t row = u / task->row_chunks, c0 = (u % task->row_chunks) * task->chunk;
        int64_t c1 = p->cols - c0 > task->chunk ? c0 + task->chunk : p->cols;
        rt_cpu_fused_row(task, row, c0, c1);
    }
}

/* Below this many elements a program with fewer rows than pool threads stays on thread 0. */
#define RT_CPU_FUSED_SPLIT_MIN 32768

static bool rt_plan_cpu_fused(RtState *st, const RtCpuFused *p, RtSlot *const *in_slots,
                              uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtCpuFusedTask task = {.prog = p};
    const int64_t total = p->rows * p->cols;
    for (int i = 0; i < p->count; ++i) {
        const RtCpuFusedInsn *ins = &p->insns[i];
        if (ins->code != CF_INPUT) continue;
        const RtSlot *s = in_slots[ins->input];
        int64_t want = (ins->layout & CF_COL ? p->cols : 1) * (ins->layout & CF_ROW ? p->rows : 1);
        if (!s || s->is_cuda || s->dtype != DT_F32 || s->numel != want)
            return rt_op_err(errcode, errbuf, errsz, "SHAPE_MISMATCH", "CPU_FUSED input layout or dtype mismatch");
        task.inputs[i] = s->host_ptr;
    }
    int slot = rt_alloc_slot_ex(st, DT_F32, total, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    task.out = st->slots[slot].host_ptr;
    task.chunk = p->cols;
    task.row_chunks = 1;
    bool has_sum = false;
    for (int i = 0; i < p->count; ++i) has_sum |= p->insns[i].code == CF_SUM;
    int max_threads = p->rows >= 4 && total >= 4096 ?
        (int)(p->rows < RT_POOL_MAX_THREADS ? p->rows : RT_POOL_MAX_THREADS) : 1;
    if (!has_sum && p->rows < RT_POOL_MAX_THREADS && total >= RT_CPU_FUSED_SPLIT_MIN) {
        /* Few rows (a rank-1 program is one row): also split columns into 64-aligned chunks
         * (four 16-lane tiles) so every pool thread gets work. Row sums need whole rows. */
        int64_t per_row = (RT_POOL_MAX_THREADS + p->rows - 1) / p->rows;
        int64_t chunk = (p->cols + per_row - 1) / per_row;
        chunk = (chunk + 63) & ~(int64_t)63;
        task.chunk = chunk;
        task.row_chunks = (p->cols + chunk - 1) / chunk;
        int64_t units = p->rows * task.row_chunks;
        max_threads = (int)(units < RT_POOL_MAX_THREADS ? units : RT_POOL_MAX_THREADS);
    }
    rt_pool_run(&st->pool, max_threads, rt_cpu_fused_worker, &task);
    return true;
}

/* A token consists of one head row per KV head, strided by block_size in each pool. */
static void rt_plan_kv_copy(const RtPlanKvUndo *u, bool restore) {
    for (size_t h = 0; h < u->heads; ++h) {
        uint8_t *k = u->k + h * u->head_stride, *v = u->v + h * u->head_stride;
        uint8_t *saved = u->saved + 2 * h * u->head_bytes;
        if (restore) {
            memcpy(k, saved, u->head_bytes);
            memcpy(v, saved + u->head_bytes, u->head_bytes);
        } else {
            memcpy(saved, k, u->head_bytes);
            memcpy(saved + u->head_bytes, v, u->head_bytes);
        }
    }
}

/* CR5-W1: lends a rerouted column reduction this op's plan-owned partial-sum scratch, grown
 * only outside capture (the pre-capture warm-up runs every op first), so the captured graph
 * replays into a buffer no other op or allocation can receive. True with st->colred_ws left 0
 * when the launch is not rerouted or needs no partials; false (the op fails, so a capture is
 * abandoned and the eager rerun reports it) when the scratch cannot be reserved, since a
 * successful launch must never fall back to another summation order. */
static bool rt_plan_colred_lend(RtState *st, const RtPlanOp *op, const RtPlanKernelLaunch *kl,
                                const AlienArg *kargs, RtSlot *const *kslots,
                                char *errcode, char *errbuf, size_t errsz) {
    const RtKernel *k = &st->kernels[kl->kid];
    int64_t dims[3];
    CUdeviceptr in = 0, out = 0;
    if (!rt_colred_try_route(k, kl->gx, kl->gy, kl->gz, kl->nargs, kargs, kslots, dims, &in, &out)) return true;
    size_t need = rt_colred_scratch_bytes(dims[0], dims[1], dims[2], k->colred);
    bool fresh = false;
    if (need == 0) return true;
    if (!rt_cuda_scratch_ensure(st, op->dscratch, need, &fresh, errcode, errbuf, errsz)) return false;
    st->colred_ws = op->dscratch->ptr;
    st->colred_ws_bytes = op->dscratch->bytes;
    return true;
}

static bool rt_plan_exec_op(RtState *st, const RtPlanOp *op,
                            const uint64_t *reg_h, RtSlot *const *in_slots,
                            uint64_t *out_h, bool *mutated_ext, RtPlanKvTxn *kv_txn,
                            char *errcode, char *errbuf, size_t errsz) {
    switch (op->kind) {
        case POP_CPU_FUSED:
            return rt_plan_cpu_fused(st, op->cpu_fused, in_slots, out_h, errcode, errbuf, errsz);
        case POP_CPU_VERB: {
            const RtCpuVerbOp *cv = op->cpu_verb;
            char *rtoks[24];
            RtSlot *dslots[24];
            for (int ti = 0; ti < cv->ntoks; ++ti) {
                rtoks[ti] = (char *)cv->toks[ti];
                dslots[ti] = NULL;
            }
            for (int ri = 0; ri < cv->nrefs; ++ri) {
                RtSlot *rs = rt_plan_resolve_slot(st, &op->refs[ri], reg_h, in_slots);
                if (!rs) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
                dslots[cv->ref_pos[ri]] = rs;
            }
            int fr = rt_cpu_fused_exec_slots(st, rtoks, cv->ntoks, true, NULL, 0, dslots,
                                             out_h, errcode, errbuf, errsz);
            return fr == 1;
        }
        /* CR3-W1 begin */
        case POP_ALLOC:
            return rt_plan_exec_alloc(st, op, out_h, errcode, errbuf, errsz);
        case POP_TOPK_F32:
            return rt_plan_exec_topk(st, op, reg_h, in_slots, out_h, errcode, errbuf, errsz);
        /* CR3-W1 end */
        case POP_FILL:
            if (st->is_cuda) return rt_cuda_fill(st, op->dtype, op->dims[0], &op->scalar, out_h, errcode, errbuf, errsz);
            return rt_op_fill(st, op->dtype, op->dims[0], &op->scalar, out_h, errcode, errbuf, errsz);
        case POP_ARANGE:
            return rt_op_arange(st, op->dtype, op->dims[0], out_h, errcode, errbuf, errsz);
        case POP_EW_UNARY: {
            RtSlot *s = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);

            if (!s) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            /* CR3-W2 begin: f32 exp / silu / rsqrt run on the stream-ordered CUDA vec kernels (plan + graph safe). */
            if (st->is_cuda) return rt_cuda_vec_unary(st, op->sub_op, s, out_h, errcode, errbuf, errsz);
            /* CR3-W2 end */
            return rt_op_ew_unary(st, op->sub_op, s, out_h, errcode, errbuf, errsz);
        }
        case POP_EW_BINARY: {
            RtSlot *sa = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sb = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);

            if (!sa || !sb) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            /* CR2-W3 begin: equal-numel f32 add / sub / mul / div (and CR3-W2 NaN-propagating max) run on the CUDA vec kernels. */
            if (st->is_cuda) return rt_cuda_vec_bin(st, op->sub_op, sa, sb, out_h, errcode, errbuf, errsz);
            /* CR2-W3 end */
            return rt_op_ew_binary(st, op->sub_op, sa, sb, out_h, errcode, errbuf, errsz);
        }
        case POP_EW_TERNARY: {
            RtSlot *sc = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sa = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *sb = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);

            if (!sc || !sa || !sb) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_ew_ternary_where(st, sc, sa, sb, out_h, errcode, errbuf, errsz);
        }
        case POP_CAST: {
            RtSlot *s = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);

            if (!s) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_cast(st, op->dtype, s, out_h, errcode, errbuf, errsz);
        }
        case POP_COPY_STRIDED: {
            RtSlot *s = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);

            if (!s) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            /* CR2-W3 begin: f32 strided copies (contiguous slices become one D2D copy) on CUDA. */
            if (st->is_cuda) {
                int64_t iter_n = 1;
                int rank = (int)op->dims[0];
                if (rank < 1 || rank > 8) {
                    strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "bad CUDA COPY_STRIDED rank"); return false;
                }
                /* Reject what the f32 kernel would refuse before allocating and zero-filling the output. */
                if (!s->is_cuda || s->dtype != DT_F32 || op->in_st[rank - 1] != 1 || op->out_st[rank - 1] != 1) {
                    strcpy(errcode, "ERR_INVALID_ARG");
                    snprintf(errbuf, errsz, "CUDA COPY_STRIDED needs a device f32 source and unit inner strides");
                    return false;
                }
                for (int d = 0; d < rank; ++d) {
                    if (op->shape[d] < 0 || __builtin_mul_overflow(iter_n, op->shape[d], &iter_n)) {
                        strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "bad CUDA COPY_STRIDED shape"); return false;
                    }
                }
                bool cover = rt_strided_dense_cover(rank, op->shape, op->out_st, op->dims[3], op->dims[2], iter_n);
                int oslot = rt_alloc_slot_ex(st, DT_F32, op->dims[2], false, out_h, errbuf, errsz);
                if (oslot < 0) { strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM"); return false; }
                if (!cover && st->slots[oslot].nbytes > 0 &&
                    st->cu.cuMemsetD32Async(st->slots[oslot].dev_ptr, 0u, (size_t)op->dims[2], st->cu.stream) != CUDA_SUCCESS) {
                    rt_free_slot_idx(st, oslot); *out_h = 0;
                    strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "CUDA COPY_STRIDED zero fill failed"); return false;
                }
                if (!rt_cuda_vec_copy_row_strided_into(st, s, &st->slots[oslot], rank, op->dims[1], op->shape, op->in_st,
                                                       op->dims[3], op->out_st, errcode, errbuf, errsz)) {
                    rt_free_slot_idx(st, oslot); *out_h = 0;
                    return false;
                }
                return true;
            }
            /* CR2-W3 end */
            return rt_op_copy_strided(st, s, (int)op->dims[0], op->dims[1], op->shape, op->in_st,
                                      op->dims[2], op->dims[3], op->out_st, out_h, errcode, errbuf, errsz);
        }
        case POP_CONCAT2: {
            RtSlot *sa = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sb = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);

            if (!sa || !sb) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_concat2(st, sa, sb, op->dims[0], op->dims[1], op->dims[2], out_h, errcode, errbuf, errsz);
        }
        case POP_GEMM: {
            RtSlot *sa = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sb = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);

            if (!sa || !sb) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            if (st->is_cuda) {
                int64_t M = op->dims[0], N = op->dims[1], K = op->dims[2], mn = 0;
                if (!st->cublas.loaded || M < 0 || N < 0 || K < 0 || __builtin_mul_overflow(M, N, &mn)) {
                    strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "CUDA plan GEMM error"); return false;
                }
                int oslot = rt_alloc_slot(st, sa->dtype, mn, out_h, errbuf, errsz);
                if (oslot < 0) { strcpy(errcode, "ERR_OOM"); return false; }
                if (!rt_cublas_gemm(st, sa, sb, &st->slots[oslot], M, N, K, op->dims[3] != 0, op->dims[4] != 0, errbuf, errsz)) {
                    rt_free_slot_idx(st, oslot); *out_h = 0; strcpy(errcode, "ERR_CUDA"); return false;
                }
                return true;
            }
            /* Same engine and bits as the GEMM verb (rt_gemm.h), so a compiled plan runs the 2-D tiled
             * f32 kernel too; everything it does not cover falls back to rt_op_gemm. */
            return rt_gemm2_op(st, sa, sb, op->dims[0], op->dims[1], op->dims[2],
                               op->dims[3] != 0, op->dims[4] != 0, out_h, errcode, errbuf, errsz);
        }
        case POP_BMM: {
            RtSlot *sa = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sb = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);

            if (!sa || !sb) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            if (st->is_cuda) {
                int64_t B = op->dims[0], M = op->dims[1], N = op->dims[2], K = op->dims[3], mn = 0, bmn = 0;
                if (!st->cublas.loaded || B < 0 || M < 0 || N < 0 || K < 0 ||
                    __builtin_mul_overflow(M, N, &mn) || __builtin_mul_overflow(B, mn, &bmn)) {
                    strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "CUDA plan BMM error"); return false;
                }
                int oslot = rt_alloc_slot(st, sa->dtype, bmn, out_h, errbuf, errsz);
                if (oslot < 0) { strcpy(errcode, "ERR_OOM"); return false; }
                if (!rt_cublas_bmm(st, sa, sb, &st->slots[oslot], B, M, N, K, op->dims[4] != 0, op->dims[5] != 0, errbuf, errsz)) {
                    rt_free_slot_idx(st, oslot); *out_h = 0; strcpy(errcode, "ERR_CUDA"); return false;
                }
                return true;
            }
            return rt_gemm2_bmm_op(st, sa, sb, op->dims[0], op->dims[1], op->dims[2], op->dims[3],
                                   op->dims[4] != 0, op->dims[5] != 0, out_h, errcode, errbuf, errsz);
        }
        case POP_BMM_EX: {
            RtSlot *sa = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sb = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            if (!sa || !sb) {
                strcpy(errcode, "ERR_STALE_HANDLE");
                snprintf(errbuf, errsz, "stale handle");
                return false;
            }
            if (st->is_cuda) {
                return rt_cuda_op_bmm_ex(st, sa, sb,
                                         op->dims[0], op->dims[1], op->dims[2], op->dims[3],
                                         op->dims[4] != 0, op->dims[5] != 0,
                                         op->dtype, op->scalar.val.f32, op->dscratch,
                                         out_h, errcode, errbuf, errsz);
            }
            return rt_op_bmm_ex(st, sa, sb,
                                op->dims[0], op->dims[1], op->dims[2], op->dims[3],
                                op->dims[4] != 0, op->dims[5] != 0,
                                op->dtype, op->scalar.val.f32,
                                out_h, errcode, errbuf, errsz);
        }
        case POP_REDUCE_AXIS: {
            RtSlot *s = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);

            if (!s) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_reduce_axis(st, op->sub_op, s, op->dims[0], op->dims[1], op->dims[2],
                                     out_h, errcode, errbuf, errsz);
        }
        case POP_GATHER: {
            RtSlot *stbl = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sidx = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);

            if (!stbl || !sidx) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_gather(st, stbl, sidx, op->dims[0], op->dims[1], out_h, errcode, errbuf, errsz);
        }
        case POP_QGATHER: {
            RtSlot *sqw = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *ssc = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *sidx = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);

            if (!sqw || !ssc || !sidx) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_qd_op_gather(st, op->sub_op, sqw, ssc, sidx, op->dims[0], op->dims[1], out_h, errcode, errbuf, errsz);
        }
        case POP_SCATTER_ADD: {
            RtSlot *sidx = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *ssrc = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);

            if (!sidx || !ssrc) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_scatter_add(st, op->dims[0], op->dims[1], sidx, ssrc, out_h, errcode, errbuf, errsz);
        }
        case POP_EMBEDDING_BAG: {
            RtSlot *stbl = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sval = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *soff = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            RtSlot *sw = (op->refs[3].kind == REF_NONE) ? NULL : rt_plan_resolve_slot(st, &op->refs[3], reg_h, in_slots);

            if (!stbl || !sval || !soff || (op->refs[3].kind != REF_NONE && !sw)) {
                strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
            }
            if (st->is_cuda)
                return rt_cuda_op_embedding_bag(st, stbl, sval, soff, sw,
                                                op->dims[0], op->dims[1], op->dims[2], (int)op->dims[3],
                                                out_h, errcode, errbuf, errsz);
            return rt_op_embedding_bag(st, stbl, sval, soff, sw,
                                       op->dims[0], op->dims[1], op->dims[2], (int)op->dims[3],
                                       out_h, errcode, errbuf, errsz);
        }
        case POP_EMBEDDING_BAG_BWD: {
            RtSlot *sgo = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sval = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *soff = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            RtSlot *sw = (op->refs[3].kind == REF_NONE) ? NULL : rt_plan_resolve_slot(st, &op->refs[3], reg_h, in_slots);

            if (!sgo || !sval || !soff || (op->refs[3].kind != REF_NONE && !sw)) {
                strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
            }
            if (st->is_cuda)
                return rt_cuda_op_embedding_bag_bwd(st, sgo, sval, soff, sw,
                                                    op->dims[0], op->dims[1], op->dims[2], (int)op->dims[3],
                                                    out_h, errcode, errbuf, errsz);
            return rt_op_embedding_bag_bwd(st, sgo, sval, soff, sw,
                                           op->dims[0], op->dims[1], op->dims[2], (int)op->dims[3],
                                           out_h, errcode, errbuf, errsz);
        }
        case POP_ROWWISE_ADAGRAD_STATE: {
            RtSlot *sw = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sg = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *ss = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);

            if (!sw || !sg || !ss) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            if (st->is_cuda)
                return rt_cuda_op_rowwise_adagrad_state(st, sw, sg, ss, op->dims[0], op->dims[1], op->fparams[0],
                                                        out_h, errcode, errbuf, errsz);
            return rt_op_rowwise_adagrad_state(st, sw, sg, ss, op->dims[0], op->dims[1], op->fparams[0],
                                               out_h, errcode, errbuf, errsz);
        }
        case POP_ROWWISE_ADAGRAD_PARAM: {
            RtSlot *sw = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sg = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *ss = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);

            if (!sw || !sg || !ss) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            if (st->is_cuda)
                return rt_cuda_op_rowwise_adagrad_param(st, sw, sg, ss, op->dims[0], op->dims[1],
                                                        op->fparams[0], op->fparams[1], op->fparams[2],
                                                        out_h, errcode, errbuf, errsz);
            return rt_op_rowwise_adagrad_param(st, sw, sg, ss, op->dims[0], op->dims[1],
                                               op->fparams[0], op->fparams[1], op->fparams[2],
                                               out_h, errcode, errbuf, errsz);
        }
        case POP_JAGGED_TO_PADDED: {
            RtSlot *sv = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *so = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            if (!sv || !so) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            if (sv->dtype != op->dtype) {
                strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "jagged pad dtype mismatch"); return false;
            }
            if (st->is_cuda)
                return rt_cuda_op_jagged_to_padded(st, sv, so, op->dims[0], op->dims[1], op->dims[2],
                                                   &op->scalar, out_h, errcode, errbuf, errsz);
            return rt_op_jagged_to_padded(st, sv, so, op->dims[0], op->dims[1], op->dims[2],
                                          &op->scalar, out_h, errcode, errbuf, errsz);
        }
        case POP_PADDED_TO_JAGGED: {
            RtSlot *sd = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *so = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);

            if (!sd || !so) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            if (st->is_cuda)
                return rt_cuda_op_padded_to_jagged(st, sd, so, op->dims[0], op->dims[1], op->dims[2], op->dims[3],
                                                   out_h, errcode, errbuf, errsz);
            return rt_op_padded_to_jagged(st, sd, so, op->dims[0], op->dims[1], op->dims[2], op->dims[3],
                                          out_h, errcode, errbuf, errsz);
        }
        case POP_ARGSORT: {
            RtSlot *si = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);

            if (!si) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            if (st->is_cuda)
                return rt_cuda_op_argsort(st, si, op->dims[0], op->dims[1], op->dims[2], op->dims[3] != 0,
                                          out_h, errcode, errbuf, errsz);
            return rt_op_argsort(st, si, op->dims[0], op->dims[1], op->dims[2], op->dims[3] != 0,
                                 out_h, errcode, errbuf, errsz);
        }
        case POP_BUCKETIZE: {
            RtSlot *si = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sb = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);

            if (!si || !sb) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            if (st->is_cuda)
                return rt_cuda_op_bucketize(st, si, sb, op->dims[0] != 0, out_h, errcode, errbuf, errsz);
            return rt_op_bucketize(st, si, sb, op->dims[0] != 0, out_h, errcode, errbuf, errsz);
        }
        case POP_UNIQUE_CONSECUTIVE: {
            RtSlot *si = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);

            if (!si) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            if (st->is_cuda)
                return rt_cuda_op_unique_consecutive(st, si, out_h, errcode, errbuf, errsz);
            return rt_op_unique_consecutive(st, si, out_h, errcode, errbuf, errsz);
        }
        case POP_HSTU_ATTN_FWD: {
            RtSlot *sq = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sk = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *sv = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            RtSlot *so = rt_plan_resolve_slot(st, &op->refs[3], reg_h, in_slots);
            RtSlot *sb = (op->refs[4].kind == REF_NONE) ? NULL : rt_plan_resolve_slot(st, &op->refs[4], reg_h, in_slots);
            if (!sq || !sk || !sv || !so || (op->refs[4].kind != REF_NONE && !sb)) {
                strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
            }
            /* CR2-W3 begin */
            if (st->is_cuda)
                return rt_cuda_op_hstu_fwd(st, sq, sk, sv, so, sb,
                                           op->dims[0], op->dims[1], op->dims[2], op->dims[3],
                                           op->dims[4], op->dims[5], op->fparams[0],
                                           op->dims[6], op->dims[7],
                                           out_h, errcode, errbuf, errsz);
            /* CR2-W3 end */
            return rt_op_hstu_attn_fwd(st, sq, sk, sv, so, sb,
                                       op->dims[0], op->dims[1], op->dims[2], op->dims[3],
                                       op->dims[4], op->dims[5], op->fparams[0],
                                       op->dims[6], op->dims[7],
                                       out_h, errcode, errbuf, errsz);
        }
        case POP_HSTU_ATTN_BWD: {
            RtSlot *sdo = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sq  = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *sk  = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            RtSlot *sv  = rt_plan_resolve_slot(st, &op->refs[3], reg_h, in_slots);
            RtSlot *so  = rt_plan_resolve_slot(st, &op->refs[4], reg_h, in_slots);
            RtSlot *sb  = (op->refs[5].kind == REF_NONE) ? NULL : rt_plan_resolve_slot(st, &op->refs[5], reg_h, in_slots);
            if (!sdo || !sq || !sk || !sv || !so || (op->refs[5].kind != REF_NONE && !sb)) {
                strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
            }
            /* CR2-W3 begin */
            if (st->is_cuda)
                return rt_cuda_op_hstu_bwd(st, sdo, sq, sk, sv, so, sb,
                                           op->dims[0], op->dims[1], op->dims[2], op->dims[3],
                                           op->dims[4], op->dims[5], op->fparams[0],
                                           op->dims[6], op->dims[7],
                                           out_h, errcode, errbuf, errsz);
            /* CR2-W3 end */
            return rt_op_hstu_attn_bwd(st, sdo, sq, sk, sv, so, sb,
                                       op->dims[0], op->dims[1], op->dims[2], op->dims[3],
                                       op->dims[4], op->dims[5], op->fparams[0],
                                       op->dims[6], op->dims[7],
                                       out_h, errcode, errbuf, errsz);
        }
        case POP_TBE_FWD: {
            RtSlot *sw = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sro = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *si = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            RtSlot *sbo = rt_plan_resolve_slot(st, &op->refs[3], reg_h, in_slots);
            RtSlot *spsw = (op->refs[4].kind == REF_NONE) ? NULL : rt_plan_resolve_slot(st, &op->refs[4], reg_h, in_slots);
            if (!sw || !sro || !si || !sbo || (op->refs[4].kind != REF_NONE && !spsw)) {
                strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
            }
            /* CR2-W3 begin */
            if (st->is_cuda)
                return rt_cuda_op_tbe_fwd(st, sw, sro, si, sbo, spsw,
                                          op->dims[0], op->dims[1], op->dims[2], (int)op->dims[3],
                                          out_h, errcode, errbuf, errsz);
            /* CR2-W3 end */
            return rt_op_tbe_fwd(st, sw, sro, si, sbo, spsw,
                                 op->dims[0], op->dims[1], op->dims[2], (int)op->dims[3],
                                 out_h, errcode, errbuf, errsz);
        }
        case POP_TBE_BWD_ADAGRAD: {
            RtSlot *sw = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sa = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *sd = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            RtSlot *sro = rt_plan_resolve_slot(st, &op->refs[3], reg_h, in_slots);
            RtSlot *si = rt_plan_resolve_slot(st, &op->refs[4], reg_h, in_slots);
            RtSlot *sbo = rt_plan_resolve_slot(st, &op->refs[5], reg_h, in_slots);
            RtSlot *spsw = (op->refs[6].kind == REF_NONE) ? NULL : rt_plan_resolve_slot(st, &op->refs[6], reg_h, in_slots);
            if (!sw || !sa || !sd || !sro || !si || !sbo || (op->refs[6].kind != REF_NONE && !spsw)) {
                strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
            }
            /* CR2-W3 begin */
            if (st->is_cuda) {
                /* Inside a caller's CGRAPH_BEGIN capture the caller's graph must not embed the
                 * plan-owned scratch (PLAN_FREE would free it under the graph): a temporary pooled
                 * slot is used instead, which CGRAPH_END pins for the graph's lifetime. */
                bool caller_capture = st->cu.is_capturing && !st->plan_own_capture;
                RtCudaScratch *tps = caller_capture ? NULL : op->dscratch;
                if (!rt_cuda_op_tbe_bwd_adagrad(st, sw, sa, sd, sro, si, sbo, spsw,
                                                op->dims[0], op->dims[1], op->dims[2],
                                                op->fparams[0], op->fparams[1], op->fparams[2],
                                                (int)op->dims[3], (int)op->dims[5], tps, out_h,
                                                errcode, errbuf, errsz))
                    return false;
                /* Only an executed (not recorded, not warm-up) update mutates caller state. */
                if ((op->refs[0].kind != REF_REG || op->refs[1].kind != REF_REG) && mutated_ext &&
                    !st->cu.is_capturing && !st->plan_warmup_dry)
                    *mutated_ext = true;
                return true;
            }
            /* CR2-W3 end */
            int64_t active_rows = 0;
            /* CR1-W2 begin */
            uint64_t plan_run_idx = op->run_count_ptr ? *op->run_count_ptr : 0;
            uint64_t sr_step = (uint64_t)op->dims[7] + plan_run_idx;
            if (op->refs[7].kind != REF_NONE) {
                RtSlot *sstep = rt_plan_resolve_slot(st, &op->refs[7], reg_h, in_slots);
                if (!sstep) {
                    strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale step handle"); return false;
                }
                if (sstep->is_cuda || sstep->dtype != DT_I64 || sstep->numel < 1) {
                    strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "plan TBE_BWD_ADAGRAD_SR step ref must be host i64 scalar"); return false;
                }
                int64_t raw_step = *(const int64_t *)sstep->host_ptr;
                if (raw_step < 0) {
                    strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "plan TBE_BWD_ADAGRAD_SR step must be non-negative"); return false;
                }
                sr_step = (uint64_t)raw_step;
            }
            if (!rt_op_tbe_bwd_adagrad_ex(st, sw, sa, sd, sro, si, sbo, spsw,
                                          op->dims[0], op->dims[1], op->dims[2],
                                          op->fparams[0], op->fparams[1], op->fparams[2],
                                          (int)op->dims[3], true,
                                          (int)op->dims[5], (uint64_t)op->dims[6], sr_step,
                                          NULL, NULL, &active_rows,
                                          errcode, errbuf, errsz)) {
                return false;
            }
            /* CR1-W2 end */
            if ((op->refs[0].kind != REF_REG || op->refs[1].kind != REF_REG) && mutated_ext) {
                *mutated_ext = true;
            }
            /* CR1-W3 begin */
            int cslot = rt_alloc_slot_ex(st, DT_I64, 1, false, out_h, errbuf, errsz);
            /* CR1-W3 end */
            if (cslot < 0) { strcpy(errcode, "ERR_OOM"); return false; }
            *(int64_t *)st->slots[cslot].host_ptr = active_rows;
            return true;
        }
        case POP_TBE_QUANT_FWD: {
            RtSlot *sq = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sp = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *sro = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            RtSlot *si = rt_plan_resolve_slot(st, &op->refs[3], reg_h, in_slots);
            RtSlot *sbo = rt_plan_resolve_slot(st, &op->refs[4], reg_h, in_slots);
            RtSlot *spsw = (op->refs[5].kind == REF_NONE) ? NULL : rt_plan_resolve_slot(st, &op->refs[5], reg_h, in_slots);
            if (!sq || !sp || !sro || !si || !sbo || (op->refs[5].kind != REF_NONE && !spsw)) {
                strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
            }
            /* CR2-W3 begin */
            if (st->is_cuda)
                return rt_cuda_op_tbe_quant_fwd(st, sq, sp, sro, si, sbo, spsw,
                                                op->dims[0], op->dims[1], op->dims[2],
                                                (int)op->dims[3], (int)op->dims[4],
                                                out_h, errcode, errbuf, errsz);
            /* CR2-W3 end */
            return rt_op_tbe_quant_fwd(st, sq, sp, sro, si, sbo, spsw,
                                       op->dims[0], op->dims[1], op->dims[2],
                                       (int)op->dims[3], (int)op->dims[4],
                                       out_h, errcode, errbuf, errsz);
        }
        /* CR1-W2 begin */
        case POP_INTERACT_DOT_FWD: {
            RtSlot *sd = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *ss = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            if (!sd || !ss) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            /* CR2-W3 begin */
            if (st->is_cuda)
                return rt_cuda_op_interact_fwd(st, sd, ss, op->dims[0], op->dims[1], op->dims[2],
                                               out_h, errcode, errbuf, errsz);
            /* CR2-W3 end */
            return rt_op_interact_dot_fwd(st, sd, ss, op->dims[0], op->dims[1], op->dims[2],
                                          out_h, errcode, errbuf, errsz);
        }
        case POP_INTERACT_DOT_BWD: {
            RtSlot *sdo = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sd = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *ss = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            if (!sdo || !sd || !ss) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            /* CR2-W3 begin */
            if (st->is_cuda)
                return rt_cuda_op_interact_bwd(st, sdo, sd, ss, op->dims[0], op->dims[1], op->dims[2],
                                               out_h, errcode, errbuf, errsz);
            /* CR2-W3 end */
            return rt_op_interact_dot_bwd(st, sdo, sd, ss, op->dims[0], op->dims[1], op->dims[2],
                                          out_h, errcode, errbuf, errsz);
        }
        /* CR1-W2 end */
        case POP_PAGED_ATTN_APPEND: {
            RtSlot *s[8];
            for (int i = 0; i < 8; ++i) {
                s[i] = rt_plan_resolve_slot(st, &op->refs[i], reg_h, in_slots);
                if (!s[i] || s[i]->is_cuda)
                    return rt_op_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid CPU decode ref");
            }
            RtSlot *kp = s[3], *vp = s[4], *bt = s[5], *sl = s[6], *sm = s[7];
            int64_t nh = op->dims[0], nk = op->dims[1], width = op->dims[2];
            int64_t bs = op->dims[3], hd = op->dims[4], nq, capacity;
            if (s[0] == kp || s[0] == vp || nh % nk != 0 || __builtin_mul_overflow(width, bs, &capacity) ||
                __builtin_mul_overflow(nh, hd, &nq) || s[0]->dtype != DT_F32 || s[0]->numel != nq ||
                bt->dtype != DT_I32 || bt->numel != width || sl->dtype != DT_I32 || sl->numel != 1 ||
                sm->dtype != DT_I32 || sm->numel != 2)
                return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "invalid paged decode geometry");
            const int32_t *table = bt->host_ptr, *slot = sm->host_ptr;
            int64_t pos = (int64_t)*(const int32_t *)sl->host_ptr - 1;
            if (pos < 0 || pos / bs >= width || table[pos / bs] != slot[0] || pos % bs != slot[1])
                return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "decode write slot does not match context");
            for (int64_t i = 0; i <= pos / bs; ++i) {
                if (table[i] < 0 || table[i] >= kp->kv_meta.num_blocks)
                    return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "decode page outside the KV pool");
            }
            uint64_t h[4];
            for (int i = 0; i < 4; ++i) h[i] = rt_make_handle((int)(s[i + 1] - st->slots), s[i + 1]->gen);
            uint64_t slot_h = rt_make_handle((int)(sm - st->slots), sm->gen);
            if (!kv_txn || !kv_txn->entries)
                return rt_op_err(errcode, errbuf, errsz, "ERR_INTERNAL", "missing paged KV undo buffer");
            /* Pool geometry and the physical page/offset have already been checked. */
            size_t head_bytes = (size_t)hd * sizeof(float), stride = (size_t)bs * head_bytes;
            size_t off = (size_t)slot[0] * (size_t)nk * stride + (size_t)slot[1] * head_bytes;
            RtPlanKvUndo *u = &kv_txn->entries[kv_txn->used++];
            *u = (RtPlanKvUndo){(uint8_t *)kp->host_ptr + off, (uint8_t *)vp->host_ptr + off,
                                kv_txn->next, (size_t)nk, head_bytes, stride};
            kv_txn->next += 2 * (size_t)nk * head_bytes;
            rt_plan_kv_copy(u, false);
            if (!rt_op_kv_pool_apply(st, h[2], h[3], 0, 0, h[0], h[1], slot_h, 1, errcode, errbuf, errsz))
                return false;
            int32_t one = 1;
            RtSlot ql = {.dtype = DT_I32, .numel = 1, .host_ptr = &one};
            return rt_op_paged_attn(st, s[0], kp, vp, bt, &ql, sl, 1, nh, nk, width, 1,
                                    (float)op->fparams[0], out_h, errcode, errbuf, errsz);
        }
        /* CR1-W3 begin */
        case POP_QGEMM: {
            RtSlot *sa = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sqw = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *ssc = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            if (!sa || !sqw || !ssc) {
                strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
            }
            return rt_dispatch_qgemm(st, op->sub_op, sa, sqw, ssc, op->dims[0], op->dims[1], op->dims[2],
                                     out_h, errcode, errbuf, errsz);
        }
        case POP_QUANT_MATMUL: {
            RtSlot *sa = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sw = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *sws = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            RtSlot *sas = (op->refs[3].kind == REF_NONE) ? NULL : rt_plan_resolve_slot(st, &op->refs[3], reg_h, in_slots);
            RtSlot *sbias = (op->refs[4].kind == REF_NONE) ? NULL : rt_plan_resolve_slot(st, &op->refs[4], reg_h, in_slots);
            if (!sa || !sw || !sws ||
                (op->refs[3].kind != REF_NONE && !sas) ||
                (op->refs[4].kind != REF_NONE && !sbias)) {
                strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
            }
            return rt_op_quant_matmul(st, (uint32_t)op->dims[3], sa, sw, sws, sas, sbias,
                                      op->dims[0], op->dims[1], op->dims[2], op->dtype,
                                      out_h, errcode, errbuf, errsz);
        }
        case POP_LT_GEMM: /* CR10-W1 / CR12-W2 */
            return rt_plan_exec_lt_gemm(st, op, reg_h, in_slots, out_h, mutated_ext, errcode, errbuf, errsz);
        case POP_GRAD_FINITE_INIT: /* CR11-W3 */
        case POP_GRAD_FINITE_CHECK:
        case POP_ADAMW_GUARDED:
        case POP_ADAGRAD_GUARDED:
        case POP_GUARD_STEP_ADVANCE:
            return rt_plan_exec_og(st, op, reg_h, in_slots, out_h, mutated_ext, errcode, errbuf, errsz);
        case POP_ADAMW_MULTI:
            return rt_plan_exec_adamw_multi(st, op, reg_h, in_slots, out_h, mutated_ext, errcode, errbuf, errsz);
        case POP_GEMM_EPI: {
            RtSlot *sa = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sb = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *sbias = (op->refs[2].kind == REF_NONE) ? NULL : rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            RtSlot *sres = (op->refs[3].kind == REF_NONE) ? NULL : rt_plan_resolve_slot(st, &op->refs[3], reg_h, in_slots);
            if (!sa || !sb ||
                (op->refs[2].kind != REF_NONE && !sbias) ||
                (op->refs[3].kind != REF_NONE && !sres)) {
                strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
            }
            /* CR2-W3 begin */
            if (st->is_cuda)
                return rt_cuda_op_gemm_epi(st, op->sub_op, sa, sb, sbias, sres,
                                           op->dims[0], op->dims[1], op->dims[2],
                                           op->dims[3] != 0, op->dims[4] != 0,
                                           out_h, errcode, errbuf, errsz);
            /* CR2-W3 end */
            return rt_op_gemm_epi(st, op->sub_op, sa, sb, sbias, sres,
                                  op->dims[0], op->dims[1], op->dims[2],
                                  op->dims[3] != 0, op->dims[4] != 0,
                                  out_h, errcode, errbuf, errsz);
        }
        case POP_LAYERNORM_FWD: {
            RtSlot *sx = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sw = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *sb = (op->refs[2].kind == REF_NONE) ? NULL : rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            if (!sx || !sw || (op->refs[2].kind != REF_NONE && !sb)) {
                strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
            }
            return rt_op_layernorm_fwd(st, sx, sw, sb, op->dims[0], op->dims[1],
                                       op->scalar.val.f32, out_h, errcode, errbuf, errsz);
        }
        case POP_LAYERNORM_BWD: {
            RtSlot *sdy = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sx = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *sw = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            if (!sdy || !sx || !sw) {
                strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
            }
            return rt_op_layernorm_bwd(st, sdy, sx, sw, op->dims[0], op->dims[1],
                                       op->scalar.val.f32, op->dims[2] != 0,
                                       out_h, errcode, errbuf, errsz);
        }
        case POP_EW_CHAIN: {
            RtSlot *sx = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            if (!sx) {
                strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
            }
            return rt_op_ew_chain(st, sx, op->ew_chain, out_h, errcode, errbuf, errsz);
        }
        /* CR1-W3 end */
        case POP_KERNEL_LAUNCH: {
            const RtPlanKernelLaunch *kl = op->klaunch;
            if (!kl || kl->kid <= 0 || kl->kid >= RT_MAX_KERNELS || !st->kernels[kl->kid].in_use) {
                strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "plan kernel no longer loaded"); return false;
            }
            AlienArg kargs[48];
            /* CR2-W3: resolved slot pointers, never `sl - st->slots`: in a plan's own capture a
             * REF_INPUT resolves to a synthetic capture slot outside st->slots. */
            RtSlot *kslots[48];
            memset(kargs, 0, sizeof(kargs));
            memset(kslots, 0, sizeof(kslots));
            bool writes_ext = false;
            for (int a = 0; a < kl->nargs; ++a) {
                const RtPlanKernelArg *pa = &kl->args[a];
                if (pa->arg_kind == 3) {
                    kargs[a] = pa->scalar;
                    kslots[a] = NULL;
                } else {
                    RtSlot *sl = rt_plan_resolve_slot(st, &pa->ref, reg_h, in_slots);

                    if (!sl) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale kernel arg handle"); return false; }
                    if (sl->dtype != pa->dtype) {
                        strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "kernel arg dtype mismatch"); return false;
                    }
                    kargs[a].kind = pa->arg_kind;
                    kargs[a].dtype = (int32_t)pa->dtype;
                    kargs[a].ptr = sl->is_cuda ? (void *)(uintptr_t)sl->dev_ptr : sl->host_ptr;
                    kargs[a].len = sl->numel;
                    kslots[a] = sl;
                    if (pa->writes_ext) writes_ext = true;
                }
            }
            uint32_t eflag = 0;
            bool submitted = false;
            /* CR5-W1: inside a caller's CGRAPH capture the plan scratch must not be embedded (PLAN_FREE
             * would free it under that graph); the reduction borrows a block CGRAPH_END pins instead. */
            if (op->dscratch && !(st->cu.is_capturing && !st->plan_own_capture) &&
                !rt_plan_colred_lend(st, op, kl, kargs, kslots, errcode, errbuf, errsz))
                return false;
            bool ok = rt_kernel_launch(st, kl->kid, kl->gx, kl->gy, kl->gz, kl->bx, kl->by, kl->bz,
                                       kl->smem_bytes, kl->checked, false, true, kl->nargs, kargs, kslots, &eflag, &submitted,
                                       errcode, errbuf, errsz);
            st->colred_ws = 0;
            st->colred_ws_bytes = 0;
            if (submitted && writes_ext && mutated_ext) *mutated_ext = true;
            if (!ok) return false;
            /* CR1-W3 begin */
            int eslot = rt_alloc_slot_ex(st, DT_U32, 1, false, out_h, errbuf, errsz);
            /* CR1-W3 end */
            if (eslot < 0) { strcpy(errcode, "ERR_OOM"); return false; }
            if (st->is_cuda) {
                if ((op->dims[7] == 0 || eflag != 0) &&
                    st->cu.cuMemsetD32Async(st->slots[eslot].dev_ptr, eflag, 1, st->cu.stream) != CUDA_SUCCESS) {
                    rt_free_slot_idx(st, eslot); *out_h = 0; strcpy(errcode, "ERR_CUDA"); return false;
                }
            } else {
                *(uint32_t *)st->slots[eslot].host_ptr = eflag;
            }
            return true;
        }
    }
    strcpy(errcode, "ERR_INTERNAL");
    snprintf(errbuf, errsz, "unknown plan op kind");
    return false;
}

/* CR9-W3: result sink for fused bulk verbs (UL_RUN_DL in rt_bulk_io.h). While active, PLAN_RUN records
 * its output handles or its error here instead of replying, so one RPC can chain upload, run and download.
 * The dispatcher is single threaded; the sink is armed and disarmed around one handle_plan_run call. */
/* Reply with a PLAN_RUN error, or record it in the armed per-session sink (the fused caller replies itself). */
static void rt_plan_reply_err(RtState *st, int fd, uint64_t req_id, int at, const char *code, const char *msg) {
    RtPlanScratch *ps = st ? (RtPlanScratch *)st->plan_scratch : NULL;
    RtPlanSink *k = ps ? &ps->sink : NULL;
    if (!k || !k->active) {
        send_err(fd, req_id, at, code, msg);
        return;
    }
    k->failed = true;
    k->failed_at = at;
    snprintf(k->code, sizeof(k->code), "%s", code ? code : "ERR_INTERNAL");
    snprintf(k->msg, sizeof(k->msg), "%s", msg ? msg : "plan failure");
}

/* PLAN_RUN ASYNC: the replay is queued on st->cu.stream and the reply goes out without a join. Inputs,
 * plan references and fresh outputs were stamped with the current compute epoch by their lookups and
 * allocation; closing that epoch here keeps every later copy-stream fence (UPLOAD_MULTI_INTO_ARENA_OVERLAP,
 * DOWNLOAD_MULTI_ARENA_ASYNC) conservative until a join proves the run complete. A plan that updates
 * caller tensors in place may touch any slot, so it fences every overlapped upload like CGRAPH_RUN does. */
static void rt_plan_async_mark(RtState *st, RtCompiledPlan *pl) {
    uint64_t ep = st->comp_epoch ? st->comp_epoch : 1u;
    if (pl->cg_mutates_ext || pl->has_paged_append) st->comp_any_slot_epoch = ep;
    pl->cg_async_epoch = ep;
    pl->cg_async_stream = st->cu.stream;
    pl->cg_async_ev_recorded = false;
    if (st->is_cuda && st->cu.loaded && !st->cu.is_capturing) {
        if (!pl->cg_async_ev && st->cu.cuEventCreate) {
            if (st->cu.cuEventCreate(&pl->cg_async_ev, 2u /* CU_EVENT_DISABLE_TIMING */) != CUDA_SUCCESS) {
                pl->cg_async_ev = NULL;
            }
        }
        if (pl->cg_async_ev && st->cu.cuEventRecord &&
            st->cu.cuEventRecord(pl->cg_async_ev, st->cu.stream) == CUDA_SUCCESS) {
            pl->cg_async_ev_recorded = true;
        }
    }
    pl->cg_async_pending = true;
    st->plan_async_maybe = true;
    st->comp_epoch = ep + 1u;
}

/* Emits the PLAN_RUN OK response with the output handle list (or fills the armed fused-verb sink). */
static void rt_plan_send_outputs(RtState *st, int fd, uint64_t req_id,
                                 const uint64_t *out_hs, int n_out) {
    RtPlanScratch *ps = rt_plan_ensure_scratch(st);
    if (!ps) {
        send_err(fd, req_id, 0, "ERR_OOM", "plan scratch allocation failed");
        return;
    }
    if (ps->sink.active) {
        for (int i = 0; i < n_out; ++i) ps->sink.hs[i] = out_hs[i];
        ps->sink.n_out = n_out;
        return;
    }
    char *out_buf = ps->out_buf;
    size_t pos = 0;
    out_buf[0] = '\0';
    for (int i = 0; i < n_out; ++i) {
        RtSlot *os = rt_lookup_handle(st, out_hs[i]);
        if (os) os->epoch = st->epoch_depth;
        int w = snprintf(out_buf + pos, sizeof(ps->out_buf) - pos, "%s%" PRIu64, i == 0 ? "" : " ", out_hs[i]);
        if (w > 0 && pos + (size_t)w < sizeof(ps->out_buf)) pos += (size_t)w;
    }
    send_ok(fd, req_id, out_buf);
}

/* Returns true when the input signature on this PLAN_RUN still matches the one
 * captured by the plan's live CUDA Graph. */
static bool rt_plan_cg_sig_match(const RtState *st, const RtCompiledPlan *pl,
                                 RtSlot *const *in_slots, int ni) {
    if (!pl->cg_captured || pl->cg_n_in != ni || pl->cg_tf32 != st->tf32) return false;
    for (int i = 0; i < ni; ++i) {
        RtSlot *s = in_slots[i];
        if (!s || !s->is_cuda ||
            s->nbytes != pl->cg_in_nbytes[i] ||
            s->numel != pl->cg_in_numel[i] ||
            (int)s->dtype != (int)pl->cg_in_dtype[i]) return false;
    }
    return true;
}

/* CR3-W1 begin */
/* Bind only steady-state plans: one recapture is amortized over the long replay tail. */
#define RT_PLAN_BIND_STREAK 16

/* Move bookkeeping for bound inputs, run on every graph-eligible PLAN_RUN whether or not the
 * signature still matches: a bound input whose live slot left its captured address is never
 * bound again, the live graph is destroyed (the capture path re-records this run; its warm-up
 * runs every op eagerly, so the result is exact), and a second move disables binding for the
 * plan. Returns true when a bound input moved. */
static bool rt_plan_cg_bind_moves(RtState *st, RtCompiledPlan *pl, RtSlot *const *in_slots, int ni) {
    bool moved = false;
    for (int i = 0; i < ni && i < pl->cg_n_in; ++i) {
        if (!pl->cg_in_bound[i] || in_slots[i]->dev_ptr == pl->cg_in_ptrs[i]) continue;
        moved = true;
        pl->cg_bind_want[i] = false;
        pl->cg_bind_never[i] = true;
        pl->cg_ptr_streak[i] = 0;
    }
    if (!moved) return false;
    /* Two moves in one plan: its callers re-allocate inputs, so stop binding (bounds recaptures). */
    if (++pl->cg_unbinds >= 2) {
        pl->cg_bind_enable = false;
        pl->cg_bind_pending = false;
        memset(pl->cg_bind_want, 0, sizeof(pl->cg_bind_want));
    }
    rt_plan_cg_destroy(st, pl);
    return true;
}

/* True when input i of this run may be bound by the capture in progress: binding is wanted and
 * the input still sits at the address that held for the whole streak (a pending bind whose input
 * moved, or a signature change that brought a new buffer, captures it staged). */
static bool rt_plan_cg_may_bind(const RtCompiledPlan *pl, int i, const RtSlot *in_s) {
    return pl->cg_bind_enable && pl->cg_bind_want[i] && !pl->cg_bind_never[i] && in_s->dev_ptr != 0 &&
           in_s->dev_ptr == pl->cg_last_ptr[i] && pl->cg_ptr_streak[i] >= RT_PLAN_BIND_STREAK;
}

/* Replay gate (signature hit, live graph): true unless a bind recapture is pending and would bind
 * something, in which case the live graph is destroyed and the run falls through to the
 * (bind-policy) capture path. A pending bind none of whose candidates still sits at its streak
 * address would recapture binding nothing, so it is cancelled and the staged graph replays (the
 * plan may arm again after a fresh streak). */
static bool rt_plan_cg_bind_gate(RtState *st, RtCompiledPlan *pl, RtSlot *const *in_slots, int ni,
                                 bool *bind_capture) {
    if (!pl->cg_bind_pending) return true;
    bool any = false;
    for (int i = 0; i < ni && i < pl->cg_n_in && !any; ++i)
        any = in_slots[i] && rt_plan_cg_may_bind(pl, i, in_slots[i]);
    if (!any) {
        pl->cg_bind_pending = false;
        memset(pl->cg_bind_want, 0, sizeof(pl->cg_bind_want));
        return true;
    }
    *bind_capture = true;
    rt_plan_cg_destroy(st, pl);
    return false;
}

/* Records each input's caller address after a run that used (or just built) the graph. Once, when
 * some input kept its address for RT_PLAN_BIND_STREAK runs, arms one recapture that binds every
 * input stable that long; plans that already bound or unbound are never re-armed. */
static void rt_plan_cg_track_ptrs(RtCompiledPlan *pl, RtSlot *const *in_slots, int ni) {
    bool may_arm = pl->cg_bind_enable && pl->cg_binds == 0 && pl->cg_unbinds == 0 && !pl->cg_bind_pending;
    bool arm = false;
    for (int i = 0; i < ni; ++i) {
        CUdeviceptr p = in_slots[i]->dev_ptr;
        if (p == pl->cg_last_ptr[i]) {
            if (pl->cg_ptr_streak[i] < UINT32_MAX) pl->cg_ptr_streak[i]++;
        } else {
            pl->cg_last_ptr[i] = p;
            pl->cg_ptr_streak[i] = 1;
        }
        arm = arm || (may_arm && !pl->cg_bind_never[i] && pl->cg_ptr_streak[i] >= RT_PLAN_BIND_STREAK);
    }
    if (!arm) return;
    for (int i = 0; i < ni; ++i)
        pl->cg_bind_want[i] = !pl->cg_bind_never[i] && pl->cg_ptr_streak[i] >= RT_PLAN_BIND_STREAK;
    pl->cg_bind_pending = true;
}

/* CR11-W5 begin */
/* Ops whose every device access is a raw pointer kernel parameter or a memcpy / memset address
 * (the stream-ordered vec / cast / fill kernels and user PTX launches). cuBLAS / cuBLASLt GEMMs,
 * TBE, HSTU, top-k and the guard ops keep their tensors staged. */
static bool rt_plan_cgp_op_ok(const RtPlanOp *op) {
    switch (op->kind) {
        case POP_FILL: case POP_ALLOC: case POP_EW_UNARY: case POP_EW_BINARY: case POP_CAST:
        case POP_COPY_STRIDED: case POP_KERNEL_LAUNCH: case POP_TBE_FWD: case POP_TBE_QUANT_FWD:
            return !op->ew_chain && !op->cpu_fused;
        default:
            return false;
    }
}

/* Clears in_ok / reg_ok of a plan input or register a non-patchable op references. */
static void rt_plan_cgp_mark(const RtCompiledPlan *pl, const RtPlanRef *ref, bool *in_ok, bool *reg_ok) {
    if (ref->kind == REF_INPUT && ref->idx >= 0 && ref->idx < pl->n_inputs) in_ok[ref->idx] = false;
    if (ref->kind == REF_REG && ref->idx >= 0 && ref->idx < pl->n_ops) reg_ok[ref->idx] = false;
}

/* Static half of the patch proof: in_ok[i] / reg_ok[r] stay true only when every op producing or
 * reading input i / register r is a raw-pointer op. False when the plan holds side-table ops. */
static bool rt_plan_cgp_clean(const RtCompiledPlan *pl, bool *in_ok, bool *reg_ok) {
    for (int i = 0; i < pl->n_inputs; ++i) in_ok[i] = true;
    for (int r = 0; r < pl->n_ops; ++r) reg_ok[r] = true;
    for (int i = 0; i < pl->n_ops; ++i) {
        const RtPlanOp *op = &pl->ops[i];
        if (op->ew_chain || op->cpu_fused) return false;
        if (rt_plan_cgp_op_ok(op)) continue;
        reg_ok[i] = false;
        for (int r = 0; r < 8; ++r) rt_plan_cgp_mark(pl, &op->refs[r], in_ok, reg_ok);
        for (int a = 0; op->kind == POP_KERNEL_LAUNCH && op->klaunch && a < op->klaunch->nargs; ++a)
            rt_plan_cgp_mark(pl, &op->klaunch->args[a].ref, in_ok, reg_ok);
    }
    return true;
}

/* Static max-last segment tree over RtCgAllocLog closed intervals: O(A log A) build,
 * strict worst-case O(log A) per uniqueness query (even with enclosing [0, HUGE] entries). */
typedef struct {
    RtCgpSegTree tree;
    bool valid;
    bool has_overflow;
} RtCgAllocIdx;

static void rt_cg_alloc_idx_free(RtCgAllocIdx *idx) {
    if (!idx) return;
    rt_cgp_segtree_free(&idx->tree);
    memset(idx, 0, sizeof(*idx));
}

static void rt_cg_alloc_idx_build(const RtCgAllocLog *lg, RtCgAllocIdx *idx) {
    memset(idx, 0, sizeof(*idx));
    if (!lg || !lg->active || lg->overflow || lg->n <= 0 || lg->n > (1 << 29)) return;
    int n = lg->n;
    RtCgpInterval *iv = RT_SCRATCH_OOM_HIT(9) ? NULL : (RtCgpInterval *)malloc((size_t)n * sizeof(*iv));
    if (!iv) return;
    int n_iv = 0;
    for (int k = 0; k < n; ++k) {
        uint64_t ptr = (uint64_t)lg->ptrs[k];
        uint64_t bytes = (uint64_t)lg->bytes[k];
        if (bytes == 0u) {
            /* Conservatively index non-null zero-byte log entries as non-exact points [ptr, ptr]
             * (idx = 0) so any query spanning ptr fails closed. */
            if (ptr != 0u) iv[n_iv++] = (RtCgpInterval){ ptr, ptr, 0 };
            continue;
        }
        uint64_t last = 0u;
        if (!rt_closed_range_u64(ptr, bytes, &last)) {
            free(iv);
            idx->has_overflow = true;
            return;
        }
        iv[n_iv++] = (RtCgpInterval){ ptr, last, 1 };
    }
    if (n_iv == 0) {
        free(iv);
        idx->valid = true;
        return;
    }
    uint32_t P = rt_cgp_next_pow2(n_iv);
    uint64_t *seg_max = (uint64_t *)malloc((size_t)P * 2u * sizeof(*seg_max));
    if (!seg_max) {
        free(iv);
        return;
    }
    rt_cgp_segtree_build_inplace(&idx->tree, iv, n_iv, seg_max, NULL, NULL, true);
    idx->valid = true;
}

/* True when the capture handed out closed range [base, base + span - 1] exactly once as a
 * single non-empty allocation starting at base with bytes >= span: no other captured op ever
 * owned any byte in that range. Fails closed on empty/overflowing query or overflowing log.
 * Stops on the 1st non-exact overlap or 2nd exact hit: strict worst-case O(log A). */
static bool rt_plan_cgp_unique_indexed(const RtCgAllocIdx *idx, CUdeviceptr base, size_t span) {
    uint64_t q_last = 0u;
    if (!idx || !idx->valid || idx->has_overflow || idx->tree.n <= 0 || !idx->tree.seg_max ||
        !rt_closed_range_u64((uint64_t)base, (uint64_t)span, &q_last))
        return false;
    const RtCgpInterval *iv = idx->tree.iv;
    const uint64_t *seg_max = idx->tree.seg_max;
    uint32_t n = (uint32_t)idx->tree.n;
    uint32_t P = idx->tree.P;
    uint64_t q_lo = (uint64_t)base;
    RtCgpItNode stk[64];
    int sp = 0;
    int exact_hits = 0;
    if (iv[0].lo <= q_last && seg_max[1u] >= q_lo) stk[sp++] = (RtCgpItNode){ 1u, 0u, P - 1u };
    while (sp > 0) {
        RtCgpItNode cur = stk[--sp];
        if (cur.l == cur.r) {
            const RtCgpInterval *e = &iv[cur.l];
            if (e->lo <= q_last && e->last >= q_lo) {
                if (e->idx == 0 || e->lo != q_lo || e->last < q_last) return false;
                exact_hits++;
                if (exact_hits > 1) return false;
            }
            continue;
        }
        uint32_t mid = cur.l + ((cur.r - cur.l) >> 1);
        uint32_t rc = (cur.u << 1) | 1u;
        uint32_t lc = cur.u << 1;
        if (mid + 1u < n && iv[mid + 1u].lo <= q_last && seg_max[rc] >= q_lo)
            stk[sp++] = (RtCgpItNode){ rc, mid + 1u, cur.r };
        if (iv[cur.l].lo <= q_last && seg_max[lc] >= q_lo)
            stk[sp++] = (RtCgpItNode){ lc, cur.l, mid };
    }
    return exact_hits == 1;
}

/* Drops every proposed buffer whose closed range holds one of the plan's literal 64-bit scalars
 * (a FILL value, a KERNEL_LAUNCH scalar argument), or whose base < 4 GiB, or whose range is empty
 * or overflows u64. Uses a dynamic alive-max segment tree: strict worst-case O((nb + n_scalars) log nb). */
static void rt_plan_cgp_scalar_clash(const RtCompiledPlan *pl, RtCgpBufDesc *desc, int nb,
                                     RtCgpInterval *iv_buf, uint64_t *seg_alive_max_buf,
                                     uint8_t *seg_has_alive_buf) {
    if (!desc || nb <= 0) return;
    int nc = 0;
    for (int b = 0; b < nb; ++b) {
        if (!desc[b].cand) continue;
        uint64_t last = 0u;
        if ((uint64_t)desc[b].base < (UINT64_C(1) << 32) ||
            !rt_closed_range_u64((uint64_t)desc[b].base, (uint64_t)desc[b].span, &last)) {
            desc[b].cand = false;
            continue;
        }
        iv_buf[nc++] = (RtCgpInterval){ (uint64_t)desc[b].base, last, b };
    }
    if (!pl || nc == 0) return;
    RtCgpSegTree tree;
    rt_cgp_segtree_build_inplace(&tree, iv_buf, nc, NULL, seg_alive_max_buf, seg_has_alive_buf, false);
    const RtCgpInterval *iv = tree.iv;
    uint32_t n = (uint32_t)tree.n;
    uint32_t P = tree.P;
    for (int i = 0; i < pl->n_ops; ++i) {
        if (!tree.seg_has_alive[1u]) return;
        const RtPlanOp *op = &pl->ops[i];
        int na = op->kind == POP_KERNEL_LAUNCH && op->klaunch ? op->klaunch->nargs : 0;
        for (int a = -1; a < na; ++a) {
            if (!tree.seg_has_alive[1u]) return;
            if (a < 0 && op->kind != POP_FILL) continue;
            if (a >= 0 && op->klaunch->args[a].arg_kind != 3) continue;
            uint64_t v = a < 0 ? op->scalar.val.u64 : op->klaunch->args[a].scalar.val.u64;
            if (v < (UINT64_C(1) << 32)) continue;
            RtCgpItNode stk[64];
            int sp = 0;
            if (iv[0].lo <= v && tree.seg_alive_max[1u] >= v)
                stk[sp++] = (RtCgpItNode){ 1u, 0u, P - 1u };
            while (sp > 0) {
                RtCgpItNode cur = stk[--sp];
                if (cur.l == cur.r) {
                    if (iv[cur.l].lo <= v && iv[cur.l].last >= v) {
                        desc[iv[cur.l].idx].cand = false;
                        rt_cgp_segtree_kill(&tree, cur.l);
                    }
                    continue;
                }
                uint32_t mid = cur.l + ((cur.r - cur.l) >> 1);
                uint32_t rc = (cur.u << 1) | 1u;
                uint32_t lc = cur.u << 1;
                if (mid + 1u < n && tree.seg_has_alive[rc] &&
                    iv[mid + 1u].lo <= v && tree.seg_alive_max[rc] >= v)
                    stk[sp++] = (RtCgpItNode){ rc, mid + 1u, cur.r };
                if (tree.seg_has_alive[lc] &&
                    iv[cur.l].lo <= v && tree.seg_alive_max[lc] >= v)
                    stk[sp++] = (RtCgpItNode){ lc, cur.l, mid };
            }
            if (!tree.seg_has_alive[1u]) return;
        }
    }
}

/* After a successful capture (cg_exec set, outputs detached): builds the patch table from the
 * template graph (ownership taken) and closes the capture allocation log. Patchable inputs leave
 * the CR3-W1 bind policy (a patched replay already reads them in place). */
static void rt_plan_cg_patch_attach(RtState *st, RtCompiledPlan *pl, CUgraph graph) {
    rt_cgp_free(st, pl->cg_patch);
    pl->cg_patch = NULL;
    pl->cg_patch_n_in = pl->cg_patch_n_out = 0;
    RtPlanCaptureScratch *cs = pl->cg_patch_enable && graph ? rt_plan_ensure_capture_scratch(st) : NULL;
    if (!cs || !rt_plan_cgp_clean(pl, cs->patch_in_ok, cs->patch_reg_ok)) {
        if (graph && st->cu.cuGraphDestroy) (void)st->cu.cuGraphDestroy(graph);
        if (pl->cg_patch_enable) st->cg_patch_rejects++;
        rt_cg_alloc_log_set(st, false);
        return;
    }
    bool *in_ok = cs->patch_in_ok;
    bool *reg_ok = cs->patch_reg_ok;
    RtCgpBufDesc *desc = cs->patch_desc;
    int ni = pl->cg_n_in, no = pl->cg_n_out;
    for (int i = 0; i < ni; ++i)
        desc[i] = (RtCgpBufDesc){ pl->cg_in_bufs[i].dev_ptr, pl->cg_in_bufs[i].alloc_bytes, pl->cg_in_nbytes[i],
                                  in_ok[i] && !pl->cg_in_bound[i] && pl->cg_in_nbytes[i] > 0 };
    RtCgAllocIdx alloc_idx;
    rt_cg_alloc_idx_build(&st->cg_alloc_log, &alloc_idx);
    for (int j = 0; j < no; ++j) {
        const RtPlanCgBuf *b = &pl->cg_out_bufs[j];
        bool owner = pl->cg_out_src[j] == j && b->dev_ptr != 0;
        desc[ni + j] = (RtCgpBufDesc){ b->dev_ptr, b->alloc_bytes, pl->cg_out_nbytes[j],
                                       owner && reg_ok[pl->out_regs[j]] && pl->cg_out_nbytes[j] > 0 &&
                                           rt_plan_cgp_unique_indexed(&alloc_idx, b->dev_ptr, b->alloc_bytes) };
    }
    rt_cg_alloc_idx_free(&alloc_idx);
    rt_cg_alloc_log_set(st, false);
    rt_plan_cgp_scalar_clash(pl, desc, ni + no, cs->patch_iv, cs->patch_seg_alive_max, cs->patch_seg_has_alive);
    pl->cg_patch = rt_cgp_create(st, graph, desc, ni + no);
    if (!pl->cg_patch) {
        st->cg_patch_rejects++;
        return;
    }
    st->cg_patch_plans++;
    for (int i = 0; i < ni; ++i) {
        if (!pl->cg_patch->ok[i]) continue;
        pl->cg_patch_n_in++;
        pl->cg_bind_want[i] = false;
        pl->cg_bind_never[i] = true;
    }
    for (int j = 0; j < no; ++j) pl->cg_patch_n_out += pl->cg_patch->ok[ni + j] ? 1 : 0;
}

/* Re-allocates a released staging buffer (input when out == false) for a launch that must stage. */
static bool rt_plan_cgp_canon(RtState *st, RtCompiledPlan *pl, bool out, int k) {
    RtPlanCgBuf *b = out ? &pl->cg_out_bufs[k] : &pl->cg_in_bufs[k];
    if (b->dev_ptr) return true;
    size_t nb = out ? pl->cg_out_nbytes[k] : pl->cg_in_nbytes[k], a = 0;
    CUdeviceptr d = 0;
    if (!rt_cuda_alloc_dev(st, nb ? nb : 1, &d, &a)) return false;
    b->dev_ptr = d;
    b->alloc_bytes = a;
    return true;
}

/* True when a caller input may be read in place by the graph: same size, cuMemAlloc alignment, and
 * (for externally owned memory) resident on this session's device. */
static bool rt_plan_cgp_in_eligible(const RtState *st, const RtCompiledPlan *pl, int i, const RtSlot *s) {
    CUdeviceptr v = s ? s->dev_ptr : 0;
    if (!v || !s->is_cuda || v % RT_CGP_ALIGN != 0 || s->nbytes != pl->cg_in_nbytes[i]) return false;
    return !s->is_external || rt_cgp_ptr_device(st, pl->cg_patch, v, s->nbytes);
}

/* Points every patchable buffer of the live exec at this launch's caller buffer (out_dst[j] == 0 or
 * a NULL out_dst keeps output j staged) or back at its staging buffer, then commits. Sets
 * cg_zc_in / cg_zc_out. False on an allocation or setter failure (the exec must then be destroyed). */
static bool rt_plan_cgp_bind(RtState *st, RtCompiledPlan *pl, RtSlot *const *in_slots, const CUdeviceptr *out_dst) {
    RtCgPatch *p = pl->cg_patch;
    memset(pl->cg_zc_in, 0, (size_t)pl->cg_n_in * sizeof(bool));
    memset(pl->cg_zc_out, 0, (size_t)pl->cg_n_out * sizeof(bool));
    if (!p) return true;
    for (int i = 0; i < pl->cg_n_in; ++i) {
        if (!p->ok[i]) continue;
        bool zc = rt_plan_cgp_in_eligible(st, pl, i, in_slots[i]);
        if (!zc && !rt_plan_cgp_canon(st, pl, false, i)) return false;
        rt_cgp_retarget(p, i, zc ? in_slots[i]->dev_ptr : pl->cg_in_bufs[i].dev_ptr);
        pl->cg_zc_in[i] = zc;
    }
    for (int j = 0; j < pl->cg_n_out; ++j) {
        int b = pl->cg_n_in + j;
        if (!p->ok[b]) continue;
        CUdeviceptr v = out_dst ? out_dst[j] : 0;
        bool zc = v != 0 && v % RT_CGP_ALIGN == 0;
        if (!zc && !rt_plan_cgp_canon(st, pl, true, j)) return false;
        rt_cgp_retarget(p, b, zc ? v : pl->cg_out_bufs[j].dev_ptr);
        pl->cg_zc_out[j] = zc;
    }
    return rt_cgp_commit(st, p, pl->cg_exec);
}

static void rt_plan_cgp_count(RtState *st, RtCompiledPlan *pl, bool zc, size_t nbytes);

/* Frees the staging buffers the first (synchronized) patched launch left idle (opt-out:
 * ALIEN_ML_PLAN_CG_PATCH_RELEASE=0); their bytes go back to cu_pool, under its cap. Also counts
 * that launch's in-place inputs (its outputs were counted by the copy step). */
static void rt_plan_cgp_release(RtState *st, RtCompiledPlan *pl) {
    for (int i = 0; pl->cg_patch && i < pl->cg_n_in; ++i)
        if (pl->cg_zc_in[i]) rt_plan_cgp_count(st, pl, true, pl->cg_in_nbytes[i]);
    if (!pl->cg_patch || !pl->cg_patch_release) return;
    for (int i = 0; i < pl->cg_n_in; ++i) {
        RtPlanCgBuf *b = &pl->cg_in_bufs[i];
        if (!pl->cg_zc_in[i] || !b->dev_ptr) continue;
        pl->cg_patch_released += b->alloc_bytes;
        rt_cuda_free_dev(st, b->dev_ptr, b->alloc_bytes);
        b->dev_ptr = 0;
        b->alloc_bytes = 0;
    }
    for (int j = 0; j < pl->cg_n_out; ++j) {
        RtPlanCgBuf *b = &pl->cg_out_bufs[j];
        if (!pl->cg_zc_out[j] || !b->dev_ptr) continue;
        pl->cg_patch_released += b->alloc_bytes;
        rt_cuda_free_dev(st, b->dev_ptr, b->alloc_bytes);
        b->dev_ptr = 0;
        b->alloc_bytes = 0;
    }
}

/* Counts one zero-copy (hit) or staged (fallback) buffer of a launch on a patch-enabled plan. */
static void rt_plan_cgp_count(RtState *st, RtCompiledPlan *pl, bool zc, size_t nbytes) {
    if (zc) {
        pl->cg_patch_hits++;
        pl->cg_d2d_bytes_saved += nbytes;
        st->cg_patch_hits++;
        st->cg_d2d_bytes_saved += nbytes;
    } else if (pl->cg_patch_enable) {
        pl->cg_patch_fallbacks++;
        st->cg_patch_fallbacks++;
    }
}

/* Where output j's values sit after a launch and its copies: the caller buffer when patched, the
 * owning entry's location for a duplicate output, the staging buffer otherwise (0: no source). */
static CUdeviceptr rt_plan_cg_out_from(const RtCompiledPlan *pl, int j, const CUdeviceptr *dst) {
    if (pl->cg_zc_out[j]) return dst[j];
    int s = pl->cg_out_src[j];
    if (s < 0 || s > j || s >= pl->cg_n_out) return 0;
    return pl->cg_zc_out[s] ? dst[s] : pl->cg_out_bufs[s].dev_ptr;
}

/* Fills ps->slot_dst[j] with the device address of reserved output slot j (the daemon's patch targets). */
static const CUdeviceptr *rt_plan_cg_slot_dsts(RtState *st, const RtCompiledPlan *pl, const uint64_t *out_hs) {
    RtPlanScratch *ps = rt_plan_ensure_scratch(st);
    if (!ps) return NULL;
    CUdeviceptr *dst = ps->slot_dst;
    for (int j = 0; j < pl->cg_n_out; ++j) dst[j] = st->slots[rt_handle_slot(out_hs[j])].dev_ptr;
    return dst;
}
/* CR11-W5 end */

/* Binds the live exec for this launch (CR11-W5: patched inputs are read in place, outputs with a
 * nonzero out_dst[j] are written in place) and stages every other input the graph does not read in
 * place into its plan-owned buffer. False on a bind or copy failure, before any launch. */
static bool rt_plan_cg_stage_io(RtState *st, RtCompiledPlan *pl, RtSlot *const *in_slots, const CUdeviceptr *out_dst) {
    RtPlanScratch *ps = rt_plan_ensure_scratch(st);
    if (!ps) return false;
    RtCudaCopy *copies = ps->stage_copies;
    if (!rt_plan_cgp_bind(st, pl, in_slots, out_dst)) return false;
    int n = 0;
    for (int i = 0; i < pl->cg_n_in; ++i) {
        if (pl->cg_in_bound[i] || pl->cg_in_nbytes[i] == 0 || pl->cg_zc_in[i]) {
            pl->cg_in_skipped++;
            if (pl->cg_zc_in[i]) rt_plan_cgp_count(st, pl, true, pl->cg_in_nbytes[i]);
            continue;
        }
        if (!pl->cg_in_bufs[i].dev_ptr) return false;
        pl->cg_in_copies++;
        rt_plan_cgp_count(st, pl, false, 0);
        copies[n++] = (RtCudaCopy){ pl->cg_in_bufs[i].dev_ptr, in_slots[i]->dev_ptr, pl->cg_in_nbytes[i] };
    }
    return rt_cuda_copy_many(st, copies, n, pl->cg_bcopy_enable, &pl->cg_copy_batches);
}

/* Stages every replay input the graph does not read in place into its plan-owned buffer; outputs
 * stay in their staging buffers (the fused bulk path reads them there). */
static bool rt_plan_cg_stage_inputs(RtState *st, RtCompiledPlan *pl, RtSlot *const *in_slots) {
    return rt_plan_cg_stage_io(st, pl, in_slots, NULL);
}

/* Authoritative copy source of output j (duplicate entries resolve to the owning entry), or 0
 * when the recorded source is invalid. */
static CUdeviceptr rt_plan_cg_out_src(const RtCompiledPlan *pl, int j) {
    int s = pl->cg_out_src[j];
    if (s < 0 || s > j || s >= pl->cg_n_out) return 0;
    return pl->cg_out_bufs[s].dev_ptr;
}

/* Copies the graph's outputs into dst (first launch and every replay, batched or per-buffer),
 * skipping the outputs the graph wrote in place (CR11-W5). False on a CUDA error or a missing
 * source buffer, which is refused before anything is queued. */
static bool rt_plan_cg_copy_outputs_to(RtState *st, RtCompiledPlan *pl, const CUdeviceptr *dst) {
    RtPlanScratch *ps = rt_plan_ensure_scratch(st);
    if (!ps) return false;
    RtCudaCopy *copies = ps->out_copies;
    int n = 0;
    for (int j = 0; j < pl->cg_n_out; ++j) {
        if (pl->cg_out_nbytes[j] == 0) continue;
        if (pl->cg_zc_out[j]) { /* CR11-W5: the graph wrote it in place */
            rt_plan_cgp_count(st, pl, true, pl->cg_out_nbytes[j]);
            continue;
        }
        CUdeviceptr src = rt_plan_cg_out_from(pl, j, dst);
        if (!src || !dst[j]) return false;
        if (src == dst[j]) continue;
        rt_plan_cgp_count(st, pl, false, 0);
        copies[n++] = (RtCudaCopy){ dst[j], src, pl->cg_out_nbytes[j] };
    }
    return rt_cuda_copy_many(st, copies, n, pl->cg_bcopy_enable, &pl->cg_copy_batches);
}

/* Capture-time input setup: bound inputs keep the caller address, the rest get a plan-owned
 * staging buffer filled from the caller's tensor. Returns false on allocation / copy failure. */
static bool rt_plan_cg_prepare_input(RtState *st, RtCompiledPlan *pl, int i, const RtSlot *in_s) {
    if (!in_s) return false;
    pl->cg_in_nbytes[i] = in_s->nbytes;
    pl->cg_in_numel[i] = in_s->numel;
    pl->cg_in_dtype[i] = in_s->dtype;
    pl->cg_n_in = i + 1;
    if (rt_plan_cg_may_bind(pl, i, in_s)) {
        pl->cg_in_bound[i] = true;
        pl->cg_in_ptrs[i] = in_s->dev_ptr;
        return true;
    }
    size_t a = 0;
    if (!rt_cuda_alloc_dev(st, in_s->alloc_bytes ? in_s->alloc_bytes : 1, &pl->cg_in_bufs[i].dev_ptr, &a))
        return false;
    pl->cg_in_bufs[i].alloc_bytes = a;
    pl->cg_in_ptrs[i] = pl->cg_in_bufs[i].dev_ptr;
    return in_s->nbytes == 0 ||
           st->cu.cuMemcpyDtoDAsync_v2(pl->cg_in_bufs[i].dev_ptr, in_s->dev_ptr,
                                       in_s->nbytes, st->cu.stream) == CUDA_SUCCESS;
}
/* CR3-W1 end */

#if defined(__GNUC__) || defined(__clang__)
__attribute__((noinline))
#endif
RT_NOINLINE static void handle_plan_run(RtState *st, int fd, uint64_t req_id, char **toks, int ntoks) {
    /* V1 <req_id> PLAN_RUN <plan_id> <ni> [in_h...] <nd> [don_h...] */
    if (ntoks < 6) {
        rt_plan_reply_err(st, fd, req_id, 0, "ERR_PARSE", "PLAN_RUN expects plan_id ni ... nd ...");
        return;
    }
    int plan_id = 0;
    uint64_t ni = 0;
    RtCompiledPlan *pl = NULL;
    if (!rt_parse_int(toks[3], &plan_id) || !(pl = rt_plan_lookup(st, plan_id))) {
        rt_plan_reply_err(st, fd, req_id, 0, "ERR_INVALID_ARG", "unknown plan_id");
        return;
    }
    if (!rt_parse_u64(toks[4], &ni) || ni > RT_PLAN_MAX_IO ||
        ni != (uint64_t)pl->n_inputs || ntoks < 6 + (int)ni) {
        rt_plan_reply_err(st, fd, req_id, 0, "ERR_INVALID_ARG", "PLAN_RUN input count mismatch");
        return;
    }
    RtPlanScratch *ps = rt_plan_ensure_scratch(st);
    if (!ps) {
        rt_plan_reply_err(st, fd, req_id, 0, "ERR_OOM", "plan scratch allocation failed");
        return;
    }
    RtSlot **in_slots = ps->run_in_slots;
    uint64_t *out_hs = ps->run_out_hs;
    for (uint64_t i = 0; i < ni; ++i) {
        uint64_t h;
        if (!rt_parse_u64(toks[5 + i], &h) || !(in_slots[i] = rt_lookup_handle(st, h))) {
            rt_plan_reply_err(st, fd, req_id, 0, "ERR_STALE_HANDLE", "invalid PLAN_RUN input handle");
            return;
        }
    }
    size_t undo_count = 0, undo_bytes = 0;
    uint64_t paged_slots[(RT_MAX_SLOTS + 63) / 64];
    /* Reject stale weights and incompatible pools before any layer can write KV. */
    if (pl->has_paged_append) {
        if (!rt_plan_ref_handles_live(st, pl)) {
            rt_plan_reply_err(st, fd, req_id, 0, "ERR_STALE_HANDLE", "invalid resident decode handle");
            return;
        }
        /* One page address space per decode plan, with disjoint layer storage. */
        int64_t blocks = 0;
        memset(paged_slots, 0, sizeof(paged_slots));
        for (int i = 0; i < pl->n_ops; ++i) {
            RtPlanOp *op = &pl->ops[i];
            if (op->kind != POP_PAGED_ATTN_APPEND) continue;
            RtSlot *kp = rt_plan_resolve_slot(st, &op->refs[3], NULL, in_slots);
            RtSlot *vp = rt_plan_resolve_slot(st, &op->refs[4], NULL, in_slots);
            if (!kp || !vp || kp == vp || !kp->is_kv_pool || !vp->is_kv_pool ||
                kp->dtype != DT_F32 || vp->dtype != DT_F32 || kp->is_cuda || vp->is_cuda ||
                kp->kv_meta.num_blocks != vp->kv_meta.num_blocks || (blocks && kp->kv_meta.num_blocks != blocks) ||
                kp->kv_meta.block_size != op->dims[3] || vp->kv_meta.block_size != op->dims[3] ||
                kp->kv_meta.head_dim != op->dims[4] || vp->kv_meta.head_dim != op->dims[4] ||
                kp->kv_meta.n_kv_heads != op->dims[1] || vp->kv_meta.n_kv_heads != op->dims[1]) {
                rt_plan_reply_err(st, fd, req_id, i, "BAD_SHAPE", "invalid paged decode pools");
                return;
            }
            blocks = kp->kv_meta.num_blocks;
            size_t k = (size_t)(kp - st->slots), v = (size_t)(vp - st->slots);
            uint64_t kb = UINT64_C(1) << (k % 64), vb = UINT64_C(1) << (v % 64);
            if ((paged_slots[k / 64] & kb) || (paged_slots[v / 64] & vb)) {
                rt_plan_reply_err(st, fd, req_id, i, "BAD_SHAPE", "paged decode pools cannot alias other layers");
                return;
            }
            paged_slots[k / 64] |= kb;
            paged_slots[v / 64] |= vb;
            if (!pl->kv_undo) {
                size_t row_bytes = (size_t)op->dims[1] * (size_t)op->dims[4] * sizeof(float);
                if (__builtin_add_overflow(undo_bytes, row_bytes, &undo_bytes) ||
                    __builtin_add_overflow(undo_bytes, row_bytes, &undo_bytes)) {
                    rt_plan_reply_err(st, fd, req_id, i, "OVERFLOW", "paged KV undo size overflow");
                    return;
                }
                undo_count++;
            }
        }
    }
    uint64_t nd = 0;
    int don_pos = 5 + (int)ni;
    /* CR9-W3: an optional trailing ASYNC token (PLAN_RUN_ASYNC) skips the replay's final join. */
    bool async = rt_parse_u64(toks[don_pos], &nd) && nd <= RT_PLAN_MAX_IO && ntoks == don_pos + 2 + (int)nd &&
                 strcmp(toks[ntoks - 1], "ASYNC") == 0;
    if (async) ntoks--;
    /* The in-process library shares no stream bookkeeping across sessions: it always joins. */
    async = async && rt_plan_async_allowed(st);
    if (!rt_parse_u64(toks[don_pos], &nd) || nd > RT_PLAN_MAX_IO || ntoks != don_pos + 1 + (int)nd) {
        rt_plan_reply_err(st, fd, req_id, 0, "ERR_PARSE", "malformed PLAN_RUN donate handles");
        return;
    }
    uint64_t donate_bits[(RT_MAX_SLOTS + 63) / 64];
    int *donate_slots = ps->run_donate_slots;
    if (nd) memset(donate_bits, 0, sizeof(donate_bits));
    for (uint64_t i = 0; i < nd; ++i) {
        uint64_t h;
        if (!rt_parse_u64(toks[don_pos + 1 + i], &h) || !rt_lookup_handle(st, h)) {
            rt_plan_reply_err(st, fd, req_id, 0, "ERR_STALE_HANDLE", "invalid PLAN_RUN donate handle");
            return;
        }
        int slot = rt_handle_slot(h);
        uint64_t bit = UINT64_C(1) << (slot % 64);
        if (pl->has_paged_append && (paged_slots[slot / 64] & bit)) {
            rt_plan_reply_err(st, fd, req_id, 0, "ERR_INVALID_ARG", "cannot donate a paged decode pool");
            return;
        }
        if (donate_bits[slot / 64] & bit) {
            rt_plan_reply_err(st, fd, req_id, 0, "ERR_INVALID_ARG", "duplicate donate handle");
            return;
        }
        donate_bits[slot / 64] |= bit;
        donate_slots[i] = slot;
    }

    /* CR9-W3: a replay this plan left unjoined on another stream may still read its staging buffers or
     * write its outputs and scratch: join it before this run stages, launches or recaptures. */
    if (pl->cg_async_pending && !rt_plan_async_wait_stream(st, pl, st->cu.stream)) {
        rt_plan_reply_err(st, fd, req_id, 0, "ERR_SESSION_POISONED", "join of the plan's async replay failed");
        return;
    }
    if (undo_count) {
        size_t alloc_bytes;
        if (__builtin_add_overflow(undo_count * sizeof(RtPlanKvUndo), undo_bytes, &alloc_bytes) ||
            !(pl->kv_undo = (RtPlanKvUndo *)malloc(alloc_bytes))) {
            rt_plan_reply_err(st, fd, req_id, 0, "OOM", "could not allocate paged KV undo buffer");
            return;
        }
        pl->kv_undo_data = (uint8_t *)(pl->kv_undo + undo_count);
    }
    RtPlanKvTxn kv_txn = {.entries = pl->kv_undo, .next = pl->kv_undo_data};
    char errcode[64] = {0}, errbuf[256] = {0};

    /* ------------------------------------------------------------------
     * Fast path: CUDA Graph replay when a valid capture already matches.
     * Inside a caller's CGRAPH_BEGIN capture (st->cu.is_capturing here) neither
     * the replay nor the auto-capture below may run: both synchronize and the
     * capture path also frees and allocates. The plan then runs eagerly and is
     * recorded into the caller's graph, like BATCH_RUN.
     * ------------------------------------------------------------------ */
    /* An input sharing bytes with a resident tensor the plan updates in place would be read from
     * its pre-update snapshot by a graph: run eagerly, and drop a live graph so this run cannot
     * regrow or dirty the plan scratch it replays against. */
    bool cg_alias = st->is_cuda && st->cu.loaded && !st->cu.is_capturing && pl->cgraph_enable &&
                    rt_plan_input_aliases_update(st, pl, in_slots, (int)ni);
    if (cg_alias && !rt_plan_cg_destroy(st, pl)) {
        rt_plan_reply_err(st, fd, req_id, pl->n_ops, "ERR_SESSION_POISONED",
                          "join before aliased plan teardown failed");
        return;
    }
    /* CR3-W1: bound-input move bookkeeping runs on signature hits and misses alike. A capture forced
     * by the bind policy (a bound input moved while the signature still matched, or a pending bind)
     * is counted in cg_bind_captures, apart from first-run and signature-change captures. */
    bool cg_dirty_zo = rt_plan_has_dirty_zero_once(pl);
    if (cg_dirty_zo && !st->cu.is_capturing && pl->cg_captured && !rt_plan_cg_destroy(st, pl)) {
        rt_plan_reply_err(st, fd, req_id, pl->n_ops, "ERR_SESSION_POISONED",
                          "join before dirty ZERO_ONCE reset failed");
        return;
    }
    bool cg_elig = st->is_cuda && st->cu.loaded && !st->cu.is_capturing && pl->cgraph_enable &&
                   st->plan_cgraph_mode >= 0 && !cg_alias && !cg_dirty_zo;
    bool cg_sig = cg_elig && rt_plan_cg_sig_match(st, pl, in_slots, (int)ni);
    bool cg_bind_capture = cg_elig && rt_plan_cg_bind_moves(st, pl, in_slots, (int)ni) && cg_sig;
    if (cg_elig && !pl->cg_disabled && cg_sig && pl->cg_captured &&
        rt_plan_ref_handles_live(st, pl) && rt_plan_cg_bind_gate(st, pl, in_slots, (int)ni, &cg_bind_capture)) {
        int n_alloced = 0;
        bool launched = false;
        /* Reserve every output slot before any copy or launch: a full slot table then fails the
         * run cleanly, with nothing executed, no table updated and the graph kept. */
        for (int j = 0; j < pl->cg_n_out; ++j) {
            if (rt_alloc_slot(st, pl->cg_out_dtype[j], pl->cg_out_numel[j], &out_hs[j], errbuf, sizeof(errbuf)) < 0) {
                for (int k = 0; k < n_alloced; ++k) rt_free_slot_idx(st, rt_handle_slot(out_hs[k]));
                rt_plan_reply_err(st, fd, req_id, pl->n_ops, "ERR_OOM", errbuf[0] ? errbuf : "plan output allocation failed");
                return;
            }
            n_alloced = j + 1;
        }
        /* CR11-W5: patched inputs / outputs are bound to the caller's buffers instead of staged. */
        const CUdeviceptr *out_dst = rt_plan_cg_slot_dsts(st, pl, out_hs);
        if (!out_dst || !rt_plan_cg_stage_io(st, pl, in_slots, out_dst)) goto cg_replay_fail;
        /* From here a failure may follow a (partial) graph run that already updated tables. */
        launched = true;
        if (st->cu.cuGraphLaunch(pl->cg_exec, st->cu.stream) != CUDA_SUCCESS) goto cg_replay_fail;
        if (!rt_plan_cg_copy_outputs_to(st, pl, out_dst)) { strcpy(errcode, "ERR_CUDA"); goto cg_replay_fail; }
        /* An SHM serving frame that reads this run's output back inline gets its D2H queued here, so the
         * replay's one join covers it (rt_bulk_shm_append_output then only copies host memory). */
        if (pl->cg_n_out >= 1 && !async)
            rt_bulk_prefetch_output(st, rt_plan_cg_out_from(pl, 0, out_dst), pl->cg_out_nbytes[0], out_hs[0]);
        if (async) rt_plan_async_mark(st, pl);
        else if (rt_cuda_sync(st) != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); goto cg_replay_fail; }
        if (nd) {
            for (int j = 0; j < pl->cg_n_out; ++j) {
                int slot = rt_handle_slot(out_hs[j]);
                if (donate_bits[slot / 64] & (UINT64_C(1) << (slot % 64))) {
                    for (int k = 0; k < pl->cg_n_out; ++k)
                        if (out_hs[k]) rt_free_slot_idx(st, rt_handle_slot(out_hs[k]));
                    rt_plan_reply_err(st, fd, req_id, pl->n_ops, "ERR_INVALID_ARG", "donate handle aliases plan output");
                    return;
                }
            }
            for (uint64_t d = 0; d < nd; ++d) rt_free_slot_idx(st, donate_slots[d]);
        }
        pl->cg_replays++;
        rt_plan_cg_track_ptrs(pl, in_slots, (int)ni); /* CR3-W1 */
        rt_plan_send_outputs(st, fd, req_id, out_hs, pl->cg_n_out);
        return;
cg_replay_fail:
        /* Sync any pending async work before releasing fresh output slots back to
         * the pool (the launcher/copy that failed may still have in-flight ops).
         * If sync fails, poison the session and quarantine the slots instead of freeing them. */
        {
            bool sync_ok = (rt_cuda_sync(st) == CUDA_SUCCESS) && !st->poisoned;
            if (sync_ok) {
                for (int k = 0; k < n_alloced; ++k)
                    if (out_hs[k]) rt_free_slot_idx(st, rt_handle_slot(out_hs[k]));
            } else {
                st->poisoned = true;
            }
        }
        rt_plan_cg_destroy(st, pl);
        pl->cg_disabled = true;
        rt_plan_scratch_mark_dirty(pl);
        if (st->poisoned || (launched && pl->cg_mutates_ext)) {
            /* The graph may have updated caller tensors (an eager rerun would apply them twice),
             * or the stream already faulted (CR3-W1: e.g. in the batch-copy probe, before any
             * launch): either way nothing more may be submitted in this RPC. */
            st->poisoned = true;
            rt_plan_reply_err(st, fd, req_id, pl->n_ops, "ERR_SESSION_POISONED",
                     launched ? "CUDA Graph replay of an in-place plan failed after launch"
                              : "CUDA stream faulted while staging a CUDA Graph replay");
            return;
        }
        /* Nothing ran (or the graph only writes plan buffers): fall through to the eager path. */
    }

    /* ------------------------------------------------------------------
     * Capture path: (re)build the CUDA Graph on this run.
     * ------------------------------------------------------------------ */
    uint64_t *reg_h = ps->run_reg_h;
    memset(reg_h, 0, (size_t)pl->n_ops * sizeof(uint64_t));
    bool mutated_ext = false;
    int failed_at = 0, n_written = 0;
    uint64_t colred_before = st->colred_launches; /* CR5-W1: reset at plan_exec */
    bool do_capture = (st->is_cuda && st->cu.loaded && !st->cu.is_capturing && pl->cgraph_enable &&
                       st->plan_cgraph_mode >= 0 && !pl->cg_disabled && !cg_alias &&
                       rt_cgraph_plan_supported(st) && pl->n_ops <= RT_MAX_POOL);
    bool capture_active = false;
    RtPlanCaptureScratch *plan_capture_scratch = NULL;
    /* Set once this run begins its own capture; the warm-up has then already run every op. */
    bool capture_attempted = false;
    RtSlot *const *cg_in_slot_ptrs_for_exec = NULL;

    if (do_capture) {
        plan_capture_scratch = rt_plan_ensure_capture_scratch(st);
        /* Capture is optional. On OOM, run eagerly without touching capture state. */
        if (!plan_capture_scratch) do_capture = false;
    }

    if (do_capture) {
        /* CRITICAL-4: pre-load the PTX module OUTSIDE capture. Real NVIDIA driver
         * rejects cuModuleLoadDataEx during cuStreamBeginCapture_v2 (and the mock
         * now mirrors that). Any op in the plan that uses rt_cuda_ensure_plan_ops_mod
         * forces a pre-load here. */
        bool need_plan_ops = false;
        bool need_plan_recsys = false;
        for (int i = 0; i < pl->n_ops; ++i) {
            RtPlanOpKind k = pl->ops[i].kind;
            if (k == POP_EMBEDDING_BAG || k == POP_EMBEDDING_BAG_BWD ||
                k == POP_ROWWISE_ADAGRAD_STATE || k == POP_ROWWISE_ADAGRAD_PARAM ||
                k == POP_JAGGED_TO_PADDED || k == POP_BUCKETIZE || k == POP_ARGSORT) {
                need_plan_ops = true;
            }
            if (k == POP_TOPK_F32 || k == POP_TBE_FWD || k == POP_TBE_BWD_ADAGRAD ||
                k == POP_TBE_QUANT_FWD || k == POP_HSTU_ATTN_FWD || k == POP_HSTU_ATTN_BWD ||
                k == POP_INTERACT_DOT_FWD || k == POP_INTERACT_DOT_BWD ||
                k == POP_GEMM_EPI || k == POP_PADDED_TO_JAGGED || k == POP_LT_GEMM) {
                need_plan_recsys = true;
            }
            if (k == POP_BMM_EX) (void)rt_cuda_cast_ensure(st);
            if (k == POP_QUANT_MATMUL) rt_quant_matmul_prepare_capture(st);
        }
        if (need_plan_ops) {
            char ec[64] = {0}, eb[256] = {0};
            if (!rt_cuda_ensure_plan_ops_mod(st, ec, eb, sizeof(eb))) {
                pl->cg_disabled = true;
                do_capture = false;
            }
        }
        /* CR11-W3: the guard PTX module loads outside the capture. */
        for (int i = 0; do_capture && i < pl->n_ops; ++i) {
            if (rt_plan_inplace_mask(pl->ops[i].kind) != 0u && pl->ops[i].kind != POP_TBE_BWD_ADAGRAD) {
                if (!rt_og_prepare_capture(st)) {
                    pl->cg_disabled = true;
                    do_capture = false;
                }
                break;
            }
        }
        /* Pre-load the multi-tensor optimizer PTX module outside capture for POP_ADAMW_MULTI. */
        for (int i = 0; do_capture && i < pl->n_ops; ++i) {
            if (pl->ops[i].kind == POP_ADAMW_MULTI) {
                char ec[64] = {0}, eb[256] = {0};
                if (!rt_cuda_ensure_optim_mod(st, ec, eb, sizeof(eb))) {
                    pl->cg_disabled = true;
                    do_capture = false;
                }
                break;
            }
        }
        if (do_capture && need_plan_recsys) {
            char ec[64] = {0}, eb[256] = {0};
            if (!rt_cuda_ensure_plan_recsys_mod(st, ec, eb, sizeof(eb))) {
                pl->cg_disabled = true;
                do_capture = false;
            }
        }
    }

    if (do_capture) {
        /* Discard any previous CG state (signature changed or not yet captured) and
         * allocate persistent per-input buffers BEFORE the warm-up so warmup's
         * freed output buffers land in st->cu_pool AFTER cg_in_bufs are reserved
         * (otherwise the warmup pool entries would be consumed by cg_in_bufs). */
        if (!rt_plan_cg_destroy(st, pl)) {
            rt_plan_reply_err(st, fd, req_id, pl->n_ops, "ERR_SESSION_POISONED",
                              "join before plan recapture failed");
            return;
        }
        bool prep_ok = true;
        /* CR3-W1: staged inputs get a plan-owned copy, bound inputs keep the caller address. */
        for (int i = 0; i < (int)ni && prep_ok; ++i)
            prep_ok = rt_plan_cg_prepare_input(st, pl, i, in_slots[i]);
        if (prep_ok && rt_cuda_sync(st) != CUDA_SUCCESS) prep_ok = false;

        /* CRITICAL-4 + H-1: warm-up eager pass pre-fills st->cu_pool with buffers of
         * the exact sizes the capture pass will ask for, so zero cuMemAlloc_v2 /
         * cuMemFree_v2 calls happen while the stream is in capture mode. Uses the
         * caller's real input slots (not cg_in_bufs) so aliasing is irrelevant and
         * input bytes stay available for the subsequent capture pass.
         *
         * H-1 fix: do NOT expire intermediates inside the warm-up loop. Instead,
         * keep ALL warm_reg_h[0..n_ops-1] live until after rt_cuda_sync(st), THEN
         * free them all back into st->cu_pool. This guarantees cu_pool holds the
         * exact SIMULTANEOUS live buffer footprint the capture pass needs when
         * 3+ same-sized ops are live at once. */
        if (prep_ok) {
            uint64_t *warm_reg_h = plan_capture_scratch->warm_reg_h;
            memset(warm_reg_h, 0, (size_t)pl->n_ops * sizeof(uint64_t));
            bool warm_ok = true;
            char wec[64] = {0}, web[256] = {0};
            /* CR2-W3: the warm-up reserves buffers only for caller-visible in-place updates. */
            st->plan_warmup_dry = true;
            for (int i = 0; i < pl->n_ops && warm_ok; ++i) {
                uint64_t woh = 0;
                wec[0] = '\0'; web[0] = '\0';
                if (!rt_plan_exec_op(st, &pl->ops[i], warm_reg_h, in_slots,
                                     &woh, NULL, NULL, wec, web, sizeof(web))) {
                    warm_ok = false; break;
                }
                warm_reg_h[i] = woh;
                /* H-1: NO per-op expiry here; keep every warm output live so the
                 * pool receives the full simultaneous live-buffer footprint. */
            }
            st->plan_warmup_dry = false;
            /* Always drain the stream before freeing warm-up buffers (prevents GPU UAF on mid-warmup error). */
            if (rt_cuda_sync(st) != CUDA_SUCCESS) {
                st->poisoned = true;
                warm_ok = false;
            }
            /* Free ALL warm-up outputs into st->cu_pool AFTER sync so capture
             * finds buffers of every simultaneously-live size it will request.
             * CR5-W1: the pool admits every one of them (rt_plan_warmup_pool_limit). */
            int n_warm = 0;
            for (int i = 0; i < pl->n_ops; ++i) n_warm += warm_reg_h[i] != 0;
            st->plan_pool_limit = rt_plan_warmup_pool_limit(st, n_warm);
            for (int i = 0; i < pl->n_ops; ++i) {
                if (warm_reg_h[i]) {
                    rt_free_slot_idx(st, rt_handle_slot(warm_reg_h[i]));
                    warm_reg_h[i] = 0;
                }
            }
            st->plan_pool_limit = 0;
            if (!warm_ok || st->poisoned || !rt_plan_zero_once_reset(st, pl)) prep_ok = false;
        }
        /* Use a separate synthetic slot for every input position, even if caller
         * handles alias. Captured params must refer to that position's persistent buffer. */
        if (prep_ok) {
            for (int i = 0; i < (int)ni; ++i) {
                RtSlot *s = &plan_capture_scratch->in_slots[i];
                *s = *in_slots[i];
                /* CR3-W1: a bound input's synthetic slot names the caller's own buffer. */
                s->dev_ptr = pl->cg_in_ptrs[i];
                if (!pl->cg_in_bound[i]) s->alloc_bytes = pl->cg_in_bufs[i].alloc_bytes;
                s->host_ptr = NULL;
                s->is_cuda = true;
                s->in_use = true;
                plan_capture_scratch->in_slot_ptrs[i] = s;
            }
            for (int i = (int)ni; i < RT_PLAN_MAX_IO; ++i) plan_capture_scratch->in_slot_ptrs[i] = NULL;
            cg_in_slot_ptrs_for_exec = plan_capture_scratch->in_slot_ptrs;
        }
        if (prep_ok && st->cu.cuStreamBeginCapture_v2(st->cu.stream, CU_STREAM_CAPTURE_MODE_THREAD_LOCAL) == CUDA_SUCCESS) {
            st->cu.is_capturing = true;
            st->plan_own_capture = true;
            st->cu.cap_origin_stream = st->cu.stream;
            st->cu.cap_origin_sid = rt_streams_get_active_sid(st);
            capture_active = true;
            capture_attempted = true;
            rt_cg_alloc_log_set(st, pl->cg_patch_enable); /* CR11-W5 */
        } else {
            prep_ok = false;
        }
        if (!prep_ok) {
            rt_plan_cg_destroy(st, pl);
            pl->cg_disabled = true;
            do_capture = false;
            cg_in_slot_ptrs_for_exec = NULL;
            if (st->poisoned) {
                rt_plan_reply_err(st, fd, req_id, pl->n_ops, "ERR_SESSION_POISONED",
                                  "CUDA stream fault during plan capture prep");
                return;
            }
        }
    }

    /* Execute every op. In capture mode we skip the usual expiry so that no slot
     * dev_ptr captured inside the graph gets recycled; we detach and retain them
     * as cg_scratch/cg_out buffers right after cuStreamEndCapture. */
    /* CR1-W3 begin */
    uint64_t host_allocs_before = st->host_allocs;
    size_t *arena_rec_nbytes = ps->run_arena_rec_nbytes;
    bool use_cpu_arena = false;
    bool rec_cpu_arena = false;
    if (!st->is_cuda && pl->arena_enable) {
        if (pl->arena_paused) {
            /* While thrash-paused, wait for 2 prior matching steady runs so the 3rd
             * consecutive steady run records sizes and rebuilds the arena on success. */
            if (rt_plan_arena_last_sig_match(pl, in_slots, (int)ni) &&
                pl->arena_steady_streak >= 2) {
                rec_cpu_arena = true;
            }
        } else {
            if (pl->arena_built && !rt_plan_arena_sig_match(pl, in_slots, (int)ni)) {
                rt_plan_arena_destroy(st, pl);
                pl->arena_sig_mismatches++;
                if (pl->arena_sig_mismatches >= 4) {
                    pl->arena_paused = true;
                    pl->arena_steady_streak = 0;
                    pl->arena_last_n_in = -1;
                }
            }
            if (!pl->arena_paused) {
                use_cpu_arena = pl->arena_built;
                rec_cpu_arena = !pl->arena_built;
            }
        }
        if (rec_cpu_arena && pl->n_ops > 0) {
            memset(arena_rec_nbytes, 0, (size_t)pl->n_ops * sizeof(size_t));
        }
    }
    /* CR1-W3 end */
plan_exec:
    /* A cold multi-op plan should not pay for a second wake just because the
     * first GEMV woke a subset of the workers. The next replay samples anew. */
    if (!st->is_cuda && pl->n_ops > 1)
        st->pool.plan_entry_parked = rt_pool_parked_snapshot(&st->pool);
    colred_before = st->colred_launches; /* CR5-W1: committed to pl only on success */
    for (int i = 0; i < pl->n_ops; ++i) {
        failed_at = i;
        uint64_t out_h = 0;
        errcode[0] = '\0';
        errbuf[0] = '\0';
        RtSlot *const *exec_in = cg_in_slot_ptrs_for_exec ? cg_in_slot_ptrs_for_exec : in_slots;
        /* CR1-W3 begin */
        if (use_cpu_arena && pl->arena_off && pl->arena_off[i] != SIZE_MAX) {
            st->arena_bind_ptr = (uint8_t *)pl->arena_buf + pl->arena_off[i];
            st->arena_bind_nbytes = pl->arena_nbytes[i];
        } else {
            st->arena_bind_ptr = NULL;
            st->arena_bind_nbytes = 0;
        }
        /* CR1-W3 end */
        bool ok = rt_plan_exec_op(st, &pl->ops[i], reg_h, exec_in, &out_h, &mutated_ext, &kv_txn,
                                  errcode, errbuf, sizeof(errbuf));
        /* CR1-W3 begin */
        st->arena_bind_ptr = NULL;
        st->arena_bind_nbytes = 0;
        /* CR1-W3 end */
        /* Error paths in delegated ops may already have released their result. */
        reg_h[i] = (ok || rt_lookup_handle(st, out_h)) ? out_h : 0;
        n_written = i + 1;
        if (!ok || !out_h || st->poisoned) goto plan_failed;
        /* CR1-W3 begin */
        if (rec_cpu_arena) {
            arena_rec_nbytes[i] = st->slots[rt_handle_slot(out_h)].nbytes;
        }
        /* CR1-W3 end */
        /* On synchronous CPU backend, expire dead intermediates immediately; on async CUDA,
         * defer freeing until after rt_cuda_sync so in-flight device ops never see recycled memory. */
        if (!st->is_cuda) {
            for (int j = pl->expire_head[i]; j >= 0; j = pl->expire_next[j]) {
                rt_free_slot_idx(st, rt_handle_slot(reg_h[j]));
                reg_h[j] = 0;
            }
            if (st->poisoned) goto plan_failed;
        }
    }
    st->pool.plan_entry_parked = 0;

    if (capture_active) {
        /* End capture, instantiate exec. No caller slot restoration needed since
         * we never mutated any caller slot (CRITICAL-2 fix). */
        CUstream cap_s = st->cu.stream;
        CUgraph graph = NULL;
        CUresult eres = st->cu.cuStreamEndCapture(cap_s, &graph);
        bool unjoined_clean = false;
        bool ended = rt_cgraph_confirm_capture_ended(st, cap_s, eres, &unjoined_clean);
        if (!ended) {
            if (graph) st->cu.cuGraphDestroy(graph);
            st->poisoned = true;
            st->cu.capture_stuck = true;
            st->plan_own_capture = false;
            capture_active = false;
            failed_at = pl->n_ops;
            strcpy(errcode, "ERR_SESSION_POISONED");
            snprintf(errbuf, sizeof(errbuf), "cuStreamEndCapture failed without confirmed exit: %d", eres);
            pl->cg_disabled = true;
            goto plan_failed;
        }
        st->cu.is_capturing = false;
        st->cu.capture_stuck = false;
        st->cu.cap_origin_stream = NULL;
        st->cu.cap_origin_sid = 0;
        st->plan_own_capture = false;
        capture_active = false;
        if (eres != CUDA_SUCCESS || !graph) {
            if (graph) st->cu.cuGraphDestroy(graph);
            failed_at = pl->n_ops;
            strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, sizeof(errbuf), "cuStreamEndCapture failed: %d", eres);
            rt_plan_cg_destroy(st, pl); pl->cg_disabled = true;
            goto plan_failed;
        }
        if (st->n_deferred_frees > 0) {
            /* rt_cgraph_park_free deferred a pool-full free mid-capture. Only failing ops free
             * today, but the graph could reference such a block, so never publish it: plan_failed
             * releases the blocks and reruns the request eagerly. */
            st->cu.cuGraphDestroy(graph);
            failed_at = pl->n_ops;
            strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, sizeof(errbuf), "plan capture freed a device buffer");
            rt_plan_cg_destroy(st, pl); pl->cg_disabled = true;
            goto plan_failed;
        }
        CUgraphExec exec = NULL;
        CUresult ires = st->cu.cuGraphInstantiateWithFlags(&exec, graph, 0ULL);
        /* CR11-W5: a patch-enabled plan keeps the template for its node handles (rt_plan_cg_patch_attach). */
        if (ires != CUDA_SUCCESS || !exec || !pl->cg_patch_enable) {
            st->cu.cuGraphDestroy(graph);
            graph = NULL;
        }
        if (ires != CUDA_SUCCESS || !exec) {
            if (exec) st->cu.cuGraphExecDestroy(exec);
            failed_at = pl->n_ops;
            strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, sizeof(errbuf), "cuGraphInstantiateWithFlags failed: %d", ires);
            rt_plan_cg_destroy(st, pl); pl->cg_disabled = true;
            goto plan_failed;
        }
        rt_plan_cg_set_exec(st, pl, exec);
        /* The capture succeeded, so a later failure (the first launch, an output allocation or
         * copy) is reported as is: rerunning the plan eagerly would execute it a second time
         * (rev-1 R47 MED-1). */
        capture_attempted = false;
        /* Detach all reg dev_ptrs from the slot table and retain them as persistent
         * scratch/output buffers owned by the plan. HIGH-4 fix: when two output
         * entries name the same reg (duplicate out_regs), only the first detaches
         * the slot and the rest copy the same dev_ptr/alloc without a double-free
         * (tracked via cg_out_owned[]). */
        bool *is_out = plan_capture_scratch->is_out;
        memset(is_out, 0, sizeof(*is_out) * (size_t)pl->n_ops);
        for (int j = 0; j < pl->n_outputs; ++j) is_out[pl->out_regs[j]] = true;
        int *detached_for_reg = plan_capture_scratch->detached_for_reg;
        for (int i = 0; i < pl->n_ops; ++i) detached_for_reg[i] = -1;
        for (int j = 0; j < pl->n_outputs; ++j) {
            int ri = pl->out_regs[j];
            pl->cg_out_src[j] = j; /* CR3-W1: an entry whose register was not live has no source */
            if (detached_for_reg[ri] >= 0) {
                /* Duplicate output entry: share the already-detached buffer. */
                int src = detached_for_reg[ri];
                pl->cg_out_src[j] = src; /* CR3-W1: copy source, separate from ownership */
                pl->cg_out_bufs[j] = pl->cg_out_bufs[src];
                pl->cg_out_nbytes[j] = pl->cg_out_nbytes[src];
                pl->cg_out_numel[j] = pl->cg_out_numel[src];
                pl->cg_out_dtype[j] = pl->cg_out_dtype[src];
                /* Ownership stays with the src entry; zero the duplicate so
                 * rt_plan_cg_destroy does not double-free. */
                pl->cg_out_bufs[j].dev_ptr = 0;
                pl->cg_out_bufs[j].alloc_bytes = 0;
                continue;
            }
            uint64_t oh = reg_h[ri];
            RtSlot *os = rt_lookup_handle(st, oh);
            if (os) {
                pl->cg_out_bufs[j].dev_ptr = os->dev_ptr;
                pl->cg_out_bufs[j].alloc_bytes = os->alloc_bytes;
                pl->cg_out_nbytes[j] = os->nbytes;
                pl->cg_out_numel[j] = os->numel;
                pl->cg_out_dtype[j] = os->dtype;
                os->dev_ptr = 0; os->alloc_bytes = 0; os->nbytes = 0;
                rt_free_slot_idx(st, rt_handle_slot(oh));
                detached_for_reg[ri] = j;
                reg_h[ri] = 0;
            }
        }
        pl->cg_n_out = pl->n_outputs;
        bool cg_scratch_overflow = false;
        for (int i = 0; i < pl->n_ops; ++i) {
            if (is_out[i] || !reg_h[i]) continue;
            RtSlot *rs = rt_lookup_handle(st, reg_h[i]);
            if (rs) {
                if (!rs->is_external && rs->dev_ptr != 0) {
                    if (pl->cg_n_scratch < RT_PLAN_MAX_CG_BUFS) {
                        pl->cg_scratch_bufs[pl->cg_n_scratch].dev_ptr = rs->dev_ptr;
                        pl->cg_scratch_bufs[pl->cg_n_scratch].alloc_bytes = rs->alloc_bytes;
                        pl->cg_n_scratch++;
                        rs->dev_ptr = 0; rs->alloc_bytes = 0; rs->nbytes = 0;
                    } else {
                        cg_scratch_overflow = true;
                    }
                }
                rt_free_slot_idx(st, rt_handle_slot(reg_h[i]));
            }
            reg_h[i] = 0;
        }
        pl->cg_captured = true;
        pl->cg_tf32 = st->tf32;
        pl->cg_captures++;
        rt_plan_cg_patch_attach(st, pl, graph); /* CR11-W5: takes the template graph */
        graph = NULL;
        if (cg_scratch_overflow) {
            failed_at = pl->n_ops;
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, sizeof(errbuf), "CUDA Graph capture scratch buffer limit (%d) exceeded", RT_PLAN_MAX_CG_BUFS);
            rt_plan_cg_destroy(st, pl); pl->cg_disabled = true;
            goto plan_failed;
        }
        if (!rt_plan_flush_adamw_descs(st, pl, errcode, errbuf, sizeof(errbuf))) {
            failed_at = pl->n_ops;
            rt_plan_cg_destroy(st, pl); pl->cg_disabled = true;
            goto plan_failed;
        }
        /* CR3-W1 begin */
        {
            bool any_bound = false;
            for (int i = 0; i < pl->cg_n_in; ++i) any_bound = any_bound || pl->cg_in_bound[i];
            if (any_bound) pl->cg_binds++;
            if (cg_bind_capture) pl->cg_bind_captures++;
            pl->cg_bind_pending = false;
            rt_plan_cg_track_ptrs(pl, in_slots, (int)ni);
        }
        /* CR3-W1 end */
        /* Reserve every output slot before the first launch: a full slot table then fails the
         * run cleanly (the recorded graph never ran and is kept for the next run). */
        int n_alloced = 0;
        for (int j = 0; j < pl->cg_n_out; ++j) {
            if (rt_alloc_slot(st, pl->cg_out_dtype[j], pl->cg_out_numel[j], &out_hs[j], errbuf, sizeof(errbuf)) < 0) {
                for (int k = 0; k < n_alloced; ++k) rt_free_slot_idx(st, rt_handle_slot(out_hs[k]));
                failed_at = pl->n_ops; strcpy(errcode, "ERR_OOM");
                goto plan_failed;
            }
            n_alloced++;
        }
        /* From the launch on the graph may have updated caller tensors in place, so a failure
         * poisons the session instead of returning a retryable error (never rerun eagerly). */
        mutated_ext = mutated_ext || pl->cg_mutates_ext;
        /* CR11-W5: bind patched buffers to the caller's inputs and the reserved outputs (the staged
         * inputs already hold this run's bytes). A failed bind never launched: report it as is. */
        const CUdeviceptr *first_dst = rt_plan_cg_slot_dsts(st, pl, out_hs);
        if (!first_dst || !rt_plan_cgp_bind(st, pl, in_slots, first_dst)) {
            for (int k = 0; k < n_alloced; ++k) rt_free_slot_idx(st, rt_handle_slot(out_hs[k]));
            failed_at = pl->n_ops; strcpy(errcode, "ERR_CUDA");
            strcpy(errbuf, "CUDA Graph pointer patch before the first launch failed");
            rt_plan_cg_destroy(st, pl); pl->cg_disabled = true;
            goto plan_failed;
        }
        /* On real CUDA cuStreamBeginCapture only records; the kernels never ran.
         * Launch the freshly instantiated graph once so cg_out_bufs contain the
         * actual first-run outputs before we D2D copy them to the caller. */
        if (st->cu.cuGraphLaunch(pl->cg_exec, st->cu.stream) != CUDA_SUCCESS) {
            (void)rt_cuda_sync(st);
            for (int k = 0; k < n_alloced; ++k) rt_free_slot_idx(st, rt_handle_slot(out_hs[k]));
            failed_at = pl->n_ops; strcpy(errcode, "ERR_CUDA");
            strcpy(errbuf, "first cuGraphLaunch after capture failed");
            rt_plan_cg_destroy(st, pl); pl->cg_disabled = true;
            rt_plan_scratch_mark_dirty(pl);
            goto plan_failed;
        }
        /* D2D copy cg_out_bufs -> the reserved output slots, with the same authoritative source
         * resolution (duplicate outputs read the owning entry) as every replay (CR3-W1). */
        if (!rt_plan_cg_copy_outputs_to(st, pl, first_dst)) {
            (void)rt_cuda_sync(st);
            for (int k = 0; k < n_alloced; ++k) rt_free_slot_idx(st, rt_handle_slot(out_hs[k]));
            failed_at = pl->n_ops; strcpy(errcode, "ERR_CUDA");
            strcpy(errbuf, "plan output copy after the first CUDA Graph launch failed");
            rt_plan_cg_destroy(st, pl); pl->cg_disabled = true;
            rt_plan_scratch_mark_dirty(pl);
            goto plan_failed;
        }
        if (rt_cuda_sync(st) != CUDA_SUCCESS) {
            for (int k = 0; k < n_alloced; ++k) rt_free_slot_idx(st, rt_handle_slot(out_hs[k]));
            failed_at = pl->n_ops; strcpy(errcode, "ERR_CUDA");
            strcpy(errbuf, "CUDA plan sync after the first CUDA Graph launch failed");
            rt_plan_cg_destroy(st, pl); pl->cg_disabled = true;
            rt_plan_scratch_mark_dirty(pl);
            goto plan_failed;
        }
        rt_plan_cgp_release(st, pl); /* CR11-W5: the synchronized launch left these staging buffers idle */
        if (nd) {
            for (int j = 0; j < pl->cg_n_out; ++j) {
                int slot = rt_handle_slot(out_hs[j]);
                if (donate_bits[slot / 64] & (UINT64_C(1) << (slot % 64))) {
                    for (int k = 0; k < pl->cg_n_out; ++k)
                        if (out_hs[k]) rt_free_slot_idx(st, rt_handle_slot(out_hs[k]));
                    rt_plan_pool_trim(st, RT_POOL_EAGER_MAX); /* CR5-W1 */
                    rt_plan_reply_err(st, fd, req_id, pl->n_ops, "ERR_INVALID_ARG", "donate handle aliases plan output");
                    return;
                }
            }
            for (uint64_t d = 0; d < nd; ++d) rt_free_slot_idx(st, donate_slots[d]);
        }
        pl->colred_launches += st->colred_launches - colred_before; /* CR5-W1 */
        rt_plan_pool_trim(st, RT_POOL_EAGER_MAX); /* CR5-W1: drop the capture reservation */
        rt_plan_send_outputs(st, fd, req_id, out_hs, pl->cg_n_out);
        return;
    }

    /* Eager CUDA / CPU path (no capture). Original expiry + output return flow. */
    if (st->is_cuda && st->cu.loaded) {
        /* Mid-capture nothing executes and a sync would fail, so (like handle_batch_run_buf)
         * skip it: expired intermediates go to cu_pool, which CGRAPH_END pins to the graph,
         * so no later allocation can alias them. */
        if (!st->cu.is_capturing && rt_cuda_sync(st) != CUDA_SUCCESS) {
            failed_at = pl->n_ops;
            strcpy(errcode, "ERR_CUDA");
            strcpy(errbuf, "CUDA plan commit sync failed");
            goto plan_failed;
        }
        for (int i = 0; i < pl->n_ops; ++i) {
            for (int j = pl->expire_head[i]; j >= 0; j = pl->expire_next[j]) {
                if (reg_h[j]) {
                    rt_free_slot_idx(st, rt_handle_slot(reg_h[j]));
                    reg_h[j] = 0;
                }
            }
        }
    }
    if (st->poisoned) {
        failed_at = pl->n_ops;
        goto plan_failed;
    }
    /* CR1-W3 begin */
    if (!st->is_cuda) {
        for (int i = 0; i < pl->n_outputs; ++i) {
            RtSlot *os = rt_lookup_handle(st, reg_h[pl->out_regs[i]]);
            if (!os || os->arena_owned) {
                failed_at = pl->n_ops;
                st->poisoned = true;
                strcpy(errcode, "ERR_INTERNAL");
                strcpy(errbuf, "plan output backed by scratch arena");
                goto plan_failed;
            }
        }
        if (st->arena_live_slots != 0) {
            failed_at = pl->n_ops;
            st->poisoned = true;
            strcpy(errcode, "ERR_INTERNAL");
            strcpy(errbuf, "scratch arena slot leaked across plan run");
            goto plan_failed;
        }
    }
    /* CR1-W3 end */
    /* Only live slots can alias: both sets were validated in this invocation. */
    if (nd) {
        for (int i = 0; i < pl->n_outputs; ++i) {
            int slot = rt_handle_slot(reg_h[pl->out_regs[i]]);
            if (donate_bits[slot / 64] & (UINT64_C(1) << (slot % 64))) {
                failed_at = pl->n_ops;
                strcpy(errcode, "ERR_INVALID_ARG");
                strcpy(errbuf, "donate handle aliases plan output");
                goto plan_failed;
            }
        }
    }
    for (uint64_t d = 0; d < nd; ++d) {
        rt_free_slot_idx(st, donate_slots[d]);
    }
    if (st->poisoned) {
        failed_at = pl->n_ops;
        strcpy(errcode, "ERR_SESSION_POISONED");
        goto plan_failed;
    }
    for (int i = 0; i < pl->n_outputs; ++i) out_hs[i] = reg_h[pl->out_regs[i]];
    /* CR1-W2 begin */
    pl->run_count++;
    /* CR1-W2 end */
    /* CR1-W3 begin */
    if (!st->is_cuda) {
        pl->arena_last_host_allocs = st->host_allocs - host_allocs_before;
        if (use_cpu_arena) {
            pl->arena_runs++;
            pl->arena_sig_mismatches = 0;
            if (pl->arena_buf && pl->arena_bytes > 0) {
                RT_ASAN_POISON(pl->arena_buf, pl->arena_bytes);
            }
        } else if (pl->arena_paused) {
            if (rt_plan_arena_last_sig_match(pl, in_slots, (int)ni)) {
                pl->arena_steady_streak++;
                if (rec_cpu_arena && pl->arena_steady_streak >= 3) {
                    pl->arena_paused = false;
                    pl->arena_sig_mismatches = 0;
                    pl->arena_steady_streak = 0;
                    pl->arena_last_n_in = -1;
                    rt_plan_arena_build(st, pl, in_slots, (int)ni, arena_rec_nbytes);
                }
            } else {
                rt_plan_arena_save_last_sig(pl, in_slots, (int)ni);
                pl->arena_steady_streak = 1;
            }
        } else if (rec_cpu_arena) {
            rt_plan_arena_build(st, pl, in_slots, (int)ni, arena_rec_nbytes);
        }
    }
    /* CR1-W3 end */
    pl->colred_launches += st->colred_launches - colred_before; /* CR5-W1 */
    rt_plan_pool_trim(st, RT_POOL_EAGER_MAX); /* CR5-W1: a failed capture's warm-up reservation */
    rt_plan_send_outputs(st, fd, req_id, out_hs, pl->n_outputs);
    return;

plan_failed:
    rt_plan_scratch_mark_dirty(pl);
    /* CPU scatter is synchronous. Pools survive expiry and cannot be donated. */
    while (kv_txn.used) rt_plan_kv_copy(&kv_txn.entries[--kv_txn.used], true);
    st->pool.plan_entry_parked = 0;
    /* CR1-W3 begin */
    st->arena_bind_ptr = NULL;
    st->arena_bind_nbytes = 0;
    /* CR1-W3 end */
    /* CRITICAL-4: if we crashed mid-capture always end capture cleanly, destroy any
     * persistent cg state we started building, and sticky-disable capture so the
     * eager fall-back is the only remaining path (zero VRAM leak, no re-entry). */
    if (capture_active) {
        CUstream cap_s = st->cu.stream;
        CUgraph g = NULL;
        CUresult er = st->cu.cuStreamEndCapture(cap_s, &g);
        if (g) (void)st->cu.cuGraphDestroy(g);
        bool unjoined_clean = false;
        bool ended = rt_cgraph_confirm_capture_ended(st, cap_s, er, &unjoined_clean);
        st->plan_own_capture = false;
        capture_active = false;
        pl->cg_disabled = true;
        if (!ended) {
            st->poisoned = true;
            st->cu.capture_stuck = true;
        } else {
            st->cu.is_capturing = false;
            st->cu.capture_stuck = false;
            st->cu.cap_origin_stream = NULL;
            st->cu.cap_origin_sid = 0;
            rt_plan_cg_destroy(st, pl);
        }
    }
    /* Release the blocks a failing op freed mid-capture while the pool was full (deferred by
     * rt_cgraph_park_free): the capture has ended and its graph is gone. A no-op inside a
     * caller's CGRAPH_BEGIN capture or stuck capture. */
    if (!st->cu.is_capturing && !st->cu.capture_stuck) {
        rt_cgraph_drain_deferred_frees(st, 0);
    }
    rt_cg_alloc_log_set(st, false); /* CR11-W5 */
    cg_in_slot_ptrs_for_exec = NULL;
    /* The plan's own capture has ended above (unless capture_stuck), so is_capturing now means
     * a caller's CGRAPH_BEGIN capture or stuck capture: never sync it. */
    if (st->is_cuda && st->cu.loaded && !st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck) {
        (void)rt_cuda_sync(st);
    }
    for (int j = 0; j < n_written; ++j) {
        if (reg_h[j]) rt_free_slot_idx(st, rt_handle_slot(reg_h[j]));
    }
    /* CR1-W3 begin */
    if (!st->is_cuda) {
        if (st->arena_live_slots != 0) {
            st->poisoned = true;
        } else if (use_cpu_arena && pl->arena_buf && pl->arena_bytes > 0) {
            RT_ASAN_POISON(pl->arena_buf, pl->arena_bytes);
        }
    }
    /* CR1-W3 end */
    if (capture_attempted && !mutated_ext && !st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck) {
        /* Every op already ran in the warm-up, so this failure is specific to the capture
         * (e.g. an op that refuses to be recorded): rerun the request eagerly instead of
         * failing it. The inputs are untouched and nothing was donated yet. */
        capture_attempted = false;
        memset(reg_h, 0, (size_t)pl->n_ops * sizeof(uint64_t));
        n_written = 0;
        failed_at = 0;
        goto plan_exec;
    }
    rt_plan_pool_trim(st, RT_POOL_EAGER_MAX); /* CR5-W1 */
    if (mutated_ext || st->poisoned) {
        st->poisoned = true;
        rt_plan_reply_err(st, fd, req_id, failed_at, "ERR_SESSION_POISONED", errbuf[0] ? errbuf : "plan failure");
    } else {
        rt_plan_reply_err(st, fd, req_id, failed_at, errcode[0] ? errcode : "ERR_INTERNAL", errbuf);
    }
}

#endif /* ALIEN_ML_RT_PLAN_H */
