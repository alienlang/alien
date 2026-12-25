-- @alien-proof: design-spec
import Init

/-! Hand-modeled arithmetic and signing decisions for FIPS 204, not extracted
    Alien code. The mask proof starts at the three absolute maxima and the hint
    weight; it does not prove the production scans or their evaluation order.
    `zeta_256` checks the root, not the emitted table (the Alien regression checks
    all 256 slots). The verifier model starts at the size-checked wire fields
    and recomputed challenge. It does not prove code generation or timing. -/

namespace MlDsa

theorem small_nonfactor (d : Nat) (h1 : 1 < d) (h2 : d < 2895) :
    8380417 % d ≠ 0 := by
  have trial : ((List.range 2893).all (fun i => 8380417 % (i + 2) != 0)) = true := by
    decide +kernel
  have hd : d - 2 ∈ List.range 2893 := List.mem_range.mpr (by omega)
  have hc := List.all_eq_true.mp trial (d - 2) hd
  have he : d - 2 + 2 = d := by omega
  simpa [he] using hc

-- Any composite factorization has a factor below 2895, since 2895^2 > q.
theorem q_prime : 2 ≤ (8380417 : Nat) ∧
    ∀ a b : Nat, a * b = 8380417 → a = 1 ∨ b = 1 := by
  refine ⟨by decide, ?_⟩
  intro a b h
  by_cases ha : a = 1
  · exact Or.inl ha
  by_cases hb : b = 1
  · exact Or.inr hb
  have ha0 : a ≠ 0 := by intro hz; simp [hz] at h
  have hb0 : b ≠ 0 := by intro hz; simp [hz] at h
  by_cases hs : a < 2895
  · have hd : a ∣ 8380417 := ⟨b, h.symm⟩
    exact False.elim (small_nonfactor a (by omega) hs (Nat.mod_eq_zero_of_dvd hd))
  · by_cases ht : b < 2895
    · have hd : b ∣ 8380417 := ⟨a, by rw [Nat.mul_comm, h]⟩
      exact False.elim (small_nonfactor b (by omega) ht (Nat.mod_eq_zero_of_dvd hd))
    · have hm := Nat.mul_le_mul (show 2895 ≤ a by omega) (show 2895 ≤ b by omega)
      omega

-- The eight-bit-reversed twiddle table uses this primitive 512th root.
theorem zeta_256 : (1753 : Nat)^256 % 8380417 = 8380416 := by decide +kernel

-- Mathematical counterpart of sign-extending the low 32 bits.
def signed32 (x : Int) : Int := (x + 2147483648) % 4294967296 - 2147483648

def montWord (a : Int) : Int := signed32 (signed32 a * 58728449)

def mont (a : Int) : Int := (a - montWord a * 8380417) / 4294967296

theorem signed32_mod (a : Int) : signed32 a % 4294967296 = a % 4294967296 := by
  unfold signed32
  omega

-- Truncating before multiplying is exact in Z/(2^32). The final shift is exact.
theorem mont_exact (a : Int) :
    mont a * 4294967296 = a - montWord a * 8380417 ∧
    (mont a * 4294967296) % 8380417 = a % 8380417 := by
  have hword : montWord a % 4294967296 = (a * 58728449) % 4294967296 := by
    unfold montWord
    rw [signed32_mod, Int.mul_emod (signed32 a), signed32_mod, ← Int.mul_emod]
  have hq : (montWord a * 8380417) % 4294967296 = a % 4294967296 := by
    rw [Int.mul_emod (montWord a), hword, ← Int.mul_emod, Int.mul_assoc, Int.mul_emod a]
    have hinv : (58728449 * 8380417 : Int) % 4294967296 = 1 := by decide
    rw [hinv, Int.mul_one, Int.emod_emod]
  have hz : (a - montWord a * 8380417) % 4294967296 = 0 := by
    rw [Int.sub_emod, hq, Int.sub_self, Int.zero_emod]
  have he := Int.ediv_mul_cancel_of_emod_eq_zero hz
  change mont a * 4294967296 = _ at he
  exact ⟨he, by rw [he, Int.sub_emod, Int.mul_emod_left, Int.sub_zero, Int.emod_emod]⟩

