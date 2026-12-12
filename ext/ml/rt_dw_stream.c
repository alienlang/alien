#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include "rt_dw_stream.h"
#include "rt_device_abi.h"

#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <fenv.h>
#include <math.h>
#include <poll.h>
#include <pthread.h>
#include <stdbool.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <unistd.h>

#include "rt_dw_stream_wire.h"
#include "rt_dw_stream_ptx.h"

#define DW_ALIGN 256u
#define DW_MAX_TENSOR_BYTES (UINT64_C(64) << 30)

typedef struct { size_t at[RT_DW_COLUMNS], bytes; } DwLayout;
typedef struct { uint8_t *data; size_t sparse_ids, uhm_ids; } DwHost;
enum { OUT_FREE, OUT_FILL, OUT_READY, OUT_LEASED, OUT_FAULTED };
typedef struct {
    rt_dw_gpu_slab_t view;
    int state;
    CUevent ready, consumed;
    bool released;
    CUstream compute;
} DwOutput;

#define DW_CUDA_SYMBOLS(X) \
    X(cuInit, cuInit, (unsigned)) \
    X(cuCtxGetCurrent, cuCtxGetCurrent, (CUcontext *)) \
    X(cuCtxGetDevice, cuCtxGetDevice, (CUdevice *)) \
    X(cuDeviceGetAttribute, cuDeviceGetAttribute, (int *, int, CUdevice)) \
    X(cuCtxPushCurrent, cuCtxPushCurrent_v2, (CUcontext)) \
    X(cuCtxPopCurrent, cuCtxPopCurrent_v2, (CUcontext *)) \
    X(cuMemHostAlloc, cuMemHostAlloc, (void **, size_t, unsigned)) \
    X(cuMemFreeHost, cuMemFreeHost, (void *)) \
    X(cuMemAlloc, cuMemAlloc_v2, (CUdeviceptr *, size_t)) \
    X(cuMemFree, cuMemFree_v2, (CUdeviceptr)) \
    X(cuMemcpyHtoD, cuMemcpyHtoD_v2, (CUdeviceptr, const void *, size_t)) \
    X(cuMemcpyHtoDAsync, cuMemcpyHtoDAsync_v2, (CUdeviceptr, const void *, size_t, CUstream)) \
    X(cuModuleLoadDataEx, cuModuleLoadDataEx, (CUmodule *, const void *, unsigned, CUjit_option *, void **)) \
    X(cuModuleUnload, cuModuleUnload, (CUmodule)) \
    X(cuModuleGetFunction, cuModuleGetFunction, (CUfunction *, CUmodule, const char *)) \
    X(cuStreamCreate, cuStreamCreate, (CUstream *, unsigned)) \
    X(cuStreamDestroy, cuStreamDestroy_v2, (CUstream)) \
    X(cuStreamSynchronize, cuStreamSynchronize, (CUstream)) \
    X(cuStreamWaitEvent, cuStreamWaitEvent, (CUstream, CUevent, unsigned)) \
    X(cuEventCreate, cuEventCreate, (CUevent *, unsigned)) \
    X(cuEventDestroy, cuEventDestroy_v2, (CUevent)) \
    X(cuEventRecord, cuEventRecord, (CUevent, CUstream)) \
    X(cuEventSynchronize, cuEventSynchronize, (CUevent)) \
    X(cuLaunchKernel, cuLaunchKernel, (CUfunction, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, \
                                    unsigned, CUstream, void **, void **))

typedef struct {
#define DW_DECLARE(field, symbol, args) CUresult (*field) args;
    DW_CUDA_SYMBOLS(DW_DECLARE)
#undef DW_DECLARE
    void *lib;
    CUcontext ctx;
    CUmodule module;
    CUfunction dense, hash, uhm;
    CUstream copy;
    CUevent input_done;
    CUdeviceptr slabs, stage, options;
} DwCuda;

struct rt_dw_stream {
    DwCuda cu;
    rt_dw_source_t source;
    rt_dw_stream_config_t cfg;
    DwHost host[RT_DW_HOST_SLOTS];
    DwOutput output[RT_DW_SLAB_SLOTS];
    DwLayout input_layout, output_layout, stage_layout;
    size_t dense, sparse_rows, uhm_rows, uhm_cells, labels;
    unsigned offset_width;
    uint8_t *scratch, *indices, *options;
    void *host_ring, *cpu_slabs;
    int cancel[2];
    pthread_mutex_t mutex;
    pthread_cond_t change;
    pthread_t producer, uploader;
    bool started, have_producer, have_uploader, stopping, input_ended, finished, cuda_faulted;
    uint64_t produced, host_done, published, acquired;
    int input_status, final_status;
};

