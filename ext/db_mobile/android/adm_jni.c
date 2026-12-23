/*
 * ext/db_mobile/android/adm_jni.c -- Thin C11 JNI shell for AlienDB Mobile Android.
 *
 * Copied-jstring verdicts (strict RFC 3629 UTF-8 names, bridge idents) and the whole shell/DB handle table behind one
 * slot-op entry (generations, owner ids, pins with their response buffers, DB publish, two-phase close, and unsigned
 * u64 durability-loss ranges) live in Typed Alien-S (`lib/db_mobile/adm_jni_leaf_s.aln`).
 * The call plan of every pinned entrypoint (which name, request, keys, pin, response buffer, and wipes it takes) with
 * its out-array/sync-step/heap/option prechecks, the AdmOpenOptsV2 and AdmSealKeyConfig layouts, and the scalar result
 * maps live in Typed Alien-S (`adm_jni_shell_leaf_s.aln`). This shell owns only mutex locking, one call frame that
 * runs a plan, JNI region copies (zero pins), and C core calls, and always links against adm_core.c.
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
#include "adm_jni_leaf_s.h"

#if defined(__GNUC__) || defined(__clang__)
/* Every Java_* export takes (JNIEnv *env, jclass clazz) and none reads the class reference. */
#define ADM_JNI_ARGS JNIEnv *env, jclass clazz __attribute__((unused))
#else
#define ADM_JNI_ARGS JNIEnv *env, jclass clazz
#endif

#define ADM_JNI_MAX_PATH_BYTES   4096u
#define ADM_JNI_MAX_NAME_BYTES   128u
#define ADM_JNI_MAX_RESP_BYTES   (4u * 1024u * 1024u)

/* adm_jni_s_slot_op ops over the handle table (contracts in its docblock). */
enum {
    ADM_JNI_SH_INSTALL = 0, ADM_JNI_DB_PTR = 1, ADM_JNI_LOSS_RECORD = 2, ADM_JNI_DB_PUBLISH = 3,
    ADM_JNI_SH_DESTROY = 4, ADM_JNI_PIN_SHELL = 5, ADM_JNI_PIN_DB = 6, ADM_JNI_UNPIN = 7, ADM_JNI_DB_CLOSE = 8,
    ADM_JNI_DB_CLOSE_END = 9, ADM_JNI_LOSS_POLL = 10
};
enum { ADM_JNI_CHK_BYTES = 0, ADM_JNI_CHK_RESP = 4, ADM_JNI_CHK_SH_CREATE = 5, ADM_JNI_CHK_JSTR = 9,
       ADM_JNI_CHK_RAND_LEN = 11 };

/* Opaque, 8-byte-aligned Typed Alien-S handle table: 16 shell slots, 64 DB slots, and the generation and owner-id
 * counters; the layout lives only in adm_jni_leaf_s.aln. */
typedef struct { uint64_t words[562]; } AdmJniTables;

/* key[0..2] = db_id, dek_atrest, dek_sync. */
typedef struct {
    uint8_t          key[3][ADM_SEAL_KEY_BYTES];
    AdmSealKeyConfig cfg;
} AdmJniSealKeys;

/* Borrowed JNI seal-key arguments (arr in AdmJniSealKeys key order) shared by the sealed create/open entrypoints. */
typedef struct {
    jbyteArray arr[3];
    jlong      group_id, min_gen;
} AdmJniKeyArgs;

/* A shell or DB slot pin: the p[4] words written in place by the pin ops; unpin stores resp back into its DB slot and
 * clears the shell/dbh word, so a dropped pin never exposes its (possibly freed) pointer. */
typedef struct {
    int64_t  handle;
    union { AdmShell *shell; AdmDbHandle *dbh; };
    uint8_t *resp;
    int64_t  is_shell;
} AdmJniPin;

/* One planned call: everything call_begin takes and call_end wipes, frees, and unpins, plus the core's byte output. */
typedef struct {
    int64_t        plan;
    AdmJniPin      pin;
    uint8_t       *req;
    size_t         req_len, resp_len;
    int32_t        aux, skew;
    AdmJniSealKeys keys;
    char           name[ADM_JNI_MAX_NAME_BYTES];
} AdmJniCall;

typedef enum {
    ADM_JNI_OP_EXEC_RAW = 0, ADM_JNI_OP_WRITE_RAW = 1, ADM_JNI_OP_CHECKPOINT = 2, ADM_JNI_OP_SYNC_DURABLE = 3,
    ADM_JNI_OP_SYNC_SEAL = 4, ADM_JNI_OP_SYNC_OPEN = 5, ADM_JNI_OP_SYNC_PASS = 6, ADM_JNI_OP_SYNC_STEP = 7,
    ADM_JNI_OP_CREATE = 8, ADM_JNI_OP_CREATE_SEALED = 9
} AdmJniBytesOpKind;
/* Call-plan steps shared by the bytes, open, and scalar prechecks (contracts in adm_jni_shell_leaf_s.aln). */
enum { ADM_JNI_PLAN_REQ = 1, ADM_JNI_PLAN_NAME = 2, ADM_JNI_PLAN_WIPE = 16, ADM_JNI_PLAN_WIPE_RESP = 64,
       ADM_JNI_PLAN_SHELL = 128, ADM_JNI_PLAN_SEAL = 256, ADM_JNI_PLAN_RESP = 512, ADM_JNI_PLAN_DEFS = 1024 };
