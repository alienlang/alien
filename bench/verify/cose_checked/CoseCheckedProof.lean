-- @alien-proof: extracted
/-
  CoseCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/cose_checked.aln` (RFC 9052 / RFC 9053 / RFC 8392 COSE_Sign1,
  COSE_Mac0, and CWT Claims Anti-CVE Wire Validator + Canonical Deterministic CBOR Encoders),
  extracted mechanically into `CoseCheckedExtracted.lean`.
  All concrete end-to-end witnesses reduce directly over the extracted `CoseCheckedExtracted`
  functions with zero mirror definitions and zero bridge lemmas.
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

/-! ## Section 2: Universal Security Invariants (Algorithm Pinning, Sig Length, Float16 NaN, Header Anti-CVE, Encoder 16 MiB Cap & Atomicity) -/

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
    ES256/EdDSA(Ed25519)/HMAC512 = 64, ES384 = 96, ES512 = 132, PS256/384/512 in 256..512,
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

/-- Universal RFC 8949 s4.2.1 canonical float16 NaN uniqueness: `0x7e00` (`32256`) is accepted,
    negative float16 NaN `0xfe00` (`65024`) is rejected, and across every float16 NaN bit pattern
    (`lo % 32768 > 31744`), ONLY `0x7e00` is accepted. -/
theorem cose_float16_canon_nan_rejects_neg_nan (lo : Int) :
    cose_checked_float_canon_p_typed 25 0 32256 = true ∧
    cose_checked_float_canon_p_typed 25 0 65024 = false ∧
    (0 ≤ lo → lo ≤ 65535 → Int.fmod lo 32768 > 31744 →
      (cose_checked_float_canon_p_typed 25 0 lo = true ↔ lo = 32256)) := by
  refine ⟨by decide, by decide, ?_⟩
  intro hlo0 hlo1 hnan
  unfold cose_checked_float_canon_p_typed
  simp only [↓reduceDIte, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
  constructor
  · intro h
    rcases h with ⟨⟨⟨_, _⟩, _⟩, h1 | h2⟩
    · omega
    · exact h2
  · intro h
    exact ⟨⟨⟨trivial, hlo0⟩, hlo1⟩, Or.inr h⟩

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

/-- Universal total 16 MiB wire cap for `COSE_Sign1` and `COSE_Mac0` encoders:
    both `cose-encode-sign1-size` and `cose-encode-mac0-size` NEVER exceed `16777216` (16 MiB),
    and reject any payload whose envelope overhead pushes total wire length past `16777216` with `-14`
    (exact boundary: `16777138 -> 16777216`, `16777139 -> -14` for tagged ES256;
    `16777170 -> 16777216`, `16777171 -> -14` for tagged HMAC256). -/
theorem cose_encode_total_16m_wire_cap
    (tagged : Bool) (alg kid_len : Int) (detached : Bool) (pay_len sig_len : Int) :
    cose_checked_cose_encode_sign1_size_typed tagged alg kid_len detached pay_len sig_len ≤ 16777216 ∧
    cose_checked_cose_encode_mac0_size_typed tagged alg kid_len detached pay_len sig_len ≤ 16777216 ∧
    cose_checked_cose_encode_sign1_size_typed true (-7) 0 false 16777138 64 = 16777216 ∧
    cose_checked_cose_encode_sign1_size_typed true (-7) 0 false 16777139 64 = -14 ∧
    cose_checked_cose_encode_mac0_size_typed true 5 0 false 16777170 32 = 16777216 ∧
    cose_checked_cose_encode_mac0_size_typed true 5 0 false 16777171 32 = -14 := by
  refine ⟨?_, ?_, by decide, by decide, by decide, by decide⟩
  · unfold cose_checked_cose_encode_sign1_size_typed; dsimp only
    repeat (first | split | omega)
  · unfold cose_checked_cose_encode_mac0_size_typed; dsimp only
    repeat (first | split | omega)

/-- Universal encoder atomicity (`COSE_Sign1`): on any invalid algorithm/length/detached mismatch,
    total length > 16 MiB (`-14`), or OOB source/destination span, `cose-encode-sign1-into` returns
    `dst` completely untouched. -/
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

/-- Universal encoder atomicity (`COSE_Mac0`): on any invalid algorithm/length/detached mismatch,
    total length > 16 MiB (`-14`), or OOB source/destination span, `cose-encode-mac0-into` returns
    `dst` completely untouched. -/
theorem cose_encode_mac0_error_leaves_dst_untouched
    (tagged : Bool) (alg : Int)
    (kid : List Int) (kid_off kid_len : Int)
    (detached : Bool)
    (pay : List Int) (pay_off pay_len : Int)
    (tag : List Int) (tag_off tag_len : Int)
    (dst : List Int) (dst_off : Int)
    (herr :
      cose_checked_cose_encode_mac0_size_typed tagged alg kid_len detached pay_len tag_len < 0 ∨
      cose_checked_check_span_typed (aU8VecLenTyped kid) kid_off kid_len = false ∨
      cose_checked_check_span_typed (aU8VecLenTyped pay) pay_off pay_len = false ∨
      cose_checked_check_span_typed (aU8VecLenTyped tag) tag_off tag_len = false ∨
      cose_checked_check_span_typed (aU8VecLenTyped dst) dst_off
        (cose_checked_cose_encode_mac0_size_typed tagged alg kid_len detached pay_len tag_len) = false) :
    cose_checked_cose_encode_mac0_into_typed
      tagged alg kid kid_off kid_len detached pay pay_off pay_len tag tag_off tag_len dst dst_off = dst := by
  unfold cose_checked_cose_encode_mac0_into_typed; dsimp only
  rw [nested_or5_true _ _ _ _ _ herr]; simp

/-! ## Section 3: Direct End-to-End Extracted Witnesses (Zero Mirror Definitions) -/

private def sig64 : List Int := List.replicate 64 171
private def sig63 : List Int := List.replicate 63 171
private def mac32 : List Int := List.replicate 32 205
private def mac31 : List Int := List.replicate 31 205

private theorem u8_wrap_of_range (v : Int) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) : aU8Wrap v = v := by
  unfold aU8Wrap
  have hm : v % 256 = v := Int.emod_eq_of_lt hv0 (by omega)
  omega

private theorem list_set_append_cons (pre : List Int) (x : Int) (rest : List Int) (v : Int) :
    (pre ++ x :: rest).set pre.length v = (pre ++ [v]) ++ rest := by
  induction pre with
  | nil => rfl
  | cons a tl ih => simp only [List.cons_append, List.length_cons, List.set_cons_succ, ih]

private theorem u8_set_append_cons (pre : List Int) (x : Int) (rest : List Int) (v : Int)
    (hv0 : 0 ≤ v) (hv1 : v ≤ 255) :
    cose_checked_put_u8_typed (pre ++ x :: rest) (pre.length : Int) v = (pre ++ [v]) ++ rest := by
  have hlen : aU8VecLenTyped (pre ++ x :: rest) = ((pre.length + 1 + rest.length : Nat) : Int) := by
    unfold aU8VecLenTyped; rw [Int.ofNat_eq_natCast]; simp only [List.length_append, List.length_cons]; omega
  have hcond :
      ((((decide ((pre.length : Int) ≥ 0)) && (decide ((pre.length : Int) < aU8VecLenTyped (pre ++ x :: rest)))) &&
        (decide (v ≥ 0))) && (decide (v ≤ 255))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq, hlen]; omega
  unfold cose_checked_put_u8_typed
  simp only [hcond, ↓reduceDIte]
  unfold aU8VecSetTyped
  simp only [show ¬ ((pre.length : Int) < 0) by omega, ↓reduceIte, Int.toNat_natCast,
             u8_wrap_of_range v hv0 hv1]
  exact list_set_append_cons pre x rest v

private theorem copy_u8_span_const_tail (k : Nat) :
    ∀ (pre : List Int) (v : Int) (_hv0 : 0 ≤ v) (_hv1 : v ≤ 255) (src : List Int) (sp : Int)
      (_hsrc : ∀ j : Nat, j < k →
        0 ≤ sp + (j : Int) ∧ sp + (j : Int) < aU8VecLenTyped src ∧ aU8VecRefTyped src (sp + (j : Int)) = v),
    cose_checked_copy_u8_span_typed (pre ++ List.replicate k 0) (pre.length : Int) src sp (k : Int) (by omega) =
      pre ++ List.replicate k v := by
  induction k with
  | zero =>
    intro pre v _hv0 _hv1 src sp _hsrc
    unfold cose_checked_copy_u8_span_typed
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, List.replicate_zero]
  | succ m ih =>
    intro pre v hv0 hv1 src sp hsrc
    conv => lhs; unfold cose_checked_copy_u8_span_typed
    have h0 := hsrc 0 (by omega)
    have h0' : 0 ≤ sp ∧ sp < aU8VecLenTyped src ∧ aU8VecRefTyped src sp = v := by
      simpa only [show sp + ((0 : Nat) : Int) = sp by omega] using h0
    have hlen : aU8VecLenTyped (pre ++ List.replicate (m + 1) 0) = ((pre.length + (m + 1) : Nat) : Int) := by
      unfold aU8VecLenTyped; rw [Int.ofNat_eq_natCast]; simp only [List.length_append, List.length_replicate]
    have hcond :
        ((((decide (sp ≥ 0)) && (decide (sp < aU8VecLenTyped src))) &&
          (decide ((pre.length : Int) ≥ 0))) &&
         (decide ((pre.length : Int) < aU8VecLenTyped (pre ++ List.replicate (m + 1) 0)))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq, hlen]; omega
    simp only [show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, hcond, ↓reduceDIte, h0'.2.2]
    rw [List.replicate_succ, u8_set_append_cons pre 0 (List.replicate m 0) v hv0 hv1]
    have hstep := ih (pre ++ [v]) v hv0 hv1 src (sp + 1) (fun j hj => by
      have hm := hsrc (j + 1) (by omega)
      have heq : sp + 1 + (j : Int) = sp + ((j + 1 : Nat) : Int) := by omega
      rw [heq]; exact hm)
    have hlenp : ((pre ++ [v]).length : Int) = (pre.length : Int) + 1 := by
      simp only [List.length_append, List.length_singleton]; omega
    rw [hlenp] at hstep
    have hsub : ((m + 1 : Nat) : Int) - 1 = (m : Int) := by omega
    simp only [hsub]
    rw [hstep, List.append_assoc, List.singleton_append, ← List.replicate_succ]

private theorem u8_ref_replicate (n : Nat) (v : Int) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) (j : Nat) (hj : j < n) :
    0 ≤ (j : Int) ∧ (j : Int) < aU8VecLenTyped (List.replicate n v) ∧
      aU8VecRefTyped (List.replicate n v) (j : Int) = v := by
  refine ⟨by omega, ?_, ?_⟩
  · unfold aU8VecLenTyped; rw [Int.ofNat_eq_natCast]; simp only [List.length_replicate]; omega
  · unfold aU8VecRefTyped
    simp only [show ¬ ((j : Int) < 0) by omega, ↓reduceIte, Int.toNat_natCast,
               List.getElem?_replicate, hj, ↓reduceIte, Option.getD_some,
               u8_wrap_of_range v hv0 hv1]

private theorem u8_len_put (out : List Int) (wp b : Int) :
    aU8VecLenTyped (cose_checked_put_u8_typed out wp b) = aU8VecLenTyped out := by
  unfold cose_checked_put_u8_typed; split
  · unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)
  · rfl

private theorem put_u8_eq_set (xs : List Int) (wp b : Int)
    (h0 : 0 ≤ wp) (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    cose_checked_put_u8_typed xs wp b = xs.set wp.toNat b := by
  unfold cose_checked_put_u8_typed
  simp only [show ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped xs))) && (decide (b ≥ 0))) && (decide (b ≤ 255))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
             ↓reduceDIte]
  unfold aU8VecSetTyped
  simp only [show ¬ (wp < 0) by omega, ↓reduceIte, u8_wrap_of_range b hb0 hb1]

private theorem put_u8_append_left (xs tail : List Int) (wp b : Int)
    (h0 : 0 ≤ wp) (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    cose_checked_put_u8_typed (xs ++ tail) wp b = cose_checked_put_u8_typed xs wp b ++ tail := by
  have hlt : wp.toNat < xs.length := by
    unfold aU8VecLenTyped at h1; rw [Int.ofNat_eq_natCast] at h1; omega
  have hlen : aU8VecLenTyped (xs ++ tail) = aU8VecLenTyped xs + aU8VecLenTyped tail := by
    unfold aU8VecLenTyped
    rw [List.length_append, Int.ofNat_eq_natCast, Int.ofNat_eq_natCast, Int.ofNat_eq_natCast]; omega
  have htn : 0 ≤ aU8VecLenTyped tail := Int.natCast_nonneg _
  unfold cose_checked_put_u8_typed
  simp only [show ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped (xs ++ tail)))) && (decide (b ≥ 0))) && (decide (b ≤ 255))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq, hlen]; omega,
             show ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped xs))) && (decide (b ≥ 0))) && (decide (b ≤ 255))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
             ↓reduceDIte]
  unfold aU8VecSetTyped
  simp only [show ¬ (wp < 0) by omega, ↓reduceIte]
  simp [List.set_append_left, hlt]

private theorem u8_len_write_cbor_head (out : List Int) (wp mt v : Int) :
    aU8VecLenTyped (cose_checked_write_cbor_head_typed out wp mt v) = aU8VecLenTyped out := by
  unfold cose_checked_write_cbor_head_typed cose_checked_write_be16_typed cose_checked_write_be32_typed
  dsimp only
  repeat (first | rfl | rw [u8_len_put] | split)

private theorem u8_len_write_sign1_prot (out : List Int) (wp alg : Int) :
    aU8VecLenTyped (cose_checked_write_sign1_prot_typed out wp alg) = aU8VecLenTyped out := by
  unfold cose_checked_write_sign1_prot_typed; dsimp only
  split <;> repeat rw [u8_len_put]

private theorem u8_len_write_mac0_prot (out : List Int) (wp alg : Int) :
    aU8VecLenTyped (cose_checked_write_mac0_prot_typed out wp alg) = aU8VecLenTyped out := by
  unfold cose_checked_write_mac0_prot_typed
  repeat rw [u8_len_put]

private theorem copy_u8_span_2 (out : List Int) (wp b0 b1 : Int)
    (hw0 : 0 ≤ wp) (hw1 : wp + 1 < aU8VecLenTyped out)
    (hb0 : 0 ≤ b0 ∧ b0 ≤ 255) (hb1 : 0 ≤ b1 ∧ b1 ≤ 255) :
    cose_checked_copy_u8_span_typed out wp [b0, b1] 0 2 (by omega) =
      cose_checked_put_u8_typed (cose_checked_put_u8_typed out wp b0) (wp + 1) b1 := by
  have hlen2 : aU8VecLenTyped [b0, b1] = 2 := rfl
  have href0 : aU8VecRefTyped [b0, b1] 0 = b0 := by
    unfold aU8VecRefTyped; simp only [show ¬ ((0 : Int) < 0) by omega, ↓reduceIte]
    exact u8_wrap_of_range b0 hb0.1 hb0.2
  have href1 : aU8VecRefTyped [b0, b1] 1 = b1 := by
    unfold aU8VecRefTyped; simp only [show ¬ ((1 : Int) < 0) by omega, ↓reduceIte]
    exact u8_wrap_of_range b1 hb1.1 hb1.2
  conv => lhs; unfold cose_checked_copy_u8_span_typed
  have hc0 : ((((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aU8VecLenTyped [b0, b1]))) &&
               (decide (wp ≥ 0))) && (decide (wp < aU8VecLenTyped out))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq, hlen2]; omega
  simp only [show ¬ ((2 : Int) ≤ 0) by omega, hc0, ↓reduceDIte, href0,
             show (0 : Int) + 1 = 1 by omega, show (2 : Int) - 1 = 1 by omega]
  conv => lhs; unfold cose_checked_copy_u8_span_typed
  have hc1 : ((((decide ((1 : Int) ≥ 0)) && (decide ((1 : Int) < aU8VecLenTyped [b0, b1]))) &&
               (decide (wp + 1 ≥ 0))) &&
              (decide (wp + 1 < aU8VecLenTyped (cose_checked_put_u8_typed out wp b0)))) = true := by
    rw [u8_len_put]; simp only [Bool.and_eq_true, decide_eq_true_eq, hlen2]; omega
  simp only [show ¬ ((1 : Int) ≤ 0) by omega, hc1, ↓reduceDIte, href1,
             show (1 : Int) - 1 = 0 by omega]
  conv => lhs; unfold cose_checked_copy_u8_span_typed
  simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]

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
  simp +ground [sig64, aU8VecLenTyped, aU8VecRefTyped, aU8Wrap,
    aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped,
    cose_checked_cose_alg_bit_typed, cose_checked_alg_to_idx_typed, cose_checked_idx_to_alg_typed,
    cose_checked_cose_alg_sig_len_ok_p_typed, cose_checked_cbor_head_next_typed,
    cose_checked_validate_kid_val_typed, cose_checked_bytes_cmp_loop_typed,
    cose_checked_parse_hdr_key_end_typed, cose_checked_parse_prot_step_typed,
    cose_checked_parse_prot_loop_typed, cose_checked_validate_prot_bucket_typed,
    cose_checked_headers_disjoint_loop_typed, cose_checked_headers_disjoint_p_typed,
    cose_checked_parse_unprot_step_typed, cose_checked_parse_unprot_loop_typed,
    cose_checked_validate_unprot_bucket_typed, cose_checked_cwt_map_loop_typed,
    cose_checked_validate_cwt_payload_typed, cose_checked_finish_pay_and_sig_typed,
    cose_checked_validate_cose_body_typed, cose_checked_validate_cose_into_typed,
    cose_checked_cose_validate_sign1_typed]

/-- Concrete end-to-end witness: valid untagged EdDSA (`-8`, Ed25519 64 B) `COSE_Sign1` passes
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
  simp +ground [sig64, aU8VecLenTyped, aU8VecRefTyped, aU8Wrap,
    aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped,
    cose_checked_cose_alg_bit_typed, cose_checked_alg_to_idx_typed, cose_checked_idx_to_alg_typed,
    cose_checked_cose_alg_sig_len_ok_p_typed, cose_checked_cbor_head_next_typed,
    cose_checked_parse_hdr_key_end_typed, cose_checked_parse_prot_step_typed,
    cose_checked_parse_prot_loop_typed, cose_checked_validate_prot_bucket_typed,
    cose_checked_parse_unprot_loop_typed, cose_checked_validate_unprot_bucket_typed,
    cose_checked_cwt_map_loop_typed, cose_checked_validate_cwt_payload_typed,
    cose_checked_finish_pay_and_sig_typed, cose_checked_validate_cose_body_typed,
    cose_checked_validate_cose_into_typed]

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
  simp +ground [mac32, aU8VecLenTyped, aU8VecRefTyped, aU8Wrap,
    aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped,
    cose_checked_cose_alg_bit_typed, cose_checked_alg_to_idx_typed, cose_checked_idx_to_alg_typed,
    cose_checked_cose_alg_sig_len_ok_p_typed, cose_checked_cbor_head_next_typed,
    cose_checked_parse_hdr_key_end_typed, cose_checked_parse_prot_step_typed,
    cose_checked_parse_prot_loop_typed, cose_checked_validate_prot_bucket_typed,
    cose_checked_parse_unprot_loop_typed, cose_checked_validate_unprot_bucket_typed,
    cose_checked_cwt_map_loop_typed, cose_checked_validate_cwt_payload_typed,
    cose_checked_finish_pay_and_sig_typed, cose_checked_validate_cose_body_typed,
    cose_checked_validate_cose_into_typed, cose_checked_cose_validate_mac0_typed]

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
  simp +ground [sig64, aU8VecLenTyped, aU8VecRefTyped, aU8Wrap,
    aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped,
    cose_checked_cose_alg_bit_typed, cose_checked_alg_to_idx_typed, cose_checked_idx_to_alg_typed,
    cose_checked_cose_alg_sig_len_ok_p_typed, cose_checked_utf8_step_typed, cose_checked_utf8_loop_typed,
    cose_checked_bytes_cmp_loop_typed, cose_checked_cbor_head_next_typed,
    cose_checked_cbor_det_leaf_end_typed, cose_checked_cbor_det_loop_typed,
    cose_checked_parse_hdr_key_end_typed, cose_checked_parse_prot_step_typed,
    cose_checked_parse_prot_loop_typed, cose_checked_validate_prot_bucket_typed,
    cose_checked_parse_unprot_loop_typed, cose_checked_validate_unprot_bucket_typed,
    cose_checked_cwt_map_loop_typed, cose_checked_validate_cwt_payload_typed,
    cose_checked_finish_pay_and_sig_typed, cose_checked_validate_cose_body_typed,
    cose_checked_validate_cose_into_typed, cose_checked_cose_validate_sign1_typed]

/-- Concrete end-to-end witness: RFC 8949 s4.2.1 float16 canonical NaN (`0x7e00`) is accepted inside
    a CWT claims map while negative float16 NaN (`0xfe00`) is rejected with `-10`. -/
theorem witness_float16_nan_0xfe00_rejected :
    let cwt_pos_nan : List Int :=
      [210, 132, 67, 161, 1, 38, 160, 69, 161, 1, 249, 126, 0, 88, 64] ++ sig64
    let cwt_neg_nan : List Int :=
      [210, 132, 67, 161, 1, 38, 160, 69, 161, 1, 249, 254, 0, 88, 64] ++ sig64
    cose_checked_cose_validate_sign1_typed cwt_pos_nan 0 79 4 1 1024 = 79 ∧
    cose_checked_cose_validate_sign1_typed cwt_neg_nan 0 79 4 1 1024 = -10 := by
  dsimp only
  simp +ground [sig64, aU8VecLenTyped, aU8VecRefTyped, aU8Wrap,
    aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped,
    cose_checked_cose_alg_bit_typed, cose_checked_alg_to_idx_typed, cose_checked_idx_to_alg_typed,
    cose_checked_cose_alg_sig_len_ok_p_typed, cose_checked_float_canon_p_typed,
    cose_checked_cbor_head_next_typed, cose_checked_cbor_det_leaf_end_typed,
    cose_checked_cbor_det_loop_typed, cose_checked_parse_hdr_key_end_typed,
    cose_checked_parse_prot_step_typed, cose_checked_parse_prot_loop_typed,
    cose_checked_validate_prot_bucket_typed, cose_checked_parse_unprot_loop_typed,
    cose_checked_validate_unprot_bucket_typed, cose_checked_cwt_map_loop_typed,
    cose_checked_validate_cwt_payload_typed, cose_checked_finish_pay_and_sig_typed,
    cose_checked_validate_cose_body_typed, cose_checked_validate_cose_into_typed,
    cose_checked_cose_validate_sign1_typed]

/-- Concrete end-to-end anti-CVE witness: header-shadowing (`kid` or custom tstr key `"x"` in both
    protected and unprotected via `headers-disjoint?` / `headers-disjoint-loop`) is rejected with `-7`;
    unprotected `alg` is rejected with `-7` (when protected has `alg`) or `-8` (when protected omits `alg`). -/
theorem witness_cve_header_shadowing_and_unprot_alg :
    let shadow_kid : List Int :=
      [210, 132, 70, 162, 1, 38, 4, 65, 1, 161, 4, 65, 2, 66, 104, 105, 88, 64] ++ sig64
    let shadow_tstr : List Int :=
      [210, 132, 70, 162, 1, 38, 97, 120, 1, 161, 97, 120, 2, 66, 104, 105, 88, 64] ++ sig64
    let unprot_alg_with_prot : List Int :=
      [210, 132, 67, 161, 1, 38, 161, 1, 38, 66, 104, 105, 88, 64] ++ sig64
    let unprot_alg_missing_prot : List Int :=
      [210, 132, 68, 161, 4, 65, 1, 161, 1, 38, 66, 104, 105, 88, 64] ++ sig64
    cose_checked_cose_validate_sign1_typed shadow_kid 0 82 0 1 1024 = -7 ∧
    cose_checked_cose_validate_sign1_typed shadow_tstr 0 82 0 1 1024 = -7 ∧
    cose_checked_cose_validate_sign1_typed unprot_alg_with_prot 0 78 0 1 1024 = -7 ∧
    cose_checked_cose_validate_sign1_typed unprot_alg_missing_prot 0 79 0 1 1024 = -8 := by
  dsimp only
  simp +ground [sig64, aU8VecLenTyped, aU8VecRefTyped, aU8Wrap,
    aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped,
    cose_checked_cose_alg_bit_typed, cose_checked_alg_to_idx_typed, cose_checked_idx_to_alg_typed,
    cose_checked_utf8_step_typed, cose_checked_utf8_loop_typed, cose_checked_bytes_cmp_loop_typed,
    cose_checked_cbor_head_next_typed, cose_checked_cbor_det_leaf_end_typed,
    cose_checked_cbor_det_loop_typed, cose_checked_validate_kid_val_typed,
    cose_checked_parse_hdr_key_end_typed, cose_checked_parse_prot_step_typed,
    cose_checked_parse_prot_loop_typed, cose_checked_validate_prot_bucket_typed,
    cose_checked_headers_disjoint_loop_typed, cose_checked_headers_disjoint_p_typed,
    cose_checked_parse_unprot_step_typed, cose_checked_parse_unprot_loop_typed,
    cose_checked_validate_unprot_bucket_typed, cose_checked_validate_cose_body_typed,
    cose_checked_validate_cose_into_typed, cose_checked_cose_validate_sign1_typed]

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
  simp +ground [sig64, sig63, mac32, mac31, aU8VecLenTyped, aU8VecRefTyped, aU8Wrap,
    aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped,
    cose_checked_cose_alg_bit_typed, cose_checked_alg_to_idx_typed, cose_checked_idx_to_alg_typed,
    cose_checked_cose_alg_sig_len_ok_p_typed, cose_checked_cbor_head_next_typed,
    cose_checked_parse_hdr_key_end_typed, cose_checked_parse_prot_step_typed,
    cose_checked_parse_prot_loop_typed, cose_checked_validate_prot_bucket_typed,
    cose_checked_parse_unprot_loop_typed, cose_checked_validate_unprot_bucket_typed,
    cose_checked_cwt_map_loop_typed, cose_checked_validate_cwt_payload_typed,
    cose_checked_finish_pay_and_sig_typed, cose_checked_validate_cose_body_typed,
    cose_checked_validate_cose_into_typed, cose_checked_cose_validate_sign1_typed,
    cose_checked_cose_validate_mac0_typed]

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
  simp +ground [sig64, aU8VecLenTyped, aU8VecRefTyped, aU8Wrap,
    aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped,
    cose_checked_cose_alg_bit_typed, cose_checked_alg_to_idx_typed, cose_checked_idx_to_alg_typed,
    cose_checked_cose_alg_sig_len_ok_p_typed, cose_checked_bytes_cmp_loop_typed,
    cose_checked_cbor_head_next_typed, cose_checked_crit_elem_step_typed,
    cose_checked_crit_elems_loop_typed, cose_checked_validate_crit_val_typed,
    cose_checked_parse_hdr_key_end_typed, cose_checked_parse_prot_step_typed,
    cose_checked_parse_prot_loop_typed, cose_checked_validate_prot_bucket_typed,
    cose_checked_parse_unprot_loop_typed, cose_checked_validate_unprot_bucket_typed,
    cose_checked_cwt_map_loop_typed, cose_checked_validate_cwt_payload_typed,
    cose_checked_finish_pay_and_sig_typed, cose_checked_validate_cose_body_typed,
    cose_checked_validate_cose_into_typed, cose_checked_cose_validate_sign1_typed]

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
  simp +ground [aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8Wrap,
    cose_checked_write_cbor_head_typed, cose_checked_copy_u8_span_typed,
    cose_checked_write_sig1_prefix_typed, cose_checked_cose_encode_sig_structure_into_typed]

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
  simp +ground [aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8Wrap,
    cose_checked_write_cbor_head_typed, cose_checked_copy_u8_span_typed,
    cose_checked_cose_encode_mac_structure_into_typed]

/-- Concrete end-to-end encoder-to-validator round-trip witness (`COSE_Sign1`): `cose-encode-sign1-into`
    produces canonical tagged ES256 `COSE_Sign1` bytes that validate cleanly through
    `cose-validate-sign1-into` with matching `rc`, `alg`, `sig_len`, and `kid_len`. -/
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
  have hsz : cose_checked_cose_encode_sign1_size_typed true (-7) 2 false 2 64 = 80 := by
    simp +ground [cose_checked_cose_alg_sig_len_ok_p_typed, cose_checked_cose_encode_sign1_size_typed]
  have hpre : cose_checked_cose_encode_sign1_into_typed
      true (-7) [1, 2] 0 2 false [104, 105] 0 2 sig64 0 64 (List.replicate 16 0 ++ List.replicate 64 0) 0 =
      cose_checked_copy_u8_span_typed
        ([210, 132, 67, 161, 1, 38, 161, 4, 66, 1, 2, 66, 104, 105, 88, 64] ++ List.replicate 64 0)
        16 sig64 0 64 (by omega) := by
    unfold cose_checked_cose_encode_sign1_into_typed; dsimp only
    rw [hsz]
    have hlen_dst : aU8VecLenTyped (List.replicate 16 0 ++ List.replicate 64 0) = 80 := by decide
    have hlen_sig : aU8VecLenTyped sig64 = 64 := by decide
    have hok :
        (if _h : (80 : Int) < 0 then true
         else if _h : !cose_checked_check_span_typed (aU8VecLenTyped [1, 2]) 0 2 then true
         else if _h : !cose_checked_check_span_typed (aU8VecLenTyped [104, 105]) 0 2 then true
         else if _h : !cose_checked_check_span_typed (aU8VecLenTyped sig64) 0 64 then true
         else !cose_checked_check_span_typed (aU8VecLenTyped (List.replicate 16 0 ++ List.replicate 64 0)) 0 80) =
        false := by
      rw [hlen_dst, hlen_sig]; decide
    rw [hok]; simp only [Bool.false_eq_true, ↓reduceDIte]
    unfold cose_checked_write_cbor_bstr_typed; dsimp only
    simp only [show ¬ ((64 : Int) < 0) by omega, show ¬ ((2 : Int) < 0) by omega,
               show (if true = true then (0 : Int) + 1 else 0) = 1 by decide,
               show (if (2 : Int) = 0 then (1 : Int) else 2 + cose_checked_cbor_bstr_size_typed 2) = 5 by decide,
               show (if false = true then (1 : Int) else cose_checked_cbor_bstr_size_typed 2) = 3 by decide,
               show cose_checked_sign1_prot_bstr_size_typed (-7) = 4 by decide,
               show cose_checked_cbor_uint_head_size_typed 2 = 1 by decide,
               show cose_checked_cbor_uint_head_size_typed 64 = 2 by decide,
               show cose_checked_cbor_bstr_size_typed 2 = 3 by decide,
               show (2 : Int) = 0 ↔ False by decide, ite_false, dite_false,
               show (false : Bool) = true ↔ False by decide,
               show (true : Bool) = true ↔ True by decide, ite_true, dite_true,
               show (0 : Int) + 1 = 1 by decide, show (1 : Int) + 1 = 2 by decide,
               show (2 : Int) + 3 = 5 by decide, show (2 : Int) + 4 = 6 by decide,
               show (6 : Int) + 1 = 7 by decide, show (6 : Int) + 2 = 8 by decide,
               show (8 : Int) + 1 = 9 by decide, show (6 : Int) + 5 = 11 by decide,
               show (11 : Int) + 1 = 12 by decide, show (11 : Int) + 3 = 14 by decide,
               show (14 : Int) + 2 = 16 by decide]
    rw [copy_u8_span_2 _ 9 1 2 (by omega)
          (by simp only [u8_len_write_cbor_head, u8_len_put, u8_len_write_sign1_prot, hlen_dst]; omega)
          ⟨by omega, by omega⟩ ⟨by omega, by omega⟩]
    rw [copy_u8_span_2 _ 12 104 105 (by omega)
          (by simp only [u8_len_write_cbor_head, u8_len_put, u8_len_write_sign1_prot, hlen_dst]; omega)
          ⟨by omega, by omega⟩ ⟨by omega, by omega⟩]
    have h16 :
        (cose_checked_write_cbor_head_typed
          (cose_checked_put_u8_typed (cose_checked_put_u8_typed
            (cose_checked_write_cbor_head_typed
              (cose_checked_put_u8_typed (cose_checked_put_u8_typed
                (cose_checked_write_cbor_head_typed
                  (cose_checked_put_u8_typed (cose_checked_put_u8_typed
                    (cose_checked_write_sign1_prot_typed
                      (cose_checked_put_u8_typed
                        (cose_checked_put_u8_typed (List.replicate 16 0 ++ List.replicate 64 0) 0 210)
                        1 132)
                      2 (-7))
                    6 161) 7 4)
                  8 2 2)
                9 1) (9 + 1) 2)
              11 2 2)
            12 104) (12 + 1) 105)
          14 2 64) =
        [210, 132, 67, 161, 1, 38, 161, 4, 66, 1, 2, 66, 104, 105, 88, 64] ++ List.replicate 64 0 := by
      unfold cose_checked_write_cbor_head_typed cose_checked_write_sign1_prot_typed; dsimp only
      simp only [show (2 : Int) < 24 ↔ True by decide, show (64 : Int) < 24 ↔ False by decide,
                 show (64 : Int) < 256 ↔ True by decide, show (-1 : Int) - (-7) < 24 ↔ True by decide,
                 dite_true, dite_false]
      repeat rw [put_u8_append_left _ (List.replicate 64 0) _ _ (by omega)
                   (by simp only [u8_len_put, show aU8VecLenTyped (List.replicate 16 0) = 16 by decide]; omega)
                   (by omega) (by omega)]
      apply congrArg (· ++ List.replicate 64 0)
      repeat rw [put_u8_eq_set _ _ _ (by omega)
                   (by simp only [u8_len_put, aU8VecLenTyped, List.length_set, List.length_replicate, Int.ofNat_eq_natCast]; omega)
                   (by omega) (by omega)]
      simp +ground
    rw [h16]
  have henc : cose_checked_cose_encode_sign1_into_typed
      true (-7) [1, 2] 0 2 false [104, 105] 0 2 sig64 0 64 (List.replicate 80 0) 0 =
      [210, 132, 67, 161, 1, 38, 161, 4, 66, 1, 2, 66, 104, 105, 88, 64] ++ sig64 := by
    rw [show List.replicate 80 (0 : Int) = List.replicate 16 0 ++ List.replicate 64 0 by decide, hpre]
    exact copy_u8_span_const_tail 64 [210, 132, 67, 161, 1, 38, 161, 4, 66, 1, 2, 66, 104, 105, 88, 64]
      171 (by omega) (by omega) sig64 0 (fun j hj => by
        unfold sig64
        simpa only [Int.zero_add] using u8_ref_replicate 64 171 (by omega) (by omega) j hj)
  rw [henc]
  refine ⟨hsz, ?_⟩
  simp +ground [sig64, aU8VecLenTyped, aU8VecRefTyped, aU8Wrap,
    aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped,
    cose_checked_cose_alg_bit_typed, cose_checked_alg_to_idx_typed, cose_checked_idx_to_alg_typed,
    cose_checked_cose_alg_sig_len_ok_p_typed, cose_checked_cbor_head_next_typed,
    cose_checked_validate_kid_val_typed, cose_checked_bytes_cmp_loop_typed,
    cose_checked_parse_hdr_key_end_typed, cose_checked_parse_prot_step_typed,
    cose_checked_parse_prot_loop_typed, cose_checked_validate_prot_bucket_typed,
    cose_checked_headers_disjoint_loop_typed, cose_checked_headers_disjoint_p_typed,
    cose_checked_parse_unprot_step_typed, cose_checked_parse_unprot_loop_typed,
    cose_checked_validate_unprot_bucket_typed, cose_checked_cwt_map_loop_typed,
    cose_checked_validate_cwt_payload_typed, cose_checked_finish_pay_and_sig_typed,
    cose_checked_validate_cose_body_typed, cose_checked_validate_cose_into_typed]

/-- Concrete end-to-end encoder-to-validator round-trip witness (`COSE_Mac0`): `cose-encode-mac0-into`
    produces canonical tagged HMAC256 `COSE_Mac0` bytes that validate cleanly through
    `cose-validate-mac0-into` with matching `rc`, `kind = 17`, `tagged = 1`, `alg = 5`, `tag_len = 32`,
    and `kid_len = 2`. -/
theorem witness_encode_mac0_roundtrip :
    let kid : List Int := [1, 2]
    let pay : List Int := [104, 105]
    let sz := cose_checked_cose_encode_mac0_size_typed true 5 2 false 2 32
    let dst : List Int := List.replicate 48 0
    let enc := cose_checked_cose_encode_mac0_into_typed
                 true 5 kid 0 2 false pay 0 2 mac32 0 32 dst 0
    let m := cose_checked_cose_validate_mac0_into_typed enc 0 48 1 128 1024 cose_checked_cose_meta_new_typed
    sz = 48 ∧
    cose_checked_cose_meta_rc_typed m = 48 ∧
    aI64VecRefTyped m 1 = 17 ∧
    aI64VecRefTyped m 2 = 1 ∧
    aI64VecRefTyped m 3 = 5 ∧
    aI64VecRefTyped m 11 = 32 ∧
    aI64VecRefTyped m 13 = 2 := by
  dsimp only
  have hsz : cose_checked_cose_encode_mac0_size_typed true 5 2 false 2 32 = 48 := by
    simp +ground [cose_checked_cose_alg_sig_len_ok_p_typed, cose_checked_cose_encode_mac0_size_typed]
  have hpre : cose_checked_cose_encode_mac0_into_typed
      true 5 [1, 2] 0 2 false [104, 105] 0 2 mac32 0 32 (List.replicate 16 0 ++ List.replicate 32 0) 0 =
      cose_checked_copy_u8_span_typed
        ([209, 132, 67, 161, 1, 5, 161, 4, 66, 1, 2, 66, 104, 105, 88, 32] ++ List.replicate 32 0)
        16 mac32 0 32 (by omega) := by
    unfold cose_checked_cose_encode_mac0_into_typed; dsimp only
    rw [hsz]
    have hlen_dst : aU8VecLenTyped (List.replicate 16 0 ++ List.replicate 32 0) = 48 := by decide
    have hlen_mac : aU8VecLenTyped mac32 = 32 := by decide
    have hok :
        (if _h : (48 : Int) < 0 then true
         else if _h : !cose_checked_check_span_typed (aU8VecLenTyped [1, 2]) 0 2 then true
         else if _h : !cose_checked_check_span_typed (aU8VecLenTyped [104, 105]) 0 2 then true
         else if _h : !cose_checked_check_span_typed (aU8VecLenTyped mac32) 0 32 then true
         else !cose_checked_check_span_typed (aU8VecLenTyped (List.replicate 16 0 ++ List.replicate 32 0)) 0 48) =
        false := by
      rw [hlen_dst, hlen_mac]; decide
    rw [hok]; simp only [Bool.false_eq_true, ↓reduceDIte]
    unfold cose_checked_write_cbor_bstr_typed; dsimp only
    simp only [show ¬ ((32 : Int) < 0) by omega, show ¬ ((2 : Int) < 0) by omega,
               show (if true = true then (0 : Int) + 1 else 0) = 1 by decide,
               show (if (2 : Int) = 0 then (1 : Int) else 2 + cose_checked_cbor_bstr_size_typed 2) = 5 by decide,
               show (if false = true then (1 : Int) else cose_checked_cbor_bstr_size_typed 2) = 3 by decide,
               show cose_checked_mac0_prot_bstr_size_typed 5 = 4 by decide,
               show cose_checked_cbor_uint_head_size_typed 2 = 1 by decide,
               show cose_checked_cbor_uint_head_size_typed 32 = 2 by decide,
               show cose_checked_cbor_bstr_size_typed 2 = 3 by decide,
               show (2 : Int) = 0 ↔ False by decide, ite_false, dite_false,
               show (false : Bool) = true ↔ False by decide,
               show (true : Bool) = true ↔ True by decide, ite_true, dite_true,
               show (0 : Int) + 1 = 1 by decide, show (1 : Int) + 1 = 2 by decide,
               show (2 : Int) + 3 = 5 by decide, show (2 : Int) + 4 = 6 by decide,
               show (6 : Int) + 1 = 7 by decide, show (6 : Int) + 2 = 8 by decide,
               show (8 : Int) + 1 = 9 by decide, show (6 : Int) + 5 = 11 by decide,
               show (11 : Int) + 1 = 12 by decide, show (11 : Int) + 3 = 14 by decide,
               show (14 : Int) + 2 = 16 by decide]
    rw [copy_u8_span_2 _ 9 1 2 (by omega)
          (by simp only [u8_len_write_cbor_head, u8_len_put, u8_len_write_mac0_prot, hlen_dst]; omega)
          ⟨by omega, by omega⟩ ⟨by omega, by omega⟩]
    rw [copy_u8_span_2 _ 12 104 105 (by omega)
          (by simp only [u8_len_write_cbor_head, u8_len_put, u8_len_write_mac0_prot, hlen_dst]; omega)
          ⟨by omega, by omega⟩ ⟨by omega, by omega⟩]
    have h16 :
        (cose_checked_write_cbor_head_typed
          (cose_checked_put_u8_typed (cose_checked_put_u8_typed
            (cose_checked_write_cbor_head_typed
              (cose_checked_put_u8_typed (cose_checked_put_u8_typed
                (cose_checked_write_cbor_head_typed
                  (cose_checked_put_u8_typed (cose_checked_put_u8_typed
                    (cose_checked_write_mac0_prot_typed
                      (cose_checked_put_u8_typed
                        (cose_checked_put_u8_typed (List.replicate 16 0 ++ List.replicate 32 0) 0 209)
                        1 132)
                      2 5)
                    6 161) 7 4)
                  8 2 2)
                9 1) (9 + 1) 2)
              11 2 2)
            12 104) (12 + 1) 105)
          14 2 32) =
        [209, 132, 67, 161, 1, 5, 161, 4, 66, 1, 2, 66, 104, 105, 88, 32] ++ List.replicate 32 0 := by
      unfold cose_checked_write_cbor_head_typed cose_checked_write_mac0_prot_typed; dsimp only
      simp only [show (2 : Int) < 24 ↔ True by decide, show (32 : Int) < 24 ↔ False by decide,
                 show (32 : Int) < 256 ↔ True by decide, dite_true, dite_false]
      repeat rw [put_u8_append_left _ (List.replicate 32 0) _ _ (by omega)
                   (by simp only [u8_len_put, show aU8VecLenTyped (List.replicate 16 0) = 16 by decide]; omega)
                   (by omega) (by omega)]
      apply congrArg (· ++ List.replicate 32 0)
      repeat rw [put_u8_eq_set _ _ _ (by omega)
                   (by simp only [u8_len_put, aU8VecLenTyped, List.length_set, List.length_replicate, Int.ofNat_eq_natCast]; omega)
                   (by omega) (by omega)]
      simp +ground
    rw [h16]
  have henc : cose_checked_cose_encode_mac0_into_typed
      true 5 [1, 2] 0 2 false [104, 105] 0 2 mac32 0 32 (List.replicate 48 0) 0 =
      [209, 132, 67, 161, 1, 5, 161, 4, 66, 1, 2, 66, 104, 105, 88, 32] ++ mac32 := by
    rw [show List.replicate 48 (0 : Int) = List.replicate 16 0 ++ List.replicate 32 0 by decide, hpre]
    exact copy_u8_span_const_tail 32 [209, 132, 67, 161, 1, 5, 161, 4, 66, 1, 2, 66, 104, 105, 88, 32]
      205 (by omega) (by omega) mac32 0 (fun j hj => by
        unfold mac32
        simpa only [Int.zero_add] using u8_ref_replicate 32 205 (by omega) (by omega) j hj)
  rw [henc]
  refine ⟨hsz, ?_⟩
  simp +ground [mac32, aU8VecLenTyped, aU8VecRefTyped, aU8Wrap,
    aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped,
    cose_checked_cose_alg_bit_typed, cose_checked_alg_to_idx_typed, cose_checked_idx_to_alg_typed,
    cose_checked_cose_alg_sig_len_ok_p_typed, cose_checked_cbor_head_next_typed,
    cose_checked_validate_kid_val_typed, cose_checked_bytes_cmp_loop_typed,
    cose_checked_parse_hdr_key_end_typed, cose_checked_parse_prot_step_typed,
    cose_checked_parse_prot_loop_typed, cose_checked_validate_prot_bucket_typed,
    cose_checked_headers_disjoint_loop_typed, cose_checked_headers_disjoint_p_typed,
    cose_checked_parse_unprot_step_typed, cose_checked_parse_unprot_loop_typed,
    cose_checked_validate_unprot_bucket_typed, cose_checked_cwt_map_loop_typed,
    cose_checked_validate_cwt_payload_typed, cose_checked_finish_pay_and_sig_typed,
    cose_checked_validate_cose_body_typed, cose_checked_validate_cose_into_typed]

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
#print axioms cose_float16_canon_nan_rejects_neg_nan
#print axioms cose_unprot_alg_and_crit_forbidden
#print axioms cose_prot_crit_forbidden_without_flag
#print axioms cose_encode_sig_mac_error_leaves_dst_untouched
#print axioms cose_encode_total_16m_wire_cap
#print axioms cose_encode_sign1_error_leaves_dst_untouched
#print axioms cose_encode_mac0_error_leaves_dst_untouched
#print axioms witness_valid_es256_sign1
#print axioms witness_valid_eddsa_sign1
#print axioms witness_valid_hmac256_mac0
#print axioms witness_valid_cwt_claims_map
#print axioms witness_float16_nan_0xfe00_rejected
#print axioms witness_cve_header_shadowing_and_unprot_alg
#print axioms witness_cve_alg_confusion_and_bad_sig_len
#print axioms witness_cve_forbidden_crit_and_detached_payload
#print axioms witness_encode_sig_structure_roundtrip
#print axioms witness_encode_mac_structure_roundtrip
#print axioms witness_encode_sign1_roundtrip
#print axioms witness_encode_mac0_roundtrip

end CoseCheckedProof