/* Match the PTX range reduction and Horner sequence. The atanh argument is
 * at most 0.2 in magnitude, including the unreduced small-input branch. */
static double dw_log1p(double x) {
    double t;
    int exponent = 0;
    if (x < 0.5) t = x / (2.0 + x);
    else {
        double m = 2.0 * frexp(1.0 + x, &exponent);
        --exponent;
        if (m > 0x1.6a09e667f3bcdp0) { m *= 0.5; ++exponent; }
        t = (m - 1.0) / (m + 1.0);
    }
    double t2 = t * t;
    static const double coeff[] = {1.0/17, 1.0/15, 1.0/13, 1.0/11, 1.0/9, 1.0/7, 1.0/5, 1.0/3, 1.0};
    double sum = 1.0/19;
    for (size_t i = 0; i < sizeof(coeff) / sizeof(*coeff); ++i) sum = fma(sum, t2, coeff[i]);
    return fma(exponent, 0x1.62e42fefa39efp-1, (2.0 * t) * sum);
}

uint16_t rt_dw_dense_ref(float x, float mean, float inv_std) {
    if (!isfinite(x)) x = 0.0f;
    float logged = (float)dw_log1p(fminf(fmaxf(x, 0.0f), 1000000.0f));
    float diff = logged - mean, scaled = diff * inv_std;
    float clipped = fminf(fmaxf(scaled, -10.0f), 10.0f);
    uint32_t bits;
    memcpy(&bits, &clipped, sizeof(bits));
    return (uint16_t)((bits + UINT32_C(0x7fff) + ((bits >> 16) & 1)) >> 16);
}

uint64_t rt_dw_hash_ref(uint64_t id, uint64_t seed, uint64_t rows) {
    uint64_t x = id ^ seed;
    x = (x ^ (x >> 33)) * UINT64_C(0xff51afd7ed558ccd);
    x = (x ^ (x >> 33)) * UINT64_C(0xc4ceb9fe1a85ec53);
    /* rows == 0 has no bucket; stream configs reject it, but this exported reference must not
     * trap (an integer division by zero kills the calling process, e.g. a ctypes host). */
    return rows ? (x ^ (x >> 33)) % rows : 0;
}

void rt_dw_uhm_ref(int64_t *out, size_t max_len, const int64_t *ids, size_t len) {
    size_t take = len < max_len ? len : max_len;
    if (take) memcpy(out, ids + (len - take), take * sizeof(*out));
    if (take < max_len) memset(out + take, 0, (max_len - take) * sizeof(*out));
}

static bool dw_u64_to_size(uint64_t x, size_t *out) {
    if (x > (uint64_t)SIZE_MAX) return false;
    *out = (size_t)x;
    return true;
}

static bool dw_mul(size_t a, size_t b, size_t *out) {
    if (a && b > SIZE_MAX / a) return false;
    *out = a * b;
    return true;
}

static bool dw_mul_u64_to_size(uint64_t a, uint64_t b, size_t *out) {
    if (a && b > UINT64_MAX / a) return false;
    return dw_u64_to_size(a * b, out);
}

static bool dw_layout_add(DwLayout *l, unsigned col, size_t count, unsigned width) {
    size_t n;
    if (!dw_mul(count, width, &n) || n > DW_MAX_TENSOR_BYTES ||
        l->bytes > (size_t)PTRDIFF_MAX - DW_ALIGN ||
        n > (size_t)PTRDIFF_MAX - DW_ALIGN - l->bytes)
        return false;
    l->at[col] = l->bytes;
    l->bytes += (n + DW_ALIGN - 1) & ~(size_t)(DW_ALIGN - 1);
    return true;
}

