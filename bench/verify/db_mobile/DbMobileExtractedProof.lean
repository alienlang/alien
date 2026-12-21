-- @alien-proof: extracted
import DbMobileExtracted

/-
  Formal safety and algebraic proofs directly over shipped AlienDB Mobile code
  mechanically extracted by `alien-lean` from seven production `lib/db_mobile/*.aln`
  modules (zero hand-transcribed models, Init-only Lean 4.36.0):
    1. `lib/db_mobile/scalar.aln`    -- 60-bit u60 / 61-bit i61 scalar bounds & predicate
    2. `lib/db_mobile/registers.aln` -- HLC ceiling/validity/total order, RegVer total order,
       `LiveReg` delete-dominant join semilattice (commutative, associative, idempotent,
       bottom identity), 120-bit `RowDigest` XOR Abelian group, and 61-bit `MixedKey`
       `xorshr31` involution & `mul-mod-2p61` exact modular bijection
    3. `lib/db_mobile/sync_tree.aln` -- Fingerprint-tree leaf/merge/depth invariants
    4. `lib/db_mobile/log.aln`       -- ADML v1 size caps and 1..5 opcode partition
    5. `lib/db_mobile/proto.aln`     -- ADMQ/ADMR v1 caps, 5-range opcode partition, status
       bounds, and wasm32 12 MiB combined wire + decode budget safety (`admq-wasm-budget`)
    6. `lib/db_mobile/admit.aln`     -- Log/segment/frame admission caps & `fresh-ckpt-net-gain`
    7. `lib/db_mobile/sync.aln`      -- ADMC v1 sync protocol limits and pass caps
-/

set_option maxRecDepth 4096
set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

namespace DbMobileExtractedProof

open AlienPrelude
open DbMobileExtracted

variable [AValModel]

-- ---------------------------------------------------------------------------
-- Shared 61-bit fixnum, AVal struct accessor, and bitwise helpers
-- ---------------------------------------------------------------------------

/-- Signed 61-bit Alien fixnum domain: `[-2^60, 2^60 - 1]`. -/
def inFix61 (n : Int) : Prop := -aFxHalf ≤ n ∧ n < aFxHalf

/-- Canonical `AVal` tag for `Liveness.livealive`. -/
def avalLiveAlive : AVal := AVal.vec [AVal.err "__data_8:liveness:livealive"]

/-- Canonical `AVal` tag for `Liveness.livedeleted`. -/
def avalLiveDeleted : AVal := AVal.vec [AVal.err "__data_8:liveness:livedeleted"]

/-- Embed `Liveness` into its exact extracted `AVal` representation. -/
def livenessToAVal : Liveness → AVal
  | .livealive => avalLiveAlive
  | .livedeleted => avalLiveDeleted

/-- Construct a valid boxed `LiveReg` `AVal` from fix61 `(hlc, replica)` and `Liveness`. -/
def mkLiveRegAVal (h r : Int) (st : Liveness) : AVal :=
  make_livereg (make_regver (AVal.int h) (AVal.int r)) (livenessToAVal st)

/-- 61-bit unsigned integer value of `(hi31, lo30)`. -/
def mkVal (hi31 lo30 : Nat) : Nat := hi31 * 1073741824 + lo30

private theorem isFix_of_inFix61 {n : Int} (h : inFix61 n) : aIsFix n = true := by
  simpa only [aIsFix, decide_eq_true_eq, ge_iff_le, inFix61] using h

private theorem in61_of_inFix61 {n : Int} (h : inFix61 n) : aIn61 (AVal.int n) = true := by
  have hf := isFix_of_inFix61 h
  simp only [aIn61, aIsFix, aFxHalf, decide_eq_true_eq] at *
  omega

private theorem in64_of_inFix61 {n : Int} (h : inFix61 n) : aIn64 (AVal.int n) = true := by
  have hf := isFix_of_inFix61 h
  simp only [aIn64, aIsFix, aFxHalf, decide_eq_true_eq] at *
  omega

private theorem aFxWrap_eq_self {n : Int} (h : inFix61 n) : aFxWrap n = n := by
  unfold aFxWrap inFix61 at *
  change (if n % 2305843009213693952 ≥ 1152921504606846976 then
    n % 2305843009213693952 - 2305843009213693952 else n % 2305843009213693952) = n
  change -1152921504606846976 ≤ n ∧ n < 1152921504606846976 at h
  split <;> omega

private theorem aFxWrap_nat {n : Nat} (hn : n < 1152921504606846976) :
    aFxWrap (n : Int) = (n : Int) :=
  aFxWrap_eq_self (by unfold inFix61 aFxHalf; omega)

private theorem inFix61_nat {n : Nat} (hn : n < 1152921504606846976) : inFix61 (n : Int) := by
  unfold inFix61 aFxHalf; omega

private theorem aRet61_eq_self {n : Int} (h : inFix61 n) : aRet61 (AVal.int n) = AVal.int n := by
  unfold aRet61
  rw [in61_of_inFix61 h]
  rfl

private theorem aGuard_true (v : AVal) : aGuard true v = v := rfl
private theorem aGuardTy_true (v r : AVal) : aGuardTy true v r = r := rfl

private theorem hlc_ms_raw (a b : Int) :
    hlc_ms (AVal.rawStruct 0 "__struct_hlc" [AVal.int a, AVal.int b]) = AVal.int a := rfl
private theorem hlc_counter_raw (a b : Int) :
    hlc_counter (AVal.rawStruct 0 "__struct_hlc" [AVal.int a, AVal.int b]) = AVal.int b := rfl
private theorem regver_hlc_raw (a b : Int) :
    regver_hlc (AVal.rawStruct 0 "__struct_regver" [AVal.int a, AVal.int b]) = AVal.int a := rfl
private theorem regver_replica_raw (a b : Int) :
    regver_replica (AVal.rawStruct 0 "__struct_regver" [AVal.int a, AVal.int b]) = AVal.int b := rfl
private theorem rowdigest_hi60_raw (a b : Int) :
    rowdigest_hi60 (AVal.rawStruct 0 "__struct_rowdigest" [AVal.int a, AVal.int b]) = AVal.int a := rfl
private theorem rowdigest_lo60_raw (a b : Int) :
    rowdigest_lo60 (AVal.rawStruct 0 "__struct_rowdigest" [AVal.int a, AVal.int b]) = AVal.int b := rfl
private theorem mixedkey_hi31_raw (a b : Int) :
    mixedkey_hi31 (AVal.rawStruct 0 "__struct_mixedkey" [AVal.int a, AVal.int b]) = AVal.int a := rfl
private theorem mixedkey_lo30_raw (a b : Int) :
    mixedkey_lo30 (AVal.rawStruct 0 "__struct_mixedkey" [AVal.int a, AVal.int b]) = AVal.int b := rfl

private theorem isRawStruct2 (tag : String) (x y : AVal) :
    aIsRawStruct 0 tag 2 (AVal.rawStruct 0 tag [x, y]) = true := by
  simp [aIsRawStruct]

private theorem isBoxedStruct2 (tag : String) (x y : AVal) :
    aIsBoxedStruct tag 2 (AVal.vec [AVal.sym tag, x, y]) = true := by
  simp [aIsBoxedStruct]

private theorem nat_and_mod2 (x y : Nat) : (x &&& y) % 2 = (x * y) % 2 := by
  have h5 : ∀ z : Nat, z.testBit 0 = decide (z % 2 = 1) := fun z => Nat.testBit_zero z
  have h4 : (x &&& y).testBit 0 = (x.testBit 0 && y.testBit 0) := Nat.testBit_and x y 0
  have hx2 : x % 2 < 2 := Nat.mod_lt x (by omega)
  have hy2 : y % 2 < 2 := Nat.mod_lt y (by omega)
  have hxy2 : (x &&& y) % 2 < 2 := Nat.mod_lt (x &&& y) (by omega)
  rw [Nat.mul_mod]
  have hb := h4
  rw [h5, h5, h5] at hb
  by_cases hx : x % 2 = 1 <;> by_cases hy : y % 2 = 1
  · simp only [hx, hy, decide_true, Bool.and_self, decide_eq_true_eq] at hb; rw [hx, hy]; omega
  · have hy0 : y % 2 = 0 := by omega
    simp only [hx, hy, decide_true, decide_false, Bool.and_false, decide_eq_false_iff_not] at hb
    rw [hy0]; omega
  · have hx0 : x % 2 = 0 := by omega
    simp only [hx, hy, decide_false, decide_true, Bool.false_and, decide_eq_false_iff_not] at hb
    rw [hx0]; omega
  · have hx0 : x % 2 = 0 := by omega
    have hy0 : y % 2 = 0 := by omega
    simp only [hx, hy, decide_false, Bool.and_self, decide_eq_false_iff_not] at hb
    rw [hx0, hy0]; omega

private theorem nat_xor_mod2 (x y : Nat) : (x ^^^ y) % 2 = (x + y) % 2 := by
  have h5 : ∀ z : Nat, z.testBit 0 = decide (z % 2 = 1) := fun z => Nat.testBit_zero z
  have h4 : (x ^^^ y).testBit 0 = xor (x.testBit 0) (y.testBit 0) := Nat.testBit_xor x y 0
  have hx2 : x % 2 < 2 := Nat.mod_lt x (by omega)
  have hy2 : y % 2 < 2 := Nat.mod_lt y (by omega)
  have hxy2 : (x ^^^ y) % 2 < 2 := Nat.mod_lt (x ^^^ y) (by omega)
  rw [Nat.add_mod]
  have hb := h4
  rw [h5, h5, h5] at hb
  by_cases hx : x % 2 = 1 <;> by_cases hy : y % 2 = 1
  · simp only [hx, hy, decide_true, Bool.xor_self, decide_eq_false_iff_not] at hb; omega
  · have hy0 : y % 2 = 0 := by omega
    simp only [hx, hy, decide_true, decide_false, Bool.xor_false, decide_eq_true_eq] at hb
    rw [hy0]; omega
  · have hx0 : x % 2 = 0 := by omega
    simp only [hx, hy, decide_false, decide_true, Bool.false_xor, decide_eq_true_eq] at hb
    rw [hx0]; omega
  · have hx0 : x % 2 = 0 := by omega
    have hy0 : y % 2 = 0 := by omega
    simp only [hx, hy, decide_false, Bool.xor_self, decide_eq_false_iff_not] at hb
    rw [hx0, hy0]; omega

private theorem mul3_poly_expand (a0 a1 a2 m0 m1 m2 : Nat) :
    (a0 + a1 * 1048576 + a2 * 1099511627776) * (m2 * 1099511627776 + m1 * 1048576 + m0) =
    a0 * m0 + (a0 * m1 + a1 * m0) * 1048576 + (a0 * m2 + (a1 * m1 + a2 * m0)) * 1099511627776 +
    (a1 * m2 + a2 * m1) * 1152921504606846976 + a2 * m2 * 1208925819614629174706176 := by
  have c1 : 1048576 * 1048576 = 1099511627776 := rfl
  have c2 : 1048576 * 1099511627776 = 1152921504606846976 := rfl
  have c3 : 1099511627776 * 1099511627776 = 1208925819614629174706176 := rfl
  have e1 : a1 * 1048576 * (m1 * 1048576) = a1 * m1 * 1099511627776 := by
    calc a1 * 1048576 * (m1 * 1048576) = a1 * m1 * (1048576 * 1048576) := by ac_rfl
    _ = a1 * m1 * 1099511627776 := by rw [c1]
  have e2 : a1 * 1048576 * (m2 * 1099511627776) = a1 * m2 * 1152921504606846976 := by
    calc a1 * 1048576 * (m2 * 1099511627776) = a1 * m2 * (1048576 * 1099511627776) := by ac_rfl
    _ = a1 * m2 * 1152921504606846976 := by rw [c2]
  have e3 : a2 * 1099511627776 * (m1 * 1048576) = a2 * m1 * 1152921504606846976 := by
    calc a2 * 1099511627776 * (m1 * 1048576) = a2 * m1 * (1048576 * 1099511627776) := by ac_rfl
    _ = a2 * m1 * 1152921504606846976 := by rw [c2]
  have e4 : a2 * 1099511627776 * (m2 * 1099511627776) = a2 * m2 * 1208925819614629174706176 := by
    calc a2 * 1099511627776 * (m2 * 1099511627776) = a2 * m2 * (1099511627776 * 1099511627776) := by ac_rfl
    _ = a2 * m2 * 1208925819614629174706176 := by rw [c3]
  have e5 : a0 * (m1 * 1048576) = a0 * m1 * 1048576 := by ac_rfl
  have e6 : a1 * 1048576 * m0 = a1 * m0 * 1048576 := by ac_rfl
  have e7 : a0 * (m2 * 1099511627776) = a0 * m2 * 1099511627776 := by ac_rfl
  have e8 : a2 * 1099511627776 * m0 = a2 * m0 * 1099511627776 := by ac_rfl
  simp only [Nat.add_mul, Nat.mul_add]
  rw [e1, e2, e3, e4, e5, e6, e7, e8]
  omega

private theorem aFxAndInt_nat {a b : Nat} (ha : a < 1152921504606846976) (hb : b < 1152921504606846976) :
    aFxAndInt (a : Int) (b : Int) = ((a &&& b : Nat) : Int) := by
  unfold aFxAndInt
  have hma : Int.emod (a : Int) aFxModVal = (a : Int) :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  have hmb : Int.emod (b : Int) aFxModVal = (b : Int) :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  simp only [hma, hmb, Int.toNat_natCast, Int.ofNat_eq_natCast]
  have hle : (a &&& b) ≤ a := Nat.and_le_left
  exact aFxWrap_nat (by omega)

private theorem aFxOrInt_nat {a b : Nat} (ha : a < 1152921504606846976) (hb : b < 1152921504606846976)
    (hor : (a ||| b) < 1152921504606846976) :
    aFxOrInt (a : Int) (b : Int) = ((a ||| b : Nat) : Int) := by
  unfold aFxOrInt
  have hma : Int.emod (a : Int) aFxModVal = (a : Int) :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  have hmb : Int.emod (b : Int) aFxModVal = (b : Int) :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  simp only [hma, hmb, Int.toNat_natCast, Int.ofNat_eq_natCast]
  exact aFxWrap_nat hor

private theorem aFxXorInt_nat {a b : Nat} (ha : a < 1152921504606846976) (hb : b < 1152921504606846976)
    (hxr : (a ^^^ b) < 1152921504606846976) :
    aFxXorInt (a : Int) (b : Int) = ((a ^^^ b : Nat) : Int) := by
  unfold aFxXorInt
  have hma : Int.emod (a : Int) aFxModVal = (a : Int) :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  have hmb : Int.emod (b : Int) aFxModVal = (b : Int) :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  simp only [hma, hmb, Int.toNat_natCast, Int.ofNat_eq_natCast]
  exact aFxWrap_nat hxr

private theorem aFxShlInt_nat {a s : Nat} (ha : a < 1152921504606846976) (hs : s < 64)
    (hlt : a * 2 ^ s < 1152921504606846976) :
    aFxShlInt (a : Int) (s : Int) = ((a * 2 ^ s : Nat) : Int) := by
  unfold aFxShlInt
  have hws : aFxWrap (s : Int) = (s : Int) := aFxWrap_nat (by omega)
  have hms : Int.emod (s : Int) 64 = (s : Int) := Int.emod_eq_of_lt (by omega) (by omega)
  have hma : Int.emod (a : Int) aFxModVal = (a : Int) :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  simp only [hws, hms, hma, Int.toNat_natCast, Int.ofNat_eq_natCast, Nat.shiftLeft_eq]
  exact aFxWrap_nat hlt

