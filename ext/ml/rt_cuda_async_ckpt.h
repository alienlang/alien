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

#define RT_CKPT_MAX_TENSORS 16384u
#define RT_CKPT_MAX_OPEN 32
#define RT_CKPT_MAX_HISTORY 32
#define RT_CKPT_HASH_CAP 32768u
#define RT_CKPT_BOUNCE_BYTES ((size_t)64 * 1024 * 1024)
#define RT_CKPT_MAX_PINNED_BYTES (16ULL * 1024ULL * 1024ULL * 1024ULL)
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

typedef struct { uint32_t off, slen; } W8eCkptSpan;
typedef struct { uint64_t is_cuda, src_ptr, dst_off, nbytes; } W8eCkptSnapOp;

/* Layouts and constants shared with rt_ckpt_e2e_leaves.aln and rt_w8e_io_ckpt_leaves_a.aln. */
#define CK_AT(type, field, off) (offsetof(type, field) == (off))
_Static_assert(sizeof(RtCkptHeader) == 64 && CK_AT(RtCkptHeader, total_data_bytes, 16) &&
               CK_AT(RtCkptHeader, payload_hash, 48), "CkptHdr ABI");
_Static_assert(sizeof(RtCkptTensorDesc) == 128 && CK_AT(RtCkptTensorDesc, dtype, 64) &&
               CK_AT(RtCkptTensorDesc, data_offset, 96) && CK_AT(RtCkptTensorDesc, nbytes, 104) &&
               sizeof(RtCkptStageItem) == 136 && CK_AT(RtCkptStageItem, desc, 8), "CkptDescTail ABI");
_Static_assert(sizeof(RtCkptStageReq) == 152 && CK_AT(RtCkptStageReq, total_data_bytes, 8) &&
               CK_AT(RtCkptStageReq, handle, 16) && CK_AT(RtCkptStageReq, slot_dtype, 24) &&
               CK_AT(RtCkptStageReq, slot_numel, 32) && CK_AT(RtCkptStageReq, slot_nbytes, 40) &&
               CK_AT(RtCkptStageReq, global_numel, 48) && CK_AT(RtCkptStageReq, shard_offset, 56) &&
               CK_AT(RtCkptStageReq, hash_slot, 64) && CK_AT(RtCkptStageReq, out_data_off, 72) &&
               CK_AT(RtCkptStageReq, name_len, 80) && CK_AT(RtCkptStageReq, name, 88), "CkptStageReq ABI");
_Static_assert(sizeof(RtCkptSlicePlan) == 152 && CK_AT(RtCkptSlicePlan, ecount, 40) &&
               CK_AT(RtCkptSlicePlan, copy_bytes, 48) && CK_AT(RtCkptSlicePlan, name_len, 80) &&
               CK_AT(RtCkptSlicePlan, name, 88) && sizeof(RtCkptIndex) == 196624 && CK_AT(RtCkptIndex, ht, 16) &&
               CK_AT(RtCkptIndex, sorted, 131088), "CkptSlicePlan/Index ABI");
_Static_assert(sizeof(W8eCkptSpan) == 8 && CK_AT(W8eCkptSpan, slen, 4) && sizeof(W8eCkptSnapOp) == 32 &&
               CK_AT(W8eCkptSnapOp, src_ptr, 8) && CK_AT(W8eCkptSnapOp, dst_off, 16) &&
               CK_AT(W8eCkptSnapOp, nbytes, 24), "W8eCkpt ABI");
_Static_assert(sizeof(RtSlot) == 224 && RT_MAX_SLOTS == 32768 && RT_HANDLE_SLOT_BITS == 15 && CK_AT(RtSlot, in_use, 0) &&
               CK_AT(RtSlot, gen, 8) && CK_AT(RtSlot, dtype, 20) && CK_AT(RtSlot, numel, 24) &&
               CK_AT(RtSlot, nbytes, 32) && CK_AT(RtSlot, is_cuda, 48) && CK_AT(RtSlot, is_kv_pool, 49) &&
               CK_AT(RtSlot, is_mmap, 52) && CK_AT(RtSlot, host_ptr, 96) && CK_AT(RtSlot, dev_ptr, 104) &&
               CK_AT(RtSlot, last_use_epoch, 160), "RtSlot ABI");
_Static_assert(sizeof(RtOptimStateImg) == 256 && CK_AT(RtOptimStateImg, acc_sq, 0) &&
               CK_AT(RtOptimStateImg, acc_inf, 8) && CK_AT(RtOptimStateImg, norm_ticket, 12) &&
               sizeof(RtOptimStateReg) == 40 && CK_AT(RtOptimStateReg, norm_round, 8) &&
               CK_AT(RtOptimStateReg, adv_round, 16) && CK_AT(RtOptimStateReg, step_ub, 24) &&
               CK_AT(RtOptimStateReg, norm_pending, 32) && CK_AT(RtOptimStateReg, step_exact, 33), "RtOptimState ABI");
_Static_assert(DT_F32 == 0 && DT_F64 == 1 && DT_I32 == 2 && DT_U32 == 3 && DT_I64 == 4 && DT_U64 == 5 &&
               DT_BOOL == 6 && DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9 && RT_CKPT_MAX_TENSORS == 16384u &&
               RT_CKPT_MAX_OPEN == 32 && RT_OPTIM_MAX_STATES == 64 && RT_CKPT_VERIFY_CHUNK == 65536u &&
               RT_CKPT_MAX_BATCH_BCAST == 240 && RT_MAX_DIST_GROUPS == 16, "checkpoint leaf constants");

