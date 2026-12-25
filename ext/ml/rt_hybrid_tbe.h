#ifndef ALIEN_ML_RT_HYBRID_TBE_H
#define ALIEN_ML_RT_HYBRID_TBE_H

#include "rt_common.h"
#include "rt_cuda_streams.h"

/* One flattened table with CSR sum/mean bags. The mmap files contain raw native
 * f32/bf16 weights and optional f32 row accumulators, with no header. Exclusive
 * access to writable files is the caller's responsibility. FLUSH syncs both files,
 * but is not a crash-atomic checkpoint across two files. An anonymous accumulator
 * is session-local. Cache keys/slots never escape to clients. Pure-integer LRU/hash
 * cache management, CSR/dedup/victim/resolve/link/remap, create/batch/flush/stats
 * planning, verb parsing, and QComms split/schedule verification live in freestanding
 * Typed Alien-S (ext/ml/kernels/rt_hybrid_tbe_leaves.aln). */
#define HT_MAX_TABLES 64
#define HT_MAX_DIM 4096u
#define HT_MAX_BATCH 1048576u
#define HT_STAGE_LIMIT (256u * 1024u * 1024u)
#define HT_NIL UINT32_MAX
#define HT_QMAX RT_NCCL_PRECONNECT_MAX_WORLD

typedef struct {
    char *code, *msg;
    size_t size;
} HtError;

typedef struct HtRow {
    uint64_t key; /* UINT64_MAX denotes unused; never a backing row id */
    uint32_t prev, next, chain, chain_prev, bucket;
    uint8_t dirty, pinned;
    uint16_t pad;
} HtRow;

typedef struct {
    uint64_t hits, misses, evictions, writes;
    uint32_t cap, buckets, head, tail;
} HtMeta;

typedef struct {
    void *ptr;
    size_t bytes;
    bool file;
    int fd;
    dev_t dev;
    ino_t ino;
} HtMap;

typedef struct {
    uint64_t id, rows;
    HtMeta meta;
    uint32_t dim, stride, weight_bytes;
    bool bf16, readonly, pending;
    HtMap weights, accum;
    HtRow *slots;
    uint32_t *hash;
    void *cpu_cache, *stage;
    size_t stage_bytes;
    CUdeviceptr gpu_cache, gpu_stage;
    CUevent ready;
} HtTable;

typedef struct HtState {
    uint64_t serial;
    HtTable tables[HT_MAX_TABLES];
    CUmodule module;
    CUfunction scatter, gather, fwd, bwd;
    CUstream transfer, index_stream, dense_stream;
    CUevent producer, indices_ready;
    void *indices;
    size_t index_bytes;
    CUresult (*event_query)(CUevent);
} HtState;

typedef struct {
    uint64_t key;
    uint32_t slot, head, miss, pad;
    uint64_t pad2;
} HtUnique;

typedef struct {
    uint32_t n, bags, used, misses;
    HtUnique *unique, s_unique[16];
    uint32_t *storage, *offsets, *refs, s_storage[64];
} HtBatch;

typedef struct {
    int64_t verb, err, arg_err;
    uint64_t u0, u1, u2, u3, u4, u5, u6, u7, flags;
} HtCmd;

typedef struct {
    uint64_t send[HT_QMAX], recv[HT_QMAX];
} HtSplits;

typedef enum {
    HT_PREFETCH, HT_FWD, HT_BWD_ADAGRAD, HT_FREE, HT_STATS, HT_SYNC, HT_FLUSH, /* table verbs */
    HT_CREATE, HT_DENSE, HT_QCOMMS, HT_UNKNOWN
} HtVerb;

/* Layouts and constants shared with rt_hybrid_tbe_leaves.aln. */
#define HT_AT(type, field, off) (offsetof(type, field) == (off))
_Static_assert(sizeof(HtRow) == 32 && HT_AT(HtRow, key, 0) && HT_AT(HtRow, prev, 8) && HT_AT(HtRow, next, 12) &&
               HT_AT(HtRow, chain, 16) && HT_AT(HtRow, chain_prev, 20) && HT_AT(HtRow, bucket, 24) &&
               HT_AT(HtRow, dirty, 28) && HT_AT(HtRow, pinned, 29) && HT_AT(HtRow, pad, 30), "HtRow ABI");
_Static_assert(sizeof(HtMeta) == 48 && HT_AT(HtMeta, hits, 0) && HT_AT(HtMeta, misses, 8) &&
               HT_AT(HtMeta, evictions, 16) && HT_AT(HtMeta, writes, 24) && HT_AT(HtMeta, cap, 32) &&
               HT_AT(HtMeta, buckets, 36) && HT_AT(HtMeta, head, 40) && HT_AT(HtMeta, tail, 44), "HtMeta ABI");
_Static_assert(sizeof(HtUnique) == 32 && HT_AT(HtUnique, key, 0) && HT_AT(HtUnique, slot, 8) &&
               HT_AT(HtUnique, head, 12) && HT_AT(HtUnique, miss, 16) && HT_AT(HtUnique, pad2, 24) &&
               sizeof(HtSplits) == 256 && HT_AT(HtSplits, recv, 128), "HtUnique/HtSplits ABI");
_Static_assert(sizeof(HtCmd) == 96 && HT_AT(HtCmd, verb, 0) && HT_AT(HtCmd, err, 8) && HT_AT(HtCmd, arg_err, 16) &&
               HT_AT(HtCmd, u0, 24) && HT_AT(HtCmd, u7, 80) && HT_AT(HtCmd, flags, 88), "HtCmd ABI");
_Static_assert(HT_NIL == 4294967295u && HT_QMAX == 16 && RT_MAX_SLOT_BYTES == UINT64_C(68719476736) &&
               RT_POOL_MAX_THREADS == 16 && DT_I32 == 2 && DT_I64 == 4 && DT_BF16 == 8 && DT_U8 == 9 &&
               HT_BWD_ADAGRAD == 2 && HT_CREATE == 7 && HT_UNKNOWN == 10, "hybrid leaf constants");
#undef HT_AT

/* Buffers are passed as (pointer, byte length). HT_OBJ takes any side-effect free object. */
#ifdef ALIEN_ML_HAVE_W7B_LEAVES
extern int64_t ht_as_parse_cmd(const void *, int64_t, const void *, int64_t, int64_t, void *, int64_t);
extern int64_t ht_as_geom(int64_t, int64_t, int64_t, int64_t);
extern int64_t ht_as_find_table(const void *, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t ht_as_plan_batch(int64_t, int64_t, int64_t, void *, int64_t);
extern int64_t ht_as_stats_bytes(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                                 void *, int64_t);
extern int64_t ht_as_slots_init(void *, int64_t, void *, int64_t, void *, int64_t, int64_t, int64_t);
extern int64_t ht_as_prepare_batch(const void *, int64_t, const void *, int64_t, const void *, int64_t, const void *,
                                   int64_t, void *, int64_t, void *, int64_t, void *, int64_t);
extern int64_t ht_as_reserve_victims(void *, int64_t, const void *, int64_t, void *, int64_t, void *, int64_t, int64_t);
extern int64_t ht_as_resolve_commit(void *, int64_t, void *, int64_t, void *, int64_t, const void *, int64_t, int64_t,
                                    int64_t);
extern int64_t ht_as_dirty_op(int64_t, void *, int64_t, void *, int64_t, void *, int64_t, int64_t, int64_t);
extern int64_t ht_as_build_work(int64_t, int64_t, const void *, int64_t, const void *, int64_t, void *, int64_t, void *,
                                int64_t, int64_t, int64_t, int64_t);
extern int64_t ht_as_parse_splits(const void *, int64_t, int64_t, int64_t, int64_t, void *, int64_t, void *, int64_t);
extern int64_t ht_as_verify_qschedule(const void *, int64_t, int64_t);
#else
#error "ext/ml/rt_hybrid_tbe.h requires -DALIEN_ML_HAVE_W7B_LEAVES + rt_hybrid_tbe_leaves.o"
#endif
#define HT_OBJ(x) &(x), (int64_t)sizeof(x)
#define HT_SLOTS(t) (t)->slots, (int64_t)(t)->meta.cap * 32
#define HT_HASH(t) (t)->hash, (int64_t)(t)->meta.buckets * 4
#define HT_UNIQUE(b) (b)->unique, (int64_t)(b)->used * 32

static bool ht_fail(HtError e, const char *code, const char *msg) {
    return strcpy(e.code, code), snprintf(e.msg, e.size, "%s", msg), false;
}

static bool ht_cuda_error(HtError e, const char *op, CUresult code) {
    return strcpy(e.code, "ERR_CUDA"), snprintf(e.msg, e.size, "%s failed: %d", op, (int)code), false;
}

static bool ht_open_map(const RtState *st, HtMap *m, const char *path, size_t bytes, bool ro, HtError e) {
    struct stat sb = {0};
    int fd = -1;
    bool file = strcmp(path, "-") != 0;
    if (file) {
        RtPathRef ref;
        const char *code = NULL, *msg = NULL;
        if (!rt_pg_resolve(st, path, !ro, &ref, &code, &msg)) return ht_fail(e, code, msg);
        fd = openat(ref.dirfd, ref.leaf,
                    (ro ? O_RDONLY : O_RDWR) | O_CLOEXEC | O_NONBLOCK | (ref.unsafe ? 0 : O_NOFOLLOW));
        rt_pg_release(&ref);
        if (fd < 0) return ht_fail(e, "ERR_IO", "cannot open hybrid backing file");
        if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode) || sb.st_size < 0 || (uint64_t)sb.st_size < bytes)
            return close(fd), ht_fail(e, "ERR_IO", "hybrid backing must be a regular file of the requested size");
        if (!ro && !ref.unsafe && sb.st_uid != geteuid())
            return close(fd), ht_fail(e, "ERR_INVALID_ARG", RT_PG_MSG_REPLACE);
    }
    void *p = mmap(NULL, bytes, ro ? PROT_READ : PROT_READ | PROT_WRITE,
                   file ? MAP_SHARED : MAP_PRIVATE | MAP_ANONYMOUS, fd, 0);
    if (p == MAP_FAILED) {
        if (file) close(fd);
        return ht_fail(e, "ERR_IO", "cannot map hybrid backing");
    }
    if (file) (void)madvise(p, bytes, MADV_RANDOM);
    *m = (HtMap){p, bytes, file, fd, sb.st_dev, sb.st_ino};
    return true;
}

