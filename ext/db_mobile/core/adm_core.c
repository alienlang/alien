/*
 * AlienDB Mobile Native C11 Core: Shell, thread-safe serve-loop DB thread,
 * section 8 memory/slot admission and database creation.
 */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif

#include "adm_core.h"

uint64_t adm_apple_proc_available_memory(void); /* Private Apple hook, defined in adm_store_posix_s.als. */

/* Typed Alien-S leaf forward declarations (hidden, verbatim --emit-header lines). */
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility push(hidden)
#endif
int64_t adm_s_admit_check(int64_t cur_s, int64_t add_s, int64_t max_s, int64_t cur_b, int64_t add_b, int64_t budget);
int64_t adm_s_admn_seg_meta_and_seal(int64_t mode, const uint8_t *buf, int64_t blen, const uint8_t *name, int64_t nlen, int64_t *out);
int64_t adm_s_admr_verify_hdr(const uint8_t *resp_base, int64_t resp_len, int64_t calc_crc, int64_t *out_st);
int64_t adm_s_adrs_verify_step(int64_t mode, const uint8_t *p0, int64_t n0, const uint8_t *p1, int64_t n1, int64_t *io);
int64_t adm_s_bytes_any_nonzero(const uint8_t *buf_base, int64_t buf_len);
int64_t adm_s_ckpt_rb_walk(int64_t *ws, int64_t rc, int64_t *rq, const uint8_t *ft_base, int64_t ft_len, const uint8_t *tl_base, int64_t tl_len);
int64_t adm_s_ckpt_state_op(uint8_t *st_base, int64_t st_len, int64_t mode);
int64_t adm_s_classify_abi_reply(int64_t mode, const int64_t *vals, int64_t *out);
int64_t adm_s_core_lifecycle_plan(int64_t mode, const int64_t *vals, int64_t *out);
int64_t adm_s_core_op_plan(int64_t mode, const uint8_t *buf_base, int64_t buf_len, const int64_t *vals, int64_t *out);
int64_t adm_s_core_policy(int64_t mode, const int64_t *vals, int64_t *out);
int64_t adm_s_exec_plan(int64_t phase, int64_t rc, int64_t cap, int64_t scratch);
int64_t adm_s_exit_trap(int64_t native, int64_t rc, int64_t err, int64_t shut, int64_t reply);
int64_t adm_s_map_status(int64_t kind, int64_t c);
int64_t adm_s_parse_create_resp(const uint8_t *body_base, int64_t body_len, int64_t *out);
int64_t adm_s_ptr_table_op(uint8_t *tab_base, int64_t tab_len, int64_t val, int64_t mode);
void adm_s_retry_free(uint8_t *h);
int64_t adm_s_rpc_plan(int64_t op, int64_t phase, int64_t seal, int64_t down, int64_t trap, int64_t owner);
int64_t adm_s_seal_io_plan(int64_t mode, const int64_t *vals, int64_t *out);
int64_t adm_s_seal_key_cfg_check(const int64_t *vals);
int64_t adm_s_seal_pack_req(uint8_t *dst_base, int64_t dst_len, int64_t mode, const int64_t *vals, const uint8_t *src_base, int64_t src_len);
int64_t adm_s_seal_pack_seg_hdr(uint8_t *req_base, int64_t req_len, const uint8_t *salt_base, int64_t salt_len, const uint8_t *fname_base, int64_t fname_len);
int64_t adm_s_seal_reply(int64_t kind, int64_t rc, int64_t cap);
int64_t adm_s_serve_pack_cmd(uint8_t *cmd24_base, int64_t cmd24_len, uint8_t *scratch_base, int64_t scratch_len, const int64_t *vals, const uint8_t *meta);
int64_t adm_s_validate_adms_hdr(const uint8_t *hdr_base, int64_t hdr_len, int64_t exp_kind, int64_t exp_fmt, int64_t exp_len, uint64_t *out_pay);
int64_t adm_s_validate_adms_v2_footer(const uint8_t *footer_base, int64_t footer_len, int64_t nb);
int64_t adm_s_vec_bind_check(const int64_t *expected, const uint8_t *name_base, int64_t name_len,
                             int64_t tok, int64_t owner, const uint8_t *meta, int64_t mlen);
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility pop
#endif

/* A function that an Alien-S operation module calls. */
#define ADM_C_PORT                    __attribute__((visibility("hidden")))

/* Mapped segments, the unmap quarantine and the trap drain (adm_core_bridge_s.aln). */
ADM_C_PORT void adm_c_mark_quar(AdmStoreHandle *sh, AdmStore *other);
ADM_C_PORT int32_t adm_c_revoke_all(AdmDbHandle *h);
ADM_C_PORT int32_t adm_c_unmap(void *base, size_t n, uint64_t res, AdmStoreHandle *sh, AdmStore *other);
ADM_C_PORT int32_t adm_c_map(AdmDbHandle *h, const char *nm, uint64_t want, int64_t kind, int64_t ckpt, bool *did);
ADM_C_PORT void adm_c_drain_all(AdmShell *sh);
#define ADM_LEAF_WORDS                326

#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <stdatomic.h>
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
__attribute__((weak)) int64_t adm_vec_bind_incarnation_r1(int64_t h, int64_t inc_id) { (void)h; (void)inc_id; return ADM_ABI_ERR_VEC_STUB; }
__attribute__((weak)) int64_t adm_vec_reopen_ext_r1(int64_t h, const void *m, int64_t ml, int64_t t, void *d, int64_t c) { (void)h; (void)m; (void)ml; (void)t; (void)d; (void)c; return ADM_ABI_ERR_VEC_STUB; }
__attribute__((weak)) int64_t adm_vec_reopen_heap_r1(int64_t h, const void *m, int64_t ml, const void *r, int64_t rl, void *d, int64_t c) { (void)h; (void)m; (void)ml; (void)r; (void)rl; (void)d; (void)c; return ADM_ABI_ERR_VEC_STUB; }
__attribute__((weak)) int64_t adm_vec_rebuild_r1(int64_t h, int64_t sid, void *d, int64_t c) { (void)h; (void)sid; (void)d; (void)c; return ADM_ABI_ERR_VEC_STUB; }
__attribute__((weak)) int64_t adm_vec_drop_r1(int64_t h, int64_t sid, void *d, int64_t c) { (void)h; (void)sid; (void)d; (void)c; return ADM_ABI_ERR_VEC_STUB; }
__attribute__((weak)) int64_t adm_vec_export_r1(int64_t h, int64_t sid, void *d, int64_t c) { (void)h; (void)sid; (void)d; (void)c; return ADM_ABI_ERR_VEC_STUB; }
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
#define ADM_ADRS_CHUNK_CAP            65536u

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
extern int64_t adm_seal_sync_seal(int64_t h, int64_t dir, const void *req, int64_t req_len, void *dst, int64_t cap);
extern int64_t adm_seal_sync_open(int64_t h, int64_t exp_dir, const void *env, int64_t env_len, void *dst, int64_t cap);
#endif

#define ADM_CMD_EXEC_READ             5
#define ADM_CMD_GET_PK                6
#define ADM_CMD_RANGE_PK              7
#define ADM_CMD_SEAL_CALL             20
#define ADM_CMD_EXT_CALL              21

/* Unified synchronous request. Borrowed buffers remain valid until the owning thread replies. */
typedef int64_t (*AdmCallFn)(AdmShell *sh, void *arg);
typedef struct {
    int64_t op, h, len, cap, arg0;
    void *ptr, *dst;
    AdmCallFn fn;
} AdmRpc;
#if defined(__x86_64__) || defined(__i386__)
#define ADM_R1_SPIN_ITERS             512
#else
#define ADM_R1_SPIN_ITERS             16384
#endif

static inline void adm_cpu_pause(void) {
#if defined(__x86_64__) || defined(__i386__)
    __asm__ __volatile__("pause" ::: "memory");
#elif defined(__aarch64__) || defined(__arm__)
    __asm__ __volatile__("yield" ::: "memory");
#else
    atomic_signal_fence(memory_order_seq_cst);
#endif
}

#define ADM_MAX_LIVE_DBS              64u

/* ADMR status codes (lib/db_mobile/step_codec.aln). */
#define ADM_ADMR_STATUS_OK            0u

typedef enum AdmDbState { ADM_DB_LIVE = 0, ADM_DB_CLOSING = 1, ADM_DB_DRAINING = 2, ADM_DB_DRAINED = 3, ADM_DB_CLOSED = 4, ADM_DB_POISONED = 5 } AdmDbState;
typedef struct AdmObsSet { char (*items)[64]; uint32_t cnt, cap, *ht, ht_cap; } AdmObsSet;
typedef struct AdmMappedSegEntry { uint8_t map_kind; char name[96], stage_name[96]; int64_t sid; size_t byte_len; int64_t slot_tok; } AdmMappedSegEntry;
typedef struct AdmVecHeapEntry { int64_t sid; uint64_t retained_bytes; } AdmVecHeapEntry;

struct AdmDbHandle {
    AdmShell *shell; AdmStoreHandle store_h; int64_t engine_handle; uint64_t reserved_bytes;
    bool slot_reserved; _Atomic int32_t state; AdmDurabilityLostFn dur_lost_cb; void *dur_lost_ctx;
    uint32_t dur_cb_inflight; pthread_t dur_cb_tid; int32_t dur_mode;
    uint64_t active_log_seq, appended_lsn, flushed_lsn, tail, next_ckpt_id; char active_log_name[64];
    bool has_more_obsolete; AdmObsSet retry_obs; uint8_t *scratch_buf, *pending_pump_resp;
    size_t scratch_cap, pending_pump_len; bool sealed, scratch_sensitive; int64_t seal_kr;
    uint64_t manifest_gen, active_log_offset; uint8_t active_log_salt[ADM_SEAL_SALT_BYTES];
    struct AdmSealLogEntry { uint64_t seq; uint8_t salt[ADM_SEAL_SALT_BYTES]; uint64_t first_lsn, replay_end_lsn; } seal_logs[ADM_MAX_LOGS];
    uint32_t seal_log_count;
    bool mmap_active, vec_api_supported; int32_t mmap_override; uint64_t db_incarnation_tag, vec_import_seq;
    AdmMappedSegEntry *mapped_segs; uint32_t mapped_seg_cap; _Atomic uint32_t mapped_seg_count;
    AdmVecHeapEntry *vec_heap_sids; uint32_t vec_heap_count, vec_heap_cap;
    uint64_t vec_heap_retained_bytes, vec_heap_extra_reserved; _Atomic uint64_t ckpt_state;
    _Atomic bool ckpt_in_flight; int32_t open_verify, seg_format; uint16_t manifest_feat_flags;
    uint64_t next_log_seq, def_next_log_seq; bool open_end_deferred;
    void *lazy_adapt_base; size_t lazy_adapt_len; uint32_t lazy_adapt_reads;
    int64_t leaf_storage[ADM_LEAF_WORDS]; /* working storage of the operation modules, under op_mu */
    pthread_mutex_t op_mu;
};

