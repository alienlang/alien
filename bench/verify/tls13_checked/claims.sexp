;; Counterexamples: a fault of mutants.sexp, and an input for which the committed statement `h` of its theorem is false
;; over the faulty source. Every public theorem has one. `!` is a premise that the kernel evaluates.
;; bench/verify/refute/lean_claims.aln checks them.
(claims
  (helpers "def zeros : List Int := aI64VecMakeTyped 2187 0
theorem zeros_clean : ScratchZero zeros :=
  And.intro (by unfold zeros; rw [alien_i64Len_make 2187 0 (by omega)]; omega)
    (fun i _ h => alien_i64Ref_make 2187 0 i (by omega) h)
theorem zeros_words : SliceWordsU60 zeros 1094 :=
  And.intro zeros_clean.1 (And.intro (by omega) (And.intro (by omega) (fun i h0 h1 => by
    rw [zeros_clean.2 i (by omega) (by omega)]; omega)))
")
  (cases
    ("T01_rec_type_allow_24" "h 24")
    ("T02_hs_type_allow_99" "h 99")
    ("T03_hostname_allow_space" "h 32")
    ("T04_hostname_allow_del" "h 127")
    ("T05_hrr_random_word0_corrupt"
      "(h [207, 33, 173, 117, 229, 154, 97, 17, 190, 29, 140, 2, 30, 101, 184, 145, 194, 162, 17, 22, 122, 187, 140,
      94, 7, 158, 9, 226, 200, 168, 51, 156] 0).1!")
    ("T08_seen_has_small_vec" "(h zeros 0!!).2.2.2.2.2 [] 0")
    ("T10_rec_bad_ctype_err_code" "h [0, 0, 0, 0, 0] 0 5")
    ("T11_ccs_allow_byte2" "h [20, 3, 3, 0, 1, 1] 0 6 6")
    ("T12_ccs_allow_len2" "h [20, 3, 3, 0, 1, 1] 0 6 6")
    ("T14_alert_allow_len3" "h [21, 3, 3, 0, 2, 1, 0] 0 7 7")
    ("T15_hs_rec_allow_16385" "(h ([22,3,3,64,1] ++ (List.replicate 16385 1)) 0 16390 16390!).1!")
    ("T16_hs_rec_allow_v30" "h [22, 3, 0, 0, 4, 0, 0, 0, 0] 0 9 9")
    ("T21_valid_records_allow_neg2_off" "(h [] (-2) 1).1")
    ("T24_sni_allow_two_entries" "(h [0, 0, 0, 0, 94, 0, 0, 3, 33, 106, 58] 3 11!).2.2.2.2.2.2.1")
    ("T25_sni_allow_trailing_dot" "(h [0, 6, 0, 0, 3, 97, 48, 46] 0 8!).2.2.2.2.2.2.2.2.1")
    ("T26_sig_algs_allow_odd" "h [0, 7, 0, 0, 0, 0, 0, 0, 0] 0 9")
    ("T27_alpn_allow_empty_proto" "h 2 [0] 0 1")
    ("T28_alpn_ee_allow_two_protos" "h [0, 8, 1, 0, 0, 0, 0, 0, 0, 0] 0 10")
    ("T29_sv_sh_allow_tls12" "(h [3,3] 0 2 2).1!")
    ("T35_ks_sh_allow_hrr_2b" "(h [0,0] 0 2 2!).2.2.2")
    ("T37_ext_body_oob_dend" "(h [] 1 0 1 1!).2.2.2.1")
    ("T38_ext_body_oob_ctx" "h 2 7")
    ("T39_ext_dup_bypass" "h [0, 0, 0, 0] 0 4 0 [0]")
    ("T40_ext_psk_non_last_bypass"
      "h [0, 41, 0, 44, 0, 7, 0, 1, 9, 0, 0, 0, 0, 0, 33, 32, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 52 zeros")
    ("T45_ch_allow_comp_nonzero"
      "((h ([3,3] ++ (List.replicate 32 0) ++ [0,0,2,19,1,1,1,0,9,0,43,0,5,4,3,4,3,3]) 0 52 zeros!
      zeros_clean).2.2.2!)")
    ("T47_sh_allow_comp_nonzero"
      "((h ([3,3] ++ (List.replicate 32 0) ++ [0,19,1,1,0,6,0,43,0,2,3,4]) 0 46 zeros! zeros_clean).2.2.2!)")
    ("T50_nst_allow_empty_ticket" "((h (List.replicate 13 0) 0 13 zeros! zeros_clean).2.2.2!)")
    ("T54_cv_allow_empty_sig" "h [0, 0, 0, 0] 0 4")
    ("T55_fin_allow_len64" "h 4 68")
    ("T56_ku_allow_val2" "h [0, 0, 0, 0, 2] 4 5")
    ("T58_hs_into_unk_return_0" "(h [99,0,0,0] 0 4 zeros).2.1")
    ("T59_valid_hs_allow_neg2_off" "(h [] (-2) 1).1")
    ("T60_enc_rec_allow_v31" "(h 22 769 1).2")
    ("T61_enc_ku_allow_val2" "(h 2).2")
    ("T63_enc_alpn_allow_empty" "(h []).2")
    ("T64_ext_ctx_ee_allow_45" "h 45 2")
    ("T65_ext_ctx_ee_allow_44" "h 44 4")
    ("T66_ext_ctx_nst_allow_10" "h 0 5")
    ("T67_ext_ctx_ct_allow_42" "h 42 6")
    ("T68_ext_ctx_sh_allow_42" "h 42 2")
    ("T69_ext_ctx_allow_48_oid_filters" "h 48 1")
    ("T70_ext_body_bypass_ctx_policy" "(h [] (-1) 0 0 0!).1.1")
    ("T73_psk_allow_hrr_ctx3" "(h [0,0] 0 2 3).1!")
    ("T77_err_ccs_ver_code" "h [20, 0, 0, 0, 0] 0 5")
    ("T78_err_ccs_len_code" "h [20, 3, 3, 0, 0] 0 5")
    ("T79_err_ccs_payload_code" "h [20, 3, 3, 0, 1, 0] 0 6")
    ("T80_err_alert_lvl_code" "h [21, 3, 3, 0, 2, 0, 0] 0 7")
    ("T81_err_hs_len_code" "h [22, 0, 0, 0, 0] 0 5")
    ("T82_err_hs_ver_code" "h [0, 22, 0, 0, 0, 1, 0] 1 7")
    ("T83_err_appdata_len_code" "h [23, 3, 3, 0, 0] 0 5")
    ("T84_err_ku_len_code" "(h [] 0 0!).1")
    ("T85_seen_make_one_extra_word" "h.2.1")
    ("T86_bitset_set_skips_65535" "(h zeros 65535 zeros_words!).2.2.1")
    ("T87_ccs_accepts_higher_version" "(h [20,3,4,0,1,1] 0 6!!).1")
    ("T88_alert_accepts_higher_version" "(h [21,3,4,0,2,1,0] 0 7!!).1")
    ("T89_appdata_accepts_higher_version" "(h [23,3,4,0,1,0] 0 6!).2")
    ("T90_stream_accepts_empty_span" "((h [] 0 0!)!).2.1")
    ("T91_alpn_accepts_empty_list" "((h [0,0] 0 2)!).2.2.2.1")
    ("T92_ks_ch_accepts_trailing_bytes"
      "((h [0,0,9] 0 3 zeros zeros_clean.1 (fun j _ h => zeros_clean.2 j (by omega) h)).2.2.2!).2.2.2.1")
    ("T93_ext_small_scratch_code" "(h [] 0 0 4 [0]).1")
    ("T94_ext_empty_hrr_accepted" "(h [] 0 0 3!!).2.2.2.2.2")
    ("T95_ee_vector_skips_length_check" "((h [0,0,0,42,0,0] 0 6 zeros! zeros_clean).2.2.2!).2.2.2.1")
    ("T96_cert_loop_end_off_by_one" "(h 0 [] 0 0 zeros!!! zeros_clean).2.2.1")
    ("T97_cert_list_trailing_bytes" "((h [0,0,0,0,0,0,1,5,0,0] 0 10 zeros! zeros_clean).2.2.2!).2.2.2.2.1")
    ("T98_hs_wrapper_ignores_end" "((h ([20,0,0,32] ++ (List.replicate 32 (0 : Int))) 0 4).2 36!!).1")
    ("T99_enc_hs_len_off_by_one" "(h 1 16777216).2")
    ("T100_enc_sv_sh_tls12" "h")
    ("T101_bit60_has_compares_one" "h.2.2.2.2.2.2.2.2")
    ("T102_key_update_bad_value_code" "(h [1]).2.2.2.2.2")
    ("T103_hs_overrun_code_m2" "(h [] [20,0,0,32,0] 0 0 0 5 zeros zeros_clean).2.2.2.2")
    ("T108_seen_clear_keeps_old_bits" "(h (List.replicate 2187 1)!).1.2 1")
    ("T121_cert_auth_entry_allow_zero_len" "h 2 [0,0] 0 2")
    ("T123_cert_auth_allow_empty_list" "((h [0,0] 0 2)!).2.2.2.1"))
  (scripts
    ("T108_seen_clear_keeps_old_bits"
"  have e : tls13_checked_tls13_seen_clear_typed (List.replicate 2187 1) = List.replicate 2187 1 := by
    unfold tls13_checked_tls13_seen_clear_typed
    split <;> rfl
  rw [e] at k
  revert k
  decide +kernel
")))