static void ht_close_map(HtMap *m) {
    if (m->ptr) (void)munmap(m->ptr, m->bytes);
    if (m->file) close(m->fd);
}

/* mmap may zero-fill reads or lose writes past EOF within the last page
 * without raising SIGBUS. Check the original inode, not its current path. */
static bool ht_backing_extent(const HtTable *t, HtError e) {
    for (int i = 0; i < 2; ++i) {
        const HtMap *m = i ? &t->accum : &t->weights;
        struct stat sb;
        if (m->file && (fstat(m->fd, &sb) != 0 || sb.st_size < 0 || (uint64_t)sb.st_size < m->bytes))
            return ht_fail(e, "ERR_IO", "hybrid backing was shortened or cannot be stat'ed");
    }
    return true;
}

/* Only mmap copies enter the per-thread signal guard. Never expose a mapped
 * pointer to CUDA or retain a cache pointer to a possibly truncated file. */
static bool ht_copy_backing(void *dst, const void *src, const HtMap *m, size_t n, HtError e) {
    if (!m->file) return memcpy(dst, src, n), true;
    return rt_memcpy_sigbus_guarded(dst, src, n) || ht_fail(e, "ERR_IO", "hybrid backing I/O fault (SIGBUS)");
}

/* Only active NCCL groups can impose a deadline. Returns the longest one, or 0 without any. */
static int64_t ht_nccl_limit(void) {
    int64_t limit = 0;
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        const RtDistGroup *pg = &g_dist_groups[i];
        if (!pg->active || !pg->is_nccl || rt_dist_group_foreign(i)) continue;
        if (limit < 5000) limit = 5000;
        if (limit < pg->timeout_ms) limit = pg->timeout_ms;
    }
    return limit;
}

/* Wait for the recorded event, not later work on the stream. Queued compute
 * alone may take longer than any collective deadline. */
static bool ht_wait_event(RtState *st, CUevent event, const char *op, HtError e) {
    int64_t limit = ht_nccl_limit();
    CUresult r;
    if (!limit) r = st->cu.cuEventSynchronize(event);
    else {
        int64_t start = dist_now_ms();
        limit = rt_nccl_timeout_override(limit);
        for (unsigned poll = 0; (r = st->hybrid_tbe_state->event_query(event)) == RT_CUDA_ERROR_NOT_READY; ++poll) {
            if (limit > 0 && dist_now_ms() - start >= limit) return ht_fail(e, "ERR_DIST_TIMEOUT", op);
            /* Small metadata DMAs usually complete before the first sleep. */
            if (poll >= 32) nanosleep(&(struct timespec){0, 50000L}, NULL);
        }
    }
    if (r == CUDA_SUCCESS) return true;
    st->poisoned = true;
    return ht_cuda_error(e, op, r);
}

static bool ht_stage_drain(RtState *st, HtTable *t, HtError e) {
    /* Poison can mean an enqueue succeeded but its final event record failed.
     * In that case ready may still name an older, completed transfer. */
    if (st->poisoned) return ht_fail(e, "ERR_SESSION_POISONED", "unsafe hybrid transfer state");
    if (t->pending && !ht_wait_event(st, t->ready, "hybrid cache transfer did not complete", e)) return false;
    t->pending = false;
    return true;
}

/* On failed CUDA teardown, never explicitly release memory potentially still used by DMA. Leave it owned by
 * the retiring CUDA context. Neither backing map is ever handed to CUDA. A fork child never calls the driver. */
static void ht_release(RtState *st, HtTable *t, bool child) {
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (!st->is_cuda) free(t->stage);
    else if (cap_blocked && !child) {
        if (t->stage) (void)rt_cublas_defer_stuck_handle(t->stage);
    } else if (!child && st->cu.loaded && !st->poisoned && !t->pending) {
        RtCudaStreamsState *ss = st->streams_state;
        if (t->gpu_cache) (void)st->cu.cuMemFree_v2(t->gpu_cache);
        if (t->gpu_stage) (void)st->cu.cuMemFree_v2(t->gpu_stage);
        if (t->ready) (void)st->cu.cuEventDestroy_v2(t->ready);
        if (t->stage && ss && ss->cuMemFreeHost) (void)ss->cuMemFreeHost(t->stage);
    }
    ht_close_map(&t->weights);
    ht_close_map(&t->accum);
    free(t->cpu_cache);
    free(t->hash);
    free(t->slots);
    memset(t, 0, sizeof(*t));
}

/* Grow a host buffer (pinned under CUDA) and its optional device twin together. Failure keeps the old pair.
 * The caller has already completed every DMA that used them. A zero limit means unlimited. */
static bool ht_grow(RtState *st, void **host, CUdeviceptr *dev, size_t *have, size_t need, size_t limit, HtError e) {
    int64_t cap = ht_as_geom(0, *have, need, limit);
    if (cap <= 0) return !cap || ht_fail(e, "ERR_RANGE", "hybrid batch staging exceeds 256 MiB");
    void *p = NULL;
    if (!st->is_cuda) {
        if (!(p = realloc(*host, cap))) return ht_fail(e, "ERR_OOM", "cannot allocate hybrid staging buffer");
    } else {
        RtCudaStreamsState *ss = st->streams_state;
        CUdeviceptr d = 0;
        CUresult r = ss->cuMemHostAlloc(&p, cap, 0);
        if (r != CUDA_SUCCESS) return ht_cuda_error(e, "hybrid pinned allocation", r);
        if (dev && (r = st->cu.cuMemAlloc_v2(&d, cap)) != CUDA_SUCCESS)
            return (void)ss->cuMemFreeHost(p), ht_cuda_error(e, "hybrid device staging allocation", r);
        if (dev && *dev) (void)st->cu.cuMemFree_v2(*dev);
        if (*host) (void)ss->cuMemFreeHost(*host);
        if (dev) *dev = d;
    }
    *host = p;
    *have = cap;
    return true;
}

static bool ht_stage_grow(RtState *st, HtTable *t, size_t bytes, HtError e) {
    if (t->pending) return ht_fail(e, "ERR_CUDA", "cannot grow in-flight hybrid staging");
    return ht_grow(st, &t->stage, &t->gpu_stage, &t->stage_bytes, bytes, HT_STAGE_LIMIT, e);
}

static uint8_t *ht_row(const HtTable *t, uint32_t slot) { return (uint8_t *)t->cpu_cache + (size_t)slot * t->stride; }

/* Backing writes can partially succeed, but no slot is retired/marked clean
 * until the entire operation succeeds. The cache stays authoritative on error. */
static bool ht_writeback(const HtTable *t, const HtRow *s, const uint8_t *src, HtError e) {
    return ht_copy_backing((uint8_t *)t->weights.ptr + s->key * t->weight_bytes, src, &t->weights, t->weight_bytes,
                           e) &&
           ht_copy_backing((float *)t->accum.ptr + s->key, src + t->stride - 4, &t->accum, 4, e);
}

/* Staging holds packed u32 slot IDs followed by tightly packed rows. One upload
 * of IDs, one gather launch and one pinned download serve the whole chunk. */
static bool ht_writeback_batch(RtState *st, HtTable *t, uint32_t count, HtError e) {
    if (!count || !st->is_cuda) return true;
    HtState *hs = st->hybrid_tbe_state;
    size_t ids_bytes = (size_t)count * 4;
    CUdeviceptr gpu_rows = t->gpu_stage + ids_bytes;
    const uint32_t *ids = t->stage;
    uint8_t *rows = (uint8_t *)t->stage + ids_bytes;
    void *params[] = {&t->gpu_cache, &t->gpu_stage, &gpu_rows, &t->stride};
    CUresult r = st->cu.cuMemcpyHtoDAsync_v2(t->gpu_stage, t->stage, ids_bytes, hs->transfer);
    if (r != CUDA_SUCCESS) return ht_cuda_error(e, "hybrid victim IDs upload", r);
    t->pending = true;
    r = st->cu.cuLaunchKernel(hs->gather, count, 1, 1, (unsigned)ht_as_geom(2, t->stride, 0, 0), 1, 1, 0, hs->transfer,
                              params, NULL);
    if (r == CUDA_SUCCESS) {
        st->cuda_launches++;
        r = st->cu.cuMemcpyDtoHAsync_v2(rows, gpu_rows, (size_t)count * t->stride, hs->transfer);
    }
    if (r == CUDA_SUCCESS) r = st->cu.cuEventRecord(t->ready, hs->transfer);
    if (r != CUDA_SUCCESS) {
        st->poisoned = true; /* DMA may still reference staging without a recorded fence. */
        return ht_cuda_error(e, "hybrid dirty gather/download", r);
    }
    if (!ht_stage_drain(st, t, e)) return false;
    for (uint32_t i = 0; i < count; ++i)
        if (!ht_writeback(t, &t->slots[ids[i]], rows + (size_t)i * t->stride, e)) return false;
    return true;
}