static int dw_plan(rt_dw_stream_t *st, const rt_dw_stream_config_t *c) {
    if (!c->batch_size || c->backend > RT_DW_CUDA || c->repeat > 1 ||
        (c->sparse_offset_dtype != RT_FFI_I32 && c->sparse_offset_dtype != RT_FFI_I64) ||
        (c->d_dense && (!c->mean || !c->inv_std)) || (c->n_tables && !c->table_rows) ||
        (!c->n_tables && c->max_sparse_ids) || (!c->n_uhm_seqs && c->max_uhm_ids) ||
        c->max_frame_bytes < RT_DW_HEADER_BYTES) return RT_DW_INVALID;
    st->offset_width = c->sparse_offset_dtype == RT_FFI_I32 ? 4 : 8;
    size_t max_sparse_sz = 0, max_uhm_sz = 0;
    if (c->max_frame_bytes > (size_t)PTRDIFF_MAX || c->max_uhm_ids > DW_MAX_TENSOR_BYTES / 8 ||
        c->max_sparse_ids > DW_MAX_TENSOR_BYTES / 8 ||
        !dw_u64_to_size(c->max_sparse_ids, &max_sparse_sz) ||
        !dw_u64_to_size(c->max_uhm_ids, &max_uhm_sz) ||
        max_sparse_sz > SIZE_MAX / 8 || max_uhm_sz > SIZE_MAX / 8 ||
        ((uint64_t)c->d_dense + (uint64_t)c->n_tables) > (uint64_t)(SIZE_MAX / 8) ||
        ((uint64_t)c->d_dense + (uint64_t)c->n_tables) > DW_MAX_TENSOR_BYTES / 8 ||
        (st->offset_width == 4 && c->max_sparse_ids > INT32_MAX) ||
        !dw_mul_u64_to_size(c->batch_size, c->d_dense, &st->dense) ||
        !dw_mul_u64_to_size(c->batch_size, c->n_tables, &st->sparse_rows) || st->sparse_rows == SIZE_MAX ||
        !dw_mul_u64_to_size(c->batch_size, c->n_uhm_seqs, &st->uhm_rows) || st->uhm_rows == SIZE_MAX ||
        !dw_mul_u64_to_size(st->uhm_rows, c->uhm_max_len, &st->uhm_cells) ||
        !dw_mul_u64_to_size(c->batch_size, c->n_task_labels, &st->labels)) return RT_DW_LIMIT;
    size_t in_counts[] = {st->dense, st->sparse_rows + 1, max_sparse_sz,
                          st->uhm_rows + 1, max_uhm_sz, st->labels, st->labels};
    unsigned in_width[] = {4, st->offset_width, 8, 8, 8, 4, 4};
    for (unsigned i = 0; i < RT_DW_COLUMNS; ++i) {
        if (!dw_layout_add(&st->input_layout, i, in_counts[i], in_width[i])) return RT_DW_LIMIT;
        if ((i == RT_DW_DENSE || i == RT_DW_SPARSE_IDS || i == RT_DW_UHM_LENGTHS || i == RT_DW_UHM_IDS) &&
            !dw_layout_add(&st->stage_layout, i, in_counts[i], in_width[i])) return RT_DW_LIMIT;
    }
    size_t out_counts[] = {st->dense, st->sparse_rows + 1, max_sparse_sz,
                           st->uhm_cells, st->labels, st->labels};
    unsigned out_width[] = {2, st->offset_width, 8, 8, 4, 4};
    for (unsigned i = 0; i < RT_DW_ARGS; ++i)
        if (!dw_layout_add(&st->output_layout, i, out_counts[i], out_width[i])) return RT_DW_LIMIT;
    if (st->input_layout.bytes > (size_t)PTRDIFF_MAX / RT_DW_HOST_SLOTS ||
        st->output_layout.bytes > (size_t)PTRDIFF_MAX / RT_DW_SLAB_SLOTS) return RT_DW_LIMIT;
    for (uint32_t i = 0; i < c->n_tables; ++i)
        if (!c->table_rows[i] || c->table_rows[i] > INT64_MAX) return RT_DW_INVALID;
    for (uint32_t i = 0; i < c->d_dense; ++i)
        if (!isfinite(c->mean[i]) || !isfinite(c->inv_std[i])) return RT_DW_INVALID;
    return RT_DW_OK;
}

static size_t dw_options_bytes(const rt_dw_stream_t *st) {
    return ((size_t)st->cfg.d_dense + st->cfg.n_tables) * 8;
}

static int dw_setup_host(rt_dw_stream_t *st) {
    size_t size = dw_options_bytes(st);
    const size_t d = (size_t)st->cfg.d_dense * 4;
    st->options = malloc(size ? size : 1);
    st->indices = malloc(st->input_layout.at[RT_DW_SPARSE_IDS] - st->input_layout.at[RT_DW_SPARSE_OFFSETS] +
                         (st->uhm_rows + 1) * 8);
    bool scratch_needed = st->source.read_batch != dw_read_batch || ((DwSource *)st->source.ctx)->kind != DW_MEM;
    if (scratch_needed) st->scratch = malloc(st->cfg.max_frame_bytes);
    if (!st->options || !st->indices || (scratch_needed && !st->scratch)) return RT_DW_NOMEM;
    if (d) {
        memcpy(st->options, st->cfg.mean, d);
        memcpy(st->options + d, st->cfg.inv_std, d);
    }
    if (st->cfg.n_tables) memcpy(st->options + 2 * d, st->cfg.table_rows, (size_t)st->cfg.n_tables * 8);
    return RT_DW_OK;
}

static uint8_t *dw_input(const rt_dw_stream_t *st, const DwHost *h, unsigned col) {
    return h->data + st->input_layout.at[col];
}

