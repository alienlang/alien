#ifndef ALIEN_ML_RT_HYBRID_TBE_H
#define ALIEN_ML_RT_HYBRID_TBE_H

#include "rt_common.h"
#include "rt_cuda_streams.h"
#if defined(__AVX512F__)
#include <immintrin.h>
#endif

/* One flattened table with CSR sum/mean bags. The mmap files contain raw native
 * f32/bf16 weights and optional f32 row accumulators, with no header. Exclusive
 * access to writable files is the caller's responsibility. FLUSH syncs both files,
 * but is not a crash-atomic checkpoint across two files. An anonymous accumulator
 * is session-local. Cache keys/slots never escape to clients. */
#define HT_MAX_TABLES 64
#define HT_MAX_SLOTS 1048576u
#define HT_MAX_DIM 4096u
#define HT_MAX_BATCH 1048576u
#define HT_STAGE_LIMIT (256u * 1024u * 1024u)
#define HT_NIL UINT32_MAX

typedef struct {
    char *code, *msg;
    size_t size;
} HtError;

typedef struct HtRow {
    uint64_t key; /* UINT64_MAX denotes unused; never a backing row id */
    struct HtRow *prev, *next, *chain, **link;
    bool dirty, pinned;
} HtRow;

typedef struct {
    void *ptr;
    size_t bytes;
    bool file;
    int fd;
    dev_t dev;
    ino_t ino;
} HtMap;

typedef struct {
    uint64_t id, rows, hits, misses, evictions, writes;
    uint32_t cap, dim, stride, weight_bytes, buckets;
    bool bf16, readonly, pending;
    HtMap weights, accum;
    HtRow *slots, **hash, *head, *tail;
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
    HtRow *slot;
    uint32_t head;
    bool miss;
} HtUnique;

typedef struct {
    uint32_t n, bags, used, misses;
    HtUnique *unique;
    uint32_t *storage, *offsets, *refs, *hash;
} HtBatch;

static bool ht_fail(HtError e, const char *code, const char *msg) {
    strcpy(e.code, code);
    snprintf(e.msg, e.size, "%s", msg);
    return false;
}

static bool ht_cuda_error(HtError e, const char *op, CUresult code) {
    strcpy(e.code, "ERR_CUDA");
    snprintf(e.msg, e.size, "%s failed: %d", op, (int)code);
    return false;
}

/* SplitMix64 finalizer keeps sequential, strided and clustered keys distributed. */
static uint32_t ht_hash(uint64_t k, uint32_t mask) {
    k = (k ^ (k >> 30)) * UINT64_C(0xbf58476d1ce4e5b9);
    k = (k ^ (k >> 27)) * UINT64_C(0x94d049bb133111eb);
    return (uint32_t)(k ^ (k >> 31)) & mask;
}

static uint32_t ht_bucket_count(uint32_t rows) {
    uint32_t n = 2;
    while (n < 2u * rows) n *= 2u;
    return n;
}

static HtRow *ht_find(const HtTable *t, uint64_t key) {
    HtRow *s = t->hash[ht_hash(key, t->buckets - 1)];
    while (s && s->key != key) s = s->chain;
    return s;
}

static void ht_replace(HtTable *t, HtRow *s, uint64_t key) {
    if (s->link) {
        *s->link = s->chain;
        if (s->chain) s->chain->link = s->link;
    }
    HtRow **bucket = &t->hash[ht_hash(key, t->buckets - 1)];
    s->key = key;
    s->chain = *bucket;
    s->link = bucket;
    if (s->chain) s->chain->link = &s->chain;
    *bucket = s;
}

static void ht_touch(HtTable *t, HtRow *s) {
    if (s == t->head) return;
    s->prev->next = s->next;
    if (s->next) s->next->prev = s->prev;
    else t->tail = s->prev;
    s->next = t->head;
    s->prev = NULL;
    t->head->prev = s;
    t->head = s;
}

static bool ht_open_map(const RtState *st, HtMap *m, const char *path, size_t bytes, bool ro, HtError e) {
    bool file = strcmp(path, "-") != 0;
    struct stat sb = {0};
    int fd = -1;
    if (file) {
        RtPathRef ref;
        const char *pcode = NULL, *pmsg = NULL;
        if (!rt_pg_resolve(st, path, !ro, &ref, &pcode, &pmsg)) {
            return ht_fail(e, pcode, pmsg);
        }
        bool unsafe_path = ref.unsafe;
        fd = openat(ref.dirfd, ref.leaf,
                    (ro ? O_RDONLY : O_RDWR) | O_CLOEXEC | O_NONBLOCK | (unsafe_path ? 0 : O_NOFOLLOW));
        rt_pg_release(&ref);
        if (fd < 0) return ht_fail(e, "ERR_IO", "cannot open hybrid backing file");
        if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode) || sb.st_size < 0 || (uint64_t)sb.st_size < bytes) {
            close(fd);
            return ht_fail(e, "ERR_IO", "hybrid backing must be a regular file of the requested size");
        }
        if (!ro && !unsafe_path && sb.st_uid != geteuid()) {
            close(fd);
            return ht_fail(e, "ERR_INVALID_ARG", RT_PG_MSG_REPLACE);
        }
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
static bool ht_map_extent(const HtMap *m, HtError e) {
    struct stat sb;
    return !m->file ||
           (fstat(m->fd, &sb) == 0 && sb.st_size >= 0 && (uint64_t)sb.st_size >= m->bytes) ||
           ht_fail(e, "ERR_IO", "hybrid backing was shortened or cannot be stat'ed");
}

static bool ht_backing_extent(const HtTable *t, HtError e) {
    return ht_map_extent(&t->weights, e) && ht_map_extent(&t->accum, e);
}

/* Only mmap copies enter the per-thread signal guard. Never expose a mapped
 * pointer to CUDA or retain a cache pointer to a possibly truncated file. */
static bool ht_copy_backing(void *dst, const void *src, const HtMap *m, size_t n, HtError e) {
    if (!m->file) { memcpy(dst, src, n); return true; }
    return rt_memcpy_sigbus_guarded(dst, src, n) ||
           ht_fail(e, "ERR_IO", "hybrid backing I/O fault (SIGBUS)");
}

/* Wait for the recorded event, not later work on the stream. Only active
 * NCCL groups can impose a deadline; queued compute alone may take longer. */
static bool ht_wait_event(RtState *st, CUevent event, const char *op, HtError e) {
    int64_t limit = 5000;
    bool has_nccl = false;
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        const RtDistGroup *pg = &g_dist_groups[i];
        if (pg->active && pg->is_nccl && !rt_dist_group_foreign(i)) {
            has_nccl = true;
            if (pg->timeout_ms > limit) limit = pg->timeout_ms;
        }
    }
    if (!has_nccl) {
        CUresult r = st->cu.cuEventSynchronize(event);
        if (r == CUDA_SUCCESS) return true;
        st->poisoned = true;
        return ht_cuda_error(e, op, r);
    }
    HtState *hs = st->hybrid_tbe_state;
    int64_t start = dist_now_ms();
    limit = rt_nccl_timeout_override(limit);
    for (unsigned poll = 0; ; ++poll) {
        CUresult r = hs->event_query(event);
        if (r == CUDA_SUCCESS) return true;
        if (r != RT_CUDA_ERROR_NOT_READY) {
            st->poisoned = true;
            return ht_cuda_error(e, op, r);
        }
        if (limit > 0 && dist_now_ms() - start >= limit)
            return ht_fail(e, "ERR_DIST_TIMEOUT", op);
        /* Small metadata DMAs usually complete before the first sleep. */
        if (poll >= 32) {
            struct timespec pause = {0, 50000L};
            nanosleep(&pause, NULL);
        }
    }
}

static bool ht_stage_drain(RtState *st, HtTable *t, HtError e) {
    /* Poison can mean an enqueue succeeded but its final event record failed.
     * In that case ready may still name an older, completed transfer. */
    if (st->poisoned) return ht_fail(e, "ERR_SESSION_POISONED", "unsafe hybrid transfer state");
    if (t->pending && !ht_wait_event(st, t->ready, "hybrid cache transfer did not complete", e)) return false;
    t->pending = false;
    return true;
}

static void ht_release(RtState *st, HtTable *t) {
    /* On failed CUDA teardown, never explicitly release memory potentially
     * still used by DMA. Leave it owned by the retiring CUDA context. Neither
     * backing map below is ever handed to CUDA. */
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->is_cuda && st->cu.loaded && !st->poisoned && !cap_blocked && !t->pending) {
        if (t->gpu_cache) (void)st->cu.cuMemFree_v2(t->gpu_cache);
        if (t->gpu_stage) (void)st->cu.cuMemFree_v2(t->gpu_stage);
        if (t->ready) (void)st->cu.cuEventDestroy_v2(t->ready);
        if (t->stage) {
            RtCudaStreamsState *ss = st->streams_state;
            if (ss && ss->cuMemFreeHost) (void)ss->cuMemFreeHost(t->stage);
        }
    } else if (!st->is_cuda) {
        free(t->stage);
    } else if (cap_blocked && t->stage) {
        (void)rt_cublas_defer_stuck_handle(t->stage);
    }
    ht_close_map(&t->weights);
    ht_close_map(&t->accum);
    free(t->cpu_cache);
    free(t->hash);
    free(t->slots);
    memset(t, 0, sizeof(*t));
}

static bool ht_stage_grow(RtState *st, HtTable *t, size_t bytes, HtError e) {
    if (t->pending) return ht_fail(e, "ERR_CUDA", "cannot grow in-flight hybrid staging");
    if (bytes <= t->stage_bytes) return true;
    if (bytes > HT_STAGE_LIMIT) return ht_fail(e, "ERR_RANGE", "hybrid batch staging exceeds 256 MiB");
    size_t cap = 4096;
    while (cap < bytes) cap *= 2;
    if (!st->is_cuda) {
        void *p = realloc(t->stage, cap);
        if (!p) return ht_fail(e, "ERR_OOM", "cannot allocate hybrid staging buffer");
        t->stage = p;
    } else {
        RtCudaStreamsState *ss = st->streams_state;
        void *host = NULL;
        CUdeviceptr device = 0;
        CUresult r = ss->cuMemHostAlloc(&host, cap, 0);
        if (r != CUDA_SUCCESS) return ht_cuda_error(e, "hybrid pinned allocation", r);
        r = st->cu.cuMemAlloc_v2(&device, cap);
        if (r != CUDA_SUCCESS) {
            (void)ss->cuMemFreeHost(host);
            return ht_cuda_error(e, "hybrid device staging allocation", r);
        }
        if (t->gpu_stage) (void)st->cu.cuMemFree_v2(t->gpu_stage);
        if (t->stage) (void)ss->cuMemFreeHost(t->stage);
        t->stage = host;
        t->gpu_stage = device;
    }
    t->stage_bytes = cap;
    return true;
}