enum { ADM_JNI_OPEN_PLAIN = 1, ADM_JNI_OPEN_OPTS = 2, ADM_JNI_OPEN_SEALED = 3 };
/* scalar_call kinds (the adm_jni_s_call_pre/post flag-table index): shell-pinned 0..5, then DB-pinned 6..10. */
enum {
    ADM_JNI_SC_DESTROY_DB = 0, ADM_JNI_SC_PROFILE, ADM_JNI_SC_DUR_CLASS, ADM_JNI_SC_FREE_SPACE, ADM_JNI_SC_SET_MMAP,
    ADM_JNI_SC_MMAP, ADM_JNI_SC_FLUSH, ADM_JNI_SC_DUR_CB, ADM_JNI_SC_MANIFEST_GEN, ADM_JNI_SC_MAPPED, ADM_JNI_SC_SEG_FMT
};
/* copy_jstring_utf8 modes: a non-empty name, or a bridge store_id / query_tag ident (adm_jni_s_valid_jstr). */
enum { ADM_JNI_STR_NAME = -1, ADM_JNI_STR_STORE_ID = 0, ADM_JNI_STR_TAG = 1 };

/* Compile-time LP64/ABI pinning for all structs, fields, sizes, and constants mirrored in the adm_jni_s_* leaves. */
#define ADM_JNI_FSZ(T, f) sizeof(((const T *)0)->f)
#define ADM_JNI_FLD(T, f, off, w) (offsetof(T, f) == (off) && ADM_JNI_FSZ(T, f) == (w))
_Static_assert(sizeof(uintptr_t) == 8u && sizeof(size_t) == 8u && sizeof(void *) == 8u &&
               sizeof(bool) == 1u && sizeof(jint) == 4u && sizeof(jlong) == 8u && ADM_BRIDGE_MAX_NAME_BYTES == 64u &&
               ADM_JNI_MAX_RESP_BYTES == 4194304u && ADM_U60_MAX == UINT64_C(1152921504606846975) &&
               ADM_SEAL_KEY_BYTES == 32u && ADM_SEAL_DB_ID_BYTES == 32u &&
               ADM_OK == 0 && ADM_ERR_BAD_ARG == -1 && ADM_ERR_BAD_RECORD == -2 && ADM_ERR_LOCKED == -5 &&
               ADM_ERR_CAPACITY_EXCEEDED == -11 && ADM_ERR_UNKNOWN_OUTCOME == -14 && ADM_ERR_IO == -16 &&
               ADM_ERR_WRONG_KEY == -19 && ADM_JNI_SC_SEG_FMT == 10, "LP64/constant ABI drift");
_Static_assert(sizeof(AdmJniTables) == 4496u && _Alignof(AdmJniTables) == 8u && _Alignof(AdmJniSealKeys) == 8u,
               "opaque Typed Alien-S table/key size or alignment drift");
_Static_assert(sizeof(AdmJniPin) == 32u && ADM_JNI_FLD(AdmJniPin, handle, 0u, 8u) &&
               ADM_JNI_FLD(AdmJniPin, shell, 8u, 8u) && ADM_JNI_FLD(AdmJniPin, dbh, 8u, 8u) &&
               ADM_JNI_FLD(AdmJniPin, resp, 16u, 8u) && ADM_JNI_FLD(AdmJniPin, is_shell, 24u, 8u),
               "AdmJniPin p[4] ABI drift");
_Static_assert(sizeof(AdmOpenOptsV2) == 40u && ADM_JNI_FLD(AdmOpenOptsV2, struct_size, 0u, 4u) &&
               ADM_JNI_FLD(AdmOpenOptsV2, abi_version, 4u, 4u) &&
               ADM_JNI_FLD(AdmOpenOptsV2, require_writable, 8u, 4u) &&
               ADM_JNI_FLD(AdmOpenOptsV2, mmap_override, 12u, 4u) &&
               ADM_JNI_FLD(AdmOpenOptsV2, open_defs_mv, 16u, 8u) &&
               ADM_JNI_FLD(AdmOpenOptsV2, open_defs_mv_len, 24u, 8u) &&
               ADM_JNI_FLD(AdmOpenOptsV2, open_verify, 32u, 4u) &&
               ADM_JNI_FLD(AdmOpenOptsV2, seg_format_override, 36u, 4u) && ADM_OPEN_OPTS_V2_VERSION == 2u,
               "AdmOpenOptsV2 ABI drift");
_Static_assert(sizeof(AdmJniSealKeys) == 160u && ADM_JNI_FLD(AdmJniSealKeys, key, 0u, 96u) &&
               ADM_JNI_FLD(AdmJniSealKeys, cfg, 96u, 64u) && ADM_JNI_FLD(AdmSealKeyConfig, db_id, 0u, 8u) &&
               ADM_JNI_FLD(AdmSealKeyConfig, db_id_len, 8u, 8u) && ADM_JNI_FLD(AdmSealKeyConfig, dek_atrest, 16u, 8u) &&
               ADM_JNI_FLD(AdmSealKeyConfig, dek_atrest_len, 24u, 8u) &&
               ADM_JNI_FLD(AdmSealKeyConfig, group_id, 32u, 8u) && ADM_JNI_FLD(AdmSealKeyConfig, dek_sync, 40u, 8u) &&
               ADM_JNI_FLD(AdmSealKeyConfig, dek_sync_len, 48u, 8u) &&
               ADM_JNI_FLD(AdmSealKeyConfig, min_generation, 56u, 8u), "AdmJniSealKeys/AdmSealKeyConfig ABI drift");
#undef ADM_JNI_FSZ
#undef ADM_JNI_FLD

/* g_adm_jni_mu guards g_tab; JNI entrypoints and the core callback start without it. */
static pthread_mutex_t       g_adm_jni_mu = PTHREAD_MUTEX_INITIALIZER;
static AdmJniTables          g_tab;
static _Thread_local int64_t g_thread_owner;

/* Run one adm_jni_s_slot_op on g_tab under g_adm_jni_mu (caller must not hold it). */
static int64_t locked_op(int64_t op, int64_t arg0, int64_t arg1, int64_t *io) {
    pthread_mutex_lock(&g_adm_jni_mu);
    int64_t r = adm_jni_s_slot_op((uint8_t *)&g_tab, (int64_t)sizeof(g_tab), op, arg0, arg1, io);
    pthread_mutex_unlock(&g_adm_jni_mu);
    return r;
}

