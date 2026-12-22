-- @alien-proof: extracted
/-
  CoseCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/cose_checked.aln` (RFC 9052 / RFC 9053 / RFC 8392 COSE_Sign1,
  COSE_Mac0, and CWT Claims Anti-CVE Wire Validator + Canonical Deterministic CBOR Encoders),
  extracted mechanically into `CoseCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import CoseCheckedExtracted

namespace CoseCheckedProof
open AlienPrelude CoseCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Universal Core (Buffer, Meta Hygiene, Flags, Alg-Mask & Fix61 Bounds) -/

private theorem i64Len_set (xs : List Int) (i v : Int) :
    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by
  unfold aI64VecLenTyped aI64VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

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
    aI64VecLenTyped (cose_checked_put_i64_typed m i v) = aI64VecLenTyped m := by
  unfold cose_checked_put_i64_typed; split
  · exact i64Len_set m i v
  · rfl

private theorem put_i64_eq (m : List Int) (i v : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped m) :
    cose_checked_put_i64_typed m i v = aI64VecSetTyped m i v := by
  unfold cose_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped m))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem put_i64_ref_same (m : List Int) (i v : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped m) :
    aI64VecRefTyped (cose_checked_put_i64_typed m i v) i = v := by
  rw [put_i64_eq m i v h0 h1]; exact i64Ref_set_same m i v h0 h1

private theorem put_i64_ref_ne (m : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (cose_checked_put_i64_typed m i v) j = aI64VecRefTyped m j := by
  unfold cose_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne m i j v (by omega) hj hne
  · rfl

private theorem meta_write_lo_len (m : List Int) (s0 s1 s2 s3 s4 s5 s6 : Int) :
    aI64VecLenTyped (cose_checked_meta_write_lo_typed m s0 s1 s2 s3 s4 s5 s6) =
      aI64VecLenTyped m := by
  unfold cose_checked_meta_write_lo_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_write_hi_len (m : List Int) (s7 s8 s9 s10 s11 s12 s13 : Int) :
    aI64VecLenTyped (cose_checked_meta_write_hi_typed m s7 s8 s9 s10 s11 s12 s13) =
      aI64VecLenTyped m := by
  unfold cose_checked_meta_write_hi_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_fail_len (m : List Int) (err : Int) :
    aI64VecLenTyped (cose_checked_meta_fail_typed m err) = aI64VecLenTyped m := by
  unfold cose_checked_meta_fail_typed
  rw [meta_write_hi_len, meta_write_lo_len]

/-- Universal zero-stale-slot hygiene: `meta-fail` preserves length, writes `err` into slot 0
    (`cose-meta-rc`), and clears every metadata slot `1..13` to `-1`. -/
theorem cose_meta_fail_clears_stale_slots (m : List Int) (err : Int)
    (hm : 14 ≤ aI64VecLenTyped m) :
    aI64VecLenTyped (cose_checked_meta_fail_typed m err) = aI64VecLenTyped m ∧
    cose_checked_cose_meta_rc_typed (cose_checked_meta_fail_typed m err) = err ∧
    (∀ j : Int, 1 ≤ j → j ≤ 13 →
      aI64VecRefTyped (cose_checked_meta_fail_typed m err) j = -1) := by
  refine ⟨meta_fail_len m err, ?_, ?_⟩
  · unfold cose_checked_cose_meta_rc_typed cose_checked_get_i64_typed
    rw [meta_fail_len m err]
    simp only [show ¬ (aI64VecLenTyped m < 14) by omega, ↓reduceDIte]
    have h0 : ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped m))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [h0, ↓reduceDIte]
    unfold cose_checked_meta_fail_typed cose_checked_meta_write_hi_typed cose_checked_meta_write_lo_typed
    simp only [show ¬ (aI64VecLenTyped m < 14) by omega, ↓reduceDIte]
    have hlo_len : aI64VecLenTyped
        (cose_checked_put_i64_typed (cose_checked_put_i64_typed (cose_checked_put_i64_typed
          (cose_checked_put_i64_typed (cose_checked_put_i64_typed (cose_checked_put_i64_typed
            (cose_checked_put_i64_typed m 0 err) 1 (-1)) 2 (-1)) 3 (-1)) 4 (-1)) 5 (-1)) 6 (-1)) =
        aI64VecLenTyped m := by repeat rw [put_i64_len]
    simp only [show ¬ (aI64VecLenTyped
        (cose_checked_put_i64_typed (cose_checked_put_i64_typed (cose_checked_put_i64_typed
          (cose_checked_put_i64_typed (cose_checked_put_i64_typed (cose_checked_put_i64_typed
            (cose_checked_put_i64_typed m 0 err) 1 (-1)) 2 (-1)) 3 (-1)) 4 (-1)) 5 (-1)) 6 (-1)) < 14)
      by rw [hlo_len]; omega, ↓reduceDIte]
    repeat (rw [put_i64_ref_ne _ _ 0 _ (by omega) (by omega)])
    exact put_i64_ref_same m 0 err (by omega) (by omega)
  · intro j hj1 hj13
    unfold cose_checked_meta_fail_typed cose_checked_meta_write_hi_typed cose_checked_meta_write_lo_typed
    simp only [show ¬ (aI64VecLenTyped m < 14) by omega, ↓reduceDIte]
    have hlo_len : aI64VecLenTyped
        (cose_checked_put_i64_typed (cose_checked_put_i64_typed (cose_checked_put_i64_typed
          (cose_checked_put_i64_typed (cose_checked_put_i64_typed (cose_checked_put_i64_typed
            (cose_checked_put_i64_typed m 0 err) 1 (-1)) 2 (-1)) 3 (-1)) 4 (-1)) 5 (-1)) 6 (-1)) =
        aI64VecLenTyped m := by repeat rw [put_i64_len]
    simp only [show ¬ (aI64VecLenTyped
        (cose_checked_put_i64_typed (cose_checked_put_i64_typed (cose_checked_put_i64_typed
          (cose_checked_put_i64_typed (cose_checked_put_i64_typed (cose_checked_put_i64_typed
            (cose_checked_put_i64_typed m 0 err) 1 (-1)) 2 (-1)) 3 (-1)) 4 (-1)) 5 (-1)) 6 (-1)) < 14)
      by rw [hlo_len]; omega, ↓reduceDIte]
    have hj_cases : j = 1 ∨ j = 2 ∨ j = 3 ∨ j = 4 ∨ j = 5 ∨ j = 6 ∨
                    j = 7 ∨ j = 8 ∨ j = 9 ∨ j = 10 ∨ j = 11 ∨ j = 12 ∨ j = 13 := by omega
    rcases hj_cases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
    · repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      exact put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)

/-- Universal `flags` bounds (`0..15`): out-of-range flags are always rejected with `-1` and
    stale metadata slots cleared. -/
theorem cose_validate_invalid_flags_rejected
    (buf : List Int) (off n flags alg_mask max_payload kind : Int) (m : List Int)
    (hm : 14 ≤ aI64VecLenTyped m) (hbad : flags < 0 ∨ flags > 15) :
    cose_checked_validate_cose_into_typed buf off n flags alg_mask max_payload kind m =
      cose_checked_meta_fail_typed m (-1) := by
  unfold cose_checked_validate_cose_into_typed
  simp only [show ¬ (aI64VecLenTyped m < 14) by omega, ↓reduceDIte]
  have hcond :
      ((((((((!cose_checked_check_span_typed (aU8VecLenTyped buf) off n) || decide (n > 16777216)) ||
        decide (flags < 0)) || decide (flags > 15)) || decide (alg_mask < 1)) ||
        decide (alg_mask > 1023)) || decide (max_payload < 0)) ||
        decide (max_payload > 16777216)) = true := by
    rcases hbad with h | h <;> simp [h]
  simp only [hcond, ↓reduceDIte]

/-- Universal `alg-mask` bounds (`1..1023`): empty or out-of-range algorithm allowlists are
    always rejected with `-1` and stale metadata slots cleared. -/
theorem cose_validate_invalid_alg_mask_rejected
    (buf : List Int) (off n flags alg_mask max_payload kind : Int) (m : List Int)
    (hm : 14 ≤ aI64VecLenTyped m) (hbad : alg_mask < 1 ∨ alg_mask > 1023) :
    cose_checked_validate_cose_into_typed buf off n flags alg_mask max_payload kind m =
      cose_checked_meta_fail_typed m (-1) := by
  unfold cose_checked_validate_cose_into_typed
  simp only [show ¬ (aI64VecLenTyped m < 14) by omega, ↓reduceDIte]
  have hcond :
      ((((((((!cose_checked_check_span_typed (aU8VecLenTyped buf) off n) || decide (n > 16777216)) ||
        decide (flags < 0)) || decide (flags > 15)) || decide (alg_mask < 1)) ||
        decide (alg_mask > 1023)) || decide (max_payload < 0)) ||
        decide (max_payload > 16777216)) = true := by
    rcases hbad with h | h <;> simp [h]
  simp only [hcond, ↓reduceDIte]

/-- Universal span & `max-payload` bounds: OOB spans, `n > 16777216`, or `max_payload ∉ [0, 16777216]`
    are always rejected with `-1` and stale metadata slots cleared. -/
theorem cose_validate_oob_span_or_max_payload_rejected
    (buf : List Int) (off n flags alg_mask max_payload kind : Int) (m : List Int)
    (hm : 14 ≤ aI64VecLenTyped m)
    (hbad : cose_checked_check_span_typed (aU8VecLenTyped buf) off n = false ∨
            n > 16777216 ∨ max_payload < 0 ∨ max_payload > 16777216) :
    cose_checked_validate_cose_into_typed buf off n flags alg_mask max_payload kind m =
      cose_checked_meta_fail_typed m (-1) := by
  unfold cose_checked_validate_cose_into_typed
  simp only [show ¬ (aI64VecLenTyped m < 14) by omega, ↓reduceDIte]
  have hcond :
      ((((((((!cose_checked_check_span_typed (aU8VecLenTyped buf) off n) || decide (n > 16777216)) ||
        decide (flags < 0)) || decide (flags > 15)) || decide (alg_mask < 1)) ||
        decide (alg_mask > 1023)) || decide (max_payload < 0)) ||
        decide (max_payload > 16777216)) = true := by
    rcases hbad with h | h | h | h
    · simp only [h, Bool.not_false, Bool.true_or]
    · simp only [decide_eq_true h, Bool.or_true, Bool.true_or]
    · simp only [decide_eq_true h, Bool.or_true, Bool.true_or]
    · simp only [decide_eq_true h, Bool.or_true]
  simp only [hcond, ↓reduceDIte]

/-- Universal empty-input rejection: valid arguments with `n = 0` always fail with `-2`
    (truncated input) and clear stale metadata slots. -/
