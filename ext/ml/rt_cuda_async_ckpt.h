#ifndef ALIEN_ML_RT_CUDA_ASYNC_CKPT_H
#define ALIEN_ML_RT_CUDA_ASYNC_CKPT_H

/* Non-Blocking Async Sharded Checkpointing (ACPT0002 with ACPT0001 read-compat),
 * TOCTOU-free Per-Chunk Verified Elastic Slice Load, Fault Watchdog, and Batched NCCL
 * Hot-Recovery (thin C CUDA/POSIX shell). All ACPT0002/ACPT0001 header/descriptor
 * serialization & validation, salted FNV-1a + O(log N) AA-tree/sorted fallback indexing,
 * word-at-a-time payload checksumming, staging & elastic-slice bounds/overflow planning,
 * O(1) history-ring search, and verb classification live in freestanding Typed Alien-S
 * (ext/ml/kernels/rt_ckpt_e2e_leaves.aln). */

#include "rt_common.h"
#include "rt_path_guard.h"

#define RT_CKPT_MAGIC "ACPT0002"
#define RT_CKPT_VERSION 2u
#define RT_CKPT_MAX_NAME 63u
#define RT_CKPT_MAX_TENSORS 16384u
#define RT_CKPT_MAX_OPEN 32
#define RT_CKPT_MAX_HISTORY 32
#define RT_CKPT_HASH_CAP 32768u
#define RT_CKPT_BOUNCE_BYTES ((size_t)64 * 1024 * 1024)
#define RT_CKPT_MAX_PINNED_BYTES (16ULL * 1024ULL * 1024ULL * 1024ULL)
#define RT_CKPT_MAX_STAGE_BYTES (32ULL * 1024ULL * 1024ULL * 1024ULL)
#define RT_CKPT_WRITE_CHUNK ((size_t)32 * 1024 * 1024)
#define RT_CKPT_VERIFY_CHUNK ((size_t)64 * 1024)
#define RT_CKPT_MAX_BATCH_BCAST 240

typedef struct {
    uint64_t salt;
    uint32_t mode, n_sorted;
    uint32_t ht[RT_CKPT_HASH_CAP];
    uint32_t sorted[RT_CKPT_MAX_TENSORS];
} RtCkptIndex;

typedef struct {
    char magic[8];
    uint32_t version, n_tensors;
    uint64_t total_data_bytes, step;
    uint32_t rank, world_size, flags, reserved;
    uint64_t payload_hash, pad0;
} RtCkptHeader;

typedef struct {
    char name[64];
    uint32_t dtype, reserved;
    uint64_t global_numel, shard_offset, shard_numel, data_offset, nbytes, pad0, pad1;
} RtCkptTensorDesc;

typedef enum {
    RT_CKPT_ST_NONE = 0, RT_CKPT_ST_STAGING = 1, RT_CKPT_ST_WRITING = 2,
    RT_CKPT_ST_DONE = 3, RT_CKPT_ST_ERROR = 4
} RtCkptJobState;

typedef struct { uint64_t handle; RtCkptTensorDesc desc; } RtCkptStageItem;

/* Pinned flat IPC structs matching struct-layout definitions in rt_ckpt_e2e_leaves.aln. */
typedef struct {
    int64_t n_items;
    uint64_t total_data_bytes, handle, slot_dtype, slot_numel, slot_nbytes, global_numel, shard_offset;
    int64_t hash_slot;
    uint64_t out_data_off;
    int64_t name_len;
    char name[64];
} RtCkptStageReq;

typedef struct {
    uint64_t data_file_offset, dst_dtype, dst_numel, dst_eoff, src_eoff, ecount;
    uint64_t copy_bytes, dst_boff, file_pos;
    int64_t desc_idx, name_len;
    char name[64];
} RtCkptSlicePlan;

_Static_assert(sizeof(RtCkptHeader) == 64 && offsetof(RtCkptHeader, total_data_bytes) == 16 &&
               offsetof(RtCkptHeader, payload_hash) == 48, "RtCkptHeader ABI must match CkptHdr");
_Static_assert(sizeof(RtCkptTensorDesc) == 128 && offsetof(RtCkptTensorDesc, dtype) == 64 &&
               offsetof(RtCkptTensorDesc, nbytes) == 104 && sizeof(RtCkptStageItem) == 136 &&
               offsetof(RtCkptStageItem, desc) == 8, "RtCkptTensorDesc/StageItem ABI must match CkptDescTail");
_Static_assert(sizeof(RtCkptStageReq) == 152 && offsetof(RtCkptStageReq, name) == 88 &&
               sizeof(RtCkptSlicePlan) == 152 && offsetof(RtCkptSlicePlan, name) == 88 &&
               sizeof(RtCkptIndex) == 196624 && offsetof(RtCkptIndex, ht) == 16 &&
               offsetof(RtCkptIndex, sorted) == 131088, "CkptReq/Plan/Index ABI");
_Static_assert(DT_F32 == 0 && DT_F64 == 1 && DT_I32 == 2 && DT_U32 == 3 && DT_I64 == 4 &&
               DT_U64 == 5 && DT_BOOL == 6 && DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9, "RtDtype enum pin");

#ifdef ALIEN_ML_HAVE_W2C_LEAVES
extern int64_t ckpt_as_hash_update(const uint8_t *buf, int64_t blen, int64_t h_init);
extern int64_t ckpt_as_verb_id(const uint8_t *v, int64_t vlen);
extern int64_t ckpt_as_init_header(uint8_t *hdr, int64_t hlen, const uint8_t *params, int64_t plen);
extern int64_t ckpt_as_validate_header(const uint8_t *hdr, int64_t hlen, int64_t file_sz, uint8_t *out_off, int64_t olen);
extern int64_t ckpt_as_validate_and_index_descs(const uint8_t *descs, int64_t dlen, uint8_t *idx, int64_t ilen, int64_t nt, int64_t td);
extern int64_t ckpt_as_stage_plan_add(uint8_t *req, int64_t rlen, const uint8_t *items, int64_t ilen, uint8_t *idx, int64_t xlen);
extern int64_t ckpt_as_stage_fill_item(const uint8_t *req, int64_t rlen, uint8_t *item, int64_t ilen, uint8_t *idx, int64_t xlen);
extern int64_t ckpt_as_plan_slice(uint8_t *plan, int64_t plen, const uint8_t *descs, int64_t dlen, const uint8_t *idx, int64_t xlen);
extern int64_t ckpt_as_hist_find(const uint8_t *hist, int64_t hlen, int64_t jid, int64_t stride, int64_t state_off);
#else
#error "ext/ml/rt_cuda_async_ckpt.h requires -DALIEN_ML_HAVE_W2C_LEAVES + rt_ckpt_e2e_leaves.o"
#endif

typedef struct {
    uint64_t job_id;
    RtCkptJobState state;
    uint64_t total_bytes, bytes_written;
    double snap_ms, disk_ms;
    char err_msg[192];
    bool in_session;
    const RtState *sess_owner;
    char sess_leaf[NAME_MAX + 1];
    bool sess_registered;
} RtCkptJobRecord;

typedef struct {
    bool active;
    uint64_t job_id, step;
    uint32_t rank, world_size;
    bool sync_mode, do_fsync, sess_reserved;
    RtPathRef pref;
    RtCkptStageItem *items;
    uint32_t n_items, cap_items;
    uint64_t total_data_bytes;
    RtCkptIndex *hash_tab;
} RtCkptStaging;

typedef struct {
    bool in_use, verified;
    int fd;
    RtCkptHeader hdr;
    RtCkptTensorDesc *descs;
    uint64_t data_file_offset;
    RtCkptIndex *hash_tab;
    uint64_t *chunk_hashes;
    size_t n_chunks;
} RtCkptOpenShard;

typedef struct {
    bool initialized, cuda_ready;
    CUstream copy_stream;
    CUevent ev_compute, ev_d2h;
    CUresult (*cuMemHostAlloc)(void **, size_t, unsigned int);
    CUresult (*cuMemFreeHost)(void *);
    /* Pre-allocated pinned staging buffer (direct D2H fast path) */
    uint8_t *pinned_buf;
    size_t pinned_cap;
    bool pinned_is_cu;
    /* Small pinned bounce buffers for >pinned_cap streaming D2H & H2D load */
    uint8_t *bounce[2];
    bool bounce_is_cu[2];
    /* Staging job being built on main thread */
    RtCkptStaging staging;
    uint64_t next_job_id;
    unsigned long long tmp_tag;
    /* Background writer thread state (all fields below protected by mu) */
    pthread_mutex_t mu;
    pthread_cond_t cv_work, cv_done;
    bool mu_init, thread_started, thread_stop, writer_busy, has_work;
    /* Active write job owned by writer thread while writer_busy == true */
    uint64_t w_job_id;
    RtPathRef w_pref;
    bool w_sess_reserved;
    RtCkptHeader w_hdr;
    RtCkptTensorDesc *w_descs;
    uint32_t w_n_descs;
    uint8_t *w_data;
    bool w_data_owned; /* true if malloc'd specifically for >pinned_cap write */
    uint64_t w_data_bytes;
    bool w_do_fsync;
    double w_snap_ms;
    RtCkptTensorDesc *inflight_descs;
    uint8_t *inflight_data;
    RtCkptJobRecord hist[RT_CKPT_MAX_HISTORY];
    uint64_t total_jobs;
    double last_snap_ms, last_disk_ms;
    RtCkptOpenShard readers[RT_CKPT_MAX_OPEN];
    pthread_t writer_tid;
} RtAsyncCkptState;

static _Atomic unsigned long long g_ackpt_tmp_seq = 0;

static RtAsyncCkptState *rt_ackpt_state(RtState *st, bool create) {
    RtAsyncCkptState *A = st ? (RtAsyncCkptState *)st->ackpt_state : NULL;
    if (A || !create || !st) return A;
    A = (RtAsyncCkptState *)calloc(1, sizeof(*A));
    if (!A) return NULL;
    A->staging.pref.dirfd = -1;
    A->w_pref.dirfd = -1;
    for (int i = 0; i < RT_CKPT_MAX_OPEN; ++i) A->readers[i].fd = -1;
    st->ackpt_state = A;
    return A;
}

static double rt_ackpt_now_ms(void) {
    struct timespec ts; clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec * 1e-6;
}

