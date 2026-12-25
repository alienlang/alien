/* Zero-copy DLPack / raw-CUdeviceptr + caller-stream implementation for libalien_ml_rt.so.
 *
 * Included by ext/ml/alien_ml_rt_lib.c so all alien_ml_dlpack_* symbols share the in-process
 * runtime lock, CUDA context binding, slot table, and compiled plan executor with zero IPC.
 */

#include "rt_dlpack.h"

#ifndef ALIEN_ML_HAVE_W7_DLPACK_FEAT_LEAVES
#error "ext/ml/alien_ml_dlpack.c requires -DALIEN_ML_HAVE_W7_DLPACK_FEAT_LEAVES + rt_w7_dlpack_leaves.o"
#endif

/* Interval entry for O((n_in + n_out) log(n_in + n_out)) DLPack overlap detection. */
typedef struct {
    uint64_t lo;
    uint64_t last;    /* inclusive end byte (wraparound-safe) */
    int32_t out_idx;  /* >= 0 for output j, -1 for input */
} RtDlpInterval;

/* ABI layout & enum pins matching rt_dlpack_leaves.aln and rt_w7_dlpack_leaves.aln. */
#define W7O(T, f, o) (offsetof(T, f) == (o))
#define W7S_(f, o) W7O(RtSlot, f, o)
#define W7C(f, o) W7O(RtCompiledPlan, f, o)
#define W7P(f, o) W7O(RtDlPlanStats, f, o)
#define W7Q(f, o) W7O(RtDlPlanPatchStats, f, o)
#define W7D(f, o) W7O(RtDlpackScratch, f, o)
#define W7T(f, o) W7O(RtDLTensor, f, o)
_Static_assert(sizeof(size_t) == 8 && sizeof(uintptr_t) == 8 && sizeof(CUdeviceptr) == 8 &&
    sizeof(bool) == 1 && sizeof(int) == 4 && sizeof(RtDtype) == 4 &&
    sizeof(RtDlpInterval) == 24 && W7O(RtDlpInterval, lo, 0) &&
    W7O(RtDlpInterval, last, 8) && W7O(RtDlpInterval, out_idx, 16) &&
    sizeof(RtDlPtrArg) == 24 && W7O(RtDlPtrArg, dev_ptr, 0) &&
    W7O(RtDlPtrArg, numel, 8) && W7O(RtDlPtrArg, dtype, 16) && W7O(RtDlPtrArg, flags, 20) &&
    sizeof(RtDLDevice) == 8 && W7O(RtDLDevice, device_type, 0) && W7O(RtDLDevice, device_id, 4) &&
    sizeof(RtDLDataType) == 4 && W7O(RtDLDataType, code, 0) && W7O(RtDLDataType, bits, 1) &&
    W7O(RtDLDataType, lanes, 2) && sizeof(RtDLTensor) == 48 && W7T(data, 0) && W7T(device, 8) &&
    W7T(ndim, 16) && W7T(dtype, 20) && W7T(shape, 24) && W7T(strides, 32) && W7T(byte_offset, 40),
    "DLPack core ABI");
_Static_assert(sizeof(RtSlot) == 224 && W7S_(in_use, 0) && W7S_(next_free, 4) && W7S_(gen, 8) &&
    W7S_(epoch, 16) && W7S_(dtype, 20) && W7S_(numel, 24) && W7S_(nbytes, 32) &&
    W7S_(alloc_bytes, 40) && W7S_(is_cuda, 48) && W7S_(is_optim_state, 56) && W7S_(host_ptr, 96) &&
    W7S_(dev_ptr, 104) && W7S_(is_external, 128) && W7S_(ext_free_fn, 136) &&
    W7S_(ext_free_ctx, 144) && W7S_(last_use_epoch, 160) && W7S_(dlp_ref_seen, 216) &&
    sizeof(CudaPoolEntry) == 24 && W7O(CudaPoolEntry, alloc_bytes, 0) &&
    W7O(CudaPoolEntry, dev_ptr, 8) && W7O(CudaPoolEntry, free_epoch, 16) &&
    sizeof(RtPlanCgBuf) == 16 && W7O(RtPlanCgBuf, dev_ptr, 0) && W7O(RtPlanCgBuf, alloc_bytes, 8) &&
    sizeof(RtPlanRef) == 16 && W7O(RtPlanRef, kind, 0) && W7O(RtPlanRef, handle, 8) &&
    sizeof(RtPlanKernelArg) == 64 && W7O(RtPlanKernelArg, arg_kind, 0) &&
    W7O(RtPlanKernelArg, ref, 8) && sizeof(RtPlanOp) == 552 && W7O(RtPlanOp, kind, 0) &&
    W7O(RtPlanOp, refs, 32) && W7O(RtPlanOp, klaunch, 480) && W7O(RtPlanOp, adamw_multi, 544),
    "RtSlot/RtPlanOp ABI");
_Static_assert(sizeof(((RtPlanOp *)0)->refs) == 128, "RtPlanOp.refs size");
_Static_assert(sizeof(RtCompiledPlan) == 905736 && W7C(n_outputs, 8) && W7C(n_ops, 12) &&
    W7C(cgraph_enable, 88) && W7C(cg_captured, 89) && W7C(cg_disabled, 90) && W7C(cg_tf32, 91) &&
    W7C(has_adamw_multi_in_ref, 92) && W7C(cg_captures, 128) && W7C(cg_replays, 136) &&
    W7C(cg_exec, 160) && W7C(cg_n_in, 168) && W7C(cg_in_bufs, 176) && W7C(cg_n_out, 147632) &&
    W7C(cg_out_bufs, 147640) && W7C(cg_out_nbytes, 213176) && W7C(cg_out_numel, 245944) &&
    W7C(cg_out_dtype, 278712) && W7C(cg_n_scratch, 295096) && W7C(cg_scratch_bufs, 295104) &&
    W7C(cg_in_ptrs, 622784) && W7C(cg_in_bound, 655552) && W7C(cg_bind_want, 659648) &&
    W7C(cg_bind_never, 663744) && W7C(cg_last_ptr, 667840) && W7C(cg_ptr_streak, 700608) &&
    W7C(cg_bind_enable, 716992) && W7C(cg_bind_pending, 716993) && W7C(cg_binds, 717000) &&
    W7C(cg_in_copies, 717016) && W7C(cg_in_skipped, 717024) && W7C(cg_out_src, 717040) &&
    W7C(cg_bcopy_enable, 733424) && W7C(cg_copy_batches, 733432) && W7C(cg_patch, 733440) &&
    W7C(cg_patch_enable, 733448) && W7C(cg_patch_release, 733449) && W7C(cg_patch_n_in, 741644) &&
    W7C(cg_patch_n_out, 741648) && W7C(cg_patch_hits, 741656) && W7C(cg_patch_fallbacks, 741664) &&
    W7C(cg_d2d_bytes_saved, 741672) && W7C(cg_patch_released, 741680), "RtCompiledPlan ABI");
_Static_assert(sizeof(RtDlPlanStats) == 56 && W7P(n_ops, 0) && W7P(cgraph_enable, 4) &&
    W7P(cg_captured, 8) && W7P(cg_disabled, 12) && W7P(cg_captures, 16) && W7P(cg_replays, 24) &&
    W7P(cg_in_copies, 32) && W7P(cg_in_skipped, 40) && W7P(cg_copy_batches, 48) &&
    sizeof(RtDlPlanPatchStats) == 56 && W7Q(patch_enable, 0) && W7Q(patch_live, 4) &&
    W7Q(patch_inputs, 8) && W7Q(patch_outputs, 12) && W7Q(hits, 16) && W7Q(fallbacks, 24) &&
    W7Q(d2d_bytes_saved, 32) && W7Q(node_sets, 40) && W7Q(released_bytes, 48), "PlanStats ABI");
_Static_assert(DT_F32 == 0 && DT_F64 == 1 && DT_I32 == 2 && DT_U32 == 3 && DT_I64 == 4 &&
    DT_U64 == 5 && DT_BOOL == 6 && DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9 &&
    RT_CGP_ALIGN == 256u && RT_MAX_SLOT_BYTES == (64ULL << 30) && RT_MAX_SLOTS == 32768 &&
    RT_PLAN_MAX_IO == 4096 && RT_PLAN_MAX_OPS == 16384 && RT_PLAN_MAX_CG_BUFS == 20480 &&
    RT_FFI_DEVICE_CPU == 1 && RT_FFI_DEVICE_CUDA == 2 && RT_DLPACK_ARG_STATIC == 1u &&
    RT_DLPACK_RUN_ASYNC == 1u && RT_DLPACK_RUN_NO_CGRAPH == 2u && RT_DLPACK_RUN_CG_PATCH == 4u &&
    RT_DLPACK_STREAM_RESTORE == UINT64_MAX && REF_HANDLE == 3 && RT_PLAN_KARG_RO == 1 &&
    RT_PLAN_KARG_WO == 2 && POP_FILL == 1 && POP_GEMM == 9 && POP_BMM == 10 && POP_BMM_EX == 11 &&
    POP_EMBEDDING_BAG == 15 && POP_EMBEDDING_BAG_BWD == 16 && POP_ROWWISE_ADAGRAD_STATE == 17 &&
    POP_ROWWISE_ADAGRAD_PARAM == 18 && POP_JAGGED_TO_PADDED == 19 && POP_PADDED_TO_JAGGED == 20 &&
    POP_ARGSORT == 21 && POP_BUCKETIZE == 22 && POP_HSTU_ATTN_FWD == 24 && POP_HSTU_ATTN_BWD == 25 &&
    POP_TBE_FWD == 26 && POP_TBE_BWD_ADAGRAD == 27 && POP_TBE_QUANT_FWD == 28 &&
    POP_INTERACT_DOT_FWD == 29 && POP_INTERACT_DOT_BWD == 30 && POP_GEMM_EPI == 32 &&
    POP_KERNEL_LAUNCH == 36 && POP_ALLOC == 40 && POP_TOPK_F32 == 41 && POP_LT_GEMM == 43 &&
    POP_ADAMW_MULTI == 50 && POP_ADAMW_AMP_MULTI == 51 && POP_GRAD_NORM_MULTI == 52 &&
    POP_EMB_BAG_MULTI == 54 && POP_EMB_BAG_BWD_MULTI == 55 && POP_RWAD_MULTI == 56 &&
    POP_MUON_GNS_MULTI == 57, "enum pin mismatch");
#undef W7T
#undef W7Q
#undef W7P
#undef W7C
#undef W7S_

/* Freestanding Typed Alien-S leaves (Wave 5 rt_dlpack_leaves.o + Wave 7 rt_w7_dlpack_leaves.o). */
typedef int64_t w7i;
typedef uint64_t w7u;
typedef const void *w7c;
#define W7M void *, w7i
#define W7C w7c, w7i
extern w7i c7a_ffi_finish_refs(W7M);
extern w7i c7a_ffi_patch_survivors(W7M, W7C);
extern int32_t dlp_as_ptr_aligned(w7u, w7u, w7u);
extern int32_t dlp_as_ranges_overlap(w7u, w7u, w7u, w7u);
extern w7u dlp_as_interval_last(w7u, w7u);
extern int32_t dlp_as_sort_intervals(RtDlpInterval *, w7i);
extern w7i dlp_as_merge_sorted_intervals(RtDlpInterval *, w7i);
extern int32_t dlp_as_mark_overlapping_outputs(RtDlpInterval *, w7i, uint8_t *, int32_t);
extern int32_t dlp_as_ranges_bsearch_overlap(const RtDlpInterval *, w7i, w7u, w7u);
extern int32_t dlp_as_can_direct_output_op(int32_t);
extern int32_t dlp_as_classify_plan_ops(const int32_t *, int32_t);
extern int32_t dlp_as_pool_trim_decision(w7u, const char *, const char *, w7u, w7u *);
extern int32_t dlp_as_validate_buf(int32_t, w7u, w7u, w7u, w7u *);
extern int32_t dlp_as_validate_ptr_args(const RtDlPtrArg *, int32_t, w7u, w7u *, int32_t *);
extern int32_t dlp_as_validate_dlpack_pre(const RtDLTensor *, w7u *);
extern int32_t dlp_as_validate_dlpack_addr(w7u, w7u, int32_t, w7u, w7u *);
extern int32_t dlp_as_plan_candidates(const w7u *, int32_t, const w7u *, int32_t, uint8_t *, RtDlpInterval *);
extern int32_t dlp_as_filter_refs(const w7u *, int32_t, uint8_t *, const RtDlpInterval *, w7i, RtDlpInterval *);
extern int32_t dlp_as_plan_static_inputs(const w7u *, int32_t, const w7u *, int32_t, uint8_t *, RtDlpInterval *);
extern w7u dlp_as_ref_compact_cap(RtDlpInterval *, w7u *, w7u, w7u *);