/* Backing writes can partially succeed, but no slot is retired/marked clean
 * until the entire operation succeeds. The cache stays authoritative on error. */
static bool ht_writeback(const HtTable *t, const HtRow *s, const uint8_t *src, HtError e) {
    return ht_copy_backing((uint8_t *)t->weights.ptr + s->key * t->weight_bytes,
                           src, &t->weights, t->weight_bytes, e) &&
           ht_copy_backing((float *)t->accum.ptr + s->key, src + t->stride - 4, &t->accum, 4, e);
}

/* Layout: packed u32 slot IDs followed by tightly packed rows. One upload
 * of IDs, one gather launch and one pinned download for the whole chunk. */
static bool ht_download_dirty(RtState *st, HtTable *t, uint32_t count, HtError e) {
    HtState *hs = st->hybrid_tbe_state;
    size_t ids_bytes = (size_t)count * 4;
    CUdeviceptr rows = t->gpu_stage + ids_bytes;
    void *params[] = {&t->gpu_cache, &t->gpu_stage, &rows, &t->stride};
    CUresult r = st->cu.cuMemcpyHtoDAsync_v2(t->gpu_stage, t->stage, ids_bytes, hs->transfer);
    if (r != CUDA_SUCCESS) return ht_cuda_error(e, "hybrid victim IDs upload", r);
    t->pending = true;
    uint32_t threads = t->stride <= 128 ? 32 : t->stride <= 256 ? 64 : 128;
    r = st->cu.cuLaunchKernel(hs->gather, count, 1, 1, threads, 1, 1, 0, hs->transfer, params, NULL);
    if (r == CUDA_SUCCESS) {
        st->cuda_launches++;
        r = st->cu.cuMemcpyDtoHAsync_v2((uint8_t *)t->stage + ids_bytes, rows,
                                       (size_t)count * t->stride, hs->transfer);
    }
    if (r == CUDA_SUCCESS) r = st->cu.cuEventRecord(t->ready, hs->transfer);
    if (r == CUDA_SUCCESS) return ht_stage_drain(st, t, e);
    st->poisoned = true; /* DMA may still reference staging without a recorded fence. */
    return ht_cuda_error(e, "hybrid dirty gather/download", r);
}

static bool ht_writeback_batch(RtState *st, HtTable *t, uint32_t count, HtError e) {
    if (!count || !st->is_cuda) return true;
    if (!ht_download_dirty(st, t, count, e)) return false;
    const uint32_t *ids = t->stage;
    const uint8_t *rows = (const uint8_t *)(ids + count);
    for (uint32_t i = 0; i < count; ++i)
        if (!ht_writeback(t, &t->slots[ids[i]], rows + (size_t)i * t->stride, e)) return false;
    return true;
}

static bool ht_flush_rows(RtState *st, HtTable *t, HtError e) {
    /* Bound flush scratch even for caches larger than the staging limit.
     * Reserve before writing any IDs: growing staging discards its contents. */
    uint32_t count = 0, reserve = 0, chunk = (16u * 1024u * 1024u) / (4 + t->stride);
    uint32_t target = st->is_cuda ? chunk : 1;
    for (uint32_t i = 0; i < t->cap && reserve < target; ++i) reserve += t->slots[i].dirty;
    if (!reserve) return true;
    if (!ht_backing_extent(t, e) ||
        (st->is_cuda && !ht_stage_grow(st, t, (size_t)reserve * (4 + t->stride), e))) return false;
    for (uint32_t i = 0; i < t->cap; ++i) {
        if (!t->slots[i].dirty) continue;
        if (!st->is_cuda) {
            if (!ht_writeback(t, &t->slots[i], (uint8_t *)t->cpu_cache + (size_t)i * t->stride, e)) return false;
            continue;
        }
        ((uint32_t *)t->stage)[count++] = i;
        if (count == chunk) {
            if (!ht_writeback_batch(st, t, count, e)) return false;
            count = 0;
        }
    }
    return ht_writeback_batch(st, t, count, e) && ht_backing_extent(t, e);
}

static void ht_mark_clean(HtTable *t, HtRow *s) {
    t->writes += s->dirty;
    s->dirty = false;
}

static bool ht_flush(RtState *st, HtTable *t, HtError e) {
    if (!ht_stage_drain(st, t, e) || !ht_flush_rows(st, t, e)) return false;
    if (!t->readonly) {
        bool w = !t->weights.file || msync(t->weights.ptr, t->weights.bytes, MS_SYNC) == 0;
        bool a = !t->accum.file || msync(t->accum.ptr, t->accum.bytes, MS_SYNC) == 0;
        if (!w || !a) return ht_fail(e, "ERR_IO", !w ? "cannot sync hybrid weights" : "cannot sync hybrid accumulator");
    }
    for (uint32_t i = 0; i < t->cap; ++i) ht_mark_clean(t, &t->slots[i]);
    return true;
}

static void ht_shutdown(RtState *st) {
    HtState *hs = st->hybrid_tbe_state;
    if (!hs) return;
    char code[64], msg[256];
    HtError e = {code, msg, sizeof(msg)};
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    bool pending = false;
    for (int i = 0; i < HT_MAX_TABLES; ++i) {
        HtTable *t = &hs->tables[i];
        if (!t->id) continue;
        if (!st->poisoned && (!st->is_cuda || (st->cu.loaded && !cap_blocked))) (void)ht_flush(st, t, e);
        pending |= t->pending;
        ht_release(st, t);
    }
    /* Every table transfer was drained via its ready event above. Index
     * transfers wait before returning to the dispatcher, or poison it. */
    if (st->is_cuda && st->cu.loaded && !st->poisoned && !cap_blocked && !pending) {
        RtCudaStreamsState *ss = st->streams_state;
        if (hs->indices && ss && ss->cuMemFreeHost) (void)ss->cuMemFreeHost(hs->indices);
        if (hs->producer) (void)st->cu.cuEventDestroy_v2(hs->producer);
        if (hs->indices_ready) (void)st->cu.cuEventDestroy_v2(hs->indices_ready);
        if (hs->index_stream) (void)st->cu.cuStreamDestroy_v2(hs->index_stream);
        if (hs->transfer) (void)st->cu.cuStreamDestroy_v2(hs->transfer);
        if (hs->module) (void)st->cu.cuModuleUnload(hs->module);
    } else if (cap_blocked) {
        if (hs->indices) (void)rt_cublas_defer_stuck_handle(hs->indices);
        if (hs->module) (void)rt_cublas_defer_stuck_handle((void *)hs->module);
    }
    free(hs);
    st->hybrid_tbe_state = NULL;
}

/* Fork-child host-only hybrid TBE teardown: frees host buffers, mmaps, and fds without flushing
 * dirty rows to parent files or invoking any CUDA driver API. */
static inline void rt_hybrid_tbe_fork_drop(RtState *st) {
    HtState *hs = st ? st->hybrid_tbe_state : NULL;
    if (!hs) return;
    for (int i = 0; i < HT_MAX_TABLES; ++i) {
        HtTable *t = &hs->tables[i];
        if (!t->id) continue;
        if (!st->is_cuda) free(t->stage);
        ht_close_map(&t->weights);
        ht_close_map(&t->accum);
        free(t->cpu_cache);
        free(t->hash);
        free(t->slots);
        memset(t, 0, sizeof(*t));
    }
    free(hs);
    st->hybrid_tbe_state = NULL;
}

static void ht_batch_free(HtBatch *b) {
    free(b->unique);
    free(b->storage);
}

static bool ht_batch_init(HtBatch *b, HtTable *t, HtError e) {
    uint32_t max = b->n < t->cap ? b->n : t->cap;
    uint32_t buckets = ht_bucket_count(max);
    b->unique = calloc(max ? max : 1u, sizeof(*b->unique));
    b->storage = malloc(((size_t)b->bags + 1u + b->n + buckets) * sizeof(uint32_t));
    if (!b->unique || !b->storage) return ht_fail(e, "ERR_OOM", "cannot allocate hybrid CSR scratch");
    b->offsets = b->storage;
    b->refs = b->offsets + b->bags + 1;
    b->hash = b->refs + b->n;
    memset(b->hash, 0xff, (size_t)buckets * sizeof(uint32_t));
    return true;
}

/* IDs are device tensors and can be produced by any earlier RPC. A run of
 * dense GEMMs is known not to write i32/i64 slots. Every other potentially
 * mutating RPC invalidates this shortcut, including binary SHM uploads. */
static void ht_dense_invalidate(RtState *st) {
    HtState *hs = st->hybrid_tbe_state;
    if (hs) hs->dense_stream = NULL;
}

static bool ht_indices_grow(RtCudaStreamsState *ss, HtState *hs, size_t bytes, HtError e) {
    if (bytes <= hs->index_bytes) return true;
    size_t cap = 4096;
    while (cap < bytes) {
        if (cap > SIZE_MAX / 2u) { cap = bytes; break; }
        cap *= 2u;
    }
    void *host = NULL;
    CUresult r = ss->cuMemHostAlloc(&host, cap, 0);
    if (r != CUDA_SUCCESS) return ht_cuda_error(e, "hybrid pinned indices allocation", r);
    /* Prior index DMA has completed in ht_read_indices; if it could not
     * complete the poisoned session cannot reach this allocation. */
    if (hs->indices) (void)ss->cuMemFreeHost(hs->indices);
    hs->indices = host;
    hs->index_bytes = cap;
    return true;
}

/* Keep both pieces aligned for mixed i32/i64 CSR tensors. */
static size_t ht_offset_start(const RtSlot *ix) {
    return (ix->nbytes + 7u) & ~(size_t)7u;
}

/* Fence just the producer prefix, not independent dense work after it.
 * The caller must join other streams' producers onto the active stream, as
 * for other tensor verbs. With a nonblocking user stream, the caller must
 * also ensure legacy-stream uploads have completed before using the IDs.
 * A stream-setting RPC invalidates the prefix. Host dedup needs index bytes
 * now, so wait only for the index DMA event. */
