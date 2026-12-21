-- @alien-proof: extracted
/-
  PemCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/pem_checked.aln` (RFC 7468 Strict PEM Validator, Non-Malleable
  Standard Base64 Decoder & Canonical 64-Col Encoder), extracted mechanically into
  `PemCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import PemCheckedExtracted

namespace PemCheckedProof
open AlienPrelude PemCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Universal Base64, Flags, Undersized-Meta & Overwrite Independence -/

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

private theorem put_i64_len (mt : List Int) (i v : Int) :
    aI64VecLenTyped (pem_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold pem_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_eq (mt : List Int) (i v : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped mt) :
    pem_checked_put_i64_typed mt i v = aI64VecSetTyped mt i v := by
  unfold pem_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (pem_checked_put_i64_typed mt i v) i = v := by
  rw [put_i64_eq mt i v h0 h1]; exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (pem_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold pem_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (pem_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold pem_checked_meta_write_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_fail_len (mt : List Int) (err : Int) :
    aI64VecLenTyped (pem_checked_meta_fail_typed mt err) = aI64VecLenTyped mt := by
  unfold pem_checked_meta_fail_typed
  exact meta_write_len mt err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)

private theorem meta_write_ref (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) (i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (pem_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold pem_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem meta_write_rc (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    pem_checked_pem_meta_rc_typed (pem_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = s0 := by
  unfold pem_checked_pem_meta_rc_typed pem_checked_get_i64_typed
  rw [meta_write_len]
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte,
             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
  simpa using meta_write_ref mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 0 (by omega) (by omega)

private theorem meta_fail_rc (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt) (err : Int) :
    pem_checked_pem_meta_rc_typed (pem_checked_meta_fail_typed mt err) = err := by
  unfold pem_checked_meta_fail_typed
  exact meta_write_rc mt hm err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)

private theorem meta_write_indep (mt1 mt2 : List Int)
    (hm1 : 10 ≤ aI64VecLenTyped mt1) (hm2 : 10 ≤ aI64VecLenTyped mt2)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (pem_checked_meta_write_typed mt1 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    aI64VecRefTyped (pem_checked_meta_write_typed mt2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i := by
  rw [meta_write_ref mt1 hm1 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i hi0 hi1,
      meta_write_ref mt2 hm2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i hi0 hi1]

private theorem meta_fail_indep (mt1 mt2 : List Int)
    (hm1 : 10 ≤ aI64VecLenTyped mt1) (hm2 : 10 ≤ aI64VecLenTyped mt2)
    (err i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (pem_checked_meta_fail_typed mt1 err) i =
    aI64VecRefTyped (pem_checked_meta_fail_typed mt2 err) i := by
  unfold pem_checked_meta_fail_typed
  exact meta_write_indep mt1 mt2 hm1 hm2 err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) i hi0 hi1

private theorem scan_body_into_len_nat (k : Nat) :
    ∀ (buf : List Int) (cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev : Int)
      (mt : List Int),
    aI64VecLenTyped (pem_checked_scan_body_into_typed buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt (↑k) (by omega)) =
      aI64VecLenTyped mt := by
  induction k with
  | zero =>
    intro buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt
    unfold pem_checked_scan_body_into_typed
    by_cases h1 : cur ≥ cap <;> simp only [h1, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    · exact meta_fail_len _ _
    · exact meta_fail_len _ _
  | succ m ih =>
    intro buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt
    conv => lhs; unfold pem_checked_scan_body_into_typed
    by_cases h1 : cur ≥ cap
    · simp only [h1, ↓reduceDIte]; exact meta_fail_len _ _
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases h5 : pem_checked_has_5_hyphens_p_typed buf cur cap = true
      · simp only [h5, ↓reduceDIte]
        by_cases hle : pem_checked_scan_line_end_typed buf cur end_ cap flags < 0
        · simp only [hle, ↓reduceDIte]; exact meta_fail_len _ _
        · simp only [hle, ↓reduceDIte]
          by_cases hd : pem_checked_validate_end_line_typed buf cur (pem_checked_scan_line_end_typed buf cur end_ cap flags) end_ ls le_ st cnt flags max_der < 0
          · simp only [hd, ↓reduceDIte]; exact meta_fail_len _ _
          · simp only [hd, ↓reduceDIte]; exact meta_write_len _ _ _ _ _ _ _ _ _ _ _
      · simp only [h5, Bool.false_eq_true, ↓reduceDIte]
        by_cases h5e : (if _h : cap < end_ then pem_checked_has_5_hyphens_p_typed buf cur end_ else false) = true
        · simp only [h5e, ↓reduceDIte]; exact meta_fail_len _ _
        · simp only [h5e, Bool.false_eq_true, ↓reduceDIte]
          by_cases hps : (!decide (Int.fmod (Int.fdiv st 4) 4 = 0)) = true
          · simp only [hps, ↓reduceDIte]; exact meta_fail_len _ _
          · simp only [hps, Bool.false_eq_true, ↓reduceDIte]
            by_cases hprev : ((pem_checked_flag_set_p_typed flags 8 && decide (prev ≥ 0)) && !decide (prev = 64)) = true
            · simp only [hprev, ↓reduceDIte]; exact meta_fail_len _ _
            · simp only [hprev, Bool.false_eq_true, ↓reduceDIte]
              by_cases hpk : pem_checked_scan_b64_line_typed buf cur end_ cap flags st < 0
              · simp only [hpk, ↓reduceDIte]; exact meta_fail_len _ _
              · simp only [hpk, ↓reduceDIte]
                generalize pem_checked_scan_b64_line_typed buf cur end_ cap flags st = pk
                by_cases hll : Int.fdiv pk 1024 - cur ≤ 0
                · simp only [hll, ↓reduceDIte]; exact meta_fail_len _ _
                · simp only [hll, ↓reduceDIte]
                  by_cases h64 : (pem_checked_flag_set_p_typed flags 8 && decide (Int.fdiv pk 1024 - cur > 64)) = true
                  · simp only [h64, ↓reduceDIte]; exact meta_fail_len _ _
                  · simp only [h64, Bool.false_eq_true, ↓reduceDIte]
                    by_cases hmd : 3 * Int.fdiv (cnt + (Int.fdiv pk 1024 - cur)) 4 - 2 > max_der
                    · simp only [hmd, ↓reduceDIte]; exact meta_fail_len _ _
                    · simp only [hmd, ↓reduceDIte]; exact ih _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _

private theorem scan_body_into_len (buf : List Int) (cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev : Int)
    (mt : List Int) (rem : Int) (hrem : rem ≥ 0) :
    aI64VecLenTyped (pem_checked_scan_body_into_typed buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt rem hrem) =
      aI64VecLenTyped mt := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le hrem
  exact scan_body_into_len_nat k buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt

private theorem scan_body_into_indep_nat (k : Nat) :
    ∀ (buf : List Int) (cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev : Int)
      (mt1 mt2 : List Int) (_hm1 : 10 ≤ aI64VecLenTyped mt1) (_hm2 : 10 ≤ aI64VecLenTyped mt2)
      (i : Int) (_hi0 : 0 ≤ i) (_hi1 : i < 10),
    aI64VecRefTyped (pem_checked_scan_body_into_typed buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt1 (↑k) (by omega)) i =
    aI64VecRefTyped (pem_checked_scan_body_into_typed buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt2 (↑k) (by omega)) i := by
  induction k with
  | zero =>
    intro buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt1 mt2 hm1 hm2 i hi0 hi1
    unfold pem_checked_scan_body_into_typed
    by_cases h1 : cur ≥ cap <;> simp only [h1, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    · exact meta_fail_indep mt1 mt2 hm1 hm2 _ i hi0 hi1
    · exact meta_fail_indep mt1 mt2 hm1 hm2 _ i hi0 hi1
  | succ m ih =>
    intro buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt1 mt2 hm1 hm2 i hi0 hi1
    conv => lhs; unfold pem_checked_scan_body_into_typed
    conv => rhs; unfold pem_checked_scan_body_into_typed
    by_cases h1 : cur ≥ cap
    · simp only [h1, ↓reduceDIte]; exact meta_fail_indep mt1 mt2 hm1 hm2 _ i hi0 hi1
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases h5 : pem_checked_has_5_hyphens_p_typed buf cur cap = true
      · simp only [h5, ↓reduceDIte]
        by_cases hle : pem_checked_scan_line_end_typed buf cur end_ cap flags < 0
        · simp only [hle, ↓reduceDIte]; exact meta_fail_indep mt1 mt2 hm1 hm2 _ i hi0 hi1
        · simp only [hle, ↓reduceDIte]
          by_cases hd : pem_checked_validate_end_line_typed buf cur (pem_checked_scan_line_end_typed buf cur end_ cap flags) end_ ls le_ st cnt flags max_der < 0
          · simp only [hd, ↓reduceDIte]; exact meta_fail_indep mt1 mt2 hm1 hm2 _ i hi0 hi1
          · simp only [hd, ↓reduceDIte]; exact meta_write_indep mt1 mt2 hm1 hm2 _ _ _ _ _ _ _ _ _ _ i hi0 hi1
      · simp only [h5, Bool.false_eq_true, ↓reduceDIte]
        by_cases h5e : (if _h : cap < end_ then pem_checked_has_5_hyphens_p_typed buf cur end_ else false) = true
        · simp only [h5e, ↓reduceDIte]; exact meta_fail_indep mt1 mt2 hm1 hm2 _ i hi0 hi1
        · simp only [h5e, Bool.false_eq_true, ↓reduceDIte]
          by_cases hps : (!decide (Int.fmod (Int.fdiv st 4) 4 = 0)) = true
          · simp only [hps, ↓reduceDIte]; exact meta_fail_indep mt1 mt2 hm1 hm2 _ i hi0 hi1
          · simp only [hps, Bool.false_eq_true, ↓reduceDIte]
            by_cases hprev : ((pem_checked_flag_set_p_typed flags 8 && decide (prev ≥ 0)) && !decide (prev = 64)) = true
            · simp only [hprev, ↓reduceDIte]; exact meta_fail_indep mt1 mt2 hm1 hm2 _ i hi0 hi1
            · simp only [hprev, Bool.false_eq_true, ↓reduceDIte]
              by_cases hpk : pem_checked_scan_b64_line_typed buf cur end_ cap flags st < 0
              · simp only [hpk, ↓reduceDIte]; exact meta_fail_indep mt1 mt2 hm1 hm2 _ i hi0 hi1
              · simp only [hpk, ↓reduceDIte]
                generalize pem_checked_scan_b64_line_typed buf cur end_ cap flags st = pk
                by_cases hll : Int.fdiv pk 1024 - cur ≤ 0
                · simp only [hll, ↓reduceDIte]; exact meta_fail_indep mt1 mt2 hm1 hm2 _ i hi0 hi1
                · simp only [hll, ↓reduceDIte]
                  by_cases h64 : (pem_checked_flag_set_p_typed flags 8 && decide (Int.fdiv pk 1024 - cur > 64)) = true
                  · simp only [h64, ↓reduceDIte]; exact meta_fail_indep mt1 mt2 hm1 hm2 _ i hi0 hi1
                  · simp only [h64, Bool.false_eq_true, ↓reduceDIte]
                    by_cases hmd : 3 * Int.fdiv (cnt + (Int.fdiv pk 1024 - cur)) 4 - 2 > max_der
                    · simp only [hmd, ↓reduceDIte]; exact meta_fail_indep mt1 mt2 hm1 hm2 _ i hi0 hi1
                    · simp only [hmd, ↓reduceDIte]
                      exact ih _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ mt1 mt2 hm1 hm2 i hi0 hi1

private theorem scan_body_into_indep (buf : List Int) (cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev : Int)
    (mt1 mt2 : List Int) (hm1 : 10 ≤ aI64VecLenTyped mt1) (hm2 : 10 ≤ aI64VecLenTyped mt2)
    (rem : Int) (hrem : rem ≥ 0) (i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (pem_checked_scan_body_into_typed buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt1 rem hrem) i =
    aI64VecRefTyped (pem_checked_scan_body_into_typed buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt2 rem hrem) i := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le hrem
  exact scan_body_into_indep_nat k buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt1 mt2 hm1 hm2 i hi0 hi1

/-- Universal metadata constructor invariant: `pem-meta-new` allocates 10 slots all set to `-1`,
    with `pem-meta-rc = -1`. -/
theorem pem_meta_new_exact :
    aI64VecLenTyped pem_checked_pem_meta_new_typed = 10 ∧
    (∀ i : Int, 0 ≤ i → i < 10 → aI64VecRefTyped pem_checked_pem_meta_new_typed i = -1) ∧
    pem_checked_pem_meta_rc_typed pem_checked_pem_meta_new_typed = -1 := by
  refine ⟨?_, ?_, ?_⟩
  · unfold pem_checked_pem_meta_new_typed; exact i64Len_make 10 (-1) (by omega)
  · intro i hi0 hi1; unfold pem_checked_pem_meta_new_typed; exact i64Ref_make 10 (-1) i (by omega) hi0 hi1
  · unfold pem_checked_pem_meta_rc_typed pem_checked_get_i64_typed pem_checked_pem_meta_new_typed
    rw [i64Len_make 10 (-1) (by omega)]
    simp only [show ¬ ((10 : Int) < 10) by omega, ↓reduceDIte,
               show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < 10))) = true by decide]
    exact i64Ref_make 10 (-1) 0 (by omega) (by omega) (by omega)

/-- Universal Standard Base64 (RFC 4648 §4) bijection between `[0..63]` and the 64-byte ASCII
    alphabet (`A-Z`, `a-z`, `0-9`, `+`, `/`), plus universal `-1` rejection of every non-alphabet
    byte and `0` fallback for out-of-range values. -/
theorem pem_b64_std_bijection_universal :
    (∀ v : Int, 0 ≤ v → v ≤ 63 →
      pem_checked_b64_std_val_typed (pem_checked_b64_std_char_typed v) = v) ∧
    (∀ b : Int, pem_checked_b64_std_val_typed b ≥ 0 →
      pem_checked_b64_std_val_typed b ≤ 63 ∧
      pem_checked_b64_std_char_typed (pem_checked_b64_std_val_typed b) = b) ∧
    (∀ b : Int, ¬ (65 ≤ b ∧ b ≤ 90) → ¬ (97 ≤ b ∧ b ≤ 122) → ¬ (48 ≤ b ∧ b ≤ 57) →
      b ≠ 43 → b ≠ 47 → pem_checked_b64_std_val_typed b = -1) ∧
    (∀ v : Int, (v < 0 ∨ v > 63) → pem_checked_b64_std_char_typed v = 0) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro v hv0 hv1
    unfold pem_checked_b64_std_char_typed pem_checked_b64_std_val_typed
    by_cases h1 : v ≤ 25
    · simp only [show ((decide (v ≥ 0)) && (decide (v ≤ 25))) = true by
                   simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                 ↓reduceDIte,
                 show ((decide (v + 65 ≥ 65)) && (decide (v + 65 ≤ 90))) = true by
                   simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]; omega
    · by_cases h2 : v ≤ 51
      · simp only [show ((decide (v ≥ 0)) && (decide (v ≤ 25))) = false by
                     simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                   show ((decide (v ≥ 26)) && (decide (v ≤ 51))) = true by
                     simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                   Bool.false_eq_true, ↓reduceDIte,
                   show ((decide (v + 71 ≥ 65)) && (decide (v + 71 ≤ 90))) = false by
                     simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                   show ((decide (v + 71 ≥ 97)) && (decide (v + 71 ≤ 122))) = true by
                     simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]; omega
      · by_cases h3 : v ≤ 61
        · simp only [show ((decide (v ≥ 0)) && (decide (v ≤ 25))) = false by
                       simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                     show ((decide (v ≥ 26)) && (decide (v ≤ 51))) = false by
                       simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                     show ((decide (v ≥ 52)) && (decide (v ≤ 61))) = true by
                       simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                     Bool.false_eq_true, ↓reduceDIte,
                     show ((decide (v - 4 ≥ 65)) && (decide (v - 4 ≤ 90))) = false by
                       simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                     show ((decide (v - 4 ≥ 97)) && (decide (v - 4 ≤ 122))) = false by
                       simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                     show ((decide (v - 4 ≥ 48)) && (decide (v - 4 ≤ 57))) = true by
                       simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]; omega
        · have hv62 : v = 62 ∨ v = 63 := by omega
          rcases hv62 with rfl | rfl <;> decide
  · intro b hb
    unfold pem_checked_b64_std_val_typed at hb ⊢
    unfold pem_checked_b64_std_char_typed
    by_cases h1 : 65 ≤ b ∧ b ≤ 90
    · simp only [show ((decide (b ≥ 65)) && (decide (b ≤ 90))) = true by
                   simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte,
                 show ((decide (b - 65 ≥ 0)) && (decide (b - 65 ≤ 25))) = true by
                   simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]; omega
    · by_cases h2 : 97 ≤ b ∧ b ≤ 122
      · simp only [show ((decide (b ≥ 65)) && (decide (b ≤ 90))) = false by
                     simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                   show ((decide (b ≥ 97)) && (decide (b ≤ 122))) = true by
                     simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                   Bool.false_eq_true, ↓reduceDIte,
                   show ((decide (b - 71 ≥ 0)) && (decide (b - 71 ≤ 25))) = false by
                     simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                   show ((decide (b - 71 ≥ 26)) && (decide (b - 71 ≤ 51))) = true by
                     simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]; omega
      · by_cases h3 : 48 ≤ b ∧ b ≤ 57
        · simp only [show ((decide (b ≥ 65)) && (decide (b ≤ 90))) = false by
                       simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                     show ((decide (b ≥ 97)) && (decide (b ≤ 122))) = false by
                       simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                     show ((decide (b ≥ 48)) && (decide (b ≤ 57))) = true by
                       simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                     Bool.false_eq_true, ↓reduceDIte,
                     show ((decide (b + 4 ≥ 0)) && (decide (b + 4 ≤ 25))) = false by
                       simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                     show ((decide (b + 4 ≥ 26)) && (decide (b + 4 ≤ 51))) = false by
                       simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                     show ((decide (b + 4 ≥ 52)) && (decide (b + 4 ≤ 61))) = true by
                       simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]; omega
        · by_cases h4 : b = 43
          · subst h4; decide
          · by_cases h5 : b = 47
            · subst h5; decide
            · simp only [show ((decide (b ≥ 65)) && (decide (b ≤ 90))) = false by
                           simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                         show ((decide (b ≥ 97)) && (decide (b ≤ 122))) = false by
                           simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                         show ((decide (b ≥ 48)) && (decide (b ≤ 57))) = false by
                           simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                         h4, h5, Bool.false_eq_true, ↓reduceDIte] at hb
              omega
  · intro b h1 h2 h3 h4 h5
    unfold pem_checked_b64_std_val_typed
    simp only [show ((decide (b ≥ 65)) && (decide (b ≤ 90))) = false by
                 simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
               show ((decide (b ≥ 97)) && (decide (b ≤ 122))) = false by
                 simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
               show ((decide (b ≥ 48)) && (decide (b ≤ 57))) = false by
                 simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
               h4, h5, Bool.false_eq_true, ↓reduceDIte]
  · intro v hv
    unfold pem_checked_b64_std_char_typed
    simp only [show ((decide (v ≥ 0)) && (decide (v ≤ 25))) = false by
                 simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
               show ((decide (v ≥ 26)) && (decide (v ≤ 51))) = false by
                 simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
               show ((decide (v ≥ 52)) && (decide (v ≤ 61))) = false by
                 simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
               show ¬ (v = 62) by omega, show ¬ (v = 63) by omega,
               Bool.false_eq_true, ↓reduceDIte]

/-- Universal non-malleable Base64 trailing-bit impossibility (RFC 4648 §3.5 / RFC 7468):
    - Every 1-pad quantum (`qpos = 3, pad = 0`) with `(c2 &&& 3) ≠ 0` (`Int.fmod c2 4 ≠ 0`)
      is rejected with `-10` (`b64-pad-bits-ok? = false`, `b64-step-pad = -10`, `b64-line-step = -10`).
    - Every 2-pad quantum (`qpos = 2, pad = 0`) with `(c1 &&& 15) ≠ 0` (`Int.fmod c1 16 ≠ 0`)
      is rejected with `-10` (`b64-pad-bits-ok? = false`, `b64-step-pad = -10`, `b64-line-step = -10`).
    - Zero trailing bits are accepted (`12` for 1-pad, `7` for 2-pad). -/
theorem pem_b64_trailing_bits_impossibility_universal :
    (∀ c2 : Int, 0 ≤ c2 → c2 ≤ 63 → Int.fmod c2 4 ≠ 0 →
      pem_checked_b64_pad_bits_ok_p_typed 1 c2 = false ∧
      pem_checked_b64_step_pad_typed 3 0 c2 = -10 ∧
      ∀ (buf : List Int) (i end_ cap flags : Int),
        pem_checked_get_u8_typed buf i = 61 →
        pem_checked_b64_line_step_typed buf i end_ cap flags (3 + c2 * 16) = -10) ∧
    (∀ c1 : Int, 0 ≤ c1 → c1 ≤ 63 → Int.fmod c1 16 ≠ 0 →
      pem_checked_b64_pad_bits_ok_p_typed 2 c1 = false ∧
      pem_checked_b64_step_pad_typed 2 0 c1 = -10 ∧
      ∀ (buf : List Int) (i end_ cap flags : Int),
        pem_checked_get_u8_typed buf i = 61 →
        pem_checked_b64_line_step_typed buf i end_ cap flags (2 + c1 * 16) = -10) ∧
    (∀ c2 : Int, 0 ≤ c2 → c2 ≤ 63 → Int.fmod c2 4 = 0 →
      pem_checked_b64_pad_bits_ok_p_typed 1 c2 = true ∧
      pem_checked_b64_step_pad_typed 3 0 c2 = 12) ∧
    (∀ c1 : Int, 0 ≤ c1 → c1 ≤ 63 → Int.fmod c1 16 = 0 →
      pem_checked_b64_pad_bits_ok_p_typed 2 c1 = true ∧
      pem_checked_b64_step_pad_typed 2 0 c1 = 7) ∧
    (∀ pad prev : Int, (prev < 0 ∨ prev > 63) →
      pem_checked_b64_pad_bits_ok_p_typed pad prev = false) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro c2 h0 h63 hmod
    have hok : pem_checked_b64_pad_bits_ok_p_typed 1 c2 = false := by
      unfold pem_checked_b64_pad_bits_ok_p_typed
      simp only [show ((decide (c2 < 0)) || (decide (c2 > 63))) = false by
                   simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                 Bool.false_eq_true, ↓reduceDIte, decide_eq_false_iff_not]
      exact hmod
    have hstep : pem_checked_b64_step_pad_typed 3 0 c2 = -10 := by
      unfold pem_checked_b64_step_pad_typed; simp [hok]; exact fun _ _ => hmod
    refine ⟨hok, hstep, ?_⟩
    intro buf i end_ cap flags hb
    unfold pem_checked_b64_line_step_typed
    have hq : Int.fmod (3 + c2 * 16) 4 = 3 := by simp only [Int.fmod_eq_emod]; omega
    have hp : Int.fmod (Int.fdiv (3 + c2 * 16) 4) 4 = 0 := by
      simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega
    have hprev : Int.fdiv (3 + c2 * 16) 16 = c2 := by simp only [Int.fdiv_eq_ediv]; omega
    simp only [hb, show pem_checked_b64_std_val_typed 61 = -1 by decide, hq, hp, hprev,
               show ¬ ((-1 : Int) ≥ 0) by omega, show ¬ ((61 : Int) = 10) by omega,
               show ¬ ((61 : Int) = 13) by omega, ↓reduceDIte]
    exact hstep
  · intro c1 h0 h63 hmod
    have hok : pem_checked_b64_pad_bits_ok_p_typed 2 c1 = false := by
      unfold pem_checked_b64_pad_bits_ok_p_typed
      simp only [show ((decide (c1 < 0)) || (decide (c1 > 63))) = false by
                   simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                 show ¬ ((2 : Int) = 1) by omega, Bool.false_eq_true, ↓reduceDIte, decide_eq_false_iff_not]
      exact hmod
    have hstep : pem_checked_b64_step_pad_typed 2 0 c1 = -10 := by
      unfold pem_checked_b64_step_pad_typed; simp [hok]; exact fun _ _ => hmod
    refine ⟨hok, hstep, ?_⟩
    intro buf i end_ cap flags hb
    unfold pem_checked_b64_line_step_typed
    have hq : Int.fmod (2 + c1 * 16) 4 = 2 := by simp only [Int.fmod_eq_emod]; omega
    have hp : Int.fmod (Int.fdiv (2 + c1 * 16) 4) 4 = 0 := by
      simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega
    have hprev : Int.fdiv (2 + c1 * 16) 16 = c1 := by simp only [Int.fdiv_eq_ediv]; omega
    simp only [hb, show pem_checked_b64_std_val_typed 61 = -1 by decide, hq, hp, hprev,
               show ¬ ((-1 : Int) ≥ 0) by omega, show ¬ ((61 : Int) = 10) by omega,
               show ¬ ((61 : Int) = 13) by omega, ↓reduceDIte]
    exact hstep
  · intro c2 h0 h63 hmod
    have hok : pem_checked_b64_pad_bits_ok_p_typed 1 c2 = true := by
      unfold pem_checked_b64_pad_bits_ok_p_typed
      simp only [show ((decide (c2 < 0)) || (decide (c2 > 63))) = false by
                   simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                 Bool.false_eq_true, ↓reduceDIte, decide_eq_true_eq]
      exact hmod
    refine ⟨hok, ?_⟩
    unfold pem_checked_b64_step_pad_typed; simp [hok]; exact ⟨h0, h63, hmod⟩
  · intro c1 h0 h63 hmod
    have hok : pem_checked_b64_pad_bits_ok_p_typed 2 c1 = true := by
      unfold pem_checked_b64_pad_bits_ok_p_typed
      simp only [show ((decide (c1 < 0)) || (decide (c1 > 63))) = false by
                   simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                 show ¬ ((2 : Int) = 1) by omega, Bool.false_eq_true, ↓reduceDIte, decide_eq_true_eq]
      exact hmod
    refine ⟨hok, ?_⟩
    unfold pem_checked_b64_step_pad_typed; simp [hok]; exact ⟨h0, h63, hmod⟩
  · intro pad prev hout
    unfold pem_checked_b64_pad_bits_ok_p_typed
    simp only [show ((decide (prev < 0)) || (decide (prev > 63))) = true by
                 simp only [Bool.or_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

/-- Universal `flags` range validation: `pem-flags-valid?` holds iff `0 ≤ flags ≤ 15`, and any
    out-of-range `flags` (`< 0` or `> 15`) universally returns `-1` in both `pem-validate-into`
    and `pem-validate`. -/
theorem pem_flags_bounds_universal :
    (∀ flags : Int, pem_checked_pem_flags_valid_p_typed flags = true ↔ (0 ≤ flags ∧ flags ≤ 15)) ∧
    (∀ (buf : List Int) (pos end_ flags mask max_pem max_der : Int) (mt : List Int),
      (flags < 0 ∨ flags > 15) → 10 ≤ aI64VecLenTyped mt →
      pem_checked_pem_meta_rc_typed
        (pem_checked_pem_validate_into_typed buf pos end_ flags mask max_pem max_der mt) = -1) ∧
    (∀ (buf : List Int) (pos end_ flags mask max_pem max_der : Int),
      (flags < 0 ∨ flags > 15) →
      pem_checked_pem_validate_typed buf pos end_ flags mask max_pem max_der = -1) := by
  refine ⟨?_, ?_, ?_⟩
  · intro flags; unfold pem_checked_pem_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]
  · intro buf pos end_ flags mask max_pem max_der mt hfl hmt
    have hinv : pem_checked_pem_flags_valid_p_typed flags = false := by
      unfold pem_checked_pem_flags_valid_p_typed
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold pem_checked_pem_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hinv, Bool.not_false, ↓reduceDIte]
    by_cases hcb : (!pem_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true
    · simp only [hcb, ↓reduceDIte]; exact meta_fail_rc mt hmt (-1)
    · simp only [hcb, Bool.false_eq_true, ↓reduceDIte]; exact meta_fail_rc mt hmt (-1)
  · intro buf pos end_ flags mask max_pem max_der hfl
    have hinv : pem_checked_pem_flags_valid_p_typed flags = false := by
      unfold pem_checked_pem_flags_valid_p_typed
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold pem_checked_pem_validate_typed
    simp only [hinv, Bool.not_false, ↓reduceDIte]
    by_cases hcb : (!pem_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true
    · simp only [hcb, ↓reduceDIte]
    · simp only [hcb, Bool.false_eq_true, ↓reduceDIte]

/-- Universal undersized-meta fail-closed guarantee: if `mt.length < 10`, `pem-validate-into`
    leaves `mt` untouched and `pem-meta-rc` returns `-1`. -/
theorem pem_validate_into_undersized_meta_universal
    (buf : List Int) (pos end_ flags mask max_pem max_der : Int) (mt : List Int)
    (hsmall : aI64VecLenTyped mt < 10) :
    pem_checked_pem_validate_into_typed buf pos end_ flags mask max_pem max_der mt = mt ∧
    pem_checked_pem_meta_rc_typed
      (pem_checked_pem_validate_into_typed buf pos end_ flags mask max_pem max_der mt) = -1 := by
  have heq : pem_checked_pem_validate_into_typed buf pos end_ flags mask max_pem max_der mt = mt := by
    unfold pem_checked_pem_validate_into_typed
    simp only [hsmall, ↓reduceDIte]
  refine ⟨heq, ?_⟩
  rw [heq]; unfold pem_checked_pem_meta_rc_typed; simp only [hsmall, ↓reduceDIte]

/-- Universal reused-meta overwrite independence: for any two metadata buffers `mt1, mt2` of
    length `≥ 10`, `pem-validate-into` writes identical values to all 10 slots `[0..9]`
    regardless of any stale prior contents. -/
theorem pem_validate_into_reused_overwrite_universal
    (buf : List Int) (pos end_ flags mask max_pem max_der : Int) (mt1 mt2 : List Int)
    (hm1 : 10 ≤ aI64VecLenTyped mt1) (hm2 : 10 ≤ aI64VecLenTyped mt2) :
    ∀ i : Int, 0 ≤ i → i < 10 →
      aI64VecRefTyped
        (pem_checked_pem_validate_into_typed buf pos end_ flags mask max_pem max_der mt1) i =
      aI64VecRefTyped
        (pem_checked_pem_validate_into_typed buf pos end_ flags mask max_pem max_der mt2) i := by
  intro i hi0 hi1
  unfold pem_checked_pem_validate_into_typed
  simp only [show ¬ (aI64VecLenTyped mt1 < 10) by omega,
             show ¬ (aI64VecLenTyped mt2 < 10) by omega, ↓reduceDIte]
  by_cases h1 : (if _h : (!pem_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true else if _h : (!pem_checked_pem_flags_valid_p_typed flags) = true then true else if _h : max_pem < 0 then true else decide (max_der < 0)) = true
  · simp only [h1, ↓reduceDIte]; exact meta_fail_indep mt1 mt2 hm1 hm2 (-1) i hi0 hi1
  · simp only [h1, Bool.false_eq_true, ↓reduceDIte]
    by_cases h2 : ((!pem_checked_flag_set_p_typed flags 2) && decide (end_ - pos > max_pem)) = true
    · simp only [h2, ↓reduceDIte]; exact meta_fail_indep mt1 mt2 hm1 hm2 (-13) i hi0 hi1
    · simp only [h2, Bool.false_eq_true, ↓reduceDIte]
      by_cases h3 : pos = end_
      · simp only [h3, ↓reduceDIte]; exact meta_fail_indep mt1 mt2 hm1 hm2 (-2) i hi0 hi1
      · simp only [h3, ↓reduceDIte]
        generalize (if _h : end_ - pos > max_pem then pos + max_pem else end_) = cap
        by_cases h4 : pos = cap
        · simp only [h4, ↓reduceDIte]; exact meta_fail_indep mt1 mt2 hm1 hm2 _ i hi0 hi1
        · simp only [h4, ↓reduceDIte]
          generalize pem_checked_find_begin_typed buf pos end_ cap flags = bs
          by_cases h5 : bs < 0
          · simp only [h5, ↓reduceDIte]; exact meta_fail_indep mt1 mt2 hm1 hm2 bs i hi0 hi1
          · simp only [h5, ↓reduceDIte]
            generalize pem_checked_scan_line_end_typed buf bs end_ cap flags = ble
            by_cases h6 : ble < 0
            · simp only [h6, ↓reduceDIte]; exact meta_fail_indep mt1 mt2 hm1 hm2 ble i hi0 hi1
            · simp only [h6, ↓reduceDIte]
              by_cases h7 : (if _h : ble - bs < 17 then true else !pem_checked_has_5_hyphens_p_typed buf (ble - 5) ble) = true
              · simp only [h7, ↓reduceDIte]; exact meta_fail_indep mt1 mt2 hm1 hm2 (-5) i hi0 hi1
              · simp only [h7, Bool.false_eq_true, ↓reduceDIte]
                generalize pem_checked_pem_classify_label_typed buf (bs + 11) (ble - 5) = lid
                by_cases h8 : lid < 0
                · simp only [h8, ↓reduceDIte]; exact meta_fail_indep mt1 mt2 hm1 hm2 lid i hi0 hi1
                · simp only [h8, ↓reduceDIte]
                  by_cases h9 : (!pem_checked_pem_label_allowed_p_typed mask lid) = true
                  · simp only [h9, ↓reduceDIte]; exact meta_fail_indep mt1 mt2 hm1 hm2 _ i hi0 hi1
                  · simp only [h9, Bool.false_eq_true, ↓reduceDIte]
                    unfold pem_checked_scan_body_meta_typed
                    by_cases h10 : pem_checked_line_next_typed buf ble end_ > cap
                    · simp only [h10, ↓reduceDIte]; exact meta_fail_indep mt1 mt2 hm1 hm2 _ i hi0 hi1
                    · simp only [h10, ↓reduceDIte]
                      exact scan_body_into_indep _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ mt1 mt2 hm1 hm2 _ _ i hi0 hi1

private theorem validate_into_len (buf : List Int) (pos end_ flags mask max_pem max_der : Int)
    (mt : List Int) :
    aI64VecLenTyped (pem_checked_pem_validate_into_typed buf pos end_ flags mask max_pem max_der mt) =
      aI64VecLenTyped mt := by
  unfold pem_checked_pem_validate_into_typed
  by_cases h0 : aI64VecLenTyped mt < 10
  · simp only [h0, ↓reduceDIte]
  · simp only [h0, ↓reduceDIte]
    by_cases h1 : (if _h : (!pem_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true else if _h : (!pem_checked_pem_flags_valid_p_typed flags) = true then true else if _h : max_pem < 0 then true else decide (max_der < 0)) = true
    · simp only [h1, ↓reduceDIte]; exact meta_fail_len mt (-1)
    · simp only [h1, Bool.false_eq_true, ↓reduceDIte]
      by_cases h2 : ((!pem_checked_flag_set_p_typed flags 2) && decide (end_ - pos > max_pem)) = true
      · simp only [h2, ↓reduceDIte]; exact meta_fail_len mt (-13)
      · simp only [h2, Bool.false_eq_true, ↓reduceDIte]
        by_cases h3 : pos = end_
        · simp only [h3, ↓reduceDIte]; exact meta_fail_len mt (-2)
        · simp only [h3, ↓reduceDIte]
          generalize (if _h : end_ - pos > max_pem then pos + max_pem else end_) = cap
          by_cases h4 : pos = cap
          · simp only [h4, ↓reduceDIte]; exact meta_fail_len mt (-13)
          · simp only [h4, ↓reduceDIte]
            generalize pem_checked_find_begin_typed buf pos end_ cap flags = bs
            by_cases h5 : bs < 0
            · simp only [h5, ↓reduceDIte]; exact meta_fail_len mt bs
            · simp only [h5, ↓reduceDIte]
              generalize pem_checked_scan_line_end_typed buf bs end_ cap flags = ble
              by_cases h6 : ble < 0
              · simp only [h6, ↓reduceDIte]; exact meta_fail_len mt ble
              · simp only [h6, ↓reduceDIte]
                by_cases h7 : (if _h : ble - bs < 17 then true else !pem_checked_has_5_hyphens_p_typed buf (ble - 5) ble) = true
                · simp only [h7, ↓reduceDIte]; exact meta_fail_len mt (-5)
                · simp only [h7, Bool.false_eq_true, ↓reduceDIte]
                  generalize pem_checked_pem_classify_label_typed buf (bs + 11) (ble - 5) = lid
                  by_cases h8 : lid < 0
                  · simp only [h8, ↓reduceDIte]; exact meta_fail_len mt lid
                  · simp only [h8, ↓reduceDIte]
                    by_cases h9 : (!pem_checked_pem_label_allowed_p_typed mask lid) = true
                    · simp only [h9, ↓reduceDIte]; exact meta_fail_len mt (-8)
                    · simp only [h9, Bool.false_eq_true, ↓reduceDIte]
                      unfold pem_checked_scan_body_meta_typed
                      by_cases h10 : pem_checked_line_next_typed buf ble end_ > cap
                      · simp only [h10, ↓reduceDIte]; exact meta_fail_len mt _
                      · simp only [h10, ↓reduceDIte]; exact scan_body_into_len _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ mt _ _

/-- Universal wrapper propagation: `pem-validate` agrees with `pem-meta-rc (pem-validate-into ...)`
    for any `mt` of length `≥ 10`, `pem-valid?` equals `decide (pem-validate > 0)`, and
    `pem-validate-checked` wraps positive `r` in `result/ok r` and non-positive `r` in
    `result/err (pem-err-msg r)`. -/
theorem pem_wrapper_propagation_universal
    (buf : List Int) (pos end_ flags mask max_pem max_der : Int) :
    (∀ mt : List Int, 10 ≤ aI64VecLenTyped mt →
      pem_checked_pem_validate_typed buf pos end_ flags mask max_pem max_der =
      pem_checked_pem_meta_rc_typed
        (pem_checked_pem_validate_into_typed buf pos end_ flags mask max_pem max_der mt)) ∧
    pem_checked_pem_valid_p_typed buf pos end_ flags mask max_pem max_der =
      decide (pem_checked_pem_validate_typed buf pos end_ flags mask max_pem max_der > 0) ∧
    (let r := pem_checked_pem_validate_typed buf pos end_ flags mask max_pem max_der
     (r > 0 → pem_checked_pem_validate_checked_typed buf pos end_ flags mask max_pem max_der =
       ResultResult.result_ok r) ∧
     (r ≤ 0 → pem_checked_pem_validate_checked_typed buf pos end_ flags mask max_pem max_der =
       ResultResult.result_err (pem_checked_pem_err_msg_typed r))) := by
  refine ⟨?_, rfl, ?_⟩
  · intro mt hmt
    have hnew : 10 ≤ aI64VecLenTyped pem_checked_pem_meta_new_typed := by
      rw [pem_meta_new_exact.1]; omega
    have hrc_eq :
        pem_checked_pem_meta_rc_typed
          (pem_checked_pem_validate_into_typed buf pos end_ flags mask max_pem max_der pem_checked_pem_meta_new_typed) =
        pem_checked_pem_meta_rc_typed
          (pem_checked_pem_validate_into_typed buf pos end_ flags mask max_pem max_der mt) := by
      unfold pem_checked_pem_meta_rc_typed pem_checked_get_i64_typed
      rw [validate_into_len, validate_into_len]
      simp only [show ¬ (aI64VecLenTyped pem_checked_pem_meta_new_typed < 10) by omega,
                 show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte,
                 show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped pem_checked_pem_meta_new_typed))) = true by
                   simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                 show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
                   simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
      exact pem_validate_into_reused_overwrite_universal buf pos end_ flags mask max_pem max_der
        pem_checked_pem_meta_new_typed mt hnew hmt 0 (by omega) (by omega)
    rw [← hrc_eq]
    unfold pem_checked_pem_validate_typed
    by_cases h1 : (if _h : (!pem_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true else if _h : (!pem_checked_pem_flags_valid_p_typed flags) = true then true else if _h : max_pem < 0 then true else decide (max_der < 0)) = true
    · simp only [h1, ↓reduceDIte]
      unfold pem_checked_pem_validate_into_typed
      simp only [show ¬ (aI64VecLenTyped pem_checked_pem_meta_new_typed < 10) by omega, h1, ↓reduceDIte]
      exact (meta_fail_rc pem_checked_pem_meta_new_typed hnew (-1)).symm
    · simp only [h1, Bool.false_eq_true, ↓reduceDIte]
      by_cases h2 : ((!pem_checked_flag_set_p_typed flags 2) && decide (end_ - pos > max_pem)) = true
      · simp only [h2, ↓reduceDIte]
        unfold pem_checked_pem_validate_into_typed
        simp only [show ¬ (aI64VecLenTyped pem_checked_pem_meta_new_typed < 10) by omega, h1, h2, Bool.false_eq_true, ↓reduceDIte]
        exact (meta_fail_rc pem_checked_pem_meta_new_typed hnew (-13)).symm
      · simp only [h2, Bool.false_eq_true, ↓reduceDIte]
  · dsimp only
    constructor
    · intro hpos; unfold pem_checked_pem_validate_checked_typed; simp only [hpos, ↓reduceDIte]
    · intro hle; unfold pem_checked_pem_validate_checked_typed
      simp only [show ¬ (pem_checked_pem_validate_typed buf pos end_ flags mask max_pem max_der > 0) by omega, ↓reduceDIte]

/-! ## Section 2: Universal Label, Cap, 61-Bit Fixnum Safety & Error-Unchanged `dst` -/

/-- Universal BEGIN/END label-mismatch impossibility (`-7`):
    Whenever an END boundary line is syntactically well-formed (`≥ 15` bytes, `-----END ` prefix,
    `-----` suffix, valid RFC 7468 label) and `pem-bytes-eq?` returns `false` (in particular,
    whenever the BEGIN and END label lengths differ), `validate-end-line` universally returns `-7`. -/
theorem pem_label_mismatch_impossibility_universal
    (buf : List Int) (cur le end_ ls label_end st b64_cnt flags max_der : Int)
    (hlen : le - cur ≥ 15)
    (hpre : pem_checked_has_end_prefix_p_typed buf cur le = true)
    (hsuf : pem_checked_has_5_hyphens_p_typed buf (le - 5) le = true)
    (hlv : pem_checked_pem_label_valid_p_typed buf (cur + 9) (le - 5) = true) :
    (pem_checked_pem_bytes_eq_p_typed buf ls label_end (cur + 9) (le - 5) = false →
      pem_checked_validate_end_line_typed buf cur le end_ ls label_end st b64_cnt flags max_der = -7) ∧
    (label_end - ls ≠ (le - 5) - (cur + 9) →
      pem_checked_validate_end_line_typed buf cur le end_ ls label_end st b64_cnt flags max_der = -7) := by
  have h1 : ∀ hneq : pem_checked_pem_bytes_eq_p_typed buf ls label_end (cur + 9) (le - 5) = false,
      pem_checked_validate_end_line_typed buf cur le end_ ls label_end st b64_cnt flags max_der = -7 := by
    intro hneq
    unfold pem_checked_validate_end_line_typed
    simp only [show ¬ (le - cur < 15) by omega, hpre, hsuf, hlv, hneq,
               Bool.not_true, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
  refine ⟨h1, ?_⟩
  intro hlen_ne
  apply h1
  unfold pem_checked_pem_bytes_eq_p_typed
  have hor : (((((((decide (ls < 0) || decide (cur + 9 < 0)) || decide (ls > label_end)) ||
      decide (cur + 9 > le - 5)) || decide (label_end > aU8VecLenTyped buf)) ||
      decide (le - 5 > aU8VecLenTyped buf)) || !decide (label_end - ls = le - 5 - (cur + 9)))) = true := by
    simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]
    exact Or.inr hlen_ne
  simp only [hor, ↓reduceDIte]

private theorem dite_in_1_9 {p : Prop} [Decidable p] {a b : Int}
    (ha : 1 ≤ a ∧ a ≤ 9) (hb : 1 ≤ b ∧ b ≤ 9) :
    1 ≤ (if _h : p then a else b) ∧ (if _h : p then a else b) ≤ 9 := by
  split <;> assumption

/-- Universal RFC 7468 label classifier (`1..9` / `-5`) and allowlist-mask rejection (`-8`):
    - Invalid labels always classify to `-5`; valid labels always classify into `[1..9]`.
    - `pem-label-mask` maps `1..9` to single-bit powers `1, 2, 4, 8, 16, 32, 64, 128, 256` and
      all other IDs to `0`.
    - Negative masks and out-of-range IDs are always rejected; `mask = 0` rejects every ID;
      `mask = 511` (`MASK-ALL`) accepts every ID in `[1..9]`; each singleton mask `pem-label-mask lid`
      accepts `lid` and rejects every other ID.
    - In `pem-validate-into` / `pem-validate`, when a valid BEGIN label's ID is disallowed by
      `mask` (and earlier bounds/flags/cap/header checks pass), the validator returns `-8`. -/
theorem pem_label_allowlist_and_classifier_universal :
    (∀ (buf : List Int) (ls le : Int),
      pem_checked_pem_label_valid_p_typed buf ls le = false →
      pem_checked_pem_classify_label_typed buf ls le = -5) ∧
    (∀ (buf : List Int) (ls le : Int),
      pem_checked_pem_label_valid_p_typed buf ls le = true →
      1 ≤ pem_checked_pem_classify_label_typed buf ls le ∧
      pem_checked_pem_classify_label_typed buf ls le ≤ 9) ∧
    (∀ (mask lid : Int), (mask < 0 ∨ lid < 1 ∨ lid > 9) →
      pem_checked_pem_label_allowed_p_typed mask lid = false) ∧
    (∀ lid : Int, pem_checked_pem_label_allowed_p_typed 0 lid = false) ∧
    (∀ lid : Int, 1 ≤ lid → lid ≤ 9 →
      pem_checked_pem_label_allowed_p_typed 511 lid = true ∧
      pem_checked_pem_label_allowed_p_typed (pem_checked_pem_label_mask_typed lid) lid = true ∧
      ∀ lid2 : Int, lid2 ≠ lid →
        pem_checked_pem_label_allowed_p_typed (pem_checked_pem_label_mask_typed lid) lid2 = false) ∧
    (∀ (buf : List Int) (pos end_ : Int),
      (pem_checked_get_u8_typed buf pos = 32 ∨ pem_checked_get_u8_typed buf pos = 45) →
      pem_checked_pem_label_valid_p_typed buf pos end_ = false) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro buf ls le hinv
    unfold pem_checked_pem_classify_label_typed
    simp only [hinv, Bool.not_false, ↓reduceDIte]
  · intro buf ls le hval
    unfold pem_checked_pem_classify_label_typed
    simp only [hval, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    repeat (first | exact ⟨by omega, by omega⟩ | apply dite_in_1_9)
  · intro mask lid hbad
    unfold pem_checked_pem_label_allowed_p_typed
    by_cases hm : mask < 0
    · simp only [hm, ↓reduceDIte]
    · simp only [hm, ↓reduceDIte]
      have hne : lid ≠ 1 ∧ lid ≠ 2 ∧ lid ≠ 3 ∧ lid ≠ 4 ∧ lid ≠ 5 ∧ lid ≠ 6 ∧ lid ≠ 7 ∧ lid ≠ 8 ∧ lid ≠ 9 := by omega
      simp only [hne.1, hne.2.1, hne.2.2.1, hne.2.2.2.1, hne.2.2.2.2.1,
                 hne.2.2.2.2.2.1, hne.2.2.2.2.2.2.1, hne.2.2.2.2.2.2.2.1, hne.2.2.2.2.2.2.2.2, ↓reduceDIte]
  · intro lid
    unfold pem_checked_pem_label_allowed_p_typed
    simp only [show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte]
    by_cases h1 : lid = 1
    · subst h1; decide
    · by_cases h2 : lid = 2
      · subst h2; decide
      · by_cases h3 : lid = 3
        · subst h3; decide
        · by_cases h4 : lid = 4
          · subst h4; decide
          · by_cases h5 : lid = 5
            · subst h5; decide
            · by_cases h6 : lid = 6
              · subst h6; decide
              · by_cases h7 : lid = 7
                · subst h7; decide
                · by_cases h8 : lid = 8
                  · subst h8; decide
                  · by_cases h9 : lid = 9
                    · subst h9; decide
                    · simp only [h1, h2, h3, h4, h5, h6, h7, h8, h9, ↓reduceDIte]
  · intro lid h1 h9
    have hcases : lid = 1 ∨ lid = 2 ∨ lid = 3 ∨ lid = 4 ∨ lid = 5 ∨ lid = 6 ∨ lid = 7 ∨ lid = 8 ∨ lid = 9 := by omega
    rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
    all_goals
      refine ⟨by decide, by decide, ?_⟩
      intro lid2 hne
      by_cases c1 : lid2 = 1; · (subst c1; first | contradiction | decide)
      · by_cases c2 : lid2 = 2; · (subst c2; first | contradiction | decide)
        · by_cases c3 : lid2 = 3; · (subst c3; first | contradiction | decide)
          · by_cases c4 : lid2 = 4; · (subst c4; first | contradiction | decide)
            · by_cases c5 : lid2 = 5; · (subst c5; first | contradiction | decide)
              · by_cases c6 : lid2 = 6; · (subst c6; first | contradiction | decide)
                · by_cases c7 : lid2 = 7; · (subst c7; first | contradiction | decide)
                  · by_cases c8 : lid2 = 8; · (subst c8; first | contradiction | decide)
                    · by_cases c9 : lid2 = 9; · (subst c9; first | contradiction | decide)
                      · unfold pem_checked_pem_label_allowed_p_typed pem_checked_pem_label_mask_typed
                        simp only [c1, c2, c3, c4, c5, c6, c7, c8, c9, ↓reduceDIte]
                        split <;> rfl
  · intro buf pos end_ hsep
    unfold pem_checked_pem_label_valid_p_typed
    have hcond :
        (if _h : pos < 0 then true else if _h : end_ < 0 then true else if _h : pos ≥ end_ then true
         else if _h : end_ > aU8VecLenTyped buf then true else if _h : end_ - pos > 64 then true
         else if _h : pem_checked_get_u8_typed buf pos = 32 then true
         else decide (pem_checked_get_u8_typed buf pos = 45)) = true := by
      rcases hsep with h32 | h45
      · simp only [h32, ↓reduceDIte]; repeat (first | rfl | split)
      · simp only [h45, decide_true, ↓reduceDIte]; repeat (first | rfl | split)
    simp only [hcond, ↓reduceDIte]

/-- Universal label-allowlist rejection (`-8`) in `pem-validate`: whenever all prefix checks
    succeed and `pem-label-allowed? mask lid = false`, `pem-validate` universally returns `-8`. -/
theorem pem_validate_label_disallowed_universal
    (buf : List Int) (pos end_ flags mask max_pem max_der : Int)
    (hcb : pem_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true)
    (hfl : pem_checked_pem_flags_valid_p_typed flags = true)
    (hmp : 0 ≤ max_pem) (hmd : 0 ≤ max_der)
    (hpost : ((!pem_checked_flag_set_p_typed flags 2) && decide (end_ - pos > max_pem)) = false)
    (hne : pos ≠ end_)
    (hcap_ne : pos ≠ (if _h : end_ - pos > max_pem then pos + max_pem else end_))
    (hbs : pem_checked_find_begin_typed buf pos end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags ≥ 0)
    (hble : pem_checked_scan_line_end_typed buf (pem_checked_find_begin_typed buf pos end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags) end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags ≥ 0)
    (hblen : pem_checked_scan_line_end_typed buf (pem_checked_find_begin_typed buf pos end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags) end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags -
             pem_checked_find_begin_typed buf pos end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags ≥ 17)
    (hsuf : pem_checked_has_5_hyphens_p_typed buf
             (pem_checked_scan_line_end_typed buf (pem_checked_find_begin_typed buf pos end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags) end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags - 5)
             (pem_checked_scan_line_end_typed buf (pem_checked_find_begin_typed buf pos end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags) end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags) = true)
    (hlid : pem_checked_pem_classify_label_typed buf
             (pem_checked_find_begin_typed buf pos end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags + 11)
             (pem_checked_scan_line_end_typed buf (pem_checked_find_begin_typed buf pos end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags) end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags - 5) ≥ 0)
    (hdis : pem_checked_pem_label_allowed_p_typed mask
             (pem_checked_pem_classify_label_typed buf
               (pem_checked_find_begin_typed buf pos end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags + 11)
               (pem_checked_scan_line_end_typed buf (pem_checked_find_begin_typed buf pos end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags) end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags - 5)) = false) :
    pem_checked_pem_validate_typed buf pos end_ flags mask max_pem max_der = -8 := by
  have hnew : 10 ≤ aI64VecLenTyped pem_checked_pem_meta_new_typed := by
    rw [pem_meta_new_exact.1]; omega
  unfold pem_checked_pem_validate_typed pem_checked_pem_validate_into_typed
  simp only [show ¬ (aI64VecLenTyped pem_checked_pem_meta_new_typed < 10) by omega,
             hcb, hfl, hpost, hne, hcap_ne, hsuf, hdis,
             show ¬ (max_pem < 0) by omega, show ¬ (max_der < 0) by omega,
             show ¬ (pem_checked_find_begin_typed buf pos end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags < 0) by omega,
             show ¬ (pem_checked_scan_line_end_typed buf (pem_checked_find_begin_typed buf pos end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags) end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags < 0) by omega,
             show ¬ (pem_checked_scan_line_end_typed buf (pem_checked_find_begin_typed buf pos end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags) end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags - pem_checked_find_begin_typed buf pos end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags < 17) by omega,
             show ¬ (pem_checked_pem_classify_label_typed buf (pem_checked_find_begin_typed buf pos end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags + 11) (pem_checked_scan_line_end_typed buf (pem_checked_find_begin_typed buf pos end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags) end_ (if _h : end_ - pos > max_pem then pos + max_pem else end_) flags - 5) < 0) by omega,
             Bool.not_true, Bool.not_false, Bool.false_eq_true, decide_false, ↓reduceDIte]
  rw [meta_fail_rc pem_checked_pem_meta_new_typed hnew]

/-- Universal 61-bit fixnum range safety (`max-fixnum = 1152921504606846975`) on `add-bounded`,
    `b64-decoded-len`, and `pem-encode-size`:
    - None of the three functions can ever overflow `max-fixnum`.
    - `add-bounded` returns `-1` iff `a < 0 ∨ b < 0 ∨ a + b > max-fixnum`.
    - `b64-decoded-len` returns `-1` on invalid lengths/pads and at/above the `max-fixnum` boundary.
    - `pem-encode-size` returns `-1` on invalid label/DER lengths and explicitly returns `-1` at
      `der_len = max-fixnum` (`1152921504606846975`), never overflowing. -/
theorem pem_61bit_fixnum_range_safety_universal :
    pem_checked_max_fixnum_typed = 1152921504606846975 ∧
    (∀ a b : Int,
      pem_checked_add_bounded_typed a b ≤ pem_checked_max_fixnum_typed ∧
      ((a < 0 ∨ b < 0 ∨ a + b > pem_checked_max_fixnum_typed) →
        pem_checked_add_bounded_typed a b = -1) ∧
      (0 ≤ a → 0 ≤ b → a + b ≤ pem_checked_max_fixnum_typed →
        pem_checked_add_bounded_typed a b = a + b)) ∧
    (∀ b64_len pad : Int,
      pem_checked_b64_decoded_len_typed b64_len pad ≤ pem_checked_max_fixnum_typed ∧
      ((b64_len < 4 ∨ b64_len > pem_checked_max_fixnum_typed ∨
        Int.fmod b64_len 4 ≠ 0 ∨ pad < 0 ∨ pad > 2) →
        pem_checked_b64_decoded_len_typed b64_len pad = -1)) ∧
    (∀ pad : Int,
      pem_checked_b64_decoded_len_typed pem_checked_max_fixnum_typed pad = -1 ∧
      pem_checked_b64_decoded_len_typed (pem_checked_max_fixnum_typed + 1) pad = -1) ∧
    (∀ label_len der_len : Int,
      pem_checked_pem_encode_size_typed label_len der_len ≤ pem_checked_max_fixnum_typed ∧
      ((label_len < 1 ∨ label_len > 64 ∨ der_len < 1 ∨ der_len > pem_checked_max_fixnum_typed) →
        pem_checked_pem_encode_size_typed label_len der_len = -1)) ∧
    (∀ label_len : Int,
      pem_checked_pem_encode_size_typed label_len pem_checked_max_fixnum_typed = -1) := by
  have hadd : ∀ a b : Int,
      pem_checked_add_bounded_typed a b ≤ pem_checked_max_fixnum_typed ∧
      ((a < 0 ∨ b < 0 ∨ a + b > pem_checked_max_fixnum_typed) →
        pem_checked_add_bounded_typed a b = -1) ∧
      (0 ≤ a → 0 ≤ b → a + b ≤ pem_checked_max_fixnum_typed →
        pem_checked_add_bounded_typed a b = a + b) := by
    intro a b
    unfold pem_checked_add_bounded_typed pem_checked_max_fixnum_typed
    by_cases ha : a < 0
    · simp only [ha, ↓reduceDIte]; refine ⟨by omega, fun _ => trivial, fun h _ _ => by omega⟩
    · by_cases hb : b < 0
      · simp only [ha, hb, ↓reduceDIte]; refine ⟨by omega, fun _ => trivial, fun _ h _ => by omega⟩
      · by_cases hov : a > 1152921504606846975 - b
        · simp only [ha, hb, show decide (a > 1152921504606846975 - b) = true by
                       simp only [decide_eq_true_eq]; omega, ↓reduceDIte]
          refine ⟨by omega, fun _ => trivial, fun _ _ h => by omega⟩
        · simp only [ha, hb, show decide (a > 1152921504606846975 - b) = false by
                       simp only [decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceDIte]
          refine ⟨by omega, fun h => by rcases h with h | h | h <;> first | contradiction | omega, fun _ _ _ => trivial⟩
  have hb64 : ∀ b64_len pad : Int,
      pem_checked_b64_decoded_len_typed b64_len pad ≤ pem_checked_max_fixnum_typed ∧
      ((b64_len < 4 ∨ b64_len > pem_checked_max_fixnum_typed ∨
        Int.fmod b64_len 4 ≠ 0 ∨ pad < 0 ∨ pad > 2) →
        pem_checked_b64_decoded_len_typed b64_len pad = -1) := by
    intro b64_len pad
    unfold pem_checked_b64_decoded_len_typed pem_checked_max_fixnum_typed
    by_cases h1 : b64_len < 4
    · simp only [h1, ↓reduceDIte]; exact ⟨by omega, fun _ => trivial⟩
    · by_cases h2 : b64_len > 1152921504606846975
      · simp only [h1, h2, ↓reduceDIte]; exact ⟨by omega, fun _ => trivial⟩
      · by_cases h3 : (!decide (Int.fmod b64_len 4 = 0)) = true
        · simp only [h1, h2, h3, ↓reduceDIte]; exact ⟨by omega, fun _ => trivial⟩
        · by_cases h4 : pad < 0
          · simp only [h1, h2, h3, h4, Bool.false_eq_true, ↓reduceDIte]; exact ⟨by omega, fun _ => trivial⟩
          · by_cases h5 : pad > 2
            · simp only [h1, h2, h3, h4, show decide (pad > 2) = true by
                           simp only [decide_eq_true_eq]; omega, Bool.false_eq_true, ↓reduceDIte]
              exact ⟨by omega, fun _ => trivial⟩
            · simp only [h1, h2, h3, h4, show decide (pad > 2) = false by
                           simp only [decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceDIte]
              simp only [Bool.not_eq_true', decide_eq_false_iff_not, Decidable.not_not] at h3
              constructor
              · simp only [Int.fdiv_eq_ediv]; omega
              · intro hbad; rcases hbad with h | h | h | h | h
                · contradiction
                · contradiction
                · exact absurd h3 h
                · contradiction
                · omega
  refine ⟨rfl, hadd, hb64, ?_, ?_, ?_⟩
  · intro pad
    exact ⟨(hb64 pem_checked_max_fixnum_typed pad).2 (Or.inr (Or.inr (Or.inl (by decide)))),
           (hb64 (pem_checked_max_fixnum_typed + 1) pad).2 (Or.inr (Or.inl (by unfold pem_checked_max_fixnum_typed; omega)))⟩
  · intro label_len der_len
    unfold pem_checked_pem_encode_size_typed
    by_cases h1 : label_len < 1
    · simp only [h1, ↓reduceDIte]; exact ⟨by unfold pem_checked_max_fixnum_typed; omega, fun _ => trivial⟩
    · by_cases h2 : label_len > 64
      · simp only [h1, h2, ↓reduceDIte]; exact ⟨by unfold pem_checked_max_fixnum_typed; omega, fun _ => trivial⟩
      · by_cases h3 : der_len < 1
        · simp only [h1, h2, h3, ↓reduceDIte]; exact ⟨by unfold pem_checked_max_fixnum_typed; omega, fun _ => trivial⟩
        · by_cases h4 : der_len > pem_checked_max_fixnum_typed
          · simp only [h1, h2, h3, show decide (der_len > pem_checked_max_fixnum_typed) = true by
                         simp only [decide_eq_true_eq]; omega, ↓reduceDIte]
            exact ⟨by unfold pem_checked_max_fixnum_typed; omega, fun _ => trivial⟩
          · simp only [h1, h2, h3, show decide (der_len > pem_checked_max_fixnum_typed) = false by
                         simp only [decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceDIte]
            constructor
            · generalize (if _h : Int.fmod der_len 3 = 0 then Int.fdiv der_len 3 else Int.fdiv der_len 3 + 1) = groups
              by_cases hg : groups > Int.fdiv pem_checked_max_fixnum_typed 4
              · simp only [hg, ↓reduceDIte]; unfold pem_checked_max_fixnum_typed; omega
              · simp only [hg, ↓reduceDIte]; exact (hadd _ _).1
            · intro hbad; rcases hbad with h | h | h | h <;> first | contradiction | omega
  · intro label_len
    unfold pem_checked_pem_encode_size_typed pem_checked_max_fixnum_typed
    by_cases h1 : label_len < 1
    · simp only [h1, ↓reduceDIte]
    · by_cases h2 : label_len > 64
      · simp only [h1, h2, ↓reduceDIte]
      · simp only [h1, h2, show ¬ ((1152921504606846975 : Int) < 1) by omega,
                   show decide ((1152921504606846975 : Int) > 1152921504606846975) = false by decide,
                   Bool.false_eq_true, ↓reduceDIte]
        have hgt : (if _h : Int.fmod 1152921504606846975 3 = 0 then Int.fdiv 1152921504606846975 3
                    else Int.fdiv 1152921504606846975 3 + 1) > Int.fdiv 1152921504606846975 4 := by decide
        simp only [hgt, ↓reduceDIte]

/-- Universal `max-pem` / `max-der` `-13` cap enforcement and `-13`-rejection monotonicity:
    - Without `FLAG-ALLOW-POST-TEXT` (bit 2), any valid span `end_ - pos > max_pem` returns `-13`
      in `pem-validate` (assuming valid `flags` in `0..15` and non-negative `max_pem`/`max_der`).
    - With `max_pem = 0` and any non-empty valid span `pos < end_`, `pem-validate` returns `-13`
      regardless of `FLAG-ALLOW-POST-TEXT` (assuming valid `flags` in `0..15` and non-negative `max_der`).
    - In `validate-end-line`, tightening `max_der1 ≤ max_der2` preserves `-13` cap rejection
      monotonically (does not claim a general success-preserving cap monotonicity lemma).
    - In `scan-body-into`, any `-----` boundary split across `cap < end_` (`has-5-hyphens?` false
      within `cap` and true within `end_`) returns `pem-meta-rc = -13`. -/
theorem pem_cap_monotonicity_universal :
    (∀ (buf : List Int) (pos end_ flags mask max_pem max_der : Int),
      pem_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true →
      pem_checked_pem_flags_valid_p_typed flags = true →
      0 ≤ max_pem → 0 ≤ max_der →
      pem_checked_flag_set_p_typed flags 2 = false →
      end_ - pos > max_pem →
      pem_checked_pem_validate_typed buf pos end_ flags mask max_pem max_der = -13) ∧
    (∀ (buf : List Int) (pos end_ flags mask max_der : Int),
      pem_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true →
      pem_checked_pem_flags_valid_p_typed flags = true →
      0 ≤ max_der → pos < end_ →
      pem_checked_pem_validate_typed buf pos end_ flags mask 0 max_der = -13) ∧
    (∀ (buf : List Int) (cur le end_ ls label_end st b64_cnt flags max_der1 max_der2 : Int),
      max_der1 ≤ max_der2 →
      pem_checked_validate_end_line_typed buf cur le end_ ls label_end st b64_cnt flags max_der2 = -13 →
      pem_checked_validate_end_line_typed buf cur le end_ ls label_end st b64_cnt flags max_der1 = -13) ∧
    (∀ (buf : List Int) (cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev rem : Int)
      (hrem : rem ≥ 0) (mt : List Int),
      10 ≤ aI64VecLenTyped mt → cur < cap → cap < end_ → rem > 0 →
      pem_checked_has_5_hyphens_p_typed buf cur cap = false →
      pem_checked_has_5_hyphens_p_typed buf cur end_ = true →
      pem_checked_pem_meta_rc_typed
        (pem_checked_scan_body_into_typed buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt rem hrem) = -13) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro buf pos end_ flags mask max_pem max_der hcb hfl hmp hmd hnf2 hgt
    unfold pem_checked_pem_validate_typed
    simp only [hcb, hfl, hnf2, show ¬ (max_pem < 0) by omega, show ¬ (max_der < 0) by omega,
               show decide (end_ - pos > max_pem) = true by simp only [decide_eq_true_eq]; omega,
               Bool.not_true, Bool.not_false, Bool.false_eq_true, Bool.true_and, decide_false, ↓reduceDIte]
  · intro buf pos end_ flags mask max_der hcb hfl hmd hlt
    have hnew : 10 ≤ aI64VecLenTyped pem_checked_pem_meta_new_typed := by
      rw [pem_meta_new_exact.1]; omega
    unfold pem_checked_pem_validate_typed
    simp only [hcb, hfl, show ¬ ((0 : Int) < 0) by omega, show ¬ (max_der < 0) by omega,
               show decide (end_ - pos > 0) = true by simp only [decide_eq_true_eq]; omega,
               Bool.not_true, Bool.false_eq_true, Bool.and_true, decide_false, ↓reduceDIte]
    by_cases hf2 : pem_checked_flag_set_p_typed flags 2 = true
    · simp only [hf2, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      unfold pem_checked_pem_validate_into_typed
      simp only [show ¬ (aI64VecLenTyped pem_checked_pem_meta_new_typed < 10) by omega,
                 hcb, hfl, hf2, show ¬ ((0 : Int) < 0) by omega, show ¬ (max_der < 0) by omega,
                 show ¬ (pos = end_) by omega, show end_ - pos > 0 by omega,
                 Int.add_zero,
                 Bool.not_true, Bool.false_eq_true, Bool.false_and, decide_false, ↓reduceDIte]
      rw [meta_fail_rc pem_checked_pem_meta_new_typed hnew]
    · simp only [hf2, Bool.not_false, ↓reduceDIte]
  · intro buf cur le end_ ls label_end st b64_cnt flags max_der1 max_der2 hle h13
    unfold pem_checked_validate_end_line_typed at h13 ⊢
    by_cases c1 : (if _h : le - cur < 15 then true else if _h : (!pem_checked_has_end_prefix_p_typed buf cur le) = true then true else if _h : (!pem_checked_has_5_hyphens_p_typed buf (le - 5) le) = true then true else !pem_checked_pem_label_valid_p_typed buf (cur + 9) (le - 5)) = true
    · simp only [c1, ↓reduceDIte] at h13; omega
    · simp only [c1, Bool.false_eq_true, ↓reduceDIte] at h13 ⊢
      by_cases c2 : (!pem_checked_pem_bytes_eq_p_typed buf ls label_end (cur + 9) (le - 5)) = true
      · simp only [c2, ↓reduceDIte] at h13; omega
      · simp only [c2, Bool.false_eq_true, ↓reduceDIte] at h13 ⊢
        by_cases c3 : (decide (b64_cnt ≤ 0) || !decide (Int.fmod st 4 = 0)) = true
        · simp only [c3, ↓reduceDIte] at h13; omega
        · simp only [c3, Bool.false_eq_true, ↓reduceDIte] at h13 ⊢
          generalize pem_checked_b64_decoded_len_typed b64_cnt
            (if _h : Int.fmod (Int.fdiv st 4) 4 = 0 then 0
             else if _h : Int.fmod (Int.fdiv st 4) 4 = 3 then 1
             else if _h : Int.fmod (Int.fdiv st 4) 4 = 2 then 2 else -1) = dlen at h13 ⊢
          by_cases c4 : dlen < 1
          · simp only [c4, ↓reduceDIte] at h13; omega
          · simp only [c4, ↓reduceDIte] at h13 ⊢
            by_cases c5 : dlen > max_der2
            · simp only [show dlen > max_der1 by omega, ↓reduceDIte]
            · simp only [c5, ↓reduceDIte] at h13
              by_cases c6 : ((!pem_checked_flag_set_p_typed flags 2) && decide (pem_checked_line_next_typed buf le end_ < end_)) = true
              · simp only [c6, ↓reduceDIte] at h13; omega
              · simp only [c6, Bool.false_eq_true, ↓reduceDIte] at h13; omega
  · intro buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev rem hrem mt hmt hlt hcap hpos h5c h5e
    unfold pem_checked_scan_body_into_typed
    simp only [show ¬ (cur ≥ cap) by omega, show ¬ (rem ≤ 0) by omega, h5c, hcap, h5e,
               Bool.false_eq_true, ↓reduceDIte]
    rw [meta_fail_rc mt hmt]

/-- Universal error-unchanged destination safety on `pem-encode-into`: whenever `pem-encode-check`
    returns `< 0` (invalid label, bad span, empty DER, overflow, or insufficient `dst` space),
    `pem-encode-into` returns `dst` completely unchanged. -/
theorem pem_encode_into_error_unchanged_universal
    (label der : List Int) (der_pos der_len : Int) (dst : List Int) (dst_off : Int)
    (herr : pem_checked_pem_encode_check_typed label der der_pos der_len (aU8VecLenTyped dst) dst_off < 0) :
    pem_checked_pem_encode_into_typed label der der_pos der_len dst dst_off = dst := by
  unfold pem_checked_pem_encode_into_typed
  simp only [herr, ↓reduceDIte]

private theorem scan_body_decode_err_unchanged_nat (k : Nat) :
    ∀ (buf : List Int) (cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev : Int)
      (_hend_nn : 0 ≤ end_) (mt : List Int) (_hmt : 10 ≤ aI64VecLenTyped mt) (dst : List Int) (dst_off : Int),
      (let m := pem_checked_scan_body_into_typed buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt (↑k) (by omega)
       pem_checked_pem_meta_rc_typed m < 0 ∨
       pem_checked_get_i64_typed m 6 < 1 ∨
       pem_checked_get_i64_typed m 6 > aU8VecLenTyped dst - dst_off) →
      pem_checked_scan_body_decode_typed buf cur end_ cap flags max_der ls le_ body_s st cnt prev dst dst_off (↑k) (by omega) = dst := by
  induction k with
  | zero =>
    intro buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev _hend_nn mt _hmt dst dst_off _
    unfold pem_checked_scan_body_decode_typed
    by_cases h1 : cur ≥ cap <;> simp only [h1, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
  | succ m ih =>
    intro buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev hend_nn mt hmt dst dst_off herr
    unfold pem_checked_scan_body_decode_typed
    unfold pem_checked_scan_body_into_typed at herr
    by_cases h1 : cur ≥ cap
    · simp only [h1, ↓reduceDIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega] at herr ⊢
      by_cases h5 : pem_checked_has_5_hyphens_p_typed buf cur cap = true
      · simp only [h5, ↓reduceDIte] at herr ⊢
        generalize pem_checked_scan_line_end_typed buf cur end_ cap flags = le at herr ⊢
        by_cases hle : le < 0
        · simp only [hle, ↓reduceDIte]
        · simp only [hle, ↓reduceDIte] at herr ⊢
          generalize pem_checked_validate_end_line_typed buf cur le end_ ls le_ st cnt flags max_der = dlen at herr ⊢
          by_cases hd : dlen < 0
          · simp only [show (((decide (dlen < 1) || decide (dst_off < 0)) || decide (dst_off > aU8VecLenTyped dst)) || decide (dlen > aU8VecLenTyped dst - dst_off)) = true by
                         simp only [Bool.or_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
          · simp only [hd, ↓reduceDIte] at herr
            by_cases hbad : (((decide (dlen < 1) || decide (dst_off < 0)) || decide (dst_off > aU8VecLenTyped dst)) || decide (dlen > aU8VecLenTyped dst - dst_off)) = true
            · simp only [hbad, ↓reduceDIte]
            · simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hbad
              have hrc_val : pem_checked_pem_meta_rc_typed
                  (pem_checked_meta_write_typed mt (pem_checked_line_next_typed buf le end_) lid ls le_ body_s cur dlen lines bs (pem_checked_line_next_typed buf le end_)) =
                  pem_checked_line_next_typed buf le end_ :=
                meta_write_rc mt hmt _ _ _ _ _ _ _ _ _ _
              have hdlen_val : pem_checked_get_i64_typed
                  (pem_checked_meta_write_typed mt (pem_checked_line_next_typed buf le end_) lid ls le_ body_s cur dlen lines bs (pem_checked_line_next_typed buf le end_)) 6 =
                  dlen := by
                unfold pem_checked_get_i64_typed
                rw [meta_write_len]
                simp only [show ((decide ((6 : Int) ≥ 0)) && (decide ((6 : Int) < aI64VecLenTyped mt))) = true by
                             simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
                simpa using meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ 6 (by omega) (by omega)
              rw [hrc_val, hdlen_val] at herr
              rcases herr with hneg | hlt1 | hbig
              · exfalso; revert hneg
                unfold pem_checked_line_next_typed
                by_cases c1 : le ≥ end_
                · simp only [c1, ↓reduceDIte]; omega
                · by_cases c2 : pem_checked_get_u8_typed buf le = 10
                  · simp only [c1, c2, ↓reduceDIte]; omega
                  · by_cases c3 : pem_checked_get_u8_typed buf le = 13
                    · simp only [c1, c2, c3, show ¬ ((13 : Int) = 10) by omega, ↓reduceDIte]; omega
                    · simp only [c1, c2, c3, ↓reduceDIte]; omega
              · omega
              · omega
      · simp only [h5, Bool.false_eq_true, ↓reduceDIte] at herr ⊢
        by_cases h5e : (if _h : cap < end_ then pem_checked_has_5_hyphens_p_typed buf cur end_ else false) = true
        · simp only [h5e, ↓reduceDIte]
        · simp only [h5e, Bool.false_eq_true, ↓reduceDIte] at herr ⊢
          by_cases hps : (!decide (Int.fmod (Int.fdiv st 4) 4 = 0)) = true
          · simp only [hps, ↓reduceDIte]
          · simp only [hps, Bool.false_eq_true, ↓reduceDIte] at herr ⊢
            by_cases hprev : ((pem_checked_flag_set_p_typed flags 8 && decide (prev ≥ 0)) && !decide (prev = 64)) = true
            · simp only [hprev, ↓reduceDIte]
            · simp only [hprev, Bool.false_eq_true, ↓reduceDIte] at herr ⊢
              generalize pem_checked_scan_b64_line_typed buf cur end_ cap flags st = pk at herr ⊢
              by_cases hpk : pk < 0
              · simp only [hpk, ↓reduceDIte]
              · simp only [hpk, ↓reduceDIte] at herr ⊢
                by_cases hll : Int.fdiv pk 1024 - cur ≤ 0
                · simp only [hll, ↓reduceDIte]
                · simp only [hll, ↓reduceDIte] at herr ⊢
                  by_cases h64 : (pem_checked_flag_set_p_typed flags 8 && decide (Int.fdiv pk 1024 - cur > 64)) = true
                  · simp only [h64, ↓reduceDIte]
                  · simp only [h64, Bool.false_eq_true, ↓reduceDIte] at herr ⊢
                    by_cases hmd : 3 * Int.fdiv (cnt + (Int.fdiv pk 1024 - cur)) 4 - 2 > max_der
                    · simp only [hmd, ↓reduceDIte]
                    · simp only [hmd, ↓reduceDIte] at herr ⊢
                      exact ih _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ hend_nn mt hmt dst dst_off herr

/-- Universal error-unchanged destination safety on `pem-decode-into`: whenever `pem-decode-check`
    returns `< 0` (any validation error, bad bounds/flags/caps, or insufficient `dst` capacity),
    `pem-decode-into` returns `dst` completely unchanged. -/
theorem pem_decode_into_error_unchanged_universal
    (buf : List Int) (pos end_ flags mask max_pem max_der : Int) (dst : List Int) (dst_off : Int)
    (herr : pem_checked_pem_decode_check_typed buf pos end_ flags mask max_pem max_der (aU8VecLenTyped dst) dst_off < 0) :
    pem_checked_pem_decode_into_typed buf pos end_ flags mask max_pem max_der dst dst_off = dst := by
  have hnew : 10 ≤ aI64VecLenTyped pem_checked_pem_meta_new_typed := by
    rw [pem_meta_new_exact.1]; omega
  unfold pem_checked_pem_decode_check_typed at herr
  unfold pem_checked_pem_decode_into_typed
  by_cases hd_bad : ((decide (aU8VecLenTyped dst < 0) || decide (dst_off < 0)) || decide (dst_off > aU8VecLenTyped dst)) = true
  · have hdst_nonneg : 0 ≤ aU8VecLenTyped dst := by
      unfold aU8VecLenTyped; exact Int.natCast_nonneg _
    simp only [Bool.or_eq_true, decide_eq_true_eq] at hd_bad
    have hdo : dst_off < 0 ∨ dst_off > aU8VecLenTyped dst := by omega
    rcases hdo with hlt | hgt
    · by_cases c1 : (!pem_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true
      · simp only [c1, ↓reduceDIte]
      · by_cases c2 : (!pem_checked_pem_flags_valid_p_typed flags) = true
        · simp only [c1, c2, Bool.false_eq_true, ↓reduceDIte]
        · by_cases c3 : max_pem < 0
          · simp only [c1, c2, c3, Bool.false_eq_true, ↓reduceDIte]
          · by_cases c4 : max_der < 0
            · simp only [c1, c2, c3, c4, Bool.false_eq_true, ↓reduceDIte]
            · simp only [c1, c2, c3, c4, hlt, Bool.false_eq_true, ↓reduceDIte]
    · by_cases c1 : (!pem_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true
      · simp only [c1, ↓reduceDIte]
      · by_cases c2 : (!pem_checked_pem_flags_valid_p_typed flags) = true
        · simp only [c1, c2, Bool.false_eq_true, ↓reduceDIte]
        · by_cases c3 : max_pem < 0
          · simp only [c1, c2, c3, Bool.false_eq_true, ↓reduceDIte]
          · by_cases c4 : max_der < 0
            · simp only [c1, c2, c3, c4, Bool.false_eq_true, ↓reduceDIte]
            · by_cases c5 : dst_off < 0
              · simp only [c1, c2, c3, c4, c5, Bool.false_eq_true, ↓reduceDIte]
              · simp only [c1, c2, c3, c4, c5, show decide (dst_off > aU8VecLenTyped dst) = true by
                             simp only [decide_eq_true_eq]; omega, Bool.false_eq_true, ↓reduceDIte]
  · simp only [hd_bad, Bool.false_eq_true, ↓reduceDIte] at herr
    have hfail_or_big :
        let m := pem_checked_pem_validate_into_typed buf pos end_ flags mask max_pem max_der pem_checked_pem_meta_new_typed
        pem_checked_pem_meta_rc_typed m < 0 ∨
        pem_checked_get_i64_typed m 6 < 1 ∨
        pem_checked_get_i64_typed m 6 > aU8VecLenTyped dst - dst_off := by
      dsimp only
      by_cases hrc : pem_checked_pem_meta_rc_typed (pem_checked_pem_validate_into_typed buf pos end_ flags mask max_pem max_der pem_checked_pem_meta_new_typed) < 0
      · exact Or.inl hrc
      · simp only [hrc, ↓reduceDIte] at herr
        by_cases hbig : pem_checked_get_i64_typed (pem_checked_pem_validate_into_typed buf pos end_ flags mask max_pem max_der pem_checked_pem_meta_new_typed) 6 > aU8VecLenTyped dst - dst_off
        · exact Or.inr (Or.inr hbig)
        · simp only [hbig, ↓reduceDIte] at herr
          exact Or.inr (Or.inl (by omega))
    by_cases hcb : (!pem_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true
    · simp only [hcb, ↓reduceDIte]
    · have hend_nn : 0 ≤ end_ := by
        have hcb' : pem_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
          cases h : pem_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_
          · rw [h] at hcb; simp at hcb
          · rfl
        unfold pem_checked_check_bounds_typed at hcb'
        simp only [Bool.and_eq_true, decide_eq_true_eq] at hcb'
        omega
      by_cases hfl : (!pem_checked_pem_flags_valid_p_typed flags) = true
      · simp only [hcb, hfl, Bool.false_eq_true, ↓reduceDIte]
      · by_cases hmp : max_pem < 0
        · simp only [hcb, hfl, hmp, Bool.false_eq_true, ↓reduceDIte]
        · by_cases hmd : max_der < 0
          · simp only [hcb, hfl, hmp, hmd, Bool.false_eq_true, ↓reduceDIte]
          · simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hd_bad
            simp only [hcb, hfl, hmp, hmd, show ¬ (dst_off < 0) by omega,
                       show decide (dst_off > aU8VecLenTyped dst) = false by
                         simp only [decide_eq_false_iff_not]; omega,
                       Bool.false_eq_true, ↓reduceDIte]
            unfold pem_checked_pem_validate_into_typed at hfail_or_big
            simp only [show ¬ (aI64VecLenTyped pem_checked_pem_meta_new_typed < 10) by omega,
                       hcb, hfl, hmp, hmd, Bool.false_eq_true, decide_false, ↓reduceDIte] at hfail_or_big
            by_cases hpost : ((!pem_checked_flag_set_p_typed flags 2) && decide (end_ - pos > max_pem)) = true
            · simp only [hpost, ↓reduceDIte]
            · simp only [hpost, Bool.false_eq_true, ↓reduceDIte] at hfail_or_big ⊢
              by_cases hpe : pos = end_
              · simp only [hpe, ↓reduceDIte]
              · simp only [hpe, ↓reduceDIte] at hfail_or_big ⊢
                generalize (if _h : end_ - pos > max_pem then pos + max_pem else end_) = cap at hfail_or_big ⊢
                by_cases hpc : pos = cap
                · simp only [hpc, ↓reduceDIte]
                · simp only [hpc, ↓reduceDIte] at hfail_or_big ⊢
                  generalize pem_checked_find_begin_typed buf pos end_ cap flags = bs at hfail_or_big ⊢
                  by_cases hbs : bs < 0
                  · simp only [hbs, ↓reduceDIte]
                  · simp only [hbs, ↓reduceDIte] at hfail_or_big ⊢
                    generalize pem_checked_scan_line_end_typed buf bs end_ cap flags = ble at hfail_or_big ⊢
                    by_cases hble : ble < 0
                    · simp only [hble, ↓reduceDIte]
                    · simp only [hble, ↓reduceDIte] at hfail_or_big ⊢
                      by_cases hbl : (if _h : ble - bs < 17 then true else !pem_checked_has_5_hyphens_p_typed buf (ble - 5) ble) = true
                      · simp only [hbl, ↓reduceDIte]
                      · simp only [hbl, Bool.false_eq_true, ↓reduceDIte] at hfail_or_big ⊢
                        generalize pem_checked_pem_classify_label_typed buf (bs + 11) (ble - 5) = lid at hfail_or_big ⊢
                        by_cases hlid : lid < 0
                        · simp only [hlid, ↓reduceDIte]
                        · simp only [hlid, ↓reduceDIte] at hfail_or_big ⊢
                          by_cases hall : (!pem_checked_pem_label_allowed_p_typed mask lid) = true
                          · simp only [hall, ↓reduceDIte]
                          · simp only [hall, Bool.false_eq_true, ↓reduceDIte] at hfail_or_big ⊢
                            unfold pem_checked_scan_body_decode_start_typed
                            unfold pem_checked_scan_body_meta_typed at hfail_or_big
                            by_cases hbo : pem_checked_line_next_typed buf ble end_ > cap
                            · simp only [hbo, ↓reduceDIte]
                            · simp only [hbo, ↓reduceDIte] at hfail_or_big ⊢
                              have hrem_nn : cap - pem_checked_line_next_typed buf ble end_ + 1 ≥ 0 := by omega
                              obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le hrem_nn
                              have hcast : cap - pem_checked_line_next_typed buf ble end_ + 1 = (↑k : Int) := hk
                              simpa only [hcast] using
                                scan_body_decode_err_unchanged_nat k buf
                                  (pem_checked_line_next_typed buf ble end_) end_ cap flags max_der
                                  bs lid (bs + 11) (ble - 5) (pem_checked_line_next_typed buf ble end_)
                                  0 0 0 (-1) hend_nn pem_checked_pem_meta_new_typed hnew dst dst_off
                                  (by simpa only [hcast] using hfail_or_big)

/-! ## Section 3: Structural-Recursion Kernel Evaluators & Concrete End-to-End Witnesses -/

private def eval_label_valid_loop (buf : List Int) (i end_ : Int) (prev_sep : Bool) : Nat → Bool
  | 0 => !prev_sep
  | k + 1 =>
    if i ≥ end_ then !prev_sep
    else
      let b := pem_checked_get_u8_typed buf i
      if pem_checked_pem_byte_class_p_typed 5 b then
        if prev_sep then false else eval_label_valid_loop buf (i + 1) end_ true k
      else if pem_checked_pem_label_char_p_typed b then
        eval_label_valid_loop buf (i + 1) end_ false k
      else false

private theorem eval_label_valid_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ : Int) (prev_sep : Bool),
      pem_checked_pem_label_valid_loop_typed buf i end_ prev_sep (↑k) (by omega) =
        eval_label_valid_loop buf i end_ prev_sep k := by
  induction k with
  | zero =>
    intro buf i end_ prev_sep; unfold pem_checked_pem_label_valid_loop_typed eval_label_valid_loop
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
  | succ m ih =>
    intro buf i end_ prev_sep; conv => lhs; unfold pem_checked_pem_label_valid_loop_typed
    unfold eval_label_valid_loop
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases h2 : pem_checked_pem_byte_class_p_typed 5 (pem_checked_get_u8_typed buf i) = true
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
        cases prev_sep <;> simp only [Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
        exact ih _ _ _ _
      · simp only [h2, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
        by_cases h3 : pem_checked_pem_label_char_p_typed (pem_checked_get_u8_typed buf i) = true
        · simp only [h3, ↓reduceDIte, ↓reduceIte]; exact ih _ _ _ _
        · simp only [h3, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]

private theorem eval_label_valid_loop_eq (buf : List Int) (i end_ : Int) (prev_sp : Bool) (rem : Int) (h : rem ≥ 0) :
    pem_checked_pem_label_valid_loop_typed buf i end_ prev_sp rem h =
      eval_label_valid_loop buf i end_ prev_sp rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_label_valid_loop_eq_nat k buf i end_ prev_sp

private def eval_bytes_eq_loop (buf : List Int) (p1 p2 : Int) : Nat → Bool
  | 0 => true
  | k + 1 =>
    if pem_checked_get_u8_typed buf p1 = pem_checked_get_u8_typed buf p2 then
      eval_bytes_eq_loop buf (p1 + 1) (p2 + 1) k
    else false

private theorem eval_bytes_eq_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (p1 p2 : Int),
      pem_checked_bytes_eq_loop_typed buf p1 p2 (↑k) (by omega) =
        eval_bytes_eq_loop buf p1 p2 k := by
  induction k with
  | zero =>
    intro buf p1 p2; unfold pem_checked_bytes_eq_loop_typed eval_bytes_eq_loop
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
  | succ m ih =>
    intro buf p1 p2; conv => lhs; unfold pem_checked_bytes_eq_loop_typed
    unfold eval_bytes_eq_loop
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    by_cases h : pem_checked_get_u8_typed buf p1 = pem_checked_get_u8_typed buf p2
    · simp only [h, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
      exact ih _ _ _
    · simp only [h, decide_false, Bool.not_false, ↓reduceDIte, ↓reduceIte]

private theorem eval_bytes_eq_loop_eq (buf : List Int) (p1 p2 rem : Int) (h : rem ≥ 0) :
    pem_checked_bytes_eq_loop_typed buf p1 p2 rem h = eval_bytes_eq_loop buf p1 p2 rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_bytes_eq_loop_eq_nat k buf p1 p2

private def eval_scan_line_end_loop (buf : List Int) (i end_ cap flags : Int) : Nat → Int
  | 0 => if cap < end_ then -13 else i
  | k + 1 =>
    if i ≥ cap then (if cap < end_ then -13 else i)
    else
      let st := pem_checked_line_end_step_typed buf i end_ cap flags
      if st = 0 then i
      else if st < 0 then st
      else eval_scan_line_end_loop buf (i + 1) end_ cap flags k

private theorem eval_scan_line_end_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ cap flags : Int),
      pem_checked_scan_line_end_loop_typed buf i end_ cap flags (↑k) (by omega) =
        eval_scan_line_end_loop buf i end_ cap flags k := by
  induction k with
  | zero =>
    intro buf i end_ cap flags; unfold pem_checked_scan_line_end_loop_typed eval_scan_line_end_loop
    by_cases h1 : i ≥ cap <;> by_cases h2 : cap < end_ <;>
      simp only [h1, h2, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro buf i end_ cap flags; conv => lhs; unfold pem_checked_scan_line_end_loop_typed
    unfold eval_scan_line_end_loop
    by_cases h1 : i ≥ cap
    · by_cases h2 : cap < end_ <;> simp only [h1, h2, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      generalize pem_checked_line_end_step_typed buf i end_ cap flags = st
      by_cases h2 : st = 0
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
      · by_cases h3 : st < 0
        · simp only [h2, h3, ↓reduceDIte, ↓reduceIte]
        · simp only [h2, h3, ↓reduceDIte, ↓reduceIte]; exact ih _ _ _ _ _

private theorem eval_scan_line_end_loop_eq (buf : List Int) (i end_ cap flags rem : Int) (h : rem ≥ 0) :
    pem_checked_scan_line_end_loop_typed buf i end_ cap flags rem h =
      eval_scan_line_end_loop buf i end_ cap flags rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_scan_line_end_loop_eq_nat k buf i end_ cap flags

private def eval_pretext_ascii_loop (buf : List Int) (i end_ : Int) : Nat → Bool
  | 0 => true
  | k + 1 =>
    if i ≥ end_ then true
    else if pem_checked_pem_byte_class_p_typed 2 (pem_checked_get_u8_typed buf i) then
      eval_pretext_ascii_loop buf (i + 1) end_ k
    else false

private theorem eval_pretext_ascii_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ : Int),
      pem_checked_pretext_ascii_loop_typed buf i end_ (↑k) (by omega) =
        eval_pretext_ascii_loop buf i end_ k := by
  induction k with
  | zero =>
    intro buf i end_; unfold pem_checked_pretext_ascii_loop_typed eval_pretext_ascii_loop
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
  | succ m ih =>
    intro buf i end_; conv => lhs; unfold pem_checked_pretext_ascii_loop_typed
    unfold eval_pretext_ascii_loop
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases h2 : pem_checked_pem_byte_class_p_typed 2 (pem_checked_get_u8_typed buf i) = true
      · simp only [h2, ↓reduceDIte, ↓reduceIte]; exact ih _ _ _
      · simp only [h2, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]

private theorem eval_pretext_ascii_loop_eq (buf : List Int) (i end_ rem : Int) (h : rem ≥ 0) :
    pem_checked_pretext_ascii_loop_typed buf i end_ rem h =
      eval_pretext_ascii_loop buf i end_ rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_pretext_ascii_loop_eq_nat k buf i end_

private def eval_label_valid_p (buf : List Int) (pos end_ : Int) : Bool :=
  if (if pos < 0 then true else if end_ < 0 then true else if pos ≥ end_ then true
      else if end_ > aU8VecLenTyped buf then true else if end_ - pos > 64 then true
      else if pem_checked_get_u8_typed buf pos = 32 then true
      else decide (pem_checked_get_u8_typed buf pos = 45)) then false
  else eval_label_valid_loop buf pos end_ false (end_ - pos).toNat

private theorem eval_label_valid_p_eq (buf : List Int) (pos end_ : Int) :
    pem_checked_pem_label_valid_p_typed buf pos end_ = eval_label_valid_p buf pos end_ := by
  unfold pem_checked_pem_label_valid_p_typed eval_label_valid_p
  simp only [eval_label_valid_loop_eq, dite_eq_ite]

private def eval_bytes_eq_p (buf : List Int) (s1 e1 s2 e2 : Int) : Bool :=
  if ((((((decide (s1 < 0) || decide (s2 < 0)) || decide (s1 > e1)) || decide (s2 > e2)) ||
       decide (e1 > aU8VecLenTyped buf)) || decide (e2 > aU8VecLenTyped buf)) ||
      !decide (e1 - s1 = e2 - s2)) then false
  else eval_bytes_eq_loop buf s1 s2 (e1 - s1).toNat

private theorem eval_bytes_eq_p_eq (buf : List Int) (s1 e1 s2 e2 : Int) :
    pem_checked_pem_bytes_eq_p_typed buf s1 e1 s2 e2 = eval_bytes_eq_p buf s1 e1 s2 e2 := by
  unfold pem_checked_pem_bytes_eq_p_typed eval_bytes_eq_p
  simp only [eval_bytes_eq_loop_eq, dite_eq_ite]

private def eval_scan_line_end (buf : List Int) (i end_ cap flags : Int) : Int :=
  if (decide (i < 0) || decide (i > cap)) then -1
  else eval_scan_line_end_loop buf i end_ cap flags (cap - i).toNat

private theorem eval_scan_line_end_eq (buf : List Int) (i end_ cap flags : Int) :
    pem_checked_scan_line_end_typed buf i end_ cap flags = eval_scan_line_end buf i end_ cap flags := by
  unfold pem_checked_scan_line_end_typed eval_scan_line_end
  simp only [eval_scan_line_end_loop_eq, dite_eq_ite]

private def eval_pretext_ascii_p (buf : List Int) (pos end_ : Int) : Bool :=
  if (decide (pos < 0) || decide (pos > end_)) then false
  else eval_pretext_ascii_loop buf pos end_ (end_ - pos).toNat

private theorem eval_pretext_ascii_p_eq (buf : List Int) (pos end_ : Int) :
    pem_checked_pretext_ascii_p_typed buf pos end_ = eval_pretext_ascii_p buf pos end_ := by
  unfold pem_checked_pretext_ascii_p_typed eval_pretext_ascii_p
  simp only [eval_pretext_ascii_loop_eq, dite_eq_ite]

private def eval_find_begin_step (buf : List Int) (cur end_ cap flags : Int) : Int :=
  let le := eval_scan_line_end buf cur end_ cap flags
  if le < 0 then le
  else if pem_checked_has_begin_prefix_p_typed buf cur le then -1
  else if !pem_checked_flag_set_p_typed flags 1 then
    if pem_checked_has_5_hyphens_p_typed buf cur le then -5 else -3
  else if !eval_pretext_ascii_p buf cur le then -3
  else
    let nxt := pem_checked_line_next_typed buf le end_
    if nxt ≥ end_ then -2 else nxt

private theorem eval_find_begin_step_eq (buf : List Int) (cur end_ cap flags : Int) :
    pem_checked_find_begin_step_typed buf cur end_ cap flags = eval_find_begin_step buf cur end_ cap flags := by
  unfold pem_checked_find_begin_step_typed eval_find_begin_step
  simp only [eval_scan_line_end_eq, eval_pretext_ascii_p_eq, dite_eq_ite]

private def eval_find_begin_loop (buf : List Int) (cur end_ cap flags : Int) : Nat → Int
  | 0 => if cap < end_ then -13 else -2
  | k + 1 =>
    if cur ≥ cap then (if cap < end_ then -13 else -2)
    else
      let st := eval_find_begin_step buf cur end_ cap flags
      if st = -1 then cur
      else if st < 0 then st
      else eval_find_begin_loop buf st end_ cap flags k

private theorem eval_find_begin_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (cur end_ cap flags : Int),
      pem_checked_find_begin_loop_typed buf cur end_ cap flags (↑k) (by omega) =
        eval_find_begin_loop buf cur end_ cap flags k := by
  induction k with
  | zero =>
    intro buf cur end_ cap flags; unfold pem_checked_find_begin_loop_typed eval_find_begin_loop
    by_cases h1 : cur ≥ cap <;> by_cases h2 : cap < end_ <;>
      simp only [h1, h2, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro buf cur end_ cap flags; conv => lhs; unfold pem_checked_find_begin_loop_typed
    unfold eval_find_begin_loop
    by_cases h1 : cur ≥ cap
    · by_cases h2 : cap < end_ <;> simp only [h1, h2, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega, eval_find_begin_step_eq]
      generalize eval_find_begin_step buf cur end_ cap flags = st
      by_cases h2 : st = -1
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
      · by_cases h3 : st < 0
        · simp only [h2, h3, ↓reduceDIte, ↓reduceIte]
        · simp only [h2, h3, ↓reduceDIte, ↓reduceIte]; exact ih _ _ _ _ _

private theorem eval_find_begin_loop_eq (buf : List Int) (cur end_ cap flags rem : Int) (h : rem ≥ 0) :
    pem_checked_find_begin_loop_typed buf cur end_ cap flags rem h =
      eval_find_begin_loop buf cur end_ cap flags rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_find_begin_loop_eq_nat k buf cur end_ cap flags

private def eval_find_begin (buf : List Int) (pos end_ cap flags : Int) : Int :=
  if (decide (pos < 0) || decide (pos > cap)) then -1
  else eval_find_begin_loop buf pos end_ cap flags (cap - pos + 1).toNat

private theorem eval_find_begin_eq (buf : List Int) (pos end_ cap flags : Int) :
    pem_checked_find_begin_typed buf pos end_ cap flags = eval_find_begin buf pos end_ cap flags := by
  unfold pem_checked_find_begin_typed eval_find_begin
  simp only [eval_find_begin_loop_eq, dite_eq_ite]

private def eval_scan_b64_line_loop (buf : List Int) (i end_ cap flags st : Int) : Nat → Int
  | 0 => if cap < end_ then -13 else -2
  | k + 1 =>
    if i ≥ cap then (if cap < end_ then -13 else -2)
    else
      let ns := pem_checked_b64_line_step_typed buf i end_ cap flags st
      if ns = -1 then i * 1024 + st
      else if ns < 0 then ns
      else eval_scan_b64_line_loop buf (i + 1) end_ cap flags ns k

private theorem eval_scan_b64_line_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ cap flags st : Int),
      pem_checked_scan_b64_line_loop_typed buf i end_ cap flags st (↑k) (by omega) =
        eval_scan_b64_line_loop buf i end_ cap flags st k := by
  induction k with
  | zero =>
    intro buf i end_ cap flags st; unfold pem_checked_scan_b64_line_loop_typed eval_scan_b64_line_loop
    by_cases h1 : i ≥ cap <;> by_cases h2 : cap < end_ <;>
      simp only [h1, h2, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro buf i end_ cap flags st; conv => lhs; unfold pem_checked_scan_b64_line_loop_typed
    unfold eval_scan_b64_line_loop
    by_cases h1 : i ≥ cap
    · by_cases h2 : cap < end_ <;> simp only [h1, h2, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      generalize pem_checked_b64_line_step_typed buf i end_ cap flags st = ns
      by_cases h2 : ns = -1
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
      · by_cases h3 : ns < 0
        · simp only [h2, h3, ↓reduceDIte, ↓reduceIte]
        · simp only [h2, h3, ↓reduceDIte, ↓reduceIte]; exact ih _ _ _ _ _ _

private theorem eval_scan_b64_line_loop_eq (buf : List Int) (i end_ cap flags st rem : Int) (h : rem ≥ 0) :
    pem_checked_scan_b64_line_loop_typed buf i end_ cap flags st rem h =
      eval_scan_b64_line_loop buf i end_ cap flags st rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_scan_b64_line_loop_eq_nat k buf i end_ cap flags st

private def eval_scan_b64_fast_loop (buf : List Int) (i cap : Int) : Nat → Int
  | 0 => i
  | k + 1 =>
    if i ≥ cap then i
    else if pem_checked_pem_byte_class_p_typed 0 (pem_checked_get_u8_typed buf i) then
      eval_scan_b64_fast_loop buf (i + 1) cap k
    else i

private theorem eval_scan_b64_fast_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (i cap : Int),
      pem_checked_scan_b64_fast_loop_typed buf i cap (↑k) (by omega) =
        eval_scan_b64_fast_loop buf i cap k := by
  induction k with
  | zero =>
    intro buf i cap; unfold pem_checked_scan_b64_fast_loop_typed eval_scan_b64_fast_loop
    by_cases h : i ≥ cap <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
  | succ m ih =>
    intro buf i cap; conv => lhs; unfold pem_checked_scan_b64_fast_loop_typed
    unfold eval_scan_b64_fast_loop
    by_cases h1 : i ≥ cap
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases h2 : pem_checked_pem_byte_class_p_typed 0 (pem_checked_get_u8_typed buf i) = true
      · simp only [h2, ↓reduceDIte, ↓reduceIte]; exact ih _ _ _
      · simp only [h2, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]

private theorem eval_scan_b64_fast_loop_eq (buf : List Int) (i cap rem : Int) (h : rem ≥ 0) :
    pem_checked_scan_b64_fast_loop_typed buf i cap rem h =
      eval_scan_b64_fast_loop buf i cap rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_scan_b64_fast_loop_eq_nat k buf i cap

private def eval_scan_b64_line (buf : List Int) (cur end_ cap flags st : Int) : Int :=
  if (decide (cur < 0) || decide (cur > cap)) then -1
  else if Int.fmod (Int.fdiv st 4) 4 = 0 then
    let j := eval_scan_b64_fast_loop buf cur cap (cap - cur).toNat
    let run := j - cur
    let nq := Int.fmod (Int.fmod st 4 + run) 4
    let nprev := if run > 0 then pem_checked_b64_std_val_typed (pem_checked_get_u8_typed buf (j - 1)) else Int.fdiv st 16
    let nst := nq + nprev * 16
    if (if j < cap then decide (pem_checked_get_u8_typed buf j = 10) else false) then
      if j > 1125899906842623 then -13 else j * 1024 + nst
    else if j ≤ cap then eval_scan_b64_line_loop buf j end_ cap flags nst (cap - j).toNat
    else -1
  else eval_scan_b64_line_loop buf cur end_ cap flags st (cap - cur).toNat

private theorem eval_scan_b64_line_eq (buf : List Int) (cur end_ cap flags st : Int) :
    pem_checked_scan_b64_line_typed buf cur end_ cap flags st = eval_scan_b64_line buf cur end_ cap flags st := by
  unfold pem_checked_scan_b64_line_typed eval_scan_b64_line
  by_cases h1 : (decide (cur < 0) || decide (cur > cap)) = true
  · simp only [h1, ↓reduceDIte, ↓reduceIte]
  · simp only [h1, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
    by_cases h2 : Int.fmod (Int.fdiv st 4) 4 = 0
    · simp only [h2, ↓reduceDIte, ↓reduceIte, eval_scan_b64_fast_loop_eq, eval_scan_b64_line_loop_eq, dite_eq_ite]
      rfl
    · simp only [h2, ↓reduceDIte, ↓reduceIte, eval_scan_b64_line_loop_eq]

private def eval_validate_end_line (buf : List Int) (cur le end_ ls label_end st b64_cnt flags max_der : Int) : Int :=
  let llen := le - cur
  if (if llen < 15 then true
      else if !pem_checked_has_end_prefix_p_typed buf cur le then true
      else if !pem_checked_has_5_hyphens_p_typed buf (le - 5) le then true
      else !eval_label_valid_p buf (cur + 9) (le - 5)) then -6
  else if !eval_bytes_eq_p buf ls label_end (cur + 9) (le - 5) then -7
  else if (decide (b64_cnt ≤ 0) || !decide (Int.fmod st 4 = 0)) then -9
  else
    let ps := Int.fmod (Int.fdiv st 4) 4
    let rpad := if ps = 0 then 0 else if ps = 3 then 1 else if ps = 2 then 2 else -1
    let dlen := pem_checked_b64_decoded_len_typed b64_cnt rpad
    if dlen < 1 then -9
    else if dlen > max_der then -13
    else
      let ele := pem_checked_line_next_typed buf le end_
      if (!pem_checked_flag_set_p_typed flags 2 && decide (ele < end_)) then -12 else dlen

private theorem eval_validate_end_line_eq (buf : List Int) (cur le end_ ls label_end st b64_cnt flags max_der : Int) :
    pem_checked_validate_end_line_typed buf cur le end_ ls label_end st b64_cnt flags max_der =
      eval_validate_end_line buf cur le end_ ls label_end st b64_cnt flags max_der := by
  unfold pem_checked_validate_end_line_typed eval_validate_end_line
  simp only [eval_label_valid_p_eq, eval_bytes_eq_p_eq, dite_eq_ite]

private def eval_scan_body_into (buf : List Int) (cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev : Int)
    (mt : List Int) : Nat → List Int
  | 0 => pem_checked_meta_fail_typed mt (if cap < end_ then -13 else -2)
  | k + 1 =>
    if cur ≥ cap then pem_checked_meta_fail_typed mt (if cap < end_ then -13 else -2)
    else if pem_checked_has_5_hyphens_p_typed buf cur cap then
      let le := eval_scan_line_end buf cur end_ cap flags
      if le < 0 then pem_checked_meta_fail_typed mt le
      else
        let dlen := eval_validate_end_line buf cur le end_ ls le_ st cnt flags max_der
        if dlen < 0 then pem_checked_meta_fail_typed mt dlen
        else
          let ele := pem_checked_line_next_typed buf le end_
          pem_checked_meta_write_typed mt ele lid ls le_ body_s cur dlen lines bs ele
    else if (if cap < end_ then pem_checked_has_5_hyphens_p_typed buf cur end_ else false) then
      pem_checked_meta_fail_typed mt (-13)
    else
      let ps := Int.fmod (Int.fdiv st 4) 4
      if !decide (ps = 0) then pem_checked_meta_fail_typed mt (-9)
      else if (pem_checked_flag_set_p_typed flags 8 && decide (prev ≥ 0)) && !decide (prev = 64) then
        pem_checked_meta_fail_typed mt (-11)
      else
        let pk := eval_scan_b64_line buf cur end_ cap flags st
        if pk < 0 then pem_checked_meta_fail_typed mt pk
        else
          let le := Int.fdiv pk 1024
          let nst := Int.fmod pk 1024
          let llen := le - cur
          if llen ≤ 0 then pem_checked_meta_fail_typed mt (-9)
          else if pem_checked_flag_set_p_typed flags 8 && decide (llen > 64) then
            pem_checked_meta_fail_typed mt (-11)
          else
            let nb64 := cnt + llen
            if 3 * Int.fdiv nb64 4 - 2 > max_der then pem_checked_meta_fail_typed mt (-13)
            else eval_scan_body_into buf (pem_checked_line_next_typed buf le end_) end_ cap flags max_der
                   bs lid ls le_ body_s nst nb64 (lines + 1) llen mt k

private theorem eval_scan_body_into_eq_nat (k : Nat) :
    ∀ (buf : List Int) (cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev : Int) (mt : List Int),
      pem_checked_scan_body_into_typed buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt (↑k) (by omega) =
        eval_scan_body_into buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt k := by
  induction k with
  | zero =>
    intro buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt
    unfold pem_checked_scan_body_into_typed eval_scan_body_into
    by_cases h1 : cur ≥ cap <;> by_cases h2 : cap < end_ <;>
      simp only [h1, h2, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt
    conv => lhs; unfold pem_checked_scan_body_into_typed
    unfold eval_scan_body_into
    by_cases h1 : cur ≥ cap
    · by_cases h2 : cap < end_ <;> simp only [h1, h2, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega,
                 eval_scan_line_end_eq, eval_validate_end_line_eq, eval_scan_b64_line_eq]
      by_cases h5 : pem_checked_has_5_hyphens_p_typed buf cur cap = true
      · simp only [h5, ↓reduceDIte, ↓reduceIte]
        generalize eval_scan_line_end buf cur end_ cap flags = le
        by_cases hle : le < 0
        · simp only [hle, ↓reduceDIte, ↓reduceIte]
        · simp only [hle, ↓reduceDIte, ↓reduceIte]
          generalize eval_validate_end_line buf cur le end_ ls le_ st cnt flags max_der = dlen
          by_cases hd : dlen < 0 <;> simp only [hd, ↓reduceDIte, ↓reduceIte]
      · simp only [h5, Bool.false_eq_true, dite_eq_ite, ↓reduceDIte, ↓reduceIte]
        by_cases h5e : (if cap < end_ then pem_checked_has_5_hyphens_p_typed buf cur end_ else false) = true
        · simp only [h5e, ↓reduceIte]
        · simp only [h5e, Bool.false_eq_true, ↓reduceIte]
          by_cases hps : Int.fmod (Int.fdiv st 4) 4 = 0
          · simp only [hps, decide_true, Bool.not_true, Bool.false_eq_true, not_true_eq_false, ↓reduceDIte, ↓reduceIte]
            by_cases hprev : ((pem_checked_flag_set_p_typed flags 8 && decide (prev ≥ 0)) && !decide (prev = 64)) = true
            · simp only [hprev, ↓reduceDIte, ↓reduceIte]
            · simp only [hprev, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
              generalize eval_scan_b64_line buf cur end_ cap flags st = pk
              by_cases hpk : pk < 0
              · simp only [hpk, ↓reduceDIte, ↓reduceIte]
              · simp only [hpk, ↓reduceDIte, ↓reduceIte]
                by_cases hll : Int.fdiv pk 1024 - cur ≤ 0
                · simp only [hll, ↓reduceDIte, ↓reduceIte]
                · simp only [hll, ↓reduceDIte, ↓reduceIte]
                  by_cases h64 : (pem_checked_flag_set_p_typed flags 8 && decide (Int.fdiv pk 1024 - cur > 64)) = true
                  · simp only [h64, ↓reduceDIte, ↓reduceIte]
                  · simp only [h64, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
                    by_cases hmd : 3 * Int.fdiv (cnt + (Int.fdiv pk 1024 - cur)) 4 - 2 > max_der
                    · simp only [hmd, ↓reduceDIte, ↓reduceIte]
                    · simp only [hmd, ↓reduceDIte, ↓reduceIte]; exact ih _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _
          · simp only [hps, decide_false, Bool.not_false, not_false_eq_true, ↓reduceDIte, ↓reduceIte]

private theorem eval_scan_body_into_eq (buf : List Int) (cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev : Int)
    (mt : List Int) (rem : Int) (h : rem ≥ 0) :
    pem_checked_scan_body_into_typed buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt rem h =
      eval_scan_body_into buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using
    eval_scan_body_into_eq_nat k buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev mt

private def eval_decode_body_loop (buf : List Int) (i end_ : Int) (dst : List Int) (dp qpos v0 v1 v2 : Int) : Nat → List Int
  | 0 => dst
  | k + 1 =>
    if i ≥ end_ then dst
    else
      let b := pem_checked_get_u8_typed buf i
      if b = 61 then
        if qpos = 2 then pem_checked_put_u8_typed dst dp (v0 * 4 + Int.fdiv v1 16)
        else if qpos = 3 then
          let d0 := pem_checked_put_u8_typed dst dp (v0 * 4 + Int.fdiv v1 16)
          pem_checked_put_u8_typed d0 (dp + 1) (Int.fmod v1 16 * 16 + Int.fdiv v2 4)
        else dst
      else
        let is_eol := pem_checked_pem_byte_class_p_typed 4 b
        let v := if is_eol then 0 else pem_checked_b64_std_val_typed b
        let emit := !is_eol && decide (qpos = 3)
        let ndst := if emit then
            let d0 := pem_checked_put_u8_typed dst dp (v0 * 4 + Int.fdiv v1 16)
            let d1 := pem_checked_put_u8_typed d0 (dp + 1) (Int.fmod v1 16 * 16 + Int.fdiv v2 4)
            pem_checked_put_u8_typed d1 (dp + 2) (Int.fmod v2 4 * 64 + v)
          else dst
        let ndp := if emit then dp + 3 else dp
        let nq := if is_eol then qpos else if emit then 0 else qpos + 1
        let nv0 := if is_eol then v0 else if qpos = 0 then v else if emit then 0 else v0
        let nv1 := if is_eol then v1 else if qpos = 1 then v else if emit then 0 else v1
        let nv2 := if is_eol then v2 else if qpos = 2 then v else if emit then 0 else v2
        eval_decode_body_loop buf (i + 1) end_ ndst ndp nq nv0 nv1 nv2 k

private theorem eval_decode_body_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ : Int) (dst : List Int) (dp qpos v0 v1 v2 : Int),
      pem_checked_decode_body_loop_typed buf i end_ dst dp qpos v0 v1 v2 (↑k) (by omega) =
        eval_decode_body_loop buf i end_ dst dp qpos v0 v1 v2 k := by
  induction k with
  | zero =>
    intro buf i end_ dst dp qpos v0 v1 v2; unfold pem_checked_decode_body_loop_typed eval_decode_body_loop
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
  | succ m ih =>
    intro buf i end_ dst dp qpos v0 v1 v2; conv => lhs; unfold pem_checked_decode_body_loop_typed
    unfold eval_decode_body_loop
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases h2 : pem_checked_get_u8_typed buf i = 61
      · simp only [h2, ↓reduceDIte, ↓reduceIte, dite_eq_ite]
      · simp only [h2, ↓reduceDIte, ↓reduceIte, dite_eq_ite]
        exact ih _ _ _ _ _ _ _ _ _

private theorem eval_decode_body_loop_eq (buf : List Int) (i end_ : Int) (dst : List Int) (dp qpos v0 v1 v2 rem : Int) (h : rem ≥ 0) :
    pem_checked_decode_body_loop_typed buf i end_ dst dp qpos v0 v1 v2 rem h =
      eval_decode_body_loop buf i end_ dst dp qpos v0 v1 v2 rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_decode_body_loop_eq_nat k buf i end_ dst dp qpos v0 v1 v2

private def eval_decode_body (buf : List Int) (pos end_ : Int) (dst : List Int) (dp : Int) : List Int :=
  if (decide (pos < 0) || decide (pos > end_)) then dst
  else eval_decode_body_loop buf pos end_ dst dp 0 0 0 0 (end_ - pos).toNat

private theorem eval_decode_body_eq (buf : List Int) (pos end_ : Int) (dst : List Int) (dp : Int) :
    pem_checked_decode_body_typed buf pos end_ dst dp = eval_decode_body buf pos end_ dst dp := by
  unfold pem_checked_decode_body_typed eval_decode_body
  simp only [eval_decode_body_loop_eq, dite_eq_ite]

private def eval_scan_body_decode (buf : List Int) (cur end_ cap flags max_der ls le_ body_s st cnt prev : Int)
    (dst : List Int) (dst_off : Int) : Nat → List Int
  | 0 => dst
  | k + 1 =>
    if cur ≥ cap then dst
    else if pem_checked_has_5_hyphens_p_typed buf cur cap then
      let le := eval_scan_line_end buf cur end_ cap flags
      if le < 0 then dst
      else
        let dlen := eval_validate_end_line buf cur le end_ ls le_ st cnt flags max_der
        if (((decide (dlen < 1) || decide (dst_off < 0)) || decide (dst_off > aU8VecLenTyped dst)) ||
            decide (dlen > aU8VecLenTyped dst - dst_off)) then dst
        else eval_decode_body buf body_s cur dst dst_off
    else if (if cap < end_ then pem_checked_has_5_hyphens_p_typed buf cur end_ else false) then dst
    else
      let ps := Int.fmod (Int.fdiv st 4) 4
      if !decide (ps = 0) then dst
      else if (pem_checked_flag_set_p_typed flags 8 && decide (prev ≥ 0)) && !decide (prev = 64) then dst
      else
        let pk := eval_scan_b64_line buf cur end_ cap flags st
        if pk < 0 then dst
        else
          let le := Int.fdiv pk 1024
          let nst := Int.fmod pk 1024
          let llen := le - cur
          if llen ≤ 0 then dst
          else if pem_checked_flag_set_p_typed flags 8 && decide (llen > 64) then dst
          else
            let nb64 := cnt + llen
            if 3 * Int.fdiv nb64 4 - 2 > max_der then dst
            else eval_scan_body_decode buf (pem_checked_line_next_typed buf le end_) end_ cap flags max_der
                   ls le_ body_s nst nb64 llen dst dst_off k

private theorem eval_scan_body_decode_eq_nat (k : Nat) :
    ∀ (buf : List Int) (cur end_ cap flags max_der ls le_ body_s st cnt prev : Int) (dst : List Int) (dst_off : Int),
      pem_checked_scan_body_decode_typed buf cur end_ cap flags max_der ls le_ body_s st cnt prev dst dst_off (↑k) (by omega) =
        eval_scan_body_decode buf cur end_ cap flags max_der ls le_ body_s st cnt prev dst dst_off k := by
  induction k with
  | zero =>
    intro buf cur end_ cap flags max_der ls le_ body_s st cnt prev dst dst_off
    unfold pem_checked_scan_body_decode_typed eval_scan_body_decode
    by_cases h1 : cur ≥ cap <;> simp only [h1, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
  | succ m ih =>
    intro buf cur end_ cap flags max_der ls le_ body_s st cnt prev dst dst_off
    conv => lhs; unfold pem_checked_scan_body_decode_typed
    unfold eval_scan_body_decode
    by_cases h1 : cur ≥ cap
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega,
                 eval_scan_line_end_eq, eval_validate_end_line_eq, eval_scan_b64_line_eq, eval_decode_body_eq]
      by_cases h5 : pem_checked_has_5_hyphens_p_typed buf cur cap = true
      · simp only [h5, ↓reduceDIte, ↓reduceIte]
        generalize eval_scan_line_end buf cur end_ cap flags = le
        by_cases hle : le < 0
        · simp only [hle, ↓reduceDIte, ↓reduceIte]
        · simp only [hle, ↓reduceDIte, ↓reduceIte, dite_eq_ite]
      · simp only [h5, Bool.false_eq_true, dite_eq_ite, ↓reduceDIte, ↓reduceIte]
        by_cases h5e : (if cap < end_ then pem_checked_has_5_hyphens_p_typed buf cur end_ else false) = true
        · simp only [h5e, ↓reduceIte]
        · simp only [h5e, Bool.false_eq_true, ↓reduceIte]
          by_cases hps : Int.fmod (Int.fdiv st 4) 4 = 0
          · simp only [hps, decide_true, Bool.not_true, Bool.false_eq_true, not_true_eq_false, ↓reduceDIte, ↓reduceIte]
            by_cases hprev : ((pem_checked_flag_set_p_typed flags 8 && decide (prev ≥ 0)) && !decide (prev = 64)) = true
            · simp only [hprev, ↓reduceDIte, ↓reduceIte]
            · simp only [hprev, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
              generalize eval_scan_b64_line buf cur end_ cap flags st = pk
              by_cases hpk : pk < 0
              · simp only [hpk, ↓reduceDIte, ↓reduceIte]
              · simp only [hpk, ↓reduceDIte, ↓reduceIte]
                by_cases hll : Int.fdiv pk 1024 - cur ≤ 0
                · simp only [hll, ↓reduceDIte, ↓reduceIte]
                · simp only [hll, ↓reduceDIte, ↓reduceIte]
                  by_cases h64 : (pem_checked_flag_set_p_typed flags 8 && decide (Int.fdiv pk 1024 - cur > 64)) = true
                  · simp only [h64, ↓reduceDIte, ↓reduceIte]
                  · simp only [h64, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
                    by_cases hmd : 3 * Int.fdiv (cnt + (Int.fdiv pk 1024 - cur)) 4 - 2 > max_der
                    · simp only [hmd, ↓reduceDIte, ↓reduceIte]
                    · simp only [hmd, ↓reduceDIte, ↓reduceIte]; exact ih _ _ _ _ _ _ _ _ _ _ _ _ _ _
          · simp only [hps, decide_false, Bool.not_false, not_false_eq_true, ↓reduceDIte, ↓reduceIte]

private theorem eval_scan_body_decode_eq (buf : List Int) (cur end_ cap flags max_der ls le_ body_s st cnt prev : Int)
    (dst : List Int) (dst_off rem : Int) (h : rem ≥ 0) :
    pem_checked_scan_body_decode_typed buf cur end_ cap flags max_der ls le_ body_s st cnt prev dst dst_off rem h =
      eval_scan_body_decode buf cur end_ cap flags max_der ls le_ body_s st cnt prev dst dst_off rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using
    eval_scan_body_decode_eq_nat k buf cur end_ cap flags max_der ls le_ body_s st cnt prev dst dst_off

private def eval_copy_u8_loop (src : List Int) (i n : Int) (dst : List Int) (wp : Int) : Nat → List Int
  | 0 => dst
  | k + 1 =>
    if i ≥ n then dst
    else eval_copy_u8_loop src (i + 1) n (pem_checked_put_u8_typed dst wp (pem_checked_get_u8_typed src i)) (wp + 1) k

private theorem eval_copy_u8_loop_eq_nat (k : Nat) :
    ∀ (src : List Int) (i n : Int) (dst : List Int) (wp : Int),
      pem_checked_copy_u8_loop_typed src i n dst wp (↑k) (by omega) =
        eval_copy_u8_loop src i n dst wp k := by
  induction k with
  | zero =>
    intro src i n dst wp; unfold pem_checked_copy_u8_loop_typed eval_copy_u8_loop
    by_cases h : i ≥ n <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
  | succ m ih =>
    intro src i n dst wp; conv => lhs; unfold pem_checked_copy_u8_loop_typed
    unfold eval_copy_u8_loop
    by_cases h1 : i ≥ n
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      exact ih _ _ _ _ _

private theorem eval_copy_u8_loop_eq (src : List Int) (i n : Int) (dst : List Int) (wp rem : Int) (h : rem ≥ 0) :
    pem_checked_copy_u8_loop_typed src i n dst wp rem h = eval_copy_u8_loop src i n dst wp rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_copy_u8_loop_eq_nat k src i n dst wp

private def eval_encode_b64_64_loop (der : List Int) (sp se : Int) (dst : List Int) (dp col : Int) : Nat → List Int
  | 0 => pem_checked_encode_b64_tail_typed der sp (se - sp) dst dp col
  | k + 1 =>
    if se - sp < 3 then pem_checked_encode_b64_tail_typed der sp (se - sp) dst dp col
    else
      let b0 := pem_checked_get_u8_typed der sp
      let b1 := pem_checked_get_u8_typed der (sp + 1)
      let b2 := pem_checked_get_u8_typed der (sp + 2)
      let d0 := pem_checked_put_u8_typed dst dp (pem_checked_b64_std_char_typed (Int.fdiv b0 4))
      let d1 := pem_checked_put_u8_typed d0 (dp + 1) (pem_checked_b64_std_char_typed (Int.fmod b0 4 * 16 + Int.fdiv b1 16))
      let d2 := pem_checked_put_u8_typed d1 (dp + 2) (pem_checked_b64_std_char_typed (Int.fmod b1 16 * 4 + Int.fdiv b2 64))
      let d3 := pem_checked_put_u8_typed d2 (dp + 3) (pem_checked_b64_std_char_typed (Int.fmod b2 64))
      let ncol := col + 4
      let ndp := dp + 4
      let is64 := decide (ncol = 64)
      let d4 := if is64 then pem_checked_put_u8_typed d3 ndp 10 else d3
      eval_encode_b64_64_loop der (sp + 3) se d4 (if is64 then ndp + 1 else ndp) (if is64 then 0 else ncol) k

private theorem eval_encode_b64_64_loop_eq_nat (k : Nat) :
    ∀ (der : List Int) (sp se : Int) (dst : List Int) (dp col : Int),
      pem_checked_encode_b64_64_loop_typed der sp se dst dp col (↑k) (by omega) =
        eval_encode_b64_64_loop der sp se dst dp col k := by
  induction k with
  | zero =>
    intro der sp se dst dp col; unfold pem_checked_encode_b64_64_loop_typed eval_encode_b64_64_loop
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
  | succ m ih =>
    intro der sp se dst dp col; conv => lhs; unfold pem_checked_encode_b64_64_loop_typed
    unfold eval_encode_b64_64_loop
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    by_cases h1 : se - sp < 3
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, ↓reduceDIte, ↓reduceIte, dite_eq_ite]
      exact ih _ _ _ _ _ _

private theorem eval_encode_b64_64_loop_eq (der : List Int) (sp se : Int) (dst : List Int) (dp col rem : Int) (h : rem ≥ 0) :
    pem_checked_encode_b64_64_loop_typed der sp se dst dp col rem h =
      eval_encode_b64_64_loop der sp se dst dp col rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_encode_b64_64_loop_eq_nat k der sp se dst dp col

private def eval_pem_classify_label (buf : List Int) (ls le : Int) : Int :=
  if !eval_label_valid_p buf ls le then -5
  else
    let n := le - ls
    if (if n = 11 then pem_checked_match_cert_p_typed buf ls else false) then 1
    else if (if n = 11 then pem_checked_match_priv_key_p_typed buf ls else false) then 2
    else if (if n = 10 then
      if pem_checked_get_u8_typed buf ls = 80 then
      if pem_checked_get_u8_typed buf (ls + 1) = 85 then
      if pem_checked_get_u8_typed buf (ls + 2) = 66 then
      if pem_checked_get_u8_typed buf (ls + 3) = 76 then
      if pem_checked_get_u8_typed buf (ls + 4) = 73 then
      if pem_checked_get_u8_typed buf (ls + 5) = 67 then
      if pem_checked_get_u8_typed buf (ls + 6) = 32 then
      if pem_checked_get_u8_typed buf (ls + 7) = 75 then
      if pem_checked_get_u8_typed buf (ls + 8) = 69 then
      decide (pem_checked_get_u8_typed buf (ls + 9) = 89)
      else false else false else false else false else false else false else false else false else false else false) then 3
    else if (if n = 19 then
      if pem_checked_match_cert_p_typed buf ls then
      if pem_checked_get_u8_typed buf (ls + 11) = 32 then
      if pem_checked_get_u8_typed buf (ls + 12) = 82 then
      if pem_checked_get_u8_typed buf (ls + 13) = 69 then
      if pem_checked_get_u8_typed buf (ls + 14) = 81 then
      if pem_checked_get_u8_typed buf (ls + 15) = 85 then
      if pem_checked_get_u8_typed buf (ls + 16) = 69 then
      if pem_checked_get_u8_typed buf (ls + 17) = 83 then
      decide (pem_checked_get_u8_typed buf (ls + 18) = 84)
      else false else false else false else false else false else false else false else false else false) then 4
    else if (if n = 8 then
      if pem_checked_get_u8_typed buf ls = 88 then
      if pem_checked_get_u8_typed buf (ls + 1) = 53 then
      if pem_checked_get_u8_typed buf (ls + 2) = 48 then
      if pem_checked_get_u8_typed buf (ls + 3) = 57 then
      if pem_checked_get_u8_typed buf (ls + 4) = 32 then
      if pem_checked_get_u8_typed buf (ls + 5) = 67 then
      if pem_checked_get_u8_typed buf (ls + 6) = 82 then
      decide (pem_checked_get_u8_typed buf (ls + 7) = 76)
      else false else false else false else false else false else false else false else false) then 5
    else if (if n = 21 then
      if pem_checked_get_u8_typed buf ls = 69 then
      if pem_checked_get_u8_typed buf (ls + 1) = 78 then
      if pem_checked_get_u8_typed buf (ls + 2) = 67 then
      if pem_checked_get_u8_typed buf (ls + 3) = 82 then
      if pem_checked_get_u8_typed buf (ls + 4) = 89 then
      if pem_checked_get_u8_typed buf (ls + 5) = 80 then
      if pem_checked_get_u8_typed buf (ls + 6) = 84 then
      if pem_checked_get_u8_typed buf (ls + 7) = 69 then
      if pem_checked_get_u8_typed buf (ls + 8) = 68 then
      if pem_checked_get_u8_typed buf (ls + 9) = 32 then
      pem_checked_match_priv_key_p_typed buf (ls + 10)
      else false else false else false else false else false else false else false else false else false else false else false) then 6
    else if (if n = 15 then
      if pem_checked_get_u8_typed buf ls = 82 then
      if pem_checked_get_u8_typed buf (ls + 1) = 83 then
      if pem_checked_get_u8_typed buf (ls + 2) = 65 then
      if pem_checked_get_u8_typed buf (ls + 3) = 32 then
      pem_checked_match_priv_key_p_typed buf (ls + 4)
      else false else false else false else false else false) then 7
    else if (if n = 14 then
      if pem_checked_get_u8_typed buf ls = 69 then
      if pem_checked_get_u8_typed buf (ls + 1) = 67 then
      if pem_checked_get_u8_typed buf (ls + 2) = 32 then
      pem_checked_match_priv_key_p_typed buf (ls + 3)
      else false else false else false else false) then 8
    else 9

private theorem eval_pem_classify_label_eq (buf : List Int) (ls le : Int) :
    pem_checked_pem_classify_label_typed buf ls le = eval_pem_classify_label buf ls le := by
  unfold pem_checked_pem_classify_label_typed eval_pem_classify_label
  simp only [eval_label_valid_p_eq, dite_eq_ite]

private def eval_scan_body_meta (buf : List Int) (body_s end_ cap flags max_der bs lid ls le_ : Int) (mt : List Int) : List Int :=
  if body_s > cap then pem_checked_meta_fail_typed mt (if cap < end_ then -13 else -2)
  else eval_scan_body_into buf body_s end_ cap flags max_der bs lid ls le_ body_s 0 0 0 (-1) mt (cap - body_s + 1).toNat

private theorem eval_scan_body_meta_eq (buf : List Int) (body_s end_ cap flags max_der bs lid ls le_ : Int) (mt : List Int) :
    pem_checked_scan_body_meta_typed buf body_s end_ cap flags max_der bs lid ls le_ mt =
      eval_scan_body_meta buf body_s end_ cap flags max_der bs lid ls le_ mt := by
  unfold pem_checked_scan_body_meta_typed eval_scan_body_meta
  simp only [eval_scan_body_into_eq, dite_eq_ite]

private def eval_pem_validate_into (buf : List Int) (pos end_ flags mask max_pem max_der : Int) (mt : List Int) : List Int :=
  if aI64VecLenTyped mt < 10 then mt
  else if (if !pem_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ then true
           else if !pem_checked_pem_flags_valid_p_typed flags then true
           else if max_pem < 0 then true else decide (max_der < 0)) then
    pem_checked_meta_fail_typed mt (-1)
  else if (!pem_checked_flag_set_p_typed flags 2 && decide (end_ - pos > max_pem)) then
    pem_checked_meta_fail_typed mt (-13)
  else if pos = end_ then
    pem_checked_meta_fail_typed mt (-2)
  else
    let cap := if end_ - pos > max_pem then pos + max_pem else end_
    if pos = cap then pem_checked_meta_fail_typed mt (-13)
    else
      let bs := eval_find_begin buf pos end_ cap flags
      if bs < 0 then pem_checked_meta_fail_typed mt bs
      else
        let ble := eval_scan_line_end buf bs end_ cap flags
        if ble < 0 then pem_checked_meta_fail_typed mt ble
        else if (if ble - bs < 17 then true else !pem_checked_has_5_hyphens_p_typed buf (ble - 5) ble) then
          pem_checked_meta_fail_typed mt (-5)
        else
          let ls := bs + 11
          let le_ := ble - 5
          let lid := eval_pem_classify_label buf ls le_
          if lid < 0 then pem_checked_meta_fail_typed mt lid
          else if !pem_checked_pem_label_allowed_p_typed mask lid then
            pem_checked_meta_fail_typed mt (-8)
          else
            eval_scan_body_meta buf (pem_checked_line_next_typed buf ble end_) end_ cap flags max_der bs lid ls le_ mt

private theorem eval_pem_validate_into_eq (buf : List Int) (pos end_ flags mask max_pem max_der : Int) (mt : List Int) :
    pem_checked_pem_validate_into_typed buf pos end_ flags mask max_pem max_der mt =
      eval_pem_validate_into buf pos end_ flags mask max_pem max_der mt := by
  unfold pem_checked_pem_validate_into_typed eval_pem_validate_into
  simp only [eval_find_begin_eq, eval_scan_line_end_eq, eval_pem_classify_label_eq, eval_scan_body_meta_eq, dite_eq_ite]

private def eval_pem_validate (buf : List Int) (pos end_ flags mask max_pem max_der : Int) : Int :=
  if (if !pem_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ then true
      else if !pem_checked_pem_flags_valid_p_typed flags then true
      else if max_pem < 0 then true else decide (max_der < 0)) then -1
  else if (!pem_checked_flag_set_p_typed flags 2 && decide (end_ - pos > max_pem)) then -13
  else pem_checked_pem_meta_rc_typed (eval_pem_validate_into buf pos end_ flags mask max_pem max_der pem_checked_pem_meta_new_typed)

private theorem eval_pem_validate_eq (buf : List Int) (pos end_ flags mask max_pem max_der : Int) :
    pem_checked_pem_validate_typed buf pos end_ flags mask max_pem max_der =
      eval_pem_validate buf pos end_ flags mask max_pem max_der := by
  unfold pem_checked_pem_validate_typed eval_pem_validate
  simp only [eval_pem_validate_into_eq, dite_eq_ite]

private def eval_scan_body_decode_start (buf : List Int) (body_s end_ cap flags max_der ls le_ : Int) (dst : List Int) (dst_off : Int) : List Int :=
  if body_s > cap then dst
  else eval_scan_body_decode buf body_s end_ cap flags max_der ls le_ body_s 0 0 (-1) dst dst_off (cap - body_s + 1).toNat

private theorem eval_scan_body_decode_start_eq (buf : List Int) (body_s end_ cap flags max_der ls le_ : Int) (dst : List Int) (dst_off : Int) :
    pem_checked_scan_body_decode_start_typed buf body_s end_ cap flags max_der ls le_ dst dst_off =
      eval_scan_body_decode_start buf body_s end_ cap flags max_der ls le_ dst dst_off := by
  unfold pem_checked_scan_body_decode_start_typed eval_scan_body_decode_start
  simp only [eval_scan_body_decode_eq, dite_eq_ite]

private def eval_pem_decode_check (buf : List Int) (pos end_ flags mask max_pem max_der dst_len dst_off : Int) : Int :=
  if ((decide (dst_len < 0) || decide (dst_off < 0)) || decide (dst_off > dst_len)) then -1
  else
    let m := eval_pem_validate_into buf pos end_ flags mask max_pem max_der pem_checked_pem_meta_new_typed
    let rc := pem_checked_pem_meta_rc_typed m
    if rc < 0 then rc
    else
      let dlen := pem_checked_get_i64_typed m 6
      if dlen > dst_len - dst_off then -1 else dlen

private theorem eval_pem_decode_check_eq (buf : List Int) (pos end_ flags mask max_pem max_der dst_len dst_off : Int) :
    pem_checked_pem_decode_check_typed buf pos end_ flags mask max_pem max_der dst_len dst_off =
      eval_pem_decode_check buf pos end_ flags mask max_pem max_der dst_len dst_off := by
  unfold pem_checked_pem_decode_check_typed eval_pem_decode_check
  simp only [eval_pem_validate_into_eq, dite_eq_ite]

private def eval_pem_decode_into (buf : List Int) (pos end_ flags mask max_pem max_der : Int) (dst : List Int) (dst_off : Int) : List Int :=
  if (if !pem_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ then true
      else if !pem_checked_pem_flags_valid_p_typed flags then true
      else if max_pem < 0 then true else if max_der < 0 then true
      else if dst_off < 0 then true else decide (dst_off > aU8VecLenTyped dst)) then dst
  else if (!pem_checked_flag_set_p_typed flags 2 && decide (end_ - pos > max_pem)) then dst
  else if pos = end_ then dst
  else
    let cap := if end_ - pos > max_pem then pos + max_pem else end_
    if pos = cap then dst
    else
      let bs := eval_find_begin buf pos end_ cap flags
      if bs < 0 then dst
      else
        let ble := eval_scan_line_end buf bs end_ cap flags
        if ble < 0 then dst
        else if (if ble - bs < 17 then true else !pem_checked_has_5_hyphens_p_typed buf (ble - 5) ble) then dst
        else
          let ls := bs + 11
          let le_ := ble - 5
          let lid := eval_pem_classify_label buf ls le_
          if (if lid < 0 then true else !pem_checked_pem_label_allowed_p_typed mask lid) then dst
          else eval_scan_body_decode_start buf (pem_checked_line_next_typed buf ble end_) end_ cap flags max_der ls le_ dst dst_off

private theorem eval_pem_decode_into_eq (buf : List Int) (pos end_ flags mask max_pem max_der : Int) (dst : List Int) (dst_off : Int) :
    pem_checked_pem_decode_into_typed buf pos end_ flags mask max_pem max_der dst dst_off =
      eval_pem_decode_into buf pos end_ flags mask max_pem max_der dst dst_off := by
  unfold pem_checked_pem_decode_into_typed eval_pem_decode_into
  simp only [eval_find_begin_eq, eval_scan_line_end_eq, eval_pem_classify_label_eq, eval_scan_body_decode_start_eq, dite_eq_ite]

private def eval_pem_encode_check (label der : List Int) (der_pos der_len dst_len dst_off : Int) : Int :=
  let ll := aU8VecLenTyped label
  if !eval_label_valid_p label 0 ll then -5
  else if (!pem_checked_check_span_typed (aU8VecLenTyped der) der_pos der_len || decide (der_len < 1)) then -1
  else
    let total := pem_checked_pem_encode_size_typed ll der_len
    if (((((decide (total < 0) || decide (dst_len < 0)) || decide (dst_off < 0)) ||
          decide (dst_off > dst_len)) || decide (total > dst_len - dst_off))) then -1
    else total

private theorem eval_pem_encode_check_eq (label der : List Int) (der_pos der_len dst_len dst_off : Int) :
    pem_checked_pem_encode_check_typed label der der_pos der_len dst_len dst_off =
      eval_pem_encode_check label der der_pos der_len dst_len dst_off := by
  unfold pem_checked_pem_encode_check_typed eval_pem_encode_check
  simp only [eval_label_valid_p_eq, dite_eq_ite]

private def eval_copy_u8 (src : List Int) (n : Int) (dst : List Int) (wp : Int) : List Int :=
  if n < 0 then dst else eval_copy_u8_loop src 0 n dst wp n.toNat

private theorem eval_copy_u8_eq (src : List Int) (n : Int) (dst : List Int) (wp : Int) :
    pem_checked_copy_u8_typed src n dst wp = eval_copy_u8 src n dst wp := by
  unfold pem_checked_copy_u8_typed eval_copy_u8
  simp only [eval_copy_u8_loop_eq, dite_eq_ite]

private def eval_write_begin_line (label : List Int) (ll : Int) (dst : List Int) (wp : Int) : List Int :=
  let d0 := pem_checked_write_5_hyphens_typed dst wp
  let d1 := pem_checked_put_u8_typed (pem_checked_put_u8_typed (pem_checked_put_u8_typed (pem_checked_put_u8_typed (pem_checked_put_u8_typed (pem_checked_put_u8_typed d0 (wp + 5) 66) (wp + 6) 69) (wp + 7) 71) (wp + 8) 73) (wp + 9) 78) (wp + 10) 32
  let d2 := eval_copy_u8 label ll d1 (wp + 11)
  let p := wp + 11 + ll
  let d3 := pem_checked_write_5_hyphens_typed d2 p
  pem_checked_put_u8_typed d3 (p + 5) 10

private theorem eval_write_begin_line_eq (label : List Int) (ll : Int) (dst : List Int) (wp : Int) :
    pem_checked_write_begin_line_typed label ll dst wp = eval_write_begin_line label ll dst wp := by
  unfold pem_checked_write_begin_line_typed eval_write_begin_line
  simp only [eval_copy_u8_eq]

private def eval_write_end_line (label : List Int) (ll : Int) (dst : List Int) (wp : Int) : List Int :=
  let d0 := pem_checked_write_5_hyphens_typed dst wp
  let d1 := pem_checked_put_u8_typed (pem_checked_put_u8_typed (pem_checked_put_u8_typed (pem_checked_put_u8_typed d0 (wp + 5) 69) (wp + 6) 78) (wp + 7) 68) (wp + 8) 32
  let d2 := eval_copy_u8 label ll d1 (wp + 9)
  let p := wp + 9 + ll
  let d3 := pem_checked_write_5_hyphens_typed d2 p
  pem_checked_put_u8_typed d3 (p + 5) 10

private theorem eval_write_end_line_eq (label : List Int) (ll : Int) (dst : List Int) (wp : Int) :
    pem_checked_write_end_line_typed label ll dst wp = eval_write_end_line label ll dst wp := by
  unfold pem_checked_write_end_line_typed eval_write_end_line
  simp only [eval_copy_u8_eq]

private def eval_encode_b64_64 (der : List Int) (der_pos der_len : Int) (dst : List Int) (body_off : Int) : List Int :=
  if der_len < 0 then dst
  else eval_encode_b64_64_loop der der_pos (der_pos + der_len) dst body_off 0 (Int.fdiv der_len 3 + 1).toNat

private theorem eval_encode_b64_64_eq (der : List Int) (der_pos der_len : Int) (dst : List Int) (body_off : Int) :
    pem_checked_encode_b64_64_typed der der_pos der_len dst body_off =
      eval_encode_b64_64 der der_pos der_len dst body_off := by
  unfold pem_checked_encode_b64_64_typed eval_encode_b64_64
  simp only [eval_encode_b64_64_loop_eq, dite_eq_ite]

private def eval_pem_encode_into (label der : List Int) (der_pos der_len : Int) (dst : List Int) (dst_off : Int) : List Int :=
  let total := eval_pem_encode_check label der der_pos der_len (aU8VecLenTyped dst) dst_off
  if total < 0 then dst
  else
    let ll := aU8VecLenTyped label
    let d0 := eval_write_begin_line label ll dst dst_off
    let body_off := dst_off + 17 + ll
    let d1 := eval_encode_b64_64 der der_pos der_len d0 body_off
    let end_off := dst_off + total - (15 + ll)
    eval_write_end_line label ll d1 end_off

private theorem eval_pem_encode_into_eq (label der : List Int) (der_pos der_len : Int) (dst : List Int) (dst_off : Int) :
    pem_checked_pem_encode_into_typed label der der_pos der_len dst dst_off =
      eval_pem_encode_into label der der_pos der_len dst dst_off := by
  unfold pem_checked_pem_encode_into_typed eval_pem_encode_into
  simp only [eval_pem_encode_check_eq, eval_write_begin_line_eq, eval_encode_b64_64_eq, eval_write_end_line_eq, dite_eq_ite]

private def strBytes (s : String) : List Int :=
  s.toList.map (fun c => Int.ofNat c.toNat)

/-- Concrete end-to-end witnesses pinning ALL 13 PEM error codes (`-1..-13`) on `pem-validate`:
    `-1` bad flags, `-2` empty EOF, `-3` disallowed pre-text, `-4` bare CR / NUL / CRLF under
    `FLAG-REQUIRE-LF-ONLY`, `-5` malformed BEGIN label, `-6` malformed END boundary,
    `-7` BEGIN/END label mismatch, `-8` label disallowed by mask, `-9` invalid Base64 syntax,
    `-10` non-zero trailing pad bits (`1-pad` and `2-pad`), `-11` non-canonical line length under
    `FLAG-REQUIRE-CANONICAL-64`, `-12` disallowed post-text, `-13` `max-pem` and `max-der` caps. -/
theorem pem_all_13_error_codes_pinned_witnesses :
    let okPem := strBytes "-----BEGIN A-----\nAQID\n-----END A-----\n"
    let certPem := strBytes "-----BEGIN CERTIFICATE-----\nAQID\n-----END CERTIFICATE-----\n"
    let prePem := strBytes "x\n-----BEGIN A-----\nAQID\n-----END A-----\n"
    let crPem := strBytes "-----BEGIN A-----\rAQID\n-----END A-----\n"
    let crlfPem := strBytes "-----BEGIN A-----\r\nAQID\r\n-----END A-----\r\n"
    let badBegin := strBytes "-----BEGIN a-----\nAQID\n-----END a-----\n"
    let badLeadHyph := strBytes "-----BEGIN -A-----\nAQID\n-----END -A-----\n"
    let badDblHyph := strBytes "-----BEGIN A--B-----\nAQID\n-----END A--B-----\n"
    let badEnd := strBytes "-----BEGIN A-----\nAQID\n-----END A----\n"
    let mismatch := strBytes "-----BEGIN A-----\nAQID\n-----END B-----\n"
    let badB64 := strBytes "-----BEGIN A-----\nAQ!D\n-----END A-----\n"
    let badPad2 := strBytes "-----BEGIN A-----\nAR==\n-----END A-----\n"
    let badPad1 := strBytes "-----BEGIN A-----\nAAB=\n-----END A-----\n"
    let nonCan64 := strBytes "-----BEGIN A-----\nAQID\nBA==\n-----END A-----\n"
    let postPem := strBytes "-----BEGIN A-----\nAQID\n-----END A-----\nx\n"
    pem_checked_pem_validate_typed okPem 0 (aU8VecLenTyped okPem) 16 511 4096 4096 = -1 ∧
    pem_checked_pem_validate_typed okPem 0 0 0 511 4096 4096 = -2 ∧
    pem_checked_pem_validate_typed prePem 0 (aU8VecLenTyped prePem) 0 511 4096 4096 = -3 ∧
    pem_checked_pem_validate_typed crPem 0 (aU8VecLenTyped crPem) 0 511 4096 4096 = -4 ∧
    pem_checked_pem_validate_typed crlfPem 0 (aU8VecLenTyped crlfPem) 4 511 4096 4096 = -4 ∧
    pem_checked_pem_validate_typed badBegin 0 (aU8VecLenTyped badBegin) 0 511 4096 4096 = -5 ∧
    pem_checked_pem_validate_typed badLeadHyph 0 (aU8VecLenTyped badLeadHyph) 0 511 4096 4096 = -5 ∧
    pem_checked_pem_validate_typed badDblHyph 0 (aU8VecLenTyped badDblHyph) 0 511 4096 4096 = -5 ∧
    pem_checked_pem_validate_typed badEnd 0 (aU8VecLenTyped badEnd) 0 511 4096 4096 = -6 ∧
    pem_checked_pem_validate_typed mismatch 0 (aU8VecLenTyped mismatch) 0 511 4096 4096 = -7 ∧
    pem_checked_pem_validate_typed certPem 0 (aU8VecLenTyped certPem) 0 2 4096 4096 = -8 ∧
    pem_checked_pem_validate_typed badB64 0 (aU8VecLenTyped badB64) 0 511 4096 4096 = -9 ∧
    pem_checked_pem_validate_typed badPad2 0 (aU8VecLenTyped badPad2) 0 511 4096 4096 = -10 ∧
    pem_checked_pem_validate_typed badPad1 0 (aU8VecLenTyped badPad1) 0 511 4096 4096 = -10 ∧
    pem_checked_pem_validate_typed nonCan64 0 (aU8VecLenTyped nonCan64) 8 511 4096 4096 = -11 ∧
    pem_checked_pem_validate_typed postPem 0 (aU8VecLenTyped postPem) 0 511 4096 4096 = -12 ∧
    pem_checked_pem_validate_typed okPem 0 (aU8VecLenTyped okPem) 0 511 10 4096 = -13 ∧
    pem_checked_pem_validate_typed okPem 0 (aU8VecLenTyped okPem) 0 511 4096 2 = -13 ∧
    pem_checked_pem_validate_typed certPem 0 (aU8VecLenTyped certPem) 2 511 35 1000 = -13 ∧
    pem_checked_pem_validate_typed certPem 0 (aU8VecLenTyped certPem) 2 511 36 1000 = -13 ∧
    pem_checked_pem_validate_typed certPem 0 (aU8VecLenTyped certPem) 2 511 38 1000 = -13 := by
  dsimp only
  simp only [eval_pem_validate_eq]
  decide

set_option maxRecDepth 2048 in
/-- Concrete end-to-end witnesses pinning all 9 RFC 7468 label classifications (`1..9`),
    canonical 64-col LF & CRLF acceptance, `FLAG-ALLOW-PRE-TEXT` (`1`), `FLAG-ALLOW-POST-TEXT`
    (`2`) multi-PEM chain stepping, `FLAG-REQUIRE-LF-ONLY` (`4`), and `FLAG-REQUIRE-CANONICAL-64`
    (`8`). -/
theorem pem_rfc7468_labels_and_flags_witnesses :
    let l1 := strBytes "CERTIFICATE"
    let l2 := strBytes "PRIVATE KEY"
    let l3 := strBytes "PUBLIC KEY"
    let l4 := strBytes "CERTIFICATE REQUEST"
    let l5 := strBytes "X509 CRL"
    let l6 := strBytes "ENCRYPTED PRIVATE KEY"
    let l7 := strBytes "RSA PRIVATE KEY"
    let l8 := strBytes "EC PRIVATE KEY"
    let l9 := strBytes "CUSTOM LABEL"
    let lHyph := strBytes "A-B"
    let hyphPem := strBytes "-----BEGIN A-B-----\nAQID\n-----END A-B-----\n"
    let crlfPem := strBytes "-----BEGIN A-----\r\nAQID\r\n-----END A-----\r\n"
    let prePem := strBytes "x\n-----BEGIN A-----\nAQID\n-----END A-----\n"
    let chain := strBytes "-----BEGIN A-----\nAQ==\n-----END A-----\n-----BEGIN B-----\nAg==\n-----END B-----\n"
    let b64_64 := "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA\nAQ==\n"
    let can64 := strBytes ("-----BEGIN A-----\n" ++ b64_64 ++ "-----END A-----\n")
    let nxt1 := pem_checked_pem_validate_typed chain 0 (aU8VecLenTyped chain) 2 511 4096 4096
    pem_checked_pem_classify_label_typed l1 0 (aU8VecLenTyped l1) = 1 ∧
    pem_checked_pem_classify_label_typed l2 0 (aU8VecLenTyped l2) = 2 ∧
    pem_checked_pem_classify_label_typed l3 0 (aU8VecLenTyped l3) = 3 ∧
    pem_checked_pem_classify_label_typed l4 0 (aU8VecLenTyped l4) = 4 ∧
    pem_checked_pem_classify_label_typed l5 0 (aU8VecLenTyped l5) = 5 ∧
    pem_checked_pem_classify_label_typed l6 0 (aU8VecLenTyped l6) = 6 ∧
    pem_checked_pem_classify_label_typed l7 0 (aU8VecLenTyped l7) = 7 ∧
    pem_checked_pem_classify_label_typed l8 0 (aU8VecLenTyped l8) = 8 ∧
    pem_checked_pem_classify_label_typed l9 0 (aU8VecLenTyped l9) = 9 ∧
    pem_checked_pem_classify_label_typed lHyph 0 (aU8VecLenTyped lHyph) = 9 ∧
    pem_checked_pem_validate_typed hyphPem 0 (aU8VecLenTyped hyphPem) 0 511 4096 4096 = aU8VecLenTyped hyphPem ∧
    pem_checked_pem_validate_typed crlfPem 0 (aU8VecLenTyped crlfPem) 0 511 4096 4096 = aU8VecLenTyped crlfPem ∧
    pem_checked_pem_validate_typed prePem 0 (aU8VecLenTyped prePem) 1 511 4096 4096 = aU8VecLenTyped prePem ∧
    nxt1 > 0 ∧
    nxt1 < aU8VecLenTyped chain ∧
    pem_checked_pem_validate_typed chain nxt1 (aU8VecLenTyped chain) 0 511 4096 4096 = aU8VecLenTyped chain ∧
    pem_checked_pem_validate_typed can64 0 (aU8VecLenTyped can64) 12 511 4096 4096 = aU8VecLenTyped can64 := by
  simp only [eval_pem_classify_label_eq, eval_pem_validate_eq]
  decide

/-- Concrete end-to-end witnesses pinning exact `pem-decode-into` byte recovery for 1-byte (`==`),
    2-byte (`=`), 3-byte (unpadded), and CRLF-delimited multi-line PEM payloads, plus untouched
    destination on decode error. -/
theorem pem_decode_into_byte_recovery_witnesses :
    let p1 := strBytes "-----BEGIN A-----\nAQ==\n-----END A-----\n"
    let p2 := strBytes "-----BEGIN A-----\nAQI=\n-----END A-----\n"
    let p3 := strBytes "-----BEGIN A-----\nAQID\n-----END A-----\n"
    let p5 := strBytes "-----BEGIN A-----\r\nAQID\r\nBAU=\r\n-----END A-----\r\n"
    let bad := strBytes "-----BEGIN A-----\nAR==\n-----END A-----\n"
    pem_checked_pem_decode_check_typed p1 0 (aU8VecLenTyped p1) 0 511 4096 4096 1 0 = 1 ∧
    pem_checked_pem_decode_into_typed p1 0 (aU8VecLenTyped p1) 0 511 4096 4096 [0] 0 = [1] ∧
    pem_checked_pem_decode_check_typed p2 0 (aU8VecLenTyped p2) 0 511 4096 4096 2 0 = 2 ∧
    pem_checked_pem_decode_into_typed p2 0 (aU8VecLenTyped p2) 0 511 4096 4096 [0, 0] 0 = [1, 2] ∧
    pem_checked_pem_decode_check_typed p3 0 (aU8VecLenTyped p3) 0 511 4096 4096 3 0 = 3 ∧
    pem_checked_pem_decode_into_typed p3 0 (aU8VecLenTyped p3) 0 511 4096 4096 [0, 0, 0] 0 = [1, 2, 3] ∧
    pem_checked_pem_decode_check_typed p5 0 (aU8VecLenTyped p5) 0 511 4096 4096 5 0 = 5 ∧
    pem_checked_pem_decode_into_typed p5 0 (aU8VecLenTyped p5) 0 511 4096 4096 [0, 0, 0, 0, 0] 0 = [1, 2, 3, 4, 5] ∧
    pem_checked_pem_decode_into_typed bad 0 (aU8VecLenTyped bad) 0 511 4096 4096 [9, 9, 9] 0 = [9, 9, 9] := by
  dsimp only
  simp only [eval_pem_decode_check_eq, eval_pem_decode_into_eq]
  decide

set_option maxRecDepth 2048 in
/-- Concrete end-to-end roundtrip witnesses pinning `pem-encode-into -> pem-validate-into ->
    pem-decode-into` for 1-byte (`==`), 2-byte (`=`), and 3-byte (unpadded) DER payloads under
    `flags = 12` (`FLAG-REQUIRE-LF-ONLY | FLAG-REQUIRE-CANONICAL-64`). -/
theorem pem_encode_validate_decode_roundtrip_witnesses :
    let lbl := strBytes "A"
    let d1 : List Int := [48]
    let d2 : List Int := [48, 0]
    let d3 : List Int := [48, 1, 255]
    let n1 := pem_checked_pem_encode_size_typed 1 1
    let n2 := pem_checked_pem_encode_size_typed 1 2
    let n3 := pem_checked_pem_encode_size_typed 1 3
    let e1 := pem_checked_pem_encode_into_typed lbl d1 0 1 (aU8VecMakeTyped n1 0) 0
    let e2 := pem_checked_pem_encode_into_typed lbl d2 0 2 (aU8VecMakeTyped n2 0) 0
    let e3 := pem_checked_pem_encode_into_typed lbl d3 0 3 (aU8VecMakeTyped n3 0) 0
    let m3 := pem_checked_pem_validate_into_typed e3 0 n3 12 511 4096 4096 pem_checked_pem_meta_new_typed
    pem_checked_pem_validate_typed e1 0 n1 12 511 4096 4096 = n1 ∧
    pem_checked_pem_decode_into_typed e1 0 n1 12 511 4096 4096 (aU8VecMakeTyped 1 0) 0 = d1 ∧
    pem_checked_pem_validate_typed e2 0 n2 12 511 4096 4096 = n2 ∧
    pem_checked_pem_decode_into_typed e2 0 n2 12 511 4096 4096 (aU8VecMakeTyped 2 0) 0 = d2 ∧
    pem_checked_pem_meta_rc_typed m3 = n3 ∧
    pem_checked_get_i64_typed m3 1 = 9 ∧
    pem_checked_get_i64_typed m3 6 = 3 ∧
    pem_checked_get_i64_typed m3 7 = 1 ∧
    pem_checked_pem_decode_into_typed e3 0 n3 12 511 4096 4096 (aU8VecMakeTyped 3 0) 0 = d3 := by
  have he1 :
      pem_checked_pem_encode_into_typed (strBytes "A") [48] 0 1
        (aU8VecMakeTyped (pem_checked_pem_encode_size_typed 1 1) 0) 0 =
      strBytes "-----BEGIN A-----\nMA==\n-----END A-----\n" := by
    simp only [eval_pem_encode_into_eq]; decide
  have he2 :
      pem_checked_pem_encode_into_typed (strBytes "A") [48, 0] 0 2
        (aU8VecMakeTyped (pem_checked_pem_encode_size_typed 1 2) 0) 0 =
      strBytes "-----BEGIN A-----\nMAA=\n-----END A-----\n" := by
    simp only [eval_pem_encode_into_eq]; decide
  have he3 :
      pem_checked_pem_encode_into_typed (strBytes "A") [48, 1, 255] 0 3
        (aU8VecMakeTyped (pem_checked_pem_encode_size_typed 1 3) 0) 0 =
      strBytes "-----BEGIN A-----\nMAH/\n-----END A-----\n" := by
    simp only [eval_pem_encode_into_eq]; decide
  dsimp only
  rw [he1, he2, he3]
  simp only [eval_pem_validate_eq, eval_pem_validate_into_eq, eval_pem_decode_into_eq]
  decide

/-! ## Complete Axiom Audit (100% of Public Theorems) -/

#print axioms pem_meta_new_exact
#print axioms pem_b64_std_bijection_universal
#print axioms pem_b64_trailing_bits_impossibility_universal
#print axioms pem_flags_bounds_universal
#print axioms pem_validate_into_undersized_meta_universal
#print axioms pem_validate_into_reused_overwrite_universal
#print axioms pem_wrapper_propagation_universal
#print axioms pem_label_mismatch_impossibility_universal
#print axioms pem_label_allowlist_and_classifier_universal
#print axioms pem_validate_label_disallowed_universal
#print axioms pem_61bit_fixnum_range_safety_universal
#print axioms pem_cap_monotonicity_universal
#print axioms pem_encode_into_error_unchanged_universal
#print axioms pem_decode_into_error_unchanged_universal
#print axioms pem_all_13_error_codes_pinned_witnesses
#print axioms pem_rfc7468_labels_and_flags_witnesses
#print axioms pem_decode_into_byte_recovery_witnesses
#print axioms pem_encode_validate_decode_roundtrip_witnesses

end PemCheckedProof