static uint64_t rt_ackpt_hash_update(uint64_t h, const void *buf, size_t n) {
    uint8_t z = 0;
    return (uint64_t)ckpt_as_hash_update(n ? (const uint8_t *)buf : &z, (int64_t)n, (int64_t)h);
}

static RtCkptJobRecord *rt_ackpt_find_rec_locked(RtAsyncCkptState *A, uint64_t job_id) {
    int64_t idx = ckpt_as_hist_find((const uint8_t *)A->hist, (int64_t)sizeof(A->hist), (int64_t)job_id,
                                    (int64_t)sizeof(RtCkptJobRecord), (int64_t)offsetof(RtCkptJobRecord, state));
    return idx >= 0 ? &A->hist[idx] : NULL;
}

static RtCkptJobRecord *rt_ackpt_alloc_rec_locked(RtAsyncCkptState *A, uint64_t job_id) {
    RtCkptJobRecord *r = &A->hist[job_id % RT_CKPT_MAX_HISTORY];
    memset(r, 0, sizeof(*r)); r->job_id = job_id; return r;
}

static void rt_ackpt_register_sess_locked(const RtState *live_st, RtCkptJobRecord *rec) {
    if (!rec || !rec->in_session || rec->sess_registered || rec->state != RT_CKPT_ST_DONE) return;
    pthread_mutex_lock(&g_rt_pg_sess_mu);
    bool ok = rt_pg_register_session_locked(rec->sess_owner, rec->sess_leaf);
    pthread_mutex_unlock(&g_rt_pg_sess_mu);
    if (ok) { rec->sess_registered = true; return; }
    if (live_st && live_st == rec->sess_owner && live_st->dir_fd >= 0 && rec->sess_leaf[0] != '\0')
        (void)unlinkat(live_st->dir_fd, rec->sess_leaf, 0);
    rec->state = RT_CKPT_ST_ERROR;
    snprintf(rec->err_msg, sizeof(rec->err_msg), "failed to register session directory checkpoint");
}

static void rt_ackpt_free_staging(RtCkptStaging *sg) {
    if (sg->sess_reserved && sg->pref.in_session) {
        rt_pg_release_session_reservation(sg->pref.owner, sg->pref.leaf);
        sg->sess_reserved = false;
    }
    rt_pg_release(&sg->pref);
    free(sg->items); free(sg->hash_tab);
    memset(sg, 0, sizeof(*sg)); sg->pref.dirfd = -1;
}

static bool rt_ackpt_write_all_fd(pthread_mutex_t *mu, int fd, const uint8_t *buf, size_t n, uint64_t *written_out) {
    size_t off = 0;
    while (off < n) {
        size_t chunk = n - off;
        if (chunk > RT_CKPT_WRITE_CHUNK) chunk = RT_CKPT_WRITE_CHUNK;
        ssize_t w = write(fd, buf + off, chunk);
        if (w < 0) { if (errno == EINTR) continue; return false; }
        if (w == 0) return false;
        off += (size_t)w;
        if (written_out) {
            if (mu) pthread_mutex_lock(mu);
            *written_out += (uint64_t)w;
            if (mu) pthread_mutex_unlock(mu);
        }
    }
    return true;
}

static bool rt_ackpt_commit_file_worker(pthread_mutex_t *mu, const RtPathRef *ref, const RtCkptHeader *hdr,
                                        const RtCkptTensorDesc *descs, uint32_t n_descs,
                                        const uint8_t *data, uint64_t data_bytes, bool do_fsync,
                                        unsigned long long tag, uint64_t *progress_ptr, char *errbuf, size_t errsz) {
    char tmp[NAME_MAX + 1];
    int fd = rt_pg_create_tmp(ref, tag, tmp, sizeof(tmp));
    if (fd < 0) { snprintf(errbuf, errsz, "failed to create checkpoint temp file"); return false; }
    RtCkptHeader h = *hdr;
    h.payload_hash = 0;
    uint64_t dg = 14695981039346656037ULL;
    if (h.version >= 2u) {
        dg = rt_ackpt_hash_update(dg, &h, sizeof(h));
        if (n_descs > 0) dg = rt_ackpt_hash_update(dg, descs, (size_t)n_descs * sizeof(RtCkptTensorDesc));
    }
    h.payload_hash = rt_ackpt_hash_update(dg, data, (size_t)data_bytes);
    bool ok = rt_ackpt_write_all_fd(mu, fd, (const uint8_t *)&h, sizeof(h), progress_ptr);
    if (ok && n_descs > 0)
        ok = rt_ackpt_write_all_fd(mu, fd, (const uint8_t *)descs, (size_t)n_descs * sizeof(RtCkptTensorDesc), progress_ptr);
    if (ok && data_bytes > 0) ok = rt_ackpt_write_all_fd(mu, fd, data, (size_t)data_bytes, progress_ptr);
    if (ok && do_fsync && fsync(fd) != 0) ok = false;
    if (close(fd) != 0) ok = false;
    if (!ok) { (void)unlinkat(ref->dirfd, tmp, 0); snprintf(errbuf, errsz, "checkpoint write or fsync failed"); return false; }
    if (!ref->unsafe) {
        struct stat sb;
        if (fstatat(ref->dirfd, ref->leaf, &sb, AT_SYMLINK_NOFOLLOW) == 0) {
            if (!S_ISREG(sb.st_mode) || sb.st_uid != geteuid()) {
                (void)unlinkat(ref->dirfd, tmp, 0); snprintf(errbuf, errsz, "%s", RT_PG_MSG_REPLACE); return false;
            }
        } else if (errno != ENOENT) {
            (void)unlinkat(ref->dirfd, tmp, 0); snprintf(errbuf, errsz, "%s", RT_PG_MSG_WALK); return false;
        }
    }
    if (renameat(ref->dirfd, tmp, ref->dirfd, ref->leaf) != 0) {
        (void)unlinkat(ref->dirfd, tmp, 0); snprintf(errbuf, errsz, "%s", RT_PG_MSG_REPLACE); return false;
    }
    return true;
}

static void *rt_ackpt_writer_main(void *arg) {
    RtAsyncCkptState *A = (RtAsyncCkptState *)arg;
    pthread_mutex_lock(&A->mu);
    for (;;) {
        while (!A->has_work && !A->thread_stop) pthread_cond_wait(&A->cv_work, &A->mu);
        if (A->thread_stop && !A->has_work) break;
        uint64_t jid = A->w_job_id;
        RtPathRef pref = A->w_pref; A->w_pref.dirfd = -1;
        bool sess_reserved = A->w_sess_reserved; A->w_sess_reserved = false;
        RtCkptHeader hdr = A->w_hdr;
        RtCkptTensorDesc *descs = A->w_descs; uint32_t n_descs = A->w_n_descs;
        uint8_t *data = A->w_data; bool data_owned = A->w_data_owned;
        uint64_t data_bytes = A->w_data_bytes; bool do_fsync = A->w_do_fsync;
        unsigned long long tag = atomic_fetch_add_explicit(&g_ackpt_tmp_seq, 1ULL, memory_order_relaxed) + 1ULL;
        A->inflight_descs = descs; A->inflight_data = data_owned ? data : NULL;
        A->w_descs = NULL; A->w_n_descs = 0; A->w_data = NULL; A->w_data_owned = false; A->w_data_bytes = 0; A->has_work = false;
        RtCkptJobRecord *rec = rt_ackpt_find_rec_locked(A, jid);
        uint64_t *prog_ptr = rec ? &rec->bytes_written : NULL;
        pthread_mutex_unlock(&A->mu);

        double t0 = rt_ackpt_now_ms();
        char werr[192] = {0};
        bool ok = rt_ackpt_commit_file_worker(&A->mu, &pref, &hdr, descs, n_descs, data, data_bytes,
                                              do_fsync, tag, prog_ptr, werr, sizeof(werr));
        double disk_ms = rt_ackpt_now_ms() - t0;
        bool sess_registered = false;
        if (ok && pref.in_session) {
            if (rt_pg_commit_session_reservation(pref.owner, pref.leaf, sess_reserved)) sess_registered = true;
            else { (void)unlinkat(pref.dirfd, pref.leaf, 0); ok = false; snprintf(werr, sizeof(werr), "failed to register session directory checkpoint"); }
        } else if (!ok && sess_reserved && pref.in_session) {
            rt_pg_release_session_reservation(pref.owner, pref.leaf);
        }
        rt_pg_release(&pref); free(descs); if (data_owned) free(data);

        pthread_mutex_lock(&A->mu);
        rec = rt_ackpt_find_rec_locked(A, jid);
        if (rec) {
            rec->disk_ms = disk_ms;
            if (ok) { rec->state = RT_CKPT_ST_DONE; rec->bytes_written = rec->total_bytes; if (sess_registered) rec->sess_registered = true; }
            else { rec->state = RT_CKPT_ST_ERROR; snprintf(rec->err_msg, sizeof(rec->err_msg), "%s", werr); }
        }
        A->last_disk_ms = disk_ms; A->inflight_descs = NULL; A->inflight_data = NULL;
        A->w_descs = NULL; A->w_data = NULL; A->w_data_owned = false; A->writer_busy = false;
        pthread_cond_broadcast(&A->cv_done);
    }
    pthread_mutex_unlock(&A->mu);
    return NULL;
}

static RtAsyncCkptState *rt_ackpt_ensure_init(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtAsyncCkptState *A = rt_ackpt_state(st, true);
    if (!A) { rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "failed to allocate async ckpt state"); return NULL; }
    if (!A->mu_init) {
        if (pthread_mutex_init(&A->mu, NULL) != 0 || pthread_cond_init(&A->cv_work, NULL) != 0 ||
            pthread_cond_init(&A->cv_done, NULL) != 0) {
            rt_dist_errf(errcode, errbuf, errsz, "ERR_INTERNAL", "failed to initialize async ckpt synchronization");
            return NULL;
        }
        A->mu_init = true;
    }
    if (st->is_cuda && st->cu.loaded && !A->cuda_ready) {
        if (st->cu.dl_handle) {
            void *s1 = dlsym(st->cu.dl_handle, "cuMemHostAlloc"), *s2 = dlsym(st->cu.dl_handle, "cuMemFreeHost");
            if (s1) memcpy(&A->cuMemHostAlloc, &s1, sizeof(s1));
            if (s2) memcpy(&A->cuMemFreeHost, &s2, sizeof(s2));
        }
        if (st->cu.cuStreamCreate && st->cu.cuStreamCreate(&A->copy_stream, 1u) != CUDA_SUCCESS) {
            rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "failed to create async checkpoint copy stream"); return NULL;
        }
        if (st->cu.cuEventCreate &&
            (st->cu.cuEventCreate(&A->ev_compute, 2u) != CUDA_SUCCESS || st->cu.cuEventCreate(&A->ev_d2h, 2u) != CUDA_SUCCESS)) {
            if (A->ev_compute && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(A->ev_compute);
            if (A->ev_d2h && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(A->ev_d2h);
            if (A->copy_stream && st->cu.cuStreamDestroy_v2) (void)st->cu.cuStreamDestroy_v2(A->copy_stream);
            A->ev_compute = A->ev_d2h = NULL; A->copy_stream = NULL;
            rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "failed to create async checkpoint events"); return NULL;
        }
        A->cuda_ready = true;
    }
    A->initialized = true;
    return A;
}