/* Core durability-lost callback (the core never holds g_adm_jni_mu while calling it): user_ctx is the DB handle, so a
 * callback that outlives its slot matches no generation and records nothing. */
static void adm_jni_dur_lost_cb(void *user_ctx, uint64_t from_lsn, uint64_t to_lsn) {
    int64_t range[2] = { (int64_t)from_lsn, (int64_t)to_lsn };
    (void)locked_op(ADM_JNI_LOSS_RECORD, (int64_t)(uintptr_t)user_ctx, 0, range);
}

/* Read a nullable array length (0 for NULL); false for a NULL env or when a JNI exception is pending or raised. */
static bool jarray_len(JNIEnv *env, jobject arr, jsize *out_n) {
    *out_n = 0;
    if (env == NULL || (*env)->ExceptionCheck(env)) return false;
    if (arr != NULL) *out_n = (*env)->GetArrayLength(env, arr);
    return !(*env)->ExceptionCheck(env);
}

static bool jarray_len_ok(JNIEnv *env, jobject arr, jsize min_len) {
    jsize n = 0;
    return arr != NULL && jarray_len(env, arr, &n) && n >= min_len;
}

/* Write the first n (1 or 3; 0 writes nothing) of { a, b, c } when arr holds at least n ints; false for a NULL env
 * or when a JNI exception is pending afterwards. */
static bool write_int3n(JNIEnv *env, jintArray arr, jsize n, int32_t a, int32_t b, int32_t c) {
    jint vals[3] = { (jint)a, (jint)b, (jint)c };
    if (n > 0 && n <= 3 && jarray_len_ok(env, arr, n)) (*env)->SetIntArrayRegion(env, arr, 0, n, vals);
    return env != NULL && !(*env)->ExceptionCheck(env);
}

static bool write_longs(JNIEnv *env, jlongArray arr, const jlong *vals, jsize n) {
    if (!jarray_len_ok(env, arr, n)) return false;
    (*env)->SetLongArrayRegion(env, arr, 0, n, vals);
    return !(*env)->ExceptionCheck(env);
}

/* Copy a jstring into dst for an ADM_JNI_STR_* mode judged by adm_jni_s_valid_jstr; returns ADM_OK or BAD_ARG. */
static int32_t copy_jstring_utf8(JNIEnv *env, jstring jstr, char *dst, size_t cap, int mode) {
    if (env == NULL || jstr == NULL || dst == NULL || (*env)->ExceptionCheck(env)) return ADM_ERR_BAD_ARG;
    jsize char_len = (*env)->GetStringLength(env, jstr);
    if ((*env)->ExceptionCheck(env)) return ADM_ERR_BAD_ARG;
    jsize utf_len = (*env)->GetStringUTFLength(env, jstr);
    if ((*env)->ExceptionCheck(env) ||
        adm_jni_s_check_args(ADM_JNI_CHK_JSTR, (int64_t)char_len, (int64_t)utf_len, (int64_t)cap, 0) != 0) {
        return ADM_ERR_BAD_ARG;
    }
    if (char_len > 0) {
        (*env)->GetStringUTFRegion(env, jstr, 0, char_len, dst);
        if ((*env)->ExceptionCheck(env)) return ADM_ERR_BAD_ARG;
    }
    dst[(size_t)utf_len] = '\0';
    return adm_jni_s_valid_jstr((const uint8_t *)dst, (int64_t)utf_len, mode) > 0 ? ADM_OK : ADM_ERR_BAD_ARG;
}

/* Copy an ADM_OK response into a new Java byte[]: *rc becomes the leaf length/NULL-buffer verdict, or oom_rc
 * when the JNI allocation or copy fails or cannot start (NULL env or an already pending exception). */
static jbyteArray finish_jbyte_resp(JNIEnv *env, int32_t *rc, const uint8_t *buf, size_t len,
                                    int32_t oom_rc, int32_t oversize_rc) {
    if (*rc != ADM_OK) return NULL;
    *rc = (int32_t)adm_jni_s_check_args(ADM_JNI_CHK_RESP, (int64_t)len, buf != NULL ? 1 : 0, oom_rc, oversize_rc);
    bool live = *rc == ADM_OK && env != NULL && !(*env)->ExceptionCheck(env);
    jbyteArray out = live ? (*env)->NewByteArray(env, (jsize)len) : NULL;
    if (out != NULL && !(*env)->ExceptionCheck(env) && len > 0u) {
        (*env)->SetByteArrayRegion(env, out, 0, (jsize)len, (const jbyte *)buf);
    }
    if (out != NULL && (*env)->ExceptionCheck(env)) {
        (*env)->DeleteLocalRef(env, out);
        out = NULL;
    }
    if (*rc == ADM_OK && out == NULL) *rc = oom_rc;
    return out;
}

/* Copy the keys (dek_sync is optional) picked by adm_jni_s_seal_plan, which validates the u60 ids and key lengths and
 * points cfg at the key buffers of the zeroed *k; call_end wipes them. */
static int32_t copy_seal_keys(JNIEnv *env, const AdmJniKeyArgs *ka, AdmJniSealKeys *k) {
    int64_t lens[3] = { 0, 0, 0 };
    for (int i = 0; i < 3; i++) {
        jsize n = 0;
        if (!jarray_len(env, ka->arr[i], &n)) return ADM_ERR_BAD_ARG;
        lens[i] = n;
    }
    int64_t mask = adm_jni_s_seal_plan((uint64_t *)k, (int64_t)sizeof(*k), lens, (int64_t)ka->group_id,
                                       (int64_t)ka->min_gen);
    if (mask >= 0 && (mask & 3) != 3) return ADM_ERR_BAD_ARG;
    for (int i = 0; i < 3 && mask > 0; i++) {
        if ((mask & (INT64_C(1) << i)) == 0) continue;
        (*env)->GetByteArrayRegion(env, ka->arr[i], 0, ADM_SEAL_KEY_BYTES, (jbyte *)k->key[i]);
        if ((*env)->ExceptionCheck(env)) return ADM_ERR_BAD_ARG;
    }
    return mask < 0 ? (int32_t)mask : ADM_OK;
}