extern w7i w7dl_alloc_ext_slot(W7M, w7u *, w7i, w7i, w7i, w7i, w7i, w7i, w7i, w7i, w7i, w7i);
extern w7i w7dl_rebind_ext_slot(W7M, w7u *, w7i, w7i, w7i, w7i);
extern w7i w7dl_fill_run_slots(W7C, const w7u *, w7i, w7i, W7M, w7i, w7i);
extern w7i w7dl_prep_patch(W7C, W7M, W7C, W7C, W7C, w7i, w7i);
extern w7i w7dl_cg_check_outputs(W7C, W7C, W7C, W7C, W7M, w7i, w7i);
extern w7i w7dl_prearm_static(W7M, W7M, W7C, W7C, W7C, W7C, w7i, w7i);
extern w7i w7dl_cg_detach_all(W7M, W7M, W7M, W7C, W7M, W7M, w7i, w7i, w7i);
extern w7i w7dl_cg_transfer_pool(W7M, W7M, w7i);
extern w7i w7dl_prep_cap_in(W7C, W7M, W7C, w7i, w7i);
extern w7i w7dl_pool_evict_to_cap(W7M, w7i, w7i, w7i, w7i, W7M, w7u *, w7i);
extern w7i w7dl_ref_probe_ops(W7C, w7i, W7M, w7i, w7i, w7i, w7i);
extern w7i w7dl_ref_probe_arr(W7C, w7i, w7i, w7i, w7i, W7M, w7i, w7i, w7i, w7i);
extern w7i w7dl_ref_collect_ops(W7C, w7i, W7M, w7i, w7i, W7M, w7i, w7i, w7u *, w7i);
extern w7i w7dl_ref_collect_arr(W7C, w7i, w7i, w7i, w7i, W7M, w7i, w7i, W7M, w7i, w7i, w7u *, w7i);
extern w7i w7dl_prep_eager(W7M, W7C, W7C, W7C, w7i, w7i, w7i);
extern w7i w7dl_check_eager_out(W7C, W7M, W7C, W7C, w7i, w7i, w7i, w7i, w7i, w7u *, w7i);
extern w7i w7dl_stream_switch_plan(w7i, w7i, w7i, w7i, w7u *, w7i);
extern w7i w7dl_plan_run_policy(W7M, w7i, w7i, w7i, w7i);
extern w7i w7dl_fill_plan_stats(W7C, w7i, w7i, W7M);
#undef W7C
#undef W7M

/* Per-session non-aliasing scratch for DLPack pointer-plan execution and CUDA Graph capture
 * (owned by RtState.dlp_scratch; freed in rt_cleanup_all_ex and ffi_fork_drop_abandoned_ctxs). */
typedef struct {
    CUdeviceptr patch_dst[RT_PLAN_MAX_IO];
    CUdeviceptr copy_dst[RT_PLAN_MAX_IO];
    RtDlpInterval ov_intervals[2 * RT_PLAN_MAX_IO];
    RtDlpInterval filt_intervals[RT_PLAN_MAX_IO];
    uint64_t in_ranges[2 * RT_PLAN_MAX_IO];
    uint64_t out_ranges[2 * RT_PLAN_MAX_IO];
    uint8_t cand_mask[RT_PLAN_MAX_IO];
    int detached_for_reg[RT_PLAN_MAX_OPS];
    bool is_out[RT_PLAN_MAX_OPS];
    uint64_t cap_warm_reg_h[RT_PLAN_MAX_OPS];
    uint64_t cap_reg_h[RT_PLAN_MAX_OPS];
    RtSlot cap_in_slots[RT_PLAN_MAX_IO];
    RtSlot *cap_in_ptrs[RT_PLAN_MAX_IO];
    CudaPoolEntry saved_pool[RT_MAX_POOL];
    uint64_t eager_reg_h[RT_PLAN_MAX_OPS];
    int32_t eager_reg_to_out[RT_PLAN_MAX_OPS];
    RtSlot run_in_slots[RT_PLAN_MAX_IO];
    RtSlot *run_in_ptrs[RT_PLAN_MAX_IO];
    size_t run_out_nbytes[RT_PLAN_MAX_IO];
    uint64_t run_in_nbytes[RT_PLAN_MAX_IO];
    int32_t plan_op_kinds[RT_PLAN_MAX_OPS];
    bool ov_hit[RT_PLAN_MAX_IO];
} RtDlpackScratch;
_Static_assert(sizeof(RtDlpackScratch) == 3563520 && W7D(patch_dst, 0) && W7D(copy_dst, 32768) &&
    W7D(in_ranges, 360448) && W7D(out_ranges, 425984) && W7D(cand_mask, 491520) &&
    W7D(detached_for_reg, 495616) && W7D(is_out, 561152) && W7D(cap_in_slots, 839680) &&
    W7D(cap_in_ptrs, 1757184) && W7D(eager_reg_to_out, 2412544) &&
    W7D(run_in_slots, 2478080) && W7D(run_in_ptrs, 3395584), "RtDlpackScratch ABI");
#undef W7D
#undef W7O

/* Inline wrappers forwarding interval & overlap primitives to Wave 5 freestanding Typed Alien-S leaves. */
static inline bool dlp_ranges_overlap(uint64_t a, size_t na, uint64_t b, size_t nb) {
    return dlp_as_ranges_overlap(a, (uint64_t)na, b, (uint64_t)nb) != 0;
}
static inline uint64_t dlp_interval_last(uint64_t base, size_t nbytes) {
    return dlp_as_interval_last(base, (uint64_t)nbytes);
}
static inline void dlp_sort_intervals(RtDlpInterval *a, size_t n) { (void)dlp_as_sort_intervals(a, (int64_t)n); }
static inline void dlp_mark_overlapping_outputs(RtDlpInterval *iv, size_t n_iv, bool *out_overlapped, int32_t n_out) {
    (void)dlp_as_mark_overlapping_outputs(iv, (int64_t)n_iv, (uint8_t *)out_overlapped, n_out);
}
static inline size_t dlp_merge_sorted_intervals(RtDlpInterval *iv, size_t n) {
    return (size_t)dlp_as_merge_sorted_intervals(iv, (int64_t)n);
}
static inline bool dlp_ranges_bsearch_overlap(const RtDlpInterval *merged, size_t m, uint64_t lo, uint64_t last) {
    return dlp_as_ranges_bsearch_overlap(merged, (int64_t)m, lo, last) != 0;
}

#define W7S(p, n) (p), (w7i)(n)
#define W7PL W7S(pl, sizeof(*pl))
#define W7DS W7S(ds, sizeof(*ds))
#define W7SL W7S(st->slots, sizeof(st->slots))

static inline RtDlpackScratch *dlp_ensure_scratch(RtState *st) {
    if (!st) return NULL;
    if (st->dlp_scratch) return (RtDlpackScratch *)st->dlp_scratch;
    if (RT_SCRATCH_OOM_HIT(3)) return NULL;
    RtDlpackScratch *ds = (RtDlpackScratch *)malloc(sizeof(*ds));
    if (!ds) return NULL;
    st->dlp_scratch = ds;
    return ds;
}

static const char *dlp_ext_err_msg(int32_t rc, bool rebind) {
    static const char *const rb[3] = {
        "NULL dev_ptr with nonzero numel", "misaligned dev_ptr", "dev_ptr address range overflow"
    };
    static const char *const ex[3] = {
        "NULL external pointer with nonzero numel", "misaligned external tensor pointer",
        "external tensor address range overflow"
    };
    if (rc <= -3 && rc >= -5) return (rebind ? rb : ex)[-3 - rc];
    return rebind ? "invalid rebind numel" : "bad external tensor dtype or numel";
}

static int32_t dlp_ptr_err_fail(const char *k, int i, int32_t rc) {
    static const char *const msgs[4] = {
        "ERR_INVALID_ARG %s[%d] byte size overflow", "ERR_INVALID_ARG NULL pointer on %s[%d]",
        "ERR_INVALID_ARG misaligned pointer on %s[%d]", "ERR_INVALID_ARG address range overflow on %s[%d]"
    };
    if (rc <= -2 && rc >= -5) return ffi_fail(RT_FFI_E_INVAL, msgs[-2 - rc], k, i);
    return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG bad %s[%d] dtype or numel", k, i);
}

static inline void dlp_clear_async_state(RtCompiledPlan *pl) {
    pl->cg_async_pending = false;
    pl->cg_async_stream = NULL;
    pl->cg_async_ev_recorded = false;
}

static inline void dlp_set_cap_flags(RtState *st, CUstream cap_stream, bool active) {
    st->cu.is_capturing = active;
    st->cu.capture_stuck = false;
    st->cu.cap_origin_stream = active ? cap_stream : NULL;
    st->cu.cap_origin_sid = active ? rt_streams_get_active_sid(st) : 0;
    st->plan_own_capture = active;
}

/* Deleter trampoline invoked from rt_free_slot_idx when an owned DLPack slot is freed. */
static void dlp_release_managed_tensor(void *ctx) {
    RtDLManagedTensor *mt = (RtDLManagedTensor *)ctx;
    if (mt && mt->deleter) mt->deleter(mt);
}

/* Allocates a slot table entry pointing at caller-owned device or host memory (zero copy). */
static int32_t dlp_alloc_external_slot(RtState *st, RtDtype dt, int64_t numel, bool is_cuda,
                                       void *host_ptr, CUdeviceptr dev_ptr,
                                       void (*free_fn)(void *), void *free_ctx, uint64_t *out_h) {
    uint64_t ext_addr = is_cuda ? (uint64_t)dev_ptr : (uint64_t)(uintptr_t)host_ptr;
    uint64_t limit = is_cuda ? UINT64_MAX : (uint64_t)UINTPTR_MAX;
    uint64_t nb_u64 = 0;
    int32_t brc = dlp_as_validate_buf((int32_t)dt, (uint64_t)numel, ext_addr, limit, &nb_u64);
    if (brc != 0) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s", dlp_ext_err_msg(brc, false));
    uint64_t sm[7] = {
        (w7u)(w7i)st->free_slot_head, (w7u)(w7i)st->last_new_slot, st->handle_seed,
        (w7u)st->active_handles, (w7u)st->active_bytes, (w7u)st->peak_bytes, 0u
    };
    w7i vrc = w7dl_alloc_ext_slot(W7SL, W7S(sm, sizeof(sm)), (w7i)st->epoch_depth, (w7i)dt, numel,
                                  (w7i)nb_u64, is_cuda ? 1 : 0, (w7i)ext_addr,
                                  (w7i)(uintptr_t)free_fn, (w7i)(uintptr_t)free_ctx, (w7i)st->comp_epoch);
    if (vrc == -6) return ffi_fail(RT_FFI_E_OOM, "ERR_OOM slot table full");
    if (vrc != 0) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s", dlp_ext_err_msg((int32_t)vrc, false));
    st->free_slot_head = (int)(w7i)sm[0];
    st->last_new_slot = (int)(w7i)sm[1];
    st->active_handles = (int)sm[3];
    st->active_bytes = (size_t)sm[4];
    st->peak_bytes = (size_t)sm[5];
    *out_h = sm[6];
    return RT_FFI_OK;
}

