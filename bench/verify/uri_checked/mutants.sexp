(suite
  (name "uri_checked")
  (source "lib/checked_net_mods/uri_checked.aln")
  (roots-file "bench/verify/uri_checked/uri_roots.txt")
  (roots-module "UriCheckedExtracted")
  (extracted-mod "UriCheckedExtracted")
  (proof-file "bench/verify/uri_checked/UriCheckedProof.lean")
  (extract-args ("--typed" "--import-prelude"))
  (mutants (
    ("U01_meta_new_slots_11" "uri_meta_new_exact" "(i64-vec-make 12 -1)" "(i64-vec-make 11 -1)")
    ("U02_meta_new_init_0" "uri_meta_new_exact" "(i64-vec-make 12 -1)" "(i64-vec-make 12 0)")
    ("U03_meta_fail_slot1_0" "uri_meta_fail_clears_all_spans"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err 0 -1 -1 -1 -1 -1 -1 -1 -1 -1 -1)")
    ("U04_meta_fail_slot11_0" "uri_meta_fail_clears_all_spans"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1 -1 0)")
    ("U05_flags_hi_32" "uri_flags_bounds_exact" "(and (>= flags 0) (<= flags 31))" "(and (>= flags 0) (<= flags 32))")
    ("U06_flags_lo_m1" "uri_flags_bounds_exact" "(and (>= flags 0) (<= flags 31))" "(and (>= flags -1) (<= flags 31))")
    ("U07_scheme_mask_wss" "uri_scheme_mask_exact"
      "(case sid (1 1) (2 2) (3 4) (4 8) (5 16) (6 32) (else 0))" "(case sid (1 1) (2 2) (3 4) (4 16) (5 16) (6 32) (else 0))")
    ("U08_scheme_mask_other" "uri_scheme_mask_exact"
      "(case sid (1 1) (2 2) (3 4) (4 8) (5 16) (6 32) (else 0))" "(case sid (1 1) (2 2) (3 4) (4 8) (5 16) (6 64) (else 0))")
    ("U09_scheme_allowed_http" "uri_scheme_allowed_exact" "(1 (= (mod mask 2) 1))" "(1 (= (mod mask 2) 0))")
    ("U10_scheme_allowed_https" "uri_scheme_allowed_exact" "(2 (= (mod (/ mask 2) 2) 1))" "(2 (= (mod (/ mask 2) 2) 0))")
    ("U11_unreserved_tilde_125" "uri_unreserved_exact"
      "(= b 45) (= b 46) (= b 95) (= b 126)))" "(= b 45) (= b 46) (= b 95) (= b 125)))")
    ("U12_unreserved_dot_47" "uri_unreserved_exact"
      "(= b 45) (= b 46) (= b 95) (= b 126)))" "(= b 45) (= b 47) (= b 95) (= b 126)))")
    ("U13_unreserved_under_96" "uri_unreserved_exact"
      "(= b 45) (= b 46) (= b 95) (= b 126)))" "(= b 45) (= b 46) (= b 96) (= b 126)))")
    ("U14_illegal_allow_bslash" "uri_illegal_byte_exact" "(or (<= b 32) (>= b 127) (= b 92))" "(or (<= b 32) (>= b 127))")
    ("U15_illegal_allow_sp" "uri_illegal_byte_exact" "(or (<= b 32) (>= b 127) (= b 92))" "(or (<= b 31) (>= b 127) (= b 92))")
    ("U16_illegal_allow_del" "uri_illegal_byte_exact" "(or (<= b 32) (>= b 127) (= b 92))" "(or (<= b 32) (>= b 128) (= b 92))")
    ("U17_into_illegal_code_m2" "uri_backslash_ctl_impossibility"
      "(if (< (scan-illegal buf pos end) 0)\n           (meta-fail meta -3)"
      "(if (< (scan-illegal buf pos end) 0)\n           (meta-fail meta -2)")
    ("U18_hex_val_digit_off" "uri_validate_pct_exact" "((and (>= b 48) (<= b 57)) (- b 48))" "((and (>= b 48) (<= b 57)) (- b 49))")
    ("U19_hex_val_upper_off" "uri_validate_pct_exact" "((and (>= b 65) (<= b 70)) (- b 55))" "((and (>= b 65) (<= b 70)) (- b 56))")
    ("U20_hex_lower_allow_f" "uri_validate_pct_exact"
      "(def- hex-lower? ((b i64)) -> bool\n    (and (>= b 97) (<= b 102)))"
      "(def- hex-lower? ((b i64)) -> bool\n    (and (>= b 97) (<= b 101)))")
    ("U21_pct_bad_len_code" "uri_validate_pct_exact"
      "((or (>= pos end) (not (= (get-u8 buf pos) 37)) (< (- end pos) 3)) -4)"
      "((or (>= pos end) (not (= (get-u8 buf pos) 37)) (< (- end pos) 3)) -1)")
    ("U22_pct_canon_allow_lower1" "uri_validate_pct_exact"
      "(or (hex-lower? b1) (hex-lower? b2) (uri-unreserved? dec))" "(or (hex-lower? b2) (uri-unreserved? dec))")
    ("U23_pct_canon_allow_lower2" "uri_validate_pct_exact"
      "(or (hex-lower? b1) (hex-lower? b2) (uri-unreserved? dec))" "(or (hex-lower? b1) (uri-unreserved? dec))")
    ("U24_pct_canon_allow_unres" "uri_validate_pct_exact"
      "(or (hex-lower? b1) (hex-lower? b2) (uri-unreserved? dec))" "(or (hex-lower? b1) (hex-lower? b2))")
    ("U25_pct_nodot_allow_nul" "uri_validate_pct_exact" "(or (= dec 0) (= dec 47) (= dec 92))" "(or (= dec 47) (= dec 92))")
    ("U26_pct_nodot_allow_slash" "uri_validate_pct_exact" "(or (= dec 0) (= dec 47) (= dec 92))" "(or (= dec 0) (= dec 92))")
    ("U27_pct_nodot_allow_bslash" "uri_validate_pct_exact" "(or (= dec 0) (= dec 47) (= dec 92))" "(or (= dec 0) (= dec 47))")
    ("U28_ascii_lower_noop" "uri_scheme_classify_exact" "(if (and (>= b 65) (<= b 90)) (+ b 32) b)" "b")
    ("U29_scheme_char_allow_under" "uri_scheme_classify_exact"
      "(= b 43) (= b 45) (= b 46)))" "(= b 43) (= b 45) (= b 46) (= b 95)))")
    ("U30_classify_http_as_other" "uri_scheme_classify_exact"
      "((and (= n 4) (= c0 104) (= c1 116) (= c2 116) (= c3 112)) 1)" "((and (= n 4) (= c0 104) (= c1 116) (= c2 116) (= c3 112)) 6)")
    ("U31_classify_https_as_http" "uri_scheme_classify_exact"
      "(= (ascii-lower (get-u8 buf (+ pos 4))) 115))\n           2)" "(= (ascii-lower (get-u8 buf (+ pos 4))) 115))\n           1)")
    ("U32_classify_ws_as_wss" "uri_scheme_classify_exact"
      "((and (= n 2) (= c0 119) (= c1 115)) 3)" "((and (= n 2) (= c0 119) (= c1 115)) 4)")
    ("U33_classify_data_allow" "uri_scheme_classify_exact"
      "((and (= n 4) (= c0 100) (= c1 97) (= c2 116) (= c3 97)) -12)" "((and (= n 4) (= c0 100) (= c1 97) (= c2 116) (= c3 97)) 6)")
    ("U34_classify_file_allow" "uri_scheme_classify_exact"
      "((and (= n 4) (= c0 102) (= c1 105) (= c2 108) (= c3 101)) -12)" "((and (= n 4) (= c0 102) (= c1 105) (= c2 108) (= c3 101)) 6)")
    ("U35_classify_gopher_allow" "uri_scheme_classify_exact"
      "(= (ascii-lower (get-u8 buf (+ pos 5))) 114))\n           -12)" "(= (ascii-lower (get-u8 buf (+ pos 5))) 114))\n           6)")
    ("U36_classify_vbscript_allow" "uri_scheme_classify_exact"
      "(= (ascii-lower (get-u8 buf (+ pos 7))) 116))\n           -12)" "(= (ascii-lower (get-u8 buf (+ pos 7))) 116))\n           6)")
    ("U37_classify_javascript_allow" "uri_scheme_classify_exact"
      "(= (ascii-lower (get-u8 buf (+ pos 9))) 116))\n           -12)" "(= (ascii-lower (get-u8 buf (+ pos 9))) 116))\n           6)")
    ("U38_ipv4_allow_octal_zero" "uri_ipv4_strict_sound" "(if (or (and (= dlen 1) (= val 0)) (>= dlen 3))" "(if (>= dlen 3)")
    ("U39_ipv4_reject_255" "uri_ipv4_strict_sound" "(if (> nv 255) -1" "(if (>= nv 255) -1")
    ("U40_ipv4_min_len_8" "uri_ipv4_strict_sound" "(< (- end pos) 7) (> (- end pos) 15))" "(< (- end pos) 8) (> (- end pos) 15))")
    ("U41_ipv6_allow_triple_colon" "uri_ipv6_strict_sound"
      "((= (get-u8 buf (+ pos 2)) 58) nil)" "((= (get-u8 buf (+ pos 2)) 58) t)")
    ("U42_ipv6_allow_single_lead_colon" "uri_ipv6_strict_sound"
      "((or (>= (+ pos 1) end) (not (= (get-u8 buf (+ pos 1)) 58))) nil)" "((>= (+ pos 1) end) nil)")
    ("U43_ldh_allow_leading_hyph" "uri_hostname_ldh_strict_sound"
      "((= b 45)\n       (if (and (>= llen 1) (< llen 63))" "((= b 45)\n       (if (< llen 63)")
    ("U44_ldh_allow_trailing_hyph" "uri_hostname_ldh_strict_sound"
      "(if (and (>= llen 1) (<= llen 63) (not last-hyph) (< (+ i 1) end)) 1 -1)"
      "(if (and (>= llen 1) (<= llen 63) (< (+ i 1) end)) 1 -1)")
    ("U45_ldh_drop_alpha" "uri_hostname_ldh_strict_sound"
      "((ascii-alpha? b)\n       (if (< llen 63) (* (+ llen 1) 4) -1))" "((ascii-alpha? b)\n       -1)")
    ("U46_port_allow_leading_zero" "uri_port_strict_sound" "(> (- end pos) 5) (= (get-u8 buf pos) 48))" "(> (- end pos) 5))")
    ("U47_port_max_4_digits" "uri_port_strict_sound"
      "(> (- end pos) 5) (= (get-u8 buf pos) 48))" "(> (- end pos) 4) (= (get-u8 buf pos) 48))")
    ("U48_flag_set_reject_userinfo" "uri_userinfo_at_ssrf_impossibility" "(1 (= (mod flags 2) 1))" "(1 (= (mod flags 2) 0))")
    ("U49_flag_set_no_dot_seg" "uri_path_traversal_impossibility" "(8 (= (mod (/ flags 8) 2) 1))" "(8 (= (mod (/ flags 8) 2) 0))")
    ("U50_dot_atom_skip_pct2e" "uri_path_traversal_impossibility"
      "(or (= (get-u8 buf (+ p 2)) 69) (= (get-u8 buf (+ p 2)) 101)))" "(= (get-u8 buf (+ p 2)) 69))")
    ("U51_dot_atom_skip_pct2E" "uri_path_traversal_impossibility"
      "(or (= (get-u8 buf (+ p 2)) 69) (= (get-u8 buf (+ p 2)) 101)))" "(= (get-u8 buf (+ p 2)) 101))")
    ("U52_path_seg_dot_single_only" "uri_path_traversal_impossibility" "(t (= (dot-atom-end buf p1 e) e)))))" "(t nil))))")
    ("U53_flag_set_reject_frag" "uri_all_15_error_codes_pinned" "(16 (= (mod (/ flags 16) 2) 1))" "(16 (= (mod (/ flags 16) 2) 0))")
    ("U54_wrapper_strict_flags_15" "uri_wrapper_propagation"
      "(uri-validate buf pos n 31 allowed-scheme-mask max-uri-len)" "(uri-validate buf pos n 15 allowed-scheme-mask max-uri-len)")
    ("U55_wrapper_valid_p_gt1" "uri_wrapper_propagation"
      "(> (uri-validate buf pos n flags allowed-scheme-mask max-uri-len) 0)"
      "(> (uri-validate buf pos n flags allowed-scheme-mask max-uri-len) 1)")
    ("U56_cap_oversize_code_m1" "uri_cap_monotonicity" "((> n max-uri-len) -15)" "((> n max-uri-len) -1)")
    ("U57_add_bounded_overflow" "uri_size_helpers_61bit_overflow_exact"
      "(if (or (< a 0) (< b 0) (> a (- (max-fixnum) b))) -1 (+ a b))" "(if (or (< a 0) (< b 0) (> a (max-fixnum))) -1 (+ a b))")
    ("U58_pct_len_for_overflow" "uri_size_helpers_61bit_overflow_exact"
      "(> non-unreserved (/ (- (max-fixnum) raw-len) 2)))" "(> non-unreserved (max-fixnum)))")
    ("U59_hex_upper_char_lower" "uri_pct_encode_canonical_exact"
      "((and (>= v 10) (<= v 15)) (+ v 55))" "((and (>= v 10) (<= v 15)) (+ v 87))")
    ("U60_write_port_4digit_corrupt" "uri_encode_origin_roundtrip_recovery"
      "(put-u8 d2 (+ wp 3) (+ 48 (mod port 10)))))" "(put-u8 d2 (+ wp 3) (+ 49 (mod port 10)))))")
    ("U61_origin_size_query_inner_add" "uri_size_helpers_61bit_overflow_exact"
      "(add-bounded (add-bounded s3 1) query-len)" "(add-bounded (+ s3 1) query-len)")
    ("U62_origin_size_query_outer_add" "uri_size_helpers_61bit_overflow_exact"
      "(add-bounded (add-bounded s3 1) query-len)" "(+ (add-bounded s3 1) query-len)")
    ("U63_origin_size_frag_inner_add" "uri_size_helpers_61bit_overflow_exact"
      "(add-bounded (add-bounded s4 1) frag-len)" "(add-bounded (+ s4 1) frag-len)")
    ("U64_origin_size_frag_outer_add" "uri_size_helpers_61bit_overflow_exact"
      "(add-bounded (add-bounded s4 1) frag-len)" "(+ (add-bounded s4 1) frag-len)")
    ("U65_mandatory_auth_drop_ftp" "uri_mandatory_authority_universal"
      "((<= sid 5) (meta-fail meta -8))" "((<= sid 4) (meta-fail meta -8))")
    ("U66_mandatory_auth_wrong_code" "uri_mandatory_authority_universal"
      "((<= sid 5) (meta-fail meta -8))" "((<= sid 5) (meta-fail meta -2))")
    ("U67_empty_host_allow_ftp" "uri_ambiguous_numeric_host_universal"
      "(if (or (<= sid 5) (flag-set? flags 2)) -8 1)" "(if (or (<= sid 4) (flag-set? flags 2)) -8 1)")
    ("U68_host_last_label_num_allow" "uri_ambiguous_numeric_host_universal"
      "((host-last-label-numeric? buf h-start h-end) -8)" "((host-last-label-numeric? buf h-start h-end) 1)")
    ("U69_label_num_drop_all_digits" "uri_host_last_label_numeric_exact"
      "((= (scan-stop-loop buf ls le 12 (- le ls)) le) t)" "((= (scan-stop-loop buf ls le 12 (- le ls)) le) nil)")
    ("U70_label_num_drop_lower_0x" "uri_host_last_label_numeric_exact" "(or (= b1 120) (= b1 88))" "(= b1 88)")
    ("U71_label_num_drop_upper_0X" "uri_host_last_label_numeric_exact" "(or (= b1 120) (= b1 88))" "(= b1 120)")
    ("U72_host_trail_dot_no_strip" "uri_host_last_label_numeric_exact"
      "(if (= (get-u8 buf (- h-end 1)) 46) (- h-end 1) h-end)" "h-end")
    ("U73_host_pct_restrict_sid5" "uri_ambiguous_numeric_host_universal"
      "((>= (find-byte buf h-start h-end 37) 0) -8)" "((and (<= sid 5) (>= (find-byte buf h-start h-end 37) 0)) -8)")
    ("U74_host_pct_allow" "uri_ambiguous_numeric_host_universal"
      "((>= (find-byte buf h-start h-end 37) 0) -8)" "((>= (find-byte buf h-start h-end 37) 0) 1)")
    ("U75_host_pct_only_strict" "uri_ambiguous_numeric_host_universal"
      "((>= (find-byte buf h-start h-end 37) 0) -8)" "((and (flag-set? flags 2) (>= (find-byte buf h-start h-end 37) 0)) -8)")
    ("U76_into_dangerous_scheme_as_disallowed" "uri_dangerous_scheme_universal"
      "((< sid 0) (meta-fail meta sid))" "((< sid 0) (meta-fail meta -13))")
    ("U77_classify_javascript_last_byte" "uri_dangerous_scheme_prefix_impossibility"
      "(= (ascii-lower (get-u8 buf (+ pos 9))) 116))" "(= (ascii-lower (get-u8 buf (+ pos 9))) 117))")
    ("U78_classify_gopher_last_byte" "uri_dangerous_scheme_impossibility"
      "(= (ascii-lower (get-u8 buf (+ pos 5))) 114))\n           -12)"
      "(= (ascii-lower (get-u8 buf (+ pos 5))) 115))\n           -12)")
    ("U79_userinfo_reject_code" "uri_userinfo_at_ssrf_universal"
      "((and (>= at-pos 0) (flag-set? flags 1)) (meta-fail meta -6))"
      "((and (>= at-pos 0) (flag-set? flags 1)) (meta-fail meta -7))")
    ("U80_dot_segment_code" "uri_path_traversal_universal"
      "((and (flag-set? flags 8) (path-seg-dot? buf s se)) -10)"
      "((and (flag-set? flags 8) (path-seg-dot? buf s se)) -11)")
    ("U81_web_scheme_without_authority" "uri_mandatory_authority_witnesses"
      "((<= sid 5) (meta-fail meta -8))" "((and (<= sid 5) (> sid 2)) (meta-fail meta -8))")
    ("U82_numeric_reg_name_allowed" "uri_ambiguous_host_witnesses"
      "((= (scan-stop-loop buf h-start h-end 3 (- h-end h-start)) h-end) -8)"
      "((= (scan-stop-loop buf h-start h-end 3 (- h-end h-start)) h-end) 1)")
    ("U83_wrapper_cap_code" "uri_validate_into_sound"
      "((> n max-uri-len) -15)\n      (t (uri-meta-rc" "((> n max-uri-len) -16)\n      (t (uri-meta-rc")
    ("U84_empty_input_keeps_stale_meta" "uri_validate_into_reused_and_spans_universal"
      "((= n 0) (meta-fail meta -2))" "((= n 0) meta)")
    ("U85_fragment_start_off_by_one" "uri_validate_into_nonzero_offset_witnesses"
      "(let* ((f-start (+ next 1))" "(let* ((f-start (+ next 2))")
    ("U86_origin_size_path_unchecked_add" "uri_61bit_range_safety_universal"
      "(s3 (add-bounded s2 path-len))" "(s3 (+ s2 path-len))")
    ("U87_origin_bad_port_code" "uri_encode_origin_errors_exact"
      "((< (uri-port-digits port) 0) -9)" "((< (uri-port-digits port) 0) -8)")
    ("U88_ipv6_port_host_end" "uri_end_to_end_structural_validation"
      "(validate-tail-into buf sid colon hp-start (+ cb 1) 3 pv a-end end flags meta)"
      "(validate-tail-into buf sid colon hp-start (+ cb 2) 3 pv a-end end flags meta)"))))