/* Validate numerically on cached memory before publishing write-combined
 * staging. Expand UHM lengths backwards into a prefix array in place. */
static bool dw_indices(rt_dw_stream_t *st, DwHost *h, size_t sparse, size_t uhm) {
    const unsigned width = st->offset_width;
    uint64_t prev = dw_native(st->indices, width);
    if (prev) return false;
    for (size_t i = 1; i <= st->sparse_rows; ++i) {
        uint64_t next = dw_native(st->indices + i * width, width);
        if (next < prev || next > sparse) return false;
        prev = next;
    }
    if (prev != sparse) return false;
    size_t n = (st->sparse_rows + 1) * width;
    uint8_t *lens = st->indices + n;
    uint64_t left = uhm;
    for (size_t i = st->uhm_rows; i; --i) {
        uint64_t len = dw_native(lens + (i - 1) * 4, 4);
        if (len > INT32_MAX || len > left) return false;
        dw_store(lens + i * 8, 8, left);
        left -= len;
    }
    if (left) return false;
    dw_store(lens, 8, 0);
    memcpy(dw_input(st, h, RT_DW_SPARSE_OFFSETS), st->indices, n);
    memcpy(dw_input(st, h, RT_DW_UHM_LENGTHS), lens, (st->uhm_rows + 1) * 8);
    return true;
}

static int dw_decode(rt_dw_stream_t *st, DwHost *h, const uint8_t *p, size_t n) {
    size_t expected;
    if (!p || n < RT_DW_HEADER_BYTES) return RT_DW_FORMAT;
    if (n > st->cfg.max_frame_bytes) return RT_DW_LIMIT;
    int rc = dw_frame_size(p, n, &expected);
    if (rc != RT_DW_OK || expected != n) return RT_DW_FORMAT;
    uint32_t flags = (uint32_t)dw_le(p + 12, 4);
    if ((flags & ~(RT_DW_OFFSET_I32 | ((1u << (3u * RT_DW_COLUMNS)) - 1))) ||
        !!(flags & RT_DW_OFFSET_I32) != (st->offset_width == 4)) return RT_DW_FORMAT;
    const uint32_t shape[] = {st->cfg.batch_size, st->cfg.d_dense, st->cfg.n_tables, st->cfg.n_uhm_seqs,
                              st->cfg.uhm_max_len, st->cfg.n_task_labels};
    for (unsigned i = 0; i < sizeof(shape) / sizeof(*shape); ++i)
        if (dw_le(p + 16 + 4 * i, 4) != shape[i]) return RT_DW_FORMAT;
    uint64_t sparse = dw_le(p + 40, 8), uhm = dw_le(p + 48, 8);
    if (sparse > st->cfg.max_sparse_ids || uhm > st->cfg.max_uhm_ids) return RT_DW_LIMIT;
    size_t sparse_sz = 0, uhm_sz = 0;
    if (!dw_u64_to_size(sparse, &sparse_sz) || !dw_u64_to_size(uhm, &uhm_sz)) return RT_DW_LIMIT;
    const size_t count[] = {st->dense, st->sparse_rows + 1, sparse_sz, st->uhm_rows,
                            uhm_sz, st->labels, st->labels};
    const unsigned widths[] = {4, st->offset_width, 8, 4, 8, 4, 4};
    size_t off = RT_DW_HEADER_BYTES;
    if (dw_le(p + 64, 8) != off) return RT_DW_FORMAT;
    for (unsigned i = 0; i < RT_DW_COLUMNS; ++i) {
        uint64_t end = i + 1 == RT_DW_COLUMNS ? (uint64_t)n : dw_le(p + 64 + 8 * (i + 1), 8);
        if (end < (uint64_t)off || end > (uint64_t)n) return RT_DW_FORMAT;
        uint8_t *dst = i == RT_DW_SPARSE_OFFSETS ? st->indices : i == RT_DW_UHM_LENGTHS ?
                       st->indices + (st->sparse_rows + 1) * st->offset_width : dw_input(st, h, i);
        bool is_float = i == RT_DW_DENSE || i == RT_DW_LABELS || i == RT_DW_WEIGHTS;
        if (!dw_decode_column(dst, count[i], widths[i], (flags >> (i * 3)) & 7, is_float,
                              p + off, (size_t)end - off)) return RT_DW_FORMAT;
        off = (size_t)end;
    }
    if (!dw_indices(st, h, sparse_sz, uhm_sz)) return RT_DW_FORMAT;
    h->sparse_ids = sparse_sz;
    h->uhm_ids = uhm_sz;
    return RT_DW_OK;
}

#include "rt_dw_stream_cuda.h"