/* Synchronizes an arbitrary CUDA stream, including legacy default stream NULL (0). */
static bool dlp_sync_stream(RtState *st, CUstream stream) {
    if (!st->is_cuda || !st->cu.loaded || !st->cu.cuStreamSynchronize) return true;
    if (st->cu.cuStreamSynchronize(stream) != CUDA_SUCCESS) {
        st->poisoned = true;
        return false;
    }
    st->cuda_syncs++;
    return true;
}

/* Switches st->cu.stream (and cuBLAS handle if loaded) to target stream. */
static bool dlp_switch_stream(RtState *st, CUstream target) {
    if (!st->is_cuda || !st->cu.loaded) return true;
    if (st->cu.stream == target) return true;
    if (st->cublas.loaded && st->cublas.handle && st->cublas.cublasSetStream_v2) {
        if (rt_cublas_set_stream(st, target) != CUBLAS_STATUS_SUCCESS) return false;
    }
    st->cu.stream = target;
    return true;
}

/* Validates caller input/output pointer descriptors via freestanding Typed Alien-S and fills synthetic RtSlots. */
static int32_t dlp_validate_ptr_args(const RtState *st, const RtCompiledPlan *pl, RtDlpackScratch *ds,
                                     int32_t n_in, const RtDlPtrArg *inputs,
                                     int32_t n_out, const RtDlPtrArg *outputs) {
    if (n_in != pl->n_inputs || n_out != pl->n_outputs)
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG plan expects %d inputs / %d outputs, got %d / %d",
                        pl->n_inputs, pl->n_outputs, (int)n_in, (int)n_out);
    if ((n_in > 0 && inputs == NULL) || (n_out > 0 && outputs == NULL))
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL inputs or outputs array");
    uint64_t limit = st->is_cuda ? UINT64_MAX : (uint64_t)UINTPTR_MAX;
    int32_t bad = 0;
    int32_t rc = dlp_as_validate_ptr_args(inputs, n_in, limit, ds->run_in_nbytes, &bad);
    if (rc != 0) return dlp_ptr_err_fail("input", (int)bad, rc);
    rc = dlp_as_validate_ptr_args(outputs, n_out, limit, (uint64_t *)ds->run_out_nbytes, &bad);
    if (rc != 0) return dlp_ptr_err_fail("output", (int)bad, rc);
    if (!w7dl_fill_run_slots(W7S(inputs, n_in * 24LL), W7S(ds->run_in_nbytes, n_in * 8LL),
                             n_in, W7DS, st->is_cuda ? 1 : 0, (w7i)(uintptr_t)ds))
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG failed to initialize plan input slots");
    return RT_FFI_OK;
}

/* True when output j is marked patchable in pl->cg_patch->ok[pl->cg_n_in + j]. */
static inline bool dlp_cg_patch_out_ok(const RtCompiledPlan *pl, int32_t j) {
    if (!pl || !pl->cg_patch || !pl->cg_patch->ok || j < 0 || pl->cg_n_in < 0) return false;
    if (j > INT_MAX - pl->cg_n_in) return false;
    int ok_idx = pl->cg_n_in + j;
    return ok_idx < pl->cg_patch->nbuf && pl->cg_patch->ok[ok_idx];
}

static bool dlp_any_ref_overlaps_range(RtState *st, const RtCompiledPlan *pl, uint64_t base, size_t nbytes);
static bool dlp_collect_merged_ref_ranges(RtState *st, const RtCompiledPlan *pl, RtDlpackScratch *ds,
                                          RtDlpInterval **out_buf, size_t *out_count);

/* Filters surviving candidates in ds->cand_mask[0..n_out) against pl's CUDA REF_HANDLEs. */
static bool dlp_filter_cand_refs(RtState *st, const RtCompiledPlan *pl, RtDlpackScratch *ds,
                                 int32_t n_out, const bool *hit) {
    int sole = (int)c7a_ffi_patch_survivors(W7S(ds->cand_mask, n_out), W7S(hit, hit ? n_out : 0));
    if (sole == -1) return false;
    int32_t kept = 0;
    RtDlpInterval *ref_iv = NULL;
    size_t n_ref = 0u;
    if (!dlp_collect_merged_ref_ranges(st, pl, ds, &ref_iv, &n_ref)) return false;
    if (sole >= 0 && n_ref > 0u) {
        w7u lo = ds->out_ranges[2 * sole], nb = ds->out_ranges[2 * sole + 1];
        if (dlp_ranges_bsearch_overlap(ref_iv, n_ref, lo, dlp_interval_last(lo, (size_t)nb))) ds->cand_mask[sole] = 0;
        else kept = 1;
    } else {
        kept = dlp_as_filter_refs(ds->out_ranges, n_out, ds->cand_mask, ref_iv, (w7i)n_ref, ds->filt_intervals);
    }
    if (ref_iv && ref_iv != ds->ov_intervals) free(ref_iv);
    return kept > 0;
}

/* Resolves disjoint 256B-aligned output candidates in ds->cand_mask[0..n_out) against ds->in_ranges,
 * ds->out_ranges, and pl's CUDA REF_HANDLEs via Wave 5 freestanding Typed Alien-S leaves. */
static bool dlp_resolve_disjoint_outputs(RtState *st, const RtCompiledPlan *pl, RtDlpackScratch *ds,
                                         int32_t n_in, int32_t n_out) {
    int32_t mode = dlp_as_plan_candidates(ds->in_ranges, n_in, ds->out_ranges, n_out, ds->cand_mask, ds->ov_intervals);
    if (mode == -1) return false;
    if (mode >= 0) {
        if (dlp_any_ref_overlaps_range(st, pl, ds->out_ranges[2 * mode], (size_t)ds->out_ranges[2 * mode + 1])) {
            ds->cand_mask[mode] = 0;
            return false;
        }
        return true;
    }
    return dlp_filter_cand_refs(st, pl, ds, n_out, NULL);
}

static void dlp_fill_in_ranges(uint64_t *dst, RtSlot *const *in_ptrs, int32_t n_in) {
    for (int32_t i = 0; i < n_in; ++i) {
        dst[2 * i] = (w7u)in_ptrs[i]->dev_ptr;
        dst[2 * i + 1] = (w7u)in_ptrs[i]->nbytes;
    }
}

/* CR11-W5: per-output patch targets of a DLPack launch. Output j is written in place only when the
 * plan has a patch table marking output j patchable, the caller buffer is cuMemAlloc-aligned,
 * resident on this device, and shares no byte with any input, other output, or plan REF_HANDLE. */
static const CUdeviceptr *dlp_cg_patch_dsts(RtState *st, const RtCompiledPlan *pl, int32_t n_in,
                                            RtSlot *const *in_ptrs, int32_t n_out, const RtDlPtrArg *outputs,
                                            const size_t *out_nbytes) {
    RtDlpackScratch *ds = dlp_ensure_scratch(st);
    if (!ds || !pl || !pl->cg_patch || !pl->cg_patch->ok ||
        n_in < 0 || n_in > RT_PLAN_MAX_IO || n_out <= 0 || n_out > RT_PLAN_MAX_IO)
        return NULL;
    w7i nbuf = (w7i)pl->cg_patch->nbuf;
    if (w7dl_prep_patch(W7PL, W7DS, W7S(outputs, n_out * 24LL),
                        W7S(out_nbytes, n_out * 8LL), W7S(pl->cg_patch->ok, nbuf), n_out, nbuf) > 0) {
        dlp_fill_in_ranges(ds->in_ranges, in_ptrs, n_in);
        if (dlp_resolve_disjoint_outputs(st, pl, ds, n_in, n_out)) {
            for (int32_t j = 0; j < n_out; ++j)
                if (ds->cand_mask[j] && rt_cgp_ptr_device(st, pl->cg_patch, (CUdeviceptr)outputs[j].dev_ptr, out_nbytes[j]))
                    ds->patch_dst[j] = (CUdeviceptr)outputs[j].dev_ptr;
        }
    }
    return ds->patch_dst;
}

static inline bool dlp_reuse_slot_aligned(const RtCompiledPlan *pl, const RtSlot *s, int32_t j) {
    return dlp_cg_patch_out_ok(pl, j) && s->dev_ptr && s->nbytes > 0 &&
           dlp_as_ptr_aligned((w7u)s->dev_ptr, (w7u)s->nbytes, RT_CGP_ALIGN);
}

static inline bool dlp_reuse_slot_resident(RtState *st, const RtCompiledPlan *pl, const RtSlot *s) {
    return !s->is_external || rt_cgp_ptr_device(st, pl->cg_patch, s->dev_ptr, s->nbytes);
}

/* Builds safe CG_PATCH output targets and copy destinations for REUSE_OUTS.
 * Uses Wave 5 dlp_as_ptr_aligned / dlp_as_ranges_overlap (n_cand == 1) and
 * dlp_as_mark_overlapping_outputs / dlp_as_filter_refs (n_cand >= 2). */
static void dlp_cg_patch_reuse_slots(RtState *st, const RtCompiledPlan *pl, RtSlot *const *in_slots, int32_t n_in,
                                     RtSlot *const *reuse_slots, CUdeviceptr *patch_dst, CUdeviceptr *copy_dst) {
    int32_t n_out = pl ? (int32_t)pl->cg_n_out : 0, n_cand = 0, sole = -1;
    for (int32_t j = 0; j < n_out; ++j) {
        copy_dst[j] = reuse_slots[j]->dev_ptr;
        patch_dst[j] = 0;
    }
    if (n_out <= 0 || n_out > RT_PLAN_MAX_IO || !pl->cg_patch || !pl->cg_patch->ok ||
        n_in < 0 || n_in > RT_PLAN_MAX_IO) return;
    for (int32_t j = 0; j < n_out; ++j) {
        if (dlp_reuse_slot_aligned(pl, reuse_slots[j], j)) {
            sole = j;
            ++n_cand;
        }
    }
    if (n_cand == 0) return;
    if (n_cand == 1) {
        w7u b = (w7u)reuse_slots[sole]->dev_ptr;
        size_t nb = reuse_slots[sole]->nbytes;
        for (int32_t i = 0; i < n_in; ++i)
            if (dlp_ranges_overlap(b, nb, (w7u)in_slots[i]->dev_ptr, in_slots[i]->nbytes)) return;
        for (int32_t j = 0; j < n_out; ++j)
            if (j != sole && dlp_ranges_overlap(b, nb, (w7u)reuse_slots[j]->dev_ptr, reuse_slots[j]->nbytes)) return;
        if (!dlp_any_ref_overlaps_range(st, pl, b, nb) && dlp_reuse_slot_resident(st, pl, reuse_slots[sole]))
            patch_dst[sole] = reuse_slots[sole]->dev_ptr;
        return;
    }
    RtDlpackScratch *ds = dlp_ensure_scratch(st);
    if (!ds) return;
    size_t n_iv = 0u;
    for (int32_t i = 0; i < n_in; ++i) {
        w7u b = (w7u)in_slots[i]->dev_ptr;
        size_t nb = in_slots[i]->nbytes;
        if (b && nb) ds->ov_intervals[n_iv++] = (RtDlpInterval){ b, dlp_interval_last(b, nb), -1 };
    }
    for (int32_t j = 0; j < n_out; ++j) {
        w7u b = (w7u)reuse_slots[j]->dev_ptr;
        size_t nb = reuse_slots[j]->nbytes;
        ds->out_ranges[2 * j] = b;
        ds->out_ranges[2 * j + 1] = (w7u)nb;
        ds->cand_mask[j] = dlp_reuse_slot_aligned(pl, reuse_slots[j], j) ? 1u : 0u;
        if (b && nb) ds->ov_intervals[n_iv++] = (RtDlpInterval){ b, dlp_interval_last(b, nb), j };
    }
    dlp_mark_overlapping_outputs(ds->ov_intervals, n_iv, ds->ov_hit, n_out);
    if (!dlp_filter_cand_refs(st, pl, ds, n_out, ds->ov_hit)) return;
    for (int32_t j = 0; j < n_out; ++j)
        if (ds->cand_mask[j] && dlp_reuse_slot_resident(st, pl, reuse_slots[j]))
            patch_dst[j] = reuse_slots[j]->dev_ptr;
}

