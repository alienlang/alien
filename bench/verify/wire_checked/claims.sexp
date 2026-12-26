;; Counterexamples: a fault of mutants.sexp, and an input for which the committed statement `h` of its theorem is false
;; over the faulty source. Every public theorem has one. `!` is a premise that the kernel evaluates.
;; bench/verify/refute/lean_claims.aln checks them.
(claims
  ;; Lemmas that definitions or statements use, so their proofs are checked even when proofs are skipped.
  (keep "sec_plan_valid_n_nonneg")
  (cases
    ("M01_wasm_leb_sz_128" "((h 128).1!).2.2.2.1")
    ("M02_wasm_leb_sz_u32cap" "(h 4294967296).2")
    ("M03_wasm_leb_write_sz_guard" "(h [0] 0 1 1!!!!!).2.2")
    ("M04_wasm_leb_5th_hi_bits" "h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 244, 244, 255, 144, 27] 15 20")
    ("M05_wasm_leb_6byte_accept" "h [183, 255, 255, 240, 128] 0 5")
    ("M06_wasm_s32_5th_guard" "(h [255, 137, 244, 255, 10] 0 5!!!!!!!).2.1")
    ("M07_wasm_s32_neg_sign_ext" "(((h [0] 0 1 (-64)).2!).2.2!!!).2.2")
    ("M08_wasm_hdr_emit_magic" "((h [0, 0, 0, 0, 0, 0, 0, 0]).2!).2.1")
    ("M09_wasm_hdr_valid_ver" "((h [0, 0, 0, 0, 0, 0, 0, 0]).2!).2.1")
    ("M10_wasm_sec_mvp_datacount" "(h [] 0 0 0 true!!!).2.2.2.1.2.2.2.2.2.2.2.2.2.2.2.1")
    ("M11_wasm_sec_dup_noncustom" "((h [2] 0 1 2 false!!!).2.1!).2.1")
    ("M12_wasm_sec_rank_swap_10_11" "(h [] 0 0 0 false!!!).2.2.2.1.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("M13_wasm_sec_next_pos_end" "(((h [0, 0, 0, 0, 0, 0, 0] 4 7 0 false!!!).2.1!).2.2!).2.1 0 6")
    ("M14_wasm_sec_next_pos_q" "(((h [0, 1, 0] 0 3 0 false!!!).2.1!).2.2!).2.2 1 2")
    ("M15_wasm_sec_custom_name_skip" "(((h [0, 0, 0, 0, 0, 0, 0, 0] 4 8 0 false!!!).2.1!).2.2!).2.1 0 6")
    ("M16_wasm_emit_copy_offset" "((h [] [] 0 false).1 [0, 0, 0] 0 0 [0] 0 1!!!!!!!!).2.2.1")
    ("M17_hpack_int_sz_inline" "((h 1 1).1!).2.2.2.1")
    ("M18_hpack_int_sz_u32cap" "(h 1 4294967296).2")
    ("M19_hpack_write_cont_rem" "(h [0, 0] 0 2 0 1 1!!!!!!!).2.2.2")
    ("M20_hpack_write_prefix_clobber" "(h [0] 0 1 2 1 0!!!!!!!).2.1")
    ("M21_hpack_read_step_limit" "h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 237, 255, 244, 151, 109] 13 19 1")
    ("M23_h2_hdr_write_plen_hi" "(h [0, 0, 0, 0, 0, 0, 0, 0, 0] 0 9 32768 0 0 0 32768!!!!!!!!!!!!!).2.2.2.1")
    ("M24_h2_hdr_sid_u31_cap" "((h [] 0 0 16384).2.2.2.2 [0, 0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 0 2147483648!).1")
    ("M26_h2_hdr_min_mfs" "(h [] 0 0 8192).1")
    ("M27_h2_pad_underflow" "(h [2, 0] 0 2 8 0).2.1")
    ("M28_h2_window_update_zero" "((((h [0, 0, 0, 0] 0 _ _ 0 0).2!).2.2.2.2.2.2.2 rfl).2 rfl).1")
    ("M29_h2_push_promise_zero" "((h [0, 0, 0, 0] 0 4 5 0 1).2!).2.2.2.2.2.2.1")
    ("M30_h2_data_skip_unpad" "((h [] 0 0 0 40 1).2!).2.2.1")
    ("M31_hpack_dyn_post_hdr" "(h true 0 0 0 0).1")
    ("M32_hpack_dyn_max_two" "(h false 2 0 0 0).2.2.2.2.1")
    ("M33_hpack_dyn_shrink_bug" "(h false 0 1 0 0).2.2.1")
    ("M34_hpack_dyn_ascending_bug" "(((h false _ 1 0 0).2.1 _ 0 2!).1 rfl).2.2.2.2.2.1 rfl")
    ("M35_hpack_dyn_pending_shrink" "(h false 0 1 0 0).2.2.2.2.2")
    ("M37_wasm_utf8_overlong_c0" "((h [0, 0, 0, 0, 0, 0, 193, 159] 6 8).2.1!).1")
    ("M38_wasm_utf8_e0_overlong" "((h [0, 0, 0, 224, 152, 144] 3 6).2.1!).2.1")
    ("M39_wasm_utf8_surrogate" "((h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 237, 167, 138] 14 17).2.1!).2.2.1")
    ("M40_wasm_utf8_f4_ovf" "((h [244, 159, 170, 167] 0 4).2.1!).2.2.2.2")
    ("M41_h2_prio_self_dep" "((((h [0, 0, 0, 1, 0] 0 _ 2 0 _).2!).2.2.2.2.1!).2 rfl).1 rfl")
    ("M42_h2_hdrs_prio_hdr_skip" "((h [] 0 0 1 176 1).2!).2.2.2.1")
    ("M43_h2_push_promise_odd" "((h [0, 0, 0, 1] 0 4 5 0 1).2!).2.2.2.2.2.2.1")
    ("M44_h2_settings_win_ovf" "((h [] 0 0).1 4 (-1)).2.1")
    ("M45_h2_settings_loop_skip" "(((((h [0, 8, 0, 0, 0, 182] 0 6 4 0 0).2!).2.2.2.2.2.1!).2!).2!).2")
    ("M46_h2_settings_err_collapse"
      "((h [0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 128, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 8 162).2!).2.2 0")
    ("M47_h2_settings_last_err_wins"
      "((h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 8, 0, 0, 0, 84, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 191, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 198).2!).2.2 7")
    ("M48_wasm_leb_read_bounds_code" "(h [] 0 0 0 (-2)!).2")
    ("M49_hpack_read_bounds_code" "(h [] 0 0 1 0 (-2)!).2")))
