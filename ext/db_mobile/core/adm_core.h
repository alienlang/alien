/*
 * AlienDB Mobile Native C11 Core: Public C API contract.
 *
 * Manages the dedicated DB serve-loop thread (lib/db_mobile/ffi_serve_native.aln),
 * section 8 memory/slot admission, section 9 trap drain, POSIX S1-S10 storage
 * lifecycle, full bounded engine create/open recovery, and AlienTouch bridge
 * hint validation (section 10).
 *
 * Shared ABI consumed directly by Android JNI (ext/db_mobile/android/adm_jni.c),
 * iOS/macOS Swift (ext/db_mobile/ios/Sources/AlienDBMobile/), and native C11 tests.
 */
#ifndef ADM_CORE_H
#define ADM_CORE_H

#include "adm_store.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct AdmShell AdmShell;
typedef struct AdmDbHandle AdmDbHandle;
typedef AdmDbHandle AdmDb;

/* Callback invoked when flushing unconfirmed log frames fails (normal/full mode). */
typedef void (*AdmDurabilityLostFn)(void *user_ctx, uint64_t from_lsn, uint64_t to_lsn);

/* Callback invoked by AlienTouch touch.bridge.db.v1 hint emission (section 10). */
typedef void (*AdmLiveHintFn)(void *user_ctx, const char *store_id, const char *query_tag, uint64_t generation);

/* Shell configuration (zero-initialized numeric fields take safe defaults). */
typedef struct AdmConfig {
    const char *root_dir;
    const char *container_dir;
    uint64_t process_budget_bytes;     /* default: 64 MiB */
    uint32_t max_open_slots;           /* default: 8 (clamped to <= 64) */
    uint32_t reserved;                 /* must be 0 */
} AdmConfig;

/* Optional engine vtable (NULL uses the linked profile_*_native.o symbols). */
typedef struct AdmEngineOps {
    int32_t (*lib_init)(void);
    int32_t (*thread_detach)(void);
    int32_t (*lib_shutdown)(void);     /* optional, once per shell */
    const char *(*last_error)(void);
    int64_t (*profile_level)(void);
    int64_t (*serve_loop)(void *ctx);
} AdmEngineOps;

/* Opt-in ADME v1 sealing key configuration (caller should wipe copies with adm_seal_wipe_bytes). */
typedef struct AdmSealKeyConfig {
    const uint8_t *db_id;          /* 32 non-zero bytes */
    size_t         db_id_len;
    const uint8_t *dek_atrest;     /* 32 non-zero bytes */
    size_t         dek_atrest_len;
    uint64_t       group_id;       /* >= 1 when dek_sync != NULL, else 0 */
    const uint8_t *dek_sync;       /* optional 32 non-zero bytes (NULL for at-rest only) */
    size_t         dek_sync_len;
    uint64_t       min_generation; /* optional rollback floor (0 = none) */
} AdmSealKeyConfig;

/* Pluggable ADME v1 seal vtable (defaults to linked profile_seal_native.o when built with -DADM_HAS_SEAL). */
typedef struct AdmSealOps {
    int32_t (*lib_init)(void);
    int32_t (*thread_detach)(void);
    int32_t (*lib_shutdown)(void);
    const char *(*last_error)(void);
    int64_t (*is_sealed_manifest)(const void *ptr, int64_t n);
    int64_t (*is_sealed_magic)(const void *ptr, int64_t n);
    int64_t (*keyring_open)(const void *did, int64_t did_len, const void *ar, int64_t ar_len,
                            int64_t gid, const void *sy, int64_t sy_len);
    int64_t (*keyring_close)(int64_t h);
    int64_t (*manifest_seal)(int64_t h, const void *req, int64_t req_len, void *dst, int64_t cap);
    int64_t (*manifest_select_open)(int64_t h, int64_t min_gen, const void *req, int64_t req_len,
                                    void *dst, int64_t cap);
    int64_t (*segment_seal)(int64_t h, int64_t seg_kind, const void *req, int64_t req_len, void *dst, int64_t cap);
    int64_t (*segment_open)(int64_t h, int64_t exp_kind, const void *req, int64_t req_len, void *dst, int64_t cap);
    int64_t (*log_header_seal)(int64_t h, int64_t seq, int64_t first_lsn, const void *salt, void *dst, int64_t cap);
    int64_t (*log_header_open)(int64_t h, const void *raw, int64_t raw_len, void *dst, int64_t cap);
    int64_t (*log_frame_seal)(int64_t h, const void *req, int64_t req_len, void *dst, int64_t cap);
    int64_t (*log_frame_open)(int64_t h, const void *req, int64_t req_len, void *dst, int64_t cap);
    int64_t (*log_unseal)(int64_t h, const void *req, int64_t req_len, void *dst, int64_t cap);
    int64_t (*sync_seal)(int64_t h, int64_t dir, const void *req, int64_t req_len, void *dst, int64_t cap);
    int64_t (*sync_open)(int64_t h, int64_t exp_dir, const void *env, int64_t env_len, void *dst, int64_t cap);
} AdmSealOps;

