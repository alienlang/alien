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
#ifndef ALIEN_ML_HAVE_W8E_IO_CKPT_LEAVES
#error "ext/ml/rt_cuda_async_ckpt.h requires -DALIEN_ML_HAVE_W8E_IO_CKPT_LEAVES + rt_w8e_io_ckpt_leaves_{a,b,c}.o"
#endif

typedef struct {
    uint32_t off, slen;
} W8eCkptSpan;
typedef struct {
    uint64_t is_cuda, src_ptr, dst_off, nbytes;
} W8eCkptSnapOp;
_Static_assert(sizeof(W8eCkptSpan) == 8 && offsetof(W8eCkptSpan, off) == 0 && offsetof(W8eCkptSpan, slen) == 4 &&
               sizeof(W8eCkptSnapOp) == 32 && offsetof(W8eCkptSnapOp, is_cuda) == 0 &&
               offsetof(W8eCkptSnapOp, src_ptr) == 8 && offsetof(W8eCkptSnapOp, dst_off) == 16 &&
               offsetof(W8eCkptSnapOp, nbytes) == 24, "W8eCkpt ABI");
_Static_assert(sizeof(RtSlot) == 224 && RT_MAX_SLOTS == 32768 && RT_HANDLE_SLOT_BITS == 15 &&
               offsetof(RtSlot, in_use) == 0 && offsetof(RtSlot, gen) == 8 && offsetof(RtSlot, dtype) == 20 &&
               offsetof(RtSlot, numel) == 24 && offsetof(RtSlot, nbytes) == 32 && offsetof(RtSlot, is_cuda) == 48 &&
               offsetof(RtSlot, is_kv_pool) == 49 && offsetof(RtSlot, is_mmap) == 52 &&
               offsetof(RtSlot, host_ptr) == 96 && offsetof(RtSlot, dev_ptr) == 104 &&
               offsetof(RtSlot, last_use_epoch) == 160, "RtSlot ABI for W8E async_ckpt leaves");
_Static_assert(offsetof(RtCkptStageReq, n_items) == 0 && offsetof(RtCkptStageReq, total_data_bytes) == 8 &&
               offsetof(RtCkptStageReq, handle) == 16 && offsetof(RtCkptStageReq, slot_dtype) == 24 &&
               offsetof(RtCkptStageReq, slot_numel) == 32 && offsetof(RtCkptStageReq, slot_nbytes) == 40 &&
               offsetof(RtCkptStageReq, global_numel) == 48 && offsetof(RtCkptStageReq, shard_offset) == 56 &&
               offsetof(RtCkptStageReq, hash_slot) == 64 && offsetof(RtCkptStageReq, out_data_off) == 72 &&
               offsetof(RtCkptStageReq, name_len) == 80 && offsetof(RtCkptStageReq, name) == 88,
               "RtCkptStageReq offsets for w8e_ckpt_stage_prep");
_Static_assert(offsetof(RtCkptStageItem, desc) + offsetof(RtCkptTensorDesc, data_offset) == 104 &&
               offsetof(RtCkptStageItem, desc) + offsetof(RtCkptTensorDesc, nbytes) == 112 &&
               RT_CKPT_MAX_TENSORS == 16384u && RT_CKPT_MAX_OPEN == 32 && RT_OPTIM_MAX_STATES == 64 &&
               RT_CKPT_VERIFY_CHUNK == 65536u && RT_CKPT_MAX_BATCH_BCAST == 240 &&
               RT_MAX_DIST_GROUPS == 16, "W8eCkpt constants pin");
_Static_assert(sizeof(RtOptimStateImg) == 256 && offsetof(RtOptimStateImg, acc_sq) == 0 &&
               offsetof(RtOptimStateImg, acc_inf) == 8 && offsetof(RtOptimStateImg, norm_ticket) == 12 &&
               sizeof(RtOptimStateReg) == 40 && offsetof(RtOptimStateReg, norm_round) == 8 &&
               offsetof(RtOptimStateReg, adv_round) == 16 && offsetof(RtOptimStateReg, step_ub) == 24 &&
               offsetof(RtOptimStateReg, norm_pending) == 32 && offsetof(RtOptimStateReg, step_exact) == 33,
               "RtOptimStateImg/Reg ABI pin");
extern int64_t w8e_ckpt_parse_verb_args(const uint8_t *flat, int64_t flat_len, const uint8_t *spans, int64_t spans_len,
                                        uint8_t *out, int64_t out_len);
extern int64_t w8e_ckpt_bcast_sum_slots(uint8_t *st_slots, int64_t slen, const uint8_t *hs, int64_t hlen, int64_t n,
                                        int64_t comp_epoch, uint8_t *out, int64_t olen);
extern int64_t w8e_ckpt_stage_descs(const uint8_t *items, int64_t ilen, uint8_t *out, int64_t olen, int64_t n_items,
                                    int64_t cap_or_mode);
extern int64_t w8e_ckpt_snap_validate(uint8_t *st_slots, int64_t slen, const uint8_t *items, int64_t ilen,
                                      int64_t comp_epoch, uint8_t *ops_out, int64_t olen);
extern int64_t w8e_ckpt_io_plan(uint8_t *readers, int64_t rlen, int64_t op, int64_t a0, int64_t a1, int64_t a2,
                                int64_t a3, int64_t a4, int64_t a5, uint8_t *out, int64_t olen);
extern int64_t w8e_ckpt_reset_optim_img(uint8_t *img, int64_t ilen, uint8_t *reg, int64_t rlen);
extern int64_t w8e_ckpt_stage_prep(uint8_t *st_slots, int64_t slen, const uint8_t *name, int64_t nlen,
                                   const uint8_t *in, int64_t ilen, uint8_t *req_out, int64_t rlen);
extern int64_t w8e_ckpt_fmt_reply(const uint8_t *io, int64_t ilen, uint8_t *payload, int64_t plen);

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
_Static_assert(sizeof(RtCkptOpenShard) >= 8 && sizeof(RtCkptOpenShard) <= 4096 &&
               offsetof(RtCkptOpenShard, in_use) == 0, "RtCkptOpenShard ABI");

typedef struct {
    uint64_t job_id, data_bytes;
    RtPathRef pref;
    RtCkptHeader hdr;
    RtCkptTensorDesc *descs;
    uint32_t n_descs;
    uint8_t *data;
    bool sess_reserved, data_owned, do_fsync;
    double snap_ms;
} RtCkptWriteJob;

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
    RtCkptWriteJob job;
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
    A->job.pref.dirfd = -1;
    for (int i = 0; i < RT_CKPT_MAX_OPEN; ++i) A->readers[i].fd = -1;
    st->ackpt_state = A;
    return A;
}

static double rt_ackpt_now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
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

