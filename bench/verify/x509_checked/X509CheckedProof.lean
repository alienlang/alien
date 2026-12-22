-- @alien-proof: extracted
/-
  X509CheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/x509_checked.aln` (RFC 5280 X.509 v3 DER Certificate Structural,
  Critical-Extension & Anti-CVE Validator + Canonical Checked DER Encoders), extracted
  mechanically into `X509CheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import X509CheckedExtracted

namespace X509CheckedProof
open AlienPrelude X509CheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Shared Buffer, Meta & Span Lemmas -/

private theorem i64Len_set (xs : List Int) (i v : Int) :
    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by
  unfold aI64VecLenTyped aI64VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem i64Len_make (n v : Int) (hn : 0 ≤ n) :
    aI64VecLenTyped (aI64VecMakeTyped n v) = n := by
  unfold aI64VecLenTyped aI64VecMakeTyped
  simp only [show ¬ (n < 0) by omega, ↓reduceIte, List.length_replicate, Int.ofNat_eq_natCast]; omega

private theorem i64Ref_make (n v i : Int) (hn : 0 ≤ n) (hi0 : 0 ≤ i) (hi1 : i < n) :
    aI64VecRefTyped (aI64VecMakeTyped n v) i = v := by
  unfold aI64VecRefTyped aI64VecMakeTyped
  have hlt : i.toNat < n.toNat := by omega
  simp only [show ¬ (n < 0) by omega, show ¬ (i < 0) by omega, ↓reduceIte,
             List.getElem?_replicate, hlt, ↓reduceIte, Option.getD_some]

private theorem i64Ref_set_same (xs : List Int) (i v : Int) (hi0 : 0 ≤ i)
    (hi1 : i < aI64VecLenTyped xs) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) i = v := by
  rw [show aI64VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aI64VecRefTyped aI64VecSetTyped; have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]

private theorem i64Ref_set_ne (xs : List Int) (i j v : Int) (hi0 : 0 ≤ i) (hj0 : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) j = aI64VecRefTyped xs j := by
  unfold aI64VecRefTyped aI64VecSetTyped
  simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
             List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]

private theorem put_i64_len (m : List Int) (i v : Int) :
    aI64VecLenTyped (x509_checked_put_i64_typed m i v) = aI64VecLenTyped m := by
  unfold x509_checked_put_i64_typed; split
  · exact i64Len_set m i v
  · rfl

private theorem put_i64_eq (m : List Int) (i v : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped m) :
    x509_checked_put_i64_typed m i v = aI64VecSetTyped m i v := by
  unfold x509_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped m))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem put_i64_ref_same (m : List Int) (i v : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped m) :
    aI64VecRefTyped (x509_checked_put_i64_typed m i v) i = v := by
  rw [put_i64_eq m i v h0 h1]; exact i64Ref_set_same m i v h0 h1

private theorem put_i64_ref_ne (m : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (x509_checked_put_i64_typed m i v) j = aI64VecRefTyped m j := by
  unfold x509_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne m i j v (by omega) hj hne
  · rfl

private theorem meta_write_lo_len (m : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 : Int) :
    aI64VecLenTyped (x509_checked_meta_write_lo_typed m s0 s1 s2 s3 s4 s5 s6 s7) =
      aI64VecLenTyped m := by
  unfold x509_checked_meta_write_lo_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_write_hi_len (m : List Int) (s8 s9 s10 s11 s12 s13 s14 s15 : Int) :
    aI64VecLenTyped (x509_checked_meta_write_hi_typed m s8 s9 s10 s11 s12 s13 s14 s15) =
      aI64VecLenTyped m := by
  unfold x509_checked_meta_write_hi_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_fail_len (m : List Int) (err : Int) :
    aI64VecLenTyped (x509_checked_meta_fail_typed m err) = aI64VecLenTyped m := by
  unfold x509_checked_meta_fail_typed
  rw [meta_write_hi_len, meta_write_lo_len]

private theorem list_eq_of_len16_ref (xs ys : List Int)
    (hx : xs.length = 16) (hy : ys.length = 16)
    (href : ∀ i : Int, 0 ≤ i → i < 16 → aI64VecRefTyped xs i = aI64VecRefTyped ys i) :
    xs = ys := by
  refine List.ext_getElem (by omega) (fun n hn1 hn2 => ?_)
  have h := href (↑n) (by omega) (by omega)
  unfold aI64VecRefTyped at h
  simp only [show ¬ ((↑n : Int) < 0) by omega, ↓reduceIte, Int.toNat_natCast,
             List.getElem?_eq_getElem hn1, List.getElem?_eq_getElem hn2, Option.getD_some] at h
  exact h

private theorem meta_write_hi_lo_ref (m : List Int) (hm : 16 ≤ aI64VecLenTyped m)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 s12 s13 s14 s15 : Int) (i : Int) (hi0 : 0 ≤ i) (hi1 : i < 16) :
    aI64VecRefTyped
      (x509_checked_meta_write_hi_typed
        (x509_checked_meta_write_lo_typed m s0 s1 s2 s3 s4 s5 s6 s7)
        s8 s9 s10 s11 s12 s13 s14 s15) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else if i = 9 then s9 else if i = 10 then s10 else if i = 11 then s11
    else if i = 12 then s12 else if i = 13 then s13 else if i = 14 then s14 else s15 := by
  have hlo : aI64VecLenTyped (x509_checked_meta_write_lo_typed m s0 s1 s2 s3 s4 s5 s6 s7) = aI64VecLenTyped m :=
    meta_write_lo_len _ _ _ _ _ _ _ _ _
  unfold x509_checked_meta_write_hi_typed
  rw [hlo]; simp only [show ¬ (aI64VecLenTyped m < 16) by omega, ↓reduceDIte]
  have hcases : i = 15 ∨ i = 14 ∨ i = 13 ∨ i = 12 ∨ i = 11 ∨ i = 10 ∨ i = 9 ∨ i = 8 ∨
                i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    try (repeat rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    try (rw [put_i64_ref_same _ _ _ (by omega) (by repeat (first | rw [put_i64_len] | omega))]; rfl)
    try (unfold x509_checked_meta_write_lo_typed;
         simp only [show ¬ (aI64VecLenTyped m < 16) by omega, ↓reduceDIte];
         try (repeat rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)]);
         rw [put_i64_ref_same _ _ _ (by omega) (by repeat (first | rw [put_i64_len] | omega))]; rfl)

private theorem meta_write_indep16 (m1 m2 : List Int) (h1 : m1.length = 16) (h2 : m2.length = 16)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 s12 s13 s14 s15 : Int) :
    x509_checked_meta_write_hi_typed (x509_checked_meta_write_lo_typed m1 s0 s1 s2 s3 s4 s5 s6 s7)
      s8 s9 s10 s11 s12 s13 s14 s15 =
    x509_checked_meta_write_hi_typed (x509_checked_meta_write_lo_typed m2 s0 s1 s2 s3 s4 s5 s6 s7)
      s8 s9 s10 s11 s12 s13 s14 s15 ∧
    (x509_checked_meta_write_hi_typed (x509_checked_meta_write_lo_typed m1 s0 s1 s2 s3 s4 s5 s6 s7)
      s8 s9 s10 s11 s12 s13 s14 s15).length = 16 := by
  have hl1 : aI64VecLenTyped m1 = 16 := by unfold aI64VecLenTyped; rw [Int.ofNat_eq_natCast]; omega
  have hl2 : aI64VecLenTyped m2 = 16 := by unfold aI64VecLenTyped; rw [Int.ofNat_eq_natCast]; omega
  have hlen1 : (x509_checked_meta_write_hi_typed (x509_checked_meta_write_lo_typed m1 s0 s1 s2 s3 s4 s5 s6 s7)
      s8 s9 s10 s11 s12 s13 s14 s15).length = 16 := by
    have := meta_write_hi_len (x509_checked_meta_write_lo_typed m1 s0 s1 s2 s3 s4 s5 s6 s7) s8 s9 s10 s11 s12 s13 s14 s15
    rw [meta_write_lo_len] at this; unfold aI64VecLenTyped at this; rw [Int.ofNat_eq_natCast, Int.ofNat_eq_natCast] at this; omega
  have hlen2 : (x509_checked_meta_write_hi_typed (x509_checked_meta_write_lo_typed m2 s0 s1 s2 s3 s4 s5 s6 s7)
      s8 s9 s10 s11 s12 s13 s14 s15).length = 16 := by
    have := meta_write_hi_len (x509_checked_meta_write_lo_typed m2 s0 s1 s2 s3 s4 s5 s6 s7) s8 s9 s10 s11 s12 s13 s14 s15
    rw [meta_write_lo_len] at this; unfold aI64VecLenTyped at this; rw [Int.ofNat_eq_natCast, Int.ofNat_eq_natCast] at this; omega
  refine ⟨list_eq_of_len16_ref _ _ hlen1 hlen2 (fun i hi0 hi1 => ?_), hlen1⟩
  rw [meta_write_hi_lo_ref m1 (by omega) s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 s12 s13 s14 s15 i hi0 hi1,
      meta_write_hi_lo_ref m2 (by omega) s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 s12 s13 s14 s15 i hi0 hi1]

private theorem meta_fail_indep16 (m1 m2 : List Int) (h1 : m1.length = 16) (h2 : m2.length = 16) (err : Int) :
    x509_checked_meta_fail_typed m1 err = x509_checked_meta_fail_typed m2 err ∧
    (x509_checked_meta_fail_typed m1 err).length = 16 :=
  meta_write_indep16 m1 m2 h1 h2 err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)

private theorem meta_fail_rc (m : List Int) (hm : 16 ≤ aI64VecLenTyped m) (err : Int) :
    x509_checked_x509_meta_rc_typed (x509_checked_meta_fail_typed m err) = err := by
  unfold x509_checked_x509_meta_rc_typed x509_checked_get_i64_typed
  rw [meta_fail_len]
  simp only [show ¬ (aI64VecLenTyped m < 16) by omega,
             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped m))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  unfold x509_checked_meta_fail_typed
  exact meta_write_hi_lo_ref m hm err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) 0 (by omega) (by omega)

/-! ## Section 1b: Structural-Recursion Kernel Evaluators (Extracted Loops) -/

private def eval_der_oid_loop (buf : List Int) (pos end_ arc : Int) : Nat → Bool
  | 0 => if pos = end_ then decide (arc = 0) else false
  | k + 1 =>
    if pos = end_ then decide (arc = 0)
    else
      let b := x509_checked_get_u8_typed buf pos
      if (decide (arc = 0) && decide (b = 128)) then false
      else if b < 128 then eval_der_oid_loop buf (pos + 1) end_ 0 k
      else if arc ≥ 8 then false
      else if pos + 1 ≥ end_ then false
      else eval_der_oid_loop buf (pos + 1) end_ (arc + 1) k

private theorem eval_der_oid_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (pos end_ arc : Int),
      x509_checked_der_oid_loop_typed buf pos end_ arc (↑k) (by omega) =
        eval_der_oid_loop buf pos end_ arc k := by
  induction k with
  | zero =>
    intro buf pos end_ arc; unfold x509_checked_der_oid_loop_typed eval_der_oid_loop
    by_cases h : pos = end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro buf pos end_ arc; conv => lhs; unfold x509_checked_der_oid_loop_typed
    unfold eval_der_oid_loop
    by_cases h1 : pos = end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      split
      · rename_i h; try simp only [h, ↓reduceIte]
      · rename_i h; try simp only [h, ↓reduceIte]
        split
        · rename_i h2; (try simp only [h2, ↓reduceIte]); exact ih _ _ _ _
        · rename_i h2; try simp only [h2, ↓reduceIte]
          split
          · rename_i h3; try simp only [h3, ↓reduceIte]
          · rename_i h3; try simp only [h3, ↓reduceIte]
            split
            · rename_i h4; try simp only [h4, ↓reduceIte]
            · rename_i h4; (try simp only [h4, ↓reduceIte]); exact ih _ _ _ _

private theorem eval_der_oid_loop_eq (buf : List Int) (pos end_ arc rem : Int) (h : rem ≥ 0) :
    x509_checked_der_oid_loop_typed buf pos end_ arc rem h =
      eval_der_oid_loop buf pos end_ arc rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_der_oid_loop_eq_nat k buf pos end_ arc

private def eval_der_oid_valid (buf : List Int) (pos end_ : Int) : Bool :=
  if pos < 0 then false
  else if pos ≥ end_ then false
  else if end_ > aU8VecLenTyped buf then false
  else eval_der_oid_loop buf pos end_ 0 (end_ - pos).toNat

private theorem eval_der_oid_valid_eq (buf : List Int) (pos end_ : Int) :
    x509_checked_der_oid_valid_p_typed buf pos end_ = eval_der_oid_valid buf pos end_ := by
  unfold x509_checked_der_oid_valid_p_typed eval_der_oid_valid
  simp only [eval_der_oid_loop_eq, dite_eq_ite]

private def eval_utf8_no_nul_loop (buf : List Int) (i end_ : Int) : Nat → Bool
  | 0 => decide (i ≥ end_)
  | k + 1 =>
    if i ≥ end_ then true
    else
      let step := x509_checked_utf8_step_len_typed buf i end_
      if step ≤ 0 then false
      else eval_utf8_no_nul_loop buf (i + step) end_ k

private theorem eval_utf8_no_nul_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ : Int),
      x509_checked_utf8_no_nul_loop_typed buf i end_ (↑k) (by omega) =
        eval_utf8_no_nul_loop buf i end_ k := by
  induction k with
  | zero =>
    intro buf i end_; unfold x509_checked_utf8_no_nul_loop_typed eval_utf8_no_nul_loop
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, decide_true, decide_false]
  | succ m ih =>
    intro buf i end_; conv => lhs; unfold x509_checked_utf8_no_nul_loop_typed
    unfold eval_utf8_no_nul_loop
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      split
      · rename_i h; try simp only [h, ↓reduceIte]
      · rename_i h; (try simp only [h, ↓reduceIte]); exact ih _ _ _

private theorem eval_utf8_no_nul_loop_eq (buf : List Int) (i end_ rem : Int) (h : rem ≥ 0) :
    x509_checked_utf8_no_nul_loop_typed buf i end_ rem h =
      eval_utf8_no_nul_loop buf i end_ rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_utf8_no_nul_loop_eq_nat k buf i end_

private def eval_wide_scalars_ok_loop (buf : List Int) (i end_ stride : Int) : Nat → Bool
  | 0 => decide (i ≥ end_)
  | k + 1 =>
    if i ≥ end_ then true
    else if !x509_checked_wide_scalar_ok_p_typed buf i stride then false
    else eval_wide_scalars_ok_loop buf (i + stride) end_ stride k

private theorem eval_wide_scalars_ok_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ stride : Int),
      x509_checked_wide_scalars_ok_loop_typed buf i end_ stride (↑k) (by omega) =
        eval_wide_scalars_ok_loop buf i end_ stride k := by
  induction k with
  | zero =>
    intro buf i end_ stride; unfold x509_checked_wide_scalars_ok_loop_typed eval_wide_scalars_ok_loop
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, decide_true, decide_false]
  | succ m ih =>
    intro buf i end_ stride; conv => lhs; unfold x509_checked_wide_scalars_ok_loop_typed
    unfold eval_wide_scalars_ok_loop
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      split
      · rename_i h; try simp only [h, ↓reduceIte]
      · rename_i h; (try simp only [h, ↓reduceIte]); exact ih _ _ _ _

private theorem eval_wide_scalars_ok_loop_eq (buf : List Int) (i end_ stride rem : Int) (h : rem ≥ 0) :
    x509_checked_wide_scalars_ok_loop_typed buf i end_ stride rem h =
      eval_wide_scalars_ok_loop buf i end_ stride rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_wide_scalars_ok_loop_eq_nat k buf i end_ stride

private def eval_t61_seq_ok_loop (buf : List Int) (i end_ : Int) : Nat → Bool
  | 0 => decide (i ≥ end_)
  | k + 1 =>
    if i ≥ end_ then true
    else
      let b := x509_checked_get_u8_typed buf i
      if !x509_checked_t61_byte_ok_p_typed b then false
      else if x509_checked_t61_diacritic_p_typed b then
        if i + 1 ≥ end_ then false
        else
          let nb := x509_checked_get_u8_typed buf (i + 1)
          if ((decide (nb = 32) || (decide (nb ≥ 65) && decide (nb ≤ 90))) ||
              (decide (nb ≥ 97) && decide (nb ≤ 122))) then
            eval_t61_seq_ok_loop buf (i + 2) end_ k
          else false
      else eval_t61_seq_ok_loop buf (i + 1) end_ k

private theorem eval_t61_seq_ok_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ : Int),
      x509_checked_t61_seq_ok_loop_typed buf i end_ (↑k) (by omega) =
        eval_t61_seq_ok_loop buf i end_ k := by
  induction k with
  | zero =>
    intro buf i end_; unfold x509_checked_t61_seq_ok_loop_typed eval_t61_seq_ok_loop
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, decide_true, decide_false]
  | succ m ih =>
    intro buf i end_; conv => lhs; unfold x509_checked_t61_seq_ok_loop_typed
    unfold eval_t61_seq_ok_loop
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases h2 : (!x509_checked_t61_byte_ok_p_typed (x509_checked_get_u8_typed buf i)) = true
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
      · simp only [h2, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
        by_cases h3 : x509_checked_t61_diacritic_p_typed (x509_checked_get_u8_typed buf i) = true
        · simp only [h3, ↓reduceDIte, ↓reduceIte]
          by_cases h4 : i + 1 ≥ end_
          · simp only [h4, ↓reduceDIte, ↓reduceIte]
          · simp only [h4, ↓reduceDIte, ↓reduceIte]
            split
            · rename_i h5; (try simp only [h5, ↓reduceIte]); exact ih _ _ _
            · rename_i h5; (try simp only [h5, ↓reduceIte])
        · simp only [h3, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]; exact ih _ _ _

private theorem eval_t61_seq_ok_loop_eq (buf : List Int) (i end_ rem : Int) (h : rem ≥ 0) :
    x509_checked_t61_seq_ok_loop_typed buf i end_ rem h =
      eval_t61_seq_ok_loop buf i end_ rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_t61_seq_ok_loop_eq_nat k buf i end_

private def eval_str_bytes_ok_loop (buf : List Int) (tag i end_ : Int) : Nat → Bool
  | 0 => decide (i ≥ end_)
  | k + 1 =>
    if i ≥ end_ then true
    else if x509_checked_str_byte_ok_p_typed tag (x509_checked_get_u8_typed buf i) then
      eval_str_bytes_ok_loop buf tag (i + 1) end_ k
    else false

private theorem eval_str_bytes_ok_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (tag i end_ : Int),
      x509_checked_str_bytes_ok_loop_typed buf tag i end_ (↑k) (by omega) =
        eval_str_bytes_ok_loop buf tag i end_ k := by
  induction k with
  | zero =>
    intro buf tag i end_; unfold x509_checked_str_bytes_ok_loop_typed eval_str_bytes_ok_loop
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, decide_true, decide_false]
  | succ m ih =>
    intro buf tag i end_; conv => lhs; unfold x509_checked_str_bytes_ok_loop_typed
    unfold eval_str_bytes_ok_loop
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      split
      · rename_i h; (try simp only [h, ↓reduceIte]); exact ih _ _ _ _
      · rename_i h; try simp only [h, ↓reduceIte]

private theorem eval_str_bytes_ok_loop_eq (buf : List Int) (tag i end_ rem : Int) (h : rem ≥ 0) :
    x509_checked_str_bytes_ok_loop_typed buf tag i end_ rem h =
      eval_str_bytes_ok_loop buf tag i end_ rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_str_bytes_ok_loop_eq_nat k buf tag i end_

private def eval_der_prim_val_ok (buf : List Int) (tag vp vl : Int) : Bool :=
  let ve := vp + vl
  if vl < 0 then false
  else if tag = 1 then
    if vl = 1 then
      let b := x509_checked_get_u8_typed buf vp
      (decide (b = 0) || decide (b = 255))
    else false
  else if (decide (tag = 2) || decide (tag = 10)) then
    x509_checked_der_int_valid_p_typed buf vp vl
  else if tag = 3 then x509_checked_der_bitstring_valid_p_typed buf vp ve
  else if tag = 5 then decide (vl = 0)
  else if x509_checked_der_oid_tag_p_typed tag then eval_der_oid_valid buf vp ve
  else if tag = 12 then eval_utf8_no_nul_loop buf vp ve vl.toNat
  else if tag = 20 then eval_t61_seq_ok_loop buf vp ve vl.toNat
  else if x509_checked_der_str_tag_p_typed tag then
    eval_str_bytes_ok_loop buf tag vp ve vl.toNat
  else if tag = 23 then decide (x509_checked_x509_parse_time_utc_typed buf vp vl ≥ 0)
  else if tag = 24 then x509_checked_der_gentime_valid_p_typed buf vp vl
  else if tag = 30 then
    if Int.fmod vl 2 = 0 then
      eval_wide_scalars_ok_loop buf vp ve 2 (Int.fdiv vl 2).toNat
    else false
  else if tag = 28 then
    if Int.fmod vl 4 = 0 then
      eval_wide_scalars_ok_loop buf vp ve 4 (Int.fdiv vl 4).toNat
    else false
  else true

private theorem eval_der_prim_val_ok_eq (buf : List Int) (tag vp vl : Int) :
    x509_checked_der_prim_val_ok_p_typed buf tag vp vl = eval_der_prim_val_ok buf tag vp vl := by
  unfold x509_checked_der_prim_val_ok_p_typed eval_der_prim_val_ok
  simp only [eval_der_oid_valid_eq, eval_utf8_no_nul_loop_eq, eval_t61_seq_ok_loop_eq,
             eval_str_bytes_ok_loop_eq, eval_wide_scalars_ok_loop_eq, dite_eq_ite]

private def eval_name_val_ok (buf : List Int) (tag vp vl : Int) : Bool :=
  eval_der_prim_val_ok buf tag vp vl

private theorem eval_name_val_ok_eq (buf : List Int) (tag vp vl : Int) :
    x509_checked_name_val_ok_p_typed buf tag vp vl = eval_name_val_ok buf tag vp vl := by
  unfold x509_checked_name_val_ok_p_typed eval_name_val_ok
  exact eval_der_prim_val_ok_eq buf tag vp vl

private def eval_der_canon_tlvs_loop (buf : List Int) (p cur d e1 e2 e3 e4 err : Int) : Nat → Int
  | 0 => if p = cur then (if d = 0 then 0 else err) else err
  | k + 1 =>
    if p = cur then
      if d = 0 then 0
      else eval_der_canon_tlvs_loop buf p e1 (d - 1) e2 e3 e4 0 err k
    else
      let tag := x509_checked_get_u8_typed buf p
      if !x509_checked_der_tag_valid_p_typed tag then err
      else
        let vp := x509_checked_x509_der_read_len_typed buf (p + 1) cur
        if vp < 0 then vp
        else
          let vl := x509_checked_der_len_val_typed buf (p + 1)
          let nxt := vp + vl
          if x509_checked_der_constructed_tag_p_typed tag then
            if d ≥ 4 then err
            else if vl > 0 then eval_der_canon_tlvs_loop buf vp nxt (d + 1) cur e1 e2 e3 err k
            else eval_der_canon_tlvs_loop buf nxt cur d e1 e2 e3 e4 err k
          else if !eval_der_prim_val_ok buf tag vp vl then err
          else eval_der_canon_tlvs_loop buf nxt cur d e1 e2 e3 e4 err k

private theorem eval_der_canon_tlvs_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (p cur d e1 e2 e3 e4 err : Int),
      x509_checked_der_canon_tlvs_loop_typed buf p cur d e1 e2 e3 e4 err (↑k) (by omega) =
        eval_der_canon_tlvs_loop buf p cur d e1 e2 e3 e4 err k := by
  induction k with
  | zero =>
    intro buf p cur d e1 e2 e3 e4 err
    unfold x509_checked_der_canon_tlvs_loop_typed eval_der_canon_tlvs_loop
    by_cases h1 : p = cur
    · by_cases h2 : d = 0 <;>
        simp only [h1, h2, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro buf p cur d e1 e2 e3 e4 err
    conv => lhs; unfold x509_checked_der_canon_tlvs_loop_typed
    unfold eval_der_canon_tlvs_loop
    by_cases h1 : p = cur
    · by_cases h2 : d = 0
      · simp only [h1, h2, ↓reduceDIte, ↓reduceIte]
      · simp only [h1, h2, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                   show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
        exact ih _ _ _ _ _ _ _ _ _
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega, eval_der_prim_val_ok_eq]
      split
      · rename_i h; try simp only [h, ↓reduceIte]
      · rename_i h; try simp only [h, ↓reduceIte]
        split
        · rename_i h2; try simp only [h2, ↓reduceIte]
        · rename_i h2; try simp only [h2, ↓reduceIte]
          split
          · rename_i h3; try simp only [h3, ↓reduceIte]
            split
            · rename_i h4; try simp only [h4, ↓reduceIte]
            · rename_i h4; try simp only [h4, ↓reduceIte]
              split
              · rename_i h5; (try simp only [h5, ↓reduceIte]); exact ih _ _ _ _ _ _ _ _ _
              · rename_i h5; (try simp only [h5, ↓reduceIte]); exact ih _ _ _ _ _ _ _ _ _
          · rename_i h3; try simp only [h3, ↓reduceIte]
            split
            · rename_i h4; try simp only [h4, ↓reduceIte]
            · rename_i h4; (try simp only [h4, ↓reduceIte]); exact ih _ _ _ _ _ _ _ _ _

private theorem eval_der_canon_tlvs_loop_eq (buf : List Int) (p cur d e1 e2 e3 e4 err rem : Int) (h : rem ≥ 0) :
    x509_checked_der_canon_tlvs_loop_typed buf p cur d e1 e2 e3 e4 err rem h =
      eval_der_canon_tlvs_loop buf p cur d e1 e2 e3 e4 err rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_der_canon_tlvs_loop_eq_nat k buf p cur d e1 e2 e3 e4 err

private def eval_der_validate_seq_tlvs (buf : List Int) (pos end_ err : Int) : Int :=
  if pos < 0 then err
  else if pos ≥ end_ then err
  else if end_ > aU8VecLenTyped buf then err
  else eval_der_canon_tlvs_loop buf pos end_ 0 0 0 0 0 err (end_ - pos).toNat

private theorem eval_der_validate_seq_tlvs_eq (buf : List Int) (pos end_ err : Int) :
    x509_checked_x509_der_validate_seq_tlvs_typed buf pos end_ err =
      eval_der_validate_seq_tlvs buf pos end_ err := by
  unfold x509_checked_x509_der_validate_seq_tlvs_typed eval_der_validate_seq_tlvs
  simp only [eval_der_canon_tlvs_loop_eq, dite_eq_ite]

private def eval_slice_eq_loop (buf : List Int) (a b : Int) : Nat → Bool
  | 0 => true
  | k + 1 =>
    if !(decide (x509_checked_get_u8_typed buf a = x509_checked_get_u8_typed buf b)) then false
    else eval_slice_eq_loop buf (a + 1) (b + 1) k

private theorem eval_slice_eq_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (a b : Int),
      x509_checked_slice_eq_loop_typed buf a b (↑k) (by omega) = eval_slice_eq_loop buf a b k := by
  induction k with
  | zero =>
    intro buf a b; unfold x509_checked_slice_eq_loop_typed eval_slice_eq_loop
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
  | succ m ih =>
    intro buf a b; conv => lhs; unfold x509_checked_slice_eq_loop_typed
    unfold eval_slice_eq_loop
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    by_cases h : x509_checked_get_u8_typed buf a = x509_checked_get_u8_typed buf b
    · simp only [h, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]; exact ih _ _ _
    · simp only [h, decide_false, Bool.not_false, ↓reduceDIte, ↓reduceIte]

private theorem eval_slice_eq_loop_eq (buf : List Int) (a b rem : Int) (h : rem ≥ 0) :
    x509_checked_slice_eq_loop_typed buf a b rem h = eval_slice_eq_loop buf a b rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_slice_eq_loop_eq_nat k buf a b

private def eval_slice_eq (buf : List Int) (a ae b be : Int) : Bool :=
  let n := aU8VecLenTyped buf
  if ae < a then false
  else if (((((decide (a < 0) || decide (ae > n)) || decide (b < 0)) || decide (be < b)) || decide (be > n)) || !(decide ((ae - a) = (be - b))))
  then false
  else eval_slice_eq_loop buf a b (ae - a).toNat

private theorem eval_slice_eq_eq (buf : List Int) (a ae b be : Int) :
    x509_checked_slice_eq_p_typed buf a ae b be = eval_slice_eq buf a ae b be := by
  unfold x509_checked_slice_eq_p_typed eval_slice_eq
  simp only [eval_slice_eq_loop_eq, dite_eq_ite]

private def eval_der_slice_lt_loop (buf : List Int) (a ae b be : Int) : Nat → Bool
  | 0 => if (decide (a ≥ ae) || decide (b ≥ be)) then decide (ae - a < be - b) else false
  | k + 1 =>
    if (decide (a ≥ ae) || decide (b ≥ be)) then decide (ae - a < be - b)
    else
      let ba := x509_checked_get_u8_typed buf a
      let bb := x509_checked_get_u8_typed buf b
      if ba < bb then true
      else if ba > bb then false
      else eval_der_slice_lt_loop buf (a + 1) ae (b + 1) be k

private theorem eval_der_slice_lt_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (a ae b be : Int),
      x509_checked_der_slice_lt_loop_typed buf a ae b be (↑k) (by omega) =
        eval_der_slice_lt_loop buf a ae b be k := by
  induction k with
  | zero =>
    intro buf a ae b be; unfold x509_checked_der_slice_lt_loop_typed eval_der_slice_lt_loop
    by_cases h : (decide (a ≥ ae) || decide (b ≥ be)) = true <;>
      simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro buf a ae b be; conv => lhs; unfold x509_checked_der_slice_lt_loop_typed
    unfold eval_der_slice_lt_loop
    by_cases h1 : (decide (a ≥ ae) || decide (b ≥ be)) = true
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      split
      · rename_i h; try simp only [h, ↓reduceIte]
      · rename_i h; try simp only [h, ↓reduceIte]
        split
        · rename_i h2; try simp only [h2, ↓reduceIte]
        · rename_i h2; (try simp only [h2, ↓reduceIte]); exact ih _ _ _ _ _

private theorem eval_der_slice_lt_loop_eq (buf : List Int) (a ae b be rem : Int) (h : rem ≥ 0) :
    x509_checked_der_slice_lt_loop_typed buf a ae b be rem h =
      eval_der_slice_lt_loop buf a ae b be rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_der_slice_lt_loop_eq_nat k buf a ae b be

private def eval_der_slice_lt (buf : List Int) (a ae b be : Int) : Bool :=
  let la := ae - a
  let lb := be - b
  if la < 0 then false
  else if lb < 0 then false
  else eval_der_slice_lt_loop buf a ae b be (if la < lb then la else lb).toNat

private theorem eval_der_slice_lt_eq (buf : List Int) (a ae b be : Int) :
    x509_checked_der_slice_lt_p_typed buf a ae b be = eval_der_slice_lt buf a ae b be := by
  unfold x509_checked_der_slice_lt_p_typed eval_der_slice_lt
  simp only [eval_der_slice_lt_loop_eq, dite_eq_ite]

private def eval_has_dup_oid_loop (buf : List Int) (p cur_ext oid_pos oid_end : Int) : Nat → Bool
  | 0 => false
  | k + 1 =>
    if p ≥ cur_ext then false
    else
      let evp := x509_checked_x509_der_read_len_typed buf (p + 1) cur_ext
      if evp < 0 then false
      else
        let e_next := evp + x509_checked_der_len_val_typed buf (p + 1)
        let ovp := x509_checked_x509_der_read_len_typed buf (evp + 1) e_next
        if ovp < 0 then false
        else
          let oe := ovp + x509_checked_der_len_val_typed buf (evp + 1)
          if eval_slice_eq buf ovp oe oid_pos oid_end then true
          else eval_has_dup_oid_loop buf e_next cur_ext oid_pos oid_end k

private theorem eval_has_dup_oid_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (p cur_ext oid_pos oid_end : Int),
      x509_checked_has_dup_oid_loop_typed buf p cur_ext oid_pos oid_end (↑k) (by omega) =
        eval_has_dup_oid_loop buf p cur_ext oid_pos oid_end k := by
  induction k with
  | zero =>
    intro buf p cur_ext oid_pos oid_end; unfold x509_checked_has_dup_oid_loop_typed eval_has_dup_oid_loop
    by_cases h : p ≥ cur_ext <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
  | succ m ih =>
    intro buf p cur_ext oid_pos oid_end; conv => lhs; unfold x509_checked_has_dup_oid_loop_typed
    unfold eval_has_dup_oid_loop
    by_cases h1 : p ≥ cur_ext
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      split
      · rename_i h; try simp only [h, ↓reduceIte]
      · rename_i h; try simp only [h, ↓reduceIte]
        split
        · rename_i h2; try simp only [h2, ↓reduceIte]
        · rename_i h2; try simp only [h2, ↓reduceIte]
          rw [eval_slice_eq_eq]; split
          · rename_i h3; try simp only [h3, ↓reduceIte]
          · rename_i h3; (try simp only [h3, ↓reduceIte]); exact ih _ _ _ _ _

private theorem eval_has_dup_oid_loop_eq (buf : List Int) (p cur_ext oid_pos oid_end rem : Int) (h : rem ≥ 0) :
    x509_checked_has_dup_oid_loop_typed buf p cur_ext oid_pos oid_end rem h =
      eval_has_dup_oid_loop buf p cur_ext oid_pos oid_end rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_has_dup_oid_loop_eq_nat k buf p cur_ext oid_pos oid_end

private def eval_san_dns_ok_loop (buf : List Int) (i end_ : Int) : Nat → Bool
  | 0 => decide (i ≥ end_)
  | k + 1 =>
    if i ≥ end_ then true
    else if x509_checked_san_dns_char_p_typed (x509_checked_get_u8_typed buf i) then
      eval_san_dns_ok_loop buf (i + 1) end_ k
    else false

private theorem eval_san_dns_ok_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ : Int),
      x509_checked_san_dns_ok_loop_typed buf i end_ (↑k) (by omega) =
        eval_san_dns_ok_loop buf i end_ k := by
  induction k with
  | zero =>
    intro buf i end_; unfold x509_checked_san_dns_ok_loop_typed eval_san_dns_ok_loop
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, decide_true, decide_false]
  | succ m ih =>
    intro buf i end_; conv => lhs; unfold x509_checked_san_dns_ok_loop_typed
    unfold eval_san_dns_ok_loop
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      split
      · rename_i h; (try simp only [h, ↓reduceIte]); exact ih _ _ _
      · rename_i h; try simp only [h, ↓reduceIte]

