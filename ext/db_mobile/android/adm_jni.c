/*
 * ext/db_mobile/android/adm_jni.c -- Strict C11 JNI bridge for AlienDB Mobile Android.
 *
 * Security & JNI discipline:
 *   - Generation-checked opaque jlong handle tables (31-bit masked positive generations; never raw pointers).
 *   - Owner-thread enforcement on every AdmDbHandle operation (single-thread CoroutineDispatcher).
 *   - Strictly bounded GetStringUTFRegion / GetByteArrayRegion / NewByteArray + SetByteArrayRegion (zero pins).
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
#define ADM_JNI_WEAK __attribute__((weak))
extern int32_t adm_db_create_sealed(AdmShell *shell, const char *db_name, int32_t dur_mode,
                                    uint64_t heap_budget, const AdmSealKeyConfig *seal_cfg,
                                    const uint8_t *create_req, size_t create_req_len,
                                    uint8_t *resp_buf, size_t resp_cap, size_t *out_resp_len) ADM_JNI_WEAK;
extern int32_t adm_db_open_sealed(AdmShell *shell, const char *db_name, int32_t require_writable,
                                  const AdmSealKeyConfig *seal_cfg, AdmDbHandle **out_handle,
                                  int32_t *out_writable, int32_t *out_dur_degraded) ADM_JNI_WEAK;
extern int32_t adm_db_manifest_generation(AdmDbHandle *h, uint64_t *out_gen) ADM_JNI_WEAK;
extern int32_t adm_db_sync_seal(AdmDbHandle *h, int32_t direction, const uint8_t *raw_admc,
                                size_t raw_admc_len, uint8_t *out_env, size_t out_cap, size_t *out_len) ADM_JNI_WEAK;
extern int32_t adm_db_sync_open(AdmDbHandle *h, int32_t expected_dir, const uint8_t *sealed_env,
                                size_t sealed_len, uint8_t *out_admc, size_t out_cap, size_t *out_len) ADM_JNI_WEAK;
extern int32_t adm_db_sync_pass_sealed(AdmDbHandle *h, const char *peer_id, int64_t pass_id,
                                       int64_t budget_rts, uint8_t *out_sealed_buf, size_t out_sealed_cap,
                                       size_t *out_sealed_len, int32_t *out_kind, int32_t *out_skew) ADM_JNI_WEAK;
extern int32_t adm_db_sync_step_sealed(AdmDbHandle *h, int32_t role, const char *peer_id,
                                       const uint8_t *in_sealed_env, size_t in_sealed_len, int64_t pt_ms,
                                       int64_t max_resp_rows, uint8_t *out_sealed_buf, size_t out_sealed_cap,
                                       size_t *out_sealed_len, int32_t *out_kind_or_changed,
                                       int32_t *out_skew) ADM_JNI_WEAK;
extern int32_t adm_shell_set_mmap_enabled(AdmShell *shell, bool enabled) ADM_JNI_WEAK;
extern bool adm_shell_mmap_enabled(const AdmShell *shell) ADM_JNI_WEAK;
extern int32_t adm_db_open_with_opts(AdmShell *shell, const char *db_name, const AdmOpenOpts *opts,
                                     AdmDbHandle **out_handle, int32_t *out_writable,
                                     int32_t *out_dur_degraded) ADM_JNI_WEAK;
extern int32_t adm_db_open_with_opts2(AdmShell *shell, const char *db_name, const AdmOpenOptsV2 *opts,
                                      AdmDbHandle **out_handle, int32_t *out_writable,
                                      int32_t *out_dur_degraded) ADM_JNI_WEAK;
extern int32_t adm_db_set_seg_format(AdmDbHandle *h, int32_t seg_format) ADM_JNI_WEAK;
extern void adm_db_request_ckpt_cancel(AdmDbHandle *h) ADM_JNI_WEAK;
extern uint32_t adm_db_mapped_segment_count(const AdmDbHandle *h) ADM_JNI_WEAK;
#undef ADM_JNI_WEAK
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
    uint32_t  gen, in_flight, open_dbs;
    bool      in_use;
} AdmJniShellSlot;

typedef struct {
    bool     recorded;
    uint64_t from_lsn, to_lsn;
} AdmJniDurLossState;

typedef struct {
    AdmDbHandle        *handle;
    AdmJniDurLossState *dur_state;
    uint8_t            *resp_buf;
    uint32_t            gen, shell_idx, shell_gen;
    pthread_t           owner_thread;
    bool                in_use, busy;
} AdmJniDbSlot;

typedef struct {
    uint8_t          did[ADM_SEAL_DB_ID_BYTES];
    uint8_t          ar[ADM_SEAL_KEY_BYTES];
    uint8_t          sy[ADM_SEAL_KEY_BYTES];
    AdmSealKeyConfig cfg;
} AdmJniSealKeys;

typedef enum {
    ADM_JNI_OP_EXEC_RAW = 0,
    ADM_JNI_OP_WRITE_RAW,
    ADM_JNI_OP_CHECKPOINT,
    ADM_JNI_OP_SYNC_DURABLE,
    ADM_JNI_OP_SYNC_SEAL,
    ADM_JNI_OP_SYNC_OPEN
} AdmJniBytesOpKind;

static pthread_mutex_t g_adm_jni_mu = PTHREAD_MUTEX_INITIALIZER;
static AdmJniShellSlot g_shells[ADM_JNI_MAX_SHELLS];
static AdmJniDbSlot    g_dbs[ADM_JNI_MAX_DBS];
static uint32_t        g_next_gen = 1u;

static uint32_t next_gen_locked(void) {
    uint32_t g = g_next_gen & 0x7FFFFFFFu;
    if (g == 0u) g = 1u;
    g_next_gen = (g + 1u) & 0x7FFFFFFFu;
    if (g_next_gen == 0u) g_next_gen = 1u;
    return g;
}

static jlong pack_handle(uint32_t idx, uint32_t gen) {
    uint32_t mg = gen & 0x7FFFFFFFu;
    if (mg == 0u) mg = 1u;
    return (jlong)(((uint64_t)mg << 32) | (uint64_t)(idx + 1u));
}

static bool unpack_handle(jlong h, uint32_t limit, uint32_t *out_idx, uint32_t *out_gen) {
    if (h <= 0) return false;
    uint64_t raw = (uint64_t)h;
    uint32_t idx1 = (uint32_t)(raw & 0xFFFFFFFFu), gen = (uint32_t)(raw >> 32);
    if (idx1 == 0u || gen == 0u || (gen & 0x80000000u) != 0u || idx1 > limit) return false;
    *out_idx = idx1 - 1u;
    *out_gen = gen;
    return true;
}

/* Reject NUL bytes, Modified UTF-8 overlong 0xC0 0x80, UTF-16 surrogates, and invalid UTF-8 sequences. */
static bool is_valid_utf8_no_nul(const uint8_t *s, size_t len) {
    for (size_t i = 0u; i < len; ) {
        uint8_t b0 = s[i];
        if (b0 == 0x00u) return false;
        if (b0 <= 0x7Fu) { i += 1u; continue; }
        if (b0 >= 0xC2u && b0 <= 0xDFu) {
            if (i + 1u >= len || (s[i + 1u] & 0xC0u) != 0x80u) return false;
            i += 2u;
        } else if (b0 >= 0xE0u && b0 <= 0xEFu) {
            if (i + 2u >= len) return false;
            uint8_t b1 = s[i + 1u], b2 = s[i + 2u];
            if ((b1 & 0xC0u) != 0x80u || (b2 & 0xC0u) != 0x80u) return false;
            if ((b0 == 0xE0u && b1 < 0xA0u) || (b0 == 0xEDu && b1 >= 0xA0u)) return false;
            i += 3u;
        } else if (b0 >= 0xF0u && b0 <= 0xF4u) {
            if (i + 3u >= len) return false;
            uint8_t b1 = s[i + 1u], b2 = s[i + 2u], b3 = s[i + 3u];
            if ((b1 & 0xC0u) != 0x80u || (b2 & 0xC0u) != 0x80u || (b3 & 0xC0u) != 0x80u) return false;
            if ((b0 == 0xF0u && b1 < 0x90u) || (b0 == 0xF4u && b1 > 0x8Fu)) return false;
            i += 4u;
        } else {
            return false;
        }
    }
    return true;
}

