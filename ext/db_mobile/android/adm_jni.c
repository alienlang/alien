/*
 * ext/db_mobile/android/adm_jni.c -- Strict C11 JNI bridge for AlienDB Mobile Android.
 *
 * Security & JNI discipline:
 *   - Generation-checked opaque jlong handle tables (31-bit masked positive generations; never raw pointers).
 *   - Owner-thread enforcement on every AdmDbHandle operation (single-thread CoroutineDispatcher).
 *   - Strictly bounded GetStringUTFRegion / GetByteArrayRegion / NewByteArray + SetByteArrayRegion
 *     (ZERO GetByteArrayElements pins, ZERO GetPrimitiveArrayCritical, ZERO GetStringUTFChars pins).
 *   - Strict standard UTF-8 validation rejecting Modified UTF-8 embedded NULs (0xC0 0x80) and surrogates.
 *   - In-flight refcounting on shell slots held across unpublishable handle cleanup so shell destruction cannot UAF.
 *   - Built under -std=c11 -Wall -Wextra -Werror -Wpedantic with -Wl,-z,max-page-size=16384.
 */

#define _POSIX_C_SOURCE 200809L

#include <jni.h>
#include <limits.h>
#include <pthread.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "adm_core.h"

#if defined(__GNUC__) || defined(__clang__)
/* Weak re-declarations so stub-only JNI link smoke tests without adm_core.c resolve cleanly. */
extern int32_t adm_db_create_sealed(AdmShell *shell, const char *db_name, int32_t dur_mode,
                                    uint64_t heap_budget, const AdmSealKeyConfig *seal_cfg,
                                    const uint8_t *create_req, size_t create_req_len,
                                    uint8_t *resp_buf, size_t resp_cap, size_t *out_resp_len)
    __attribute__((weak));
extern int32_t adm_db_open_sealed(AdmShell *shell, const char *db_name, int32_t require_writable,
                                  const AdmSealKeyConfig *seal_cfg, AdmDbHandle **out_handle,
                                  int32_t *out_writable, int32_t *out_dur_degraded)
    __attribute__((weak));
extern int32_t adm_db_manifest_generation(AdmDbHandle *h, uint64_t *out_gen)
    __attribute__((weak));
extern int32_t adm_db_sync_seal(AdmDbHandle *h, int32_t direction, const uint8_t *raw_admc,
                                size_t raw_admc_len, uint8_t *out_env, size_t out_cap,
                                size_t *out_len)
    __attribute__((weak));
extern int32_t adm_db_sync_open(AdmDbHandle *h, int32_t expected_dir, const uint8_t *sealed_env,
                                size_t sealed_len, uint8_t *out_admc, size_t out_cap,
                                size_t *out_len)
    __attribute__((weak));
extern int32_t adm_db_sync_pass_sealed(AdmDbHandle *h, const char *peer_id, int64_t pass_id,
                                       int64_t budget_rts, uint8_t *out_sealed_buf,
                                       size_t out_sealed_cap, size_t *out_sealed_len,
                                       int32_t *out_kind, int32_t *out_skew)
    __attribute__((weak));
extern int32_t adm_db_sync_step_sealed(AdmDbHandle *h, int32_t role, const char *peer_id,
                                       const uint8_t *in_sealed_env, size_t in_sealed_len,
                                       int64_t pt_ms, int64_t max_resp_rows,
                                       uint8_t *out_sealed_buf, size_t out_sealed_cap,
                                       size_t *out_sealed_len, int32_t *out_kind_or_changed,
                                       int32_t *out_skew)
    __attribute__((weak));
extern int32_t adm_shell_set_mmap_enabled(AdmShell *shell, bool enabled)
    __attribute__((weak));
extern bool adm_shell_mmap_enabled(const AdmShell *shell)
    __attribute__((weak));
extern int32_t adm_db_open_with_opts(AdmShell *shell, const char *db_name,
                                     const AdmOpenOpts *opts, AdmDbHandle **out_handle,
                                     int32_t *out_writable, int32_t *out_dur_degraded)
    __attribute__((weak));
extern int32_t adm_db_open_with_opts2(AdmShell *shell, const char *db_name,
                                      const AdmOpenOptsV2 *opts, AdmDbHandle **out_handle,
                                      int32_t *out_writable, int32_t *out_dur_degraded)
    __attribute__((weak));
extern int32_t adm_db_set_seg_format(AdmDbHandle *h, int32_t seg_format)
    __attribute__((weak));
extern void adm_db_request_ckpt_cancel(AdmDbHandle *h)
    __attribute__((weak));
extern uint32_t adm_db_mapped_segment_count(const AdmDbHandle *h)
    __attribute__((weak));
#endif

#define ADM_JNI_U60_MAX          ((int64_t)((1ULL << 60) - 1ULL))

#define ADM_JNI_MAX_SHELLS       16u
#define ADM_JNI_MAX_DBS          64u
#define ADM_JNI_MAX_PATH_BYTES   4096u
#define ADM_JNI_MAX_NAME_BYTES   128u
#define ADM_JNI_MAX_BRIDGE_BYTES 64u
#define ADM_JNI_MAX_REQ_BYTES    (16u * 1024u * 1024u)
#define ADM_JNI_MAX_RESP_BYTES   (4u * 1024u * 1024u)

typedef struct {
    AdmShell *shell;
    uint32_t  gen;
    uint32_t  in_flight;
    uint32_t  open_dbs;
    bool      in_use;
    bool      closing;
} AdmJniShellSlot;

typedef struct {
    bool     recorded;
    uint64_t from_lsn;
    uint64_t to_lsn;
} AdmJniDurLossState;

typedef struct {
    AdmDbHandle        *handle;
    AdmJniDurLossState *dur_state;
    uint8_t            *resp_buf;
    uint32_t            gen;
    uint32_t            shell_idx;
    uint32_t            shell_gen;
    pthread_t           owner_thread;
    bool                in_use;
    bool                busy;
} AdmJniDbSlot;

static pthread_mutex_t g_adm_jni_mu = PTHREAD_MUTEX_INITIALIZER;
static AdmJniShellSlot g_shells[ADM_JNI_MAX_SHELLS];
static AdmJniDbSlot    g_dbs[ADM_JNI_MAX_DBS];
static uint32_t        g_next_gen = 1u;

static uint32_t next_gen_locked(void) {
    uint32_t g = g_next_gen & 0x7FFFFFFFu;
    if (g == 0u) {
        g = 1u;
    }
    g_next_gen = (g + 1u) & 0x7FFFFFFFu;
    if (g_next_gen == 0u) {
        g_next_gen = 1u;
    }
    return g;
}

static jlong pack_handle(uint32_t idx, uint32_t gen) {
    uint32_t masked_gen = gen & 0x7FFFFFFFu;
    if (masked_gen == 0u) {
        masked_gen = 1u;
    }
    uint64_t raw = ((uint64_t)masked_gen << 32) | (uint64_t)(idx + 1u);
    return (jlong)raw;
}

static bool unpack_handle(jlong h, uint32_t limit, uint32_t *out_idx, uint32_t *out_gen) {
    if (h <= 0) {
        return false;
    }
    uint64_t raw = (uint64_t)h;
    uint32_t idx1 = (uint32_t)(raw & 0xFFFFFFFFu);
    uint32_t gen = (uint32_t)(raw >> 32);
    if (idx1 == 0u || gen == 0u || (gen & 0x80000000u) != 0u || idx1 > limit) {
        return false;
    }
    *out_idx = idx1 - 1u;
    *out_gen = gen;
    return true;
}

/* Reject NUL bytes, Modified UTF-8 overlong 0xC0 0x80, UTF-16 surrogates, and invalid UTF-8 sequences. */
static bool is_valid_utf8_no_nul(const uint8_t *s, size_t len) {
    size_t i = 0u;
    while (i < len) {
        uint8_t b0 = s[i];
        if (b0 == 0x00u) {
            return false;
        }
        if (b0 <= 0x7Fu) {
            i += 1u;
            continue;
        }
        if (b0 >= 0xC2u && b0 <= 0xDFu) {
            if (i + 1u >= len) {
                return false;
            }
            uint8_t b1 = s[i + 1u];
            if ((b1 & 0xC0u) != 0x80u) {
                return false;
            }
            i += 2u;
            continue;
        }
        if (b0 >= 0xE0u && b0 <= 0xEFu) {
            if (i + 2u >= len) {
                return false;
            }
            uint8_t b1 = s[i + 1u];
            uint8_t b2 = s[i + 2u];
            if ((b1 & 0xC0u) != 0x80u || (b2 & 0xC0u) != 0x80u) {
                return false;
            }
            if (b0 == 0xE0u && b1 < 0xA0u) {
                return false;
            }
            if (b0 == 0xEDu && b1 >= 0xA0u) {
                return false;
            }
            i += 3u;
            continue;
        }
        if (b0 >= 0xF0u && b0 <= 0xF4u) {
            if (i + 3u >= len) {
                return false;
            }
            uint8_t b1 = s[i + 1u];
            uint8_t b2 = s[i + 2u];
            uint8_t b3 = s[i + 3u];
            if ((b1 & 0xC0u) != 0x80u || (b2 & 0xC0u) != 0x80u || (b3 & 0xC0u) != 0x80u) {
                return false;
            }
            if (b0 == 0xF0u && b1 < 0x90u) {
                return false;
            }
            if (b0 == 0xF4u && b1 > 0x8Fu) {
                return false;
            }
            i += 4u;
            continue;
        }
        return false;
    }
    return true;
}

static bool is_valid_bridge_store_id(const char *s) {
    if (s == NULL) {
        return false;
    }
    size_t n = strlen(s);
    if (n == 0u || n > ADM_JNI_MAX_BRIDGE_BYTES) {
        return false;
    }
    for (size_t i = 0u; i < n; i++) {
        unsigned char c = (unsigned char)s[i];
        bool ok = (c >= '0' && c <= '9')
            || (c >= 'A' && c <= 'Z')
            || (c >= 'a' && c <= 'z')
            || c == '-' || c == '_';
        if (!ok) {
            return false;
        }
    }
    return true;
}

static bool is_valid_bridge_query_tag(const char *s) {
    if (s == NULL) {
        return false;
    }
    size_t n = strlen(s);
    if (n == 0u || n > ADM_JNI_MAX_BRIDGE_BYTES) {
        return false;
    }
    unsigned char prev = 0u;
    for (size_t i = 0u; i < n; i++) {
        unsigned char c = (unsigned char)s[i];
        if (c == '.' && prev == '.') {
            return false;
        }
        bool ok = (c >= '0' && c <= '9')
            || (c >= 'A' && c <= 'Z')
            || (c >= 'a' && c <= 'z')
            || c == '-' || c == '.' || c == ':' || c == '_';
        if (!ok) {
            return false;
        }
        prev = c;
    }
    return true;
}

static void adm_jni_dur_lost_cb(void *user_ctx, uint64_t from_lsn, uint64_t to_lsn) {
    AdmJniDurLossState *st = (AdmJniDurLossState *)user_ctx;
    if (st == NULL) {
        return;
    }
    pthread_mutex_lock(&g_adm_jni_mu);
    if (!st->recorded) {
        st->recorded = true;
        st->from_lsn = from_lsn;
        st->to_lsn = to_lsn;
    } else {
        if (from_lsn < st->from_lsn) {
            st->from_lsn = from_lsn;
        }
        if (to_lsn > st->to_lsn) {
            st->to_lsn = to_lsn;
        }
    }
    pthread_mutex_unlock(&g_adm_jni_mu);
}

