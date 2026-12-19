#ifndef ALIEN_ML_RT_FFI_API_H
#define ALIEN_ML_RT_FFI_API_H

/* In-process C ABI for the Alien-ML runtime (libalien_ml_rt.so, built from ext/ml/alien_ml_rt_lib.c).
 *
 * The library compiles the exact daemon translation unit (ext/ml/alien_ml_rt.c with ALIEN_ML_RT_LIBRARY
 * defined, which only drops main()), so every call below runs the same RtState, handle_line dispatcher,
 * BATCH_INLINE / PLAN_RUN executors, rt_op_* kernels and thread pool as the alien-ml-rt daemon, with no
 * AF_UNIX socket, no SHM ring and no second process.
 *
 * Callers:
 *   - Alien programs through `(extern-c ...)` (lib/ml/runtime_ffi.aln, linked with
 *     `--link-exe <bin> --link-lib alien_ml_rt --link-dir <dir>`).
 *   - Python / PyTorch through ctypes: alien_ml_ffi_upload from a compact CPU buffer, and zero-copy export
 *     of a runtime tensor through alien_ml_ffi_dlpack_export (a legacy DLPack DLManagedTensor, wrapped in
 *     a "dltensor" PyCapsule for torch.utils.dlpack.from_dlpack) or alien_ml_ffi_tensor_view.
 *     alien_ml_ffi_upload reads numel * elem_bytes contiguous bytes from src, so a torch tensor must be
 *     passed as t.detach().cpu().contiguous() (keep that tensor alive across the call): data_ptr() of a
 *     view such as t.T, t[:, ::2] or t.expand(...) addresses strided storage that a flat read would
 *     misread or overrun. Wrap an exported descriptor with PyCapsule_New(mt, "dltensor", destructor)
 *     where the destructor calls mt->deleter(mt) while the capsule is still named "dltensor" (no consumer
 *     took it), so a capsule that is never consumed does not keep its buffer alive forever. In ctypes, keep
 *     the CFUNCTYPE destructor object alive (a module-level global, never a local) for longer than every
 *     capsule that may still be unconsumed: a capsule destroyed after that object is collected calls freed
 *     trampoline memory.
 *
 * Exported symbols use the alien_ml_ffi_ prefix: the Alien compiler reserves the rt_ C namespace for its
 * own runtime, so `(extern-c ...)` may not name rt_* symbols.
 *
 * Contract:
 *   - One live runtime per process (the runtime keeps process-wide registries: ANN indexes, dynamic
 *     embedding tables, NCCL groups, batch scratch). alien_ml_ffi_create fails with RT_FFI_E_BUSY while one is
 *     live; create again after alien_ml_ffi_destroy.
 *   - The RtFfiState * handle is an opaque token, never a pointer to dereference. Tokens are never reused,
 *     so every call through a destroyed handle fails with RT_FFI_E_CLOSED and can neither drive nor
 *     destroy a later session. Session ids and handle tokens stay below 2^60, so a client can hold both in
 *     a 61-bit integer (an Alien fixnum): ids stop at 2^59 - 1, after which alien_ml_ffi_create fails with
 *     RT_FFI_E_INIT.
 *   - Every entry point is serialized by one process-wide mutex, so any thread may call any function.
 *     The runtime's own worker pool still parallelizes each kernel. A CUDA session's context is bound on
 *     the calling thread for the duration of each call, and the thread's previous binding is restored
 *     whenever the driver can report it (cuCtxGetCurrent): by every call, by alien_ml_ffi_create (also
 *     when it fails after binding) and by alien_ml_ffi_destroy (also when that binding was the session's
 *     own primary context, while the driver reports that the host still keeps it active; otherwise NULL is
 *     left bound). When destroy cannot bind the session context at all (driver deinitialized, device lost),
 *     it leaves the session's device state to the driver rather than tearing it down in the caller's
 *     context. alien_ml_ffi_stats touches no driver state.
 *     Buffers a caller passes in (outputs, scratch) belong to that call: concurrent callers sharing one
 *     session must not share them (alien_ml_ffi_scratch_cas gates reusable scratch without blocking).
 *   - fork(): a child inherits none of the runtime's worker threads, so it abandons the inherited runtime:
 *     every call with that handle returns RT_FFI_E_CLOSED (nothing of it is freed or unlinked; its session
 *     directory still belongs to the parent) and the child may create its own runtime, except when another
 *     thread held the runtime at fork() time, inside a call or across its own concurrent fork()
 *     (alien_ml_ffi_create then fails with RT_FFI_E_INIT there). The parent is unaffected, whichever threads
 *     fork() and however many fork() at once.
 *   - dlclose() the library only after alien_ml_ffi_destroy (which already restores the SIGBUS disposition the
 *     mmap-table guard replaced). Unloading restores it too, also with a session left live, unless a call
 *     is still running on another thread.
 *   - Return codes are RT_FFI_OK (0) or a negative RT_FFI_E_*; alien_ml_ffi_last_error() then returns this
 *     thread's message (for daemon-reported failures, "<ERR_CODE> <message>" exactly as on the wire).
 *   - alien_ml_ffi_rpc speaks the frozen V1 ASCII line protocol and reports protocol errors as "ERR ..." text
 *     with status RT_FFI_OK, byte-for-byte as the SHM daemon would answer the same line.
 *   - Pointers from alien_ml_ffi_tensor_ptr / alien_ml_ffi_tensor_view alias runtime memory: they stay valid
 *     until the handle is freed (FREE, EPOCH_POP, donation to BATCH/PLAN_RUN), the session is destroyed,
 *     or a SHUTDOWN is processed. Using them afterwards is a caller bug (as with torch.from_blob). They
 *     must be treated as read-only unless the caller owns the handle; use alien_ml_ffi_write to update a
 *     tensor in place. Reads through a pointer into an mmap-backed table (TBE_MMAP_OPEN) are the caller's
 *     own, including passing one as the src of alien_ml_ffi_upload* or alien_ml_ffi_write: after the
 *     table's backing file shrinks they raise SIGBUS in the caller.
 *   - A DLPack export (alien_ml_ffi_dlpack_export) owns a reference to the tensor's buffer: while the
 *     handle lives, the runtime and the consumer share the memory (writes on either side are visible to
 *     the other). When the handle dies by any route (FREE, EPOCH_POP, donation to BATCH/PLAN_RUN,
 *     SHUTDOWN plus destroy, destroy), the buffer is detached instead of recycled: the runtime never
 *     touches it again, never hands it to another tensor, and the last deleter releases it, on any thread,
 *     even after alien_ml_ffi_destroy. Once a deleter pointer has escaped, the library pins itself in
 *     memory (RTLD_NODELETE) so a deleter called after dlclose still has code to run. Legacy DLPack carries
 *     no stream: the runtime's work on a CUDA tensor is complete when it is exported, but a consumer that
 *     uses the buffer on a stream of its own (a PyTorch side stream) must synchronize that stream before
 *     the deleter runs, since the last deleter can hand the block back to the runtime's device pool.
 *   - The library's own copies of mmap-backed tables (alien_ml_ffi_download*, alien_ml_ffi_write) run under
 *     the runtime's SIGBUS guard: a truncated backing file (or, for a write, a full disk) makes them return
 *     RT_FFI_E_RPC with "ERR_IO ..." as the wire DOWNLOAD reports it, instead of killing the process. The
 *     runtime installs its SIGBUS handler with SA_SIGINFO on the first guarded access, chains faults it did
 *     not arm to the previously installed handler with the original siginfo_t and ucontext_t, and restores
 *     that handler in alien_ml_ffi_destroy (when ours is still the current one), so no handler points into
 *     an unloaded library.
 */

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#if defined(__GNUC__) || defined(__clang__)
#define RT_FFI_API __attribute__((visibility("default")))
#else
#define RT_FFI_API
#endif