static bool is_valid_bridge_ident(const char *s, bool allow_tag_chars) {
    if (s == NULL) return false;
    size_t n = strlen(s);
    if (n == 0u || n > ADM_JNI_MAX_BRIDGE_BYTES) return false;
    unsigned char prev = 0u;
    for (size_t i = 0u; i < n; i++) {
        unsigned char c = (unsigned char)s[i];
        if (allow_tag_chars && c == '.' && prev == '.') return false;
        bool ok = (c >= '0' && c <= '9') || (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
                  c == '-' || c == '_' || (allow_tag_chars && (c == '.' || c == ':'));
        if (!ok) return false;
        prev = c;
    }
    return true;
}

static void adm_jni_dur_lost_cb(void *user_ctx, uint64_t from_lsn, uint64_t to_lsn) {
    AdmJniDurLossState *st = (AdmJniDurLossState *)user_ctx;
    if (st == NULL) return;
    pthread_mutex_lock(&g_adm_jni_mu);
    if (!st->recorded) {
        st->recorded = true;
        st->from_lsn = from_lsn;
        st->to_lsn = to_lsn;
    } else {
        if (from_lsn < st->from_lsn) st->from_lsn = from_lsn;
        if (to_lsn > st->to_lsn) st->to_lsn = to_lsn;
    }
    pthread_mutex_unlock(&g_adm_jni_mu);
}

static void adm_jni_live_hint_cb(void *user_ctx, const char *store_id, const char *query_tag, uint64_t generation) {
    (void)store_id; (void)query_tag; (void)generation;
    bool *delivered = (bool *)user_ctx;
    if (delivered != NULL) *delivered = true;
}

static bool jarray_len_ok(JNIEnv *env, jobject arr, jsize min_len) {
    if (env == NULL || arr == NULL || (*env)->ExceptionCheck(env)) return false;
    jsize n = (*env)->GetArrayLength(env, arr);
    return !(*env)->ExceptionCheck(env) && n >= min_len;
}

static void write_ints(JNIEnv *env, jintArray arr, const jint *vals, jsize n) {
    if (jarray_len_ok(env, arr, n)) (*env)->SetIntArrayRegion(env, arr, 0, n, vals);
}

static void write_status(JNIEnv *env, jintArray out_status, int32_t status) {
    jint v = (jint)status;
    write_ints(env, out_status, &v, 1);
}

static void write_int3(JNIEnv *env, jintArray arr, int32_t a, int32_t b, int32_t c) {
    jint vals[3] = { (jint)a, (jint)b, (jint)c };
    write_ints(env, arr, vals, 3);
}

static bool write_longs(JNIEnv *env, jlongArray arr, const jlong *vals, jsize n) {
    if (!jarray_len_ok(env, arr, n)) return false;
    (*env)->SetLongArrayRegion(env, arr, 0, n, vals);
    return !(*env)->ExceptionCheck(env);
}

static int32_t copy_jstring_utf8(JNIEnv *env, jstring jstr, char *dst, size_t cap, bool non_empty) {
    if (env == NULL || jstr == NULL || dst == NULL || cap < 2u || (*env)->ExceptionCheck(env)) return ADM_ERR_BAD_ARG;
    jsize char_len = (*env)->GetStringLength(env, jstr);
    if (char_len < 0 || (*env)->ExceptionCheck(env)) return ADM_ERR_BAD_ARG;
    jsize utf_len = (*env)->GetStringUTFLength(env, jstr);
    if (utf_len < 0 || (size_t)utf_len >= cap || (*env)->ExceptionCheck(env)) return ADM_ERR_BAD_ARG;
    if (char_len > 0) {
        (*env)->GetStringUTFRegion(env, jstr, 0, char_len, dst);
        if ((*env)->ExceptionCheck(env)) return ADM_ERR_BAD_ARG;
    }
    dst[(size_t)utf_len] = '\0';
    if ((non_empty && dst[0] == '\0') || !is_valid_utf8_no_nul((const uint8_t *)dst, (size_t)utf_len)) {
        return ADM_ERR_BAD_ARG;
    }
    return ADM_OK;
}

static int32_t check_jbytes_len(JNIEnv *env, jbyteArray arr, size_t min_len, size_t max_len, size_t *out_len) {
    *out_len = 0u;
    if (arr == NULL) return min_len == 0u ? ADM_OK : ADM_ERR_BAD_ARG;
    jsize n = (*env)->GetArrayLength(env, arr);
    if ((*env)->ExceptionCheck(env) || n < 0 || (size_t)n < min_len || (size_t)n > max_len) {
        return ADM_ERR_BAD_ARG;
    }
    *out_len = (size_t)n;
    return ADM_OK;
}

static int32_t copy_jbytes_checked(JNIEnv *env, jbyteArray arr, size_t n, uint8_t **out_buf) {
    *out_buf = NULL;
    if (n == 0u) return ADM_OK;
    uint8_t *buf = (uint8_t *)malloc(n);
    if (buf == NULL) return ADM_ERR_CAPACITY_EXCEEDED;
    (*env)->GetByteArrayRegion(env, arr, 0, (jsize)n, (jbyte *)buf);
    if ((*env)->ExceptionCheck(env)) {
        free(buf);
        return ADM_ERR_BAD_ARG;
    }
    *out_buf = buf;
    return ADM_OK;
}

static jbyteArray make_jbyte_array(JNIEnv *env, const uint8_t *buf, size_t len) {
    if (env == NULL || (buf == NULL && len > 0u) || len > ADM_JNI_MAX_RESP_BYTES || len > (size_t)INT32_MAX) {
        return NULL;
    }
    jbyteArray out = (*env)->NewByteArray(env, (jsize)len);
    if (out == NULL || (*env)->ExceptionCheck(env)) return NULL;
    if (len > 0u) {
        (*env)->SetByteArrayRegion(env, out, 0, (jsize)len, (const jbyte *)buf);
        if ((*env)->ExceptionCheck(env)) {
            (*env)->DeleteLocalRef(env, out);
            return NULL;
        }
    }
    return out;
}

static jbyteArray finish_jbyte_resp(JNIEnv *env, int32_t *rc, const uint8_t *buf, size_t len,
                                    int32_t oom_rc, int32_t oversize_rc) {
    if (*rc != ADM_OK) return NULL;
    if (len > ADM_JNI_MAX_RESP_BYTES) {
        *rc = oversize_rc;
        return NULL;
    }
    jbyteArray out = make_jbyte_array(env, buf, len);
    if (out == NULL) *rc = oom_rc;
    return out;
}

static void wipe_seal_keys(AdmJniSealKeys *k) {
    adm_seal_wipe_bytes(k->did, sizeof(k->did));
    adm_seal_wipe_bytes(k->ar, sizeof(k->ar));
    adm_seal_wipe_bytes(k->sy, sizeof(k->sy));
}

/* Copy 32-byte key material from Java byte[] via GetByteArrayRegion (zero pins); caller MUST wipe out_buf. */
static int32_t copy_jkey32(JNIEnv *env, jbyteArray arr, uint8_t out_buf[ADM_SEAL_KEY_BYTES], bool optional,
                           bool *out_present) {
    *out_present = false;
    if (arr == NULL) return optional ? ADM_OK : ADM_ERR_WRONG_KEY;
    jsize n = (*env)->GetArrayLength(env, arr);
    if ((*env)->ExceptionCheck(env)) return ADM_ERR_BAD_ARG;
    if (n == 0 && optional) return ADM_OK;
    if (n != (jsize)ADM_SEAL_KEY_BYTES) return ADM_ERR_WRONG_KEY;
    (*env)->GetByteArrayRegion(env, arr, 0, n, (jbyte *)out_buf);
    if ((*env)->ExceptionCheck(env)) {
        adm_seal_wipe_bytes(out_buf, ADM_SEAL_KEY_BYTES);
        return ADM_ERR_BAD_ARG;
    }
    *out_present = true;
    return ADM_OK;
}

static int32_t copy_seal_keys(JNIEnv *env, jbyteArray db_id, jbyteArray dek_atrest, jlong group_id,
                              jbyteArray dek_sync, jlong min_gen, AdmJniSealKeys *k) {
    memset(k, 0, sizeof(*k));
    if (group_id < 0 || group_id > ADM_JNI_U60_MAX || min_gen < 0 || min_gen > ADM_JNI_U60_MAX) {
        return ADM_ERR_BAD_ARG;
    }
    bool did_ok = false, ar_ok = false, sy_ok = false;
    int32_t st = copy_jkey32(env, db_id, k->did, false, &did_ok);
    if (st == ADM_OK) st = copy_jkey32(env, dek_atrest, k->ar, false, &ar_ok);
    if (st == ADM_OK) st = copy_jkey32(env, dek_sync, k->sy, true, &sy_ok);
    if (st != ADM_OK) {
        wipe_seal_keys(k);
        return st;
    }
    k->cfg.db_id = k->did;
    k->cfg.db_id_len = sizeof(k->did);
    k->cfg.dek_atrest = k->ar;
    k->cfg.dek_atrest_len = sizeof(k->ar);
    k->cfg.group_id = (uint64_t)group_id;
    k->cfg.dek_sync = sy_ok ? k->sy : NULL;
    k->cfg.dek_sync_len = sy_ok ? sizeof(k->sy) : 0u;
    k->cfg.min_generation = (uint64_t)min_gen;
    return ADM_OK;
}

static AdmShell *acquire_shell(jlong handle, uint32_t *out_idx, uint32_t *out_gen) {
    uint32_t idx = 0u, gen = 0u;
    if (!unpack_handle(handle, ADM_JNI_MAX_SHELLS, &idx, &gen)) return NULL;
    pthread_mutex_lock(&g_adm_jni_mu);
    AdmJniShellSlot *slot = &g_shells[idx];
    AdmShell *shell = NULL;
    if (slot->in_use && slot->gen == gen && slot->shell != NULL) {
        slot->in_flight++;
        shell = slot->shell;
        if (out_idx != NULL) *out_idx = idx;
        if (out_gen != NULL) *out_gen = gen;
    }
    pthread_mutex_unlock(&g_adm_jni_mu);
    return shell;
}

static void release_shell(uint32_t idx, uint32_t gen) {
    pthread_mutex_lock(&g_adm_jni_mu);
    AdmJniShellSlot *slot = &g_shells[idx];
    if (slot->in_use && slot->gen == gen && slot->in_flight > 0u) slot->in_flight--;
    pthread_mutex_unlock(&g_adm_jni_mu);
}

static int32_t acquire_db_slot(jlong db_handle, uint32_t *out_idx, AdmDbHandle **out_dbh,
                               uint8_t **out_resp_buf, AdmJniDurLossState **out_dur) {
    uint32_t idx = 0u, gen = 0u;
    if (!unpack_handle(db_handle, ADM_JNI_MAX_DBS, &idx, &gen)) return ADM_ERR_BAD_ARG;
    AdmDbHandle *dbh = NULL;
    uint8_t *resp_buf = NULL;
    AdmJniDurLossState *dur = NULL;
    int32_t err = ADM_OK;

    pthread_mutex_lock(&g_adm_jni_mu);
    AdmJniDbSlot *slot = &g_dbs[idx];
    if (!slot->in_use || slot->gen != gen || slot->handle == NULL) err = ADM_ERR_BAD_ARG;
    else if (slot->busy) err = ADM_ERR_LOCKED;
    else if (!pthread_equal(slot->owner_thread, pthread_self())) err = ADM_ERR_BAD_ARG;
    else {
        slot->busy = true;
        dbh = slot->handle;
        resp_buf = slot->resp_buf;
        dur = slot->dur_state;
    }
    pthread_mutex_unlock(&g_adm_jni_mu);
    if (err != ADM_OK) return err;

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
    if (out_dur != NULL) *out_dur = dur;
    return ADM_OK;
}

static void release_db_slot(uint32_t idx) {
    pthread_mutex_lock(&g_adm_jni_mu);
    g_dbs[idx].busy = false;
    pthread_mutex_unlock(&g_adm_jni_mu);
}

static jint close_db_impl(JNIEnv *env, jlong db_handle, jlongArray out_loss_range) {
    uint32_t idx = 0u, gen = 0u;
    if (!unpack_handle(db_handle, ADM_JNI_MAX_DBS, &idx, &gen)) return ADM_ERR_BAD_ARG;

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
    AdmDbHandle *dbh = slot->handle;
    AdmJniDurLossState *dur_state = slot->dur_state;
    uint8_t *resp_buf = slot->resp_buf;
    uint32_t s_idx = slot->shell_idx, s_gen = slot->shell_gen;
    memset(slot, 0, sizeof(*slot));
    pthread_mutex_unlock(&g_adm_jni_mu);

    /* Keep durability-lost callback registered across adm_db_close so final-flush failures are captured. */
    int32_t rc = adm_db_close(dbh);

    bool had_loss = false;
    uint64_t from_lsn = 0u, to_lsn = 0u;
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

    if (out_loss_range != NULL) {
        jlong vals[3] = { had_loss ? (jlong)1 : (jlong)0, (jlong)from_lsn, (jlong)to_lsn };
        (void)write_longs(env, out_loss_range, vals, 3);
    }
    return (jint)rc;
}

static jlong publish_opened_db(JNIEnv *env, uint32_t s_idx, uint32_t s_gen, int32_t rc, AdmDbHandle *dbh,
                               AdmJniDurLossState *dur_state, int32_t writable, int32_t degraded,
                               jintArray out_flags) {
    if (rc != ADM_OK || dbh == NULL) {
        free(dur_state);
        release_shell(s_idx, s_gen);
        write_int3(env, out_flags, rc != ADM_OK ? rc : ADM_ERR_IO, writable, degraded);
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
    if (handle != 0 && g_shells[s_idx].in_flight > 0u) g_shells[s_idx].in_flight--;
    pthread_mutex_unlock(&g_adm_jni_mu);

    if (handle == 0) {
        /* Close dbh while shell in_flight is still held so concurrent nativeShellDestroy cannot UAF the shell. */
        (void)adm_db_set_durability_lost_cb(dbh, NULL, NULL);
        (void)adm_db_close(dbh);
        free(dur_state);
        release_shell(s_idx, s_gen);
        write_int3(env, out_flags, ADM_ERR_CAPACITY_EXCEEDED, 0, 0);
        return 0;
    }

    write_int3(env, out_flags, ADM_OK, writable, degraded);
    if ((*env)->ExceptionCheck(env)) {
        /* Roll back via close_db_impl so shell open_dbs stays counted across adm_db_close. */
        (void)adm_db_set_durability_lost_cb(dbh, NULL, NULL);
        (void)close_db_impl(NULL, handle, NULL);
        return 0;
    }
    return handle;
}

static jbyteArray create_db_common(JNIEnv *env, jlong shell_handle, jstring db_name, jint dur_mode,
                                   jlong heap_budget_bytes, bool is_sealed, jbyteArray db_id,
                                   jbyteArray dek_atrest, jlong group_id, jbyteArray dek_sync,
                                   jbyteArray create_req, jintArray out_status) {
    if (is_sealed && !jarray_len_ok(env, out_status, 1)) return NULL;
    if (env == NULL || create_req == NULL || heap_budget_bytes < 0) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }
    char name_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, db_name, name_buf, sizeof(name_buf), true) != ADM_OK) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }
    size_t req_len = 0u;
    int32_t lst = check_jbytes_len(env, create_req, 1u, ADM_JNI_MAX_REQ_BYTES, &req_len);
    if (lst != ADM_OK) {
        write_status(env, out_status, lst);
        return NULL;
    }
    AdmJniSealKeys keys;
    if (is_sealed) {
        int32_t kst = copy_seal_keys(env, db_id, dek_atrest, group_id, dek_sync, 0, &keys);
        if (kst != ADM_OK) {
            write_status(env, out_status, kst);
            return NULL;
        }
    }
    uint32_t s_idx = 0u, s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) {
        if (is_sealed) wipe_seal_keys(&keys);
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }
    uint8_t *req_buf = NULL;
    int32_t cst = copy_jbytes_checked(env, create_req, req_len, &req_buf);
    if (cst != ADM_OK) {
        if (is_sealed) wipe_seal_keys(&keys);
        release_shell(s_idx, s_gen);
        write_status(env, out_status, cst);
        return NULL;
    }
    uint8_t *resp_buf = (uint8_t *)malloc(ADM_JNI_MAX_RESP_BYTES);
    if (resp_buf == NULL) {
        if (is_sealed) wipe_seal_keys(&keys);
        free(req_buf);
        release_shell(s_idx, s_gen);
        write_status(env, out_status, ADM_ERR_CAPACITY_EXCEEDED);
        return NULL;
    }
    size_t resp_len = 0u;
    int32_t rc = ADM_ERR_UNSUPPORTED_PROFILE;
    if (!is_sealed) {
        rc = adm_db_create(shell, name_buf, (int32_t)dur_mode, (uint64_t)heap_budget_bytes,
                           req_buf, req_len, resp_buf, ADM_JNI_MAX_RESP_BYTES, &resp_len);
    } else if (adm_db_create_sealed != NULL) {
        rc = adm_db_create_sealed(shell, name_buf, (int32_t)dur_mode, (uint64_t)heap_budget_bytes,
                                  &keys.cfg, req_buf, req_len, resp_buf, ADM_JNI_MAX_RESP_BYTES, &resp_len);
    }
    if (is_sealed) wipe_seal_keys(&keys);
    release_shell(s_idx, s_gen);
    free(req_buf);
    jbyteArray out = finish_jbyte_resp(env, &rc, resp_buf, resp_len, ADM_ERR_CAPACITY_EXCEEDED, ADM_ERR_BAD_RECORD);
    free(resp_buf);
    write_status(env, out_status, rc);
    return out;
}

