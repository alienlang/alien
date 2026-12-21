/*
 * ext/db_mobile/android/adm_jni.c -- Thin C11 JNI shell for AlienDB Mobile Android.
 *
 * Pure handle/generation packing, strict RFC 3629 UTF-8 & bridge-ident validation,
 * unsigned u64 durability-loss range accumulation, shell/DB slot table state machines,
 * and length/range validators live in Typed Alien-S (`lib/db_mobile/adm_jni_leaf_s.aln`).
 * This shell owns only mutex locking, JNI region copies (zero pins), and C core calls.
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

#if (defined(__GNUC__) || defined(__clang__)) && defined(__ELF__)
__asm__(".hidden adm_jni_s_next_gen\n.hidden adm_jni_s_pack_handle\n.hidden adm_jni_s_unpack_handle");
#endif

#if defined(__GNUC__) || defined(__clang__)
/* Weak re-declarations so stub-only JNI link smoke tests without adm_core.c resolve cleanly. */
#define ADM_JNI_WEAK __attribute__((weak))
extern int32_t adm_db_create_sealed(AdmShell *, const char *, int32_t, uint64_t, const AdmSealKeyConfig *, const uint8_t *, size_t, uint8_t *, size_t, size_t *) ADM_JNI_WEAK;
extern int32_t adm_db_open_sealed(AdmShell *, const char *, int32_t, const AdmSealKeyConfig *, AdmDbHandle **, int32_t *, int32_t *) ADM_JNI_WEAK;
extern int32_t adm_db_manifest_generation(AdmDbHandle *, uint64_t *) ADM_JNI_WEAK;
extern int32_t adm_db_sync_seal(AdmDbHandle *, int32_t, const uint8_t *, size_t, uint8_t *, size_t, size_t *) ADM_JNI_WEAK;
extern int32_t adm_db_sync_open(AdmDbHandle *, int32_t, const uint8_t *, size_t, uint8_t *, size_t, size_t *) ADM_JNI_WEAK;
extern int32_t adm_db_sync_pass_sealed(AdmDbHandle *, const char *, int64_t, int64_t, uint8_t *, size_t, size_t *, int32_t *, int32_t *) ADM_JNI_WEAK;
extern int32_t adm_db_sync_step_sealed(AdmDbHandle *, int32_t, const char *, const uint8_t *, size_t, int64_t, int64_t, uint8_t *, size_t, size_t *, int32_t *, int32_t *) ADM_JNI_WEAK;
extern int32_t adm_shell_set_mmap_enabled(AdmShell *, bool) ADM_JNI_WEAK;
extern bool adm_shell_mmap_enabled(const AdmShell *) ADM_JNI_WEAK;
extern int32_t adm_db_open_with_opts(AdmShell *, const char *, const AdmOpenOpts *, AdmDbHandle **, int32_t *, int32_t *) ADM_JNI_WEAK;
extern int32_t adm_db_open_with_opts2(AdmShell *, const char *, const AdmOpenOptsV2 *, AdmDbHandle **, int32_t *, int32_t *) ADM_JNI_WEAK;
extern int32_t adm_db_set_seg_format(AdmDbHandle *, int32_t) ADM_JNI_WEAK;
extern void adm_db_request_ckpt_cancel(AdmDbHandle *) ADM_JNI_WEAK;
extern uint32_t adm_db_mapped_segment_count(const AdmDbHandle *) ADM_JNI_WEAK;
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

enum { ADM_JNI_DUR_RECORD = 0, ADM_JNI_DUR_POLL = 1 };
enum {
    ADM_JNI_SH_INSTALL = 0, ADM_JNI_SH_ACQUIRE = 1, ADM_JNI_SH_RELEASE = 2,
    ADM_JNI_SH_DESTROY = 3, ADM_JNI_SH_DEC_DBS = 4, ADM_JNI_SH_ON_DB_PUB = 5
};
enum {
    ADM_JNI_DB_ACQUIRE = 0, ADM_JNI_DB_RELEASE = 1, ADM_JNI_DB_SET_RESP = 2,
    ADM_JNI_DB_CLOSE = 3, ADM_JNI_DB_PUBLISH = 4, ADM_JNI_DB_POLL_LOSS = 5, ADM_JNI_DB_CKPT_CANCEL = 6
};
enum {
    ADM_JNI_CHK_BYTES = 0, ADM_JNI_CHK_KEY32 = 1, ADM_JNI_CHK_U60 = 2, ADM_JNI_CHK_OPEN_OPTS = 3,
    ADM_JNI_CHK_RESP = 4, ADM_JNI_CHK_SH_CREATE = 5, ADM_JNI_CHK_SYNC_STEP = 6,
    ADM_JNI_CHK_CLAMP_U64 = 7, ADM_JNI_CHK_CLAMP_U32 = 8, ADM_JNI_CHK_JSTR = 9,
    ADM_JNI_CHK_SEG_FMT = 10, ADM_JNI_CHK_RAND_LEN = 11
};

typedef struct {
    AdmShell *shell;
    uint32_t  gen, in_flight, open_dbs;
    bool      in_use;
} AdmJniShellSlot;

typedef struct {
    uint64_t from_lsn, to_lsn;
    bool     recorded;
} AdmJniDurLossState;

typedef struct {
    AdmDbHandle        *handle;
    AdmJniDurLossState *dur_state;
    uint8_t            *resp_buf;
    uint64_t            owner_tid;
    uint32_t            gen, shell_idx, shell_gen;
    bool                in_use, busy;
} AdmJniDbSlot;

typedef struct {
    uint8_t          did[ADM_SEAL_DB_ID_BYTES], ar[ADM_SEAL_KEY_BYTES], sy[ADM_SEAL_KEY_BYTES];
    AdmSealKeyConfig cfg;
} AdmJniSealKeys;

typedef enum {
    ADM_JNI_OP_EXEC_RAW = 0, ADM_JNI_OP_WRITE_RAW, ADM_JNI_OP_CHECKPOINT,
    ADM_JNI_OP_SYNC_DURABLE, ADM_JNI_OP_SYNC_SEAL, ADM_JNI_OP_SYNC_OPEN
} AdmJniBytesOpKind;

/* Compile-time LP64/ABI pinning for all structs, fields, signedness, and constants mirrored in adm_jni_leaf_s.aln. */
#define ADM_JNI_FSZ(T, f) sizeof(((const T *)0)->f)
#define ADM_JNI_IS_U32(T, f) _Generic((((const T *)0)->f), uint32_t: 1, default: 0)
#define ADM_JNI_IS_U64(T, f) _Generic((((const T *)0)->f), uint64_t: 1, default: 0)
_Static_assert(sizeof(uintptr_t) == 8u && sizeof(size_t) == 8u && sizeof(void *) == 8u &&
               sizeof(bool) == 1u && sizeof(jint) == 4u && sizeof(jlong) == 8u &&
               ADM_JNI_MAX_SHELLS == 16u && ADM_JNI_MAX_DBS == 64u && ADM_JNI_MAX_BRIDGE_BYTES == 64u &&
               ADM_JNI_MAX_RESP_BYTES == 4194304u && ADM_JNI_U60_MAX == INT64_C(1152921504606846975) &&
               ADM_SEAL_KEY_BYTES == 32u && ADM_SEAL_DB_ID_BYTES == 32u &&
               ADM_OK == 0 && ADM_ERR_BAD_ARG == -1 && ADM_ERR_LOCKED == -5 && ADM_ERR_WRONG_KEY == -19,
               "LP64/constant ABI drift");