#define RT_FFI_ABI_VERSION 1u

/* Status codes. */
#define RT_FFI_OK 0
#define RT_FFI_SHUTDOWN 1           /* alien_ml_ffi_rpc: SHUTDOWN acknowledged; the session accepts no more calls */
#define RT_FFI_E_INVAL (-1)         /* NULL/out-of-range argument or malformed request */
#define RT_FFI_E_BUSY (-2)          /* another runtime is live in this process */
#define RT_FFI_E_CLOSED (-3)        /* handle is not the live runtime, or SHUTDOWN was processed */
#define RT_FFI_E_OVERFLOW (-4)      /* response or tensor does not fit the caller's buffer */
#define RT_FFI_E_RPC (-5)           /* the runtime answered ERR; alien_ml_ffi_last_error() holds code + message */
#define RT_FFI_E_OOM (-6)           /* allocation failed */
#define RT_FFI_E_STALE (-7)         /* stale or unknown tensor handle */
#define RT_FFI_E_DTYPE (-8)         /* dtype mismatch or unknown dtype code */
#define RT_FFI_E_UNSUPPORTED (-9)   /* not available in-process (SHM_* verbs) or on this backend */
#define RT_FFI_E_POISONED (-10)     /* a CUDA failure poisoned the session; only destroy is useful */
#define RT_FFI_E_CUDA (-11)         /* CUDA copy failed */
#define RT_FFI_E_INIT (-12)         /* backend, cache dir or session dir initialization failed */

/* Dtype codes (identical to the daemon's RtDtype and the SHM binary upload codes). */
#define RT_FFI_F32 0
#define RT_FFI_F64 1
#define RT_FFI_I32 2
#define RT_FFI_U32 3
#define RT_FFI_I64 4
#define RT_FFI_U64 5
#define RT_FFI_BOOL 6
#define RT_FFI_F16 7
#define RT_FFI_BF16 8
#define RT_FFI_U8 9

/* DLPack device types used in RtFfiTensorView.device_type and RtDLDevice. */
#define RT_FFI_DEVICE_CPU 1
#define RT_FFI_DEVICE_CUDA 2

/* Opaque runtime session token (it names the daemon's RtState but is never a pointer to it). */
typedef struct RtFfiState RtFfiState;

/* Validated description of one live tensor. data is the host pointer for CPU tensors (NULL on CUDA);
 * dev_ptr is the CUdeviceptr for CUDA tensors (0 on CPU). */
typedef struct {
    const void *data;
    uint64_t dev_ptr;
    uint64_t handle;
    int64_t numel;
    uint64_t nbytes;
    int32_t dtype;
    int32_t elem_bytes;
    int32_t device_type;
    int32_t device_id;
    int32_t read_only; /* 1 for read-only file mappings (TBE_MMAP_OPEN) */
    int32_t reserved;
} RtFfiTensorView;

/* Binary-compatible with the unversioned (legacy) DLPack structs DLDevice, DLDataType, DLTensor and
 * DLManagedTensor accepted by torch.utils.dlpack.from_dlpack, numpy.from_dlpack and cupy. */
typedef struct {
    int32_t device_type;
    int32_t device_id;
} RtDLDevice;

typedef struct {
    uint8_t code; /* 0 int, 1 uint, 2 float, 4 bfloat, 6 bool */
    uint8_t bits;
    uint16_t lanes;
} RtDLDataType;

typedef struct {
    void *data;
    RtDLDevice device;
    int32_t ndim;
    RtDLDataType dtype;
    int64_t *shape;
    int64_t *strides; /* NULL: compact row-major */
    uint64_t byte_offset;
} RtDLTensor;

typedef struct RtDLManagedTensor {
    RtDLTensor dl_tensor;
    void *manager_ctx;
    void (*deleter)(struct RtDLManagedTensor *self);
} RtDLManagedTensor;

/* Returns RT_FFI_ABI_VERSION of the loaded library. */
RT_FFI_API uint32_t alien_ml_ffi_abi_version(void);

/* Returns this thread's last error message ("" when none); valid until this thread's next call. */
RT_FFI_API const char *alien_ml_ffi_last_error(void);

/* Returns the unique id of st while it is the live runtime, else 0. Ids are never reused, and neither are
 * handles, so a client that saved either at create time detects a destroyed session. */
RT_FFI_API uint64_t alien_ml_ffi_session_id(RtFfiState *st);

/* Creates the in-process runtime. backend: "cpu", "cuda", "vulkan" or "auto" (NULL = "auto"). threads caps the
 * kernel worker pool (<= 0 keeps the daemon default: min(ALIEN_ML_THREADS or 8, CPU budget)). Returns NULL
 * on failure (RT_FFI_E_BUSY / RT_FFI_E_INVAL / RT_FFI_E_INIT in alien_ml_ffi_last_error()). */
RT_FFI_API RtFfiState *alien_ml_ffi_create(const char *backend, int32_t threads);

/* Frees every live tensor, blob, plan, kernel and pool thread (the daemon's rt_cleanup_all), removes
 * the session directory, and releases the process-wide runtime slot. Returns RT_FFI_OK, or
 * RT_FFI_E_CLOSED when st is not the live runtime. */
RT_FFI_API int32_t alien_ml_ffi_destroy(RtFfiState *st);

/* Executes one V1 request line ("V1 <req_id> <VERB> ...", one optional trailing LF) in-process and
 * writes the exact response line (with its LF) to out[0..*out_len). Accepts every daemon verb, including
 * BATCH_INLINE, PLAN_CREATE_INLINE, PLAN_RUN, BLOB_ALLOC/UPLOAD/DOWNLOAD, KERNEL_*, except the SHM_*
 * transport verbs (SHM_INIT, SHM_ENTER, SHM_DETACH and any other SHM_* name, however the request id is
 * spelled), which are answered with ERR_UNSUPPORTED. Returns RT_FFI_OK,
 * RT_FFI_SHUTDOWN after SHUTDOWN, RT_FFI_E_OVERFLOW when the response (or a framing error line) exceeds
 * out_cap (out then holds the truncated line, an ERR_INTERNAL line when it fits, as the SHM daemon
 * reports), or RT_FFI_E_INVAL / RT_FFI_E_CLOSED. Caller memory is written only after the session is
 * validated. */
RT_FFI_API int32_t alien_ml_ffi_rpc(RtFfiState *st, const char *cmd, uint64_t cmd_len, char *out, uint64_t out_cap,
                              uint64_t *out_len);

/* Allocates a tensor of numel elements of dtype and copies numel * elem_bytes bytes from src (one memcpy,
 * or one HtoD copy on CUDA). src must address that many compact, row-major bytes (for a torch tensor,
 * the data_ptr() of t.contiguous(), never of a strided view); it may be NULL only when numel == 0.
 * Writes the new handle to *out_h. */
RT_FFI_API int32_t alien_ml_ffi_upload(RtFfiState *st, int32_t dtype, const void *src, int64_t numel, uint64_t *out_h);
RT_FFI_API int32_t alien_ml_ffi_upload_f32(RtFfiState *st, const float *src, int64_t numel, uint64_t *out_h);
/* Uploads numel doubles narrowed to an f32 tensor (round-to-nearest-even, as (float)x). */
RT_FFI_API int32_t alien_ml_ffi_upload_f32_from_f64(RtFfiState *st, const double *src, int64_t numel, uint64_t *out_h);

/* Overwrites an existing tensor in place; nbytes must equal the tensor's byte size exactly. */
RT_FFI_API int32_t alien_ml_ffi_write(RtFfiState *st, uint64_t h, const void *src, uint64_t nbytes);

/* Copies a tensor's bytes to dst (dst_cap bytes available) and writes its byte size to *out_nbytes.
 * Returns RT_FFI_E_OVERFLOW (with *out_nbytes set) when dst_cap is too small: *out_nbytes is then the
 * size required, not the number of bytes written, so a caller must never read more than dst_cap. */
