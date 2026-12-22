-- @alien-proof: extracted
/-
  ElfCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/elf_checked.aln` (System V gABI ELF64 Anti-CVE Executable &
  Shared-Object Loader Validator and Canonical Checked Encoders), extracted mechanically
  into `ElfCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import ElfCheckedExtracted

namespace ElfCheckedProof
open AlienPrelude ElfCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Core Vector, Buffer, Metadata & Arithmetic Helpers -/

private theorem i64Len_set (xs : List Int) (i v : Int) :
    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by
  unfold aI64VecLenTyped aI64VecSetTyped
  dsimp only
  repeat (first | rfl | split | simp)

private theorem i64Ref_set_same (xs : List Int) (i v : Int) (hi0 : 0 ≤ i)
    (hi1 : i < aI64VecLenTyped xs) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) i = v := by
  rw [show aI64VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aI64VecRefTyped aI64VecSetTyped
  have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]

private theorem i64Ref_set_ne (xs : List Int) (i j v : Int)
    (hi0 : 0 ≤ i) (hj0 : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) j = aI64VecRefTyped xs j := by
  unfold aI64VecRefTyped aI64VecSetTyped
  simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
             List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]

private theorem put_i64_len (m : List Int) (i v : Int) :
    aI64VecLenTyped (elf_checked_put_i64_typed m i v) = aI64VecLenTyped m := by
  unfold elf_checked_put_i64_typed
  split
  · exact i64Len_set m i v
  · rfl

private theorem put_i64_ref_same (m : List Int) (i v : Int)
    (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped m) :
    aI64VecRefTyped (elf_checked_put_i64_typed m i v) i = v := by
  unfold elf_checked_put_i64_typed
  have hc : ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped m))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hc, ↓reduceDIte]
  exact i64Ref_set_same m i v h0 h1