/* The plan is {rows per chunk, dirty rows capped at one chunk, staging bytes}. Growing
 * to the third makes every later chunk of at most `rows` dirty rows fit. */
static bool ht_flush_rows(RtState *st, HtTable *t, HtError e) {
    uint64_t plan[3] = {0};
    int64_t rows = ht_as_dirty_op(0, HT_SLOTS(t), HT_OBJ(t->meta), HT_OBJ(plan), t->stride, st->is_cuda);
    if (rows <= 0) return !rows || ht_fail(e, "ERR_INTERNAL", "hybrid dirty flush plan failed");
    if (!ht_backing_extent(t, e) || (st->is_cuda && !ht_stage_grow(st, t, plan[2], e))) return false;
    for (uint32_t cur = 0; cur < t->meta.cap;) {
        if (!st->is_cuda) {
            if (t->slots[cur].dirty && !ht_writeback(t, &t->slots[cur], ht_row(t, cur), e)) return false;
            ++cur;
            continue;
        }
        int64_t r = ht_as_dirty_op(1, HT_SLOTS(t), HT_OBJ(t->meta), t->stage, t->stage_bytes, cur, rows);
        if (r < 0) return ht_fail(e, "ERR_CUDA", "hybrid dirty chunk collection failed");
        cur = (uint32_t)(r >> 32);
        if (!ht_writeback_batch(st, t, (uint32_t)r, e)) return false;
    }
    return ht_backing_extent(t, e);
}

static bool ht_flush(RtState *st, HtTable *t, HtError e) {
    if (!ht_stage_drain(st, t, e) || !ht_flush_rows(st, t, e)) return false;
    if (!t->readonly) {
        bool w = !t->weights.file || msync(t->weights.ptr, t->weights.bytes, MS_SYNC) == 0;
        bool a = !t->accum.file || msync(t->accum.ptr, t->accum.bytes, MS_SYNC) == 0;
        if (!w || !a) return ht_fail(e, "ERR_IO", !w ? "cannot sync hybrid weights" : "cannot sync hybrid accumulator");
    }
    return ht_as_dirty_op(2, HT_SLOTS(t), HT_OBJ(t->meta), NULL, 0, 0, 0) == 0 ||
           ht_fail(e, "ERR_INTERNAL", "hybrid cache dirty clear failed");
}

/* A fork child frees host buffers, maps and fds without flushing dirty rows
 * to parent files or invoking any CUDA driver API. */
static void ht_teardown(RtState *st, bool child) {
    HtState *hs = st ? st->hybrid_tbe_state : NULL;
    if (!hs) return;
    char code[64], msg[256];
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck, pending = false;
    for (HtTable *t = hs->tables; t < hs->tables + HT_MAX_TABLES; ++t) {
        if (!t->id) continue;
        if (!child && !st->poisoned && (!st->is_cuda || (st->cu.loaded && !cap_blocked)))
            (void)ht_flush(st, t, (HtError){code, msg, sizeof(msg)});
        pending |= t->pending;
        ht_release(st, t, child);
    }
    /* Every table transfer was drained via its ready event above. Index
     * transfers wait before returning to the dispatcher, or poison it. */
    if (!child && st->is_cuda && st->cu.loaded && !st->poisoned && !cap_blocked && !pending) {
        RtCudaStreamsState *ss = st->streams_state;
        if (hs->indices && ss && ss->cuMemFreeHost) (void)ss->cuMemFreeHost(hs->indices);
        if (hs->producer) (void)st->cu.cuEventDestroy_v2(hs->producer);
        if (hs->indices_ready) (void)st->cu.cuEventDestroy_v2(hs->indices_ready);
        if (hs->index_stream) (void)st->cu.cuStreamDestroy_v2(hs->index_stream);
        if (hs->transfer) (void)st->cu.cuStreamDestroy_v2(hs->transfer);
        if (hs->module) (void)st->cu.cuModuleUnload(hs->module);
    } else if (!child && cap_blocked) {
        if (hs->indices) (void)rt_cublas_defer_stuck_handle(hs->indices);
        if (hs->module) (void)rt_cublas_defer_stuck_handle((void *)hs->module);
    }
    free(hs);
    st->hybrid_tbe_state = NULL;
}

static void ht_shutdown(RtState *st) { ht_teardown(st, false); }
static inline void rt_hybrid_tbe_fork_drop(RtState *st) { ht_teardown(st, true); }

/* IDs are device tensors and can be produced by any earlier RPC. A run of
 * dense GEMMs is known not to write i32/i64 slots. Every other potentially
 * mutating RPC invalidates this shortcut, including binary SHM uploads. */
static void ht_dense_invalidate(RtState *st) {
    if (st->hybrid_tbe_state) st->hybrid_tbe_state->dense_stream = NULL;
}

/* Fence just the producer prefix, not independent dense work after it.
 * The caller must join other streams' producers onto the active stream, as
 * for other tensor verbs. With a nonblocking user stream, the caller must
 * also ensure legacy-stream uploads have completed before using the IDs.
 * A stream-setting RPC invalidates the prefix. Host dedup needs index bytes
 * now, so wait only for the index DMA event. The offsets follow the IDs at `at`. */
static bool ht_read_indices(RtState *st, const RtSlot *ix, const RtSlot *os, size_t at, HtError e) {
    HtState *hs = st->hybrid_tbe_state;
    RtCudaStreamsState *ss = st->streams_state;
    if (!ht_grow(st, &hs->indices, NULL, &hs->index_bytes, at + (os ? os->nbytes : 0), 0, e)) return false;
    CUresult r = CUDA_SUCCESS;
    if (hs->dense_stream != st->cu.stream) r = st->cu.cuEventRecord(hs->producer, st->cu.stream);
    /* Do not wait for cache fills here: consumers use their own device wait
     * on the cache event, even when another stream produced the fill. */
    if (r == CUDA_SUCCESS) r = ss->cuStreamWaitEvent(hs->index_stream, hs->producer, 0);
    if (r == CUDA_SUCCESS && ix->nbytes)
        r = st->cu.cuMemcpyDtoHAsync_v2(hs->indices, ix->dev_ptr, ix->nbytes, hs->index_stream);
    if (r == CUDA_SUCCESS && os)
        r = st->cu.cuMemcpyDtoHAsync_v2((uint8_t *)hs->indices + at, os->dev_ptr, os->nbytes, hs->index_stream);
    if (r == CUDA_SUCCESS) r = st->cu.cuEventRecord(hs->indices_ready, hs->index_stream);
    if (r == CUDA_SUCCESS && ht_wait_event(st, hs->indices_ready, "hybrid index DMA did not complete", e)) return true;
    /* The source handles are still borrowed by DMA when a wait times out. */
    st->poisoned = true;
    return r == CUDA_SUCCESS ? false : ht_cuda_error(e, "hybrid index download", r);
}

static bool ht_index_slot(const RtState *st, const RtSlot *s, int64_t max, int64_t min) {
    return s && !s->is_mmap && !s->is_kv_pool && s->is_cuda == st->is_cuda &&
           (s->dtype == DT_I32 || s->dtype == DT_I64) && s->numel >= min && s->numel <= max;
}

static bool ht_prepare(RtState *st, HtTable *t, HtBatch *b, uint64_t ids, uint64_t offs, HtError e) {
    const RtSlot *ix = rt_lookup_handle(st, ids), *os = rt_lookup_handle(st, offs);
    if (!ht_index_slot(st, ix, HT_MAX_BATCH, 0) || (offs && !ht_index_slot(st, os, HT_MAX_BATCH + 1, 2)))
        return ht_fail(e, "ERR_INVALID_ARG", "hybrid ids and CSR offsets must be live i32/i64 tensors");
    b->n = (uint32_t)ix->numel;
    b->bags = os ? (uint32_t)os->numel - 1 : 0;
    uint64_t bp[6]; /* unique rows, scratch words, offsets/refs/hash word positions, hash buckets */
    if (ht_as_plan_batch(b->n, b->bags, t->meta.cap, HT_OBJ(bp)) != 0)
        return ht_fail(e, "ERR_INTERNAL", "hybrid batch plan failed");
    b->unique = bp[0] <= 16 ? b->s_unique : malloc(bp[0] * 32);
    b->storage = bp[1] <= 64 ? b->s_storage : malloc(bp[1] * 4);
    if (!b->unique || !b->storage) return ht_fail(e, "ERR_OOM", "cannot allocate hybrid CSR scratch");
    b->offsets = b->storage + bp[2];
    b->refs = b->storage + bp[3];
    memset(b->storage + bp[4], 0xff, bp[5] * 4);
    const void *indices = ix->host_ptr, *offsets = os ? os->host_ptr : NULL;
    if (st->is_cuda) {
        const RtCudaStreamsState *ss = st->streams_state;
        size_t at = (size_t)ht_as_geom(4, ix->nbytes, 0, 0);
        if (st->cu.stream == ss->comm_stream)
            return ht_fail(e, "ERR_INVALID_ARG", "hybrid batch requires an independent compute stream");
        if (b->n || os) {
            if (!ht_read_indices(st, ix, os, at, e)) return false;
            indices = st->hybrid_tbe_state->indices;
            offsets = (const uint8_t *)indices + at;
        }
    }
    uint64_t p[11] = {os != NULL, os && os->dtype == DT_I64, ix->dtype == DT_I64, b->n, b->bags, t->rows,
                      t->meta.cap, t->meta.buckets, bp[5], 1, 0};
    int64_t rc = ht_as_prepare_batch(indices, ix->nbytes, offsets, os ? os->nbytes : 0, HT_SLOTS(t), HT_HASH(t),
                                     b->unique, bp[0] * 32, b->storage, bp[1] * 4, HT_OBJ(p));
    if (rc == -1) return ht_fail(e, "ERR_INVALID_ARG", "hybrid CSR offsets must span the index buffer in order");
    if (rc == -2) return ht_fail(e, "ERR_RANGE", "hybrid row index is out of range");
    if (rc != 0) return ht_fail(e, "ERR_RANGE", "hybrid batch has more distinct rows than cache slots");
    b->used = (uint32_t)p[9];
    b->misses = (uint32_t)p[10];
    return true;
}

