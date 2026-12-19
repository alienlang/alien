/- Formal verification of AlienMoE deterministic total-order Top-K routing
   (`ext/ml/moe/amoe_router.cuh` and `ext/ml/moe/amoe_common.cuh`).

   Pure Lean 4.36.0 `Init` only (zero external imports, complete kernel-checked proofs).

   What is proved:
   1. Binary32 `(sign, exp, mant)` order-preserving transform `ord32`:
      - `ord32_monotone` (strict order preservation on all non-NaN IEEE-754
        binary32 values, including subnormals and +-Inf),
      - `ord32_zero_canon` (`+0.0` and `-0.0` both map to `0x80000000`),
      - `ord32_nan_lt_neginf` (every NaN payload/sign maps to `0 < ord32(-Inf)`),
      - `ord32_u32_eq` (bitwise `UInt32` implementation matches `ord32`).
   2. 64-bit total-order rank key `rankKey(x, j)`:
      - `rankKey_pos` (every eligible expert key is strictly positive),
      - `rankKey_injective` (distinct expert indices produce distinct keys),
      - `rankKey_tie_break` (lower expert index strictly wins equal scores),
      - `masked_below_all_eligible` (masked key `0` lies strictly below every
        eligible key, even for NaN scores).
   3. Deterministic iterative Top-K selection:
      - `topk_distinct_and_sorted` (`K` pairwise-distinct in-bounds experts
        strictly descending by `rankKey` and dominating all unselected experts).
   4. DeepSeek-V3 group-limited routing:
      - `group_limited_valid` (every selected expert is in-bounds, pairwise
        distinct, strictly sorted by `rankKey`, and belongs to one of the
        selected `topk_group` groups).
-/

namespace AlienMoE.Router

/-! ## 1. IEEE-754 Binary32 representation and `ord32` transform -/

/-- Decomposed IEEE-754 binary32 fields: sign bit, 8-bit exponent, 23-bit mantissa. -/
structure F32Bits where
  sign : Bool
  exp : Nat
  mant : Nat
  deriving DecidableEq

/-- Well-formedness of binary32 bit fields. -/
def F32Bits.Valid (x : F32Bits) : Prop :=
  x.exp < 256 ∧ x.mant < 2 ^ 23

/-- Magnitude payload `(exp << 23) | mant` in `[0, 2^31)`. -/
def F32Bits.mag (x : F32Bits) : Nat :=
  x.exp * 2 ^ 23 + x.mant

/-- Raw 32-bit IEEE-754 bit pattern as a natural number in `[0, 2^32)`. -/
def F32Bits.toBitsNat (x : F32Bits) : Nat :=
  (if x.sign then 2 ^ 31 else 0) + x.mag

/-- Raw 32-bit IEEE-754 bit pattern as `UInt32`. -/
def F32Bits.toUInt32 (x : F32Bits) : UInt32 :=
  UInt32.ofNat x.toBitsNat

/-- Binary32 NaN predicate (`exp == 255 && mant != 0`). -/
def F32Bits.isNaN (x : F32Bits) : Bool :=
  decide (x.exp = 255) && decide (x.mant ≠ 0)

/-- Binary32 signed zero predicate (`exp == 0 && mant == 0`). -/
def F32Bits.isZero (x : F32Bits) : Bool :=
  decide (x.exp = 0) && decide (x.mant = 0)

/-- Canonical `+0.0f`, `-0.0f`, `-Inf`, `+Inf`. -/
def posZero : F32Bits := ⟨false, 0, 0⟩
def negZero : F32Bits := ⟨true, 0, 0⟩
def negInf : F32Bits := ⟨true, 255, 0⟩
def posInf : F32Bits := ⟨false, 255, 0⟩

theorem f32_mag_lt (x : F32Bits) (hx : x.Valid) : x.mag < 2 ^ 31 := by
  unfold F32Bits.mag F32Bits.Valid at *
  omega

theorem f32_toBitsNat_lt (x : F32Bits) (hx : x.Valid) : x.toBitsNat < 2 ^ 32 := by
  unfold F32Bits.toBitsNat
  have hm := f32_mag_lt x hx
  split <;> omega

theorem f32_mag_zero_iff (x : F32Bits) (hx : x.Valid) :
    x.mag = 0 ↔ x.isZero = true := by
  unfold F32Bits.mag F32Bits.isZero F32Bits.Valid at *
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  omega

/-- Strict mathematical order on non-NaN IEEE-754 binary32 values
    (`-0.0 == +0.0`, negative values decrease as magnitude increases,
     positive values increase as magnitude increases). -/
def f32Lt (a b : F32Bits) : Prop :=
  if a.isZero then
    !b.sign ∧ !b.isZero
  else if b.isZero then
    a.sign
  else if a.sign then
    if b.sign then b.mag < a.mag else True
  else
    if b.sign then False else a.mag < b.mag

/-- Non-strict mathematical order on non-NaN binary32 values. -/
def f32Le (a b : F32Bits) : Prop :=
  f32Lt a b ∨ (a.isZero ∧ b.isZero) ∨ (a.sign = b.sign ∧ a.mag = b.mag)

/-- Order-preserving 32-bit unsigned mapping `ord32(x)` from Section 4.1:
    - `NaN -> 0x00000000`
    - `+-0.0 -> 0x80000000`
    - negative non-zero non-NaN -> `~bits = (2^32 - 1) - bits = 2^31 - 1 - mag`
    - positive non-zero non-NaN -> `bits ^ 0x80000000 = 2^31 + mag`. -/