_Static_assert(sizeof(AdmJniShellSlot) == 24u &&
               offsetof(AdmJniShellSlot, shell) == 0u && ADM_JNI_FSZ(AdmJniShellSlot, shell) == 8u &&
               offsetof(AdmJniShellSlot, gen) == 8u && ADM_JNI_IS_U32(AdmJniShellSlot, gen) &&
               offsetof(AdmJniShellSlot, in_flight) == 12u && ADM_JNI_IS_U32(AdmJniShellSlot, in_flight) &&
               offsetof(AdmJniShellSlot, open_dbs) == 16u && ADM_JNI_IS_U32(AdmJniShellSlot, open_dbs) &&
               offsetof(AdmJniShellSlot, in_use) == 20u && ADM_JNI_FSZ(AdmJniShellSlot, in_use) == 1u,
               "AdmJniShellSlot ABI drift");
_Static_assert(sizeof(AdmJniDurLossState) == 24u &&
               offsetof(AdmJniDurLossState, from_lsn) == 0u && ADM_JNI_IS_U64(AdmJniDurLossState, from_lsn) &&
               offsetof(AdmJniDurLossState, to_lsn) == 8u && ADM_JNI_IS_U64(AdmJniDurLossState, to_lsn) &&
               offsetof(AdmJniDurLossState, recorded) == 16u && ADM_JNI_FSZ(AdmJniDurLossState, recorded) == 1u,
               "AdmJniDurLossState ABI drift");
_Static_assert(sizeof(AdmJniDbSlot) == 48u &&
               offsetof(AdmJniDbSlot, handle) == 0u && ADM_JNI_FSZ(AdmJniDbSlot, handle) == 8u &&
               offsetof(AdmJniDbSlot, dur_state) == 8u && ADM_JNI_FSZ(AdmJniDbSlot, dur_state) == 8u &&
               offsetof(AdmJniDbSlot, resp_buf) == 16u && ADM_JNI_FSZ(AdmJniDbSlot, resp_buf) == 8u &&
               offsetof(AdmJniDbSlot, owner_tid) == 24u && ADM_JNI_IS_U64(AdmJniDbSlot, owner_tid) &&
               offsetof(AdmJniDbSlot, gen) == 32u && ADM_JNI_IS_U32(AdmJniDbSlot, gen) &&
               offsetof(AdmJniDbSlot, shell_idx) == 36u && ADM_JNI_IS_U32(AdmJniDbSlot, shell_idx) &&
               offsetof(AdmJniDbSlot, shell_gen) == 40u && ADM_JNI_IS_U32(AdmJniDbSlot, shell_gen) &&
               offsetof(AdmJniDbSlot, in_use) == 44u && ADM_JNI_FSZ(AdmJniDbSlot, in_use) == 1u &&
               offsetof(AdmJniDbSlot, busy) == 45u && ADM_JNI_FSZ(AdmJniDbSlot, busy) == 1u,
               "AdmJniDbSlot ABI drift");
_Static_assert(ADM_JNI_DUR_RECORD == 0 && ADM_JNI_DUR_POLL == 1 &&
               ADM_JNI_SH_INSTALL == 0 && ADM_JNI_SH_ACQUIRE == 1 && ADM_JNI_SH_RELEASE == 2 &&
               ADM_JNI_SH_DESTROY == 3 && ADM_JNI_SH_DEC_DBS == 4 && ADM_JNI_SH_ON_DB_PUB == 5 &&
               ADM_JNI_DB_ACQUIRE == 0 && ADM_JNI_DB_RELEASE == 1 && ADM_JNI_DB_SET_RESP == 2 &&
               ADM_JNI_DB_CLOSE == 3 && ADM_JNI_DB_PUBLISH == 4 && ADM_JNI_DB_POLL_LOSS == 5 &&
               ADM_JNI_DB_CKPT_CANCEL == 6 && ADM_JNI_CHK_BYTES == 0 && ADM_JNI_CHK_KEY32 == 1 &&
               ADM_JNI_CHK_U60 == 2 && ADM_JNI_CHK_OPEN_OPTS == 3 && ADM_JNI_CHK_RESP == 4 &&
               ADM_JNI_CHK_SH_CREATE == 5 && ADM_JNI_CHK_SYNC_STEP == 6 && ADM_JNI_CHK_CLAMP_U64 == 7 &&
               ADM_JNI_CHK_CLAMP_U32 == 8 && ADM_JNI_CHK_JSTR == 9 && ADM_JNI_CHK_SEG_FMT == 10 &&
               ADM_JNI_CHK_RAND_LEN == 11, "adm_jni_leaf_s op/mode selector drift");
#undef ADM_JNI_FSZ
#undef ADM_JNI_IS_U32
#undef ADM_JNI_IS_U64

static pthread_mutex_t g_adm_jni_mu = PTHREAD_MUTEX_INITIALIZER;
static AdmJniShellSlot g_shells[ADM_JNI_MAX_SHELLS];
static AdmJniDbSlot    g_dbs[ADM_JNI_MAX_DBS];
static int64_t         g_next_gen = 1;
static _Thread_local uint64_t g_thread_owner;
static uint64_t        g_last_owner;

static uint64_t jni_claim_owner_locked(void) {
    if (g_thread_owner == 0u && g_last_owner != UINT64_MAX) g_thread_owner = ++g_last_owner;
    return g_thread_owner;
}

static bool is_valid_utf8_no_nul(const uint8_t *s, size_t len) {
    return adm_jni_s_valid_utf8_no_nul(s, (int64_t)len) != 0;
}

static bool is_valid_bridge_ident(const char *s, bool allow_tag_chars) {
    return s != NULL && adm_jni_s_valid_bridge_ident((const uint8_t *)s, (int64_t)strlen(s), allow_tag_chars ? 1 : 0) != 0;
}

static void adm_jni_dur_lost_cb(void *user_ctx, uint64_t from_lsn, uint64_t to_lsn) {
    AdmJniDurLossState *st = (AdmJniDurLossState *)user_ctx;
    if (st == NULL) return;
    pthread_mutex_lock(&g_adm_jni_mu);
    (void)adm_jni_s_dur_loss_op((uint8_t *)st, (int64_t)sizeof(*st), ADM_JNI_DUR_RECORD,
                                (int64_t)from_lsn, (int64_t)to_lsn, NULL);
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
    return ((non_empty && dst[0] == '\0') || !is_valid_utf8_no_nul((const uint8_t *)dst, (size_t)utf_len))
        ? ADM_ERR_BAD_ARG : ADM_OK;
}

static int32_t check_jbytes_len(JNIEnv *env, jbyteArray arr, size_t min_len, size_t max_len, size_t *out_len) {
    *out_len = 0u;
    jsize n = 0;
    if (arr != NULL) {
        n = (*env)->GetArrayLength(env, arr);
        if ((*env)->ExceptionCheck(env)) return ADM_ERR_BAD_ARG;
    }
    int32_t rc = (int32_t)adm_jni_s_check_args(ADM_JNI_CHK_BYTES, (int64_t)n, (int64_t)min_len,
                                               (int64_t)max_len, arr != NULL ? 1 : 0);
    if (rc == ADM_OK && arr != NULL) *out_len = (size_t)n;
    return rc;
}

