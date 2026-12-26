;; Counterexamples: a fault of mutants.sexp, and an input for which the committed statement `h` of its theorem is false
;; over the faulty source. Every public theorem has one. `!` is a premise that the kernel evaluates.
;; bench/verify/refute/lean_claims.aln checks them.
(claims
  (cases
    ("P01_flags_allow_neg1" "(h (-1)).1")
    ("P02_flags_allow_32" "(h 32).1")
    ("P03_crc_policy_drop_override16" "(h 24).2.1")
    ("P04_crc_policy_invert_skip8" "(h 0).2.1")
    ("P05_max_fixnum_off_by_one" "(h [] 0 0 0 0 0 0).1")
    ("P06_check_bounds_pos_neg1" "(h [] 0 (-1) 0 0 0 0).2.2.2.2.1")
    ("P07_check_bounds_end_over_n" "(h [] 169 0 170 0 0 0).2.2.2.2.1")
    ("P08_check_span_pos_neg1" "(h [] 0 (-1) 0 0 0 0).2.2.2.2.2")
    ("P09_check_span_k_over" "(h [] 16 1 0 16 0 0).2.2.2.2.2")
    ("P10_check_bounds_pos_over_end" "(h [] 0 1 0 0 0 0).2.2.2.2.1")
    ("P11_meta_rc_short_return_0" "((h [] 0 0 0 0 0 0 0 0 0 0 0).2.1!).1")
    ("P12_meta_rc_short_thresh_9" "((h [0, 0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 0 0 0 0 0 0 0 0).2.1!).1")
    ("P13_meta_fail_stale_slot1" "((h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 0 0 0 0 0 0 0 0).2.2.2.2.2!).2.2.1 1")
    ("P14_meta_fail_stale_slot9" "((h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 0 0 0 0 0 0 0 0).2.2.2.2.2!).2.2.1 9")
    ("P15_meta_new_len_9" "(h [] 0 0 0 0 0 0 0 0 0 0 0).1")
    ("P16_val_max_dim_neg1" "(h [] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 (-1) 0 0 0 0 0!).1")
    ("P17_val_max_pixels_neg1" "(h [] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 0 (-1) 0 0 0 0!).1")
    ("P18_val_max_dec_neg1" "(h [] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 0 0 (-1) 0 0 0!).1")
    ("P19_val_max_chunks_neg1" "(h [] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 0 0 0 (-1) 0 0!).1")
    ("P20_val_max_idat_neg1" "(h [] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 0 0 0 0 (-1) 0!).1")
    ("P21_val_max_anc_neg1" "(h [] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 0 0 0 0 0 (-1)!).1")
    ("P22_val_bad_args_err_neg2" "(h [] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 1 0 0 0 0 0 0 0!).1")
    ("P23_sig_len_7" "(h [137, 80, 78, 71, 13, 10, 26, 10] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 7 0 0 0 0 0 0 0!).2")
    ("P29_sig_byte5_corrupt"
      "(h [137, 80, 78, 71, 13, 11, 26, 10] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 8 0 0 0 0 0 0 0!).2")
    ("P32_alpha_allow_64" "(h [] 0 0 0 64).1")
    ("P33_alpha_allow_91" "(h [] 0 0 0 91).1")
    ("P34_alpha_allow_96" "(h [] 0 0 0 96).1")
    ("P35_alpha_allow_123" "(h [] 0 0 0 123).1")
    ("P36_frame_trunc_sub_11" "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 13, 73, 72, 68, 82] 8 32 0 0).2.2.2.2")
    ("P38_frame_type_err_neg4" "(h [] 0 12 0 0).2.2.2.1")
    ("P93_frame_reserved_bit_t2_allow" "(h [0, 0, 0, 0, 73, 68, 115, 84] 0 12 0 0).2.2.2.1")
    ("P39_frame_trunc_err_neg3" "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 13, 73, 72, 68, 82] 8 32 0 0).2.2.2.2")
    ("P40_crc32_oob_ret_0" "(h [] 0 1 0 0 0).1")
    ("P41_crc32_basis_m0_corrupt" "(h [] 0 0 0 0 0).2.1.1")
    ("P42_crc32_basis_m7_corrupt" "(h [] 0 0 0 0 0).2.1.2.2.2.2.2.2.2")
    ("P43_frame_crc_mismatch_err_neg4"
      "((h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 73, 72, 68, 82] 0 0 8 20 0).2.2.2.2.2!!!!!!!!).1")
    ("P44_frame_crc_skip_check"
      "((h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 73, 72, 68, 82] 0 0 8 20 0).2.2.2.2.2!!!!!!!!).1")
    ("P45_ct0_drop_bd16" "(h 0 16).1")
    ("P46_ct2_allow_bd4" "(h 2 4).1")
    ("P47_ct3_allow_bd16" "(h 3 16).1")
    ("P48_ct6_allow_bd4" "(h 6 4).1")
    ("P49_bpp_ct6_mul3" "((h 6 8).2.2.1!).2.2")
    ("P50_parse_ihdr_len_err_neg7" "(h 0 0).2.2.2 [] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 0 0 0")
    ("P51_decoded_allow_w0" "(h 0 1 0 1 0).1")
    ("P52_decoded_row_drop_filter_byte" "(((h 1 1 0 1 0).2.1!!!!!).2!).1")
    ("P53_decoded_row_round_down" "(((h 1 1 0 1 0).2.1!!!!!).2!).1")
    ("P54_decoded_drop_overflow_guard" "((h 883265815 1766015824 0 8 30).2.1!!!!!).1")
    ("P94_decoded_adam7_drop_pass2" "(h 0 0 0 0 0).2.2.2.2.1")
    ("P95_decoded_adam7_drop_pass6" "(h 0 0 0 0 0).2.2.2.1")
    ("P96_decoded_adam7_allow_im2" "(h 1 1 0 1 2).1")
    ("P55_ihdr_max_pixels_ge"
      "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1, 1] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
      16 0 1 1 2).2")
    ("P57_ihdr_drop_max_pixels"
      "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1, 1] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
      16 0 1 0 2).1")
    ("P60_ihdr_allow_interlace_forbidden"
      "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0, 0, 1] [0, 0, 0, 0, 0, 0,
      0, 0, 0, 0] 16 2 1 1 2).1")
    ("P97_ihdr_decoded_ignore_im"
      "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 90, 0, 0, 0, 1, 1, 0, 0, 0, 1] [0, 0, 0, 0, 0, 0,
      0, 0, 0, 0] 16 0 90 90 17).2")
    ("P98_ihdr_meta5_interlace_zero"
      "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0, 0, 1] [0, 0, 0, 0, 0, 0,
      0, 0, 0, 0] 16 0 1 1 2).2")
    ("P61_plte_allow_ct0" "(h 0 0 69 0 0 false).2.1")
    ("P62_plte_allow_ct4" "(h 4 0 3 0 0 false).2.1")
    ("P63_plte_allow_dup" "(h 1 0 3 0 1 false).2.1")
    ("P64_plte_allow_after_idat" "(h 1 0 21 1 0 false).2.1")
    ("P65_plte_allow_after_trns" "(h 1 0 3 0 0 true).2.1")
    ("P66_plte_allow_non_mult3" "(h 1 0 4 0 0 false).2.2.1")
    ("P67_plte_max_entries_bd4_17" "(h 0 0 0 0 0 false).1.2.2.1")
    ("P68_trns_allow_dup" "(h 3 1 0 1 true).1")
    ("P69_trns_allow_after_idat" "(h 0 2 1 0 false).1")
    ("P71_trns_ct0_len_3" "((h 0 2 0 0 false).2!!).1")
    ("P72_trns_ct3_allow_over_plte" "((h _ 10 0 9 _).2 rfl!).2.2.1 rfl")
    ("P73_dup_ihdr_err_neg8" "(h 0 0 0 0 0 0 0 0 0 false).1")
    ("P74_unk_crit_allow" "((h 0 0 0 0 0 0 0 0 0 false).2!!!!!!).1")
    ("P75_anc_drop_iccp" "(h 1766015824 0 0 0 0 0 0 0 0 false).1")
    ("P76_anc_ignore_forbid_flag4" "(h 1766015824 0 0 4 0 0 0 0 0 false).2.1")
    ("P77_max_chunks_init_allow_0"
      "(h 0 0 0 0 0 0 0 0 0 false).2.2.2 [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] [0, 0,
      0, 0, 0, 0, 0, 0, 0, 0] 0 20 0 0 0 0 0")
    ("P79_scan_missing_iend_err_neg8" "(h [] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 0 0 0 0 0 0 0 0 0 0 false!).1")
    ("P80_scan_iend_nonempty_allow"
      "((h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 73, 69, 78, 68] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 13 26 8
      0 0 1 0 0 0 1 1 0 1 false!).2.1 _!!!!! rfl!).1")
    ("P99_scan_zero_idat_allow"
      "((h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130] [0, 0, 0, 0, 0, 0, 0,
      0, 0, 0] 13 25 0 0 0 1 0 0 0 1 0 0 1 false!).2.1 _!!!!! rfl!).1")
    ("P101_scan_sticky_trns_drop"
      "(h [0, 0, 0, 0, 116, 69, 88, 116, 150, 66, 197, 133, 0, 0, 0, 1, 73, 68, 65, 84, 0, 40, 56, 125, 232, 0, 0, 0,
      0, 73, 69, 78, 68, 174, 66, 96, 130] (List.replicate 10 0) 0 37 0 2 8 10 100 100 1 0 0 0 10 0 true!).1")
    ("P81_scan_trailing_allow_default"
      "((h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130] [0, 0, 0, 0, 0, 0, 0,
      0, 0, 0] 13 26 0 0 0 1 0 0 0 1 1 0 1 false!).2.1 _!!!!! rfl!).2.1")
    ("P82_scan_nonconsec_idat_allow"
      "((h [0, 0, 0, 0, 73, 68, 65, 84] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 12 8 0 0 1 0 0 0 2 0 0 1 false!).2.2.1 _!!!!!
      rfl!).1")
    ("P83_scan_max_idat_off_by_one"
      "((h [0, 0, 0, 0, 73, 68, 65, 84] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 12 8 0 0 1 25 0 0 0 26 0 1 false!).2.2.1
      _!!!!! rfl!).2")
    ("P84_first_chunk_not_ihdr_err_neg8"
      "(h [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 0, 73, 72, 80, 82, 0, 0, 0, 0] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0
      20 8 0 0 1 0 0 0 0 0 0 0 false!).2.2.2 0 0 0 0 _!!!!!!!!!!!!!!! rfl")
    ("P85_valid_p_allow_neg1" "(h [] 0 0 32 0 0 0 0 0 0 (-1)!).2.1")
    ("P86_enc_size_72" "(h 0 0 0 0 0 0 []).1")
    ("P87_enc_check_allow_r_256" "(h 256 0 0 0 0 0 []).2.1")
    ("P88_enc_check_dst_72_ok" "(h 0 0 0 0 78 6 []).2.2.1")
    ("P89_enc_into_touch_dst_on_err" "(h 0 0 0 0 0 0 [1]).2.2.2.2.1")
    ("P90_enc_drop_ihdr_cm_zero" "h.2.2.2.2.2.1")
    ("P91_enc_drop_idat_filter_zero" "h.2.2.2.2.2.1")
    ("P92_enc_adler_s1_corrupt" "h.2.2.2.2.2.2")
    ("P102_adam7_pass7_y0_zero" "(h 1 1 0 8 100!!!!!).2.2.1")
    ("P103_scan_chunk_cap_low_byte"
      "h [0, 0, 0, 1, 73, 68, 65, 84, 0, 40, 56, 125, 232, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
      (List.replicate 10 0) 0 25 0 2 8 255 256 100 100 100 100")))
