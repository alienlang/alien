(suite
  (name "png_checked")
  (source "lib/checked_media_mods/png_checked.aln")
  (copy-libs ("result.aln"))
  (roots-file "bench/verify/png_checked/png_roots.txt")
  (roots-module "PngCheckedExtracted")
  (extracted-mod "PngCheckedExtracted")
  (extract-args ("--import-prelude" "--typed"))
  (proof-file "bench/verify/png_checked/PngCheckedProof.lean")
  (mutants (
    ("P01_flags_allow_neg1" "png_flags_and_crc_policy_exact" "(and (>= flags 0) (<= flags 31))" "(and (>= flags -1) (<= flags 31))")
    ("P02_flags_allow_32" "png_flags_and_crc_policy_exact" "(and (>= flags 0) (<= flags 31))" "(and (>= flags 0) (<= flags 32))")
    ("P03_crc_policy_drop_override16" "png_flags_and_crc_policy_exact"
      "(or (flag-set? flags 16) (not (flag-set? flags 8)))" "(not (flag-set? flags 8))")
    ("P04_crc_policy_invert_skip8" "png_flags_and_crc_policy_exact"
      "(or (flag-set? flags 16) (not (flag-set? flags 8)))" "(flag-set? flags 16)")
    ("P05_max_fixnum_off_by_one" "png_fixnum61_and_be32_bounds_safe"
      "(def- max-fixnum () -> i64 1152921504606846975)" "(def- max-fixnum () -> i64 1152921504606846974)")
    ("P06_check_bounds_pos_neg1" "png_fixnum61_and_be32_bounds_safe"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos -1) (<= pos end) (<= end n))")
    ("P07_check_bounds_end_over_n" "png_fixnum61_and_be32_bounds_safe"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos 0) (<= pos end) (<= end (+ n 1)))")
    ("P08_check_span_pos_neg1" "png_fixnum61_and_be32_bounds_safe"
      "(and (>= n 0) (>= pos 0) (<= pos n) (>= k 0) (<= k (- n pos)))" "(and (>= n 0) (>= pos -1) (<= pos n) (>= k 0) (<= k (- n pos)))")
    ("P09_check_span_k_over" "png_fixnum61_and_be32_bounds_safe"
      "(and (>= n 0) (>= pos 0) (<= pos n) (>= k 0) (<= k (- n pos)))"
      "(and (>= n 0) (>= pos 0) (<= pos n) (>= k 0) (<= k (+ (- n pos) 1)))")
    ("P10_check_bounds_pos_over_end" "png_fixnum61_and_be32_bounds_safe"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos 0) (<= pos (+ end 1)) (<= end n))")
    ("P11_meta_rc_short_return_0" "png_meta_undersized_and_reuse_hygiene"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 10) 0 (get-i64 meta 0))")
    ("P12_meta_rc_short_thresh_9" "png_meta_undersized_and_reuse_hygiene"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 9) -1 (get-i64 meta 0))")
    ("P13_meta_fail_stale_slot1" "png_meta_undersized_and_reuse_hygiene"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err 0 -1 -1 -1 -1 -1 -1 -1 -1)")
    ("P14_meta_fail_stale_slot9" "png_meta_undersized_and_reuse_hygiene"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 0)")
    ("P15_meta_new_len_9" "png_meta_undersized_and_reuse_hygiene" "(i64-vec-make 10 -1)" "(i64-vec-make 9 -1)")
    ("P16_val_max_dim_neg1" "png_validate_bad_args_and_magic_sig_rejected"
      "(< max-dim 0) (< max-pixels 0) (< max-decoded-bytes 0)\n           (< max-chunks 0)"
      "(< max-dim -1) (< max-pixels 0) (< max-decoded-bytes 0)\n           (< max-chunks 0)")
    ("P17_val_max_pixels_neg1" "png_validate_bad_args_and_magic_sig_rejected"
      "(< max-dim 0) (< max-pixels 0) (< max-decoded-bytes 0)\n           (< max-chunks 0)"
      "(< max-dim 0) (< max-pixels -1) (< max-decoded-bytes 0)\n           (< max-chunks 0)")
    ("P18_val_max_dec_neg1" "png_validate_bad_args_and_magic_sig_rejected"
      "(< max-dim 0) (< max-pixels 0) (< max-decoded-bytes 0)\n           (< max-chunks 0)"
      "(< max-dim 0) (< max-pixels 0) (< max-decoded-bytes -1)\n           (< max-chunks 0)")
    ("P19_val_max_chunks_neg1" "png_validate_bad_args_and_magic_sig_rejected"
      "(< max-chunks 0) (< max-idat-bytes 0) (< max-ancillary-bytes 0))"
      "(< max-chunks -1) (< max-idat-bytes 0) (< max-ancillary-bytes 0))")
    ("P20_val_max_idat_neg1" "png_validate_bad_args_and_magic_sig_rejected"
      "(< max-chunks 0) (< max-idat-bytes 0) (< max-ancillary-bytes 0))"
      "(< max-chunks 0) (< max-idat-bytes -1) (< max-ancillary-bytes 0))")
    ("P21_val_max_anc_neg1" "png_validate_bad_args_and_magic_sig_rejected"
      "(< max-chunks 0) (< max-idat-bytes 0) (< max-ancillary-bytes 0))"
      "(< max-chunks 0) (< max-idat-bytes 0) (< max-ancillary-bytes -1))")
    ("P22_val_bad_args_err_neg2" "png_validate_bad_args_and_magic_sig_rejected"
      "(< max-chunks 0) (< max-idat-bytes 0) (< max-ancillary-bytes 0))\n       (meta-fail meta -1))"
      "(< max-chunks 0) (< max-idat-bytes 0) (< max-ancillary-bytes 0))\n       (meta-fail meta -2))")
    ("P23_sig_len_7" "png_validate_bad_args_and_magic_sig_rejected" "(>= (- end pos) 8)" "(>= (- end pos) 7)")
    ("P24_sig_byte0_corrupt" "png_validate_bad_args_and_magic_sig_rejected" "(= (get-u8 buf pos) 137)" "(= (get-u8 buf pos) 136)")
    ("P25_sig_byte1_corrupt" "png_validate_bad_args_and_magic_sig_rejected"
      "(= (get-u8 buf (+ pos 1)) 80)" "(= (get-u8 buf (+ pos 1)) 81)")
    ("P26_sig_byte2_corrupt" "png_validate_bad_args_and_magic_sig_rejected"
      "(= (get-u8 buf (+ pos 2)) 78)" "(= (get-u8 buf (+ pos 2)) 79)")
    ("P27_sig_byte3_corrupt" "png_validate_bad_args_and_magic_sig_rejected"
      "(= (get-u8 buf (+ pos 3)) 71)" "(= (get-u8 buf (+ pos 3)) 72)")
    ("P28_sig_byte4_corrupt" "png_validate_bad_args_and_magic_sig_rejected"
      "(= (get-u8 buf (+ pos 4)) 13)" "(= (get-u8 buf (+ pos 4)) 14)")
    ("P29_sig_byte5_corrupt" "png_validate_bad_args_and_magic_sig_rejected"
      "(= (get-u8 buf (+ pos 5)) 10)" "(= (get-u8 buf (+ pos 5)) 11)")
    ("P30_sig_byte6_corrupt" "png_validate_bad_args_and_magic_sig_rejected"
      "(= (get-u8 buf (+ pos 6)) 26)" "(= (get-u8 buf (+ pos 6)) 27)")
    ("P31_sig_byte7_corrupt" "png_validate_bad_args_and_magic_sig_rejected"
      "(= (get-u8 buf (+ pos 7)) 10)" "(= (get-u8 buf (+ pos 7)) 11)")
    ("P32_alpha_allow_64" "png_chunk_frame_len_alpha_and_trunc_rejected"
      "(or (and (>= b 65) (<= b 90)) (and (>= b 97) (<= b 122)))" "(or (and (>= b 64) (<= b 90)) (and (>= b 97) (<= b 122)))")
    ("P33_alpha_allow_91" "png_chunk_frame_len_alpha_and_trunc_rejected"
      "(or (and (>= b 65) (<= b 90)) (and (>= b 97) (<= b 122)))" "(or (and (>= b 65) (<= b 91)) (and (>= b 97) (<= b 122)))")
    ("P34_alpha_allow_96" "png_chunk_frame_len_alpha_and_trunc_rejected"
      "(or (and (>= b 65) (<= b 90)) (and (>= b 97) (<= b 122)))" "(or (and (>= b 65) (<= b 90)) (and (>= b 96) (<= b 122)))")
    ("P35_alpha_allow_123" "png_chunk_frame_len_alpha_and_trunc_rejected"
      "(or (and (>= b 65) (<= b 90)) (and (>= b 97) (<= b 122)))" "(or (and (>= b 65) (<= b 90)) (and (>= b 97) (<= b 123)))")
    ("P36_frame_trunc_sub_11" "png_chunk_frame_len_alpha_and_trunc_rejected"
      "((> clen (- (- end cur) 12)) -4)" "((> clen (- (- end cur) 11)) -4)")
    ("P37_frame_len_2147483648" "png_chunk_frame_len_alpha_and_trunc_rejected"
      "((> clen 2147483647) -3)" "((> clen 2147483648) -3)")
    ("P38_frame_type_err_neg4" "png_chunk_frame_len_alpha_and_trunc_rejected"
      "((not (and (ascii-alpha? t0) (ascii-alpha? t1) (ascii-alpha? t2) (ascii-alpha? t3)\n                     (= (fxand t2 32) 0))) -3)"
      "((not (and (ascii-alpha? t0) (ascii-alpha? t1) (ascii-alpha? t2) (ascii-alpha? t3)\n                     (= (fxand t2 32) 0))) -4)")
    ("P93_frame_reserved_bit_t2_allow" "png_chunk_frame_len_alpha_and_trunc_rejected"
      "((not (and (ascii-alpha? t0) (ascii-alpha? t1) (ascii-alpha? t2) (ascii-alpha? t3)\n                     (= (fxand t2 32) 0))) -3)"
      "((not (and (ascii-alpha? t0) (ascii-alpha? t1) (ascii-alpha? t2) (ascii-alpha? t3))) -3)")
    ("P39_frame_trunc_err_neg3" "png_chunk_frame_len_alpha_and_trunc_rejected"
      "((> clen (- (- end cur) 12)) -4)" "((> clen (- (- end cur) 12)) -3)")
    ("P40_crc32_oob_ret_0" "png_crc32_and_frame_mismatch_exact"
      "(if (not (check-span (u8-vec-len buf) pos clen))\n      -1" "(if (not (check-span (u8-vec-len buf) pos clen))\n      0")
    ("P41_crc32_basis_m0_corrupt" "png_crc32_and_frame_mismatch_exact"
      "(m0 (fxand (fx- 0 (fxand x 1)) 1996959894))" "(m0 (fxand (fx- 0 (fxand x 1)) 1996959895))")
    ("P42_crc32_basis_m7_corrupt" "png_crc32_and_frame_mismatch_exact"
      "(m7 (fxand (fx- 0 (fxshr x 7)) 3988292384))" "(m7 (fxand (fx- 0 (fxshr x 7)) 3988292385))")
    ("P43_frame_crc_mismatch_err_neg4" "png_crc32_and_frame_mismatch_exact"
      "-5)\n          (t clen)))))" "-4)\n          (t clen)))))")
    ("P44_frame_crc_skip_check" "png_crc32_and_frame_mismatch_exact"
      "((and (png-crc-enabled? flags)\n                (not (= (png-crc32" "((and nil\n                (not (= (png-crc32")
    ("P45_ct0_drop_bd16" "png_ct_bd_exhaustive_matrix_and_bpp"
      "(0 (or (= bd 1) (= bd 2) (= bd 4) (= bd 8) (= bd 16)))" "(0 (or (= bd 1) (= bd 2) (= bd 4) (= bd 8)))")
    ("P46_ct2_allow_bd4" "png_ct_bd_exhaustive_matrix_and_bpp" "(2 (or (= bd 8) (= bd 16)))" "(2 (or (= bd 4) (= bd 8) (= bd 16)))")
    ("P47_ct3_allow_bd16" "png_ct_bd_exhaustive_matrix_and_bpp"
      "(3 (or (= bd 1) (= bd 2) (= bd 4) (= bd 8)))" "(3 (or (= bd 1) (= bd 2) (= bd 4) (= bd 8) (= bd 16)))")
    ("P48_ct6_allow_bd4" "png_ct_bd_exhaustive_matrix_and_bpp" "(6 (or (= bd 8) (= bd 16)))" "(6 (or (= bd 4) (= bd 8) (= bd 16)))")
    ("P49_bpp_ct6_mul3" "png_ct_bd_exhaustive_matrix_and_bpp" "(6 (* 4 bd))" "(6 (* 3 bd))")
    ("P50_parse_ihdr_len_err_neg7" "png_ct_bd_exhaustive_matrix_and_bpp"
      "((not (= clen 13)) (meta-fail meta -6))" "((not (= clen 13)) (meta-fail meta -7))")
    ("P51_decoded_allow_w0" "png_decoded_bytes_overflow_free_safe"
      "((or (< w 1) (> w 2147483647) (< h 1) (> h 2147483647) (< bpp 1)) -1)"
      "((or (< w 0) (> w 2147483647) (< h 1) (> h 2147483647) (< bpp 1)) -1)")
    ("P52_decoded_row_drop_filter_byte" "png_decoded_bytes_overflow_free_safe"
      "(row-bytes (+ 1 (/ (+ (* pw bpp) 7) 8)))" "(row-bytes (/ (+ (* pw bpp) 7) 8))")
    ("P53_decoded_row_round_down" "png_decoded_bytes_overflow_free_safe"
      "(row-bytes (+ 1 (/ (+ (* pw bpp) 7) 8)))" "(row-bytes (+ 1 (/ (* pw bpp) 8)))")
    ("P54_decoded_drop_overflow_guard" "png_decoded_bytes_overflow_free_safe"
      "(if (> ph (div-pos (max-fixnum) row-bytes))\n          -1" "(if (= 0 1)\n          -1")
    ("P94_decoded_adam7_drop_pass2" "png_decoded_bytes_overflow_free_safe" "(a2 (add-adam7-pass a1 w h bpp 4 8 0 8))" "(a2 a1)")
    ("P95_decoded_adam7_drop_pass6" "png_decoded_bytes_overflow_free_safe" "(a6 (add-adam7-pass a5 w h bpp 1 2 0 2))" "(a6 a5)")
    ("P96_decoded_adam7_allow_im2" "png_decoded_bytes_overflow_free_safe"
      "((= interlace 1)\n         (let* ((a1" "((>= interlace 1)\n         (let* ((a1")
    ("P55_ihdr_max_pixels_ge" "png_ihdr_pixel_and_decoded_bomb_caps"
      "((or (> w max-dim) (> h max-dim) (> h (div-pos max-pixels w))) (meta-fail meta -7))"
      "((or (> w max-dim) (> h max-dim) (>= h (div-pos max-pixels w))) (meta-fail meta -7))")
    ("P56_ihdr_max_dim_off_by_one" "png_ihdr_pixel_and_decoded_bomb_caps"
      "((or (> w max-dim) (> h max-dim) (> h (div-pos max-pixels w))) (meta-fail meta -7))"
      "((or (> w (+ max-dim 1)) (> h max-dim) (> h (div-pos max-pixels w))) (meta-fail meta -7))")
    ("P57_ihdr_drop_max_pixels" "png_ihdr_pixel_and_decoded_bomb_caps"
      "((or (> w max-dim) (> h max-dim) (> h (div-pos max-pixels w))) (meta-fail meta -7))"
      "((or (> w max-dim) (> h max-dim)) (meta-fail meta -7))")
    ("P58_ihdr_allow_bad_cm" "png_ihdr_pixel_and_decoded_bomb_caps"
      "((or (not (png-ct-bd-valid? ct bd)) (not (= cm 0)) (not (= fm 0))) (meta-fail meta -7))"
      "((or (not (png-ct-bd-valid? ct bd)) nil (not (= fm 0))) (meta-fail meta -7))")
    ("P59_ihdr_allow_bad_fm" "png_ihdr_pixel_and_decoded_bomb_caps"
      "((or (not (png-ct-bd-valid? ct bd)) (not (= cm 0)) (not (= fm 0))) (meta-fail meta -7))"
      "((or (not (png-ct-bd-valid? ct bd)) (not (= cm 0)) nil) (meta-fail meta -7))")
    ("P60_ihdr_allow_interlace_forbidden" "png_ihdr_pixel_and_decoded_bomb_caps"
      "((or (and (not (= im 0)) (not (= im 1))) (and (= im 1) (flag-set? flags 2)))" "((or (and (not (= im 0)) (not (= im 1))) nil)")
    ("P97_ihdr_decoded_ignore_im" "png_ihdr_pixel_and_decoded_bomb_caps"
      "(let ((dec (png-decoded-bytes w h ct bd im)))" "(let ((dec (png-decoded-bytes w h ct bd 0)))")
    ("P98_ihdr_meta5_interlace_zero" "png_ihdr_pixel_and_decoded_bomb_caps"
      "(meta-write meta (+ off 13) w h bd ct im dec 1 0 0)" "(meta-write meta (+ off 13) w h bd ct 0 dec 1 0 0)")
    ("P61_plte_allow_ct0" "png_plte_rules_and_prohibitions"
      "((or (= ct 0) (= ct 4) (> plte-entries 0) (> idat-state 0) has-trns) -8)"
      "((or (= ct 4) (> plte-entries 0) (> idat-state 0) has-trns) -8)")
    ("P62_plte_allow_ct4" "png_plte_rules_and_prohibitions"
      "((or (= ct 0) (= ct 4) (> plte-entries 0) (> idat-state 0) has-trns) -8)"
      "((or (= ct 0) (> plte-entries 0) (> idat-state 0) has-trns) -8)")
    ("P63_plte_allow_dup" "png_plte_rules_and_prohibitions"
      "((or (= ct 0) (= ct 4) (> plte-entries 0) (> idat-state 0) has-trns) -8)" "((or (= ct 0) (= ct 4) (> idat-state 0) has-trns) -8)")
    ("P64_plte_allow_after_idat" "png_plte_rules_and_prohibitions"
      "((or (= ct 0) (= ct 4) (> plte-entries 0) (> idat-state 0) has-trns) -8)"
      "((or (= ct 0) (= ct 4) (> plte-entries 0) has-trns) -8)")
    ("P65_plte_allow_after_trns" "png_plte_rules_and_prohibitions"
      "((or (= ct 0) (= ct 4) (> plte-entries 0) (> idat-state 0) has-trns) -8)"
      "((or (= ct 0) (= ct 4) (> plte-entries 0) (> idat-state 0)) -8)")
    ("P66_plte_allow_non_mult3" "png_plte_rules_and_prohibitions"
      "((or (< clen 3) (> clen 768) (not (= (mod clen 3) 0))) -8)" "((or (< clen 3) (> clen 768)) -8)")
    ("P67_plte_max_entries_bd4_17" "png_plte_rules_and_prohibitions" "(4 16)\n      (8 256)" "(4 17)\n      (8 256)")
    ("P68_trns_allow_dup" "png_trns_rules_and_prohibitions"
      "((or has-trns (> idat-state 0) (= ct 4) (= ct 6)) -8)" "((or (> idat-state 0) (= ct 4) (= ct 6)) -8)")
    ("P69_trns_allow_after_idat" "png_trns_rules_and_prohibitions"
      "((or has-trns (> idat-state 0) (= ct 4) (= ct 6)) -8)" "((or has-trns (= ct 4) (= ct 6)) -8)")
    ("P70_trns_allow_ct6" "png_trns_rules_and_prohibitions"
      "((or has-trns (> idat-state 0) (= ct 4) (= ct 6)) -8)" "((or has-trns (> idat-state 0) (= ct 4)) -8)")
    ("P71_trns_ct0_len_3" "png_trns_rules_and_prohibitions" "((= ct 0) (if (= clen 2) 0 -8))" "((= ct 0) (if (= clen 3) 0 -8))")
    ("P72_trns_ct3_allow_over_plte" "png_trns_rules_and_prohibitions"
      "((= ct 3) (if (and (> plte-entries 0) (>= clen 1) (<= clen plte-entries)) 0 -8))"
      "((= ct 3) (if (and (> plte-entries 0) (>= clen 1) (<= clen (+ plte-entries 1))) 0 -8))")
    ("P73_dup_ihdr_err_neg8" "png_unknown_critical_and_dup_ihdr_rejected" "((= tag 1229472850) -6)" "((= tag 1229472850) -8)")
    ("P74_unk_crit_allow" "png_unknown_critical_and_dup_ihdr_rejected" "((= (fxand t0 32) 0) -9)" "((= (fxand t0 32) 0) 0)")
    ("P75_anc_drop_iccp" "png_ancillary_bomb_and_dos_caps_rejected"
      "(or (= tag 1766015824) (= tag 2052348020) (= tag 1767135348))" "(or (= tag 2052348020) (= tag 1767135348))")
    ("P76_anc_ignore_forbid_flag4" "png_ancillary_bomb_and_dos_caps_rejected"
      "(if (or (flag-set? flags 4) (> clen max-ancillary-bytes)) -11 0)" "(if (or (flag-set? 0 4) (> clen max-ancillary-bytes)) -11 0)")
    ("P77_max_chunks_init_allow_0" "png_ancillary_bomb_and_dos_caps_rejected"
      "((<= max-chunks 0) (meta-fail meta -10))" "((< max-chunks 0) (meta-fail meta -10))")
    ("P78_scan_chunks_mono_break" "png_scan_chunks_dos_cap_monotonicity"
      "((>= chunks max-chunks) (meta-fail meta -10))" "((not (= chunks max-chunks)) (meta-fail meta -10))")
    ("P79_scan_missing_iend_err_neg8" "png_scan_chunks_iend_idat_and_trailing_rules"
      "((>= cur end) (meta-fail meta -4))" "((>= cur end) (meta-fail meta -8))")
    ("P80_scan_iend_nonempty_allow" "png_scan_chunks_iend_idat_and_trailing_rules"
      "((or (not (= clen 0)) (= idat-state 0) (<= idat-bytes 0)) (meta-fail meta -8))"
      "((or (= idat-state 0) (<= idat-bytes 0)) (meta-fail meta -8))")
    ("P99_scan_zero_idat_allow" "png_scan_chunks_iend_idat_and_trailing_rules"
      "((or (not (= clen 0)) (= idat-state 0) (<= idat-bytes 0)) (meta-fail meta -8))"
      "((or (not (= clen 0)) (= idat-state 0)) (meta-fail meta -8))")
    ("P100_scan_one_entry_plte_drop" "png_scan_chunks_state_step_universal"
      "(nplte (if (and (>= ores 1) (<= ores 256)) ores plte-entries))" "(nplte (if (and (> ores 1) (<= ores 256)) ores plte-entries))")
    ("P101_scan_sticky_trns_drop" "png_scan_chunks_state_step_universal"
      "(ntrns (or (= ores 1024) has-trns))" "(ntrns (= ores 1024))")
    ("P81_scan_trailing_allow_default" "png_scan_chunks_iend_idat_and_trailing_rules"
      "((and (not (flag-set? flags 1)) (< next-pos end)) (meta-fail meta -12))" "(nil (meta-fail meta -12))")
    ("P82_scan_nonconsec_idat_allow" "png_scan_chunks_iend_idat_and_trailing_rules"
      "((or (= idat-state 2) (and (= ct 3) (= plte-entries 0))) (meta-fail meta -8))"
      "((and (= ct 3) (= plte-entries 0)) (meta-fail meta -8))")
    ("P83_scan_max_idat_off_by_one" "png_scan_chunks_iend_idat_and_trailing_rules"
      "((> clen (- max-idat-bytes idat-bytes)) (meta-fail meta -10))"
      "((> clen (+ (- max-idat-bytes idat-bytes) 1)) (meta-fail meta -10))")
    ("P84_first_chunk_not_ihdr_err_neg8" "png_scan_chunks_iend_idat_and_trailing_rules"
      "((or (not (= (get-be32 buf (+ p0 4)) 1229472850)) (not (= clen 13)))\n                 (meta-fail meta -6))"
      "((or (not (= (get-be32 buf (+ p0 4)) 1229472850)) (not (= clen 13)))\n                 (meta-fail meta -8))")
    ("P85_valid_p_allow_neg1" "png_validate_wrapper_propagation"
      "(> (png-validate buf pos end flags max-dim max-pixels max-decoded-bytes\n                     max-chunks max-idat-bytes max-ancillary-bytes)\n       0)"
      "(> (png-validate buf pos end flags max-dim max-pixels max-decoded-bytes\n                     max-chunks max-idat-bytes max-ancillary-bytes)\n       -2)")
    ("P86_enc_size_72" "png_encode_1x1_rgba_error_leaves_dst_untouched"
      "(def png-encode-1x1-rgba-size () -> i64 73)" "(def png-encode-1x1-rgba-size () -> i64 72)")
    ("P87_enc_check_allow_r_256" "png_encode_1x1_rgba_error_leaves_dst_untouched"
      "((or (< r 0) (> r 255) (< g 0) (> g 255)" "((or (< r 0) (> r 256) (< g 0) (> g 255)")
    ("P88_enc_check_dst_72_ok" "png_encode_1x1_rgba_error_leaves_dst_untouched"
      "((< (- dst-len dst-off) 73) -13)" "((< (- dst-len dst-off) 72) -13)")
    ("P89_enc_into_touch_dst_on_err" "png_encode_1x1_rgba_error_leaves_dst_untouched"
      "(if (< (png-encode-1x1-rgba-check r g b a (u8-vec-len dst) dst-off) 0)\n      dst"
      "(if (< (png-encode-1x1-rgba-check r g b a (u8-vec-len dst) dst-off) 0)\n      (put-u8 dst dst-off 0)")
    ("P90_enc_drop_ihdr_cm_zero" "png_encode_1x1_rgba_roundtrip_and_0xAA_hygiene"
      "(+ p 25) 6) (+ p 26) 0)" "(+ p 25) 6) (+ p 26) 1)")
    ("P91_enc_drop_idat_filter_zero" "png_encode_1x1_rgba_roundtrip_and_0xAA_hygiene"
      "(+ p 47) 255) (+ p 48) 0))" "(+ p 47) 255) (+ p 48) 1))")
    ("P92_enc_adler_s1_corrupt" "png_encode_1x1_rgba_roundtrip_and_0xAA_hygiene"
      "(s1 (+ (+ (+ (+ 1 r) g) b) a))" "(s1 (+ (+ (+ (+ 2 r) g) b) a))")
    ("P102_adam7_pass7_y0_zero" "png_adam7_decoded_bytes_exact_spec"
      "(add-adam7-pass a6 w h bpp 0 1 1 2)" "(add-adam7-pass a6 w h bpp 0 1 0 2)")
    ("P103_scan_chunk_cap_low_byte" "png_scan_chunks_dos_cap_monotonicity"
      "((>= chunks max-chunks) (meta-fail meta -10))" "((>= chunks (mod max-chunks 256)) (meta-fail meta -10))"))))
