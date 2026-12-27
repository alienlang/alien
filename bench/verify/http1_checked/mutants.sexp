(suite
  (name "http1_checked")
  (source "lib/checked_net_mods/http1_checked.aln")
  (roots-file "bench/verify/http1_checked/http1_roots.txt")
  (roots-module "Http1CheckedExtracted")
  (extracted-mod "Http1CheckedExtracted")
  (proof-file "bench/verify/http1_checked/Http1CheckedProof.lean")
  (mutants (
    ("H01_tchar_allow_space" "http1_tchar_rfc9110_exact" "(if (or (< b 33) (> b 126))" "(if (or (< b 32) (> b 126))")
    ("H02_tchar_allow_del" "http1_tchar_rfc9110_exact" "(if (or (< b 33) (> b 126))" "(if (or (< b 33) (> b 127))")
    ("H03_tchar_allow_colon" "http1_tchar_rfc9110_exact" "(and (>= b 58) (<= b 64))" "(and (>= b 59) (<= b 64))")
    ("H04_tchar_allow_quote" "http1_tchar_rfc9110_exact" "(not (or (= b 34) (= b 40)" "(not (or (= b 35) (= b 40)")
    ("H05_vchar_allow_space" "http1_vchar_exact"
      "(def http1-vchar? ((b i64)) -> bool (and (>= b 33) (<= b 126)))"
      "(def http1-vchar? ((b i64)) -> bool (and (>= b 32) (<= b 126)))")
    ("H06_vchar_allow_del" "http1_vchar_exact"
      "(def http1-vchar? ((b i64)) -> bool (and (>= b 33) (<= b 126)))"
      "(def http1-vchar? ((b i64)) -> bool (and (>= b 33) (<= b 127)))")
    ("H07_fval_allow_lf" "http1_field_val_byte_rfc9110_exact"
      "(or (= b 9) (and (>= b 32) (<= b 126)) (and allow-obs-text (>= b 128) (<= b 255)))"
      "(or (= b 9) (= b 10) (and (>= b 32) (<= b 126)) (and allow-obs-text (>= b 128) (<= b 255)))")
    ("H08_fval_allow_del" "http1_field_val_byte_rfc9110_exact"
      "(or (= b 9) (and (>= b 32) (<= b 126)) (and allow-obs-text (>= b 128) (<= b 255)))"
      "(or (= b 9) (and (>= b 32) (<= b 127)) (and allow-obs-text (>= b 128) (<= b 255)))")
    ("H09_fval_always_obs" "http1_field_val_byte_rfc9110_exact"
      "(and allow-obs-text (>= b 128) (<= b 255))" "(and (>= b 128) (<= b 255))")
    ("H10_hex_upper_off" "http1_hex_val_exact" "((and (>= b 65) (<= b 70)) (- b 55))" "((and (>= b 65) (<= b 70)) (- b 56))")
    ("H11_hex_lower_hi" "http1_hex_val_exact" "((and (>= b 97) (<= b 102)) (- b 87))" "((and (>= b 97) (<= b 107)) (- b 87))")
    ("H12_hex_digit_off" "http1_hex_val_exact" "((and (>= b 48) (<= b 57)) (- b 48))" "((and (>= b 48) (<= b 57)) (- b 47))")
    ("H13_flags_lo_m1" "http1_flags_bounds_exact" "(and (>= flags 0) (<= flags 3))" "(and (>= flags -1) (<= flags 3))")
    ("H14_flags_hi_4" "http1_flags_bounds_exact" "(and (>= flags 0) (<= flags 3))" "(and (>= flags 0) (<= flags 4))")
    ("H15_flag_const_http10" "http1_flags_bounds_exact"
      "(def http1-flag-allow-http10 () -> i64 1)" "(def http1-flag-allow-http10 () -> i64 2)")
    ("H16_flag_const_obs" "http1_flags_bounds_exact"
      "(def http1-flag-allow-obs-text () -> i64 2)" "(def http1-flag-allow-obs-text () -> i64 4)")
    ("H17_meta_err_stale_hdr" "http1_meta_cleanliness_on_error"
      "(meta-write meta rc 0 0 0 0 0 0 0)" "(meta-write meta rc 1 0 0 0 0 0 0)")
    ("H18_meta_err_stale_cl" "http1_meta_cleanliness_on_error"
      "(meta-write meta rc 0 0 0 0 0 0 0)" "(meta-write meta rc 0 0 1 0 0 0 0)")
    ("H19_meta_rc_small_0" "meta_err_rc"
      "(def http1-meta-rc ((meta &i64-vec)) -> i64 (if (< (i64-vec-len meta) 8) -1 (get-i64 meta 0)))"
      "(def http1-meta-rc ((meta &i64-vec)) -> i64 (if (< (i64-vec-len meta) 8) 0 (get-i64 meta 0)))")
    ("H20_meta_rc_len_0" "meta_err_rc"
      "(def http1-meta-rc ((meta &i64-vec)) -> i64 (if (< (i64-vec-len meta) 8) -1 (get-i64 meta 0)))"
      "(def http1-meta-rc ((meta &i64-vec)) -> i64 (if (< (i64-vec-len meta) 0) -1 (get-i64 meta 0)))")
    ("H21_req_meta_len_9" "http1_end_to_end_valid_messages"
      "(< (i64-vec-len meta) 8)\n              (not (check-span (u8-vec-len buf) off n))\n              (not (flags-valid? flags))\n              (< max-target 1)"
      "(< (i64-vec-len meta) 9)\n              (not (check-span (u8-vec-len buf) off n))\n              (not (flags-valid? flags))\n              (< max-target 1)")
    ("H22_rsp_meta_len_9" "http1_end_to_end_valid_messages"
      "(< (i64-vec-len meta) 8)\n              (not (check-span (u8-vec-len buf) off n))\n              (not (flags-valid? flags))\n              (< max-headers 0)"
      "(< (i64-vec-len meta) 9)\n              (not (check-span (u8-vec-len buf) off n))\n              (not (flags-valid? flags))\n              (< max-headers 0)")
    ("H23_chk_meta_len_9" "http1_end_to_end_valid_messages"
      "(< (i64-vec-len meta) 8)\n              (not (check-range (u8-vec-len buf) pos end))"
      "(< (i64-vec-len meta) 9)\n              (not (check-range (u8-vec-len buf) pos end))")
    ("H24_err1_req_max_target" "http1_err_codes_1_to_5" "(< max-target 1) (< max-headers 0)" "(< max-target 0) (< max-headers 0)")
    ("H25_err1_rsp_max_hdrs" "http1_err_codes_1_to_5"
      "(not (flags-valid? flags))\n              (< max-headers 0) (< max-head-bytes 1)"
      "(not (flags-valid? flags))\n              (< max-headers -1) (< max-head-bytes 1)")
    ("H26_err1_chk_max_chunk" "http1_err_codes_1_to_5"
      "(< max-chunk-size 0) (> max-chunk-size lim)" "(< max-chunk-size -1) (> max-chunk-size lim)")
    ("H27_err2_eof_code" "http1_err_codes_1_to_5"
      "(if (>= pos scan-end)\n      (if capped -13 -2)" "(if (>= pos scan-end)\n      (if capped -13 -3)")
    ("H28_err2_chunk_trunc_code" "http1_err_codes_1_to_5"
      "(if (> csz (- end dstart))\n                    (meta-err meta -2)"
      "(if (> csz (- end dstart))\n                    (meta-err meta -14)")
    ("H29_err3_bare_lf" "http1_bare_crlf_impossible" "((= b 10) -3)" "((= b 10) -2)")
    ("H30_err3_bare_cr" "http1_bare_crlf_impossible"
      "((= (get-u8 buf (+ i 1)) 10) (if (> (+ i 2) scan-end) -13 i))\n              (t -3)))"
      "((= (get-u8 buf (+ i 1)) 10) (if (> (+ i 2) scan-end) -13 i))\n              (t i)))")
    ("H31_err3_chunk_bare_lf" "http1_err_codes_1_to_5"
      "((= (get-u8 buf dend) 10) (meta-err meta -3))" "((= (get-u8 buf dend) 10) (meta-err meta -14))")
    ("H32_err3_chunk_bare_cr" "http1_err_codes_1_to_5"
      "((not (= (get-u8 buf (+ dend 1)) 10)) (meta-err meta -3))" "((not (= (get-u8 buf (+ dend 1)) 10)) (meta-err meta -14))")
    ("H33_err4_http10_unflagged" "http1_err_codes_1_to_5" "((and (= minor 48) (flag-http10? flags)) 10)" "((= minor 48) 10)")
    ("H34_err4_http20_accept" "http1_err_codes_1_to_5"
      "(= (get-u8 buf (+ pos 5)) 49)" "(or (= (get-u8 buf (+ pos 5)) 49) (= (get-u8 buf (+ pos 5)) 50))")
    ("H35_err5_empty_method" "http1_err_codes_1_to_5" "((= b 32) (if (> i pos) i -5))" "((= b 32) i)")
    ("H36_err5_target_cap" "http1_cap_monotonicity" "((>= (- i start) max-target) -5)" "((> (- i start) max-target) -5)")
    ("H37_err5_status_lo" "http1_err_codes_1_to_5" "(< d0 49) (> d0 53)" "(< d0 48) (> d0 53)")
    ("H38_err5_status_hi" "http1_err_codes_1_to_5" "(< d0 49) (> d0 53)" "(< d0 49) (> d0 54)")
    ("H39_err6_ws_before_colon" "http1_ws_before_colon_impossible"
      "((not (http1-tchar? b)) -6)" "((not (or (http1-tchar? b) (= b 32))) -6)")
    ("H40_err6_empty_hdr_name" "http1_err_codes_6_to_10" "((= b 58) (if (> i pos) i -6))" "((= b 58) i)")
    ("H41_err7_obs_fold_code" "http1_obs_fold_impossible"
      "((ows? (get-u8 buf pos)) (meta-err meta -7))\n          ((>= hdr-cnt max-headers)"
      "((ows? (get-u8 buf pos)) (meta-err meta -6))\n          ((>= hdr-cnt max-headers)")
    ("H42_err7_ows_drop_tab" "http1_obs_fold_impossible"
      "(def- ows? ((b i64)) -> bool (or (= b 32) (= b 9)))" "(def- ows? ((b i64)) -> bool (= b 32))")
    ("H43_err8_cl_non_digit" "http1_err_codes_6_to_10"
      "(if (or (< b 48) (> b 57))\n           -8" "(if (or (< b 48) (> b 57))\n           0")
    ("H44_err8_cl_cap_bypass" "http1_err_codes_6_to_10"
      "(if (or (> acc q) (and (= acc q) (> d r)))\n               -8" "(if (> acc (+ q 10))\n               -8")
    ("H45_err9_dup_cl_bypass" "http1_duplicate_cl_impossible" "(has-cl -9)" "(has-cl -8)")
    ("H46_err10_dup_te_bypass" "http1_err_codes_6_to_10" "(has-te -10)" "(has-te -18)")
    ("H47_err10_bad_te_val" "http1_err_codes_6_to_10"
      "((not (match-chunked-val? buf vs ve)) -10)" "((not (match-chunked-val? buf vs ve)) -18)")
    ("H48_err11_cl_after_te" "http1_cl_te_smuggling_impossible" "(has-te -11)" "(has-te -9)")
    ("H49_err11_te_after_cl" "http1_cl_te_smuggling_impossible" "(has-cl -11)" "(has-cl -10)")
    ("H50_err12_missing_host" "http1_http11_host_invariant"
      "(if (and is-req (= ver 11) (not (= host-cnt 1)))\n             (meta-err meta -12)"
      "(if (and is-req (= ver 11) (> host-cnt 1))\n             (meta-err meta -12)")
    ("H51_err12_dup_or_empty_host" "http1_http11_host_invariant"
      "(if (and is-req (or (>= host-cnt 1) (not (validate-host-val? buf vs ve))))\n                     -12"
      "(if (and is-req (>= host-cnt 2))\n                     -12")
    ("H52_err13_max_headers" "http1_cap_monotonicity"
      "((>= hdr-cnt max-headers) (meta-err meta -13))" "((> hdr-cnt max-headers) (meta-err meta -13))")
    ("H53_err13_head_cap_split" "http1_cap_monotonicity" "(if (> (+ i 2) scan-end) -13 i)" "(if (> (+ i 2) scan-end) -2 i)")
    ("H54_err13_head_cap_eof" "http1_err_codes_11_to_15" "((<= rem 0) (if capped -13 -2))" "((<= rem 0) -2)")
    ("H55_err13_max_trailers" "http1_cap_monotonicity"
      "((>= tcnt max-trailers) (meta-err meta -13))" "((> tcnt max-trailers) (meta-err meta -13))")
    ("H56_err14_chunk_bad_hex" "http1_err_codes_11_to_15" "((<= hend cur) -14)" "((< hend cur) -14)")
    ("H57_err14_chunk_space_no_semi" "http1_err_codes_11_to_15" "((and (< hend cr)" "((and (< (+ hend 1) cr)")
    ("H58_err14_chunk_max_size" "http1_err_codes_11_to_15"
      "(if (or (< hv 0) (> acc q) (and (= acc q) (> hv r)))\n           -14" "(if (< hv 0)\n           -14")
    ("H59_err14_chunk_max_total" "http1_err_codes_11_to_15"
      "((> csz (- max-total total)) (meta-err meta -14))" "((> csz (+ (- max-total total) 1)) (meta-err meta -14))")
    ("H60_err14_chunk_missing_cr" "http1_err_codes_11_to_15"
      "((not (= (get-u8 buf dend) 13)) (meta-err meta -14))" "((not (= (get-u8 buf dend) 13)) (meta-err meta -3))")
    ("H61_err15_trailer_forb" "http1_forbidden_chunk_trailer_impossible" "(is-trailer -15)" "(is-trailer -16)")
    ("H62_ci_ascii_lower_drop" "http1_case_insensitive_classification_exact"
      "(def- ascii-lower ((b i64)) -> i64 (if (and (>= b 65) (<= b 90)) (+ b 32) b))" "(def- ascii-lower ((b i64)) -> i64 b)")
    ("H63_wrap_req_checked_ge1000" "http1_wrapper_parity_and_propagation"
      "(let ((rc (http1-validate-request buf off n flags max-target max-headers max-head-bytes max-body)))\n      (if (>= rc 0) (res/Ok rc) (res/Err (err-message rc))))"
      "(let ((rc (http1-validate-request buf off n flags max-target max-headers max-head-bytes max-body)))\n      (if (>= rc 1000) (res/Ok rc) (res/Err (err-message rc))))")
    ("H64_wrap_rsp_checked_ge1000" "http1_wrapper_parity_and_propagation"
      "(let ((rc (http1-validate-response buf off n flags max-headers max-head-bytes max-body)))\n      (if (>= rc 0) (res/Ok rc) (res/Err (err-message rc))))"
      "(let ((rc (http1-validate-response buf off n flags max-headers max-head-bytes max-body)))\n      (if (>= rc 1000) (res/Ok rc) (res/Err (err-message rc))))")
    ("H65_wrap_chk_checked_ge1000" "http1_wrapper_parity_and_propagation"
      "(let ((rc (http1-validate-chunked buf pos end flags max-chunk-size max-total-body max-trailers)))\n      (if (>= rc 0) (res/Ok rc) (res/Err (err-message rc))))"
      "(let ((rc (http1-validate-chunked buf pos end flags max-chunk-size max-total-body max-trailers)))\n      (if (>= rc 1000) (res/Ok rc) (res/Err (err-message rc))))")
    ("H66_size_hex_rem13" "http1_size_helpers_61bit_overflow_exact"
      "(if (or (< n 0) (> n (max-fixnum))) -1 (hex-len-loop n 1 16))" "(if (or (< n 0) (> n (max-fixnum))) -1 (hex-len-loop n 1 13))")
    ("H67_size_hex_base15" "http1_size_helpers_61bit_overflow_exact" "((< v 16) acc)" "((< v 15) acc)")
    ("H68_size_req_line_overflow" "http1_size_helpers_61bit_overflow_exact"
      "(> target-len (- (- lim 12) method-len))" "(> target-len (- lim 12))")
    ("H69_size_status_line_overflow" "http1_size_helpers_61bit_overflow_exact"
      "(> reason-len (- lim 15))" "(> reason-len (- lim 14))")
    ("H70_size_header_overflow" "http1_size_helpers_61bit_overflow_exact"
      "(> val-len (- (- lim 4) name-len))" "(> val-len (- lim 4))")
    ("H71_size_chunk_overflow" "http1_size_helpers_61bit_overflow_exact" "(> data-len (- (- lim 4) hlen))" "(> data-len (- lim 4))")
    ("H72_enc_status_hi_600" "http1_encoders_unchanged_on_error" "(< status 100) (> status 599)" "(< status 100) (> status 600)")
    ("H73_enc_hdr_skip_fval" "http1_encoders_unchanged_on_error" "(not (all-fval? val 0 vlen (flag-obs-text? flags))))" "nil)")
    ("H74_enc_req_skip_target" "http1_encoders_unchanged_on_error" "(not (all-target? target 0 tlen)))" "nil)")
    ("H75_enc_req_corrupt_sp" "http1_encode_validate_roundtrip_recovery"
      "((o1 !u8-vec) (put-u8 o0 p1 32))" "((o1 !u8-vec) (put-u8 o0 p1 9))")
    ("H76_enc_hdr_corrupt_colon" "http1_encode_validate_roundtrip_recovery"
      "((o1 !u8-vec) (put-u8 o0 p1 58))" "((o1 !u8-vec) (put-u8 o0 p1 59))")
    ("H77_enc_chunk_corrupt_zero" "http1_encode_validate_roundtrip_recovery"
      "((o0 !u8-vec) (put-u8 out wp 48))" "((o0 !u8-vec) (put-u8 out wp 49))")
    ("H78_cl_add_10_overflow" "http1_cl_61bit_range_universal"
      "(t (parse-cl buf vs ve (if (and (not is-req) (= status 304)) (max-fixnum) max-body)))))"
      "(t (+ (parse-cl buf vs ve (if (and (not is-req) (= status 304)) (max-fixnum) max-body)) 10))))")
    ("H79_cl_parse_cap_plus1" "http1_cl_61bit_range_universal"
      "(if (or (>= vs ve) (< cap 0)) -8 (parse-cl-loop buf vs ve 0 cap (- ve vs)))"
      "(if (or (>= vs ve) (< cap 0)) -8 (parse-cl-loop buf vs ve 0 (+ cap 1) (- ve vs)))")
    ("H80_http10_te_allow" "http1_http10_te_and_dup_host_universal" "((= ver 10) -10)" "((= ver 10) -18)")
    ("H81_http10_dup_host_allow" "http1_http10_te_and_dup_host_universal"
      "(if (and is-req (or (>= host-cnt 1) (not (validate-host-val? buf vs ve))))"
      "(if (and is-req (= ver 11) (or (>= host-cnt 1) (not (validate-host-val? buf vs ve))))")
    ("H82_rsp_204_cl_allow" "http1_response_body_mode_rfc9112"
      "(def- status-forbids-cl? ((st i64)) -> bool (or (< st 200) (= st 204)))"
      "(def- status-forbids-cl? ((st i64)) -> bool (< st 200))")
    ("H83_rsp_304_no_body_drop" "http1_response_body_mode_rfc9112"
      "(def- status-no-body? ((st i64)) -> bool (or (< st 200) (= st 204) (= st 304)))"
      "(def- status-no-body? ((st i64)) -> bool (or (< st 200) (= st 204)))")
    ("H84_rsp_200_close_mode_0" "http1_response_body_mode_rfc9112"
      "((status-no-body? s4) 0)\n                            (has-te 2)\n                            (has-cl 1)\n                            (t 3))))"
      "((status-no-body? s4) 0)\n                            (has-te 2)\n                            (has-cl 1)\n                            (t 0))))")
    ("H85_crlf_trailing_cr_m3" "http1_crlf_streaming_eof_universal" "((>= (+ i 1) end) -2)" "((>= (+ i 1) end) -3)")
    ("H86_chunk_trailing_cr_m3" "http1_crlf_streaming_eof_universal"
      "((>= (+ dend 1) end) (meta-err meta -2))" "((>= (+ dend 1) end) (meta-err meta -3))")
    ("H87_target_allow_hash" "http1_target_host_and_chunk_ext_strict"
      "(def- target-byte? ((b i64)) -> bool (and (http1-vchar? b) (not (= b 35))))"
      "(def- target-byte? ((b i64)) -> bool (http1-vchar? b))")
    ("H88_host_port_allow_zero" "http1_target_host_and_chunk_ext_strict"
      "((= (get-u8 buf ps) 48) nil)" "((= (get-u8 buf ps) 48) t)")
    ("H89_host_port_hi_65536" "http1_target_host_and_chunk_ext_strict" "(and (>= p 1) (<= p 65535))" "(and (>= p 1) (<= p 65536))")
    ("H90_host_reg_allow_space" "http1_target_host_and_chunk_ext_strict" "(= b 59) (= b 61)))" "(= b 59) (= b 61) (= b 32)))")
    ("H91_chunk_ext_unclosed_qstr" "http1_target_host_and_chunk_ext_strict"
      "(cond\n      ((<= rem 0) -1)\n      ((>= i cr) -1)" "(cond\n      ((<= rem 0) cr)\n      ((>= i cr) cr)")
    ("H92_chunk_ext_empty_val" "http1_target_host_and_chunk_ext_strict" "((>= vs cr) -1)" "((>= vs cr) cr)")
    ("H93_meta_write_skip_s5" "http1_into_reused_meta_and_nonzero_offset_universal"
      "((m5 !i64-vec) (put-i64 m4 5 s5))" "((m5 !i64-vec) m4)")
    ("H94_meta_write_skip_s6" "http1_into_reused_meta_and_nonzero_offset_universal"
      "((m6 !i64-vec) (put-i64 m5 6 s6)))" "((m6 !i64-vec) m5))")
    ("H95_into_req_zero_tstart" "http1_into_reused_meta_and_nonzero_offset_universal" "(- sp1 off) tstart sp2" "(- sp1 off) 0 sp2")
    ("H96_into_chk_zero_bstart" "http1_into_reused_meta_and_nonzero_offset_universal"
      "0 0 pos (+ (- end pos) 1) meta" "0 0 0 (+ (- end pos) 1) meta")
    ("H97_host_ipv6_skip_check" "http1_host_bracket_ipv6_universal"
      "((not (host-ipv6-valid? buf (+ vs 1) rb)) nil)" "((not (host-ipv6-valid? buf (+ vs 1) rb)) t)")
    ("H98_host_ipv6_allow_short" "http1_host_ipv6_and_numeric_witnesses"
      "((>= j end) (if (if has-dc (< ng 8) (= ng 8)) -2 -1))" "((>= j end) (if (if has-dc (< ng 8) (>= ng 2)) -2 -1))")
    ("H99_host_ipv6_allow_triple_colon" "http1_host_ipv6_and_numeric_witnesses"
      "((= (get-u8 buf (+ pos 2)) 58) nil)" "((= (get-u8 buf (+ pos 2)) 58) t)")
    ("H100_host_num_reg_allow" "http1_host_bracket_ipv6_universal"
      "((host-last-label-numeric? buf hs he) nil)" "((host-last-label-numeric? buf hs he) t)")
    ("H101_host_all_digit_allow" "http1_host_bracket_ipv6_universal"
      "((all-digit-loop buf hs he t (- he hs)) nil)" "((all-digit-loop buf hs he t (- he hs)) t)")
    ("H102_rsp_304_te_forbid" "http1_response_body_mode_rfc9112"
      "((and (not is-req) (status-forbids-cl? status)) -10)" "((and (not is-req) (status-no-body? status)) -10)")
    ("H107_rsp_304_cl_cap_max_body" "http1_response_body_mode_rfc9112"
      "(parse-cl buf vs ve (if (and (not is-req) (= status 304)) (max-fixnum) max-body))" "(parse-cl buf vs ve max-body)")
    ("H104_status_reject_no_sp" "http1_end_to_end_valid_messages"
      "((= (- cr pos) 12) (+ (* ver 1000) code))" "((= (- cr pos) 12) -5)")
    ("H105_status_non_sp_after_code" "http1_target_host_and_chunk_ext_strict"
      "((not (= (get-u8 buf (+ pos 12)) 32)) -5)" "((not (= (get-u8 buf (+ pos 12)) 32)) (+ (* ver 1000) code))")
    ("H106_status_tab_after_ver" "http1_target_host_and_chunk_ext_strict"
      "((not (= (get-u8 buf (+ pos 8)) 32)) -5)" "((not (or (= (get-u8 buf (+ pos 8)) 32) (= (get-u8 buf (+ pos 8)) 9))) -5)")
    ("H107_status_short_code" "http1_target_host_and_chunk_ext_strict" "((< (- cr pos) 12) -5)" "((< (- cr pos) 12) -4)")
    ("H108_ctl_cr_accepted" "http1_ctl_always_rejected"
      "(or (= b 9) (and (>= b 32) (<= b 126))" "(or (= b 9) (= b 13) (and (>= b 32) (<= b 126))")
    ("H109_req_into_skips_flags" "http1_flags_out_of_range_rejected"
      "(not (flags-valid? flags))\n              (< max-target 1)" "nil\n              (< max-target 1)")
    ("H110_meta_rc_small_m2" "http1_meta_undersized_rejected"
      "(< (i64-vec-len meta) 8) -1 (get-i64 meta 0)" "(< (i64-vec-len meta) 8) -2 (get-i64 meta 0)")
    ("H111_req_cfg_error_code" "http1_all_15_error_codes_exact"
      "(< max-body 0) (> max-body lim))\n        (meta-err meta -1)\n        (let* ((end (+ off n))\n               (capped (> n max-head-bytes))\n               (scan-end (if capped (+ off max-head-bytes) end))\n               (cr (find-crlf buf off scan-end end capped)))\n          (cond\n            ((< cr 0) (meta-err meta cr))\n            ((< cr off) (meta-err meta -2))\n            ((> (+ cr 2) scan-end) (meta-err meta -2))\n            (t\n             (let ((sp1"
      "(< max-body 0) (> max-body lim))\n        (meta-err meta -2)\n        (let* ((end (+ off n))\n               (capped (> n max-head-bytes))\n               (scan-end (if capped (+ off max-head-bytes) end))\n               (cr (find-crlf buf off scan-end end capped)))\n          (cond\n            ((< cr 0) (meta-err meta cr))\n            ((< cr off) (meta-err meta -2))\n            ((> (+ cr 2) scan-end) (meta-err meta -2))\n            (t\n             (let ((sp1"))))