static void adm_jni_live_hint_cb(
    void *user_ctx,
    const char *store_id,
    const char *query_tag,
    uint64_t generation
) {
    (void)store_id;
    (void)query_tag;
    (void)generation;
    bool *delivered = (bool *)user_ctx;
    if (delivered != NULL) {
        *delivered = true;
    }
}

static void write_status(JNIEnv *env, jintArray out_status, int32_t status) {
    if (env == NULL || out_status == NULL) {
        return;
    }
    if ((*env)->ExceptionCheck(env)) {
        return;
    }
    jsize len = (*env)->GetArrayLength(env, out_status);
    if (len < 1 || (*env)->ExceptionCheck(env)) {
        return;
    }
    jint val = (jint)status;
    (*env)->SetIntArrayRegion(env, out_status, 0, 1, &val);
}

static void write_open_flags(
    JNIEnv *env,
    jintArray out_flags,
    int32_t status,
    int32_t writable,
    int32_t dur_degraded
) {
    if (env == NULL || out_flags == NULL || (*env)->ExceptionCheck(env)) {
        return;
    }
    jsize len = (*env)->GetArrayLength(env, out_flags);
    if (len < 3 || (*env)->ExceptionCheck(env)) {
        return;
    }
    jint vals[3];
    vals[0] = (jint)status;
    vals[1] = (jint)writable;
    vals[2] = (jint)dur_degraded;
    (*env)->SetIntArrayRegion(env, out_flags, 0, 3, vals);
}

static int32_t copy_jstring_utf8(JNIEnv *env, jstring jstr, char *dst, size_t cap) {
    if (env == NULL || jstr == NULL || dst == NULL || cap < 2u) {
        return ADM_ERR_BAD_ARG;
    }
    jsize char_len = (*env)->GetStringLength(env, jstr);
    if (char_len < 0 || (*env)->ExceptionCheck(env)) {
        return ADM_ERR_BAD_ARG;
    }
    jsize utf_len = (*env)->GetStringUTFLength(env, jstr);
    if (utf_len < 0 || (size_t)utf_len >= cap || (*env)->ExceptionCheck(env)) {
        return ADM_ERR_BAD_ARG;
    }
    if (char_len > 0) {
        (*env)->GetStringUTFRegion(env, jstr, 0, char_len, dst);
        if ((*env)->ExceptionCheck(env)) {
            return ADM_ERR_BAD_ARG;
        }
    }
    dst[(size_t)utf_len] = '\0';
    if (!is_valid_utf8_no_nul((const uint8_t *)dst, (size_t)utf_len)) {
        return ADM_ERR_BAD_ARG;
    }
    return ADM_OK;
}

static AdmShell *acquire_shell(jlong handle, uint32_t *out_idx, uint32_t *out_gen) {
    uint32_t idx = 0u;
    uint32_t gen = 0u;
    if (!unpack_handle(handle, ADM_JNI_MAX_SHELLS, &idx, &gen)) {
        return NULL;
    }
    pthread_mutex_lock(&g_adm_jni_mu);
    AdmJniShellSlot *slot = &g_shells[idx];
    AdmShell *shell = NULL;
    if (slot->in_use && !slot->closing && slot->gen == gen && slot->shell != NULL) {
        slot->in_flight++;
        shell = slot->shell;
        if (out_idx != NULL) {
            *out_idx = idx;
        }
        if (out_gen != NULL) {
            *out_gen = gen;
        }
    }
    pthread_mutex_unlock(&g_adm_jni_mu);
    return shell;
}

static void release_shell(uint32_t idx, uint32_t gen) {
    pthread_mutex_lock(&g_adm_jni_mu);
    AdmJniShellSlot *slot = &g_shells[idx];
    if (slot->in_use && slot->gen == gen && slot->in_flight > 0u) {
        slot->in_flight--;
    }
    pthread_mutex_unlock(&g_adm_jni_mu);
}

static jbyteArray make_jbyte_array(JNIEnv *env, const uint8_t *buf, size_t len) {
    if (env == NULL || (buf == NULL && len > 0u) || len > ADM_JNI_MAX_RESP_BYTES || len > (size_t)INT32_MAX) {
        return NULL;
    }
    jbyteArray out = (*env)->NewByteArray(env, (jsize)len);
    if (out == NULL || (*env)->ExceptionCheck(env)) {
        return NULL;
    }
    if (len > 0u) {
        (*env)->SetByteArrayRegion(env, out, 0, (jsize)len, (const jbyte *)buf);
        if ((*env)->ExceptionCheck(env)) {
            (*env)->DeleteLocalRef(env, out);
            return NULL;
        }
    }
    return out;
}

static jint close_db_impl(JNIEnv *env, jlong db_handle, jlongArray out_loss_range) {
    uint32_t idx = 0u;
    uint32_t gen = 0u;
    if (!unpack_handle(db_handle, ADM_JNI_MAX_DBS, &idx, &gen)) {
        return ADM_ERR_BAD_ARG;
    }

    AdmDbHandle *dbh = NULL;
    AdmJniDurLossState *dur_state = NULL;
    uint8_t *resp_buf = NULL;
    uint32_t s_idx = 0u;
    uint32_t s_gen = 0u;

    pthread_mutex_lock(&g_adm_jni_mu);
    AdmJniDbSlot *slot = &g_dbs[idx];
    if (!slot->in_use || slot->gen != gen || slot->handle == NULL) {
        pthread_mutex_unlock(&g_adm_jni_mu);
        return ADM_ERR_BAD_ARG;
    }
    if (slot->busy) {
        pthread_mutex_unlock(&g_adm_jni_mu);
        return ADM_ERR_LOCKED;
    }
    if (!pthread_equal(slot->owner_thread, pthread_self())) {
        pthread_mutex_unlock(&g_adm_jni_mu);
        return ADM_ERR_BAD_ARG;
    }
    dbh = slot->handle;
    dur_state = slot->dur_state;
    resp_buf = slot->resp_buf;
    s_idx = slot->shell_idx;
    s_gen = slot->shell_gen;
    slot->handle = NULL;
    slot->dur_state = NULL;
    slot->resp_buf = NULL;
    slot->in_use = false;
    slot->gen = 0u;
    slot->busy = false;
    pthread_mutex_unlock(&g_adm_jni_mu);

    /* Keep durability-lost callback registered across adm_db_close so final-flush failures are captured. */
    int32_t rc = adm_db_close(dbh);

    bool had_loss = false;
    uint64_t from_lsn = 0u;
    uint64_t to_lsn = 0u;
    if (dur_state != NULL) {
        pthread_mutex_lock(&g_adm_jni_mu);
        had_loss = dur_state->recorded;
        from_lsn = dur_state->from_lsn;
        to_lsn = dur_state->to_lsn;
        pthread_mutex_unlock(&g_adm_jni_mu);
        free(dur_state);
    }
    free(resp_buf);

    pthread_mutex_lock(&g_adm_jni_mu);
    if (s_idx < ADM_JNI_MAX_SHELLS && g_shells[s_idx].in_use &&
        g_shells[s_idx].gen == s_gen && g_shells[s_idx].open_dbs > 0u) {
        g_shells[s_idx].open_dbs--;
    }
    pthread_mutex_unlock(&g_adm_jni_mu);

    if (env != NULL && out_loss_range != NULL && !(*env)->ExceptionCheck(env)) {
        jsize len = (*env)->GetArrayLength(env, out_loss_range);
        if (len >= 3 && !(*env)->ExceptionCheck(env)) {
            jlong vals[3];
            vals[0] = had_loss ? (jlong)1 : (jlong)0;
            vals[1] = (jlong)from_lsn;
            vals[2] = (jlong)to_lsn;
            (*env)->SetLongArrayRegion(env, out_loss_range, 0, 3, vals);
        }
    }

    return (jint)rc;
}

JNIEXPORT jlong JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeShellCreate(
    JNIEnv *env,
    jclass clazz,
    jstring root_dir,
    jstring container_dir,
    jlong process_budget_bytes,
    jint max_open_slots,
    jintArray out_status
) {
    (void)clazz;
    if (env == NULL || process_budget_bytes < 0 || max_open_slots <= 0) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return 0;
    }

    char root_buf[ADM_JNI_MAX_PATH_BYTES];
    char cont_buf[ADM_JNI_MAX_PATH_BYTES];
    if (copy_jstring_utf8(env, root_dir, root_buf, sizeof(root_buf)) != ADM_OK ||
        copy_jstring_utf8(env, container_dir, cont_buf, sizeof(cont_buf)) != ADM_OK ||
        root_buf[0] == '\0' || cont_buf[0] == '\0') {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return 0;
    }

    AdmConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.root_dir = root_buf;
    cfg.container_dir = cont_buf;
    cfg.process_budget_bytes = (uint64_t)process_budget_bytes;
    cfg.max_open_slots = (uint32_t)max_open_slots;
    cfg.reserved = 0u;

    AdmShell *shell = NULL;
    int32_t rc = adm_shell_create(&cfg, &shell);
    if (rc != ADM_OK || shell == NULL) {
        write_status(env, out_status, rc != ADM_OK ? rc : ADM_ERR_IO);
        return 0;
    }

    pthread_mutex_lock(&g_adm_jni_mu);
    jlong handle = 0;
    for (uint32_t i = 0u; i < ADM_JNI_MAX_SHELLS; i++) {
        if (!g_shells[i].in_use) {
            uint32_t gen = next_gen_locked();
            g_shells[i].shell = shell;
            g_shells[i].gen = gen;
            g_shells[i].in_flight = 0u;
            g_shells[i].open_dbs = 0u;
            g_shells[i].in_use = true;
            g_shells[i].closing = false;
            handle = pack_handle(i, gen);
            break;
        }
    }
    pthread_mutex_unlock(&g_adm_jni_mu);

    if (handle == 0) {
        (void)adm_shell_destroy(shell);
        write_status(env, out_status, ADM_ERR_CAPACITY_EXCEEDED);
        return 0;
    }

    write_status(env, out_status, ADM_OK);
    return handle;
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeShellDestroy(
    JNIEnv *env,
    jclass clazz,
    jlong shell_handle
) {
    (void)env;
    (void)clazz;
    uint32_t idx = 0u;
    uint32_t gen = 0u;
    if (!unpack_handle(shell_handle, ADM_JNI_MAX_SHELLS, &idx, &gen)) {
        return ADM_ERR_BAD_ARG;
    }

    AdmShell *shell = NULL;
    pthread_mutex_lock(&g_adm_jni_mu);
    AdmJniShellSlot *slot = &g_shells[idx];
    if (!slot->in_use || slot->gen != gen) {
        pthread_mutex_unlock(&g_adm_jni_mu);
        return ADM_ERR_BAD_ARG;
    }
    if (slot->in_flight > 0u || slot->open_dbs > 0u || slot->closing) {
        pthread_mutex_unlock(&g_adm_jni_mu);
        return ADM_ERR_LOCKED;
    }
    slot->closing = true;
    shell = slot->shell;
    slot->shell = NULL;
    slot->in_use = false;
    slot->gen = 0u;
    slot->closing = false;
    pthread_mutex_unlock(&g_adm_jni_mu);

    return (jint)adm_shell_destroy(shell);
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbCreate(
    JNIEnv *env,
    jclass clazz,
    jlong shell_handle,
    jstring db_name,
    jint dur_mode,
    jlong heap_budget_bytes,
    jbyteArray create_req,
    jintArray out_status
) {
    (void)clazz;
    if (env == NULL || create_req == NULL || heap_budget_bytes < 0) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }

    char name_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, db_name, name_buf, sizeof(name_buf)) != ADM_OK || name_buf[0] == '\0') {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }

    jsize req_len = (*env)->GetArrayLength(env, create_req);
    if (req_len <= 0 || (size_t)req_len > ADM_JNI_MAX_REQ_BYTES || (*env)->ExceptionCheck(env)) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }

    uint32_t s_idx = 0u;
    uint32_t s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }

    uint8_t *req_buf = (uint8_t *)malloc((size_t)req_len);
    uint8_t *resp_buf = (uint8_t *)malloc(ADM_JNI_MAX_RESP_BYTES);
    if (req_buf == NULL || resp_buf == NULL) {
        free(req_buf);
        free(resp_buf);
        release_shell(s_idx, s_gen);
        write_status(env, out_status, ADM_ERR_CAPACITY_EXCEEDED);
        return NULL;
    }

    (*env)->GetByteArrayRegion(env, create_req, 0, req_len, (jbyte *)req_buf);
    if ((*env)->ExceptionCheck(env)) {
        free(req_buf);
        free(resp_buf);
        release_shell(s_idx, s_gen);
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }

    size_t resp_len = 0u;
    int32_t rc = adm_db_create(
        shell,
        name_buf,
        (int32_t)dur_mode,
        (uint64_t)heap_budget_bytes,
        req_buf,
        (size_t)req_len,
        resp_buf,
        ADM_JNI_MAX_RESP_BYTES,
        &resp_len
    );
    release_shell(s_idx, s_gen);
    free(req_buf);

    jbyteArray out = NULL;
    if (rc == ADM_OK) {
        if (resp_len > ADM_JNI_MAX_RESP_BYTES) {
            rc = ADM_ERR_BAD_RECORD;
        } else {
            out = make_jbyte_array(env, resp_buf, resp_len);
            if (out == NULL) {
                rc = ADM_ERR_CAPACITY_EXCEEDED;
            }
        }
    }
    free(resp_buf);
    write_status(env, out_status, rc);
    return out;
}

