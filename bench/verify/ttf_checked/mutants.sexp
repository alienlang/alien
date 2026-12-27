(suite
  (name "ttf_checked")
  (source "lib/checked_media_mods/ttf_checked.aln")
  (roots-file "bench/verify/ttf_checked/ttf_roots.txt")
  (roots-module "TtfCheckedExtracted")
  (extracted-mod "TtfCheckedExtracted")
  (extract-args ("--import-prelude" "--typed"))
  (proof-file "bench/verify/ttf_checked/TtfCheckedProof.lean")
  (mutants (
    ("T01_flags_allow_neg1" "ttf_flags_and_bounds_exact_universal"
      "(and (>= flags 0) (<= flags 31))" "(and (>= flags -1) (<= flags 31))")
    ("T02_flags_allow_32" "ttf_flags_and_bounds_exact_universal"
      "(and (>= flags 0) (<= flags 31))" "(and (>= flags 0) (<= flags 32))")
    ("T03_flags_reject_31" "ttf_flags_and_bounds_exact_universal"
      "(and (>= flags 0) (<= flags 31))" "(and (>= flags 0) (<= flags 30))")
    ("T04_check_bounds_end_over_n" "ttf_flags_and_bounds_exact_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos 0) (<= pos end) (<= end (+ n 1)))")
    ("T05_check_bounds_pos_neg1" "ttf_flags_and_bounds_exact_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos -1) (<= pos end) (<= end n))")
    ("T06_sfnt_kind_tt_corrupt" "ttf_flags_and_bounds_exact_universal" "((= sfnt 65536) 1)" "((= sfnt 65537) 1)")
    ("T07_sfnt_kind_true_corrupt" "ttf_flags_and_bounds_exact_universal" "((= sfnt 1953658213) 2)" "((= sfnt 1953658214) 2)")
    ("T08_sfnt_kind_otto_corrupt" "ttf_flags_and_bounds_exact_universal" "((= sfnt 1330926671) 3)" "((= sfnt 1330926672) 3)")
    ("T09_sfnt_kind_default_1" "ttf_flags_and_bounds_exact_universal"
      "((= sfnt 1330926671) 3)\n      (t 0)" "((= sfnt 1330926671) 3)\n      (t 1)")
    ("T10_meta_new_len_9" "ttf_meta_undersized_and_reuse_hygiene_universal" "(i64-vec-make 10 -1)" "(i64-vec-make 9 -1)")
    ("T11_meta_new_init_0" "ttf_meta_undersized_and_reuse_hygiene_universal" "(i64-vec-make 10 -1)" "(i64-vec-make 10 0)")
    ("T12_meta_rc_short_ret_0" "ttf_meta_undersized_and_reuse_hygiene_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 10) 0 (get-i64 meta 0))")
    ("T13_meta_rc_short_thresh_9" "ttf_meta_undersized_and_reuse_hygiene_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 9) -1 (get-i64 meta 0))")
    ("T14_val_short_meta_thresh_9" "ttf_meta_undersized_and_reuse_hygiene_universal"
      "((< (i64-vec-len meta) 10) (clear-short-meta meta))" "((< (i64-vec-len meta) 9) (clear-short-meta meta))")
    ("T15_meta_fail_stale_slot1" "ttf_meta_undersized_and_reuse_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err 0 -1 -1 -1 -1 -1 -1 -1 -1)")
    ("T16_meta_fail_stale_slot9" "ttf_meta_undersized_and_reuse_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 0)")
    ("T17_val_mtbl_neg1" "ttf_validate_bad_args_universal"
      "(< max-tables 0) (> max-tables 64)" "(< max-tables -1) (> max-tables 64)")
    ("T18_val_mtbl_over64" "ttf_validate_bad_args_universal"
      "(< max-tables 0) (> max-tables 64)" "(< max-tables 0) (> max-tables 65)")
    ("T19_val_mgly_neg1" "ttf_validate_bad_args_universal"
      "(< max-glyphs 0) (> max-glyphs 65536)" "(< max-glyphs -1) (> max-glyphs 65536)")
    ("T20_val_mgly_over65536" "ttf_validate_bad_args_universal"
      "(< max-glyphs 0) (> max-glyphs 65536)" "(< max-glyphs 0) (> max-glyphs 65537)")
    ("T21_val_mcmap_neg1" "ttf_validate_bad_args_universal"
      "(< max-cmap-subtables 0) (> max-cmap-subtables 64)" "(< max-cmap-subtables -1) (> max-cmap-subtables 64)")
    ("T22_val_mcmap_over64" "ttf_validate_bad_args_universal"
      "(< max-cmap-subtables 0) (> max-cmap-subtables 64)" "(< max-cmap-subtables 0) (> max-cmap-subtables 65)")
    ("T23_val_bad_args_err_neg2" "ttf_validate_bad_args_universal"
      "(< max-cmap-subtables 0) (> max-cmap-subtables 64))\n       (meta-fail meta -1))"
      "(< max-cmap-subtables 0) (> max-cmap-subtables 64))\n       (meta-fail meta -2))")
    ("T24_hdr_avail_lt_300" "ttf_offset_table_and_otto_policy_universal"
      "(if (< avail 12)\n           (meta-fail meta -2)" "(if (< avail 300)\n           (meta-fail meta -2)")
    ("T25_hdr_avail_err_neg3" "ttf_offset_table_and_otto_policy_universal"
      "(if (< avail 12)\n           (meta-fail meta -2)" "(if (< avail 12)\n           (meta-fail meta -3)")
    ("T26_hdr_ntab_lt_1_err_neg3" "ttf_offset_table_and_otto_policy_universal"
      "((< ntab 1) (meta-fail meta -2))" "((< ntab 1) (meta-fail meta -3))")
    ("T27_hdr_ntab_over_max_plus1" "ttf_offset_table_and_otto_policy_universal"
      "((or (= kind 0) (> ntab max-tables) (> dir-end avail))\n                (meta-fail meta -2))"
      "((or (= kind 0) (> ntab (+ max-tables 1)) (> dir-end avail))\n                (meta-fail meta -2))")
    ("T28_hdr_dir_end_over_avail_plus1" "ttf_offset_table_and_otto_policy_universal"
      "((or (= kind 0) (> ntab max-tables) (> dir-end avail))\n                (meta-fail meta -2))"
      "((or (= kind 0) (> ntab max-tables) (> dir-end (+ avail 1)))\n                (meta-fail meta -2))")
    ("T29_hdr_bad_kind_err_neg3" "ttf_offset_table_and_otto_policy_universal"
      "((or (= kind 0) (> ntab max-tables) (> dir-end avail))\n                (meta-fail meta -2))"
      "((or (= kind 0) (> ntab max-tables) (> dir-end avail))\n                (meta-fail meta -3))")
    ("T30_otto_policy_ignore_flag16" "ttf_offset_table_and_otto_policy_universal"
      "((and (= kind 3) (flag-set? flags 16))\n                (meta-fail meta -11))" "(nil\n                (meta-fail meta -11))")
    ("T31_otto_policy_err_neg2" "ttf_offset_table_and_otto_policy_universal"
      "((and (= kind 3) (flag-set? flags 16))\n                (meta-fail meta -11))"
      "((and (= kind 3) (flag-set? flags 16))\n                (meta-fail meta -2))")
    ("T32_strict_hdr_es_8" "ttf_dir_entry_and_strict_header_universal" "((>= ntab 8) 3)" "((>= ntab 8) 4)")
    ("T33_strict_hdr_es_4" "ttf_dir_entry_and_strict_header_universal" "((>= ntab 4) 2)" "((>= ntab 4) 3)")
    ("T34_strict_hdr_sr_off" "ttf_dir_entry_and_strict_header_universal" "(exp-sr (* mp2 16))" "(exp-sr (* mp2 8))")
    ("T35_strict_hdr_rs_off" "ttf_dir_entry_and_strict_header_universal"
      "(exp-rs (- (* ntab 16) exp-sr))" "(exp-rs (- (* ntab 16) (+ exp-sr 1)))")
    ("T36_strict_hdr_drop_rs_check" "ttf_dir_entry_and_strict_header_universal" "(= (get-be16 buf (+ pos 10)) exp-rs)" "t")
    ("T37_dir_allow_dup_tag" "ttf_dir_entry_and_strict_header_universal"
      "((and (> i 0) (<= tag prev-tag)) -3)" "((and (> i 0) (< tag prev-tag)) -3)")
    ("T38_dir_allow_unsorted_tag" "ttf_dir_entry_and_strict_header_universal" "((and (> i 0) (<= tag prev-tag)) -3)" "((= 0 1) -3)")
    ("T39_dir_allow_off_lt_dirend" "ttf_dir_entry_and_strict_header_universal"
      "((or (< off dir-end) (> off avail) (> tlen (- avail off))) -3)"
      "((or (< off (- dir-end 1)) (> off avail) (> tlen (- avail off))) -3)")
    ("T40_dir_allow_tlen_over_avail" "ttf_dir_entry_and_strict_header_universal"
      "((or (< off dir-end) (> off avail) (> tlen (- avail off))) -3)"
      "((or (< off dir-end) (> off avail) (> tlen (+ (- avail off) 1))) -3)")
    ("T41_dir_ignore_strict_align" "ttf_dir_entry_and_strict_header_universal"
      "((and strict-align\n              (or (not (= (fxand off 3) 0))\n                  (> plen (- avail off))\n                  (not (pad-zero-ok? buf (+ pos off) tlen plen))))\n         -3)"
      "((= 0 1)\n         -3)")
    ("T42_dir_drop_pad_zero_check" "ttf_dir_entry_and_strict_header_universal"
      "(not (pad-zero-ok? buf (+ pos off) tlen plen))" "(= 0 1)")
    ("T43_overlap_strict_lt_le_i" "ttf_overlapping_tables_rejected_universal"
      "(and (< oi (+ oj lj)) (< oj (+ oi li)))" "(and (<= oi (+ oj lj)) (< oj (+ oi li)))")
    ("T44_overlap_strict_lt_le_j" "ttf_overlapping_tables_rejected_universal"
      "(and (< oi (+ oj lj)) (< oj (+ oi li)))" "(and (< oi (+ oj lj)) (<= oj (+ oi li)))")
    ("T45_overlap_drop_oj_check" "ttf_overlapping_tables_rejected_universal"
      "(and (< oi (+ oj lj)) (< oj (+ oi li)))" "(< oi (+ oj lj))")
    ("T46_overlap_drop_empty_guard" "ttf_overlapping_tables_rejected_universal"
      "(if (or (<= li0 0) (<= lj0 0))\n        nil" "(if nil\n        nil")
    ("T47_core_allow_missing_head" "ttf_missing_core_table_rejected_universal"
      "(< i-head 0) (< i-maxp 0) (< i-hhea 0)" "nil (< i-maxp 0) (< i-hhea 0)")
    ("T48_core_allow_missing_maxp" "ttf_missing_core_table_rejected_universal"
      "(< i-head 0) (< i-maxp 0) (< i-hhea 0)" "(< i-head 0) nil (< i-hhea 0)")
    ("T49_core_allow_missing_hhea" "ttf_missing_core_table_rejected_universal"
      "(< i-head 0) (< i-maxp 0) (< i-hhea 0)" "(< i-head 0) (< i-maxp 0) nil")
    ("T50_core_allow_missing_hmtx" "ttf_missing_core_table_rejected_universal" "(< i-hmtx 0) (< i-cmap 0)" "nil (< i-cmap 0)")
    ("T51_core_allow_missing_cmap" "ttf_missing_core_table_rejected_universal" "(< i-hmtx 0) (< i-cmap 0)" "(< i-hmtx 0) nil")
    ("T52_core_otto_allow_no_cff" "ttf_missing_core_table_rejected_universal"
      "(if (= kind 3) (or (>= i-cff 0) (>= i-cff2 0)) (and (>= i-loca 0) (>= i-glyf 0)))"
      "(if (= kind 3) t (and (>= i-loca 0) (>= i-glyf 0)))")
    ("T53_core_missing_err_neg4" "ttf_missing_core_table_rejected_universal" "(meta-fail meta -5)" "(meta-fail meta -4)")
    ("T54_head_allow_hlen_gt_54" "ttf_check_head_exact_universal" "(if (not (= hlen 54))\n      -6" "(if (< hlen 54)\n      -6")
    ("T55_head_magic_corrupt" "ttf_check_head_exact_universal" "(not (= magic 1594834165))" "(not (= magic 1594834166))")
    ("T56_head_upem_lt_15" "ttf_check_head_exact_universal" "(< upem 16) (> upem 16384)" "(< upem 15) (> upem 16384)")
    ("T57_head_upem_gt_16385" "ttf_check_head_exact_universal" "(< upem 16) (> upem 16384)" "(< upem 16) (> upem 16385)")
    ("T58_head_lfmt_allow_2" "ttf_check_head_exact_universal"
      "(not (or (= lfmt 0) (= lfmt 1)))" "(not (or (= lfmt 0) (= lfmt 1) (= lfmt 2)))")
    ("T59_head_drop_xmin_xmax" "ttf_check_head_exact_universal" "(> xmin xmax) (> ymin ymax)" "(= 0 1) (> ymin ymax)")
    ("T60_head_drop_ymin_ymax" "ttf_check_head_exact_universal" "(> xmin xmax) (> ymin ymax)" "(> xmin xmax) (= 0 1)")
    ("T61_maxp_otto_ver_corrupt" "ttf_check_maxp_hhea_hmtx_exact_universal"
      "(and (= mver 20480) (>= mlen 6))" "(and (= mver 20481) (>= mlen 6))")
    ("T62_maxp_tt_mlen_31" "ttf_check_maxp_hhea_hmtx_exact_universal"
      "(and (= mver 65536) (>= mlen 32))" "(and (= mver 65536) (>= mlen 31))")
    ("T63_maxp_tt_ver_corrupt" "ttf_check_maxp_hhea_hmtx_exact_universal"
      "(and (= mver 65536) (>= mlen 32))" "(and (= mver 65537) (>= mlen 32))")
    ("T64_maxp_ng_over_cap_plus1" "ttf_check_maxp_hhea_hmtx_exact_universal"
      "((or (not ver-ok) (< ng 1) (> ng max-glyphs)) -7)" "((or (not ver-ok) (< ng 1) (> ng (+ max-glyphs 1))) -7)")
    ("T65_hhea_len_lt_35" "ttf_check_maxp_hhea_hmtx_exact_universal" "((< hhlen 36) -7)" "((< hhlen 35) -7)")
    ("T66_hmtx_allow_nhm_0" "ttf_check_maxp_hhea_hmtx_exact_universal" "(< nhm 1) (> nhm ng)" "(< nhm 0) (> nhm ng)")
    ("T67_hmtx_len_off_by_one" "ttf_check_maxp_hhea_hmtx_exact_universal"
      "(< hmlen (+ (* nhm 4) (* (- ng nhm) 2)))" "(< (+ hmlen 1) (+ (* nhm 4) (* (- ng nhm) 2)))")
    ("T68_loca_need_drop_plus1" "ttf_check_loca_glyf_bounds_and_monotonicity_universal"
      "(let ((need (* (+ ng 1) (if (= lfmt 0) 2 4))))" "(let ((need (* ng (if (= lfmt 0) 2 4))))")
    ("T69_loca_short_scale_4" "ttf_check_loca_glyf_bounds_and_monotonicity_universal"
      "(let ((need (* (+ ng 1) (if (= lfmt 0) 2 4))))" "(let ((need (* (+ ng 1) (if (= lfmt 0) 4 4))))")
    ("T70_loca_long_scale_2" "ttf_check_loca_glyf_bounds_and_monotonicity_universal"
      "(let ((need (* (+ ng 1) (if (= lfmt 0) 2 4))))" "(let ((need (* (+ ng 1) (if (= lfmt 0) 2 2))))")
    ("T71_loca_allow_llen_gt_need" "ttf_check_loca_glyf_bounds_and_monotonicity_universal"
      "(if (not (= llen need))\n          -8" "(if (< llen need)\n          -8")
    ("T72_cmap_cdir_stride_4" "ttf_check_cmap_exact_universal" "(cdir (+ 4 (* nsub 8)))" "(cdir (+ 4 (* nsub 4)))")
    ("T73_cmap_allow_nsub_0" "ttf_check_cmap_exact_universal" "((< nsub 1) -9)" "((< nsub 0) -9)")
    ("T74_cmap_fmt4_drop_rpad_check" "ttf_check_cmap_fmt4_fmt12_rejected_universal"
      "((not (= (get-be16 buf (+ (+ sub-abs 14) seg-x2)) 0)) -9)" "(nil -9)")
    ("T75_cmap_fmt12_drop_ngrp_bound" "ttf_check_cmap_fmt4_fmt12_rejected_universal" "(not (= sub-len (+ 16 (* 12 ngrp))))" "nil")
    ("T76_cmap_fmt2_drop_key_align" "ttf_check_cmap_fmt4_fmt12_rejected_universal"
      "(if (or (not (= (fxand key 7) 0)) (> (+ sh-off 8) sub-len))" "(if (or nil (> (+ sh-off 8) sub-len))")
    ("T77_cksum_neg_tlen_ret_0" "ttf_checksum_mismatch_rejected_universal" "((< tlen 0) -1)" "((< tlen 0) 0)")
    ("T78_cksum_oob_ret_0" "ttf_checksum_mismatch_rejected_universal"
      "((or (< abs-off 0) (> abs-off (u8-vec-len buf)) (> tlen (- (u8-vec-len buf) abs-off))) -1)"
      "((or (< abs-off 0) (> abs-off (u8-vec-len buf)) (> tlen (- (u8-vec-len buf) abs-off))) 0)")
    ("T79_cksum_drop_whole_font_check" "ttf_checksum_mismatch_rejected_universal"
      "((= (ttf-table-checksum buf pos avail nil) 2981146554) 0)\n          (t -10)" "(t 0)")
    ("T80_cksum_whole_magic_corrupt" "ttf_checksum_mismatch_rejected_universal"
      "((= (ttf-table-checksum buf pos avail nil) 2981146554) 0)" "((= (ttf-table-checksum buf pos avail nil) 2981146555) 0)")
    ("T81_trailing_ignore_flag8" "ttf_trailing_bytes_rejected_universal"
      "((and (flag-set? flags 8) (> avail aligned-end))\n                             (meta-fail meta -11))"
      "(nil\n                             (meta-fail meta -11))")
    ("T82_trailing_err_neg10" "ttf_trailing_bytes_rejected_universal"
      "((and (flag-set? flags 8) (> avail aligned-end))\n                             (meta-fail meta -11))"
      "((and (flag-set? flags 8) (> avail aligned-end))\n                             (meta-fail meta -10))")
    ("T83_trailing_align_plus4" "ttf_trailing_bytes_rejected_universal"
      "(aligned-end (pad4 max-end))" "(aligned-end (+ (pad4 max-end) 4))")
    ("T84_strict_hdr_err_neg12" "ttf_validate_into_error_hygiene_universal"
      "((and (flag-set? flags 1) (not (strict-header-ok? buf pos ntab)))\n                (meta-fail meta -3))"
      "((and (flag-set? flags 1) (not (strict-header-ok? buf pos ntab)))\n                (meta-fail meta -12))")
    ("T85_overlap_err_neg12" "ttf_validate_into_error_hygiene_universal"
      "((has-overlap? buf pos ntab strict-align) (meta-fail meta -4))" "((has-overlap? buf pos ntab strict-align) (meta-fail meta -12))")
    ("T86_valid_p_allow_neg1" "ttf_valid_iff_rc_pos_universal"
      "(> (ttf-validate buf pos end flags max-tables max-glyphs max-cmap-subtables) 0)"
      "(> (ttf-validate buf pos end flags max-tables max-glyphs max-cmap-subtables) -2)")
    ("T87_enc_size_295" "ttf_encode_minimal_size_and_check_universal"
      "(def ttf-encode-minimal-size () -> i64 296)" "(def ttf-encode-minimal-size () -> i64 295)")
    ("T88_enc_chk_upem_lt_15" "ttf_encode_minimal_size_and_check_universal"
      "(< units-per-em 16) (> units-per-em 16384)" "(< units-per-em 15) (> units-per-em 16384)")
    ("T89_enc_chk_upem_gt_16385" "ttf_encode_minimal_size_and_check_universal"
      "(< units-per-em 16) (> units-per-em 16384)" "(< units-per-em 16) (> units-per-em 16385)")
    ("T90_enc_chk_adv_gt_65536" "ttf_encode_minimal_size_and_check_universal"
      "(< advance-width 0) (> advance-width 65535)" "(< advance-width 0) (> advance-width 65536)")
    ("T91_enc_chk_dst_short_295" "ttf_encode_minimal_size_and_check_universal"
      "((< (- dst-len dst-off) 296) -12)" "((< (- dst-len dst-off) 295) -12)")
    ("T92_enc_chk_dst_err_neg1" "ttf_encode_minimal_size_and_check_universal"
      "((< (- dst-len dst-off) 296) -12)" "((< (- dst-len dst-off) 296) -1)")
    ("T93_enc_into_touch_dst_on_err" "ttf_encode_minimal_error_leaves_dst_untouched_universal"
      "(if (< (ttf-encode-minimal-check units-per-em advance-width (u8-vec-len dst) dst-off) 296)\n      dst"
      "(if (< (ttf-encode-minimal-check units-per-em advance-width (u8-vec-len dst) dst-off) 296)\n      (put-u8 dst dst-off 0)")
    ("T94_err_msg_neg1_empty" "ttf_err_msg_nonempty_universal"
      "(-1 \"ttf: bad args/bounds/flags/caps or undersized meta\")" "(-1 \"\")")
    ("T95_find_tag_hi_over_ntab" "ttf_find_tag_binary_search_universal"
      "(find-tag-loop buf pos tag 0 (- ntab 1) (+ ntab 1))" "(find-tag-loop buf pos tag 0 ntab (+ ntab 1))")
    ("T96_enc_chk_ret_297" "witness_encode_minimal_roundtrip"
      "((< (- dst-len dst-off) 296) -12)\n      (t 296)" "((< (- dst-len dst-off) 296) -12)\n      (t 297)")
    ("T97_enc_chk_dst_297" "witness_encode_minimal_roundtrip"
      "((< (- dst-len dst-off) 296) -12)" "((< (- dst-len dst-off) 297) -12)")
    ("T98_otto_cff_tag_corrupt" "witness_otto_cff_accepted"
      "(i-cff (find-tag buf pos ntab 1128678944))" "(i-cff (find-tag buf pos ntab 1128678945))")
    ("T99_verify_cksum_skip_flag4" "witness_corrupt_head_checksum_rejected"
      "(if (flag-set? flags 4)\n                                   (verify-checksums buf pos ntab avail)\n                                   0)"
      "(if nil\n                                   (verify-checksums buf pos ntab avail)\n                                   0)")
    ("T100_overlap_err_neg5" "witness_overlapping_tables_rejected"
      "((has-overlap? buf pos ntab strict-align) (meta-fail meta -4))" "((has-overlap? buf pos ntab strict-align) (meta-fail meta -5))"))))
