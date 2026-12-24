#ifndef ALIEN_ML_RT_HYBRID_TBE_H
#define ALIEN_ML_RT_HYBRID_TBE_H

#include "rt_common.h"
#include "rt_cuda_streams.h"
#if defined(__AVX512F__) || defined(__SSE2__)
#include <immintrin.h>
#endif

/* One flattened table with CSR sum/mean bags. The mmap files contain raw native
 * f32/bf16 weights and optional f32 row accumulators, with no header. Exclusive
 * access to writable files is the caller's responsibility. FLUSH syncs both files,
 * but is not a crash-atomic checkpoint across two files. An anonymous accumulator
 * is session-local. Cache keys/slots never escape to clients. Pure-integer LRU/hash
 * cache management, CSR/dedup/victim/resolve/link/remap, create/batch/flush/stats
 * planning, verb parsing, and QComms split/schedule verification live in freestanding
 * Typed Alien-S (ext/ml/kernels/rt_hybrid_tbe_leaves.aln). */
#define HT_MAX_TABLES 64
#define HT_MAX_SLOTS 1048576u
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
    uint32_t n, bags, used, misses, b_buckets;
    HtUnique *unique, s_unique[16];
    uint32_t *storage, *offsets, *refs, *hash, s_storage[64];
} HtBatch;

typedef struct {
    int64_t verb, err, arg_err;
    uint64_t u0, u1, u2, u3, u4, u5, u6, u7, flags;
} HtCmd;

typedef struct {
    uint64_t send[HT_QMAX], recv[HT_QMAX];
} HtSplits;

typedef enum {
    HT_PREFETCH,
    HT_FWD,
    HT_BWD_ADAGRAD,
    HT_FREE,
    HT_STATS,
    HT_SYNC,
    HT_FLUSH,
    HT_CREATE,
    HT_DENSE,
    HT_QCOMMS,
    HT_UNKNOWN
} HtVerb;

_Static_assert(sizeof(HtRow) == 32 && offsetof(HtRow, key) == 0 && offsetof(HtRow, prev) == 8 &&
                   offsetof(HtRow, next) == 12 && offsetof(HtRow, chain) == 16 && offsetof(HtRow, chain_prev) == 20 &&
                   offsetof(HtRow, bucket) == 24 && offsetof(HtRow, dirty) == 28 && offsetof(HtRow, pinned) == 29 &&
                   offsetof(HtRow, pad) == 30,
               "HtRow ABI layout must match rt_hybrid_tbe_leaves.aln");
_Static_assert(sizeof(HtMeta) == 48 && offsetof(HtMeta, hits) == 0 && offsetof(HtMeta, misses) == 8 &&
                   offsetof(HtMeta, evictions) == 16 && offsetof(HtMeta, writes) == 24 && offsetof(HtMeta, cap) == 32 &&
                   offsetof(HtMeta, buckets) == 36 && offsetof(HtMeta, head) == 40 && offsetof(HtMeta, tail) == 44 &&
                   sizeof(HtUnique) == 32 && offsetof(HtUnique, key) == 0 && offsetof(HtUnique, slot) == 8 &&
                   offsetof(HtUnique, head) == 12 && offsetof(HtUnique, miss) == 16 && offsetof(HtUnique, pad) == 20 &&
                   offsetof(HtUnique, pad2) == 24 && sizeof(HtSplits) == 256 && offsetof(HtSplits, send) == 0 &&
                   offsetof(HtSplits, recv) == 128,
               "HtMeta/HtUnique/HtSplits ABI layouts must match rt_hybrid_tbe_leaves.aln");
_Static_assert(sizeof(HtCmd) == 96 && offsetof(HtCmd, verb) == 0 && offsetof(HtCmd, err) == 8 &&
                   offsetof(HtCmd, arg_err) == 16 && offsetof(HtCmd, u0) == 24 && offsetof(HtCmd, u1) == 32 &&
                   offsetof(HtCmd, u2) == 40 && offsetof(HtCmd, u3) == 48 && offsetof(HtCmd, u4) == 56 &&
                   offsetof(HtCmd, u5) == 64 && offsetof(HtCmd, u6) == 72 && offsetof(HtCmd, u7) == 80 &&
                   offsetof(HtCmd, flags) == 88,
               "HtCmd ABI layout must match rt_hybrid_tbe_leaves.aln");
_Static_assert(HT_MAX_TABLES == 64 && HT_MAX_SLOTS == 1048576u && HT_MAX_DIM == 4096u && HT_MAX_BATCH == 1048576u &&
                   HT_STAGE_LIMIT == 268435456u && HT_NIL == 4294967295u && HT_QMAX == 16 &&
                   RT_MAX_SLOT_BYTES == UINT64_C(68719476736) && RT_POOL_MAX_THREADS == 16 && DT_I32 == 2 &&
                   DT_I64 == 4 && DT_BF16 == 8 && DT_U8 == 9 && HT_PREFETCH == 0 && HT_FWD == 1 &&
                   HT_BWD_ADAGRAD == 2 && HT_FREE == 3 && HT_STATS == 4 && HT_SYNC == 5 && HT_FLUSH == 6 &&
                   HT_CREATE == 7 && HT_DENSE == 8 && HT_QCOMMS == 9 && HT_UNKNOWN == 10,
               "Ht constants/enums must match rt_hybrid_tbe_leaves.aln");