private theorem eval_san_dns_ok_loop_eq (buf : List Int) (i end_ rem : Int) (h : rem ≥ 0) :
    x509_checked_san_dns_ok_loop_typed buf i end_ rem h = eval_san_dns_ok_loop buf i end_ rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_san_dns_ok_loop_eq_nat k buf i end_

private def eval_validate_atv (buf : List Int) (p end_ : Int) : Int :=
  let avp := x509_checked_x509_der_read_tlv_typed buf p end_ 48 (-5)
  if avp < 0 then avp
  else
    let ae := avp + x509_checked_der_len_val_typed buf (p + 1)
    let ovp := x509_checked_x509_der_read_tlv_typed buf avp ae 6 (-5)
    if ovp < 0 then ovp
    else
      let oe := ovp + x509_checked_der_len_val_typed buf (avp + 1)
      if (!eval_der_oid_valid buf ovp oe || decide (oe ≥ ae)) then -5
      else if !x509_checked_der_tag_valid_p_typed (x509_checked_get_u8_typed buf oe) then -5
      else
        let vvp := x509_checked_x509_der_read_len_typed buf (oe + 1) ae
        if vvp < 0 then vvp
        else
          let vtag := x509_checked_get_u8_typed buf oe
          let vvl := x509_checked_der_len_val_typed buf (oe + 1)
          if !(decide (vvp + vvl = ae)) then -5
          else if (x509_checked_der_constructed_tag_p_typed vtag && decide (vvl > 0)) then
            let cr := eval_der_validate_seq_tlvs buf vvp ae (-5)
            if cr < 0 then cr else ae
          else if eval_name_val_ok buf vtag vvp vvl then ae else -5

private theorem eval_validate_atv_eq (buf : List Int) (p end_ : Int) :
    x509_checked_validate_atv_typed buf p end_ = eval_validate_atv buf p end_ := by
  unfold x509_checked_validate_atv_typed eval_validate_atv
  simp only [eval_der_oid_valid_eq, eval_der_validate_seq_tlvs_eq, eval_name_val_ok_eq, dite_eq_ite]

private def eval_validate_rdn_loop (buf : List Int) (p end_ prev_s prev_e : Int) : Nat → Int
  | 0 => if p = end_ then 0 else -5
  | k + 1 =>
    if p = end_ then 0
    else
      let ne := eval_validate_atv buf p end_
      if ne < 0 then ne
      else if (if prev_s ≥ 0 then eval_der_slice_lt buf p ne prev_s prev_e else false) then -5
      else eval_validate_rdn_loop buf ne end_ p ne k

private theorem eval_validate_rdn_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (p end_ prev_s prev_e : Int),
      x509_checked_validate_rdn_loop_typed buf p end_ prev_s prev_e (↑k) (by omega) =
        eval_validate_rdn_loop buf p end_ prev_s prev_e k := by
  induction k with
  | zero =>
    intro buf p end_ ps pe; unfold x509_checked_validate_rdn_loop_typed eval_validate_rdn_loop
    by_cases h : p = end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro buf p end_ ps pe; conv => lhs; unfold x509_checked_validate_rdn_loop_typed
    unfold eval_validate_rdn_loop
    by_cases h1 : p = end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega, eval_validate_atv_eq, eval_der_slice_lt_eq, dite_eq_ite, ih]

private theorem eval_validate_rdn_loop_eq (buf : List Int) (p end_ prev_s prev_e rem : Int) (h : rem ≥ 0) :
    x509_checked_validate_rdn_loop_typed buf p end_ prev_s prev_e rem h =
      eval_validate_rdn_loop buf p end_ prev_s prev_e rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_validate_rdn_loop_eq_nat k buf p end_ prev_s prev_e

private def eval_validate_rdn_step (buf : List Int) (p end_ : Int) : Int :=
  let rvp := x509_checked_x509_der_read_tlv_typed buf p end_ 49 (-5)
  if rvp < 0 then rvp
  else
    let re := rvp + x509_checked_der_len_val_typed buf (p + 1)
    if rvp ≥ re then -5
    else
      let rr := eval_validate_rdn_loop buf rvp re (-1) (-1) (re - rvp).toNat
      if rr < 0 then rr else re

private theorem eval_validate_rdn_step_eq (buf : List Int) (p end_ : Int) :
    x509_checked_validate_rdn_step_typed buf p end_ = eval_validate_rdn_step buf p end_ := by
  unfold x509_checked_validate_rdn_step_typed eval_validate_rdn_step
  simp only [eval_validate_rdn_loop_eq, dite_eq_ite]

private def eval_validate_name_loop (buf : List Int) (p end_ : Int) : Nat → Int
  | 0 => if p = end_ then 0 else -5
  | k + 1 =>
    if p = end_ then 0
    else
      let re := eval_validate_rdn_step buf p end_
      if re < 0 then re else eval_validate_name_loop buf re end_ k

private theorem eval_validate_name_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (p end_ : Int),
      x509_checked_validate_name_loop_typed buf p end_ (↑k) (by omega) =
        eval_validate_name_loop buf p end_ k := by
  induction k with
  | zero =>
    intro buf p end_; unfold x509_checked_validate_name_loop_typed eval_validate_name_loop
    by_cases h : p = end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro buf p end_; conv => lhs; unfold x509_checked_validate_name_loop_typed
    unfold eval_validate_name_loop
    by_cases h1 : p = end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega, eval_validate_rdn_step_eq]
      split
      · rename_i h; try simp only [h, ↓reduceIte]
      · rename_i h; (try simp only [h, ↓reduceIte]); exact ih _ _ _

private theorem eval_validate_name_loop_eq (buf : List Int) (p end_ rem : Int) (h : rem ≥ 0) :
    x509_checked_validate_name_loop_typed buf p end_ rem h = eval_validate_name_loop buf p end_ rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_validate_name_loop_eq_nat k buf p end_

private def eval_validate_name (buf : List Int) (pos end_ : Int) (allow_empty : Bool) : Int :=
  let vp := x509_checked_x509_der_read_tlv_typed buf pos end_ 48 (-5)
  if vp < 0 then vp
  else
    let ne := vp + x509_checked_der_len_val_typed buf (pos + 1)
    if vp = ne then (if allow_empty then ne else -5)
    else if ne < vp then -5
    else
      let r := eval_validate_name_loop buf vp ne (ne - vp).toNat
      if r < 0 then r else ne

private theorem eval_validate_name_eq (buf : List Int) (pos end_ : Int) (allow_empty : Bool) :
    x509_checked_validate_name_typed buf pos end_ allow_empty =
      eval_validate_name buf pos end_ allow_empty := by
  unfold x509_checked_validate_name_typed eval_validate_name
  simp only [eval_validate_name_loop_eq, dite_eq_ite]

private def eval_validate_dir_string_tlv (buf : List Int) (pos end_ : Int) : Int :=
  if (decide (pos < 0) || decide (pos ≥ end_)) then -15
  else
    let tag := x509_checked_get_u8_typed buf pos
    if !x509_checked_dir_str_tag_p_typed tag then -15
    else
      let vp := x509_checked_x509_der_read_len_typed buf (pos + 1) end_
      if vp < 0 then -15
      else
        let vl := x509_checked_der_len_val_typed buf (pos + 1)
        if (if vl > 0 then if vp + vl = end_ then eval_name_val_ok buf tag vp vl else false else false)
        then 0 else -15

private theorem eval_validate_dir_string_tlv_eq (buf : List Int) (pos end_ : Int) :
    x509_checked_validate_dir_string_tlv_typed buf pos end_ = eval_validate_dir_string_tlv buf pos end_ := by
  unfold x509_checked_validate_dir_string_tlv_typed eval_validate_dir_string_tlv
  simp only [eval_name_val_ok_eq, dite_eq_ite]

private def eval_validate_san_othername (buf : List Int) (pos end_ : Int) : Int :=
  let ovp := x509_checked_x509_der_read_tlv_typed buf pos end_ 6 (-15)
  if ovp < 0 then -15
  else
    let oe := ovp + x509_checked_der_len_val_typed buf (pos + 1)
    if !eval_der_oid_valid buf ovp oe then -15
    else if oe = end_ then -15
    else
      let evp := x509_checked_x509_der_read_tlv_typed buf oe end_ 160 (-15)
      if evp < 0 then -15
      else
        let ee := evp + x509_checked_der_len_val_typed buf (oe + 1)
        if (!(decide (ee = end_)) || decide (evp ≥ ee)) then -15
        else
          let vtag := x509_checked_get_u8_typed buf evp
          if !x509_checked_der_tag_valid_p_typed vtag then -15
          else
            let vvp := x509_checked_x509_der_read_len_typed buf (evp + 1) ee
            if vvp < 0 then -15
            else
              let vvl := x509_checked_der_len_val_typed buf (evp + 1)
              if !(decide (vvp + vvl = ee)) then -15
              else if (x509_checked_der_constructed_tag_p_typed vtag && decide (vvl > 0)) then
                if eval_der_validate_seq_tlvs buf vvp ee (-15) < 0 then -15 else 0
              else if eval_der_prim_val_ok buf vtag vvp vvl then 0 else -15

private theorem eval_validate_san_othername_eq (buf : List Int) (pos end_ : Int) :
    x509_checked_validate_san_othername_typed buf pos end_ = eval_validate_san_othername buf pos end_ := by
  unfold x509_checked_validate_san_othername_typed eval_validate_san_othername
  simp only [eval_der_oid_valid_eq, eval_der_validate_seq_tlvs_eq, eval_der_prim_val_ok_eq, dite_eq_ite]

private def eval_validate_san_ediparty (buf : List Int) (pos end_ : Int) : Int :=
  let has0 := if _h : pos < end_ then decide (x509_checked_get_u8_typed buf pos = 160) else false
  let p1 := if _h : has0 = true then
              let vp0 := x509_checked_x509_der_read_len_typed buf (pos + 1) end_
              if _h : vp0 < 0 then -15
              else
                let e0 := vp0 + x509_checked_der_len_val_typed buf (pos + 1)
                if _h : eval_validate_dir_string_tlv buf vp0 e0 < 0 then -15 else e0
            else pos
  if _h : p1 < 0 then -15
  else if _h : p1 = end_ then -15
  else
    let vp1 := x509_checked_x509_der_read_tlv_typed buf p1 end_ 161 (-15)
    if _h : vp1 < 0 then -15
    else
      let e1 := vp1 + x509_checked_der_len_val_typed buf (p1 + 1)
      if _h : !(decide (e1 = end_)) then -15 else eval_validate_dir_string_tlv buf vp1 e1

private theorem eval_validate_san_ediparty_eq (buf : List Int) (pos end_ : Int) :
    x509_checked_validate_san_ediparty_typed buf pos end_ = eval_validate_san_ediparty buf pos end_ := by
  unfold x509_checked_validate_san_ediparty_typed eval_validate_san_ediparty
  simp only [eval_validate_dir_string_tlv_eq]

private def eval_validate_san_entry (buf : List Int) (tag gvp gvl ge : Int) : Int :=
  if x509_checked_san_str_tag_p_typed tag then
    if (if gvl ≥ 0 then if x509_checked_san_dns_len_ok_p_typed gvl then eval_san_dns_ok_loop buf gvp ge gvl.toNat else false else false)
    then 0 else -15
  else if tag = 135 then
    if x509_checked_san_ip_len_ok_p_typed gvl then 0 else -15
  else if tag = 136 then
    if eval_der_oid_valid buf gvp ge then 0 else -15
  else if tag = 160 then eval_validate_san_othername buf gvp ge
  else if tag = 164 then if eval_validate_name buf gvp ge false = ge then 0 else -15
  else if tag = 165 then eval_validate_san_ediparty buf gvp ge
  else eval_der_validate_seq_tlvs buf gvp ge (-15)

private theorem eval_validate_san_entry_eq (buf : List Int) (tag gvp gvl ge : Int) :
    x509_checked_validate_san_entry_typed buf tag gvp gvl ge =
      eval_validate_san_entry buf tag gvp gvl ge := by
  unfold x509_checked_validate_san_entry_typed eval_validate_san_entry
  simp only [eval_san_dns_ok_loop_eq, eval_der_oid_valid_eq, eval_validate_san_othername_eq,
             eval_validate_name_eq, eval_validate_san_ediparty_eq, eval_der_validate_seq_tlvs_eq, dite_eq_ite]

private def eval_san_step (buf : List Int) (p end_ : Int) : Int :=
  let tag := x509_checked_get_u8_typed buf p
  if !x509_checked_san_tag_valid_p_typed tag then -15
  else
    let gvp := x509_checked_x509_der_read_len_typed buf (p + 1) end_
    if gvp < 0 then gvp
    else
      let gvl := x509_checked_der_len_val_typed buf (p + 1)
      let ge := gvp + gvl
      let sr := eval_validate_san_entry buf tag gvp gvl ge
      if sr < 0 then sr else ge

private theorem eval_san_step_eq (buf : List Int) (p end_ : Int) :
    x509_checked_san_step_typed buf p end_ = eval_san_step buf p end_ := by
  unfold x509_checked_san_step_typed eval_san_step
  simp only [eval_validate_san_entry_eq, dite_eq_ite]

private def eval_san_loop (buf : List Int) (p end_ : Int) : Nat → Int
  | 0 => if p = end_ then 0 else -15
  | k + 1 =>
    if p = end_ then 0
    else
      let ge := eval_san_step buf p end_
      if ge < 0 then ge else eval_san_loop buf ge end_ k

private theorem eval_san_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (p end_ : Int),
      x509_checked_san_loop_typed buf p end_ (↑k) (by omega) = eval_san_loop buf p end_ k := by
  induction k with
  | zero =>
    intro buf p end_; unfold x509_checked_san_loop_typed eval_san_loop
    by_cases h : p = end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro buf p end_; conv => lhs; unfold x509_checked_san_loop_typed
    unfold eval_san_loop
    by_cases h1 : p = end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega, eval_san_step_eq]
      split
      · rename_i h; try simp only [h, ↓reduceIte]
      · rename_i h; (try simp only [h, ↓reduceIte]); exact ih _ _ _

private theorem eval_san_loop_eq (buf : List Int) (p end_ rem : Int) (h : rem ≥ 0) :
    x509_checked_san_loop_typed buf p end_ rem h = eval_san_loop buf p end_ rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_san_loop_eq_nat k buf p end_

private def eval_validate_san (buf : List Int) (pos end_ : Int) : Int :=
  let vp := x509_checked_x509_der_read_tlv_typed buf pos end_ 48 (-15)
  if vp < 0 then vp
  else
    let se := vp + x509_checked_der_len_val_typed buf (pos + 1)
    if !(decide (se = end_)) then -15
    else if vp ≥ se then -15
    else eval_san_loop buf vp se (se - vp).toNat

private theorem eval_validate_san_eq (buf : List Int) (pos end_ : Int) :
    x509_checked_x509_validate_san_typed buf pos end_ = eval_validate_san buf pos end_ := by
  unfold x509_checked_x509_validate_san_typed eval_validate_san
  simp only [eval_san_loop_eq, dite_eq_ite]

private def eval_eku_step (buf : List Int) (p end_ : Int) : Int :=
  if (decide (p < 0) || decide (p ≥ end_)) then -12
  else if !decide (x509_checked_get_u8_typed buf p = 6) then -12
  else
    let ovp := x509_checked_x509_der_read_len_typed buf (p + 1) end_
    if ovp < 0 then ovp
    else
      let oe := ovp + x509_checked_der_len_val_typed buf (p + 1)
      if eval_der_oid_valid buf ovp oe then oe else -12

private theorem eval_eku_step_eq (buf : List Int) (p end_ : Int) :
    x509_checked_eku_step_typed buf p end_ = eval_eku_step buf p end_ := by
  unfold x509_checked_eku_step_typed eval_eku_step
  simp only [eval_der_oid_valid_eq, dite_eq_ite]

private def eval_eku_loop (buf : List Int) (p end_ : Int) : Nat → Int
  | 0 => if p = end_ then 0 else -12
  | k + 1 =>
    if p = end_ then 0
    else
      let oe := eval_eku_step buf p end_
      if oe < 0 then oe else eval_eku_loop buf oe end_ k

private theorem eval_eku_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (p end_ : Int),
      x509_checked_eku_loop_typed buf p end_ (↑k) (by omega) = eval_eku_loop buf p end_ k := by
  induction k with
  | zero =>
    intro buf p end_; unfold x509_checked_eku_loop_typed eval_eku_loop
    by_cases h : p = end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro buf p end_; conv => lhs; unfold x509_checked_eku_loop_typed
    unfold eval_eku_loop
    by_cases h1 : p = end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega, eval_eku_step_eq]
      split
      · rename_i h; try simp only [h, ↓reduceIte]
      · rename_i h; (try simp only [h, ↓reduceIte]); exact ih _ _ _

private theorem eval_eku_loop_eq (buf : List Int) (p end_ rem : Int) (h : rem ≥ 0) :
    x509_checked_eku_loop_typed buf p end_ rem h = eval_eku_loop buf p end_ rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_eku_loop_eq_nat k buf p end_

private def eval_validate_eku (buf : List Int) (pos end_ : Int) : Int :=
  let vp := x509_checked_x509_der_read_tlv_typed buf pos end_ 48 (-12)
  if vp < 0 then vp
  else
    let se := vp + x509_checked_der_len_val_typed buf (pos + 1)
    if !(decide (se = end_)) then -12
    else if vp ≥ se then -12
    else eval_eku_loop buf vp se (se - vp).toNat

private theorem eval_validate_eku_eq (buf : List Int) (pos end_ : Int) :
    x509_checked_x509_validate_eku_typed buf pos end_ = eval_validate_eku buf pos end_ := by
  unfold x509_checked_x509_validate_eku_typed eval_validate_eku
  simp only [eval_eku_loop_eq, dite_eq_ite]

private def eval_validate_one_ext_payload (buf : List Int) (ovp ovl vvp ve : Int)
    (crit : Bool) (ca_state ku_bits : Int) (san_crit bc_crit : Bool) : Int :=
  if _h : (if _h : crit = true then !x509_checked_x509_known_crit_oid_p_typed buf ovp ovl else false) then -14
  else if _h : x509_checked_oid_is_2_5_29_p_typed buf ovp ovl 19 then
    let bcr := x509_checked_x509_validate_basic_constraints_typed buf vvp ve
    if _h : bcr < 0 then bcr
    else x509_checked_pack_ext_step_typed bcr ku_bits san_crit (bc_crit || crit)
  else if _h : x509_checked_oid_is_2_5_29_p_typed buf ovp ovl 15 then
    let kur := x509_checked_x509_validate_key_usage_typed buf vvp ve
    if _h : kur < 0 then kur
    else x509_checked_pack_ext_step_typed
           (x509_checked_ca_state_code_typed ca_state) kur san_crit bc_crit
  else if _h : x509_checked_oid_is_2_5_29_p_typed buf ovp ovl 17 then
    let sr := eval_validate_san buf vvp ve
    if _h : sr < 0 then sr
    else x509_checked_pack_ext_step_typed
           (x509_checked_ca_state_code_typed ca_state) ku_bits (san_crit || crit) bc_crit
  else if _h : x509_checked_oid_is_2_5_29_p_typed buf ovp ovl 37 then
    let er := eval_validate_eku buf vvp ve
    if _h : er < 0 then er
    else x509_checked_pack_ext_step_typed
           (x509_checked_ca_state_code_typed ca_state) ku_bits san_crit bc_crit
  else
    let ur := x509_checked_validate_ext_der_tlv_typed buf vvp ve
    if _h : ur < 0 then ur
    else x509_checked_pack_ext_step_typed
           (x509_checked_ca_state_code_typed ca_state) ku_bits san_crit bc_crit

private theorem eval_validate_one_ext_payload_eq (buf : List Int) (ovp ovl vvp ve : Int)
    (crit : Bool) (ca_state ku_bits : Int) (san_crit bc_crit : Bool) :
    x509_checked_validate_one_ext_payload_typed buf ovp ovl vvp ve crit ca_state
      ku_bits san_crit bc_crit =
      eval_validate_one_ext_payload buf ovp ovl vvp ve crit ca_state
        ku_bits san_crit bc_crit := by
  unfold x509_checked_validate_one_ext_payload_typed eval_validate_one_ext_payload
  simp only [eval_validate_san_eq, eval_validate_eku_eq]

private def eval_validate_ext_step (buf : List Int) (p end_ exts_start ext_cnt ca_state ku_bits : Int)
    (san_crit bc_crit : Bool) : Int :=
  let evp := x509_checked_x509_der_read_tlv_typed buf p end_ 48 (-12)
  if evp < 0 then evp
  else
    let ee := evp + x509_checked_der_len_val_typed buf (p + 1)
    let ovp := x509_checked_x509_der_read_tlv_typed buf evp ee 6 (-12)
    if ovp < 0 then ovp
    else
      let ovl := x509_checked_der_len_val_typed buf (evp + 1)
      let oe := ovp + ovl
      if !eval_der_oid_valid buf ovp oe then -12
      else if (if ext_cnt > 0 then if x509_checked_dup_oid_needed_p_typed ext_cnt then eval_has_dup_oid_loop buf exts_start p ovp oe ext_cnt.toNat else false else false) then -11
      else
        let has_crit := if oe < ee then decide (x509_checked_get_u8_typed buf oe = 1) else false
        let cvp := if has_crit then x509_checked_x509_der_read_len_typed buf (oe + 1) ee else oe
        if cvp < 0 then cvp
        else if x509_checked_ext_crit_bad_p_typed has_crit (x509_checked_der_len_val_typed buf (oe + 1)) (x509_checked_get_u8_typed buf cvp) then -12
        else
          let val_pos := if has_crit then cvp + 1 else oe
          let vvp := x509_checked_x509_der_read_tlv_typed buf val_pos ee 4 (-12)
          if vvp < 0 then vvp
          else
            let ve := vvp + x509_checked_der_len_val_typed buf (val_pos + 1)
            if !(decide (ve = ee)) then -12
            else eval_validate_one_ext_payload buf ovp ovl vvp ve has_crit
                   ca_state ku_bits san_crit bc_crit

private theorem eval_validate_ext_step_eq (buf : List Int)
    (p end_ exts_start ext_cnt ca_state ku_bits : Int)
    (san_crit bc_crit : Bool) :
    x509_checked_validate_ext_step_typed buf p end_ exts_start ext_cnt
      ca_state ku_bits san_crit bc_crit =
      eval_validate_ext_step buf p end_ exts_start ext_cnt
        ca_state ku_bits san_crit bc_crit := by
  unfold x509_checked_validate_ext_step_typed eval_validate_ext_step
  simp only [eval_der_oid_valid_eq, eval_has_dup_oid_loop_eq,
             eval_validate_one_ext_payload_eq, dite_eq_ite]

private def eval_validate_exts_loop (buf : List Int)
    (p end_ exts_start ext_cnt max_exts ca_state ku_bits : Int)
    (san_crit bc_crit : Bool) : Nat → Int
  | 0 =>
    if p = end_ then
      x509_checked_pack_ext_summary_typed ca_state ext_cnt ku_bits san_crit bc_crit
    else -8
  | k + 1 =>
    if p = end_ then
      x509_checked_pack_ext_summary_typed ca_state ext_cnt ku_bits san_crit bc_crit
    else if ext_cnt ≥ max_exts then -8
    else
      let pr := eval_validate_ext_step buf p end_ exts_start ext_cnt
                  ca_state ku_bits san_crit bc_crit
      if pr < 0 then pr
      else
        let nbc := decide (Int.fdiv pr 16777216 = 1)
        let pr1 := Int.fmod pr 16777216
        let nsc := decide (Int.fdiv pr1 8388608 = 1)
        let pr_lo := Int.fmod pr1 8388608
        let nc := Int.fdiv pr_lo 65536
        let nca := if nc = 0 then -1 else if nc = 100 then 100 else nc - 1
        let nku := Int.fmod pr_lo 65536
        eval_validate_exts_loop buf (x509_checked_ext_next_pos_typed buf p end_)
          end_ exts_start (ext_cnt + 1) max_exts nca nku nsc nbc k

private theorem eval_validate_exts_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (p end_ exts_start ext_cnt max_exts ca_state ku_bits : Int)
      (san_crit bc_crit : Bool),
      x509_checked_validate_exts_loop_typed buf p end_ exts_start ext_cnt max_exts
        ca_state ku_bits san_crit bc_crit (↑k) (by omega) =
        eval_validate_exts_loop buf p end_ exts_start ext_cnt max_exts
          ca_state ku_bits san_crit bc_crit k := by
  induction k with
  | zero =>
    intro buf p end_ exts_start ext_cnt max_exts ca_state ku_bits san_crit bc_crit
    unfold x509_checked_validate_exts_loop_typed eval_validate_exts_loop
    by_cases h : p = end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro buf p end_ exts_start ext_cnt max_exts ca_state ku_bits san_crit bc_crit
    conv => lhs; unfold x509_checked_validate_exts_loop_typed
    unfold eval_validate_exts_loop
    by_cases h1 : p = end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases h2 : ext_cnt ≥ max_exts
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
      · simp only [h2, ↓reduceDIte, ↓reduceIte, eval_validate_ext_step_eq]
        split
        · simp only [↓reduceIte]
        · simp only [↓reduceIte, dite_eq_ite]; exact ih _ _ _ _ _ _ _ _ _ _

private theorem eval_validate_exts_loop_eq (buf : List Int)
    (p end_ exts_start ext_cnt max_exts ca_state ku_bits : Int)
    (san_crit bc_crit : Bool) (rem : Int) (h : rem ≥ 0) :
    x509_checked_validate_exts_loop_typed buf p end_ exts_start ext_cnt max_exts
      ca_state ku_bits san_crit bc_crit rem h =
      eval_validate_exts_loop buf p end_ exts_start ext_cnt max_exts
        ca_state ku_bits san_crit bc_crit rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using
    eval_validate_exts_loop_eq_nat k buf p end_ exts_start ext_cnt max_exts
      ca_state ku_bits san_crit bc_crit

private def eval_copy_u8_loop (src : List Int) (i end_ : Int) (dst : List Int) (wp : Int) : Nat → List Int
  | 0 => dst
  | k + 1 =>
    if i ≥ end_ then dst
    else eval_copy_u8_loop src (i + 1) end_ (x509_checked_put_u8_typed dst wp (x509_checked_get_u8_typed src i)) (wp + 1) k