/* Run the ADM_JNI_PLAN_* steps of a call whose precheck returned rc: copy the name, check the request (or open search
 * defs) length, copy the seal keys, pin the shell or this thread's DB slot, make sure a byte op has a 4 MiB response
 * buffer, and copy the request. The first failure stops and is returned; call_end must follow either way. */
static int32_t call_begin(JNIEnv *env, AdmJniCall *c, int32_t rc, int64_t plan, jlong handle, jstring name,
                          jbyteArray req, const AdmJniKeyArgs *ka) {
    jsize n = 0;
    memset(c, 0, sizeof(*c));
    c->plan = plan;
    if (rc == ADM_OK && (plan & ADM_JNI_PLAN_NAME) != 0) {
        rc = copy_jstring_utf8(env, name, c->name, sizeof(c->name), ADM_JNI_STR_NAME);
    }
    if (rc == ADM_OK && (plan & (ADM_JNI_PLAN_REQ | ADM_JNI_PLAN_DEFS)) != 0) {
        rc = !jarray_len(env, req, &n) ? ADM_ERR_BAD_ARG
            : (int32_t)adm_jni_s_check_args(ADM_JNI_CHK_BYTES, n, plan, 0, 0);
    }
    if (rc == ADM_OK && (plan & ADM_JNI_PLAN_SEAL) != 0) {
        rc = ka != NULL ? copy_seal_keys(env, ka, &c->keys) : ADM_ERR_BAD_ARG;
    }
    if (rc == ADM_OK) {
        rc = (int32_t)locked_op((plan & ADM_JNI_PLAN_SHELL) != 0 ? ADM_JNI_PIN_SHELL : ADM_JNI_PIN_DB, handle,
                                g_thread_owner, (int64_t *)&c->pin);
    }
    if (rc == ADM_OK && (plan & ADM_JNI_PLAN_RESP) != 0 && c->pin.resp == NULL) {
        c->pin.resp = (uint8_t *)malloc(ADM_JNI_MAX_RESP_BYTES);
        if (c->pin.resp == NULL) rc = ADM_ERR_CAPACITY_EXCEEDED;
    }
    if (rc != ADM_OK || n == 0) return rc;
    c->req = (uint8_t *)malloc((size_t)n);
    if (c->req == NULL) return ADM_ERR_CAPACITY_EXCEEDED;
    c->req_len = (size_t)n;
    (*env)->GetByteArrayRegion(env, req, 0, n, (jbyte *)c->req);
    return (*env)->ExceptionCheck(env) ? ADM_ERR_BAD_ARG : ADM_OK;
}

/* Wipe a sealed call's keys and plaintext request (right after their last core use); `release` also frees the request
 * and a shell pin's private response buffer and drops a live pin. A DB slot keeps its response buffer. */
static void call_end(AdmJniCall *c, bool release) {
    if ((c->plan & ADM_JNI_PLAN_WIPE) != 0) adm_seal_wipe_bytes(c->req, c->req_len);
    if ((c->plan & ADM_JNI_PLAN_SEAL) != 0) adm_seal_wipe_bytes(c->keys.key, sizeof(c->keys.key));
    if (!release) return;
    free(c->req);
    if (c->pin.is_shell != 0) free(c->pin.resp);
    if (c->pin.shell != NULL) (void)locked_op(ADM_JNI_UNPIN, 0, 0, (int64_t *)&c->pin);
}

/* Close this thread's DB slot and report { lost, from, to } into out_loss_range; caller must not hold g_adm_jni_mu. */
static jint close_db_impl(JNIEnv *env, jlong db_handle, jlongArray out_loss_range) {
    int64_t io[2] = { 0, 0 }, loss[2] = { 0, 0 };
    int32_t err = (int32_t)locked_op(ADM_JNI_DB_CLOSE, db_handle, g_thread_owner, io);
    if (err != ADM_OK) return (jint)err;

    /* The closing slot keeps its handle across adm_db_close so final-flush failures are still captured. */
    int32_t rc = adm_db_close((AdmDbHandle *)(uintptr_t)io[0]);
    free((uint8_t *)(uintptr_t)io[1]);
    int64_t lost = locked_op(ADM_JNI_DB_CLOSE_END, db_handle, 0, loss);

    /* write_longs skips a NULL env (rollback path) or a null/short out_loss_range. */
    jlong vals[3] = { (jlong)lost, (jlong)loss[0], (jlong)loss[1] };
    (void)write_longs(env, out_loss_range, vals, 3);
    return (jint)rc;
}

/* Shared open path for plain/opts/sealed modes: adm_jni_s_open_pre picks the plan and out_flags width and fills the
 * AdmOpenOptsV2 (whose defaults are a plain open); then run the plan, call the core, and publish the handle, rolling
 * back on a full table or a failed flags write. ka carries the sealed-open keys. */