/* Finish every guarded copy before publishing replacements. Direct rows land in
 * the CPU cache, others in staging as {u32 slot, row}. */
static bool ht_gather(RtState *st, HtTable *t, HtBatch *b, bool direct, HtError e) {
    if (!ht_backing_extent(t, e)) return false;
    int64_t count =
        ht_as_reserve_victims(HT_SLOTS(t), HT_OBJ(t->meta), HT_UNIQUE(b), t->stage, t->stage_bytes, b->used);
    if (count < 0)
        return ht_fail(e, st->is_cuda ? "ERR_CUDA" : "ERR_INTERNAL", "hybrid cache victim reservation failed");
    if (!ht_writeback_batch(st, t, (uint32_t)count, e)) return false;
    size_t pad = t->stride - t->weight_bytes - (t->readonly ? 0u : 4u);
    uint8_t *dst = t->stage;
    for (const HtUnique *u = b->unique; u < b->unique + b->used; ++u) {
        if (!u->miss) continue;
        const HtRow *victim = &t->slots[u->slot];
        uint8_t *row = direct ? ht_row(t, u->slot) : dst + 4;
        if (!st->is_cuda && victim->dirty && !ht_writeback(t, victim, ht_row(t, u->slot), e)) return false;
        if (pad) memset(row + t->weight_bytes, 0, pad);
        if (!ht_copy_backing(row, (uint8_t *)t->weights.ptr + u->key * t->weight_bytes, &t->weights, t->weight_bytes,
                             e) ||
            (!t->readonly && !ht_copy_backing(row + t->stride - 4, (float *)t->accum.ptr + u->key, &t->accum, 4, e)))
            return false;
        if (direct) continue;
        memcpy(dst, &u->slot, 4);
        dst += 4 + t->stride;
    }
    return ht_backing_extent(t, e);
}

/* Pure-Alien PTX overlay (rt_hybrid_tbe_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_hybrid_tbe.aln
 * (PTX 7.0, sm_80; ht_scatter, ht_gather, ht_fwd, ht_bwd; zero .local). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_hybrid_tbe_ptx.h"
#else
static const char ht_ptx[] = "";
#endif

static bool ht_cuda_init(RtState *st, HtState *hs, HtError e) {
    RtCudaStreamsState *ss = rt_streams_ensure(st, e.code, e.msg, e.size);
    if (!ss) return false;
    if (!hs->event_query && st->cu.dl_handle)
        rt_streams_load_opt_sym(st->cu.dl_handle, "cuEventQuery", &hs->event_query);
    if (st->cu.is_mock || !hs->event_query || !ss->cuMemHostAlloc || !ss->cuMemFreeHost || !ss->cuStreamWaitEvent ||
        !st->cu.cuMemcpyHtoDAsync_v2 || !st->cu.cuMemcpyDtoHAsync_v2 || !st->cu.cuEventCreate ||
        !st->cu.cuEventRecord || !st->cu.cuEventDestroy_v2)
        return ht_fail(e, "ERR_UNSUPPORTED", "hybrid cache requires sm_80 CUDA with pinned DMA and events");
    if (hs->module) return true;
    CUresult r = CUDA_SUCCESS;
    if (!hs->transfer) r = st->cu.cuStreamCreate(&hs->transfer, RT_CU_STREAM_NON_BLOCKING);
    if (r == CUDA_SUCCESS && !hs->index_stream) r = st->cu.cuStreamCreate(&hs->index_stream, RT_CU_STREAM_NON_BLOCKING);
    if (r == CUDA_SUCCESS && !hs->producer) r = st->cu.cuEventCreate(&hs->producer, 2u);
    if (r == CUDA_SUCCESS && !hs->indices_ready) r = st->cu.cuEventCreate(&hs->indices_ready, 2u);
    if (r != CUDA_SUCCESS) return ht_cuda_error(e, "hybrid transfer stream or events", r);
    static const char *const names[] = {"ht_scatter", "ht_gather", "ht_fwd", "ht_bwd"};
    CUfunction *fns[] = {&hs->scatter, &hs->gather, &hs->fwd, &hs->bwd};
    r = st->cu.cuModuleLoadDataEx(&hs->module, ht_ptx, 0, NULL, NULL);
    for (int i = 0; r == CUDA_SUCCESS && i < 4; ++i) r = st->cu.cuModuleGetFunction(fns[i], hs->module, names[i]);
    if (r == CUDA_SUCCESS) return true;
    if (hs->module) (void)st->cu.cuModuleUnload(hs->module);
    hs->module = NULL;
    return ht_cuda_error(e, "hybrid kernel load", r);
}

static bool ht_fill_gpu(RtState *st, HtState *hs, HtTable *t, HtBatch *b, HtError e) {
    /* Index DMA has already waited on the producer prefix. Cache compute
     * retires synchronously; only prior transfers can still own the slots. */
    CUresult r = st->cu.cuMemcpyHtoDAsync_v2(t->gpu_stage, t->stage, (size_t)b->misses * (4 + t->stride), hs->transfer);
    if (r != CUDA_SUCCESS) return ht_cuda_error(e, "hybrid DMA", r);
    t->pending = true;
    void *params[] = {&t->gpu_cache, &t->gpu_stage, &t->stride};
    r = st->cu.cuLaunchKernel(hs->scatter, b->misses, 1, 1, 128, 1, 1, 0, hs->transfer, params, NULL);
    if (r == CUDA_SUCCESS) {
        st->cuda_launches++;
        r = st->cu.cuEventRecord(t->ready, hs->transfer);
    }
    if (r == CUDA_SUCCESS) return true;
    /* Scatter may already have mutated existing slots, making rollback unsafe. */
    st->poisoned = true;
    return ht_cuda_error(e, "hybrid scatter or event", r);
}

static bool ht_resolve(RtState *st, HtTable *t, HtBatch *b, HtError e) {
    if (b->misses) {
        bool direct = !st->is_cuda && !t->weights.file && !t->accum.file;
        size_t rec = direct ? 4u : 4u + t->stride;
        if (!ht_stage_drain(st, t, e) || !ht_stage_grow(st, t, b->misses * rec, e) || !ht_gather(st, t, b, direct, e))
            return false;
        if (st->is_cuda && !ht_fill_gpu(st, st->hybrid_tbe_state, t, b, e)) return false;
        const uint8_t *src = t->stage;
        for (uint32_t i = 0, slot; !st->is_cuda && !direct && i < b->misses; ++i, src += rec) {
            memcpy(&slot, src, 4);
            if (slot >= t->meta.cap) return ht_fail(e, "ERR_INTERNAL", "hybrid CPU scatter slot out of range");
            memcpy(ht_row(t, slot), src + 4, t->stride);
        }
    }
    return ht_as_resolve_commit(HT_SLOTS(t), HT_HASH(t), HT_OBJ(t->meta), HT_UNIQUE(b), b->used, b->misses) == 0 ||
           ht_fail(e, st->is_cuda ? "ERR_CUDA" : "ERR_INTERNAL", "hybrid cache resolve commit failed");
}

/* One portable kernel set, instantiated at the widest useful step and at 4 lanes for short rows and tails.
 * Every lane keeps the scalar order and count of FP32 roundings. NaN payload selection is unspecified, as
 * between scalar builds on different ISAs. BF16 is widened and rounded with integers only, matching
 * rt_f32_to_bf16. Lanes with a +-0 gradient, even over signaling NaNs, keep their bits and raise no FP flag. */
#if defined(__AVX512F__) || defined(__clang__) /* Clang splits wide steps into native registers. */
#define HT_VBYTES 64
#elif defined(__AVX__)
#define HT_VBYTES 32
#else
#define HT_VBYTES 16
#endif
#define HT_LANES (HT_VBYTES / 4u)
#if defined(__clang__) /* GCC's default. Keeps a lane mask ahead of the arithmetic it guards. */
#define HT_FP_MAYTRAP _Pragma("clang fp exceptions(maytrap)")
#else
#define HT_FP_MAYTRAP
#endif
#if defined(__AVX512F__) /* GCC splits the generic 512-bit conversions into halves and has no masked store. */
#include <immintrin.h>
#define HT_WIDEN(h, type) ((type)_mm512_cvtepu16_epi32((__m256i)(h)))
#define HT_IDLE(g, n) (!_mm512_test_epi32_mask(_mm512_loadu_si512(g), _mm512_set1_epi32(0x7fffffff)))
#define HT_STORE(p, u, on) \
    _mm512_mask_cvtepi32_storeu_epi16(p, _mm512_test_epi32_mask((__m512i)(on), (__m512i)(on)), (__m512i)(u))