static void rt_ackpt_wait_writer_idle(const RtState *live_st, RtAsyncCkptState *A) {
    if (!A || !A->mu_init) return;
    pthread_mutex_lock(&A->mu);
    while (A->writer_busy) pthread_cond_wait(&A->cv_done, &A->mu);
    for (int i = 0; i < RT_CKPT_MAX_HISTORY; ++i) rt_ackpt_register_sess_locked(live_st, &A->hist[i]);
    pthread_mutex_unlock(&A->mu);
}

static bool rt_ackpt_alloc_pinned(RtState *st, RtAsyncCkptState *A, size_t bytes, char *errcode, char *errbuf, size_t errsz) {
    if (bytes > RT_CKPT_MAX_PINNED_BYTES) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_INIT pinned_bytes exceeds limit");
    rt_ackpt_wait_writer_idle(st, A);
    if (A->pinned_buf) {
        if (A->pinned_is_cu && A->cuMemFreeHost) (void)A->cuMemFreeHost(A->pinned_buf); else free(A->pinned_buf);
        A->pinned_buf = NULL; A->pinned_cap = 0; A->pinned_is_cu = false;
    }
    if (bytes == 0) return true;
    void *p = NULL; bool is_cu = false;
    if (st->is_cuda && st->cu.loaded && !st->cu.is_mock && A->cuMemHostAlloc && A->cuMemFreeHost &&
        A->cuMemHostAlloc(&p, bytes, 0u) == CUDA_SUCCESS && p) is_cu = true;
    if (!p && !(p = malloc(bytes))) return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "CKPT_ASYNC_INIT host allocation failed (%zu bytes)", bytes);
    A->pinned_buf = (uint8_t *)p; A->pinned_cap = bytes; A->pinned_is_cu = is_cu;
    return true;
}

static bool rt_ackpt_ensure_bounce(RtState *st, RtAsyncCkptState *A, char *errcode, char *errbuf, size_t errsz) {
    for (int i = 0; i < 2; ++i) {
        if (A->bounce[i]) continue;
        void *p = NULL; bool is_cu = false;
        if (st->is_cuda && st->cu.loaded && !st->cu.is_mock && A->cuMemHostAlloc && A->cuMemFreeHost &&
            A->cuMemHostAlloc(&p, RT_CKPT_BOUNCE_BYTES, 0u) == CUDA_SUCCESS && p) is_cu = true;
        if (!p && !(p = malloc(RT_CKPT_BOUNCE_BYTES))) return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "failed to allocate bounce buffer");
        A->bounce[i] = (uint8_t *)p; A->bounce_is_cu[i] = is_cu;
    }
    return true;
}

static void rt_ackpt_close_reader(RtCkptOpenShard *rd) {
    if (!rd->in_use) return;
    if (rd->fd >= 0) close(rd->fd);
    free(rd->descs);
    free(rd->hash_tab);
    free(rd->chunk_hashes);
    memset(rd, 0, sizeof(*rd));
    rd->fd = -1;
}

