-- @alien-proof: proof-of-extracted
-- @alien-extraction-check: bench/verify/bound/check-bound-extraction.aln
/- Capability tests of the compiler's IR verifier, proved over the shipped code (src/air/xa_air.aln).

   The verifier runs `xa-air-cap-allowed-p` on every runtime call, builtin and capability attribute of a function
   against the function's granted mask, for sandboxed JIT code as for programs, and `xa-air-v-cap-minus` on closures.

   Limits: these are the mask tests. tests/air/air_selftest.aln runs both over all 2^22 pairs of masks and checks that
   the verifier refuses a missing capability that is requested by name, as a list, as a mask, through a callee or by a
   closure.
   Three more calls of the test, for a function whose own capabilities are not a mask, are not reached: the AIR parser
   and the compiler always store a mask. The theorems do not show that the verifier visits every instruction or that a
   builtin's required mask is right, and they do not cover `rt_w1s_chk_cap`, the runtime's own check, which is written
   as AIR routines that alien-lean cannot extract. Two more copies of the rule are not covered: `xa-cap-allowed-p`
   (src/comp/xa_comp_traits_prepass.aln), which checks capability names in source code, and the interpreter's
   tools/eval/xa_eval_caps.aln.
-/

-- BEGIN EXTRACTED BOUND
-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace CapabilityMaskProofs

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

/-- Alien type: (req : AVal) -> (allowed : AVal) -> Bool -/
def xa_air_cap_allowed_p (__xal_var_req : AVal) (__xal_var_allowed : AVal) : AVal :=
  (if aTruth (let __xal_or := (aNot (aNumP __xal_var_req)); if aTruth __xal_or then __xal_or else (let __xal_or := (aNot (aNumP __xal_var_allowed)); if aTruth __xal_or then __xal_or else (let __xal_or := (aLt __xal_var_req (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aGt __xal_var_req (AVal.int 2047)); if aTruth __xal_or then __xal_or else (let __xal_or := (aLt __xal_var_allowed (AVal.int 0)); if aTruth __xal_or then __xal_or else (aGt __xal_var_allowed (AVal.int 2047))))))) then AVal.nil else (let __xal_var_eff := (if aTruth (aNot (aEqual (aFxAnd __xal_var_allowed (AVal.int 4)) (AVal.int 0))) then (aFxOr __xal_var_allowed (AVal.int 2)) else __xal_var_allowed); (aEqual (aFxAnd __xal_var_req __xal_var_eff) __xal_var_req)))

def xa_air_v_cap_minus (__xal_var_req : AVal) (__xal_var_allowed : AVal) : AVal :=
  (aFxSub __xal_var_req (aFxAnd __xal_var_req (if aTruth (aFxEq (aFxAnd __xal_var_allowed (AVal.int 4)) (AVal.int 0)) then __xal_var_allowed else (aFxOr __xal_var_allowed (AVal.int 2)))))

def xa_air_v_cap_minus_int (__xal_var_req : Int) (__xal_var_allowed : Int) : Int :=
  (aFxSubInt __xal_var_req (aFxAndInt __xal_var_req (if (aFxWrap (aFxAndInt __xal_var_allowed 4)) = (aFxWrap 0) then __xal_var_allowed else (aFxOrInt __xal_var_allowed 2))))

namespace AlienNative

-- [alien-lean --typed] omitted CapabilityMaskProofs.AlienNative.xa_air_cap_allowed_p: unsupported parameter or return type
-- [alien-lean --typed] omitted CapabilityMaskProofs.AlienNative.xa_air_v_cap_minus: generic/variadic/untyped signature
end AlienNative

end CapabilityMaskProofs
-- END EXTRACTED BOUND

namespace CapabilityMaskProofs

open AlienPrelude

set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

/-- A value of an `i64` parameter: a 61-bit fixnum. -/
def fix (n : Int) : Prop := -aFxHalf <= n /\ n < aFxHalf

variable [AValModel]

/-- A fixnum is its own wrap. -/
private theorem wr {n : Int} (h : fix n) : aFxWrap n = n := aFxWrap_of_bounds h.1 h.2

private theorem isf {n : Int} (h : fix n) : aIsFix n = true := by
  simp only [aIsFix, decide_eq_true_eq]; exact And.intro h.1 h.2