#else
#define HT_WIDEN __builtin_convertvector
#define HT_IDLE ht_idle
#define HT_STORE ht_blendV
#endif
static inline bool ht_idle(const float *g, size_t n) { /* n bytes of +-0 */
    uint64_t word, any = 0;
    for (size_t i = 0; i < n / 8; ++i) any |= (memcpy(&word, g + 2 * i, 8), word);
    return !(any & UINT64_C(0x7fffffff7fffffff));
}
#define HT_KERNELS(W, BYTES, WIDEN, IDLE, STORE)                                                                   \
    typedef float HtF##W __attribute__((vector_size(BYTES)));                                                      \
    typedef uint32_t HtU##W __attribute__((vector_size(BYTES)));                                                   \
    typedef uint16_t HtH##W __attribute__((vector_size(BYTES / 2)));                                               \
    static inline HtF##W ht_load##W(const void *p) {                                                               \
        HtF##W v;                                                                                                  \
        return memcpy(&v, p, sizeof(v)), v;                                                                        \
    }                                                                                                              \
    static inline HtF##W ht_row##W(const uint8_t *row, size_t d, bool bf16) {                                      \
        HtH##W h;                                                                                                  \
        if (!bf16) return ht_load##W(row + 4u * d);                                                                \
        memcpy(&h, row + 2u * d, sizeof(h));                                                                       \
        return (HtF##W)(WIDEN(h, HtU##W) << 16);                                                                   \
    }                                                                                                              \
    static inline void ht_put##W(void *p, HtF##W v) { memcpy(p, &v, sizeof(v)); }                                  \
    static inline void ht_grad##W(float *restrict sum, const float *src, float scale, uint32_t count) {            \
        HtF##W val = ht_load##W(src) * scale, acc = ht_load##W(sum);                                               \
        for (uint32_t j = 0; j < count; ++j) acc += val;                                                           \
        ht_put##W(sum, acc);                                                                                       \
    }                                                                                                              \
    static inline void ht_blend##W(uint8_t *p, HtU##W u, HtU##W on) {                                              \
        HtH##W old, h = __builtin_convertvector(u, HtH##W), mask = __builtin_convertvector(on, HtH##W);            \
        memcpy(&old, p, sizeof(old));                                                                              \
        old = (h & mask) | (old & ~mask);                                                                          \
        memcpy(p, &old, sizeof(old));                                                                              \
    }                                                                                                              \
    static inline void ht_step##W(uint8_t *row, size_t d, const float *g, bool bf16, float step) {                 \
        HT_FP_MAYTRAP                                                                                              \
        if (bf16 && IDLE(g + d, BYTES)) return;                                                                    \
        HtF##W grad = ht_load##W(g + d), w = ht_row##W(row, d, bf16);                                              \
        HtU##W active = (HtU##W)(grad != (HtF##W){0.0f});                                                          \
        HtU##W u = (HtU##W)((HtF##W)((HtU##W)w & active) - grad * step), hi = u >> 16;                             \
        HtU##W nan = (HtU##W)((u & 0x7fffffffu) > 0x7f800000u);                                                    \
        if (!bf16) ht_put##W(row + 4u * d, (HtF##W)((u & active) | ((HtU##W)w & ~active)));                        \
        else STORE(row + 2u * d, (((u + 0x7fffu + (hi & 1u)) >> 16) & ~nan) | ((hi | 0x40u) & nan), active);       \
    }
HT_KERNELS(V, HT_VBYTES, HT_WIDEN, HT_IDLE, HT_STORE)
HT_KERNELS(4, 16, __builtin_convertvector, ht_idle, ht_blend4)
/* Runs the wide and then the 4-lane form of a step from d, leaving at most three scalar lanes. */
#define HT_STEPS(d, dim, wide, narrow)                                                                             \
    for (; (d) + HT_LANES <= (dim); (d) += HT_LANES) wide;                                                         \
    for (; HT_LANES > 4 && (d) + 4 <= (dim); (d) += 4) narrow

static inline float ht_load_weight(const uint8_t *row, size_t d, bool bf16) {
    uint16_t b16;
    float v;
    return bf16 ? (memcpy(&b16, row + 2u * d, 2), rt_bf16_to_f32(b16)) : (memcpy(&v, row + 4u * d, 4), v);
}

static inline void ht_zero(float *dst, uint32_t dim) {
    uint32_t d = 0; /* With a size_t index GCC calls memset for every short row. */
    HT_STEPS(d, dim, ht_putV(dst + d, (HtFV){0}), ht_put4(dst + d, (HtF4){0}));
    for (; d < dim; ++d) dst[d] = 0.0f;
}

static inline void ht_add_row(float *restrict dst, const uint8_t *row, size_t dim, bool bf16) {
    size_t d = 0;
    HT_STEPS(d, dim, ht_putV(dst + d, ht_loadV(dst + d) + ht_rowV(row, d, bf16)),
             ht_put4(dst + d, ht_load4(dst + d) + ht_row4(row, d, bf16)));
    for (; d < dim; ++d) dst[d] += ht_load_weight(row, d, bf16);
}

/* Reuse the scaled gradient when every occurrence in a bag updates the
 * same row. Accumulate each occurrence separately, never multiply by count. */
static inline void ht_add_grad(float *restrict sum, const float *src, size_t dim, float scale, uint32_t count) {
    size_t d = 0;
    HT_STEPS(d, dim, ht_gradV(sum + d, src + d, scale, count), ht_grad4(sum + d, src + d, scale, count));
    for (; d < dim; ++d)
        for (uint32_t j = 0; j < count; ++j) sum[d] += src[d] * scale;
}

/* An ordinary finite, nonzero step multiplies in place of the scalar fallback. */
__attribute__((always_inline)) /* GCC -O2 -march=native otherwise emits a call per short row. */
static inline size_t ht_update(uint8_t *row, const float *g, size_t dim, bool bf16, float step) {
    HT_FP_MAYTRAP
    size_t d = 0;
    HT_STEPS(d, dim, ht_stepV(row, d, g, bf16, step), ht_step4(row, d, g, bf16, step));
    return d;
}

/* A row whose pooled gradient is all (+-)zero updates no weight, so it skips sqrtf and lr / denom:
 * computing them anyway raised FE_INVALID on a negative or -Inf stored accumulator and FE_OVERFLOW on
 * a subnormal eps, killing an FP-trapping daemon on a row it leaves untouched. The accumulator still
 * takes the (zero) mean square, as on CUDA. */
static void ht_bwd_row(const HtTable *t, uint8_t *row, const float *g, float lr, float eps) {
    HT_FP_MAYTRAP
    float ss = 0.0f, acc;
    bool active = false;
    for (size_t d = 0; d < t->dim; ++d) {
        ss += g[d] * g[d];
        active |= g[d] != 0.0f;
    }
    memcpy(&acc, row + t->stride - 4, 4);
    acc += ss * (1.0f / (float)t->dim);
    memcpy(row + t->stride - 4, &acc, 4);
    if (!active) return;
    float denom = sqrtf(acc) + eps;
    float step = lr / denom;
    bool fast = isfinite(step) && step != 0.0f;
    size_t d = !fast ? 0 : t->bf16 ? ht_update(row, g, t->dim, true, step) : ht_update(row, g, t->dim, false, step);
    for (; d < t->dim; ++d) {
        if (g[d] == 0.0f) continue;
        float v = ht_load_weight(row, d, t->bf16) - (fast ? g[d] * step : lr * (g[d] / denom));
        uint16_t b16 = t->bf16 ? rt_f32_to_bf16(v) : 0;
        if (t->bf16) memcpy(row + 2u * d, &b16, 2);
        else memcpy(row + 4u * d, &v, 4);
    }
}

typedef struct {
    const HtTable *t;
    const HtBatch *b;
    const uint32_t *links;
    float *io, lr, eps;
    int mean;
} HtCpu;

/* Each worker writes whole bags and reads only already-resident cache rows. */
static void ht_fwd_cpu(void *ctx, int tid, int nt) {
    const HtCpu *c = ctx;
    const HtBatch *b = c->b;
    size_t dim = c->t->dim;
    uint32_t last = b->bags * (unsigned)(tid + 1) / (unsigned)nt;
    for (uint32_t i = b->bags * (unsigned)tid / (unsigned)nt; i < last; ++i) {
        uint32_t beg = b->offsets[i], end = b->offsets[i + 1];
        size_t d = 0;
        float *dst = c->io + i * dim;
        ht_zero(dst, dim);
        for (uint32_t j = beg; j < end; ++j) {
            const uint8_t *row = ht_row(c->t, b->unique[b->refs[j]].slot);
            if (c->t->bf16) ht_add_row(dst, row, dim, true);
            else ht_add_row(dst, row, dim, false);
        }
        if (!c->mean || end - beg <= 1) continue;
        float inv = 1.0f / (float)(end - beg);
        HT_STEPS(d, dim, ht_putV(dst + d, ht_loadV(dst + d) * inv), ht_put4(dst + d, ht_load4(dst + d) * inv));
        for (; d < dim; ++d) dst[d] *= inv;
    }
}