static bool rt_ackpt_start_writer_thread(RtAsyncCkptState *A, char *errcode, char *errbuf, size_t errsz) {
    if (A->thread_started) return true;
    A->thread_stop = false;
    if (pthread_create(&A->writer_tid, NULL, rt_ackpt_writer_main, A) != 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INTERNAL", "failed to spawn async checkpoint writer thread");
    A->thread_started = true; return true;
}

static void rt_async_ckpt_shutdown(RtState *st) {
    RtAsyncCkptState *A = st ? (RtAsyncCkptState *)st->ackpt_state : NULL;
    if (!A) return;
    if (A->mu_init) {
        pthread_mutex_lock(&A->mu);
        while (A->writer_busy) pthread_cond_wait(&A->cv_done, &A->mu);
        for (int i = 0; i < RT_CKPT_MAX_HISTORY; ++i) {
            rt_ackpt_register_sess_locked(st, &A->hist[i]);
            if (A->hist[i].sess_owner == st) { A->hist[i].sess_owner = NULL; A->hist[i].in_session = false; }
        }
        A->thread_stop = true; pthread_cond_broadcast(&A->cv_work); pthread_mutex_unlock(&A->mu);
        if (A->thread_started) { (void)pthread_join(A->writer_tid, NULL); A->thread_started = false; }
    }
    rt_ackpt_free_staging(&A->staging);
    for (int i = 0; i < RT_CKPT_MAX_OPEN; ++i) rt_ackpt_close_reader(&A->readers[i]);
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool cu_ok = st && st->is_cuda && st->cu.loaded && !st->poisoned && !cap_blocked;
    if (A->pinned_buf) {
        if (A->pinned_is_cu) { if (cu_ok && A->cuMemFreeHost) (void)A->cuMemFreeHost(A->pinned_buf); else if (cap_blocked) (void)rt_cublas_defer_stuck_handle(A->pinned_buf); }
        else free(A->pinned_buf);
        A->pinned_buf = NULL; A->pinned_cap = 0;
    }
    for (int i = 0; i < 2; ++i) if (A->bounce[i]) {
        if (A->bounce_is_cu[i]) { if (cu_ok && A->cuMemFreeHost) (void)A->cuMemFreeHost(A->bounce[i]); else if (cap_blocked) (void)rt_cublas_defer_stuck_handle(A->bounce[i]); }
        else free(A->bounce[i]);
        A->bounce[i] = NULL;
    }
    if (A->cuda_ready && cu_ok) {
        if (A->ev_compute && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(A->ev_compute);
        if (A->ev_d2h && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(A->ev_d2h);
        if (A->copy_stream && st->cu.cuStreamDestroy_v2) (void)st->cu.cuStreamDestroy_v2(A->copy_stream);
    }
    A->ev_compute = A->ev_d2h = NULL; A->copy_stream = NULL; A->cuda_ready = false;
    if (A->mu_init) { pthread_cond_destroy(&A->cv_done); pthread_cond_destroy(&A->cv_work); pthread_mutex_destroy(&A->mu); A->mu_init = false; }
    free(A); st->ackpt_state = NULL;
}

static inline bool rt_async_ckpt_fork_check_busy(RtState *st, const pthread_mutex_t *fresh) {
    RtAsyncCkptState *A = st ? (RtAsyncCkptState *)st->ackpt_state : NULL;
    if (!A || !A->mu_init) return false;
    if (pthread_mutex_trylock(&A->mu) == 0) { bool busy = A->writer_busy; pthread_mutex_unlock(&A->mu); return busy; }
    memcpy(&A->mu, fresh, sizeof(*fresh)); return true;
}

static inline void rt_async_ckpt_fork_drop(RtState *st) {
    RtAsyncCkptState *A = st ? (RtAsyncCkptState *)st->ackpt_state : NULL;
    if (!A) return;
    if (A->staging.pref.dirfd >= 0) close(A->staging.pref.dirfd);
    free(A->staging.items); free(A->staging.hash_tab);
    if (A->w_pref.dirfd >= 0) close(A->w_pref.dirfd);
    free(A->w_descs); if (A->w_data_owned) free(A->w_data);
    for (int i = 0; i < RT_CKPT_MAX_OPEN; ++i) if (A->readers[i].in_use) {
        if (A->readers[i].fd >= 0) close(A->readers[i].fd);
        free(A->readers[i].descs);
        free(A->readers[i].hash_tab);
        free(A->readers[i].chunk_hashes);
    }
    if (A->pinned_buf && !A->pinned_is_cu) free(A->pinned_buf);
    for (int i = 0; i < 2; ++i) if (A->bounce[i] && !A->bounce_is_cu[i]) free(A->bounce[i]);
    free(A); st->ackpt_state = NULL;
}

static void rt_ackpt_reset_optim_reg(RtState *st, uint64_t handle, bool refresh) {
    if (!st || !st->cu.optim_ctx) return;
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    for (int i = 0; i < RT_OPTIM_MAX_STATES; ++i) if (cx->states[i].h == handle) {
        cx->states[i].norm_pending = false; cx->states[i].adv_round = cx->states[i].norm_round;
        cx->states[i].step_ub = 16777216ULL; cx->states[i].step_exact = false;
        if (refresh && !st->poisoned && !st->cu.is_capturing)
            (void)rt_optim_refresh_step(st, rt_lookup_any(st, handle), &cx->states[i], NULL, NULL, NULL, 0);
        return;
    }
}

static bool rt_ackpt_stage_add_one(RtState *st, RtCkptStaging *sg, const char *name, uint64_t handle,
                                   uint64_t global_numel, uint64_t shard_offset, char *errcode, char *errbuf, size_t errsz) {
    size_t nlen = strlen(name);
    if (nlen == 0 || nlen > RT_CKPT_MAX_NAME) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_ADD: tensor name must be 1..63 bytes");
    RtSlot *slot = rt_lookup_any(st, handle);
    if (!slot || slot->numel < 0 || slot->is_mmap || slot->is_kv_pool) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_ADD: invalid, mmap, or kv_pool tensor handle");
    RtCkptStageReq req; memset(&req, 0, sizeof(req));
    req.n_items = sg->n_items; req.total_data_bytes = sg->total_data_bytes; req.handle = handle;
    req.slot_dtype = (uint64_t)slot->dtype; req.slot_numel = (uint64_t)slot->numel; req.slot_nbytes = (uint64_t)slot->nbytes;
    req.global_numel = global_numel; req.shard_offset = shard_offset; req.name_len = (int64_t)nlen;
    memcpy(req.name, name, nlen + 1u);
    uint8_t z = 0;
    int64_t rc = ckpt_as_stage_plan_add((uint8_t *)&req, (int64_t)sizeof(req),
                                        sg->items ? (const uint8_t *)sg->items : &z,
                                        (int64_t)((size_t)sg->n_items * sizeof(RtCkptStageItem)),
                                        (uint8_t *)sg->hash_tab, (int64_t)sizeof(RtCkptIndex));
    if (rc == -2) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_ADD: tensor limit exceeded");
    if (rc == -3) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_ADD: shard_offset + shard_numel exceeds global_numel");
    if (rc == -4) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_ADD: slot byte-size overflow or mismatch");
    if (rc == -5) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_ADD: checkpoint byte size exceeds limit");
    if (rc == -6) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_ADD: duplicate tensor name '%s'", name);
    if (rc != 0) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_ADD: invalid tensor descriptor");
    if (sg->n_items == sg->cap_items) {
        uint32_t ncap = sg->cap_items ? sg->cap_items * 2u : 256u;
        if (ncap > RT_CKPT_MAX_TENSORS) ncap = RT_CKPT_MAX_TENSORS;
        size_t alloc_sz = 0;
        if (__builtin_mul_overflow((size_t)ncap, sizeof(RtCkptStageItem), &alloc_sz))
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "CKPT_ASYNC_ADD: items array overflow");
        RtCkptStageItem *ni = (RtCkptStageItem *)realloc(sg->items, alloc_sz);
        if (!ni) return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "CKPT_ASYNC_ADD: out of memory");
        sg->items = ni; sg->cap_items = ncap;
    }
    int64_t nn = ckpt_as_stage_fill_item((const uint8_t *)&req, (int64_t)sizeof(req),
                                         (uint8_t *)&sg->items[sg->n_items], (int64_t)sizeof(RtCkptStageItem),
                                         (uint8_t *)sg->hash_tab, (int64_t)sizeof(RtCkptIndex));
    if (nn <= 0) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INTERNAL", "CKPT_ASYNC_ADD: item fill failed");
    sg->total_data_bytes = req.total_data_bytes; sg->n_items = (uint32_t)nn;
    return true;
}

static bool rt_ackpt_snapshot_to_host(RtState *st, RtAsyncCkptState *A, const RtCkptStaging *sg, uint8_t **out_buf,
                                      bool *out_owned, char *errcode, char *errbuf, size_t errsz) {
    uint64_t total = sg->total_data_bytes;
    if (total == 0) { *out_buf = NULL; *out_owned = false; return true; }
    bool direct_pinned = (total <= (uint64_t)A->pinned_cap && A->pinned_buf != NULL);
    uint8_t *dst = direct_pinned ? A->pinned_buf : NULL;
    bool owned = !direct_pinned;
    if (owned) {
        if (total > (uint64_t)SIZE_MAX) return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "CKPT_ASYNC_COMMIT: host staging size exceeds address space");
        if (!(dst = (uint8_t *)malloc((size_t)total))) return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "CKPT_ASYNC_COMMIT: host staging malloc failed (%" PRIu64 " bytes)", total);
    }
    bool use_async_cu = st->is_cuda && st->cu.loaded && !st->cu.is_mock && A->cuda_ready && A->copy_stream &&
                        st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuStreamWaitEvent && st->cu.cuEventRecord && st->cu.cuEventSynchronize;
    if (use_async_cu && (st->cu.cuEventRecord(A->ev_compute, st->cu.stream) != CUDA_SUCCESS ||
                         st->cu.cuStreamWaitEvent(A->copy_stream, A->ev_compute, 0u) != CUDA_SUCCESS)) {
        if (owned) free(dst);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "CKPT_ASYNC_COMMIT: copy-stream event ordering failed");
    }
    if (direct_pinned && use_async_cu) {
        bool any_d2h = false;
        for (uint32_t i = 0; i < sg->n_items; ++i) {
            const RtCkptStageItem *it = &sg->items[i];
            RtSlot *slot = rt_lookup_any(st, it->handle);
            if (!slot || (uint64_t)slot->nbytes != it->desc.nbytes) {
                if (any_d2h && st->cu.cuStreamSynchronize) (void)st->cu.cuStreamSynchronize(A->copy_stream);
                return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_COMMIT: handle changed or freed before commit");
            }
            if (it->desc.nbytes == 0) continue;
            if (slot->is_cuda) {
                CUresult r = st->cu.cuMemcpyDtoHAsync_v2(dst + it->desc.data_offset, slot->dev_ptr, (size_t)it->desc.nbytes, A->copy_stream);
                if (r != CUDA_SUCCESS) {
                    if (any_d2h && st->cu.cuStreamSynchronize) (void)st->cu.cuStreamSynchronize(A->copy_stream);
                    return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "CKPT_ASYNC_COMMIT: cuMemcpyDtoHAsync failed (%d)", (int)r);
                }
                any_d2h = true;
            } else memcpy(dst + it->desc.data_offset, slot->host_ptr, (size_t)it->desc.nbytes);
        }
        if (st->cu.cuEventRecord(A->ev_d2h, A->copy_stream) != CUDA_SUCCESS || st->cu.cuEventSynchronize(A->ev_d2h) != CUDA_SUCCESS)
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "CKPT_ASYNC_COMMIT: D2H copy event sync failed");
    } else if (use_async_cu) {
        if (!rt_ackpt_ensure_bounce(st, A, errcode, errbuf, errsz)) { if (owned) free(dst); return false; }
        for (uint32_t i = 0; i < sg->n_items; ++i) {
            const RtCkptStageItem *it = &sg->items[i];
            RtSlot *slot = rt_lookup_any(st, it->handle);
            if (!slot || (uint64_t)slot->nbytes != it->desc.nbytes) { if (owned) free(dst); return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_COMMIT: handle changed or freed before commit"); }
            if (it->desc.nbytes == 0) continue;
            if (!slot->is_cuda) { memcpy(dst + it->desc.data_offset, slot->host_ptr, (size_t)it->desc.nbytes); continue; }
            for (size_t off = 0, rem = (size_t)it->desc.nbytes; rem > 0;) {
                size_t chunk = rem > RT_CKPT_BOUNCE_BYTES ? RT_CKPT_BOUNCE_BYTES : rem;
                if (st->cu.cuMemcpyDtoHAsync_v2(A->bounce[0], slot->dev_ptr + (CUdeviceptr)off, chunk, A->copy_stream) != CUDA_SUCCESS ||
                    st->cu.cuEventRecord(A->ev_d2h, A->copy_stream) != CUDA_SUCCESS || st->cu.cuEventSynchronize(A->ev_d2h) != CUDA_SUCCESS) {
                    if (owned) free(dst);
                    return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "CKPT_ASYNC_COMMIT: chunked D2H failed");
                }
                memcpy(dst + it->desc.data_offset + off, A->bounce[0], chunk);
                off += chunk; rem -= chunk;
            }
        }
    } else {
        if (st->is_cuda && rt_cuda_sync(st) != CUDA_SUCCESS) { if (owned) free(dst); return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "CKPT_ASYNC_COMMIT: stream sync failed"); }
        for (uint32_t i = 0; i < sg->n_items; ++i) {
            const RtCkptStageItem *it = &sg->items[i];
            RtSlot *slot = rt_lookup_any(st, it->handle);
            if (!slot || (uint64_t)slot->nbytes != it->desc.nbytes) { if (owned) free(dst); return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_COMMIT: handle changed or freed before commit"); }
            if (it->desc.nbytes == 0) continue;
            if (slot->is_cuda) {
                if (rt_cu_dtoh(st, dst + it->desc.data_offset, slot->dev_ptr, (size_t)it->desc.nbytes) != CUDA_SUCCESS) {
                    if (owned) free(dst);
                    return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "CKPT_ASYNC_COMMIT: D2H copy failed");
                }
            } else memcpy(dst + it->desc.data_offset, slot->host_ptr, (size_t)it->desc.nbytes);
        }
    }
    *out_buf = dst; *out_owned = owned; return true;
}

static const char *rt_ackpt_state_str(RtCkptJobState s) {
    static const char *const nm[] = {"none", "staging", "writing", "done", "error"};
    return (s >= RT_CKPT_ST_NONE && s <= RT_CKPT_ST_ERROR) ? nm[s] : "none";
}

static bool rt_ackpt_pread_all(int fd, uint8_t *buf, size_t n, off_t file_off) {
    for (size_t got = 0; got < n;) {
        ssize_t r = pread(fd, buf + got, n - got, file_off + (off_t)got);
        if (r < 0) { if (errno == EINTR) continue; return false; }
        if (r == 0) return false;
        got += (size_t)r;
    }
    return true;
}

/* Verifies open shard digest and captures per-64KiB-chunk FNV-1a hashes to prevent TOCTOU before LOAD_SLICE.
 * ACPT0002 digests header(payload_hash=0) + descs + payload; ACPT0001 digests payload only (read-compat). */
static bool rt_ackpt_verify_reader(RtCkptOpenShard *rd, char *errcode, char *errbuf, size_t errsz) {
    uint8_t *tmp = (uint8_t *)malloc(RT_CKPT_VERIFY_CHUNK);
    if (!tmp) return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "CKPT_LOAD_VERIFY: OOM");
    size_t n_chunks = rd->hdr.total_data_bytes > 0
                          ? (size_t)((rd->hdr.total_data_bytes - 1u) / RT_CKPT_VERIFY_CHUNK + 1u)
                          : 0u;
    uint64_t *ch = n_chunks ? (uint64_t *)malloc(n_chunks * sizeof(uint64_t)) : NULL;
    if (n_chunks && !ch) {
        free(tmp);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "CKPT_LOAD_VERIFY: OOM");
    }
    uint64_t h = 14695981039346656037ULL;
    if (rd->hdr.version >= 2u) {
        RtCkptHeader h0 = rd->hdr;
        h0.payload_hash = 0;
        h = rt_ackpt_hash_update(h, &h0, sizeof(h0));
        if (rd->hdr.n_tensors > 0)
            h = rt_ackpt_hash_update(h, rd->descs, (size_t)rd->hdr.n_tensors * sizeof(RtCkptTensorDesc));
    }
    size_t ci = 0;
    for (uint64_t off = 0, rem = rd->hdr.total_data_bytes; rem > 0; ++ci) {
        size_t chunk = rem > RT_CKPT_VERIFY_CHUNK ? RT_CKPT_VERIFY_CHUNK : (size_t)rem;
        if (!rt_ackpt_pread_all(rd->fd, tmp, chunk, (off_t)(rd->data_file_offset + off))) {
            free(ch);
            free(tmp);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_IO", "CKPT_LOAD_VERIFY: read failed");
        }
        ch[ci] = rt_ackpt_hash_update(14695981039346656037ULL, tmp, chunk);
        h = rt_ackpt_hash_update(h, tmp, chunk);
        off += chunk;
        rem -= chunk;
    }
    free(tmp);
    if (h != rd->hdr.payload_hash) {
        free(ch);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_IO", "CKPT_LOAD_VERIFY: checksum mismatch");
    }
    free(rd->chunk_hashes);
    rd->chunk_hashes = ch;
    rd->n_chunks = n_chunks;
    rd->verified = true;
    return true;
}