/* Every leaf takes buffers as (pointer, byte length). */
#ifdef ALIEN_ML_HAVE_W2C_LEAVES
extern int64_t ckpt_as_hash_update(const void *, int64_t, int64_t);
extern int64_t ckpt_as_prefix(const void *, int64_t, const void *, int64_t);
extern int64_t ckpt_as_verify_chunk(const void *, int64_t, int64_t, void *, int64_t);
extern int64_t ckpt_as_verb_id(const void *, int64_t);
extern int64_t ckpt_as_route(const void *, int64_t, int64_t, int64_t, int64_t);
extern int64_t ckpt_as_init_header(void *, int64_t, const void *, int64_t);
extern int64_t ckpt_as_validate_header(const void *, int64_t, int64_t, void *, int64_t);
extern int64_t ckpt_as_validate_and_index_descs(const void *, int64_t, void *, int64_t, int64_t, int64_t);
extern int64_t ckpt_as_stage_plan_add(void *, int64_t, const void *, int64_t, void *, int64_t);
extern int64_t ckpt_as_stage_fill_item(const void *, int64_t, void *, int64_t, void *, int64_t);
extern int64_t ckpt_as_snapshot(int64_t, int64_t, int64_t);
extern int64_t ckpt_as_slice_req(void *, int64_t, const void *, int64_t, const void *, int64_t, const void *, int64_t, int64_t);
extern int64_t ckpt_as_plan_slice(void *, int64_t, const void *, int64_t, const void *, int64_t);
extern int64_t ckpt_as_record(void *, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t ckpt_as_hist_find(const void *, int64_t, int64_t, int64_t, int64_t);
#else
#error "ext/ml/rt_cuda_async_ckpt.h requires -DALIEN_ML_HAVE_W2C_LEAVES + rt_ckpt_e2e_leaves.o"
#endif
#ifdef ALIEN_ML_HAVE_W8E_IO_CKPT_LEAVES
extern int64_t w8e_ckpt_parse_verb_args(const void *, int64_t, const void *, int64_t, void *, int64_t);
extern int64_t w8e_ckpt_bcast_sum_slots(void *, int64_t, const void *, int64_t, int64_t, int64_t, void *, int64_t);
extern int64_t w8e_ckpt_stage_descs(const void *, int64_t, void *, int64_t, int64_t, int64_t);
extern int64_t w8e_ckpt_snap_validate(void *, int64_t, const void *, int64_t, int64_t, void *, int64_t);
extern int64_t w8e_ckpt_io_plan(void *, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, void *, int64_t);
extern int64_t w8e_ckpt_reset_optim_img(void *, int64_t, void *, int64_t);
extern int64_t w8e_ckpt_stage_prep(void *, int64_t, const void *, int64_t, const void *, int64_t, void *, int64_t);
extern int64_t w8e_ckpt_fmt_reply(const void *, int64_t, void *, int64_t);
#else
#error "ext/ml/rt_cuda_async_ckpt.h requires -DALIEN_ML_HAVE_W8E_IO_CKPT_LEAVES + rt_w8e_io_ckpt_leaves_{a,b,c}.o"
#endif
/* Byte views of whole objects and contiguous arrays. Arguments must be side-effect free. */
#define CK_BUF(x) &(x), (int64_t)sizeof(x)
#define CK_ARRAY(p, n) (p), (int64_t)((n) * sizeof(*(p)))
#define CK_ERR(...) rt_dist_errf(errcode, errbuf, errsz, __VA_ARGS__)

typedef struct {
    uint64_t job_id;
    uint32_t state;
    uint64_t total_bytes, bytes_written;
    double snap_ms, disk_ms;
    const char *error; /* Static message, never a pointer to writer scratch. */
} RtCkptJobRecord;
_Static_assert(CK_AT(RtCkptJobRecord, job_id, 0) && CK_AT(RtCkptJobRecord, state, 8) &&
               CK_AT(RtCkptJobRecord, total_bytes, 16) && CK_AT(RtCkptJobRecord, bytes_written, 24) &&
               RT_CKPT_MAX_HISTORY == 32 && RT_CKPT_ST_WRITING == 2 && RT_CKPT_ST_ERROR == 4, "checkpoint history ABI");

typedef struct {
    uint64_t job_id, step;
    uint32_t rank, world_size;
    bool sync_mode, do_fsync;
    RtPathRef pref;
    RtCkptStageItem *items;
    uint32_t n_items, cap_items;
    uint64_t total_data_bytes;
    RtCkptIndex *hash_tab; /* Non-null exactly while staging, after session reservation. */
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
_Static_assert(sizeof(RtCkptOpenShard) >= 8 && sizeof(RtCkptOpenShard) <= 4096 &&
               CK_AT(RtCkptOpenShard, in_use, 0), "RtCkptOpenShard ABI");

typedef struct {
    uint64_t job_id, file_bytes;
    RtPathRef pref;
    RtCkptHeader hdr;
    RtCkptTensorDesc *descs;
    uint8_t *data;
    bool data_owned;
    double snap_ms;
} RtCkptWriteJob;

typedef struct {
    bool cuda_ready;
    CUstream copy_stream;
    CUevent ev_compute, ev_d2h;
    CUresult (*cuMemHostAlloc)(void **, size_t, unsigned int);
    CUresult (*cuMemFreeHost)(void *);
    uint8_t *pinned_buf, *bounce; /* Both transfer directions fence before reuse. */
    size_t pinned_cap;
    bool pinned_is_cu, bounce_is_cu;
    RtCkptStaging staging;
    uint64_t next_job_id;
    RtCkptOpenShard readers[RT_CKPT_MAX_OPEN];
    /* The mutex protects the queue, progress counters and history. */
    pthread_mutex_t mu;
    pthread_cond_t cv_work, cv_done;
    bool mu_init, thread_started, thread_stop, writer_busy, has_work;
    RtCkptWriteJob job;
    RtCkptJobRecord hist[RT_CKPT_MAX_HISTORY];
    uint64_t total_jobs;
    double last_snap_ms, last_disk_ms;
    pthread_t writer_tid;
} RtAsyncCkptState;

static _Atomic unsigned long long g_ackpt_tmp_seq = 0;

static double rt_ackpt_now_ms(void) { return (double)rt_fast_now_ns() * 1e-6; }

static uint64_t rt_ackpt_prefix(const RtCkptHeader *h, const RtCkptTensorDesc *d) {
    return (uint64_t)ckpt_as_prefix(CK_BUF(*h), CK_ARRAY(d, h->n_tensors));
}

static RtCkptJobRecord *rt_ackpt_find_rec_locked(RtAsyncCkptState *A, uint64_t jid) {
    int64_t idx = ckpt_as_hist_find(CK_BUF(A->hist), jid, sizeof(*A->hist), offsetof(RtCkptJobRecord, state));
    return idx >= 0 ? &A->hist[idx] : NULL;
}

static RtCkptJobRecord *rt_ackpt_publish(RtAsyncCkptState *A, const RtCkptWriteJob *j) {
    int64_t i = ckpt_as_record(CK_BUF(A->hist), sizeof(*A->hist), j->job_id, RT_CKPT_ST_WRITING, j->file_bytes);
    RtCkptJobRecord *rec = &A->hist[i]; /* All arguments except job_id and size are pinned constants. */
    rec->snap_ms = A->last_snap_ms = j->snap_ms;
    rec->disk_ms = 0;
    rec->error = NULL;
    ++A->total_jobs;
    return rec;
}

static void rt_ackpt_free_staging(RtCkptStaging *sg) {
    if (sg->hash_tab && sg->pref.in_session) rt_pg_release_session_reservation(sg->pref.owner, sg->pref.leaf);
    rt_pg_release(&sg->pref);
    free(sg->items);
    free(sg->hash_tab);
    *sg = (RtCkptStaging){.pref.dirfd = -1};
}

static bool rt_ackpt_write_all_fd(RtAsyncCkptState *A, int fd, const void *buf, size_t n, RtCkptJobRecord *rec) {
    for (size_t off = 0; off < n;) {
        size_t chunk = n - off < RT_CKPT_WRITE_CHUNK ? n - off : RT_CKPT_WRITE_CHUNK;
        ssize_t w = write(fd, (const uint8_t *)buf + off, chunk);
        if (w < 0 && errno == EINTR) continue;
        if (w <= 0) return false;
        off += (size_t)w;
        if (rec) {
            pthread_mutex_lock(&A->mu);
            rec->bytes_written += (uint64_t)w;
            pthread_mutex_unlock(&A->mu);
        }
    }
    return true;
}

/* BEGIN permits a missing target. Recheck immediately before rename and fail closed on stat errors. */
static const char *rt_ackpt_target(const RtPathRef *p, bool commit) {
    struct stat sb;
    if (p->unsafe) return NULL;
    if (fstatat(p->dirfd, p->leaf, &sb, AT_SYMLINK_NOFOLLOW)) return commit && errno != ENOENT ? RT_PG_MSG_WALK : NULL;
    return S_ISREG(sb.st_mode) && sb.st_uid == geteuid() ? NULL : RT_PG_MSG_REPLACE;
}

static const char *rt_ackpt_write_file(RtAsyncCkptState *A, RtCkptWriteJob *j, RtCkptJobRecord *rec) {
    unsigned long long tag = atomic_fetch_add_explicit(&g_ackpt_tmp_seq, 1ULL, memory_order_relaxed) + 1ULL;
    char tmp[NAME_MAX + 1];
    RtPathRef *p = &j->pref;
    int fd = rt_pg_create_tmp(p, tag, tmp, sizeof(tmp));
    if (fd < 0) return "failed to create checkpoint temp file";
    RtCkptHeader *h = &j->hdr;
    h->payload_hash = (uint64_t)ckpt_as_hash_update(j->data, h->total_data_bytes, rt_ackpt_prefix(h, j->descs));
    bool ok = rt_ackpt_write_all_fd(A, fd, h, sizeof(*h), rec) &&
              rt_ackpt_write_all_fd(A, fd, j->descs, h->n_tensors * sizeof(*j->descs), rec) &&
              rt_ackpt_write_all_fd(A, fd, j->data, h->total_data_bytes, rec) && (!h->flags || !fsync(fd));
    if (close(fd)) ok = false;
    const char *err = ok ? rt_ackpt_target(p, true) : "checkpoint write or fsync failed";
    if (!err && renameat(p->dirfd, tmp, p->dirfd, p->leaf)) err = RT_PG_MSG_REPLACE;
    if (err) (void)unlinkat(p->dirfd, tmp, 0);
    return err;
}

/* Both paths consume the reservation before publishing DONE. No deferred registration or
 * session pointers in the ring. Sync writes publish only after I/O; async reports progress.
 * Returns with A->mu held: the writer goes straight back to waiting, so once a job is seen finished
 * the writer is idle and a fork cannot catch it holding the mutex. */
static const char *rt_ackpt_run(RtAsyncCkptState *A, RtCkptWriteJob *j, RtCkptJobRecord *rec) {
    RtPathRef *p = &j->pref;
    double start = rt_ackpt_now_ms();
    const char *err = rt_ackpt_write_file(A, j, rec);
    double elapsed = rt_ackpt_now_ms() - start;
    if (p->in_session) {
        if (err) rt_pg_release_session_reservation(p->owner, p->leaf);
        else if (!rt_pg_commit_session_reservation(p->owner, p->leaf, true)) {
            (void)unlinkat(p->dirfd, p->leaf, 0);
            err = "failed to register session directory checkpoint";
        }
    }
    rt_pg_release(p);
    free(j->descs);
    if (j->data_owned) free(j->data);
    pthread_mutex_lock(&A->mu);
    if (!rec) rec = rt_ackpt_publish(A, j);
    rec->error = err;
    rec->disk_ms = A->last_disk_ms = elapsed;
    (void)ckpt_as_record(CK_BUF(A->hist), sizeof(*A->hist), j->job_id, err ? RT_CKPT_ST_ERROR : RT_CKPT_ST_DONE, 0);
    A->writer_busy = false;
    pthread_cond_broadcast(&A->cv_done);
    return err;
}

static void *rt_ackpt_writer_main(void *arg) {
    RtAsyncCkptState *A = arg;
    pthread_mutex_lock(&A->mu);
    for (;;) {
        while (!A->has_work && !A->thread_stop) pthread_cond_wait(&A->cv_work, &A->mu);
        if (!A->has_work) break;
        RtCkptWriteJob j = A->job;
        A->job = (RtCkptWriteJob){.pref.dirfd = -1};
        A->has_work = false;
        RtCkptJobRecord *rec = rt_ackpt_find_rec_locked(A, j.job_id);
        pthread_mutex_unlock(&A->mu);
        (void)rt_ackpt_run(A, &j, rec);
    }
    pthread_mutex_unlock(&A->mu);
    return NULL;
}

static void rt_ackpt_drop_events(RtState *st, RtAsyncCkptState *A) {
    if (A->ev_compute && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(A->ev_compute);
    if (A->ev_d2h && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(A->ev_d2h);
    if (A->copy_stream && st->cu.cuStreamDestroy_v2) (void)st->cu.cuStreamDestroy_v2(A->copy_stream);
    A->ev_compute = A->ev_d2h = NULL;
    A->copy_stream = NULL;
}

static RtAsyncCkptState *rt_ackpt_ensure_init(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtAsyncCkptState *A = st->ackpt_state;
    if (!A) {
        A = calloc(1, sizeof(*A));
        if (!A) return CK_ERR("ERR_OOM", "failed to allocate async ckpt state"), NULL;
        if (!pthread_mutex_init(&A->mu, NULL)) {
            if (!pthread_cond_init(&A->cv_work, NULL)) {
                if (!pthread_cond_init(&A->cv_done, NULL)) A->mu_init = true;
                else pthread_cond_destroy(&A->cv_work);
            }
            if (!A->mu_init) pthread_mutex_destroy(&A->mu);
        }
        if (!A->mu_init) return free(A), CK_ERR("ERR_INTERNAL", "failed to initialize async ckpt synchronization"), NULL;
        A->job.pref.dirfd = A->staging.pref.dirfd = -1;
        st->ackpt_state = A;
    }
    if (st->is_cuda && st->cu.loaded && !A->cuda_ready) {
        if (st->cu.dl_handle) {
            rt_streams_load_opt_sym(st->cu.dl_handle, "cuMemHostAlloc", &A->cuMemHostAlloc);
            rt_streams_load_opt_sym(st->cu.dl_handle, "cuMemFreeHost", &A->cuMemFreeHost);
        }
        if (st->cu.cuStreamCreate && st->cu.cuStreamCreate(&A->copy_stream, 1u) != CUDA_SUCCESS)
            return CK_ERR("ERR_CUDA", "failed to create async checkpoint copy stream"), NULL;
        if (st->cu.cuEventCreate && (st->cu.cuEventCreate(&A->ev_compute, 2u) != CUDA_SUCCESS ||
                                     st->cu.cuEventCreate(&A->ev_d2h, 2u) != CUDA_SUCCESS)) {
            rt_ackpt_drop_events(st, A);
            return CK_ERR("ERR_CUDA", "failed to create async checkpoint events"), NULL;
        }
        A->cuda_ready = true;
    }
    return A;
}

static void rt_ackpt_wait_writer_idle(RtAsyncCkptState *A) {
    pthread_mutex_lock(&A->mu);
    while (A->writer_busy) pthread_cond_wait(&A->cv_done, &A->mu);
    pthread_mutex_unlock(&A->mu);
}

static bool rt_ackpt_alloc_host(RtState *st, RtAsyncCkptState *A, size_t bytes, uint8_t **out, bool *cu) {
    void *p = NULL;
    *cu = st->is_cuda && st->cu.loaded && !st->cu.is_mock && A->cuMemHostAlloc && A->cuMemFreeHost &&
          A->cuMemHostAlloc(&p, bytes, 0u) == CUDA_SUCCESS && p;
    *out = *cu ? p : malloc(bytes);
    return *out != NULL;
}

static void rt_ackpt_free_host(RtAsyncCkptState *A, uint8_t *ptr, bool cu, bool safe, bool blocked) {
    if (!ptr) return;
    if (!cu) free(ptr);
    else if (safe && A->cuMemFreeHost) (void)A->cuMemFreeHost(ptr);
    else if (blocked) (void)rt_cublas_defer_stuck_handle(ptr);
}

static bool rt_ackpt_alloc_pinned(RtState *st, RtAsyncCkptState *A, size_t bytes, char *errcode, char *errbuf, size_t errsz) {
    if (bytes > RT_CKPT_MAX_PINNED_BYTES) return CK_ERR("ERR_INVALID_ARG", "CKPT_ASYNC_INIT pinned_bytes exceeds limit");
    rt_ackpt_wait_writer_idle(A);
    rt_ackpt_free_host(A, A->pinned_buf, A->pinned_is_cu, true, false);
    A->pinned_buf = NULL;
    A->pinned_cap = 0;
    A->pinned_is_cu = false;
    if (bytes && !rt_ackpt_alloc_host(st, A, bytes, &A->pinned_buf, &A->pinned_is_cu))
        return CK_ERR("ERR_OOM", "CKPT_ASYNC_INIT host allocation failed (%zu bytes)", bytes);
    A->pinned_cap = bytes;
    return true;
}

static bool rt_ackpt_ensure_bounce(RtState *st, RtAsyncCkptState *A, char *errcode, char *errbuf, size_t errsz) {
    return A->bounce || rt_ackpt_alloc_host(st, A, RT_CKPT_BOUNCE_BYTES, &A->bounce, &A->bounce_is_cu) ||
           CK_ERR("ERR_OOM", "failed to allocate bounce buffer");
}

static void rt_ackpt_close_reader(RtCkptOpenShard *rd) {
    if (!rd->in_use) return;
    close(rd->fd);
    free(rd->descs);
    free(rd->hash_tab);
    free(rd->chunk_hashes);
    *rd = (RtCkptOpenShard){0};
}

/* A fork child never calls the driver, locks inherited mutexes or releases parent reservations. */
static void rt_ackpt_destroy(RtState *st, bool child) {
    RtAsyncCkptState *A = st ? st->ackpt_state : NULL;
    if (!A) return;
    bool blocked = !child && (st->cu.is_capturing || st->cu.capture_stuck);
    bool safe = !child && st->is_cuda && st->cu.loaded && !st->poisoned && !blocked;
    if (child) {
        A->staging.pref.in_session = false;
        rt_pg_release(&A->job.pref);
        free(A->job.descs);
        if (A->job.data_owned) free(A->job.data);
    } else {
        if (A->thread_started) {
            pthread_mutex_lock(&A->mu);
            A->thread_stop = true;
            pthread_cond_signal(&A->cv_work);
            pthread_mutex_unlock(&A->mu);
            pthread_join(A->writer_tid, NULL);
        }
        pthread_cond_destroy(&A->cv_done);
        pthread_cond_destroy(&A->cv_work);
        pthread_mutex_destroy(&A->mu);
    }
    rt_ackpt_free_staging(&A->staging);
    for (int i = 0; i < RT_CKPT_MAX_OPEN; ++i) rt_ackpt_close_reader(&A->readers[i]);
    rt_ackpt_free_host(A, A->pinned_buf, A->pinned_is_cu, safe, blocked);
    rt_ackpt_free_host(A, A->bounce, A->bounce_is_cu, safe, blocked);
    if (safe) rt_ackpt_drop_events(st, A);
    free(A);
    st->ackpt_state = NULL;
}

static void rt_async_ckpt_shutdown(RtState *st) { rt_ackpt_destroy(st, false); }
static inline void rt_async_ckpt_fork_drop(RtState *st) { rt_ackpt_destroy(st, true); }

static inline bool rt_async_ckpt_fork_check_busy(RtState *st, const pthread_mutex_t *fresh) {
    RtAsyncCkptState *A = st ? (RtAsyncCkptState *)st->ackpt_state : NULL;
    if (!A || !A->mu_init) return false;
    if (pthread_mutex_trylock(&A->mu) == 0) { bool busy = A->writer_busy; pthread_mutex_unlock(&A->mu); return busy; }
    memcpy(&A->mu, fresh, sizeof(*fresh)); return true;
}

static void rt_ackpt_reset_optim_reg(RtState *st, uint64_t handle, bool refresh) {
    if (!st || !st->cu.optim_ctx) return;
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    int64_t i = w8e_ckpt_reset_optim_img(CK_BUF(handle), CK_BUF(cx->states));
    if (i >= 0 && refresh && !st->poisoned && !st->cu.is_capturing)
        (void)rt_optim_refresh_step(st, rt_lookup_any(st, handle), &cx->states[i], NULL, NULL, NULL, 0);
}

static bool rt_ackpt_stage_add_one(RtState *st, RtCkptStaging *sg, const char *name, const uint64_t *it,
                                   char *errcode, char *errbuf, size_t errsz) {
    RtCkptStageReq req;
    uint64_t pin[] = {it[1], sg->n_items, sg->total_data_bytes, it[2], it[3], st->comp_epoch};
    int64_t rc = w8e_ckpt_stage_prep(CK_BUF(st->slots), name, strlen(name), CK_BUF(pin), CK_BUF(req));
    if (rc < 0) return CK_ERR("ERR_INVALID_ARG", rc == -2 ? "CKPT_ASYNC_ADD: tensor name must be 1..63 bytes"
                                                        : "CKPT_ASYNC_ADD: invalid, mmap, or kv_pool tensor handle");
    rc = ckpt_as_stage_plan_add(CK_BUF(req), CK_ARRAY(sg->items, sg->n_items), CK_BUF(*sg->hash_tab));
    if (rc) {
        static const char *const msgs[] = {"invalid tensor descriptor", "tensor limit exceeded",
            "shard_offset + shard_numel exceeds global_numel", "slot byte-size overflow or mismatch",
            "checkpoint byte size exceeds limit", "duplicate tensor name"};
        return CK_ERR("ERR_INVALID_ARG", "CKPT_ASYNC_ADD: %s", msgs[rc <= -2 && rc >= -6 ? -rc - 1 : 0]);
    }
    if (sg->n_items == sg->cap_items) {
        uint64_t gp[2];
        if (w8e_ckpt_stage_descs(NULL, 0, CK_BUF(gp), sg->n_items, sg->cap_items) < 0)
            return CK_ERR("ERR_OOM", "CKPT_ASYNC_ADD: items array overflow");
        RtCkptStageItem *ni = realloc(sg->items, gp[1]);
        if (!ni) return CK_ERR("ERR_OOM", "CKPT_ASYNC_ADD: out of memory");
        sg->items = ni;
        sg->cap_items = (uint32_t)gp[0];
    }
    rc = ckpt_as_stage_fill_item(CK_BUF(req), CK_BUF(sg->items[sg->n_items]), CK_BUF(*sg->hash_tab));
    if (rc <= 0) return CK_ERR("ERR_INTERNAL", "CKPT_ASYNC_ADD: item fill failed");
    sg->total_data_bytes = req.total_data_bytes;
    sg->n_items = (uint32_t)rc;
    return true;
}

static bool rt_ackpt_fence(RtState *st, RtAsyncCkptState *A) {
    return st->cu.cuEventRecord(A->ev_d2h, A->copy_stream) == CUDA_SUCCESS &&
           st->cu.cuEventSynchronize(A->ev_d2h) == CUDA_SUCCESS;
}

static bool rt_ackpt_snapshot_to_host(RtState *st, RtAsyncCkptState *A, RtCkptWriteJob *j,
                                      char *errcode, char *errbuf, size_t errsz) {
    const RtCkptStaging *sg = &A->staging;
    bool async = st->is_cuda && st->cu.loaded && !st->cu.is_mock && A->cuda_ready && A->copy_stream &&
                 st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuStreamWaitEvent && st->cu.cuEventRecord && st->cu.cuEventSynchronize;
    int64_t mode = ckpt_as_snapshot(sg->total_data_bytes, A->pinned_buf ? A->pinned_cap : 0, async);
    if (!mode) return true;
    if (mode < 0) return CK_ERR("ERR_INVALID_ARG", "CKPT_ASYNC_COMMIT: header overflow");
    size_t n = sg->n_items;
    W8eCkptSnapOp stack[64], *ops = n <= 64 ? stack : malloc(n * sizeof(*ops));
    if (!ops) return CK_ERR("ERR_OOM", "CKPT_ASYNC_COMMIT: snapshot plan OOM");
    bool ok = w8e_ckpt_snap_validate(CK_BUF(st->slots), CK_ARRAY(sg->items, n), st->comp_epoch, CK_ARRAY(ops, n)) == (int64_t)n;
    if (!ok) CK_ERR("ERR_INVALID_ARG", "CKPT_ASYNC_COMMIT: handle changed or freed before commit");
    else {
        j->data_owned = mode != 1;
        j->data = j->data_owned ? malloc(sg->total_data_bytes) : A->pinned_buf;
        if (!j->data) ok = CK_ERR("ERR_OOM", "CKPT_ASYNC_COMMIT: host staging malloc failed (%" PRIu64 " bytes)", sg->total_data_bytes);
        else if (async && (st->cu.cuEventRecord(A->ev_compute, st->cu.stream) != CUDA_SUCCESS ||
                           st->cu.cuStreamWaitEvent(A->copy_stream, A->ev_compute, 0u) != CUDA_SUCCESS))
            ok = CK_ERR("ERR_CUDA", "CKPT_ASYNC_COMMIT: copy-stream event ordering failed");
        else if (mode == 3) ok = rt_ackpt_ensure_bounce(st, A, errcode, errbuf, errsz);
        else if (!async && st->is_cuda && rt_cuda_sync(st) != CUDA_SUCCESS)
            ok = CK_ERR("ERR_CUDA", "CKPT_ASYNC_COMMIT: stream sync failed");
    }
    bool pending = false;
    for (size_t i = 0; ok && i < n; ++i) {
        size_t rem = ops[i].nbytes;
        if (!rem) continue;
        uint8_t *dst = j->data + ops[i].dst_off;
        CUdeviceptr src = ops[i].src_ptr;
        if (!ops[i].is_cuda) memcpy(dst, (const void *)(uintptr_t)src, rem);
        else if (!async) {
            if (rt_cu_dtoh(st, dst, src, rem) != CUDA_SUCCESS) ok = CK_ERR("ERR_CUDA", "CKPT_ASYNC_COMMIT: D2H copy failed");
        } else if (mode == 1) {
            CUresult r = st->cu.cuMemcpyDtoHAsync_v2(dst, src, rem, A->copy_stream);
            if (r != CUDA_SUCCESS) ok = CK_ERR("ERR_CUDA", "CKPT_ASYNC_COMMIT: cuMemcpyDtoHAsync failed (%d)", (int)r);
            else pending = true;
        } else while (rem) {
            size_t ch = rem < RT_CKPT_BOUNCE_BYTES ? rem : RT_CKPT_BOUNCE_BYTES;
            pending = st->cu.cuMemcpyDtoHAsync_v2(A->bounce, src, ch, A->copy_stream) == CUDA_SUCCESS;
            if (!pending || !rt_ackpt_fence(st, A)) {
                ok = CK_ERR("ERR_CUDA", "CKPT_ASYNC_COMMIT: chunked D2H failed");
                break;
            }
            pending = false;
            memcpy(dst, A->bounce, ch);
            dst += ch;
            src += ch;
            rem -= ch;
        }
    }
    if (ok && async && mode == 1 && !rt_ackpt_fence(st, A))
        ok = CK_ERR("ERR_CUDA", "CKPT_ASYNC_COMMIT: D2H copy event sync failed");
    if (!ok && pending && (!st->cu.cuStreamSynchronize || st->cu.cuStreamSynchronize(A->copy_stream) != CUDA_SUCCESS)) {
        st->poisoned = true; /* The queued copy may still write to the staging buffer. */
        CK_ERR("ERR_SESSION_POISONED", "CKPT_ASYNC_COMMIT: copy stream did not drain after a failed snapshot");
    }
    if (ops != stack) free(ops);
    return ok;
}

static bool rt_ackpt_pread_all(int fd, void *buf, size_t n, off_t file_off) {
    for (size_t got = 0; got < n;) {
        ssize_t r = pread(fd, (uint8_t *)buf + got, n - got, file_off + (off_t)got);
        if (r < 0 && errno == EINTR) continue;
        if (r <= 0) return false;
        got += (size_t)r;
    }
    return true;
}

/* Keep the prior guards until the whole new set and the shard digest have passed. */
static bool rt_ackpt_verify_reader(RtCkptOpenShard *rd, char *errcode, char *errbuf, size_t errsz) {
    uint64_t plan[5], rem = rd->hdr.total_data_bytes;
    if (w8e_ckpt_io_plan(NULL, 0, 0, rem, 0, 0, 0, 0, 0, CK_BUF(plan)) < 0)
        return CK_ERR("ERR_OOM", "CKPT_LOAD_VERIFY: OOM");
    uint64_t *ch = plan[0] ? malloc(plan[1]) : NULL;
    uint8_t *tmp = malloc(RT_CKPT_VERIFY_CHUNK);
    if (!tmp || (plan[0] && !ch)) return free(tmp), free(ch), CK_ERR("ERR_OOM", "CKPT_LOAD_VERIFY: OOM");
    uint64_t h = rt_ackpt_prefix(&rd->hdr, rd->descs);
    for (uint64_t pos = rd->data_file_offset, i = 0; rem; ++i) {
        size_t n = rem < RT_CKPT_VERIFY_CHUNK ? rem : RT_CKPT_VERIFY_CHUNK;
        if (!rt_ackpt_pread_all(rd->fd, tmp, n, (off_t)pos)) break;
        h = (uint64_t)ckpt_as_verify_chunk(tmp, n, h, CK_BUF(ch[i]));
        pos += n;
        rem -= n;
    }
    free(tmp);
    if (rem || h != rd->hdr.payload_hash)
        return free(ch), CK_ERR("ERR_IO", rem ? "CKPT_LOAD_VERIFY: read failed" : "CKPT_LOAD_VERIFY: checksum mismatch");
    free(rd->chunk_hashes);
    rd->chunk_hashes = ch;
    rd->n_chunks = plan[0];
    rd->verified = true;
    return true;
}

/* Verify every overlapping chunk in private scratch before exposing its requested bytes. */
static const char *rt_ackpt_read_window(RtCkptOpenShard *rd, uint8_t *tmp, uint8_t *dst, size_t n, uint64_t pos) {
    for (size_t done = 0; done < n;) {
        uint64_t p[5];
        if (w8e_ckpt_io_plan(NULL, 0, 1, pos, rd->data_file_offset, rd->hdr.total_data_bytes, rd->n_chunks, done, n, CK_BUF(p)) < 0)
            return "chunk index OOB";
        if (!rt_ackpt_pread_all(rd->fd, tmp, p[2], (off_t)p[1])) return "pread failed";
        if ((uint64_t)ckpt_as_hash_update(tmp, p[2], (int64_t)14695981039346656037ULL) != rd->chunk_hashes[p[0]])
            return "checkpoint modified after verification (TOCTOU)";
        memcpy(dst + done, tmp + p[3], p[4]);
        done += p[4];
    }
    return NULL;
}

static bool rt_ackpt_load_slice_one(RtState *st, RtAsyncCkptState *A, RtCkptOpenShard *rd, const char *name,
                                    const uint64_t *it, char *errcode, char *errbuf, size_t errsz) {
    if (!rd->verified && !rt_ackpt_verify_reader(rd, errcode, errbuf, errsz)) return false;
    uint64_t s[5], dst = it[1];
    if (w8e_ckpt_io_plan(CK_BUF(st->slots), 4, dst, st->comp_epoch, 0, 0, 0, 0, CK_BUF(s)) < 0)
        return CK_ERR("ERR_INVALID_ARG", "CKPT_LOAD_SLICE: invalid, mmap, or kv_pool destination handle");
    RtCkptSlicePlan pl;
    if (ckpt_as_slice_req(CK_BUF(pl), name, strlen(name), CK_BUF(s), CK_ARRAY(it, 5), rd->data_file_offset))
        return CK_ERR("ERR_INVALID_ARG", "CKPT_LOAD_SLICE: tensor '%s' not found in shard", name);
    int64_t rc = ckpt_as_plan_slice(CK_BUF(pl), CK_ARRAY(rd->descs, rd->hdr.n_tensors), CK_BUF(*rd->hash_tab));
    if (rc) {
        static const char *const msgs[] = {"byte offset overflow", "not found in shard", "dtype mismatch",
                                           "whole-tensor size mismatch", "slice bounds overflow"};
        return CK_ERR("ERR_INVALID_ARG", "CKPT_LOAD_SLICE: %s for '%s'", msgs[rc >= -4 && rc < 0 ? -rc : 0], name);
    }
    if (!pl.copy_bytes) return true;
    if (s[3] && !rt_ackpt_ensure_bounce(st, A, errcode, errbuf, errsz)) return false;
    if (!s[3] && !s[4]) return CK_ERR("ERR_INVALID_ARG", "CKPT_LOAD_SLICE: missing host buffer for '%s'", name);
    /* Invalidate before the first write: even a failed transfer may have changed the destination. */
    if (s[3]) rt_ackpt_reset_optim_reg(st, dst, false);
    else rt_wpack_invalidate_slot(st, dst, (void *)(uintptr_t)s[4]);
    uint8_t *tmp = malloc(RT_CKPT_VERIFY_CHUNK);
    if (!tmp) return CK_ERR("ERR_OOM", "CKPT_LOAD_SLICE: OOM");
    bool async = st->cu.cuMemcpyHtoDAsync_v2 && !st->cu.is_mock;
    for (size_t off = 0; off < pl.copy_bytes;) {
        size_t n = pl.copy_bytes - off;
        if (s[3] && n > RT_CKPT_BOUNCE_BYTES) n = RT_CKPT_BOUNCE_BYTES;
        CUdeviceptr ptr = s[4] + pl.dst_boff + off;
        const char *err = rt_ackpt_read_window(rd, tmp, s[3] ? A->bounce : (uint8_t *)(uintptr_t)ptr, n, pl.file_pos + off);
        if (err) return free(tmp), CK_ERR("ERR_IO", "CKPT_LOAD_SLICE: %s for '%s'", err, name);
        if (!s[3]) return free(tmp), true;
        CUresult r = async ? st->cu.cuMemcpyHtoDAsync_v2(ptr, A->bounce, n, st->cu.stream) : rt_cu_htod(st, ptr, A->bounce, n);
        if (r != CUDA_SUCCESS) return free(tmp), CK_ERR("ERR_CUDA", "CKPT_LOAD_SLICE: H2D copy failed (%d)", (int)r);
        if (async && rt_cuda_sync(st) != CUDA_SUCCESS)
            return free(tmp), CK_ERR(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA", "CKPT_LOAD_SLICE: stream sync failed");
        off += n;
    }
    free(tmp);
    rt_ackpt_reset_optim_reg(st, dst, true);
    return !st->poisoned || CK_ERR("ERR_SESSION_POISONED", "CKPT_LOAD_SLICE: optimizer state refresh failed");
}

#define ACKPT_ERR(...) (CK_ERR(__VA_ARGS__), -1)

static int rt_ackpt_parse_verb(char **toks, int ntoks, uint64_t va[256]) {
    uint8_t flat[260 * 24];
    W8eCkptSpan sp[260];
    uint32_t pos = 0;
    if (ntoks < 3 || ntoks > 260) return -1;
    for (int i = 0; i < ntoks; ++i) {
        const char *s = toks[i] ? toks[i] : "";
        size_t len = strnlen(s, 25);
        if (len > 24) { s = "!"; len = 1; }
        memcpy(flat + pos, s, len);
        sp[i] = (W8eCkptSpan){pos, (uint32_t)len};
        pos += (uint32_t)len;
    }
    return (int)w8e_ckpt_parse_verb_args(flat, pos, CK_ARRAY(sp, ntoks), va, 2048);
}

static void rt_ackpt_fmt_int(char *payload, size_t payload_sz, uint64_t op, uint64_t a0, uint64_t a1, uint64_t a2,
                             uint64_t a3, uint64_t a4, uint64_t a5) {
    uint64_t io[7] = {op, a0, a1, a2, a3, a4, a5};
    (void)w8e_ckpt_fmt_reply(CK_BUF(io), payload, payload_sz);
}

static int rt_ackpt_dispatch_dist(RtState *st, int64_t vid, int vrc, const uint64_t *va, char **toks,
                                  char *payload, size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    if (vid == 1) { /* DIST_SET_TIMEOUT */
        RtDistGroup *pg = rt_dist_get_group((int)(int64_t)va[2], errcode, errbuf, errsz);
        if (!pg) return -1;
        pg->timeout_ms = (int)(int64_t)va[3];
        rt_ackpt_fmt_int(payload, payload_sz, 0, (uint64_t)pg->timeout_ms, 0, 0, 0, 0, 0);
        return 1;
    }
    if (vid == 2) { /* DIST_WATCHDOG_CHECK */
        int pg_id = (int)(int64_t)va[2];
        RtDistGroup *pg = &g_dist_groups[pg_id];
        bool live = rt_dist_group_live(pg_id);
        ncclResult_t ae = ncclSuccess;
        if (live && !pg->aborted && pg->is_nccl && pg->nccl_comm && g_nccl.ncclCommGetAsyncError &&
            g_nccl.ncclCommGetAsyncError(pg->nccl_comm, &ae) == ncclSuccess && ae != ncclSuccess)
            snprintf(payload, payload_sz, "async_err %d", (int)ae);
        else snprintf(payload, payload_sz, "%s", !live ? "inactive" : pg->aborted ? "aborted" : "healthy");
        return 1;
    }
    if (vid == 3) { /* DIST_ABORT_EPOCH */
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
        int pg_id = (int)(int64_t)va[2], root = (int)(int64_t)va[3], n = (int)(int64_t)va[4];
        RtDistGroup *pg = rt_p2p_group(st, pg_id, errcode, errbuf, errsz);
        if (!pg) return -1;
        if (root < 0 || root >= pg->world_size)
            return ACKPT_ERR("ERR_INVALID_ARG", "NCCL_BCAST_BATCH: root rank %d out of range [0, %d)", root, pg->world_size);
        const uint64_t *hs = va + 16;
        int parsed_n = (vrc <= -1000) ? (-vrc - 1000) : n;
        uint64_t bres[2 + RT_CKPT_MAX_BATCH_BCAST * 2];
        if (parsed_n > 0) {
            int64_t sr = w8e_ckpt_bcast_sum_slots(CK_BUF(st->slots), CK_ARRAY(hs, (size_t)parsed_n), parsed_n, st->comp_epoch, CK_BUF(bres));
            if (sr == -1000) return ACKPT_ERR("ERR_INVALID_ARG", "NCCL_BCAST_BATCH: byte count overflow");
            if (sr < 0) return ACKPT_ERR("ERR_INVALID_ARG", "NCCL_BCAST_BATCH: handle %d is not a live CUDA slot", (int)(-sr - 1));
        }
        if (vrc <= -1000) return ACKPT_ERR("ERR_PARSE", "NCCL_BCAST_BATCH: invalid handle at %d", -vrc - 1000);
        if (!g_nccl.ncclBroadcast || !g_nccl_p2p.ncclGroupStart || !g_nccl_p2p.ncclGroupEnd ||
            !g_nccl_p2p.cuStreamQuery || !g_nccl_p2p.ncclCommAbort)
            return ACKPT_ERR("ERR_UNSUPPORTED", "NCCL_BCAST_BATCH: NCCL broadcast/group/bounded-abort symbols unavailable");
        double t0 = rt_ackpt_now_ms();
        rt_nccl_mark_launch(st);
        if (g_nccl_p2p.ncclGroupStart() != ncclSuccess) {
            rt_nccl_abort_comm(pg);
            return ACKPT_ERR("ERR_DIST_NCCL", "NCCL_BCAST_BATCH: ncclGroupStart failed");
        }
        bool ok = true;
        for (int i = 0; i < n && ok; ++i) if (bres[2 + i * 2 + 1]) {
            void *p = (void *)(uintptr_t)bres[2 + i * 2];
            ok = g_nccl.ncclBroadcast(p, p, (size_t)bres[2 + i * 2 + 1], ncclUint8, root, pg->nccl_comm, st->cu.stream) == ncclSuccess;
        }
        bool end_ok = (g_nccl_p2p.ncclGroupEnd() == ncclSuccess);
        bool waited = ok && end_ok && rt_nccl_wait(st, pg, "NCCL_BCAST_BATCH", errcode, errbuf, errsz);
        if (!ok || !end_ok) rt_nccl_abort_drain(st, pg);
        for (int i = 0; i < n; ++i) rt_ackpt_reset_optim_reg(st, hs[i], waited);
        if (!ok || !end_ok)
            return ACKPT_ERR(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL", "NCCL_BCAST_BATCH: grouped ncclBroadcast failed");
        if (!waited) return -1;
        if (st->poisoned) return ACKPT_ERR("ERR_SESSION_POISONED", "NCCL_BCAST_BATCH: optimizer state refresh failed");
        snprintf(payload, payload_sz, "%" PRIu64 " %.3f", bres[0], rt_ackpt_now_ms() - t0);
        return 1;
    }
    if (!rt_cuda_ensure_optim_mod(st, errcode, errbuf, errsz)) return -1;
    RtOptimStateReg *reg = NULL;
    RtSlot *s = rt_optim_state_slot(st, toks[3], &reg, errcode, errbuf, errsz);
    if (!s || !reg) return -1;
    RtOptimStateImg img;
    if (!rt_optim_state_io(st, s, &img, false, errcode, errbuf, errsz)) return -1;
    RtOptimStateReg next_reg = *reg;
    if (w8e_ckpt_reset_optim_img(CK_BUF(img), CK_BUF(next_reg)) != 1)
        return ACKPT_ERR("ERR_INVALID_ARG", "CKPT_OPTIM_RESET_ROUND: optimizer image reset failed");
    if (!rt_optim_state_io(st, s, &img, true, errcode, errbuf, errsz)) return -1;
    *reg = next_reg;
    snprintf(payload, payload_sz, "%.0f", (double)img.step);
    return 1;
}

static int rt_ackpt_dispatch_commit(RtState *st, RtAsyncCkptState *A, char *payload, size_t payload_sz,
                                    char *errcode, char *errbuf, size_t errsz) {
    rt_ackpt_wait_writer_idle(A);
    RtCkptStaging *sg = &A->staging;
    bool sync = sg->sync_mode;
    RtCkptWriteJob j = {.job_id = sg->job_id, .pref = sg->pref};
    uint64_t hp[] = {sg->n_items, sg->total_data_bytes, sg->step, sg->rank, sg->world_size, sg->do_fsync};
    int64_t size = ckpt_as_init_header(CK_BUF(j.hdr), CK_BUF(hp));
    if (size < 0) return rt_ackpt_free_staging(sg), ACKPT_ERR("ERR_INVALID_ARG", "CKPT_ASYNC_COMMIT: header overflow");
    j.file_bytes = (uint64_t)size;
    if (sg->n_items) {
        size_t bytes = sg->n_items * sizeof(*j.descs);
        j.descs = malloc(bytes);
        if (!j.descs || w8e_ckpt_stage_descs(CK_ARRAY(sg->items, sg->n_items), j.descs, bytes, sg->n_items, -1) < 0) {
            CK_ERR("ERR_OOM", "CKPT_ASYNC_COMMIT: descriptor allocation failed");
            goto fail;
        }
    }
    double start = rt_ackpt_now_ms();
    if (!rt_ackpt_snapshot_to_host(st, A, &j, errcode, errbuf, errsz)) goto fail;
    j.snap_ms = rt_ackpt_now_ms() - start;
    if (!sync && !A->thread_started) {
        if (pthread_create(&A->writer_tid, NULL, rt_ackpt_writer_main, A)) {
            CK_ERR("ERR_INTERNAL", "failed to spawn async checkpoint writer thread");
            goto fail;
        }
        A->thread_started = true;
    }
    /* Transfer both dirfd and reservation only after the last fallible preparation. */
    sg->pref = (RtPathRef){.dirfd = -1};
    rt_ackpt_free_staging(sg);
    if (sync) {
        const char *err = rt_ackpt_run(A, &j, NULL);
        pthread_mutex_unlock(&A->mu);
        if (err) return ACKPT_ERR("ERR_IO", "CKPT_ASYNC_COMMIT (sync): %s", err);
    } else {
        pthread_mutex_lock(&A->mu);
        rt_ackpt_publish(A, &j);
        A->job = j;
        A->writer_busy = A->has_work = true;
        pthread_cond_signal(&A->cv_work);
        pthread_mutex_unlock(&A->mu);
    }
    snprintf(payload, payload_sz, "%" PRIu64 " %" PRIu64 " %.3f %.3f", j.job_id, j.file_bytes, j.snap_ms, sync ? A->last_disk_ms : 0.0);
    return 1;
fail:
    if (j.data_owned) free(j.data);
    free(j.descs);
    rt_ackpt_free_staging(sg);
    return -1;
}

static int rt_ackpt_begin(RtState *st, RtAsyncCkptState *A, const uint64_t *va, const char *path,
                          char *payload, size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    if (A->staging.hash_tab) return ACKPT_ERR("ERR_INVALID_ARG", "CKPT_ASYNC_BEGIN: another checkpoint job is already staging");
    RtPathRef p;
    const char *code = NULL, *msg = NULL;
    if (!rt_pg_resolve(st, path, true, &p, &code, &msg))
        return ACKPT_ERR(code ? code : "ERR_INVALID_ARG", "%s", msg ? msg : RT_PG_MSG_POLICY);
    if (rt_ackpt_target(&p, false)) return rt_pg_release(&p), ACKPT_ERR("ERR_INVALID_ARG", "%s", RT_PG_MSG_REPLACE);
    if (p.in_session) {
        pthread_mutex_lock(&g_rt_pg_sess_mu);
        bool full = rt_pg_owner_quota_full_locked(p.owner, p.leaf);
        bool ok = !full && rt_pg_reserve_session_locked(p.owner, p.leaf);
        pthread_mutex_unlock(&g_rt_pg_sess_mu);
        if (!ok) return rt_pg_release(&p), ACKPT_ERR(full ? "ERR_INVALID_ARG" : "ERR_OOM", "%s",
            full ? "too many files in the session directory (64)" : "CKPT_ASYNC_BEGIN: out of memory tracking session directory files");
    }
    RtCkptIndex *ht = calloc(1, sizeof(*ht));
    if (!ht) {
        if (p.in_session) rt_pg_release_session_reservation(p.owner, p.leaf);
        return rt_pg_release(&p), ACKPT_ERR("ERR_OOM", "CKPT_ASYNC_BEGIN: hash table allocation failed");
    }
    uint64_t jid = ++A->next_job_id, salt[] = {(uintptr_t)ht, va[2], 0};
    (void)w8e_ckpt_stage_descs(NULL, 0, CK_BUF(salt), jid, -2);
    ht->salt = salt[0];
    A->staging = (RtCkptStaging){.job_id = jid, .step = va[2], .rank = (uint32_t)va[3], .world_size = (uint32_t)va[4],
        .sync_mode = va[5] != 0, .do_fsync = va[6] != 0, .pref = p, .hash_tab = ht};
    rt_ackpt_fmt_int(payload, payload_sz, 0, jid, 0, 0, 0, 0, 0);
    return 1;
}

static int rt_ackpt_status(RtAsyncCkptState *A, int64_t vid, const uint64_t *va, char *payload, size_t payload_sz,
                           char *errcode, char *errbuf, size_t errsz) {
    static const char *const states[] = {"none", "staging", "writing", "done", "error"};
    pthread_mutex_lock(&A->mu);
    if (vid == 14) {
        snprintf(payload, payload_sz, "%zu %d %" PRIu64 " %d %.3f %.3f", A->pinned_cap, A->pinned_is_cu,
                 A->total_jobs, A->writer_busy, A->last_snap_ms, A->last_disk_ms);
        pthread_mutex_unlock(&A->mu);
        return 1;
    }
    RtCkptJobRecord *rec = rt_ackpt_find_rec_locked(A, va[2]);
    int ms = vid == 13 ? (int)va[3] : 0;
    struct timespec dl;
    if (rec && ms) {
        uint64_t d[5] = {0};
        clock_gettime(CLOCK_REALTIME, &dl);
        (void)w8e_ckpt_io_plan(NULL, 0, 2, dl.tv_sec, dl.tv_nsec, ms, 0, 0, 0, CK_BUF(d));
        dl = (struct timespec){.tv_sec = (time_t)d[0], .tv_nsec = (long)d[1]};
    }
    while (vid == 13 && rec && rec->state == RT_CKPT_ST_WRITING) {
        int r = ms ? pthread_cond_timedwait(&A->cv_done, &A->mu, &dl) : pthread_cond_wait(&A->cv_done, &A->mu);
        if (r == ETIMEDOUT) return pthread_mutex_unlock(&A->mu), ACKPT_ERR("ERR_TIMEOUT", "CKPT_ASYNC_WAIT timed out after %d ms", ms);
        rec = rt_ackpt_find_rec_locked(A, va[2]);
    }
    if (!rec) return pthread_mutex_unlock(&A->mu), ACKPT_ERR("ERR_INVALID_ARG", "unknown job_id");
    RtCkptJobRecord s = *rec;
    pthread_mutex_unlock(&A->mu);
    if (vid == 13 && s.error) return ACKPT_ERR("ERR_IO", "CKPT_ASYNC_WAIT failed: %s", s.error);
    if (vid == 13) snprintf(payload, payload_sz, "%s %" PRIu64 " %.3f %.3f", states[s.state], s.total_bytes, s.snap_ms, s.disk_ms);
    else snprintf(payload, payload_sz, "%s %" PRIu64 " %" PRIu64 " %.3f %.3f", states[s.state], s.bytes_written, s.total_bytes, s.snap_ms, s.disk_ms);
    return 1;
}

static int rt_ackpt_open(RtState *st, RtAsyncCkptState *A, const char *path, char *payload, size_t payload_sz,
                         char *errcode, char *errbuf, size_t errsz) {
    uint64_t scratch[5];
    int64_t lid = w8e_ckpt_io_plan(CK_BUF(A->readers), 3, RT_CKPT_MAX_OPEN, sizeof(*A->readers), 0, 0, 0, 0, CK_BUF(scratch));
    if (lid < 0) return ACKPT_ERR("ERR_OOM", "CKPT_LOAD_OPEN: too many open shards");
    RtPathRef p;
    const char *code = NULL, *msg = NULL;
    if (!rt_pg_resolve(st, path, false, &p, &code, &msg))
        return ACKPT_ERR(code ? code : "ERR_INVALID_ARG", "%s", msg ? msg : RT_PG_MSG_POLICY);
    RtCkptOpenShard rd = {.in_use = true, .fd = rt_pg_open_read(&p)};
    rt_pg_release(&p);
    if (rd.fd < 0) return ACKPT_ERR("ERR_IO", "%s", RT_PG_MSG_OPEN);
    struct stat sb;
    RtCkptHeader *h = &rd.hdr;
    if (fstat(rd.fd, &sb) || !S_ISREG(sb.st_mode) || sb.st_size < (off_t)sizeof(*h))
        return rt_ackpt_close_reader(&rd), ACKPT_ERR("ERR_IO", "CKPT_LOAD_OPEN: not a valid checkpoint regular file");
    int64_t rc = rt_ackpt_pread_all(rd.fd, h, sizeof(*h), 0)
        ? ckpt_as_validate_header(CK_BUF(*h), sb.st_size, CK_BUF(rd.data_file_offset)) : -1;
    if (rc) return rt_ackpt_close_reader(&rd), ACKPT_ERR("ERR_INVALID_ARG", "CKPT_LOAD_OPEN: %s",
        rc == -2 ? "checkpoint file size mismatch or truncated" : "bad checkpoint header");
    size_t bytes = rd.data_file_offset - sizeof(*h);
    rd.descs = bytes ? malloc(bytes) : NULL;
    rd.hash_tab = calloc(1, sizeof(*rd.hash_tab));
    if ((bytes && !rd.descs) || !rd.hash_tab) return rt_ackpt_close_reader(&rd), ACKPT_ERR("ERR_OOM", "CKPT_LOAD_OPEN: OOM");
    rd.hash_tab->salt = h->payload_hash ^ (uintptr_t)rd.hash_tab ^ h->step ^ (uint64_t)sb.st_ino;
    if (!rt_ackpt_pread_all(rd.fd, rd.descs, bytes, sizeof(*h)))
        return rt_ackpt_close_reader(&rd), ACKPT_ERR("ERR_IO", "CKPT_LOAD_OPEN: failed reading tensor descriptors");
    rc = ckpt_as_validate_and_index_descs(CK_ARRAY(rd.descs, h->n_tensors), CK_BUF(*rd.hash_tab), h->n_tensors, h->total_data_bytes);
    if (rc) return rt_ackpt_close_reader(&rd), ACKPT_ERR("ERR_INVALID_ARG", "CKPT_LOAD_OPEN: %s",
        rc <= -300000 ? "duplicate tensor name" : rc <= -200000 ? "corrupt descriptor" : "unterminated tensor name");
    A->readers[lid] = rd;
    rt_ackpt_fmt_int(payload, payload_sz, 3, lid, h->step, h->rank, h->world_size, h->n_tensors, h->total_data_bytes);
    return 1;
}

RT_NOINLINE static int rt_cuda_async_ckpt_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                                       char *payload, size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    int64_t vid = ckpt_as_verb_id(verb, strlen(verb));
    if (vid <= 0) return 0;
    payload[0] = '\0';
    if (st->poisoned) return ACKPT_ERR("ERR_SESSION_POISONED", "%s refused: session is poisoned", verb);
    if (st->is_cuda && st->cu.is_capturing) return ACKPT_ERR("ERR_INVALID_ARG", "%s is not allowed during CUDA Graph capture", verb);
    uint64_t va[256]; /* 16 header words, then batch items. The parser sets every item it accepts. */
    memset(va, 0, 128);
    va[0] = (uint64_t)vid;
    va[1] = (uint64_t)ntoks;
    int rc = rt_ackpt_parse_verb(toks, ntoks, va);
    if (rc == -1 && vid != 8 && vid != 16 && vid != 19) return ACKPT_ERR("ERR_PARSE", "invalid arguments for checkpoint/dist verb");
    if (vid <= 5) return rt_ackpt_dispatch_dist(st, vid, rc, va, toks, payload, payload_sz, errcode, errbuf, errsz);
    RtAsyncCkptState *A = rt_ackpt_ensure_init(st, errcode, errbuf, errsz);
    if (!A) return -1;
    if (vid == 6) {
        if (!rt_ackpt_alloc_pinned(st, A, va[2], errcode, errbuf, errsz)) return -1;
        rt_ackpt_fmt_int(payload, payload_sz, 1, A->pinned_cap, A->pinned_is_cu, 0, 0, 0, 0);
        return 1;
    }
    if (vid == 7) return rt_ackpt_begin(st, A, va, toks[3], payload, payload_sz, errcode, errbuf, errsz);
    if (vid >= 12 && vid <= 14) return rt_ackpt_status(A, vid, va, payload, payload_sz, errcode, errbuf, errsz);
    if (vid == 15) return rt_ackpt_open(st, A, toks[3], payload, payload_sz, errcode, errbuf, errsz);
    RtCkptStaging *sg = &A->staging;
    int64_t count = ckpt_as_route(CK_BUF(va), rc, sg->hash_tab != NULL, sg->job_id);
    RtCkptOpenShard *rd = NULL;
    if (vid < 12) {
        if (count < 0) return ACKPT_ERR("ERR_INVALID_ARG", "%s: no matching staging job", vid == 10 ? "CKPT_ASYNC_ADD" : verb);
        if (vid == 8) return rt_ackpt_free_staging(sg), 1;
        if (vid == 11) return rt_ackpt_dispatch_commit(st, A, payload, payload_sz, errcode, errbuf, errsz);
    } else {
        if (count < 0 || !A->readers[va[2]].in_use)
            return ACKPT_ERR((vid == 17 || vid == 18) ? "ERR_PARSE" : "ERR_INVALID_ARG", "invalid checkpoint shard id or arguments");
        rd = &A->readers[va[2]];
        if (vid == 19) return rt_ackpt_close_reader(rd), 1;
        if (vid == 16) {
            if (!rt_ackpt_verify_reader(rd, errcode, errbuf, errsz)) return -1;
            rt_ackpt_fmt_int(payload, payload_sz, 2, rd->hdr.total_data_bytes, 0, 0, 0, 0, 0);
            return 1;
        }
    }
    for (int64_t i = 0; i < count; ++i) {
        const uint64_t *it = va + 16 + i * (rd ? 5 : 4);
        if (!(rd ? rt_ackpt_load_slice_one(st, A, rd, toks[it[0]], it, errcode, errbuf, errsz)
                 : rt_ackpt_stage_add_one(st, sg, toks[it[0]], it, errcode, errbuf, errsz))) return -1;
    }
    if (rc) return ACKPT_ERR("ERR_PARSE", "%s: invalid numeric arg at item %d", verb, (int)count);
    if (vid == 10 || vid == 18) rt_ackpt_fmt_int(payload, payload_sz, 0, rd ? va[3] : sg->n_items, 0, 0, 0, 0, 0);
    return 1;
}
#undef ACKPT_ERR
#undef CK_ERR
#undef CK_ARRAY
#undef CK_AT
#undef CK_BUF
#endif /* ALIEN_ML_RT_CUDA_ASYNC_CKPT_H */