/* Each worker owns disjoint cache slots. Keep the linked CSR order for every feature and the accumulator's
 * sum of squares in scalar order. One distinct row needs no links: its offsets encode the whole traversal. */
static void ht_bwd_cpu(void *ctx, int tid, int nt) {
    const HtCpu *c = ctx;
    const HtBatch *b = c->b;
    size_t dim = c->t->dim;
    uint32_t last = b->used * (unsigned)(tid + 1) / (unsigned)nt;
    float sum[HT_MAX_DIM];
    for (uint32_t i = b->used * (unsigned)tid / (unsigned)nt; i < last; ++i) {
        const HtUnique *u = &b->unique[i];
        ht_zero(sum, dim);
        for (uint32_t bag = 0; !c->links && bag < b->bags; ++bag) {
            uint32_t count = b->offsets[bag + 1] - b->offsets[bag];
            const float *src = c->io + (size_t)bag * dim;
            /* One occurrence adds the gradient as is: scaling by 1 would flush subnormals under FTZ. */
            if (count == 1) ht_add_row(sum, (const uint8_t *)src, dim, false);
            else if (count) ht_add_grad(sum, src, dim, c->mean ? 1.0f / (float)count : 1.0f, count);
        }
        for (uint32_t j = c->links ? u->head : HT_NIL; j != HT_NIL; j = c->links[2u * j + 1]) {
            uint32_t bag = c->links[2u * j];
            float scale = c->mean ? 1.0f / (float)(b->offsets[bag + 1] - b->offsets[bag]) : 1.0f;
            ht_add_grad(sum, c->io + (size_t)bag * dim, dim, scale, 1);
        }
        ht_bwd_row(c->t, ht_row(c->t, u->slot), sum, c->lr, c->eps);
        c->t->slots[u->slot].dirty = 1;
    }
}

/* Launch over remapped slot indices only. Readiness is a device-side wait;
 * synchronization at the end protects the temporary metadata allocation. */
static bool ht_compute_gpu(RtState *st, HtTable *t, HtBatch *b, HtCpu *c, const uint32_t *work, size_t bytes,
                           bool backward, HtError e) {
    HtState *hs = st->hybrid_tbe_state;
    RtCudaStreamsState *ss = st->streams_state;
    /* If a collective is queued before this cache event, don't enter an
     * unbounded cuStreamSynchronize waiting on a dead peer. */
    if (t->pending && ht_nccl_limit() && !ht_stage_drain(st, t, e)) return false;
    CUdeviceptr p = 0, io = (CUdeviceptr)(uintptr_t)c->io;
    size_t allocated = 0;
    if (!rt_cuda_alloc_dev(st, bytes, &p, &allocated))
        return ht_fail(e, "ERR_OOM", "cannot allocate hybrid device work buffer");
    CUresult r = st->cu.cuMemcpyHtoD_v2(p, work, bytes);
    if (r == CUDA_SUCCESS && t->pending) r = ss->cuStreamWaitEvent(st->cu.stream, t->ready, 0);
    if (r == CUDA_SUCCESS) {
        CUdeviceptr data = p + ((size_t)b->bags + 1) * 4, links = data + (size_t)b->used * 8;
        uint32_t half = t->bf16;
        void *bwd[] = {&t->gpu_cache, &p, &data, &links, &io, &t->stride, &t->dim, &half, &c->mean, &c->lr, &c->eps};
        void *fwd[] = {&t->gpu_cache, &p, &data, &io, &t->stride, &t->dim, &half, &c->mean};
        r = backward ? st->cu.cuLaunchKernel(hs->bwd, b->used, 1, 1, (unsigned)ht_as_geom(3, t->dim, 0, 0), 1, 1,
                                             t->dim * 4, st->cu.stream, bwd, NULL)
                     : st->cu.cuLaunchKernel(hs->fwd, b->bags, (t->dim + 127) / 128, 1, 128, 1, 1, 0, st->cu.stream,
                                             fwd, NULL);
        if (r == CUDA_SUCCESS) {
            st->cuda_launches++;
            r = rt_cuda_sync(st);
            if (r == CUDA_SUCCESS) t->pending = false;
        }
    }
    rt_cuda_free_dev(st, p, allocated);
    return r == CUDA_SUCCESS || ht_cuda_error(e, "hybrid CUDA compute", r);
}

/* The work buffer holds CSR offsets (CUDA only), then either forward slots or
 * {u32 slot, u32 head} per distinct row and {u32 bag, u32 next} per occurrence. */
static bool ht_compute(RtState *st, HtTable *t, HtBatch *b, HtCpu *c, bool backward, HtError e) {
    if (backward && b->used == 0) return true;
    size_t off = (size_t)b->bags + 1, words = off + (backward ? (size_t)(b->used + b->n) * 2 : b->n);
    uint32_t units = backward ? b->used : b->bags, *work = NULL;
    bool ok = true;
    if (st->is_cuda || (backward && b->used > 1)) {
        if (!(work = malloc(words * 4))) return ht_fail(e, "ERR_OOM", "cannot allocate hybrid compute scratch");
        ok = ht_as_build_work(backward, st->is_cuda, b->offsets, off * 4, b->refs, (int64_t)b->n * 4, HT_UNIQUE(b),
                              work, words * 4, b->bags, b->n, b->used) == 0 ||
             ht_fail(e, "ERR_INTERNAL", "hybrid compute work build failed");
        if (backward) c->links = work + off + 2u * b->used;
    }
    if (ok && st->is_cuda) ok = ht_compute_gpu(st, t, b, c, work, words * 4, backward, e);
    else if (ok)
        rt_pool_run(&st->pool, (int)ht_as_geom(1, (uint64_t)(b->n + units) * t->dim, units, 0),
                    backward ? ht_bwd_cpu : ht_fwd_cpu, c);
    free(work);
    if (ok && backward && st->is_cuda &&
        ht_as_dirty_op(3, HT_SLOTS(t), HT_OBJ(t->meta), HT_UNIQUE(b), b->used, 0) != 0)
        return ht_fail(e, "ERR_INTERNAL", "hybrid dirty mark failed");
    return ok;
}

static HtTable *ht_find(HtState *hs, uint64_t id) {
    int64_t i = ht_as_find_table(HT_OBJ(hs->tables), sizeof(HtTable), offsetof(HtTable, id), HT_MAX_TABLES, id);
    return i < 0 ? NULL : &hs->tables[i];
}

/* u0..u7 are rows, dim, cache rows, weight bytes, stride, buckets, weight and accumulator file bytes. */
static bool ht_create(RtState *st, const HtCmd *cmd, char **a, uint64_t *id, HtError e) {
    HtState *hs = st->hybrid_tbe_state;
    if (!hs && !(hs = st->hybrid_tbe_state = calloc(1, sizeof(*hs))))
        return ht_fail(e, "ERR_OOM", "cannot allocate hybrid runtime state");
    HtTable *t = ht_find(hs, 0);
    uint64_t next_id = (uint64_t)ht_as_geom(5, hs->serial, st->handle_seed, 0);
    if (!t || !next_id) return ht_fail(e, "ERR_OOM", "hybrid table handle limit reached");
    bool ro = (cmd->flags & 4u) != 0;
    *t = (HtTable){.rows = cmd->u0, .dim = (uint32_t)cmd->u1, .weight_bytes = (uint32_t)cmd->u3,
                   .stride = (uint32_t)cmd->u4, .bf16 = (cmd->flags & 1u) != 0, .readonly = ro};
    bool ok = ht_open_map(st, &t->weights, a[5], cmd->u6, ro, e) &&
              (ro || ht_open_map(st, &t->accum, a[6], cmd->u7, false, e));
    if (ok && t->accum.file && t->accum.dev == t->weights.dev && t->accum.ino == t->weights.ino)
        ok = ht_fail(e, "ERR_INVALID_ARG", "hybrid weights and accumulator files must be distinct");
    if (ok && (!(t->hash = malloc(cmd->u5 * 4)) || !(t->slots = malloc(cmd->u2 * 32))))
        ok = ht_fail(e, "ERR_OOM", "cannot allocate hybrid LRU metadata");
    if (ok && ht_as_slots_init(t->slots, cmd->u2 * 32, t->hash, cmd->u5 * 4, HT_OBJ(t->meta), cmd->u2, cmd->u5) != 0)
        ok = ht_fail(e, "ERR_INTERNAL", "hybrid cache slot initialization failed");
    if (ok && !st->is_cuda && !(t->cpu_cache = calloc(t->meta.cap, t->stride)))
        ok = ht_fail(e, "ERR_OOM", "cannot allocate hybrid CPU cache");
    if (ok && st->is_cuda && (ok = ht_cuda_init(st, hs, e))) {
        CUresult r = st->cu.cuMemAlloc_v2(&t->gpu_cache, (size_t)t->meta.cap * t->stride);
        if (r == CUDA_SUCCESS) r = st->cu.cuEventCreate(&t->ready, 2u);
        if (r != CUDA_SUCCESS) ok = ht_cuda_error(e, "hybrid cache allocation", r);
    }
    if (!ok) return ht_release(st, t, false), false;
    ++hs->serial;
    *id = t->id = next_id;
    return true;
}