static int32_t copy_jbytes_checked(JNIEnv *env, jbyteArray arr, size_t n, uint8_t **out_buf) {
    *out_buf = NULL;
    if (n == 0u) return ADM_OK;
    uint8_t *buf = (uint8_t *)malloc(n);
    if (buf == NULL) return ADM_ERR_CAPACITY_EXCEEDED;
    (*env)->GetByteArrayRegion(env, arr, 0, (jsize)n, (jbyte *)buf);
    if ((*env)->ExceptionCheck(env)) { free(buf); return ADM_ERR_BAD_ARG; }
    *out_buf = buf;
    return ADM_OK;
}

static jbyteArray make_jbyte_array(JNIEnv *env, const uint8_t *buf, size_t len) {
    if (env == NULL ||
        adm_jni_s_check_args(ADM_JNI_CHK_RESP, (int64_t)len, buf != NULL ? 1 : 0, -1, -1) != 0) {
        return NULL;
    }
    jbyteArray out = (*env)->NewByteArray(env, (jsize)len);
    if (out == NULL || (*env)->ExceptionCheck(env)) return NULL;
    if (len > 0u) {
        (*env)->SetByteArrayRegion(env, out, 0, (jsize)len, (const jbyte *)buf);
        if ((*env)->ExceptionCheck(env)) { (*env)->DeleteLocalRef(env, out); return NULL; }
    }
    return out;
}

static jbyteArray finish_jbyte_resp(JNIEnv *env, int32_t *rc, const uint8_t *buf, size_t len,
                                    int32_t oom_rc, int32_t oversize_rc) {
    if (*rc != ADM_OK) return NULL;
    int32_t vr = (int32_t)adm_jni_s_check_args(ADM_JNI_CHK_RESP, (int64_t)len, buf != NULL ? 1 : 0,
                                               oom_rc, oversize_rc);
    if (vr != ADM_OK) { *rc = vr; return NULL; }
    jbyteArray out = make_jbyte_array(env, buf, len);
    if (out == NULL) *rc = oom_rc;
    return out;
}

static void wipe_seal_keys(AdmJniSealKeys *k) {
    adm_seal_wipe_bytes(k->did, sizeof(k->did));
    adm_seal_wipe_bytes(k->ar, sizeof(k->ar));
    adm_seal_wipe_bytes(k->sy, sizeof(k->sy));
}

static int32_t copy_jkey32(JNIEnv *env, jbyteArray arr, uint8_t out_buf[ADM_SEAL_KEY_BYTES], bool optional,
                           bool *out_present) {
    *out_present = false;
    jsize n = 0;
    if (arr != NULL) {
        n = (*env)->GetArrayLength(env, arr);
        if ((*env)->ExceptionCheck(env)) return ADM_ERR_BAD_ARG;
    }
    int32_t dec = (int32_t)adm_jni_s_check_args(ADM_JNI_CHK_KEY32, (int64_t)n, optional ? 1 : 0,
                                                arr != NULL ? 1 : 0, 0);
    if (dec <= 0) return dec;
    (*env)->GetByteArrayRegion(env, arr, 0, n, (jbyte *)out_buf);
    if ((*env)->ExceptionCheck(env)) { adm_seal_wipe_bytes(out_buf, ADM_SEAL_KEY_BYTES); return ADM_ERR_BAD_ARG; }
    *out_present = true;
    return ADM_OK;
}

static int32_t copy_seal_keys(JNIEnv *env, jbyteArray db_id, jbyteArray dek_atrest, jlong group_id,
                              jbyteArray dek_sync, jlong min_gen, AdmJniSealKeys *k) {
    memset(k, 0, sizeof(*k));
    if (adm_jni_s_check_args(ADM_JNI_CHK_U60, (int64_t)group_id, (int64_t)min_gen, 0, 0) != 0) return ADM_ERR_BAD_ARG;
    bool did_ok = false, ar_ok = false, sy_ok = false;
    int32_t st = copy_jkey32(env, db_id, k->did, false, &did_ok);
    if (st == ADM_OK) st = copy_jkey32(env, dek_atrest, k->ar, false, &ar_ok);
    if (st == ADM_OK) st = copy_jkey32(env, dek_sync, k->sy, true, &sy_ok);
    if (st != ADM_OK) { wipe_seal_keys(k); return st; }
    k->cfg.db_id = k->did; k->cfg.db_id_len = sizeof(k->did);
    k->cfg.dek_atrest = k->ar; k->cfg.dek_atrest_len = sizeof(k->ar);
    k->cfg.group_id = (uint64_t)group_id;
    k->cfg.dek_sync = sy_ok ? k->sy : NULL; k->cfg.dek_sync_len = sy_ok ? sizeof(k->sy) : 0u;
    k->cfg.min_generation = (uint64_t)min_gen;
    return ADM_OK;
}

static AdmShell *acquire_shell(jlong handle, uint32_t *out_idx, uint32_t *out_gen) {
    int64_t io[2] = { 0, 0 };
    pthread_mutex_lock(&g_adm_jni_mu);
    int64_t sp = adm_jni_s_shell_op((uint8_t *)g_shells, (int64_t)sizeof(g_shells), ADM_JNI_SH_ACQUIRE, handle, 0, io);
    pthread_mutex_unlock(&g_adm_jni_mu);
    if (sp == 0) return NULL;
    if (out_idx != NULL) *out_idx = (uint32_t)io[0];
    if (out_gen != NULL) *out_gen = (uint32_t)io[1];
    return (AdmShell *)(uintptr_t)sp;
}

static void release_shell(uint32_t idx, uint32_t gen) {
    pthread_mutex_lock(&g_adm_jni_mu);
    (void)adm_jni_s_shell_op((uint8_t *)g_shells, (int64_t)sizeof(g_shells), ADM_JNI_SH_RELEASE, idx, gen, NULL);
    pthread_mutex_unlock(&g_adm_jni_mu);
}

static void release_db_slot(uint32_t idx) {
    pthread_mutex_lock(&g_adm_jni_mu);
    (void)adm_jni_s_db_op((uint8_t *)g_dbs, (int64_t)sizeof(g_dbs), ADM_JNI_DB_RELEASE, idx, 0, NULL);
    pthread_mutex_unlock(&g_adm_jni_mu);
}

static int32_t acquire_db_slot(jlong db_handle, uint32_t *out_idx, AdmDbHandle **out_dbh,
                               uint8_t **out_resp_buf, AdmJniDurLossState **out_dur) {
    int64_t io[4] = { 0, 0, 0, 0 };
    pthread_mutex_lock(&g_adm_jni_mu);
    int32_t err = (int32_t)adm_jni_s_db_op((uint8_t *)g_dbs, (int64_t)sizeof(g_dbs), ADM_JNI_DB_ACQUIRE,
                                           db_handle, (int64_t)g_thread_owner, io);
    pthread_mutex_unlock(&g_adm_jni_mu);
    if (err != ADM_OK) return err;
    uint32_t idx = (uint32_t)io[0];
    uint8_t *resp_buf = (uint8_t *)(uintptr_t)io[2];
    if (out_resp_buf != NULL) {
        if (resp_buf == NULL) {
            resp_buf = (uint8_t *)malloc(ADM_JNI_MAX_RESP_BYTES);
            if (resp_buf == NULL) { release_db_slot(idx); return ADM_ERR_CAPACITY_EXCEEDED; }
            pthread_mutex_lock(&g_adm_jni_mu);
            (void)adm_jni_s_db_op((uint8_t *)g_dbs, (int64_t)sizeof(g_dbs), ADM_JNI_DB_SET_RESP,
                                  idx, (int64_t)(uintptr_t)resp_buf, NULL);
            pthread_mutex_unlock(&g_adm_jni_mu);
        }
        *out_resp_buf = resp_buf;
    }
    *out_idx = idx;
    *out_dbh = (AdmDbHandle *)(uintptr_t)io[1];
    if (out_dur != NULL) *out_dur = (AdmJniDurLossState *)(uintptr_t)io[3];
    return ADM_OK;
}