static RtCkptJobRecord *rt_ackpt_init_rec_locked(RtAsyncCkptState *A, uint64_t jid, RtCkptJobState st_val,
                                                 uint64_t total_b, double snap_ms, bool in_sess,
                                                 const RtState *sowner, const char *sleaf) {
    RtCkptJobRecord *rec = &A->hist[jid % RT_CKPT_MAX_HISTORY];
    memset(rec, 0, sizeof(*rec));
    rec->job_id = jid;
    rec->state = st_val;
    rec->total_bytes = total_b;
    rec->snap_ms = snap_ms;
    rec->in_session = in_sess;
    rec->sess_owner = sowner;
    memcpy(rec->sess_leaf, sleaf, NAME_MAX + 1);
    A->total_jobs++;
    A->last_snap_ms = snap_ms;
    return rec;
}

static void rt_ackpt_finish_rec_locked(RtAsyncCkptState *A, RtCkptJobRecord *rec, bool ok, double disk_ms,
                                       bool sess_reg, const char *werr) {
    if (rec) {
        rec->disk_ms = disk_ms;
        rec->state = ok ? RT_CKPT_ST_DONE : RT_CKPT_ST_ERROR;
        if (ok) {
            rec->bytes_written = rec->total_bytes;
            if (sess_reg) rec->sess_registered = true;
        } else {
            snprintf(rec->err_msg, sizeof(rec->err_msg), "%s", werr);
        }
    }
    A->last_disk_ms = disk_ms;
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

static bool rt_ackpt_finish_write_file(pthread_mutex_t *mu, RtCkptWriteJob *j, uint64_t *prog_ptr,
                                       bool *sess_reg_out, double *disk_ms_out, char *werr, size_t werr_sz) {
    unsigned long long tag = atomic_fetch_add_explicit(&g_ackpt_tmp_seq, 1ULL, memory_order_relaxed) + 1ULL;
    double t0 = rt_ackpt_now_ms();
    char tmp[NAME_MAX + 1];
    int fd = rt_pg_create_tmp(&j->pref, tag, tmp, sizeof(tmp));
    const char *emsg = fd < 0 ? "failed to create checkpoint temp file" : NULL;
    if (!emsg) {
        RtCkptHeader h = j->hdr;
        h.payload_hash = 0;
        uint64_t dg = 14695981039346656037ULL;
        if (h.version >= 2u) {
            dg = rt_ackpt_hash_update(dg, &h, sizeof(h));
            if (j->n_descs > 0) dg = rt_ackpt_hash_update(dg, j->descs, (size_t)j->n_descs * sizeof(RtCkptTensorDesc));
        }
        h.payload_hash = rt_ackpt_hash_update(dg, j->data, (size_t)j->data_bytes);
        bool wok = rt_ackpt_write_all_fd(mu, fd, (const uint8_t *)&h, sizeof(h), prog_ptr);
        if (wok && j->n_descs > 0)
            wok = rt_ackpt_write_all_fd(mu, fd, (const uint8_t *)j->descs,
                                        (size_t)j->n_descs * sizeof(RtCkptTensorDesc), prog_ptr);
        if (wok && j->data_bytes > 0) wok = rt_ackpt_write_all_fd(mu, fd, j->data, (size_t)j->data_bytes, prog_ptr);
        if (wok && j->do_fsync && fsync(fd) != 0) wok = false;
        if (close(fd) != 0) wok = false;
        if (!wok) emsg = "checkpoint write or fsync failed";
        if (!emsg && !j->pref.unsafe) {
            struct stat sb;
            if (fstatat(j->pref.dirfd, j->pref.leaf, &sb, AT_SYMLINK_NOFOLLOW) == 0) {
                if (!S_ISREG(sb.st_mode) || sb.st_uid != geteuid()) emsg = RT_PG_MSG_REPLACE;
            } else if (errno != ENOENT) emsg = RT_PG_MSG_WALK;
        }
        if (!emsg && renameat(j->pref.dirfd, tmp, j->pref.dirfd, j->pref.leaf) != 0) emsg = RT_PG_MSG_REPLACE;
        if (emsg) (void)unlinkat(j->pref.dirfd, tmp, 0);
    }
    *disk_ms_out = rt_ackpt_now_ms() - t0;
    *sess_reg_out = false;
    bool ok = emsg == NULL;
    if (emsg) snprintf(werr, werr_sz, "%s", emsg);
    if (ok && j->pref.in_session) {
        if (rt_pg_commit_session_reservation(j->pref.owner, j->pref.leaf, j->sess_reserved)) {
            *sess_reg_out = true;
        } else {
            (void)unlinkat(j->pref.dirfd, j->pref.leaf, 0);
            ok = false;
            snprintf(werr, werr_sz, "failed to register session directory checkpoint");
        }
    } else if (!ok && j->sess_reserved && j->pref.in_session)
        rt_pg_release_session_reservation(j->pref.owner, j->pref.leaf);
    rt_pg_release(&j->pref);
    free(j->descs);
    if (j->data_owned) free(j->data);
    return ok;
}

static void *rt_ackpt_writer_main(void *arg) {
    RtAsyncCkptState *A = (RtAsyncCkptState *)arg;
    pthread_mutex_lock(&A->mu);
    for (;;) {
        while (!A->has_work && !A->thread_stop) pthread_cond_wait(&A->cv_work, &A->mu);
        if (A->thread_stop && !A->has_work) break;
        RtCkptWriteJob j = A->job;
        A->job = (RtCkptWriteJob){.pref = {.dirfd = -1}};
        A->inflight_descs = j.descs;
        A->inflight_data = j.data_owned ? j.data : NULL;
        A->has_work = false;
        RtCkptJobRecord *rec = rt_ackpt_find_rec_locked(A, j.job_id);
        uint64_t *prog_ptr = rec ? &rec->bytes_written : NULL;
        pthread_mutex_unlock(&A->mu);
        char werr[192] = {0};
        bool sess_reg = false;
        double disk_ms = 0.0;
        bool ok = rt_ackpt_finish_write_file(&A->mu, &j, prog_ptr, &sess_reg, &disk_ms, werr, sizeof(werr));
        pthread_mutex_lock(&A->mu);
        rt_ackpt_finish_rec_locked(A, rt_ackpt_find_rec_locked(A, j.job_id), ok, disk_ms, sess_reg, werr);
        A->inflight_descs = NULL;
        A->inflight_data = NULL;
        A->writer_busy = false;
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

static bool rt_ackpt_alloc_host(RtState *st, RtAsyncCkptState *A, size_t bytes, uint8_t **out_p, bool *out_cu) {
    void *p = NULL;
    bool is_cu = false;
    if (st->is_cuda && st->cu.loaded && !st->cu.is_mock && A->cuMemHostAlloc && A->cuMemFreeHost &&
        A->cuMemHostAlloc(&p, bytes, 0u) == CUDA_SUCCESS && p)
        is_cu = true;
    if (!p && !(p = malloc(bytes))) return false;
    *out_p = (uint8_t *)p;
    *out_cu = is_cu;
    return true;
}

static void rt_ackpt_free_host(RtAsyncCkptState *A, uint8_t **ptr, bool is_cu, bool cu_ok, bool cap_blocked) {
    if (!*ptr) return;
    if (!is_cu) free(*ptr);
    else if (cu_ok && A->cuMemFreeHost) (void)A->cuMemFreeHost(*ptr);
    else if (cap_blocked) (void)rt_cublas_defer_stuck_handle(*ptr);
    *ptr = NULL;
}

static bool rt_ackpt_alloc_pinned(RtState *st, RtAsyncCkptState *A, size_t bytes, char *errcode, char *errbuf, size_t errsz) {
    if (bytes > RT_CKPT_MAX_PINNED_BYTES) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_INIT pinned_bytes exceeds limit");
    rt_ackpt_wait_writer_idle(st, A);
    rt_ackpt_free_host(A, &A->pinned_buf, A->pinned_is_cu, true, false);
    A->pinned_cap = 0;
    A->pinned_is_cu = false;
    if (bytes == 0) return true;
    if (!rt_ackpt_alloc_host(st, A, bytes, &A->pinned_buf, &A->pinned_is_cu))
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "CKPT_ASYNC_INIT host allocation failed (%zu bytes)", bytes);
    A->pinned_cap = bytes;
    return true;
}

static bool rt_ackpt_ensure_bounce(RtState *st, RtAsyncCkptState *A, char *errcode, char *errbuf, size_t errsz) {
    for (int i = 0; i < 2; ++i)
        if (!A->bounce[i] && !rt_ackpt_alloc_host(st, A, RT_CKPT_BOUNCE_BYTES, &A->bounce[i], &A->bounce_is_cu[i]))
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "failed to allocate bounce buffer");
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
    rt_ackpt_free_host(A, &A->pinned_buf, A->pinned_is_cu, cu_ok, cap_blocked);
    A->pinned_cap = 0;
    for (int i = 0; i < 2; ++i) rt_ackpt_free_host(A, &A->bounce[i], A->bounce_is_cu[i], cu_ok, cap_blocked);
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
    if (A->job.pref.dirfd >= 0) close(A->job.pref.dirfd);
    free(A->job.descs);
    if (A->job.data_owned) free(A->job.data);
    for (int i = 0; i < RT_CKPT_MAX_OPEN; ++i) rt_ackpt_close_reader(&A->readers[i]);
    if (A->pinned_buf && !A->pinned_is_cu) free(A->pinned_buf);
    for (int i = 0; i < 2; ++i) if (A->bounce[i] && !A->bounce_is_cu[i]) free(A->bounce[i]);
    free(A); st->ackpt_state = NULL;
}

static void rt_ackpt_reset_optim_reg(RtState *st, uint64_t handle, bool refresh) {
    if (!st || !st->cu.optim_ctx) return;
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    int64_t i = w8e_ckpt_reset_optim_img((uint8_t *)&handle, 8, (uint8_t *)cx->states, (int64_t)sizeof(cx->states));
    if (i >= 0 && refresh && !st->poisoned && !st->cu.is_capturing)
        (void)rt_optim_refresh_step(st, rt_lookup_any(st, handle), &cx->states[i], NULL, NULL, NULL, 0);
}

static bool rt_ackpt_stage_add_one(RtState *st, RtCkptStaging *sg, const char *name, uint64_t handle,
                                   uint64_t global_numel, uint64_t shard_offset, char *errcode, char *errbuf, size_t errsz) {
    RtCkptStageReq req;
    uint64_t pin[6] = {handle, sg->n_items, sg->total_data_bytes, global_numel, shard_offset, st->comp_epoch};
    int64_t prc = w8e_ckpt_stage_prep((uint8_t *)st->slots, (int64_t)sizeof(st->slots),
                                      (const uint8_t *)name, (int64_t)strlen(name),
                                      (const uint8_t *)pin, (int64_t)sizeof(pin), (uint8_t *)&req, (int64_t)sizeof(req));
    if (prc < 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            prc == -2 ? "CKPT_ASYNC_ADD: tensor name must be 1..63 bytes"
                                      : "CKPT_ASYNC_ADD: invalid, mmap, or kv_pool tensor handle");
    uint8_t z = 0;
    int64_t rc = ckpt_as_stage_plan_add((uint8_t *)&req, (int64_t)sizeof(req),
                                        sg->items ? (const uint8_t *)sg->items : &z,
                                        (int64_t)((size_t)sg->n_items * sizeof(RtCkptStageItem)),
                                        (uint8_t *)sg->hash_tab, (int64_t)sizeof(RtCkptIndex));
    if (rc != 0) {
        static const char *const emsg[] = {
            "invalid tensor descriptor", "invalid tensor descriptor", "tensor limit exceeded",
            "shard_offset + shard_numel exceeds global_numel", "slot byte-size overflow or mismatch",
            "checkpoint byte size exceeds limit", "duplicate tensor name",
        };
        int k = (rc < 0 && -rc <= 6) ? (int)(-rc) : 0;
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_ADD: %s", emsg[k]);
    }
    if (sg->n_items == sg->cap_items) {
        uint64_t gp[2] = {0, 0};
        if (w8e_ckpt_stage_descs(&z, 0, (uint8_t *)gp, 16, (int64_t)sg->n_items, (int64_t)sg->cap_items) < 0)
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "CKPT_ASYNC_ADD: items array overflow");
        RtCkptStageItem *ni = (RtCkptStageItem *)realloc(sg->items, (size_t)gp[1]);
        if (!ni) return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "CKPT_ASYNC_ADD: out of memory");
        sg->items = ni;
        sg->cap_items = (uint32_t)gp[0];
    }
    int64_t nn = ckpt_as_stage_fill_item((const uint8_t *)&req, (int64_t)sizeof(req),
                                         (uint8_t *)&sg->items[sg->n_items], (int64_t)sizeof(RtCkptStageItem),
                                         (uint8_t *)sg->hash_tab, (int64_t)sizeof(RtCkptIndex));
    if (nn <= 0) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INTERNAL", "CKPT_ASYNC_ADD: item fill failed");
    sg->total_data_bytes = req.total_data_bytes;
    sg->n_items = (uint32_t)nn;
    return true;
}