theorem cose_validate_empty_input_rejected
    (buf : List Int) (off flags alg_mask max_payload kind : Int) (m : List Int)
    (hm : 14 ≤ aI64VecLenTyped m)
    (hoff0 : 0 ≤ off) (hoff1 : off ≤ aU8VecLenTyped buf)
    (hf0 : 0 ≤ flags) (hf1 : flags ≤ 15)
    (ha0 : 1 ≤ alg_mask) (ha1 : alg_mask ≤ 1023)
    (hp0 : 0 ≤ max_payload) (hp1 : max_payload ≤ 16777216) :
    cose_checked_validate_cose_into_typed buf off 0 flags alg_mask max_payload kind m =
      cose_checked_meta_fail_typed m (-2) := by
  unfold cose_checked_validate_cose_into_typed
  have hspan : cose_checked_check_span_typed (aU8VecLenTyped buf) off 0 = true := by
    unfold cose_checked_check_span_typed
    have hlen : 0 ≤ aU8VecLenTyped buf := Int.natCast_nonneg _
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [show ¬ (aI64VecLenTyped m < 14) by omega, hspan,
             show ¬ ((0 : Int) > 16777216) by omega,
             show ¬ (flags < 0) by omega, show ¬ (flags > 15) by omega,
             show ¬ (alg_mask < 1) by omega, show ¬ (alg_mask > 1023) by omega,
             show ¬ (max_payload < 0) by omega, show ¬ (max_payload > 16777216) by omega,
             Bool.not_true, Bool.false_or, decide_false, Bool.false_eq_true, ↓reduceDIte]

/-- Universal 61-bit fixnum safety: packed protected/unprotected results and encoder sizes
    remain strictly within signed 61-bit fixnum bounds (`0 ≤ v < 2^60`) for all bounded inputs. -/