RT_FFI_API int32_t alien_ml_ffi_download(RtFfiState *st, uint64_t h, void *dst, uint64_t dst_cap, uint64_t *out_nbytes);
/* Typed f32 download: the tensor must be f32 and dst must hold dst_numel floats. */
RT_FFI_API int32_t alien_ml_ffi_download_f32(RtFfiState *st, uint64_t h, float *dst, int64_t dst_numel,
                                       int64_t *out_numel);
/* Downloads an f32 tensor widened to doubles (exact). */
RT_FFI_API int32_t alien_ml_ffi_download_f32_as_f64(RtFfiState *st, uint64_t h, double *dst, int64_t dst_numel,
                                              int64_t *out_numel);

/* Fills *out with a validated, generation-checked view of tensor h (no copy). */
RT_FFI_API int32_t alien_ml_ffi_tensor_view(RtFfiState *st, uint64_t h, RtFfiTensorView *out);
/* Returns the read-only host pointer of CPU tensor h (NULL on error, including CUDA tensors) and
 * optionally its dtype and numel. A zero-element tensor yields a non-NULL pointer. */
RT_FFI_API const void *alien_ml_ffi_tensor_ptr(RtFfiState *st, uint64_t h, int32_t *out_dtype, int64_t *out_numel);

/* Exports tensor h zero-copy as a legacy DLPack DLManagedTensor of the given shape (ndim 0..8;
 * the product of shape must equal numel, and every compact row-major byte stride, computed with max(dim, 1) as
 * PyTorch and NumPy do, must fit in int64_t, which only a shape with a zero dimension can violate; NULL shape
 * with ndim == 1 means [numel], ndim == 0 is a scalar with dl_tensor.shape == NULL; strides are NULL, i.e.
 * compact row-major). Read-only mappings are refused (RT_FFI_E_UNSUPPORTED): the legacy struct cannot carry
 * a read-only flag. The descriptor holds a reference to the buffer (see the contract above): it outlives
 * FREE, EPOCH_POP, donation and destroy. The consumer calls deleter exactly once, from any thread, at any
 * time (also after alien_ml_ffi_destroy); the last deleter of a detached buffer frees it. */
RT_FFI_API int32_t alien_ml_ffi_dlpack_export(RtFfiState *st, uint64_t h, int32_t ndim, const int64_t *shape,
                                        RtDLManagedTensor **out);

/* Process-wide DLPack accounting, valid with or without a live session: descriptors whose deleter has not
 * run, and detached buffers (their handle is gone, only exports keep them) with their bytes. Any pointer
 * may be NULL. Always returns RT_FFI_OK. */
RT_FFI_API int32_t alien_ml_ffi_dlpack_stats(int64_t *live_exports, int64_t *detached_buffers, int64_t *detached_bytes);

/* Sequentially consistent compare-and-swap on a caller-owned, 4-byte aligned word: stores desired when
 * *word == expected, and returns the value seen before the call (UINT32_MAX for a NULL word). Clients
 * without native atomics (the Alien runtime_ffi client) use it to give one call at a time a session's
 * reusable scratch buffers without blocking; any other concurrent call uses private buffers. */
RT_FFI_API uint32_t alien_ml_ffi_scratch_cas(uint32_t *word, uint32_t expected, uint32_t desired);

/* Frees tensor h (the FREE verb). */
RT_FFI_API int32_t alien_ml_ffi_free(RtFfiState *st, uint64_t h);

/* Reads live accounting: active tensor handles, live tensor bytes, live blobs. Any pointer may be NULL. */
RT_FFI_API int32_t alien_ml_ffi_stats(RtFfiState *st, int64_t *active_handles, int64_t *active_bytes,
                                int64_t *active_blobs);

/* Runs compiled plan plan_id (PLAN_RUN) on n_in input handles, donating n_donate handles, and writes up to
 * out_cap output handles to outputs with their count in *n_out. When the plan has more outputs than out_cap
 * it returns RT_FFI_E_OVERFLOW with the required count in *n_out WITHOUT running (nothing is allocated
 * and no donated input is consumed). */
RT_FFI_API int32_t alien_ml_ffi_plan_run(RtFfiState *st, int64_t plan_id, const uint64_t *inputs, int32_t n_in,
                                   const uint64_t *donate, int32_t n_donate, uint64_t *outputs, int32_t out_cap,
                                   int32_t *n_out);

/* Handle slots of alien_ml_ffi_paged_attn_step's hs[] argument. */
#define RT_FFI_PA_Q 0
#define RT_FFI_PA_K_POOL 1
#define RT_FFI_PA_V_POOL 2
#define RT_FFI_PA_BLOCK_TABLE 3
#define RT_FFI_PA_Q_LENS 4
#define RT_FFI_PA_SEQ_LENS 5
#define RT_FFI_PA_K_NEW 6
#define RT_FFI_PA_V_NEW 7
#define RT_FFI_PA_SLOT_MAP 8
#define RT_FFI_PA_NHANDLES 9

/* One paged-attention decode step: when num_new_tokens > 0, first appends K/V rows hs[K_NEW]/hs[V_NEW]
 * at hs[SLOT_MAP] into the pools (KV_POOL_APPLY with no CoW copies), then runs PAGED_ATTN with
 * (batch, n_heads, n_kv_heads, max_blocks, causal, scale) and writes the output handle to *out_h. */
RT_FFI_API int32_t alien_ml_ffi_paged_attn_step(RtFfiState *st, const uint64_t *hs, int64_t num_new_tokens,
                                          int64_t batch, int64_t n_heads, int64_t n_kv_heads, int64_t max_blocks,
                                          int32_t causal, double scale, uint64_t *out_h);

/* Quantized GEMM step C = A @ dequant(QW, S)^T (QGEMM), including weight-only "fp8". */
RT_FFI_API int32_t alien_ml_ffi_qgemm_step(RtFfiState *st, const char *mode, uint64_t a, uint64_t qw, uint64_t s,
                                     int64_t m, int64_t n, int64_t k, uint64_t *out_h);

/* -------------------------------------------------------------------------
 * Unified In-Process Zero-IPC GPU / CUDA Graph / Multi-IO / EXT_MULTI API
 * ------------------------------------------------------------------------- */

/* Maximum simultaneous per-context in-process sessions created via alien_ml_ffi_gpu_create. */
#define RT_FFI_MAX_CONTEXTS 64
/* Maximum tensors per alien_ml_ffi_{upload,download}_multi* call. */
/* Batched upload/download capacity; keep in sync with RT_PLAN_MAX_IO. */
#define RT_FFI_MULTI_MAX 4096

/* Creates an independent per-context in-process runtime (up to RT_FFI_MAX_CONTEXTS live at once).
 * backend: "cuda", "cpu", "vulkan", or "auto" (NULL = "auto").
 * device_id: CUDA device ordinal (>= 0 binds explicitly; < 0 uses ALIEN_ML_DEVICE_ID or 0).
 * threads: CPU worker pool cap (<= 0 keeps the default).
 * Destroy with alien_ml_ffi_destroy(). */
RT_FFI_API RtFfiState *alien_ml_ffi_gpu_create(const char *backend, int32_t device_id, int32_t threads);

/* Returns 1 if CUDA is active on st, 0 if non-CUDA, or negative RT_FFI_E_* if st is invalid/closed. */
RT_FFI_API int32_t alien_ml_ffi_gpu_is_cuda(RtFfiState *st);

/* Zero-IPC raw command dispatcher: accepts either a full "V1 <id> <VERB> ..." line or a bare
 * "<VERB> ..." command (auto-framed as "V1 1 ..."), runs on st's RtState, and writes the response
 * line into resp_buf[0..resp_cap) (NUL-terminated when space permits).
 * Returns >= 0 (byte length written) on OK or SHUTDOWN, or negative RT_FFI_E_* on error. */