static bool ht_read_indices(RtState *st, const RtSlot *ix, const RtSlot *os, HtError e) {
    HtState *hs = st->hybrid_tbe_state;
    RtCudaStreamsState *ss = st->streams_state;
    size_t offset_start = ht_offset_start(ix);
    if (!ht_indices_grow(ss, hs, offset_start + (os ? os->nbytes : 0), e)) return false;
    CUresult r = CUDA_SUCCESS;
    if (hs->dense_stream != st->cu.stream) r = st->cu.cuEventRecord(hs->producer, st->cu.stream);
    /* Do not wait for cache fills here: consumers use their own device wait
     * on the cache event, even when another stream produced the fill. */
    if (r == CUDA_SUCCESS) r = ss->cuStreamWaitEvent(hs->index_stream, hs->producer, 0);
    if (r == CUDA_SUCCESS && ix->nbytes)
        r = st->cu.cuMemcpyDtoHAsync_v2(hs->indices, ix->dev_ptr, ix->nbytes, hs->index_stream);
    if (r == CUDA_SUCCESS && os)
        r = st->cu.cuMemcpyDtoHAsync_v2((uint8_t *)hs->indices + offset_start, os->dev_ptr, os->nbytes, hs->index_stream);
    if (r == CUDA_SUCCESS) r = st->cu.cuEventRecord(hs->indices_ready, hs->index_stream);
    if (r == CUDA_SUCCESS && ht_wait_event(st, hs->indices_ready, "hybrid index DMA did not complete", e)) return true;
    /* The source handles are still borrowed by DMA when a wait times out. */
    st->poisoned = true;
    return r == CUDA_SUCCESS ? false : ht_cuda_error(e, "hybrid index download", r);
}

static int64_t ht_index(const void *src, RtDtype dt, uint32_t i) {
    return dt == DT_I64 ? ((const int64_t *)src)[i] : ((const int32_t *)src)[i];
}

static bool ht_csr(HtBatch *b, const RtSlot *s, const void *raw, HtError e) {
    uint32_t prev = 0;
    for (uint32_t i = 0; i <= b->bags; ++i) {
        int64_t k = ht_index(raw, s->dtype, i);
        if (k < prev || k > b->n || (!i && k) || (i == b->bags && k != b->n))
            return ht_fail(e, "ERR_INVALID_ARG", "hybrid CSR offsets must span the index buffer in order");
        b->offsets[i] = prev = (uint32_t)k;
    }
    return true;
}

static bool ht_dedup(HtTable *t, HtBatch *b, const RtSlot *s, const void *raw, HtError e) {
    uint32_t mask = ht_bucket_count(b->n < t->cap ? b->n : t->cap) - 1;
    for (uint32_t j = 0; j < b->n; ++j) {
        int64_t key = ht_index(raw, s->dtype, j);
        if (key < 0 || (uint64_t)key >= t->rows)
            return ht_fail(e, "ERR_RANGE", "hybrid row index is out of range");
        uint32_t p = ht_hash((uint64_t)key, mask);
        while (b->hash[p] != HT_NIL && b->unique[b->hash[p]].key != (uint64_t)key)
            p = (p + 1) & mask;
        if (b->hash[p] == HT_NIL) {
            if (b->used == t->cap)
                return ht_fail(e, "ERR_RANGE", "hybrid batch has more distinct rows than cache slots");
            b->hash[p] = b->used;
            HtRow *slot = ht_find(t, (uint64_t)key);
            b->misses += !slot;
            b->unique[b->used++] = (HtUnique){(uint64_t)key, slot, HT_NIL, !slot};
        }
        b->refs[j] = b->hash[p];
    }
    return true;
}

static bool ht_index_slot(RtState *st, const RtSlot *s, int64_t max, int64_t min) {
    return s && !s->is_mmap && !s->is_kv_pool && s->is_cuda == st->is_cuda &&
           (s->dtype == DT_I32 || s->dtype == DT_I64) && s->numel >= min && s->numel <= max;
}

static bool ht_prepare(RtState *st, HtTable *t, HtBatch *b, uint64_t ids, uint64_t offs, HtError e) {
    const RtSlot *ix = rt_lookup_handle(st, ids), *os = rt_lookup_handle(st, offs);
    if (!ht_index_slot(st, ix, HT_MAX_BATCH, 0) || (offs && !ht_index_slot(st, os, HT_MAX_BATCH + 1, 2)))
        return ht_fail(e, "ERR_INVALID_ARG", "hybrid ids and CSR offsets must be live i32/i64 tensors");
    b->n = (uint32_t)ix->numel;
    b->bags = os ? (uint32_t)os->numel - 1 : 0;
    if (!ht_batch_init(b, t, e)) return false;
    const void *indices = ix->host_ptr, *offsets = os ? os->host_ptr : NULL;
    if (st->is_cuda) {
        HtState *hs = st->hybrid_tbe_state;
        RtCudaStreamsState *ss = st->streams_state;
        if (st->cu.stream == ss->comm_stream)
            return ht_fail(e, "ERR_INVALID_ARG", "hybrid batch requires an independent compute stream");
        if (b->n || os) {
            if (!ht_read_indices(st, ix, os, e)) return false;
            indices = hs->indices;
            offsets = (const uint8_t *)hs->indices + ht_offset_start(ix);
        }
    }
    return (!os || ht_csr(b, os, offsets, e)) && ht_dedup(t, b, ix, indices, e);
}

/* Pin existing hits, then reserve victims from the tail without changing the
 * live mapping. Return the number of dirty victims in the staging list. */
static uint32_t ht_reserve_victims(HtTable *t, HtBatch *b) {
    HtRow *victim = t->tail;
    uint32_t count = 0, *slots = t->stage;
    for (uint32_t i = 0; i < b->used; ++i)
        if (!b->unique[i].miss) b->unique[i].slot->pinned = true;
    for (uint32_t i = 0; i < b->used; ++i) {
        HtUnique *u = &b->unique[i];
        if (!u->miss) continue;
        while (victim->pinned) victim = victim->prev;
        u->slot = victim;
        if (victim->dirty) slots[count++] = (uint32_t)(victim - t->slots);
        victim = victim->prev;
    }
    for (uint32_t i = 0; i < b->used; ++i)
        if (!b->unique[i].miss) b->unique[i].slot->pinned = false;
    return count;
}

/* Finish every guarded copy before publishing replacements. */
static bool ht_gather(RtState *st, HtTable *t, HtBatch *b, HtError e) {
    if (!ht_backing_extent(t, e)) return false;
    uint32_t count = ht_reserve_victims(t, b);
    if (!ht_writeback_batch(st, t, count, e)) return false;
    uint8_t *dst = t->stage;
    for (uint32_t i = 0; i < b->used; ++i) {
        HtUnique *u = &b->unique[i];
        if (!u->miss) continue;
        uint32_t ix = (uint32_t)(u->slot - t->slots);
        if (!st->is_cuda && u->slot->dirty &&
            !ht_writeback(t, u->slot, (uint8_t *)t->cpu_cache + (size_t)ix * t->stride, e)) return false;
        memcpy(dst, &ix, 4);
        memset(dst + 4 + t->weight_bytes, 0, t->stride - t->weight_bytes);
        if (!ht_copy_backing(dst + 4, (uint8_t *)t->weights.ptr + u->key * t->weight_bytes,
                             &t->weights, t->weight_bytes, e) ||
            (!t->readonly && !ht_copy_backing(dst + t->stride, (float *)t->accum.ptr + u->key,
                                             &t->accum, 4, e))) return false;
        dst += 4 + t->stride;
    }
    return ht_backing_extent(t, e);
}

/* Each staging record is [slot:u32, weights, padding, accumulator:f32].
 * Scatter runs after the single contiguous DMA on the same stream. */