private theorem aFxShrInt_nat {a s : Nat} (ha : a < 1152921504606846976) (hs : s < 64) :
    aFxShrInt (a : Int) (s : Int) = ((a / 2 ^ s : Nat) : Int) := by
  unfold aFxShrInt
  have hws : aFxWrap (s : Int) = (s : Int) := aFxWrap_nat (by omega)
  have hms : Int.emod (s : Int) 64 = (s : Int) := Int.emod_eq_of_lt (by omega) (by omega)
  have hwa : aFxWrap (a : Int) = (a : Int) := aFxWrap_nat ha
  have hpow : ((2 : Int) ^ s) = ((2 ^ s : Nat) : Int) := by
    induction s with
    | zero => rfl
    | succ k ih => simp [Int.pow_succ, Nat.pow_succ, ih]
  have hdiv : Int.fdiv (a : Int) ((2 ^ s : Nat) : Int) = ((a / 2 ^ s : Nat) : Int) := by
    rw [Int.fdiv_eq_ediv_of_nonneg (a : Int) (Int.natCast_nonneg (2 ^ s))]
    exact (Int.natCast_ediv a (2 ^ s)).symm
  have hle : a / 2 ^ s ≤ a := Nat.div_le_self a (2 ^ s)
  simp only [hws, hms, hwa, Int.toNat_natCast, hpow, hdiv]
  exact aFxWrap_nat (by omega)

private theorem aFxAddInt_nat {a b : Nat} (h : a + b < 1152921504606846976) :
    aFxAddInt (a : Int) (b : Int) = ((a + b : Nat) : Int) := by
  unfold aFxAddInt
  rw [aFxWrap_nat (by omega), aFxWrap_nat (by omega)]
  have hcast : (a : Int) + (b : Int) = ((a + b : Nat) : Int) := by omega
  rw [hcast]
  exact aFxWrap_nat h

private theorem aFxMulInt_nat {a b : Nat} (ha : a < 1152921504606846976) (hb : b < 1152921504606846976)
    (hm : a * b < 1152921504606846976) :
    aFxMulInt (a : Int) (b : Int) = ((a * b : Nat) : Int) := by
  unfold aFxMulInt
  rw [aFxWrap_nat ha, aFxWrap_nat hb]
  have hcast : (a : Int) * (b : Int) = ((a * b : Nat) : Int) := (Int.natCast_mul a b).symm
  rw [hcast]
  exact aFxWrap_nat hm

private theorem nat_and_two_pow_sub_one (x k : Nat) : x &&& (2 ^ k - 1) = x % 2 ^ k :=
  Nat.and_two_pow_sub_one_eq_mod x k

private theorem nat_or_disjoint_shift (lo hi k : Nat) (hlo : lo < 2 ^ k) :
    (lo ||| (hi * 2 ^ k)) = lo + hi * 2 ^ k := by
  induction k generalizing lo with
  | zero =>
    have h0 : lo = 0 := by omega
    subst h0; simp
  | succ k ih =>
    have hlo_div : lo / 2 < 2 ^ k := by
      have : 2 ^ (k + 1) = 2 * 2 ^ k := by rw [Nat.pow_succ, Nat.mul_comm]
      omega
    have hshift : hi * 2 ^ (k + 1) = 2 * (hi * 2 ^ k) := by
      rw [Nat.pow_succ, ← Nat.mul_assoc, Nat.mul_comm (hi * 2 ^ k) 2]
    have hbit0 : (lo ||| (hi * 2 ^ (k + 1))) % 2 = lo % 2 := by
      have hb : (lo ||| (hi * 2 ^ (k + 1))).testBit 0 = (lo.testBit 0 || (hi * 2 ^ (k + 1)).testBit 0) :=
        Nat.testBit_or _ _ 0
      rw [Nat.testBit_zero, Nat.testBit_zero, Nat.testBit_zero] at hb
      have heven : (hi * 2 ^ (k + 1)) % 2 = 0 := by rw [hshift]; omega
      have h01 : decide (0 = 1) = false := rfl
      simp only [heven, h01, Bool.or_false] at hb
      have h1 : (lo ||| (hi * 2 ^ (k + 1))) % 2 < 2 := Nat.mod_lt _ (by omega)
      have h2 : lo % 2 < 2 := Nat.mod_lt _ (by omega)
      by_cases hl : lo % 2 = 1
      · simp only [hl, decide_true, decide_eq_true_eq] at hb; rw [hb, hl]
      · simp only [hl, decide_false, decide_eq_false_iff_not] at hb; omega
    have hdiv2 : (lo ||| (hi * 2 ^ (k + 1))) / 2 = (lo / 2) ||| (hi * 2 ^ k) := by
      apply Nat.eq_of_testBit_eq
      intro i
      rw [Nat.testBit_div_two, Nat.testBit_or, Nat.testBit_or, ← Nat.testBit_div_two, ← Nat.testBit_div_two]
      have hq : hi * 2 ^ (k + 1) / 2 = hi * 2 ^ k := by rw [hshift]; omega
      rw [hq]
    have hrec : (lo ||| (hi * 2 ^ (k + 1))) / 2 = lo / 2 + hi * 2 ^ k := by
      rw [hdiv2]; exact ih (lo / 2) hlo_div
    omega

private theorem div_mod_2p30 (r0 r1 r2 : Nat) (hr0 : r0 < 1048576) :
    (r0 + r1 * 1048576 + r2 * 1099511627776) / 1073741824 = r1 / 1024 + r2 * 1024 ∧
    (r0 + r1 * 1048576 + r2 * 1099511627776) % 1073741824 = r0 + r1 % 1024 * 1048576 := by
  omega

private theorem mul3_mod_2p61_reduce (a0 a1 a2 m0 m1 m2 p0 r0 c0 p1 r1 c1 p2 b60 r2 : Nat)
    (hp0 : p0 = a0 * m0) (hr0 : r0 = p0 % 1048576) (hc0 : c0 = p0 / 1048576)
    (hp1 : p1 = c0 + (a0 * m1 + a1 * m0)) (hr1 : r1 = p1 % 1048576) (hc1 : c1 = p1 / 1048576)
    (hp2 : p2 = c1 + (a0 * m2 + (a1 * m1 + a2 * m0)))
    (hb60 : b60 = (a1 * m2 + a2 * m1) % 2) (hr2 : r2 = (p2 + b60 * 1048576) % 2097152) :
    ((a0 + a1 * 1048576 + a2 * 1099511627776) * (m2 * 1099511627776 + m1 * 1048576 + m0)) % 2305843009213693952 =
    r0 + r1 * 1048576 + r2 * 1099511627776 := by
  have hp0_def : a0 * m0 = r0 + c0 * 1048576 := by omega
  have hp1_def : p1 = r1 + c1 * 1048576 := by omega
  have hb60_def : a1 * m2 + a2 * m1 = b60 + ((a1 * m2 + a2 * m1) / 2) * 2 := by omega
  have h2 : r0 + c0 * 1048576 + (a0 * m1 + a1 * m0) * 1048576 = r0 + p1 * 1048576 := by
    rw [hp1, Nat.add_mul]; omega
  have hc3 : 1048576 * 1048576 = 1099511627776 := by decide
  have hc4a : 1048576 * 1099511627776 = 1152921504606846976 := by decide
  have hc4b : 2 * 1152921504606846976 = 2305843009213693952 := by decide
  have hc5 : 524288 * 2305843009213693952 = 1208925819614629174706176 := by decide
  have hc6 : 2097152 * 1099511627776 = 2305843009213693952 := by decide
  have h3 : r0 + p1 * 1048576 + (a0 * m2 + (a1 * m1 + a2 * m0)) * 1099511627776 =
      r0 + r1 * 1048576 + p2 * 1099511627776 := by
    rw [hp1_def, Nat.add_mul r1 (c1 * 1048576) 1048576, Nat.mul_assoc c1 1048576 1048576, hc3,
        hp2, Nat.add_mul c1 (a0 * m2 + (a1 * m1 + a2 * m0)) 1099511627776]
    ac_rfl
  have h4 : (a1 * m2 + a2 * m1) * 1152921504606846976 =
      b60 * 1048576 * 1099511627776 + (a1 * m2 + a2 * m1) / 2 * 2305843009213693952 := by
    let q60 := (a1 * m2 + a2 * m1) / 2
    have hq : a1 * m2 + a2 * m1 = b60 + q60 * 2 := hb60_def
    calc (a1 * m2 + a2 * m1) * 1152921504606846976
      _ = (b60 + q60 * 2) * 1152921504606846976 := congrArg (· * 1152921504606846976) hq
      _ = b60 * 1152921504606846976 + q60 * 2 * 1152921504606846976 := Nat.add_mul _ _ _
      _ = b60 * 1048576 * 1099511627776 + q60 * 2305843009213693952 := by
        rw [← hc4a, ← Nat.mul_assoc b60, Nat.mul_assoc q60, hc4b]
  have h5 : a2 * m2 * 1208925819614629174706176 = a2 * m2 * 524288 * 2305843009213693952 := by
    rw [← hc5, Nat.mul_assoc (a2 * m2)]
  have hfull : (a0 + a1 * 1048576 + a2 * 1099511627776) * (m2 * 1099511627776 + m1 * 1048576 + m0) =
      r0 + r1 * 1048576 + (p2 + b60 * 1048576) * 1099511627776 +
      ((a1 * m2 + a2 * m1) / 2 + a2 * m2 * 524288) * 2305843009213693952 := by
    rw [mul3_poly_expand, hp0_def, h2, h3, h4, h5]
    rw [Nat.add_mul p2 (b60 * 1048576) 1099511627776,
        Nat.add_mul ((a1 * m2 + a2 * m1) / 2) (a2 * m2 * 524288) 2305843009213693952]
    omega
  rw [hfull, Nat.add_mul_mod_self_right]
  have hsplit : p2 + b60 * 1048576 = r2 + ((p2 + b60 * 1048576) / 2097152) * 2097152 := by omega
  rw [hsplit, Nat.add_mul r2 _ 1099511627776, Nat.mul_assoc _ 2097152 1099511627776, hc6, ← Nat.add_assoc]
  rw [Nat.add_mul_mod_self_right]
  exact Nat.mod_eq_of_lt (by omega)

private theorem mkVal_div (hi lo : Nat) (hlo : lo < 1073741824) :
    mkVal hi lo / 1073741824 = hi := by
  unfold mkVal; omega

private theorem mkVal_mod (hi lo : Nat) (hlo : lo < 1073741824) :
    mkVal hi lo % 1073741824 = lo := by
  unfold mkVal; omega

private theorem mod_mul_cancel (u m1 m2 : Nat) (hu : u < 2305843009213693952)
    (hm : (m1 * m2) % 2305843009213693952 = 1) :
    ((u * m1) % 2305843009213693952 * m2) % 2305843009213693952 = u := by
  calc ((u * m1) % 2305843009213693952 * m2) % 2305843009213693952
    _ = ((u * m1) * m2) % 2305843009213693952 := by rw [Nat.mul_mod, Nat.mod_mod, ← Nat.mul_mod]
    _ = (u * (m1 * m2)) % 2305843009213693952 := by rw [Nat.mul_assoc]
    _ = ((u % 2305843009213693952) * ((m1 * m2) % 2305843009213693952)) % 2305843009213693952 := Nat.mul_mod _ _ _
    _ = u := by rw [hm, Nat.mul_one, Nat.mod_mod, Nat.mod_eq_of_lt hu]

private theorem liveness_rank_aval_eq (st : Liveness) :
    liveness_rank (livenessToAVal st) = AVal.int (liveness_rank_typed st) := by
  cases st <;> rfl

private theorem aval_livereg_eq {h r : Int} (hh : inFix61 h) (hr : inFix61 r) (st : Liveness) :
    mkLiveRegAVal h r st =
    AVal.vec [AVal.sym "__struct_livereg",
              AVal.rawStruct 0 "__struct_regver" [AVal.int h, AVal.int r],
              livenessToAVal st] := by
  unfold mkLiveRegAVal make_livereg make_regver
  rw [in64_of_inFix61 hh, in64_of_inFix61 hr, aGuard_true, aGuard_true,
      isRawStruct2 "__struct_regver", aGuardTy_true]
  cases st <;> rfl

-- ===========================================================================
-- Section 1: Scalar Bounds (`lib/db_mobile/scalar.aln`)
-- ===========================================================================

/-- 1. Extracted scalar boundary constants equal exact `2^60 - 1` and `-2^60`. -/
theorem dbm_scalar_constants_exact :
    dbm_u60_max_typed = 1152921504606846975 ∧
    dbm_i61_max_typed = 1152921504606846975 ∧
    dbm_i61_min_typed = -1152921504606846976 ∧
    dbm_i61_min_typed = -aFxHalf := by
  decide

/-- 2. `dbm_u60_valid_p_typed` characterizes `[0, 2^60 - 1]` exactly on `inFix61`. -/
theorem dbm_u60_valid_p_iff (n : Int) (hn : inFix61 n) :
    dbm_u60_valid_p_typed n = true ↔ 0 ≤ n ∧ n ≤ 1152921504606846975 := by
  unfold dbm_u60_valid_p_typed dbm_u60_max_typed
  rw [aFxWrap_eq_self hn, aFxWrap_eq_self (by unfold inFix61 aFxHalf; omega),
      aFxWrap_eq_self (by unfold inFix61 aFxHalf; omega)]
  split <;> simp <;> omega

/-- 3. Boxed `AVal` `dbm_u60_valid_p` agrees with `dbm_u60_valid_p_typed` on all `inFix61`. -/
theorem dbm_u60_valid_p_aval_bridge (n : Int) (hn : inFix61 n) :
    aTruth (dbm_u60_valid_p (AVal.int n)) = dbm_u60_valid_p_typed n := by
  unfold dbm_u60_valid_p dbm_u60_valid_p_typed dbm_u60_max dbm_u60_max_typed
  have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
  have hm : inFix61 1152921504606846975 := by unfold inFix61 aFxHalf; omega
  rw [in61_of_inFix61 hn, aRet61_eq_self hm, aGuard_true,
      aFxWrap_eq_self hn, aFxWrap_eq_self h0, aFxWrap_eq_self hm]
  simp only [aFxGe, aFxLe, isFix_of_inFix61 hn, isFix_of_inFix61 h0, isFix_of_inFix61 hm,
             Bool.and_self, ↓reduceIte, aBool]
  by_cases hge : n ≥ 0
  · simp only [hge, ↓reduceIte, ↓reduceDIte, aTruth, aTrue]
    by_cases hle : n ≤ 1152921504606846975 <;> simp [hle, aTruth, aTrue]
  · simp [hge, aTruth]

/-- 4. Concrete boundary checks for `dbm_u60_valid_p_typed`. -/
theorem dbm_u60_boundary_edges :
    dbm_u60_valid_p_typed (-1) = false ∧
    dbm_u60_valid_p_typed 0 = true ∧
    dbm_u60_valid_p_typed 1152921504606846975 = true := by
  decide

-- ===========================================================================
-- Section 2: HLC Validity & Total Order (`lib/db_mobile/registers.aln`)
-- ===========================================================================

/-- 5. Extracted HLC ceiling (`2^44 - 2^36`), max counter (`0xFFFF`), default skew, and u60 pack fit. -/
theorem hlc_constants_exact :
    hlc_ceiling_ms_typed = 2 ^ 44 - 2 ^ 36 ∧
    hlc_max_counter_typed = 65535 ∧
    hlc_default_max_skew_ms_typed = 86400000 ∧
    (hlc_ceiling_ms_typed - 1) * 65536 + hlc_max_counter_typed ≤ dbm_u60_max_typed := by
  decide