/* Reads [file_pos, file_pos + n) through a temporary 64 KiB chunk buffer, verifying every overlapped chunk
 * against the per-chunk digests captured during verification before copying any byte into dst (TOCTOU-safe). */
static bool rt_ackpt_pread_verified(RtCkptOpenShard *rd, uint8_t *dst, size_t n, uint64_t file_pos,
                                    const char *name, char *errcode, char *errbuf, size_t errsz) {
    if (n == 0) return true;
    if (!rd->verified || !rd->chunk_hashes || file_pos < rd->data_file_offset)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_IO", "CKPT_LOAD_SLICE: unverified shard for '%s'", name);
    uint8_t *vbuf = (uint8_t *)malloc(RT_CKPT_VERIFY_CHUNK);
    if (!vbuf) return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "CKPT_LOAD_SLICE: OOM");
    uint64_t rel = file_pos - rd->data_file_offset;
    for (size_t done = 0; done < n;) {
        size_t ci = (size_t)((rel + done) / RT_CKPT_VERIFY_CHUNK);
        if (ci >= rd->n_chunks) {
            free(vbuf);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_IO", "CKPT_LOAD_SLICE: chunk index OOB for '%s'", name);
        }
        uint64_t c_off = (uint64_t)ci * RT_CKPT_VERIFY_CHUNK;
        uint64_t c_rem = rd->hdr.total_data_bytes - c_off;
        size_t c_len = c_rem > RT_CKPT_VERIFY_CHUNK ? RT_CKPT_VERIFY_CHUNK : (size_t)c_rem;
        if (!rt_ackpt_pread_all(rd->fd, vbuf, c_len, (off_t)(rd->data_file_offset + c_off))) {
            free(vbuf);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_IO", "CKPT_LOAD_SLICE: pread failed for '%s'", name);
        }
        if (rt_ackpt_hash_update(14695981039346656037ULL, vbuf, c_len) != rd->chunk_hashes[ci]) {
            free(vbuf);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_IO",
                                "CKPT_LOAD_SLICE: checkpoint modified after verification (TOCTOU) for '%s'", name);
        }
        size_t in_c = (size_t)((rel + done) - c_off);
        size_t take = c_len - in_c;
        if (take > n - done) take = n - done;
        memcpy(dst + done, vbuf + in_c, take);
        done += take;
    }
    free(vbuf);
    return true;
}

static bool rt_ackpt_load_slice_one(RtState *st, RtAsyncCkptState *A, RtCkptOpenShard *rd, const char *name,
                                    uint64_t dst_h, uint64_t dst_eoff, uint64_t src_eoff, uint64_t ecount,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (!rd->verified && !rt_ackpt_verify_reader(rd, errcode, errbuf, errsz))
        return false;
    RtSlot *slot = rt_lookup_any(st, dst_h);
    if (!slot || slot->numel < 0 || slot->is_mmap || slot->is_kv_pool)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_LOAD_SLICE: invalid, mmap, or kv_pool destination handle");
    size_t nlen = strlen(name);
    if (nlen == 0 || nlen > RT_CKPT_MAX_NAME) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_LOAD_SLICE: tensor '%s' not found in shard", name);
    RtCkptSlicePlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.data_file_offset = rd->data_file_offset;
    pl.dst_dtype = (uint64_t)slot->dtype;
    pl.dst_numel = (uint64_t)slot->numel;
    pl.dst_eoff = dst_eoff;
    pl.src_eoff = src_eoff;
    pl.ecount = ecount;
    pl.name_len = (int64_t)nlen;
    memcpy(pl.name, name, nlen + 1u);
    uint8_t z = 0;
    int64_t rc = ckpt_as_plan_slice((uint8_t *)&pl, (int64_t)sizeof(pl),
                                    rd->descs ? (const uint8_t *)rd->descs : &z,
                                    (int64_t)((size_t)rd->hdr.n_tensors * sizeof(RtCkptTensorDesc)),
                                    (const uint8_t *)rd->hash_tab, (int64_t)sizeof(RtCkptIndex));
    if (rc == -1) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_LOAD_SLICE: tensor '%s' not found in shard", name);
    if (rc == -2) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_LOAD_SLICE: dtype mismatch for '%s'", name);
    if (rc == -3) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_LOAD_SLICE: whole-tensor size mismatch for '%s'", name);
    if (rc == -4) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_LOAD_SLICE: slice bounds overflow for '%s'", name);
    if (rc != 0) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_LOAD_SLICE: byte offset overflow for '%s'", name);
    if (pl.copy_bytes == 0) return true;
    if (pl.copy_bytes > (uint64_t)SIZE_MAX) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_LOAD_SLICE: slice size exceeds address space for '%s'", name);
    if (!slot->is_cuda) {
        if (!slot->host_ptr) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_LOAD_SLICE: missing host buffer for '%s'", name);
        /* Invalidate cached weight-packs before chunk writes so a late TOCTOU/IO failure never leaves stale packs. */
        rt_wpack_invalidate_slot(st, dst_h, slot->host_ptr);
        if (!rt_ackpt_pread_verified(rd, (uint8_t *)slot->host_ptr + pl.dst_boff, (size_t)pl.copy_bytes,
                                     pl.file_pos, name, errcode, errbuf, errsz))
            return false;
        return true;
    }
    if (!rt_ackpt_ensure_bounce(st, A, errcode, errbuf, errsz)) return false;
    /* Invalidate optimizer registration before chunk writes so a mid-transfer error never leaves stale state. */
    rt_ackpt_reset_optim_reg(st, dst_h, false);
    for (size_t off = 0, rem = (size_t)pl.copy_bytes; rem > 0;) {
        size_t chunk = rem > RT_CKPT_BOUNCE_BYTES ? RT_CKPT_BOUNCE_BYTES : rem;
        if (!rt_ackpt_pread_verified(rd, A->bounce[0], chunk, pl.file_pos + off, name, errcode, errbuf, errsz))
            return false;
        CUresult r = (st->cu.cuMemcpyHtoDAsync_v2 && !st->cu.is_mock)
                         ? st->cu.cuMemcpyHtoDAsync_v2(slot->dev_ptr + (CUdeviceptr)(pl.dst_boff + off), A->bounce[0], chunk, st->cu.stream)
                         : rt_cu_htod(st, slot->dev_ptr + (CUdeviceptr)(pl.dst_boff + off), A->bounce[0], chunk);
        if (r != CUDA_SUCCESS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "CKPT_LOAD_SLICE: H2D copy failed (%d)", (int)r);
        if (st->cu.cuMemcpyHtoDAsync_v2 && !st->cu.is_mock && rt_cuda_sync(st) != CUDA_SUCCESS)
            return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA", "CKPT_LOAD_SLICE: stream sync failed");
        off += chunk;
        rem -= chunk;
    }
    rt_ackpt_reset_optim_reg(st, dst_h, true);
    if (st->poisoned) return rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "CKPT_LOAD_SLICE: optimizer state refresh failed");
    return true;
}

static int rt_ackpt_fail(char *ec, char *eb, size_t ez, const char *code, const char *msg) {
    strcpy(ec, code); snprintf(eb, ez, "%s", msg); return -1;
}