static const char ht_ptx[] =
    ".version 7.0\n.target sm_80\n.address_size 64\n"
    ".visible .entry ht_scatter(.param .u64 cache, .param .u64 stage, .param .u32 stride) {\n"
    " .reg .pred p; .reg .u32 s,n,i,j; .reg .u64 c,d,a,b;\n"
    " ld.param.u64 c,[cache]; ld.param.u64 d,[stage]; ld.param.u32 s,[stride];\n"
    " mov.u32 i,%ctaid.x; add.u32 n,s,4; mul.wide.u32 a,i,n; add.u64 d,d,a;\n"
    " ld.global.u32 j,[d]; mul.wide.u32 a,j,s; add.u64 c,c,a;\n"
    " mov.u32 i,%tid.x; shl.b32 i,i,2;\n"
    " copy: setp.ge.u32 p,i,s; @p ret; cvt.u64.u32 a,i;\n"
    " add.u64 b,d,a; ld.global.u32 j,[b+4]; add.u64 b,c,a; st.global.u32 [b],j;\n"
    " add.u32 i,i,512; bra copy; }\n"
    /* One CTA per victim. Adjacent lanes read/write adjacent row words. */
    ".visible .entry ht_gather(.param .u64 cache, .param .u64 slots, .param .u64 rows, .param .u32 stride) {\n"
    " .reg .pred p; .reg .u32 s,i,j,w,step; .reg .u64 c,d,a,b;\n"
    " ld.param.u64 c,[cache]; ld.param.u64 b,[slots]; ld.param.u64 d,[rows]; ld.param.u32 s,[stride];\n"
    " mov.u32 j,%ctaid.x; mul.wide.u32 a,j,4; add.u64 a,a,b; ld.global.u32 w,[a];\n"
    " mul.wide.u32 a,w,s; add.u64 c,c,a; mul.wide.u32 a,j,s; add.u64 d,d,a;\n"
    " mov.u32 i,%tid.x; shl.b32 i,i,2; mov.u32 step,%ntid.x; shl.b32 step,step,2;\n"
    " gather: setp.ge.u32 p,i,s; @p ret; cvt.u64.u32 a,i;\n"
    " add.u64 b,c,a; ld.global.u32 w,[b]; add.u64 b,d,a; st.global.u32 [b],w;\n"
    " add.u32 i,i,step; bra gather; }\n"
    /* One thread per output feature, traversing CSR in input order. */
    ".visible .entry ht_fwd(.param .u64 cache,.param .u64 offs,.param .u64 idx,.param .u64 out,\n"
    " .param .u32 stride,.param .u32 dim,.param .u32 half,.param .u32 mean) {\n"
    " .reg .pred p,h; .reg .u32 s,d,i,j,k,l,n,g,x; .reg .b16 w;\n"
    " .reg .u64 c,o,v,z,a,b,f; .reg .f32 acc,val,scale;\n"
    " ld.param.u32 d,[dim]; mov.u32 x,%tid.x; mov.u32 g,%ctaid.y; mad.lo.u32 x,g,128,x;\n"
    " setp.ge.u32 p,x,d; @p ret; mov.u32 g,%ctaid.x;\n"
    " ld.param.u64 c,[cache]; ld.param.u64 o,[offs]; ld.param.u64 v,[idx]; ld.param.u64 z,[out];\n"
    " ld.param.u32 s,[stride]; ld.param.u32 k,[half]; ld.param.u32 n,[mean];\n"
    " setp.ne.u32 h,k,0; mul.wide.u32 a,x,4; @h mul.wide.u32 a,x,2;\n"
    " mul.wide.u32 b,g,4; add.u64 o,o,b; ld.global.u32 i,[o]; ld.global.u32 j,[o+4];\n"
    " sub.u32 l,j,i; mov.f32 acc,0f00000000;\n"
    " sum: setp.ge.u32 p,i,j; @p bra pooled;\n"
    " mul.wide.u32 b,i,4; add.u64 b,b,v; ld.global.u32 k,[b];\n"
    " mul.wide.u32 b,k,s; add.u64 b,b,c; add.u64 b,b,a;\n"
    " @!h ld.global.f32 val,[b]; @h ld.global.b16 w,[b];\n"
    " @h cvt.u32.u16 k,w; @h shl.b32 k,k,16; @h mov.b32 val,k;\n"
    " add.rn.f32 acc,acc,val; add.u32 i,i,1; bra sum;\n"
    " pooled: setp.ne.u32 p,n,0; setp.ne.and.u32 p,l,0,p;\n"
    " @p cvt.rn.f32.u32 scale,l; @p div.rn.f32 scale,0f3f800000,scale; @p mul.rn.f32 acc,acc,scale;\n"
    " mul.wide.u32 b,g,d; cvt.u64.u32 f,x; add.u64 b,b,f; shl.b64 b,b,2;\n"
    " add.u64 z,z,b; st.global.f32 [z],acc; ret; }\n"
    /* A CTA owns a row. Stage the CSR-ordered per-feature sums in shared
     * memory instead of walking the links twice. Warp 0 squares in parallel
     * and shuffles in lane order for the original left-to-right FP32 fold.
     * Launch full warps, with every lane reaching both block barriers. The
     * shuffle operand 31 clamps the index to the last lane of a full warp. */
    ".extern .shared .align 4 .b8 sums[];\n"
    ".visible .entry ht_bwd(.param .u64 cache,.param .u64 offs,.param .u64 unique,.param .u64 links,\n"
    " .param .u64 grad,.param .u32 stride,.param .u32 dim,.param .u32 half,.param .u32 mean,\n"
    " .param .f32 lr,.param .f32 eps) {\n"
    " .shared .f32 scalar_denom; .shared .f32 scalar_step;\n"
    " .reg .pred p,h,m,leader; .reg .u32 s,d,i,k,j,x,row,head,tid,nt,tile,n,sh; .reg .b16 w;\n"
    " .reg .u64 c,o,u,l,g,a,b,addr; .reg .f32 lr0,eps0,ss,gg,v,scale,denom,step;\n"
    " mov.u32 i,%ctaid.x; mov.u32 tid,%tid.x; mov.u32 nt,%ntid.x; mov.u32 sh,sums;\n"
    " ld.param.u64 c,[cache]; ld.param.u64 o,[offs]; ld.param.u64 u,[unique];\n"
    " ld.param.u64 l,[links]; ld.param.u64 g,[grad];\n"
    " ld.param.u32 s,[stride]; ld.param.u32 d,[dim]; ld.param.u32 k,[half]; ld.param.u32 j,[mean];\n"
    " ld.param.f32 lr0,[lr]; ld.param.f32 eps0,[eps]; setp.ne.u32 h,k,0; setp.ne.u32 m,j,0;\n"
    " mul.wide.u32 a,i,8; add.u64 a,a,u; ld.global.u32 row,[a]; ld.global.u32 head,[a+4];\n"
    " mul.wide.u32 a,row,s; add.u64 c,c,a; mov.u32 x,tid;\n"
    " col: setp.ge.u32 p,x,d; @p bra join; mov.u32 i,head; mov.f32 gg,0f00000000;\n"
    " occ: setp.eq.u32 p,i,0xffffffff; @p bra save;\n"
    " mul.wide.u32 a,i,8; add.u64 a,a,l; ld.global.u32 row,[a]; ld.global.u32 i,[a+4];\n"
    " mul.wide.u32 a,row,d; cvt.u64.u32 b,x; add.u64 a,a,b; shl.b64 a,a,2; add.u64 a,a,g;\n"
    " ld.global.f32 v,[a]; @!m bra addgrad;\n"
    " mul.wide.u32 a,row,4; add.u64 a,a,o; ld.global.u32 j,[a]; ld.global.u32 k,[a+4];\n"
    " sub.u32 k,k,j; cvt.rn.f32.u32 scale,k; div.rn.f32 scale,0f3f800000,scale; mul.rn.f32 v,v,scale;\n"
    " addgrad: add.rn.f32 gg,gg,v; bra occ;\n"
    " save: mad.lo.u32 j,x,4,sh; st.shared.f32 [j],gg; add.u32 x,x,nt; bra col;\n"
    " join: bar.sync 0; setp.ge.u32 p,tid,32; @p bra broadcast;\n"
    " setp.eq.u32 leader,tid,0; mov.f32 ss,0f00000000; mov.u32 tile,0;\n"
    " tiles: add.u32 x,tile,tid; mad.lo.u32 j,x,4,sh; setp.lt.u32 p,x,d;\n"
    " mov.f32 gg,0f00000000; @p ld.shared.f32 gg,[j]; mul.rn.f32 gg,gg,gg;\n"
    " sub.u32 n,d,tile; min.u32 n,n,32; mov.u32 k,0;\n"
    " fold: shfl.sync.idx.b32 v,gg,k,31,0xffffffff; @leader add.rn.f32 ss,ss,v;\n"
    " add.u32 k,k,1; setp.lt.u32 p,k,n; @p bra fold;\n"
    " add.u32 tile,tile,32; setp.lt.u32 p,tile,d; @p bra tiles; @!leader bra broadcast;\n"
    " sub.u32 k,s,4; cvt.u64.u32 a,k; add.u64 addr,c,a; ld.global.f32 v,[addr];\n"
    " cvt.rn.f32.u32 scale,d; div.rn.f32 scale,0f3f800000,scale; mul.rn.f32 ss,ss,scale;\n"
    " add.rn.f32 v,v,ss; st.global.f32 [addr],v; sqrt.rn.f32 denom,v; add.rn.f32 denom,denom,eps0;\n"
    " div.rn.f32 step,lr0,denom; st.shared.f32 [scalar_denom],denom; st.shared.f32 [scalar_step],step;\n"
    " broadcast: bar.sync 1; ld.shared.f32 denom,[scalar_denom]; ld.shared.f32 step,[scalar_step]; mov.u32 x,tid;\n"
    " update: setp.ge.u32 p,x,d; @p ret; mad.lo.u32 j,x,4,sh; ld.shared.f32 gg,[j];\n"
    " setp.eq.f32 p,gg,0f00000000; @p bra next;\n"
    " mul.wide.u32 a,x,4; @h mul.wide.u32 a,x,2; add.u64 addr,c,a;\n"
    " @!h ld.global.f32 v,[addr]; @h ld.global.b16 w,[addr];\n"
    " @h cvt.u32.u16 k,w; @h shl.b32 k,k,16; @h mov.b32 v,k;\n"
    " abs.f32 scale,step; setp.geu.f32 p,scale,0f7f800000; @p bra slowstep;\n"
    " setp.eq.f32 p,step,0f00000000; @p bra slowstep;\n"
    " mul.rn.f32 gg,gg,step; bra subtract;\n"
    " slowstep: div.rn.f32 gg,gg,denom; mul.rn.f32 gg,gg,lr0;\n"
    " subtract: sub.rn.f32 v,v,gg; @!h st.global.f32 [addr],v;\n"
    " @h cvt.rn.bf16.f32 w,v; @h st.global.b16 [addr],w;\n"
    " next: add.u32 x,x,nt; bra update; }\n";

static bool ht_cuda_init(RtState *st, HtState *hs, HtError e) {
    RtCudaStreamsState *ss = rt_streams_ensure(st, e.code, e.msg, e.size);
    if (!ss) return false;
    if (!hs->event_query && st->cu.dl_handle)
        rt_streams_load_opt_sym(st->cu.dl_handle, "cuEventQuery", &hs->event_query);
    if (st->cu.is_mock || !hs->event_query || !ss->cuMemHostAlloc || !ss->cuMemFreeHost || !ss->cuStreamWaitEvent ||
        !st->cu.cuMemcpyHtoDAsync_v2 || !st->cu.cuMemcpyDtoHAsync_v2 ||
        !st->cu.cuEventCreate || !st->cu.cuEventRecord || !st->cu.cuEventDestroy_v2)
        return ht_fail(e, "ERR_UNSUPPORTED", "hybrid cache requires sm_80 CUDA with pinned DMA and events");
    if (hs->module) return true;
    CUresult r = CUDA_SUCCESS;
    if (!hs->transfer) r = st->cu.cuStreamCreate(&hs->transfer, RT_CU_STREAM_NON_BLOCKING);
    if (r == CUDA_SUCCESS && !hs->index_stream) r = st->cu.cuStreamCreate(&hs->index_stream, RT_CU_STREAM_NON_BLOCKING);
    if (r == CUDA_SUCCESS && !hs->producer) r = st->cu.cuEventCreate(&hs->producer, 2u);
    if (r == CUDA_SUCCESS && !hs->indices_ready) r = st->cu.cuEventCreate(&hs->indices_ready, 2u);
    if (r != CUDA_SUCCESS) return ht_cuda_error(e, "hybrid transfer stream or events", r);
    r = st->cu.cuModuleLoadDataEx(&hs->module, ht_ptx, 0, NULL, NULL);
    if (r == CUDA_SUCCESS) r = st->cu.cuModuleGetFunction(&hs->scatter, hs->module, "ht_scatter");
    if (r == CUDA_SUCCESS) r = st->cu.cuModuleGetFunction(&hs->gather, hs->module, "ht_gather");
    if (r == CUDA_SUCCESS) r = st->cu.cuModuleGetFunction(&hs->fwd, hs->module, "ht_fwd");
    if (r == CUDA_SUCCESS) r = st->cu.cuModuleGetFunction(&hs->bwd, hs->module, "ht_bwd");
    if (r == CUDA_SUCCESS) return true;
    if (hs->module) (void)st->cu.cuModuleUnload(hs->module);
    hs->module = NULL;
    return ht_cuda_error(e, "hybrid kernel load", r);
}