static bool rt_ackpt_snapshot_to_host(RtState *st, RtAsyncCkptState *A, const RtCkptStaging *sg, uint8_t **out_buf,
                                      bool *out_owned, char *errcode, char *errbuf, size_t errsz) {
    uint64_t total = sg->total_data_bytes;
    if (total == 0) {
        *out_buf = NULL;
        *out_owned = false;
        return true;
    }
    W8eCkptSnapOp op_stk[64], *ops = sg->n_items <= 64u ? op_stk : (W8eCkptSnapOp *)malloc(sg->n_items * sizeof(*ops));
    if (!ops) return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "CKPT_ASYNC_COMMIT: snapshot plan OOM");
    int64_t nops = w8e_ckpt_snap_validate((uint8_t *)st->slots, (int64_t)sizeof(st->slots),
                                          (const uint8_t *)sg->items, (int64_t)((size_t)sg->n_items * sizeof(RtCkptStageItem)),
                                          (int64_t)st->comp_epoch, (uint8_t *)ops, (int64_t)((size_t)sg->n_items * sizeof(*ops)));
    if (nops != (int64_t)sg->n_items) {
        if (ops != op_stk) free(ops);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_ASYNC_COMMIT: handle changed or freed before commit");
    }
    bool direct = (total <= (uint64_t)A->pinned_cap && A->pinned_buf != NULL), owned = !direct;
    uint8_t *dst = direct ? A->pinned_buf : (total <= (uint64_t)SIZE_MAX ? (uint8_t *)malloc((size_t)total) : NULL);
    bool ok = dst != NULL, any_d2h = false;
    if (!ok) rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "CKPT_ASYNC_COMMIT: host staging malloc failed (%" PRIu64 " bytes)", total);
    bool async_cu = ok && st->is_cuda && st->cu.loaded && !st->cu.is_mock && A->cuda_ready && A->copy_stream &&
                    st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuStreamWaitEvent && st->cu.cuEventRecord && st->cu.cuEventSynchronize;
    if (async_cu && (st->cu.cuEventRecord(A->ev_compute, st->cu.stream) != CUDA_SUCCESS ||
                     st->cu.cuStreamWaitEvent(A->copy_stream, A->ev_compute, 0u) != CUDA_SUCCESS))
        ok = rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "CKPT_ASYNC_COMMIT: copy-stream event ordering failed");
    if (ok && async_cu && !direct) ok = rt_ackpt_ensure_bounce(st, A, errcode, errbuf, errsz);
    if (ok && !async_cu && st->is_cuda && rt_cuda_sync(st) != CUDA_SUCCESS)
        ok = rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "CKPT_ASYNC_COMMIT: stream sync failed");
    for (int64_t i = 0; ok && i < nops; ++i) {
        if (!ops[i].nbytes) continue;
        if (!ops[i].is_cuda) {
            memcpy(dst + ops[i].dst_off, (const void *)(uintptr_t)ops[i].src_ptr, (size_t)ops[i].nbytes);
        } else if (async_cu && direct) {
            CUresult r = st->cu.cuMemcpyDtoHAsync_v2(dst + ops[i].dst_off, (CUdeviceptr)ops[i].src_ptr, (size_t)ops[i].nbytes, A->copy_stream);
            if (r != CUDA_SUCCESS) {
                if (any_d2h && st->cu.cuStreamSynchronize) (void)st->cu.cuStreamSynchronize(A->copy_stream);
                ok = rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "CKPT_ASYNC_COMMIT: cuMemcpyDtoHAsync failed (%d)", (int)r);
            } else any_d2h = true;
        } else if (async_cu) {
            for (size_t off = 0, rem = (size_t)ops[i].nbytes; ok && rem > 0;) {
                size_t ch = rem > RT_CKPT_BOUNCE_BYTES ? RT_CKPT_BOUNCE_BYTES : rem;
                if (st->cu.cuMemcpyDtoHAsync_v2(A->bounce[0], (CUdeviceptr)(ops[i].src_ptr + off), ch, A->copy_stream) != CUDA_SUCCESS ||
                    st->cu.cuEventRecord(A->ev_d2h, A->copy_stream) != CUDA_SUCCESS || st->cu.cuEventSynchronize(A->ev_d2h) != CUDA_SUCCESS)
                    ok = rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "CKPT_ASYNC_COMMIT: chunked D2H failed");
                else {
                    memcpy(dst + ops[i].dst_off + off, A->bounce[0], ch);
                    off += ch;
                    rem -= ch;
                }
            }
        } else if (rt_cu_dtoh(st, dst + ops[i].dst_off, (CUdeviceptr)ops[i].src_ptr, (size_t)ops[i].nbytes) != CUDA_SUCCESS)
            ok = rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "CKPT_ASYNC_COMMIT: D2H copy failed");
    }
    if (ok && async_cu && direct &&
        (st->cu.cuEventRecord(A->ev_d2h, A->copy_stream) != CUDA_SUCCESS || st->cu.cuEventSynchronize(A->ev_d2h) != CUDA_SUCCESS))
        ok = rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "CKPT_ASYNC_COMMIT: D2H copy event sync failed");
    if (ops != op_stk) free(ops);
    if (!ok) {
        if (owned) free(dst);
        return false;
    }
    *out_buf = dst;
    *out_owned = owned;
    return true;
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
    uint64_t cout[5] = {0};
    uint8_t z0 = 0;
    if (w8e_ckpt_io_plan(&z0, 0, 0, (int64_t)rd->hdr.total_data_bytes, 0, 0, 0, 0, 0, (uint8_t *)cout, 40) < 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "CKPT_LOAD_VERIFY: OOM");
    size_t n_chunks = (size_t)cout[0];
    uint8_t *tmp = (uint8_t *)malloc(RT_CKPT_VERIFY_CHUNK);
    uint64_t *ch = n_chunks ? (uint64_t *)malloc((size_t)cout[1]) : NULL;
    if (!tmp || (n_chunks && !ch)) {
        free(ch);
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
    bool r_ok = true;
    for (uint64_t off = 0, rem = rd->hdr.total_data_bytes, ci = 0; rem > 0; ++ci) {
        size_t chunk = rem > RT_CKPT_VERIFY_CHUNK ? RT_CKPT_VERIFY_CHUNK : (size_t)rem;
        if (!rt_ackpt_pread_all(rd->fd, tmp, chunk, (off_t)(rd->data_file_offset + off))) {
            r_ok = false;
            break;
        }
        ch[ci] = rt_ackpt_hash_update(14695981039346656037ULL, tmp, chunk);
        h = rt_ackpt_hash_update(h, tmp, chunk);
        off += chunk;
        rem -= chunk;
    }
    free(tmp);
    if (!r_ok || h != rd->hdr.payload_hash) {
        free(ch);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_IO",
                            r_ok ? "CKPT_LOAD_VERIFY: checksum mismatch" : "CKPT_LOAD_VERIFY: read failed");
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
    uint8_t *vbuf = (uint8_t *)malloc(RT_CKPT_VERIFY_CHUNK), z0 = 0;
    if (!vbuf) return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "CKPT_LOAD_SLICE: OOM");
    const char *err = NULL;
    for (size_t done = 0; !err && done < n;) {
        uint64_t po[5] = {0};
        if (w8e_ckpt_io_plan(&z0, 0, 1, (int64_t)file_pos, (int64_t)rd->data_file_offset, (int64_t)rd->hdr.total_data_bytes,
                             (int64_t)rd->n_chunks, (int64_t)done, (int64_t)n, (uint8_t *)po, 40) < 0)
            err = "chunk index OOB";
        else if (!rt_ackpt_pread_all(rd->fd, vbuf, (size_t)po[2], (off_t)po[1])) err = "pread failed";
        else if (rt_ackpt_hash_update(14695981039346656037ULL, vbuf, (size_t)po[2]) != rd->chunk_hashes[po[0]])
            err = "checkpoint modified after verification (TOCTOU)";
        else {
            memcpy(dst + done, vbuf + po[3], (size_t)po[4]);
            done += (size_t)po[4];
        }
    }
    free(vbuf);
    return err ? rt_dist_errf(errcode, errbuf, errsz, "ERR_IO", "CKPT_LOAD_SLICE: %s for '%s'", err, name) : true;
}