static AdmShell *open_shell_and_dur(JNIEnv *env, jlong shell_handle, uint32_t *s_idx, uint32_t *s_gen,
                                    AdmJniDurLossState **out_dur, jintArray out_flags) {
    AdmShell *shell = acquire_shell(shell_handle, s_idx, s_gen);
    if (shell == NULL) {
        write_int3(env, out_flags, ADM_ERR_BAD_ARG, 0, 0);
        return NULL;
    }
    AdmJniDurLossState *dur = (AdmJniDurLossState *)calloc(1u, sizeof(AdmJniDurLossState));
    if (dur == NULL) {
        release_shell(*s_idx, *s_gen);
        write_int3(env, out_flags, ADM_ERR_CAPACITY_EXCEEDED, 0, 0);
        return NULL;
    }
    *out_dur = dur;
    return shell;
}

static jlong open_db_opts_common(JNIEnv *env, jlong shell_handle, jstring db_name, jboolean require_writable,
                                 jint mmap_override, jint open_verify, jint seg_format, bool is_v2,
                                 jbyteArray search_defs_admq, jintArray out_flags) {
    if (env == NULL || !jarray_len_ok(env, out_flags, 3)) return 0;
    if (mmap_override < 0 || mmap_override > 2 ||
        (is_v2 && (open_verify < 0 || open_verify > 2 || seg_format < 0 || seg_format > 2))) {
        write_int3(env, out_flags, ADM_ERR_BAD_ARG, 0, 0);
        return 0;
    }
    char name_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, db_name, name_buf, sizeof(name_buf), true) != ADM_OK) {
        write_int3(env, out_flags, ADM_ERR_BAD_ARG, 0, 0);
        return 0;
    }
    size_t defs_n = 0u;
    int32_t lst = check_jbytes_len(env, search_defs_admq, 0u, ADM_JNI_MAX_REQ_BYTES - 20u, &defs_n);
    if (lst != ADM_OK) {
        write_int3(env, out_flags, lst, 0, 0);
        return 0;
    }
    uint32_t s_idx = 0u, s_gen = 0u;
    AdmJniDurLossState *dur_state = NULL;
    AdmShell *shell = open_shell_and_dur(env, shell_handle, &s_idx, &s_gen, &dur_state, out_flags);
    if (shell == NULL) return 0;
    uint8_t *defs_buf = NULL;
    int32_t dst = copy_jbytes_checked(env, search_defs_admq, defs_n, &defs_buf);
    if (dst != ADM_OK) {
        free(dur_state);
        release_shell(s_idx, s_gen);
        write_int3(env, out_flags, dst, 0, 0);
        return 0;
    }

    AdmDbHandle *dbh = NULL;
    int32_t writable = 0, degraded = 0, rc = ADM_ERR_UNSUPPORTED_PLATFORM;
    int32_t req_w = (require_writable != JNI_FALSE) ? 1 : 0;
    if (is_v2 && adm_db_open_with_opts2 != NULL) {
        AdmOpenOptsV2 opts2;
        memset(&opts2, 0, sizeof(opts2));
        opts2.struct_size = (uint32_t)sizeof(AdmOpenOptsV2);
        opts2.abi_version = ADM_OPEN_OPTS_V2_VERSION;
        opts2.require_writable = req_w;
        opts2.mmap_override = (int32_t)mmap_override;
        opts2.open_defs_mv = defs_buf;
        opts2.open_defs_mv_len = defs_n;
        opts2.open_verify = (int32_t)open_verify;
        opts2.seg_format_override = (int32_t)seg_format;
        rc = adm_db_open_with_opts2(shell, name_buf, &opts2, &dbh, &writable, &degraded);
    } else if ((!is_v2 || (open_verify == 0 && seg_format == 0)) && adm_db_open_with_opts != NULL) {
        AdmOpenOpts opts;
        memset(&opts, 0, sizeof(opts));
        opts.require_writable = req_w;
        opts.mmap_override = (int32_t)mmap_override;
        opts.open_defs_mv = defs_buf;
        opts.open_defs_mv_len = defs_n;
        rc = adm_db_open_with_opts(shell, name_buf, &opts, &dbh, &writable, &degraded);
    }
    free(defs_buf);
    return publish_opened_db(env, s_idx, s_gen, rc, dbh, dur_state, writable, degraded, out_flags);
}