-- The product before low-word truncation and the subtraction fit signed 61-bit fixnums.
theorem mont_fixnums (a : Int) (ha : -17996808470921216 < a ∧ a < 17996808470921216) :
    -1152921504606846976 ≤ signed32 a * 58728449 ∧ signed32 a * 58728449 < 1152921504606846976 ∧
    -1152921504606846976 ≤ a - montWord a * 8380417 ∧ a - montWord a * 8380417 < 1152921504606846976 := by
  have h₁ : -2147483648 ≤ signed32 a ∧ signed32 a < 2147483648 := by unfold signed32; omega
  have h₂ : -2147483648 ≤ montWord a ∧ montWord a < 2147483648 := by unfold montWord signed32; omega
  omega

def powerHigh (r : Int) : Int := (r + 4095) / 8192

def powerLow (r : Int) : Int := r - powerHigh r * 8192

-- Ties round down. In fact the integer model has the range for every integer r.
theorem power2round_exact (r : Int) :
    r = powerHigh r * 8192 + powerLow r ∧ -4096 < powerLow r ∧ powerLow r ≤ 4096 := by
  unfold powerLow powerHigh
  omega

-- Mathematical FIPS Decompose; m * 2*g = q-1 for (m,g)=(44,95232) or (16,261888).
def rawHigh (g r : Int) : Int := (r + g - 1) / (2*g)

def high (m g r : Int) : Int := if rawHigh g r = m then 0 else rawHigh g r

def low (m g r : Int) : Int := r - rawHigh g r * (2*g) - (if rawHigh g r = m then 1 else 0)

theorem decompose_exact (m g r : Int) (hp : (m = 44 ∧ g = 95232) ∨ (m = 16 ∧ g = 261888))
    (hr : 0 ≤ r ∧ r < 8380417) :
    (high m g r * (2*g) + low m g r) % 8380417 = r ∧
    (0 ≤ high m g r ∧ high m g r < m) ∧
    (if rawHigh g r = m then high m g r = 0 ∧ low m g r = r - 8380417 ∧ -g ≤ low m g r ∧ low m g r < 0
     else -g < low m g r ∧ low m g r ≤ g) := by
  by_cases hw : rawHigh g r = m <;>
    simp [high, low, hw] <;>
    rcases hp with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;> unfold rawHigh at * <;> omega

-- The arithmetic-shift reciprocal and one masked increment implement rawHigh.
def reciprocalHigh (g r : Int) : Int :=
  let x := r + g - 1
  let h := x * (if g = 95232 then 22550 else 8200) / 4294967296
  h + (if (h + 1) * (2*g) ≤ x then 1 else 0)

theorem reciprocal_exact (g r : Int) (hg : g = 95232 ∨ g = 261888)
    (hr : 0 ≤ r ∧ r < 8380417) : reciprocalHigh g r = rawHigh g r := by
  rcases hg with rfl | rfl <;>
    simp [reciprocalHigh, rawHigh] <;> split <;> omega

def makeHint (m g z r : Int) : Bool := high m g r != high m g ((r + z) % 8380417)

def useHint (m g r : Int) (hint : Bool) : Int :=
  if hint then (high m g r + (if low m g r > 0 then 1 else -1)) % m else high m g r

-- The correction is valid for the signing precondition, not for arbitrary z.
theorem use_make_hint (m g z r : Int)
    (hp : (m = 44 ∧ g = 95232) ∨ (m = 16 ∧ g = 261888))
    (hr : 0 ≤ r ∧ r < 8380417) (hz : -g < z ∧ z < g) :
    useHint m g r (makeHint m g z r) = high m g ((r + z) % 8380417) := by
  have hg : g ≤ 261888 := by omega
  have hw : (r + z) / 8380417 = -1 ∨ (r + z) / 8380417 = 0 ∨ (r + z) / 8380417 = 1 := by
    omega
  rcases hp with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;>
    unfold useHint makeHint high low rawHigh <;>
    simp only [bne_iff_ne] <;>
    split <;> split <;> split <;> (try split) <;>
    rcases hw with hw | hw | hw <;> omega

