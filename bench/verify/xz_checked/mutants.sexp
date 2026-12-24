(suite
  (name "xz_checked")
  (source "lib/xz_checked.aln")
  (roots-file "bench/verify/xz_checked/xz_roots.txt")
  (roots-module "XzCheckedExtracted")
  (extracted-mod "XzCheckedExtracted")
  (proof-file "bench/verify/xz_checked/XzCheckedProof.lean")
  (mutants (
    ("X01_flags_allow_neg1" "xz_flags_and_bounds_exact_universal"
      "(def xz-flags-valid? ((flags i64)) -> bool (and (>= flags 0) (<= flags 7)))"
      "(def xz-flags-valid? ((flags i64)) -> bool (and (>= flags -1) (<= flags 7)))")
    ("X02_flags_allow_8" "xz_flags_and_bounds_exact_universal"
      "(def xz-flags-valid? ((flags i64)) -> bool (and (>= flags 0) (<= flags 7)))"
      "(def xz-flags-valid? ((flags i64)) -> bool (and (>= flags 0) (<= flags 8)))")
    ("X03_bounds_allow_pos_neg1" "xz_flags_and_bounds_exact_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n)))" "(and (>= n 0) (>= pos -1) (<= pos end) (<= end n)))")
    ("X04_bounds_allow_pos_gt_end" "xz_flags_and_bounds_exact_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n)))" "(and (>= n 0) (>= pos 0) (<= pos (+ end 1)) (<= end n)))")
    ("X05_bounds_allow_end_gt_n" "xz_flags_and_bounds_exact_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n)))" "(and (>= n 0) (>= pos 0) (<= pos end) (<= end (+ n 1))))")
    ("X06_span_allow_k_gt_rem" "xz_flags_and_bounds_exact_universal"
      "(and (>= n 0) (>= pos 0) (<= pos n) (>= k 0) (<= k (- n pos))))"
      "(and (>= n 0) (>= pos 0) (<= pos n) (>= k 0) (<= k (+ 1 (- n pos)))))")
    ("X07_pad4_len_mask_1" "witness_minimal_empty_32b_stream"
      "(def- pad4-len ((x i64)) -> i64 (fxand (fx- 4 (fxand x 3)) 3))" "(def- pad4-len ((x i64)) -> i64 (fxand (fx- 4 (fxand x 1)) 3))")
    ("X08_meta_new_len_9" "xz_meta_undersized_and_reuse_hygiene_universal"
      "(def xz-meta-new () -> !i64-vec (i64-vec-make 10 -1))" "(def xz-meta-new () -> !i64-vec (i64-vec-make 9 -1))")
    ("X09_meta_new_init_0" "xz_meta_undersized_and_reuse_hygiene_universal"
      "(def xz-meta-new () -> !i64-vec (i64-vec-make 10 -1))" "(def xz-meta-new () -> !i64-vec (i64-vec-make 10 0))")
    ("X10_meta_rc_thresh_9" "xz_meta_undersized_and_reuse_hygiene_universal"
      "(def xz-meta-rc ((meta &i64-vec)) -> i64 (if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0)))"
      "(def xz-meta-rc ((meta &i64-vec)) -> i64 (if (< (i64-vec-len meta) 9) -1 (get-i64 meta 0)))")
    ("X11_meta_rc_short_ret_0" "xz_meta_undersized_and_reuse_hygiene_universal"
      "(def xz-meta-rc ((meta &i64-vec)) -> i64 (if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0)))"
      "(def xz-meta-rc ((meta &i64-vec)) -> i64 (if (< (i64-vec-len meta) 10) 0 (get-i64 meta 0)))")
    ("X12_meta_fail_stale_slot1" "xz_meta_undersized_and_reuse_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1))" "(meta-write meta err 0 -1 -1 -1 -1 -1 -1 -1 -1))")
    ("X13_meta_fail_stale_slot9" "xz_meta_undersized_and_reuse_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1))" "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 0))")
    ("X14_val_into_bad_args_err_neg2" "xz_validate_bad_args_truncation_and_header_magic_universal"
      "(< max-blocks 0) (< max-uncomp-bytes 0) (< max-dict-bytes 0))\n       (meta-fail meta -1))"
      "(< max-blocks 0) (< max-uncomp-bytes 0) (< max-dict-bytes 0))\n       (meta-fail meta -2))")
    ("X15_val_into_allow_neg_max_blocks" "xz_validate_bad_args_truncation_and_header_magic_universal"
      "(< max-blocks 0) (< max-uncomp-bytes 0) (< max-dict-bytes 0))" "(< max-blocks -1) (< max-uncomp-bytes 0) (< max-dict-bytes 0))")
    ("X16_val_into_allow_neg_max_uncomp" "xz_validate_bad_args_truncation_and_header_magic_universal"
      "(< max-blocks 0) (< max-uncomp-bytes 0) (< max-dict-bytes 0))" "(< max-blocks 0) (< max-uncomp-bytes -1) (< max-dict-bytes 0))")
    ("X17_val_into_allow_neg_max_dict" "xz_validate_bad_args_truncation_and_header_magic_universal"
      "(< max-blocks 0) (< max-uncomp-bytes 0) (< max-dict-bytes 0))" "(< max-blocks 0) (< max-uncomp-bytes 0) (< max-dict-bytes -1))")
    ("X18_val_into_trunc_31" "xz_validate_bad_args_truncation_and_header_magic_universal"
      "((< (- end pos) 32) (meta-fail meta -2))" "((< (- end pos) 31) (meta-fail meta -2))")
    ("X19_hdr_magic_b0_252" "xz_validate_bad_args_truncation_and_header_magic_universal"
      "(= (get-u8 buf pos) 253)" "(= (get-u8 buf pos) 252)")
    ("X20_hdr_magic_b1_54" "xz_validate_bad_args_truncation_and_header_magic_universal"
      "(= (get-u8 buf (+ pos 1)) 55)" "(= (get-u8 buf (+ pos 1)) 54)")
    ("X21_hdr_magic_b2_121" "xz_validate_bad_args_truncation_and_header_magic_universal"
      "(= (get-u8 buf (+ pos 2)) 122)" "(= (get-u8 buf (+ pos 2)) 121)")
    ("X22_hdr_magic_b3_87" "xz_validate_bad_args_truncation_and_header_magic_universal"
      "(= (get-u8 buf (+ pos 3)) 88)" "(= (get-u8 buf (+ pos 3)) 87)")
    ("X23_hdr_magic_b4_89" "xz_validate_bad_args_truncation_and_header_magic_universal"
      "(= (get-u8 buf (+ pos 4)) 90)" "(= (get-u8 buf (+ pos 4)) 89)")
    ("X24_hdr_magic_b5_1" "xz_validate_bad_args_truncation_and_header_magic_universal"
      "(= (get-u8 buf (+ pos 5)) 0)))" "(= (get-u8 buf (+ pos 5)) 1)))")
    ("X25_check_size_ct0_4" "xz_stream_header_flags_crc_and_require_check_universal"
      "(cond ((= check-type 0) 0) ((= check-type 1) 4)" "(cond ((= check-type 0) 4) ((= check-type 1) 4)")
    ("X26_check_size_ct1_8" "xz_stream_header_flags_crc_and_require_check_universal"
      "((= check-type 1) 4) ((= check-type 4) 8)" "((= check-type 1) 8) ((= check-type 4) 8)")
    ("X27_check_size_ct4_16" "xz_stream_header_flags_crc_and_require_check_universal"
      "((= check-type 4) 8) ((= check-type 10) 32)" "((= check-type 4) 16) ((= check-type 10) 32)")
    ("X28_check_size_ct10_16" "xz_stream_header_flags_crc_and_require_check_universal"
      "((= check-type 10) 32) (t -1)))" "((= check-type 10) 16) (t -1)))")
    ("X29_check_size_default_0" "xz_stream_header_flags_crc_and_require_check_universal"
      "((= check-type 10) 32) (t -1)))" "((= check-type 10) 32) (t 0)))")
    ("X30_hdr_allow_f0_nonzero" "xz_stream_header_flags_crc_and_require_check_universal"
      "((or (not (= f0 0)) (not (= (fxand f1 240) 0)) (< (xz-check-size f1) 0)) -3)"
      "((or nil (not (= (fxand f1 240) 0)) (< (xz-check-size f1) 0)) -3)")
    ("X31_hdr_skip_crc32" "xz_stream_header_flags_crc_and_require_check_universal"
      "((not (= (xz-crc32 buf (+ pos 6) 2) crc)) -3)" "(nil -3)")
    ("X32_hdr_skip_require_check" "xz_stream_header_flags_crc_and_require_check_universal"
      "((and (= f1 0) (not (= (fxand flags 2) 0))) -10)" "(nil -10)")
    ("X33_hdr_into_trunc_11" "xz_validate_header_into_exact_universal"
      "((< (- end pos) 12) (meta-fail meta -2))" "((< (- end pos) 11) (meta-fail meta -2))")
    ("X34_hdr_into_next_pos_11" "xz_validate_header_into_exact_universal"
      "(meta-write meta (+ pos 12) ct 0 0 0 0 0 (xz-check-size ct) 0 0)"
      "(meta-write meta (+ pos 11) ct 0 0 0 0 0 (xz-check-size ct) 0 0)")
    ("X35_hdr_into_slot7_zero" "xz_validate_header_into_exact_universal"
      "(meta-write meta (+ pos 12) ct 0 0 0 0 0 (xz-check-size ct) 0 0)" "(meta-write meta (+ pos 12) ct 0 0 0 0 0 0 0 0)")
    ("X36_hdr_into_bad_flags_err_neg2" "xz_validate_header_into_exact_universal"
      "((or (not (check-bounds (u8-vec-len buf) pos end)) (not (xz-flags-valid? flags))) (meta-fail meta -1))"
      "((or (not (check-bounds (u8-vec-len buf) pos end)) (not (xz-flags-valid? flags))) (meta-fail meta -2))")
    ("X37_footer_magic_88" "xz_footer_magic_padding_and_trailing_policy_universal"
      "((or (not (= (get-u8 buf (+ foff 10)) 89)) (not (= (get-u8 buf (+ foff 11)) 90)))"
      "((or (not (= (get-u8 buf (+ foff 10)) 88)) (not (= (get-u8 buf (+ foff 11)) 90)))")
    ("X38_footer_magic_89" "xz_footer_magic_padding_and_trailing_policy_universal"
      "((or (not (= (get-u8 buf (+ foff 10)) 89)) (not (= (get-u8 buf (+ foff 11)) 90)))"
      "((or (not (= (get-u8 buf (+ foff 10)) 89)) (not (= (get-u8 buf (+ foff 11)) 89)))")
    ("X39_footer_trunc_11" "xz_footer_magic_padding_and_trailing_policy_universal"
      "((< (- end foff) 12) (meta-fail meta -2))" "((< (- end foff) 11) (meta-fail meta -2))")
    ("X40_footer_allow_ff0_nonzero" "xz_footer_magic_padding_and_trailing_policy_universal"
      "((or (not (= (get-u8 buf (+ foff 8)) 0)) (not (= (get-u8 buf (+ foff 9)) ct))" "((or nil (not (= (get-u8 buf (+ foff 9)) ct))")
    ("X41_footer_allow_trailing_noflag" "xz_footer_magic_padding_and_trailing_policy_universal"
      "(if (and (< next-pos end) (= (fxand flags 1) 0))\n               (meta-fail meta -11)"
      "(if nil\n               (meta-fail meta -11)")
    ("X42_footer_trailing_err_neg2" "xz_footer_magic_padding_and_trailing_policy_universal"
      "(if (and (< next-pos end) (= (fxand flags 1) 0))\n               (meta-fail meta -11)"
      "(if (and (< next-pos end) (= (fxand flags 1) 0))\n               (meta-fail meta -2)")
    ("X43_lzma2_ctrl_allow_bad_props" "xz_footer_flags_crc_and_backward_size_bounds_universal"
      "(cond ((< r 9) (<= r 4)) ((< r 18) (<= r 12))" "(cond ((< r 9) (<= r 5)) ((< r 18) (<= r 12))")
    ("X44_lzma2_allow_ctrl_5" "xz_footer_flags_crc_and_backward_size_bounds_universal"
      "((or (= ctrl 1) (= ctrl 2))" "((or (= ctrl 1) (= ctrl 2) (= ctrl 5))")
    ("X45_lzma2_skip_uncomp_cap" "xz_footer_flags_crc_and_backward_size_bounds_universal"
      "(if (> u-len rem-u)\n               (meta-fail meta -6)" "(if (> u-len (+ rem-u 1))\n               (meta-fail meta -6)")
    ("X46_lzma2_eof_err_neg8" "xz_footer_flags_crc_and_backward_size_bounds_universal"
      "((>= cur end) (meta-fail meta -9))" "((>= cur end) (meta-fail meta -8))")
    ("X47_lockstep_skip_unp_match" "xz_footer_flags_crc_and_backward_size_bounds_universal"
      "(if (or (not (= unp exp-unp)) (not (= unc uncomp-len)))\n            (meta-fail m1 -9)"
      "(if (or nil (not (= unc uncomp-len)))\n            (meta-fail m1 -9)")
    ("X48_lockstep_skip_unc_match" "xz_footer_flags_crc_and_backward_size_bounds_universal"
      "(if (or (not (= unp exp-unp)) (not (= unc uncomp-len)))\n            (meta-fail m1 -9)"
      "(if (or (not (= unp exp-unp)) nil)\n            (meta-fail m1 -9)")
    ("X49_vli_next_allow_nonminimal" "xz_vli_bounds_overflow_and_nonminimal_universal"
      "((< b 128) (if (and (= b 0) (> step 0)) -1 (+ p 1)))" "((< b 128) (+ p 1))")
    ("X50_vli_next_allow_9th_gt15" "xz_vli_bounds_overflow_and_nonminimal_universal"
      "((= step 8) (if (or (>= b 128) (= b 0) (> b 15)) -1 (+ p 1)))" "((= step 8) (if (or (>= b 128) (= b 0) (> b 31)) -1 (+ p 1)))")
    ("X51_vli_next_allow_9th_zero" "xz_vli_bounds_overflow_and_nonminimal_universal"
      "((= step 8) (if (or (>= b 128) (= b 0) (> b 15)) -1 (+ p 1)))" "((= step 8) (if (or (>= b 128) nil (> b 15)) -1 (+ p 1)))")
    ("X52_vli_next_allow_p_eq_end" "xz_vli_bounds_overflow_and_nonminimal_universal"
      "((or (< p 0) (>= p end) (> step 8)) -1)\n      (t\n       (let ((b (get-u8 buf p)))\n         (cond\n           ((= step 8) (if (or (>= b 128) (= b 0) (> b 15)) -1 (+ p 1)))"
      "((or (< p 0) (> p end) (> step 8)) -1)\n      (t\n       (let ((b (get-u8 buf p)))\n         (cond\n           ((= step 8) (if (or (>= b 128) (= b 0) (> b 15)) -1 (+ p 1)))")
    ("X53_vli_val_add_1" "xz_vli_bounds_overflow_and_nonminimal_universal"
      "((< b 128) (if (and (= b 0) (> step 0)) -1 (fxor acc (fxshl b shift))))"
      "((< b 128) (if (and (= b 0) (> step 0)) -1 (+ 1 (fxor acc (fxshl b shift)))))")
    ("X54_idx_cnt_vli_err_neg4" "xz_index_padding_length_and_crc32_universal"
      "(if (< c-next 0)\n          (meta-fail meta -5)" "(if (< c-next 0)\n          (meta-fail meta -4)")
    ("X55_idx_allow_cnt_gt_max" "xz_index_padding_length_and_crc32_universal"
      "((> cnt max-blocks) (meta-fail meta -6))" "((> cnt (+ max-blocks 1)) (meta-fail meta -6))")
    ("X56_idx_skip_blocks_seen_eq" "xz_index_padding_length_and_crc32_universal"
      "((not (= cnt blocks-seen)) (meta-fail meta -9))" "(nil (meta-fail meta -9))")
    ("X57_idx_skip_pad_zeros" "xz_index_padding_length_and_crc32_universal"
      "(if (or (> foff end) (not (zeros-ok? buf rec-end crc-pos))" "(if (or (> foff end) nil")
    ("X58_idx_skip_crc32" "xz_index_padding_length_and_crc32_universal"
      "(not (= (xz-crc32 buf idx-off (- crc-pos idx-off)) (get-le32 buf crc-pos))))" "nil)")
    ("X59_idx_rec_allow_sum_lt_avail" "xz_index_records_bomb_caps_and_overflow_safety_universal"
      "(if (not (= sum-pad avail))\n        (meta-fail meta -6)" "(if (> sum-pad avail)\n        (meta-fail meta -6)")
    ("X60_idx_rec_n1_err_neg6" "xz_index_records_bomb_caps_and_overflow_safety_universal"
      "(if (< n1 0)\n          (meta-fail meta -5)" "(if (< n1 0)\n          (meta-fail meta -6)")
    ("X61_idx_rec_n2_err_neg6" "xz_index_records_bomb_caps_and_overflow_safety_universal"
      "(if (< n2 0)\n              (meta-fail meta -5)" "(if (< n2 0)\n              (meta-fail meta -6)")
    ("X62_idx_rec_allow_unp_4" "xz_index_records_bomb_caps_and_overflow_safety_universal"
      "(if (or (< unp 5) (> unp avail))" "(if (or (< unp 4) (> unp avail))")
    ("X63_idx_rec_allow_pad_overrun" "xz_index_records_bomb_caps_and_overflow_safety_universal"
      "(if (or (> pad-sz (- avail sum-pad)) (> unc (- max-u tot-u)))"
      "(if (or (> pad-sz (+ 4 (- avail sum-pad))) (> unc (- max-u tot-u)))")
    ("X64_idx_rec_allow_unc_gt_max" "xz_index_records_bomb_caps_and_overflow_safety_universal"
      "(if (or (> pad-sz (- avail sum-pad)) (> unc (- max-u tot-u)))"
      "(if (or (> pad-sz (- avail sum-pad)) (> unc (+ 1 (- max-u tot-u))))")
    ("X65_blk_max_blocks_err_neg7" "xz_block_header_size_flags_crc32_and_pad_universal"
      "((>= blocks-seen max-blocks) (meta-fail meta -6))" "((>= blocks-seen max-blocks) (meta-fail meta -7))")
    ("X66_blk_allow_hsz_gt_rem" "xz_block_header_size_flags_crc32_and_pad_universal"
      "(if (or (= b0 0) (> hsz (- end bcur))" "(if (or (= b0 0) (> hsz (+ (- end bcur) 4))")
    ("X67_blk_skip_hdr_crc32" "xz_block_header_size_flags_crc32_and_pad_universal"
      "(not (= (xz-crc32 buf bcur (- hsz 4)) (get-le32 buf hcrc))))" "nil)")
    ("X68_blk_allow_reserved_flags" "xz_block_header_size_flags_crc32_and_pad_universal"
      "(if (not (= (fxand bf 60) 0))\n            (meta-fail meta -7)" "(if (not (= (fxand bf 56) 0))\n            (meta-fail meta -7)")
    ("X69_dict_allow_prop_41" "xz_dict_size_exact_and_bounds_universal"
      "((or (< prop 0) (> prop 40)) -1)" "((or (< prop 0) (> prop 41)) -1)")
    ("X70_dict_allow_prop_neg1" "xz_dict_size_exact_and_bounds_universal"
      "((or (< prop 0) (> prop 40)) -1)" "((or (< prop -1) (> prop 40)) -1)")
    ("X71_dict_prop40_sub1" "xz_dict_size_exact_and_bounds_universal" "((= prop 40) 4294967295)" "((= prop 40) 4294967294)")
    ("X72_dict_base_shift_10" "xz_dict_size_exact_and_bounds_universal"
      "(t (fxshl (fx+ 2 (fxand prop 1)) (fx+ 11 (fxshr prop 1))))))" "(t (fxshl (fx+ 2 (fxand prop 1)) (fx+ 10 (fxshr prop 1))))))")
    ("X73_prefilter_skip_forbid_bcj" "xz_filter_chain_lzma2_dict_bomb_and_forbid_bcj_universal"
      "((not (= (fxand flags 4) 0)) -8)" "(nil -8)")
    ("X74_prefilter_delta_allow_plen2" "xz_filter_chain_lzma2_dict_bomb_and_forbid_bcj_universal"
      "((and (= fid 3) (= plen 1)) (+ (* (+ pn 1) 4) 1))" "((and (= fid 3) (<= plen 2)) (+ (* (+ pn 1) 4) 1))")
    ("X75_prefilter_bcj_allow_fid10" "xz_filter_chain_lzma2_dict_bomb_and_forbid_bcj_universal"
      "((and (>= fid 4) (<= fid 9))" "((and (>= fid 4) (<= fid 10))")
    ("X76_bcj_arm_skip_align4" "xz_filter_chain_lzma2_dict_bomb_and_forbid_bcj_universal"
      "((or (= fid 5) (= fid 7) (= fid 9)) (= (fxand off 3) 0))" "((or (= fid 5) (= fid 7) (= fid 9)) (= (fxand off 1) 0))")
    ("X77_lzma2_allow_fid_34" "xz_filter_chain_lzma2_dict_bomb_and_forbid_bcj_universal"
      "(if (or (not (= fid 33)) (not (= plen 1)) (> 1 (- hdr-crc pn)))"
      "(if (or (and (not (= fid 33)) (not (= fid 34))) (not (= plen 1)) (> 1 (- hdr-crc pn)))")
    ("X78_lzma2_allow_plen_0" "xz_filter_chain_lzma2_dict_bomb_and_forbid_bcj_universal"
      "(if (or (not (= fid 33)) (not (= plen 1)) (> 1 (- hdr-crc pn)))" "(if (or (not (= fid 33)) (> plen 1) (> 1 (- hdr-crc pn)))")
    ("X79_lzma2_allow_bad_dict_prop" "xz_filter_chain_lzma2_dict_bomb_and_forbid_bcj_universal"
      "(if (or (< dsz 0) (> dsz max-dict))" "(if (> dsz max-dict)")
    ("X80_lzma2_allow_dict_bomb" "xz_filter_chain_lzma2_dict_bomb_and_forbid_bcj_universal"
      "(if (or (< dsz 0) (> dsz max-dict))" "(if (or (< dsz 0) (> dsz (+ max-dict 1)))")
    ("X81_blk_allow_tail_overrun" "xz_block_index_desync_and_block_pad_universal"
      "(> tail-sz (- end dend))" "(> tail-sz (+ (- end dend) 4))")
    ("X82_blk_skip_bpad_zeros" "xz_block_index_desync_and_block_pad_universal" "(not (zeros-ok? buf dend (+ dend bpad))))" "nil)")
    ("X83_blk_desync_err_neg7" "xz_block_index_desync_and_block_pad_universal"
      "(not (zeros-ok? buf dend (+ dend bpad))))\n                                 (meta-fail m2 -9)"
      "(not (zeros-ok? buf dend (+ dend bpad))))\n                                 (meta-fail m2 -7)")
    ("X84_crc32_oob_ret_0" "xz_crc32_step_and_range_universal"
      "(if (not (check-span (u8-vec-len buf) pos clen)) -1" "(if (not (check-span (u8-vec-len buf) pos clen)) 0")
    ("X85_crc32_step_overflow_u32" "xz_crc32_step_and_range_universal"
      "(fxxor (fxshr c 8) (fxxor t0 t1))))" "(fx+ 4294967296 (fxxor (fxshr c 8) (fxxor t0 t1)))))")
    ("X86_val_into_bad_args_skip_clear" "xz_validate_into_error_hygiene_universal"
      "(< max-blocks 0) (< max-uncomp-bytes 0) (< max-dict-bytes 0))\n       (meta-fail meta -1))"
      "(< max-blocks 0) (< max-uncomp-bytes 0) (< max-dict-bytes 0))\n       (put-i64 meta 0 -1))")
    ("X87_val_into_trunc_skip_clear" "xz_validate_into_error_hygiene_universal"
      "((< (- end pos) 32) (meta-fail meta -2))" "((< (- end pos) 32) (put-i64 meta 0 -2))")
    ("X88_xz_valid_p_allow_neg1" "xz_valid_iff_rc_pos_universal"
      "(> (xz-validate buf pos end flags max-blocks max-uncomp-bytes max-dict-bytes) 0))"
      "(> (xz-validate buf pos end flags max-blocks max-uncomp-bytes max-dict-bytes) -2))")
    ("X89_enc_size_allow_neg1" "xz_encode_raw_size_and_check_universal"
      "(if (or (< src-len 0) (> src-len 1073741824))" "(if (or (< src-len -1) (> src-len 1073741824))")
    ("X90_enc_size_allow_gt_1gib" "xz_encode_raw_size_and_check_universal"
      "(if (or (< src-len 0) (> src-len 1073741824))" "(if (or (< src-len 0) (> src-len 1073741825))")
    ("X91_enc_size_base_39" "xz_encode_raw_size_and_check_universal"
      "(+ (+ (+ 40 lzma-len) bpad) idx-len))))" "(+ (+ (+ 39 lzma-len) bpad) idx-len))))")
    ("X92_enc_check_allow_neg_wp" "xz_encode_raw_size_and_check_universal"
      "((or (< sz 0) (< dst-len 0) (< wp 0) (> wp dst-len)) -1)" "((or (< sz 0) (< dst-len 0) (< wp -1) (> wp dst-len)) -1)")
    ("X93_enc_check_short_dst_err_neg1" "xz_encode_raw_size_and_check_universal"
      "((< (- dst-len wp) sz) -12)" "((< (- dst-len wp) sz) -1)")
    ("X94_enc_into_touch_dst_on_err" "xz_encode_raw_into_error_leaves_dst_untouched_universal"
      "(if (or (not (check-span (u8-vec-len src) src-off src-len))\n            (< (xz-encode-raw-check src-len (u8-vec-len dst) wp) 0))\n      dst"
      "(if (or (not (check-span (u8-vec-len src) src-off src-len))\n            (< (xz-encode-raw-check src-len (u8-vec-len dst) wp) 0))\n      (put-u8 dst 0 0)")
    ("X95_crc32_basis_m0_corrupt" "witness_crc32_123456789_vector"
      "(m0 (fxand (fx- 0 (fxand x 1)) 1996959894))" "(m0 (fxand (fx- 0 (fxand x 1)) 1996959895))")
    ("X96_crc32_basis_m7_corrupt" "witness_crc32_123456789_vector"
      "(m7 (fxand (fx- 0 (fxshr x 7)) 3988292384))" "(m7 (fxand (fx- 0 (fxshr x 7)) 3988292385))")
    ("X97_scan_stream_pad_step_3" "witness_stream_with_4b_zero_padding"
      "((zeros-range? buf k (+ k 4) 4) (scan-stream-pad buf (+ k 4) end (- rem 1)))"
      "((zeros-range? buf k (+ k 4) 4) (scan-stream-pad buf (+ k 3) end (- rem 1)))")
    ("X98_scan_stream_pad_lt5" "witness_stream_with_4b_zero_padding" "((< (- end k) 4) k)" "((< (- end k) 5) k)")
    ("X99_enc_check_ret_sz_plus1" "witness_encode_raw_roundtrip"
      "((< (- dst-len wp) sz) -12)\n        (t sz))))" "((< (- dst-len wp) sz) -12)\n        (t (+ sz 1)))))")
    ("X100_lzma2_final_max_dict_plus1" "witness_encode_raw_roundtrip"
      "(let ((nd (if (> dsz max-d) dsz max-d)))" "(let ((nd (if (> dsz max-d) (+ dsz 1) max-d)))")
    ("X101_lzma2_skip_rc_init_byte" "xz_footer_flags_crc_and_backward_size_bounds_universal"
      "(not (= (get-u8 buf (+ cur hdr)) 0))" "nil")
    ("X102_lzma2_rc_init_byte_off5" "xz_footer_flags_crc_and_backward_size_bounds_universal"
      "(not (= (get-u8 buf (+ cur hdr)) 0))" "(not (= (get-u8 buf (+ cur 5)) 0))")
    ("X103_lzma2_state_reset_after_ctrl2" "xz_footer_flags_crc_and_backward_size_bounds_universal"
      "(if (= ctrl 1) 2 (fxand st 2)))\n        ((>= ctrl 192) 0)\n        ((not (= (fxand st 2) 0)) -1)"
      "(if (= ctrl 1) 2 (fxor (fxand st 2) 4)))\n        ((>= ctrl 192) 0)\n        ((and (>= ctrl 160) (= (fxand st 2) 0)) 0)\n        ((not (= (fxand st 6) 0)) -1)")
    ("X104_lzma2_ctrl2_sets_props_pending" "xz_footer_flags_crc_and_backward_size_bounds_universal"
      "(if (= ctrl 1) 2 (fxand st 2))" "(if (= ctrl 1) 2 2)")
    ("X105_lzma2_block_start_st0" "xz_footer_flags_crc_and_backward_size_bounds_universal"
      "(scan-lzma2-chunks buf dstart end 3 0 rem-u" "(scan-lzma2-chunks buf dstart end 0 0 rem-u")
    ("X106_lzma2_block_start_st2" "xz_footer_flags_crc_and_backward_size_bounds_universal"
      "(scan-lzma2-chunks buf dstart end 3 0 rem-u" "(scan-lzma2-chunks buf dstart end 2 0 rem-u")
    ("X107_lzma2_block_start_acc1" "xz_footer_flags_crc_and_backward_size_bounds_universal"
      "(scan-lzma2-chunks buf dstart end 3 0 rem-u" "(scan-lzma2-chunks buf dstart end 3 1 rem-u")
    ("X108_lzma2_block_end_minus1" "xz_footer_flags_crc_and_backward_size_bounds_universal"
      "(scan-lzma2-chunks buf dstart end 3 0 rem-u" "(scan-lzma2-chunks buf dstart (- end 1) 3 0 rem-u")
    ("X109_lzma2_block_fuel_cap16" "xz_footer_flags_crc_and_backward_size_bounds_universal"
      "(if (< (- end dstart) 0) 0 (- end dstart))" "(if (< (- end dstart) 0) 0 (if (> (- end dstart) 16) 16 (- end dstart)))"))))
