(suite
  (name "zstd_checked")
  (source "lib/checked_mods/zstd_checked.aln")
  (roots-file "bench/verify/zstd_checked/zstd_roots.txt")
  (roots-module "ZstdCheckedExtracted")
  (extracted-mod "ZstdCheckedExtracted")
  (extract-args ("--import-prelude" "--typed"))
  (proof-file "bench/verify/zstd_checked/ZstdCheckedProof.lean")
  (mutants (
    ("Z01_flags_allow_neg1" "zstd_flags_bounds_and_word_ranges_universal"
      "(and (>= flags 0) (<= flags 15))" "(and (>= flags -1) (<= flags 15))")
    ("Z02_flags_allow_16" "zstd_flags_bounds_and_word_ranges_universal"
      "(and (>= flags 0) (<= flags 15))" "(and (>= flags 0) (<= flags 16))")
    ("Z03_check_bounds_pos_neg1" "zstd_flags_bounds_and_word_ranges_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos -1) (<= pos end) (<= end n))")
    ("Z04_check_bounds_end_over_n" "zstd_flags_bounds_and_word_ranges_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos 0) (<= pos end) (<= end (+ n 1)))")
    ("Z05_check_span_pos_neg1" "zstd_flags_bounds_and_word_ranges_universal"
      "(and (>= n 0) (>= pos 0) (<= pos n) (>= k 0) (<= k (- n pos)))" "(and (>= n 0) (>= pos -1) (<= pos n) (>= k 0) (<= k (- n pos)))")
    ("Z06_check_span_k_over" "zstd_flags_bounds_and_word_ranges_universal"
      "(and (>= n 0) (>= pos 0) (<= pos n) (>= k 0) (<= k (- n pos)))"
      "(and (>= n 0) (>= pos 0) (<= pos n) (>= k 0) (<= k (+ (- n pos) 1)))")
    ("Z07_div_pos_num_plus1" "zstd_flags_bounds_and_word_ranges_universal"
      "(if (<= den 0) 0 (/ num den))" "(if (<= den 0) 0 (/ (+ num 1) den))")
    ("Z08_meta_new_len_9" "zstd_meta_undersized_and_reuse_hygiene_universal" "(i64-vec-make 10 -1)" "(i64-vec-make 9 -1)")
    ("Z09_meta_new_init_0" "zstd_meta_undersized_and_reuse_hygiene_universal" "(i64-vec-make 10 -1)" "(i64-vec-make 10 0)")
    ("Z10_meta_rc_short_ret_0" "zstd_meta_undersized_and_reuse_hygiene_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 10) 0 (get-i64 meta 0))")
    ("Z11_meta_rc_short_thresh_9" "zstd_meta_undersized_and_reuse_hygiene_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 9) -1 (get-i64 meta 0))")
    ("Z12_clear_short_meta_skip_slot0" "zstd_meta_undersized_and_reuse_hygiene_universal"
      "(if (<= n 0) meta (clear-short-meta-loop meta 0 n))" "(if (<= n 0) meta (clear-short-meta-loop meta 1 n))")
    ("Z13_meta_fail_stale_slot1" "zstd_meta_undersized_and_reuse_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err 0 -1 -1 -1 -1 -1 -1 -1 -1)")
    ("Z14_meta_fail_stale_slot9" "zstd_meta_undersized_and_reuse_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 0)")
    ("Z15_magic_byte0_corrupt" "zstd_magic_and_skippable_exact_universal" "(= (get-u8 buf pos) 40)" "(= (get-u8 buf pos) 41)")
    ("Z16_magic_byte1_corrupt" "zstd_magic_and_skippable_exact_universal"
      "(= (get-u8 buf (+ pos 1)) 181)" "(= (get-u8 buf (+ pos 1)) 180)")
    ("Z17_magic_byte2_corrupt" "zstd_magic_and_skippable_exact_universal"
      "(= (get-u8 buf (+ pos 2)) 47)" "(= (get-u8 buf (+ pos 2)) 46)")
    ("Z18_magic_byte3_corrupt" "zstd_magic_and_skippable_exact_universal"
      "(= (get-u8 buf (+ pos 3)) 253)" "(= (get-u8 buf (+ pos 3)) 252)")
    ("Z19_skip_byte0_lo_79" "zstd_magic_and_skippable_exact_universal" "(>= (get-u8 buf pos) 80)" "(>= (get-u8 buf pos) 79)")
    ("Z20_skip_byte0_hi_96" "zstd_magic_and_skippable_exact_universal" "(<= (get-u8 buf pos) 95)" "(<= (get-u8 buf pos) 96)")
    ("Z21_skip_byte1_corrupt" "zstd_magic_and_skippable_exact_universal"
      "(= (get-u8 buf (+ pos 1)) 42)" "(= (get-u8 buf (+ pos 1)) 43)")
    ("Z22_hdr_max_win_neg1" "zstd_invalid_args_and_truncation_universal"
      "(< max-window-bytes 0)\n           (< max-content-size 0))\n       (meta-fail meta -1))"
      "(< max-window-bytes -1)\n           (< max-content-size 0))\n       (meta-fail meta -1))")
    ("Z23_hdr_max_fcs_neg1" "zstd_invalid_args_and_truncation_universal"
      "(< max-window-bytes 0)\n           (< max-content-size 0))\n       (meta-fail meta -1))"
      "(< max-window-bytes 0)\n           (< max-content-size -1))\n       (meta-fail meta -1))")
    ("Z24_hdr_trunc_lt4" "zstd_invalid_args_and_truncation_universal"
      "((or (not (zstd-has-magic? buf pos end)) (< (- end pos) 5))\n       (meta-fail meta -2))\n      (t (parse-zstd-header-core"
      "((or (not (zstd-has-magic? buf pos end)) (< (- end pos) 4))\n       (meta-fail meta -2))\n      (t (parse-zstd-header-core")
    ("Z25_val_max_win_neg1" "zstd_invalid_args_and_truncation_universal"
      "(< max-window-bytes 0)\n           (< max-content-size 0)\n           (< max-blocks 0))"
      "(< max-window-bytes -1)\n           (< max-content-size 0)\n           (< max-blocks 0))")
    ("Z26_val_max_fcs_neg1" "zstd_invalid_args_and_truncation_universal"
      "(< max-window-bytes 0)\n           (< max-content-size 0)\n           (< max-blocks 0))"
      "(< max-window-bytes 0)\n           (< max-content-size -1)\n           (< max-blocks 0))")
    ("Z27_val_max_blocks_neg1" "zstd_invalid_args_and_truncation_universal"
      "(< max-window-bytes 0)\n           (< max-content-size 0)\n           (< max-blocks 0))"
      "(< max-window-bytes 0)\n           (< max-content-size 0)\n           (< max-blocks -1))")
    ("Z28_val_trunc4_err_neg1" "zstd_invalid_args_and_truncation_universal"
      "((< (- end pos) 4) (meta-fail meta -2))" "((< (- end pos) 4) (meta-fail meta -1))")
    ("Z29_val_bad_magic_err_neg3" "zstd_invalid_args_and_truncation_universal"
      "((or (not (zstd-has-magic? buf pos end)) (< (- end pos) 5))\n       (meta-fail meta -2))\n      (t\n       (let*"
      "((or (not (zstd-has-magic? buf pos end)) (< (- end pos) 5))\n       (meta-fail meta -3))\n      (t\n       (let*")
    ("Z30_did_flag1_bytes_2" "zstd_fhd_reserved_and_header_truncation_universal"
      "(case did-flag\n      (0 0)\n      (1 1)" "(case did-flag\n      (0 0)\n      (1 2)")
    ("Z31_did_flag2_bytes_3" "zstd_fhd_reserved_and_header_truncation_universal"
      "(case did-flag\n      (0 0)\n      (1 1)\n      (2 2)" "(case did-flag\n      (0 0)\n      (1 1)\n      (2 3)")
    ("Z32_did_flag3_bytes_3" "zstd_fhd_reserved_and_header_truncation_universal" "(2 2)\n      (else 4))" "(2 2)\n      (else 3))")
    ("Z33_fcs_flag0_ss1_bytes_0" "zstd_fhd_reserved_and_header_truncation_universal"
      "(0 (if (= single-seg 1) 1 0))" "(0 (if (= single-seg 1) 0 0))")
    ("Z34_fcs_flag1_bytes_3" "zstd_fhd_reserved_and_header_truncation_universal" "(1 2)\n      (2 4)" "(1 3)\n      (2 4)")
    ("Z35_fhd_reserved_mask_0" "zstd_fhd_reserved_and_header_truncation_universal"
      "(reserved (fxand fhd 8))" "(reserved (fxand fhd 0))")
    ("Z36_fhd_reserved_err_neg2" "zstd_fhd_reserved_and_header_truncation_universal"
      "((not (= reserved 0)) (meta-fail meta -3))" "((not (= reserved 0)) (meta-fail meta -2))")
    ("Z37_hdr_trunc_err_neg2" "zstd_fhd_reserved_and_header_truncation_universal"
      "((< (- end pos) hdr-len) (meta-fail meta -3))" "((< (- end pos) hdr-len) (meta-fail meta -2))")
    ("Z38_win_allow_neg1" "zstd_window_size_formula_universal" "(if (or (< wd 0) (> wd 255))" "(if (or (< wd -1) (> wd 255))")
    ("Z39_win_allow_256" "zstd_window_size_formula_universal" "(if (or (< wd 0) (> wd 255))" "(if (or (< wd 0) (> wd 256))")
    ("Z40_win_oob_ret_0" "zstd_window_size_formula_universal"
      "(if (or (< wd 0) (> wd 255))\n      -1" "(if (or (< wd 0) (> wd 255))\n      0")
    ("Z41_win_step_base_64" "zstd_window_size_formula_universal" "(step (pow2-mul 128 exp 31))" "(step (pow2-mul 64 exp 31))")
    ("Z42_win_mant_offset_9" "zstd_window_size_formula_universal" "(* step (+ 8 mant))" "(* step (+ 9 mant))")
    ("Z43_forbid_dict_ignore" "zstd_window_bomb_and_forbid_dict_universal"
      "((and (> did-bytes 0) (flag-set? flags 2)) (meta-fail meta -4))" "((and (> did-bytes 0) nil) (meta-fail meta -4))")
    ("Z44_forbid_dict_err_neg3" "zstd_window_bomb_and_forbid_dict_universal"
      "((and (> did-bytes 0) (flag-set? flags 2)) (meta-fail meta -4))"
      "((and (> did-bytes 0) (flag-set? flags 2)) (meta-fail meta -3))")
    ("Z45_win_cap_off_by_one" "zstd_window_bomb_and_forbid_dict_universal"
      "((and (= single-seg 0) (or (> win-raw max-win) (> win-raw 4026531840)))"
      "((and (= single-seg 0) (or (> win-raw (+ max-win 1)) (> win-raw 4026531840)))")
    ("Z46_win_rfc_cap_raise" "zstd_window_bomb_and_forbid_dict_universal"
      "((and (= single-seg 0) (or (> win-raw max-win) (> win-raw 4026531840)))"
      "((and (= single-seg 0) (or (> win-raw max-win) (> win-raw 5000000000)))")
    ("Z47_win_bomb_err_neg5" "zstd_window_bomb_and_forbid_dict_universal"
      "((and (= single-seg 0) (or (> win-raw max-win) (> win-raw 4026531840)))\n              (meta-fail meta -4))"
      "((and (= single-seg 0) (or (> win-raw max-win) (> win-raw 4026531840)))\n              (meta-fail meta -5))")
    ("Z48_fcs2_offset_255" "zstd_fcs_decoding_and_overflow_universal" "(2 (+ (get-le16 buf p) 256))" "(2 (+ (get-le16 buf p) 255))")
    ("Z49_fcs8_ovf_hi_raise" "zstd_fcs_decoding_and_overflow_universal" "(if (>= hi 268435456)" "(if (>= hi 268435457)")
    ("Z50_fcs8_ovf_ret_0" "zstd_fcs_decoding_and_overflow_universal"
      "(if (>= hi 268435456)\n           -5" "(if (>= hi 268435456)\n           0")
    ("Z51_fcs8_drop_lo" "zstd_fcs_decoding_and_overflow_universal" "(+ (* hi 4294967296) lo)" "(* hi 4294967296)")
    ("Z52_fcs1_plus1" "zstd_fcs_decoding_and_overflow_universal" "(1 (get-u8 buf p))" "(1 (+ (get-u8 buf p) 1))")
    ("Z53_fcs_neg_err_neg4" "zstd_fcs_cap_and_single_segment_window_universal"
      "((< fcs-val 0) (meta-fail meta -5))" "((< fcs-val 0) (meta-fail meta -4))")
    ("Z54_fcs_cap_off_by_one" "zstd_fcs_cap_and_single_segment_window_universal"
      "((and (= has-fcs 1) (> fcs-val max-fcs)) (meta-fail meta -5))"
      "((and (= has-fcs 1) (> fcs-val (+ max-fcs 1))) (meta-fail meta -5))")
    ("Z55_fcs_cap_err_neg4" "zstd_fcs_cap_and_single_segment_window_universal"
      "((and (= has-fcs 1) (> fcs-val max-fcs)) (meta-fail meta -5))" "((and (= has-fcs 1) (> fcs-val max-fcs)) (meta-fail meta -4))")
    ("Z56_ss_win_cap_off_by_one" "zstd_fcs_cap_and_single_segment_window_universal"
      "((and (= single-seg 1) (or (> fcs-val max-win) (> fcs-val 4026531840)))"
      "((and (= single-seg 1) (or (> fcs-val (+ max-win 1)) (> fcs-val 4026531840)))")
    ("Z57_ss_win_err_neg4" "zstd_fcs_cap_and_single_segment_window_universal"
      "((and (= single-seg 1) (or (> fcs-val max-win) (> fcs-val 4026531840)))\n              (meta-fail meta -5))"
      "((and (= single-seg 1) (or (> fcs-val max-win) (> fcs-val 4026531840)))\n              (meta-fail meta -4))")
    ("Z58_hdr_fseen_drop_ss" "zstd_header_success_metadata_universal"
      "(fseen (+ (+ (* single-seg 2) (* has-cksum 4)) (* has-dict 8)))"
      "(fseen (+ (+ (* single-seg 0) (* has-cksum 4)) (* has-dict 8)))")
    ("Z59_hdr_fseen_drop_cksum" "zstd_header_success_metadata_universal"
      "(fseen (+ (+ (* single-seg 2) (* has-cksum 4)) (* has-dict 8)))"
      "(fseen (+ (+ (* single-seg 2) (* has-cksum 0)) (* has-dict 8)))")
    ("Z60_hdr_fseen_drop_dict" "zstd_header_success_metadata_universal"
      "(fseen (+ (+ (* single-seg 2) (* has-cksum 4)) (* has-dict 8)))"
      "(fseen (+ (+ (* single-seg 2) (* has-cksum 4)) (* has-dict 0)))")
    ("Z61_hdr_meta_has_dict_0" "zstd_header_success_metadata_universal"
      "(meta-write meta hdr-end win-raw has-fcs fcs-val has-cksum\n                          has-dict 0 0 hdr-end fseen)"
      "(meta-write meta hdr-end win-raw has-fcs fcs-val has-cksum\n                          0 0 0 hdr-end fseen)")
    ("Z62_bh_wire_rle_2" "zstd_block_header_helpers_and_step_err_universal"
      "(if (= (bh-type bh) 1) 1 (/ bh 8))" "(if (= (bh-type bh) 1) 2 (/ bh 8))")
    ("Z63_bh_regen_include_comp" "zstd_block_header_helpers_and_step_err_universal"
      "(if (< (bh-type bh) 2) (/ bh 8) 0)" "(if (<= (bh-type bh) 2) (/ bh 8) 0)")
    ("Z64_bstep_resv_err_neg7" "zstd_block_header_helpers_and_step_err_universal" "((= btype 3) -6)" "((= btype 3) -7)")
    ("Z65_bstep_forbid_comp_ignore" "zstd_block_header_helpers_and_step_err_universal"
      "((and (= btype 2) (flag-set? flags 8)) -10)" "((and (= btype 2) nil) -10)")
    ("Z66_bstep_forbid_comp_err_neg6" "zstd_block_header_helpers_and_step_err_universal"
      "((and (= btype 2) (flag-set? flags 8)) -10)" "((and (= btype 2) (flag-set? flags 8)) -6)")
    ("Z67_bstep_bmax_off_by_one" "zstd_block_header_helpers_and_step_err_universal"
      "((> bsize bmax) -6)" "((> bsize (+ bmax 1)) -6)")
    ("Z68_bstep_raw_rle_cap_off_by_one" "zstd_block_header_helpers_and_step_err_universal"
      "((and (< btype 2) (> bsize (- max-fcs raw-rle))) -8)" "((and (< btype 2) (> bsize (+ (- max-fcs raw-rle) 1))) -8)")
    ("Z69_bstep_raw_rle_cap_err_neg6" "zstd_block_header_helpers_and_step_err_universal"
      "((and (< btype 2) (> bsize (- max-fcs raw-rle))) -8)" "((and (< btype 2) (> bsize (- max-fcs raw-rle))) -6)")
    ("Z70_scan_trunc_bh_lt2" "zstd_scan_blocks_truncation_and_max_blocks_universal"
      "((< (- end cur) 3) (meta-fail meta -6))" "((< (- end cur) 2) (meta-fail meta -6))")
    ("Z71_scan_trunc_bh_err_neg7" "zstd_scan_blocks_truncation_and_max_blocks_universal"
      "((< (- end cur) 3) (meta-fail meta -6))" "((< (- end cur) 3) (meta-fail meta -7))")
    ("Z72_scan_max_blocks_off_by_one" "zstd_scan_blocks_truncation_and_max_blocks_universal"
      "((>= bcount max-blocks) (meta-fail meta -7))" "((> bcount max-blocks) (meta-fail meta -7))")
    ("Z73_scan_max_blocks_err_neg6" "zstd_scan_blocks_truncation_and_max_blocks_universal"
      "((>= bcount max-blocks) (meta-fail meta -7))" "((>= bcount max-blocks) (meta-fail meta -6))")
    ("Z74_scan_missing_last_err_neg7" "zstd_scan_blocks_continuation_and_missing_last_universal"
      "((>= next-cur end) (meta-fail meta -6))" "((>= next-cur end) (meta-fail meta -7))")
    ("Z75_scan_bcount_no_inc" "zstd_scan_blocks_continuation_and_missing_last_universal" "(nb (+ bcount 1))" "(nb bcount)")
    ("Z76_scan_saw_comp_drop" "zstd_scan_blocks_continuation_and_missing_last_universal"
      "(sc (or saw-comp (= (bh-type bh) 2)))" "(sc saw-comp)")
    ("Z77_scan_saw_rr_drop" "zstd_scan_blocks_continuation_and_missing_last_universal"
      "(sr (or saw-rr (< (bh-type bh) 2)))" "(sr saw-rr)")
    ("Z78_finish_fcs_mismatch_ignore" "zstd_finish_frame_fcs_checksum_and_trailing_universal"
      "((and (= has-fcs 1) (or (> raw-rle fcs) (and (not saw-comp) (< raw-rle fcs))))\n         (meta-fail meta -8))"
      "((and (= has-fcs 1) (or nil (and (not saw-comp) (< raw-rle fcs))))\n         (meta-fail meta -8))")
    ("Z79_finish_fcs_mismatch_err_neg6" "zstd_finish_frame_fcs_checksum_and_trailing_universal"
      "((and (= has-fcs 1) (or (> raw-rle fcs) (and (not saw-comp) (< raw-rle fcs))))\n         (meta-fail meta -8))"
      "((and (= has-fcs 1) (or (> raw-rle fcs) (and (not saw-comp) (< raw-rle fcs))))\n         (meta-fail meta -6))")
    ("Z80_finish_cksum_trunc_lt3" "zstd_finish_frame_fcs_checksum_and_trailing_universal"
      "((and (= has-cksum 1) (< (- end after-blocks) 4))" "((and (= has-cksum 1) (< (- end after-blocks) 3))")
    ("Z81_finish_cksum_frame_end_plus3" "zstd_finish_frame_fcs_checksum_and_trailing_universal"
      "(frame-end (if (= has-cksum 1) (+ after-blocks 4) after-blocks))"
      "(frame-end (if (= has-cksum 1) (+ after-blocks 3) after-blocks))")
    ("Z82_finish_trailing_ignore" "zstd_finish_frame_fcs_checksum_and_trailing_universal"
      "(if (and (< frame-end end) (not (flag-set? flags 1)))\n             (meta-fail meta -11)"
      "(if (and (< frame-end end) nil)\n             (meta-fail meta -11)")
    ("Z83_finish_trailing_err_neg6" "zstd_finish_frame_fcs_checksum_and_trailing_universal"
      "(if (and (< frame-end end) (not (flag-set? flags 1)))\n             (meta-fail meta -11)"
      "(if (and (< frame-end end) (not (flag-set? flags 1)))\n             (meta-fail meta -6)")
    ("Z84_skip_forbid_ignore" "zstd_skippable_frame_policy_and_bounds_universal"
      "((flag-set? flags 4) (meta-fail meta -9))" "(nil (meta-fail meta -9))")
    ("Z85_skip_forbid_err_neg4" "zstd_skippable_frame_policy_and_bounds_universal"
      "((flag-set? flags 4) (meta-fail meta -9))" "((flag-set? flags 4) (meta-fail meta -4))")
    ("Z86_skip_trunc_lt9" "zstd_skippable_frame_policy_and_bounds_universal"
      "((< (- end pos) 8) (meta-fail meta -9))" "((< (- end pos) 9) (meta-fail meta -9))")
    ("Z87_skip_over_avail_err_neg6" "zstd_skippable_frame_policy_and_bounds_universal"
      "(if (> skip-sz avail)\n           (meta-fail meta -9)" "(if (> skip-sz avail)\n           (meta-fail meta -6)")
    ("Z88_skip_trailing_err_neg9" "zstd_skippable_frame_policy_and_bounds_universal"
      "(if (and (< next-pos end) (not (flag-set? flags 1)))\n               (meta-fail meta -11)"
      "(if (and (< next-pos end) (not (flag-set? flags 1)))\n               (meta-fail meta -9)")
    ("Z89_valid_p_allow_neg1" "zstd_validate_error_hygiene_and_valid_iff_universal"
      "(> (zstd-validate buf pos end flags max-window-bytes max-content-size max-blocks) 0)"
      "(> (zstd-validate buf pos end flags max-window-bytes max-content-size max-blocks) -2)")
    ("Z90_validate_hdr_err_swallow" "zstd_validate_error_hygiene_and_valid_iff_universal"
      "(if (or (< hdr-end 0) (> hdr-end end))\n           m1" "(if (or (< hdr-end -100) (> hdr-end end))\n           m1")
    ("Z91_enc_size_allow_neg1" "zstd_encode_raw_size_and_check_universal"
      "(if (or (< src-len 0) (> src-len 4026531840))" "(if (or (< src-len -1) (> src-len 4026531840))")
    ("Z92_enc_size_fcs1_thresh_254" "zstd_encode_raw_size_and_check_universal"
      "(let ((fcs-bytes (cond ((<= src-len 255) 1) ((<= src-len 65791) 2) (t 4)))"
      "(let ((fcs-bytes (cond ((<= src-len 254) 1) ((<= src-len 65791) 2) (t 4)))")
    ("Z93_enc_size_fcs2_thresh_65790" "zstd_encode_raw_size_and_check_universal"
      "(let ((fcs-bytes (cond ((<= src-len 255) 1) ((<= src-len 65791) 2) (t 4)))"
      "(let ((fcs-bytes (cond ((<= src-len 255) 1) ((<= src-len 65790) 2) (t 4)))")
    ("Z94_enc_check_wp_neg1" "zstd_encode_raw_size_and_check_universal"
      "((or (< sz 0) (< dst-len 0) (< wp 0) (> wp dst-len)) -1)" "((or (< sz 0) (< dst-len 0) (< wp -1) (> wp dst-len)) -1)")
    ("Z95_enc_check_short_err_neg1" "zstd_encode_raw_size_and_check_universal"
      "((< (- dst-len wp) sz) -12)" "((< (- dst-len wp) sz) -1)")
    ("Z96_enc_into_touch_dst_on_err" "zstd_encode_raw_into_reject_untouched_universal"
      "(if (or (not (check-span (u8-vec-len src) src-off src-len))\n            (< (zstd-encode-raw-check src-len (u8-vec-len dst) wp) 0))\n      dst"
      "(if (or (not (check-span (u8-vec-len src) src-off src-len))\n            (< (zstd-encode-raw-check src-len (u8-vec-len dst) wp) 0))\n      (put-u8 dst 0 0)")
    ("Z97_enc_hdr_fhd_33" "witness_zstd_encode_raw_roundtrip"
      "(put-u8 (put-u8 d0 (+ wp 4) 32) (+ wp 5) src-len)" "(put-u8 (put-u8 d0 (+ wp 4) 33) (+ wp 5) src-len)")
    ("Z98_get_le24_mid_255" "witness_zstd_multiblock_raw_rle_fcs256_valid"
      "(+ (+ (get-u8 buf p) (* (get-u8 buf (+ p 1)) 256))\n       (* (get-u8 buf (+ p 2)) 65536))"
      "(+ (+ (get-u8 buf p) (* (get-u8 buf (+ p 1)) 255))\n       (* (get-u8 buf (+ p 2)) 65536))")
    ("Z99_flag_bit8_invert" "witness_zstd_compressed_window_checksum_valid_and_forbid"
      "(8 (= (mod (/ flags 8) 2) 1))" "(8 (= (mod (/ flags 8) 2) 0))")
    ("Z100_flag_bit4_invert" "witness_zstd_skippable_valid_and_forbid"
      "(4 (= (mod (/ flags 4) 2) 1))" "(4 (= (mod (/ flags 4) 2) 0))"))))