-- Public pure-mode context gate and fixed two-octet header.
def frame (ctx msg : List UInt8) : Option (List UInt8) :=
  if ctx.length ≤ 255 then some (0 :: UInt8.ofNat ctx.length :: (ctx ++ msg)) else none

theorem frame_exact (ctx msg : List UInt8) :
    (ctx.length ≤ 255 → frame ctx msg = some (0 :: UInt8.ofNat ctx.length :: (ctx ++ msg))) ∧
    (255 < ctx.length → frame ctx msg = none) := by
  constructor <;> intro h <;> simp [frame, h, Nat.not_le_of_gt]

-- Sign extension matches Alien's fxshr by 60 on the signed fixnum domain.
def fitsFixnum (x : Int) : Prop := -1152921504606846976 ≤ x ∧ x < 1152921504606846976

def signMaskWord (x : Int) : BitVec 61 := BitVec.ofInt 61 (x >>> 60)

theorem sign_mask_word (x : Int) (hx : fitsFixnum x) :
    signMaskWord x = if x < 0 then -1 else 0 := by
  unfold fitsFixnum at hx
  unfold signMaskWord
  rw [Int.shiftRight_eq_div_pow]
  change BitVec.ofInt 61 (x / 1152921504606846976) = _
  by_cases h : x < 0
  · have he : x / 1152921504606846976 = -1 := by omega
    rw [he, ite_eq_left h]
    rfl
  · have he : x / 1152921504606846976 = 0 := by omega
    rw [he, ite_eq_right h]
    rfl

-- For a nonempty scan, OR-ing every norm violation is equivalent to testing its maximum.
-- Use the same b - 1 - abs(x) and omega - weight offsets as the Alien code.
def rejectMaskWord (z r0 ct0 weight gamma1 gamma2 beta omegaCap : Int) : BitVec 61 :=
  (signMaskWord (gamma1 - beta - 1 - z) ||| signMaskWord (gamma2 - beta - 1 - r0)) |||
  (signMaskWord (gamma2 - 1 - ct0) ||| signMaskWord (omegaCap - weight))

theorem reject_mask (z r0 ct0 weight gamma1 gamma2 beta omegaCap : Int)
    (hz : fitsFixnum (gamma1 - beta - 1 - z)) (hr : fitsFixnum (gamma2 - beta - 1 - r0))
    (ht : fitsFixnum (gamma2 - 1 - ct0)) (hw : fitsFixnum (omegaCap - weight)) :
    rejectMaskWord z r0 ct0 weight gamma1 gamma2 beta omegaCap =
      if z ≥ gamma1 - beta ∨ r0 ≥ gamma2 - beta ∨ ct0 ≥ gamma2 ∨ weight > omegaCap then -1 else 0 := by
  unfold rejectMaskWord
  rw [sign_mask_word _ hz, sign_mask_word _ hr, sign_mask_word _ ht, sign_mask_word _ hw]
  have hz' : gamma1 - beta - 1 - z < 0 ↔ z ≥ gamma1 - beta := by omega
  have hr' : gamma2 - beta - 1 - r0 < 0 ↔ r0 ≥ gamma2 - beta := by omega
  have ht' : gamma2 - 1 - ct0 < 0 ↔ ct0 ≥ gamma2 := by omega
  have hw' : omegaCap - weight < 0 ↔ weight > omegaCap := by omega
  simp only [hz', hr', ht', hw']
  by_cases a : z ≥ gamma1 - beta <;> by_cases b : r0 ≥ gamma2 - beta <;>
    by_cases c : ct0 ≥ gamma2 <;> by_cases d : weight > omegaCap <;>
    simp [a, b, c, d] <;> decide

-- Restart the ordering check at each row; repeated indices across rows are legal.
def strictRow : List UInt8 → Bool
  | [] | [_] => true
  | x :: y :: tail => decide (x < y) && strictRow (y :: tail)

def Ascending : List UInt8 → Prop
  | [] | [_] => True
  | x :: y :: tail => x < y ∧ Ascending (y :: tail)