private theorem eval_copy_u8_loop_eq_nat (k : Nat) :
    ∀ (src : List Int) (i end_ : Int) (dst : List Int) (wp : Int),
      x509_checked_copy_u8_loop_typed src i end_ dst wp (↑k) (by omega) =
        eval_copy_u8_loop src i end_ dst wp k := by
  induction k with
  | zero =>
    intro src i end_ dst wp; unfold x509_checked_copy_u8_loop_typed eval_copy_u8_loop
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
  | succ m ih =>
    intro src i end_ dst wp; conv => lhs; unfold x509_checked_copy_u8_loop_typed
    unfold eval_copy_u8_loop
    by_cases h : i ≥ end_
    · simp only [h, ↓reduceDIte, ↓reduceIte]
    · simp only [h, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      exact ih _ _ _ _ _

private theorem eval_copy_u8_loop_eq (src : List Int) (i end_ : Int) (dst : List Int) (wp rem : Int) (h : rem ≥ 0) :
    x509_checked_copy_u8_loop_typed src i end_ dst wp rem h = eval_copy_u8_loop src i end_ dst wp rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_copy_u8_loop_eq_nat k src i end_ dst wp

private def eval_validate_alg_id (buf : List Int) (pos end_ : Int) : Int :=
  let vp := x509_checked_x509_der_read_tlv_typed buf pos end_ 48 (-5)
  if vp < 0 then vp
  else
    let ae := vp + x509_checked_der_len_val_typed buf (pos + 1)
    let ovp := x509_checked_x509_der_read_tlv_typed buf vp ae 6 (-5)
    if ovp < 0 then ovp
    else
      let oe := ovp + x509_checked_der_len_val_typed buf (vp + 1)
      if !eval_der_oid_valid buf ovp oe then -5
      else if oe = ae then ae
      else if !x509_checked_der_tag_valid_p_typed (x509_checked_get_u8_typed buf oe) then -5
      else
        let pvp := x509_checked_x509_der_read_len_typed buf (oe + 1) ae
        if pvp < 0 then pvp
        else
          let ptag := x509_checked_get_u8_typed buf oe
          let pvl := x509_checked_der_len_val_typed buf (oe + 1)
          if !decide (pvp + pvl = ae) then -5
          else if (x509_checked_der_constructed_tag_p_typed ptag && decide (pvl > 0)) then
            let cr := eval_der_validate_seq_tlvs buf pvp ae (-5)
            if cr < 0 then cr else ae
          else if eval_der_prim_val_ok buf ptag pvp pvl then ae else -5

private theorem eval_validate_alg_id_eq (buf : List Int) (pos end_ : Int) :
    x509_checked_validate_alg_id_typed buf pos end_ = eval_validate_alg_id buf pos end_ := by
  unfold x509_checked_validate_alg_id_typed eval_validate_alg_id
  simp only [eval_der_oid_valid_eq, eval_der_validate_seq_tlvs_eq, eval_der_prim_val_ok_eq, dite_eq_ite]

private def eval_validate_spki (buf : List Int) (pos end_ : Int) : Int :=
  let vp := x509_checked_x509_der_read_tlv_typed buf pos end_ 48 (-5)
  if vp < 0 then vp
  else
    let se := vp + x509_checked_der_len_val_typed buf (pos + 1)
    let alg_end := eval_validate_alg_id buf vp se
    if alg_end < 0 then alg_end
    else
      let bvp := x509_checked_x509_der_read_tlv_typed buf alg_end se 3 (-5)
      if bvp < 0 then bvp
      else
        let bvl := x509_checked_der_len_val_typed buf (alg_end + 1)
        let be := bvp + bvl
        if (if be = se then if bvl ≥ 2 then x509_checked_der_bitstring_valid_p_typed buf bvp be else false else false)
        then se else -5

private theorem eval_validate_spki_eq (buf : List Int) (pos end_ : Int) :
    x509_checked_validate_spki_typed buf pos end_ = eval_validate_spki buf pos end_ := by
  unfold x509_checked_validate_spki_typed eval_validate_spki
  simp only [eval_validate_alg_id_eq, dite_eq_ite]

private def eval_validate_tbs_opt (buf : List Int) (p tbs_end ver max_exts : Int) : Int :=
  let p1 := x509_checked_skip_unique_id_typed buf p tbs_end 129 ver
  if _h : p1 < 0 then p1
  else
    let p2 := x509_checked_skip_unique_id_typed buf p1 tbs_end 130 ver
    if _h : p2 < 0 then p2
    else if _h : p2 = tbs_end then 0
    else if _h : x509_checked_get_u8_typed buf p2 = 163 then
      if _h : !(decide (ver = 2)) then -8
      else
        let x3vp := x509_checked_x509_der_read_len_typed buf (p2 + 1) tbs_end
        if _h : x3vp < 0 then x3vp
        else
          let x3e := x3vp + x509_checked_der_len_val_typed buf (p2 + 1)
          if _h : !(decide (x3e = tbs_end)) then -5
          else
            let xsvp := x509_checked_x509_der_read_tlv_typed buf x3vp x3e 48 (-8)
            if _h : xsvp < 0 then xsvp
            else
              let xse := xsvp + x509_checked_der_len_val_typed buf (x3vp + 1)
              if _h : ((!(decide (xse = x3e))) || decide (xsvp ≥ xse)) then -8
              else if _h : max_exts < 0 then -1
              else eval_validate_exts_loop buf xsvp xse xsvp 0 max_exts
                     (-1) 0 false false (max_exts + 1).toNat
    else if _h : (if _h : x509_checked_get_u8_typed buf p2 = 129 then true
                  else if _h : x509_checked_get_u8_typed buf p2 = 130 then true
                  else if _h : x509_checked_get_u8_typed buf p2 = 161 then true
                  else decide (x509_checked_get_u8_typed buf p2 = 162)) then -8
    else -5

private theorem eval_validate_tbs_opt_eq (buf : List Int) (p tbs_end ver max_exts : Int) :
    x509_checked_validate_tbs_opt_typed buf p tbs_end ver max_exts =
      eval_validate_tbs_opt buf p tbs_end ver max_exts := by
  unfold x509_checked_validate_tbs_opt_typed eval_validate_tbs_opt
  simp only [eval_validate_exts_loop_eq]

/-! ## Section 2: Universal Meta, Flags & DER Length Non-Malleability Theorems -/

/-- UNIVERSAL: `x509-meta-new` allocates an exact 16-slot vector initialized to `-1` in every slot. -/
theorem x509_meta_new_exact :
    aI64VecLenTyped x509_checked_x509_meta_new_typed = 16 ∧
    ∀ i : Int, 0 ≤ i → i < 16 → aI64VecRefTyped x509_checked_x509_meta_new_typed i = -1 := by
  refine ⟨?_, fun i hi0 hi1 => ?_⟩
  · unfold x509_checked_x509_meta_new_typed; exact i64Len_make 16 (-1) (by omega)
  · unfold x509_checked_x509_meta_new_typed; exact i64Ref_make 16 (-1) i (by omega) hi0 hi1

private theorem meta_new_len : aI64VecLenTyped x509_checked_x509_meta_new_typed = 16 :=
  x509_meta_new_exact.1

/-- UNIVERSAL: `meta-fail` preserves length, writes `err` to slot 0, and clears EVERY stale span slot `1..15` to `-1`. -/
theorem x509_meta_fail_clears_all_spans (mt : List Int) (hm : 16 ≤ aI64VecLenTyped mt) (err : Int) :
    aI64VecLenTyped (x509_checked_meta_fail_typed mt err) = aI64VecLenTyped mt ∧
    x509_checked_x509_meta_rc_typed (x509_checked_meta_fail_typed mt err) = err ∧
    ∀ i : Int, 1 ≤ i → i < 16 → aI64VecRefTyped (x509_checked_meta_fail_typed mt err) i = -1 := by
  refine ⟨meta_fail_len mt err, meta_fail_rc mt hm err, fun i hi1 hi16 => ?_⟩
  unfold x509_checked_meta_fail_typed
  rw [meta_write_hi_lo_ref mt hm err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) i (by omega) hi16]
  simp only [show ¬ (i = 0) by omega, ↓reduceIte, ite_self]

/-- UNIVERSAL: `x509-flags-valid?` accepts strictly `0..7`, and `flag-set?` decodes exact bits `1, 2, 4`. -/
theorem x509_flags_bounds_exact :
    (∀ f : Int, x509_checked_x509_flags_valid_p_typed f = true ↔ 0 ≤ f ∧ f ≤ 7) ∧
    (∀ f : Int, x509_checked_flag_set_p_typed f 1 = decide (Int.fmod f 2 = 1)) ∧
    (∀ f : Int, x509_checked_flag_set_p_typed f 2 = decide (Int.fmod (Int.fdiv f 2) 2 = 1)) ∧
    (∀ f : Int, x509_checked_flag_set_p_typed f 4 = decide (Int.fmod (Int.fdiv f 4) 2 = 1)) ∧
    (∀ f b : Int, b ≠ 1 → b ≠ 2 → b ≠ 4 → x509_checked_flag_set_p_typed f b = false) := by
  refine ⟨fun f => ?_, fun f => ?_, fun f => ?_, fun f => ?_, fun f b h1 h2 h4 => ?_⟩
  · unfold x509_checked_x509_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
  · unfold x509_checked_flag_set_p_typed; rfl
  · unfold x509_checked_flag_set_p_typed; simp only [show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte]
  · unfold x509_checked_flag_set_p_typed
    simp only [show ¬ ((4 : Int) = 1) by omega, show ¬ ((4 : Int) = 2) by omega, ↓reduceDIte]
  · unfold x509_checked_flag_set_p_typed; simp only [h1, h2, h4, ↓reduceDIte]

private theorem der_bounds_false (buf : List Int) (pos end_ : Int)
    (h0 : 0 ≤ pos) (h1 : pos ≤ end_) (h2 : end_ ≤ aU8VecLenTyped buf) :
    ((((decide (pos < 0) || decide (end_ < 0)) || decide (pos > end_)) ||
      decide (end_ > aU8VecLenTyped buf))) = false := by
  simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega

/-- UNIVERSAL: ITU-T X.690 DER definite-length non-malleability for ALL buffers and offsets:
    rejects indefinite `0x80` and reserved `0xFF` (`-3`), `> 4` length octets (`-3`),
    leading `0x00` length byte (`-3`), `k = 4` with `f0 ≥ 128` (`-3`),
    and non-minimal 1-byte long form (`b0 = 0x81`, `f0 < 128`) (`-3`). -/
theorem x509_der_read_len_nonmalleable_universal (buf : List Int) (lpos end_ : Int)
    (hb : 0 ≤ lpos ∧ lpos < end_ ∧ end_ ≤ aU8VecLenTyped buf) :
    (x509_checked_get_u8_typed buf lpos = 128 → x509_checked_x509_der_read_len_typed buf lpos end_ = -3) ∧
    (x509_checked_get_u8_typed buf lpos = 255 → x509_checked_x509_der_read_len_typed buf lpos end_ = -3) ∧
    (133 ≤ x509_checked_get_u8_typed buf lpos → x509_checked_get_u8_typed buf lpos ≤ 254 →
      x509_checked_x509_der_read_len_typed buf lpos end_ = -3) ∧
    (129 ≤ x509_checked_get_u8_typed buf lpos → x509_checked_get_u8_typed buf lpos ≤ 132 →
      x509_checked_get_u8_typed buf lpos - 128 ≤ end_ - (lpos + 1) →
      x509_checked_get_u8_typed buf (lpos + 1) = 0 →
      x509_checked_x509_der_read_len_typed buf lpos end_ = -3) ∧
    (x509_checked_get_u8_typed buf lpos = 132 → 4 ≤ end_ - (lpos + 1) →
      128 ≤ x509_checked_get_u8_typed buf (lpos + 1) →
      x509_checked_x509_der_read_len_typed buf lpos end_ = -3) ∧
    (x509_checked_get_u8_typed buf lpos = 129 → 1 ≤ end_ - (lpos + 1) →
      1 ≤ x509_checked_get_u8_typed buf (lpos + 1) → x509_checked_get_u8_typed buf (lpos + 1) < 128 →
      x509_checked_x509_der_read_len_typed buf lpos end_ = -3) := by
  have hnb := der_bounds_false buf lpos end_ hb.1 (by omega) hb.2.2
  have hne : ¬ (lpos = end_) := by omega
  refine ⟨fun h => ?_, fun h => ?_, fun h1 h2 => ?_, fun h1 h2 hrem hf0 => ?_,
          fun h1 hrem hf0 => ?_, fun h1 hrem hf0a hf0b => ?_⟩
  · unfold x509_checked_x509_der_read_len_typed
    simp only [hnb, hne, h, Bool.false_eq_true, show ¬ ((128 : Int) < 128) by omega, ↓reduceDIte]
  · unfold x509_checked_x509_der_read_len_typed
    simp only [hnb, hne, h, Bool.false_eq_true, show ¬ ((255 : Int) < 128) by omega,
               show ¬ ((255 : Int) = 128) by omega, show (255 : Int) - 128 > 4 by omega, ↓reduceDIte]
  · unfold x509_checked_x509_der_read_len_typed
    simp only [hnb, hne, Bool.false_eq_true,
               show ¬ (x509_checked_get_u8_typed buf lpos < 128) by omega,
               show ¬ (x509_checked_get_u8_typed buf lpos = 128) by omega,
               show x509_checked_get_u8_typed buf lpos - 128 > 4 by omega, ↓reduceDIte]
  · unfold x509_checked_x509_der_read_len_typed
    simp only [hnb, hne, Bool.false_eq_true,
               show ¬ (x509_checked_get_u8_typed buf lpos < 128) by omega,
               show ¬ (x509_checked_get_u8_typed buf lpos = 128) by omega,
               show ¬ (x509_checked_get_u8_typed buf lpos - 128 > 4) by omega,
               show ¬ (end_ - (lpos + 1) < x509_checked_get_u8_typed buf lpos - 128) by omega, hf0, ↓reduceDIte]
  · unfold x509_checked_x509_der_read_len_typed
    simp only [hnb, hne, h1, Bool.false_eq_true,
               show ¬ ((132 : Int) < 128) by omega, show ¬ ((132 : Int) = 128) by omega,
               show (132 : Int) - 128 = 4 by omega, show ¬ ((4 : Int) > 4) by omega,
               show ¬ (end_ - (lpos + 1) < 4) by omega,
               show ¬ (x509_checked_get_u8_typed buf (lpos + 1) = 0) by omega,
               decide_true, show x509_checked_get_u8_typed buf (lpos + 1) ≥ 128 by omega, Bool.and_self, ↓reduceDIte]
  · unfold x509_checked_x509_der_read_len_typed x509_checked_der_len_val_typed
    simp only [hnb, hne, h1, Bool.false_eq_true,
               show ¬ ((129 : Int) < 128) by omega, show ¬ ((129 : Int) = 128) by omega,
               show (129 : Int) - 128 = 1 by omega, show ¬ ((1 : Int) > 4) by omega,
               show ¬ (end_ - (lpos + 1) < 1) by omega,
               show ¬ (x509_checked_get_u8_typed buf (lpos + 1) = 0) by omega,
               show ¬ ((1 : Int) = 4) by omega, decide_false, Bool.false_and, hf0b, ↓reduceDIte]

/-- UNIVERSAL: Undersized `meta` (`< 16` slots) is left unchanged by `x509-validate-into` and
    always reports `x509-meta-rc = -1`. -/
theorem x509_validate_into_undersized_meta_universal (buf : List Int)
    (pos n flags max_cert max_exts : Int) (mt : List Int) (hsmall : aI64VecLenTyped mt < 16) :
    x509_checked_x509_validate_into_typed buf pos n flags max_cert max_exts mt = mt ∧
    x509_checked_x509_meta_rc_typed
      (x509_checked_x509_validate_into_typed buf pos n flags max_cert max_exts mt) = -1 := by
  unfold x509_checked_x509_validate_into_typed x509_checked_x509_meta_rc_typed
  simp only [hsmall, ↓reduceDIte, true_and]