static void ht_stats(RtState *st, const HtTable *t, char *out, size_t n) {
    double total = (double)t->meta.hits + (double)t->meta.misses;
    uint64_t bytes[2] = {0};
    (void)ht_as_stats_bytes(st->is_cuda, t->meta.cap, t->stride, t->meta.buckets, t->stage_bytes, t->weights.bytes,
                            t->accum.bytes, 32, 4, HT_OBJ(bytes));
    snprintf(out, n,
             "hits=%" PRIu64 " misses=%" PRIu64 " hit_rate=%.9f evictions=%" PRIu64 " dirty_writebacks=%" PRIu64
             " hbm_bytes=%" PRIu64 " host_bytes=%" PRIu64,
             t->meta.hits, t->meta.misses, total ? (double)t->meta.hits / total : 0.0, t->meta.evictions,
             t->meta.writes, bytes[0], bytes[1]);
}

/* u1..u4 are ids, CSR offsets, mean and bag gradients. */
static bool ht_batch_op(RtState *st, HtTable *t, const HtCmd *cmd, char **a, uint64_t *ret, HtError e) {
    AlienArg lr = {0}, eps = {0};
    bool compute = cmd->verb != HT_PREFETCH, backward = cmd->verb == HT_BWD_ADAGRAD;
    if (backward && (!rt_parse_scalar_val(DT_F32, a[5], &lr) || !rt_parse_scalar_val(DT_F32, a[6], &eps) ||
                     !isfinite(lr.val.f32) || !isfinite(eps.val.f32) || lr.val.f32 < 0 || eps.val.f32 <= 0))
        return ht_fail(e, "ERR_INVALID_ARG", "hybrid Adagrad needs finite lr >= 0 and eps > 0");
    if (backward && t->readonly) return ht_fail(e, "ERR_INVALID_ARG", "hybrid backward rejects read-only backing");
    HtBatch b; /* the inline scratch stays uninitialized */
    b.used = b.misses = b.bags = 0;
    b.unique = NULL;
    b.storage = NULL;
    bool ok = ht_prepare(st, t, &b, cmd->u1, compute ? cmd->u2 : 0, e);
    int os = -1;
    RtSlot *io = NULL;
    int64_t elems = (int64_t)b.bags * t->dim;
    if (ok && backward) {
        io = rt_lookup_handle(st, cmd->u4);
        if (!io || io->is_mmap || rt_slot_is_readonly(io) || io->is_kv_pool || io->is_cuda != st->is_cuda ||
            io->dtype != DT_F32 || io->numel != elems)
            ok = ht_fail(e, "ERR_INVALID_ARG", "hybrid bag gradients must be a matching f32 tensor");
        *ret = b.used;
    }
    if (ok && cmd->verb == HT_FWD) {
        os = rt_alloc_slot_ex(st, DT_F32, elems, false, ret, e.msg, e.size);
        if (os < 0) ok = (strcpy(e.code, "ERR_OOM"), false);
        else io = &st->slots[os];
    }
    if (ok) ok = ht_resolve(st, t, &b, e);
    if (ok && compute) {
        HtCpu c = {t, &b, NULL, st->is_cuda ? (float *)(uintptr_t)io->dev_ptr : io->host_ptr, lr.val.f32, eps.val.f32,
                   (int)cmd->u3};
        ok = ht_compute(st, t, &b, &c, backward, e);
    }
    if (!ok && os >= 0) rt_free_slot_idx(st, os);
    if (b.unique != b.s_unique) free(b.unique);
    if (b.storage != b.s_storage) free(b.storage);
    return ok;
}

/* A preallocated GEMM does not wait for the comm stream. It can be an MLP
 * layer or a DCN projection; active compute-stream ordering is preserved.
 * u0..u6 are input, weight, output, m, n, k and repeats. */
static bool ht_dense(RtState *st, const HtCmd *cmd, HtError e) {
    if (!st->is_cuda || !st->cublas.loaded) return ht_fail(e, "ERR_UNSUPPORTED", "dense helper requires CUDA cuBLAS");
    const RtCudaStreamsState *ss = st->streams_state;
    if (ss && st->cu.stream == ss->comm_stream)
        return ht_fail(e, "ERR_INVALID_ARG", "dense helper needs a compute stream, not the comm stream");
    RtSlot *in = rt_lookup_handle(st, cmd->u0), *w = rt_lookup_handle(st, cmd->u1),
           *out = rt_lookup_handle(st, cmd->u2);
    if (!in || !w || !out || in->is_kv_pool || w->is_kv_pool || out->is_kv_pool)
        return ht_fail(e, "ERR_INVALID_ARG", "dense helper requires live tensor handles");
    HtState *hs = st->hybrid_tbe_state;
    if (hs && hs->producer && hs->dense_stream != st->cu.stream) {
        CUresult r = st->cu.cuEventRecord(hs->producer, st->cu.stream);
        if (r != CUDA_SUCCESS) return ht_cuda_error(e, "hybrid dense prefix", r);
        hs->dense_stream = st->cu.stream;
    }
    for (int i = 0; i < (int)cmd->u6; ++i)
        if (!rt_cublas_gemm(st, in, w, out, (int)cmd->u3, (int)cmd->u4, (int)cmd->u5, false, false, e.msg, e.size))
            return strcpy(e.code, "ERR_CUBLAS"), false;
    return true;
}

/* First validate the standard NCCL operation header (seq, codec and stride).
 * Then all-gather the split descriptors and check the entire transpose on
 * every rank before any variable-size point-to-point transfer is issued. */
static bool ht_qschedule(RtState *st, RtDistGroup *pg, int pgid, int64_t seq, int dim, RtDtype dt, const HtSplits *mine,
                         HtError e) {
    int w = pg->world_size;
    HtSplits all[HT_QMAX];
    if (w == 1) all[0] = *mine;
    else {
        DistPreflight pf = {pgid, 13, seq, 0, (int32_t)dt, dim};
        if (!dist_nccl_preflight(st, pg, &pf, true, NULL, e.code, e.msg, e.size)) return false;
        CUdeviceptr dev = 0;
        size_t allocated = 0, rec = sizeof(*mine), bytes = rec * (size_t)w;
        if (!rt_cuda_alloc_dev(st, bytes, &dev, &allocated))
            return rt_nccl_abort_comm(pg), ht_fail(e, "ERR_OOM", "cannot allocate QComms schedule buffer");
        CUdeviceptr src = dev + (size_t)pg->rank * rec;
        bool ok = st->cu.cuMemcpyHtoD_v2(src, mine, rec) == CUDA_SUCCESS &&
                  g_nccl.ncclAllGather((const void *)(uintptr_t)src, (void *)(uintptr_t)dev, rec, ncclUint8,
                                       pg->nccl_comm, st->cu.stream) == ncclSuccess;
        if (!ok) {
            rt_nccl_abort_drain(st, pg);
            ht_fail(e, "ERR_DIST_NCCL", "QComms split all-gather failed");
        } else {
            ok = rt_nccl_wait(st, pg, "QComms splits", e.code, e.msg, e.size);
            if (ok && st->cu.cuMemcpyDtoH_v2(all, dev, bytes) != CUDA_SUCCESS) {
                rt_nccl_abort_comm(pg);
                ok = ht_fail(e, "ERR_CUDA", "QComms split download failed");
            }
        }
        rt_cuda_free_dev(st, dev, allocated);
        if (!ok) return false;
    }
    if (ht_as_verify_qschedule(HT_OBJ(all), w) == 0) {
        if (w > 1) rt_nccl_abort_comm(pg);
        return ht_fail(e, "ERR_DIST_SCHEDULE_MISMATCH", "QComms send/receive splits disagree");
    }
    return true;
}

static bool ht_qexchange(RtState *st, RtDistGroup *pg, CUstream comm, CUdeviceptr in, CUdeviceptr out,
                         const uint64_t *so, const uint64_t *ro) {
    int r = pg->rank, w = pg->world_size;
    size_t local = (size_t)(so[r + 1] - so[r]);
    if (local && st->cu.cuMemcpyDtoDAsync_v2(out + ro[r], in + so[r], local, comm) != CUDA_SUCCESS) return false;
    if (w == 1) return true;
    if (g_nccl_p2p.ncclGroupStart() != ncclSuccess) return false;
    bool ok = true;
    for (int k = 1; k < w; ++k) {
        int to = (r + k) % w, from = (r - k + w) % w;
        size_t ns = (size_t)(so[to + 1] - so[to]), nr = (size_t)(ro[from + 1] - ro[from]);
        void *src = (void *)(uintptr_t)(in + so[to]), *dst = (void *)(uintptr_t)(out + ro[from]);
        if (ns) ok &= g_nccl_p2p.ncclSend(src, ns, ncclUint8, to, pg->nccl_comm, comm) == ncclSuccess;
        if (nr) ok &= g_nccl_p2p.ncclRecv(dst, nr, ncclUint8, from, pg->nccl_comm, comm) == ncclSuccess;
    }
    return g_nccl_p2p.ncclGroupEnd() == ncclSuccess && ok;
}

/* No explicit wait means the active compute stream owns the inputs. Fence
 * it without stalling the host. Destroying an enqueued event is asynchronous. */
static bool ht_qproducer(RtState *st, RtCudaStreamsState *ss, int wait, HtError e) {
    if (wait) return rt_streams_wait_event_on(st, ss, ss->comm_stream, wait, e.code, e.msg, e.size);
    if (!st->cu.cuEventCreate || !st->cu.cuEventDestroy_v2 || !ss->cuStreamWaitEvent)
        return ht_fail(e, "ERR_UNSUPPORTED", "QComms producer fence requires CUDA event support");
    CUevent ready = NULL;
    CUresult r = st->cu.cuEventCreate(&ready, 2u);
    if (r == CUDA_SUCCESS) r = st->cu.cuEventRecord(ready, st->cu.stream);
    if (r == CUDA_SUCCESS) r = ss->cuStreamWaitEvent(ss->comm_stream, ready, 0);
    if (ready) (void)st->cu.cuEventDestroy_v2(ready);
    return r == CUDA_SUCCESS || ht_cuda_error(e, "QComms producer fence", r);
}