JNIEXPORT jlong JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbOpen(
    JNIEnv *env,
    jclass clazz,
    jlong shell_handle,
    jstring db_name,
    jboolean require_writable,
    jintArray out_flags
) {
    (void)clazz;
    if (env == NULL) {
        return 0;
    }

    char name_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, db_name, name_buf, sizeof(name_buf)) != ADM_OK || name_buf[0] == '\0') {
        write_open_flags(env, out_flags, ADM_ERR_BAD_ARG, 0, 0);
        return 0;
    }

    uint32_t s_idx = 0u;
    uint32_t s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) {
        write_open_flags(env, out_flags, ADM_ERR_BAD_ARG, 0, 0);
        return 0;
    }

    AdmJniDurLossState *dur_state = (AdmJniDurLossState *)calloc(1u, sizeof(AdmJniDurLossState));
    if (dur_state == NULL) {
        release_shell(s_idx, s_gen);
        write_open_flags(env, out_flags, ADM_ERR_CAPACITY_EXCEEDED, 0, 0);
        return 0;
    }

    AdmDbHandle *dbh = NULL;
    int32_t writable = 0;
    int32_t degraded = 0;
    int32_t rc = adm_db_open(
        shell,
        name_buf,
        require_writable != JNI_FALSE ? 1 : 0,
        &dbh,
        &writable,
        &degraded
    );

    if (rc != ADM_OK || dbh == NULL) {
        free(dur_state);
        release_shell(s_idx, s_gen);
        write_open_flags(env, out_flags, rc != ADM_OK ? rc : ADM_ERR_IO, writable, degraded);
        return 0;
    }

    (void)adm_db_set_durability_lost_cb(dbh, adm_jni_dur_lost_cb, dur_state);

    pthread_mutex_lock(&g_adm_jni_mu);
    jlong handle = 0;
    for (uint32_t i = 0u; i < ADM_JNI_MAX_DBS; i++) {
        if (!g_dbs[i].in_use) {
            uint32_t gen = next_gen_locked();
            g_dbs[i].handle = dbh;
            g_dbs[i].dur_state = dur_state;
            g_dbs[i].resp_buf = NULL;
            g_dbs[i].gen = gen;
            g_dbs[i].shell_idx = s_idx;
            g_dbs[i].shell_gen = s_gen;
            g_dbs[i].owner_thread = pthread_self();
            g_dbs[i].in_use = true;
            g_dbs[i].busy = false;
            g_shells[s_idx].open_dbs++;
            handle = pack_handle(i, gen);
            break;
        }
    }
    if (handle != 0 && g_shells[s_idx].in_flight > 0u) {
        g_shells[s_idx].in_flight--;
    }
    pthread_mutex_unlock(&g_adm_jni_mu);

    if (handle == 0) {
        /* Close dbh while shell in_flight is still held so concurrent nativeShellDestroy cannot UAF the shell. */
        (void)adm_db_set_durability_lost_cb(dbh, NULL, NULL);
        (void)adm_db_close(dbh);
        free(dur_state);
        release_shell(s_idx, s_gen);
        write_open_flags(env, out_flags, ADM_ERR_CAPACITY_EXCEEDED, 0, 0);
        return 0;
    }

    write_open_flags(env, out_flags, ADM_OK, writable, degraded);
    return handle;
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbExecRaw(
    JNIEnv *env,
    jclass clazz,
    jlong db_handle,
    jbyteArray req_bytes,
    jintArray out_status
) {
    (void)clazz;
    if (env == NULL || req_bytes == NULL) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }

    jsize req_len = (*env)->GetArrayLength(env, req_bytes);
    if (req_len <= 0 || (size_t)req_len > ADM_JNI_MAX_REQ_BYTES || (*env)->ExceptionCheck(env)) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }

    uint32_t idx = 0u;
    uint32_t gen = 0u;
    if (!unpack_handle(db_handle, ADM_JNI_MAX_DBS, &idx, &gen)) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }

    AdmDbHandle *dbh = NULL;
    uint8_t *resp_buf = NULL;
    int32_t lock_err = ADM_OK;
    pthread_mutex_lock(&g_adm_jni_mu);
    AdmJniDbSlot *slot = &g_dbs[idx];
    if (!slot->in_use || slot->gen != gen || slot->handle == NULL) {
        lock_err = ADM_ERR_BAD_ARG;
    } else if (slot->busy) {
        lock_err = ADM_ERR_LOCKED;
    } else if (!pthread_equal(slot->owner_thread, pthread_self())) {
        lock_err = ADM_ERR_BAD_ARG;
    } else {
        slot->busy = true;
        dbh = slot->handle;
        resp_buf = slot->resp_buf;
    }
    pthread_mutex_unlock(&g_adm_jni_mu);

    if (lock_err != ADM_OK) {
        write_status(env, out_status, lock_err);
        return NULL;
    }

    if (resp_buf == NULL) {
        resp_buf = (uint8_t *)malloc(ADM_JNI_MAX_RESP_BYTES);
        if (resp_buf != NULL) {
            pthread_mutex_lock(&g_adm_jni_mu);
            g_dbs[idx].resp_buf = resp_buf;
            pthread_mutex_unlock(&g_adm_jni_mu);
        }
    }
    uint8_t *req_buf = (uint8_t *)malloc((size_t)req_len);
    if (req_buf == NULL || resp_buf == NULL) {
        free(req_buf);
        pthread_mutex_lock(&g_adm_jni_mu);
        g_dbs[idx].busy = false;
        pthread_mutex_unlock(&g_adm_jni_mu);
        write_status(env, out_status, ADM_ERR_CAPACITY_EXCEEDED);
        return NULL;
    }

    (*env)->GetByteArrayRegion(env, req_bytes, 0, req_len, (jbyte *)req_buf);
    if ((*env)->ExceptionCheck(env)) {
        free(req_buf);
        pthread_mutex_lock(&g_adm_jni_mu);
        g_dbs[idx].busy = false;
        pthread_mutex_unlock(&g_adm_jni_mu);
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }

    size_t resp_len = 0u;
    int32_t rc = adm_db_exec_raw(
        dbh,
        req_buf,
        (size_t)req_len,
        resp_buf,
        ADM_JNI_MAX_RESP_BYTES,
        &resp_len
    );
    free(req_buf);

    jbyteArray out = NULL;
    if (rc == ADM_OK) {
        if (resp_len > ADM_JNI_MAX_RESP_BYTES) {
            rc = ADM_ERR_BAD_RECORD;
        } else {
            out = make_jbyte_array(env, resp_buf, resp_len);
            if (out == NULL) {
                rc = ADM_ERR_CAPACITY_EXCEEDED;
            }
        }
    }

    pthread_mutex_lock(&g_adm_jni_mu);
    g_dbs[idx].busy = false;
    pthread_mutex_unlock(&g_adm_jni_mu);

    write_status(env, out_status, rc);
    return out;
}

static int32_t acquire_db_slot_with_buf(
    jlong db_handle,
    uint32_t *out_idx,
    AdmDbHandle **out_dbh,
    uint8_t **out_resp_buf
) {
    uint32_t idx = 0u;
    uint32_t gen = 0u;
    if (!unpack_handle(db_handle, ADM_JNI_MAX_DBS, &idx, &gen)) {
        return ADM_ERR_BAD_ARG;
    }
    AdmDbHandle *dbh = NULL;
    uint8_t *resp_buf = NULL;
    int32_t err = ADM_OK;

    pthread_mutex_lock(&g_adm_jni_mu);
    AdmJniDbSlot *slot = &g_dbs[idx];
    if (!slot->in_use || slot->gen != gen || slot->handle == NULL) {
        err = ADM_ERR_BAD_ARG;
    } else if (slot->busy) {
        err = ADM_ERR_LOCKED;
    } else if (!pthread_equal(slot->owner_thread, pthread_self())) {
        err = ADM_ERR_BAD_ARG;
    } else {
        slot->busy = true;
        dbh = slot->handle;
        resp_buf = slot->resp_buf;
    }
    pthread_mutex_unlock(&g_adm_jni_mu);

    if (err != ADM_OK) {
        return err;
    }
    if (out_resp_buf != NULL) {
        if (resp_buf == NULL) {
            resp_buf = (uint8_t *)malloc(ADM_JNI_MAX_RESP_BYTES);
            if (resp_buf == NULL) {
                pthread_mutex_lock(&g_adm_jni_mu);
                g_dbs[idx].busy = false;
                pthread_mutex_unlock(&g_adm_jni_mu);
                return ADM_ERR_CAPACITY_EXCEEDED;
            }
            pthread_mutex_lock(&g_adm_jni_mu);
            g_dbs[idx].resp_buf = resp_buf;
            pthread_mutex_unlock(&g_adm_jni_mu);
        }
        *out_resp_buf = resp_buf;
    }
    *out_idx = idx;
    *out_dbh = dbh;
    return ADM_OK;
}

