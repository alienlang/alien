/*
 * AlienDB Mobile Native C11 Core: Shell, dedicated serve-loop DB thread,
 * section 8 memory/slot admission, section 9 trap drain, and AlienTouch bridge.
 */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif

#include "adm_core.h"
#include "adm_apple_hooks.h"

#include <pthread.h>
#include <stdlib.h>
#include <string.h>

#ifndef ADM_NO_NATIVE_ENGINE
extern int32_t alien_lib_init(void);
extern int32_t alien_lib_thread_detach(void);
extern int32_t alien_lib_shutdown(void);
extern const char *alien_last_error(void);
extern int64_t adm_profile_level(void);
extern int64_t adm_serve_loop(void *ctx);
#endif

#define ADM_DEFAULT_MEM_BUDGET        (UINT64_C(64) * 1024u * 1024u)
#define ADM_DEFAULT_MAX_SLOTS         8u
#define ADM_DEFAULT_RT_OVERHEAD       (UINT64_C(2) * 1024u * 1024u)
#define ADM_DEFAULT_BOOT_ALLOW        (UINT64_C(256) * 1024u)
#define ADM_DEFAULT_DESTROY_ALLOW     (UINT64_C(256) * 1024u)
#define ADM_DEFAULT_HEAP_BUDGET       (UINT64_C(8) * 1024u * 1024u)
#define ADM_MAX_LIVE_DBS              64u

struct AdmDb {
    AdmShell *shell;
    AdmStoreHandle store_h;
    int64_t engine_handle;
    uint64_t reserved_bytes;
    bool slot_reserved;
    bool closed;
    bool drained;
    AdmDurabilityLostFn dur_lost_cb;
    void *dur_lost_ctx;
};

struct AdmShell {
    AdmStore store;
    AdmEngineOps ops;
    bool lib_inited;

    /* Section 8 memory/slot admission state. */
    pthread_mutex_t adm_mu;
    uint64_t process_mem_budget;
    uint32_t max_open_slots;
    uint64_t runtime_overhead_bytes;
    uint64_t bootstrap_allowance_bytes;
    uint64_t destroy_allowance_bytes;
    uint64_t default_heap_budget;
    uint64_t reserved_bytes;
    uint32_t reserved_slots;

    /* Live open databases tracked for section 9 trap drain. */
    AdmDb *live_dbs[ADM_MAX_LIVE_DBS];

    /* Serve-loop host command queue (24-byte LE struct for ffi_serve_native.aln). */
    pthread_mutex_t q_mu;
    pthread_cond_t q_cv_req;
    pthread_cond_t q_cv_rep;
    pthread_t db_thread;
    bool thread_started;
    bool thread_running;
    bool shutdown_requested;
    bool trapped;

    bool q_has_req;
    bool q_has_rep;
    bool q_shutdown;
    int64_t q_op;
    int64_t q_h;
    void *q_ptr;
    int64_t q_len;
    int64_t q_rc;
    uint8_t q_scratch[24];
};

/* --------------------------------------------------------------------------
 * Serve-loop 24-byte LE host queue callbacks (lib/db_mobile/ffi_serve_native.aln)
 * -------------------------------------------------------------------------- */

int32_t adm_host_wait_cmd(void *vctx, void *out_cmd_24b) {
    AdmShell *sh = (AdmShell *)vctx;
    if (sh == NULL || out_cmd_24b == NULL) {
        return 0;
    }
    pthread_mutex_lock(&sh->q_mu);
    while (!sh->q_has_req) {
        pthread_cond_wait(&sh->q_cv_req, &sh->q_mu);
    }
    if (sh->q_shutdown) {
        sh->q_has_req = false;
        pthread_mutex_unlock(&sh->q_mu);
        return 0;
    }
    uint8_t *b = (uint8_t *)out_cmd_24b;
    adm_put_le64(b + 0, (uint64_t)sh->q_op);
    adm_put_le64(b + 8, (uint64_t)sh->q_h);
    adm_put_le64(b + 16, (uint64_t)sh->q_len);
    sh->q_has_req = false;
    pthread_mutex_unlock(&sh->q_mu);
    return 1;
}