/-- 6. Extracted `hlc_valid_p` holds iff `0 <= ms < HLC_CEILING_MS` and `0 <= counter <= 65535`. -/
theorem hlc_valid_p_iff (ms c : Int) (hms : inFix61 ms) (hc : inFix61 c) :
    aTruth (hlc_valid_p (make_hlc (AVal.int ms) (AVal.int c))) = true ↔
    0 ≤ ms ∧ ms < hlc_ceiling_ms_typed ∧ 0 ≤ c ∧ c ≤ hlc_max_counter_typed := by
  have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
  have hceil : inFix61 17523466567680 := by unfold inFix61 aFxHalf; omega
  have hmaxc : inFix61 65535 := by unfold inFix61 aFxHalf; omega
  have hmk : make_hlc (AVal.int ms) (AVal.int c) = AVal.rawStruct 0 "__struct_hlc" [AVal.int ms, AVal.int c] := by
    unfold make_hlc; rw [in64_of_inFix61 hms, in64_of_inFix61 hc, aGuard_true, aGuard_true]
  unfold hlc_valid_p hlc_ceiling_ms hlc_max_counter hlc_ceiling_ms_typed hlc_max_counter_typed
  rw [hmk, isRawStruct2, aGuardTy_true, hlc_ms_raw, hlc_counter_raw, aRet61_eq_self hceil, aRet61_eq_self hmaxc]
  dsimp only
  simp only [aFxGe, aFxLt, aFxLe, isFix_of_inFix61 hms, isFix_of_inFix61 hc, isFix_of_inFix61 h0,
             isFix_of_inFix61 hceil, isFix_of_inFix61 hmaxc, Bool.and_self, ↓reduceIte, aBool]
  by_cases h1 : ms ≥ 0
  · simp [h1, aTruth, aTrue]
    by_cases h2 : ms < 17523466567680
    · simp [h2, aTruth, aTrue]
      by_cases h3 : c ≥ 0
      · simp [h3, aTruth, aTrue]
        by_cases h4 : c ≤ 65535 <;> simp [h4, aTruth, aTrue]
      · simp [h3, aTruth]
    · simp [h2, aTruth]
  · simp [h1, aTruth]

/-- 7. Boundary edges of extracted `hlc_valid_p`: zero & `(C-1, 0xFFFF)` valid; ceiling/overflow/negative rejected. -/
theorem hlc_valid_boundaries :
    aTruth (hlc_valid_p hlc_zero) = true ∧
    aTruth (hlc_valid_p (make_hlc (AVal.int (hlc_ceiling_ms_typed - 1)) (AVal.int 65535))) = true ∧
    aTruth (hlc_valid_p (make_hlc (AVal.int hlc_ceiling_ms_typed) (AVal.int 0))) = false ∧
    aTruth (hlc_valid_p (make_hlc (AVal.int 0) (AVal.int 65536))) = false ∧
    aTruth (hlc_valid_p (make_hlc (AVal.int (-1)) (AVal.int 0))) = false := by
  exact ⟨rfl, rfl, rfl, rfl, rfl⟩

