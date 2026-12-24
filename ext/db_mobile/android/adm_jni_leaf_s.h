/* Private Typed Alien-S ABI for adm_jni.c. Never export these leaves from libaliendb_mobile.so. */
#ifndef ADM_JNI_LEAF_S_H
#define ADM_JNI_LEAF_S_H
#include <stdint.h>
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adm_jni_leaf_s requires a little-endian target"
#endif
#if defined(__GNUC__) || defined(__clang__)
#define ADM_JNI_LEAF __attribute__((visibility("hidden"))) int64_t
#define ADM_SHARED __attribute__((noinline))
#define ADM_UNUSED __attribute__((unused))
#else
#define ADM_JNI_LEAF int64_t
#define ADM_SHARED
#define ADM_UNUSED
#endif
#ifdef __cplusplus
extern "C" {
#elif __STDC_VERSION__ >= 201112L
#include <stddef.h>
#include "adm_core.h"
/* Opaque slot storage: 16 shells, 64 DBs and two counters. */
typedef uint64_t AdmJniTable[562];
_Static_assert(sizeof(AdmJniTable) == 4496u && _Alignof(AdmJniTable) == 8u, "opaque table ABI drift");
#ifdef JNIEXPORT
_Static_assert(_Generic((jint *)0, int32_t *: 1, default: 0) && _Generic((jlong *)0, int64_t *: 1, default: 0),
               "JNI integer ABI drift");
/* Sealed create and open borrow the three arrays in AdmJniSealKeys order through the synchronous call. */
typedef struct {
    jbyteArray arr[3];
    jlong group_id, min_gen;
} AdmJniKeyArgs;
#define ADM_KEY_ARGS jbyteArray db_id, jbyteArray at_rest, jlong group, jbyteArray sync
#define ADM_KEYS(gen) (&(AdmJniKeyArgs){ { db_id, at_rest, sync }, group, gen })
#endif
/* Pin ops write four words. Unpin returns resp to its DB slot and clears the borrowed shell/dbh. */
typedef struct {
    int64_t handle;
    union { AdmShell *shell; AdmDbHandle *dbh; };
    uint8_t *resp;
    int64_t is_shell;
} AdmJniPin;
/* Key order: db_id, dek_atrest, dek_sync. Only the first 96 bytes hold key material. */
typedef struct {
    uint8_t key[3][ADM_SEAL_KEY_BYTES];
    AdmSealKeyConfig cfg;
} AdmJniSealKeys;
/* Publication borrows only the pin and status prefix. The rest belongs to the synchronous caller. */
typedef struct {
    AdmJniPin pin;
    int32_t status[3]; /* rc/class, writable/aux, degraded/skew */
    uint8_t *req;
    uint64_t sizes[2]; /* request length, response capacity */
    size_t resp_len;
    AdmJniSealKeys keys;
    char name[128];
} AdmJniCall;
#define JNI_FIELD(T, f, off, w) (offsetof(T, f) == (off) && sizeof(((const T *)0)->f) == (w))
#define JNI_WORD(T, f, i) JNI_FIELD(T, f, 8u * (i), 8u)
#define JNI_OPT(f, off) JNI_FIELD(AdmOpenOptsV2, f, off, 4u)
#define JNI_KEY(f, i) (JNI_WORD(AdmSealKeyConfig, f, i) && JNI_WORD(AdmSealKeyConfig, f##_len, (i) + 1))
_Static_assert(sizeof(AdmJniPin) == 32u && JNI_WORD(AdmJniPin, handle, 0) && JNI_WORD(AdmJniPin, shell, 1) &&
               JNI_WORD(AdmJniPin, dbh, 1) && JNI_WORD(AdmJniPin, resp, 2) && JNI_WORD(AdmJniPin, is_shell, 3),
               "AdmJniPin must match the four slot-op words");
_Static_assert(JNI_FIELD(AdmJniCall, pin, 0, 32) && JNI_FIELD(AdmJniCall, status, 32, 12), "Publish ABI");
_Static_assert(sizeof(AdmOpenOptsV2) == 40u && ADM_OPEN_OPTS_V2_VERSION == 2u && JNI_OPT(struct_size, 0) &&
               JNI_OPT(abi_version, 4) && JNI_OPT(require_writable, 8) && JNI_OPT(mmap_override, 12) &&
               JNI_OPT(open_verify, 32) && JNI_OPT(seg_format_override, 36) &&
               JNI_WORD(AdmOpenOptsV2, open_defs_mv, 2) && JNI_WORD(AdmOpenOptsV2, open_defs_mv_len, 3), "Open ABI");
_Static_assert(sizeof(AdmJniSealKeys) == 160u && _Alignof(AdmJniSealKeys) == 8u &&
               JNI_FIELD(AdmJniSealKeys, key, 0, 96) && JNI_FIELD(AdmJniSealKeys, cfg, 96, 64) &&
               JNI_KEY(db_id, 0) && JNI_KEY(dek_atrest, 2) && JNI_KEY(dek_sync, 5) &&
               JNI_WORD(AdmSealKeyConfig, group_id, 4) && JNI_WORD(AdmSealKeyConfig, min_generation, 7), "Seal ABI");
_Static_assert(sizeof(uintptr_t) == 8u && sizeof(size_t) == 8u && sizeof(void *) == 8u && sizeof(_Bool) == 1u &&
               ADM_BRIDGE_MAX_NAME_BYTES == 64u && ADM_ADMR_MAX_BYTES == 4194304u && ADM_SEAL_KEY_BYTES == 32u &&
               ADM_U60_MAX == UINT64_C(1152921504606846975) && ADM_SEAL_DB_ID_BYTES == 32u &&
               ADM_OK == 0 && ADM_ERR_BAD_ARG == -1 && ADM_ERR_BAD_RECORD == -2 && ADM_ERR_LOCKED == -5 &&
               ADM_ERR_CAPACITY_EXCEEDED == -11 && ADM_ERR_UNKNOWN_OUTCOME == -14 && ADM_ERR_IO == -16 &&
               ADM_ERR_WRONG_KEY == -19, "LP64/core constant ABI drift");
#undef JNI_FIELD
#undef JNI_WORD
#undef JNI_OPT
#undef JNI_KEY
#endif
/* Slot operations: a0 = handle (shell pointer on install), a1 = owner. */
/* Install writes the handle to io[0] and returns status. Close-end and poll: io = {lost, from, to}. */
enum {
    ADM_JNI_SH_INSTALL, ADM_JNI_CANCEL, ADM_JNI_LOSS_RECORD, ADM_JNI_DB_PUBLISH, ADM_JNI_SH_DESTROY,
    ADM_JNI_PIN_SHELL, ADM_JNI_PIN_DB, ADM_JNI_UNPIN, ADM_JNI_DB_CLOSE, ADM_JNI_DB_CLOSE_END, ADM_JNI_LOSS_POLL
};
ADM_JNI_LEAF adm_jni_s_slot_op(uint8_t *st_base, int64_t st_len, int64_t op, int64_t a0, int64_t a1, int64_t *io);
/* Nonempty name or bridge store_id/query_tag. */
enum { ADM_JNI_STR_NAME = -1, ADM_JNI_STR_STORE_ID, ADM_JNI_STR_TAG };
enum { ADM_JNI_CHK_SH_CREATE = 5, ADM_JNI_CHK_JSTR = 9, ADM_JNI_CHK_RAND_LEN = 11 };
ADM_JNI_LEAF adm_jni_s_valid_utf8_no_nul(const uint8_t *s_base, int64_t s_len);
ADM_JNI_LEAF adm_jni_s_valid_bridge_ident(const uint8_t *s_base, int64_t s_len, int64_t allow_tag);
ADM_JNI_LEAF adm_jni_s_valid_jstr(const uint8_t *s_base, int64_t s_len, int64_t mode);
ADM_JNI_LEAF adm_jni_s_check_args(int64_t mode, int64_t a, int64_t b, int64_t c);
ADM_JNI_LEAF adm_jni_s_pin_plan(int64_t n, int64_t plan, uint64_t *sizes);
/* Only JNI strings and key arrays need host dispatch. */
enum { ADM_JNI_PLAN_NAME = 2, ADM_JNI_PLAN_SEAL = 256 };
ADM_JNI_LEAF adm_jni_s_wipe(uint8_t *buf_base, int64_t buf_len);
/* Safe for any span; `start` repeats its base. 64-bit volatile stores need 8-byte alignment, else bytes. */
ADM_JNI_LEAF adm_jni_s_wipe_aligned(uint8_t *span_base, int64_t span_len, const uint8_t *start);
ADM_JNI_LEAF adm_jni_s_wipe_inputs(int64_t plan, uint8_t *req_base, int64_t req_len,
                                   uint8_t *keys_base, int64_t keys_len);
typedef enum {
    BYTE_EXEC_RAW, BYTE_WRITE_RAW, BYTE_CHECKPOINT, BYTE_SYNC_DURABLE, BYTE_SYNC_SEAL,
    BYTE_SYNC_OPEN, BYTE_SYNC_PASS, BYTE_SYNC_STEP, BYTE_CREATE, BYTE_CREATE_SEALED
} ByteOp;
ADM_JNI_LEAF adm_jni_s_bytes_post(int64_t rc, int64_t ran, int64_t n, const uint8_t *buf, int64_t *io);
ADM_JNI_LEAF adm_jni_s_bytes_pre(int64_t kind, int64_t out_len, int64_t arg, int64_t x, int64_t y, int64_t *io);
enum { ADM_JNI_OPEN_PLAIN = 1, ADM_JNI_OPEN_OPTS, ADM_JNI_OPEN_SEALED };
ADM_JNI_LEAF adm_jni_s_open_pre(uint8_t *u_base, int64_t u_len, int64_t mode, int64_t out_len,
                                int64_t req_w, int64_t mmap, int64_t verify, int64_t fmt, int64_t *io);
ADM_JNI_LEAF adm_jni_s_publish_post(int64_t handle, uint8_t *frame_base, int64_t frame_len);
ADM_JNI_LEAF adm_jni_s_seal_plan(uint64_t *k, int64_t k_len, int64_t *lens, int64_t group_id, int64_t min_gen);
/* Scalar flag-table indices: shell pins 0..5, DB pins 6..10. */
enum {
    SC_DESTROY_DB, SC_PROFILE, SC_DUR_CLASS, SC_FREE_SPACE, SC_SET_MMAP, SC_MMAP,
    SC_FLUSH, SC_DUR_CB, SC_MANIFEST_GEN, SC_MAPPED, SC_SEG_FMT
};
#if !defined(__cplusplus) && __STDC_VERSION__ >= 201112L
_Static_assert(SC_SEG_FMT == 10 && BYTE_CREATE_SEALED == 9 && ADM_JNI_PIN_SHELL == 5 && ADM_JNI_PIN_DB == 6,
               "JNI plan ABI drift");
#endif
ADM_JNI_LEAF adm_jni_s_call_pre(int64_t kind, int64_t has_env, int64_t out_len, int64_t arg, int64_t *io);
/* Region: +1 int, -1 long, 0 skip. */
ADM_JNI_LEAF adm_jni_s_call_post(int64_t kind, int64_t raw, int64_t v, int64_t *io);
#ifdef __cplusplus
}
#endif
#endif /* ADM_JNI_LEAF_S_H */
