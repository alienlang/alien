(suite
  (name "bzip2_checked")
  (source "lib/checked_mods/bzip2_checked.aln")
  (roots-file "bench/verify/bzip2_checked/bzip2_roots.txt")
  (roots-module "Bzip2CheckedExtracted")
  (extracted-mod "Bzip2CheckedExtracted")
  (extract-args ("--import-prelude" "--typed"))
  (proof-file "bench/verify/bzip2_checked/Bzip2CheckedProof.lean")
  (mutants (
    ("B01_flags_allow_8" "bzip2_flags_valid_iff_universal" "(and (>= flags 0) (<= flags 7))" "(and (>= flags 0) (<= flags 8))")
    ("B02_flags_reject_0" "bzip2_flags_valid_iff_universal" "(and (>= flags 0) (<= flags 7))" "(and (>= flags 1) (<= flags 7))")
    ("B03_flag_bit1_inv" "bzip2_flags_valid_iff_universal" "(1 (= (mod flags 2) 1))" "(1 (= (mod flags 2) 0))")
    ("B04_flag_bit2_inv" "bzip2_flags_valid_iff_universal" "(2 (= (mod (/ flags 2) 2) 1))" "(2 (= (mod (/ flags 2) 2) 0))")
    ("B05_flag_bit4_inv" "bzip2_flags_valid_iff_universal" "(4 (= (mod (/ flags 4) 2) 1))" "(4 (= (mod (/ flags 4) 2) 0))")
    ("B06_magic_min_15" "bzip2_has_magic_iff_universal" "(< (- end pos) 14)" "(< (- end pos) 15)")
    ("B07_magic_min_13" "bzip2_has_magic_iff_universal" "(< (- end pos) 14)" "(< (- end pos) 13)")
    ("B08_magic_b0_67" "bzip2_has_magic_iff_universal" "(= (get-u8 buf pos) 66)" "(= (get-u8 buf pos) 67)")
    ("B09_magic_b1_91" "bzip2_has_magic_iff_universal" "(= (get-u8 buf (+ pos 1)) 90)" "(= (get-u8 buf (+ pos 1)) 91)")
    ("B10_magic_b2_105" "bzip2_has_magic_iff_universal" "(= (get-u8 buf (+ pos 2)) 104)" "(= (get-u8 buf (+ pos 2)) 105)")
    ("B11_meta_new_init0" "bzip2_meta_new_and_rc_universal" "(i64-vec-make 10 -1)" "(i64-vec-make 10 0)")
    ("B12_meta_new_len9" "witness_encode_empty_level1_roundtrip" "(i64-vec-make 10 -1)" "(i64-vec-make 9 -1)")
    ("B13_meta_rc_min11" "bzip2_meta_new_and_rc_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 11) -1 (get-i64 meta 0))")
    ("B14_meta_rc_short_neg2" "bzip2_meta_new_and_rc_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 10) -2 (get-i64 meta 0))")
    ("B15_short_meta_untouched" "bzip2_clear_short_meta_universal"
      "((< (i64-vec-len meta) 10) (clear-short-meta meta))" "((< (i64-vec-len meta) 10) meta)")
    ("B16_bounds_pos_gt0" "witness_empty_stream_level9_accepted"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (> pos 0) (<= pos end) (<= end n))")
    ("B17_meta_fail_slot1_0" "bzip2_meta_fail_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err 0 -1 -1 -1 -1 -1 -1 -1 -1)")
    ("B18_meta_fail_slot9_0" "bzip2_meta_fail_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 0)")
    ("B19_crc32_bad_span_neg2" "bzip2_crc32_empty_and_bad_args_universal"
      "(if (not (check-span (u8-vec-len buf) pos clen))\n      -1" "(if (not (check-span (u8-vec-len buf) pos clen))\n      -2")
    ("B20_crc32_init_0" "bzip2_crc32_empty_and_bad_args_universal"
      "(crc32-loop buf pos (+ pos clen) 4294967295 clen)" "(crc32-loop buf pos (+ pos clen) 0 clen)")
    ("B21_crc32_no_final_xor" "bzip2_crc32_empty_and_bad_args_universal" "((>= i end) (fxxor c 4294967295))" "((>= i end) c)")
    ("B22_crc32_m0_corrupt" "bzip2_crc32_step_exact_universal"
      "(m0 (fxand (fx- 0 (fxand x 1)) 79764919))" "(m0 (fxand (fx- 0 (fxand x 1)) 79764918))")
    ("B23_crc32_m1_corrupt" "bzip2_crc32_step_exact_universal"
      "(m1 (fxand (fx- 0 (fxand (fxshr x 1) 1)) 159529838))" "(m1 (fxand (fx- 0 (fxand (fxshr x 1) 1)) 159529839))")
    ("B24_crc32_m6_corrupt" "bzip2_crc32_step_exact_universal"
      "(m6 (fxand (fx- 0 (fxand (fxshr x 6) 1)) 881225847))" "(m6 (fxand (fx- 0 (fxand (fxshr x 6) 1)) 881225846))")
    ("B25_crc32_m7_corrupt" "witness_crc32_123456789"
      "(m7 (fxand (fx- 0 (fxshr x 7)) 1762451694))" "(m7 (fxand (fx- 0 (fxshr x 7)) 1762451695))")
    ("B26_short_meta_lt9" "bzip2_clear_short_meta_universal"
      "((< (i64-vec-len meta) 10) (clear-short-meta meta))" "((< (i64-vec-len meta) 9) (clear-short-meta meta))")
    ("B27_max_level_lt2" "bzip2_validate_bad_args_universal" "(< max-level 1) (> max-level 9)" "(< max-level 2) (> max-level 9)")
    ("B28_max_level_gt8" "bzip2_validate_bad_args_universal" "(< max-level 1) (> max-level 9)" "(< max-level 1) (> max-level 8)")
    ("B29_max_sel_lt2" "bzip2_validate_bad_args_universal"
      "(< max-selectors 1) (> max-selectors 18002)" "(< max-selectors 2) (> max-selectors 18002)")
    ("B30_max_sel_gt18001" "bzip2_validate_bad_args_universal"
      "(< max-selectors 1) (> max-selectors 18002)" "(< max-selectors 1) (> max-selectors 18001)")
    ("B31_max_grp_lt3" "bzip2_validate_bad_args_universal" "(< max-groups 2) (> max-groups 6)" "(< max-groups 3) (> max-groups 6)")
    ("B32_max_grp_gt5" "bzip2_validate_bad_args_universal" "(< max-groups 2) (> max-groups 6)" "(< max-groups 2) (> max-groups 5)")
    ("B33_max_buf_le0" "bzip2_validate_bad_magic_and_level_universal" "(< max-buf-bytes 0)" "(<= max-buf-bytes 0)")
    ("B34_bad_args_neg2" "bzip2_validate_bad_args_universal" "(meta-fail meta -1)" "(meta-fail meta -2)")
    ("B35_bad_magic_neg3" "bzip2_validate_bad_magic_and_level_universal"
      "((not (bzip2-has-magic? buf pos end)) (meta-fail meta -2))" "((not (bzip2-has-magic? buf pos end)) (meta-fail meta -3))")
    ("B36_lv_reject_1" "bzip2_validate_bad_magic_and_level_universal"
      "((or (< lv-byte 49) (> lv-byte 57)) (meta-fail meta -3))" "((or (< lv-byte 50) (> lv-byte 57)) (meta-fail meta -3))")
    ("B37_lv_reject_9" "bzip2_validate_bad_magic_and_level_universal"
      "((or (< lv-byte 49) (> lv-byte 57)) (meta-fail meta -3))" "((or (< lv-byte 49) (> lv-byte 56)) (meta-fail meta -3))")
    ("B38_lv_bad_neg4" "bzip2_validate_bad_magic_and_level_universal"
      "((or (< lv-byte 49) (> lv-byte 57)) (meta-fail meta -3))" "((or (< lv-byte 49) (> lv-byte 57)) (meta-fail meta -4))")
    ("B39_lv_ge_max" "bzip2_validate_bad_magic_and_level_universal"
      "((> (- lv-byte 48) max-level) (meta-fail meta -3))" "((>= (- lv-byte 48) max-level) (meta-fail meta -3))")
    ("B40_lv_max_neg6" "bzip2_validate_bad_magic_and_level_universal"
      "((> (- lv-byte 48) max-level) (meta-fail meta -3))" "((> (- lv-byte 48) max-level) (meta-fail meta -6))")
    ("B41_buf_ge_max" "bzip2_validate_bad_magic_and_level_universal"
      "((> (- end pos) max-buf-bytes) (meta-fail meta -9))" "((>= (- end pos) max-buf-bytes) (meta-fail meta -9))")
    ("B42_buf_max_neg2" "bzip2_validate_bad_magic_and_level_universal"
      "((> (- end pos) max-buf-bytes) (meta-fail meta -9))" "((> (- end pos) max-buf-bytes) (meta-fail meta -2))")
    ("B43_unk_magic_neg5" "bzip2_validate_bad_magic_and_level_universal"
      "(t (meta-fail meta -4)))))))" "(t (meta-fail meta -5)))))))")
    ("B44_forbid_empty_neg5" "bzip2_empty_stream_errors_universal"
      "((flag-set? flags 4) (meta-fail meta -7))" "((flag-set? flags 4) (meta-fail meta -5))")
    ("B45_empty_crc_neg10" "bzip2_empty_stream_errors_universal"
      "((not (= crc 0)) (meta-fail meta -5))" "((not (= crc 0)) (meta-fail meta -10))")
    ("B46_empty_trail_neg5" "bzip2_empty_stream_errors_universal"
      "((and (< (+ pos 14) end) (not (flag-set? flags 1))) (meta-fail meta -11))"
      "((and (< (+ pos 14) end) (not (flag-set? flags 1))) (meta-fail meta -5))")
    ("B47_empty_kind_1" "bzip2_empty_stream_accept_universal"
      "(meta-write meta (+ pos 14) 0 level 0 0 0 0 0 0 14)" "(meta-write meta (+ pos 14) 1 level 0 0 0 0 0 0 14)")
    ("B48_empty_hdr_10" "bzip2_empty_stream_accept_universal"
      "(meta-write meta (+ pos 14) 0 level 0 0 0 0 0 0 14)" "(meta-write meta (+ pos 14) 0 level 0 0 0 0 0 0 10)")
    ("B49_empty_next_end" "bzip2_empty_stream_accept_universal"
      "(meta-write meta (+ pos 14) 0 level 0 0 0 0 0 0 14)" "(meta-write meta end 0 level 0 0 0 0 0 0 14)")
    ("B50_eos_magic_b5" "witness_empty_stream_level9_accepted" "(= (get-u8 buf (+ p 5)) 144)" "(= (get-u8 buf (+ p 5)) 145)")
    ("B51_blk_trunc_19" "bzip2_block_header_trunc_rand_origptr_universal" "(< (- end pos) 18)" "(< (- end pos) 19)")
    ("B52_blk_trunc_neg2" "bzip2_block_header_trunc_rand_origptr_universal"
      "(if (< (- end pos) 18)\n      (meta-fail meta -4)" "(if (< (- end pos) 18)\n      (meta-fail meta -2)")
    ("B53_blk_rand_neg7" "bzip2_block_header_trunc_rand_origptr_universal"
      "((and (= rand 1) (flag-set? flags 2)) (meta-fail meta -6))" "((and (= rand 1) (flag-set? flags 2)) (meta-fail meta -7))")
    ("B54_blk_orig_gt" "bzip2_block_header_trunc_rand_origptr_universal"
      "((>= orig (* level 100000)) (meta-fail meta -6))" "((> orig (* level 100000)) (meta-fail meta -6))")
    ("B55_blk_orig_neg8" "bzip2_block_header_trunc_rand_origptr_universal"
      "((>= orig (* level 100000)) (meta-fail meta -6))" "((>= orig (* level 100000)) (meta-fail meta -8))")
    ("B56_blk_orig_23bits" "bzip2_block_header_trunc_rand_origptr_universal"
      "(orig (read-bits buf pos end 113 24))" "(orig (read-bits buf pos end 113 23))")
    ("B57_bm_init_cnt1" "bzip2_block_bitmap_error_universal"
      "(let ((r (scan-bitmap-loop buf pos end (+ bp 16) mask16 0 16)))"
      "(let ((r (scan-bitmap-loop buf pos end (+ bp 16) mask16 1 16)))")
    ("B58_bm_err_neg8" "bzip2_block_bitmap_error_universal"
      "(if (< bm 0)\n               (meta-fail meta -7)" "(if (< bm 0)\n               (meta-fail meta -8)")
    ("B59_bm_off_138" "bzip2_block_bitmap_error_universal"
      "(let ((bm (parse-bitmap buf pos end 137)))" "(let ((bm (parse-bitmap buf pos end 138)))")
    ("B60_ng_allow_1" "bzip2_huffman_groups_and_selectors_errors_universal"
      "((or (< n-groups 2) (> n-groups 6) (> n-groups max-groups)) (meta-fail meta -8))"
      "((or (< n-groups 1) (> n-groups 6) (> n-groups max-groups)) (meta-fail meta -8))")
    ("B61_ng_reject_2" "bzip2_huffman_groups_and_selectors_errors_universal"
      "((or (< n-groups 2) (> n-groups 6) (> n-groups max-groups)) (meta-fail meta -8))"
      "((or (< n-groups 3) (> n-groups 6) (> n-groups max-groups)) (meta-fail meta -8))")
    ("B62_ng_ignore_cap" "bzip2_huffman_groups_and_selectors_errors_universal"
      "((or (< n-groups 2) (> n-groups 6) (> n-groups max-groups)) (meta-fail meta -8))"
      "((or (< n-groups 2) (> n-groups 6)) (meta-fail meta -8))")
    ("B63_ng_err_neg7" "bzip2_huffman_groups_and_selectors_errors_universal"
      "((or (< n-groups 2) (> n-groups 6) (> n-groups max-groups)) (meta-fail meta -8))"
      "((or (< n-groups 2) (> n-groups 6) (> n-groups max-groups)) (meta-fail meta -7))")
    ("B64_ns_allow_0" "bzip2_huffman_groups_and_selectors_errors_universal"
      "((or (< n-selectors 1) (> n-selectors 18002) (> n-selectors max-selectors)) (meta-fail meta -8))"
      "((or (< n-selectors 0) (> n-selectors 18002) (> n-selectors max-selectors)) (meta-fail meta -8))")
    ("B65_ns_reject_1" "bzip2_huffman_groups_and_selectors_errors_universal"
      "((or (< n-selectors 1) (> n-selectors 18002) (> n-selectors max-selectors)) (meta-fail meta -8))"
      "((or (< n-selectors 2) (> n-selectors 18002) (> n-selectors max-selectors)) (meta-fail meta -8))")
    ("B66_ns_ignore_cap" "bzip2_huffman_groups_and_selectors_errors_universal"
      "((or (< n-selectors 1) (> n-selectors 18002) (> n-selectors max-selectors)) (meta-fail meta -8))"
      "((or (< n-selectors 1) (> n-selectors 18002)) (meta-fail meta -8))")
    ("B67_ns_err_neg9" "bzip2_huffman_groups_and_selectors_errors_universal"
      "((or (< n-selectors 1) (> n-selectors 18002) (> n-selectors max-selectors)) (meta-fail meta -8))"
      "((or (< n-selectors 1) (> n-selectors 18002) (> n-selectors max-selectors)) (meta-fail meta -9))")
    ("B68_unary_tight" "bzip2_huffman_groups_and_selectors_errors_universal"
      "((>= (+ ones 1) n-groups) -1)" "((>= (+ ones 2) n-groups) -1)")
    ("B69_sel_err_neg9" "bzip2_huffman_groups_and_selectors_errors_universal"
      "(if (< bp1 0)\n             (meta-fail meta -8)" "(if (< bp1 0)\n             (meta-fail meta -9)")
    ("B70_delta_max_19" "bzip2_huffman_delta_and_headroom_universal"
      "((or (< curr 1) (> curr 20)) -1)" "((or (< curr 1) (> curr 19)) -1)")
    ("B71_delta_min_0" "bzip2_huffman_delta_and_headroom_universal"
      "((or (< curr 1) (> curr 20)) -1)" "((or (< curr 0) (> curr 20)) -1)")
    ("B72_delta_max_21" "bzip2_huffman_delta_and_headroom_universal"
      "((or (< curr 1) (> curr 20)) -1)" "((or (< curr 1) (> curr 21)) -1)")
    ("B73_delta_err_neg9" "bzip2_huffman_delta_and_headroom_universal"
      "(if (< bp2 0)\n                 (meta-fail meta -8)" "(if (< bp2 0)\n                 (meta-fail meta -9)")
    ("B74_headroom_9" "bzip2_huffman_delta_and_headroom_universal"
      "(if (or (< avail 10) (< (- avail 10) hdr-bytes))\n                     (meta-fail meta -9)"
      "(if (or (< avail 10) (< (- avail 9) hdr-bytes))\n                     (meta-fail meta -9)")
    ("B75_headroom_neg8" "bzip2_huffman_delta_and_headroom_universal"
      "(if (or (< avail 10) (< (- avail 10) hdr-bytes))\n                     (meta-fail meta -9)"
      "(if (or (< avail 10) (< (- avail 10) hdr-bytes))\n                     (meta-fail meta -8)")
    ("B76_enc_size_15" "bzip2_encode_empty_size_and_check_universal"
      "(def bzip2-encode-empty-size () -> i64 14)" "(def bzip2-encode-empty-size () -> i64 15)")
    ("B77_enc_lv_lt2" "bzip2_encode_empty_size_and_check_universal"
      "((or (< level 1) (> level 9) (< dst-len 0) (< wp 0) (> wp dst-len)) -1)"
      "((or (< level 2) (> level 9) (< dst-len 0) (< wp 0) (> wp dst-len)) -1)")
    ("B78_enc_lv_gt8" "bzip2_encode_empty_size_and_check_universal"
      "((or (< level 1) (> level 9) (< dst-len 0) (< wp 0) (> wp dst-len)) -1)"
      "((or (< level 1) (> level 8) (< dst-len 0) (< wp 0) (> wp dst-len)) -1)")
    ("B79_enc_cap_15" "bzip2_encode_empty_size_and_check_universal" "((< (- dst-len wp) 14) -12)" "((< (- dst-len wp) 15) -12)")
    ("B80_enc_cap_13" "bzip2_encode_empty_size_and_check_universal" "((< (- dst-len wp) 14) -12)" "((< (- dst-len wp) 13) -12)")
    ("B81_enc_cap_neg1" "bzip2_encode_empty_size_and_check_universal" "((< (- dst-len wp) 14) -12)" "((< (- dst-len wp) 14) -1)")
    ("B82_enc_touch_on_err" "bzip2_encode_empty_into_error_untouched_universal"
      "(if (< (bzip2-encode-empty-check level (u8-vec-len dst) wp) 0)\n      dst"
      "(if (< (bzip2-encode-empty-check level (u8-vec-len dst) wp) 0)\n      (put-u8 dst 0 0)")
    ("B83_enc_magic_67" "bzip2_encode_empty_into_roundtrip_universal"
      "(put-u8 (put-u8 (put-u8 (put-u8 dst wp 66) (+ wp 1) 90) (+ wp 2) 104)"
      "(put-u8 (put-u8 (put-u8 (put-u8 dst wp 67) (+ wp 1) 90) (+ wp 2) 104)")
    ("B84_enc_lv_off49" "bzip2_encode_empty_into_roundtrip_universal" "(+ wp 3) (+ 48 level)" "(+ wp 3) (+ 49 level)")
    ("B85_enc_eos_b0" "bzip2_encode_empty_into_roundtrip_universal" "(+ wp 4) 23" "(+ wp 4) 24")
    ("B86_enc_eos_b5" "bzip2_encode_empty_into_roundtrip_universal" "(+ wp 9) 144" "(+ wp 9) 145")
    ("B87_enc_crc_b3" "bzip2_encode_empty_into_roundtrip_universal" "(+ wp 13) 0" "(+ wp 13) 1")
    ("B88_enc_crc_b0" "bzip2_encode_empty_into_roundtrip_universal" "(+ wp 10) 0" "(+ wp 10) 1")
    ("B89_err_msg_neg1" "bzip2_err_msg_and_wrappers_universal"
      "(-1 \"bzip2: bad args, bounds, flags, caps, or undersized meta\")" "(-1 \"\")")
    ("B90_err_msg_neg2" "bzip2_err_msg_and_wrappers_universal"
      "(-2 \"bzip2: truncated (< 14 B) or invalid BZh magic\")" "(-2 \"\")")
    ("B91_err_msg_neg6" "bzip2_err_msg_and_wrappers_universal"
      "(-6 \"bzip2: invalid blockRandomised flag or origPtr >= level * 100000\")" "(-6 \"\")")
    ("B92_err_msg_neg8" "bzip2_err_msg_and_wrappers_universal"
      "(-8 \"bzip2: invalid Huffman groups, selectors, or delta bit-length table\")" "(-8 \"\")")
    ("B93_err_msg_neg12" "bzip2_err_msg_and_wrappers_universal" "(-12 \"bzip2: destination buffer too small\")" "(-12 \"\")")
    ("B94_valid_ge_neg1" "bzip2_err_msg_and_wrappers_universal"
      "(> (bzip2-validate buf pos end flags max-level max-selectors\n                       max-groups max-buf-bytes)\n       0)"
      "(>= (bzip2-validate buf pos end flags max-level max-selectors\n                       max-groups max-buf-bytes)\n       -1)")
    ("B95_blk_kind_0" "witness_compressed_block_accepted"
      "(meta-write meta end 1 level crc rand orig\n                                 n-in-use n-groups n-selectors hdr-bytes)"
      "(meta-write meta end 0 level crc rand orig\n                                 n-in-use n-groups n-selectors hdr-bytes)")
    ("B96_blk_hdr_plus1" "witness_compressed_block_accepted"
      "(meta-write meta end 1 level crc rand orig\n                                 n-in-use n-groups n-selectors hdr-bytes)"
      "(meta-write meta end 1 level crc rand orig\n                                 n-in-use n-groups n-selectors (+ hdr-bytes 1))")
    ("B97_blk_ninuse_plus1" "witness_compressed_block_accepted"
      "(meta-write meta end 1 level crc rand orig\n                                 n-in-use n-groups n-selectors hdr-bytes)"
      "(meta-write meta end 1 level crc rand orig\n                                 (+ n-in-use 1) n-groups n-selectors hdr-bytes)")
    ("B98_blk_ng_plus1" "witness_compressed_block_accepted"
      "(meta-write meta end 1 level crc rand orig\n                                 n-in-use n-groups n-selectors hdr-bytes)"
      "(meta-write meta end 1 level crc rand orig\n                                 n-in-use (+ n-groups 1) n-selectors hdr-bytes)")
    ("B99_blk_ns_plus1" "witness_compressed_block_accepted"
      "(meta-write meta end 1 level crc rand orig\n                                 n-in-use n-groups n-selectors hdr-bytes)"
      "(meta-write meta end 1 level crc rand orig\n                                 n-in-use n-groups (+ n-selectors 1) hdr-bytes)")
    ("B100_blk_magic_b5" "witness_compressed_block_anti_cve_rejections" "(= (get-u8 buf (+ p 5)) 89)" "(= (get-u8 buf (+ p 5)) 88)"))))