static bool rt_ackpt_load_slice_one(RtState *st, RtAsyncCkptState *A, RtCkptOpenShard *rd, const char *name,
                                    uint64_t dst_h, uint64_t dst_eoff, uint64_t src_eoff, uint64_t ecount,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (!rd->verified && !rt_ackpt_verify_reader(rd, errcode, errbuf, errsz)) return false;
    uint64_t sout[5] = {0};
    if (w8e_ckpt_io_plan((uint8_t *)st->slots, (int64_t)sizeof(st->slots), 4, (int64_t)dst_h, (int64_t)st->comp_epoch,
                         0, 0, 0, 0, (uint8_t *)sout, 40) < 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_LOAD_SLICE: invalid, mmap, or kv_pool destination handle");
    size_t nlen = strlen(name);
    if (nlen == 0 || nlen > RT_CKPT_MAX_NAME)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_LOAD_SLICE: tensor '%s' not found in shard", name);
    RtCkptSlicePlan pl = {.data_file_offset = rd->data_file_offset, .dst_dtype = sout[0], .dst_numel = sout[1],
                          .dst_eoff = dst_eoff, .src_eoff = src_eoff, .ecount = ecount, .name_len = (int64_t)nlen};
    memcpy(pl.name, name, nlen + 1u);
    uint8_t z = 0;
    int64_t rc = ckpt_as_plan_slice((uint8_t *)&pl, (int64_t)sizeof(pl),
                                    rd->descs ? (const uint8_t *)rd->descs : &z,
                                    (int64_t)((size_t)rd->hdr.n_tensors * sizeof(RtCkptTensorDesc)),
                                    (const uint8_t *)rd->hash_tab, (int64_t)sizeof(RtCkptIndex));
    if (rc != 0) {
        static const char *const emsg[] = {"byte offset overflow", "not found in shard", "dtype mismatch",
                                           "whole-tensor size mismatch", "slice bounds overflow"};
        int k = (rc < 0 && -rc <= 4) ? (int)(-rc) : 0;
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_LOAD_SLICE: %s for '%s'", emsg[k], name);
    }
    if (pl.copy_bytes == 0) return true;
    if (pl.copy_bytes > (uint64_t)SIZE_MAX)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_LOAD_SLICE: slice size exceeds address space for '%s'", name);
    if (!sout[3]) {
        uint8_t *hptr = (uint8_t *)(uintptr_t)sout[4];
        if (!hptr) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CKPT_LOAD_SLICE: missing host buffer for '%s'", name);
        /* Invalidate cached weight-packs before chunk writes so a late TOCTOU/IO failure never leaves stale packs. */
        rt_wpack_invalidate_slot(st, dst_h, hptr);
        return rt_ackpt_pread_verified(rd, hptr + pl.dst_boff, (size_t)pl.copy_bytes, pl.file_pos, name, errcode, errbuf, errsz);
    }
    if (!rt_ackpt_ensure_bounce(st, A, errcode, errbuf, errsz)) return false;
    /* Invalidate optimizer registration before chunk writes so a mid-transfer error never leaves stale state. */
    rt_ackpt_reset_optim_reg(st, dst_h, false);
    CUdeviceptr dptr = (CUdeviceptr)sout[4];
    for (size_t off = 0, rem = (size_t)pl.copy_bytes; rem > 0;) {
        size_t chunk = rem > RT_CKPT_BOUNCE_BYTES ? RT_CKPT_BOUNCE_BYTES : rem;
        if (!rt_ackpt_pread_verified(rd, A->bounce[0], chunk, pl.file_pos + off, name, errcode, errbuf, errsz)) return false;
        bool async_h2d = st->cu.cuMemcpyHtoDAsync_v2 && !st->cu.is_mock;
        CUresult r = async_h2d ? st->cu.cuMemcpyHtoDAsync_v2(dptr + (CUdeviceptr)(pl.dst_boff + off), A->bounce[0], chunk, st->cu.stream)
                               : rt_cu_htod(st, dptr + (CUdeviceptr)(pl.dst_boff + off), A->bounce[0], chunk);
        if (r != CUDA_SUCCESS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "CKPT_LOAD_SLICE: H2D copy failed (%d)", (int)r);
        if (async_h2d && rt_cuda_sync(st) != CUDA_SUCCESS)
            return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA", "CKPT_LOAD_SLICE: stream sync failed");
        off += chunk;
        rem -= chunk;
    }
    rt_ackpt_reset_optim_reg(st, dst_h, true);
    if (st->poisoned) return rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "CKPT_LOAD_SLICE: optimizer state refresh failed");
    return true;
}