static jlong open_db_common(JNIEnv *env, jlong shell_handle, jstring db_name, jboolean require_writable,
                            int32_t mode, jint mmap_override, jint open_verify, jint seg_format,
                            jbyteArray defs_arr, const AdmJniKeyArgs *ka, jintArray out_flags) {
    jsize out_len = 0;
    if (!jarray_len(env, out_flags, &out_len)) return 0;
    AdmOpenOptsV2 opts;
    int64_t io[2] = { 0, 0 };
    int32_t rc = (int32_t)adm_jni_s_open_pre((uint8_t *)&opts, (int64_t)sizeof(opts), mode, out_len, require_writable,
                                             mmap_override, open_verify, seg_format, io);
    AdmJniCall c;
    rc = call_begin(env, &c, rc, io[1], shell_handle, db_name, defs_arr, ka);
    opts.open_defs_mv = c.req;
    opts.open_defs_mv_len = c.req_len;
    AdmDbHandle *dbh = NULL;
    int32_t writable = 0, degraded = 0;
    if (rc == ADM_OK && mode == ADM_JNI_OPEN_SEALED) {
        rc = adm_db_open_sealed(c.pin.shell, c.name, opts.require_writable, &c.keys.cfg, &dbh, &writable, &degraded);
    } else if (rc == ADM_OK) {
        rc = adm_db_open_with_opts2(c.pin.shell, c.name, &opts, &dbh, &writable, &degraded);
    }
    if (rc == ADM_OK && dbh == NULL) rc = ADM_ERR_IO;
    call_end(&c, false); /* wipe the keys before the handle or its callback is published */
    jlong handle = 0;
    if (rc == ADM_OK) {
        /* A published handle consumes the shell pin (in_flight to open_dbs); pub[1] returns this thread's owner id. */
        int64_t pub[2] = { (int64_t)(uintptr_t)dbh, 0 };
        handle = (jlong)locked_op(ADM_JNI_DB_PUBLISH, g_thread_owner, c.pin.handle, pub);
        g_thread_owner = pub[1];
        if (handle != 0) {
            c.pin.shell = NULL;
            (void)adm_db_set_durability_lost_cb(dbh, adm_jni_dur_lost_cb, (void *)(uintptr_t)handle);
        } else {
            /* Close dbh while shell in_flight is still held so concurrent nativeShellDestroy cannot UAF the shell. */
            (void)adm_db_close(dbh);
            rc = ADM_ERR_CAPACITY_EXCEEDED;
            writable = degraded = 0;
        }
    }
    call_end(&c, true);
    if (!write_int3n(env, out_flags, (jsize)io[0], rc, writable, degraded) && handle != 0) {
        /* Roll back via close_db_impl so shell open_dbs stays counted across adm_db_close. */
        (void)close_db_impl(NULL, handle, NULL);
        return 0;
    }
    return handle;
}

/* Core call for byte op `kind` on its begun call: the response goes to c->pin.resp and c->resp_len. */
static int32_t bytes_core(int kind, AdmJniCall *c, int32_t arg, int64_t x, int64_t y) {
    const AdmJniPin *p = &c->pin;
    const size_t cap = ADM_JNI_MAX_RESP_BYTES;
    switch (kind) {
        case ADM_JNI_OP_EXEC_RAW:
            return adm_db_exec_raw(p->dbh, c->req, c->req_len, p->resp, cap, &c->resp_len);
        case ADM_JNI_OP_WRITE_RAW:
            return adm_db_write_raw(p->dbh, c->req, c->req_len, arg, p->resp, cap, &c->resp_len);
        case ADM_JNI_OP_CHECKPOINT:
            return adm_db_maintain_checkpoint(p->dbh, p->resp, cap, &c->resp_len);
        case ADM_JNI_OP_SYNC_DURABLE:
            return adm_db_sync_step_durable(p->dbh, c->req, c->req_len, p->resp, cap, &c->resp_len);
        case ADM_JNI_OP_SYNC_SEAL:
            return adm_db_sync_seal(p->dbh, arg, c->req, c->req_len, p->resp, cap, &c->resp_len);
        case ADM_JNI_OP_SYNC_OPEN:
            return adm_db_sync_open(p->dbh, arg, c->req, c->req_len, p->resp, cap, &c->resp_len);
        case ADM_JNI_OP_SYNC_PASS:
            return adm_db_sync_pass_sealed(p->dbh, c->name, x, y, p->resp, cap, &c->resp_len, &c->aux, &c->skew);
        case ADM_JNI_OP_SYNC_STEP:
            return adm_db_sync_step_sealed(p->dbh, arg, c->name, c->req, c->req_len, x, y, p->resp, cap, &c->resp_len,
                                           &c->aux, &c->skew);
        case ADM_JNI_OP_CREATE:
            return adm_db_create(p->shell, c->name, arg, (uint64_t)x, c->req, c->req_len, p->resp, cap, &c->resp_len);
        case ADM_JNI_OP_CREATE_SEALED:
            return adm_db_create_sealed(p->shell, c->name, arg, (uint64_t)x, &c->keys.cfg, c->req, c->req_len, p->resp,
                                        cap, &c->resp_len);
        default:
            return ADM_ERR_BAD_ARG;
    }
}

/* Shared byte-op path for DB-pinned ops and shell-pinned DB creates, driven by the adm_jni_s_bytes_pre plan for
 * `kind`: `name` is the peer id or DB name, x/y the step args or heap budget, and ka the sealed-create keys. */
static jbyteArray bytes_op(JNIEnv *env, jlong handle, AdmJniBytesOpKind kind, jint arg_i32, jstring name,
                           jbyteArray req_bytes, jlong x, jlong y, const AdmJniKeyArgs *ka, jintArray out) {
    int64_t plan[4] = { 0, 0, 0, 0 };
    jsize out_len = 0;
    if (!jarray_len(env, out, &out_len)) return NULL;
    AdmJniCall c;
    int32_t rc = (int32_t)adm_jni_s_bytes_pre(kind, out_len, arg_i32, x, y, plan);
    rc = call_begin(env, &c, rc, plan[0], handle, name, req_bytes, ka);
    bool ran = rc == ADM_OK;
    if (ran) rc = bytes_core(kind, &c, arg_i32, x, y);
    if (ran) call_end(&c, false); /* the inputs are dead: wipe them before the response crosses JNI */
    /* Sync-open (the only WIPE_RESP op) output is plaintext: once its core ran, wipe the whole buffer. */
    jbyteArray res = finish_jbyte_resp(env, &rc, c.pin.resp, c.resp_len, (int32_t)plan[1], (int32_t)plan[2]);
    if (ran && (plan[0] & ADM_JNI_PLAN_WIPE_RESP) != 0) adm_seal_wipe_bytes(c.pin.resp, ADM_JNI_MAX_RESP_BYTES);
    call_end(&c, true);
    write_int3n(env, out, (jsize)plan[3], rc, c.aux, c.skew);
    return res;
}