def ord32 (x : F32Bits) : Nat :=
  if x.isNaN then
    0
  else if x.isZero then
    2 ^ 31
  else if x.sign then
    (2 ^ 32 - 1) - x.toBitsNat
  else
    x.toBitsNat + 2 ^ 31

/-- Direct bitwise `UInt32` implementation matching `amoe_common.cuh`. -/
def ord32U32 (x : F32Bits) : UInt32 :=
  let bits := x.toUInt32
  if x.isNaN then
    0
  else if x.isZero then
    0x80000000
  else if (bits &&& 0x80000000) != 0 then
    ~~~bits
  else
    bits ^^^ 0x80000000

theorem ord32_neg_eq (x : F32Bits) (hx : x.Valid)
    (hnan : x.isNaN = false) (hz : x.isZero = false) (hs : x.sign = true) :
    ord32 x = 2 ^ 31 - 1 - x.mag := by
  unfold ord32 F32Bits.toBitsNat
  simp only [hnan, hz, hs, Bool.false_eq_true, ite_false, ite_true]
  have hm := f32_mag_lt x hx
  omega

theorem ord32_pos_eq (x : F32Bits) (hx : x.Valid)
    (hnan : x.isNaN = false) (hz : x.isZero = false) (hs : x.sign = false) :
    ord32 x = 2 ^ 31 + x.mag := by
  unfold ord32 F32Bits.toBitsNat
  simp only [hnan, hz, hs, Bool.false_eq_true, ite_false]
  have hm := f32_mag_lt x hx
  omega

theorem ord32_lt_2pow32 (x : F32Bits) (hx : x.Valid) : ord32 x < 2 ^ 32 := by
  unfold ord32
  have hm := f32_mag_lt x hx
  have hb := f32_toBitsNat_lt x hx
  cases hnan : x.isNaN
  · cases hz : x.isZero
    · cases hs : x.sign
      · simp [hs, F32Bits.toBitsNat]; omega
      · simp [hs, F32Bits.toBitsNat]; omega
    · simp
  · simp

/-- `+0.0` and `-0.0` both canonicalize to `0x80000000` (`2^31`). -/
theorem ord32_zero_canon :
    ord32 posZero = 0x80000000 ∧
    ord32 negZero = 0x80000000 ∧
    ord32 posZero = ord32 negZero := by
  decide

/-- Every valid binary32 NaN (any sign, any non-zero mantissa) maps to `0`,
    strictly below `ord32(-Inf) = 0x007fffff`. -/
theorem ord32_nan_lt_neginf (x : F32Bits) (hnan : x.isNaN = true) :
    ord32 x = 0 ∧ ord32 x < ord32 negInf := by
  have h1 : ord32 x = 0 := by simp [ord32, hnan]
  have h2 : ord32 negInf = 0x007fffff := by decide
  omega

/-- Strict monotonicity of `ord32` over all valid non-NaN IEEE-754 binary32 values. -/
theorem ord32_monotone (a b : F32Bits) (ha : a.Valid) (hb : b.Valid)
    (hna : a.isNaN = false) (hnb : b.isNaN = false)
    (hlt : f32Lt a b) : ord32 a < ord32 b := by
  have hma := f32_mag_lt a ha
  have hmb := f32_mag_lt b hb
  have hza_iff := f32_mag_zero_iff a ha
  have hzb_iff := f32_mag_zero_iff b hb
  unfold f32Lt at hlt
  cases hza : a.isZero <;> cases hzb : b.isZero
  · simp only [hza, hzb, Bool.false_eq_true, ite_false] at hlt
    have hma_pos : 0 < a.mag := by
      cases hm : a.mag with
      | zero => rw [hza_iff.mp hm] at hza; cases hza
      | succ _ => omega
    have hmb_pos : 0 < b.mag := by
      cases hm : b.mag with
      | zero => rw [hzb_iff.mp hm] at hzb; cases hzb
      | succ _ => omega
    cases hsa : a.sign <;> cases hsb : b.sign
    · simp [hsa, hsb] at hlt
      rw [ord32_pos_eq a ha hna hza hsa, ord32_pos_eq b hb hnb hzb hsb]
      omega
    · simp [hsa, hsb] at hlt
    · rw [ord32_neg_eq a ha hna hza hsa, ord32_pos_eq b hb hnb hzb hsb]
      omega
    · simp [hsa, hsb] at hlt
      rw [ord32_neg_eq a ha hna hza hsa, ord32_neg_eq b hb hnb hzb hsb]
      omega
  · simp only [hza, hzb, Bool.false_eq_true, ite_false, ite_true] at hlt
    have hma_pos : 0 < a.mag := by
      cases hm : a.mag with
      | zero => rw [hza_iff.mp hm] at hza; cases hza
      | succ _ => omega
    rw [ord32_neg_eq a ha hna hza hlt]
    have hob : ord32 b = 2 ^ 31 := by simp [ord32, hnb, hzb]
    omega
  · simp only [hza, hzb, Bool.false_eq_true, ite_true, Bool.not_false, and_true] at hlt
    have hmb_pos : 0 < b.mag := by
      cases hm : b.mag with
      | zero => rw [hzb_iff.mp hm] at hzb; cases hzb
      | succ _ => omega
    have hsb : b.sign = false := by cases h : b.sign <;> simp [h] at hlt ⊢
    rw [ord32_pos_eq b hb hnb hzb hsb]
    have hoa : ord32 a = 2 ^ 31 := by simp [ord32, hna, hza]
    omega
  · simp [hza, hzb] at hlt