#define ACKPT_ERR(c, ...) (rt_dist_errf(errcode, errbuf, errsz, (c), __VA_ARGS__) ? 1 : -1)

static int rt_ackpt_parse_verb(int64_t vid, char **toks, int ntoks, uint64_t va[256]) {
    uint8_t flat[6400];
    W8eCkptSpan sp[260];
    int ncap = ntoks < 260 ? ntoks : 260;
    uint32_t pos = 0;
    for (int i = 0; i < ncap; ++i) {
        size_t l = toks[i] ? strlen(toks[i]) : 0;
        if (l <= 24u && pos + l <= sizeof(flat)) {
            memcpy(flat + pos, toks[i], l);
            sp[i] = (W8eCkptSpan){pos, (uint32_t)l};
            pos += (uint32_t)l;
        } else if (pos < sizeof(flat)) {
            flat[pos] = '!';
            sp[i] = (W8eCkptSpan){pos++, 1u};
        } else {
            sp[i] = (W8eCkptSpan){0, 0};
        }
    }
    memset(va, 0, 128u);
    va[0] = (uint64_t)vid;
    va[1] = (uint64_t)ntoks;
    return (int)w8e_ckpt_parse_verb_args(flat, (int64_t)pos, (const uint8_t *)sp,
                                          (int64_t)((size_t)ncap * sizeof(W8eCkptSpan)), (uint8_t *)va, 2048);
}

static void rt_ackpt_fmt_int(char *payload, size_t payload_sz, uint64_t op, uint64_t a0, uint64_t a1, uint64_t a2,
                             uint64_t a3, uint64_t a4, uint64_t a5) {
    uint64_t io[7] = {op, a0, a1, a2, a3, a4, a5};
    (void)w8e_ckpt_fmt_reply((const uint8_t *)io, (int64_t)sizeof(io), (uint8_t *)payload, (int64_t)payload_sz);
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
            int64_t sr = w8e_ckpt_bcast_sum_slots((uint8_t *)st->slots, (int64_t)sizeof(st->slots),
                                                  (const uint8_t *)hs, (int64_t)((size_t)parsed_n * 8u), parsed_n,
                                                  (int64_t)st->comp_epoch, (uint8_t *)bres, (int64_t)sizeof(bres));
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
    if (w8e_ckpt_reset_optim_img((uint8_t *)&img, (int64_t)sizeof(img), (uint8_t *)&next_reg, (int64_t)sizeof(next_reg)) != 1)
        return ACKPT_ERR("ERR_INVALID_ARG", "CKPT_OPTIM_RESET_ROUND: optimizer image reset failed");
    if (!rt_optim_state_io(st, s, &img, true, errcode, errbuf, errsz)) return -1;
    *reg = next_reg;
    snprintf(payload, payload_sz, "%.0f", (double)img.step);
    return 1;
}