theorem strict_row_exact (indices : List UInt8) : strictRow indices = true ↔ Ascending indices := by
  match indices with
  | [] | [_] => simp [strictRow, Ascending]
  | x :: y :: tail => simp [strictRow, Ascending, strict_row_exact (y :: tail)]

def scanHints (indices : List UInt8) (omegaCap used : Nat) : List UInt8 → Bool
  | [] => (indices.drop used).all (· == 0)
  | ep :: rest =>
    let last := ep.toNat
    decide (used ≤ last) && decide (last ≤ omegaCap) &&
      strictRow ((indices.drop used).take (last - used)) && scanHints indices omegaCap last rest

def CanonicalHints (indices : List UInt8) (omegaCap used : Nat) : List UInt8 → Prop
  | [] => ∀ b ∈ indices.drop used, b = 0
  | ep :: rest =>
    used ≤ ep.toNat ∧ ep.toNat ≤ omegaCap ∧
      Ascending ((indices.drop used).take (ep.toNat - used)) ∧
      CanonicalHints indices omegaCap ep.toNat rest

theorem scan_hints_exact (indices : List UInt8) (omegaCap used : Nat) (ends : List UInt8) :
    scanHints indices omegaCap used ends = true ↔ CanonicalHints indices omegaCap used ends := by
  induction ends generalizing used with
  | nil => simp [scanHints, CanonicalHints]
  | cons ep rest ih =>
    simp only [scanHints, CanonicalHints, Bool.and_eq_true, decide_eq_true_eq, strict_row_exact, ih]
    exact ⟨fun ⟨⟨⟨a, b⟩, c⟩, d⟩ => ⟨a, b, c, d⟩, fun ⟨a, b, c, d⟩ => ⟨⟨⟨a, b⟩, c⟩, d⟩⟩

-- The final cumulative endpoint counts all used slots.
def encodedWeight (used : Nat) : List UInt8 → Nat
  | [] => used
  | ep :: rest => encodedWeight ep.toNat rest

theorem canonical_weight (indices : List UInt8) (omegaCap used : Nat) (ends : List UInt8)
    (hu : used ≤ omegaCap) (h : CanonicalHints indices omegaCap used ends) :
    encodedWeight used ends ≤ omegaCap := by
  induction ends generalizing used with
  | nil => exact hu
  | cons ep rest ih => exact ih ep.toNat h.2.1 h.2.2.2

-- Model the decision after recomputing the challenge hash, without timing claims.
def verifyFields (z : List Int) (zBound : Int) (indices ends ct computed : List UInt8)
    (omegaCap : Nat) : Bool :=
  z.all (fun x => decide (-zBound < x ∧ x < zBound)) &&
    scanHints indices omegaCap 0 ends && (ct == computed)

theorem verify_fields_exact (z : List Int) (zBound : Int) (indices ends ct computed : List UInt8)
    (omegaCap : Nat) : verifyFields z zBound indices ends ct computed omegaCap = true ↔
      (∀ x ∈ z, -zBound < x ∧ x < zBound) ∧ CanonicalHints indices omegaCap 0 ends ∧
      encodedWeight 0 ends ≤ omegaCap ∧ ct = computed := by
  simp only [verifyFields, Bool.and_eq_true, List.all_eq_true, decide_eq_true_eq, scan_hints_exact, beq_iff_eq]
  exact ⟨fun ⟨⟨hz, hh⟩, hc⟩ => ⟨hz, hh, canonical_weight _ _ _ _ (Nat.zero_le _) hh, hc⟩,
         fun ⟨hz, hh, _, hc⟩ => ⟨⟨hz, hh⟩, hc⟩⟩

#print axioms small_nonfactor
#print axioms q_prime
#print axioms zeta_256
#print axioms signed32_mod
#print axioms mont_exact
#print axioms mont_fixnums
#print axioms power2round_exact
#print axioms decompose_exact
#print axioms reciprocal_exact
#print axioms use_make_hint
#print axioms frame_exact
#print axioms sign_mask_word
#print axioms reject_mask
#print axioms strict_row_exact
#print axioms scan_hints_exact
#print axioms canonical_weight
#print axioms verify_fields_exact

end MlDsa
