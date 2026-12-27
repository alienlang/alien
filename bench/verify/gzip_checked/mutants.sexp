(suite
  (name "gzip_checked")
  (source "lib/checked_mods/gzip_checked.aln")
  (roots-file "bench/verify/gzip_checked/gzip_roots.txt")
  (roots-module "GzipCheckedExtracted")
  (extracted-mod "GzipCheckedExtracted")
  (extract-args ("--import-prelude" "--typed"))
  (proof-file "bench/verify/gzip_checked/GzipCheckedProof.lean")
  (mutants (
    ("G01_flags_allow_neg1" "gzip_flags_bounds_and_word_ranges_universal"
      "(and (>= flags 0) (<= flags 31))" "(and (>= flags -1) (<= flags 31))")
    ("G02_flags_allow_32" "gzip_flags_bounds_and_word_ranges_universal"
      "(and (>= flags 0) (<= flags 31))" "(and (>= flags 0) (<= flags 32))")
    ("G03_check_bounds_pos_neg1" "gzip_flags_bounds_and_word_ranges_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos -1) (<= pos end) (<= end n))")
    ("G04_check_bounds_end_over_n" "gzip_flags_bounds_and_word_ranges_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos 0) (<= pos end) (<= end (+ n 1)))")
    ("G05_check_span_pos_neg1" "gzip_flags_bounds_and_word_ranges_universal"
      "(and (>= n 0) (>= pos 0) (<= pos n) (>= k 0) (<= k (- n pos)))" "(and (>= n 0) (>= pos -1) (<= pos n) (>= k 0) (<= k (- n pos)))")
    ("G06_check_span_k_over" "gzip_flags_bounds_and_word_ranges_universal"
      "(and (>= n 0) (>= pos 0) (<= pos n) (>= k 0) (<= k (- n pos)))"
      "(and (>= n 0) (>= pos 0) (<= pos n) (>= k 0) (<= k (+ (- n pos) 1)))")
    ("G07_meta_new_len_9" "gzip_meta_undersized_and_reuse_hygiene_universal" "(i64-vec-make 10 -1)" "(i64-vec-make 9 -1)")
    ("G08_meta_new_init_0" "gzip_meta_undersized_and_reuse_hygiene_universal" "(i64-vec-make 10 -1)" "(i64-vec-make 10 0)")
    ("G09_meta_rc_short_ret_0" "gzip_meta_undersized_and_reuse_hygiene_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 10) 0 (get-i64 meta 0))")
    ("G10_meta_rc_short_thresh_9" "gzip_meta_undersized_and_reuse_hygiene_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 9) -1 (get-i64 meta 0))")
    ("G11_meta_fail_stale_slot1" "gzip_meta_undersized_and_reuse_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err 0 -1 -1 -1 -1 -1 -1 -1 -1)")
    ("G12_meta_fail_stale_slot9" "gzip_meta_undersized_and_reuse_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 0)")
    ("G13_hdr_max_extra_neg1" "gzip_header_and_single_invalid_args_and_magic_universal"
      "(< max-extra 0) (< max-str 0))\n       (meta-fail meta -1))" "(< max-extra -1) (< max-str 0))\n       (meta-fail meta -1))")
    ("G14_hdr_max_str_neg1" "gzip_header_and_single_invalid_args_and_magic_universal"
      "(< max-extra 0) (< max-str 0))\n       (meta-fail meta -1))" "(< max-extra 0) (< max-str -1))\n       (meta-fail meta -1))")
    ("G15_hdr_trunc_lt_9" "gzip_header_and_single_invalid_args_and_magic_universal"
      "((< (- end pos) 10) (meta-fail meta -2))" "((< (- end pos) 9) (meta-fail meta -2))")
    ("G16_single_max_isize_neg1" "gzip_header_and_single_invalid_args_and_magic_universal"
      "(< max-extra 0) (< max-str 0) (< max-isize 0) (< max-ratio 0))" "(< max-extra 0) (< max-str 0) (< max-isize -1) (< max-ratio 0))")
    ("G17_single_max_ratio_neg1" "gzip_header_and_single_invalid_args_and_magic_universal"
      "(< max-extra 0) (< max-str 0) (< max-isize 0) (< max-ratio 0))" "(< max-extra 0) (< max-str 0) (< max-isize 0) (< max-ratio -1))")
    ("G18_single_trunc_lt_17" "gzip_header_and_single_invalid_args_and_magic_universal"
      "((< (- end pos) 18) (meta-fail meta -2))" "((< (- end pos) 17) (meta-fail meta -2))")
    ("G19_magic_id1_corrupt" "gzip_header_and_single_invalid_args_and_magic_universal"
      "((or (not (= id1 31)) (not (= id2 139))) (meta-fail meta -2))" "((or (not (= id1 30)) (not (= id2 139))) (meta-fail meta -2))")
    ("G20_magic_id2_corrupt" "gzip_header_and_single_invalid_args_and_magic_universal"
      "((or (not (= id1 31)) (not (= id2 139))) (meta-fail meta -2))" "((or (not (= id1 31)) (not (= id2 138))) (meta-fail meta -2))")
    ("G21_cm_allow_9" "gzip_cm_reserved_flg_and_strict_xfl_universal"
      "((not (= cm 8)) (meta-fail meta -3))" "((not (or (= cm 8) (= cm 9))) (meta-fail meta -3))")
    ("G22_cm_err_neg2" "gzip_cm_reserved_flg_and_strict_xfl_universal"
      "((not (= cm 8)) (meta-fail meta -3))" "((not (= cm 8)) (meta-fail meta -2))")
    ("G23_flg_reserved_mask_192" "gzip_cm_reserved_flg_and_strict_xfl_universal"
      "((not (= (fxand flg 224) 0)) (meta-fail meta -4))" "((not (= (fxand flg 192) 0)) (meta-fail meta -4))")
    ("G24_flg_reserved_err_neg3" "gzip_cm_reserved_flg_and_strict_xfl_universal"
      "((not (= (fxand flg 224) 0)) (meta-fail meta -4))" "((not (= (fxand flg 224) 0)) (meta-fail meta -3))")
    ("G25_strict_xfl_allow_1" "gzip_cm_reserved_flg_and_strict_xfl_universal"
      "(not (or (= xfl 0) (= xfl 2) (= xfl 4)))" "(not (or (= xfl 0) (= xfl 1) (= xfl 2) (= xfl 4)))")
    ("G26_strict_xfl_ignore_flag2" "gzip_cm_reserved_flg_and_strict_xfl_universal"
      "((and (flag-set? flags 2) (not (or (= xfl 0) (= xfl 2) (= xfl 4)))) (meta-fail meta -4))"
      "((and nil (not (or (= xfl 0) (= xfl 2) (= xfl 4)))) (meta-fail meta -4))")
    ("G27_fextra_skip_shift" "gzip_fextra_xlen_cap_and_subfield_tlv_universal"
      "((= (fxand flg 4) 0) p)" "((= (fxand flg 4) 0) (+ p 1))")
    ("G28_fextra_trunc_xlen_err_neg6" "gzip_fextra_xlen_cap_and_subfield_tlv_universal"
      "((< (- end p) 2) -5)" "((< (- end p) 2) -6)")
    ("G29_fextra_xlen_cap_off_by_one" "gzip_fextra_xlen_cap_and_subfield_tlv_universal"
      "((> xlen max-extra) -5)" "((> xlen (+ max-extra 1)) -5)")
    ("G30_fextra_xlen_over_body_err_neg4" "gzip_fextra_xlen_cap_and_subfield_tlv_universal"
      "((> xlen (- end body)) -5)" "((> xlen (- end body)) -4)")
    ("G31_fextra_subfields_err_neg6" "gzip_fextra_xlen_cap_and_subfield_tlv_universal"
      "((< (- extra-end cur) 4) -5)" "((< (- extra-end cur) 4) -6)")
    ("G32_fextra_subfields_slen_err_neg6" "gzip_fextra_xlen_cap_and_subfield_tlv_universal"
      "(if (> slen (- (- extra-end cur) 4))\n           -5" "(if (> slen (- (- extra-end cur) 4))\n           -6")
    ("G33_fname_skip_shift" "gzip_fname_control_nul_cap_and_traversal_universal"
      "((= (fxand flg 8) 0) p)" "((= (fxand flg 8) 0) (+ p 1))")
    ("G34_fname_empty_err_neg7" "gzip_fname_control_nul_cap_and_traversal_universal" "((>= p end) -6)" "((>= p end) -7)")
    ("G35_fname_max_str_off_by_one" "gzip_fname_control_nul_cap_and_traversal_universal"
      "((>= flen max-str) -6)" "((> flen max-str) -6)")
    ("G36_fname_allow_ctrl_31" "gzip_fname_control_nul_cap_and_traversal_universal"
      "((or (< b 32) (= b 127)) -6)" "((or (< b 31) (= b 127)) -6)")
    ("G37_fname_allow_del_127" "gzip_fname_control_nul_cap_and_traversal_universal"
      "((or (< b 32) (= b 127)) -6)" "((or (< b 32) (= b 128)) -6)")
    ("G38_fname_safe_allow_slash" "gzip_fname_control_nul_cap_and_traversal_universal"
      "(or (= b 47) (= b 92) (= b 58)" "(or (= b 92) (= b 58)")
    ("G39_fname_safe_allow_dotdot" "gzip_fname_control_nul_cap_and_traversal_universal" "(and (= b 46) (= prev 46))" "nil")
    ("G40_fcomment_skip_shift" "gzip_fcomment_missing_nul_and_cap_universal"
      "((= (fxand flg 16) 0) p)" "((= (fxand flg 16) 0) (+ p 1))")
    ("G41_fcomment_empty_err_neg6" "gzip_fcomment_missing_nul_and_cap_universal" "((>= p end) -7)" "((>= p end) -6)")
    ("G42_fcomment_missing_nul_err_neg6" "gzip_fcomment_missing_nul_and_cap_universal" "((>= cur end) -7)" "((>= cur end) -6)")
    ("G43_fcomment_max_str_off_by_one" "gzip_fcomment_missing_nul_and_cap_universal"
      "((>= clen max-str) -7)" "((> clen max-str) -7)")
    ("G44_fhcrc_skip_shift" "gzip_fhcrc_trunc_mismatch_and_crc32_step_universal"
      "((= (fxand flg 2) 0) p)" "((= (fxand flg 2) 0) (+ p 1))")
    ("G45_fhcrc_trunc_err_neg7" "gzip_fhcrc_trunc_mismatch_and_crc32_step_universal" "((< (- end p) 2) -8)" "((< (- end p) 2) -7)")
    ("G46_fhcrc_mismatch_err_neg7" "gzip_fhcrc_trunc_mismatch_and_crc32_step_universal"
      "(if (= want got) (+ p 2) -8)" "(if (= want got) (+ p 2) -7)")
    ("G47_fhcrc_mask_32767" "gzip_fhcrc_trunc_mismatch_and_crc32_step_universal"
      "(want (fxand (gzip-crc32 buf pos (- p pos)) 65535))" "(want (fxand (gzip-crc32 buf pos (- p pos)) 32767))")
    ("G48_crc32_oob_ret_0" "gzip_fhcrc_trunc_mismatch_and_crc32_step_universal"
      "(def gzip-crc32 ((buf &u8-vec) (pos i64) (clen i64)) -> i64\n    (if (not (check-span (u8-vec-len buf) pos clen))\n      -1"
      "(def gzip-crc32 ((buf &u8-vec) (pos i64) (clen i64)) -> i64\n    (if (not (check-span (u8-vec-len buf) pos clen))\n      0")
    ("G49_deflate_avail_lt3" "gzip_deflate_framing_short_btype3_stored_and_trailing_universal"
      "(if (< avail 2)\n      -9" "(if (< avail 3)\n      -9")
    ("G50_deflate_allow_btype3" "gzip_deflate_framing_short_btype3_stored_and_trailing_universal"
      "((= btype 6) -9)" "((= btype 6) -1)")
    ("G51_deflate_stored_avail_lt6" "gzip_deflate_framing_short_btype3_stored_and_trailing_universal"
      "((< (- limit cur) 5) -9)" "((< (- limit cur) 6) -9)")
    ("G52_deflate_stored_nlen_65534" "gzip_deflate_framing_short_btype3_stored_and_trailing_universal"
      "(not (= (+ slen snlen) 65535))" "(not (= (+ slen snlen) 65534))")
    ("G53_deflate_stored_over_allow" "gzip_deflate_framing_short_btype3_stored_and_trailing_universal"
      "(if (or (not (= (+ slen snlen) 65535)) (> next-cur limit))\n               -9"
      "(if (or (not (= (+ slen snlen) 65535)) (> next-cur (+ limit 1)))\n               -9")
    ("G54_deflate_trailing_allow_default" "gzip_deflate_framing_short_btype3_stored_and_trailing_universal"
      "(if (and (< nxt limit) (not allow-trail)) -9 (- nxt hdr-end))" "(if (and (< nxt limit) nil) -9 (- nxt hdr-end))")
    ("G55_ratio_drop_rem_check" "gzip_decompression_bomb_ratio_overflow_safe_universal"
      "(or (> q max-ratio) (and (= q max-ratio) (> r 0)))" "(> q max-ratio)")
    ("G56_ratio_strict_eq_reject" "gzip_decompression_bomb_ratio_overflow_safe_universal"
      "(or (> q max-ratio) (and (= q max-ratio) (> r 0)))" "(>= q max-ratio)")
    ("G57_stored_gzip_trailer_skip" "gzip_validate_single_success_and_error_propagation_universal"
      "((and (> res 0) (not (verify-stored-gzip-trailer buf hdr-end dlen crc isize)))\n                        (meta-fail m1 -8))"
      "((and nil (not (verify-stored-gzip-trailer buf hdr-end dlen crc isize)))\n                        (meta-fail m1 -8))")
    ("G58_zlib_bad_args_err_neg2" "zlib_invalid_args_trunc_cm_cinfo_universal"
      "(not (gzip-flags-valid? flags)))\n       (meta-fail meta -1))" "(not (gzip-flags-valid? flags)))\n       (meta-fail meta -2))")
    ("G59_zlib_trunc_lt_7" "zlib_invalid_args_trunc_cm_cinfo_universal"
      "((< (- end pos) 8) (meta-fail meta -2))" "((< (- end pos) 7) (meta-fail meta -2))")
    ("G60_zlib_cm_allow_9" "zlib_invalid_args_trunc_cm_cinfo_universal"
      "((or (not (= cm 8)) (> cinfo 7)) (meta-fail meta -3))" "((or (not (or (= cm 8) (= cm 9))) (> cinfo 7)) (meta-fail meta -3))")
    ("G61_zlib_cinfo_allow_8" "zlib_invalid_args_trunc_cm_cinfo_universal"
      "((or (not (= cm 8)) (> cinfo 7)) (meta-fail meta -3))" "((or (not (= cm 8)) (> cinfo 8)) (meta-fail meta -3))")
    ("G62_zlib_cm_err_neg4" "zlib_invalid_args_trunc_cm_cinfo_universal"
      "((or (not (= cm 8)) (> cinfo 7)) (meta-fail meta -3))" "((or (not (= cm 8)) (> cinfo 7)) (meta-fail meta -4))")
    ("G63_zlib_fcheck_mod30" "zlib_fcheck_mod31_and_fdict_policy_universal"
      "((not (= (mod (+ (* cmf 256) flg) 31) 0)) (meta-fail meta -4))" "((not (= (mod (+ (* cmf 256) flg) 30) 0)) (meta-fail meta -4))")
    ("G64_zlib_fcheck_err_neg3" "zlib_fcheck_mod31_and_fdict_policy_universal"
      "((not (= (mod (+ (* cmf 256) flg) 31) 0)) (meta-fail meta -4))" "((not (= (mod (+ (* cmf 256) flg) 31) 0)) (meta-fail meta -3))")
    ("G65_zlib_fdict_allow_default" "zlib_fcheck_mod31_and_fdict_policy_universal"
      "((and (= fdict 1) (not (flag-set? flags 16))) (meta-fail meta -11))" "((and (= fdict 1) nil) (meta-fail meta -11))")
    ("G66_zlib_fdict_trunc_lt11" "zlib_fcheck_mod31_and_fdict_policy_universal"
      "((and (= fdict 1) (< (- end pos) 12)) (meta-fail meta -2))" "((and (= fdict 1) (< (- end pos) 11)) (meta-fail meta -2))")
    ("G67_zlib_fdict_hdr_end_5" "zlib_deflate_failure_and_success_slots_universal"
      "(hdr-end (+ pos (if (= fdict 1) 6 2)))" "(hdr-end (+ pos (if (= fdict 1) 5 2)))")
    ("G68_zlib_dlen_fail_err_neg1" "zlib_deflate_failure_and_success_slots_universal"
      "(if (< res 0)\n                (meta-fail meta res)" "(if (< res 0)\n                (meta-fail meta -1)")
    ("G69_zlib_member_end_plus3" "zlib_deflate_failure_and_success_slots_universal"
      "(member-end (+ trailer-pos 4))" "(member-end (+ trailer-pos 3))")
    ("G70_zlib_meta_slot9_nonzero" "zlib_deflate_failure_and_success_slots_universal"
      "(meta-write meta member-end cm cinfo flevel fdict\n                                hdr-end dlen adler dictid 0)"
      "(meta-write meta member-end cm cinfo flevel fdict\n                                hdr-end dlen adler dictid 1)")
    ("G71_adler_oob_ret_0" "zlib_adler32_step_and_empty_universal"
      "(def zlib-adler32 ((buf &u8-vec) (pos i64) (clen i64)) -> i64\n    (if (not (check-span (u8-vec-len buf) pos clen))\n      -1"
      "(def zlib-adler32 ((buf &u8-vec) (pos i64) (clen i64)) -> i64\n    (if (not (check-span (u8-vec-len buf) pos clen))\n      0")
    ("G72_adler_init_s1_0" "zlib_adler32_step_and_empty_universal"
      "(adler32-loop buf pos (+ pos clen) 1 0 clen)" "(adler32-loop buf pos (+ pos clen) 0 0 clen)")
    ("G73_adler_mod_65520" "zlib_adler32_step_and_empty_universal"
      "(ns1 (if (>= a1 65521) (- a1 65521) a1))" "(ns1 (if (>= a1 65520) (- a1 65520) a1))")
    ("G74_adler_mod_s2_65520" "zlib_adler32_step_and_empty_universal"
      "(ns2 (if (>= a2 65521) (- a2 65521) a2))" "(ns2 (if (>= a2 65520) (- a2 65520) a2))")
    ("G75_gzip_valid_p_allow_neg1" "gzip_and_zlib_valid_iff_positive_rc_universal"
      "(> (gzip-validate-single buf pos end flags max-extra max-str max-isize max-ratio) 0)"
      "(> (gzip-validate-single buf pos end flags max-extra max-str max-isize max-ratio) -2)")
    ("G76_zlib_valid_p_allow_neg1" "gzip_and_zlib_valid_iff_positive_rc_universal"
      "(> (zlib-validate buf pos end flags) 0)" "(> (zlib-validate buf pos end flags) -2)")
    ("G77_gz_enc_size_allow_65536" "gzip_encode_stored_size_and_check_bounds_universal"
      "(< src-len 0) (> src-len 65535) (< fname-len 0) (> fname-len 65535)"
      "(< src-len 0) (> src-len 65536) (< fname-len 0) (> fname-len 65535)")
    ("G78_gz_enc_size_base_22" "gzip_encode_stored_size_and_check_bounds_universal"
      "(+ (+ (+ 23 src-len) (if (> fname-len 0) (+ fname-len 1) 0))" "(+ (+ (+ 22 src-len) (if (> fname-len 0) (+ fname-len 1) 0))")
    ("G79_gz_enc_size_hcrc_1" "gzip_encode_stored_size_and_check_bounds_universal"
      "(+ (+ (+ 23 src-len) (if (> fname-len 0) (+ fname-len 1) 0))\n         (if with-hcrc 2 0))"
      "(+ (+ (+ 23 src-len) (if (> fname-len 0) (+ fname-len 1) 0))\n         (if with-hcrc 1 0))")
    ("G80_gz_enc_check_wp_neg1" "gzip_encode_stored_size_and_check_bounds_universal"
      "((or (< dst-len 0) (< wp 0) (> wp dst-len) (< (- dst-len wp) sz)) -1)"
      "((or (< dst-len 0) (< wp -1) (> wp dst-len) (< (- dst-len wp) sz)) -1)")
    ("G81_gz_enc_check_bad_fname_err_neg1" "gzip_encode_stored_size_and_check_bounds_universal"
      "((and (> fname-len 0) (not (fname-bytes-ok? fname fname-off 0 fname-len fname-len))) -6)"
      "((and (> fname-len 0) (not (fname-bytes-ok? fname fname-off 0 fname-len fname-len))) -1)")
    ("G82_gz_enc_into_touch_dst_on_err" "gzip_encode_stored_into_error_leaves_dst_untouched_universal"
      "(if (or (not (check-span (u8-vec-len src) src-off src-len))\n            (< (gzip-encode-stored-check src-len fname fname-off fname-len with-hcrc (u8-vec-len dst) wp) 0))\n      dst"
      "(if (or (not (check-span (u8-vec-len src) src-off src-len))\n            (< (gzip-encode-stored-check src-len fname fname-off fname-len with-hcrc (u8-vec-len dst) wp) 0))\n      (put-u8 dst 0 0)")
    ("G83_zl_enc_size_allow_65536" "zlib_encode_stored_size_check_and_error_untouched_universal"
      "(if (or (< src-len 0) (> src-len 65535)) -1 (+ 11 src-len))" "(if (or (< src-len 0) (> src-len 65536)) -1 (+ 11 src-len))")
    ("G84_zl_enc_size_base_10" "zlib_encode_stored_size_check_and_error_untouched_universal"
      "(if (or (< src-len 0) (> src-len 65535)) -1 (+ 11 src-len))" "(if (or (< src-len 0) (> src-len 65535)) -1 (+ 10 src-len))")
    ("G85_zl_enc_check_wp_neg1" "zlib_encode_stored_size_check_and_error_untouched_universal"
      "(if (or (< sz 0) (< dst-len 0) (< wp 0) (> wp dst-len) (< (- dst-len wp) sz)) -1 sz)"
      "(if (or (< sz 0) (< dst-len 0) (< wp -1) (> wp dst-len) (< (- dst-len wp) sz)) -1 sz)")
    ("G86_zl_enc_into_touch_dst_on_err" "zlib_encode_stored_size_check_and_error_untouched_universal"
      "(if (or (not (check-span (u8-vec-len src) src-off src-len))\n            (< (zlib-encode-stored-check src-len (u8-vec-len dst) wp) 0))\n      dst"
      "(if (or (not (check-span (u8-vec-len src) src-off src-len))\n            (< (zlib-encode-stored-check src-len (u8-vec-len dst) wp) 0))\n      (put-u8 dst 0 0)")
    ("G87_hdr_fname_len_drop_nul_sub" "witness_gzip_all_optional_fields_valid"
      "(fname-len (if (= (fxand flg 8) 0) 0 (- (- p2 p1) 1)))" "(fname-len (if (= (fxand flg 8) 0) 0 (- p2 p1)))")
    ("G88_hdr_meta_write_os_zero" "witness_gzip_all_optional_fields_valid"
      "(meta-write meta p4 flg mtime xfl os p4 0 0 0 fname-len)" "(meta-write meta p4 flg mtime xfl 0 p4 0 0 0 fname-len)")
    ("G89_hdr_p1_err_neg1" "gzip_header_optional_propagation_and_slots_universal"
      "(if (< p1 0)\n             (meta-fail meta p1)" "(if (< p1 0)\n             (meta-fail meta -1)")
    ("G90_single_avail_err_neg8" "gzip_validate_single_success_and_error_propagation_universal"
      "(if (< avail 2)\n               (meta-fail m1 -9)" "(if (< avail 2)\n               (meta-fail m1 -8)")
    ("G91_single_dlen_err_neg1" "gzip_validate_single_success_and_error_propagation_universal"
      "(if (< res 0)\n                   (meta-fail m1 res)" "(if (< res 0)\n                   (meta-fail m1 -1)")
    ("G92_single_bomb_err_neg9" "gzip_validate_single_success_and_error_propagation_universal"
      "((or (> isize max-isize) (ratio-exceeded? isize dlen max-ratio))\n                        (meta-fail m1 -10))"
      "((or (> isize max-isize) (ratio-exceeded? isize dlen max-ratio))\n                        (meta-fail m1 -9))")
    ("G93_single_member_end_plus7" "gzip_validate_single_success_and_error_propagation_universal"
      "(member-end (+ trailer-pos 8))" "(member-end (+ trailer-pos 7))")
    ("G94_hdr_p2_err_neg1" "gzip_header_optional_propagation_and_slots_universal"
      "(if (< p2 0)\n                 (meta-fail meta p2)" "(if (< p2 0)\n                 (meta-fail meta -1)")
    ("G95_hdr_p3_err_neg1" "gzip_header_optional_propagation_and_slots_universal"
      "(if (< p3 0)\n                     (meta-fail meta p3)" "(if (< p3 0)\n                     (meta-fail meta -1)")
    ("G96_crc32_basis_m0_corrupt" "witness_gzip_encode_stored_roundtrip"
      "(m0 (fxand (fx- 0 (fxand x 1)) 1996959894))" "(m0 (fxand (fx- 0 (fxand x 1)) 1996959895))")
    ("G97_gz_enc_fixed_hdr_os_0" "witness_gzip_encode_stored_roundtrip"
      "(+ wp 8) 0)\n      (+ wp 9) 255))" "(+ wp 8) 0)\n      (+ wp 9) 0))")
    ("G98_gz_enc_stored_bfinal_0" "witness_gzip_encode_stored_roundtrip"
      "((d0 !u8-vec) (put-u8 dst p 1))" "((d0 !u8-vec) (put-u8 dst p 0))")
    ("G99_zl_enc_cmf_121" "witness_zlib_encode_stored_roundtrip"
      "((d0 !u8-vec) (put-u8 (put-u8 dst wp 120) (+ wp 1) 1))" "((d0 !u8-vec) (put-u8 (put-u8 dst wp 121) (+ wp 1) 1))")
    ("G100_zlib_dictid_zero" "witness_zlib_fdict_allow_and_reject"
      "(dictid (if (= fdict 1) (get-be32 buf (+ pos 2)) 0))" "(dictid 0)")
    ("G101_fextra_allow_si2_zero" "gzip_fextra_xlen_cap_and_subfield_tlv_universal" "((= (get-u8 buf (+ cur 1)) 0) -5)" "(nil -5)")
    ("G102_fname_safe_allow_colon" "gzip_fname_control_nul_cap_and_traversal_universal"
      "(or (= b 47) (= b 92) (= b 58)" "(or (= b 47) (= b 92)")
    ("G103_fname_safe_allow_c1_ctrl" "gzip_fname_control_nul_cap_and_traversal_universal" "(and (>= b 128) (<= b 159))" "nil")
    ("G104_stored_zlib_trailer_skip" "zlib_deflate_failure_and_success_slots_universal"
      "(if (and (> res 0) (not (verify-stored-zlib-trailer buf hdr-end dlen adler)))\n                    (meta-fail meta -8)"
      "(if (and nil (not (verify-stored-zlib-trailer buf hdr-end dlen adler)))\n                    (meta-fail meta -8)"))))
