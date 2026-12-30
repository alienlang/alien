/* Private prototypes: Typed Alien-S leaves, the JNI view, and the Apple hooks. adm_sp_s_* stay
 * verbatim (--emit-header pin); core adm_s_* leaves are forward-declared in their callers.
 * Not staged with the public XCFramework headers, so nothing here is public SDK surface. */
#ifndef ADM_LEAF_S_H
#define ADM_LEAF_S_H

#include <stdint.h>
#include "adm_core.h"

#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adm_leaf_s requires a little-endian target"
#endif
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility push(hidden)
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* POSIX leaves (ext/db_mobile/core/adm_store_posix_leaf_s.aln); verbatim --emit-header lines. */
int64_t adm_sp_s_ancestry_step(uint8_t *cur_base, int64_t cur_len, int64_t clen, const uint8_t *root_base, int64_t root_len, const uint8_t *cont_base, int64_t cont_len);
int64_t adm_sp_s_row_push(uint8_t *rows_base, int64_t rows_len, int64_t cnt, int64_t stride, const uint8_t *name_base, int64_t name_len);
int64_t adm_sp_s_seq_name(int64_t mode, const uint8_t *fname_base, int64_t fname_len);
int64_t adm_sp_s_destroy_actions(const uint8_t *eds_base, int64_t eds_len, int64_t ed_cnt, const uint8_t *mc_base, int64_t mc_len, uint8_t *act_base, int64_t act_len);
int64_t adm_sp_s_retire(const uint8_t *a_base, int64_t a_len, uint8_t *ops_base, int64_t ops_len);
int64_t adm_sp_s_name_dir_plan(int64_t mode, int64_t step, int64_t k);
int64_t adm_sp_s_pinned_fd(const uint8_t *nm_base, int64_t nm_len, int64_t m0, int64_t m1, int64_t lfd, int64_t lseq);
int64_t adm_sp_s_rows_copy(uint8_t *d_base, int64_t d_len, const uint8_t *s_base, int64_t s_len, int64_t n, int64_t w);
int64_t adm_sp_s_name_class(const uint8_t *nm_base, int64_t nm_len);
int64_t adm_sp_s_delete(const uint8_t *nm_base, int64_t nm_len, int64_t active, int64_t pois, int64_t wr, int64_t prep);
int64_t adm_sp_s_errno_status(int64_t site, int64_t err, const uint8_t *errs_base, int64_t errs_len);
int64_t adm_sp_s_comp_next(uint8_t *comp_base, int64_t comp_len, const uint8_t *rel_base, int64_t rel_len, int64_t pos);
int64_t adm_sp_s_boot_ok(const uint8_t *b_base, int64_t b_len);
int64_t adm_sp_s_intent_name(uint8_t *out_base, int64_t out_len, const uint8_t *b_base, int64_t b_len);
int64_t adm_sp_s_boot_take(uint8_t *out_base, int64_t out_len, const uint8_t *raw_base, int64_t raw_len);
int64_t adm_sp_s_fault(uint8_t *s_base, int64_t s_len, int64_t op, const uint8_t *name, uint32_t *out);
int64_t adm_sp_s_handle_state(uint8_t *h_base, int64_t h_len, int64_t op);
int64_t adm_sp_s_ed_verdict(uint8_t *cls_base, int64_t cls_len, int64_t lk, int64_t lsz, int64_t scan, int64_t unr);
int64_t adm_sp_s_man_plan(const uint8_t *rows_base, int64_t rows_len);
int64_t adm_sp_s_log_step(uint8_t *logs_base, int64_t logs_len, int64_t idx, int64_t op, int64_t flen, int64_t lsn);
int64_t adm_sp_s_log_plan(int64_t seq, int64_t pin, int64_t app, int64_t lsn, int64_t n, int64_t pois, int64_t wr);
int64_t adm_sp_s_pick(int64_t prev, int64_t i, int64_t n, int64_t state, int64_t fd, int64_t known);
int64_t adm_sp_s_ascend(uint8_t *ids_base, int64_t ids_len, int64_t stage, int64_t d, int64_t dev, int64_t ino);
int64_t adm_sp_s_vec_stat(int64_t op, int64_t kind, int64_t sz, int64_t arg);
int64_t adm_sp_s_reg_stat(int64_t site, int64_t kind, int64_t links, int64_t sz, uint64_t *out);
int64_t adm_sp_s_record(uint8_t *ed_base, int64_t ed_len, int64_t k, int64_t rs, int64_t n, int64_t ok);
int64_t adm_sp_s_read_bound(int64_t reg, int64_t sz, int64_t max, int64_t cap, uint64_t *size, uint8_t *got_base, int64_t got_len);
int64_t adm_sp_s_man_stat(uint8_t *row_base, int64_t row_len, int64_t reg, int64_t sz, int64_t links, int64_t secs, int64_t nsecs);
int64_t adm_sp_s_record_decoder(int64_t k, int64_t rs, int64_t n, int64_t slot);
int64_t adm_sp_s_io_seed(const uint8_t *h_base, int64_t h_len, uint8_t *w_base, int64_t w_len, int64_t rc);
int64_t adm_sp_s_identity_matches(const uint8_t *ed_base, int64_t ed_len, int64_t dev, int64_t ino);
int64_t adm_sp_s_open_pins(const uint8_t *h_base, int64_t h_len, uint8_t *w_base, int64_t w_len, int64_t saw);
int64_t adm_sp_s_log_route(int64_t app, int64_t plan);
int64_t adm_sp_s_marker_rec(uint8_t *rec_base, int64_t rec_len, int64_t destroy, int64_t mode, int64_t cls, int64_t budget, const uint8_t *id_base, int64_t id_len, const uint8_t *name_base, int64_t name_len);
int64_t adm_sp_s_eff_boot(const uint8_t *s_base, int64_t s_len, uint64_t *out);
int64_t adm_sp_s_fd_count(const uint8_t *h_base, int64_t h_len);
int64_t adm_sp_s_cstr_class(const uint8_t *s);
int64_t adm_sp_s_visit_intent(const uint8_t *nm_base, int64_t nm_len, uint8_t *tab_base, int64_t tab_len, uint8_t *boot_base, int64_t boot_len);
int64_t adm_sp_s_visit_use(const uint8_t *nm_base, int64_t nm_len, uint8_t *ed_base, int64_t ed_len, uint8_t *st_base, int64_t st_len);
int64_t adm_sp_s_visit_list(const uint8_t *nm_base, int64_t nm_len, uint8_t *rows_base, int64_t rows_len, uint8_t *st_base, int64_t st_len);
int64_t adm_sp_s_visit_scan(const uint8_t *nm_base, int64_t nm_len, uint8_t *eng_base, int64_t eng_len, uint8_t *st_base, int64_t st_len);

