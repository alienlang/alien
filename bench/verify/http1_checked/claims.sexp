;; Counterexamples: a fault of mutants.sexp, and an input for which the committed statement `h` of its theorem is false
;; over the faulty source. Every public theorem has one. `!` is a premise that the kernel evaluates.
;; bench/verify/refute/lean_claims.aln checks them.
(claims
  (cases
    ("H01_tchar_allow_space" "h 32")
    ("H02_tchar_allow_del" "h 127")
    ("H03_tchar_allow_colon" "h 58")
    ("H04_tchar_allow_quote" "h 34")
    ("H05_vchar_allow_space" "h 32")
    ("H06_vchar_allow_del" "h 127")
    ("H07_fval_allow_lf" "h 10 false")
    ("H08_fval_allow_del" "h 127 false")
    ("H09_fval_always_obs" "h 128 false")
    ("H10_hex_upper_off" "(h 65).2.1")
    ("H11_hex_lower_hi" "(h 103).2.2.2")
    ("H12_hex_digit_off" "(h 48).1")
    ("H13_flags_lo_m1" "(h (-1)).1")
    ("H14_flags_hi_4" "(h 4).1")
    ("H15_flag_const_http10" "(h 0).2.1")
    ("H16_flag_const_obs" "(h 0).2.2")
    ("H17_meta_err_stale_hdr" "(h [0, 0, 0, 0, 0, 0, 0, 0] 0!).2.1")
    ("H18_meta_err_stale_cl" "(h [0, 0, 0, 0, 0, 0, 0, 0] 0!).2.2.2.1")
    ("H21_req_meta_len_9" "h.1.1")
    ("H22_rsp_meta_len_9" "h.2.2.2.2.2.2.1.1")
    ("H23_chk_meta_len_9" "h.2.2.2.2.2.1.1")
    ("H29_err3_bare_lf"
      "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 10] 31 32 0 1
      false!!).1")
    ("H30_err3_bare_cr" "(h [0, 13] 1 2 3 1 false!!).2.1")
    ("H36_err5_target_cap" "h.2.1.1")
    ("H39_err6_ws_before_colon"
      "h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 32, 58] 0 100 102 2")
    ("H41_err7_obs_fold_code"
      "h [0, 0, 0, 32, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 13, 10] 3 16 16 0 0 0 0 0 0 0 0 0 1 false false false false false
      [0, 0, 0, 0, 0, 0, 0, 0]")
    ("H45_err9_dup_cl_bypass"
      "h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 67, 111, 110, 116, 101, 110,
      116, 45, 76, 101, 110, 103, 116, 104, 58] 26 41 0 0 0 0 false false")
    ("H48_err11_cl_after_te"
      "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 67, 111, 110, 116, 101,
      110, 116, 45, 76, 101, 110, 103, 116, 104, 58] 27 42 0 0 0 0 false false!!).1 false")
    ("H49_err11_te_after_cl"
      "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 84, 114, 97, 110, 115, 102, 101,
      114, 45, 69, 110, 99, 111, 100, 105, 110, 103, 58] 25 43 0 0 0 0 false false!!).2 false")
    ("H50_err12_missing_host"
      "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 13, 10] 16 18 18 0 0 0 0 0 0 0 0 1 false false false false
      [0, 0, 0, 0, 0, 0, 0, 0]).1")
    ("H52_err13_max_headers" "h.2.2.1.1")
    ("H53_err13_head_cap_split" "h.2.2.2.1.1")
    ("H55_err13_max_trailers" "h.2.2.2.2.2.2.1")
    ("H61_err15_trailer_forb"
      "h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 72, 111, 115, 116, 58] 17 22 0 0 0 0 false false false
      false")
    ("H62_ci_ascii_lower_drop" "h.1")
    ("H63_wrap_req_checked_ge1000"
      "(h [88, 88, 88, 88, 88, 71, 69, 84, 32, 47, 112, 32, 72, 84, 84, 80, 47, 49, 46, 49, 13, 10, 72, 111, 115, 116,
      58, 32, 97, 13, 10, 13, 10] 0 33 0 0 0 2 1 33 0 0 0).2.2.2.1")
    ("H64_wrap_rsp_checked_ge1000"
      "(h [72, 84, 84, 80, 47, 49, 46, 49, 32, 50, 48, 48, 13, 10, 67, 111, 110, 116, 101, 110, 39, 45, 76, 101, 110,
      103, 116, 104, 58, 32, 48, 13, 10, 13, 10] 0 35 0 0 0 0 1 35 0 0 0).2.2.2.2.2.1")
    ("H65_wrap_chk_checked_ge1000"
      "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 48, 13, 10, 13, 10] 0 0 24 29 0 0 0
      0 0 0 0).2.2.2.2.2.2.2.1")
    ("H66_size_hex_rem13" "h.2.2.2.2.2.2.2.1")
    ("H67_size_hex_base15" "h.2.2.2.2.2.1")
    ("H71_size_chunk_overflow" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("H72_enc_status_hi_600" "(h (List.replicate 15 0) 0).1 600 [] 0")
    ("H73_enc_hdr_skip_fval" "(h [] 0).2.2.2.1")
    ("H74_enc_req_skip_target" "(h [] 0).2.2.2.2")
    ("H75_enc_req_corrupt_sp" "h.1.2.1")
    ("H76_enc_hdr_corrupt_colon" "h.1.2.1")
    ("H77_enc_chunk_corrupt_zero" "h.2.2")
    ("H78_cl_add_10_overflow" "h.2.2.2.2.2.2.2.1.2.2")
    ("H79_cl_parse_cap_plus1" "h.1 [0, 0, 0, 53] 3 4 4")
    ("H80_http10_te_allow"
      "h.1 [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 116, 82, 97, 78, 115, 70,
      101, 82, 45, 101, 78, 99, 79, 100, 73, 110, 71, 58] 26 44 false 0 false 0 false false 0")
    ("H81_http10_dup_host_allow" "h.2.2.2.2.1")
    ("H85_crlf_trailing_cr_m3" "(h.1 [0, 0, 0, 0, 13] _ 5 5 1 false!!).1! rfl")
    ("H86_chunk_trailing_cr_m3" "h.2.2.2.2.1")
    ("H87_target_allow_hash" "h.1 35")
    ("H88_host_port_allow_zero" "h.2.2.2.1.2.2.1")
    ("H89_host_port_hi_65536" "h.2.2.2.1.2.2.2.1")
    ("H90_host_reg_allow_space" "h.2.2.2.1.1")
    ("H91_chunk_ext_unclosed_qstr" "h.2.2.2.2.1.2.1")
    ("H92_chunk_ext_empty_val" "h.2.2.2.2.1.2.2.1")
    ("H93_meta_write_skip_s5" "h.2.2.2.1.2.2.2.2.2.1")
    ("H94_meta_write_skip_s6"
      "(h.2.2.1 [] 0 0 0 0 0 0 0 0 0 0 0 [0, 0, 0, 0, 0, 0, 1, 0] [0, 0, 0, 0, 0, 0, 0, 0]!!).1.2.2.2.2.2.2.1")
    ("H95_into_req_zero_tstart" "h.2.2.2.1.2.2.2.2.2.1")
    ("H96_into_chk_zero_bstart" "h.2.2.2.2.2.1.2.2.2.2.2")
    ("H97_host_ipv6_skip_check"
      "(h.1 [91, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 93] 0 48!!!).2")
    ("H98_host_ipv6_allow_short" "h.1.1")
    ("H99_host_ipv6_allow_triple_colon" "h.1.2.1")
    ("H100_host_num_reg_allow" "h.2.1 [48, 120] 0 2")
    ("H101_host_all_digit_allow" "h.2.1 [49,50,51] 0 3!!!!! (Or.inl!)")
    ("H107_rsp_304_cl_cap_max_body"
      "(h.2.2.1 [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 67, 111, 110, 116, 101, 110, 116, 45, 76, 101,
      110, 103, 116, 104, 58, 32, 49] 18 35 false 0 0!!!).2")
    ("H104_status_reject_no_sp" "h.2.2.2.2.2.2.1.1")
    ("H105_status_non_sp_after_code" "(h.2.2.2.2.2.1 [72, 84, 84, 80, 47, 49, 46, 49, 32, 50, 48, 48] 0 13 0!).2.2.2.2")
    ("H106_status_tab_after_ver" "(h.2.2.2.2.2.1 [72, 84, 84, 80, 47, 49, 46, 49, 9, 50, 48, 48] 0 12 0!).2.1")
    ("H107_status_short_code" "(h.2.2.2.2.2.1 [72, 84, 84, 80, 47, 49, 46, 49] 0 8 0!).1")
    ("H108_ctl_cr_accepted" "(h 13 false!)")
    ("H109_req_into_skips_flags"
      "(h ([71, 69, 84, 32, 47, 32, 72, 84, 84, 80, 47, 49, 46, 49, 13, 10, 72, 111, 115, 116, 58, 32, 97, 13, 10, 13,
      10]) 0 27 0 0 4 64 8 256 1024 1 1 (List.replicate 8 (0 : Int))!).1")
    ("H110_meta_rc_small_m2" "(h [] 0 0 0 0 0 1 1 1 1 1 1 []!).1")
    ("H111_req_cfg_error_code" "h.2.2.1")))