static int rt_ackpt_dispatch_dist(RtState *st, int64_t vid, char **toks, int ntoks,
                                  char *payload, size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    if (vid == 1) { /* DIST_SET_TIMEOUT */
        int pg_id = -1, tmo = 0;
        if (ntoks != 5 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_int(toks[4], &tmo) || tmo < 100 || tmo > 600000)
            return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_PARSE", "DIST_SET_TIMEOUT expects <pg_id> <timeout_ms 100..600000>");
        RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
        if (!pg) return -1;
        pg->timeout_ms = tmo; snprintf(payload, payload_sz, "%d", tmo); return 1;
    }
    if (vid == 2) { /* DIST_WATCHDOG_CHECK */
        int pg_id = -1;
        if (ntoks != 4 || !rt_parse_int(toks[3], &pg_id) || pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS)
            return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_PARSE", "DIST_WATCHDOG_CHECK expects <pg_id>");
        RtDistGroup *pg = &g_dist_groups[pg_id];
        if (!rt_dist_group_live(pg_id)) { snprintf(payload, payload_sz, "inactive"); return 1; }
        if (pg->aborted) { snprintf(payload, payload_sz, "aborted"); return 1; }
        if (pg->is_nccl && pg->nccl_comm && g_nccl.ncclCommGetAsyncError) {
            ncclResult_t ae = ncclSuccess;
            if (g_nccl.ncclCommGetAsyncError(pg->nccl_comm, &ae) == ncclSuccess && ae != ncclSuccess) {
                snprintf(payload, payload_sz, "async_err %d", (int)ae); return 1;
            }
        }
        snprintf(payload, payload_sz, "healthy"); return 1;
    }
    if (vid == 3) { /* DIST_ABORT_EPOCH */
        if (ntoks != 3) return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_PARSE", "DIST_ABORT_EPOCH takes no args");
        uint32_t nccl_mask = 0;
        for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i)
            if (rt_dist_group_live(i) && g_dist_groups[i].is_nccl && g_dist_groups[i].nccl_comm) nccl_mask |= (1u << i);
        if (nccl_mask) rt_dg_abort_mask(st, nccl_mask);
        int closed = 0;
        for (int i = RT_MAX_DIST_GROUPS - 1; i >= 0; --i) if (rt_dist_group_live(i)) {
            rt_dist_abort_group(&g_dist_groups[i]); rt_nccl_comm_free_group(st, &g_dist_groups[i]);
            rt_dist_close_group(&g_dist_groups[i]); rt_p2p_ar_clear_ctrl(i); closed++;
        }
        g_rt_comm_abort_owner = NULL; g_rt_join_expired = false;
        bool wedged = rt_streams_teardown_wedged(st);
        if (!wedged && st->is_cuda && st->cu.loaded && !st->cu.is_mock) (void)rt_cuda_sync(st);
        size_t vfree = 0, vtot = 0;
        if (st->is_cuda && st->cu.cuMemGetInfo_v2) (void)st->cu.cuMemGetInfo_v2(&vfree, &vtot);
        snprintf(payload, payload_sz, "%d %d %zu", closed, wedged ? 1 : 0, (vtot >= vfree) ? (vtot - vfree) : 0);
        return 1;
    }
    if (vid == 4) { /* NCCL_BCAST_BATCH */
        int pg_id = -1, root = -1, n = 0;
        if (ntoks < 7 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_int(toks[4], &root) ||
            !rt_parse_int(toks[5], &n) || n < 1 || n > RT_CKPT_MAX_BATCH_BCAST || ntoks != 6 + n)
            return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_PARSE", "NCCL_BCAST_BATCH expects <pg_id> <root> <n 1..240> <h0> ...");
        RtDistGroup *pg = rt_p2p_group(st, pg_id, errcode, errbuf, errsz);
        if (!pg) return -1;
        if (root < 0 || root >= pg->world_size)
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "NCCL_BCAST_BATCH: root rank %d out of range [0, %d)", root, pg->world_size) ? 1 : -1;
        uint64_t hs[RT_CKPT_MAX_BATCH_BCAST], total_bytes = 0;
        RtSlot *slots[RT_CKPT_MAX_BATCH_BCAST];
        for (int i = 0; i < n; ++i) {
            if (!rt_parse_u64(toks[6 + i], &hs[i])) return rt_dist_errf(errcode, errbuf, errsz, "ERR_PARSE", "NCCL_BCAST_BATCH: invalid handle at %d", i) ? 1 : -1;
            RtSlot *s = rt_lookup_any(st, hs[i]);
            if (!s || !s->is_cuda) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "NCCL_BCAST_BATCH: handle %d is not a live CUDA slot", i) ? 1 : -1;
            if (__builtin_add_overflow(total_bytes, (uint64_t)s->nbytes, &total_bytes))
                return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "NCCL_BCAST_BATCH: byte count overflow");
            slots[i] = s;
        }
        if (!g_nccl.ncclBroadcast || !g_nccl_p2p.ncclGroupStart || !g_nccl_p2p.ncclGroupEnd ||
            !g_nccl_p2p.cuStreamQuery || !g_nccl_p2p.ncclCommAbort)
            return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "NCCL_BCAST_BATCH: NCCL broadcast/group/bounded-abort symbols unavailable");
        double t0 = rt_ackpt_now_ms(); rt_nccl_mark_launch(st);
        if (g_nccl_p2p.ncclGroupStart() != ncclSuccess) { rt_nccl_abort_comm(pg); return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_DIST_NCCL", "NCCL_BCAST_BATCH: ncclGroupStart failed"); }
        bool ok = true;
        for (int i = 0; i < n && ok; ++i) if (slots[i]->nbytes)
            ok = g_nccl.ncclBroadcast((const void *)(uintptr_t)slots[i]->dev_ptr, (void *)(uintptr_t)slots[i]->dev_ptr,
                                      slots[i]->nbytes, ncclUint8, root, pg->nccl_comm, st->cu.stream) == ncclSuccess;
        bool end_ok = (g_nccl_p2p.ncclGroupEnd() == ncclSuccess);
        if (!ok || !end_ok) {
            rt_nccl_abort_drain(st, pg);
            for (int i = 0; i < n; ++i) rt_ackpt_reset_optim_reg(st, hs[i], false);
            return rt_ackpt_fail(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL",
                                 "NCCL_BCAST_BATCH: grouped ncclBroadcast failed");
        }
        if (!rt_nccl_wait(st, pg, "NCCL_BCAST_BATCH", errcode, errbuf, errsz)) {
            for (int i = 0; i < n; ++i) rt_ackpt_reset_optim_reg(st, hs[i], false);
            return -1;
        }
        for (int i = 0; i < n; ++i) {
            rt_ackpt_reset_optim_reg(st, hs[i], true);
            if (st->poisoned) return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "NCCL_BCAST_BATCH: optimizer state refresh failed");
        }
        snprintf(payload, payload_sz, "%" PRIu64 " %.3f", total_bytes, rt_ackpt_now_ms() - t0); return 1;
    }
    if (ntoks != 4) return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_PARSE", "CKPT_OPTIM_RESET_ROUND expects <state_handle>");
    if (!rt_cuda_ensure_optim_mod(st, errcode, errbuf, errsz)) return -1;
    RtOptimStateReg *reg = NULL; RtSlot *s = rt_optim_state_slot(st, toks[3], &reg, errcode, errbuf, errsz);
    if (!s || !reg) return -1;
    RtOptimStateImg img;
    if (!rt_optim_state_io(st, s, &img, false, errcode, errbuf, errsz)) return -1;
    img.acc_sq = 0.0; img.acc_inf = 0u; img.norm_ticket = 0u;
    if (!rt_optim_state_io(st, s, &img, true, errcode, errbuf, errsz)) return -1;
    reg->norm_pending = false; reg->adv_round = reg->norm_round;
    snprintf(payload, payload_sz, "%.0f", (double)img.step); return 1;
}

