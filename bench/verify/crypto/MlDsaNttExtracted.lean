import Init

/-! Typed scalar bridge for the production ML-DSA NTT module. The marked
    region is a slice of the alien-lean output, including its 61-bit operations.
    Run check-mldsa-extraction.aln from the checkout root with build on PATH to
    compare it against a fresh extraction (or pass --write to update it).
    This models the source arithmetic on the indicated input ranges, not the
    compiled machine code, the vector transforms, or their timing. -/

namespace MlDsaNttExtracted

-- BEGIN EXTRACTED
abbrev aFxModVal : Int := 2305843009213693952
abbrev aFxHalf   : Int := 1152921504606846976
@[simp] def aFxWrap (n : Int) : Int :=
  let m := Int.emod n aFxModVal
  if m >= aFxHalf then m - aFxModVal else m
@[simp] def aFxAddInt (a b : Int) : Int := aFxWrap (aFxWrap a + aFxWrap b)
@[simp] def aFxSubInt (a b : Int) : Int := aFxWrap (aFxWrap a - aFxWrap b)
@[simp] def aFxMulInt (a b : Int) : Int := aFxWrap (aFxWrap a * aFxWrap b)
@[simp] def aFxAndInt (a b : Int) : Int :=
  aFxWrap (Int.ofNat ((Int.emod a aFxModVal).toNat &&& (Int.emod b aFxModVal).toNat))
@[simp] def aFxOrInt (a b : Int) : Int :=
  aFxWrap (Int.ofNat ((Int.emod a aFxModVal).toNat ||| (Int.emod b aFxModVal).toNat))
@[simp] def aFxXorInt (a b : Int) : Int :=
  aFxWrap (Int.ofNat ((Int.emod a aFxModVal).toNat ^^^ (Int.emod b aFxModVal).toNat))
@[simp] def aFxShlInt (a b : Int) : Int :=
  let s := (Int.emod (aFxWrap b) 64).toNat
  aFxWrap (Int.ofNat ((Int.emod a aFxModVal).toNat <<< s))
@[simp] def aFxShrInt (a b : Int) : Int :=
  let s := (Int.emod (aFxWrap b) 64).toNat
  aFxWrap (Int.fdiv (aFxWrap a) ((2 : Int) ^ s))
structure Parts where
  hi : Int
  lo : Int
  deriving Repr, DecidableEq

@[simp] def sign_mask_typed (__xal_var_x : Int) : Int :=
  (aFxShrInt __xal_var_x 60)