static int rt_ackpt_dispatch_commit(RtState *st, RtAsyncCkptState *A, const uint64_t *va,
                                    char *payload, size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    uint64_t jid = va[2];
    if (!A->staging.active || A->staging.job_id != jid)
        return ACKPT_ERR("ERR_INVALID_ARG", "CKPT_ASYNC_COMMIT: no matching staging job");
    rt_ackpt_wait_writer_idle(st, A);
    RtCkptStaging *sg = &A->staging;
    size_t desc_bytes = (size_t)sg->n_items * sizeof(RtCkptTensorDesc);
    RtCkptTensorDesc *descs = sg->n_items ? (RtCkptTensorDesc *)malloc(desc_bytes) : NULL;
    if (sg->n_items && (!descs || w8e_ckpt_stage_descs((const uint8_t *)sg->items,
                                                       (int64_t)((size_t)sg->n_items * sizeof(RtCkptStageItem)),
                                                       (uint8_t *)descs, (int64_t)desc_bytes, (int64_t)sg->n_items,
                                                       -1) < 0)) {
        free(descs);
        rt_ackpt_free_staging(sg);
        return ACKPT_ERR("ERR_OOM", "CKPT_ASYNC_COMMIT: descriptor allocation failed");
    }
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
    uint64_t hp[6] = { sg->n_items, sg->total_data_bytes, sg->step, sg->rank, sg->world_size, sg->do_fsync ? 1u : 0u };
    uint64_t fio4[7] = {4, sg->n_items, sg->total_data_bytes, 0, 0, 0, 0};
    uint8_t z4 = 0;
    int64_t tfb = ckpt_as_init_header((uint8_t *)&hdr, (int64_t)sizeof(hdr), (const uint8_t *)hp, (int64_t)sizeof(hp));
    if (tfb < 0 || w8e_ckpt_fmt_reply((const uint8_t *)fio4, 56, &z4, 0) != tfb) {
        if (data_owned) free(host_data);
        free(descs);
        rt_ackpt_free_staging(sg);
        return ACKPT_ERR("ERR_INVALID_ARG", "CKPT_ASYNC_COMMIT: header overflow");
    }
    uint64_t total_file_bytes = (uint64_t)tfb;
    bool sync_mode = sg->sync_mode;
    RtCkptWriteJob job = {jid, sg->total_data_bytes, sg->pref, hdr, descs, sg->n_items, host_data,
                          sg->sess_reserved, data_owned, sg->do_fsync, snap_ms};
    sg->pref.dirfd = -1;
    sg->sess_reserved = false;
    rt_ackpt_free_staging(sg);
    if (sync_mode) {
        char werr[192] = {0}, sleaf[NAME_MAX + 1];
        bool in_sess = job.pref.in_session, sess_reg = false;
        const RtState *sowner = job.pref.owner;
        memcpy(sleaf, job.pref.leaf, sizeof(sleaf));
        uint64_t prog = 0;
        double disk_ms = 0.0;
        bool ok = rt_ackpt_finish_write_file(NULL, &job, &prog, &sess_reg, &disk_ms, werr, sizeof(werr));
        pthread_mutex_lock(&A->mu);
        RtCkptJobRecord *rec = rt_ackpt_init_rec_locked(A, jid, ok ? RT_CKPT_ST_DONE : RT_CKPT_ST_ERROR,
                                                        total_file_bytes, snap_ms, in_sess, sowner, sleaf);
        rt_ackpt_finish_rec_locked(A, rec, ok, disk_ms, sess_reg, werr);
        pthread_mutex_unlock(&A->mu);
        if (!ok) return ACKPT_ERR("ERR_IO", "CKPT_ASYNC_COMMIT (sync): %s", werr);
        snprintf(payload, payload_sz, "%" PRIu64 " %" PRIu64 " %.3f %.3f", jid, total_file_bytes, snap_ms, disk_ms);
        return 1;
    }
    if (!rt_ackpt_start_writer_thread(A, errcode, errbuf, errsz)) {
        if (job.sess_reserved && job.pref.in_session) rt_pg_release_session_reservation(job.pref.owner, job.pref.leaf);
        rt_pg_release(&job.pref);
        free(job.descs);
        if (job.data_owned) free(job.data);
        return -1;
    }
    pthread_mutex_lock(&A->mu);
    (void)rt_ackpt_init_rec_locked(A, jid, RT_CKPT_ST_WRITING, total_file_bytes, snap_ms,
                                   job.pref.in_session, job.pref.owner, job.pref.leaf);
    A->job = job;
    A->writer_busy = true;
    A->has_work = true;
    pthread_cond_signal(&A->cv_work);
    pthread_mutex_unlock(&A->mu);
    snprintf(payload, payload_sz, "%" PRIu64 " %" PRIu64 " %.3f 0.000", jid, total_file_bytes, snap_ms);
    return 1;
}