/* Core leaves with no production C caller; drivers bind them with extern-c. */
int64_t adm_s_copy_cstr(uint8_t *dst_base, int64_t dst_len, int64_t off, int64_t max_ch, const uint8_t *src_base, int64_t src_len);
int64_t adm_s_rd_span_into(const uint8_t *buf_base, int64_t buf_len, int64_t pos, int64_t tag, int64_t *out, int64_t idx);
int64_t adm_s_rd_list_cnt(const uint8_t *buf_base, int64_t buf_len, int64_t pos);
int64_t adm_s_mv_skip_one(const uint8_t *buf_base, int64_t buf_len, int64_t pos);
int64_t adm_s_parse_vec_receipt(const uint8_t *body_base, int64_t body_len, int64_t mode, int64_t *out);
int64_t adm_s_vec_heap_op(uint8_t *entries_base, int64_t entries_len, int64_t cnt, int64_t sid, int64_t mode, uint64_t *out_old);
int64_t adm_s_parse_open_select_logs(const uint8_t *body_base, int64_t body_len, int64_t pos, int64_t *out);
int64_t adm_s_log_name_eq(const uint8_t *fname_base, int64_t fname_len, int64_t seq);
int64_t adm_s_path_next_comp(const uint8_t *rel_base, int64_t rel_len, int64_t pos, int64_t *out);
int64_t adm_s_ed_fast_slot_plan(int64_t mode, const int64_t *vals, int64_t *out);
int64_t adm_s_ed_classify_state(const int64_t *vals);
int64_t adm_s_store_log_update(int64_t mode, uint8_t *logs, int64_t llen, int64_t idx, const int64_t *vals, int64_t *out);

/* ext/db_mobile/core/adm_codec_s.als; its other exports are in adm_types.h */
int64_t adm_codec_s_cpu(int64_t hw);

/* C view of the private Typed Alien-S leaves and frames of adm_jni.aln. */
#if defined(__GNUC__) || defined(__clang__)
#define ADM_JNI_LEAF __attribute__((visibility("hidden"))) int64_t
#else
#define ADM_JNI_LEAF int64_t
#endif
#if !defined(__cplusplus) && __STDC_VERSION__ >= 201112L
/* Opaque slot storage: 16 shells, 64 DBs and two counters. */
typedef uint64_t AdmJniTable[562];
_Static_assert(sizeof(AdmJniTable) == 4496u && _Alignof(AdmJniTable) == 8u, "opaque table ABI drift");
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
/* Exact offset and type; equal width is not enough. */
#define J_IS(T, C, f, off) (offsetof(T, f) == (off) && __builtin_types_compatible_p(__typeof__(((T *)0)->f), C))
#define J_OPT(C, f, off) J_IS(AdmOpenOptsV2, C, f, off)
#define J_CFG(C, f, i) J_IS(AdmSealKeyConfig, C, f, 8u * (i))
#define J_KEY(f, i) (J_CFG(const uint8_t *, f, i) && J_CFG(size_t, f##_len, (i) + 1))
_Static_assert(sizeof(AdmJniPin) == 32u && J_IS(AdmJniPin, int64_t, handle, 0) &&
    J_IS(AdmJniPin, AdmShell *, shell, 8) && J_IS(AdmJniPin, AdmDbHandle *, dbh, 8) &&
    J_IS(AdmJniPin, uint8_t *, resp, 16) && J_IS(AdmJniPin, int64_t, is_shell, 24), "Slot-op words");