private theorem put_i64_ref_ne (m : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (elf_checked_put_i64_typed m i v) j = aI64VecRefTyped m j := by
  unfold elf_checked_put_i64_typed
  split
  · rename_i h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne m i j v (by omega) hj hne
  · rfl

private theorem meta_write_lo_len (m : List Int) (s0 s1 s2 s3 s4 s5 s6 : Int) :
    aI64VecLenTyped (elf_checked_meta_write_lo_typed m s0 s1 s2 s3 s4 s5 s6) =
      aI64VecLenTyped m := by
  unfold elf_checked_meta_write_lo_typed
  split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_write_hi_len (m : List Int) (s7 s8 s9 s10 s11 s12 s13 : Int) :
    aI64VecLenTyped (elf_checked_meta_write_hi_typed m s7 s8 s9 s10 s11 s12 s13) =
      aI64VecLenTyped m := by
  unfold elf_checked_meta_write_hi_typed
  split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_fail_len (m : List Int) (err : Int) :
    aI64VecLenTyped (elf_checked_meta_fail_typed m err) = aI64VecLenTyped m := by
  unfold elf_checked_meta_fail_typed
  rw [meta_write_hi_len, meta_write_lo_len]

private theorem get_u8_in_byte_range (buf : List Int) (i : Int) :
    0 ≤ elf_checked_get_u8_typed buf i ∧ elf_checked_get_u8_typed buf i ≤ 255 := by
  unfold elf_checked_get_u8_typed
  split
  · rename_i h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    unfold aU8VecRefTyped aU8Wrap
    simp only [show ¬ (i < 0) by omega, ↓reduceIte]
    omega
  · omega

/-! ## Section 2: Universal 61-Bit Safe u64 Reader, Pow2, Flags & Zero-Stale-Slot Hygiene -/

/-- Universal 61-bit non-overflow rejection: `elf64-read-u64-safe` returns `-1` whenever
    the most-significant byte has any of its top 4 bits set (`top >= 16`, i.e. value `>= 2^60`),
    or when the 8-byte span `[pos..end)` is out of bounds. -/
theorem elf64_read_u64_safe_overflow_neg1 (buf : List Int) (pos end_ : Int) (be : Bool)
    (h : pos < 0 ∨ end_ < 0 ∨ pos > end_ ∨ end_ > aU8VecLenTyped buf ∨ end_ - pos < 8 ∨
         elf_checked_get_u8_typed buf (if be then pos else pos + 7) ≥ 16) :
    elf_checked_elf64_read_u64_safe_typed buf pos end_ be = -1 := by
  unfold elf_checked_elf64_read_u64_safe_typed
  split
  · rfl
  · rename_i hnb
    simp only [Bool.or_eq_true, decide_eq_true_eq] at hnb
    have htop : elf_checked_get_u8_typed buf (if be then pos else pos + 7) ≥ 16 := by
      rcases h with h | h | h | h | h | h <;> first | exact h | exfalso; exact hnb (by omega)
    unfold elf_checked_read_u64_at_typed
    dsimp only
    have hcond : (if _h : be = true then pos else pos + 7) = (if be then pos else pos + 7) := by
      cases be <;> rfl
    rw [hcond]
    simp only [htop, ↓reduceDIte]

/-- Universal 61-bit fixnum range guarantee: for any byte buffer, valid 8-byte span `[pos..end)`,
    and top byte `< 16`, `elf64-read-u64-safe` returns a non-negative value strictly within
    Alien's signed 61-bit fixnum ceiling `2^60 - 1`. -/
theorem elf64_read_u64_safe_in_fixnum61_range (buf : List Int) (pos end_ : Int) (be : Bool)
    (hp0 : 0 ≤ pos) (hpe : pos + 8 ≤ end_) (hend : end_ ≤ aU8VecLenTyped buf)
    (htop : elf_checked_get_u8_typed buf (if be then pos else pos + 7) < 16) :
    0 ≤ elf_checked_elf64_read_u64_safe_typed buf pos end_ be ∧
      elf_checked_elf64_read_u64_safe_typed buf pos end_ be ≤ 1152921504606846975 := by
  unfold elf_checked_elf64_read_u64_safe_typed
  have hnb : ¬ (((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
                 (decide (end_ > aU8VecLenTyped buf))) || (decide (end_ - pos < 8))) = true := by
    simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
  simp only [hnb, ↓reduceDIte]
  unfold elf_checked_read_u64_at_typed
  have h0 := get_u8_in_byte_range buf pos
  have h1 := get_u8_in_byte_range buf (pos + 1)
  have h2 := get_u8_in_byte_range buf (pos + 2)
  have h3 := get_u8_in_byte_range buf (pos + 3)
  have h4 := get_u8_in_byte_range buf (pos + 4)
  have h5 := get_u8_in_byte_range buf (pos + 5)
  have h6 := get_u8_in_byte_range buf (pos + 6)
  have h7 := get_u8_in_byte_range buf (pos + 7)
  cases be
  · simp only [Bool.false_eq_true, ↓reduceIte] at htop
    dsimp only
    simp only [Bool.false_eq_true, ↓reduceDIte,
               show ¬ (elf_checked_get_u8_typed buf (pos + 7) ≥ 16) by omega]
    omega
  · simp only [↓reduceIte] at htop
    dsimp only
    simp only [Bool.false_eq_true, ↓reduceDIte,
               show ¬ (elf_checked_get_u8_typed buf pos ≥ 16) by omega]
    omega

private theorem pow2_loop_sound (rem : Nat) : ∀ x : Int,
    elf_checked_pow2_loop_typed x (rem : Int) (Int.natCast_nonneg rem) = true →
      ∃ k : Nat, k ≤ rem ∧ x = (2 : Int) ^ k := by
  induction rem with
  | zero =>
    intro x h
    unfold elf_checked_pow2_loop_typed at h
    split at h
    · exact ⟨0, Nat.le_refl 0, by omega⟩
    · simp at h
  | succ r ih =>
    intro x h
    unfold elf_checked_pow2_loop_typed at h
    split at h
    · exact ⟨0, Nat.zero_le _, by omega⟩
    · rename_i hne1
      have hpos : ¬ ((r + 1 : Nat) : Int) ≤ 0 := by omega
      simp only [hpos, ↓reduceDIte] at h
      split at h
      · contradiction
      · rename_i heven
        simp only [Bool.not_eq_true', decide_eq_true_eq, Int.fmod_eq_emod] at heven
        have hmod : x % 2 = 0 := by
          have h02 : (0 : Int) ≤ 2 := by omega
          simp [h02] at heven; exact heven
        have hstep : ((r + 1 : Nat) : Int) - 1 = (r : Int) := by omega
        have h' : elf_checked_pow2_loop_typed (Int.fdiv x 2) (r : Int) (Int.natCast_nonneg r) = true := by
          simpa [hstep] using h
        rcases ih (Int.fdiv x 2) h' with ⟨k, hkr, hxk⟩
        refine ⟨k + 1, Nat.succ_le_succ hkr, ?_⟩
        have hdiv : Int.fdiv x 2 = x / 2 := by
          rw [Int.fdiv_eq_ediv]; simp
        rw [hdiv] at hxk
        have h2 : x = 2 * (x / 2) := by omega
        rw [h2, hxk, Int.pow_succ]; omega

private theorem pow2_loop_complete (k : Nat) : ∀ rem : Nat, k ≤ rem →
    elf_checked_pow2_loop_typed ((2 : Int) ^ k) (rem : Int) (Int.natCast_nonneg rem) = true := by
  induction k with
  | zero =>
    intro rem _
    unfold elf_checked_pow2_loop_typed
    simp
  | succ k ih =>
    intro rem hkr
    cases rem with
    | zero => omega
    | succ r =>
      unfold elf_checked_pow2_loop_typed
      have h2k_pos : (2 : Int) ^ k ≥ 1 := by
        clear ih hkr; induction k with
        | zero => simp
        | succ m ihm => rw [Int.pow_succ]; omega
      have hne1 : (2 : Int) ^ (k + 1) ≠ 1 := by rw [Int.pow_succ]; omega
      have hpos : ¬ ((r + 1 : Nat) : Int) ≤ 0 := by omega
      have heven : Int.fmod ((2 : Int) ^ (k + 1)) 2 = 0 := by
        rw [Int.fmod_eq_emod, Int.pow_succ]; omega
      have hdiv : Int.fdiv ((2 : Int) ^ (k + 1)) 2 = (2 : Int) ^ k := by
        rw [Int.fdiv_eq_ediv, Int.pow_succ]; omega
      have hstep : ((r + 1 : Nat) : Int) - 1 = (r : Int) := by omega
      simp only [hne1, hpos, heven, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, hdiv]
      simpa [hstep] using ih r (Nat.le_of_succ_le_succ hkr)

/-- Universal exact power-of-two characterization: `elf64-pow2?` returns `true` if and only if
    `x = 2^k` for some natural `k < 60` (every power of two within Alien's 61-bit fixnum range). -/
theorem elf64_pow2_iff_exact_pow2 (x : Int) :
    elf_checked_elf64_pow2_p_typed x = true ↔ ∃ k : Nat, k < 60 ∧ x = (2 : Int) ^ k := by
  unfold elf_checked_elf64_pow2_p_typed elf_checked_max_fixnum_typed
  constructor
  · intro h
    by_cases hle0 : x ≤ 0
    · simp [hle0] at h
    · by_cases hgt : x > 1152921504606846975
      · simp [hle0, hgt] at h
      · simp only [hle0, hgt, decide_false, Bool.false_eq_true, ↓reduceDIte] at h
        by_cases hfast : (decide (x = 1) || decide (x = 4096) || decide (x = 65536)) = true
        · simp only [Bool.or_eq_true, decide_eq_true_eq] at hfast
          rcases hfast with (rfl | rfl) | rfl
          · exact ⟨0, by omega, by decide⟩
          · exact ⟨12, by omega, by decide⟩
          · exact ⟨16, by omega, by decide⟩
        · simp only [hfast, ↓reduceDIte] at h
          rcases pow2_loop_sound 60 x h with ⟨k, _, rfl⟩
          have hklt : k < 60 := by
            by_cases hge : k < 60
            · exact hge
            · exfalso
              have h60 : 60 ≤ k := by omega
              have hpow : (2 : Int) ^ 60 ≤ (2 : Int) ^ k := by
                clear hle0 hgt hfast h hge
                induction h60 with
                | refl => exact Int.le_refl _
                | step _ ih => rw [Int.pow_succ]; omega
              have h60val : (2 : Int) ^ 60 = 1152921504606846976 := by decide
              omega
          exact ⟨k, hklt, rfl⟩
  · rintro ⟨k, hk, rfl⟩
    have hpow_pos : ∀ n : Nat, (2 : Int) ^ n ≥ 1 := by
      intro n; induction n with
      | zero => simp
      | succ m ihm => rw [Int.pow_succ]; omega
    have hpos : (2 : Int) ^ k ≥ 1 := hpow_pos k
    have hmax : (2 : Int) ^ k ≤ 1152921504606846975 := by
      have hle59 : k ≤ 59 := by omega
      have hmono : ∀ a b : Nat, a ≤ b → (2 : Int) ^ a ≤ (2 : Int) ^ b := by
        intro a b hab
        induction hab with
        | refl => exact Int.le_refl _
        | step _ ih =>
          have := hpow_pos a
          rw [Int.pow_succ]; omega
      have h59 : (2 : Int) ^ 59 = 576460752303423488 := by decide
      have := hmono k 59 hle59
      omega
    simp only [show ¬ ((2 : Int) ^ k ≤ 0) by omega,
               show ¬ ((2 : Int) ^ k > 1152921504606846975) by omega,
               decide_false, Bool.false_eq_true, ↓reduceDIte]
    split
    · rfl
    · exact pow2_loop_complete k 60 (by omega)

/-- Universal flags-range enforcement: any `flags` outside `0..15` (`flags < 0` or `flags > 15`)
    is rejected immediately with exact error `-1` by `elf64-validate`. -/
theorem elf64_flags_out_of_range_rejects (buf : List Int) (pos n flags maxP maxS : Int)
    (hbad : flags < 0 ∨ flags > 15) :
    elf_checked_elf64_validate_typed buf pos n flags maxP maxS = -1 := by
  unfold elf_checked_elf64_validate_typed elf_checked_elf64_flags_valid_p_typed
  have hf : (!((decide (flags ≥ 0)) && (decide (flags ≤ 15)))) = true := by
    simp only [Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
  by_cases hc : (!elf_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true
  · simp only [hc, ↓reduceDIte]
  · simp only [hc, hf, Bool.false_eq_true, ↓reduceDIte]

/-- Universal `meta-fail` zero-stale-slot hygiene: for any 14-slot (or larger) metadata vector `m`,
    `meta-fail m err` writes `err` to slot 0 (`elf64-meta-rc`) and clears every metadata slot
    `1..13` to `-1`, preventing stale fields from leaking across reused metadata buffers. -/
theorem elf64_meta_fail_zero_stale_slots (m : List Int) (err : Int)
    (hm : 14 ≤ aI64VecLenTyped m) :
    elf_checked_elf64_meta_rc_typed (elf_checked_meta_fail_typed m err) = err ∧
      (∀ slot : Int, 1 ≤ slot → slot ≤ 13 →
        elf_checked_get_i64_typed (elf_checked_meta_fail_typed m err) slot = -1) := by
  have hlen : aI64VecLenTyped (elf_checked_meta_fail_typed m err) = aI64VecLenTyped m :=
    meta_fail_len m err
  have hlo_len : aI64VecLenTyped (elf_checked_meta_write_lo_typed m err (-1) (-1) (-1) (-1) (-1) (-1)) =
      aI64VecLenTyped m := meta_write_lo_len m err (-1) (-1) (-1) (-1) (-1) (-1)
  have hnotlt : ¬ (aI64VecLenTyped m < 14) := by omega
  constructor
  · unfold elf_checked_elf64_meta_rc_typed elf_checked_get_i64_typed
    rw [hlen]
    simp only [hnotlt, ↓reduceDIte,
               show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped m))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
    unfold elf_checked_meta_fail_typed elf_checked_meta_write_hi_typed
    rw [hlo_len]
    simp only [hnotlt, ↓reduceDIte]
    repeat (rw [put_i64_ref_ne _ _ 0 _ (by omega) (by omega)])
    unfold elf_checked_meta_write_lo_typed
    simp only [hnotlt, ↓reduceDIte]
    repeat (rw [put_i64_ref_ne _ _ 0 _ (by omega) (by omega)])
    exact put_i64_ref_same m 0 err (by omega) (by omega)
  · intro slot hs1 hs13
    unfold elf_checked_get_i64_typed
    rw [hlen]
    simp only [show ((decide (slot ≥ 0)) && (decide (slot < aI64VecLenTyped m))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    unfold elf_checked_meta_fail_typed elf_checked_meta_write_hi_typed
    rw [hlo_len]
    simp only [hnotlt, ↓reduceDIte]
    have hcases : slot = 1 ∨ slot = 2 ∨ slot = 3 ∨ slot = 4 ∨ slot = 5 ∨ slot = 6 ∨
                  slot = 7 ∨ slot = 8 ∨ slot = 9 ∨ slot = 10 ∨ slot = 11 ∨ slot = 12 ∨ slot = 13 := by
      omega
    rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
    · repeat (rw [put_i64_ref_ne _ _ 1 _ (by omega) (by omega)])
      unfold elf_checked_meta_write_lo_typed; simp only [hnotlt, ↓reduceDIte]
      repeat (rw [put_i64_ref_ne _ _ 1 _ (by omega) (by omega)])
      exact put_i64_ref_same _ 1 (-1) (by omega) (by simp only [put_i64_len]; omega)
    · repeat (rw [put_i64_ref_ne _ _ 2 _ (by omega) (by omega)])
      unfold elf_checked_meta_write_lo_typed; simp only [hnotlt, ↓reduceDIte]
      repeat (rw [put_i64_ref_ne _ _ 2 _ (by omega) (by omega)])
      exact put_i64_ref_same _ 2 (-1) (by omega) (by simp only [put_i64_len]; omega)
    · repeat (rw [put_i64_ref_ne _ _ 3 _ (by omega) (by omega)])
      unfold elf_checked_meta_write_lo_typed; simp only [hnotlt, ↓reduceDIte]
      repeat (rw [put_i64_ref_ne _ _ 3 _ (by omega) (by omega)])
      exact put_i64_ref_same _ 3 (-1) (by omega) (by simp only [put_i64_len]; omega)
    · repeat (rw [put_i64_ref_ne _ _ 4 _ (by omega) (by omega)])
      unfold elf_checked_meta_write_lo_typed; simp only [hnotlt, ↓reduceDIte]
      repeat (rw [put_i64_ref_ne _ _ 4 _ (by omega) (by omega)])
      exact put_i64_ref_same _ 4 (-1) (by omega) (by simp only [put_i64_len]; omega)
    · repeat (rw [put_i64_ref_ne _ _ 5 _ (by omega) (by omega)])
      unfold elf_checked_meta_write_lo_typed; simp only [hnotlt, ↓reduceDIte]
      repeat (rw [put_i64_ref_ne _ _ 5 _ (by omega) (by omega)])
      exact put_i64_ref_same _ 5 (-1) (by omega) (by simp only [put_i64_len]; omega)
    · repeat (rw [put_i64_ref_ne _ _ 6 _ (by omega) (by omega)])
      unfold elf_checked_meta_write_lo_typed; simp only [hnotlt, ↓reduceDIte]
      exact put_i64_ref_same _ 6 (-1) (by omega) (by simp only [put_i64_len]; omega)
    · repeat (rw [put_i64_ref_ne _ _ 7 _ (by omega) (by omega)])
      exact put_i64_ref_same _ 7 (-1) (by omega) (by simp only [put_i64_len, hlo_len]; omega)
    · repeat (rw [put_i64_ref_ne _ _ 8 _ (by omega) (by omega)])
      exact put_i64_ref_same _ 8 (-1) (by omega) (by simp only [put_i64_len, hlo_len]; omega)
    · repeat (rw [put_i64_ref_ne _ _ 9 _ (by omega) (by omega)])
      exact put_i64_ref_same _ 9 (-1) (by omega) (by simp only [put_i64_len, hlo_len]; omega)
    · repeat (rw [put_i64_ref_ne _ _ 10 _ (by omega) (by omega)])
      exact put_i64_ref_same _ 10 (-1) (by omega) (by simp only [put_i64_len, hlo_len]; omega)
    · repeat (rw [put_i64_ref_ne _ _ 11 _ (by omega) (by omega)])
      exact put_i64_ref_same _ 11 (-1) (by omega) (by simp only [put_i64_len, hlo_len]; omega)
    · repeat (rw [put_i64_ref_ne _ _ 12 _ (by omega) (by omega)])
      exact put_i64_ref_same _ 12 (-1) (by omega) (by simp only [put_i64_len, hlo_len]; omega)
    · exact put_i64_ref_same _ 13 (-1) (by omega) (by simp only [put_i64_len, hlo_len]; omega)

/-! ## Section 3: Universal Security Invariants (W+X, GNU_STACK, Pairwise PT_LOAD Non-Overlap, Bounds & USER-VA) -/

private theorem dite_neg_or {P : Prop} [Decidable P] {a b target : Int}
    (ha : a < 0) (hb : b ≥ 0 → b = target) :
    (if _h : P then a else b) ≥ 0 → (if _h : P then a else b) = target := by
  by_cases h : P
  · simp only [h, ↓reduceDIte]; omega
  · simp only [h, ↓reduceDIte]; exact hb

/-- Universal W+X impossibility on `PT_LOAD`: when `FLAG-ALLOW-WX` (bit 1) is clear and both
    `PF_W` (bit 2) and `PF_X` (bit 1) are set on `p_flags`, `validate-pt-load` rejects with `-7`
    (assuming file/memsz/USER-VA bounds hold) and can never return `0`. -/
theorem elf64_pt_load_wx_impossible
    (n flags p_flags p_offset p_vaddr p_filesz p_memsz p_align vaddr_end load_cnt max_va : Int)
    (hno_wx : elf_checked_bit_set_p_typed flags 1 = false)
    (hw : elf_checked_bit_set_p_typed p_flags 2 = true)
    (hx : elf_checked_bit_set_p_typed p_flags 1 = true) :
    elf_checked_validate_pt_load_typed n flags p_flags p_offset p_vaddr p_filesz p_memsz
      p_align vaddr_end load_cnt max_va ≠ 0 ∧
    (p_filesz ≤ p_memsz → p_memsz ≠ 0 → p_offset ≤ n → p_filesz ≤ n - p_offset →
      (elf_checked_bit_set_p_typed flags 4 = true → vaddr_end ≤ 140737488355328) →
      elf_checked_validate_pt_load_typed n flags p_flags p_offset p_vaddr p_filesz p_memsz
        p_align vaddr_end load_cnt max_va = -7) := by
  have hwx : elf_checked_wx_forbidden_p_typed p_flags flags = true := by
    unfold elf_checked_wx_forbidden_p_typed
    simp only [hno_wx, Bool.not_false, hw, hx, ↓reduceDIte]
  have h7 : (if _h : p_flags > 7 then true else elf_checked_wx_forbidden_p_typed p_flags flags) = true := by
    by_cases hpf : p_flags > 7 <;> simp only [hpf, hwx, ↓reduceDIte]
  unfold elf_checked_validate_pt_load_typed elf_checked_user_va_limit_typed
  constructor
  · by_cases h6 : (if _h : p_filesz > p_memsz then true
                   else if _h : p_memsz = 0 then true
                   else if _h : p_offset > n then true
                   else if _h : p_filesz > n - p_offset then true
                   else if _h : elf_checked_bit_set_p_typed flags 4 = true then
                     decide (vaddr_end > 140737488355328)
                   else false) = true
    · simp only [h6, ↓reduceDIte]; omega
    · simp only [h6, h7, Bool.false_eq_true, ↓reduceDIte]; omega
  · intro h1 h2 h3 h4 h5
    have hnb : ¬ (if _h : p_filesz > p_memsz then true
                  else if _h : p_memsz = 0 then true
                  else if _h : p_offset > n then true
                  else if _h : p_filesz > n - p_offset then true
                  else if _h : elf_checked_bit_set_p_typed flags 4 = true then
                    decide (vaddr_end > 140737488355328)
                  else false) = true := by
      simp only [show ¬ (p_filesz > p_memsz) by omega, show ¬ (p_memsz = 0) by omega,
                 show ¬ (p_offset > n) by omega, show ¬ (p_filesz > n - p_offset) by omega,
                 ↓reduceDIte]
      by_cases hu : elf_checked_bit_set_p_typed flags 4 = true
      · simp only [hu, ↓reduceDIte, decide_eq_true_eq]; have := h5 hu; omega
      · simp only [hu, ↓reduceDIte, Bool.false_eq_true, not_false_eq_true]
    simp only [hnb, h7, Bool.false_eq_true, ↓reduceDIte]

/-- Universal executable `PT_GNU_STACK` impossibility: when `FLAG-ALLOW-WX` (bit 1) is clear
    and `PF_X` (bit 1) is set on a `PT_GNU_STACK` (`0x6474e551 = 1685382481`) header,
    `validate-other-phdr` unconditionally returns exact error `-7`. -/
theorem elf64_gnu_stack_exec_impossible
    (buf : List Int) (pos n flags e_phoff e_phnum seg_flags p_flags p_offset p_filesz p_memsz p_align : Int)
    (hno_wx : elf_checked_bit_set_p_typed flags 1 = false)
    (hx : elf_checked_bit_set_p_typed p_flags 1 = true) :
    elf_checked_validate_other_phdr_typed buf pos n flags e_phoff e_phnum seg_flags
      1685382481 p_flags p_offset p_filesz p_memsz p_align = -7 := by
  unfold elf_checked_validate_other_phdr_typed
  simp only [show (1685382481 : Int) ≠ 3 by omega,
             show (1685382481 : Int) ≠ 7 by omega,
             show (1685382481 : Int) ≠ 6 by omega,
             ↓reduceDIte]
  by_cases hpf : p_flags > 7
  · simp only [hpf, ↓reduceDIte]
  · simp only [hpf, hno_wx, Bool.not_false, hx, ↓reduceDIte]

/-- Universal W+X impossibility on `PT_GNU_RELRO` (`0x6474e552 = 1685382482`): when
    `FLAG-ALLOW-WX` is clear and both `PF_W` and `PF_X` are set, `validate-other-phdr`
    can never return `0` and returns `-7` whenever file/memsz bounds hold. -/
theorem elf64_gnu_relro_wx_impossible
    (buf : List Int) (pos n flags e_phoff e_phnum seg_flags p_flags p_offset p_filesz p_memsz p_align : Int)
    (hno_wx : elf_checked_bit_set_p_typed flags 1 = false)
    (hw : elf_checked_bit_set_p_typed p_flags 2 = true)
    (hx : elf_checked_bit_set_p_typed p_flags 1 = true) :
    elf_checked_validate_other_phdr_typed buf pos n flags e_phoff e_phnum seg_flags
      1685382482 p_flags p_offset p_filesz p_memsz p_align ≠ 0 ∧
    (p_filesz ≤ p_memsz → p_offset ≤ n → p_filesz ≤ n - p_offset →
      elf_checked_validate_other_phdr_typed buf pos n flags e_phoff e_phnum seg_flags
        1685382482 p_flags p_offset p_filesz p_memsz p_align = -7) := by
  have hwx : elf_checked_wx_forbidden_p_typed p_flags flags = true := by
    unfold elf_checked_wx_forbidden_p_typed
    simp only [hno_wx, Bool.not_false, hw, hx, ↓reduceDIte]
  unfold elf_checked_validate_other_phdr_typed
  simp only [show (1685382482 : Int) ≠ 3 by omega,
             show (1685382482 : Int) ≠ 7 by omega,
             show (1685382482 : Int) ≠ 6 by omega,
             show (1685382482 : Int) ≠ 1685382481 by omega,
             ↓reduceDIte]
  constructor
  · by_cases h6 : (((decide (p_filesz > p_memsz)) || (decide (p_offset > n))) ||
                   (decide (p_filesz > n - p_offset))) = true
    · simp only [h6, ↓reduceDIte]; omega
    · simp only [h6, hwx, Bool.false_eq_true, ↓reduceDIte]; omega
  · intro h1 h2 h3
    have hnb : ¬ (((decide (p_filesz > p_memsz)) || (decide (p_offset > n))) ||
                  (decide (p_filesz > n - p_offset))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hnb, hwx, Bool.false_eq_true, ↓reduceDIte]

/-- Universal O(P) single-pass ascending invariant implies universal pairwise `PT_LOAD`
    non-overlap: if every `PT_LOAD` segment `k` has positive memory span (`vaddr k < vend k`,
    enforced by `p_memsz > 0`) and each consecutive pair satisfies `vend k ≤ vaddr (k + 1)`
    (enforced in O(1) per PHDR by `prev_max_va <= cur_vaddr`), then EVERY pair `i < j` is
    strictly non-overlapping (`vend i ≤ vaddr j`). -/
theorem elf64_ascending_pt_load_pairwise_disjoint
    (count : Nat) (vaddr vend : Nat → Int)
    (hpos : ∀ k, k < count → vaddr k < vend k)
    (hadj : ∀ k, k + 1 < count → vend k ≤ vaddr (k + 1)) :
    ∀ i j, i < j → j < count → vend i ≤ vaddr j := by
  intro i j hij hj
  induction j with
  | zero => omega
  | succ m ih =>
    by_cases hEq : i = m
    · subst hEq
      exact hadj i hj
    · have him : i < m := by omega
      have h1 : vend i ≤ vaddr m := ih him (by omega)
      have h2 : vaddr m < vend m := hpos m (by omega)
      have h3 : vend m ≤ vaddr (m + 1) := hadj m hj
      omega

/-- Universal `PT_LOAD` acceptance invariants: whenever `validate-pt-load` returns `0`,
    all of the following hold simultaneously: `p_filesz <= p_memsz`, `p_memsz != 0`,
    file-bounds containment (`p_offset <= n` and `p_filesz <= n - p_offset`),
    `FLAG-USER-VA` (`vaddr_end <= 2^47`), `p_flags <= 7`, no forbidden W+X,
    valid `p_align` congruence, and ascending non-overlap (`load_cnt > 0 -> max_va <= p_vaddr`). -/
theorem elf64_pt_load_ok_implies_invariants
    (n flags p_flags p_offset p_vaddr p_filesz p_memsz p_align vaddr_end load_cnt max_va : Int)
    (hok : elf_checked_validate_pt_load_typed n flags p_flags p_offset p_vaddr p_filesz p_memsz
             p_align vaddr_end load_cnt max_va = 0) :
    p_filesz ≤ p_memsz ∧ p_memsz ≠ 0 ∧ p_offset ≤ n ∧ p_filesz ≤ n - p_offset ∧
    (elf_checked_bit_set_p_typed flags 4 = true → vaddr_end ≤ 140737488355328) ∧
    p_flags ≤ 7 ∧ elf_checked_wx_forbidden_p_typed p_flags flags = false ∧
    elf_checked_load_align_ok_p_typed p_vaddr p_offset p_align = true ∧
    (load_cnt > 0 → max_va ≤ p_vaddr) := by
  unfold elf_checked_validate_pt_load_typed elf_checked_user_va_limit_typed at hok
  by_cases h6 : (if _h : p_filesz > p_memsz then true
                 else if _h : p_memsz = 0 then true
                 else if _h : p_offset > n then true
                 else if _h : p_filesz > n - p_offset then true
                 else if _h : elf_checked_bit_set_p_typed flags 4 = true then
                   decide (vaddr_end > 140737488355328)
                 else false) = true
  · simp only [h6, ↓reduceDIte] at hok; omega
  · simp only [h6, Bool.false_eq_true, ↓reduceDIte] at hok
    by_cases h7 : (if _h : p_flags > 7 then true else elf_checked_wx_forbidden_p_typed p_flags flags) = true
    · simp only [h7, ↓reduceDIte] at hok; omega
    · simp only [h7, Bool.false_eq_true, ↓reduceDIte] at hok
      by_cases h8 : (!elf_checked_load_align_ok_p_typed p_vaddr p_offset p_align) = true
      · simp only [h8, ↓reduceDIte] at hok; omega
      · simp only [h8, Bool.false_eq_true, ↓reduceDIte] at hok
        by_cases h9 : ((decide (load_cnt > 0)) && (decide (p_vaddr < max_va))) = true
        · simp only [h9, ↓reduceDIte] at hok; omega
        · have hfm : p_filesz ≤ p_memsz := by
            by_cases hlt : p_filesz > p_memsz
            · simp only [hlt, ↓reduceDIte] at h6; exact absurd trivial h6
            · omega
          have hmz : p_memsz ≠ 0 := by
            intro h0
            have h1 : ¬ (p_filesz > p_memsz) := by omega
            simp only [h1, ↓reduceDIte] at h6
            simp only [h0, ↓reduceDIte] at h6
            exact h6 trivial
          have hoff : p_offset ≤ n := by
            by_cases hlt : p_offset > n
            · simp only [show ¬ (p_filesz > p_memsz) by omega, show ¬ (p_memsz = 0) by omega,
                         hlt, ↓reduceDIte] at h6
              exact absurd trivial h6
            · omega
          have hfs : p_filesz ≤ n - p_offset := by
            by_cases hlt : p_filesz > n - p_offset
            · simp only [show ¬ (p_filesz > p_memsz) by omega, show ¬ (p_memsz = 0) by omega,
                         show ¬ (p_offset > n) by omega, hlt, ↓reduceDIte] at h6
              exact absurd trivial h6
            · omega
          have huva : elf_checked_bit_set_p_typed flags 4 = true → vaddr_end ≤ 140737488355328 := by
            intro h4
            simp only [show ¬ (p_filesz > p_memsz) by omega, show ¬ (p_memsz = 0) by omega,
                       show ¬ (p_offset > n) by omega, show ¬ (p_filesz > n - p_offset) by omega,
                       h4, ↓reduceDIte, decide_eq_true_eq] at h6
            omega
          have hpf : p_flags ≤ 7 := by
            by_cases hlt : p_flags > 7
            · simp only [hlt, ↓reduceDIte] at h7; exact absurd trivial h7
            · omega
          have hwx : elf_checked_wx_forbidden_p_typed p_flags flags = false := by
            simp only [show ¬ (p_flags > 7) by omega, ↓reduceDIte] at h7
            cases hval : elf_checked_wx_forbidden_p_typed p_flags flags
            · rfl
            · exact absurd hval h7
          have hal : elf_checked_load_align_ok_p_typed p_vaddr p_offset p_align = true := by
            cases hval : elf_checked_load_align_ok_p_typed p_vaddr p_offset p_align
            · simp only [hval, Bool.not_false] at h8; exact absurd trivial h8
            · rfl
          have hord : load_cnt > 0 → max_va ≤ p_vaddr := by
            intro hlc
            simp only [Bool.and_eq_true, decide_eq_true_eq] at h9
            omega
          exact ⟨hfm, hmz, hoff, hfs, huva, hpf, hwx, hal, hord⟩

/-- Universal `PT_LOAD` bounds / `FLAG-USER-VA` violation rejection: any `p_filesz > p_memsz`,
    `p_memsz = 0`, file OOB (`p_offset > n` or `p_filesz > n - p_offset`), or `FLAG-USER-VA`
    ceiling breach (`vaddr_end > 2^47`) yields exact error `-6`. -/
theorem elf64_pt_load_bounds_or_user_va_violation_neg6
    (n flags p_flags p_offset p_vaddr p_filesz p_memsz p_align vaddr_end load_cnt max_va : Int)
    (hbad : p_filesz > p_memsz ∨ p_memsz = 0 ∨ p_offset > n ∨ p_filesz > n - p_offset ∨
            (elf_checked_bit_set_p_typed flags 4 = true ∧ vaddr_end > 140737488355328)) :
    elf_checked_validate_pt_load_typed n flags p_flags p_offset p_vaddr p_filesz p_memsz
      p_align vaddr_end load_cnt max_va = -6 := by
  unfold elf_checked_validate_pt_load_typed elf_checked_user_va_limit_typed
  have hcond : (if _h : p_filesz > p_memsz then true
                else if _h : p_memsz = 0 then true
                else if _h : p_offset > n then true
                else if _h : p_filesz > n - p_offset then true
                else if _h : elf_checked_bit_set_p_typed flags 4 = true then
                  decide (vaddr_end > 140737488355328)
                else false) = true := by
    by_cases h1 : p_filesz > p_memsz
    · simp only [h1, ↓reduceDIte]
    · simp only [h1, ↓reduceDIte]
      by_cases h2 : p_memsz = 0
      · simp only [h2, ↓reduceDIte]
      · simp only [h2, ↓reduceDIte]
        by_cases h3 : p_offset > n
        · simp only [h3, ↓reduceDIte]
        · simp only [h3, ↓reduceDIte]
          by_cases h4 : p_filesz > n - p_offset
          · simp only [h4, ↓reduceDIte]
          · simp only [h4, ↓reduceDIte]
            rcases hbad with h | h | h | h | ⟨hu, hv⟩
            · exact absurd h h1
            · exact absurd h h2
            · exact absurd h h3
            · exact absurd h h4
            · simp only [hu, hv, decide_true, ↓reduceDIte]
  simp only [hcond, ↓reduceDIte]

/-! ## Section 4: Universal Checked Encoder Safety (Error Leaves `dst` Untouched & Exact Sizes) -/

/-- Universal `elf64-encode-ehdr-into` error-leaves-`dst`-untouched and exact 64-byte size:
    when `elf64-encode-ehdr-check` rejects (`< 0`), `dst` is returned identically untouched;
    when it accepts (`>= 0`), it returns exact size `64`. -/
theorem elf64_encode_ehdr_error_untouched_and_exact_64
    (e_type e_machine e_entry e_phoff e_phnum e_shoff e_shnum e_shstrndx flags dst_off : Int)
    (dst : List Int) :
    (elf_checked_elf64_encode_ehdr_check_typed e_type e_machine e_entry e_phoff e_phnum
       e_shoff e_shnum e_shstrndx flags (aU8VecLenTyped dst) dst_off < 0 →
     elf_checked_elf64_encode_ehdr_into_typed e_type e_machine e_entry e_phoff e_phnum
       e_shoff e_shnum e_shstrndx flags dst dst_off = dst) ∧
    (elf_checked_elf64_encode_ehdr_check_typed e_type e_machine e_entry e_phoff e_phnum
       e_shoff e_shnum e_shstrndx flags (aU8VecLenTyped dst) dst_off ≥ 0 →
     elf_checked_elf64_encode_ehdr_check_typed e_type e_machine e_entry e_phoff e_phnum
       e_shoff e_shnum e_shstrndx flags (aU8VecLenTyped dst) dst_off = 64) := by
  constructor
  · intro herr
    unfold elf_checked_elf64_encode_ehdr_into_typed
    simp only [herr, ↓reduceDIte]
  · unfold elf_checked_elf64_encode_ehdr_check_typed
    refine dite_neg_or (by omega) (dite_neg_or (by omega) (dite_neg_or (by omega)
             (dite_neg_or (by omega) (fun _ => rfl))))

/-- Universal `elf64-encode-phdr-into` error-leaves-`dst`-untouched and exact 56-byte size:
    when `elf64-encode-phdr-check` rejects (`< 0`), `dst` is returned identically untouched;
    when it accepts (`>= 0`), it returns exact size `56`. -/
theorem elf64_encode_phdr_error_untouched_and_exact_56
    (p_type p_flags p_offset p_vaddr p_paddr p_filesz p_memsz p_align flags dst_off : Int)
    (dst : List Int) :
    (elf_checked_elf64_encode_phdr_check_typed p_type p_flags p_offset p_vaddr p_paddr
       p_filesz p_memsz p_align flags (aU8VecLenTyped dst) dst_off < 0 →
     elf_checked_elf64_encode_phdr_into_typed p_type p_flags p_offset p_vaddr p_paddr
       p_filesz p_memsz p_align flags dst dst_off = dst) ∧
    (elf_checked_elf64_encode_phdr_check_typed p_type p_flags p_offset p_vaddr p_paddr
       p_filesz p_memsz p_align flags (aU8VecLenTyped dst) dst_off ≥ 0 →
     elf_checked_elf64_encode_phdr_check_typed p_type p_flags p_offset p_vaddr p_paddr
       p_filesz p_memsz p_align flags (aU8VecLenTyped dst) dst_off = 56) := by
  constructor
  · intro herr
    unfold elf_checked_elf64_encode_phdr_into_typed
    simp only [herr, ↓reduceDIte]
  · unfold elf_checked_elf64_encode_phdr_check_typed
    refine dite_neg_or (by omega) (dite_neg_or (by omega) ?_)
    by_cases h1 : p_type = 1
    · simp only [h1, ↓reduceDIte]
      exact dite_neg_or (by omega) (dite_neg_or (by omega) (dite_neg_or (by omega) (fun _ => rfl)))
    · simp only [h1, ↓reduceDIte]
      by_cases h7 : p_type = 7
      · simp only [h7, ↓reduceDIte]
        exact dite_neg_or (by omega) (fun _ => rfl)
      · simp only [h7, ↓reduceDIte]
        by_cases hst : p_type = 1685382481
        · simp only [hst, ↓reduceDIte]
          exact dite_neg_or (by omega) (dite_neg_or (by omega) (dite_neg_or (by omega) (fun _ => rfl)))
        · simp only [hst, ↓reduceDIte]
          by_cases hrel : p_type = 1685382482
          · simp only [hrel, ↓reduceDIte]
            exact dite_neg_or (by omega) (dite_neg_or (by omega) (dite_neg_or (by omega) (fun _ => rfl)))
          · simp only [hrel, ↓reduceDIte]
            exact dite_neg_or (by omega) (dite_neg_or (by omega) (fun _ => rfl))

/-- Universal `elf64-encode-minimal-exec-into` error-leaves-`dst`-untouched and exact
    `64 + 56 + code_len = 120 + code_len` layout size. -/
theorem elf64_encode_minimal_exec_error_untouched_and_exact_size
    (e_machine base_vaddr code_pos code_len flags dst_off : Int) (code dst : List Int) :
    (elf_checked_elf64_encode_minimal_exec_check_typed e_machine base_vaddr code code_pos
       code_len flags (aU8VecLenTyped dst) dst_off < 0 →
     elf_checked_elf64_encode_minimal_exec_into_typed e_machine base_vaddr code code_pos
       code_len flags dst dst_off = dst) ∧
    (1 ≤ code_len → code_len ≤ 1152921504606846855 →
     elf_checked_elf64_encode_minimal_exec_size_typed code_len = 120 + code_len) := by
  constructor
  · intro herr
    unfold elf_checked_elf64_encode_minimal_exec_into_typed
    dsimp only
    simp only [herr, ↓reduceDIte]
  · intro h1 h2
    unfold elf_checked_elf64_encode_minimal_exec_size_typed elf_checked_max_fixnum_typed
    simp only [show ¬ (code_len < 1) by omega,
               show ¬ (code_len > 1152921504606846975 - 120) by omega,
               decide_false, Bool.false_eq_true, ↓reduceDIte]

/-! ## Section 5: Structural Evaluation Lemmas & Concrete End-to-End Extracted Witnesses -/

private def evalPow2Loop (x : Int) : Nat → Bool
  | 0 => decide (x = 1)
  | k + 1 =>
    if x = 1 then true
    else if Int.fmod x 2 ≠ 0 then false
    else evalPow2Loop (Int.fdiv x 2) k

private theorem evalPow2Loop_eq : ∀ (n : Nat) (x rem : Int) (h : rem ≥ 0), rem.toNat = n →
    elf_checked_pow2_loop_typed x rem h = evalPow2Loop x n
  | 0, x, rem, h, hn => by
    have hr0 : rem = 0 := by omega
    subst hr0
    unfold elf_checked_pow2_loop_typed evalPow2Loop
    by_cases hx : x = 1 <;> simp [hx]
  | k + 1, x, rem, h, hn => by
    unfold elf_checked_pow2_loop_typed evalPow2Loop
    by_cases hx : x = 1
    · simp only [hx, ↓reduceDIte, ↓reduceIte]
    · have hpos : ¬ (rem ≤ 0) := by omega
      simp only [hx, hpos, ↓reduceDIte, ↓reduceIte]
      by_cases hm : Int.fmod x 2 = 0
      · simp only [hm, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, not_true_eq_false, ↓reduceIte]
        exact evalPow2Loop_eq k (Int.fdiv x 2) (rem - 1) (by omega) (by omega)
      · simp only [hm, decide_false, Bool.not_false, ↓reduceDIte]
        split
        · rfl
        · contradiction

private theorem pow2_loop_eval (x rem : Int) (h : rem ≥ 0) :
    elf_checked_pow2_loop_typed x rem h = evalPow2Loop x rem.toNat :=
  evalPow2Loop_eq rem.toNat x rem h rfl

private def evalInterpLoop (buf : List Int) (i end_ segSt : Int) : Nat → Bool
  | 0 => decide (segSt ≠ 2)
  | k + 1 =>
    if i ≥ end_ then decide (segSt ≠ 2)
    else
      let nst := elf_checked_interp_next_state_typed (elf_checked_get_u8_typed buf i) segSt
      if nst < 0 then false else evalInterpLoop buf (i + 1) end_ nst k

private theorem evalInterpLoop_eq : ∀ (n : Nat) (buf : List Int) (i end_ segSt rem : Int)
    (h : rem ≥ 0), rem.toNat = n →
    elf_checked_validate_interp_loop_typed buf i end_ segSt rem h = evalInterpLoop buf i end_ segSt n
  | 0, buf, i, end_, segSt, rem, h, hn => by
    have hr0 : rem = 0 := by omega
    subst hr0
    unfold elf_checked_validate_interp_loop_typed evalInterpLoop
    by_cases hi : i ≥ end_ <;> by_cases hs : segSt = 2 <;> simp [hi, hs]
  | k + 1, buf, i, end_, segSt, rem, h, hn => by
    unfold elf_checked_validate_interp_loop_typed evalInterpLoop
    by_cases hi : i ≥ end_
    · by_cases hs : segSt = 2 <;> simp [hi, hs]
    · have hpos : ¬ (rem ≤ 0) := by omega
      simp only [hi, hpos, ↓reduceDIte, ↓reduceIte]
      by_cases hnst : elf_checked_interp_next_state_typed (elf_checked_get_u8_typed buf i) segSt < 0
      · simp only [hnst, ↓reduceDIte, ↓reduceIte]
      · simp only [hnst, ↓reduceDIte, ↓reduceIte]
        exact evalInterpLoop_eq k buf (i + 1) end_
          (elf_checked_interp_next_state_typed (elf_checked_get_u8_typed buf i) segSt)
          (rem - 1) (by omega) (by omega)

private theorem interp_loop_eval (buf : List Int) (i end_ segSt rem : Int) (h : rem ≥ 0) :
    elf_checked_validate_interp_loop_typed buf i end_ segSt rem h =
      evalInterpLoop buf i end_ segSt rem.toNat :=
  evalInterpLoop_eq rem.toNat buf i end_ segSt rem h rfl

private def evalCopyU8Loop (src : List Int) (sp : Int) (dst : List Int) (wp : Int) : Nat → List Int
  | 0 => dst
  | k + 1 =>
    evalCopyU8Loop src (sp + 1)
      (elf_checked_put_u8_typed dst wp (elf_checked_get_u8_typed src sp)) (wp + 1) k

private theorem evalCopyU8Loop_eq : ∀ (n : Nat) (src : List Int) (sp : Int) (dst : List Int)
    (wp rem : Int) (h : rem ≥ 0), rem.toNat = n →
    elf_checked_copy_u8_loop_typed src sp dst wp rem h = evalCopyU8Loop src sp dst wp n
  | 0, src, sp, dst, wp, rem, h, hn => by
    have hr0 : rem = 0 := by omega
    subst hr0
    unfold elf_checked_copy_u8_loop_typed evalCopyU8Loop; simp
  | k + 1, src, sp, dst, wp, rem, h, hn => by
    unfold elf_checked_copy_u8_loop_typed evalCopyU8Loop
    have hpos : ¬ (rem ≤ 0) := by omega
    simp only [hpos, ↓reduceDIte]
    exact evalCopyU8Loop_eq k src (sp + 1)
      (elf_checked_put_u8_typed dst wp (elf_checked_get_u8_typed src sp))
      (wp + 1) (rem - 1) (by omega) (by omega)

private theorem copy_u8_loop_eval (src : List Int) (sp : Int) (dst : List Int) (wp rem : Int)
    (h : rem ≥ 0) :
    elf_checked_copy_u8_loop_typed src sp dst wp rem h = evalCopyU8Loop src sp dst wp rem.toNat :=
  evalCopyU8Loop_eq rem.toNat src sp dst wp rem h rfl

private def evalPow2 (x : Int) : Bool :=
  if x ≤ 0 ∨ x > elf_checked_max_fixnum_typed then false
  else if x = 1 ∨ x = 4096 ∨ x = 65536 then true
  else evalPow2Loop x 60

private theorem evalPow2_eq (x : Int) :
    elf_checked_elf64_pow2_p_typed x = evalPow2 x := by
  unfold elf_checked_elf64_pow2_p_typed evalPow2
  by_cases h1 : x ≤ 0
  · simp [h1]
  · by_cases h2 : x > elf_checked_max_fixnum_typed
    · simp only [h1, h2, decide_true, ↓reduceDIte, or_true, ↓reduceIte]
    · simp only [h1, h2, decide_false, Bool.false_eq_true, ↓reduceDIte, or_self, ↓reduceIte]
      by_cases h3 : x = 1 ∨ x = 4096 ∨ x = 65536
      · rcases h3 with rfl | rfl | rfl <;> decide
      · have h3' : ¬ ((decide (x = 1) || decide (x = 4096) || decide (x = 65536)) = true) := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
        simp only [h3, h3', ↓reduceDIte, ↓reduceIte]
        exact pow2_loop_eval x 60 (by omega)

private def evalLoadAlignOk (p_vaddr p_offset p_align : Int) : Bool :=
  if p_align = 0 ∨ p_align = 1 then true
  else if p_align < 4096 ∨ p_align > 1073741824 ∨ !evalPow2 p_align then false
  else decide (Int.fmod p_vaddr p_align = Int.fmod p_offset p_align)

private theorem evalLoadAlignOk_eq (p_vaddr p_offset p_align : Int) :
    elf_checked_load_align_ok_p_typed p_vaddr p_offset p_align =
      evalLoadAlignOk p_vaddr p_offset p_align := by
  unfold elf_checked_load_align_ok_p_typed evalLoadAlignOk
  rw [evalPow2_eq]
  by_cases h01 : p_align = 0 ∨ p_align = 1
  · rcases h01 with rfl | rfl <;> simp
  · have h01' : ¬ ((decide (p_align = 0) || decide (p_align = 1)) = true) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [h01, h01', ↓reduceDIte, ↓reduceIte]
    by_cases hlt : p_align < 4096
    · simp [hlt]
    · by_cases hgt : p_align > 1073741824
      · simp [hlt, hgt]
      · cases hp : evalPow2 p_align <;> simp [hlt, hgt, hp]

private def evalValidatePtLoad (n flags p_flags p_offset p_vaddr p_filesz p_memsz p_align
    vaddr_end load_cnt max_va : Int) : Int :=
  if p_filesz > p_memsz ∨ p_memsz = 0 ∨ p_offset > n ∨ p_filesz > n - p_offset ∨
     (elf_checked_bit_set_p_typed flags 4 && decide (vaddr_end > elf_checked_user_va_limit_typed)) then -6
  else if p_flags > 7 ∨ elf_checked_wx_forbidden_p_typed p_flags flags then -7
  else if !evalLoadAlignOk p_vaddr p_offset p_align then -8
  else if load_cnt > 0 ∧ p_vaddr < max_va then -9
  else 0

private theorem evalValidatePtLoad_eq (n flags p_flags p_offset p_vaddr p_filesz p_memsz p_align
    vaddr_end load_cnt max_va : Int) :
    elf_checked_validate_pt_load_typed n flags p_flags p_offset p_vaddr p_filesz p_memsz p_align
      vaddr_end load_cnt max_va =
    evalValidatePtLoad n flags p_flags p_offset p_vaddr p_filesz p_memsz p_align
      vaddr_end load_cnt max_va := by
  unfold elf_checked_validate_pt_load_typed evalValidatePtLoad
  rw [evalLoadAlignOk_eq]
  by_cases h1 : p_filesz > p_memsz; · simp [h1]
  by_cases h2 : p_memsz = 0; · simp [h1, h2]
  by_cases h3 : p_offset > n; · simp [h1, h2, h3]
  by_cases h4 : p_filesz > n - p_offset; · simp [h1, h2, h3, h4]
  by_cases h5 : elf_checked_bit_set_p_typed flags 4 = true ∧ vaddr_end > elf_checked_user_va_limit_typed
  · simp [h1, h2, h3, h4, h5.1, h5.2]
  · have h5' : ¬ (if _h : elf_checked_bit_set_p_typed flags 4 = true then
                    decide (vaddr_end > elf_checked_user_va_limit_typed) else false) = true := by
      by_cases hb : elf_checked_bit_set_p_typed flags 4 = true
      · simp only [hb, ↓reduceDIte, decide_eq_true_eq]; intro hv; exact h5 ⟨hb, hv⟩
      · simp [hb]
    have h5'' : ¬ (elf_checked_bit_set_p_typed flags 4 && decide (vaddr_end > elf_checked_user_va_limit_typed)) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; exact h5
    simp only [h1, h2, h3, h4, h5', h5'', or_self, ↓reduceDIte, ↓reduceIte]
    by_cases h6 : p_flags > 7; · simp [h6]
    by_cases h7 : elf_checked_wx_forbidden_p_typed p_flags flags = true; · simp [h6, h7]
    simp only [h6, h7, or_self, ↓reduceDIte, ↓reduceIte]
    cases ha : evalLoadAlignOk p_vaddr p_offset p_align
    · simp
    · simp only [Bool.not_true, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
      by_cases h9 : load_cnt > 0 ∧ p_vaddr < max_va
      · simp [h9.1, h9.2]
      · have h9' : ¬ ((decide (load_cnt > 0) && decide (p_vaddr < max_va)) = true) := by
          simp only [Bool.and_eq_true, decide_eq_true_eq]; exact h9
        simp [h9, h9']

private def evalValidateInterpStr (buf : List Int) (start filesz : Int) : Bool :=
  if filesz < 2 then false
  else if filesz > 4096 then false
  else if elf_checked_get_u8_typed buf (start + (filesz - 1)) ≠ 0 then false
  else evalInterpLoop buf start (start + (filesz - 1)) 0 (filesz - 1).toNat

private theorem evalValidateInterpStr_eq (buf : List Int) (start filesz : Int) :
    elf_checked_validate_interp_str_p_typed buf start filesz =
      evalValidateInterpStr buf start filesz := by
  unfold elf_checked_validate_interp_str_p_typed evalValidateInterpStr
  by_cases h1 : filesz < 2; · simp [h1]
  by_cases h2 : filesz > 4096; · simp [h1, h2]
  by_cases h3 : elf_checked_get_u8_typed buf (start + (filesz - 1)) = 0
  · simp only [h1, h2, h3, decide_true, Bool.not_true, Bool.false_eq_true, not_true_eq_false, ↓reduceDIte, ↓reduceIte]
    exact interp_loop_eval buf start (start + (filesz - 1)) 0 (filesz - 1) (by omega)
  · simp only [h1, h2, h3, decide_false, Bool.not_false, ↓reduceDIte, ne_eq, not_false_eq_true, ↓reduceIte]

private def evalValidateOtherPhdr (buf : List Int) (pos n flags e_phoff e_phnum seg_flags
    p_type p_flags p_offset p_filesz p_memsz p_align : Int) : Int :=
  if p_type = 3 then
    if elf_checked_bit_set_p_typed seg_flags 64 || decide (p_filesz < 2) || decide (p_filesz > 4096) then -11
    else if decide (p_filesz > p_memsz) || decide (p_offset > n) || decide (p_filesz > n - p_offset) then -6
    else if !evalValidateInterpStr buf (pos + p_offset) p_filesz then -11
    else 0
  else if p_type = 7 then
    if elf_checked_bit_set_p_typed seg_flags 16 ∨ p_filesz > p_memsz ∨ (p_align > 1 ∧ !evalPow2 p_align) then -12
    else if decide (p_offset > n) || decide (p_filesz > n - p_offset) then -6
    else 0
  else if p_type = 6 then
    if !decide (p_offset = e_phoff) || !decide (p_filesz = e_phnum * 56) then -12
    else if p_filesz > p_memsz then -6
    else 0
  else if p_type = 1685382481 then
    if p_flags > 7 ∨ (!elf_checked_bit_set_p_typed flags 1 && elf_checked_bit_set_p_typed p_flags 1) then -7
    else if decide (p_filesz > p_memsz) || decide (p_offset > n) || decide (p_filesz > n - p_offset) then -6
    else 0
  else if p_type = 1685382482 then
    if decide (p_filesz > p_memsz) || decide (p_offset > n) || decide (p_filesz > n - p_offset) then -6
    else if elf_checked_wx_forbidden_p_typed p_flags flags then -7
    else 0
  else
    if decide (p_filesz > p_memsz) || decide (p_offset > n) || decide (p_filesz > n - p_offset) then -6
    else 0

private theorem evalValidateOtherPhdr_eq (buf : List Int) (pos n flags e_phoff e_phnum seg_flags
    p_type p_flags p_offset p_filesz p_memsz p_align : Int) :
    elf_checked_validate_other_phdr_typed buf pos n flags e_phoff e_phnum seg_flags
      p_type p_flags p_offset p_filesz p_memsz p_align =
    evalValidateOtherPhdr buf pos n flags e_phoff e_phnum seg_flags
      p_type p_flags p_offset p_filesz p_memsz p_align := by
  unfold elf_checked_validate_other_phdr_typed evalValidateOtherPhdr
  rw [evalValidateInterpStr_eq, evalPow2_eq]
  by_cases ht3 : p_type = 3
  · simp only [ht3, ↓reduceDIte, ↓reduceIte]; rfl
  · simp only [ht3, ↓reduceDIte, ↓reduceIte]
    by_cases ht7 : p_type = 7
    · simp only [ht7, ↓reduceDIte, ↓reduceIte]
      by_cases h1 : elf_checked_bit_set_p_typed seg_flags 16 = true; · simp [h1]
      by_cases h2 : p_filesz > p_memsz; · simp [h1, h2]
      by_cases h3 : p_align > 1
      · cases hp : evalPow2 p_align <;> simp [h1, h2, h3, hp]
      · simp [h1, h2, h3]
    · simp only [ht7, ↓reduceDIte, ↓reduceIte]
      by_cases ht6 : p_type = 6
      · simp only [ht6, ↓reduceDIte, ↓reduceIte]; rfl
      · simp only [ht6, ↓reduceDIte, ↓reduceIte]
        by_cases hts : p_type = 1685382481
        · simp only [hts, ↓reduceDIte, ↓reduceIte]
          by_cases hpf : p_flags > 7; · simp [hpf]
          cases hb1 : elf_checked_bit_set_p_typed flags 1 <;>
            cases hb2 : elf_checked_bit_set_p_typed p_flags 1 <;> simp [hpf, hb1, hb2]
        · simp only [hts, ↓reduceDIte, ↓reduceIte]; rfl

private def evalScanShdrsLoopDirect (buf : List Int) (pos n : Int) (be : Bool)
    (e_shoff e_shnum i : Int) : Nat → Int
  | 0 => 0
  | k + 1 =>
    if i ≥ e_shnum then 0
    else
      let off := (pos + e_shoff) + i * 64
      let sh_type := elf_checked_read_u32_typed buf (off + 4) be
      let sh_flags := elf_checked_read_u64_at_typed buf (off + 8) be
      let sh_addr := elf_checked_read_u64_at_typed buf (off + 16) be
      let sh_offset := elf_checked_read_u64_at_typed buf (off + 24) be
      let sh_size := elf_checked_read_u64_at_typed buf (off + 32) be
      let sh_align := elf_checked_read_u64_at_typed buf (off + 48) be
      let sh_entsz := elf_checked_read_u64_at_typed buf (off + 56) be
      if (((((decide (sh_flags < 0)) || (decide (sh_addr < 0))) || (decide (sh_offset < 0))) ||
           (decide (sh_size < 0))) || (decide (sh_align < 0))) || (decide (sh_entsz < 0)) then -13
      else if (decide (i = 0)) && (((!(decide (sh_type = 0))) || (!(decide (sh_offset = 0)))) ||
                                   (!(decide (sh_size = 0)))) then -13
      else if (!(decide (sh_type = 8))) && ((decide (sh_offset > n)) || (decide (sh_size > n - sh_offset))) then -13
      else if (if sh_align > 1 then !(evalPow2 sh_align) else false) then -13
      else evalScanShdrsLoopDirect buf pos n be e_shoff e_shnum (i + 1) k

private theorem evalScanShdrsLoop_eq : ∀ (k : Nat) (buf : List Int) (pos n : Int) (be : Bool)
    (e_shoff e_shnum i rem : Int) (h : rem ≥ 0), rem.toNat = k →
    elf_checked_scan_shdrs_loop_typed buf pos n be e_shoff e_shnum i rem h =
      evalScanShdrsLoopDirect buf pos n be e_shoff e_shnum i k
  | 0, buf, pos, n, be, e_shoff, e_shnum, i, rem, h, hk => by
    have hr0 : rem = 0 := by omega
    subst hr0
    unfold elf_checked_scan_shdrs_loop_typed evalScanShdrsLoopDirect
    by_cases hi : i ≥ e_shnum <;> simp [hi]
  | k + 1, buf, pos, n, be, e_shoff, e_shnum, i, rem, h, hk => by
    unfold elf_checked_scan_shdrs_loop_typed evalScanShdrsLoopDirect
    by_cases hi : i ≥ e_shnum
    · simp only [hi, ↓reduceDIte, ↓reduceIte]
    · have hpos : ¬ (rem ≤ 0) := by omega
      simp only [hi, hpos, ↓reduceDIte, ↓reduceIte]
      rw [evalPow2_eq]
      repeat (first | rfl | split | exact evalScanShdrsLoop_eq k buf pos n be e_shoff e_shnum (i + 1) (rem - 1) (by omega) (by omega))

private theorem scan_shdrs_loop_eval (buf : List Int) (pos n : Int) (be : Bool)
    (e_shoff e_shnum i rem : Int) (h : rem ≥ 0) :
    elf_checked_scan_shdrs_loop_typed buf pos n be e_shoff e_shnum i rem h =
      evalScanShdrsLoopDirect buf pos n be e_shoff e_shnum i rem.toNat :=
  evalScanShdrsLoop_eq rem.toNat buf pos n be e_shoff e_shnum i rem h rfl

private def evalScanPhdrsLoop (buf : List Int) (pos n : Int) (be : Bool) (flags : Int)
    (allow_zero_load : Bool) (e_entry e_phoff e_phnum i load_cnt min_va max_va seg_flags : Int)
    (entry_ok : Bool) (interp_off interp_len : Int) (m : List Int) : Nat → List Int
  | 0 => elf_checked_finish_phdrs_typed allow_zero_load e_entry load_cnt min_va max_va seg_flags
           entry_ok interp_off interp_len m
  | k + 1 =>
    if i ≥ e_phnum then
      elf_checked_finish_phdrs_typed allow_zero_load e_entry load_cnt min_va max_va seg_flags
        entry_ok interp_off interp_len m
    else
      let off := (pos + e_phoff) + i * 56
      let p_type := elf_checked_read_u32_typed buf off be
      let p_flags := elf_checked_read_u32_typed buf (off + 4) be
      let p_offset := elf_checked_read_u64_at_typed buf (off + 8) be
      let p_vaddr := elf_checked_read_u64_at_typed buf (off + 16) be
      let p_paddr := elf_checked_read_u64_at_typed buf (off + 24) be
      let p_filesz := elf_checked_read_u64_at_typed buf (off + 32) be
      let p_memsz := elf_checked_read_u64_at_typed buf (off + 40) be
      let p_align := elf_checked_read_u64_at_typed buf (off + 48) be
      let va_end := if (decide (p_vaddr < 0)) || (decide (p_memsz < 0)) then -1
                    else elf_checked_add_bounded_typed p_vaddr p_memsz
      if ((((((decide (p_offset < 0)) || (decide (p_vaddr < 0))) || (decide (p_paddr < 0))) ||
            (decide (p_filesz < 0))) || (decide (p_memsz < 0))) || (decide (p_align < 0))) ||
         (decide (va_end < 0)) then
        elf_checked_meta_fail_typed m (-6)
      else
        let err := if p_type = 1 then
                     evalValidatePtLoad n flags p_flags p_offset p_vaddr
                       p_filesz p_memsz p_align va_end load_cnt max_va
                   else
                     evalValidateOtherPhdr buf pos n flags e_phoff e_phnum
                       seg_flags p_type p_flags p_offset p_filesz p_memsz p_align
        if err < 0 then elf_checked_meta_fail_typed m err
        else
          let is_load := decide (p_type = 1)
          let nlc := if is_load then load_cnt + 1 else load_cnt
          let nmin := if is_load && decide (load_cnt = 0) then p_vaddr else min_va
          let nmax := if is_load then va_end else max_va
          let bit := elf_checked_phdr_seg_flag_bit_typed p_type p_flags
          let nsf := if bit > 0 then elf_checked_set_bit_typed seg_flags bit else seg_flags
          let nentry := if entry_ok then true
                        else if is_load then
                          if elf_checked_bit_set_p_typed p_flags 1 then
                            if e_entry > 0 then
                              if p_vaddr ≤ e_entry then decide (e_entry < va_end) else false
                            else false
                          else false
                        else false
          let nio := if p_type = 3 then p_offset else interp_off
          let niln := if p_type = 3 then p_filesz - 1 else interp_len
          evalScanPhdrsLoop buf pos n be flags allow_zero_load e_entry e_phoff e_phnum
            (i + 1) nlc nmin nmax nsf nentry nio niln m k

private theorem evalScanPhdrsLoop_eq : ∀ (k : Nat) (buf : List Int) (pos n : Int) (be : Bool)
    (flags : Int) (allow_zero_load : Bool) (e_entry e_phoff e_phnum i load_cnt min_va max_va
     seg_flags : Int) (entry_ok : Bool) (interp_off interp_len : Int) (m : List Int)
    (rem : Int) (h : rem ≥ 0), rem.toNat = k →
    elf_checked_scan_phdrs_loop_typed buf pos n be flags allow_zero_load e_entry e_phoff e_phnum
      i load_cnt min_va max_va seg_flags entry_ok interp_off interp_len m rem h =
    evalScanPhdrsLoop buf pos n be flags allow_zero_load e_entry e_phoff e_phnum
      i load_cnt min_va max_va seg_flags entry_ok interp_off interp_len m k
  | 0, buf, pos, n, be, flags, az, ee, epo, epn, i, lc, minv, maxv, sf, eok, io, il, m, rem, h, hk => by
    have hr0 : rem = 0 := by omega
    subst hr0
    unfold elf_checked_scan_phdrs_loop_typed evalScanPhdrsLoop
    by_cases hi : i ≥ epn <;> simp [hi]
  | k + 1, buf, pos, n, be, flags, az, ee, epo, epn, i, lc, minv, maxv, sf, eok, io, il, m, rem, h, hk => by
    unfold elf_checked_scan_phdrs_loop_typed evalScanPhdrsLoop
    by_cases hi : i ≥ epn
    · simp only [hi, ↓reduceDIte, ↓reduceIte]
    · have hpos : ¬ (rem ≤ 0) := by omega
      simp only [hi, hpos, ↓reduceDIte, ↓reduceIte, evalValidatePtLoad_eq, evalValidateOtherPhdr_eq]
      refine dite_congr rfl (fun _ => rfl) (fun _ => ?_)
      refine dite_congr rfl (fun _ => rfl) (fun _ => ?_)
      exact evalScanPhdrsLoop_eq k buf pos n be flags az ee epo epn (i + 1) _ _ _ _ _ _ _ m
        (rem - 1) (by omega) (by omega)

private theorem scan_phdrs_loop_eval (buf : List Int) (pos n : Int) (be : Bool) (flags : Int)
    (allow_zero_load : Bool) (e_entry e_phoff e_phnum i load_cnt min_va max_va seg_flags : Int)
    (entry_ok : Bool) (interp_off interp_len : Int) (m : List Int) (rem : Int) (h : rem ≥ 0) :
    elf_checked_scan_phdrs_loop_typed buf pos n be flags allow_zero_load e_entry e_phoff e_phnum
      i load_cnt min_va max_va seg_flags entry_ok interp_off interp_len m rem h =
    evalScanPhdrsLoop buf pos n be flags allow_zero_load e_entry e_phoff e_phnum
      i load_cnt min_va max_va seg_flags entry_ok interp_off interp_len m rem.toNat :=
  evalScanPhdrsLoop_eq rem.toNat buf pos n be flags allow_zero_load e_entry e_phoff e_phnum
    i load_cnt min_va max_va seg_flags entry_ok interp_off interp_len m rem h rfl

private theorem eval_encode_phdr_check_rw
    (p_type p_flags p_offset p_vaddr p_paddr p_filesz p_memsz p_align flags dst_len dst_off : Int) :
    elf_checked_elf64_encode_phdr_check_typed p_type p_flags p_offset p_vaddr p_paddr
      p_filesz p_memsz p_align flags dst_len dst_off =
    (if _h : (if _h : !(elf_checked_elf64_flags_valid_p_typed flags) then true
              else if _h : !(elf_checked_check_span_typed dst_len dst_off 56) then true
              else if _h : p_type < 0 then true
              else if _h : p_type > 4294967295 then true
              else if _h : p_flags < 0 then true
              else decide (p_flags > 4294967295)) then -1
     else if _h : (if _h : p_offset < 0 then true
                   else if _h : p_offset > elf_checked_max_fixnum_typed then true
                   else if _h : p_vaddr < 0 then true
                   else if _h : p_vaddr > elf_checked_max_fixnum_typed then true
                   else if _h : p_paddr < 0 then true
                   else if _h : p_paddr > elf_checked_max_fixnum_typed then true
                   else if _h : p_filesz < 0 then true
                   else if _h : p_filesz > elf_checked_max_fixnum_typed then true
                   else if _h : p_memsz < 0 then true
                   else if _h : p_memsz > elf_checked_max_fixnum_typed then true
                   else if _h : p_align < 0 then true
                   else if _h : p_align > elf_checked_max_fixnum_typed then true
                   else decide (elf_checked_add_bounded_typed p_vaddr p_memsz < 0)) then -6
     else if _h : p_type = 1 then
       if _h : (if _h : p_filesz > p_memsz then true
                else if _h : p_memsz = 0 then true
                else if _h : elf_checked_bit_set_p_typed flags 4 then
                  decide (p_vaddr + p_memsz > elf_checked_user_va_limit_typed)
                else false) then -6
       else if _h : (if _h : p_flags > 7 then true else elf_checked_wx_forbidden_p_typed p_flags flags) then -7
       else if _h : !(evalLoadAlignOk p_vaddr p_offset p_align) then -8
       else 56
     else if _h : p_type = 7 then
       if _h : (if _h : p_filesz > p_memsz then true else if _h : p_align > 1 then !(evalPow2 p_align) else false) then -12
       else 56
     else if _h : p_type = 1685382481 then
       if _h : (if _h : p_flags > 7 then true
                else if _h : !(elf_checked_bit_set_p_typed flags 1) then elf_checked_bit_set_p_typed p_flags 1
                else false) then -7
       else if _h : p_filesz > p_memsz then -6
       else if _h : (if _h : p_align > 1 then !(evalPow2 p_align) else false) then -8
       else 56
     else if _h : p_type = 1685382482 then
       if _h : p_filesz > p_memsz then -6
       else if _h : elf_checked_wx_forbidden_p_typed p_flags flags then -7
       else if _h : (if _h : p_align > 1 then !(evalPow2 p_align) else false) then -8
       else 56
     else
       if _h : p_filesz > p_memsz then -6
       else if _h : (if _h : p_align > 1 then !(evalPow2 p_align) else false) then -8
       else 56) := by
  unfold elf_checked_elf64_encode_phdr_check_typed
  simp only [evalLoadAlignOk_eq, evalPow2_eq]

private def sampleCode4 : List Int := [195, 144, 144, 144]

private def zeroBuf (n : Nat) : List Int := List.replicate n 0

private def minimalExecLE : List Int :=
  elf_checked_elf64_encode_minimal_exec_into_typed 62 4194304 sampleCode4 0 4 0 (zeroBuf 124) 0

private def minimalExecBE : List Int :=
  elf_checked_elf64_encode_minimal_exec_into_typed 62 4194304 sampleCode4 0 4 8 (zeroBuf 124) 0

private def minimalExecArm64UserVA : List Int :=
  elf_checked_elf64_encode_minimal_exec_into_typed 183 4194304 sampleCode4 0 4 4 (zeroBuf 124) 0

private def minimalExecLEBytes : List Int :=
  [127, 69, 76, 70, 2, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 62, 0, 1, 0, 0, 0, 120, 0, 64, 0, 0, 0, 0, 0, 64, 0, 0, 0,
   0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 64, 0, 56, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0,
   0, 0, 0, 0, 0, 0, 0, 64, 0, 0, 0, 0, 0, 0, 0, 64, 0, 0, 0, 0, 0, 124, 0, 0, 0, 0, 0, 0, 0, 124, 0, 0, 0, 0, 0, 0, 0, 0,
   16, 0, 0, 0, 0, 0, 0, 195, 144, 144, 144]

private def minimalExecBEBytes : List Int :=
  [127, 69, 76, 70, 2, 2, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 62, 0, 0, 0, 1, 0, 0, 0, 0, 0, 64, 0, 120, 0, 0, 0, 0, 0,
   0, 0, 64, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 64, 0, 56, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 5, 0, 0, 0, 0,
   0, 0, 0, 0, 0, 0, 0, 0, 0, 64, 0, 0, 0, 0, 0, 0, 0, 64, 0, 0, 0, 0, 0, 0, 0, 0, 0, 124, 0, 0, 0, 0, 0, 0, 0, 124, 0, 0,
   0, 0, 0, 0, 16, 0, 195, 144, 144, 144]

set_option maxRecDepth 8192 in
private theorem minimalExecLE_eq : minimalExecLE = minimalExecLEBytes := by
  unfold minimalExecLE elf_checked_elf64_encode_minimal_exec_into_typed
         elf_checked_elf64_encode_phdr_into_typed elf_checked_copy_u8_typed
  simp only [eval_encode_phdr_check_rw, copy_u8_loop_eval]
  decide

set_option maxRecDepth 8192 in
private theorem minimalExecBE_eq : minimalExecBE = minimalExecBEBytes := by
  unfold minimalExecBE elf_checked_elf64_encode_minimal_exec_into_typed
         elf_checked_elf64_encode_phdr_into_typed elf_checked_copy_u8_typed
  simp only [eval_encode_phdr_check_rw, copy_u8_loop_eval]
  decide

set_option maxRecDepth 8192 in
/-- Concrete witness 1: Minimal valid static x86-64 ELF64 executable (`124 B`) passes
    `elf64-validate` returning exact span `124` and `elf64-valid? = true`. -/
theorem witness_minimal_static_elf_valid :
    elf_checked_elf64_validate_typed minimalExecLE 0 124 0 16 16 = 124 ∧
    elf_checked_elf64_valid_p_typed minimalExecLE 0 124 0 16 16 = true := by
  have h1 : elf_checked_elf64_validate_typed minimalExecLE 0 124 0 16 16 = 124 := by
    rw [minimalExecLE_eq]
    unfold elf_checked_elf64_validate_typed elf_checked_elf64_validate_into_typed
           elf_checked_scan_phdrs_typed elf_checked_scan_shdrs_typed
    simp only [scan_phdrs_loop_eval, scan_shdrs_loop_eval]
    decide
  refine ⟨h1, ?_⟩
  unfold elf_checked_elf64_valid_p_typed
  rw [h1]; decide

set_option maxRecDepth 8192 in
/-- Concrete witness 2: W+X (`PF_R | PF_W | PF_X = 7`) `PT_LOAD` segment is rejected
    end-to-end with exact error `-7` when `FLAG-ALLOW-WX` is clear (`flags = 0`). -/
theorem witness_wx_pt_load_rejects_neg7 :
    let buf := elf_checked_put_u8_typed minimalExecLE 68 7
    elf_checked_elf64_validate_typed buf 0 124 0 16 16 = -7 := by
  dsimp only
  rw [minimalExecLE_eq]
  unfold elf_checked_elf64_validate_typed elf_checked_elf64_validate_into_typed
         elf_checked_scan_phdrs_typed elf_checked_scan_shdrs_typed
  simp only [scan_phdrs_loop_eval, scan_shdrs_loop_eval]
  decide

set_option maxRecDepth 8192 in
/-- Concrete witness 3: Executable `PT_GNU_STACK` (`p_type = 0x6474e551`, `p_flags = 7`)
    is rejected end-to-end with exact error `-7` when `FLAG-ALLOW-WX` is clear. -/
theorem witness_exec_gnu_stack_rejects_neg7 :
    let d0 := elf_checked_elf64_encode_ehdr_into_typed 2 62 4194480 64 2 0 0 0 0 (zeroBuf 184) 0
    let d1 := elf_checked_elf64_encode_phdr_into_typed 1 5 0 4194304 4194304 184 184 4096 0 d0 64
    let d2 := elf_checked_elf64_encode_phdr_into_typed 1685382481 7 0 0 0 0 0 16 1 d1 120
    elf_checked_elf64_validate_typed d2 0 184 0 16 16 = -7 := by
  dsimp only
  unfold elf_checked_elf64_encode_phdr_into_typed
         elf_checked_elf64_validate_typed elf_checked_elf64_validate_into_typed
         elf_checked_scan_phdrs_typed elf_checked_scan_shdrs_typed
  simp only [eval_encode_phdr_check_rw, scan_phdrs_loop_eval, scan_shdrs_loop_eval]
  decide

set_option maxRecDepth 8192 in
/-- Concrete witness 4: Overlapping `PT_LOAD` virtual address ranges (`[0x400000, 0x401000)`
    followed by `[0x400000, 0x401000)`) are rejected end-to-end with exact error `-9`. -/
theorem witness_overlapping_pt_load_rejects_neg9 :
    let d0 := elf_checked_elf64_encode_ehdr_into_typed 2 62 4194480 64 2 0 0 0 0 (zeroBuf 184) 0
    let d1 := elf_checked_elf64_encode_phdr_into_typed 1 5 0 4194304 4194304 184 4096 4096 0 d0 64
    let d2 := elf_checked_elf64_encode_phdr_into_typed 1 4 0 4194304 4194304 184 4096 4096 0 d1 120
    elf_checked_elf64_validate_typed d2 0 184 0 16 16 = -9 := by
  dsimp only
  unfold elf_checked_elf64_encode_phdr_into_typed
         elf_checked_elf64_validate_typed elf_checked_elf64_validate_into_typed
         elf_checked_scan_phdrs_typed elf_checked_scan_shdrs_typed
  simp only [eval_encode_phdr_check_rw, scan_phdrs_loop_eval, scan_shdrs_loop_eval]
  decide

set_option maxRecDepth 8192 in
/-- Concrete witness 5: `PT_LOAD` `p_align` page-congruence violation (`p_vaddr % 4096 = 1`,
    `p_offset % 4096 = 0`) is rejected end-to-end with exact error `-8`. -/
theorem witness_bad_p_align_congruence_rejects_neg8 :
    let buf := elf_checked_put_u8_typed minimalExecLE 80 1
    elf_checked_elf64_validate_typed buf 0 124 0 16 16 = -8 := by
  dsimp only
  rw [minimalExecLE_eq]
  unfold elf_checked_elf64_validate_typed elf_checked_elf64_validate_into_typed
         elf_checked_scan_phdrs_typed elf_checked_scan_shdrs_typed
  simp only [scan_phdrs_loop_eval, scan_shdrs_loop_eval]
  decide

set_option maxRecDepth 8192 in
/-- Concrete witness 6: Non-zero `e_entry` outside any executable (`PF_X`) `PT_LOAD` segment
    is rejected end-to-end with exact error `-10`. -/
theorem witness_entry_outside_rx_load_rejects_neg10 :
    let d0 := elf_checked_elf64_encode_ehdr_into_typed 2 62 5242880 64 1 0 0 0 0 (zeroBuf 124) 0
    let d1 := elf_checked_elf64_encode_phdr_into_typed 1 5 0 4194304 4194304 124 124 4096 0 d0 64
    elf_checked_elf64_validate_typed d1 0 124 0 16 16 = -10 := by
  dsimp only
  unfold elf_checked_elf64_encode_phdr_into_typed
         elf_checked_elf64_validate_typed elf_checked_elf64_validate_into_typed
         elf_checked_scan_phdrs_typed elf_checked_scan_shdrs_typed
  simp only [eval_encode_phdr_check_rw, scan_phdrs_loop_eval, scan_shdrs_loop_eval]
  decide

set_option maxRecDepth 8192 in
/-- Concrete witness 7: `PT_INTERP` containing a `..` path-traversal segment
    (`"/lib/../ld.so\0"`) is rejected end-to-end with exact error `-11`. -/
theorem witness_pt_interp_dotdot_traversal_rejects_neg11 :
    let interpBytes : List Int := [47, 108, 105, 98, 47, 46, 46, 47, 108, 100, 46, 115, 111, 0]
    let d0 := elf_checked_elf64_encode_ehdr_into_typed 2 62 4194480 64 2 0 0 0 0 (zeroBuf 200) 0
    let d1 := elf_checked_elf64_encode_phdr_into_typed 1 5 0 4194304 4194304 200 200 4096 0 d0 64
    let d2 := elf_checked_elf64_encode_phdr_into_typed 3 4 176 4194480 4194480 14 14 1 0 d1 120
    let d3 := elf_checked_copy_u8_typed interpBytes 0 d2 176 14
    elf_checked_elf64_validate_typed d3 0 200 0 16 16 = -11 := by
  dsimp only
  unfold elf_checked_elf64_encode_phdr_into_typed
         elf_checked_elf64_validate_typed elf_checked_elf64_validate_into_typed
         elf_checked_scan_phdrs_typed elf_checked_scan_shdrs_typed elf_checked_copy_u8_typed
  simp only [eval_encode_phdr_check_rw, copy_u8_loop_eval, scan_phdrs_loop_eval, scan_shdrs_loop_eval]
  decide

set_option maxRecDepth 8192 in
/-- Concrete witness 8: Non-zero `SHT_NULL` section header (`shdr[0].sh_type = 1 != 0`)
    is rejected end-to-end with exact error `-13`. -/
theorem witness_sht_null_nonzero_rejects_neg13 :
    let d0 := elf_checked_elf64_encode_ehdr_into_typed 2 62 4194424 64 1 128 1 0 0 (zeroBuf 192) 0
    let d1 := elf_checked_elf64_encode_phdr_into_typed 1 5 0 4194304 4194304 128 128 4096 0 d0 64
    let d2 := elf_checked_put_u8_typed d1 132 1
    elf_checked_elf64_validate_typed d2 0 192 0 16 16 = -13 := by
  dsimp only
  unfold elf_checked_elf64_encode_phdr_into_typed
         elf_checked_elf64_validate_typed elf_checked_elf64_validate_into_typed
         elf_checked_scan_phdrs_typed elf_checked_scan_shdrs_typed
  simp only [eval_encode_phdr_check_rw, scan_phdrs_loop_eval, scan_shdrs_loop_eval]
  decide

set_option maxRecDepth 8192 in
/-- Concrete witness 9: 64-bit PHDR field `>= 2^60` (top byte `0x10` in `p_vaddr`)
    is rejected end-to-end with exact error `-6` (61-bit fixnum overflow protection). -/
theorem witness_phdr_u64_overflow_rejects_neg6 :
    let buf := elf_checked_put_u8_typed minimalExecLE 87 16
    elf_checked_elf64_validate_typed buf 0 124 0 16 16 = -6 := by
  dsimp only
  rw [minimalExecLE_eq]
  unfold elf_checked_elf64_validate_typed elf_checked_elf64_validate_into_typed
         elf_checked_scan_phdrs_typed elf_checked_scan_shdrs_typed
  simp only [scan_phdrs_loop_eval, scan_shdrs_loop_eval]
  decide

set_option maxRecDepth 8192 in
/-- Concrete witness 10: Big-endian ELF64 image (`flags = 8`, `EI_DATA = 2`) validates
    cleanly under `flags = 8` (`rc = 124`) and is rejected under little-endian `flags = 0` (`-2`). -/
theorem witness_big_endian_elf_valid :
    elf_checked_elf64_validate_typed minimalExecBE 0 124 8 16 16 = 124 ∧
    elf_checked_elf64_validate_typed minimalExecBE 0 124 0 16 16 = -2 := by
  rw [minimalExecBE_eq]
  unfold elf_checked_elf64_validate_typed elf_checked_elf64_validate_into_typed
         elf_checked_scan_phdrs_typed elf_checked_scan_shdrs_typed
  simp only [scan_phdrs_loop_eval, scan_shdrs_loop_eval]
  decide

set_option maxRecDepth 8192 in
/-- Concrete witness 11: Full encoder-to-validator round-trip for AArch64 (`e_machine = 183`)
    with `FLAG-USER-VA` (`flags = 4`), verifying all key `elf64-validate-into` metadata slots. -/
theorem witness_encoder_validator_roundtrip_metadata :
    let m := elf_checked_elf64_validate_into_typed minimalExecArm64UserVA 0 124 4 16 16
               elf_checked_elf64_meta_new_typed
    elf_checked_elf64_meta_rc_typed m = 124 ∧
    elf_checked_get_i64_typed m 1 = 2 ∧
    elf_checked_get_i64_typed m 2 = 183 ∧
    elf_checked_get_i64_typed m 3 = 4194424 ∧
    elf_checked_get_i64_typed m 8 = 1 ∧
    elf_checked_get_i64_typed m 9 = 4194304 ∧
    elf_checked_get_i64_typed m 10 = 4194428 := by
  dsimp only
  have hm : elf_checked_elf64_validate_into_typed minimalExecArm64UserVA 0 124 4 16 16
              elf_checked_elf64_meta_new_typed =
            [124, 2, 183, 4194424, 64, 1, 0, 0, 1, 4194304, 4194428, 1, -1, -1] := by
    unfold minimalExecArm64UserVA elf_checked_elf64_encode_minimal_exec_into_typed
           elf_checked_elf64_encode_phdr_into_typed
           elf_checked_elf64_validate_into_typed elf_checked_scan_phdrs_typed
           elf_checked_scan_shdrs_typed elf_checked_copy_u8_typed
    simp only [eval_encode_phdr_check_rw, copy_u8_loop_eval, scan_phdrs_loop_eval, scan_shdrs_loop_eval]
    decide
  rw [hm]
  decide

/-! ## Section 6: Complete Axiom Audit (100% of Public Theorems) -/

#print axioms elf64_read_u64_safe_overflow_neg1
#print axioms elf64_read_u64_safe_in_fixnum61_range
#print axioms elf64_pow2_iff_exact_pow2
#print axioms elf64_flags_out_of_range_rejects
#print axioms elf64_meta_fail_zero_stale_slots
#print axioms elf64_pt_load_wx_impossible
#print axioms elf64_gnu_stack_exec_impossible
#print axioms elf64_gnu_relro_wx_impossible
#print axioms elf64_ascending_pt_load_pairwise_disjoint
#print axioms elf64_pt_load_ok_implies_invariants
#print axioms elf64_pt_load_bounds_or_user_va_violation_neg6
#print axioms elf64_encode_ehdr_error_untouched_and_exact_64
#print axioms elf64_encode_phdr_error_untouched_and_exact_56
#print axioms elf64_encode_minimal_exec_error_untouched_and_exact_size
#print axioms witness_minimal_static_elf_valid
#print axioms witness_wx_pt_load_rejects_neg7
#print axioms witness_exec_gnu_stack_rejects_neg7
#print axioms witness_overlapping_pt_load_rejects_neg9
#print axioms witness_bad_p_align_congruence_rejects_neg8
#print axioms witness_entry_outside_rx_load_rejects_neg10
#print axioms witness_pt_interp_dotdot_traversal_rejects_neg11
#print axioms witness_sht_null_nonzero_rejects_neg13
#print axioms witness_phdr_u64_overflow_rejects_neg6
#print axioms witness_big_endian_elf_valid
#print axioms witness_encoder_validator_roundtrip_metadata

end ElfCheckedProof