/* Optional database open options (zero-initialized defaults: mmap follows shell default, no SearchDefs). */
typedef struct AdmOpenOpts {
    int32_t require_writable;
    int32_t mmap_override; /* 0 (or -1) = shell default, 1 = force on, 2 = force off (R1 direct only) */
    const uint8_t *open_defs_mv; /* optional encoded ADMP MvList of SearchDefs for OP-OPEN-DEFS */
    size_t open_defs_mv_len;
} AdmOpenOpts;

/* Version/size-tagged open options V2 for ADMS v2 lazy-block verification and opt-in v2 emission. */
#define ADM_OPEN_OPTS_V2_VERSION    2u
#define ADM_OPEN_VERIFY_DEFAULT     0
#define ADM_OPEN_VERIFY_FULL        1
#define ADM_OPEN_VERIFY_LAZY_BLOCK  2
#define ADM_OPEN_VERIFY_RESCUE      3 /* read-only up to the first gap in the logs, see docs/db-mobile.md */

typedef struct AdmOpenOptsV2 {
    uint32_t struct_size;          /* MUST equal sizeof(AdmOpenOptsV2) */
    uint32_t abi_version;          /* MUST equal ADM_OPEN_OPTS_V2_VERSION (2) */
    int32_t require_writable;
    int32_t mmap_override;         /* 0 (or -1) = shell default, 1 = force on, 2 = force off (R1 direct only) */
    const uint8_t *open_defs_mv;   /* optional encoded ADMP MvList of SearchDefs for OP-OPEN-DEFS */
    size_t open_defs_mv_len;
    int32_t open_verify;           /* 0=default(full), 1=full, 2=lazy-block (ADMS v2 ROWS only), 3=rescue */
    int32_t seg_format_override;   /* 0=default(v1), 1=v1, 2=opt-in ADMS v2 ROWS */
} AdmOpenOptsV2;

/* Shell lifecycle and host queries. A process may create and destroy any number of shells and have several at once.
 * Destroying a direct shell gives ADM_OK even if its thread detaches only with another direct shell. The engine and seal
 * runtimes stay until unload: a symbol table that can grow and a thread-local key each, a heap per living thread that
 * called, and 512 KiB of address space for seal keys. Unload only when all shells and all other such threads are gone.
 * exit() with a live shell closes nothing, so its databases recover as after a crash. A fork() child must not unload or use
 * its parent's shells. It may create its own if no other thread was in a call. */
int32_t adm_shell_create(const AdmConfig *cfg, AdmShell **out_shell);
int32_t adm_shell_create_direct(const AdmConfig *cfg, AdmShell **out_shell);
int32_t adm_shell_create_with_ops(const AdmConfig *cfg, const AdmEngineOps *ops, AdmShell **out_shell);
int32_t adm_shell_set_seal_ops(AdmShell *shell, const AdmSealOps *seal_ops);
int32_t adm_shell_set_mmap_enabled(AdmShell *shell, bool enabled);
bool adm_shell_mmap_enabled(const AdmShell *shell);
int32_t adm_shell_destroy(AdmShell *shell);
int32_t adm_shell_detect_class(const AdmShell *shell, int32_t *out_class);
int32_t adm_shell_free_space(const AdmShell *shell, uint64_t *out_bytes);
int32_t adm_shell_random_bytes(void *out_buf, size_t len);
int32_t adm_shell_boot_id(const AdmShell *shell, char *out_buf, size_t cap, int32_t *out_known);
AdmStore *adm_shell_store(AdmShell *shell);
uint64_t adm_shell_reserved_bytes(const AdmShell *shell);
uint32_t adm_shell_reserved_slots(const AdmShell *shell);

/* Database lifecycle, bounded create/open recovery, and raw ADMQ/ADMR execution. */
int32_t adm_db_create(AdmShell *shell, const char *db_name, int32_t dur_mode, uint64_t heap_budget,
                      const uint8_t *create_req, size_t create_req_len, uint8_t *resp_buf,
                      size_t resp_cap, size_t *out_resp_len);
