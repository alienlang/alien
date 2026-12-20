#ifndef ALIEN_ML_RT_CUDA_ASYNC_CKPT_H
#define ALIEN_ML_RT_CUDA_ASYNC_CKPT_H

/* -------------------------------------------------------------------------
 * Non-Blocking Async Sharded Checkpointing (DCP-style), Elastic Slice Load,
 * Bounded-Timeout Fault Watchdog, and Batched NCCL Hot-Recovery Engine.
 *
 * Design:
 *   1. Dedicated non-blocking CUDA D2H copy stream + pre-allocated pinned
 *      host staging buffer + detached background POSIX writer thread
 *      (write + fsync + atomic renameat) confined by rt_path_guard.h.
 *   2. Binary self-verifying shard format ("ACPT0001"):
 *      - 64-byte header (magic, version, n_tensors, total_data_bytes, step,
 *        rank, world_size, flags, 64-bit FNV/mix payload hash)
 *      - n_tensors x 128-byte descriptors (name, dtype, global_numel,
 *        shard_offset, shard_numel, data_offset, nbytes)
 *      - Contiguous raw tensor payload bytes
 *   3. Arbitrary world-size elastic slice loader (CKPT_LOAD_OPEN / SLICE /
 *      SLICE_MANY / VERIFY / INFO / CLOSE) supporting exact W_old <-> W_new
 *      FSDP2 resharding with zero host float conversion.
 *   4. Bounded-timeout fault watchdog & epoch teardown (DIST_SET_TIMEOUT,
 *      DIST_WATCHDOG_CHECK, DIST_ABORT_EPOCH), batched NCCL hot-broadcast
 *      (NCCL_BCAST_BATCH), and optimizer round reset (OPTIM_STATE_RESET_ROUND).
 *
 * Zero PTX kernels (0 spills, 0 stack frames). All RPC args validated with
 * __builtin_mul_overflow / __builtin_add_overflow and rt_path_guard.h.
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include "rt_path_guard.h"

#define RT_CKPT_MAGIC "ACPT0001"
#define RT_CKPT_VERSION 1u
#define RT_CKPT_MAX_NAME 63u
#define RT_CKPT_MAX_TENSORS 16384u
#define RT_CKPT_MAX_OPEN 32
#define RT_CKPT_MAX_HISTORY 32
#define RT_CKPT_HASH_CAP 32768u
#define RT_CKPT_BOUNCE_BYTES ((size_t)64 * 1024 * 1024)
#define RT_CKPT_MAX_PINNED_BYTES (16ULL * 1024ULL * 1024ULL * 1024ULL)
#define RT_CKPT_MAX_STAGE_BYTES (32ULL * 1024ULL * 1024ULL * 1024ULL)
#define RT_CKPT_WRITE_CHUNK ((size_t)32 * 1024 * 1024)
#define RT_CKPT_MAX_BATCH_BCAST 240

typedef struct {
    char magic[8];
    uint32_t version;
    uint32_t n_tensors;
    uint64_t total_data_bytes;
    uint64_t step;
    uint32_t rank;
    uint32_t world_size;
    uint32_t flags;
    uint32_t reserved;
    uint64_t payload_hash;
    uint64_t pad0;
} RtCkptHeader;

_Static_assert(sizeof(RtCkptHeader) == 64, "RtCkptHeader size must be 64");

typedef struct {
    char name[64];
    uint32_t dtype;
    uint32_t reserved;
    uint64_t global_numel;
    uint64_t shard_offset;
    uint64_t shard_numel;
    uint64_t data_offset;
    uint64_t nbytes;
    uint64_t pad0;
    uint64_t pad1;
} RtCkptTensorDesc;

_Static_assert(sizeof(RtCkptTensorDesc) == 128, "RtCkptTensorDesc size must be 128");

typedef enum {
    RT_CKPT_ST_NONE = 0,
    RT_CKPT_ST_STAGING = 1,
    RT_CKPT_ST_WRITING = 2,
    RT_CKPT_ST_DONE = 3,
    RT_CKPT_ST_ERROR = 4
} RtCkptJobState;

typedef struct {
    uint64_t handle;
    RtCkptTensorDesc desc;
} RtCkptStageItem;

typedef struct {
    uint64_t job_id;
    RtCkptJobState state;
    uint64_t total_bytes;
    uint64_t bytes_written;
    double snap_ms;
    double disk_ms;
    char err_msg[192];
    bool in_session;
    const RtState *sess_owner;
    char sess_leaf[NAME_MAX + 1];
    bool sess_registered;
} RtCkptJobRecord;

typedef struct {
    bool active;
    uint64_t job_id;
    uint64_t step;
    uint32_t rank;
    uint32_t world_size;
    bool sync_mode;
    bool do_fsync;
    bool sess_reserved;
    RtPathRef pref;
    RtCkptStageItem *items;
    uint32_t n_items;
    uint32_t cap_items;
    uint64_t total_data_bytes;
    /* Open-addressed duplicate-name hash table (stores 1-based item index). */
    uint32_t *hash_tab;
    uint32_t hash_cap;
} RtCkptStaging;

typedef struct {
    bool in_use;
    int fd;
    RtCkptHeader hdr;
    RtCkptTensorDesc *descs;
    uint64_t data_file_offset;
    uint32_t *hash_tab;
    uint32_t hash_cap;
} RtCkptOpenShard;

typedef struct {
    bool initialized;
    bool cuda_ready;
    CUstream copy_stream;
    CUevent ev_compute;
    CUevent ev_d2h;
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
    pthread_cond_t cv_work;
    pthread_cond_t cv_done;
    bool mu_init;
    bool thread_started;
    bool thread_stop;
    bool writer_busy;
    bool has_work;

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
    /* Reachability anchors for active writer buffers (cleared after free; never freed by fork child). */
    RtCkptTensorDesc *inflight_descs;
    uint8_t *inflight_data;

    /* Recent job status ring (protected by mu) */
    RtCkptJobRecord hist[RT_CKPT_MAX_HISTORY];
    uint64_t total_jobs;
    double last_snap_ms;
    double last_disk_ms;

    /* Open read-only shard readers (main thread only) */
    RtCkptOpenShard readers[RT_CKPT_MAX_OPEN];

    /* Background writer thread handle (per session) */
    pthread_t writer_tid;
} RtAsyncCkptState;

/* Process-wide unique temp-file counter so concurrent sessions sharing a directory never collide. */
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
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec * 1e-6;
}

static uint64_t rt_ackpt_fnv1a_str(const char *s) {
    uint64_t h = 14695981039346656037ULL;
    for (const unsigned char *p = (const unsigned char *)s; *p; ++p) {
        h ^= (uint64_t)(*p);
        h *= 1099511628211ULL;
    }
    return h;
}

/* Fast 64-bit word-at-a-time payload checksum (~15 ms/GB). */
static uint64_t rt_ackpt_hash_update(uint64_t h, const void *buf, size_t n) {
    const uint8_t *p = (const uint8_t *)buf;
    size_t i = 0;
    while (i + 8u <= n) {
        uint64_t w = 0;
        memcpy(&w, p + i, 8u);
        h ^= w;
        h *= 0x9e3779b185ebca87ULL;
        h ^= (h >> 33);
        i += 8u;
    }
    while (i < n) {
        h ^= (uint64_t)p[i++];
        h *= 1099511628211ULL;
    }
    return h;
}

static RtCkptJobRecord *rt_ackpt_find_rec_locked(RtAsyncCkptState *A, uint64_t job_id) {
    for (int i = 0; i < RT_CKPT_MAX_HISTORY; ++i) {
        if (A->hist[i].job_id == job_id && A->hist[i].state != RT_CKPT_ST_NONE) {
            return &A->hist[i];
        }
    }
    return NULL;
}

static RtCkptJobRecord *rt_ackpt_alloc_rec_locked(RtAsyncCkptState *A, uint64_t job_id) {
    RtCkptJobRecord *r = &A->hist[job_id % RT_CKPT_MAX_HISTORY];
    memset(r, 0, sizeof(*r));
    r->job_id = job_id;
    return r;
}

/* Idempotent fallback registration for completed session-local checkpoint files under g_rt_pg_sess_mu.
 * Uses only live_st's dir_fd (never dereferencing a potentially stale rec->sess_owner pointer). */
static void rt_ackpt_register_sess_locked(const RtState *live_st, RtCkptJobRecord *rec) {
    if (!rec || !rec->in_session || rec->sess_registered || rec->state != RT_CKPT_ST_DONE) return;
    pthread_mutex_lock(&g_rt_pg_sess_mu);
    bool ok = rt_pg_register_session_locked(rec->sess_owner, rec->sess_leaf);
    pthread_mutex_unlock(&g_rt_pg_sess_mu);
    if (ok) {
        rec->sess_registered = true;
    } else {
        if (live_st && live_st == rec->sess_owner && live_st->dir_fd >= 0 && rec->sess_leaf[0] != '\0') {
            (void)unlinkat(live_st->dir_fd, rec->sess_leaf, 0);
        }
        rec->state = RT_CKPT_ST_ERROR;
        snprintf(rec->err_msg, sizeof(rec->err_msg), "failed to register session directory checkpoint");
    }
}

static void rt_ackpt_free_staging(RtCkptStaging *sg) {
    if (sg->sess_reserved && sg->pref.in_session) {
        rt_pg_release_session_reservation(sg->pref.owner, sg->pref.leaf);
        sg->sess_reserved = false;
    }
    rt_pg_release(&sg->pref);
    free(sg->items);
    free(sg->hash_tab);
    memset(sg, 0, sizeof(*sg));
    sg->pref.dirfd = -1;
}

