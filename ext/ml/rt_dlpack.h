#ifndef ALIEN_ML_RT_DLPACK_H
#define ALIEN_ML_RT_DLPACK_H

/* Zero-copy DLPack / raw-CUdeviceptr + caller-stream C ABI for libalien_ml_rt.so.
 *
 * Extends rt_ffi_api.h with in-process zero-copy GPU/CPU tensor wrapping,
 * caller CUDA stream adoption (sharing the caller's CUDA context and stream,
 * e.g. PyTorch's torch.cuda.current_stream()), and zero-ASCII-overhead compiled
 * plan execution directly over caller-owned device or host buffers.
 */

#include "rt_ffi_api.h"

#ifdef __cplusplus
extern "C" {
#endif

#define RT_DLPACK_ABI_VERSION 1u

/* Pass to alien_ml_dlpack_set_stream() to restore the session's private CUDA stream. */
#define RT_DLPACK_STREAM_RESTORE UINT64_MAX

/* Per-argument flags for RtDlPtrArg.flags. */
#define RT_DLPACK_ARG_STATIC 1u /* Caller pointer stays constant across steps (bind zero-copy in CUDA Graph). */

/* Execution flags for alien_ml_dlpack_plan_run_ptrs(). */
#define RT_DLPACK_RUN_ASYNC     1u /* Stream-ordered async replay on cu_stream (skip trailing cuStreamSynchronize). */
#define RT_DLPACK_RUN_NO_CGRAPH 2u /* Force eager execution without CUDA Graph capture/replay. */
#define RT_DLPACK_RUN_CG_PATCH  4u /* Opt the plan into zero-copy CUDA Graph pointer patching (sticky). */

/* Caller-owned contiguous buffer descriptor passed to alien_ml_dlpack_plan_run_ptrs().
 * On CUDA sessions dev_ptr is a CUdeviceptr; on CPU sessions it is (uint64_t)(uintptr_t)host_ptr.
 * A non-empty buffer must be aligned to its element size (as for every pointer this API accepts:
 * wrap_cuda, rebind_cuda and from_dlpack too); a misaligned one fails with RT_FFI_E_INVAL. */
typedef struct {
    uint64_t dev_ptr;
    int64_t numel;
    int32_t dtype;
    uint32_t flags;
} RtDlPtrArg;

/* Diagnostic counters for a compiled plan driven through the zero-copy DLPack API. */
typedef struct {
    int32_t n_ops;
    int32_t cgraph_enable;
    int32_t cg_captured;
    int32_t cg_disabled;
    uint64_t cg_captures;
    uint64_t cg_replays;
    uint64_t cg_in_copies;
    uint64_t cg_in_skipped;
    uint64_t cg_copy_batches;
} RtDlPlanStats;

/* Returns RT_DLPACK_ABI_VERSION of the loaded library. */
RT_FFI_API uint32_t alien_ml_dlpack_abi_version(void);

/* Binds an external CUDA stream (e.g. torch.cuda.current_stream().cuda_stream; 0 = legacy default stream)
 * as the session's active compute stream and rebinds cuBLAS + its workspace to that stream.
 * Pass RT_DLPACK_STREAM_RESTORE to restore the session's original private stream. */
RT_FFI_API int32_t alien_ml_dlpack_set_stream(RtFfiState *st, uint64_t cu_stream);

/* Writes the session's currently active CUstream handle into *out_cu_stream (0 on CPU). */
RT_FFI_API int32_t alien_ml_dlpack_get_stream(RtFfiState *st, uint64_t *out_cu_stream);

/* Wraps a caller-owned contiguous CUDA buffer zero-copy as a runtime tensor handle.
 * The caller owns the underlying allocation and must keep it alive until alien_ml_ffi_free(st, *out_h)
 * (and until any async work submitted on it has completed). Freeing the handle never releases dev_ptr. */
RT_FFI_API int32_t alien_ml_dlpack_wrap_cuda(RtFfiState *st, int32_t dtype, uint64_t dev_ptr, int64_t numel,
                                             uint64_t *out_h);

/* Rebinds an external CUDA handle created by alien_ml_dlpack_wrap_cuda() to a new dev_ptr and numel
 * without allocating a new handle slot. Refuses non-external handles and handles holding a DLPack deleter. */
RT_FFI_API int32_t alien_ml_dlpack_rebind_cuda(RtFfiState *st, uint64_t h, uint64_t dev_ptr, int64_t numel);

/* Imports a contiguous row-major legacy DLPack DLManagedTensor zero-copy as a runtime tensor handle.
 * When take_ownership != 0 and the call returns RT_FFI_OK, the runtime owns mt and calls mt->deleter(mt)
 * exactly once when *out_h is freed (or on alien_ml_ffi_destroy), or never if a CUDA drain fails then.
 * On error mt is never deleted. */
RT_FFI_API int32_t alien_ml_dlpack_from_dlpack(RtFfiState *st, RtDLManagedTensor *mt, int32_t take_ownership,
                                               uint64_t *out_h);

/* Executes compiled plan plan_id directly over caller-owned GPU/CPU buffers on caller stream cu_stream
 * without ASCII serialization, handle churn, or redundant host-device synchronization.
 *
 * On CUDA sessions:
 *   - Steady-state replays run directly on cu_stream (even legacy default stream 0): non-static inputs
 *     are staged with batched D2D copies, cuGraphLaunch executes on cu_stream, and outputs are copied
 *     directly into outputs[j].dev_ptr (skipping any output whose dev_ptr already equals the graph buffer).
 *   - First-run capture synchronizes cu_stream once, records on the session's non-NULL capture stream
 *     (avoiding CUDA's capture-on-stream-0 restriction), runs the first launch, copies outputs, and syncs.
 *   - Static inputs marked RT_DLPACK_ARG_STATIC (non-overlapping with outputs) are bound zero-copy on
 *     the first capture (0 input copies per step).
 */
RT_FFI_API int32_t alien_ml_dlpack_plan_run_ptrs(RtFfiState *st, int64_t plan_id, uint64_t cu_stream,
                                                 int32_t n_in, const RtDlPtrArg *inputs,
                                                 int32_t n_out, const RtDlPtrArg *outputs,
                                                 uint32_t run_flags);

/* Populates *out with CUDA Graph and copy telemetry for compiled plan plan_id. */
RT_FFI_API int32_t alien_ml_dlpack_plan_stats(RtFfiState *st, int64_t plan_id, RtDlPlanStats *out);

/* Idle device-pool telemetry of one context (alien_ml_ctx_pool_stats). */
typedef struct {
    uint64_t pool_bytes;    /* idle bytes cached in the context's device pool */
    uint64_t cap_bytes;     /* idle-byte cap (0 = unbounded) */
    uint64_t entries;       /* idle cached blocks */
    uint64_t trims;         /* trim passes run (cap, explicit trims) */
    uint64_t trimmed_bytes; /* bytes returned to the driver by trims and out-of-memory flushes */
    uint64_t evictions;     /* blocks returned to the driver */
    uint64_t oom_flushes;   /* whole-pool flushes before an out-of-memory allocation retry */
} RtDlPoolStats;

/* Zero-copy CUDA Graph pointer patching telemetry of one compiled plan. */
typedef struct {
    int32_t patch_enable;     /* patching opted in for the plan */
    int32_t patch_live;       /* the live graph carries a patch table */
    int32_t patch_inputs;     /* inputs read in place when the caller pointer is eligible */
    int32_t patch_outputs;    /* outputs written in place when the caller pointer is eligible */
    uint64_t hits;            /* buffers served without a staging copy */
    uint64_t fallbacks;       /* buffers still staged on a patch-enabled plan */
    uint64_t d2d_bytes_saved; /* staging copy bytes avoided */
    uint64_t node_sets;       /* graph node parameter updates issued */
    uint64_t released_bytes;  /* staging buffer bytes released after the first patched launch */
} RtDlPlanPatchStats;

/* Caps the context's idle device pool at mb MiB (0 = unbounded) and trims it to the cap at once.
 * Freed blocks above the cap go back to the driver after every stream drained (never mid-capture). */
RT_FFI_API int32_t alien_ml_ctx_set_pool_cap_mb(RtFfiState *st, uint64_t mb);

/* Returns idle pooled device blocks to the driver until at most target_bytes stay cached
 * (0 releases every idle block). *out_freed_bytes (optional) receives the bytes released. */
RT_FFI_API int32_t alien_ml_ctx_trim_pool(RtFfiState *st, uint64_t target_bytes, uint64_t *out_freed_bytes);

/* Populates *out with the context's idle device-pool counters. */
RT_FFI_API int32_t alien_ml_ctx_pool_stats(RtFfiState *st, RtDlPoolStats *out);

/* Populates *out with zero-copy pointer patching counters for compiled plan plan_id. */
RT_FFI_API int32_t alien_ml_dlpack_plan_patch_stats(RtFfiState *st, int64_t plan_id, RtDlPlanPatchStats *out);

/* Loads a PTX kernel directly from memory (no temp blob file) for use in compiled plans
 * (KERNEL_LAUNCH inside PLAN_CREATE_INLINE). smem_bytes specifies dynamic shared memory opt-in bytes
 * to pre-configure before CUDA Graph capture (0 = no dynamic opt-in). Writes the kernel id into *out_kid. */
RT_FFI_API int32_t alien_ml_dlpack_load_ptx(RtFfiState *st, const char *name,
                                            uint32_t bx, uint32_t by, uint32_t bz, uint32_t smem_bytes,
                                            const char *ptx, uint64_t ptx_len, int32_t *out_kid);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_ML_RT_DLPACK_H */