/* Core call for scalar entrypoint `kind` on its pinned shell or DB slot; any scalar result lands in *v. */
static int32_t scalar_core(int kind, const AdmJniCall *c, jint arg, uint64_t *v) {
    const AdmJniPin *p = &c->pin;
    int32_t cls = 0, rc = ADM_OK;
    switch (kind) {
        case ADM_JNI_SC_DESTROY_DB:
            return adm_db_destroy(p->shell, c->name);
        case ADM_JNI_SC_PROFILE:
            return adm_db_profile_level(p->shell);
        case ADM_JNI_SC_DUR_CLASS:
            rc = adm_shell_detect_class(p->shell, &cls);
            *v = (uint64_t)(int64_t)cls;
            return rc;
        case ADM_JNI_SC_FREE_SPACE:
            return adm_shell_free_space(p->shell, v);
        case ADM_JNI_SC_SET_MMAP:
            return adm_shell_set_mmap_enabled(p->shell, arg != 0);
        case ADM_JNI_SC_MMAP:
            return adm_shell_mmap_enabled(p->shell) ? 1 : 0;
        case ADM_JNI_SC_FLUSH:
            return adm_db_flush(p->dbh, v);
        case ADM_JNI_SC_DUR_CB:
            return adm_db_set_durability_lost_cb(p->dbh, arg != 0 ? adm_jni_dur_lost_cb : NULL,
                                                 (void *)(uintptr_t)p->handle);
        case ADM_JNI_SC_MANIFEST_GEN:
            return adm_db_manifest_generation(p->dbh, v);
        case ADM_JNI_SC_MAPPED:
            *v = adm_db_mapped_segment_count(p->dbh);
            return ADM_OK;
        default:
            return adm_db_set_seg_format(p->dbh, (int32_t)arg);
    }
}

/* Run scalar entrypoint `kind`: adm_jni_s_call_pre checks the env, out array, and arg and picks the plan and out
 * width, scalar_core runs pinned, and adm_jni_s_call_post maps the written value and the Java result. */
static jint scalar_call(JNIEnv *env, jlong handle, int kind, jint arg, jstring name, jobject out) {
    jsize out_len = 0;
    bool live = jarray_len(env, out, &out_len);
    int64_t io[3] = { 0, 0, 0 };
    AdmJniCall c;
    int32_t rc = (int32_t)adm_jni_s_call_pre(kind, env != NULL, live, out_len, arg, io);
    rc = call_begin(env, &c, rc, io[1], handle, name, NULL, NULL);
    uint64_t v = 0u;
    if (rc == ADM_OK) rc = scalar_core(kind, &c, arg, &v);
    call_end(&c, true);
    int64_t width = adm_jni_s_call_post(kind, rc, (int64_t)v, io);
    jlong val = (jlong)io[0];
    bool ok = true;
    if (width == 1) ok = write_int3n(env, (jintArray)out, 1, (int32_t)val, 0, 0);
    if (width == 2) ok = write_longs(env, (jlongArray)out, &val, 1);
    return (jint)(ok ? io[1] : io[2]);
}