/* Validates output descriptors against captured plan output metadata before launching. */
static bool dlp_cg_check_outputs(const RtCompiledPlan *pl, int32_t n_out, const RtDlPtrArg *outputs,
                                 const size_t *out_nbytes, CUdeviceptr *copy_dst, char *errbuf, size_t errsz) {
    const void *pok = pl->cg_patch ? pl->cg_patch->ok : NULL;
    int64_t nbuf = pl->cg_patch ? (int64_t)pl->cg_patch->nbuf : 0;
    w7i rc = w7dl_cg_check_outputs(W7PL, W7S(outputs, n_out * 24LL), W7S(out_nbytes, n_out * 8LL),
                                   W7S(pok, nbuf), W7S(copy_dst, copy_dst ? n_out * 8LL : 0), n_out, nbuf);
    if (rc < 0) return true;
    int j = (int)(rc >> 1);
    if (rc & 1) snprintf(errbuf, errsz, "invalid CUDA Graph output buffer at %d", j);
    else snprintf(errbuf, errsz, "output[%d] shape/dtype mismatch (plan numel=%" PRId64 " dt=%d)",
                  j, pl->cg_out_numel[j], (int)pl->cg_out_dtype[j]);
    return false;
}

/* Runs the steady-state CUDA Graph replay directly on caller_stream with zero sync when async. */
static int32_t dlp_cg_replay(RtState *st, RtCompiledPlan *pl, CUstream caller_stream,
                             RtSlot *const *in_ptrs, int32_t n_out, const RtDlPtrArg *outputs,
                             const size_t *out_nbytes, bool async, bool *fallback_eager) {
    *fallback_eager = false;
    char errcode[64] = {0}, errbuf[256] = {0};
    RtDlpackScratch *ds = dlp_ensure_scratch(st);
    if (!ds) return ffi_fail(RT_FFI_E_OOM, "ERR_OOM DLPack replay scratch allocation failed");
    if (!dlp_cg_check_outputs(pl, n_out, outputs, out_nbytes, ds->copy_dst, errbuf, sizeof(errbuf)))
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s", errbuf);
    if (pl->cg_async_pending && !rt_plan_async_wait_stream(st, pl, caller_stream))
        return ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED async join before replay failed");
    CUstream saved = st->cu.stream;
    st->cu.stream = caller_stream;
    RtPlanOptimTxn optim_txn = {0};
    int o_rc = rt_plan_optim_rounds_prepare(st, pl, &optim_txn, errcode, errbuf, sizeof(errbuf));
    if (o_rc == 0) {
        st->cu.stream = saved;
        return ffi_fail(RT_FFI_E_INVAL, "%s %s", errcode[0] ? errcode : "ERR_INVALID_ARG", errbuf);
    }
    if (o_rc < 0) {
        st->cu.stream = saved;
        *fallback_eager = true;
        return RT_FFI_OK;
    }
    bool launched = false;
    /* CR11-W5: patched inputs / outputs are bound to the caller's buffers instead of staged. */
    if (!rt_plan_cg_stage_io(st, pl, in_ptrs,
                             dlp_cg_patch_dsts(st, pl, pl->cg_n_in, in_ptrs, n_out, outputs, out_nbytes)))
        goto replay_fail;
    launched = true;
    if (st->cu.cuGraphLaunch(pl->cg_exec, caller_stream) != CUDA_SUCCESS) goto replay_fail;
    rt_plan_optim_rounds_apply(&optim_txn);
    /* CR11-W5: outputs the graph wrote in place are skipped, duplicates read their owner's location. */
    if (!rt_plan_cg_copy_outputs_to(st, pl, ds->copy_dst)) goto replay_fail;
    st->cu.stream = saved;
    if (async) {
        st->cu.stream = caller_stream;
        rt_plan_async_mark(st, pl);
        st->cu.stream = saved;
    } else {
        if (!dlp_sync_stream(st, caller_stream))
            return ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED cuStreamSynchronize after replay failed");
        dlp_clear_async_state(pl);
    }
    pl->cg_replays++;
    rt_plan_cg_track_ptrs(pl, in_ptrs, pl->cg_n_in);
    return RT_FFI_OK;

replay_fail:
    st->cu.stream = saved;
    (void)dlp_sync_stream(st, caller_stream);
    rt_plan_cg_destroy(st, pl);
    pl->cg_disabled = true;
    rt_plan_scratch_mark_dirty(pl);
    if (st->poisoned || (launched && pl->cg_mutates_ext)) {
        st->poisoned = true;
        return ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED CUDA Graph replay failed");
    }
    *fallback_eager = true;
    return RT_FFI_OK;
}

/* Shared plan-op execution & expiration loop used by warmup, CUDA Graph capture, and eager paths. */
static bool dlp_run_plan_ops(RtState *st, const RtCompiledPlan *pl, uint64_t *reg_h,
                             RtSlot *const *in_ptrs, const int32_t *reg_to_out,
                             const RtDlPtrArg *outputs, const size_t *out_nbytes,
                             bool require_oh, bool *mutated_ext, int *fail_op,
                             char *ec, char *eb, size_t ebsz) {
    for (int i = 0; i < pl->n_ops; ++i) {
        uint64_t oh = 0;
        ec[0] = '\0';
        eb[0] = '\0';
        if (reg_to_out && st->is_cuda && reg_to_out[i] >= 0) {
            int32_t oj = reg_to_out[i];
            st->dlpack_out_target_ptr = (CUdeviceptr)outputs[oj].dev_ptr;
            st->dlpack_out_target_bytes = out_nbytes[oj];
            st->dlpack_out_target_dtype = (RtDtype)outputs[oj].dtype;
            st->dlpack_out_target_armed = true;
        }
        bool ok = rt_plan_exec_op(st, &pl->ops[i], reg_h, in_ptrs, &oh, mutated_ext, NULL, ec, eb, ebsz);
        if (reg_to_out) st->dlpack_out_target_armed = false;
        reg_h[i] = (ok || rt_lookup_handle(st, oh)) ? oh : 0;
        if (!ok || (require_oh && (!oh || st->poisoned))) {
            if (fail_op) *fail_op = i;
            return false;
        }
        /* Safe on both CPU and single-stream in-order CUDA: expired intermediates recycle via cu_pool. */
        for (int j = pl->expire_head[i]; j >= 0; j = pl->expire_next[j]) {
            if (reg_h[j]) {
                rt_free_slot_idx(st, rt_handle_slot(reg_h[j]));
                reg_h[j] = 0;
            }
        }
    }
    return true;
}

/* Pre-arms RT_DLPACK_ARG_STATIC inputs via freestanding Typed Alien-S, skipping output overlaps. */
static void dlp_prearm_static_inputs(RtDlpackScratch *ds, RtCompiledPlan *pl, int32_t n_in,
                                     const RtDlPtrArg *inputs, const RtSlot *in_slots,
                                     int32_t n_out, const RtDlPtrArg *outputs, const size_t *out_nbytes) {
    if (!pl->cg_bind_enable || !ds || n_in <= 0) return;
    w7i n_io = ((w7i)n_in << 32) | (w7i)(uint32_t)n_out;
    if (w7dl_prearm_static(W7PL, W7DS, W7S(inputs, n_in * 24LL),
                           W7S(in_slots, n_in * (w7i)sizeof(RtSlot)), W7S(outputs, n_out * 24LL),
                           W7S(out_nbytes, n_out * 8LL), n_io, (w7i)RT_PLAN_BIND_STREAK) <= 0 ||
        dlp_as_plan_static_inputs(ds->in_ranges, n_in, ds->out_ranges, n_out, ds->cand_mask, ds->ov_intervals) <= 0)
        return;
    (void)w7dl_prearm_static(W7PL, W7DS, W7S(inputs, n_in * 24LL),
                             W7S(in_slots, n_in * (w7i)sizeof(RtSlot)), W7S(outputs, n_out * 24LL),
                             W7S(out_nbytes, n_out * 8LL), n_io, (1LL << 32) | (w7i)RT_PLAN_BIND_STREAK);
}

/* Detaches captured register buffers into plan-owned cg_out_bufs and cg_scratch_bufs,
 * deduplicating aliased slots and matching exact base output-then-scratch free order.
 * Returns false if scratch capacity RT_PLAN_MAX_CG_BUFS overflowed (overflowed buffers are freed via st). */
static bool dlp_cg_detach_buffers(RtState *st, RtCompiledPlan *pl, uint64_t *reg_h,
                                  RtSlot *const *in_ptrs, int32_t n_in) {
    RtDlpackScratch *ds = dlp_ensure_scratch(st);
    if (!ds) return false;
    uint32_t sg = rt_state_next_dlp_ref_gen(st);
    w7i res = w7dl_cg_detach_all(W7PL, W7DS, W7SL, W7S(pl->out_regs, pl->n_outputs * 4LL),
                                 W7S(reg_h, pl->n_ops * 8LL), W7S(ds->eager_reg_to_out, sizeof(ds->eager_reg_to_out)),
                                 (w7i)st->comp_epoch, st->tf32 ? 1 : 0, (w7i)sg);
    if (res < 0) return false;
    int64_t n_free = res & 0xffffffffLL;
    for (int64_t k = 0; k < n_free; ++k) rt_free_slot_idx(st, ds->eager_reg_to_out[k]);
    rt_plan_cg_track_ptrs(pl, in_ptrs, n_in);
    return (res >> 32) == 0;
}

/* Restores st->cu_pool from saved_pool; frees isolated capture-pool blocks when safe (not poisoned). */
static void dlp_restore_pool(RtState *st, const CudaPoolEntry *saved_pool,
                             int saved_pool_len, size_t saved_pool_bytes, bool free_isolated) {
    if (free_isolated && !st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck) {
        for (int p = 0; p < st->cu_pool_len; ++p) {
            if (st->cu_pool[p].dev_ptr) (void)st->cu.cuMemFree_v2(st->cu_pool[p].dev_ptr);
        }
    }
    st->cu_pool_len = saved_pool_len;
    st->cu_pool_bytes = saved_pool_bytes;
    if (saved_pool_len > 0) memcpy(st->cu_pool, saved_pool, (size_t)saved_pool_len * sizeof(CudaPoolEntry));
}

/* Frees all remaining live handles in reg_h[0..n_ops) and clears them to 0. */
static void dlp_free_reg_handles(RtState *st, uint64_t *reg_h, int n_ops) {
    for (int i = 0; i < n_ops; ++i) {
        if (reg_h[i]) {
            rt_free_slot_idx(st, rt_handle_slot(reg_h[i]));
            reg_h[i] = 0;
        }
    }
}

/* Aborts capture preparation/instantiation, restores cu_pool & saved_stream, and sets fallback_eager. */
static int32_t dlp_cap_abort(RtState *st, RtCompiledPlan *pl, const CudaPoolEntry *saved_pool,
                             int saved_len, size_t saved_bytes, CUstream saved_stream,
                             bool free_iso, bool *fallback_eager, const char *poison_msg) {
    dlp_restore_pool(st, saved_pool, saved_len, saved_bytes, free_iso);
    (void)rt_plan_cg_destroy(st, pl);
    pl->cg_disabled = true;
    (void)dlp_switch_stream(st, saved_stream);
    *fallback_eager = !st->poisoned;
    return st->poisoned ? ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED %s", poison_msg) : RT_FFI_OK;
}

/* Captures pl into a CUDA Graph on the session's non-NULL private stream with per-op scratch
 * buffer reuse (isolating st->cu_pool so capture only allocates peak-simultaneous HBM), executes
 * the first launch, copies outputs into caller pointers, and joins once. */