_Static_assert(offsetof(AdmDbHandle, store_h) + offsetof(AdmStoreHandle, poisoned) == 425u && offsetof(AdmDbHandle, state) == 4764u &&
               offsetof(AdmDbHandle, pending_pump_len) - offsetof(AdmDbHandle, pending_pump_resp) == 16u &&
               offsetof(AdmDbHandle, scratch_sensitive) - offsetof(AdmDbHandle, pending_pump_resp) == 25u, "adm_core_leaf_s handle layout");
_Static_assert(sizeof(AdmStoreHandle) == 4736u && offsetof(AdmDbHandle, active_log_name) == 4848u && offsetof(AdmDbHandle, seal_logs) == 5040u &&
               offsetof(AdmDbHandle, ckpt_state) == 5888u && offsetof(AdmDbHandle, lazy_adapt_reads) == 5952u && offsetof(AdmDbHandle, op_mu) == 8568u,
               "adm_core_api_s handle layout");
_Static_assert(offsetof(AdmStoreHandle, enc_name) == 129u && offsetof(AdmStoreHandle, ed_id) == 370u && offsetof(AdmStoreHandle, ed_fd) == 428u &&
               offsetof(AdmStoreHandle, logs) == 1912u && sizeof(AdmLogLedger) == 40u && offsetof(AdmDbHandle, db_incarnation_tag) == 5824u &&
               offsetof(AdmDbHandle, mapped_segs) == 5840u && offsetof(AdmDbHandle, lazy_adapt_base) == 5936u, "adm_core_bridge_s layout");

struct AdmShell {
    AdmEngineOps ops;
    bool lib_inited, has_seal_ops, seal_lib_inited, seal_trapped, use_r1_direct, direct_caller_mode;
    AdmSealOps seal_ops;
    int32_t cached_profile_level; _Atomic bool mmap_enabled; pthread_t owner_tid;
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
    AdmRpc q;
    uint64_t process_mem_budget, runtime_overhead_bytes, bootstrap_allowance_bytes, destroy_allowance_bytes, default_heap_budget, reserved_bytes;
    uint32_t max_open_slots, reserved_slots; AdmDbHandle *live_dbs[ADM_MAX_LIVE_DBS]; pthread_t db_thread;
    bool thread_started, thread_running, shutdown_requested, trapped, q_has_req, q_has_rep;
    _Atomic uint32_t r1_req, r1_rep, r1_dead;
    int64_t q_rc;
    void *worker_cmd_ptr;
    uint8_t q_scratch[384];
    pthread_mutex_t adm_mu; char adm_pad[72 - sizeof(pthread_mutex_t)]; pthread_mutex_t q_mu; char q_pad[72 - sizeof(pthread_mutex_t)];
    pthread_cond_t adm_cv, q_cv_req, q_cv_rep; pthread_mutex_t call_mu;
    AdmStore store;
};

_Static_assert(offsetof(AdmShell, owner_tid) == 216u && offsetof(AdmShell, live_dbs) == 464u && offsetof(AdmShell, trapped) == 987u &&
               offsetof(AdmShell, adm_mu) == 1408u && offsetof(AdmShell, q_mu) == 1480u && offsetof(AdmShell, adm_cv) == 1552u &&
               offsetof(AdmShell, r1_load_ext) == 272u && offsetof(AdmShell, r1_close) == 336u, "Alien-S shell layout");

static int32_t seal_cleanup_db_handle(AdmDbHandle *db);

/* --------------------------------------------------------------------------
 * Minimal ADMR cursor & status mapping (ADMQ framing lives in adm_core_leaf_s.aln)
 * -------------------------------------------------------------------------- */

typedef struct AdmMvCur {
    const uint8_t *p;
    size_t len;
} AdmMvCur;

static bool parse_admr_header(const uint8_t *resp, size_t len, uint32_t *out_status, AdmMvCur *cur) {
    if (resp == NULL || out_status == NULL || cur == NULL || len < ADM_ADMP_MIN_BYTES || len > ADM_ADMR_MAX_BYTES) return false;
    int64_t st = 0;
    if (adm_s_admr_verify_hdr(resp, (int64_t)len, (int64_t)adm_crc32c(resp, len - 4u), &st) == 0) return false;
    *out_status = (uint32_t)st;
    cur->p = resp + 16;
    cur->len = len - 20u;
    return true;
}

static inline bool shell_check_direct_owner(const AdmShell *sh) {
    return sh == NULL || !sh->direct_caller_mode || pthread_equal(pthread_self(), sh->owner_tid);
}

/* --------------------------------------------------------------------------
 * Serve-loop 24-byte LE host queue callbacks (lib/db_mobile/ffi_serve_native.aln)
 * -------------------------------------------------------------------------- */

static void worker_cleanup_all_seal_keyrings(AdmShell *sh) {
    if (sh == NULL || !sh->has_seal_ops || sh->seal_ops.keyring_close == NULL) return;
    pthread_mutex_lock(&sh->adm_mu);
    for (size_t i = 0; i < ADM_MAX_LIVE_DBS; i++) {
        AdmDbHandle *db = sh->live_dbs[i];
        if (db != NULL && db->sealed && db->seal_kr > 0) {
            if (!sh->seal_trapped) (void)sh->seal_ops.keyring_close(db->seal_kr);
            db->seal_kr = 0; db->sealed = false; db->active_log_offset = 0u; db->seal_log_count = 0u;
            adm_seal_wipe_bytes(db->active_log_salt, sizeof(db->active_log_salt));
            adm_seal_wipe_bytes(db->seal_logs, sizeof(db->seal_logs));
        }
    }
    pthread_mutex_unlock(&sh->adm_mu);
}

/* Seal errors belong to the seal runtime, not the engine trap channel. */
static int64_t shell_exec_seal(AdmShell *sh, const AdmRpc *q) {
    int64_t rc = q->fn(sh, q->ptr);
    if (rc == 0 && sh->seal_ops.last_error && sh->seal_ops.last_error()) {
        sh->seal_trapped = true;
        return ADM_ABI_ERR_POISONED;
    }
    return rc;
}

/* Dispatch seal callbacks locally until a wire command or shutdown arrives. */
int32_t adm_host_wait_cmd(void *vctx, void *out_cmd_24b) {
    AdmShell *sh = (AdmShell *)vctx;
    if (sh == NULL || out_cmd_24b == NULL) return 0;
    pthread_mutex_lock(&sh->q_mu);
    const AdmRpc *q = &sh->q;
    for (;;) {
        while (!sh->q_has_req) pthread_cond_wait(&sh->q_cv_req, &sh->q_mu);
        sh->q_has_req = false;
        if (q->op != ADM_CMD_SEAL_CALL) break;
        pthread_mutex_unlock(&sh->q_mu);
        int64_t rc = shell_exec_seal(sh, q);
        pthread_mutex_lock(&sh->q_mu);
        sh->q_rc = rc;
        sh->q_has_rep = true;
        pthread_cond_signal(&sh->q_cv_rep);
    }
    bool run = q->op != ADM_CMD_SHUTDOWN;
    sh->worker_cmd_ptr = run ? q->ptr : NULL;
    if (run) {
        int64_t cv[] = { q->op, q->h, q->len, q->cap, q->arg0 };
        (void)adm_s_serve_pack_cmd(out_cmd_24b, 24, sh->q_scratch, sizeof(sh->q_scratch), cv, q->dst);
    }
    pthread_mutex_unlock(&sh->q_mu);
    return run;
}

void *adm_host_cmd_ptr(void *vctx) { return vctx ? ((AdmShell *)vctx)->worker_cmd_ptr : NULL; }
void *adm_host_cmd_scratch(void *vctx) { return vctx ? (void *)((AdmShell *)vctx)->q_scratch : NULL; }

int32_t adm_host_post_reply(void *vctx, int64_t rc) {
    AdmShell *sh = (AdmShell *)vctx;
    if (!sh) return -1;
    pthread_mutex_lock(&sh->q_mu);
    sh->q_rc = rc; sh->q_has_rep = true;
    pthread_cond_signal(&sh->q_cv_rep);
    pthread_mutex_unlock(&sh->q_mu);
    return 0;
}

/* Call the native ABI on the owning thread. PK arguments live through the synchronous handoff. */
static int64_t shell_dispatch_r1_op(AdmShell *sh, const AdmRpc *q) {
    switch (q->op) {
        case ADM_CMD_EXEC_READ: return sh->r1_exec_into(q->h, q->ptr, q->len, q->dst, q->cap);
        case ADM_CMD_GET_PK:
        case ADM_CMD_RANGE_PK: {
            const int64_t *a = q->ptr;
            if (q->op == ADM_CMD_GET_PK) return sh->r1_get_pk(q->h, a[0], a[1], q->dst, q->cap);
            return sh->r1_range_pk(q->h, a[0], a[1], a[2], a[3], q->dst, q->cap);
        }
        case ADM_CMD_OPEN: return sh->r1_open();
        case ADM_CMD_EXEC: return sh->r1_step(q->h, q->ptr, q->len);
        case ADM_CMD_READ: return sh->r1_read(q->h, q->ptr, q->len);
        case ADM_CMD_CLOSE: return sh->r1_close(q->h);
        case ADM_CMD_EXT_CALL: return q->fn(sh, q->ptr);
        case ADM_CMD_SEAL_CALL: return shell_exec_seal(sh, q);
        default: return ADM_ABI_ERR_RANGE;
    }
}

