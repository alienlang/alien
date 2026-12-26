-- @alien-proof: design-model-only
-- This file does not detect regressions in shipped .aln code.
/-
  AlienDW-GPU Formal Verification: Radix Sort Digit Bounds, Stability & IEEE-754 Bijection
  Pure Lean 4 (Init-only, 0 sorry, 0 native_decide, -DwarningAsError=true).
-/
namespace AlienDwGpu.RadixBounds

def radixDigit (key shift bits : Nat) : Nat :=
  (key / (2 ^ shift)) % (2 ^ bits)

theorem radix_digit_lt (key shift bits : Nat) :
    radixDigit key shift bits < 2 ^ bits := by
  unfold radixDigit
  exact Nat.mod_lt _ (Nat.two_pow_pos bits)

theorem radix_passes_cover_32_8bit : 4 * 8 = 32 := rfl
theorem radix_passes_cover_64_8bit : 8 * 8 = 64 := rfl
theorem radix_passes_cover_32_11bit : 11 + 11 + 10 = 32 := rfl
theorem radix_passes_cover_64_11bit : 5 * 11 + 9 = 64 := rfl

def histSum (h : Nat → Nat) : Nat → Nat
  | 0 => 0
  | n + 1 => histSum h n + h n

theorem radix_hist_conservation_step (h : Nat → Nat) (b : Nat) :
    histSum h (b + 1) = histSum h b + h b := rfl

theorem radix_prefix_partition_disjoint (h : Nat → Nat) (b1 b2 : Nat) (hlt : b1 < b2) :
    histSum h b1 + h b1 ≤ histSum h b2 := by
  induction b2 with
  | zero => omega
  | succ k ih =>
    have hcases : b1 = k ∨ b1 < k := by omega
    rcases hcases with rfl | hlt'
    · simp [histSum]
    · have hprev := ih hlt'
      simp [histSum]
      omega

/- Multi-pass LSD radix stability composition: if sorted on lower bits mod M and
   stably sorted on high quotient / M, the result is globally sorted! -/
theorem lsd_radix_stability_compose (a b M : Nat) (hM : M > 0)
    (hHigh : a / M ≤ b / M)
    (hLowIfEq : a / M = b / M → a % M ≤ b % M) :
    a ≤ b := by
  have ha : a = M * (a / M) + a % M := (Nat.div_add_mod a M).symm
  have hb : b = M * (b / M) + b % M := (Nat.div_add_mod b M).symm
  rcases Nat.lt_or_eq_of_le hHigh with hlt | heq
  · have h1 : a / M + 1 ≤ b / M := hlt
    have h2 : M * (a / M + 1) ≤ M * (b / M) := Nat.mul_le_mul_left M h1
    have hmod : a % M < M := Nat.mod_lt a hM
    rw [Nat.mul_add, Nat.mul_one] at h2
    omega
  · have hlow := hLowIfEq heq
    rw [ha, hb, heq]
    omega

/- Independent structural IEEE-754 float32 total-order bijection on all 2^32 bit patterns -/
def signMask32 : UInt32 := 0x80000000
def maskAll32 : UInt32 := 0xFFFFFFFF

def encFloat32 (bits : UInt32) : UInt32 :=
  if (bits &&& signMask32) != 0 then bits ^^^ maskAll32 else bits ^^^ signMask32

def decFloat32 (enc : UInt32) : UInt32 :=
  if (enc &&& signMask32) != 0 then enc ^^^ signMask32 else enc ^^^ maskAll32

structure F32Struct where
  neg : Bool
  mag : Nat
  hMag : mag < 2 ^ 31

def toStruct32 (bits : UInt32) : F32Struct :=
  { neg := bits.toNat ≥ 2 ^ 31
    mag := bits.toNat % 2 ^ 31
    hMag := Nat.mod_lt _ (by decide) }

def structOrd32 (a b : F32Struct) : Prop :=
  match a.neg, b.neg with
  | true, false => True
  | false, true => False
  | true, true => b.mag ≤ a.mag
  | false, false => a.mag ≤ b.mag

def encNat32 (x : Nat) : Nat :=
  if x ≥ 2 ^ 31 then (2 ^ 32 - 1) - x else x + 2 ^ 31

def decNat32 (y : Nat) : Nat :=
  if y ≥ 2 ^ 31 then y - 2 ^ 31 else (2 ^ 32 - 1) - y

theorem float_total_order_bijection_left (x : Nat) (hx : x < 2 ^ 32) :
    decNat32 (encNat32 x) = x := by
  unfold decNat32 encNat32
  split <;> split <;> omega

theorem float_total_order_bijection_right (y : Nat) (hy : y < 2 ^ 32) :
    encNat32 (decNat32 y) = y := by
  unfold encNat32 decNat32
  split <;> split <;> omega

theorem float_total_order_matches_struct (x y : Nat)
    (hx : x < 2 ^ 32) (hy : y < 2 ^ 32) :
    encNat32 x ≤ encNat32 y ↔
      structOrd32 ⟨x ≥ 2 ^ 31, x % 2 ^ 31, Nat.mod_lt _ (by decide)⟩
                  ⟨y ≥ 2 ^ 31, y % 2 ^ 31, Nat.mod_lt _ (by decide)⟩ := by
  unfold encNat32 structOrd32
  by_cases h1 : x ≥ 2 ^ 31 <;> by_cases h2 : y ≥ 2 ^ 31 <;> simp [h1, h2] <;> omega