/* u0..u7 are group, sequence, input, output, dtype, dim, wait and done events; flags is the row size.
 * BF16 elements or packed rows with a little-endian f32 scale followed by
 * signed int8 codes. For asynchronous calls the caller owns both slot
 * lifetimes and must not free, recycle, or use them until completion. */
static bool ht_qcomms(RtState *st, const HtCmd *cmd, char **a, HtError e) {
    int pgid = (int)cmd->u0, dim = (int)cmd->u5, wait = (int)cmd->u6, done = (int)cmd->u7;
    RtDtype dt = (RtDtype)cmd->u4;
    if (!st->is_cuda || !st->cu.cuMemcpyDtoDAsync_v2 || !st->cu.cuEventRecord)
        return ht_fail(e, "ERR_UNSUPPORTED", "hybrid QComms requires CUDA async copies and events");
    RtDistGroup *pg = rt_p2p_group(st, pgid, e.code, e.msg, e.size);
    if (!pg) return false;
    if (pg->world_size > HT_QMAX) return ht_fail(e, "ERR_UNSUPPORTED", "QComms requires preconnected NCCL peers");
    RtSlot *in = rt_lookup_handle(st, cmd->u2), *out = rt_lookup_handle(st, cmd->u3);
    if (!in || !out || !in->is_cuda || !out->is_cuda || in->is_kv_pool || out->is_kv_pool || in == out ||
        in->dtype != dt || out->dtype != dt)
        return ht_fail(e, "ERR_INVALID_ARG", "QComms requires distinct encoded CUDA tensors");
    HtSplits counts = {0};
    uint64_t so[HT_QMAX + 1], ro[HT_QMAX + 1];
    unsigned w = (unsigned)pg->world_size;
    if (!ht_as_parse_splits(a[8], strlen(a[8]), w, cmd->flags, in->nbytes, HT_OBJ(counts.send), HT_OBJ(so)) ||
        !ht_as_parse_splits(a[9], strlen(a[9]), w, cmd->flags, out->nbytes, HT_OBJ(counts.recv), HT_OBJ(ro)))
        return ht_fail(e, "ERR_INVALID_ARG", "QComms counts must span encoded tensors exactly");
    RtCudaStreamsState *ss = rt_streams_ensure(st, e.code, e.msg, e.size);
    if (!ss || !rt_comm_open(st, ss, e.code, e.msg, e.size) ||
        !rt_streams_check_event_pair(ss, wait, done, e.code, e.msg, e.size))
        return false;
    if (wait && !ss->event_recorded[wait]) return ht_fail(e, "ERR_INVALID_ARG", "QComms wait event was not recorded");
    if (st->cu.stream == ss->comm_stream)
        return ht_fail(e, "ERR_INVALID_ARG", "QComms requires an independent active compute stream");
    if (w > 1 && !rt_streams_wait_comm(st, false))
        return ht_fail(e, "ERR_DIST_TIMEOUT", "QComms previous transfer has not finished");
    if (!ht_qschedule(st, pg, pgid, cmd->u1, dim, dt, &counts, e)) return false;
    if (ht_qproducer(st, ss, wait, e)) {
        rt_track_stream(st, pg, ss->comm_stream);
        bool ok = ht_qexchange(st, pg, ss->comm_stream, in->dev_ptr, out->dev_ptr, so, ro);
        rt_track_done(st, ss->comm_stream);
        if (ok && (done ? rt_streams_record_event_on(st, ss, ss->comm_stream, done, e.code, e.msg, e.size)
                        : rt_streams_wait_comm(st, false))) {
            if (!done) rt_p2p_ar_on_stream_sync(ss->comm_stream);
            return true;
        }
    }
    if (w > 1) rt_nccl_abort_comm(pg);
    if (!rt_streams_wait_comm(st, w > 1)) st->poisoned = true;
    return ht_fail(e, "ERR_DIST_NCCL", "QComms grouped exchange or completion failed");
}

static bool ht_cmd_fail(HtError e, int64_t err) {
    static const char *const msgs[] = {
        NULL,
        "unknown HYBRID_TBE verb",
        "HYBRID_TBE_CREATE expects rows dim cache_rows dtype backing weights acc",
        "hybrid dtype/backing/path mismatch",
        "hybrid table or cache dimensions out of range",
        "expected dense input weight output m n k repeats (1..1024)",
        "invalid hybrid QComms arguments",
        "QComms codec must be bf16 or int8",
        "hybrid table id required",
        "invalid hybrid prefetch or CSR arguments",
        "hybrid Adagrad needs finite lr >= 0 and eps > 0",
        "hybrid FREE expects table [discard]",
        "hybrid verb takes one table id",
    };
    if (err < 1 || err > 12) err = 1;
    const char *c = err == 4 ? "ERR_RANGE" : ((1u << err) & 0x4a8u) ? "ERR_INVALID_ARG" : "ERR_PARSE";
    return ht_fail(e, c, msgs[err]);
}

/* Pack NUL-terminated arguments for the parser. Tokens from `opaque` on (paths, scalars, split lists) are
 * read elsewhere, so only the parser's "-" test and their presence matter. Returns stack, a heap copy or NULL. */
static uint8_t *ht_pack_args(char **args, int n, int opaque, uint8_t *stack, size_t cap, size_t *len) {
    const char *s[10];
    size_t sizes[10], total = 0;
    for (int i = 0; i < n; ++i) {
        s[i] = args[i] ? args[i] : "";
        if (i >= opaque && strcmp(s[i], "-") != 0) s[i] = "p";
        total += sizes[i] = strlen(s[i]) + 1;
    }
    uint8_t *buf = total <= cap ? stack : malloc(total), *p = buf;
    for (int i = 0; buf && i < n; p += sizes[i++]) memcpy(p, s[i], sizes[i]);
    return *len = total, buf;
}

RT_NOINLINE static int ht_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                       size_t size, char *code, char *msg, size_t msg_size) {
    if (strncmp(verb, "HYBRID_TBE_", 11) != 0) return 0;
    HtCmd cmd = {0};
    HtError e = {code, msg, msg_size};
    int64_t vlen = strlen(verb);
    if (st->cu.is_capturing) {
        (void)ht_as_parse_cmd(verb, vlen, NULL, 0, -1, HT_OBJ(cmd));
        if (cmd.verb == HT_UNKNOWN) return ht_cmd_fail(e, 1), -1;
        return ht_fail(e, "ERR_CAPTURE", "hybrid cache and QComms cannot run during graph capture"), -1;
    }
    char **args = toks + 3, op = verb[11];
    int n = ntoks > 3 ? ntoks - 3 : 0, opaque = op == 'C' || op == 'B' ? 5 : op == 'Q' ? 8 : 10;
    uint8_t stack[512];
    stack[0] = 0;
    size_t bytes;
    uint8_t *packed = ht_pack_args(args, n < 10 ? n : 10, opaque, stack, sizeof(stack), &bytes);
    if (!packed) return ht_fail(e, "ERR_OOM", "OOM packing HYBRID_TBE arguments"), -1;
    int64_t rc = ht_as_parse_cmd(verb, vlen, packed, bytes, n, HT_OBJ(cmd));
    if (packed != stack) free(packed);
    if (rc < 0 || cmd.err) return ht_cmd_fail(e, rc < 0 ? 1 : cmd.err), -1;
    HtTable *t = cmd.verb < HT_CREATE && cmd.u0 && st->hybrid_tbe_state ? ht_find(st->hybrid_tbe_state, cmd.u0) : NULL;
    if (cmd.verb < HT_CREATE && !t) return ht_fail(e, "ERR_STALE_HANDLE", "stale hybrid table id"), -1;
    if (cmd.arg_err) return ht_cmd_fail(e, cmd.arg_err), -1;
    uint64_t value = 0;
    bool ok = true;
    switch (cmd.verb) {
    case HT_CREATE: ok = ht_create(st, &cmd, args, &value, e); break;
    case HT_DENSE: ok = ht_dense(st, &cmd, e); break;
    case HT_QCOMMS: ok = ht_qcomms(st, &cmd, args, e); break;
    case HT_STATS: ht_stats(st, t, payload, size); break;
    case HT_SYNC: ok = ht_stage_drain(st, t, e); break;
    case HT_FLUSH: ok = ht_flush(st, t, e); break;
    case HT_FREE:
        ok = cmd.flags ? ht_stage_drain(st, t, e) : ht_flush(st, t, e);
        if (ok) ht_release(st, t, false);
        break;
    default: ok = ht_batch_op(st, t, &cmd, args, &value, e);
    }
    if (!ok) return -1;
    if (size && (cmd.verb == HT_CREATE || cmd.verb == HT_FWD || cmd.verb == HT_BWD_ADAGRAD)) {
        char num[20];
        size_t len = rt_fmt_u64(num, value);
        if (len >= size) len = size - 1;
        memcpy(payload, num, len);
        payload[len] = 0;
    }
    return 1;
}
#undef HT_OBJ
#undef HT_SLOTS
#undef HT_HASH
#undef HT_UNIQUE

#endif /* ALIEN_ML_RT_HYBRID_TBE_H */