/* Classify the same trap sentinels for inline and worker calls. */
static bool shell_r1_trap(AdmShell *sh, const AdmRpc *q, int64_t *rc) {
    *rc = shell_dispatch_r1_op(sh, q);
    int64_t tv[] = { q->op, *rc, q->op != ADM_CMD_SEAL_CALL && sh->ops.last_error && sh->ops.last_error() };
    int64_t unused;
    return adm_s_classify_abi_reply(4, tv, &unused) != 0;
}

/* A sleeping peer advertises 2 before parking under q_mu. */
static void shell_r1_signal(AdmShell *sh, _Atomic uint32_t *word, pthread_cond_t *cv) {
    if (atomic_exchange_explicit(word, 1u, memory_order_acq_rel) != 2u) return;
    pthread_mutex_lock(&sh->q_mu);
    pthread_cond_signal(cv);
    pthread_mutex_unlock(&sh->q_mu);
}

/* Spin then park on either side of the single outstanding RPC. Only reply waits can stop on a trap. */
static void shell_r1_wait(AdmShell *sh, _Atomic uint32_t *word, pthread_cond_t *cv, bool interruptible) {
    for (int spin = 0; spin < ADM_R1_SPIN_ITERS; spin++) {
        if (atomic_load_explicit(word, memory_order_acquire) == 1u) return;
        adm_cpu_pause();
    }
    pthread_mutex_lock(&sh->q_mu);
    uint32_t expected = 0u;
    if (atomic_compare_exchange_strong_explicit(word, &expected, 2u, memory_order_acq_rel, memory_order_acquire)) {
        while (atomic_load_explicit(word, memory_order_acquire) == 2u &&
               (!interruptible || (!sh->trapped && sh->thread_running))) pthread_cond_wait(cv, &sh->q_mu);
    }
    pthread_mutex_unlock(&sh->q_mu);
}

/* call_mu excludes the next producer until this request has been consumed and answered. */
static bool db_r1_loop(AdmShell *sh) {
    for (;;) {
        shell_r1_wait(sh, &sh->r1_req, &sh->q_cv_req, false);
        atomic_store_explicit(&sh->r1_req, 0u, memory_order_relaxed);
        bool shut = sh->q.op == ADM_CMD_SHUTDOWN;
        sh->q_rc = 0;
        if (!shut && shell_r1_trap(sh, &sh->q, &sh->q_rc)) return true;
        shell_r1_signal(sh, &sh->r1_rep, &sh->q_cv_rep);
        if (shut) return false;
    }
}

/* Read the error channel before detach, but inspect serve-loop reply ownership only under q_mu. */
static void *db_thread_main(void *arg) {
    AdmShell *sh = arg;
    bool native = sh->use_r1_direct;
    int64_t rc = native ? 0 : sh->ops.serve_loop(sh);
    bool failed = native ? db_r1_loop(sh) : sh->ops.last_error && sh->ops.last_error();
    worker_cleanup_all_seal_keyrings(sh);
    if (sh->seal_lib_inited && sh->seal_ops.thread_detach != NULL) (void)sh->seal_ops.thread_detach();
    if (sh->ops.thread_detach != NULL) (void)sh->ops.thread_detach();
    pthread_mutex_lock(&sh->q_mu);
    if (adm_s_exit_trap(native, rc, failed, sh->shutdown_requested, sh->q_has_rep)) sh->trapped = true;
    sh->thread_running = false;
    if (native) {
        atomic_store_explicit(&sh->r1_dead, 1u, memory_order_release);
        atomic_store_explicit(&sh->r1_rep, 1u, memory_order_release);
    }
    pthread_cond_broadcast(&sh->q_cv_rep);
    pthread_mutex_unlock(&sh->q_mu);
    return NULL;
}

/* Section 8 memory and slot admission. */

static int32_t admit_reserve(AdmShell *sh, uint32_t slots, uint64_t bytes, uint64_t jetsam_bytes, bool check_jetsam) {
    pthread_mutex_lock(&sh->adm_mu);
    bool ok = adm_s_admit_check((int64_t)sh->reserved_slots, (int64_t)slots, (int64_t)sh->max_open_slots,
                                (int64_t)sh->reserved_bytes, (int64_t)bytes, (int64_t)sh->process_mem_budget) != 0 &&
              (!check_jetsam || jetsam_bytes <= adm_apple_proc_available_memory());
    if (ok) { sh->reserved_slots += slots; sh->reserved_bytes += bytes; }
    pthread_mutex_unlock(&sh->adm_mu);
    return ok ? ADM_OK : ADM_ERR_CAPACITY_EXCEEDED;
}

static void admit_release(AdmShell *sh, uint32_t slots, uint64_t bytes) {
    pthread_mutex_lock(&sh->adm_mu);
    sh->reserved_slots = (sh->reserved_slots >= slots) ? (sh->reserved_slots - slots) : 0u;
    sh->reserved_bytes = (sh->reserved_bytes >= bytes) ? (sh->reserved_bytes - bytes) : 0u;
    pthread_mutex_unlock(&sh->adm_mu);
}

/* The quarantine of adm_core_bridge_s.aln: the mutex initializer isn't zero everywhere, and Bionic would place mu at 16580. */
static struct { AdmQuarEntry rows[ADM_QUAR_CAP]; bool overflow; _Alignas(8) pthread_mutex_t mu; } g_unmap_quar = { .mu = PTHREAD_MUTEX_INITIALIZER };
_Static_assert(offsetof(__typeof__(g_unmap_quar), overflow) == 16576u && offsetof(__typeof__(g_unmap_quar), mu) == 16584u && _Alignof(__typeof__(g_unmap_quar)) >= 8u, "adm_core_bridge_s quarantine layout");
ADM_C_PORT void *adm_c_quarantine(void) { return &g_unmap_quar; }

/* The synchronous mmap callback borrows the caller's 96-byte generated import name. */
typedef struct { int64_t ids[2]; const char *name; } AdmVecPendingBind;
static _Thread_local AdmVecPendingBind g_vec_pending_bind;

