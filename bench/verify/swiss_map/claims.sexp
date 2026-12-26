;; Counterexamples: a fault of mutants.sexp, and an input for which the committed statement `h` of its theorem is false
;; over the faulty source. Every public theorem has one, or a reason under `unreached`. `!` is a premise that the
;; kernel evaluates.
;; bench/verify/refute/lean_claims.aln checks them.
(claims
  ;; No source fault can reach these.
  (unreached
    ("simd16_eq_mask_exact" "speaks only about the mask model in the proof file")
    ("triangular_probe_bijection" "arithmetic of the probe sequence, without a shipped definition"))
  (cases
    ("M01_hash_even_mul" "h.2.1 1")
    ("M02_hash_sign_leak" "h.2.1 (-1)")
    ("M03_h2_sentinel_coll" "(h (-1)).2.1")
    ("M04_h1_mask_oob" "(h (-1) 0!).2")
    ("M05_ctrl_empty_wrong" "(h 128!).1")
    ("M06_ctrl_msb_thresh" "(h 128!).1")
    ("M07_ctrl_msb_mask127" "(h 128!).1")
    ("M08_clear_lsb_sub2" "(h 1!!).2.2.2.2.1")
    ("M09_clear_lsb_noop" "(h 1!!).2.2.2.2.1")
    ("M10_del16_and_bug" "(h (fun _ => 128) 0 (fun _ _ =>!)).2.2.1 0!")
    ("M11_full16_mask_bug" "(h (fun _ => 0) 0 (fun _ _ =>!)).2.2.1 15!")
    ("M12_h2s_pack_shift6" "(h 0 0!!).2.2.2")
    ("M13_h2s_inc_64" "(h 0 0!!).2.2.2")
    ("M14_next_group_linear" "h 2! 0! 2")
    ("M15_max_load_100pct" "(h 16!).2.1")
    ("M16_pow2_cap_no_ceiling" "(h 7340033!!).2")
    ("M17_rehash_cap_m23_ovf" "((h 7010720 23!!!).1!).2.1")
    ("M18_group_base_shift5" "(h 5!! 1!!).2.2.1")
    ("M19_kv_off_plus1" "(h 4!! 0!).1")
    ("M20_i64_from_u32s_shift31" "h 8589728406")
    ("M21_empty_tag_129" "h.1")
    ("M22_ctrl_empty_200" "h.1")
    ("M23_deleted_tag_255" "h.2.1")
    ("M24_ctrl_deleted_255" "h.2.1")
    ("M25_ctrl_off_hdr32" "(h 4!! 0!!).2.2.2.2.2.1")
    ("M26_val_off_4" "(h 4!! 0!).2.2.2.2.1")
    ("M27_ctrl_msb_thresh_129" "((h (fun _ => 128) 0 (fun _ _ =>!)).2.1 0!).2")
    ("M28_native_val_off_12" "h 0 0 0")))