static int32_t dlp_cg_capture_and_run(RtState *st, RtCompiledPlan *pl, CUstream caller_stream,
                                      int32_t n_in, const RtDlPtrArg *inputs, const RtSlot *in_slots,
                                      RtSlot *const *in_ptrs, int32_t n_out, const RtDlPtrArg *outputs,
                                      const size_t *out_nbytes, bool *fallback_eager) {
    RtDlpackScratch *ds = dlp_ensure_scratch(st);
    *fallback_eager = false;
    if (!ds) return ffi_fail(RT_FFI_E_OOM, "ERR_OOM DLPack capture scratch allocation failed");
    CUstream cap_stream = st->dlpack_stream_active && st->dlpack_saved_stream ? st->dlpack_saved_stream : st->cu.stream;
    if (cap_stream == NULL) {
        *fallback_eager = true;
        return RT_FFI_OK;
    }
    if (!dlp_sync_stream(st, caller_stream))
        return ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED sync caller_stream before capture failed");
    CUstream saved_stream = st->cu.stream;
    if (!dlp_switch_stream(st, cap_stream)) {
        *fallback_eager = true;
        return RT_FFI_OK;
    }

    for (int i = 0; i < pl->n_ops; ++i) ds->plan_op_kinds[i] = (int32_t)pl->ops[i].kind;
    int32_t op_mask = dlp_as_classify_plan_ops(ds->plan_op_kinds, pl->n_ops);
    if (op_mask & 4) (void)rt_cuda_cast_ensure(st);
    char ec[64] = {0}, eb[256] = {0};
    int32_t pre_rc = RT_FFI_OK;
    if (((op_mask & 1) && !rt_cuda_plan_ops_ready(st, ec, eb, sizeof(eb))) ||
        ((op_mask & 8) && !rt_cuda_ensure_optim_mod(st, ec, eb, sizeof(eb))) ||
        ((op_mask & 2) && !rt_cuda_ensure_plan_recsys_mod(st, ec, eb, sizeof(eb)))) {
        pl->cg_disabled = true;
        *fallback_eager = true;
        goto restore_ret;
    }
    if (pl->cg_async_pending && !rt_plan_async_wait_stream(st, pl, cap_stream)) {
        pre_rc = ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED async join before capture failed");
        goto restore_ret;
    }
    RtPlanOptimTxn cap_optim_txn = {0};
    {
        int o_rc = rt_plan_optim_rounds_prepare(st, pl, &cap_optim_txn, ec, eb, sizeof(eb));
        if (o_rc == 0) {
            pre_rc = ffi_fail(RT_FFI_E_INVAL, "%s %s", ec[0] ? ec : "ERR_INVALID_ARG", eb);
            goto restore_ret;
        }
        if (o_rc < 0) {
            *fallback_eager = true;
            goto restore_ret;
        }
    }
    if (!rt_plan_cg_destroy(st, pl) || st->poisoned) {
        pl->cg_disabled = true;
        pre_rc = ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED destroy prior graph before capture failed");
        goto restore_ret;
    }
    dlp_prearm_static_inputs(ds, pl, n_in, inputs, in_slots, n_out, outputs, out_nbytes);
    bool prep_ok = rt_plan_cg_reserve_quarantine(pl, 3u + (size_t)n_in + (size_t)pl->n_outputs + (size_t)pl->n_ops) &&
                   rt_streams_drain_all(st, false);
    for (int i = 0; i < n_in && prep_ok; ++i) prep_ok = rt_plan_cg_prepare_input(st, pl, i, in_ptrs[i]);
    if (prep_ok && rt_cuda_sync(st) != CUDA_SUCCESS) prep_ok = false;

    /* Isolate st->cu_pool during warm-up + capture so intermediate buffers are reused in-stream
     * (10x-40x lower HBM on deep models) and every captured scratch buffer belongs strictly to pl. */
    int saved_pool_len = st->cu_pool_len;
    size_t saved_pool_bytes = st->cu_pool_bytes;
    if (saved_pool_len > 0) memcpy(ds->saved_pool, st->cu_pool, (size_t)saved_pool_len * sizeof(CudaPoolEntry));
    st->cu_pool_len = 0;
    st->cu_pool_bytes = 0;

    if (prep_ok) {
        memset(ds->cap_warm_reg_h, 0, (size_t)pl->n_ops * sizeof(uint64_t));
        st->plan_warmup_dry = true;
        st->plan_pool_limit = RT_MAX_POOL;
        bool warm_ok = dlp_run_plan_ops(st, pl, ds->cap_warm_reg_h, in_ptrs, NULL, NULL, NULL,
                                        false, NULL, NULL, ec, eb, sizeof(eb));
        st->plan_warmup_dry = false;
        /* Always drain cap_stream before freeing warm-up buffers (prevents GPU UAF on mid-warmup error). */
        if (rt_cuda_sync(st) != CUDA_SUCCESS) {
            st->poisoned = true;
            warm_ok = false;
        }
        dlp_free_reg_handles(st, ds->cap_warm_reg_h, pl->n_ops);
        st->plan_pool_limit = 0;
        if (!warm_ok || st->poisoned || !rt_plan_zero_once_reset(st, pl)) prep_ok = false;
    }
    if (!prep_ok)
        return dlp_cap_abort(st, pl, ds->saved_pool, saved_pool_len, saved_pool_bytes, saved_stream,
                             true, fallback_eager, "capture warm-up failed");

    (void)w7dl_prep_cap_in(W7PL, W7DS, W7S(in_slots, n_in * (w7i)sizeof(RtSlot)), n_in, (w7i)(uintptr_t)ds);
    memset(ds->cap_reg_h, 0, (size_t)pl->n_ops * sizeof(uint64_t));
    if (st->cu.cuStreamBeginCapture_v2(cap_stream, CU_STREAM_CAPTURE_MODE_THREAD_LOCAL) != CUDA_SUCCESS)
        return dlp_cap_abort(st, pl, ds->saved_pool, saved_pool_len, saved_pool_bytes, saved_stream,
                             true, fallback_eager, "capture begin failed");
    dlp_set_cap_flags(st, cap_stream, true);
    st->plan_pool_limit = RT_MAX_POOL;
    rt_cg_alloc_log_set(st, pl->cg_patch_enable); /* CR11-W5 */
    bool cap_ok = dlp_run_plan_ops(st, pl, ds->cap_reg_h, ds->cap_in_ptrs, NULL, NULL, NULL,
                                   true, NULL, NULL, ec, eb, sizeof(eb));
    st->plan_pool_limit = 0;
    CUgraph graph = NULL;
    CUresult eres = st->cu.cuStreamEndCapture(cap_stream, &graph);
    bool unjoined_clean = false;
    if (!rt_cgraph_confirm_capture_ended(st, cap_stream, eres, &unjoined_clean)) {
        if (graph) st->cu.cuGraphDestroy(graph);
        st->poisoned = true;
        st->cu.capture_stuck = true;
        st->plan_own_capture = false;
        rt_cg_alloc_log_set(st, false);
        dlp_free_reg_handles(st, ds->cap_reg_h, pl->n_ops);
        dlp_restore_pool(st, ds->saved_pool, saved_pool_len, saved_pool_bytes, false);
        pl->cg_disabled = true;
        st->cu.stream = saved_stream;
        return ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED capture failed without confirmed exit");
    }
    dlp_set_cap_flags(st, NULL, false);
    CUgraphExec exec = NULL;
    if (cap_ok && eres == CUDA_SUCCESS && graph && st->n_deferred_frees == 0 &&
        st->cu.cuGraphInstantiateWithFlags(&exec, graph, 0ULL) != CUDA_SUCCESS) exec = NULL;
    /* CR11-W5: a patch-enabled plan keeps the template for its node handles (rt_plan_cg_patch_attach). */
    if (graph && (!exec || !pl->cg_patch_enable)) {
        st->cu.cuGraphDestroy(graph);
        graph = NULL;
    }
    if (!exec) {
        rt_cg_alloc_log_set(st, false);
        rt_cgraph_drain_deferred_frees(st, 0);
        dlp_free_reg_handles(st, ds->cap_reg_h, pl->n_ops);
        return dlp_cap_abort(st, pl, ds->saved_pool, saved_pool_len, saved_pool_bytes, saved_stream,
                             true, fallback_eager, "capture failed");
    }

    rt_plan_cg_set_exec(st, pl, exec);
    bool scratch_overflow = !dlp_cg_detach_buffers(st, pl, ds->cap_reg_h, in_ptrs, n_in);
    rt_plan_cg_patch_attach(st, pl, graph); /* CR11-W5: takes the template graph, closes the log */
    if (w7dl_cg_transfer_pool(W7PL, W7S(st->cu_pool, sizeof(st->cu_pool)), st->cu_pool_len) != 0)
        scratch_overflow = true;
    if (!scratch_overflow &&
        !rt_plan_cg_reserve_quarantine(pl, 3u + (size_t)pl->cg_n_in + (size_t)pl->cg_n_out + (size_t)pl->cg_n_scratch))
        scratch_overflow = true;
    if (scratch_overflow)
        return dlp_cap_abort(st, pl, ds->saved_pool, saved_pool_len, saved_pool_bytes, saved_stream,
                             true, fallback_eager, "capture scratch overflow");
    dlp_restore_pool(st, ds->saved_pool, saved_pool_len, saved_pool_bytes, false);

    ec[0] = '\0';
    eb[0] = '\0';
    if (!rt_plan_flush_adamw_descs(st, pl, ec, eb, sizeof(eb))) {
        (void)rt_plan_cg_destroy(st, pl);
        pl->cg_disabled = true;
        pre_rc = ffi_fail(st->poisoned ? RT_FFI_E_POISONED : RT_FFI_E_CUDA,
                          "ERR_CUDA %s", eb[0] ? eb : "ADAMW_MULTI_STEP descriptor flush failed");
        goto restore_ret;
    }
    eb[0] = '\0';
    if (!dlp_cg_check_outputs(pl, n_out, outputs, out_nbytes, ds->copy_dst, eb, sizeof(eb))) {
        pre_rc = ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s", eb);
        goto restore_ret;
    }
    bool launched = rt_plan_cgp_bind(st, pl, in_ptrs, dlp_cg_patch_dsts(st, pl, n_in, in_ptrs, n_out, outputs, out_nbytes)) &&
                    st->cu.cuGraphLaunch(pl->cg_exec, cap_stream) == CUDA_SUCCESS;
    if (launched) rt_plan_optim_rounds_apply(&cap_optim_txn);
    bool run_ok = launched && rt_plan_cg_copy_outputs_to(st, pl, ds->copy_dst) && rt_cuda_sync(st) == CUDA_SUCCESS;
    if (run_ok) rt_plan_cgp_release(st, pl); /* CR11-W5 */
    if (!run_ok) {
        if (launched && pl->cg_mutates_ext) st->poisoned = true;
        (void)rt_plan_cg_destroy(st, pl);
        pl->cg_disabled = true;
        pre_rc = ffi_fail(st->poisoned ? RT_FFI_E_POISONED : RT_FFI_E_CUDA,
                          st->poisoned ? "ERR_SESSION_POISONED mutating graph failed after launch"
                                       : "ERR_CUDA first CUDA Graph launch after capture failed");
    }
restore_ret:
    (void)dlp_switch_stream(st, saved_stream);
    return pre_rc;
}

/* Decides whether cu_pool should be trimmed via freestanding Typed Alien-S policy leaf. */
static bool dlp_should_trim_pool(RtState *st, size_t *out_target_cap) {
    uint64_t caps[3] = {0, 0, 0};
    int32_t dec = dlp_as_pool_trim_decision((uint64_t)st->cu_pool_bytes, getenv("ALIEN_ML_CUDA_POOL_MAX_MB"),
                                            getenv("ALIEN_ML_CUDA_POOL_MIN_FREE_MB"), (uint64_t)SIZE_MAX, caps);
    if (dec <= 0) return false;
    *out_target_cap = (size_t)caps[0];
    if (dec == 1) return true;
    size_t free_b = 0, total_b = 0;
    return !st->is_cuda || !st->cu.loaded || !st->cu.cuMemGetInfo_v2 ||
           st->cu.cuMemGetInfo_v2(&free_b, &total_b) != CUDA_SUCCESS || (uint64_t)free_b < caps[1];
}