theorem cose_pack_fix61_bounds
    (krel klen seen aidx uend_rel ukrel uklen prot_len aad_len pay_len : Int)
    (hkrel0 : -1 ≤ krel) (hkrel1 : krel ≤ 16777216)
    (hklen0 : -1 ≤ klen) (hklen1 : klen ≤ 64)
    (hseen0 : 0 ≤ seen) (hseen1 : seen ≤ 7)
    (haidx0 : 0 ≤ aidx) (haidx1 : aidx ≤ 10)
    (huend0 : 0 ≤ uend_rel) (huend1 : uend_rel ≤ 16777216)
    (hukrel0 : -1 ≤ ukrel) (hukrel1 : ukrel ≤ 16777216)
    (huklen0 : -1 ≤ uklen) (huklen1 : uklen ≤ 64)
    (hp0 : 0 ≤ prot_len) (hp1 : prot_len ≤ 16777216)
    (ha0 : 0 ≤ aad_len) (ha1 : aad_len ≤ 16777216)
    (hy0 : 0 ≤ pay_len) (hy1 : pay_len ≤ 16777216) :
    0 ≤ cose_checked_pack_prot_res_typed krel klen seen aidx ∧
    cose_checked_pack_prot_res_typed krel klen seen aidx < 1152921504606846976 ∧
    0 ≤ cose_checked_pack_unprot_res_typed uend_rel ukrel uklen ∧
    cose_checked_pack_unprot_res_typed uend_rel ukrel uklen < 1152921504606846976 ∧
    0 ≤ cose_checked_cose_encode_sig_structure_size_typed prot_len aad_len pay_len ∧
    cose_checked_cose_encode_sig_structure_size_typed prot_len aad_len pay_len < 1152921504606846976 ∧
    0 ≤ cose_checked_cose_encode_mac_structure_size_typed prot_len aad_len pay_len ∧
    cose_checked_cose_encode_mac_structure_size_typed prot_len aad_len pay_len < 1152921504606846976 := by
  have hbstr : ∀ x : Int, 0 ≤ x → x ≤ 16777216 →
      0 ≤ cose_checked_cbor_bstr_size_typed x ∧ cose_checked_cbor_bstr_size_typed x ≤ x + 5 := by
    intro x hx0 hx1
    unfold cose_checked_cbor_bstr_size_typed cose_checked_cbor_uint_head_size_typed
    simp only [show ((decide (x < 0)) || (decide (x > 16777216))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, ↓reduceDIte]
    split <;> try omega
    all_goals (split <;> try omega)
    all_goals (split <;> try omega)
    all_goals (split <;> omega)
  have hbp := hbstr prot_len hp0 hp1
  have hba := hbstr aad_len ha0 ha1
  have hby := hbstr pay_len hy0 hy1
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold cose_checked_pack_prot_res_typed; omega
  · unfold cose_checked_pack_prot_res_typed; omega
  · unfold cose_checked_pack_unprot_res_typed; omega
  · unfold cose_checked_pack_unprot_res_typed; omega
  · unfold cose_checked_cose_encode_sig_structure_size_typed; dsimp only
    split <;> (simp only [Bool.or_eq_true, decide_eq_true_eq] at *; omega)
  · unfold cose_checked_cose_encode_sig_structure_size_typed; dsimp only
    split <;> (simp only [Bool.or_eq_true, decide_eq_true_eq] at *; omega)
  · unfold cose_checked_cose_encode_mac_structure_size_typed; dsimp only
    split <;> (simp only [Bool.or_eq_true, decide_eq_true_eq] at *; omega)
  · unfold cose_checked_cose_encode_mac_structure_size_typed; dsimp only
    split <;> (simp only [Bool.or_eq_true, decide_eq_true_eq] at *; omega)

/-! ## Section 2: Universal Security Invariants (Algorithm Pinning, Sig Length, Header Anti-CVE, Encoder Atomicity) -/

/-- Universal algorithm bitmask bounds and `alg <-> idx` round-trip bijection for all supported IANA COSE algorithms. -/
theorem cose_alg_bit_bounds_and_roundtrip (alg : Int) :
    0 ≤ cose_checked_cose_alg_bit_typed alg ∧
    cose_checked_cose_alg_bit_typed alg ≤ 512 ∧
    (cose_checked_cose_alg_bit_typed alg > 0 ↔ cose_checked_alg_to_idx_typed alg < 10) ∧
    (cose_checked_cose_alg_bit_typed alg > 0 →
      cose_checked_idx_to_alg_typed (cose_checked_alg_to_idx_typed alg) = alg) := by
  unfold cose_checked_cose_alg_bit_typed cose_checked_alg_to_idx_typed cose_checked_idx_to_alg_typed
  by_cases h1 : alg = -7
  · subst h1; decide
  by_cases h2 : alg = -35
  · subst h2; decide
  by_cases h3 : alg = -36
  · subst h3; decide
  by_cases h4 : alg = -8
  · subst h4; decide
  by_cases h5 : alg = -37
  · subst h5; decide
  by_cases h6 : alg = -38
  · subst h6; decide
  by_cases h7 : alg = -39
  · subst h7; decide
  by_cases h8 : alg = 5
  · subst h8; decide
  by_cases h9 : alg = 6
  · subst h9; decide
  by_cases h10 : alg = 7
  · subst h10; decide
  simp [h1, h2, h3, h4, h5, h6, h7, h8, h9, h10]

/-- Universal cross-kind confusion impossibility: `COSE_Sign1` (kind `18`) forbids every MAC algorithm
    (HMAC256=`5`, HMAC384=`6`, HMAC512=`7`, and any `alg` with `cose-alg-bit > 64`) for every `alg_mask`. -/
theorem cose_sign1_forbids_mac_algs (alg_mask alg : Int)
    (hmac : alg = 5 ∨ alg = 6 ∨ alg = 7 ∨ cose_checked_cose_alg_bit_typed alg > 64) :
    cose_checked_alg_allowed_p_typed 18 alg_mask alg = false := by
  unfold cose_checked_alg_allowed_p_typed
  dsimp only
  have hgt : cose_checked_cose_alg_bit_typed alg > 64 := by
    rcases hmac with rfl | rfl | rfl | h
    · decide
    · decide
    · decide
    · exact h
  simp only [show ¬ (cose_checked_cose_alg_bit_typed alg ≤ 0) by omega, ↓reduceDIte]
  simp [hgt]

/-- Universal cross-kind confusion impossibility: `COSE_Mac0` (kind `17`) forbids every signature algorithm
    (ES256=`-7`, ES384=`-35`, ES512=`-36`, EdDSA=`-8`, PS256=`-37`, PS384=`-38`, PS512=`-39`,
    and any `alg` with `cose-alg-bit < 128`) for every `alg_mask`. -/
theorem cose_mac0_forbids_sig_algs (alg_mask alg : Int)
    (hsig : alg = -7 ∨ alg = -35 ∨ alg = -36 ∨ alg = -8 ∨ alg = -37 ∨ alg = -38 ∨ alg = -39 ∨
            cose_checked_cose_alg_bit_typed alg < 128) :
    cose_checked_alg_allowed_p_typed 17 alg_mask alg = false := by
  unfold cose_checked_alg_allowed_p_typed
  dsimp only
  have hlt : cose_checked_cose_alg_bit_typed alg < 128 := by
    rcases hsig with rfl | rfl | rfl | rfl | rfl | rfl | rfl | h
    · decide
    · decide
    · decide
    · decide
    · decide
    · decide
    · decide
    · exact h
  split
  · rfl
  · split
    · rfl
    · simp [hlt]

/-- Universal algorithm-policy rejection (`-9`): whenever a protected header finishes cleanly with `alg`
    present and all `crit` labels satisfied, any disallowed or cross-kind algorithm returns `-9`. -/
theorem cose_disallowed_alg_rejected_with_neg9
    (pos end_v kind alg_mask seen cmask aidx krel klen : Int)
    (hend : pos = end_v)
    (hseen : Int.fmod seen 2 ≠ 0)
    (hcrit : cose_checked_crit_subset_p_typed cmask seen = true)
    (hdis : cose_checked_alg_allowed_p_typed kind alg_mask (cose_checked_idx_to_alg_typed aidx) = false) :
    cose_checked_parse_prot_finish_typed pos end_v kind alg_mask seen cmask aidx krel klen = -9 := by
  unfold cose_checked_parse_prot_finish_typed
  simp only [hend, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
             hseen, hcrit, hdis, Bool.not_false]

/-- Universal exact signature / MAC tag byte-length enforcement (`cose-alg-sig-len-ok?`):
    ES256/EdDSA/HMAC512 = 64, ES384 = 96, ES512 = 132, PS256/384/512 in 256..512,
    HMAC256 = 32, HMAC384 = 48, and all unsupported algorithms return `false`. -/
theorem cose_alg_sig_len_exact_characterization (alg slen : Int) :
    cose_checked_cose_alg_sig_len_ok_p_typed alg slen = true ↔
      ((alg = -7 ∨ alg = -8 ∨ alg = 7) ∧ slen = 64) ∨
      (alg = -35 ∧ slen = 96) ∨
      (alg = -36 ∧ slen = 132) ∨
      ((alg = -37 ∨ alg = -38 ∨ alg = -39) ∧ 256 ≤ slen ∧ slen ≤ 512) ∨
      (alg = 5 ∧ slen = 32) ∨
      (alg = 6 ∧ slen = 48) := by
  unfold cose_checked_cose_alg_sig_len_ok_p_typed
  by_cases h1 : alg = -7
  · subst h1; simp [decide_eq_true_eq]
  by_cases h2 : alg = -35
  · subst h2; simp [decide_eq_true_eq]
  by_cases h3 : alg = -36
  · subst h3; simp [decide_eq_true_eq]
  by_cases h4 : alg = -8
  · subst h4; simp [decide_eq_true_eq]
  by_cases h5 : alg = -37
  · subst h5; simp [Bool.and_eq_true, decide_eq_true_eq]
  by_cases h6 : alg = -38
  · subst h6; simp [Bool.and_eq_true, decide_eq_true_eq]
  by_cases h7 : alg = -39
  · subst h7; simp [Bool.and_eq_true, decide_eq_true_eq]
  by_cases h8 : alg = 5
  · subst h8; simp [decide_eq_true_eq]
  by_cases h9 : alg = 6
  · subst h9; simp [decide_eq_true_eq]
  by_cases h10 : alg = 7
  · subst h10; simp [decide_eq_true_eq]
  simp [h1, h2, h3, h4, h5, h6, h7, h8, h9, h10]

/-- Universal unprotected header security (`-7` / `-11`): for any valid, strictly-ordered unprotected
    header entry, label `1` (`alg`) is always rejected with `-7`, label `2` (`crit`) is always rejected
    with `-11`, and any label `3` (`content_type`) or `4` (`kid`) already seen in the protected header
    is always rejected with `-7` (header-shadowing CVE impossibility). -/
theorem cose_unprot_alg_and_crit_forbidden
    (buf : List Int) (off pos end_v pks pke prot_seen krel klen : Int)
    (hke : 0 ≤ cose_checked_parse_hdr_key_end_typed buf pos end_v (-2) (-6))
    (hord : pks < 0 ∨
            cose_checked_bytes_lt_p_typed buf pks pke pos
              (cose_checked_parse_hdr_key_end_typed buf pos end_v (-2) (-6)) = true) :
    (cose_checked_hdr_known_label_typed buf pos = 1 →
      cose_checked_parse_unprot_step_typed buf off pos end_v pks pke prot_seen krel klen = -7) ∧
    (cose_checked_hdr_known_label_typed buf pos = 2 →
      cose_checked_parse_unprot_step_typed buf off pos end_v pks pke prot_seen krel klen = -11) ∧
    (cose_checked_hdr_known_label_typed buf pos = 3 →
      Int.fmod (Int.fdiv prot_seen 2) 2 = 1 →
      cose_checked_parse_unprot_step_typed buf off pos end_v pks pke prot_seen krel klen = -7) ∧
    (cose_checked_hdr_known_label_typed buf pos = 4 →
      Int.fmod (Int.fdiv prot_seen 4) 2 = 1 →
      cose_checked_parse_unprot_step_typed buf off pos end_v pks pke prot_seen krel klen = -7) := by
  have hord_false :
      (if _h : pks ≥ 0 then
        (!cose_checked_bytes_lt_p_typed buf pks pke pos
          (cose_checked_parse_hdr_key_end_typed buf pos end_v (-2) (-6)))
       else false) = false := by
    rcases hord with h | h
    · simp only [show ¬ (pks ≥ 0) by omega, ↓reduceDIte]
    · split
      · simp only [h, Bool.not_true]
      · rfl
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hlbl
    unfold cose_checked_parse_unprot_step_typed; dsimp only
    simp only [show ¬ (cose_checked_parse_hdr_key_end_typed buf pos end_v (-2) (-6) < 0) by omega,
               hord_false, Bool.false_eq_true, ↓reduceDIte, hlbl]
  · intro hlbl
    unfold cose_checked_parse_unprot_step_typed; dsimp only
    simp only [show ¬ (cose_checked_parse_hdr_key_end_typed buf pos end_v (-2) (-6) < 0) by omega,
               hord_false, Bool.false_eq_true, ↓reduceDIte, hlbl,
               show ¬ ((2 : Int) = 1) by omega]
  · intro hlbl hseen
    unfold cose_checked_parse_unprot_step_typed; dsimp only
    simp only [show ¬ (cose_checked_parse_hdr_key_end_typed buf pos end_v (-2) (-6) < 0) by omega,
               hord_false, Bool.false_eq_true, ↓reduceDIte, hlbl,
               show ¬ ((3 : Int) = 1) by omega, show ¬ ((3 : Int) = 2) by omega, hseen]
  · intro hlbl hseen
    unfold cose_checked_parse_unprot_step_typed; dsimp only
    simp only [show ¬ (cose_checked_parse_hdr_key_end_typed buf pos end_v (-2) (-6) < 0) by omega,
               hord_false, Bool.false_eq_true, ↓reduceDIte, hlbl,
               show ¬ ((4 : Int) = 1) by omega, show ¬ ((4 : Int) = 2) by omega,
               show ¬ ((4 : Int) = 3) by omega, hseen]

/-- Universal fail-closed `crit` impossibility (`FLAG-ALLOW-CRIT=0`): whenever `flags` does not have
    bit 8 set (`0 ≤ flags < 8` or `flag-set? flags 8 = false`), any `crit` header parameter (label `2`)
    in the protected bucket is unconditionally rejected with `-11`. -/
theorem cose_prot_crit_forbidden_without_flag
    (buf : List Int) (off pos end_v pks pke flags seen cmask aidx : Int)
    (hke : 0 ≤ cose_checked_parse_hdr_key_end_typed buf pos end_v (-5) (-5))
    (hord : pks < 0 ∨
            cose_checked_bytes_lt_p_typed buf pks pke pos
              (cose_checked_parse_hdr_key_end_typed buf pos end_v (-5) (-5)) = true)
    (hlbl : cose_checked_hdr_known_label_typed buf pos = 2)
    (hnocrit : cose_checked_flag_set_p_typed flags 8 = false) :
    cose_checked_parse_prot_step_typed buf off pos end_v pks pke flags seen cmask aidx = -11 := by
  have hord_false :
      (if _h : pks ≥ 0 then
        (!cose_checked_bytes_lt_p_typed buf pks pke pos
          (cose_checked_parse_hdr_key_end_typed buf pos end_v (-5) (-5)))
       else false) = false := by
    rcases hord with h | h
    · simp only [show ¬ (pks ≥ 0) by omega, ↓reduceDIte]
    · split
      · simp only [h, Bool.not_true]
      · rfl
  unfold cose_checked_parse_prot_step_typed; dsimp only
  simp only [show ¬ (cose_checked_parse_hdr_key_end_typed buf pos end_v (-5) (-5) < 0) by omega,
             hord_false, Bool.false_eq_true, ↓reduceDIte, hlbl,
             show ¬ ((2 : Int) = 1) by omega, hnocrit, Bool.not_false]

private theorem nested_or5_true (p : Prop) [Decidable p] (b1 b2 b3 b4 : Bool)
    (h : p ∨ b1 = false ∨ b2 = false ∨ b3 = false ∨ b4 = false) :
    (if _h : p then true else if _h : !b1 then true else if _h : !b2 then true else
     if _h : !b3 then true else !b4) = true := by
  by_cases hp : p
  · simp [hp]
  · rcases h with h | h | h | h | h
    · exact absurd h hp
    · simp [hp, h]
    · cases b1 <;> simp [hp, h]
    · cases b1 <;> cases b2 <;> simp [hp, h]
    · cases b1 <;> cases b2 <;> cases b3 <;> simp [hp, h]

/-- Universal encoder atomicity (`Sig_structure` & `MAC_structure`): on any invalid length or OOB
    source/destination span, `cose-encode-sig-structure-into` and `cose-encode-mac-structure-into`
    return `dst` completely untouched. -/
theorem cose_encode_sig_mac_error_leaves_dst_untouched
    (prot : List Int) (prot_off prot_len : Int)
    (aad : List Int) (aad_off aad_len : Int)
    (pay : List Int) (pay_off pay_len : Int)
    (dst : List Int) (dst_off : Int) :
    ((cose_checked_cose_encode_sig_structure_size_typed prot_len aad_len pay_len < 0 ∨
      cose_checked_check_span_typed (aU8VecLenTyped prot) prot_off prot_len = false ∨
      cose_checked_check_span_typed (aU8VecLenTyped aad) aad_off aad_len = false ∨
      cose_checked_check_span_typed (aU8VecLenTyped pay) pay_off pay_len = false ∨
      cose_checked_check_span_typed (aU8VecLenTyped dst) dst_off
        (cose_checked_cose_encode_sig_structure_size_typed prot_len aad_len pay_len) = false) →
      cose_checked_cose_encode_sig_structure_into_typed
        prot prot_off prot_len aad aad_off aad_len pay pay_off pay_len dst dst_off = dst) ∧
    ((cose_checked_cose_encode_mac_structure_size_typed prot_len aad_len pay_len < 0 ∨
      cose_checked_check_span_typed (aU8VecLenTyped prot) prot_off prot_len = false ∨
      cose_checked_check_span_typed (aU8VecLenTyped aad) aad_off aad_len = false ∨
      cose_checked_check_span_typed (aU8VecLenTyped pay) pay_off pay_len = false ∨
      cose_checked_check_span_typed (aU8VecLenTyped dst) dst_off
        (cose_checked_cose_encode_mac_structure_size_typed prot_len aad_len pay_len) = false) →
      cose_checked_cose_encode_mac_structure_into_typed
        prot prot_off prot_len aad aad_off aad_len pay pay_off pay_len dst dst_off = dst) := by
  constructor
  · intro herr
    unfold cose_checked_cose_encode_sig_structure_into_typed; dsimp only
    rw [nested_or5_true _ _ _ _ _ herr]; simp
  · intro herr
    unfold cose_checked_cose_encode_mac_structure_into_typed; dsimp only
    rw [nested_or5_true _ _ _ _ _ herr]; simp

/-- Universal encoder atomicity (`COSE_Sign1`): on any invalid algorithm/length/detached mismatch
    or OOB source/destination span, `cose-encode-sign1-into` returns `dst` completely untouched. -/
theorem cose_encode_sign1_error_leaves_dst_untouched
    (tagged : Bool) (alg : Int)
    (kid : List Int) (kid_off kid_len : Int)
    (detached : Bool)
    (pay : List Int) (pay_off pay_len : Int)
    (sig : List Int) (sig_off sig_len : Int)
    (dst : List Int) (dst_off : Int)
    (herr :
      cose_checked_cose_encode_sign1_size_typed tagged alg kid_len detached pay_len sig_len < 0 ∨
      cose_checked_check_span_typed (aU8VecLenTyped kid) kid_off kid_len = false ∨
      cose_checked_check_span_typed (aU8VecLenTyped pay) pay_off pay_len = false ∨
      cose_checked_check_span_typed (aU8VecLenTyped sig) sig_off sig_len = false ∨
      cose_checked_check_span_typed (aU8VecLenTyped dst) dst_off
        (cose_checked_cose_encode_sign1_size_typed tagged alg kid_len detached pay_len sig_len) = false) :
    cose_checked_cose_encode_sign1_into_typed
      tagged alg kid kid_off kid_len detached pay pay_off pay_len sig sig_off sig_len dst dst_off = dst := by
  unfold cose_checked_cose_encode_sign1_into_typed; dsimp only
  rw [nested_or5_true _ _ _ _ _ herr]; simp

/-! ## Section 3: Concrete End-to-End Extracted Witnesses (RFC 9052 / RFC 9053 / RFC 8392) -/

private def eval_copy_u8_span (out : List Int) (wp : Int) (src : List Int) (sp : Int) : Nat → List Int
  | 0 => out
  | n + 1 =>
    if (((decide (sp >= 0)) && (decide (sp < aU8VecLenTyped src))) &&
        (decide (wp >= 0))) && (decide (wp < aU8VecLenTyped out))
    then eval_copy_u8_span (cose_checked_put_u8_typed out wp (aU8VecRefTyped src sp)) (wp + 1) src (sp + 1) n
    else out

private theorem eval_copy_u8_span_eq (out : List Int) (wp : Int) (src : List Int) (sp rem : Int)
    (h : rem ≥ 0) :
    cose_checked_copy_u8_span_typed out wp src sp rem h =
      eval_copy_u8_span out wp src sp rem.toNat := by
  fun_induction cose_checked_copy_u8_span_typed out wp src sp rem h with
  | case1 out wp sp rem h hle =>
    rw [show rem.toNat = 0 by omega]; rfl
  | case2 out wp sp rem h hgt hcond ih =>
    rw [show rem.toNat = (rem - 1).toNat + 1 by omega]
    simp only [eval_copy_u8_span, hcond, ↓reduceIte, ih]
  | case3 out wp sp rem h hgt hcond =>
    rw [show rem.toNat = (rem - 1).toNat + 1 by omega]
    simp only [eval_copy_u8_span, hcond, Bool.false_eq_true, ↓reduceIte]

private def eval_utf8_loop (buf : List Int) (i end_v : Int) : Nat → Bool
  | 0 => if i >= end_v then decide (i = end_v) else false
  | n + 1 =>
    if i >= end_v then decide (i = end_v)
    else
      let st := cose_checked_utf8_step_typed buf i end_v
      if (decide (st > 0)) && (decide (st <= end_v - i))
      then eval_utf8_loop buf (i + st) end_v n
      else false

private theorem eval_utf8_loop_eq (buf : List Int) (i end_v rem : Int) (h : rem ≥ 0) :
    cose_checked_utf8_loop_typed buf i end_v rem h = eval_utf8_loop buf i end_v rem.toNat := by
  induction hn : rem.toNat generalizing i rem with
  | zero =>
    rw [cose_checked_utf8_loop_typed]
    simp only [show rem ≤ 0 by omega, ↓reduceDIte, eval_utf8_loop, dite_eq_ite]
  | succ k ih =>
    rw [cose_checked_utf8_loop_typed]
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte, eval_utf8_loop]
    split; · rfl
    · split
      · exact ih _ (rem - 1) (by omega) (by omega)
      · rfl