_Static_assert(J_IS(AdmJniCall, AdmJniPin, pin, 0) && J_IS(AdmJniCall, int32_t[3], status, 32), "Publish ABI");
_Static_assert(sizeof(AdmOpenOptsV2) == 40u && ADM_OPEN_OPTS_V2_VERSION == 2u && J_OPT(uint32_t, struct_size, 0) &&
    J_OPT(uint32_t, abi_version, 4) && J_OPT(int32_t, require_writable, 8) && J_OPT(int32_t, mmap_override, 12) &&
    J_OPT(const uint8_t *, open_defs_mv, 16) && J_OPT(size_t, open_defs_mv_len, 24) &&
    J_OPT(int32_t, open_verify, 32) && J_OPT(int32_t, seg_format_override, 36), "Open ABI");
_Static_assert(sizeof(AdmJniSealKeys) == 160u && _Alignof(AdmJniSealKeys) == 8u && J_CFG(uint64_t, group_id, 4) &&
    J_IS(AdmJniSealKeys, uint8_t[3][32], key, 0) && J_IS(AdmJniSealKeys, AdmSealKeyConfig, cfg, 96) &&
    J_KEY(db_id, 0) && J_KEY(dek_atrest, 2) && J_KEY(dek_sync, 5) && J_CFG(uint64_t, min_generation, 7), "Seal ABI");
_Static_assert(sizeof(uintptr_t) == 8u && sizeof(size_t) == 8u && sizeof(void *) == 8u && sizeof(_Bool) == 1u &&
               ADM_BRIDGE_MAX_NAME_BYTES == 64u && ADM_ADMR_MAX_BYTES == 4194304u && ADM_SEAL_KEY_BYTES == 32u &&
               ADM_U60_MAX == UINT64_C(1152921504606846975) && ADM_SEAL_DB_ID_BYTES == 32u &&
               ADM_OK == 0 && ADM_ERR_BAD_ARG == -1 && ADM_ERR_BAD_RECORD == -2 && ADM_ERR_LOCKED == -5 &&
               ADM_ERR_CAPACITY_EXCEEDED == -11 && ADM_ERR_UNKNOWN_OUTCOME == -14 && ADM_ERR_IO == -16 &&
               ADM_ERR_WRONG_KEY == -19, "LP64/core constant ABI drift");
#undef J_IS
#undef J_OPT
#undef J_CFG
#undef J_KEY
#endif
/* Slot operations: a0 = handle (shell pointer on install), a1 = owner. */
/* Install writes the handle to io[0] and returns status. Close-end and poll: io = {lost, from, to}. */
enum {
    ADM_JNI_SH_INSTALL, ADM_JNI_CANCEL, ADM_JNI_LOSS_RECORD, ADM_JNI_DB_PUBLISH, ADM_JNI_SH_DESTROY,
    ADM_JNI_PIN_SHELL, ADM_JNI_PIN_DB, ADM_JNI_UNPIN, ADM_JNI_DB_CLOSE, ADM_JNI_DB_CLOSE_END, ADM_JNI_LOSS_POLL
};
ADM_JNI_LEAF adm_jni_s_slot_op(uint8_t *st_base, int64_t st_len, int64_t op, int64_t a0, int64_t a1, int64_t *io);
/* The same loss merge as op 2, from scalars alone, so the callback builds no address under the table lock. */
ADM_JNI_LEAF adm_jni_s_record_loss(uint8_t *st_base, int64_t st_len, int64_t h, int64_t from, int64_t to);
/* Slot that a handle names among n slots, or -1. */
ADM_JNI_LEAF adm_jni_s_handle_slot(int64_t h, int64_t n);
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
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility pop
#endif

/* Private Apple hooks, defined in adm_store_posix.c with portable non-Apple stubs. They keep
 * default visibility, which the hooks also had before they moved here. */
#ifdef __cplusplus
extern "C" {
#endif
AdmStatus adm_apple_exclude_backup(const char *path);
AdmStatus adm_apple_set_protection(const char *path);
uint64_t adm_apple_proc_available_memory(void);
bool adm_apple_read_boot_id(char *out, size_t cap);
#ifdef __cplusplus
}
#endif

#endif /* ADM_LEAF_S_H */
