(suite
  (name "lz4_checked")
  (source "lib/checked_mods/lz4_checked.aln")
  (roots-file "bench/verify/lz4_checked/lz4_roots.txt")
  (roots-module "Lz4CheckedExtracted")
  (extracted-mod "Lz4CheckedExtracted")
  (extract-args ("--import-prelude" "--typed"))
  (proof-file "bench/verify/lz4_checked/Lz4CheckedProof.lean")
  (mutants (
    ("M01_flags_allow_neg1" "lz4_flags_and_bounds_exact_universal"
      "(and (>= flags 0) (<= flags 7))" "(and (>= flags -1) (<= flags 7))")
    ("M02_flags_allow_8" "lz4_flags_and_bounds_exact_universal" "(and (>= flags 0) (<= flags 7))" "(and (>= flags 0) (<= flags 8))")
    ("M03_flag_bit1_invert" "lz4_flags_and_bounds_exact_universal" "(1 (= (mod flags 2) 1))" "(1 (= (mod flags 2) 0))")
    ("M04_flag_bit2_invert" "lz4_flags_and_bounds_exact_universal" "(2 (= (mod (/ flags 2) 2) 1))" "(2 (= (mod (/ flags 2) 2) 0))")
    ("M05_flag_bit4_invert" "lz4_flags_and_bounds_exact_universal" "(4 (= (mod (/ flags 4) 2) 1))" "(4 (= (mod (/ flags 4) 2) 0))")
    ("M06_check_bounds_pos_neg1" "lz4_flags_and_bounds_exact_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos -1) (<= pos end) (<= end n))")
    ("M07_meta_new_len_9" "lz4_meta_undersized_and_reuse_hygiene_universal" "(i64-vec-make 10 -1)" "(i64-vec-make 9 -1)")
    ("M08_meta_new_init_0" "lz4_meta_undersized_and_reuse_hygiene_universal" "(i64-vec-make 10 -1)" "(i64-vec-make 10 0)")
    ("M09_meta_rc_short_ret_0" "lz4_meta_undersized_and_reuse_hygiene_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 10) 0 (get-i64 meta 0))")
    ("M10_meta_rc_thresh_9" "lz4_meta_undersized_and_reuse_hygiene_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 9) -1 (get-i64 meta 0))")
    ("M11_meta_fail_stale_slot5" "lz4_meta_undersized_and_reuse_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 -1 0 -1 -1 -1 -1)")
    ("M12_meta_fail_stale_slot1" "lz4_meta_undersized_and_reuse_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err 0 -1 -1 -1 -1 -1 -1 -1 -1)")
    ("M13_meta_fail_stale_slot9" "lz4_meta_undersized_and_reuse_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 0)")
    ("M14_val_max_out_neg1" "lz4_validate_bad_args_and_magic_universal"
      "(< max-output-bytes 0) (< max-blocks 0))" "(< max-output-bytes -1) (< max-blocks 0))")
    ("M15_val_max_blks_neg1" "lz4_validate_bad_args_and_magic_universal"
      "(< max-output-bytes 0) (< max-blocks 0))" "(< max-output-bytes 0) (< max-blocks -1))")
    ("M16_val_min_len_3" "lz4_validate_bad_args_and_magic_universal"
      "((< (- end pos) 4) (meta-fail meta -2))" "((< (- end pos) 3) (meta-fail meta -2))")
    ("M17_val_std_magic_corrupt" "lz4_validate_bad_args_and_magic_universal" "((= magic 407708164)" "((= magic 407708165)")
    ("M18_val_skip_magic_corrupt" "lz4_validate_bad_args_and_magic_universal"
      "((= (fxand magic 4294967280) 407710288)" "((= (fxand magic 4294967280) 407710272)")
    ("M19_val_bad_magic_err_neg3" "lz4_validate_bad_args_and_magic_universal"
      "(t (meta-fail meta -2)))))))" "(t (meta-fail meta -3)))))))")
    ("M20_std_hdr_min_6" "lz4_validate_bad_args_and_magic_universal"
      "(if (< (- end pos) 7)\n      (meta-fail meta -2)" "(if (< (- end pos) 6)\n      (meta-fail meta -2)")
    ("M21_bd_reserved_mask" "lz4_flg_bd_header_rules_universal" "(if (not (= (fxand bd 143) 0))" "(if (not (= (fxand bd 15) 0))")
    ("M22_bd_id4_65535" "lz4_flg_bd_header_rules_universal" "(4 65536)" "(4 65535)")
    ("M23_bd_id5_262143" "lz4_flg_bd_header_rules_universal" "(5 262144)" "(5 262143)")
    ("M24_bd_id6_1048575" "lz4_flg_bd_header_rules_universal" "(6 1048576)" "(6 1048575)")
    ("M25_bd_id7_4194303" "lz4_flg_bd_header_rules_universal" "(7 4194304)" "(7 4194303)")
    ("M26_flg_version_mask_192" "lz4_flg_bd_header_rules_universal"
      "(if (or (not (= (fxand flg 194) 64)) (= bmax 0))" "(if (or (not (= (fxand flg 192) 64)) (= bmax 0))")
    ("M27_flg_bd_err_neg2" "lz4_flg_bd_header_rules_universal" "(meta-fail meta -3)" "(meta-fail meta -2)")
    ("M28_hdr_hc_pos_gt_end" "lz4_header_csize_dict_hc_truncation_universal"
      "((>= hc-pos end) (meta-fail meta -4))" "((> hc-pos end) (meta-fail meta -4))")
    ("M29_hdr_hc_trunc_err_neg2" "lz4_header_csize_dict_hc_truncation_universal"
      "((>= hc-pos end) (meta-fail meta -4))" "((>= hc-pos end) (meta-fail meta -2))")
    ("M30_hdr_forbid_dict_drop" "lz4_header_csize_dict_hc_truncation_universal"
      "((and (= has-dict 1) (flag-set? flags 2)) (meta-fail meta -4))" "(nil (meta-fail meta -4))")
    ("M31_hdr_forbid_dict_err_neg3" "lz4_header_csize_dict_hc_truncation_universal"
      "((and (= has-dict 1) (flag-set? flags 2)) (meta-fail meta -4))" "((and (= has-dict 1) (flag-set? flags 2)) (meta-fail meta -3))")
    ("M32_hdr_csize_ovf_err_neg3" "lz4_header_csize_dict_hc_truncation_universal"
      "((and (= has-csize 1) (>= (get-le32 buf (+ q 4)) 268435456)) (meta-fail meta -4))"
      "((and (= has-csize 1) (>= (get-le32 buf (+ q 4)) 268435456)) (meta-fail meta -3))")
    ("M33_hdr_csize_cap_drop" "lz4_header_csize_dict_hc_truncation_universal"
      "((and (= has-csize 1) (> csize max-out)) (meta-fail meta -4))" "(nil (meta-fail meta -4))")
    ("M34_xxh32_bad_span_ret_0" "lz4_xxh32_range_bounds_universal"
      "(if (not (check-span (u8-vec-len buf) pos clen))\n      -1" "(if (not (check-span (u8-vec-len buf) pos clen))\n      0")
    ("M35_xxh32_bad_span_ret_neg2" "lz4_xxh32_range_bounds_universal"
      "(if (not (check-span (u8-vec-len buf) pos clen))\n      -1" "(if (not (check-span (u8-vec-len buf) pos clen))\n      -2")
    ("M36_xxh_uncomp_hdr_mask_511" "lz4_xxh32_range_bounds_universal"
      "(fxand (fxshr (xxh-avalanche h3) 8) 255)))" "(fxand (fxshr (xxh-avalanche h3) 8) 511)))")
    ("M37_xxh_uncomp_hdr_unmasked" "lz4_xxh32_range_bounds_universal"
      "(fxand (fxshr (xxh-avalanche h3) 8) 255)))" "(fxshr (xxh-avalanche h3) 8)))")
    ("M38_hc_mismatch_err_neg6" "lz4_header_checksum_hc_mismatch_universal" "(meta-fail meta -5))" "(meta-fail meta -6))")
    ("M39_hc_shift_7" "lz4_header_checksum_hc_mismatch_universal"
      "((not (= (fxand (fxshr (lz4-xxh32 buf (+ pos 4) (- hc-pos (+ pos 4))) 8) 255)"
      "((not (= (fxand (fxshr (lz4-xxh32 buf (+ pos 4) (- hc-pos (+ pos 4))) 7) 255)")
    ("M40_hc_first_blk_off" "lz4_header_checksum_hc_mismatch_universal"
      "(let ((first-blk (+ hc-pos 1)))" "(let ((first-blk (+ hc-pos 2)))")
    ("M41_scan_blocks_trunc4_err_neg2" "lz4_block_framing_truncation_and_checksum_universal"
      "((< (- end cur) 4) (meta-fail meta -6))" "((< (- end cur) 4) (meta-fail meta -2))")
    ("M42_blk_bsz_gt_bmax_drop" "lz4_block_framing_truncation_and_checksum_universal" "((> bsz bmax) -6)" "(nil -6)")
    ("M43_blk_bsz_gt_bmax_err_neg7" "lz4_block_framing_truncation_and_checksum_universal" "((> bsz bmax) -6)" "((> bsz bmax) -7)")
    ("M44_blk_trunc_payload_off1" "lz4_block_framing_truncation_and_checksum_universal"
      "((< (- end bp) (+ bsz bck-sz)) -6)" "((< (- end bp) (- (+ bsz bck-sz) 1)) -6)")
    ("M45_blk_cksum_drop" "lz4_block_framing_truncation_and_checksum_universal"
      "((and has-bck (not (= (lz4-xxh32 buf bp bsz) (get-le32 buf (+ bp bsz))))) -6)" "(nil -6)")
    ("M46_finish_cck_trunc_err_neg10" "lz4_block_framing_truncation_and_checksum_universal"
      "((< (- end bp) need-ck) (meta-fail meta -6))" "((< (- end bp) need-ck) (meta-fail meta -10))")
    ("M47_scan_ext_trunc_err_neg6" "lz4_comp_block_scan_ext_and_parse_len_universal"
      "((>= p blk-end) -7)\n      ((<= rem 0) -7)\n      (t\n       (let* ((b (get-u8 buf p))"
      "((>= p blk-end) -6)\n      ((<= rem 0) -7)\n      (t\n       (let* ((b (get-u8 buf p))")
    ("M48_scan_ext_max_blk_err_neg8" "lz4_comp_block_scan_ext_and_parse_len_universal"
      "((> nacc max-blk) -7)" "((> nacc max-blk) -8)")
    ("M49_scan_ext_max_out_err_neg7" "lz4_comp_block_scan_ext_and_parse_len_universal"
      "((> nacc (- max-out prior)) -8)" "((> nacc (- max-out prior)) -7)")
    ("M50_scan_ext_term_254" "lz4_comp_block_scan_ext_and_parse_len_universal"
      "((< b 255) (+ (* ncons 16777216) nacc))" "((< b 254) (+ (* ncons 16777216) nacc))")
    ("M51_parse_len_base_max_blk_err_neg8" "lz4_comp_block_scan_ext_and_parse_len_universal"
      "((> base max-blk) -7)" "((> base max-blk) -8)")
    ("M52_parse_len_nib_14" "lz4_comp_block_scan_ext_and_parse_len_universal" "((< nib 15) base)" "((< nib 14) base)")
    ("M53_parse_lit_trunc_err_neg6" "lz4_comp_block_parse_lit_universal"
      "(if (> lit-len (- blk-end p-lit))\n            -7" "(if (> lit-len (- blk-end p-lit))\n            -6")
    ("M54_parse_lit_err_neg8" "lz4_comp_block_parse_lit_universal" "(if (< lp 0)\n        lp" "(if (< lp 0)\n        -8")
    ("M55_parse_lit_shift_3" "lz4_comp_block_parse_lit_universal"
      "(let* ((lit-nib (fxshr (get-u8 buf p) 4))" "(let* ((lit-nib (fxshr (get-u8 buf p) 3))")
    ("M56_parse_match_trunc2_err_neg6" "lz4_comp_block_parse_match_universal"
      "(if (< (- blk-end r) 2)\n      -7" "(if (< (- blk-end r) 2)\n      -6")
    ("M57_parse_match_allow_off0" "lz4_comp_block_parse_match_universal"
      "(if (or (= offset 0) (> offset win-avail))\n          -7" "(if (> offset win-avail)\n          -7")
    ("M58_parse_match_allow_win_escape" "lz4_comp_block_parse_match_universal"
      "(if (or (= offset 0) (> offset win-avail))\n          -7" "(if (= offset 0)\n          -7")
    ("M59_parse_match_ignore_indep" "lz4_comp_block_parse_match_universal"
      "(win-avail (if indep new-out (+ prior-total new-out))))" "(win-avail (+ prior-total new-out)))")
    ("M60_parse_match_force_indep" "lz4_comp_block_parse_match_universal"
      "(win-avail (if indep new-out (+ prior-total new-out))))" "(win-avail new-out))")
    ("M61_parse_match_base_3" "lz4_comp_block_parse_match_universal"
      "(m-pack (parse-len buf p-mext blk-end m-nib (fx+ m-nib 4)" "(m-pack (parse-len buf p-mext blk-end m-nib (fx+ m-nib 3)")
    ("M62_parse_match_end_err_neg6" "lz4_comp_block_parse_match_universal"
      "(if (>= (+ r cons) blk-end) -7 (+ (* cons 16777216) (pack-val m-pack))))))))))"
      "(if (>= (+ r cons) blk-end) -6 (+ (* cons 16777216) (pack-val m-pack))))))))))")
    ("M63_final_lit_allow_4" "lz4_comp_block_end_rules_and_step_universal"
      "(if (and (>= last-match 0) (or (< lit-len 5) (< (- new-out last-match) 12))) -7 new-out))"
      "(if (and (>= last-match 0) (or (< lit-len 4) (< (- new-out last-match) 12))) -7 new-out))")
    ("M64_final_lit_allow_last11" "lz4_comp_block_end_rules_and_step_universal"
      "(if (and (>= last-match 0) (or (< lit-len 5) (< (- new-out last-match) 12))) -7 new-out))"
      "(if (and (>= last-match 0) (or (< lit-len 5) (< (- new-out last-match) 11))) -7 new-out))")
    ("M65_final_lit_err_neg6" "lz4_comp_block_end_rules_and_step_universal"
      "(if (and (>= last-match 0) (or (< lit-len 5) (< (- new-out last-match) 12))) -7 new-out))"
      "(if (and (>= last-match 0) (or (< lit-len 5) (< (- new-out last-match) 12))) -6 new-out))")
    ("M66_final_lit_forbid_short_only" "lz4_comp_block_end_rules_and_step_universal"
      "(if (and (>= last-match 0) (or (< lit-len 5) (< (- new-out last-match) 12))) -7 new-out))"
      "(if (or (< lit-len 5) (< (- new-out last-match) 12)) -7 new-out))")
    ("M67_final_lit_require_6" "lz4_comp_block_end_rules_and_step_universal"
      "(if (and (>= last-match 0) (or (< lit-len 5) (< (- new-out last-match) 12))) -7 new-out))"
      "(if (and (>= last-match 0) (or (< lit-len 6) (< (- new-out last-match) 12))) -7 new-out))")
    ("M68_comp_block_final_out_plus1" "lz4_comp_block_end_rules_and_step_universal"
      "(if (= r blk-end)\n               (check-final-lit last-match lit-len new-out)"
      "(if (= r blk-end)\n               (check-final-lit last-match lit-len (+ new-out 1))")
    ("M69_blk_max_blks_gt" "lz4_bomb_caps_and_csize_mismatch_universal" "((>= bcount max-blks) -8)" "((> bcount max-blks) -8)")
    ("M70_blk_max_blks_err_neg6" "lz4_bomb_caps_and_csize_mismatch_universal"
      "((>= bcount max-blks) -8)" "((>= bcount max-blks) -6)")
    ("M71_uncomp_max_out_drop" "lz4_bomb_caps_and_csize_mismatch_universal"
      "(uncomp (if (> bsz (- max-out total-dec)) -8 bsz))" "(uncomp bsz)")
    ("M72_uncomp_max_out_err_neg6" "lz4_bomb_caps_and_csize_mismatch_universal"
      "(uncomp (if (> bsz (- max-out total-dec)) -8 bsz))" "(uncomp (if (> bsz (- max-out total-dec)) -6 bsz))")
    ("M73_csize_mismatch_drop" "lz4_bomb_caps_and_csize_mismatch_universal"
      "((and (= has-csize 1) (not (= total-dec csize))) (meta-fail meta -8))" "(nil (meta-fail meta -8))")
    ("M74_skip_forbid_drop" "lz4_skippable_frame_rules_universal"
      "((flag-set? flags 4) (meta-fail meta -9))" "(nil (meta-fail meta -9))")
    ("M75_skip_min_len_err_neg6" "lz4_skippable_frame_rules_universal"
      "((< (- end pos) 8) (meta-fail meta -9))" "((< (- end pos) 8) (meta-fail meta -6))")
    ("M76_skip_payload_trunc_err_neg6" "lz4_skippable_frame_rules_universal"
      "(if (> ssz (- end body))\n           (meta-fail meta -9)" "(if (> ssz (- end body))\n           (meta-fail meta -6)")
    ("M77_skip_trailing_allow" "lz4_skippable_frame_rules_universal"
      "(if (and (< next-pos end) (not (flag-set? flags 1)))\n               (meta-fail meta -11)"
      "(if nil\n               (meta-fail meta -11)")
    ("M78_skip_next_pos_plus1" "lz4_skippable_frame_rules_universal"
      "(meta-write meta next-pos 0 0 0 0 -1 0 0 next-pos 0))))))))" "(meta-write meta (+ next-pos 1) 0 0 0 0 -1 0 0 next-pos 0))))))))")
    ("M79_ccksum_mismatch_err_neg6" "lz4_content_checksum_and_trailing_universal" "(meta-fail meta -10))" "(meta-fail meta -6))")
    ("M80_ccksum_drop" "lz4_content_checksum_and_trailing_universal"
      "((and (= has-ccksum 1) all-uncomp\n              (not (= (get-le32 buf bp)"
      "((and (= has-ccksum 2) all-uncomp\n              (not (= (get-le32 buf bp)")
    ("M81_std_trailing_allow" "lz4_content_checksum_and_trailing_universal"
      "((and (< (+ bp need-ck) end) (not (flag-set? flags 1))) (meta-fail meta -11))" "(nil (meta-fail meta -11))")
    ("M82_std_trailing_err_neg6" "lz4_content_checksum_and_trailing_universal"
      "((and (< (+ bp need-ck) end) (not (flag-set? flags 1))) (meta-fail meta -11))"
      "((and (< (+ bp need-ck) end) (not (flag-set? flags 1))) (meta-fail meta -6))")
    ("M83_meta_fail_stale_slot4" "lz4_validate_into_error_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 0 -1 -1 -1 -1 -1)")
    ("M84_meta_fail_stale_slot6" "lz4_validate_into_error_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 -1 -1 0 -1 -1 -1)")
    ("M85_valid_p_allow_neg1" "lz4_valid_iff_rc_pos_universal"
      "(> (lz4-validate-frame buf pos end flags max-output-bytes max-blocks) 0))"
      "(> (lz4-validate-frame buf pos end flags max-output-bytes max-blocks) -2))")
    ("M86_valid_p_thresh_100" "lz4_valid_iff_rc_pos_universal"
      "(> (lz4-validate-frame buf pos end flags max-output-bytes max-blocks) 0))"
      "(> (lz4-validate-frame buf pos end flags max-output-bytes max-blocks) 100))")
    ("M87_enc_size_allow_neg1" "lz4_encode_uncomp_size_and_check_universal"
      "(if (or (< src-len 0) (> src-len 67108864))" "(if (or (< src-len -1) (> src-len 67108864))")
    ("M88_enc_size_max_plus1" "lz4_encode_uncomp_size_and_check_universal"
      "(if (or (< src-len 0) (> src-len 67108864))" "(if (or (< src-len 0) (> src-len 67108865))")
    ("M89_enc_size_hdr_22" "lz4_encode_uncomp_size_and_check_universal"
      "(+ (+ 23 src-len) (* nblks 4)))))" "(+ (+ 22 src-len) (* nblks 4)))))")
    ("M90_enc_size_blk_hdr_3" "lz4_encode_uncomp_size_and_check_universal"
      "(+ (+ 23 src-len) (* nblks 4)))))" "(+ (+ 23 src-len) (* nblks 3)))))")
    ("M91_enc_check_wp_neg1" "lz4_encode_uncomp_size_and_check_universal"
      "((or (< sz 0) (< dst-len 0) (< wp 0) (> wp dst-len)) -1)" "((or (< sz 0) (< dst-len 0) (< wp -1) (> wp dst-len)) -1)")
    ("M92_enc_check_dst_err_neg1" "lz4_encode_uncomp_size_and_check_universal"
      "((< (- dst-len wp) sz) -12)" "((< (- dst-len wp) sz) -1)")
    ("M93_enc_into_touch_dst0_on_err" "lz4_encode_uncomp_into_error_untouched_universal"
      "(if (or (not (check-span (u8-vec-len src) src-off src-len))\n            (< (lz4-encode-uncomp-check src-len (u8-vec-len dst) wp) 0))\n      dst"
      "(if (or (not (check-span (u8-vec-len src) src-off src-len))\n            (< (lz4-encode-uncomp-check src-len (u8-vec-len dst) wp) 0))\n      (put-u8 dst 0 0)")
    ("M94_enc_into_touch_dstwp_on_err" "lz4_encode_uncomp_into_error_untouched_universal"
      "(if (or (not (check-span (u8-vec-len src) src-off src-len))\n            (< (lz4-encode-uncomp-check src-len (u8-vec-len dst) wp) 0))\n      dst"
      "(if (or (not (check-span (u8-vec-len src) src-off src-len))\n            (< (lz4-encode-uncomp-check src-len (u8-vec-len dst) wp) 0))\n      (put-u8 dst wp 0)")
    ("M95_xxh_prime5_seed" "witness_xxh32_empty_vector"
      "(xxh-tail-loop buf pos end (add32 374761393 clen) clen)" "(xxh-tail-loop buf pos end (add32 374761394 clen) clen)")
    ("M96_xxh_stripes_thresh_0" "witness_xxh32_empty_vector"
      "(if (< clen 16)\n          (xxh-tail-loop" "(if (< clen 0)\n          (xxh-tail-loop")
    ("M97_enc_hdr_w0_const" "witness_encode_uncomp_roundtrip"
      "(w0 (+ 16492 (* (fxand src-len 65535) 65536)))" "(w0 (+ 16493 (* (fxand src-len 65535) 65536)))")
    ("M98_enc_hdr_seed_const" "witness_encode_uncomp_roundtrip" "(h1 (xxh-step4 374761403 w0))" "(h1 (xxh-step4 374761404 w0))")
    ("M99_pack_val_mod_off1" "witness_comp_block_literal_and_match_accepted"
      "(def- pack-val ((p i64)) -> i64 (mod p 16777216))" "(def- pack-val ((p i64)) -> i64 (mod p 16777215))")
    ("M100_flag_bit4_uses_bit2" "witness_skippable_frame_accepted_and_forbid"
      "(4 (= (mod (/ flags 4) 2) 1))" "(4 (= (mod (/ flags 2) 2) 1))"))))