private theorem lit {n : Int} (h : -9 <= n /\ n <= 9) : fix n := by unfold fix aFxHalf; omega

private theorem eqv {a b : Int} (ha : fix a) (hb : fix b) :
    aFxEq (AVal.int a) (AVal.int b) = aBool (decide (a = b)) := by
  simp only [aFxEq, isf ha, isf hb, Bool.and_self, reduceIte]

private theorem tb (b : Bool) : aTruth (aBool b) = b := by cases b <;> rfl

/-- A capability mask: the 11 bits io, fs-ro, fs-rw, net, exec, actors, jit, try, dyn, ffi and trace. -/
def mask (n : Int) : Prop := 0 <= n /\ n <= 2047

private theorem mfix {n : Int} (h : mask n) : fix n := by unfold mask at h; unfold fix aFxHalf; omega

private theorem mnat {n : Int} (h : mask n) : (Int.emod n aFxModVal).toNat = n.toNat := by
  unfold mask at h
  have e : Int.emod n aFxModVal = n := Int.emod_eq_of_lt h.1 (by unfold aFxModVal; omega)
  rw [e]

private theorem and_le (a b : Nat) : a &&& b <= a := Nat.and_le_left

/-- `fxand` of two masks is bitwise and of the naturals. -/
private theorem andv {a b : Int} (ha : mask a) (hb : mask b) :
    aFxAnd (AVal.int a) (AVal.int b) = AVal.int (Int.ofNat (a.toNat &&& b.toNat)) := by
  have hl := and_le a.toNat b.toNat
  have hf : fix (Int.ofNat (a.toNat &&& b.toNat)) := by
    unfold mask at ha; unfold fix aFxHalf; simp only [Int.ofNat_eq_natCast]; omega
  simp only [aFxAnd, isf (mfix ha), isf (mfix hb), Bool.and_self, reduceIte, aFxAndInt, mnat ha, mnat hb, wr hf]

/-- `fxor` of two masks is bitwise or, and again a mask. -/
private theorem or_lt {a b : Nat} (ha : a <= 2047) (hb : b <= 2047) : a ||| b <= 2047 := by
  have h : a ||| b < 2 ^ 11 := Nat.or_lt_two_pow (by omega) (by omega)
  omega

private theorem orv {a b : Int} (ha : mask a) (hb : mask b) :
    aFxOr (AVal.int a) (AVal.int b) = AVal.int (Int.ofNat (a.toNat ||| b.toNat)) := by
  have hl : a.toNat ||| b.toNat <= 2047 := or_lt (by unfold mask at ha; omega) (by unfold mask at hb; omega)
  have hf : fix (Int.ofNat (a.toNat ||| b.toNat)) := by
    unfold fix aFxHalf; simp only [Int.ofNat_eq_natCast]; omega
  simp only [aFxOr, isf (mfix ha), isf (mfix hb), Bool.and_self, reduceIte, aFxOrInt, mnat ha, mnat hb, wr hf]

/-- The granted mask with read-only file access added when read-write access is granted. -/
def granted (a : Int) : Nat := if a.toNat.testBit 2 then a.toNat ||| 2 else a.toNat

private theorem granted_le {a : Int} (h : mask a) : granted a <= 2047 := by
  unfold granted; unfold mask at h
  split
  . exact or_lt (by omega) (by omega)
  . omega

private theorem bit2 (n : Nat) : (n &&& 4 = 0) <-> n.testBit 2 = false := by
  have t : forall i, Nat.testBit 4 i = decide (2 = i) := fun i => Nat.testBit_two_pow (n := 2)
  constructor
  . intro h
    have k := congrArg (fun x => x.testBit 2) h
    simpa [Nat.testBit_and, t] using k
  . intro h
    apply Nat.eq_of_testBit_eq
    intro i
    rw [Nat.testBit_and, t, Nat.zero_testBit]
    by_cases c : 2 = i
    . rw [<- c, h]; rfl
    . rw [decide_eq_false c, Bool.and_false]