static jint close_db_impl(JNIEnv *env, jlong db_handle, jlongArray out_loss_range) {
    int64_t io[5] = { 0, 0, 0, 0, 0 };
    pthread_mutex_lock(&g_adm_jni_mu);
    int32_t err = (int32_t)adm_jni_s_db_op((uint8_t *)g_dbs, (int64_t)sizeof(g_dbs), ADM_JNI_DB_CLOSE,
                                           db_handle, (int64_t)g_thread_owner, io);
    pthread_mutex_unlock(&g_adm_jni_mu);
    if (err != ADM_OK) return (jint)err;

    AdmDbHandle *dbh = (AdmDbHandle *)(uintptr_t)io[0];
    AdmJniDurLossState *dur_state = (AdmJniDurLossState *)(uintptr_t)io[1];
    uint8_t *resp_buf = (uint8_t *)(uintptr_t)io[2];

    /* Keep durability-lost callback registered across adm_db_close so final-flush failures are captured. */
    int32_t rc = adm_db_close(dbh);
    int64_t had_loss = 0, range[2] = { 0, 0 };
    if (dur_state != NULL) {
        pthread_mutex_lock(&g_adm_jni_mu);
        had_loss = adm_jni_s_dur_loss_op((uint8_t *)dur_state, (int64_t)sizeof(*dur_state),
                                         ADM_JNI_DUR_POLL, 0, 0, range);
        pthread_mutex_unlock(&g_adm_jni_mu);
        free(dur_state);
    }
    free(resp_buf);
    pthread_mutex_lock(&g_adm_jni_mu);
    (void)adm_jni_s_shell_op((uint8_t *)g_shells, (int64_t)sizeof(g_shells), ADM_JNI_SH_DEC_DBS, io[3], io[4], NULL);
    pthread_mutex_unlock(&g_adm_jni_mu);

    if (out_loss_range != NULL) {
        jlong vals[3] = { had_loss > 0 ? (jlong)1 : (jlong)0, (jlong)range[0], (jlong)range[1] };
        (void)write_longs(env, out_loss_range, vals, 3);
    }
    return (jint)rc;
}