int32_t adm_db_create_sealed(AdmShell *shell, const char *db_name, int32_t dur_mode, uint64_t heap_budget,
                             const AdmSealKeyConfig *seal_cfg, const uint8_t *create_req,
                             size_t create_req_len, uint8_t *resp_buf, size_t resp_cap,
                             size_t *out_resp_len);
int32_t adm_db_open(AdmShell *shell, const char *db_name, int32_t require_writable,
                    AdmDbHandle **out_handle, int32_t *out_writable, int32_t *out_dur_degraded);
int32_t adm_db_open_with_opts(AdmShell *shell, const char *db_name, const AdmOpenOpts *opts,
                              AdmDbHandle **out_handle, int32_t *out_writable, int32_t *out_dur_degraded);
int32_t adm_db_open_with_opts2(AdmShell *shell, const char *db_name, const AdmOpenOptsV2 *opts,
                               AdmDbHandle **out_handle, int32_t *out_writable, int32_t *out_dur_degraded);
int32_t adm_db_open_sealed_with_opts2(AdmShell *shell, const char *db_name, const AdmOpenOptsV2 *opts,
                                      const AdmSealKeyConfig *seal_cfg /* or NULL */, AdmDbHandle **out_handle,
                                      int32_t *out_writable, int32_t *out_dur_degraded);
int32_t adm_db_set_seg_format(AdmDbHandle *h, int32_t seg_format);
int32_t adm_db_open_sealed(AdmShell *shell, const char *db_name, int32_t require_writable,
                           const AdmSealKeyConfig *seal_cfg, AdmDbHandle **out_handle,
                           int32_t *out_writable, int32_t *out_dur_degraded);
void adm_db_request_ckpt_cancel(AdmDbHandle *h);
uint32_t adm_db_mapped_segment_count(const AdmDbHandle *h);
int32_t adm_db_manifest_generation(AdmDbHandle *h, uint64_t *out_gen);
int32_t adm_db_sync_seal(AdmDbHandle *h, int32_t direction, const uint8_t *raw_admc, size_t raw_admc_len,
                         uint8_t *out_env, size_t out_cap, size_t *out_len);
int32_t adm_db_sync_open(AdmDbHandle *h, int32_t expected_dir, const uint8_t *sealed_env,
                         size_t sealed_len, uint8_t *out_admc, size_t out_cap, size_t *out_len);
int32_t adm_db_sync_step_sealed(AdmDbHandle *h, int32_t role, const char *peer_id,
                                const uint8_t *in_sealed_env, size_t in_sealed_len,
                                int64_t pt_ms, int64_t max_resp_rows,
                                uint8_t *out_sealed_buf, size_t out_sealed_cap, size_t *out_sealed_len,
                                int32_t *out_kind_or_changed, int32_t *out_skew);
int32_t adm_db_sync_pass_sealed(AdmDbHandle *h, const char *peer_id, int64_t pass_id, int64_t budget_rts,
                                uint8_t *out_sealed_buf, size_t out_sealed_cap, size_t *out_sealed_len,
                                int32_t *out_kind, int32_t *out_skew);
int32_t adm_db_exec_raw(AdmDbHandle *h, const uint8_t *req_buf, size_t req_len, uint8_t *resp_buf,
                        size_t resp_cap, size_t *out_resp_len);
int32_t adm_db_get_pk(AdmDbHandle *h, int64_t tid, int64_t pk, uint8_t *out_buf, size_t out_cap, size_t *out_len);
int32_t adm_db_range_pk(AdmDbHandle *h, int64_t tid, int64_t lo, int64_t hi, int64_t limit,
                        uint8_t *out_buf, size_t out_cap, size_t *out_len);
int32_t adm_db_write_raw(AdmDbHandle *h, const uint8_t *write_req_buf, size_t write_req_len,
                         int32_t explicit_flush, uint8_t *resp_buf, size_t resp_cap,
                         size_t *out_resp_len);
int32_t adm_db_flush(AdmDbHandle *h, uint64_t *out_flushed_lsn);
int32_t adm_db_maintain_checkpoint(AdmDbHandle *h, uint8_t *resp_buf, size_t resp_cap, size_t *out_resp_len);
int32_t adm_db_sync_step_durable(AdmDbHandle *h, const uint8_t *req_buf, size_t req_len,
                                 uint8_t *resp_buf, size_t resp_cap, size_t *out_resp_len);