RT_FFI_API int64_t alien_ml_ffi_exec_cmd(RtFfiState *st, const char *cmd, uint64_t cmd_len, char *resp_buf,
                                         uint64_t resp_cap);

/* Direct zero-string stream synchronization on CUDA (drains all streams; no-op OK on CPU). */
RT_FFI_API int32_t alien_ml_ffi_cuda_sync(RtFfiState *st);

/* Direct zero-string CUDA Graph lifecycle: begin capture, end capture (returning graph_id),
 * ultra-low-latency async launch (1 replay, no sync, no event overhead), configurable launch,
 * and free. */
RT_FFI_API int32_t alien_ml_ffi_cgraph_begin(RtFfiState *st);
RT_FFI_API int32_t alien_ml_ffi_cgraph_end(RtFfiState *st, int32_t *out_graph_id);
RT_FFI_API int32_t alien_ml_ffi_cgraph_launch_fast(RtFfiState *st, int32_t graph_id);
RT_FFI_API int32_t alien_ml_ffi_cgraph_launch_ex(RtFfiState *st, int32_t graph_id, int32_t do_sync, int32_t repeat);
RT_FFI_API int32_t alien_ml_ffi_cgraph_free(RtFfiState *st, int32_t graph_id);

/* Zero-IPC direct in-place upload into an existing GPU or CPU tensor slot (nbytes must match slot size). */
RT_FFI_API int32_t alien_ml_ffi_upload_direct(RtFfiState *st, uint64_t handle, const void *host_ptr, uint64_t nbytes);

/* Non-blocking stream-ordered H2D/D2H transfers on the session's default single compute stream (no trailing sync).
 * Host-buffer contract: for true non-blocking DMA, host_ptr / dst must span page-locked (pinned) CUDA host
 * memory (e.g. from alien_ml_ffi_pinned_alloc); pageable buffers are memory-safe but CUDA may stage or
 * synchronize them. Caller must keep upload host_ptr live and unmodified, and must not read or write
 * download dst, until alien_ml_ffi_cuda_sync() completes. Rejected while CUDA Graph capture, user/aux streams,
 * or an adopted DLPack stream is active. Falls back to synchronous host-ordered copies on CPU or without async symbols. */
RT_FFI_API int32_t alien_ml_ffi_upload_async(RtFfiState *st, uint64_t handle, const void *host_ptr, uint64_t nbytes);
RT_FFI_API int32_t alien_ml_ffi_download_async(RtFfiState *st, uint64_t handle, void *dst, uint64_t dst_cap,
                                               uint64_t *out_nbytes);

/* Batched multi-tensor allocate + upload in one lock and one CUDA context bind.
 * On any error, all handles allocated in this call are rolled back (0 leaks). */
RT_FFI_API int32_t alien_ml_ffi_upload_multi(RtFfiState *st, int32_t count, const int32_t *dtypes,
                                             const void *const *ptrs, const int64_t *numels, uint64_t *out_handles);

/* Batched multi-tensor in-place upload into existing slots in one lock and one CUDA context bind.
 * All handles, sizes, and capture constraints are validated before any transfer begins. */
RT_FFI_API int32_t alien_ml_ffi_upload_multi_into(RtFfiState *st, int32_t count, const uint64_t *handles,
                                                  const void *const *ptrs, const uint64_t *nbytes);

/* Batched multi-tensor download in one lock, one CUDA stream sync, and N transfers.
 * Validates all handles and capacities before copying; writes required sizes to out_nbytes when non-NULL. */
RT_FFI_API int32_t alien_ml_ffi_download_multi(RtFfiState *st, int32_t count, const uint64_t *handles,
                                               void *const *dsts, const uint64_t *caps, uint64_t *out_nbytes);

/* Zero-IPC batched extension command dispatch (';'-separated GPU/extension verbs, up to 4096 ops).
 * Writes the executed op count to *out_count when non-NULL. */
RT_FFI_API int32_t alien_ml_ffi_ext_multi(RtFfiState *st, const char *cmds, uint64_t cmds_len, int32_t *out_count);

/* -------------------------------------------------------------------------
 * Zero-RPC In-Process Compiled Plan, Repeat Replay & Pinned Sync I/O
 * ------------------------------------------------------------------------- */

/* Flags for alien_ml_ffi_plan_run_handles / alien_ml_ffi_plan_run_repeat / alien_ml_ffi_plan_sync_io. */
#define RT_FFI_PLAN_ASYNC 1u      /* skip trailing stream sync on CUDA Graph replay */
#define RT_FFI_PLAN_CG_PATCH 2u   /* enable zero-copy CUDA Graph pointer patching on this plan (sticky; respects ALIEN_ML_PLAN_CGRAPH=0) */
#define RT_FFI_PLAN_REUSE_OUTS 4u /* write outputs into caller-provided out_handles[0..n_out-1] (0 alloc/free) */
#define RT_FFI_PLAN_FLAGS_MASK (RT_FFI_PLAN_ASYNC | RT_FFI_PLAN_CG_PATCH | RT_FFI_PLAN_REUSE_OUTS)

/* Executes compiled plan plan_id directly in C with zero ASCII formatting/parsing and zero pipe IPC.
 * With RT_FFI_PLAN_REUSE_OUTS, writes outputs directly into pre-allocated out_handles[0..n_out-1]. */
RT_FFI_API int32_t alien_ml_ffi_plan_run_handles(RtFfiState *st, int32_t plan_id, const int64_t *in_handles,
                                                 int32_t n_in, int64_t *out_handles, int32_t max_out, int32_t *out_n,
                                                 uint32_t flags);

/* Executes compiled plan plan_id n_steps times asynchronously on GPU (using in_handles_table[step * n_in]
 * when per_step_inputs != 0, or in_handles_table[0..n_in-1] on every step when 0) and synchronizes ONCE at
 * the end (unless RT_FFI_PLAN_ASYNC is set). Writes the final step's output handles to out_handles.
 * On any error (including a failure on step k > 0 or the final sync), if RT_FFI_PLAN_REUSE_OUTS was not
 * set by the caller, the stream is synchronized, any outputs allocated by step 0 are freed,
 * out_handles[0..n_out-1] are zeroed, and *out_n is set to 0 (0 leaked handles). */
RT_FFI_API int32_t alien_ml_ffi_plan_run_repeat(RtFfiState *st, int32_t plan_id, int32_t n_steps,
                                                const int64_t *in_handles_table, int32_t n_in, int32_t per_step_inputs,
                                                int64_t *out_handles, int32_t max_out, int32_t *out_n, uint32_t flags);

/* Allocates page-locked host memory via cuMemHostAlloc on CUDA (failing closed with RT_FFI_E_OOM /
 * RT_FFI_E_UNSUPPORTED / RT_FFI_E_CUDA if unavailable, capturing, or allocation fails) or 64-byte aligned
 * host memory on CPU. */
RT_FFI_API int32_t alien_ml_ffi_pinned_alloc(RtFfiState *st, uint64_t nbytes, void **out_ptr);

/* Frees a host buffer returned by alien_ml_ffi_pinned_alloc(). */
RT_FFI_API int32_t alien_ml_ffi_pinned_free(RtFfiState *st, void *ptr);

/* Single-call synchronous pinned-I/O E2E execution: async H2D inputs -> direct compiled plan launch ->
 * async D2H outputs -> single stream sync (unless RT_FFI_PLAN_ASYNC is set). */
RT_FFI_API int32_t alien_ml_ffi_plan_sync_io(RtFfiState *st, int32_t plan_id, const int64_t *in_handles,
                                             const void *const *in_host_ptrs, const uint64_t *in_nbytes, int32_t n_in,
                                             int64_t *out_handles, void *const *out_host_ptrs, const uint64_t *out_caps,
                                             uint64_t *out_nbytes, int32_t max_out, int32_t *out_n, uint32_t flags);