@[simp] def eq_mask_typed (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (let __xal_var_x := (aFxXorInt __xal_var_a __xal_var_b); (aFxXorInt (-1) (sign_mask_typed (aFxOrInt __xal_var_x (aFxSubInt 0 __xal_var_x)))))

@[simp] def signed32_typed (__xal_var_x : Int) : Int :=
  (aFxSubInt (aFxXorInt (aFxAndInt __xal_var_x 4294967295) 2147483648) 2147483648)

@[simp] def montgomery_reduce_typed (__xal_var_a : Int) : Int :=
  (let __xal_var_t0 := (signed32_typed (aFxMulInt (signed32_typed __xal_var_a) 58728449)); (aFxShrInt (aFxSubInt __xal_var_a (aFxMulInt __xal_var_t0 8380417)) 32))

@[simp] def power_high_typed (__xal_var_r : Int) : Int :=
  (aFxShrInt (aFxAddInt __xal_var_r 4095) 13)

@[simp] def power_low_typed (__xal_var_r : Int) (__xal_var_hi : Int) : Int :=
  (aFxSubInt __xal_var_r (aFxShlInt __xal_var_hi 13))

@[simp] def power2_round_typed (__xal_var_r : Int) : Parts :=
  (Parts.mk (power_high_typed __xal_var_r) (power_low_typed __xal_var_r (power_high_typed __xal_var_r)))

@[simp] def raw_high_typed (__xal_var_r : Int) (__xal_var_gamma2 : Int) : Int :=
  (let __xal_var_a := (aFxShlInt __xal_var_gamma2 1); (let __xal_var_x := (aFxAddInt __xal_var_r (aFxSubInt __xal_var_gamma2 1)); (let __xal_var_m := (if _h : (aFxWrap __xal_var_gamma2) = (aFxWrap 95232) then 22550 else 8200); (let __xal_var_h := (aFxShrInt (aFxMulInt __xal_var_x __xal_var_m) 32); (aFxSubInt __xal_var_h (sign_mask_typed (aFxSubInt (aFxMulInt (aFxAddInt __xal_var_h 1) __xal_var_a) (aFxAddInt __xal_var_x 1))))))))

@[simp] def high_modulus_typed (__xal_var_gamma2 : Int) : Int :=
  (if _h : (aFxWrap __xal_var_gamma2) = (aFxWrap 95232) then 44 else 16)

@[simp] def high_bits_typed (__xal_var_r : Int) (__xal_var_gamma2 : Int) : Int :=
  (let __xal_var_h := (raw_high_typed __xal_var_r __xal_var_gamma2); (aFxAndInt __xal_var_h (aFxXorInt (-1) (eq_mask_typed __xal_var_h (high_modulus_typed __xal_var_gamma2)))))

@[simp] def low_bits_typed (__xal_var_r : Int) (__xal_var_gamma2 : Int) : Int :=
  (let __xal_var_h := (raw_high_typed __xal_var_r __xal_var_gamma2); (aFxAddInt (aFxSubInt __xal_var_r (aFxMulInt __xal_var_h (aFxShlInt __xal_var_gamma2 1))) (eq_mask_typed __xal_var_h (high_modulus_typed __xal_var_gamma2))))

@[simp] def decompose_typed (__xal_var_r : Int) (__xal_var_gamma2 : Int) : Parts :=
  (Parts.mk (high_bits_typed __xal_var_r __xal_var_gamma2) (low_bits_typed __xal_var_r __xal_var_gamma2))

-- END EXTRACTED

private def Fits (x : Int) : Prop := -aFxHalf ≤ x ∧ x < aFxHalf

private theorem wrap_eq (x : Int) (h : Fits x) : aFxWrap x = x := by
  unfold Fits aFxHalf at h
  change (if x % 2305843009213693952 ≥ 1152921504606846976 then
    x % 2305843009213693952 - 2305843009213693952 else x % 2305843009213693952) = x
  split <;> omega

private theorem add_exact (a b : Int) (ha : Fits a) (hb : Fits b) (h : Fits (a+b)) :
    aFxAddInt a b = a+b := by unfold aFxAddInt; rw [wrap_eq _ ha, wrap_eq _ hb, wrap_eq _ h]

private theorem sub_exact (a b : Int) (ha : Fits a) (hb : Fits b) (h : Fits (a-b)) :
    aFxSubInt a b = a-b := by unfold aFxSubInt; rw [wrap_eq _ ha, wrap_eq _ hb, wrap_eq _ h]

private theorem mul_exact (a b : Int) (ha : Fits a) (hb : Fits b) (h : Fits (a*b)) :
    aFxMulInt a b = a*b := by unfold aFxMulInt; rw [wrap_eq _ ha, wrap_eq _ hb, wrap_eq _ h]

private theorem shr_exact (a b : Int) (hb : 0 ≤ b ∧ b < 64) (ha : Fits a)
    (hq : Fits (a / (2 ^ b.toNat))) : aFxShrInt a b = a / (2 ^ b.toNat) := by
  change aFxWrap (Int.fdiv (aFxWrap a) (2 ^ (aFxWrap b % 64).toNat)) = _
  rw [wrap_eq b (by unfold Fits aFxHalf; omega), Int.emod_eq_of_lt hb.1 hb.2,
      wrap_eq a ha]
  have hp : (0 : Int) ≤ 2 ^ b.toNat := Int.pow_nonneg (by decide)
  simp only [Int.fdiv_eq_ediv, hp, true_or, ite_true, Int.sub_zero, wrap_eq _ hq]

private theorem shl_exact (a b : Int) (hb : 0 ≤ b ∧ b < 64) (ha : 0 ≤ a ∧ a < aFxHalf)
    (hs : Fits (a * 2 ^ b.toNat)) : aFxShlInt a b = a * 2 ^ b.toNat := by
  change aFxWrap (Int.ofNat ((a % aFxModVal).toNat <<< (aFxWrap b % 64).toNat)) = _
  rw [wrap_eq b (by unfold Fits aFxHalf; omega), Int.emod_eq_of_lt hb.1 hb.2,
      Int.emod_eq_of_lt ha.1 (by unfold aFxHalf aFxModVal at *; omega), Nat.shiftLeft_eq]
  change aFxWrap ((↑a.toNat : Int) * (↑(2^b.toNat : Nat) : Int)) = _
  rw [Int.natCast_pow, Int.toNat_of_nonneg ha.1]
  exact wrap_eq _ hs

private theorem signed32_eq (a : Int) : signed32_typed a = (a + 2147483648) % 4294967296 - 2147483648 := by
  have hn : ((a % aFxModVal).toNat &&& 4294967295) = (a % 4294967296).toNat := by
    rw [show (4294967295 : Nat) = 2^32-1 by decide, Nat.and_two_pow_sub_one_eq_mod]
    unfold aFxModVal
    omega
  have h : 0 ≤ a % 4294967296 ∧ a % 4294967296 < 4294967296 := by omega
  let n := (a % 4294967296).toNat
  have nx : n ^^^ 2147483648 < 2^32 := Nat.xor_lt_two_pow (by dsimp [n]; omega) (by decide)
  have hlow := Nat.xor_mod_two_pow (a := n) (b := 2147483648) (n := 31)
  have hhi := Nat.xor_div_two_pow (a := n) (b := 2147483648) (n := 31)
  change (n ^^^ 2147483648) % 2147483648 = n % 2147483648 ^^^ (0 : Nat) at hlow
  change (n ^^^ 2147483648) / 2147483648 = n / 2147483648 ^^^ (1 : Nat) at hhi
  rw [Nat.xor_zero] at hlow
  have he : n ^^^ 2147483648 = (n + 2147483648) % 4294967296 := by
    have hcases : n / 2147483648 = 0 ∨ n / 2147483648 = 1 := by dsimp [n]; omega
    rcases hcases with hd | hd
    · rw [hd] at hhi
      change _ = 1 at hhi
      omega
    · rw [hd] at hhi
      change _ = 0 at hhi
      omega
  have hand : aFxAndInt a 4294967295 = a % 4294967296 := by
    change aFxWrap (↑((a % aFxModVal).toNat &&& 4294967295) : Int) = _
    rw [hn, Int.toNat_of_nonneg h.1, wrap_eq _ (by unfold Fits aFxHalf; omega)]
  rw [signed32_typed, hand]
  change aFxSubInt (aFxWrap (Int.ofNat (((a % 4294967296) % aFxModVal).toNat ^^^ 2147483648))) 2147483648 = _
  rw [Int.emod_eq_of_lt h.1 (by unfold aFxModVal; omega)]
  change aFxSubInt (aFxWrap (↑(n ^^^ 2147483648) : Int)) 2147483648 = _
  rw [wrap_eq _ (by unfold Fits aFxHalf; omega)]
  rw [sub_exact] <;> (try unfold Fits aFxHalf) <;> omega

-- Congruence of the extracted fixnum code on the declared Montgomery input range.
theorem extracted_montgomery (a : Int) (ha : -17996808470921216 < a ∧ a < 17996808470921216) :
    (montgomery_reduce_typed a * 4294967296) % 8380417 = a % 8380417 := by
  let word := signed32_typed (signed32_typed a * 58728449)
  have h₁ : -2147483648 ≤ signed32_typed a ∧ signed32_typed a < 2147483648 := by rw [signed32_eq]; omega
  have h₂ : -2147483648 ≤ word ∧ word < 2147483648 := by unfold word; rw [signed32_eq]; omega
  have hs (x : Int) : signed32_typed x % 4294967296 = x % 4294967296 := by rw [signed32_eq]; omega
  have hw : (word * 8380417) % 4294967296 = a % 4294967296 := by
    unfold word
    rw [Int.mul_emod (signed32_typed _), hs, ← Int.mul_emod, Int.mul_assoc,
        Int.mul_emod (signed32_typed a), hs]
    have inv : (58728449 * 8380417 : Int) % 4294967296 = 1 := by decide
    rw [inv, Int.mul_one, Int.emod_emod]
  have hz : (a - word * 8380417) % 4294967296 = 0 := by
    rw [Int.sub_emod, hw, Int.sub_self, Int.zero_emod]
  unfold montgomery_reduce_typed
  rw [mul_exact] <;> (try unfold Fits aFxHalf) <;> (try omega)
  change aFxShrInt (aFxSubInt a (aFxMulInt word 8380417)) 32 * 4294967296 % 8380417 = _
  rw [mul_exact, sub_exact, shr_exact] <;> (try unfold Fits aFxHalf) <;>
    (try simp only [show (2 : Int) ^ (32 : Int).toNat = 4294967296 from rfl]) <;> omega

-- Both fields are projections of the extracted constructor, not an integer reimplementation.
theorem extracted_power2round (r : Int) (hr : 0 ≤ r ∧ r < 8380417) :
    let p := power2_round_typed r
    r = p.hi * 8192 + p.lo ∧ -4096 < p.lo ∧ p.lo ≤ 4096 := by
  have hi : power_high_typed r = (r + 4095) / 8192 := by
    rw [power_high_typed, add_exact, shr_exact] <;> (try unfold Fits aFxHalf) <;>
      (try simp only [show (2 : Int) ^ (13 : Int).toNat = 8192 from rfl]) <;> omega
  let h := (r + 4095) / 8192
  have hh : 0 ≤ h ∧ h ≤ 1023 := by unfold h; omega
  have lo : power_low_typed r h = r - h * 8192 := by
    rw [power_low_typed, shl_exact, sub_exact] <;> (try unfold Fits aFxHalf) <;>
      (try simp only [show (2 : Int) ^ (13 : Int).toNat = 8192 from rfl, aFxHalf]) <;> omega
  simp only [power2_round_typed, hi, ← show h = (r + 4095) / 8192 from rfl, lo]
  unfold h
  omega
private theorem raw_high_exact (r g : Int) (hr : 0 ≤ r ∧ r < 8380417)
    (hg : g = 95232 ∨ g = 261888) : raw_high_typed r g = (r + g - 1) / (2*g) := by
  have hp : (2 : Int)^((32 : Int).toNat) = 4294967296 := rfl
  have hsign (x : Int) (hx : Fits x) : sign_mask_typed x = if x < 0 then -1 else 0 := by
    have he : (2 : Int)^((60 : Int).toNat) = aFxHalf := rfl
    unfold sign_mask_typed
    rw [shr_exact _ _ (by decide) hx (by rw [he]; unfold Fits aFxHalf at *; omega), he]
    unfold Fits aFxHalf at *
    split <;> omega
  rcases hg with rfl | rfl <;> unfold raw_high_typed <;>
    simp only [show aFxShlInt 95232 1 = 190464 by decide,
      show aFxShlInt 261888 1 = 523776 by decide,
      show aFxSubInt 95232 1 = 95231 by decide, show aFxSubInt 261888 1 = 261887 by decide] <;>
    (first | rw [dite_eq_left True.intro] |
             rw [dite_eq_right (show aFxWrap 261888 ≠ aFxWrap 95232 by decide)]) <;>
    rw [add_exact r _, mul_exact, shr_exact, add_exact, mul_exact, add_exact,
      sub_exact (_ * _) (_ + _), hsign, sub_exact] <;>
    (try unfold Fits aFxHalf) <;> (try simp only [hp]) <;> (try omega)
  all_goals split <;> omega

-- The mask/wrap portion has only 45 or 17 possible inputs. Check the actual
-- extracted word operations for each of those inputs with kernel reduction.
private theorem wrap_bucket (h m : Int) (hh : 0 ≤ h ∧ h ≤ m) (hm : m = 44 ∨ m = 16) :
    let mask := eq_mask_typed h m
    mask = (if h = m then -1 else 0) ∧
      aFxAndInt h (aFxXorInt (-1) mask) = (if h = m then 0 else h) := by
  let check : Nat → Nat → Bool := fun m i =>
    decide (eq_mask_typed i m = (if i = m then -1 else 0) ∧
      aFxAndInt i (aFxXorInt (-1) (eq_mask_typed i m)) = (if i = m then 0 else (i : Int)))
  have hn : ↑h.toNat = h := Int.toNat_of_nonneg hh.1
  have h₄₄ : (List.range 45).all (check 44) = true := by decide +kernel
  have h₁₆ : (List.range 17).all (check 16) = true := by decide +kernel
  rcases hm with rfl | rfl
  · have hc := List.all_eq_true.mp h₄₄ h.toNat (List.mem_range.mpr (by omega))
    have hc' := of_decide_eq_true hc
    have he : h.toNat = 44 ↔ h = 44 := by omega
    simp only [hn, he] at hc'
    exact hc'
  · have hc := List.all_eq_true.mp h₁₆ h.toNat (List.mem_range.mpr (by omega))
    have hc' := of_decide_eq_true hc
    have he : h.toNat = 16 ↔ h = 16 := by omega
    simp only [hn, he] at hc'
    exact hc'

-- The extracted high and low projections agree with the FIPS decompositions,
-- including the last bucket, where the low part is r - q rather than r - (q-1).
theorem extracted_decompose (r g m : Int) (hr : 0 ≤ r ∧ r < 8380417)
    (hp : (g = 95232 ∧ m = 44) ∨ (g = 261888 ∧ m = 16)) :
    let p := decompose_typed r g
    let h := (r + g - 1) / (2*g)
    p.hi = (if h = m then 0 else h) ∧
    p.lo = (if h = m then r - 8380417 else r - h*(2*g)) := by
  have he := raw_high_exact r g hr (by omega)
  have hmod : high_modulus_typed g = m := by rcases hp with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;> decide
  let h := (r + g - 1) / (2*g)
  have hh : 0 ≤ h ∧ h ≤ m := by
    unfold h
    rcases hp with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;> omega
  obtain ⟨mask, highPart⟩ := wrap_bucket h m hh (by omega)
  change raw_high_typed r g = h at he
  simp only [decompose_typed, high_bits_typed, low_bits_typed, he, hmod]
  refine ⟨highPart, ?_⟩
  rw [mask]
  rcases hp with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;>
    simp only [show aFxShlInt 95232 1 = 190464 by decide, show aFxShlInt 261888 1 = 523776 by decide] <;>
    split <;> rw [mul_exact, sub_exact, add_exact] <;>
    (try unfold Fits aFxHalf) <;> (try unfold h at *) <;> omega

#print axioms extracted_montgomery
#print axioms extracted_power2round
#print axioms extracted_decompose

end MlDsaNttExtracted
