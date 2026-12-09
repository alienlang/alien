/*
 * ext/db_mobile/android/adm_jni.c -- Strict C11 JNI bridge for AlienDB Mobile Android.
 *
 * Security & JNI discipline:
 *   - Generation-checked opaque jlong handle tables (never exposes raw C pointers to JVM/ART).
 *   - Owner-thread enforcement on every AdmDbHandle operation (single-thread CoroutineDispatcher).
 *   - Strictly bounded GetStringUTFRegion / GetByteArrayRegion / NewByteArray + SetByteArrayRegion
 *     (ZERO GetByteArrayElements pins, ZERO GetPrimitiveArrayCritical, ZERO GetStringUTFChars pins).
 *   - In-flight refcounting on shell slots so shell destruction cannot race active calls.
 *   - Built under -std=c11 -Wall -Wextra -Werror with -Wl,-z,max-page-size=16384.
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

#define ADM_JNI_MAX_SHELLS      16u
#define ADM_JNI_MAX_DBS         64u
#define ADM_JNI_MAX_PATH_BYTES  4096u
#define ADM_JNI_MAX_NAME_BYTES  128u
#define ADM_JNI_MAX_REQ_BYTES   (16u * 1024u * 1024u)
#define ADM_JNI_MAX_RESP_BYTES  (4u * 1024u * 1024u)

typedef struct {
    AdmShell *shell;
    uint32_t  gen;
    uint32_t  in_flight;
    uint32_t  open_dbs;
    bool      in_use;
    bool      closing;
} AdmJniShellSlot;

typedef struct {
    AdmDbHandle *handle;
    uint32_t     gen;
    uint32_t     shell_idx;
    uint32_t     shell_gen;
    pthread_t    owner_thread;
    bool         in_use;
    bool         busy;
} AdmJniDbSlot;

static pthread_mutex_t g_adm_jni_mu = PTHREAD_MUTEX_INITIALIZER;
static AdmJniShellSlot g_shells[ADM_JNI_MAX_SHELLS];
static AdmJniDbSlot    g_dbs[ADM_JNI_MAX_DBS];
static uint32_t        g_next_gen = 1u;

static uint32_t next_gen_locked(void) {
    uint32_t g = g_next_gen++;
    if (g == 0u) {
        g = g_next_gen++;
    }
    return g;
}

static jlong pack_handle(uint32_t idx, uint32_t gen) {
    uint64_t raw = ((uint64_t)gen << 32) | (uint64_t)(idx + 1u);
    return (jlong)raw;
}

static bool unpack_handle(jlong h, uint32_t limit, uint32_t *out_idx, uint32_t *out_gen) {
    if (h <= 0) {
        return false;
    }
    uint64_t raw = (uint64_t)h;
    uint32_t idx1 = (uint32_t)(raw & 0xFFFFFFFFu);
    uint32_t gen = (uint32_t)(raw >> 32);
    if (idx1 == 0u || gen == 0u || idx1 > limit) {
        return false;
    }
    *out_idx = idx1 - 1u;
    *out_gen = gen;
    return true;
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
    if (memchr(dst, '\0', (size_t)utf_len) != NULL) {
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
        release_shell(s_idx, s_gen);
        write_open_flags(env, out_flags, rc != ADM_OK ? rc : ADM_ERR_IO, writable, degraded);
        return 0;
    }

    pthread_mutex_lock(&g_adm_jni_mu);
    jlong handle = 0;
    for (uint32_t i = 0u; i < ADM_JNI_MAX_DBS; i++) {
        if (!g_dbs[i].in_use) {
            uint32_t gen = next_gen_locked();
            g_dbs[i].handle = dbh;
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
    if (g_shells[s_idx].in_flight > 0u) {
        g_shells[s_idx].in_flight--;
    }
    pthread_mutex_unlock(&g_adm_jni_mu);

    if (handle == 0) {
        (void)adm_db_close(dbh);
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
    }
    pthread_mutex_unlock(&g_adm_jni_mu);

    if (lock_err != ADM_OK) {
        write_status(env, out_status, lock_err);
        return NULL;
    }

    uint8_t *req_buf = (uint8_t *)malloc((size_t)req_len);
    uint8_t *resp_buf = (uint8_t *)malloc(ADM_JNI_MAX_RESP_BYTES);
    if (req_buf == NULL || resp_buf == NULL) {
        free(req_buf);
        free(resp_buf);
        pthread_mutex_lock(&g_adm_jni_mu);
        g_dbs[idx].busy = false;
        pthread_mutex_unlock(&g_adm_jni_mu);
        write_status(env, out_status, ADM_ERR_CAPACITY_EXCEEDED);
        return NULL;
    }

    (*env)->GetByteArrayRegion(env, req_bytes, 0, req_len, (jbyte *)req_buf);
    if ((*env)->ExceptionCheck(env)) {
        free(req_buf);
        free(resp_buf);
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

    pthread_mutex_lock(&g_adm_jni_mu);
    g_dbs[idx].busy = false;
    pthread_mutex_unlock(&g_adm_jni_mu);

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

JNIEXPORT jint JNICALL
Java_com_alien_dbmobile_AlienDBNative_nativeDbClose(
    JNIEnv *env,
    jclass clazz,
    jlong db_handle
) {
    (void)env;
    (void)clazz;
    uint32_t idx = 0u;
    uint32_t gen = 0u;
    if (!unpack_handle(db_handle, ADM_JNI_MAX_DBS, &idx, &gen)) {
        return ADM_ERR_BAD_ARG;
    }

    AdmDbHandle *dbh = NULL;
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
    s_idx = slot->shell_idx;
    s_gen = slot->shell_gen;
    slot->handle = NULL;
    slot->in_use = false;
    slot->gen = 0u;
    slot->busy = false;
    pthread_mutex_unlock(&g_adm_jni_mu);

    int32_t rc = adm_db_close(dbh);

    pthread_mutex_lock(&g_adm_jni_mu);
    if (s_idx < ADM_JNI_MAX_SHELLS && g_shells[s_idx].in_use &&
        g_shells[s_idx].gen == s_gen && g_shells[s_idx].open_dbs > 0u) {
        g_shells[s_idx].open_dbs--;
    }
    pthread_mutex_unlock(&g_adm_jni_mu);

    return (jint)rc;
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
        return 0;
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
    return (jint)adm_bridge_validate_store_id(id_buf);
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
