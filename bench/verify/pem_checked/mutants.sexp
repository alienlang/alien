(suite
  (name "pem_checked")
  (source "lib/pem_checked.aln")
  (roots-file "bench/verify/pem_checked/pem_roots.txt")
  (roots-module "PemCheckedExtracted")
  (extracted-mod "PemCheckedExtracted")
  (proof-file "bench/verify/pem_checked/PemCheckedProof.lean")
  (extract-args ("--import-prelude" "--typed"))
  (mutants (
    ("P01_meta_new_slots_9" "pem_meta_new_exact" "(i64-vec-make 10 -1)" "(i64-vec-make 9 -1)")
    ("P02_meta_new_init_0" "pem_meta_new_exact" "(i64-vec-make 10 -1)" "(i64-vec-make 10 0)")
    ("P03_meta_rc_small_9" "pem_validate_into_undersized_meta_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0)))" "(if (< (i64-vec-len meta) 9) -1 (get-i64 meta 0)))")
    ("P04_meta_rc_small_0" "pem_validate_into_undersized_meta_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0)))" "(if (< (i64-vec-len meta) 10) 0 (get-i64 meta 0)))")
    ("P05_val_into_bad_args_m2" "pem_flags_bounds_universal"
      "(< max-pem 0) (< max-der 0))\n       -1)\n      ((and (not (flag-set? flags 2)) (> (- end pos) max-pem)) -13)\n      ((= pos end)"
      "(< max-pem 0) (< max-der 0))\n       -2)\n      ((and (not (flag-set? flags 2)) (> (- end pos) max-pem)) -13)\n      ((= pos end)")
    ("P06_val_bad_caps_m2" "pem_wrapper_propagation_universal"
      "(< max-pem 0) (< max-der 0))\n       -1)\n      ((and (not (flag-set? flags 2)) (> (- end pos) max-pem)) -13)\n      (t (pem-meta-rc"
      "(< max-pem 0) (< max-der 0))\n       -2)\n      ((and (not (flag-set? flags 2)) (> (- end pos) max-pem)) -13)\n      (t (pem-meta-rc")
    ("P07_flags_hi_16" "pem_flags_bounds_universal" "(and (>= flags 0) (<= flags 15))" "(and (>= flags 0) (<= flags 16))")
    ("P08_flags_lo_m1" "pem_flags_bounds_universal" "(and (>= flags 0) (<= flags 15))" "(and (>= flags -1) (<= flags 15))")
    ("P09_flag_set_bit1_inv" "pem_rfc7468_labels_and_flags_witnesses" "((not (flag-set? flags 1))" "((flag-set? flags 1)")
    ("P10_flag_set_bit2_inv" "pem_all_13_error_codes_pinned_witnesses"
      "(if (and (not (flag-set? flags 2)) (< ele end)) -12 dlen)" "(if (and (flag-set? flags 2) (< ele end)) -12 dlen)")
    ("P11_flag_set_inv" "pem_all_13_error_codes_pinned_witnesses"
      "(if (or (< flags 0) (<= bit 0)) nil (= (mod (/ flags bit) 2) 1)))"
      "(if (or (< flags 0) (<= bit 0)) nil (= (mod (/ flags bit) 2) 0)))")
    ("P12_flag_set_bit8_inv" "pem_all_13_error_codes_pinned_witnesses"
      "((and (flag-set? flags 8) (>= prev-len 0)" "((and (flag-set? flags 4) (>= prev-len 0)")
    ("P13_b64_val_upper_off" "pem_b64_std_bijection_universal"
      "((and (>= b 65) (<= b 90)) (- b 65))" "((and (>= b 65) (<= b 90)) (- b 66))")
    ("P14_b64_val_lower_off" "pem_b64_std_bijection_universal"
      "((and (>= b 97) (<= b 122)) (- b 71))" "((and (>= b 97) (<= b 122)) (- b 72))")
    ("P15_b64_val_digit_off" "pem_b64_std_bijection_universal"
      "((and (>= b 48) (<= b 57)) (+ b 4))" "((and (>= b 48) (<= b 57)) (+ b 5))")
    ("P16_b64_val_plus_61" "pem_b64_std_bijection_universal" "((= b 43) 62)" "((= b 43) 61)")
    ("P17_b64_val_slash_62" "pem_b64_std_bijection_universal" "((= b 47) 63)" "((= b 47) 62)")
    ("P18_b64_char_upper_off" "pem_b64_std_bijection_universal"
      "((and (>= v 0) (<= v 25)) (+ v 65))" "((and (>= v 0) (<= v 25)) (+ v 66))")
    ("P19_b64_char_lower_off" "pem_b64_std_bijection_universal"
      "((and (>= v 26) (<= v 51)) (+ v 71))" "((and (>= v 26) (<= v 51)) (+ v 72))")
    ("P20_b64_char_digit_off" "pem_b64_std_bijection_universal"
      "((and (>= v 52) (<= v 61)) (- v 4))" "((and (>= v 52) (<= v 61)) (- v 3))")
    ("P21_b64_char_62_url" "pem_b64_std_bijection_universal" "((= v 62) 43)" "((= v 62) 45)")
    ("P22_b64_char_63_url" "pem_b64_std_bijection_universal" "((= v 63) 47)" "((= v 63) 95)")
    ("P23_pad_bits_1_mod2" "pem_b64_trailing_bits_impossibility_universal"
      "((= pad-count 1) (= (mod prev-val 4) 0))" "((= pad-count 1) (= (mod prev-val 2) 0))")
    ("P24_pad_bits_2_mod8" "pem_b64_trailing_bits_impossibility_universal"
      "((= pad-count 2) (= (mod prev-val 16) 0))" "((= pad-count 2) (= (mod prev-val 8) 0))")
    ("P25_pad_bits_hi_64" "pem_b64_trailing_bits_impossibility_universal"
      "((or (< prev-val 0) (> prev-val 63)) nil)" "((or (< prev-val 0) (> prev-val 64)) nil)")
    ("P26_step_pad_2_code_m9" "pem_b64_trailing_bits_impossibility_universal"
      "(if (b64-pad-bits-ok? 2 prev) 7 -10))" "(if (b64-pad-bits-ok? 2 prev) 7 -9))")
    ("P27_step_pad_1_code_m9" "pem_b64_trailing_bits_impossibility_universal"
      "(if (b64-pad-bits-ok? 1 prev) 12 -10))" "(if (b64-pad-bits-ok? 1 prev) 12 -9))")
    ("P28_step_pad_2_state_8" "pem_b64_trailing_bits_impossibility_universal"
      "(if (b64-pad-bits-ok? 2 prev) 7 -10))" "(if (b64-pad-bits-ok? 2 prev) 8 -10))")
    ("P29_label_mask_cert" "pem_label_allowlist_and_classifier_universal"
      "(1 1) (2 2) (3 4) (4 8) (5 16) (6 32) (7 64) (8 128) (9 256) (else 0)))"
      "(1 2) (2 2) (3 4) (4 8) (5 16) (6 32) (7 64) (8 128) (9 256) (else 0)))")
    ("P30_label_mask_other" "pem_label_allowlist_and_classifier_universal"
      "(1 1) (2 2) (3 4) (4 8) (5 16) (6 32) (7 64) (8 128) (9 256) (else 0)))"
      "(1 1) (2 2) (3 4) (4 8) (5 16) (6 32) (7 64) (8 128) (9 128) (else 0)))")
    ("P31_label_allowed_neg_mask" "pem_label_allowlist_and_classifier_universal"
      "(if (or (< mask 0) (<= bit 0)) nil (= (mod (/ mask bit) 2) 1))))"
      "(if (or (< mask -1) (<= bit 0)) nil (= (mod (/ mask bit) 2) 1))))")
    ("P32_label_allowed_bit_inv" "pem_label_allowlist_and_classifier_universal"
      "(= (mod (/ mask bit) 2) 1))))" "(= (mod (/ mask bit) 2) 0))))")
    ("P33_label_mask_crl_off" "pem_label_allowlist_and_classifier_universal" "(5 16) (6 32)" "(5 32) (6 32)")
    ("P34_label_mask_ec_off" "pem_label_allowlist_and_classifier_universal" "(8 128) (9 256)" "(8 64) (9 256)")
    ("P35_label_allowed_else_1" "pem_label_allowlist_and_classifier_universal" "(9 256) (else 0)))" "(9 256) (else 1)))")
    ("P36_classify_invalid_m6" "pem_label_allowlist_and_classifier_universal"
      "(if (not (pem-label-valid? buf ls le))\n      -5" "(if (not (pem-label-valid? buf ls le))\n      -6")
    ("P37_classify_other_10" "pem_label_allowlist_and_classifier_universal"
      "((and (= n 14) (match-str? buf ls \"EC PRIVATE KEY\" 14)) 8)\n          (t 9)))))"
      "((and (= n 14) (match-str? buf ls \"EC PRIVATE KEY\" 14)) 8)\n          (t 10)))))")
    ("P38_match_cert_corrupt" "pem_rfc7468_labels_and_flags_witnesses"
      "(match-str? buf p \"CERTIFICATE\" 11)" "(match-str? buf p \"CERTIFICATF\" 11)")
    ("P39_match_priv_key_corrupt" "pem_rfc7468_labels_and_flags_witnesses"
      "(match-str? buf p \"PRIVATE KEY\" 11)" "(match-str? buf p \"PRIVATE KEZ\" 11)")
    ("P40_end_label_mismatch_m6" "pem_label_mismatch_impossibility_universal"
      "((not (pem-bytes-eq? buf ls label-end (+ cur 9) (- le 5))) -7)" "((not (pem-bytes-eq? buf ls label-end (+ cur 9) (- le 5))) -6)")
    ("P41_bytes_eq_drop_len_check" "pem_label_mismatch_impossibility_universal"
      "(not (= (- e1 s1) (- e2 s2))))" "(= (- e1 s1) -1))")
    ("P42_validate_disallowed_m7" "pem_validate_label_disallowed_universal"
      "((not (pem-label-allowed? mask lid)) -8)" "((not (pem-label-allowed? mask lid)) -7)")
    ("P43_label_char_allow_lower" "pem_all_13_error_codes_pinned_witnesses"
      "(1 (or (and (>= b 65) (<= b 90)) (and (>= b 48) (<= b 57))))" "(1 (or (and (>= b 65) (<= b 122)) (and (>= b 48) (<= b 57))))")
    ("P44_pretext_printable_hi" "pem_rfc7468_labels_and_flags_witnesses"
      "(2 (and (>= b 32) (<= b 126)))" "(2 (and (>= b 32) (<= b 119)))")
    ("P45_has_5_hyphens_4th" "pem_all_13_error_codes_pinned_witnesses"
      "(= (get-u8 buf (+ p 3)) 45) (= (get-u8 buf (+ p 4)) 45)))" "(= (get-u8 buf (+ p 3)) 45) (= (get-u8 buf (+ p 4)) 44)))")
    ("P46_begin_prefix_space" "pem_all_13_error_codes_pinned_witnesses"
      "(= (get-u8 buf (+ p 9)) 78) (= (get-u8 buf (+ p 10)) 32)))" "(= (get-u8 buf (+ p 9)) 78) (= (get-u8 buf (+ p 10)) 45)))")
    ("P47_end_prefix_space" "pem_all_13_error_codes_pinned_witnesses"
      "(= (get-u8 buf (+ p 7)) 68) (= (get-u8 buf (+ p 8)) 32)))" "(= (get-u8 buf (+ p 7)) 68) (= (get-u8 buf (+ p 8)) 45)))")
    ("P48_line_end_lf_only_code_m3" "pem_all_13_error_codes_pinned_witnesses"
      "((flag-set? flags 4) -4)\n           ((and (< (+ i 1) end) (= (get-u8 buf (+ i 1)) 10))\n            (if (> (+ i 2) cap-end) (if (< cap-end end) -13 -4) 0))"
      "((flag-set? flags 4) -3)\n           ((and (< (+ i 1) end) (= (get-u8 buf (+ i 1)) 10))\n            (if (> (+ i 2) cap-end) (if (< cap-end end) -13 -4) 0))")
    ("P49_line_end_allow_bare_cr" "pem_all_13_error_codes_pinned_witnesses"
      "(if (> (+ i 2) cap-end) (if (< cap-end end) -13 -4) 0))\n           (t -4)))"
      "(if (> (+ i 2) cap-end) (if (< cap-end end) -13 -4) 0))\n           (t 0)))")
    ("P50_line_next_lf_skip2" "pem_all_13_error_codes_pinned_witnesses"
      "((= (get-u8 buf le) 10) (+ le 1))" "((= (get-u8 buf le) 10) (+ le 2))")
    ("P51_line_next_crlf_skip1" "pem_rfc7468_labels_and_flags_witnesses"
      "((= (get-u8 buf le) 13) (+ le 2))" "((= (get-u8 buf le) 13) (+ le 1))")
    ("P52_b64_line_step_pad_m9" "pem_b64_trailing_bits_impossibility_universal"
      "((= b 61) (b64-step-pad qpos pad (/ st 16)))" "((= b 61) -9)")
    ("P53_b64_line_step_bad_char_m10" "pem_all_13_error_codes_pinned_witnesses"
      "((pem-ctl-byte? b) -4)\n        (t -9))))" "((pem-ctl-byte? b) -4)\n        (t -10))))")
    ("P54_val_max_pem_code_m1" "pem_cap_monotonicity_universal"
      "((and (not (flag-set? flags 2)) (> (- end pos) max-pem)) -13)\n      (t (pem-meta-rc"
      "((and (not (flag-set? flags 2)) (> (- end pos) max-pem)) -1)\n      (t (pem-meta-rc")
    ("P55_val_into_max_pem_0_code_m2" "pem_cap_monotonicity_universal" "((= pos cap-end) -13)" "((= pos cap-end) -2)")
    ("P56_end_line_max_der_code_m12" "pem_cap_monotonicity_universal" "((> dlen max-der) -13)" "((> dlen max-der) -12)")
    ("P57_max_fixnum_off" "pem_61bit_fixnum_range_safety_universal"
      "(def- max-fixnum () -> i64 1152921504606846975)" "(def- max-fixnum () -> i64 1152921504606846974)")
    ("P58_add_bounded_drop_ovf" "pem_61bit_fixnum_range_safety_universal"
      "(if (or (< a 0) (< b 0) (> a (- (max-fixnum) b))) -1 (+ a b)))" "(if (or (< a 0) (< b 0)) -1 (+ a b)))")
    ("P59_b64_dlen_allow_lt4" "pem_61bit_fixnum_range_safety_universal"
      "(if (or (< b64-len 4) (> b64-len (max-fixnum))" "(if (or (< b64-len 0) (> b64-len (max-fixnum))")
    ("P60_b64_dlen_allow_pad3" "pem_61bit_fixnum_range_safety_universal"
      "(not (= (mod b64-len 4) 0)) (< pad 0) (> pad 2))" "(not (= (mod b64-len 4) 0)) (< pad 0) (> pad 3))")
    ("P61_enc_size_allow_lbl_65" "pem_61bit_fixnum_range_safety_universal"
      "(if (or (< label-len 1) (> label-len 64) (< der-len 1) (> der-len (max-fixnum)))"
      "(if (or (< label-len 1) (> label-len 65) (< der-len 1) (> der-len (max-fixnum)))")
    ("P62_enc_size_drop_groups_ovf" "pem_61bit_fixnum_range_safety_universal"
      "(if (> groups (/ (max-fixnum) 4))\n          -1" "(if (> groups (max-fixnum))\n          -1")
    ("P63_wrapper_valid_p_lt0" "pem_wrapper_propagation_universal"
      "(> (pem-validate buf pos end flags allowed-label-mask max-pem max-der) 0))"
      "(< (pem-validate buf pos end flags allowed-label-mask max-pem max-der) 0))")
    ("P64_wrapper_checked_lt0" "pem_wrapper_propagation_universal"
      "(if (> r 0) (res/Ok r) (res/Err (pem-err-msg r)))))" "(if (< r 0) (res/Ok r) (res/Err (pem-err-msg r)))))")
    ("P65_encode_into_write_on_err" "pem_encode_into_error_unchanged_universal"
      "(if (< total 0)\n        dst" "(if (< total -10)\n        dst")
    ("P66_decode_check_drop_dst_off" "pem_decode_into_error_unchanged_universal"
      "(if (> dlen (- dst-len dst-off)) -1 dlen))))))" "(if (> dlen dst-len) -1 dlen))))))")
    ("P67_decode_eol_drop_cr" "pem_decode_into_byte_recovery_witnesses" "(4 (or (= b 10) (= b 13)))" "(4 (= b 10))")
    ("P68_write_5_hyphens_corrupt" "pem_encode_validate_decode_roundtrip_witnesses"
      "(+ wp 3) 45) (+ wp 4) 45))" "(+ wp 3) 45) (+ wp 4) 44))")
    ("P69_encode_tail1_pad_corrupt" "pem_encode_validate_decode_roundtrip_witnesses"
      "((d2 !u8-vec) (put-u8 (put-u8 d1 (+ dp 2) 61) (+ dp 3) 61)))" "((d2 !u8-vec) (put-u8 (put-u8 d1 (+ dp 2) 61) (+ dp 3) 65)))")
    ("P70_encode_tail2_pad_corrupt" "pem_encode_validate_decode_roundtrip_witnesses"
      "((d3 !u8-vec) (put-u8 d2 (+ dp 3) 61)))" "((d3 !u8-vec) (put-u8 d2 (+ dp 3) 65)))")
    ("P71_split_end_cap_m9" "pem_cap_monotonicity_universal"
      "((and (< cap-end end) (has-5-hyphens? buf cur end)) -13)" "((and (< cap-end end) (has-5-hyphens? buf cur end)) -9)")
    ("P72_label_drop_interior_hyphen" "pem_rfc7468_labels_and_flags_witnesses" "(5 (or (= b 32) (= b 45)))" "(5 (= b 32))")
    ("P73_label_allow_leading_hyphen" "pem_label_allowlist_and_classifier_universal"
      "(= (get-u8 buf pos) 32) (= (get-u8 buf pos) 45))" "(= (get-u8 buf pos) 32))")
    ("P74_fast_b64_line_drop_nprev" "pem_fast_path_edge_cases_witnesses"
      "(nprev (if (> run 0) (b64-std-val (get-u8 buf (- j 1))) (/ st 16)))" "(nprev (/ st 16))")
    ("P75_fast_b64_line_drop_nq" "pem_fast_path_edge_cases_witnesses" "(nq (mod (+ (mod st 4) run) 4))" "(nq 0)")
    ("P76_calc_full_lim_plus50" "pem_fast_path_edge_cases_witnesses"
      "(let ((max-k (fx/ (fx+ max-der 2) 48))" "(let ((max-k (fx/ (fx+ max-der 50) 48))")
    ("P77_val_lines64_drop_lf" "pem_fast_path_edge_cases_witnesses"
      "((and (fx= (get-u8 buf (fx+ cur 64)) 10)" "((and (fx>= (get-u8 buf (fx+ cur 64)) 0)")
    ("P78_val_line64_ok_allow_64" "pem_fast_path_edge_cases_witnesses"
      "64)\n       (val-line64-ok? buf tbl (fx+ i 16) end64))" "128)\n       (val-line64-ok? buf tbl (fx+ i 16) end64))")
    ("P79_decode_body_fast_drop_cr" "pem_decode_into_byte_recovery_witnesses" "(not (fx= (get-u8 buf (fx- body-end 2)) 13)))" "t)")
    ("P80_dec_u32_at_v0_shift" "pem_encode_validate_decode_roundtrip_witnesses"
      "(fxor (fxshl v0 2) (fxshr v1 4))" "(fxor (fxshl v0 3) (fxshr v1 4))")
    ("P81_dec_u32_at_v3_shift" "pem_encode_validate_decode_roundtrip_witnesses" "(fxshl v3 16)" "(fxshl v3 17)")
    ("P82_dec4_flat_col_wrap" "pem_encode_validate_decode_roundtrip_witnesses"
      "(if (fx= col 60)\n          (dec4-flat buf tbl (fx+ ni 1) lim d0 (fx+ dp 3) 0)"
      "(if (fx= col 56)\n          (dec4-flat buf tbl (fx+ ni 1) lim d0 (fx+ dp 3) 0)")
    ("P83_enc3_flat_corrupt_lf" "pem_encode_validate_decode_roundtrip_witnesses"
      "(u8-vec-set-u32 d0 (fx+ dp 4) 10)" "(u8-vec-set-u32 d0 (fx+ dp 4) 13)")
    ("P84_validate_into_begin_line_error_keeps_meta" "pem_validate_into_reused_overwrite_universal"
      "(meta-fail meta ble)" "meta")
    ("P85_match_str_first_step_overruns_rem" "pem_match_str_loop_terminates_universal"
      "(t (match-str-loop buf p s (+ i 1) (- rem 1)))))"
      "(t (match-str-loop buf p s (+ i 1) (if (= i 0) (+ rem 1000) (- rem 1))))))")
    ("P86_line64_ok_first_step_overruns_end" "pem_val_line64_ok_terminates_universal"
      "(val-line64-ok? buf tbl (fx+ i 16) end64))"
      "(val-line64-ok? buf tbl (fx+ i 16) (if (fx= i 0) (fx+ end64 4096) end64)))")
    ("P87_lines64_first_line_overruns_lim" "pem_val_lines64_loop_terminates_universal"
      "(val-lines64-loop buf tbl (fx+ cur 65) lim))"
      "(val-lines64-loop buf tbl (fx+ cur 65) (if (fx= cur 0) (fx+ lim 65000) lim)))")
    ("P88_dec4_first_quad_overruns_lim" "pem_dec4_flat_terminates_universal"
      "(dec4-flat buf tbl ni lim d0" "(dec4-flat buf tbl ni (if (fx= i 0) (fx+ lim 4000) lim) d0")
    ("P89_copy_str_first_byte_overruns_n" "pem_copy_str_loop_terminates_universal"
      "(copy-str-loop s (fx+ i 1) n " "(copy-str-loop s (fx+ i 1) (if (fx= i 0) (fx+ n 1000) n) ")
    ("P90_enc3_first_quad_overruns_fse" "pem_enc3_flat_terminates_universal"
      "(enc3-flat der alpha (fx+ sp 3) fse d0 (fx+ dp 4) (fx+ col 4))"
      "(enc3-flat der alpha (fx+ sp 3) (if (fx= sp 0) (fx+ fse 3000) fse) d0 (fx+ dp 4) (fx+ col 4))"))))