static void release_db_slot(uint32_t idx) {
    pthread_mutex_lock(&g_adm_jni_mu);
    g_dbs[idx].busy = false;
    pthread_mutex_unlock(&g_adm_jni_mu);
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbWriteRaw(
    JNIEnv *env,
    jclass clazz,
    jlong db_handle,
    jbyteArray req_bytes,
    jboolean explicit_flush,
    jintArray out_status
) {
    (void)clazz;
    if (env == NULL || req_bytes == NULL) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }
    jsize req_len = (*env)->GetArrayLength(env, req_bytes);
    if (req_len <= 0 || (size_t)req_len > ADM_JNI_MAX_REQ_BYTES || (*env)->ExceptionCheck(env)) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }
    uint32_t idx = 0u;
    AdmDbHandle *dbh = NULL;
    uint8_t *resp_buf = NULL;
    int32_t err = acquire_db_slot_with_buf(db_handle, &idx, &dbh, &resp_buf);
    if (err != ADM_OK) {
        write_status(env, out_status, err);
        return NULL;
    }
    uint8_t *req_buf = (uint8_t *)malloc((size_t)req_len);
    if (req_buf == NULL) {
        release_db_slot(idx);
        write_status(env, out_status, ADM_ERR_CAPACITY_EXCEEDED);
        return NULL;
    }
    (*env)->GetByteArrayRegion(env, req_bytes, 0, req_len, (jbyte *)req_buf);
    if ((*env)->ExceptionCheck(env)) {
        free(req_buf);
        release_db_slot(idx);
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }
    size_t resp_len = 0u;
    int32_t rc = adm_db_write_raw(
        dbh,
        req_buf,
        (size_t)req_len,
        explicit_flush != JNI_FALSE ? 1 : 0,
        resp_buf,
        ADM_JNI_MAX_RESP_BYTES,
        &resp_len
    );
    free(req_buf);

    jbyteArray out = NULL;
    if (rc == ADM_OK) {
        if (resp_len > ADM_JNI_MAX_RESP_BYTES) {
            rc = ADM_ERR_BAD_RECORD;
        } else {
            out = make_jbyte_array(env, resp_buf, resp_len);
            if (out == NULL) {
                /* Write already committed in the engine; do not invite duplicate retry. */
                rc = ADM_ERR_UNKNOWN_OUTCOME;
            }
        }
    }
    release_db_slot(idx);
    write_status(env, out_status, rc);
    return out;
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbFlush(
    JNIEnv *env,
    jclass clazz,
    jlong db_handle,
    jlongArray out_flushed_lsn
) {
    (void)clazz;
    if (env == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    uint32_t idx = 0u;
    AdmDbHandle *dbh = NULL;
    int32_t err = acquire_db_slot_with_buf(db_handle, &idx, &dbh, NULL);
    if (err != ADM_OK) {
        return (jint)err;
    }
    uint64_t flushed_lsn = 0u;
    int32_t rc = adm_db_flush(dbh, &flushed_lsn);
    release_db_slot(idx);

    if (rc == ADM_OK && out_flushed_lsn != NULL && !(*env)->ExceptionCheck(env)) {
        jsize len = (*env)->GetArrayLength(env, out_flushed_lsn);
        if (len >= 1 && !(*env)->ExceptionCheck(env)) {
            jlong v = (jlong)flushed_lsn;
            (*env)->SetLongArrayRegion(env, out_flushed_lsn, 0, 1, &v);
            if ((*env)->ExceptionCheck(env)) {
                return ADM_ERR_IO;
            }
        }
    }
    return (jint)rc;
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbMaintainCheckpoint(
    JNIEnv *env,
    jclass clazz,
    jlong db_handle,
    jintArray out_status
) {
    (void)clazz;
    if (env == NULL) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }
    uint32_t idx = 0u;
    AdmDbHandle *dbh = NULL;
    uint8_t *resp_buf = NULL;
    int32_t err = acquire_db_slot_with_buf(db_handle, &idx, &dbh, &resp_buf);
    if (err != ADM_OK) {
        write_status(env, out_status, err);
        return NULL;
    }
    size_t resp_len = 0u;
    int32_t rc = adm_db_maintain_checkpoint(
        dbh,
        resp_buf,
        ADM_JNI_MAX_RESP_BYTES,
        &resp_len
    );
    jbyteArray out = NULL;
    if (rc == ADM_OK) {
        if (resp_len > ADM_JNI_MAX_RESP_BYTES) {
            rc = ADM_ERR_BAD_RECORD;
        } else {
            out = make_jbyte_array(env, resp_buf, resp_len);
            if (out == NULL) {
                rc = ADM_ERR_CAPACITY_EXCEEDED;
            }
        }
    }
    release_db_slot(idx);
    write_status(env, out_status, rc);
    return out;
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbSyncStepDurable(
    JNIEnv *env,
    jclass clazz,
    jlong db_handle,
    jbyteArray req_bytes,
    jintArray out_status
) {
    (void)clazz;
    if (env == NULL || req_bytes == NULL) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }
    jsize req_len = (*env)->GetArrayLength(env, req_bytes);
    if (req_len <= 0 || (size_t)req_len > ADM_JNI_MAX_REQ_BYTES || (*env)->ExceptionCheck(env)) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }
    uint32_t idx = 0u;
    AdmDbHandle *dbh = NULL;
    uint8_t *resp_buf = NULL;
    int32_t err = acquire_db_slot_with_buf(db_handle, &idx, &dbh, &resp_buf);
    if (err != ADM_OK) {
        write_status(env, out_status, err);
        return NULL;
    }
    uint8_t *req_buf = (uint8_t *)malloc((size_t)req_len);
    if (req_buf == NULL) {
        release_db_slot(idx);
        write_status(env, out_status, ADM_ERR_CAPACITY_EXCEEDED);
        return NULL;
    }
    (*env)->GetByteArrayRegion(env, req_bytes, 0, req_len, (jbyte *)req_buf);
    if ((*env)->ExceptionCheck(env)) {
        free(req_buf);
        release_db_slot(idx);
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }
    size_t resp_len = 0u;
    int32_t rc = adm_db_sync_step_durable(
        dbh,
        req_buf,
        (size_t)req_len,
        resp_buf,
        ADM_JNI_MAX_RESP_BYTES,
        &resp_len
    );
    free(req_buf);

    jbyteArray out = NULL;
    if (rc == ADM_OK) {
        if (resp_len > ADM_JNI_MAX_RESP_BYTES) {
            rc = ADM_ERR_BAD_RECORD;
        } else {
            out = make_jbyte_array(env, resp_buf, resp_len);
            if (out == NULL) {
                /* Sync step already committed in the engine; do not invite duplicate retry. */
                rc = ADM_ERR_UNKNOWN_OUTCOME;
            }
        }
    }
    release_db_slot(idx);
    write_status(env, out_status, rc);
    return out;
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeRandomBytes(
    JNIEnv *env,
    jclass clazz,
    jint length
) {
    (void)clazz;
    if (env == NULL || length <= 0 || length > 4096) {
        return NULL;
    }
    uint8_t buf[4096];
    if (adm_shell_random_bytes(buf, (size_t)length) != ADM_OK) {
        return NULL;
    }
    return make_jbyte_array(env, buf, (size_t)length);
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeSetDurabilityLostCallback(
    JNIEnv *env,
    jclass clazz,
    jlong db_handle,
    jboolean enabled
) {
    (void)env;
    (void)clazz;
    uint32_t idx = 0u;
    uint32_t gen = 0u;
    if (!unpack_handle(db_handle, ADM_JNI_MAX_DBS, &idx, &gen)) {
        return ADM_ERR_BAD_ARG;
    }

    AdmDbHandle *dbh = NULL;
    AdmJniDurLossState *dur_state = NULL;
    int32_t lock_err = ADM_OK;
    pthread_mutex_lock(&g_adm_jni_mu);
    AdmJniDbSlot *slot = &g_dbs[idx];
    if (!slot->in_use || slot->gen != gen || slot->handle == NULL) {
        lock_err = ADM_ERR_BAD_ARG;
    } else if (slot->busy) {
        lock_err = ADM_ERR_LOCKED;
    } else if (!pthread_equal(slot->owner_thread, pthread_self())) {
        lock_err = ADM_ERR_BAD_ARG;
    } else {
        slot->busy = true;
        dbh = slot->handle;
        dur_state = slot->dur_state;
    }
    pthread_mutex_unlock(&g_adm_jni_mu);

    if (lock_err != ADM_OK) {
        return (jint)lock_err;
    }

    int32_t rc = enabled != JNI_FALSE
        ? adm_db_set_durability_lost_cb(dbh, adm_jni_dur_lost_cb, dur_state)
        : adm_db_set_durability_lost_cb(dbh, NULL, NULL);

    pthread_mutex_lock(&g_adm_jni_mu);
    g_dbs[idx].busy = false;
    pthread_mutex_unlock(&g_adm_jni_mu);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativePollDurabilityLoss(
    JNIEnv *env,
    jclass clazz,
    jlong db_handle,
    jlongArray out_range
) {
    (void)clazz;
    if (env == NULL || out_range == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    jsize len = (*env)->GetArrayLength(env, out_range);
    if (len < 2 || (*env)->ExceptionCheck(env)) {
        return ADM_ERR_BAD_ARG;
    }

    uint32_t idx = 0u;
    uint32_t gen = 0u;
    if (!unpack_handle(db_handle, ADM_JNI_MAX_DBS, &idx, &gen)) {
        return ADM_ERR_BAD_ARG;
    }

    bool had_loss = false;
    uint64_t from_lsn = 0u;
    uint64_t to_lsn = 0u;
    int32_t err = ADM_OK;

    pthread_mutex_lock(&g_adm_jni_mu);
    AdmJniDbSlot *slot = &g_dbs[idx];
    if (!slot->in_use || slot->gen != gen || slot->handle == NULL || slot->dur_state == NULL) {
        err = ADM_ERR_BAD_ARG;
    } else if (!pthread_equal(slot->owner_thread, pthread_self())) {
        err = ADM_ERR_BAD_ARG;
    } else if (slot->dur_state->recorded) {
        had_loss = true;
        from_lsn = slot->dur_state->from_lsn;
        to_lsn = slot->dur_state->to_lsn;
        slot->dur_state->recorded = false;
        slot->dur_state->from_lsn = 0u;
        slot->dur_state->to_lsn = 0u;
    }
    pthread_mutex_unlock(&g_adm_jni_mu);

    if (err != ADM_OK) {
        return (jint)err;
    }
    if (!had_loss) {
        return 0;
    }
    jlong vals[2];
    vals[0] = (jlong)from_lsn;
    vals[1] = (jlong)to_lsn;
    (*env)->SetLongArrayRegion(env, out_range, 0, 2, vals);
    if ((*env)->ExceptionCheck(env)) {
        return ADM_ERR_IO;
    }
    return 1;
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbClose(
    JNIEnv *env,
    jclass clazz,
    jlong db_handle
) {
    (void)clazz;
    return close_db_impl(env, db_handle, NULL);
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbCloseWithLoss(
    JNIEnv *env,
    jclass clazz,
    jlong db_handle,
    jlongArray out_loss_range
) {
    (void)clazz;
    return close_db_impl(env, db_handle, out_loss_range);
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbDestroy(
    JNIEnv *env,
    jclass clazz,
    jlong shell_handle,
    jstring db_name
) {
    (void)clazz;
    char name_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, db_name, name_buf, sizeof(name_buf)) != ADM_OK || name_buf[0] == '\0') {
        return ADM_ERR_BAD_ARG;
    }

    uint32_t s_idx = 0u;
    uint32_t s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) {
        return ADM_ERR_BAD_ARG;
    }

    int32_t rc = adm_db_destroy(shell, name_buf);
    release_shell(s_idx, s_gen);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeProfileLevel(
    JNIEnv *env,
    jclass clazz,
    jlong shell_handle
) {
    (void)env;
    (void)clazz;
    uint32_t s_idx = 0u;
    uint32_t s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) {
        return -1;
    }

    int32_t lvl = adm_db_profile_level(shell);
    release_shell(s_idx, s_gen);
    return (jint)lvl;
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeValidateBridgeStoreId(
    JNIEnv *env,
    jclass clazz,
    jstring store_id
) {
    (void)clazz;
    char id_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, store_id, id_buf, sizeof(id_buf)) != ADM_OK) {
        return ADM_ERR_BAD_ARG;
    }
    if (!is_valid_bridge_store_id(id_buf)) {
        return ADM_ERR_BAD_ARG;
    }
    return (jint)adm_bridge_validate_store_id(id_buf);
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeEmitLiveHint(
    JNIEnv *env,
    jclass clazz,
    jstring store_id,
    jstring query_tag,
    jlong generation
) {
    (void)clazz;
    if (generation < 0) {
        return ADM_ERR_BAD_ARG;
    }
    char store_buf[ADM_JNI_MAX_NAME_BYTES];
    char tag_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, store_id, store_buf, sizeof(store_buf)) != ADM_OK ||
        copy_jstring_utf8(env, query_tag, tag_buf, sizeof(tag_buf)) != ADM_OK) {
        return ADM_ERR_BAD_ARG;
    }
    if (!is_valid_bridge_store_id(store_buf) || !is_valid_bridge_query_tag(tag_buf)) {
        return ADM_ERR_BAD_ARG;
    }
    bool delivered = false;
    int32_t rc = adm_bridge_emit_hint(
        store_buf,
        tag_buf,
        (uint64_t)generation,
        adm_jni_live_hint_cb,
        &delivered
    );
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDetectDurabilityClass(
    JNIEnv *env,
    jclass clazz,
    jlong shell_handle,
    jintArray out_class
) {
    (void)clazz;
    if (env == NULL || out_class == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    uint32_t s_idx = 0u;
    uint32_t s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) {
        return ADM_ERR_BAD_ARG;
    }

    int32_t cls = 0;
    int32_t rc = adm_shell_detect_class(shell, &cls);
    release_shell(s_idx, s_gen);
    if (rc == ADM_OK) {
        write_status(env, out_class, cls);
    }
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeFreeSpaceBytes(
    JNIEnv *env,
    jclass clazz,
    jlong shell_handle,
    jlongArray out_bytes
) {
    (void)clazz;
    if (env == NULL || out_bytes == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    jsize len = (*env)->GetArrayLength(env, out_bytes);
    if (len < 1 || (*env)->ExceptionCheck(env)) {
        return ADM_ERR_BAD_ARG;
    }

    uint32_t s_idx = 0u;
    uint32_t s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) {
        return ADM_ERR_BAD_ARG;
    }

    uint64_t bytes = 0u;
    int32_t rc = adm_shell_free_space(shell, &bytes);
    release_shell(s_idx, s_gen);
    if (rc == ADM_OK) {
        jlong clamped = bytes > (uint64_t)INT64_MAX ? (jlong)INT64_MAX : (jlong)bytes;
        (*env)->SetLongArrayRegion(env, out_bytes, 0, 1, &clamped);
        if ((*env)->ExceptionCheck(env)) {
            return ADM_ERR_IO;
        }
    }
    return (jint)rc;
}

/* Copy 32-byte key material from Java byte[] via GetByteArrayRegion (zero pins); caller MUST wipe out_buf. */
static int32_t copy_jkey32(JNIEnv *env, jbyteArray arr, uint8_t out_buf[ADM_SEAL_KEY_BYTES], bool optional,
                           bool *out_present) {
    *out_present = false;
    if (arr == NULL) {
        return optional ? ADM_OK : ADM_ERR_WRONG_KEY;
    }
    jsize n = (*env)->GetArrayLength(env, arr);
    if ((*env)->ExceptionCheck(env)) {
        return ADM_ERR_BAD_ARG;
    }
    if (n == 0 && optional) {
        return ADM_OK;
    }
    if (n != (jsize)ADM_SEAL_KEY_BYTES) {
        return ADM_ERR_WRONG_KEY;
    }
    (*env)->GetByteArrayRegion(env, arr, 0, n, (jbyte *)out_buf);
    if ((*env)->ExceptionCheck(env)) {
        adm_seal_wipe_bytes(out_buf, ADM_SEAL_KEY_BYTES);
        return ADM_ERR_BAD_ARG;
    }
    *out_present = true;
    return ADM_OK;
}

static bool validate_jint_array_len(JNIEnv *env, jintArray arr, jsize min_len) {
    if (env == NULL || arr == NULL || (*env)->ExceptionCheck(env)) {
        return false;
    }
    jsize n = (*env)->GetArrayLength(env, arr);
    if ((*env)->ExceptionCheck(env) || n < min_len) {
        return false;
    }
    return true;
}

static bool validate_jlong_array_len(JNIEnv *env, jlongArray arr, jsize min_len) {
    if (env == NULL || arr == NULL || (*env)->ExceptionCheck(env)) {
        return false;
    }
    jsize n = (*env)->GetArrayLength(env, arr);
    if ((*env)->ExceptionCheck(env) || n < min_len) {
        return false;
    }
    return true;
}

static void write_int3(JNIEnv *env, jintArray arr, int32_t a, int32_t b, int32_t c) {
    if (env == NULL || arr == NULL || (*env)->ExceptionCheck(env)) {
        return;
    }
    jsize len = (*env)->GetArrayLength(env, arr);
    if (len < 3 || (*env)->ExceptionCheck(env)) {
        return;
    }
    jint vals[3] = { (jint)a, (jint)b, (jint)c };
    (*env)->SetIntArrayRegion(env, arr, 0, 3, vals);
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbCreateSealed(
    JNIEnv *env,
    jclass clazz,
    jlong shell_handle,
    jstring db_name,
    jint dur_mode,
    jlong heap_budget_bytes,
    jbyteArray db_id,
    jbyteArray dek_atrest,
    jlong group_id,
    jbyteArray dek_sync,
    jbyteArray create_req,
    jintArray out_status
) {
    (void)clazz;
    if (env == NULL || (*env)->ExceptionCheck(env)) {
        return NULL;
    }
    if (!validate_jint_array_len(env, out_status, 1)) {
        return NULL;
    }
    if (create_req == NULL || heap_budget_bytes < 0 || group_id < 0 || group_id > ADM_JNI_U60_MAX) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }

    char name_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, db_name, name_buf, sizeof(name_buf)) != ADM_OK || name_buf[0] == '\0') {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }

    uint8_t did_buf[ADM_SEAL_DB_ID_BYTES];
    uint8_t ar_buf[ADM_SEAL_KEY_BYTES];
    uint8_t sy_buf[ADM_SEAL_KEY_BYTES];
    memset(did_buf, 0, sizeof(did_buf));
    memset(ar_buf, 0, sizeof(ar_buf));
    memset(sy_buf, 0, sizeof(sy_buf));
    bool did_ok = false, ar_ok = false, sy_ok = false;
    int32_t kst = copy_jkey32(env, db_id, did_buf, false, &did_ok);
    if (kst == ADM_OK) kst = copy_jkey32(env, dek_atrest, ar_buf, false, &ar_ok);
    if (kst == ADM_OK) kst = copy_jkey32(env, dek_sync, sy_buf, true, &sy_ok);
    if (kst != ADM_OK) {
        adm_seal_wipe_bytes(did_buf, sizeof(did_buf));
        adm_seal_wipe_bytes(ar_buf, sizeof(ar_buf));
        adm_seal_wipe_bytes(sy_buf, sizeof(sy_buf));
        write_status(env, out_status, kst);
        return NULL;
    }

    jsize req_len = (*env)->GetArrayLength(env, create_req);
    if ((*env)->ExceptionCheck(env) || req_len <= 0 || (size_t)req_len > ADM_JNI_MAX_REQ_BYTES) {
        adm_seal_wipe_bytes(did_buf, sizeof(did_buf));
        adm_seal_wipe_bytes(ar_buf, sizeof(ar_buf));
        adm_seal_wipe_bytes(sy_buf, sizeof(sy_buf));
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }

    uint32_t s_idx = 0u, s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) {
        adm_seal_wipe_bytes(did_buf, sizeof(did_buf));
        adm_seal_wipe_bytes(ar_buf, sizeof(ar_buf));
        adm_seal_wipe_bytes(sy_buf, sizeof(sy_buf));
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }

    uint8_t *req_buf = (uint8_t *)malloc((size_t)req_len);
    uint8_t *resp_buf = (uint8_t *)malloc(ADM_JNI_MAX_RESP_BYTES);
    if (req_buf == NULL || resp_buf == NULL) {
        free(req_buf);
        free(resp_buf);
        release_shell(s_idx, s_gen);
        adm_seal_wipe_bytes(did_buf, sizeof(did_buf));
        adm_seal_wipe_bytes(ar_buf, sizeof(ar_buf));
        adm_seal_wipe_bytes(sy_buf, sizeof(sy_buf));
        write_status(env, out_status, ADM_ERR_CAPACITY_EXCEEDED);
        return NULL;
    }

    (*env)->GetByteArrayRegion(env, create_req, 0, req_len, (jbyte *)req_buf);
    if ((*env)->ExceptionCheck(env)) {
        free(req_buf);
        free(resp_buf);
        release_shell(s_idx, s_gen);
        adm_seal_wipe_bytes(did_buf, sizeof(did_buf));
        adm_seal_wipe_bytes(ar_buf, sizeof(ar_buf));
        adm_seal_wipe_bytes(sy_buf, sizeof(sy_buf));
        return NULL;
    }

    AdmSealKeyConfig scfg;
    memset(&scfg, 0, sizeof(scfg));
    scfg.db_id = did_buf;
    scfg.db_id_len = sizeof(did_buf);
    scfg.dek_atrest = ar_buf;
    scfg.dek_atrest_len = sizeof(ar_buf);
    scfg.group_id = (uint64_t)group_id;
    scfg.dek_sync = sy_ok ? sy_buf : NULL;
    scfg.dek_sync_len = sy_ok ? sizeof(sy_buf) : 0u;

    size_t resp_len = 0u;
    int32_t rc = ADM_ERR_UNSUPPORTED_PROFILE;
    if (adm_db_create_sealed != NULL) {
        rc = adm_db_create_sealed(
            shell, name_buf, (int32_t)dur_mode, (uint64_t)heap_budget_bytes, &scfg,
            req_buf, (size_t)req_len, resp_buf, ADM_JNI_MAX_RESP_BYTES, &resp_len
        );
    }
    adm_seal_wipe_bytes(did_buf, sizeof(did_buf));
    adm_seal_wipe_bytes(ar_buf, sizeof(ar_buf));
    adm_seal_wipe_bytes(sy_buf, sizeof(sy_buf));
    release_shell(s_idx, s_gen);
    free(req_buf);

    jbyteArray out = NULL;
    if (rc == ADM_OK) {
        if (resp_len > ADM_JNI_MAX_RESP_BYTES) {
            rc = ADM_ERR_BAD_RECORD;
        } else {
            out = make_jbyte_array(env, resp_buf, resp_len);
            if (out == NULL) {
                rc = ADM_ERR_CAPACITY_EXCEEDED;
            }
        }
    }
    free(resp_buf);
    write_status(env, out_status, rc);
    return out;
}

JNIEXPORT jlong JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbOpenSealed(
    JNIEnv *env,
    jclass clazz,
    jlong shell_handle,
    jstring db_name,
    jboolean require_writable,
    jbyteArray db_id,
    jbyteArray dek_atrest,
    jlong group_id,
    jbyteArray dek_sync,
    jlong min_generation,
    jintArray out_flags
) {
    (void)clazz;
    if (env == NULL || (*env)->ExceptionCheck(env)) {
        return 0;
    }
    if (!validate_jint_array_len(env, out_flags, 3)) {
        write_status(env, out_flags, ADM_ERR_BAD_ARG);
        return 0;
    }
    if (group_id < 0 || group_id > ADM_JNI_U60_MAX ||
        min_generation < 0 || min_generation > ADM_JNI_U60_MAX) {
        write_open_flags(env, out_flags, ADM_ERR_BAD_ARG, 0, 0);
        return 0;
    }

    char name_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, db_name, name_buf, sizeof(name_buf)) != ADM_OK || name_buf[0] == '\0') {
        write_open_flags(env, out_flags, ADM_ERR_BAD_ARG, 0, 0);
        return 0;
    }

    uint8_t did_buf[ADM_SEAL_DB_ID_BYTES];
    uint8_t ar_buf[ADM_SEAL_KEY_BYTES];
    uint8_t sy_buf[ADM_SEAL_KEY_BYTES];
    memset(did_buf, 0, sizeof(did_buf));
    memset(ar_buf, 0, sizeof(ar_buf));
    memset(sy_buf, 0, sizeof(sy_buf));
    bool did_ok = false, ar_ok = false, sy_ok = false;
    int32_t kst = copy_jkey32(env, db_id, did_buf, false, &did_ok);
    if (kst == ADM_OK) kst = copy_jkey32(env, dek_atrest, ar_buf, false, &ar_ok);
    if (kst == ADM_OK) kst = copy_jkey32(env, dek_sync, sy_buf, true, &sy_ok);
    if (kst != ADM_OK) {
        adm_seal_wipe_bytes(did_buf, sizeof(did_buf));
        adm_seal_wipe_bytes(ar_buf, sizeof(ar_buf));
        adm_seal_wipe_bytes(sy_buf, sizeof(sy_buf));
        write_open_flags(env, out_flags, kst, 0, 0);
        return 0;
    }

    uint32_t s_idx = 0u, s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) {
        adm_seal_wipe_bytes(did_buf, sizeof(did_buf));
        adm_seal_wipe_bytes(ar_buf, sizeof(ar_buf));
        adm_seal_wipe_bytes(sy_buf, sizeof(sy_buf));
        write_open_flags(env, out_flags, ADM_ERR_BAD_ARG, 0, 0);
        return 0;
    }

    AdmJniDurLossState *dur_state = (AdmJniDurLossState *)calloc(1u, sizeof(AdmJniDurLossState));
    if (dur_state == NULL) {
        adm_seal_wipe_bytes(did_buf, sizeof(did_buf));
        adm_seal_wipe_bytes(ar_buf, sizeof(ar_buf));
        adm_seal_wipe_bytes(sy_buf, sizeof(sy_buf));
        release_shell(s_idx, s_gen);
        write_open_flags(env, out_flags, ADM_ERR_CAPACITY_EXCEEDED, 0, 0);
        return 0;
    }

    AdmSealKeyConfig scfg;
    memset(&scfg, 0, sizeof(scfg));
    scfg.db_id = did_buf;
    scfg.db_id_len = sizeof(did_buf);
    scfg.dek_atrest = ar_buf;
    scfg.dek_atrest_len = sizeof(ar_buf);
    scfg.group_id = (uint64_t)group_id;
    scfg.dek_sync = sy_ok ? sy_buf : NULL;
    scfg.dek_sync_len = sy_ok ? sizeof(sy_buf) : 0u;
    scfg.min_generation = (uint64_t)min_generation;

    AdmDbHandle *dbh = NULL;
    int32_t writable = 0, degraded = 0;
    int32_t rc = ADM_ERR_UNSUPPORTED_PROFILE;
    if (adm_db_open_sealed != NULL) {
        rc = adm_db_open_sealed(
            shell, name_buf, require_writable != JNI_FALSE ? 1 : 0, &scfg,
            &dbh, &writable, &degraded
        );
    }
    adm_seal_wipe_bytes(did_buf, sizeof(did_buf));
    adm_seal_wipe_bytes(ar_buf, sizeof(ar_buf));
    adm_seal_wipe_bytes(sy_buf, sizeof(sy_buf));

    if (rc != ADM_OK || dbh == NULL) {
        free(dur_state);
        release_shell(s_idx, s_gen);
        write_open_flags(env, out_flags, rc != ADM_OK ? rc : ADM_ERR_IO, writable, degraded);
        return 0;
    }

    (void)adm_db_set_durability_lost_cb(dbh, adm_jni_dur_lost_cb, dur_state);

    pthread_mutex_lock(&g_adm_jni_mu);
    jlong handle = 0;
    for (uint32_t i = 0u; i < ADM_JNI_MAX_DBS; i++) {
        if (!g_dbs[i].in_use) {
            uint32_t gen = next_gen_locked();
            g_dbs[i].handle = dbh;
            g_dbs[i].dur_state = dur_state;
            g_dbs[i].resp_buf = NULL;
            g_dbs[i].gen = gen;
            g_dbs[i].shell_idx = s_idx;
            g_dbs[i].shell_gen = s_gen;
            g_dbs[i].owner_thread = pthread_self();
            g_dbs[i].in_use = true;
            g_dbs[i].busy = false;
            g_shells[s_idx].open_dbs++;
            handle = pack_handle(i, gen);
            break;
        }
    }
    if (handle != 0 && g_shells[s_idx].in_flight > 0u) {
        g_shells[s_idx].in_flight--;
    }
    pthread_mutex_unlock(&g_adm_jni_mu);

    if (handle == 0) {
        (void)adm_db_set_durability_lost_cb(dbh, NULL, NULL);
        (void)adm_db_close(dbh);
        free(dur_state);
        release_shell(s_idx, s_gen);
        write_open_flags(env, out_flags, ADM_ERR_CAPACITY_EXCEEDED, 0, 0);
        return 0;
    }

    write_open_flags(env, out_flags, ADM_OK, writable, degraded);
    if ((*env)->ExceptionCheck(env)) {
        /* Roll back newly opened handle via close_db_impl so shell open_dbs stays counted across adm_db_close. */
        (void)adm_db_set_durability_lost_cb(dbh, NULL, NULL);
        (void)close_db_impl(NULL, handle, NULL);
        return 0;
    }
    return handle;
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbManifestGeneration(
    JNIEnv *env,
    jclass clazz,
    jlong db_handle,
    jlongArray out_gen
) {
    (void)clazz;
    if (env == NULL || (*env)->ExceptionCheck(env)) {
        return ADM_ERR_BAD_ARG;
    }
    if (!validate_jlong_array_len(env, out_gen, 1)) {
        return ADM_ERR_BAD_ARG;
    }
    uint32_t idx = 0u;
    AdmDbHandle *dbh = NULL;
    uint8_t *unused_buf = NULL;
    int32_t ast = acquire_db_slot_with_buf(db_handle, &idx, &dbh, &unused_buf);
    if (ast != ADM_OK) {
        return ast;
    }
    uint64_t gen = 0u;
    int32_t rc = ADM_ERR_UNSUPPORTED_PROFILE;
    if (adm_db_manifest_generation != NULL) {
        rc = adm_db_manifest_generation(dbh, &gen);
    }
    release_db_slot(idx);
    if (rc == ADM_OK) {
        jlong jg = (jlong)gen;
        (*env)->SetLongArrayRegion(env, out_gen, 0, 1, &jg);
        if ((*env)->ExceptionCheck(env)) {
            return ADM_ERR_BAD_ARG;
        }
    }
    return rc;
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbSyncSeal(
    JNIEnv *env,
    jclass clazz,
    jlong db_handle,
    jint direction,
    jbyteArray raw_admc,
    jintArray out_status
) {
    (void)clazz;
    if (env == NULL || (*env)->ExceptionCheck(env)) {
        return NULL;
    }
    if (!validate_jint_array_len(env, out_status, 1)) {
        return NULL;
    }
    if (raw_admc == NULL) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }
    jsize in_len = (*env)->GetArrayLength(env, raw_admc);
    if ((*env)->ExceptionCheck(env) || in_len <= 0 || (size_t)in_len > ADM_JNI_MAX_REQ_BYTES) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }

    uint32_t idx = 0u;
    AdmDbHandle *dbh = NULL;
    uint8_t *out_buf = NULL;
    int32_t ast = acquire_db_slot_with_buf(db_handle, &idx, &dbh, &out_buf);
    if (ast != ADM_OK) {
        write_status(env, out_status, ast);
        return NULL;
    }

    uint8_t *in_buf = (uint8_t *)malloc((size_t)in_len);
    if (in_buf == NULL) {
        release_db_slot(idx);
        write_status(env, out_status, ADM_ERR_CAPACITY_EXCEEDED);
        return NULL;
    }
    (*env)->GetByteArrayRegion(env, raw_admc, 0, in_len, (jbyte *)in_buf);
    if ((*env)->ExceptionCheck(env)) {
        free(in_buf);
        release_db_slot(idx);
        return NULL;
    }

    size_t out_len = 0u;
    int32_t rc = ADM_ERR_UNSUPPORTED_PROFILE;
    if (adm_db_sync_seal != NULL) {
        rc = adm_db_sync_seal(
            dbh, (int32_t)direction, in_buf, (size_t)in_len,
            out_buf, ADM_JNI_MAX_RESP_BYTES, &out_len
        );
    }
    adm_seal_wipe_bytes(in_buf, (size_t)in_len);
    free(in_buf);

    jbyteArray res = NULL;
    if (rc == ADM_OK) {
        res = make_jbyte_array(env, out_buf, out_len);
        if (res == NULL) {
            rc = ADM_ERR_CAPACITY_EXCEEDED;
        }
    }
    release_db_slot(idx);
    write_status(env, out_status, rc);
    return res;
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbSyncOpen(
    JNIEnv *env,
    jclass clazz,
    jlong db_handle,
    jint expected_dir,
    jbyteArray sealed_env,
    jintArray out_status
) {
    (void)clazz;
    if (env == NULL || (*env)->ExceptionCheck(env)) {
        return NULL;
    }
    if (!validate_jint_array_len(env, out_status, 1)) {
        return NULL;
    }
    if (sealed_env == NULL) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }
    jsize in_len = (*env)->GetArrayLength(env, sealed_env);
    if ((*env)->ExceptionCheck(env) || in_len <= 0 || (size_t)in_len > ADM_JNI_MAX_REQ_BYTES) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }

    uint32_t idx = 0u;
    AdmDbHandle *dbh = NULL;
    uint8_t *out_buf = NULL;
    int32_t ast = acquire_db_slot_with_buf(db_handle, &idx, &dbh, &out_buf);
    if (ast != ADM_OK) {
        write_status(env, out_status, ast);
        return NULL;
    }

    uint8_t *in_buf = (uint8_t *)malloc((size_t)in_len);
    if (in_buf == NULL) {
        release_db_slot(idx);
        write_status(env, out_status, ADM_ERR_CAPACITY_EXCEEDED);
        return NULL;
    }
    (*env)->GetByteArrayRegion(env, sealed_env, 0, in_len, (jbyte *)in_buf);
    if ((*env)->ExceptionCheck(env)) {
        free(in_buf);
        release_db_slot(idx);
        return NULL;
    }

    size_t out_len = 0u;
    int32_t rc = ADM_ERR_UNSUPPORTED_PROFILE;
    if (adm_db_sync_open != NULL) {
        rc = adm_db_sync_open(
            dbh, (int32_t)expected_dir, in_buf, (size_t)in_len,
            out_buf, ADM_JNI_MAX_RESP_BYTES, &out_len
        );
    }
    free(in_buf);

    jbyteArray res = NULL;
    if (rc == ADM_OK) {
        res = make_jbyte_array(env, out_buf, out_len);
        if (res == NULL) {
            rc = ADM_ERR_CAPACITY_EXCEEDED;
        }
    }
    release_db_slot(idx);
    write_status(env, out_status, rc);
    return res;
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbSyncPassSealed(
    JNIEnv *env,
    jclass clazz,
    jlong db_handle,
    jstring peer_id,
    jlong pass_id,
    jlong budget_rts,
    jintArray out_meta
) {
    (void)clazz;
    if (env == NULL || (*env)->ExceptionCheck(env)) {
        return NULL;
    }
    if (!validate_jint_array_len(env, out_meta, 3)) {
        write_status(env, out_meta, ADM_ERR_BAD_ARG);
        return NULL;
    }
    char peer_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, peer_id, peer_buf, sizeof(peer_buf)) != ADM_OK || peer_buf[0] == '\0') {
        write_int3(env, out_meta, ADM_ERR_BAD_ARG, 0, 0);
        return NULL;
    }

    uint32_t idx = 0u;
    AdmDbHandle *dbh = NULL;
    uint8_t *out_buf = NULL;
    int32_t ast = acquire_db_slot_with_buf(db_handle, &idx, &dbh, &out_buf);
    if (ast != ADM_OK) {
        write_int3(env, out_meta, ast, 0, 0);
        return NULL;
    }

    size_t out_len = 0u;
    int32_t kind = 0, skew = 0;
    int32_t rc = ADM_ERR_UNSUPPORTED_PROFILE;
    if (adm_db_sync_pass_sealed != NULL) {
        rc = adm_db_sync_pass_sealed(
            dbh, peer_buf, (int64_t)pass_id, (int64_t)budget_rts,
            out_buf, ADM_JNI_MAX_RESP_BYTES, &out_len, &kind, &skew
        );
    }

    jbyteArray res = NULL;
    if (rc == ADM_OK) {
        res = make_jbyte_array(env, out_buf, out_len);
        if (res == NULL) {
            rc = ADM_ERR_CAPACITY_EXCEEDED;
        }
    }
    release_db_slot(idx);
    write_int3(env, out_meta, rc, kind, skew);
    return res;
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbSyncStepSealed(
    JNIEnv *env,
    jclass clazz,
    jlong db_handle,
    jint role,
    jstring peer_id,
    jbyteArray in_sealed_env,
    jlong pt_ms,
    jlong max_resp_rows,
    jintArray out_meta
) {
    (void)clazz;
    if (env == NULL || (*env)->ExceptionCheck(env)) {
        return NULL;
    }
    if (!validate_jint_array_len(env, out_meta, 3)) {
        write_status(env, out_meta, ADM_ERR_BAD_ARG);
        return NULL;
    }
    if (in_sealed_env == NULL || (role != 0 && role != 1) || pt_ms < 0 || max_resp_rows < 0) {
        write_int3(env, out_meta, ADM_ERR_BAD_ARG, 0, 0);
        return NULL;
    }
    char peer_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, peer_id, peer_buf, sizeof(peer_buf)) != ADM_OK || peer_buf[0] == '\0') {
        write_int3(env, out_meta, ADM_ERR_BAD_ARG, 0, 0);
        return NULL;
    }
    jsize in_len = (*env)->GetArrayLength(env, in_sealed_env);
    if ((*env)->ExceptionCheck(env) || in_len <= 0 || (size_t)in_len > ADM_JNI_MAX_REQ_BYTES) {
        write_int3(env, out_meta, ADM_ERR_BAD_ARG, 0, 0);
        return NULL;
    }

    uint32_t idx = 0u;
    AdmDbHandle *dbh = NULL;
    uint8_t *out_buf = NULL;
    int32_t ast = acquire_db_slot_with_buf(db_handle, &idx, &dbh, &out_buf);
    if (ast != ADM_OK) {
        write_int3(env, out_meta, ast, 0, 0);
        return NULL;
    }

    uint8_t *in_buf = (uint8_t *)malloc((size_t)in_len);
    if (in_buf == NULL) {
        release_db_slot(idx);
        write_int3(env, out_meta, ADM_ERR_CAPACITY_EXCEEDED, 0, 0);
        return NULL;
    }

    (*env)->GetByteArrayRegion(env, in_sealed_env, 0, in_len, (jbyte *)in_buf);
    if ((*env)->ExceptionCheck(env)) {
        free(in_buf);
        release_db_slot(idx);
        return NULL;
    }

    size_t out_len = 0u;
    int32_t kind_or_changed = 0, skew = 0;
    int32_t rc = ADM_ERR_UNSUPPORTED_PROFILE;
    if (adm_db_sync_step_sealed != NULL) {
        rc = adm_db_sync_step_sealed(
            dbh, (int32_t)role, peer_buf, in_buf, (size_t)in_len,
            (int64_t)pt_ms, (int64_t)max_resp_rows,
            out_buf, ADM_JNI_MAX_RESP_BYTES, &out_len, &kind_or_changed, &skew
        );
    }
    free(in_buf);

    jbyteArray res = NULL;
    if (rc == ADM_OK) {
        res = make_jbyte_array(env, out_buf, out_len);
        if (res == NULL) {
            rc = ADM_ERR_CAPACITY_EXCEEDED;
        }
    }
    release_db_slot(idx);
    write_int3(env, out_meta, rc, kind_or_changed, skew);
    return res;
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeSetMmapEnabled(
    JNIEnv *env,
    jclass clazz,
    jlong shell_handle,
    jboolean enabled
) {
    (void)clazz;
    if (env != NULL && (*env)->ExceptionCheck(env)) {
        return ADM_ERR_BAD_ARG;
    }
    uint32_t s_idx = 0u;
    uint32_t s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    int32_t rc = ADM_ERR_UNSUPPORTED_PLATFORM;
    if (adm_shell_set_mmap_enabled != NULL) {
        rc = adm_shell_set_mmap_enabled(shell, enabled != JNI_FALSE);
    }
    release_shell(s_idx, s_gen);
    return (jint)rc;
}