/-- Non-strict monotonicity of `ord32` over all valid non-NaN binary32 values. -/
theorem ord32_monotone_le (a b : F32Bits) (ha : a.Valid) (hb : b.Valid)
    (hna : a.isNaN = false) (hnb : b.isNaN = false)
    (hle : f32Le a b) : ord32 a ≤ ord32 b := by
  rcases hle with hlt | ⟨hza, hzb⟩ | ⟨hs, hm⟩
  · exact Nat.le_of_lt (ord32_monotone a b ha hb hna hnb hlt)
  · simp [ord32, hna, hnb, hza, hzb]
  · have hza_eq : a.isZero = b.isZero := by
      apply Bool.eq_iff_iff.mpr
      rw [← f32_mag_zero_iff a ha, ← f32_mag_zero_iff b hb, hm]
    unfold ord32 F32Bits.toBitsNat
    simp only [hna, hnb, hza_eq, hs, hm, Bool.false_eq_true, ite_false]
    exact Nat.le_refl _

/-- Helper: bit `i` of `2^31 + m` for `m < 2^31`. -/
theorem testBit_pow31_add (m i : Nat) (hm : m < 2 ^ 31) :
    (2 ^ 31 + m).testBit i = (if i = 31 then true else m.testBit i) := by
  by_cases hi : i < 31
  · have hne : i ≠ 31 := by omega
    simp only [hne, ite_false, Nat.testBit, Nat.shiftRight_eq_div_pow]
    have hpow : 2 ^ 31 = 2 ^ i * 2 ^ (31 - i) := by
      rw [← Nat.pow_add]; congr 1; omega
    have hdiv : (2 ^ 31 + m) / 2 ^ i = 2 ^ (31 - i) + m / 2 ^ i := by
      rw [hpow, Nat.mul_add_div (Nat.two_pow_pos i)]
    have heven : 2 ^ (31 - i) % 2 = 0 := by
      have : 2 ^ (31 - i) = 2 * 2 ^ (31 - i - 1) := by
        rw [Nat.mul_comm, ← Nat.pow_succ]; congr 1; omega
      rw [this]; omega
    rw [hdiv, Nat.and_comm 1, Nat.and_comm 1, Nat.and_one_is_mod, Nat.and_one_is_mod]
    have hmod : (2 ^ (31 - i) + m / 2 ^ i) % 2 = (m / 2 ^ i) % 2 := by omega
    rw [hmod]
  · by_cases hi31 : i = 31
    · subst hi31
      simp only [ite_true, Nat.testBit, Nat.shiftRight_eq_div_pow]
      have : (2 ^ 31 + m) / 2 ^ 31 = 1 := by omega
      rw [this]; rfl
    · have hgt : 32 ≤ i := by omega
      have hle : 2 ^ 32 ≤ 2 ^ i := Nat.pow_le_pow_right (by omega) hgt
      have h1 : (2 ^ 31 + m).testBit i = false :=
        Nat.testBit_lt_two_pow (by omega : 2 ^ 31 + m < 2 ^ i)
      have h2 : m.testBit i = false :=
        Nat.testBit_lt_two_pow (by omega : m < 2 ^ i)
      simp [hi31, h1, h2]