int32_t adm_host_vec_consume_pending_bind(int64_t slot_tok, int64_t inc_id, const void *meta_ptr, int64_t meta_len) {
    const char *name = g_vec_pending_bind.name;
    /* One-use trusted binding: always clear on consume. */
    g_vec_pending_bind.name = NULL;
    return name && adm_s_vec_bind_check(g_vec_pending_bind.ids, (const uint8_t *)name, 96,
                                       slot_tok, inc_id, meta_ptr, meta_len);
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

/* Serialize each queued RPC through its reply. Drop the PK lock before draining, even on admission failure. */
static int32_t shell_rpc(AdmShell *sh, const AdmRpc *q, pthread_mutex_t *release_mu, int64_t *out_rc) {
    bool local = sh->direct_caller_mode, worker = !local && sh->use_r1_direct;
    bool serve = !local && !worker, owner = shell_check_direct_owner(sh);
    bool sealing = q->op == ADM_CMD_SEAL_CALL;
    if (!local) pthread_mutex_lock(&sh->call_mu);
    if (serve) pthread_mutex_lock(&sh->q_mu);
    bool down = worker ? atomic_load_explicit(&sh->r1_dead, memory_order_acquire) != 0 : owner && !sh->thread_running;
    int seal = sealing && owner ? (sh->has_seal_ops ? sh->seal_trapped : -1) : 0;
    int32_t st = (int32_t)adm_s_rpc_plan(q->op, local ? 0 : worker ? 1 : 2, seal, down,
                                         owner && !worker && sh->trapped, owner);
    bool sent = st >= 0;
    int64_t rc = 0;
    if (sent && local) {
        bool trapped = shell_r1_trap(sh, q, &rc);
        if (trapped) {
            sh->trapped = true;
            sh->thread_running = false;
            atomic_store_explicit(&sh->r1_dead, 1u, memory_order_release);
        }
        st = (int32_t)adm_s_rpc_plan(q->op, 3, sealing && sh->seal_trapped, 0, trapped, 1);
    } else if (sent) {
        sh->q = *q;
        if (q->op == ADM_CMD_SHUTDOWN) sh->shutdown_requested = true;
        if (worker) {
            atomic_store_explicit(&sh->r1_rep, 0u, memory_order_relaxed);
            shell_r1_signal(sh, &sh->r1_req, &sh->q_cv_req);
            shell_r1_wait(sh, &sh->r1_rep, &sh->q_cv_rep, st != 0);
            pthread_mutex_lock(&sh->q_mu);
        } else shell_q_dispatch_and_wait_locked(sh);
        down = worker ? atomic_load_explicit(&sh->r1_dead, memory_order_acquire) != 0 : !sh->q_has_rep;
        st = (int32_t)adm_s_rpc_plan(q->op, 3, sealing && sh->seal_trapped, down, sh->trapped, 1);
        rc = sh->q_rc;
    }
    if (serve || (worker && sent)) pthread_mutex_unlock(&sh->q_mu);
    if (!local) pthread_mutex_unlock(&sh->call_mu);
    if (release_mu) pthread_mutex_unlock(release_mu);
    if (sent && st != ADM_OK) adm_c_drain_all(sh);
    if (st == ADM_OK && out_rc) *out_rc = rc;
    return st;
}

/* Call an external registration or vector callback at zero engine FFI depth. */
ADM_C_PORT int32_t adm_c_callback(AdmShell *sh, AdmCallFn fn, void *arg, int64_t *out_rc) {
    if (!sh || !fn) return ADM_ERR_UNSUPPORTED_PLATFORM;
    return shell_rpc(sh, &(AdmRpc){ .op = ADM_CMD_EXT_CALL, .ptr = arg, .fn = fn }, NULL, out_rc);
}

/* The engine's external byte ranges for adm_core_bridge_s.aln, which may not name an alien_* symbol. */
ADM_C_PORT int64_t adm_c_ext_bytes(int64_t op, uint64_t a, uint64_t b, uint64_t c, uint64_t *res) {
#ifndef ADM_NO_NATIVE_ENGINE
    switch (op) {
        case 0: return alien_ext_bytes_va_reserve(a, res);
        case 1: return alien_ext_bytes_va_release(a);
        case 2: return alien_ext_bytes_va_quarantine_raw(a, b, c);
        case 3: return alien_ext_bytes_register((const void *)(uintptr_t)a, (size_t)b, c, ADM_EXT_BYTES_UNMAP_MUNMAP, *res);
        case 4: return alien_ext_bytes_force_revoke_tag(a, ADM_EXT_BYTES_REVOKE_QUAR);
        case 5: return alien_ext_bytes_unpin((int64_t)a);
        default: return alien_ext_bytes_revoke((int64_t)a);
    }
#else
    (void)a; (void)b; (void)c; (void)res;
    return op < 4 ? -1 : 0;
#endif
}

static void clear_pending_pump_resp(AdmDbHandle *h) {
    if (h->scratch_sensitive) adm_seal_wipe_bytes(h->pending_pump_resp, h->pending_pump_len);
    free(h->pending_pump_resp);
    h->pending_pump_resp = NULL;
    h->pending_pump_len = 0u;
}

/* Failed open and final close both own the entire handle. Sensitivity outlives the keyring. */
static void db_free_handle(AdmDbHandle *db) {
    pthread_mutex_destroy(&db->op_mu);
    if (db->scratch_sensitive) adm_seal_wipe_bytes(db->scratch_buf, db->scratch_cap);
    free(db->scratch_buf);
    clear_pending_pump_resp(db);
    free(db->mapped_segs);
    free(db->vec_heap_sids);
    adm_s_retry_free((uint8_t *)db);
    free(db);
}

_Static_assert(sizeof(AdmMappedSegEntry) == 224u && offsetof(AdmMappedSegEntry, name) == 1u &&
               offsetof(AdmMappedSegEntry, stage_name) == 97u && offsetof(AdmMappedSegEntry, sid) == 200u &&
               offsetof(AdmMappedSegEntry, byte_len) == 208u && offsetof(AdmMappedSegEntry, slot_tok) == 216u,
               "AdmMappedSegEntry layout");

/* Shared teardown of handle mappings, vector heap, store FDs, and memory reservation (caller holds db->op_mu). */
static int32_t db_teardown_resources_locked(AdmDbHandle *db, bool do_force_revoke, bool do_seal_cleanup) {
    AdmShell *sh = db->shell;
    int32_t rst = ADM_OK;
    if (do_force_revoke) {
        rst = adm_c_revoke_all(db);
    } else if (atomic_load_explicit(&db->mapped_seg_count, memory_order_acquire) > 0u || db->db_incarnation_tag != 0u) {
        adm_c_mark_quar(&db->store_h, &sh->store);
        rst = ADM_ERR_UNMAP_FAILED;
    }
    if (db->vec_heap_extra_reserved) admit_release(sh, 0u, db->vec_heap_extra_reserved);
    db->vec_heap_extra_reserved = 0;
    db->vec_heap_retained_bytes = 0;
    db->vec_heap_count = 0;
    if (do_seal_cleanup) (void)seal_cleanup_db_handle(db);
    adm_store_handle_close(&db->store_h);
    if (db->slot_reserved || db->reserved_bytes > 0u) {
        admit_release(sh, db->slot_reserved ? 1u : 0u, db->reserved_bytes);
        db->slot_reserved = false; db->reserved_bytes = 0u;
    }
    return rst;
}

/* Shape the native fused execute/read request without a second read round trip. */
static __attribute__((noinline)) int32_t shell_exec_read(AdmShell *sh, int64_t h, const uint8_t *req,
                                                         size_t n, uint8_t *dst, size_t cap, int64_t *rc) {
    AdmRpc q = { ADM_CMD_EXEC_READ, h, (int64_t)n, (int64_t)cap, 0, (void *)(uintptr_t)req, dst, NULL };
    return shell_rpc(sh, &q, NULL, rc);
}

/* The same simple commands run through either engine transport. */
static __attribute__((noinline)) int32_t shell_call_cmd(AdmShell *sh, int64_t op, int64_t h,
                                                        void *ptr, int64_t len, int64_t *rc) {
    return shell_rpc(sh, &(AdmRpc){ .op = op, .h = h, .ptr = ptr, .len = len }, NULL, rc);
}

static int32_t db_ensure_scratch_cap(AdmDbHandle *db, size_t need) {
    if (db->scratch_cap >= need) return ADM_OK;
    uint8_t *next = db->scratch_sensitive ? malloc(need) : realloc(db->scratch_buf, need);
    if (!next) return ADM_ERR_CAPACITY_EXCEEDED;
    if (db->scratch_sensitive) {
        adm_seal_wipe_bytes(db->scratch_buf, db->scratch_cap);
        free(db->scratch_buf);
    }
    db->scratch_buf = next;
    db->scratch_cap = need;
    return ADM_OK;
}

/* Owned replies may grow in place. Never let realloc discard sensitive scratch without wiping. */
static uint8_t *engine_buf(AdmDbHandle *db, uint8_t *owned, size_t need) {
    if (!db) return realloc(owned, need);
    return db_ensure_scratch_cap(db, need) == ADM_OK ? db->scratch_buf : NULL;
}

/* One EXEC per request. Only a fused short reply or a serve-loop hint needs a separate READ. */
static int32_t engine_exec_and_read_impl(AdmShell *sh, AdmDbHandle *db, int64_t eh, const uint8_t *req,
                                         size_t n, uint8_t **out_buf, size_t *out_len) {
    *out_buf = NULL;
    *out_len = 0;
    uint8_t *buf = NULL;
    bool fused = sh->use_r1_direct && (db || sh->r1_exec_into);
    int64_t got = 0, cap = 0, st;
    if (fused) {
        cap = adm_s_exec_plan(0, n, 0, db != NULL);
        buf = engine_buf(db, NULL, cap);
        if (!buf) return ADM_ERR_CAPACITY_EXCEEDED;
        if (db) cap = (int64_t)db->scratch_cap;
        st = shell_exec_read(sh, eh, req, n, buf, cap, &got);
    } else st = shell_call_cmd(sh, ADM_CMD_EXEC, eh, (void *)(uintptr_t)req, n, &got);
    if (!st) st = adm_s_exec_plan(fused ? 2 : 1, got, cap, db != NULL);
    if (st > 0) {
        cap = fused ? st : got;
        uint8_t *next = engine_buf(db, buf, st);
        if (!next) st = ADM_ERR_CAPACITY_EXCEEDED;
        else {
            buf = next;
            st = shell_call_cmd(sh, ADM_CMD_READ, eh, buf, cap, &got);
            if (!st) st = adm_s_exec_plan(3, got, cap, 0);
        }
    }
    if (st && !db) free(buf);
    if (!st) {
        *out_buf = buf;
        *out_len = (size_t)got;
    }
    return (int32_t)st;
}

/* Initialize the mutexes and conditions, or destroy them. True iff all are initialized. */
static bool shell_sync(AdmShell *sh, bool start) {
    pthread_mutex_t *mu[] = { &sh->adm_mu, &sh->call_mu, &sh->q_mu };
    pthread_cond_t *cv[] = { &sh->adm_cv, &sh->q_cv_req, &sh->q_cv_rep };
    int m = start ? 0 : 3, c = m;
    while (start && m < 3 && pthread_mutex_init(mu[m], NULL) == 0) m++;
    while (start && m == 3 && c < 3 && pthread_cond_init(cv[c], NULL) == 0) c++;
    if (start && c == 3) return true;
    while (c > 0) pthread_cond_destroy(cv[--c]);
    while (m > 0) pthread_mutex_destroy(mu[--m]);
    return false;
}

/* A runtime never starts again once shut down, so all outlive the last shell. They end on unload, as their TLS keys name
 * destructors in this code, but not in a forked child (its copy of a runtime lock may stay held) or while a shell lives.
 * This thread may be attached. */
static pid_t adm_pid;
static _Atomic int adm_shells;
__attribute__((constructor)) static void adm_load(void) { adm_pid = getpid(); }
__attribute__((destructor)) static void adm_unload(void) {
    if (adm_pid != getpid() || adm_shells) return;
#ifndef ADM_NO_NATIVE_ENGINE
    (void)alien_lib_thread_detach(); (void)alien_lib_shutdown();
#endif
#ifdef ADM_HAS_SEAL
    (void)adm_seal_alien_lib_thread_detach(); (void)adm_seal_alien_lib_shutdown();
#endif
}

static int32_t shell_create_internal(const AdmConfig *cfg, const AdmEngineOps *ops,
                                     bool direct_caller, AdmShell **out_shell) {
    if (cfg == NULL || cfg->root_dir == NULL || cfg->root_dir[0] == '\0' ||
        cfg->reserved != 0u || out_shell == NULL) return ADM_ERR_BAD_ARG;
    *out_shell = NULL;
    AdmShell *sh = calloc(1u, sizeof(*sh));
    if (!sh) return ADM_ERR_CAPACITY_EXCEEDED;
    int32_t st = (int32_t)adm_store_init(&sh->store, cfg->root_dir, cfg->container_dir);
    if (st != ADM_OK) { free(sh); return st; }

    int64_t bi[3] = { (int64_t)cfg->process_budget_bytes, (int64_t)cfg->max_open_slots,
                      (int64_t)(sizeof(sh->store.data_quar) + sizeof(sh->store.intent_quar)) }, bo[6] = {0};
    (void)adm_s_core_policy(0, bi, bo);
    sh->process_mem_budget = (uint64_t)bo[0]; sh->max_open_slots = (uint32_t)bo[1];
    sh->runtime_overhead_bytes = (uint64_t)bo[2]; sh->bootstrap_allowance_bytes = (uint64_t)bo[3];
    sh->destroy_allowance_bytes = (uint64_t)bo[4]; sh->default_heap_budget = (uint64_t)bo[5];

    if (ops != NULL) { sh->ops = *ops; atomic_init(&sh->mmap_enabled, false); }
    else {
#ifndef ADM_NO_NATIVE_ENGINE
        sh->ops = (AdmEngineOps){ alien_lib_init, alien_lib_thread_detach, NULL, alien_last_error, adm_profile_level, adm_serve_loop };
        sh->r1_open = adm_open_r1; sh->r1_step = adm_step_r1; sh->r1_read = adm_read_r1;
        sh->r1_exec_into = adm_exec_into_r1; sh->r1_get_pk = adm_get_r1; sh->r1_range_pk = adm_range_r1;
        sh->r1_load_ext = adm_load_ext_r1; sh->r1_ckpt_attach_ext = adm_ckpt_attach_ext_r1;
        sh->r1_vec_bind_inc = adm_vec_bind_incarnation_r1; sh->r1_vec_reopen_ext = adm_vec_reopen_ext_r1;
        sh->r1_vec_reopen_heap = adm_vec_reopen_heap_r1; sh->r1_vec_rebuild = adm_vec_rebuild_r1;
        sh->r1_vec_drop = adm_vec_drop_r1; sh->r1_vec_export = adm_vec_export_r1; sh->r1_close = adm_close_r1;
        sh->use_r1_direct = true; sh->direct_caller_mode = direct_caller;
        atomic_init(&sh->mmap_enabled, true); sh->owner_tid = pthread_self();
#else
        (void)direct_caller; adm_store_destroy(&sh->store); free(sh); return ADM_ERR_UNSUPPORTED_PLATFORM;
#endif
    }
    if (!shell_sync(sh, true)) { adm_store_destroy(&sh->store); free(sh); return ADM_ERR_IO; }
    adm_shells++;
    if (sh->ops.lib_init != NULL && sh->ops.lib_init() != 0) goto fail;
    sh->lib_inited = sh->ops.lib_init != NULL;
#ifdef ADM_HAS_SEAL
    sh->seal_ops = (AdmSealOps){
        adm_seal_alien_lib_init, adm_seal_alien_lib_thread_detach, NULL, adm_seal_alien_last_error,
        adm_seal_is_sealed_manifest, adm_seal_is_sealed_magic, adm_seal_keyring_open, adm_seal_keyring_close,
        adm_seal_manifest_seal, adm_seal_manifest_select_open, adm_seal_segment_seal, adm_seal_segment_open,
        adm_seal_log_header_seal, adm_seal_log_header_open, adm_seal_log_frame_seal, adm_seal_log_frame_open,
        adm_seal_log_unseal, adm_seal_sync_seal, adm_seal_sync_open
    };
    sh->has_seal_ops = true;
    if (adm_seal_alien_lib_init() != 0) goto fail;
    sh->seal_lib_inited = true;
#endif
    /* While any thread has a pending engine error, this call attaches the caller, which only a direct shell wants. */
    sh->cached_profile_level = (sh->ops.profile_level != NULL) ? (int32_t)sh->ops.profile_level() : -1;
    if (!sh->direct_caller_mode && sh->ops.thread_detach != NULL) (void)sh->ops.thread_detach();
    if (sh->direct_caller_mode || sh->use_r1_direct || sh->ops.serve_loop != NULL) {
        atomic_init(&sh->r1_req, 0u); atomic_init(&sh->r1_rep, 0u); atomic_init(&sh->r1_dead, 0u);
        sh->thread_running = true;
        if (sh->direct_caller_mode) { int64_t wh = sh->r1_open(); if (wh > 0) (void)sh->r1_close(wh); }
        else if (pthread_create(&sh->db_thread, NULL, db_thread_main, sh) != 0) goto fail;
        sh->thread_started = true;
    }
    *out_shell = sh; return ADM_OK;
fail:
    (void)adm_shell_destroy(sh); return ADM_ERR_IO;
}

int32_t adm_shell_create_with_ops(const AdmConfig *cfg, const AdmEngineOps *ops, AdmShell **out_shell) { return shell_create_internal(cfg, ops, false, out_shell); }
int32_t adm_shell_create(const AdmConfig *cfg, AdmShell **out_shell) { return shell_create_internal(cfg, NULL, false, out_shell); }
int32_t adm_shell_create_direct(const AdmConfig *cfg, AdmShell **out_shell) { return shell_create_internal(cfg, NULL, true, out_shell); }

/* Shut down and join the worker only after all live handles are gone. */
int32_t adm_shell_destroy(AdmShell *shell) {
    if (!shell) return ADM_ERR_BAD_ARG;
    if (!shell_check_direct_owner(shell)) return ADM_ERR_LOCKED;
    pthread_mutex_lock(&shell->adm_mu);
    bool any_live = adm_s_ptr_table_op((uint8_t *)shell->live_dbs, (int64_t)sizeof(shell->live_dbs), 0, 0) != 0;
    pthread_mutex_unlock(&shell->adm_mu);
    if (any_live) return ADM_ERR_LOCKED;

    int32_t err = ADM_OK;
    if (shell->thread_started && !shell->direct_caller_mode) {
        pthread_mutex_lock(&shell->q_mu);
        bool can_shut = shell->thread_running && !shell->trapped;
        pthread_mutex_unlock(&shell->q_mu);
        if (can_shut) err = shell_call_cmd(shell, ADM_CMD_SHUTDOWN, 0, NULL, 0, NULL);
        pthread_join(shell->db_thread, NULL);
    }
    /* The thread stays attached while another direct shell has open handles. */
    if (shell->seal_lib_inited) {
        if (shell->direct_caller_mode && shell->seal_ops.thread_detach != NULL) (void)shell->seal_ops.thread_detach();
        if (shell->seal_ops.lib_shutdown != NULL && shell->seal_ops.lib_shutdown() != 0) err = ADM_ERR_IO;
    }
    if (shell->lib_inited) {
        if (shell->ops.thread_detach != NULL) (void)shell->ops.thread_detach();
        if (shell->ops.lib_shutdown != NULL && shell->ops.lib_shutdown() != 0) err = ADM_ERR_IO;
    }
    (void)shell_sync(shell, false);
    adm_store_destroy(&shell->store); free(shell); adm_shells--;
    return err;
}

int32_t adm_shell_detect_class(const AdmShell *shell, int32_t *out_class) {
    if (shell == NULL || out_class == NULL) return ADM_ERR_BAD_ARG;
    *out_class = (int32_t)adm_store_detect_class(&((AdmShell *)(uintptr_t)shell)->store); return ADM_OK;
}
int32_t adm_shell_free_space(const AdmShell *shell, uint64_t *out_bytes) {
    if (shell == NULL || out_bytes == NULL) return ADM_ERR_BAD_ARG;
    *out_bytes = adm_store_free_space(&((AdmShell *)(uintptr_t)shell)->store); return ADM_OK;
}
int32_t adm_shell_random_bytes(void *out_buf, size_t len) { return (int32_t)adm_store_random_bytes((uint8_t *)out_buf, len); }
int32_t adm_shell_boot_id(const AdmShell *shell, char *out_buf, size_t cap, int32_t *out_known) {
    if (shell == NULL || out_buf == NULL || cap == 0u || out_known == NULL) return ADM_ERR_BAD_ARG;
    *out_known = adm_store_boot_id(&shell->store, out_buf, cap); return ADM_OK;
}
AdmStore *adm_shell_store(AdmShell *shell) { return (shell != NULL) ? &shell->store : NULL; }
static uint64_t shell_reserved(const AdmShell *shell, bool bytes) {
    if (!shell) return 0u;
    AdmShell *msh = (AdmShell *)(uintptr_t)shell; pthread_mutex_lock(&msh->adm_mu);
    uint64_t v = bytes ? msh->reserved_bytes : msh->reserved_slots; pthread_mutex_unlock(&msh->adm_mu); return v;
}
uint64_t adm_shell_reserved_bytes(const AdmShell *shell) { return shell_reserved(shell, true); }
uint32_t adm_shell_reserved_slots(const AdmShell *shell) { return (uint32_t)shell_reserved(shell, false); }

/* ADME v1 seal helpers (opt-in via AdmSealOps / -DADM_HAS_SEAL). */

_Static_assert(sizeof(void *) == 8u && sizeof(long) == 8u && sizeof(off_t) >= 8u &&
               _Generic(((AdmMappedSegEntry *)0)->sid, int64_t: 1, default: 0) == 1 &&
               _Generic(((AdmMappedSegEntry *)0)->byte_len, size_t: 1, default: 0) == 1 &&
               _Generic(((AdmMappedSegEntry *)0)->slot_tok, int64_t: 1, default: 0) == 1 &&
               _Generic(((AdmVecHeapEntry *)0)->sid, int64_t: 1, default: 0) == 1 &&
               _Generic(((AdmVecHeapEntry *)0)->retained_bytes, uint64_t: 1, default: 0) == 1,
               "Mapped segment layout, LP64 & signedness");
_Static_assert(sizeof(((AdmDbHandle *)0)->ckpt_state) == 8u &&
               _Alignof(_Atomic uint64_t) >= 8u && ATOMIC_LLONG_LOCK_FREE == 2 &&
               (offsetof(AdmDbHandle, ckpt_state) & 7u) == 0u, "AdmDbHandle.ckpt_state atomic alignment");

int32_t adm_shell_set_mmap_enabled(AdmShell *shell, bool enabled) {
    if (!shell) return ADM_ERR_BAD_ARG;
    atomic_store_explicit(&shell->mmap_enabled, (shell->use_r1_direct && enabled), memory_order_release); return ADM_OK;
}
bool adm_shell_mmap_enabled(const AdmShell *shell) { return (shell != NULL) ? atomic_load_explicit(&shell->mmap_enabled, memory_order_acquire) : false; }
void adm_db_request_ckpt_cancel(AdmDbHandle *h) { if (h != NULL) (void)adm_s_ckpt_state_op((uint8_t *)&h->ckpt_state, 8, 4); }
uint32_t adm_db_mapped_segment_count(const AdmDbHandle *h) { return (h != NULL) ? atomic_load_explicit(&h->mapped_seg_count, memory_order_acquire) : 0u; }

/* Single-thread routed seal operation wrappers (H1 / M2 / Sol #11 / #15). */
typedef struct {
    int64_t h; int64_t i0; int64_t i1;
    const void *in; int64_t in_len;
    void *dst; int64_t cap;
    int kind; int64_t rc; /* kind: 0..9=buf ops, 10=kr_open, 11=kr_close; rc: callback result on ADM_OK */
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
        case 10: return sh->seal_ops.keyring_open(a->in, a->in_len, a->dst, a->cap, a->i0, (const void *)(uintptr_t)a->h, a->i1);
        case 11: return sh->seal_ops.keyring_close(a->h);
        default: return ADM_ABI_ERR_RANGE;
    }
}