static bool rt_ackpt_write_all_fd(pthread_mutex_t *mu, int fd, const uint8_t *buf, size_t n, uint64_t *written_out) {
    size_t off = 0;
    while (off < n) {
        size_t chunk = n - off;
        if (chunk > RT_CKPT_WRITE_CHUNK) chunk = RT_CKPT_WRITE_CHUNK;
        ssize_t w = write(fd, buf + off, chunk);
        if (w < 0) {
            if (errno == EINTR) continue;
            return false;
        }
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
                                        const uint8_t *data, uint64_t data_bytes,
                                        bool do_fsync, unsigned long long tag,
                                        uint64_t *progress_ptr, char *errbuf, size_t errsz) {
    char tmp[NAME_MAX + 1];
    int fd = rt_pg_create_tmp(ref, tag, tmp, sizeof(tmp));
    if (fd < 0) {
        snprintf(errbuf, errsz, "failed to create checkpoint temp file");
        return false;
    }

    RtCkptHeader h = *hdr;
    h.payload_hash = rt_ackpt_hash_update(14695981039346656037ULL, data, (size_t)data_bytes);

    bool ok = rt_ackpt_write_all_fd(mu, fd, (const uint8_t *)&h, sizeof(h), progress_ptr);
    if (ok && n_descs > 0) {
        ok = rt_ackpt_write_all_fd(mu, fd, (const uint8_t *)descs, (size_t)n_descs * sizeof(RtCkptTensorDesc), progress_ptr);
    }
    if (ok && data_bytes > 0) {
        ok = rt_ackpt_write_all_fd(mu, fd, data, (size_t)data_bytes, progress_ptr);
    }
    if (ok && do_fsync) {
        if (fsync(fd) != 0) ok = false;
    }
    if (close(fd) != 0) ok = false;

    if (!ok) {
        (void)unlinkat(ref->dirfd, tmp, 0);
        snprintf(errbuf, errsz, "checkpoint write or fsync failed");
        return false;
    }

    if (!ref->unsafe) {
        struct stat sb;
        if (fstatat(ref->dirfd, ref->leaf, &sb, AT_SYMLINK_NOFOLLOW) == 0) {
            if (!S_ISREG(sb.st_mode) || sb.st_uid != geteuid()) {
                (void)unlinkat(ref->dirfd, tmp, 0);
                snprintf(errbuf, errsz, "%s", RT_PG_MSG_REPLACE);
                return false;
            }
        } else if (errno != ENOENT) {
            (void)unlinkat(ref->dirfd, tmp, 0);
            snprintf(errbuf, errsz, "%s", RT_PG_MSG_WALK);
            return false;
        }
    }
    if (renameat(ref->dirfd, tmp, ref->dirfd, ref->leaf) != 0) {
        (void)unlinkat(ref->dirfd, tmp, 0);
        snprintf(errbuf, errsz, "%s", RT_PG_MSG_REPLACE);
        return false;
    }
    return true;
}

static void *rt_ackpt_writer_main(void *arg) {
    RtAsyncCkptState *A = (RtAsyncCkptState *)arg;
    pthread_mutex_lock(&A->mu);
    for (;;) {
        while (!A->has_work && !A->thread_stop) {
            pthread_cond_wait(&A->cv_work, &A->mu);
        }
        if (A->thread_stop && !A->has_work) break;

        uint64_t jid = A->w_job_id;
        RtPathRef pref = A->w_pref;
        A->w_pref.dirfd = -1;
        bool sess_reserved = A->w_sess_reserved;
        A->w_sess_reserved = false;
        RtCkptHeader hdr = A->w_hdr;
        RtCkptTensorDesc *descs = A->w_descs;
        uint32_t n_descs = A->w_n_descs;
        uint8_t *data = A->w_data;
        bool data_owned = A->w_data_owned;
        uint64_t data_bytes = A->w_data_bytes;
        bool do_fsync = A->w_do_fsync;
        unsigned long long tag = atomic_fetch_add_explicit(&g_ackpt_tmp_seq, 1ULL, memory_order_relaxed) + 1ULL;
        A->inflight_descs = descs;
        A->inflight_data = data_owned ? data : NULL;
        A->w_descs = NULL;
        A->w_n_descs = 0;
        A->w_data = NULL;
        A->w_data_owned = false;
        A->w_data_bytes = 0;
        A->has_work = false;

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
            if (rt_pg_commit_session_reservation(pref.owner, pref.leaf, sess_reserved)) {
                sess_registered = true;
            } else {
                (void)unlinkat(pref.dirfd, pref.leaf, 0);
                ok = false;
                snprintf(werr, sizeof(werr), "failed to register session directory checkpoint");
            }
        } else if (!ok && sess_reserved && pref.in_session) {
            rt_pg_release_session_reservation(pref.owner, pref.leaf);
        }

        rt_pg_release(&pref);
        free(descs);
        if (data_owned) free(data);

        pthread_mutex_lock(&A->mu);
        rec = rt_ackpt_find_rec_locked(A, jid);
        if (rec) {
            rec->disk_ms = disk_ms;
            if (ok) {
                rec->state = RT_CKPT_ST_DONE;
                rec->bytes_written = rec->total_bytes;
                if (sess_registered) rec->sess_registered = true;
            } else {
                rec->state = RT_CKPT_ST_ERROR;
                snprintf(rec->err_msg, sizeof(rec->err_msg), "%s", werr);
            }
        }
        A->last_disk_ms = disk_ms;
        A->inflight_descs = NULL;
        A->inflight_data = NULL;
        A->w_descs = NULL;
        A->w_data = NULL;
        A->w_data_owned = false;
        A->writer_busy = false;
        pthread_cond_broadcast(&A->cv_done);
    }
    pthread_mutex_unlock(&A->mu);
    return NULL;
}

static RtAsyncCkptState *rt_ackpt_ensure_init(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtAsyncCkptState *A = rt_ackpt_state(st, true);
    if (!A) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "failed to allocate async ckpt state");
        return NULL;
    }
    if (!A->mu_init) {
        if (pthread_mutex_init(&A->mu, NULL) != 0 ||
            pthread_cond_init(&A->cv_work, NULL) != 0 ||
            pthread_cond_init(&A->cv_done, NULL) != 0) {
            strcpy(errcode, "ERR_INTERNAL");
            snprintf(errbuf, errsz, "failed to initialize async ckpt synchronization");
            return NULL;
        }
        A->mu_init = true;
    }
    if (st->is_cuda && st->cu.loaded && !A->cuda_ready) {
        if (st->cu.dl_handle) {
            void *s1 = dlsym(st->cu.dl_handle, "cuMemHostAlloc");
            void *s2 = dlsym(st->cu.dl_handle, "cuMemFreeHost");
            if (s1) memcpy(&A->cuMemHostAlloc, &s1, sizeof(s1));
            if (s2) memcpy(&A->cuMemFreeHost, &s2, sizeof(s2));
        }
        if (st->cu.cuStreamCreate &&
            st->cu.cuStreamCreate(&A->copy_stream, 1u /* CU_STREAM_NON_BLOCKING */) != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "failed to create async checkpoint copy stream");
            return NULL;
        }
        if (st->cu.cuEventCreate &&
            (st->cu.cuEventCreate(&A->ev_compute, 2u /* DISABLE_TIMING */) != CUDA_SUCCESS ||
             st->cu.cuEventCreate(&A->ev_d2h, 2u /* DISABLE_TIMING */) != CUDA_SUCCESS)) {
            if (A->ev_compute && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(A->ev_compute);
            if (A->ev_d2h && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(A->ev_d2h);
            if (A->copy_stream && st->cu.cuStreamDestroy_v2) (void)st->cu.cuStreamDestroy_v2(A->copy_stream);
            A->ev_compute = NULL;
            A->ev_d2h = NULL;
            A->copy_stream = NULL;
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "failed to create async checkpoint events");
            return NULL;
        }
        A->cuda_ready = true;
    }
    A->initialized = true;
    return A;
}

/* Wait for any active background write to finish so staging buffer can be safely reused/freed. */
static void rt_ackpt_wait_writer_idle(const RtState *live_st, RtAsyncCkptState *A) {
    if (!A || !A->mu_init) return;
    pthread_mutex_lock(&A->mu);
    while (A->writer_busy) {
        pthread_cond_wait(&A->cv_done, &A->mu);
    }
    for (int i = 0; i < RT_CKPT_MAX_HISTORY; ++i) {
        rt_ackpt_register_sess_locked(live_st, &A->hist[i]);
    }
    pthread_mutex_unlock(&A->mu);
}

static bool rt_ackpt_alloc_pinned(RtState *st, RtAsyncCkptState *A, size_t bytes, char *errcode, char *errbuf, size_t errsz) {
    if (bytes > RT_CKPT_MAX_PINNED_BYTES) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "CKPT_ASYNC_INIT pinned_bytes exceeds limit");
        return false;
    }
    rt_ackpt_wait_writer_idle(st, A);
    if (A->pinned_buf) {
        if (A->pinned_is_cu && A->cuMemFreeHost) (void)A->cuMemFreeHost(A->pinned_buf);
        else free(A->pinned_buf);
        A->pinned_buf = NULL;
        A->pinned_cap = 0;
        A->pinned_is_cu = false;
    }
    if (bytes == 0) return true;
    void *p = NULL;
    bool is_cu = false;
    if (st->is_cuda && st->cu.loaded && !st->cu.is_mock && A->cuMemHostAlloc && A->cuMemFreeHost) {
        if (A->cuMemHostAlloc(&p, bytes, 0u) == CUDA_SUCCESS && p) {
            is_cu = true;
        }
    }
    if (!p) {
        p = malloc(bytes);
        if (!p) {
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "CKPT_ASYNC_INIT host allocation failed (%zu bytes)", bytes);
            return false;
        }
    }
    A->pinned_buf = (uint8_t *)p;
    A->pinned_cap = bytes;
    A->pinned_is_cu = is_cu;
    return true;
}

static bool rt_ackpt_ensure_bounce(RtState *st, RtAsyncCkptState *A, char *errcode, char *errbuf, size_t errsz) {
    for (int i = 0; i < 2; ++i) {
        if (A->bounce[i]) continue;
        void *p = NULL;
        bool is_cu = false;
        if (st->is_cuda && st->cu.loaded && !st->cu.is_mock && A->cuMemHostAlloc && A->cuMemFreeHost) {
            if (A->cuMemHostAlloc(&p, RT_CKPT_BOUNCE_BYTES, 0u) == CUDA_SUCCESS && p) is_cu = true;
        }
        if (!p) p = malloc(RT_CKPT_BOUNCE_BYTES);
        if (!p) {
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "failed to allocate bounce buffer");
            return false;
        }
        A->bounce[i] = (uint8_t *)p;
        A->bounce_is_cu[i] = is_cu;
    }
    return true;
}

static void rt_ackpt_close_reader(RtCkptOpenShard *rd) {
    if (!rd->in_use) return;
    if (rd->fd >= 0) close(rd->fd);
    free(rd->descs);
    free(rd->hash_tab);
    memset(rd, 0, sizeof(*rd));
    rd->fd = -1;
}

