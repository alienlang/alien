/* Private internal prototypes for Typed Alien-S leaves (`lib/db_mobile/adm_jni_leaf_s.aln` and
 * `ext/db_mobile/android/adm_jni_shell_leaf_s.aln`).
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
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_next_gen(int64_t *gen_ptr);
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_pack_handle(int64_t idx, int64_t gen);
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_unpack_handle(int64_t h, int64_t limit, uint32_t *out);
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_valid_utf8_no_nul(const uint8_t *s_base, int64_t s_len);
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_valid_bridge_ident(const uint8_t *s_base, int64_t s_len, int64_t allow_tag);
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_dur_loss_op(uint8_t *st_base, int64_t st_len, int64_t mode, int64_t a, int64_t b, int64_t *out);
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_shell_op(uint8_t *shells_base, int64_t shells_len, int64_t op, int64_t arg0, int64_t arg1, int64_t *io);
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_db_op(uint8_t *dbs_base, int64_t dbs_len, int64_t op, int64_t arg0, int64_t arg1, int64_t *io);
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_check_args(int64_t mode, int64_t a, int64_t b, int64_t c, int64_t d);
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_claim_owner(uint64_t *tl, uint64_t *last);
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_bytes_plan(int64_t kind, int64_t *io);
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_bytes_pre(int64_t kind, int64_t out_len, int64_t role, int64_t x, int64_t y,
                                                int64_t *io);
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_open_pre(int64_t mode, int64_t out_len, int64_t mmap, int64_t verify,
                                               int64_t fmt, int64_t *io);
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_open_plan(uint8_t *u_base, int64_t u_len, int64_t mode, int64_t have,
                                                int64_t req_w, int64_t mmap, int64_t verify, int64_t fmt,
                                                int64_t defs, int64_t defs_len);
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_seal_plan(uint64_t *k, int64_t k_len, int64_t *lens, int64_t group_id,
                                                int64_t min_gen);
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_call_pre(int64_t kind, int64_t has_env, int64_t live, int64_t out_len,
                                               int64_t arg, int64_t *io);
ADM_JNI_LEAF_HIDDEN int64_t adm_jni_s_call_post(int64_t kind, int64_t rc, int64_t v, int64_t *io);
#ifdef __cplusplus
}
#endif
#endif /* ADM_JNI_LEAF_S_H */
