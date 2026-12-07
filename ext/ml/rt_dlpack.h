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
 * exactly once when *out_h is freed (or on alien_ml_ffi_destroy). On error mt is never deleted. */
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

/* Loads a PTX kernel directly from memory (no temp blob file) for use in compiled plans
 * (KERNEL_LAUNCH inside PLAN_CREATE_INLINE). Writes the kernel id into *out_kid. */
RT_FFI_API int32_t alien_ml_dlpack_load_ptx(RtFfiState *st, const char *name,
                                            uint32_t bx, uint32_t by, uint32_t bz, uint32_t smem_bytes,
                                            const char *ptx, uint64_t ptx_len, int32_t *out_kid);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_ML_RT_DLPACK_H */