#define RT_FFI_DW_AGAIN 2
#define RT_FFI_DW_EOF 3
#define RT_FFI_DW_TARGETS 6

typedef struct {
    uint64_t batch_size, d_dense, n_tables, n_uhm_seqs, uhm_max_len, n_task_labels;
    uint64_t backend, repeat, sparse_offset_dtype;
    uint64_t max_sparse_ids, max_uhm_ids, max_frame_bytes, hash_seed;
} RtFfiDwConfig;

typedef struct {
    uint64_t sequence, sparse_ids;
} RtFfiDwBatch;

/* Open and start one regular-file ALDW stream per session. Backends: 0 uses
 * the session's backend; 1 (CPU) and 2 (CUDA) must match it. The file must stay
 * immutable through close; config and arrays are copied during this call.
 * normalization holds d_dense means followed by d_dense inverse stddevs. */
RT_FFI_API int32_t alien_ml_ffi_dw_open(RtFfiState *handle, const char *path, const RtFfiDwConfig *config,
                                       const uint64_t *table_rows, uint64_t table_count,
                                       const double *normalization, uint64_t normalization_count, uint64_t *out_stream);
/* Poll and copy into six existing, distinct session tensors, in order: BF16
 * dense, i32/i64 CSR offsets, i64 sparse IDs, i64 padded history, f32 labels,
 * f32 weights. Zero is allowed only for a column with zero configured capacity.
 * Targets must hold the configured maximum; only the actual prefix is written
 * (batch.sparse_ids gives the sparse-ID length). CUDA copies run on the session
 * compute stream; order any external use after that stream, as for other ops.
 * AGAIN and EOF do not modify targets or *out. Validation errors do not consume
 * a batch. A copy failure can consume a batch and partially write targets. */
RT_FFI_API int32_t alien_ml_ffi_dw_next_batch(RtFfiState *handle, uint64_t stream, const uint64_t *targets,
                                             uint64_t target_count, RtFfiDwBatch *out);
/* Stop and drain before returning. Destroy also closes the session's stream.
 * An unbindable CUDA context or an unreleased CUDA lease leaves it live for
 * retry; a CUDA drain failure retires the stream but reports a CUDA error. */
RT_FFI_API int32_t alien_ml_ffi_dw_close(RtFfiState *handle, uint64_t stream);

#ifndef ALIEN_ML_RT_FFI_SHAMPOO_DECLS
#define ALIEN_ML_RT_FFI_SHAMPOO_DECLS