static void dw_bind_view(rt_dw_stream_t *st, DwOutput *o, const DwHost *h, uint64_t sequence) {
    rt_dw_gpu_slab_t *v = &o->view;
    int64_t count[] = {(int64_t)st->dense, (int64_t)(st->sparse_rows + 1), (int64_t)h->sparse_ids,
                       (int64_t)st->uhm_cells, (int64_t)st->labels, (int64_t)st->labels};
    int32_t dtype[] = {RT_FFI_BF16, st->cfg.sparse_offset_dtype, RT_FFI_I64, RT_FFI_I64, RT_FFI_F32, RT_FFI_F32};
    for (unsigned i = 0; i < RT_DW_ARGS; ++i) {
        v->offsets[i] = st->output_layout.at[i];
        v->args[i] = (RtDlPtrArg){v->base + v->offsets[i], count[i], dtype[i], 0};
    }
    v->d_dense_bf16 = v->args[RT_DW_ARG_DENSE].dev_ptr;
    v->d_sparse_offsets = v->args[RT_DW_ARG_SPARSE_OFFSETS].dev_ptr;
    v->d_sparse_ids = v->args[RT_DW_ARG_SPARSE_IDS].dev_ptr;
    v->d_uhm_ids = v->args[RT_DW_ARG_UHM_IDS].dev_ptr;
    v->d_labels = v->args[RT_DW_ARG_LABELS].dev_ptr;
    v->d_weights = v->args[RT_DW_ARG_WEIGHTS].dev_ptr;
    v->sequence = sequence;
}

static float dw_float(const uint8_t *p) {
    float v;
    memcpy(&v, p, sizeof(v));
    return v;
}

static void dw_cpu_transform(const rt_dw_stream_t *st, const DwHost *h, const rt_dw_gpu_slab_t *v) {
    const uint8_t *dense = dw_input(st, h, RT_DW_DENSE);
    uint16_t *bf16 = (void *)(uintptr_t)v->d_dense_bf16;
    size_t d = st->cfg.d_dense;
    for (size_t i = 0; i < st->dense; ++i) {
        size_t col = i % d;
        bf16[i] = rt_dw_dense_ref(dw_float(dense + i * 4), dw_float(st->options + col * 4),
                                  dw_float(st->options + (d + col) * 4));
    }
    const uint8_t *offs = dw_input(st, h, RT_DW_SPARSE_OFFSETS);
    const uint8_t *ids = dw_input(st, h, RT_DW_SPARSE_IDS);
    uint64_t *buckets = (void *)(uintptr_t)v->d_sparse_ids;
    unsigned w = st->offset_width;
    memcpy((void *)(uintptr_t)v->d_sparse_offsets, offs, (st->sparse_rows + 1) * w);
    size_t j = 0;
    for (uint32_t t = 0; t < st->cfg.n_tables; ++t) {
        size_t end = dw_native(offs + ((size_t)t + 1) * st->cfg.batch_size * w, w);
        uint64_t rows = dw_native(st->options + (d + t) * 8, 8);
        for (; j < end; ++j) buckets[j] = rt_dw_hash_ref(dw_native(ids + j * 8, 8), st->cfg.hash_seed, rows);
    }
    if (st->uhm_cells) {
        const uint8_t *prefix = dw_input(st, h, RT_DW_UHM_LENGTHS);
        const int64_t *events = (const void *)dw_input(st, h, RT_DW_UHM_IDS);
        int64_t *out = (void *)(uintptr_t)v->d_uhm_ids;
        size_t len = st->cfg.uhm_max_len;
        for (size_t i = 0; i < st->uhm_rows; ++i) {
            size_t start = dw_native(prefix + i * 8, 8), end = dw_native(prefix + (i + 1) * 8, 8);
            rt_dw_uhm_ref(out + i * len, len, events + start, end - start);
        }
    }
    memcpy((void *)(uintptr_t)v->d_labels, dw_input(st, h, RT_DW_LABELS), st->labels * 4);
    memcpy((void *)(uintptr_t)v->d_weights, dw_input(st, h, RT_DW_WEIGHTS), st->labels * 4);
}

static void dw_notify(rt_dw_stream_t *st) { pthread_cond_broadcast(&st->change); }

/* Called under the mutex. Closing the writer wakes every poller even if
 * the source has not delivered any bytes or still owns its write end. */
static void dw_stop(rt_dw_stream_t *st) {
    st->stopping = true;
    if (st->cancel[1] >= 0) { close(st->cancel[1]); st->cancel[1] = -1; }
    dw_notify(st);
}