private def eval_printable_ascii_loop (buf : List Int) (i end_v : Int) : Nat → Bool
  | 0 => if i >= end_v then decide (i = end_v) else false
  | n + 1 =>
    if i >= end_v then decide (i = end_v)
    else
      let b := cose_checked_get_u8_typed buf i
      if (decide (b >= 32)) && (decide (b <= 126))
      then eval_printable_ascii_loop buf (i + 1) end_v n
      else false

private theorem eval_printable_ascii_loop_eq (buf : List Int) (i end_v rem : Int) (h : rem ≥ 0) :
    cose_checked_printable_ascii_loop_typed buf i end_v rem h =
      eval_printable_ascii_loop buf i end_v rem.toNat := by
  induction hn : rem.toNat generalizing i rem with
  | zero =>
    rw [cose_checked_printable_ascii_loop_typed]
    simp only [show rem ≤ 0 by omega, ↓reduceDIte, eval_printable_ascii_loop, dite_eq_ite]
  | succ k ih =>
    rw [cose_checked_printable_ascii_loop_typed]
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte, eval_printable_ascii_loop]
    split; · rfl
    · split
      · exact ih _ (rem - 1) (by omega) (by omega)
      · rfl

private def eval_bytes_cmp_loop (buf : List Int) (s1 e1 s2 e2 : Int) : Nat → Int
  | 0 => if s1 >= e1 then (if s2 < e2 then (-1) else 0) else if s2 >= e2 then 1 else 0
  | n + 1 =>
    if s1 >= e1 then (if s2 < e2 then (-1) else 0)
    else if s2 >= e2 then 1
    else
      let b1 := cose_checked_get_u8_typed buf s1
      let b2 := cose_checked_get_u8_typed buf s2
      if b1 < b2 then (-1) else if b1 > b2 then 1 else eval_bytes_cmp_loop buf (s1 + 1) e1 (s2 + 1) e2 n

private theorem eval_bytes_cmp_loop_eq (buf : List Int) (s1 e1 s2 e2 rem : Int) (h : rem ≥ 0) :
    cose_checked_bytes_cmp_loop_typed buf s1 e1 s2 e2 rem h =
      eval_bytes_cmp_loop buf s1 e1 s2 e2 rem.toNat := by
  induction hn : rem.toNat generalizing s1 s2 rem with
  | zero =>
    rw [cose_checked_bytes_cmp_loop_typed]
    simp only [show rem ≤ 0 by omega, ↓reduceDIte, eval_bytes_cmp_loop, dite_eq_ite]
  | succ k ih =>
    rw [cose_checked_bytes_cmp_loop_typed]
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte, eval_bytes_cmp_loop]
    split; · simp only [dite_eq_ite]
    · split; · rfl
      · split; · rfl
        · split; · rfl
          · exact ih _ _ (rem - 1) (by omega) (by omega)

private def eval_crit_elems_loop (buf : List Int) (pos end_v : Int) (mask : Int) : Nat → Int
  | 0 => pos * 8 + mask
  | n + 1 =>
    let st := cose_checked_crit_elem_step_typed buf pos end_v mask
    if st < 0 then (-11) else eval_crit_elems_loop buf (Int.fdiv st 8) end_v (Int.fmod st 8) n

private theorem eval_crit_elems_loop_eq (buf : List Int) (pos end_v rem mask : Int) (h : rem ≥ 0) :
    cose_checked_crit_elems_loop_typed buf pos end_v rem mask h =
      eval_crit_elems_loop buf pos end_v mask rem.toNat := by
  induction hn : rem.toNat generalizing pos rem mask with
  | zero =>
    rw [cose_checked_crit_elems_loop_typed]
    simp only [show rem ≤ 0 by omega, ↓reduceDIte, eval_crit_elems_loop]
  | succ k ih =>
    rw [cose_checked_crit_elems_loop_typed]
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte, eval_crit_elems_loop]
    split
    · rfl
    · exact ih _ (rem - 1) _ (by omega) (by omega)

private def eval_bytes_lt (buf : List Int) (s1 e1 s2 e2 : Int) : Bool :=
  decide ((let l1 := e1 - s1; let l2 := e2 - s2
           if l1 < 0 then 0 else if l2 < 0 then 0
           else eval_bytes_cmp_loop buf s1 e1 s2 e2 (if l1 < l2 then l1 else l2).toNat) = (-1))

private def eval_cbor_det_leaf_end (buf : List Int) (pos end_v : Int) : Int :=
  let npos := cose_checked_cbor_head_next_typed buf pos end_v
  if npos < 0 then (-2)
  else
    let mt := cose_checked_cbor_mt_typed buf pos
    let hi := cose_checked_cbor_arg_hi_typed buf pos
    let lo := cose_checked_cbor_arg_lo_typed buf pos
    if ((decide (mt = 0)) || (decide (mt = 1))) || (decide (mt = 7)) then npos
    else if (decide (mt = 2)) || (decide (mt = 3)) then
      if ((decide (hi > 0)) || (decide (lo < 0))) || (decide (lo > end_v - npos)) then (-2)
      else if (if mt = 3 then
                 !(if npos < 0 then false else if npos + lo < npos then false
                   else if npos + lo > aU8VecLenTyped buf then false
                   else eval_utf8_loop buf npos (npos + lo) ((npos + lo) - npos).toNat)
               else false) then (-2)
      else npos + lo
    else if mt = 4 then
      if ((decide (hi > 0)) || (decide (lo < 0))) || (decide (lo > end_v - npos)) then (-2)
      else if lo = 0 then npos else (-1)
    else if mt = 5 then
      if ((decide (hi > 0)) || (decide (lo < 0))) || (decide (lo > Int.fdiv (end_v - npos) 2)) then (-2)
      else if lo = 0 then npos else (-1)
    else if mt = 6 then (-1) else (-2)

private def eval_cbor_det_loop (buf : List Int) (base pos end_v mode d s0 p0 s1 p1 s2 p2 s3 p3 s4 p4 : Int) :
    Nat → Int
  | 0 => (-2)
  | n + 1 =>
    if mode = 1 then
      if d = 0 then pos
      else
        let kind := cose_checked_st_kind_typed s0
        let rem := cose_checked_st_rem_typed s0
        if (decide (kind = 3)) || ((!(decide (kind = 1))) && (decide (rem <= 1))) then
          eval_cbor_det_loop buf base pos end_v 1 (d - 1) s1 p1 s2 p2 s3 p3 s4 p4 0 0 n
        else if (if kind = 1 then if cose_checked_pk_ks_typed p0 >= 0 then
                  !eval_bytes_lt buf (base + cose_checked_pk_ks_typed p0)
                    (base + cose_checked_pk_ke_typed p0) (base + cose_checked_st_cks_typed s0) pos
                  else false else false) then (-2)
        else
          let ns0 := if kind = 1 then cose_checked_pack_st_typed rem (-1) 2
                     else if kind = 0 then cose_checked_pack_st_typed (rem - 1) (-1) 0
                     else cose_checked_pack_st_typed (rem - 1) (pos - base) 1
          let np0 := if kind = 1 then cose_checked_pack_pk_typed (cose_checked_st_cks_typed s0) (pos - base) else p0
          eval_cbor_det_loop buf base pos end_v 0 d ns0 np0 s1 p1 s2 p2 s3 p3 s4 p4 n
    else
      let le := eval_cbor_det_leaf_end buf pos end_v
      if le = (-2) then (-2)
      else if le >= 0 then
        if d = 0 then le
        else eval_cbor_det_loop buf base le end_v 1 d s0 p0 s1 p1 s2 p2 s3 p3 s4 p4 n
      else if d >= 5 then (-2)
      else
        let npos := cose_checked_cbor_head_next_typed buf pos end_v
        eval_cbor_det_loop buf base npos end_v 0 (d + 1)
          (cose_checked_cbor_det_push_st_typed buf base pos npos)
          (cose_checked_cbor_det_push_pk_typed buf pos) s0 p0 s1 p1 s2 p2 s3 p3 n