#ifdef __cplusplus
extern "C" {
#endif

/* Shampoo grafting modes (match rt_shampoo_graft_t). */
#define RT_FFI_SHAMPOO_GRAFT_ADAM    0u
#define RT_FFI_SHAMPOO_GRAFT_RMSPROP 1u

/* Shampoo block and root iteration limits (match rt_cuda_shampoo.h). */
#define RT_FFI_SHAMPOO_DEFAULT_BLOCK  128u
#define RT_FFI_SHAMPOO_MAX_BLOCK      1024u
#define RT_FFI_SHAMPOO_MAX_ITERATIONS 64u

/* AdamClippy V3 flags (0 = elementwise clipping, 1 = tensorwise relative clipping). */
#define RT_FFI_ADAM_CLIPPY_FLAG_NONE       0u
#define RT_FFI_ADAM_CLIPPY_FLAG_TENSORWISE (1u << 0)

/* AdamClippy step options (fixed 40-byte ABI, field-aligned with rt_adam_clippy_options_t).
 * Supports 0 <= beta1 < 1 and 0 <= beta2 <= 1 (beta2 == 1.0 uses cumulative v = v + g*g, bc2 = 1.0). */
typedef struct {
    float lr;
    float beta1;
    float beta2;
    float eps;
    float weight_decay;
    float grad_scale;
    float gamma1;
    float gamma2;
    uint64_t step; /* 1-based step index (>= 1); betas must stay fixed across steps. */
} RtFfiAdamClippyOpts;

/* Extended AdamClippy V3 step options (fixed 48-byte ABI: 40-byte base + flags + reserved). */
typedef struct {
    float lr;
    float beta1;
    float beta2;
    float eps;
    float weight_decay;
    float grad_scale;
    float gamma1;
    float gamma2;
    uint64_t step;     /* 1-based step index (>= 1); betas must stay fixed across steps. */
    uint32_t flags;    /* RT_FFI_ADAM_CLIPPY_FLAG_* bitmask (0 = elementwise, 1 = tensorwise). */
    uint32_t reserved; /* Must be 0. */
} RtFfiAdamClippyV3Opts;

/* Distributed Shampoo step options (fixed 28-byte ABI). */
typedef struct {
    float lr;
    float beta1;
    float beta2;
    float eps;
    float weight_decay;
    uint32_t graft;           /* RT_FFI_SHAMPOO_GRAFT_ADAM (0) or RT_FFI_SHAMPOO_GRAFT_RMSPROP (1) */
    uint32_t root_iterations; /* 0 = adaptive up to 64, else 1..64 */
} RtFfiShampooOpts;

RT_FFI_API int32_t alien_ml_ffi_adam_clippy_step(RtFfiState *st, uint64_t weights_h, uint64_t shadow_h,
                                                 uint64_t grad_h, uint64_t m_h, uint64_t v_h, uint64_t v_max_h,
                                                 const RtFfiAdamClippyOpts *opts);

RT_FFI_API int32_t alien_ml_ffi_adam_clippy_v3_step(RtFfiState *st, uint64_t weights_h, uint64_t shadow_h,
                                                    uint64_t grad_h, uint64_t m_h, uint64_t v_h, uint64_t v_max_h,
                                                    const RtFfiAdamClippyV3Opts *opts);

RT_FFI_API int32_t alien_ml_ffi_shampoo_create(RtFfiState *st, uint32_t rows, uint32_t cols, uint32_t block,
                                               uint32_t rank, uint32_t world, uint64_t *out_shampoo_h);

RT_FFI_API int32_t alien_ml_ffi_shampoo_step(RtFfiState *st, uint64_t shampoo_h, uint64_t weights_h, uint64_t grad_h,
                                             const RtFfiShampooOpts *opts);

RT_FFI_API int32_t alien_ml_ffi_shampoo_destroy(RtFfiState *st, uint64_t shampoo_h);

RT_FFI_API int32_t alien_ml_ffi_rowwise_adagrad_step(RtFfiState *st, uint64_t weights_h, uint64_t acc_h,
                                                     uint64_t indices_h, uint64_t grad_h,
                                                     uint32_t rows, uint32_t cols, uint32_t count,
                                                     float lr, float eps, float weight_decay);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_ML_RT_FFI_SHAMPOO_DECLS */

/* -------------------------------------------------------------------------
 * Generic INT8 Quantized Matmul (W8A16, W8A8 static, W8A8 dynamic)
 * ------------------------------------------------------------------------- */

#define RT_FFI_QUANT_W8A16        0u
#define RT_FFI_QUANT_W8A8_STATIC  1u
#define RT_FFI_QUANT_W8A8_DYNAMIC 2u

/* Executes C[M,N] = dequant(A[M,K] @ W[N,K]^T) + optional bias[N] on CPU or CUDA.
 *   - mode: RT_FFI_QUANT_W8A16 (0), RT_FFI_QUANT_W8A8_STATIC (1), RT_FFI_QUANT_W8A8_DYNAMIC (2).
 *   - w_h: signed INT8 weights [N, K] stored in a RT_FFI_U8 tensor.
 *   - w_scale_h: per-output-channel F32 scales [N].
 *   - a_scale_h: 0 for W8A16 and W8A8_DYNAMIC; F32 [M] (per-row) or [1] (per-tensor) for W8A8_STATIC.
 *   - bias_h: 0 for no bias, else F32 [N].
 *   - out_dtype: RT_FFI_F32 (0), RT_FFI_BF16 (8), or (for W8A16) RT_FFI_F16 (7).
 * Allocates the output tensor and writes its handle to *out_h. */
RT_FFI_API int32_t alien_ml_ffi_quant_matmul(RtFfiState *st, uint32_t mode,
                                             uint64_t a_h, uint64_t w_h,
                                             uint64_t w_scale_h, uint64_t a_scale_h,
                                             uint64_t bias_h,
                                             int64_t m, int64_t n, int64_t k,
                                             int32_t out_dtype, uint64_t *out_h);

/* -------------------------------------------------------------------------
 * Generic NCCL AllToAll / AllToAllv on Async Comm Stream (with Local Pass-Through)
 * ------------------------------------------------------------------------- */

#define RT_FFI_PG_LOCAL (-1)
#define RT_FFI_ALLTOALL_FLAG_ASYNC     (1u << 0) /* leave op async on comm stream; wait via nccl_comm_wait/sync */
#define RT_FFI_ALLTOALL_FLAG_WIRE_BF16 (1u << 1) /* cast F32 to/from BF16 on the wire (CUDA NCCL only) */
#define RT_FFI_ALLTOALL_FLAGS_MASK     (RT_FFI_ALLTOALL_FLAG_ASYNC | RT_FFI_ALLTOALL_FLAG_WIRE_BF16)

/* Uniform AllToAll over process group pg_id (or single-rank pass-through when pg_id == RT_FFI_PG_LOCAL).
 * On CUDA NCCL process groups, runs on the dedicated async comm stream with compute->comm event handoff
 * and records comm_done[ev_slot] (ev_slot in 0..7); unless RT_FFI_ALLTOALL_FLAG_ASYNC is set, orders
 * the compute stream after comm_done[ev_slot] before returning. Fails closed during CUDA Graph capture. */
RT_FFI_API int32_t alien_ml_ffi_nccl_alltoall(RtFfiState *st, int32_t pg_id,
                                              uint64_t in_h, uint64_t out_h,
                                              int32_t ev_slot, uint32_t flags);

/* Variable-size AllToAllv over process group pg_id (or single-rank pass-through when pg_id == RT_FFI_PG_LOCAL).
 * send_splits[0..world_size-1] and recv_splits[0..world_size-1] specify element counts per peer rank.
 * Validates exact local split totals, self-split symmetry, non-overlapping buffers, and CUDA Graph capture
 * safety. Collective contract (as with MPI_Alltoallv / NCCL P2P): callers must guarantee pairwise cross-rank
 * split and wire-dtype symmetry (rank i's send_splits[j] == rank j's recv_splits[i]) across all ranks in pg_id.
 * Stream-completion polling is bounded via cuStreamQuery/cuEventQuery; host-side NCCL C ABI calls
 * (ncclCommInitRank, ncclGroupEnd, ncclCommAbort/ncclCommDestroy) are synchronous upstream library calls
 * that the runtime cannot bound with a host timer. */
RT_FFI_API int32_t alien_ml_ffi_nccl_alltoallv(RtFfiState *st, int32_t pg_id,
                                               uint64_t in_h, uint64_t out_h,
                                               int32_t world_size,
                                               const int64_t *send_splits,
                                               const int64_t *recv_splits,
                                               int32_t ev_slot, uint32_t flags);

/* Enqueues a GPU stream wait on the session compute stream for comm_done[ev_slot] (no-op on CPU/local). */
RT_FFI_API int32_t alien_ml_ffi_nccl_comm_wait(RtFfiState *st, int32_t pg_id, int32_t ev_slot);

/* Drains the dedicated NCCL comm stream boundedly on the host (no-op on CPU/local). */
RT_FFI_API int32_t alien_ml_ffi_nccl_comm_sync(RtFfiState *st, int32_t pg_id);

/* -------------------------------------------------------------------------
 * Fused SwishLN / RMSNorm + Dynamic-Amax FP8 Quantization (CUDA-Graph Safe)
 * ------------------------------------------------------------------------- */

/* Unified SwishLN / RMSNorm modes (match RtSwishLnMode in rt_cuda_swish_ln.h). */
#define RT_FFI_SWISHLN_SILU_LN   0u /* y = SiLU(LayerNorm(x + res))            */
#define RT_FFI_SWISHLN_GATED_LN  1u /* y = (x + res) * sigmoid(LayerNorm(x+r)) */
#define RT_FFI_SWISHLN_SILU_RMS  2u /* y = SiLU(RMSNorm(x + res))              */
#define RT_FFI_SWISHLN_GATED_RMS 3u /* y = (x + res) * sigmoid(RMSNorm(x+r))   */

/* Forward descriptor (fixed 120-byte ABI, 8-byte aligned, no padding holes).
 * Optional handles are 0 when omitted. Writable outputs must be pairwise disjoint
 * from all other non-empty inputs and outputs. */
typedef struct {
    uint64_t x_h;           /* required: [M, D], BF16 or F32 */
    uint64_t res_h;         /* optional (0 = none): [M, D], same dtype as x_h */
    uint64_t gamma_h;       /* optional (0 = ones): [D], BF16 or F32 */
    uint64_t beta_h;        /* optional (0 = zeros): [D], BF16 or F32 (matches gamma_h dtype if both set) */
    uint64_t res_out_h;     /* optional (0 = none): [M, D], same dtype as x_h */
    uint64_t y_out_h;       /* optional (0 = none): [M, D], same dtype as x_h */
    uint64_t y_fp8_h;       /* optional (0 = none): [M, D], U8 (OFP8 E4M3FN) */
    uint64_t mean_h;        /* optional (0 = none): [M], F32 (0.0f for RMS modes) */
    uint64_t rstd_h;        /* optional (0 = none): [M], F32 */
    uint64_t row_scale_h;   /* optional (0 = none): [M], F32 (written when fp8_inv_scale == 0) */
    uint64_t global_amax_h; /* optional (0 = none): [1], U32/I32/F32 (caller zeroes before launch) */
    int64_t M;              /* rows >= 0 */
    int64_t D;              /* cols >= 0 */
    float eps;              /* finite > 0.0f */
    float fp8_inv_scale;    /* finite >= 0.0f (0.0f = dynamic per-row; >0 = static/delayed) */
    uint32_t mode;          /* RT_FFI_SWISHLN_* (0..3) */
    uint32_t reserved;      /* must be 0 */
} RtFfiSwishLnFwdDesc;

/* Backward descriptor (fixed 144-byte ABI, 8-byte aligned, no padding holes).
 * Computes dX (+ optional E5M2 grad quant & amax) and/or deterministic 2-stage
 * dGamma / dBeta. Optional handles are 0 when omitted. */
typedef struct {
    uint64_t dy_h;          /* required: [M, D], BF16 or F32 */
    uint64_t x_in_h;        /* required: [M, D], same dtype as dy_h (post-residual x + res) */
    uint64_t gamma_h;       /* optional (0 = ones): [D], BF16 or F32 */
    uint64_t beta_h;        /* optional (0 = zeros): [D], BF16 or F32 (matches gamma_h dtype if both set) */
    uint64_t mean_h;        /* required for LN modes (0,1); optional (0) for RMS modes (2,3): [M], F32 */
    uint64_t rstd_h;        /* required: [M], F32 */
    uint64_t dx_out_h;      /* optional (0 = none): [M, D], same dtype as dy_h */
    uint64_t dx_e5m2_h;     /* optional (0 = none): [M, D], U8 (OFP8 E5M2) */
    uint64_t row_scale_h;   /* optional (0 = none): [M], F32 (written when fp8_inv_scale == 0) */
    uint64_t global_amax_h; /* optional (0 = none): [1], U32/I32/F32 (caller zeroes before launch) */
    uint64_t dgamma_h;      /* optional (0 = none): [D], F32 or BF16 */
    uint64_t dbeta_h;       /* optional (0 = none): [D], F32 or BF16 (matches dgamma_h dtype if both set) */
    uint64_t part_dg_h;     /* optional (0 = session scratch): >= [tiles * D], F32 */
    uint64_t part_db_h;     /* optional (0 = session scratch): >= [tiles * D], F32 */
    int64_t M;              /* rows >= 0 */
    int64_t D;              /* cols >= 0 */
    float fp8_inv_scale;    /* finite >= 0.0f (0.0f = dynamic per-row E5M2; >0 = static/delayed) */
    uint32_t mode;          /* RT_FFI_SWISHLN_* (0..3) */
    int32_t tiles;          /* 0 = auto (min(max((M+7)/8, 1), 32)), else 1..65535 */
    uint32_t reserved;      /* must be 0 */
} RtFfiSwishLnBwdDesc;

/* Pre-loads SwishLN PTX modules on CUDA and optionally reserves dwdb partial-reduction
 * scratch (dwdb_scratch_elems float elements each for part_dg and part_db, 0 = modules only).
 * Must be called before CUDA Graph capture if SwishLN has not yet run eagerly on the session.
 * Validated no-op on CPU sessions. */
RT_FFI_API int32_t alien_ml_ffi_swish_ln_prepare(RtFfiState *st, int64_t dwdb_scratch_elems);

/* Executes fused SwishLN / RMSNorm forward (+ optional residual, BF16/F32 out, FP8 E4M3FN
 * quant & dynamic/global amax) on CPU or CUDA. Strictly CUDA-Graph capture safe once prepared
 * (zero host syncs, zero allocations during capture). */
RT_FFI_API int32_t alien_ml_ffi_swish_ln_fwd(RtFfiState *st, const RtFfiSwishLnFwdDesc *desc);

/* Executes fused SwishLN / RMSNorm backward (dX + optional E5M2 quant & amax, and/or
 * deterministic 2-stage dGamma / dBeta) on CPU or CUDA. Strictly CUDA-Graph capture safe once
 * prepared (with caller-supplied part_dg_h/part_db_h or pre-reserved session scratch). */
RT_FFI_API int32_t alien_ml_ffi_swish_ln_bwd(RtFfiState *st, const RtFfiSwishLnBwdDesc *desc);

/* -------------------------------------------------------------------------
 * Hopper sm_90a WGMMA + TMA Fused Jagged Attention & Persistent Grouped GEMM
 * (with sm_89 Ada/Blackwell & sm_80 Ampere fallbacks; CUDA-Graph Safe)
 * ------------------------------------------------------------------------- */

/* Jagged attention runtime modes (match RtSm90AttnMode in rt_cuda_sm90a_wgmma.h). */
#define RT_FFI_WGMMA_ATTN_SOFTMAX_FULL   0u
#define RT_FFI_WGMMA_ATTN_SOFTMAX_CAUSAL 1u
#define RT_FFI_WGMMA_ATTN_HSTU_FULL      2u
#define RT_FFI_WGMMA_ATTN_HSTU_CAUSAL    3u

/* Grouped GEMM fused epilogue activations (match RtSm90Epilogue in rt_cuda_sm90a_wgmma.h). */
#define RT_FFI_WGMMA_EP_NONE 0u
#define RT_FFI_WGMMA_EP_RELU 1u
#define RT_FFI_WGMMA_EP_SILU 2u
#define RT_FFI_WGMMA_EP_GELU 3u

/* P1 Jagged Attention Forward descriptor (fixed 128-byte ABI, 8-byte aligned, no padding holes).
 * Supported dtypes: (q,k,v -> out) in {(BF16->BF16), (U8[E4M3]->BF16), (U8[E4M3]->U8[E4M3])}.
 * Optional lse_h is 0 when omitted; written as F32 [H, total_q] in Softmax modes (0, 1) only.
 * Writable outputs (out_h, lse_h) must be pairwise disjoint from each other and from all inputs. */
typedef struct {
    uint64_t q_h;       /* required: [total_q, H, head_dim], BF16 or U8 (OFP8 E4M3FN) */
    uint64_t k_h;       /* required: [total_k, H_kv, head_dim], same dtype as q_h */
    uint64_t v_h;       /* required: [total_k, H_kv, head_dim], same dtype as q_h */
    uint64_t cu_q_h;    /* required: [B + 1], I32 cumulative query offsets */
    uint64_t cu_k_h;    /* required: [B + 1], I32 cumulative key/value offsets */
    uint64_t out_h;     /* required: [total_q, H, head_dim], BF16 or U8 (if q_h is U8) */
    uint64_t lse_h;     /* optional (0 = none): [H, total_q], F32 natural-log LSE (Softmax modes) */
    int64_t B;          /* batch size >= 0 */
    int64_t total_q;    /* total packed query tokens >= 0 */
    int64_t total_k;    /* total packed key/value tokens >= 0 */
    int64_t max_q;      /* max query sequence length >= 0 */
    int64_t H;          /* query heads > 0, divisible by H_kv */
    int64_t H_kv;       /* key/value heads > 0 (GQA when H > H_kv) */
    int32_t head_dim;   /* must be 64, 128, 192, or 256 */
    uint32_t mode;      /* RT_FFI_WGMMA_ATTN_* (0..3) */
    float eff_scale;    /* finite attention logit scale */
    float out_scale;    /* finite output scale (e.g. 1.0 or 1/max_q for HSTU) */
    uint32_t reserved0; /* must be 0 */
    uint32_t reserved1; /* must be 0 */
} RtFfiWgmmaJaggedAttnDesc;

/* P1.5 Persistent Grouped GEMM descriptor (fixed 96-byte ABI, 8-byte aligned, no padding holes).
 * Computes O[m, n] = act(alpha_g * (X[m, :] @ W[g, n, :]^T) + bias[g, n]) * out_inv_scale
 * for each group g in [0, G) and m in [offsets[g], offsets[g+1]).
 * Supported dtypes: (x,w -> out) in {(BF16->BF16), (BF16->F32), (U8[E4M3]->BF16),
 * (U8[E4M3]->F32), (U8[E4M3]->U8[E4M3])}. Optional bias_h is BF16 or F32 [G, N];
 * optional alpha_h is F32 [G] (overrides ab_scale per group).
 * Writable output out_h must be disjoint from all inputs. */
typedef struct {
    uint64_t x_h;        /* required: [total_M, K], BF16 or U8 (OFP8 E4M3FN) */
    uint64_t w_h;        /* required: [G, N, K], same dtype as x_h */
    uint64_t offsets_h;  /* required: [G + 1], I32 dynamic group row boundaries */
    uint64_t bias_h;     /* optional (0 = none): [G, N], BF16 or F32 */
    uint64_t alpha_h;    /* optional (0 = none): [G], F32 per-group scale */
    uint64_t out_h;      /* required: [total_M, N], BF16, F32, or U8 (if x_h is U8) */
    int64_t G;           /* number of groups >= 0 */
    int64_t total_M;     /* total packed rows >= 0 */
    int64_t K;           /* inner dimension >= 0 */
    int64_t N;           /* output columns >= 0 */
    float ab_scale;      /* finite uniform scale (used when alpha_h == 0) */
    float out_inv_scale; /* finite post-activation output scale */
    uint32_t epilogue;   /* RT_FFI_WGMMA_EP_* (0..3: none, relu, silu, gelu) */
    uint32_t reserved;   /* must be 0 */
} RtFfiWgmmaGroupedGemmDesc;

/* Pre-loads Hopper sm_90a WGMMA+TMA (on cc == 9.0 with ALIEN_ML_ENABLE_SM90A_WGMMA=1) and
 * sm_89/sm_80 fallback PTX modules on CUDA. Must be called before CUDA Graph capture if WGMMA
 * ops have not yet run eagerly on the session. Validated no-op on CPU sessions; idempotent once
 * initialized (never unloads/reloads modules while the session lives). */
RT_FFI_API int32_t alien_ml_ffi_wgmma_prepare(RtFfiState *st);

/* Executes P1 Fused Jagged Attention Forward (D in {64, 128, 192, 256}, BF16/FP8 E4M3,
 * Softmax/HSTU Full/Causal, GQA, Cross-Attn, optional LSE) on CPU or CUDA. Strictly CUDA-Graph
 * capture safe once prepared (zero host syncs, zero module loads or device allocations during
 * capture). */
RT_FFI_API int32_t alien_ml_ffi_wgmma_jagged_attn_fwd(RtFfiState *st,
                                                      const RtFfiWgmmaJaggedAttnDesc *desc);

/* Executes P1.5 Persistent Grouped FP8/BF16 GEMM (MoE experts & jagged BMM with dynamic GPU
 * offsets[0..G], optional per-group alpha, optional BF16/F32 bias, and fused none/relu/silu/gelu
 * activation) on CPU or CUDA. Strictly CUDA-Graph capture safe once prepared (zero host syncs,
 * zero module loads or device allocations during capture). */
RT_FFI_API int32_t alien_ml_ffi_wgmma_grouped_gemm(RtFfiState *st,
                                                   const RtFfiWgmmaGroupedGemmDesc *desc);

/* -------------------------------------------------------------------------
 * Production cuBLASLt FP8 GEMM + Epilogues + Scaling + Amax (CUDA-Graph Safe)
 * ------------------------------------------------------------------------- */

/* FP8 GEMM element dtypes (match RtFp8Dtype in rt_cublaslt_fp8.h). */
#define RT_FFI_FP8_DT_E4M3 0u /* OFP8 E4M3FN (stored in RT_FFI_U8 tensor) */
#define RT_FFI_FP8_DT_E5M2 1u /* OFP8 E5M2   (stored in RT_FFI_U8 tensor) */
#define RT_FFI_FP8_DT_BF16 2u /* RT_FFI_BF16 */
#define RT_FFI_FP8_DT_FP16 3u /* RT_FFI_F16  */
#define RT_FFI_FP8_DT_F32  4u /* RT_FFI_F32  */

/* FP8 GEMM epilogues (match RtFp8Epilogue in rt_cublaslt_fp8.h). */
#define RT_FFI_FP8_EPI_NONE      0u
#define RT_FFI_FP8_EPI_BIAS      1u
#define RT_FFI_FP8_EPI_RELU      2u
#define RT_FFI_FP8_EPI_RELU_BIAS 3u
#define RT_FFI_FP8_EPI_GELU      4u
#define RT_FFI_FP8_EPI_GELU_BIAS 5u
#define RT_FFI_FP8_EPI_SILU      6u
#define RT_FFI_FP8_EPI_SILU_BIAS 7u

/* FP8 GEMM scaling modes (match RtFp8ScaleMode in rt_cublaslt_fp8.h). */
#define RT_FFI_FP8_SCALE_NONE    0u
#define RT_FFI_FP8_SCALE_TENSOR  1u
#define RT_FFI_FP8_SCALE_ROWWISE 2u

/* FP8 GEMM descriptor (fixed 160-byte ABI, 8-byte aligned, no padding holes).
 * Computes:
 *   D[M, N] = act(alpha * scale(op(A) @ op(B)) + beta * C + bias[N]) * d_scale_inv
 * plus optional scalar amax_d[1] and per-row row_amax_d[M] over pre-quantized D.
 * Optional handles are 0 when omitted. Writable outputs (d_h, amax_d_h, row_amax_d_h)
 * must be pairwise disjoint from all other operands, except c_h may identically alias d_h
 * for in-place residual accumulation (beta != 0). */
typedef struct {
    uint64_t a_h;          /* required: [M, K] (trans_a=0) or [K, M] (trans_a=1), U8 */
    uint64_t b_h;          /* required: [N, K] (trans_b=1) or [K, N] (trans_b=0), U8 */
    uint64_t c_h;          /* required if beta != 0 (0 otherwise): [M, N], same dtype as d_h */
    uint64_t d_h;          /* required: [M, N], dtype matching d_dtype */
    uint64_t bias_h;       /* required if epilogue has BIAS (0 otherwise): [N], dtype matching bias_dtype */
    uint64_t scale_a_h;    /* 0 for NONE; optional F32 [1] for TENSOR; required F32 [M] for ROWWISE */
    uint64_t scale_b_h;    /* 0 for NONE; optional F32 [1] for TENSOR; required F32 [N] for ROWWISE */
    uint64_t scale_c_h;    /* optional (0 = 1.0, FP8 D only): F32 [1] scale for residual C */
    uint64_t scale_d_h;    /* optional (0 = 1.0, FP8 D only): F32 [1] inverse scale for FP8 output D */
    uint64_t amax_d_h;     /* optional (0 = none): F32 [1] global max(|D_pre_quant|), overwritten */
    uint64_t row_amax_d_h; /* optional (0 = none): F32 [M] per-row max(|D_pre_quant[m,:]|), overwritten */
    int64_t M;             /* rows in [1, INT_MAX] */
    int64_t N;             /* cols in [1, INT_MAX] */
    int64_t K;             /* reduction dim in [1, INT_MAX] */
    float alpha;           /* finite scalar multiplier */
    float beta;            /* finite residual multiplier (0.0f disables C) */
    uint32_t a_dtype;      /* RT_FFI_FP8_DT_E4M3 or RT_FFI_FP8_DT_E5M2 */
    uint32_t b_dtype;      /* RT_FFI_FP8_DT_E4M3 or RT_FFI_FP8_DT_E5M2 (E5M2 x E5M2 invalid) */
    uint32_t d_dtype;      /* RT_FFI_FP8_DT_{E4M3,E5M2,BF16,FP16,F32} */
    uint32_t bias_dtype;   /* RT_FFI_FP8_DT_{BF16,FP16,F32} when epilogue has BIAS */
    uint32_t epilogue;     /* RT_FFI_FP8_EPI_* (0..7) */
    uint32_t scale_mode;   /* RT_FFI_FP8_SCALE_* (0..2) */
    uint32_t trans_a;      /* 0: A[M,K] row-major; 1: A[K,M] row-major */
    uint32_t trans_b;      /* 1: B[N,K] row-major (standard NT); 0: B[K,N] row-major */
    uint32_t fast_accum;   /* 1: Hopper fast_accum; 0: full FP32 accumulation */
    uint32_t reserved;     /* must be 0 */
} RtFfiFp8LtGemmDesc;

/* Pre-initializes the cuBLASLt FP8 engine, auxiliary PTX module, 32 MiB per-stream workspace,
 * spare per-CUDA-Graph 32 MiB workspace pool, and optional eager + plan + per-graph spare
 * scratch pools (scratch_bytes >= 0) before CUDA Graph capture. Validated no-op on CPU sessions. */
RT_FFI_API int32_t alien_ml_ffi_fp8_lt_prepare(RtFfiState *st, int64_t scratch_bytes);

/* Executes FP8 GEMM with epilogues, tensorwise/rowwise scaling, and optional amax/row_amax on
 * CPU (exact double-precision reference) or CUDA (cuBLASLt FP8 + 32 MiB workspace + fused PTX).
 * Strictly CUDA-Graph capture safe once prepared (zero host syncs, zero allocs/frees during capture). */
RT_FFI_API int32_t alien_ml_ffi_fp8_lt_gemm_ex(RtFfiState *st, const RtFfiFp8LtGemmDesc *desc);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_ML_RT_FFI_API_H */
