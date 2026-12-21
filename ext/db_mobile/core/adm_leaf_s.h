/*
 * Private internal prototypes for Typed Alien-S zero-GC native leaves
 * (`lib/db_mobile/adm_core_leaf_s.aln`, compiled via `--alien-s --out-obj`).
 * NOT exposed in public iOS/SwiftPM module headers (`adm_types.h`/`adm_store.h`/`adm_core.h`).
 * Verified 1:1 against `--emit-header` under strict C11 in `tests/db_mobile/c_core_test.aln`.
 */
#ifndef ADM_LEAF_S_H
#define ADM_LEAF_S_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

int64_t adm_s_cstr_eq(const uint8_t *buf_base, int64_t buf_len, int64_t off, int64_t cap, const uint8_t *s_base, int64_t s_len);
int64_t adm_s_copy_cstr(uint8_t *dst_base, int64_t dst_len, int64_t off, int64_t max_ch, const uint8_t *src_base, int64_t src_len);
int64_t adm_s_vec_names_eq_ci(const uint8_t *a_base, int64_t a_len, const uint8_t *b_base, int64_t b_len);
int64_t adm_s_check_io_span(int64_t off, int64_t n);
int64_t adm_s_rotate_err_is_fatal(int64_t st);
int64_t adm_s_mmap_seg_max_bytes(int64_t seg_kind);
int64_t adm_s_admq_write_hdr(uint8_t *dst_base, int64_t dst_len, int64_t total, int64_t op);
int64_t adm_s_rd_span_into(const uint8_t *buf_base, int64_t buf_len, int64_t pos, int64_t tag, int64_t *out, int64_t idx);
int64_t adm_s_rd_i64_into(const uint8_t *buf_base, int64_t buf_len, int64_t pos, int64_t *out, int64_t idx);
int64_t adm_s_rd_bool_into(const uint8_t *buf_base, int64_t buf_len, int64_t pos, int64_t *out, int64_t idx);
int64_t adm_s_rd_list_cnt(const uint8_t *buf_base, int64_t buf_len, int64_t pos);
int64_t adm_s_mv_skip_one(const uint8_t *buf_base, int64_t buf_len, int64_t pos);
int64_t adm_s_parse_create_resp(const uint8_t *body_base, int64_t body_len, int64_t *out);
int64_t adm_s_parse_open_select_hdr(const uint8_t *body_base, int64_t body_len, int64_t *out);
int64_t adm_s_parse_open_select_seg(const uint8_t *body_base, int64_t body_len, int64_t pos, int64_t *out);
int64_t adm_s_parse_open_end_resp(const uint8_t *body_base, int64_t body_len, int64_t *out);
int64_t adm_s_parse_rotate_resp(const uint8_t *body_base, int64_t body_len, int64_t *out);
int64_t adm_s_parse_write_resp(const uint8_t *body_base, int64_t body_len, int64_t *out);
int64_t adm_s_parse_ckpt_resp(const uint8_t *body_base, int64_t body_len, int64_t *out);
int64_t adm_s_parse_sync_resp(const uint8_t *body_base, int64_t body_len, int64_t mode, int64_t *out);
int64_t adm_s_parse_vec_receipt(const uint8_t *body_base, int64_t body_len, int64_t mode, int64_t *out);
int64_t adm_s_suspect_log_hdr_ok(const uint8_t *buf_base, int64_t buf_len, int64_t calc_hdr_crc);
int64_t adm_s_suspect_log_next_cand(const uint8_t *buf_base, int64_t buf_len, int64_t start_off, int64_t *out);
int64_t adm_s_extract_admn_log_seqs(const uint8_t *mb_base, int64_t mb_len, uint64_t *out_seqs);
int64_t adm_s_validate_adms_hdr(const uint8_t *hdr_base, int64_t hdr_len, int64_t exp_kind, int64_t exp_fmt, int64_t exp_len, uint64_t *out_pay);
int64_t adm_s_validate_adms_v2_footer(const uint8_t *footer_base, int64_t footer_len, int64_t nb);
int64_t adm_s_adme_log_hdr_valid(const uint8_t *hdr_base, int64_t hdr_len, int64_t calc_crc);
int64_t adm_s_admn_fast_pair_decide(const uint8_t *g_hdr_base, int64_t g_hdr_len, const uint8_t *o_hdr_base, int64_t o_hdr_len, int64_t has_other);
int64_t adm_s_adrs_prefetch_targets(const uint8_t *hbuf_base, int64_t hbuf_len, int64_t file_sz, uint64_t *out_blocks);
int64_t adm_s_fnv1a(const uint8_t *buf_base, int64_t buf_len, int64_t off, int64_t cap, int64_t stop_nul);
int64_t adm_s_cstr64_ht_reindex(const uint8_t *items_base, int64_t items_len, int64_t cnt, int64_t stride, uint32_t *ht, int64_t ht_cap);
int64_t adm_s_cstr64_ht_probe(const uint8_t *items_base, int64_t items_len, const uint32_t *ht, const uint8_t *name_base, int64_t name_len, int64_t cfg);
int64_t adm_s_quar_mark(uint8_t *tab_base, int64_t tab_len, const uint8_t *enc_name_base, int64_t enc_name_len, const uint8_t *ed_id_base, int64_t ed_id_len);
int64_t adm_s_quar_has(const uint8_t *tab_base, int64_t tab_len, const uint8_t *enc_name_base, int64_t enc_name_len, const uint8_t *ed_id_base, int64_t ed_id_len);
int64_t adm_s_inproc_lock_op(uint8_t *locks_base, int64_t locks_len, const uint8_t *enc_name_base, int64_t enc_name_len, int64_t mode);
int64_t adm_s_early_flush_op(uint8_t *tab_base, int64_t tab_len, const uint8_t *fname_base, int64_t fname_len, int64_t new_seq, int64_t mode);
int64_t adm_s_log_ledger_op(uint8_t *logs_base, int64_t logs_len, int64_t log_seq, int64_t active_seq, int64_t init_off, int64_t mode);
int64_t adm_s_destroy_compute_ed_req(int64_t flags, int64_t mc, int64_t s0_gen, int64_t s1_gen, int64_t strongest_cls);
int64_t adm_s_vec_heap_op(uint8_t *entries_base, int64_t entries_len, int64_t cnt, int64_t sid, int64_t mode, uint64_t *out_old);
int64_t adm_s_mapped_find_name(const uint8_t *segs_base, int64_t segs_len, int64_t cnt, const uint8_t *name_base, int64_t name_len);
int64_t adm_s_mapped_find_sid(const uint8_t *segs_base, int64_t segs_len, int64_t cnt, int64_t sid, int64_t any_vec);
int64_t adm_s_vec_bind_check(const uint8_t *exp_imp_base, int64_t exp_imp_len, const uint8_t *meta_base, int64_t meta_len);

#ifdef __cplusplus
}
#endif

#endif /* ADM_LEAF_S_H */