private theorem eval_cbor_det_leaf_end_eq (buf : List Int) (pos end_v : Int) :
    cose_checked_cbor_det_leaf_end_typed buf pos end_v = eval_cbor_det_leaf_end buf pos end_v := by
  unfold cose_checked_cbor_det_leaf_end_typed cose_checked_utf8_valid_p_typed eval_cbor_det_leaf_end
  dsimp only
  simp -zeta -zetaDelta only [eval_utf8_loop_eq, dite_eq_ite]

private theorem eval_bytes_lt_eq (buf : List Int) (s1 e1 s2 e2 : Int) :
    cose_checked_bytes_lt_p_typed buf s1 e1 s2 e2 = eval_bytes_lt buf s1 e1 s2 e2 := by
  unfold cose_checked_bytes_lt_p_typed cose_checked_bytes_cmp_typed eval_bytes_lt
  dsimp only
  congr 1
  split
  · rfl
  · split
    · rfl
    · rw [eval_bytes_cmp_loop_eq]; rfl

private theorem eval_cbor_det_loop_eq (buf : List Int)
    (base pos end_v mode d s0 p0 s1 p1 s2 p2 s3 p3 s4 p4 fuel : Int) (h : fuel ≥ 0) :
    cose_checked_cbor_det_loop_typed buf base pos end_v mode d s0 p0 s1 p1 s2 p2 s3 p3 s4 p4 fuel h =
      eval_cbor_det_loop buf base pos end_v mode d s0 p0 s1 p1 s2 p2 s3 p3 s4 p4 fuel.toNat := by
  induction hn : fuel.toNat generalizing pos mode d s0 p0 s1 p1 s2 p2 s3 p3 s4 p4 fuel with
  | zero =>
    rw [cose_checked_cbor_det_loop_typed, eval_cbor_det_loop]
    simp only [show fuel ≤ 0 by omega, ↓reduceDIte]
  | succ k ih =>
    rw [cose_checked_cbor_det_loop_typed, eval_cbor_det_loop]
    split
    · omega
    · split
      · split
        · rfl
        · dsimp only
          simp -zeta -zetaDelta only [eval_bytes_lt_eq, dite_eq_ite]
          repeat (first | rfl | exact ih _ _ _ _ _ _ _ _ _ _ _ _ _ (fuel - 1) (by omega) (by omega) | split)
      · dsimp only
        rw [eval_cbor_det_leaf_end_eq]
        repeat (first | rfl | exact ih _ _ _ _ _ _ _ _ _ _ _ _ _ (fuel - 1) (by omega) (by omega) | split)

private def eval_cbor_skip_det_item (buf : List Int) (pos end_v : Int) : Int :=
  if pos < 0 then (-2)
  else if pos >= end_v then (-2)
  else if end_v > aU8VecLenTyped buf then (-2)
  else if end_v - pos > 16777216 then (-2)
  else eval_cbor_det_loop buf pos pos end_v 0 0 0 0 0 0 0 0 0 0 0 0 (((end_v - pos) * 3) + 2).toNat

private theorem eval_cbor_skip_det_item_eq (buf : List Int) (pos end_v : Int) :
    cose_checked_cbor_skip_det_item_typed buf pos end_v = eval_cbor_skip_det_item buf pos end_v := by
  unfold cose_checked_cbor_skip_det_item_typed eval_cbor_skip_det_item
  simp -zeta -zetaDelta only [eval_cbor_det_loop_eq, dite_eq_ite]

private def eval_parse_hdr_key_end (buf : List Int) (pos end_v trunc_err bad_err : Int) : Int :=
  let npos := cose_checked_cbor_head_next_typed buf pos end_v
  if npos < 0 then trunc_err
  else
    let mt := cose_checked_cbor_mt_typed buf pos
    let hi := cose_checked_cbor_arg_hi_typed buf pos
    let lo := cose_checked_cbor_arg_lo_typed buf pos
    if (decide (mt = 0)) || (decide (mt = 1)) then npos
    else if mt = 3 then
      if ((decide (hi > 0)) || (decide (lo < 0))) || (decide (lo > end_v - npos)) then trunc_err
      else if !(if npos < 0 then false else if npos + lo < npos then false
                else if npos + lo > aU8VecLenTyped buf then false
                else eval_utf8_loop buf npos (npos + lo) ((npos + lo) - npos).toNat) then trunc_err
      else npos + lo
    else bad_err

private theorem eval_parse_hdr_key_end_eq (buf : List Int) (pos end_v trunc_err bad_err : Int) :
    cose_checked_parse_hdr_key_end_typed buf pos end_v trunc_err bad_err =
      eval_parse_hdr_key_end buf pos end_v trunc_err bad_err := by
  unfold cose_checked_parse_hdr_key_end_typed eval_parse_hdr_key_end cose_checked_utf8_valid_p_typed
  dsimp only
  simp -zeta -zetaDelta only [eval_utf8_loop_eq, dite_eq_ite]

private def eval_validate_crit_val (buf : List Int) (pos end_v : Int) : Int :=
  let npos := cose_checked_cbor_head_next_typed buf pos end_v
  if npos < 0 then (-11)
  else
    let mt := cose_checked_cbor_mt_typed buf pos
    let hi := cose_checked_cbor_arg_hi_typed buf pos
    let lo := cose_checked_cbor_arg_lo_typed buf pos
    if !(decide (mt = 4)) then (-11) else if hi > 0 then (-11)
    else if lo < 1 then (-11) else if lo > 3 then (-11)
    else if lo > end_v - npos then (-11)
    else eval_crit_elems_loop buf npos end_v 0 lo.toNat

private theorem eval_validate_crit_val_eq (buf : List Int) (pos end_v : Int) :
    cose_checked_validate_crit_val_typed buf pos end_v = eval_validate_crit_val buf pos end_v := by
  unfold cose_checked_validate_crit_val_typed eval_validate_crit_val
  dsimp only
  repeat (first | rfl | (split <;> simp_all only [eval_crit_elems_loop_eq]))

private def eval_validate_ctype_val (buf : List Int) (pos end_v cbor_err : Int) : Int :=
  let npos := cose_checked_cbor_head_next_typed buf pos end_v
  if npos < 0 then cbor_err
  else
    let mt := cose_checked_cbor_mt_typed buf pos
    let hi := cose_checked_cbor_arg_hi_typed buf pos
    let lo := cose_checked_cbor_arg_lo_typed buf pos
    if mt = 0 then npos
    else if mt = 3 then
      if hi > 0 then cbor_err else if lo < 0 then cbor_err else if lo > end_v - npos then cbor_err
      else if lo = 0 then (-13)
      else if !(eval_printable_ascii_loop buf npos (npos + lo) lo.toNat) then (-13)
      else npos + lo
    else (-13)

private theorem eval_validate_ctype_val_eq (buf : List Int) (pos end_v cbor_err : Int) :
    cose_checked_validate_ctype_val_typed buf pos end_v cbor_err =
      eval_validate_ctype_val buf pos end_v cbor_err := by
  unfold cose_checked_validate_ctype_val_typed eval_validate_ctype_val
  dsimp only
  repeat (first | rfl | (split <;> simp_all only [eval_printable_ascii_loop_eq]))

private def eval_parse_prot_step (buf : List Int) (off pos end_v pks pke flags seen cmask aidx : Int) : Int :=
  let ke := eval_parse_hdr_key_end buf pos end_v (-5) (-5)
  if ke < 0 then (-5)
  else if (if pks >= 0 then !eval_bytes_lt buf pks pke pos ke else false) then (-5)
  else
    let lbl := cose_checked_hdr_known_label_typed buf pos
    if lbl = 1 then
      let vn := cose_checked_cbor_head_next_typed buf ke end_v
      if vn < 0 then (-5)
      else
        let vmt := cose_checked_cbor_mt_typed buf ke
        if (!(decide (vmt = 0))) && (!(decide (vmt = 1))) then (-8)
        else cose_checked_pack_pstep_typed (vn - off) 0 cmask (seen + 1)
               (cose_checked_alg_to_idx_typed (cose_checked_decode_alg_int_typed buf ke))
    else if lbl = 2 then
      if !(cose_checked_flag_set_p_typed flags 8) then (-11)
      else
        let cr := eval_validate_crit_val buf ke end_v
        if cr < 0 then (-11)
        else cose_checked_pack_pstep_typed (Int.fdiv cr 8 - off) 0 (Int.fmod cr 8) seen aidx
    else if lbl = 3 then
      let vn := eval_validate_ctype_val buf ke end_v (-5)
      if vn < 0 then vn else cose_checked_pack_pstep_typed (vn - off) 0 cmask (seen + 2) aidx
    else if lbl = 4 then
      let vp := cose_checked_validate_kid_val_typed buf ke end_v (-5)
      if vp < 0 then vp
      else
        let kl := cose_checked_cbor_arg_lo_typed buf ke
        cose_checked_pack_pstep_typed (vp + kl - off) kl cmask (seen + 4) aidx
    else
      let vn := eval_cbor_skip_det_item buf ke end_v
      if vn < 0 then (-5) else cose_checked_pack_pstep_typed (vn - off) 0 cmask seen aidx

private theorem eval_parse_prot_step_eq (buf : List Int) (off pos end_v pks pke flags seen cmask aidx : Int) :
    cose_checked_parse_prot_step_typed buf off pos end_v pks pke flags seen cmask aidx =
      eval_parse_prot_step buf off pos end_v pks pke flags seen cmask aidx := by
  unfold cose_checked_parse_prot_step_typed eval_parse_prot_step
  simp only [eval_parse_hdr_key_end_eq, eval_bytes_lt_eq,
    eval_validate_crit_val_eq, eval_validate_ctype_val_eq, eval_cbor_skip_det_item_eq, dite_eq_ite]
  repeat (first | rfl | split)

private def eval_parse_prot_loop (buf : List Int)
    (off pos end_v pks pke flags kind alg_mask seen cmask aidx krel klen : Int) : Nat → Int
  | 0 => cose_checked_parse_prot_finish_typed pos end_v kind alg_mask seen cmask aidx krel klen
  | n + 1 =>
    let st := eval_parse_prot_step buf off pos end_v pks pke flags seen cmask aidx
    if st < 0 then st
    else
      let naidx := Int.fmod st 16
      let q1 := Int.fdiv st 16
      let nseen := Int.fmod q1 8
      let q2 := Int.fdiv q1 8
      let ncmask := Int.fmod q2 8
      let q3 := Int.fdiv q2 8
      let kstep := Int.fmod q3 65
      let nrel := Int.fdiv q3 65
      let nkrel := if kstep > 0 then nrel - kstep else krel
      let nklen := if kstep > 0 then kstep else klen
      let ke := eval_parse_hdr_key_end buf pos end_v (-5) (-5)
      eval_parse_prot_loop buf off (off + nrel) end_v pos ke flags kind alg_mask nseen ncmask naidx nkrel nklen n

