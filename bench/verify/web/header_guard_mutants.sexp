;; Production faults for bench/verify/web/WebHeaderGuardProofs.lean, planted in lib/web/types.aln.
;; (KIND id anchor replacement mode ((theorem refutation) ...)); see check-app-bind-extraction.aln for the kinds.
;; A control reuses the refutation of a fault, which must fail in its last `decide` step.
(fault "accept-cr"
  "(or (fx= b 9) (and (fx>= b 32) (fx<= b 126)) (fx>= b 128)))"
  "(or (fx= b 9) (fx= b 13) (and (fx>= b 32) (fx<= b 126)) (fx>= b 128)))"
  "bare"
  (("header_value_rejects_cr" "exact nomatch (show aTrue = AVal.nil from claim #[97, 13] (by decide) 3 1 rfl)")))
(fault "accept-lf"
  "(or (fx= b 9) (and (fx>= b 32) (fx<= b 126)) (fx>= b 128)))"
  "(or (fx= b 9) (fx= b 10) (and (fx>= b 32) (fx<= b 126)) (fx>= b 128)))"
  "bare"
  (("header_value_rejects_lf" "exact nomatch (show aTrue = AVal.nil from claim #[97, 10] (by decide) 3 1 rfl)")))
(fault "accept-nul"
  "(or (fx= b 9) (and (fx>= b 32) (fx<= b 126)) (fx>= b 128)))"
  "(or (fx= b 9) (fx= b 0) (and (fx>= b 32) (fx<= b 126)) (fx>= b 128)))"
  "bare"
  (("header_value_rejects_nul" "exact nomatch (show aTrue = AVal.nil from claim #[97, 0] (by decide) 3 1 rfl)")))
(fault "accept-del"
  "(or (fx= b 9) (and (fx>= b 32) (fx<= b 126)) (fx>= b 128)))"
  "(or (fx= b 9) (and (fx>= b 32) (fx<= b 127)) (fx>= b 128)))"
  "bare"
  (("header_value_rejects_del" "exact nomatch (show aTrue = AVal.nil from claim #[97, 127] (by decide) 3 1 rfl)")
   ("header_byte_admission_exact" "exact absurd (congrArg aTruth (claim 127)) (by decide)")))
(fault "drop-htab"
  "(or (fx= b 9) (and (fx>= b 32) (fx<= b 126)) (fx>= b 128)))"
  "(or (and (fx>= b 32) (fx<= b 126)) (fx>= b 128)))"
  "bare"
  (("header_byte_admission_exact" "exact absurd (congrArg aTruth (claim 9)) (by decide)")
   ("header_value_accept_exact" "exact nomatch (show AVal.nil = aTrue from claim #[9] (by decide) 2 (by decide))")))
(fault "skip-first-byte"
  "(header-val-loop val 0 (len val))"
  "(header-val-loop val 1 (len val))"
  "bare"
  (("header_value_rejects_cr" "exact nomatch (show aTrue = AVal.nil from claim #[13] (by decide) 2 0 rfl)")
   ("header_value_rejects_lf" "exact nomatch (show aTrue = AVal.nil from claim #[10] (by decide) 2 0 rfl)")
   ("header_value_rejects_nul" "exact nomatch (show aTrue = AVal.nil from claim #[0] (by decide) 2 0 rfl)")
   ("header_value_rejects_del" "exact nomatch (show aTrue = AVal.nil from claim #[127] (by decide) 2 0 rfl)")
   ("header_value_accept_exact" "exact nomatch (show aTrue = AVal.nil from claim #[13] (by decide) 2 (by decide))")))
(fault "skip-every-other-byte"
  "(t (header-val-loop s (fx+ i 1) n))))"
  "(t (header-val-loop s (fx+ i 2) n))))"
  "bare"
  (("header_value_rejects_cr" "exact nomatch (show aTrue = AVal.nil from claim #[97, 13] (by decide) 3 1 rfl)")
   ("header_value_rejects_lf" "exact nomatch (show aTrue = AVal.nil from claim #[97, 10] (by decide) 3 1 rfl)")))
(fault "bound-8193"
  "(fx<= (len val) 8192)"
  "(fx<= (len val) 8193)"
  "support"
  (("header_value_length_bound" "have g := claim (Array.replicate 8193 97) (by simp) 8194 (by simp)\n  unfold web_types_valid_header_val_p at g\n  rw [aLen_aOfStr] at g\n  simp only [aOfStr_guard, aGuardTy, ite_true, Array.size_replicate] at g\n  have k := loop_spec (Array.replicate 8193 97) (by simp) 8194 0 (Nat.zero_le _)\n  rw [Array.size_replicate, List.drop_zero, Array.toList_replicate, List.all_replicate] at k\n  have hb : byteOk 97 = true := by decide\n  rw [hb] at k\n  have hle : aTruth (aFxLe (aOfInt (Int.ofNat 8193)) (AVal.int 8193)) = true := by decide\n  simp only [hle, ite_true] at g\n  exact absurd (congrArg aTruth (k.symm.trans g)) (by decide)")))
(fault "bound-8191"
  "(fx<= (len val) 8192)"
  "(fx<= (len val) 8191)"
  "support"
  (("header_value_accept_exact" "have g := claim (Array.replicate 8192 97) (by simp) 8193 (by simp)\n  unfold web_types_valid_header_val_p at g\n  rw [aLen_aOfStr] at g\n  simp only [aOfStr_guard, aGuardTy, ite_true, Array.size_replicate, Array.toList_replicate, List.all_replicate] at g\n  have hle : aTruth (aFxLe (aOfInt (Int.ofNat 8192)) (AVal.int 8191)) = false := by decide\n  rw [hle] at g\n  exact nomatch (show AVal.nil = aTrue from g)")))
(control "same-rule-reordered"
  "(or (fx= b 9) (and (fx>= b 32) (fx<= b 126)) (fx>= b 128)))"
  "(or (fx>= b 128) (fx= b 9) (and (fx>= b 32) (fx<= b 126))))"
  "bare"
  (("header_byte_admission_exact" "exact absurd (congrArg aTruth (claim 127)) (by decide)"))
  (("web_types_header_val_byte_ok_p"
    "funext b\n  cases b with\n  | int n =>\n    by_cases g : -1152921504606846976 <= n /\\ n <= 1152921504606846975\n    case neg => simp only [WebHeaderGuardProofs.web_types_header_val_byte_ok_p, GateEdited.web_types_header_val_byte_ok_p, aIn61, g, decide_false, aGuard, Bool.false_eq_true, reduceIte]\n    case pos =>\n      have f : aIsFix n = true := by simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega\n      have k : aIsFix 9 = true /\\ aIsFix 32 = true /\\ aIsFix 126 = true /\\ aIsFix 128 = true := by decide\n      simp only [WebHeaderGuardProofs.web_types_header_val_byte_ok_p, GateEdited.web_types_header_val_byte_ok_p, aIn61, g, decide_true, aGuard, aFxEq, aFxGe, aFxLe, f, k, Bool.and_self, reduceIte]\n      cases decide (n = 9) <;> cases decide (n >= 32) <;> cases decide (n <= 126) <;> cases decide (n >= 128) <;> rfl\n  | _ => rfl")))
