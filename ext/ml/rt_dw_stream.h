#ifndef ALIEN_ML_RT_DW_STREAM_H
#define ALIEN_ML_RT_DW_STREAM_H

#include <stddef.h>
#include <stdint.h>
#include "rt_dlpack.h"

#ifdef __cplusplus
extern "C" {
#endif

#define RT_DW_MAGIC UINT32_C(0x57444c41)
#define RT_DW_VERSION 1u
#define RT_DW_HEADER_BYTES 120u
#define RT_DW_HOST_SLOTS 3u
#define RT_DW_SLAB_SLOTS 2u

/* A shard is a concatenation of self-contained frames, one per batch. All
 * numbers are little endian. This struct describes the wire layout, not an
 * instruction to cast a potentially unaligned or foreign-endian buffer. */
enum {
    RT_DW_DENSE, RT_DW_SPARSE_OFFSETS, RT_DW_SPARSE_IDS, RT_DW_UHM_LENGTHS,
    RT_DW_UHM_IDS, RT_DW_LABELS, RT_DW_WEIGHTS, RT_DW_COLUMNS
};
#define RT_DW_OFFSET_I32 (UINT32_C(1) << 24)
#define RT_DW_CODEC(col, tag) ((uint32_t)(tag) << (3u * (col)))
enum { RT_DW_RAW = 0, RT_DW_RLE = 1, RT_DW_BITPACK = 4 };

typedef struct {
    uint32_t magic, version, header_bytes, flags;
    uint32_t batch_size, d_dense, n_tables, n_uhm_seqs, uhm_max_len, n_task_labels;
    uint64_t n_sparse_ids, n_uhm_ids, frame_bytes;
    uint64_t offsets[RT_DW_COLUMNS];
} rt_dw_shard_hdr_t;

/* Offsets are frame-relative, contiguous and nondecreasing; offsets[0] is
 * header_bytes and the last chunk ends at frame_bytes. Empty raw columns
 * occupy zero bytes. In column order the logical lanes are:
 *   f32[B*D], i32 or i64[T*B+1], i64[n_sparse_ids], i32[B*S],
 *   i64[n_uhm_ids], f32[B*L], f32[B*L].
 * Sparse offsets are table-major CSR with a leading zero and exact sentinel.
 * UHM lengths are batch-major; their sum must be exactly n_uhm_ids.
 * RLE is u32 run_count followed by (u32 count, lane) pairs. Bitpack is
 * integer-only: u8 width (1..32), then unsigned lanes packed LSB-first with
 * zero high padding bits. Decoding zero-extends to the lane width; use raw
 * or RLE for negative IDs. An encoded empty column is a zero run count or a
 * width byte without payload. These are Nimble-style bodies, not ALNNMB1 stripes.
 */
enum {
    RT_DW_OK = 0, RT_DW_AGAIN = 1, RT_DW_EOF = 2,
    RT_DW_INVALID = -1, RT_DW_IO = -2, RT_DW_FORMAT = -3, RT_DW_LIMIT = -4,
    RT_DW_NOMEM = -5, RT_DW_CUDA_ERROR = -6, RT_DW_UNAVAILABLE = -7,
    RT_DW_BUSY = -8, RT_DW_STOPPED = -9
};

/* read_batch returns OK with one complete frame, a negative error, or EOF
 * only at a frame boundary. Its view is valid until read, rewind or close.
 * It may return a borrowed view or use scratch[0..cap). A blocking source
 * must poll stop_fd and return STOPPED on hangup without closing it.
 * Callbacks are serialized. A negative callback result is propagated after
 * earlier batches. rewind returns OK or a negative error and is required only
 * for repeat. close is optional. */
typedef struct {
    int (*read_batch)(void *ctx, uint8_t *scratch, size_t cap, int stop_fd,
                      const uint8_t **frame, size_t *len);
    int (*rewind)(void *ctx);
    void (*close)(void *ctx);
    void *ctx;
} rt_dw_source_t;

/* Open returns an all-zero vtable on failure (see errno). The file source
 * uses positional reads of an immutable regular file. The fd source owns a
 * duplicate, with no rewind, and does not alter open file description flags
 * (such as O_NONBLOCK); do not read from another alias concurrently (callers
 * passing a shared/contended non-socket fd should configure O_NONBLOCK if
 * needed). The memory source borrows immutable bytes without a source-side
 * copy; (NULL, 0) is an empty shard. */
RT_FFI_API rt_dw_source_t rt_dw_source_file_open(const char *path);
RT_FFI_API rt_dw_source_t rt_dw_source_fd_open(int fd);
RT_FFI_API rt_dw_source_t rt_dw_source_mem_open(const void *buf, size_t len);

enum { RT_DW_AUTO = 0, RT_DW_CPU = 1, RT_DW_CUDA = 2 };
typedef struct {
    uint32_t batch_size, d_dense, n_tables, n_uhm_seqs, uhm_max_len, n_task_labels;
    uint32_t backend, repeat;
    int32_t sparse_offset_dtype; /* RT_FFI_I32 or RT_FFI_I64; must match frames */
    uint64_t max_sparse_ids, max_uhm_ids;
    size_t max_frame_bytes;
    const uint64_t *table_rows; /* n_tables entries in [1, INT64_MAX]; copied at create */
    uint64_t hash_seed;
    const float *mean, *inv_std; /* d_dense finite entries each; copied at create */
} rt_dw_stream_config_t;

enum {
    RT_DW_ARG_DENSE, RT_DW_ARG_SPARSE_OFFSETS, RT_DW_ARG_SPARSE_IDS,
    RT_DW_ARG_UHM_IDS, RT_DW_ARG_LABELS, RT_DW_ARG_WEIGHTS, RT_DW_ARGS
};

typedef struct {
    uint64_t base, bytes, sequence;
    uint64_t d_dense_bf16, d_sparse_offsets, d_sparse_ids, d_uhm_ids, d_labels, d_weights;
    uint64_t offsets[RT_DW_ARGS]; /* ordered disjoint slices; offsets, base and bytes are 256B aligned */
    RtDlPtrArg args[RT_DW_ARGS];  /* rotating arguments have flags = 0, with no static binding */
    uint32_t backend;            /* CPU addresses are encoded as uintptr_t */
} rt_dw_gpu_slab_t;

typedef struct rt_dw_stream rt_dw_stream_t;

/* Successful create consumes source. On failure, *out is NULL and the
 * source remains caller-owned.
 * CUDA adopts the current sm_80+ context, which the caller keeps alive and
 * current for acquire/release/destroy. AUTO selects CPU if no supported
 * current context exists, but does not hide allocation or JIT failures.
 * Lifecycle and lease calls must come from one consumer thread. Do not
 * acquire or release on a CUDA stream that is being captured. */
RT_FFI_API int rt_dw_stream_create(rt_dw_stream_t **out, rt_dw_source_t source,
                                   const rt_dw_stream_config_t *config);
RT_FFI_API int rt_dw_stream_start(rt_dw_stream_t *st);
/* Polling call: AGAIN if no published batch or queue lock is contended. On
 * CUDA, readiness inserts only a stream event wait, not a host/device sync.
 * CPU requires stream 0. Each successful acquire must have one release. */
RT_FFI_API int rt_dw_stream_acquire_gpu_batch(rt_dw_stream_t *st, uint64_t compute_stream,
                                              rt_dw_gpu_slab_t *slab_out);
/* Release after enqueuing the last use on the stream passed to acquire. Any
 * other stream must first join that stream. Use the returned slab or a copy
 * with the same base and sequence; the view expires upon release. If CUDA
 * event recording fails, the lease ends, the stream is marked faulted, and
 * workers are stopped so destroy can tear down without returning BUSY. */
RT_FFI_API int rt_dw_stream_release_gpu_batch(rt_dw_stream_t *st, const rt_dw_gpu_slab_t *slab);
/* Returns BUSY without tearing down if a lease is still held. Otherwise
 * stops the workers and drains outstanding CUDA work before freeing memory.
 * On a CUDA-faulted stream, destroy joins workers, closes the source, and
 * frees CPU allocations; when the CUDA context is current and the copy stream
 * synchronizes cleanly, it also frees the pinned host ring, copy-only device
 * staging/options buffers, module, copy stream, and non-faulted events,
 * quarantining (skipping cuMemFree on) only device slab allocations whose
 * compute-stream release faulted (OUT_FAULTED). */
RT_FFI_API int rt_dw_stream_destroy(rt_dw_stream_t *st);

/* Scalar references. Dense assumes the default IEEE floating-point mode and
 * uses the same arithmetic and BF16 round-to-nearest-even as PTX. Nonfinite
 * x is imputed to zero; mean and inv_std must be finite.
 * Hash maps into [0, rows) and returns 0 for rows == 0 instead of trapping.
 * UHM copies the last min(len, max_len) IDs first,
 * then zero-pads; input and output must not overlap. */
RT_FFI_API uint16_t rt_dw_dense_ref(float x, float mean, float inv_std);
RT_FFI_API uint64_t rt_dw_hash_ref(uint64_t id, uint64_t seed, uint64_t rows);
RT_FFI_API void rt_dw_uhm_ref(int64_t *out, size_t max_len, const int64_t *ids, size_t len);

#ifdef __cplusplus
}
#endif
#endif