static void *dw_produce(void *arg) {
    rt_dw_stream_t *st = arg;
    rt_dw_source_t *src = &st->source;
    bool nonempty = false;
    int rc = RT_DW_STOPPED;
    pthread_mutex_lock(&st->mutex);
    while (!st->stopping) {
        if (st->produced - st->host_done == RT_DW_HOST_SLOTS) {
            pthread_cond_wait(&st->change, &st->mutex);
            continue;
        }
        if (st->produced == UINT64_MAX) { rc = RT_DW_LIMIT; break; }
        DwHost *h = &st->host[st->produced % RT_DW_HOST_SLOTS];
        pthread_mutex_unlock(&st->mutex);
        const uint8_t *frame = NULL;
        size_t len = 0;
        rc = src->read_batch(src->ctx, st->scratch, st->cfg.max_frame_bytes, st->cancel[0], &frame, &len);
        if (rc == RT_DW_EOF && nonempty && st->cfg.repeat) {
            rc = src->rewind(src->ctx);
            nonempty = false;
            pthread_mutex_lock(&st->mutex);
            if (rc == RT_DW_OK) continue;
            if (rc > 0) rc = RT_DW_IO;
            break;
        }
        if (rc == RT_DW_OK) rc = dw_decode(st, h, frame, len);
        else if (rc > 0 && rc != RT_DW_EOF) rc = RT_DW_IO;
        pthread_mutex_lock(&st->mutex);
        if (rc != RT_DW_OK || st->stopping) break;
        nonempty = true;
        ++st->produced;
        dw_notify(st);
    }
    st->input_status = st->stopping ? RT_DW_STOPPED : rc;
    st->input_ended = true;
    dw_notify(st);
    pthread_mutex_unlock(&st->mutex);
    return NULL;
}

static void *dw_upload(void *arg) {
    rt_dw_stream_t *st = arg;
    bool gpu = st->cfg.backend == RT_DW_CUDA;
    int rc = RT_DW_OK;
    if (!gpu && fesetenv(FE_DFL_ENV)) rc = RT_DW_INVALID;
    bool bound = gpu && !st->cu.cuCtxPushCurrent(st->cu.ctx);
    if (gpu && !bound) rc = RT_DW_CUDA_ERROR;
    pthread_mutex_lock(&st->mutex);
    while (rc == RT_DW_OK && !st->stopping) {
        DwOutput *o = &st->output[st->published % RT_DW_SLAB_SLOTS];
        if (st->host_done == st->produced && st->input_ended) { rc = st->input_status; break; }
        if (st->host_done == st->produced || o->state != OUT_FREE) {
            pthread_cond_wait(&st->change, &st->mutex);
            continue;
        }
        DwHost *h = &st->host[st->host_done % RT_DW_HOST_SLOTS];
        o->state = OUT_FILL;
        pthread_mutex_unlock(&st->mutex);
        dw_bind_view(st, o, h, st->published);
        if (gpu) rc = dw_cuda_submit(st, h, o);
        else dw_cpu_transform(st, h, &o->view);
        pthread_mutex_lock(&st->mutex);
        if (rc != RT_DW_OK) break;
        o->state = OUT_READY;
        ++st->published;
        /* The ready event was recorded before publication. Only this worker
         * waits for DMA, and only to return the pinned storage to the reader. */
        if (gpu) {
            pthread_mutex_unlock(&st->mutex);
            rc = st->cu.cuEventSynchronize(st->cu.input_done) ? RT_DW_CUDA_ERROR : RT_DW_OK;
            pthread_mutex_lock(&st->mutex);
        }
        ++st->host_done;
        dw_notify(st);
    }
    if (bound) {
        CUcontext ctx;
        if (st->cu.cuCtxPopCurrent(&ctx)) rc = RT_DW_CUDA_ERROR;
    }
    if (st->final_status == RT_DW_OK) st->final_status = rc == RT_DW_OK ? RT_DW_STOPPED : rc;
    st->finished = true;
    dw_stop(st);
    pthread_mutex_unlock(&st->mutex);
    return NULL;
}

static int dw_cancel_pipe(int fds[2]) {
#ifdef __linux__
    return pipe2(fds, O_CLOEXEC);
#else
    if (pipe(fds)) return -1;
    if (fcntl(fds[0], F_SETFD, FD_CLOEXEC) == 0 && fcntl(fds[1], F_SETFD, FD_CLOEXEC) == 0) return 0;
    close(fds[0]); close(fds[1]);
    fds[0] = fds[1] = -1;
    return -1;
#endif
}

