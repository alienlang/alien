/* Private internal prototypes for the Typed Alien-S leaves (`lib/db_mobile/adm_jni_leaf_s.aln` and
 * `ext/db_mobile/android/adm_jni_shell_leaf_s.aln`) called by `ext/db_mobile/android/adm_jni.c`.
 * Internal to `ext/db_mobile/android/adm_jni.c`; never export from `libaliendb_mobile.so`. */
#ifndef ADM_JNI_LEAF_S_H
#define ADM_JNI_LEAF_S_H
#include <stdint.h>
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adm_jni_leaf_s requires a little-endian target"
#endif
#if defined(__GNUC__) || defined(__clang__)
#define ADM_JNI_LEAF_HIDDEN __attribute__((visibility("hidden")))
#else
#define ADM_JNI_LEAF_HIDDEN
#endif
#ifdef __cplusplus
extern "C" {
#endif
/* Slot operations. Close-end and poll: io[3] = {lost, from, to}. */
enum {
    ADM_JNI_SH_INSTALL, ADM_JNI_CANCEL, ADM_JNI_LOSS_RECORD, ADM_JNI_DB_PUBLISH, ADM_JNI_SH_DESTROY,
    ADM_JNI_PIN_SHELL, ADM_JNI_PIN_DB, ADM_JNI_UNPIN, ADM_JNI_DB_CLOSE, ADM_JNI_DB_CLOSE_END, ADM_JNI_LOSS_POLL
};
ADM_JNI_LEAF_HIDDEN
int64_t adm_jni_s_slot_op(uint8_t *st_base, int64_t st_len, int64_t op, int64_t a0, int64_t a1, int64_t *io);
/* Nonempty name or bridge store_id/query_tag. */
enum { ADM_JNI_STR_NAME = -1, ADM_JNI_STR_STORE_ID, ADM_JNI_STR_TAG };
enum { ADM_JNI_CHK_BYTES = 0, ADM_JNI_CHK_SH_CREATE = 5, ADM_JNI_CHK_JSTR = 9, ADM_JNI_CHK_RAND_LEN = 11 };
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_valid_jstr(const uint8_t *s_base, int64_t s_len, int64_t mode);
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_check_args(int64_t mode, int64_t a, int64_t b, int64_t c);
/* Steps consumed by the host. Input wipe policy stays private to the leaf. */
enum { ADM_JNI_PLAN_REQ = 1, ADM_JNI_PLAN_NAME = 2, ADM_JNI_PLAN_SHELL = 128,
       ADM_JNI_PLAN_SEAL = 256, ADM_JNI_PLAN_RESP = 512, ADM_JNI_PLAN_DEFS = 1024 };
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_wipe(uint8_t *buf_base, int64_t buf_len);
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_wipe_inputs(int64_t plan, uint8_t *req_base, int64_t req_len,
                                                  uint8_t *keys_base, int64_t keys_len);
typedef enum {
    BYTE_EXEC_RAW, BYTE_WRITE_RAW, BYTE_CHECKPOINT, BYTE_SYNC_DURABLE, BYTE_SYNC_SEAL,
    BYTE_SYNC_OPEN, BYTE_SYNC_PASS, BYTE_SYNC_STEP, BYTE_CREATE, BYTE_CREATE_SEALED
} ByteOp;
ADM_JNI_LEAF_HIDDEN
int64_t adm_jni_s_bytes_post(int64_t rc, int64_t ran, int64_t n, const uint8_t *buf, int64_t *io);
ADM_JNI_LEAF_HIDDEN
int64_t adm_jni_s_bytes_pre(int64_t kind, int64_t out_len, int64_t arg, int64_t x, int64_t y, int64_t *io);
enum { ADM_JNI_OPEN_PLAIN = 1, ADM_JNI_OPEN_OPTS, ADM_JNI_OPEN_SEALED };
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_open_pre(uint8_t *u_base, int64_t u_len, int64_t mode, int64_t out_len,
                                               int64_t req_w, int64_t mmap, int64_t verify, int64_t fmt, int64_t *io);
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_seal_plan(uint64_t *k, int64_t k_len, int64_t *lens, int64_t group_id,
                                                int64_t min_gen);
/* Scalar flag-table indices: shell pins 0..5, DB pins 6..10. */
enum {
    SC_DESTROY_DB, SC_PROFILE, SC_DUR_CLASS, SC_FREE_SPACE, SC_SET_MMAP, SC_MMAP,
    SC_FLUSH, SC_DUR_CB, SC_MANIFEST_GEN, SC_MAPPED, SC_SEG_FMT
};
ADM_JNI_LEAF_HIDDEN
int64_t adm_jni_s_call_pre(int64_t kind, int64_t has_env, int64_t out_len, int64_t arg, int64_t *io);
/* Region: +1 int, -1 long, 0 skip. */
ADM_JNI_LEAF_HIDDEN
int64_t adm_jni_s_call_post(int64_t kind, int64_t raw, int64_t v, int64_t *io);
#ifdef __cplusplus
}
#endif
#endif /* ADM_JNI_LEAF_S_H */
