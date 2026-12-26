;; Counterexamples: a fault of mutants.sexp, and an input for which the committed statement `h` of its theorem is false
;; over the faulty source. Every public theorem has one. `!` is a premise that the kernel evaluates.
;; bench/verify/refute/lean_claims.aln checks them.
(claims
  ;; Lemmas that definitions or statements use, so their proofs are checked even when proofs are skipped.
  (keep "sparseBuf_exists")
  (helpers "theorem utf8_nil : IsUtf8 [] := Exists.intro [] (And.intro (fun _ h => nomatch h) rfl)
theorem utf8_char_long (c : Nat) (h : 128 <= c) : 2 <= (utf8Char c).length := by
  unfold utf8Char
  rw [ite_eq_right (by omega)]
  split
  . simp
  . split
    . simp
    . simp
theorem not_utf8_one (b : Int) (hb : 128 <= b) : Not (IsUtf8 [b]) := by
  intro h
  cases h with
  | intro cs h =>
    cases cs with
    | nil => exact absurd h.2 (by simp)
    | cons c cs =>
      have e := h.2
      rw [List.flatMap_cons] at e
      by_cases hc : c < 128
      . have u : utf8Char c = [(c : Int)] := by unfold utf8Char; rw [ite_eq_left hc]
        rw [u] at e
        injection e with e1 _
        omega
      . have l := congrArg List.length e
        rw [List.length_append] at l
        have k := utf8_char_long c (by omega)
        simp only [List.length_cons, List.length_nil] at l
        omega
")
  (cases
    ("T01_flags_lo_m1" "(h (-1)).1")
    ("T02_flags_hi_16" "(h 16).1")
    ("T03_flag_const_links" "(h 0).2.1")
    ("T04_flag_const_pax" "(h 0).2.2.1")
    ("T05_flag_const_gnu" "(h 0).2.2.2.1")
    ("T06_flag_const_trailing" "(h 0).2.2.2.2")
    ("T07_meta_fail_stale_slot1" "((h [0, 0, 0, 0, 0, 0, 0, 0] 0).2.2!).2.2 1")
    ("T08_meta_fail_stale_slot7" "((h [0, 0, 0, 0, 0, 0, 0, 0] 0).2.2!).2.2 7")
    ("T09_meta_rc_len9" "((h [1, 0, 0, 0, 0, 0, 0, 0] 0).2.2!).1")
    ("T10_meta_write_len9" "((h [1, 0, 0, 0, 0, 0, 0, 0] 0).2.2!).1")
    ("T11_put_i64_skip_slot0" "h.2.2.2.2.2.2")
    ("T12_entries_new_stride5" "h.2.2.2.2.2.2")
    ("T13_max_entries_allow_0" "((h [] 0 0 0 0 0 0).1!).1")
    ("T14_max_entries_allow_65537" "((h [] 0 0 0 65537 0 0).1!).1")
    ("T15_max_entry_allow_neg" "((h [] 0 0 0 1 (-1) 0).1!).1")
    ("T16_max_total_allow_neg" "((h [] 0 0 0 1 0 (-1)).1!).1")
    ("T17_bounds_reject_empty" "((h [] 0 0 0 1 0 0).2!!!!!!!!!!!!).1")
    ("T18_bounds_allow_oob1" "((h [0, 0, 0, 0, 0, 0, 0, 0] 0 9 0 1 0 0).1!).1")
    ("T19_max_entry_reject_max" "((h [] 0 0 0 1 1152921504606846975 0).2!!!!!!!!!!!!).1")
    ("T20_valid_p_ge_neg1" "((h [] 0 0 0 0 0 0).1!).2")
    ("T21_meta_new_len7" "((h [] 0 0 0 1 0 0).2!!!!!!!!!!!!).1")
    ("T22_ceil512_exact_add512" "((h 0).2.1!!).2.1")
    ("T23_ceil512_pad_511" "((h 1).2.1!!).2.2.1")
    ("T24_add_bounded_overflow" "(h 1152921504606846465).2.2")
    ("T30_path_allow_lead_dbl_slash" "(h [47, 101] 0 2).2.1")
    ("T31_path_allow_dot_seg" "(h [46] 0 1).2.2.2.1")
    ("T32_path_allow_dotdot_seg" "(h [46, 46] 0 _).2.2.2.2.1 rfl")
    ("T33_path_allow_dot_end" "(h [46] 0 1).2.2.2.1")
    ("T34_path_allow_dotdot_end" "(h [46, 46] 0 _).2.2.2.2.1 rfl")
    ("T35_link_allow_dotdot_slash" "(h [46, 46, 47, 46, 46, 47, 101, 116, 99, 47, 112] 0 11).2.2.2.2.2.2.1")
    ("T36_dir_allow_nonzero_size" "h.2.2.2.2.2.1")
    ("T37_link_noflag_err_neg6" "(h 49 0 0 false!).1")
    ("T38_link_allow_without_flag" "(h 49 0 0 false!).1")
    ("T39_link_allow_nonzero_size"
      "(h 49 0 0 false!).2.2.2 [122, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 237] 0 1")
    ("T40_link_allow_abs_symlink" "(h [46] 0 1).2.2.2.1")
    ("T41_link_allow_dotdot_end_sym" "(h [46, 46] 0 _).2.2.2.2.1 rfl")
    ("T42_link_reject_valid_sub" "h.2.2.1")
    ("T43_flag_links_inverted" "h.1")
    ("T44_typeflag_allow_chardev" "(h 51 0 0 false).1")
    ("T45_typeflag_allow_blkdev" "(h 52 0 0 false).1")
    ("T46_typeflag_allow_fifo" "(h 54 0 0 false).1")
    ("T47_typeflag_allow_gpax" "h.2.2.2.1")
    ("T48_typeflag_allow_gnu_L" "h.2.2.2.2.1")
    ("T49_typeflag_err_neg7" "(h 51 0 0 false).1")
    ("T50_mode_allow_sticky_reg" "(h 0 512 0 false!).1")
    ("T51_mode_allow_sgid_link" "(h 49 512 1 false!).2.1")
    ("T52_mode_allow_suid_pax" "(h _ 512 2 _!).2.2.1 rfl! rfl")
    ("T53_mode_err_neg6" "h.2.2.2.2.1")
    ("T54_magic_allow_gnu_noflag" "h.2.2.1")
    ("T55_magic_reject_gnu_flag" "h.2.2.1")
    ("T56_magic_bad_err_neg4" "h.2.2.1")
    ("T57_chksum_disable_check"
      "(h [100, 47, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 48, 48, 48, 48, 55, 53, 53,
      0, 48, 48, 48, 48, 48, 48, 48, 0, 48, 48, 48, 48, 48, 48, 48, 0, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 0,
      48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 0, 48, 48, 55, 52, 51, 48, 0, 32, 53, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 103, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 117, 115, 116, 97, 114, 0, 48, 48] 0 0 0 0 0 0 0 0 0
      false!!!).1")
    ("T58_chksum_err_neg5"
      "(h [100, 47, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 48, 48, 48, 48, 55, 53, 53,
      0, 48, 48, 48, 48, 48, 48, 48, 0, 48, 48, 48, 48, 48, 48, 48, 0, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 0,
      48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 0, 48, 48, 55, 52, 51, 48, 0, 32, 53, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 103, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 117, 115, 116, 97, 114, 0, 48, 48] 0 0 0 0 0 0 0 0 0
      false!!!).1")
    ("T59_chksum_init_zero_no_blank" "h.2")
    ("T60_chksum_skip_tail_89" "h.2")
    ("T61_octal_reject_uid0" "h")
    ("T62_get_u8_skip_idx0" "h")
    ("T63_pax_noflag_err_neg9" "(h 0 0 false).1")
    ("T64_pax_allow_without_flag" "(h 0 0 false).1")
    ("T65_pax_allow_chained" "(h 0 2 false).2.1")
    ("T66_pax_chained_err_neg6" "(h 0 2 false).2.1")
    ("T67_pax_key_path_corrupt" "h.2.2.2.2")
    ("T68_pax_refused_record_code" "h.1")
    ("T69_pax_skip_val_check" "h.1")
    ("T70_pax_vpos_off_by_one" "h.2.2.2.2")
    ("T71_pax_vlen_include_lf" "h.2.2.2.2")
    ("T72_max_entries_off_by_one" "h")
    ("T73_data_max_entry_bypass" "h.1")
    ("T74_data_rem_total_bypass" "h.2.1")
    ("T75_data_trunc_err_neg11" "h.2.2")
    ("T76_eof_missing_2nd_err_neg12" "h.2.1")
    ("T77_data_pad_nonzero_allow" "h.2.2.1")
    ("T78_eof_allow_trailing_default" "h.2.2.2.1")
    ("T79_eof_consumed_wrong" "h.1")
    ("T80_entry_row_corrupt_data_off" "h.2.2.2.2.2.2")
    ("T82_enc_hdr_skip_path_check" "h.2.1")
    ("T83_enc_hdr_short_dst_allow" "h.2.2.1")
    ("T84_enc_hdr_into_corrupt_dst" "(h [] [] [] [0, 0, 0, 0, 0, 0, 0, 1] 0 0 0 0 0 0 0 0 0 0 0 0 7).1")
    ("T85_enc_eof_check_err_neg1" "((h [] [] [] [] 0 0 0 0 0 0 0 0 0 0 0 0 0).2.2!).1")
    ("T86_enc_eof_into_corrupt_dst" "((h [] [] [] [0, 0, 0, 0, 0, 0, 0, 1] 0 0 0 0 0 0 0 0 0 0 0 0 7).2.1!).2")
    ("T87_octal_reject_nul_devmajor" "h.2")
    ("T88_dir_trailing_slash_wrong_tf" "h.2.2.2.2.2.2")
    ("T89_pax_size_allow_desync" "(h [49, 48, 32, 115, 105, 122, 101, 61, 53, 10] 0 0 10 0 0).1")
    ("T90_pax_size_desync_err_neg5" "(h [49, 48, 32, 115, 105, 122, 101, 61, 53, 10] 0 0 10 0 0).1")
    ("T91_invalid_cap_skip_clear" "((h [0] [] 0 0 0 0 0 0 0 0).2.2!).2.1 0")
    ("T92_pax_val_allow_oversize_size" "(h [57,57,57,57,57,57,57,57,57,57,57,57] 0 0 0 0 12).2")
    ("T93_index_err_skip_clear" "((h [0] [] 0 0 0 1 0 0 0 0).2.1!!!!!!!!!!!!).2 0")
    ("T94_clear_slots_off_by_one" "((h [0, 0, 0, 0, 0, 0, 0, 0] [] 0 0 0 1 0 0 2 0).1!!!!).2 7")
    ("T95_clear_slots_zero_instead_neg1" "((h [0, 0, 0, 0, 0, 0, 0, 0] [] 0 0 0 1 0 0 2 0).1!!!!).2 7")
    ("T96_clear_slots_skip_first" "((h [0] [] 0 0 0 1 0 0 0 0).1!!!!).2 0")
    ("T97_invalid_args_code_m3" "h.1")
    ("T98_device_con_allow" "h [99, 111, 110]!")
    ("T99_device_prn_allow" "h [112, 114, 110]!")
    ("T100_device_aux_allow" "h [97, 117, 120]!")
    ("T101_device_nul_allow" "h [110, 117, 108]!")
    ("T102_device_conin_allow" "h [99, 111, 110, 105, 110, 36]!")
    ("T103_device_conout_allow" "h [99, 111, 110, 111, 117, 116, 36]!")
    ("T104_device_clock_allow" "h [99, 108, 111, 99, 107, 36]!")
    ("T105_device_com_allow" "h [99, 111, 109, 53]!")
    ("T106_device_lpt_allow" "h [108, 112, 116, 53]!")
    ("T107_device_port_0_allow" "h [99, 111, 109, 48]!")
    ("T108_device_port_9_allow" "h [108, 112, 116, 57]!")
    ("T109_device_com_sup_allow" "h [99, 111, 109, 194, 185]!")
    ("T110_device_lpt_sup_allow" "h [108, 112, 116, 194, 185]!")
    ("T111_device_sup1_allow" "h [99, 111, 109, 194, 185]!")
    ("T112_device_sup2_allow" "h [99, 111, 109, 194, 178]!")
    ("T113_device_sup3_allow" "h [99, 111, 109, 194, 179]!")
    ("T114_device_gap_ignored" "h.2.2.1")
    ("T115_device_stem_cap_6" "h [99, 111, 110, 111, 117, 116, 36]!")
    ("T116_device_utf8_ascii_128" "(h 128).1.2.2.2.2.2.2.2.2.1!!")
    ("T117_device_utf8_ascii_127" "(h 127).1.1!")
    ("T118_device_utf8_first_c1" "(h 193).1.2.2.2.2.2.2.2.2.1!!")
    ("T119_device_utf8_first_c2_refused" "(h 194).1.2.1!!")
    ("T120_device_utf8_first_df" "(h 223).1.2.1!!")
    ("T121_device_utf8_overlong_3" "(h 224).1.2.2.1!")
    ("T122_device_utf8_surrogate" "(h 237).1.2.2.2.1!")
    ("T123_device_utf8_first_ef" "(h 239).1.2.2.2.2.1!!!")
    ("T124_device_utf8_overlong_4" "(h 240).1.2.2.2.2.2.1!")
    ("T125_device_utf8_first_f3" "(h 243).1.2.2.2.2.2.2.1!!")
    ("T126_device_utf8_above_10ffff" "(h 244).1.2.2.2.2.2.2.2.1!")
    ("T127_device_utf8_first_f5" "(h 245).1.2.2.2.2.2.2.2.2.2!")
    ("T128_device_utf8_e0_second_9f" "(h 159).2 4 160 191 1!")
    ("T129_device_utf8_f0_second_8f" "(h 143).2 6 144 191 2!")
    ("T130_device_utf8_more_7f" "(h 127).2 1 128 191 0!")
    ("T131_device_utf8_ed_second_a0" "(h 160).2 5 128 159 1!")
    ("T132_device_utf8_f4_second_90" "(h 144).2 7 128 143 2!")
    ("T133_device_utf8_more_c0" "(h 192).2 1 128 191 0!")
    ("T134_device_utf8_last_byte_stays" "(h 128).2 1 128 191 0!")
    ("T135_device_utf8_three_bytes_short" "(h 128).2 2 128 191 1!")
    ("T136_device_utf8_four_bytes_short" "(h 128).2 3 128 191 2!")
    ("T137_device_stem_cut_at_end_allow" "(h [194] 0 1 (by omega) [194]!!!!).2 (not_utf8_one 194 (by omega))")
    ("T138_device_stem_cut_at_separator_allow" "(h [194, 47] 0 2 (by omega) [194]!!!!).2 (not_utf8_one 194 (by omega))")
    ("T139_device_stem_reads_past_slash" "(h [47, 255] 0 2 (by omega) []!!!!).1! utf8_nil")
    ("T140_device_stem_reads_past_dot" "(h [46, 255] 0 2 (by omega) []!!!!).1! utf8_nil")
    ("T141_device_stem_bad_byte_allow" "(h [178] 0 1 (by omega) [178]!!!!).2 (not_utf8_one 178 (by omega))")
    ("T142_device_com_before_non_utf8_allow" "h.2.1")
    ("T143_device_lpt_before_non_utf8_allow" "h.2.1")
    ("T144_device_scan_skips_first_byte" "h.2.1")
    ("T145_device_scan_dropped" "h.2.1")
    ("T146_device_upper_a_allow" "h.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("T147_device_upper_x_allow" "h.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("T148_device_before_slash_allow" "h.1")
    ("T149_device_before_dot_allow" "h.1")
    ("T150_device_below_dir_allow" "h.1")
    ("T151_device_in_extension_reject" "h.2.2.1")
    ("T152_device_space_no_gap" "h.2.2.1")
    ("T153_device_at_end_allow" "h.1")
    ("T154_device_check_dropped" "h.1")
    ("T155_chksum_accepts_smaller" "h.1")
    ("T156_octal_empty_field_code" "h.2.2.2")
    ("T157_device_check_symlink_only" "(h [99, 111, 110] 0 3 0 false 0 0 [99, 111, 110]!!!!!!).1")
    ("T158_device_scan_reads_nothing" "(h [99, 111, 109, 169, 246] 0 5 0 false 0 0 [99, 111, 109, 169, 246]!!!!!!).1")
    ("T159_device_scan_starts_inside" "(h [99, 111, 109, 178] 0 4 0 false 0 [99, 111, 109] [178]!! (not_utf8_one 178 (by omega))!!!!!).1")))