JNIEXPORT jboolean JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeMmapEnabled(
    JNIEnv *env,
    jclass clazz,
    jlong shell_handle
) {
    (void)clazz;
    if (env != NULL && (*env)->ExceptionCheck(env)) {
        return JNI_FALSE;
    }
    uint32_t s_idx = 0u;
    uint32_t s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) {
        return JNI_FALSE;
    }
    bool enabled = false;
    if (adm_shell_mmap_enabled != NULL) {
        enabled = adm_shell_mmap_enabled(shell);
    }
    release_shell(s_idx, s_gen);
    return enabled ? JNI_TRUE : JNI_FALSE;
}

JNIEXPORT jlong JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeOpenWithOpts(
    JNIEnv *env,
    jclass clazz,
    jlong shell_handle,
    jstring db_name,
    jboolean require_writable,
    jint mmap_override,
    jbyteArray search_defs_admq,
    jintArray out_flags
) {
    (void)clazz;
    if (env == NULL || (*env)->ExceptionCheck(env)) {
        return 0;
    }
    if (!validate_jint_array_len(env, out_flags, 3)) {
        return 0;
    }
    if (mmap_override < 0 || mmap_override > 2) {
        write_open_flags(env, out_flags, ADM_ERR_BAD_ARG, 0, 0);
        return 0;
    }

    char name_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, db_name, name_buf, sizeof(name_buf)) != ADM_OK || name_buf[0] == '\0') {
        write_open_flags(env, out_flags, ADM_ERR_BAD_ARG, 0, 0);
        return 0;
    }

    uint8_t *defs_buf = NULL;
    size_t defs_n = 0u;
    if (search_defs_admq != NULL) {
        jsize defs_len = (*env)->GetArrayLength(env, search_defs_admq);
        if ((*env)->ExceptionCheck(env) || defs_len < 0 ||
            (size_t)defs_len > (ADM_JNI_MAX_REQ_BYTES - 20u)) {
            write_open_flags(env, out_flags, ADM_ERR_BAD_ARG, 0, 0);
            return 0;
        }
        if (defs_len > 0) {
            defs_buf = (uint8_t *)malloc((size_t)defs_len);
            if (defs_buf == NULL) {
                write_open_flags(env, out_flags, ADM_ERR_CAPACITY_EXCEEDED, 0, 0);
                return 0;
            }
            (*env)->GetByteArrayRegion(env, search_defs_admq, 0, defs_len, (jbyte *)defs_buf);
            if ((*env)->ExceptionCheck(env)) {
                free(defs_buf);
                return 0;
            }
            defs_n = (size_t)defs_len;
        }
    }

    uint32_t s_idx = 0u;
    uint32_t s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) {
        free(defs_buf);
        write_open_flags(env, out_flags, ADM_ERR_BAD_ARG, 0, 0);
        return 0;
    }

    AdmJniDurLossState *dur_state = (AdmJniDurLossState *)calloc(1u, sizeof(AdmJniDurLossState));
    if (dur_state == NULL) {
        free(defs_buf);
        release_shell(s_idx, s_gen);
        write_open_flags(env, out_flags, ADM_ERR_CAPACITY_EXCEEDED, 0, 0);
        return 0;
    }

    AdmOpenOpts opts;
    memset(&opts, 0, sizeof(opts));
    opts.require_writable = (require_writable != JNI_FALSE) ? 1 : 0;
    opts.mmap_override = (int32_t)mmap_override;
    opts.open_defs_mv = defs_buf;
    opts.open_defs_mv_len = defs_n;

    AdmDbHandle *dbh = NULL;
    int32_t writable = 0;
    int32_t degraded = 0;
    int32_t rc = ADM_ERR_UNSUPPORTED_PLATFORM;
    if (adm_db_open_with_opts != NULL) {
        rc = adm_db_open_with_opts(shell, name_buf, &opts, &dbh, &writable, &degraded);
    }
    free(defs_buf);

    if (rc != ADM_OK || dbh == NULL) {
        free(dur_state);
        release_shell(s_idx, s_gen);
        write_open_flags(env, out_flags, rc != ADM_OK ? rc : ADM_ERR_IO, writable, degraded);
        return 0;
    }

    (void)adm_db_set_durability_lost_cb(dbh, adm_jni_dur_lost_cb, dur_state);

    pthread_mutex_lock(&g_adm_jni_mu);
    jlong handle = 0;
    for (uint32_t i = 0u; i < ADM_JNI_MAX_DBS; i++) {
        if (!g_dbs[i].in_use) {
            uint32_t gen = next_gen_locked();
            g_dbs[i].handle = dbh;
            g_dbs[i].dur_state = dur_state;
            g_dbs[i].resp_buf = NULL;
            g_dbs[i].gen = gen;
            g_dbs[i].shell_idx = s_idx;
            g_dbs[i].shell_gen = s_gen;
            g_dbs[i].owner_thread = pthread_self();
            g_dbs[i].in_use = true;
            g_dbs[i].busy = false;
            g_shells[s_idx].open_dbs++;
            handle = pack_handle(i, gen);
            break;
        }
    }
    if (handle != 0 && g_shells[s_idx].in_flight > 0u) {
        g_shells[s_idx].in_flight--;
    }
    pthread_mutex_unlock(&g_adm_jni_mu);

    if (handle == 0) {
        (void)adm_db_set_durability_lost_cb(dbh, NULL, NULL);
        (void)adm_db_close(dbh);
        free(dur_state);
        release_shell(s_idx, s_gen);
        write_open_flags(env, out_flags, ADM_ERR_CAPACITY_EXCEEDED, 0, 0);
        return 0;
    }

    write_open_flags(env, out_flags, ADM_OK, writable, degraded);
    if ((*env)->ExceptionCheck(env)) {
        /* Keep shell open_dbs counted across callback removal and adm_db_close so concurrent
         * nativeShellDestroy cannot UAF the shell before teardown completes. */
        (void)adm_db_set_durability_lost_cb(dbh, NULL, NULL);
        (void)close_db_impl(NULL, handle, NULL);
        return 0;
    }
    return handle;
}