/* Records runtime-owned CUevent on caller_stream so future cross-stream syncs stay valid even if
 * the caller destroys caller_stream. Falls back to synchronous stream drain if event recording fails. */
static bool dlp_mark_pool_event(RtState *st, CUstream caller_stream) {
    if (!st->is_cuda || st->cu_pool_len == 0) return true;
    if (!st->dlpack_pool_ev && st->cu.cuEventCreate) {
        /* CU_EVENT_DISABLE_TIMING = 2 */
        if (st->cu.cuEventCreate(&st->dlpack_pool_ev, 2u) != CUDA_SUCCESS) st->dlpack_pool_ev = NULL;
    }
    if (st->dlpack_pool_ev && st->cu.cuEventRecord &&
        st->cu.cuEventRecord(st->dlpack_pool_ev, caller_stream) == CUDA_SUCCESS) {
        st->dlpack_pool_stream = caller_stream;
        st->dlpack_pool_ev_pending = true;
        return true;
    }
    st->dlpack_pool_ev_pending = false;
    return dlp_sync_stream(st, caller_stream);
}

/* Evicts largest cached CUDA pool blocks down to cap_bytes after draining all streams.
 * Maintains the max-heap invariant across batches so total complexity is O(N) for cap=0 or O(N + k log N). */
static bool dlp_trim_pool_to_cap(RtState *st, size_t cap_bytes) {
    if (!st->is_cuda || st->cu.is_capturing || st->cu_pool_bytes <= cap_bytes || st->cu_pool_len == 0) return true;
    if (!rt_streams_drain_all(st, false)) return false;
    uint64_t ev[64], meta[2];
    int64_t is_heap = 0;
    while (st->cu_pool_len > 0 && st->cu_pool_bytes > cap_bytes) {
        int prev_len = st->cu_pool_len;
        w7i ne = w7dl_pool_evict_to_cap(W7S(st->cu_pool, sizeof(st->cu_pool)), st->cu_pool_len, (w7i)st->cu_pool_bytes,
                                        (w7i)cap_bytes, is_heap, W7S(ev, sizeof(ev)), W7S(meta, sizeof(meta)));
        is_heap = 1;
        st->cu_pool_len = (int)meta[0];
        st->cu_pool_bytes = (size_t)meta[1];
        for (int64_t i = 0; i < ne; ++i) (void)st->cu.cuMemFree_v2((CUdeviceptr)ev[i]);
        if (st->cu_pool_len >= prev_len) break;
    }
    return true;
}

/* Compacts and/or grows ref interval buffer via freestanding Typed Alien-S before resuming collection. */
static bool dlp_grow_ref_buf(RtDlpInterval *inline_buf, RtDlpInterval **buf, size_t *n, size_t *cap) {
    uint64_t cur_n = (uint64_t)*n, new_cap = 0u;
    uint64_t bytes = dlp_as_ref_compact_cap(*buf, &cur_n, (uint64_t)*cap, &new_cap);
    *n = (size_t)cur_n;
    if (bytes == UINT64_MAX) return false;
    if (bytes > 0u) {
        if (RT_SCRATCH_OOM_HIT(11)) return false;
        RtDlpInterval *nb = (*buf == inline_buf) ? (RtDlpInterval *)malloc((size_t)bytes)
                                                 : (RtDlpInterval *)realloc(*buf, (size_t)bytes);
        if (!nb) return false;
        if (*buf == inline_buf && *n > 0u) memcpy(nb, inline_buf, *n * sizeof(RtDlpInterval));
        *buf = nb;
        *cap = (size_t)new_cap;
    }
    return true;
}

/* Each nonempty tail contains at most one record per distinct live slot. */
static inline bool dlp_finalize_iv_last(RtDlpInterval *buf, size_t from, size_t to) {
    return from == to || (to > from && to <= RT_MAX_SLOTS &&
                         c7a_ffi_finish_refs(W7S(buf + from, (to - from) * sizeof(*buf))) == 0);
}

static int dlp_visit_one_arr(RtState *st, w7c arr, w7i cnt, w7i str, w7i rof, w7i aof,
                             uint32_t sg, uint64_t base, size_t nbytes, RtDlpInterval *inline_buf,
                             RtDlpInterval **buf, size_t *n, size_t *cap) {
    const w7i sb = (w7i)sizeof(st->slots), ce = (w7i)st->comp_epoch;
    if (!buf) {
        return w7dl_ref_probe_arr(W7S(arr, cnt * str), cnt, str, rof, aof,
                                  st->slots, sb, sg, ce, (w7i)base, (w7i)nbytes) ? 1 : 0;
    }
    w7u cursor = 0u;
    for (;;) {
        size_t prev_n = *n;
        w7i rc = w7dl_ref_collect_arr(W7S(arr, cnt * str), cnt, str, rof, aof,
                                      st->slots, sb, sg, ce, W7S(*buf, *cap * 24u), (w7i)*n, (w7i)*cap, &cursor, 8);
        *n = (rc >= 0) ? (size_t)rc : (size_t)((-rc) - 1);
        if (!dlp_finalize_iv_last(*buf, prev_n, *n)) return -1;
        if (rc >= 0) return 0;
        if (!dlp_grow_ref_buf(inline_buf, buf, n, cap)) return -1;
    }
}

/* Shared probe/collect visitor over extra RtPlanAdamwMulti & RtPlanKernelLaunch reference arrays. */
static int dlp_visit_extra_refs(RtState *st, const RtCompiledPlan *pl, uint32_t sg,
                                uint64_t base, size_t nbytes, RtDlpInterval *inline_buf,
                                RtDlpInterval **buf, size_t *n, size_t *cap) {
    for (int i = 0; i < pl->n_ops; ++i) {
        const RtPlanOp *op = &pl->ops[i];
        int rc = 0;
        if (rt_plan_is_multi_op(op->kind) && op->adamw_multi) {
            rc = dlp_visit_one_arr(st, &op->adamw_multi->state_ref, 1, 16, 0, -1, sg, base, nbytes, inline_buf, buf, n, cap);
            if (rc == 0 && op->adamw_multi->refs && op->adamw_multi->nrefs > 0)
                rc = dlp_visit_one_arr(st, op->adamw_multi->refs, op->adamw_multi->nrefs, 16, 0, -1, sg, base, nbytes, inline_buf, buf, n, cap);
        }
        if (rc == 0 && op->kind == POP_KERNEL_LAUNCH && op->klaunch && op->klaunch->nargs > 0)
            rc = dlp_visit_one_arr(st, op->klaunch->args, op->klaunch->nargs, 64, 8, 0, sg, base, nbytes, inline_buf, buf, n, cap);
        if (rc != 0) return rc;
    }
    return 0;
}

/* Single-candidate sparse probe: returns true iff any live CUDA REF_HANDLE in pl overlaps [base, base + nbytes). */
static bool dlp_any_ref_overlaps_range(RtState *st, const RtCompiledPlan *pl, uint64_t base, size_t nbytes) {
    if (!st || !pl || pl->n_ops <= 0 || base == 0u || nbytes == 0u) return false;
    uint32_t sg = rt_state_next_dlp_ref_gen(st);
    w7i rc = w7dl_ref_probe_ops(W7S(pl->ops, pl->n_ops * 552LL), pl->n_ops, W7SL,
                                sg, (w7i)st->comp_epoch, (w7i)base, (w7i)nbytes);
    return rc == 2 ? (dlp_visit_extra_refs(st, pl, sg, base, nbytes, NULL, NULL, NULL, NULL) == 1) : (rc == 1);
}

/* Collects all live CUDA REF_HANDLE byte ranges referenced by pl, deduplicating in O(1), sorting, and merging. */
static bool dlp_collect_merged_ref_ranges_ex(RtState *st, const RtCompiledPlan *pl,
                                             RtDlpInterval *inline_buf, size_t inline_cap,
                                             RtDlpInterval **out_buf, size_t *out_count) {
    if (!st || !pl || pl->n_ops <= 0) {
        *out_buf = inline_buf;
        *out_count = 0u;
        return true;
    }
    uint32_t sg = rt_state_next_dlp_ref_gen(st);
    RtDlpInterval *buf = inline_buf;
    size_t n = 0u, cap = inline_cap;
    w7u cursor[3] = {0, 0, 0};
    for (;;) {
        size_t prev_n = n;
        w7i rc = w7dl_ref_collect_ops(W7S(pl->ops, pl->n_ops * 552LL), pl->n_ops, W7SL,
                                      sg, (w7i)st->comp_epoch, W7S(buf, cap * 24u), (w7i)n, (w7i)cap, W7S(cursor, sizeof(cursor)));
        n = (rc >= 0) ? (size_t)rc : (size_t)((-rc) - 1);
        if (!dlp_finalize_iv_last(buf, prev_n, n)) goto oom;
        if (rc >= 0) break;
        if (!dlp_grow_ref_buf(inline_buf, &buf, &n, &cap)) goto oom;
    }
    if (cursor[2] && dlp_visit_extra_refs(st, pl, sg, 0, 0, inline_buf, &buf, &n, &cap) < 0) goto oom;
    dlp_sort_intervals(buf, n);
    *out_buf = buf;
    *out_count = dlp_merge_sorted_intervals(buf, n);
    return true;
oom:
    if (buf != inline_buf) free(buf);
    *out_buf = NULL;
    *out_count = 0u;
    return false;
}

/* Production wrapper reusing ds->ov_intervals (8,192 inline slots; zero heap allocation up to
 * 8,192 distinct live CUDA REF_HANDLE slots once ds->ov_hit has been populated). */
static bool dlp_collect_merged_ref_ranges(RtState *st, const RtCompiledPlan *pl, RtDlpackScratch *ds,
                                          RtDlpInterval **out_buf, size_t *out_count) {
    return dlp_collect_merged_ref_ranges_ex(st, pl, ds->ov_intervals,
                                            sizeof(ds->ov_intervals) / sizeof(ds->ov_intervals[0]),
                                            out_buf, out_count);
}

/* Executes pl eagerly on caller_stream (CUDA) or host (CPU), writing non-overlapping 256B-aligned
 * CUDA plan outputs directly into caller device pointers with zero D2D copy and bounded cu_pool. */