static bool rt_ackpt_start_writer_thread(RtAsyncCkptState *A, char *errcode, char *errbuf, size_t errsz) {
    if (A->thread_started) return true;
    A->thread_stop = false;
    if (pthread_create(&A->writer_tid, NULL, rt_ackpt_writer_main, A) != 0) {
        strcpy(errcode, "ERR_INTERNAL");
        snprintf(errbuf, errsz, "failed to spawn async checkpoint writer thread");
        return false;
    }
    A->thread_started = true;
    return true;
}

/* Called during rt_cleanup_all BEFORE rt_safetensors_teardown and rt_cuda_shutdown. */
static void rt_async_ckpt_shutdown(RtState *st) {
    RtAsyncCkptState *A = st ? (RtAsyncCkptState *)st->ackpt_state : NULL;
    if (!A) return;
    if (A->mu_init) {
        pthread_mutex_lock(&A->mu);
        while (A->writer_busy) {
            pthread_cond_wait(&A->cv_done, &A->mu);
        }
        for (int i = 0; i < RT_CKPT_MAX_HISTORY; ++i) {
            rt_ackpt_register_sess_locked(st, &A->hist[i]);
            if (A->hist[i].sess_owner == st) {
                A->hist[i].sess_owner = NULL;
                A->hist[i].in_session = false;
            }
        }
        A->thread_stop = true;
        pthread_cond_broadcast(&A->cv_work);
        pthread_mutex_unlock(&A->mu);
        if (A->thread_started) {
            (void)pthread_join(A->writer_tid, NULL);
            A->thread_started = false;
        }
    }
    rt_ackpt_free_staging(&A->staging);
    for (int i = 0; i < RT_CKPT_MAX_OPEN; ++i) rt_ackpt_close_reader(&A->readers[i]);
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool cu_ok = st && st->is_cuda && st->cu.loaded && !st->poisoned && !cap_blocked;
    if (A->pinned_buf) {
        if (A->pinned_is_cu) {
            if (cu_ok && A->cuMemFreeHost) (void)A->cuMemFreeHost(A->pinned_buf);
            else if (cap_blocked) (void)rt_cublas_defer_stuck_handle(A->pinned_buf);
        } else {
            free(A->pinned_buf);
        }
        A->pinned_buf = NULL;
        A->pinned_cap = 0;
    }
    for (int i = 0; i < 2; ++i) {
        if (A->bounce[i]) {
            if (A->bounce_is_cu[i]) {
                if (cu_ok && A->cuMemFreeHost) (void)A->cuMemFreeHost(A->bounce[i]);
                else if (cap_blocked) (void)rt_cublas_defer_stuck_handle(A->bounce[i]);
            } else {
                free(A->bounce[i]);
            }
            A->bounce[i] = NULL;
        }
    }
    if (A->cuda_ready && cu_ok) {
        if (A->ev_compute && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(A->ev_compute);
        if (A->ev_d2h && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(A->ev_d2h);
        if (A->copy_stream && st->cu.cuStreamDestroy_v2) (void)st->cu.cuStreamDestroy_v2(A->copy_stream);
    }
    A->ev_compute = NULL;
    A->ev_d2h = NULL;
    A->copy_stream = NULL;
    A->cuda_ready = false;
    if (A->mu_init) {
        pthread_cond_destroy(&A->cv_done);
        pthread_cond_destroy(&A->cv_work);
        pthread_mutex_destroy(&A->mu);
        A->mu_init = false;
    }
    free(A);
    st->ackpt_state = NULL;
}

/* Fork child inspection: returns true if st's async ckpt writer was busy or its mutex was locked. */
static inline bool rt_async_ckpt_fork_check_busy(RtState *st, const pthread_mutex_t *fresh) {
    RtAsyncCkptState *A = st ? (RtAsyncCkptState *)st->ackpt_state : NULL;
    if (!A || !A->mu_init) return false;
    if (pthread_mutex_trylock(&A->mu) == 0) {
        bool busy = A->writer_busy;
        pthread_mutex_unlock(&A->mu);
        return busy;
    }
    memcpy(&A->mu, fresh, sizeof(*fresh));
    return true;
}

/* Drops inherited async checkpoint state for an abandoned session in a fork() child without touching
 * parent threads, CUDA driver APIs, or parent-owned files on disk. */
static inline void rt_async_ckpt_fork_drop(RtState *st) {
    RtAsyncCkptState *A = st ? (RtAsyncCkptState *)st->ackpt_state : NULL;
    if (!A) return;
    if (A->staging.pref.dirfd >= 0) close(A->staging.pref.dirfd);
    free(A->staging.items);
    free(A->staging.hash_tab);
    if (A->w_pref.dirfd >= 0) close(A->w_pref.dirfd);
    free(A->w_descs);
    if (A->w_data_owned) free(A->w_data);
    for (int i = 0; i < RT_CKPT_MAX_OPEN; ++i) {
        if (A->readers[i].in_use) {
            if (A->readers[i].fd >= 0) close(A->readers[i].fd);
            free(A->readers[i].descs);
            free(A->readers[i].hash_tab);
        }
    }
    if (A->pinned_buf && !A->pinned_is_cu) free(A->pinned_buf);
    for (int i = 0; i < 2; ++i) {
        if (A->bounce[i] && !A->bounce_is_cu[i]) free(A->bounce[i]);
    }
    free(A);
    st->ackpt_state = NULL;
}

/* Helper: reset optimizer round bookkeeping if handle is a registered optim state. */
static void rt_ackpt_reset_optim_reg(RtState *st, uint64_t handle) {
    if (!st || !st->cu.optim_ctx) return;
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    for (int i = 0; i < RT_OPTIM_MAX_STATES; ++i) {
        if (cx->states[i].h == handle) {
            cx->states[i].norm_pending = false;
            cx->states[i].adv_round = cx->states[i].norm_round;
            return;
        }
    }
}

static bool rt_ackpt_stage_add_one(RtState *st, RtCkptStaging *sg, const char *name,
                                   uint64_t handle, uint64_t global_numel, uint64_t shard_offset,
                                   char *errcode, char *errbuf, size_t errsz) {
    size_t nlen = strlen(name);
    if (nlen == 0 || nlen > RT_CKPT_MAX_NAME) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "CKPT_ASYNC_ADD: tensor name must be 1..63 bytes");
        return false;
    }
    if (sg->n_items >= RT_CKPT_MAX_TENSORS) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "CKPT_ASYNC_ADD: tensor limit exceeded");
        return false;
    }
    RtSlot *slot = rt_lookup_handle(st, handle);
    if (!slot || slot->numel < 0 || slot->is_mmap || slot->is_kv_pool) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "CKPT_ASYNC_ADD: invalid, mmap, or kv_pool tensor handle");
        return false;
    }
    uint64_t s_numel = (uint64_t)slot->numel;
    if (global_numel == 0) global_numel = s_numel;
    uint64_t end_off = 0;
    if (__builtin_add_overflow(shard_offset, s_numel, &end_off) || end_off > global_numel) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "CKPT_ASYNC_ADD: shard_offset + shard_numel exceeds global_numel");
        return false;
    }
    size_t esize = rt_dtype_size(slot->dtype);
    uint64_t nbytes = 0;
    if (esize == 0 || __builtin_mul_overflow(s_numel, (uint64_t)esize, &nbytes) || nbytes != (uint64_t)slot->nbytes) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "CKPT_ASYNC_ADD: slot byte-size overflow or mismatch");
        return false;
    }
    uint64_t new_total = 0;
    if (__builtin_add_overflow(sg->total_data_bytes, nbytes, &new_total) || new_total > RT_CKPT_MAX_STAGE_BYTES) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "CKPT_ASYNC_ADD: checkpoint byte size exceeds limit");
        return false;
    }

    /* Duplicate-name check via O(1) open-addressed table. */
    uint32_t mask = sg->hash_cap - 1u;
    uint32_t idx = (uint32_t)(rt_ackpt_fnv1a_str(name) & mask);
    while (sg->hash_tab[idx] != 0u) {
        const RtCkptStageItem *ex = &sg->items[sg->hash_tab[idx] - 1u];
        if (strcmp(ex->desc.name, name) == 0) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "CKPT_ASYNC_ADD: duplicate tensor name '%s'", name);
            return false;
        }
        idx = (idx + 1u) & mask;
    }

    if (sg->n_items == sg->cap_items) {
        uint32_t ncap = sg->cap_items ? sg->cap_items * 2u : 256u;
        if (ncap > RT_CKPT_MAX_TENSORS) ncap = RT_CKPT_MAX_TENSORS;
        size_t alloc_sz = 0;
        if (__builtin_mul_overflow((size_t)ncap, sizeof(RtCkptStageItem), &alloc_sz)) {
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "CKPT_ASYNC_ADD: items array overflow");
            return false;
        }
        RtCkptStageItem *ni = (RtCkptStageItem *)realloc(sg->items, alloc_sz);
        if (!ni) {
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "CKPT_ASYNC_ADD: out of memory");
            return false;
        }
        sg->items = ni;
        sg->cap_items = ncap;
    }

    RtCkptStageItem *it = &sg->items[sg->n_items];
    memset(it, 0, sizeof(*it));
    it->handle = handle;
    memcpy(it->desc.name, name, nlen + 1u);
    it->desc.dtype = (uint32_t)slot->dtype;
    it->desc.global_numel = global_numel;
    it->desc.shard_offset = shard_offset;
    it->desc.shard_numel = s_numel;
    it->desc.data_offset = sg->total_data_bytes;
    it->desc.nbytes = nbytes;
    sg->total_data_bytes = new_total;
    sg->n_items++;
    sg->hash_tab[idx] = sg->n_items;
    return true;
}