-- BEGIN SUPPORT
/-- The rights the shipped code derives from a granted mask. -/
private theorem eff_val {a : Int} (h : mask a) :
    (if aTruth (aNot (aEqual (aFxAnd (AVal.int a) (AVal.int 4)) (AVal.int 0))) then aFxOr (AVal.int a) (AVal.int 2)
      else AVal.int a) = AVal.int (Int.ofNat (granted a)) := by
  have m4 : mask 4 := by unfold mask; omega
  have m2 : mask 2 := by unfold mask; omega
  have ha : Int.ofNat a.toNat = a := Int.toNat_of_nonneg h.1
  rw [andv h m4, orv h m2]
  unfold granted
  have b := bit2 a.toNat
  by_cases c : a.toNat.testBit 2 = true
  . have d : Not (a.toNat &&& 4 = 0) := by rw [b, c]; decide
    simp [c, d]
  . have c2 : a.toNat.testBit 2 = false := by simpa using c
    have d : a.toNat &&& 4 = 0 := b.2 c2
    have a0 := h.1
    simp [c2, d]; omega

private theorem subset_iff (r e : Nat) : r &&& e = r <-> forall i, r.testBit i = true -> e.testBit i = true := by
  constructor
  . intro h i hi
    have k := congrArg (fun x => x.testBit i) h
    simp only [Nat.testBit_and, hi, Bool.true_and] at k; exact k
  . intro h
    apply Nat.eq_of_testBit_eq
    intro i
    rw [Nat.testBit_and]
    cases c : r.testBit i
    . rfl
    . rw [h i c]; rfl

/-- The shipped test as a subset test. -/
private theorem allowed_val {r a : Int} (hr : mask r) (ha : mask a) :
    xa_air_cap_allowed_p (AVal.int r) (AVal.int a) = aTrue <-> r.toNat &&& granted a = r.toNat := by
  have g : mask (Int.ofNat (granted a)) := by
    unfold mask; have := granted_le ha; simp only [Int.ofNat_eq_natCast]; omega
  unfold xa_air_cap_allowed_p
  rw [eff_val ha]
  have hr0 := hr; have ha0 := ha
  unfold mask at hr0 ha0
  have x1 : Not (r < 0) := by omega
  have x2 : Not (r > 2047) := by omega
  have x3 : Not (a < 0) := by omega
  have x4 : Not (a > 2047) := by omega
  have c : Int.ofNat r.toNat = r := Int.toNat_of_nonneg hr.1
  simp only [andv hr g]
  simp [x1, x2, x3, x4]
  omega

/-- What the shipped subtraction leaves of a request. -/
private theorem minus_val {r a : Int} (hr : mask r) (ha : mask a) :
    xa_air_v_cap_minus (AVal.int r) (AVal.int a) = AVal.int (r - Int.ofNat (r.toNat &&& granted a)) := by
  have g : mask (Int.ofNat (granted a)) := by
    unfold mask; have := granted_le ha; simp only [Int.ofNat_eq_natCast]; omega
  have m4 : mask 4 := by unfold mask; omega
  have m2 : mask 2 := by unfold mask; omega
  have hl := and_le r.toNat (granted a)
  have k : mask (Int.ofNat (r.toNat &&& granted a)) := by
    unfold mask at hr
    unfold mask; simp only [Int.ofNat_eq_natCast]; omega
  have w : fix (r - Int.ofNat (r.toNat &&& granted a)) := by
    unfold mask at hr k; unfold fix aFxHalf; omega
  have a0 : fix (Int.ofNat (a.toNat &&& 4)) := by
    have := and_le a.toNat 4
    unfold mask at ha; unfold fix aFxHalf; simp only [Int.ofNat_eq_natCast]; omega
  have ca : Int.ofNat a.toNat = a := Int.toNat_of_nonneg ha.1
  have e : (if aTruth (aFxEq (aFxAnd (AVal.int a) (AVal.int 4)) (AVal.int 0)) then AVal.int a
      else aFxOr (AVal.int a) (AVal.int 2)) = AVal.int (Int.ofNat (granted a)) := by
    rw [andv ha m4, orv ha m2]
    have q : Int.toNat 4 = 4 := rfl
    rw [q, eqv a0 (lit (by omega)), tb]
    have b := bit2 a.toNat
    unfold granted
    by_cases c : a.toNat.testBit 2 = true
    . have d : Not (a.toNat &&& 4 = 0) := by rw [b, c]; decide
      have d2 : Not (Int.ofNat (a.toNat &&& 4) = 0) := by simp only [Int.ofNat_eq_natCast]; omega
      simp only [c, reduceIte, decide_eq_false d2, Bool.false_eq_true]; rfl
    . have c2 : a.toNat.testBit 2 = false := by simpa using c
      have d2 : Int.ofNat (a.toNat &&& 4) = 0 := by rw [b.2 c2]; rfl
      simp only [c2, decide_eq_true d2, reduceIte, Bool.false_eq_true, ca]
  unfold xa_air_v_cap_minus
  rw [e, andv hr g]
  have q : (Int.ofNat (granted a)).toNat = granted a := rfl
  rw [q]
  simp only [aFxSub, isf (mfix hr), isf (mfix k), Bool.and_self, reduceIte, aFxSubInt, wr (mfix hr), wr (mfix k), wr w]

