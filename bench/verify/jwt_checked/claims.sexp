;; Counterexamples: a fault of mutants.sexp, and an input for which the committed statement `h` of its theorem is false
;; over the faulty source. Every public theorem has one. `!` is a premise that the kernel evaluates.
;; bench/verify/refute/lean_claims.aln checks them.
(claims
  (cases
    ("J01_b64_upper_hi" "h 91")
    ("J02_b64_lower_lo" "h 96")
    ("J03_b64_digit_off" "h 48")
    ("J04_b64_accept_plus" "h.1")
    ("J05_b64_accept_slash" "h.2.1")
    ("J06_b64_enc_plus" "(h 62!!).1")
    ("J07_b64_enc_slash" "(h 63!!).1")
    ("J08_b64_dlen_mod1" "(h 1).2.1")
    ("J09_b64_elen_tail" "(h 1).2.2.1")
    ("J10_b64_span_mod1_code" "(h [0] 0 1).2.1")
    ("J11_b64_trail_rem2_mask"
      "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 65, 81] 23 25 24!!!).1")
    ("J12_b64_trail_rem3_mask" "(h [0, 0, 97, 108, 103] 2 5 2!!!).2")
    ("J13_b64_trail_rem2_code"
      "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 65, 81] 23 25 1!!!).1")
    ("J14_b64_dec_chk_prop" "((h [] [] 0 1 0).1!).1")
    ("J15_b64_dec_chk_cap_code" "((h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] [] 12 12 1).2!!).1")
    ("J16_b64_enc_chk_cap_code" "((h [] [] 0 0 1).2!!!!!).1")
    ("J17_alg_mask_eddsa" "h.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("J18_alg_allowed_hs256" "(h 0).1")
    ("J19_alg_allowed_eddsa" "(h 2048).2.2.2")
    ("J20_finish_alg_none_bypass" "h 0")
    ("J21_ascii_lower_none_case" "h 0 78 111 78 101")
    ("J22_str_tag_none_drop" "h 110 111 110 101")
    ("J23_finish_alg_missing" "h.1")
    ("J24_finish_alg_nonstr" "h.2.2.1")
    ("J25_finish_alg_dup" "h.2.2.2.2.2.2.1")
    ("J26_finish_alg_allowlist" "h.2.2.2.2.2.2.2.2.2.1")
    ("J27_reject_crit_bypass" "h.2.2.2.2.2.2.2.2.2.2.2.1")
    ("J28_dup_alg_overwrite" "h.2.2.2.2.2.2.1")
    ("J29_str_tag_eddsa" "h.2.2.2.2.2.2.2.2.2.2.2.2")
    ("J30_utf8_overlong_2b" "h.2.1")
    ("J31_utf8_overlong_3b" "h.2.2.2.1")
    ("J32_utf8_surrogate_3b" "h.2.2.2.2.1")
    ("J33_utf8_overlong_4b" "h.2.2.2.2.2.1")
    ("J34_utf8_above_10ffff" "h.2.2.2.2.2.2.1")
    ("J35_json_unescaped_ctrl" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("J36_json_lone_low_surr" "h.2.2.2.2.2.2.2.2.2.2.2.1")
    ("J37_json_lone_high_surr" "h.2.2.2.2.2.2.2.2.2.2.1")
    ("J38_json_num_lead_zero" "h.2.2.2.2.2.1")
    ("J39_json_num_trail_dot" "h.2.2.2.2.2.2.1")
    ("J40_json_num_bad_exp" "h.2.2.2.2.2.2.2.1")
    ("J41_json_depth_off_by_one" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("J42_json_trailing_garbage" "h.2.2.2.2.1")
    ("J43_split_one_dot" "((h [46] 0 1).2 0 (-1)!).2.2.1")
    ("J44_split_three_dots"
      "((h [46, 0, 0, 46, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 46] 0 101).2 0
      3!).2.2.2.2.2.2.2 100")
    ("J45_into_hdr_pay_cap_code" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("J45b_compact_max_token_code" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("J46_into_missing_dots_code" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("J47_into_extra_dots_code" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("J48_into_empty_hdr_code" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("J49_into_empty_sig_code" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("J50_into_empty_pay_code" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("J51_into_hdr_b64_prop" "h.2.2.2.2.2.2.2.2.2.1")
    ("J52_into_pay_b64_prop" "h.2.2.2.2.2.2.2.2.2.2.1")
    ("J53_into_sig_b64_prop" "h.2.2.2.2.2.2.2.2.2.2.2.1")
    ("J54_into_scratch_cap_code" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("J55_wrapper_valid_p_gt1"
      "(h [101, 121, 74, 104, 98, 71, 99, 105, 79, 105, 74, 73, 85, 122, 73, 49, 78, 105, 74, 57, 46, 46, 65, 81] 0 24
      2 1 24 15 0 1).1")
    ("J56_enc_empty_hdr_code" "h.2.2.2.1")
    ("J57_enc_empty_sig_code" "h.2.2.2.2.1")
    ("J58_enc_empty_pay_code" "h.2.2.2.2.2.1")
    ("J59_enc_cap_code" "h.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("J60_enc_dot1_corrupt" "h.2.1")
    ("J61_json_ws_accepts_vt" "h.1 11")
    ("J62_flags_valid_hi_16" "(h [] [] [] [] [] 0 0 0 0 0 0 0 0 0).1 16")
    ("J63_flags_valid_lo_m1" "(h [] [] [] [] [] 0 0 0 0 0 0 0 0 0).1 (-1)")
    ("J65_scratch_new_cap_16m_m1" "h.2.2.1")
    ("J66_b64_elen_hi_off1" "h.2.2.2.2.2.2.1")
    ("J67_enc_compact_len_overflow" "h.2.2.2.2.2.2.2.2.2.2.1")
    ("J70_scratch_new_dirty" "(h 3) 1")
    ("J71_decode_tail3_shift" "(h [0,1] [0,0,0] [0,0] 0 2 0 0!!!!!!!!).2 1")
    ("J72_alg_13_bit_allows_14" "(h 4096 14!)")
    ("J73_zero_mask_skips_alg_check"
      "(h [123, 34, 97, 108, 103, 34, 58, 34, 110, 111, 110, 101, 34, 125] 0 14 8 true false 1 0!)")
    ("J74_none_value_as_unknown" "(h 1).1")
    ("J75_empty_hdr_dirties_scratch" "(h [46,46] [0,0,0,0,0] 0 2 0 1 10 10 10 5!).2 1")
    ("J76_into_token_cap_off_by_one"
      "(h ([101, 121, 74, 104, 98, 71, 99, 105, 79, 105, 74, 73, 85, 122, 73, 49, 78, 105, 74, 57, 46, 101, 51, 48,
      46, 65, 65]) (List.replicate 40 (0 : Int)) 0 27 0 1 26 100 100 5!).2.2.2.2.2.2.1")
    ("J77_compact_scratch_short" "(h 1)")
    ("J78_split_status_one" "h")
    ("J79_large_hdr_cap_rejects"
      "(h ([101, 121, 74, 104, 98, 71, 99, 105, 79, 105, 74, 73, 85, 122, 73, 49, 78, 105, 74, 57, 46, 101, 51, 48,
      46, 65, 65]) 0 27 0 1 100 100 2000000 100 100 8!!!!!!!!!!!!!!!!!)")
    ("J80_compact_scratch_from_shorter_part" "h.2.2.2.2.2.1"))
  (scripts
    ("J65_scratch_new_cap_16m_m1"
"  have e : jwt_checked_jwt_scratch_new_typed 16777216 = aU8VecMakeTyped 1 0 := by
    unfold jwt_checked_jwt_scratch_new_typed
    split
    . rename_i q
      exact absurd q (by decide)
    . rfl
  rw [e] at k
  revert k
  decide +kernel
")))