static jlong publish_opened_db(JNIEnv *env, uint32_t s_idx, uint32_t s_gen, int32_t rc, AdmDbHandle *dbh,
                               AdmJniDurLossState *dur_state, int32_t writable, int32_t degraded,
                               jintArray out_flags) {
    if (rc != ADM_OK || dbh == NULL) {
        free(dur_state); release_shell(s_idx, s_gen);
        write_int3(env, out_flags, rc != ADM_OK ? rc : ADM_ERR_IO, writable, degraded);
        return 0;
    }
    (void)adm_db_set_durability_lost_cb(dbh, adm_jni_dur_lost_cb, dur_state);

    pthread_mutex_lock(&g_adm_jni_mu);
    uint64_t tid = jni_claim_owner_locked();
    int64_t io[3] = { g_next_gen, (int64_t)(uintptr_t)dbh, (int64_t)(uintptr_t)dur_state };
    jlong handle = (jlong)adm_jni_s_db_op((uint8_t *)g_dbs, (int64_t)sizeof(g_dbs), ADM_JNI_DB_PUBLISH,
                                          (int64_t)tid, ((int64_t)s_gen << 32) | (int64_t)s_idx, io);
    if (handle != 0) {
        g_next_gen = io[0];
        (void)adm_jni_s_shell_op((uint8_t *)g_shells, (int64_t)sizeof(g_shells),
                                 ADM_JNI_SH_ON_DB_PUB, s_idx, s_gen, NULL);
    }
    pthread_mutex_unlock(&g_adm_jni_mu);

    if (handle == 0) {
        /* Close dbh while shell in_flight is still held so concurrent nativeShellDestroy cannot UAF the shell. */
        (void)adm_db_set_durability_lost_cb(dbh, NULL, NULL);
        (void)adm_db_close(dbh);
        free(dur_state); release_shell(s_idx, s_gen);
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
    char name_buf[ADM_JNI_MAX_NAME_BYTES];
    size_t req_len = 0u;
    int32_t st = (env == NULL || create_req == NULL || heap_budget_bytes < 0) ? ADM_ERR_BAD_ARG
        : copy_jstring_utf8(env, db_name, name_buf, sizeof(name_buf), true);
    if (st == ADM_OK) st = check_jbytes_len(env, create_req, 1u, ADM_JNI_MAX_REQ_BYTES, &req_len);
    AdmJniSealKeys keys;
    if (st == ADM_OK && is_sealed) st = copy_seal_keys(env, db_id, dek_atrest, group_id, dek_sync, 0, &keys);
    if (st != ADM_OK) { write_status(env, out_status, st); return NULL; }

    uint32_t s_idx = 0u, s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) {
        if (is_sealed) wipe_seal_keys(&keys);
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return NULL;
    }
    uint8_t *req_buf = NULL, *resp_buf = NULL;
    int32_t rc = copy_jbytes_checked(env, create_req, req_len, &req_buf);
    if (rc == ADM_OK && (resp_buf = (uint8_t *)malloc(ADM_JNI_MAX_RESP_BYTES)) == NULL) rc = ADM_ERR_CAPACITY_EXCEEDED;
    size_t resp_len = 0u;
    if (rc == ADM_OK) {
        rc = !is_sealed
            ? adm_db_create(shell, name_buf, (int32_t)dur_mode, (uint64_t)heap_budget_bytes,
                            req_buf, req_len, resp_buf, ADM_JNI_MAX_RESP_BYTES, &resp_len)
            : (adm_db_create_sealed != NULL
               ? adm_db_create_sealed(shell, name_buf, (int32_t)dur_mode, (uint64_t)heap_budget_bytes,
                                      &keys.cfg, req_buf, req_len, resp_buf, ADM_JNI_MAX_RESP_BYTES, &resp_len)
               : ADM_ERR_UNSUPPORTED_PROFILE);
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
    if (shell == NULL) { write_int3(env, out_flags, ADM_ERR_BAD_ARG, 0, 0); return NULL; }
    AdmJniDurLossState *dur = (AdmJniDurLossState *)calloc(1u, sizeof(AdmJniDurLossState));
    if (dur == NULL) { release_shell(*s_idx, *s_gen); write_int3(env, out_flags, ADM_ERR_CAPACITY_EXCEEDED, 0, 0); return NULL; }
    *out_dur = dur;
    return shell;
}

static jlong open_db_opts_common(JNIEnv *env, jlong shell_handle, jstring db_name, jboolean require_writable,
                                 jint mmap_override, jint open_verify, jint seg_format, bool is_v2,
                                 jbyteArray search_defs_admq, jintArray out_flags) {
    if (env == NULL || !jarray_len_ok(env, out_flags, 3)) return 0;
    char name_buf[ADM_JNI_MAX_NAME_BYTES];
    size_t defs_n = 0u;
    int32_t st = (int32_t)adm_jni_s_check_args(ADM_JNI_CHK_OPEN_OPTS, mmap_override, open_verify, seg_format, is_v2 ? 1 : 0);
    if (st == ADM_OK) st = copy_jstring_utf8(env, db_name, name_buf, sizeof(name_buf), true);
    if (st == ADM_OK) st = check_jbytes_len(env, search_defs_admq, 0u, ADM_JNI_MAX_REQ_BYTES - 20u, &defs_n);
    if (st != ADM_OK) { write_int3(env, out_flags, st, 0, 0); return 0; }

    uint32_t s_idx = 0u, s_gen = 0u;
    AdmJniDurLossState *dur_state = NULL;
    AdmShell *shell = open_shell_and_dur(env, shell_handle, &s_idx, &s_gen, &dur_state, out_flags);
    if (shell == NULL) return 0;
    uint8_t *defs_buf = NULL;
    int32_t dst = copy_jbytes_checked(env, search_defs_admq, defs_n, &defs_buf);
    if (dst != ADM_OK) { free(dur_state); release_shell(s_idx, s_gen); write_int3(env, out_flags, dst, 0, 0); return 0; }

    AdmDbHandle *dbh = NULL;
    int32_t writable = 0, degraded = 0, rc = ADM_ERR_UNSUPPORTED_PLATFORM, req_w = (require_writable != JNI_FALSE) ? 1 : 0;
    if (is_v2 && adm_db_open_with_opts2 != NULL) {
        AdmOpenOptsV2 o2 = { .struct_size = (uint32_t)sizeof(AdmOpenOptsV2), .abi_version = ADM_OPEN_OPTS_V2_VERSION,
                             .require_writable = req_w, .mmap_override = (int32_t)mmap_override,
                             .open_defs_mv = defs_buf, .open_defs_mv_len = defs_n,
                             .open_verify = (int32_t)open_verify, .seg_format_override = (int32_t)seg_format };
        rc = adm_db_open_with_opts2(shell, name_buf, &o2, &dbh, &writable, &degraded);
    } else if ((!is_v2 || (open_verify == 0 && seg_format == 0)) && adm_db_open_with_opts != NULL) {
        AdmOpenOpts o1 = { .require_writable = req_w, .mmap_override = (int32_t)mmap_override,
                           .open_defs_mv = defs_buf, .open_defs_mv_len = defs_n };
        rc = adm_db_open_with_opts(shell, name_buf, &o1, &dbh, &writable, &degraded);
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
        if (lst != ADM_OK) { write_status(env, out_status, lst); return NULL; }
    }
    uint32_t idx = 0u; AdmDbHandle *dbh = NULL; uint8_t *resp_buf = NULL, *req_buf = NULL;
    int32_t err = acquire_db_slot(db_handle, &idx, &dbh, &resp_buf, NULL);
    if (err != ADM_OK) { write_status(env, out_status, err); return NULL; }
    if (need_req && (err = copy_jbytes_checked(env, req_bytes, req_len, &req_buf)) != ADM_OK) {
        release_db_slot(idx); write_status(env, out_status, err); return NULL;
    }

    size_t resp_len = 0u;
    int32_t rc = ADM_ERR_UNSUPPORTED_PROFILE, oom_rc = ADM_ERR_CAPACITY_EXCEEDED;
    int32_t oversize_rc = is_seal_sync ? ADM_ERR_CAPACITY_EXCEEDED : ADM_ERR_BAD_RECORD;
    switch (kind) {
        case ADM_JNI_OP_EXEC_RAW:
            rc = adm_db_exec_raw(dbh, req_buf, req_len, resp_buf, ADM_JNI_MAX_RESP_BYTES, &resp_len); break;
        case ADM_JNI_OP_WRITE_RAW:
            rc = adm_db_write_raw(dbh, req_buf, req_len, (int32_t)arg_i32, resp_buf, ADM_JNI_MAX_RESP_BYTES, &resp_len);
            oom_rc = ADM_ERR_UNKNOWN_OUTCOME; break;
        case ADM_JNI_OP_CHECKPOINT:
            rc = adm_db_maintain_checkpoint(dbh, resp_buf, ADM_JNI_MAX_RESP_BYTES, &resp_len); break;
        case ADM_JNI_OP_SYNC_DURABLE:
            rc = adm_db_sync_step_durable(dbh, req_buf, req_len, resp_buf, ADM_JNI_MAX_RESP_BYTES, &resp_len);
            oom_rc = ADM_ERR_UNKNOWN_OUTCOME; break;
        case ADM_JNI_OP_SYNC_SEAL:
            if (adm_db_sync_seal != NULL)
                rc = adm_db_sync_seal(dbh, (int32_t)arg_i32, req_buf, req_len, resp_buf, ADM_JNI_MAX_RESP_BYTES, &resp_len);
            adm_seal_wipe_bytes(req_buf, req_len); break;
        case ADM_JNI_OP_SYNC_OPEN:
            if (adm_db_sync_open != NULL)
                rc = adm_db_sync_open(dbh, (int32_t)arg_i32, req_buf, req_len, resp_buf, ADM_JNI_MAX_RESP_BYTES, &resp_len);
            break;
    }
    free(req_buf);
    jbyteArray out = finish_jbyte_resp(env, &rc, resp_buf, resp_len, oom_rc, oversize_rc);
    release_db_slot(idx);
    write_status(env, out_status, rc);
    return out;
}

JNIEXPORT jlong JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeShellCreate(
    JNIEnv *env, jclass clazz, jstring root_dir, jstring container_dir,
    jlong process_budget_bytes, jint max_open_slots, jintArray out_status) {
    (void)clazz;
    char root_buf[ADM_JNI_MAX_PATH_BYTES], cont_buf[ADM_JNI_MAX_PATH_BYTES];
    if (env == NULL ||
        adm_jni_s_check_args(ADM_JNI_CHK_SH_CREATE, process_budget_bytes, max_open_slots, 0, 0) != 0 ||
        copy_jstring_utf8(env, root_dir, root_buf, sizeof(root_buf), true) != ADM_OK ||
        copy_jstring_utf8(env, container_dir, cont_buf, sizeof(cont_buf), true) != ADM_OK) {
        write_status(env, out_status, ADM_ERR_BAD_ARG);
        return 0;
    }
    AdmConfig cfg = { .root_dir = root_buf, .container_dir = cont_buf,
                      .process_budget_bytes = (uint64_t)process_budget_bytes, .max_open_slots = (uint32_t)max_open_slots };
    AdmShell *shell = NULL;
    int32_t rc = adm_shell_create(&cfg, &shell);
    if (rc != ADM_OK || shell == NULL) { write_status(env, out_status, rc != ADM_OK ? rc : ADM_ERR_IO); return 0; }

    pthread_mutex_lock(&g_adm_jni_mu);
    jlong handle = (jlong)adm_jni_s_shell_op((uint8_t *)g_shells, (int64_t)sizeof(g_shells), ADM_JNI_SH_INSTALL,
                                             (int64_t)(uintptr_t)shell, 0, &g_next_gen);
    pthread_mutex_unlock(&g_adm_jni_mu);
    if (handle == 0) { (void)adm_shell_destroy(shell); write_status(env, out_status, ADM_ERR_CAPACITY_EXCEEDED); return 0; }
    write_status(env, out_status, ADM_OK);
    return handle;
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeShellDestroy(
    JNIEnv *env, jclass clazz, jlong shell_handle) {
    (void)env; (void)clazz;
    int64_t sh_ptr = 0;
    pthread_mutex_lock(&g_adm_jni_mu);
    int32_t err = (int32_t)adm_jni_s_shell_op((uint8_t *)g_shells, (int64_t)sizeof(g_shells),
                                              ADM_JNI_SH_DESTROY, shell_handle, 0, &sh_ptr);
    pthread_mutex_unlock(&g_adm_jni_mu);
    return err != ADM_OK ? (jint)err : (jint)adm_shell_destroy((AdmShell *)(uintptr_t)sh_ptr);
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbCreate(
    JNIEnv *env, jclass clazz, jlong shell_handle, jstring db_name, jint dur_mode,
    jlong heap_budget_bytes, jbyteArray create_req, jintArray out_status) {
    (void)clazz;
    return create_db_common(env, shell_handle, db_name, dur_mode, heap_budget_bytes,
                            false, NULL, NULL, 0, NULL, create_req, out_status);
}

JNIEXPORT jlong JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbOpen(
    JNIEnv *env, jclass clazz, jlong shell_handle, jstring db_name, jboolean require_writable, jintArray out_flags) {
    (void)clazz;
    if (env == NULL) return 0;
    char name_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, db_name, name_buf, sizeof(name_buf), true) != ADM_OK) {
        write_int3(env, out_flags, ADM_ERR_BAD_ARG, 0, 0); return 0;
    }
    uint32_t s_idx = 0u, s_gen = 0u;
    AdmJniDurLossState *dur_state = NULL;
    AdmShell *shell = open_shell_and_dur(env, shell_handle, &s_idx, &s_gen, &dur_state, out_flags);
    if (shell == NULL) return 0;
    AdmDbHandle *dbh = NULL; int32_t writable = 0, degraded = 0;
    int32_t rc = adm_db_open(shell, name_buf, require_writable != JNI_FALSE ? 1 : 0, &dbh, &writable, &degraded);
    return publish_opened_db(env, s_idx, s_gen, rc, dbh, dur_state, writable, degraded, out_flags);
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbExecRaw(
    JNIEnv *env, jclass clazz, jlong db_handle, jbyteArray req_bytes, jintArray out_status) {
    (void)clazz;
    return db_bytes_op_common(env, db_handle, ADM_JNI_OP_EXEC_RAW, 0, req_bytes, out_status);
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbWriteRaw(
    JNIEnv *env, jclass clazz, jlong db_handle, jbyteArray req_bytes, jboolean explicit_flush, jintArray out_status) {
    (void)clazz;
    return db_bytes_op_common(env, db_handle, ADM_JNI_OP_WRITE_RAW, explicit_flush != JNI_FALSE ? 1 : 0, req_bytes, out_status);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbFlush(
    JNIEnv *env, jclass clazz, jlong db_handle, jlongArray out_flushed_lsn) {
    (void)clazz;
    if (env == NULL) return ADM_ERR_BAD_ARG;
    uint32_t idx = 0u; AdmDbHandle *dbh = NULL;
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

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbMaintainCheckpoint(
    JNIEnv *env, jclass clazz, jlong db_handle, jintArray out_status) {
    (void)clazz;
    return db_bytes_op_common(env, db_handle, ADM_JNI_OP_CHECKPOINT, 0, NULL, out_status);
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbSyncStepDurable(
    JNIEnv *env, jclass clazz, jlong db_handle, jbyteArray req_bytes, jintArray out_status) {
    (void)clazz;
    return db_bytes_op_common(env, db_handle, ADM_JNI_OP_SYNC_DURABLE, 0, req_bytes, out_status);
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeRandomBytes(
    JNIEnv *env, jclass clazz, jint length) {
    (void)clazz;
    uint8_t buf[4096];
    if (env == NULL || adm_jni_s_check_args(ADM_JNI_CHK_RAND_LEN, length, (int64_t)sizeof(buf), 0, 0) != 0) return NULL;
    return adm_shell_random_bytes(buf, (size_t)length) == ADM_OK ? make_jbyte_array(env, buf, (size_t)length) : NULL;
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeSetDurabilityLostCallback(
    JNIEnv *env, jclass clazz, jlong db_handle, jboolean enabled) {
    (void)env; (void)clazz;
    uint32_t idx = 0u; AdmDbHandle *dbh = NULL; AdmJniDurLossState *dur_state = NULL;
    int32_t err = acquire_db_slot(db_handle, &idx, &dbh, NULL, &dur_state);
    if (err != ADM_OK) return (jint)err;
    int32_t rc = enabled != JNI_FALSE ? adm_db_set_durability_lost_cb(dbh, adm_jni_dur_lost_cb, dur_state)
                                      : adm_db_set_durability_lost_cb(dbh, NULL, NULL);
    release_db_slot(idx);
    return (jint)rc;
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativePollDurabilityLoss(
    JNIEnv *env, jclass clazz, jlong db_handle, jlongArray out_range) {
    (void)clazz;
    if (!jarray_len_ok(env, out_range, 2)) return ADM_ERR_BAD_ARG;
    int64_t ds_ptr = 0, range[2] = { 0, 0 }, had_loss = 0;
    pthread_mutex_lock(&g_adm_jni_mu);
    int32_t err = (int32_t)adm_jni_s_db_op((uint8_t *)g_dbs, (int64_t)sizeof(g_dbs), ADM_JNI_DB_POLL_LOSS,
                                           db_handle, (int64_t)g_thread_owner, &ds_ptr);
    if (err == ADM_OK) {
        had_loss = adm_jni_s_dur_loss_op((uint8_t *)(uintptr_t)ds_ptr, (int64_t)sizeof(AdmJniDurLossState),
                                         ADM_JNI_DUR_POLL, 0, 0, range);
    }
    pthread_mutex_unlock(&g_adm_jni_mu);
    if (err != ADM_OK) return (jint)err;
    if (had_loss <= 0) return 0;
    jlong vals[2] = { (jlong)range[0], (jlong)range[1] };
    return write_longs(env, out_range, vals, 2) ? 1 : ADM_ERR_IO;
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbClose(
    JNIEnv *env, jclass clazz, jlong db_handle) {
    (void)clazz;
    return close_db_impl(env, db_handle, NULL);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbCloseWithLoss(
    JNIEnv *env, jclass clazz, jlong db_handle, jlongArray out_loss_range) {
    (void)clazz;
    return close_db_impl(env, db_handle, out_loss_range);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbDestroy(
    JNIEnv *env, jclass clazz, jlong shell_handle, jstring db_name) {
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

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeProfileLevel(
    JNIEnv *env, jclass clazz, jlong shell_handle) {
    (void)env; (void)clazz;
    uint32_t s_idx = 0u, s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) return -1;
    int32_t lvl = adm_db_profile_level(shell);
    release_shell(s_idx, s_gen);
    return (jint)lvl;
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeValidateBridgeStoreId(
    JNIEnv *env, jclass clazz, jstring store_id) {
    (void)clazz;
    char id_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, store_id, id_buf, sizeof(id_buf), false) != ADM_OK || !is_valid_bridge_ident(id_buf, false))
        return ADM_ERR_BAD_ARG;
    return (jint)adm_bridge_validate_store_id(id_buf);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeEmitLiveHint(
    JNIEnv *env, jclass clazz, jstring store_id, jstring query_tag, jlong generation) {
    (void)clazz;
    char store_buf[ADM_JNI_MAX_NAME_BYTES], tag_buf[ADM_JNI_MAX_NAME_BYTES];
    if (generation < 0 ||
        copy_jstring_utf8(env, store_id, store_buf, sizeof(store_buf), false) != ADM_OK ||
        copy_jstring_utf8(env, query_tag, tag_buf, sizeof(tag_buf), false) != ADM_OK ||
        !is_valid_bridge_ident(store_buf, false) || !is_valid_bridge_ident(tag_buf, true)) {
        return ADM_ERR_BAD_ARG;
    }
    bool delivered = false;
    return (jint)adm_bridge_emit_hint(store_buf, tag_buf, (uint64_t)generation, adm_jni_live_hint_cb, &delivered);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDetectDurabilityClass(
    JNIEnv *env, jclass clazz, jlong shell_handle, jintArray out_class) {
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

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeFreeSpaceBytes(
    JNIEnv *env, jclass clazz, jlong shell_handle, jlongArray out_bytes) {
    (void)clazz;
    if (!jarray_len_ok(env, out_bytes, 1)) return ADM_ERR_BAD_ARG;
    uint32_t s_idx = 0u, s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) return ADM_ERR_BAD_ARG;
    uint64_t bytes = 0u;
    int32_t rc = adm_shell_free_space(shell, &bytes);
    release_shell(s_idx, s_gen);
    if (rc == ADM_OK) {
        jlong clamped = (jlong)adm_jni_s_check_args(ADM_JNI_CHK_CLAMP_U64, (int64_t)bytes, 0, 0, 0);
        if (!write_longs(env, out_bytes, &clamped, 1)) return ADM_ERR_IO;
    }
    return (jint)rc;
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbCreateSealed(
    JNIEnv *env, jclass clazz, jlong shell_handle, jstring db_name, jint dur_mode, jlong heap_budget_bytes,
    jbyteArray db_id, jbyteArray dek_atrest, jlong group_id, jbyteArray dek_sync, jbyteArray create_req, jintArray out_status) {
    (void)clazz;
    return create_db_common(env, shell_handle, db_name, dur_mode, heap_budget_bytes,
                            true, db_id, dek_atrest, group_id, dek_sync, create_req, out_status);
}

JNIEXPORT jlong JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbOpenSealed(
    JNIEnv *env, jclass clazz, jlong shell_handle, jstring db_name, jboolean require_writable,
    jbyteArray db_id, jbyteArray dek_atrest, jlong group_id, jbyteArray dek_sync, jlong min_generation, jintArray out_flags) {
    (void)clazz;
    if (env == NULL || (*env)->ExceptionCheck(env)) return 0;
    if (!jarray_len_ok(env, out_flags, 3)) { write_status(env, out_flags, ADM_ERR_BAD_ARG); return 0; }
    char name_buf[ADM_JNI_MAX_NAME_BYTES];
    AdmJniSealKeys keys;
    int32_t st = copy_jstring_utf8(env, db_name, name_buf, sizeof(name_buf), true);
    if (st == ADM_OK) st = copy_seal_keys(env, db_id, dek_atrest, group_id, dek_sync, min_generation, &keys);
    if (st != ADM_OK) { write_int3(env, out_flags, st, 0, 0); return 0; }
    uint32_t s_idx = 0u, s_gen = 0u;
    AdmJniDurLossState *dur_state = NULL;
    AdmShell *shell = open_shell_and_dur(env, shell_handle, &s_idx, &s_gen, &dur_state, out_flags);
    if (shell == NULL) { wipe_seal_keys(&keys); return 0; }
    AdmDbHandle *dbh = NULL; int32_t writable = 0, degraded = 0, rc = ADM_ERR_UNSUPPORTED_PROFILE;
    if (adm_db_open_sealed != NULL)
        rc = adm_db_open_sealed(shell, name_buf, require_writable != JNI_FALSE ? 1 : 0, &keys.cfg, &dbh, &writable, &degraded);
    wipe_seal_keys(&keys);
    return publish_opened_db(env, s_idx, s_gen, rc, dbh, dur_state, writable, degraded, out_flags);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbManifestGeneration(
    JNIEnv *env, jclass clazz, jlong db_handle, jlongArray out_gen) {
    (void)clazz;
    if (!jarray_len_ok(env, out_gen, 1)) return ADM_ERR_BAD_ARG;
    uint32_t idx = 0u; AdmDbHandle *dbh = NULL;
    int32_t ast = acquire_db_slot(db_handle, &idx, &dbh, NULL, NULL);
    if (ast != ADM_OK) return ast;
    uint64_t gen = 0u;
    int32_t rc = adm_db_manifest_generation != NULL ? adm_db_manifest_generation(dbh, &gen) : ADM_ERR_UNSUPPORTED_PROFILE;
    release_db_slot(idx);
    if (rc == ADM_OK) { jlong jg = (jlong)gen; if (!write_longs(env, out_gen, &jg, 1)) return ADM_ERR_BAD_ARG; }
    return rc;
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbSyncSeal(
    JNIEnv *env, jclass clazz, jlong db_handle, jint direction, jbyteArray raw_admc, jintArray out_status) {
    (void)clazz;
    return db_bytes_op_common(env, db_handle, ADM_JNI_OP_SYNC_SEAL, direction, raw_admc, out_status);
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbSyncOpen(
    JNIEnv *env, jclass clazz, jlong db_handle, jint expected_dir, jbyteArray sealed_env, jintArray out_status) {
    (void)clazz;
    return db_bytes_op_common(env, db_handle, ADM_JNI_OP_SYNC_OPEN, expected_dir, sealed_env, out_status);
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbSyncPassSealed(
    JNIEnv *env, jclass clazz, jlong db_handle, jstring peer_id, jlong pass_id, jlong budget_rts, jintArray out_meta) {
    (void)clazz;
    if (env == NULL || (*env)->ExceptionCheck(env)) return NULL;
    if (!jarray_len_ok(env, out_meta, 3)) { write_status(env, out_meta, ADM_ERR_BAD_ARG); return NULL; }
    char peer_buf[ADM_JNI_MAX_NAME_BYTES];
    if (copy_jstring_utf8(env, peer_id, peer_buf, sizeof(peer_buf), true) != ADM_OK) {
        write_int3(env, out_meta, ADM_ERR_BAD_ARG, 0, 0); return NULL;
    }
    uint32_t idx = 0u; AdmDbHandle *dbh = NULL; uint8_t *out_buf = NULL;
    int32_t ast = acquire_db_slot(db_handle, &idx, &dbh, &out_buf, NULL);
    if (ast != ADM_OK) { write_int3(env, out_meta, ast, 0, 0); return NULL; }
    size_t out_len = 0u; int32_t kind = 0, skew = 0, rc = ADM_ERR_UNSUPPORTED_PROFILE;
    if (adm_db_sync_pass_sealed != NULL)
        rc = adm_db_sync_pass_sealed(dbh, peer_buf, (int64_t)pass_id, (int64_t)budget_rts,
                                     out_buf, ADM_JNI_MAX_RESP_BYTES, &out_len, &kind, &skew);
    jbyteArray res = finish_jbyte_resp(env, &rc, out_buf, out_len, ADM_ERR_CAPACITY_EXCEEDED, ADM_ERR_CAPACITY_EXCEEDED);
    release_db_slot(idx);
    write_int3(env, out_meta, rc, kind, skew);
    return res;
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeDbSyncStepSealed(
    JNIEnv *env, jclass clazz, jlong db_handle, jint role, jstring peer_id, jbyteArray in_sealed_env,
    jlong pt_ms, jlong max_resp_rows, jintArray out_meta) {
    (void)clazz;
    if (env == NULL || (*env)->ExceptionCheck(env)) return NULL;
    if (!jarray_len_ok(env, out_meta, 3)) { write_status(env, out_meta, ADM_ERR_BAD_ARG); return NULL; }
    char peer_buf[ADM_JNI_MAX_NAME_BYTES];
    size_t in_len = 0u;
    int32_t st = (int32_t)adm_jni_s_check_args(ADM_JNI_CHK_SYNC_STEP, role, pt_ms, max_resp_rows, 0);
    if (st == ADM_OK) st = copy_jstring_utf8(env, peer_id, peer_buf, sizeof(peer_buf), true);
    if (st == ADM_OK) st = check_jbytes_len(env, in_sealed_env, 1u, ADM_JNI_MAX_REQ_BYTES, &in_len);
    if (st != ADM_OK) { write_int3(env, out_meta, st, 0, 0); return NULL; }
    uint32_t idx = 0u; AdmDbHandle *dbh = NULL; uint8_t *out_buf = NULL, *in_buf = NULL;
    int32_t ast = acquire_db_slot(db_handle, &idx, &dbh, &out_buf, NULL);
    if (ast != ADM_OK) { write_int3(env, out_meta, ast, 0, 0); return NULL; }
    int32_t cst = copy_jbytes_checked(env, in_sealed_env, in_len, &in_buf);
    if (cst != ADM_OK) { release_db_slot(idx); write_int3(env, out_meta, cst, 0, 0); return NULL; }
    size_t out_len = 0u; int32_t kind_or_changed = 0, skew = 0, rc = ADM_ERR_UNSUPPORTED_PROFILE;
    if (adm_db_sync_step_sealed != NULL)
        rc = adm_db_sync_step_sealed(dbh, (int32_t)role, peer_buf, in_buf, in_len, (int64_t)pt_ms,
                                     (int64_t)max_resp_rows, out_buf, ADM_JNI_MAX_RESP_BYTES, &out_len, &kind_or_changed, &skew);
    free(in_buf);
    jbyteArray res = finish_jbyte_resp(env, &rc, out_buf, out_len, ADM_ERR_CAPACITY_EXCEEDED, ADM_ERR_CAPACITY_EXCEEDED);
    release_db_slot(idx);
    write_int3(env, out_meta, rc, kind_or_changed, skew);
    return res;
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeSetMmapEnabled(
    JNIEnv *env, jclass clazz, jlong shell_handle, jboolean enabled) {
    (void)clazz;
    if (env != NULL && (*env)->ExceptionCheck(env)) return ADM_ERR_BAD_ARG;
    uint32_t s_idx = 0u, s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) return ADM_ERR_BAD_ARG;
    int32_t rc = adm_shell_set_mmap_enabled != NULL
        ? adm_shell_set_mmap_enabled(shell, enabled != JNI_FALSE) : ADM_ERR_UNSUPPORTED_PLATFORM;
    release_shell(s_idx, s_gen);
    return (jint)rc;
}

JNIEXPORT jboolean JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeMmapEnabled(
    JNIEnv *env, jclass clazz, jlong shell_handle) {
    (void)clazz;
    if (env != NULL && (*env)->ExceptionCheck(env)) return JNI_FALSE;
    uint32_t s_idx = 0u, s_gen = 0u;
    AdmShell *shell = acquire_shell(shell_handle, &s_idx, &s_gen);
    if (shell == NULL) return JNI_FALSE;
    bool enabled = adm_shell_mmap_enabled != NULL ? adm_shell_mmap_enabled(shell) : false;
    release_shell(s_idx, s_gen);
    return enabled ? JNI_TRUE : JNI_FALSE;
}

JNIEXPORT jlong JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeOpenWithOpts(
    JNIEnv *env, jclass clazz, jlong shell_handle, jstring db_name, jboolean require_writable,
    jint mmap_override, jbyteArray search_defs_admq, jintArray out_flags) {
    (void)clazz;
    return open_db_opts_common(env, shell_handle, db_name, require_writable, mmap_override, 0, 0, false, search_defs_admq, out_flags);
}

JNIEXPORT void JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeRequestCheckpointCancel(
    JNIEnv *env, jclass clazz, jlong db_handle) {
    (void)env; (void)clazz;
    pthread_mutex_lock(&g_adm_jni_mu);
    int64_t dp = adm_jni_s_db_op((uint8_t *)g_dbs, (int64_t)sizeof(g_dbs), ADM_JNI_DB_CKPT_CANCEL, db_handle, 0, NULL);
    if (dp != 0 && adm_db_request_ckpt_cancel != NULL) adm_db_request_ckpt_cancel((AdmDbHandle *)(uintptr_t)dp);
    pthread_mutex_unlock(&g_adm_jni_mu);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeMappedSegmentCount(
    JNIEnv *env, jclass clazz, jlong db_handle) {
    (void)clazz;
    if (env != NULL && (*env)->ExceptionCheck(env)) return -1;
    uint32_t idx = 0u; AdmDbHandle *dbh = NULL;
    if (acquire_db_slot(db_handle, &idx, &dbh, NULL, NULL) != ADM_OK) return -1;
    uint32_t cnt = adm_db_mapped_segment_count != NULL ? adm_db_mapped_segment_count(dbh) : 0u;
    release_db_slot(idx);
    return (jint)adm_jni_s_check_args(ADM_JNI_CHK_CLAMP_U32, (int64_t)cnt, 0, 0, 0);
}

JNIEXPORT jlong JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeOpenWithOpts2(
    JNIEnv *env, jclass clazz, jlong shell_handle, jstring db_name, jboolean require_writable,
    jint mmap_override, jint open_verify, jint seg_format, jbyteArray search_defs_admq, jintArray out_flags) {
    (void)clazz;
    return open_db_opts_common(env, shell_handle, db_name, require_writable,
                               mmap_override, open_verify, seg_format, true, search_defs_admq, out_flags);
}

JNIEXPORT jint JNICALL Java_com_alien_dbmobile_AlienDBNative_nativeSetSegFormat(
    JNIEnv *env, jclass clazz, jlong db_handle, jint seg_format) {
    (void)clazz;
    if ((env != NULL && (*env)->ExceptionCheck(env)) ||
        adm_jni_s_check_args(ADM_JNI_CHK_SEG_FMT, seg_format, 0, 0, 0) != 0) return ADM_ERR_BAD_ARG;
    uint32_t idx = 0u; AdmDbHandle *dbh = NULL;
    int32_t ast = acquire_db_slot(db_handle, &idx, &dbh, NULL, NULL);
    if (ast != ADM_OK) return ast;
    int32_t rc = adm_db_set_seg_format != NULL ? adm_db_set_seg_format(dbh, (int32_t)seg_format) : ADM_ERR_UNSUPPORTED_PLATFORM;
    release_db_slot(idx);
    return (jint)rc;
}