static int rt_ackpt_dispatch_save(RtState *st, RtAsyncCkptState *A, int64_t vid, int vrc, const uint64_t *va, char **toks,
                                  char *payload, size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    if (vid == 6) { /* CKPT_ASYNC_INIT */
        if (va[2] > (uint64_t)SIZE_MAX) return ACKPT_ERR("ERR_PARSE", "CKPT_ASYNC_INIT expects <pinned_bytes>");
        if (!rt_ackpt_alloc_pinned(st, A, (size_t)va[2], errcode, errbuf, errsz)) return -1;
        rt_ackpt_fmt_int(payload, payload_sz, 1, (uint64_t)A->pinned_cap, A->pinned_is_cu ? 1u : 0u, 0, 0, 0, 0);
        return 1;
    }
    if (vid == 7) { /* CKPT_ASYNC_BEGIN */
        if (A->staging.active) return ACKPT_ERR("ERR_INVALID_ARG", "CKPT_ASYNC_BEGIN: another checkpoint job is already staging");
        RtPathRef pref;
        const char *pcode = NULL, *pmsg = NULL, *bec = NULL, *bem = NULL;
        if (!rt_pg_resolve(st, toks[3], true, &pref, &pcode, &pmsg))
            return ACKPT_ERR(pcode ? pcode : "ERR_INVALID_ARG", "%s", pmsg ? pmsg : RT_PG_MSG_POLICY);
        bool sess_reserved = false;
        RtCkptIndex *ht = NULL;
        struct stat lsb;
        if (!pref.unsafe && fstatat(pref.dirfd, pref.leaf, &lsb, AT_SYMLINK_NOFOLLOW) == 0 &&
            (!S_ISREG(lsb.st_mode) || lsb.st_uid != geteuid())) {
            bec = "ERR_INVALID_ARG";
            bem = RT_PG_MSG_REPLACE;
        }
        if (!bec && pref.in_session) {
            pthread_mutex_lock(&g_rt_pg_sess_mu);
            bool full = rt_pg_owner_quota_full_locked(pref.owner, pref.leaf);
            sess_reserved = !full && rt_pg_reserve_session_locked(pref.owner, pref.leaf);
            pthread_mutex_unlock(&g_rt_pg_sess_mu);
            if (!sess_reserved) {
                bec = full ? "ERR_INVALID_ARG" : "ERR_OOM";
                bem = full ? "too many files in the session directory (64)" : "CKPT_ASYNC_BEGIN: out of memory tracking session directory files";
            }
        }
        if (!bec && !(ht = (RtCkptIndex *)calloc(1, sizeof(*ht)))) {
            bec = "ERR_OOM";
            bem = "CKPT_ASYNC_BEGIN: hash table allocation failed";
        }
        if (bec) {
            if (sess_reserved) rt_pg_release_session_reservation(pref.owner, pref.leaf);
            rt_pg_release(&pref);
            return ACKPT_ERR(bec, "%s", bem);
        }
        uint64_t jid = ++A->next_job_id, sm[3] = {(uint64_t)(uintptr_t)ht, va[2], 0};
        uint8_t z0 = 0;
        (void)w8e_ckpt_stage_descs(&z0, 0, (uint8_t *)sm, (int64_t)sizeof(sm), (int64_t)jid, -2);
        ht->salt = sm[0];
        A->staging = (RtCkptStaging){ .active = true, .job_id = jid, .step = va[2], .rank = (uint32_t)va[3],
            .world_size = (uint32_t)va[4], .sync_mode = (va[5] != 0), .do_fsync = (va[6] != 0),
            .sess_reserved = sess_reserved, .pref = pref, .hash_tab = ht };
        rt_ackpt_fmt_int(payload, payload_sz, 0, jid, 0, 0, 0, 0, 0);
        return 1;
    }
    if (vid == 8) { /* CKPT_ASYNC_ABORT */
        if (vrc < 0 || !A->staging.active || A->staging.job_id != va[2])
            return ACKPT_ERR("ERR_INVALID_ARG", "CKPT_ASYNC_ABORT: no matching staging job");
        rt_ackpt_free_staging(&A->staging);
        return 1;
    }
    if (vid == 9 || vid == 10) { /* CKPT_ASYNC_ADD / CKPT_ASYNC_ADD_MANY */
        if (!A->staging.active || A->staging.job_id != va[2])
            return ACKPT_ERR("ERR_INVALID_ARG", "CKPT_ASYNC_ADD: no matching staging job");
        int n = (int)(int64_t)va[3];
        int parsed_n = (vrc <= -1000) ? (-vrc - 1000) : n;
        for (int i = 0; i < parsed_n; ++i) {
            const uint64_t *it = va + 16 + i * 4;
            if (!rt_ackpt_stage_add_one(st, &A->staging, toks[it[0]], it[1], it[2], it[3], errcode, errbuf, errsz)) return -1;
        }
        if (vrc <= -1000) return ACKPT_ERR("ERR_PARSE", "CKPT_ASYNC_ADD_MANY: invalid numeric arg at item %d", -vrc - 1000);
        if (vid == 10) rt_ackpt_fmt_int(payload, payload_sz, 0, A->staging.n_items, 0, 0, 0, 0, 0);
        return 1;
    }
    if (vid == 11) return rt_ackpt_dispatch_commit(st, A, va, payload, payload_sz, errcode, errbuf, errsz);
    if (vid == 12 || vid == 13) { /* CKPT_ASYNC_POLL / CKPT_ASYNC_WAIT */
        bool wait_mode = (vid == 13), timed_out = false;
        int tmo_ms = wait_mode ? (int)(int64_t)va[3] : 0;
        pthread_mutex_lock(&A->mu);
        RtCkptJobRecord *rec = rt_ackpt_find_rec_locked(A, va[2]), snap = {0};
        if (!rec) {
            pthread_mutex_unlock(&A->mu);
            return ACKPT_ERR("ERR_INVALID_ARG", "unknown job_id");
        }
        if (wait_mode) {
            struct timespec dl;
            if (tmo_ms > 0) {
                clock_gettime(CLOCK_REALTIME, &dl);
                uint64_t dout[5] = {0};
                uint8_t z0 = 0;
                (void)w8e_ckpt_io_plan(&z0, 0, 2, (int64_t)dl.tv_sec, (int64_t)dl.tv_nsec, tmo_ms, 0, 0, 0, (uint8_t *)dout, 40);
                dl.tv_sec = (time_t)dout[0];
                dl.tv_nsec = (long)dout[1];
            }
            while (rec && rec->state == RT_CKPT_ST_WRITING) {
                if (tmo_ms > 0 && pthread_cond_timedwait(&A->cv_done, &A->mu, &dl) == ETIMEDOUT) {
                    timed_out = true;
                    break;
                }
                if (tmo_ms <= 0) pthread_cond_wait(&A->cv_done, &A->mu);
                rec = rt_ackpt_find_rec_locked(A, va[2]);
            }
        }
        if (rec) {
            rt_ackpt_register_sess_locked(st, rec);
            snap = *rec;
        }
        pthread_mutex_unlock(&A->mu);
        if (timed_out) return ACKPT_ERR("ERR_TIMEOUT", "CKPT_ASYNC_WAIT timed out after %d ms", tmo_ms);
        if (wait_mode && snap.state == RT_CKPT_ST_ERROR) return ACKPT_ERR("ERR_IO", "CKPT_ASYNC_WAIT failed: %s", snap.err_msg);
        if (wait_mode)
            snprintf(payload, payload_sz, "%s %" PRIu64 " %.3f %.3f", rt_ackpt_state_str(snap.state), snap.total_bytes, snap.snap_ms, snap.disk_ms);
        else
            snprintf(payload, payload_sz, "%s %" PRIu64 " %" PRIu64 " %.3f %.3f", rt_ackpt_state_str(snap.state), snap.bytes_written, snap.total_bytes, snap.snap_ms, snap.disk_ms);
        return 1;
    }
    pthread_mutex_lock(&A->mu);
    bool busy = A->writer_busy;
    uint64_t jobs = A->total_jobs;
    double ls = A->last_snap_ms, ld = A->last_disk_ms;
    pthread_mutex_unlock(&A->mu);
    snprintf(payload, payload_sz, "%zu %d %" PRIu64 " %d %.3f %.3f", A->pinned_cap, A->pinned_is_cu ? 1 : 0, jobs, busy ? 1 : 0, ls, ld);
    return 1;
}

