;; Counterexamples: a fault of mutants.sexp, and an input for which the committed statement `h` of its theorem is false
;; over the faulty source. Every public theorem has one. `!` is a premise that the kernel evaluates.
;; bench/verify/refute/lean_claims.aln checks them.
(claims
  (cases
    ("X01_meta_new_slots_15" "h.1")
    ("X02_meta_new_init_0" "h.2 0")
    ("X03_meta_fail_slot1_0" "(h (List.replicate 16 0)! 0).2.2 1")
    ("X04_meta_fail_slot15_0" "(h (List.replicate 16 0)! 0).2.2 15")
    ("X05_flags_hi_8" "h.1 8")
    ("X06_flags_lo_m1" "h.1 (-1)")
    ("X07_der_allow_indef_80"
      "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 128, 1] 41 42!).1")
    ("X08_alg_allow_tag0"
      "h.2.2.2.2.2.2.2.2.1 [0, 0, 0, 0, 0, 0, 0, 48, 13, 6, 1, 0, 0, 72, 0, 0, 0, 0, 0, 0, 0, 0] 7 22 _ _ rfl! rfl")
    ("X09_der_allow_5_octets" "(h [133] 0 1!).2.2.1")
    ("X10_der_allow_lead_zero" "(h [0, 0, 0, 0, 132, 0, 0, 1, 0] 4 9!).2.2.2.1")
    ("X11_der_allow_k4_highbit" "(h [0, 0, 132, 255, 0, 0, 0] 2 7!).2.2.2.2.1")
    ("X12_der_allow_nonmin_long" "(h [129, 127] 0 2!).2.2.2.2.2")
    ("X13_ver_allow_explicit_v1" "(h [160, 3, 2, 1, 0] 0 5 0!).1")
    ("X14_ver_allow_v4" "(h [160, 3, 2, 1, 3] 0 5 0!).1")
    ("X15_ver_reqv3_allow_v2" "(h [160, 3, 2, 1, 1] 0 5 1!).2.2")
    ("X16_ver_reqv3_allow_v1" "(h [0, 0, 0, 0, 0] 0 5 1!).2.1")
    ("X17_alg_sub_wrong_code"
      "(h [0, 0, 0, 0, 0, 0, 160, 3, 2, 1, 1, 2, 1, 1, 48, 13, 6, 9, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5, 0] 6 29 0 0 0 0
      (List.replicate 16 0)!!!!!).1")
    ("X18_slice_eq_len_drop"
      "(h [0, 0, 0, 0, 2, 1, 0, 48, 13, 6, 9, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5, 0] 4 22 0 0 2 0 (List.replicate 16
      0)!!!!!).2 0 0 0 1")
    ("X19_v1_allow_uid" "(h [0, 129] 1 2 0!).1")
    ("X20_v2_allow_exts" "(h [0, 0, 163] 2 3 0!).2.2.2.1")
    ("X21_v1_allow_exts" "(h [0, 0, 163] 2 3 0!).2.2.1")
    ("X22_allow_empty_exts" "(h [0, 0, 0, 0, 163, 2, 48, 0] 4 _ 0!).2.2.2.2 rfl")
    ("X23_outer_sig_allow_unused" "h.2.2.2.2.2.2.2.2.1")
    ("X24_outer_allow_trail_default" "h.2.2.2.2.2.2.2.1")
    ("X25_serial_allow_neg" "(h [167] 0 1 0!).1")
    ("X26_serial_allow_zero_default" "(h [0] 0 _ 0!).2.1 rfl")
    ("X27_serial_allow_nonmin_zero" "(h [0, 0] 0 2 0!).2.2.1")
    ("X28_serial_allow_21_octets" "(h [0, 129, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 21 0!).2.2.2")
    ("X30_leap_drop_div100" "h.1 100")
    ("X31_leap_drop_div400" "h.1 0")
    ("X32_days_bad_month_30" "h.2.1 0 0")
    ("X33_gentime_allow_pre2050" "h.2.2.1 [0, 0, 50, 48, 52, 57, 49, 50, 51, 49, 50, 51, 53, 57, 53, 57, 90] 2")
    ("X35_enc_val_allow_inverted" "h.2.2.2.1 20500101000000 20240229000000")
    ("X36_utctime_century_1900" "h.2.2.2.2.2.2.2.1")
    ("X37_dup_oid_drop" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("X38_crit_allow_false_wire" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("X39_bc_allow_pathlen_noca" "(h [48, 4, 0, 0, 0, 0] 0 6).1 2")
    ("X40_bc_allow_explicit_false" "(h [48, 3, 1, 1, 0] 0 5).2.1 _ _ rfl!!!! rfl")
    ("X41_bc_allow_pathlen_65" "(h [48, 6, 1, 1, 255, 2, 1, 65] 0 8).2.2.1 _ _ _ rfl!!!! rfl!!!! rfl")
    ("X42_enc_bc_allow_noca_pl" "(h [] 0 0).2.2.2.1 0")
    ("X43_enc_bc_allow_pl_65" "(h [] 0 0).2.2.2.2 65")
    ("X44_ku_allow_kcs_noca" "h.1 (-1) 0 1024 false")
    ("X45_ku_wrong_kcs_mask" "h.1 (-1) 0 1024 false")
    ("X46_ku_allow_zero_val" "h.2.2.1 [0, 3, 2, 7, 0] 1 5 _ rfl")
    ("X47_enc_ku_allow_zero" "h.2.2.2.2 0")
    ("X48_unk_crit_allow" "h.2.1 [] 0 0 0 0 0 0 false")
    ("X50_san_dns_allow_nul" "h.2.2.1 [] 0 1 0")
    ("X51_san_dns_allow_sp" "h.2.2.1 wValOk 0 2 1")
    ("X52_san_dns_allow_del" "h.2.2.1 [48, 127] 0 2 1")
    ("X54_san_ip_allow_8" "h.2.2.2.2.1 [135, 8, 0, 0, 0, 0, 0, 0, 0, 0] 0 10 1 _!!!! rfl")
    ("X55_san_ip_drop_16" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("X56_enc_san_allow_nul" "h.2.2.2.2.2.1 [0] 0 1 0 0 0")
    ("X57_tag_allow_constr_univ" "h.2.2.2.2.1 33")
    ("X58_der_len_size_max_hi" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("X59_enc_san_size_allow_0" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("X60_wrapper_valid_p_ge_m1" "(h [] 0 0 0 0 0).2.1")
    ("X61_wrapper_val_empty_m1" "(h [] 0 0 0 1 0).1")
    ("X62_cap_oversize_m1" "(h [0, 0] 0 2 0 1 0).1")
    ("X63_meta_rc_small_0" "(h [] 0 0 0 0 0 []!).2")
    ("X64_enc_bc_ca_byte_0" "h.2.2.2.2.2.1")
    ("X65_enc_ku_ctz_corrupt" "h.2.2.2.2.2.2.2.1")
    ("X66_enc_val_gen_tag" "h.2.1")
    ("X67_san_allow_a2" "h.1 162")
    ("X68_san_allow_a7" "h.1 167")
    ("X70_known_crit_allow_30_nc" "h.1 [85, 29, 30] 0 3")
    ("X72_eku_allow_empty" "h.2.2 [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 48, 0] 12 14 _ rfl")
    ("X73_ku_drop_ctz_check" "h.2.2.1 [3, 2, 0, 128] 0 4 _ rfl")
    ("X74_ku_allow_undef_bits" "h.2.2.2.1 [3, 3, 0, 0, 1] 0 5 _ rfl")
    ("X75_enc_ku_allow_undef_bit" "h.2.2.2.2 129")
    ("X76_pathlen_drop_kcs_req" "h.2.1 0 0 0 false")
    ("X77_name_allow_empty_iss" "h.1 [48, 0] 0 2 _ rfl")
    ("X79_name_allow_cn_nul" "h.2.2.2.2.2.2.1 [] 0")
    ("X80_alg_allow_tag32" "h.2.2.2.2.1 32")
    ("X81_utf8_allow_overlong_c0" "h.2.2.2.1 [1, 1, 1, 1, 1, 1, 1, 1, 1, 192, 128] 0 11 9")
    ("X82_rdn_drop_set_order"
      "h.2.2.2.2.2.2.2.2.2.2.2.2.1 [48, 13, 6, 9, 42, 134, 72, 132, 32, 0, 0, 1, 11, 69, 0, 0, 255, 8, 44, 85, 0, 15,
      2, 2, 7, 176, 32, 130, 0, 0, 14, 28, 0, 100, 0, 0, 0, 0, 0, 64, 47, 167, 130, 0, 15, 0, 255, 0, 182, 23, 13, 50,
      53, 48, 49, 48, 49, 48, 48, 255, 48, 48, 48, 90, 48, 34, 48, 12, 6, 3, 85, 29, 19, 165, 1, 255, 4, 2, 43, 48, 0,
      44, 0, 3, 2, 1, 200, 0, 48, 7, 6, 3, 85, 4, 3, 0, 0, 1, 0, 5, 21, 48, 13, 6, 9, 48, 129, 147, 48, 125, 160, 3,
      2, 1, 2, 2, 1, 1, 48, 13, 6, 9, 42, 134, 72, 134, 247, 13, 1, 1, 11, 5, 0, 48, 13, 49, 11, 48, 9, 6, 3, 85, 4,
      3, 19, 2, 67, 65, 48, 32, 23, 13, 50, 52, 48, 50, 50, 57, 48, 48, 48, 48, 48, 48, 90, 24, 15, 50, 48, 53, 48,
      48, 49, 48, 49, 48, 48, 48, 48, 48, 48, 90, 48, 13, 49, 11, 48, 9, 6, 3, 85, 4, 3, 19, 2, 67, 65, 48, 21, 48,
      13, 6, 9, 42, 134, 72, 134, 247, 13, 1, 1, 11, 5, 0, 3, 4, 0, 1, 2, 3, 163, 13, 48, 11, 48, 9, 6, 3, 85, 29, 30,
      4, 2, 48, 0] 224 235 0 2 1 _!!! rfl")
    ("X83_atv_skip_constr_der"
      "h.2.2.2.2.2.2.2.2.2.2.2.1 [48, 11, 6, 3, 0, 0, 0, 48, 4, 0, 0, 0, 0] 0 13 _ _ _ rfl! rfl!!!! rfl")
    ("X84_san_a4_skip_validate_name" "h.2.2.2.2.2.2.1 [0, 0, 0, 1] 3 0 4")
    ("X85_san_a0_skip_explicit_0" "h.2.2.2.2.2.2.2.1 [0, 0, 6, 3, 0, 0, 0] 2 7 _ rfl")
    ("X86_san_a5_skip_ediparty" "h.2.2.2.2.2.2.2.2.1 wValOk 0 0 1")
    ("X87_san_a5_allow_missing_1" "h.2.2.2.2.2.2.2.2.2.1 [] 0 _ rfl")
    ("X88_der_canon_skip_nested" "h.2.2.2.2.2.2.2.2.2.2.2.1 [48, 1, 0] 0 3 0 0 0 0 0 1 1 _!!!! rfl")
    ("X89_prim_bool_allow_01" "h.2.2.2.2.2.2.2.2.2.2.2.2.1 [0, 0, 1] 2")
    ("X90_prim_printable_allow_at" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("X91_prim_int_allow_nonmin" "h.2.2.2.2.2.1 [] 2 0 2")
    ("X92_tag_allow_prim_seq" "h.2.2.2.2.1 16")
    ("X93_der_canon_skip_empty_depth"
      "h.2.2.2.2.2.2.2.2.2.2.1 [0, 0, 0, 0, 0, 0, 0, 0, 161, 0, 1] 8 10 4 0 0 0 0 0 3 _!!!! rfl")
    ("X94_rdn_reject_equal_atvs" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2")
    ("X95_t61_allow_ff" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("X96_bmp_allow_surrogate" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("X97_univ_allow_gt_10ffff" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("X98_univ_allow_surrogate" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("X99_tag_allow_reserved_0f" "h.2.2.2.2.1 15")
    ("X100_prim_enum_skip_int_check" "h.2.2.2.2.2.1 [] 10 0 0")
    ("X101_t61_allow_dangling_diacritic"
      "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("X102_prim_rel_oid_skip_check"
      "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("X103_empty_input_keeps_stale_meta"
      "(h [] 0 0 0 10 10 (List.replicate 16 (7 : Int)) (List.replicate 16 (8 : Int)) rfl rfl).1")
    ("X104_key_usage_size_6" "h.2.2.2.2.2.1 32896")
    ("X105_cert_cap_rejects_small_cert"
      "(h (wCert wV3 [2, 1, 42] wAlg256 wValOk (wExts (wBcCa [2, 1, 2] ++ wKu [1, 6])) wAlg256 wSig) 0 (aU8VecLenTyped
      (wCert wV3 [2, 1, 42] wAlg256 wValOk (wExts (wBcCa [2, 1, 2] ++ wKu [1, 6])) wAlg256 wSig)) 0 (aU8VecLenTyped
      (wCert wV3 [2, 1, 42] wAlg256 wValOk (wExts (wBcCa [2, 1, 2] ++ wKu [1, 6])) wAlg256 wSig)) 4096 32!!)")))