static bool rt_ackpt_snapshot_to_host(RtState *st, RtAsyncCkptState *A, const RtCkptStaging *sg, uint8_t **out_buf, bool *out_owned,
                                      char *errcode, char *errbuf, size_t errsz) {
    uint64_t total = sg->total_data_bytes;
    bool direct_pinned = (total <= (uint64_t)A->pinned_cap && A->pinned_buf != NULL);
    uint8_t *dst = NULL;
    bool owned = false;

    if (total == 0) {
        *out_buf = NULL;
        *out_owned = false;
        return true;
    }

    if (direct_pinned) {
        dst = A->pinned_buf;
        owned = false;
    } else {
        if (total > (uint64_t)SIZE_MAX) {
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "CKPT_ASYNC_COMMIT: host staging size exceeds address space");
            return false;
        }
        dst = (uint8_t *)malloc((size_t)total);
        if (!dst) {
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "CKPT_ASYNC_COMMIT: host staging malloc failed (%" PRIu64 " bytes)", total);
            return false;
        }
        owned = true;
    }

    /* Order copy_stream after current compute stream via event (zero full-device sync). */
    bool use_async_cu = st->is_cuda && st->cu.loaded && !st->cu.is_mock &&
                        A->cuda_ready && A->copy_stream &&
                        st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuStreamWaitEvent &&
                        st->cu.cuEventRecord && st->cu.cuEventSynchronize;

    if (use_async_cu) {
        if (st->cu.cuEventRecord(A->ev_compute, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuStreamWaitEvent(A->copy_stream, A->ev_compute, 0u) != CUDA_SUCCESS) {
            if (owned) free(dst);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "CKPT_ASYNC_COMMIT: copy-stream event ordering failed");
            return false;
        }
    }

    if (direct_pinned && use_async_cu) {
        bool any_d2h = false;
        for (uint32_t i = 0; i < sg->n_items; ++i) {
            const RtCkptStageItem *it = &sg->items[i];
            RtSlot *slot = rt_lookup_handle(st, it->handle);
            if (!slot || (uint64_t)slot->nbytes != it->desc.nbytes) {
                if (any_d2h && st->cu.cuStreamSynchronize) (void)st->cu.cuStreamSynchronize(A->copy_stream);
                if (owned) free(dst);
                strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "CKPT_ASYNC_COMMIT: handle changed or freed before commit");
                return false;
            }
            if (it->desc.nbytes == 0) continue;
            if (slot->is_cuda) {
                CUresult r = st->cu.cuMemcpyDtoHAsync_v2(dst + it->desc.data_offset, slot->dev_ptr,
                                                         (size_t)it->desc.nbytes, A->copy_stream);
                if (r != CUDA_SUCCESS) {
                    if (any_d2h && st->cu.cuStreamSynchronize) (void)st->cu.cuStreamSynchronize(A->copy_stream);
                    if (owned) free(dst);
                    strcpy(errcode, "ERR_CUDA");
                    snprintf(errbuf, errsz, "CKPT_ASYNC_COMMIT: cuMemcpyDtoHAsync failed (%d)", (int)r);
                    return false;
                }
                any_d2h = true;
            } else {
                memcpy(dst + it->desc.data_offset, slot->host_ptr, (size_t)it->desc.nbytes);
            }
        }
        if (st->cu.cuEventRecord(A->ev_d2h, A->copy_stream) != CUDA_SUCCESS ||
            st->cu.cuEventSynchronize(A->ev_d2h) != CUDA_SUCCESS) {
            if (owned) free(dst);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "CKPT_ASYNC_COMMIT: D2H copy event sync failed");
            return false;
        }
    } else if (use_async_cu) {
        /* Streaming D2H through pinned bounce buffer into host staging (for >pinned_cap checkpoints). */
        if (!rt_ackpt_ensure_bounce(st, A, errcode, errbuf, errsz)) {
            if (owned) free(dst);
            return false;
        }
        for (uint32_t i = 0; i < sg->n_items; ++i) {
            const RtCkptStageItem *it = &sg->items[i];
            RtSlot *slot = rt_lookup_handle(st, it->handle);
            if (!slot || (uint64_t)slot->nbytes != it->desc.nbytes) {
                if (owned) free(dst);
                strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "CKPT_ASYNC_COMMIT: handle changed or freed before commit");
                return false;
            }
            if (it->desc.nbytes == 0) continue;
            if (!slot->is_cuda) {
                memcpy(dst + it->desc.data_offset, slot->host_ptr, (size_t)it->desc.nbytes);
                continue;
            }
            size_t off = 0;
            size_t rem = (size_t)it->desc.nbytes;
            while (rem > 0) {
                size_t chunk = rem > RT_CKPT_BOUNCE_BYTES ? RT_CKPT_BOUNCE_BYTES : rem;
                CUresult r = st->cu.cuMemcpyDtoHAsync_v2(A->bounce[0],
                                                         slot->dev_ptr + (CUdeviceptr)off,
                                                         chunk, A->copy_stream);
                if (r != CUDA_SUCCESS ||
                    st->cu.cuEventRecord(A->ev_d2h, A->copy_stream) != CUDA_SUCCESS ||
                    st->cu.cuEventSynchronize(A->ev_d2h) != CUDA_SUCCESS) {
                    if (owned) free(dst);
                    strcpy(errcode, "ERR_CUDA");
                    snprintf(errbuf, errsz, "CKPT_ASYNC_COMMIT: chunked D2H failed");
                    return false;
                }
                memcpy(dst + it->desc.data_offset + off, A->bounce[0], chunk);
                off += chunk;
                rem -= chunk;
            }
        }
    } else {
        /* Synchronous CUDA / mock / CPU fallback */
        if (st->is_cuda && rt_cuda_sync(st) != CUDA_SUCCESS) {
            if (owned) free(dst);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "CKPT_ASYNC_COMMIT: stream sync failed");
            return false;
        }
        for (uint32_t i = 0; i < sg->n_items; ++i) {
            const RtCkptStageItem *it = &sg->items[i];
            RtSlot *slot = rt_lookup_handle(st, it->handle);
            if (!slot || (uint64_t)slot->nbytes != it->desc.nbytes) {
                if (owned) free(dst);
                strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "CKPT_ASYNC_COMMIT: handle changed or freed before commit");
                return false;
            }
            if (it->desc.nbytes == 0) continue;
            if (slot->is_cuda) {
                if (rt_cu_dtoh(st, dst + it->desc.data_offset, slot->dev_ptr, (size_t)it->desc.nbytes) != CUDA_SUCCESS) {
                    if (owned) free(dst);
                    strcpy(errcode, "ERR_CUDA");
                    snprintf(errbuf, errsz, "CKPT_ASYNC_COMMIT: D2H copy failed");
                    return false;
                }
            } else {
                memcpy(dst + it->desc.data_offset, slot->host_ptr, (size_t)it->desc.nbytes);
            }
        }
    }

    *out_buf = dst;
    *out_owned = owned;
    return true;
}

static const char *rt_ackpt_state_str(RtCkptJobState s) {
    switch (s) {
        case RT_CKPT_ST_STAGING: return "staging";
        case RT_CKPT_ST_WRITING: return "writing";
        case RT_CKPT_ST_DONE:    return "done";
        case RT_CKPT_ST_ERROR:   return "error";
        default:                 return "none";
    }
}

static bool rt_ackpt_pread_all(int fd, uint8_t *buf, size_t n, off_t file_off) {
    size_t got = 0;
    while (got < n) {
        ssize_t r = pread(fd, buf + got, n - got, file_off + (off_t)got);
        if (r < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (r == 0) return false;
        got += (size_t)r;
    }
    return true;
}

static const RtCkptTensorDesc *rt_ackpt_reader_find(const RtCkptOpenShard *rd, const char *name) {
    if (!rd->hash_tab || rd->hash_cap == 0) return NULL;
    uint32_t mask = rd->hash_cap - 1u;
    uint32_t idx = (uint32_t)(rt_ackpt_fnv1a_str(name) & mask);
    while (rd->hash_tab[idx] != 0u) {
        const RtCkptTensorDesc *d = &rd->descs[rd->hash_tab[idx] - 1u];
        if (strcmp(d->name, name) == 0) return d;
        idx = (idx + 1u) & mask;
    }
    return NULL;
}

static bool rt_ackpt_load_slice_one(RtState *st, RtAsyncCkptState *A, const RtCkptOpenShard *rd, const char *name,
                                    uint64_t dst_h, uint64_t dst_eoff, uint64_t src_eoff, uint64_t ecount,
                                    char *errcode, char *errbuf, size_t errsz) {
    const RtCkptTensorDesc *d = rt_ackpt_reader_find(rd, name);
    if (!d) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "CKPT_LOAD_SLICE: tensor '%s' not found in shard", name);
        return false;
    }
    RtSlot *slot = rt_lookup_handle(st, dst_h);
    if (!slot || slot->numel < 0 || slot->is_mmap || slot->is_kv_pool) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "CKPT_LOAD_SLICE: invalid, mmap, or kv_pool destination handle");
        return false;
    }
    if ((uint32_t)slot->dtype != d->dtype) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "CKPT_LOAD_SLICE: dtype mismatch for '%s'", name);
        return false;
    }
    if (ecount == 0) {
        if (src_eoff != 0 || dst_eoff != 0 || d->shard_numel != (uint64_t)slot->numel) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "CKPT_LOAD_SLICE: whole-tensor size mismatch for '%s'", name);
            return false;
        }
        ecount = d->shard_numel;
    }
    uint64_t src_end = 0, dst_end = 0;
    if (__builtin_add_overflow(src_eoff, ecount, &src_end) || src_end > d->shard_numel ||
        __builtin_add_overflow(dst_eoff, ecount, &dst_end) || dst_end > (uint64_t)slot->numel) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "CKPT_LOAD_SLICE: slice bounds overflow for '%s'", name);
        return false;
    }
    size_t esize = rt_dtype_size(slot->dtype);
    uint64_t copy_bytes = 0, src_boff = 0, dst_boff = 0, file_pos = 0;
    if (esize == 0 ||
        __builtin_mul_overflow(ecount, (uint64_t)esize, &copy_bytes) ||
        __builtin_mul_overflow(src_eoff, (uint64_t)esize, &src_boff) ||
        __builtin_mul_overflow(dst_eoff, (uint64_t)esize, &dst_boff) ||
        __builtin_add_overflow(rd->data_file_offset, d->data_offset, &file_pos) ||
        __builtin_add_overflow(file_pos, src_boff, &file_pos)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "CKPT_LOAD_SLICE: byte offset overflow for '%s'", name);
        return false;
    }
    if (copy_bytes == 0) return true;
    if (copy_bytes > (uint64_t)SIZE_MAX) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "CKPT_LOAD_SLICE: slice size exceeds address space for '%s'", name);
        return false;
    }

    if (!slot->is_cuda) {
        if (!slot->host_ptr) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "CKPT_LOAD_SLICE: missing host buffer for '%s'", name);
            return false;
        }
        if (!rt_ackpt_pread_all(rd->fd, (uint8_t *)slot->host_ptr + dst_boff, (size_t)copy_bytes, (off_t)file_pos)) {
            strcpy(errcode, "ERR_IO");
            snprintf(errbuf, errsz, "CKPT_LOAD_SLICE: pread failed for '%s'", name);
            return false;
        }
        rt_wpack_invalidate_slot(st, dst_h, slot->host_ptr);
        return true;
    }

    if (!rt_ackpt_ensure_bounce(st, A, errcode, errbuf, errsz)) return false;
    size_t off = 0;
    size_t rem = (size_t)copy_bytes;
    while (rem > 0) {
        size_t chunk = rem > RT_CKPT_BOUNCE_BYTES ? RT_CKPT_BOUNCE_BYTES : rem;
        if (!rt_ackpt_pread_all(rd->fd, A->bounce[0], chunk, (off_t)(file_pos + off))) {
            strcpy(errcode, "ERR_IO");
            snprintf(errbuf, errsz, "CKPT_LOAD_SLICE: pread failed for '%s'", name);
            return false;
        }
        CUresult r = (st->cu.cuMemcpyHtoDAsync_v2 && !st->cu.is_mock)
                         ? st->cu.cuMemcpyHtoDAsync_v2(slot->dev_ptr + (CUdeviceptr)(dst_boff + off),
                                                       A->bounce[0], chunk, st->cu.stream)
                         : rt_cu_htod(st, slot->dev_ptr + (CUdeviceptr)(dst_boff + off), A->bounce[0], chunk);
        if (r != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "CKPT_LOAD_SLICE: H2D copy failed (%d)", (int)r);
            return false;
        }
        if (st->cu.cuMemcpyHtoDAsync_v2 && !st->cu.is_mock && rt_cuda_sync(st) != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "CKPT_LOAD_SLICE: stream sync failed");
            return false;
        }
        off += chunk;
        rem -= chunk;
    }
    rt_ackpt_reset_optim_reg(st, dst_h);
    return true;
}