/-- 8. Extracted `cmp_pair_typed` is a strict lexicographic total order (`-1 | 0 | 1`) on `inFix61` pairs. -/
theorem cmp_pair_total_order (a0 a1 b0 b1 c0 c1 : Int)
    (ha0 : inFix61 a0) (ha1 : inFix61 a1) (hb0 : inFix61 b0) (hb1 : inFix61 b1)
    (hc0 : inFix61 c0) (hc1 : inFix61 c1) :
    (cmp_pair_typed a0 a1 b0 b1 = -1 ∨ cmp_pair_typed a0 a1 b0 b1 = 0 ∨ cmp_pair_typed a0 a1 b0 b1 = 1) ∧
    (cmp_pair_typed a0 a1 b0 b1 = 0 ↔ a0 = b0 ∧ a1 = b1) ∧
    cmp_pair_typed a0 a1 b0 b1 = -cmp_pair_typed b0 b1 a0 a1 ∧
    (cmp_pair_typed a0 a1 b0 b1 < 0 → cmp_pair_typed b0 b1 c0 c1 < 0 → cmp_pair_typed a0 a1 c0 c1 < 0) := by
  unfold cmp_pair_typed
  rw [aFxWrap_eq_self ha0, aFxWrap_eq_self ha1, aFxWrap_eq_self hb0, aFxWrap_eq_self hb1,
      aFxWrap_eq_self hc0, aFxWrap_eq_self hc1]
  have hlt : ∀ x0 x1 y0 y1 : Int,
      (if _h : x0 < y0 then (-1 : Int)
       else if _h : x0 > y0 then 1
       else if _h : x1 < y1 then -1
       else if _h : x1 > y1 then 1 else 0) < 0 ↔ (x0 < y0 ∨ (x0 = y0 ∧ x1 < y1)) := by
    intro x0 x1 y0 y1
    by_cases h1 : x0 < y0
    · simp [h1]
    · by_cases h2 : x0 > y0
      · simp [h1, h2]; omega
      · by_cases h3 : x1 < y1
        · simp [h1, h2, h3]; omega
        · by_cases h4 : x1 > y1 <;> simp [h1, h2, h3, h4] <;> omega
  refine ⟨?_, ?_, ?_, ?_⟩
  · by_cases h1 : a0 < b0
    · simp [h1]
    · by_cases h2 : a0 > b0
      · simp [h1, h2]
      · by_cases h3 : a1 < b1
        · simp [h1, h2, h3]
        · by_cases h4 : a1 > b1 <;> simp [h1, h2, h3, h4]
  · by_cases h1 : a0 < b0
    · simp [h1]; omega
    · by_cases h2 : a0 > b0
      · simp [h1, h2]; omega
      · by_cases h3 : a1 < b1
        · simp [h1, h2, h3]; omega
        · by_cases h4 : a1 > b1 <;> simp [h1, h2, h3, h4] <;> omega
  · by_cases h1 : a0 < b0
    · have h1' : ¬ b0 < a0 := by omega
      have h2' : b0 > a0 := by omega
      simp [h1, h1', h2']
    · by_cases h2 : a0 > b0
      · have h1' : b0 < a0 := by omega
        simp [h1, h2, h1']
      · have h1' : ¬ b0 < a0 := by omega
        have h2' : ¬ b0 > a0 := by omega
        by_cases h3 : a1 < b1
        · have h3' : ¬ b1 < a1 := by omega
          have h4' : b1 > a1 := by omega
          simp [h1, h2, h3, h1', h2', h3', h4']
        · by_cases h4 : a1 > b1
          · have h3' : b1 < a1 := by omega
            simp [h1, h2, h3, h4, h1', h2', h3']
          · have h3' : ¬ b1 < a1 := by omega
            have h4' : ¬ b1 > a1 := by omega
            simp [h1, h2, h3, h4, h1', h2', h3', h4']
  · rw [hlt, hlt, hlt]; intro hab hbc; omega

private theorem cmp_pair_aval_eq {a0 a1 b0 b1 : Int}
    (ha0 : inFix61 a0) (ha1 : inFix61 a1) (hb0 : inFix61 b0) (hb1 : inFix61 b1) :
    cmp_pair (AVal.int a0) (AVal.int a1) (AVal.int b0) (AVal.int b1) =
    AVal.int (cmp_pair_typed a0 a1 b0 b1) := by
  have hm1 : inFix61 (-1) := by unfold inFix61 aFxHalf; omega
  have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
  have h1 : inFix61 1 := by unfold inFix61 aFxHalf; omega
  unfold cmp_pair cmp_pair_typed
  rw [in61_of_inFix61 ha0, in61_of_inFix61 ha1, in61_of_inFix61 hb0, in61_of_inFix61 hb1,
      aGuard_true, aGuard_true, aGuard_true, aGuard_true,
      aFxWrap_eq_self ha0, aFxWrap_eq_self ha1, aFxWrap_eq_self hb0, aFxWrap_eq_self hb1]
  simp only [aFxLt, aFxGt, isFix_of_inFix61 ha0, isFix_of_inFix61 ha1,
             isFix_of_inFix61 hb0, isFix_of_inFix61 hb1, Bool.and_self, ↓reduceIte, aBool]
  by_cases c1 : a0 < b0
  · simp [c1, aTruth, aTrue, aRet61_eq_self hm1]
  · by_cases c2 : a0 > b0
    · simp [c1, c2, aTruth, aTrue, aRet61_eq_self h1]
    · by_cases c3 : a1 < b1
      · simp [c1, c2, c3, aTruth, aTrue, aRet61_eq_self hm1]
      · by_cases c4 : a1 > b1 <;> simp [c1, c2, c3, c4, aTruth, aTrue, aRet61_eq_self h1, aRet61_eq_self h0]

/-- 9. Extracted `hlc_cmp_typed` is a strict total order on `inFix61` HLCs and bridges to `AVal` `hlc_cmp`. -/
theorem hlc_cmp_strict_total_order (a b c : Hlc)
    (ham : inFix61 a.ms) (hac : inFix61 a.counter)
    (hbm : inFix61 b.ms) (hbc : inFix61 b.counter)
    (hcm : inFix61 c.ms) (hcc : inFix61 c.counter) :
    (hlc_cmp_typed a b = 0 ↔ a = b) ∧
    hlc_cmp_typed a b = -hlc_cmp_typed b a ∧
    (hlc_cmp_typed a b < 0 → hlc_cmp_typed b c < 0 → hlc_cmp_typed a c < 0) ∧
    hlc_cmp (make_hlc (AVal.int a.ms) (AVal.int a.counter))
            (make_hlc (AVal.int b.ms) (AVal.int b.counter)) = AVal.int (hlc_cmp_typed a b) := by
  have ht := cmp_pair_total_order a.ms a.counter b.ms b.counter c.ms c.counter ham hac hbm hbc hcm hcc
  have hc_fix : inFix61 (cmp_pair_typed a.ms a.counter b.ms b.counter) := by
    have hm1 : inFix61 (-1) := by unfold inFix61 aFxHalf; omega
    have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
    have h1 : inFix61 1 := by unfold inFix61 aFxHalf; omega
    rcases ht.1 with h | h | h <;> rw [h] <;> assumption
  refine ⟨?_, ht.2.2.1, ht.2.2.2, ?_⟩
  · cases a with | mk am ac =>
    cases b with | mk bm bc =>
    have h2 := ht.2.1
    dsimp only [hlc_cmp_typed] at h2 ⊢
    rw [h2]; simp [Hlc.mk.injEq]
  · have hmka : make_hlc (AVal.int a.ms) (AVal.int a.counter) =
        AVal.rawStruct 0 "__struct_hlc" [AVal.int a.ms, AVal.int a.counter] := by
      unfold make_hlc; rw [in64_of_inFix61 ham, in64_of_inFix61 hac, aGuard_true, aGuard_true]
    have hmkb : make_hlc (AVal.int b.ms) (AVal.int b.counter) =
        AVal.rawStruct 0 "__struct_hlc" [AVal.int b.ms, AVal.int b.counter] := by
      unfold make_hlc; rw [in64_of_inFix61 hbm, in64_of_inFix61 hbc, aGuard_true, aGuard_true]
    unfold hlc_cmp hlc_cmp_typed
    rw [hmka, hmkb, isRawStruct2, aGuardTy_true, isRawStruct2, aGuardTy_true,
        hlc_ms_raw, hlc_counter_raw, hlc_ms_raw, hlc_counter_raw,
        cmp_pair_aval_eq ham hac hbm hbc, aRet61_eq_self hc_fix]

-- ===========================================================================
-- Section 3: LWW Register Version & `LiveReg` Semilattice (`registers.aln`)
-- ===========================================================================

/-- 10. `regver_bottom_p` holds iff `(hlc, replica) = (0, 0)`, and `regver_bottom` satisfies it. -/
theorem regver_bottom_p_iff (h r : Int) (hh : inFix61 h) (hr : inFix61 r) :
    (aTruth (regver_bottom_p (make_regver (AVal.int h) (AVal.int r))) = true ↔ h = 0 ∧ r = 0) ∧
    aTruth (regver_bottom_p regver_bottom) = true := by
  refine ⟨?_, rfl⟩
  have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
  have hmk : make_regver (AVal.int h) (AVal.int r) =
      AVal.rawStruct 0 "__struct_regver" [AVal.int h, AVal.int r] := by
    unfold make_regver; rw [in64_of_inFix61 hh, in64_of_inFix61 hr, aGuard_true, aGuard_true]
  unfold regver_bottom_p
  rw [hmk, isRawStruct2, aGuardTy_true, regver_hlc_raw, regver_replica_raw]
  simp only [aFxEq, isFix_of_inFix61 hh, isFix_of_inFix61 hr, isFix_of_inFix61 h0,
             Bool.and_self, ↓reduceIte, aBool]
  by_cases h1 : h = 0
  · subst h1; simp only [↓reduceIte, aTruth, aTrue]
    by_cases h2 : r = 0 <;> simp [h2, aTruth, aTrue]
  · simp [h1, aTruth]

/-- 11. Extracted `regver_cmp_typed` is a strict total order on `inFix61` register versions. -/
theorem regver_cmp_strict_total_order (a b c : Regver)
    (hah : inFix61 a.hlc) (har : inFix61 a.replica)
    (hbh : inFix61 b.hlc) (hbr : inFix61 b.replica)
    (hch : inFix61 c.hlc) (hcr : inFix61 c.replica) :
    (regver_cmp_typed a b = 0 ↔ a = b) ∧
    regver_cmp_typed a b = -regver_cmp_typed b a ∧
    (regver_cmp_typed a b < 0 → regver_cmp_typed b c < 0 → regver_cmp_typed a c < 0) := by
  have ht := cmp_pair_total_order a.hlc a.replica b.hlc b.replica c.hlc c.replica hah har hbh hbr hch hcr
  refine ⟨?_, ht.2.2.1, ht.2.2.2⟩
  cases a with | mk ah ar =>
  cases b with | mk bh br =>
  have h2 := ht.2.1
  dsimp only [regver_cmp_typed] at h2 ⊢
  rw [h2]; simp [Regver.mk.injEq]

/-- 12. Extracted `liveness_rank` maps `LiveAlive -> 0` and `LiveDeleted -> 1` in both typed and `AVal` views. -/
theorem liveness_rank_exact :
    liveness_rank_typed .livealive = 0 ∧
    liveness_rank_typed .livedeleted = 1 ∧
    liveness_rank avalLiveAlive = AVal.int 0 ∧
    liveness_rank avalLiveDeleted = AVal.int 1 := by
  exact ⟨rfl, rfl, rfl, rfl⟩

private theorem live_reg_join_eval {ha ra hb rb : Int} (hha : inFix61 ha) (hra : inFix61 ra)
    (hhb : inFix61 hb) (hrb : inFix61 rb) (sa sb : Liveness) :
    live_reg_join (mkLiveRegAVal ha ra sa) (mkLiveRegAVal hb rb sb) =
    if ha > hb ∨ (ha = hb ∧ ra > rb) then mkLiveRegAVal ha ra sa
    else if ha < hb ∨ (ha = hb ∧ ra < rb) then mkLiveRegAVal hb rb sb
    else if liveness_rank_typed sa ≥ liveness_rank_typed sb then mkLiveRegAVal ha ra sa
    else mkLiveRegAVal hb rb sb := by
  have hm1 : inFix61 (-1) := by unfold inFix61 aFxHalf; omega
  have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
  have h1 : inFix61 1 := by unfold inFix61 aFxHalf; omega
  have heqa := aval_livereg_eq hha hra sa
  have heqb := aval_livereg_eq hhb hrb sb
  have hrk : ∀ st : Liveness, inFix61 (liveness_rank_typed st) := fun st => by
    cases st <;> (dsimp only [liveness_rank_typed]; unfold inFix61 aFxHalf; constructor <;> omega)
  have hcmp_fix : inFix61 (cmp_pair_typed ha ra hb rb) := by
    have ht := cmp_pair_total_order ha ra hb rb ha ra hha hra hhb hrb hha hra
    rcases ht.1 with h | h | h <;> rw [h] <;> assumption
  have hcmp : regver_cmp (AVal.rawStruct 0 "__struct_regver" [AVal.int ha, AVal.int ra])
                         (AVal.rawStruct 0 "__struct_regver" [AVal.int hb, AVal.int rb]) =
              AVal.int (cmp_pair_typed ha ra hb rb) := by
    unfold regver_cmp
    rw [isRawStruct2, aGuardTy_true, isRawStruct2, aGuardTy_true,
        regver_hlc_raw, regver_replica_raw, regver_hlc_raw, regver_replica_raw,
        cmp_pair_aval_eq hha hra hhb hrb, aRet61_eq_self hcmp_fix]
  have hver_a : livereg_ver (mkLiveRegAVal ha ra sa) =
      AVal.rawStruct 0 "__struct_regver" [AVal.int ha, AVal.int ra] := by
    rw [heqa]; rfl
  have hver_b : livereg_ver (mkLiveRegAVal hb rb sb) =
      AVal.rawStruct 0 "__struct_regver" [AVal.int hb, AVal.int rb] := by
    rw [heqb]; rfl
  have hst_a : livereg_state (mkLiveRegAVal ha ra sa) = livenessToAVal sa := by
    rw [heqa]; cases sa <;> rfl
  have hst_b : livereg_state (mkLiveRegAVal hb rb sb) = livenessToAVal sb := by
    rw [heqb]; cases sb <;> rfl
  have hbox_a : aIsBoxedStruct "__struct_livereg" 2 (mkLiveRegAVal ha ra sa) = true := by
    rw [heqa]; exact isBoxedStruct2 _ _ _
  have hbox_b : aIsBoxedStruct "__struct_livereg" 2 (mkLiveRegAVal hb rb sb) = true := by
    rw [heqb]; exact isBoxedStruct2 _ _ _
  unfold live_reg_join
  rw [hbox_a, aGuardTy_true, hbox_b, aGuardTy_true, hver_a, hver_b, hst_a, hst_b, hcmp,
      liveness_rank_aval_eq sa, liveness_rank_aval_eq sb]
  simp only [aFxGt, aFxLt, aFxGe, isFix_of_inFix61 hcmp_fix, isFix_of_inFix61 h0,
             isFix_of_inFix61 (hrk sa), isFix_of_inFix61 (hrk sb), Bool.and_self, ↓reduceIte, aBool]
  unfold cmp_pair_typed
  rw [aFxWrap_eq_self hha, aFxWrap_eq_self hra, aFxWrap_eq_self hhb, aFxWrap_eq_self hrb]
  have hm1_gt : ¬ ((-1 : Int) > 0) := by omega
  have hm1_lt : (-1 : Int) < 0 := by omega
  have h1_gt : (1 : Int) > 0 := by omega
  have h0_gt : ¬ ((0 : Int) > 0) := by omega
  have h0_lt : ¬ ((0 : Int) < 0) := by omega
  by_cases c1 : ha < hb
  · have ngt : ¬ (ha > hb ∨ (ha = hb ∧ ra > rb)) := by omega
    have hlt : ha < hb ∨ (ha = hb ∧ ra < rb) := Or.inl c1
    simp only [c1, ngt, hlt, hm1_gt, hm1_lt, decide_true, decide_false, Bool.false_eq_true,
               true_or, false_or, or_false, and_true, and_false,
               ↓reduceDIte, ↓reduceIte, aTruth, aTrue, hbox_b, aGuardTy_true]
  · by_cases c2 : ha > hb
    · have hgt : ha > hb ∨ (ha = hb ∧ ra > rb) := Or.inl c2
      simp only [c1, c2, hgt, h1_gt, decide_true, decide_false, Bool.false_eq_true,
                 true_or, false_or, or_false, and_true, and_false,
                 ↓reduceDIte, ↓reduceIte, aTruth, aTrue, hbox_a, aGuardTy_true]
    · have heq : ha = hb := by omega
      by_cases c3 : ra < rb
      · have ngt : ¬ (ha > hb ∨ (ha = hb ∧ ra > rb)) := by omega
        have hlt : ha < hb ∨ (ha = hb ∧ ra < rb) := Or.inr ⟨heq, c3⟩
        simp only [c1, c2, c3, ngt, hlt, hm1_gt, hm1_lt, decide_true, decide_false,
                   Bool.false_eq_true, true_or, false_or, or_false, and_true, and_false,
                   ↓reduceDIte, ↓reduceIte, aTruth, aTrue, hbox_b, aGuardTy_true]
        simp only [heq, true_and, ↓reduceIte]
        exact (ite_eq_right (by omega : ¬ ra > rb)).symm
      · by_cases c4 : ra > rb
        · have hgt : ha > hb ∨ (ha = hb ∧ ra > rb) := Or.inr ⟨heq, c4⟩
          simp only [c1, c2, c3, c4, hgt, h1_gt, decide_true, decide_false,
                     Bool.false_eq_true, true_or, false_or, or_false, and_true, and_false,
                     ↓reduceDIte, ↓reduceIte, aTruth, aTrue, hbox_a, aGuardTy_true]
          simp only [heq, ↓reduceIte]
        · have ngt : ¬ (ha > hb ∨ (ha = hb ∧ ra > rb)) := by omega
          have nlt : ¬ (ha < hb ∨ (ha = hb ∧ ra < rb)) := by omega
          by_cases c5 : liveness_rank_typed sa ≥ liveness_rank_typed sb
          · simp only [c1, c2, c3, c4, c5, ngt, nlt, h0_gt, h0_lt, decide_true, decide_false,
                       Bool.false_eq_true, true_or, false_or, or_false, and_true, and_false,
                       ↓reduceDIte, ↓reduceIte, aTruth, aTrue, hbox_a, aGuardTy_true]
          · simp only [c1, c2, c3, c4, c5, ngt, nlt, h0_gt, h0_lt, decide_true, decide_false,
                       Bool.false_eq_true, true_or, false_or, or_false, and_true, and_false,
                       ↓reduceDIte, ↓reduceIte, aTruth, aTrue, hbox_b, aGuardTy_true]

/-- 13. Extracted `live_reg_join` is strictly commutative on all `inFix61` liveness registers. -/
theorem live_reg_join_comm (ha ra hb rb : Int) (sa sb : Liveness)
    (hha : inFix61 ha) (hra : inFix61 ra) (hhb : inFix61 hb) (hrb : inFix61 rb) :
    live_reg_join (mkLiveRegAVal ha ra sa) (mkLiveRegAVal hb rb sb) =
    live_reg_join (mkLiveRegAVal hb rb sb) (mkLiveRegAVal ha ra sa) := by
  rw [live_reg_join_eval hha hra hhb hrb sa sb, live_reg_join_eval hhb hrb hha hra sb sa]
  by_cases hgt : ha > hb ∨ (ha = hb ∧ ra > rb)
  · have hlt' : hb < ha ∨ (hb = ha ∧ rb < ra) := by omega
    have ngt' : ¬ (hb > ha ∨ (hb = ha ∧ rb > ra)) := by omega
    simp [hgt, hlt', ngt']
  · by_cases hlt : ha < hb ∨ (ha = hb ∧ ra < rb)
    · have hgt' : hb > ha ∨ (hb = ha ∧ rb > ra) := by omega
      simp [hgt, hlt, hgt']
    · have heq_h : ha = hb := by omega
      have heq_r : ra = rb := by omega
      subst heq_h; subst heq_r
      have ngt' : ¬ (ha > ha ∨ (ha = ha ∧ ra > ra)) := by omega
      have nlt' : ¬ (ha < ha ∨ (ha = ha ∧ ra < ra)) := by omega
      cases sa <;> cases sb <;> simp [ngt', nlt', liveness_rank_typed]

/-- 14. Extracted `live_reg_join` is strictly idempotent on all `inFix61` liveness registers. -/
theorem live_reg_join_idem (ha ra : Int) (sa : Liveness)
    (hha : inFix61 ha) (hra : inFix61 ra) :
    live_reg_join (mkLiveRegAVal ha ra sa) (mkLiveRegAVal ha ra sa) = mkLiveRegAVal ha ra sa := by
  rw [live_reg_join_eval hha hra hha hra sa sa]
  have ngt : ¬ (ha > ha ∨ (ha = ha ∧ ra > ra)) := by omega
  have nlt : ¬ (ha < ha ∨ (ha = ha ∧ ra < ra)) := by omega
  simp [ngt, nlt]

/-- 15. Extracted `live_reg_join` is strictly associative on all `inFix61` liveness registers. -/
theorem live_reg_join_assoc (ha ra hb rb hc rc : Int) (sa sb sc : Liveness)
    (hha : inFix61 ha) (hra : inFix61 ra) (hhb : inFix61 hb) (hrb : inFix61 rb)
    (hhc : inFix61 hc) (hrc : inFix61 rc) :
    live_reg_join (live_reg_join (mkLiveRegAVal ha ra sa) (mkLiveRegAVal hb rb sb)) (mkLiveRegAVal hc rc sc) =
    live_reg_join (mkLiveRegAVal ha ra sa) (live_reg_join (mkLiveRegAVal hb rb sb) (mkLiveRegAVal hc rc sc)) := by
  -- Reduce to total-order max on (hlc, replica, rank)
  let leq (h1 r1 : Int) (s1 : Liveness) (h2 r2 : Int) (s2 : Liveness) : Prop :=
    h1 < h2 ∨ (h1 = h2 ∧ r1 < r2) ∨ (h1 = h2 ∧ r1 = r2 ∧ liveness_rank_typed s1 ≤ liveness_rank_typed s2)
  have hmax : ∀ (h1 r1 h2 r2 : Int) (s1 s2 : Liveness),
      inFix61 h1 → inFix61 r1 → inFix61 h2 → inFix61 r2 →
      live_reg_join (mkLiveRegAVal h1 r1 s1) (mkLiveRegAVal h2 r2 s2) =
      if leq h2 r2 s2 h1 r1 s1 then mkLiveRegAVal h1 r1 s1 else mkLiveRegAVal h2 r2 s2 := by
    intro h1 r1 h2 r2 s1 s2 hh1 hr1 hh2 hr2
    rw [live_reg_join_eval hh1 hr1 hh2 hr2 s1 s2]
    by_cases c1 : h1 > h2 ∨ (h1 = h2 ∧ r1 > r2)
    · have hl : leq h2 r2 s2 h1 r1 s1 := by dsimp [leq]; omega
      simp [c1, hl]
    · by_cases c2 : h1 < h2 ∨ (h1 = h2 ∧ r1 < r2)
      · have nl : ¬ leq h2 r2 s2 h1 r1 s1 := by dsimp [leq]; omega
        simp [c1, c2, nl]
      · have eh : h1 = h2 := by omega
        have er : r1 = r2 := by omega
        subst eh; subst er
        by_cases c3 : liveness_rank_typed s1 ≥ liveness_rank_typed s2
        · have hl : leq h1 r1 s2 h1 r1 s1 := by dsimp only [leq]; omega
          rw [ite_eq_right c1, ite_eq_right c2, ite_eq_left c3, ite_eq_left hl]
        · have nl : ¬ leq h1 r1 s2 h1 r1 s1 := by dsimp only [leq]; omega
          rw [ite_eq_right c1, ite_eq_right c2, ite_eq_right c3, ite_eq_right nl]
  have htrans : ∀ (h1 r1 h2 r2 h3 r3 : Int) (s1 s2 s3 : Liveness),
      leq h1 r1 s1 h2 r2 s2 → leq h2 r2 s2 h3 r3 s3 → leq h1 r1 s1 h3 r3 s3 := by
    intro h1 r1 h2 r2 h3 r3 s1 s2 s3 h12 h23
    dsimp only [leq] at h12 h23 ⊢; omega
  have htot : ∀ (h1 r1 h2 r2 : Int) (s1 s2 : Liveness),
      leq h1 r1 s1 h2 r2 s2 ∨ leq h2 r2 s2 h1 r1 s1 := by
    intro h1 r1 h2 r2 s1 s2; dsimp only [leq]; omega
  have hanti : ∀ (h1 r1 h2 r2 : Int) (s1 s2 : Liveness),
      leq h1 r1 s1 h2 r2 s2 → leq h2 r2 s2 h1 r1 s1 → mkLiveRegAVal h1 r1 s1 = mkLiveRegAVal h2 r2 s2 := by
    intro h1 r1 h2 r2 s1 s2 h12 h21
    dsimp only [leq] at h12 h21
    have eh : h1 = h2 := by omega
    have er : r1 = r2 := by omega
    have es : s1 = s2 := by cases s1 <;> cases s2 <;> simp [liveness_rank_typed] at h12 h21 <;> first | rfl | omega
    subst eh; subst er; subst es; rfl
  rw [hmax ha ra hb rb sa sb hha hra hhb hrb, hmax hb rb hc rc sb sc hhb hrb hhc hrc]
  by_cases hab : leq hb rb sb ha ra sa
  · by_cases hbc : leq hc rc sc hb rb sb
    · have hac := htrans _ _ _ _ _ _ _ _ _ hbc hab
      simp only [hab, hbc, ↓reduceIte]
      rw [hmax ha ra hc rc sa sc hha hra hhc hrc, hmax ha ra hb rb sa sb hha hra hhb hrb]
      simp only [hac, hab, ↓reduceIte]
    · simp only [hab, hbc, ↓reduceIte]
  · by_cases hbc : leq hc rc sc hb rb sb
    · simp only [hab, hbc, ↓reduceIte]
      rw [hmax hb rb hc rc sb sc hhb hrb hhc hrc, hmax ha ra hb rb sa sb hha hra hhb hrb]
      simp only [hbc, hab, ↓reduceIte]
    · have hba : leq ha ra sa hb rb sb := (htot _ _ _ _ _ _).resolve_right hab
      have hcb : leq hb rb sb hc rc sc := (htot _ _ _ _ _ _).resolve_right hbc
      have hca := htrans _ _ _ _ _ _ _ _ _ hba hcb
      simp only [hab, hbc, ↓reduceIte]
      rw [hmax hb rb hc rc sb sc hhb hrb hhc hrc, hmax ha ra hc rc sa sc hha hra hhc hrc]
      by_cases hca' : leq hc rc sc ha ra sa
      · simp only [hbc, hca', ↓reduceIte]
        exact (hanti _ _ _ _ _ _ hca hca').symm
      · simp only [hbc, hca', ↓reduceIte]

/-- 16. Delete-dominance: on equal versions, `LiveDeleted` beats `LiveAlive` in both argument orders. -/
theorem live_reg_join_delete_dominant (h r : Int) (hh : inFix61 h) (hr : inFix61 r) :
    live_reg_join (mkLiveRegAVal h r .livealive) (mkLiveRegAVal h r .livedeleted) =
      mkLiveRegAVal h r .livedeleted ∧
    live_reg_join (mkLiveRegAVal h r .livedeleted) (mkLiveRegAVal h r .livealive) =
      mkLiveRegAVal h r .livedeleted := by
  rw [live_reg_join_eval hh hr hh hr .livealive .livedeleted,
      live_reg_join_eval hh hr hh hr .livedeleted .livealive]
  have ngt : ¬ (h > h ∨ (h = h ∧ r > r)) := by omega
  have nlt : ¬ (h < h ∨ (h = h ∧ r < r)) := by omega
  simp [ngt, nlt, liveness_rank_typed]

/-- 17. `livereg_bottom` is a two-sided identity for `live_reg_join` on all non-negative `inFix61` registers. -/
theorem live_reg_join_bottom_ident (h r : Int) (sa : Liveness)
    (hh0 : 0 ≤ h) (hh : inFix61 h) (hr0 : 0 ≤ r) (hr : inFix61 r) :
    live_reg_join (mkLiveRegAVal h r sa) livereg_bottom = mkLiveRegAVal h r sa ∧
    live_reg_join livereg_bottom (mkLiveRegAVal h r sa) = mkLiveRegAVal h r sa := by
  have hbot : livereg_bottom = mkLiveRegAVal 0 0 .livealive := rfl
  have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
  rw [hbot, live_reg_join_eval hh hr h0 h0 sa .livealive, live_reg_join_eval h0 h0 hh hr .livealive sa]
  by_cases hgt : h > 0 ∨ (h = 0 ∧ r > 0)
  · have ngt' : ¬ (0 > h ∨ (0 = h ∧ 0 > r)) := by omega
    have hlt' : 0 < h ∨ (0 = h ∧ 0 < r) := by omega
    simp [hgt, ngt', hlt']
  · have eh : h = 0 := by omega
    have er : r = 0 := by omega
    subst eh; subst er
    cases sa <;> simp [liveness_rank_typed]

-- ===========================================================================
-- Section 4: 120-bit `RowDigest` XOR Abelian Group (`registers.aln`)
-- ===========================================================================

private theorem aFxXorInt_inFix61 (a b : Int) : inFix61 (aFxXorInt a b) := by
  unfold aFxXorInt aFxWrap inFix61 aFxHalf aFxModVal
  let m := (Int.ofNat ((Int.emod a 2305843009213693952).toNat ^^^ (Int.emod b 2305843009213693952).toNat)) % 2305843009213693952
  have hm : 0 ≤ m := Int.emod_nonneg _ (by omega : (2305843009213693952 : Int) ≠ 0)
  have hlt : m < 2305843009213693952 := Int.emod_lt_of_pos _ (by omega : (0 : Int) < 2305843009213693952)
  change (-1152921504606846976 ≤ if m ≥ 1152921504606846976 then m - 2305843009213693952 else m) ∧
         (if m ≥ 1152921504606846976 then m - 2305843009213693952 else m) < 1152921504606846976
  by_cases h : m ≥ 1152921504606846976 <;> simp only [h, ↓reduceIte] <;> omega

private theorem digest_xor_eval {ha la hb lb : Int} (hha : inFix61 ha) (hla : inFix61 la)
    (hhb : inFix61 hb) (hlb : inFix61 lb) :
    digest_xor (make_rowdigest (AVal.int ha) (AVal.int la))
               (make_rowdigest (AVal.int hb) (AVal.int lb)) =
    make_rowdigest (AVal.int (aFxXorInt ha hb)) (AVal.int (aFxXorInt la lb)) := by
  have hx1 : inFix61 (aFxXorInt ha hb) := aFxXorInt_inFix61 ha hb
  have hx2 : inFix61 (aFxXorInt la lb) := aFxXorInt_inFix61 la lb
  have hmka : make_rowdigest (AVal.int ha) (AVal.int la) =
      AVal.rawStruct 0 "__struct_rowdigest" [AVal.int ha, AVal.int la] := by
    unfold make_rowdigest; rw [in64_of_inFix61 hha, in64_of_inFix61 hla, aGuard_true, aGuard_true]
  have hmkb : make_rowdigest (AVal.int hb) (AVal.int lb) =
      AVal.rawStruct 0 "__struct_rowdigest" [AVal.int hb, AVal.int lb] := by
    unfold make_rowdigest; rw [in64_of_inFix61 hhb, in64_of_inFix61 hlb, aGuard_true, aGuard_true]
  have hmko : make_rowdigest (AVal.int (aFxXorInt ha hb)) (AVal.int (aFxXorInt la lb)) =
      AVal.rawStruct 0 "__struct_rowdigest" [AVal.int (aFxXorInt ha hb), AVal.int (aFxXorInt la lb)] := by
    unfold make_rowdigest; rw [in64_of_inFix61 hx1, in64_of_inFix61 hx2, aGuard_true, aGuard_true]
  unfold digest_xor
  rw [hmka, hmkb, hmko, isRawStruct2, aGuardTy_true, isRawStruct2, aGuardTy_true,
      rowdigest_hi60_raw, rowdigest_hi60_raw, rowdigest_lo60_raw, rowdigest_lo60_raw]
  simp only [aFxXor, isFix_of_inFix61 hha, isFix_of_inFix61 hla,
             isFix_of_inFix61 hhb, isFix_of_inFix61 hlb, Bool.and_self, ↓reduceIte]
  rw [hmko, isRawStruct2, aGuardTy_true]

private theorem aFxXorInt_comm (a b : Int) : aFxXorInt a b = aFxXorInt b a := by
  unfold aFxXorInt; rw [Nat.xor_comm]

private theorem aFxXorInt_self (a : Int) : aFxXorInt a a = 0 := by
  unfold aFxXorInt; rw [Nat.xor_self]; rfl

private theorem aFxXorInt_zero_right {a : Int} (ha : inFix61 a) : aFxXorInt a 0 = a := by
  unfold aFxXorInt
  have hz : Int.emod 0 aFxModVal = 0 := rfl
  simp only [hz, Int.toNat_zero, Nat.xor_zero, Int.ofNat_eq_natCast]
  have hmod : ((Int.emod a aFxModVal).toNat : Int) = Int.emod a aFxModVal :=
    Int.toNat_of_nonneg (Int.emod_nonneg a (by unfold aFxModVal; omega))
  rw [hmod]
  unfold aFxWrap inFix61 aFxHalf aFxModVal at *
  change (if (a % 2305843009213693952) % 2305843009213693952 ≥ 1152921504606846976 then
    (a % 2305843009213693952) % 2305843009213693952 - 2305843009213693952
    else (a % 2305843009213693952) % 2305843009213693952) = a
  rw [Int.emod_emod]
  split <;> omega

private theorem aFxXorInt_assoc (a b c : Int) :
    aFxXorInt (aFxXorInt a b) c = aFxXorInt a (aFxXorInt b c) := by
  have hmod_wrap : ∀ n : Nat, (aFxWrap (n : Int)) % 2305843009213693952 = (n : Int) % 2305843009213693952 := by
    intro n
    unfold aFxWrap aFxModVal aFxHalf
    change (if (n : Int) % 2305843009213693952 ≥ 1152921504606846976 then
      (n : Int) % 2305843009213693952 - 2305843009213693952 else (n : Int) % 2305843009213693952) % 2305843009213693952 = _
    split <;> omega
  have hbound : ∀ x : Int, (x % 2305843009213693952).toNat < 2305843009213693952 := by
    intro x
    have h1 := Int.emod_nonneg x (by omega : (2305843009213693952 : Int) ≠ 0)
    have h2 := Int.emod_lt_of_pos x (by omega : (0 : Int) < 2305843009213693952)
    omega
  have hstep : ∀ x y : Int,
      ((aFxXorInt x y) % 2305843009213693952).toNat =
      (x % 2305843009213693952).toNat ^^^ (y % 2305843009213693952).toNat := by
    intro x y
    unfold aFxXorInt aFxModVal
    change ((aFxWrap (((x % 2305843009213693952).toNat ^^^ (y % 2305843009213693952).toNat : Nat) : Int)) % 2305843009213693952).toNat = _
    rw [hmod_wrap]
    have hxy : ((x % 2305843009213693952).toNat ^^^ (y % 2305843009213693952).toNat) < 2305843009213693952 :=
      Nat.xor_lt_two_pow (n := 61) (hbound x) (hbound y)
    have hm : ((((x % 2305843009213693952).toNat ^^^ (y % 2305843009213693952).toNat : Nat) : Int) % 2305843009213693952) =
              (((x % 2305843009213693952).toNat ^^^ (y % 2305843009213693952).toNat : Nat) : Int) :=
      Int.emod_eq_of_lt (by omega) (by omega)
    rw [hm, Int.toNat_natCast]
  change aFxWrap (Int.ofNat (((aFxXorInt a b) % 2305843009213693952).toNat ^^^ (c % 2305843009213693952).toNat)) =
         aFxWrap (Int.ofNat ((a % 2305843009213693952).toNat ^^^ ((aFxXorInt b c) % 2305843009213693952).toNat))
  rw [hstep a b, hstep b c, Nat.xor_assoc]

/-- 18. Extracted 120-bit `digest_xor` is commutative. -/
theorem digest_xor_comm (ha la hb lb : Int)
    (hha : inFix61 ha) (hla : inFix61 la) (hhb : inFix61 hb) (hlb : inFix61 lb) :
    digest_xor (make_rowdigest (AVal.int ha) (AVal.int la))
               (make_rowdigest (AVal.int hb) (AVal.int lb)) =
    digest_xor (make_rowdigest (AVal.int hb) (AVal.int lb))
               (make_rowdigest (AVal.int ha) (AVal.int la)) := by
  rw [digest_xor_eval hha hla hhb hlb, digest_xor_eval hhb hlb hha hla,
      aFxXorInt_comm ha hb, aFxXorInt_comm la lb]

/-- 19. Extracted 120-bit `digest_xor` is associative. -/
theorem digest_xor_assoc (ha la hb lb hc lc : Int)
    (hha : inFix61 ha) (hla : inFix61 la) (hhb : inFix61 hb) (hlb : inFix61 lb)
    (hhc : inFix61 hc) (hlc : inFix61 lc) :
    digest_xor (digest_xor (make_rowdigest (AVal.int ha) (AVal.int la))
                           (make_rowdigest (AVal.int hb) (AVal.int lb)))
               (make_rowdigest (AVal.int hc) (AVal.int lc)) =
    digest_xor (make_rowdigest (AVal.int ha) (AVal.int la))
               (digest_xor (make_rowdigest (AVal.int hb) (AVal.int lb))
                           (make_rowdigest (AVal.int hc) (AVal.int lc))) := by
  have hxab1 : inFix61 (aFxXorInt ha hb) := aFxXorInt_inFix61 ha hb
  have hxab2 : inFix61 (aFxXorInt la lb) := aFxXorInt_inFix61 la lb
  have hxbc1 : inFix61 (aFxXorInt hb hc) := aFxXorInt_inFix61 hb hc
  have hxbc2 : inFix61 (aFxXorInt lb lc) := aFxXorInt_inFix61 lb lc
  rw [digest_xor_eval hha hla hhb hlb, digest_xor_eval hxab1 hxab2 hhc hlc,
      digest_xor_eval hhb hlb hhc hlc, digest_xor_eval hha hla hxbc1 hxbc2,
      aFxXorInt_assoc, aFxXorInt_assoc]

/-- 20. Extracted 120-bit `digest_xor` is self-inverse (`a ^ a = 0`). -/
theorem digest_xor_self_zero (ha la : Int) (hha : inFix61 ha) (hla : inFix61 la) :
    digest_xor (make_rowdigest (AVal.int ha) (AVal.int la))
               (make_rowdigest (AVal.int ha) (AVal.int la)) = rowdigest_zero := by
  rw [digest_xor_eval hha hla hha hla, aFxXorInt_self, aFxXorInt_self]
  rfl

/-- 21. `rowdigest_zero` is a two-sided identity for extracted `digest_xor`. -/
theorem digest_xor_zero_ident (ha la : Int) (hha : inFix61 ha) (hla : inFix61 la) :
    digest_xor (make_rowdigest (AVal.int ha) (AVal.int la)) rowdigest_zero =
      make_rowdigest (AVal.int ha) (AVal.int la) ∧
    digest_xor rowdigest_zero (make_rowdigest (AVal.int ha) (AVal.int la)) =
      make_rowdigest (AVal.int ha) (AVal.int la) := by
  have hz : rowdigest_zero = make_rowdigest (AVal.int 0) (AVal.int 0) := rfl
  have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
  rw [hz, digest_xor_eval hha hla h0 h0, digest_xor_eval h0 h0 hha hla,
      aFxXorInt_comm 0 ha, aFxXorInt_comm 0 la,
      aFxXorInt_zero_right hha, aFxXorInt_zero_right hla]
  exact ⟨rfl, rfl⟩

/-- 22. Extracted `digest_eq` characterizes exact componentwise equality of 120-bit digests. -/
theorem digest_eq_iff (ha la hb lb : Int)
    (hha : inFix61 ha) (hla : inFix61 la) (hhb : inFix61 hb) (hlb : inFix61 lb) :
    aTruth (digest_eq (make_rowdigest (AVal.int ha) (AVal.int la))
                      (make_rowdigest (AVal.int hb) (AVal.int lb))) = true ↔
    ha = hb ∧ la = lb := by
  have hmka : make_rowdigest (AVal.int ha) (AVal.int la) =
      AVal.rawStruct 0 "__struct_rowdigest" [AVal.int ha, AVal.int la] := by
    unfold make_rowdigest; rw [in64_of_inFix61 hha, in64_of_inFix61 hla, aGuard_true, aGuard_true]
  have hmkb : make_rowdigest (AVal.int hb) (AVal.int lb) =
      AVal.rawStruct 0 "__struct_rowdigest" [AVal.int hb, AVal.int lb] := by
    unfold make_rowdigest; rw [in64_of_inFix61 hhb, in64_of_inFix61 hlb, aGuard_true, aGuard_true]
  unfold digest_eq
  rw [hmka, hmkb, isRawStruct2, aGuardTy_true, isRawStruct2, aGuardTy_true,
      rowdigest_hi60_raw, rowdigest_hi60_raw, rowdigest_lo60_raw, rowdigest_lo60_raw]
  simp only [aFxEq, isFix_of_inFix61 hha, isFix_of_inFix61 hla,
             isFix_of_inFix61 hhb, isFix_of_inFix61 hlb, Bool.and_self, ↓reduceIte, aBool]
  by_cases h1 : ha = hb
  · subst h1; simp only [↓reduceIte, aTruth, aTrue]
    by_cases h2 : la = lb <;> simp [h2, aTruth, aTrue]
  · simp [h1, aTruth]

-- ===========================================================================
-- Section 5: 61-bit `MixedKey` Bijection (`lib/db_mobile/registers.aln`)
-- ===========================================================================

/-- 23. Extracted `xorshr31` is an exact involution on all valid 61-bit `(hi31, lo30)`. -/
theorem xorshr31_involutive (hi31 lo30 : Nat) (hhi : hi31 < 2147483648) (hlo : lo30 < 1073741824) :
    xorshr31 (xorshr31 (make_mixedkey (AVal.int (hi31 : Int)) (AVal.int (lo30 : Int)))) =
    make_mixedkey (AVal.int (hi31 : Int)) (AVal.int (lo30 : Int)) := by
  have h1 : inFix61 (hi31 : Int) := inFix61_nat (by omega)
  have hone : inFix61 (1 : Int) := by unfold inFix61 aFxHalf; omega
  have hshr_lt : hi31 / 2 < 1073741824 := by omega
  have hshr_eq : aFxShrInt (hi31 : Int) 1 = ((hi31 / 2 : Nat) : Int) := by
    change aFxShrInt (hi31 : Int) ((1 : Nat) : Int) = _
    simpa using aFxShrInt_nat (a := hi31) (s := 1) (by omega) (by omega)
  have hxor_lt : (lo30 ^^^ (hi31 / 2)) < 1073741824 :=
    Nat.xor_lt_two_pow (n := 30) hlo hshr_lt
  have hxor_eq : aFxXorInt (lo30 : Int) ((hi31 / 2 : Nat) : Int) = (((lo30 ^^^ (hi31 / 2) : Nat)) : Int) :=
    aFxXorInt_nat (by omega) (by omega) (by omega)
  have hxor2_eq : aFxXorInt (((lo30 ^^^ (hi31 / 2) : Nat)) : Int) ((hi31 / 2 : Nat) : Int) = (lo30 : Int) := by
    rw [aFxXorInt_nat (by omega) (by omega) (by
          rw [Nat.xor_assoc, Nat.xor_self, Nat.xor_zero]; omega)]
    rw [Nat.xor_assoc, Nat.xor_self, Nat.xor_zero]
  have hstep : ∀ x : Nat, x < 1073741824 →
      xorshr31 (make_mixedkey (AVal.int (hi31 : Int)) (AVal.int (x : Int))) =
      make_mixedkey (AVal.int (hi31 : Int)) (AVal.int (aFxXorInt (x : Int) ((hi31 / 2 : Nat) : Int))) := by
    intro x hx
    have hxf : inFix61 (x : Int) := inFix61_nat (by omega)
    have hxf2 : inFix61 (aFxXorInt (x : Int) ((hi31 / 2 : Nat) : Int)) :=
      aFxXorInt_inFix61 (x : Int) ((hi31 / 2 : Nat) : Int)
    have hmk_in : make_mixedkey (AVal.int (hi31 : Int)) (AVal.int (x : Int)) =
        AVal.rawStruct 0 "__struct_mixedkey" [AVal.int (hi31 : Int), AVal.int (x : Int)] := by
      unfold make_mixedkey; rw [in64_of_inFix61 h1, in64_of_inFix61 hxf, aGuard_true, aGuard_true]
    have hmk_out : make_mixedkey (AVal.int (hi31 : Int)) (AVal.int (aFxXorInt (x : Int) ((hi31 / 2 : Nat) : Int))) =
        AVal.rawStruct 0 "__struct_mixedkey" [AVal.int (hi31 : Int), AVal.int (aFxXorInt (x : Int) ((hi31 / 2 : Nat) : Int))] := by
      unfold make_mixedkey; rw [in64_of_inFix61 h1, in64_of_inFix61 hxf2, aGuard_true, aGuard_true]
    unfold xorshr31
    rw [hmk_in, isRawStruct2, aGuardTy_true, mixedkey_hi31_raw, mixedkey_lo30_raw]
    dsimp only
    simp only [aFxShr, isFix_of_inFix61 h1, isFix_of_inFix61 hone, Bool.and_self, ↓reduceIte, hshr_eq]
    simp only [aFxXor, isFix_of_inFix61 hxf, isFix_of_inFix61 (inFix61_nat (n := hi31 / 2) (by omega)),
               Bool.and_self, ↓reduceIte]
    rw [hmk_out, isRawStruct2, aGuardTy_true]
  rw [hstep lo30 hlo, hxor_eq, hstep (lo30 ^^^ (hi31 / 2)) hxor_lt, hxor2_eq]

private theorem mul_mod_2p61_nat_exact (hi31 lo30 m2 m1 m0 : Nat)
    (hhi : hi31 < 2147483648) (hlo : lo30 < 1073741824)
    (hm2 : m2 < 2097152) (hm1 : m1 < 1048576) (hm0 : m0 < 1048576) :
    let out := mul_mod_2p61_typed (hi31 : Int) (lo30 : Int) (m2 : Int) (m1 : Int) (m0 : Int)
    let u := mkVal hi31 lo30
    let m := m2 * 1099511627776 + m1 * 1048576 + m0
    let prod := (u * m) % 2305843009213693952
    out.hi31 = ((prod / 1073741824 : Nat) : Int) ∧
    out.lo30 = ((prod % 1073741824 : Nat) : Int) := by
  dsimp only
  unfold mul_mod_2p61_typed
  have ha0 : aFxAndInt (lo30 : Int) 1048575 = ((lo30 % 1048576 : Nat) : Int) := by
    change aFxAndInt (lo30 : Int) ((1048575 : Nat) : Int) = _
    rw [aFxAndInt_nat (by omega) (by omega)]
    exact congrArg Int.ofNat (nat_and_two_pow_sub_one lo30 20)
  have ha1_shr : aFxShrInt (lo30 : Int) 20 = ((lo30 / 1048576 : Nat) : Int) := by
    change aFxShrInt (lo30 : Int) ((20 : Nat) : Int) = _
    simpa using aFxShrInt_nat (a := lo30) (s := 20) (by omega) (by omega)
  have ha1_and : aFxAndInt (hi31 : Int) 1023 = ((hi31 % 1024 : Nat) : Int) := by
    change aFxAndInt (hi31 : Int) ((1023 : Nat) : Int) = _
    rw [aFxAndInt_nat (by omega) (by omega)]
    exact congrArg Int.ofNat (nat_and_two_pow_sub_one hi31 10)
  have ha1_shl : aFxShlInt ((hi31 % 1024 : Nat) : Int) 10 = (((hi31 % 1024) * 1024 : Nat) : Int) := by
    change aFxShlInt ((hi31 % 1024 : Nat) : Int) ((10 : Nat) : Int) = _
    simpa using aFxShlInt_nat (a := hi31 % 1024) (s := 10) (by omega) (by omega) (by omega)
  have ha1_or_nat : ((lo30 / 1048576) ||| ((hi31 % 1024) * 1024)) = (lo30 / 1048576) + (hi31 % 1024) * 1024 :=
    nat_or_disjoint_shift (lo30 / 1048576) (hi31 % 1024) 10 (by omega)
  have ha1 : aFxOrInt ((lo30 / 1048576 : Nat) : Int) (((hi31 % 1024) * 1024 : Nat) : Int) =
      (((lo30 / 1048576) + (hi31 % 1024) * 1024 : Nat) : Int) := by
    rw [aFxOrInt_nat (by omega) (by omega) (by rw [ha1_or_nat]; omega), ha1_or_nat]
  have ha2 : aFxShrInt (hi31 : Int) 10 = ((hi31 / 1024 : Nat) : Int) := by
    change aFxShrInt (hi31 : Int) ((10 : Nat) : Int) = _
    simpa using aFxShrInt_nat (a := hi31) (s := 10) (by omega) (by omega)
  let a0 : Nat := lo30 % 1048576
  let a1 : Nat := lo30 / 1048576 + (hi31 % 1024) * 1024
  let a2 : Nat := hi31 / 1024
  have ha0_lt : a0 < 1048576 := by omega
  have ha1_lt : a1 < 1048576 := by omega
  have ha2_lt : a2 < 2097152 := by omega
  have hp0_lt : a0 * m0 < 1099511627776 := Nat.mul_lt_mul_of_lt_of_lt ha0_lt hm0
  let p0 : Nat := a0 * m0
  let r0 : Nat := p0 % 1048576
  let c0 : Nat := p0 / 1048576
  have ha0m1_lt : a0 * m1 < 1099511627776 := Nat.mul_lt_mul_of_lt_of_lt ha0_lt hm1
  have ha1m0_lt : a1 * m0 < 1099511627776 := Nat.mul_lt_mul_of_lt_of_lt ha1_lt hm0
  let p1 : Nat := c0 + (a0 * m1 + a1 * m0)
  have hp1_lt : p1 < 4000000000000 := by omega
  let r1 : Nat := p1 % 1048576
  let c1 : Nat := p1 / 1048576
  have ha0m2_lt : a0 * m2 < 2199023255552 := Nat.mul_lt_mul_of_lt_of_lt ha0_lt hm2
  have ha1m1_lt : a1 * m1 < 1099511627776 := Nat.mul_lt_mul_of_lt_of_lt ha1_lt hm1
  have ha2m0_lt : a2 * m0 < 2199023255552 := Nat.mul_lt_mul_of_lt_of_lt ha2_lt hm0
  let p2 : Nat := c1 + (a0 * m2 + (a1 * m1 + a2 * m0))
  have hp2_lt : p2 < 8000000000000 := by omega
  have hb60_bit : (((a1 &&& m2) ^^^ (a2 &&& m1)) &&& 1) = (a1 * m2 + a2 * m1) % 2 := by
    rw [nat_and_two_pow_sub_one _ 1, nat_xor_mod2, Nat.add_mod, nat_and_mod2, nat_and_mod2, ← Nat.add_mod]
  let b60 : Nat := (a1 * m2 + a2 * m1) % 2
  let r2 : Nat := (p2 + b60 * 1048576) % 2097152
  have hb60_eval : aFxAndInt (aFxXorInt (aFxAndInt (a1 : Int) (m2 : Int)) (aFxAndInt (a2 : Int) (m1 : Int))) 1 =
      (b60 : Int) := by
    have h1 : (a1 &&& m2) < 1048576 := Nat.lt_of_le_of_lt Nat.and_le_left ha1_lt
    have h2 : (a2 &&& m1) < 1048576 := Nat.lt_of_le_of_lt Nat.and_le_right hm1
    have h3 : ((a1 &&& m2) ^^^ (a2 &&& m1)) < 1048576 := Nat.xor_lt_two_pow (n := 20) h1 h2
    change aFxAndInt _ ((1 : Nat) : Int) = _
    rw [aFxAndInt_nat (by omega) (by omega), aFxAndInt_nat (by omega) (by omega),
        aFxXorInt_nat (by omega) (by omega) (by omega), aFxAndInt_nat (by omega) (by omega)]
    exact congrArg Int.ofNat hb60_bit
  have hshl_b60 : aFxShlInt (b60 : Int) 20 = ((b60 * 1048576 : Nat) : Int) := by
    change aFxShlInt (b60 : Int) ((20 : Nat) : Int) = _
    simpa using aFxShlInt_nat (a := b60) (s := 20) (by omega) (by omega) (by omega)
  have hr2_eval : aFxAndInt (aFxAddInt (p2 : Int) ((b60 * 1048576 : Nat) : Int)) 2097151 = (r2 : Int) := by
    change aFxAndInt _ ((2097151 : Nat) : Int) = _
    rw [aFxAddInt_nat (by omega), aFxAndInt_nat (by omega) (by omega)]
    exact congrArg Int.ofNat (nat_and_two_pow_sub_one (p2 + b60 * 1048576) 21)
  have hout_lo : aFxOrInt (r0 : Int) (aFxShlInt (aFxAndInt (r1 : Int) 1023) 20) =
      ((r0 + (r1 % 1024) * 1048576 : Nat) : Int) := by
    have h1 : aFxAndInt (r1 : Int) 1023 = ((r1 % 1024 : Nat) : Int) := by
      change aFxAndInt (r1 : Int) ((1023 : Nat) : Int) = _
      rw [aFxAndInt_nat (by omega) (by omega)]
      exact congrArg Int.ofNat (nat_and_two_pow_sub_one r1 10)
    have h2 : aFxShlInt ((r1 % 1024 : Nat) : Int) 20 = (((r1 % 1024) * 1048576 : Nat) : Int) := by
      change aFxShlInt _ ((20 : Nat) : Int) = _
      simpa using aFxShlInt_nat (a := r1 % 1024) (s := 20) (by omega) (by omega) (by omega)
    have h3 : (r0 ||| ((r1 % 1024) * 1048576)) = r0 + (r1 % 1024) * 1048576 :=
      nat_or_disjoint_shift r0 (r1 % 1024) 20 (by omega)
    rw [h1, h2, aFxOrInt_nat (by omega) (by omega) (by rw [h3]; omega), h3]
  have hout_hi : aFxOrInt (aFxShrInt (r1 : Int) 10) (aFxShlInt (r2 : Int) 10) =
      ((r1 / 1024 + r2 * 1024 : Nat) : Int) := by
    have h1 : aFxShrInt (r1 : Int) 10 = ((r1 / 1024 : Nat) : Int) := by
      change aFxShrInt (r1 : Int) ((10 : Nat) : Int) = _
      simpa using aFxShrInt_nat (a := r1) (s := 10) (by omega) (by omega)
    have h2 : aFxShlInt (r2 : Int) 10 = ((r2 * 1024 : Nat) : Int) := by
      change aFxShlInt (r2 : Int) ((10 : Nat) : Int) = _
      simpa using aFxShlInt_nat (a := r2) (s := 10) (by omega) (by omega) (by omega)
    have h3 : ((r1 / 1024) ||| (r2 * 1024)) = r1 / 1024 + r2 * 1024 :=
      nat_or_disjoint_shift (r1 / 1024) r2 10 (by omega)
    rw [h1, h2, aFxOrInt_nat (by omega) (by omega) (by rw [h3]; omega), h3]
  have hstep_p0 : aFxMulInt (a0 : Int) (m0 : Int) = (p0 : Int) :=
    aFxMulInt_nat (by omega) (by omega) (by omega)
  have hstep_r0 : aFxAndInt (p0 : Int) 1048575 = (r0 : Int) := by
    change aFxAndInt (p0 : Int) ((1048575 : Nat) : Int) = _
    rw [aFxAndInt_nat (by omega) (by omega)]
    exact congrArg Int.ofNat (nat_and_two_pow_sub_one p0 20)
  have hstep_c0 : aFxShrInt (p0 : Int) 20 = (c0 : Int) := by
    change aFxShrInt (p0 : Int) ((20 : Nat) : Int) = ((p0 / 2 ^ 20 : Nat) : Int)
    exact aFxShrInt_nat (a := p0) (s := 20) (by omega) (by omega)
  have hstep_p1 : aFxAddInt (c0 : Int) (aFxAddInt (aFxMulInt (a0 : Int) (m1 : Int)) (aFxMulInt (a1 : Int) (m0 : Int))) = (p1 : Int) := by
    rw [aFxMulInt_nat (by omega) (by omega) (by omega),
        aFxMulInt_nat (by omega) (by omega) (by omega),
        aFxAddInt_nat (by omega), aFxAddInt_nat (by omega)]
  have hstep_r1 : aFxAndInt (p1 : Int) 1048575 = (r1 : Int) := by
    change aFxAndInt (p1 : Int) ((1048575 : Nat) : Int) = _
    rw [aFxAndInt_nat (by omega) (by omega)]
    exact congrArg Int.ofNat (nat_and_two_pow_sub_one p1 20)
  have hstep_c1 : aFxShrInt (p1 : Int) 20 = (c1 : Int) := by
    change aFxShrInt (p1 : Int) ((20 : Nat) : Int) = ((p1 / 2 ^ 20 : Nat) : Int)
    exact aFxShrInt_nat (a := p1) (s := 20) (by omega) (by omega)
  have hstep_p2 : aFxAddInt (c1 : Int) (aFxAddInt (aFxMulInt (a0 : Int) (m2 : Int))
      (aFxAddInt (aFxMulInt (a1 : Int) (m1 : Int)) (aFxMulInt (a2 : Int) (m0 : Int)))) = (p2 : Int) := by
    rw [aFxMulInt_nat (by omega) (by omega) (by omega),
        aFxMulInt_nat (by omega) (by omega) (by omega),
        aFxMulInt_nat (by omega) (by omega) (by omega),
        aFxAddInt_nat (by omega), aFxAddInt_nat (by omega), aFxAddInt_nat (by omega)]
  have hu_eq : mkVal hi31 lo30 = a0 + a1 * 1048576 + a2 * 1099511627776 := by
    unfold mkVal; omega
  have hprod_eq : (mkVal hi31 lo30 * (m2 * 1099511627776 + m1 * 1048576 + m0)) % 2305843009213693952 =
      r0 + r1 * 1048576 + r2 * 1099511627776 := by
    rw [hu_eq]
    exact mul3_mod_2p61_reduce a0 a1 a2 m0 m1 m2 p0 r0 c0 p1 r1 c1 p2 b60 r2
      rfl rfl rfl rfl rfl rfl rfl rfl rfl
  dsimp only
  rw [ha0, ha1_shr, ha1_and, ha1_shl, ha1, ha2, hstep_p0, hstep_r0, hstep_c0,
      hstep_p1, hstep_r1, hstep_c1, hstep_p2, hb60_eval, hshl_b60, hr2_eval,
      hout_lo, hout_hi, hprod_eq]
  have hr0_lt : r0 < 1048576 := Nat.mod_lt _ (by omega)
  have hdm := div_mod_2p30 r0 r1 r2 hr0_lt
  exact ⟨congrArg Int.ofNat hdm.1.symm, congrArg Int.ofNat hdm.2.symm⟩

/-- 24. Extracted `mul_mod_2p61_typed` stays in `[0, 2^31-1] x [0, 2^30-1]` and computes `(u * m) % 2^61` exactly. -/
theorem mul_mod_2p61_in_range (hi31 lo30 m2 m1 m0 : Nat)
    (hhi : hi31 < 2147483648) (hlo : lo30 < 1073741824)
    (hm2 : m2 < 2097152) (hm1 : m1 < 1048576) (hm0 : m0 < 1048576) :
    let out := mul_mod_2p61_typed (hi31 : Int) (lo30 : Int) (m2 : Int) (m1 : Int) (m0 : Int)
    let prod := (mkVal hi31 lo30 * (m2 * 1099511627776 + m1 * 1048576 + m0)) % 2305843009213693952
    0 ≤ out.hi31 ∧ out.hi31 < 2147483648 ∧
    0 ≤ out.lo30 ∧ out.lo30 < 1073741824 ∧
    out.hi31 * 1073741824 + out.lo30 = (prod : Int) := by
  have he := mul_mod_2p61_nat_exact hi31 lo30 m2 m1 m0 hhi hlo hm2 hm1 hm0
  dsimp only at he ⊢
  rw [he.1, he.2]
  have hlt : (mkVal hi31 lo30 * (m2 * 1099511627776 + m1 * 1048576 + m0)) % 2305843009213693952 <
      2305843009213693952 := Nat.mod_lt _ (by omega)
  refine ⟨by omega, by omega, by omega, by omega, by omega⟩

/-- 25. Shipped `mix-pk` / `unmix-pk` 61-bit multiplier pair `(1484928, 483, 489913)` and
    `(436010, 166212, 834697)` is an exact two-sided bijection under extracted `mul_mod_2p61_typed`. -/
theorem mul_mod_2p61_shipped_bijection (hi31 lo30 : Nat)
    (hhi : hi31 < 2147483648) (hlo : lo30 < 1073741824) :
    let fwd := mul_mod_2p61_typed (hi31 : Int) (lo30 : Int) 1484928 483 489913
    let inv := mul_mod_2p61_typed (hi31 : Int) (lo30 : Int) 436010 166212 834697
    mul_mod_2p61_typed fwd.hi31 fwd.lo30 436010 166212 834697 = Mixedkey.mk (hi31 : Int) (lo30 : Int) ∧
    mul_mod_2p61_typed inv.hi31 inv.lo30 1484928 483 489913 = Mixedkey.mk (hi31 : Int) (lo30 : Int) := by
  have hM : (1484928 * 1099511627776 + 483 * 1048576 + 489913) *
            (436010 * 1099511627776 + 166212 * 1048576 + 834697) % 2305843009213693952 = 1 := by decide
  have hM2 : (436010 * 1099511627776 + 166212 * 1048576 + 834697) *
             (1484928 * 1099511627776 + 483 * 1048576 + 489913) % 2305843009213693952 = 1 := by decide
  have hfwd := mul_mod_2p61_nat_exact hi31 lo30 1484928 483 489913 hhi hlo (by omega) (by omega) (by omega)
  have hinv := mul_mod_2p61_nat_exact hi31 lo30 436010 166212 834697 hhi hlo (by omega) (by omega) (by omega)
  dsimp only at hfwd hinv ⊢
  let u := mkVal hi31 lo30
  have hu_lt : u < 2305843009213693952 := by dsimp only [u, mkVal]; omega
  let mF := 1484928 * 1099511627776 + 483 * 1048576 + 489913
  let mI := 436010 * 1099511627776 + 166212 * 1048576 + 834697
  have h1_lt : (u * mF) % 2305843009213693952 < 2305843009213693952 := Nat.mod_lt _ (by omega)
  have h2_lt : (u * mI) % 2305843009213693952 < 2305843009213693952 := Nat.mod_lt _ (by omega)
  have hback1 := mul_mod_2p61_nat_exact
    ((u * mF) % 2305843009213693952 / 1073741824)
    ((u * mF) % 2305843009213693952 % 1073741824)
    436010 166212 834697 (by omega) (by omega) (by omega) (by omega) (by omega)
  have hback2 := mul_mod_2p61_nat_exact
    ((u * mI) % 2305843009213693952 / 1073741824)
    ((u * mI) % 2305843009213693952 % 1073741824)
    1484928 483 489913 (by omega) (by omega) (by omega) (by omega) (by omega)
  dsimp only at hback1 hback2
  have hre1 : mkVal ((u * mF) % 2305843009213693952 / 1073741824)
                    ((u * mF) % 2305843009213693952 % 1073741824) =
              (u * mF) % 2305843009213693952 := by unfold mkVal; omega
  have hre2 : mkVal ((u * mI) % 2305843009213693952 / 1073741824)
                    ((u * mI) % 2305843009213693952 % 1073741824) =
              (u * mI) % 2305843009213693952 := by unfold mkVal; omega
  have hcancel1 : ((u * mF) % 2305843009213693952 * mI) % 2305843009213693952 = u :=
    mod_mul_cancel u mF mI hu_lt hM
  have hcancel2 : ((u * mI) % 2305843009213693952 * mF) % 2305843009213693952 = u :=
    mod_mul_cancel u mI mF hu_lt hM2
  rw [hre1, hcancel1] at hback1
  rw [hre2, hcancel2] at hback2
  have hh : u / 1073741824 = hi31 := mkVal_div hi31 lo30 hlo
  have hl : u % 1073741824 = lo30 := mkVal_mod hi31 lo30 hlo
  have hfwd' : (mul_mod_2p61_typed (hi31 : Int) (lo30 : Int) 1484928 483 489913).hi31 =
      (((u * mF) % 2305843009213693952 / 1073741824 : Nat) : Int) ∧
      (mul_mod_2p61_typed (hi31 : Int) (lo30 : Int) 1484928 483 489913).lo30 =
      (((u * mF) % 2305843009213693952 % 1073741824 : Nat) : Int) := hfwd
  have hinv' : (mul_mod_2p61_typed (hi31 : Int) (lo30 : Int) 436010 166212 834697).hi31 =
      (((u * mI) % 2305843009213693952 / 1073741824 : Nat) : Int) ∧
      (mul_mod_2p61_typed (hi31 : Int) (lo30 : Int) 436010 166212 834697).lo30 =
      (((u * mI) % 2305843009213693952 % 1073741824 : Nat) : Int) := hinv
  have hback1' : (mul_mod_2p61_typed (((u * mF) % 2305843009213693952 / 1073741824 : Nat) : Int)
                                     (((u * mF) % 2305843009213693952 % 1073741824 : Nat) : Int)
                                     436010 166212 834697).hi31 = ((u / 1073741824 : Nat) : Int) ∧
                 (mul_mod_2p61_typed (((u * mF) % 2305843009213693952 / 1073741824 : Nat) : Int)
                                     (((u * mF) % 2305843009213693952 % 1073741824 : Nat) : Int)
                                     436010 166212 834697).lo30 = ((u % 1073741824 : Nat) : Int) := hback1
  have hback2' : (mul_mod_2p61_typed (((u * mI) % 2305843009213693952 / 1073741824 : Nat) : Int)
                                     (((u * mI) % 2305843009213693952 % 1073741824 : Nat) : Int)
                                     1484928 483 489913).hi31 = ((u / 1073741824 : Nat) : Int) ∧
                 (mul_mod_2p61_typed (((u * mI) % 2305843009213693952 / 1073741824 : Nat) : Int)
                                     (((u * mI) % 2305843009213693952 % 1073741824 : Nat) : Int)
                                     1484928 483 489913).lo30 = ((u % 1073741824 : Nat) : Int) := hback2
  constructor
  · rw [hfwd'.1, hfwd'.2]
    cases hres : mul_mod_2p61_typed (((u * mF) % 2305843009213693952 / 1073741824 : Nat) : Int)
                                    (((u * mF) % 2305843009213693952 % 1073741824 : Nat) : Int)
                                    436010 166212 834697 with
    | mk h l =>
      rw [hres] at hback1'
      dsimp only at hback1'
      simp only [Mixedkey.mk.injEq]
      exact ⟨by rw [hback1'.1, hh], by rw [hback1'.2, hl]⟩
  · rw [hinv'.1, hinv'.2]
    cases hres : mul_mod_2p61_typed (((u * mI) % 2305843009213693952 / 1073741824 : Nat) : Int)
                                    (((u * mI) % 2305843009213693952 % 1073741824 : Nat) : Int)
                                    1484928 483 489913 with
    | mk h l =>
      rw [hres] at hback2'
      dsimp only at hback2'
      simp only [Mixedkey.mk.injEq]
      exact ⟨by rw [hback2'.1, hh], by rw [hback2'.2, hl]⟩

/-- 26. Extracted `mixedkey_cmp_typed` is a strict total order on `inFix61` mixed keys. -/
theorem mixedkey_cmp_strict_total_order (a b c : Mixedkey)
    (hah : inFix61 a.hi31) (hal : inFix61 a.lo30)
    (hbh : inFix61 b.hi31) (hbl : inFix61 b.lo30)
    (hch : inFix61 c.hi31) (hcl : inFix61 c.lo30) :
    (mixedkey_cmp_typed a b = 0 ↔ a = b) ∧
    mixedkey_cmp_typed a b = -mixedkey_cmp_typed b a ∧
    (mixedkey_cmp_typed a b < 0 → mixedkey_cmp_typed b c < 0 → mixedkey_cmp_typed a c < 0) := by
  have ht := cmp_pair_total_order a.hi31 a.lo30 b.hi31 b.lo30 c.hi31 c.lo30 hah hal hbh hbl hch hcl
  refine ⟨?_, ht.2.2.1, ht.2.2.2⟩
  cases a with | mk ah al =>
  cases b with | mk bh bl =>
  have h2 := ht.2.1
  dsimp only [mixedkey_cmp_typed] at h2 ⊢
  rw [h2]; simp [Mixedkey.mk.injEq]

-- ===========================================================================
-- Section 6: ADML Log Codec & ADMQ/ADMR Protocol (`log.aln`, `proto.aln`)
-- ===========================================================================

/-- 27. Extracted ADML v1 header, overhead, frame, and log size bounds are well-formed. -/
theorem adml_constants_well_formed :
    adml_version_typed = 1 ∧
    adml_header_bytes_typed = 36 ∧
    adml_frame_overhead_typed = 24 ∧
    adml_max_frame_bytes_typed = 3670016 ∧
    adml_max_log_bytes_typed = 16777216 ∧
    adml_header_bytes_typed + adml_max_frame_bytes_typed < adml_max_log_bytes_typed := by
  decide

/-- 28. Extracted `adml_op_valid_p_typed` characterizes opcodes `1..5` and agrees with `AVal`. -/
theorem adml_op_valid_p_iff (op : Int) (hop : inFix61 op) :
    (adml_op_valid_p_typed op = true ↔ 1 ≤ op ∧ op ≤ 5) ∧
    aTruth (adml_op_valid_p (AVal.int op)) = adml_op_valid_p_typed op := by
  have h1 : inFix61 1 := by unfold inFix61 aFxHalf; omega
  have h5 : inFix61 5 := by unfold inFix61 aFxHalf; omega
  constructor
  · unfold adml_op_valid_p_typed adml_op_write_typed adml_op_checkpoint_marker_typed
    rw [aFxWrap_eq_self hop, aFxWrap_eq_self h1, aFxWrap_eq_self h5]
    split <;> simp <;> omega
  · unfold adml_op_valid_p adml_op_valid_p_typed adml_op_write adml_op_write_typed
           adml_op_checkpoint_marker adml_op_checkpoint_marker_typed
    rw [in61_of_inFix61 hop, aRet61_eq_self h1, aRet61_eq_self h5, aGuard_true,
        aFxWrap_eq_self hop, aFxWrap_eq_self h1, aFxWrap_eq_self h5]
    simp only [aFxGe, aFxLe, isFix_of_inFix61 hop, isFix_of_inFix61 h1, isFix_of_inFix61 h5,
               Bool.and_self, ↓reduceIte, aBool]
    by_cases hge : op ≥ 1
    · simp only [hge, ↓reduceIte, ↓reduceDIte, aTruth, aTrue]
      by_cases hle : op ≤ 5 <;> simp [hle, aTruth, aTrue]
    · simp [hge, aTruth]

/-- 29. Extracted ADMQ/ADMR v1 message, depth, heap, total, and wasm32 caps are well-formed. -/
theorem admp_constants_well_formed :
    admp_version_typed = 1 ∧
    admp_header_bytes_typed = 16 ∧
    admp_min_bytes_typed = 21 ∧
    admq_max_bytes_typed = 16777216 ∧
    admr_max_bytes_typed = 4194304 ∧
    admp_max_depth_typed = 8 ∧
    admp_max_list_items_typed = 65536 ∧
    admp_value_charge_typed = 64 ∧
    admp_slot_charge_typed = 32 ∧
    admp_max_heap_bytes_typed = 25165824 ∧
    admp_max_total_bytes_typed = 35651584 ∧
    admp_wasm_total_cap_typed = 12582912 ∧
    admq_max_bytes_typed + admp_value_charge_typed ≤ admp_max_total_bytes_typed := by
  decide

/-- 30. Extracted `admq_wasm_budget_typed` enforces `0 <= res <= caller_budget`, `raw_len + res <= 12 MiB`,
    rejects negative/oversized inputs with `0`, and bridges to `AVal` `admq_wasm_budget`. -/
theorem admq_wasm_budget_sound (raw_len caller_budget : Int)
    (hr : inFix61 raw_len) (hb : inFix61 caller_budget)
    (hsub : inFix61 (admp_wasm_total_cap_typed - raw_len)) :
    let res := admq_wasm_budget_typed raw_len caller_budget
    0 ≤ res ∧
    res ≤ admp_wasm_total_cap_typed ∧
    ((raw_len < 0 ∨ caller_budget < 0 ∨ raw_len ≥ admp_wasm_total_cap_typed) → res = 0) ∧
    (0 ≤ raw_len → raw_len ≤ admp_wasm_total_cap_typed → raw_len + res ≤ admp_wasm_total_cap_typed) ∧
    (0 ≤ caller_budget → res ≤ caller_budget) ∧
    admq_wasm_budget (AVal.int raw_len) (AVal.int caller_budget) = AVal.int res := by
  have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
  have hcap : inFix61 12582912 := by unfold inFix61 aFxHalf; omega
  have hsub' : inFix61 (12582912 - raw_len) := hsub
  have hsub_eq : aFxSubInt admp_wasm_total_cap_typed raw_len = 12582912 - raw_len := by
    unfold aFxSubInt admp_wasm_total_cap_typed
    rw [aFxWrap_eq_self hcap, aFxWrap_eq_self hr, aFxWrap_eq_self hsub']
  dsimp only
  have hres_eq : admq_wasm_budget_typed raw_len caller_budget =
      if raw_len < 0 ∨ caller_budget < 0 then 0
      else if 12582912 - raw_len < 0 then 0
      else if caller_budget < 12582912 - raw_len then caller_budget
      else 12582912 - raw_len := by
    unfold admq_wasm_budget_typed
    rw [aFxWrap_eq_self hr, aFxWrap_eq_self hb, aFxWrap_eq_self h0, hsub_eq]
    by_cases hneg : raw_len < 0 ∨ caller_budget < 0
    · rcases hneg with h | h <;> simp [h]
    · have hr0 : ¬ raw_len < 0 := fun h => hneg (Or.inl h)
      have hb0 : ¬ caller_budget < 0 := fun h => hneg (Or.inr h)
      simp only [hr0, hb0, decide_false, Bool.or_self, ↓reduceDIte, ↓reduceIte, or_self]
      rw [aFxWrap_eq_self hsub']
      by_cases hrem : 12582912 - raw_len < 0
      · simp only [hrem, ↓reduceDIte, ↓reduceIte]
        rw [aFxWrap_eq_self h0]
        simp only [hb0, decide_false, Bool.false_eq_true, ↓reduceDIte]
      · simp only [hrem, ↓reduceDIte, ↓reduceIte]
        rw [aFxWrap_eq_self hsub']
        by_cases hc : caller_budget < 12582912 - raw_len <;> simp [hc]
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · rw [hres_eq]
    by_cases c1 : raw_len < 0 ∨ caller_budget < 0
    · simp [c1]
    · by_cases c2 : 12582912 - raw_len < 0
      · simp [c1, c2]
      · by_cases c3 : caller_budget < 12582912 - raw_len <;> simp [c1, c2, c3] <;> omega
  · rw [hres_eq]; unfold admp_wasm_total_cap_typed
    by_cases c1 : raw_len < 0 ∨ caller_budget < 0
    · simp [c1]
    · by_cases c2 : 12582912 - raw_len < 0
      · simp [c1, c2]
      · by_cases c3 : caller_budget < 12582912 - raw_len <;> simp [c1, c2, c3] <;> omega
  · intro h; rw [hres_eq]; unfold admp_wasm_total_cap_typed at h
    by_cases c1 : raw_len < 0 ∨ caller_budget < 0
    · simp [c1]
    · by_cases c2 : 12582912 - raw_len < 0
      · simp [c1, c2]
      · by_cases c3 : caller_budget < 12582912 - raw_len <;> simp [c1, c2, c3] <;> omega
  · intro h1 h2; rw [hres_eq]; unfold admp_wasm_total_cap_typed at *
    by_cases c1 : raw_len < 0 ∨ caller_budget < 0
    · simp [c1]; omega
    · by_cases c2 : 12582912 - raw_len < 0
      · simp [c1, c2]; omega
      · by_cases c3 : caller_budget < 12582912 - raw_len <;> simp [c1, c2, c3] <;> omega
  · intro h1; rw [hres_eq]
    by_cases c1 : raw_len < 0 ∨ caller_budget < 0
    · simp [c1]; omega
    · by_cases c2 : 12582912 - raw_len < 0
      · simp [c1, c2]; omega
      · by_cases c3 : caller_budget < 12582912 - raw_len <;> simp [c1, c2, c3] <;> omega
  · rw [hres_eq]
    unfold admq_wasm_budget admp_wasm_total_cap
    rw [in61_of_inFix61 hr, in61_of_inFix61 hb, aRet61_eq_self hcap, aGuard_true, aGuard_true]
    simp only [aFxLt, aFxSub, isFix_of_inFix61 hr, isFix_of_inFix61 hb, isFix_of_inFix61 h0,
               isFix_of_inFix61 hcap, Bool.and_self, ↓reduceIte, aBool]
    have hsub_val : aFxSubInt 12582912 raw_len = 12582912 - raw_len := hsub_eq
    rw [hsub_val]
    by_cases hrn : raw_len < 0
    · simp [hrn, aTruth, aTrue, aRet61_eq_self h0]
    · by_cases hbn : caller_budget < 0
      · simp [hrn, hbn, aTruth, aTrue, aRet61_eq_self h0]
      · simp only [hrn, hbn, decide_false, Bool.false_eq_true, ↓reduceIte, aTruth, or_self]
        by_cases hrem : 12582912 - raw_len < 0
        · simp only [hrem, decide_true, decide_false, isFix_of_inFix61 hsub', isFix_of_inFix61 hb,
                     isFix_of_inFix61 h0, Bool.and_self, Bool.false_eq_true, ↓reduceIte, aTruth, aTrue,
                     aFxLt, aBool, hbn, aRet61_eq_self h0]
        · simp only [hrem, decide_false, isFix_of_inFix61 hsub', isFix_of_inFix61 hb,
                     isFix_of_inFix61 h0, Bool.and_self, Bool.false_eq_true, ↓reduceIte, aTruth,
                     aFxLt, aBool]
          by_cases hcmp : caller_budget < 12582912 - raw_len
          · simp only [hcmp, decide_true, ↓reduceIte, aTruth, aTrue, aRet61_eq_self hb]
          · simp only [hcmp, decide_false, Bool.false_eq_true, ↓reduceIte, aTruth, aRet61_eq_self hsub']

/-- 31. Extracted `admq_op_valid_p_typed` characterizes the exact 5 opcode bands and rejects every gap. -/
theorem admq_op_valid_p_iff (op : Int) (hop : inFix61 op) :
    (admq_op_valid_p_typed op = true ↔
      (1 ≤ op ∧ op ≤ 10) ∨ (16 ≤ op ∧ op ≤ 21) ∨ (32 ≤ op ∧ op ≤ 34) ∨
      (48 ≤ op ∧ op ≤ 52) ∨ (64 ≤ op ∧ op ≤ 72)) ∧
    admq_op_valid_p_typed 0 = false ∧ admq_op_valid_p_typed 11 = false ∧
    admq_op_valid_p_typed 22 = false ∧ admq_op_valid_p_typed 35 = false ∧
    admq_op_valid_p_typed 53 = false ∧ admq_op_valid_p_typed 73 = false := by
  refine ⟨?_, by decide, by decide, by decide, by decide, by decide, by decide⟩
  have w1 : aFxWrap 1 = 1 := rfl
  have w10 : aFxWrap 10 = 10 := rfl
  have w16 : aFxWrap 16 = 16 := rfl
  have w21 : aFxWrap 21 = 21 := rfl
  have w32 : aFxWrap 32 = 32 := rfl
  have w34 : aFxWrap 34 = 34 := rfl
  have w48 : aFxWrap 48 = 48 := rfl
  have w52 : aFxWrap 52 = 52 := rfl
  have w64 : aFxWrap 64 = 64 := rfl
  have w72 : aFxWrap 72 = 72 := rfl
  unfold admq_op_valid_p_typed
  rw [aFxWrap_eq_self hop, w1, w10, w16, w21, w32, w34, w48, w52, w64, w72]
  simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  omega

/-- 32. Extracted `admr_status_valid_p_typed` characterizes `[0, 65535]` exactly on `inFix61`. -/
theorem admr_status_valid_p_iff (status : Int) (hs : inFix61 status) :
    (admr_status_valid_p_typed status = true ↔ 0 ≤ status ∧ status < 65536) ∧
    admr_status_valid_p_typed (-1) = false ∧
    admr_status_valid_p_typed 0 = true ∧
    admr_status_valid_p_typed 65535 = true ∧
    admr_status_valid_p_typed 65536 = false := by
  refine ⟨?_, by decide, by decide, by decide, by decide⟩
  have w0 : aFxWrap 0 = 0 := rfl
  have w65536 : aFxWrap 65536 = 65536 := rfl
  unfold admr_status_valid_p_typed
  rw [aFxWrap_eq_self hs, w0, w65536]
  simp only [Bool.and_eq_true, decide_eq_true_eq]

-- ===========================================================================
-- Section 7: Admission, Checkpoint Net-Gain & Sync/Fpt Bounds (`admit`, `sync`, `sync_tree`)
-- ===========================================================================

/-- 33. Extracted admission caps match ADML frame cap, preserve 4 spare recovery logs (`12 < 16`),
    and reserve manifest slot overhead inside rotation overhead. -/
theorem admit_constants_well_formed :
    admit_max_frame_bytes_typed = adml_max_frame_bytes_typed ∧
    admit_max_staged_txns_typed = 64 ∧
    admit_max_staged_bytes_typed = 4194304 ∧
    admit_normal_max_frame_typed = 262144 ∧
    admit_normal_window_bytes_typed = 1048576 ∧
    admit_normal_window_txns_typed = 256 ∧
    admit_log_rotate_bytes_typed = 8388608 ∧
    admit_log_hard_bytes_typed = 16777216 ∧
    admit_max_op_logs_typed = 12 ∧
    admit_max_total_logs_typed = 16 ∧
    admit_max_op_logs_typed + 4 = admit_max_total_logs_typed ∧
    admit_max_segs_typed = 448 ∧
    admit_max_table_rows_typed = 2147483647 ∧
    admit_search_delta_docs_typed = 4096 ∧
    admit_search_delta_bytes_typed = 4194304 ∧
    admit_manifest_slot_bytes_typed = 65536 ∧
    admit_rotation_overhead_typed = 69632 ∧
    admit_manifest_slot_bytes_typed < admit_rotation_overhead_typed := by
  decide

/-- 34. Extracted `fresh_ckpt_net_gain_typed` is non-negative, positive iff checkpoint fits and
    reclaims more than it writes, equals `gross_drop - ckpt_sz` when positive, and bridges to `AVal`. -/
theorem fresh_ckpt_net_gain_sound (ckpt_sz avail_post gross_drop : Int)
    (hc0 : 0 ≤ ckpt_sz) (hc : inFix61 ckpt_sz)
    (ha : inFix61 avail_post)
    (hg0 : 0 ≤ gross_drop) (hg : inFix61 gross_drop) :
    let gain := fresh_ckpt_net_gain_typed ckpt_sz avail_post gross_drop
    0 ≤ gain ∧
    (gain > 0 ↔ ckpt_sz ≤ avail_post ∧ ckpt_sz < gross_drop) ∧
    (ckpt_sz ≤ avail_post → ckpt_sz < gross_drop → gain = gross_drop - ckpt_sz) ∧
    fresh_ckpt_net_gain (AVal.int ckpt_sz) (AVal.int avail_post) (AVal.int gross_drop) = AVal.int gain := by
  have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
  have hdiff_fix : ckpt_sz < gross_drop → inFix61 (gross_drop - ckpt_sz) := fun hlt => by
    unfold inFix61 aFxHalf at *; omega
  dsimp only
  have hgain_eq : fresh_ckpt_net_gain_typed ckpt_sz avail_post gross_drop =
      if ckpt_sz ≤ avail_post ∧ ckpt_sz < gross_drop then gross_drop - ckpt_sz else 0 := by
    unfold fresh_ckpt_net_gain_typed aFxSubInt
    rw [aFxWrap_eq_self hc, aFxWrap_eq_self ha, aFxWrap_eq_self hg]
    by_cases h1 : ckpt_sz ≤ avail_post
    · by_cases h2 : ckpt_sz < gross_drop
      · have hgt : gross_drop > ckpt_sz := h2
        rw [aFxWrap_eq_self (hdiff_fix h2)]
        simp [h1, h2, hgt]
      · have hngt : ¬ gross_drop > ckpt_sz := h2
        simp [h1, h2, hngt]
    · simp [h1]
  refine ⟨?_, ?_, ?_, ?_⟩
  · rw [hgain_eq]; by_cases h : ckpt_sz ≤ avail_post ∧ ckpt_sz < gross_drop <;> simp [h] <;> omega
  · rw [hgain_eq]; by_cases h : ckpt_sz ≤ avail_post ∧ ckpt_sz < gross_drop <;> simp [h] <;> omega
  · intro h1 h2; rw [hgain_eq]; simp [h1, h2]
  · rw [hgain_eq]
    unfold fresh_ckpt_net_gain
    rw [in61_of_inFix61 hc, in61_of_inFix61 ha, in61_of_inFix61 hg, aGuard_true, aGuard_true, aGuard_true]
    simp only [aFxLe, aFxGt, aFxSub, isFix_of_inFix61 hc, isFix_of_inFix61 ha, isFix_of_inFix61 hg,
               Bool.and_self, ↓reduceIte, aBool]
    by_cases h1 : ckpt_sz ≤ avail_post
    · simp only [h1, ↓reduceIte, aTruth, aTrue]
      by_cases h2 : ckpt_sz < gross_drop
      · have hgt : gross_drop > ckpt_sz := h2
        have hsub : aFxSubInt gross_drop ckpt_sz = gross_drop - ckpt_sz := by
          unfold aFxSubInt
          rw [aFxWrap_eq_self hg, aFxWrap_eq_self hc, aFxWrap_eq_self (hdiff_fix h2)]
        simp only [h1, h2, hgt, decide_true, and_self, ↓reduceIte, aTruth, aTrue, hsub, aRet61_eq_self (hdiff_fix h2)]
      · have hngt : ¬ gross_drop > ckpt_sz := h2
        simp [h2, hngt, aTruth, aRet61_eq_self h0]
    · simp [h1, aTruth, aRet61_eq_self h0]

/-- 35. Extracted sync protocol and fingerprint-tree bounds match section 9.6 invariants (`FPT_LEAF_MAX = 64 = SYNC_MAX_SLICE_KEYS`, `FPT_MERGE_MAX = 32 < 64`, `FPT_MAX_DEPTH = 16`, `SYNC_MAX_FP_KEYS = 4096`). -/
theorem sync_and_fpt_bounds_well_formed :
    sync_proto_version_typed = 1 ∧
    sync_max_tables_typed = 256 ∧
    sync_max_batch_items_typed = 16 ∧
    sync_max_slice_keys_typed = 64 ∧
    sync_max_slice_keys_typed = fpt_leaf_max_typed ∧
    fpt_merge_max_typed = 32 ∧
    fpt_merge_max_typed < fpt_leaf_max_typed ∧
    fpt_max_depth_typed = 16 ∧
    sync_max_msg_rows_typed = 10000 ∧
    sync_max_row_bytes_typed = 2621440 ∧
    sync_max_fp_keys_typed = 4096 ∧
    sync_max_passes_typed = 4 := by
  decide

end DbMobileExtractedProof

-- ===========================================================================
-- Axiom audits (100% of public theorems; Init-only, 0 sorry, 0 custom axioms)
-- ===========================================================================

#print axioms DbMobileExtractedProof.dbm_scalar_constants_exact
#print axioms DbMobileExtractedProof.dbm_u60_valid_p_iff
#print axioms DbMobileExtractedProof.dbm_u60_valid_p_aval_bridge
#print axioms DbMobileExtractedProof.dbm_u60_boundary_edges
#print axioms DbMobileExtractedProof.hlc_constants_exact
#print axioms DbMobileExtractedProof.hlc_valid_p_iff
#print axioms DbMobileExtractedProof.hlc_valid_boundaries
#print axioms DbMobileExtractedProof.cmp_pair_total_order
#print axioms DbMobileExtractedProof.hlc_cmp_strict_total_order
#print axioms DbMobileExtractedProof.regver_bottom_p_iff
#print axioms DbMobileExtractedProof.regver_cmp_strict_total_order
#print axioms DbMobileExtractedProof.liveness_rank_exact
#print axioms DbMobileExtractedProof.live_reg_join_comm
#print axioms DbMobileExtractedProof.live_reg_join_idem
#print axioms DbMobileExtractedProof.live_reg_join_assoc
#print axioms DbMobileExtractedProof.live_reg_join_delete_dominant
#print axioms DbMobileExtractedProof.live_reg_join_bottom_ident
#print axioms DbMobileExtractedProof.digest_xor_comm
#print axioms DbMobileExtractedProof.digest_xor_assoc
#print axioms DbMobileExtractedProof.digest_xor_self_zero
#print axioms DbMobileExtractedProof.digest_xor_zero_ident
#print axioms DbMobileExtractedProof.digest_eq_iff
#print axioms DbMobileExtractedProof.xorshr31_involutive
#print axioms DbMobileExtractedProof.mul_mod_2p61_in_range
#print axioms DbMobileExtractedProof.mul_mod_2p61_shipped_bijection
#print axioms DbMobileExtractedProof.mixedkey_cmp_strict_total_order
#print axioms DbMobileExtractedProof.adml_constants_well_formed
#print axioms DbMobileExtractedProof.adml_op_valid_p_iff
#print axioms DbMobileExtractedProof.admp_constants_well_formed
#print axioms DbMobileExtractedProof.admq_wasm_budget_sound
#print axioms DbMobileExtractedProof.admq_op_valid_p_iff
#print axioms DbMobileExtractedProof.admr_status_valid_p_iff
#print axioms DbMobileExtractedProof.admit_constants_well_formed
#print axioms DbMobileExtractedProof.fresh_ckpt_net_gain_sound
#print axioms DbMobileExtractedProof.sync_and_fpt_bounds_well_formed