static bool ht_fill_gpu(RtState *st, HtState *hs, HtTable *t, HtBatch *b, HtError e) {
    /* Index DMA has already waited on the producer prefix. Cache compute
     * retires synchronously; only prior transfers can still own the slots. */
    CUresult r = st->cu.cuMemcpyHtoDAsync_v2(t->gpu_stage, t->stage,
                                            (size_t)b->misses * (4 + t->stride), hs->transfer);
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

static void ht_fill_cpu(HtTable *t, const HtBatch *b) {
    const uint8_t *src = t->stage;
    for (uint32_t i = 0; i < b->misses; ++i) {
        uint32_t slot;
        memcpy(&slot, src, 4);
        memcpy((uint8_t *)t->cpu_cache + (size_t)slot * t->stride, src + 4, t->stride);
        src += 4 + t->stride;
    }
}

static bool ht_resolve(RtState *st, HtState *hs, HtTable *t, HtBatch *b, HtError e) {
    if (b->misses) {
        if (!ht_stage_drain(st, t, e) || !ht_stage_grow(st, t, (size_t)b->misses * (4 + t->stride), e) ||
            !ht_gather(st, t, b, e)) return false;
        if (st->is_cuda) {
            if (!ht_fill_gpu(st, hs, t, b, e)) return false;
        } else ht_fill_cpu(t, b);
    }
    for (uint32_t i = 0; i < b->used; ++i) {
        HtUnique *u = &b->unique[i];
        if (u->miss) {
            t->evictions += u->slot->key != UINT64_MAX;
            ht_mark_clean(t, u->slot);
            ht_replace(t, u->slot, u->key);
        }
        ht_touch(t, u->slot);
    }
    t->hits += b->used - b->misses;
    t->misses += b->misses;
    return true;
}

static float ht_load_weight(const HtTable *t, const uint8_t *row, uint32_t d) {
    if (t->bf16) {
        uint16_t v;
        memcpy(&v, row + 2u * d, 2);
        return rt_bf16_to_f32(v);
    }
    float v;
    memcpy(&v, row + 4u * d, 4);
    return v;
}

static void ht_store_weight(const HtTable *t, uint8_t *row, uint32_t d, float v) {
    if (t->bf16) {
        uint16_t bits = rt_f32_to_bf16(v);
        memcpy(row + 2u * d, &bits, 2);
    } else memcpy(row + 4u * d, &v, 4);
}

#if defined(__AVX512F__)
/* Widen BF16 bit patterns without hardware BF16 arithmetic or re-rounding. */
static inline __m512 ht_widen_bf16(const uint8_t *src) {
    return _mm512_castsi512_ps(_mm512_slli_epi32(_mm512_cvtepu16_epi32(_mm256_loadu_si256((const void *)src)), 16));
}
#endif

/* Vectorize across features, keeping the order of additions within each lane.
 * As with scalar builds on different ISAs, NaN payload selection is unspecified. */
static inline void ht_add_row(float *restrict dst, const uint8_t *row, uint32_t dim, bool bf16) {
    uint32_t d = 0;
    if (bf16) {
#if defined(__AVX512F__)
        for (; d + 16 <= dim; d += 16)
            _mm512_storeu_ps(dst + d, _mm512_add_ps(_mm512_loadu_ps(dst + d), ht_widen_bf16(row + 2u * d)));
#endif
        for (; d < dim; ++d) {
            uint16_t bits;
            memcpy(&bits, row + 2u * d, 2);
            dst[d] += rt_bf16_to_f32(bits);
        }
    } else {
#if defined(__AVX512F__)
        for (; d + 16 <= dim; d += 16)
            _mm512_storeu_ps(dst + d, _mm512_add_ps(_mm512_loadu_ps(dst + d), _mm512_loadu_ps(row + 4u * d)));
#endif
        for (; d < dim; ++d) {
            float v;
            memcpy(&v, row + 4u * d, 4);
            dst[d] += v;
        }
    }
}

typedef struct {
    const HtTable *table;
    const HtBatch *batch;
    float *out;
    int mean;
} HtFwdCpu;

/* Each worker writes whole bags and reads only already-resident cache rows. */
static void ht_fwd_cpu(void *ctx, int tid, int nt) {
    const HtFwdCpu *c = ctx;
    const HtTable *t = c->table;
    const HtBatch *b = c->batch;
    uint32_t first = b->bags * (unsigned)tid / (unsigned)nt;
    uint32_t last = b->bags * (unsigned)(tid + 1) / (unsigned)nt;
    for (uint32_t i = first; i < last; ++i) {
        uint32_t beg = b->offsets[i], end = b->offsets[i + 1];
        float *dst = c->out + (size_t)i * t->dim;
        memset(dst, 0, 4u * t->dim);
        for (uint32_t j = beg; j < end; ++j) {
            size_t slot = (size_t)(b->unique[b->refs[j]].slot - t->slots);
            const uint8_t *row = (const uint8_t *)t->cpu_cache + slot * t->stride;
            ht_add_row(dst, row, t->dim, t->bf16);
        }
        if (c->mean && end > beg) {
            float inv = 1.0f / (float)(end - beg);
            for (uint32_t d = 0; d < t->dim; ++d) dst[d] *= inv;
        }
    }
}

/* Each occurrence is linked once, in reverse, to produce ordered per-row
 * CSR chains. Scratch layout matches the device kernel's u32 pairs. */
static void ht_link(HtBatch *b, uint32_t *unique, uint32_t *links, const HtTable *t) {
    for (uint32_t i = b->bags; i-- > 0; ) {
        for (uint32_t j = b->offsets[i + 1]; j-- > b->offsets[i]; ) {
            HtUnique *u = &b->unique[b->refs[j]];
            links[2u * j] = i;
            links[2u * j + 1] = u->head;
            u->head = j;
        }
    }
    for (uint32_t i = 0; i < b->used; ++i) {
        unique[2u * i] = (uint32_t)(b->unique[i].slot - t->slots);
        unique[2u * i + 1] = b->unique[i].head;
    }
}

#if defined(__AVX512F__)
/* Integer RNE matches rt_f32_to_bf16, including quieting NaNs and retaining
 * sign/payload. Masked stores leave zero-gradient weights bit-identical. */
static inline void ht_store_bf16(uint8_t *dst, __mmask16 active, __m512 v) {
    __m512i u = _mm512_castps_si512(v);
    __m512i hi = _mm512_srli_epi32(u, 16);
    __m512i abs = _mm512_and_si512(u, _mm512_set1_epi32(0x7fffffff));
    __mmask16 nan = _mm512_cmpgt_epi32_mask(abs, _mm512_set1_epi32(0x7f800000));
    __m512i bias = _mm512_add_epi32(_mm512_set1_epi32(0x7fff), _mm512_and_si512(hi, _mm512_set1_epi32(1)));
    __m512i rounded = _mm512_srli_epi32(_mm512_add_epi32(u, bias), 16);
    __m512i bits = _mm512_mask_or_epi32(rounded, nan, hi, _mm512_set1_epi32(0x40));
    _mm512_mask_cvtepi32_storeu_epi16(dst, active, bits);
}

/* Only the ordinary finite, nonzero step can use multiplication in place
 * of the scalar fallback. Mask arithmetic on inactive (including -0) lanes. */
static uint32_t ht_update_simd(uint8_t *row, const float *g, uint32_t dim, bool bf16, float step) {
    __m512 rate = _mm512_set1_ps(step), zero = _mm512_setzero_ps();
    uint32_t d = 0;
    for (; d + 16 <= dim; d += 16) {
        __m512 grad = _mm512_loadu_ps(g + d);
        __mmask16 active = _mm512_cmp_ps_mask(grad, zero, _CMP_NEQ_UQ);
        if (!active) continue;
        __m512 delta = _mm512_maskz_mul_ps(active, grad, rate);
        if (bf16) {
            uint8_t *p = row + 2u * d;
            ht_store_bf16(p, active, _mm512_maskz_sub_ps(active, ht_widen_bf16(p), delta));
        } else {
            uint8_t *p = row + 4u * d;
            _mm512_mask_storeu_ps(p, active, _mm512_maskz_sub_ps(active, _mm512_loadu_ps(p), delta));
        }
    }
    return d;
}
#endif

/* A row whose pooled gradient is all (+-)zero updates no weight, so it skips sqrtf and lr / denom:
 * computing them anyway raised FE_INVALID on a negative or -Inf stored accumulator and FE_OVERFLOW on
 * a subnormal eps, killing an FP-trapping daemon on a row it leaves untouched. The accumulator still
 * takes the (zero) mean square, as on CUDA. */
static void ht_bwd_row(const HtTable *t, uint8_t *row, const float *g, float lr, float eps) {
    float ss = 0.0f, acc;
    bool active = false;
    for (uint32_t d = 0; d < t->dim; ++d) {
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
    uint32_t d = 0;
#if defined(__AVX512F__)
    if (fast) d = ht_update_simd(row, g, t->dim, t->bf16, step);
#endif
    for (; d < t->dim; ++d) {
        if (g[d] == 0.0f) continue;
        float change = fast ? g[d] * step : lr * (g[d] / denom);
        ht_store_weight(t, row, d, ht_load_weight(t, row, d) - change);
    }
}

/* Widen the feature loop without changing either multiply/add order or
 * the number of FP32 roundings. The caller preserves occurrence order. */
static inline void ht_add_grad(float *restrict sum, const float *src, uint32_t dim, float scale) {
    uint32_t d = 0;
#if defined(__AVX512F__)
    __m512 factor = _mm512_set1_ps(scale);
    for (; d + 16 <= dim; d += 16) {
        __m512 product = _mm512_mul_ps(_mm512_loadu_ps(src + d), factor);
        _mm512_storeu_ps(sum + d, _mm512_add_ps(_mm512_loadu_ps(sum + d), product));
    }
#endif
    for (; d < dim; ++d) sum[d] += src[d] * scale;
}

/* Reuse the scaled gradient when every occurrence in a bag updates the
 * same row. Accumulate each occurrence separately, never multiply by count. */
static void ht_add_repeated_grad(float *restrict sum, const float *src, uint32_t dim, float scale, uint32_t count) {
    uint32_t d = 0;
#if defined(__AVX512F__)
    __m512 factor = _mm512_set1_ps(scale);
    for (; d + 16 <= dim; d += 16) {
        __m512 val = _mm512_mul_ps(_mm512_loadu_ps(src + d), factor);
        __m512 acc = _mm512_loadu_ps(sum + d);
        for (uint32_t j = 0; j < count; ++j) acc = _mm512_add_ps(acc, val);
        _mm512_storeu_ps(sum + d, acc);
    }
#endif
    for (; d < dim; ++d) {
        float val = src[d] * scale, acc = sum[d];
        for (uint32_t j = 0; j < count; ++j) acc += val;
        sum[d] = acc;
    }
}

/* A batch with one distinct row needs neither occurrence chains nor a pool
 * dispatch. Its offsets already encode the complete ordered traversal. */
static void ht_bwd_single_cpu(const HtTable *t, const HtBatch *b, const float *grad, int mean, float lr, float eps) {
    float sum[HT_MAX_DIM];
    memset(sum, 0, 4u * t->dim);
    for (uint32_t bag = 0; bag < b->bags; ++bag) {
        uint32_t count = b->offsets[bag + 1] - b->offsets[bag];
        if (!count) continue;
        const float *src = grad + (size_t)bag * t->dim;
        if (count == 1) ht_add_grad(sum, src, t->dim, 1.0f);
        else ht_add_repeated_grad(sum, src, t->dim, mean ? 1.0f / (float)count : 1.0f, count);
    }
    HtRow *slot = b->unique[0].slot;
    ht_bwd_row(t, (uint8_t *)t->cpu_cache + (size_t)(slot - t->slots) * t->stride, sum, lr, eps);
    slot->dirty = true;
}

typedef struct {
    const HtTable *table;
    const HtBatch *batch;
    const uint32_t *unique, *links;
    const float *grad;
    float lr, eps;
    int mean;
} HtBwdCpu;

/* Each worker owns disjoint cache slots. Keep the linked CSR order for every
 * feature and keep the accumulator's sum of squares in scalar order. */
static void ht_bwd_cpu(void *ctx, int tid, int nt) {
    const HtBwdCpu *c = ctx;
    const HtTable *t = c->table;
    const HtBatch *b = c->batch;
    const uint32_t *links = c->links;
    float sum[HT_MAX_DIM];
    uint32_t first = b->used * (unsigned)tid / (unsigned)nt;
    uint32_t last = b->used * (unsigned)(tid + 1) / (unsigned)nt;
    for (uint32_t i = first; i < last; ++i) {
        memset(sum, 0, 4u * t->dim);
        for (uint32_t j = c->unique[2u * i + 1]; j != HT_NIL; j = links[2u * j + 1]) {
            uint32_t bag = links[2u * j];
            float scale = c->mean ? 1.0f / (float)(b->offsets[bag + 1] - b->offsets[bag]) : 1.0f;
            const float *src = c->grad + (size_t)bag * t->dim;
            ht_add_grad(sum, src, t->dim, scale);
        }
        ht_bwd_row(t, (uint8_t *)t->cpu_cache + (size_t)c->unique[2u * i] * t->stride, sum, c->lr, c->eps);
    }
}

/* Amortize a pool dispatch over enough feature work, and don't start more
 * workers than there are independent units. The pool also caps the fanout. */
static int ht_cpu_workers(uint64_t features, uint32_t units) {
    uint32_t nt = (uint32_t)(features / 262144u);
    if (nt > units) nt = units;
    if (nt > RT_POOL_MAX_THREADS) nt = RT_POOL_MAX_THREADS;
    return nt > 1 ? (int)nt : 1;
}

/* Launch over remapped slot indices only. Readiness is a device-side wait;
 * synchronization at the end protects the temporary metadata allocation. */
static bool ht_compute_gpu(RtState *st, HtState *hs, HtTable *t, HtBatch *b, RtSlot *io,
                           uint32_t mean, uint32_t *work, bool backward, float lr, float eps, HtError e) {
    RtCudaStreamsState *ss = st->streams_state;
    /* If a collective is queued before this cache event, don't enter an
     * unbounded cuStreamSynchronize waiting on a dead peer. */
    if (t->pending) {
        for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
            if (g_dist_groups[i].active && g_dist_groups[i].is_nccl && !rt_dist_group_foreign(i)) {
                if (!ht_stage_drain(st, t, e)) return false;
                break;
            }
        }
    }
    size_t offsets = ((size_t)b->bags + 1) * 4;
    size_t rest = (size_t)(backward ? (b->used + b->n) * 2u : b->n) * 4;
    CUdeviceptr p = 0;
    size_t allocated = 0;
    if (!rt_cuda_alloc_dev(st, offsets + rest, &p, &allocated))
        return ht_fail(e, "ERR_OOM", "cannot allocate hybrid device work buffer");
    CUresult r = st->cu.cuMemcpyHtoD_v2(p, work, offsets + rest);
    if (r == CUDA_SUCCESS && t->pending) r = ss->cuStreamWaitEvent(st->cu.stream, t->ready, 0);
    if (r == CUDA_SUCCESS) {
        CUdeviceptr data = p + offsets, links = data + (size_t)b->used * 8;
        uint32_t half = t->bf16;
        if (backward) {
            void *params[] = {&t->gpu_cache, &p, &data, &links, &io->dev_ptr, &t->stride,
                              &t->dim, &half, &mean, &lr, &eps};
            uint32_t threads = t->dim >= 128 ? 128 : (t->dim + 31) & ~31u;
            r = st->cu.cuLaunchKernel(hs->bwd, b->used, 1, 1, threads, 1, 1,
                                       t->dim * 4, st->cu.stream, params, NULL);
        } else {
            void *params[] = {&t->gpu_cache, &p, &data, &io->dev_ptr, &t->stride, &t->dim, &half, &mean};
            r = st->cu.cuLaunchKernel(hs->fwd, b->bags, (t->dim + 127) / 128, 1, 128, 1, 1,
                                       0, st->cu.stream, params, NULL);
        }
        if (r == CUDA_SUCCESS) {
            st->cuda_launches++;
            r = rt_cuda_sync(st);
            if (r == CUDA_SUCCESS) t->pending = false;
        }
    }
    rt_cuda_free_dev(st, p, allocated);
    return r == CUDA_SUCCESS || ht_cuda_error(e, "hybrid CUDA compute", r);
}

static bool ht_compute(RtState *st, HtState *hs, HtTable *t, HtBatch *b, RtSlot *io,
                       int mean, bool backward, float lr, float eps, HtError e) {
    if (backward && b->used == 0) return true;
    if (!st->is_cuda && !backward) {
        HtFwdCpu ctx = {t, b, io->host_ptr, mean};
        int nt = ht_cpu_workers((uint64_t)(b->n + b->bags) * t->dim, b->bags);
        rt_pool_run(&st->pool, nt, ht_fwd_cpu, &ctx);
        return true;
    }
    if (!st->is_cuda && b->used == 1) {
        ht_bwd_single_cpu(t, b, io->host_ptr, mean, lr, eps);
        return true;
    }
    size_t off = (size_t)b->bags + 1;
    size_t rest = backward ? (size_t)(b->used + b->n) * 2 : b->n;
    uint32_t *work = malloc((off + rest) * sizeof(uint32_t));
    if (!work) return ht_fail(e, "ERR_OOM", "cannot allocate hybrid compute scratch");
    if (st->is_cuda) memcpy(work, b->offsets, off * sizeof(uint32_t));
    if (backward) ht_link(b, work + off, work + off + 2u * b->used, t);
    else for (uint32_t j = 0; j < b->n; ++j)
        work[off + j] = (uint32_t)(b->unique[b->refs[j]].slot - t->slots);
    bool ok = true;
    if (st->is_cuda) ok = ht_compute_gpu(st, hs, t, b, io, (uint32_t)mean, work, backward, lr, eps, e);
    else {
        HtBwdCpu ctx = {t, b, work + off, work + off + 2u * b->used, io->host_ptr, lr, eps, mean};
        int nt = ht_cpu_workers((uint64_t)(b->n + b->used) * t->dim, b->used);
        rt_pool_run(&st->pool, nt, ht_bwd_cpu, &ctx);
    }
    free(work);
    if (ok && backward) for (uint32_t i = 0; i < b->used; ++i) b->unique[i].slot->dirty = true;
    return ok;
}

static bool ht_create(RtState *st, char **a, int n, uint64_t *id, HtError e) {
    uint64_t rows = 0, dim = 0, cap = 0;
    if (n != 7 || !rt_parse_u64(a[0], &rows) || !rt_parse_u64(a[1], &dim) || !rt_parse_u64(a[2], &cap))
        return ht_fail(e, "ERR_PARSE", "HYBRID_TBE_CREATE expects rows dim cache_rows dtype backing weights acc");
    bool bf16 = strcmp(a[3], "bf16") == 0;
    bool ram = strcmp(a[4], "ram") == 0, ro = strcmp(a[4], "ro") == 0;
    if ((!bf16 && strcmp(a[3], "f32")) || (!ram && !ro && strcmp(a[4], "rw")) ||
        (ram != (strcmp(a[5], "-") == 0)) || ((ram || ro) && strcmp(a[6], "-")))
        return ht_fail(e, "ERR_INVALID_ARG", "hybrid dtype/backing/path mismatch");
    size_t row_bytes = (size_t)dim * (bf16 ? 2u : 4u);
    if (!dim || dim > HT_MAX_DIM || !cap || cap > HT_MAX_SLOTS || cap > rows ||
        rows > RT_MAX_SLOT_BYTES / row_bytes || rows > SIZE_MAX / row_bytes ||
        (!ro && (rows > RT_MAX_SLOT_BYTES / 4 || rows > SIZE_MAX / 4)))
        return ht_fail(e, "ERR_RANGE", "hybrid table or cache dimensions out of range");
    HtState *hs = st->hybrid_tbe_state;
    if (!hs) {
        hs = calloc(1, sizeof(*hs));
        if (!hs) return ht_fail(e, "ERR_OOM", "cannot allocate hybrid runtime state");
        st->hybrid_tbe_state = hs;
    }
    HtTable *t = NULL;
    for (int i = 0; i < HT_MAX_TABLES; ++i) if (!hs->tables[i].id) { t = &hs->tables[i]; break; }
    if (!t || hs->serial >= (UINT64_C(1) << 59))
        return ht_fail(e, "ERR_OOM", "hybrid table handle limit reached");
    t->rows = rows;
    t->dim = (uint32_t)dim;
    t->cap = (uint32_t)cap;
    t->weight_bytes = (uint32_t)row_bytes;
    t->stride = ((t->weight_bytes + 3u) & ~3u) + 4;
    t->bf16 = bf16;
    t->readonly = ro;
    if (!ht_open_map(st, &t->weights, a[5], (size_t)rows * row_bytes, ro, e) ||
        (!ro && !ht_open_map(st, &t->accum, a[6], (size_t)rows * 4, false, e))) goto fail;
    if (t->accum.file && t->accum.dev == t->weights.dev && t->accum.ino == t->weights.ino) {
        ht_fail(e, "ERR_INVALID_ARG", "hybrid weights and accumulator files must be distinct");
        goto fail;
    }
    t->buckets = ht_bucket_count(t->cap);
    t->hash = calloc(t->buckets, sizeof(*t->hash));
    t->slots = calloc(t->cap, sizeof(*t->slots));
    if (!t->hash || !t->slots) { ht_fail(e, "ERR_OOM", "cannot allocate hybrid LRU metadata"); goto fail; }
    t->head = &t->slots[0];
    t->tail = &t->slots[t->cap - 1];
    for (uint32_t i = 0; i < t->cap; ++i) {
        HtRow *s = &t->slots[i];
        s->key = UINT64_MAX;
        s->prev = i ? s - 1 : NULL;
        s->next = i + 1 < t->cap ? s + 1 : NULL;
    }
    if (st->is_cuda) {
        if (!ht_cuda_init(st, hs, e)) goto fail;
        CUresult r = st->cu.cuMemAlloc_v2(&t->gpu_cache, (size_t)t->cap * t->stride);
        if (r == CUDA_SUCCESS) r = st->cu.cuEventCreate(&t->ready, 2u);
        if (r != CUDA_SUCCESS) { ht_cuda_error(e, "hybrid cache allocation", r); goto fail; }
    } else {
        t->cpu_cache = calloc(t->cap, t->stride);
        if (!t->cpu_cache) { ht_fail(e, "ERR_OOM", "cannot allocate hybrid CPU cache"); goto fail; }
    }
    /* Table IDs are session-local and never reused, including after FREE. */
    *id = t->id = (++hs->serial + 1 + st->handle_seed) & ((UINT64_C(1) << 60) - 1);
    return true;
fail:
    ht_release(st, t);
    return false;
}

static HtTable *ht_lookup(RtState *st, uint64_t id) {
    HtState *hs = st->hybrid_tbe_state;
    if (hs && id) for (int i = 0; i < HT_MAX_TABLES; ++i) if (hs->tables[i].id == id) return &hs->tables[i];
    return NULL;
}

static void ht_stats(RtState *st, const HtTable *t, char *out, size_t n) {
    double total = (double)t->hits + (double)t->misses;
    size_t cache = (size_t)t->cap * t->stride;
    size_t hbm = st->is_cuda ? cache + t->stage_bytes : 0;
    /* The session-wide pinned index scratch is shared, not per-table. */
    /* host_bytes includes virtual backing mappings, not resident-set bytes. */
    size_t host = t->weights.bytes + t->accum.bytes + t->stage_bytes + (st->is_cuda ? 0 : cache) +
                  t->cap * sizeof(*t->slots) + t->buckets * sizeof(*t->hash);
    snprintf(out, n, "hits=%" PRIu64 " misses=%" PRIu64 " hit_rate=%.9f evictions=%" PRIu64
             " dirty_writebacks=%" PRIu64 " hbm_bytes=%zu host_bytes=%zu",
             t->hits, t->misses, total ? (double)t->hits / total : 0.0, t->evictions, t->writes, hbm, host);
}

typedef enum {
    HT_PREFETCH, HT_FWD, HT_BWD_ADAGRAD, HT_FREE, HT_STATS, HT_SYNC, HT_FLUSH,
    HT_CREATE, HT_DENSE, HT_QCOMMS, HT_UNKNOWN
} HtVerb;

static bool ht_batch_op(RtState *st, HtTable *t, HtVerb verb, char **a, int n, uint64_t *ret, HtError e) {
    uint64_t ids = 0, off = 0, grad = 0;
    int mean = 0;
    AlienArg lr = {0}, eps = {0};
    bool compute = verb != HT_PREFETCH, backward = verb == HT_BWD_ADAGRAD;
    if (n != (backward ? 6 : compute ? 3 : 1) || !rt_parse_u64(a[0], &ids) ||
        (compute && (!rt_parse_u64(a[1], &off) || !off || !rt_parse_int(a[2], &mean) || mean < 0 || mean > 1)))
        return ht_fail(e, "ERR_PARSE", "invalid hybrid prefetch or CSR arguments");
    if (backward && (!rt_parse_u64(a[3], &grad) || !rt_parse_scalar_val(DT_F32, a[4], &lr) ||
                     !rt_parse_scalar_val(DT_F32, a[5], &eps) || !isfinite(lr.val.f32) ||
                     !isfinite(eps.val.f32) || lr.val.f32 < 0 || eps.val.f32 <= 0))
        return ht_fail(e, "ERR_INVALID_ARG", "hybrid Adagrad needs finite lr >= 0 and eps > 0");
    if (backward && t->readonly)
        return ht_fail(e, "ERR_INVALID_ARG", "hybrid backward rejects read-only backing");
    HtBatch b = {0};
    bool ok = ht_prepare(st, t, &b, ids, off, e);
    int os = -1;
    RtSlot *io = NULL;
    int64_t elems = (int64_t)b.bags * t->dim;
    if (ok && backward) {
        io = rt_lookup_handle(st, grad);
        if (!io || io->is_mmap || rt_slot_is_readonly(io) || io->is_kv_pool || io->is_cuda != st->is_cuda ||
            io->dtype != DT_F32 || io->numel != elems)
            ok = ht_fail(e, "ERR_INVALID_ARG", "hybrid bag gradients must be a matching f32 tensor");
        *ret = b.used;
    }
    if (ok && verb == HT_FWD) {
        os = rt_alloc_slot_ex(st, DT_F32, elems, false, ret, e.msg, e.size);
        if (os < 0) { strcpy(e.code, "ERR_OOM"); ok = false; }
        else io = &st->slots[os];
    }
    HtState *hs = st->hybrid_tbe_state;
    if (ok) ok = ht_resolve(st, hs, t, &b, e);
    if (ok && compute) ok = ht_compute(st, hs, t, &b, io, mean, backward, lr.val.f32, eps.val.f32, e);
    if (!ok && os >= 0) rt_free_slot_idx(st, os);
    ht_batch_free(&b);
    return ok;
}

/* A preallocated GEMM does not wait for the comm stream. It can be an MLP
 * layer or a DCN projection; active compute-stream ordering is preserved. */
static bool ht_dense(RtState *st, char **a, int n, HtError e) {
    uint64_t ah, bh, oh;
    int m, k, cols, repeats;
    if (n != 7 || !rt_parse_u64(a[0], &ah) || !rt_parse_u64(a[1], &bh) || !rt_parse_u64(a[2], &oh) ||
        !rt_parse_int(a[3], &m) || !rt_parse_int(a[4], &cols) || !rt_parse_int(a[5], &k) ||
        !rt_parse_int(a[6], &repeats) || m <= 0 || cols <= 0 || k <= 0 || repeats <= 0 || repeats > 1024)
        return ht_fail(e, "ERR_INVALID_ARG", "expected dense input weight output m n k repeats (1..1024)");
    if (!st->is_cuda || !st->cublas.loaded) return ht_fail(e, "ERR_UNSUPPORTED", "dense helper requires CUDA cuBLAS");
    RtCudaStreamsState *ss = st->streams_state;
    if (ss && st->cu.stream == ss->comm_stream)
        return ht_fail(e, "ERR_INVALID_ARG", "dense helper needs a compute stream, not the comm stream");
    RtSlot *in = rt_lookup_handle(st, ah), *w = rt_lookup_handle(st, bh), *out = rt_lookup_handle(st, oh);
    if (!in || !w || !out || in->is_kv_pool || w->is_kv_pool || out->is_kv_pool)
        return ht_fail(e, "ERR_INVALID_ARG", "dense helper requires live tensor handles");
    HtState *hs = st->hybrid_tbe_state;
    if (hs && hs->producer && hs->dense_stream != st->cu.stream) {
        /* GEMM only writes float slots, which do not alias integer slots.
         * The serial dispatcher invalidates the fence on any other producer
         * RPC. Neither BATCH nor graph capture can contain a hybrid verb. */
        CUresult r = st->cu.cuEventRecord(hs->producer, st->cu.stream);
        if (r != CUDA_SUCCESS) return ht_cuda_error(e, "hybrid dense prefix", r);
        hs->dense_stream = st->cu.stream;
    }
    for (int i = 0; i < repeats; ++i) {
        if (!rt_cublas_gemm(st, in, w, out, m, cols, k, false, false, e.msg, e.size)) {
            strcpy(e.code, "ERR_CUBLAS");
            return false;
        }
    }
    return true;
}

#define HT_QMAX RT_NCCL_PRECONNECT_MAX_WORLD

typedef struct {
    uint64_t send[HT_QMAX], recv[HT_QMAX];
} HtSplits;

/* The counts are rows; the offsets are byte offsets into encoded tensors.
 * Count parsing cannot overrun the slot, including the aggregate split sum. */
static bool ht_splits(const char *s, unsigned w, size_t row_bytes, size_t total,
                      uint64_t *counts, size_t *off) {
    off[0] = 0;
    for (unsigned i = 0; i < w; ++i) {
        const char *end = strchr(s, ',');
        size_t n = end ? (size_t)(end - s) : strlen(s);
        char tok[21];
        if (!n || n >= sizeof(tok) || (!!end != (i + 1 < w))) return false;
        memcpy(tok, s, n);
        tok[n] = 0;
        if (!rt_parse_u64(tok, &counts[i]) || counts[i] > (total - off[i]) / row_bytes) return false;
        off[i + 1] = off[i] + (size_t)counts[i] * row_bytes;
        if (end) s = end + 1;
    }
    return off[w] == total;
}

/* First validate the standard NCCL operation header (seq, codec and stride).
 * Then all-gather the split descriptors and check the entire transpose on
 * every rank before any variable-size point-to-point transfer is issued. */
static bool ht_qschedule(RtState *st, RtDistGroup *pg, int pgid, int64_t seq, int dim, RtDtype dt,
                         const HtSplits *mine, HtError e) {
    int w = pg->world_size;
    HtSplits all[HT_QMAX];
    if (w == 1) all[0] = *mine;
    else {
        DistPreflight pf = {pgid, 13, seq, 0, (int32_t)dt, dim};
        if (!dist_nccl_preflight(st, pg, &pf, true, NULL, e.code, e.msg, e.size)) return false;
        CUdeviceptr dev = 0;
        size_t allocated = 0, rec = sizeof(*mine), bytes = rec * (size_t)w;
        if (!rt_cuda_alloc_dev(st, bytes, &dev, &allocated)) {
            rt_nccl_abort_comm(pg);
            return ht_fail(e, "ERR_OOM", "cannot allocate QComms schedule buffer");
        }
        CUdeviceptr src = dev + (size_t)pg->rank * rec;
        bool ok = st->cu.cuMemcpyHtoD_v2(src, mine, rec) == CUDA_SUCCESS &&
                  g_nccl.ncclAllGather((const void *)(uintptr_t)src, (void *)(uintptr_t)dev, rec,
                                       ncclUint8, pg->nccl_comm, st->cu.stream) == ncclSuccess;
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
    for (int from = 0; from < w; ++from) for (int to = 0; to < w; ++to) {
        if (all[from].send[to] != all[to].recv[from]) {
            if (w > 1) rt_nccl_abort_comm(pg);
            return ht_fail(e, "ERR_DIST_SCHEDULE_MISMATCH", "QComms send/receive splits disagree");
        }
    }
    return true;
}

static bool ht_qexchange(RtState *st, RtDistGroup *pg, CUstream comm, CUdeviceptr in, CUdeviceptr out,
                          const size_t *so, const size_t *ro) {
    int r = pg->rank, w = pg->world_size;
    size_t local = so[r + 1] - so[r];
    if (local && st->cu.cuMemcpyDtoDAsync_v2(out + ro[r], in + so[r], local, comm) != CUDA_SUCCESS) return false;
    if (w == 1) return true;
    if (g_nccl_p2p.ncclGroupStart() != ncclSuccess) return false;
    bool ok = true;
    for (int k = 1; k < w; ++k) {
        int to = (r + k) % w, from = (r - k + w) % w;
        size_t ns = so[to + 1] - so[to], nr = ro[from + 1] - ro[from];
        if (ns && g_nccl_p2p.ncclSend((const void *)(uintptr_t)(in + so[to]), ns, ncclUint8, to,
                                     pg->nccl_comm, comm) != ncclSuccess) ok = false;
        if (nr && g_nccl_p2p.ncclRecv((void *)(uintptr_t)(out + ro[from]), nr, ncclUint8, from,
                                     pg->nccl_comm, comm) != ncclSuccess) ok = false;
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

/* BF16 elements or packed rows with a little-endian f32 scale followed by
 * signed int8 codes. For asynchronous calls the caller owns both slot
 * lifetimes and must not free, recycle, or use them until completion. */
static bool ht_qcomms(RtState *st, char **a, int n, HtError e) {
    int pgid, dim, wait, done;
    int64_t seq;
    uint64_t in_h, out_h;
    if (n != 10 || !rt_parse_int(a[0], &pgid) || !rt_parse_i64(a[1], &seq) || seq < 0 ||
        !rt_parse_u64(a[2], &in_h) || !rt_parse_u64(a[3], &out_h) ||
        !rt_parse_int(a[5], &dim) || dim < 1 || dim > (int)HT_MAX_DIM ||
        !rt_parse_int(a[6], &wait) || !rt_parse_int(a[7], &done))
        return ht_fail(e, "ERR_PARSE", "invalid hybrid QComms arguments");
    RtDtype dt = strcmp(a[4], "bf16") == 0 ? DT_BF16 : DT_U8;
    if (dt == DT_U8 && strcmp(a[4], "int8")) return ht_fail(e, "ERR_INVALID_ARG", "QComms codec must be bf16 or int8");
    if (!st->is_cuda || !st->cu.cuMemcpyDtoDAsync_v2 || !st->cu.cuEventRecord)
        return ht_fail(e, "ERR_UNSUPPORTED", "hybrid QComms requires CUDA async copies and events");
    RtDistGroup *pg = rt_p2p_group(st, pgid, e.code, e.msg, e.size);
    if (!pg) return false;
    if (pg->world_size > HT_QMAX) return ht_fail(e, "ERR_UNSUPPORTED", "QComms requires preconnected NCCL peers");
    RtSlot *in = rt_lookup_handle(st, in_h), *out = rt_lookup_handle(st, out_h);
    if (!in || !out || !in->is_cuda || !out->is_cuda || in->is_kv_pool || out->is_kv_pool || in == out ||
        in->dtype != dt || out->dtype != dt)
        return ht_fail(e, "ERR_INVALID_ARG", "QComms requires distinct encoded CUDA tensors");
    size_t row = dt == DT_BF16 ? (size_t)dim * 2 : (size_t)dim + 4;
    HtSplits counts = {0};
    size_t so[HT_QMAX + 1], ro[HT_QMAX + 1];
    unsigned w = (unsigned)pg->world_size;
    if (!ht_splits(a[8], w, row, in->nbytes, counts.send, so) ||
        !ht_splits(a[9], w, row, out->nbytes, counts.recv, ro))
        return ht_fail(e, "ERR_INVALID_ARG", "QComms counts must span encoded tensors exactly");
    RtCudaStreamsState *ss = rt_streams_ensure(st, e.code, e.msg, e.size);
    if (!ss || !rt_streams_ensure_comm(st, ss, e.code, e.msg, e.size) ||
        !rt_streams_check_event_opt(ss, wait, "wait", e.code, e.msg, e.size) ||
        !rt_streams_check_event_opt(ss, done, "done", e.code, e.msg, e.size)) return false;
    if (wait && !ss->event_recorded[wait]) return ht_fail(e, "ERR_INVALID_ARG", "QComms wait event was not recorded");
    if (st->cu.stream == ss->comm_stream)
        return ht_fail(e, "ERR_INVALID_ARG", "QComms requires an independent active compute stream");
    if (w > 1 && !rt_streams_wait_comm(st, false))
        return ht_fail(e, "ERR_DIST_TIMEOUT", "QComms previous transfer has not finished");
    if (!ht_qschedule(st, pg, pgid, seq, dim, dt, &counts, e)) return false;
    if (ht_qproducer(st, ss, wait, e) && ht_qexchange(st, pg, ss->comm_stream, in->dev_ptr, out->dev_ptr, so, ro) &&
        (done ? rt_streams_record_event_on(st, ss, ss->comm_stream, done, e.code, e.msg, e.size)
              : rt_streams_wait_comm(st, false))) return true;
    /* Peers may have enqueued a matching transfer. For a self-copy, just
     * drain local work without aborting any communicator. */
    if (w > 1) rt_nccl_abort_comm(pg);
    if (!rt_streams_wait_comm(st, w > 1)) st->poisoned = true;
    return ht_fail(e, "ERR_DIST_NCCL", "QComms grouped exchange or completion failed");
}

static bool ht_table_dispatch(RtState *st, HtVerb verb, char **a, int n, uint64_t *value,
                               bool *numeric, char *payload, size_t size, HtError e) {
    uint64_t id = 0;
    if (n < 1 || !rt_parse_u64(a[0], &id)) return ht_fail(e, "ERR_PARSE", "hybrid table id required");
    HtTable *t = ht_lookup(st, id);
    if (!t) return ht_fail(e, "ERR_STALE_HANDLE", "stale hybrid table id");
    if (verb == HT_PREFETCH || verb == HT_FWD || verb == HT_BWD_ADAGRAD) {
        *numeric = verb != HT_PREFETCH;
        return ht_batch_op(st, t, verb, a + 1, n - 1, value, e);
    }
    if (verb == HT_FREE) {
        bool discard = n == 2 && strcmp(a[1], "discard") == 0;
        if (n != 1 && !discard) return ht_fail(e, "ERR_PARSE", "hybrid FREE expects table [discard]");
        if (!(discard ? ht_stage_drain(st, t, e) : ht_flush(st, t, e))) return false;
        ht_release(st, t);
        return true;
    }
    if (n != 1) return ht_fail(e, "ERR_PARSE", "hybrid verb takes one table id");
    if (verb == HT_STATS) { ht_stats(st, t, payload, size); return true; }
    if (verb == HT_SYNC) return ht_stage_drain(st, t, e);
    if (verb == HT_FLUSH) return ht_flush(st, t, e);
    return ht_fail(e, "ERR_PARSE", "unknown HYBRID_TBE verb");
}

/* Identify the verb before inspecting its arguments or looking up a table. */
static HtVerb ht_parse_verb(const char *suffix) {
    static const char *const names[HT_UNKNOWN] = {
        [HT_PREFETCH] = "PREFETCH", [HT_FWD] = "FWD", [HT_BWD_ADAGRAD] = "BWD_ADAGRAD",
        [HT_FREE] = "FREE", [HT_STATS] = "STATS", [HT_SYNC] = "SYNC", [HT_FLUSH] = "FLUSH",
        [HT_CREATE] = "CREATE", [HT_DENSE] = "DENSE", [HT_QCOMMS] = "QCOMMS"
    };
    for (HtVerb v = 0; v < HT_UNKNOWN; ++v) if (names[v] && !strcmp(suffix, names[v])) return v;
    return HT_UNKNOWN;
}

RT_NOINLINE static int ht_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                           char *payload, size_t size, char *code, char *msg, size_t msg_size) {
    static const char prefix[] = "HYBRID_TBE_";
    if (strncmp(verb, prefix, sizeof(prefix) - 1)) return 0;
    HtError e = {code, msg, msg_size};
    HtVerb op = ht_parse_verb(verb + sizeof(prefix) - 1);
    if (op == HT_UNKNOWN) {
        ht_fail(e, "ERR_PARSE", "unknown HYBRID_TBE verb");
        return -1;
    }
    if (st->cu.is_capturing) {
        ht_fail(e, "ERR_CAPTURE", "hybrid cache and QComms cannot run during graph capture");
        return -1;
    }
    uint64_t value = 0;
    bool numeric = false, ok;
    char **args = toks + 3;
    int n = ntoks - 3;
    if (op == HT_CREATE) {
        numeric = true;
        ok = ht_create(st, args, n, &value, e);
    } else if (op == HT_DENSE) ok = ht_dense(st, args, n, e);
    else if (op == HT_QCOMMS) ok = ht_qcomms(st, args, n, e);
    else ok = ht_table_dispatch(st, op, args, n, &value, &numeric, payload, size, e);
    if (!ok) return -1;
    if (numeric) snprintf(payload, size, "%" PRIu64, value);
    return 1;
}

#endif /* ALIEN_ML_RT_HYBRID_TBE_H */