theorem encFloat32_eq_encNat32 (b : UInt32) :
    (encFloat32 b).toNat = encNat32 b.toNat := by
  have hb : b.toNat < 2 ^ 32 := b.toBitVec.isLt
  unfold encFloat32 encNat32 signMask32 maskAll32
  have hTest31 : b.toNat.testBit 31 = decide (b.toNat ≥ 2 ^ 31) := by
    rw [Nat.testBit_eq_decide_div_mod_eq]
    by_cases h : b.toNat ≥ 2 ^ 31 <;> simp [h] <;> omega
  have hAndNat : (b &&& (0x80000000 : UInt32)).toNat =
      if b.toNat ≥ 2 ^ 31 then 2 ^ 31 else 0 := by
    apply Nat.eq_of_testBit_eq
    intro i
    show (b.toNat &&& (2 ^ 31)).testBit i = (if b.toNat ≥ 2 ^ 31 then 2 ^ 31 else 0).testBit i
    rw [Nat.testBit_and, Nat.testBit_two_pow]
    by_cases hi : 31 = i
    · subst hi; by_cases h : b.toNat ≥ 2 ^ 31
      · simp [h, hTest31]; decide
      · simp [h, hTest31]
    · by_cases h : b.toNat ≥ 2 ^ 31
      · simp only [h, ite_true, hi, decide_false, Bool.and_false]
        rw [Nat.testBit_two_pow]; simp [hi]
      · simp [h, hi]
  have hCond : ((b &&& (0x80000000 : UInt32)) != 0) = decide (b.toNat ≥ 2 ^ 31) := by
    by_cases h : b.toNat ≥ 2 ^ 31
    · have hne : (b &&& (0x80000000 : UInt32)) ≠ 0 := by
        intro heq; have := congrArg UInt32.toNat heq; rw [hAndNat] at this; simp [h] at this
      simp [h, hne]
    · have heq : (b &&& (0x80000000 : UInt32)) = 0 := by
        apply UInt32.eq_of_toBitVec_eq; apply BitVec.eq_of_toNat_eq
        show (b &&& (0x80000000 : UInt32)).toNat = 0
        rw [hAndNat]; simp [h]
      simp [h, heq]
  rw [hCond]
  by_cases h : b.toNat ≥ 2 ^ 31
  · simp only [h, decide_true, ite_true]
    have hx : (b ^^^ (0xFFFFFFFF : UInt32)).toNat = (2 ^ 32 - 1) - b.toNat := by
      have h1 : (b ^^^ (0xFFFFFFFF : UInt32)).toNat =
          (b.toBitVec ^^^ BitVec.allOnes 32).toNat := rfl
      rw [h1, BitVec.xor_allOnes, BitVec.toNat_not]
      change 2 ^ 32 - 1 - b.toNat = (2 ^ 32 - 1) - b.toNat
      rfl
    exact hx
  · simp only [h, decide_false, ite_false]
    apply Nat.eq_of_testBit_eq
    intro i
    show (b.toNat ^^^ (2 ^ 31)).testBit i = (b.toNat + 2 ^ 31).testBit i
    rw [Nat.testBit_xor, Nat.testBit_two_pow]
    by_cases hi : i < 31
    · have hne : ¬(31 = i) := by omega
      simp only [hne, decide_false, Bool.xor_false]
      rw [Nat.testBit_eq_decide_div_mod_eq, Nat.testBit_eq_decide_div_mod_eq]
      have hpow : 2 ^ 31 = (2 ^ (31 - i)) * 2 ^ i := by rw [← Nat.pow_add]; congr 1; omega
      have hdiv : (b.toNat + 2 ^ 31) / 2 ^ i = b.toNat / 2 ^ i + 2 ^ (31 - i) := by
        rw [hpow, Nat.add_mul_div_right _ _ (Nat.two_pow_pos i)]
      have heven : 2 ^ (31 - i) % 2 = 0 := by
        have hpos : 31 - i = (30 - i) + 1 := by omega
        rw [hpos, Nat.pow_succ]; omega
      have hmodEq : (b.toNat / 2 ^ i + 2 ^ (31 - i)) % 2 = (b.toNat / 2 ^ i) % 2 := by omega
      rw [hdiv, hmodEq]
    · by_cases hi31 : i = 31
      · subst hi31
        simp only [decide_true, hTest31, h, decide_false, Bool.false_xor]
        rw [Nat.testBit_eq_decide_div_mod_eq]
        have : (b.toNat + 2 ^ 31) / 2 ^ 31 = 1 := by omega
        simp [this]
      · have hgt : 32 ≤ i := by omega
        have hne : ¬(31 = i) := by omega
        have hlt1 : b.toNat < 2 ^ i := Nat.lt_of_lt_of_le (by omega) (Nat.pow_le_pow_right (by omega) hgt)
        have hlt2 : b.toNat + 2 ^ 31 < 2 ^ i := Nat.lt_of_lt_of_le (by omega) (Nat.pow_le_pow_right (by omega) hgt)
        simp only [hne, decide_false, Bool.xor_false, Nat.testBit_lt_two_pow hlt1, Nat.testBit_lt_two_pow hlt2]

theorem float_total_order_neg_zero_lt_pos_zero :
    encNat32 0x80000000 < encNat32 0x00000000 := by
  decide

end AlienDwGpu.RadixBounds
