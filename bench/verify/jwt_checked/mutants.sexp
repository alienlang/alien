(suite
  (name "jwt_checked")
  (source "lib/checked_mods/jwt_checked.aln")
  (roots-file "bench/verify/jwt_checked/jwt_roots.txt")
  (roots-module "JwtCheckedExtracted")
  (extracted-mod "JwtCheckedExtracted")
  (proof-file "bench/verify/jwt_checked/JwtCheckedProof.lean")
  (extract-args ("--import-prelude" "--typed"))
  (mutants (
    ("J01_b64_upper_hi" "b64url_char_val_exact" "((and (>= b 65) (<= b 90)) (- b 65))" "((and (>= b 65) (<= b 91)) (- b 65))")
    ("J02_b64_lower_lo" "b64url_char_val_exact" "((and (>= b 97) (<= b 122)) (- b 71))" "((and (>= b 96) (<= b 122)) (- b 71))")
    ("J03_b64_digit_off" "b64url_char_val_exact" "((and (>= b 48) (<= b 57)) (+ b 4))" "((and (>= b 48) (<= b 57)) (+ b 5))")
    ("J04_b64_accept_plus" "b64url_char_val_rejects_illegal" "((= b 45) 62)" "((= b 43) 62)")
    ("J05_b64_accept_slash" "b64url_char_val_rejects_illegal" "((= b 95) 63)" "((= b 47) 63)")
    ("J06_b64_enc_plus" "b64url_val_char_bijection" "((= v 62) 45)" "((= v 62) 43)")
    ("J07_b64_enc_slash" "b64url_val_char_bijection" "((= v 63) 95)" "((= v 63) 47)")
    ("J08_b64_dlen_mod1" "b64url_decoded_len_exact"
      "((= r 1) -3)\n          ((= r 0) (* 3 q))" "((= r 1) -2)\n          ((= r 0) (* 3 q))")
    ("J09_b64_elen_tail" "b64url_encoded_len_exact" "(if (= r 0) (* 4 q) (+ (* 4 q) (+ r 1)))" "(if (= r 0) (* 4 q) (+ (* 4 q) r))")
    ("J10_b64_span_mod1_code" "b64url_validate_span_sound"
      "((= r 1) -3)\n           ((< (b64url-scan-chars buf pos end n) 0) -2)"
      "((= r 1) -2)\n           ((< (b64url-scan-chars buf pos end n) 0) -2)")
    ("J11_b64_trail_rem2_mask" "b64url_non_malleability"
      "(if (not (= (mod v1 16) 0)) -4 (b64url-decoded-len n))" "(if (not (= (mod v1 8) 0)) -4 (b64url-decoded-len n))")
    ("J12_b64_trail_rem3_mask" "b64url_non_malleability"
      "(if (not (= (mod v2 4) 0)) -4 (b64url-decoded-len n))" "(if (not (= (mod v2 2) 0)) -4 (b64url-decoded-len n))")
    ("J13_b64_trail_rem2_code" "b64url_non_malleability"
      "(if (not (= (mod v1 16) 0)) -4 (b64url-decoded-len n))" "(if (not (= (mod v1 16) 0)) -2 (b64url-decoded-len n))")
    ("J14_b64_dec_chk_prop" "b64url_decode_error_propagation" "((< dlen 0) dlen)" "((< dlen 0) -2)")
    ("J15_b64_dec_chk_cap_code" "b64url_decode_error_propagation"
      "(> dlen (- dst-len dst-off))) -5)" "(> dlen (- dst-len dst-off))) -1)")
    ("J16_b64_enc_chk_cap_code" "b64url_encode_error_propagation"
      "(> elen (- dst-len dst-off))) -5)" "(> elen (- dst-len dst-off))) -1)")
    ("J17_alg_mask_eddsa" "jwt_alg_mask_exact" "(13 4096)" "(13 2048)")
    ("J18_alg_allowed_hs256" "jwt_alg_allowed_bit_exact" "(1 (= (mod mask 2) 1))" "(1 (= (mod mask 2) 0))")
    ("J19_alg_allowed_eddsa" "jwt_alg_allowed_bit_exact" "(13 (= (mod (/ mask 4096) 2) 1))" "(13 (= (mod (/ mask 2048) 2) 1))")
    ("J20_finish_alg_none_bypass" "jwt_finish_alg_none_impossible" "((= alg-st 15) -13)" "((= alg-st 15) 0)")
    ("J21_ascii_lower_none_case" "jwt_alg_none_json_impossible" "(if (and (>= c 65) (<= c 90)) (+ c 32) c)" "c")
    ("J22_str_tag_none_drop" "json_str_tag_none_all_cases" "(if (and (= c0 110) (= c1 111) (= c2 110) (= c3 101)) 15 14)" "14")
    ("J23_finish_alg_missing" "jwt_json_alg_errors_exact" "((= alg-st 0) -14)" "((= alg-st 0) 0)")
    ("J24_finish_alg_nonstr" "jwt_json_alg_errors_exact" "((= alg-st 16) -15)" "((= alg-st 16) -14)")
    ("J25_finish_alg_dup" "jwt_json_alg_errors_exact" "((= alg-st 17) -16)" "((= alg-st 17) 1)")
    ("J26_finish_alg_allowlist" "jwt_json_alg_errors_exact"
      "(if (jwt-alg-allowed? allowed-alg-mask alg-st) alg-st -17)" "(if (jwt-alg-allowed? allowed-alg-mask alg-st) alg-st alg-st)")
    ("J27_reject_crit_bypass" "jwt_json_alg_errors_exact"
      "((and check-alg reject-crit (= depth 1) (= kt 17)) -12)" "((and check-alg reject-crit (= depth 99) (= kt 17)) -12)")
    ("J28_dup_alg_overwrite" "jwt_json_alg_errors_exact"
      "(nast (cond ((= alg-st 0) 0) ((= alg-st 15) 15) (t 17)))" "(nast (cond ((= alg-st 0) 0) ((= alg-st 15) 15) (t 0)))")
    ("J29_str_tag_eddsa" "jwt_json_all_13_algs_exact" "(298034942785 13)" "(298034942785 14)")
    ("J30_utf8_overlong_2b" "jwt_utf8_rfc3629_exact" "((< b 194) 0)" "((< b 192) 0)")
    ("J31_utf8_overlong_3b" "jwt_utf8_rfc3629_exact" "(if (= b 224) 160 128)" "128")
    ("J32_utf8_surrogate_3b" "jwt_utf8_rfc3629_exact" "(if (= b 237) 159 191)" "191")
    ("J33_utf8_overlong_4b" "jwt_utf8_rfc3629_exact" "(if (= b 240) 144 128)" "128")
    ("J34_utf8_above_10ffff" "jwt_utf8_rfc3629_exact" "(if (= b 244) 143 191)" "191")
    ("J35_json_unescaped_ctrl" "jwt_json_rfc8259_strict_exact" "((< b 32) -12)" "((< b 10) -12)")
    ("J36_json_lone_low_surr" "jwt_json_rfc8259_strict_exact" "((and (>= u1 56320) (<= u1 57343)) -12)" "((< u1 -1) -12)")
    ("J37_json_lone_high_surr" "jwt_json_rfc8259_strict_exact"
      "((and (>= u1 55296) (<= u1 56319))" "((and (>= u1 55296) (<= u1 55295))")
    ("J38_json_num_lead_zero" "jwt_json_rfc8259_strict_exact"
      "((= b0 48)\n                        (if (and (< p0n end) (>= (get-u8 buf p0n) 48) (<= (get-u8 buf p0n) 57))"
      "((= b0 47)\n                        (if (and (< p0n end) (>= (get-u8 buf p0n) 48) (<= (get-u8 buf p0n) 57))")
    ("J39_json_num_trail_dot" "jwt_json_rfc8259_strict_exact"
      "(if (or (>= pf end) (< (get-u8 buf pf) 48) (> (get-u8 buf pf) 57))\n                     -12"
      "(if (or (>= pf end) (< (get-u8 buf pf) 48) (> (get-u8 buf pf) 57))\n                     pf")
    ("J40_json_num_bad_exp" "jwt_json_rfc8259_strict_exact"
      "(if (or (>= p2 end) (< (get-u8 buf p2) 48) (> (get-u8 buf p2) 57))\n          -12"
      "(if (or (>= p2 end) (< (get-u8 buf p2) 48) (> (get-u8 buf p2) 57))\n          p2")
    ("J41_json_depth_off_by_one" "jwt_json_rfc8259_strict_exact"
      "(if (>= depth max-depth)\n                -12" "(if (> depth max-depth)\n                -12")
    ("J42_json_trailing_garbage" "jwt_json_rfc8259_strict_exact" "((= depth 0) (if (= p0 end) -1 -12))" "((= depth 0) -1)")
    ("J43_split_one_dot" "jwt_split_compact_exact" "((< d2 0) (JwtSplitRes -1 -1 -6))" "((< d2 0) (JwtSplitRes d1 -1 0))")
    ("J44_split_three_dots" "jwt_split_compact_exact"
      "((>= (jwt-find-dot buf (+ d2 1) end) 0) (JwtSplitRes -1 -1 -7))" "((>= (jwt-find-dot buf (+ d2 1) end) 0) (JwtSplitRes d1 d2 0))")
    ("J45_into_hdr_pay_cap_code" "jwt_all_17_error_codes_pinned"
      "((or (> hdr-dlen max-hdr) (> pay-dlen max-pay))\n                                  (scratch-set-rc scratch -11))"
      "((or (> hdr-dlen max-hdr) (> pay-dlen max-pay))\n                                  (scratch-set-rc scratch -1))")
    ("J45b_compact_max_token_code" "jwt_all_17_error_codes_pinned" "((> n max-token) -11)" "((> n max-token) -1)")
    ("J46_into_missing_dots_code" "jwt_all_17_error_codes_pinned"
      "(if (< d1 0)\n           (scratch-set-rc scratch -6)" "(if (< d1 0)\n           (scratch-set-rc scratch -7)")
    ("J47_into_extra_dots_code" "jwt_all_17_error_codes_pinned"
      "((>= (jwt-find-dot buf (+ d2 1) end) 0)\n                (scratch-set-rc scratch -7))"
      "((>= (jwt-find-dot buf (+ d2 1) end) 0)\n                (scratch-set-rc scratch -6))")
    ("J48_into_empty_hdr_code" "jwt_all_17_error_codes_pinned"
      "((= hdr-len 0) (scratch-set-rc scratch -8))" "((= hdr-len 0) (scratch-set-rc scratch -12))")
    ("J49_into_empty_sig_code" "jwt_all_17_error_codes_pinned"
      "((and (= sig-len 0) (not (flag-set? flags 1))) (scratch-set-rc scratch -9))"
      "((and (= sig-len 0) (not (flag-set? flags 1))) (scratch-set-rc scratch -8))")
    ("J50_into_empty_pay_code" "jwt_all_17_error_codes_pinned"
      "((and (= pay-len 0) (not (flag-set? flags 2))) (scratch-set-rc scratch -10))"
      "((and (= pay-len 0) (not (flag-set? flags 2))) (scratch-set-rc scratch -9))")
    ("J51_into_hdr_b64_prop" "jwt_all_17_error_codes_pinned"
      "(if (< hdr-dlen 0)\n                         (scratch-set-rc scratch hdr-dlen)"
      "(if (< hdr-dlen 0)\n                         (scratch-set-rc scratch -2)")
    ("J52_into_pay_b64_prop" "jwt_all_17_error_codes_pinned"
      "(if (< pay-dlen 0)\n                             (scratch-set-rc scratch pay-dlen)"
      "(if (< pay-dlen 0)\n                             (scratch-set-rc scratch -2)")
    ("J53_into_sig_b64_prop" "jwt_all_17_error_codes_pinned"
      "((< sig-dlen 0)\n                                  (scratch-set-rc scratch sig-dlen))"
      "((< sig-dlen 0)\n                                  (scratch-set-rc scratch -2))")
    ("J54_into_scratch_cap_code" "jwt_all_17_error_codes_pinned"
      "(if (< (u8-vec-len scratch) (+ 1 need-dec))\n                                      (scratch-set-rc scratch -5)"
      "(if (< (u8-vec-len scratch) (+ 1 need-dec))\n                                      (scratch-set-rc scratch -1)")
    ("J55_wrapper_valid_p_gt1" "jwt_wrapper_propagation"
      "(> (jwt-validate-compact buf off n flags allowed-alg-mask max-token max-hdr max-pay max-depth) 0)"
      "(> (jwt-validate-compact buf off n flags allowed-alg-mask max-token max-hdr max-pay max-depth) 1)")
    ("J56_enc_empty_hdr_code" "jwt_encode_compact_errors_exact" "((= hlen 0) -8)" "((= hlen 0) -1)")
    ("J57_enc_empty_sig_code" "jwt_encode_compact_errors_exact"
      "((and (= slen 0) (not (flag-set? flags 1))) -9)" "((and (= slen 0) (not (flag-set? flags 1))) -8)")
    ("J58_enc_empty_pay_code" "jwt_encode_compact_errors_exact"
      "((and (= plen 0) (not (flag-set? flags 2))) -10)" "((and (= plen 0) (not (flag-set? flags 2))) -9)")
    ("J59_enc_cap_code" "jwt_encode_compact_errors_exact" "(> total (- dst-len dst-off))) -5)" "(> total (- dst-len dst-off))) -1)")
    ("J60_enc_dot1_corrupt" "jwt_encode_validate_roundtrip_recovery"
      "((d1 !u8-vec) (put-u8 d0 p-dot1 46))" "((d1 !u8-vec) (put-u8 d0 p-dot1 45))")
    ("J61_json_ws_accepts_vt" "jwt_json_ws_rfc8259_exact"
      "(or (= b 32) (= b 9) (= b 10) (= b 13))" "(or (= b 32) (= b 9) (= b 10) (= b 13) (= b 11))")
    ("J62_flags_valid_hi_16" "jwt_flags_bounds_exact" "(and (>= flags 0) (<= flags 15))" "(and (>= flags 0) (<= flags 16))")
    ("J63_flags_valid_lo_m1" "jwt_flags_bounds_exact" "(and (>= flags 0) (<= flags 15))" "(and (>= flags -1) (<= flags 15))")
    ("J64_scratch_len_no_hi_guard" "jwt_size_helpers_61bit_overflow_exact"
      "(if (or (< max-decoded 0) (> max-decoded 16777216)) -1 (+ 1 max-decoded))" "(if (< max-decoded 0) -1 (+ 1 max-decoded))")
    ("J65_scratch_new_cap_16m_m1" "jwt_size_helpers_61bit_overflow_exact"
      "(if (and (>= max-decoded 0) (<= max-decoded 16777216))" "(if (and (>= max-decoded 0) (<= max-decoded 16777215))")
    ("J66_b64_elen_hi_off1" "jwt_size_helpers_61bit_overflow_exact"
      "(if (or (< n 0) (> n 864691128455135231))" "(if (or (< n 0) (> n 864691128455135232))")
    ("J67_enc_compact_len_overflow" "jwt_size_helpers_61bit_overflow_exact"
      "((> (+ (+ eh ep) 2) (- lim es)) -1)" "((> (+ (+ eh ep) 2) lim) -1)")
    ("J68_compact_ignores_json_pay_flag" "jwt_compact_scratch_sizing_exact"
      "(let ((need-dec (if (flag-set? flags 4)\n                             (if (> pay-dlen hdr-dlen) pay-dlen hdr-dlen)\n                             hdr-dlen)))"
      "(let ((need-dec (if (> pay-dlen hdr-dlen) pay-dlen hdr-dlen)))")
    ("J69_compact_cap_16m_off_by_one" "jwt_compact_scratch_sizing_exact" "(if (> need-dec 16777216)" "(if (>= need-dec 16777216)")
    ("J70_scratch_new_dirty" "jwt_scratch_new_clean"
      "(u8-vec-make (+ 1 max-decoded) 0)" "(u8-vec-make (+ 1 max-decoded) 1)")
    ("J71_decode_tail3_shift" "b64url_encode_decode_inverse"
      "(put-u8 d0 (+ dp 1) (+ (* (mod v1 16) 16) (/ v2 4)))" "(put-u8 d0 (+ dp 1) (+ (* (mod v1 16) 16) (/ v2 8)))")
    ("J72_alg_13_bit_allows_14" "jwt_alg_allowed_out_of_range_false"
      "(13 (= (mod (/ mask 4096) 2) 1))\n      (else nil)" "(14 (= (mod (/ mask 4096) 2) 1))\n      (else nil)")
    ("J73_zero_mask_skips_alg_check" "jwt_validate_json_object_none_mask_indep"
      "(json-val-loop buf (+ p0 1) end 0 1 0 max-depth check-alg reject-crit"
      "(json-val-loop buf (+ p0 1) end 0 1 0 max-depth (and check-alg (not (= allowed-alg-mask 0))) reject-crit")
    ("J74_none_value_as_unknown" "jwt_alg_none_escaped_impossible"
      "(cond ((= st 15) 15) ((and (>= st 1) (<= st 13)) st) (t 14))"
      "(cond ((= st 15) 14) ((and (>= st 1) (<= st 13)) st) (t 14))")
    ("J75_empty_hdr_dirties_scratch" "jwt_validate_into_preserves_clean_scratch"
      "((= hdr-len 0) (scratch-set-rc scratch -8))" "((= hdr-len 0) (scratch-set-rc (put-u8 scratch 1 1) -8))")
    ("J76_into_token_cap_off_by_one" "jwt_validate_into_sound"
      "((> n max-token) (scratch-set-rc scratch -11))" "((> n (+ max-token 1)) (scratch-set-rc scratch -11))")
    ("J77_compact_scratch_short" "jwt_compact_alg_none_impossible"
      "max-hdr max-pay max-depth (jwt-scratch-new need-dec))))"
      "max-hdr max-pay max-depth (jwt-scratch-new (- need-dec 1)))))")
    ("J78_split_status_one" "jwt_rfc7515_appendix_a1_exact" "(t (JwtSplitRes d1 d2 0))" "(t (JwtSplitRes d1 d2 1))")
    ("J79_large_hdr_cap_rejects" "jwt_compact_cap_monotone"
      "((or (> hdr-dlen max-hdr) (> pay-dlen max-pay))\n                                  (scratch-set-rc scratch -11))"
      "((or (> hdr-dlen max-hdr) (> pay-dlen max-pay) (> max-hdr 1000000))\n                                  (scratch-set-rc scratch -11))")
    ("J80_compact_scratch_from_shorter_part" "jwt_compact_scratch_sizing_exact"
      "(if (> pay-dlen hdr-dlen) pay-dlen hdr-dlen)" "(if (> pay-dlen hdr-dlen) hdr-dlen pay-dlen)"))))