static void dw_cuda_free_faulted(rt_dw_stream_t *st, bool copy_drained) {
    DwCuda *cu = &st->cu;
    if (copy_drained) {
        bool slabs_in_flight = false;
        for (unsigned i = 0; i < RT_DW_SLAB_SLOTS; ++i) {
            DwOutput *o = &st->output[i];
            if (o->state == OUT_FAULTED) {
                slabs_in_flight = true;
            } else if (o->released && o->consumed && cu->cuEventSynchronize &&
                       cu->cuEventSynchronize(o->consumed)) {
                slabs_in_flight = true;
            } else {
                if (o->ready && cu->cuEventDestroy) cu->cuEventDestroy(o->ready);
                if (o->consumed && cu->cuEventDestroy) cu->cuEventDestroy(o->consumed);
            }
        }
        if (cu->input_done && cu->cuEventDestroy) cu->cuEventDestroy(cu->input_done);
        if (cu->copy && cu->cuStreamDestroy) cu->cuStreamDestroy(cu->copy);
        if (cu->options && cu->cuMemFree) cu->cuMemFree(cu->options);
        if (cu->stage && cu->cuMemFree) cu->cuMemFree(cu->stage);
        if (!slabs_in_flight && cu->slabs && cu->cuMemFree) cu->cuMemFree(cu->slabs);
        if (st->host_ring && cu->cuMemFreeHost) cu->cuMemFreeHost(st->host_ring);
        if (cu->module && cu->cuModuleUnload) cu->cuModuleUnload(cu->module);
    }
    dlclose(cu->lib);
}

static void dw_free_stream(rt_dw_stream_t *st, bool copy_drained) {
    if (st->cu.lib) {
        if (st->cuda_faulted) dw_cuda_free_faulted(st, copy_drained);
        else dw_cuda_free(st);
    } else free(st->host_ring);
    free(st->cpu_slabs);
    free(st->indices);
    free(st->scratch);
    free(st->options);
    if (st->cancel[0] >= 0) close(st->cancel[0]);
    if (st->cancel[1] >= 0) close(st->cancel[1]);
    pthread_cond_destroy(&st->change);
    pthread_mutex_destroy(&st->mutex);
    free(st);
}

static void dw_free(rt_dw_stream_t *st) { dw_free_stream(st, false); }

int rt_dw_stream_create(rt_dw_stream_t **out, rt_dw_source_t source, const rt_dw_stream_config_t *config) {
    if (!out) return RT_DW_INVALID;
    *out = NULL;
    if (!config || !source.read_batch || (config->repeat && !source.rewind)) return RT_DW_INVALID;
    rt_dw_stream_t *st = calloc(1, sizeof(*st));
    if (!st) return RT_DW_NOMEM;
    st->cancel[0] = st->cancel[1] = -1;
    if (pthread_mutex_init(&st->mutex, NULL)) { free(st); return RT_DW_IO; }
    if (pthread_cond_init(&st->change, NULL)) { pthread_mutex_destroy(&st->mutex); free(st); return RT_DW_IO; }
    st->cfg = *config;
    st->source = source;
    int rc = dw_plan(st, config);
    if (rc == RT_DW_OK && dw_cancel_pipe(st->cancel)) rc = RT_DW_IO;
    if (rc == RT_DW_OK) rc = dw_setup_host(st);
    if (rc == RT_DW_OK && config->backend != RT_DW_CPU) {
        rc = dw_cuda_open(&st->cu);
        if (rc == RT_DW_OK) {
            st->cfg.backend = RT_DW_CUDA;
            rc = dw_cuda_setup(st);
        } else if (rc == RT_DW_UNAVAILABLE && config->backend == RT_DW_AUTO) rc = RT_DW_OK;
    }
    if (rc == RT_DW_OK && st->cfg.backend != RT_DW_CUDA) {
        st->cfg.backend = RT_DW_CPU;
        st->host_ring = aligned_alloc(DW_ALIGN, st->input_layout.bytes * RT_DW_HOST_SLOTS);
        st->cpu_slabs = aligned_alloc(DW_ALIGN, st->output_layout.bytes * RT_DW_SLAB_SLOTS);
        if (!st->host_ring || !st->cpu_slabs) rc = RT_DW_NOMEM;
    }
    if (rc != RT_DW_OK) { dw_free(st); return rc; }
    for (unsigned i = 0; i < RT_DW_HOST_SLOTS; ++i)
        st->host[i].data = (uint8_t *)st->host_ring + st->input_layout.bytes * i;
    for (unsigned i = 0; i < RT_DW_SLAB_SLOTS; ++i) {
        uint64_t base = st->cu.slabs ? st->cu.slabs : (uintptr_t)st->cpu_slabs;
        st->output[i].view.base = base + st->output_layout.bytes * i;
        st->output[i].view.bytes = st->output_layout.bytes;
        st->output[i].view.backend = st->cfg.backend;
    }
    *out = st;
    return RT_DW_OK;
}