static jbyteArray db_bytes_op_common(JNIEnv *env, jlong db_handle, AdmJniBytesOpKind kind,
                                     jint arg_i32, jbyteArray req_bytes, jintArray out_status) {
    if (env == NULL || (*env)->ExceptionCheck(env)) return NULL;
    bool need_req = (kind != ADM_JNI_OP_CHECKPOINT);
    bool is_seal_sync = (kind == ADM_JNI_OP_SYNC_SEAL || kind == ADM_JNI_OP_SYNC_OPEN);
    if (is_seal_sync && !jarray_len_ok(env, out_status, 1)) return NULL;

    size_t req_len = 0u;
    if (need_req) {
        int32_t lst = check_jbytes_len(env, req_bytes, 1u, ADM_JNI_MAX_REQ_BYTES, &req_len);
        if (lst != ADM_OK) {
            write_status(env, out_status, lst);
            return NULL;
        }
    }
    uint32_t idx = 0u;
    AdmDbHandle *dbh = NULL;
    uint8_t *resp_buf = NULL;
    int32_t err = acquire_db_slot(db_handle, &idx, &dbh, &resp_buf, NULL);
    if (err != ADM_OK) {
        write_status(env, out_status, err);
        return NULL;
    }
    uint8_t *req_buf = NULL;
    if (need_req) {
        int32_t cst = copy_jbytes_checked(env, req_bytes, req_len, &req_buf);
        if (cst != ADM_OK) {
            release_db_slot(idx);
            write_status(env, out_status, cst);
            return NULL;
        }
    }

    size_t resp_len = 0u;
    int32_t rc = ADM_ERR_UNSUPPORTED_PROFILE;
    int32_t oom_rc = ADM_ERR_CAPACITY_EXCEEDED;
    int32_t oversize_rc = is_seal_sync ? ADM_ERR_CAPACITY_EXCEEDED : ADM_ERR_BAD_RECORD;
    switch (kind) {
        case ADM_JNI_OP_EXEC_RAW:
            rc = adm_db_exec_raw(dbh, req_buf, req_len, resp_buf, ADM_JNI_MAX_RESP_BYTES, &resp_len);
            break;
        case ADM_JNI_OP_WRITE_RAW:
            rc = adm_db_write_raw(dbh, req_buf, req_len, (int32_t)arg_i32, resp_buf, ADM_JNI_MAX_RESP_BYTES, &resp_len);
            oom_rc = ADM_ERR_UNKNOWN_OUTCOME;
            break;
        case ADM_JNI_OP_CHECKPOINT:
            rc = adm_db_maintain_checkpoint(dbh, resp_buf, ADM_JNI_MAX_RESP_BYTES, &resp_len);
            break;
        case ADM_JNI_OP_SYNC_DURABLE:
            rc = adm_db_sync_step_durable(dbh, req_buf, req_len, resp_buf, ADM_JNI_MAX_RESP_BYTES, &resp_len);
            oom_rc = ADM_ERR_UNKNOWN_OUTCOME;
            break;
        case ADM_JNI_OP_SYNC_SEAL:
            if (adm_db_sync_seal != NULL) {
                rc = adm_db_sync_seal(dbh, (int32_t)arg_i32, req_buf, req_len, resp_buf, ADM_JNI_MAX_RESP_BYTES, &resp_len);
            }
            adm_seal_wipe_bytes(req_buf, req_len);
            break;
        case ADM_JNI_OP_SYNC_OPEN:
            if (adm_db_sync_open != NULL) {
                rc = adm_db_sync_open(dbh, (int32_t)arg_i32, req_buf, req_len, resp_buf, ADM_JNI_MAX_RESP_BYTES, &resp_len);
            }
            break;
    }
    free(req_buf);
    jbyteArray out = finish_jbyte_resp(env, &rc, resp_buf, resp_len, oom_rc, oversize_rc);
    release_db_slot(idx);
    write_status(env, out_status, rc);
    return out;
}