void *adm_host_cmd_ptr(void *vctx) {
    AdmShell *sh = (AdmShell *)vctx;
    return (sh != NULL) ? sh->q_ptr : NULL;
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
    if (sh->ops.thread_detach != NULL) {
        (void)sh->ops.thread_detach();
    }
    pthread_mutex_lock(&sh->q_mu);
    if (err != NULL || (!sh->shutdown_requested && ret == 0 && !sh->q_has_rep) ||
        (!sh->shutdown_requested && ret != 0)) {
        sh->trapped = true;
    }
    sh->thread_running = false;
    pthread_cond_broadcast(&sh->q_cv_rep);
    pthread_mutex_unlock(&sh->q_mu);
    return NULL;
}

/* --------------------------------------------------------------------------
 * Section 8 memory and slot admission
 * -------------------------------------------------------------------------- */

static bool add_u64_checked(uint64_t a, uint64_t b, uint64_t *out) {
    if (a > UINT64_MAX - b) {
        return false;
    }
    *out = a + b;
    return true;
}

static AdmStatus admit_reserve(AdmShell *sh, uint32_t slots, uint64_t bytes) {
    pthread_mutex_lock(&sh->adm_mu);
    uint64_t new_bytes = 0;
    if (!add_u64_checked(sh->reserved_bytes, bytes, &new_bytes)) {
        pthread_mutex_unlock(&sh->adm_mu);
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    if (sh->reserved_slots + slots > sh->max_open_slots || new_bytes > sh->process_mem_budget) {
        pthread_mutex_unlock(&sh->adm_mu);
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    uint64_t proc_avail = adm_apple_proc_available_memory();
    if (bytes > proc_avail) {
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
    if (sh->reserved_slots >= slots) {
        sh->reserved_slots -= slots;
    } else {
        sh->reserved_slots = 0u;
    }
    if (sh->reserved_bytes >= bytes) {
        sh->reserved_bytes -= bytes;
    } else {
        sh->reserved_bytes = 0u;
    }
    pthread_mutex_unlock(&sh->adm_mu);
}

/* --------------------------------------------------------------------------
 * Section 9 trap drain
 * -------------------------------------------------------------------------- */

static void drain_one_db(AdmDb *db) {
    if (db == NULL || db->drained) {
        return;
    }
    db->drained = true;
    AdmStoreHandle *h = &db->store_h;
    /* Step 2: flush every log where appended_lsn > flushed_lsn in full/normal; 0 flushes in none. */
    if (h->dur_mode != ADM_DUR_MODE_NONE && h->ed_fd >= 0) {
        for (size_t i = 0; i < ADM_MAX_LOGS; i++) {
            if (h->logs[i].active && h->logs[i].appended_lsn > h->logs[i].flushed_lsn) {
                uint64_t prev_flushed = h->logs[i].flushed_lsn;
                uint64_t app_lsn = h->logs[i].appended_lsn;
                uint64_t seq = h->logs[i].log_seq;
                uint64_t new_flushed = 0;
                if (adm_store_handle_flush_log(h, seq, &new_flushed) != ADM_OK) {
                    if (db->dur_lost_cb != NULL) {
                        db->dur_lost_cb(db->dur_lost_ctx, h->raw_name, seq, prev_flushed + 1u, app_lsn);
                    }
                }
            }
        }
    }
    /* Step 4 & 5: close FDs, release lock, then release memory & slot reservation. */
    adm_store_handle_close(h);
    if (db->slot_reserved || db->reserved_bytes > 0u) {
        admit_release(db->shell, db->slot_reserved ? 1u : 0u, db->reserved_bytes);
        db->slot_reserved = false;
        db->reserved_bytes = 0u;
    }
}

static void drain_all_live_dbs(AdmShell *sh) {
    pthread_mutex_lock(&sh->adm_mu);
    AdmDb *snap[ADM_MAX_LIVE_DBS];
    size_t cnt = 0;
    for (size_t i = 0; i < ADM_MAX_LIVE_DBS; i++) {
        if (sh->live_dbs[i] != NULL) {
            snap[cnt++] = sh->live_dbs[i];
        }
    }
    pthread_mutex_unlock(&sh->adm_mu);
    for (size_t i = 0; i < cnt; i++) {
        drain_one_db(snap[i]);
    }
}

static AdmStatus shell_call_cmd(AdmShell *sh, int64_t op, int64_t h, void *ptr, int64_t len,
                                bool shut, int64_t *out_rc) {
    pthread_mutex_lock(&sh->q_mu);
    if (sh->trapped || !sh->thread_running) {
        pthread_mutex_unlock(&sh->q_mu);
        return ADM_ERR_UNKNOWN_OUTCOME;
    }
    sh->q_op = op;
    sh->q_h = h;
    sh->q_ptr = ptr;
    sh->q_len = len;
    sh->q_shutdown = shut;
    sh->q_has_rep = false;
    sh->q_has_req = true;
    if (shut) {
        sh->shutdown_requested = true;
    }
    pthread_cond_signal(&sh->q_cv_req);
    while (!sh->q_has_rep && !sh->trapped && sh->thread_running) {
        pthread_cond_wait(&sh->q_cv_rep, &sh->q_mu);
    }
    bool trapped = sh->trapped || (!sh->q_has_rep && !sh->shutdown_requested);
    int64_t rc = sh->q_rc;
    pthread_mutex_unlock(&sh->q_mu);

    if (trapped) {
        drain_all_live_dbs(sh);
        return ADM_ERR_UNKNOWN_OUTCOME;
    }
    if (out_rc != NULL) {
        *out_rc = rc;
    }
    return ADM_OK;
}

/* --------------------------------------------------------------------------
 * Shell creation, destruction, and host queries
 * -------------------------------------------------------------------------- */

AdmStatus adm_shell_create_with_ops(const AdmConfig *cfg, const AdmEngineOps *ops, AdmShell **out) {
    if (cfg == NULL || cfg->root_path == NULL || out == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    *out = NULL;
    AdmShell *sh = (AdmShell *)calloc(1u, sizeof(*sh));
    if (sh == NULL) {
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    AdmStatus st = adm_store_init(&sh->store, cfg->root_path, cfg->container_path);
    if (st != ADM_OK) {
        free(sh);
        return st;
    }
    sh->process_mem_budget = (cfg->process_mem_budget > 0u) ? cfg->process_mem_budget : ADM_DEFAULT_MEM_BUDGET;
    sh->max_open_slots = (cfg->max_open_slots > 0u) ? cfg->max_open_slots : ADM_DEFAULT_MAX_SLOTS;
    sh->runtime_overhead_bytes = (cfg->runtime_overhead_bytes > 0u) ? cfg->runtime_overhead_bytes : ADM_DEFAULT_RT_OVERHEAD;
    sh->bootstrap_allowance_bytes = (cfg->bootstrap_allowance_bytes > 0u) ? cfg->bootstrap_allowance_bytes : ADM_DEFAULT_BOOT_ALLOW;
    sh->destroy_allowance_bytes = (cfg->destroy_allowance_bytes > 0u) ? cfg->destroy_allowance_bytes : ADM_DEFAULT_DESTROY_ALLOW;
    sh->default_heap_budget = (cfg->default_heap_budget > 0u) ? cfg->default_heap_budget : ADM_DEFAULT_HEAP_BUDGET;

    if (ops != NULL) {
        sh->ops = *ops;
    } else {
#ifndef ADM_NO_NATIVE_ENGINE
        sh->ops.lib_init = alien_lib_init;
        sh->ops.thread_detach = alien_lib_thread_detach;
        sh->ops.lib_shutdown = alien_lib_shutdown;
        sh->ops.last_error = alien_last_error;
        sh->ops.profile_level = adm_profile_level;
        sh->ops.serve_loop = adm_serve_loop;
#else
        adm_store_destroy(&sh->store);
        free(sh);
        return ADM_ERR_UNSUPPORTED_PLATFORM;
#endif
    }

    pthread_mutex_init(&sh->adm_mu, NULL);
    pthread_mutex_init(&sh->q_mu, NULL);
    pthread_cond_init(&sh->q_cv_req, NULL);
    pthread_cond_init(&sh->q_cv_rep, NULL);

    if (sh->ops.lib_init != NULL) {
        if (sh->ops.lib_init() != 0) {
            adm_shell_destroy(sh);
            return ADM_ERR_IO;
        }
        sh->lib_inited = true;
    }
    if (sh->ops.serve_loop != NULL) {
        sh->thread_running = true;
        if (pthread_create(&sh->db_thread, NULL, db_thread_main, sh) != 0) {
            sh->thread_running = false;
            adm_shell_destroy(sh);
            return ADM_ERR_IO;
        }
        sh->thread_started = true;
    }
    *out = sh;
    return ADM_OK;
}

AdmStatus adm_shell_create(const AdmConfig *cfg, AdmShell **out) {
    return adm_shell_create_with_ops(cfg, NULL, out);
}

void adm_shell_destroy(AdmShell *shell) {
    if (shell == NULL) {
        return;
    }
    if (shell->thread_started) {
        if (shell->thread_running && !shell->trapped) {
            (void)shell_call_cmd(shell, ADM_CMD_SHUTDOWN, 0, NULL, 0, true, NULL);
        }
        pthread_join(shell->db_thread, NULL);
        shell->thread_started = false;
    }
    if (shell->lib_inited) {
        if (shell->ops.thread_detach != NULL) {
            (void)shell->ops.thread_detach();
        }
        if (shell->ops.lib_shutdown != NULL) {
            (void)shell->ops.lib_shutdown();
        }
        shell->lib_inited = false;
    }
    pthread_cond_destroy(&shell->q_cv_rep);
    pthread_cond_destroy(&shell->q_cv_req);
    pthread_mutex_destroy(&shell->q_mu);
    pthread_mutex_destroy(&shell->adm_mu);
    adm_store_destroy(&shell->store);
    free(shell);
}

uint8_t adm_shell_detect_class(AdmShell *shell) {
    return (shell != NULL) ? adm_store_detect_class(&shell->store) : ADM_DUR_CLASS_TERM;
}

uint64_t adm_shell_free_space(AdmShell *shell) {
    return (shell != NULL) ? adm_store_free_space(&shell->store) : 0u;
}

AdmStatus adm_shell_random_bytes(uint8_t *out, size_t len) {
    return adm_store_random_bytes(out, len);
}

bool adm_shell_boot_id(const AdmShell *shell, char *out, size_t out_cap) {
    return (shell != NULL) ? adm_store_boot_id(&shell->store, out, out_cap) : false;
}

AdmStore *adm_shell_store(AdmShell *shell) {
    return (shell != NULL) ? &shell->store : NULL;
}

uint64_t adm_shell_reserved_bytes(const AdmShell *shell) {
    if (shell == NULL) {
        return 0u;
    }
    return shell->reserved_bytes;
}

uint32_t adm_shell_reserved_slots(const AdmShell *shell) {
    if (shell == NULL) {
        return 0u;
    }
    return shell->reserved_slots;
}

/* --------------------------------------------------------------------------
 * Database lifecycle & raw ADMQ/ADMR execution
 * -------------------------------------------------------------------------- */

AdmStatus adm_db_create(AdmShell *shell, const char *name, uint8_t dur_mode, uint8_t dur_class,
                        uint64_t heap_budget, const AdmCreateFiles *files) {
    if (shell == NULL || name == NULL || files == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    uint64_t eff_budget = (heap_budget > 0u) ? heap_budget : shell->default_heap_budget;
    uint64_t charge = 0;
    if (!add_u64_checked(shell->runtime_overhead_bytes, shell->bootstrap_allowance_bytes, &charge) ||
        !add_u64_checked(charge, eff_budget, &charge)) {
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    AdmStatus st = admit_reserve(shell, 1u, charge);
    if (st != ADM_OK) {
        return st;
    }
    st = adm_store_create_edition(&shell->store, name, dur_mode, dur_class, eff_budget, files, NULL, 0u);
    admit_release(shell, 1u, charge);
    return st;
}

AdmStatus adm_db_open(AdmShell *shell, const char *name, const AdmStoreOpenOpts *opts, AdmDb **out) {
    if (shell == NULL || name == NULL || out == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    *out = NULL;
    AdmStoreOpenOpts def_opts;
    memset(&def_opts, 0, sizeof(def_opts));
    const AdmStoreOpenOpts *use_opts = (opts != NULL) ? opts : &def_opts;

    /* Stage 1 admission: 1 slot + runtime overhead + bootstrap allowance. */
    uint64_t stage1 = 0;
    if (!add_u64_checked(shell->runtime_overhead_bytes, shell->bootstrap_allowance_bytes, &stage1)) {
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    AdmStatus st = admit_reserve(shell, 1u, stage1);
    if (st != ADM_OK) {
        return st;
    }

    AdmDb *db = (AdmDb *)calloc(1u, sizeof(*db));
    if (db == NULL) {
        admit_release(shell, 1u, stage1);
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    db->shell = shell;
    db->slot_reserved = true;
    db->reserved_bytes = stage1;

    st = adm_store_open_edition(&shell->store, name, use_opts, &db->store_h);
    if (st != ADM_OK) {
        admit_release(shell, 1u, stage1);
        free(db);
        return st;
    }

    /* Stage 2 admission: atomically charge recorded heap_budget under lock. */
    st = admit_reserve(shell, 0u, db->store_h.heap_budget);
    if (st != ADM_OK) {
        adm_store_handle_close(&db->store_h);
        admit_release(shell, 1u, stage1);
        free(db);
        return st;
    }
    db->reserved_bytes += db->store_h.heap_budget;

    /* Open engine handle slot on the dedicated DB thread. */
    if (shell->thread_started) {
        int64_t eh = 0;
        st = shell_call_cmd(shell, ADM_CMD_OPEN, 0, NULL, 0, false, &eh);
        if (st != ADM_OK || eh < 1) {
            adm_store_handle_close(&db->store_h);
            admit_release(shell, 1u, db->reserved_bytes);
            free(db);
            return (st != ADM_OK) ? st : ADM_ERR_CAPACITY_EXCEEDED;
        }
        db->engine_handle = eh;
    }

    pthread_mutex_lock(&shell->adm_mu);
    bool registered = false;
    for (size_t i = 0; i < ADM_MAX_LIVE_DBS; i++) {
        if (shell->live_dbs[i] == NULL) {
            shell->live_dbs[i] = db;
            registered = true;
            break;
        }
    }
    pthread_mutex_unlock(&shell->adm_mu);
    if (!registered) {
        if (shell->thread_started && db->engine_handle > 0) {
            (void)shell_call_cmd(shell, ADM_CMD_CLOSE, db->engine_handle, NULL, 0, false, NULL);
        }
        adm_store_handle_close(&db->store_h);
        admit_release(shell, 1u, db->reserved_bytes);
        free(db);
        return ADM_ERR_CAPACITY_EXCEEDED;
    }

    *out = db;
    return db->store_h.dur_degraded ? ADM_ERR_DURABILITY_DEGRADED : ADM_OK;
}

AdmStatus adm_db_exec_raw(AdmDb *db, const uint8_t *req, size_t req_len, uint8_t *resp_out,
                          size_t resp_cap, size_t *resp_len_out) {
    if (db == NULL || req == NULL || req_len < ADM_ADMP_MIN_BYTES || req_len > ADM_ADMQ_MAX_BYTES ||
        resp_out == NULL || resp_len_out == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    if (db->closed || db->drained) {
        return ADM_ERR_POISONED;
    }
    if (!db->shell->thread_started || db->engine_handle < 1) {
        return ADM_ERR_UNSUPPORTED_PLATFORM;
    }
    int64_t rlen = 0;
    AdmStatus st = shell_call_cmd(db->shell, ADM_CMD_EXEC, db->engine_handle, (void *)(uintptr_t)req,
                                  (int64_t)req_len, false, &rlen);
    if (st != ADM_OK) {
        return st;
    }
    if (rlen == -7) {
        return ADM_ERR_POISONED;
    }
    if (rlen < 0) {
        return ADM_ERR_BAD_ARG;
    }
    if ((uint64_t)rlen > (uint64_t)resp_cap) {
        *resp_len_out = (size_t)rlen;
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    int64_t got = 0;
    st = shell_call_cmd(db->shell, ADM_CMD_READ, db->engine_handle, resp_out, (int64_t)resp_cap, false, &got);
    if (st != ADM_OK) {
        return st;
    }
    if (got < 0) {
        return ADM_ERR_IO;
    }
    *resp_len_out = (size_t)got;
    return ADM_OK;
}

void adm_db_set_durability_lost_cb(AdmDb *db, AdmDurabilityLostFn cb, void *user_ctx) {
    if (db == NULL) {
        return;
    }
    db->dur_lost_cb = cb;
    db->dur_lost_ctx = user_ctx;
}

AdmStatus adm_db_close(AdmDb *db) {
    if (db == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    AdmShell *sh = db->shell;
    pthread_mutex_lock(&sh->adm_mu);
    for (size_t i = 0; i < ADM_MAX_LIVE_DBS; i++) {
        if (sh->live_dbs[i] == db) {
            sh->live_dbs[i] = NULL;
            break;
        }
    }
    pthread_mutex_unlock(&sh->adm_mu);

    if (!db->drained) {
        if (sh->thread_started && !sh->trapped && db->engine_handle > 0) {
            (void)shell_call_cmd(sh, ADM_CMD_CLOSE, db->engine_handle, NULL, 0, false, NULL);
        }
        adm_store_handle_close(&db->store_h);
        if (db->slot_reserved || db->reserved_bytes > 0u) {
            admit_release(sh, db->slot_reserved ? 1u : 0u, db->reserved_bytes);
            db->slot_reserved = false;
            db->reserved_bytes = 0u;
        }
    }
    db->closed = true;
    free(db);
    return ADM_OK;
}

AdmStatus adm_db_destroy(AdmShell *shell, const char *name) {
    if (shell == NULL || name == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    /* Section 8: destruction uses no engine handle, reserves 1 slot + destroy allowance. */
    AdmStatus st = admit_reserve(shell, 1u, shell->destroy_allowance_bytes);
    if (st != ADM_OK) {
        return st;
    }
    st = adm_store_destroy_name(&shell->store, name);
    admit_release(shell, 1u, shell->destroy_allowance_bytes);
    return st;
}

int64_t adm_db_profile_level(const AdmShell *shell) {
    if (shell == NULL || shell->ops.profile_level == NULL) {
        return 0;
    }
    return shell->ops.profile_level();
}

AdmStoreHandle *adm_db_store_handle(AdmDb *db) {
    return (db != NULL) ? &db->store_h : NULL;
}

/* --------------------------------------------------------------------------
 * AlienTouch touch.bridge.db.v1 helpers (sections 6.6 & 10)
 * -------------------------------------------------------------------------- */

AdmStatus adm_bridge_validate_store_id(const char *store_id) {
    if (!adm_raw_name_valid(store_id)) {
        return ADM_ERR_BAD_ARG;
    }
    if (strlen(store_id) > ADM_BRIDGE_MAX_NAME_BYTES) {
        return ADM_ERR_BAD_ARG;
    }
    return ADM_OK;
}

AdmStatus adm_bridge_emit_hint(AdmLiveHintFn cb, void *user_ctx, const char *store_id,
                               const char *query_tag, uint64_t generation) {
    AdmStatus st = adm_bridge_validate_store_id(store_id);
    if (st != ADM_OK) {
        return st;
    }
    if (query_tag == NULL || query_tag[0] == '\0' || strlen(query_tag) > ADM_BRIDGE_MAX_NAME_BYTES) {
        return ADM_ERR_BAD_ARG;
    }
    if (cb != NULL) {
        cb(user_ctx, store_id, query_tag, generation);
    }
    return ADM_OK;
}