static int rt_ackpt_dispatch_load(RtState *st, RtAsyncCkptState *A, int64_t vid, int vrc, const uint64_t *va, char **toks,
                                  char *payload, size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    if (vid == 15) { /* CKPT_LOAD_OPEN */
        uint64_t fout[5] = {0};
        int lid = (int)w8e_ckpt_io_plan((uint8_t *)A->readers, (int64_t)sizeof(A->readers), 3,
                                        RT_CKPT_MAX_OPEN, (int64_t)sizeof(RtCkptOpenShard), 0, 0, 0, 0, (uint8_t *)fout, 40);
        if (lid < 0) return ACKPT_ERR("ERR_OOM", "CKPT_LOAD_OPEN: too many open shards");
        RtPathRef pref;
        const char *pcode = NULL, *pmsg = NULL, *ec = NULL, *em = NULL;
        if (!rt_pg_resolve(st, toks[3], false, &pref, &pcode, &pmsg))
            return ACKPT_ERR(pcode ? pcode : "ERR_INVALID_ARG", "%s", pmsg ? pmsg : RT_PG_MSG_POLICY);
        int fd = rt_pg_open_read(&pref);
        rt_pg_release(&pref);
        if (fd < 0) return ACKPT_ERR("ERR_IO", "%s", RT_PG_MSG_OPEN);
        struct stat sb;
        RtCkptHeader hdr;
        uint64_t data_off = 0;
        RtCkptTensorDesc *descs = NULL;
        RtCkptIndex *ht = NULL;
        if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode) || sb.st_size < (off_t)sizeof(hdr)) {
            ec = "ERR_IO";
            em = "CKPT_LOAD_OPEN: not a valid checkpoint regular file";
            goto open_fail;
        }
        int64_t hrc = rt_ackpt_pread_all(fd, (uint8_t *)&hdr, sizeof(hdr), 0)
                          ? ckpt_as_validate_header((const uint8_t *)&hdr, (int64_t)sizeof(hdr), (int64_t)sb.st_size, (uint8_t *)&data_off, 8)
                          : -1;
        if (hrc != 0) {
            ec = "ERR_INVALID_ARG";
            em = hrc == -2 ? "CKPT_LOAD_OPEN: checkpoint file size mismatch or truncated" : "CKPT_LOAD_OPEN: bad checkpoint header";
            goto open_fail;
        }
        size_t desc_bytes = (size_t)hdr.n_tensors * sizeof(RtCkptTensorDesc);
        descs = hdr.n_tensors ? (RtCkptTensorDesc *)malloc(desc_bytes) : NULL;
        ht = (RtCkptIndex *)calloc(1, sizeof(*ht));
        if ((hdr.n_tensors && !descs) || !ht) {
            ec = "ERR_OOM";
            em = "CKPT_LOAD_OPEN: OOM";
            goto open_fail;
        }
        ht->salt = hdr.payload_hash ^ (uint64_t)(uintptr_t)ht ^ hdr.step ^ (uint64_t)sb.st_ino;
        if (hdr.n_tensors && !rt_ackpt_pread_all(fd, (uint8_t *)descs, desc_bytes, (off_t)sizeof(hdr))) {
            ec = "ERR_IO";
            em = "CKPT_LOAD_OPEN: failed reading tensor descriptors";
            goto open_fail;
        }
        uint8_t z = 0;
        int64_t drc = ckpt_as_validate_and_index_descs(descs ? (const uint8_t *)descs : &z, (int64_t)desc_bytes,
                                                       (uint8_t *)ht, (int64_t)sizeof(*ht), (int64_t)hdr.n_tensors, (int64_t)hdr.total_data_bytes);
        if (drc != 0) {
            ec = "ERR_INVALID_ARG";
            em = drc <= -300000 ? "CKPT_LOAD_OPEN: duplicate tensor name"
                                : drc <= -200000 ? "CKPT_LOAD_OPEN: corrupt descriptor" : "CKPT_LOAD_OPEN: unterminated tensor name";
            goto open_fail;
        }
        A->readers[lid] = (RtCkptOpenShard){ .in_use = true, .fd = fd, .hdr = hdr, .descs = descs,
            .data_file_offset = data_off, .hash_tab = ht };
        rt_ackpt_fmt_int(payload, payload_sz, 3, (uint64_t)lid, hdr.step, hdr.rank, hdr.world_size, hdr.n_tensors,
                         hdr.total_data_bytes);
        return 1;
    open_fail:
        free(descs);
        free(ht);
        close(fd);
        return ACKPT_ERR(ec, "%s", em);
    }
    int lid = (vrc == 0 || vrc <= -1000) ? (int)(int64_t)va[2] : -1;
    if (lid < 0 || !A->readers[lid].in_use)
        return ACKPT_ERR((vid == 17 || vid == 18) ? "ERR_PARSE" : "ERR_INVALID_ARG", "invalid checkpoint shard id or arguments");
    if (vid == 16) {
        if (!rt_ackpt_verify_reader(&A->readers[lid], errcode, errbuf, errsz)) return -1;
        rt_ackpt_fmt_int(payload, payload_sz, 2, A->readers[lid].hdr.total_data_bytes, 0, 0, 0, 0, 0);
        return 1;
    }
    if (vid == 17 || vid == 18) {
        int n = (int)(int64_t)va[3];
        int parsed_n = (vrc <= -1000) ? (-vrc - 1000) : n;
        for (int i = 0; i < parsed_n; ++i) {
            const uint64_t *it = va + 16 + i * 5;
            if (!rt_ackpt_load_slice_one(st, A, &A->readers[lid], toks[it[0]], it[1], it[2], it[3], it[4], errcode, errbuf, errsz)) return -1;
        }
        if (vrc <= -1000) return ACKPT_ERR("ERR_PARSE", "CKPT_LOAD_SLICE_MANY: invalid numeric arg at item %d", -vrc - 1000);
        if (vid == 18) rt_ackpt_fmt_int(payload, payload_sz, 0, (uint64_t)n, 0, 0, 0, 0, 0);
        return 1;
    }
    rt_ackpt_close_reader(&A->readers[lid]);
    return 1;
}

RT_NOINLINE static int rt_cuda_async_ckpt_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                                       char *payload, size_t payload_sz,
                                                       char *errcode, char *errbuf, size_t errsz) {
    int64_t vid = ckpt_as_verb_id((const uint8_t *)verb, (int64_t)strlen(verb));
    if (vid <= 0) return 0;
    payload[0] = '\0';
    if (st->poisoned) return ACKPT_ERR("ERR_SESSION_POISONED", "%s refused: session is poisoned", verb);
    if (st->is_cuda && st->cu.is_capturing) return ACKPT_ERR("ERR_INVALID_ARG", "%s is not allowed during CUDA Graph capture", verb);
    uint64_t va[256];
    int vrc = rt_ackpt_parse_verb(vid, toks, ntoks, va);
    if (vrc == -1 && vid != 8 && vid != 16 && vid != 19) return ACKPT_ERR("ERR_PARSE", "invalid arguments for checkpoint/dist verb");
    if (vid <= 5) return rt_ackpt_dispatch_dist(st, vid, vrc, va, toks, payload, payload_sz, errcode, errbuf, errsz);
    RtAsyncCkptState *A = rt_ackpt_ensure_init(st, errcode, errbuf, errsz);
    if (!A) return -1;
    if (vid <= 14) return rt_ackpt_dispatch_save(st, A, vid, vrc, va, toks, payload, payload_sz, errcode, errbuf, errsz);
    return rt_ackpt_dispatch_load(st, A, vid, vrc, va, toks, payload, payload_sz, errcode, errbuf, errsz);
}
#undef ACKPT_ERR

#endif /* ALIEN_ML_RT_CUDA_ASYNC_CKPT_H */