static int rt_ackpt_dispatch_commit(RtState *st, RtAsyncCkptState *A, char **toks, int ntoks,
                                    char *payload, size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    uint64_t jid = 0;
    if (ntoks != 4 || !rt_parse_u64(toks[3], &jid)) return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_PARSE", "CKPT_ASYNC_COMMIT expects <job_id>");
    if (!A->staging.active || A->staging.job_id != jid) return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_COMMIT: no matching staging job");
    rt_ackpt_wait_writer_idle(st, A);
    RtCkptStaging *sg = &A->staging; size_t desc_bytes = 0;
    if (__builtin_mul_overflow((size_t)sg->n_items, sizeof(RtCkptTensorDesc), &desc_bytes)) {
        rt_ackpt_free_staging(sg); return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_OOM", "CKPT_ASYNC_COMMIT: descriptor table overflow");
    }
    RtCkptTensorDesc *descs = sg->n_items ? (RtCkptTensorDesc *)malloc(desc_bytes) : NULL;
    if (sg->n_items && !descs) { rt_ackpt_free_staging(sg); return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_OOM", "CKPT_ASYNC_COMMIT: descriptor allocation failed"); }
    for (uint32_t i = 0; i < sg->n_items; ++i) descs[i] = sg->items[i].desc;
    double t_snap0 = rt_ackpt_now_ms(); uint8_t *host_data = NULL; bool data_owned = false;
    if (!rt_ackpt_snapshot_to_host(st, A, sg, &host_data, &data_owned, errcode, errbuf, errsz)) { free(descs); rt_ackpt_free_staging(sg); return -1; }
    double snap_ms = rt_ackpt_now_ms() - t_snap0;
    RtCkptHeader hdr;
    uint64_t hp[6] = { sg->n_items, sg->total_data_bytes, sg->step, sg->rank, sg->world_size, sg->do_fsync ? 1u : 0u };
    int64_t tfb = ckpt_as_init_header((uint8_t *)&hdr, (int64_t)sizeof(hdr), (const uint8_t *)hp, (int64_t)sizeof(hp));
    if (tfb < 0) { if (data_owned) free(host_data); free(descs); rt_ackpt_free_staging(sg); return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_COMMIT: header overflow"); }
    uint64_t total_file_bytes = (uint64_t)tfb;
    RtPathRef pref = sg->pref; sg->pref.dirfd = -1;
    bool sess_reserved = sg->sess_reserved; sg->sess_reserved = false;
    bool sync_mode = sg->sync_mode, do_fsync = sg->do_fsync;
    uint32_t n_descs = sg->n_items; uint64_t data_bytes = sg->total_data_bytes;
    rt_ackpt_free_staging(sg);
    if (sync_mode) {
        double t_disk0 = rt_ackpt_now_ms(); char werr[192] = {0}; uint64_t prog = 0;
        unsigned long long tag = atomic_fetch_add_explicit(&g_ackpt_tmp_seq, 1ULL, memory_order_relaxed) + 1ULL;
        bool ok = rt_ackpt_commit_file_worker(NULL, &pref, &hdr, descs, n_descs, host_data, data_bytes, do_fsync, tag, &prog, werr, sizeof(werr));
        double disk_ms = rt_ackpt_now_ms() - t_disk0;
        bool in_sess = pref.in_session, sess_registered = false; const RtState *sowner = pref.owner;
        char sleaf[NAME_MAX + 1]; memcpy(sleaf, pref.leaf, sizeof(sleaf));
        if (ok && in_sess) {
            if (rt_pg_commit_session_reservation(sowner, sleaf, sess_reserved)) sess_registered = true;
            else { (void)unlinkat(pref.dirfd, pref.leaf, 0); ok = false; snprintf(werr, sizeof(werr), "failed to register session directory checkpoint"); }
        } else if (!ok && sess_reserved && in_sess) rt_pg_release_session_reservation(sowner, sleaf);
        rt_pg_release(&pref); free(descs); if (data_owned) free(host_data);
        pthread_mutex_lock(&A->mu);
        RtCkptJobRecord *rec = rt_ackpt_alloc_rec_locked(A, jid);
        rec->total_bytes = total_file_bytes; rec->bytes_written = ok ? total_file_bytes : 0;
        rec->snap_ms = snap_ms; rec->disk_ms = disk_ms; rec->in_session = in_sess; rec->sess_owner = sowner;
        memcpy(rec->sess_leaf, sleaf, sizeof(sleaf)); rec->sess_registered = sess_registered;
        rec->state = ok ? RT_CKPT_ST_DONE : RT_CKPT_ST_ERROR;
        if (!ok) snprintf(rec->err_msg, sizeof(rec->err_msg), "%s", werr);
        A->total_jobs++; A->last_snap_ms = snap_ms; A->last_disk_ms = disk_ms;
        pthread_mutex_unlock(&A->mu);
        if (!ok) return rt_dist_errf(errcode, errbuf, errsz, "ERR_IO", "CKPT_ASYNC_COMMIT (sync): %s", werr) ? 1 : -1;
        snprintf(payload, payload_sz, "%" PRIu64 " %" PRIu64 " %.3f %.3f", jid, total_file_bytes, snap_ms, disk_ms); return 1;
    }
    if (!rt_ackpt_start_writer_thread(A, errcode, errbuf, errsz)) {
        if (sess_reserved && pref.in_session) rt_pg_release_session_reservation(pref.owner, pref.leaf);
        rt_pg_release(&pref); free(descs); if (data_owned) free(host_data); return -1;
    }
    pthread_mutex_lock(&A->mu);
    RtCkptJobRecord *rec = rt_ackpt_alloc_rec_locked(A, jid);
    rec->state = RT_CKPT_ST_WRITING; rec->total_bytes = total_file_bytes; rec->snap_ms = snap_ms;
    rec->in_session = pref.in_session; rec->sess_owner = pref.owner; memcpy(rec->sess_leaf, pref.leaf, sizeof(rec->sess_leaf));
    A->w_job_id = jid; A->w_pref = pref; A->w_sess_reserved = sess_reserved; A->w_hdr = hdr;
    A->w_descs = descs; A->w_n_descs = n_descs; A->w_data = host_data; A->w_data_owned = data_owned;
    A->w_data_bytes = data_bytes; A->w_do_fsync = do_fsync; A->w_snap_ms = snap_ms;
    A->writer_busy = true; A->has_work = true; A->total_jobs++; A->last_snap_ms = snap_ms;
    pthread_cond_signal(&A->cv_work); pthread_mutex_unlock(&A->mu);
    snprintf(payload, payload_sz, "%" PRIu64 " %" PRIu64 " %.3f 0.000", jid, total_file_bytes, snap_ms); return 1;
}

static int rt_ackpt_dispatch_save(RtState *st, RtAsyncCkptState *A, int64_t vid, char **toks, int ntoks,
                                  char *payload, size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    if (vid == 6) { /* CKPT_ASYNC_INIT */
        uint64_t pbytes = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &pbytes) || pbytes > (uint64_t)SIZE_MAX)
            return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_PARSE", "CKPT_ASYNC_INIT expects <pinned_bytes>");
        if (!rt_ackpt_alloc_pinned(st, A, (size_t)pbytes, errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "%zu %d", A->pinned_cap, A->pinned_is_cu ? 1 : 0); return 1;
    }
    if (vid == 7) { /* CKPT_ASYNC_BEGIN */
        uint64_t step = 0; int rank = 0, world = 1, sync_mode = 0, do_fsync = 1;
        if (ntoks < 7 || ntoks > 9 || !rt_parse_u64(toks[4], &step) || !rt_parse_int(toks[5], &rank) || rank < 0 ||
            !rt_parse_int(toks[6], &world) || world < 1 || rank >= world ||
            (ntoks >= 8 && (!rt_parse_int(toks[7], &sync_mode) || (sync_mode != 0 && sync_mode != 1))) ||
            (ntoks >= 9 && (!rt_parse_int(toks[8], &do_fsync) || (do_fsync != 0 && do_fsync != 1))))
            return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_PARSE", "CKPT_ASYNC_BEGIN expects <path> <step> <rank> <world> [sync_0_1] [fsync_0_1]");
        if (A->staging.active) return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_BEGIN: another checkpoint job is already staging");
        RtPathRef pref; const char *pcode = NULL, *pmsg = NULL;
        if (!rt_pg_resolve(st, toks[3], true, &pref, &pcode, &pmsg))
            return rt_ackpt_fail(errcode, errbuf, errsz, pcode ? pcode : "ERR_INVALID_ARG", pmsg ? pmsg : RT_PG_MSG_POLICY);
        if (!pref.unsafe) {
            struct stat lsb;
            if (fstatat(pref.dirfd, pref.leaf, &lsb, AT_SYMLINK_NOFOLLOW) == 0 && (!S_ISREG(lsb.st_mode) || lsb.st_uid != geteuid())) {
                rt_pg_release(&pref); return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", RT_PG_MSG_REPLACE);
            }
        }
        bool sess_reserved = false;
        if (pref.in_session) {
            pthread_mutex_lock(&g_rt_pg_sess_mu);
            bool sess_full = rt_pg_owner_quota_full_locked(pref.owner, pref.leaf);
            bool res_ok = !sess_full && rt_pg_reserve_session_locked(pref.owner, pref.leaf);
            pthread_mutex_unlock(&g_rt_pg_sess_mu);
            if (sess_full) { rt_pg_release(&pref); return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "too many files in the session directory (64)"); }
            if (!res_ok) { rt_pg_release(&pref); return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_OOM", "CKPT_ASYNC_BEGIN: out of memory tracking session directory files"); }
            sess_reserved = true;
        }
        RtCkptIndex *ht = (RtCkptIndex *)calloc(1, sizeof(*ht));
        if (!ht) {
            if (sess_reserved) rt_pg_release_session_reservation(pref.owner, pref.leaf);
            rt_pg_release(&pref); return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_OOM", "CKPT_ASYNC_BEGIN: hash table allocation failed");
        }
        uint64_t jid = ++A->next_job_id;
        ht->salt = (jid * UINT64_C(0x9e3779b97f4a7c15)) ^ (uint64_t)(uintptr_t)ht ^ step;
        A->staging = (RtCkptStaging){ .active = true, .job_id = jid, .step = step, .rank = (uint32_t)rank,
            .world_size = (uint32_t)world, .sync_mode = (sync_mode != 0), .do_fsync = (do_fsync != 0),
            .sess_reserved = sess_reserved, .pref = pref, .hash_tab = ht };
        snprintf(payload, payload_sz, "%" PRIu64, jid); return 1;
    }
    if (vid == 8) { /* CKPT_ASYNC_ABORT */
        uint64_t jid = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &jid) || !A->staging.active || A->staging.job_id != jid)
            return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_ABORT: no matching staging job");
        rt_ackpt_free_staging(&A->staging); return 1;
    }
    if (vid == 9) { /* CKPT_ASYNC_ADD */
        uint64_t jid = 0, h = 0, gnum = 0, soff = 0;
        if (ntoks < 6 || ntoks > 8 || !rt_parse_u64(toks[3], &jid) || !rt_parse_u64(toks[5], &h) ||
            (ntoks >= 7 && !rt_parse_u64(toks[6], &gnum)) || (ntoks >= 8 && !rt_parse_u64(toks[7], &soff)))
            return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_PARSE", "CKPT_ASYNC_ADD expects <job_id> <name> <handle> [global_numel] [shard_offset]");
        if (!A->staging.active || A->staging.job_id != jid)
            return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_ADD: no matching staging job");
        return rt_ackpt_stage_add_one(st, &A->staging, toks[4], h, gnum, soff, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (vid == 10) { /* CKPT_ASYNC_ADD_MANY */
        uint64_t jid = 0; int n = 0;
        if (ntoks < 5 || !rt_parse_u64(toks[3], &jid) || !rt_parse_int(toks[4], &n) || n < 1 || n > 60 || ntoks != 5 + 4 * n)
            return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_PARSE", "CKPT_ASYNC_ADD_MANY expects <job_id> <n 1..60> (<name> <h> <gnum> <soff>)...");
        if (!A->staging.active || A->staging.job_id != jid)
            return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_ADD_MANY: no matching staging job");
        for (int i = 0; i < n; ++i) {
            uint64_t h = 0, gnum = 0, soff = 0;
            if (!rt_parse_u64(toks[5 + 4 * i + 1], &h) || !rt_parse_u64(toks[5 + 4 * i + 2], &gnum) || !rt_parse_u64(toks[5 + 4 * i + 3], &soff))
                return rt_dist_errf(errcode, errbuf, errsz, "ERR_PARSE", "CKPT_ASYNC_ADD_MANY: invalid numeric arg at item %d", i) ? 1 : -1;
            if (!rt_ackpt_stage_add_one(st, &A->staging, toks[5 + 4 * i], h, gnum, soff, errcode, errbuf, errsz)) return -1;
        }
        snprintf(payload, payload_sz, "%u", A->staging.n_items); return 1;
    }
    if (vid == 11) return rt_ackpt_dispatch_commit(st, A, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz);
    if (vid == 12) { /* CKPT_ASYNC_POLL */
        uint64_t jid = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &jid)) return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_PARSE", "CKPT_ASYNC_POLL expects <job_id>");
        pthread_mutex_lock(&A->mu);
        RtCkptJobRecord *rec = rt_ackpt_find_rec_locked(A, jid);
        if (!rec) { pthread_mutex_unlock(&A->mu); return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_POLL: unknown job_id"); }
        rt_ackpt_register_sess_locked(st, rec); RtCkptJobRecord snap = *rec;
        pthread_mutex_unlock(&A->mu);
        snprintf(payload, payload_sz, "%s %" PRIu64 " %" PRIu64 " %.3f %.3f", rt_ackpt_state_str(snap.state), snap.bytes_written, snap.total_bytes, snap.snap_ms, snap.disk_ms);
        return 1;
    }
    if (vid == 13) { /* CKPT_ASYNC_WAIT */
        uint64_t jid = 0; int tmo_ms = 0;
        if (ntoks < 4 || ntoks > 5 || !rt_parse_u64(toks[3], &jid) || (ntoks == 5 && (!rt_parse_int(toks[4], &tmo_ms) || tmo_ms < 0)))
            return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_PARSE", "CKPT_ASYNC_WAIT expects <job_id> [timeout_ms]");
        pthread_mutex_lock(&A->mu);
        RtCkptJobRecord *rec = rt_ackpt_find_rec_locked(A, jid);
        if (!rec) { pthread_mutex_unlock(&A->mu); return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_WAIT: unknown job_id"); }
        struct timespec dl;
        if (tmo_ms > 0) {
            clock_gettime(CLOCK_REALTIME, &dl);
            dl.tv_sec += tmo_ms / 1000; dl.tv_nsec += (long)(tmo_ms % 1000) * 1000000L;
            if (dl.tv_nsec >= 1000000000L) { dl.tv_sec += 1; dl.tv_nsec -= 1000000000L; }
        }
        bool timed_out = false;
        while (rec->state == RT_CKPT_ST_WRITING) {
            if (tmo_ms > 0) { if (pthread_cond_timedwait(&A->cv_done, &A->mu, &dl) == ETIMEDOUT) { timed_out = true; break; } }
            else pthread_cond_wait(&A->cv_done, &A->mu);
            if (!(rec = rt_ackpt_find_rec_locked(A, jid))) break;
        }
        if (rec) rt_ackpt_register_sess_locked(st, rec);
        RtCkptJobRecord snap; memset(&snap, 0, sizeof(snap)); if (rec) snap = *rec;
        pthread_mutex_unlock(&A->mu);
        if (timed_out) return rt_dist_errf(errcode, errbuf, errsz, "ERR_TIMEOUT", "CKPT_ASYNC_WAIT timed out after %d ms", tmo_ms) ? 1 : -1;
        if (snap.state == RT_CKPT_ST_ERROR) return rt_dist_errf(errcode, errbuf, errsz, "ERR_IO", "CKPT_ASYNC_WAIT failed: %s", snap.err_msg) ? 1 : -1;
        snprintf(payload, payload_sz, "%s %" PRIu64 " %.3f %.3f", rt_ackpt_state_str(snap.state), snap.total_bytes, snap.snap_ms, snap.disk_ms);
        return 1;
    }
    if (ntoks != 3) return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_PARSE", "CKPT_ASYNC_STAT takes no args");
    pthread_mutex_lock(&A->mu);
    bool busy = A->writer_busy; uint64_t jobs = A->total_jobs; double ls = A->last_snap_ms, ld = A->last_disk_ms;
    pthread_mutex_unlock(&A->mu);
    snprintf(payload, payload_sz, "%zu %d %" PRIu64 " %d %.3f %.3f", A->pinned_cap, A->pinned_is_cu ? 1 : 0, jobs, busy ? 1 : 0, ls, ld);
    return 1;
}

static int rt_ackpt_dispatch_load(RtState *st, RtAsyncCkptState *A, int64_t vid, char **toks, int ntoks,
                                  char *payload, size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    if (vid == 15) { /* CKPT_LOAD_OPEN */
        if (ntoks != 4) return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_PARSE", "CKPT_LOAD_OPEN expects <path>");
        int lid = -1;
        for (int i = 0; i < RT_CKPT_MAX_OPEN; ++i) if (!A->readers[i].in_use) { lid = i; break; }
        if (lid < 0) return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_OOM", "CKPT_LOAD_OPEN: too many open shards");
        RtPathRef pref; const char *pcode = NULL, *pmsg = NULL;
        if (!rt_pg_resolve(st, toks[3], false, &pref, &pcode, &pmsg))
            return rt_ackpt_fail(errcode, errbuf, errsz, pcode ? pcode : "ERR_INVALID_ARG", pmsg ? pmsg : RT_PG_MSG_POLICY);
        int fd = rt_pg_open_read(&pref); rt_pg_release(&pref);
        if (fd < 0) return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_IO", RT_PG_MSG_OPEN);
        struct stat sb; RtCkptHeader hdr; uint64_t data_off = 0;
        if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode) || sb.st_size < (off_t)sizeof(hdr)) {
            close(fd); return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_IO", "CKPT_LOAD_OPEN: not a valid checkpoint regular file");
        }
        int64_t hrc = rt_ackpt_pread_all(fd, (uint8_t *)&hdr, sizeof(hdr), 0)
                          ? ckpt_as_validate_header((const uint8_t *)&hdr, (int64_t)sizeof(hdr), (int64_t)sb.st_size, (uint8_t *)&data_off, 8)
                          : -1;
        if (hrc != 0) {
            close(fd);
            return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                                 hrc == -2 ? "CKPT_LOAD_OPEN: checkpoint file size mismatch or truncated" : "CKPT_LOAD_OPEN: bad checkpoint header");
        }
        size_t desc_bytes = (size_t)hdr.n_tensors * sizeof(RtCkptTensorDesc);
        RtCkptTensorDesc *descs = hdr.n_tensors ? (RtCkptTensorDesc *)malloc(desc_bytes) : NULL;
        RtCkptIndex *ht = (RtCkptIndex *)calloc(1, sizeof(*ht));
        if ((hdr.n_tensors && !descs) || !ht) { free(descs); free(ht); close(fd); return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_OOM", "CKPT_LOAD_OPEN: OOM"); }
        ht->salt = hdr.payload_hash ^ (uint64_t)(uintptr_t)ht ^ hdr.step ^ (uint64_t)sb.st_ino;
        if (hdr.n_tensors && !rt_ackpt_pread_all(fd, (uint8_t *)descs, desc_bytes, (off_t)sizeof(hdr))) {
            free(descs); free(ht); close(fd); return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_IO", "CKPT_LOAD_OPEN: failed reading tensor descriptors");
        }
        uint8_t z = 0;
        int64_t drc = ckpt_as_validate_and_index_descs(descs ? (const uint8_t *)descs : &z, (int64_t)desc_bytes,
                                                       (uint8_t *)ht, (int64_t)sizeof(*ht),
                                                       (int64_t)hdr.n_tensors, (int64_t)hdr.total_data_bytes);
        if (drc != 0) {
            if (drc <= -300000) rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_LOAD_OPEN: duplicate tensor name '%s'", descs[-drc - 300000].name);
            else if (drc <= -200000) rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_LOAD_OPEN: corrupt descriptor at index %u", (unsigned)(-drc - 200000));
            else rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_LOAD_OPEN: unterminated tensor name at index %u", (unsigned)(-drc - 100000));
            free(descs); free(ht); close(fd); return -1;
        }
        A->readers[lid] = (RtCkptOpenShard){ .in_use = true, .verified = false, .fd = fd, .hdr = hdr, .descs = descs,
            .data_file_offset = data_off, .hash_tab = ht };
        snprintf(payload, payload_sz, "%d %" PRIu64 " %u %u %u %" PRIu64, lid, hdr.step, hdr.rank, hdr.world_size, hdr.n_tensors, hdr.total_data_bytes);
        return 1;
    }
    if (vid == 16) { /* CKPT_LOAD_VERIFY */
        int lid = -1;
        if (ntoks != 4 || !rt_parse_int(toks[3], &lid) || lid < 0 || lid >= RT_CKPT_MAX_OPEN || !A->readers[lid].in_use)
            return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_LOAD_VERIFY: invalid shard id");
        if (!rt_ackpt_verify_reader(&A->readers[lid], errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "verified %" PRIu64, A->readers[lid].hdr.total_data_bytes); return 1;
    }
    if (vid == 17) { /* CKPT_LOAD_SLICE */
        int lid = -1; uint64_t dst_h = 0, doff = 0, soff = 0, cnt = 0;
        if (ntoks < 6 || ntoks > 9 || !rt_parse_int(toks[3], &lid) || lid < 0 || lid >= RT_CKPT_MAX_OPEN ||
            !A->readers[lid].in_use || !rt_parse_u64(toks[5], &dst_h) ||
            (ntoks >= 7 && !rt_parse_u64(toks[6], &doff)) || (ntoks >= 8 && !rt_parse_u64(toks[7], &soff)) ||
            (ntoks >= 9 && !rt_parse_u64(toks[8], &cnt)))
            return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_PARSE", "CKPT_LOAD_SLICE expects <lid> <name> <dst_h> [dst_eoff] [src_eoff] [ecount]");
        return rt_ackpt_load_slice_one(st, A, &A->readers[lid], toks[4], dst_h, doff, soff, cnt, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (vid == 18) { /* CKPT_LOAD_SLICE_MANY */
        int lid = -1, n = 0;
        if (ntoks < 5 || !rt_parse_int(toks[3], &lid) || lid < 0 || lid >= RT_CKPT_MAX_OPEN ||
            !A->readers[lid].in_use || !rt_parse_int(toks[4], &n) || n < 1 || n > 48 || ntoks != 5 + 5 * n)
            return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_PARSE", "CKPT_LOAD_SLICE_MANY expects <lid> <n 1..48> (<name> <dst_h> <doff> <soff> <cnt>)...");
        for (int i = 0; i < n; ++i) {
            uint64_t dst_h = 0, doff = 0, soff = 0, cnt = 0;
            if (!rt_parse_u64(toks[5 + 5 * i + 1], &dst_h) || !rt_parse_u64(toks[5 + 5 * i + 2], &doff) ||
                !rt_parse_u64(toks[5 + 5 * i + 3], &soff) || !rt_parse_u64(toks[5 + 5 * i + 4], &cnt))
                return rt_dist_errf(errcode, errbuf, errsz, "ERR_PARSE", "CKPT_LOAD_SLICE_MANY: invalid numeric arg at item %d", i) ? 1 : -1;
            if (!rt_ackpt_load_slice_one(st, A, &A->readers[lid], toks[5 + 5 * i], dst_h, doff, soff, cnt, errcode, errbuf, errsz)) return -1;
        }
        snprintf(payload, payload_sz, "%d", n); return 1;
    }
    int lid = -1;
    if (ntoks != 4 || !rt_parse_int(toks[3], &lid) || lid < 0 || lid >= RT_CKPT_MAX_OPEN || !A->readers[lid].in_use)
        return rt_ackpt_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_LOAD_CLOSE: invalid shard id");
    rt_ackpt_close_reader(&A->readers[lid]); return 1;
}

RT_NOINLINE static int rt_cuda_async_ckpt_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                                       char *payload, size_t payload_sz,
                                                       char *errcode, char *errbuf, size_t errsz) {
    int64_t vid = ckpt_as_verb_id((const uint8_t *)verb, (int64_t)strlen(verb));
    if (vid <= 0) return 0;
    payload[0] = '\0';
    if (st->poisoned) return rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "%s refused: session is poisoned", verb) ? 1 : -1;
    if (st->is_cuda && st->cu.is_capturing) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "%s is not allowed during CUDA Graph capture", verb) ? 1 : -1;
    if (vid <= 5) return rt_ackpt_dispatch_dist(st, vid, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz);
    RtAsyncCkptState *A = rt_ackpt_ensure_init(st, errcode, errbuf, errsz);
    if (!A) return -1;
    if (vid <= 14) return rt_ackpt_dispatch_save(st, A, vid, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz);
    return rt_ackpt_dispatch_load(st, A, vid, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz);
}

#endif /* ALIEN_ML_RT_CUDA_ASYNC_CKPT_H */
