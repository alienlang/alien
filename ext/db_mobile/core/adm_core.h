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
typedef void (*AdmLiveHintFn)(void *user_ctx, const char *store_id, const char *query_tag,
                              uint64_t generation);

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
    int32_t (*lib_shutdown)(void);
    const char *(*last_error)(void);
    int64_t (*profile_level)(void);
    int64_t (*serve_loop)(void *ctx);
} AdmEngineOps;

/* Shell lifecycle and host queries. */
int32_t adm_shell_create(const AdmConfig *cfg, AdmShell **out_shell);
int32_t adm_shell_create_direct(const AdmConfig *cfg, AdmShell **out_shell);
int32_t adm_shell_create_with_ops(const AdmConfig *cfg, const AdmEngineOps *ops, AdmShell **out_shell);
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
int32_t adm_db_open(AdmShell *shell, const char *db_name, int32_t require_writable,
                    AdmDbHandle **out_handle, int32_t *out_writable, int32_t *out_dur_degraded);
int32_t adm_db_exec_raw(AdmDbHandle *h, const uint8_t *req_buf, size_t req_len, uint8_t *resp_buf,
                        size_t resp_cap, size_t *out_resp_len);
int32_t adm_db_get_pk(AdmDbHandle *h, int64_t tid, int64_t pk, uint8_t *out_buf, size_t out_cap,
                      size_t *out_len);
int32_t adm_db_range_pk(AdmDbHandle *h, int64_t tid, int64_t lo, int64_t hi, int64_t limit,
                        uint8_t *out_buf, size_t out_cap, size_t *out_len);
int32_t adm_db_write_raw(AdmDbHandle *h, const uint8_t *write_req_buf, size_t write_req_len,
                         int32_t explicit_flush, uint8_t *resp_buf, size_t resp_cap,
                         size_t *out_resp_len);
int32_t adm_db_flush(AdmDbHandle *h, uint64_t *out_flushed_lsn);
int32_t adm_db_maintain_checkpoint(AdmDbHandle *h, uint8_t *resp_buf, size_t resp_cap,
                                   size_t *out_resp_len);
int32_t adm_db_sync_step_durable(AdmDbHandle *h, const uint8_t *req_buf, size_t req_len,
                                 uint8_t *resp_buf, size_t resp_cap, size_t *out_resp_len);
int32_t adm_db_read_response(AdmDbHandle *h, uint8_t *resp_buf, size_t resp_cap, size_t *out_resp_len);
int32_t adm_db_set_durability_lost_cb(AdmDbHandle *h, AdmDurabilityLostFn cb, void *user_ctx);
int32_t adm_db_close(AdmDbHandle *h);
int32_t adm_db_close_with_loss(AdmDbHandle *h, uint64_t *out_from_lsn, uint64_t *out_to_lsn,
                               int32_t *out_had_loss);
int32_t adm_db_destroy(AdmShell *shell, const char *db_name);
/* Return compiled profile level (0=local, 1=core, 2=search, 3=full), or -1 on invalid shell. */
int32_t adm_db_profile_level(const AdmShell *shell);
AdmStoreHandle *adm_db_store_handle(AdmDbHandle *h);

/* AlienTouch touch.bridge.db.v1 helpers (sections 6.6 and 10). */
int32_t adm_bridge_validate_store_id(const char *store_id);
int32_t adm_bridge_emit_hint(const char *store_id, const char *query_tag, uint64_t gen,
                             AdmLiveHintFn cb, void *user_ctx);

/* Host serve-loop queue callbacks called by lib/db_mobile/ffi_serve_native.aln. */
int32_t adm_host_wait_cmd(void *vctx, void *out_cmd_24b);
void *adm_host_cmd_ptr(void *vctx);
void *adm_host_cmd_scratch(void *vctx);
int32_t adm_host_post_reply(void *vctx, int64_t rc);

#ifdef __cplusplus
}
#endif

#endif /* ADM_CORE_H */