private theorem eval_parse_prot_loop_eq (buf : List Int)
    (off pos end_v rem pks pke flags kind alg_mask seen cmask aidx krel klen : Int) (h : rem ≥ 0) :
    cose_checked_parse_prot_loop_typed buf off pos end_v rem pks pke flags kind alg_mask seen cmask aidx krel klen h =
      eval_parse_prot_loop buf off pos end_v pks pke flags kind alg_mask seen cmask aidx krel klen rem.toNat := by
  induction hn : rem.toNat generalizing pos rem pks pke seen cmask aidx krel klen with
  | zero =>
    rw [cose_checked_parse_prot_loop_typed]
    simp only [show rem ≤ 0 by omega, ↓reduceDIte, eval_parse_prot_loop]
  | succ k ih =>
    rw [cose_checked_parse_prot_loop_typed]
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte, eval_parse_prot_loop]
    rw [eval_parse_prot_step_eq]
    split
    · rfl
    · rw [eval_parse_hdr_key_end_eq]
      simp only [dite_eq_ite]
      exact ih _ (rem - 1) _ _ _ _ _ _ _ (by omega) (by omega)

private def eval_headers_disjoint_loop (buf : List Int) (pp pend prem up uend urem : Int) : Nat → Bool
  | 0 => if (decide (prem <= 0)) || (decide (urem <= 0)) then true else false
  | n + 1 =>
    if (decide (prem <= 0)) || (decide (urem <= 0)) then true
    else
      let pke := eval_parse_hdr_key_end buf pp pend (-5) (-5)
      let uke := eval_parse_hdr_key_end buf up uend (-6) (-6)
      if (decide (pke < 0)) || (decide (uke < 0)) then false
      else
        let cmp :=
          let l1 := pke - pp; let l2 := uke - up
          if l1 < 0 then 0 else if l2 < 0 then 0
          else eval_bytes_cmp_loop buf pp pke up uke (if l1 < l2 then l1 else l2).toNat
        if cmp = 0 then false
        else if cmp < 0 then
          let pn := eval_cbor_skip_det_item buf pke pend
          if pn < 0 then false else eval_headers_disjoint_loop buf pn pend (prem - 1) up uend urem n
        else
          let un := eval_cbor_skip_det_item buf uke uend
          if un < 0 then false else eval_headers_disjoint_loop buf pp pend prem un uend (urem - 1) n

private theorem eval_headers_disjoint_loop_eq (buf : List Int) (pp pend prem up uend urem fuel : Int) (h : fuel ≥ 0) :
    cose_checked_headers_disjoint_loop_typed buf pp pend prem up uend urem fuel h =
      eval_headers_disjoint_loop buf pp pend prem up uend urem fuel.toNat := by
  induction hn : fuel.toNat generalizing pp prem up urem fuel with
  | zero =>
    rw [cose_checked_headers_disjoint_loop_typed]
    simp only [show fuel ≤ 0 by omega, ↓reduceDIte, eval_headers_disjoint_loop, dite_eq_ite]
  | succ k ih =>
    rw [cose_checked_headers_disjoint_loop_typed]
    simp only [show ¬ (fuel ≤ 0) by omega, ↓reduceDIte, eval_headers_disjoint_loop]
    split
    · rfl
    · rw [eval_parse_hdr_key_end_eq, eval_parse_hdr_key_end_eq]
      split
      · rfl
      · have hcmp : cose_checked_bytes_cmp_typed buf pp (eval_parse_hdr_key_end buf pp pend (-5) (-5))
              up (eval_parse_hdr_key_end buf up uend (-6) (-6)) =
            (let l1 := eval_parse_hdr_key_end buf pp pend (-5) (-5) - pp
             let l2 := eval_parse_hdr_key_end buf up uend (-6) (-6) - up
             if l1 < 0 then 0 else if l2 < 0 then 0
             else eval_bytes_cmp_loop buf pp (eval_parse_hdr_key_end buf pp pend (-5) (-5))
                    up (eval_parse_hdr_key_end buf up uend (-6) (-6)) (if l1 < l2 then l1 else l2).toNat) := by
          unfold cose_checked_bytes_cmp_typed; dsimp only
          split; · rfl
          · split; · rfl
            · rw [eval_bytes_cmp_loop_eq]; rfl
        rw [hcmp]
        split
        · rfl
        · split
          · rw [eval_cbor_skip_det_item_eq]
            split; · rfl
            · exact ih _ _ _ _ (fuel - 1) (by omega) (by omega)
          · rw [eval_cbor_skip_det_item_eq]
            split; · rfl
            · exact ih _ _ _ _ (fuel - 1) (by omega) (by omega)

private def eval_parse_unprot_step (buf : List Int) (off pos end_v pks pke prot_seen krel klen : Int) : Int :=
  let ke := eval_parse_hdr_key_end buf pos end_v (-2) (-6)
  if ke < 0 then ke
  else if (if pks >= 0 then !eval_bytes_lt buf pks pke pos ke else false) then (-6)
  else
    let lbl := cose_checked_hdr_known_label_typed buf pos
    if lbl = 1 then (-7)
    else if lbl = 2 then (-11)
    else if lbl = 3 then
      if Int.fmod (Int.fdiv prot_seen 2) 2 = 1 then (-7)
      else
        let vn := eval_validate_ctype_val buf ke end_v (-2)
        if vn < 0 then vn else cose_checked_pack_unprot_res_typed (vn - off) krel klen
    else if lbl = 4 then
      if Int.fmod (Int.fdiv prot_seen 4) 2 = 1 then (-7)
      else
        let vp := cose_checked_validate_kid_val_typed buf ke end_v (-2)
        if vp < 0 then vp
        else
          let kl := cose_checked_cbor_arg_lo_typed buf ke
          cose_checked_pack_unprot_res_typed (vp + kl - off) (vp - off) kl
    else if ke >= end_v then (-2)
    else
      let vn := eval_cbor_skip_det_item buf ke end_v
      if vn < 0 then (-6) else cose_checked_pack_unprot_res_typed (vn - off) krel klen

private theorem eval_parse_unprot_step_eq (buf : List Int) (off pos end_v pks pke prot_seen krel klen : Int) :
    cose_checked_parse_unprot_step_typed buf off pos end_v pks pke prot_seen krel klen =
      eval_parse_unprot_step buf off pos end_v pks pke prot_seen krel klen := by
  unfold cose_checked_parse_unprot_step_typed eval_parse_unprot_step
  simp -zeta -zetaDelta only [eval_parse_hdr_key_end_eq, eval_bytes_lt_eq,
    eval_validate_ctype_val_eq, eval_cbor_skip_det_item_eq, dite_eq_ite]

private def eval_parse_unprot_loop (buf : List Int) (off pos end_v pks pke prot_seen krel klen : Int) : Nat → Int
  | 0 => cose_checked_pack_unprot_res_typed (pos - off) krel klen
  | n + 1 =>
    let st := eval_parse_unprot_step buf off pos end_v pks pke prot_seen krel klen
    if st < 0 then st
    else
      let ke := eval_parse_hdr_key_end buf pos end_v (-2) (-6)
      eval_parse_unprot_loop buf off (off + cose_checked_unprot_res_end_rel_typed st) end_v
        pos ke prot_seen (cose_checked_unprot_res_kid_rel_typed st) (cose_checked_unprot_res_kid_len_typed st) n

private theorem eval_parse_unprot_loop_eq (buf : List Int)
    (off pos end_v rem pks pke prot_seen krel klen : Int) (h : rem ≥ 0) :
    cose_checked_parse_unprot_loop_typed buf off pos end_v rem pks pke prot_seen krel klen h =
      eval_parse_unprot_loop buf off pos end_v pks pke prot_seen krel klen rem.toNat := by
  induction hn : rem.toNat generalizing pos rem pks pke krel klen with
  | zero =>
    rw [cose_checked_parse_unprot_loop_typed]
    simp only [show rem ≤ 0 by omega, ↓reduceDIte, eval_parse_unprot_loop]
  | succ k ih =>
    rw [cose_checked_parse_unprot_loop_typed]
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte, eval_parse_unprot_loop]
    rw [eval_parse_unprot_step_eq]
    split
    · rfl
    · rw [eval_parse_hdr_key_end_eq]
      exact ih _ (rem - 1) _ _ _ _ (by omega) (by omega)

private def eval_cwt_map_loop (buf : List Int) (pos end_v pks pke : Int) : Nat → Int
  | 0 => if pos = end_v then 0 else (-10)
  | n + 1 =>
    let ke := cose_checked_cbor_head_next_typed buf pos end_v
    if ke < 0 then (-10)
    else
      let kmt := cose_checked_cbor_mt_typed buf pos
      if (!(decide (kmt = 0))) && (!(decide (kmt = 1))) then (-10)
      else if (if pks >= 0 then !eval_bytes_lt buf pks pke pos ke else false) then (-10)
      else
        let ve := eval_cbor_skip_det_item buf ke end_v
        if ve < 0 then (-10) else eval_cwt_map_loop buf ve end_v pos ke n

private theorem eval_cwt_map_loop_eq (buf : List Int) (pos end_v rem pks pke : Int) (h : rem ≥ 0) :
    cose_checked_cwt_map_loop_typed buf pos end_v rem pks pke h =
      eval_cwt_map_loop buf pos end_v pks pke rem.toNat := by
  induction hn : rem.toNat generalizing pos rem pks pke with
  | zero =>
    rw [cose_checked_cwt_map_loop_typed]
    simp only [show rem ≤ 0 by omega, ↓reduceDIte, eval_cwt_map_loop, dite_eq_ite]
  | succ k ih =>
    rw [cose_checked_cwt_map_loop_typed, eval_cwt_map_loop]
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
    simp only [eval_bytes_lt_eq, eval_cbor_skip_det_item_eq, dite_eq_ite]
    repeat (first | rfl | exact ih _ (rem - 1) _ _ (by omega) (by omega) | split)

private def eval_validate_prot_bucket (buf : List Int) (off prot_off prot_len flags kind alg_mask : Int) : Int :=
  if prot_len <= 0 then (-5)
  else
    let prot_end := prot_off + prot_len
    let mpos := cose_checked_cbor_head_next_typed buf prot_off prot_end
    if mpos < 0 then (-5)
    else
      let mt := cose_checked_cbor_mt_typed buf prot_off
      let hi := cose_checked_cbor_arg_hi_typed buf prot_off
      let lo := cose_checked_cbor_arg_lo_typed buf prot_off
      if !(decide (mt = 5)) then (-5) else if hi > 0 then (-5)
      else if lo <= 0 then (-5) else if lo > Int.fdiv (prot_end - mpos) 2 then (-5)
      else eval_parse_prot_loop buf off mpos prot_end (-1) (-1) flags kind alg_mask 0 0 10 (-1) (-1) lo.toNat