#ifdef ALIEN_ML_HAVE_W7B_LEAVES
extern int64_t ht_as_parse_cmd(const uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t ht_as_geom(int64_t, int64_t, int64_t, int64_t);
extern int64_t ht_as_find_table(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t ht_as_plan_batch(int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t ht_as_stats_bytes(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                                 uint8_t *, int64_t);
extern int64_t ht_as_slots_init(uint8_t *, int64_t, uint8_t *, int64_t, uint8_t *, int64_t, int64_t, int64_t);
extern int64_t ht_as_prepare_batch(const uint32_t *, int64_t, const uint32_t *, int64_t, const uint64_t *, int64_t,
                                   const uint32_t *, int64_t, uint64_t *, int64_t, uint32_t *, int64_t, uint64_t *,
                                   int64_t);
extern int64_t ht_as_reserve_victims(uint8_t *, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t, uint8_t *,
                                     int64_t, int64_t);
extern int64_t ht_as_resolve_commit(uint8_t *, int64_t, uint8_t *, int64_t, uint8_t *, int64_t, const uint8_t *,
                                    int64_t, int64_t, int64_t);
extern int64_t ht_as_dirty_op(int64_t, uint8_t *, int64_t, uint8_t *, int64_t, uint8_t *, int64_t, int64_t, int64_t);
extern int64_t ht_as_build_work(int64_t, int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t, uint8_t *,
                                int64_t, uint8_t *, int64_t, int64_t, int64_t, int64_t);
extern int64_t ht_as_parse_splits(const uint8_t *, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t, uint8_t *,
                                  int64_t);
extern int64_t ht_as_verify_qschedule(const uint8_t *, int64_t, int64_t);
#else
#error "ext/ml/rt_hybrid_tbe.h requires -DALIEN_ML_HAVE_W7B_LEAVES + rt_hybrid_tbe_leaves.o"
#endif

static bool ht_fail(HtError e, const char *code, const char *msg) {
    return strcpy(e.code, code), snprintf(e.msg, e.size, "%s", msg), false;
}

static bool ht_cuda_error(HtError e, const char *op, CUresult code) {
    return strcpy(e.code, "ERR_CUDA"), snprintf(e.msg, e.size, "%s failed: %d", op, (int)code), false;
}

static bool ht_open_map(const RtState *st, HtMap *m, const char *path, size_t bytes, bool ro, HtError e) {
    bool file = strcmp(path, "-") != 0;
    struct stat sb = {0};
    int fd = -1;
    if (file) {
        RtPathRef ref;
        const char *pcode = NULL, *pmsg = NULL;
        if (!rt_pg_resolve(st, path, !ro, &ref, &pcode, &pmsg)) return ht_fail(e, pcode, pmsg);
        bool unsafe_path = ref.unsafe;
        fd = openat(ref.dirfd, ref.leaf,
                    (ro ? O_RDONLY : O_RDWR) | O_CLOEXEC | O_NONBLOCK | (unsafe_path ? 0 : O_NOFOLLOW));
        rt_pg_release(&ref);
        if (fd < 0) return ht_fail(e, "ERR_IO", "cannot open hybrid backing file");
        if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode) || sb.st_size < 0 || (uint64_t)sb.st_size < bytes)
            return close(fd), ht_fail(e, "ERR_IO", "hybrid backing must be a regular file of the requested size");
        if (!ro && !unsafe_path && sb.st_uid != geteuid())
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
static bool ht_map_extent(const HtMap *m, HtError e) {
    struct stat sb;
    return !m->file || (fstat(m->fd, &sb) == 0 && sb.st_size >= 0 && (uint64_t)sb.st_size >= m->bytes) ||
           ht_fail(e, "ERR_IO", "hybrid backing was shortened or cannot be stat'ed");
}

static bool ht_backing_extent(const HtTable *t, HtError e) {
    return ht_map_extent(&t->weights, e) && ht_map_extent(&t->accum, e);
}

/* Only mmap copies enter the per-thread signal guard. Never expose a mapped
 * pointer to CUDA or retain a cache pointer to a possibly truncated file. */
static bool ht_copy_backing(void *dst, const void *src, const HtMap *m, size_t n, HtError e) {
    return !m->file
               ? (memcpy(dst, src, n), true)
               : rt_memcpy_sigbus_guarded(dst, src, n) || ht_fail(e, "ERR_IO", "hybrid backing I/O fault (SIGBUS)");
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
    for (unsigned poll = 0;; ++poll) {
        CUresult r = hs->event_query(event);
        if (r == CUDA_SUCCESS) return true;
        if (r != RT_CUDA_ERROR_NOT_READY) {
            st->poisoned = true;
            return ht_cuda_error(e, op, r);
        }
        if (limit > 0 && dist_now_ms() - start >= limit) return ht_fail(e, "ERR_DIST_TIMEOUT", op);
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
    int64_t cap64 = ht_as_geom(0, (int64_t)t->stage_bytes, (int64_t)bytes, (int64_t)HT_STAGE_LIMIT);
    if (cap64 == 0) return true;
    if (cap64 < 0) return ht_fail(e, "ERR_RANGE", "hybrid batch staging exceeds 256 MiB");
    size_t cap = (size_t)cap64;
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
    return ht_copy_backing((uint8_t *)t->weights.ptr + s->key * t->weight_bytes, src, &t->weights, t->weight_bytes,
                           e) &&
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
    uint32_t threads = (uint32_t)ht_as_geom(2, (int64_t)t->stride, 0, 0);
    r = st->cu.cuLaunchKernel(hs->gather, count, 1, 1, threads, 1, 1, 0, hs->transfer, params, NULL);
    if (r == CUDA_SUCCESS) {
        st->cuda_launches++;
        r = st->cu.cuMemcpyDtoHAsync_v2((uint8_t *)t->stage + ids_bytes, rows, (size_t)count * t->stride, hs->transfer);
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

static int64_t ht_dirty_call(int64_t op, HtTable *t, void *aux, int64_t alen, int64_t p0, int64_t p1) {
    return ht_as_dirty_op(op, (uint8_t *)t->slots, (int64_t)t->meta.cap * 32, (uint8_t *)&t->meta, 48, (uint8_t *)aux,
                          alen, p0, p1);
}

static bool ht_flush_rows(RtState *st, HtTable *t, HtError e) {
    uint64_t fp[3] = {0};
    int64_t reserve = ht_dirty_call(0, t, fp, 24, (int64_t)t->stride, st->is_cuda ? 1 : 0);
    if (reserve < 0) return ht_fail(e, "ERR_INTERNAL", "hybrid dirty flush plan failed");
    if (reserve == 0) return true;
    if (!ht_backing_extent(t, e) || (st->is_cuda && !ht_stage_grow(st, t, (size_t)fp[2], e))) return false;
    if (!st->is_cuda) {
        for (uint32_t i = 0; i < t->meta.cap; ++i)
            if (t->slots[i].dirty && !ht_writeback(t, &t->slots[i], (uint8_t *)t->cpu_cache + (size_t)i * t->stride, e))
                return false;
        return ht_backing_extent(t, e);
    }
    uint64_t rec = 4u + (uint64_t)t->stride, max_ids = fp[1], lim = t->stage_bytes / rec;
    if (fp[0] > 0 && max_ids > fp[0]) max_ids = fp[0];
    if (max_ids > lim) max_ids = lim;
    if (!max_ids) return ht_fail(e, "ERR_CUDA", "hybrid flush staging buffer too small");
    for (uint64_t cur = 0; cur < t->meta.cap;) {
        int64_t r = ht_dirty_call(1, t, t->stage, (int64_t)t->stage_bytes, (int64_t)cur, (int64_t)max_ids);
        if (r < 0) return ht_fail(e, "ERR_CUDA", "hybrid dirty chunk collection failed");
        cur = (uint64_t)r >> 32;
        if (!ht_writeback_batch(st, t, (uint32_t)(r & 0xffffffffu), e)) return false;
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
    return ht_dirty_call(2, t, NULL, 0, 0, 0) == 0 || ht_fail(e, "ERR_INTERNAL", "hybrid cache dirty clear failed");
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
    if (b->unique != b->s_unique) free(b->unique);
    if (b->storage != b->s_storage) free(b->storage);
}

static bool ht_batch_init(HtBatch *b, HtTable *t, uint64_t bp[6], HtError e) {
    if (ht_as_plan_batch(b->n, b->bags, t->meta.cap, (uint8_t *)bp, 48) != 0)
        return ht_fail(e, "ERR_INTERNAL", "hybrid batch plan failed");
    b->b_buckets = (uint32_t)bp[5];
    b->unique = bp[0] <= 16 ? b->s_unique : malloc((size_t)bp[0] * 32u);
    b->storage = bp[1] <= 64 ? b->s_storage : malloc((size_t)bp[1] * 4u);
    if (!b->unique || !b->storage) return ht_fail(e, "ERR_OOM", "cannot allocate hybrid CSR scratch");
    b->offsets = b->storage + bp[2], b->refs = b->storage + bp[3], b->hash = b->storage + bp[4];
    return memset(b->hash, 0xff, (size_t)b->b_buckets * 4u), true;
}

/* IDs are device tensors and can be produced by any earlier RPC. A run of
 * dense GEMMs is known not to write i32/i64 slots. Every other potentially
 * mutating RPC invalidates this shortcut, including binary SHM uploads. */
static void ht_dense_invalidate(RtState *st) {
    HtState *hs = st->hybrid_tbe_state;
    if (hs) hs->dense_stream = NULL;
}

static bool ht_indices_grow(RtCudaStreamsState *ss, HtState *hs, size_t bytes, HtError e) {
    int64_t cap64 = ht_as_geom(0, (int64_t)hs->index_bytes, (int64_t)bytes, 0);
    if (cap64 == 0) return true;
    if (cap64 < 0) return ht_fail(e, "ERR_INVALID_ARG", "hybrid index staging buffer overflow");
    size_t cap = (size_t)cap64;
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

/* Fence just the producer prefix, not independent dense work after it.
 * The caller must join other streams' producers onto the active stream, as
 * for other tensor verbs. With a nonblocking user stream, the caller must
 * also ensure legacy-stream uploads have completed before using the IDs.
 * A stream-setting RPC invalidates the prefix. Host dedup needs index bytes
 * now, so wait only for the index DMA event. */
static bool ht_read_indices(RtState *st, const RtSlot *ix, const RtSlot *os, HtError e) {
    HtState *hs = st->hybrid_tbe_state;
    RtCudaStreamsState *ss = st->streams_state;
    size_t offset_start = (size_t)ht_as_geom(4, (int64_t)ix->nbytes, 0, 0);
    if (!ht_indices_grow(ss, hs, offset_start + (os ? os->nbytes : 0), e)) return false;
    CUresult r = CUDA_SUCCESS;
    if (hs->dense_stream != st->cu.stream) r = st->cu.cuEventRecord(hs->producer, st->cu.stream);
    /* Do not wait for cache fills here: consumers use their own device wait
     * on the cache event, even when another stream produced the fill. */
    if (r == CUDA_SUCCESS) r = ss->cuStreamWaitEvent(hs->index_stream, hs->producer, 0);
    if (r == CUDA_SUCCESS && ix->nbytes)
        r = st->cu.cuMemcpyDtoHAsync_v2(hs->indices, ix->dev_ptr, ix->nbytes, hs->index_stream);
    if (r == CUDA_SUCCESS && os)
        r = st->cu.cuMemcpyDtoHAsync_v2((uint8_t *)hs->indices + offset_start, os->dev_ptr, os->nbytes,
                                        hs->index_stream);
    if (r == CUDA_SUCCESS) r = st->cu.cuEventRecord(hs->indices_ready, hs->index_stream);
    if (r == CUDA_SUCCESS && ht_wait_event(st, hs->indices_ready, "hybrid index DMA did not complete", e)) return true;
    /* The source handles are still borrowed by DMA when a wait times out. */
    st->poisoned = true;
    return r == CUDA_SUCCESS ? false : ht_cuda_error(e, "hybrid index download", r);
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
    uint64_t bp[6] = {0};
    if (!ht_batch_init(b, t, bp, e)) return false;
    const void *indices = ix->host_ptr, *offsets = os ? os->host_ptr : NULL;
    if (st->is_cuda) {
        HtState *hs = st->hybrid_tbe_state;
        RtCudaStreamsState *ss = st->streams_state;
        if (st->cu.stream == ss->comm_stream)
            return ht_fail(e, "ERR_INVALID_ARG", "hybrid batch requires an independent compute stream");
        if (b->n || os) {
            if (!ht_read_indices(st, ix, os, e)) return false;
            indices = hs->indices;
            offsets = (const uint8_t *)hs->indices + (size_t)ht_as_geom(4, (int64_t)ix->nbytes, 0, 0);
        }
    }
    uint64_t p[11] = {os != NULL,  os && os->dtype == DT_I64, ix->dtype == DT_I64, b->n, b->bags, t->rows,
                      t->meta.cap, t->meta.buckets,           b->b_buckets,        1,    0};
    int64_t rc = ht_as_prepare_batch((const uint32_t *)indices, (int64_t)ix->nbytes, (const uint32_t *)offsets,
                                     os ? (int64_t)os->nbytes : 0, (const uint64_t *)t->slots,
                                     (int64_t)t->meta.cap * 32, t->hash, (int64_t)t->meta.buckets * 4,
                                     (uint64_t *)b->unique, (int64_t)bp[0] * 32, b->storage, (int64_t)bp[1] * 4, p, 88);
    if (rc == -1) return ht_fail(e, "ERR_INVALID_ARG", "hybrid CSR offsets must span the index buffer in order");
    if (rc == -2) return ht_fail(e, "ERR_RANGE", "hybrid row index is out of range");
    if (rc != 0) return ht_fail(e, "ERR_RANGE", "hybrid batch has more distinct rows than cache slots");
    b->used = (uint32_t)p[9], b->misses = (uint32_t)p[10];
    return true;
}

/* Finish every guarded copy before publishing replacements. */
static bool ht_gather(RtState *st, HtTable *t, HtBatch *b, HtError e) {
    if (!ht_backing_extent(t, e)) return false;
    int64_t count = ht_as_reserve_victims((uint8_t *)t->slots, (int64_t)t->meta.cap * 32, (const uint8_t *)&t->meta, 48,
                                          (uint8_t *)b->unique, (int64_t)b->used * 32, (uint8_t *)t->stage,
                                          (int64_t)t->stage_bytes, b->used);
    if (count < 0)
        return ht_fail(e, st->is_cuda ? "ERR_CUDA" : "ERR_INTERNAL", "hybrid cache victim reservation failed");
    if (!ht_writeback_batch(st, t, (uint32_t)count, e)) return false;
    bool direct = !st->is_cuda && !t->weights.file && !t->accum.file;
    size_t pad = t->stride - t->weight_bytes - (t->readonly ? 0u : 4u);
    uint8_t *dst = t->stage;
    for (uint32_t i = 0; i < b->used; ++i) {
        HtUnique *u = &b->unique[i];
        if (!u->miss) continue;
        uint32_t ix = u->slot;
        uint8_t *row = direct ? (uint8_t *)t->cpu_cache + (size_t)ix * t->stride : dst + 4;
        if (!st->is_cuda && t->slots[ix].dirty &&
            !ht_writeback(t, &t->slots[ix], (uint8_t *)t->cpu_cache + (size_t)ix * t->stride, e))
            return false;
        if (pad) memset(row + t->weight_bytes, 0, pad);
        if (!ht_copy_backing(row, (uint8_t *)t->weights.ptr + u->key * t->weight_bytes, &t->weights, t->weight_bytes,
                             e) ||
            (!t->readonly && !ht_copy_backing(row + t->stride - 4, (float *)t->accum.ptr + u->key, &t->accum, 4, e)))
            return false;
        if (!direct) {
            memcpy(dst, &ix, 4);
            dst += 4 + t->stride;
        }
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

static bool ht_fill_cpu(HtTable *t, const HtBatch *b, HtError e) {
    const uint8_t *src = t->stage;
    for (uint32_t i = 0, slot = 0; i < b->misses; ++i, src += 4 + t->stride) {
        memcpy(&slot, src, 4);
        if (slot >= t->meta.cap) return ht_fail(e, "ERR_INTERNAL", "hybrid CPU scatter slot out of range");
        memcpy((uint8_t *)t->cpu_cache + (size_t)slot * t->stride, src + 4, t->stride);
    }
    return true;
}

static bool ht_resolve(RtState *st, HtState *hs, HtTable *t, HtBatch *b, HtError e) {
    if (b->misses) {
        bool direct = !st->is_cuda && !t->weights.file && !t->accum.file;
        size_t sb = (size_t)b->misses * (direct ? 4u : 4u + t->stride);
        if (!ht_stage_drain(st, t, e) || !ht_stage_grow(st, t, sb, e) || !ht_gather(st, t, b, e) ||
            (st->is_cuda ? !ht_fill_gpu(st, hs, t, b, e) : (!direct && !ht_fill_cpu(t, b, e))))
            return false;
    }
    return ht_as_resolve_commit((uint8_t *)t->slots, (int64_t)t->meta.cap * 32, (uint8_t *)t->hash,
                                (int64_t)t->meta.buckets * 4, (uint8_t *)&t->meta, 48, (const uint8_t *)b->unique,
                                (int64_t)b->used * 32, b->used, b->misses) == 0 ||
           ht_fail(e, st->is_cuda ? "ERR_CUDA" : "ERR_INTERNAL", "hybrid cache resolve commit failed");
}

static float ht_load_weight(const HtTable *t, const uint8_t *row, uint32_t d) {
    uint16_t b16;
    float v;
    return t->bf16 ? (memcpy(&b16, row + 2u * d, 2), rt_bf16_to_f32(b16)) : (memcpy(&v, row + 4u * d, 4), v);
}

static void ht_store_weight(const HtTable *t, uint8_t *row, uint32_t d, float v) {
    uint16_t b16 = t->bf16 ? rt_f32_to_bf16(v) : 0;
    if (t->bf16) memcpy(row + 2u * d, &b16, 2);
    else memcpy(row + 4u * d, &v, 4);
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
#if defined(__SSE2__)
        for (; d + 4 <= dim; d += 4) {
            float tmp[4];
            memcpy(tmp, row + 4u * d, 16);
            _mm_storeu_ps(dst + d, _mm_add_ps(_mm_loadu_ps(dst + d), _mm_loadu_ps(tmp)));
        }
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

static inline void ht_zero_f32(float *restrict dst, uint32_t dim) {
    uint32_t d = 0;
#if defined(__SSE2__)
    for (__m128 z = _mm_setzero_ps(); d + 4 <= dim; d += 4) _mm_storeu_ps(dst + d, z);
#endif
    for (; d < dim; ++d) dst[d] = 0.0f;
}

/* Each worker writes whole bags and reads only already-resident cache rows. */
static void ht_fwd_cpu(void *ctx, int tid, int nt) {
    const HtFwdCpu *c = ctx;
    const HtTable *t = c->table;
    const HtBatch *b = c->batch;
    const uint8_t *cache = t->cpu_cache;
    uint32_t dim = t->dim, stride = t->stride, first = b->bags * (unsigned)tid / (unsigned)nt,
             last = b->bags * (unsigned)(tid + 1) / (unsigned)nt;
    bool bf16 = t->bf16;
    for (uint32_t i = first; i < last; ++i) {
        uint32_t beg = b->offsets[i], end = b->offsets[i + 1];
        float *dst = c->out + (size_t)i * dim;
        ht_zero_f32(dst, dim);
        for (uint32_t j = beg; j < end; ++j)
            ht_add_row(dst, cache + (size_t)b->unique[b->refs[j]].slot * stride, dim, bf16);
        if (c->mean && end - beg > 1) {
            float inv = 1.0f / (float)(end - beg);
            uint32_t d = 0;
#if defined(__SSE2__)
            for (__m128 vi = _mm_set1_ps(inv); d + 4 <= dim; d += 4)
                _mm_storeu_ps(dst + d, _mm_mul_ps(_mm_loadu_ps(dst + d), vi));
#endif
            for (; d < dim; ++d) dst[d] *= inv;
        }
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
#if defined(__SSE2__)
    if (fast && !t->bf16) {
        __m128 r4 = _mm_set1_ps(step), z4 = _mm_setzero_ps();
        for (; d + 4 <= t->dim; d += 4) {
            int m = _mm_movemask_ps(_mm_cmpneq_ps(_mm_loadu_ps(g + d), z4));
            if (m == 0xf) {
                float tmp[4];
                memcpy(tmp, row + 4u * d, 16);
                _mm_storeu_ps(tmp, _mm_sub_ps(_mm_loadu_ps(tmp), _mm_mul_ps(_mm_loadu_ps(g + d), r4)));
                memcpy(row + 4u * d, tmp, 16);
            } else if (m) {
                for (uint32_t k = 0; k < 4; ++k)
                    if (g[d + k] != 0.0f)
                        ht_store_weight(t, row, d + k, ht_load_weight(t, row, d + k) - g[d + k] * step);
            }
        }
    }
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
#if defined(__SSE2__)
    __m128 factor4 = _mm_set1_ps(scale);
    for (; d + 4 <= dim; d += 4)
        _mm_storeu_ps(sum + d, _mm_add_ps(_mm_loadu_ps(sum + d), _mm_mul_ps(_mm_loadu_ps(src + d), factor4)));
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
    ht_zero_f32(sum, t->dim);
    for (uint32_t bag = 0; bag < b->bags; ++bag) {
        uint32_t count = b->offsets[bag + 1] - b->offsets[bag];
        if (!count) continue;
        const float *src = grad + (size_t)bag * t->dim;
        if (count == 1) ht_add_grad(sum, src, t->dim, 1.0f);
        else ht_add_repeated_grad(sum, src, t->dim, mean ? 1.0f / (float)count : 1.0f, count);
    }
    uint32_t slot = b->unique[0].slot;
    ht_bwd_row(t, (uint8_t *)t->cpu_cache + (size_t)slot * t->stride, sum, lr, eps);
    t->slots[slot].dirty = 1;
}

typedef struct {
    const HtTable *table;
    const HtBatch *batch;
    const uint32_t *links;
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
        uint32_t slot = b->unique[i].slot;
        ht_zero_f32(sum, t->dim);
        for (uint32_t j = b->unique[i].head; j != HT_NIL; j = links[2u * j + 1]) {
            uint32_t bag = links[2u * j];
            float scale = c->mean ? 1.0f / (float)(b->offsets[bag + 1] - b->offsets[bag]) : 1.0f;
            ht_add_grad(sum, c->grad + (size_t)bag * t->dim, t->dim, scale);
        }
        ht_bwd_row(t, (uint8_t *)t->cpu_cache + (size_t)slot * t->stride, sum, c->lr, c->eps);
        t->slots[slot].dirty = 1;
    }
}

/* Launch over remapped slot indices only. Readiness is a device-side wait;
 * synchronization at the end protects the temporary metadata allocation. */
static bool ht_compute_gpu(RtState *st, HtState *hs, HtTable *t, HtBatch *b, RtSlot *io, uint32_t mean, uint32_t *work,
                           bool backward, float lr, float eps, HtError e) {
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
            void *params[] = {&t->gpu_cache, &p,    &data, &links, &io->dev_ptr, &t->stride,
                              &t->dim,       &half, &mean, &lr,    &eps};
            uint32_t threads = (uint32_t)ht_as_geom(3, (int64_t)t->dim, 0, 0);
            r = st->cu.cuLaunchKernel(hs->bwd, b->used, 1, 1, threads, 1, 1, t->dim * 4, st->cu.stream, params, NULL);
        } else {
            void *params[] = {&t->gpu_cache, &p, &data, &io->dev_ptr, &t->stride, &t->dim, &half, &mean};
            r = st->cu.cuLaunchKernel(hs->fwd, b->bags, (t->dim + 127) / 128, 1, 128, 1, 1, 0, st->cu.stream, params,
                                      NULL);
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

static bool ht_compute(RtState *st, HtState *hs, HtTable *t, HtBatch *b, RtSlot *io, int mean, bool backward, float lr,
                       float eps, HtError e) {
    if (backward && b->used == 0) return true;
    if (!st->is_cuda && !backward) {
        HtFwdCpu ctx = {t, b, io->host_ptr, mean};
        int nt = (int)ht_as_geom(1, (int64_t)((uint64_t)(b->n + b->bags) * t->dim), (int64_t)b->bags, 0);
        rt_pool_run(&st->pool, nt, ht_fwd_cpu, &ctx);
        return true;
    }
    if (!st->is_cuda && b->used == 1) {
        ht_bwd_single_cpu(t, b, io->host_ptr, mean, lr, eps);
        return true;
    }
    size_t off = (size_t)b->bags + 1, rest = backward ? (size_t)(b->used + b->n) * 2 : b->n;
    uint32_t *work = malloc((off + rest) * sizeof(uint32_t));
    if (!work) return ht_fail(e, "ERR_OOM", "cannot allocate hybrid compute scratch");
    if (ht_as_build_work(backward ? 1 : 0, st->is_cuda ? 1 : 0, (const uint8_t *)b->offsets, (int64_t)off * 4,
                         (const uint8_t *)b->refs, (int64_t)b->n * 4, (uint8_t *)b->unique, (int64_t)b->used * 32,
                         (uint8_t *)work, (int64_t)(off + rest) * 4, b->bags, b->n, b->used) != 0) {
        free(work);
        return ht_fail(e, "ERR_INTERNAL", "hybrid compute work build failed");
    }
    bool ok = true;
    if (st->is_cuda) ok = ht_compute_gpu(st, hs, t, b, io, (uint32_t)mean, work, backward, lr, eps, e);
    else {
        HtBwdCpu ctx = {t, b, work + off + 2u * b->used, io->host_ptr, lr, eps, mean};
        int nt = (int)ht_as_geom(1, (int64_t)((uint64_t)(b->n + b->used) * t->dim), b->used, 0);
        rt_pool_run(&st->pool, nt, ht_bwd_cpu, &ctx);
    }
    free(work);
    if (ok && backward && st->is_cuda && ht_dirty_call(3, t, b->unique, (int64_t)b->used * 32, b->used, 0) != 0)
        return ht_fail(e, "ERR_INTERNAL", "hybrid dirty mark failed");
    return ok;
}

static bool ht_create(RtState *st, const HtCmd *cmd, char **a, uint64_t *id, HtError e) {
    HtState *hs = st->hybrid_tbe_state;
    if (!hs) {
        hs = calloc(1, sizeof(*hs));
        if (!hs) return ht_fail(e, "ERR_OOM", "cannot allocate hybrid runtime state");
        st->hybrid_tbe_state = hs;
    }
    int64_t tidx = ht_as_find_table((const uint8_t *)hs->tables, (int64_t)sizeof(hs->tables), (int64_t)sizeof(HtTable),
                                    (int64_t)offsetof(HtTable, id), HT_MAX_TABLES, 0);
    uint64_t next_id = (uint64_t)ht_as_geom(5, (int64_t)hs->serial, (int64_t)st->handle_seed, 0);
    if (tidx < 0 || !next_id) return ht_fail(e, "ERR_OOM", "hybrid table handle limit reached");
    HtTable *t = &hs->tables[tidx];
    bool ro = (cmd->flags & 4u) != 0;
    t->rows = cmd->u0, t->dim = (uint32_t)cmd->u1, t->weight_bytes = (uint32_t)cmd->u3, t->stride = (uint32_t)cmd->u4,
    t->bf16 = (cmd->flags & 1u) != 0, t->readonly = ro;
    if (!ht_open_map(st, &t->weights, a[5], (size_t)cmd->u6, ro, e) ||
        (!ro && !ht_open_map(st, &t->accum, a[6], (size_t)cmd->u7, false, e)))
        return ht_release(st, t), false;
    if (t->accum.file && t->accum.dev == t->weights.dev && t->accum.ino == t->weights.ino)
        return ht_release(st, t),
               ht_fail(e, "ERR_INVALID_ARG", "hybrid weights and accumulator files must be distinct");
    t->hash = malloc((size_t)cmd->u5 * 4u);
    t->slots = malloc((size_t)cmd->u2 * 32u);
    if (!t->hash || !t->slots) return ht_release(st, t), ht_fail(e, "ERR_OOM", "cannot allocate hybrid LRU metadata");
    if (ht_as_slots_init((uint8_t *)t->slots, (int64_t)cmd->u2 * 32, (uint8_t *)t->hash, (int64_t)cmd->u5 * 4,
                         (uint8_t *)&t->meta, 48, (int64_t)cmd->u2, (int64_t)cmd->u5) != 0)
        return ht_release(st, t), ht_fail(e, "ERR_INTERNAL", "hybrid cache slot initialization failed");
    if (st->is_cuda) {
        if (!ht_cuda_init(st, hs, e)) return ht_release(st, t), false;
        CUresult r = st->cu.cuMemAlloc_v2(&t->gpu_cache, (size_t)t->meta.cap * t->stride);
        if (r == CUDA_SUCCESS) r = st->cu.cuEventCreate(&t->ready, 2u);
        if (r != CUDA_SUCCESS) return ht_release(st, t), ht_cuda_error(e, "hybrid cache allocation", r);
    } else if (!(t->cpu_cache = calloc(t->meta.cap, t->stride)))
        return ht_release(st, t), ht_fail(e, "ERR_OOM", "cannot allocate hybrid CPU cache");
    ++hs->serial;
    *id = t->id = next_id;
    return true;
}

static HtTable *ht_lookup(RtState *st, uint64_t id) {
    HtState *hs = st->hybrid_tbe_state;
    int64_t i =
        hs && id ? ht_as_find_table((const uint8_t *)hs->tables, (int64_t)sizeof(hs->tables), (int64_t)sizeof(HtTable),
                                    (int64_t)offsetof(HtTable, id), HT_MAX_TABLES, (int64_t)id)
                 : -1;
    return i >= 0 ? &hs->tables[i] : NULL;
}

static void ht_stats(RtState *st, const HtTable *t, char *out, size_t n) {
    double total = (double)t->meta.hits + (double)t->meta.misses;
    uint64_t bytes[2] = {0};
    if (ht_as_stats_bytes(st->is_cuda, t->meta.cap, t->stride, t->meta.buckets, (int64_t)t->stage_bytes,
                          (int64_t)t->weights.bytes, (int64_t)t->accum.bytes, 32, 4, (uint8_t *)bytes, 16) != 0)
        bytes[0] = bytes[1] = 0;
    snprintf(out, n,
             "hits=%" PRIu64 " misses=%" PRIu64 " hit_rate=%.9f evictions=%" PRIu64 " dirty_writebacks=%" PRIu64
             " hbm_bytes=%zu host_bytes=%zu",
             t->meta.hits, t->meta.misses, total ? (double)t->meta.hits / total : 0.0, t->meta.evictions,
             t->meta.writes, (size_t)bytes[0], (size_t)bytes[1]);
}

static bool ht_batch_op(RtState *st, HtTable *t, const HtCmd *cmd, char **a, uint64_t *ret, HtError e) {
    AlienArg lr = {0}, eps = {0};
    bool compute = cmd->verb != HT_PREFETCH, backward = cmd->verb == HT_BWD_ADAGRAD;
    if (backward && (!rt_parse_scalar_val(DT_F32, a[5], &lr) || !rt_parse_scalar_val(DT_F32, a[6], &eps) ||
                     !isfinite(lr.val.f32) || !isfinite(eps.val.f32) || lr.val.f32 < 0 || eps.val.f32 <= 0))
        return ht_fail(e, "ERR_INVALID_ARG", "hybrid Adagrad needs finite lr >= 0 and eps > 0");
    if (backward && t->readonly) return ht_fail(e, "ERR_INVALID_ARG", "hybrid backward rejects read-only backing");
    HtBatch b;
    b.n = b.bags = b.used = b.misses = b.b_buckets = 0, b.unique = NULL, b.storage = b.offsets = b.refs = b.hash = NULL;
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
    HtState *hs = st->hybrid_tbe_state;
    if (ok) ok = ht_resolve(st, hs, t, &b, e);
    if (ok && compute) ok = ht_compute(st, hs, t, &b, io, (int)cmd->u3, backward, lr.val.f32, eps.val.f32, e);
    if (!ok && os >= 0) rt_free_slot_idx(st, os);
    ht_batch_free(&b);
    return ok;
}

/* A preallocated GEMM does not wait for the comm stream. It can be an MLP
 * layer or a DCN projection; active compute-stream ordering is preserved. */
static bool ht_dense(RtState *st, const HtCmd *cmd, HtError e) {
    if (!st->is_cuda || !st->cublas.loaded) return ht_fail(e, "ERR_UNSUPPORTED", "dense helper requires CUDA cuBLAS");
    RtCudaStreamsState *ss = st->streams_state;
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
    if (ht_as_verify_qschedule((const uint8_t *)all, (int64_t)sizeof(all), (int64_t)w) == 0) {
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
        if (ns && g_nccl_p2p.ncclSend((const void *)(uintptr_t)(in + so[to]), ns, ncclUint8, to, pg->nccl_comm, comm) !=
                      ncclSuccess)
            ok = false;
        if (nr && g_nccl_p2p.ncclRecv((void *)(uintptr_t)(out + ro[from]), nr, ncclUint8, from, pg->nccl_comm, comm) !=
                      ncclSuccess)
            ok = false;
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
    if (!ht_as_parse_splits((const uint8_t *)a[8], (int64_t)strlen(a[8]), w, (int64_t)cmd->flags, (int64_t)in->nbytes,
                            (uint8_t *)counts.send, 128, (uint8_t *)so, 136) ||
        !ht_as_parse_splits((const uint8_t *)a[9], (int64_t)strlen(a[9]), w, (int64_t)cmd->flags, (int64_t)out->nbytes,
                            (uint8_t *)counts.recv, 128, (uint8_t *)ro, 136))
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
    if (!ht_qschedule(st, pg, pgid, (int64_t)cmd->u1, dim, dt, &counts, e)) return false;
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
    static const char *const msgs[] = {NULL,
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
                                       "hybrid verb takes one table id"};
    if (err < 1 || err > 12) err = 1;
    const char *c = err == 4 ? "ERR_RANGE" : ((1u << err) & 0x4a8u) ? "ERR_INVALID_ARG" : "ERR_PARSE";
    return ht_fail(e, c, msgs[err]);
}

static bool ht_table_dispatch(RtState *st, const HtCmd *cmd, char **a, uint64_t *value, bool *numeric, char *payload,
                              size_t size, HtError e) {
    HtTable *t = ht_lookup(st, cmd->u0);
    if (!t) return ht_fail(e, "ERR_STALE_HANDLE", "stale hybrid table id");
    if (cmd->arg_err) return ht_cmd_fail(e, cmd->arg_err);
    if (cmd->verb <= HT_BWD_ADAGRAD) return *numeric = cmd->verb != HT_PREFETCH, ht_batch_op(st, t, cmd, a, value, e);
    if (cmd->verb == HT_FREE)
        return (cmd->flags ? ht_stage_drain(st, t, e) : ht_flush(st, t, e)) ? (ht_release(st, t), true) : false;
    if (cmd->verb == HT_STATS) return ht_stats(st, t, payload, size), true;
    return cmd->verb == HT_SYNC    ? ht_stage_drain(st, t, e)
           : cmd->verb == HT_FLUSH ? ht_flush(st, t, e)
                                   : ht_fail(e, "ERR_PARSE", "unknown HYBRID_TBE verb");
}

static uint8_t *ht_pack_args_heap(char **args, int pack_n, int opaque_at, size_t *out_len, HtError e) {
    size_t total = 0, apos = 0;
    for (int i = 0; i < pack_n; ++i) {
        const char *s = args[i] ? args[i] : "";
        size_t sl = (i >= opaque_at && !(s[0] == '-' && s[1] == 0)) ? 1u : strlen(s);
        if (sl > SIZE_MAX - 1u - total) return ht_fail(e, "ERR_OOM", "OOM packing HYBRID_TBE arguments"), NULL;
        total += sl + 1u;
    }
    uint8_t *hbuf = (uint8_t *)malloc(total);
    if (!hbuf) return ht_fail(e, "ERR_OOM", "OOM packing HYBRID_TBE arguments"), NULL;
    for (int i = 0; i < pack_n; ++i) {
        const char *s = args[i] ? args[i] : "";
        if (i >= opaque_at && !(s[0] == '-' && s[1] == 0)) s = "p";
        size_t sl = strlen(s) + 1u;
        memcpy(hbuf + apos, s, sl), apos += sl;
    }
    return *out_len = apos, hbuf;
}

static void ht_fmt_u64(char *dst, size_t size, uint64_t v) {
    char rev[24];
    size_t n = 0, k = 0;
    do rev[n++] = (char)('0' + (v % 10u));
    while ((v /= 10u));
    if (size) {
        for (k = n < size - 1u ? n : size - 1u; k--;) dst[k] = rev[n - 1u - k];
        dst[n < size - 1u ? n : size - 1u] = 0;
    }
}

RT_NOINLINE static int ht_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                       size_t size, char *code, char *msg, size_t msg_size) {
    if (strncmp(verb, "HYBRID_TBE_", 11) != 0) return 0;
    HtCmd cmd = {0};
    HtError e = {code, msg, msg_size};
    size_t vlen = 11u;
    while (verb[vlen]) ++vlen;
    if (st->cu.is_capturing) {
        int64_t cprc =
            ht_as_parse_cmd((const uint8_t *)verb, (int64_t)vlen, NULL, 0, -1, (uint8_t *)&cmd, (int64_t)sizeof(cmd));
        if (cprc < 0) return 0;
        return cmd.verb == HT_UNKNOWN
                   ? (ht_cmd_fail(e, 1), -1)
                   : (ht_fail(e, "ERR_CAPTURE", "hybrid cache and QComms cannot run during graph capture"), -1);
    }
    char **args = toks + 3;
    int n = ntoks > 3 ? ntoks - 3 : 0, pack_n = n < 10 ? n : 10;
    int opaque_at = (vlen == 17 && verb[11] == 'C') || (vlen == 22 && verb[11] == 'B') ? 5
                    : (vlen == 17 && verb[11] == 'Q')                                  ? 8
                                                                                       : 10;
    uint8_t sbuf[512], *abuf = sbuf, *hbuf = NULL;
    size_t apos = 0;
    for (int i = 0; i < pack_n; ++i) {
        const char *s = args[i] ? args[i] : "";
        if (i >= opaque_at && !(s[0] == '-' && s[1] == 0)) s = "p";
        size_t beg = apos;
        while (apos < sizeof(sbuf) && (sbuf[apos++] = (uint8_t)*s) != 0) ++s;
        if (apos == beg || sbuf[apos - 1u] != 0) {
            if (!(abuf = hbuf = ht_pack_args_heap(args, pack_n, opaque_at, &apos, e))) return -1;
            break;
        }
    }
    int64_t prc = ht_as_parse_cmd((const uint8_t *)verb, (int64_t)vlen, abuf, (int64_t)apos, (int64_t)n,
                                  (uint8_t *)&cmd, (int64_t)sizeof(cmd));
    free(hbuf);
    if (prc < 0 || cmd.err) return ht_cmd_fail(e, prc < 0 ? 1 : cmd.err), -1;
    uint64_t value = 0;
    bool numeric = false, ok;
    if (cmd.verb == HT_CREATE) ok = (numeric = true, ht_create(st, &cmd, args, &value, e));
    else
        ok = cmd.verb == HT_DENSE    ? ht_dense(st, &cmd, e)
             : cmd.verb == HT_QCOMMS ? ht_qcomms(st, &cmd, args, e)
                                     : ht_table_dispatch(st, &cmd, args, &value, &numeric, payload, size, e);
    if (!ok) return -1;
    if (numeric) ht_fmt_u64(payload, size, value);
    return 1;
}

#endif /* ALIEN_ML_RT_HYBRID_TBE_H */