/* -------------------------------------------------------------------------
 * RPC Dispatcher
 * ------------------------------------------------------------------------- */

RT_NOINLINE static int rt_cuda_async_ckpt_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                           char *payload, size_t payload_sz,
                                           char *errcode, char *errbuf, size_t errsz) {
    bool is_ckpt = (strncmp(verb, "CKPT_", 5) == 0);
    bool is_wd = (strcmp(verb, "DIST_SET_TIMEOUT") == 0 ||
                  strcmp(verb, "DIST_WATCHDOG_CHECK") == 0 ||
                  strcmp(verb, "DIST_ABORT_EPOCH") == 0 ||
                  strcmp(verb, "NCCL_BCAST_BATCH") == 0);
    if (!is_ckpt && !is_wd) return 0;
    payload[0] = '\0';

    if (st->poisoned) {
        strcpy(errcode, "ERR_SESSION_POISONED");
        snprintf(errbuf, errsz, "%s refused: session is poisoned", verb);
        return -1;
    }
    if (st->is_cuda && st->cu.is_capturing) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s is not allowed during CUDA Graph capture", verb);
        return -1;
    }

    /* --- Watchdog & Fault-Recovery RPCs --- */
    if (strcmp(verb, "DIST_SET_TIMEOUT") == 0) {
        int pg_id = -1, tmo = 0;
        if (ntoks != 5 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_int(toks[4], &tmo) ||
            tmo < 100 || tmo > 600000) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "DIST_SET_TIMEOUT expects <pg_id> <timeout_ms 100..600000>");
            return -1;
        }
        RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
        if (!pg) return -1;
        pg->timeout_ms = tmo;
        snprintf(payload, payload_sz, "%d", tmo);
        return 1;
    }

    if (strcmp(verb, "DIST_WATCHDOG_CHECK") == 0) {
        int pg_id = -1;
        if (ntoks != 4 || !rt_parse_int(toks[3], &pg_id) || pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "DIST_WATCHDOG_CHECK expects <pg_id>");
            return -1;
        }
        RtDistGroup *pg = &g_dist_groups[pg_id];
        if (!rt_dist_group_live(pg_id)) { /* includes another in-process context's group */
            snprintf(payload, payload_sz, "inactive");
            return 1;
        }
        if (pg->aborted) {
            snprintf(payload, payload_sz, "aborted");
            return 1;
        }
        if (pg->is_nccl && pg->nccl_comm && g_nccl.ncclCommGetAsyncError) {
            ncclResult_t ae = ncclSuccess;
            if (g_nccl.ncclCommGetAsyncError(pg->nccl_comm, &ae) == ncclSuccess && ae != ncclSuccess) {
                snprintf(payload, payload_sz, "async_err %d", (int)ae);
                return 1;
            }
        }
        snprintf(payload, payload_sz, "healthy");
        return 1;
    }

    if (strcmp(verb, "DIST_ABORT_EPOCH") == 0) {
        if (ntoks != 3) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "DIST_ABORT_EPOCH takes no args");
            return -1;
        }
        uint32_t nccl_mask = 0;
        /* Only this context's groups: another in-process context keeps its live groups. */
        for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
            if (rt_dist_group_live(i) && g_dist_groups[i].is_nccl && g_dist_groups[i].nccl_comm) {
                nccl_mask |= (1u << i);
            }
        }
        if (nccl_mask) rt_dg_abort_mask(st, nccl_mask);
        int closed = 0;
        /* Close all active groups (highest pg_id first so split sub-groups close before world). */
        for (int i = RT_MAX_DIST_GROUPS - 1; i >= 0; --i) {
            if (rt_dist_group_live(i)) {
                rt_dist_abort_group(&g_dist_groups[i]);
                rt_nccl_comm_free_group(st, &g_dist_groups[i]);
                rt_dist_close_group(&g_dist_groups[i]);
                rt_p2p_ar_clear_ctrl(i); /* no latched P2P poison survives into the next epoch or other contexts */
                closed++;
            }
        }
        /* Clear latched abort markers so the next epoch starts cleanly on this live session. */
        g_rt_comm_abort_owner = NULL;
        g_rt_join_expired = false;
        bool wedged = rt_streams_teardown_wedged(st);
        if (!wedged && st->is_cuda && st->cu.loaded && !st->cu.is_mock) {
            (void)rt_cuda_sync(st);
        }
        size_t vfree = 0, vtot = 0;
        if (st->is_cuda && st->cu.cuMemGetInfo_v2) (void)st->cu.cuMemGetInfo_v2(&vfree, &vtot);
        size_t vused = (vtot >= vfree) ? (vtot - vfree) : 0;
        snprintf(payload, payload_sz, "%d %d %zu", closed, wedged ? 1 : 0, vused);
        return 1;
    }

    if (strcmp(verb, "NCCL_BCAST_BATCH") == 0) {
        int pg_id = -1, root = -1, n = 0;
        if (ntoks < 7 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_int(toks[4], &root) ||
            !rt_parse_int(toks[5], &n) || n < 1 || n > RT_CKPT_MAX_BATCH_BCAST || ntoks != 6 + n) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "NCCL_BCAST_BATCH expects <pg_id> <root> <n 1..240> <h0> ...");
            return -1;
        }
        RtDistGroup *pg = rt_p2p_group(st, pg_id, errcode, errbuf, errsz);
        if (!pg) return -1;
        if (root < 0 || root >= pg->world_size) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "NCCL_BCAST_BATCH: root rank %d out of range [0, %d)", root, pg->world_size);
            return -1;
        }
        uint64_t hs[RT_CKPT_MAX_BATCH_BCAST];
        RtSlot *slots[RT_CKPT_MAX_BATCH_BCAST];
        uint64_t total_bytes = 0;
        for (int i = 0; i < n; ++i) {
            if (!rt_parse_u64(toks[6 + i], &hs[i])) {
                strcpy(errcode, "ERR_PARSE");
                snprintf(errbuf, errsz, "NCCL_BCAST_BATCH: invalid handle at %d", i);
                return -1;
            }
            RtSlot *s = rt_lookup_handle(st, hs[i]);
            if (!s || !s->is_cuda) {
                strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "NCCL_BCAST_BATCH: handle %d is not a live CUDA slot", i);
                return -1;
            }
            if (__builtin_add_overflow(total_bytes, (uint64_t)s->nbytes, &total_bytes)) {
                strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "NCCL_BCAST_BATCH: byte count overflow");
                return -1;
            }
            slots[i] = s;
        }
        if (!g_nccl.ncclBroadcast || !g_nccl_p2p.ncclGroupStart || !g_nccl_p2p.ncclGroupEnd) {
            strcpy(errcode, "ERR_UNSUPPORTED");
            snprintf(errbuf, errsz, "NCCL_BCAST_BATCH: NCCL broadcast/group symbols unavailable");
            return -1;
        }
        double t0 = rt_ackpt_now_ms();
        rt_nccl_mark_launch(st);
        if (g_nccl_p2p.ncclGroupStart() != ncclSuccess) {
            rt_nccl_abort_comm(pg);
            strcpy(errcode, "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "NCCL_BCAST_BATCH: ncclGroupStart failed");
            return -1;
        }
        bool ok = true;
        for (int i = 0; i < n; ++i) {
            if (slots[i]->nbytes == 0) continue;
            ncclResult_t nr = g_nccl.ncclBroadcast((const void *)(uintptr_t)slots[i]->dev_ptr,
                                                   (void *)(uintptr_t)slots[i]->dev_ptr,
                                                   slots[i]->nbytes, ncclUint8, root,
                                                   pg->nccl_comm, st->cu.stream);
            if (nr != ncclSuccess) { ok = false; break; }
        }
        ncclResult_t ge = g_nccl_p2p.ncclGroupEnd();
        if (!ok || ge != ncclSuccess) {
            rt_nccl_abort_comm(pg);
            strcpy(errcode, "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "NCCL_BCAST_BATCH: grouped ncclBroadcast failed");
            return -1;
        }
        if (!rt_nccl_wait(st, pg, "NCCL_BCAST_BATCH", errcode, errbuf, errsz)) return -1;
        for (int i = 0; i < n; ++i) rt_ackpt_reset_optim_reg(st, hs[i]);
        double ms = rt_ackpt_now_ms() - t0;
        snprintf(payload, payload_sz, "%" PRIu64 " %.3f", total_bytes, ms);
        return 1;
    }

    if (strcmp(verb, "CKPT_OPTIM_RESET_ROUND") == 0) {
        if (ntoks != 4) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "CKPT_OPTIM_RESET_ROUND expects <state_handle>");
            return -1;
        }
        if (!rt_cuda_ensure_optim_mod(st, errcode, errbuf, errsz)) return -1;
        RtOptimStateReg *reg = NULL;
        RtSlot *s = rt_optim_state_slot(st, toks[3], &reg, errcode, errbuf, errsz);
        if (!s || !reg) return -1;
        RtOptimStateImg img;
        if (!rt_optim_state_io(st, s, &img, false, errcode, errbuf, errsz)) return -1;
        img.acc_sq = 0.0;
        img.acc_inf = 0u;
        img.norm_ticket = 0u;
        if (!rt_optim_state_io(st, s, &img, true, errcode, errbuf, errsz)) return -1;
        reg->norm_pending = false;
        reg->adv_round = reg->norm_round;
        snprintf(payload, payload_sz, "%.0f", (double)img.step);
        return 1;
    }

    /* --- Async Sharded Checkpointing RPCs --- */
    RtAsyncCkptState *A = rt_ackpt_ensure_init(st, errcode, errbuf, errsz);
    if (!A) return -1;

    if (strcmp(verb, "CKPT_ASYNC_INIT") == 0) {
        uint64_t pbytes = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &pbytes) || pbytes > (uint64_t)SIZE_MAX) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "CKPT_ASYNC_INIT expects <pinned_bytes>");
            return -1;
        }
        if (!rt_ackpt_alloc_pinned(st, A, (size_t)pbytes, errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "%zu %d", A->pinned_cap, A->pinned_is_cu ? 1 : 0);
        return 1;
    }

    if (strcmp(verb, "CKPT_ASYNC_BEGIN") == 0) {
        uint64_t step = 0;
        int rank = 0, world = 1, sync_mode = 0, do_fsync = 1;
        if (ntoks < 7 || ntoks > 9 ||
            !rt_parse_u64(toks[4], &step) ||
            !rt_parse_int(toks[5], &rank) || rank < 0 ||
            !rt_parse_int(toks[6], &world) || world < 1 || rank >= world ||
            (ntoks >= 8 && (!rt_parse_int(toks[7], &sync_mode) || (sync_mode != 0 && sync_mode != 1))) ||
            (ntoks >= 9 && (!rt_parse_int(toks[8], &do_fsync) || (do_fsync != 0 && do_fsync != 1)))) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "CKPT_ASYNC_BEGIN expects <path> <step> <rank> <world> [sync_0_1] [fsync_0_1]");
            return -1;
        }
        if (A->staging.active) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "CKPT_ASYNC_BEGIN: another checkpoint job is already staging");
            return -1;
        }
        RtPathRef pref;
        const char *pcode = NULL, *pmsg = NULL;
        if (!rt_pg_resolve(st, toks[3], true, &pref, &pcode, &pmsg)) {
            strcpy(errcode, pcode ? pcode : "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "%s", pmsg ? pmsg : RT_PG_MSG_POLICY);
            return -1;
        }
        if (!pref.unsafe) {
            struct stat lsb;
            if (fstatat(pref.dirfd, pref.leaf, &lsb, AT_SYMLINK_NOFOLLOW) == 0) {
                if (!S_ISREG(lsb.st_mode) || lsb.st_uid != geteuid()) {
                    rt_pg_release(&pref);
                    strcpy(errcode, "ERR_INVALID_ARG");
                    snprintf(errbuf, errsz, "%s", RT_PG_MSG_REPLACE);
                    return -1;
                }
            }
        }
        bool sess_reserved = false;
        if (pref.in_session) {
            pthread_mutex_lock(&g_rt_pg_sess_mu);
            bool sess_full = rt_pg_owner_quota_full_locked(pref.owner, pref.leaf);
            bool res_ok = !sess_full && rt_pg_reserve_session_locked(pref.owner, pref.leaf);
            pthread_mutex_unlock(&g_rt_pg_sess_mu);
            if (sess_full) {
                rt_pg_release(&pref);
                strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "too many files in the session directory (64)");
                return -1;
            }
            if (!res_ok) {
                rt_pg_release(&pref);
                strcpy(errcode, "ERR_OOM");
                snprintf(errbuf, errsz, "CKPT_ASYNC_BEGIN: out of memory tracking session directory files");
                return -1;
            }
            sess_reserved = true;
        }
        uint32_t *ht = (uint32_t *)calloc(RT_CKPT_HASH_CAP, sizeof(uint32_t));
        if (!ht) {
            if (sess_reserved) rt_pg_release_session_reservation(pref.owner, pref.leaf);
            rt_pg_release(&pref);
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "CKPT_ASYNC_BEGIN: hash table allocation failed");
            return -1;
        }
        uint64_t jid = ++A->next_job_id;
        A->staging.active = true;
        A->staging.job_id = jid;
        A->staging.step = step;
        A->staging.rank = (uint32_t)rank;
        A->staging.world_size = (uint32_t)world;
        A->staging.sync_mode = (sync_mode != 0);
        A->staging.do_fsync = (do_fsync != 0);
        A->staging.sess_reserved = sess_reserved;
        A->staging.pref = pref;
        A->staging.items = NULL;
        A->staging.n_items = 0;
        A->staging.cap_items = 0;
        A->staging.total_data_bytes = 0;
        A->staging.hash_tab = ht;
        A->staging.hash_cap = RT_CKPT_HASH_CAP;
        snprintf(payload, payload_sz, "%" PRIu64, jid);
        return 1;
    }

    if (strcmp(verb, "CKPT_ASYNC_ABORT") == 0) {
        uint64_t jid = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &jid) || !A->staging.active || A->staging.job_id != jid) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "CKPT_ASYNC_ABORT: no matching staging job");
            return -1;
        }
        rt_ackpt_free_staging(&A->staging);
        return 1;
    }

    if (strcmp(verb, "CKPT_ASYNC_ADD") == 0) {
        uint64_t jid = 0, h = 0, gnum = 0, soff = 0;
        if (ntoks < 6 || ntoks > 8 ||
            !rt_parse_u64(toks[3], &jid) || !rt_parse_u64(toks[5], &h) ||
            (ntoks >= 7 && !rt_parse_u64(toks[6], &gnum)) ||
            (ntoks >= 8 && !rt_parse_u64(toks[7], &soff))) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "CKPT_ASYNC_ADD expects <job_id> <name> <handle> [global_numel] [shard_offset]");
            return -1;
        }
        if (!A->staging.active || A->staging.job_id != jid) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "CKPT_ASYNC_ADD: no matching staging job");
            return -1;
        }
        return rt_ackpt_stage_add_one(st, &A->staging, toks[4], h, gnum, soff, errcode, errbuf, errsz) ? 1 : -1;
    }

    if (strcmp(verb, "CKPT_ASYNC_ADD_MANY") == 0) {
        uint64_t jid = 0;
        int n = 0;
        if (ntoks < 5 || !rt_parse_u64(toks[3], &jid) || !rt_parse_int(toks[4], &n) ||
            n < 1 || n > 60 || ntoks != 5 + 4 * n) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "CKPT_ASYNC_ADD_MANY expects <job_id> <n 1..60> (<name> <h> <gnum> <soff>)...");
            return -1;
        }
        if (!A->staging.active || A->staging.job_id != jid) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "CKPT_ASYNC_ADD_MANY: no matching staging job");
            return -1;
        }
        for (int i = 0; i < n; ++i) {
            uint64_t h = 0, gnum = 0, soff = 0;
            if (!rt_parse_u64(toks[5 + 4 * i + 1], &h) ||
                !rt_parse_u64(toks[5 + 4 * i + 2], &gnum) ||
                !rt_parse_u64(toks[5 + 4 * i + 3], &soff)) {
                strcpy(errcode, "ERR_PARSE");
                snprintf(errbuf, errsz, "CKPT_ASYNC_ADD_MANY: invalid numeric arg at item %d", i);
                return -1;
            }
            if (!rt_ackpt_stage_add_one(st, &A->staging, toks[5 + 4 * i], h, gnum, soff,
                                        errcode, errbuf, errsz)) {
                return -1;
            }
        }
        snprintf(payload, payload_sz, "%u", A->staging.n_items);
        return 1;
    }

    if (strcmp(verb, "CKPT_ASYNC_COMMIT") == 0) {
        uint64_t jid = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &jid)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "CKPT_ASYNC_COMMIT expects <job_id>");
            return -1;
        }
        if (!A->staging.active || A->staging.job_id != jid) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "CKPT_ASYNC_COMMIT: no matching staging job");
            return -1;
        }
        /* Ensure any prior background write finished before reusing pinned staging buffer. */
        rt_ackpt_wait_writer_idle(st, A);

        RtCkptStaging *sg = &A->staging;
        size_t desc_bytes = 0;
        if (__builtin_mul_overflow((size_t)sg->n_items, sizeof(RtCkptTensorDesc), &desc_bytes)) {
            rt_ackpt_free_staging(sg);
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "CKPT_ASYNC_COMMIT: descriptor table overflow");
            return -1;
        }
        RtCkptTensorDesc *descs = sg->n_items ? (RtCkptTensorDesc *)malloc(desc_bytes) : NULL;
        if (sg->n_items && !descs) {
            rt_ackpt_free_staging(sg);
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "CKPT_ASYNC_COMMIT: descriptor allocation failed");
            return -1;
        }
        for (uint32_t i = 0; i < sg->n_items; ++i) descs[i] = sg->items[i].desc;

        double t_snap0 = rt_ackpt_now_ms();
        uint8_t *host_data = NULL;
        bool data_owned = false;
        if (!rt_ackpt_snapshot_to_host(st, A, sg, &host_data, &data_owned, errcode, errbuf, errsz)) {
            free(descs);
            rt_ackpt_free_staging(sg);
            return -1;
        }
        double snap_ms = rt_ackpt_now_ms() - t_snap0;

        RtCkptHeader hdr;
        memset(&hdr, 0, sizeof(hdr));
        memcpy(hdr.magic, RT_CKPT_MAGIC, 8u);
        hdr.version = RT_CKPT_VERSION;
        hdr.n_tensors = sg->n_items;
        hdr.total_data_bytes = sg->total_data_bytes;
        hdr.step = sg->step;
        hdr.rank = sg->rank;
        hdr.world_size = sg->world_size;
        hdr.flags = sg->do_fsync ? 1u : 0u;
        uint64_t total_file_bytes = sizeof(RtCkptHeader) + (uint64_t)desc_bytes + sg->total_data_bytes;

        /* Transfer ownership of path ref and session-dir reservation out of staging. */
        RtPathRef pref = sg->pref;
        sg->pref.dirfd = -1;
        bool sess_reserved = sg->sess_reserved;
        sg->sess_reserved = false;
        bool sync_mode = sg->sync_mode;
        bool do_fsync = sg->do_fsync;
        uint32_t n_descs = sg->n_items;
        uint64_t data_bytes = sg->total_data_bytes;
        rt_ackpt_free_staging(sg);

        if (sync_mode) {
            double t_disk0 = rt_ackpt_now_ms();
            char werr[192] = {0};
            uint64_t prog = 0;
            unsigned long long tag = atomic_fetch_add_explicit(&g_ackpt_tmp_seq, 1ULL, memory_order_relaxed) + 1ULL;
            bool ok = rt_ackpt_commit_file_worker(NULL, &pref, &hdr, descs, n_descs, host_data, data_bytes,
                                                  do_fsync, tag, &prog, werr, sizeof(werr));
            double disk_ms = rt_ackpt_now_ms() - t_disk0;
            bool in_sess = pref.in_session;
            const RtState *sowner = pref.owner;
            char sleaf[NAME_MAX + 1];
            memcpy(sleaf, pref.leaf, sizeof(sleaf));
            bool sess_registered = false;
            if (ok && in_sess) {
                if (rt_pg_commit_session_reservation(sowner, sleaf, sess_reserved)) {
                    sess_registered = true;
                } else {
                    (void)unlinkat(pref.dirfd, pref.leaf, 0);
                    ok = false;
                    snprintf(werr, sizeof(werr), "failed to register session directory checkpoint");
                }
            } else if (!ok && sess_reserved && in_sess) {
                rt_pg_release_session_reservation(sowner, sleaf);
            }
            rt_pg_release(&pref);
            free(descs);
            if (data_owned) free(host_data);

            pthread_mutex_lock(&A->mu);
            RtCkptJobRecord *rec = rt_ackpt_alloc_rec_locked(A, jid);
            rec->total_bytes = total_file_bytes;
            rec->bytes_written = ok ? total_file_bytes : 0;
            rec->snap_ms = snap_ms;
            rec->disk_ms = disk_ms;
            rec->in_session = in_sess;
            rec->sess_owner = sowner;
            memcpy(rec->sess_leaf, sleaf, sizeof(sleaf));
            rec->sess_registered = sess_registered;
            rec->state = ok ? RT_CKPT_ST_DONE : RT_CKPT_ST_ERROR;
            if (!ok) snprintf(rec->err_msg, sizeof(rec->err_msg), "%s", werr);
            A->total_jobs++;
            A->last_snap_ms = snap_ms;
            A->last_disk_ms = disk_ms;
            pthread_mutex_unlock(&A->mu);

            if (!ok) {
                strcpy(errcode, "ERR_IO");
                snprintf(errbuf, errsz, "CKPT_ASYNC_COMMIT (sync): %s", werr);
                return -1;
            }
            snprintf(payload, payload_sz, "%" PRIu64 " %" PRIu64 " %.3f %.3f", jid, total_file_bytes, snap_ms, disk_ms);
            return 1;
        }

        /* Non-blocking async path: hand snapshot to background POSIX writer thread and return immediately! */
        if (!rt_ackpt_start_writer_thread(A, errcode, errbuf, errsz)) {
            if (sess_reserved && pref.in_session) {
                rt_pg_release_session_reservation(pref.owner, pref.leaf);
            }
            rt_pg_release(&pref);
            free(descs);
            if (data_owned) free(host_data);
            return -1;
        }

        pthread_mutex_lock(&A->mu);
        RtCkptJobRecord *rec = rt_ackpt_alloc_rec_locked(A, jid);
        rec->state = RT_CKPT_ST_WRITING;
        rec->total_bytes = total_file_bytes;
        rec->bytes_written = 0;
        rec->snap_ms = snap_ms;
        rec->disk_ms = 0.0;
        rec->in_session = pref.in_session;
        rec->sess_owner = pref.owner;
        memcpy(rec->sess_leaf, pref.leaf, sizeof(rec->sess_leaf));
        A->w_job_id = jid;
        A->w_pref = pref;
        A->w_sess_reserved = sess_reserved;
        A->w_hdr = hdr;
        A->w_descs = descs;
        A->w_n_descs = n_descs;
        A->w_data = host_data;
        A->w_data_owned = data_owned;
        A->w_data_bytes = data_bytes;
        A->w_do_fsync = do_fsync;
        A->w_snap_ms = snap_ms;
        A->writer_busy = true;
        A->has_work = true;
        A->total_jobs++;
        A->last_snap_ms = snap_ms;
        pthread_cond_signal(&A->cv_work);
        pthread_mutex_unlock(&A->mu);

        snprintf(payload, payload_sz, "%" PRIu64 " %" PRIu64 " %.3f 0.000", jid, total_file_bytes, snap_ms);
        return 1;
    }

    if (strcmp(verb, "CKPT_ASYNC_POLL") == 0) {
        uint64_t jid = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &jid)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "CKPT_ASYNC_POLL expects <job_id>");
            return -1;
        }
        pthread_mutex_lock(&A->mu);
        RtCkptJobRecord *rec = rt_ackpt_find_rec_locked(A, jid);
        if (!rec) {
            pthread_mutex_unlock(&A->mu);
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "CKPT_ASYNC_POLL: unknown job_id");
            return -1;
        }
        rt_ackpt_register_sess_locked(st, rec);
        RtCkptJobRecord snap = *rec;
        pthread_mutex_unlock(&A->mu);
        snprintf(payload, payload_sz, "%s %" PRIu64 " %" PRIu64 " %.3f %.3f",
                 rt_ackpt_state_str(snap.state), snap.bytes_written, snap.total_bytes,
                 snap.snap_ms, snap.disk_ms);
        return 1;
    }

    if (strcmp(verb, "CKPT_ASYNC_WAIT") == 0) {
        uint64_t jid = 0;
        int tmo_ms = 0;
        if (ntoks < 4 || ntoks > 5 || !rt_parse_u64(toks[3], &jid) ||
            (ntoks == 5 && (!rt_parse_int(toks[4], &tmo_ms) || tmo_ms < 0))) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "CKPT_ASYNC_WAIT expects <job_id> [timeout_ms]");
            return -1;
        }
        pthread_mutex_lock(&A->mu);
        RtCkptJobRecord *rec = rt_ackpt_find_rec_locked(A, jid);
        if (!rec) {
            pthread_mutex_unlock(&A->mu);
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "CKPT_ASYNC_WAIT: unknown job_id");
            return -1;
        }
        struct timespec dl;
        if (tmo_ms > 0) {
            clock_gettime(CLOCK_REALTIME, &dl);
            dl.tv_sec += tmo_ms / 1000;
            dl.tv_nsec += (long)(tmo_ms % 1000) * 1000000L;
            if (dl.tv_nsec >= 1000000000L) { dl.tv_sec += 1; dl.tv_nsec -= 1000000000L; }
        }
        bool timed_out = false;
        while (rec->state == RT_CKPT_ST_WRITING) {
            if (tmo_ms > 0) {
                int wr = pthread_cond_timedwait(&A->cv_done, &A->mu, &dl);
                if (wr == ETIMEDOUT) { timed_out = true; break; }
            } else {
                pthread_cond_wait(&A->cv_done, &A->mu);
            }
            rec = rt_ackpt_find_rec_locked(A, jid);
            if (!rec) break;
        }
        if (rec) rt_ackpt_register_sess_locked(st, rec);
        RtCkptJobRecord snap;
        memset(&snap, 0, sizeof(snap));
        if (rec) snap = *rec;
        pthread_mutex_unlock(&A->mu);

        if (timed_out) {
            strcpy(errcode, "ERR_TIMEOUT");
            snprintf(errbuf, errsz, "CKPT_ASYNC_WAIT timed out after %d ms", tmo_ms);
            return -1;
        }
        if (snap.state == RT_CKPT_ST_ERROR) {
            strcpy(errcode, "ERR_IO");
            snprintf(errbuf, errsz, "CKPT_ASYNC_WAIT failed: %s", snap.err_msg);
            return -1;
        }
        snprintf(payload, payload_sz, "%s %" PRIu64 " %.3f %.3f",
                 rt_ackpt_state_str(snap.state), snap.total_bytes, snap.snap_ms, snap.disk_ms);
        return 1;
    }

    if (strcmp(verb, "CKPT_ASYNC_STAT") == 0) {
        if (ntoks != 3) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "CKPT_ASYNC_STAT takes no args");
            return -1;
        }
        pthread_mutex_lock(&A->mu);
        bool busy = A->writer_busy;
        uint64_t jobs = A->total_jobs;
        double ls = A->last_snap_ms;
        double ld = A->last_disk_ms;
        pthread_mutex_unlock(&A->mu);
        snprintf(payload, payload_sz, "%zu %d %" PRIu64 " %d %.3f %.3f",
                 A->pinned_cap, A->pinned_is_cu ? 1 : 0, jobs, busy ? 1 : 0, ls, ld);
        return 1;
    }

    /* --- Elastic Shard Reader RPCs --- */
    if (strcmp(verb, "CKPT_LOAD_OPEN") == 0) {
        if (ntoks != 4) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "CKPT_LOAD_OPEN expects <path>");
            return -1;
        }
        int lid = -1;
        for (int i = 0; i < RT_CKPT_MAX_OPEN; ++i) {
            if (!A->readers[i].in_use) { lid = i; break; }
        }
        if (lid < 0) {
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "CKPT_LOAD_OPEN: too many open shards");
            return -1;
        }
        RtPathRef pref;
        const char *pcode = NULL, *pmsg = NULL;
        if (!rt_pg_resolve(st, toks[3], false, &pref, &pcode, &pmsg)) {
            strcpy(errcode, pcode ? pcode : "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "%s", pmsg ? pmsg : RT_PG_MSG_POLICY);
            return -1;
        }
        int fd = rt_pg_open_read(&pref);
        rt_pg_release(&pref);
        if (fd < 0) {
            strcpy(errcode, "ERR_IO");
            snprintf(errbuf, errsz, "%s", RT_PG_MSG_OPEN);
            return -1;
        }
        struct stat sb;
        if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode) || sb.st_size < (off_t)sizeof(RtCkptHeader)) {
            close(fd);
            strcpy(errcode, "ERR_IO");
            snprintf(errbuf, errsz, "CKPT_LOAD_OPEN: not a valid checkpoint regular file");
            return -1;
        }
        RtCkptHeader hdr;
        if (!rt_ackpt_pread_all(fd, (uint8_t *)&hdr, sizeof(hdr), 0) ||
            memcmp(hdr.magic, RT_CKPT_MAGIC, 8u) != 0 || hdr.version != RT_CKPT_VERSION ||
            hdr.n_tensors > RT_CKPT_MAX_TENSORS ||
            hdr.world_size == 0u || hdr.rank >= hdr.world_size ||
            hdr.total_data_bytes > RT_CKPT_MAX_STAGE_BYTES) {
            close(fd);
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "CKPT_LOAD_OPEN: bad checkpoint header");
            return -1;
        }
        size_t desc_bytes = 0;
        uint64_t data_off = 0, expected_sz = 0;
        if (__builtin_mul_overflow((size_t)hdr.n_tensors, sizeof(RtCkptTensorDesc), &desc_bytes) ||
            __builtin_add_overflow((uint64_t)sizeof(RtCkptHeader), (uint64_t)desc_bytes, &data_off) ||
            __builtin_add_overflow(data_off, hdr.total_data_bytes, &expected_sz) ||
            expected_sz != (uint64_t)sb.st_size) {
            close(fd);
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "CKPT_LOAD_OPEN: checkpoint file size mismatch or truncated");
            return -1;
        }
        RtCkptTensorDesc *descs = hdr.n_tensors ? (RtCkptTensorDesc *)malloc(desc_bytes) : NULL;
        uint32_t *ht = (uint32_t *)calloc(RT_CKPT_HASH_CAP, sizeof(uint32_t));
        if ((hdr.n_tensors && !descs) || !ht) {
            free(descs);
            free(ht);
            close(fd);
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "CKPT_LOAD_OPEN: OOM");
            return -1;
        }
        if (hdr.n_tensors && !rt_ackpt_pread_all(fd, (uint8_t *)descs, desc_bytes, (off_t)sizeof(RtCkptHeader))) {
            free(descs);
            free(ht);
            close(fd);
            strcpy(errcode, "ERR_IO");
            snprintf(errbuf, errsz, "CKPT_LOAD_OPEN: failed reading tensor descriptors");
            return -1;
        }
        /* Validate every descriptor and build duplicate-free name lookup table. */
        uint32_t mask = RT_CKPT_HASH_CAP - 1u;
        for (uint32_t i = 0; i < hdr.n_tensors; ++i) {
            RtCkptTensorDesc *d = &descs[i];
            if (memchr(d->name, '\0', sizeof(d->name)) == NULL) {
                free(descs);
                free(ht);
                close(fd);
                strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "CKPT_LOAD_OPEN: unterminated tensor name at index %u", i);
                return -1;
            }
            size_t esize = rt_dtype_size((RtDtype)d->dtype);
            uint64_t nb = 0, dend = 0, send = 0;
            if (d->name[0] == '\0' || esize == 0 ||
                __builtin_mul_overflow(d->shard_numel, (uint64_t)esize, &nb) || nb != d->nbytes ||
                __builtin_add_overflow(d->data_offset, d->nbytes, &dend) || dend > hdr.total_data_bytes ||
                __builtin_add_overflow(d->shard_offset, d->shard_numel, &send) || send > d->global_numel) {
                free(descs);
                free(ht);
                close(fd);
                strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "CKPT_LOAD_OPEN: corrupt descriptor at index %u", i);
                return -1;
            }
            uint32_t slot_i = (uint32_t)(rt_ackpt_fnv1a_str(d->name) & mask);
            while (ht[slot_i] != 0u) {
                if (strcmp(descs[ht[slot_i] - 1u].name, d->name) == 0) {
                    strcpy(errcode, "ERR_INVALID_ARG");
                    snprintf(errbuf, errsz, "CKPT_LOAD_OPEN: duplicate tensor name '%s'", d->name);
                    free(descs);
                    free(ht);
                    close(fd);
                    return -1;
                }
                slot_i = (slot_i + 1u) & mask;
            }
            ht[slot_i] = i + 1u;
        }

        RtCkptOpenShard *rd = &A->readers[lid];
        rd->in_use = true;
        rd->fd = fd;
        rd->hdr = hdr;
        rd->descs = descs;
        rd->data_file_offset = data_off;
        rd->hash_tab = ht;
        rd->hash_cap = RT_CKPT_HASH_CAP;
        snprintf(payload, payload_sz, "%d %" PRIu64 " %u %u %u %" PRIu64,
                 lid, hdr.step, hdr.rank, hdr.world_size, hdr.n_tensors, hdr.total_data_bytes);
        return 1;
    }

    if (strcmp(verb, "CKPT_LOAD_VERIFY") == 0) {
        int lid = -1;
        if (ntoks != 4 || !rt_parse_int(toks[3], &lid) || lid < 0 || lid >= RT_CKPT_MAX_OPEN ||
            !A->readers[lid].in_use) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "CKPT_LOAD_VERIFY: invalid shard id");
            return -1;
        }
        RtCkptOpenShard *rd = &A->readers[lid];
        uint8_t *tmp = (uint8_t *)malloc(RT_CKPT_WRITE_CHUNK);
        if (!tmp) {
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "CKPT_LOAD_VERIFY: OOM");
            return -1;
        }
        uint64_t h = 14695981039346656037ULL;
        uint64_t off = 0, rem = rd->hdr.total_data_bytes;
        while (rem > 0) {
            size_t chunk = rem > RT_CKPT_WRITE_CHUNK ? RT_CKPT_WRITE_CHUNK : (size_t)rem;
            if (!rt_ackpt_pread_all(rd->fd, tmp, chunk, (off_t)(rd->data_file_offset + off))) {
                free(tmp);
                strcpy(errcode, "ERR_IO");
                snprintf(errbuf, errsz, "CKPT_LOAD_VERIFY: read failed");
                return -1;
            }
            h = rt_ackpt_hash_update(h, tmp, chunk);
            off += chunk;
            rem -= chunk;
        }
        free(tmp);
        if (h != rd->hdr.payload_hash) {
            strcpy(errcode, "ERR_IO");
            snprintf(errbuf, errsz, "CKPT_LOAD_VERIFY: checksum mismatch");
            return -1;
        }
        snprintf(payload, payload_sz, "verified %" PRIu64, rd->hdr.total_data_bytes);
        return 1;
    }

    if (strcmp(verb, "CKPT_LOAD_SLICE") == 0) {
        int lid = -1;
        uint64_t dst_h = 0, doff = 0, soff = 0, cnt = 0;
        if (ntoks < 6 || ntoks > 9 ||
            !rt_parse_int(toks[3], &lid) || lid < 0 || lid >= RT_CKPT_MAX_OPEN ||
            !A->readers[lid].in_use || !rt_parse_u64(toks[5], &dst_h) ||
            (ntoks >= 7 && !rt_parse_u64(toks[6], &doff)) ||
            (ntoks >= 8 && !rt_parse_u64(toks[7], &soff)) ||
            (ntoks >= 9 && !rt_parse_u64(toks[8], &cnt))) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "CKPT_LOAD_SLICE expects <lid> <name> <dst_h> [dst_eoff] [src_eoff] [ecount]");
            return -1;
        }
        return rt_ackpt_load_slice_one(st, A, &A->readers[lid], toks[4], dst_h, doff, soff, cnt,
                                       errcode, errbuf, errsz) ? 1 : -1;
    }

    if (strcmp(verb, "CKPT_LOAD_SLICE_MANY") == 0) {
        int lid = -1, n = 0;
        if (ntoks < 5 || !rt_parse_int(toks[3], &lid) || lid < 0 || lid >= RT_CKPT_MAX_OPEN ||
            !A->readers[lid].in_use || !rt_parse_int(toks[4], &n) ||
            n < 1 || n > 48 || ntoks != 5 + 5 * n) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "CKPT_LOAD_SLICE_MANY expects <lid> <n 1..48> (<name> <dst_h> <doff> <soff> <cnt>)...");
            return -1;
        }
        for (int i = 0; i < n; ++i) {
            uint64_t dst_h = 0, doff = 0, soff = 0, cnt = 0;
            if (!rt_parse_u64(toks[5 + 5 * i + 1], &dst_h) ||
                !rt_parse_u64(toks[5 + 5 * i + 2], &doff) ||
                !rt_parse_u64(toks[5 + 5 * i + 3], &soff) ||
                !rt_parse_u64(toks[5 + 5 * i + 4], &cnt)) {
                strcpy(errcode, "ERR_PARSE");
                snprintf(errbuf, errsz, "CKPT_LOAD_SLICE_MANY: invalid numeric arg at item %d", i);
                return -1;
            }
            if (!rt_ackpt_load_slice_one(st, A, &A->readers[lid], toks[5 + 5 * i], dst_h, doff, soff, cnt,
                                         errcode, errbuf, errsz)) {
                return -1;
            }
        }
        snprintf(payload, payload_sz, "%d", n);
        return 1;
    }

    if (strcmp(verb, "CKPT_LOAD_CLOSE") == 0) {
        int lid = -1;
        if (ntoks != 4 || !rt_parse_int(toks[3], &lid) || lid < 0 || lid >= RT_CKPT_MAX_OPEN ||
            !A->readers[lid].in_use) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "CKPT_LOAD_CLOSE: invalid shard id");
            return -1;
        }
        rt_ackpt_close_reader(&A->readers[lid]);
        return 1;
    }

    return 0;
}

#endif /* ALIEN_ML_RT_CUDA_ASYNC_CKPT_H */