static int32_t dlp_exec_eager(RtState *st, RtCompiledPlan *pl, CUstream caller_stream,
                              int32_t n_in, RtSlot *const *in_ptrs, int32_t n_out,
                              const RtDlPtrArg *outputs, const size_t *out_nbytes, bool async) {
    RtDlpackScratch *ds = dlp_ensure_scratch(st);
    if (!ds) return ffi_fail(RT_FFI_E_OOM, "ERR_OOM DLPack eager scratch allocation failed");
    memset(ds->eager_reg_h, 0, (size_t)pl->n_ops * sizeof(uint64_t));
    if (st->is_cuda && pl->cg_async_pending && !rt_plan_async_wait_stream(st, pl, caller_stream))
        return ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED async join before eager failed");
    if (st->is_cuda && st->dlpack_pool_ev_pending && !rt_dlpack_pool_wait_stream(st, caller_stream))
        return ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED pool event join before eager failed");
    if (st->is_cuda) {
        for (int32_t j = 0; j < n_out; ++j) {
            int ri = pl->out_regs[j];
            ds->cand_mask[j] = (ri >= 0 && ri < pl->n_ops &&
                                dlp_as_can_direct_output_op((int32_t)pl->ops[ri].kind)) ? 1u : 0u;
        }
        if (w7dl_prep_eager(W7DS, W7S(pl->out_regs, n_out * 4LL), W7S(outputs, n_out * 24LL),
                            W7S(out_nbytes, n_out * 8LL), pl->n_ops, n_out, 0) > 0 &&
            n_in >= 0 && n_in <= RT_PLAN_MAX_IO) {
            dlp_fill_in_ranges(ds->in_ranges, in_ptrs, n_in);
            if (dlp_resolve_disjoint_outputs(st, pl, ds, n_in, n_out))
                (void)w7dl_prep_eager(W7DS, W7S(pl->out_regs, n_out * 4LL), W7S(outputs, n_out * 24LL),
                                      W7S(out_nbytes, n_out * 8LL), pl->n_ops, n_out, 1);
        }
    }
    CUstream saved_stream = st->is_cuda ? st->cu.stream : NULL;
    if (st->is_cuda && !dlp_switch_stream(st, caller_stream))
        return ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA cublasSetStream failed for caller stream");
    char ec[64] = {0}, eb[256] = {0};
    int32_t rc = RT_FFI_OK;
    if (st->is_cuda) {
        st->dlpack_eager_stream = caller_stream;
        st->dlpack_eager_active = true;
    }
    bool mutated_ext = false;
    int fail_op = 0;
    if (!dlp_run_plan_ops(st, pl, ds->eager_reg_h, in_ptrs, ds->eager_reg_to_out, outputs, out_nbytes,
                          true, &mutated_ext, &fail_op, ec, eb, sizeof(eb))) {
        if (mutated_ext) st->poisoned = true;
        rc = ffi_fail(st->poisoned ? RT_FFI_E_POISONED : ffi_gpu_code_status(ec[0] ? ec : "ERR_INTERNAL"),
                      "%s op %d: %s", st->poisoned ? "ERR_SESSION_POISONED" : (ec[0] ? ec : "ERR_INTERNAL"),
                      fail_op, eb[0] ? eb : "plan op failed");
    }
    if (rc == RT_FFI_OK) {
        /* Preserve exact per-output validation-then-copy order. */
        for (int32_t j = 0; j < n_out; ++j) {
            uint64_t src_ptr = 0;
            if (w7dl_check_eager_out(W7S(ds->eager_reg_h, pl->n_ops * 8LL), W7SL, W7S(pl->out_regs, n_out * 4LL),
                                     W7S(outputs, n_out * 24LL), j, (w7i)out_nbytes[j], pl->n_ops,
                                     st->is_cuda ? 1 : 0, (w7i)st->comp_epoch, W7S(&src_ptr, 8)) != 0) {
                rc = ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG eager output[%d] mismatch", (int)j);
                break;
            }
            if (out_nbytes[j] == 0) continue;
            if (st->is_cuda) {
                if ((CUdeviceptr)src_ptr == (CUdeviceptr)outputs[j].dev_ptr) continue;
                if (st->cu.cuMemcpyDtoDAsync_v2((CUdeviceptr)outputs[j].dev_ptr, (CUdeviceptr)src_ptr,
                                                out_nbytes[j], caller_stream) != CUDA_SUCCESS) {
                    rc = ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA eager output D2D copy failed");
                    break;
                }
            } else {
                void *dst = (void *)(uintptr_t)outputs[j].dev_ptr;
                void *src = (void *)(uintptr_t)src_ptr;
                if (dst != src) memmove(dst, src, out_nbytes[j]);
            }
        }
    }
    if (rc != RT_FFI_OK && mutated_ext) {
        st->poisoned = true;
        rc = ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED eager plan failed after mutating external state");
    }
    dlp_free_reg_handles(st, ds->eager_reg_h, pl->n_ops);
    if (st->is_cuda) {
        st->dlpack_eager_active = false;
        st->dlpack_eager_stream = NULL;
        if (!async || rc != RT_FFI_OK) {
            if (!dlp_sync_stream(st, caller_stream) && rc == RT_FFI_OK)
                rc = ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED eager stream sync failed");
            if (!st->poisoned) {
                st->dlpack_pool_ev_pending = false;
                if (pl->cg_async_pending && pl->cg_async_stream == caller_stream) dlp_clear_async_state(pl);
            }
        } else if (st->cu_pool_len > 0 && !dlp_mark_pool_event(st, caller_stream)) {
            rc = ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED pool event record failed");
        }
        size_t cap_bytes = 0;
        if (dlp_should_trim_pool(st, &cap_bytes) && !dlp_trim_pool_to_cap(st, cap_bytes) && rc == RT_FFI_OK)
            rc = ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED CUDA pool trim failed");
        (void)dlp_switch_stream(st, saved_stream);
    }
    if (rc == RT_FFI_OK) pl->run_count++;
    return rc;
}

/* Shared session-entry helpers (enter + optional out-zeroing + poison check, and plan lookup). */
static int32_t dlp_enter_live_zero(RtFfiState *handle, RtState **out_st, uint64_t *zero_u64, int32_t *zero_i32) {
    int32_t rc = ffi_enter(handle, false, out_st);
    if (rc != RT_FFI_OK) return rc;
    if (zero_u64) *zero_u64 = 0;
    if (zero_i32) *zero_i32 = 0;
    rc = ffi_check_poison(*out_st);
    return rc != RT_FFI_OK ? ffi_leave(rc) : RT_FFI_OK;
}

static int32_t dlp_enter_live(RtFfiState *handle, RtState **out_st) {
    return dlp_enter_live_zero(handle, out_st, NULL, NULL);
}

static int32_t dlp_enter_plan(RtFfiState *handle, int64_t plan_id, bool ro, RtState **out_st, RtCompiledPlan **out_pl) {
    int32_t rc = ro ? ffi_enter_ex(handle, true, false, out_st) : dlp_enter_live(handle, out_st);
    if (rc != RT_FFI_OK) return rc;
    *out_pl = (plan_id >= INT_MIN && plan_id <= INT_MAX) ? rt_plan_lookup(*out_st, (int)plan_id) : NULL;
    return *out_pl ? RT_FFI_OK : ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG unknown plan_id"));
}

static inline bool dlp_env_is_zero(const char *name) {
    const char *v = getenv(name);
    return v && v[0] == '0' && v[1] == '\0';
}

static inline w7i dlp_pol(RtCompiledPlan *pl, uint32_t rf, w7i ph, w7i cm) {
    return w7dl_plan_run_policy(W7PL, (w7i)rf, ph, cm, RT_MAX_POOL);
}

/* Lazy CUDA Graph auto-enable & RT_DLPACK_RUN_CG_PATCH policy via w7dl_plan_run_policy. */
static int32_t dlp_apply_plan_policy(RtState *st, RtCompiledPlan *pl, RtDlpackScratch *ds,
                                     int32_t n_in, uint32_t run_flags, bool *out_use_cg) {
    *out_use_cg = false;
    bool cu_ok = st->is_cuda && st->cu.loaded;
    int sup = -1;
    w7i qc = (cu_ok ? 1LL : 0LL) | (st->is_cuda ? 2LL : 0LL) |
             (st->plan_cgraph_mode >= 0 ? 4LL : 0LL) | ((!cu_ok || !st->cu.is_capturing) ? 8LL : 0LL);
    w7i q = dlp_pol(pl, run_flags, 0, qc);
    if (q & 1) {
        sup = rt_cgraph_plan_supported(st) ? 1 : 0;
        if (sup && rt_plan_is_cgraph_safe(pl)) {
            w7i ac = st->plan_cgraph_mode > 0 ? 1LL : (dlp_env_is_zero("ALIEN_ML_PLAN_CGRAPH") ? 2LL : 0LL);
            if (!(ac & 2)) {
                if (dlp_env_is_zero("ALIEN_ML_PLAN_CG_BIND")) ac |= 4LL;
                if (dlp_env_is_zero("ALIEN_ML_PLAN_CG_BATCH_COPY")) ac |= 8LL;
            }
            if (dlp_pol(pl, run_flags, 1, ac)) rt_plan_cgp_env(pl);
        }
    }
    if (q & 2) {
        w7i pa = dlp_pol(pl, run_flags, 2, st->is_cuda ? 1LL : 0LL);
        if (pa == 2 && !rt_plan_cg_destroy(st, pl))
            return ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED join before patch enable failed");
        if (pa > 0) (void)dlp_pol(pl, run_flags, 3, dlp_env_is_zero("ALIEN_ML_PLAN_CG_PATCH_RELEASE") ? 1LL : 0LL);
    }
    if ((q & 4) && pl->cgraph_enable) {
        if (sup < 0) sup = rt_cgraph_plan_supported(st) ? 1 : 0;
        if (sup && !rt_plan_input_aliases_update(st, pl, ds->run_in_ptrs, n_in)) *out_use_cg = true;
    }
    return RT_FFI_OK;
}

/* -------------------------------------------------------------------------
 * Public Exported DLPack / Raw-CUdeviceptr / Caller-Stream API
 * ------------------------------------------------------------------------- */

RT_FFI_API uint32_t alien_ml_dlpack_abi_version(void) { return RT_DLPACK_ABI_VERSION; }