private theorem validate_tbs_tail_into_indep (buf : List Int)
    (cert_end ver ser_vp ser_end tsig_end iss_end val_vp val_end tbs_end max_exts : Int)
    (mt1 mt2 : List Int) (h1 : mt1.length = 16) (h2 : mt2.length = 16) :
    x509_checked_validate_tbs_tail_into_typed buf cert_end ver ser_vp ser_end tsig_end iss_end
      val_vp val_end tbs_end max_exts mt1 =
    x509_checked_validate_tbs_tail_into_typed buf cert_end ver ser_vp ser_end tsig_end iss_end
      val_vp val_end tbs_end max_exts mt2 ∧
    (x509_checked_validate_tbs_tail_into_typed buf cert_end ver ser_vp ser_end tsig_end iss_end
      val_vp val_end tbs_end max_exts mt1).length = 16 := by
  unfold x509_checked_validate_tbs_tail_into_typed
  generalize x509_checked_parse_time_tlv_typed buf val_vp val_end = nb
  by_cases hnb : nb < 0
  · simp only [hnb, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
  · simp only [hnb, ↓reduceDIte]
    generalize x509_checked_time_tlv_next_typed buf val_vp = p2
    generalize x509_checked_parse_time_tlv_typed buf p2 val_end = na
    by_cases hna : na < 0
    · simp only [hna, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
    · simp only [hna, ↓reduceDIte]
      by_cases hord : (!(decide (x509_checked_time_tlv_next_typed buf p2 = val_end)) || decide (nb > na)) = true
      · simp only [hord, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
      · simp only [hord, ↓reduceDIte]
        generalize x509_checked_validate_name_typed buf val_end tbs_end true = sub_end
        by_cases hsub : sub_end < 0
        · simp only [hsub, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
        · simp only [hsub, ↓reduceDIte]
          generalize x509_checked_validate_spki_typed buf sub_end tbs_end = spki_end
          by_cases hspki : spki_end < 0
          · simp only [hspki, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
          · simp only [hspki, ↓reduceDIte]
            generalize x509_checked_validate_tbs_opt_typed buf spki_end tbs_end ver max_exts = opt
            by_cases hopt : opt < 0
            · simp only [hopt, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
            · simp only [hopt, ↓reduceDIte]
              by_cases hesub : (decide (x509_checked_der_len_val_typed buf (val_end + 1) = 0) &&
                                !decide (Int.fdiv opt 536870912 = 1)) = true
              · simp only [hesub, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
              · simp only [hesub, ↓reduceDIte]
                exact meta_write_indep16 mt1 mt2 h1 h2 _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _

private theorem validate_tbs_into_indep (buf : List Int)
    (tvp tbs_end osig_end cert_end flags max_exts : Int)
    (mt1 mt2 : List Int) (h1 : mt1.length = 16) (h2 : mt2.length = 16) :
    x509_checked_validate_tbs_into_typed buf tvp tbs_end osig_end cert_end flags max_exts mt1 =
    x509_checked_validate_tbs_into_typed buf tvp tbs_end osig_end cert_end flags max_exts mt2 ∧
    (x509_checked_validate_tbs_into_typed buf tvp tbs_end osig_end cert_end flags max_exts mt1).length = 16 := by
  unfold x509_checked_validate_tbs_into_typed
  generalize x509_checked_parse_version_typed buf tvp tbs_end flags = ver
  by_cases hver : ver < 0
  · simp only [hver, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
  · simp only [hver, ↓reduceDIte]
    generalize x509_checked_version_next_typed buf tvp ver = p_ser
    generalize x509_checked_validate_serial_typed buf p_ser tbs_end flags = ser_vp
    by_cases hser : ser_vp < 0
    · simp only [hser, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
    · simp only [hser, ↓reduceDIte]
      generalize ser_vp + x509_checked_der_len_val_typed buf (p_ser + 1) = ser_end
      generalize x509_checked_validate_alg_id_typed buf ser_end tbs_end = tsig_end
      by_cases htsig : tsig_end < 0
      · simp only [htsig, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
      · simp only [htsig, ↓reduceDIte]
        by_cases hmis : (!x509_checked_slice_eq_p_typed buf ser_end tsig_end tbs_end osig_end) = true
        · simp only [hmis, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
        · simp only [hmis, ↓reduceDIte]
          generalize x509_checked_validate_name_typed buf tsig_end tbs_end false = iss_end
          by_cases hiss : iss_end < 0
          · simp only [hiss, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
          · simp only [hiss, ↓reduceDIte]
            generalize x509_checked_x509_der_read_tlv_typed buf iss_end tbs_end 48 (-10) = val_vp
            by_cases hval : val_vp < 0
            · simp only [hval, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
            · simp only [hval, ↓reduceDIte]
              exact validate_tbs_tail_into_indep _ _ _ _ _ _ _ _ _ _ _ mt1 mt2 h1 h2

/-- UNIVERSAL: Reused-metadata overwrite independence (`mt1.length = 16 ∧ mt2.length = 16`):
    calling `x509-validate-into` on ANY dirty reused 16-slot `meta` produces the EXACT same
    16-slot output as calling it on a fresh `x509-meta-new` buffer, and preserves `length = 16`. -/
theorem x509_validate_into_reused_overwrite_universal (buf : List Int)
    (pos n flags max_cert max_exts : Int)
    (mt1 mt2 : List Int) (h1 : mt1.length = 16) (h2 : mt2.length = 16) :
    x509_checked_x509_validate_into_typed buf pos n flags max_cert max_exts mt1 =
    x509_checked_x509_validate_into_typed buf pos n flags max_cert max_exts mt2 ∧
    (x509_checked_x509_validate_into_typed buf pos n flags max_cert max_exts mt1).length = 16 := by
  have hl1 : ¬ (aI64VecLenTyped mt1 < 16) := by unfold aI64VecLenTyped; rw [Int.ofNat_eq_natCast]; omega
  have hl2 : ¬ (aI64VecLenTyped mt2 < 16) := by unfold aI64VecLenTyped; rw [Int.ofNat_eq_natCast]; omega
  unfold x509_checked_x509_validate_into_typed
  simp only [hl1, hl2, ↓reduceDIte]
  by_cases hcfg : (if _h : (!x509_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
                   else if _h : (!x509_checked_x509_flags_valid_p_typed flags) = true then true
                   else if _h : max_cert < 1 then true
                   else if _h : max_exts < 0 then true else decide (max_exts > 32)) = true
  · simp only [hcfg, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
  · simp only [hcfg, ↓reduceDIte]
    by_cases hn0 : n = 0
    · simp only [hn0, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
    · simp only [hn0, ↓reduceDIte]
      by_cases hcap0 : ((!x509_checked_flag_set_p_typed flags 4) && decide (n > max_cert)) = true
      · simp only [hcap0, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
      · simp only [hcap0, ↓reduceDIte]
        generalize x509_checked_x509_der_read_tlv_typed buf pos (pos + n) 48 (-4) = cvp
        by_cases hcvp : cvp < 0
        · simp only [hcvp, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
        · simp only [hcvp, ↓reduceDIte]
          generalize cvp + x509_checked_der_len_val_typed buf (pos + 1) = cert_end
          by_cases hmc : cert_end - pos > max_cert
          · simp only [hmc, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
          · simp only [hmc, ↓reduceDIte]
            by_cases htr : x509_checked_outer_trailing_bad_p_typed flags cert_end (pos + n) = true
            · simp only [htr, Bool.false_eq_true, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
            · simp only [htr, Bool.false_eq_true, ↓reduceDIte]
              generalize x509_checked_x509_der_read_tlv_typed buf cvp cert_end 48 (-5) = tvp
              by_cases htvp : tvp < 0
              · simp only [htvp, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
              · simp only [htvp, ↓reduceDIte]
                generalize tvp + x509_checked_der_len_val_typed buf (cvp + 1) = tbs_end
                generalize x509_checked_validate_alg_id_typed buf tbs_end cert_end = osig_end
                by_cases hosig : osig_end < 0
                · simp only [hosig, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
                · simp only [hosig, ↓reduceDIte]
                  generalize x509_checked_x509_der_read_tlv_typed buf osig_end cert_end 3 (-5) = svp
                  by_cases hsvp : svp < 0
                  · simp only [hsvp, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
                  · simp only [hsvp, ↓reduceDIte]
                    generalize x509_checked_der_len_val_typed buf (osig_end + 1) = svl
                    by_cases hsig : x509_checked_outer_sig_bad_p_typed (svp + svl) cert_end svl (x509_checked_get_u8_typed buf svp) = true
                    · simp only [hsig, Bool.false_eq_true, ↓reduceDIte]; exact meta_fail_indep16 mt1 mt2 h1 h2 _
                    · simp only [hsig, Bool.false_eq_true, ↓reduceDIte]
                      exact validate_tbs_into_indep _ _ _ _ _ _ _ mt1 mt2 h1 h2

/-! ## Section 3: Universal Anti-CVE Security Theorems -/

private theorem der_len_val_short (buf : List Int) (lpos : Int)
    (h : x509_checked_get_u8_typed buf lpos < 128) :
    x509_checked_der_len_val_typed buf lpos = x509_checked_get_u8_typed buf lpos := by
  unfold x509_checked_der_len_val_typed; simp only [h, ↓reduceDIte]

private theorem der_read_len_short (buf : List Int) (lpos end_ : Int)
    (h0 : 0 ≤ lpos) (h1 : lpos < end_) (h2 : end_ ≤ aU8VecLenTyped buf)
    (hb : x509_checked_get_u8_typed buf lpos < 128)
    (hfit : x509_checked_get_u8_typed buf lpos ≤ end_ - (lpos + 1)) :
    x509_checked_x509_der_read_len_typed buf lpos end_ = lpos + 1 := by
  unfold x509_checked_x509_der_read_len_typed
  simp only [der_bounds_false buf lpos end_ h0 (by omega) h2, show ¬ (lpos = end_) by omega, hb,
             show ¬ (x509_checked_get_u8_typed buf lpos > end_ - (lpos + 1)) by omega,
             Bool.false_eq_true, ↓reduceDIte]

private theorem der_read_tlv_short (buf : List Int) (pos end_ tag tag_err : Int)
    (h0 : 0 ≤ pos) (h1 : pos + 1 < end_) (h2 : end_ ≤ aU8VecLenTyped buf)
    (ht : x509_checked_get_u8_typed buf pos = tag)
    (hb : x509_checked_get_u8_typed buf (pos + 1) < 128)
    (hfit : x509_checked_get_u8_typed buf (pos + 1) ≤ end_ - (pos + 2)) :
    x509_checked_x509_der_read_tlv_typed buf pos end_ tag tag_err = pos + 2 := by
  unfold x509_checked_x509_der_read_tlv_typed
  simp only [der_bounds_false buf pos end_ h0 (by omega) h2, show ¬ (pos = end_) by omega,
             ht, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  have := der_read_len_short buf (pos + 1) end_ (by omega) (by omega) h2 hb (by omega)
  omega

/-- UNIVERSAL: Strict RFC 5280 Version enforcement (`-6`):
    (1) Explicit `[0] INTEGER 0` (encoding DEFAULT v1 on wire) or any `v ∉ {1, 2}` is ALWAYS rejected with `-6` for ALL `flags`;
    (2) Implicit v1 (absent `[0]`) under `FLAG-REQUIRE-V3` (`flags % 2 = 1`) is ALWAYS rejected with `-6`;
    (3) Explicit v2 (`v = 1`) under `FLAG-REQUIRE-V3` is ALWAYS rejected with `-6`. -/
theorem x509_version_explicit_v1_and_reqv3_universal (buf : List Int) (pos end_ flags : Int)
    (hb : 0 ≤ pos ∧ pos + 5 ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf) :
    (x509_checked_get_u8_typed buf pos = 160 →
      x509_checked_get_u8_typed buf (pos + 1) = 3 →
      x509_checked_get_u8_typed buf (pos + 2) = 2 →
      x509_checked_get_u8_typed buf (pos + 3) = 1 →
      x509_checked_get_u8_typed buf (pos + 4) ≠ 1 →
      x509_checked_get_u8_typed buf (pos + 4) ≠ 2 →
      x509_checked_parse_version_typed buf pos end_ flags = -6) ∧
    (x509_checked_get_u8_typed buf pos ≠ 160 →
      Int.fmod flags 2 = 1 →
      x509_checked_parse_version_typed buf pos end_ flags = -6) ∧
    (x509_checked_get_u8_typed buf pos = 160 →
      x509_checked_get_u8_typed buf (pos + 1) = 3 →
      x509_checked_get_u8_typed buf (pos + 2) = 2 →
      x509_checked_get_u8_typed buf (pos + 3) = 1 →
      x509_checked_get_u8_typed buf (pos + 4) = 1 →
      Int.fmod flags 2 = 1 →
      x509_checked_parse_version_typed buf pos end_ flags = -6) := by
  refine ⟨fun h0 h1 h2 h3 hv1 hv2 => ?_, fun h0 hf => ?_, fun h0 h1 h2 h3 hv1 hf => ?_⟩
  · have hl3 : x509_checked_x509_der_read_len_typed buf (pos + 1) end_ = pos + 2 := by
      have := der_read_len_short buf (pos + 1) end_ (by omega) (by omega) hb.2.2 (by omega) (by omega); omega
    have hlv3 : x509_checked_der_len_val_typed buf (pos + 1) = 3 := by
      rw [der_len_val_short buf (pos + 1) (by omega), h1]
    have ht2 : x509_checked_x509_der_read_tlv_typed buf (pos + 2) (pos + 2 + 3) 2 (-6) = pos + 4 := by
      have := der_read_tlv_short buf (pos + 2) (pos + 2 + 3) 2 (-6) (by omega) (by omega) (by omega) h2
        (by rw [show pos + 2 + 1 = pos + 3 by omega]; omega)
        (by rw [show pos + 2 + 1 = pos + 3 by omega]; omega)
      omega
    have hlv1 : x509_checked_der_len_val_typed buf (pos + 2 + 1) = 1 := by
      rw [show pos + 2 + 1 = pos + 3 by omega, der_len_val_short buf (pos + 3) (by omega), h3]
    unfold x509_checked_parse_version_typed
    simp only [show pos < end_ by omega, h0, decide_true, ↓reduceDIte, hl3, hlv3, ht2, hlv1,
               show ¬ (pos + 2 < 0) by omega, show ¬ (pos + 4 < 0) by omega,
               show (1 : Int) = 1 from rfl, show pos + 4 + 1 = pos + 2 + 3 by omega,
               Bool.not_true, Bool.or_self, Bool.false_eq_true, hv1, hv2, decide_false, Bool.not_false, Bool.and_self]
  · unfold x509_checked_parse_version_typed x509_checked_flag_set_p_typed
    simp only [show pos < end_ by omega, h0, decide_false, Bool.false_eq_true, ↓reduceDIte, hf, decide_true]
  · have hl3 : x509_checked_x509_der_read_len_typed buf (pos + 1) end_ = pos + 2 := by
      have := der_read_len_short buf (pos + 1) end_ (by omega) (by omega) hb.2.2 (by omega) (by omega); omega
    have hlv3 : x509_checked_der_len_val_typed buf (pos + 1) = 3 := by
      rw [der_len_val_short buf (pos + 1) (by omega), h1]
    have ht2 : x509_checked_x509_der_read_tlv_typed buf (pos + 2) (pos + 2 + 3) 2 (-6) = pos + 4 := by
      have := der_read_tlv_short buf (pos + 2) (pos + 2 + 3) 2 (-6) (by omega) (by omega) (by omega) h2
        (by rw [show pos + 2 + 1 = pos + 3 by omega]; omega)
        (by rw [show pos + 2 + 1 = pos + 3 by omega]; omega)
      omega
    have hlv1 : x509_checked_der_len_val_typed buf (pos + 2 + 1) = 1 := by
      rw [show pos + 2 + 1 = pos + 3 by omega, der_len_val_short buf (pos + 3) (by omega), h3]
    unfold x509_checked_parse_version_typed x509_checked_flag_set_p_typed
    simp only [show pos < end_ by omega, h0, decide_true, ↓reduceDIte, hl3, hlv3, ht2, hlv1,
               show ¬ (pos + 2 < 0) by omega, show ¬ (pos + 4 < 0) by omega,
               show (1 : Int) = 1 from rfl, show pos + 4 + 1 = pos + 2 + 3 by omega,
               Bool.not_true, Bool.or_self, Bool.false_eq_true, hv1, show (1 : Int) ≠ 2 by omega,
               decide_false, Bool.not_false, Bool.false_and, hf, Bool.and_self]

private theorem slice_eq_loop_iff_nat (k : Nat) :
    ∀ (buf : List Int) (a b : Int),
      eval_slice_eq_loop buf a b k = true ↔
        ∀ j : Int, 0 ≤ j → j < ↑k → x509_checked_get_u8_typed buf (a + j) = x509_checked_get_u8_typed buf (b + j) := by
  induction k with
  | zero =>
    intro buf a b; unfold eval_slice_eq_loop
    exact ⟨fun _ j h0 h1 => by omega, fun _ => rfl⟩
  | succ m ih =>
    intro buf a b; unfold eval_slice_eq_loop
    by_cases h0 : x509_checked_get_u8_typed buf a = x509_checked_get_u8_typed buf b
    · simp only [h0, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceIte, ih]
      constructor
      · intro h j hj0 hj1
        by_cases hz : j = 0
        · subst hz; simpa only [Int.add_zero] using h0
        · have := h (j - 1) (by omega) (by omega)
          simpa only [show a + 1 + (j - 1) = a + j by omega, show b + 1 + (j - 1) = b + j by omega] using this
      · intro h j hj0 hj1
        have := h (j + 1) (by omega) (by omega)
        simpa only [show a + (j + 1) = a + 1 + j by omega, show b + (j + 1) = b + 1 + j by omega] using this
    · simp only [h0, decide_false, Bool.not_false, ↓reduceIte, Bool.false_eq_true, false_iff]
      intro hall; exact h0 (by simpa only [Int.add_zero] using hall 0 (by omega) (by omega))

/-- UNIVERSAL: Algorithm-Substitution Impossibility (`-7`):
    (1) `slice-eq?` returns `true` iff both spans are in bounds, have identical length, and agree at EVERY byte;
    (2) Whenever `tbsCertificate.signature` (`buf[ser_end..tsig_end)`) differs from outer
        `Certificate.signatureAlgorithm` (`buf[tbs_end..osig_end)`), `validate-tbs-into` ALWAYS
        fails closed with `-7`! -/
theorem x509_alg_substitution_impossibility_universal (buf : List Int)
    (tvp tbs_end osig_end cert_end flags max_exts : Int) (mt : List Int)
    (hm : 16 ≤ aI64VecLenTyped mt)
    (hver : 0 ≤ x509_checked_parse_version_typed buf tvp tbs_end flags)
    (hser : 0 ≤ x509_checked_validate_serial_typed buf
                  (x509_checked_version_next_typed buf tvp (x509_checked_parse_version_typed buf tvp tbs_end flags))
                  tbs_end flags)
    (htsig : 0 ≤ x509_checked_validate_alg_id_typed buf
                   (x509_checked_validate_serial_typed buf
                      (x509_checked_version_next_typed buf tvp (x509_checked_parse_version_typed buf tvp tbs_end flags))
                      tbs_end flags +
                    x509_checked_der_len_val_typed buf
                      (x509_checked_version_next_typed buf tvp (x509_checked_parse_version_typed buf tvp tbs_end flags) + 1))
                   tbs_end)
    (hmis : x509_checked_slice_eq_p_typed buf
              (x509_checked_validate_serial_typed buf
                 (x509_checked_version_next_typed buf tvp (x509_checked_parse_version_typed buf tvp tbs_end flags))
                 tbs_end flags +
               x509_checked_der_len_val_typed buf
                 (x509_checked_version_next_typed buf tvp (x509_checked_parse_version_typed buf tvp tbs_end flags) + 1))
              (x509_checked_validate_alg_id_typed buf
                 (x509_checked_validate_serial_typed buf
                    (x509_checked_version_next_typed buf tvp (x509_checked_parse_version_typed buf tvp tbs_end flags))
                    tbs_end flags +
                  x509_checked_der_len_val_typed buf
                    (x509_checked_version_next_typed buf tvp (x509_checked_parse_version_typed buf tvp tbs_end flags) + 1))
                 tbs_end)
              tbs_end osig_end = false) :
    x509_checked_x509_meta_rc_typed
      (x509_checked_validate_tbs_into_typed buf tvp tbs_end osig_end cert_end flags max_exts mt) = -7 ∧
    (∀ a ae b be : Int,
      x509_checked_slice_eq_p_typed buf a ae b be = true ↔
        0 ≤ a ∧ a ≤ ae ∧ ae ≤ aU8VecLenTyped buf ∧
        0 ≤ b ∧ b ≤ be ∧ be ≤ aU8VecLenTyped buf ∧
        ae - a = be - b ∧
        ∀ j : Int, 0 ≤ j → j < ae - a →
          x509_checked_get_u8_typed buf (a + j) = x509_checked_get_u8_typed buf (b + j)) := by
  constructor
  · unfold x509_checked_validate_tbs_into_typed
    have h1 : ¬ (x509_checked_parse_version_typed buf tvp tbs_end flags < 0) := by omega
    have h2 : ¬ (x509_checked_validate_serial_typed buf
                   (x509_checked_version_next_typed buf tvp (x509_checked_parse_version_typed buf tvp tbs_end flags))
                   tbs_end flags < 0) := by omega
    have h3 : ¬ (x509_checked_validate_alg_id_typed buf
                   (x509_checked_validate_serial_typed buf
                      (x509_checked_version_next_typed buf tvp (x509_checked_parse_version_typed buf tvp tbs_end flags))
                      tbs_end flags +
                    x509_checked_der_len_val_typed buf
                      (x509_checked_version_next_typed buf tvp (x509_checked_parse_version_typed buf tvp tbs_end flags) + 1))
                   tbs_end < 0) := by omega
    simp only [h1, h2, h3, hmis, Bool.not_false, ↓reduceDIte]
    rw [meta_fail_rc mt hm (-7)]
  · intro a ae b be
    unfold x509_checked_slice_eq_p_typed
    by_cases hlt : ae < a
    · simp only [hlt, ↓reduceDIte, Bool.false_eq_true, false_iff]; omega
    · by_cases hbad : (((((decide (a < 0) || decide (ae > aU8VecLenTyped buf)) ||
                           decide (b < 0)) || decide (be < b)) || decide (be > aU8VecLenTyped buf)) ||
                       !decide (ae - a = be - b)) = true
      · simp only [hlt, hbad, ↓reduceDIte, Bool.false_eq_true, false_iff]
        intro ⟨h1, h2, h3, h4, h5, h6, h7, _⟩
        simp only [Bool.or_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at hbad
        omega
      · have hgood : 0 ≤ a ∧ a ≤ ae ∧ ae ≤ aU8VecLenTyped buf ∧ 0 ≤ b ∧ b ≤ be ∧ be ≤ aU8VecLenTyped buf ∧ ae - a = be - b := by
          have hbf : (((((decide (a < 0) || decide (ae > aU8VecLenTyped buf)) ||
                         decide (b < 0)) || decide (be < b)) || decide (be > aU8VecLenTyped buf)) ||
                      !decide (ae - a = be - b)) = false := by
            cases h : (((((decide (a < 0) || decide (ae > aU8VecLenTyped buf)) ||
                          decide (b < 0)) || decide (be < b)) || decide (be > aU8VecLenTyped buf)) ||
                       !decide (ae - a = be - b))
            · rfl
            · exact absurd h hbad
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not, Bool.not_eq_false', decide_eq_true_eq] at hbf
          omega
        simp only [hlt, hbad, Bool.false_eq_true, ↓reduceDIte, eval_slice_eq_loop_eq, slice_eq_loop_iff_nat, Int.ofNat_toNat,
                   show max (ae - a) 0 = ae - a by omega]
        exact ⟨fun hall => ⟨hgood.1, hgood.2.1, hgood.2.2.1, hgood.2.2.2.1, hgood.2.2.2.2.1,
                            hgood.2.2.2.2.2.1, hgood.2.2.2.2.2.2, hall⟩,
               fun h => h.2.2.2.2.2.2.2⟩

/-- UNIVERSAL: Version-Gated Optional Fields Rejection (`-8`):
    (1) In v1 (`ver = 0`), `issuerUniqueID [1]` (`0x81`), `subjectUniqueID [2]` (`0x82`), and
        `extensions [3]` (`0xa3`) ALWAYS fail closed with `-8` in `validate-tbs-opt`;
    (2) In v2 (`ver = 1`), `extensions [3]` (`0xa3`) ALWAYS fails closed with `-8` in `validate-tbs-opt`;
    (3) In v3 (`ver = 2`), empty `extensions [3] SEQUENCE {}` ALWAYS fails closed with `-8`. -/
theorem x509_v1_v2_version_gated_fields_universal (buf : List Int) (p tbs_end max_exts : Int)
    (hp : 0 ≤ p ∧ p < tbs_end ∧ tbs_end ≤ aU8VecLenTyped buf) :
    (x509_checked_get_u8_typed buf p = 129 →
      x509_checked_validate_tbs_opt_typed buf p tbs_end 0 max_exts = -8) ∧
    (x509_checked_get_u8_typed buf p = 130 →
      x509_checked_validate_tbs_opt_typed buf p tbs_end 0 max_exts = -8) ∧
    (x509_checked_get_u8_typed buf p = 163 →
      x509_checked_validate_tbs_opt_typed buf p tbs_end 0 max_exts = -8) ∧
    (x509_checked_get_u8_typed buf p = 163 →
      x509_checked_validate_tbs_opt_typed buf p tbs_end 1 max_exts = -8) ∧
    (p + 4 = tbs_end →
      x509_checked_get_u8_typed buf p = 163 →
      x509_checked_get_u8_typed buf (p + 1) = 2 →
      x509_checked_get_u8_typed buf (p + 2) = 48 →
      x509_checked_get_u8_typed buf (p + 3) = 0 →
      x509_checked_validate_tbs_opt_typed buf p tbs_end 2 max_exts = -8) := by
  have hlt : p < tbs_end := hp.2.1
  have hne : p ≠ tbs_end := by omega
  refine ⟨fun h => ?_, fun h => ?_, fun h => ?_, fun h => ?_, fun hlen h0 h1 h2 h3 => ?_⟩
  · unfold x509_checked_validate_tbs_opt_typed x509_checked_skip_unique_id_typed
    simp only [hlt, h, decide_true, ↓reduceDIte, show (-8 : Int) < 0 by omega]
  · unfold x509_checked_validate_tbs_opt_typed x509_checked_skip_unique_id_typed
    simp only [hlt, h, show (130 : Int) ≠ 129 by omega, decide_false, Bool.false_eq_true,
               show ¬ (p < 0) by omega, decide_true, ↓reduceDIte, show (-8 : Int) < 0 by omega]
  · unfold x509_checked_validate_tbs_opt_typed x509_checked_skip_unique_id_typed
    simp only [hlt, h, show (163 : Int) ≠ 129 by omega, show (163 : Int) ≠ 130 by omega,
               decide_false, Bool.false_eq_true, show ¬ (p < 0) by omega, hne,
               show (0 : Int) ≠ 2 by omega, Bool.not_false, ↓reduceDIte]
  · unfold x509_checked_validate_tbs_opt_typed x509_checked_skip_unique_id_typed
    simp only [hlt, h, show (163 : Int) ≠ 129 by omega, show (163 : Int) ≠ 130 by omega,
               decide_false, Bool.false_eq_true, show ¬ (p < 0) by omega, hne,
               show (1 : Int) ≠ 2 by omega, Bool.not_false, ↓reduceDIte]
  · have hl2 : x509_checked_x509_der_read_len_typed buf (p + 1) tbs_end = p + 2 := by
      have := der_read_len_short buf (p + 1) tbs_end (by omega) (by omega) hp.2.2 (by omega) (by omega); omega
    have hlv2 : x509_checked_der_len_val_typed buf (p + 1) = 2 := by
      rw [der_len_val_short buf (p + 1) (by omega), h1]
    have ht48 : x509_checked_x509_der_read_tlv_typed buf (p + 2) tbs_end 48 (-8) = p + 4 := by
      have := der_read_tlv_short buf (p + 2) tbs_end 48 (-8) (by omega) (by omega) hp.2.2 h2
        (by rw [show p + 2 + 1 = p + 3 by omega]; omega)
        (by rw [show p + 2 + 1 = p + 3 by omega]; omega)
      omega
    have hlv0 : x509_checked_der_len_val_typed buf (p + 2 + 1) = 0 := by
      rw [show p + 2 + 1 = p + 3 by omega, der_len_val_short buf (p + 3) (by omega), h3]
    unfold x509_checked_validate_tbs_opt_typed x509_checked_skip_unique_id_typed
    simp only [hlt, h0, show (163 : Int) ≠ 129 by omega, show (163 : Int) ≠ 130 by omega,
               decide_false, Bool.false_eq_true, show ¬ (p < 0) by omega, hne,
               show (2 : Int) = 2 from rfl, decide_true, Bool.not_true, ↓reduceDIte,
               hl2, hlv2, show p + 2 + 2 = tbs_end by omega, ht48, hlv0,
               show ¬ (p + 2 < 0) by omega, show ¬ (p + 4 < 0) by omega,
               show p + 4 + 0 = tbs_end by omega, show p + 4 ≥ tbs_end by omega, Bool.false_or]

/-- UNIVERSAL: Strict RFC 5280 §4.1.2.2 `serialNumber` rules (`-9`):
    rejects negative (`b0 ≥ 128`) for ALL `flags`, rejects `0` unless `FLAG-ALLOW-ZERO-SERIAL`,
    rejects non-minimal leading `0x00`, and strictly caps DER INTEGER content at `≤ 20` octets
    (rejecting 21-octet `02 15 00 80 ...` AND `02 15 01 ...` with `-9`)! -/
theorem x509_serial_strict_universal (buf : List Int) (pos n flags : Int)
    (hsp : x509_checked_check_span_typed (aU8VecLenTyped buf) pos n = true) :
    (1 ≤ n → 128 ≤ x509_checked_get_u8_typed buf pos →
      x509_checked_x509_serial_content_ok_p_typed buf pos n flags = false) ∧
    (n = 1 → x509_checked_get_u8_typed buf pos = 0 →
      x509_checked_x509_serial_content_ok_p_typed buf pos n flags =
        decide (Int.fmod (Int.fdiv flags 2) 2 = 1)) ∧
    (2 ≤ n → n ≤ 20 → x509_checked_get_u8_typed buf pos = 0 → x509_checked_get_u8_typed buf (pos + 1) < 128 →
      x509_checked_x509_serial_content_ok_p_typed buf pos n flags = false) ∧
    (21 ≤ n → x509_checked_x509_serial_content_ok_p_typed buf pos n flags = false) := by
  refine ⟨fun hn hb => ?_, fun hn hb => ?_, fun hn h20 hb0 hb1 => ?_, fun hn => ?_⟩
  · unfold x509_checked_x509_serial_content_ok_p_typed
    by_cases h20 : n > 20
    · simp only [hsp, show ¬ (n < 1) by omega, h20, decide_true, Bool.or_true, Bool.true_or, ↓reduceDIte]
    · simp only [hsp, show ¬ (n < 1) by omega, h20, hb, decide_false, Bool.or_self,
                 Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  · subst hn; unfold x509_checked_x509_serial_content_ok_p_typed x509_checked_flag_set_p_typed
    simp only [hsp, hb, show ¬ ((1 : Int) < 1) by omega, show ¬ ((1 : Int) > 20) by omega,
               show ¬ ((0 : Int) ≥ 128) by omega, show ¬ ((2 : Int) = 1) by omega,
               decide_false, Bool.or_self, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  · unfold x509_checked_x509_serial_content_ok_p_typed
    simp only [hsp, hb0, show ¬ (n < 1) by omega, show ¬ (n > 20) by omega,
               show ¬ ((0 : Int) ≥ 128) by omega, show ¬ (n = 1) by omega,
               decide_false, Bool.or_self, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
               show ¬ (x509_checked_get_u8_typed buf (pos + 1) ≥ 128) by omega]
  · unfold x509_checked_x509_serial_content_ok_p_typed
    simp only [show ¬ (n < 1) by omega, show n > 20 by omega, decide_true, Bool.or_true, Bool.true_or, ↓reduceDIte]

/-- UNIVERSAL: RFC 5280 §4.1.2.5 Gregorian Leap-Year Calendar Exactness, Pre-2050
    `GeneralizedTime` Rejection (`-10`), and Inverted `notBefore > notAfter` Impossibility (`-10`)! -/
theorem x509_validity_inverted_and_calendar_universal :
    (∀ year : Int,
      x509_checked_x509_days_in_month_typed year 2 =
        if (Int.fmod year 4 = 0 ∧ Int.fmod year 100 ≠ 0) ∨ Int.fmod year 400 = 0 then 29 else 28) ∧
    (∀ year m : Int, (m < 1 ∨ m > 12) → x509_checked_x509_days_in_month_typed year m = 0) ∧
    (∀ (buf : List Int) (pos : Int),
      let cc := x509_checked_parse_2d_typed buf pos
      let yy := x509_checked_parse_2d_typed buf (pos + 2)
      cc * 100 + yy < 2050 →
      x509_checked_x509_parse_time_gen_typed buf pos 15 = -10) ∧
    (∀ nb_ts na_ts : Int, nb_ts > na_ts → x509_checked_x509_encode_validity_size_typed nb_ts na_ts = -10) ∧
    (∀ (buf : List Int) (cert_end ver ser_vp ser_end tsig_end iss_end val_vp val_end tbs_end max_exts : Int)
       (mt : List Int),
      16 ≤ aI64VecLenTyped mt →
      0 ≤ x509_checked_parse_time_tlv_typed buf val_vp val_end →
      0 ≤ x509_checked_parse_time_tlv_typed buf (x509_checked_time_tlv_next_typed buf val_vp) val_end →
      x509_checked_parse_time_tlv_typed buf val_vp val_end >
        x509_checked_parse_time_tlv_typed buf (x509_checked_time_tlv_next_typed buf val_vp) val_end →
      x509_checked_x509_meta_rc_typed
        (x509_checked_validate_tbs_tail_into_typed buf cert_end ver ser_vp ser_end tsig_end iss_end
          val_vp val_end tbs_end max_exts mt) = -10) := by
  refine ⟨fun year => ?_, fun year m hm => ?_, fun buf pos hlt => ?_, fun nb na hgt => ?_,
          fun buf ce ver sv se te ie vv ve tbe me mt hm hnb hna hinv => ?_⟩
  · unfold x509_checked_x509_days_in_month_typed
    simp only [show ¬ ((2 : Int) = 1) by omega, show ¬ ((2 : Int) = 3) by omega,
               show ¬ ((2 : Int) = 5) by omega, show ¬ ((2 : Int) = 7) by omega,
               show ¬ ((2 : Int) = 8) by omega, show ¬ ((2 : Int) = 10) by omega,
               show ¬ ((2 : Int) = 12) by omega, show ¬ ((2 : Int) = 4) by omega,
               show ¬ ((2 : Int) = 6) by omega, show ¬ ((2 : Int) = 9) by omega,
               show ¬ ((2 : Int) = 11) by omega, decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
    by_cases h4 : Int.fmod year 4 = 0 <;> by_cases h100 : Int.fmod year 100 = 0 <;>
      by_cases h400 : Int.fmod year 400 = 0 <;>
      simp only [ne_eq, h4, h100, h400, decide_true, decide_false, Bool.not_true, Bool.not_false,
                 Bool.and_true, Bool.and_false, Bool.true_and, Bool.false_and,
                 Bool.or_true, Bool.or_false, Bool.true_or, Bool.false_or, Bool.false_eq_true,
                 not_true_eq_false, not_false_eq_true, and_self, and_false, false_and,
                 or_self, or_true, true_or, false_or, ↓reduceDIte, ↓reduceIte]
  · unfold x509_checked_x509_days_in_month_typed
    simp only [show ¬ (m = 1) by omega, show ¬ (m = 3) by omega, show ¬ (m = 5) by omega,
               show ¬ (m = 7) by omega, show ¬ (m = 8) by omega, show ¬ (m = 10) by omega,
               show ¬ (m = 12) by omega, show ¬ (m = 4) by omega, show ¬ (m = 6) by omega,
               show ¬ (m = 9) by omega, show ¬ (m = 11) by omega, show ¬ (m = 2) by omega,
               decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
  · unfold x509_checked_x509_parse_time_gen_typed
    split
    · rfl
    · split
      · rfl
      · split
        · rfl
        · dsimp only
          split
          · rfl
          · simp only [hlt, ↓reduceDIte]
  · unfold x509_checked_x509_encode_validity_size_typed
    by_cases h1 : x509_checked_time_tlv_size_for_ts_typed nb < 0
    · simp only [h1, decide_true, Bool.true_or, ↓reduceDIte]
    · by_cases h2 : x509_checked_time_tlv_size_for_ts_typed na < 0
      · simp only [h1, h2, decide_true, Bool.or_true, Bool.true_or, ↓reduceDIte]
      · simp only [h1, h2, hgt, decide_true, Bool.or_true, ↓reduceDIte]
  · unfold x509_checked_validate_tbs_tail_into_typed
    simp only [show ¬ (x509_checked_parse_time_tlv_typed buf vv ve < 0) by omega,
               show ¬ (x509_checked_parse_time_tlv_typed buf (x509_checked_time_tlv_next_typed buf vv) ve < 0) by omega,
               hinv, decide_true, Bool.or_true, ↓reduceDIte]
    rw [meta_fail_rc mt hm (-10)]

/-- UNIVERSAL: Strict `BasicConstraints` (`2.5.29.19`) rules (`-12`):
    (1) `pathLenConstraint` without `cA = TRUE` ALWAYS returns `-12`;
    (2) Explicit `cA = FALSE` (`0x00`) or any non-`0xFF` BOOLEAN byte ALWAYS returns `-12`;
    (3) `pathLenConstraint > 64` or negative ALWAYS returns `-12`;
    (4) Encoder `x509-encode-basic-constraints-size` ALWAYS rejects `cA=FALSE` with `pathLen ≠ -1` and `pathLen ∉ [-1, 64]` with `-12`. -/
theorem x509_basic_constraints_rules_universal (buf : List Int) (pos end_ : Int) :
    (∀ (vp : Int),
      x509_checked_x509_der_read_tlv_typed buf pos end_ 48 (-12) = vp → 0 ≤ vp →
      vp + x509_checked_der_len_val_typed buf (pos + 1) = end_ → vp ≠ end_ →
      x509_checked_get_u8_typed buf vp ≠ 1 →
      x509_checked_x509_validate_basic_constraints_typed buf pos end_ = -12) ∧
    (∀ (vp bvp : Int),
      x509_checked_x509_der_read_tlv_typed buf pos end_ 48 (-12) = vp → 0 ≤ vp →
      vp + x509_checked_der_len_val_typed buf (pos + 1) = end_ → vp ≠ end_ →
      x509_checked_get_u8_typed buf vp = 1 →
      x509_checked_x509_der_read_len_typed buf (vp + 1) end_ = bvp → 0 ≤ bvp →
      x509_checked_get_u8_typed buf bvp ≠ 255 →
      x509_checked_x509_validate_basic_constraints_typed buf pos end_ = -12) ∧
    (∀ (vp bvp ivp : Int),
      x509_checked_x509_der_read_tlv_typed buf pos end_ 48 (-12) = vp → 0 ≤ vp →
      vp + x509_checked_der_len_val_typed buf (pos + 1) = end_ → vp ≠ end_ →
      x509_checked_get_u8_typed buf vp = 1 →
      x509_checked_x509_der_read_len_typed buf (vp + 1) end_ = bvp → 0 ≤ bvp →
      x509_checked_der_len_val_typed buf (vp + 1) = 1 →
      x509_checked_get_u8_typed buf bvp = 255 →
      bvp + 1 ≠ end_ →
      x509_checked_x509_der_read_tlv_typed buf (bvp + 1) end_ 2 (-12) = ivp → 0 ≤ ivp →
      x509_checked_der_len_val_typed buf (bvp + 1 + 1) = 1 →
      ivp + 1 = end_ →
      (x509_checked_get_u8_typed buf ivp < 0 ∨ x509_checked_get_u8_typed buf ivp > 64) →
      x509_checked_x509_validate_basic_constraints_typed buf pos end_ = -12) ∧
    (∀ pl : Int, pl ≠ -1 → x509_checked_x509_encode_basic_constraints_size_typed false pl = -12) ∧
    (∀ pl : Int, (pl < -1 ∨ pl > 64) → x509_checked_x509_encode_basic_constraints_size_typed true pl = -12) := by
  refine ⟨fun vp hvp hvp0 hse hne ht1 => ?_, fun vp bvp hvp hvp0 hse hne ht1 hbvp hbvp0 h255 => ?_,
          fun vp bvp ivp hvp hvp0 hse hne ht1 hbvp hbvp0 hbl h255 ha hivp hivp0 hil hie hpl => ?_,
          fun pl hne => ?_, fun pl hbad => ?_⟩
  · unfold x509_checked_x509_validate_basic_constraints_typed
    simp only [hvp, show ¬ (vp < 0) by omega, hse, hne, ht1, decide_true, decide_false,
               Bool.not_true, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
  · unfold x509_checked_x509_validate_basic_constraints_typed
    simp only [hvp, show ¬ (vp < 0) by omega, hse, hne, ht1, hbvp, show ¬ (bvp < 0) by omega, h255,
               decide_true, decide_false, Bool.not_true, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
    repeat (first | rfl | split)
  · unfold x509_checked_x509_validate_basic_constraints_typed
    simp only [hvp, show ¬ (vp < 0) by omega, hse, hne, ht1, hbvp, show ¬ (bvp < 0) by omega, hbl, h255,
               ha, hivp, show ¬ (ivp < 0) by omega, hil, hie, decide_true, Bool.not_true,
               Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
    have hnb : (decide (x509_checked_get_u8_typed buf ivp ≥ 0) && decide (x509_checked_get_u8_typed buf ivp ≤ 64)) = false := by
      rcases hpl with h | h
      · simp only [show ¬ (x509_checked_get_u8_typed buf ivp ≥ 0) by omega, decide_false, Bool.false_and]
      · simp only [show ¬ (x509_checked_get_u8_typed buf ivp ≤ 64) by omega, decide_false, Bool.and_false]
    simp only [hnb, Bool.false_eq_true, ↓reduceDIte]
  · unfold x509_checked_x509_encode_basic_constraints_size_typed
    simp only [Bool.not_false, hne, ↓reduceDIte]
  · unfold x509_checked_x509_encode_basic_constraints_size_typed
    have hnb : (decide (pl ≥ 0) && decide (pl ≤ 64)) = false := by
      rcases hbad with h | h
      · simp only [show ¬ (pl ≥ 0) by omega, decide_false, Bool.false_and]
      · simp only [show ¬ (pl ≤ 64) by omega, decide_false, Bool.and_false]
    simp only [Bool.not_true, Bool.false_eq_true, show ¬ (pl = -1) by omega, hnb, ↓reduceDIte]

/-- UNIVERSAL: RFC 5280 §4.2.1.3 / §4.2.1.9 CA & `KeyUsage` Coherence + X.690 §11.2.2 NamedBitList Canonicality (`-13`):
    (1) `keyCertSign` without `cA = TRUE` (`ca_state < 0`) ALWAYS fails closed with `-13`;
    (2) `pathLenConstraint` (`0 ≤ ca_state ≤ 64`) without `keyCertSign` ALWAYS fails closed with `-13`;
    (3) `x509-validate-key-usage` enforces `unused == ctz-byte(last)` (rejecting `03 02 00 80`, `03 02 05 80`, `03 03 00 80 80`)
        AND RFC 5280 bits `0..8` ONLY (`b2 == 128` when `vl == 3`, rejecting bits `9..15` such as `03 03 00 00 01`) with `-13`;
    (4) `x509-encode-key-usage-size` accepts ONLY multiples of `128` in `128..65408` (exact decode <-> encode bijection!). -/
theorem x509_key_cert_sign_without_ca_universal :
    (∀ (ca_state ext_cnt ku_bits : Int) (sc bc : Bool),
      ca_state < 0 →
      Int.fmod (Int.fdiv ku_bits 1024) 2 = 1 →
      x509_checked_pack_ext_summary_typed ca_state ext_cnt ku_bits sc bc = -13) ∧
    (∀ (ca_state ext_cnt ku_bits : Int) (sc : Bool),
      Int.fmod (Int.fdiv ku_bits 1024) 2 = 1 →
      x509_checked_pack_ext_summary_typed ca_state ext_cnt ku_bits sc false = -13) ∧
    (∀ (ca_state ext_cnt ku_bits : Int) (sc bc : Bool),
      0 ≤ ca_state → ca_state ≤ 64 →
      Int.fmod (Int.fdiv ku_bits 1024) 2 ≠ 1 →
      x509_checked_pack_ext_summary_typed ca_state ext_cnt ku_bits sc bc = -13) ∧
    (∀ (buf : List Int) (pos end_ vp : Int),
      x509_checked_x509_der_read_tlv_typed buf pos end_ 3 (-13) = vp → 0 ≤ vp →
      x509_checked_der_len_val_typed buf (pos + 1) = 2 →
      vp + 2 = end_ →
      (x509_checked_get_u8_typed buf (vp + 1) ≤ 0 ∨
       x509_checked_get_u8_typed buf vp ≠ x509_checked_ctz_byte_typed (x509_checked_get_u8_typed buf (vp + 1))) →
      x509_checked_x509_validate_key_usage_typed buf pos end_ = -13) ∧
    (∀ (buf : List Int) (pos end_ vp : Int),
      x509_checked_x509_der_read_tlv_typed buf pos end_ 3 (-13) = vp → 0 ≤ vp →
      x509_checked_der_len_val_typed buf (pos + 1) = 3 →
      vp + 3 = end_ →
      (x509_checked_get_u8_typed buf (vp + 2) ≠ 128 ∨
       x509_checked_get_u8_typed buf vp ≠ 7) →
      x509_checked_x509_validate_key_usage_typed buf pos end_ = -13) ∧
    (∀ ku : Int, (ku < 128 ∨ ku > 65408 ∨ Int.fmod ku 128 ≠ 0) →
      x509_checked_x509_encode_key_usage_size_typed ku = -13) ∧
    (∀ (buf : List Int) (ovp ovl vvp ve ca ku : Int) (sc : Bool),
      x509_checked_oid_is_2_5_29_p_typed buf ovp ovl 19 = true →
      0 ≤ x509_checked_x509_validate_basic_constraints_typed buf vvp ve →
      x509_checked_validate_one_ext_payload_typed buf ovp ovl vvp ve false ca ku sc false =
        x509_checked_pack_ext_step_typed
          (x509_checked_x509_validate_basic_constraints_typed buf vvp ve) ku sc false) ∧
    (∀ (buf : List Int) (p end_ es ec me ca ku pr : Int) (sc bc : Bool) (rem : Int)
      (hrem : rem ≥ 0),
      p ≠ end_ → 0 < rem → ec < me →
      x509_checked_validate_ext_step_typed buf p end_ es ec ca ku sc bc = pr →
      0 ≤ pr → pr < 16777216 →
      x509_checked_ext_next_pos_typed buf p end_ = end_ →
      Int.fmod (Int.fdiv
        (Int.fmod (Int.fmod (Int.fmod pr 16777216) 8388608) 65536) 1024) 2 = 1 →
      x509_checked_validate_exts_loop_typed buf p end_ es ec me ca ku sc bc rem hrem = -13) ∧
    (x509_checked_validate_exts_loop_typed
       [48, 12, 6, 3, 85, 29, 19, 4, 5, 48, 3, 1, 1, 255,
        48, 14, 6, 3, 85, 29, 15, 1, 1, 255, 4, 4, 3, 2, 2, 4]
       0 30 0 0 8 (-1) 0 false false 9 (by omega) = -13 ∧
     x509_checked_validate_exts_loop_typed
       [48, 14, 6, 3, 85, 29, 15, 1, 1, 255, 4, 4, 3, 2, 2, 4,
        48, 12, 6, 3, 85, 29, 19, 4, 5, 48, 3, 1, 1, 255]
       0 30 0 0 8 (-1) 0 false false 9 (by omega) = -13) := by
  refine ⟨fun ca ec ku sc bc hca hkcs => ?_,
          fun ca ec ku sc hkcs => ?_,
          fun ca ec ku sc bc hca0 hca64 hnokcs => ?_,
          fun buf pos end_ vp hvp hvp0 hvl hbe hbad => ?_,
          fun buf pos end_ vp hvp hvp0 hvl hbe hbad => ?_,
          fun ku hbad => ?_,
          fun buf ovp ovl vvp ve ca ku sc h19 hbcr => ?_,
          fun buf p end_ es ec me ca ku pr sc bc rem hrem
              hne hpos hlt hpr hpr0 hprhi hnxt hkcs => ?_,
          ?_⟩
  · unfold x509_checked_pack_ext_summary_typed
    simp only [hkcs, hca, decide_true, Bool.and_self, ↓reduceDIte]
  · unfold x509_checked_pack_ext_summary_typed
    by_cases hca : ca < 0
    · simp only [hkcs, hca, decide_true, Bool.and_self, ↓reduceDIte]
    · simp only [hkcs, hca, decide_true, decide_false, Bool.and_false, Bool.not_false,
                 Bool.and_self, Bool.false_eq_true, ↓reduceDIte]
  · unfold x509_checked_pack_ext_summary_typed
    simp only [hnokcs, show ¬ (ca < 0) by omega, hca0, hca64, decide_true, decide_false,
               Bool.not_false, Bool.and_false, Bool.false_and, Bool.and_self,
               Bool.false_eq_true, ↓reduceDIte]
  · unfold x509_checked_x509_validate_key_usage_typed
    simp only [hvp, show ¬ (vp < 0) by omega, hvl, hbe, ↓reduceDIte]
    rcases hbad with h0 | hctz
    · simp only [show ¬ (x509_checked_get_u8_typed buf (vp + 1) > 0) by omega, decide_false, Bool.false_and,
                 Bool.false_eq_true, ↓reduceDIte]; repeat (first | rfl | split)
    · simp only [hctz, decide_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]; repeat (first | rfl | split)
  · unfold x509_checked_x509_validate_key_usage_typed
    simp only [hvp, show ¬ (vp < 0) by omega, hvl, hbe, show (3 : Int) ≠ 2 by omega, ↓reduceDIte]
    rcases hbad with hb2 | hu
    · simp only [hb2, decide_false, Bool.false_and, Bool.false_eq_true, ↓reduceDIte]; repeat (first | rfl | split)
    · by_cases hb2 : x509_checked_get_u8_typed buf (vp + 2) = 128
      · have hctz128 : x509_checked_ctz_byte_typed 128 = 7 := by decide
        simp only [hb2, hctz128, hu, decide_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]
        repeat (first | rfl | split)
      · simp only [hb2, decide_false, Bool.false_and, Bool.false_eq_true, ↓reduceDIte]; repeat (first | rfl | split)
  · unfold x509_checked_x509_encode_key_usage_size_typed
    rcases hbad with h | h | h
    · simp only [h, decide_true, Bool.true_or, ↓reduceDIte]
    · simp only [h, decide_true, Bool.or_true, Bool.true_or, ↓reduceDIte]
    · simp only [h, decide_false, Bool.not_false, Bool.or_true, ↓reduceDIte]
  · unfold x509_checked_validate_one_ext_payload_typed
    have hnb : ¬ (x509_checked_x509_validate_basic_constraints_typed buf vvp ve < 0) := by
      omega
    simp only [h19, hnb, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
  · conv => lhs; unfold x509_checked_validate_exts_loop_typed
    have hdiv0 : Int.fdiv pr 16777216 = 0 := by
      rw [Int.fdiv_eq_ediv]; omega
    simp only [hne, show ¬ (rem ≤ 0) by omega, show ¬ (ec ≥ me) by omega,
               hpr, show ¬ (pr < 0) by omega, hdiv0,
               show ¬ ((0 : Int) = 1) by omega, decide_false, hnxt, ↓reduceDIte]
    conv => lhs; unfold x509_checked_validate_exts_loop_typed
    simp only [↓reduceDIte]
    unfold x509_checked_pack_ext_summary_typed
    simp only [hkcs, decide_true, Bool.not_false, Bool.and_self,
               ↓reduceDIte, dite_eq_ite, ite_self]
  · simp only [eval_validate_exts_loop_eq]; decide

/-- UNIVERSAL: Fail-Closed Critical Extension Gate (`-14`), `ExtKeyUsage` (`-12`) &
    RFC 5280 §4.1 Non-Critical Unknown Extension DER Framing (`validate-ext-der-tlv`):
    (1) Exact characterization of the ONLY 4 validated RFC 5280 `2.5.29.{15, 17, 19, 37}` OIDs;
    (2) Unparsed extensions ALWAYS fail closed with `-14` when `critical = true`;
    (3) Empty `ExtKeyUsage` (`30 00`) ALWAYS fails closed with `-12`;
    (4) Non-critical unknown `extnValue` ALWAYS rejects empty (`pos ≥ end`), invalid DER tags,
        non-canonical DER lengths (`-2`/`-3`), trailing garbage (`ivp + ivl ≠ end`), and
        invalid primitive DER content via `validate-ext-der-tlv`! -/
theorem x509_unknown_critical_ext_universal :
    (∀ (buf : List Int) (pos n : Int),
      x509_checked_x509_known_crit_oid_p_typed buf pos n = true ↔
        n = 3 ∧ x509_checked_check_span_typed (aU8VecLenTyped buf) pos 3 = true ∧
        x509_checked_get_u8_typed buf pos = 85 ∧
        x509_checked_get_u8_typed buf (pos + 1) = 29 ∧
        (x509_checked_get_u8_typed buf (pos + 2) = 15 ∨
         x509_checked_get_u8_typed buf (pos + 2) = 17 ∨
         x509_checked_get_u8_typed buf (pos + 2) = 19 ∨
         x509_checked_get_u8_typed buf (pos + 2) = 37)) ∧
    (∀ (buf : List Int) (ovp ovl vvp ve ca_state ku_bits : Int) (sc bc : Bool),
      x509_checked_x509_known_crit_oid_p_typed buf ovp ovl = false →
      x509_checked_validate_one_ext_payload_typed buf ovp ovl vvp ve true
        ca_state ku_bits sc bc = -14) ∧
    (∀ (buf : List Int) (pos end_ vp : Int),
      x509_checked_x509_der_read_tlv_typed buf pos end_ 48 (-12) = vp → 0 ≤ vp →
      vp + x509_checked_der_len_val_typed buf (pos + 1) = end_ → vp ≥ end_ →
      x509_checked_x509_validate_eku_typed buf pos end_ = -12) ∧
    (∀ (buf : List Int) (pos end_ : Int),
      (pos < 0 ∨ pos ≥ end_ ∨ end_ > aU8VecLenTyped buf ∨
       x509_checked_der_tag_valid_p_typed (x509_checked_get_u8_typed buf pos) = false) →
      x509_checked_validate_ext_der_tlv_typed buf pos end_ = -12) ∧
    (∀ (buf : List Int) (pos end_ ivp : Int),
      0 ≤ pos → pos < end_ → end_ ≤ aU8VecLenTyped buf →
      x509_checked_der_tag_valid_p_typed (x509_checked_get_u8_typed buf pos) = true →
      x509_checked_x509_der_read_len_typed buf (pos + 1) end_ = ivp → ivp < 0 →
      x509_checked_validate_ext_der_tlv_typed buf pos end_ = ivp) ∧
    (∀ (buf : List Int) (pos end_ ivp : Int),
      0 ≤ pos → pos < end_ → end_ ≤ aU8VecLenTyped buf →
      x509_checked_der_tag_valid_p_typed (x509_checked_get_u8_typed buf pos) = true →
      x509_checked_x509_der_read_len_typed buf (pos + 1) end_ = ivp → 0 ≤ ivp →
      (ivp + x509_checked_der_len_val_typed buf (pos + 1) ≠ end_ ∨
       (x509_checked_der_constructed_tag_p_typed (x509_checked_get_u8_typed buf pos) = false ∧
        x509_checked_der_prim_val_ok_p_typed buf (x509_checked_get_u8_typed buf pos)
          ivp (x509_checked_der_len_val_typed buf (pos + 1)) = false)) →
      x509_checked_validate_ext_der_tlv_typed buf pos end_ = -12) ∧
    (∀ (buf : List Int) (ovp ovl vvp ve ca_state ku_bits : Int) (sc bc : Bool),
      x509_checked_oid_is_2_5_29_p_typed buf ovp ovl 19 = false →
      x509_checked_oid_is_2_5_29_p_typed buf ovp ovl 15 = false →
      x509_checked_oid_is_2_5_29_p_typed buf ovp ovl 17 = false →
      x509_checked_oid_is_2_5_29_p_typed buf ovp ovl 37 = false →
      x509_checked_validate_ext_der_tlv_typed buf vvp ve < 0 →
      x509_checked_validate_one_ext_payload_typed buf ovp ovl vvp ve false
        ca_state ku_bits sc bc =
        x509_checked_validate_ext_der_tlv_typed buf vvp ve) := by
  refine ⟨fun buf pos n => ?_, fun buf ovp ovl vvp ve ca ku sc bc hunk => ?_,
          fun buf pos end_ vp hvp hvp0 hse hemp => ?_,
          fun buf pos end_ hbad => ?_,
          fun buf pos end_ ivp h0 hlt hle htv hivp hivpn => ?_,
          fun buf pos end_ ivp h0 hlt hle htv hivp hivp0 hbad => ?_,
          fun buf ovp ovl vvp ve ca ku sc bc h19 h15 h17 h37 hur => ?_⟩
  · unfold x509_checked_x509_known_crit_oid_p_typed
    by_cases h1 : n = 3
    · by_cases h2 : x509_checked_check_span_typed (aU8VecLenTyped buf) pos 3 = true
      · by_cases h3 : x509_checked_get_u8_typed buf pos = 85
        · by_cases h4 : x509_checked_get_u8_typed buf (pos + 1) = 29
          · simp only [h1, h2, h3, h4, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, true_and]
            generalize x509_checked_get_u8_typed buf (pos + 2) = x
            by_cases c15 : x = 15; · subst c15; decide
            by_cases c17 : x = 17; · subst c17; decide
            by_cases c19 : x = 19; · subst c19; decide
            by_cases c37 : x = 37; · subst c37; decide
            simp only [c15, c17, c19, c37, ↓reduceDIte, or_self, Bool.false_eq_true]
          · simp only [h1, h2, h3, h4, decide_true, decide_false, Bool.not_true, Bool.not_false,
                       Bool.false_eq_true, ↓reduceDIte, false_and, and_false]
        · simp only [h1, h2, h3, decide_true, decide_false, Bool.not_true, Bool.not_false,
                     Bool.false_eq_true, ↓reduceDIte, false_and, and_false]
      · have h2f : x509_checked_check_span_typed (aU8VecLenTyped buf) pos 3 = false := by
          cases h : x509_checked_check_span_typed (aU8VecLenTyped buf) pos 3
          · rfl
          · exact absurd h h2
        simp only [h1, h2f, decide_true, Bool.not_true, Bool.not_false, Bool.false_eq_true, ↓reduceDIte, false_and, and_false]
    · simp only [h1, decide_false, Bool.not_false, Bool.false_eq_true, ↓reduceDIte, false_and]
  · unfold x509_checked_validate_one_ext_payload_typed
    simp only [hunk, Bool.not_false, ↓reduceDIte]
  · unfold x509_checked_x509_validate_eku_typed
    simp only [hvp, show ¬ (vp < 0) by omega, hse, hemp, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  · unfold x509_checked_validate_ext_der_tlv_typed
    rcases hbad with h | h | h | h
    · simp only [h, decide_true, Bool.true_or, ↓reduceDIte]
    · simp only [h, decide_true, Bool.or_true, Bool.true_or, ↓reduceDIte]
    · simp only [h, decide_true, Bool.or_true, ↓reduceDIte]
    · by_cases hb : (((decide (pos < 0) || decide (pos ≥ end_)) ||
                      decide (end_ > aU8VecLenTyped buf)) = true)
      · simp only [hb, ↓reduceDIte]
      · simp only [hb, h, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
  · unfold x509_checked_validate_ext_der_tlv_typed
    simp only [show ¬ (pos < 0) by omega, show ¬ (pos ≥ end_) by omega,
               show ¬ (end_ > aU8VecLenTyped buf) by omega, htv, hivp, hivpn,
               decide_false, Bool.or_self, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  · unfold x509_checked_validate_ext_der_tlv_typed
    simp only [show ¬ (pos < 0) by omega, show ¬ (pos ≥ end_) by omega,
               show ¬ (end_ > aU8VecLenTyped buf) by omega, htv, hivp,
               show ¬ (ivp < 0) by omega, decide_false, Bool.or_self,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rcases hbad with htr | ⟨hnc, hpf⟩
    · simp only [htr, decide_false, Bool.not_false, ↓reduceDIte]
    · by_cases heq : ivp + x509_checked_der_len_val_typed buf (pos + 1) = end_
      · simp only [heq, hnc, hpf, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      · simp only [heq, decide_false, Bool.not_false, ↓reduceDIte]
  · unfold x509_checked_validate_one_ext_payload_typed
    simp only [h19, h15, h17, h37, hur, Bool.false_eq_true, ↓reduceDIte]

private theorem san_dns_ok_false_of_bad_char_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ idx : Int),
      i ≤ idx → idx < end_ → idx - i < ↑k →
      x509_checked_san_dns_char_p_typed (x509_checked_get_u8_typed buf idx) = false →
      eval_san_dns_ok_loop buf i end_ k = false := by
  induction k with
  | zero => intro buf i end_ idx hi _ hlt _; omega
  | succ m ih =>
    intro buf i end_ idx hi hend hlt hbad; unfold eval_san_dns_ok_loop
    simp only [show ¬ (i ≥ end_) by omega, ↓reduceIte]
    by_cases heq : i = idx
    · subst heq; simp only [hbad, Bool.false_eq_true, ↓reduceIte]
    · split
      · exact ih buf (i + 1) end_ idx (by omega) hend (by omega) hbad
      · rfl

/-- UNIVERSAL: Anti-CVE-2009-2408 `SubjectAltName` Exact DER `GeneralName` Tag Whitelist,
    `rfc822`/`dNS`/`URI` NUL/CTL Impossibility, `iPAddress` `{4, 16}` & Deep Constructed
    `0xA0`/`0xA3`/`0xA4`/`0xA5` Structural Validation (`-15`):
    (1) `san-tag-valid?` accepts STRICTLY `{129, 130, 134, 135, 136, 160, 163, 164, 165}` --
        `0xA2` (`162`), `0xA7` (`167`), `0x80`/`0x83`/`0x84`/`0x85`, `0xA1`/`0xA6`/`0xA8` ALWAYS fail `-15`!
    (2) ANY `rfc822Name` (`129`), `dNSName` (`130`), or `URI` (`134`) containing NUL (`0x00`),
        CTL/SP (`≤ 0x20`), or DEL/non-ASCII (`≥ 0x7F`) at ANY position ALWAYS fails closed with `-15`;
    (3) ANY `iPAddress [7]` (`0x87`) with length `∉ {4, 16}` ALWAYS fails closed with `-15`;
    (4) Encoder `x509-encode-san-dns-check` ALWAYS rejects NUL at ANY position with `-15`;
    (5) Deep structural checks on `0xA4` (`directoryName` via `validate-name`), `0xA0` (`otherName`
        OID + `[0]` EXPLICIT), `0xA5` (`ediPartyName` optional `[0]` + mandatory `[1]` DirectoryString),
        and `0xA3` (`x400Address` bounded-depth canonical DER TLVs) reject malformed/BER payloads! -/
theorem x509_san_nul_cve_2009_2408_and_ip_universal :
    (∀ tag : Int,
      x509_checked_san_tag_valid_p_typed tag = true ↔
        tag = 129 ∨ tag = 130 ∨ tag = 134 ∨ tag = 135 ∨ tag = 136 ∨
        tag = 160 ∨ tag = 163 ∨ tag = 164 ∨ tag = 165) ∧
    (∀ (buf : List Int) (p end_ rem : Int) (hrem : rem ≥ 0),
      p ≠ end_ → 0 < rem →
      (x509_checked_get_u8_typed buf p = 162 ∨ x509_checked_get_u8_typed buf p = 167 ∨
       x509_checked_san_tag_valid_p_typed (x509_checked_get_u8_typed buf p) = false) →
      x509_checked_san_loop_typed buf p end_ rem hrem = -15) ∧
    (∀ (buf : List Int) (i end_ idx : Int) (hi : i ≤ idx) (hend : idx < end_),
      (x509_checked_get_u8_typed buf idx = 0 ∨ x509_checked_get_u8_typed buf idx < 33 ∨ x509_checked_get_u8_typed buf idx > 126) →
      x509_checked_san_dns_ok_loop_typed buf i end_ (end_ - i) (by omega) = false) ∧
    (∀ (buf : List Int) (p end_ rem gvp : Int) (hrem : rem ≥ 0),
      p ≠ end_ → 0 < rem →
      (x509_checked_get_u8_typed buf p = 129 ∨ x509_checked_get_u8_typed buf p = 130 ∨ x509_checked_get_u8_typed buf p = 134) →
      x509_checked_x509_der_read_len_typed buf (p + 1) end_ = gvp → 0 ≤ gvp →
      (x509_checked_der_len_val_typed buf (p + 1) ≤ 0 ∨
       ∃ idx : Int, gvp ≤ idx ∧ idx < gvp + x509_checked_der_len_val_typed buf (p + 1) ∧
         (x509_checked_get_u8_typed buf idx = 0 ∨ x509_checked_get_u8_typed buf idx < 33 ∨ x509_checked_get_u8_typed buf idx > 126)) →
      x509_checked_san_loop_typed buf p end_ rem hrem = -15) ∧
    (∀ (buf : List Int) (p end_ rem gvp : Int) (hrem : rem ≥ 0),
      p ≠ end_ → 0 < rem →
      x509_checked_get_u8_typed buf p = 135 →
      x509_checked_x509_der_read_len_typed buf (p + 1) end_ = gvp → 0 ≤ gvp →
      x509_checked_der_len_val_typed buf (p + 1) ≠ 4 →
      x509_checked_der_len_val_typed buf (p + 1) ≠ 16 →
      x509_checked_san_loop_typed buf p end_ rem hrem = -15) ∧
    (∀ (dns : List Int) (pos n dst_len dst_off idx : Int),
      x509_checked_check_span_typed (aU8VecLenTyped dns) pos n = true →
      0 ≤ dst_len → 0 ≤ dst_off → dst_off ≤ dst_len →
      pos ≤ idx → idx < pos + n →
      x509_checked_get_u8_typed dns idx = 0 →
      x509_checked_x509_encode_san_dns_check_typed dns pos n dst_len dst_off = -15) ∧
    (∀ (buf : List Int) (gvp gvl ge : Int),
      x509_checked_validate_name_typed buf gvp ge false ≠ ge →
      x509_checked_validate_san_entry_typed buf 164 gvp gvl ge = -15) ∧
    (∀ (buf : List Int) (pos end_ ovp : Int),
      x509_checked_x509_der_read_tlv_typed buf pos end_ 6 (-15) = ovp → 0 ≤ ovp →
      ovp + x509_checked_der_len_val_typed buf (pos + 1) = end_ →
      x509_checked_validate_san_othername_typed buf pos end_ = -15) ∧
    (∀ (buf : List Int) (gvp gvl ge : Int),
      x509_checked_validate_san_entry_typed buf 165 gvp gvl ge =
        x509_checked_validate_san_ediparty_typed buf gvp ge) ∧
    (∀ (buf : List Int) (pos end_ : Int),
      pos = end_ →
      x509_checked_validate_san_ediparty_typed buf pos end_ = -15) ∧
    (∀ (buf : List Int) (p cur d e1 e2 e3 e4 err rem vp : Int) (hrem : rem ≥ 0),
      p ≠ cur → 0 < rem →
      x509_checked_der_tag_valid_p_typed (x509_checked_get_u8_typed buf p) = true →
      x509_checked_x509_der_read_len_typed buf (p + 1) cur = vp → 0 ≤ vp →
      x509_checked_der_constructed_tag_p_typed (x509_checked_get_u8_typed buf p) = true →
      4 ≤ d →
      x509_checked_der_canon_tlvs_loop_typed buf p cur d e1 e2 e3 e4 err rem hrem = err) ∧
    (∀ (buf : List Int) (p cur d e1 e2 e3 e4 err rem vp : Int) (hrem : rem ≥ 0),
      p ≠ cur → (hpos : 0 < rem) →
      x509_checked_der_tag_valid_p_typed (x509_checked_get_u8_typed buf p) = true →
      x509_checked_x509_der_read_len_typed buf (p + 1) cur = vp → 0 ≤ vp →
      x509_checked_der_constructed_tag_p_typed (x509_checked_get_u8_typed buf p) = true →
      d < 4 → 0 < x509_checked_der_len_val_typed buf (p + 1) →
      x509_checked_der_canon_tlvs_loop_typed buf p cur d e1 e2 e3 e4 err rem hrem =
        x509_checked_der_canon_tlvs_loop_typed buf vp (vp + x509_checked_der_len_val_typed buf (p + 1))
          (d + 1) cur e1 e2 e3 err (rem - 1) (by omega)) ∧
    (∀ (buf : List Int) (vp : Int),
      x509_checked_get_u8_typed buf vp ≠ 0 →
      x509_checked_get_u8_typed buf vp ≠ 255 →
      x509_checked_der_prim_val_ok_p_typed buf 1 vp 1 = false) ∧
    (∀ (buf : List Int) (vp vl idx : Int),
      0 ≤ vl → vp ≤ idx → idx < vp + vl →
      (x509_checked_get_u8_typed buf idx = 64 ∨ x509_checked_get_u8_typed buf idx < 32) →
      x509_checked_der_prim_val_ok_p_typed buf 19 vp vl = false) ∧
    (x509_checked_x509_validate_san_typed [48, 4, 164, 2, 5, 0] 0 6 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 6, 164, 4, 48, 2, 49, 128] 0 8 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 4, 160, 2, 5, 0] 0 6 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 6, 160, 4, 48, 2, 0, 0] 0 8 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 7, 160, 5, 6, 3, 85, 4, 3] 0 9 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 10, 160, 8, 6, 1, 42, 160, 3, 1, 1, 1] 0 12 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 5, 165, 3, 1, 1, 0] 0 7 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 7, 165, 5, 161, 3, 19, 1, 64] 0 9 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 8, 165, 6, 160, 4, 12, 2, 111, 107] 0 10 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 8, 163, 6, 48, 4, 48, 2, 0, 0] 0 10 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 8, 163, 6, 48, 4, 48, 128, 0, 0] 0 10 = -3 ∧
     x509_checked_x509_validate_san_typed [48, 12, 163, 10, 48, 8, 48, 6, 48, 4, 48, 2, 48, 0] 0 14 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 7, 165, 5, 161, 3, 20, 1, 255] 0 9 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 7, 165, 5, 161, 3, 20, 1, 161] 0 9 = 0 ∧
     x509_checked_x509_validate_san_typed [48, 8, 165, 6, 161, 4, 30, 2, 216, 0] 0 10 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 8, 165, 6, 161, 4, 30, 2, 0, 233] 0 10 = 0 ∧
     x509_checked_x509_validate_san_typed [48, 10, 165, 8, 161, 6, 28, 4, 0, 17, 0, 0] 0 12 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 10, 165, 8, 161, 6, 28, 4, 0, 0, 216, 0] 0 12 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 10, 165, 8, 161, 6, 28, 4, 0, 1, 246, 0] 0 12 = 0 ∧
     x509_checked_x509_validate_san_typed [48, 9, 160, 7, 6, 1, 42, 160, 2, 15, 0] 0 11 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 9, 160, 7, 6, 1, 42, 160, 2, 10, 0] 0 11 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 10, 160, 8, 6, 1, 42, 160, 3, 10, 1, 0] 0 12 = 0 ∧
     x509_checked_x509_validate_san_typed [48, 10, 160, 8, 6, 1, 42, 160, 3, 18, 1, 65] 0 12 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 11, 160, 9, 6, 1, 42, 160, 4, 18, 2, 49, 32] 0 13 = 0 ∧
     x509_checked_x509_validate_san_typed [48, 7, 165, 5, 161, 3, 20, 1, 193] 0 9 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 7, 165, 5, 161, 3, 20, 1, 35] 0 9 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 8, 165, 6, 161, 4, 20, 2, 193, 97] 0 10 = 0 ∧
     x509_checked_x509_validate_san_typed [48, 11, 160, 9, 6, 1, 42, 160, 4, 13, 2, 128, 1] 0 13 = -15 ∧
     x509_checked_x509_validate_san_typed [48, 11, 160, 9, 6, 1, 42, 160, 4, 13, 2, 1, 2] 0 13 = 0 ∧
     x509_checked_x509_validate_san_typed [48, 24, 160, 22, 6, 1, 42, 160, 17, 24, 15, 50, 48, 50, 52, 48, 50, 50, 57, 48, 48, 48, 48, 48, 48, 90] 0 26 = 0) := by
  have hchar_false : ∀ x : Int, (x = 0 ∨ x < 33 ∨ x > 126) → x509_checked_san_dns_char_p_typed x = false := by
    intro x hx; unfold x509_checked_san_dns_char_p_typed
    have : x < 33 ∨ x > 126 := by omega
    rcases this with h | h
    · simp only [show ¬ (x ≥ 33) by omega, decide_false, Bool.false_and]
    · simp only [show ¬ (x ≤ 126) by omega, decide_false, Bool.and_false]
  have hstr_bad : ∀ (k : Nat) (buf : List Int) (tag i end_ idx : Int),
      i ≤ idx → idx < end_ → idx - i < ↑k →
      x509_checked_str_byte_ok_p_typed tag (x509_checked_get_u8_typed buf idx) = false →
      eval_str_bytes_ok_loop buf tag i end_ k = false := by
    intro k; induction k with
    | zero => intro buf tag i end_ idx hi _ hlt _; omega
    | succ m ih =>
      intro buf tag i end_ idx hi hend hlt hbad; unfold eval_str_bytes_ok_loop
      simp only [show ¬ (i ≥ end_) by omega, ↓reduceIte]
      by_cases heq : i = idx
      · subst heq; simp only [hbad, Bool.false_eq_true, ↓reduceIte]
      · split
        · exact ih buf tag (i + 1) end_ idx (by omega) hend (by omega) hbad
        · rfl
  refine ⟨fun tag => ?_, fun buf p end_ rem hrem hne hpos hbadt => ?_,
          fun buf i end_ idx hi hend hbad => ?_,
          fun buf p end_ rem gvp hrem hne hpos ht hgvp hgvp0 hcond => ?_,
          fun buf p end_ rem gvp hrem hne hpos ht hgvp hgvp0 h4 h16 => ?_,
          fun dns pos n dl doff idx hsp hdl hdo hle hi hend hnul => ?_,
          fun buf gvp gvl ge hne => ?_,
          fun buf pos end_ ovp hovp hovp0 hoe => ?_,
          fun buf gvp gvl ge => ?_,
          fun buf pos end_ heq => ?_,
          fun buf p cur d e1 e2 e3 e4 err rem vp hrem hne hpos htv hvp hvp0 hcon hd => ?_,
          fun buf p cur d e1 e2 e3 e4 err rem vp hrem hne hpos htv hvp hvp0 hcon hd hvl => ?_,
          fun buf vp hb0 hb255 => ?_,
          fun buf vp vl idx hvl hi hend hbad => ?_, ?_⟩
  · unfold x509_checked_san_tag_valid_p_typed
    simp only [Bool.or_eq_true, decide_eq_true_eq, or_assoc]
  · rw [eval_san_loop_eq]
    obtain ⟨m, hm⟩ : ∃ m : Nat, rem.toNat = m + 1 := ⟨rem.toNat - 1, by omega⟩
    rw [hm]; unfold eval_san_loop eval_san_step
    have htf : x509_checked_san_tag_valid_p_typed (x509_checked_get_u8_typed buf p) = false := by
      rcases hbadt with h | h | h
      · rw [h]; decide
      · rw [h]; decide
      · exact h
    simp only [hne, htf, Bool.not_false, show (-15 : Int) < 0 by omega, ↓reduceIte]
  · rw [eval_san_dns_ok_loop_eq]
    exact san_dns_ok_false_of_bad_char_nat (end_ - i).toNat buf i end_ idx hi hend (by omega) (hchar_false _ hbad)
  · rw [eval_san_loop_eq]
    obtain ⟨m, hm⟩ : ∃ m : Nat, rem.toNat = m + 1 := ⟨rem.toNat - 1, by omega⟩
    rw [hm]; unfold eval_san_loop eval_san_step eval_validate_san_entry
    have htv : x509_checked_san_tag_valid_p_typed (x509_checked_get_u8_typed buf p) = true := by
      rcases ht with h | h | h <;> (rw [h]; decide)
    have hstr : x509_checked_san_str_tag_p_typed (x509_checked_get_u8_typed buf p) = true := by
      rcases ht with h | h | h <;> (rw [h]; decide)
    simp only [hne, htv, hstr, Bool.not_true, Bool.false_eq_true, hgvp, show ¬ (gvp < 0) by omega, ↓reduceIte]
    rcases hcond with hle0 | ⟨idx, h1, h2, hb⟩
    · by_cases hge0 : x509_checked_der_len_val_typed buf (p + 1) ≥ 0
      · have hlenf : x509_checked_san_dns_len_ok_p_typed (x509_checked_der_len_val_typed buf (p + 1)) = false := by
          unfold x509_checked_san_dns_len_ok_p_typed
          simp only [show ¬ (x509_checked_der_len_val_typed buf (p + 1) > 0) by omega, decide_false]
        simp only [hge0, hlenf, Bool.false_eq_true, show (-15 : Int) < 0 by omega, ↓reduceIte]
      · simp only [hge0, Bool.false_eq_true, show (-15 : Int) < 0 by omega, ↓reduceIte]
    · by_cases hge0 : x509_checked_der_len_val_typed buf (p + 1) ≥ 0
      · by_cases hlo : x509_checked_san_dns_len_ok_p_typed (x509_checked_der_len_val_typed buf (p + 1)) = true
        · simp only [hge0, hlo, ↓reduceIte]
          have hf := san_dns_ok_false_of_bad_char_nat (x509_checked_der_len_val_typed buf (p + 1)).toNat
                       buf gvp (gvp + x509_checked_der_len_val_typed buf (p + 1)) idx h1 h2 (by omega) (hchar_false _ hb)
          simp only [hf, Bool.false_eq_true, show (-15 : Int) < 0 by omega, ↓reduceIte]
        · simp only [hge0, hlo, Bool.false_eq_true, show (-15 : Int) < 0 by omega, ↓reduceIte]
      · simp only [hge0, Bool.false_eq_true, show (-15 : Int) < 0 by omega, ↓reduceIte]
  · rw [eval_san_loop_eq]
    obtain ⟨m, hm⟩ : ∃ m : Nat, rem.toNat = m + 1 := ⟨rem.toNat - 1, by omega⟩
    rw [hm]; unfold eval_san_loop eval_san_step eval_validate_san_entry
    have hipf : x509_checked_san_ip_len_ok_p_typed (x509_checked_der_len_val_typed buf (p + 1)) = false := by
      unfold x509_checked_san_ip_len_ok_p_typed; simp only [h4, h16, decide_false, Bool.or_self]
    simp only [hne, ht, show x509_checked_san_tag_valid_p_typed 135 = true by decide,
               show x509_checked_san_str_tag_p_typed 135 = false by decide,
               Bool.not_true, Bool.false_eq_true, hgvp, show ¬ (gvp < 0) by omega,
               hipf, show (-15 : Int) < 0 by omega, ↓reduceIte]
  · unfold x509_checked_x509_encode_san_dns_check_typed
    simp only [hsp, Bool.not_true, show ¬ (dl < 0) by omega, show ¬ (doff < 0) by omega,
               show ¬ (doff > dl) by omega, decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
    have hf := san_dns_ok_false_of_bad_char_nat n.toNat dns pos (pos + n) idx hi hend (by omega) (hchar_false _ (Or.inl hnul))
    by_cases hn1 : n < 1
    · simp only [hn1, ↓reduceDIte]
    · simp only [hn1, eval_san_dns_ok_loop_eq, hf, Bool.not_false, ↓reduceDIte]
  · unfold x509_checked_validate_san_entry_typed
    simp only [show x509_checked_san_str_tag_p_typed 164 = false by decide,
               show ¬ ((164 : Int) = 135) by omega, show ¬ ((164 : Int) = 136) by omega,
               show ¬ ((164 : Int) = 160) by omega, hne, Bool.false_eq_true, ↓reduceDIte]
  · unfold x509_checked_validate_san_othername_typed
    simp only [hovp, show ¬ (ovp < 0) by omega, hoe, ↓reduceDIte]
    cases x509_checked_der_oid_valid_p_typed buf ovp end_ <;> rfl
  · unfold x509_checked_validate_san_entry_typed
    simp only [show x509_checked_san_str_tag_p_typed 165 = false by decide,
               show ¬ ((165 : Int) = 135) by omega, show ¬ ((165 : Int) = 136) by omega,
               show ¬ ((165 : Int) = 160) by omega, show ¬ ((165 : Int) = 164) by omega,
               Bool.false_eq_true, ↓reduceDIte]
  · unfold x509_checked_validate_san_ediparty_typed
    simp only [heq, show ¬ (end_ < end_) by omega, Bool.false_eq_true, ↓reduceDIte]
    by_cases hneg : end_ < 0 <;> simp only [hneg, ↓reduceDIte]
  · unfold x509_checked_der_canon_tlvs_loop_typed
    simp only [hne, show ¬ (rem ≤ 0) by omega, htv, hvp, show ¬ (vp < 0) by omega,
               hcon, show (d ≥ 4) by omega, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  · conv => lhs; unfold x509_checked_der_canon_tlvs_loop_typed
    simp only [hne, show ¬ (rem ≤ 0) by omega, htv, hvp, show ¬ (vp < 0) by omega,
               hcon, show ¬ (d ≥ 4) by omega, show (x509_checked_der_len_val_typed buf (p + 1) > 0) by omega,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  · unfold x509_checked_der_prim_val_ok_p_typed
    simp only [show ¬ ((1 : Int) < 0) by omega, hb0, hb255, decide_false, Bool.or_self, ↓reduceDIte]
  · rw [eval_der_prim_val_ok_eq]; unfold eval_der_prim_val_ok
    simp only [show ¬ (vl < 0) by omega, show ¬ ((19 : Int) = 1) by omega,
               show ¬ ((19 : Int) = 2) by omega, show ¬ ((19 : Int) = 10) by omega,
               show ¬ ((19 : Int) = 3) by omega, show ¬ ((19 : Int) = 5) by omega,
               show x509_checked_der_oid_tag_p_typed 19 = false by decide,
               show ¬ ((19 : Int) = 12) by omega, show ¬ ((19 : Int) = 20) by omega,
               show x509_checked_der_str_tag_p_typed 19 = true by decide,
               decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceIte]
    have hpb : x509_checked_str_byte_ok_p_typed 19 (x509_checked_get_u8_typed buf idx) = false := by
      unfold x509_checked_str_byte_ok_p_typed x509_checked_printable_char_p_typed
      rcases hbad with h64 | hlt
      · rw [h64]; decide
      · simp only [show ¬ ((19 : Int) = 18) by omega,
                   show ¬ (x509_checked_get_u8_typed buf idx ≥ 65) by omega,
                   show ¬ (x509_checked_get_u8_typed buf idx ≥ 97) by omega,
                   show ¬ (x509_checked_get_u8_typed buf idx ≥ 48) by omega,
                   show ¬ (x509_checked_get_u8_typed buf idx = 32) by omega,
                   show ¬ (x509_checked_get_u8_typed buf idx ≥ 39) by omega,
                   show ¬ (x509_checked_get_u8_typed buf idx ≥ 43) by omega,
                   show ¬ (x509_checked_get_u8_typed buf idx = 58) by omega,
                   show ¬ (x509_checked_get_u8_typed buf idx = 61) by omega,
                   show ¬ (x509_checked_get_u8_typed buf idx = 63) by omega,
                   decide_false, Bool.false_and, Bool.or_self, ↓reduceDIte]
    exact hstr_bad vl.toNat buf 19 vp (vp + vl) idx hi hend (by omega) hpb
  · simp only [eval_validate_san_eq]; decide

private theorem utf8_step_cannot_cover_bad (buf : List Int) (i end_ idx : Int)
    (hi : i ≤ idx) (hend : idx < end_)
    (hbad : x509_checked_get_u8_typed buf idx = 0 ∨
            x509_checked_get_u8_typed buf idx = 192 ∨
            x509_checked_get_u8_typed buf idx = 193) :
    let step := x509_checked_utf8_step_len_typed buf i end_
    step ≤ 0 ∨ (1 ≤ step ∧ i + step ≤ idx) := by
  generalize hs : x509_checked_utf8_step_len_typed buf i end_ = s
  dsimp only
  unfold x509_checked_utf8_step_len_typed x509_checked_utf8_cont_p_typed at hs
  dsimp only at hs
  by_cases heq : i = idx
  · subst heq
    have hnot : ∀ b : Int, (b = 0 ∨ b = 192 ∨ b = 193) →
        ((decide (b ≥ 1) && decide (b ≤ 127)) = false) ∧
        ((decide (b ≥ 194) && decide (b ≤ 223)) = false) ∧
        ((decide (b ≥ 224) && decide (b ≤ 239)) = false) ∧
        ((decide (b ≥ 240) && decide (b ≤ 244)) = false) := by
      intro b hb; rcases hb with rfl | rfl | rfl <;> decide
    obtain ⟨f1, f2, f3, f4⟩ := hnot _ hbad
    simp only [f1, f2, f3, f4, Bool.false_eq_true, ↓reduceDIte] at hs; left; omega
  · repeat (first
      | (exfalso; exact Bool.false_ne_true (by assumption))
      | split at hs
      | (left; omega)
      | (right; simp only [Bool.and_eq_true, decide_eq_true_eq] at *;
         by_cases h1 : i + 1 = idx
         · rw [← h1] at hbad; omega
         · by_cases h2 : i + 2 = idx
           · rw [← h2] at hbad; omega
           · by_cases h3 : i + 3 = idx
             · rw [← h3] at hbad; omega
             · omega))

private theorem utf8_no_nul_false_of_bad_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ idx : Int),
      i ≤ idx → idx < end_ → idx - i < ↑k →
      (x509_checked_get_u8_typed buf idx = 0 ∨
       x509_checked_get_u8_typed buf idx = 192 ∨
       x509_checked_get_u8_typed buf idx = 193) →
      eval_utf8_no_nul_loop buf i end_ k = false := by
  induction k with
  | zero => intro buf i end_ idx hi _ hlt _; omega
  | succ m ih =>
    intro buf i end_ idx hi hend hlt hbad; unfold eval_utf8_no_nul_loop
    simp only [show ¬ (i ≥ end_) by omega, ↓reduceIte]
    rcases utf8_step_cannot_cover_bad buf i end_ idx hi hend hbad with hle | ⟨hpos, hstep⟩
    · simp only [hle, ↓reduceIte]
    · simp only [show ¬ (x509_checked_utf8_step_len_typed buf i end_ ≤ 0) by omega, ↓reduceIte]
      exact ih buf (i + x509_checked_utf8_step_len_typed buf i end_) end_ idx hstep hend (by omega) hbad

/-- UNIVERSAL: Strict O(n) DER `Name` (`issuer` & `subject`) + RFC 5280 §4.1.2.4/§4.1.2.6
    + Anti-CVE-2009-2408 Subject CN NUL + Universal Constructed Primitive Rejection (`0x20..0x2F`, `0x32..0x3F`)
    + Overlong UTF-8 NUL (`C0 80`) Impossibility + Canonical DER `SET OF` Order (`-5`):
    (1) Empty `issuer` (`allow-empty = false`, `vp = ne`) ALWAYS fails closed with `-5`;
    (2) Empty `subject` (`der_len_val(val_end + 1) = 0`) without critical SAN (`opt / 536870912 ≠ 1`) ALWAYS fails `-5`;
    (3) ANY embedded `0x00` byte at ANY position in 8-bit ASN.1 string tags `{12, 19, 20, 22, 26}` fails `name-val-ok? = false`,
        AND ANY `0xC0` (overlong UTF-8 NUL `C0 80`) or `0xC1` at ANY position in `UTF8String` (`12`) fails `name-val-ok? = false`;
    (4) `der-tag-valid?` UNIVERSALLY rejects ALL constructed Universal primitive tags `32 ≤ tag < 64`
        except `48` (`0x30`) and `49` (`0x31`) -- killing `0x2C` constructed UTF8String, `0x25` constructed NULL,
        `0x20` constructed EOC, and `0x33..0x3E` constructed strings in both `validate-alg-id` and `validate-atv`;
    (5) `validate-rdn-loop` UNIVERSALLY rejects any out-of-order `SET OF` pair (`der-slice-lt? = false`,
        e.g., `CN=B` before `CN=A`) with `-5`, and `validate-atv` rejects `0x30`/`0x31` inner BER (`30 04 30 80 00 00`)! -/
theorem x509_name_and_alg_id_strict_universal :
    (∀ (buf : List Int) (pos end_ vp : Int),
      x509_checked_x509_der_read_tlv_typed buf pos end_ 48 (-5) = vp → 0 ≤ vp →
      x509_checked_der_len_val_typed buf (pos + 1) = 0 →
      x509_checked_validate_name_typed buf pos end_ false = -5) ∧
    (∀ (buf : List Int) (ce ver sv se te ie vv ve tbe me : Int) (mt : List Int),
      16 ≤ aI64VecLenTyped mt →
      0 ≤ x509_checked_parse_time_tlv_typed buf vv ve →
      0 ≤ x509_checked_parse_time_tlv_typed buf (x509_checked_time_tlv_next_typed buf vv) ve →
      x509_checked_time_tlv_next_typed buf (x509_checked_time_tlv_next_typed buf vv) = ve →
      x509_checked_parse_time_tlv_typed buf vv ve ≤
        x509_checked_parse_time_tlv_typed buf (x509_checked_time_tlv_next_typed buf vv) ve →
      0 ≤ x509_checked_validate_name_typed buf ve tbe true →
      0 ≤ x509_checked_validate_spki_typed buf (x509_checked_validate_name_typed buf ve tbe true) tbe →
      0 ≤ x509_checked_validate_tbs_opt_typed buf
            (x509_checked_validate_spki_typed buf (x509_checked_validate_name_typed buf ve tbe true) tbe)
            tbe ver me →
      x509_checked_der_len_val_typed buf (ve + 1) = 0 →
      Int.fdiv (x509_checked_validate_tbs_opt_typed buf
            (x509_checked_validate_spki_typed buf (x509_checked_validate_name_typed buf ve tbe true) tbe)
            tbe ver me) 536870912 ≠ 1 →
      x509_checked_x509_meta_rc_typed
        (x509_checked_validate_tbs_tail_into_typed buf ce ver sv se te ie vv ve tbe me mt) = -5) ∧
    (∀ (buf : List Int) (tag vp vl idx : Int),
      (tag = 7 ∨ tag = 12 ∨ tag = 19 ∨ tag = 20 ∨ tag = 21 ∨
       tag = 22 ∨ tag = 25 ∨ tag = 26 ∨ tag = 27) →
      0 ≤ vl → vp ≤ idx → idx < vp + vl →
      x509_checked_get_u8_typed buf idx = 0 →
      x509_checked_name_val_ok_p_typed buf tag vp vl = false) ∧
    (∀ (buf : List Int) (vp vl idx : Int),
      0 ≤ vl → vp ≤ idx → idx < vp + vl →
      (x509_checked_get_u8_typed buf idx = 192 ∨ x509_checked_get_u8_typed buf idx = 193) →
      x509_checked_name_val_ok_p_typed buf 12 vp vl = false) ∧
    (∀ tag : Int,
      ((32 ≤ tag ∧ tag < 64 ∧ tag ≠ 48 ∧ tag ≠ 49) ∨
       tag = 8 ∨ tag = 11 ∨ tag = 15 ∨ tag = 16 ∨ tag = 17 ∨ tag = 29) →
      x509_checked_der_tag_valid_p_typed tag = false) ∧
    (∀ (buf : List Int) (vp vl : Int),
      (vl ≠ 13 ∨ x509_checked_get_u8_typed buf (vp + 12) ≠ 90) →
      x509_checked_der_prim_val_ok_p_typed buf 23 vp vl = false) ∧
    (∀ (buf : List Int) (vp vl : Int),
      (vl < 15 ∨ x509_checked_get_u8_typed buf (vp + vl - 1) ≠ 90 ∨
       vl = 16 ∨
       (vl ≥ 17 ∧ (x509_checked_get_u8_typed buf (vp + 14) ≠ 46 ∨
                   x509_checked_get_u8_typed buf (vp + vl - 2) = 48 ∨
                   ∃ idx : Int, vp + 15 ≤ idx ∧ idx < vp + vl - 1 ∧
                     x509_checked_ascii_digit_p_typed
                       (x509_checked_get_u8_typed buf idx) = false))) →
      x509_checked_der_prim_val_ok_p_typed buf 24 vp vl = false) ∧
    (∀ (buf : List Int) (tag vp vl : Int),
      (tag = 2 ∨ tag = 10) →
      (vl = 0 ∨
       (2 ≤ vl ∧
        ((x509_checked_get_u8_typed buf vp = 0 ∧ x509_checked_get_u8_typed buf (vp + 1) < 128) ∨
         (x509_checked_get_u8_typed buf vp = 255 ∧ x509_checked_get_u8_typed buf (vp + 1) ≥ 128)))) →
      x509_checked_der_prim_val_ok_p_typed buf tag vp vl = false) ∧
    (∀ (buf : List Int) (vp : Int),
      ((x509_checked_get_u8_typed buf vp = 0 ∧ x509_checked_get_u8_typed buf (vp + 1) = 0) ∨
       (216 ≤ x509_checked_get_u8_typed buf vp ∧ x509_checked_get_u8_typed buf vp ≤ 223)) →
      x509_checked_der_prim_val_ok_p_typed buf 30 vp 2 = false) ∧
    (∀ (buf : List Int) (vp : Int),
      (x509_checked_get_u8_typed buf vp ≠ 0 ∨
       x509_checked_get_u8_typed buf (vp + 1) > 16 ∨
       (x509_checked_get_u8_typed buf (vp + 1) = 0 ∧
        x509_checked_get_u8_typed buf (vp + 2) = 0 ∧
        x509_checked_get_u8_typed buf (vp + 3) = 0) ∨
       (x509_checked_get_u8_typed buf (vp + 1) = 0 ∧
        216 ≤ x509_checked_get_u8_typed buf (vp + 2) ∧
        x509_checked_get_u8_typed buf (vp + 2) ≤ 223)) →
      x509_checked_der_prim_val_ok_p_typed buf 28 vp 4 = false) ∧
    (∀ (buf : List Int) (pos end_ vp ovp : Int),
      x509_checked_x509_der_read_tlv_typed buf pos end_ 48 (-5) = vp → 0 ≤ vp →
      let ae := vp + x509_checked_der_len_val_typed buf (pos + 1)
      x509_checked_x509_der_read_tlv_typed buf vp ae 6 (-5) = ovp → 0 ≤ ovp →
      let oe := ovp + x509_checked_der_len_val_typed buf (vp + 1)
      x509_checked_der_oid_valid_p_typed buf ovp oe = true → oe ≠ ae →
      (x509_checked_get_u8_typed buf oe = 0 ∨ x509_checked_get_u8_typed buf oe = 32 ∨
       x509_checked_get_u8_typed buf oe = 37 ∨ x509_checked_get_u8_typed buf oe = 44 ∨
       (32 ≤ x509_checked_get_u8_typed buf oe ∧ x509_checked_get_u8_typed buf oe < 64 ∧
        x509_checked_get_u8_typed buf oe ≠ 48 ∧ x509_checked_get_u8_typed buf oe ≠ 49) ∨
       Int.fmod (x509_checked_get_u8_typed buf oe) 32 = 31) →
      x509_checked_validate_alg_id_typed buf pos end_ = -5) ∧
    (∀ (buf : List Int) (pos end_ vp ovp pvp : Int),
      x509_checked_x509_der_read_tlv_typed buf pos end_ 48 (-5) = vp → 0 ≤ vp →
      let ae := vp + x509_checked_der_len_val_typed buf (pos + 1)
      x509_checked_x509_der_read_tlv_typed buf vp ae 6 (-5) = ovp → 0 ≤ ovp →
      let oe := ovp + x509_checked_der_len_val_typed buf (vp + 1)
      x509_checked_der_oid_valid_p_typed buf ovp oe = true → oe ≠ ae →
      x509_checked_get_u8_typed buf oe = 5 →
      x509_checked_x509_der_read_len_typed buf (oe + 1) ae = pvp → 0 ≤ pvp →
      x509_checked_der_len_val_typed buf (oe + 1) ≠ 0 →
      x509_checked_validate_alg_id_typed buf pos end_ = -5) ∧
    (∀ (buf : List Int) (p end_ avp ovp : Int),
      x509_checked_x509_der_read_tlv_typed buf p end_ 48 (-5) = avp → 0 ≤ avp →
      let ae := avp + x509_checked_der_len_val_typed buf (p + 1)
      x509_checked_x509_der_read_tlv_typed buf avp ae 6 (-5) = ovp → 0 ≤ ovp →
      let oe := ovp + x509_checked_der_len_val_typed buf (avp + 1)
      x509_checked_der_oid_valid_p_typed buf ovp oe = true → oe < ae →
      32 ≤ x509_checked_get_u8_typed buf oe → x509_checked_get_u8_typed buf oe < 64 →
      x509_checked_get_u8_typed buf oe ≠ 48 → x509_checked_get_u8_typed buf oe ≠ 49 →
      x509_checked_validate_atv_typed buf p end_ = -5) ∧
    (∀ (buf : List Int) (p end_ avp ovp vvp : Int),
      x509_checked_x509_der_read_tlv_typed buf p end_ 48 (-5) = avp → 0 ≤ avp →
      let ae := avp + x509_checked_der_len_val_typed buf (p + 1)
      x509_checked_x509_der_read_tlv_typed buf avp ae 6 (-5) = ovp → 0 ≤ ovp →
      let oe := ovp + x509_checked_der_len_val_typed buf (avp + 1)
      x509_checked_der_oid_valid_p_typed buf ovp oe = true → oe < ae →
      x509_checked_der_tag_valid_p_typed (x509_checked_get_u8_typed buf oe) = true →
      x509_checked_x509_der_read_len_typed buf (oe + 1) ae = vvp → 0 ≤ vvp →
      let vvl := x509_checked_der_len_val_typed buf (oe + 1)
      vvp + vvl = ae →
      x509_checked_der_constructed_tag_p_typed (x509_checked_get_u8_typed buf oe) = true →
      0 < vvl →
      x509_checked_x509_der_validate_seq_tlvs_typed buf vvp ae (-5) < 0 →
      x509_checked_validate_atv_typed buf p end_ =
        x509_checked_x509_der_validate_seq_tlvs_typed buf vvp ae (-5)) ∧
    (∀ (buf : List Int) (p end_ ps pe rem ne : Int) (hrem : rem ≥ 0),
      p ≠ end_ → 0 < rem →
      x509_checked_validate_atv_typed buf p end_ = ne → 0 ≤ ne →
      0 ≤ ps → x509_checked_der_slice_lt_p_typed buf p ne ps pe = true →
      x509_checked_validate_rdn_loop_typed buf p end_ ps pe rem hrem = -5) ∧
    (x509_checked_validate_atv_typed [48, 9, 6, 3, 85, 4, 3, 44, 2, 111, 107] 0 11 = -5 ∧
     x509_checked_validate_atv_typed [48, 9, 6, 3, 85, 4, 3, 12, 2, 192, 128] 0 11 = -5 ∧
     x509_checked_validate_atv_typed [48, 11, 6, 3, 85, 4, 3, 48, 4, 48, 128, 0, 0] 0 13 = -3 ∧
     x509_checked_validate_rdn_step_typed
       [49, 20, 48, 8, 6, 3, 85, 4, 3, 19, 1, 66, 48, 8, 6, 3, 85, 4, 3, 19, 1, 65] 0 22 = -5 ∧
     x509_checked_validate_rdn_step_typed
       [49, 20, 48, 8, 6, 3, 85, 4, 3, 19, 1, 65, 48, 8, 6, 3, 85, 4, 3, 19, 1, 65] 0 22 = 22 ∧
     x509_checked_der_prim_val_ok_p_typed
       [50, 48, 50, 53, 48, 50, 50, 57, 48, 48, 48, 48, 48, 48, 90] 24 0 15 = false ∧
     x509_checked_der_prim_val_ok_p_typed
       [50, 48, 50, 52, 48, 50, 50, 57, 48, 48, 48, 48, 48, 48, 46, 49, 50, 53, 90]
       24 0 19 = true) := by
  have ht61_nul : ∀ (k : Nat) (buf : List Int) (i end_ idx : Int),
      i ≤ idx → idx < end_ → idx - i < ↑k →
      x509_checked_get_u8_typed buf idx = 0 →
      eval_t61_seq_ok_loop buf i end_ k = false := by
    intro k; induction k with
    | zero => intro buf i end_ idx hi _ hlt _; omega
    | succ m ih =>
      intro buf i end_ idx hi hend hlt h0; unfold eval_t61_seq_ok_loop
      simp only [show ¬ (i ≥ end_) by omega, ↓reduceIte]
      by_cases heq : i = idx
      · subst heq; rw [h0]
        simp only [show (!x509_checked_t61_byte_ok_p_typed 0) = true by decide, ↓reduceIte]
      · by_cases hok : (!x509_checked_t61_byte_ok_p_typed (x509_checked_get_u8_typed buf i)) = true
        · simp only [hok, ↓reduceIte]
        · simp only [hok, Bool.false_eq_true, ↓reduceIte]
          by_cases hd : x509_checked_t61_diacritic_p_typed (x509_checked_get_u8_typed buf i) = true
          · simp only [hd, ↓reduceIte]
            by_cases h1 : i + 1 ≥ end_
            · simp only [h1, ↓reduceIte]
            · simp only [h1, ↓reduceIte]
              by_cases heq1 : i + 1 = idx
              · rw [heq1, h0]
                simp only [show (((decide ((0 : Int) = 32) || (decide ((0 : Int) ≥ 65) && decide ((0 : Int) ≤ 90))) || (decide ((0 : Int) ≥ 97) && decide ((0 : Int) ≤ 122)))) = false by decide, Bool.false_eq_true, ↓reduceIte]
              · split
                · exact ih buf (i + 2) end_ idx (by omega) hend (by omega) h0
                · rfl
          · simp only [hd, Bool.false_eq_true, ↓reduceIte]; exact ih buf (i + 1) end_ idx (by omega) hend (by omega) h0
  have hstr_nul : ∀ (k : Nat) (buf : List Int) (tag i end_ idx : Int),
      i ≤ idx → idx < end_ → idx - i < ↑k →
      x509_checked_str_byte_ok_p_typed tag (x509_checked_get_u8_typed buf idx) = false →
      eval_str_bytes_ok_loop buf tag i end_ k = false := by
    intro k; induction k with
    | zero => intro buf tag i end_ idx hi _ hlt _; omega
    | succ m ih =>
      intro buf tag i end_ idx hi hend hlt hbad; unfold eval_str_bytes_ok_loop
      simp only [show ¬ (i ≥ end_) by omega, ↓reduceIte]
      by_cases heq : i = idx
      · subst heq; simp only [hbad, Bool.false_eq_true, ↓reduceIte]
      · split
        · exact ih buf tag (i + 1) end_ idx (by omega) hend (by omega) hbad
        · rfl
  have hconstr_univ : ∀ tag : Int, 32 ≤ tag → tag < 64 → tag ≠ 48 → tag ≠ 49 →
      x509_checked_der_tag_valid_p_typed tag = false := by
    intro tag hlo hhi h48 h49
    unfold x509_checked_der_tag_valid_p_typed
    simp only [show (tag ≥ 32) by omega, show (tag < 64) by omega, h48, h49,
               decide_true, decide_false, Bool.not_false, Bool.and_true, Bool.not_true, Bool.and_false]
  refine ⟨fun buf pos end_ vp hvp hvp0 hlv => ?_,
          fun buf ce ver sv se te ie vv ve tbe me mt hm hnb hna hend hord hsub hspki hopt hesub hnosc => ?_,
          fun buf tag vp vl idx htag hvl hi hend h0 => ?_,
          fun buf vp vl idx hvl hi hend hc0 => ?_,
          fun tag ht => ?_,
          fun buf vp vl hutc => ?_,
          fun buf vp vl hgen => ?_,
          fun buf tag vp vl htag hbad => ?_,
          fun buf vp hbmp => ?_,
          fun buf vp huniv => ?_,
          fun buf pos end_ vp ovp hvp hvp0 hovp hovp0 hoid hne hbadt => ?_,
          fun buf pos end_ vp ovp pvp hvp hvp0 hovp hovp0 hoid hne ht5 hpvp hpvp0 hnz => ?_,
          fun buf p end_ avp ovp havp havp0 hovp hovp0 hoid hlt hlo hhi h48 h49 => ?_,
          fun buf p end_ avp ovp vvp havp havp0 hovp hovp0 hoid hlt htv hvvp hvvp0 hlen hcon hvvl hbad => ?_,
          fun buf p end_ ps pe rem ne hrem hne hpos hatv hne0 hps0 hltt => ?_, ?_⟩
  · unfold x509_checked_validate_name_typed
    simp only [hvp, show ¬ (vp < 0) by omega, hlv, Int.add_zero, Bool.false_eq_true, ↓reduceDIte]
  · unfold x509_checked_validate_tbs_tail_into_typed
    simp only [show ¬ (x509_checked_parse_time_tlv_typed buf vv ve < 0) by omega,
               show ¬ (x509_checked_parse_time_tlv_typed buf (x509_checked_time_tlv_next_typed buf vv) ve < 0) by omega,
               hend, show ¬ (x509_checked_parse_time_tlv_typed buf vv ve >
                             x509_checked_parse_time_tlv_typed buf (x509_checked_time_tlv_next_typed buf vv) ve) by omega,
               show ¬ (x509_checked_validate_name_typed buf ve tbe true < 0) by omega,
               show ¬ (x509_checked_validate_spki_typed buf (x509_checked_validate_name_typed buf ve tbe true) tbe < 0) by omega,
               show ¬ (x509_checked_validate_tbs_opt_typed buf
                         (x509_checked_validate_spki_typed buf (x509_checked_validate_name_typed buf ve tbe true) tbe)
                         tbe ver me < 0) by omega,
               hesub, hnosc, decide_true, decide_false, Bool.not_true, Bool.not_false,
               Bool.or_self, Bool.and_self, Bool.false_eq_true, ↓reduceDIte]
    rw [meta_fail_rc mt hm (-5)]
  · rw [eval_name_val_ok_eq]; unfold eval_name_val_ok eval_der_prim_val_ok
    rcases htag with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
    · simp only [show ¬ (vl < 0) by omega, show ¬ ((7 : Int) = 1) by omega,
                 show ¬ ((7 : Int) = 2) by omega, show ¬ ((7 : Int) = 10) by omega,
                 show ¬ ((7 : Int) = 3) by omega, show ¬ ((7 : Int) = 5) by omega,
                 show x509_checked_der_oid_tag_p_typed 7 = false by decide,
                 show ¬ ((7 : Int) = 12) by omega, show ¬ ((7 : Int) = 20) by omega,
                 show x509_checked_der_str_tag_p_typed 7 = true by decide,
                 decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceIte]
      exact hstr_nul vl.toNat buf 7 vp (vp + vl) idx hi hend (by omega) (by rw [h0]; decide)
    · simp only [show ¬ (vl < 0) by omega, show ¬ ((12 : Int) = 1) by omega,
                 show ¬ ((12 : Int) = 2) by omega, show ¬ ((12 : Int) = 10) by omega,
                 show ¬ ((12 : Int) = 3) by omega, show ¬ ((12 : Int) = 5) by omega,
                 show x509_checked_der_oid_tag_p_typed 12 = false by decide,
                 decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceIte]
      exact utf8_no_nul_false_of_bad_nat vl.toNat buf vp (vp + vl) idx hi hend (by omega) (Or.inl h0)
    · simp only [show ¬ (vl < 0) by omega, show ¬ ((19 : Int) = 1) by omega,
                 show ¬ ((19 : Int) = 2) by omega, show ¬ ((19 : Int) = 10) by omega,
                 show ¬ ((19 : Int) = 3) by omega, show ¬ ((19 : Int) = 5) by omega,
                 show x509_checked_der_oid_tag_p_typed 19 = false by decide,
                 show ¬ ((19 : Int) = 12) by omega, show ¬ ((19 : Int) = 20) by omega,
                 show x509_checked_der_str_tag_p_typed 19 = true by decide,
                 decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceIte]
      exact hstr_nul vl.toNat buf 19 vp (vp + vl) idx hi hend (by omega) (by rw [h0]; decide)
    · simp only [show ¬ (vl < 0) by omega, show ¬ ((20 : Int) = 1) by omega,
                 show ¬ ((20 : Int) = 2) by omega, show ¬ ((20 : Int) = 10) by omega,
                 show ¬ ((20 : Int) = 3) by omega, show ¬ ((20 : Int) = 5) by omega,
                 show x509_checked_der_oid_tag_p_typed 20 = false by decide,
                 show ¬ ((20 : Int) = 12) by omega, decide_false,
                 Bool.or_self, Bool.false_eq_true, ↓reduceIte]
      exact ht61_nul vl.toNat buf vp (vp + vl) idx hi hend (by omega) h0
    · simp only [show ¬ (vl < 0) by omega, show ¬ ((21 : Int) = 1) by omega,
                 show ¬ ((21 : Int) = 2) by omega, show ¬ ((21 : Int) = 10) by omega,
                 show ¬ ((21 : Int) = 3) by omega, show ¬ ((21 : Int) = 5) by omega,
                 show x509_checked_der_oid_tag_p_typed 21 = false by decide,
                 show ¬ ((21 : Int) = 12) by omega, show ¬ ((21 : Int) = 20) by omega,
                 show x509_checked_der_str_tag_p_typed 21 = true by decide,
                 decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceIte]
      exact hstr_nul vl.toNat buf 21 vp (vp + vl) idx hi hend (by omega) (by rw [h0]; decide)
    · simp only [show ¬ (vl < 0) by omega, show ¬ ((22 : Int) = 1) by omega,
                 show ¬ ((22 : Int) = 2) by omega, show ¬ ((22 : Int) = 10) by omega,
                 show ¬ ((22 : Int) = 3) by omega, show ¬ ((22 : Int) = 5) by omega,
                 show x509_checked_der_oid_tag_p_typed 22 = false by decide,
                 show ¬ ((22 : Int) = 12) by omega, show ¬ ((22 : Int) = 20) by omega,
                 show x509_checked_der_str_tag_p_typed 22 = true by decide,
                 decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceIte]
      exact hstr_nul vl.toNat buf 22 vp (vp + vl) idx hi hend (by omega) (by rw [h0]; decide)
    · simp only [show ¬ (vl < 0) by omega, show ¬ ((25 : Int) = 1) by omega,
                 show ¬ ((25 : Int) = 2) by omega, show ¬ ((25 : Int) = 10) by omega,
                 show ¬ ((25 : Int) = 3) by omega, show ¬ ((25 : Int) = 5) by omega,
                 show x509_checked_der_oid_tag_p_typed 25 = false by decide,
                 show ¬ ((25 : Int) = 12) by omega, show ¬ ((25 : Int) = 20) by omega,
                 show x509_checked_der_str_tag_p_typed 25 = true by decide,
                 decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceIte]
      exact hstr_nul vl.toNat buf 25 vp (vp + vl) idx hi hend (by omega) (by rw [h0]; decide)
    · simp only [show ¬ (vl < 0) by omega, show ¬ ((26 : Int) = 1) by omega,
                 show ¬ ((26 : Int) = 2) by omega, show ¬ ((26 : Int) = 10) by omega,
                 show ¬ ((26 : Int) = 3) by omega, show ¬ ((26 : Int) = 5) by omega,
                 show x509_checked_der_oid_tag_p_typed 26 = false by decide,
                 show ¬ ((26 : Int) = 12) by omega, show ¬ ((26 : Int) = 20) by omega,
                 show x509_checked_der_str_tag_p_typed 26 = true by decide,
                 decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceIte]
      exact hstr_nul vl.toNat buf 26 vp (vp + vl) idx hi hend (by omega) (by rw [h0]; decide)
    · simp only [show ¬ (vl < 0) by omega, show ¬ ((27 : Int) = 1) by omega,
                 show ¬ ((27 : Int) = 2) by omega, show ¬ ((27 : Int) = 10) by omega,
                 show ¬ ((27 : Int) = 3) by omega, show ¬ ((27 : Int) = 5) by omega,
                 show x509_checked_der_oid_tag_p_typed 27 = false by decide,
                 show ¬ ((27 : Int) = 12) by omega, show ¬ ((27 : Int) = 20) by omega,
                 show x509_checked_der_str_tag_p_typed 27 = true by decide,
                 decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceIte]
      exact hstr_nul vl.toNat buf 27 vp (vp + vl) idx hi hend (by omega) (by rw [h0]; decide)
  · rw [eval_name_val_ok_eq]; unfold eval_name_val_ok eval_der_prim_val_ok
    simp only [show ¬ (vl < 0) by omega, show ¬ ((12 : Int) = 1) by omega,
               show ¬ ((12 : Int) = 2) by omega, show ¬ ((12 : Int) = 10) by omega,
               show ¬ ((12 : Int) = 3) by omega, show ¬ ((12 : Int) = 5) by omega,
               show x509_checked_der_oid_tag_p_typed 12 = false by decide,
               decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceIte]
    exact utf8_no_nul_false_of_bad_nat vl.toNat buf vp (vp + vl) idx hi hend (by omega) (Or.inr hc0)
  · rcases ht with ⟨hlo, hhi, h48, h49⟩ | rfl | rfl | rfl | rfl | rfl | rfl
    · exact hconstr_univ tag hlo hhi h48 h49
    · decide
    · decide
    · decide
    · decide
    · decide
    · decide
  · unfold x509_checked_der_prim_val_ok_p_typed
    by_cases hneg : vl < 0
    · simp only [hneg, ↓reduceDIte]
    · simp only [hneg, show ¬ ((23 : Int) = 1) by omega, show ¬ ((23 : Int) = 2) by omega,
                 show ¬ ((23 : Int) = 10) by omega, show ¬ ((23 : Int) = 3) by omega,
                 show ¬ ((23 : Int) = 5) by omega,
                 show x509_checked_der_oid_tag_p_typed 23 = false by decide,
                 show ¬ ((23 : Int) = 12) by omega, show ¬ ((23 : Int) = 20) by omega,
                 show x509_checked_der_str_tag_p_typed 23 = false by decide,
                 decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
      unfold x509_checked_x509_parse_time_utc_typed
      rcases hutc with hne | hnz
      · simp only [hne, decide_false, Bool.not_false, ↓reduceDIte]; decide
      · by_cases h13 : vl = 13
        · by_cases hsp : x509_checked_check_span_typed (aU8VecLenTyped buf) vp 13 = true
          · simp only [h13, hsp, hnz, decide_true, decide_false, Bool.not_true,
                       Bool.not_false, Bool.false_eq_true, ↓reduceDIte]; decide
          · simp only [h13, hsp, decide_true, Bool.not_true, Bool.not_false,
                       Bool.false_eq_true, ↓reduceDIte]; decide
        · simp only [h13, decide_false, Bool.not_false, ↓reduceDIte]; decide
  · unfold x509_checked_der_prim_val_ok_p_typed
    by_cases hneg : vl < 0
    · simp only [hneg, ↓reduceDIte]
    · simp only [hneg, show ¬ ((24 : Int) = 1) by omega, show ¬ ((24 : Int) = 2) by omega,
                 show ¬ ((24 : Int) = 10) by omega, show ¬ ((24 : Int) = 3) by omega,
                 show ¬ ((24 : Int) = 5) by omega,
                 show x509_checked_der_oid_tag_p_typed 24 = false by decide,
                 show ¬ ((24 : Int) = 12) by omega, show ¬ ((24 : Int) = 20) by omega,
                 show x509_checked_der_str_tag_p_typed 24 = false by decide,
                 show ¬ ((24 : Int) = 23) by omega,
                 decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
      unfold x509_checked_der_gentime_valid_p_typed
      simp only [eval_str_bytes_ok_loop_eq, dite_eq_ite]
      rcases hgen with hlt15 | hnz | rfl | ⟨hge17, hfrac⟩
      · simp only [hlt15, ↓reduceIte]
      · by_cases h1 : vl < 15
        · simp only [h1, ↓reduceIte]
        · by_cases h2 : (!x509_checked_check_span_typed (aU8VecLenTyped buf) vp vl) = true
          · simp only [h1, h2, ↓reduceIte]
          · simp only [h1, h2, hnz, decide_false, Bool.not_false,
                       Bool.false_eq_true, ↓reduceIte]
      · simp only [show ¬ ((16 : Int) < 15) by omega, show ¬ ((16 : Int) = 15) by omega,
                   show (16 : Int) < 17 by omega, ↓reduceIte, ite_self]
      · simp only [show ¬ (vl < 15) by omega, show ¬ (vl = 15) by omega,
                   show ¬ (vl < 17) by omega, ↓reduceIte]
        rcases hfrac with hndot | hz0 | ⟨idx, hi1, hi2, hnd⟩
        · simp only [hndot, decide_false, Bool.not_false, ↓reduceIte, ite_self]
        · by_cases hdot : (!decide (x509_checked_get_u8_typed buf (vp + 14) = 46)) = true
          · simp only [hdot, ↓reduceIte, ite_self]
          · simp only [hdot, hz0, decide_true, Bool.false_eq_true, ↓reduceIte, ite_self]
        · have hbd :
              x509_checked_str_byte_ok_p_typed 24
                (x509_checked_get_u8_typed buf idx) = false := by
            unfold x509_checked_str_byte_ok_p_typed
            simp only [show ¬ ((24 : Int) = 18) by omega, show ¬ ((24 : Int) = 19) by omega,
                       show ¬ ((24 : Int) = 22) by omega, hnd, ↓reduceDIte]
          rw [hstr_nul (vl - 16).toNat buf 24 (vp + 15) (vp + vl - 1)
                idx hi1 hi2 (by omega) hbd]
          simp only [ite_self]
  · unfold x509_checked_der_prim_val_ok_p_typed x509_checked_der_int_valid_p_typed
    have htag_ne1 : tag ≠ 1 := by omega
    have htag_or : (decide (tag = 2) || decide (tag = 10)) = true := by
      rcases htag with rfl | rfl <;> decide
    rcases hbad with rfl | ⟨hvl, hnm⟩
    · simp only [show ¬ ((0 : Int) < 0) by omega, htag_ne1, htag_or, show ((0 : Int) < 1) by omega, ↓reduceDIte]
    · simp only [show ¬ (vl < 0) by omega, htag_ne1, htag_or,
                 show ¬ (vl < 1) by omega, show ¬ (vl = 1) by omega, ↓reduceDIte]
      rcases hnm with ⟨h0, h1⟩ | ⟨h255, h1⟩
      · simp only [h0, h1, decide_true, Bool.and_true, Bool.not_true, Bool.false_and]
      · simp only [h255, h1, decide_true, Bool.and_true, Bool.not_true, Bool.and_false]
  · rw [eval_der_prim_val_ok_eq]; unfold eval_der_prim_val_ok
    have hw : x509_checked_wide_scalar_ok_p_typed buf vp 2 = false := by
      unfold x509_checked_wide_scalar_ok_p_typed
      rcases hbmp with ⟨h0, h1⟩ | ⟨hlo, hhi⟩
      · simp only [h0, h1, ↓reduceDIte, decide_true, Bool.and_true, Bool.not_true, Bool.false_and]
      · simp only [show x509_checked_get_u8_typed buf vp ≥ 216 by omega,
                   show x509_checked_get_u8_typed buf vp ≤ 223 by omega,
                   ↓reduceDIte, decide_true, Bool.and_true, Bool.not_true, Bool.and_false]
    simp only [show ¬ ((2 : Int) < 0) by omega, show ¬ ((30 : Int) = 1) by omega,
               show ¬ ((30 : Int) = 2) by omega, show ¬ ((30 : Int) = 10) by omega,
               show ¬ ((30 : Int) = 3) by omega, show ¬ ((30 : Int) = 5) by omega,
               show x509_checked_der_oid_tag_p_typed 30 = false by decide,
               show ¬ ((30 : Int) = 12) by omega, show ¬ ((30 : Int) = 20) by omega,
               show x509_checked_der_str_tag_p_typed 30 = false by decide,
               show ¬ ((30 : Int) = 23) by omega, show ¬ ((30 : Int) = 24) by omega,
               show Int.fmod 2 2 = 0 by decide,
               show (Int.fdiv 2 2).toNat = 1 by decide,
               decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceIte]
    unfold eval_wide_scalars_ok_loop
    simp only [show ¬ (vp ≥ vp + 2) by omega, hw, Bool.not_false, ↓reduceIte]
  · rw [eval_der_prim_val_ok_eq]; unfold eval_der_prim_val_ok
    have hw : x509_checked_wide_scalar_ok_p_typed buf vp 4 = false := by
      unfold x509_checked_wide_scalar_ok_p_typed
      rcases huniv with h0 | h1 | ⟨h1, h2, h3⟩ | ⟨h1, hlo, hhi⟩
      · simp only [show ¬ ((4 : Int) = 2) by omega, h0, ↓reduceDIte, decide_false, Bool.false_and]
      · simp only [show ¬ ((4 : Int) = 2) by omega, show ¬ (x509_checked_get_u8_typed buf (vp + 1) ≤ 16) by omega,
                   ↓reduceDIte, decide_false, Bool.and_false, Bool.false_and]
      · simp only [show ¬ ((4 : Int) = 2) by omega, h1, h2, h3,
                   ↓reduceDIte, decide_true, Bool.and_true, Bool.not_true, Bool.and_false, Bool.false_and]
      · simp only [show ¬ ((4 : Int) = 2) by omega, h1,
                   show x509_checked_get_u8_typed buf (vp + 2) ≥ 216 by omega,
                   show x509_checked_get_u8_typed buf (vp + 2) ≤ 223 by omega,
                   ↓reduceDIte, decide_true, Bool.and_true, Bool.not_true, Bool.and_false]
    simp only [show ¬ ((4 : Int) < 0) by omega, show ¬ ((28 : Int) = 1) by omega,
               show ¬ ((28 : Int) = 2) by omega, show ¬ ((28 : Int) = 10) by omega,
               show ¬ ((28 : Int) = 3) by omega, show ¬ ((28 : Int) = 5) by omega,
               show x509_checked_der_oid_tag_p_typed 28 = false by decide,
               show ¬ ((28 : Int) = 12) by omega, show ¬ ((28 : Int) = 20) by omega,
               show x509_checked_der_str_tag_p_typed 28 = false by decide,
               show ¬ ((28 : Int) = 23) by omega, show ¬ ((28 : Int) = 24) by omega,
               show ¬ ((28 : Int) = 30) by omega,
               show Int.fmod 4 4 = 0 by decide, show (Int.fdiv 4 4).toNat = 1 by decide,
               decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceIte]
    unfold eval_wide_scalars_ok_loop
    simp only [show ¬ (vp ≥ vp + 4) by omega, hw, Bool.not_false, ↓reduceIte]
  · unfold x509_checked_validate_alg_id_typed
    have hdtf : x509_checked_der_tag_valid_p_typed (x509_checked_get_u8_typed buf (ovp + x509_checked_der_len_val_typed buf (vp + 1))) = false := by
      rcases hbadt with h | h | h | h | ⟨hlo, hhi, h48, h49⟩ | h
      · unfold x509_checked_der_tag_valid_p_typed; simp only [h, decide_true, Bool.not_true, Bool.false_and]
      · exact hconstr_univ _ (by omega) (by omega) (by omega) (by omega)
      · exact hconstr_univ _ (by omega) (by omega) (by omega) (by omega)
      · exact hconstr_univ _ (by omega) (by omega) (by omega) (by omega)
      · exact hconstr_univ _ hlo hhi h48 h49
      · unfold x509_checked_der_tag_valid_p_typed; simp only [h, decide_true, Bool.not_true, Bool.and_false, Bool.false_and]
    simp only [hvp, show ¬ (vp < 0) by omega, hovp, show ¬ (ovp < 0) by omega,
               hoid, hne, hdtf, Bool.not_true, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
  · unfold x509_checked_validate_alg_id_typed
    simp only [hvp, show ¬ (vp < 0) by omega, hovp, show ¬ (ovp < 0) by omega,
               hoid, hne, ht5, show x509_checked_der_tag_valid_p_typed 5 = true by decide,
               show x509_checked_der_constructed_tag_p_typed 5 = false by decide,
               hpvp, show ¬ (pvp < 0) by omega, decide_false, Bool.false_and,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    split
    · rfl
    · have hpf : x509_checked_der_prim_val_ok_p_typed buf 5 pvp (x509_checked_der_len_val_typed buf (ovp + x509_checked_der_len_val_typed buf (vp + 1) + 1)) = false := by
        unfold x509_checked_der_prim_val_ok_p_typed
        by_cases hlt : x509_checked_der_len_val_typed buf (ovp + x509_checked_der_len_val_typed buf (vp + 1) + 1) < 0
        · simp only [hlt, ↓reduceDIte]
        · simp only [hlt, show ¬ ((5 : Int) = 1) by omega, show ¬ ((5 : Int) = 2) by omega,
                     show ¬ ((5 : Int) = 10) by omega, show ¬ ((5 : Int) = 3) by omega,
                     hnz, decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
      simp only [hpf, Bool.false_eq_true, ↓reduceDIte]
  · unfold x509_checked_validate_atv_typed
    have hdtf := hconstr_univ _ hlo hhi h48 h49
    simp only [havp, show ¬ (avp < 0) by omega, hovp, show ¬ (ovp < 0) by omega,
               hoid, show ¬ (ovp + x509_checked_der_len_val_typed buf (avp + 1) ≥ avp + x509_checked_der_len_val_typed buf (p + 1)) by omega,
               hdtf, decide_false, Bool.not_true, Bool.not_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
  · unfold x509_checked_validate_atv_typed
    simp only [havp, show ¬ (avp < 0) by omega, hovp, show ¬ (ovp < 0) by omega, hoid,
               show ¬ (ovp + x509_checked_der_len_val_typed buf (avp + 1) ≥ avp + x509_checked_der_len_val_typed buf (p + 1)) by omega,
               htv, hvvp, show ¬ (vvp < 0) by omega, hlen, hcon,
               show (x509_checked_der_len_val_typed buf (ovp + x509_checked_der_len_val_typed buf (avp + 1) + 1) > 0) by omega,
               hbad, decide_true, decide_false, Bool.not_true, Bool.or_self, Bool.and_true, Bool.false_eq_true, ↓reduceDIte]
  · unfold x509_checked_validate_rdn_loop_typed
    simp only [hne, show ¬ (rem ≤ 0) by omega, hatv, show ¬ (ne < 0) by omega,
               show ps ≥ 0 by omega, hltt, ↓reduceDIte]
  · simp only [eval_validate_atv_eq, eval_validate_rdn_step_eq, eval_der_prim_val_ok_eq]
    unfold eval_der_prim_val_ok x509_checked_der_gentime_valid_p_typed
    simp only [eval_str_bytes_ok_loop_eq]; decide

/-! ## Section 4: Universal 61-Bit Fixnum Range Safety, Cap Monotonicity & Wrapper Propagation -/

/-- UNIVERSAL: Every size helper (`add-bounded`, `x509-der-len-size`, `x509-der-tlv-total-size`,
    `x509-encode-validity-size`, `x509-encode-basic-constraints-size`, `x509-encode-key-usage-size`,
    `x509-encode-san-dns-size`) is strictly 61-bit signed-fixnum safe (`≤ 2^60 - 1 = 1152921504606846975`)
    for ALL `Int` inputs! -/
theorem x509_61bit_range_safety_universal :
    (∀ a b : Int,
      x509_checked_add_bounded_typed a b = -1 ∨
      (0 ≤ x509_checked_add_bounded_typed a b ∧ x509_checked_add_bounded_typed a b ≤ 1152921504606846975)) ∧
    (∀ n : Int,
      x509_checked_x509_der_len_size_typed n = -1 ∨
      (1 ≤ x509_checked_x509_der_len_size_typed n ∧ x509_checked_x509_der_len_size_typed n ≤ 5)) ∧
    (∀ n : Int,
      x509_checked_x509_der_tlv_total_size_typed n = -1 ∨
      (2 ≤ x509_checked_x509_der_tlv_total_size_typed n ∧
       x509_checked_x509_der_tlv_total_size_typed n ≤ 2147483653)) ∧
    (∀ nb na : Int,
      x509_checked_x509_encode_validity_size_typed nb na = -10 ∨
      x509_checked_x509_encode_validity_size_typed nb na = 32 ∨
      x509_checked_x509_encode_validity_size_typed nb na = 34 ∨
      x509_checked_x509_encode_validity_size_typed nb na = 36) ∧
    (∀ (ca : Bool) (pl : Int),
      x509_checked_x509_encode_basic_constraints_size_typed ca pl = -12 ∨
      x509_checked_x509_encode_basic_constraints_size_typed ca pl = 2 ∨
      x509_checked_x509_encode_basic_constraints_size_typed ca pl = 5 ∨
      x509_checked_x509_encode_basic_constraints_size_typed ca pl = 8) ∧
    (∀ ku : Int,
      x509_checked_x509_encode_key_usage_size_typed ku = -13 ∨
      x509_checked_x509_encode_key_usage_size_typed ku = 4 ∨
      x509_checked_x509_encode_key_usage_size_typed ku = 5) ∧
    (∀ dl : Int,
      x509_checked_x509_encode_san_dns_size_typed dl = -15 ∨
      x509_checked_x509_encode_san_dns_size_typed dl = -1 ∨
      (4 ≤ x509_checked_x509_encode_san_dns_size_typed dl ∧
       x509_checked_x509_encode_san_dns_size_typed dl ≤ 2147483653)) := by
  have hadd : ∀ a b : Int,
      x509_checked_add_bounded_typed a b =
        if 0 ≤ a ∧ 0 ≤ b ∧ a ≤ 1152921504606846975 - b then a + b else -1 := by
    intro a b; unfold x509_checked_add_bounded_typed x509_checked_max_fixnum_typed
    by_cases h1 : a < 0 <;> by_cases h2 : b < 0 <;> by_cases h3 : a > 1152921504606846975 - b
    all_goals
      simp only [h1, h2, h3, decide_true, decide_false, Bool.false_eq_true, ↓reduceDIte]
      split <;> first | rfl | omega
  have htlv : ∀ n : Int,
      x509_checked_x509_der_tlv_total_size_typed n = -1 ∨
      (n + 2 ≤ x509_checked_x509_der_tlv_total_size_typed n ∧
       x509_checked_x509_der_tlv_total_size_typed n ≤ 2147483653 ∧ 0 ≤ n) := by
    intro n; unfold x509_checked_x509_der_tlv_total_size_typed x509_checked_x509_der_len_size_typed
    by_cases h0 : n < 0
    · simp only [h0, decide_true, Bool.true_or, ↓reduceDIte, show (-1 : Int) < 1 by omega]; exact Or.inl trivial
    · by_cases hmax : n > 2147483647
      · simp only [h0, hmax, decide_true, Bool.or_true, ↓reduceDIte, show (-1 : Int) < 1 by omega]; exact Or.inl trivial
      · simp only [h0, hmax, decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
        by_cases h1 : n < 128
        · simp only [h1, show ¬ ((1 : Int) < 1) by omega, ↓reduceDIte, hadd]; right; omega
        · by_cases h2 : n < 256
          · simp only [h1, h2, show ¬ ((2 : Int) < 1) by omega, ↓reduceDIte, hadd]; right; omega
          · by_cases h3 : n < 65536
            · simp only [h1, h2, h3, show ¬ ((3 : Int) < 1) by omega, ↓reduceDIte, hadd]; right; omega
            · by_cases h4 : n < 16777216
              · simp only [h1, h2, h3, h4, show ¬ ((4 : Int) < 1) by omega, ↓reduceDIte, hadd]; right; omega
              · simp only [h1, h2, h3, h4, show ¬ ((5 : Int) < 1) by omega, ↓reduceDIte, hadd]; right; omega
  refine ⟨fun a b => ?_, fun n => ?_, fun n => ?_, fun nb na => ?_, fun ca pl => ?_, fun ku => ?_, fun dl => ?_⟩
  · rw [hadd]; split
    · rename_i h; exact Or.inr ⟨by omega, by omega⟩
    · exact Or.inl rfl
  · unfold x509_checked_x509_der_len_size_typed
    by_cases h0 : n < 0
    · simp only [h0, decide_true, Bool.true_or, ↓reduceDIte]; exact Or.inl trivial
    · by_cases hmax : n > 2147483647
      · simp only [h0, hmax, decide_true, Bool.or_true, ↓reduceDIte]; exact Or.inl trivial
      · simp only [h0, hmax, decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
        by_cases h1 : n < 128; · simp only [h1, ↓reduceDIte]; right; omega
        by_cases h2 : n < 256; · simp only [h1, h2, ↓reduceDIte]; right; omega
        by_cases h3 : n < 65536; · simp only [h1, h2, h3, ↓reduceDIte]; right; omega
        by_cases h4 : n < 16777216; · simp only [h1, h2, h3, h4, ↓reduceDIte]; right; omega
        simp only [h1, h2, h3, h4, ↓reduceDIte]; right; omega
  · rcases htlv n with h | ⟨h1, h2, h3⟩
    · exact Or.inl h
    · exact Or.inr ⟨by omega, h2⟩
  · unfold x509_checked_x509_encode_validity_size_typed x509_checked_time_tlv_size_for_ts_typed
    cases h1 : x509_checked_valid_packed_ts_p_typed nb <;> cases h2 : x509_checked_valid_packed_ts_p_typed na
    · simp only [Bool.not_false, ↓reduceDIte, show (-10 : Int) < 0 by omega, decide_true, Bool.true_or]; exact Or.inl trivial
    · simp only [Bool.not_false, ↓reduceDIte, show (-10 : Int) < 0 by omega, decide_true, Bool.true_or]; exact Or.inl trivial
    · simp only [Bool.not_false, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
                 show (-10 : Int) < 0 by omega, decide_true, Bool.or_true, Bool.true_or]; exact Or.inl trivial
    · by_cases y1 : Int.fdiv nb 10000000000 < 2050 <;> by_cases y2 : Int.fdiv na 10000000000 < 2050 <;>
        by_cases hord : nb > na
      all_goals
        simp only [y1, y2, hord, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
                   show ¬ ((15 : Int) < 0) by omega, show ¬ ((17 : Int) < 0) by omega,
                   decide_true, decide_false, Bool.or_true, Bool.or_false, Bool.true_or, Bool.false_or, hadd]
        decide
  · unfold x509_checked_x509_encode_basic_constraints_size_typed
    cases ca
    · by_cases h : pl = -1 <;> (simp only [Bool.not_false, h, ↓reduceDIte]; decide)
    · by_cases h : pl = -1
      · simp only [Bool.not_true, Bool.false_eq_true, h, ↓reduceDIte]; decide
      · by_cases hr : (decide (pl ≥ 0) && decide (pl ≤ 64)) = true <;>
          (simp only [Bool.not_true, Bool.false_eq_true, h, hr, ↓reduceDIte]; decide)
  · unfold x509_checked_x509_encode_key_usage_size_typed
    by_cases h1 : ku < 128
    · simp only [h1, decide_true, Bool.true_or, ↓reduceDIte]; decide
    · by_cases h2 : ku > 65408
      · simp only [h1, h2, decide_true, Bool.or_true, Bool.true_or, ↓reduceDIte]; decide
      · by_cases h3 : Int.fmod ku 128 = 0
        · by_cases h4 : Int.fmod ku 256 = 0 <;>
            (simp only [h1, h2, h3, h4, decide_true, decide_false, Bool.not_true, Bool.or_self,
                        Bool.false_eq_true, ↓reduceDIte]; decide)
        · simp only [h1, h2, h3, decide_false, Bool.not_false, Bool.or_true, ↓reduceDIte]; decide
  · unfold x509_checked_x509_encode_san_dns_size_typed
    by_cases h1 : dl < 1
    · simp only [h1, ↓reduceDIte]; decide
    · simp only [h1, ↓reduceDIte]
      rcases htlv dl with hi | ⟨hi1, hi2, _⟩
      · simp only [hi, show (-1 : Int) < 0 by omega, ↓reduceDIte]; decide
      · simp only [show ¬ (x509_checked_x509_der_tlv_total_size_typed dl < 0) by omega, ↓reduceDIte]
        rcases htlv (x509_checked_x509_der_tlv_total_size_typed dl) with ho | ⟨ho1, ho2, _⟩
        · exact Or.inr (Or.inl ho)
        · exact Or.inr (Or.inr ⟨by omega, ho2⟩)

/-- UNIVERSAL: `max-cert` Cap Monotonicity:
    For ALL `buf, pos, n, flags, cap1, cap2, max_exts`: if validation succeeds (`rc > 0`) under
    `cap1` and `cap1 ≤ cap2`, then validation under `cap2` produces the EXACT same `next_pos`! -/
theorem x509_cap_monotonicity_universal (buf : List Int) (pos n flags cap1 cap2 max_exts : Int)
    (hle : cap1 ≤ cap2)
    (hok : x509_checked_x509_validate_typed buf pos n flags cap1 max_exts > 0) :
    x509_checked_x509_validate_typed buf pos n flags cap2 max_exts =
      x509_checked_x509_validate_typed buf pos n flags cap1 max_exts := by
  unfold x509_checked_x509_validate_typed at hok ⊢
  by_cases hcs : x509_checked_check_span_typed (aU8VecLenTyped buf) pos n = false
  · simp only [hcs, Bool.not_false, ↓reduceDIte] at hok; omega
  have hcsT : x509_checked_check_span_typed (aU8VecLenTyped buf) pos n = true := by
    cases h : x509_checked_check_span_typed (aU8VecLenTyped buf) pos n
    · exact absurd h hcs
    · rfl
  by_cases hfl : x509_checked_x509_flags_valid_p_typed flags = false
  · simp only [hcsT, hfl, Bool.not_true, Bool.not_false, Bool.false_eq_true, ↓reduceDIte] at hok; omega
  have hflT : x509_checked_x509_flags_valid_p_typed flags = true := by
    cases h : x509_checked_x509_flags_valid_p_typed flags
    · exact absurd h hfl
    · rfl
  by_cases hc1 : cap1 < 1
  · simp only [hcsT, hflT, hc1, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok; omega
  by_cases hme1 : max_exts < 0
  · simp only [hcsT, hflT, hc1, hme1, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok; omega
  by_cases hme2 : max_exts > 32
  · simp only [hcsT, hflT, hc1, hme1, hme2, Bool.not_true, Bool.false_eq_true, decide_true, ↓reduceDIte] at hok; omega
  by_cases hn0 : n = 0
  · rw [hcsT, hflT] at hok
    simp only [hc1, hme1, hme2, hn0, Bool.not_true, Bool.false_eq_true, decide_false, ↓reduceDIte] at hok; omega
  have hcap1_n : ((!x509_checked_flag_set_p_typed flags 4) && decide (n > cap1)) = false := by
    cases h : ((!x509_checked_flag_set_p_typed flags 4) && decide (n > cap1))
    · rfl
    · simp only [hcsT, hflT, hc1, hme1, hme2, hn0, h, Bool.not_true, Bool.false_eq_true, decide_false, ↓reduceDIte] at hok; omega
  have hcap2_n : ((!x509_checked_flag_set_p_typed flags 4) && decide (n > cap2)) = false := by
    cases hf4 : x509_checked_flag_set_p_typed flags 4
    · simp only [hf4, Bool.not_false, Bool.true_and, decide_eq_false_iff_not] at hcap1_n ⊢; omega
    · simp only [Bool.not_true, Bool.false_and]
  have hc2 : ¬ (cap2 < 1) := by omega
  simp only [hcsT, hflT, hc1, hc2, hme1, hme2, hn0, hcap1_n, hcap2_n,
             Bool.not_true, Bool.false_eq_true, decide_false, ↓reduceDIte] at hok ⊢
  unfold x509_checked_x509_validate_into_typed at hok ⊢
  simp only [meta_new_len, show ¬ ((16 : Int) < 16) by omega, hcsT, hflT, hc1, hc2, hme1, hme2,
             hn0, hcap1_n, hcap2_n, Bool.not_true, Bool.false_eq_true, decide_false, ↓reduceDIte] at hok ⊢
  split at hok
  · rename_i hcvp; simp only [hcvp, ↓reduceDIte]
  · rename_i hcvp; simp only [hcvp, ↓reduceDIte]
    by_cases hlen1 : x509_checked_x509_der_read_tlv_typed buf pos (pos + n) 48 (-4) +
                     x509_checked_der_len_val_typed buf (pos + 1) - pos > cap1
    · simp only [hlen1, ↓reduceDIte] at hok
      rw [meta_fail_rc _ (by rw [meta_new_len]; omega)] at hok; omega
    · simp only [hlen1, show ¬ (x509_checked_x509_der_read_tlv_typed buf pos (pos + n) 48 (-4) +
                                x509_checked_der_len_val_typed buf (pos + 1) - pos > cap2) by omega,
                 ↓reduceDIte]

/-- UNIVERSAL: Convenience wrapper propagation (`x509-validate`, `x509-valid?`, `x509-validate-checked`). -/
theorem x509_wrapper_propagation_universal (buf : List Int) (pos n flags max_cert max_exts : Int) :
    x509_checked_x509_validate_typed buf pos n flags max_cert max_exts =
      x509_checked_x509_meta_rc_typed
        (x509_checked_x509_validate_into_typed buf pos n flags max_cert max_exts
          x509_checked_x509_meta_new_typed) ∧
    (x509_checked_x509_valid_p_typed buf pos n flags max_cert max_exts = true ↔
      x509_checked_x509_validate_typed buf pos n flags max_cert max_exts > 0) ∧
    (x509_checked_x509_validate_checked_typed buf pos n flags max_cert max_exts =
      let r := x509_checked_x509_validate_typed buf pos n flags max_cert max_exts
      if r > 0 then ResultResult.result_ok r else ResultResult.result_err (x509_checked_x509_err_msg_typed r)) := by
  refine ⟨?_, ?_, ?_⟩
  · unfold x509_checked_x509_validate_typed
    by_cases h1 : (if _h : (!x509_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
                   else if _h : (!x509_checked_x509_flags_valid_p_typed flags) = true then true
                   else if _h : max_cert < 1 then true
                   else if _h : max_exts < 0 then true else decide (max_exts > 32)) = true
    · conv => rhs; unfold x509_checked_x509_validate_into_typed
      simp only [meta_new_len, show ¬ ((16 : Int) < 16) by omega, h1, ↓reduceDIte]
      rw [meta_fail_rc _ (by rw [meta_new_len]; omega)]
    · by_cases h2 : n = 0
      · conv => rhs; unfold x509_checked_x509_validate_into_typed
        simp only [meta_new_len, show ¬ ((16 : Int) < 16) by omega, h1, Bool.false_eq_true, ↓reduceDIte]
        simp only [h2, ↓reduceDIte]
        rw [meta_fail_rc _ (by rw [meta_new_len]; omega)]
      · by_cases h3 : ((!x509_checked_flag_set_p_typed flags 4) && decide (n > max_cert)) = true
        · conv => rhs; unfold x509_checked_x509_validate_into_typed
          simp only [meta_new_len, show ¬ ((16 : Int) < 16) by omega, h1, h2, h3, Bool.false_eq_true, ↓reduceDIte]
          rw [meta_fail_rc _ (by rw [meta_new_len]; omega)]
        · simp only [h1, h2, h3, Bool.false_eq_true, ↓reduceDIte]
  · unfold x509_checked_x509_valid_p_typed; simp only [decide_eq_true_eq]
  · unfold x509_checked_x509_validate_checked_typed
    by_cases hr : x509_checked_x509_validate_typed buf pos n flags max_cert max_exts > 0
    · simp only [hr, ↓reduceDIte, ↓reduceIte]
    · simp only [hr, ↓reduceDIte, ↓reduceIte]

/-! ## Section 5: Concrete End-to-End Witnesses (All 15 Error Codes, Valid Certs & Encoder Roundtrips) -/

private def eval_validate_tbs_tail_into (buf : List Int) (cert_end ver ser_vp ser_end tsig_end iss_end
    val_vp val_end tbs_end max_exts : Int) (mt : List Int) : List Int :=
  let nb := x509_checked_parse_time_tlv_typed buf val_vp val_end
  if nb < 0 then x509_checked_meta_fail_typed mt nb
  else
    let p2 := x509_checked_time_tlv_next_typed buf val_vp
    let na := x509_checked_parse_time_tlv_typed buf p2 val_end
    if na < 0 then x509_checked_meta_fail_typed mt na
    else if ((!(decide (x509_checked_time_tlv_next_typed buf p2 = val_end))) || decide (nb > na))
    then x509_checked_meta_fail_typed mt (-10)
    else
      let sub_end := eval_validate_name buf val_end tbs_end true
      if sub_end < 0 then x509_checked_meta_fail_typed mt sub_end
      else
        let spki_end := eval_validate_spki buf sub_end tbs_end
        if spki_end < 0 then x509_checked_meta_fail_typed mt spki_end
        else
          let opt := eval_validate_tbs_opt buf spki_end tbs_end ver max_exts
          if opt < 0 then x509_checked_meta_fail_typed mt opt
          else if (decide (x509_checked_der_len_val_typed buf (val_end + 1) = 0) &&
                   !decide (Int.fdiv opt 536870912 = 1))
          then x509_checked_meta_fail_typed mt (-5)
          else
            let opt_lo := Int.fmod opt 536870912
            let cc := Int.fdiv opt_lo 4194304
            let ca_val := if cc = 0 then -1 else if cc = 100 then 100 else cc - 1
            let s15 := Int.fmod opt_lo 4194304
            let m0 := x509_checked_meta_write_lo_typed mt cert_end ver ser_vp ser_end ser_end tsig_end nb na
            x509_checked_meta_write_hi_typed m0 tsig_end iss_end val_end sub_end sub_end spki_end ca_val s15

private theorem eval_validate_tbs_tail_into_eq (buf : List Int) (cert_end ver ser_vp ser_end tsig_end iss_end
    val_vp val_end tbs_end max_exts : Int) (mt : List Int) :
    x509_checked_validate_tbs_tail_into_typed buf cert_end ver ser_vp ser_end tsig_end iss_end
      val_vp val_end tbs_end max_exts mt =
    eval_validate_tbs_tail_into buf cert_end ver ser_vp ser_end tsig_end iss_end
      val_vp val_end tbs_end max_exts mt := by
  unfold x509_checked_validate_tbs_tail_into_typed eval_validate_tbs_tail_into
  simp only [eval_validate_name_eq, eval_validate_spki_eq, eval_validate_tbs_opt_eq, dite_eq_ite]

private def eval_validate_tbs_into (buf : List Int) (tvp tbs_end osig_end cert_end flags max_exts : Int)
    (mt : List Int) : List Int :=
  let ver := x509_checked_parse_version_typed buf tvp tbs_end flags
  if ver < 0 then x509_checked_meta_fail_typed mt ver
  else
    let p_ser := x509_checked_version_next_typed buf tvp ver
    let ser_vp := x509_checked_validate_serial_typed buf p_ser tbs_end flags
    if ser_vp < 0 then x509_checked_meta_fail_typed mt ser_vp
    else
      let ser_end := ser_vp + x509_checked_der_len_val_typed buf (p_ser + 1)
      let tsig_end := eval_validate_alg_id buf ser_end tbs_end
      if tsig_end < 0 then x509_checked_meta_fail_typed mt tsig_end
      else if !eval_slice_eq buf ser_end tsig_end tbs_end osig_end then x509_checked_meta_fail_typed mt (-7)
      else
        let iss_end := eval_validate_name buf tsig_end tbs_end false
        if iss_end < 0 then x509_checked_meta_fail_typed mt iss_end
        else
          let val_vp := x509_checked_x509_der_read_tlv_typed buf iss_end tbs_end 48 (-10)
          if val_vp < 0 then x509_checked_meta_fail_typed mt val_vp
          else
            let val_end := val_vp + x509_checked_der_len_val_typed buf (iss_end + 1)
            eval_validate_tbs_tail_into buf cert_end ver ser_vp ser_end tsig_end iss_end
              val_vp val_end tbs_end max_exts mt

private theorem eval_validate_tbs_into_eq (buf : List Int) (tvp tbs_end osig_end cert_end flags max_exts : Int)
    (mt : List Int) :
    x509_checked_validate_tbs_into_typed buf tvp tbs_end osig_end cert_end flags max_exts mt =
      eval_validate_tbs_into buf tvp tbs_end osig_end cert_end flags max_exts mt := by
  unfold x509_checked_validate_tbs_into_typed eval_validate_tbs_into
  simp only [eval_validate_alg_id_eq, eval_slice_eq_eq, eval_validate_name_eq, eval_validate_tbs_tail_into_eq, dite_eq_ite]

private def eval_x509_validate_into (buf : List Int) (pos n flags max_cert max_exts : Int)
    (mt : List Int) : List Int :=
  if aI64VecLenTyped mt < 16 then mt
  else if (if !x509_checked_check_span_typed (aU8VecLenTyped buf) pos n then true
           else if !x509_checked_x509_flags_valid_p_typed flags then true
           else if max_cert < 1 then true
           else if max_exts < 0 then true
           else decide (max_exts > 32)) then x509_checked_meta_fail_typed mt (-1)
  else if n = 0 then x509_checked_meta_fail_typed mt (-2)
  else if ((!x509_checked_flag_set_p_typed flags 4) && decide (n > max_cert))
  then x509_checked_meta_fail_typed mt (-3)
  else
    let end_ := pos + n
    let cvp := x509_checked_x509_der_read_tlv_typed buf pos end_ 48 (-4)
    if cvp < 0 then x509_checked_meta_fail_typed mt cvp
    else
      let cert_end := cvp + x509_checked_der_len_val_typed buf (pos + 1)
      if cert_end - pos > max_cert then x509_checked_meta_fail_typed mt (-3)
      else if x509_checked_outer_trailing_bad_p_typed flags cert_end end_
      then x509_checked_meta_fail_typed mt (-4)
      else
        let tvp := x509_checked_x509_der_read_tlv_typed buf cvp cert_end 48 (-5)
        if tvp < 0 then x509_checked_meta_fail_typed mt tvp
        else
          let tbs_end := tvp + x509_checked_der_len_val_typed buf (cvp + 1)
          let osig_end := eval_validate_alg_id buf tbs_end cert_end
          if osig_end < 0 then x509_checked_meta_fail_typed mt osig_end
          else
            let svp := x509_checked_x509_der_read_tlv_typed buf osig_end cert_end 3 (-5)
            if svp < 0 then x509_checked_meta_fail_typed mt svp
            else
              let svl := x509_checked_der_len_val_typed buf (osig_end + 1)
              let sig_end := svp + svl
              if x509_checked_outer_sig_bad_p_typed sig_end cert_end svl (x509_checked_get_u8_typed buf svp)
              then x509_checked_meta_fail_typed mt (-5)
              else eval_validate_tbs_into buf tvp tbs_end osig_end cert_end flags max_exts mt

private theorem eval_x509_validate_into_eq (buf : List Int) (pos n flags max_cert max_exts : Int)
    (mt : List Int) :
    x509_checked_x509_validate_into_typed buf pos n flags max_cert max_exts mt =
      eval_x509_validate_into buf pos n flags max_cert max_exts mt := by
  unfold x509_checked_x509_validate_into_typed eval_x509_validate_into
  simp only [eval_validate_alg_id_eq, eval_validate_tbs_into_eq, dite_eq_ite]

private def eval_x509_validate (buf : List Int) (pos n flags max_cert max_exts : Int) : Int :=
  if (if !x509_checked_check_span_typed (aU8VecLenTyped buf) pos n then true
      else if !x509_checked_x509_flags_valid_p_typed flags then true
      else if max_cert < 1 then true
      else if max_exts < 0 then true
      else decide (max_exts > 32)) then -1
  else if n = 0 then -2
  else if ((!x509_checked_flag_set_p_typed flags 4) && decide (n > max_cert)) then -3
  else x509_checked_x509_meta_rc_typed
         (eval_x509_validate_into buf pos n flags max_cert max_exts x509_checked_x509_meta_new_typed)

private theorem eval_x509_validate_eq (buf : List Int) (pos n flags max_cert max_exts : Int) :
    x509_checked_x509_validate_typed buf pos n flags max_cert max_exts =
      eval_x509_validate buf pos n flags max_cert max_exts := by
  unfold x509_checked_x509_validate_typed eval_x509_validate
  simp only [eval_x509_validate_into_eq, dite_eq_ite]

private def eval_encode_san_dns_check (dns : List Int) (pos n dst_len dst_off : Int) : Int :=
  if ((((!x509_checked_check_span_typed (aU8VecLenTyped dns) pos n) || decide (dst_len < 0)) || decide (dst_off < 0)) || decide (dst_off > dst_len))
  then -1
  else if (if n < 1 then true else !eval_san_dns_ok_loop dns pos (pos + n) n.toNat) then -15
  else
    let sz := x509_checked_x509_encode_san_dns_size_typed n
    if (decide (sz < 0) || decide (sz > dst_len - dst_off)) then -1 else sz

private theorem eval_encode_san_dns_check_eq (dns : List Int) (pos n dst_len dst_off : Int) :
    x509_checked_x509_encode_san_dns_check_typed dns pos n dst_len dst_off =
      eval_encode_san_dns_check dns pos n dst_len dst_off := by
  unfold x509_checked_x509_encode_san_dns_check_typed eval_encode_san_dns_check
  simp only [eval_san_dns_ok_loop_eq, dite_eq_ite]

private def eval_encode_san_dns_into (dns : List Int) (pos n : Int) (dst : List Int) (dst_off : Int) : List Int :=
  let sz := eval_encode_san_dns_check dns pos n (aU8VecLenTyped dst) dst_off
  if sz < 0 then dst
  else if n < 0 then dst
  else
    let inner := x509_checked_x509_der_tlv_total_size_typed n
    let lsz_o := x509_checked_x509_der_len_size_typed inner
    let lsz_i := x509_checked_x509_der_len_size_typed n
    let d0 := x509_checked_write_der_len_typed (x509_checked_put_u8_typed dst dst_off 48) (dst_off + 1) inner
    let p1 := dst_off + 1 + lsz_o
    let d1 := x509_checked_write_der_len_typed (x509_checked_put_u8_typed d0 p1 130) (p1 + 1) n
    let p2 := p1 + 1 + lsz_i
    eval_copy_u8_loop dns pos (pos + n) d1 p2 n.toNat

private theorem eval_encode_san_dns_into_eq (dns : List Int) (pos n : Int) (dst : List Int) (dst_off : Int) :
    x509_checked_x509_encode_san_dns_into_typed dns pos n dst dst_off =
      eval_encode_san_dns_into dns pos n dst dst_off := by
  unfold x509_checked_x509_encode_san_dns_into_typed eval_encode_san_dns_into
  simp only [eval_encode_san_dns_check_eq, eval_copy_u8_loop_eq, dite_eq_ite]

private def dTlv (tag : Int) (body : List Int) : List Int :=
  let n : Int := body.length
  if n < 128 then tag :: n :: body
  else if n < 256 then tag :: 129 :: n :: body
  else tag :: 130 :: (Int.fdiv n 256) :: (Int.fmod n 256) :: body

private def wAlg256 : List Int := dTlv 48 (dTlv 6 [42, 134, 72, 134, 247, 13, 1, 1, 11] ++ [5, 0])
private def wAlg384 : List Int := dTlv 48 (dTlv 6 [42, 134, 72, 134, 247, 13, 1, 1, 12] ++ [5, 0])
private def wName : List Int := dTlv 48 (dTlv 49 (dTlv 48 (dTlv 6 [85, 4, 3] ++ dTlv 19 [67, 65])))
private def wUtc24 : List Int := dTlv 23 [50, 52, 48, 50, 50, 57, 48, 48, 48, 48, 48, 48, 90]
private def wUtc25 : List Int := dTlv 23 [50, 53, 48, 49, 48, 49, 48, 48, 48, 48, 48, 48, 90]
private def wUtc26 : List Int := dTlv 23 [50, 54, 48, 49, 48, 49, 48, 48, 48, 48, 48, 48, 90]
private def wGen50 : List Int := dTlv 24 [50, 48, 53, 48, 48, 49, 48, 49, 48, 48, 48, 48, 48, 48, 90]
private def wGen49 : List Int := dTlv 24 [50, 48, 52, 57, 49, 50, 51, 49, 50, 51, 53, 57, 53, 57, 90]
private def wValOk : List Int := dTlv 48 (wUtc24 ++ wGen50)
private def wSpki : List Int := dTlv 48 (wAlg256 ++ dTlv 3 [0, 1, 2, 3])
private def wSig : List Int := dTlv 3 [0, 170, 187]
private def wV3 : List Int := dTlv 160 [2, 1, 2]
private def wV2 : List Int := dTlv 160 [2, 1, 1]
private def wExt (oid crit val : List Int) : List Int := dTlv 48 (dTlv 6 oid ++ crit ++ dTlv 4 val)
private def wBcCa (pl : List Int) : List Int := wExt [85, 29, 19] [1, 1, 255] (dTlv 48 ([1, 1, 255] ++ pl))
private def wBcLeaf : List Int := wExt [85, 29, 19] [1, 1, 255] [48, 0]
private def wKu (bs : List Int) : List Int := wExt [85, 29, 15] [1, 1, 255] (dTlv 3 bs)
private def wSan (gns : List Int) : List Int := wExt [85, 29, 17] [] (dTlv 48 gns)
private def wExts (es : List Int) : List Int := dTlv 163 (dTlv 48 es)
private def wCertNames (ver ser tsig iss val sub opt osig sigv : List Int) : List Int :=
  dTlv 48 (dTlv 48 (ver ++ ser ++ tsig ++ iss ++ val ++ sub ++ wSpki ++ opt) ++ osig ++ sigv)
private def wCert (ver ser tsig val opt osig sigv : List Int) : List Int :=
  wCertNames ver ser tsig wName val wName opt osig sigv

set_option maxRecDepth 4096 in
/-- CONCRETE WITNESSES: End-to-end DER certificate witnesses pinning ALL 15 error codes (`-1..-15`)
    plus Round-2 audit guards (constructed SAN `0xA2`/`0xA7`, critical NameConstraints/SKI/AKI `-14`,
    empty EKU `-12`, non-canonical/undefined-bit KU & `pathLen` without `keyCertSign` `-13`,
    empty issuer/subject & CN NUL & bad AlgId `-5`, 21-octet serial `-9`). -/
theorem x509_all_15_error_codes_pinned :
    let v1 := wCert [] [2, 1, 1] wAlg256 wValOk [] wAlg256 wSig
    let cBadSig := wCert [] [2, 1, 1] wAlg256 wValOk [] wAlg256 (dTlv 3 [1, 170])
    let cExpV1 := wCert (dTlv 160 [2, 1, 0]) [2, 1, 1] wAlg256 wValOk [] wAlg256 wSig
    let cAlgSub := wCert wV3 [2, 1, 1] wAlg256 wValOk [] wAlg384 wSig
    let cV1Uid := wCert [] [2, 1, 1] wAlg256 wValOk (dTlv 129 [0, 1]) wAlg256 wSig
    let cV2Ext := wCert wV2 [2, 1, 1] wAlg256 wValOk (wExts wBcLeaf) wAlg256 wSig
    let cSer0 := wCert [] [2, 1, 0] wAlg256 wValOk [] wAlg256 wSig
    let cInvVal := wCert [] [2, 1, 1] wAlg256 (dTlv 48 (wUtc26 ++ wUtc25)) [] wAlg256 wSig
    let cDupBc := wCert wV3 [2, 1, 1] wAlg256 wValOk (wExts (wBcLeaf ++ wBcCa [])) wAlg256 wSig
    let cCritF := wCert wV3 [2, 1, 1] wAlg256 wValOk (wExts (wExt [85, 29, 19] [1, 1, 0] [48, 0])) wAlg256 wSig
    let cKuNoCa := wCert wV3 [2, 1, 1] wAlg256 wValOk (wExts (wBcLeaf ++ wKu [2, 4])) wAlg256 wSig
    let cUnkCrit := wCert wV3 [2, 1, 1] wAlg256 wValOk (wExts (wExt [85, 29, 30] [1, 1, 255] [48, 0])) wAlg256 wSig
    let cSanNul := wCert wV3 [2, 1, 1] wAlg256 wValOk (wExts (wSan (dTlv 130 [97, 0, 98]))) wAlg256 wSig
    let badCn := dTlv 48 (dTlv 49 (dTlv 48 (dTlv 6 [85, 4, 3] ++ dTlv 19 [65, 0, 66])))
    let cn2c := dTlv 48 (dTlv 49 (dTlv 48 (dTlv 6 [85, 4, 3] ++ dTlv 44 [101])))
    let cCn2c := wCertNames [] [2, 1, 1] wAlg256 wName wValOk cn2c [] wAlg256 wSig
    let algN1 := dTlv 48 (dTlv 6 [85, 4, 3] ++ [5, 1, 0])
    let algT0 := dTlv 48 (dTlv 6 [85, 4, 3] ++ [0, 0])
    let alg25 := dTlv 48 (dTlv 6 [85, 4, 3] ++ [37, 0])
    x509_checked_x509_validate_typed v1 0 v1.length 8 4096 32 = -1 ∧
    x509_checked_x509_validate_typed v1 0 v1.length 0 4096 33 = -1 ∧
    x509_checked_x509_validate_typed ([] : List Int) 0 0 0 4096 32 = -2 ∧
    x509_checked_x509_validate_typed v1 0 (v1.length - 1) 0 4096 32 = -2 ∧
    x509_checked_x509_validate_typed [48, 128, 0, 0] 0 4 0 4096 32 = -3 ∧
    x509_checked_x509_validate_typed v1 0 v1.length 0 10 32 = -3 ∧
    x509_checked_x509_validate_typed [49, 0] 0 2 0 4096 32 = -4 ∧
    x509_checked_x509_validate_typed (v1 ++ [99]) 0 (v1.length + 1) 0 4096 32 = -4 ∧
    x509_checked_x509_validate_typed cBadSig 0 cBadSig.length 0 4096 32 = -5 ∧
    x509_checked_x509_validate_typed cCn2c 0 cCn2c.length 0 4096 32 = -5 ∧
    x509_checked_validate_name_typed [48, 0] 0 2 false = -5 ∧
    x509_checked_validate_name_typed badCn 0 badCn.length true = -5 ∧
    x509_checked_validate_alg_id_typed algN1 0 algN1.length = -5 ∧
    x509_checked_validate_alg_id_typed algT0 0 algT0.length = -5 ∧
    x509_checked_validate_alg_id_typed alg25 0 alg25.length = -5 ∧
    x509_checked_x509_validate_typed cExpV1 0 cExpV1.length 0 4096 32 = -6 ∧
    x509_checked_x509_validate_typed v1 0 v1.length 1 4096 32 = -6 ∧
    x509_checked_x509_validate_typed cAlgSub 0 cAlgSub.length 0 4096 32 = -7 ∧
    x509_checked_x509_validate_typed cV1Uid 0 cV1Uid.length 0 4096 32 = -8 ∧
    x509_checked_x509_validate_typed cV2Ext 0 cV2Ext.length 0 4096 32 = -8 ∧
    x509_checked_x509_validate_typed cSer0 0 cSer0.length 0 4096 32 = -9 ∧
    x509_checked_x509_validate_typed cInvVal 0 cInvVal.length 0 4096 32 = -10 ∧
    x509_checked_x509_validate_typed cDupBc 0 cDupBc.length 0 4096 32 = -11 ∧
    x509_checked_x509_validate_typed cCritF 0 cCritF.length 0 4096 32 = -12 ∧
    x509_checked_x509_validate_eku_typed [48, 0] 0 2 = -12 ∧
    x509_checked_x509_validate_typed cKuNoCa 0 cKuNoCa.length 0 4096 32 = -13 ∧
    x509_checked_x509_validate_key_usage_typed [3, 2, 0, 128] 0 4 = -13 ∧
    x509_checked_x509_validate_key_usage_typed [3, 3, 0, 0, 1] 0 5 = -13 ∧
    x509_checked_x509_validate_typed cUnkCrit 0 cUnkCrit.length 0 4096 32 = -14 ∧
    x509_checked_x509_validate_typed cSanNul 0 cSanNul.length 0 4096 32 = -15 ∧
    x509_checked_x509_validate_san_typed (dTlv 48 (dTlv 162 [97, 46, 99])) 0 7 = -15 ∧
    x509_checked_x509_validate_san_typed (dTlv 48 (dTlv 167 [1, 2, 3, 4])) 0 8 = -15 ∧
    x509_checked_x509_validate_san_typed (dTlv 48 (dTlv 160 [48, 128, 0, 0])) 0 8 = -15 ∧
    x509_checked_x509_validate_san_typed (dTlv 48 (dTlv 163 [48, 128, 0, 0])) 0 8 = -3 := by
  dsimp only
  simp only [eval_x509_validate_eq, eval_validate_name_eq, eval_validate_alg_id_eq,
             eval_validate_eku_eq, eval_validate_san_eq]
  decide

set_option maxRecDepth 4096 in
/-- CONCRETE WITNESSES: End-to-end valid X.509 v3 CA (ALL 16 metadata slots `0..15` verified!),
    v3 leaf (BasicConstraints + KeyUsage + SAN DNS/IPv4/IPv6/rfc822/URI/OID/otherName/directoryName/ediPartyName + critical EKU),
    empty subject with critical SAN (RFC 5280 §4.1.2.6), v1, v2 (with uniqueIDs), non-critical unknown
    extension, zero serial under `FLAG-ALLOW-ZERO-SERIAL`, and DER bundle streaming (`FLAG-ALLOW-TRAILING`). -/
theorem x509_end_to_end_valid_certs_witnesses :
    let cCa := wCert wV3 [2, 1, 42] wAlg256 wValOk (wExts (wBcCa [2, 1, 2] ++ wKu [1, 6])) wAlg256 wSig
    let cLeaf := wCert wV3 [2, 2, 0, 128] wAlg256 wValOk
                   (wExts (wBcLeaf ++ wKu [5, 160] ++
                     wSan (dTlv 130 [103, 46, 99, 111, 109] ++
                           dTlv 135 [192, 0, 2, 1] ++
                           dTlv 135 [32, 1, 13, 184, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1] ++
                           dTlv 129 [97, 64, 98] ++ dTlv 134 [104, 116, 116, 112, 58, 47, 47, 97] ++
                           dTlv 136 [85, 4, 3] ++
                           dTlv 160 (dTlv 6 [85, 4, 3] ++ dTlv 160 (dTlv 12 [111, 107])) ++
                           dTlv 164 wName ++
                           dTlv 165 (dTlv 161 (dTlv 12 [111, 107]))) ++
                     wExt [85, 29, 37] [1, 1, 255] (dTlv 48 (dTlv 6 [43, 6, 1, 5, 5, 7, 3, 1]))))
                   wAlg256 wSig
    let cEmpSubOk := wCertNames wV3 [2, 1, 3] wAlg256 wName wValOk [48, 0]
                       (wExts (wExt [85, 29, 17] [1, 1, 255] (dTlv 48 (dTlv 130 [97, 46, 105, 111])))) wAlg256 wSig
    let cV1 := wCert [] [2, 1, 7] wAlg256 wValOk [] wAlg256 wSig
    let cV2 := wCert wV2 [2, 1, 9] wAlg256 wValOk (dTlv 129 [0, 17] ++ dTlv 130 [0, 34]) wAlg256 wSig
    let cSer0 := wCert [] [2, 1, 0] wAlg256 wValOk [] wAlg256 wSig
    let cUnkNc := wCert wV3 [2, 1, 1] wAlg256 wValOk (wExts (wExt [85, 29, 30] [] [48, 0])) wAlg256 wSig
    let mCa := x509_checked_x509_validate_into_typed cCa 0 cCa.length 1 4096 32 x509_checked_x509_meta_new_typed
    aI64VecRefTyped mCa 0 = 176 ∧
    aI64VecRefTyped mCa 0 = cCa.length ∧
    aI64VecRefTyped mCa 1 = 2 ∧
    aI64VecRefTyped mCa 2 = 13 ∧
    aI64VecRefTyped mCa 3 = 14 ∧
    aI64VecRefTyped mCa 4 = 14 ∧
    aI64VecRefTyped mCa 5 = 29 ∧
    aI64VecRefTyped mCa 6 = 20240229000000 ∧
    aI64VecRefTyped mCa 7 = 20500101000000 ∧
    aI64VecRefTyped mCa 8 = 29 ∧
    aI64VecRefTyped mCa 9 = 44 ∧
    aI64VecRefTyped mCa 10 = 78 ∧
    aI64VecRefTyped mCa 11 = 93 ∧
    aI64VecRefTyped mCa 12 = 93 ∧
    aI64VecRefTyped mCa 13 = 116 ∧
    aI64VecRefTyped mCa 14 = 2 ∧
    aI64VecRefTyped mCa 15 = 2 * 65536 + 1536 ∧
    x509_checked_x509_validate_typed cLeaf 0 cLeaf.length 1 4096 32 = cLeaf.length ∧
    x509_checked_x509_validate_typed cEmpSubOk 0 cEmpSubOk.length 1 4096 32 = cEmpSubOk.length ∧
    x509_checked_x509_validate_typed cV1 0 cV1.length 0 4096 32 = cV1.length ∧
    x509_checked_x509_validate_typed cV2 0 cV2.length 0 4096 32 = cV2.length ∧
    x509_checked_x509_validate_typed cSer0 0 cSer0.length 2 4096 32 = cSer0.length ∧
    x509_checked_x509_validate_typed cUnkNc 0 cUnkNc.length 1 4096 32 = cUnkNc.length ∧
    x509_checked_x509_validate_typed (cV1 ++ [77, 88]) 0 (cV1.length + 2) 4 4096 32 = cV1.length := by
  dsimp only
  simp only [eval_x509_validate_eq, eval_x509_validate_into_eq]
  decide

set_option maxRecDepth 4096 in
/-- CONCRETE WITNESSES: Canonical checked DER encoder roundtrip recovery (`Validity`, `BasicConstraints`,
    `KeyUsage`, `SAN dNSName`), untouched `dst` on error, and 61-bit boundary witnesses. -/
theorem x509_encoders_roundtrip_and_untouched_witnesses :
    let vb := x509_checked_x509_encode_validity_into_typed 20240229000000 20500101000000 (aU8VecMakeTyped 34 0) 0
    let bc0 := x509_checked_x509_encode_basic_constraints_into_typed false (-1) (aU8VecMakeTyped 2 0) 0
    let bc1 := x509_checked_x509_encode_basic_constraints_into_typed true (-1) (aU8VecMakeTyped 5 0) 0
    let bc2 := x509_checked_x509_encode_basic_constraints_into_typed true 3 (aU8VecMakeTyped 8 0) 0
    let ku1 := x509_checked_x509_encode_key_usage_into_typed 1536 (aU8VecMakeTyped 4 0) 0
    let ku2 := x509_checked_x509_encode_key_usage_into_typed (128 * 256 + 128) (aU8VecMakeTyped 5 0) 0
    let dns : List Int := [97, 112, 105, 46, 101, 120, 46, 99, 111, 109]
    let san := x509_checked_x509_encode_san_dns_into_typed dns 0 10 (aU8VecMakeTyped 14 0) 0
    x509_checked_parse_time_tlv_typed vb 2 34 = 20240229000000 ∧
    x509_checked_parse_time_tlv_typed vb 17 34 = 20500101000000 ∧
    x509_checked_x509_parse_time_utc_typed vb 4 13 = 20240229000000 ∧
    x509_checked_x509_parse_time_gen_typed vb 19 15 = 20500101000000 ∧
    x509_checked_x509_validate_basic_constraints_typed bc0 0 2 = 0 ∧
    x509_checked_x509_validate_basic_constraints_typed bc1 0 5 = 100 ∧
    x509_checked_x509_validate_basic_constraints_typed bc2 0 8 = 4 ∧
    ku1 = [3, 2, 1, 6] ∧
    x509_checked_x509_validate_key_usage_typed ku1 0 4 = 1536 ∧
    x509_checked_x509_validate_key_usage_typed ku2 0 5 = 128 * 256 + 128 ∧
    x509_checked_x509_validate_san_typed san 0 14 = 0 ∧
    x509_checked_x509_encode_validity_into_typed 20260101000000 20250101000000 [9, 9, 9, 9] 0 = [9, 9, 9, 9] ∧
    x509_checked_x509_encode_basic_constraints_into_typed false 0 [9, 9] 0 = [9, 9] ∧
    x509_checked_x509_encode_key_usage_into_typed 0 [9, 9, 9, 9] 0 = [9, 9, 9, 9] ∧
    x509_checked_x509_encode_san_dns_into_typed [97, 0, 98] 0 3 [9, 9, 9, 9] 0 = [9, 9, 9, 9] ∧
    x509_checked_add_bounded_typed 1152921504606846974 1 = 1152921504606846975 ∧
    x509_checked_add_bounded_typed 1152921504606846975 1 = -1 ∧
    x509_checked_x509_der_tlv_total_size_typed 2147483647 = 2147483653 ∧
    x509_checked_x509_der_tlv_total_size_typed 2147483648 = -1 ∧
    x509_checked_x509_encode_san_dns_size_typed 0 = -15 ∧
    x509_checked_x509_encode_san_dns_size_typed 2147483648 = -1 := by
  dsimp only
  simp only [eval_encode_san_dns_into_eq, eval_validate_san_eq]
  decide

/-! ## Section 6: Complete Axiom Audit (100% of Public Theorems) -/

#print axioms x509_meta_new_exact
#print axioms x509_meta_fail_clears_all_spans
#print axioms x509_flags_bounds_exact
#print axioms x509_der_read_len_nonmalleable_universal
#print axioms x509_validate_into_undersized_meta_universal
#print axioms x509_validate_into_reused_overwrite_universal
#print axioms x509_version_explicit_v1_and_reqv3_universal
#print axioms x509_alg_substitution_impossibility_universal
#print axioms x509_v1_v2_version_gated_fields_universal
#print axioms x509_serial_strict_universal
#print axioms x509_validity_inverted_and_calendar_universal
#print axioms x509_basic_constraints_rules_universal
#print axioms x509_key_cert_sign_without_ca_universal
#print axioms x509_unknown_critical_ext_universal
#print axioms x509_san_nul_cve_2009_2408_and_ip_universal
#print axioms x509_name_and_alg_id_strict_universal
#print axioms x509_61bit_range_safety_universal
#print axioms x509_cap_monotonicity_universal
#print axioms x509_wrapper_propagation_universal
#print axioms x509_all_15_error_codes_pinned
#print axioms x509_end_to_end_valid_certs_witnesses
#print axioms x509_encoders_roundtrip_and_untouched_witnesses

end X509CheckedProof