int rt_dw_stream_start(rt_dw_stream_t *st) {
    if (!st) return RT_DW_INVALID;
    pthread_mutex_lock(&st->mutex);
    bool invalid = st->started || st->stopping;
    pthread_mutex_unlock(&st->mutex);
    if (invalid) return RT_DW_INVALID;
    if (pthread_create(&st->producer, NULL, dw_produce, st)) return RT_DW_IO;
    st->have_producer = true;
    if (pthread_create(&st->uploader, NULL, dw_upload, st)) {
        pthread_mutex_lock(&st->mutex);
        dw_stop(st);
        pthread_mutex_unlock(&st->mutex);
        pthread_join(st->producer, NULL);
        st->have_producer = false;
        return RT_DW_IO;
    }
    st->have_uploader = st->started = true;
    return RT_DW_OK;
}

int rt_dw_stream_acquire_gpu_batch(rt_dw_stream_t *st, uint64_t stream, rt_dw_gpu_slab_t *out) {
    if (!st || !out || !st->started || (stream && st->cfg.backend != RT_DW_CUDA)) return RT_DW_INVALID;
    int lock = pthread_mutex_trylock(&st->mutex);
    if (lock) return lock == EBUSY ? RT_DW_AGAIN : RT_DW_IO;
    int rc = RT_DW_AGAIN;
    if (st->cuda_faulted) rc = RT_DW_CUDA_ERROR;
    else if (st->acquired != st->published) {
        DwOutput *o = &st->output[st->acquired % RT_DW_SLAB_SLOTS];
        CUstream compute = (CUstream)(uintptr_t)stream;
        if (st->cu.lib && st->cu.cuStreamWaitEvent(compute, o->ready, 0)) rc = RT_DW_CUDA_ERROR;
        else {
            o->compute = compute;
            o->state = OUT_LEASED;
            ++st->acquired;
            *out = o->view;
            rc = RT_DW_OK;
        }
    } else if (st->finished) rc = st->final_status;
    pthread_mutex_unlock(&st->mutex);
    return rc;
}

int rt_dw_stream_release_gpu_batch(rt_dw_stream_t *st, const rt_dw_gpu_slab_t *slab) {
    if (!st || !slab || !st->started) return RT_DW_INVALID;
    pthread_mutex_lock(&st->mutex);
    DwOutput *o = &st->output[slab->sequence % RT_DW_SLAB_SLOTS];
    int rc = RT_DW_INVALID;
    if (o->state == OUT_LEASED && o->view.sequence == slab->sequence && o->view.base == slab->base) {
        if (st->cu.lib && st->cu.cuEventRecord(o->consumed, o->compute)) {
            st->cuda_faulted = true;
            o->released = false;
            o->state = OUT_FAULTED;
            st->final_status = RT_DW_CUDA_ERROR;
            dw_stop(st);
            rc = RT_DW_CUDA_ERROR;
        } else {
            o->released = true;
            o->state = OUT_FREE;
            dw_notify(st);
            rc = RT_DW_OK;
        }
    }
    pthread_mutex_unlock(&st->mutex);
    return rc;
}

int rt_dw_stream_destroy(rt_dw_stream_t *st) {
    if (!st) return RT_DW_INVALID;
    pthread_mutex_lock(&st->mutex);
    bool faulted = st->cuda_faulted;
    bool ctx_ok = true;
    if (st->cu.lib) {
        CUcontext cur = NULL;
        if (st->cu.cuCtxGetCurrent(&cur) || cur != st->cu.ctx) {
            if (!faulted) {
                pthread_mutex_unlock(&st->mutex);
                return RT_DW_INVALID;
            }
            ctx_ok = false;
        }
    }
    for (unsigned i = 0; i < RT_DW_SLAB_SLOTS; ++i) {
        if (st->output[i].state == OUT_LEASED) { pthread_mutex_unlock(&st->mutex); return RT_DW_BUSY; }
    }
    dw_stop(st);
    pthread_mutex_unlock(&st->mutex);
    if (st->have_producer) pthread_join(st->producer, NULL);
    if (st->have_uploader) pthread_join(st->uploader, NULL);
    int rc = RT_DW_OK;
    bool copy_drained = false;
    if (st->cu.lib) {
        if (faulted) {
            rc = RT_DW_CUDA_ERROR;
            if (ctx_ok) copy_drained = !st->cu.copy || st->cu.cuStreamSynchronize(st->cu.copy) == CUDA_SUCCESS;
        } else {
            rc = dw_cuda_drain(st);
            if (rc != RT_DW_OK) {
                st->cuda_faulted = true;
                copy_drained = !st->cu.copy || st->cu.cuStreamSynchronize(st->cu.copy) == CUDA_SUCCESS;
            }
        }
    }
    if (st->source.close) st->source.close(st->source.ctx);
    dw_free_stream(st, copy_drained);
    return rc;
}