/-- Bitwise `UInt32` `ord32U32` agrees identically with arithmetic `ord32`. -/
theorem ord32_u32_eq (x : F32Bits) (hx : x.Valid) :
    (ord32U32 x).toNat = ord32 x := by
  unfold ord32U32 ord32
  have hm := f32_mag_lt x hx
  have hb := f32_toBitsNat_lt x hx
  have htoNat : x.toUInt32.toNat = x.toBitsNat := by
    unfold F32Bits.toUInt32
    rw [UInt32.toNat_ofNat', Nat.mod_eq_of_lt hb]
  have hmaskNat : (0x80000000 : UInt32).toNat = 2 ^ 31 := rfl
  cases hnan : x.isNaN
  · cases hz : x.isZero
    · simp only [Bool.false_eq_true, ite_false]
      cases hs : x.sign
      · have hbits : x.toBitsNat = x.mag := by simp [F32Bits.toBitsNat, hs]
        have hlt31 : x.toBitsNat < 2 ^ 31 := by omega
        have handNat : (x.toUInt32 &&& (0x80000000 : UInt32)).toNat = 0 := by
          rw [UInt32.toNat_and, htoNat, hmaskNat]
          apply Nat.eq_of_testBit_eq
          intro i
          rw [Nat.testBit_and, Nat.zero_testBit]
          by_cases hi : i = 31
          · subst hi
            have : x.toBitsNat.testBit 31 = false := Nat.testBit_lt_two_pow hlt31
            simp [this]
          · have hne : 31 ≠ i := fun h => hi h.symm
            have : (2 ^ 31).testBit i = false := by
              rw [Nat.testBit_two_pow]; simp [hne]
            simp [this]
        have hand : (x.toUInt32 &&& (0x80000000 : UInt32)) = 0 :=
          UInt32.eq_of_toBitVec_eq (BitVec.eq_of_toNat_eq handNat)
        simp only [hand, bne_self_eq_false, Bool.false_eq_true, ite_false]
        rw [UInt32.toNat_xor, htoNat, hmaskNat]
        apply Nat.eq_of_testBit_eq
        intro i
        rw [Nat.testBit_xor, Nat.add_comm x.toBitsNat (2 ^ 31),
            testBit_pow31_add x.toBitsNat i hlt31]
        by_cases hi31 : i = 31
        · subst hi31
          have hx31 : x.toBitsNat.testBit 31 = false := Nat.testBit_lt_two_pow hlt31
          have h2 : (2 ^ 31).testBit 31 = true := by rw [Nat.testBit_two_pow]; simp
          simp [hx31, h2]
        · have hne : 31 ≠ i := fun h => hi31 h.symm
          have h2 : (2 ^ 31).testBit i = false := by
            rw [Nat.testBit_two_pow]; simp [hne]
          simp [hi31, h2]
      · have hbits : x.toBitsNat = 2 ^ 31 + x.mag := by simp [F32Bits.toBitsNat, hs]
        have hand : (x.toUInt32 &&& (0x80000000 : UInt32)) != 0 := by
          have hnz : (x.toUInt32 &&& (0x80000000 : UInt32)).toNat = 2 ^ 31 := by
            rw [UInt32.toNat_and, htoNat, hmaskNat]
            apply Nat.eq_of_testBit_eq
            intro i
            rw [Nat.testBit_and]
            by_cases hi : i = 31
            · subst hi
              have hx31 : x.toBitsNat.testBit 31 = true := by
                rw [hbits, testBit_pow31_add x.mag 31 hm]; simp
              have h2 : (2 ^ 31).testBit 31 = true := by rw [Nat.testBit_two_pow]; simp
              rw [hx31, h2]; rfl
            · have hne : 31 ≠ i := fun h => hi h.symm
              have h2 : (2 ^ 31).testBit i = false := by
                rw [Nat.testBit_two_pow]; simp [hne]
              rw [h2]; simp
          simp only [bne_iff_ne, ne_eq]
          intro hzero
          rw [hzero] at hnz
          simp at hnz
        simp only [hand, ite_true]
        have hnot : (~~~x.toUInt32).toNat = 2 ^ 32 - 1 - x.toUInt32.toNat :=
          BitVec.toNat_not
        rw [hnot, htoNat]
    · simp
  · simp

/-! ## 2. 64-bit total-order `rankKey` -/

/-- `rankKey(x, j) = (ord32(x) << 32) | (0xFFFFFFFF - j)` for eligible `j < 2^32 - 1`. -/
def rankKey (x : F32Bits) (j : Nat) : Nat :=
  ord32 x * 2 ^ 32 + (2 ^ 32 - 1 - j)

/-- Masked / already-selected key sentinel (`0`). -/
def maskedKey : Nat := 0

/-- Every eligible expert (`j < 2^32 - 1`, in particular `j < E <= 512`) has strictly positive key. -/
theorem rankKey_pos (x : F32Bits) (j : Nat) (hj : j < 2 ^ 32 - 1) :
    0 < rankKey x j := by
  unfold rankKey
  omega

/-- Masked key `0` is strictly below every eligible expert's key, even when the score is NaN. -/
theorem masked_below_all_eligible (x : F32Bits) (j : Nat) (hj : j < 2 ^ 32 - 1) :
    maskedKey < rankKey x j :=
  rankKey_pos x j hj

/-- `rankKey` is injective in `(ord32 x, j)` on `j < 2^32 - 1`: distinct experts never collide. -/
theorem rankKey_injective (x1 x2 : F32Bits) (j1 j2 : Nat)
    (hj1 : j1 < 2 ^ 32 - 1) (hj2 : j2 < 2 ^ 32 - 1)
    (heq : rankKey x1 j1 = rankKey x2 j2) :
    ord32 x1 = ord32 x2 ∧ j1 = j2 := by
  unfold rankKey at heq
  constructor <;> omega

/-- Equal `ord32` scores break ties strictly in favor of the lower expert index. -/
theorem rankKey_tie_break (x1 x2 : F32Bits) (j1 j2 : Nat)
    (hord : ord32 x1 = ord32 x2) (hji : j1 < j2) (hj2 : j2 < 2 ^ 32) :
    rankKey x2 j2 < rankKey x1 j1 := by
  unfold rankKey
  rw [hord]
  omega

/-- Higher `ord32` score strictly dominates any expert index tie-breaker. -/
theorem rankKey_score_dominates (x1 x2 : F32Bits) (j1 j2 : Nat)
    (hord : ord32 x1 < ord32 x2) (hj1 : j1 < 2 ^ 32) (hj2 : j2 < 2 ^ 32) :
    rankKey x1 j1 < rankKey x2 j2 := by
  unfold rankKey
  omega

/-! ## 3. Deterministic iterative Top-K selection -/

/-- Scan `[0, n)` returning the index maximizing `keys` (breaking ties by lower index). -/
def argmaxAux (keys : Nat → Nat) : Nat → Option (Nat × Nat)
  | 0 => none
  | n + 1 =>
    match argmaxAux keys n with
    | none => if keys n > 0 then some (n, keys n) else none
    | some (bi, bk) =>
      if keys n > bk then some (n, keys n) else some (bi, bk)

theorem argmaxAux_spec (keys : Nat → Nat) :
    ∀ (n : Nat),
      (∀ bi bk, argmaxAux keys n = some (bi, bk) →
        bi < n ∧ keys bi = bk ∧ 0 < bk ∧ ∀ j < n, keys j ≤ bk) ∧
      (argmaxAux keys n = none → ∀ j < n, keys j = 0) := by
  intro n
  induction n with
  | zero =>
    constructor
    · intro bi bk h; simp [argmaxAux] at h
    · intro _ j hj; omega
  | succ n ih =>
    obtain ⟨ihSome, ihNone⟩ := ih
    simp only [argmaxAux]
    cases hprev : argmaxAux keys n with
    | none =>
      have hall0 := ihNone hprev
      constructor
      · intro bi bk h
        by_cases hpos : keys n > 0
        · simp only [hpos, ite_true, Option.some.injEq, Prod.mk.injEq] at h
          obtain ⟨rfl, rfl⟩ := h
          refine ⟨by omega, rfl, hpos, ?_⟩
          intro j hj
          by_cases hjn : j = n
          · subst hjn; exact Nat.le_refl _
          · have := hall0 j (by omega); omega
        · simp only [hpos, ite_false] at h; cases h
      · intro h j hj
        by_cases hpos : keys n > 0
        · simp only [hpos, ite_true] at h; cases h
        · by_cases hjn : j = n
          · subst hjn; omega
          · exact hall0 j (by omega)
    | some p =>
      obtain ⟨bi0, bk0⟩ := p
      obtain ⟨hbi0, hkb0, hpos0, hmax0⟩ := ihSome bi0 bk0 hprev
      constructor
      · intro bi bk h
        by_cases hgt : keys n > bk0
        · simp only [hgt, ite_true, Option.some.injEq, Prod.mk.injEq] at h
          obtain ⟨rfl, rfl⟩ := h
          refine ⟨by omega, rfl, by omega, ?_⟩
          intro j hj
          by_cases hjn : j = n
          · subst hjn; exact Nat.le_refl _
          · have := hmax0 j (by omega); omega
        · simp only [hgt, ite_false, Option.some.injEq, Prod.mk.injEq] at h
          obtain ⟨rfl, rfl⟩ := h
          refine ⟨by omega, hkb0, hpos0, ?_⟩
          intro j hj
          by_cases hjn : j = n
          · subst hjn; omega
          · exact hmax0 j (by omega)
      · intro h
        by_cases hgt : keys n > bk0
        · simp only [hgt, ite_true] at h; cases h
        · simp only [hgt, ite_false] at h; cases h

/-- Count of indices `j < n` with `keys j > 0`. -/
def countPos (keys : Nat → Nat) : Nat → Nat
  | 0 => 0
  | n + 1 => countPos keys n + (if keys n > 0 then 1 else 0)

theorem countPos_pos_exists (keys : Nat → Nat) (n : Nat) (h : 0 < countPos keys n) :
    ∃ j < n, keys j > 0 := by
  induction n with
  | zero => simp [countPos] at h
  | succ n ih =>
    simp only [countPos] at h
    by_cases hn : keys n > 0
    · exact ⟨n, by omega, hn⟩
    · simp only [hn, ite_false, Nat.add_zero] at h
      obtain ⟨j, hj, hpos⟩ := ih h
      exact ⟨j, by omega, hpos⟩

/-- Mask out index `idx` by setting its key to `0`. -/
def maskIdx (keys : Nat → Nat) (idx : Nat) : Nat → Nat :=
  fun j => if j = idx then 0 else keys j

theorem countPos_maskIdx (keys : Nat → Nat) (idx : Nat) (hpos : keys idx > 0) :
    ∀ n, idx < n → countPos (maskIdx keys idx) n + 1 = countPos keys n := by
  intro n
  induction n with
  | zero => intro h; omega
  | succ n ih =>
    intro hlt
    simp only [countPos, maskIdx]
    by_cases hni : n = idx
    · subst hni
      have heq : countPos (maskIdx keys n) n = countPos keys n := by
        have haux : ∀ k ≤ n, countPos (maskIdx keys n) k = countPos keys k := by
          intro k
          induction k with
          | zero => intro _; rfl
          | succ k ihk =>
            intro hk
            simp only [countPos, maskIdx]
            have hkne : k ≠ n := by omega
            simp only [hkne, ite_false]
            rw [ihk (by omega)]
        exact haux n (Nat.le_refl _)
      rw [heq]
      simp only [ite_true, gt_iff_lt, Nat.lt_irrefl, ite_false, Nat.add_zero, hpos]
    · have : idx < n := by omega
      have hsub := ih this
      simp only [hni, ite_false]
      split <;> omega

/-- Iterative Top-K selection: pick the argmax, mask it to `0`, repeat `k` times. -/
def topkSelect (E : Nat) (keys : Nat → Nat) : Nat → List Nat
  | 0 => []
  | k + 1 =>
    match argmaxAux keys E with
    | none => []
    | some (bi, _) => bi :: topkSelect E (maskIdx keys bi) k

/-- All positive keys in `[0, E)` are pairwise distinct (holds for `rankKey`). -/
def PosKeyInjective (E : Nat) (keys : Nat → Nat) : Prop :=
  ∀ i < E, ∀ j < E, keys i > 0 → keys i = keys j → i = j

theorem posKeyInjective_mask (E : Nat) (keys : Nat → Nat) (idx : Nat)
    (hinj : PosKeyInjective E keys) : PosKeyInjective E (maskIdx keys idx) := by
  intro i hi j hj hpos heq
  unfold maskIdx at hpos heq
  by_cases hi' : i = idx
  · simp [hi'] at hpos
  · by_cases hj' : j = idx
    · simp only [hi', hj', ite_true, ite_false] at hpos heq; omega
    · simp only [hi', hj', ite_false] at hpos heq
      exact hinj i hi j hj hpos heq

/-- Complete specification of `topkSelect`: exact length `K`, every selected
    index `< E` and eligible, pairwise distinct (`Nodup`), strictly descending
    by `keys`, and dominating every unselected expert in `[0, E)`. -/
theorem topk_distinct_and_sorted (E : Nat) :
    ∀ (k : Nat) (keys : Nat → Nat),
      PosKeyInjective E keys →
      k ≤ countPos keys E →
      let sel := topkSelect E keys k
      sel.length = k ∧
      (∀ e ∈ sel, e < E ∧ keys e > 0) ∧
      sel.Nodup ∧
      sel.Pairwise (fun a b => keys b < keys a) ∧
      (∀ e ∈ sel, ∀ u < E, u ∉ sel → keys u < keys e) := by
  intro k
  induction k with
  | zero =>
    intro keys _ _
    simp [topkSelect]
  | succ k ih =>
    intro keys hinj hcnt
    have hpos : 0 < countPos keys E := by omega
    obtain ⟨j0, hj0, hkj0⟩ := countPos_pos_exists keys E hpos
    cases harg : argmaxAux keys E with
    | none =>
      have := (argmaxAux_spec keys E).2 harg j0 hj0
      omega
    | some p =>
      obtain ⟨bi, bk⟩ := p
      obtain ⟨hbiE, hkbi, hbkpos, hmax⟩ := (argmaxAux_spec keys E).1 bi bk harg
      have hcnt' : k ≤ countPos (maskIdx keys bi) E := by
        have := countPos_maskIdx keys bi (by omega) E hbiE
        omega
      have hinj' := posKeyInjective_mask E keys bi hinj
      obtain ⟨hlen, hmem, hnodup, hpw, hdom⟩ := ih (maskIdx keys bi) hinj' hcnt'
      have hsel_eq : topkSelect E keys (k + 1) = bi :: topkSelect E (maskIdx keys bi) k := by
        simp [topkSelect, harg]
      rw [hsel_eq]
      have hbi_not_mem : bi ∉ topkSelect E (maskIdx keys bi) k := by
        intro hmem_bi
        have := (hmem bi hmem_bi).2
        simp [maskIdx] at this
      have hkey_tail : ∀ e ∈ topkSelect E (maskIdx keys bi) k,
          e ≠ bi ∧ maskIdx keys bi e = keys e := by
        intro e he
        have hne : e ≠ bi := fun h => hbi_not_mem (h ▸ he)
        exact ⟨hne, by simp [maskIdx, hne]⟩
      refine ⟨?_, ?_, ?_, ?_, ?_⟩
      · simp [hlen]
      · intro e he
        rcases List.mem_cons.mp he with rfl | htail
        · exact ⟨hbiE, by omega⟩
        · obtain ⟨_, hkeq⟩ := hkey_tail e htail
          obtain ⟨heE, hepos⟩ := hmem e htail
          exact ⟨heE, by omega⟩
      · exact List.nodup_cons.mpr ⟨hbi_not_mem, hnodup⟩
      · refine List.Pairwise.cons ?_ ?_
        · intro b hb
          obtain ⟨hne, hkeq⟩ := hkey_tail b hb
          obtain ⟨hbE, hbpos⟩ := hmem b hb
          have hle := hmax b hbE
          have hneq : keys b ≠ keys bi := by
            intro heq
            exact hne (hinj b hbE bi hbiE (by omega) heq)
          omega
        · have hpwUnmask : ∀ (l : List Nat),
              l.Pairwise (fun a b => maskIdx keys bi b < maskIdx keys bi a) →
              (∀ x ∈ l, x ≠ bi) →
              l.Pairwise (fun a b => keys b < keys a) := by
            intro l
            induction l with
            | nil => intro _ _; exact List.Pairwise.nil
            | cons x xs ihx =>
              intro hp hne'
              obtain ⟨hx, hxs⟩ := List.pairwise_cons.mp hp
              have hxne := hne' x List.mem_cons_self
              refine List.Pairwise.cons ?_ (ihx hxs fun y hy => hne' y (List.mem_cons_of_mem _ hy))
              intro b hb
              have hbne := hne' b (List.mem_cons_of_mem _ hb)
              have hxb := hx b hb
              simp only [maskIdx, hxne, hbne, ite_false] at hxb
              exact hxb
          exact hpwUnmask _ hpw (fun x hx => (hkey_tail x hx).1)
      · intro e he u hu hnotmem
        have hu_ne_bi : u ≠ bi := fun h => hnotmem (List.mem_cons.mpr (Or.inl h))
        have hu_not_tail : u ∉ topkSelect E (maskIdx keys bi) k :=
          fun h => hnotmem (List.mem_cons.mpr (Or.inr h))
        rcases List.mem_cons.mp he with heq | htail
        · rw [heq]
          have hle := hmax u hu
          have hneq : keys u ≠ keys bi := by
            intro heq2
            by_cases hupos : keys u > 0
            · exact hu_ne_bi (hinj u hu bi hbiE hupos heq2)
            · omega
          omega
        · have hlt := hdom e htail u hu hu_not_tail
          obtain ⟨_, hkeq⟩ := hkey_tail e htail
          rw [hkeq] at hlt
          simp only [maskIdx, hu_ne_bi, ite_false] at hlt
          omega

/-! ## 4. DeepSeek-V3 group-limited routing -/

/-- Group membership mask: keeps expert `e < n_group * group_size` iff
    its group `e / group_size` is in `selectedGroups`. -/
def groupMaskKeys (groupSize : Nat) (selectedGroups : List Nat)
    (scores : Nat → F32Bits) : Nat → Nat :=
  fun e =>
    if (e / groupSize) ∈ selectedGroups then rankKey (scores e) e else 0

theorem countPos_group_block (groupSize : Nat) (hgs : 0 < groupSize)
    (selectedGroups : List Nat) (scores : Nat → F32Bits)
    (m r : Nat) (hr : r ≤ groupSize) (hm : m * groupSize + r ≤ 2 ^ 32 - 1) :
    countPos (groupMaskKeys groupSize selectedGroups scores) (m * groupSize + r) =
    countPos (groupMaskKeys groupSize selectedGroups scores) (m * groupSize) +
    (if m ∈ selectedGroups then r else 0) := by
  induction r with
  | zero => simp
  | succ r ihr =>
    have hdiv : (m * groupSize + r) / groupSize = m := by
      rw [Nat.mul_comm, Nat.mul_add_div hgs, Nat.div_eq_of_lt (by omega : r < groupSize), Nat.add_zero]
    have hstep : m * groupSize + (r + 1) = (m * groupSize + r) + 1 := by omega
    rw [hstep, countPos, ihr (by omega) (by omega)]
    unfold groupMaskKeys
    rw [hdiv]
    by_cases hmem : m ∈ selectedGroups
    · have hlt : m * groupSize + r < 2 ^ 32 - 1 := by omega
      have hpos : rankKey (scores (m * groupSize + r)) (m * groupSize + r) > 0 :=
        rankKey_pos _ _ hlt
      simp [hmem, hpos]; omega
    · simp [hmem]

theorem count_mem_range_lt :
    ∀ (l : List Nat) (n : Nat),
      l.Nodup →
      (l.filter (fun gr => decide (gr < n + 1))).length =
      (l.filter (fun gr => decide (gr < n))).length + (if n ∈ l then 1 else 0) := by
  intro l
  induction l with
  | nil => intro n _; simp
  | cons x xs ih =>
    intro n hnd
    obtain ⟨hx_not_mem, hnd_xs⟩ := List.nodup_cons.mp hnd
    simp only [List.filter_cons, List.mem_cons]
    by_cases hxn : x = n
    · subst hxn
      have h1 : decide (x < x + 1) = true := by simp
      have h2 : decide (x < x) = false := by simp
      simp only [h1, h2, Bool.false_eq_true, ite_true, ite_false, List.length_cons,
                 ih x hnd_xs, hx_not_mem, or_false]
    · have heq_dec : decide (x < n + 1) = decide (x < n) := by
        apply Bool.eq_iff_iff.mpr; simp; omega
      have hne_sym : ¬(n = x) := fun h => hxn h.symm
      rw [heq_dec]
      cases hdec : decide (x < n)
      · simp only [Bool.false_eq_true, ite_false, ih n hnd_xs, hne_sym, false_or]
      · simp only [ite_true, List.length_cons, ih n hnd_xs, hne_sym, false_or]
        omega

theorem countPos_group_mask (groupSize : Nat) (hgs : 0 < groupSize)
    (selectedGroups : List Nat) (hnd : selectedGroups.Nodup)
    (scores : Nat → F32Bits) :
    ∀ (n : Nat), n * groupSize ≤ 2 ^ 32 - 1 →
      countPos (groupMaskKeys groupSize selectedGroups scores) (n * groupSize) =
      (selectedGroups.filter (fun gr => decide (gr < n))).length * groupSize := by
  intro n
  induction n with
  | zero =>
    intro _
    have hnil : selectedGroups.filter (fun gr => decide (gr < 0)) = [] := by
      induction selectedGroups with
      | nil => rfl
      | cons y ys ihy =>
        simp only [List.filter_cons, Nat.not_lt_zero, decide_false, Bool.false_eq_true, ite_false]
        exact ihy (List.nodup_cons.mp hnd).2
    rw [hnil]
    simp [countPos]
  | succ n ih =>
    intro hbound
    have hmul : (n + 1) * groupSize = n * groupSize + groupSize := by
      rw [Nat.add_mul, Nat.one_mul]
    rw [hmul, countPos_group_block groupSize hgs selectedGroups scores n groupSize
        (Nat.le_refl _) (by omega)]
    rw [ih (by omega), count_mem_range_lt selectedGroups n hnd]
    by_cases hmem : n ∈ selectedGroups
    · simp only [hmem, ite_true, Nat.add_mul, Nat.one_mul]
    · simp only [hmem, ite_false, Nat.add_zero]

theorem filter_all_true {α : Type} (p : α → Bool) :
    ∀ (l : List α), (∀ x ∈ l, p x = true) → l.filter p = l := by
  intro l
  induction l with
  | nil => intro _; rfl
  | cons x xs ih =>
    intro hall
    simp only [List.filter_cons, hall x List.mem_cons_self]
    exact congrArg (x :: ·) (ih fun y hy => hall y (List.mem_cons_of_mem _ hy))

/-- Group-limited DeepSeek-V3 Top-K routing soundness:
    Given valid grouped parameters (`2 <= n_group <= 16`, `group_size >= 2`,
    `E = n_group * group_size <= 512`, `1 <= topk_group <= n_group`,
    `1 <= K <= topk_group * group_size`), selecting `topk_group` groups via
    `topkSelect` and then `K` experts from the group-masked keys yields `K`
    pairwise-distinct in-bounds experts, strictly descending by `rankKey`,
    each belonging to one of the selected `topk_group` groups. -/
theorem group_limited_valid
    (nGroup groupSize topkGroup K : Nat)
    (hnGroupLo : 2 ≤ nGroup) (hnGroupHi : nGroup ≤ 16)
    (hgs : 2 ≤ groupSize) (hEBound : nGroup * groupSize ≤ 512)
    (htgLo : 1 ≤ topkGroup) (htgHi : topkGroup ≤ nGroup)
    (hKLo : 1 ≤ K) (hKHi : K ≤ topkGroup * groupSize)
    (groupScores : Nat → F32Bits) (expertScores : Nat → F32Bits) :
    let E := nGroup * groupSize
    let groupKeys : Nat → Nat := fun gr => rankKey (groupScores gr) gr
    let selGroups := topkSelect nGroup groupKeys topkGroup
    let maskedKeys := groupMaskKeys groupSize selGroups expertScores
    let selExperts := topkSelect E maskedKeys K
    1 ≤ selGroups.length ∧
    selGroups.length = topkGroup ∧
    selGroups.Nodup ∧
    (∀ gr ∈ selGroups, gr < nGroup) ∧
    1 ≤ selExperts.length ∧
    selExperts.length = K ∧
    selExperts.Nodup ∧
    selExperts.Pairwise (fun a b => rankKey (expertScores b) b < rankKey (expertScores a) a) ∧
    (∀ e ∈ selExperts, e < E ∧ (e / groupSize) ∈ selGroups) := by
  intro E groupKeys selGroups maskedKeys selExperts
  have hgInj : PosKeyInjective nGroup groupKeys := by
    intro i hi j hj _ heq
    exact (rankKey_injective _ _ i j (by omega) (by omega) heq).2
  have hgCount : countPos groupKeys nGroup = nGroup := by
    have haux : ∀ m ≤ nGroup, countPos groupKeys m = m := by
      intro m
      induction m with
      | zero => intro _; rfl
      | succ m ihm =>
        intro hm
        simp only [countPos]
        rw [ihm (by omega)]
        have hpos : groupKeys m > 0 := rankKey_pos _ _ (by omega)
        simp [hpos]
    exact haux nGroup (Nat.le_refl _)
  obtain ⟨hgLen, hgMem, hgNodup, _, _⟩ :=
    topk_distinct_and_sorted nGroup topkGroup groupKeys hgInj (by omega)
  have hgLt : ∀ gr ∈ selGroups, gr < nGroup := fun gr hgr => (hgMem gr hgr).1
  have hELt : E ≤ 2 ^ 32 - 1 := by omega
  have hMaskCount : countPos maskedKeys E = topkGroup * groupSize := by
    change countPos (groupMaskKeys groupSize selGroups expertScores) (nGroup * groupSize) = _
    rw [countPos_group_mask groupSize (by omega) selGroups hgNodup expertScores nGroup hELt]
    have hfilt := filter_all_true (fun gr => decide (gr < nGroup)) selGroups
      (fun gr hgr => decide_eq_true (hgLt gr hgr))
    rw [hfilt, hgLen]
  have hMaskInj : PosKeyInjective E maskedKeys := by
    intro i hi j hj hpos heq
    unfold maskedKeys groupMaskKeys at hpos heq
    by_cases him : (i / groupSize) ∈ selGroups
    · by_cases hjm : (j / groupSize) ∈ selGroups
      · simp only [him, hjm, ite_true] at heq
        exact (rankKey_injective _ _ i j (by omega) (by omega) heq).2
      · simp only [him, hjm, ite_true, ite_false] at hpos heq
        omega
    · simp [him] at hpos
  obtain ⟨heLen, heMem, heNodup, hePw, _⟩ :=
    topk_distinct_and_sorted E K maskedKeys hMaskInj (by rw [hMaskCount]; exact hKHi)
  have heInGroup : ∀ e ∈ selExperts, e < E ∧ (e / groupSize) ∈ selGroups := by
    intro e he
    obtain ⟨heE, hePos⟩ := heMem e he
    refine ⟨heE, ?_⟩
    unfold maskedKeys groupMaskKeys at hePos
    by_cases hm : (e / groupSize) ∈ selGroups
    · exact hm
    · simp [hm] at hePos
  refine ⟨hgLen.symm ▸ htgLo, hgLen, hgNodup, hgLt, heLen.symm ▸ hKLo, heLen, heNodup, ?_, heInGroup⟩
  have hPwAll : ∀ (l : List Nat),
      l.Pairwise (fun a b => maskedKeys b < maskedKeys a) →
      (∀ e ∈ l, (e / groupSize) ∈ selGroups) →
      l.Pairwise (fun a b => rankKey (expertScores b) b < rankKey (expertScores a) a) := by
    intro l
    induction l with
    | nil => intro _ _; exact List.Pairwise.nil
    | cons x xs ih =>
      intro hp hmem'
      obtain ⟨hx, hxs⟩ := List.pairwise_cons.mp hp
      have hxG := hmem' x List.mem_cons_self
      refine List.Pairwise.cons ?_ (ih hxs fun y hy => hmem' y (List.mem_cons_of_mem _ hy))
      intro b hb
      have hbG := hmem' b (List.mem_cons_of_mem _ hb)
      have hxb := hx b hb
      unfold maskedKeys groupMaskKeys at hxb
      simp only [hxG, hbG, ite_true] at hxb
      exact hxb
  exact hPwAll selExperts hePw (fun e he => (heInGroup e he).2)

end AlienMoE.Router