/* Run a seal callback on the owning thread. Callers own the argument block, so this frame holds only the RPC. */
static __attribute__((noinline)) int32_t seal_call_buf(AdmShell *sh, SealArgBufOp *a) {
    if (!sh) return ADM_ERR_BAD_ARG;
    AdmRpc q = { .op = ADM_CMD_SEAL_CALL, .ptr = a, .fn = seal_cb_buf_op };
    int32_t st = shell_rpc(sh, &q, NULL, &a->rc);
    return st ? st : (int32_t)adm_s_seal_reply(a->kind, a->rc, a->cap);
}

static int32_t seal_op_keyring_open(AdmShell *sh, const AdmSealKeyConfig *cfg, int64_t *out_kr) {
    SealArgBufOp a = { (int64_t)(uintptr_t)cfg->dek_sync, cfg->group_id, cfg->dek_sync_len, cfg->db_id,
                       cfg->db_id_len, (void *)(uintptr_t)cfg->dek_atrest, cfg->dek_atrest_len, 10, 0 };
    int32_t st = seal_call_buf(sh, &a);
    if (!st) *out_kr = a.rc;
    return st;
}

static int32_t seal_op_keyring_close(AdmShell *sh, int64_t kr) {
    return seal_call_buf(sh, &(SealArgBufOp){ kr, 0, 0, NULL, 0, NULL, 0, 11, 0 });
}