RT_FFI_API int32_t alien_ml_dlpack_set_stream(RtFfiState *handle, uint64_t cu_stream) {
    RtState *st = NULL;
    int32_t rc = dlp_enter_live(handle, &st);
    if (rc != RT_FFI_OK) return rc;
    if (!st->is_cuda || !st->cu.loaded) return ffi_leave(RT_FFI_OK);
    if (st->cu.is_capturing)
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE cannot switch stream during capture"));
    if (st->cu.async_dma_pending && !rt_cuda_drain_async_dma(st))
        return ffi_leave(ffi_fail(st->poisoned ? RT_FFI_E_POISONED : RT_FFI_E_UNSUPPORTED,
                                  "%s failed to drain pending async DMA before stream switch",
                                  st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CAPTURE"));
    w7u plan[3] = {0, 0, 0};
    if (!w7dl_stream_switch_plan((w7i)cu_stream, (w7i)(uintptr_t)st->cu.stream,
                                 (w7i)(uintptr_t)st->dlpack_saved_stream,
                                 st->dlpack_stream_active ? 1 : 0, W7S(plan, sizeof(plan))))
        return ffi_leave(RT_FFI_OK);
    CUstream old = st->cu.stream;
    if (!dlp_switch_stream(st, (CUstream)(uintptr_t)plan[0]))
        return ffi_leave(ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA cublasSetStream failed"));
    rt_track_detach(st, old);
    st->dlpack_saved_stream = (CUstream)(uintptr_t)plan[1];
    st->dlpack_stream_active = plan[2] != 0u;
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_dlpack_get_stream(RtFfiState *handle, uint64_t *out_cu_stream) {
    if (out_cu_stream == NULL) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL out_cu_stream");
    RtState *st = NULL;
    int32_t rc = ffi_enter_ex(handle, true, false, &st);
    if (rc != RT_FFI_OK) return rc;
    *out_cu_stream = (st->is_cuda && st->cu.loaded) ? (uint64_t)(uintptr_t)st->cu.stream : 0u;
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_dlpack_wrap_cuda(RtFfiState *handle, int32_t dtype, uint64_t dev_ptr, int64_t numel,
                                             uint64_t *out_h) {
    if (out_h == NULL) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL out_h");
    if (dtype < 0 || dtype > (int32_t)DT_U8) return ffi_fail(RT_FFI_E_DTYPE, "ERR_BAD_DTYPE unknown dtype");
    RtState *st = NULL;
    int32_t rc = dlp_enter_live_zero(handle, &st, out_h, NULL);
    if (rc != RT_FFI_OK) return rc;
    if (!st->is_cuda) return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_UNSUPPORTED wrap_cuda requires a CUDA session"));
    return ffi_leave(dlp_alloc_external_slot(st, (RtDtype)dtype, numel, true, NULL, (CUdeviceptr)dev_ptr, NULL, NULL, out_h));
}

RT_FFI_API int32_t alien_ml_dlpack_rebind_cuda(RtFfiState *handle, uint64_t h, uint64_t dev_ptr, int64_t numel) {
    RtState *st = NULL;
    int32_t rc = dlp_enter_live(handle, &st);
    if (rc != RT_FFI_OK) return rc;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s) return ffi_leave(ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE stale handle"));
    if (!s->is_external || !s->is_cuda || s->ext_free_fn != NULL)
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG handle is not a rebindable external CUDA slot"));
    uint64_t nb_u64 = 0;
    int32_t brc = dlp_as_validate_buf((int32_t)s->dtype, (uint64_t)numel, dev_ptr, UINT64_MAX, &nb_u64);
    if (brc != 0) return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s", dlp_ext_err_msg(brc, true)));
    w7u acct[2] = { (w7u)st->active_bytes, (w7u)st->peak_bytes };
    w7i vrc = w7dl_rebind_ext_slot(W7S(s, sizeof(*s)), W7S(acct, sizeof(acct)), (w7i)dev_ptr, numel, (w7i)nb_u64);
    if (vrc != 0) return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s", dlp_ext_err_msg((int32_t)vrc, true)));
    st->active_bytes = (size_t)acct[0];
    st->peak_bytes = (size_t)acct[1];
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_dlpack_from_dlpack(RtFfiState *handle, RtDLManagedTensor *mt, int32_t take_ownership,
                                               uint64_t *out_h) {
    if (mt == NULL || out_h == NULL) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL mt or out_h");
    const RtDLTensor *t = &mt->dl_tensor;
    uint64_t meta[2] = {0, 0};
    int32_t prc = dlp_as_validate_dlpack_pre(t, meta);
    if (prc != 0) {
        static const int32_t ecodes[4] = {RT_FFI_E_INVAL, RT_FFI_E_DTYPE, RT_FFI_E_INVAL, RT_FFI_E_UNSUPPORTED};
        static const char *const emsgs[4] = {
            "ERR_INVALID_ARG invalid DLPack ndim or shape",
            "ERR_BAD_DTYPE unsupported DLPack dtype",
            "ERR_INVALID_ARG negative or overflowing DLPack shape",
            "ERR_UNSUPPORTED non-contiguous DLPack tensor"
        };
        int idx = (prc <= -1 && prc >= -4) ? (-1 - prc) : 0;
        return ffi_fail(ecodes[idx], "%s", emsgs[idx]);
    }
    RtDtype dt = (RtDtype)meta[0];
    int64_t numel = (int64_t)meta[1];
    RtState *st = NULL;
    int32_t rc = dlp_enter_live_zero(handle, &st, out_h, NULL);
    if (rc != RT_FFI_OK) return rc;
    bool is_cuda = (t->device.device_type == RT_FFI_DEVICE_CUDA);
    if (is_cuda != st->is_cuda || (!is_cuda && t->device.device_type != RT_FFI_DEVICE_CPU))
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_UNSUPPORTED DLPack device mismatch"));
    if (is_cuda && t->device.device_id != st->device_id)
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_UNSUPPORTED DLPack CUDA device_id mismatch"));
    uint64_t addr = 0;
    int32_t arc = dlp_as_validate_dlpack_addr((uint64_t)(uintptr_t)t->data, t->byte_offset, (int32_t)dt,
                                              (uint64_t)numel, &addr);
    if (arc != 0) {
        static const char *const amsgs[3] = {
            "ERR_INVALID_ARG NULL DLPack data pointer",
            "ERR_INVALID_ARG DLPack byte_offset overflow",
            "ERR_INVALID_ARG misaligned DLPack data pointer"
        };
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "%s", amsgs[(arc <= -1 && arc >= -3) ? (-1 - arc) : 2]));
    }
    void (*fn)(void *) = (take_ownership != 0 && mt->deleter != NULL) ? dlp_release_managed_tensor : NULL;
    rc = dlp_alloc_external_slot(st, dt, numel, is_cuda, is_cuda ? NULL : (void *)(uintptr_t)addr,
                                 is_cuda ? (CUdeviceptr)addr : 0, fn, fn ? (void *)mt : NULL, out_h);
    return ffi_leave(rc);
}

RT_FFI_API int32_t alien_ml_dlpack_plan_run_ptrs(RtFfiState *handle, int64_t plan_id, uint64_t cu_stream,
                                                 int32_t n_in, const RtDlPtrArg *inputs,
                                                 int32_t n_out, const RtDlPtrArg *outputs,
                                                 uint32_t run_flags) {
    if (n_in < 0 || n_in > RT_PLAN_MAX_IO || n_out < 0 || n_out > RT_PLAN_MAX_IO)
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG plan IO count out of range");
    RtState *st = NULL;
    RtCompiledPlan *pl = NULL;
    int32_t rc = dlp_enter_plan(handle, plan_id, false, &st, &pl);
    if (rc != RT_FFI_OK) return rc;
    if (st->is_cuda && st->cu.is_capturing)
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE plan_run_ptrs cannot run during capture"));
    RtDlpackScratch *ds = dlp_ensure_scratch(st);
    if (!ds) return ffi_leave(ffi_fail(RT_FFI_E_OOM, "ERR_OOM DLPack scratch allocation failed"));
    rc = dlp_validate_ptr_args(st, pl, ds, n_in, inputs, n_out, outputs);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    CUstream caller_stream = (CUstream)(uintptr_t)cu_stream;
    bool use_cg = false;
    rc = dlp_apply_plan_policy(st, pl, ds, n_in, run_flags, &use_cg);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (use_cg) {
        bool dirty_zo = rt_plan_has_dirty_zero_once(pl);
        if (dirty_zo && (pl->cg_exec || pl->cg_captured) && !rt_plan_cg_destroy(st, pl))
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED join before dirty ZERO_ONCE reset failed"));
        bool sig_ok = rt_plan_cg_sig_match(st, pl, ds->run_in_ptrs, n_in);
        bool bind_cap = rt_plan_cg_bind_moves(st, pl, ds->run_in_ptrs, n_in) && sig_ok;
        bool fallback = false;
        if (sig_ok && pl->cg_captured && !dirty_zo && rt_plan_ref_handles_live(st, pl) &&
            rt_plan_cg_bind_gate(st, pl, ds->run_in_ptrs, n_in, &bind_cap))
            rc = dlp_cg_replay(st, pl, caller_stream, ds->run_in_ptrs, n_out, outputs, ds->run_out_nbytes,
                               (run_flags & RT_DLPACK_RUN_ASYNC) != 0, &fallback);
        else
            rc = dlp_cg_capture_and_run(st, pl, caller_stream, n_in, inputs, ds->run_in_slots, ds->run_in_ptrs,
                                        n_out, outputs, ds->run_out_nbytes, &fallback);
        if (!fallback) return ffi_leave(rc);
    }
    return ffi_leave(dlp_exec_eager(st, pl, caller_stream, n_in, ds->run_in_ptrs, n_out, outputs,
                                    ds->run_out_nbytes, (run_flags & RT_DLPACK_RUN_ASYNC) != 0));
}

RT_FFI_API int32_t alien_ml_dlpack_plan_stats(RtFfiState *handle, int64_t plan_id, RtDlPlanStats *out) {
    if (out == NULL) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL out");
    RtState *st = NULL;
    RtCompiledPlan *pl = NULL;
    int32_t rc = dlp_enter_plan(handle, plan_id, true, &st, &pl);
    if (rc != RT_FFI_OK) return rc;
    (void)w7dl_fill_plan_stats(W7PL, 0, 0, W7S(out, sizeof(*out)));
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_dlpack_load_ptx(RtFfiState *handle, const char *name,
                                            uint32_t bx, uint32_t by, uint32_t bz, uint32_t smem_bytes,
                                            const char *ptx, uint64_t ptx_len, int32_t *out_kid) {
    if (name == NULL || ptx == NULL || ptx_len == 0 || out_kid == NULL || bx == 0 || by == 0 || bz == 0)
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG bad load_ptx arguments");
    RtState *st = NULL;
    int32_t rc = dlp_enter_live_zero(handle, &st, NULL, out_kid);
    if (rc != RT_FFI_OK) return rc;
    if (!st->is_cuda || !st->cu.loaded) return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_NO_CUDA load_ptx requires CUDA"));
    if (st->cu.is_capturing) return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE cannot load PTX during capture"));
    char ec[64] = {0}, eb[256] = {0};
    int kid = rt_kernel_load(st, true, name, bx, by, bz, 0u, smem_bytes, 0, NULL,
                             (const uint8_t *)ptx, (size_t)ptx_len, ec, eb, sizeof(eb));
    if (kid < 0)
        return ffi_leave(ffi_fail(ffi_gpu_code_status(ec[0] ? ec : "ERR_CUDA"),
                                  "%s %s", ec[0] ? ec : "ERR_CUDA", eb[0] ? eb : "PTX load failed"));
    *out_kid = (int32_t)kid;
    return ffi_leave(RT_FFI_OK);
}

/* -------------------------------------------------------------------------
 * CR11-W5: bounded / reclaimable device pool and patch telemetry (append-only ABI)
 * ------------------------------------------------------------------------- */

static int32_t dlp_pool_op_status(const RtState *st, bool joined) {
    if (st->poisoned) return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED pool trim join failed"));
    return ffi_leave(joined ? RT_FFI_OK : ffi_fail(RT_FFI_E_CUDA, "ERR_DIST_TIMEOUT pool trim stream join failed"));
}

RT_FFI_API int32_t alien_ml_ctx_set_pool_cap_mb(RtFfiState *handle, uint64_t mb) {
    if (mb > RT_CU_POOL_MAX_MB) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG pool cap above %llu MiB",
                                                (unsigned long long)RT_CU_POOL_MAX_MB);
    RtState *st = NULL;
    int32_t rc = dlp_enter_live(handle, &st);
    if (rc != RT_FFI_OK) return rc;
    if (st->is_cuda && st->cu.is_capturing)
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE cannot change the pool cap during capture"));
    return dlp_pool_op_status(st, rt_ctx_set_pool_cap_mb(st, mb));
}

RT_FFI_API int32_t alien_ml_ctx_trim_pool(RtFfiState *handle, uint64_t target_bytes, uint64_t *out_freed_bytes) {
    if (out_freed_bytes) *out_freed_bytes = 0;
    RtState *st = NULL;
    int32_t rc = dlp_enter_live(handle, &st);
    if (rc != RT_FFI_OK) return rc;
    if (st->is_cuda && st->cu.is_capturing)
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE cannot trim the pool during capture"));
    bool joined = true;
    size_t freed = rt_ctx_trim_pool(st, target_bytes > (uint64_t)SIZE_MAX ? SIZE_MAX : (size_t)target_bytes, &joined);
    if (out_freed_bytes) *out_freed_bytes = (uint64_t)freed;
    return dlp_pool_op_status(st, joined);
}

RT_FFI_API int32_t alien_ml_ctx_pool_stats(RtFfiState *handle, RtDlPoolStats *out) {
    if (out == NULL) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL out");
    RtState *st = NULL;
    int32_t rc = ffi_enter_ex(handle, true, false, &st);
    if (rc != RT_FFI_OK) return rc;
    RtCtxPoolStats ps;
    rt_ctx_pool_stats(st, &ps);
    *out = (RtDlPoolStats){ ps.pool_bytes, ps.cap_bytes, ps.entries, ps.trims, ps.trimmed_bytes,
                            ps.evictions, ps.oom_flushes };
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_dlpack_plan_patch_stats(RtFfiState *handle, int64_t plan_id, RtDlPlanPatchStats *out) {
    if (out == NULL) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL out");
    RtState *st = NULL;
    RtCompiledPlan *pl = NULL;
    int32_t rc = dlp_enter_plan(handle, plan_id, true, &st, &pl);
    if (rc != RT_FFI_OK) return rc;
    (void)w7dl_fill_plan_stats(W7PL, 1, pl->cg_patch ? (w7i)pl->cg_patch->node_sets : 0, W7S(out, sizeof(*out)));
    return ffi_leave(RT_FFI_OK);
}
#undef W7SL
#undef W7DS
#undef W7PL
#undef W7S
