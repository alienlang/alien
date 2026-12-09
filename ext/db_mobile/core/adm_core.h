/*
 * AlienDB Mobile Native C11 Core: Public C API contract.
 *
 * Manages the dedicated DB serve-loop thread (lib/db_mobile/ffi_serve_native.aln),
 * section 8 memory/slot admission, section 9 trap drain, POSIX S1-S10 storage
 * lifecycle, and AlienTouch bridge hint validation (section 10).
 */
#ifndef ADM_CORE_H
#define ADM_CORE_H

#include "adm_store.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct AdmShell AdmShell;
typedef struct AdmDb AdmDb;

/* Callback invoked during section 9 trap drain if flushing unconfirmed log frames fails. */
typedef void (*AdmDurabilityLostFn)(void *user_ctx, const char *db_name, uint64_t log_seq,
                                    uint64_t from_lsn, uint64_t to_lsn);

/* Callback invoked by AlienTouch touch.bridge.db.v1 hint emission (section 10). */
typedef void (*AdmLiveHintFn)(void *user_ctx, const char *store_id, const char *query_tag,
                              uint64_t generation);

/* Shell configuration (zero-initialized fields take safe defaults). */
typedef struct AdmConfig {
    const char *root_path;
    const char *container_path;
    uint64_t process_mem_budget;       /* default: 64 MiB */
    uint32_t max_open_slots;           /* default: 8 */
    uint64_t runtime_overhead_bytes;   /* default: 2 MiB */
    uint64_t bootstrap_allowance_bytes;/* default: 256 KiB */
    uint64_t destroy_allowance_bytes;  /* default: 256 KiB */
    uint64_t default_heap_budget;      /* default: 8 MiB */
} AdmConfig;

/* Optional engine vtable (NULL uses the linked profile_core_native.o symbols). */
typedef struct AdmEngineOps {
    int32_t (*lib_init)(void);
    int32_t (*thread_detach)(void);
    int32_t (*lib_shutdown)(void);
    const char *(*last_error)(void);
    int64_t (*profile_level)(void);
    int64_t (*serve_loop)(void *ctx);
} AdmEngineOps;

/* Shell lifecycle and host queries. */
AdmStatus adm_shell_create(const AdmConfig *cfg, AdmShell **out);
AdmStatus adm_shell_create_with_ops(const AdmConfig *cfg, const AdmEngineOps *ops, AdmShell **out);
void adm_shell_destroy(AdmShell *shell);
uint8_t adm_shell_detect_class(AdmShell *shell);
uint64_t adm_shell_free_space(AdmShell *shell);
AdmStatus adm_shell_random_bytes(uint8_t *out, size_t len);
bool adm_shell_boot_id(const AdmShell *shell, char *out, size_t out_cap);
AdmStore *adm_shell_store(AdmShell *shell);
uint64_t adm_shell_reserved_bytes(const AdmShell *shell);
uint32_t adm_shell_reserved_slots(const AdmShell *shell);

/* Database lifecycle and raw ADMQ/ADMR execution. */
AdmStatus adm_db_create(AdmShell *shell, const char *name, uint8_t dur_mode, uint8_t dur_class,
                        uint64_t heap_budget, const AdmCreateFiles *files);
AdmStatus adm_db_open(AdmShell *shell, const char *name, const AdmStoreOpenOpts *opts, AdmDb **out);
AdmStatus adm_db_exec_raw(AdmDb *db, const uint8_t *req, size_t req_len, uint8_t *resp_out,
                          size_t resp_cap, size_t *resp_len_out);
void adm_db_set_durability_lost_cb(AdmDb *db, AdmDurabilityLostFn cb, void *user_ctx);
AdmStatus adm_db_close(AdmDb *db);
AdmStatus adm_db_destroy(AdmShell *shell, const char *name);
int64_t adm_db_profile_level(const AdmShell *shell);
AdmStoreHandle *adm_db_store_handle(AdmDb *db);

/* AlienTouch touch.bridge.db.v1 helpers (sections 6.6 and 10). */
AdmStatus adm_bridge_validate_store_id(const char *store_id);
AdmStatus adm_bridge_emit_hint(AdmLiveHintFn cb, void *user_ctx, const char *store_id,
                               const char *query_tag, uint64_t generation);

/* Host serve-loop queue callbacks called by lib/db_mobile/ffi_serve_native.aln. */
int32_t adm_host_wait_cmd(void *vctx, void *out_cmd_24b);
void *adm_host_cmd_ptr(void *vctx);
void *adm_host_cmd_scratch(void *vctx);
int32_t adm_host_post_reply(void *vctx, int64_t rc);

#ifdef __cplusplus
}
#endif

#endif /* ADM_CORE_H */