static int32_t seal_cleanup_db_handle(AdmDbHandle *db) {
    if (!db) return ADM_OK;
    int32_t err = ADM_OK;
    if (db->sealed && db->seal_kr > 0 && db->shell != NULL && db->shell->has_seal_ops &&
        db->shell->seal_ops.keyring_close != NULL) {
        err = seal_op_keyring_close(db->shell, db->seal_kr);
    }
    if (!err || err == ADM_ERR_UNKNOWN_OUTCOME || err == ADM_ERR_POISONED) db->seal_kr = 0;
    if (!db->seal_kr) db->sealed = false;
    db->active_log_offset = 0u;
    adm_seal_wipe_bytes(db->active_log_salt, sizeof(db->active_log_salt));
    adm_seal_wipe_bytes(db->seal_logs, sizeof(db->seal_logs));
    db->seal_log_count = 0u;
    return err;
}

_Static_assert(sizeof(((AdmDbHandle *)0)->seal_logs) == 768u &&
               sizeof(struct AdmSealLogEntry) == 48u &&
               offsetof(struct AdmSealLogEntry, seq) == 0u &&
               offsetof(struct AdmSealLogEntry, salt) == 8u &&
               sizeof(((struct AdmSealLogEntry *)0)->salt) == 24u &&
               offsetof(struct AdmSealLogEntry, first_lsn) == 32u &&
               offsetof(struct AdmSealLogEntry, replay_end_lsn) == 40u, "seal_logs layout");

static int32_t seal_random_nonzero_salt(uint8_t out_salt[ADM_SEAL_SALT_BYTES]) {
    for (int tries = 0; tries < 8; tries++) {
        int32_t st = adm_shell_random_bytes(out_salt, ADM_SEAL_SALT_BYTES);
        if (st != ADM_OK) return st;
        if (adm_s_bytes_any_nonzero(out_salt, ADM_SEAL_SALT_BYTES) != 0) return ADM_OK;
    }
    return ADM_ERR_IO;
}

static bool seal_alloc_pair(size_t rlen, size_t dcap, uint8_t **req, uint8_t **dst) {
    *req = malloc(rlen);
    *dst = (*req != NULL) ? malloc(dcap) : NULL;
    if (*req != NULL && *dst != NULL) return true;
    free(*req); free(*dst); *req = *dst = NULL;
    return false;
}

static int32_t seal_manifest_alloc(AdmShell *sh, int64_t kr, const uint8_t *unsealed_64k,
                                   const uint8_t *pairs_32b, uint32_t log_cnt, uint8_t **out_sealed) {
    int64_t pv[3] = { log_cnt }, po[3] = {0};
    uint8_t msalt[ADM_SEAL_SALT_BYTES], *req = NULL, *dst = NULL;
    if (adm_s_seal_io_plan(0, pv, po) != 0) return ADM_ERR_BAD_ARG;
    int32_t st = seal_random_nonzero_salt(msalt);
    if (st != ADM_OK) return st;
    if (!seal_alloc_pair((size_t)po[0], (size_t)po[1], &req, &dst)) { adm_seal_wipe_bytes(msalt, sizeof(msalt)); return ADM_ERR_CAPACITY_EXCEEDED; }
    if (adm_s_seal_pack_req(req, po[0], 2, pv, msalt, ADM_SEAL_SALT_BYTES) != 28) st = ADM_ERR_BAD_ARG;
    else {
        if (po[2] > 0) memcpy(req + 28u, pairs_32b, (size_t)po[2]);
        memcpy(req + 28u + (size_t)po[2], unsealed_64k, ADM_ADMN_SLOT_BYTES);
        st = seal_call_buf(sh, &(SealArgBufOp){ kr, 0, 0, req, po[0], dst, po[1], 0, 0 });
    }
    adm_seal_wipe_bytes(msalt, sizeof(msalt)); adm_seal_wipe_bytes(req, (size_t)po[0]); free(req);
    if (st != ADM_OK) { free(dst); return st; }
    *out_sealed = dst; return ADM_OK;
}

static int32_t seal_segment_alloc(AdmShell *sh, int64_t kr, int64_t seg_kind, const char *fname,
                                  const uint8_t *raw_adms, size_t raw_len, uint8_t **out_sealed, size_t *out_len) {
    size_t flen = strlen(fname);
    int64_t pv[3] = { seg_kind, (int64_t)raw_len, (int64_t)flen }, po[3] = {0};
    uint8_t ssalt[ADM_SEAL_SALT_BYTES], *req = NULL, *dst = NULL;
    if (adm_s_seal_io_plan(1, pv, po) != 0) return ADM_ERR_BAD_ARG;
    int32_t st = seal_random_nonzero_salt(ssalt);
    if (st != ADM_OK) return st;
    if (!seal_alloc_pair((size_t)po[0], (size_t)po[1], &req, &dst)) { adm_seal_wipe_bytes(ssalt, sizeof(ssalt)); return ADM_ERR_CAPACITY_EXCEEDED; }
    (void)adm_s_seal_pack_seg_hdr(req, po[0], ssalt, ADM_SEAL_SALT_BYTES, (const uint8_t *)fname, (int64_t)flen);
    if (raw_len > 0u) memcpy(req + (size_t)po[2], raw_adms, raw_len);
    SealArgBufOp a = { kr, seg_kind, 0, req, po[0], dst, po[1], 2, 0 };
    st = seal_call_buf(sh, &a);
    adm_seal_wipe_bytes(ssalt, sizeof(ssalt)); adm_seal_wipe_bytes(req, (size_t)po[0]); free(req);
    if (st != ADM_OK) { free(dst); return st; }
    *out_sealed = dst; *out_len = (size_t)a.rc; return ADM_OK;
}

static int32_t seal_open_segment_from_file(AdmShell *sh, AdmStoreHandle *store_h, int64_t kr, int64_t exp_kind,
                                           const char *fname, uint64_t fsz, bool exact_len,
                                           uint8_t **out_pt, size_t *out_len) {
    if (exp_kind < ADM_SEG_KIND_GENESIS || exp_kind > ADM_SEG_KIND_VECTOR || fsz > ADM_ADME_MAX_SEG_BYTES) {
        return ADM_ERR_CORRUPT;
    }
    size_t flen = strlen(fname), req_cap = 4u + flen + (size_t)(fsz > 0u ? fsz : 1u), got = 0u;
    uint8_t *req = malloc(req_cap);
    if (!req) return ADM_ERR_CAPACITY_EXCEEDED;
    int32_t st = (int32_t)adm_store_handle_read_file(store_h, fname, 0u, req + 4u + flen, (size_t)fsz, &got);
    if (st != ADM_OK || (exact_len && got != (size_t)fsz)) { free(req); return (st != ADM_OK) ? st : ADM_ERR_CORRUPT; }
    (void)adm_s_seal_pack_seg_hdr(req, (int64_t)req_cap, NULL, 0, (const uint8_t *)fname, (int64_t)flen);
    size_t out_cap = (got > 0u) ? got : 1024u;
    uint8_t *dst = malloc(out_cap);
    if (dst == NULL) { free(req); return ADM_ERR_CAPACITY_EXCEEDED; }
    SealArgBufOp a = { kr, exp_kind, 0, req, (int64_t)(4u + flen + got), dst, (int64_t)out_cap, 3, 0 };
    st = seal_call_buf(sh, &a);
    free(req);
    if (st != ADM_OK) { adm_seal_wipe_bytes(dst, out_cap); free(dst); return st; }
    *out_pt = dst; *out_len = (size_t)a.rc;
    return ADM_OK;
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
        int64_t gkind = adm_s_admn_seg_meta_and_seal(2, gen_p, (int64_t)gen_n, NULL, 0, NULL);
        if (gkind == 0) gkind = ADM_SEG_KIND_GENESIS;
        st = seal_segment_alloc(shell, kr, gkind, "genesis.adms", gen_p, gen_n, out_gen, out_gen_len);
    }
    if (st == ADM_OK) {
        uint64_t first_lsn = (log1_n >= ADM_ADML_HEADER_BYTES) ? adm_get_le64(log1_p + 24u) : 1u;
        SealArgBufOp a = { kr, 1, (int64_t)first_lsn, log1_salt, sizeof(log1_salt), out_log1, ADM_ADME_LOG_HEADER_BYTES, 4, 0 };
        st = seal_call_buf(shell, &a);
        if (st == ADM_OK && a.rc != (int64_t)ADM_ADME_LOG_HEADER_BYTES) st = ADM_ERR_CORRUPT;
    }
    if (st == ADM_OK) {
        uint8_t pair1[32];
        st = (adm_s_seal_pack_req(pair1, 32, 3, NULL, log1_salt, ADM_SEAL_SALT_BYTES) == 32)
                 ? seal_manifest_alloc(shell, kr, m0_p, pair1, 1u, out_man0)
                 : ADM_ERR_CORRUPT;
        adm_seal_wipe_bytes(pair1, sizeof(pair1));
    }
    adm_seal_wipe_bytes(log1_salt, sizeof(log1_salt));
    int32_t cst = seal_op_keyring_close(shell, kr);
    if (st == ADM_OK && cst != ADM_OK) st = cst;
    return st;
}

