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

/-! ## Section 1: Core Vector, Buffer & Bitwise Helpers -/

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

private theorem nat_and_pred_eq_zero_iff_pow2 :
    ∀ n : Nat, 0 < n → (n &&& (n - 1) = 0 ↔ ∃ k : Nat, n = 2 ^ k) := by
  intro n
  induction n using Nat.strongRecOn with
  | ind n ih =>
    intro hn
    by_cases h1 : n = 1
    · subst h1
      constructor
      · intro _; exact ⟨0, rfl⟩
      · intro _; rfl
    · have hge2 : 2 ≤ n := by omega
      by_cases hodd : n % 2 = 1
      · constructor
        · intro hand
          have hdiv : (n &&& (n - 1)) / 2 = 0 := by rw [hand]
          rw [Nat.and_div_two_pow (n := 1)] at hdiv
          simp only [Nat.pow_one] at hdiv
          have hnd : (n - 1) / 2 = n / 2 := by omega
          rw [hnd, Nat.and_self] at hdiv
          omega
        · rintro ⟨k, hk⟩
          cases k with
          | zero => omega
          | succ k' =>
            have hev : (2 ^ (k' + 1)) % 2 = 0 := by rw [Nat.pow_succ]; omega
            omega
      · have hev : n % 2 = 0 := by omega
        have hmpos : 0 < n / 2 := by omega
        have hmlt : n / 2 < n := by omega
        have hstep : n &&& (n - 1) = 0 ↔ (n / 2) &&& (n / 2 - 1) = 0 := by
          have hmod0 : (n &&& (n - 1)) % 2 = 0 := by
            rw [Nat.and_mod_two_pow (n := 1)]
            simp only [Nat.pow_one, hev, Nat.zero_and]
          have hdiv : (n &&& (n - 1)) / 2 = (n / 2) &&& (n / 2 - 1) := by
            rw [Nat.and_div_two_pow (n := 1)]
            simp only [Nat.pow_one]
            have hnd : (n - 1) / 2 = n / 2 - 1 := by omega
            rw [hnd]
          constructor
          · intro h0; rw [← hdiv, h0]
          · intro h0; omega
        rw [hstep, ih (n / 2) hmlt hmpos]
        constructor
        · rintro ⟨k, hk⟩
          refine ⟨k + 1, ?_⟩
          rw [Nat.pow_succ]
          omega
        · rintro ⟨k, hk⟩
          cases k with
          | zero => omega
          | succ k' =>
            refine ⟨k', ?_⟩
            rw [Nat.pow_succ] at hk
            omega

private theorem pow2_le_max_fixnum_exp (k : Nat) (h : (2 : Int) ^ k ≤ 1152921504606846975) :
    k ≤ 59 := by
  by_cases hk : k ≤ 59
  · exact hk
  · exfalso
    have h60 : 60 ≤ k := by omega
    have hnat : (2 : Nat) ^ 60 ≤ (2 : Nat) ^ k := Nat.pow_le_pow_right (by omega) h60
    have hpow : (2 : Int) ^ 60 ≤ (2 : Int) ^ k := by exact_mod_cast hnat
    have hval : (2 : Int) ^ 60 = 1152921504606846976 := by decide
    omega

private theorem pow2_le_59_bound (k : Nat) (hk : k ≤ 59) :
    0 < (2 : Int) ^ k ∧ (2 : Int) ^ k ≤ 1152921504606846975 := by
  have hnat : (2 : Nat) ^ k ≤ (2 : Nat) ^ 59 := Nat.pow_le_pow_right (by omega) hk
  have hpos : (0 : Nat) < (2 : Nat) ^ k := Nat.pow_pos (by omega)
  have h59 : (2 : Nat) ^ 59 = 576460752303423488 := by decide
  have hcast : ((2 : Nat) ^ k : Int) = (2 : Int) ^ k := by simp
  omega

private theorem aFxWrap_eq_self (n : Int)
    (h1 : 0 ≤ n) (h2 : n < 1152921504606846976) :
    aFxWrap n = n := by
  unfold aFxWrap aFxModVal aFxHalf
  have hm : Int.emod n 2305843009213693952 = n := Int.emod_eq_of_lt h1 (by omega)
  rw [hm]; simp only [show ¬ (n ≥ 1152921504606846976) by omega, ↓reduceIte]

/-! ## Section 2: Pass 1 - Universal Primitives & Safety -/

/-- Exact flags validation bounds (`0 <= flags <= 31`), `FLAG-REQUIRE-GNU-STACK = 16`,
    and immediate `-1` rejection for any out-of-range flags value. -/
theorem elf64_flags_bounds_exact (flags : Int) :
    elf_checked_flag_require_gnu_stack_typed = 16 ∧
    (elf_checked_elf64_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 31) ∧
    (∀ (buf : List Int) (pos n maxP maxS : Int),
      (flags < 0 ∨ flags > 31) →
      elf_checked_elf64_validate_typed buf pos n flags maxP maxS = -1) := by
  refine ⟨rfl, ?_, ?_⟩
  · unfold elf_checked_elf64_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
  · intro buf pos n maxP maxS hbad
    unfold elf_checked_elf64_validate_typed elf_checked_elf64_flags_valid_p_typed
    have hfl : ((decide (flags ≥ 0)) && (decide (flags ≤ 31))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hfl, Bool.not_false, ↓reduceDIte, dite_eq_ite, ite_self, ↓reduceIte]

/-- Zero-stale-slot hygiene: `meta-fail` preserves length, writes `err` to `meta[0]`
    (`elf64-meta-rc = err`), and resets every remaining metadata slot `1..13` to `-1`. -/
theorem elf64_meta_fail_clears_all_slots (m : List Int) (err : Int)
    (hlen : aI64VecLenTyped m ≥ 14) :
    aI64VecLenTyped (elf_checked_meta_fail_typed m err) = aI64VecLenTyped m ∧
    elf_checked_elf64_meta_rc_typed (elf_checked_meta_fail_typed m err) = err ∧
    aI64VecRefTyped (elf_checked_meta_fail_typed m err) 0 = err ∧
    (∀ j : Int, 1 ≤ j → j ≤ 13 →
      aI64VecRefTyped (elf_checked_meta_fail_typed m err) j = -1) := by
  have hlen_f : aI64VecLenTyped (elf_checked_meta_fail_typed m err) = aI64VecLenTyped m := by
    unfold elf_checked_meta_fail_typed
    rw [meta_write_hi_len, meta_write_lo_len]
  have hnotlt : ¬ (aI64VecLenTyped m < 14) := by omega
  have hlo_len : aI64VecLenTyped (elf_checked_meta_write_lo_typed m err (-1) (-1) (-1) (-1) (-1) (-1)) =
      aI64VecLenTyped m := meta_write_lo_len m err (-1) (-1) (-1) (-1) (-1) (-1)
  have hhi_notlt : ¬ (aI64VecLenTyped (elf_checked_meta_write_lo_typed m err (-1) (-1) (-1) (-1) (-1) (-1)) < 14) := by
    omega
  have hslot0 : aI64VecRefTyped (elf_checked_meta_fail_typed m err) 0 = err := by
    unfold elf_checked_meta_fail_typed
    rw [elf_checked_meta_write_hi_typed]
    simp only [hhi_notlt, ↓reduceDIte]
    repeat (rw [put_i64_ref_ne _ _ 0 _ (by omega) (by omega)])
    rw [elf_checked_meta_write_lo_typed]
    simp only [hnotlt, ↓reduceDIte]
    repeat (rw [put_i64_ref_ne _ _ 0 _ (by omega) (by omega)])
    exact put_i64_ref_same m 0 err (by omega) (by omega)
  have hrc : elf_checked_elf64_meta_rc_typed (elf_checked_meta_fail_typed m err) = err := by
    unfold elf_checked_elf64_meta_rc_typed elf_checked_get_i64_typed
    have hlt' : ¬ (aI64VecLenTyped (elf_checked_meta_fail_typed m err) < 14) := by omega
    have hc : ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped (elf_checked_meta_fail_typed m err)))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [hlt', hc, ↓reduceDIte]
    exact hslot0
  refine ⟨hlen_f, hrc, hslot0, ?_⟩
  intro j hj1 hj13
  unfold elf_checked_meta_fail_typed
  rw [elf_checked_meta_write_hi_typed]
  simp only [hhi_notlt, ↓reduceDIte]
  have hcases : j = 1 ∨ j = 2 ∨ j = 3 ∨ j = 4 ∨ j = 5 ∨ j = 6 ∨ j = 7 ∨
                j = 8 ∨ j = 9 ∨ j = 10 ∨ j = 11 ∨ j = 12 ∨ j = 13 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl |
                     rfl | rfl | rfl | rfl | rfl | rfl
  · repeat (rw [put_i64_ref_ne _ _ 1 _ (by omega) (by omega)])
    rw [elf_checked_meta_write_lo_typed]; simp only [hnotlt, ↓reduceDIte]
    repeat (rw [put_i64_ref_ne _ _ 1 _ (by omega) (by omega)])
    exact put_i64_ref_same _ 1 (-1) (by omega) (by simp only [put_i64_len]; omega)
  · repeat (rw [put_i64_ref_ne _ _ 2 _ (by omega) (by omega)])
    rw [elf_checked_meta_write_lo_typed]; simp only [hnotlt, ↓reduceDIte]
    repeat (rw [put_i64_ref_ne _ _ 2 _ (by omega) (by omega)])
    exact put_i64_ref_same _ 2 (-1) (by omega) (by simp only [put_i64_len]; omega)
  · repeat (rw [put_i64_ref_ne _ _ 3 _ (by omega) (by omega)])
    rw [elf_checked_meta_write_lo_typed]; simp only [hnotlt, ↓reduceDIte]
    repeat (rw [put_i64_ref_ne _ _ 3 _ (by omega) (by omega)])
    exact put_i64_ref_same _ 3 (-1) (by omega) (by simp only [put_i64_len]; omega)
  · repeat (rw [put_i64_ref_ne _ _ 4 _ (by omega) (by omega)])
    rw [elf_checked_meta_write_lo_typed]; simp only [hnotlt, ↓reduceDIte]
    repeat (rw [put_i64_ref_ne _ _ 4 _ (by omega) (by omega)])
    exact put_i64_ref_same _ 4 (-1) (by omega) (by simp only [put_i64_len]; omega)
  · repeat (rw [put_i64_ref_ne _ _ 5 _ (by omega) (by omega)])
    rw [elf_checked_meta_write_lo_typed]; simp only [hnotlt, ↓reduceDIte]
    repeat (rw [put_i64_ref_ne _ _ 5 _ (by omega) (by omega)])
    exact put_i64_ref_same _ 5 (-1) (by omega) (by simp only [put_i64_len]; omega)
  · repeat (rw [put_i64_ref_ne _ _ 6 _ (by omega) (by omega)])
    rw [elf_checked_meta_write_lo_typed]; simp only [hnotlt, ↓reduceDIte]
    exact put_i64_ref_same _ 6 (-1) (by omega) (by simp only [put_i64_len]; omega)
  · repeat (rw [put_i64_ref_ne _ _ 7 _ (by omega) (by omega)])
    exact put_i64_ref_same _ 7 (-1) (by omega) (by simp only [put_i64_len, meta_write_lo_len]; omega)
  · repeat (rw [put_i64_ref_ne _ _ 8 _ (by omega) (by omega)])
    exact put_i64_ref_same _ 8 (-1) (by omega) (by simp only [put_i64_len, meta_write_lo_len]; omega)
  · repeat (rw [put_i64_ref_ne _ _ 9 _ (by omega) (by omega)])
    exact put_i64_ref_same _ 9 (-1) (by omega) (by simp only [put_i64_len, meta_write_lo_len]; omega)
  · repeat (rw [put_i64_ref_ne _ _ 10 _ (by omega) (by omega)])
    exact put_i64_ref_same _ 10 (-1) (by omega) (by simp only [put_i64_len, meta_write_lo_len]; omega)
  · repeat (rw [put_i64_ref_ne _ _ 11 _ (by omega) (by omega)])
    exact put_i64_ref_same _ 11 (-1) (by omega) (by simp only [put_i64_len, meta_write_lo_len]; omega)
  · repeat (rw [put_i64_ref_ne _ _ 12 _ (by omega) (by omega)])
    exact put_i64_ref_same _ 12 (-1) (by omega) (by simp only [put_i64_len, meta_write_lo_len]; omega)
  · exact put_i64_ref_same _ 13 (-1) (by omega) (by simp only [put_i64_len, meta_write_lo_len]; omega)

/-- Universal 61-bit-safe u64 reader bounds: rejects OOB spans or top byte `>= 16` (`>= 2^60`)
    with `-1`, and returns a value in `[0, 2^60 - 1]` for every valid in-range 8-byte span. -/
theorem elf64_read_u64_safe_61bit_bounds (buf : List Int) (pos end_ : Int) (be : Bool) :
    ((pos < 0 ∨ end_ < 0 ∨ pos > end_ ∨ end_ > aU8VecLenTyped buf ∨ end_ - pos < 8 ∨
      elf_checked_get_u8_typed buf (if be then pos else pos + 7) ≥ 16) →
      elf_checked_elf64_read_u64_safe_typed buf pos end_ be = -1) ∧
    ((0 ≤ pos ∧ pos + 8 ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf ∧
      elf_checked_get_u8_typed buf (if be then pos else pos + 7) < 16) →
      0 ≤ elf_checked_elf64_read_u64_safe_typed buf pos end_ be ∧
      elf_checked_elf64_read_u64_safe_typed buf pos end_ be ≤ 1152921504606846975) := by
  constructor
  · intro h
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
  · rintro ⟨hp0, hpe, hend, htop⟩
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

/-- Exact specification of the O(1) bitwise `elf64-pow2?` predicate:
    `elf64-pow2?(x) = true ↔ ∃ k ≤ 59, x = 2^k`. -/
theorem elf64_pow2_iff_exact_pow2 (x : Int) :
    elf_checked_elf64_pow2_p_typed x = true ↔ ∃ k : Nat, k ≤ 59 ∧ x = (2 : Int) ^ k := by
  unfold elf_checked_elf64_pow2_p_typed elf_checked_max_fixnum_typed
  by_cases hpos : x > 0
  · by_cases hle : x ≤ 1152921504606846975
    · simp only [hpos, hle, ↓reduceDIte, decide_eq_true_eq]
      have hwx : aFxWrap x = x := aFxWrap_eq_self x (by omega) (by omega)
      have hw1 : aFxWrap 1 = 1 := by decide
      have hsub : aFxSubInt x 1 = x - 1 := by
        unfold aFxSubInt
        rw [hwx, hw1]
        exact aFxWrap_eq_self (x - 1) (by omega) (by omega)
      have hmodx : Int.emod x aFxModVal = x := Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
      have hmodxm1 : Int.emod (x - 1) aFxModVal = x - 1 :=
        Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
      have hnat_and_lt : (x.toNat &&& (x - 1).toNat) < 1152921504606846976 := by
        have hle1 : (x.toNat &&& (x - 1).toNat) ≤ x.toNat := Nat.and_le_left
        omega
      have hand_eq : aFxAndInt x (aFxSubInt x 1) = ((x.toNat &&& (x - 1).toNat : Nat) : Int) := by
        rw [hsub]
        unfold aFxAndInt
        rw [hmodx, hmodxm1, Int.ofNat_eq_natCast]
        exact aFxWrap_eq_self _ (by omega) (by omega)
      rw [hand_eq]
      have hpred : (x - 1).toNat = x.toNat - 1 := by omega
      rw [hpred]
      have hiff_nat : ((x.toNat &&& (x.toNat - 1) : Nat) : Int) = 0 ↔ x.toNat &&& (x.toNat - 1) = 0 := by
        omega
      rw [hiff_nat, nat_and_pred_eq_zero_iff_pow2 x.toNat (by omega)]
      constructor
      · rintro ⟨k, hk⟩
        have hxk : x = (2 : Int) ^ k := by
          have : (x.toNat : Int) = x := by omega
          rw [← this, hk]; simp
        exact ⟨k, pow2_le_max_fixnum_exp k (by omega), hxk⟩
      · rintro ⟨k, _, hxk⟩
        refine ⟨k, ?_⟩
        have : (x.toNat : Int) = ((2 : Nat) ^ k : Int) := by
          have h1 : (x.toNat : Int) = x := by omega
          rw [h1, hxk]; simp
        exact_mod_cast this
    · simp only [hpos, hle, ↓reduceDIte, Bool.false_eq_true, false_iff]
      rintro ⟨k, hk, rfl⟩
      have hb := pow2_le_59_bound k hk
      omega
  · simp only [hpos, ↓reduceDIte, Bool.false_eq_true, false_iff]
    rintro ⟨k, hk, rfl⟩
    have hb := pow2_le_59_bound k hk
    omega

/-- Exact specification of `load-align-ok?`: enforces unconditional 4 KiB page congruence
    `p_vaddr % 4096 = p_offset % 4096` even when `p_align = 0` or `p_align = 1`, and for
    `p_align > 1` requires `p_align` to be a power of 2 in `[4096, 2^30]` with
    `p_vaddr % p_align = p_offset % p_align`. -/
theorem elf64_load_align_ok_spec (p_vaddr p_offset p_align : Int) :
    elf_checked_load_align_ok_p_typed p_vaddr p_offset p_align = true ↔
      Int.fmod p_vaddr 4096 = Int.fmod p_offset 4096 ∧
      (p_align = 0 ∨ p_align = 1 ∨
        (4096 ≤ p_align ∧ p_align ≤ 1073741824 ∧
         (∃ k : Nat, k ≤ 59 ∧ p_align = (2 : Int) ^ k) ∧
         Int.fmod p_vaddr p_align = Int.fmod p_offset p_align)) := by
  unfold elf_checked_load_align_ok_p_typed
  by_cases h4k : Int.fmod p_vaddr 4096 = Int.fmod p_offset 4096
  · simp only [h4k, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, true_and]
    by_cases h01 : p_align = 0 ∨ p_align = 1
    · have hb : ((decide (p_align = 0)) || (decide (p_align = 1))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h01
      simp only [hb, ↓reduceDIte, true_iff]
      rcases h01 with rfl | rfl
      · exact Or.inl rfl
      · exact Or.inr (Or.inl rfl)
    · have hb : ((decide (p_align = 0)) || (decide (p_align = 1))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hb, Bool.false_eq_true, ↓reduceDIte]
      have hnot01 : ¬ (p_align = 0) ∧ ¬ (p_align = 1) := by omega
      by_cases hlo : p_align < 4096
      · simp only [hlo, ↓reduceDIte, Bool.false_eq_true, false_iff]; omega
      · by_cases hhi : p_align > 1073741824
        · simp only [hlo, hhi, ↓reduceDIte, Bool.false_eq_true, false_iff]; omega
        · simp only [hlo, hhi, ↓reduceDIte]
          by_cases hp2 : elf_checked_elf64_pow2_p_typed p_align = true
          · simp only [hp2, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, decide_eq_true_eq]
            have hex := (elf64_pow2_iff_exact_pow2 p_align).mp hp2
            constructor
            · intro hmod; exact Or.inr (Or.inr ⟨by omega, by omega, hex, hmod⟩)
            · rintro (rfl | rfl | ⟨_, _, _, hmod⟩) <;> first | omega | exact hmod
          · have hp2f : elf_checked_elf64_pow2_p_typed p_align = false := by
              cases h : elf_checked_elf64_pow2_p_typed p_align
              · rfl
              · contradiction
            simp only [hp2f, Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
            rintro (rfl | rfl | ⟨_, _, hex, _⟩)
            · omega
            · omega
            · exact hp2 ((elf64_pow2_iff_exact_pow2 p_align).mpr hex)
  · simp only [h4k, decide_false, Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
    rintro ⟨h, _⟩; exact h

/-- Universal W^X, `PT_GNU_STACK`, and `PT_GNU_RELRO` security specification:
    - `wx-forbidden?` triggers iff `FLAG-ALLOW-WX` (bit 0) is clear and both `PF_W` (bit 1) and `PF_X` (bit 0) are set;
    - `PT_LOAD` with W+X or `p_flags ∉ [0..7]` is rejected with `-7` (never `0`);
    - `PT_GNU_STACK` with `PF_X` (when `FLAG-ALLOW-WX` clear) or `p_flags ∉ [0..7]` is rejected with `-7`;
    - `PT_GNU_RELRO` with W+X or `p_flags ∉ [0..7]` (e.g. `p_flags > 7`) is rejected with `-7`. -/
theorem elf64_wx_forbidden_and_gnu_relro_spec :
    (∀ p_flags flags : Int,
      elf_checked_wx_forbidden_p_typed p_flags flags = true ↔
        elf_checked_bit_set_p_typed flags 1 = false ∧
        elf_checked_bit_set_p_typed p_flags 2 = true ∧
        elf_checked_bit_set_p_typed p_flags 1 = true) ∧
    (∀ (n flags p_flags p_offset p_vaddr p_filesz p_memsz p_align va_end load_cnt max_va pep ppf : Int),
      (p_flags < 0 ∨ p_flags > 7 ∨ elf_checked_wx_forbidden_p_typed p_flags flags = true) →
      elf_checked_validate_pt_load_typed n flags p_flags p_offset p_vaddr p_filesz p_memsz
        p_align va_end load_cnt max_va pep ppf ≠ 0) ∧
    (∀ (buf : List Int) (pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align : Int),
      elf_checked_bit_set_p_typed seg_flags 2 = false →
      (p_flags < 0 ∨ p_flags > 7 ∨
        (elf_checked_bit_set_p_typed flags 1 = false ∧ elf_checked_bit_set_p_typed p_flags 1 = true)) →
      elf_checked_validate_other_phdr_typed buf pos n flags e_phoff e_phnum load_cnt seg_flags
        1685382481 p_flags p_offset p_filesz p_memsz p_align = -7) ∧
    (∀ (buf : List Int) (pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align : Int),
      (p_flags < 0 ∨ p_flags > 7 ∨ elf_checked_wx_forbidden_p_typed p_flags flags = true) →
      elf_checked_validate_other_phdr_typed buf pos n flags e_phoff e_phnum load_cnt seg_flags
        1685382482 p_flags p_offset p_filesz p_memsz p_align = -7) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro p_flags flags
    unfold elf_checked_wx_forbidden_p_typed
    cases hf : elf_checked_bit_set_p_typed flags 1 <;>
    cases hw : elf_checked_bit_set_p_typed p_flags 2 <;>
    cases hx : elf_checked_bit_set_p_typed p_flags 1 <;>
    simp
  · intro n flags p_flags p_offset p_vaddr p_filesz p_memsz p_align va_end load_cnt max_va pep ppf hbad
    unfold elf_checked_validate_pt_load_typed
    have hcond : (if _h : p_flags < 0 then true else
                  if _h : p_flags > 7 then true else
                  elf_checked_wx_forbidden_p_typed p_flags flags) = true := by
      rcases hbad with h1 | h2 | h3
      · simp only [h1, ↓reduceDIte]
      · by_cases h1 : p_flags < 0 <;> simp only [h1, h2, ↓reduceDIte]
      · by_cases h1 : p_flags < 0 <;> by_cases h2 : p_flags > 7 <;> simp only [h1, h2, h3, ↓reduceDIte]
    simp only [hcond, ↓reduceDIte]
    cases (if _h : p_filesz > p_memsz then true else
           if _h : p_memsz = 0 then true else
           if _h : p_offset > n then true else
           if _h : p_filesz > n - p_offset then true else
           if _h : elf_checked_bit_set_p_typed flags 4 = true then
             decide (va_end > elf_checked_user_va_limit_typed)
           else false) <;>
      simp only [Bool.false_eq_true, ↓reduceDIte] <;> omega
  · intro buf pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align hndup hbad
    unfold elf_checked_validate_other_phdr_typed
    simp only [show ¬ ((1685382481 : Int) = 3) by omega,
               show ¬ ((1685382481 : Int) = 7) by omega,
               show ¬ ((1685382481 : Int) = 6) by omega,
               show ¬ ((1685382481 : Int) = 2) by omega,
               ↓reduceDIte, hndup, Bool.false_eq_true]
    have hcond : (if _h : p_flags < 0 then true else
                  if _h : p_flags > 7 then true else
                  if _h : (!(elf_checked_bit_set_p_typed flags 1)) = true then
                    elf_checked_bit_set_p_typed p_flags 1
                  else false) = true := by
      rcases hbad with h1 | h2 | ⟨hf, hx⟩
      · simp only [h1, ↓reduceDIte]
      · by_cases h1 : p_flags < 0 <;> simp only [h1, h2, ↓reduceDIte]
      · by_cases h1 : p_flags < 0 <;> by_cases h2 : p_flags > 7 <;>
        simp only [h1, h2, hf, hx, Bool.not_false, ↓reduceDIte]
    simp only [hcond, ↓reduceDIte]
  · intro buf pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align hbad
    unfold elf_checked_validate_other_phdr_typed
    simp only [show ¬ ((1685382482 : Int) = 3) by omega,
               show ¬ ((1685382482 : Int) = 7) by omega,
               show ¬ ((1685382482 : Int) = 6) by omega,
               show ¬ ((1685382482 : Int) = 2) by omega,
               show ¬ ((1685382482 : Int) = 1685382481) by omega,
               ↓reduceDIte]
    have hcond : (if _h : p_flags < 0 then true else
                  if _h : p_flags > 7 then true else
                  elf_checked_wx_forbidden_p_typed p_flags flags) = true := by
      rcases hbad with h1 | h2 | h3
      · simp only [h1, ↓reduceDIte]
      · by_cases h1 : p_flags < 0 <;> simp only [h1, h2, ↓reduceDIte]
      · by_cases h1 : p_flags < 0 <;> by_cases h2 : p_flags > 7 <;> simp only [h1, h2, h3, ↓reduceDIte]
    simp only [hcond, ↓reduceDIte]

/-! ## Section 3: Pass 2 - Universal Structural Security Invariants -/

/-- Page-level W^X conflict is impossible: if a `PT_LOAD` segment (`load_cnt > 0`) shares
    a 4 KiB virtual page (`p_vaddr / 4096 = prev_end_page`) with the previous `PT_LOAD`
    segment and their combined permissions (`prev_p_flags | p_flags`) are W+X forbidden
    (`FLAG-ALLOW-WX` clear), `validate-pt-load` never accepts (`≠ 0`), and returns exact `-7`
    when earlier bounds/flags/align/ordering checks pass. -/
theorem elf64_page_wx_conflict_impossible
    (n flags p_flags p_offset p_vaddr p_filesz p_memsz p_align va_end
     load_cnt max_va prev_end_page prev_p_flags : Int)
    (hcnt : load_cnt > 0)
    (hpage : Int.fdiv p_vaddr 4096 = prev_end_page)
    (hwx : elf_checked_wx_forbidden_p_typed
             (elf_checked_or_flags_typed prev_p_flags p_flags) flags = true) :
    elf_checked_validate_pt_load_typed n flags p_flags p_offset p_vaddr p_filesz p_memsz
      p_align va_end load_cnt max_va prev_end_page prev_p_flags ≠ 0 ∧
    (p_filesz ≤ p_memsz → p_memsz ≠ 0 → p_offset ≤ n → p_filesz ≤ n - p_offset →
     (elf_checked_bit_set_p_typed flags 4 = true → va_end ≤ elf_checked_user_va_limit_typed) →
     0 ≤ p_flags → p_flags ≤ 7 →
     elf_checked_wx_forbidden_p_typed p_flags flags = false →
     elf_checked_load_align_ok_p_typed p_vaddr p_offset p_align = true →
     max_va ≤ p_vaddr →
     elf_checked_validate_pt_load_typed n flags p_flags p_offset p_vaddr p_filesz p_memsz
       p_align va_end load_cnt max_va prev_end_page prev_p_flags = -7) := by
  constructor
  · unfold elf_checked_validate_pt_load_typed
    simp only [hcnt, hpage, hwx, ↓reduceDIte]
    cases (if _h : p_filesz > p_memsz then true else
           if _h : p_memsz = 0 then true else
           if _h : p_offset > n then true else
           if _h : p_filesz > n - p_offset then true else
           if _h : elf_checked_bit_set_p_typed flags 4 = true then
             decide (va_end > elf_checked_user_va_limit_typed)
           else false) <;> simp only [Bool.false_eq_true, ↓reduceDIte]
    · cases (if _h : p_flags < 0 then true else
             if _h : p_flags > 7 then true else
             elf_checked_wx_forbidden_p_typed p_flags flags) <;> simp only [Bool.false_eq_true, ↓reduceDIte]
      · cases elf_checked_load_align_ok_p_typed p_vaddr p_offset p_align <;> simp only [Bool.not_true, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
        · omega
        · cases decide (p_vaddr < max_va) <;> simp only [Bool.and_true, Bool.and_false, Bool.false_eq_true, decide_true, ↓reduceDIte] <;> omega
      · omega
    · omega
  · intro hfm hmz hon hfn huva hpf0 hpf7 hwx0 halign hord
    unfold elf_checked_validate_pt_load_typed
    have h6 : (if _h : p_filesz > p_memsz then true else
               if _h : p_memsz = 0 then true else
               if _h : p_offset > n then true else
               if _h : p_filesz > n - p_offset then true else
               if _h : elf_checked_bit_set_p_typed flags 4 = true then
                 decide (va_end > elf_checked_user_va_limit_typed)
               else false) = false := by
      simp only [show ¬ (p_filesz > p_memsz) by omega,
                 show ¬ (p_memsz = 0) by omega,
                 show ¬ (p_offset > n) by omega,
                 show ¬ (p_filesz > n - p_offset) by omega, ↓reduceDIte]
      by_cases hb4 : elf_checked_bit_set_p_typed flags 4 = true
      · have hle := huva hb4
        simp only [hb4, ↓reduceDIte, decide_eq_false_iff_not]; omega
      · simp only [hb4, Bool.false_eq_true, ↓reduceDIte]
    have h7 : (if _h : p_flags < 0 then true else
               if _h : p_flags > 7 then true else
               elf_checked_wx_forbidden_p_typed p_flags flags) = false := by
      simp only [show ¬ (p_flags < 0) by omega, show ¬ (p_flags > 7) by omega, hwx0, ↓reduceDIte]
    simp only [h6, h7, halign, show ¬ (p_vaddr < max_va) by omega, hcnt, hpage, hwx,
               decide_false, Bool.and_false, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]

/-- `finish-phdrs` rejects missing `PT_GNU_STACK` (`seg_flags` bit 2 clear) with `-7`
    whenever `FLAG-ALLOW-WX` is clear and either `e_type = ET_DYN (3)` or
    `FLAG-REQUIRE-GNU-STACK (16)` is set. -/
theorem elf64_et_dyn_and_flag_require_gnu_stack
    (e_type flags e_entry load_cnt min_va max_va seg_flags : Int)
    (entry_ok phdr_mapped : Bool) (interp_off interp_len : Int) (m : List Int)
    (hlen : aI64VecLenTyped m ≥ 14)
    (hphmap : elf_checked_bit_set_p_typed seg_flags 32 = true → phdr_mapped = true)
    (hload : e_type ≠ 1 → load_cnt ≠ 0)
    (hentry : e_entry > 0 → entry_ok = true)
    (hnowx : elf_checked_bit_set_p_typed flags 1 = false)
    (hreq : e_type = 3 ∨ elf_checked_bit_set_p_typed flags 16 = true)
    (hnostk : elf_checked_bit_set_p_typed seg_flags 2 = false) :
    elf_checked_finish_phdrs_typed e_type flags e_entry load_cnt min_va max_va seg_flags
      entry_ok phdr_mapped interp_off interp_len m = elf_checked_meta_fail_typed m (-7) ∧
    elf_checked_elf64_meta_rc_typed
      (elf_checked_finish_phdrs_typed e_type flags e_entry load_cnt min_va max_va seg_flags
        entry_ok phdr_mapped interp_off interp_len m) = -7 := by
  have h12 : ((elf_checked_bit_set_p_typed seg_flags 32) && (!phdr_mapped)) = false := by
    cases hs : elf_checked_bit_set_p_typed seg_flags 32
    · rfl
    · have hp := hphmap hs; simp [hp]
  have h10a : ((!(decide (e_type = 1))) && (decide (load_cnt = 0))) = false := by
    by_cases h1 : e_type = 1
    · simp [h1]
    · have hl := hload h1; simp [h1, hl]
  have h10b : ((decide (e_entry > 0)) && (!entry_ok)) = false := by
    by_cases he : e_entry > 0
    · have hok := hentry he; simp [he, hok]
    · simp [he]
  have hreq' : (if _h : e_type = 3 then true else elf_checked_bit_set_p_typed flags 16) = true := by
    rcases hreq with rfl | h16
    · simp only [↓reduceDIte]
    · by_cases h3 : e_type = 3 <;> simp only [h3, h16, ↓reduceDIte]
  have hres : elf_checked_finish_phdrs_typed e_type flags e_entry load_cnt min_va max_va seg_flags
      entry_ok phdr_mapped interp_off interp_len m = elf_checked_meta_fail_typed m (-7) := by
    unfold elf_checked_finish_phdrs_typed
    simp only [h12, h10a, h10b, hnowx, hreq', hnostk, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
  refine ⟨hres, ?_⟩
  rw [hres]
  exact (elf64_meta_fail_clears_all_slots m (-7) hlen).2.1

/-- Direct proof on the ACTUAL extracted `elf_checked_validate_pt_load_typed` and
    `elf_checked_scan_phdrs_loop_typed`:
    1. Accepting a `PT_LOAD` segment (`validate_pt_load_typed = 0`) implies `p_memsz > 0`,
       `p_filesz ≤ p_memsz`, `load_align_ok? = true`, and `(load_cnt > 0 → max_va ≤ p_vaddr)`.
    2. In `scan_phdrs_loop_typed` at any `PT_LOAD` step (`p_type = 1`, `i < e_phnum`, `rem > 0`):
       - if `load_cnt > 0` and `p_vaddr < max_va`, the loop immediately fails with `meta-fail m err` (`err < 0`);
       - if the step is accepted (`va_end ≥ 0` and `validate_pt_load_typed = 0`), then
         `p_vaddr ≥ 0`, `va_end = p_vaddr + p_memsz > p_vaddr`,
         `load_cnt > 0 → max_va ≤ p_vaddr` (so `[min_va, max_va)` and `[p_vaddr, va_end)` are
         strictly pairwise disjoint: `∀ a, a < max_va → ¬(p_vaddr ≤ a ∧ a < va_end)`),
         and `scan_phdrs_loop_typed` advances `max_va' = va_end > max_va` with `load_cnt' = load_cnt + 1`. -/
theorem elf64_scan_phdrs_pt_load_ascending_sound :
    (∀ (n flags p_flags p_offset p_vaddr p_filesz p_memsz p_align va_end
        load_cnt max_va pep ppf : Int),
      elf_checked_validate_pt_load_typed n flags p_flags p_offset p_vaddr p_filesz p_memsz
        p_align va_end load_cnt max_va pep ppf = 0 →
      p_filesz ≤ p_memsz ∧ p_memsz ≠ 0 ∧ p_offset ≤ n ∧ p_filesz ≤ n - p_offset ∧
      0 ≤ p_flags ∧ p_flags ≤ 7 ∧
      elf_checked_load_align_ok_p_typed p_vaddr p_offset p_align = true ∧
      (load_cnt > 0 → max_va ≤ p_vaddr)) ∧
    (∀ (buf : List Int) (pos n : Int) (be : Bool)
       (flags e_type e_entry e_phoff e_phnum i load_cnt min_va max_va pep ppf seg_flags : Int)
       (entry_ok phdr_mapped : Bool) (phdr_va phdr_memsz interp_off interp_len : Int) (m : List Int)
       (rem : Int) (hrem : rem ≥ 0) (_hilt : i < e_phnum) (hrempos : rem > 0),
      let off := (pos + e_phoff) + i * 56
      let p_type := elf_checked_read_u32_typed buf off be
      let p_flags := elf_checked_read_u32_typed buf (off + 4) be
      let p_offset := elf_checked_read_u64_at_typed buf (off + 8) be
      let p_vaddr := elf_checked_read_u64_at_typed buf (off + 16) be
      let p_paddr := elf_checked_read_u64_at_typed buf (off + 24) be
      let p_filesz := elf_checked_read_u64_at_typed buf (off + 32) be
      let p_memsz := elf_checked_read_u64_at_typed buf (off + 40) be
      let p_align := elf_checked_read_u64_at_typed buf (off + 48) be
      let va_end := if _h : ((decide (p_vaddr < 0)) || (decide (p_memsz < 0))) = true then -1
                    else elf_checked_add_bounded_typed p_vaddr p_memsz
      p_type = 1 →
      (p_offset ≥ 0 ∧ p_vaddr ≥ 0 ∧ p_paddr ≥ 0 ∧ p_filesz ≥ 0 ∧ p_memsz ≥ 0 ∧ p_align ≥ 0 ∧ va_end ≥ 0 →
       elf_checked_validate_pt_load_typed n flags p_flags p_offset p_vaddr p_filesz p_memsz
         p_align va_end load_cnt max_va pep ppf = 0 →
       va_end = p_vaddr + p_memsz ∧ p_vaddr < va_end ∧
       (load_cnt > 0 →
         max_va ≤ p_vaddr ∧ max_va < va_end ∧
         (∀ a : Int, a < max_va → ¬ (p_vaddr ≤ a ∧ a < va_end))) ∧
       elf_checked_scan_phdrs_loop_typed buf pos n be flags e_type e_entry e_phoff e_phnum
         i load_cnt min_va max_va pep ppf seg_flags entry_ok phdr_mapped phdr_va phdr_memsz
         interp_off interp_len m rem hrem =
       elf_checked_scan_phdrs_loop_typed buf pos n be flags e_type e_entry e_phoff e_phnum
         (i + 1) (load_cnt + 1) (if load_cnt = 0 then p_vaddr else min_va) va_end
         (Int.fdiv (va_end - 1) 4096)
         (if (decide (load_cnt > 0) && decide (Int.fdiv (va_end - 1) 4096 = pep)) = true
          then elf_checked_or_flags_typed ppf p_flags else p_flags)
         (if elf_checked_phdr_seg_flag_bit_typed 1 p_flags > 0
          then elf_checked_set_bit_typed seg_flags (elf_checked_phdr_seg_flag_bit_typed 1 p_flags)
          else seg_flags)
         (if entry_ok = true then true
          else if elf_checked_bit_set_p_typed p_flags 1 = true then
            if e_entry > 0 then if p_vaddr ≤ e_entry then decide (e_entry < va_end) else false else false
          else false)
         (if phdr_mapped = true then true
          else if elf_checked_bit_set_p_typed seg_flags 32 = true then
            elf_checked_phdr_covered_by_load_p_typed p_offset p_vaddr p_filesz p_memsz
              e_phoff phdr_va (e_phnum * 56) phdr_memsz
          else false)
         phdr_va phdr_memsz
         interp_off interp_len m (rem - 1) (by omega))) := by
  have hload_ok :
      ∀ (n flags p_flags p_offset p_vaddr p_filesz p_memsz p_align va_end
         load_cnt max_va pep ppf : Int),
        elf_checked_validate_pt_load_typed n flags p_flags p_offset p_vaddr p_filesz p_memsz
          p_align va_end load_cnt max_va pep ppf = 0 →
        p_filesz ≤ p_memsz ∧ p_memsz ≠ 0 ∧ p_offset ≤ n ∧ p_filesz ≤ n - p_offset ∧
        0 ≤ p_flags ∧ p_flags ≤ 7 ∧
        elf_checked_load_align_ok_p_typed p_vaddr p_offset p_align = true ∧
        (load_cnt > 0 → max_va ≤ p_vaddr) := by
    intro n flags p_flags p_offset p_vaddr p_filesz p_memsz p_align va_end load_cnt max_va pep ppf hok
    unfold elf_checked_validate_pt_load_typed at hok
    have hfm : p_filesz ≤ p_memsz := by
      by_cases hc : p_filesz > p_memsz
      · simp only [hc, ↓reduceDIte] at hok; omega
      · omega
    simp only [show ¬ (p_filesz > p_memsz) by omega, ↓reduceDIte] at hok
    have hmz : p_memsz ≠ 0 := by
      by_cases hc : p_memsz = 0
      · simp only [hc, ↓reduceDIte] at hok; omega
      · exact hc
    simp only [hmz, ↓reduceDIte] at hok
    have hon : p_offset ≤ n := by
      by_cases hc : p_offset > n
      · simp only [hc, ↓reduceDIte] at hok; omega
      · omega
    simp only [show ¬ (p_offset > n) by omega, ↓reduceDIte] at hok
    have hfn : p_filesz ≤ n - p_offset := by
      by_cases hc : p_filesz > n - p_offset
      · simp only [hc, ↓reduceDIte] at hok; omega
      · omega
    simp only [show ¬ (p_filesz > n - p_offset) by omega, ↓reduceDIte] at hok
    have huva : (if _h : elf_checked_bit_set_p_typed flags 4 = true then
                   decide (va_end > elf_checked_user_va_limit_typed) else false) = false := by
      cases hc : (if _h : elf_checked_bit_set_p_typed flags 4 = true then
                    decide (va_end > elf_checked_user_va_limit_typed) else false)
      · rfl
      · simp only [hc, ↓reduceDIte] at hok; omega
    simp only [huva, Bool.false_eq_true, ↓reduceDIte] at hok
    have hpf0 : 0 ≤ p_flags := by
      by_cases hc : p_flags < 0
      · simp only [hc, ↓reduceDIte] at hok; omega
      · omega
    simp only [show ¬ (p_flags < 0) by omega, ↓reduceDIte] at hok
    have hpf7 : p_flags ≤ 7 := by
      by_cases hc : p_flags > 7
      · simp only [hc, ↓reduceDIte] at hok; omega
      · omega
    simp only [show ¬ (p_flags > 7) by omega, ↓reduceDIte] at hok
    have hwx : elf_checked_wx_forbidden_p_typed p_flags flags = false := by
      cases hc : elf_checked_wx_forbidden_p_typed p_flags flags
      · rfl
      · simp only [hc, ↓reduceDIte] at hok; omega
    simp only [hwx, Bool.false_eq_true, ↓reduceDIte] at hok
    have hal : elf_checked_load_align_ok_p_typed p_vaddr p_offset p_align = true := by
      cases hc : elf_checked_load_align_ok_p_typed p_vaddr p_offset p_align
      · simp only [hc, Bool.not_false, ↓reduceDIte] at hok; omega
      · rfl
    simp only [hal, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok
    have hord : load_cnt > 0 → max_va ≤ p_vaddr := by
      intro hlc
      by_cases hc : p_vaddr < max_va
      · simp only [hlc, hc, decide_true, Bool.and_true, ↓reduceDIte] at hok; omega
      · omega
    exact ⟨hfm, hmz, hon, hfn, hpf0, hpf7, hal, hord⟩
  refine ⟨hload_ok, ?_⟩
  intro buf pos n be flags e_type e_entry e_phoff e_phnum i load_cnt min_va max_va pep ppf seg_flags
        entry_ok phdr_mapped phdr_va phdr_memsz interp_off interp_len m rem hrem hilt hrempos
        off p_type p_flags p_offset p_vaddr p_paddr p_filesz p_memsz p_align va_end hpt1
        ⟨ho0, hv0, hp0, hf0, hm0, ha0, hve0⟩ hval0
  have hinv := hload_ok n flags p_flags p_offset p_vaddr p_filesz p_memsz p_align va_end
                 load_cnt max_va pep ppf hval0
  have hva_eq : va_end = p_vaddr + p_memsz := by
    have hnb : ((decide (p_vaddr < 0)) || (decide (p_memsz < 0))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hve' : va_end = elf_checked_add_bounded_typed p_vaddr p_memsz := by
      dsimp only [va_end]; simp only [hnb, Bool.false_eq_true, ↓reduceDIte]
    rw [hve'] at hve0 ⊢
    unfold elf_checked_add_bounded_typed at hve0 ⊢
    simp only [show ¬ (p_vaddr < 0) by omega, show ¬ (p_memsz < 0) by omega, ↓reduceDIte] at hve0 ⊢
    by_cases hov : p_vaddr > elf_checked_max_fixnum_typed - p_memsz
    · simp only [hov, decide_true, ↓reduceDIte] at hve0; omega
    · simp only [hov, decide_false, Bool.false_eq_true, ↓reduceDIte]
  have hvlt : p_vaddr < va_end := by omega
  have hdisj : load_cnt > 0 → max_va ≤ p_vaddr ∧ max_va < va_end ∧
      (∀ a : Int, a < max_va → ¬ (p_vaddr ≤ a ∧ a < va_end)) := by
    intro hlc
    have hle := hinv.2.2.2.2.2.2.2 hlc
    exact ⟨hle, by omega, by intro a ha; omega⟩
  refine ⟨hva_eq, hvlt, hdisj, ?_⟩
  rw [elf_checked_scan_phdrs_loop_typed]
  have hni : ¬ (i ≥ e_phnum) := by omega
  have hnr : ¬ (rem ≤ 0) := by omega
  have hnonneg : (((((((decide (p_offset < 0)) || (decide (p_vaddr < 0))) || (decide (p_paddr < 0))) ||
                     (decide (p_filesz < 0))) || (decide (p_memsz < 0))) || (decide (p_align < 0))) ||
                   (decide (va_end < 0))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  dsimp only [off, p_type, p_flags, p_offset, p_vaddr, p_paddr, p_filesz, p_memsz, p_align, va_end] at hpt1 hnonneg hval0 ⊢
  simp only [hni, hnr, hnonneg, hpt1, hval0, show ¬ ((0 : Int) < 0) by omega,
             show ¬ ((1 : Int) = 6) by omega, show ¬ ((1 : Int) = 3) by omega,
             Bool.false_eq_true, Bool.true_and, decide_true, ↓reduceDIte]
  congr 1 <;> first | rfl | (by_cases hc : load_cnt = 0 <;> simp [hc]) | (cases entry_ok <;> rfl) | (cases phdr_mapped <;> rfl)

/-- Universal non-`PT_LOAD` PHDR security specification (`validate-other-phdr`):
    - `PT_INTERP` (3): duplicate, after `PT_LOAD`, `filesz < 2`, `filesz > 4096` -> `-11`;
      non-leading `'/'` or missing trailing NUL -> `validate-interp-str? = false`;
      `..` path traversal transitions (`'.'` -> `1`, `'..'` -> `2`, `'/'` after `'..'` -> `-1`);
    - `PT_TLS` (7): duplicate, `filesz > memsz`, or non-pow2 `p_align > 1` -> `-12`;
    - `PT_PHDR` (6): duplicate, after `PT_LOAD`, `p_offset ≠ e_phoff`, or `p_filesz ≠ e_phnum * 56` -> `-12`;
    - `PT_DYNAMIC` (2): duplicate -> `-12`;
    - `PT_GNU_STACK` (1685382481): duplicate -> `-12`. -/
theorem elf64_validate_other_phdr_security :
    (∀ (buf : List Int) (pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align : Int),
      (elf_checked_bit_set_p_typed seg_flags 64 = true ∨ load_cnt > 0 ∨ p_filesz < 2 ∨ p_filesz > 4096) →
      elf_checked_validate_other_phdr_typed buf pos n flags e_phoff e_phnum load_cnt seg_flags
        3 p_flags p_offset p_filesz p_memsz p_align = -11) ∧
    (∀ (buf : List Int) (start filesz : Int),
      (filesz < 2 ∨ filesz > 4096 ∨ elf_checked_get_u8_typed buf start ≠ 47 ∨
       elf_checked_get_u8_typed buf (start + (filesz - 1)) ≠ 0) →
      elf_checked_validate_interp_str_p_typed buf start filesz = false) ∧
    (elf_checked_interp_next_state_typed 46 0 = 1 ∧
     elf_checked_interp_next_state_typed 46 1 = 2 ∧
     elf_checked_interp_next_state_typed 47 2 = -1) ∧
    (∀ (buf : List Int) (pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align : Int),
      (elf_checked_bit_set_p_typed seg_flags 16 = true ∨ p_filesz > p_memsz ∨
       (p_align > 1 ∧ elf_checked_elf64_pow2_p_typed p_align = false)) →
      elf_checked_validate_other_phdr_typed buf pos n flags e_phoff e_phnum load_cnt seg_flags
        7 p_flags p_offset p_filesz p_memsz p_align = -12) ∧
    (∀ (buf : List Int) (pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align : Int),
      (elf_checked_bit_set_p_typed seg_flags 32 = true ∨ load_cnt > 0 ∨
       p_offset ≠ e_phoff ∨ p_filesz ≠ e_phnum * 56 ∨ p_memsz > e_phnum * 56) →
      elf_checked_validate_other_phdr_typed buf pos n flags e_phoff e_phnum load_cnt seg_flags
        6 p_flags p_offset p_filesz p_memsz p_align = -12) ∧
    (∀ (buf : List Int) (pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align : Int),
      elf_checked_bit_set_p_typed seg_flags 8 = true →
      elf_checked_validate_other_phdr_typed buf pos n flags e_phoff e_phnum load_cnt seg_flags
        2 p_flags p_offset p_filesz p_memsz p_align = -12) ∧
    (∀ (buf : List Int) (pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align : Int),
      elf_checked_bit_set_p_typed seg_flags 2 = true →
      elf_checked_validate_other_phdr_typed buf pos n flags e_phoff e_phnum load_cnt seg_flags
        1685382481 p_flags p_offset p_filesz p_memsz p_align = -12) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro buf pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align hbad
    unfold elf_checked_validate_other_phdr_typed
    have hc : ((((elf_checked_bit_set_p_typed seg_flags 64) || (decide (load_cnt > 0))) ||
                (decide (p_filesz < 2))) || (decide (p_filesz > 4096))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases hbad with h | h | h | h
      · exact Or.inl (Or.inl (Or.inl h))
      · exact Or.inl (Or.inl (Or.inr h))
      · exact Or.inl (Or.inr h)
      · exact Or.inr h
    simp only [hc, ↓reduceDIte]
  · intro buf start filesz hbad
    unfold elf_checked_validate_interp_str_p_typed
    rcases hbad with h1 | h2 | h3 | h4
    · simp only [h1, ↓reduceDIte]
    · by_cases h1 : filesz < 2 <;> simp only [h1, h2, ↓reduceDIte]
    · by_cases h1 : filesz < 2 <;> by_cases h2 : filesz > 4096 <;>
      simp only [h1, h2, h3, decide_false, Bool.not_false, ↓reduceDIte]
    · by_cases h1 : filesz < 2 <;> by_cases h2 : filesz > 4096 <;>
      by_cases h3 : elf_checked_get_u8_typed buf start = 47 <;>
      simp only [h1, h2, h3, h4, decide_true, decide_false, Bool.not_true, Bool.not_false,
                 Bool.false_eq_true, ↓reduceDIte]
  · decide
  · intro buf pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align hbad
    unfold elf_checked_validate_other_phdr_typed
    simp only [show ¬ ((7 : Int) = 3) by omega, ↓reduceDIte]
    have hc : (if _h : elf_checked_bit_set_p_typed seg_flags 16 = true then true else
               if _h : p_filesz > p_memsz then true else
               if _h : p_align > 1 then !elf_checked_elf64_pow2_p_typed p_align else false) = true := by
      rcases hbad with h1 | h2 | ⟨h3, h4⟩
      · simp only [h1, ↓reduceDIte]
      · by_cases h1 : elf_checked_bit_set_p_typed seg_flags 16 = true <;>
        simp only [h1, h2, Bool.false_eq_true, ↓reduceDIte]
      · by_cases h1 : elf_checked_bit_set_p_typed seg_flags 16 = true <;>
        by_cases h2 : p_filesz > p_memsz <;>
        simp only [h1, h2, h3, h4, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
    simp only [hc, ↓reduceDIte]
  · intro buf pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align hbad
    unfold elf_checked_validate_other_phdr_typed
    simp only [show ¬ ((6 : Int) = 3) by omega, show ¬ ((6 : Int) = 7) by omega, ↓reduceDIte]
    by_cases hc : ((((elf_checked_bit_set_p_typed seg_flags 32) || (decide (load_cnt > 0))) ||
                    (!decide (p_offset = e_phoff))) || (!decide (p_filesz = e_phnum * 56))) = true
    · simp only [hc, ↓reduceDIte]
    · simp only [Bool.not_eq_true, Bool.or_eq_false_iff, Bool.not_eq_false',
                 decide_eq_false_iff_not, decide_eq_true_eq] at hc
      have hgt : p_memsz > e_phnum * 56 := by
        rcases hbad with h | h | h | h | h
        · exact False.elim (by rw [hc.1.1.1] at h; cases h)
        · exact False.elim (hc.1.1.2 h)
        · exact False.elim (h hc.1.2)
        · exact False.elim (h hc.2)
        · exact h
      have h1 : ((((elf_checked_bit_set_p_typed seg_flags 32) || (decide (load_cnt > 0))) ||
                  (!decide (p_offset = e_phoff))) || (!decide (p_filesz = e_phnum * 56))) = false := by
        simp only [Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not, decide_eq_true_eq]
        exact hc
      simp only [h1, Bool.false_eq_true, ↓reduceDIte,
                 show ¬ (p_filesz > p_memsz) by omega,
                 show ¬ (p_memsz = e_phnum * 56) by omega,
                 decide_false, Bool.not_false]
  · intro buf pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align hdup
    unfold elf_checked_validate_other_phdr_typed
    simp only [show ¬ ((2 : Int) = 3) by omega, show ¬ ((2 : Int) = 7) by omega,
               show ¬ ((2 : Int) = 6) by omega, hdup, ↓reduceDIte]
  · intro buf pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align hdup
    unfold elf_checked_validate_other_phdr_typed
    simp only [show ¬ ((1685382481 : Int) = 3) by omega, show ¬ ((1685382481 : Int) = 7) by omega,
               show ¬ ((1685382481 : Int) = 6) by omega, show ¬ ((1685382481 : Int) = 2) by omega,
               hdup, ↓reduceDIte]

/-- Universal SHDR security specification directly on `elf_checked_scan_shdrs_loop_typed`:
    at any active section `i < e_shnum` (`rem > 0`), rejects with exact `-13` if any 64-bit
    field overflows 61-bit fixnum (`< 0`), `shdr[0]` (`SHT_NULL`) has any non-zero
    `sh_type`/`sh_flags`/`sh_offset`/`sh_size`, any non-`SHT_NOBITS` section is OOB, or
    `sh_addralign > 1` is not a power of 2 or does not divide `sh_addr`. -/
theorem elf64_shdr_security
    (buf : List Int) (pos n : Int) (be : Bool)
    (e_shoff e_shnum i rem : Int) (hrem : rem ≥ 0)
    (hilt : i < e_shnum) (hrempos : rem > 0) :
    let off := (pos + e_shoff) + i * 64
    let sh_type := elf_checked_read_u32_typed buf (off + 4) be
    let sh_flags := elf_checked_read_u64_at_typed buf (off + 8) be
    let sh_addr := elf_checked_read_u64_at_typed buf (off + 16) be
    let sh_offset := elf_checked_read_u64_at_typed buf (off + 24) be
    let sh_size := elf_checked_read_u64_at_typed buf (off + 32) be
    let sh_align := elf_checked_read_u64_at_typed buf (off + 48) be
    let sh_entsz := elf_checked_read_u64_at_typed buf (off + 56) be
    ((sh_flags < 0 ∨ sh_addr < 0 ∨ sh_offset < 0 ∨ sh_size < 0 ∨ sh_align < 0 ∨ sh_entsz < 0) ∨
     (i = 0 ∧ (sh_type ≠ 0 ∨ sh_flags ≠ 0 ∨ sh_offset ≠ 0 ∨ sh_size ≠ 0)) ∨
     (sh_type ≠ 8 ∧ (sh_offset > n ∨ sh_size > n - sh_offset)) ∨
     (sh_align > 1 ∧ (elf_checked_elf64_pow2_p_typed sh_align = false ∨ Int.fmod sh_addr sh_align ≠ 0))) →
    elf_checked_scan_shdrs_loop_typed buf pos n be e_shoff e_shnum i rem hrem = -13 := by
  intro off sh_type sh_flags sh_addr sh_offset sh_size sh_align sh_entsz hbad
  rw [elf_checked_scan_shdrs_loop_typed]
  simp only [show ¬ (i ≥ e_shnum) by omega, show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
  change (if _h : ((((((decide (sh_flags < 0)) || (decide (sh_addr < 0))) || (decide (sh_offset < 0))) ||
                     (decide (sh_size < 0))) || (decide (sh_align < 0))) || (decide (sh_entsz < 0))) = true
          then -13
          else if _h : ((decide (i = 0)) && ((((!decide (sh_type = 0)) || (!decide (sh_flags = 0))) ||
                        (!decide (sh_offset = 0))) || (!decide (sh_size = 0)))) = true
          then -13
          else if _h : ((!decide (sh_type = 8)) && ((decide (sh_offset > n)) || (decide (sh_size > n - sh_offset)))) = true
          then -13
          else if _h : (if _h : sh_align > 1 then
                          (!elf_checked_elf64_pow2_p_typed sh_align) || (!decide (Int.fmod sh_addr sh_align = 0))
                        else false) = true
          then -13
          else elf_checked_scan_shdrs_loop_typed buf pos n be e_shoff e_shnum (i + 1) (rem - 1) (by omega)) = -13
  rcases hbad with h1 | h2 | h3 | h4
  · have hc1 : ((((((decide (sh_flags < 0)) || (decide (sh_addr < 0))) || (decide (sh_offset < 0))) ||
                  (decide (sh_size < 0))) || (decide (sh_align < 0))) || (decide (sh_entsz < 0))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases h1 with h | h | h | h | h | h <;> omega
    simp only [hc1, ↓reduceDIte]
  · have hc2 : ((decide (i = 0)) && ((((!decide (sh_type = 0)) || (!decide (sh_flags = 0))) ||
                (!decide (sh_offset = 0))) || (!decide (sh_size = 0)))) = true := by
      simp only [Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true',
                 decide_eq_true_eq, decide_eq_false_iff_not]
      refine ⟨h2.1, ?_⟩
      rcases h2.2 with h | h | h | h
      · exact Or.inl (Or.inl (Or.inl h))
      · exact Or.inl (Or.inl (Or.inr h))
      · exact Or.inl (Or.inr h)
      · exact Or.inr h
    simp only [hc2, ↓reduceDIte]
    split <;> rfl
  · have hc3 : ((!decide (sh_type = 8)) && ((decide (sh_offset > n)) || (decide (sh_size > n - sh_offset)))) = true := by
      simp only [Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true',
                 decide_eq_true_eq, decide_eq_false_iff_not]
      exact h3
    simp only [hc3, ↓reduceDIte]
    split
    · rfl
    · split <;> rfl
  · have hc4 : (if _h : sh_align > 1 then
                  (!elf_checked_elf64_pow2_p_typed sh_align) || (!decide (Int.fmod sh_addr sh_align = 0))
                else false) = true := by
      simp only [h4.1, ↓reduceDIte, Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]
      exact h4.2
    simp only [hc4, ↓reduceDIte]
    split
    · rfl
    · split
      · rfl
      · split <;> rfl

/-- All 3 checked ELF64 encoders (`ehdr`, `phdr`, `minimal-exec`) leave `dst` completely
    untouched (`= dst`) on any negative check result, and their checkers enforce
    `SHN_LORESERVE` (`>= 65280` -> `-4`) and `PT_GNU_STACK`/`PT_GNU_RELRO` W^X & `p_flags > 7` (`-7`). -/
theorem elf64_encoders_error_leave_dst_untouched :
    (∀ (e_type e_machine e_entry e_phoff e_phnum e_shoff e_shnum e_shstrndx flags : Int)
       (dst : List Int) (dst_off : Int),
      elf_checked_elf64_encode_ehdr_check_typed e_type e_machine e_entry e_phoff e_phnum
        e_shoff e_shnum e_shstrndx flags (aU8VecLenTyped dst) dst_off < 0 →
      elf_checked_elf64_encode_ehdr_into_typed e_type e_machine e_entry e_phoff e_phnum
        e_shoff e_shnum e_shstrndx flags dst dst_off = dst) ∧
    (∀ (p_type p_flags p_offset p_vaddr p_paddr p_filesz p_memsz p_align flags : Int)
       (dst : List Int) (dst_off : Int),
      elf_checked_elf64_encode_phdr_check_typed p_type p_flags p_offset p_vaddr p_paddr
        p_filesz p_memsz p_align flags (aU8VecLenTyped dst) dst_off < 0 →
      elf_checked_elf64_encode_phdr_into_typed p_type p_flags p_offset p_vaddr p_paddr
        p_filesz p_memsz p_align flags dst dst_off = dst) ∧
    (∀ (e_machine base_vaddr : Int) (code : List Int) (code_pos code_len flags : Int)
       (dst : List Int) (dst_off : Int),
      elf_checked_elf64_encode_minimal_exec_check_typed e_machine base_vaddr code code_pos
        code_len flags (aU8VecLenTyped dst) dst_off < 0 →
      elf_checked_elf64_encode_minimal_exec_into_typed e_machine base_vaddr code code_pos
        code_len flags dst dst_off = dst) ∧
    (∀ (e_type e_machine e_entry e_phoff e_phnum e_shoff e_shnum e_shstrndx flags dst_len dst_off : Int),
      elf_checked_elf64_flags_valid_p_typed flags = true →
      elf_checked_check_span_typed dst_len dst_off 64 = true →
      elf_checked_valid_e_type_p_typed e_type flags = true →
      elf_checked_valid_e_machine_p_typed e_machine = true →
      (e_shnum ≥ 65280 ∨ e_shstrndx ≥ 65280) →
      elf_checked_elf64_encode_ehdr_check_typed e_type e_machine e_entry e_phoff e_phnum
        e_shoff e_shnum e_shstrndx flags dst_len dst_off = -4) ∧
    (∀ (p_flags p_offset p_vaddr p_paddr p_filesz p_memsz p_align flags dst_len dst_off : Int),
      elf_checked_elf64_flags_valid_p_typed flags = true →
      elf_checked_check_span_typed dst_len dst_off 56 = true →
      0 ≤ p_flags → p_flags ≤ 4294967295 →
      0 ≤ p_offset → p_offset ≤ elf_checked_max_fixnum_typed →
      0 ≤ p_vaddr → p_vaddr ≤ elf_checked_max_fixnum_typed →
      0 ≤ p_paddr → p_paddr ≤ elf_checked_max_fixnum_typed →
      0 ≤ p_filesz → p_filesz ≤ elf_checked_max_fixnum_typed →
      0 ≤ p_memsz → p_memsz ≤ elf_checked_max_fixnum_typed →
      0 ≤ p_align → p_align ≤ elf_checked_max_fixnum_typed →
      elf_checked_add_bounded_typed p_vaddr p_memsz ≥ 0 →
      ((p_flags > 7 ∨ (elf_checked_bit_set_p_typed flags 1 = false ∧ elf_checked_bit_set_p_typed p_flags 1 = true)) →
       elf_checked_elf64_encode_phdr_check_typed 1685382481 p_flags p_offset p_vaddr p_paddr
         p_filesz p_memsz p_align flags dst_len dst_off = -7) ∧
      ((p_flags > 7 ∨ elf_checked_wx_forbidden_p_typed p_flags flags = true) →
       elf_checked_elf64_encode_phdr_check_typed 1685382482 p_flags p_offset p_vaddr p_paddr
         p_filesz p_memsz p_align flags dst_len dst_off = -7)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro e_type e_machine e_entry e_phoff e_phnum e_shoff e_shnum e_shstrndx flags dst dst_off hlt
    unfold elf_checked_elf64_encode_ehdr_into_typed
    simp only [hlt, ↓reduceDIte]
  · intro p_type p_flags p_offset p_vaddr p_paddr p_filesz p_memsz p_align flags dst dst_off hlt
    unfold elf_checked_elf64_encode_phdr_into_typed
    simp only [hlt, ↓reduceDIte]
  · intro e_machine base_vaddr code code_pos code_len flags dst dst_off hlt
    unfold elf_checked_elf64_encode_minimal_exec_into_typed
    dsimp only
    simp only [hlt, ↓reduceDIte]
  · intro e_type e_machine e_entry e_phoff e_phnum e_shoff e_shnum e_shstrndx flags dst_len dst_off
          hfl hsp het hem hres
    unfold elf_checked_elf64_encode_ehdr_check_typed
    simp only [hfl, hsp, het, hem, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    have h4 : (((((((decide (e_phnum < 0)) || (decide (e_phnum ≥ 65535))) || (decide (e_shnum < 0))) ||
                  (decide (e_shnum ≥ 65280))) || (decide (e_shstrndx ≥ 65280))) ||
                ((decide (e_phnum = 0)) && (!decide (e_phoff = 0)))) ||
               ((decide (e_shnum = 0)) && (!decide (e_shoff = 0)))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases hres with h | h
      · exact Or.inl (Or.inl (Or.inl (Or.inr h)))
      · exact Or.inl (Or.inl (Or.inr h))
    simp only [h4, ↓reduceDIte]
  · intro p_flags p_offset p_vaddr p_paddr p_filesz p_memsz p_align flags dst_len dst_off
          hfl hsp hpf0 hpfhi ho0 ho1 hv0 hv1 hp0 hp1 hf0 hf1 hm0 hm1 ha0 ha1 hadd
    have h6 : (if _h : p_offset < 0 then true else
               if _h : p_offset > elf_checked_max_fixnum_typed then true else
               if _h : p_vaddr < 0 then true else
               if _h : p_vaddr > elf_checked_max_fixnum_typed then true else
               if _h : p_paddr < 0 then true else
               if _h : p_paddr > elf_checked_max_fixnum_typed then true else
               if _h : p_filesz < 0 then true else
               if _h : p_filesz > elf_checked_max_fixnum_typed then true else
               if _h : p_memsz < 0 then true else
               if _h : p_memsz > elf_checked_max_fixnum_typed then true else
               if _h : p_align < 0 then true else
               if _h : p_align > elf_checked_max_fixnum_typed then true else
               decide (elf_checked_add_bounded_typed p_vaddr p_memsz < 0)) = false := by
      simp only [show ¬ (p_offset < 0) by omega, show ¬ (p_offset > elf_checked_max_fixnum_typed) by omega,
                 show ¬ (p_vaddr < 0) by omega, show ¬ (p_vaddr > elf_checked_max_fixnum_typed) by omega,
                 show ¬ (p_paddr < 0) by omega, show ¬ (p_paddr > elf_checked_max_fixnum_typed) by omega,
                 show ¬ (p_filesz < 0) by omega, show ¬ (p_filesz > elf_checked_max_fixnum_typed) by omega,
                 show ¬ (p_memsz < 0) by omega, show ¬ (p_memsz > elf_checked_max_fixnum_typed) by omega,
                 show ¬ (p_align < 0) by omega, show ¬ (p_align > elf_checked_max_fixnum_typed) by omega,
                 ↓reduceDIte, decide_eq_false_iff_not]; omega
    constructor
    · intro hbad
      unfold elf_checked_elf64_encode_phdr_check_typed
      have h1 : (if _h : (!elf_checked_elf64_flags_valid_p_typed flags) = true then true else
                 if _h : (!elf_checked_check_span_typed dst_len dst_off 56) = true then true else
                 if _h : (1685382481 : Int) < 0 then true else
                 if _h : (1685382481 : Int) > 4294967295 then true else
                 if _h : p_flags < 0 then true else decide (p_flags > 4294967295)) = false := by
        simp only [hfl, hsp, Bool.not_true, Bool.false_eq_true,
                   show ¬ ((1685382481 : Int) < 0) by omega,
                   show ¬ ((1685382481 : Int) > 4294967295) by omega,
                   show ¬ (p_flags < 0) by omega, ↓reduceDIte, decide_eq_false_iff_not]; omega
      have h7 : (if _h : p_flags > 7 then true else
                 if _h : (!elf_checked_bit_set_p_typed flags 1) = true then
                   elf_checked_bit_set_p_typed p_flags 1
                 else false) = true := by
        rcases hbad with hgt | ⟨hf1', hx1'⟩
        · simp only [hgt, ↓reduceDIte]
        · by_cases hgt : p_flags > 7 <;> simp only [hgt, hf1', hx1', Bool.not_false, ↓reduceDIte]
      simp only [h1, h6, h7, show ¬ ((1685382481 : Int) = 1) by omega,
                 show ¬ ((1685382481 : Int) = 7) by omega, Bool.false_eq_true, ↓reduceDIte]
    · intro hbad
      unfold elf_checked_elf64_encode_phdr_check_typed
      have h1 : (if _h : (!elf_checked_elf64_flags_valid_p_typed flags) = true then true else
                 if _h : (!elf_checked_check_span_typed dst_len dst_off 56) = true then true else
                 if _h : (1685382482 : Int) < 0 then true else
                 if _h : (1685382482 : Int) > 4294967295 then true else
                 if _h : p_flags < 0 then true else decide (p_flags > 4294967295)) = false := by
        simp only [hfl, hsp, Bool.not_true, Bool.false_eq_true,
                   show ¬ ((1685382482 : Int) < 0) by omega,
                   show ¬ ((1685382482 : Int) > 4294967295) by omega,
                   show ¬ (p_flags < 0) by omega, ↓reduceDIte, decide_eq_false_iff_not]; omega
      have h7 : (if _h : p_flags < 0 then true else
                 if _h : p_flags > 7 then true else
                 elf_checked_wx_forbidden_p_typed p_flags flags) = true := by
        rcases hbad with hgt | hwx
        · simp only [show ¬ (p_flags < 0) by omega, hgt, ↓reduceDIte]
        · by_cases hgt : p_flags > 7 <;>
          simp only [show ¬ (p_flags < 0) by omega, hgt, hwx, ↓reduceDIte]
      simp only [h1, h6, h7, show ¬ ((1685382482 : Int) = 1) by omega,
                 show ¬ ((1685382482 : Int) = 7) by omega,
                 show ¬ ((1685382482 : Int) = 1685382481) by omega,
                 Bool.false_eq_true, ↓reduceDIte]

/-! ## Section 4: Pass 3 - Public Concrete End-to-End Extracted Witnesses -/

private def zeroBuf (n : Nat) : List Int := List.replicate n 0

private def mkEhdrLE (e_type e_machine e_entry e_phoff e_shoff e_phnum e_shnum e_shstrndx : Nat) : List Int :=
  let phent : Nat := if e_phnum > 0 then 56 else 0
  let shent : Nat := if e_shnum > 0 then 64 else 0
  [ 127, 69, 76, 70, 2, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    Int.ofNat (e_type % 256), Int.ofNat ((e_type / 256) % 256),
    Int.ofNat (e_machine % 256), Int.ofNat ((e_machine / 256) % 256),
    1, 0, 0, 0,
    Int.ofNat (e_entry % 256), Int.ofNat ((e_entry / 256) % 256),
    Int.ofNat ((e_entry / 65536) % 256), Int.ofNat ((e_entry / 16777216) % 256),
    Int.ofNat ((e_entry / 4294967296) % 256), Int.ofNat ((e_entry / 1099511627776) % 256),
    Int.ofNat ((e_entry / 281474976710656) % 256), Int.ofNat ((e_entry / 72057594037927936) % 256),
    Int.ofNat (e_phoff % 256), Int.ofNat ((e_phoff / 256) % 256),
    Int.ofNat ((e_phoff / 65536) % 256), Int.ofNat ((e_phoff / 16777216) % 256), 0, 0, 0, 0,
    Int.ofNat (e_shoff % 256), Int.ofNat ((e_shoff / 256) % 256),
    Int.ofNat ((e_shoff / 65536) % 256), Int.ofNat ((e_shoff / 16777216) % 256), 0, 0, 0, 0,
    0, 0, 0, 0, 64, 0,
    Int.ofNat phent, 0,
    Int.ofNat (e_phnum % 256), Int.ofNat ((e_phnum / 256) % 256),
    Int.ofNat shent, 0,
    Int.ofNat (e_shnum % 256), Int.ofNat ((e_shnum / 256) % 256),
    Int.ofNat (e_shstrndx % 256), Int.ofNat ((e_shstrndx / 256) % 256) ]

private def mkPhdrLE (p_type p_flags p_offset p_vaddr p_paddr p_filesz p_memsz p_align : Nat) : List Int :=
  [ Int.ofNat (p_type % 256), Int.ofNat ((p_type / 256) % 256),
    Int.ofNat ((p_type / 65536) % 256), Int.ofNat ((p_type / 16777216) % 256),
    Int.ofNat (p_flags % 256), Int.ofNat ((p_flags / 256) % 256),
    Int.ofNat ((p_flags / 65536) % 256), Int.ofNat ((p_flags / 16777216) % 256),
    Int.ofNat (p_offset % 256), Int.ofNat ((p_offset / 256) % 256),
    Int.ofNat ((p_offset / 65536) % 256), Int.ofNat ((p_offset / 16777216) % 256), 0, 0, 0, 0,
    Int.ofNat (p_vaddr % 256), Int.ofNat ((p_vaddr / 256) % 256),
    Int.ofNat ((p_vaddr / 65536) % 256), Int.ofNat ((p_vaddr / 16777216) % 256),
    Int.ofNat ((p_vaddr / 4294967296) % 256), Int.ofNat ((p_vaddr / 1099511627776) % 256),
    Int.ofNat ((p_vaddr / 281474976710656) % 256), Int.ofNat ((p_vaddr / 72057594037927936) % 256),
    Int.ofNat (p_paddr % 256), Int.ofNat ((p_paddr / 256) % 256),
    Int.ofNat ((p_paddr / 65536) % 256), Int.ofNat ((p_paddr / 16777216) % 256),
    Int.ofNat ((p_paddr / 4294967296) % 256), Int.ofNat ((p_paddr / 1099511627776) % 256),
    Int.ofNat ((p_paddr / 281474976710656) % 256), Int.ofNat ((p_paddr / 72057594037927936) % 256),
    Int.ofNat (p_filesz % 256), Int.ofNat ((p_filesz / 256) % 256),
    Int.ofNat ((p_filesz / 65536) % 256), Int.ofNat ((p_filesz / 16777216) % 256), 0, 0, 0, 0,
    Int.ofNat (p_memsz % 256), Int.ofNat ((p_memsz / 256) % 256),
    Int.ofNat ((p_memsz / 65536) % 256), Int.ofNat ((p_memsz / 16777216) % 256), 0, 0, 0, 0,
    Int.ofNat (p_align % 256), Int.ofNat ((p_align / 256) % 256),
    Int.ofNat ((p_align / 65536) % 256), Int.ofNat ((p_align / 16777216) % 256), 0, 0, 0, 0 ]

private def mkShdrLE (sh_type sh_flags sh_addr sh_offset sh_size sh_align : Nat) : List Int :=
  [ 0, 0, 0, 0,
    Int.ofNat (sh_type % 256), Int.ofNat ((sh_type / 256) % 256),
    Int.ofNat ((sh_type / 65536) % 256), Int.ofNat ((sh_type / 16777216) % 256),
    Int.ofNat (sh_flags % 256), Int.ofNat ((sh_flags / 256) % 256), 0, 0, 0, 0, 0, 0,
    Int.ofNat (sh_addr % 256), Int.ofNat ((sh_addr / 256) % 256),
    Int.ofNat ((sh_addr / 65536) % 256), Int.ofNat ((sh_addr / 16777216) % 256), 0, 0, 0, 0,
    Int.ofNat (sh_offset % 256), Int.ofNat ((sh_offset / 256) % 256),
    Int.ofNat ((sh_offset / 65536) % 256), Int.ofNat ((sh_offset / 16777216) % 256), 0, 0, 0, 0,
    Int.ofNat (sh_size % 256), Int.ofNat ((sh_size / 256) % 256),
    Int.ofNat ((sh_size / 65536) % 256), Int.ofNat ((sh_size / 16777216) % 256), 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0,
    Int.ofNat (sh_align % 256), Int.ofNat ((sh_align / 256) % 256),
    Int.ofNat ((sh_align / 65536) % 256), Int.ofNat ((sh_align / 16777216) % 256), 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0 ]

private def mkEhdrBE (e_type e_machine e_entry e_phoff e_shoff e_phnum e_shnum e_shstrndx : Nat) : List Int :=
  let phent : Nat := if e_phnum > 0 then 56 else 0
  let shent : Nat := if e_shnum > 0 then 64 else 0
  [ 127, 69, 76, 70, 2, 2, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    Int.ofNat ((e_type / 256) % 256), Int.ofNat (e_type % 256),
    Int.ofNat ((e_machine / 256) % 256), Int.ofNat (e_machine % 256),
    0, 0, 0, 1,
    0, 0, 0, 0, Int.ofNat ((e_entry / 16777216) % 256), Int.ofNat ((e_entry / 65536) % 256),
    Int.ofNat ((e_entry / 256) % 256), Int.ofNat (e_entry % 256),
    0, 0, 0, 0, Int.ofNat ((e_phoff / 16777216) % 256), Int.ofNat ((e_phoff / 65536) % 256),
    Int.ofNat ((e_phoff / 256) % 256), Int.ofNat (e_phoff % 256),
    0, 0, 0, 0, Int.ofNat ((e_shoff / 16777216) % 256), Int.ofNat ((e_shoff / 65536) % 256),
    Int.ofNat ((e_shoff / 256) % 256), Int.ofNat (e_shoff % 256),
    0, 0, 0, 0, 0, 64,
    0, Int.ofNat phent,
    Int.ofNat ((e_phnum / 256) % 256), Int.ofNat (e_phnum % 256),
    0, Int.ofNat shent,
    Int.ofNat ((e_shnum / 256) % 256), Int.ofNat (e_shnum % 256),
    Int.ofNat ((e_shstrndx / 256) % 256), Int.ofNat (e_shstrndx % 256) ]

private def mkPhdrBE (p_type p_flags p_offset p_vaddr p_paddr p_filesz p_memsz p_align : Nat) : List Int :=
  [ Int.ofNat ((p_type / 16777216) % 256), Int.ofNat ((p_type / 65536) % 256),
    Int.ofNat ((p_type / 256) % 256), Int.ofNat (p_type % 256),
    Int.ofNat ((p_flags / 16777216) % 256), Int.ofNat ((p_flags / 65536) % 256),
    Int.ofNat ((p_flags / 256) % 256), Int.ofNat (p_flags % 256),
    0, 0, 0, 0, Int.ofNat ((p_offset / 16777216) % 256), Int.ofNat ((p_offset / 65536) % 256),
    Int.ofNat ((p_offset / 256) % 256), Int.ofNat (p_offset % 256),
    0, 0, 0, 0, Int.ofNat ((p_vaddr / 16777216) % 256), Int.ofNat ((p_vaddr / 65536) % 256),
    Int.ofNat ((p_vaddr / 256) % 256), Int.ofNat (p_vaddr % 256),
    0, 0, 0, 0, Int.ofNat ((p_paddr / 16777216) % 256), Int.ofNat ((p_paddr / 65536) % 256),
    Int.ofNat ((p_paddr / 256) % 256), Int.ofNat (p_paddr % 256),
    0, 0, 0, 0, Int.ofNat ((p_filesz / 16777216) % 256), Int.ofNat ((p_filesz / 65536) % 256),
    Int.ofNat ((p_filesz / 256) % 256), Int.ofNat (p_filesz % 256),
    0, 0, 0, 0, Int.ofNat ((p_memsz / 16777216) % 256), Int.ofNat ((p_memsz / 65536) % 256),
    Int.ofNat ((p_memsz / 256) % 256), Int.ofNat (p_memsz % 256),
    0, 0, 0, 0, Int.ofNat ((p_align / 16777216) % 256), Int.ofNat ((p_align / 65536) % 256),
    Int.ofNat ((p_align / 256) % 256), Int.ofNat (p_align % 256) ]

private def mkMinExecLE : List Int :=
  mkEhdrLE 2 62 4194480 64 0 2 0 0 ++
  mkPhdrLE 1 5 0 4194304 4194304 177 177 4096 ++
  mkPhdrLE 1685382481 6 0 0 0 0 0 16 ++
  [195]

private theorem read_u16_nonneg (buf : List Int) (off : Int) (be : Bool) :
    0 ≤ elf_checked_read_u16_typed buf off be := by
  unfold elf_checked_read_u16_typed
  have h0 := get_u8_in_byte_range buf off
  have h1 := get_u8_in_byte_range buf (off + 1)
  cases be <;> simp only [Bool.false_eq_true, ↓reduceDIte] <;> omega

/-- Characterization of `elf64-validate-typed` after header validation succeeds (`validate-ehdr = 0`):
    reduces directly to `scan-phdrs-loop-typed` followed by `scan-shdrs-typed`. -/
theorem elf64_validate_after_ehdr
    (buf : List Int) (pos n flags maxP maxS : Int)
    (hspan : elf_checked_check_span_typed (aU8VecLenTyped buf) pos n = true)
    (hfl : elf_checked_elf64_flags_valid_p_typed flags = true)
    (hmp0 : 0 ≤ maxP) (hmp1 : maxP ≤ 65535) (hms0 : 0 ≤ maxS) (hms1 : maxS ≤ 65535)
    (hehdr : elf_checked_validate_ehdr_typed buf pos n flags
               (elf_checked_bit_set_p_typed flags 8) maxP maxS = 0) :
    let be := elf_checked_bit_set_p_typed flags 8
    let e_type := elf_checked_read_u16_typed buf (pos + 16) be
    let e_entry := elf_checked_read_u64_at_typed buf (pos + 24) be
    let e_phoff := elf_checked_read_u64_at_typed buf (pos + 32) be
    let e_shoff := elf_checked_read_u64_at_typed buf (pos + 40) be
    let e_phnum := elf_checked_read_u16_typed buf (pos + 56) be
    let e_shnum := elf_checked_read_u16_typed buf (pos + 60) be
    let m1 := elf_checked_scan_phdrs_loop_typed buf pos n be flags e_type e_entry e_phoff e_phnum
                0 0 (-1) (-1) (-1) 0 0 false false (-1) (-1) (-1) (-1) elf_checked_elf64_meta_new_typed e_phnum
                (read_u16_nonneg buf (pos + 56) be)
    elf_checked_elf64_validate_typed buf pos n flags maxP maxS =
      if elf_checked_get_i64_typed m1 0 < 0 then
        elf_checked_elf64_meta_rc_typed m1
      else
        let sh_rc := elf_checked_scan_shdrs_typed buf pos n be e_shoff e_shnum
        if sh_rc < 0 then
          elf_checked_elf64_meta_rc_typed (elf_checked_meta_fail_typed m1 sh_rc)
        else
          elf_checked_elf64_meta_rc_typed
            (elf_checked_put_i64_typed
              (elf_checked_meta_write_lo_typed m1 n e_type
                (elf_checked_read_u16_typed buf (pos + 18) be) e_entry e_phoff e_phnum e_shoff)
              7 e_shnum) := by
  have hbad : (if _h : (!elf_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true else
               if _h : (!elf_checked_elf64_flags_valid_p_typed flags) = true then true else
               if _h : maxP < 0 then true else
               if _h : maxP > 65535 then true else
               if _h : maxS < 0 then true else decide (maxS > 65535)) = false := by
    simp only [hspan, hfl, Bool.not_true, Bool.false_eq_true,
               show ¬ (maxP < 0) by omega, show ¬ (maxP > 65535) by omega,
               show ¬ (maxS < 0) by omega, ↓reduceDIte, decide_eq_false_iff_not]; omega
  have hmlen : ¬ (aI64VecLenTyped elf_checked_elf64_meta_new_typed < 14) := by decide
  have hpn0 : ¬ (elf_checked_read_u16_typed buf (pos + 56) (elf_checked_bit_set_p_typed flags 8) < 0) := by
    have := read_u16_nonneg buf (pos + 56) (elf_checked_bit_set_p_typed flags 8); omega
  unfold elf_checked_elf64_validate_typed elf_checked_elf64_validate_into_typed elf_checked_scan_phdrs_typed
  simp only [hbad, hmlen, hehdr, hpn0, show ¬ ((0 : Int) < 0) by omega, Bool.false_eq_true, ↓reduceDIte]
  split
  · rfl
  · split <;> rfl

/-- Fast corollary: when header validation succeeds and `scan-phdrs-loop` produces `m1`
    with `m1[0] = rc < 0` and `len(m1) >= 14`, `elf64-validate` returns `rc` directly. -/
theorem elf64_validate_of_phdr_fail
    (buf : List Int) (pos n flags maxP maxS rc : Int)
    (be : Bool) (e_type e_entry e_phoff e_phnum : Int) (m1 : List Int)
    (hspan : elf_checked_check_span_typed (aU8VecLenTyped buf) pos n = true)
    (hfl : elf_checked_elf64_flags_valid_p_typed flags = true)
    (hmp0 : 0 ≤ maxP) (hmp1 : maxP ≤ 65535) (hms0 : 0 ≤ maxS) (hms1 : maxS ≤ 65535)
    (hbe : elf_checked_bit_set_p_typed flags 8 = be)
    (hehdr : elf_checked_validate_ehdr_typed buf pos n flags be maxP maxS = 0)
    (het : elf_checked_read_u16_typed buf (pos + 16) be = e_type)
    (hee : elf_checked_read_u64_at_typed buf (pos + 24) be = e_entry)
    (hpo : elf_checked_read_u64_at_typed buf (pos + 32) be = e_phoff)
    (hpn : elf_checked_read_u16_typed buf (pos + 56) be = e_phnum)
    (hpn0 : e_phnum ≥ 0)
    (hm1 : elf_checked_scan_phdrs_loop_typed buf pos n be flags e_type e_entry e_phoff e_phnum
             0 0 (-1) (-1) (-1) 0 0 false false (-1) (-1) (-1) (-1) elf_checked_elf64_meta_new_typed
             e_phnum hpn0 = m1)
    (hm1_len : aI64VecLenTyped m1 ≥ 14)
    (hm1_rc : elf_checked_get_i64_typed m1 0 = rc)
    (hrc : rc < 0) :
    elf_checked_elf64_validate_typed buf pos n flags maxP maxS = rc := by
  have hehdr' : elf_checked_validate_ehdr_typed buf pos n flags
                  (elf_checked_bit_set_p_typed flags 8) maxP maxS = 0 := by rw [hbe]; exact hehdr
  rw [elf64_validate_after_ehdr buf pos n flags maxP maxS hspan hfl hmp0 hmp1 hms0 hms1 hehdr']
  dsimp only
  simp only [hbe, het, hee, hpo, hpn, hm1, hm1_rc, hrc, ↓reduceIte]
  unfold elf_checked_elf64_meta_rc_typed
  simp only [show ¬ (aI64VecLenTyped m1 < 14) by omega, ↓reduceDIte, hm1_rc]

/-- Fast corollary: when header & PHDR validation succeed (`m1[0] >= 0`) and `scan-shdrs` fails
    with `sh_rc < 0`, `elf64-validate` returns `sh_rc`. -/
theorem elf64_validate_of_shdr_fail
    (buf : List Int) (pos n flags maxP maxS sh_rc : Int)
    (be : Bool) (e_type e_entry e_phoff e_phnum e_shoff e_shnum : Int) (m1 : List Int)
    (hspan : elf_checked_check_span_typed (aU8VecLenTyped buf) pos n = true)
    (hfl : elf_checked_elf64_flags_valid_p_typed flags = true)
    (hmp0 : 0 ≤ maxP) (hmp1 : maxP ≤ 65535) (hms0 : 0 ≤ maxS) (hms1 : maxS ≤ 65535)
    (hbe : elf_checked_bit_set_p_typed flags 8 = be)
    (hehdr : elf_checked_validate_ehdr_typed buf pos n flags be maxP maxS = 0)
    (het : elf_checked_read_u16_typed buf (pos + 16) be = e_type)
    (hee : elf_checked_read_u64_at_typed buf (pos + 24) be = e_entry)
    (hpo : elf_checked_read_u64_at_typed buf (pos + 32) be = e_phoff)
    (hso : elf_checked_read_u64_at_typed buf (pos + 40) be = e_shoff)
    (hpn : elf_checked_read_u16_typed buf (pos + 56) be = e_phnum)
    (hsn : elf_checked_read_u16_typed buf (pos + 60) be = e_shnum)
    (hpn0 : e_phnum ≥ 0)
    (hm1 : elf_checked_scan_phdrs_loop_typed buf pos n be flags e_type e_entry e_phoff e_phnum
             0 0 (-1) (-1) (-1) 0 0 false false (-1) (-1) (-1) (-1) elf_checked_elf64_meta_new_typed
             e_phnum hpn0 = m1)
    (hm1_len : aI64VecLenTyped m1 ≥ 14)
    (hm1_ok : elf_checked_get_i64_typed m1 0 ≥ 0)
    (hsh : elf_checked_scan_shdrs_typed buf pos n be e_shoff e_shnum = sh_rc)
    (hsh_neg : sh_rc < 0) :
    elf_checked_elf64_validate_typed buf pos n flags maxP maxS = sh_rc := by
  have hehdr' : elf_checked_validate_ehdr_typed buf pos n flags
                  (elf_checked_bit_set_p_typed flags 8) maxP maxS = 0 := by rw [hbe]; exact hehdr
  rw [elf64_validate_after_ehdr buf pos n flags maxP maxS hspan hfl hmp0 hmp1 hms0 hms1 hehdr']
  dsimp only
  simp only [hbe, het, hee, hpo, hso, hpn, hsn, hm1, hsh,
             show ¬ (elf_checked_get_i64_typed m1 0 < 0) by omega, hsh_neg, ↓reduceIte]
  exact (elf64_meta_fail_clears_all_slots m1 sh_rc hm1_len).2.1

/-- Fast corollary: when header, PHDR (`m1[0] >= 0`, `len >= 14`), and SHDR (`= 0`) all succeed,
    `elf64-validate` returns `n`. -/
theorem elf64_validate_of_all_ok
    (buf : List Int) (pos n flags maxP maxS : Int)
    (be : Bool) (e_type e_entry e_phoff e_phnum e_shoff e_shnum : Int) (m1 : List Int)
    (hspan : elf_checked_check_span_typed (aU8VecLenTyped buf) pos n = true)
    (hfl : elf_checked_elf64_flags_valid_p_typed flags = true)
    (hmp0 : 0 ≤ maxP) (hmp1 : maxP ≤ 65535) (hms0 : 0 ≤ maxS) (hms1 : maxS ≤ 65535)
    (hbe : elf_checked_bit_set_p_typed flags 8 = be)
    (hehdr : elf_checked_validate_ehdr_typed buf pos n flags be maxP maxS = 0)
    (het : elf_checked_read_u16_typed buf (pos + 16) be = e_type)
    (hee : elf_checked_read_u64_at_typed buf (pos + 24) be = e_entry)
    (hpo : elf_checked_read_u64_at_typed buf (pos + 32) be = e_phoff)
    (hso : elf_checked_read_u64_at_typed buf (pos + 40) be = e_shoff)
    (hpn : elf_checked_read_u16_typed buf (pos + 56) be = e_phnum)
    (hsn : elf_checked_read_u16_typed buf (pos + 60) be = e_shnum)
    (hpn0 : e_phnum ≥ 0)
    (hm1 : elf_checked_scan_phdrs_loop_typed buf pos n be flags e_type e_entry e_phoff e_phnum
             0 0 (-1) (-1) (-1) 0 0 false false (-1) (-1) (-1) (-1) elf_checked_elf64_meta_new_typed
             e_phnum hpn0 = m1)
    (hm1_len : aI64VecLenTyped m1 ≥ 14)
    (hm1_ok : elf_checked_get_i64_typed m1 0 ≥ 0)
    (hsh : elf_checked_scan_shdrs_typed buf pos n be e_shoff e_shnum = 0) :
    elf_checked_elf64_validate_typed buf pos n flags maxP maxS = n := by
  have hehdr' : elf_checked_validate_ehdr_typed buf pos n flags
                  (elf_checked_bit_set_p_typed flags 8) maxP maxS = 0 := by rw [hbe]; exact hehdr
  rw [elf64_validate_after_ehdr buf pos n flags maxP maxS hspan hfl hmp0 hmp1 hms0 hms1 hehdr']
  dsimp only
  simp only [hbe, het, hee, hpo, hso, hpn, hsn, hm1, hsh,
             show ¬ (elf_checked_get_i64_typed m1 0 < 0) by omega,
             show ¬ ((0 : Int) < 0) by omega, ↓reduceIte]
  unfold elf_checked_elf64_meta_rc_typed elf_checked_get_i64_typed
  have hlen' : aI64VecLenTyped
      (elf_checked_put_i64_typed
        (elf_checked_meta_write_lo_typed m1 n e_type
          (elf_checked_read_u16_typed buf (pos + 18) be) e_entry e_phoff e_phnum e_shoff)
        7 e_shnum) = aI64VecLenTyped m1 := by
    rw [put_i64_len, meta_write_lo_len]
  have hlt' : ¬ (aI64VecLenTyped
      (elf_checked_put_i64_typed
        (elf_checked_meta_write_lo_typed m1 n e_type
          (elf_checked_read_u16_typed buf (pos + 18) be) e_entry e_phoff e_phnum e_shoff)
        7 e_shnum) < 14) := by omega
  have hc : ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped
      (elf_checked_put_i64_typed
        (elf_checked_meta_write_lo_typed m1 n e_type
          (elf_checked_read_u16_typed buf (pos + 18) be) e_entry e_phoff e_phnum e_shoff)
        7 e_shnum)))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hlt', hc, ↓reduceDIte]
  rw [put_i64_ref_ne _ 7 0 _ (by omega) (by omega)]
  unfold elf_checked_meta_write_lo_typed
  simp only [show ¬ (aI64VecLenTyped m1 < 14) by omega, ↓reduceDIte]
  repeat (rw [put_i64_ref_ne _ _ 0 _ (by omega) (by omega)])
  exact put_i64_ref_same m1 0 n (by omega) (by omega)

/-- Concrete witness (-1): OOB span, invalid flags (`-1`, `32`), and bad caps (`max_phdrs < 0`,
    `max_shdrs > 65535`) are rejected end-to-end with `-1`. -/
theorem witness_err_neg1_args_flags_caps :
    elf_checked_elf64_validate_typed (zeroBuf 64) 0 65 0 16 16 = -1 ∧
    elf_checked_elf64_validate_typed (zeroBuf 64) 0 64 (-1) 16 16 = -1 ∧
    elf_checked_elf64_validate_typed (zeroBuf 64) 0 64 32 16 16 = -1 ∧
    elf_checked_elf64_validate_typed (zeroBuf 64) 0 64 0 (-1) 16 = -1 ∧
    elf_checked_elf64_validate_typed (zeroBuf 64) 0 64 0 16 65536 = -1 := by
  decide

set_option maxRecDepth 8192 in
/-- Concrete witness (-2): truncated `< 64 B` buffer, bad ELF magic, bad `EI_CLASS`,
    endianness mismatch (`EI_DATA`), and non-zero `EI_PAD` byte are rejected with `-2`. -/
theorem witness_err_neg2_truncated_and_bad_ident :
    let eh := mkEhdrLE 2 62 0 0 0 0 0 0
    elf_checked_elf64_validate_typed (zeroBuf 63) 0 63 0 16 16 = -2 ∧
    elf_checked_elf64_validate_typed (zeroBuf 64) 0 64 0 16 16 = -2 ∧
    elf_checked_elf64_validate_typed (elf_checked_put_u8_typed eh 4 1) 0 64 0 16 16 = -2 ∧
    elf_checked_elf64_validate_typed eh 0 64 8 16 16 = -2 ∧
    elf_checked_elf64_validate_typed (elf_checked_put_u8_typed eh 15 1) 0 64 0 16 16 = -2 := by
  decide

/-- Concrete witness (-3): unsupported `e_type` (`ET_REL = 1` without `FLAG-ALLOW-ET-REL`,
    `ET_CORE = 4`), unsupported `e_machine = 3`, and `e_version = 2` are rejected with `-3`. -/
theorem witness_err_neg3_bad_type_machine_version :
    elf_checked_elf64_validate_typed (mkEhdrLE 1 62 0 0 0 0 0 0) 0 64 0 16 16 = -3 ∧
    elf_checked_elf64_validate_typed (mkEhdrLE 4 62 0 0 0 0 0 0) 0 64 0 16 16 = -3 ∧
    elf_checked_elf64_validate_typed (mkEhdrLE 2 3 0 0 0 0 0 0) 0 64 0 16 16 = -3 ∧
    elf_checked_elf64_validate_typed (elf_checked_put_u8_typed (mkEhdrLE 2 62 0 0 0 0 0 0) 20 2) 0 64 0 16 16 = -3 := by
  decide

/-- Concrete witness (-4): bad `e_ehsize`, `PN_XNUM (65535)`, `SHN_LORESERVE (65280)` on
    `e_shnum` and `e_shstrndx`, and zero `e_phnum` with nonzero `e_phoff` are rejected with `-4`. -/
theorem witness_err_neg4_ehdr_sizes_and_shn_loreserve :
    elf_checked_elf64_validate_typed (elf_checked_put_u8_typed (mkEhdrLE 2 62 0 0 0 0 0 0) 52 60) 0 64 0 16 16 = -4 ∧
    elf_checked_elf64_validate_typed (mkEhdrLE 2 62 0 64 0 65535 0 0) 0 64 0 65535 16 = -4 ∧
    elf_checked_elf64_validate_typed (mkEhdrLE 2 62 0 0 64 0 65280 0) 0 64 0 16 65535 = -4 ∧
    elf_checked_elf64_validate_typed (mkEhdrLE 2 62 0 0 0 0 0 65280) 0 64 0 16 16 = -4 ∧
    elf_checked_elf64_validate_typed (mkEhdrLE 2 62 0 64 0 0 0 0) 0 64 0 16 16 = -4 := by
  decide

/-- Concrete witness (-5): PHDR table OOB, SHDR table OOB, `e_shstrndx >= e_shnum`,
    and header u64 `>= 2^60` (61-bit overflow) are rejected with `-5`. -/
theorem witness_err_neg5_table_oob_shstrndx_and_u64_overflow :
    elf_checked_elf64_validate_typed (mkEhdrLE 2 62 0 64 0 2 0 0) 0 64 0 16 16 = -5 ∧
    elf_checked_elf64_validate_typed (mkEhdrLE 2 62 0 0 64 0 1 0) 0 64 0 16 16 = -5 ∧
    elf_checked_elf64_validate_typed (mkEhdrLE 2 62 0 0 0 0 0 1) 0 64 0 16 16 = -5 ∧
    elf_checked_elf64_validate_typed (elf_checked_put_u8_typed (mkEhdrLE 2 62 0 0 0 0 0 0) 31 16) 0 64 0 16 16 = -5 := by
  decide

/-- Concrete witness (-6): 61-bit u64 overflow (`top byte = 16`) and `FLAG-USER-VA (4)`
    ceiling violation are rejected with `-6`. -/
theorem witness_err_neg6_segment_bounds_overflow_user_va :
    elf_checked_elf64_read_u64_safe_typed [0, 0, 0, 0, 0, 0, 0, 16] 0 8 false = -1 ∧
    elf_checked_validate_pt_load_typed 120 4 5 0 140737488355328 120 120 4096 140737488355448 0 (-1) (-1) 0 = -6 := by
  decide

/-- Concrete witness (-7, part 1): W+X `PT_LOAD` (`p_flags = 7`) and two `PT_LOAD` segments
    sharing a 4 KiB virtual page with combined W+X flags (`RX` + `RW` on page `0x400000`)
    are rejected with `-7`. -/
theorem witness_err_neg7_wx_and_page_wx_conflict :
    elf_checked_validate_pt_load_typed 120 0 7 0 4194304 120 120 4096 4194424 0 (-1) (-1) 0 = -7 ∧
    elf_checked_validate_pt_load_typed 176 0 6 176 4194480 0 16 4096 4194496 1 4194480 1024 5 = -7 := by
  decide

/-- Concrete witness (-7, part 2): executable `PT_GNU_STACK`, missing `PT_GNU_STACK` on `ET_DYN`
    and under `FLAG-REQUIRE-GNU-STACK (16)`, and `PT_GNU_RELRO` with `p_flags = 8` are rejected with `-7`. -/
theorem witness_err_neg7_gnu_stack_and_gnu_relro :
    elf_checked_validate_other_phdr_typed [] 0 120 0 64 1 0 0 1685382481 7 0 0 0 16 = -7 ∧
    elf_checked_elf64_meta_rc_typed
      (elf_checked_finish_phdrs_typed 3 0 4194304 1 4194304 4194424 1 true false (-1) (-1)
        elf_checked_elf64_meta_new_typed) = -7 ∧
    elf_checked_elf64_meta_rc_typed
      (elf_checked_finish_phdrs_typed 2 16 4194304 1 4194304 4194424 1 true false (-1) (-1)
        elf_checked_elf64_meta_new_typed) = -7 ∧
    elf_checked_validate_other_phdr_typed [] 0 120 0 64 1 0 0 1685382482 8 0 0 0 16 = -7 := by
  decide

/-- Concrete witness (-8): `PT_LOAD` page-congruence violation even when `p_align = 0`
    and non-pow2 `p_align = 6144` are rejected with `-8`. -/
theorem witness_err_neg8_p_align_and_congruence :
    elf_checked_validate_pt_load_typed 120 0 5 0 4194305 120 120 0 4194425 0 (-1) (-1) 0 = -8 ∧
    elf_checked_validate_pt_load_typed 120 0 5 0 4194304 120 120 6144 4194424 0 (-1) (-1) 0 = -8 := by
  decide

/-- Concrete witness (-9): overlapping `PT_LOAD` virtual address ranges are rejected with `-9`. -/
theorem witness_err_neg9_overlapping_pt_load :
    elf_checked_validate_pt_load_typed 176 0 4 0 4194304 176 4096 4096 4198400 1 4198400 1024 5 = -9 := by
  decide

/-- Concrete witness (-10): `ET_EXEC` with zero `PT_LOAD` segments and non-zero `e_entry`
    outside any executable `PT_LOAD` are rejected with `-10`. -/
theorem witness_err_neg10_missing_load_and_bad_entry :
    elf_checked_elf64_meta_rc_typed
      (elf_checked_finish_phdrs_typed 2 0 0 0 (-1) (-1) 0 false false (-1) (-1)
        elf_checked_elf64_meta_new_typed) = -10 ∧
    elf_checked_elf64_meta_rc_typed
      (elf_checked_finish_phdrs_typed 2 0 5242880 1 4194304 4194424 1 false false (-1) (-1)
        elf_checked_elf64_meta_new_typed) = -10 := by
  decide

/-- Concrete witness (-11): relative `PT_INTERP` (`"ld\0"`), `..` traversal `PT_INTERP`
    (`"/../a\0"`), duplicate `PT_INTERP`, and `PT_INTERP` after `PT_LOAD` are rejected with `-11`. -/
theorem witness_err_neg11_pt_interp_security :
    elf_checked_validate_interp_str_p_typed [108, 100, 0] 0 3 = false ∧
    elf_checked_validate_other_phdr_typed [47, 46, 46, 47, 97, 0] 0 6 0 64 1 0 0 3 4 0 6 6 1 = -11 ∧
    elf_checked_validate_other_phdr_typed [] 0 180 0 64 2 0 64 3 4 176 3 3 1 = -11 ∧
    elf_checked_validate_other_phdr_typed [] 0 180 0 64 2 1 0 3 4 176 3 3 1 = -11 := by
  refine ⟨rfl, ?_, rfl, rfl⟩
  unfold elf_checked_validate_other_phdr_typed elf_checked_validate_interp_str_p_typed
  unfold elf_checked_validate_interp_loop_typed; unfold elf_checked_validate_interp_loop_typed
  unfold elf_checked_validate_interp_loop_typed; unfold elf_checked_validate_interp_loop_typed
  rfl

/-- Concrete witness (-12): `PT_TLS` bad align, `PT_PHDR` after `PT_LOAD` and unmapped `PT_PHDR`,
    duplicate `PT_DYNAMIC`, and duplicate `PT_GNU_STACK` are rejected with `-12`. -/
theorem witness_err_neg12_tls_phdr_dynamic_stack_dup :
    elf_checked_validate_other_phdr_typed [] 0 120 0 64 1 0 0 7 4 0 0 0 3 = -12 ∧
    elf_checked_validate_other_phdr_typed [] 0 176 0 64 2 1 0 6 4 64 112 112 8 = -12 ∧
    elf_checked_elf64_meta_rc_typed
      (elf_checked_finish_phdrs_typed 2 0 4194480 1 4194480 4194481 32 true false (-1) (-1)
        elf_checked_elf64_meta_new_typed) = -12 ∧
    elf_checked_validate_other_phdr_typed [] 0 176 0 64 2 0 8 2 6 0 0 0 8 = -12 ∧
    elf_checked_validate_other_phdr_typed [] 0 176 0 64 2 0 2 1685382481 6 0 0 0 16 = -12 := by
  decide

set_option maxRecDepth 8192 in
/-- Concrete witness (-13): `SHT_NULL` with `sh_flags != 0`, non-pow2 `sh_addralign = 6`,
    misaligned `sh_addr = 3` under `sh_addralign = 16`, and non-`SHT_NOBITS` OOB are rejected with `-13`. -/
theorem witness_err_neg13_shdr_security :
    elf_checked_scan_shdrs_loop_typed (mkShdrLE 0 1 0 0 0 0) 0 64 false 0 1 0 1 (by omega) = -13 ∧
    elf_checked_scan_shdrs_loop_typed (mkShdrLE 1 0 0 0 4 6) 0 64 false (-64) 2 1 1 (by omega) = -13 ∧
    elf_checked_scan_shdrs_loop_typed (mkShdrLE 1 0 3 0 4 16) 0 64 false (-64) 2 1 1 (by omega) = -13 ∧
    elf_checked_scan_shdrs_loop_typed (mkShdrLE 1 0 0 56 16 1) 0 64 false (-64) 2 1 1 (by omega) = -13 := by
  refine ⟨?_, ?_, ?_, ?_⟩ <;> (unfold elf_checked_scan_shdrs_loop_typed; rfl)

set_option maxRecDepth 16384 in
/-- Concrete witness: checked encoder gates (`SHN_LORESERVE` -> `-4`, `PT_GNU_STACK`/`PT_GNU_RELRO`
    -> `-7`, bad minimal-exec align -> `-8`) and full `elf64-encode-minimal-exec-into` round-trip
    with 2 PHDRs (`PT_LOAD` RX + `PT_GNU_STACK` RW) accepted under both `flags = 0` and
    `FLAG-REQUIRE-GNU-STACK (16)` with exact 14-slot metadata verification. -/
theorem witness_encoders_and_minimal_exec_roundtrip :
    let code : List Int := [195]
    let img := elf_checked_elf64_encode_minimal_exec_into_typed 62 4194304 code 0 1 0 (List.replicate 177 170) 0
    let m := elf_checked_elf64_validate_into_typed img 0 177 16 16 16 elf_checked_elf64_meta_new_typed
    elf_checked_elf64_encode_ehdr_check_typed 2 62 4194480 64 2 180 65280 0 0 512 0 = -4 ∧
    elf_checked_elf64_encode_phdr_check_typed 1685382481 7 0 0 0 0 0 16 0 128 0 = -7 ∧
    elf_checked_elf64_encode_phdr_check_typed 1685382482 8 0 0 0 0 0 16 0 128 0 = -7 ∧
    elf_checked_elf64_encode_minimal_exec_check_typed 62 4194305 code 0 1 0 177 0 = -8 ∧
    elf_checked_elf64_encode_minimal_exec_size_typed 1 = 177 ∧
    elf_checked_elf64_validate_typed img 0 177 16 16 16 = 177 ∧
    elf_checked_elf64_valid_p_typed img 0 177 16 16 16 = true ∧
    elf_checked_elf64_meta_rc_typed m = 177 ∧
    elf_checked_get_i64_typed m 1 = 2 ∧
    elf_checked_get_i64_typed m 2 = 62 ∧
    elf_checked_get_i64_typed m 5 = 2 ∧
    elf_checked_get_i64_typed m 8 = 1 ∧
    elf_checked_get_i64_typed m 11 = 3 := by
  have himg :
      elf_checked_elf64_encode_minimal_exec_into_typed 62 4194304 [195] 0 1 0 (List.replicate 177 170) 0 =
        mkMinExecLE := by
    unfold elf_checked_elf64_encode_minimal_exec_into_typed elf_checked_copy_u8_typed
    unfold elf_checked_copy_u8_loop_typed; unfold elf_checked_copy_u8_loop_typed
    rfl
  dsimp only
  rw [himg]
  have hph16 :
      elf_checked_scan_phdrs_typed mkMinExecLE 0 177 false 16 2 4194480 64 2 elf_checked_elf64_meta_new_typed =
        [0, -1, -1, -1, -1, -1, -1, 0, 1, 4194304, 4194481, 3, -1, -1] := by
    unfold elf_checked_scan_phdrs_typed
    unfold elf_checked_scan_phdrs_loop_typed; unfold elf_checked_scan_phdrs_loop_typed
    unfold elf_checked_scan_phdrs_loop_typed
    rfl
  have hm :
      elf_checked_elf64_validate_into_typed mkMinExecLE 0 177 16 16 16 elf_checked_elf64_meta_new_typed =
        [177, 2, 62, 4194480, 64, 2, 0, 0, 1, 4194304, 4194481, 3, -1, -1] := by
    unfold elf_checked_elf64_validate_into_typed
    have h1 : ¬ (aI64VecLenTyped elf_checked_elf64_meta_new_typed < 14) := by decide
    have h2 : (if _h : (!elf_checked_check_span_typed (aU8VecLenTyped mkMinExecLE) 0 177) = true then true else
               if _h : (!elf_checked_elf64_flags_valid_p_typed 16) = true then true else
               if _h : (16 : Int) < 0 then true else
               if _h : (16 : Int) > 65535 then true else
               if _h : (16 : Int) < 0 then true else decide ((16 : Int) > 65535)) = false := rfl
    have h3 : elf_checked_validate_ehdr_typed mkMinExecLE 0 177 16 (elf_checked_bit_set_p_typed 16 8) 16 16 = 0 := rfl
    simp only [h1, h2, h3, show ¬ ((0 : Int) < 0) by decide, Bool.false_eq_true, ↓reduceDIte]
    have hbe : elf_checked_bit_set_p_typed 16 8 = false := rfl
    have het : elf_checked_read_u16_typed mkMinExecLE (0 + 16) false = 2 := rfl
    have hem : elf_checked_read_u16_typed mkMinExecLE (0 + 18) false = 62 := rfl
    have hee : elf_checked_read_u64_at_typed mkMinExecLE (0 + 24) false = 4194480 := rfl
    have hpo : elf_checked_read_u64_at_typed mkMinExecLE (0 + 32) false = 64 := rfl
    have hso : elf_checked_read_u64_at_typed mkMinExecLE (0 + 40) false = 0 := rfl
    have hpn : elf_checked_read_u16_typed mkMinExecLE (0 + 56) false = 2 := rfl
    have hsn : elf_checked_read_u16_typed mkMinExecLE (0 + 60) false = 0 := rfl
    rw [hbe, het, hem, hee, hpo, hso, hpn, hsn, hph16]
    rfl
  have hv16 : elf_checked_elf64_validate_typed mkMinExecLE 0 177 16 16 16 = 177 := by
    unfold elf_checked_elf64_validate_typed
    have h2 : (if _h : (!elf_checked_check_span_typed (aU8VecLenTyped mkMinExecLE) 0 177) = true then true else
               if _h : (!elf_checked_elf64_flags_valid_p_typed 16) = true then true else
               if _h : (16 : Int) < 0 then true else
               if _h : (16 : Int) > 65535 then true else
               if _h : (16 : Int) < 0 then true else decide ((16 : Int) > 65535)) = false := rfl
    simp only [h2, Bool.false_eq_true, ↓reduceDIte]
    rw [hm]; rfl
  refine ⟨rfl, rfl, rfl, rfl, rfl, hv16, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold elf_checked_elf64_valid_p_typed; rw [hv16]; rfl
  · rw [hm]; rfl
  · rw [hm]; rfl
  · rw [hm]; rfl
  · rw [hm]; rfl
  · rw [hm]; rfl
  · rw [hm]; rfl

set_option maxRecDepth 8192 in
/-- Concrete witness: valid BE `ET_EXEC` (AArch64 `e_machine = 183`) with `PT_LOAD` RX
    accepted under `FLAG-BIG-ENDIAN (8)`. -/
theorem witness_valid_rich_le_and_be_elfs :
    let validBE := mkEhdrBE 2 183 4194304 64 0 1 0 0 ++
                   mkPhdrBE 1 5 0 4194304 4194304 120 120 4096
    elf_checked_elf64_validate_typed validBE 0 120 8 16 16 = 120 := by
  dsimp only
  exact elf64_validate_of_all_ok _ 0 120 8 16 16 true 2 4194304 64 1 0 0
    [0, -1, -1, -1, -1, -1, -1, 0, 1, 4194304, 4194424, 1, -1, -1]
    rfl rfl (by omega) (by omega) (by omega) (by omega)
    rfl rfl rfl rfl rfl rfl rfl rfl (by omega)
    (by unfold elf_checked_scan_phdrs_loop_typed; unfold elf_checked_scan_phdrs_loop_typed; rfl)
    (by decide) (by decide) rfl

private def bufPhdrValid : List Int :=
  mkEhdrLE 2 62 4194304 64 0 2 0 0 ++
  mkPhdrLE 6 4 64 4194368 4194368 112 112 8 ++
  mkPhdrLE 1 5 0 4194304 4194304 176 176 4096

private def bufPhdrSpoofVa : List Int :=
  mkEhdrLE 2 62 4194304 64 0 2 0 0 ++
  mkPhdrLE 6 4 64 125267968 125267968 112 112 8 ++
  mkPhdrLE 1 5 0 4194304 4194304 176 176 4096

private def bufPhdrOversizeCov : List Int :=
  mkEhdrLE 2 62 4194304 64 0 2 0 0 ++
  mkPhdrLE 6 4 64 4194368 4194368 112 113 8 ++
  mkPhdrLE 1 5 0 4194304 4194304 176 177 4096

private def buf3LoadWRX : List Int :=
  mkEhdrLE 2 62 4194520 64 0 3 0 0 ++
  mkPhdrLE 1 2 0 4194304 4194304 200 200 4096 ++
  mkPhdrLE 1 4 200 4194504 4194504 16 16 4096 ++
  mkPhdrLE 1 1 216 4194520 4194520 16 16 4096

private def bufExecOther : List Int :=
  mkEhdrLE 2 62 4194592 64 0 4 0 0 ++
  mkPhdrLE 1 5 0 4194304 4194304 289 289 4096 ++
  mkPhdrLE 4 4 288 4194592 4194592 1 1 4 ++
  mkPhdrLE 1685382480 4 288 4194592 4194592 1 1 4 ++
  mkPhdrLE 1685382481 6 0 0 0 0 0 16 ++
  [195]

set_option maxRecDepth 8192 in
/-- Universal + end-to-end `PT_PHDR` virtual address & memory span tie-in specification:
    1. `phdr-covered-by-load?` holds iff `phdr_va ≥ 0`, `phdr_memsz = phdr_filesz`,
       `load_off ≤ phdr_off`, `phdr_off + phdr_filesz ≤ load_off + load_filesz`,
       `load_va + (phdr_off - load_off) = phdr_va`, and
       `phdr_va + phdr_memsz ≤ load_va + load_memsz`.
    2. End-to-end `elf64-validate`:
       - valid `PT_PHDR` (`p_offset=64, p_vaddr=0x400040, p_filesz=112, p_memsz=112`) covered by
         `PT_LOAD` (`p_offset=0, p_vaddr=0x400000, p_filesz=176, p_memsz=176`) -> accepted (`176`);
       - spoofed `PT_PHDR.p_vaddr = 0x7777000` with valid file coverage (`p_offset=64`) -> `-12`;
       - oversized-but-covered `PT_PHDR.p_memsz = 113 > table_size = 112` inside covering
         `PT_LOAD` (`p_memsz = 176 >= 113`) -> `-12` (both `validate-other-phdr` and `elf64-validate`);
       - `PT_PHDR.p_memsz = 256` overflowing `PT_LOAD.p_memsz = 176` -> `phdr-covered-by-load? = false`;
       - `PT_PHDR.p_memsz = 100 < p_filesz = 112` -> `validate-other-phdr = -6`. -/
theorem elf64_phdr_vaddr_memsz_tiein_spec :
    (∀ (load_off load_va load_filesz load_memsz phdr_off phdr_va phdr_filesz phdr_memsz : Int),
      elf_checked_phdr_covered_by_load_p_typed
        load_off load_va load_filesz load_memsz phdr_off phdr_va phdr_filesz phdr_memsz = true ↔
        phdr_va ≥ 0 ∧
        phdr_memsz = phdr_filesz ∧
        load_off ≤ phdr_off ∧
        phdr_off + phdr_filesz ≤ load_off + load_filesz ∧
        load_va + (phdr_off - load_off) = phdr_va ∧
        phdr_va + phdr_memsz ≤ load_va + load_memsz) ∧
    elf_checked_phdr_covered_by_load_p_typed 0 4194304 176 176 64 4194368 112 256 = false ∧
    elf_checked_phdr_covered_by_load_p_typed 0 4194304 176 176 64 4194368 112 113 = false ∧
    elf_checked_validate_other_phdr_typed [] 0 176 0 64 2 0 0 6 4 64 112 100 8 = -6 ∧
    elf_checked_validate_other_phdr_typed [] 0 176 0 64 2 0 0 6 4 64 112 113 8 = -12 ∧
    elf_checked_elf64_validate_typed bufPhdrValid 0 176 0 16 16 = 176 ∧
    elf_checked_elf64_validate_typed bufPhdrSpoofVa 0 176 0 16 16 = -12 ∧
    elf_checked_elf64_validate_typed bufPhdrOversizeCov 0 176 0 16 16 = -12 := by
  refine ⟨?_, rfl, rfl, rfl, rfl, ?_, ?_, ?_⟩
  · intro load_off load_va load_filesz load_memsz phdr_off phdr_va phdr_filesz phdr_memsz
    unfold elf_checked_phdr_covered_by_load_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
    constructor
    · rintro ⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩; exact ⟨h1, h2, h3, h4, h5, h6⟩
    · rintro ⟨h1, h2, h3, h4, h5, h6⟩; exact ⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩
  · exact elf64_validate_of_all_ok bufPhdrValid 0 176 0 16 16 false 2 4194304 64 2 0 0
      [0, -1, -1, -1, -1, -1, -1, 0, 1, 4194304, 4194480, 33, -1, -1]
      rfl rfl (by omega) (by omega) (by omega) (by omega)
      rfl rfl rfl rfl rfl rfl rfl rfl (by omega)
      (by unfold elf_checked_scan_phdrs_loop_typed; unfold elf_checked_scan_phdrs_loop_typed
          unfold elf_checked_scan_phdrs_loop_typed; rfl)
      (by decide) (by decide) rfl
  · exact elf64_validate_of_phdr_fail bufPhdrSpoofVa 0 176 0 16 16 (-12) false 2 4194304 64 2
      [-12, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]
      rfl rfl (by omega) (by omega) (by omega) (by omega)
      rfl rfl rfl rfl rfl rfl (by omega)
      (by unfold elf_checked_scan_phdrs_loop_typed; unfold elf_checked_scan_phdrs_loop_typed
          unfold elf_checked_scan_phdrs_loop_typed; rfl)
      (by decide) rfl (by omega)
  · exact elf64_validate_of_phdr_fail bufPhdrOversizeCov 0 176 0 16 16 (-12) false 2 4194304 64 2
      [-12, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]
      rfl rfl (by omega) (by omega) (by omega) (by omega)
      rfl rfl rfl rfl rfl rfl (by omega)
      (by unfold elf_checked_scan_phdrs_loop_typed; rfl)
      (by decide) rfl (by omega)

set_option maxRecDepth 8192 in
/-- Full 3-segment same-page W^X permission-accumulation invariant on the actual extracted
    `or-flags` and `scan-phdrs-loop`:
    1. Universal `or-flags` monotonicity on `0..7`: `or-flags a b` stays in `0..7` and
       preserves both `PF_X` (bit 1) and `PF_W` (bit 2) from either operand;
    2. Universal `scan-phdrs-loop` step preservation: when a `PT_LOAD` segment (`load_cnt > 0`)
       ends on the same 4 KiB page (`(va_end - 1) / 4096 = prev_end_page`), `scan-phdrs-loop`
       accumulates `prev_p_flags' = or-flags prev_p_flags p_flags` into the next step;
    3. End-to-end 3-segment same-page `PT_LOAD` rejection witness (`W` + `R` + `X` sharing
       one 4 KiB page `0x400`) rejected with exact `-7`. -/
theorem elf64_scan_phdrs_three_load_page_wx_accum :
    (∀ a b : Int, 0 ≤ a → a ≤ 7 → 0 ≤ b → b ≤ 7 →
      0 ≤ elf_checked_or_flags_typed a b ∧ elf_checked_or_flags_typed a b ≤ 7 ∧
      ((elf_checked_bit_set_p_typed a 1 = true ∨ elf_checked_bit_set_p_typed b 1 = true) →
        elf_checked_bit_set_p_typed (elf_checked_or_flags_typed a b) 1 = true) ∧
      ((elf_checked_bit_set_p_typed a 2 = true ∨ elf_checked_bit_set_p_typed b 2 = true) →
        elf_checked_bit_set_p_typed (elf_checked_or_flags_typed a b) 2 = true)) ∧
    (∀ (buf : List Int) (pos n : Int) (be : Bool)
       (flags e_type e_entry e_phoff e_phnum i load_cnt min_va max_va pep ppf seg_flags : Int)
       (entry_ok phdr_mapped : Bool) (phdr_va phdr_memsz interp_off interp_len : Int) (m : List Int)
       (rem : Int) (hrem : rem ≥ 0) (_hilt : i < e_phnum) (hrempos : rem > 0),
      let off := (pos + e_phoff) + i * 56
      let p_type := elf_checked_read_u32_typed buf off be
      let p_flags := elf_checked_read_u32_typed buf (off + 4) be
      let p_offset := elf_checked_read_u64_at_typed buf (off + 8) be
      let p_vaddr := elf_checked_read_u64_at_typed buf (off + 16) be
      let p_paddr := elf_checked_read_u64_at_typed buf (off + 24) be
      let p_filesz := elf_checked_read_u64_at_typed buf (off + 32) be
      let p_memsz := elf_checked_read_u64_at_typed buf (off + 40) be
      let p_align := elf_checked_read_u64_at_typed buf (off + 48) be
      let va_end := if _h : ((decide (p_vaddr < 0)) || (decide (p_memsz < 0))) = true then -1
                    else elf_checked_add_bounded_typed p_vaddr p_memsz
      p_type = 1 → load_cnt > 0 → Int.fdiv (va_end - 1) 4096 = pep →
      p_offset ≥ 0 ∧ p_vaddr ≥ 0 ∧ p_paddr ≥ 0 ∧ p_filesz ≥ 0 ∧ p_memsz ≥ 0 ∧ p_align ≥ 0 ∧ va_end ≥ 0 →
      elf_checked_validate_pt_load_typed n flags p_flags p_offset p_vaddr p_filesz p_memsz
        p_align va_end load_cnt max_va pep ppf = 0 →
      elf_checked_scan_phdrs_loop_typed buf pos n be flags e_type e_entry e_phoff e_phnum
        i load_cnt min_va max_va pep ppf seg_flags entry_ok phdr_mapped phdr_va phdr_memsz
        interp_off interp_len m rem hrem =
      elf_checked_scan_phdrs_loop_typed buf pos n be flags e_type e_entry e_phoff e_phnum
        (i + 1) (load_cnt + 1) min_va va_end pep (elf_checked_or_flags_typed ppf p_flags)
        (if elf_checked_phdr_seg_flag_bit_typed 1 p_flags > 0
         then elf_checked_set_bit_typed seg_flags (elf_checked_phdr_seg_flag_bit_typed 1 p_flags)
         else seg_flags)
        (if entry_ok = true then true
         else if elf_checked_bit_set_p_typed p_flags 1 = true then
           if e_entry > 0 then if p_vaddr ≤ e_entry then decide (e_entry < va_end) else false else false
         else false)
        (if phdr_mapped = true then true
         else if elf_checked_bit_set_p_typed seg_flags 32 = true then
           elf_checked_phdr_covered_by_load_p_typed p_offset p_vaddr p_filesz p_memsz
             e_phoff phdr_va (e_phnum * 56) phdr_memsz
         else false)
        phdr_va phdr_memsz interp_off interp_len m (rem - 1) (by omega)) ∧
    elf_checked_elf64_validate_typed buf3LoadWRX 0 232 0 16 16 = -7 := by
  refine ⟨?_, ?_, ?_⟩
  · intro a b ha0 ha7 hb0 hb7
    have ha : a = 0 ∨ a = 1 ∨ a = 2 ∨ a = 3 ∨ a = 4 ∨ a = 5 ∨ a = 6 ∨ a = 7 := by omega
    have hb : b = 0 ∨ b = 1 ∨ b = 2 ∨ b = 3 ∨ b = 4 ∨ b = 5 ∨ b = 6 ∨ b = 7 := by omega
    rcases ha with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
    rcases hb with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
    decide
  · intro buf pos n be flags e_type e_entry e_phoff e_phnum i load_cnt min_va max_va pep ppf seg_flags
          entry_ok phdr_mapped phdr_va phdr_memsz interp_off interp_len m rem hrem hilt hrempos
          off p_type p_flags p_offset p_vaddr p_paddr p_filesz p_memsz p_align va_end
          hpt1 hlc hsame hnn hval0
    have hstep := (elf64_scan_phdrs_pt_load_ascending_sound.2
      buf pos n be flags e_type e_entry e_phoff e_phnum i load_cnt min_va max_va pep ppf seg_flags
      entry_ok phdr_mapped phdr_va phdr_memsz interp_off interp_len m rem hrem hilt hrempos
      hpt1 hnn hval0).2.2.2
    rw [hstep]
    have hlc0 : ¬ (load_cnt = 0) := by omega
    dsimp only [va_end, off, p_vaddr, p_memsz, p_flags, p_offset, p_filesz] at hsame ⊢
    simp only [hlc0, hsame, hlc, decide_true, Bool.and_true, ↓reduceIte]
  · exact elf64_validate_of_phdr_fail buf3LoadWRX 0 232 0 16 16 (-7) false 2 4194520 64 3
      [-7, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]
      rfl rfl (by omega) (by omega) (by omega) (by omega)
      rfl rfl rfl rfl rfl rfl (by omega)
      (by unfold elf_checked_scan_phdrs_loop_typed; unfold elf_checked_scan_phdrs_loop_typed
          unfold elf_checked_scan_phdrs_loop_typed; rfl)
      (by decide) rfl (by omega)

set_option maxRecDepth 8192 in
/-- Concrete `ET_EXEC` witness pinning `validate-other-phdr` fallback branch (`PT_NOTE` ending
    exact EOF with `p_filesz == p_memsz`, `PT_GNU_EH_FRAME`, RX `PT_LOAD`, RW `PT_GNU_STACK`),
    plus exact `-6` rejection when `PT_NOTE` has `p_filesz > p_memsz` or exceeds EOF. -/
theorem witness_et_exec_other_phdrs_and_eof :
    elf_checked_elf64_validate_typed bufExecOther 0 289 16 16 16 = 289 ∧
    elf_checked_validate_other_phdr_typed [] 0 289 0 64 4 1 1 4 4 280 2 1 4 = -6 ∧
    elf_checked_validate_other_phdr_typed [] 0 289 0 64 4 1 1 4 4 289 1 1 4 = -6 := by
  refine ⟨?_, rfl, rfl⟩
  exact elf64_validate_of_all_ok bufExecOther 0 289 16 16 16 false 2 4194592 64 4 0 0
    [0, -1, -1, -1, -1, -1, -1, 0, 1, 4194304, 4194593, 3, -1, -1]
    rfl rfl (by omega) (by omega) (by omega) (by omega)
    rfl rfl rfl rfl rfl rfl rfl rfl (by omega)
    (by unfold elf_checked_scan_phdrs_loop_typed; unfold elf_checked_scan_phdrs_loop_typed
        unfold elf_checked_scan_phdrs_loop_typed; unfold elf_checked_scan_phdrs_loop_typed
        unfold elf_checked_scan_phdrs_loop_typed; rfl)
    (by decide) (by decide) rfl

set_option maxRecDepth 8192 in
/-- Encoder `e_shstrndx` / `e_shoff = 64` bounds and `0xAA`-filled buffer round-trip witness
    with `0x00` and `0xFF` bytes (proving zero-byte and `0xFF`-byte `put-u8` writes
    overwrite dirty `0xAA` buffers accurately and validate cleanly). -/
theorem witness_encoders_aa_buf_and_shdr_bounds :
    let aaEhdr := elf_checked_elf64_encode_ehdr_into_typed 1 62 0 0 0 0 0 0 2 (List.replicate 64 170) 0
    elf_checked_elf64_encode_ehdr_check_typed 2 62 0 0 0 64 1 0 0 64 0 = 64 ∧
    elf_checked_elf64_encode_ehdr_check_typed 2 62 0 0 0 63 1 0 0 64 0 = -5 ∧
    elf_checked_elf64_encode_ehdr_check_typed 2 62 0 0 0 64 2 2 0 64 0 = -5 ∧
    elf_checked_elf64_encode_ehdr_check_typed 2 62 0 0 0 64 2 (-1) 0 64 0 = -5 ∧
    elf_checked_elf64_encode_ehdr_check_typed 2 62 0 0 0 0 0 1 0 64 0 = -5 ∧
    aaEhdr = mkEhdrLE 1 62 0 0 0 0 0 0 ∧
    elf_checked_elf64_validate_typed aaEhdr 0 64 2 16 16 = 64 ∧
    elf_checked_copy_u8_typed [0, 255] 0 [170, 170] 0 2 = [0, 255] := by
  have heh : elf_checked_elf64_encode_ehdr_into_typed 1 62 0 0 0 0 0 0 2 (List.replicate 64 170) 0 =
      mkEhdrLE 1 62 0 0 0 0 0 0 := rfl
  have hcp : elf_checked_copy_u8_typed [0, 255] 0 [170, 170] 0 2 = [0, 255] := by
    unfold elf_checked_copy_u8_typed
    unfold elf_checked_copy_u8_loop_typed; unfold elf_checked_copy_u8_loop_typed
    unfold elf_checked_copy_u8_loop_typed
    rfl
  dsimp only
  refine ⟨rfl, rfl, rfl, rfl, rfl, heh, ?_, hcp⟩
  rw [heh]
  exact elf64_validate_of_all_ok (mkEhdrLE 1 62 0 0 0 0 0 0) 0 64 2 16 16 false 1 0 0 0 0 0
    [0, -1, -1, -1, -1, -1, -1, 0, 0, -1, -1, 0, -1, -1]
    rfl rfl (by omega) (by omega) (by omega) (by omega)
    rfl rfl rfl rfl rfl rfl rfl rfl (by omega)
    (by rw [elf_checked_scan_phdrs_loop_typed]; rfl)
    (by decide) (by decide) rfl

/-! ## Section 5: Axiom Audit for Every Public Theorem -/

#print axioms elf64_flags_bounds_exact
#print axioms elf64_meta_fail_clears_all_slots
#print axioms elf64_read_u64_safe_61bit_bounds
#print axioms elf64_pow2_iff_exact_pow2
#print axioms elf64_load_align_ok_spec
#print axioms elf64_wx_forbidden_and_gnu_relro_spec
#print axioms elf64_page_wx_conflict_impossible
#print axioms elf64_et_dyn_and_flag_require_gnu_stack
#print axioms elf64_scan_phdrs_pt_load_ascending_sound
#print axioms elf64_validate_other_phdr_security
#print axioms elf64_shdr_security
#print axioms elf64_encoders_error_leave_dst_untouched
#print axioms elf64_validate_after_ehdr
#print axioms elf64_validate_of_phdr_fail
#print axioms elf64_validate_of_shdr_fail
#print axioms elf64_validate_of_all_ok
#print axioms witness_err_neg1_args_flags_caps
#print axioms witness_err_neg2_truncated_and_bad_ident
#print axioms witness_err_neg3_bad_type_machine_version
#print axioms witness_err_neg4_ehdr_sizes_and_shn_loreserve
#print axioms witness_err_neg5_table_oob_shstrndx_and_u64_overflow
#print axioms witness_err_neg6_segment_bounds_overflow_user_va
#print axioms witness_err_neg7_wx_and_page_wx_conflict
#print axioms witness_err_neg7_gnu_stack_and_gnu_relro
#print axioms witness_err_neg8_p_align_and_congruence
#print axioms witness_err_neg9_overlapping_pt_load
#print axioms witness_err_neg10_missing_load_and_bad_entry
#print axioms witness_err_neg11_pt_interp_security
#print axioms witness_err_neg12_tls_phdr_dynamic_stack_dup
#print axioms witness_err_neg13_shdr_security
#print axioms witness_encoders_and_minimal_exec_roundtrip
#print axioms witness_valid_rich_le_and_be_elfs
#print axioms elf64_phdr_vaddr_memsz_tiein_spec
#print axioms elf64_scan_phdrs_three_load_page_wx_accum
#print axioms witness_et_exec_other_phdrs_and_eof
#print axioms witness_encoders_aa_buf_and_shdr_bounds

end ElfCheckedProof
