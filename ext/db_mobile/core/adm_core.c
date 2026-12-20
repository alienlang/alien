/*
 * AlienDB Mobile Native C11 Core: Shell, thread-safe serve-loop DB thread,
 * section 8 memory/slot admission, section 9 trap drain, full bounded engine
 * create & open recovery protocols, and AlienTouch bridge hint validation.
 */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif

#include "adm_core.h"
#include "adm_apple_hooks.h"

#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

#define ADM_ABI_ERR_VEC_STUB          (-15)

#ifndef ADM_NO_NATIVE_ENGINE
extern int32_t alien_lib_init(void);
extern int32_t alien_lib_thread_detach(void);
extern int32_t alien_lib_shutdown(void);
extern const char *alien_last_error(void);
extern int64_t adm_profile_level(void);
extern int64_t adm_serve_loop(void *ctx);
extern int64_t adm_open_r1(void);
extern int64_t adm_step_r1(int64_t h, void *req_ptr, int64_t req_len);
extern int64_t adm_read_r1(int64_t h, void *dst_ptr, int64_t cap);
extern int64_t adm_exec_into_r1(int64_t h, void *req_ptr, int64_t req_len, void *dst_ptr, int64_t cap);
extern int64_t adm_get_r1(int64_t h, int64_t tid, int64_t pk, void *dst_ptr, int64_t cap);
extern int64_t adm_range_r1(int64_t h, int64_t tid, int64_t lo, int64_t hi, int64_t lim, void *dst_ptr, int64_t cap);
extern int64_t adm_load_ext_r1(int64_t h, const void *name_ptr, int64_t name_len, int64_t slot_tok, void *dst_ptr, int64_t cap);
extern int64_t adm_ckpt_attach_ext_r1(int64_t h, const void *name_ptr, int64_t name_len, int64_t slot_tok, void *dst_ptr, int64_t cap);
extern int64_t adm_close_r1(int64_t h);
__attribute__((weak)) int64_t adm_vec_bind_incarnation_r1(int64_t h, int64_t inc_id) {
    (void)h; (void)inc_id;
    return ADM_ABI_ERR_VEC_STUB;
}
__attribute__((weak)) int64_t adm_vec_reopen_ext_r1(int64_t h, const void *meta_ptr, int64_t meta_len,
                                                    int64_t slot_tok, void *dst_ptr, int64_t cap) {
    (void)h; (void)meta_ptr; (void)meta_len; (void)slot_tok; (void)dst_ptr; (void)cap;
    return ADM_ABI_ERR_VEC_STUB;
}
__attribute__((weak)) int64_t adm_vec_reopen_heap_r1(int64_t h, const void *meta_ptr, int64_t meta_len,
                                                     const void *raw_ptr, int64_t raw_len,
                                                     void *dst_ptr, int64_t cap) {
    (void)h; (void)meta_ptr; (void)meta_len; (void)raw_ptr; (void)raw_len; (void)dst_ptr; (void)cap;
    return ADM_ABI_ERR_VEC_STUB;
}
__attribute__((weak)) int64_t adm_vec_rebuild_r1(int64_t h, int64_t sid, void *dst_ptr, int64_t cap) {
    (void)h; (void)sid; (void)dst_ptr; (void)cap;
    return ADM_ABI_ERR_VEC_STUB;
}
__attribute__((weak)) int64_t adm_vec_drop_r1(int64_t h, int64_t sid, void *dst_ptr, int64_t cap) {
    (void)h; (void)sid; (void)dst_ptr; (void)cap;
    return ADM_ABI_ERR_VEC_STUB;
}
__attribute__((weak)) int64_t adm_vec_export_r1(int64_t h, int64_t sid, void *dst_ptr, int64_t cap) {
    (void)h; (void)sid; (void)dst_ptr; (void)cap;
    return ADM_ABI_ERR_VEC_STUB;
}
extern int32_t alien_ext_bytes_va_reserve(uint64_t byte_len, uint64_t *out_res_id);
extern int32_t alien_ext_bytes_va_release(uint64_t res_id);
extern int32_t alien_ext_bytes_va_quarantine_raw(uint64_t res_id, uint64_t foot_lo, uint64_t foot_hi);
extern int64_t alien_ext_bytes_register(const void *base, size_t len, uint64_t owner_tag, uint32_t unmap_mode, uint64_t res_id);
extern int32_t alien_ext_bytes_unpin(int64_t slot_tok);
extern int32_t alien_ext_bytes_revoke(int64_t slot_tok);
extern int32_t alien_ext_bytes_force_revoke_tag(uint64_t owner_tag, uint32_t flags);
#endif

#define ADM_EXT_BYTES_UNMAP_MUNMAP    1u
#define ADM_EXT_BYTES_REVOKE_QUAR     1u
#define ADM_EXT_BYTES_ERR_VA_CAP      (-4)
#define ADM_EXT_BYTES_ERR_NOMEM       (-3)
#define ADM_EXT_BYTES_ERR_UNMAP_FAIL  (-13)
#define ADM_MAX_SEG_META              448u
#define ADM_LOAD_CHUNK_BYTES          (1024u * 1024u)

#ifdef ADM_HAS_SEAL
extern int32_t adm_seal_alien_lib_init(void);
extern int32_t adm_seal_alien_lib_thread_detach(void);
extern int32_t adm_seal_alien_lib_shutdown(void);
extern const char *adm_seal_alien_last_error(void);
extern int64_t adm_seal_is_sealed_manifest(const void *ptr, int64_t n);
extern int64_t adm_seal_is_sealed_magic(const void *ptr, int64_t n);
extern int64_t adm_seal_keyring_open(const void *did, int64_t did_len, const void *ar, int64_t ar_len,
                                     int64_t gid, const void *sy, int64_t sy_len);
extern int64_t adm_seal_keyring_close(int64_t h);
extern int64_t adm_seal_manifest_seal(int64_t h, const void *req, int64_t req_len, void *dst, int64_t cap);
extern int64_t adm_seal_manifest_select_open(int64_t h, int64_t min_gen, const void *req, int64_t req_len,
                                             void *dst, int64_t cap);
extern int64_t adm_seal_segment_seal(int64_t h, int64_t seg_kind, const void *req, int64_t req_len,
                                     void *dst, int64_t cap);
extern int64_t adm_seal_segment_open(int64_t h, int64_t exp_kind, const void *req, int64_t req_len,
                                     void *dst, int64_t cap);
extern int64_t adm_seal_log_header_seal(int64_t h, int64_t seq, int64_t first_lsn, const void *salt,
                                        void *dst, int64_t cap);
extern int64_t adm_seal_log_header_open(int64_t h, const void *raw, int64_t raw_len, void *dst, int64_t cap);
extern int64_t adm_seal_log_frame_seal(int64_t h, const void *req, int64_t req_len, void *dst, int64_t cap);
extern int64_t adm_seal_log_frame_open(int64_t h, const void *req, int64_t req_len, void *dst, int64_t cap);
extern int64_t adm_seal_log_unseal(int64_t h, const void *req, int64_t req_len, void *dst, int64_t cap);
extern int64_t adm_seal_sync_seal(int64_t h, int64_t dir, const void *req, int64_t req_len,
                                  void *dst, int64_t cap);
extern int64_t adm_seal_sync_open(int64_t h, int64_t exp_dir, const void *env, int64_t env_len,
                                  void *dst, int64_t cap);
#endif

#define ADM_CMD_EXEC_READ             5
#define ADM_CMD_GET_PK                6
#define ADM_CMD_RANGE_PK              7
#define ADM_CMD_SEAL_CALL             20
#define ADM_CMD_EXT_CALL              21
#define ADM_CMD_VEC_BIND              22
#define ADM_CMD_VEC_REOPEN_HEAP       23
#define ADM_CMD_VEC_REBUILD           24
#define ADM_CMD_VEC_DROP              25
#define ADM_CMD_VEC_EXPORT            26

typedef int64_t (*AdmSealCallFn)(AdmShell *sh, void *arg);
#if defined(__x86_64__) || defined(__i386__)
#define ADM_R1_SPIN_ITERS             512
#else
#define ADM_R1_SPIN_ITERS             16384
#endif
#define ADM_I61_MIN                   (-(INT64_C(1) << 60))
#define ADM_I61_MAX                   ((INT64_C(1) << 60) - 1)

static inline void adm_cpu_pause(void) {
#if defined(__x86_64__) || defined(__i386__)
    __asm__ __volatile__("pause" ::: "memory");
#elif defined(__aarch64__) || defined(__arm__)
    __asm__ __volatile__("yield" ::: "memory");
#else
    atomic_signal_fence(memory_order_seq_cst);
#endif
}

#define ADM_DEFAULT_MEM_BUDGET        (UINT64_C(64) * 1024u * 1024u)
#define ADM_DEFAULT_MAX_SLOTS         8u
#define ADM_DEFAULT_RT_OVERHEAD       (UINT64_C(2) * 1024u * 1024u)
#define ADM_DEFAULT_BOOT_ALLOW        (UINT64_C(256) * 1024u)
#define ADM_DEFAULT_DESTROY_ALLOW     (UINT64_C(256) * 1024u)
#define ADM_DEFAULT_HEAP_BUDGET       (UINT64_C(8) * 1024u * 1024u)
#define ADM_MAX_LIVE_DBS              64u

/* Protocol opcodes (lib/db_mobile/proto.aln). */
#define ADM_OP_CREATE                 1u
#define ADM_OP_OPEN_SELECT            2u
#define ADM_OP_OPEN_BEGIN             3u
#define ADM_OP_INSPECT                4u
#define ADM_OP_LOAD                   5u
#define ADM_OP_OPEN_END               6u
#define ADM_OP_LOAD_CHUNK             9u
#define ADM_OP_OPEN_DEFS              10u
#define ADM_OP_WRITE                  16u
#define ADM_OP_GET                    18u
#define ADM_OP_QUERY                  19u
#define ADM_OP_SYNC_CREATE_GROUP      48u
#define ADM_OP_SYNC_JOIN              49u
#define ADM_OP_SYNC_PASS              50u
#define ADM_OP_SYNC_STEP              51u
#define ADM_OP_SYNC_ABORT             52u
#define ADM_OP_PERSISTED              64u
#define ADM_OP_FLUSHED                65u
#define ADM_OP_PERSIST_FAILED         66u
#define ADM_OP_WRITTEN                67u
#define ADM_OP_MANIFEST_PUBLISHED     68u
#define ADM_OP_MANIFEST_FAILED        69u
#define ADM_OP_MAINTAIN               70u
#define ADM_OP_CHECKPOINT_READ_CHUNK  71u
#define ADM_OP_CHECKPOINT_ATTACH_EXT  72u

/* ADMR status codes (lib/db_mobile/step_codec.aln). */
#define ADM_ADMR_STATUS_OK            0u
#define ADM_ADMR_STATUS_TOO_LARGE     1u
#define ADM_ADMR_STATUS_MAINT_REQ     109u
#define ADM_ADMR_STATUS_STORAGE_FULL  110u
#define ADM_ADMR_STATUS_BAD_REQ       901u
#define ADM_ADMR_STATUS_UNSUP_PROF    904u
#define ADM_ADMR_STATUS_DUR_UNAVAIL   905u
#define ADM_ADMR_STATUS_POISONED      909u
#define ADM_ADMR_STATUS_NOT_FOUND     912u
#define ADM_ADMR_STATUS_BUSY          913u
#define ADM_ADMR_STATUS_CORRUPT       914u

typedef enum AdmDbState {
    ADM_DB_LIVE = 0,
    ADM_DB_CLOSING = 1,
    ADM_DB_DRAINING = 2,
    ADM_DB_DRAINED = 3,
    ADM_DB_CLOSED = 4,
    ADM_DB_POISONED = 5
} AdmDbState;

typedef struct AdmObsSet {
    char (*items)[64];
    uint32_t cnt, cap;
    uint32_t *ht;    /* open-addressed 1-based indices into items (0 = empty) */
    uint32_t ht_cap; /* power of 2 */
} AdmObsSet;

typedef struct AdmSealSegEntry {
    char name[64];
    int64_t kind;
    uint64_t expected_len;
} AdmSealSegEntry;

typedef struct AdmMappedSegEntry {
    uint8_t map_kind; /* 0 = manifest seg, 1 = vec import copy, 2 = vec import external */
    char name[96];
    char stage_name[96];
    int64_t sid;
    size_t byte_len;
    int64_t slot_tok;
} AdmMappedSegEntry;

typedef struct AdmVecHeapEntry {
    int64_t sid;
    uint64_t retained_bytes;
} AdmVecHeapEntry;

struct AdmDbHandle {
    AdmShell *shell;
    AdmStoreHandle store_h;
    int64_t engine_handle;
    uint64_t reserved_bytes;
    bool slot_reserved;
    _Atomic int32_t state;
    AdmDurabilityLostFn dur_lost_cb;
    void *dur_lost_ctx;
    uint32_t dur_cb_inflight;
    pthread_t dur_cb_tid;

    /* Per-handle serialization mutex (recursive so trap drain on the trapping
     * host thread never self-deadlocks; strict order: op_mu -> adm_mu / call_mu -> q_mu). */
    pthread_mutex_t op_mu;

    /* Storage-command pump state populated during adm_db_open. */
    int32_t dur_mode;
    uint64_t active_log_seq;
    char active_log_name[64];
    uint64_t appended_lsn;
    uint64_t flushed_lsn;
    uint64_t next_ckpt_id;
    bool has_more_obsolete;
    AdmObsSet retry_obs;

    /* Reusable response scratch buffer to avoid per-call malloc churn. */
    uint8_t *scratch_buf;
    size_t scratch_cap;

    /* Committed pump response preserved when caller supplied undersized resp_cap. */
    uint8_t *pending_pump_resp;
    size_t pending_pump_len;

    /* Opt-in ADME v1 sealing state (active only when opened via adm_db_open_sealed). */
    bool sealed;
    bool scratch_sensitive;
    int64_t seal_kr;
    uint64_t manifest_gen;
    uint64_t active_log_offset;
    uint8_t active_log_salt[ADM_SEAL_SALT_BYTES];
    struct {
        uint64_t seq;
        uint8_t salt[ADM_SEAL_SALT_BYTES];
        uint64_t first_lsn;
        uint64_t replay_end_lsn;
    } seal_logs[ADM_MAX_LOGS];
    uint32_t seal_log_count;
    AdmSealSegEntry *seal_segs;
    uint32_t seal_seg_count;
    uint32_t seal_seg_cap;

    /* R2 POSIX mmap ext-bytes host state (active only in R1 direct mode when mmap_enabled). */
    bool mmap_active;
    bool vec_api_supported;
    int32_t mmap_override;
    uint64_t db_incarnation_tag;
    uint64_t vec_import_seq;
    AdmMappedSegEntry *mapped_segs;
    uint32_t mapped_seg_cap;
    _Atomic uint32_t mapped_seg_count;
    /* Per-SID heap-fallback vector memory accounting (Sol #4). */
    AdmVecHeapEntry *vec_heap_sids;
    uint32_t vec_heap_count;
    uint32_t vec_heap_cap;
    uint64_t vec_heap_retained_bytes;
    uint64_t vec_heap_extra_reserved;
    _Atomic uint64_t ckpt_state; /* bit0=cancel, bit1=publishing, bits2..63=generation */
    _Atomic bool ckpt_in_flight; /* true while adm_db_maintain_checkpoint holds active checkpoint */
    int32_t open_verify;         /* 0=default(full), 1=full, 2=lazy-block */
    int32_t seg_format;          /* 1=ADMS v1, 2=ADMS v2 (non-authoritative cache under op_mu) */
    uint16_t manifest_feat_flags;
    uint64_t next_log_seq;       /* monotonic next log seq (> engine-last-log-seq across ckpt/rot) */

    /* Deferred clean writable open-end state (materialized atomically via OP-OPEN-END before first mutation). */
    bool open_end_deferred;
    uint64_t def_next_log_seq;

    /* Adaptive readahead for large (>= 256 KiB) lazy-v2 mappings: starts MADV_RANDOM for fast cold open+q1,
     * promotes once to MADV_NORMAL on multi-query/range/checkpoint bursts so sequential/scan workloads fly. */
    void *lazy_adapt_base;
    size_t lazy_adapt_len;
    uint32_t lazy_adapt_reads;
};

#define ADM_CKPT_ST_CANCEL               UINT64_C(1)
#define ADM_CKPT_ST_PUBLISH              UINT64_C(2)
#define ADM_CKPT_ST_GEN_STEP             UINT64_C(4)
#define ADM_MAP_KIND_MANIFEST_SEG        0u
#define ADM_MAP_KIND_VEC_IMPORT_COPY     1u
#define ADM_MAP_KIND_VEC_IMPORT_EXTERNAL 2u

typedef int64_t (*AdmExtCallFn)(AdmShell *sh, void *arg);

struct AdmShell {
    AdmStore store;
    AdmEngineOps ops;
    bool lib_inited;

    /* Opt-in ADME v1 seal ops (populated via -DADM_HAS_SEAL or adm_shell_set_seal_ops). */
    AdmSealOps seal_ops;
    bool has_seal_ops;
    bool seal_lib_inited;
    bool seal_trapped;
    AdmSealCallFn q_seal_fn;
    void *q_seal_arg;

    /* R1 direct per-thread handle ops (used when native engine is linked instead of serve_loop). */
    bool use_r1_direct;
    bool direct_caller_mode;
    int32_t cached_profile_level;
    _Atomic bool mmap_enabled;
    pthread_t owner_tid;
    int64_t (*r1_open)(void);
    int64_t (*r1_step)(int64_t h, void *req_ptr, int64_t req_len);
    int64_t (*r1_read)(int64_t h, void *dst_ptr, int64_t cap);
    int64_t (*r1_exec_into)(int64_t h, void *req_ptr, int64_t req_len, void *dst_ptr, int64_t cap);
    int64_t (*r1_get_pk)(int64_t h, int64_t tid, int64_t pk, void *dst_ptr, int64_t cap);
    int64_t (*r1_range_pk)(int64_t h, int64_t tid, int64_t lo, int64_t hi, int64_t lim, void *dst_ptr, int64_t cap);
    int64_t (*r1_load_ext)(int64_t h, const void *name_ptr, int64_t name_len, int64_t slot_tok, void *dst_ptr, int64_t cap);
    int64_t (*r1_ckpt_attach_ext)(int64_t h, const void *name_ptr, int64_t name_len, int64_t slot_tok, void *dst_ptr, int64_t cap);
    int64_t (*r1_vec_bind_inc)(int64_t h, int64_t inc_id);
    int64_t (*r1_vec_reopen_ext)(int64_t h, const void *meta_ptr, int64_t meta_len, int64_t slot_tok, void *dst_ptr, int64_t cap);
    int64_t (*r1_vec_reopen_heap)(int64_t h, const void *meta_ptr, int64_t meta_len, const void *raw_ptr, int64_t raw_len, void *dst_ptr, int64_t cap);
    int64_t (*r1_vec_rebuild)(int64_t h, int64_t sid, void *dst_ptr, int64_t cap);
    int64_t (*r1_vec_drop)(int64_t h, int64_t sid, void *dst_ptr, int64_t cap);
    int64_t (*r1_vec_export)(int64_t h, int64_t sid, void *dst_ptr, int64_t cap);
    int64_t (*r1_close)(int64_t h);
    AdmExtCallFn q_ext_fn;
    void *q_ext_arg;

    /* Section 8 memory/slot admission & live DB lifecycle state (protected by adm_mu). */
    pthread_mutex_t adm_mu;
    pthread_cond_t adm_cv;
    uint64_t process_mem_budget;
    uint32_t max_open_slots;
    uint64_t runtime_overhead_bytes;
    uint64_t bootstrap_allowance_bytes;
    uint64_t destroy_allowance_bytes;
    uint64_t default_heap_budget;
    uint64_t reserved_bytes;
    uint32_t reserved_slots;

    /* Live open databases tracked for section 9 trap drain (protected by adm_mu). */
    AdmDbHandle *live_dbs[ADM_MAX_LIVE_DBS];

    /* Producer serialization mutex across the entire send-and-wait command transaction (C1 / H7). */
    pthread_mutex_t call_mu;

    /* Serve-loop / R1 worker host command queue (protected by q_mu; R1 uses atomic spin-wait fast path). */
    pthread_mutex_t q_mu;
    pthread_cond_t q_cv_req;
    pthread_cond_t q_cv_rep;
    pthread_t db_thread;
    bool thread_started;
    bool thread_running;
    bool shutdown_requested;
    bool trapped;

    _Atomic uint32_t r1_req;   /* 0=idle, 1=req-ready, 2=worker-sleeping */
    _Atomic uint32_t r1_rep;   /* 0=idle, 1=rep-ready, 2=caller-sleeping */
    _Atomic uint32_t r1_dead;  /* 0=alive, 1=stopped-or-trapped */

    bool q_has_req;
    bool q_has_rep;
    bool q_shutdown;
    int64_t q_op;
    int64_t q_h;
    void *q_ptr;
    int64_t q_len;
    void *q_dst;
    int64_t q_cap;
    int64_t q_arg0;
    int64_t q_arg1;
    int64_t q_arg2;
    int64_t q_arg3;
    int64_t q_rc;

    /* Worker-private command pointer snapshotted under q_mu inside adm_host_wait_cmd (C1). */
    void *worker_cmd_ptr;
    uint8_t q_scratch[384];
};

static int32_t seal_cleanup_db_handle(AdmDbHandle *db);
static void worker_cleanup_all_seal_keyrings(AdmShell *sh);
static int32_t db_check_live(AdmDbHandle *h);
static int32_t db_ensure_writable_materialized_locked(AdmDbHandle *h, uint32_t *out_admr_st);
static int32_t db_ensure_materialized_admr_locked(AdmDbHandle *h, uint8_t *resp_buf, size_t resp_cap,
                                                  size_t *out_resp_len, bool *out_wrote_admr);

/* --------------------------------------------------------------------------
 * Minimal ADMQ / ADMR Mv encoder & decoder (matching lib/db_mobile/proto.aln)
 * -------------------------------------------------------------------------- */

typedef struct AdmBuf {
    uint8_t *data;
    size_t len;
    size_t cap;
    bool oom;
    bool sensitive;
} AdmBuf;

static void abuf_init(AdmBuf *b, size_t cap) {
    b->data = (cap > 0u) ? (uint8_t *)malloc(cap) : NULL;
    b->len = 0u;
    b->cap = (b->data != NULL) ? cap : 0u;
    b->oom = (cap > 0u && b->data == NULL);
    b->sensitive = false;
}

static void abuf_free(AdmBuf *b) {
    if (b->sensitive && b->data != NULL && b->cap > 0u) adm_seal_wipe_bytes(b->data, b->cap);
    free(b->data);
    memset(b, 0, sizeof(*b));
}

static void abuf_reserve(AdmBuf *b, size_t add) {
    if (b->oom) return;
    if (add > SIZE_MAX - b->len) { b->oom = true; return; }
    size_t need = b->len + add;
    if (need <= b->cap) return;
    size_t ncap = (b->cap > 0u) ? b->cap : 256u;
    while (ncap < need) {
        if (ncap > SIZE_MAX / 2u) { ncap = need; break; }
        ncap *= 2u;
    }
    uint8_t *p = b->sensitive ? (uint8_t *)malloc(ncap) : (uint8_t *)realloc(b->data, ncap);
    if (p == NULL) { b->oom = true; return; }
    if (b->sensitive) {
        if (b->data != NULL && b->len > 0u) memcpy(p, b->data, b->len);
        if (b->data != NULL && b->cap > 0u) adm_seal_wipe_bytes(b->data, b->cap);
        free(b->data);
    }
    b->data = p;
    b->cap = ncap;
}

static void abuf_put(AdmBuf *b, const void *p, size_t n) {
    if (n == 0u || b->oom) return;
    abuf_reserve(b, n);
    if (!b->oom) { memcpy(b->data + b->len, p, n); b->len += n; }
}

static void abuf_u8(AdmBuf *b, uint8_t v) { abuf_put(b, &v, 1u); }
static void abuf_u32(AdmBuf *b, uint32_t v) { uint8_t t[4]; adm_put_le32(t, v); abuf_put(b, t, 4u); }
static void abuf_i64(AdmBuf *b, int64_t v) { uint8_t t[8]; adm_put_le64(t, (uint64_t)v); abuf_put(b, t, 8u); }
static void mv_put_null(AdmBuf *b) { abuf_u8(b, 0u); }
static void mv_put_bool(AdmBuf *b, bool v) { abuf_u8(b, v ? 2u : 1u); }
static void mv_put_int(AdmBuf *b, int64_t v) { abuf_u8(b, 3u); abuf_i64(b, v); }
static void mv_put_str(AdmBuf *b, const char *s) { size_t n = strlen(s); abuf_u8(b, 5u); abuf_u32(b, (uint32_t)n); abuf_put(b, s, n); }
static void mv_put_bytes(AdmBuf *b, const uint8_t *p, size_t n) { abuf_u8(b, 6u); abuf_u32(b, (uint32_t)n); abuf_put(b, p, n); }
static void mv_put_list(AdmBuf *b, uint32_t cnt) { abuf_u8(b, 7u); abuf_u32(b, cnt); }

static void admq_write_hdr(uint8_t *dst, uint32_t total, uint32_t op) {
    memcpy(dst, "ADMQ", 4u);
    adm_put_le32(dst + 4u, ADM_ADMP_VERSION);
    adm_put_le32(dst + 8u, total);
    adm_put_le32(dst + 12u, op);
}

static bool build_admq(AdmBuf *msg, uint32_t op, const AdmBuf *body) {
    if (body->oom || body->len > ADM_ADMQ_MAX_BYTES - 20u) return false;
    msg->len = 0u;
    msg->oom = false;
    uint8_t hdr[16];
    admq_write_hdr(hdr, (uint32_t)(16u + body->len + 4u), op);
    abuf_put(msg, hdr, 16u);
    abuf_put(msg, body->data, body->len);
    if (msg->oom) return false;
    abuf_u32(msg, adm_crc32c(msg->data, msg->len));
    return !msg->oom;
}

typedef struct AdmMvCur {
    const uint8_t *p;
    size_t len;
    size_t pos;
} AdmMvCur;

static bool parse_admr_header(const uint8_t *resp, size_t len, uint32_t *out_status, AdmMvCur *cur) {
    if (resp == NULL || out_status == NULL || cur == NULL ||
        len < ADM_ADMP_MIN_BYTES || len > ADM_ADMR_MAX_BYTES) return false;
    if (adm_hc_admr_header(resp, (uint32_t)len, adm_crc32c(resp, len - 4u), out_status) != 1) return false;
    cur->p = resp + 16; cur->len = len - 20u; cur->pos = 0u;
    return true;
}

static bool mv_rd_list(AdmMvCur *c, uint32_t *cnt) {
    if (c->pos + 5u > c->len || c->p[c->pos] != 7u) return false;
    *cnt = adm_get_le32(c->p + c->pos + 1u); c->pos += 5u; return true;
}

static bool mv_rd_bool(AdmMvCur *c, bool *v) {
    if (c->pos + 1u > c->len || (c->p[c->pos] != 1u && c->p[c->pos] != 2u)) return false;
    *v = (c->p[c->pos++] == 2u); return true;
}

static bool mv_rd_int(AdmMvCur *c, int64_t *v) {
    if (c->pos + 9u > c->len || c->p[c->pos] != 3u) return false;
    *v = (int64_t)adm_get_le64(c->p + c->pos + 1u); c->pos += 9u; return true;
}

static bool mv_rd_span(AdmMvCur *c, uint8_t want_tag, const uint8_t **out_p, size_t *out_n) {
    if (c->pos + 5u > c->len || c->p[c->pos] != want_tag) return false;
    uint32_t n = adm_get_le32(c->p + c->pos + 1u);
    c->pos += 5u;
    if ((size_t)n > c->len - c->pos) return false;
    *out_p = c->p + c->pos; *out_n = (size_t)n; c->pos += (size_t)n;
    return true;
}

static bool mv_skip_depth(AdmMvCur *c, int depth) {
    (void)depth;
    int64_t next = adm_hc_mv_skip(c->p, (uint64_t)c->len, (uint64_t)c->pos);
    if (next < 0) return false;
    c->pos = (size_t)next;
    return true;
}

static int32_t map_admr_status(uint32_t status) { return adm_hc_map_err(0, (int64_t)status); }
static int32_t map_vec_admr_status(uint32_t status) { return adm_hc_map_err(1, (int64_t)status); }
static int32_t map_abi_error(int64_t code) { return adm_hc_map_abi_err(code); }

static inline bool shell_check_direct_owner(const AdmShell *sh) {
    return sh == NULL || !sh->direct_caller_mode || pthread_equal(pthread_self(), sh->owner_tid);
}

/* --------------------------------------------------------------------------
 * Serve-loop 24-byte LE host queue callbacks (lib/db_mobile/ffi_serve_native.aln)
 * -------------------------------------------------------------------------- */

static void worker_cleanup_all_seal_keyrings(AdmShell *sh) {
    if (sh == NULL || !sh->has_seal_ops || sh->seal_ops.keyring_close == NULL) {
        return;
    }
    pthread_mutex_lock(&sh->adm_mu);
    for (size_t i = 0; i < ADM_MAX_LIVE_DBS; i++) {
        AdmDbHandle *db = sh->live_dbs[i];
        if (db != NULL && db->sealed && db->seal_kr > 0) {
            if (!sh->seal_trapped) {
                (void)sh->seal_ops.keyring_close(db->seal_kr);
            }
            db->seal_kr = 0;
            db->sealed = false;
            db->active_log_offset = 0u;
            adm_seal_wipe_bytes(db->active_log_salt, sizeof(db->active_log_salt));
            adm_seal_wipe_bytes(db->seal_logs, sizeof(db->seal_logs));
            db->seal_log_count = 0u;
        }
    }
    pthread_mutex_unlock(&sh->adm_mu);
}

int32_t adm_host_wait_cmd(void *vctx, void *out_cmd_24b) {
    AdmShell *sh = (AdmShell *)vctx;
    if (sh == NULL || out_cmd_24b == NULL) {
        return 0;
    }
    pthread_mutex_lock(&sh->q_mu);
    for (;;) {
        while (!sh->q_has_req) {
            pthread_cond_wait(&sh->q_cv_req, &sh->q_mu);
        }
        if (sh->q_shutdown) {
            sh->worker_cmd_ptr = NULL;
            sh->q_has_req = false;
            pthread_mutex_unlock(&sh->q_mu);
            return 0;
        }
        if (sh->q_op == ADM_CMD_SEAL_CALL) {
            AdmSealCallFn sfn = sh->q_seal_fn;
            void *sarg = sh->q_seal_arg;
            sh->q_has_req = false;
            pthread_mutex_unlock(&sh->q_mu);
            int64_t src = (sfn != NULL) ? sfn(sh, sarg) : ADM_ABI_ERR_RANGE;
            bool strap = (src == 0 && sh->seal_ops.last_error != NULL &&
                          sh->seal_ops.last_error() != NULL);
            pthread_mutex_lock(&sh->q_mu);
            if (strap) {
                sh->seal_trapped = true;
                src = ADM_ABI_ERR_POISONED;
            }
            sh->q_rc = src;
            sh->q_has_rep = true;
            pthread_cond_signal(&sh->q_cv_rep);
            continue;
        }
        break;
    }
    uint8_t *b = (uint8_t *)out_cmd_24b;
    adm_put_le64(b + 0, (uint64_t)sh->q_op);
    adm_put_le64(b + 8, (uint64_t)sh->q_h);
    adm_put_le64(b + 16, (uint64_t)sh->q_len);
    /* Populate extended scratch payload for serve-loop vector fallback opcodes 23 & 26 (Sol #7). */
    if (sh->q_op == ADM_CMD_VEC_REOPEN_HEAP && sh->q_dst != NULL &&
        sh->q_cap >= 47 && sh->q_cap <= 292) {
        adm_put_le32(sh->q_scratch + 24u, (uint32_t)sh->q_cap);
        memcpy(sh->q_scratch + 28u, sh->q_dst, (size_t)sh->q_cap);
    } else if (sh->q_op == ADM_CMD_VEC_EXPORT) {
        adm_put_le64(sh->q_scratch + 24u, (uint64_t)sh->q_arg0);
    }
    /* Snapshot q_ptr under q_mu into worker-private storage (C1). */
    sh->worker_cmd_ptr = sh->q_ptr;
    sh->q_has_req = false;
    pthread_mutex_unlock(&sh->q_mu);
    return 1;
}

void *adm_host_cmd_ptr(void *vctx) {
    AdmShell *sh = (AdmShell *)vctx;
    return (sh != NULL) ? sh->worker_cmd_ptr : NULL;
}

void *adm_host_cmd_scratch(void *vctx) {
    AdmShell *sh = (AdmShell *)vctx;
    return (sh != NULL) ? (void *)sh->q_scratch : NULL;
}

int32_t adm_host_post_reply(void *vctx, int64_t rc) {
    AdmShell *sh = (AdmShell *)vctx;
    if (sh == NULL) {
        return -1;
    }
    pthread_mutex_lock(&sh->q_mu);
    sh->q_rc = rc;
    sh->q_has_rep = true;
    pthread_cond_signal(&sh->q_cv_rep);
    pthread_mutex_unlock(&sh->q_mu);
    return 0;
}

static void *db_thread_main(void *arg) {
    AdmShell *sh = (AdmShell *)arg;
    int64_t ret = sh->ops.serve_loop(sh);
    const char *err = (sh->ops.last_error != NULL) ? sh->ops.last_error() : NULL;
    worker_cleanup_all_seal_keyrings(sh);
    if (sh->seal_lib_inited && sh->seal_ops.thread_detach != NULL) {
        (void)sh->seal_ops.thread_detach();
    }
    if (sh->ops.thread_detach != NULL) {
        (void)sh->ops.thread_detach();
    }
    pthread_mutex_lock(&sh->q_mu);
    /* Require unexpected exit OR (ret == 0 && err != NULL && no shutdown reply) to mark trapped. */
    if (!sh->shutdown_requested || (ret == 0 && err != NULL && !sh->q_has_rep)) {
        sh->trapped = true;
    }
    sh->thread_running = false;
    pthread_cond_broadcast(&sh->q_cv_rep);
    pthread_mutex_unlock(&sh->q_mu);
    return NULL;
}

/* Dedicated R1 direct per-thread handle worker loop with adaptive spin-wait + condvar idle sleep. */
static void *db_thread_r1_main(void *arg) {
    AdmShell *sh = (AdmShell *)arg;
    bool trapped = false;
    for (;;) {
        bool got = false;
        for (int spin = 0; spin < ADM_R1_SPIN_ITERS; spin++) {
            if (atomic_load_explicit(&sh->r1_req, memory_order_acquire) == 1u) {
                atomic_store_explicit(&sh->r1_req, 0u, memory_order_relaxed);
                got = true;
                break;
            }
            adm_cpu_pause();
        }
        if (!got) {
            pthread_mutex_lock(&sh->q_mu);
            uint32_t expected = 0u;
            if (atomic_compare_exchange_strong_explicit(&sh->r1_req, &expected, 2u,
                                                        memory_order_acq_rel, memory_order_acquire)) {
                while (atomic_load_explicit(&sh->r1_req, memory_order_acquire) == 2u) {
                    pthread_cond_wait(&sh->q_cv_req, &sh->q_mu);
                }
            }
            atomic_store_explicit(&sh->r1_req, 0u, memory_order_relaxed);
            pthread_mutex_unlock(&sh->q_mu);
        }

        if (sh->q_shutdown) {
            sh->q_rc = 0;
            uint32_t prev = atomic_exchange_explicit(&sh->r1_rep, 1u, memory_order_acq_rel);
            if (prev == 2u) {
                pthread_mutex_lock(&sh->q_mu);
                pthread_cond_signal(&sh->q_cv_rep);
                pthread_mutex_unlock(&sh->q_mu);
            }
            break;
        }

        int64_t op = sh->q_op;
        int64_t h = sh->q_h;
        void *ptr = sh->q_ptr;
        int64_t len = sh->q_len;
        void *dst = sh->q_dst;
        int64_t cap = sh->q_cap;
        int64_t rc = 0;

        if (op == ADM_CMD_SEAL_CALL) {
            AdmSealCallFn sfn = sh->q_seal_fn;
            void *sarg = sh->q_seal_arg;
            rc = (sfn != NULL) ? sfn(sh, sarg) : ADM_ABI_ERR_RANGE;
            if (rc == 0 && sh->seal_ops.last_error != NULL && sh->seal_ops.last_error() != NULL) {
                sh->seal_trapped = true;
                rc = ADM_ABI_ERR_POISONED;
            }
        } else if (op == ADM_CMD_EXT_CALL) {
            AdmExtCallFn efn = sh->q_ext_fn;
            void *earg = sh->q_ext_arg;
            rc = (efn != NULL) ? efn(sh, earg) : ADM_ABI_ERR_RANGE;
        } else if (op == ADM_CMD_EXEC_READ) {
            rc = sh->r1_exec_into(h, ptr, len, dst, cap);
        } else if (op == ADM_CMD_GET_PK) {
            rc = sh->r1_get_pk(h, sh->q_arg0, sh->q_arg1, dst, cap);
        } else if (op == ADM_CMD_RANGE_PK) {
            rc = sh->r1_range_pk(h, sh->q_arg0, sh->q_arg1, sh->q_arg2, sh->q_arg3, dst, cap);
        } else if (op == ADM_CMD_OPEN) {
            rc = sh->r1_open();
        } else if (op == ADM_CMD_EXEC) {
            rc = sh->r1_step(h, ptr, len);
        } else if (op == ADM_CMD_READ) {
            rc = sh->r1_read(h, ptr, len);
        } else if (op == ADM_CMD_CLOSE) {
            rc = sh->r1_close(h);
        } else {
            rc = ADM_ABI_ERR_RANGE;
        }

        /* Alien --lib C-ABI trap handler returns 0 and sets alien_last_error().
         * Check last_error() on ADM_CMD_EXT_CALL too so FFI traps inside attach never masquerade as fallback! */
        if (op == ADM_CMD_EXT_CALL) {
            if (sh->ops.last_error != NULL && sh->ops.last_error() != NULL) {
                trapped = true;
                break;
            }
        } else if (op != ADM_CMD_SEAL_CALL &&
            ((op != ADM_CMD_CLOSE && rc == 0) ||
             (rc == 0 && sh->ops.last_error != NULL && sh->ops.last_error() != NULL))) {
            trapped = true;
            break;
        }

        sh->q_rc = rc;
        uint32_t prev = atomic_exchange_explicit(&sh->r1_rep, 1u, memory_order_acq_rel);
        if (prev == 2u) {
            pthread_mutex_lock(&sh->q_mu);
            pthread_cond_signal(&sh->q_cv_rep);
            pthread_mutex_unlock(&sh->q_mu);
        }
    }

    worker_cleanup_all_seal_keyrings(sh);
    if (sh->seal_lib_inited && sh->seal_ops.thread_detach != NULL) {
        (void)sh->seal_ops.thread_detach();
    }
    if (sh->ops.thread_detach != NULL) {
        (void)sh->ops.thread_detach();
    }
    pthread_mutex_lock(&sh->q_mu);
    if (trapped || !sh->shutdown_requested) {
        sh->trapped = true;
    }
    sh->thread_running = false;
    atomic_store_explicit(&sh->r1_dead, 1u, memory_order_release);
    atomic_store_explicit(&sh->r1_rep, 1u, memory_order_release);
    pthread_cond_broadcast(&sh->q_cv_rep);
    pthread_mutex_unlock(&sh->q_mu);
    return NULL;
}

/* --------------------------------------------------------------------------
 * Section 8 memory and slot admission
 * -------------------------------------------------------------------------- */

static bool add_u64_checked(uint64_t a, uint64_t b, uint64_t *out) {
    if (a > UINT64_MAX - b) return false;
    *out = a + b;
    return true;
}

static int32_t admit_reserve(AdmShell *sh, uint32_t slots, uint64_t bytes,
                             uint64_t jetsam_check_bytes, bool check_jetsam) {
    pthread_mutex_lock(&sh->adm_mu);
    uint64_t new_bytes = 0;
    if (slots > sh->max_open_slots || sh->reserved_slots > sh->max_open_slots - slots ||
        !add_u64_checked(sh->reserved_bytes, bytes, &new_bytes) || new_bytes > sh->process_mem_budget ||
        (check_jetsam && jetsam_check_bytes > adm_apple_proc_available_memory())) {
        pthread_mutex_unlock(&sh->adm_mu);
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    sh->reserved_slots += slots;
    sh->reserved_bytes = new_bytes;
    pthread_mutex_unlock(&sh->adm_mu);
    return ADM_OK;
}

static void admit_release(AdmShell *sh, uint32_t slots, uint64_t bytes) {
    pthread_mutex_lock(&sh->adm_mu);
    sh->reserved_slots = (sh->reserved_slots >= slots) ? (sh->reserved_slots - slots) : 0u;
    sh->reserved_bytes = (sh->reserved_bytes >= bytes) ? (sh->reserved_bytes - bytes) : 0u;
    pthread_mutex_unlock(&sh->adm_mu);
}

/* --------------------------------------------------------------------------
 * Process-wide R2 whole-edition unmap-failure quarantine & DB-thread ext_bytes
 * -------------------------------------------------------------------------- */

static pthread_mutex_t g_unmap_quar_mu = PTHREAD_MUTEX_INITIALIZER;
static AdmQuarEntry g_unmap_quar[ADM_QUAR_CAP];
static bool g_unmap_quar_overflow = false;
static _Atomic uint64_t g_next_db_incarnation = 1u;

static void unmap_quarantine_mark(const char *enc_name, const char *ed_id) {
    pthread_mutex_lock(&g_unmap_quar_mu);
    adm_store_quar_mark(g_unmap_quar, &g_unmap_quar_overflow, enc_name, ed_id);
    pthread_mutex_unlock(&g_unmap_quar_mu);
}

static void db_mark_unmap_quar(AdmStoreHandle *sh, AdmStore *fallback_store) {
    if (sh == NULL) return;
    unmap_quarantine_mark(sh->enc_name, sh->ed_id);
    AdmStore *st = (sh->store != NULL) ? sh->store : fallback_store;
    if (st != NULL) adm_store_mark_unmap_quarantine(st, sh->enc_name, sh->ed_id);
}

static bool unmap_quarantine_is_edition_blocked(const char *enc_name, const char *ed_id) {
    pthread_mutex_lock(&g_unmap_quar_mu);
    bool blocked = adm_store_quar_has(g_unmap_quar, g_unmap_quar_overflow, enc_name, ed_id);
    pthread_mutex_unlock(&g_unmap_quar_mu);
    return blocked;
}

/* Trusted one-use per-TC pending vector mapping binding verified BEFORE ffi-handle-take / wrap (Sol #1, Opus M1). */
typedef struct AdmVecPendingBind {
    bool active;
    int64_t slot_tok;
    uint64_t db_inc_id;
    char imp_id[96];
} AdmVecPendingBind;

static _Thread_local AdmVecPendingBind g_vec_pending_bind;

#ifndef ADM_NO_NATIVE_ENGINE
static void vec_pending_bind_set(int64_t slot_tok, uint64_t inc_id, const char *imp_id) {
    memset(&g_vec_pending_bind, 0, sizeof(g_vec_pending_bind));
    if (slot_tok > 0 && inc_id > 0u && imp_id != NULL && imp_id[0] != '\0') {
        g_vec_pending_bind.active = true;
        g_vec_pending_bind.slot_tok = slot_tok;
        g_vec_pending_bind.db_inc_id = inc_id;
        snprintf(g_vec_pending_bind.imp_id, sizeof(g_vec_pending_bind.imp_id), "%s", imp_id);
    }
}

static void vec_pending_bind_clear(void) {
    memset(&g_vec_pending_bind, 0, sizeof(g_vec_pending_bind));
}
#endif

int32_t adm_host_vec_consume_pending_bind(int64_t slot_tok, int64_t inc_id,
                                          const void *meta_ptr, int64_t meta_len) {
    if (!g_vec_pending_bind.active) {
        return 0;
    }
    bool ok = false;
    if (slot_tok > 0 && inc_id > 0 && meta_ptr != NULL && meta_len > 36 && meta_len <= 292 &&
        g_vec_pending_bind.slot_tok == slot_tok &&
        g_vec_pending_bind.db_inc_id == (uint64_t)inc_id) {
        size_t ilen = (size_t)(meta_len - 36);
        const uint8_t *mp = (const uint8_t *)meta_ptr;
        if (strlen(g_vec_pending_bind.imp_id) == ilen &&
            memcmp(g_vec_pending_bind.imp_id, mp + 36u, ilen) == 0) {
            ok = true;
        }
    }
    /* One-use trusted binding: always clear on consume. */
    memset(&g_vec_pending_bind, 0, sizeof(g_vec_pending_bind));
    return ok ? 1 : 0;
}

static void drain_all_live_dbs(AdmShell *sh);

/* Shared R1 atomic-exchange + spin + CAS-sleep wait under call_mu. */
static inline void shell_r1_dispatch_and_wait_locked(AdmShell *sh, bool stop_on_trap) {
    atomic_store_explicit(&sh->r1_rep, 0u, memory_order_relaxed);
    uint32_t prev = atomic_exchange_explicit(&sh->r1_req, 1u, memory_order_acq_rel);
    if (prev == 2u) {
        pthread_mutex_lock(&sh->q_mu);
        pthread_cond_signal(&sh->q_cv_req);
        pthread_mutex_unlock(&sh->q_mu);
    }
    for (int spin = 0; spin < ADM_R1_SPIN_ITERS; spin++) {
        if (atomic_load_explicit(&sh->r1_rep, memory_order_acquire) == 1u) return;
        adm_cpu_pause();
    }
    pthread_mutex_lock(&sh->q_mu);
    uint32_t expected = 0u;
    if (atomic_compare_exchange_strong_explicit(&sh->r1_rep, &expected, 2u,
                                                memory_order_acq_rel, memory_order_acquire)) {
        while (atomic_load_explicit(&sh->r1_rep, memory_order_acquire) == 2u &&
               (!stop_on_trap || (!sh->trapped && sh->thread_running))) {
            pthread_cond_wait(&sh->q_cv_rep, &sh->q_mu);
        }
    }
    pthread_mutex_unlock(&sh->q_mu);
}

/* Shared serve-loop mutex/condvar send-and-wait under call_mu + q_mu. */
static void shell_q_dispatch_and_wait_locked(AdmShell *sh) {
    sh->q_has_rep = false;
    sh->q_has_req = true;
    pthread_cond_signal(&sh->q_cv_req);
    while (!sh->q_has_rep && !sh->trapped && sh->thread_running) {
        pthread_cond_wait(&sh->q_cv_rep, &sh->q_mu);
    }
}

/* Dispatch a C callback on the owning R1 DB thread (with TC.ffi_depth == 0).
 * Worker is the sole publisher of terminal state: waits strictly for acquired completion (r1_rep == 1),
 * never exiting early while worker touches caller stack (Sol #2). */
static int32_t shell_call_ext(AdmShell *sh, AdmExtCallFn fn, void *arg, int64_t *out_rc) {
    if (sh == NULL || fn == NULL || !sh->use_r1_direct) return ADM_ERR_UNSUPPORTED_PLATFORM;
    if (sh->direct_caller_mode) {
        if (!pthread_equal(pthread_self(), sh->owner_tid)) return ADM_ERR_LOCKED;
        if (sh->trapped || !sh->thread_running) return ADM_ERR_UNKNOWN_OUTCOME;
        int64_t rc = fn(sh, arg);
        if (sh->ops.last_error != NULL && sh->ops.last_error() != NULL) {
            sh->trapped = true;
            sh->thread_running = false;
            atomic_store_explicit(&sh->r1_dead, 1u, memory_order_release);
            drain_all_live_dbs(sh);
            return ADM_ERR_UNKNOWN_OUTCOME;
        }
        if (out_rc != NULL) *out_rc = rc;
        return ADM_OK;
    }
    pthread_mutex_lock(&sh->call_mu);
    if (atomic_load_explicit(&sh->r1_dead, memory_order_acquire) != 0u) {
        pthread_mutex_unlock(&sh->call_mu);
        return ADM_ERR_UNKNOWN_OUTCOME;
    }
    sh->q_op = ADM_CMD_EXT_CALL;
    sh->q_ext_fn = fn;
    sh->q_ext_arg = arg;
    sh->q_shutdown = false;
    shell_r1_dispatch_and_wait_locked(sh, false);
    bool trapped = (atomic_load_explicit(&sh->r1_dead, memory_order_acquire) != 0u && !sh->shutdown_requested);
    if (!trapped) {
        pthread_mutex_lock(&sh->q_mu);
        trapped = sh->trapped;
        pthread_mutex_unlock(&sh->q_mu);
    }
    int64_t rc = sh->q_rc;
    pthread_mutex_unlock(&sh->call_mu);
    if (trapped) {
        drain_all_live_dbs(sh);
        return ADM_ERR_UNKNOWN_OUTCOME;
    }
    if (out_rc != NULL) *out_rc = rc;
    return ADM_OK;
}

typedef struct ExtForceRevokeArg {
    uint64_t tag;
    uint32_t flags;
} ExtForceRevokeArg;

static int64_t ext_cb_force_revoke_tag(AdmShell *sh, void *varg) {
    (void)sh;
#ifndef ADM_NO_NATIVE_ENGINE
    ExtForceRevokeArg *a = (ExtForceRevokeArg *)varg;
    return (int64_t)alien_ext_bytes_force_revoke_tag(a->tag, a->flags);
#else
    (void)varg;
    return 0;
#endif
}

typedef struct ExtRevokeOneArg {
    int64_t slot_tok;
} ExtRevokeOneArg;

static int64_t ext_cb_unpin_and_revoke(AdmShell *sh, void *varg) {
    (void)sh;
#ifndef ADM_NO_NATIVE_ENGINE
    ExtRevokeOneArg *a = (ExtRevokeOneArg *)varg;
    (void)alien_ext_bytes_unpin(a->slot_tok);
    return (int64_t)alien_ext_bytes_revoke(a->slot_tok);
#else
    (void)varg;
    return 0;
#endif
}

typedef struct ExtVecBindArg {
    int64_t engine_handle;
    int64_t inc_id;
} ExtVecBindArg;

static int64_t ext_cb_vec_bind_inc(AdmShell *sh, void *varg) {
    ExtVecBindArg *a = (ExtVecBindArg *)varg;
    if (sh == NULL || sh->r1_vec_bind_inc == NULL) {
        return ADM_ABI_ERR_BAD_HANDLE;
    }
    return sh->r1_vec_bind_inc(a->engine_handle, a->inc_id);
}

/* Unified unpin + revoke + quarantine + conditional COPY unlink helper (Opus M2; Sol #3).
 * Quarantines the edition on UNMAP_FAIL or failed worker dispatch, and unlinks stage_name
 * ONLY when is_copy && confirmed revoke == 0. */
static int32_t vec_revoke_token_and_cleanup(AdmDbHandle *db, int64_t slot_tok,
                                            bool is_copy, const char *stage_name,
                                            bool on_worker) {
    if (db == NULL || slot_tok <= 0) {
        return ADM_OK;
    }
    int64_t rrc = -1;
    int32_t cst = ADM_OK;
    if (on_worker) {
#ifndef ADM_NO_NATIVE_ENGINE
        (void)alien_ext_bytes_unpin(slot_tok);
        rrc = (int64_t)alien_ext_bytes_revoke(slot_tok);
#else
        rrc = 0;
#endif
    } else {
        ExtRevokeOneArg rarg;
        rarg.slot_tok = slot_tok;
        cst = shell_call_ext(db->shell, ext_cb_unpin_and_revoke, &rarg, &rrc);
    }
    if (cst != ADM_OK || rrc != 0) {
        if (cst != ADM_OK || rrc == ADM_EXT_BYTES_ERR_UNMAP_FAIL) {
            db_mark_unmap_quar(&db->store_h, (db->shell != NULL) ? &db->shell->store : NULL);
        }
        return ADM_ERR_UNMAP_FAILED;
    }
    if (is_copy && stage_name != NULL && stage_name[0] != '\0') {
        adm_store_vec_unlink_staged(&db->store_h, stage_name);
    }
    return ADM_OK;
}

static uint32_t obs_hash(const char *s, size_t n) {
    uint32_t h = 2166136261u;
    for (size_t i = 0u; i < n; i++) { h ^= (uint8_t)s[i]; h *= 16777619u; }
    return h;
}

static void obs_set_free(AdmObsSet *s) {
    free(s->items); free(s->ht);
    memset(s, 0, sizeof(*s));
}

static void obs_set_reindex(AdmObsSet *s) {
    if (s->ht == NULL || s->ht_cap == 0u) return;
    memset(s->ht, 0, (size_t)s->ht_cap * sizeof(uint32_t));
    uint32_t mask = s->ht_cap - 1u;
    for (uint32_t i = 0u; i < s->cnt; i++) {
        uint32_t slot = obs_hash(s->items[i], strlen(s->items[i])) & mask;
        while (s->ht[slot] != 0u) slot = (slot + 1u) & mask;
        s->ht[slot] = i + 1u;
    }
}

static bool obs_set_add(AdmObsSet *s, const char *name, size_t nlen) {
    if (name == NULL || nlen == 0u || nlen >= 64u) return true;
    if (s->ht_cap == 0u || (uint64_t)(s->cnt + 1u) * 2u > (uint64_t)s->ht_cap) {
        uint32_t ncap = (s->ht_cap > 0u) ? s->ht_cap : 128u;
        uint64_t need = (uint64_t)(s->cnt + 1u) * 2u;
        while ((uint64_t)ncap < need) {
            if (ncap > (UINT32_MAX >> 1)) return false;
            ncap <<= 1;
        }
        uint32_t *nht = (uint32_t *)malloc((size_t)ncap * sizeof(uint32_t));
        if (nht == NULL) return false;
        free(s->ht); s->ht = nht; s->ht_cap = ncap;
        obs_set_reindex(s);
    }
    uint32_t mask = s->ht_cap - 1u;
    uint32_t slot = obs_hash(name, nlen) & mask;
    while (s->ht[slot] != 0u) {
        const char *cur = s->items[s->ht[slot] - 1u];
        if (strncmp(cur, name, nlen) == 0 && cur[nlen] == '\0') return true;
        slot = (slot + 1u) & mask;
    }
    if (s->cnt >= s->cap) {
        if (s->cap > (UINT32_MAX >> 1)) return false;
        uint32_t ncap = (s->cap > 0u) ? (s->cap * 2u) : 64u;
        char (*ni)[64] = (char (*)[64])realloc(s->items, (size_t)ncap * 64u);
        if (ni == NULL) return false;
        s->items = ni; s->cap = ncap;
    }
    memcpy(s->items[s->cnt], name, nlen);
    s->items[s->cnt][nlen] = '\0';
    s->ht[slot] = ++s->cnt;
    return true;
}

static void db_free_dyn_tables(AdmDbHandle *db) {
    if (db == NULL) return;
    if (db->scratch_sensitive) {
        if (db->scratch_buf != NULL && db->scratch_cap > 0u) adm_seal_wipe_bytes(db->scratch_buf, db->scratch_cap);
        if (db->pending_pump_resp != NULL && db->pending_pump_len > 0u) adm_seal_wipe_bytes(db->pending_pump_resp, db->pending_pump_len);
    }
    free(db->scratch_buf); db->scratch_buf = NULL; db->scratch_cap = 0u;
    free(db->pending_pump_resp); db->pending_pump_resp = NULL; db->pending_pump_len = 0u;
    free(db->seal_segs);
    db->seal_segs = NULL;
    db->seal_seg_count = 0u;
    db->seal_seg_cap = 0u;
    free(db->mapped_segs);
    db->mapped_segs = NULL;
    db->mapped_seg_cap = 0u;
    atomic_store_explicit(&db->mapped_seg_count, 0u, memory_order_relaxed);
    free(db->vec_heap_sids);
    db->vec_heap_sids = NULL;
    db->vec_heap_count = 0u;
    db->vec_heap_cap = 0u;
    obs_set_free(&db->retry_obs);
    db->open_end_deferred = false;
    db->lazy_adapt_base = NULL;
    db->lazy_adapt_len = 0u;
}

static void *db_grow_arr(void *arr, uint32_t *cap, uint32_t need, size_t esz) {
    if (cap == NULL || esz == 0u || need > ADM_MAX_SEG_META) return NULL;
    if (need <= *cap) return arr;
    uint32_t ncap = (*cap == 0u) ? 8u : (*cap * 2u);
    while (ncap < need) ncap *= 2u;
    if (ncap > ADM_MAX_SEG_META) ncap = ADM_MAX_SEG_META;
    if ((size_t)ncap > SIZE_MAX / esz) return NULL;
    void *p = realloc(arr, (size_t)ncap * esz);
    if (p == NULL) return NULL;
    *cap = ncap;
    return p;
}

static bool db_ensure_mapped_cap(AdmDbHandle *db, uint32_t need) {
    if (need <= db->mapped_seg_cap) return true;
    AdmMappedSegEntry *p = (AdmMappedSegEntry *)db_grow_arr(db->mapped_segs, &db->mapped_seg_cap, need, sizeof(*db->mapped_segs));
    if (p == NULL) return false;
    db->mapped_segs = p;
    return true;
}
static bool db_ensure_seal_seg_cap(AdmDbHandle *db, uint32_t need) {
    if (need <= db->seal_seg_cap) return true;
    AdmSealSegEntry *p = (AdmSealSegEntry *)db_grow_arr(db->seal_segs, &db->seal_seg_cap, need, sizeof(*db->seal_segs));
    if (p == NULL) return false;
    db->seal_segs = p;
    return true;
}

/* Heap-fallback per-SID vector memory accounting helpers (Sol #4). */
static uint64_t vec_heap_find_bytes(const AdmDbHandle *db, int64_t sid) {
    if (db == NULL || db->vec_heap_sids == NULL) return 0u;
    for (uint32_t i = 0u; i < db->vec_heap_count; i++) {
        if (db->vec_heap_sids[i].sid == sid) {
            return db->vec_heap_sids[i].retained_bytes;
        }
    }
    return 0u;
}

static void vec_heap_drop_sid(AdmDbHandle *db, int64_t sid) {
    if (db == NULL || db->shell == NULL || db->vec_heap_sids == NULL) return;
    for (uint32_t i = 0u; i < db->vec_heap_count; i++) {
        if (db->vec_heap_sids[i].sid == sid) {
            uint64_t old_b = db->vec_heap_sids[i].retained_bytes;
            db->vec_heap_sids[i] = db->vec_heap_sids[db->vec_heap_count - 1u];
            db->vec_heap_count--;
            if (db->vec_heap_retained_bytes >= old_b) {
                db->vec_heap_retained_bytes -= old_b;
            } else {
                db->vec_heap_retained_bytes = 0u;
            }
            if (db->vec_heap_extra_reserved >= old_b) {
                db->vec_heap_extra_reserved -= old_b;
                admit_release(db->shell, 0u, old_b);
            } else if (db->vec_heap_extra_reserved > 0u) {
                admit_release(db->shell, 0u, db->vec_heap_extra_reserved);
                db->vec_heap_extra_reserved = 0u;
            }
            return;
        }
    }
}

static bool db_ensure_vec_heap_cap(AdmDbHandle *db, uint32_t need) {
    if (need <= db->vec_heap_cap) return true;
    AdmVecHeapEntry *p = (AdmVecHeapEntry *)db_grow_arr(db->vec_heap_sids, &db->vec_heap_cap, need, sizeof(*db->vec_heap_sids));
    if (p == NULL) return false;
    db->vec_heap_sids = p;
    return true;
}

static bool vec_heap_record_sid(AdmDbHandle *db, int64_t sid, uint64_t new_b) {
    if (db == NULL) return false;
    vec_heap_drop_sid(db, sid);
    if (db->vec_heap_count >= ADM_MAX_SEG_META || !db_ensure_vec_heap_cap(db, db->vec_heap_count + 1u)) {
        return false;
    }
    db->vec_heap_sids[db->vec_heap_count].sid = sid;
    db->vec_heap_sids[db->vec_heap_count].retained_bytes = new_b;
    db->vec_heap_count++;
    db->vec_heap_retained_bytes += new_b;
    db->vec_heap_extra_reserved += new_b;
    return true;
}

static void vec_heap_release_all(AdmDbHandle *db) {
    if (db == NULL || db->shell == NULL) return;
    if (db->vec_heap_extra_reserved > 0u) {
        admit_release(db->shell, 0u, db->vec_heap_extra_reserved);
        db->vec_heap_extra_reserved = 0u;
    }
    db->vec_heap_retained_bytes = 0u;
    db->vec_heap_count = 0u;
}

/* Force-revoke all host mappings belonging to db->db_incarnation_tag BEFORE releasing flock.
 * Heap-allocates staged_to_unlink when needed (zero 43 KB stack array, Opus L7); quarantines edition
 * if revoke cannot run or returns an error. */
static int32_t ext_db_force_revoke_all(AdmDbHandle *db) {
    if (db == NULL || db->shell == NULL || !db->shell->use_r1_direct || db->db_incarnation_tag == 0u) {
        return ADM_OK;
    }
    db->lazy_adapt_base = NULL;
    db->lazy_adapt_len = 0u;
    uint32_t cur_n = atomic_load_explicit(&db->mapped_seg_count, memory_order_relaxed);
    if (cur_n > ADM_MAX_SEG_META) cur_n = ADM_MAX_SEG_META;
    uint32_t staged_cnt = 0u;
    for (uint32_t i = 0u; i < cur_n; i++) {
        if (db->mapped_segs[i].map_kind == ADM_MAP_KIND_VEC_IMPORT_COPY &&
            db->mapped_segs[i].stage_name[0] != '\0') {
            staged_cnt++;
        }
    }
    char (*staged_to_unlink)[96] = NULL;
    if (staged_cnt > 0u) {
        staged_to_unlink = (char (*)[96])calloc(staged_cnt, 96u);
        if (staged_to_unlink != NULL) {
            uint32_t w = 0u;
            for (uint32_t i = 0u; i < cur_n && w < staged_cnt; i++) {
                if (db->mapped_segs[i].map_kind == ADM_MAP_KIND_VEC_IMPORT_COPY &&
                    db->mapped_segs[i].stage_name[0] != '\0') {
                    snprintf(staged_to_unlink[w], 96u, "%s", db->mapped_segs[i].stage_name);
                    w++;
                }
            }
            staged_cnt = w;
        } else {
            staged_cnt = 0u;
        }
    }
    ExtForceRevokeArg arg;
    arg.tag = db->db_incarnation_tag;
    arg.flags = ADM_EXT_BYTES_REVOKE_QUAR;
    int64_t rc = 0;
    int32_t cst = shell_call_ext(db->shell, ext_cb_force_revoke_tag, &arg, &rc);
    atomic_store_explicit(&db->mapped_seg_count, 0u, memory_order_release);
    if (cst != ADM_OK || rc != 0) {
        free(staged_to_unlink);
        db_mark_unmap_quar(&db->store_h, &db->shell->store);
        return ADM_ERR_UNMAP_FAILED;
    }
    /* Strict may_unlink separation: unlink ONLY engine-owned vec_staging/ copies AFTER confirmed revoke == 0. */
    for (uint32_t i = 0u; i < staged_cnt; i++) {
        adm_store_vec_unlink_staged(&db->store_h, staged_to_unlink[i]);
    }
    free(staged_to_unlink);
    return ADM_OK;
}

typedef struct ExtMapAttachArg {
    AdmStoreHandle *store_h;
    int64_t engine_handle;
    const char *seg_name;
    uint64_t expected_len;
    int seg_kind;
    uint64_t owner_tag;
    bool is_ckpt_attach;
    int64_t out_slot_tok;
    int32_t out_status; /* ADM_OK, ADM_ERR_CAPACITY_EXCEEDED (fallback), ADM_ERR_CORRUPT, ADM_ERR_UNMAP_FAILED */
    void *out_adapt_base;
    size_t out_adapt_len;
} ExtMapAttachArg;

#ifndef ADM_NO_NATIVE_ENGINE
/* Shared unmap-or-quarantine helper when alien_ext_bytes_register fails on a live mmap. */
static int32_t ext_unmap_or_quarantine_raw(void *base, size_t mlen, uint64_t res_id,
                                           AdmStoreHandle *sh, AdmStore *fallback_store) {
    if (munmap(base, mlen) == 0) {
        (void)alien_ext_bytes_va_release(res_id);
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    long pgsz = sysconf(_SC_PAGESIZE);
    uint64_t pg = (pgsz >= 4096) ? (uint64_t)pgsz : 4096u;
    uint64_t rounded = ((uint64_t)mlen + (pg - 1u)) & ~(pg - 1u);
    uint64_t flo = (uint64_t)(uintptr_t)base;
    (void)alien_ext_bytes_va_quarantine_raw(res_id, flo, flo + rounded);
    db_mark_unmap_quar(sh, fallback_store);
    return ADM_ERR_UNMAP_FAILED;
}
#endif

static int64_t ext_cb_map_register_attach(AdmShell *sh, void *varg) {
    ExtMapAttachArg *a = (ExtMapAttachArg *)varg;
    a->out_slot_tok = 0;
    a->out_status = ADM_ERR_CAPACITY_EXCEEDED;
    a->out_adapt_base = NULL;
    a->out_adapt_len = 0u;
#ifndef ADM_NO_NATIVE_ENGINE
    uint64_t res_id = 0u;
    int32_t vrc = alien_ext_bytes_va_reserve(a->expected_len, &res_id);
    if (vrc != 0) { a->out_status = ADM_ERR_CAPACITY_EXCEEDED; return (int64_t)vrc; }
    void *base = NULL;
    size_t mlen = 0u;
    bool adapt_rand = false;
    AdmStatus mst = a->is_ckpt_attach
        ? adm_store_handle_mmap_segment(a->store_h, a->seg_name, a->expected_len, a->seg_kind, &base, &mlen)
        : adm_store_handle_take_premmap(a->store_h, a->seg_name, a->expected_len, a->seg_kind, &base, &mlen, &adapt_rand);
    if (mst != ADM_OK) { (void)alien_ext_bytes_va_release(res_id); a->out_status = (int32_t)mst; return -1; }
    int64_t tok = alien_ext_bytes_register(base, mlen, a->owner_tag, ADM_EXT_BYTES_UNMAP_MUNMAP, res_id);
    if (tok <= 0) {
        a->out_status = ext_unmap_or_quarantine_raw(base, mlen, res_id, a->store_h, NULL);
        return tok;
    }
    uint8_t rbuf[512];
    int64_t arc = a->is_ckpt_attach
        ? sh->r1_ckpt_attach_ext(a->engine_handle, a->seg_name, (int64_t)strlen(a->seg_name), tok, rbuf, (int64_t)sizeof(rbuf))
        : sh->r1_load_ext(a->engine_handle, a->seg_name, (int64_t)strlen(a->seg_name), tok, rbuf, (int64_t)sizeof(rbuf));
    if (sh->ops.last_error != NULL && sh->ops.last_error() != NULL) {
        (void)alien_ext_bytes_unpin(tok);
        if (alien_ext_bytes_revoke(tok) != 0) db_mark_unmap_quar(a->store_h, NULL);
        a->out_status = ADM_ERR_POISONED;
        return 0;
    }
    if (arc < (int64_t)ADM_ADMP_MIN_BYTES) {
        (void)alien_ext_bytes_unpin(tok);
        if (alien_ext_bytes_revoke(tok) == ADM_EXT_BYTES_ERR_UNMAP_FAIL) {
            db_mark_unmap_quar(a->store_h, NULL); a->out_status = ADM_ERR_UNMAP_FAILED;
        } else {
            a->out_status = ADM_ERR_CAPACITY_EXCEEDED;
        }
        return arc;
    }
    uint32_t admr_st = adm_get_le32(rbuf + 12u);
    if (admr_st != ADM_ADMR_STATUS_OK) {
        (void)alien_ext_bytes_unpin(tok);
        if (alien_ext_bytes_revoke(tok) == ADM_EXT_BYTES_ERR_UNMAP_FAIL) {
            db_mark_unmap_quar(a->store_h, NULL); a->out_status = ADM_ERR_UNMAP_FAILED;
        } else if (admr_st == ADM_ADMR_STATUS_UNSUP_PROF) {
            a->out_status = ADM_ERR_UNSUPPORTED_PROFILE;
        } else {
            a->out_status = (admr_st == 111u) ? ADM_ERR_CAPACITY_EXCEEDED : map_admr_status(admr_st);
        }
        return -1;
    }
    a->out_slot_tok = tok;
    a->out_status = ADM_OK;
    if (adapt_rand) { a->out_adapt_base = base; a->out_adapt_len = mlen; }
    return 0;
#else
    (void)sh;
    return -1;
#endif
}

/* Record a mapped segment or standalone vector import token on db->mapped_segs; fails closed if 448-entry cap is full. */
static bool db_record_mapped_entry(AdmDbHandle *db, uint8_t map_kind, const char *name,
                                   const char *stage_name, int64_t sid, size_t byte_len, int64_t slot_tok) {
    uint32_t cur_n = (db != NULL) ? atomic_load_explicit(&db->mapped_seg_count, memory_order_relaxed) : 0u;
    if (db == NULL || name == NULL || slot_tok <= 0 || cur_n >= ADM_MAX_SEG_META ||
        !db_ensure_mapped_cap(db, cur_n + 1u)) {
        return false;
    }
    uint32_t idx = cur_n;
    db->mapped_segs[idx].map_kind = map_kind;
    snprintf(db->mapped_segs[idx].name, sizeof(db->mapped_segs[idx].name), "%s", name);
    if (stage_name != NULL && stage_name[0] != '\0') {
        snprintf(db->mapped_segs[idx].stage_name, sizeof(db->mapped_segs[idx].stage_name), "%s", stage_name);
    } else {
        db->mapped_segs[idx].stage_name[0] = '\0';
    }
    db->mapped_segs[idx].sid = sid;
    db->mapped_segs[idx].byte_len = byte_len;
    db->mapped_segs[idx].slot_tok = slot_tok;
    atomic_store_explicit(&db->mapped_seg_count, cur_n + 1u, memory_order_release);
    return true;
}

static bool db_record_mapped_seg(AdmDbHandle *db, const char *name, int64_t slot_tok) {
    return db_record_mapped_entry(db, ADM_MAP_KIND_MANIFEST_SEG, name, NULL, 0, 0u, slot_tok);
}

/* Revoke and remove one mapped segment or vector import by name BEFORE unlinkat (S6 invariant).
 * Uses unified vec_revoke_token_and_cleanup (Opus M2; Sol #3). */
static int32_t db_revoke_mapped_seg_by_name(AdmDbHandle *db, const char *name) {
    uint32_t cur_n = (db != NULL) ? atomic_load_explicit(&db->mapped_seg_count, memory_order_relaxed) : 0u;
    if (db == NULL || name == NULL || cur_n == 0u) {
        return ADM_OK;
    }
    for (uint32_t i = 0u; i < cur_n; i++) {
        if (strcmp(db->mapped_segs[i].name, name) == 0) {
            db->lazy_adapt_base = NULL;
            db->lazy_adapt_len = 0u;
            bool is_copy = (db->mapped_segs[i].map_kind == ADM_MAP_KIND_VEC_IMPORT_COPY);
            char stg[96];
            snprintf(stg, sizeof(stg), "%s", db->mapped_segs[i].stage_name);
            int32_t vst = vec_revoke_token_and_cleanup(db, db->mapped_segs[i].slot_tok, is_copy, stg, false);
            if (vst != ADM_OK) {
                return vst;
            }
            db->mapped_segs[i] = db->mapped_segs[cur_n - 1u];
            atomic_store_explicit(&db->mapped_seg_count, cur_n - 1u, memory_order_release);
            return ADM_OK;
        }
    }
    return ADM_OK;
}

static bool db_has_mapped_name_locked(const AdmDbHandle *db, const char *name) {
    if (db == NULL || name == NULL || name[0] == '\0') return false;
    uint32_t cur_n = atomic_load_explicit(&db->mapped_seg_count, memory_order_relaxed);
    for (uint32_t i = 0u; i < cur_n; i++) {
        if (strcmp(db->mapped_segs[i].name, name) == 0) {
            return true;
        }
    }
    return false;
}

static bool db_find_mapped_name_for_sid_locked(const AdmDbHandle *db, int64_t sid,
                                               char *out_name, size_t cap) {
    if (db == NULL || out_name == NULL || cap == 0u) return false;
    out_name[0] = '\0';
    uint32_t cur_n = atomic_load_explicit(&db->mapped_seg_count, memory_order_relaxed);
    for (uint32_t i = 0u; i < cur_n; i++) {
        if ((db->mapped_segs[i].map_kind == ADM_MAP_KIND_VEC_IMPORT_COPY ||
             db->mapped_segs[i].map_kind == ADM_MAP_KIND_VEC_IMPORT_EXTERNAL) &&
            db->mapped_segs[i].sid == sid) {
            snprintf(out_name, cap, "%s", db->mapped_segs[i].name);
            return true;
        }
    }
    return false;
}

static bool db_has_host_mapped_vec_locked(const AdmDbHandle *db) {
    if (db == NULL) return false;
    uint32_t cur_n = atomic_load_explicit(&db->mapped_seg_count, memory_order_relaxed);
    for (uint32_t i = 0u; i < cur_n; i++) {
        if (db->mapped_segs[i].map_kind == ADM_MAP_KIND_VEC_IMPORT_COPY ||
            db->mapped_segs[i].map_kind == ADM_MAP_KIND_VEC_IMPORT_EXTERNAL) {
            return true;
        }
    }
    return false;
}

/* --------------------------------------------------------------------------
 * Section 9 trap drain (race-free against concurrent adm_db_close, H2 / M1)
 * -------------------------------------------------------------------------- */

static void invoke_dur_lost_cb(AdmDbHandle *h, uint64_t from_lsn, uint64_t to_lsn);

static void drain_claimed_db(AdmDbHandle *db) {
    AdmShell *sh = db->shell;
    uint64_t lost_from[ADM_MAX_LOGS];
    uint64_t lost_to[ADM_MAX_LOGS];
    size_t lost_cnt = 0u;

    /* Serialize against any in-flight host-thread operation on this handle. */
    pthread_mutex_lock(&db->op_mu);
    AdmStoreHandle *h = &db->store_h;
    /* Step 2: flush every log where appended_lsn > flushed_lsn in full/normal; 0 flushes in none. */
    if (h->dur_mode != ADM_DUR_MODE_NONE) {
        for (size_t i = 0; i < ADM_MAX_LOGS; i++) {
            if (h->logs[i].active && h->logs[i].appended_lsn > h->logs[i].flushed_lsn) {
                uint64_t prev_flushed = h->logs[i].flushed_lsn;
                uint64_t app_lsn = h->logs[i].appended_lsn;
                uint64_t seq = h->logs[i].log_seq;
                if (h->ed_fd < 0) {
                    /* Cannot flush with closed edition dir: record unconfirmed range (M1). */
                    if (lost_cnt < ADM_MAX_LOGS) {
                        lost_from[lost_cnt] = prev_flushed + 1u;
                        lost_to[lost_cnt] = app_lsn;
                        lost_cnt++;
                    }
                } else {
                    uint64_t new_flushed = prev_flushed;
                    if (adm_store_handle_flush_log(h, seq, &new_flushed) != ADM_OK) {
                        uint64_t eff = prev_flushed;
                        if (h->logs[i].flushed_lsn > eff) {
                            eff = h->logs[i].flushed_lsn;
                        }
                        if (new_flushed > eff) {
                            eff = new_flushed;
                        }
                        if (eff < app_lsn && lost_cnt < ADM_MAX_LOGS) {
                            lost_from[lost_cnt] = eff + 1u;
                            lost_to[lost_cnt] = app_lsn;
                            lost_cnt++;
                        }
                    }
                }
            }
        }
    }

    /* In direct mode on the owner thread, only force-revoke if engine teardown succeeded (Sol #2). */
    bool direct_teardown_ok = !sh->direct_caller_mode;
    if (sh->direct_caller_mode) {
        if (db->engine_handle <= 0) {
            direct_teardown_ok = true;
        } else if (pthread_equal(pthread_self(), sh->owner_tid) && sh->r1_close != NULL) {
            int64_t crc = sh->r1_close(db->engine_handle);
            if (crc == 0 && (sh->ops.last_error == NULL || sh->ops.last_error() == NULL)) {
                db->engine_handle = 0;
                direct_teardown_ok = true;
            }
        }
    }

    /* Step 4 & 5: revoke host mappings BEFORE releasing flock, wipe seal keyring, close FDs, release reservation. */
    if (direct_teardown_ok) {
        (void)ext_db_force_revoke_all(db);
    } else if (atomic_load_explicit(&db->mapped_seg_count, memory_order_acquire) > 0u ||
               db->db_incarnation_tag != 0u) {
        db_mark_unmap_quar(h, &sh->store);
    }
    vec_heap_release_all(db);
    (void)seal_cleanup_db_handle(db);
    adm_store_handle_close(h);
    if (db->slot_reserved || db->reserved_bytes > 0u) {
        admit_release(sh, db->slot_reserved ? 1u : 0u, db->reserved_bytes);
        db->slot_reserved = false;
        db->reserved_bytes = 0u;
    }
    pthread_mutex_unlock(&db->op_mu);

    /* Pin callback lifetime before leaving ADM_DB_DRAINING so concurrent close cannot UAF db,
     * and deliver callbacks outside op_mu and ADM_DB_DRAINING so close never deadlocks. */
    AdmDurabilityLostFn cb = NULL;
    void *ctx = NULL;
    pthread_mutex_lock(&sh->adm_mu);
    if (lost_cnt > 0u && db->dur_lost_cb != NULL) {
        cb = db->dur_lost_cb;
        ctx = db->dur_lost_ctx;
        db->dur_cb_inflight++;
        db->dur_cb_tid = pthread_self();
    }
    atomic_store_explicit(&db->state, (int32_t)ADM_DB_DRAINED, memory_order_release);
    pthread_cond_broadcast(&sh->adm_cv);
    pthread_mutex_unlock(&sh->adm_mu);

    if (cb != NULL) {
        for (size_t i = 0; i < lost_cnt; i++) {
            if (lost_from[i] <= lost_to[i]) {
                cb(ctx, lost_from[i], lost_to[i]);
            }
        }
        pthread_mutex_lock(&sh->adm_mu);
        if (db->dur_cb_inflight > 0u) {
            db->dur_cb_inflight--;
        }
        if (db->dur_cb_inflight == 0u) {
            pthread_cond_broadcast(&sh->adm_cv);
        }
        pthread_mutex_unlock(&sh->adm_mu);
    }
}

static void drain_all_live_dbs(AdmShell *sh) {
    AdmDbHandle *snap[ADM_MAX_LIVE_DBS];
    size_t cnt = 0u;
    pthread_mutex_lock(&sh->adm_mu);
    for (size_t i = 0; i < ADM_MAX_LIVE_DBS; i++) {
        AdmDbHandle *db = sh->live_dbs[i];
        if (db != NULL) {
            int32_t st = atomic_load_explicit(&db->state, memory_order_relaxed);
            if (st == (int32_t)ADM_DB_LIVE || st == (int32_t)ADM_DB_POISONED) {
                atomic_store_explicit(&db->state, (int32_t)ADM_DB_DRAINING, memory_order_release);
                snap[cnt++] = db;
            }
        }
    }
    pthread_mutex_unlock(&sh->adm_mu);

    for (size_t i = 0; i < cnt; i++) {
        drain_claimed_db(snap[i]);
    }
}

/* Direct owner-thread R1 execution (zero background thread hop, fail-closed on wrong thread). */
static int32_t shell_exec_r1_inline(AdmShell *sh, int64_t op, int64_t h, void *ptr, int64_t len,
                                    void *dst, int64_t cap, int64_t arg0, int64_t arg1,
                                    int64_t arg2, int64_t arg3, int64_t *out_rc) {
    if (!pthread_equal(pthread_self(), sh->owner_tid)) return ADM_ERR_LOCKED;
    if (sh->trapped || !sh->thread_running) return ADM_ERR_UNKNOWN_OUTCOME;
    int64_t rc = ADM_ABI_ERR_RANGE;
    if (op == ADM_CMD_GET_PK) rc = sh->r1_get_pk(h, arg0, arg1, dst, cap);
    else if (op == ADM_CMD_RANGE_PK) rc = sh->r1_range_pk(h, arg0, arg1, arg2, arg3, dst, cap);
    else if (op == ADM_CMD_EXEC_READ) rc = sh->r1_exec_into(h, ptr, len, dst, cap);
    else if (op == ADM_CMD_OPEN) rc = sh->r1_open();
    else if (op == ADM_CMD_EXEC) rc = sh->r1_step(h, ptr, len);
    else if (op == ADM_CMD_READ) rc = sh->r1_read(h, ptr, len);
    else if (op == ADM_CMD_CLOSE) rc = sh->r1_close(h);
    if ((op != ADM_CMD_CLOSE && rc == 0) ||
        (rc == 0 && sh->ops.last_error != NULL && sh->ops.last_error() != NULL)) {
        sh->trapped = true; sh->thread_running = false;
        atomic_store_explicit(&sh->r1_dead, 1u, memory_order_release);
        drain_all_live_dbs(sh);
        return ADM_ERR_UNKNOWN_OUTCOME;
    }
    if (out_rc != NULL) *out_rc = rc;
    return ADM_OK;
}

/* Fast R1 direct handoff transaction serialized by call_mu (adaptive spin + condvar fallback). */
static int32_t shell_call_r1(AdmShell *sh, int64_t op, int64_t h, void *ptr, int64_t len,
                             void *dst, int64_t cap, bool shut, int64_t *out_rc) {
    if (sh->direct_caller_mode) {
        if (shut) { sh->shutdown_requested = true; sh->thread_running = false; return ADM_OK; }
        return shell_exec_r1_inline(sh, op, h, ptr, len, dst, cap, 0, 0, 0, 0, out_rc);
    }
    pthread_mutex_lock(&sh->call_mu);
    if (atomic_load_explicit(&sh->r1_dead, memory_order_acquire) != 0u) {
        pthread_mutex_unlock(&sh->call_mu); return ADM_ERR_UNKNOWN_OUTCOME;
    }
    sh->q_op = op; sh->q_h = h; sh->q_ptr = ptr; sh->q_len = len;
    sh->q_dst = dst; sh->q_cap = cap; sh->q_shutdown = shut;
    if (shut) sh->shutdown_requested = true;
    shell_r1_dispatch_and_wait_locked(sh, false);
    bool trapped = (atomic_load_explicit(&sh->r1_dead, memory_order_acquire) != 0u && !sh->shutdown_requested);
    if (!trapped) { pthread_mutex_lock(&sh->q_mu); trapped = sh->trapped; pthread_mutex_unlock(&sh->q_mu); }
    int64_t rc = sh->q_rc;
    pthread_mutex_unlock(&sh->call_mu);
    if (trapped) { drain_all_live_dbs(sh); return ADM_ERR_UNKNOWN_OUTCOME; }
    if (out_rc != NULL) *out_rc = rc;
    return ADM_OK;
}

/* Shared serve-loop command transaction serialized by call_mu + q_mu. */
static int32_t shell_call_serve_ex(AdmShell *sh, int64_t op, int64_t h, void *ptr, int64_t len,
                                   void *dst, int64_t cap, int64_t arg0, bool shut, int64_t *out_rc) {
    pthread_mutex_lock(&sh->call_mu);
    pthread_mutex_lock(&sh->q_mu);
    if (sh->trapped || !sh->thread_running) {
        pthread_mutex_unlock(&sh->q_mu); pthread_mutex_unlock(&sh->call_mu);
        return ADM_ERR_UNKNOWN_OUTCOME;
    }
    sh->q_op = op; sh->q_h = h; sh->q_ptr = ptr; sh->q_len = len;
    sh->q_dst = dst; sh->q_cap = cap; sh->q_arg0 = arg0; sh->q_shutdown = shut;
    if (shut) sh->shutdown_requested = true;
    shell_q_dispatch_and_wait_locked(sh);
    bool trapped = sh->trapped || (!sh->q_has_rep && !sh->shutdown_requested);
    int64_t rc = sh->q_rc;
    pthread_mutex_unlock(&sh->q_mu);
    pthread_mutex_unlock(&sh->call_mu);
    if (trapped) { drain_all_live_dbs(sh); return ADM_ERR_UNKNOWN_OUTCOME; }
    if (out_rc != NULL) *out_rc = rc;
    return ADM_OK;
}

static int32_t shell_call_cmd(AdmShell *sh, int64_t op, int64_t h, void *ptr, int64_t len,
                              bool shut, int64_t *out_rc) {
    return sh->use_r1_direct ? shell_call_r1(sh, op, h, ptr, len, NULL, 0, shut, out_rc)
                             : shell_call_serve_ex(sh, op, h, ptr, len, NULL, 0, 0, shut, out_rc);
}

static int32_t shell_call_serve_vec(AdmShell *sh, int64_t op, int64_t h, void *ptr, int64_t len,
                                    void *meta_or_dst, int64_t meta_len, int64_t arg0, int64_t *out_rc) {
    if (sh == NULL || sh->use_r1_direct) return ADM_ERR_UNSUPPORTED_PLATFORM;
    return shell_call_serve_ex(sh, op, h, ptr, len, meta_or_dst, meta_len, arg0, false, out_rc);
}

/* Execute a seal C-ABI callback on the single owning thread (owner_tid in direct mode,
 * or the dedicated worker thread in threaded mode) with trap-sentinel detection. */
static int32_t shell_call_seal(AdmShell *sh, AdmSealCallFn fn, void *arg, int64_t *out_rc) {
    if (sh == NULL || fn == NULL) return ADM_ERR_BAD_ARG;
    if (!sh->has_seal_ops) return ADM_ERR_UNSUPPORTED_PROFILE;
    if (sh->seal_trapped) return ADM_ERR_POISONED;
    if (sh->direct_caller_mode) {
        if (!shell_check_direct_owner(sh)) return ADM_ERR_LOCKED;
        int64_t rc = fn(sh, arg);
        if (rc == 0 && sh->seal_ops.last_error != NULL && sh->seal_ops.last_error() != NULL) {
            sh->seal_trapped = true;
            drain_all_live_dbs(sh);
            return ADM_ERR_POISONED;
        }
        if (out_rc != NULL) *out_rc = rc;
        return ADM_OK;
    }
    pthread_mutex_lock(&sh->call_mu);
    bool eng_trapped = false, strap = false;
    int64_t rc = 0;
    if (sh->use_r1_direct) {
        if (sh->seal_trapped) { pthread_mutex_unlock(&sh->call_mu); return ADM_ERR_POISONED; }
        if (atomic_load_explicit(&sh->r1_dead, memory_order_acquire) != 0u) {
            pthread_mutex_unlock(&sh->call_mu);
            return ADM_ERR_UNKNOWN_OUTCOME;
        }
        sh->q_op = ADM_CMD_SEAL_CALL;
        sh->q_seal_fn = fn;
        sh->q_seal_arg = arg;
        sh->q_shutdown = false;
        shell_r1_dispatch_and_wait_locked(sh, true);
        eng_trapped = (atomic_load_explicit(&sh->r1_dead, memory_order_acquire) != 0u && !sh->shutdown_requested) ||
                      sh->trapped;
        strap = sh->seal_trapped;
        rc = sh->q_rc;
    } else {
        pthread_mutex_lock(&sh->q_mu);
        if (sh->seal_trapped || sh->trapped || !sh->thread_running) {
            bool was_seal = sh->seal_trapped;
            pthread_mutex_unlock(&sh->q_mu);
            pthread_mutex_unlock(&sh->call_mu);
            return was_seal ? ADM_ERR_POISONED : ADM_ERR_UNKNOWN_OUTCOME;
        }
        sh->q_op = ADM_CMD_SEAL_CALL;
        sh->q_seal_fn = fn;
        sh->q_seal_arg = arg;
        sh->q_shutdown = false;
        shell_q_dispatch_and_wait_locked(sh);
        eng_trapped = sh->trapped || (!sh->q_has_rep && !sh->shutdown_requested);
        strap = sh->seal_trapped;
        rc = sh->q_rc;
        pthread_mutex_unlock(&sh->q_mu);
    }
    pthread_mutex_unlock(&sh->call_mu);
    if (eng_trapped || strap) {
        drain_all_live_dbs(sh);
        return strap ? ADM_ERR_POISONED : ADM_ERR_UNKNOWN_OUTCOME;
    }
    if (out_rc != NULL) *out_rc = rc;
    return ADM_OK;
}

static uint64_t abi_short_buf_need(int64_t rc);

/* Execute one ADMQ message on an engine handle and read the full ADMR response into an allocated buffer.
 * In R1 direct mode uses single-call ADM_CMD_EXEC_READ into a 4 KiB buffer (1 FFI call instead of 2, enabling
 * the zero-64KiB-copy OP-OPEN-SELECT fast path) with automatic resize + ADM_CMD_READ on short-buffer replies. */
static int32_t engine_exec_and_read_alloc(AdmShell *sh, int64_t engine_handle,
                                          const uint8_t *req, size_t req_len,
                                          uint8_t **out_buf, size_t *out_len) {
    *out_buf = NULL;
    *out_len = 0u;
    if (sh->use_r1_direct && sh->r1_exec_into != NULL) {
        size_t cap = 4096u;
        uint8_t *buf = (uint8_t *)malloc(cap);
        if (buf == NULL) return ADM_ERR_CAPACITY_EXCEEDED;
        int64_t got = 0;
        int32_t st = shell_call_r1(sh, ADM_CMD_EXEC_READ, engine_handle, (void *)(uintptr_t)req,
                                   (int64_t)req_len, buf, (int64_t)cap, false, &got);
        if (st != ADM_OK) { free(buf); return st; }
        if (got < -ADM_ABI_SHORT_BUF_BIAS) {
            uint64_t need64 = abi_short_buf_need(got);
            if (need64 == 0u || need64 > ADM_ADMR_MAX_BYTES) { free(buf); return ADM_ERR_BAD_RECORD; }
            uint8_t *nbuf = (uint8_t *)realloc(buf, (size_t)need64);
            if (nbuf == NULL) { free(buf); return ADM_ERR_CAPACITY_EXCEEDED; }
            buf = nbuf; cap = (size_t)need64; got = 0;
            st = shell_call_cmd(sh, ADM_CMD_READ, engine_handle, buf, (int64_t)cap, false, &got);
            if (st != ADM_OK) { free(buf); return st; }
        }
        if (got < 0) { free(buf); return map_abi_error(got); }
        if (got < 16 || (size_t)got > cap || got > (int64_t)ADM_ADMR_MAX_BYTES) { free(buf); return ADM_ERR_BAD_RECORD; }
        *out_buf = buf; *out_len = (size_t)got;
        return ADM_OK;
    }
    int64_t rlen = 0, got = 0;
    int32_t st = shell_call_cmd(sh, ADM_CMD_EXEC, engine_handle, (void *)(uintptr_t)req, (int64_t)req_len, false, &rlen);
    if (st != ADM_OK) return st;
    if (rlen < 0) return map_abi_error(rlen);
    if (rlen < 16 || rlen > (int64_t)ADM_ADMR_MAX_BYTES) return ADM_ERR_BAD_RECORD;
    uint8_t *buf = (uint8_t *)malloc((size_t)rlen);
    if (buf == NULL) return ADM_ERR_CAPACITY_EXCEEDED;
    st = shell_call_cmd(sh, ADM_CMD_READ, engine_handle, buf, rlen, false, &got);
    if (st != ADM_OK) { free(buf); return st; }
    if (got < 0) { free(buf); return map_abi_error(got); }
    if (got < 16 || got > rlen) { free(buf); return ADM_ERR_BAD_RECORD; }
    *out_buf = buf; *out_len = (size_t)got;
    return ADM_OK;
}

static int32_t engine_send_admq_raw(AdmShell *sh, int64_t engine_handle, const uint8_t *msg_data, size_t msg_len,
                                    uint8_t **out_resp, size_t *out_len, AdmMvCur *out_cur) {
    uint8_t *resp = NULL;
    size_t rlen = 0u;
    int32_t st = engine_exec_and_read_alloc(sh, engine_handle, msg_data, msg_len, &resp, &rlen);
    if (st != ADM_OK) return st;
    uint32_t admr_st = 999u;
    if (!parse_admr_header(resp, rlen, &admr_st, out_cur)) { free(resp); return ADM_ERR_BAD_RECORD; }
    if (admr_st != ADM_ADMR_STATUS_OK) { free(resp); return map_admr_status(admr_st); }
    *out_resp = resp; *out_len = rlen;
    return ADM_OK;
}

static int32_t engine_send_op(AdmShell *sh, int64_t engine_handle, uint32_t op, const AdmBuf *body,
                              uint8_t **out_resp, size_t *out_len, AdmMvCur *out_cur) {
    if (!body->oom && body->len <= 4076u) {
        uint8_t sbuf[4096];
        uint32_t total = (uint32_t)(16u + body->len + 4u);
        admq_write_hdr(sbuf, total, op);
        if (body->len > 0u) memcpy(sbuf + 16u, body->data, body->len);
        adm_put_le32(sbuf + 16u + body->len, adm_crc32c(sbuf, 16u + body->len));
        int32_t rst = engine_send_admq_raw(sh, engine_handle, sbuf, (size_t)total, out_resp, out_len, out_cur);
        if (body->sensitive) adm_seal_wipe_bytes(sbuf, (size_t)total);
        return rst;
    }
    AdmBuf msg;
    abuf_init(&msg, body->len + 32u);
    msg.sensitive = body->sensitive;
    if (!build_admq(&msg, op, body)) { abuf_free(&msg); return ADM_ERR_CAPACITY_EXCEEDED; }
    int32_t st = engine_send_admq_raw(sh, engine_handle, msg.data, msg.len, out_resp, out_len, out_cur);
    abuf_free(&msg);
    return st;
}

/* Send an ADMQ message whose 16-byte header headroom at [0..16) is already reserved inside msg (zero 66 KiB copy). */
static int32_t engine_send_op_preframed(AdmShell *sh, int64_t engine_handle, uint32_t op, AdmBuf *msg,
                                        uint8_t **out_resp, size_t *out_len, AdmMvCur *out_cur) {
    if (msg->oom || msg->len < 16u || msg->len > ADM_ADMQ_MAX_BYTES - 4u) return ADM_ERR_CAPACITY_EXCEEDED;
    admq_write_hdr(msg->data, (uint32_t)(msg->len + 4u), op);
    abuf_u32(msg, adm_crc32c(msg->data, msg->len));
    return msg->oom ? ADM_ERR_CAPACITY_EXCEEDED
                    : engine_send_admq_raw(sh, engine_handle, msg->data, msg->len, out_resp, out_len, out_cur);
}

/* --------------------------------------------------------------------------
 * Shell creation, destruction, and host queries
 * -------------------------------------------------------------------------- */

static bool shell_init_sync(AdmShell *sh) {
    if (pthread_mutex_init(&sh->adm_mu, NULL) != 0) return false;
    if (pthread_cond_init(&sh->adm_cv, NULL) != 0) { pthread_mutex_destroy(&sh->adm_mu); return false; }
    if (pthread_mutex_init(&sh->call_mu, NULL) != 0) {
        pthread_cond_destroy(&sh->adm_cv); pthread_mutex_destroy(&sh->adm_mu); return false;
    }
    if (pthread_mutex_init(&sh->q_mu, NULL) != 0) {
        pthread_mutex_destroy(&sh->call_mu); pthread_cond_destroy(&sh->adm_cv); pthread_mutex_destroy(&sh->adm_mu);
        return false;
    }
    if (pthread_cond_init(&sh->q_cv_req, NULL) != 0) {
        pthread_mutex_destroy(&sh->q_mu); pthread_mutex_destroy(&sh->call_mu);
        pthread_cond_destroy(&sh->adm_cv); pthread_mutex_destroy(&sh->adm_mu);
        return false;
    }
    if (pthread_cond_init(&sh->q_cv_rep, NULL) != 0) {
        pthread_cond_destroy(&sh->q_cv_req); pthread_mutex_destroy(&sh->q_mu);
        pthread_mutex_destroy(&sh->call_mu); pthread_cond_destroy(&sh->adm_cv);
        pthread_mutex_destroy(&sh->adm_mu);
        return false;
    }
    return true;
}

static int32_t shell_create_internal(const AdmConfig *cfg, const AdmEngineOps *ops,
                                     bool direct_caller, AdmShell **out_shell) {
    if (cfg == NULL || cfg->root_dir == NULL || cfg->root_dir[0] == '\0' ||
        cfg->reserved != 0u || out_shell == NULL) return ADM_ERR_BAD_ARG;
    *out_shell = NULL;
    AdmShell *sh = (AdmShell *)calloc(1u, sizeof(*sh));
    if (sh == NULL) return ADM_ERR_CAPACITY_EXCEEDED;
    int32_t st = (int32_t)adm_store_init(&sh->store, cfg->root_dir, cfg->container_dir);
    if (st != ADM_OK) { free(sh); return st; }

    uint64_t raw_budget = (cfg->process_budget_bytes > 0u) ? cfg->process_budget_bytes : ADM_DEFAULT_MEM_BUDGET;
    /* Section 8: subtract static quarantine registry footprint from effective process budget. */
    uint64_t quar_bytes = (uint64_t)(sizeof(sh->store.data_quar) + sizeof(sh->store.intent_quar));
    sh->process_mem_budget = (raw_budget > quar_bytes) ? (raw_budget - quar_bytes) : 0u;
    uint32_t slots = (cfg->max_open_slots > 0u) ? cfg->max_open_slots : ADM_DEFAULT_MAX_SLOTS;
    sh->max_open_slots = (slots > ADM_MAX_LIVE_DBS) ? ADM_MAX_LIVE_DBS : slots;
    sh->runtime_overhead_bytes = ADM_DEFAULT_RT_OVERHEAD;
    sh->bootstrap_allowance_bytes = ADM_DEFAULT_BOOT_ALLOW;
    sh->destroy_allowance_bytes = ADM_DEFAULT_DESTROY_ALLOW;
    sh->default_heap_budget = ADM_DEFAULT_HEAP_BUDGET;

    if (ops != NULL) {
        sh->ops = *ops;
        atomic_init(&sh->mmap_enabled, false);
    } else {
#ifndef ADM_NO_NATIVE_ENGINE
        sh->ops = (AdmEngineOps){
            .lib_init = alien_lib_init, .thread_detach = alien_lib_thread_detach,
            .lib_shutdown = alien_lib_shutdown, .last_error = alien_last_error,
            .profile_level = adm_profile_level, .serve_loop = adm_serve_loop
        };
        sh->r1_open = adm_open_r1; sh->r1_step = adm_step_r1; sh->r1_read = adm_read_r1;
        sh->r1_exec_into = adm_exec_into_r1; sh->r1_get_pk = adm_get_r1; sh->r1_range_pk = adm_range_r1;
        sh->r1_load_ext = adm_load_ext_r1; sh->r1_ckpt_attach_ext = adm_ckpt_attach_ext_r1;
        sh->r1_vec_bind_inc = adm_vec_bind_incarnation_r1; sh->r1_vec_reopen_ext = adm_vec_reopen_ext_r1;
        sh->r1_vec_reopen_heap = adm_vec_reopen_heap_r1; sh->r1_vec_rebuild = adm_vec_rebuild_r1;
        sh->r1_vec_drop = adm_vec_drop_r1; sh->r1_vec_export = adm_vec_export_r1; sh->r1_close = adm_close_r1;
        sh->use_r1_direct = true;
        sh->direct_caller_mode = direct_caller;
        atomic_init(&sh->mmap_enabled, true);
        sh->owner_tid = pthread_self();
#else
        (void)direct_caller;
        adm_store_destroy(&sh->store);
        free(sh);
        return ADM_ERR_UNSUPPORTED_PLATFORM;
#endif
    }
    if (!shell_init_sync(sh)) { adm_store_destroy(&sh->store); free(sh); return ADM_ERR_IO; }
    if (sh->ops.lib_init != NULL) {
        if (sh->ops.lib_init() != 0) { (void)adm_shell_destroy(sh); return ADM_ERR_IO; }
        sh->lib_inited = true;
    }
#ifdef ADM_HAS_SEAL
    sh->seal_ops = (AdmSealOps){
        .lib_init = adm_seal_alien_lib_init, .thread_detach = adm_seal_alien_lib_thread_detach,
        .lib_shutdown = adm_seal_alien_lib_shutdown, .last_error = adm_seal_alien_last_error,
        .is_sealed_manifest = adm_seal_is_sealed_manifest, .is_sealed_magic = adm_seal_is_sealed_magic,
        .keyring_open = adm_seal_keyring_open, .keyring_close = adm_seal_keyring_close,
        .manifest_seal = adm_seal_manifest_seal, .manifest_select_open = adm_seal_manifest_select_open,
        .segment_seal = adm_seal_segment_seal, .segment_open = adm_seal_segment_open,
        .log_header_seal = adm_seal_log_header_seal, .log_header_open = adm_seal_log_header_open,
        .log_frame_seal = adm_seal_log_frame_seal, .log_frame_open = adm_seal_log_frame_open,
        .log_unseal = adm_seal_log_unseal, .sync_seal = adm_seal_sync_seal, .sync_open = adm_seal_sync_open
    };
    sh->has_seal_ops = true;
    if (sh->seal_ops.lib_init != NULL) {
        if (sh->seal_ops.lib_init() != 0) { (void)adm_shell_destroy(sh); return ADM_ERR_IO; }
        sh->seal_lib_inited = true;
    }
#endif
    if (sh->direct_caller_mode || sh->use_r1_direct || sh->ops.serve_loop != NULL) {
        sh->cached_profile_level = (sh->ops.profile_level != NULL) ? (int32_t)sh->ops.profile_level() : -1;
        atomic_init(&sh->r1_req, 0u);
        atomic_init(&sh->r1_rep, 0u);
        atomic_init(&sh->r1_dead, 0u);
        if (sh->direct_caller_mode) {
            if (sh->r1_open != NULL && sh->r1_close != NULL) {
                int64_t warm_h = sh->r1_open();
                if (warm_h > 0) (void)sh->r1_close(warm_h);
            }
            sh->thread_running = true;
        } else {
            pthread_mutex_lock(&sh->q_mu);
            sh->thread_running = true;
            pthread_mutex_unlock(&sh->q_mu);
            void *(*entry)(void *) = sh->use_r1_direct ? db_thread_r1_main : db_thread_main;
            if (pthread_create(&sh->db_thread, NULL, entry, sh) != 0) {
                pthread_mutex_lock(&sh->q_mu);
                sh->thread_running = false;
                atomic_store_explicit(&sh->r1_dead, 1u, memory_order_release);
                pthread_mutex_unlock(&sh->q_mu);
                (void)adm_shell_destroy(sh);
                return ADM_ERR_IO;
            }
        }
        sh->thread_started = true;
    }
    *out_shell = sh;
    return ADM_OK;
}

int32_t adm_shell_create_with_ops(const AdmConfig *cfg, const AdmEngineOps *ops, AdmShell **out_shell) {
    return shell_create_internal(cfg, ops, false, out_shell);
}

int32_t adm_shell_create(const AdmConfig *cfg, AdmShell **out_shell) {
    return shell_create_internal(cfg, NULL, false, out_shell);
}

int32_t adm_shell_create_direct(const AdmConfig *cfg, AdmShell **out_shell) {
    return shell_create_internal(cfg, NULL, true, out_shell);
}

int32_t adm_shell_set_seal_ops(AdmShell *shell, const AdmSealOps *seal_ops) {
    if (shell == NULL || seal_ops == NULL || seal_ops->keyring_open == NULL ||
        seal_ops->keyring_close == NULL || seal_ops->manifest_seal == NULL ||
        seal_ops->manifest_select_open == NULL || seal_ops->segment_seal == NULL ||
        seal_ops->segment_open == NULL || seal_ops->log_header_seal == NULL ||
        seal_ops->log_header_open == NULL || seal_ops->log_frame_seal == NULL ||
        seal_ops->log_unseal == NULL || seal_ops->sync_seal == NULL ||
        seal_ops->sync_open == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    if (!shell_check_direct_owner(shell)) {
        return ADM_ERR_LOCKED;
    }
    pthread_mutex_lock(&shell->adm_mu);
    for (size_t i = 0; i < ADM_MAX_LIVE_DBS; i++) {
        if (shell->live_dbs[i] != NULL) {
            pthread_mutex_unlock(&shell->adm_mu);
            return ADM_ERR_BUSY;
        }
    }
    AdmSealOps prev_ops = shell->seal_ops;
    bool prev_has = shell->has_seal_ops;
    bool prev_inited = shell->seal_lib_inited;

    bool new_inited = false;
    if (seal_ops->lib_init != NULL) {
        if (seal_ops->lib_init() != 0) {
            shell->seal_ops = prev_ops;
            shell->has_seal_ops = prev_has;
            shell->seal_lib_inited = prev_inited;
            pthread_mutex_unlock(&shell->adm_mu);
            return ADM_ERR_IO;
        }
        new_inited = true;
    }
    if (prev_inited && prev_ops.lib_shutdown != NULL &&
        prev_ops.lib_shutdown != seal_ops->lib_shutdown) {
        (void)prev_ops.lib_shutdown();
    }
    shell->seal_ops = *seal_ops;
    shell->has_seal_ops = true;
    shell->seal_lib_inited = new_inited;
    shell->seal_trapped = false;
    pthread_mutex_unlock(&shell->adm_mu);
    return ADM_OK;
}

int32_t adm_shell_destroy(AdmShell *shell) {
    if (shell == NULL) return ADM_ERR_BAD_ARG;
    if (!shell_check_direct_owner(shell)) return ADM_ERR_LOCKED;
    pthread_mutex_lock(&shell->adm_mu);
    for (size_t i = 0; i < ADM_MAX_LIVE_DBS; i++) {
        if (shell->live_dbs[i] != NULL) { pthread_mutex_unlock(&shell->adm_mu); return ADM_ERR_LOCKED; }
    }
    pthread_mutex_unlock(&shell->adm_mu);

    int32_t err = ADM_OK;
    if (shell->thread_started && !shell->direct_caller_mode) {
        pthread_mutex_lock(&shell->q_mu);
        bool can_shut = shell->thread_running && !shell->trapped;
        pthread_mutex_unlock(&shell->q_mu);
        if (can_shut) {
            int32_t sht = shell_call_cmd(shell, ADM_CMD_SHUTDOWN, 0, NULL, 0, true, NULL);
            if (sht != ADM_OK) err = sht;
        }
        pthread_join(shell->db_thread, NULL);
        shell->thread_started = false;
    } else if (shell->direct_caller_mode) {
        shell->thread_running = shell->thread_started = false;
    }
    if (shell->seal_lib_inited) {
        if (shell->direct_caller_mode && shell->seal_ops.thread_detach != NULL && shell->seal_ops.thread_detach() != 0) err = ADM_ERR_IO;
        if (shell->seal_ops.lib_shutdown != NULL && shell->seal_ops.lib_shutdown() != 0) err = ADM_ERR_IO;
        shell->seal_lib_inited = false;
    }
    if (shell->lib_inited) {
        if (shell->ops.thread_detach != NULL && shell->ops.thread_detach() != 0) err = ADM_ERR_IO;
        if (shell->ops.lib_shutdown != NULL && shell->ops.lib_shutdown() != 0) err = ADM_ERR_IO;
        shell->lib_inited = false;
    }
    pthread_cond_destroy(&shell->q_cv_rep);
    pthread_cond_destroy(&shell->q_cv_req);
    pthread_mutex_destroy(&shell->q_mu);
    pthread_mutex_destroy(&shell->call_mu);
    pthread_cond_destroy(&shell->adm_cv);
    pthread_mutex_destroy(&shell->adm_mu);
    adm_store_destroy(&shell->store);
    free(shell);
    return err;
}

int32_t adm_shell_detect_class(const AdmShell *shell, int32_t *out_class) {
    if (shell == NULL || out_class == NULL) return ADM_ERR_BAD_ARG;
    *out_class = (int32_t)adm_store_detect_class(&((AdmShell *)(uintptr_t)shell)->store);
    return ADM_OK;
}

int32_t adm_shell_free_space(const AdmShell *shell, uint64_t *out_bytes) {
    if (shell == NULL || out_bytes == NULL) return ADM_ERR_BAD_ARG;
    *out_bytes = adm_store_free_space(&((AdmShell *)(uintptr_t)shell)->store);
    return ADM_OK;
}

int32_t adm_shell_random_bytes(void *out_buf, size_t len) { return (int32_t)adm_store_random_bytes((uint8_t *)out_buf, len); }

int32_t adm_shell_boot_id(const AdmShell *shell, char *out_buf, size_t cap, int32_t *out_known) {
    if (shell == NULL || out_buf == NULL || cap == 0u || out_known == NULL) return ADM_ERR_BAD_ARG;
    *out_known = adm_store_boot_id(&shell->store, out_buf, cap) ? 1 : 0;
    return ADM_OK;
}

AdmStore *adm_shell_store(AdmShell *shell) { return (shell != NULL) ? &shell->store : NULL; }

uint64_t adm_shell_reserved_bytes(const AdmShell *shell) {
    if (shell == NULL) return 0u;
    AdmShell *msh = (AdmShell *)(uintptr_t)shell;
    pthread_mutex_lock(&msh->adm_mu);
    uint64_t v = msh->reserved_bytes;
    pthread_mutex_unlock(&msh->adm_mu);
    return v;
}

uint32_t adm_shell_reserved_slots(const AdmShell *shell) {
    if (shell == NULL) return 0u;
    AdmShell *msh = (AdmShell *)(uintptr_t)shell;
    pthread_mutex_lock(&msh->adm_mu);
    uint32_t v = msh->reserved_slots;
    pthread_mutex_unlock(&msh->adm_mu);
    return v;
}

/* --------------------------------------------------------------------------
 * ADME v1 seal helpers (opt-in via AdmSealOps / -DADM_HAS_SEAL)
 * -------------------------------------------------------------------------- */

static int64_t seal_seg_kind_from_adms(const uint8_t *raw, size_t len) {
    int64_t k = adm_hc_seal_inspect(1, raw, (uint64_t)len);
    return (k > 0) ? k : 0;
}

static int64_t seal_lookup_seg_kind(const AdmDbHandle *db, const char *fname) {
    if (fname == NULL) return 0;
    if (strcmp(fname, "genesis.adms") == 0) return ADM_SEG_KIND_GENESIS;
    if (db != NULL) {
        for (uint32_t i = 0u; i < db->seal_seg_count; i++) {
            if (strcmp(db->seal_segs[i].name, fname) == 0) return db->seal_segs[i].kind;
        }
    }
    return 0;
}

static uint64_t seg_lookup_expected_len(const AdmDbHandle *db, const char *fname) {
    if (db == NULL || fname == NULL) return 0u;
    for (uint32_t i = 0u; i < db->seal_seg_count; i++) {
        if (strcmp(db->seal_segs[i].name, fname) == 0) return db->seal_segs[i].expected_len;
    }
    return 0u;
}

int32_t adm_shell_set_mmap_enabled(AdmShell *shell, bool enabled) {
    if (shell == NULL) return ADM_ERR_BAD_ARG;
    atomic_store_explicit(&shell->mmap_enabled, (shell->use_r1_direct && enabled), memory_order_release);
    return ADM_OK;
}

bool adm_shell_mmap_enabled(const AdmShell *shell) {
    return (shell != NULL) ? atomic_load_explicit(&shell->mmap_enabled, memory_order_acquire) : false;
}

static bool db_ckpt_cancel_requested(const AdmDbHandle *h) {
    return (h != NULL) && ((atomic_load_explicit(&h->ckpt_state, memory_order_acquire) & ADM_CKPT_ST_CANCEL) != 0u);
}

static bool db_ckpt_consume_cancel(AdmDbHandle *h) {
    uint64_t s = atomic_load_explicit(&h->ckpt_state, memory_order_acquire);
    while ((s & ADM_CKPT_ST_CANCEL) != 0u) {
        uint64_t next = (s & ~UINT64_C(3)) + ADM_CKPT_ST_GEN_STEP;
        if (atomic_compare_exchange_weak_explicit(&h->ckpt_state, &s, next, memory_order_acq_rel, memory_order_acquire)) {
            return true;
        }
    }
    return false;
}

static bool db_ckpt_enter_publish(AdmDbHandle *h) {
    uint64_t s = atomic_load_explicit(&h->ckpt_state, memory_order_acquire);
    for (;;) {
        if ((s & ADM_CKPT_ST_CANCEL) != 0u) {
            uint64_t next = (s & ~UINT64_C(3)) + ADM_CKPT_ST_GEN_STEP;
            if (atomic_compare_exchange_weak_explicit(&h->ckpt_state, &s, next, memory_order_acq_rel, memory_order_acquire)) {
                return false;
            }
            continue;
        }
        if (atomic_compare_exchange_weak_explicit(&h->ckpt_state, &s, s | ADM_CKPT_ST_PUBLISH, memory_order_acq_rel, memory_order_acquire)) {
            return true;
        }
    }
}

static void db_ckpt_leave_publish(AdmDbHandle *h) {
    uint64_t s = atomic_load_explicit(&h->ckpt_state, memory_order_relaxed);
    atomic_store_explicit(&h->ckpt_state, (s & ~UINT64_C(3)) + ADM_CKPT_ST_GEN_STEP, memory_order_release);
}

void adm_db_request_ckpt_cancel(AdmDbHandle *h) {
    if (h == NULL) return;
    uint64_t orig = atomic_load_explicit(&h->ckpt_state, memory_order_acquire), s = orig;
    while ((s & (ADM_CKPT_ST_PUBLISH | ADM_CKPT_ST_CANCEL)) == 0u && (s >> 2) == (orig >> 2)) {
        if (atomic_compare_exchange_weak_explicit(&h->ckpt_state, &s, s | ADM_CKPT_ST_CANCEL, memory_order_acq_rel, memory_order_acquire)) return;
    }
}

uint32_t adm_db_mapped_segment_count(const AdmDbHandle *h) {
    return (h != NULL) ? atomic_load_explicit(&h->mapped_seg_count, memory_order_acquire) : 0u;
}

static int32_t map_seal_err(int64_t rc) { return adm_hc_map_err(3, rc); }

static int32_t seal_validate_key_cfg(const AdmSealKeyConfig *cfg) {
    if (cfg == NULL) return ADM_ERR_BAD_ARG;
    return adm_hc_seal_validate_key_cfg(cfg->db_id != NULL, (uint64_t)cfg->db_id_len,
                                        cfg->dek_atrest != NULL, (uint64_t)cfg->dek_atrest_len,
                                        cfg->group_id, cfg->dek_sync != NULL,
                                        (uint64_t)cfg->dek_sync_len, cfg->min_generation);
}

/* Single-thread routed seal operation wrappers (H1 / M2 / Sol #11 / #15). */
typedef struct {
    const void *did; int64_t did_len;
    const void *ar;  int64_t ar_len;
    int64_t gid;
    const void *sy;  int64_t sy_len;
} SealArgKrOpen;

static int64_t seal_cb_kr_open(AdmShell *sh, void *v) {
    SealArgKrOpen *a = (SealArgKrOpen *)v;
    return sh->seal_ops.keyring_open(a->did, a->did_len, a->ar, a->ar_len, a->gid, a->sy, a->sy_len);
}

static int32_t seal_op_keyring_open(AdmShell *sh, const AdmSealKeyConfig *cfg, int64_t *out_kr) {
    SealArgKrOpen a = {
        cfg->db_id, (int64_t)cfg->db_id_len,
        cfg->dek_atrest, (int64_t)cfg->dek_atrest_len,
        (int64_t)cfg->group_id,
        cfg->dek_sync, (int64_t)cfg->dek_sync_len
    };
    int64_t rc = 0;
    int32_t st = shell_call_seal(sh, seal_cb_kr_open, &a, &rc);
    if (st != ADM_OK) return st;
    if (rc < 1) return (rc < 0) ? map_seal_err(rc) : ADM_ERR_POISONED;
    *out_kr = rc;
    return ADM_OK;
}

static int64_t seal_cb_kr_close(AdmShell *sh, void *v) {
    return sh->seal_ops.keyring_close(*(const int64_t *)v);
}

static int32_t seal_op_keyring_close(AdmShell *sh, int64_t kr) {
    int64_t rc = 0;
    int32_t st = shell_call_seal(sh, seal_cb_kr_close, &kr, &rc);
    if (st != ADM_OK) return st;
    return (rc == 0) ? ADM_OK : map_seal_err(rc);
}

typedef struct {
    int64_t h; int64_t i0; int64_t i1;
    const void *in; int64_t in_len;
    void *dst; int64_t cap;
    int kind; /* 0=man_seal, 1=man_open, 2=seg_seal, 3=seg_open, 4=lh_seal, 5=lh_open, 6=lf_seal, 7=log_unseal, 8=sync_seal, 9=sync_open */
} SealArgBufOp;

static int64_t seal_cb_buf_op(AdmShell *sh, void *v) {
    SealArgBufOp *a = (SealArgBufOp *)v;
    switch (a->kind) {
        case 0: return sh->seal_ops.manifest_seal(a->h, a->in, a->in_len, a->dst, a->cap);
        case 1: return sh->seal_ops.manifest_select_open(a->h, a->i0, a->in, a->in_len, a->dst, a->cap);
        case 2: return sh->seal_ops.segment_seal(a->h, a->i0, a->in, a->in_len, a->dst, a->cap);
        case 3: return sh->seal_ops.segment_open(a->h, a->i0, a->in, a->in_len, a->dst, a->cap);
        case 4: return sh->seal_ops.log_header_seal(a->h, a->i0, a->i1, a->in, a->dst, a->cap);
        case 5: return sh->seal_ops.log_header_open(a->h, a->in, a->in_len, a->dst, a->cap);
        case 6: return sh->seal_ops.log_frame_seal(a->h, a->in, a->in_len, a->dst, a->cap);
        case 7: return sh->seal_ops.log_unseal(a->h, a->in, a->in_len, a->dst, a->cap);
        case 8: return sh->seal_ops.sync_seal(a->h, a->i0, a->in, a->in_len, a->dst, a->cap);
        case 9: return sh->seal_ops.sync_open(a->h, a->i0, a->in, a->in_len, a->dst, a->cap);
        default: return ADM_ABI_ERR_RANGE;
    }
}

static int32_t seal_call_buf(AdmShell *sh, int kind, int64_t h, int64_t i0, int64_t i1,
                             const void *in, int64_t in_len, void *dst, int64_t cap, int64_t *out_rc) {
    SealArgBufOp a = { h, i0, i1, in, in_len, dst, cap, kind };
    int64_t rc = 0;
    int32_t st = shell_call_seal(sh, seal_cb_buf_op, &a, &rc);
    if (st != ADM_OK) return st;
    if (rc < 0) return map_seal_err(rc);
    if (rc == 0 || rc > cap) return ADM_ERR_POISONED;
    *out_rc = rc;
    return ADM_OK;
}

static int32_t seal_cleanup_db_handle(AdmDbHandle *db) {
    int32_t err = ADM_OK;
    if (db == NULL) {
        return ADM_OK;
    }
    if (db->sealed && db->seal_kr > 0 && db->shell != NULL && db->shell->has_seal_ops &&
        db->shell->seal_ops.keyring_close != NULL) {
        int32_t cst = seal_op_keyring_close(db->shell, db->seal_kr);
        if (cst == ADM_OK || cst == ADM_ERR_UNKNOWN_OUTCOME || cst == ADM_ERR_POISONED) {
            db->seal_kr = 0;
            if (cst != ADM_OK) {
                err = cst;
            }
        } else {
            /* Do not discard live keyring handle when close was refused (Opus H1 / Sol #11). */
            err = cst;
        }
    } else {
        db->seal_kr = 0;
    }
    if (db->seal_kr == 0) {
        db->sealed = false;
    }
    db->active_log_offset = 0u;
    adm_seal_wipe_bytes(db->active_log_salt, sizeof(db->active_log_salt));
    adm_seal_wipe_bytes(db->seal_logs, sizeof(db->seal_logs));
    db->seal_log_count = 0u;
    db->seal_seg_count = 0u;
    return err;
}

static int32_t seal_random_nonzero_salt(uint8_t out_salt[ADM_SEAL_SALT_BYTES]) {
    for (int tries = 0; tries < 8; tries++) {
        int32_t st = adm_shell_random_bytes(out_salt, ADM_SEAL_SALT_BYTES);
        if (st != ADM_OK) return st;
        uint8_t acc = 0u;
        for (size_t i = 0u; i < ADM_SEAL_SALT_BYTES; i++) acc |= out_salt[i];
        if (acc != 0u) return ADM_OK;
    }
    return ADM_ERR_IO;
}

static int32_t seal_manifest_alloc(AdmShell *sh, int64_t kr, const uint8_t *unsealed_64k,
                                   const uint64_t *log_seqs, const uint8_t *log_salts_flat,
                                   uint32_t log_cnt, uint8_t **out_sealed) {
    uint8_t msalt[ADM_SEAL_SALT_BYTES];
    int32_t st = seal_random_nonzero_salt(msalt);
    if (st != ADM_OK) return st;
    size_t req_len = 28u + (size_t)log_cnt * 32u + ADM_ADMN_SLOT_BYTES;
    uint8_t *req = (uint8_t *)malloc(req_len), *dst = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    if (req == NULL || dst == NULL) {
        free(req); free(dst); adm_seal_wipe_bytes(msalt, sizeof(msalt)); return ADM_ERR_CAPACITY_EXCEEDED;
    }
    memcpy(req, msalt, ADM_SEAL_SALT_BYTES);
    adm_put_le32(req + 24u, log_cnt);
    for (uint32_t i = 0u; i < log_cnt; i++) {
        size_t off = 28u + (size_t)i * 32u;
        adm_put_le64(req + off, log_seqs[i]);
        memcpy(req + off + 8u, log_salts_flat + (size_t)i * ADM_SEAL_SALT_BYTES, ADM_SEAL_SALT_BYTES);
    }
    memcpy(req + 28u + (size_t)log_cnt * 32u, unsealed_64k, ADM_ADMN_SLOT_BYTES);
    int64_t rc = 0;
    st = seal_call_buf(sh, 0, kr, 0, 0, req, (int64_t)req_len, dst, (int64_t)ADM_ADMN_SLOT_BYTES, &rc);
    adm_seal_wipe_bytes(msalt, sizeof(msalt)); adm_seal_wipe_bytes(req, req_len); free(req);
    if (st != ADM_OK || rc != (int64_t)ADM_ADMN_SLOT_BYTES) { free(dst); return (st != ADM_OK) ? st : ADM_ERR_CORRUPT; }
    *out_sealed = dst;
    return ADM_OK;
}

static int32_t seal_segment_alloc(AdmShell *sh, int64_t kr, int64_t seg_kind, const char *fname,
                                  const uint8_t *raw_adms, size_t raw_len,
                                  uint8_t **out_sealed, size_t *out_len) {
    if (seg_kind < ADM_SEG_KIND_GENESIS || seg_kind > ADM_SEG_KIND_VECTOR || raw_len > ADM_ADME_MAX_SEG_BYTES) {
        return ADM_ERR_BAD_ARG;
    }
    uint8_t ssalt[ADM_SEAL_SALT_BYTES];
    int32_t st = seal_random_nonzero_salt(ssalt);
    if (st != ADM_OK) return st;
    size_t flen = strlen(fname), req_len = 32u + flen + raw_len, out_cap = raw_len + 262244u + 1024u;
    uint8_t *req = (uint8_t *)malloc(req_len), *dst = (uint8_t *)malloc(out_cap);
    if (req == NULL || dst == NULL) {
        free(req); free(dst); adm_seal_wipe_bytes(ssalt, sizeof(ssalt)); return ADM_ERR_CAPACITY_EXCEEDED;
    }
    memcpy(req, ssalt, ADM_SEAL_SALT_BYTES);
    adm_put_le32(req + 24u, 65536u);
    adm_put_le32(req + 28u, (uint32_t)flen);
    memcpy(req + 32u, fname, flen);
    if (raw_len > 0u) memcpy(req + 32u + flen, raw_adms, raw_len);
    int64_t rc = 0;
    st = seal_call_buf(sh, 2, kr, seg_kind, 0, req, (int64_t)req_len, dst, (int64_t)out_cap, &rc);
    adm_seal_wipe_bytes(ssalt, sizeof(ssalt)); adm_seal_wipe_bytes(req, req_len); free(req);
    if (st != ADM_OK) { free(dst); return st; }
    *out_sealed = dst; *out_len = (size_t)rc;
    return ADM_OK;
}

static int32_t seal_open_segment_from_file(AdmShell *sh, AdmStoreHandle *store_h, int64_t kr, int64_t exp_kind,
                                           const char *fname, uint64_t fsz, bool exact_len,
                                           uint8_t **out_pt, size_t *out_len) {
    if (exp_kind < ADM_SEG_KIND_GENESIS || exp_kind > ADM_SEG_KIND_VECTOR || fsz > ADM_ADME_MAX_SEG_BYTES) {
        return ADM_ERR_CORRUPT;
    }
    size_t flen = strlen(fname), req_cap = 4u + flen + (size_t)(fsz > 0u ? fsz : 1u), got = 0u;
    uint8_t *req = (uint8_t *)malloc(req_cap);
    if (req == NULL) return ADM_ERR_CAPACITY_EXCEEDED;
    int32_t st = (int32_t)adm_store_handle_read_file(store_h, fname, 0u, req + 4u + flen, (size_t)fsz, &got);
    if (st != ADM_OK || (exact_len && got != (size_t)fsz)) { free(req); return (st != ADM_OK) ? st : ADM_ERR_CORRUPT; }
    adm_put_le32(req, (uint32_t)flen);
    memcpy(req + 4u, fname, flen);
    size_t out_cap = (got > 0u) ? got : 1024u;
    uint8_t *dst = (uint8_t *)malloc(out_cap);
    if (dst == NULL) { free(req); return ADM_ERR_CAPACITY_EXCEEDED; }
    int64_t rc = 0;
    st = seal_call_buf(sh, 3, kr, exp_kind, 0, req, (int64_t)(4u + flen + got), dst, (int64_t)out_cap, &rc);
    free(req);
    if (st != ADM_OK) { adm_seal_wipe_bytes(dst, out_cap); free(dst); return st; }
    *out_pt = dst; *out_len = (size_t)rc;
    return ADM_OK;
}

static void seal_record_log_salt(AdmDbHandle *db, uint64_t seq, const uint8_t salt[ADM_SEAL_SALT_BYTES],
                                 uint64_t first_lsn, uint64_t replay_end_lsn) {
    uint32_t idx = ADM_MAX_LOGS;
    for (uint32_t i = 0u; i < db->seal_log_count; i++) {
        if (db->seal_logs[i].seq == seq) { idx = i; break; }
    }
    if (idx == ADM_MAX_LOGS) {
        if (db->seal_log_count < ADM_MAX_LOGS) {
            idx = db->seal_log_count++;
        } else {
            memmove(&db->seal_logs[0], &db->seal_logs[1], (ADM_MAX_LOGS - 1u) * sizeof(db->seal_logs[0]));
            idx = ADM_MAX_LOGS - 1u;
        }
    }
    db->seal_logs[idx].seq = seq;
    memcpy(db->seal_logs[idx].salt, salt, ADM_SEAL_SALT_BYTES);
    db->seal_logs[idx].first_lsn = first_lsn;
    db->seal_logs[idx].replay_end_lsn = replay_end_lsn;
}

static int32_t seal_create_artifacts(AdmShell *shell, const AdmSealKeyConfig *seal_cfg,
                                     const uint8_t *gen_p, size_t gen_n,
                                     const uint8_t *log1_p, size_t log1_n,
                                     const uint8_t *m0_p, uint8_t **out_gen, size_t *out_gen_len,
                                     uint8_t out_log1[ADM_ADME_LOG_HEADER_BYTES], uint8_t **out_man0) {
    int64_t kr = 0;
    int32_t st = seal_op_keyring_open(shell, seal_cfg, &kr);
    if (st != ADM_OK) return st;
    uint8_t log1_salt[ADM_SEAL_SALT_BYTES];
    st = seal_random_nonzero_salt(log1_salt);
    if (st == ADM_OK) {
        int64_t gkind = seal_seg_kind_from_adms(gen_p, gen_n);
        if (gkind == 0) gkind = ADM_SEG_KIND_GENESIS;
        st = seal_segment_alloc(shell, kr, gkind, "genesis.adms", gen_p, gen_n, out_gen, out_gen_len);
    }
    if (st == ADM_OK) {
        uint64_t first_lsn = (log1_n >= ADM_ADML_HEADER_BYTES) ? adm_get_le64(log1_p + 24u) : 1u;
        int64_t lhrc = 0;
        st = seal_call_buf(shell, 4, kr, 1, (int64_t)first_lsn, log1_salt,
                           (int64_t)sizeof(log1_salt), out_log1, ADM_ADME_LOG_HEADER_BYTES, &lhrc);
        if (st == ADM_OK && lhrc != (int64_t)ADM_ADME_LOG_HEADER_BYTES) st = ADM_ERR_CORRUPT;
    }
    if (st == ADM_OK) {
        uint64_t lseq1 = 1u;
        uint8_t lsalts[1][ADM_SEAL_SALT_BYTES];
        memcpy(lsalts[0], log1_salt, ADM_SEAL_SALT_BYTES);
        st = seal_manifest_alloc(shell, kr, m0_p, &lseq1, &lsalts[0][0], 1u, out_man0);
        adm_seal_wipe_bytes(lsalts, sizeof(lsalts));
    }
    adm_seal_wipe_bytes(log1_salt, sizeof(log1_salt));
    int32_t cst = seal_op_keyring_close(shell, kr);
    if (st == ADM_OK && cst != ADM_OK) st = cst;
    return st;
}

/* --------------------------------------------------------------------------
 * Database creation: engine OP-CREATE validation first, then S4 storage (H2)
 * -------------------------------------------------------------------------- */

static int32_t adm_db_create_impl(AdmShell *shell, const char *db_name, int32_t dur_mode,
                                  uint64_t heap_budget, const AdmSealKeyConfig *seal_cfg,
                                  const uint8_t *create_req, size_t create_req_len, uint8_t *resp_buf,
                                  size_t resp_cap, size_t *out_resp_len) {
    if (shell == NULL || db_name == NULL || !adm_raw_name_valid(db_name) ||
        dur_mode < (int32_t)ADM_DUR_MODE_NONE || dur_mode > (int32_t)ADM_DUR_MODE_FULL ||
        create_req == NULL || create_req_len < ADM_ADMP_MIN_BYTES || create_req_len > ADM_ADMQ_MAX_BYTES ||
        out_resp_len == NULL || (resp_buf == NULL && resp_cap > 0u)) {
        return ADM_ERR_BAD_ARG;
    }
    *out_resp_len = 0u;
    if (!shell_check_direct_owner(shell)) return ADM_ERR_LOCKED;
    if (!shell->thread_started) return ADM_ERR_UNSUPPORTED_PLATFORM;
    if (seal_cfg != NULL) {
        if (!shell->has_seal_ops) return ADM_ERR_UNSUPPORTED_PROFILE;
        int32_t kst = seal_validate_key_cfg(seal_cfg);
        if (kst != ADM_OK) return kst;
    }

    uint64_t eff_budget = (heap_budget > 0u) ? heap_budget : shell->default_heap_budget;
    uint64_t charge = 0u;
    if (!add_u64_checked(shell->runtime_overhead_bytes, shell->bootstrap_allowance_bytes, &charge) ||
        !add_u64_checked(charge, eff_budget, &charge)) {
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    int32_t st = admit_reserve(shell, 1u, charge, charge, true);
    if (st != ADM_OK) return st;

    /* Open a transient engine handle to validate and execute OP-CREATE. */
    int64_t tmp_h = 0;
    st = shell_call_cmd(shell, ADM_CMD_OPEN, 0, NULL, 0, false, &tmp_h);
    if (st != ADM_OK || tmp_h < 1) {
        admit_release(shell, 1u, charge);
        return (st != ADM_OK) ? st : map_abi_error(tmp_h);
    }

    uint8_t *admr = NULL;
    size_t admr_len = 0u;
    st = engine_exec_and_read_alloc(shell, tmp_h, create_req, create_req_len, &admr, &admr_len);
    (void)shell_call_cmd(shell, ADM_CMD_CLOSE, tmp_h, NULL, 0, false, NULL);
    if (st != ADM_OK) { admit_release(shell, 1u, charge); return st; }

    uint32_t admr_status = 999u, cnt = 0u;
    AdmMvCur cur;
    const uint8_t *gen_p = NULL, *log1_p = NULL, *m0_p = NULL;
    size_t gen_n = 0u, log1_n = 0u, m0_n = 0u;
    AdmSlotHeader shdr;
    if (!parse_admr_header(admr, admr_len, &admr_status, &cur)) {
        st = ADM_ERR_BAD_RECORD;
    } else if (admr_status != ADM_ADMR_STATUS_OK) {
        if (resp_buf != NULL && admr_len <= resp_cap) {
            memcpy(resp_buf, admr, admr_len);
            *out_resp_len = admr_len;
        }
        st = map_admr_status(admr_status);
    } else if (!mv_rd_list(&cur, &cnt) || cnt != 5u ||
               !mv_rd_span(&cur, 6u, &gen_p, &gen_n) ||
               !mv_rd_span(&cur, 6u, &log1_p, &log1_n) ||
               !mv_rd_span(&cur, 6u, &m0_p, &m0_n) || m0_n != ADM_ADMN_SLOT_BYTES ||
               adm_admn_slot_header(m0_p, m0_n, &shdr) != ADM_OK ||
               shdr.heap_budget < 1 || shdr.dur_mode != (uint8_t)dur_mode) {
        st = ADM_ERR_BAD_RECORD;
    }

    uint8_t *sealed_gen = NULL, *sealed_man0 = NULL;
    size_t sealed_gen_len = 0u;
    uint8_t sealed_log1[ADM_ADME_LOG_HEADER_BYTES];
    AdmCreateFiles cf = {
        .genesis = gen_p, .genesis_len = gen_n, .log1_hdr = log1_p, .log1_hdr_len = log1_n,
        .manifest0 = m0_p, .manifest0_len = m0_n
    };
    if (st == ADM_OK && seal_cfg != NULL) {
        st = seal_create_artifacts(shell, seal_cfg, gen_p, gen_n, log1_p, log1_n, m0_p,
                                   &sealed_gen, &sealed_gen_len, sealed_log1, &sealed_man0);
        if (st == ADM_OK) {
            cf = (AdmCreateFiles){
                .genesis = sealed_gen, .genesis_len = sealed_gen_len,
                .log1_hdr = sealed_log1, .log1_hdr_len = sizeof(sealed_log1),
                .manifest0 = sealed_man0, .manifest0_len = ADM_ADMN_SLOT_BYTES
            };
        }
    }
    if (st == ADM_OK) {
        st = (int32_t)adm_store_create_edition(&shell->store, db_name, shdr.dur_mode, shdr.dur_class,
                                               (uint64_t)shdr.heap_budget, &cf, NULL, 0u);
        if (st == ADM_OK) {
            *out_resp_len = admr_len;
            if (resp_buf != NULL) {
                if (admr_len > resp_cap) st = ADM_ERR_CAPACITY_EXCEEDED;
                else memcpy(resp_buf, admr, admr_len);
            }
        }
    }
    free(sealed_gen);
    free(sealed_man0);
    free(admr);
    admit_release(shell, 1u, charge);
    return st;
}

int32_t adm_db_create(AdmShell *shell, const char *db_name, int32_t dur_mode, uint64_t heap_budget,
                      const uint8_t *create_req, size_t create_req_len, uint8_t *resp_buf,
                      size_t resp_cap, size_t *out_resp_len) {
    return adm_db_create_impl(shell, db_name, dur_mode, heap_budget, NULL, create_req, create_req_len,
                              resp_buf, resp_cap, out_resp_len);
}

int32_t adm_db_create_sealed(AdmShell *shell, const char *db_name, int32_t dur_mode, uint64_t heap_budget,
                             const AdmSealKeyConfig *seal_cfg, const uint8_t *create_req,
                             size_t create_req_len, uint8_t *resp_buf, size_t resp_cap,
                             size_t *out_resp_len) {
    if (seal_cfg == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    return adm_db_create_impl(shell, db_name, dur_mode, heap_budget, seal_cfg, create_req, create_req_len,
                              resp_buf, resp_cap, out_resp_len);
}

/* --------------------------------------------------------------------------
 * Database open: full bounded recovery protocol (H1 / M2)
 * -------------------------------------------------------------------------- */

static uint64_t parse_log_seq_from_name(const char *fname) { return adm_hc_parse_seq_name(0, fname); }

static void clear_pending_pump_resp(AdmDbHandle *h);
static int32_t db_maintain_checkpoint_locked(AdmDbHandle *h, uint8_t *resp_buf, size_t resp_cap,
                                             size_t *out_resp_len);

/* Scan an unsealed plaintext suspect log buffer in C for ANY valid ADML frame (matching lib/db_mobile/recover.aln
 * check-higher-unlisted-log bit-for-bit): ALWAYS extracts raw salt = buf[16..24) and scans [36..len) regardless
 * of header magic/version/CRC integrity! Returns true iff ZERO valid frames exist (failing closed on any valid
 * frame or forged-header CRC budget exhaustion). Sets *out_hdr_ok = true only when the 36 B header is valid. */
static bool verify_plaintext_suspect_log_clean(const uint8_t *buf, size_t len, bool *out_hdr_ok) {
    *out_hdr_ok = false;
    if (len < ADM_ADML_HEADER_BYTES) {
        return true;
    }
    if (memcmp(buf, "ADML", 4u) == 0 && adm_get_le32(buf + 4u) == 1u &&
        adm_get_le32(buf + 32u) == adm_crc32c(buf, 32u)) {
        *out_hdr_ok = true;
    }
    const uint8_t *salt = buf + 16u;
    uint32_t salt_crc = adm_crc32c(salt, 8u);
    size_t crc_budget = (len * 4u > 65536u) ? (len * 4u) : 65536u;
    size_t cand_left = 1024u;
    for (size_t off = ADM_ADML_HEADER_BYTES; off + 24u <= len; off++) {
        uint32_t plen = adm_get_le32(buf + off);
        uint32_t op = adm_get_le32(buf + off + 4u);
        uint64_t lsn = adm_get_le64(buf + off + 8u);
        uint32_t fhcrc = adm_get_le32(buf + off + 16u);
        if (op < 1u || op > 5u || lsn < 1u || lsn > ADM_U60_MAX ||
            (uint64_t)plen + 24u > 3670016u || off + (size_t)plen + 24u > len) {
            continue;
        }
        uint32_t calc_hcrc = adm_crc32c_update(salt_crc, buf + off, 16u);
        if (fhcrc != calc_hcrc) {
            continue;
        }
        if (cand_left == 0u || (size_t)plen > crc_budget) {
            return false; /* Fail closed on forged-header CRC budget exhaustion. */
        }
        cand_left--;
        crc_budget -= (size_t)plen;
        uint32_t want_fcrc = adm_get_le32(buf + off + 20u + (size_t)plen);
        uint32_t calc_fcrc = adm_crc32c_update(calc_hcrc, buf + off + 20u, (size_t)plen);
        if (calc_fcrc == want_fcrc) {
            return false; /* Authentic frame found! */
        }
    }
    return true;
}

/* Build exact manifest-listed log-salt arrays from unsealed 64 KiB ADMN slot mb + incoming (new_seq, new_lsalt)
 * so neither writable open nor rotation ever drops a required listed log salt when seal_log_count == ADM_MAX_LOGS! */
static int32_t seal_build_manifest_salts_from_mb(const AdmDbHandle *db, const uint8_t *mb,
                                                 uint64_t new_seq, const uint8_t new_lsalt[ADM_SEAL_SALT_BYTES],
                                                 uint64_t out_seqs[ADM_MAX_LOGS],
                                                 uint8_t out_salts[ADM_MAX_LOGS][ADM_SEAL_SALT_BYTES],
                                                 uint32_t *out_cnt) {
    uint16_t ns = adm_get_le16(mb + 88u);
    uint16_t ng = adm_get_le16(mb + 90u);
    uint16_t nl = adm_get_le16(mb + 92u);
    size_t off_logs = 96u + (size_t)ns * 12u + (size_t)ng * 72u;
    if (nl < 1u || nl > ADM_MAX_LOGS || off_logs + (size_t)nl * 64u > ADM_ADMN_SLOT_BYTES - 4u) {
        return ADM_ERR_BAD_RECORD;
    }
    uint32_t scnt = 0u;
    for (uint16_t li = 0u; li < nl; li++) {
        uint64_t lseq = adm_get_le64(mb + off_logs + (size_t)li * 64u);
        if (lseq == new_seq) {
            out_seqs[scnt] = new_seq;
            memcpy(out_salts[scnt], new_lsalt, ADM_SEAL_SALT_BYTES);
            scnt++;
        } else {
            bool found_s = false;
            for (uint32_t ci = 0u; ci < db->seal_log_count; ci++) {
                if (db->seal_logs[ci].seq == lseq) {
                    out_seqs[scnt] = lseq;
                    memcpy(out_salts[scnt], db->seal_logs[ci].salt, ADM_SEAL_SALT_BYTES);
                    scnt++;
                    found_s = true;
                    break;
                }
            }
            if (!found_s) {
                return ADM_ERR_CORRUPT;
            }
        }
    }
    *out_cnt = scnt;
    return ADM_OK;
}

static void seal_commit_manifest_salts(AdmDbHandle *db, const uint64_t *seqs,
                                       const uint8_t *salts_flat, uint32_t scnt,
                                       uint64_t new_seq, uint64_t new_first_lsn,
                                       const uint8_t new_lsalt[ADM_SEAL_SALT_BYTES]) {
    adm_seal_wipe_bytes(db->seal_logs, sizeof(db->seal_logs));
    db->seal_log_count = scnt;
    for (uint32_t ci = 0u; ci < scnt; ci++) {
        db->seal_logs[ci].seq = seqs[ci];
        memcpy(db->seal_logs[ci].salt, salts_flat + (size_t)ci * ADM_SEAL_SALT_BYTES, ADM_SEAL_SALT_BYTES);
        db->seal_logs[ci].first_lsn = (seqs[ci] == new_seq) ? new_first_lsn : 1u;
        db->seal_logs[ci].replay_end_lsn = 0u;
    }
    memcpy(db->active_log_salt, new_lsalt, ADM_SEAL_SALT_BYTES);
    db->active_log_offset = ADM_ADME_LOG_HEADER_BYTES;
}

/* Retry deleting any obsolete files retained in h->retry_obs from earlier failed unlink attempts. */
static void db_retry_pending_obsolete(AdmDbHandle *h, uint64_t *deleted_bytes, bool *any_failed) {
    if (h == NULL || h->retry_obs.items == NULL || h->retry_obs.cnt == 0u) return;
    uint32_t old_cnt = h->retry_obs.cnt, keep = 0u;
    for (uint32_t i = 0u; i < old_cnt; i++) {
        const char *nm = h->retry_obs.items[i];
        if (strcmp(nm, h->active_log_name) == 0) continue;
        if (!adm_engine_file_name_valid(nm) ||
            unmap_quarantine_is_edition_blocked(h->store_h.enc_name, h->store_h.ed_id)) {
            if (keep != i) memcpy(h->retry_obs.items[keep], nm, 64u);
            keep++; *any_failed = true; continue;
        }
        if (db_revoke_mapped_seg_by_name(h, nm) == ADM_OK) {
            uint64_t fsz = 0u;
            (void)adm_store_handle_file_size(&h->store_h, nm, &fsz);
            AdmStatus dst = adm_store_handle_delete_file(&h->store_h, nm);
            if (dst == ADM_OK) { if (*deleted_bytes <= ADM_U60_MAX - fsz) *deleted_bytes += fsz; continue; }
            if (dst == ADM_ERR_NOT_FOUND) continue;
        }
        if (keep != i) memcpy(h->retry_obs.items[keep], nm, 64u);
        keep++; *any_failed = true;
    }
    h->retry_obs.cnt = keep;
    if (keep == 0u) obs_set_free(&h->retry_obs);
    else if (keep < old_cnt) obs_set_reindex(&h->retry_obs);
}

/* Delete one valid non-active obsolete file, or retain it in h->retry_obs and mark *any_failed when blocked by
 * unmap quarantine or transient revoke/unlink errors so still_more stays accurate. */
static void db_delete_or_retry_obsolete(AdmDbHandle *h, const char *name, size_t nlen,
                                        uint64_t *deleted_bytes, bool *any_failed) {
    if (h == NULL || name == NULL || nlen == 0u || nlen >= 64u) return;
    if (strcmp(name, h->active_log_name) == 0 || !adm_engine_file_name_valid(name)) return;
    if (!unmap_quarantine_is_edition_blocked(h->store_h.enc_name, h->store_h.ed_id) &&
        db_revoke_mapped_seg_by_name(h, name) == ADM_OK) {
        uint64_t fsz = 0u;
        (void)adm_store_handle_file_size(&h->store_h, name, &fsz);
        AdmStatus dst = adm_store_handle_delete_file(&h->store_h, name);
        if (dst == ADM_OK) { if (*deleted_bytes <= ADM_U60_MAX - fsz) *deleted_bytes += fsz; return; }
        if (dst == ADM_ERR_NOT_FOUND) return;
    }
    *any_failed = true;
    (void)obs_set_add(&h->retry_obs, name, nlen);
}

static int32_t rotate_write_log_and_manifest_locked(AdmDbHandle *h, uint64_t next_seq, const char *lstr,
                                                    const uint8_t *lhdr_copy, size_t lhdr_n,
                                                    const uint8_t *mb_copy, int tslot);

typedef struct AdmOpenCtx {
    AdmShell *shell;
    AdmDbHandle *db;
    AdmStoreHandle *h;
    int64_t eh;
    AdmBuf body;
    uint64_t stage1, seal_cut_lsn, seal_durable_frontier;
    int64_t sel_mode, sel_cls, sel_budget, sel_sv, active_log_seq, sel_cut_lsn, sel_df_lsn, sel_log0_first_lsn;
    int64_t max_log_seq, max_ckpt_id;
    uint32_t sel_logs_cnt, req_cnt, req_files_cap;
    bool inspect_has_more;
    uint64_t loaded_final_lsn, loaded_active_log_size;
    char (*req_files)[64];
    AdmObsSet open_obs;
} AdmOpenCtx;

static int32_t open_load_slot_if_missing(AdmStoreHandle *h, const char *fname,
                                         uint8_t **slot_alloc, size_t *slot_len, uint16_t *out_r1) {
    if (*slot_alloc != NULL) return ADM_OK;
    uint64_t msz = 0u;
    if (adm_store_handle_file_size(h, fname, &msz) != ADM_OK || msz != ADM_ADMN_SLOT_BYTES) return ADM_OK;
    uint8_t *p = (uint8_t *)calloc(1u, ADM_SLOT_FRAME_HEAD + ADM_ADMN_SLOT_BYTES + ADM_SLOT_FRAME_TAIL);
    if (p == NULL) return ADM_ERR_CAPACITY_EXCEEDED;
    size_t got = 0u;
    (void)adm_store_handle_read_file(h, fname, 0u, p + ADM_SLOT_FRAME_HEAD, ADM_ADMN_SLOT_BYTES, &got);
    if (got == ADM_ADMN_SLOT_BYTES) {
        if (out_r1 != NULL) *out_r1 = adm_get_le16(p + ADM_SLOT_FRAME_HEAD + 18u);
        *slot_len = got;
    } else {
        *slot_len = 0u;
    }
    *slot_alloc = p;
    return ADM_OK;
}

static int32_t open_send_single_slot_inplace(AdmShell *sh, int64_t eh, uint8_t *slot_alloc, int slot_idx,
                                             uint8_t **resp, size_t *rlen, AdmMvCur *cur) {
    uint8_t *m = slot_alloc + ((slot_idx == 0) ? 6u : 1u);
    admq_write_hdr(m, 65571u, ADM_OP_OPEN_SELECT);
    m[16] = 7u; adm_put_le32(m + 17u, 2u);
    if (slot_idx == 0) {
        m[21] = 6u; adm_put_le32(m + 22u, ADM_ADMN_SLOT_BYTES);
        m[65562] = 6u; adm_put_le32(m + 65563u, 0u);
    } else {
        m[21] = 6u; adm_put_le32(m + 22u, 0u);
        m[26] = 6u; adm_put_le32(m + 27u, ADM_ADMN_SLOT_BYTES);
    }
    adm_put_le32(m + 65567u, adm_crc32c(m, 65567u));
    return engine_send_admq_raw(sh, eh, m, 65571u, resp, rlen, cur);
}

static int32_t open_select_unsealed(AdmOpenCtx *oc, uint8_t **s0a, size_t *n0, uint8_t **s1a, size_t *n1,
                                    bool fast_single, uint16_t *r0, uint16_t *r1,
                                    uint8_t **resp, size_t *rlen, AdmMvCur *cur) {
    uint8_t *s0 = *s0a ? (*s0a + ADM_SLOT_FRAME_HEAD) : NULL;
    uint8_t *s1 = *s1a ? (*s1a + ADM_SLOT_FRAME_HEAD) : NULL;
    if (s0 != NULL && *n0 == ADM_ADMN_SLOT_BYTES) *r0 = adm_get_le16(s0 + 18u);
    if (s1 != NULL && *n1 == ADM_ADMN_SLOT_BYTES) *r1 = adm_get_le16(s1 + 18u);
    AdmSlotHeader sh0, sh1;
    bool ok0 = fast_single ? (s0 != NULL) : (s0 != NULL && *n0 == ADM_ADMN_SLOT_BYTES && adm_admn_slot_header(s0, *n0, &sh0) == ADM_OK);
    bool ok1 = fast_single ? (s1 != NULL) : (s1 != NULL && *n1 == ADM_ADMN_SLOT_BYTES && adm_admn_slot_header(s1, *n1, &sh1) == ADM_OK);
    bool sent_single = false;
    static const uint8_t zhdr16[16] = {0};
    int32_t st = ADM_OK;
    if ((ok0 && !ok1) || (ok0 && ok1 && sh0.generation > sh1.generation)) {
        sent_single = true;
        st = open_send_single_slot_inplace(oc->shell, oc->eh, *s0a, 0, resp, rlen, cur);
    } else if ((ok1 && !ok0) || (ok0 && ok1 && sh1.generation > sh0.generation)) {
        sent_single = true;
        st = open_send_single_slot_inplace(oc->shell, oc->eh, *s1a, 1, resp, rlen, cur);
    } else {
        abuf_put(&oc->body, zhdr16, 16u);
        mv_put_list(&oc->body, 2u);
        mv_put_bytes(&oc->body, s0, *n0);
        mv_put_bytes(&oc->body, s1, *n1);
        st = engine_send_op_preframed(oc->shell, oc->eh, ADM_OP_OPEN_SELECT, &oc->body, resp, rlen, cur);
    }
    if (st != ADM_OK && st != ADM_ERR_POISONED && sent_single) {
        (void)open_load_slot_if_missing(oc->h, "manifest.0", s0a, n0, r0);
        (void)open_load_slot_if_missing(oc->h, "manifest.1", s1a, n1, r1);
        s0 = *s0a ? (*s0a + ADM_SLOT_FRAME_HEAD) : NULL;
        s1 = *s1a ? (*s1a + ADM_SLOT_FRAME_HEAD) : NULL;
        if (s0 != NULL || s1 != NULL) {
            oc->body.len = 0u; oc->body.oom = false;
            abuf_put(&oc->body, zhdr16, 16u);
            mv_put_list(&oc->body, 2u);
            mv_put_bytes(&oc->body, (s0 != NULL && *n0 == ADM_ADMN_SLOT_BYTES) ? s0 : (const uint8_t *)"",
                         (s0 != NULL && *n0 == ADM_ADMN_SLOT_BYTES) ? *n0 : 0u);
            mv_put_bytes(&oc->body, (s1 != NULL && *n1 == ADM_ADMN_SLOT_BYTES) ? s1 : (const uint8_t *)"",
                         (s1 != NULL && *n1 == ADM_ADMN_SLOT_BYTES) ? *n1 : 0u);
            st = engine_send_op_preframed(oc->shell, oc->eh, ADM_OP_OPEN_SELECT, &oc->body, resp, rlen, cur);
        }
    }
    return st;
}

static int32_t open_select_sealed(AdmOpenCtx *oc, const AdmSealKeyConfig *seal_cfg,
                                  const uint8_t *s0, size_t n0, const uint8_t *s1, size_t n1,
                                  uint8_t **resp, size_t *rlen, AdmMvCur *cur) {
    int64_t kr = 0;
    int32_t st = seal_op_keyring_open(oc->shell, seal_cfg, &kr);
    if (st != ADM_OK) return st;
    oc->db->sealed = true; oc->db->scratch_sensitive = true; oc->db->seal_kr = kr;
    size_t mreq_len = 8u + n0 + n1, mout_cap = 40u + ADM_MAX_LOGS * 48u + ADM_ADMN_SLOT_BYTES;
    uint8_t *mreq = (uint8_t *)malloc(mreq_len), *mout = (uint8_t *)malloc(mout_cap);
    if (mreq == NULL || mout == NULL) { free(mreq); free(mout); return ADM_ERR_CAPACITY_EXCEEDED; }
    adm_put_le32(mreq, (uint32_t)n0); adm_put_le32(mreq + 4u, (uint32_t)n1);
    if (n0 > 0u) memcpy(mreq + 8u, s0, n0);
    if (n1 > 0u) memcpy(mreq + 8u + n0, s1, n1);
    int64_t mrc = 0;
    st = seal_call_buf(oc->shell, 1, kr, (int64_t)seal_cfg->min_generation, 0,
                       mreq, (int64_t)mreq_len, mout, (int64_t)mout_cap, &mrc);
    free(mreq);
    if (st != ADM_OK || mrc < 40 + (int64_t)ADM_ADMN_SLOT_BYTES) {
        adm_seal_wipe_bytes(mout, mout_cap); free(mout);
        return (st != ADM_OK) ? st : ADM_ERR_CORRUPT;
    }
    uint64_t sel_slot = adm_get_le64(mout), num_logs = adm_get_le64(mout + 32u);
    oc->db->manifest_gen = adm_get_le64(mout + 8u);
    oc->seal_cut_lsn = adm_get_le64(mout + 16u);
    oc->seal_durable_frontier = adm_get_le64(mout + 24u);
    size_t hdr_bytes = 40u + (size_t)num_logs * 48u;
    if (num_logs > ADM_MAX_LOGS || (size_t)mrc != hdr_bytes + ADM_ADMN_SLOT_BYTES) {
        adm_seal_wipe_bytes(mout, mout_cap); free(mout); return ADM_ERR_CORRUPT;
    }
    for (uint64_t i = 0u; i < num_logs; i++) {
        size_t loff = 40u + (size_t)i * 48u;
        seal_record_log_salt(oc->db, adm_get_le64(mout + loff), mout + loff + 8u,
                             adm_get_le64(mout + loff + 32u), adm_get_le64(mout + loff + 40u));
    }
    const uint8_t *us = mout + hdr_bytes;
    mv_put_list(&oc->body, 2u);
    mv_put_bytes(&oc->body, (sel_slot == 0u) ? us : (const uint8_t *)"", (sel_slot == 0u) ? ADM_ADMN_SLOT_BYTES : 0u);
    mv_put_bytes(&oc->body, (sel_slot != 0u) ? us : (const uint8_t *)"", (sel_slot != 0u) ? ADM_ADMN_SLOT_BYTES : 0u);
    adm_seal_wipe_bytes(mout, mout_cap); free(mout);
    return engine_send_op(oc->shell, oc->eh, ADM_OP_OPEN_SELECT, &oc->body, resp, rlen, cur);
}

static int32_t open_phase_select(AdmOpenCtx *oc, const AdmSealKeyConfig *seal_cfg) {
    AdmStoreHandle *h = oc->h;
    uint8_t *s0a = h->cached_m0, *s1a = h->cached_m1;
    size_t n0 = h->cached_m0_len, n1 = h->cached_m1_len;
    h->cached_m0 = h->cached_m1 = NULL; h->cached_m0_len = h->cached_m1_len = 0u;
    if (s0a != NULL && n0 > ADM_ADMN_SLOT_BYTES) { adm_store_release_slot_buf(&oc->shell->store, s0a); s0a = NULL; n0 = 0u; }
    if (s1a != NULL && n1 > ADM_ADMN_SLOT_BYTES) { adm_store_release_slot_buf(&oc->shell->store, s1a); s1a = NULL; n1 = 0u; }
    bool fast_single = (seal_cfg == NULL) &&
        ((s0a != NULL && n0 == ADM_ADMN_SLOT_BYTES && s1a == NULL) ||
         (s1a != NULL && n1 == ADM_ADMN_SLOT_BYTES && s0a == NULL));
    int32_t st = ADM_OK;
    if (!fast_single) {
        st = open_load_slot_if_missing(h, "manifest.0", &s0a, &n0, NULL);
        if (st == ADM_OK) st = open_load_slot_if_missing(h, "manifest.1", &s1a, &n1, NULL);
        if (st != ADM_OK) {
            adm_store_release_slot_buf(&oc->shell->store, s0a);
            adm_store_release_slot_buf(&oc->shell->store, s1a);
            return st;
        }
    }
    uint8_t *s0 = s0a ? (s0a + ADM_SLOT_FRAME_HEAD) : NULL, *s1 = s1a ? (s1a + ADM_SLOT_FRAME_HEAD) : NULL;
    int64_t sr0 = s0 ? adm_hc_seal_inspect(0, s0, (uint64_t)n0) : 0;
    int64_t sr1 = (sr0 == 0 && s1) ? adm_hc_seal_inspect(0, s1, (uint64_t)n1) : 0;
    if (sr0 < 0 || sr1 < 0 || (seal_cfg == NULL && (sr0 > 0 || sr1 > 0))) {
        adm_store_release_slot_buf(&oc->shell->store, s0a);
        adm_store_release_slot_buf(&oc->shell->store, s1a);
        return (sr0 < 0 || sr1 < 0) ? ADM_ERR_CORRUPT : ADM_ERR_UNSUPPORTED_PROFILE;
    }

    uint16_t r0 = 0u, r1 = 0u;
    uint8_t *resp = NULL;
    size_t rlen = 0u;
    AdmMvCur cur;
    st = (seal_cfg == NULL) ? open_select_unsealed(oc, &s0a, &n0, &s1a, &n1, fast_single, &r0, &r1, &resp, &rlen, &cur)
                            : open_select_sealed(oc, seal_cfg, s0, n0, s1, n1, &resp, &rlen, &cur);
    adm_store_release_slot_buf(&oc->shell->store, s0a);
    adm_store_release_slot_buf(&oc->shell->store, s1a);
    if (oc->body.cap > 70000u) {
        bool sens = oc->body.sensitive;
        abuf_free(&oc->body); abuf_init(&oc->body, 4096u); oc->body.sensitive = sens;
    } else {
        oc->body.len = 0u; oc->body.oom = false;
    }
    if (st != ADM_OK) return st;

    uint32_t cnt = 0u, hcnt = 0u, scnt = 0u, lcnt = 0u;
    int64_t tmp_slot = 0, tmp_gen = 0;
    if (!mv_rd_list(&cur, &cnt) || cnt != 6u || !mv_rd_list(&cur, &hcnt) || hcnt != 8u ||
        !mv_rd_int(&cur, &tmp_slot) || !mv_rd_int(&cur, &tmp_gen) ||
        !mv_rd_int(&cur, &oc->sel_mode) || !mv_rd_int(&cur, &oc->sel_cls) ||
        !mv_rd_int(&cur, &oc->sel_budget) || !mv_rd_int(&cur, &oc->sel_sv) ||
        !mv_rd_int(&cur, &oc->sel_cut_lsn) || !mv_rd_int(&cur, &oc->sel_df_lsn) ||
        !mv_skip_depth(&cur, 0) || !mv_rd_int(&cur, &oc->active_log_seq) ||
        !mv_skip_depth(&cur, 0) || !mv_rd_list(&cur, &scnt)) { free(resp); return ADM_ERR_BAD_RECORD; }
    if (tmp_gen >= 1) oc->db->manifest_gen = (uint64_t)tmp_gen;
    if (!oc->db->sealed) oc->db->manifest_feat_flags = (tmp_slot == 0) ? r0 : r1;
    oc->db->seal_seg_count = 0u;
    for (uint32_t si = 0u; si < scnt; si++) {
        uint32_t ecnt = 0u; int64_t ekind = 0, elen = 0;
        const uint8_t *ename = NULL; size_t enamelen = 0u;
        if (!mv_rd_list(&cur, &ecnt) || ecnt != 7u || !mv_rd_int(&cur, &ekind) ||
            !mv_rd_span(&cur, 5u, &ename, &enamelen) || enamelen == 0u || enamelen >= 64u ||
            !mv_rd_int(&cur, &elen) || elen < 0 || !mv_skip_depth(&cur, 0) || !mv_skip_depth(&cur, 0) ||
            !mv_skip_depth(&cur, 0) || !mv_skip_depth(&cur, 0)) { free(resp); return ADM_ERR_BAD_RECORD; }
        if (oc->db->seal_seg_count < ADM_MAX_SEG_META) {
            if (!db_ensure_seal_seg_cap(oc->db, oc->db->seal_seg_count + 1u)) { free(resp); return ADM_ERR_CAPACITY_EXCEEDED; }
            uint32_t idx = oc->db->seal_seg_count++;
            memcpy(oc->db->seal_segs[idx].name, ename, enamelen); oc->db->seal_segs[idx].name[enamelen] = '\0';
            oc->db->seal_segs[idx].kind = ekind; oc->db->seal_segs[idx].expected_len = (uint64_t)elen;
        }
    }
    if (mv_rd_list(&cur, &lcnt)) {
        oc->sel_logs_cnt = lcnt;
        uint32_t le_cnt = 0u; int64_t le_seq = 0, le_fl = -1;
        if (lcnt == 1u && mv_rd_list(&cur, &le_cnt) && le_cnt == 5u &&
            mv_rd_int(&cur, &le_seq) && mv_skip_depth(&cur, 0) && mv_skip_depth(&cur, 0) && mv_rd_int(&cur, &le_fl)) {
            oc->sel_log0_first_lsn = le_fl;
        }
    }
    free(resp);
    if (oc->sel_budget < 1 || (uint64_t)oc->sel_budget > ADM_U60_MAX ||
        oc->sel_mode != (int64_t)h->dur_mode || oc->sel_cls != (int64_t)h->dur_class ||
        (uint64_t)oc->sel_budget != h->heap_budget) return ADM_ERR_CORRUPT;
    uint64_t total_db_bytes = 0u;
    if (!add_u64_checked(oc->stage1, (uint64_t)oc->sel_budget, &total_db_bytes)) return ADM_ERR_CAPACITY_EXCEEDED;
    st = admit_reserve(oc->shell, 0u, (uint64_t)oc->sel_budget, total_db_bytes, true);
    if (st == ADM_OK) oc->db->reserved_bytes = total_db_bytes;
    return st;
}

static int32_t open_inspect_suspect_batch(AdmOpenCtx *oc, char susp_names[][64], uint32_t take,
                                          size_t inspect_dir_cnt, uint8_t **resp, size_t *rlen, AdmMvCur *cur) {
    uint64_t susp_sizes[32], batch_bytes = 256u;
    uint32_t fit_take = 0u;
    uint64_t max_susp = oc->db->sealed ? (uint64_t)ADM_ADME_MAX_LOG_BYTES : (uint64_t)ADM_ADMQ_MAX_BYTES;
    for (uint32_t i = 0; i < take; i++) {
        uint64_t fsz = 0u;
        int32_t st = (int32_t)adm_store_handle_file_size(oc->h, susp_names[i], &fsz);
        if (st != ADM_OK || fsz > max_susp) return (st != ADM_OK) ? st : ADM_ERR_CORRUPT;
        uint64_t wire_add = (oc->db->sealed || fsz > (uint64_t)ADM_ADMQ_MAX_BYTES - 1024u)
                            ? ((uint64_t)ADM_ADML_HEADER_BYTES + 32u) : (fsz + 32u);
        if (fit_take > 0u && batch_bytes + wire_add > (uint64_t)ADM_ADMQ_MAX_BYTES - 1024u) break;
        susp_sizes[fit_take++] = fsz; batch_bytes += wire_add;
    }
    oc->body.len = 0u; oc->body.oom = false;
    mv_put_list(&oc->body, 3u); mv_put_list(&oc->body, 0u); mv_put_list(&oc->body, fit_take);
    for (uint32_t i = 0; i < fit_take; i++) {
        uint64_t fsz = susp_sizes[i];
        uint8_t *sbuf = (uint8_t *)malloc((size_t)(fsz > 0u ? fsz : 1u));
        if (sbuf == NULL) return ADM_ERR_CAPACITY_EXCEEDED;
        size_t got = 0u;
        int32_t st = (int32_t)adm_store_handle_read_file(oc->h, susp_names[i], 0u, sbuf, (size_t)fsz, &got);
        if (st != ADM_OK) { free(sbuf); return st; }
        uint64_t exp_seq = parse_log_seq_from_name(susp_names[i]);
        if (oc->db->sealed) {
            size_t lreq_len = 72u + got;
            uint8_t *lreq = (uint8_t *)malloc(lreq_len), *lout = (uint8_t *)malloc(64u);
            if (lreq == NULL || lout == NULL) { free(lreq); free(lout); free(sbuf); return ADM_ERR_CAPACITY_EXCEEDED; }
            memset(lreq, 0, 72u); adm_put_le64(lreq, exp_seq); memset(lreq + 8u, 1, ADM_SEAL_SALT_BYTES);
            adm_put_le64(lreq + 32u, 1u); adm_put_le32(lreq + 64u, 2u);
            if (got > 0u) memcpy(lreq + 72u, sbuf, got);
            int64_t lurc = 0;
            st = seal_call_buf(oc->shell, 7, oc->db->seal_kr, 0, 0, lreq, (int64_t)lreq_len, lout, 64, &lurc);
            adm_seal_wipe_bytes(lreq, lreq_len); free(lreq); free(sbuf);
            if (st != ADM_OK || lurc != (int64_t)ADM_ADML_HEADER_BYTES) {
                adm_seal_wipe_bytes(lout, 64u); free(lout); return (st != ADM_OK) ? st : ADM_ERR_CORRUPT;
            }
            sbuf = lout; got = (size_t)lurc;
        } else if (got > (size_t)ADM_ADMQ_MAX_BYTES - 1024u) {
            bool hdr_ok = false;
            if (!verify_plaintext_suspect_log_clean(sbuf, got, &hdr_ok)) { free(sbuf); return ADM_ERR_CORRUPT; }
            got = hdr_ok ? ADM_ADML_HEADER_BYTES : 0u;
        }
        mv_put_list(&oc->body, 2u); mv_put_int(&oc->body, (int64_t)exp_seq); mv_put_bytes(&oc->body, sbuf, got);
        if (oc->db->sealed) adm_seal_wipe_bytes(sbuf, got);
        free(sbuf);
        if (!obs_set_add(&oc->open_obs, susp_names[i], strlen(susp_names[i]))) return ADM_ERR_CAPACITY_EXCEEDED;
    }
    mv_put_int(&oc->body, (int64_t)(inspect_dir_cnt > 64u ? inspect_dir_cnt : 64u));
    return engine_send_op(oc->shell, oc->eh, ADM_OP_INSPECT, &oc->body, resp, rlen, cur);
}

static int32_t open_phase_inspect(AdmOpenCtx *oc) {
    char fnames_small[32][64], (*fnames_heap)[64] = NULL, (*fnames_use)[64] = fnames_small;
    size_t fcnt = 0u;
    int32_t st = (int32_t)adm_store_handle_list_engine_files(oc->h, fnames_small, 32u, &fcnt);
    for (size_t lcap = 512u; st == ADM_ERR_CAPACITY_EXCEEDED && lcap <= 32768u; lcap *= 4u) {
        free(fnames_heap);
        fnames_heap = (char (*)[64])malloc(lcap * 64u);
        if (fnames_heap == NULL) return ADM_ERR_CAPACITY_EXCEEDED;
        fnames_use = fnames_heap; fcnt = 0u;
        st = (int32_t)adm_store_handle_list_engine_files(oc->h, fnames_heap, lcap, &fcnt);
    }
    if (st != ADM_OK) { free(fnames_heap); return st; }
    oc->body.len = 0u; oc->body.oom = false;
    mv_put_list(&oc->body, 3u); mv_put_list(&oc->body, (uint32_t)fcnt);
    for (size_t i = 0; i < fcnt; i++) mv_put_str(&oc->body, fnames_use[i]);
    free(fnames_heap);
    mv_put_list(&oc->body, 0u);
    mv_put_int(&oc->body, (int64_t)(fcnt > 64u ? fcnt : 64u));

    uint8_t *resp = NULL; size_t rlen = 0u; AdmMvCur cur;
    st = engine_send_op(oc->shell, oc->eh, ADM_OP_INSPECT, &oc->body, &resp, &rlen, &cur);
    if (st != ADM_OK) return st;

    oc->max_log_seq = oc->active_log_seq;
    size_t max_rounds = 17u;
    uint32_t prev_susp = UINT32_MAX;
    for (size_t round = 0u; round < max_rounds; round++) {
        uint32_t cnt = 0u, obs_cnt = 0u, susp_cnt = 0u;
        int64_t seen_log = 0, seen_ckpt = 0;
        if (!mv_rd_list(&cur, &cnt) || cnt != 6u || !mv_rd_int(&cur, &seen_log) || !mv_rd_int(&cur, &seen_ckpt)) {
            free(resp); return ADM_ERR_BAD_RECORD;
        }
        if (round == 0u) {
            if (!mv_rd_list(&cur, &obs_cnt) || obs_cnt > 32768u || (size_t)obs_cnt > cur.len - cur.pos) {
                free(resp); return ADM_ERR_BAD_RECORD;
            }
            for (uint32_t i = 0u; i < obs_cnt; i++) {
                const uint8_t *op = NULL; size_t on = 0u;
                if (!mv_rd_span(&cur, 5u, &op, &on) || on >= 64u) { free(resp); return ADM_ERR_BAD_RECORD; }
                if (on > 0u && !obs_set_add(&oc->open_obs, (const char *)op, on)) { free(resp); return ADM_ERR_CAPACITY_EXCEEDED; }
            }
        } else if (!mv_skip_depth(&cur, 0)) { free(resp); return ADM_ERR_BAD_RECORD; }
        if (!mv_rd_list(&cur, &oc->req_cnt)) { free(resp); return ADM_ERR_BAD_RECORD; }
        if (seen_log > oc->max_log_seq) oc->max_log_seq = seen_log;
        if (seen_ckpt > oc->max_ckpt_id) oc->max_ckpt_id = seen_ckpt;
        if (oc->req_cnt > 512u) { free(resp); return ADM_ERR_CAPACITY_EXCEEDED; }
        if (oc->req_cnt > oc->req_files_cap) {
            char (*nr)[64] = (char (*)[64])realloc(oc->req_files, (size_t)oc->req_cnt * 64u);
            if (nr == NULL) { free(resp); return ADM_ERR_CAPACITY_EXCEEDED; }
            oc->req_files = nr; oc->req_files_cap = oc->req_cnt;
        }
        for (uint32_t i = 0; i < oc->req_cnt; i++) {
            const uint8_t *sp = NULL; size_t sn = 0u;
            if (!mv_rd_span(&cur, 5u, &sp, &sn) || sn >= 64u) { free(resp); return ADM_ERR_BAD_RECORD; }
            memcpy(oc->req_files[i], sp, sn); oc->req_files[i][sn] = '\0';
        }
        if (!mv_rd_list(&cur, &susp_cnt)) { free(resp); return ADM_ERR_BAD_RECORD; }
        if (susp_cnt == 0u) {
            bool hmo = false;
            if (mv_rd_bool(&cur, &hmo)) oc->inspect_has_more = hmo;
            free(resp);
            return ADM_OK;
        }
        if (round == 0u && (size_t)susp_cnt + 2u > max_rounds) max_rounds = (size_t)susp_cnt + 2u;
        if (round + 1u >= max_rounds || susp_cnt >= prev_susp) { free(resp); return ADM_ERR_CORRUPT; }
        prev_susp = susp_cnt;
        char susp_names[32][64];
        uint32_t take = (susp_cnt < 32u) ? susp_cnt : 32u;
        for (uint32_t i = 0; i < take; i++) {
            const uint8_t *sp = NULL; size_t sn = 0u;
            if (!mv_rd_span(&cur, 5u, &sp, &sn) || sn >= 64u) { free(resp); return ADM_ERR_BAD_RECORD; }
            memcpy(susp_names[i], sp, sn); susp_names[i][sn] = '\0';
        }
        free(resp); resp = NULL;
        st = open_inspect_suspect_batch(oc, susp_names, take, fcnt, &resp, &rlen, &cur);
        if (st != ADM_OK) return st;
    }
    free(resp);
    return ADM_ERR_CORRUPT;
}

static int32_t open_stream_buf_chunks(AdmOpenCtx *oc, const char *fname, const uint8_t *buf, size_t len) {
    for (size_t off = 0u; off < len; ) {
        size_t want = (len - off > ADM_LOAD_CHUNK_BYTES) ? ADM_LOAD_CHUNK_BYTES : (len - off);
        oc->body.len = 0u; oc->body.oom = false;
        mv_put_list(&oc->body, 5u); mv_put_str(&oc->body, fname);
        mv_put_int(&oc->body, (int64_t)off); mv_put_int(&oc->body, (int64_t)len);
        mv_put_bytes(&oc->body, buf + off, want); mv_put_bool(&oc->body, false);
        uint8_t *resp = NULL; size_t rlen = 0u; AdmMvCur cur;
        int32_t st = engine_send_op(oc->shell, oc->eh, ADM_OP_LOAD_CHUNK, &oc->body, &resp, &rlen, &cur);
        if (st != ADM_OK) return st;
        free(resp);
        off += want;
    }
    return ADM_OK;
}

static int32_t open_stream_file_chunks(AdmOpenCtx *oc, const char *fname, uint64_t fsz) {
    uint8_t *cbuf = (uint8_t *)malloc(ADM_LOAD_CHUNK_BYTES);
    if (cbuf == NULL) return ADM_ERR_CAPACITY_EXCEEDED;
    int32_t st = ADM_OK;
    for (uint64_t off = 0u; off < fsz; ) {
        size_t want = (size_t)((fsz - off > ADM_LOAD_CHUNK_BYTES) ? ADM_LOAD_CHUNK_BYTES : (fsz - off)), cgot = 0u;
        st = (int32_t)adm_store_handle_read_file(oc->h, fname, off, cbuf, want, &cgot);
        if (st != ADM_OK || cgot == 0u) { st = (st != ADM_OK) ? st : ADM_ERR_CORRUPT; break; }
        oc->body.len = 0u; oc->body.oom = false;
        mv_put_list(&oc->body, 5u); mv_put_str(&oc->body, fname);
        mv_put_int(&oc->body, (int64_t)off); mv_put_int(&oc->body, (int64_t)fsz);
        mv_put_bytes(&oc->body, cbuf, cgot); mv_put_bool(&oc->body, false);
        uint8_t *resp = NULL; size_t rlen = 0u; AdmMvCur cur;
        st = engine_send_op(oc->shell, oc->eh, ADM_OP_LOAD_CHUNK, &oc->body, &resp, &rlen, &cur);
        if (st != ADM_OK) break;
        free(resp);
        off += (uint64_t)cgot;
    }
    free(cbuf);
    return st;
}

static int32_t open_unseal_log_buf(AdmOpenCtx *oc, const char *fname, uint8_t *ct, size_t ct_len,
                                   uint8_t **out_pt, size_t *out_len) {
    uint64_t lseq = parse_log_seq_from_name(fname);
    int found = -1;
    for (uint32_t li = 0u; li < oc->db->seal_log_count; li++) {
        if (oc->db->seal_logs[li].seq == lseq) { found = (int)li; break; }
    }
    if (found < 0) { free(ct); return ADM_ERR_CORRUPT; }
    uint64_t first_lsn = oc->db->seal_logs[found].first_lsn, rep_end = oc->db->seal_logs[found].replay_end_lsn;
    uint64_t req_lsn = oc->seal_durable_frontier, end_p1 = 0u;
    uint32_t end_rec = 0u;
    if ((uint32_t)(found + 1) < oc->db->seal_log_count) {
        uint64_t nf = oc->db->seal_logs[found + 1].first_lsn, we = (nf > 0u) ? (nf - 1u) : 0u;
        req_lsn = we; end_p1 = we + 1u; end_rec = (rep_end == we && rep_end > 0u) ? 1u : 0u;
    } else if (rep_end > 0u) {
        end_p1 = rep_end + 1u; end_rec = 1u;
    }
    size_t lreq_len = 72u + ct_len, lout_cap = ct_len + 4096u;
    uint8_t *lreq = (uint8_t *)malloc(lreq_len), *lout = (uint8_t *)malloc(lout_cap);
    if (lreq == NULL || lout == NULL) { free(lreq); free(lout); free(ct); return ADM_ERR_CAPACITY_EXCEEDED; }
    adm_put_le64(lreq, lseq);
    memcpy(lreq + 8u, oc->db->seal_logs[found].salt, ADM_SEAL_SALT_BYTES);
    adm_put_le64(lreq + 32u, first_lsn); adm_put_le64(lreq + 40u, oc->seal_cut_lsn);
    adm_put_le64(lreq + 48u, req_lsn); adm_put_le64(lreq + 56u, end_p1);
    adm_put_le32(lreq + 64u, end_rec); adm_put_le32(lreq + 68u, 1000000u);
    if (ct_len > 0u) memcpy(lreq + 72u, ct, ct_len);
    int64_t lurc = 0;
    int32_t st = seal_call_buf(oc->shell, 7, oc->db->seal_kr, 0, 0, lreq, (int64_t)lreq_len, lout, (int64_t)lout_cap, &lurc);
    adm_seal_wipe_bytes(lreq, lreq_len); free(lreq); free(ct);
    if (st != ADM_OK) { free(lout); return st; }
    if ((size_t)lurc > ADM_ADMQ_MAX_BYTES) { adm_seal_wipe_bytes(lout, (size_t)lurc); free(lout); return ADM_ERR_CORRUPT; }
    *out_pt = lout; *out_len = (size_t)lurc;
    return ADM_OK;
}

static int32_t open_try_mmap_seg(AdmOpenCtx *oc, const char *fname, int64_t skind, bool v2_rows_cap,
                                 uint64_t exp_len, uint64_t max_raw, uint64_t *out_fsz, bool *have_fsz,
                                 bool *did_mmap) {
    *did_mmap = false;
    uint64_t map_len = exp_len;
    if (map_len == 0u) {
        int32_t st = (int32_t)adm_store_handle_file_size(oc->h, fname, out_fsz);
        if (st != ADM_OK || *out_fsz > max_raw) return (st != ADM_OK) ? st : ADM_ERR_CORRUPT;
        *have_fsz = true; map_len = *out_fsz;
    }
    if (map_len < ADM_ADMS_MIN_BYTES || map_len > max_raw) return ADM_OK;
    bool want_random = false;
#ifdef ADM_ENABLE_TEST_HOOKS
    const char *env = getenv("ADM_BENCH_MADV_RANDOM");
    want_random = (skind == ADM_SEG_KIND_ROWS && env != NULL && env[0] == '1');
#endif
    ExtMapAttachArg marg = {
        .store_h = oc->h, .engine_handle = oc->eh, .seg_name = fname, .expected_len = map_len,
        .seg_kind = (int)skind | (v2_rows_cap ? ADM_MMAP_FLAG_V2_CAP : 0) | (want_random ? ADM_MMAP_FLAG_RANDOM : 0),
        .owner_tag = oc->db->db_incarnation_tag, .is_ckpt_attach = false
    };
    int64_t mrc = 0;
    int32_t est = shell_call_ext(oc->shell, ext_cb_map_register_attach, &marg, &mrc);
    if (est != ADM_OK || marg.out_status == ADM_ERR_POISONED || oc->shell->trapped) {
        return (est != ADM_OK) ? est : ADM_ERR_POISONED;
    }
    if (marg.out_status == ADM_OK && marg.out_slot_tok > 0) {
        if (!db_record_mapped_seg(oc->db, fname, marg.out_slot_tok)) {
            ExtRevokeOneArg rarg = { marg.out_slot_tok };
            int64_t rrc = -1;
            int32_t rst = shell_call_ext(oc->shell, ext_cb_unpin_and_revoke, &rarg, &rrc);
            if (rst != ADM_OK || rrc != 0) { db_mark_unmap_quar(oc->h, &oc->shell->store); return ADM_ERR_UNMAP_FAILED; }
            return ADM_ERR_CAPACITY_EXCEEDED;
        }
        if (marg.out_adapt_base != NULL) {
            oc->db->lazy_adapt_base = marg.out_adapt_base;
            oc->db->lazy_adapt_len = marg.out_adapt_len;
            oc->db->lazy_adapt_reads = 0u;
        }
        *did_mmap = true;
        return ADM_OK;
    }
    if (marg.out_status == ADM_ERR_CORRUPT || marg.out_status == ADM_ERR_UNMAP_FAILED ||
        marg.out_status == ADM_ERR_UNSUPPORTED_PROFILE) return marg.out_status;
    return ADM_OK;
}

static int32_t open_phase_load_one(AdmOpenCtx *oc, const char *fname, bool do_fin, bool *any_non_inline) {
    AdmDbHandle *db = oc->db;
    int64_t fk = (strncmp(fname, "log-", 4u) == 0) ? 1 : 0;
    int64_t skind = (fk == 0) ? seal_lookup_seg_kind(db, fname) : 0;
    uint64_t exp_len = (fk == 0) ? seg_lookup_expected_len(db, fname) : 0u;
    bool v2_rows = (!db->sealed && fk == 0 && skind == ADM_SEG_KIND_ROWS && (db->manifest_feat_flags & ADM_ADMN_FEAT_ADMS_V2) != 0u);
    uint64_t max_raw = db->sealed
        ? ((fk == 1) ? (uint64_t)ADM_ADME_MAX_LOG_BYTES : (uint64_t)ADM_ADME_MAX_SEG_BYTES)
        : ((fk == 0) ? (v2_rows ? (uint64_t)ADM_ADMS_V2_MAX_FILE_BYTES : (uint64_t)ADM_ADMS_MAX_FILE_BYTES) : (uint64_t)ADM_ADMQ_MAX_BYTES);
    uint64_t fsz = 0u;
    bool have_fsz = false;
    int32_t st = ADM_OK;
    if (fk == 0 && db->mmap_active && !db->sealed &&
        atomic_load_explicit(&db->mapped_seg_count, memory_order_relaxed) < ADM_MAX_SEG_META &&
        (skind == ADM_SEG_KIND_ROWS || skind == ADM_SEG_KIND_SEARCH)) {
        bool did_mmap = false;
        st = open_try_mmap_seg(oc, fname, skind, v2_rows, exp_len, max_raw, &fsz, &have_fsz, &did_mmap);
        if (st != ADM_OK) return st;
        if (did_mmap) { *any_non_inline = true; return ADM_OK; }
    }
    uint8_t small_buf[4096], *fbuf = NULL;
    bool fbuf_stack = false;
    size_t got = 0u;
    if (!db->sealed && !have_fsz) {
        AdmStatus sst = adm_store_handle_read_small_ro(oc->h, fname, max_raw, small_buf, sizeof(small_buf), &fsz, &got);
        if (sst == ADM_OK) { have_fsz = true; fbuf = small_buf; fbuf_stack = true; }
        else if (sst == ADM_ERR_CAPACITY_EXCEEDED) have_fsz = true;
        else if (sst != ADM_ERR_BUSY) return (int32_t)sst;
    }
    if (!have_fsz) {
        st = (int32_t)adm_store_handle_file_size(oc->h, fname, &fsz);
        if (st != ADM_OK || fsz > max_raw) return (st != ADM_OK) ? st : ADM_ERR_CORRUPT;
    }
    if (!db->sealed && fbuf == NULL && fsz > ADM_LOAD_CHUNK_BYTES) {
        st = open_stream_file_chunks(oc, fname, fsz);
        if (st == ADM_OK) *any_non_inline = true;
        return st;
    }
    if (fbuf == NULL && db->sealed && fk == 0) {
        if (skind == 0) return ADM_ERR_CORRUPT;
        st = seal_open_segment_from_file(oc->shell, oc->h, db->seal_kr, skind, fname, fsz, false, &fbuf, &got);
        if (st != ADM_OK) return st;
        if (got < ADM_ADMS_MIN_BYTES || got > ADM_ADMS_MAX_FILE_BYTES ||
            memcmp(fbuf, "ADMS", 4u) != 0 || adm_get_le32(fbuf + 4u) != 1u) {
            adm_seal_wipe_bytes(fbuf, got); free(fbuf); return ADM_ERR_CORRUPT;
        }
    } else if (fbuf == NULL) {
        if (!db->sealed && fsz <= sizeof(small_buf)) { fbuf = small_buf; fbuf_stack = true; }
        else if ((fbuf = (uint8_t *)malloc((size_t)(fsz > 0u ? fsz : 1u))) == NULL) return ADM_ERR_CAPACITY_EXCEEDED;
        st = (int32_t)adm_store_handle_read_file(oc->h, fname, 0u, fbuf, (size_t)fsz, &got);
        if (st != ADM_OK) { if (!fbuf_stack) free(fbuf); return st; }
        if (db->sealed) {
            st = open_unseal_log_buf(oc, fname, fbuf, got, &fbuf, &got);
            if (st != ADM_OK) return st;
        }
    }
    if (got > ADM_LOAD_CHUNK_BYTES) {
        st = open_stream_buf_chunks(oc, fname, fbuf, got);
        if (db->sealed) adm_seal_wipe_bytes(fbuf, got);
        if (!fbuf_stack) free(fbuf);
        if (st == ADM_OK) *any_non_inline = true;
        return st;
    }
    if (fk == 1 && parse_log_seq_from_name(fname) == (uint64_t)oc->active_log_seq) oc->loaded_active_log_size = (uint64_t)got;
    oc->body.len = 0u; oc->body.oom = false;
    mv_put_list(&oc->body, 4u); mv_put_int(&oc->body, fk); mv_put_str(&oc->body, fname);
    mv_put_bytes(&oc->body, fbuf, got); mv_put_bool(&oc->body, do_fin);
    if (db->sealed) adm_seal_wipe_bytes(fbuf, got);
    if (!fbuf_stack) free(fbuf);
    uint8_t *resp = NULL; size_t rlen = 0u; AdmMvCur cur;
    st = engine_send_op(oc->shell, oc->eh, ADM_OP_LOAD, &oc->body, &resp, &rlen, &cur);
    if (st != ADM_OK) return st;
    if (do_fin) {
        *any_non_inline = false;
        uint32_t lcnt = 0u; int64_t flsn = 0;
        if (mv_rd_list(&cur, &lcnt) && lcnt >= 1u && mv_rd_int(&cur, &flsn) && flsn >= 0) oc->loaded_final_lsn = (uint64_t)flsn;
    }
    free(resp);
    return ADM_OK;
}

static int32_t open_phase_end(AdmOpenCtx *oc, int32_t require_writable) {
    AdmDbHandle *db = oc->db;
    AdmStoreHandle *h = oc->h;
    uint64_t next_seq = (oc->max_log_seq > 0) ? ((uint64_t)oc->max_log_seq + 1u) : 2u;
    bool can_defer = h->writable && !db->sealed && oc->shell->use_r1_direct &&
        !h->was_unstable && h->stable_valid && !h->had_diff_boot_wf && !h->had_garbage_eds &&
        oc->open_obs.cnt == 0u && !oc->inspect_has_more &&
        db->manifest_gen >= 2u && db->manifest_gen < ADM_U60_MAX && oc->sel_logs_cnt == 1u &&
        oc->sel_cut_lsn >= 0 && (uint64_t)oc->sel_cut_lsn < ADM_U60_MAX && next_seq <= ADM_U60_MAX &&
        oc->sel_df_lsn == oc->sel_cut_lsn && oc->loaded_final_lsn == (uint64_t)oc->sel_cut_lsn &&
        oc->sel_log0_first_lsn == oc->sel_cut_lsn + 1 && oc->loaded_active_log_size == ADM_ADML_HEADER_BYTES;
    uint8_t *resp = NULL; size_t rlen = 0u; AdmMvCur cur;
    int32_t st = ADM_OK;
    if (can_defer) {
        oc->body.len = 0u; oc->body.oom = false;
        mv_put_list(&oc->body, 3u); mv_put_int(&oc->body, (int64_t)next_seq);
        mv_put_bytes(&oc->body, NULL, 0u); mv_put_bool(&oc->body, true);
        st = engine_send_op(oc->shell, oc->eh, ADM_OP_OPEN_END, &oc->body, &resp, &rlen, &cur);
        if (st == ADM_ERR_BUSY) can_defer = false;
        else if (st != ADM_OK) return st;
    }
    if (!can_defer) {
        uint8_t nsalt[8] = {0u};
        if (h->writable && (st = adm_shell_random_bytes(nsalt, sizeof(nsalt))) != ADM_OK) return st;
        oc->body.len = 0u; oc->body.oom = false;
        mv_put_list(&oc->body, 2u); mv_put_int(&oc->body, (int64_t)next_seq);
        mv_put_bytes(&oc->body, nsalt, sizeof(nsalt));
        if ((st = engine_send_op(oc->shell, oc->eh, ADM_OP_OPEN_END, &oc->body, &resp, &rlen, &cur)) != ADM_OK) return st;
    }

    uint32_t cnt = 0u; bool eng_w = false, eng_deg = false, need_fence = false; int64_t tslot = -1;
    const uint8_t *mb = NULL, *lname = NULL, *lhdr = NULL; size_t mb_n = 0u, lname_n = 0u, lhdr_n = 0u;
    if (!mv_rd_list(&cur, &cnt) || cnt != 8u || !mv_rd_bool(&cur, &eng_w) || !mv_rd_bool(&cur, &eng_deg) ||
        !mv_rd_int(&cur, &tslot) || !mv_rd_span(&cur, 6u, &mb, &mb_n) || !mv_rd_span(&cur, 5u, &lname, &lname_n) ||
        !mv_rd_span(&cur, 6u, &lhdr, &lhdr_n) || lname_n >= 64u || !mv_skip_depth(&cur, 0) ||
        !mv_rd_bool(&cur, &need_fence)) { free(resp); return ADM_ERR_BAD_RECORD; }

    if (eng_w && can_defer && !need_fence && tslot == -1 && mb_n == 0u && lname_n == 0u) {
        db->open_end_deferred = true; db->def_next_log_seq = next_seq;
        db->active_log_seq = (oc->active_log_seq > 0) ? (uint64_t)oc->active_log_seq : 1u;
        snprintf(db->active_log_name, sizeof(db->active_log_name), "log-%llu.adml", (unsigned long long)db->active_log_seq);
        db->next_log_seq = next_seq + 1u;
        free(resp);
    } else if (eng_w) {
        char lstr[64];
        if (!h->writable || (tslot != 0 && tslot != 1) || mb_n != ADM_ADMN_SLOT_BYTES || lname_n == 0u) { free(resp); return ADM_ERR_BAD_RECORD; }
        memcpy(lstr, lname, lname_n); lstr[lname_n] = '\0';
        uint64_t new_seq = parse_log_seq_from_name(lstr);
        AdmSlotHeader shdr;
        if (!adm_engine_file_name_valid(lstr) || strncmp(lstr, "log-", 4u) != 0 || new_seq == 0u ||
            adm_admn_slot_header(mb, mb_n, &shdr) != ADM_OK) { free(resp); return ADM_ERR_BAD_RECORD; }
        db->dur_mode = (int32_t)h->dur_mode;
        st = (int32_t)adm_store_handle_prepare_mutation(h);
        if (st == ADM_OK) st = rotate_write_log_and_manifest_locked(db, new_seq, lstr, lhdr, lhdr_n, mb, (int)tslot);
        free(resp);
        if (st != ADM_OK) return st;

        oc->body.len = 0u; oc->body.oom = false;
        mv_put_list(&oc->body, 1u); mv_put_int(&oc->body, (int64_t)shdr.generation);
        if ((st = engine_send_op(oc->shell, oc->eh, ADM_OP_MANIFEST_PUBLISHED, &oc->body, &resp, &rlen, &cur)) != ADM_OK) return st;
        uint32_t p_outer = 0u, p_obs = 0u;
        if (mv_rd_list(&cur, &p_outer) && p_outer == 1u && mv_rd_list(&cur, &p_obs)) {
            for (uint32_t i = 0u; i < p_obs; i++) {
                const uint8_t *op = NULL; size_t on = 0u;
                if (!mv_rd_span(&cur, 5u, &op, &on) || on >= 64u) break;
                if (on > 0u) (void)obs_set_add(&oc->open_obs, (const char *)op, on);
            }
        }
        free(resp);
        db->manifest_gen = shdr.generation; db->active_log_seq = new_seq; db->next_log_seq = new_seq + 1u;
        snprintf(db->active_log_name, sizeof(db->active_log_name), "%s", lstr);
        adm_store_handle_set_active_log(h, new_seq);

        if (oc->open_obs.cnt > 0u || oc->inspect_has_more) {
            uint64_t deleted_bytes = 0u; bool any_del_failed = false;
            for (uint32_t i = 0u; i < oc->open_obs.cnt; i++) {
                db_delete_or_retry_obsolete(db, oc->open_obs.items[i], strlen(oc->open_obs.items[i]), &deleted_bytes, &any_del_failed);
            }
            oc->inspect_has_more = oc->inspect_has_more || any_del_failed;
            oc->body.len = 0u; oc->body.oom = false;
            mv_put_list(&oc->body, 3u); mv_put_int(&oc->body, 5);
            mv_put_int(&oc->body, (int64_t)deleted_bytes); mv_put_bool(&oc->body, oc->inspect_has_more);
            if ((st = engine_send_op(oc->shell, oc->eh, ADM_OP_MAINTAIN, &oc->body, &resp, &rlen, &cur)) != ADM_OK) return st;
            free(resp);
        }
    } else {
        free(resp);
        db->active_log_seq = (oc->active_log_seq > 0) ? (uint64_t)oc->active_log_seq : 1u;
        db->next_log_seq = db->active_log_seq + 1u;
        snprintf(db->active_log_name, sizeof(db->active_log_name), "log-%llu.adml", (unsigned long long)db->active_log_seq);
    }

    db->dur_mode = (int32_t)h->dur_mode;
    db->appended_lsn = oc->loaded_final_lsn; db->flushed_lsn = oc->loaded_final_lsn;
    db->next_ckpt_id = (oc->max_ckpt_id > 0) ? ((uint64_t)oc->max_ckpt_id + 1u) : 1u;
    db->has_more_obsolete = oc->inspect_has_more;
    h->writable = h->writable && eng_w; h->dur_degraded = eng_deg;
    if (require_writable && !h->writable) return ADM_ERR_DURABILITY_UNAVAILABLE;
    if (h->writable && need_fence) {
        uint8_t fence_resp[4096]; size_t fence_rlen = 0u;
        atomic_store_explicit(&db->ckpt_in_flight, true, memory_order_release);
        pthread_mutex_lock(&db->op_mu);
        st = db_maintain_checkpoint_locked(db, fence_resp, sizeof(fence_resp), &fence_rlen);
        clear_pending_pump_resp(db);
        pthread_mutex_unlock(&db->op_mu);
        atomic_store_explicit(&db->ckpt_in_flight, false, memory_order_release);
        if (st != ADM_OK) return st;
    }
    return ADM_OK;
}

static int32_t open_teardown_db(AdmDbHandle *db, int32_t st, bool revoke_maps) {
    AdmShell *shell = db->shell;
    (void)seal_cleanup_db_handle(db);
    if (db->engine_handle > 0) (void)shell_call_cmd(shell, ADM_CMD_CLOSE, db->engine_handle, NULL, 0, false, NULL);
    if (revoke_maps && ext_db_force_revoke_all(db) == ADM_ERR_UNMAP_FAILED) st = ADM_ERR_UNMAP_FAILED;
    adm_store_handle_close(&db->store_h);
    admit_release(shell, 1u, db->reserved_bytes);
    pthread_mutex_destroy(&db->op_mu);
    db_free_dyn_tables(db);
    free(db);
    return st;
}

static int32_t open_phase_begin_and_load(AdmOpenCtx *oc, int32_t require_writable, const AdmOpenOpts *open_opts,
                                         int32_t open_verify, int32_t seg_format_override) {
    AdmShell *shell = oc->shell;
    AdmDbHandle *db = oc->db;
    uint8_t adp_cls = (oc->h->dur_mode == ADM_DUR_MODE_NONE) ? ADM_DUR_CLASS_NONE : adm_store_detect_class(&shell->store);
    uint64_t free_b = oc->h->writable ? adm_store_handle_free_space(oc->h) : 0u;
    if (free_b > ADM_U60_MAX) free_b = ADM_U60_MAX;
    if (db->db_incarnation_tag == 0u || db->db_incarnation_tag > (uint64_t)ADM_I61_MAX) return ADM_ERR_CAPACITY_EXCEEDED;
    bool send_v2 = (open_verify != 0 || seg_format_override != 0);
    oc->body.len = 0u; oc->body.oom = false;
    mv_put_list(&oc->body, send_v2 ? 9u : 7u);
    mv_put_int(&oc->body, (oc->sel_sv >= 1) ? oc->sel_sv : 1);
    mv_put_bool(&oc->body, require_writable != 0); mv_put_bool(&oc->body, oc->h->writable);
    mv_put_int(&oc->body, (int64_t)adp_cls); mv_put_int(&oc->body, (int64_t)free_b);
    mv_put_int(&oc->body, 0); mv_put_int(&oc->body, (int64_t)db->db_incarnation_tag);
    if (send_v2) { mv_put_int(&oc->body, (int64_t)open_verify); mv_put_int(&oc->body, (int64_t)seg_format_override); }
    uint8_t *resp = NULL; size_t rlen = 0u; AdmMvCur cur;
    int32_t st = engine_send_op(shell, oc->eh, ADM_OP_OPEN_BEGIN, &oc->body, &resp, &rlen, &cur);
    if (st != ADM_OK) return st;
    free(resp);

    if ((st = open_phase_inspect(oc)) != ADM_OK) return st;
    if (open_opts != NULL && open_opts->open_defs_mv != NULL && open_opts->open_defs_mv_len > 0u) {
        oc->body.len = 0u; oc->body.oom = false;
        abuf_put(&oc->body, open_opts->open_defs_mv, open_opts->open_defs_mv_len);
        if ((st = engine_send_op(shell, oc->eh, ADM_OP_OPEN_DEFS, &oc->body, &resp, &rlen, &cur)) != ADM_OK) return st;
        free(resp);
    }
    bool any_non_inline = false;
    for (uint32_t i = 0u; i < oc->req_cnt; i++) {
        if ((st = open_phase_load_one(oc, oc->req_files[i], (i + 1u == oc->req_cnt), &any_non_inline)) != ADM_OK) return st;
    }
    if (any_non_inline) {
        oc->body.len = 0u; oc->body.oom = false;
        mv_put_list(&oc->body, 4u); mv_put_int(&oc->body, 0); mv_put_str(&oc->body, "");
        mv_put_bytes(&oc->body, NULL, 0u); mv_put_bool(&oc->body, true);
        if ((st = engine_send_op(shell, oc->eh, ADM_OP_LOAD, &oc->body, &resp, &rlen, &cur)) != ADM_OK) return st;
        uint32_t lcnt = 0u; int64_t flsn = 0;
        if (mv_rd_list(&cur, &lcnt) && lcnt >= 1u && mv_rd_int(&cur, &flsn) && flsn >= 0) oc->loaded_final_lsn = (uint64_t)flsn;
        free(resp);
    }
    free(oc->req_files); oc->req_files = NULL;
    adm_store_handle_discard_premmap(oc->h);
    return ADM_OK;
}

static int32_t adm_db_open_impl(AdmShell *shell, const char *db_name, int32_t require_writable,
                                const AdmSealKeyConfig *seal_cfg, const AdmOpenOpts *open_opts,
                                int32_t open_verify, int32_t seg_format_override,
                                AdmDbHandle **out_handle, int32_t *out_writable, int32_t *out_dur_degraded) {
    if (shell == NULL || db_name == NULL || out_handle == NULL ||
        open_verify < 0 || open_verify > 2 || seg_format_override < 0 || seg_format_override > 2 ||
        (seal_cfg != NULL && (open_verify == ADM_OPEN_VERIFY_LAZY_BLOCK || seg_format_override == 2))) return ADM_ERR_BAD_ARG;
    *out_handle = NULL;
    if (out_writable != NULL) *out_writable = 0;
    if (out_dur_degraded != NULL) *out_dur_degraded = 0;
    if (!shell_check_direct_owner(shell)) return ADM_ERR_LOCKED;
    if (!shell->thread_started) return ADM_ERR_UNSUPPORTED_PLATFORM;
    if (seal_cfg != NULL) {
        if (!shell->has_seal_ops) return ADM_ERR_UNSUPPORTED_PROFILE;
        int32_t kst = seal_validate_key_cfg(seal_cfg);
        if (kst != ADM_OK) return kst;
    }

    uint64_t stage1 = 0u;
    if (!add_u64_checked(shell->runtime_overhead_bytes, shell->bootstrap_allowance_bytes, &stage1)) return ADM_ERR_CAPACITY_EXCEEDED;
    int32_t st = admit_reserve(shell, 1u, stage1, stage1, true);
    if (st != ADM_OK) return st;

    AdmDbHandle *db = (AdmDbHandle *)calloc(1u, sizeof(*db));
    if (db == NULL) { admit_release(shell, 1u, stage1); return ADM_ERR_CAPACITY_EXCEEDED; }
    pthread_mutexattr_t mattr;
    if (pthread_mutexattr_init(&mattr) != 0) { admit_release(shell, 1u, stage1); free(db); return ADM_ERR_IO; }
    pthread_mutexattr_settype(&mattr, PTHREAD_MUTEX_RECURSIVE);
    int mrc = pthread_mutex_init(&db->op_mu, &mattr);
    pthread_mutexattr_destroy(&mattr);
    if (mrc != 0) { admit_release(shell, 1u, stage1); free(db); return ADM_ERR_IO; }

    db->shell = shell; db->slot_reserved = true; db->reserved_bytes = stage1;
    db->db_incarnation_tag = atomic_fetch_add_explicit(&g_next_db_incarnation, 1u, memory_order_relaxed) + 1u;
    db->vec_import_seq = 1u; db->mmap_override = (open_opts != NULL) ? open_opts->mmap_override : 0;
    atomic_init(&db->mapped_seg_count, 0u); atomic_init(&db->ckpt_state, 0u); atomic_init(&db->ckpt_in_flight, false);
    db->open_verify = open_verify; db->seg_format = (seg_format_override == 2) ? 2 : 1;
    db->mmap_active = (shell->use_r1_direct && seal_cfg == NULL) &&
        ((open_opts != NULL && open_opts->mmap_override == 2) ? false
         : ((open_opts != NULL && open_opts->mmap_override == 1) ? true
            : atomic_load_explicit(&shell->mmap_enabled, memory_order_acquire)));
    atomic_init(&db->state, (int32_t)ADM_DB_LIVE);

    AdmStoreOpenOpts sopts = { .require_writable = (require_writable != 0), .read_only_requested = false };
    st = (int32_t)adm_store_open_edition_v2(&shell->store, db_name, &sopts,
                                            (seal_cfg == NULL && db->mmap_active && open_verify == ADM_OPEN_VERIFY_LAZY_BLOCK),
                                            &db->store_h);
    if (st == ADM_OK && unmap_quarantine_is_edition_blocked(db->store_h.enc_name, db->store_h.ed_id)) {
        if (require_writable != 0) { adm_store_handle_close(&db->store_h); st = ADM_ERR_UNMAP_FAILED; }
        else { db->store_h.writable = false; db->store_h.dur_degraded = true; }
    }
    if (st != ADM_OK) { admit_release(shell, 1u, stage1); pthread_mutex_destroy(&db->op_mu); free(db); return st; }

    int64_t eh = 0;
    st = shell_call_cmd(shell, ADM_CMD_OPEN, 0, NULL, 0, false, &eh);
    if (st != ADM_OK || eh < 1) return open_teardown_db(db, (st != ADM_OK) ? st : map_abi_error(eh), false);
    db->engine_handle = eh;

    int32_t prof_lvl = (shell->cached_profile_level >= 0) ? shell->cached_profile_level
                     : ((shell->ops.profile_level != NULL) ? (int32_t)shell->ops.profile_level() : -1);
    if (prof_lvl >= 3) {
        int64_t brc = 0; int32_t bst = ADM_OK;
        if (shell->use_r1_direct && shell->r1_vec_bind_inc != NULL) {
            ExtVecBindArg barg = { eh, (int64_t)db->db_incarnation_tag };
            bst = shell_call_ext(shell, ext_cb_vec_bind_inc, &barg, &brc);
            if (bst == ADM_OK && brc == 0) db->vec_api_supported = true;
            else if (bst != ADM_OK || brc != ADM_ABI_ERR_VEC_STUB) return open_teardown_db(db, (bst != ADM_OK) ? bst : map_abi_error(brc), false);
        } else if (!shell->use_r1_direct && shell->thread_started) {
            bst = shell_call_serve_vec(shell, ADM_CMD_VEC_BIND, eh, NULL, (int64_t)db->db_incarnation_tag, NULL, 0, 0, &brc);
            if (bst == ADM_OK && brc == 0) db->vec_api_supported = true;
            else if (bst != ADM_OK || brc != ADM_ABI_ERR_RANGE) return open_teardown_db(db, (bst != ADM_OK) ? bst : map_abi_error(brc), false);
        }
    }

    AdmOpenCtx oc = {
        .shell = shell, .db = db, .h = &db->store_h, .eh = eh, .stage1 = stage1,
        .sel_sv = 1, .active_log_seq = 1, .sel_cut_lsn = -1, .sel_df_lsn = -1, .sel_log0_first_lsn = -1
    };
    abuf_init(&oc.body, 512u);
    oc.body.sensitive = (seal_cfg != NULL);
    bool revoke_maps = false;
    st = open_phase_select(&oc, seal_cfg);
    if (st == ADM_OK) { revoke_maps = true; st = open_phase_begin_and_load(&oc, require_writable, open_opts, open_verify, seg_format_override); }
    if (st == ADM_OK) st = open_phase_end(&oc, require_writable);
    free(oc.req_files); obs_set_free(&oc.open_obs); abuf_free(&oc.body);
    if (st != ADM_OK) return open_teardown_db(db, st, revoke_maps);

    pthread_mutex_lock(&shell->adm_mu);
    bool registered = false;
    for (size_t i = 0; i < ADM_MAX_LIVE_DBS; i++) {
        if (shell->live_dbs[i] == NULL) { shell->live_dbs[i] = db; registered = true; break; }
    }
    pthread_mutex_unlock(&shell->adm_mu);
    if (!registered) return open_teardown_db(db, ADM_ERR_CAPACITY_EXCEEDED, true);
    *out_handle = db;
    if (out_writable != NULL) *out_writable = oc.h->writable ? 1 : 0;
    if (out_dur_degraded != NULL) *out_dur_degraded = oc.h->dur_degraded ? 1 : 0;
    return ADM_OK;
}

int32_t adm_db_open(AdmShell *shell, const char *db_name, int32_t require_writable,
                    AdmDbHandle **out_handle, int32_t *out_writable, int32_t *out_dur_degraded) {
    return adm_db_open_impl(shell, db_name, require_writable, NULL, NULL, 0, 0,
                            out_handle, out_writable, out_dur_degraded);
}

int32_t adm_db_open_with_opts(AdmShell *shell, const char *db_name, const AdmOpenOpts *opts,
                              AdmDbHandle **out_handle, int32_t *out_writable, int32_t *out_dur_degraded) {
    int32_t req_w = (opts != NULL) ? opts->require_writable : 0;
    return adm_db_open_impl(shell, db_name, req_w, NULL, opts, 0, 0,
                            out_handle, out_writable, out_dur_degraded);
}

int32_t adm_db_open_with_opts2(AdmShell *shell, const char *db_name, const AdmOpenOptsV2 *opts,
                               AdmDbHandle **out_handle, int32_t *out_writable, int32_t *out_dur_degraded) {
    if (opts == NULL || opts->struct_size != (uint32_t)sizeof(AdmOpenOptsV2) ||
        opts->abi_version != ADM_OPEN_OPTS_V2_VERSION) {
        return ADM_ERR_BAD_ARG;
    }
    if (opts->open_verify < 0 || opts->open_verify > 2 ||
        opts->seg_format_override < 0 || opts->seg_format_override > 2) {
        return ADM_ERR_BAD_ARG;
    }
    AdmOpenOpts v1;
    v1.require_writable = opts->require_writable;
    v1.mmap_override = opts->mmap_override;
    v1.open_defs_mv = opts->open_defs_mv;
    v1.open_defs_mv_len = opts->open_defs_mv_len;
    return adm_db_open_impl(shell, db_name, opts->require_writable, NULL, &v1,
                            opts->open_verify, opts->seg_format_override,
                            out_handle, out_writable, out_dur_degraded);
}

int32_t adm_db_open_sealed(AdmShell *shell, const char *db_name, int32_t require_writable,
                           const AdmSealKeyConfig *seal_cfg, AdmDbHandle **out_handle,
                           int32_t *out_writable, int32_t *out_dur_degraded) {
    if (seal_cfg == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    return adm_db_open_impl(shell, db_name, require_writable, seal_cfg, NULL, 0, 0,
                            out_handle, out_writable, out_dur_degraded);
}

int32_t adm_db_manifest_generation(AdmDbHandle *h, uint64_t *out_gen) {
    if (h == NULL || h->shell == NULL || out_gen == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    if (!shell_check_direct_owner(h->shell)) {
        return ADM_ERR_LOCKED;
    }
    pthread_mutex_lock(&h->op_mu);
    int32_t st = db_check_live(h);
    if (st == ADM_OK) {
        *out_gen = h->manifest_gen;
    }
    pthread_mutex_unlock(&h->op_mu);
    return st;
}

/* --------------------------------------------------------------------------
 * Raw ADMQ/ADMR execution & non-wedging response read (H1 / H3 / Sol H4)
 * -------------------------------------------------------------------------- */

static int32_t deliver_pump_resp(AdmDbHandle *h, const uint8_t *src, size_t src_len,
                                 uint8_t *resp_buf, size_t resp_cap, size_t *out_resp_len);

/* Deliver a canonical 21-byte ADMR error reply (e.g. 914 STATUS-CORRUPT or 110 EngAdmitStorageFull) via
 * deliver_pump_resp so undersized buffers stash the reply in pending_pump_resp for adm_db_read_response. */
static int32_t deliver_admr_status_locked(AdmDbHandle *h, uint32_t status, uint8_t *resp_buf,
                                          size_t resp_cap, size_t *out_resp_len) {
    uint8_t msg[21];
    memcpy(msg, "ADMR", 4u);
    adm_put_le32(msg + 4u, 1u);
    adm_put_le32(msg + 8u, 21u);
    adm_put_le32(msg + 12u, status);
    msg[16] = 0u;
    adm_put_le32(msg + 17u, adm_crc32c(msg, 17u));
    return deliver_pump_resp(h, msg, 21u, resp_buf, resp_cap, out_resp_len);
}

static int32_t db_read_response_locked(AdmDbHandle *h, uint8_t *resp_buf, size_t resp_cap,
                                       size_t *out_resp_len) {
    AdmShell *sh = h->shell;
    if (atomic_load_explicit(&h->state, memory_order_acquire) != (int32_t)ADM_DB_LIVE) return ADM_ERR_POISONED;
    if (!sh->thread_started || h->engine_handle < 1) return ADM_ERR_UNSUPPORTED_PLATFORM;
    if (h->pending_pump_resp != NULL) {
        *out_resp_len = h->pending_pump_len;
        if (h->pending_pump_len > resp_cap) return ADM_ERR_CAPACITY_EXCEEDED;
        if (resp_buf == NULL && h->pending_pump_len > 0u) return ADM_ERR_BAD_ARG;
        if (h->pending_pump_len > 0u) memcpy(resp_buf, h->pending_pump_resp, h->pending_pump_len);
        clear_pending_pump_resp(h);
        return ADM_OK;
    }
    size_t eff_cap = (resp_cap > ADM_ADMR_MAX_BYTES) ? ADM_ADMR_MAX_BYTES : resp_cap;
    int64_t got = 0;
    int32_t st = shell_call_cmd(sh, ADM_CMD_READ, h->engine_handle, resp_buf, (int64_t)eff_cap, false, &got);
    if (st != ADM_OK) return st;
    if (got <= -(int64_t)ADM_ADMP_MIN_BYTES) {
        uint64_t need = (uint64_t)(-(got + 1)) + 1u;
        *out_resp_len = (need > ADM_ADMR_MAX_BYTES) ? 0u : (size_t)need;
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    if (got < 0) return map_abi_error(got);
    if (got < 16 || got > (int64_t)eff_cap) return ADM_ERR_BAD_RECORD;
    *out_resp_len = (size_t)got;
    return ADM_OK;
}

int32_t adm_db_read_response(AdmDbHandle *h, uint8_t *resp_buf, size_t resp_cap, size_t *out_resp_len) {
    if (h == NULL || h->shell == NULL || out_resp_len == NULL || (resp_buf == NULL && resp_cap > 0u)) return ADM_ERR_BAD_ARG;
    *out_resp_len = 0u;
    if (!shell_check_direct_owner(h->shell)) return ADM_ERR_LOCKED;
    pthread_mutex_lock(&h->op_mu);
    int32_t st = db_read_response_locked(h, resp_buf, resp_cap, out_resp_len);
    pthread_mutex_unlock(&h->op_mu);
    return st;
}

static bool adm_admq_v1_valid(const uint8_t *buf, size_t len, uint32_t *out_op) {
    if (buf == NULL || len < ADM_ADMP_MIN_BYTES || len > ADM_ADMQ_MAX_BYTES) { if (out_op != NULL) *out_op = 0u; return false; }
    int32_t m = adm_hc_admq_policy(0, buf, (uint32_t)len, adm_crc32c(buf, len - 4u), out_op);
    return m >= 0 && (m & 8) != 0;
}

static uint64_t abi_short_buf_need(int64_t rc) { return (uint64_t)(-(rc + 1)) + 1u - (uint64_t)ADM_ABI_SHORT_BUF_BIAS; }

static inline void db_maybe_promote_lazy_readahead(AdmDbHandle *h, bool immediate) {
    if (h == NULL || h->lazy_adapt_base == NULL || (!immediate && ++h->lazy_adapt_reads < 2u)) return;
#if defined(MADV_NORMAL)
    (void)madvise(h->lazy_adapt_base, h->lazy_adapt_len, MADV_NORMAL);
#endif
    h->lazy_adapt_base = NULL; h->lazy_adapt_len = 0u;
}

int32_t adm_db_exec_raw(AdmDbHandle *h, const uint8_t *req_buf, size_t req_len, uint8_t *resp_buf,
                        size_t resp_cap, size_t *out_resp_len) {
    if (h == NULL || h->shell == NULL || req_buf == NULL || req_len < ADM_ADMP_MIN_BYTES ||
        req_len > ADM_ADMQ_MAX_BYTES || out_resp_len == NULL || (resp_buf == NULL && resp_cap > 0u)) return ADM_ERR_BAD_ARG;
    *out_resp_len = 0u;
    if (!shell_check_direct_owner(h->shell)) return ADM_ERR_LOCKED;
    AdmShell *sh = h->shell;
    uint32_t req_op = 0u;
    int32_t pol = adm_hc_admq_policy(sh->cached_profile_level, req_buf, (uint32_t)req_len, adm_crc32c(req_buf, req_len - 4u), &req_op);
    if (pol < 0 || (pol & 1) != 0) return ADM_ERR_BAD_ARG;

    pthread_mutex_lock(&h->op_mu);
    int32_t st = db_check_live(h);
    if (st == ADM_OK && (pol & 2) != 0 && db_has_host_mapped_vec_locked(h)) st = ADM_ERR_BAD_ARG;
    if (st != ADM_OK) { pthread_mutex_unlock(&h->op_mu); return st; }
    if (req_op == 19u) db_maybe_promote_lazy_readahead(h, true);
    else if (req_op == 18u || req_op == 20u) db_maybe_promote_lazy_readahead(h, false);
    if (h->open_end_deferred && (pol & 4) != 0) {
        bool wrote_admr = false;
        st = db_ensure_materialized_admr_locked(h, resp_buf, resp_cap, out_resp_len, &wrote_admr);
        if (st != ADM_OK || wrote_admr) { pthread_mutex_unlock(&h->op_mu); return st; }
    }

    if (sh->use_r1_direct) {
        clear_pending_pump_resp(h);
        size_t eff_cap = (resp_cap > ADM_ADMR_MAX_BYTES) ? ADM_ADMR_MAX_BYTES : resp_cap;
        int64_t got = 0;
        st = shell_call_r1(sh, ADM_CMD_EXEC_READ, h->engine_handle, (void *)(uintptr_t)req_buf, (int64_t)req_len,
                           resp_buf, (int64_t)eff_cap, false, &got);
        pthread_mutex_unlock(&h->op_mu);
        if (st != ADM_OK) return st;
        if (got < -ADM_ABI_SHORT_BUF_BIAS) {
            uint64_t need = abi_short_buf_need(got);
            *out_resp_len = (need > ADM_ADMR_MAX_BYTES) ? 0u : (size_t)need;
            return ADM_ERR_CAPACITY_EXCEEDED;
        }
        if (got < 0) return map_abi_error(got);
        if (got < 16 || got > (int64_t)eff_cap) return ADM_ERR_BAD_RECORD;
        *out_resp_len = (size_t)got;
        return ADM_OK;
    }

    int64_t rlen = 0;
    st = shell_call_cmd(sh, ADM_CMD_EXEC, h->engine_handle, (void *)(uintptr_t)req_buf, (int64_t)req_len, false, &rlen);
    if (st == ADM_OK) {
        if (rlen < 0) st = map_abi_error(rlen);
        else if (rlen < 16 || rlen > (int64_t)ADM_ADMR_MAX_BYTES) st = ADM_ERR_BAD_RECORD;
        else { clear_pending_pump_resp(h); st = db_read_response_locked(h, resp_buf, resp_cap, out_resp_len); }
    }
    pthread_mutex_unlock(&h->op_mu);
    return st;
}

static int32_t send_op_scratch(AdmDbHandle *h, uint32_t op, const AdmBuf *body,
                               uint8_t **out_resp, size_t *out_len,
                               uint32_t *out_admr_status, AdmMvCur *out_cur);

/* Shared direct R1 read dispatch for adm_db_get_pk and adm_db_range_pk (inlined at -O2). */
static inline int32_t db_r1_direct_read(AdmDbHandle *h, int32_t cmd, int64_t a0, int64_t a1, int64_t a2,
                                        int64_t a3, bool immediate_promote, uint8_t *out_buf, size_t out_cap,
                                        size_t *out_len) {
    AdmShell *sh = h->shell;
    size_t eff_cap = (out_cap > ADM_ADMR_MAX_BYTES) ? ADM_ADMR_MAX_BYTES : out_cap;
    int64_t got = 0;
    if (sh->direct_caller_mode) {
        if (atomic_load_explicit(&h->state, memory_order_acquire) != (int32_t)ADM_DB_LIVE) return ADM_ERR_POISONED;
        if (h->engine_handle < 1) return ADM_ERR_UNSUPPORTED_PLATFORM;
        db_maybe_promote_lazy_readahead(h, immediate_promote);
        int32_t st = shell_exec_r1_inline(sh, cmd, h->engine_handle, NULL, 0,
                                          out_buf, (int64_t)eff_cap, a0, a1, a2, a3, &got);
        if (st != ADM_OK) return st;
    } else {
        pthread_mutex_lock(&h->op_mu);
        if (atomic_load_explicit(&h->state, memory_order_acquire) != (int32_t)ADM_DB_LIVE) {
            pthread_mutex_unlock(&h->op_mu); return ADM_ERR_POISONED;
        }
        bool fn_ok = (cmd == ADM_CMD_GET_PK) ? (sh->r1_get_pk != NULL) : (sh->r1_range_pk != NULL);
        if (!sh->thread_started || h->engine_handle < 1 || !sh->use_r1_direct || !fn_ok) {
            pthread_mutex_unlock(&h->op_mu); return ADM_ERR_UNSUPPORTED_PLATFORM;
        }
        db_maybe_promote_lazy_readahead(h, immediate_promote);
        pthread_mutex_lock(&sh->call_mu);
        if (atomic_load_explicit(&sh->r1_dead, memory_order_acquire) != 0u) {
            pthread_mutex_unlock(&sh->call_mu); pthread_mutex_unlock(&h->op_mu);
            return ADM_ERR_UNKNOWN_OUTCOME;
        }
        sh->q_op = cmd; sh->q_h = h->engine_handle;
        sh->q_arg0 = a0; sh->q_arg1 = a1; sh->q_arg2 = a2; sh->q_arg3 = a3;
        sh->q_dst = out_buf; sh->q_cap = (int64_t)eff_cap; sh->q_shutdown = false;
        shell_r1_dispatch_and_wait_locked(sh, true);
        bool trapped = (atomic_load_explicit(&sh->r1_dead, memory_order_acquire) != 0u && !sh->shutdown_requested) ||
                       sh->trapped;
        got = sh->q_rc;
        pthread_mutex_unlock(&sh->call_mu);
        pthread_mutex_unlock(&h->op_mu);
        if (trapped) { drain_all_live_dbs(sh); return ADM_ERR_UNKNOWN_OUTCOME; }
    }
    if (got < -ADM_ABI_SHORT_BUF_BIAS) {
        uint64_t need = abi_short_buf_need(got);
        *out_len = (need > ADM_ADMR_MAX_BYTES) ? 0u : (size_t)need;
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    if (got < 0) return map_abi_error(got);
    *out_len = (size_t)got;
    return ADM_OK;
}

/* Direct in-process point PK lookup (writes raw Mv [found, row-or-null] into out_buf[0..out_cap)). */
int32_t adm_db_get_pk(AdmDbHandle *h, int64_t tid, int64_t pk, uint8_t *out_buf, size_t out_cap,
                      size_t *out_len) {
    if (h == NULL || h->shell == NULL || out_len == NULL || (out_buf == NULL && out_cap > 0u) ||
        pk < ADM_I61_MIN || pk > ADM_I61_MAX || tid < ADM_I61_MIN || tid > ADM_I61_MAX) {
        return ADM_ERR_BAD_ARG;
    }
    *out_len = 0u;
    if (!shell_check_direct_owner(h->shell)) return ADM_ERR_LOCKED;
    return db_r1_direct_read(h, ADM_CMD_GET_PK, tid, pk, 0, 0, false, out_buf, out_cap, out_len);
}

/* Direct in-process PK range scan (writes raw Mv [rows...] into out_buf[0..out_cap)). */
int32_t adm_db_range_pk(AdmDbHandle *h, int64_t tid, int64_t lo, int64_t hi, int64_t limit,
                        uint8_t *out_buf, size_t out_cap, size_t *out_len) {
    if (h == NULL || h->shell == NULL || out_len == NULL || (out_buf == NULL && out_cap > 0u) ||
        tid < ADM_I61_MIN || tid > ADM_I61_MAX || lo < ADM_I61_MIN || lo > ADM_I61_MAX ||
        hi < ADM_I61_MIN || hi > ADM_I61_MAX || lo > hi || limit < 0 || limit > ADM_I61_MAX) {
        return ADM_ERR_BAD_ARG;
    }
    *out_len = 0u;
    if (!shell_check_direct_owner(h->shell)) return ADM_ERR_LOCKED;
    return db_r1_direct_read(h, ADM_CMD_RANGE_PK, tid, lo, hi, limit, true, out_buf, out_cap, out_len);
}

/* --------------------------------------------------------------------------
 * Durable Storage-Command Pump: write, flush, maintain checkpoint, sync step
 * -------------------------------------------------------------------------- */

static int32_t db_check_live(AdmDbHandle *h) {
    if (h == NULL || h->shell == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    AdmShell *sh = h->shell;
    if (atomic_load_explicit(&h->state, memory_order_acquire) != (int32_t)ADM_DB_LIVE) {
        return ADM_ERR_POISONED;
    }
    if (!sh->thread_started || h->engine_handle < 1) {
        return ADM_ERR_UNSUPPORTED_PLATFORM;
    }
    return ADM_OK;
}

static void clear_pending_pump_resp(AdmDbHandle *h) {
    if (h->scratch_sensitive && h->pending_pump_resp != NULL && h->pending_pump_len > 0u) {
        adm_seal_wipe_bytes(h->pending_pump_resp, h->pending_pump_len);
    }
    free(h->pending_pump_resp);
    h->pending_pump_resp = NULL;
    h->pending_pump_len = 0u;
}

/* Deliver a pump response; if resp_cap is undersized, preserve it in
 * h->pending_pump_resp so adm_db_read_response() can drain it without re-running the mutation. */
static int32_t deliver_pump_resp(AdmDbHandle *h, const uint8_t *src, size_t src_len,
                                 uint8_t *resp_buf, size_t resp_cap, size_t *out_resp_len) {
    clear_pending_pump_resp(h);
    *out_resp_len = src_len;
    if (src_len > resp_cap) {
        uint8_t *copy = (uint8_t *)malloc(src_len > 0u ? src_len : 1u);
        if (copy != NULL && src_len > 0u) {
            memcpy(copy, src, src_len);
            h->pending_pump_resp = copy;
            h->pending_pump_len = src_len;
        } else {
            free(copy);
        }
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    if (resp_buf != NULL && src_len > 0u) {
        memcpy(resp_buf, src, src_len);
    }
    return ADM_OK;
}

static int32_t db_ensure_scratch_cap(AdmDbHandle *db, size_t need) {
    if (db->scratch_cap >= need) return ADM_OK;
    if (db->scratch_sensitive) {
        uint8_t *nbuf = (uint8_t *)malloc(need);
        if (nbuf == NULL) return ADM_ERR_CAPACITY_EXCEEDED;
        if (db->scratch_buf != NULL && db->scratch_cap > 0u) {
            adm_seal_wipe_bytes(db->scratch_buf, db->scratch_cap);
        }
        free(db->scratch_buf);
        db->scratch_buf = nbuf;
    } else {
        uint8_t *nbuf = (uint8_t *)realloc(db->scratch_buf, need);
        if (nbuf == NULL) return ADM_ERR_CAPACITY_EXCEEDED;
        db->scratch_buf = nbuf;
    }
    db->scratch_cap = need;
    return ADM_OK;
}

static int32_t engine_exec_and_read_scratch(AdmDbHandle *db, const uint8_t *req, size_t req_len,
                                            uint8_t **out_buf, size_t *out_len) {
    *out_buf = NULL;
    *out_len = 0u;
    AdmShell *sh = db->shell;
    if (sh->use_r1_direct) {
        size_t want_cap = (req_len > 8192u && req_len <= ADM_ADMR_MAX_BYTES) ? req_len : 8192u;
        int32_t st = db_ensure_scratch_cap(db, want_cap);
        if (st != ADM_OK) return st;
        int64_t got = 0;
        st = shell_call_r1(sh, ADM_CMD_EXEC_READ, db->engine_handle, (void *)(uintptr_t)req,
                           (int64_t)req_len, db->scratch_buf, (int64_t)db->scratch_cap, false, &got);
        if (st != ADM_OK) return st;
        if (got < -ADM_ABI_SHORT_BUF_BIAS) {
            uint64_t need64 = abi_short_buf_need(got);
            if (need64 == 0u || need64 > ADM_ADMR_MAX_BYTES) return ADM_ERR_BAD_RECORD;
            st = db_ensure_scratch_cap(db, (size_t)need64);
            if (st != ADM_OK) return st;
            got = 0;
            st = shell_call_cmd(sh, ADM_CMD_READ, db->engine_handle, db->scratch_buf, (int64_t)need64, false, &got);
            if (st != ADM_OK) return st;
        }
        if (got < 0) return map_abi_error(got);
        if (got < 16 || (size_t)got > db->scratch_cap) return ADM_ERR_BAD_RECORD;
        *out_buf = db->scratch_buf;
        *out_len = (size_t)got;
        return ADM_OK;
    }
    int64_t rlen = 0;
    int32_t st = shell_call_cmd(sh, ADM_CMD_EXEC, db->engine_handle, (void *)(uintptr_t)req,
                                (int64_t)req_len, false, &rlen);
    if (st != ADM_OK) return st;
    if (rlen < 0) return map_abi_error(rlen);
    if (rlen < 16 || rlen > (int64_t)ADM_ADMR_MAX_BYTES) return ADM_ERR_BAD_RECORD;
    size_t ncap = ((size_t)rlen < 4096u) ? 4096u : (size_t)rlen;
    st = db_ensure_scratch_cap(db, ncap);
    if (st != ADM_OK) return st;
    int64_t got = 0;
    st = shell_call_cmd(sh, ADM_CMD_READ, db->engine_handle, db->scratch_buf, rlen, false, &got);
    if (st != ADM_OK) return st;
    if (got < 0) return map_abi_error(got);
    if (got < 16 || got > rlen) return ADM_ERR_BAD_RECORD;
    *out_buf = db->scratch_buf;
    *out_len = (size_t)got;
    return ADM_OK;
}

static void invoke_dur_lost_cb(AdmDbHandle *h, uint64_t from_lsn, uint64_t to_lsn) {
    if (h == NULL || h->shell == NULL || from_lsn > to_lsn) {
        return;
    }
    AdmShell *sh = h->shell;
    AdmDurabilityLostFn cb = NULL;
    void *ctx = NULL;
    pthread_mutex_lock(&sh->adm_mu);
    cb = h->dur_lost_cb;
    ctx = h->dur_lost_ctx;
    if (cb != NULL) {
        h->dur_cb_inflight++;
        h->dur_cb_tid = pthread_self();
    }
    pthread_mutex_unlock(&sh->adm_mu);
    if (cb != NULL) {
        cb(ctx, from_lsn, to_lsn);
        pthread_mutex_lock(&sh->adm_mu);
        if (h->dur_cb_inflight > 0u) {
            h->dur_cb_inflight--;
        }
        if (h->dur_cb_inflight == 0u) {
            pthread_cond_broadcast(&sh->adm_cv);
        }
        pthread_mutex_unlock(&sh->adm_mu);
    }
}

static void notify_persist_failed(AdmDbHandle *h) {
    if (h == NULL || h->shell == NULL || h->engine_handle < 1) {
        return;
    }
    AdmBuf body, msg;
    abuf_init(&body, 16u);
    abuf_init(&msg, 48u);
    mv_put_null(&body);
    if (build_admq(&msg, ADM_OP_PERSIST_FAILED, &body)) {
        uint8_t *tmp = NULL;
        size_t tlen = 0u;
        (void)engine_exec_and_read_scratch(h, msg.data, msg.len, &tmp, &tlen);
    }
    abuf_free(&msg);
    abuf_free(&body);
}

static int32_t send_op_scratch(AdmDbHandle *h, uint32_t op, const AdmBuf *body,
                               uint8_t **out_resp, size_t *out_len, uint32_t *out_status,
                               AdmMvCur *out_cur) {
    if (body == NULL || body->oom || (body->len > 0u && body->data == NULL) ||
        body->len > body->cap || body->len > ADM_ADMQ_MAX_BYTES - 20u) return ADM_ERR_CAPACITY_EXCEEDED;
    uint8_t stack_buf[256];
    const uint8_t *send_p = NULL;
    size_t send_n = 0u;
    AdmBuf msg;
    bool use_heap = (body->len > sizeof(stack_buf) - 20u);
    if (!use_heap) {
        size_t total = 16u + body->len + 4u;
        admq_write_hdr(stack_buf, (uint32_t)total, op);
        if (body->len > 0u) memcpy(stack_buf + 16u, body->data, body->len);
        adm_put_le32(stack_buf + 16u + body->len, adm_crc32c(stack_buf, 16u + body->len));
        send_p = stack_buf; send_n = total;
    } else {
        abuf_init(&msg, body->len + 20u);
        if (!build_admq(&msg, op, body)) { abuf_free(&msg); return ADM_ERR_CAPACITY_EXCEEDED; }
        send_p = msg.data; send_n = msg.len;
    }
    uint8_t *resp = NULL; size_t rlen = 0u;
    int32_t st = engine_exec_and_read_scratch(h, send_p, send_n, &resp, &rlen);
    if (use_heap) abuf_free(&msg);
    if (st != ADM_OK) return st;
    uint32_t admr_st = 999u;
    if (!parse_admr_header(resp, rlen, &admr_st, out_cur)) return ADM_ERR_BAD_RECORD;
    *out_resp = resp; *out_len = rlen; *out_status = admr_st;
    return ADM_OK;
}

static int32_t pump_seal_frame_alloc(AdmDbHandle *h, int64_t lsn, const uint8_t *frame_p, size_t frame_n,
                                     uint8_t **out_buf, size_t *out_len) {
    if (frame_n < 24u) return ADM_ERR_BAD_RECORD;
    uint32_t plen = adm_get_le32(frame_p), op = adm_get_le32(frame_p + 4u);
    uint64_t flsn = adm_get_le64(frame_p + 8u);
    if ((size_t)plen + 24u != frame_n || flsn != (uint64_t)lsn) return ADM_ERR_BAD_RECORD;
    size_t req_len = 52u + (size_t)plen, out_cap = (size_t)plen + 64u;
    uint8_t *req = (uint8_t *)malloc(req_len), *dst = (uint8_t *)malloc(out_cap);
    if (req == NULL || dst == NULL) { free(req); free(dst); return ADM_ERR_CAPACITY_EXCEEDED; }
    adm_put_le64(req, h->active_log_seq);
    memcpy(req + 8u, h->active_log_salt, ADM_SEAL_SALT_BYTES);
    adm_put_le64(req + 32u, h->active_log_offset);
    adm_put_le64(req + 40u, flsn);
    adm_put_le32(req + 48u, op);
    if (plen > 0u) memcpy(req + 52u, frame_p + 20u, plen);
    int64_t sfrc = 0;
    int32_t st = seal_call_buf(h->shell, 6, h->seal_kr, 0, 0, req, (int64_t)req_len, dst, (int64_t)out_cap, &sfrc);
    adm_seal_wipe_bytes(req, req_len); free(req);
    if (st != ADM_OK) { free(dst); return st; }
    *out_buf = dst; *out_len = (size_t)sfrc;
    return ADM_OK;
}

static int32_t pump_append_and_flush_lsn(AdmDbHandle *h, int64_t lsn, const uint8_t *frame_p,
                                         size_t frame_n, bool flush_before_publish,
                                         bool explicit_flush, uint8_t **out_pub_resp,
                                         size_t *out_pub_len) {
    if (lsn < 1 || frame_p == NULL || frame_n == 0u) return ADM_ERR_BAD_RECORD;
    const uint8_t *write_ptr = frame_p;
    size_t write_len = frame_n;
    uint8_t *sealed_frame = NULL;
    int32_t st = h->sealed ? pump_seal_frame_alloc(h, lsn, frame_p, frame_n, &sealed_frame, &write_len) : ADM_OK;
    if (st == ADM_OK && sealed_frame != NULL) write_ptr = sealed_frame;
    if (st == ADM_OK) {
        st = (int32_t)adm_store_handle_append_log(&h->store_h, h->active_log_seq, (uint64_t)lsn, write_ptr, write_len);
    }
    free(sealed_frame);
    if (st != ADM_OK) {
        notify_persist_failed(h);
        if (h->dur_mode != (int32_t)ADM_DUR_MODE_NONE && h->flushed_lsn < h->appended_lsn) {
            invoke_dur_lost_cb(h, h->flushed_lsn + 1u, h->appended_lsn);
        }
        return st;
    }
    if (h->sealed) h->active_log_offset += (uint64_t)write_len;
    if ((uint64_t)lsn > h->appended_lsn) h->appended_lsn = (uint64_t)lsn;

    uint8_t body_arr[16] = { 7u, 1u, 0u, 0u, 0u, 3u };
    adm_put_le64(body_arr + 6u, (uint64_t)lsn);
    AdmBuf body = { body_arr, 14u, sizeof(body_arr), false, false };
    uint8_t *pub_resp = NULL; size_t pub_len = 0u; uint32_t admr_st = 999u; AdmMvCur cur;
    st = send_op_scratch(h, ADM_OP_PERSISTED, &body, &pub_resp, &pub_len, &admr_st, &cur);
    if (st != ADM_OK) return st;
    if (admr_st != ADM_ADMR_STATUS_OK) {
        if (out_pub_resp != NULL && out_pub_len != NULL) { *out_pub_resp = pub_resp; *out_pub_len = pub_len; return ADM_OK; }
        return map_admr_status(admr_st);
    }

    if (h->dur_mode != (int32_t)ADM_DUR_MODE_NONE &&
        (h->dur_mode == (int32_t)ADM_DUR_MODE_FULL || flush_before_publish || explicit_flush)) {
        uint64_t prev_fl = h->flushed_lsn, new_fl = prev_fl;
        if (adm_store_handle_flush_log(&h->store_h, h->active_log_seq, &new_fl) != ADM_OK) {
            notify_persist_failed(h);
            if (prev_fl < h->appended_lsn) invoke_dur_lost_cb(h, prev_fl + 1u, h->appended_lsn);
            return ADM_ERR_DURABILITY_LOST;
        }
        uint64_t tgt_fl = ((uint64_t)lsn > new_fl) ? (uint64_t)lsn : new_fl;
        st = send_op_scratch(h, ADM_OP_FLUSHED, &body, &pub_resp, &pub_len, &admr_st, &cur);
        if (st != ADM_OK) return st;
        if (admr_st != ADM_ADMR_STATUS_OK) {
            if (out_pub_resp != NULL && out_pub_len != NULL) { *out_pub_resp = pub_resp; *out_pub_len = pub_len; return ADM_OK; }
            return map_admr_status(admr_st);
        }
        if (tgt_fl > h->flushed_lsn) h->flushed_lsn = tgt_fl;
    }
    if (out_pub_resp != NULL) *out_pub_resp = pub_resp;
    if (out_pub_len != NULL) *out_pub_len = pub_len;
    return ADM_OK;
}

static int32_t db_flush_locked(AdmDbHandle *h, uint64_t *out_flushed_lsn);
static bool rotate_err_is_fatal(int32_t rot_st);

/* True iff the active WAL file is at or past the 8 MiB rotation threshold (avoids rotating on small-WAL
 * storage-reserve status 109 refusals). */
static bool active_log_needs_rotation(AdmDbHandle *h) {
    if (h == NULL || !h->store_h.writable) return false;
    if (h->sealed && h->active_log_offset >= (uint64_t)8u * 1024u * 1024u) return true;
    uint64_t lsz = 0u;
    if (adm_store_handle_file_size(&h->store_h, h->active_log_name, &lsz) == ADM_OK &&
        lsz >= (uint64_t)8u * 1024u * 1024u) {
        return true;
    }
    return false;
}

/* Send OP-MANIFEST-FAILED(gen) best-effort via scratch buffer (caller holds h->op_mu). */
static void db_send_manifest_failed_locked(AdmDbHandle *h, AdmBuf *body, int64_t gen) {
    uint8_t *rresp = NULL;
    size_t rrlen = 0u;
    uint32_t admr_st = 999u;
    AdmMvCur cur;
    body->len = 0u;
    body->oom = false;
    mv_put_list(body, 1u);
    mv_put_int(body, gen);
    (void)send_op_scratch(h, ADM_OP_MANIFEST_FAILED, body, &rresp, &rrlen, &admr_st, &cur);
}

/* Delete obsolete files returned by OP-MANIFEST-PUBLISHED ([obsolete_files_list]) and report action 5 credit. */
static void db_drain_pub_obsolete_locked(AdmDbHandle *h, AdmBuf *body, AdmMvCur *cur, bool retry_prev) {
    uint32_t outer_cnt = 0u, obs_cnt = 0u;
    uint64_t deleted_bytes = 0u;
    if (!mv_rd_list(cur, &outer_cnt) || outer_cnt != 1u || !mv_rd_list(cur, &obs_cnt)) return;
    if (obs_cnt == 0u && (!retry_prev || (h->retry_obs.cnt == 0u && !h->has_more_obsolete))) return;
    bool any_del_failed = false;
    if (retry_prev) db_retry_pending_obsolete(h, &deleted_bytes, &any_del_failed);
    for (uint32_t i = 0u; i < obs_cnt; i++) {
        const uint8_t *op = NULL;
        size_t on = 0u;
        if (!mv_rd_span(cur, 5u, &op, &on) || on >= 64u) break;
        if (on == 0u) continue;
        char obs_name[64];
        memcpy(obs_name, op, on);
        obs_name[on] = '\0';
        db_delete_or_retry_obsolete(h, obs_name, on, &deleted_bytes, &any_del_failed);
    }
    if (obs_cnt > 0u || h->has_more_obsolete || deleted_bytes > 0u || (retry_prev && h->retry_obs.cnt > 0u)) {
        bool still_more = any_del_failed || (h->retry_obs.cnt > 0u);
        h->has_more_obsolete = still_more;
        body->len = 0u;
        body->oom = false;
        mv_put_list(body, 3u);
        mv_put_int(body, 5);
        mv_put_int(body, (int64_t)deleted_bytes);
        mv_put_bool(body, still_more);
        uint8_t *rresp = NULL;
        size_t rrlen = 0u;
        uint32_t admr_st = 999u;
        AdmMvCur c2;
        (void)send_op_scratch(h, ADM_OP_MAINTAIN, body, &rresp, &rrlen, &admr_st, &c2);
    }
}

/* Materialize a deferred handle for ADMR-returning callers, delivering exact engine ADMR status 914 or 110
 * via deliver_pump_resp (stashing in pending_pump_resp when resp_cap < 21 for adm_db_read_response). */
static int32_t db_ensure_materialized_admr_locked(AdmDbHandle *h, uint8_t *resp_buf, size_t resp_cap,
                                                  size_t *out_resp_len, bool *out_wrote_admr) {
    *out_wrote_admr = false;
    uint32_t mat_admr_st = 0u;
    int32_t st = db_ensure_writable_materialized_locked(h, &mat_admr_st);
    if (st != ADM_OK && (mat_admr_st == ADM_ADMR_STATUS_CORRUPT || mat_admr_st == ADM_ADMR_STATUS_STORAGE_FULL)) {
        *out_wrote_admr = true;
        return deliver_admr_status_locked(h, mat_admr_st, resp_buf, resp_cap, out_resp_len);
    }
    return st;
}

/* Materialize a deferred clean writable open-end atomically before the very first mutation on h.
 * Caller MUST hold h->op_mu. Refreshes live statvfs free-space and checks engine OP-OPEN-END (quarantine 914
 * and storage reserve 110) BEFORE invoking prepare_mutation so rejected handles execute zero disk I/O. */
static int32_t db_ensure_writable_materialized_locked(AdmDbHandle *h, uint32_t *out_admr_st) {
    if (out_admr_st != NULL) *out_admr_st = 0u;
    if (h == NULL || !h->open_end_deferred) return ADM_OK;
    int32_t st = db_check_live(h);
    if (st != ADM_OK) return st;
    uint8_t nsalt[8];
    st = adm_shell_random_bytes(nsalt, sizeof(nsalt));
    if (st != ADM_OK) return st;
    uint64_t live_free_b = adm_store_handle_free_space(&h->store_h);
    if (live_free_b > ADM_U60_MAX) live_free_b = ADM_U60_MAX;
    AdmBuf body, msg;
    abuf_init(&body, 64u);
    mv_put_list(&body, 3u);
    mv_put_int(&body, (int64_t)h->def_next_log_seq);
    mv_put_bytes(&body, nsalt, sizeof(nsalt));
    mv_put_int(&body, (int64_t)live_free_b);
    abuf_init(&msg, body.len + 32u);
    if (!build_admq(&msg, ADM_OP_OPEN_END, &body)) {
        abuf_free(&msg);
        abuf_free(&body);
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    uint8_t *resp = NULL;
    size_t rlen = 0u;
    st = engine_exec_and_read_alloc(h->shell, h->engine_handle, msg.data, msg.len, &resp, &rlen);
    abuf_free(&msg);
    if (st != ADM_OK) { abuf_free(&body); return st; }
    uint32_t open_admr_st = 999u;
    AdmMvCur cur;
    if (!parse_admr_header(resp, rlen, &open_admr_st, &cur)) {
        free(resp);
        abuf_free(&body);
        return ADM_ERR_BAD_RECORD;
    }
    if (open_admr_st != ADM_ADMR_STATUS_OK) {
        if (out_admr_st != NULL) *out_admr_st = open_admr_st;
        free(resp);
        abuf_free(&body);
        return map_admr_status(open_admr_st);
    }

    uint32_t cnt = 0u;
    bool eng_w = false, eng_deg = false, need_fence = false;
    int64_t tslot = -1;
    const uint8_t *mb = NULL, *lname = NULL, *lhdr = NULL;
    size_t mb_n = 0u, lname_n = 0u, lhdr_n = 0u;
    if (!mv_rd_list(&cur, &cnt) || cnt != 8u ||
        !mv_rd_bool(&cur, &eng_w) || !mv_rd_bool(&cur, &eng_deg) || !mv_rd_int(&cur, &tslot) ||
        !mv_rd_span(&cur, 6u, &mb, &mb_n) || !mv_rd_span(&cur, 5u, &lname, &lname_n) ||
        !mv_rd_span(&cur, 6u, &lhdr, &lhdr_n) || lname_n == 0u || lname_n >= 64u ||
        !mv_skip_depth(&cur, 0) || !mv_rd_bool(&cur, &need_fence) ||
        !eng_w || eng_deg || need_fence || (tslot != 0 && tslot != 1) || mb_n != ADM_ADMN_SLOT_BYTES) {
        AdmSlotHeader fhdr;
        bool has_fgen = (eng_w && mb != NULL && mb_n == ADM_ADMN_SLOT_BYTES &&
                         adm_admn_slot_header(mb, mb_n, &fhdr) == ADM_OK);
        free(resp);
        if (has_fgen) db_send_manifest_failed_locked(h, &body, (int64_t)fhdr.generation);
        abuf_free(&body);
        h->open_end_deferred = false;
        atomic_store_explicit(&h->state, (int32_t)ADM_DB_POISONED, memory_order_release);
        return eng_deg ? ADM_ERR_DURABILITY_DEGRADED : ADM_ERR_BAD_RECORD;
    }
    char lstr[64];
    memcpy(lstr, lname, lname_n);
    lstr[lname_n] = '\0';
    AdmSlotHeader shdr;
    if (!adm_engine_file_name_valid(lstr) || strncmp(lstr, "log-", 4u) != 0 ||
        parse_log_seq_from_name(lstr) == 0u || adm_admn_slot_header(mb, mb_n, &shdr) != ADM_OK) {
        free(resp);
        abuf_free(&body);
        h->open_end_deferred = false;
        atomic_store_explicit(&h->state, (int32_t)ADM_DB_POISONED, memory_order_release);
        return ADM_ERR_BAD_RECORD;
    }

    bool do_flush = (h->dur_mode != (int32_t)ADM_DUR_MODE_NONE);
    st = (int32_t)adm_store_handle_prepare_mutation(&h->store_h);
    if (st == ADM_OK) st = (int32_t)adm_store_handle_write_file(&h->store_h, lstr, 0u, lhdr, lhdr_n, true);
    if (st == ADM_OK && do_flush) st = (int32_t)adm_store_handle_flush_file(&h->store_h, lstr);
    if (st == ADM_OK) st = (int32_t)adm_store_handle_write_manifest_slot(&h->store_h, (int)tslot, mb, mb_n);
    free(resp);

    uint8_t *rresp = NULL;
    size_t rrlen = 0u;
    uint32_t admr_st = 999u;
    if (st != ADM_OK) {
        db_send_manifest_failed_locked(h, &body, (int64_t)shdr.generation);
        abuf_free(&body);
        h->open_end_deferred = false;
        atomic_store_explicit(&h->state, (int32_t)ADM_DB_POISONED, memory_order_release);
        return st;
    }

    body.len = 0u;
    body.oom = false;
    mv_put_list(&body, 1u);
    mv_put_int(&body, (int64_t)shdr.generation);
    st = send_op_scratch(h, ADM_OP_MANIFEST_PUBLISHED, &body, &rresp, &rrlen, &admr_st, &cur);
    if (st != ADM_OK || admr_st != ADM_ADMR_STATUS_OK) {
        abuf_free(&body);
        h->open_end_deferred = false;
        atomic_store_explicit(&h->state, (int32_t)ADM_DB_POISONED, memory_order_release);
        return (st != ADM_OK) ? st : map_admr_status(admr_st);
    }

    h->manifest_gen = shdr.generation;
    h->active_log_seq = parse_log_seq_from_name(lstr);
    if (h->next_log_seq <= h->active_log_seq) h->next_log_seq = h->active_log_seq + 1u;
    snprintf(h->active_log_name, sizeof(h->active_log_name), "%s", lstr);
    adm_store_handle_set_active_log(&h->store_h, h->active_log_seq);
    h->open_end_deferred = false;
    db_drain_pub_obsolete_locked(h, &body, &cur, false);
    abuf_free(&body);
    return ADM_OK;
}

static int32_t rotate_write_log_and_manifest_locked(AdmDbHandle *h, uint64_t next_seq, const char *lstr,
                                                    const uint8_t *lhdr_copy, size_t lhdr_n,
                                                    const uint8_t *mb_copy, int tslot) {
    bool do_flush = (h->dur_mode != (int32_t)ADM_DUR_MODE_NONE);
    if (!h->sealed) {
        int32_t st = (int32_t)adm_store_handle_write_file(&h->store_h, lstr, 0u, lhdr_copy, lhdr_n, true);
        if (st == ADM_OK && do_flush) st = (int32_t)adm_store_handle_flush_file(&h->store_h, lstr);
        if (st == ADM_OK) st = (int32_t)adm_store_handle_write_manifest_slot(&h->store_h, tslot, mb_copy, ADM_ADMN_SLOT_BYTES);
        return st;
    }
    uint64_t new_first_lsn = (lhdr_n >= ADM_ADML_HEADER_BYTES) ? adm_get_le64(lhdr_copy + 24u) : 1u;
    uint8_t new_lsalt[ADM_SEAL_SALT_BYTES], sealed_lhdr[ADM_ADME_LOG_HEADER_BYTES];
    int32_t st = seal_random_nonzero_salt(new_lsalt);
    if (st == ADM_OK) {
        int64_t lhrc = 0;
        st = seal_call_buf(h->shell, 4, h->seal_kr, (int64_t)next_seq, (int64_t)new_first_lsn,
                           new_lsalt, (int64_t)sizeof(new_lsalt), sealed_lhdr, sizeof(sealed_lhdr), &lhrc);
        if (st == ADM_OK && lhrc != (int64_t)ADM_ADME_LOG_HEADER_BYTES) st = ADM_ERR_CORRUPT;
    }
    if (st == ADM_OK) {
        uint64_t seqs[ADM_MAX_LOGS];
        uint8_t salts[ADM_MAX_LOGS][ADM_SEAL_SALT_BYTES];
        uint32_t scnt = 0u;
        st = seal_build_manifest_salts_from_mb(h, mb_copy, next_seq, new_lsalt, seqs, salts, &scnt);
        if (st == ADM_OK) {
            uint8_t *sealed_mb = NULL;
            st = seal_manifest_alloc(h->shell, h->seal_kr, mb_copy, seqs, &salts[0][0], scnt, &sealed_mb);
            if (st == ADM_OK) {
                st = (int32_t)adm_store_handle_write_file(&h->store_h, lstr, 0u, sealed_lhdr, sizeof(sealed_lhdr), true);
                if (st == ADM_OK && do_flush) st = (int32_t)adm_store_handle_flush_file(&h->store_h, lstr);
                if (st == ADM_OK) st = (int32_t)adm_store_handle_write_manifest_slot(&h->store_h, tslot, sealed_mb, ADM_ADMN_SLOT_BYTES);
                free(sealed_mb);
            }
        }
        if (st == ADM_OK) seal_commit_manifest_salts(h, seqs, &salts[0][0], scnt, next_seq, new_first_lsn, new_lsalt);
        adm_seal_wipe_bytes(salts, sizeof(salts));
    }
    adm_seal_wipe_bytes(new_lsalt, sizeof(new_lsalt));
    return st;
}

/* Rotate the active WAL log via OP-MAINTAIN action 2 (rotate-start), pre-flushing unflushed NORMAL-mode WAL
 * frames, pre-allocating copy buffers before dispatch, writing/flushing the new log header (unsealed or ADME v1
 * sealed), publishing the updated manifest slot, and deleting returned obsolete files. Caller MUST hold h->op_mu. */
static int32_t pump_rotate_log_locked(AdmDbHandle *h) {
    if (h == NULL || h->shell == NULL || !h->store_h.writable) return ADM_ERR_DURABILITY_UNAVAILABLE;
    /* Pre-flush pending WAL frames in full/normal modes so eng-rotate-start never rejects on pub-unflushed. */
    if (h->dur_mode != (int32_t)ADM_DUR_MODE_NONE && h->appended_lsn > h->flushed_lsn) {
        int32_t fst = db_flush_locked(h, NULL);
        if (fst != ADM_OK) return fst;
    }
    uint64_t next_seq = (h->next_log_seq > h->active_log_seq) ? h->next_log_seq : (h->active_log_seq + 1u);
    h->next_log_seq = next_seq + 1u;
    uint8_t nsalt8[8];
    int32_t st = adm_shell_random_bytes(nsalt8, sizeof(nsalt8));
    if (st != ADM_OK) return st;
    /* Pre-allocate manifest/header copy buffers AND >= 72 KiB scratch response buffer BEFORE dispatching
     * rotate-start so OOM cannot strand PubRotate or ResponsePending; wipe old scratch buffer on sealed handles! */
    st = db_ensure_scratch_cap(h, 73728u);
    if (st != ADM_OK) return st;
    uint8_t *lhdr_copy = (uint8_t *)malloc(256u);
    uint8_t *mb_copy = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    if (lhdr_copy == NULL || mb_copy == NULL) {
        free(lhdr_copy);
        free(mb_copy);
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    AdmBuf body;
    abuf_init(&body, 128u);
    mv_put_list(&body, 3u);
    mv_put_int(&body, 2); /* action 2 = rotate-start */
    mv_put_int(&body, (int64_t)next_seq);
    mv_put_bytes(&body, nsalt8, sizeof(nsalt8));

    uint8_t *rresp = NULL;
    size_t rlen = 0u;
    uint32_t admr_st = 999u;
    AdmMvCur cur;
    st = send_op_scratch(h, ADM_OP_MAINTAIN, &body, &rresp, &rlen, &admr_st, &cur);
    if (st != ADM_OK || admr_st != ADM_ADMR_STATUS_OK) {
        free(lhdr_copy);
        free(mb_copy);
        abuf_free(&body);
        if (st == ADM_OK) return map_admr_status(admr_st);
        if (!rotate_err_is_fatal(st)) {
            atomic_store_explicit(&h->state, (int32_t)ADM_DB_POISONED, memory_order_release);
            return ADM_ERR_POISONED;
        }
        return st;
    }

    /* Parse rotate-start response: [log_name, log_header, target_slot, manifest_gen, manifest_bytes].
     * Once rotate-start succeeded, the engine holds PubRotate; ANY subsequent failure MUST send OP-MANIFEST-FAILED! */
    uint32_t cnt = 0u;
    const uint8_t *lname_p = NULL, *lhdr_p = NULL, *mb_p = NULL;
    size_t lname_n = 0u, lhdr_n = 0u, mb_n = 0u;
    int64_t tslot = -1, mgen = (int64_t)(h->manifest_gen + 1u);
    if (!mv_rd_list(&cur, &cnt) || cnt != 5u ||
        !mv_rd_span(&cur, 5u, &lname_p, &lname_n) || lname_n == 0u || lname_n >= 64u ||
        !mv_rd_span(&cur, 6u, &lhdr_p, &lhdr_n) || lhdr_n > 256u ||
        !mv_rd_int(&cur, &tslot) || (tslot != 0 && tslot != 1) ||
        !mv_rd_int(&cur, &mgen) || mgen < 1 ||
        !mv_rd_span(&cur, 6u, &mb_p, &mb_n) || mb_n != ADM_ADMN_SLOT_BYTES) {
        free(lhdr_copy);
        free(mb_copy);
        db_send_manifest_failed_locked(h, &body, mgen);
        abuf_free(&body);
        atomic_store_explicit(&h->state, (int32_t)ADM_DB_POISONED, memory_order_release);
        return ADM_ERR_POISONED;
    }
    char lstr[64];
    memcpy(lstr, lname_p, lname_n);
    lstr[lname_n] = '\0';
    if (lhdr_n > 0u) memcpy(lhdr_copy, lhdr_p, lhdr_n);
    memcpy(mb_copy, mb_p, ADM_ADMN_SLOT_BYTES);

    st = rotate_write_log_and_manifest_locked(h, next_seq, lstr, lhdr_copy, lhdr_n, mb_copy, (int)tslot);
    adm_seal_wipe_bytes(lhdr_copy, lhdr_n);
    adm_seal_wipe_bytes(mb_copy, ADM_ADMN_SLOT_BYTES);
    free(lhdr_copy);
    free(mb_copy);
    if (st != ADM_OK) {
        db_send_manifest_failed_locked(h, &body, mgen);
        abuf_free(&body);
        if (!rotate_err_is_fatal(st)) {
            atomic_store_explicit(&h->state, (int32_t)ADM_DB_POISONED, memory_order_release);
            return ADM_ERR_POISONED;
        }
        return st;
    }

    body.len = 0u;
    body.oom = false;
    mv_put_list(&body, 1u);
    mv_put_int(&body, mgen);
    st = send_op_scratch(h, ADM_OP_MANIFEST_PUBLISHED, &body, &rresp, &rlen, &admr_st, &cur);
    if (st != ADM_OK || admr_st != ADM_ADMR_STATUS_OK) {
        abuf_free(&body);
        int32_t pst = (st != ADM_OK) ? st : map_admr_status(admr_st);
        if (!rotate_err_is_fatal(pst)) {
            atomic_store_explicit(&h->state, (int32_t)ADM_DB_POISONED, memory_order_release);
            return ADM_ERR_POISONED;
        }
        return pst;
    }
    h->manifest_gen = (uint64_t)mgen;
    h->active_log_seq = next_seq;
    snprintf(h->active_log_name, sizeof(h->active_log_name), "%s", lstr);
    adm_store_handle_set_active_log(&h->store_h, next_seq);
    db_drain_pub_obsolete_locked(h, &body, &cur, true);
    abuf_free(&body);
    return ADM_OK;
}

static bool rotate_err_is_fatal(int32_t rot_st) {
    return rot_st == ADM_ERR_IO || rot_st == ADM_ERR_PERSIST_FAILED || rot_st == ADM_ERR_POISONED ||
           rot_st == ADM_ERR_CORRUPT || rot_st == ADM_ERR_DURABILITY_LOST ||
           rot_st == ADM_ERR_DURABILITY_DEGRADED || rot_st == ADM_ERR_QUOTA_FULL ||
           rot_st == ADM_ERR_UNMAP_FAILED || rot_st == ADM_ERR_UNKNOWN_OUTCOME;
}

int32_t adm_db_write_raw(AdmDbHandle *h, const uint8_t *write_req_buf, size_t write_req_len,
                         int32_t explicit_flush, uint8_t *resp_buf, size_t resp_cap,
                         size_t *out_resp_len) {
    if (h == NULL || h->shell == NULL || write_req_buf == NULL ||
        write_req_len < ADM_ADMP_MIN_BYTES || write_req_len > ADM_ADMQ_MAX_BYTES ||
        out_resp_len == NULL || (resp_buf == NULL && resp_cap > 0u)) {
        return ADM_ERR_BAD_ARG;
    }
    *out_resp_len = 0u;
    if (!shell_check_direct_owner(h->shell)) {
        return ADM_ERR_LOCKED;
    }
    if (memcmp(write_req_buf, "ADMQ", 4u) != 0 ||
        adm_get_le32(write_req_buf + 12) != ADM_OP_WRITE) {
        return ADM_ERR_BAD_ARG;
    }

    pthread_mutex_lock(&h->op_mu);
    int32_t st = db_check_live(h);
    if (st != ADM_OK) {
        pthread_mutex_unlock(&h->op_mu);
        return st;
    }
    if (h->open_end_deferred && adm_admq_v1_valid(write_req_buf, write_req_len, NULL)) {
        bool wrote_admr = false;
        st = db_ensure_materialized_admr_locked(h, resp_buf, resp_cap, out_resp_len, &wrote_admr);
        if (st != ADM_OK || wrote_admr) {
            pthread_mutex_unlock(&h->op_mu);
            return st;
        }
    }
    clear_pending_pump_resp(h);

    uint8_t *wresp = NULL;
    size_t wlen = 0u;
    st = engine_exec_and_read_scratch(h, write_req_buf, write_req_len, &wresp, &wlen);
    if (st != ADM_OK) {
        pthread_mutex_unlock(&h->op_mu);
        return st;
    }
    uint32_t admr_st = 999u;
    AdmMvCur cur;
    if (!parse_admr_header(wresp, wlen, &admr_st, &cur)) {
        pthread_mutex_unlock(&h->op_mu);
        return ADM_ERR_BAD_RECORD;
    }
    /* When active log is at/past the 8 MiB rotation threshold and status 109 (maintenance-required) arrived,
     * preserve the original ADMR before calling pump_rotate_log_locked (which overwrites/reallocs scratch_buf!),
     * propagate fatal I/O/poison errors, retry once on rotation success, or deliver the preserved original ADMR. */
    if (admr_st == ADM_ADMR_STATUS_MAINT_REQ && active_log_needs_rotation(h)) {
        uint8_t *saved_resp = (uint8_t *)malloc(wlen);
        if (saved_resp == NULL) {
            pthread_mutex_unlock(&h->op_mu);
            return ADM_ERR_CAPACITY_EXCEEDED;
        }
        memcpy(saved_resp, wresp, wlen);
        size_t saved_len = wlen;
        int32_t rot_st = pump_rotate_log_locked(h);
        if (rot_st == ADM_OK) {
            free(saved_resp);
            st = engine_exec_and_read_scratch(h, write_req_buf, write_req_len, &wresp, &wlen);
            if (st != ADM_OK) {
                pthread_mutex_unlock(&h->op_mu);
                return st;
            }
            if (!parse_admr_header(wresp, wlen, &admr_st, &cur)) {
                pthread_mutex_unlock(&h->op_mu);
                return ADM_ERR_BAD_RECORD;
            }
        } else if (rotate_err_is_fatal(rot_st)) {
            free(saved_resp);
            pthread_mutex_unlock(&h->op_mu);
            return rot_st;
        } else {
            st = deliver_pump_resp(h, saved_resp, saved_len, resp_buf, resp_cap, out_resp_len);
            free(saved_resp);
            pthread_mutex_unlock(&h->op_mu);
            return st;
        }
    }
    if (admr_st != ADM_ADMR_STATUS_OK) {
        st = deliver_pump_resp(h, wresp, wlen, resp_buf, resp_cap, out_resp_len);
        pthread_mutex_unlock(&h->op_mu);
        return st;
    }

    /* OP-WRITE response body: [lsn, frame_bytes, flush_before_publish, tids]. */
    uint32_t cnt = 0u;
    int64_t lsn = 0;
    const uint8_t *frame_p = NULL;
    size_t frame_n = 0u;
    bool flush_before_publish = false;
    if (!mv_rd_list(&cur, &cnt) || cnt < 3u ||
        !mv_rd_int(&cur, &lsn) ||
        !mv_rd_span(&cur, 6u, &frame_p, &frame_n) ||
        !mv_rd_bool(&cur, &flush_before_publish)) {
        pthread_mutex_unlock(&h->op_mu);
        return ADM_ERR_BAD_RECORD;
    }

    /* frame_p points into h->scratch_buf, which pump_append_and_flush_lsn only reuses AFTER
     * adm_store_handle_append_log has finished reading frame_p. */
    uint8_t *pub_resp = NULL;
    size_t pub_len = 0u;
    st = pump_append_and_flush_lsn(h, lsn, frame_p, frame_n, flush_before_publish,
                                   explicit_flush != 0, &pub_resp, &pub_len);
    if (st != ADM_OK) {
        pthread_mutex_unlock(&h->op_mu);
        return st;
    }
    st = deliver_pump_resp(h, pub_resp, pub_len, resp_buf, resp_cap, out_resp_len);
    pthread_mutex_unlock(&h->op_mu);
    return st;
}

static int32_t db_flush_locked(AdmDbHandle *h, uint64_t *out_flushed_lsn) {
    int32_t st = db_check_live(h);
    if (st != ADM_OK) return st;
    if (h->dur_mode == (int32_t)ADM_DUR_MODE_NONE) { if (out_flushed_lsn != NULL) *out_flushed_lsn = 0u; return ADM_OK; }
    if (h->appended_lsn <= h->flushed_lsn) { if (out_flushed_lsn != NULL) *out_flushed_lsn = h->flushed_lsn; return ADM_OK; }
    uint64_t prev_flushed = h->flushed_lsn, new_flushed = prev_flushed;
    st = (int32_t)adm_store_handle_flush_log(&h->store_h, h->active_log_seq, &new_flushed);
    if (st != ADM_OK) {
        notify_persist_failed(h);
        if (prev_flushed < h->appended_lsn) invoke_dur_lost_cb(h, prev_flushed + 1u, h->appended_lsn);
        return ADM_ERR_DURABILITY_LOST;
    }
    uint64_t target_lsn = (new_flushed > h->appended_lsn) ? new_flushed : h->appended_lsn;
    AdmBuf body; abuf_init(&body, 32u); mv_put_list(&body, 1u); mv_put_int(&body, (int64_t)target_lsn);
    uint8_t *resp = NULL; size_t rlen = 0u; uint32_t admr_st = 999u; AdmMvCur cur;
    st = send_op_scratch(h, ADM_OP_FLUSHED, &body, &resp, &rlen, &admr_st, &cur);
    abuf_free(&body);
    if (st != ADM_OK) return st;
    if (admr_st != ADM_ADMR_STATUS_OK) return map_admr_status(admr_st);
    if (target_lsn > h->flushed_lsn) h->flushed_lsn = target_lsn;
    if (out_flushed_lsn != NULL) *out_flushed_lsn = h->flushed_lsn;
    return ADM_OK;
}

int32_t adm_db_flush(AdmDbHandle *h, uint64_t *out_flushed_lsn) {
    if (h == NULL || h->shell == NULL) return ADM_ERR_BAD_ARG;
    if (out_flushed_lsn != NULL) *out_flushed_lsn = 0u;
    if (!shell_check_direct_owner(h->shell)) return ADM_ERR_LOCKED;
    pthread_mutex_lock(&h->op_mu);
    int32_t st = db_flush_locked(h, out_flushed_lsn);
    pthread_mutex_unlock(&h->op_mu);
    return st;
}

/* Stream one checkpoint output segment via OP-CHECKPOINT-READ-CHUNK into a store file (out_buf==NULL) or heap buffer. */
static int32_t stream_ckpt_seg(AdmDbHandle *h, AdmBuf *body, const char *name,
                               uint8_t **out_buf, uint64_t *out_len) {
    if (out_buf != NULL) *out_buf = NULL;
    if (out_len != NULL) *out_len = 0u;
    uint64_t max_tot = (out_buf != NULL) ? ADM_ADMS_MAX_FILE_BYTES : ADM_ADMS_V2_MAX_FILE_BYTES;
    uint8_t *buf = NULL;
    uint64_t off = 0u;
    int64_t exp_tot = -1;
    bool done = false;
    int32_t err = ADM_OK;
    while (!done) {
        if (db_ckpt_cancel_requested(h)) { err = ADM_ERR_BUSY; goto fail; }
        body->len = 0u;
        body->oom = false;
        mv_put_list(body, 3u);
        mv_put_str(body, name);
        mv_put_int(body, (int64_t)off);
        mv_put_int(body, (int64_t)ADM_LOAD_CHUNK_BYTES);
        uint8_t *resp = NULL;
        size_t rlen = 0u;
        uint32_t admr_st = 999u;
        AdmMvCur cur;
        int32_t st = send_op_scratch(h, ADM_OP_CHECKPOINT_READ_CHUNK, body, &resp, &rlen, &admr_st, &cur);
        if (st != ADM_OK || admr_st != ADM_ADMR_STATUS_OK) {
            err = (st != ADM_OK) ? st : map_admr_status(admr_st);
            goto fail;
        }
        uint32_t rcnt = 0u;
        const uint8_t *ch_p = NULL;
        size_t ch_n = 0u;
        int64_t tot_len = 0;
        if (!mv_rd_list(&cur, &rcnt) || rcnt != 3u || !mv_rd_span(&cur, 6u, &ch_p, &ch_n) ||
            !mv_rd_int(&cur, &tot_len) || !mv_rd_bool(&cur, &done) ||
            tot_len <= 0 || (uint64_t)tot_len > max_tot || (ch_n == 0u && !done)) {
            err = ADM_ERR_BAD_RECORD;
            goto fail;
        }
        if (exp_tot < 0) {
            exp_tot = tot_len;
            if (out_buf != NULL) {
                buf = (uint8_t *)malloc((size_t)exp_tot);
                if (buf == NULL) { err = ADM_ERR_CAPACITY_EXCEEDED; goto fail; }
            }
        } else if (tot_len != exp_tot) {
            err = ADM_ERR_BAD_RECORD;
            goto fail;
        }
        if (ch_n > 0u) {
            if (off + (uint64_t)ch_n > (uint64_t)exp_tot) { err = ADM_ERR_BAD_RECORD; goto fail; }
            if (out_buf != NULL) {
                memcpy(buf + off, ch_p, ch_n);
            } else {
                st = (int32_t)adm_store_handle_write_file(&h->store_h, name, off, ch_p, ch_n, (off == 0u));
                if (st != ADM_OK) { err = st; goto fail; }
            }
            off += (uint64_t)ch_n;
        }
    }
    if (exp_tot <= 0 || off != (uint64_t)exp_tot) { err = ADM_ERR_BAD_RECORD; goto fail; }
    if (out_buf != NULL) *out_buf = buf;
    if (out_len != NULL) *out_len = off;
    return ADM_OK;
fail:
    if (buf != NULL && off > 0u) adm_seal_wipe_bytes(buf, (size_t)off);
    free(buf);
    return err;
}

static int32_t stream_ckpt_seg_to_file(AdmDbHandle *h, AdmBuf *body, const char *name, uint64_t *out_len) {
    return stream_ckpt_seg(h, body, name, NULL, out_len);
}

static int32_t stream_ckpt_seg_to_buf(AdmDbHandle *h, AdmBuf *body, const char *name,
                                      uint8_t **out_buf, size_t *out_len) {
    uint64_t n = 0u;
    int32_t st = stream_ckpt_seg(h, body, name, out_buf, &n);
    if (out_len != NULL) *out_len = (size_t)n;
    return st;
}

/* Abandon an in-flight pre-manifest checkpoint (actions 3 + 4) so engine state &
 * storage-ledger accounting never wedge. Enforces S6 revoke-before-unlink (Opus H9, M10, M11; Sol #2, #15). */
static void abandon_checkpoint_locked_ex(AdmDbHandle *h, const char *seg_name, const char *reg_name,
                                         const char *new_log_name, bool skip_unlink) {
    if (db_check_live(h) != ADM_OK) {
        return;
    }
    AdmBuf body;
    abuf_init(&body, 32u);
    mv_put_list(&body, 1u);
    mv_put_int(&body, 3); /* action 3 = ckpt-abandon: engine drops all refs to pending checkpoint first */
    uint8_t *ab_resp = NULL;
    size_t ab_len = 0u;
    uint32_t admr_st = 999u;
    AdmMvCur cur;
    int32_t ast = send_op_scratch(h, ADM_OP_MAINTAIN, &body, &ab_resp, &ab_len, &admr_st, &cur);
    /* If a trap occurred during send_op_scratch, trap drain already closed store_h! */
    if (ast != ADM_OK || db_check_live(h) != ADM_OK) {
        abuf_free(&body);
        return;
    }

    uint64_t reclaimed = 0u;
    bool quar = skip_unlink || h->store_h.poisoned ||
                unmap_quarantine_is_edition_blocked(h->store_h.enc_name, h->store_h.ed_id);
    if (!quar && seg_name != NULL && seg_name[0] != '\0' && adm_engine_file_name_valid(seg_name)) {
        if (db_revoke_mapped_seg_by_name(h, seg_name) == ADM_OK) {
            uint64_t fsz = 0u;
            (void)adm_store_handle_file_size(&h->store_h, seg_name, &fsz);
            if (adm_store_handle_delete_file(&h->store_h, seg_name) == ADM_OK &&
                reclaimed <= ADM_U60_MAX - fsz) {
                reclaimed += fsz;
            }
        }
    }
    if (!quar && reg_name != NULL && reg_name[0] != '\0' && adm_engine_file_name_valid(reg_name)) {
        uint64_t fsz = 0u;
        (void)adm_store_handle_file_size(&h->store_h, reg_name, &fsz);
        if (adm_store_handle_delete_file(&h->store_h, reg_name) == ADM_OK &&
            reclaimed <= ADM_U60_MAX - fsz) {
            reclaimed += fsz;
        }
    }
    if (!quar && new_log_name != NULL && new_log_name[0] != '\0' && adm_engine_file_name_valid(new_log_name)) {
        (void)adm_store_handle_delete_file(&h->store_h, new_log_name);
    }

    /* Report action 4 = abandoned-step-done so storage ledger clears abandoned-in-flight with exact reclaimed bytes. */
    body.len = 0u;
    body.oom = false;
    mv_put_list(&body, 2u);
    mv_put_int(&body, 4);
    mv_put_int(&body, (int64_t)reclaimed);
    (void)send_op_scratch(h, ADM_OP_MAINTAIN, &body, &ab_resp, &ab_len, &admr_st, &cur);
    abuf_free(&body);
}

static void abandon_checkpoint_locked(AdmDbHandle *h, const char *seg_name, const char *reg_name, bool skip_unlink) {
    abandon_checkpoint_locked_ex(h, seg_name, reg_name, NULL, skip_unlink);
}

#ifdef ADM_ENABLE_TEST_HOOKS
/* Optional test-only hook for barrier-controlled mid-flight ckpt_in_flight & post-flush readback tamper tests. */
static AdmCkptTestHookFn g_ckpt_post_flush_hook = NULL;
static void *g_ckpt_post_flush_ctx = NULL;

void adm_test_set_ckpt_post_flush_hook(AdmCkptTestHookFn fn, void *ctx) {
    g_ckpt_post_flush_hook = fn;
    g_ckpt_post_flush_ctx = ctx;
}
#endif

static bool find_manifest_seg_meta(const uint8_t *slot, size_t slot_len, const char *seg_name,
                                   uint64_t *out_len, uint32_t *out_crc) {
    return adm_hc_find_manifest_seg_meta(slot, (uint64_t)slot_len, seg_name, out_len, out_crc) == 1;
}

/* Read exact count bytes at file offset via pread loop; returns true iff exact n bytes were read. */
static bool pread_exact_fd(int fd, uint8_t *buf, size_t n, uint64_t off) {
    size_t done = 0u;
    while (done < n) {
        ssize_t r = pread(fd, buf + done, n - done, (off_t)(off + done));
        if (r < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (r == 0) return false;
        done += (size_t)r;
    }
    return true;
}

/* Bounded full ADRS v2 structural validator over an open segment fd (delegates structural checks to pure Alien). */
static bool verify_adrs_full_struct_fd(int fd, uint64_t pay_len, uint8_t *chunk) {
    uint8_t hdr[24], sc_hdr[8];
    uint64_t hst[3] = {0u, 0u, 0u};
    if (!pread_exact_fd(fd, hdr, 24u, 80u) || !pread_exact_fd(fd, sc_hdr, 8u, 104u) ||
        adm_hc_verify_adrs_step(0, hdr, 24u, sc_hdr, pay_len, 8u, 0u, 0u, hst) != 1) {
        return false;
    }
    uint32_t nt = (uint32_t)hst[0], dir_off = (uint32_t)hst[1];
    uint64_t dst[6] = {0u, hst[2], 0u, 0u, 0u, 0u};
    for (uint32_t i = 0u; i < nt; i++) {
        uint8_t de[24];
        if (!pread_exact_fd(fd, de, 24u, 80u + (uint64_t)dir_off + (uint64_t)i * 24u) ||
            adm_hc_verify_adrs_step(1, de, 24u, NULL, pay_len, 0u, 0u, 0u, dst) != 1) {
            return false;
        }
        uint32_t end_off = (uint32_t)dst[1], nrows = (uint32_t)dst[2];
        uint32_t pk_off = (uint32_t)dst[3], offs_off = (uint32_t)dst[4];
        uint64_t data_start = dst[5];
        bool has_prev = false;
        int64_t prev_pk = 0;
        for (uint32_t rem = nrows, cur = pk_off; rem > 0u; ) {
            uint32_t batch = (rem > 8192u) ? 8192u : rem;
            size_t bbytes = (size_t)batch * 8u;
            if (!pread_exact_fd(fd, chunk, bbytes, 80u + (uint64_t)cur) ||
                adm_hc_verify_adrs_step(2, chunk, (uint64_t)bbytes, NULL, 0u, batch, has_prev ? 1u : 0u, 0u, &prev_pk) != 1) {
                return false;
            }
            has_prev = true;
            cur += batch * 8u;
            rem -= batch;
        }
        uint32_t prev_o = (uint32_t)data_start;
        bool first_o = true;
        for (uint32_t rem = nrows + 1u, cur = offs_off; rem > 0u; ) {
            uint32_t batch = (rem > 16384u) ? 16384u : rem;
            size_t bbytes = (size_t)batch * 4u;
            if (!pread_exact_fd(fd, chunk, bbytes, 80u + (uint64_t)cur) ||
                adm_hc_verify_adrs_step(3, chunk, (uint64_t)bbytes, NULL, data_start, batch, end_off, first_o ? 1u : 0u, &prev_o) != 1) {
                return false;
            }
            first_o = false;
            cur += batch * 4u;
            rem -= batch;
        }
        if (prev_o != end_off) return false;
    }
    return dst[1] == pay_len;
}

static int32_t verify_unsealed_ckpt_readback(AdmStoreHandle *sh, const char *seg_name,
                                             int32_t exp_kind, uint32_t exp_fmt,
                                             uint64_t exp_len, uint32_t exp_crc) {
    if (sh == NULL || sh->ed_fd < 0 || seg_name == NULL || exp_len < ADM_ADMS_MIN_BYTES ||
        exp_len > ADM_ADMS_V2_MAX_FILE_BYTES) {
        return ADM_ERR_CORRUPT;
    }
    int fd = openat(sh->ed_fd, seg_name, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK);
    if (fd < 0) return ADM_ERR_CORRUPT;
    uint8_t *chunk = NULL;
    int32_t res = ADM_ERR_CORRUPT;
    struct stat st;
    uint8_t hdr[80];
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || (uint64_t)st.st_size != exp_len ||
        !pread_exact_fd(fd, hdr, 80u, 0u) || memcmp(hdr, "ADMS", 4u) != 0 ||
        hdr[8] != (uint8_t)exp_kind || hdr[9] != 0u || hdr[10] != 0u || hdr[11] != 0u) {
        goto done;
    }
    uint32_t ver = adm_get_le32(hdr + 4u);
    uint64_t pay_len = adm_get_le64(hdr + 64u);
    if (ver != exp_fmt || pay_len > UINT64_C(67108864) || (exp_kind == ADM_SEG_KIND_ROWS && pay_len < 24u)) {
        goto done;
    }
    chunk = (uint8_t *)malloc(65536u);
    if (chunk == NULL) { res = ADM_ERR_CAPACITY_EXCEEDED; goto done; }
    if (ver == 1u) {
        if (exp_len != 84u + pay_len || exp_len > ADM_ADMS_MAX_FILE_BYTES) goto done;
        uint32_t running = adm_crc32c_update(0u, hdr, 80u);
        for (uint64_t off = 0u; off < pay_len; ) {
            size_t want = (size_t)((pay_len - off > 65536u) ? 65536u : (pay_len - off));
            if (!pread_exact_fd(fd, chunk, want, 80u + off)) goto done;
            running = adm_crc32c_update(running, chunk, want);
            off += (uint64_t)want;
        }
        uint8_t tr[4];
        if (!pread_exact_fd(fd, tr, 4u, 80u + pay_len) || running != adm_get_le32(tr) || running != exp_crc) goto done;
    } else if (ver == 2u && exp_kind == ADM_SEG_KIND_ROWS) {
        uint32_t nb = (pay_len == 0u) ? 0u : (uint32_t)((pay_len + 65535u) >> 16);
        size_t ft_len = 20u + 4u * (size_t)nb;
        uint8_t footer[4116];
        if (exp_len != 100u + pay_len + 4u * (uint64_t)nb || exp_len > ADM_ADMS_V2_MAX_FILE_BYTES || ft_len > 4116u ||
            !pread_exact_fd(fd, footer, ft_len, 80u + pay_len) || memcmp(footer, "ADMB", 4u) != 0 ||
            adm_get_le32(footer + 4u) != 65536u || adm_get_le32(footer + 8u) != nb || adm_get_le32(footer + 12u) != 0u) {
            goto done;
        }
        uint32_t meta_crc = adm_crc32c_update(adm_crc32c_update(0u, hdr, 80u), footer, ft_len - 4u);
        if (meta_crc != adm_get_le32(footer + ft_len - 4u) || meta_crc != exp_crc) goto done;
        for (uint32_t b = 0u; b < nb; b++) {
            uint64_t boff = (uint64_t)b << 16;
            size_t blen = (size_t)((pay_len - boff > 65536u) ? 65536u : (pay_len - boff));
            if (!pread_exact_fd(fd, chunk, blen, 80u + boff) ||
                adm_crc32c(chunk, blen) != adm_get_le32(footer + 16u + (size_t)b * 4u)) goto done;
        }
    } else {
        goto done;
    }
    if (exp_kind == ADM_SEG_KIND_ROWS && !verify_adrs_full_struct_fd(fd, pay_len, chunk)) goto done;
    uint8_t extra = 0u;
    ssize_t er = 0;
    do { er = pread(fd, &extra, 1u, (off_t)exp_len); } while (er < 0 && errno == EINTR);
    if (er == 0) res = ADM_OK;
done:
    free(chunk);
    (void)close(fd);
    return res;
}

static bool verify_sealed_inner_v1(const uint8_t *pt, size_t pt_len, int32_t exp_kind,
                                   uint64_t exp_len, uint32_t exp_crc) {
    return adm_hc_verify_sealed_inner_v1(pt, (uint64_t)pt_len, exp_kind, exp_len, exp_crc) == 1;
}

/* Atomic runtime seg-format setter (spec §3.3): checks atomic ckpt_in_flight BEFORE direct-owner & op_mu (-> BUSY),
 * blocks sealed handles from switching to v2, samples trusted free_bytes, and sends OP-MAINTAIN [30, fmt, free_b]. */
int32_t adm_db_set_seg_format(AdmDbHandle *h, int32_t seg_format) {
    if (h == NULL || h->shell == NULL || (seg_format != 1 && seg_format != 2)) return ADM_ERR_BAD_ARG;
    if (atomic_load_explicit(&h->ckpt_in_flight, memory_order_acquire)) return ADM_ERR_BUSY;
    if (!shell_check_direct_owner(h->shell)) return ADM_ERR_LOCKED;
    pthread_mutex_lock(&h->op_mu);
    int32_t st = db_check_live(h);
    if (st == ADM_OK && h->sealed && seg_format == 2) st = ADM_ERR_BAD_ARG;
    if (st == ADM_OK && atomic_load_explicit(&h->ckpt_in_flight, memory_order_acquire)) st = ADM_ERR_BUSY;
    if (st == ADM_OK && h->open_end_deferred) st = db_ensure_writable_materialized_locked(h, NULL);
    if (st == ADM_OK) {
        uint64_t free_b = adm_store_handle_free_space(&h->store_h);
        if (free_b > ADM_U60_MAX) free_b = ADM_U60_MAX;
        AdmBuf body; abuf_init(&body, 32u);
        mv_put_list(&body, 3u); mv_put_int(&body, 30); mv_put_int(&body, (int64_t)seg_format); mv_put_int(&body, (int64_t)free_b);
        uint8_t *resp = NULL; size_t rlen = 0u; uint32_t admr_st = 999u; AdmMvCur cur;
        st = send_op_scratch(h, ADM_OP_MAINTAIN, &body, &resp, &rlen, &admr_st, &cur);
        abuf_free(&body);
        if (st == ADM_OK && admr_st != ADM_ADMR_STATUS_OK) st = map_admr_status(admr_st);
        if (st == ADM_OK) h->seg_format = seg_format;
    }
    pthread_mutex_unlock(&h->op_mu);
    return st;
}

static int32_t ckpt_write_verify_sealed_seg(AdmDbHandle *h, AdmBuf *body, const char *name,
                                            const uint8_t *inline_bytes, size_t inline_len,
                                            int32_t exp_kind, uint64_t exp_len, uint32_t exp_crc, bool do_flush) {
    uint8_t *plain = NULL;
    const uint8_t *src = inline_bytes;
    size_t src_len = inline_len;
    int32_t st = ADM_OK;
    if (src_len == 0u) {
        st = stream_ckpt_seg_to_buf(h, body, name, &plain, &src_len);
        src = plain;
    }
    if (st == ADM_OK && !verify_sealed_inner_v1(src, src_len, exp_kind, exp_len, exp_crc)) st = ADM_ERR_CORRUPT;
    uint64_t disk_expected = 0u;
    int64_t skind = exp_kind;
    if (st == ADM_OK) {
        uint8_t *s_seg = NULL;
        size_t s_len = 0u;
        int64_t det = seal_seg_kind_from_adms(src, src_len);
        if (det != 0) skind = det;
        st = seal_segment_alloc(h->shell, h->seal_kr, skind, name, src, src_len, &s_seg, &s_len);
        if (st == ADM_OK) {
            disk_expected = (uint64_t)s_len;
            st = (int32_t)adm_store_handle_write_file(&h->store_h, name, 0u, s_seg, s_len, true);
            free(s_seg);
        }
    }
    if (plain != NULL) adm_seal_wipe_bytes(plain, src_len);
    free(plain);
    if (st == ADM_OK && do_flush) st = (int32_t)adm_store_handle_flush_file(&h->store_h, name);
#ifdef ADM_ENABLE_TEST_HOOKS
    if (st == ADM_OK && g_ckpt_post_flush_hook != NULL) g_ckpt_post_flush_hook(h, name, g_ckpt_post_flush_ctx);
#endif
    if (st == ADM_OK) {
        uint64_t disk_sz = 0u;
        st = (int32_t)adm_store_handle_file_size(&h->store_h, name, &disk_sz);
        if (st == ADM_OK && (disk_sz != disk_expected || disk_sz == 0u || disk_sz > ADM_ADME_MAX_SEG_BYTES)) {
            st = ADM_ERR_CORRUPT;
        }
        if (st == ADM_OK) {
            uint8_t *pt_rb = NULL;
            size_t pt_rb_len = 0u;
            st = seal_open_segment_from_file(h->shell, &h->store_h, h->seal_kr, skind, name,
                                             disk_sz, true, &pt_rb, &pt_rb_len);
            if (st == ADM_OK && !verify_sealed_inner_v1(pt_rb, pt_rb_len, exp_kind, exp_len, exp_crc)) st = ADM_ERR_CORRUPT;
            if (pt_rb != NULL) adm_seal_wipe_bytes(pt_rb, pt_rb_len);
            free(pt_rb);
        }
    }
    return st;
}

static int32_t ckpt_write_plain_seg(AdmDbHandle *h, AdmBuf *body, const char *name,
                                    const uint8_t *bytes, size_t bytes_n, bool do_flush, uint64_t *out_len) {
    int32_t st = (bytes != NULL && bytes_n > 0u)
        ? (int32_t)adm_store_handle_write_file(&h->store_h, name, 0u, bytes, bytes_n, true)
        : stream_ckpt_seg_to_file(h, body, name, out_len);
    if (st == ADM_OK && do_flush) st = (int32_t)adm_store_handle_flush_file(&h->store_h, name);
    if (st == ADM_OK) (void)adm_store_handle_close_file(&h->store_h, name);
#ifdef ADM_ENABLE_TEST_HOOKS
    if (st == ADM_OK && g_ckpt_post_flush_hook != NULL) g_ckpt_post_flush_hook(h, name, g_ckpt_post_flush_ctx);
#endif
    return st;
}

static int32_t ckpt_persist_sealed_locked(AdmDbHandle *h, AdmBuf *body, const char *seg_name,
                                          const uint8_t *seg_p, size_t seg_n, uint64_t exp_seg_len, uint32_t exp_seg_crc,
                                          const char *reg_name, const uint8_t *reg_copy, size_t reg_n,
                                          uint64_t exp_reg_len, uint32_t exp_reg_crc,
                                          uint8_t **man_copy, bool do_flush) {
    int32_t st = ckpt_write_verify_sealed_seg(h, body, seg_name, seg_p, seg_n, ADM_SEG_KIND_ROWS,
                                              exp_seg_len, exp_seg_crc, do_flush);
    if (st == ADM_OK && db_ckpt_cancel_requested(h)) return ADM_ERR_BUSY;
    if (st == ADM_OK && reg_name[0] != '\0') {
        st = ckpt_write_verify_sealed_seg(h, body, reg_name, reg_copy, reg_n, ADM_SEG_KIND_REGISTERS,
                                          exp_reg_len, exp_reg_crc, do_flush);
    }
    if (st == ADM_OK) {
        uint64_t seqs[ADM_MAX_LOGS];
        uint8_t salts[ADM_MAX_LOGS][ADM_SEAL_SALT_BYTES];
        for (uint32_t li = 0u; li < h->seal_log_count; li++) {
            seqs[li] = h->seal_logs[li].seq;
            memcpy(salts[li], h->seal_logs[li].salt, ADM_SEAL_SALT_BYTES);
        }
        uint8_t *sealed_man = NULL;
        st = seal_manifest_alloc(h->shell, h->seal_kr, *man_copy, seqs, &salts[0][0], h->seal_log_count, &sealed_man);
        adm_seal_wipe_bytes(salts, sizeof(salts));
        if (st == ADM_OK) { free(*man_copy); *man_copy = sealed_man; }
    }
    return st;
}

static int32_t ckpt_persist_unsealed_locked(AdmDbHandle *h, AdmBuf *body, const char *seg_name,
                                            const uint8_t *seg_p, size_t seg_n, uint64_t exp_seg_len, uint32_t exp_seg_crc,
                                            uint16_t pending_feat, uint32_t pending_row_fmt,
                                            const char *reg_name, const uint8_t *reg_copy, size_t reg_n,
                                            uint64_t exp_reg_len, uint32_t exp_reg_crc,
                                            const char *nlog_name, const uint8_t *nlog_hdr, size_t nlog_hdr_n, bool do_flush) {
    uint64_t written_len = (uint64_t)seg_n;
    int32_t st = ckpt_write_plain_seg(h, body, seg_name, seg_p, seg_n, do_flush, &written_len);
    if (st == ADM_OK && db_ckpt_cancel_requested(h)) return ADM_ERR_BUSY;
    if (st == ADM_OK && reg_name[0] != '\0') {
        st = ckpt_write_plain_seg(h, body, reg_name, reg_copy, reg_n, do_flush, NULL);
        if (st == ADM_OK) {
            st = verify_unsealed_ckpt_readback(&h->store_h, reg_name, ADM_SEG_KIND_REGISTERS, 1u, exp_reg_len, exp_reg_crc);
        }
    }
    if (st == ADM_OK && db_ckpt_cancel_requested(h)) return ADM_ERR_BUSY;
    if (st == ADM_OK && h->mmap_active) {
        if (written_len < ADM_ADMS_MIN_BYTES || written_len > ADM_ADMS_V2_MAX_FILE_BYTES) st = ADM_ERR_CORRUPT;
        else if (atomic_load_explicit(&h->mapped_seg_count, memory_order_relaxed) >= ADM_MAX_SEG_META) st = ADM_ERR_CAPACITY_EXCEEDED;
        else {
            ExtMapAttachArg marg = {
                .store_h = &h->store_h, .engine_handle = h->engine_handle, .seg_name = seg_name,
                .expected_len = written_len,
                .seg_kind = ADM_SEG_KIND_ROWS | (((pending_feat & ADM_ADMN_FEAT_ADMS_V2) != 0u) ? ADM_MMAP_FLAG_V2_CAP : 0),
                .owner_tag = h->db_incarnation_tag, .is_ckpt_attach = true
            };
            int64_t mrc = 0;
            int32_t est = shell_call_ext(h->shell, ext_cb_map_register_attach, &marg, &mrc);
            if (est != ADM_OK || marg.out_status == ADM_ERR_POISONED || h->shell->trapped) {
                st = (est != ADM_OK) ? est : ADM_ERR_POISONED;
            } else if (marg.out_status == ADM_OK && marg.out_slot_tok > 0) {
                if (!db_record_mapped_seg(h, seg_name, marg.out_slot_tok)) {
                    ExtRevokeOneArg rarg = { marg.out_slot_tok };
                    int64_t rrc = -1;
                    int32_t rst = shell_call_ext(h->shell, ext_cb_unpin_and_revoke, &rarg, &rrc);
                    if (rst != ADM_OK || rrc != 0) { db_mark_unmap_quar(&h->store_h, &h->shell->store); st = ADM_ERR_UNMAP_FAILED; }
                    else st = ADM_ERR_CAPACITY_EXCEEDED;
                }
            } else {
                st = (marg.out_status != ADM_OK) ? marg.out_status : ADM_ERR_CAPACITY_EXCEEDED;
            }
        }
    } else if (st == ADM_OK) {
        st = verify_unsealed_ckpt_readback(&h->store_h, seg_name, ADM_SEG_KIND_ROWS, pending_row_fmt, exp_seg_len, exp_seg_crc);
    }
    if (st == ADM_OK && nlog_name[0] != '\0') {
        st = (int32_t)adm_store_handle_write_file(&h->store_h, nlog_name, 0u, nlog_hdr, nlog_hdr_n, true);
        if (st == ADM_OK && do_flush) st = (int32_t)adm_store_handle_flush_file(&h->store_h, nlog_name);
    }
    return st;
}

static int32_t db_maintain_checkpoint_locked(AdmDbHandle *h, uint8_t *resp_buf, size_t resp_cap,
                                             size_t *out_resp_len) {
    int32_t st = db_check_live(h);
    if (st != ADM_OK) return st;
    if (h->open_end_deferred) {
        bool wrote_admr = false;
        st = db_ensure_materialized_admr_locked(h, resp_buf, resp_cap, out_resp_len, &wrote_admr);
        if (st != ADM_OK || wrote_admr) return st;
    }
    db_maybe_promote_lazy_readahead(h, true);
    clear_pending_pump_resp(h);
    if (db_ckpt_consume_cancel(h)) return ADM_ERR_BUSY;
    if (h->dur_mode != (int32_t)ADM_DUR_MODE_NONE && h->appended_lsn > h->flushed_lsn &&
        (st = db_flush_locked(h, NULL)) != ADM_OK) return st;
    if (db_ckpt_consume_cancel(h)) return ADM_ERR_BUSY;

    uint64_t free_b = adm_store_handle_free_space(&h->store_h);
    if (free_b > ADM_U60_MAX) free_b = ADM_U60_MAX;
    uint64_t ckpt_id = (h->next_ckpt_id > 0u) ? h->next_ckpt_id : 1u;
    bool want_log_cut = (!h->sealed && h->shell->use_r1_direct);
    uint64_t cut_log_seq = (h->next_log_seq > h->active_log_seq) ? h->next_log_seq : (h->active_log_seq + 1u);
    uint8_t cut_salt[8] = {0};
    if (want_log_cut && adm_shell_random_bytes(cut_salt, sizeof(cut_salt)) != ADM_OK) want_log_cut = false;

    AdmBuf body;
    abuf_init(&body, 96u);
    mv_put_list(&body, want_log_cut ? 6u : 3u);
    mv_put_int(&body, 1); mv_put_int(&body, (int64_t)ckpt_id); mv_put_int(&body, (int64_t)free_b);
    if (want_log_cut) { mv_put_int(&body, 0); mv_put_int(&body, (int64_t)cut_log_seq); mv_put_bytes(&body, cut_salt, sizeof(cut_salt)); }

    uint8_t *ckpt_resp = NULL; size_t ckpt_len = 0u; uint32_t admr_st = 999u; AdmMvCur cur;
    st = send_op_scratch(h, ADM_OP_MAINTAIN, &body, &ckpt_resp, &ckpt_len, &admr_st, &cur);
    if (st != ADM_OK) { abuf_free(&body); return st; }
    if (admr_st != ADM_ADMR_STATUS_OK) { abuf_free(&body); return deliver_pump_resp(h, ckpt_resp, ckpt_len, resp_buf, resp_cap, out_resp_len); }
    h->next_ckpt_id = ckpt_id + 1u;

    uint32_t cnt = 0u; int64_t tslot = -1, mgen = 0;
    const uint8_t *seg_name_p = NULL, *seg_bytes_p = NULL, *man_bytes_p = NULL, *reg_name_p = NULL, *reg_bytes_p = NULL;
    const uint8_t *nlog_name_p = NULL, *nlog_hdr_p = NULL;
    size_t seg_name_n = 0u, seg_bytes_n = 0u, man_bytes_n = 0u, reg_name_n = 0u, reg_bytes_n = 0u, nlog_name_n = 0u, nlog_hdr_n = 0u;
    if (!mv_rd_list(&cur, &cnt) || (cnt != 7u && cnt != 9u) ||
        !mv_rd_span(&cur, 5u, &seg_name_p, &seg_name_n) || !mv_rd_span(&cur, 6u, &seg_bytes_p, &seg_bytes_n) ||
        !mv_rd_int(&cur, &tslot) || !mv_rd_int(&cur, &mgen) || !mv_rd_span(&cur, 6u, &man_bytes_p, &man_bytes_n) ||
        !mv_rd_span(&cur, 5u, &reg_name_p, &reg_name_n) || !mv_rd_span(&cur, 6u, &reg_bytes_p, &reg_bytes_n) ||
        (cnt == 9u && (!mv_rd_span(&cur, 5u, &nlog_name_p, &nlog_name_n) || !mv_rd_span(&cur, 6u, &nlog_hdr_p, &nlog_hdr_n))) ||
        seg_name_n == 0u || seg_name_n >= 64u || reg_name_n >= 64u || nlog_name_n >= 64u || nlog_hdr_n > 64u ||
        (tslot != 0 && tslot != 1) || man_bytes_n != ADM_ADMN_SLOT_BYTES) {
        abuf_free(&body); abandon_checkpoint_locked(h, NULL, NULL, false); return ADM_ERR_BAD_RECORD;
    }
    char seg_name[64], reg_name[64], nlog_name[64] = {0};
    uint8_t nlog_hdr[64];
    memcpy(seg_name, seg_name_p, seg_name_n); seg_name[seg_name_n] = '\0';
    if (reg_name_n > 0u) memcpy(reg_name, reg_name_p, reg_name_n);
    reg_name[reg_name_n] = '\0';
    if (nlog_name_n > 0u) {
        memcpy(nlog_name, nlog_name_p, nlog_name_n); nlog_name[nlog_name_n] = '\0';
        if (nlog_hdr_n > 0u) memcpy(nlog_hdr, nlog_hdr_p, nlog_hdr_n);
        h->next_log_seq = cut_log_seq + 1u;
    }
    if (!adm_engine_file_name_valid(seg_name) || (reg_name_n > 0u && !adm_engine_file_name_valid(reg_name)) ||
        (nlog_name_n > 0u && (!adm_engine_file_name_valid(nlog_name) || nlog_hdr_n != ADM_ADML_HEADER_BYTES))) {
        abuf_free(&body); abandon_checkpoint_locked(h, NULL, NULL, false); return ADM_ERR_BAD_RECORD;
    }

    uint8_t *man_copy = (uint8_t *)malloc(man_bytes_n);
    uint8_t *reg_copy = (reg_name_n > 0u && reg_bytes_n > 0u) ? (uint8_t *)malloc(reg_bytes_n) : NULL;
    if (man_copy == NULL || (reg_name_n > 0u && reg_bytes_n > 0u && reg_copy == NULL)) {
        free(man_copy); free(reg_copy); abuf_free(&body); abandon_checkpoint_locked(h, NULL, NULL, false);
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    memcpy(man_copy, man_bytes_p, man_bytes_n);
    if (reg_copy != NULL) memcpy(reg_copy, reg_bytes_p, reg_bytes_n);

    uint64_t exp_seg_len = 0u, exp_reg_len = 0u; uint32_t exp_seg_crc = 0u, exp_reg_crc = 0u;
    uint16_t pending_feat = adm_get_le16(man_copy + 18u);
    uint32_t pending_row_fmt = ((pending_feat & ADM_ADMN_FEAT_ADMS_V2) != 0u) ? 2u : 1u;
    if (!find_manifest_seg_meta(man_copy, man_bytes_n, seg_name, &exp_seg_len, &exp_seg_crc) ||
        (reg_name_n > 0u && !find_manifest_seg_meta(man_copy, man_bytes_n, reg_name, &exp_reg_len, &exp_reg_crc))) {
        free(man_copy); free(reg_copy); abuf_free(&body); abandon_checkpoint_locked(h, NULL, NULL, false);
        return ADM_ERR_BAD_RECORD;
    }

    bool do_flush = (h->dur_mode != (int32_t)ADM_DUR_MODE_NONE);
    st = db_ckpt_cancel_requested(h) ? ADM_ERR_BUSY
        : (h->sealed ? ckpt_persist_sealed_locked(h, &body, seg_name, seg_bytes_p, seg_bytes_n, exp_seg_len, exp_seg_crc,
                                                  reg_name, reg_copy, reg_bytes_n, exp_reg_len, exp_reg_crc, &man_copy, do_flush)
                     : ckpt_persist_unsealed_locked(h, &body, seg_name, seg_bytes_p, seg_bytes_n, exp_seg_len, exp_seg_crc,
                                                    pending_feat, pending_row_fmt, reg_name, reg_copy, reg_bytes_n,
                                                    exp_reg_len, exp_reg_crc, nlog_name, nlog_hdr, nlog_hdr_n, do_flush));
    if (h->sealed && reg_copy != NULL && reg_bytes_n > 0u) adm_seal_wipe_bytes(reg_copy, reg_bytes_n);
    free(reg_copy);
    if (st == ADM_OK && db_ckpt_cancel_requested(h)) st = ADM_ERR_BUSY;
    if (st != ADM_OK) {
        free(man_copy); abuf_free(&body);
        if (st == ADM_ERR_BUSY) (void)db_ckpt_consume_cancel(h);
        abandon_checkpoint_locked_ex(h, seg_name, reg_name_n ? reg_name : NULL, nlog_name_n ? nlog_name : NULL, st == ADM_ERR_UNMAP_FAILED);
        return st;
    }

    body.len = 0u; body.oom = false; mv_put_null(&body);
    st = send_op_scratch(h, ADM_OP_WRITTEN, &body, &ckpt_resp, &ckpt_len, &admr_st, &cur);
    if (st != ADM_OK || admr_st != ADM_ADMR_STATUS_OK || !db_ckpt_enter_publish(h)) {
        bool was_cancel = (st == ADM_OK && admr_st == ADM_ADMR_STATUS_OK);
        free(man_copy); abuf_free(&body);
        abandon_checkpoint_locked_ex(h, seg_name, reg_name_n ? reg_name : NULL, nlog_name_n ? nlog_name : NULL, false);
        return was_cancel ? ADM_ERR_BUSY : ((st != ADM_OK) ? st : map_admr_status(admr_st));
    }

    st = (int32_t)adm_store_handle_write_manifest_slot(&h->store_h, (int)tslot, man_copy, man_bytes_n);
    free(man_copy);
    if (st != ADM_OK) { db_send_manifest_failed_locked(h, &body, mgen); abuf_free(&body); db_ckpt_leave_publish(h); return st; }

    body.len = 0u; body.oom = false; mv_put_list(&body, 1u); mv_put_int(&body, mgen);
    uint8_t *pub_resp = NULL; size_t pub_len = 0u;
    st = send_op_scratch(h, ADM_OP_MANIFEST_PUBLISHED, &body, &pub_resp, &pub_len, &admr_st, &cur);
    if (st != ADM_OK) { abuf_free(&body); db_ckpt_leave_publish(h); return st; }
    if (admr_st != ADM_ADMR_STATUS_OK) {
        abuf_free(&body); st = deliver_pump_resp(h, pub_resp, pub_len, resp_buf, resp_cap, out_resp_len);
        db_ckpt_leave_publish(h); return st;
    }
    if (mgen >= 1) h->manifest_gen = (uint64_t)mgen;
    if (!h->sealed) h->manifest_feat_flags = pending_feat;
    if (nlog_name_n > 0u) {
        h->active_log_seq = parse_log_seq_from_name(nlog_name);
        snprintf(h->active_log_name, sizeof(h->active_log_name), "%s", nlog_name);
        adm_store_handle_set_active_log(&h->store_h, h->active_log_seq);
    }
    uint8_t *pub_copy = (uint8_t *)malloc(pub_len);
    if (pub_copy == NULL) { abuf_free(&body); db_ckpt_leave_publish(h); return ADM_ERR_CAPACITY_EXCEEDED; }
    memcpy(pub_copy, pub_resp, pub_len);
    db_drain_pub_obsolete_locked(h, &body, &cur, true);
    abuf_free(&body);
    st = deliver_pump_resp(h, pub_copy, pub_len, resp_buf, resp_cap, out_resp_len);
    free(pub_copy);
    db_ckpt_leave_publish(h);
    return st;
}

int32_t adm_db_maintain_checkpoint(AdmDbHandle *h, uint8_t *resp_buf, size_t resp_cap,
                                   size_t *out_resp_len) {
    if (h == NULL || h->shell == NULL || out_resp_len == NULL ||
        (resp_buf == NULL && resp_cap > 0u)) {
        return ADM_ERR_BAD_ARG;
    }
    *out_resp_len = 0u;
    if (!shell_check_direct_owner(h->shell)) {
        return ADM_ERR_LOCKED;
    }
    /* Check cancel flag before taking op_mu so queued cancellations are never lost (Opus L19; Sol #15). */
    if (db_ckpt_consume_cancel(h)) {
        return ADM_ERR_BUSY;
    }
    pthread_mutex_lock(&h->op_mu);
    atomic_store_explicit(&h->ckpt_in_flight, true, memory_order_release);
    int32_t st = db_maintain_checkpoint_locked(h, resp_buf, resp_cap, out_resp_len);
    atomic_store_explicit(&h->ckpt_in_flight, false, memory_order_release);
    pthread_mutex_unlock(&h->op_mu);
    return st;
}

static int32_t sync_step_durable_internal(AdmDbHandle *h, const uint8_t *req_buf, size_t req_len,
                                          bool allow_sealed_wire, uint8_t *resp_buf, size_t resp_cap,
                                          size_t *out_resp_len) {
    if (h == NULL || h->shell == NULL || req_buf == NULL || req_len < ADM_ADMP_MIN_BYTES ||
        req_len > ADM_ADMQ_MAX_BYTES || out_resp_len == NULL || (resp_buf == NULL && resp_cap > 0u)) {
        return ADM_ERR_BAD_ARG;
    }
    *out_resp_len = 0u;
    if (!shell_check_direct_owner(h->shell)) return ADM_ERR_LOCKED;
    if (memcmp(req_buf, "ADMQ", 4u) != 0) return ADM_ERR_BAD_ARG;
    uint32_t op = adm_get_le32(req_buf + 12);
    if (op < ADM_OP_SYNC_CREATE_GROUP || op > ADM_OP_SYNC_ABORT) return ADM_ERR_BAD_ARG;
    if (h->sealed && !allow_sealed_wire && (op == ADM_OP_SYNC_PASS || op == ADM_OP_SYNC_STEP)) return ADM_ERR_UNSUPPORTED_PROFILE;

    pthread_mutex_lock(&h->op_mu);
    int32_t st = db_check_live(h);
    if (st != ADM_OK) { pthread_mutex_unlock(&h->op_mu); return st; }
    if (h->open_end_deferred && adm_admq_v1_valid(req_buf, req_len, NULL)) {
        bool wrote_admr = false;
        st = db_ensure_materialized_admr_locked(h, resp_buf, resp_cap, out_resp_len, &wrote_admr);
        if (st != ADM_OK || wrote_admr) { pthread_mutex_unlock(&h->op_mu); return st; }
    }
    clear_pending_pump_resp(h);

    bool was_sealed = h->sealed;
    uint8_t *orig_resp = NULL;
    size_t orig_len = 0u;
    st = engine_exec_and_read_alloc(h->shell, h->engine_handle, req_buf, req_len, &orig_resp, &orig_len);
    if (st != ADM_OK) { pthread_mutex_unlock(&h->op_mu); return st; }
    uint32_t admr_st = 999u;
    AdmMvCur cur;
    if (!parse_admr_header(orig_resp, orig_len, &admr_st, &cur)) { st = ADM_ERR_BAD_RECORD; goto out; }
    if (admr_st == ADM_ADMR_STATUS_MAINT_REQ && active_log_needs_rotation(h)) {
        int32_t rot_st = pump_rotate_log_locked(h);
        if (rot_st == ADM_OK) {
            if (was_sealed) adm_seal_wipe_bytes(orig_resp, orig_len);
            free(orig_resp); orig_resp = NULL; orig_len = 0u;
            st = engine_exec_and_read_alloc(h->shell, h->engine_handle, req_buf, req_len, &orig_resp, &orig_len);
            if (st != ADM_OK) goto out;
            if (!parse_admr_header(orig_resp, orig_len, &admr_st, &cur)) { st = ADM_ERR_BAD_RECORD; goto out; }
        } else if (rotate_err_is_fatal(rot_st)) {
            st = rot_st; goto out;
        }
    }
    if (admr_st != ADM_ADMR_STATUS_OK) {
        st = deliver_pump_resp(h, orig_resp, orig_len, resp_buf, resp_cap, out_resp_len);
        goto out;
    }

    int64_t stage_lsn = 0, gid = 0;
    const uint8_t *frame_p = NULL;
    size_t frame_n = 0u;
    bool fbp = false;
    uint32_t cnt = 0u;
    if (op == ADM_OP_SYNC_CREATE_GROUP || op == ADM_OP_SYNC_JOIN) {
        if (!mv_rd_list(&cur, &cnt) || cnt != 4u || !mv_rd_int(&cur, &gid) || !mv_rd_int(&cur, &stage_lsn) ||
            !mv_rd_span(&cur, 6u, &frame_p, &frame_n) || !mv_rd_bool(&cur, &fbp)) { st = ADM_ERR_BAD_RECORD; goto out; }
    } else if (op == ADM_OP_SYNC_PASS || op == ADM_OP_SYNC_STEP) {
        if (!mv_rd_list(&cur, &cnt) || cnt != 6u || !mv_skip_depth(&cur, 0) || !mv_skip_depth(&cur, 0) ||
            !mv_skip_depth(&cur, 0) || !mv_rd_int(&cur, &stage_lsn) || !mv_rd_span(&cur, 6u, &frame_p, &frame_n) ||
            !mv_rd_bool(&cur, &fbp)) { st = ADM_ERR_BAD_RECORD; goto out; }
    }
    if (stage_lsn > 0 && frame_n > 0u) {
        st = pump_append_and_flush_lsn(h, stage_lsn, frame_p, frame_n, fbp, false, NULL, NULL);
        if (st != ADM_OK) goto out;
    }
    st = deliver_pump_resp(h, orig_resp, orig_len, resp_buf, resp_cap, out_resp_len);
out:
    if (was_sealed && orig_resp != NULL) adm_seal_wipe_bytes(orig_resp, orig_len);
    free(orig_resp);
    pthread_mutex_unlock(&h->op_mu);
    return st;
}

int32_t adm_db_sync_step_durable(AdmDbHandle *h, const uint8_t *req_buf, size_t req_len,
                                 uint8_t *resp_buf, size_t resp_cap, size_t *out_resp_len) {
    return sync_step_durable_internal(h, req_buf, req_len, false, resp_buf, resp_cap, out_resp_len);
}

static int32_t sync_seal_precheck(AdmDbHandle *h, int32_t dir, const uint8_t *in, size_t in_len,
                                  size_t max_in, uint8_t *out, size_t out_cap, size_t *out_len) {
    if (h == NULL || h->shell == NULL || in == NULL || in_len == 0u || in_len > max_in ||
        out_len == NULL || (out == NULL && out_cap > 0u) ||
        (dir != ADM_ADME_SYNC_DIR_REQ && dir != ADM_ADME_SYNC_DIR_RESP)) {
        return ADM_ERR_BAD_ARG;
    }
    *out_len = 0u;
    if (!shell_check_direct_owner(h->shell)) return ADM_ERR_LOCKED;
    if (!h->sealed || h->seal_kr < 1 || !h->shell->has_seal_ops) return ADM_ERR_UNSUPPORTED_PROFILE;
    return ADM_OK;
}

/* Internal helper allowing pre-allocated request workspace so post-commit short-buffer sealing does 0 mallocs. */
static int32_t adm_db_sync_seal_ws(AdmDbHandle *h, int32_t direction, const uint8_t *raw_admc, size_t raw_admc_len,
                                   uint8_t *ws, size_t ws_cap, uint8_t *out_env, size_t out_cap, size_t *out_len) {
    int32_t st = sync_seal_precheck(h, direction, raw_admc, raw_admc_len, ADM_ADME_MAX_SYNC_PT_BYTES,
                                    out_env, out_cap, out_len);
    if (st != ADM_OK) return st;
    uint8_t msalt[ADM_SEAL_SALT_BYTES];
    st = seal_random_nonzero_salt(msalt);
    if (st != ADM_OK) return st;
    size_t req_len = ADM_SEAL_SALT_BYTES + raw_admc_len;
    bool owned = (ws == NULL || ws_cap < req_len);
    uint8_t *req = owned ? (uint8_t *)malloc(req_len) : ws;
    if (req == NULL) {
        adm_seal_wipe_bytes(msalt, sizeof(msalt));
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    memcpy(req, msalt, ADM_SEAL_SALT_BYTES);
    memcpy(req + ADM_SEAL_SALT_BYTES, raw_admc, raw_admc_len);
    adm_seal_wipe_bytes(msalt, sizeof(msalt));

    pthread_mutex_lock(&h->op_mu);
    st = db_check_live(h);
    int64_t rc = 0;
    if (st == ADM_OK) {
        st = seal_call_buf(h->shell, 8, h->seal_kr, (int64_t)direction, 0,
                           req, (int64_t)req_len, out_env, (int64_t)out_cap, &rc);
    }
    pthread_mutex_unlock(&h->op_mu);
    adm_seal_wipe_bytes(req, req_len);
    if (owned) free(req);
    if (st != ADM_OK) return st;
    *out_len = (size_t)rc;
    return ADM_OK;
}

int32_t adm_db_sync_seal(AdmDbHandle *h, int32_t direction, const uint8_t *raw_admc, size_t raw_admc_len,
                         uint8_t *out_env, size_t out_cap, size_t *out_len) {
    return adm_db_sync_seal_ws(h, direction, raw_admc, raw_admc_len, NULL, 0u, out_env, out_cap, out_len);
}

int32_t adm_db_sync_open(AdmDbHandle *h, int32_t expected_dir, const uint8_t *sealed_env,
                         size_t sealed_len, uint8_t *out_admc, size_t out_cap, size_t *out_len) {
    int32_t st = sync_seal_precheck(h, expected_dir, sealed_env, sealed_len, ADM_ADME_MAX_SYNC_CT_BYTES,
                                    out_admc, out_cap, out_len);
    if (st != ADM_OK) return st;
    pthread_mutex_lock(&h->op_mu);
    st = db_check_live(h);
    int64_t rc = 0;
    if (st == ADM_OK) {
        st = seal_call_buf(h->shell, 9, h->seal_kr, (int64_t)expected_dir, 0,
                           sealed_env, (int64_t)sealed_len, out_admc, (int64_t)out_cap, &rc);
    }
    pthread_mutex_unlock(&h->op_mu);
    if (st != ADM_OK) return st;
    *out_len = (size_t)rc;
    return ADM_OK;
}

/* Helper to read an optional MvBytes (tag 6) or MvNull (tag 0) wire element. */
static bool mv_rd_opt_bytes(AdmMvCur *c, const uint8_t **out_p, size_t *out_n) {
    if (c->pos >= c->len) return false;
    if (c->p[c->pos] == 0u) {
        c->pos += 1u;
        *out_p = NULL;
        *out_n = 0u;
        return true;
    }
    return mv_rd_span(c, 6u, out_p, out_n);
}

/* Shared durable sync-step/sync-pass execution, ADMR decoding, and zero-malloc post-commit output sealing. */
static int32_t sync_exec_and_seal_out(AdmDbHandle *h, bool responder_shape, int32_t out_dir,
                                      AdmBuf *req, bool wipe_req,
                                      uint8_t *out_sealed_buf, size_t out_sealed_cap, size_t *out_sealed_len,
                                      int32_t *out_kind_or_changed, int32_t *out_skew) {
    uint8_t *resp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
    size_t ws_cap = (size_t)ADM_SEAL_SALT_BYTES + (size_t)ADM_ADME_MAX_SYNC_PT_BYTES;
    uint8_t *pre_ws = (uint8_t *)malloc(ws_cap);
    bool need_saved = (out_sealed_buf == NULL || out_sealed_cap < ADM_ADME_MAX_SYNC_CT_BYTES);
    uint8_t *pre_saved = need_saved ? (uint8_t *)malloc(ADM_ADME_MAX_SYNC_CT_BYTES) : NULL;
    if (resp == NULL || pre_ws == NULL || (need_saved && pre_saved == NULL)) {
        free(resp);
        free(pre_ws);
        free(pre_saved);
        if (wipe_req && req->data != NULL) adm_seal_wipe_bytes(req->data, req->len);
        abuf_free(req);
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    size_t resp_len = 0u;
    pthread_mutex_lock(&h->op_mu);
    int32_t st = sync_step_durable_internal(h, req->data, req->len, true, resp, ADM_ADMR_MAX_BYTES, &resp_len);
    if (wipe_req && req->data != NULL) adm_seal_wipe_bytes(req->data, req->len);
    abuf_free(req);

    if (st == ADM_OK) {
        uint32_t admr_st = 999u, cnt = 0u;
        AdmMvCur cur;
        const uint8_t *out_raw_p = NULL;
        size_t out_raw_n = 0u;
        bool skew_b = false;
        if (!parse_admr_header(resp, resp_len, &admr_st, &cur) || admr_st != ADM_ADMR_STATUS_OK) {
            st = (admr_st != ADM_ADMR_STATUS_OK) ? map_admr_status(admr_st) : ADM_ERR_BAD_RECORD;
        } else if (responder_shape) {
            /* Responder shape: [wire_or_null, changed (bool), skew (bool), stage_lsn, frame, fbp] */
            bool chg_b = false;
            if (!mv_rd_list(&cur, &cnt) || cnt != 6u || !mv_rd_opt_bytes(&cur, &out_raw_p, &out_raw_n) ||
                !mv_rd_bool(&cur, &chg_b) || !mv_rd_bool(&cur, &skew_b)) {
                st = ADM_ERR_BAD_RECORD;
            } else {
                if (out_kind_or_changed != NULL) *out_kind_or_changed = chg_b ? 1 : 0;
                if (out_skew != NULL) *out_skew = skew_b ? 1 : 0;
            }
        } else {
            /* Requester / pass shape: [kind (0..3), wire_or_null, skew (bool), stage_lsn, frame, fbp] */
            int64_t kind = 0;
            if (!mv_rd_list(&cur, &cnt) || cnt != 6u || !mv_rd_int(&cur, &kind) ||
                !mv_rd_opt_bytes(&cur, &out_raw_p, &out_raw_n) || !mv_rd_bool(&cur, &skew_b)) {
                st = ADM_ERR_BAD_RECORD;
            } else {
                if (out_kind_or_changed != NULL) *out_kind_or_changed = (int32_t)kind;
                if (out_skew != NULL) *out_skew = skew_b ? 1 : 0;
            }
        }
        if (st == ADM_OK && out_raw_p != NULL && out_raw_n > 0u) {
            if (out_sealed_buf == NULL || out_sealed_cap < out_raw_n + 64u) {
                size_t saved_n = 0u;
                st = adm_db_sync_seal_ws(h, out_dir, out_raw_p, out_raw_n, pre_ws, ws_cap,
                                         pre_saved, ADM_ADME_MAX_SYNC_CT_BYTES, &saved_n);
                if (st == ADM_OK) {
                    clear_pending_pump_resp(h);
                    h->pending_pump_resp = pre_saved;
                    h->pending_pump_len = saved_n;
                    pre_saved = NULL;
                    *out_sealed_len = saved_n;
                    st = ADM_ERR_CAPACITY_EXCEEDED;
                }
            } else {
                st = adm_db_sync_seal_ws(h, out_dir, out_raw_p, out_raw_n, pre_ws, ws_cap,
                                         out_sealed_buf, out_sealed_cap, out_sealed_len);
            }
        }
    }
    pthread_mutex_unlock(&h->op_mu);
    free(pre_ws);
    free(pre_saved);
    adm_seal_wipe_bytes(resp, resp_len);
    free(resp);
    return st;
}

int32_t adm_db_sync_step_sealed(AdmDbHandle *h, int32_t role, const char *peer_id,
                                const uint8_t *in_sealed_env, size_t in_sealed_len,
                                int64_t pt_ms, int64_t max_resp_rows,
                                uint8_t *out_sealed_buf, size_t out_sealed_cap, size_t *out_sealed_len,
                                int32_t *out_kind_or_changed, int32_t *out_skew) {
    if (h == NULL || h->shell == NULL || (role != 0 && role != 1) || peer_id == NULL ||
        in_sealed_env == NULL || in_sealed_len == 0u || in_sealed_len > ADM_ADME_MAX_SYNC_CT_BYTES ||
        pt_ms < 0 || max_resp_rows < 0 || out_sealed_len == NULL ||
        (out_sealed_buf == NULL && out_sealed_cap > 0u)) {
        return ADM_ERR_BAD_ARG;
    }
    *out_sealed_len = 0u;
    if (out_kind_or_changed != NULL) *out_kind_or_changed = 0;
    if (out_skew != NULL) *out_skew = 0;
    if (!shell_check_direct_owner(h->shell)) return ADM_ERR_LOCKED;
    if (!h->sealed || h->seal_kr < 1 || !h->shell->has_seal_ops) return ADM_ERR_UNSUPPORTED_PROFILE;

    int32_t in_dir = (role == 0) ? ADM_ADME_SYNC_DIR_REQ : ADM_ADME_SYNC_DIR_RESP;
    int32_t out_dir = (role == 0) ? ADM_ADME_SYNC_DIR_RESP : ADM_ADME_SYNC_DIR_REQ;
    uint8_t *raw_in = (uint8_t *)malloc(in_sealed_len);
    if (raw_in == NULL) return ADM_ERR_CAPACITY_EXCEEDED;
    size_t raw_in_len = 0u;
    int32_t st = adm_db_sync_open(h, in_dir, in_sealed_env, in_sealed_len, raw_in, in_sealed_len, &raw_in_len);
    if (st != ADM_OK) {
        free(raw_in);
        return st;
    }
    /* Match engine OP-SYNC-STEP contract: [role, peer_id (str), wire (bytes), pt_ms, max_resp_rows]. */
    AdmBuf body, req;
    abuf_init(&body, raw_in_len + strlen(peer_id) + 64u);
    abuf_init(&req, raw_in_len + strlen(peer_id) + 96u);
    mv_put_list(&body, 5u);
    mv_put_int(&body, (int64_t)role);
    mv_put_str(&body, peer_id);
    mv_put_bytes(&body, raw_in, raw_in_len);
    mv_put_int(&body, pt_ms);
    mv_put_int(&body, max_resp_rows);
    adm_seal_wipe_bytes(raw_in, in_sealed_len);
    free(raw_in);
    bool built = build_admq(&req, ADM_OP_SYNC_STEP, &body);
    if (body.data != NULL) adm_seal_wipe_bytes(body.data, body.len);
    abuf_free(&body);
    if (!built) {
        if (req.data != NULL) adm_seal_wipe_bytes(req.data, req.len);
        abuf_free(&req);
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    return sync_exec_and_seal_out(h, role == 0, out_dir, &req, true,
                                  out_sealed_buf, out_sealed_cap, out_sealed_len,
                                  out_kind_or_changed, out_skew);
}

int32_t adm_db_sync_pass_sealed(AdmDbHandle *h, const char *peer_id, int64_t pass_id, int64_t budget_rts,
                                uint8_t *out_sealed_buf, size_t out_sealed_cap, size_t *out_sealed_len,
                                int32_t *out_kind, int32_t *out_skew) {
    if (h == NULL || h->shell == NULL || peer_id == NULL || pass_id < 0 || budget_rts < 0 ||
        out_sealed_len == NULL || (out_sealed_buf == NULL && out_sealed_cap > 0u)) {
        return ADM_ERR_BAD_ARG;
    }
    *out_sealed_len = 0u;
    if (out_kind != NULL) *out_kind = 0;
    if (out_skew != NULL) *out_skew = 0;
    if (!shell_check_direct_owner(h->shell)) return ADM_ERR_LOCKED;
    if (!h->sealed || h->seal_kr < 1 || !h->shell->has_seal_ops) return ADM_ERR_UNSUPPORTED_PROFILE;
    AdmBuf body, req;
    abuf_init(&body, strlen(peer_id) + 48u);
    abuf_init(&req, strlen(peer_id) + 80u);
    mv_put_list(&body, 3u);
    mv_put_str(&body, peer_id);
    mv_put_int(&body, pass_id);
    mv_put_int(&body, budget_rts);
    bool built = build_admq(&req, ADM_OP_SYNC_PASS, &body);
    abuf_free(&body);
    if (!built) {
        abuf_free(&req);
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    return sync_exec_and_seal_out(h, false, ADM_ADME_SYNC_DIR_REQ, &req, false,
                                  out_sealed_buf, out_sealed_cap, out_sealed_len, out_kind, out_skew);
}

int32_t adm_db_set_durability_lost_cb(AdmDbHandle *h, AdmDurabilityLostFn cb, void *user_ctx) {
    if (h == NULL || h->shell == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    AdmShell *sh = h->shell;
    if (!shell_check_direct_owner(sh)) {
        return ADM_ERR_LOCKED;
    }
    pthread_mutex_lock(&sh->adm_mu);
    h->dur_lost_cb = cb;
    h->dur_lost_ctx = user_ctx;
    while (h->dur_cb_inflight > 0u && !pthread_equal(h->dur_cb_tid, pthread_self())) {
        pthread_cond_wait(&sh->adm_cv, &sh->adm_mu);
    }
    pthread_mutex_unlock(&sh->adm_mu);
    return ADM_OK;
}

int32_t adm_db_close_with_loss(AdmDbHandle *h, uint64_t *out_from_lsn, uint64_t *out_to_lsn,
                               int32_t *out_had_loss) {
    if (out_from_lsn != NULL) *out_from_lsn = 0u;
    if (out_to_lsn != NULL) *out_to_lsn = 0u;
    if (out_had_loss != NULL) *out_had_loss = 0;
    if (h == NULL || h->shell == NULL) return ADM_ERR_BAD_ARG;
    AdmShell *sh = h->shell;
    if (!shell_check_direct_owner(sh)) return ADM_ERR_LOCKED;

    pthread_mutex_lock(&sh->adm_mu);
    if (h->dur_cb_inflight > 0u && pthread_equal(pthread_self(), h->dur_cb_tid)) {
        pthread_mutex_unlock(&sh->adm_mu); return ADM_ERR_LOCKED;
    }
    while (atomic_load_explicit(&h->state, memory_order_relaxed) == (int32_t)ADM_DB_DRAINING) {
        pthread_cond_wait(&sh->adm_cv, &sh->adm_mu);
    }
    int32_t cur_st = atomic_load_explicit(&h->state, memory_order_relaxed);
    if (cur_st == (int32_t)ADM_DB_CLOSING || cur_st == (int32_t)ADM_DB_CLOSED) {
        pthread_mutex_unlock(&sh->adm_mu); return ADM_ERR_BAD_ARG;
    }
    bool was_drained = (cur_st == (int32_t)ADM_DB_DRAINED);
    atomic_store_explicit(&h->state, (int32_t)ADM_DB_CLOSING, memory_order_release);
    for (size_t i = 0; i < ADM_MAX_LIVE_DBS; i++) {
        if (sh->live_dbs[i] == h) { sh->live_dbs[i] = NULL; break; }
    }
    pthread_mutex_unlock(&sh->adm_mu);

    bool flush_lost = false;
    uint64_t lost_from = 0u, lost_to = 0u;
    int32_t close_err = ADM_OK;
    pthread_mutex_lock(&h->op_mu);
    if (!was_drained) {
        if (h->dur_mode != (int32_t)ADM_DUR_MODE_NONE && h->store_h.writable &&
            !h->store_h.poisoned && h->appended_lsn > h->flushed_lsn) {
            uint64_t prev_fl = h->flushed_lsn, new_fl = prev_fl;
            if (adm_store_handle_flush_log(&h->store_h, h->active_log_seq, &new_fl) != ADM_OK) {
                flush_lost = true; lost_from = prev_fl + 1u; lost_to = h->appended_lsn;
                invoke_dur_lost_cb(h, lost_from, lost_to);
            } else {
                h->flushed_lsn = (new_fl > h->appended_lsn) ? new_fl : h->appended_lsn;
            }
        }
        pthread_mutex_lock(&sh->q_mu);
        bool can_close_engine = sh->thread_started && sh->thread_running && !sh->trapped;
        pthread_mutex_unlock(&sh->q_mu);
        bool engine_closed = (h->engine_handle <= 0);
        if (can_close_engine && h->engine_handle > 0) {
            int32_t cst = shell_call_cmd(sh, ADM_CMD_CLOSE, h->engine_handle, NULL, 0, false, NULL);
            if (cst == ADM_OK) { h->engine_handle = 0; engine_closed = true; }
            else close_err = cst;
        }
        int32_t rst = ADM_OK;
        if (sh->direct_caller_mode && !engine_closed) {
            if (atomic_load_explicit(&h->mapped_seg_count, memory_order_acquire) > 0u || h->db_incarnation_tag != 0u) {
                db_mark_unmap_quar(&h->store_h, &sh->store); rst = ADM_ERR_UNMAP_FAILED;
            }
        } else {
            rst = ext_db_force_revoke_all(h);
        }
        if (close_err == ADM_OK && rst != ADM_OK) close_err = rst;
        vec_heap_release_all(h);
        adm_store_handle_close(&h->store_h);
        if (h->slot_reserved || h->reserved_bytes > 0u) {
            admit_release(sh, h->slot_reserved ? 1u : 0u, h->reserved_bytes);
            h->slot_reserved = false; h->reserved_bytes = 0u;
        }
    }
    int32_t seal_err = seal_cleanup_db_handle(h);
    if (close_err == ADM_OK && seal_err != ADM_OK) close_err = seal_err;
    atomic_store_explicit(&h->state, (int32_t)ADM_DB_CLOSED, memory_order_release);
    pthread_mutex_unlock(&h->op_mu);

    pthread_mutex_lock(&sh->adm_mu);
    h->dur_lost_cb = NULL; h->dur_lost_ctx = NULL;
    while (h->dur_cb_inflight > 0u) pthread_cond_wait(&sh->adm_cv, &sh->adm_mu);
    pthread_mutex_unlock(&sh->adm_mu);
    pthread_mutex_destroy(&h->op_mu);
    db_free_dyn_tables(h);
    free(h);

    if (flush_lost) {
        if (out_from_lsn != NULL) *out_from_lsn = lost_from;
        if (out_to_lsn != NULL) *out_to_lsn = lost_to;
        if (out_had_loss != NULL) *out_had_loss = 1;
        return ADM_ERR_DURABILITY_LOST;
    }
    return close_err;
}

int32_t adm_db_close(AdmDbHandle *h) {
    return adm_db_close_with_loss(h, NULL, NULL, NULL);
}

int32_t adm_db_destroy(AdmShell *shell, const char *db_name) {
    if (shell == NULL || db_name == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    if (!shell_check_direct_owner(shell)) {
        return ADM_ERR_LOCKED;
    }
    {
        char enc_name[ADM_MAX_ENC_NAME_BYTES + 1];
        if (adm_encode_name(db_name, enc_name, sizeof(enc_name)) == ADM_OK &&
            unmap_quarantine_is_edition_blocked(enc_name, NULL)) {
            return ADM_ERR_UNMAP_FAILED;
        }
    }
    /* Section 8: destruction uses no engine handle, reserves 1 slot + destroy allowance, no jetsam check (M5). */
    int32_t st = admit_reserve(shell, 1u, shell->destroy_allowance_bytes, 0u, false);
    if (st != ADM_OK) {
        return st;
    }
    st = (int32_t)adm_store_destroy_name(&shell->store, db_name);
    admit_release(shell, 1u, shell->destroy_allowance_bytes);
    return st;
}

int32_t adm_db_profile_level(const AdmShell *shell) {
    if (shell == NULL || shell->ops.profile_level == NULL) {
        return -1;
    }
    return (int32_t)shell->ops.profile_level();
}

AdmStoreHandle *adm_db_store_handle(AdmDbHandle *h) {
    return (h != NULL) ? &h->store_h : NULL;
}

/* --------------------------------------------------------------------------
 * AlienTouch touch.bridge.db.v1 helpers (sections 6.6 & 10)
 * -------------------------------------------------------------------------- */

/* adm_bridge_validate_store_id is exported directly by pure-Alien lib/db_mobile/host_codec_native.aln. */
int32_t adm_bridge_emit_hint(const char *store_id, const char *query_tag, uint64_t gen,
                             AdmLiveHintFn cb, void *user_ctx) {
    int32_t st = adm_bridge_validate_store_id(store_id);
    if (st != ADM_OK) {
        return st;
    }
    if (!adm_bridge_query_tag_valid(query_tag)) {
        return ADM_ERR_BAD_ARG;
    }
    if (cb != NULL) {
        cb(user_ctx, store_id, query_tag, gen);
    }
    return ADM_OK;
}

/* --------------------------------------------------------------------------
 * Standalone ADMH v1 Host Vector Lifecycle APIs (Addendum section 2.5)
 * -------------------------------------------------------------------------- */

static size_t encode_vec_meta(uint8_t *out, size_t cap, uint64_t inc_id, int64_t sid,
                              int64_t tid, uint64_t max_bytes, uint32_t flags, const char *imp_id) {
    return (size_t)adm_hc_encode_vec_meta(out, (uint64_t)cap, inc_id, sid, tid, max_bytes, flags, imp_id);
}

/* Poison handle on malformed/undecodable post-commit receipt so committed backings are never
 * revoked while still referenced by the engine; adm_db_close tears down engine first (Opus M2; Sol #3). */
static void db_poison_handle_locked(AdmDbHandle *h) {
    if (h == NULL) return;
    h->store_h.poisoned = true;
    atomic_store_explicit(&h->state, (int32_t)ADM_DB_POISONED, memory_order_release);
}

typedef struct ExtVecReopenArg {
    AdmDbHandle *db;
    int fd;
    uint64_t file_size;
    const uint8_t *meta;
    size_t meta_len;
    const char *imp_id;
    bool copy_mode;
    const char *stage_name;
    bool use_mmap;
    const uint8_t *heap_buf;
    int64_t out_slot_tok;
    int32_t out_status;
    bool out_va_fallback;
    bool out_poison;
    bool out_revoked_clean;
    uint8_t rbuf[512];
    size_t rlen;
} ExtVecReopenArg;

/* Classify a vector R1 C-ABI reply: returns 0 on OK ADMR, 1 on trap (must not revoke), -1 on abort/malformed. */
static int vec_classify_admr_reply(AdmShell *sh, int64_t arc, const uint8_t *rbuf, size_t rcap,
                                   size_t *out_rlen, int32_t *out_status, bool *out_poison, bool *out_abort) {
    *out_abort = false;
    if (sh->ops.last_error != NULL && sh->ops.last_error() != NULL) {
        *out_status = ADM_ERR_UNKNOWN_OUTCOME;
        return 1;
    }
    if (arc < 0) {
        *out_abort = true;
        *out_status = (arc == ADM_ABI_ERR_VEC_STUB) ? ADM_ERR_UNSUPPORTED_PLATFORM : map_abi_error(arc);
        return -1;
    }
    uint32_t admr_st = 999u;
    AdmMvCur chk_cur;
    if (arc > (int64_t)rcap || !parse_admr_header(rbuf, (size_t)arc, &admr_st, &chk_cur)) {
        *out_poison = true;
        *out_status = ADM_ERR_UNKNOWN_OUTCOME;
        return -1;
    }
    if (admr_st != ADM_ADMR_STATUS_OK) {
        *out_abort = true;
        *out_status = map_vec_admr_status(admr_st);
        return -1;
    }
    *out_rlen = (size_t)arc;
    *out_status = ADM_OK;
    return 0;
}

static int64_t ext_cb_vec_reopen(AdmShell *sh, void *varg) {
    ExtVecReopenArg *a = (ExtVecReopenArg *)varg;
    a->out_slot_tok = 0;
    a->out_status = ADM_ERR_IO;
    a->out_va_fallback = false;
    a->out_poison = false;
    a->out_revoked_clean = false;
    a->rlen = 0u;
#ifndef ADM_NO_NATIVE_ENGINE
    if (!a->use_mmap) {
        if (sh->r1_vec_reopen_heap == NULL) {
            a->out_status = ADM_ERR_UNSUPPORTED_PROFILE;
            return -1;
        }
        int64_t arc = sh->r1_vec_reopen_heap(a->db->engine_handle, a->meta, (int64_t)a->meta_len,
                                             a->heap_buf, (int64_t)a->file_size,
                                             a->rbuf, (int64_t)sizeof(a->rbuf));
        bool abort_ev = false;
        int cls = vec_classify_admr_reply(sh, arc, a->rbuf, sizeof(a->rbuf), &a->rlen,
                                          &a->out_status, &a->out_poison, &abort_ev);
        return (cls >= 0) ? 0 : (arc < 0 ? arc : -1);
    }
    if (sh->r1_vec_reopen_ext == NULL) {
        a->out_status = ADM_ERR_UNSUPPORTED_PROFILE;
        return -1;
    }
    uint64_t res_id = 0u;
    int32_t vrc = alien_ext_bytes_va_reserve(a->file_size, &res_id);
    if (vrc != 0) {
        a->out_va_fallback = true;
        a->out_status = ADM_ERR_CAPACITY_EXCEEDED;
        return (int64_t)vrc;
    }
    size_t mlen = (size_t)a->file_size;
    int mflags = MAP_PRIVATE;
#if defined(MAP_POPULATE)
    mflags |= MAP_POPULATE;
#endif
    void *base = mmap(NULL, mlen, PROT_READ, mflags, a->fd, 0);
    int saved_errno = errno;
    if (base == MAP_FAILED) {
        (void)alien_ext_bytes_va_release(res_id);
        a->out_va_fallback = (saved_errno == ENOMEM);
        a->out_status = (saved_errno == ENOMEM) ? ADM_ERR_CAPACITY_EXCEEDED : ADM_ERR_IO;
        return -1;
    }
#if defined(MADV_NORMAL)
    (void)madvise(base, mlen, MADV_NORMAL);
#endif
    int64_t tok = alien_ext_bytes_register(base, mlen, a->db->db_incarnation_tag,
                                           ADM_EXT_BYTES_UNMAP_MUNMAP, res_id);
    if (tok <= 0) {
        a->out_status = ext_unmap_or_quarantine_raw(base, mlen, res_id, &a->db->store_h, &sh->store);
        a->out_va_fallback = (a->out_status == ADM_ERR_CAPACITY_EXCEEDED);
        return tok;
    }
    /* Record trusted one-use (TC, slot_tok, db_incarnation_id, pending_import_id) binding before call. */
    vec_pending_bind_set(tok, a->db->db_incarnation_tag, a->imp_id);
    int64_t arc = sh->r1_vec_reopen_ext(a->db->engine_handle, a->meta, (int64_t)a->meta_len,
                                        tok, a->rbuf, (int64_t)sizeof(a->rbuf));
    vec_pending_bind_clear();

    bool abort_ev = false;
    int cls = vec_classify_admr_reply(sh, arc, a->rbuf, sizeof(a->rbuf), &a->rlen,
                                      &a->out_status, &a->out_poison, &abort_ev);
    if (cls == 0 || cls == 1 || !abort_ev) {
        a->out_slot_tok = tok;
        return (cls >= 0) ? 0 : -1;
    }
    /* Clean pre-commit abort: safe to unpin+revoke via unified helper. */
    int32_t ust = vec_revoke_token_and_cleanup(a->db, tok, a->copy_mode, a->stage_name, true);
    if (ust == ADM_OK) {
        a->out_revoked_clean = true;
    } else {
        a->out_slot_tok = tok;
        a->out_status = ADM_ERR_UNMAP_FAILED;
    }
    return (arc < 0) ? arc : -1;
#else
    (void)sh;
    a->out_status = ADM_ERR_UNSUPPORTED_PLATFORM;
    return -1;
#endif
}

typedef struct ExtVecOpArg {
    int64_t engine_handle;
    int64_t sid;
    bool is_rebuild;
    int32_t out_status;
    bool out_poison;
    uint8_t rbuf[512];
    size_t rlen;
} ExtVecOpArg;

static int64_t ext_cb_vec_op(AdmShell *sh, void *varg) {
    ExtVecOpArg *a = (ExtVecOpArg *)varg;
    a->out_status = ADM_ERR_IO;
    a->out_poison = false;
    a->rlen = 0u;
    int64_t (*fn)(int64_t, int64_t, void *, int64_t) = a->is_rebuild ? sh->r1_vec_rebuild : sh->r1_vec_drop;
    if (fn == NULL) {
        a->out_status = ADM_ERR_UNSUPPORTED_PROFILE;
        return -1;
    }
    int64_t arc = fn(a->engine_handle, a->sid, a->rbuf, (int64_t)sizeof(a->rbuf));
    bool abort_ev = false;
    int cls = vec_classify_admr_reply(sh, arc, a->rbuf, sizeof(a->rbuf), &a->rlen,
                                      &a->out_status, &a->out_poison, &abort_ev);
    return (cls >= 0) ? 0 : (arc < 0 ? arc : -1);
}

typedef struct ExtVecExportArg {
    int64_t engine_handle;
    int64_t sid;
    uint8_t *dst;
    size_t cap;
    int64_t out_rc;
} ExtVecExportArg;

static int64_t ext_cb_vec_export(AdmShell *sh, void *varg) {
    ExtVecExportArg *a = (ExtVecExportArg *)varg;
    if (sh == NULL || sh->r1_vec_export == NULL) {
        a->out_rc = ADM_ABI_ERR_VEC_STUB;
        return -1;
    }
    a->out_rc = sh->r1_vec_export(a->engine_handle, a->sid, a->dst, (int64_t)a->cap);
    if (sh->ops.last_error != NULL && sh->ops.last_error() != NULL) {
        a->out_rc = ADM_ABI_ERR_POISONED;
    }
    return a->out_rc;
}

static bool read_all_fd_exact(int fd, uint8_t *buf, size_t len) {
    size_t off = 0u;
    while (off < len) {
        ssize_t r = read(fd, buf + off, len - off);
        if (r < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (r == 0) return false;
        off += (size_t)r;
    }
    uint8_t extra = 0u;
    ssize_t er;
    do {
        er = read(fd, &extra, 1u);
    } while (er < 0 && errno == EINTR);
    return (er == 0);
}

/* Serve-loop readback of a bounded <= 512 B vector receipt committed into slot `pending`. */
static int32_t serve_vec_read_receipt(AdmShell *sh, int64_t eh, int64_t rlen_hint,
                                      uint8_t *rbuf, size_t rcap, size_t *out_rlen,
                                      uint32_t *out_admr_st, AdmMvCur *out_cur) {
    if (rlen_hint < (int64_t)ADM_ADMP_MIN_BYTES || rlen_hint > (int64_t)rcap) {
        return ADM_ERR_UNKNOWN_OUTCOME;
    }
    int64_t got = 0;
    int32_t rst = shell_call_cmd(sh, ADM_CMD_READ, eh, rbuf, (int64_t)rcap, false, &got);
    if (rst != ADM_OK) {
        return rst;
    }
    if (got != rlen_hint || !parse_admr_header(rbuf, (size_t)got, out_admr_st, out_cur)) {
        return ADM_ERR_UNKNOWN_OUTCOME;
    }
    *out_rlen = (size_t)got;
    return ADM_OK;
}

static int32_t db_vec_lock_preflight(AdmDbHandle *h, bool materialize, bool reject_sealed);

static bool vec_check_retired_id(const AdmDbHandle *h, const uint8_t *ret_ptr, size_t ret_len,
                                 bool had_old_map, const char *expected_old_map, char retired_id[96]) {
    retired_id[0] = '\0';
    if (ret_len >= 96u) return false;
    if (ret_len > 0u) {
        memcpy(retired_id, ret_ptr, ret_len);
        retired_id[ret_len] = '\0';
        return db_has_mapped_name_locked(h, retired_id) &&
               (!had_old_map || strcmp(retired_id, expected_old_map) == 0);
    }
    return !had_old_map;
}

static int32_t vec_reopen_try_mmap_locked(AdmDbHandle *h, ExtVecReopenArg *rarg, int *mfd, uint8_t mk,
                                          int64_t sid, uint64_t fsz, bool copy_mode, const char *imp_id,
                                          const char *stage_name, bool *want_mmap) {
    int64_t cb_rc = 0;
    int32_t cst = shell_call_ext(h->shell, ext_cb_vec_reopen, rarg, &cb_rc);
    if (cst != ADM_OK) {
        close(*mfd); *mfd = -1;
        if (rarg->out_slot_tok > 0) (void)db_record_mapped_entry(h, mk, imp_id, copy_mode ? stage_name : NULL, sid, (size_t)fsz, rarg->out_slot_tok);
        return cst;
    }
    if (rarg->out_va_fallback) { *want_mmap = false; return ADM_OK; }
    close(*mfd); *mfd = -1;
    if (rarg->out_poison) {
        if (rarg->out_slot_tok > 0) (void)db_record_mapped_entry(h, mk, imp_id, copy_mode ? stage_name : NULL, sid, (size_t)fsz, rarg->out_slot_tok);
        db_poison_handle_locked(h);
        return ADM_ERR_UNKNOWN_OUTCOME;
    }
    if (rarg->out_status != ADM_OK) {
        if (!rarg->out_revoked_clean && rarg->out_slot_tok > 0) {
            (void)db_record_mapped_entry(h, mk, imp_id, copy_mode ? stage_name : NULL, sid, (size_t)fsz, rarg->out_slot_tok);
        } else if (rarg->out_slot_tok == 0 && !rarg->out_revoked_clean &&
                   rarg->out_status != ADM_ERR_UNMAP_FAILED && stage_name[0] != '\0') {
            adm_store_vec_unlink_staged(&h->store_h, stage_name);
        }
        return rarg->out_status;
    }
    return ADM_OK;
}

static int32_t vec_reopen_try_heap_locked(AdmDbHandle *h, ExtVecReopenArg *rarg, int *mfd, uint64_t fsz,
                                          uint64_t max_bytes, uint8_t *meta_buf, size_t meta_len,
                                          char stage_name[96], uint64_t *out_retain, uint64_t *out_reserved) {
    AdmShell *sh = h->shell;
    uint64_t new_retain = 0u, peak_res = 0u;
    uint64_t rem = (h->reserved_bytes > h->vec_heap_retained_bytes) ? (h->reserved_bytes - h->vec_heap_retained_bytes) : 0u;
    if (fsz > max_bytes || !add_u64_checked(fsz, 65536u, &new_retain) || !add_u64_checked(fsz, new_retain, &peak_res) ||
        (h->reserved_bytes > 0u && peak_res > rem) || admit_reserve(sh, 0u, peak_res, peak_res, true) != ADM_OK) {
        close(*mfd); *mfd = -1;
        if (stage_name[0] != '\0') adm_store_vec_unlink_staged(&h->store_h, stage_name);
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    uint8_t *hbuf = (uint8_t *)malloc((size_t)fsz);
    if (hbuf == NULL) {
        admit_release(sh, 0u, peak_res); close(*mfd); *mfd = -1;
        if (stage_name[0] != '\0') adm_store_vec_unlink_staged(&h->store_h, stage_name);
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    bool rok = read_all_fd_exact(*mfd, hbuf, (size_t)fsz);
    close(*mfd); *mfd = -1;
    if (stage_name[0] != '\0') { adm_store_vec_unlink_staged(&h->store_h, stage_name); stage_name[0] = '\0'; }
    if (!rok) { free(hbuf); admit_release(sh, 0u, peak_res); return ADM_ERR_IO; }

    int32_t err = ADM_OK;
    if (sh->use_r1_direct) {
        rarg->use_mmap = false; rarg->heap_buf = hbuf;
        int64_t cb_rc = 0;
        int32_t cst = shell_call_ext(sh, ext_cb_vec_reopen, rarg, &cb_rc);
        free(hbuf);
        if (cst != ADM_OK) err = cst;
        else if (rarg->out_poison) { db_poison_handle_locked(h); err = ADM_ERR_UNKNOWN_OUTCOME; }
        else if (rarg->out_status != ADM_OK) err = rarg->out_status;
    } else {
        int64_t srv_rc = 0;
        int32_t cst = shell_call_serve_vec(sh, ADM_CMD_VEC_REOPEN_HEAP, h->engine_handle,
                                           hbuf, (int64_t)fsz, meta_buf, (int64_t)meta_len, 0, &srv_rc);
        free(hbuf);
        if (cst != ADM_OK) err = cst;
        else if (srv_rc < 0) err = map_abi_error(srv_rc);
        else {
            uint32_t admr_st = 999u; AdmMvCur tmp_cur;
            int32_t rst2 = serve_vec_read_receipt(sh, h->engine_handle, srv_rc, rarg->rbuf, sizeof(rarg->rbuf),
                                                  &rarg->rlen, &admr_st, &tmp_cur);
            if (rst2 != ADM_OK) { db_poison_handle_locked(h); err = rst2; }
            else if (admr_st != ADM_ADMR_STATUS_OK) err = map_vec_admr_status(admr_st);
        }
    }
    if (err != ADM_OK) { admit_release(sh, 0u, peak_res); return err; }
    admit_release(sh, 0u, fsz);
    *out_retain = new_retain;
    *out_reserved = new_retain;
    return ADM_OK;
}

static int32_t vec_reopen_commit_receipt_locked(AdmDbHandle *h, const ExtVecReopenArg *rarg, uint8_t mk,
                                                int64_t sid, uint64_t fsz, bool copy_mode, const char *imp_id,
                                                const char *stage_name, bool did_heap, uint64_t heap_retain,
                                                uint64_t heap_res, bool had_old_map, const char *expected_old_map,
                                                int64_t *out_live_count, int64_t *out_shard_count) {
    uint32_t admr_st = 999u, cnt = 0u;
    AdmMvCur cur;
    int64_t live_cnt = -1, shard_cnt = -1;
    const uint8_t *ret_ptr = NULL;
    size_t ret_len = 0u;
    char retired_id[96];
    bool body_ok = parse_admr_header(rarg->rbuf, rarg->rlen, &admr_st, &cur) && admr_st == ADM_ADMR_STATUS_OK &&
                   mv_rd_list(&cur, &cnt) && cnt == 3u && mv_rd_int(&cur, &live_cnt) && mv_rd_int(&cur, &shard_cnt) &&
                   mv_rd_span(&cur, 5u, &ret_ptr, &ret_len) && cur.pos == cur.len &&
                   live_cnt >= 0 && shard_cnt >= 0 && shard_cnt <= 1 &&
                   vec_check_retired_id(h, ret_ptr, ret_len, had_old_map, expected_old_map, retired_id);
    if (!body_ok) {
        if (rarg->out_slot_tok > 0) (void)db_record_mapped_entry(h, mk, imp_id, copy_mode ? stage_name : NULL, sid, (size_t)fsz, rarg->out_slot_tok);
        if (did_heap && heap_res > 0u) admit_release(h->shell, 0u, heap_res);
        db_poison_handle_locked(h);
        return ADM_ERR_UNKNOWN_OUTCOME;
    }

    int32_t rc = ADM_OK;
    if (rarg->out_slot_tok > 0) {
        if (shard_cnt > 0) {
            if (!db_record_mapped_entry(h, mk, imp_id, copy_mode ? stage_name : NULL, sid, (size_t)fsz, rarg->out_slot_tok)) {
                db_poison_handle_locked(h); return ADM_ERR_UNKNOWN_OUTCOME;
            }
            vec_heap_drop_sid(h, sid);
        } else {
            int32_t ust = vec_revoke_token_and_cleanup(h, rarg->out_slot_tok, copy_mode, stage_name, false);
            if (ust != ADM_OK) {
                (void)db_record_mapped_entry(h, mk, imp_id, copy_mode ? stage_name : NULL, sid, (size_t)fsz, rarg->out_slot_tok);
                rc = ust;
            }
            vec_heap_drop_sid(h, sid);
        }
    } else if (did_heap) {
        if (shard_cnt > 0) {
            if (!vec_heap_record_sid(h, sid, heap_retain)) {
                admit_release(h->shell, 0u, heap_res); db_poison_handle_locked(h); return ADM_ERR_UNKNOWN_OUTCOME;
            }
        } else {
            admit_release(h->shell, 0u, heap_res);
            vec_heap_drop_sid(h, sid);
        }
    }
    if (ret_len > 0u) {
        int32_t rst = db_revoke_mapped_seg_by_name(h, retired_id);
        if (rst != ADM_OK && rc == ADM_OK) rc = rst;
    }
    if (out_live_count != NULL) *out_live_count = live_cnt;
    if (out_shard_count != NULL) *out_shard_count = shard_cnt;
    return rc;
}

int32_t adm_db_vec_reopen_file(AdmDbHandle *h, int64_t sid, int64_t tid, const char *path,
                               uint64_t max_bytes, uint32_t import_flags,
                               int64_t *out_live_count, int64_t *out_shard_count) {
    if (h == NULL || h->shell == NULL || path == NULL || path[0] == '\0' ||
        sid < 1 || sid > ADM_I61_MAX || tid < 0 || tid > ADM_I61_MAX ||
        max_bytes == 0u || max_bytes > (uint64_t)ADM_I61_MAX ||
        (import_flags & ~(ADM_VEC_IMPORT_INPLACE_IMMUTABLE | ADM_VEC_IMPORT_CERTIFY_LANES)) != 0u) {
        return ADM_ERR_BAD_ARG;
    }
    if (out_live_count != NULL) *out_live_count = 0;
    if (out_shard_count != NULL) *out_shard_count = 0;
    int32_t pst = db_vec_lock_preflight(h, false, false);
    if (pst != ADM_OK) return pst;

    int32_t rc = ADM_OK;
    AdmShell *sh = h->shell;
    if ((atomic_load_explicit(&h->ckpt_state, memory_order_acquire) & ADM_CKPT_ST_PUBLISH) != 0u) { rc = ADM_ERR_BUSY; goto unlock; }
    if (h->open_end_deferred && (rc = db_ensure_writable_materialized_locked(h, NULL)) != ADM_OK) goto unlock;

    bool copy_mode = ((import_flags & ADM_VEC_IMPORT_INPLACE_IMMUTABLE) == 0u);
    if (copy_mode && (!h->store_h.writable || h->sealed)) { rc = ADM_ERR_BAD_ARG; goto unlock; }
    bool want_mmap = sh->use_r1_direct &&
        (h->sealed ? (h->mmap_override != 2 && atomic_load_explicit(&sh->mmap_enabled, memory_order_acquire)) : h->mmap_active);
    uint32_t cur_mapped_n = atomic_load_explicit(&h->mapped_seg_count, memory_order_relaxed);
    if ((want_mmap && (cur_mapped_n >= ADM_MAX_SEG_META || !db_ensure_mapped_cap(h, cur_mapped_n + 1u))) ||
        !db_ensure_vec_heap_cap(h, h->vec_heap_count + 1u)) { rc = ADM_ERR_CAPACITY_EXCEEDED; goto unlock; }

    char expected_old_map[96], stage_name[96] = {0}, imp_id[96];
    bool had_old_map = db_find_mapped_name_for_sid_locked(h, sid, expected_old_map, sizeof(expected_old_map));
    uint64_t seq = h->vec_import_seq++, fsz = 0u;
    int mfd = -1;
    AdmStatus sst = adm_store_vec_open_and_stage(&h->store_h, path, copy_mode, seq, sid, &fsz, &mfd, stage_name, sizeof(stage_name));
    if (sst != ADM_OK) { rc = (int32_t)sst; goto unlock; }

    snprintf(imp_id, sizeof(imp_id), "vec-import-%llu-%lld", (unsigned long long)seq, (long long)sid);
    uint8_t meta_buf[256];
    size_t meta_len = encode_vec_meta(meta_buf, sizeof(meta_buf), h->db_incarnation_tag, sid, tid, max_bytes, import_flags, imp_id);
    if (meta_len == 0u) {
        close(mfd);
        if (stage_name[0] != '\0') adm_store_vec_unlink_staged(&h->store_h, stage_name);
        rc = ADM_ERR_BAD_ARG; goto unlock;
    }

    ExtVecReopenArg rarg = {
        .db = h, .fd = mfd, .file_size = fsz, .meta = meta_buf, .meta_len = meta_len,
        .imp_id = imp_id, .copy_mode = copy_mode, .stage_name = stage_name, .use_mmap = want_mmap
    };
    uint8_t mk = copy_mode ? ADM_MAP_KIND_VEC_IMPORT_COPY : ADM_MAP_KIND_VEC_IMPORT_EXTERNAL;
    if (want_mmap) {
        rc = vec_reopen_try_mmap_locked(h, &rarg, &mfd, mk, sid, fsz, copy_mode, imp_id, stage_name, &want_mmap);
        if (rc != ADM_OK) goto unlock;
    }
    bool did_heap = false;
    uint64_t heap_retain = 0u, heap_res = 0u;
    if (!want_mmap) {
        did_heap = true;
        rc = vec_reopen_try_heap_locked(h, &rarg, &mfd, fsz, max_bytes, meta_buf, meta_len, stage_name, &heap_retain, &heap_res);
        if (rc != ADM_OK) goto unlock;
    }
    rc = vec_reopen_commit_receipt_locked(h, &rarg, mk, sid, fsz, copy_mode, imp_id, stage_name,
                                          did_heap, heap_retain, heap_res, had_old_map, expected_old_map,
                                          out_live_count, out_shard_count);
unlock:
    pthread_mutex_unlock(&h->op_mu);
    return rc;
}

/* Shared preflight check + op_mu acquisition for vector rebuild/drop/export operations. */
static int32_t db_vec_lock_preflight(AdmDbHandle *h, bool materialize, bool reject_sealed) {
    AdmShell *sh = h->shell;
    if (!shell_check_direct_owner(sh)) return ADM_ERR_LOCKED;
    if (sh->ops.profile_level == NULL || sh->ops.profile_level() < 3) return ADM_ERR_UNSUPPORTED_PROFILE;
    pthread_mutex_lock(&h->op_mu);
    if (atomic_load_explicit(&h->state, memory_order_acquire) != (int32_t)ADM_DB_LIVE) {
        pthread_mutex_unlock(&h->op_mu);
        return ADM_ERR_POISONED;
    }
    if (!sh->thread_started || h->engine_handle < 1 || !h->vec_api_supported) {
        pthread_mutex_unlock(&h->op_mu);
        return ADM_ERR_UNSUPPORTED_PLATFORM;
    }
    if (reject_sealed && h->sealed) {
        pthread_mutex_unlock(&h->op_mu);
        return ADM_ERR_BAD_ARG;
    }
    if (materialize && h->open_end_deferred) {
        int32_t mst = db_ensure_writable_materialized_locked(h, NULL);
        if (mst != ADM_OK) {
            pthread_mutex_unlock(&h->op_mu);
            return mst;
        }
    }
    return ADM_OK;
}

static int32_t vec_dispatch_export(AdmShell *sh, int64_t sid, ExtVecExportArg *earg) {
    if (sh->use_r1_direct) {
        int64_t cb_rc = 0;
        return shell_call_ext(sh, ext_cb_vec_export, earg, &cb_rc);
    }
    return shell_call_serve_vec(sh, ADM_CMD_VEC_EXPORT, earg->engine_handle,
                                earg->dst, (int64_t)earg->cap, NULL, 0, sid, &earg->out_rc);
}

/* Shared host wrapper for adm_db_vec_rebuild (is_rebuild=true) and adm_db_vec_drop (is_rebuild=false). */
static int32_t db_vec_rebuild_or_drop(AdmDbHandle *h, int64_t sid, bool is_rebuild,
                                      uint32_t *out_shards, uint64_t *out_live) {
    if (h == NULL || h->shell == NULL || sid < 1 || sid > ADM_I61_MAX) return ADM_ERR_BAD_ARG;
    if (out_shards != NULL) *out_shards = 0u;
    if (out_live != NULL) *out_live = 0u;
    int32_t pst = db_vec_lock_preflight(h, true, false);
    if (pst != ADM_OK) return pst;
    AdmShell *sh = h->shell;

    char expected_old_map[96];
    bool had_old_map = db_find_mapped_name_for_sid_locked(h, sid, expected_old_map, sizeof(expected_old_map));
    ExtVecOpArg arg;
    memset(&arg, 0, sizeof(arg));
    arg.engine_handle = h->engine_handle;
    arg.sid = sid;
    arg.is_rebuild = is_rebuild;
    if (sh->use_r1_direct) {
        int64_t cb_rc = 0;
        int32_t cst = shell_call_ext(sh, ext_cb_vec_op, &arg, &cb_rc);
        if (cst != ADM_OK) { pthread_mutex_unlock(&h->op_mu); return cst; }
        if (arg.out_poison) {
            db_poison_handle_locked(h);
            pthread_mutex_unlock(&h->op_mu);
            return ADM_ERR_UNKNOWN_OUTCOME;
        }
        if (arg.out_status != ADM_OK) { pthread_mutex_unlock(&h->op_mu); return arg.out_status; }
    } else {
        int64_t srv_rc = 0;
        int32_t cst = shell_call_serve_vec(sh, is_rebuild ? ADM_CMD_VEC_REBUILD : ADM_CMD_VEC_DROP,
                                           h->engine_handle, NULL, sid, NULL, 0, 0, &srv_rc);
        if (cst != ADM_OK) { pthread_mutex_unlock(&h->op_mu); return cst; }
        if (srv_rc < 0) { pthread_mutex_unlock(&h->op_mu); return map_abi_error(srv_rc); }
        uint32_t admr_st = 999u;
        AdmMvCur tmp_cur;
        int32_t rst2 = serve_vec_read_receipt(sh, h->engine_handle, srv_rc,
                                              arg.rbuf, sizeof(arg.rbuf), &arg.rlen, &admr_st, &tmp_cur);
        if (rst2 != ADM_OK) { db_poison_handle_locked(h); pthread_mutex_unlock(&h->op_mu); return rst2; }
        if (admr_st != ADM_ADMR_STATUS_OK) { pthread_mutex_unlock(&h->op_mu); return map_vec_admr_status(admr_st); }
    }

    uint32_t admr_st = 999u, cnt = 0u;
    AdmMvCur cur;
    int64_t scnt = -1, lcnt = -1;
    bool ok_b = false;
    const uint8_t *ret_ptr = NULL;
    size_t ret_len = 0u;
    bool body_ok = parse_admr_header(arg.rbuf, arg.rlen, &admr_st, &cur) && admr_st == ADM_ADMR_STATUS_OK;
    if (body_ok && is_rebuild) {
        body_ok = mv_rd_list(&cur, &cnt) && cnt == 3u && mv_rd_int(&cur, &scnt) && mv_rd_int(&cur, &lcnt) &&
                  mv_rd_span(&cur, 5u, &ret_ptr, &ret_len) && cur.pos == cur.len &&
                  scnt >= 0 && scnt <= (int64_t)UINT32_MAX && lcnt >= 0 && ret_len < 96u;
    } else if (body_ok) {
        body_ok = mv_rd_list(&cur, &cnt) && cnt == 2u && mv_rd_bool(&cur, &ok_b) && ok_b &&
                  mv_rd_span(&cur, 5u, &ret_ptr, &ret_len) && cur.pos == cur.len && ret_len < 96u;
    }
    char retired_id[96];
    if (!body_ok || !vec_check_retired_id(h, ret_ptr, ret_len, had_old_map, expected_old_map, retired_id)) {
        db_poison_handle_locked(h);
        pthread_mutex_unlock(&h->op_mu);
        return ADM_ERR_UNKNOWN_OUTCOME;
    }

    vec_heap_drop_sid(h, sid);
    int32_t rc = (ret_len > 0u) ? db_revoke_mapped_seg_by_name(h, retired_id) : ADM_OK;
    if (is_rebuild) {
        if (out_shards != NULL) *out_shards = (uint32_t)scnt;
        if (out_live != NULL) *out_live = (uint64_t)lcnt;
    }
    pthread_mutex_unlock(&h->op_mu);
    return rc;
}

int32_t adm_db_vec_rebuild(AdmDbHandle *h, int64_t sid, uint32_t *out_shards, uint64_t *out_live) {
    return db_vec_rebuild_or_drop(h, sid, true, out_shards, out_live);
}

int32_t adm_db_vec_drop(AdmDbHandle *h, int64_t sid) {
    return db_vec_rebuild_or_drop(h, sid, false, NULL, NULL);
}

int32_t adm_db_vec_export_file(AdmDbHandle *h, int64_t sid, const char *out_path) {
    if (h == NULL || h->shell == NULL || out_path == NULL || out_path[0] == '\0' ||
        sid < 1 || sid > (int64_t)UINT32_MAX) {
        return ADM_ERR_BAD_ARG;
    }
    /* Unconditionally reject plaintext file export on sealed handles (Addendum section 2.5). */
    int32_t st = db_vec_lock_preflight(h, false, true);
    if (st != ADM_OK) return st;
    AdmShell *sh = h->shell;

    int pfd = -1;
    char leaf[256];
    AdmStatus pst = adm_store_vec_export_preflight(&h->store_h, out_path, &pfd, leaf, sizeof(leaf));
    if (pst != ADM_OK) {
        pthread_mutex_unlock(&h->op_mu);
        return (int32_t)pst;
    }

    /* Pre-size buffer from mapped_segs or heap_sids if known (1 call, 0 retries), else 4 MiB with 1 retry up to 64 MiB. */
    size_t cap = 4u * 1024u * 1024u;
    bool sized = false;
    uint32_t cur_n = atomic_load_explicit(&h->mapped_seg_count, memory_order_relaxed);
    for (uint32_t i = 0u; i < cur_n; i++) {
        if ((h->mapped_segs[i].map_kind == ADM_MAP_KIND_VEC_IMPORT_COPY ||
             h->mapped_segs[i].map_kind == ADM_MAP_KIND_VEC_IMPORT_EXTERNAL) &&
            h->mapped_segs[i].sid == sid && h->mapped_segs[i].byte_len > 0u) {
            cap = h->mapped_segs[i].byte_len;
            sized = true;
            break;
        }
    }
    if (!sized) {
        uint64_t hb = vec_heap_find_bytes(h, sid);
        if (hb > 0u) cap = (size_t)hb;
    }
    if (cap > ADM_ADMH_MAX_FILE_BYTES) cap = ADM_ADMH_MAX_FILE_BYTES;
    if (admit_reserve(sh, 0u, (uint64_t)cap, (uint64_t)cap, true) != ADM_OK) {
        close(pfd);
        pthread_mutex_unlock(&h->op_mu);
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    uint64_t res_cap = (uint64_t)cap;
    uint8_t *buf = (uint8_t *)malloc(cap);
    int32_t ret = ADM_ERR_CAPACITY_EXCEEDED;
    if (buf != NULL) {
        ExtVecExportArg earg = { .engine_handle = h->engine_handle, .sid = sid, .dst = buf, .cap = cap, .out_rc = 0 };
        int32_t cst = vec_dispatch_export(sh, sid, &earg);
        if (cst == ADM_OK && earg.out_rc < -ADM_ABI_SHORT_BUF_BIAS) {
            uint64_t need64 = abi_short_buf_need(earg.out_rc);
            if (need64 == 0u || need64 > ADM_ADMH_MAX_FILE_BYTES) {
                cst = ADM_ERR_CAPACITY_EXCEEDED;
            } else if ((uint64_t)need64 > res_cap &&
                       admit_reserve(sh, 0u, (uint64_t)need64 - res_cap, (uint64_t)need64 - res_cap, true) != ADM_OK) {
                cst = ADM_ERR_CAPACITY_EXCEEDED;
            } else {
                if ((uint64_t)need64 > res_cap) res_cap = (uint64_t)need64;
                uint8_t *nbuf = (uint8_t *)realloc(buf, (size_t)need64);
                if (nbuf == NULL) {
                    cst = ADM_ERR_CAPACITY_EXCEEDED;
                } else {
                    buf = nbuf;
                    earg.dst = buf;
                    earg.cap = (size_t)need64;
                    earg.out_rc = 0;
                    cst = vec_dispatch_export(sh, sid, &earg);
                }
            }
        }
        if (cst != ADM_OK) {
            ret = cst;
        } else if (earg.out_rc < (int64_t)ADM_ADMH_MIN_FILE_BYTES || (size_t)earg.out_rc > earg.cap) {
            if (earg.out_rc == ADM_ABI_ERR_VEC_STUB) ret = ADM_ERR_UNSUPPORTED_PLATFORM;
            else if (earg.out_rc == -14) ret = ADM_ERR_CORRUPT;
            else if (earg.out_rc == ADM_ABI_ERR_BUSY) ret = ADM_ERR_BUSY;
            else if (earg.out_rc < 0) ret = map_abi_error(earg.out_rc);
            else ret = ADM_ERR_BAD_RECORD;
        } else {
            ret = (int32_t)adm_store_vec_export_commit(pfd, leaf, buf, (size_t)earg.out_rc);
        }
        free(buf);
    }
    admit_release(sh, 0u, res_cap);
    close(pfd);
    pthread_mutex_unlock(&h->op_mu);
    return ret;
}