/* --------------------------------------------------------------------------
 * Database creation: engine OP-CREATE validation first, then S4 storage (H2)
 * -------------------------------------------------------------------------- */

/* Use a temporary engine handle to validate creation before publishing the edition. */
static int32_t adm_db_create_impl(AdmShell *shell, const char *db_name, int32_t dur_mode,
                                  uint64_t heap_budget, const AdmSealKeyConfig *seal_cfg,
                                  const uint8_t *create_req, size_t create_req_len, uint8_t *resp_buf,
                                  size_t resp_cap, size_t *out_resp_len) {
    int64_t cv[5] = { 2, dur_mode, (int64_t)create_req_len, resp_buf != NULL, (int64_t)resp_cap };
    if (shell == NULL || db_name == NULL || !adm_raw_name_valid(db_name) || create_req == NULL ||
        out_resp_len == NULL || adm_s_core_op_plan(5, NULL, 0, cv, NULL) != 0) return ADM_ERR_BAD_ARG;
    *out_resp_len = 0u;
    if (!shell_check_direct_owner(shell)) return ADM_ERR_LOCKED;
    if (!shell->thread_started) return ADM_ERR_UNSUPPORTED_PLATFORM;
    if (seal_cfg != NULL && !shell->has_seal_ops) return ADM_ERR_UNSUPPORTED_PROFILE;
    /* The leaf reads the config itself. adm_abi.aln pins its eight words. */
    if (seal_cfg != NULL && adm_s_seal_key_cfg_check((const int64_t *)(const void *)seal_cfg) != 0) return ADM_ERR_BAD_ARG;

    int64_t ch_in[4] = { (int64_t)heap_budget, (int64_t)shell->default_heap_budget,
                         (int64_t)shell->runtime_overhead_bytes, (int64_t)shell->bootstrap_allowance_bytes };
    int64_t ch_out = 0;
    if (adm_s_core_policy(1, ch_in, &ch_out) == 0) return ADM_ERR_CAPACITY_EXCEEDED;
    uint64_t charge = (uint64_t)ch_out;
    int32_t st = admit_reserve(shell, 1u, charge, charge, true);
    if (st != ADM_OK) return st;
    int64_t tmp_h = 0;
    st = shell_call_cmd(shell, ADM_CMD_OPEN, 0, NULL, 0, &tmp_h);
    if (st != ADM_OK || tmp_h < 1) { admit_release(shell, 1u, charge); return (st != ADM_OK) ? st : adm_hc_map_abi_err(tmp_h); }

    uint8_t *admr = NULL, *sealed_gen = NULL, *sealed_man0 = NULL, sealed_log1[ADM_ADME_LOG_HEADER_BYTES];
    size_t admr_len = 0u, sealed_gen_len = 0u;
    st = engine_exec_and_read_impl(shell, NULL, tmp_h, create_req, create_req_len, &admr, &admr_len);
    (void)shell_call_cmd(shell, ADM_CMD_CLOSE, tmp_h, NULL, 0, NULL);
    if (st != ADM_OK) { admit_release(shell, 1u, charge); return st; }

    uint32_t admr_status = 999u; AdmMvCur cur = {0}; AdmSlotHeader shdr = {0}; AdmCreateFiles cf = {0}; int64_t cfv[6] = {0};
    if (!parse_admr_header(admr, admr_len, &admr_status, &cur)) st = ADM_ERR_BAD_RECORD;
    else if (admr_status != ADM_ADMR_STATUS_OK) {
        if (resp_buf != NULL && admr_len <= resp_cap) { memcpy(resp_buf, admr, admr_len); *out_resp_len = admr_len; }
        st = adm_s_map_status(0, admr_status);
    } else if (adm_s_parse_create_resp(cur.p, (int64_t)cur.len, cfv) == 0 ||
               adm_admn_slot_header(cur.p + (size_t)cfv[4], (size_t)cfv[5], &shdr) != ADM_OK ||
               shdr.heap_budget < 1 || shdr.dur_mode != (uint8_t)dur_mode) {
        st = ADM_ERR_BAD_RECORD;
    } else {
        cf = (AdmCreateFiles){ cur.p + (size_t)cfv[0], (size_t)cfv[1], cur.p + (size_t)cfv[2], (size_t)cfv[3], cur.p + (size_t)cfv[4], (size_t)cfv[5] };
    }
    if (st == ADM_OK && seal_cfg != NULL) {
        st = seal_create_artifacts(shell, seal_cfg, cf.genesis, cf.genesis_len, cf.log1_hdr, cf.log1_hdr_len, cf.manifest0,
                                   &sealed_gen, &sealed_gen_len, sealed_log1, &sealed_man0);
        if (st == ADM_OK) cf = (AdmCreateFiles){ sealed_gen, sealed_gen_len, sealed_log1, sizeof(sealed_log1), sealed_man0, ADM_ADMN_SLOT_BYTES };
    }
    if (st == ADM_OK && (st = (int32_t)adm_store_create_edition(&shell->store, db_name, shdr.dur_mode, shdr.dur_class,
                                                                (uint64_t)shdr.heap_budget, &cf, NULL, 0u)) == ADM_OK) {
        *out_resp_len = admr_len;
        if (resp_buf != NULL) { if (admr_len > resp_cap) st = ADM_ERR_CAPACITY_EXCEEDED; else memcpy(resp_buf, admr, admr_len); }
    }
    free(sealed_gen); free(sealed_man0); free(admr); admit_release(shell, 1u, charge);
    return st;
}