int32_t adm_db_read_response(AdmDbHandle *h, uint8_t *resp_buf, size_t resp_cap, size_t *out_resp_len);
int32_t adm_db_set_durability_lost_cb(AdmDbHandle *h, AdmDurabilityLostFn cb, void *user_ctx);
/* Standalone ADMH v1 vector import flags & caller preconditions (Addendum section 2.5).
 *
 * Lifetime & safety preconditions:
 * - ADM_VEC_IMPORT_COPY_ON_MUTABLE (0): copies the source into a private mode-0400 file under
 *   `<edition_dir>/vec_staging/`. Rejected with ADM_ERR_BAD_ARG on read-only and sealed handles
 *   before creating `vec_staging/` or any file.
 * - ADM_VEC_IMPORT_INPLACE_IMMUTABLE (1): maps the caller's file in place without copying.
 *   CALLER PRECONDITION: the mapped inode MUST remain finalized, write-closed, and unmodified
 *   (never truncated or rewritten; truncating an attached mapping can raise SIGBUS) for the
 *   entire lifetime of the attachment (until replace, rebuild, drop, or handle close). The
 *   engine NEVER unlinks a caller-owned INPLACE_IMMUTABLE inode.
 * - ADM_VEC_IMPORT_CERTIFY_LANES (2): may be ORed with 0 or 1 to certify all vector lanes and
 *   CSR edges upfront on open. Unknown bits fail closed with ADM_ERR_BAD_ARG.
 * - Stable-ancestry & temp-entry preconditions: for the duration of `adm_db_vec_reopen_file`
 *   and `adm_db_vec_export_file`, the caller MUST NOT rename directories into or out of the
 *   target parent directory's ancestry and MUST NOT tamper with or swap temporary sibling export
 *   entries in the destination directory.
 * - `adm_db_vec_export_file`: writes a fully certified ADMH v1 snapshot atomically via a temp
 *   sibling and non-following renameat; rejects sid/tid > UINT32_MAX, sealed handles, existing
 *   symlink/non-regular destination leaves, and destinations inside `<edition_dir>` or
 *   `vec_staging/` with ADM_ERR_BAD_ARG. */
#define ADM_VEC_IMPORT_COPY_ON_MUTABLE    0u
#define ADM_VEC_IMPORT_INPLACE_IMMUTABLE  1u
#define ADM_VEC_IMPORT_CERTIFY_LANES      2u

int32_t adm_db_vec_reopen_file(AdmDbHandle *h, int64_t sid, int64_t tid, const char *path,
                               uint64_t max_bytes, uint32_t import_flags,
                               int64_t *out_live_count, int64_t *out_shard_count);
int32_t adm_db_vec_rebuild(AdmDbHandle *h, int64_t sid, uint32_t *out_shards, uint64_t *out_live);
int32_t adm_db_vec_drop(AdmDbHandle *h, int64_t sid);
int32_t adm_db_vec_export_file(AdmDbHandle *h, int64_t sid, const char *out_path);

int32_t adm_db_close(AdmDbHandle *h);
int32_t adm_db_close_with_loss(AdmDbHandle *h, uint64_t *out_from_lsn, uint64_t *out_to_lsn, int32_t *out_had_loss);
int32_t adm_db_destroy(AdmShell *shell, const char *db_name);
/* Return compiled profile level (0=local, 1=core, 2=search, 3=full), or -1 on invalid shell. */
int32_t adm_db_profile_level(const AdmShell *shell);
AdmStoreHandle *adm_db_store_handle(AdmDbHandle *h);

/* AlienTouch touch.bridge.db.v1 helpers (sections 6.6 and 10). */
int32_t adm_bridge_validate_store_id(const char *store_id);
int32_t adm_bridge_emit_hint(const char *store_id, const char *query_tag, uint64_t gen,
                             AdmLiveHintFn cb, void *user_ctx);

/* Host serve-loop queue callbacks called by lib/db_mobile/ffi_serve_native.aln
 * and one-use vector owner-binding check called by lib/db_mobile/profile_full_native.aln. */
int32_t adm_host_wait_cmd(void *vctx, void *out_cmd_24b);
void *adm_host_cmd_ptr(void *vctx);
void *adm_host_cmd_scratch(void *vctx);
int32_t adm_host_post_reply(void *vctx, int64_t rc);
int32_t adm_host_vec_consume_pending_bind(int64_t slot_tok, int64_t inc_id, const void *meta_ptr, int64_t meta_len);

#ifdef ADM_ENABLE_TEST_HOOKS
typedef void (*AdmCkptTestHookFn)(AdmDbHandle *h, const char *seg_name, void *ctx);
void adm_test_set_ckpt_post_flush_hook(AdmCkptTestHookFn fn, void *ctx);
void adm_test_reset_madv_counts(void);
void adm_test_get_madv_counts(uint64_t *normal_out, uint64_t *random_out, uint64_t *willneed_out);
#endif

#ifdef __cplusplus
}
#endif

#endif /* ADM_CORE_H */