JNIEXPORT void JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeRequestCheckpointCancel(
    JNIEnv *env,
    jclass clazz,
    jlong db_handle
) {
    (void)env;
    (void)clazz;
    uint32_t idx = 0u;
    uint32_t gen = 0u;
    if (!unpack_handle(db_handle, ADM_JNI_MAX_DBS, &idx, &gen)) {
        return;
    }
    pthread_mutex_lock(&g_adm_jni_mu);
    AdmJniDbSlot *slot = &g_dbs[idx];
    if (slot->in_use && slot->gen == gen && slot->handle != NULL && adm_db_request_ckpt_cancel != NULL) {
        adm_db_request_ckpt_cancel(slot->handle);
    }
    pthread_mutex_unlock(&g_adm_jni_mu);
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeMappedSegmentCount(
    JNIEnv *env,
    jclass clazz,
    jlong db_handle
) {
    (void)clazz;
    if (env != NULL && (*env)->ExceptionCheck(env)) {
        return -1;
    }
    uint32_t idx = 0u;
    AdmDbHandle *dbh = NULL;
    int32_t ast = acquire_db_slot_with_buf(db_handle, &idx, &dbh, NULL);
    if (ast != ADM_OK) {
        return -1;
    }
    uint32_t cnt = 0u;
    if (adm_db_mapped_segment_count != NULL) {
        cnt = adm_db_mapped_segment_count(dbh);
    }
    release_db_slot(idx);
    return (jint)(cnt > (uint32_t)INT32_MAX ? (uint32_t)INT32_MAX : cnt);
}

JNIEXPORT jlong JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeOpenWithOpts2(
    JNIEnv *env,
    jclass clazz,
    jlong shell_handle,
    jstring db_name,
    jboolean require_writable,
    jint mmap_override,
    jint open_verify,
    jint seg_format,
    jbyteArray search_defs_admq,
    jintArray out_flags
) {
    (void)clazz;
    if (env == NULL || (*env)->ExceptionCheck(env)) {
        return 0;
    }
    if (!validate_jint_array_len(env, out_flags, 3)) {
        return 0;
    }
    if (mmap_override < 0 || mmap_override > 2 ||
        open_verify < 0 || open_verify > 2 ||
        seg_format < 0 || seg_format > 2) {
        write_open_flags(env, out_flags, ADM_ERR_BAD_ARG, 0, 0);
        return 0;
    }
    char name_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, db_name, name_buf, sizeof(name_buf)) != ADM_OK || name_buf[0] == '\0') {
        write_open_flags(env, out_flags, ADM_ERR_BAD_ARG, 0, 0);
        return 0;
    }

    uint8_t *defs_buf = NULL;
    size_t defs_n = 0u;
    if (search_defs_admq != NULL) {
        jsize defs_len = (*env)->GetArrayLength(env, search_defs_admq);
        if ((*env)->ExceptionCheck(env) || defs_len < 0 ||
            (size_t)defs_len > (ADM_JNI_MAX_REQ_BYTES - 20u)) {
            write_open_flags(env, out_flags, ADM_ERR_BAD_ARG, 0, 0);
            return 0;
        }
        if (defs_len > 0) {
            defs_buf = (uint8_t *)malloc((size_t)defs_len);
            if (defs_buf == NULL) {
                write_open_flags(env, out_flags, ADM_ERR_CAPACITY_EXCEEDED, 0, 0);
                return 0;
            }
            (*env)->GetByteArrayRegion(env, search_defs_admq, 0, defs_len, (jbyte *)defs_buf);
            if ((*env)->ExceptionCheck(env)) {
                free(defs_buf);
                return 0;
            }
            defs_n = (size_t)defs_len;
        }
    }

    uint32_t s_idx = 0u;
    uint32_t s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) {
        free(defs_buf);
        write_open_flags(env, out_flags, ADM_ERR_BAD_ARG, 0, 0);
        return 0;
    }

    AdmJniDurLossState *dur_state = (AdmJniDurLossState *)calloc(1u, sizeof(AdmJniDurLossState));
    if (dur_state == NULL) {
        free(defs_buf);
        release_shell(s_idx, s_gen);
        write_open_flags(env, out_flags, ADM_ERR_CAPACITY_EXCEEDED, 0, 0);
        return 0;
    }

    AdmDbHandle *dbh = NULL;
    int32_t writable = 0;
    int32_t degraded = 0;
    int32_t rc = ADM_ERR_UNSUPPORTED_PLATFORM;
    if (adm_db_open_with_opts2 != NULL) {
        AdmOpenOptsV2 opts2;
        memset(&opts2, 0, sizeof(opts2));
        opts2.struct_size = (uint32_t)sizeof(AdmOpenOptsV2);
        opts2.abi_version = ADM_OPEN_OPTS_V2_VERSION;
        opts2.require_writable = (require_writable != JNI_FALSE) ? 1 : 0;
        opts2.mmap_override = (int32_t)mmap_override;
        opts2.open_defs_mv = defs_buf;
        opts2.open_defs_mv_len = defs_n;
        opts2.open_verify = (int32_t)open_verify;
        opts2.seg_format_override = (int32_t)seg_format;
        rc = adm_db_open_with_opts2(shell, name_buf, &opts2, &dbh, &writable, &degraded);
    } else if (open_verify == 0 && seg_format == 0 && adm_db_open_with_opts != NULL) {
        AdmOpenOpts opts;
        memset(&opts, 0, sizeof(opts));
        opts.require_writable = (require_writable != JNI_FALSE) ? 1 : 0;
        opts.mmap_override = (int32_t)mmap_override;
        opts.open_defs_mv = defs_buf;
        opts.open_defs_mv_len = defs_n;
        rc = adm_db_open_with_opts(shell, name_buf, &opts, &dbh, &writable, &degraded);
    }
    free(defs_buf);

    if (rc != ADM_OK || dbh == NULL) {
        free(dur_state);
        release_shell(s_idx, s_gen);
        write_open_flags(env, out_flags, rc != ADM_OK ? rc : ADM_ERR_IO, writable, degraded);
        return 0;
    }

    (void)adm_db_set_durability_lost_cb(dbh, adm_jni_dur_lost_cb, dur_state);

    pthread_mutex_lock(&g_adm_jni_mu);
    jlong handle = 0;
    for (uint32_t i = 0u; i < ADM_JNI_MAX_DBS; i++) {
        if (!g_dbs[i].in_use) {
            uint32_t gen = next_gen_locked();
            g_dbs[i].handle = dbh;
            g_dbs[i].dur_state = dur_state;
            g_dbs[i].resp_buf = NULL;
            g_dbs[i].gen = gen;
            g_dbs[i].shell_idx = s_idx;
            g_dbs[i].shell_gen = s_gen;
            g_dbs[i].owner_thread = pthread_self();
            g_dbs[i].in_use = true;
            g_dbs[i].busy = false;
            g_shells[s_idx].open_dbs++;
            handle = pack_handle(i, gen);
            break;
        }
    }
    if (handle != 0 && g_shells[s_idx].in_flight > 0u) {
        g_shells[s_idx].in_flight--;
    }
    pthread_mutex_unlock(&g_adm_jni_mu);

    if (handle == 0) {
        (void)adm_db_set_durability_lost_cb(dbh, NULL, NULL);
        (void)adm_db_close(dbh);
        free(dur_state);
        release_shell(s_idx, s_gen);
        write_open_flags(env, out_flags, ADM_ERR_CAPACITY_EXCEEDED, 0, 0);
        return 0;
    }

    write_open_flags(env, out_flags, ADM_OK, writable, degraded);
    if ((*env)->ExceptionCheck(env)) {
        (void)adm_db_set_durability_lost_cb(dbh, NULL, NULL);
        (void)close_db_impl(NULL, handle, NULL);
        return 0;
    }
    return handle;
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeSetSegFormat(
    JNIEnv *env,
    jclass clazz,
    jlong db_handle,
    jint seg_format
) {
    (void)clazz;
    if (env != NULL && (*env)->ExceptionCheck(env)) {
        return ADM_ERR_BAD_ARG;
    }
    if (seg_format != 1 && seg_format != 2) {
        return ADM_ERR_BAD_ARG;
    }
    uint32_t idx = 0u;
    AdmDbHandle *dbh = NULL;
    int32_t ast = acquire_db_slot_with_buf(db_handle, &idx, &dbh, NULL);
    if (ast != ADM_OK) {
        return ast;
    }
    int32_t rc = ADM_ERR_UNSUPPORTED_PLATFORM;
    if (adm_db_set_seg_format != NULL) {
        rc = adm_db_set_seg_format(dbh, (int32_t)seg_format);
    }
    release_db_slot(idx);
    return (jint)rc;
}