int32_t adm_db_create(AdmShell *shell, const char *db_name, int32_t dur_mode, uint64_t heap_budget,
                      const uint8_t *create_req, size_t create_req_len, uint8_t *resp_buf,
                      size_t resp_cap, size_t *out_resp_len) {
    return adm_db_create_impl(shell, db_name, dur_mode, heap_budget, NULL, create_req, create_req_len, resp_buf, resp_cap, out_resp_len);
}
int32_t adm_db_create_sealed(AdmShell *shell, const char *db_name, int32_t dur_mode, uint64_t heap_budget,
                             const AdmSealKeyConfig *seal_cfg, const uint8_t *create_req,
                             size_t create_req_len, uint8_t *resp_buf, size_t resp_cap, size_t *out_resp_len) {
    return (seal_cfg == NULL) ? ADM_ERR_BAD_ARG
        : adm_db_create_impl(shell, db_name, dur_mode, heap_budget, seal_cfg, create_req, create_req_len, resp_buf, resp_cap, out_resp_len);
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

/* Retry interrupted reads. Negative offset means use the fd's current position. */
static ssize_t read_retry(int fd, void *buf, size_t n, off_t off) {
    ssize_t r;
    do {
        r = off < 0 ? read(fd, buf, n) : pread(fd, buf, n, off);
    } while (r < 0 && errno == EINTR);
    return r;
}

/* Read exactly n bytes. A zero-byte probe is kept separate from an empty span. */
static bool read_exact_fd(int fd, uint8_t *buf, size_t n, off_t off) {
    while (n) {
        ssize_t r = read_retry(fd, buf, n, off);
        if (r <= 0) return false;
        buf += r;
        n -= (size_t)r;
        if (off >= 0) off += r;
    }
    return true;
}

/* Execute one adm_s_ckpt_rb_walk request rq[0..7) over fd and slots sl[0..4) = {hdr[80], chunk[64 KiB],
 * footer[4116], tail[4]}; the walker (adm_core_s.aln) re-validates every span against its slot capacity. */
static int64_t ckpt_rb_exec(int fd, const int64_t *rq, uint8_t *const *sl, int64_t *ws) {
    int64_t op = rq[0], s = rq[1], a = rq[2], n = rq[3];
    if (op == 5) { /* EOF probe at file offset a >= 0 (slot unused). */
        uint8_t extra;
        return read_retry(fd, &extra, 1u, (off_t)a) == 0;
    }
    if ((uint64_t)s > 3u || sl[s] == NULL) return -1;
    if (op == 4) /* ADRS v2 step in slot 1: rq[2..7) = {mode, off, n0, n1, io}, io span ws[io..io+6) of ws[0..32). */
        return read_exact_fd(fd, sl[1], (size_t)(rq[4] + rq[5]), (off_t)n) &&
               adm_s_adrs_verify_step(a, sl[1], rq[4], sl[1] + rq[4], rq[5], ws + rq[6]) == 1;
    if (op == 0) return read_exact_fd(fd, sl[s], (size_t)n, (off_t)a);
    if (op == 1) return (int64_t)adm_crc32c_update((uint32_t)rq[4], sl[s] + a, (size_t)n);
    return (op == 2) ? adm_s_validate_adms_hdr(sl[0], 80, rq[4], rq[5], rq[6], (uint64_t *)&ws[39])
                     : adm_s_validate_adms_v2_footer(sl[2], n, rq[4]);
}

/* Unsealed checkpoint readback over a fresh O_NOFOLLOW fd: the Typed Alien-S walker adm_s_ckpt_rb_walk owns the
 * stat preflight, ADMS v1/v2 header + CRC32C chunk/footer/block plan, ADRS v2 walk, and trailing EOF probe.
 * The 64 KiB chunk slot is allocated lazily on the first slot-1 request (after stat + header validation). */
static int32_t verify_unsealed_ckpt_readback(AdmStoreHandle *sh, const char *seg_name,
                                             int32_t exp_kind, uint32_t exp_fmt,
                                             uint64_t exp_len, uint32_t exp_crc) {
    if (sh == NULL || sh->ed_fd < 0 || seg_name == NULL) return ADM_ERR_CORRUPT;
    int fd = openat(sh->ed_fd, seg_name, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK);
    if (fd < 0) return ADM_ERR_CORRUPT;
    struct stat st;
    uint8_t hdr[80], footer[4116], tail[4], *sl[4] = { hdr, NULL, footer, tail };
    int64_t ws[48] = { [33] = exp_kind, [34] = (int64_t)exp_fmt, [35] = (int64_t)exp_len, [36] = (int64_t)exp_crc };
    int64_t rq[7] = { 0 }, rc = 1, k = -1;
    int32_t res = ADM_ERR_CORRUPT;
    if (fstat(fd, &st) == 0) {
        ws[37] = S_ISREG(st.st_mode); ws[38] = (int64_t)st.st_size;
        while ((k = adm_s_ckpt_rb_walk(ws, rc, rq, footer, (int64_t)sizeof(footer), tail, (int64_t)sizeof(tail))) == 1) {
            if ((rq[0] == 4 || rq[1] == 1) && sl[1] == NULL && (sl[1] = malloc(ADM_ADRS_CHUNK_CAP)) == NULL) {
                res = ADM_ERR_CAPACITY_EXCEEDED; break;
            }
            rc = ckpt_rb_exec(fd, rq, sl, ws);
        }
    }
    if (k == 0) res = ADM_OK;
    free(sl[1]); (void)close(fd);
    return res;
}

/* The C side of the operation modules in adm_s/: what its modules ask of the engine RPC, the seal library and the shell. Bodies stay
 * in the functions above; these only name them for the linker. */
ADM_C_PORT int32_t adm_c_send(AdmDbHandle *h, const uint8_t *req, size_t n, int64_t own, int64_t r[5]) {
    uint8_t *buf = NULL; size_t len = 0u; uint32_t status = 999u; AdmMvCur cur = {0};
    int32_t st = engine_exec_and_read_impl(h->shell, own ? NULL : h, h->engine_handle, req, n, &buf, &len);
    if (st == ADM_OK && !parse_admr_header(buf, len, &status, &cur)) st = ADM_ERR_BAD_RECORD;
    r[0] = (int64_t)(uintptr_t)buf; r[1] = (int64_t)len; r[2] = status; r[3] = (int64_t)(uintptr_t)cur.p; r[4] = (int64_t)cur.len;
    return st;
}
ADM_C_PORT int32_t adm_c_call(AdmShell *sh, int64_t op, int64_t eh, void *p, int64_t n, int64_t *rc) { return shell_call_cmd(sh, op, eh, p, n, rc); }
ADM_C_PORT int32_t adm_c_exec(AdmDbHandle *h, const uint8_t *req, size_t n, uint8_t *dst, size_t cap, int64_t *rc) { return shell_exec_read(h->shell, h->engine_handle, req, n, dst, cap, rc); }
ADM_C_PORT int32_t adm_c_pk(AdmDbHandle *h, int64_t range, int64_t *args, uint8_t *buf, int64_t *rc, pthread_mutex_t *mu, int64_t cap) {
    return shell_rpc(h->shell, &(AdmRpc){ .op = range ? ADM_CMD_RANGE_PK : ADM_CMD_GET_PK, .h = h->engine_handle, .ptr = args, .dst = buf, .cap = cap }, mu, rc);
}
ADM_C_PORT int32_t adm_c_seal(AdmShell *sh, SealArgBufOp *a) { return seal_call_buf(sh, a); }
ADM_C_PORT int32_t adm_c_salt(uint8_t *out) { return seal_random_nonzero_salt(out); }
ADM_C_PORT void adm_c_clear_pending(AdmDbHandle *h) { clear_pending_pump_resp(h); }
ADM_C_PORT int32_t adm_c_reserve(AdmShell *sh, int64_t slots, uint64_t n) { return admit_reserve(sh, (uint32_t)slots, n, 0u, false); }
ADM_C_PORT void adm_c_release(AdmShell *sh, int64_t slots, uint64_t n) { admit_release(sh, (uint32_t)slots, n); }
ADM_C_PORT int32_t adm_c_scratch(AdmDbHandle *h, size_t need) { return db_ensure_scratch_cap(h, need); }
ADM_C_PORT int32_t adm_c_seal_manifest(AdmDbHandle *h, const uint8_t *man, const uint8_t *pairs, int64_t cnt, uint8_t **out) { return seal_manifest_alloc(h->shell, h->seal_kr, man, pairs, (uint32_t)cnt, out); }
ADM_C_PORT int32_t adm_c_seal_segment(AdmDbHandle *h, int64_t kind, const char *nm, const uint8_t *p, size_t n, uint8_t **out) { return seal_segment_alloc(h->shell, h->seal_kr, kind, nm, p, n, out, (size_t *)(out + 1)); }
ADM_C_PORT int32_t adm_c_open_segment(AdmDbHandle *h, int64_t kind, const char *nm, uint64_t n, uint8_t **out, size_t *len) { return seal_open_segment_from_file(h->shell, &h->store_h, h->seal_kr, kind, nm, n, true, out, len); }
ADM_C_PORT int32_t adm_c_readback(AdmDbHandle *h, const char *nm, int64_t kind, int64_t fmt, uint64_t n, int64_t crc) { return verify_unsealed_ckpt_readback(&h->store_h, nm, (int32_t)kind, (uint32_t)fmt, n, (uint32_t)crc); }
ADM_C_PORT void adm_c_flushed_hook(AdmDbHandle *h, const char *nm) {
#ifdef ADM_ENABLE_TEST_HOOKS
    if (g_ckpt_post_flush_hook != NULL) g_ckpt_post_flush_hook(h, nm, g_ckpt_post_flush_ctx);
#else
    (void)h; (void)nm;
#endif
}
ADM_C_PORT int32_t adm_c_teardown(AdmDbHandle *h, int64_t how) { return db_teardown_resources_locked(h, (how & 1) != 0, (how & 2) != 0); }
ADM_C_PORT int32_t adm_c_seal_close(AdmDbHandle *h) { return seal_cleanup_db_handle(h); }
ADM_C_PORT void adm_c_free_handle(AdmDbHandle *h) { db_free_handle(h); }

/* The same for opens in adm_core_open_vec_s.aln and vectors in adm_core_vec_s.aln: new handles, engine calls, and the mappings of segments and vector files. */
ADM_C_PORT int32_t adm_c_new_handle(AdmShell *sh, AdmDbHandle **out) {
    static _Atomic uint64_t next_tag = 2u;
    pthread_mutexattr_t attr;
    AdmDbHandle *db = calloc(1u, sizeof(*db));
    if (db == NULL) return ADM_ERR_CAPACITY_EXCEEDED;
    int bad = pthread_mutexattr_init(&attr);
    if (!bad) {
        (void)pthread_mutexattr_settype(&attr, PTHREAD_MUTEX_RECURSIVE);
        bad = pthread_mutex_init(&db->op_mu, &attr);
        (void)pthread_mutexattr_destroy(&attr);
    }
    if (bad) { free(db); return ADM_ERR_IO; }
    db->shell = sh;
    db->db_incarnation_tag = atomic_fetch_add_explicit(&next_tag, 1u, memory_order_relaxed);
    *out = db;
    return ADM_OK;
}
ADM_C_PORT int32_t adm_c_vec_call(AdmShell *sh, int64_t op, int64_t eh, void *p, int64_t n, void *meta, int64_t meta_n, int64_t arg, int64_t *rc) {
    return shell_rpc(sh, &(AdmRpc){ op, eh, n, meta_n, arg, p, meta, NULL }, NULL, rc);
}
ADM_C_PORT int32_t adm_c_admit(AdmShell *sh, int64_t slots, uint64_t n, uint64_t jetsam) { return admit_reserve(sh, (uint32_t)slots, n, jetsam, true); }
ADM_C_PORT int32_t adm_c_map_segment(AdmDbHandle *h, const char *nm, uint64_t n, int64_t kind, bool *did) {
#ifdef ADM_ENABLE_TEST_HOOKS
    const char *env = getenv("ADM_BENCH_MADV_RANDOM");
    if ((kind & 0xff) == ADM_SEG_KIND_ROWS && env != NULL && env[0] == '1') kind |= ADM_MMAP_FLAG_RANDOM;
#endif
    return adm_c_map(h, nm, n, kind, 0, did);
}
ADM_C_PORT int32_t adm_c_load_segment(AdmDbHandle *h, int64_t kind, const char *nm, uint64_t n, uint8_t **out, size_t *len) { return seal_open_segment_from_file(h->shell, &h->store_h, h->seal_kr, kind, nm, n, false, out, len); }
/* Map the n bytes of fd and register them: r = {token, whether the heap should take over}. */
ADM_C_PORT int32_t adm_c_vec_map(AdmDbHandle *h, int fd, uint64_t n, int64_t r[2]) {
#ifndef ADM_NO_NATIVE_ENGINE
    uint64_t res_id = 0u;
    int flags = MAP_PRIVATE;
#ifdef MAP_POPULATE
    flags |= MAP_POPULATE;
#endif
    r[1] = 1;
    if (alien_ext_bytes_va_reserve(n, &res_id) != 0) return ADM_ERR_CAPACITY_EXCEEDED;
    void *base = mmap(NULL, (size_t)n, PROT_READ, flags, fd, 0);
    if (base == MAP_FAILED) {
        r[1] = errno == ENOMEM;
        (void)alien_ext_bytes_va_release(res_id);
        return r[1] ? ADM_ERR_CAPACITY_EXCEEDED : ADM_ERR_IO;
    }
    (void)madvise(base, (size_t)n, MADV_NORMAL);
    r[0] = alien_ext_bytes_register(base, (size_t)n, h->db_incarnation_tag, ADM_EXT_BYTES_UNMAP_MUNMAP, res_id);
    int32_t st = r[0] > 0 ? ADM_OK : adm_c_unmap(base, (size_t)n, res_id, &h->store_h, &h->shell->store);
    r[1] = st == ADM_ERR_CAPACITY_EXCEEDED;
    return st;
#else
    (void)h; (void)fd; (void)n; (void)r;
    return ADM_ERR_UNSUPPORTED_PLATFORM;
#endif
}
ADM_C_PORT void adm_c_vec_bind(int64_t tok, int64_t inc, const char *nm) { g_vec_pending_bind = (AdmVecPendingBind){ { tok, inc }, nm }; }
ADM_C_PORT int32_t adm_c_read_all(int fd, uint8_t *p, size_t n) { uint8_t extra; return read_exact_fd(fd, p, n, -1) && read_retry(fd, &extra, 1u, -1) == 0; }