-- BEGIN CLAIMS

/-- A request is allowed exactly when every capability in it is granted. Read-write file access also grants
    read-only access. -/
theorem allowed_iff_every_capability_granted (r a : Int) (hr : mask r) (ha : mask a) :
    xa_air_cap_allowed_p (AVal.int r) (AVal.int a) = aTrue <-> forall i, r.toNat.testBit i = true ->
      a.toNat.testBit i = true \/ (i = 1 /\ a.toNat.testBit 2 = true) := by
  rw [allowed_val hr ha, subset_iff]
  have k : forall i, (granted a).testBit i = true <->
      a.toNat.testBit i = true \/ (i = 1 /\ a.toNat.testBit 2 = true) := by
    intro i
    unfold granted
    by_cases c : a.toNat.testBit 2 = true
    . have t : Nat.testBit 2 i = decide (i = 1) := by
        rw [show (2 : Nat) = 2 ^ 1 by rfl, Nat.testBit_two_pow]; exact decide_eq_decide.2 (by omega)
      simp only [c, reduceIte, Nat.testBit_or, t, Bool.or_eq_true, decide_eq_true_eq, and_true]
    . have d : a.toNat.testBit 2 = false := by simpa using c
      simp [d]
  constructor
  . intro h i hi; exact (k i).1 (h i hi)
  . intro h i hi; exact (k i).2 (h i hi)

/-- With nothing granted, every request that names a capability is refused. -/
theorem empty_grant_refuses_every_request (r : Int) (hr : mask r) (h : 0 < r) :
    Not (xa_air_cap_allowed_p (AVal.int r) (AVal.int 0) = aTrue) := by
  rw [allowed_val hr (by unfold mask; omega)]
  have g : granted 0 = 0 := by decide
  rw [g, Nat.and_zero]; omega

/-- A request or grant outside the 11 defined bits is refused, whatever the other side is. -/
theorem undefined_bits_are_refused (r a : Int) (h : r < 0 \/ r > 2047 \/ a < 0 \/ a > 2047) :
    xa_air_cap_allowed_p (AVal.int r) (AVal.int a) = AVal.nil := by
  unfold xa_air_cap_allowed_p
  by_cases h1 : r < 0 <;> by_cases h2 : r > 2047 <;> by_cases h3 : a < 0 <;> by_cases h4 : a > 2047 <;>
    simp [h1, h2, h3, h4]
  omega

/-- A request that is not a mask, such as a capability name, is refused. -/
theorem unparsed_request_is_refused (name : List UInt8) (a : AVal) :
    xa_air_cap_allowed_p (AVal.str name) a = AVal.nil := by
  unfold xa_air_cap_allowed_p; simp

/-- The rights a closure lacks are empty exactly when its request would be allowed: the two shipped tests agree. -/
theorem nothing_missing_iff_allowed (r a : Int) (hr : mask r) (ha : mask a) :
    xa_air_v_cap_minus (AVal.int r) (AVal.int a) = AVal.int 0 <->
      xa_air_cap_allowed_p (AVal.int r) (AVal.int a) = aTrue := by
  rw [allowed_val hr ha, minus_val hr ha]
  have l := and_le r.toNat (granted a)
  have c : Int.ofNat r.toNat = r := Int.toNat_of_nonneg hr.1
  constructor
  . intro h
    have k := AVal.int.inj h
    simp only [Int.ofNat_eq_natCast] at k c; omega
  . intro h
    rw [h, c, Int.sub_self]

end CapabilityMaskProofs