private theorem eval_validate_prot_bucket_eq (buf : List Int) (off prot_off prot_len flags kind alg_mask : Int) :
    cose_checked_validate_prot_bucket_typed buf off prot_off prot_len flags kind alg_mask =
      eval_validate_prot_bucket buf off prot_off prot_len flags kind alg_mask := by
  unfold cose_checked_validate_prot_bucket_typed eval_validate_prot_bucket
  dsimp only
  repeat (first | rfl | (split <;> simp_all only [eval_parse_prot_loop_eq]))

private def eval_validate_unprot_bucket (buf : List Int)
    (off upos end_v prot_body prot_end prot_cnt prot_seen : Int) : Int :=
  let ubody := cose_checked_cbor_head_next_typed buf upos end_v
  if ubody < 0 then (-2)
  else
    let mt := cose_checked_cbor_mt_typed buf upos
    let hi := cose_checked_cbor_arg_hi_typed buf upos
    let lo := cose_checked_cbor_arg_lo_typed buf upos
    if !(decide (mt = 5)) then (-6) else if hi > 0 then (-2)
    else if lo < 0 then (-2) else if lo > Int.fdiv (end_v - ubody) 2 then (-2)
    else
      let ur := eval_parse_unprot_loop buf off ubody end_v (-1) (-1) prot_seen (-1) (-1) lo.toNat
      if ur < 0 then ur
      else
        let uend := off + cose_checked_unprot_res_end_rel_typed ur
        if (if lo > 0 then if prot_cnt >= 0 then
              !(eval_headers_disjoint_loop buf prot_body prot_end prot_cnt ubody uend lo ((prot_cnt + lo) + 1).toNat)
            else false else false) then (-7) else ur

private theorem eval_validate_unprot_bucket_eq (buf : List Int)
    (off upos end_v prot_body prot_end prot_cnt prot_seen : Int) :
    cose_checked_validate_unprot_bucket_typed buf off upos end_v prot_body prot_end prot_cnt prot_seen =
      eval_validate_unprot_bucket buf off upos end_v prot_body prot_end prot_cnt prot_seen := by
  unfold cose_checked_validate_unprot_bucket_typed eval_validate_unprot_bucket
  dsimp only
  repeat (first | rfl | (split <;> simp_all only [eval_parse_unprot_loop_eq, eval_headers_disjoint_loop_eq]))

private def eval_validate_cwt_payload (buf : List Int) (pay_off pay_len : Int) : Int :=
  if pay_len <= 0 then (-10)
  else
    let pay_end := pay_off + pay_len
    let mpos := cose_checked_cbor_head_next_typed buf pay_off pay_end
    if mpos < 0 then (-10)
    else
      let mt := cose_checked_cbor_mt_typed buf pay_off
      let hi := cose_checked_cbor_arg_hi_typed buf pay_off
      let lo := cose_checked_cbor_arg_lo_typed buf pay_off
      if !(decide (mt = 5)) then (-10) else if hi > 0 then (-10)
      else if lo < 0 then (-10) else if lo > Int.fdiv (pay_end - mpos) 2 then (-10)
      else eval_cwt_map_loop buf mpos pay_end (-1) (-1) lo.toNat

private theorem eval_validate_cwt_payload_eq (buf : List Int) (pay_off pay_len : Int) :
    cose_checked_validate_cwt_payload_typed buf pay_off pay_len =
      eval_validate_cwt_payload buf pay_off pay_len := by
  unfold cose_checked_validate_cwt_payload_typed eval_validate_cwt_payload
  dsimp only
  repeat (first | rfl | (split <;> simp_all only [eval_cwt_map_loop_eq]))

private def eval_write_cbor_bstr (out : List Int) (wp : Int) (src : List Int) (sp slen : Int) : List Int :=
  if slen < 0 then out
  else
    let hs := cose_checked_cbor_uint_head_size_typed slen
    let o0 := cose_checked_write_cbor_head_typed out wp 2 slen
    eval_copy_u8_span o0 (wp + hs) src sp slen.toNat

private theorem eval_write_cbor_bstr_eq (out : List Int) (wp : Int) (src : List Int) (sp slen : Int) :
    cose_checked_write_cbor_bstr_typed out wp src sp slen =
      eval_write_cbor_bstr out wp src sp slen := by
  unfold cose_checked_write_cbor_bstr_typed eval_write_cbor_bstr
  split <;> simp_all only [eval_copy_u8_span_eq]

private def sig64 : List Int := List.replicate 64 171
private def sig63 : List Int := List.replicate 63 171
private def mac32 : List Int := List.replicate 32 205
private def mac31 : List Int := List.replicate 31 205

set_option maxRecDepth 4096 in
/-- Concrete end-to-end witness: valid tagged ES256 (`-7`) `COSE_Sign1` with unprotected `kid`
    passes `cose-validate-sign1-into` with exact metadata slots (`rc = 80`, `kind = 18`, `tagged = 1`,
    `alg = -7`, `sig_len = 64`, `kid_len = 2`) and `cose-sign1-valid? = true`. -/
theorem witness_valid_es256_sign1 :
    let msg : List Int :=
      [210, 132, 67, 161, 1, 38, 161, 4, 66, 1, 2, 66, 104, 105, 88, 64] ++ sig64
    let m := cose_checked_cose_validate_sign1_into_typed msg 0 80 1 1 1024 cose_checked_cose_meta_new_typed
    cose_checked_cose_meta_rc_typed m = 80 ∧
    aI64VecRefTyped m 1 = 18 ∧
    aI64VecRefTyped m 2 = 1 ∧
    aI64VecRefTyped m 3 = -7 ∧
    aI64VecRefTyped m 11 = 64 ∧
    aI64VecRefTyped m 13 = 2 ∧
    cose_checked_cose_sign1_valid_p_typed msg 0 80 1 1 1024 = true := by
  dsimp only
  simp -zeta -zetaDelta only [cose_checked_cose_sign1_valid_p_typed, cose_checked_cose_validate_sign1_typed,
    cose_checked_cose_validate_sign1_into_typed, cose_checked_validate_cose_into_typed,
    cose_checked_validate_cose_body_typed, cose_checked_finish_pay_and_sig_typed,
    eval_validate_prot_bucket_eq, eval_validate_unprot_bucket_eq, eval_validate_cwt_payload_eq, dite_eq_ite]
  decide

set_option maxRecDepth 4096 in
/-- Concrete end-to-end witness: valid untagged EdDSA (`-8`) `COSE_Sign1` passes
    `cose-validate-sign1-into` with `rc = 75`, `kind = 18`, `tagged = 0`, `alg = -8`, `sig_len = 64`. -/
theorem witness_valid_eddsa_sign1 :
    let msg : List Int :=
      [132, 67, 161, 1, 39, 160, 66, 104, 105, 88, 64] ++ sig64
    let m := cose_checked_cose_validate_sign1_into_typed msg 0 75 0 8 1024 cose_checked_cose_meta_new_typed
    cose_checked_cose_meta_rc_typed m = 75 ∧
    aI64VecRefTyped m 1 = 18 ∧
    aI64VecRefTyped m 2 = 0 ∧
    aI64VecRefTyped m 3 = -8 ∧
    aI64VecRefTyped m 11 = 64 := by
  dsimp only
  simp -zeta -zetaDelta only [cose_checked_cose_validate_sign1_into_typed, cose_checked_validate_cose_into_typed,
    cose_checked_validate_cose_body_typed, cose_checked_finish_pay_and_sig_typed,
    eval_validate_prot_bucket_eq, eval_validate_unprot_bucket_eq, eval_validate_cwt_payload_eq, dite_eq_ite]
  decide

set_option maxRecDepth 4096 in
/-- Concrete end-to-end witness: valid tagged HMAC256 (`5`) `COSE_Mac0` passes
    `cose-validate-mac0-into` with `rc = 44`, `kind = 17`, `tagged = 1`, `alg = 5`, `sig_len = 32`,
    and `cose-mac0-valid? = true`. -/
theorem witness_valid_hmac256_mac0 :
    let msg : List Int :=
      [209, 132, 67, 161, 1, 5, 160, 66, 104, 105, 88, 32] ++ mac32
    let m := cose_checked_cose_validate_mac0_into_typed msg 0 44 1 128 1024 cose_checked_cose_meta_new_typed
    cose_checked_cose_meta_rc_typed m = 44 ∧
    aI64VecRefTyped m 1 = 17 ∧
    aI64VecRefTyped m 2 = 1 ∧
    aI64VecRefTyped m 3 = 5 ∧
    aI64VecRefTyped m 11 = 32 ∧
    cose_checked_cose_mac0_valid_p_typed msg 0 44 1 128 1024 = true := by
  dsimp only
  simp -zeta -zetaDelta only [cose_checked_cose_mac0_valid_p_typed, cose_checked_cose_validate_mac0_typed,
    cose_checked_cose_validate_mac0_into_typed, cose_checked_validate_cose_into_typed,
    cose_checked_validate_cose_body_typed, cose_checked_finish_pay_and_sig_typed,
    eval_validate_prot_bucket_eq, eval_validate_unprot_bucket_eq, eval_validate_cwt_payload_eq, dite_eq_ite]
  decide

set_option maxRecDepth 4096 in
/-- Concrete end-to-end witness: CWT claims map validation (`FLAG-VALIDATE-CWT = 4`) accepts a valid
    deterministic CBOR CWT claims map `{1: "a", 4: 10}` and rejects a non-map payload with `-10`. -/
theorem witness_valid_cwt_claims_map :
    let cwt_ok : List Int :=
      [210, 132, 67, 161, 1, 38, 160, 70, 162, 1, 97, 97, 4, 10, 88, 64] ++ sig64
    let cwt_bad : List Int :=
      [210, 132, 67, 161, 1, 38, 160, 66, 104, 105, 88, 64] ++ sig64
    cose_checked_cose_validate_sign1_typed cwt_ok 0 80 4 1 1024 = 80 ∧
    cose_checked_cose_validate_sign1_typed cwt_bad 0 76 4 1 1024 = -10 := by
  dsimp only
  simp -zeta -zetaDelta only [cose_checked_cose_validate_sign1_typed,
    cose_checked_cose_validate_sign1_into_typed, cose_checked_validate_cose_into_typed,
    cose_checked_validate_cose_body_typed, cose_checked_finish_pay_and_sig_typed,
    eval_validate_prot_bucket_eq, eval_validate_unprot_bucket_eq, eval_validate_cwt_payload_eq, dite_eq_ite]
  decide