JNIEXPORT jlong JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeShellCreate(
    ADM_JNI_ARGS, jstring root_dir, jstring container_dir,
    jlong process_budget_bytes, jint max_open_slots, jintArray out_status) {
    char root_buf[ADM_JNI_MAX_PATH_BYTES], cont_buf[ADM_JNI_MAX_PATH_BYTES];
    if (env == NULL ||
        adm_jni_s_check_args(ADM_JNI_CHK_SH_CREATE, process_budget_bytes, max_open_slots, 0, 0) != 0 ||
        copy_jstring_utf8(env, root_dir, root_buf, sizeof(root_buf), ADM_JNI_STR_NAME) != ADM_OK ||
        copy_jstring_utf8(env, container_dir, cont_buf, sizeof(cont_buf), ADM_JNI_STR_NAME) != ADM_OK) {
        write_int3n(env, out_status, 1, ADM_ERR_BAD_ARG, 0, 0);
        return 0;
    }
    AdmConfig cfg = { .root_dir = root_buf, .container_dir = cont_buf,
                      .process_budget_bytes = (uint64_t)process_budget_bytes,
                      .max_open_slots = (uint32_t)max_open_slots };
    AdmShell *shell = NULL;
    int32_t rc = adm_shell_create(&cfg, &shell);
    if (rc == ADM_OK && shell == NULL) rc = ADM_ERR_IO;
    jlong handle = rc == ADM_OK ? locked_op(ADM_JNI_SH_INSTALL, (int64_t)(uintptr_t)shell, 0, NULL) : 0;
    if (rc == ADM_OK && handle == 0) {
        (void)adm_shell_destroy(shell);
        rc = ADM_ERR_CAPACITY_EXCEEDED;
    }
    write_int3n(env, out_status, 1, rc, 0, 0);
    return handle;
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeShellDestroy(
    ADM_JNI_ARGS, jlong shell_handle) {
    (void)env;
    int64_t sh_ptr = 0;
    int32_t err = (int32_t)locked_op(ADM_JNI_SH_DESTROY, shell_handle, 0, &sh_ptr);
    return err != ADM_OK ? (jint)err : (jint)adm_shell_destroy((AdmShell *)(uintptr_t)sh_ptr);
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbCreate(
    ADM_JNI_ARGS, jlong shell_handle, jstring db_name, jint dur_mode,
    jlong heap_budget_bytes, jbyteArray create_req, jintArray out_status) {
    return bytes_op(env, shell_handle, ADM_JNI_OP_CREATE, dur_mode, db_name, create_req, heap_budget_bytes, 0, NULL,
                    out_status);
}

JNIEXPORT jlong JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbOpen(
    ADM_JNI_ARGS, jlong shell_handle, jstring db_name, jboolean require_writable, jintArray out_flags) {
    return open_db_common(env, shell_handle, db_name, require_writable, ADM_JNI_OPEN_PLAIN, 0, 0, 0,
                          NULL, NULL, out_flags);
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbExecRaw(
    ADM_JNI_ARGS, jlong db_handle, jbyteArray req_bytes, jintArray out_status) {
    return bytes_op(env, db_handle, ADM_JNI_OP_EXEC_RAW, 0, NULL, req_bytes, 0, 0, NULL, out_status);
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbWriteRaw(
    ADM_JNI_ARGS, jlong db_handle, jbyteArray req_bytes, jboolean explicit_flush, jintArray out_status) {
    return bytes_op(env, db_handle, ADM_JNI_OP_WRITE_RAW, explicit_flush != JNI_FALSE ? 1 : 0, NULL, req_bytes,
                    0, 0, NULL, out_status);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbFlush(
    ADM_JNI_ARGS, jlong db_handle, jlongArray out_flushed_lsn) {
    return scalar_call(env, db_handle, ADM_JNI_SC_FLUSH, 0, NULL, out_flushed_lsn);
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbMaintainCheckpoint(
    ADM_JNI_ARGS, jlong db_handle, jintArray out_status) {
    return bytes_op(env, db_handle, ADM_JNI_OP_CHECKPOINT, 0, NULL, NULL, 0, 0, NULL, out_status);
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbSyncStepDurable(
    ADM_JNI_ARGS, jlong db_handle, jbyteArray req_bytes, jintArray out_status) {
    return bytes_op(env, db_handle, ADM_JNI_OP_SYNC_DURABLE, 0, NULL, req_bytes, 0, 0, NULL, out_status);
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeRandomBytes(
    ADM_JNI_ARGS, jint length) {
    uint8_t buf[4096];
    if (env == NULL || adm_jni_s_check_args(ADM_JNI_CHK_RAND_LEN, length, (int64_t)sizeof(buf), 0, 0) != 0) return NULL;
    int32_t rc = adm_shell_random_bytes(buf, (size_t)length);
    jbyteArray out = finish_jbyte_resp(env, &rc, buf, (size_t)length, ADM_ERR_CAPACITY_EXCEEDED, ADM_ERR_BAD_RECORD);
    adm_seal_wipe_bytes(buf, sizeof(buf)); /* the bytes may seed caller key material */
    return out;
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeSetDurabilityLostCallback(
    ADM_JNI_ARGS, jlong db_handle, jboolean enabled) {
    return scalar_call(env, db_handle, ADM_JNI_SC_DUR_CB, enabled != JNI_FALSE ? 1 : 0, NULL, NULL);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativePollDurabilityLoss(
    ADM_JNI_ARGS, jlong db_handle, jlongArray out_range) {
    if (!jarray_len_ok(env, out_range, 2)) return ADM_ERR_BAD_ARG;
    int64_t range[2] = { 0, 0 };
    jint had_loss = (jint)locked_op(ADM_JNI_LOSS_POLL, db_handle, g_thread_owner, range);
    jlong vals[2] = { (jlong)range[0], (jlong)range[1] };
    return had_loss > 0 && !write_longs(env, out_range, vals, 2) ? ADM_ERR_IO : had_loss;
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbClose(
    ADM_JNI_ARGS, jlong db_handle) {
    return close_db_impl(env, db_handle, NULL);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbCloseWithLoss(
    ADM_JNI_ARGS, jlong db_handle, jlongArray out_loss_range) {
    return close_db_impl(env, db_handle, out_loss_range);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbDestroy(
    ADM_JNI_ARGS, jlong shell_handle, jstring db_name) {
    return scalar_call(env, shell_handle, ADM_JNI_SC_DESTROY_DB, 0, db_name, NULL);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeProfileLevel(
    ADM_JNI_ARGS, jlong shell_handle) {
    return scalar_call(env, shell_handle, ADM_JNI_SC_PROFILE, 0, NULL, NULL);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeValidateBridgeStoreId(
    ADM_JNI_ARGS, jstring store_id) {
    char id_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, store_id, id_buf, sizeof(id_buf), ADM_JNI_STR_STORE_ID) != ADM_OK) {
        return ADM_ERR_BAD_ARG;
    }
    return (jint)adm_bridge_validate_store_id(id_buf);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeEmitLiveHint(
    ADM_JNI_ARGS, jstring store_id, jstring query_tag, jlong generation) {
    char store_buf[ADM_JNI_MAX_NAME_BYTES], tag_buf[ADM_JNI_MAX_NAME_BYTES];
    if (generation < 0 ||
        copy_jstring_utf8(env, store_id, store_buf, sizeof(store_buf), ADM_JNI_STR_STORE_ID) != ADM_OK ||
        copy_jstring_utf8(env, query_tag, tag_buf, sizeof(tag_buf), ADM_JNI_STR_TAG) != ADM_OK) {
        return ADM_ERR_BAD_ARG;
    }
    /* Validation-only bridge emit: no JNI-side observer, so no hint callback is registered. */
    return (jint)adm_bridge_emit_hint(store_buf, tag_buf, (uint64_t)generation, NULL, NULL);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDetectDurabilityClass(
    ADM_JNI_ARGS, jlong shell_handle, jintArray out_class) {
    return scalar_call(env, shell_handle, ADM_JNI_SC_DUR_CLASS, 0, NULL, out_class);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeFreeSpaceBytes(
    ADM_JNI_ARGS, jlong shell_handle, jlongArray out_bytes) {
    return scalar_call(env, shell_handle, ADM_JNI_SC_FREE_SPACE, 0, NULL, out_bytes);
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbCreateSealed(
    ADM_JNI_ARGS, jlong shell_handle, jstring db_name, jint dur_mode, jlong heap_budget_bytes, jbyteArray db_id,
    jbyteArray dek_atrest, jlong group_id, jbyteArray dek_sync, jbyteArray create_req, jintArray out_status) {
    AdmJniKeyArgs ka = { { db_id, dek_atrest, dek_sync }, group_id, 0 };
    return bytes_op(env, shell_handle, ADM_JNI_OP_CREATE_SEALED, dur_mode, db_name, create_req, heap_budget_bytes, 0,
                    &ka, out_status);
}

JNIEXPORT jlong JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbOpenSealed(
    ADM_JNI_ARGS, jlong shell_handle, jstring db_name, jboolean require_writable, jbyteArray db_id,
    jbyteArray dek_atrest, jlong group_id, jbyteArray dek_sync, jlong min_generation, jintArray out_flags) {
    AdmJniKeyArgs ka = { { db_id, dek_atrest, dek_sync }, group_id, min_generation };
    return open_db_common(env, shell_handle, db_name, require_writable, ADM_JNI_OPEN_SEALED, 0, 0, 0,
                          NULL, &ka, out_flags);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbManifestGeneration(
    ADM_JNI_ARGS, jlong db_handle, jlongArray out_gen) {
    return scalar_call(env, db_handle, ADM_JNI_SC_MANIFEST_GEN, 0, NULL, out_gen);
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbSyncSeal(
    ADM_JNI_ARGS, jlong db_handle, jint direction, jbyteArray raw_admc, jintArray out_status) {
    return bytes_op(env, db_handle, ADM_JNI_OP_SYNC_SEAL, direction, NULL, raw_admc, 0, 0, NULL, out_status);
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbSyncOpen(
    ADM_JNI_ARGS, jlong db_handle, jint expected_dir, jbyteArray sealed_env, jintArray out_status) {
    return bytes_op(env, db_handle, ADM_JNI_OP_SYNC_OPEN, expected_dir, NULL, sealed_env, 0, 0, NULL, out_status);
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbSyncPassSealed(
    ADM_JNI_ARGS, jlong db_handle, jstring peer_id, jlong pass_id, jlong budget_rts, jintArray out_meta) {
    return bytes_op(env, db_handle, ADM_JNI_OP_SYNC_PASS, 0, peer_id, NULL, pass_id, budget_rts, NULL, out_meta);
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbSyncStepSealed(
    ADM_JNI_ARGS, jlong db_handle, jint role, jstring peer_id, jbyteArray in_sealed_env,
    jlong pt_ms, jlong max_resp_rows, jintArray out_meta) {
    return bytes_op(env, db_handle, ADM_JNI_OP_SYNC_STEP, role, peer_id, in_sealed_env, pt_ms, max_resp_rows,
                    NULL, out_meta);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeSetMmapEnabled(
    ADM_JNI_ARGS, jlong shell_handle, jboolean enabled) {
    return scalar_call(env, shell_handle, ADM_JNI_SC_SET_MMAP, enabled != JNI_FALSE ? 1 : 0, NULL, NULL);
}

JNIEXPORT jboolean JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeMmapEnabled(
    ADM_JNI_ARGS, jlong shell_handle) {
    return scalar_call(env, shell_handle, ADM_JNI_SC_MMAP, 0, NULL, NULL) > 0 ? JNI_TRUE : JNI_FALSE;
}

JNIEXPORT jlong JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeOpenWithOpts(
    ADM_JNI_ARGS, jlong shell_handle, jstring db_name, jboolean require_writable,
    jint mmap_override, jbyteArray search_defs_admq, jintArray out_flags) {
    return open_db_common(env, shell_handle, db_name, require_writable, ADM_JNI_OPEN_OPTS, mmap_override, 0, 0,
                          search_defs_admq, NULL, out_flags);
}

JNIEXPORT void JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeRequestCheckpointCancel(
    ADM_JNI_ARGS, jlong db_handle) {
    (void)env;
    pthread_mutex_lock(&g_adm_jni_mu);
    int64_t dp = adm_jni_s_slot_op((uint8_t *)&g_tab, (int64_t)sizeof(g_tab), ADM_JNI_DB_PTR, db_handle, 0, NULL);
    if (dp != 0) adm_db_request_ckpt_cancel((AdmDbHandle *)(uintptr_t)dp);
    pthread_mutex_unlock(&g_adm_jni_mu);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeMappedSegmentCount(
    ADM_JNI_ARGS, jlong db_handle) {
    return scalar_call(env, db_handle, ADM_JNI_SC_MAPPED, 0, NULL, NULL);
}

JNIEXPORT jlong JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeOpenWithOpts2(
    ADM_JNI_ARGS, jlong shell_handle, jstring db_name, jboolean require_writable,
    jint mmap_override, jint open_verify, jint seg_format, jbyteArray search_defs_admq, jintArray out_flags) {
    return open_db_common(env, shell_handle, db_name, require_writable, ADM_JNI_OPEN_OPTS, mmap_override, open_verify,
                          seg_format, search_defs_admq, NULL, out_flags);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeSetSegFormat(
    ADM_JNI_ARGS, jlong db_handle, jint seg_format) {
    return scalar_call(env, db_handle, ADM_JNI_SC_SEG_FMT, seg_format, NULL, NULL);
}