JNIEXPORT jlong JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeShellCreate(
    JNIEnv *env, jclass clazz, jstring root_dir, jstring container_dir,
    jlong process_budget_bytes, jint max_open_slots, jintArray out_status
) {
    (void)clazz;
    if (env == NULL || process_budget_bytes < 0 || max_open_slots <= 0) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return 0;
    }
    char root_buf[ADM_JNI_MAX_PATH_BYTES], cont_buf[ADM_JNI_MAX_PATH_BYTES];
    if (copy_jstring_utf8(env, root_dir, root_buf, sizeof(root_buf), true) != ADM_OK ||
        copy_jstring_utf8(env, container_dir, cont_buf, sizeof(cont_buf), true) != ADM_OK) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return 0;
    }
    AdmConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.root_dir = root_buf;
    cfg.container_dir = cont_buf;
    cfg.process_budget_bytes = (uint64_t)process_budget_bytes;
    cfg.max_open_slots = (uint32_t)max_open_slots;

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
Java_com_alien_dbmobile_AlienDBNative_nativeShellDestroy(JNIEnv *env, jclass clazz, jlong shell_handle) {
    (void)env; (void)clazz;
    uint32_t idx = 0u, gen = 0u;
    if (!unpack_handle(shell_handle, ADM_JNI_MAX_SHELLS, &idx, &gen)) return ADM_ERR_BAD_ARG;

    pthread_mutex_lock(&g_adm_jni_mu);
    AdmJniShellSlot *slot = &g_shells[idx];
    if (!slot->in_use || slot->gen != gen) {
        pthread_mutex_unlock(&g_adm_jni_mu);
        return ADM_ERR_BAD_ARG;
    }
    if (slot->in_flight > 0u || slot->open_dbs > 0u) {
        pthread_mutex_unlock(&g_adm_jni_mu);
        return ADM_ERR_LOCKED;
    }
    AdmShell *shell = slot->shell;
    memset(slot, 0, sizeof(*slot));
    pthread_mutex_unlock(&g_adm_jni_mu);
    return (jint)adm_shell_destroy(shell);
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbCreate(
    JNIEnv *env, jclass clazz, jlong shell_handle, jstring db_name, jint dur_mode,
    jlong heap_budget_bytes, jbyteArray create_req, jintArray out_status
) {
    (void)clazz;
    return create_db_common(env, shell_handle, db_name, dur_mode, heap_budget_bytes,
                            false, NULL, NULL, 0, NULL, create_req, out_status);
}

JNIEXPORT jlong JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbOpen(
    JNIEnv *env, jclass clazz, jlong shell_handle, jstring db_name,
    jboolean require_writable, jintArray out_flags
) {
    (void)clazz;
    if (env == NULL) return 0;
    char name_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, db_name, name_buf, sizeof(name_buf), true) != ADM_OK) {
        write_int3(env, out_flags, ADM_ERR_BAD_ARG, 0, 0);
        return 0;
    }
    uint32_t s_idx = 0u, s_gen = 0u;
    AdmJniDurLossState *dur_state = NULL;
    AdmShell *shell = open_shell_and_dur(env, shell_handle, &s_idx, &s_gen, &dur_state, out_flags);
    if (shell == NULL) return 0;
    AdmDbHandle *dbh = NULL;
    int32_t writable = 0, degraded = 0;
    int32_t rc = adm_db_open(shell, name_buf, require_writable != JNI_FALSE ? 1 : 0, &dbh, &writable, &degraded);
    return publish_opened_db(env, s_idx, s_gen, rc, dbh, dur_state, writable, degraded, out_flags);
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbExecRaw(
    JNIEnv *env, jclass clazz, jlong db_handle, jbyteArray req_bytes, jintArray out_status
) {
    (void)clazz;
    return db_bytes_op_common(env, db_handle, ADM_JNI_OP_EXEC_RAW, 0, req_bytes, out_status);
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbWriteRaw(
    JNIEnv *env, jclass clazz, jlong db_handle, jbyteArray req_bytes,
    jboolean explicit_flush, jintArray out_status
) {
    (void)clazz;
    return db_bytes_op_common(env, db_handle, ADM_JNI_OP_WRITE_RAW, explicit_flush != JNI_FALSE ? 1 : 0,
                              req_bytes, out_status);
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbFlush(
    JNIEnv *env, jclass clazz, jlong db_handle, jlongArray out_flushed_lsn
) {
    (void)clazz;
    if (env == NULL) return ADM_ERR_BAD_ARG;
    uint32_t idx = 0u;
    AdmDbHandle *dbh = NULL;
    int32_t err = acquire_db_slot(db_handle, &idx, &dbh, NULL, NULL);
    if (err != ADM_OK) return (jint)err;
    uint64_t flushed_lsn = 0u;
    int32_t rc = adm_db_flush(dbh, &flushed_lsn);
    release_db_slot(idx);
    if (rc == ADM_OK && jarray_len_ok(env, out_flushed_lsn, 1)) {
        jlong v = (jlong)flushed_lsn;
        (*env)->SetLongArrayRegion(env, out_flushed_lsn, 0, 1, &v);
        if ((*env)->ExceptionCheck(env)) return ADM_ERR_IO;
    }
    return (jint)rc;
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbMaintainCheckpoint(
    JNIEnv *env, jclass clazz, jlong db_handle, jintArray out_status
) {
    (void)clazz;
    return db_bytes_op_common(env, db_handle, ADM_JNI_OP_CHECKPOINT, 0, NULL, out_status);
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbSyncStepDurable(
    JNIEnv *env, jclass clazz, jlong db_handle, jbyteArray req_bytes, jintArray out_status
) {
    (void)clazz;
    return db_bytes_op_common(env, db_handle, ADM_JNI_OP_SYNC_DURABLE, 0, req_bytes, out_status);
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeRandomBytes(JNIEnv *env, jclass clazz, jint length) {
    (void)clazz;
    if (env == NULL || length <= 0 || length > 4096) return NULL;
    uint8_t buf[4096];
    if (adm_shell_random_bytes(buf, (size_t)length) != ADM_OK) return NULL;
    return make_jbyte_array(env, buf, (size_t)length);
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeSetDurabilityLostCallback(
    JNIEnv *env, jclass clazz, jlong db_handle, jboolean enabled
) {
    (void)env; (void)clazz;
    uint32_t idx = 0u;
    AdmDbHandle *dbh = NULL;
    AdmJniDurLossState *dur_state = NULL;
    int32_t err = acquire_db_slot(db_handle, &idx, &dbh, NULL, &dur_state);
    if (err != ADM_OK) return (jint)err;
    int32_t rc = enabled != JNI_FALSE
        ? adm_db_set_durability_lost_cb(dbh, adm_jni_dur_lost_cb, dur_state)
        : adm_db_set_durability_lost_cb(dbh, NULL, NULL);
    release_db_slot(idx);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativePollDurabilityLoss(
    JNIEnv *env, jclass clazz, jlong db_handle, jlongArray out_range
) {
    (void)clazz;
    if (!jarray_len_ok(env, out_range, 2)) return ADM_ERR_BAD_ARG;
    uint32_t idx = 0u, gen = 0u;
    if (!unpack_handle(db_handle, ADM_JNI_MAX_DBS, &idx, &gen)) return ADM_ERR_BAD_ARG;

    bool had_loss = false;
    uint64_t from_lsn = 0u, to_lsn = 0u;
    int32_t err = ADM_OK;
    pthread_mutex_lock(&g_adm_jni_mu);
    AdmJniDbSlot *slot = &g_dbs[idx];
    if (!slot->in_use || slot->gen != gen || slot->handle == NULL || slot->dur_state == NULL ||
        !pthread_equal(slot->owner_thread, pthread_self())) {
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

    if (err != ADM_OK) return (jint)err;
    if (!had_loss) return 0;
    jlong vals[2] = { (jlong)from_lsn, (jlong)to_lsn };
    return write_longs(env, out_range, vals, 2) ? 1 : ADM_ERR_IO;
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbClose(JNIEnv *env, jclass clazz, jlong db_handle) {
    (void)clazz;
    return close_db_impl(env, db_handle, NULL);
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbCloseWithLoss(
    JNIEnv *env, jclass clazz, jlong db_handle, jlongArray out_loss_range
) {
    (void)clazz;
    return close_db_impl(env, db_handle, out_loss_range);
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbDestroy(
    JNIEnv *env, jclass clazz, jlong shell_handle, jstring db_name
) {
    (void)clazz;
    char name_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, db_name, name_buf, sizeof(name_buf), true) != ADM_OK) return ADM_ERR_BAD_ARG;
    uint32_t s_idx = 0u, s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) return ADM_ERR_BAD_ARG;
    int32_t rc = adm_db_destroy(shell, name_buf);
    release_shell(s_idx, s_gen);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeProfileLevel(JNIEnv *env, jclass clazz, jlong shell_handle) {
    (void)env; (void)clazz;
    uint32_t s_idx = 0u, s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) return -1;
    int32_t lvl = adm_db_profile_level(shell);
    release_shell(s_idx, s_gen);
    return (jint)lvl;
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeValidateBridgeStoreId(JNIEnv *env, jclass clazz, jstring store_id) {
    (void)clazz;
    char id_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, store_id, id_buf, sizeof(id_buf), false) != ADM_OK ||
        !is_valid_bridge_ident(id_buf, false)) {
        return ADM_ERR_BAD_ARG;
    }
    return (jint)adm_bridge_validate_store_id(id_buf);
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeEmitLiveHint(
    JNIEnv *env, jclass clazz, jstring store_id, jstring query_tag, jlong generation
) {
    (void)clazz;
    if (generation < 0) return ADM_ERR_BAD_ARG;
    char store_buf[ADM_JNI_MAX_NAME_BYTES], tag_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, store_id, store_buf, sizeof(store_buf), false) != ADM_OK ||
        copy_jstring_utf8(env, query_tag, tag_buf, sizeof(tag_buf), false) != ADM_OK ||
        !is_valid_bridge_ident(store_buf, false) || !is_valid_bridge_ident(tag_buf, true)) {
        return ADM_ERR_BAD_ARG;
    }
    bool delivered = false;
    return (jint)adm_bridge_emit_hint(store_buf, tag_buf, (uint64_t)generation, adm_jni_live_hint_cb, &delivered);
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDetectDurabilityClass(
    JNIEnv *env, jclass clazz, jlong shell_handle, jintArray out_class
) {
    (void)clazz;
    if (env == NULL || out_class == NULL) return ADM_ERR_BAD_ARG;
    uint32_t s_idx = 0u, s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) return ADM_ERR_BAD_ARG;
    int32_t cls = 0, rc = adm_shell_detect_class(shell, &cls);
    release_shell(s_idx, s_gen);
    if (rc == ADM_OK) write_status(env, out_class, cls);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeFreeSpaceBytes(
    JNIEnv *env, jclass clazz, jlong shell_handle, jlongArray out_bytes
) {
    (void)clazz;
    if (!jarray_len_ok(env, out_bytes, 1)) return ADM_ERR_BAD_ARG;
    uint32_t s_idx = 0u, s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) return ADM_ERR_BAD_ARG;
    uint64_t bytes = 0u;
    int32_t rc = adm_shell_free_space(shell, &bytes);
    release_shell(s_idx, s_gen);
    if (rc == ADM_OK) {
        jlong clamped = bytes > (uint64_t)INT64_MAX ? (jlong)INT64_MAX : (jlong)bytes;
        if (!write_longs(env, out_bytes, &clamped, 1)) return ADM_ERR_IO;
    }
    return (jint)rc;
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbCreateSealed(
    JNIEnv *env, jclass clazz, jlong shell_handle, jstring db_name, jint dur_mode,
    jlong heap_budget_bytes, jbyteArray db_id, jbyteArray dek_atrest, jlong group_id,
    jbyteArray dek_sync, jbyteArray create_req, jintArray out_status
) {
    (void)clazz;
    return create_db_common(env, shell_handle, db_name, dur_mode, heap_budget_bytes,
                            true, db_id, dek_atrest, group_id, dek_sync, create_req, out_status);
}

JNIEXPORT jlong JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbOpenSealed(
    JNIEnv *env, jclass clazz, jlong shell_handle, jstring db_name, jboolean require_writable,
    jbyteArray db_id, jbyteArray dek_atrest, jlong group_id, jbyteArray dek_sync,
    jlong min_generation, jintArray out_flags
) {
    (void)clazz;
    if (env == NULL || (*env)->ExceptionCheck(env)) return 0;
    if (!jarray_len_ok(env, out_flags, 3)) {
        write_status(env, out_flags, ADM_ERR_BAD_ARG);
        return 0;
    }
    char name_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, db_name, name_buf, sizeof(name_buf), true) != ADM_OK) {
        write_int3(env, out_flags, ADM_ERR_BAD_ARG, 0, 0);
        return 0;
    }
    AdmJniSealKeys keys;
    int32_t kst = copy_seal_keys(env, db_id, dek_atrest, group_id, dek_sync, min_generation, &keys);
    if (kst != ADM_OK) {
        write_int3(env, out_flags, kst, 0, 0);
        return 0;
    }
    uint32_t s_idx = 0u, s_gen = 0u;
    AdmJniDurLossState *dur_state = NULL;
    AdmShell *shell = open_shell_and_dur(env, shell_handle, &s_idx, &s_gen, &dur_state, out_flags);
    if (shell == NULL) {
        wipe_seal_keys(&keys);
        return 0;
    }
    AdmDbHandle *dbh = NULL;
    int32_t writable = 0, degraded = 0, rc = ADM_ERR_UNSUPPORTED_PROFILE;
    if (adm_db_open_sealed != NULL) {
        rc = adm_db_open_sealed(shell, name_buf, require_writable != JNI_FALSE ? 1 : 0, &keys.cfg,
                                &dbh, &writable, &degraded);
    }
    wipe_seal_keys(&keys);
    return publish_opened_db(env, s_idx, s_gen, rc, dbh, dur_state, writable, degraded, out_flags);
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbManifestGeneration(
    JNIEnv *env, jclass clazz, jlong db_handle, jlongArray out_gen
) {
    (void)clazz;
    if (!jarray_len_ok(env, out_gen, 1)) return ADM_ERR_BAD_ARG;
    uint32_t idx = 0u;
    AdmDbHandle *dbh = NULL;
    int32_t ast = acquire_db_slot(db_handle, &idx, &dbh, NULL, NULL);
    if (ast != ADM_OK) return ast;
    uint64_t gen = 0u;
    int32_t rc = (adm_db_manifest_generation != NULL) ? adm_db_manifest_generation(dbh, &gen)
                                                      : ADM_ERR_UNSUPPORTED_PROFILE;
    release_db_slot(idx);
    if (rc == ADM_OK) {
        jlong jg = (jlong)gen;
        if (!write_longs(env, out_gen, &jg, 1)) return ADM_ERR_BAD_ARG;
    }
    return rc;
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbSyncSeal(
    JNIEnv *env, jclass clazz, jlong db_handle, jint direction, jbyteArray raw_admc, jintArray out_status
) {
    (void)clazz;
    return db_bytes_op_common(env, db_handle, ADM_JNI_OP_SYNC_SEAL, direction, raw_admc, out_status);
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbSyncOpen(
    JNIEnv *env, jclass clazz, jlong db_handle, jint expected_dir, jbyteArray sealed_env, jintArray out_status
) {
    (void)clazz;
    return db_bytes_op_common(env, db_handle, ADM_JNI_OP_SYNC_OPEN, expected_dir, sealed_env, out_status);
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbSyncPassSealed(
    JNIEnv *env, jclass clazz, jlong db_handle, jstring peer_id,
    jlong pass_id, jlong budget_rts, jintArray out_meta
) {
    (void)clazz;
    if (env == NULL || (*env)->ExceptionCheck(env)) return NULL;
    if (!jarray_len_ok(env, out_meta, 3)) {
        write_status(env, out_meta, ADM_ERR_BAD_ARG);
        return NULL;
    }
    char peer_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, peer_id, peer_buf, sizeof(peer_buf), true) != ADM_OK) {
        write_int3(env, out_meta, ADM_ERR_BAD_ARG, 0, 0);
        return NULL;
    }
    uint32_t idx = 0u;
    AdmDbHandle *dbh = NULL;
    uint8_t *out_buf = NULL;
    int32_t ast = acquire_db_slot(db_handle, &idx, &dbh, &out_buf, NULL);
    if (ast != ADM_OK) {
        write_int3(env, out_meta, ast, 0, 0);
        return NULL;
    }
    size_t out_len = 0u;
    int32_t kind = 0, skew = 0, rc = ADM_ERR_UNSUPPORTED_PROFILE;
    if (adm_db_sync_pass_sealed != NULL) {
        rc = adm_db_sync_pass_sealed(dbh, peer_buf, (int64_t)pass_id, (int64_t)budget_rts,
                                     out_buf, ADM_JNI_MAX_RESP_BYTES, &out_len, &kind, &skew);
    }
    jbyteArray res = finish_jbyte_resp(env, &rc, out_buf, out_len,
                                       ADM_ERR_CAPACITY_EXCEEDED, ADM_ERR_CAPACITY_EXCEEDED);
    release_db_slot(idx);
    write_int3(env, out_meta, rc, kind, skew);
    return res;
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbSyncStepSealed(
    JNIEnv *env, jclass clazz, jlong db_handle, jint role, jstring peer_id,
    jbyteArray in_sealed_env, jlong pt_ms, jlong max_resp_rows, jintArray out_meta
) {
    (void)clazz;
    if (env == NULL || (*env)->ExceptionCheck(env)) return NULL;
    if (!jarray_len_ok(env, out_meta, 3)) {
        write_status(env, out_meta, ADM_ERR_BAD_ARG);
        return NULL;
    }
    char peer_buf[ADM_JNI_MAX_NAME_BYTES];
    if ((role != 0 && role != 1) || pt_ms < 0 || max_resp_rows < 0 ||
        copy_jstring_utf8(env, peer_id, peer_buf, sizeof(peer_buf), true) != ADM_OK) {
        write_int3(env, out_meta, ADM_ERR_BAD_ARG, 0, 0);
        return NULL;
    }
    size_t in_len = 0u;
    int32_t lst = check_jbytes_len(env, in_sealed_env, 1u, ADM_JNI_MAX_REQ_BYTES, &in_len);
    if (lst != ADM_OK) {
        write_int3(env, out_meta, lst, 0, 0);
        return NULL;
    }
    uint32_t idx = 0u;
    AdmDbHandle *dbh = NULL;
    uint8_t *out_buf = NULL;
    int32_t ast = acquire_db_slot(db_handle, &idx, &dbh, &out_buf, NULL);
    if (ast != ADM_OK) {
        write_int3(env, out_meta, ast, 0, 0);
        return NULL;
    }
    uint8_t *in_buf = NULL;
    int32_t cst = copy_jbytes_checked(env, in_sealed_env, in_len, &in_buf);
    if (cst != ADM_OK) {
        release_db_slot(idx);
        write_int3(env, out_meta, cst, 0, 0);
        return NULL;
    }
    size_t out_len = 0u;
    int32_t kind_or_changed = 0, skew = 0, rc = ADM_ERR_UNSUPPORTED_PROFILE;
    if (adm_db_sync_step_sealed != NULL) {
        rc = adm_db_sync_step_sealed(dbh, (int32_t)role, peer_buf, in_buf, in_len,
                                     (int64_t)pt_ms, (int64_t)max_resp_rows,
                                     out_buf, ADM_JNI_MAX_RESP_BYTES, &out_len, &kind_or_changed, &skew);
    }
    free(in_buf);
    jbyteArray res = finish_jbyte_resp(env, &rc, out_buf, out_len,
                                       ADM_ERR_CAPACITY_EXCEEDED, ADM_ERR_CAPACITY_EXCEEDED);
    release_db_slot(idx);
    write_int3(env, out_meta, rc, kind_or_changed, skew);
    return res;
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeSetMmapEnabled(
    JNIEnv *env, jclass clazz, jlong shell_handle, jboolean enabled
) {
    (void)clazz;
    if (env != NULL && (*env)->ExceptionCheck(env)) return ADM_ERR_BAD_ARG;
    uint32_t s_idx = 0u, s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) return ADM_ERR_BAD_ARG;
    int32_t rc = (adm_shell_set_mmap_enabled != NULL)
        ? adm_shell_set_mmap_enabled(shell, enabled != JNI_FALSE) : ADM_ERR_UNSUPPORTED_PLATFORM;
    release_shell(s_idx, s_gen);
    return (jint)rc;
}

JNIEXPORT jboolean JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeMmapEnabled(JNIEnv *env, jclass clazz, jlong shell_handle) {
    (void)clazz;
    if (env != NULL && (*env)->ExceptionCheck(env)) return JNI_FALSE;
    uint32_t s_idx = 0u, s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) return JNI_FALSE;
    bool enabled = (adm_shell_mmap_enabled != NULL) ? adm_shell_mmap_enabled(shell) : false;
    release_shell(s_idx, s_gen);
    return enabled ? JNI_TRUE : JNI_FALSE;
}

JNIEXPORT jlong JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeOpenWithOpts(
    JNIEnv *env, jclass clazz, jlong shell_handle, jstring db_name, jboolean require_writable,
    jint mmap_override, jbyteArray search_defs_admq, jintArray out_flags
) {
    (void)clazz;
    return open_db_opts_common(env, shell_handle, db_name, require_writable,
                               mmap_override, 0, 0, false, search_defs_admq, out_flags);
}

JNIEXPORT void JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeRequestCheckpointCancel(JNIEnv *env, jclass clazz, jlong db_handle) {
    (void)env; (void)clazz;
    uint32_t idx = 0u, gen = 0u;
    if (!unpack_handle(db_handle, ADM_JNI_MAX_DBS, &idx, &gen)) return;
    pthread_mutex_lock(&g_adm_jni_mu);
    AdmJniDbSlot *slot = &g_dbs[idx];
    if (slot->in_use && slot->gen == gen && slot->handle != NULL && adm_db_request_ckpt_cancel != NULL) {
        adm_db_request_ckpt_cancel(slot->handle);
    }
    pthread_mutex_unlock(&g_adm_jni_mu);
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeMappedSegmentCount(JNIEnv *env, jclass clazz, jlong db_handle) {
    (void)clazz;
    if (env != NULL && (*env)->ExceptionCheck(env)) return -1;
    uint32_t idx = 0u;
    AdmDbHandle *dbh = NULL;
    if (acquire_db_slot(db_handle, &idx, &dbh, NULL, NULL) != ADM_OK) return -1;
    uint32_t cnt = (adm_db_mapped_segment_count != NULL) ? adm_db_mapped_segment_count(dbh) : 0u;
    release_db_slot(idx);
    return (jint)(cnt > (uint32_t)INT32_MAX ? (uint32_t)INT32_MAX : cnt);
}

JNIEXPORT jlong JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeOpenWithOpts2(
    JNIEnv *env, jclass clazz, jlong shell_handle, jstring db_name, jboolean require_writable,
    jint mmap_override, jint open_verify, jint seg_format, jbyteArray search_defs_admq, jintArray out_flags
) {
    (void)clazz;
    return open_db_opts_common(env, shell_handle, db_name, require_writable,
                               mmap_override, open_verify, seg_format, true, search_defs_admq, out_flags);
}

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeSetSegFormat(
    JNIEnv *env, jclass clazz, jlong db_handle, jint seg_format
) {
    (void)clazz;
    if ((env != NULL && (*env)->ExceptionCheck(env)) || (seg_format != 1 && seg_format != 2)) {
        return ADM_ERR_BAD_ARG;
    }
    uint32_t idx = 0u;
    AdmDbHandle *dbh = NULL;
    int32_t ast = acquire_db_slot(db_handle, &idx, &dbh, NULL, NULL);
    if (ast != ADM_OK) return ast;
    int32_t rc = (adm_db_set_seg_format != NULL) ? adm_db_set_seg_format(dbh, (int32_t)seg_format)
                                                 : ADM_ERR_UNSUPPORTED_PLATFORM;
    release_db_slot(idx);
    return (jint)rc;
}