set_option maxRecDepth 4096 in
/-- Concrete end-to-end anti-CVE witness: header-shadowing (`kid` in both protected and unprotected)
    is rejected with `-7`; unprotected `alg` is rejected with `-7` (when protected has `alg`) or
    `-8` (when protected omits `alg`). -/
theorem witness_cve_header_shadowing_and_unprot_alg :
    let shadow_kid : List Int :=
      [210, 132, 70, 162, 1, 38, 4, 65, 1, 161, 4, 65, 2, 66, 104, 105, 88, 64] ++ sig64
    let unprot_alg_with_prot : List Int :=
      [210, 132, 67, 161, 1, 38, 161, 1, 38, 66, 104, 105, 88, 64] ++ sig64
    let unprot_alg_missing_prot : List Int :=
      [210, 132, 68, 161, 4, 65, 1, 161, 1, 38, 66, 104, 105, 88, 64] ++ sig64
    cose_checked_cose_validate_sign1_typed shadow_kid 0 82 0 1 1024 = -7 ∧
    cose_checked_cose_validate_sign1_typed unprot_alg_with_prot 0 78 0 1 1024 = -7 ∧
    cose_checked_cose_validate_sign1_typed unprot_alg_missing_prot 0 79 0 1 1024 = -8 := by
  dsimp only
  simp -zeta -zetaDelta only [cose_checked_cose_validate_sign1_typed,
    cose_checked_cose_validate_sign1_into_typed, cose_checked_validate_cose_into_typed,
    cose_checked_validate_cose_body_typed, cose_checked_finish_pay_and_sig_typed,
    eval_validate_prot_bucket_eq, eval_validate_unprot_bucket_eq, eval_validate_cwt_payload_eq, dite_eq_ite]
  decide

set_option maxRecDepth 4096 in
/-- Concrete end-to-end anti-CVE witness: cross-kind algorithm confusion (HMAC256 in `COSE_Sign1`,
    ES256 in `COSE_Mac0`) is rejected with `-9` even with full `alg_mask = 1023`, and truncated
    signatures / MAC tags (63 B for ES256, 31 B for HMAC256) are rejected with `-12`. -/
theorem witness_cve_alg_confusion_and_bad_sig_len :
    let hmac_in_sign1 : List Int :=
      [210, 132, 67, 161, 1, 5, 160, 66, 104, 105, 88, 32] ++ mac32
    let es256_in_mac0 : List Int :=
      [209, 132, 67, 161, 1, 38, 160, 66, 104, 105, 88, 64] ++ sig64
    let bad_es256_sig : List Int :=
      [210, 132, 67, 161, 1, 38, 160, 66, 104, 105, 88, 63] ++ sig63
    let bad_hmac_tag : List Int :=
      [209, 132, 67, 161, 1, 5, 160, 66, 104, 105, 88, 31] ++ mac31
    cose_checked_cose_validate_sign1_typed hmac_in_sign1 0 44 0 1023 1024 = -9 ∧
    cose_checked_cose_validate_mac0_typed es256_in_mac0 0 76 0 1023 1024 = -9 ∧
    cose_checked_cose_validate_sign1_typed bad_es256_sig 0 75 0 1 1024 = -12 ∧
    cose_checked_cose_validate_mac0_typed bad_hmac_tag 0 43 0 128 1024 = -12 := by
  dsimp only
  simp -zeta -zetaDelta only [cose_checked_cose_validate_sign1_typed, cose_checked_cose_validate_mac0_typed,
    cose_checked_cose_validate_sign1_into_typed, cose_checked_cose_validate_mac0_into_typed,
    cose_checked_validate_cose_into_typed, cose_checked_validate_cose_body_typed,
    cose_checked_finish_pay_and_sig_typed,
    eval_validate_prot_bucket_eq, eval_validate_unprot_bucket_eq, eval_validate_cwt_payload_eq, dite_eq_ite]
  decide

set_option maxRecDepth 4096 in
/-- Concrete end-to-end anti-CVE witness: protected `crit` (`{1: -7, 2: [1]}`) is rejected with `-11`
    when `FLAG-ALLOW-CRIT=0` (`flags = 0`) and accepted when `flags = 8`; detached `null` payload
    is rejected with `-10` when `FLAG-ALLOW-DETACHED=0` (`flags = 0`) and accepted when `flags = 2`. -/
theorem witness_cve_forbidden_crit_and_detached_payload :
    let with_crit : List Int :=
      [210, 132, 70, 162, 1, 38, 2, 129, 1, 160, 66, 104, 105, 88, 64] ++ sig64
    let detached_msg : List Int :=
      [210, 132, 67, 161, 1, 38, 160, 246, 88, 64] ++ sig64
    cose_checked_cose_validate_sign1_typed with_crit 0 79 0 1 1024 = -11 ∧
    cose_checked_cose_validate_sign1_typed with_crit 0 79 8 1 1024 = 79 ∧
    cose_checked_cose_validate_sign1_typed detached_msg 0 74 0 1 1024 = -10 ∧
    cose_checked_cose_validate_sign1_typed detached_msg 0 74 2 1 1024 = 74 := by
  dsimp only
  simp -zeta -zetaDelta only [cose_checked_cose_validate_sign1_typed,
    cose_checked_cose_validate_sign1_into_typed, cose_checked_validate_cose_into_typed,
    cose_checked_validate_cose_body_typed, cose_checked_finish_pay_and_sig_typed,
    eval_validate_prot_bucket_eq, eval_validate_unprot_bucket_eq, eval_validate_cwt_payload_eq, dite_eq_ite]
  decide

set_option maxRecDepth 2048 in
/-- Concrete end-to-end encoder witness: `cose-encode-sig-structure-size` and
    `cose-encode-sig-structure-into` produce exact RFC 9052 `Sig_structure` CBOR bytes. -/
theorem witness_encode_sig_structure_roundtrip :
    let prot : List Int := [161, 1, 38]
    let aad : List Int := []
    let pay : List Int := [104, 105]
    let dst : List Int := List.replicate 20 0
    cose_checked_cose_encode_sig_structure_size_typed 3 0 2 = 20 ∧
    cose_checked_cose_encode_sig_structure_into_typed prot 0 3 aad 0 0 pay 0 2 dst 0 =
      [132, 106, 83, 105, 103, 110, 97, 116, 117, 114, 101, 49, 67, 161, 1, 38, 64, 66, 104, 105] := by
  dsimp only
  simp -zeta -zetaDelta only [cose_checked_cose_encode_sig_structure_into_typed,
    eval_write_cbor_bstr_eq, dite_eq_ite]
  decide

set_option maxRecDepth 2048 in
/-- Concrete end-to-end encoder witness: `cose-encode-mac-structure-size` and
    `cose-encode-mac-structure-into` produce exact RFC 9052 `MAC_structure` CBOR bytes. -/
theorem witness_encode_mac_structure_roundtrip :
    let prot : List Int := [161, 1, 5]
    let aad : List Int := []
    let pay : List Int := [104, 105]
    let dst : List Int := List.replicate 14 0
    cose_checked_cose_encode_mac_structure_size_typed 3 0 2 = 14 ∧
    cose_checked_cose_encode_mac_structure_into_typed prot 0 3 aad 0 0 pay 0 2 dst 0 =
      [132, 100, 77, 65, 67, 48, 67, 161, 1, 5, 64, 66, 104, 105] := by
  dsimp only
  simp -zeta -zetaDelta only [cose_checked_cose_encode_mac_structure_into_typed,
    eval_write_cbor_bstr_eq, dite_eq_ite]
  decide

set_option maxRecDepth 4096 in
/-- Concrete end-to-end encoder-to-validator round-trip witness: `cose-encode-sign1-into` produces
    canonical tagged ES256 `COSE_Sign1` bytes that validate cleanly through `cose-validate-sign1-into`
    with matching `rc`, `alg`, `sig_len`, and `kid_len`. -/
theorem witness_encode_sign1_roundtrip :
    let kid : List Int := [1, 2]
    let pay : List Int := [104, 105]
    let sz := cose_checked_cose_encode_sign1_size_typed true (-7) 2 false 2 64
    let dst : List Int := List.replicate 80 0
    let enc := cose_checked_cose_encode_sign1_into_typed
                 true (-7) kid 0 2 false pay 0 2 sig64 0 64 dst 0
    let m := cose_checked_cose_validate_sign1_into_typed enc 0 80 1 1 1024 cose_checked_cose_meta_new_typed
    sz = 80 ∧
    cose_checked_cose_meta_rc_typed m = 80 ∧
    aI64VecRefTyped m 1 = 18 ∧
    aI64VecRefTyped m 2 = 1 ∧
    aI64VecRefTyped m 3 = -7 ∧
    aI64VecRefTyped m 11 = 64 ∧
    aI64VecRefTyped m 13 = 2 := by
  dsimp only
  simp -zeta -zetaDelta only [cose_checked_cose_encode_sign1_into_typed, eval_write_cbor_bstr_eq,
    cose_checked_cose_validate_sign1_into_typed, cose_checked_validate_cose_into_typed,
    cose_checked_validate_cose_body_typed, cose_checked_finish_pay_and_sig_typed,
    eval_validate_prot_bucket_eq, eval_validate_unprot_bucket_eq, eval_validate_cwt_payload_eq, dite_eq_ite]
  decide

/-! ## Section 4: Complete Axiom Audit (100% of Public Theorems) -/

#print axioms cose_meta_fail_clears_stale_slots
#print axioms cose_validate_invalid_flags_rejected
#print axioms cose_validate_invalid_alg_mask_rejected
#print axioms cose_validate_oob_span_or_max_payload_rejected
#print axioms cose_validate_empty_input_rejected
#print axioms cose_pack_fix61_bounds
#print axioms cose_alg_bit_bounds_and_roundtrip
#print axioms cose_sign1_forbids_mac_algs
#print axioms cose_mac0_forbids_sig_algs
#print axioms cose_disallowed_alg_rejected_with_neg9
#print axioms cose_alg_sig_len_exact_characterization
#print axioms cose_unprot_alg_and_crit_forbidden
#print axioms cose_prot_crit_forbidden_without_flag
#print axioms cose_encode_sig_mac_error_leaves_dst_untouched
#print axioms cose_encode_sign1_error_leaves_dst_untouched
#print axioms witness_valid_es256_sign1
#print axioms witness_valid_eddsa_sign1
#print axioms witness_valid_hmac256_mac0
#print axioms witness_valid_cwt_claims_map
#print axioms witness_cve_header_shadowing_and_unprot_alg
#print axioms witness_cve_alg_confusion_and_bad_sig_len
#print axioms witness_cve_forbidden_crit_and_detached_payload
#print axioms witness_encode_sig_structure_roundtrip
#print axioms witness_encode_mac_structure_roundtrip
#print axioms witness_encode_sign1_roundtrip

end CoseCheckedProof
