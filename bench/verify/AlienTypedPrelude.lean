-- Shared Lean 4.36.0 Init-only support library for `alien-lean --typed`.
-- Macro-free, strictly parametric in `[AValModel]`, zero global `@[simp]` on
-- `AlienPrelude` constants, pure ASCII, and `#print axioms`-audited.
import Init
import AlienPrelude

namespace AlienTypedPrelude

open AlienPrelude

/-! ## Section 1: Injective AVal Embeddings (`aOf*`) and Range Predicates -/

def alienInFix61 (n : Int) : Prop := -aFxHalf <= n /\ n < aFxHalf

def alienInFix61I64 (x : Int64) : Prop := alienInFix61 x.toInt

def aOfI64 (x : Int64) : AVal := AVal.int x.toInt
def aOfInt (x : Int) : AVal := AVal.int x
def aOfU8 (x : UInt8) : AVal := AVal.int (Int.ofNat x.toNat)
def aOfI32 (x : Int32) : AVal := AVal.int x.toInt
def aOfU32 (x : UInt32) : AVal := AVal.int (Int.ofNat x.toNat)
def aOfU64 (x : UInt64) : AVal := AVal.int (Int.ofNat x.toNat)
def aOfBool (b : Bool) : AVal := aBool b
def aOfStr (bs : Array UInt8) : AVal := AVal.str bs.toList
def aOfU8Arr (a : Array UInt8) : AVal := AVal.u8vec (a.toList.map (fun b => Int.ofNat b.toNat))
def aOfI32Arr (a : Array Int32) : AVal := AVal.i32vec (a.toList.map Int32.toInt)
def aOfI64Arr (a : Array Int64) : AVal := AVal.i64vec (a.toList.map Int64.toInt)
def aOfBoxedVec {a : Type} (f : a -> AVal) (v : Array a) : AVal := AVal.vec (v.toList.map f)
def aOfList {a : Type} (f : a -> AVal) (xs : List a) : AVal := aList (xs.map f)
def aOfTuple1 {a : Type} (f1 : a -> AVal) (x1 : a) : AVal := AVal.vec [f1 x1]
def aOfTuple2 {a b : Type} (f1 : a -> AVal) (f2 : b -> AVal) (p : Prod a b) : AVal :=
  AVal.vec [f1 p.1, f2 p.2]
def aOfTuple3 {a b c : Type} (f1 : a -> AVal) (f2 : b -> AVal) (f3 : c -> AVal)
    (p : Prod a (Prod b c)) : AVal :=
  AVal.vec [f1 p.1, f2 p.2.1, f3 p.2.2]
def aOfTuple4 {a b c d : Type} (f1 : a -> AVal) (f2 : b -> AVal) (f3 : c -> AVal)
    (f4 : d -> AVal) (p : Prod a (Prod b (Prod c d))) : AVal :=
  AVal.vec [f1 p.1, f2 p.2.1, f3 p.2.2.1, f4 p.2.2.2]
def aOfPair {a b : Type} (f : a -> AVal) (g : b -> AVal) (p : Prod a b) : AVal :=
  AVal.pair (f p.1) (g p.2)
def aOfOpt {a : Type} (f : a -> AVal) : Option a -> AVal
  | none => AVal.nil
  | some x => f x

theorem aOfI64_injective : Function.Injective aOfI64 := by
  intro x y h
  simp only [aOfI64, AVal.int.injEq] at h
  exact Int64.toInt_inj.mp h

theorem aOfInt_injective : Function.Injective aOfInt := by
  intro x y h
  simp only [aOfInt, AVal.int.injEq] at h
  exact h

theorem aOfU8_injective : Function.Injective aOfU8 := by
  intro x y h
  simp only [aOfU8, AVal.int.injEq] at h
  exact UInt8.toNat_inj.mp (Int.ofNat.inj h)

theorem aOfI32_injective : Function.Injective aOfI32 := by
  intro x y h
  simp only [aOfI32, AVal.int.injEq] at h
  exact Int32.toInt_inj.mp h

theorem aOfU32_injective : Function.Injective aOfU32 := by
  intro x y h
  simp only [aOfU32, AVal.int.injEq] at h
  exact UInt32.toNat_inj.mp (Int.ofNat.inj h)

theorem aOfU64_injective : Function.Injective aOfU64 := by
  intro x y h
  simp only [aOfU64, AVal.int.injEq] at h
  exact UInt64.toNat_inj.mp (Int.ofNat.inj h)

theorem aOfBool_injective : Function.Injective aOfBool := by
  intro x y h
  cases x <;> cases y <;> simp only [aOfBool, aBool, aTrue] at h <;> first | rfl | cases h

theorem aOfStr_injective : Function.Injective aOfStr := by
  intro x y h
  simp only [aOfStr, AVal.str.injEq] at h
  exact Array.toList_inj.mp h

private theorem list_map_injective {a b : Type} {f : a -> b} (hf : Function.Injective f) :
    Function.Injective (List.map f) := by
  intro xs ys h
  induction xs generalizing ys with
  | nil => cases ys with | nil => rfl | cons _ _ => cases h
  | cons x xs ih =>
    cases ys with
    | nil => cases h
    | cons y ys =>
      simp only [List.map_cons, List.cons.injEq] at h
      rw [hf h.1, ih h.2]

private theorem aList_injective : Function.Injective aList := by
  intro xs ys h
  induction xs generalizing ys with
  | nil => cases ys with | nil => rfl | cons _ _ => cases h
  | cons x xs ih =>
    cases ys with
    | nil => cases h
    | cons y ys =>
      simp only [aList, AVal.pair.injEq] at h
      rw [h.1, ih h.2]

theorem aOfU8Arr_injective : Function.Injective aOfU8Arr := by
  intro x y h
  simp only [aOfU8Arr, AVal.u8vec.injEq] at h
  have hf : Function.Injective (fun b : UInt8 => Int.ofNat b.toNat) := by
    intro a b hab
    exact UInt8.toNat_inj.mp (Int.ofNat.inj hab)
  exact Array.toList_inj.mp (list_map_injective hf h)

theorem aOfI32Arr_injective : Function.Injective aOfI32Arr := by
  intro x y h
  simp only [aOfI32Arr, AVal.i32vec.injEq] at h
  exact Array.toList_inj.mp (list_map_injective (fun a b hab => Int32.toInt_inj.mp hab) h)

theorem aOfI64Arr_injective : Function.Injective aOfI64Arr := by
  intro x y h
  simp only [aOfI64Arr, AVal.i64vec.injEq] at h
  exact Array.toList_inj.mp (list_map_injective (fun a b hab => Int64.toInt_inj.mp hab) h)

theorem aOfBoxedVec_injective {a : Type} {f : a -> AVal} (hf : Function.Injective f) :
    Function.Injective (aOfBoxedVec f) := by
  intro x y h
  simp only [aOfBoxedVec, AVal.vec.injEq] at h
  exact Array.toList_inj.mp (list_map_injective hf h)

theorem aOfList_injective {a : Type} {f : a -> AVal} (hf : Function.Injective f) :
    Function.Injective (aOfList f) := by
  intro x y h
  exact list_map_injective hf (aList_injective h)

theorem aOfTuple1_injective {a : Type} {f1 : a -> AVal} (h1 : Function.Injective f1) :
    Function.Injective (aOfTuple1 f1) := by
  intro x y h
  simp only [aOfTuple1, AVal.vec.injEq, List.cons.injEq, and_true] at h
  exact h1 h

theorem aOfTuple2_injective {a b : Type} {f1 : a -> AVal} {f2 : b -> AVal}
    (h1 : Function.Injective f1) (h2 : Function.Injective f2) :
    Function.Injective (aOfTuple2 f1 f2) := by
  intro x y h
  cases x; cases y
  simp only [aOfTuple2, AVal.vec.injEq, List.cons.injEq, and_true] at h
  rw [h1 h.1, h2 h.2]

theorem aOfTuple3_injective {a b c : Type} {f1 : a -> AVal} {f2 : b -> AVal} {f3 : c -> AVal}
    (h1 : Function.Injective f1) (h2 : Function.Injective f2) (h3 : Function.Injective f3) :
    Function.Injective (aOfTuple3 f1 f2 f3) := by
  intro x y h
  cases x with | mk x1 x23 =>
  cases x23 with | mk x2 x3 =>
  cases y with | mk y1 y23 =>
  cases y23 with | mk y2 y3 =>
  simp only [aOfTuple3, AVal.vec.injEq, List.cons.injEq, and_true] at h
  rw [h1 h.1, h2 h.2.1, h3 h.2.2]

theorem aOfTuple4_injective {a b c d : Type} {f1 : a -> AVal} {f2 : b -> AVal}
    {f3 : c -> AVal} {f4 : d -> AVal}
    (h1 : Function.Injective f1) (h2 : Function.Injective f2)
    (h3 : Function.Injective f3) (h4 : Function.Injective f4) :
    Function.Injective (aOfTuple4 f1 f2 f3 f4) := by
  intro x y h
  cases x with | mk x1 x234 =>
  cases x234 with | mk x2 x34 =>
  cases x34 with | mk x3 x4 =>
  cases y with | mk y1 y234 =>
  cases y234 with | mk y2 y34 =>
  cases y34 with | mk y3 y4 =>
  simp only [aOfTuple4, AVal.vec.injEq, List.cons.injEq, and_true] at h
  rw [h1 h.1, h2 h.2.1, h3 h.2.2.1, h4 h.2.2.2]

theorem aOfPair_injective {a b : Type} {f : a -> AVal} {g : b -> AVal}
    (hf : Function.Injective f) (hg : Function.Injective g) :
    Function.Injective (aOfPair f g) := by
  intro x y h
  cases x; cases y
  simp only [aOfPair, AVal.pair.injEq] at h
  rw [hf h.1, hg h.2]

theorem aOfOpt_injective {a : Type} {f : a -> AVal}
    (hf : Function.Injective f) (hne : forall x, Ne (f x) AVal.nil) :
    Function.Injective (aOfOpt f) := by
  intro x y h
  cases x with
  | none =>
    cases y with
    | none => rfl
    | some y =>
      simp only [aOfOpt] at h
      exact absurd h.symm (hne y)
  | some x =>
    cases y with
    | none =>
      simp only [aOfOpt] at h
      exact absurd h (hne x)
    | some y =>
      simp only [aOfOpt] at h
      rw [hf h]

theorem aOfI64_ne_nil (x : Int64) : Ne (aOfI64 x) AVal.nil := by intro h; cases h
theorem aOfInt_ne_nil (x : Int) : Ne (aOfInt x) AVal.nil := by intro h; cases h
theorem aOfU8_ne_nil (x : UInt8) : Ne (aOfU8 x) AVal.nil := by intro h; cases h
theorem aOfI32_ne_nil (x : Int32) : Ne (aOfI32 x) AVal.nil := by intro h; cases h
theorem aOfU32_ne_nil (x : UInt32) : Ne (aOfU32 x) AVal.nil := by intro h; cases h
theorem aOfU64_ne_nil (x : UInt64) : Ne (aOfU64 x) AVal.nil := by intro h; cases h
theorem aOfStr_ne_nil (x : Array UInt8) : Ne (aOfStr x) AVal.nil := by intro h; cases h
theorem aOfU8Arr_ne_nil (x : Array UInt8) : Ne (aOfU8Arr x) AVal.nil := by intro h; cases h
theorem aOfI32Arr_ne_nil (x : Array Int32) : Ne (aOfI32Arr x) AVal.nil := by intro h; cases h
theorem aOfI64Arr_ne_nil (x : Array Int64) : Ne (aOfI64Arr x) AVal.nil := by intro h; cases h
theorem aOfBoxedVec_ne_nil {a : Type} (f : a -> AVal) (v : Array a) :
    Ne (aOfBoxedVec f v) AVal.nil := by intro h; cases h
theorem aOfTuple1_ne_nil {a : Type} (f1 : a -> AVal) (x : a) :
    Ne (aOfTuple1 f1 x) AVal.nil := by intro h; cases h
theorem aOfTuple2_ne_nil {a b : Type} (f1 : a -> AVal) (f2 : b -> AVal) (p : Prod a b) :
    Ne (aOfTuple2 f1 f2 p) AVal.nil := by intro h; cases h
theorem aOfTuple3_ne_nil {a b c : Type} (f1 : a -> AVal) (f2 : b -> AVal) (f3 : c -> AVal)
    (p : Prod a (Prod b c)) : Ne (aOfTuple3 f1 f2 f3 p) AVal.nil := by intro h; cases h
theorem aOfTuple4_ne_nil {a b c d : Type} (f1 : a -> AVal) (f2 : b -> AVal) (f3 : c -> AVal)
    (f4 : d -> AVal) (p : Prod a (Prod b (Prod c d))) :
    Ne (aOfTuple4 f1 f2 f3 f4 p) AVal.nil := by intro h; cases h
theorem aOfPair_ne_nil {a b : Type} (f : a -> AVal) (g : b -> AVal) (p : Prod a b) :
    Ne (aOfPair f g p) AVal.nil := by intro h; cases h

theorem aTruth_aOfBool (b : Bool) : aTruth (aOfBool b) = b := by
  cases b <;> rfl

theorem aOfList_nil {a : Type} (f : a -> AVal) : aOfList f [] = AVal.nil := rfl
theorem aOfList_cons {a : Type} (f : a -> AVal) (x : a) (xs : List a) :
    aOfList f (x :: xs) = AVal.pair (f x) (aOfList f xs) := rfl

/-! ## Section 2: Family 1 - Native Bitwidth and Range Lemmas -/

theorem alien_u8_toNat_lt (b : UInt8) : b.toNat < 256 := b.toBitVec.isLt
theorem alien_u32_toNat_lt (x : UInt32) : x.toNat < 4294967296 := x.toBitVec.isLt
theorem alien_u64_toNat_lt (x : UInt64) : x.toNat < 18446744073709551616 := x.toBitVec.isLt

theorem alien_i32_bounds (x : Int32) :
    -2147483648 <= x.toInt /\ x.toInt <= 2147483647 := by
  have h1 := x.le_toInt
  have h2 := x.toInt_le
  rw [Int32.toInt_maxValue] at h2
  omega

theorem alien_i64_bounds (x : Int64) :
    -9223372036854775808 <= x.toInt /\ x.toInt <= 9223372036854775807 := by
  have h1 := x.le_toInt
  have h2 := x.toInt_le
  rw [Int64.toInt_maxValue] at h2
  omega

theorem alien_i32_toUInt32_toInt32 (x : Int32) : x.toUInt32.toInt32 = x := by
  cases x; rfl

theorem alien_u32_toInt32_toUInt32 (x : UInt32) : x.toInt32.toUInt32 = x := by
  cases x; rfl

theorem aIn64_aOfI64 (x : Int64) : aIn64 (aOfI64 x) = true := by
  have hb := alien_i64_bounds x
  simp only [aIn64, aOfI64, decide_eq_true_eq]
  exact hb

theorem aIn61_aOfU8 (x : UInt8) : aIn61 (aOfU8 x) = true := by
  have h := alien_u8_toNat_lt x
  simp only [aIn61, aOfU8, decide_eq_true_eq, Int.ofNat_eq_natCast]
  omega

theorem aIn61_aOfI32 (x : Int32) : aIn61 (aOfI32 x) = true := by
  have h := alien_i32_bounds x
  simp only [aIn61, aOfI32, decide_eq_true_eq]
  omega

theorem aIn61_aOfU32 (x : UInt32) : aIn61 (aOfU32 x) = true := by
  have h := alien_u32_toNat_lt x
  simp only [aIn61, aOfU32, decide_eq_true_eq, Int.ofNat_eq_natCast]
  omega

theorem alien_u8Wrap_of_u8 (b : UInt8) : aU8Wrap (Int.ofNat b.toNat) = Int.ofNat b.toNat := by
  have h := alien_u8_toNat_lt b
  simp only [aU8Wrap, Int.ofNat_eq_natCast]
  exact Int.emod_eq_of_lt (by omega) (by omega)

theorem alien_i32Wrap_of_i32 (x : Int32) : aI32Wrap x.toInt = x.toInt := by
  have hb := alien_i32_bounds x
  simp only [aI32Wrap]
  by_cases hx : 0 <= x.toInt
  . have hm : x.toInt % 4294967296 = x.toInt := Int.emod_eq_of_lt hx (by omega)
    rw [hm]; split <;> omega
  . have hm : x.toInt % 4294967296 = x.toInt + 4294967296 := by
      have hadd := Int.add_emod_right x.toInt 4294967296
      rw [<- hadd]
      exact Int.emod_eq_of_lt (by omega) (by omega)
    rw [hm]; split <;> omega

theorem alien_i64_ofInt_toInt {n : Int}
    (hlo : -9223372036854775808 <= n) (hhi : n <= 9223372036854775807) :
    (Int64.ofInt n).toInt = n := by
  rw [Int64.toInt_ofInt]
  have hs : (Int64.size : Nat) = 18446744073709551616 := rfl
  exact Int.bmod_eq_of_le (by omega) (by omega)

theorem aU64Val_eq_aOfU64 (u : UInt64) : aU64Val u = aOfU64 u := rfl

theorem aU64OfInt_aOfU64 (u : UInt64) : aU64OfInt (Int.ofNat u.toNat) = u := by
  have hlt := alien_u64_toNat_lt u
  simp only [aU64OfInt, aU64Mod, Int.ofNat_eq_natCast]
  have hm : Int.emod (u.toNat : Int) 18446744073709551616 = (u.toNat : Int) :=
    Int.emod_eq_of_lt (by omega) (by omega)
  rw [hm, Int.toNat_natCast]
  exact UInt64.ofNat_toNat

theorem alien_aBitInRange_of_u64 (u : UInt64) : aBitInRange (Int.ofNat u.toNat) = true := by
  have hlt := alien_u64_toNat_lt u
  simp only [aBitInRange, decide_eq_true_eq, Bool.and_eq_true, decide_eq_true_eq, Int.ofNat_eq_natCast]
  omega

theorem alien_aBitInRange_of_i64 (x : Int64) : aBitInRange x.toInt = true := by
  have hb := alien_i64_bounds x
  simp only [aBitInRange, Bool.and_eq_true, decide_eq_true_eq]
  omega

/-! ## Section 3: Family 3 - 61-Bit Fixnum, Guards, and Native ALU Bridges -/

theorem alien_fxWrap_of_bounds {n : Int} (h : alienInFix61 n) : aFxWrap n = n := by
  simp only [alienInFix61, aFxHalf] at h; simp only [aFxWrap, aFxModVal, aFxHalf]
  by_cases hn : 0 <= n
  . have hm : Int.emod n 2305843009213693952 = n := Int.emod_eq_of_lt hn (by omega)
    rw [hm]; split <;> omega
  . have hm : Int.emod n 2305843009213693952 = n + 2305843009213693952 := by
      have h1 : Int.emod (n + 2305843009213693952) 2305843009213693952 =
          Int.emod n 2305843009213693952 := Int.add_emod_right n 2305843009213693952
      rw [<- h1]; exact Int.emod_eq_of_lt (by omega) (by omega)
    rw [hm]; split <;> omega

theorem alien_fxWrap_bounds (n : Int) : alienInFix61 (aFxWrap n) := by
  simp only [alienInFix61, aFxWrap, aFxModVal, aFxHalf]
  have h0 : 0 <= Int.emod n 2305843009213693952 := Int.emod_nonneg n (by omega)
  have h1 : Int.emod n 2305843009213693952 < 2305843009213693952 :=
    Int.emod_lt_of_pos n (by omega)
  split <;> omega

theorem alien_fxWrap_idemp (n : Int) : aFxWrap (aFxWrap n) = aFxWrap n :=
  alien_fxWrap_of_bounds (alien_fxWrap_bounds n)

theorem alien_isFix_of_bounds {n : Int} (h : alienInFix61 n) : aIsFix n = true := by
  simp only [aIsFix, decide_eq_true_eq]
  exact h

theorem alien_in61_of_bounds {n : Int} (h : alienInFix61 n) : aIn61 (AVal.int n) = true := by
  simp only [alienInFix61, aFxHalf] at h
  simp only [aIn61, decide_eq_true_eq]
  omega

theorem alien_ret61_of_bounds {n : Int} (h : alienInFix61 n) :
    aRet61 (AVal.int n) = AVal.int n := by
  simp only [aRet61, alien_in61_of_bounds h, ite_true]

theorem alien_aIsFix61_of_bounds {n : Int} (h : alienInFix61 n) :
    aIsFix61 (AVal.int n) = aTrue := by
  simp only [alienInFix61, aFxHalf] at h
  simp only [aIsFix61]
  have hd : decide (-1152921504606846976 <= n /\ n <= 1152921504606846975) = true := by
    simp only [decide_eq_true_eq]; omega
  rw [hd]; rfl

theorem alien_aGuard_true (v : AVal) : aGuard true v = v := rfl
theorem alien_aGuardTy_true [AValModel] (x v : AVal) : aGuardTy true x v = v := rfl

def aFx61OfInt (n : Int) : Int64 := Int64.ofInt (aFxWrap n)

theorem aFx61OfInt_toInt (n : Int) : (aFx61OfInt n).toInt = aFxWrap n := by
  have hb := alien_fxWrap_bounds n
  simp only [alienInFix61, aFxHalf] at hb
  exact alien_i64_ofInt_toInt (by omega) (by omega)

theorem aFx61OfInt_inFix61 (n : Int) : alienInFix61I64 (aFx61OfInt n) := by
  simp only [alienInFix61I64, aFx61OfInt_toInt]
  exact alien_fxWrap_bounds n

theorem alien_inFix61I64_ofInt (k : Int) (h1 : -aFxHalf <= k) (h2 : k < aFxHalf) :
    alienInFix61I64 (Int64.ofInt k) := by
  have hk := alien_i64_ofInt_toInt (n := k) (by unfold aFxHalf at h1; omega) (by unfold aFxHalf at h2; omega)
  simp only [alienInFix61I64, alienInFix61, hk]
  exact And.intro h1 h2

theorem alien_isFix_fxWrap (n : Int) : aIsFix (aFxWrap n) = true :=
  alien_isFix_of_bounds (alien_fxWrap_bounds n)

theorem alien_in61_fxWrap (n : Int) : aIn61 (AVal.int (aFxWrap n)) = true :=
  alien_in61_of_bounds (alien_fxWrap_bounds n)

theorem aRet61_fxWrap (n : Int) : aRet61 (AVal.int (aFxWrap n)) = AVal.int (aFxWrap n) := by
  simp only [aRet61, alien_in61_fxWrap, ite_true]

theorem aIn61_aOfI64 {x : Int64} (h : alienInFix61I64 x) : aIn61 (aOfI64 x) = true :=
  alien_in61_of_bounds h

theorem aRet61_aOfI64 {x : Int64} (h : alienInFix61I64 x) : aRet61 (aOfI64 x) = aOfI64 x := by
  simp only [aRet61, aOfI64, alien_in61_of_bounds h, ite_true]

theorem aRet61_ite (c : Bool) (a b : AVal) :
    aRet61 (if c = true then a else b) = if c = true then aRet61 a else aRet61 b := by
  cases c <;> rfl

theorem aBool_and_aval (a b : Bool) :
    (if aTruth (aBool a) then aBool b else AVal.nil) = aBool (a && b) := by
  cases a <;> cases b <;> rfl

theorem aBool_or_aval (a b : Bool) :
    (let x := aBool a; if aTruth x then x else aBool b) = aBool (a || b) := by
  cases a <;> cases b <;> rfl

theorem aBool_and_ite (a b : Bool) :
    (if a = true then aBool b else AVal.nil) = aBool (a && b) := by
  cases a <;> cases b <;> rfl

theorem aOfBool_and_ite (a b : Bool) :
    (if a = true then aOfBool b else AVal.nil) = aOfBool (a && b) := by
  cases a <;> cases b <;> rfl

theorem aOfBool_or_ite (a b : Bool) :
    (if a = true then aOfBool a else aOfBool b) = aOfBool (a || b) := by
  cases a <;> cases b <;> rfl

theorem aOfBool_or_let (a b : Bool) :
    (let x := aOfBool a; if aTruth x = true then x else aOfBool b) = aOfBool (a || b) := by
  cases a <;> cases b <;> rfl

theorem aOfI64_ofInt_ite (c : Bool) (a b : Int) :
    aOfI64 (Int64.ofInt (if c = true then a else b)) =
      if c = true then aOfI64 (Int64.ofInt a) else aOfI64 (Int64.ofInt b) := by
  cases c <;> rfl

def aFx61Add (a b : Int64) : Int64 := aFx61OfInt (aFxAddInt a.toInt b.toInt)
def aFx61Sub (a b : Int64) : Int64 := aFx61OfInt (aFxSubInt a.toInt b.toInt)
def aFx61Mul (a b : Int64) : Int64 := aFx61OfInt (aFxMulInt a.toInt b.toInt)
def aFx61MulHi (a b : Int64) : Int64 := aFx61OfInt (aFxMulHiInt a.toInt b.toInt)
def aFx61Div (a b : Int64) : Int64 := aFx61OfInt (Int.fdiv a.toInt b.toInt)
def aFx61Mod (a b : Int64) : Int64 := aFx61OfInt (Int.fmod a.toInt b.toInt)
def aFx61And (a b : Int64) : Int64 := aFx61OfInt (aFxAndInt a.toInt b.toInt)
def aFx61Or (a b : Int64) : Int64 := aFx61OfInt (aFxOrInt a.toInt b.toInt)
def aFx61Xor (a b : Int64) : Int64 := aFx61OfInt (aFxXorInt a.toInt b.toInt)
def aFx61Shl (a b : Int64) : Int64 := aFx61OfInt (aFxShlInt a.toInt b.toInt)
def aFx61Shr (a b : Int64) : Int64 := aFx61OfInt (aFxShrInt a.toInt b.toInt)
def aFx61ShlLit (a : Int64) (k : Int) : Int64 := aFx61OfInt (aFxShlInt a.toInt k)
def aFx61ShrLit (a : Int64) (k : Int) : Int64 := aFx61OfInt (aFxShrInt a.toInt k)
def aFx61Lt (a b : Int64) : Bool := decide (a.toInt < b.toInt)
def aFx61Gt (a b : Int64) : Bool := decide (a.toInt > b.toInt)
def aFx61Le (a b : Int64) : Bool := decide (a.toInt <= b.toInt)
def aFx61Ge (a b : Int64) : Bool := decide (a.toInt >= b.toInt)
def aFx61Eq (a b : Int64) : Bool := decide (a.toInt = b.toInt)

theorem aFx61Add_inFix61 (a b : Int64) : alienInFix61I64 (aFx61Add a b) := aFx61OfInt_inFix61 _
theorem aFx61Sub_inFix61 (a b : Int64) : alienInFix61I64 (aFx61Sub a b) := aFx61OfInt_inFix61 _
theorem aFx61Mul_inFix61 (a b : Int64) : alienInFix61I64 (aFx61Mul a b) := aFx61OfInt_inFix61 _
theorem aFx61MulHi_inFix61 (a b : Int64) : alienInFix61I64 (aFx61MulHi a b) := aFx61OfInt_inFix61 _
theorem aFx61Div_inFix61 (a b : Int64) : alienInFix61I64 (aFx61Div a b) := aFx61OfInt_inFix61 _
theorem aFx61Mod_inFix61 (a b : Int64) : alienInFix61I64 (aFx61Mod a b) := aFx61OfInt_inFix61 _
theorem aFx61And_inFix61 (a b : Int64) : alienInFix61I64 (aFx61And a b) := aFx61OfInt_inFix61 _
theorem aFx61Or_inFix61 (a b : Int64) : alienInFix61I64 (aFx61Or a b) := aFx61OfInt_inFix61 _
theorem aFx61Xor_inFix61 (a b : Int64) : alienInFix61I64 (aFx61Xor a b) := aFx61OfInt_inFix61 _
theorem aFx61Shl_inFix61 (a b : Int64) : alienInFix61I64 (aFx61Shl a b) := aFx61OfInt_inFix61 _
theorem aFx61Shr_inFix61 (a b : Int64) : alienInFix61I64 (aFx61Shr a b) := aFx61OfInt_inFix61 _
theorem aFx61ShlLit_inFix61 (a : Int64) (k : Int) : alienInFix61I64 (aFx61ShlLit a k) := aFx61OfInt_inFix61 _
theorem aFx61ShrLit_inFix61 (a : Int64) (k : Int) : alienInFix61I64 (aFx61ShrLit a k) := aFx61OfInt_inFix61 _

theorem aFxAdd_aOfI64 (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    aFxAdd (aOfI64 a) (aOfI64 b) = aOfI64 (aFx61Add a b) := by
  simp only [aFxAdd, aOfI64, aFx61Add, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb,
    Bool.and_self, ite_true, aFx61OfInt_toInt, aFxAddInt, alien_fxWrap_idemp]

theorem aFxSub_aOfI64 (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    aFxSub (aOfI64 a) (aOfI64 b) = aOfI64 (aFx61Sub a b) := by
  simp only [aFxSub, aOfI64, aFx61Sub, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb,
    Bool.and_self, ite_true, aFx61OfInt_toInt, aFxSubInt, alien_fxWrap_idemp]

theorem aFxMul_aOfI64 (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    aFxMul (aOfI64 a) (aOfI64 b) = aOfI64 (aFx61Mul a b) := by
  simp only [aFxMul, aOfI64, aFx61Mul, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb,
    Bool.and_self, ite_true, aFx61OfInt_toInt, aFxMulInt, alien_fxWrap_idemp]

theorem aFxMulHi_aOfI64 (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    aFxMulHi (aOfI64 a) (aOfI64 b) = aOfI64 (aFx61MulHi a b) := by
  simp only [aFxMulHi, aOfI64, aFx61MulHi, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb,
    Bool.and_self, ite_true, aFx61OfInt_toInt, aFxMulHiInt, alien_fxWrap_idemp]

theorem aFxDiv_aOfI64 (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b)
    (h0 : Ne b.toInt 0) :
    aFxDiv (aOfI64 a) (aOfI64 b) = aOfI64 (aFx61Div a b) := by
  have hb0 : (b.toInt == 0) = false := beq_false_of_ne h0
  simp only [aFxDiv, aOfI64, aFx61Div, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb,
    Bool.and_self, Bool.not_true, Bool.false_eq_true, ite_false, hb0, aFx61OfInt_toInt]

theorem aFxMod_aOfI64 (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b)
    (h0 : Ne b.toInt 0) :
    aFxMod (aOfI64 a) (aOfI64 b) = aOfI64 (aFx61Mod a b) := by
  have hb0 : (b.toInt == 0) = false := beq_false_of_ne h0
  simp only [aFxMod, aOfI64, aFx61Mod, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb,
    Bool.and_self, Bool.not_true, Bool.false_eq_true, ite_false, hb0, aFx61OfInt_toInt]

theorem aFxAnd_aOfI64 (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    aFxAnd (aOfI64 a) (aOfI64 b) = aOfI64 (aFx61And a b) := by
  simp only [aFxAnd, aOfI64, aFx61And, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb,
    Bool.and_self, ite_true, aFx61OfInt_toInt, aFxAndInt, alien_fxWrap_idemp]

theorem aFxOr_aOfI64 (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    aFxOr (aOfI64 a) (aOfI64 b) = aOfI64 (aFx61Or a b) := by
  simp only [aFxOr, aOfI64, aFx61Or, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb,
    Bool.and_self, ite_true, aFx61OfInt_toInt, aFxOrInt, alien_fxWrap_idemp]

theorem aFxXor_aOfI64 (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    aFxXor (aOfI64 a) (aOfI64 b) = aOfI64 (aFx61Xor a b) := by
  simp only [aFxXor, aOfI64, aFx61Xor, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb,
    Bool.and_self, ite_true, aFx61OfInt_toInt, aFxXorInt, alien_fxWrap_idemp]

theorem aFxShl_aOfI64 (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    aFxShl (aOfI64 a) (aOfI64 b) = aOfI64 (aFx61Shl a b) := by
  simp only [aFxShl, aOfI64, aFx61Shl, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb,
    Bool.and_self, ite_true, aFx61OfInt_toInt, aFxShlInt, alien_fxWrap_idemp]

theorem aFxShr_aOfI64 (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    aFxShr (aOfI64 a) (aOfI64 b) = aOfI64 (aFx61Shr a b) := by
  simp only [aFxShr, aOfI64, aFx61Shr, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb,
    Bool.and_self, ite_true, aFx61OfInt_toInt, aFxShrInt, alien_fxWrap_idemp]

theorem aFxShlLit_aOfI64 (a : Int64) (k : Int) (ha : alienInFix61I64 a) :
    aFxShlLit (aOfI64 a) k = aOfI64 (aFx61ShlLit a k) := by
  simp only [aFxShlLit, aOfI64, aFx61ShlLit, alien_isFix_of_bounds ha, ite_true,
    aFx61OfInt_toInt, aFxShlInt, alien_fxWrap_idemp]

theorem aFxShrLit_aOfI64 (a : Int64) (k : Int) (ha : alienInFix61I64 a) :
    aFxShrLit (aOfI64 a) k = aOfI64 (aFx61ShrLit a k) := by
  simp only [aFxShrLit, aOfI64, aFx61ShrLit, alien_isFix_of_bounds ha, ite_true,
    aFx61OfInt_toInt, aFxShrInt, alien_fxWrap_idemp]

theorem aFxLt_aOfI64 (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    aFxLt (aOfI64 a) (aOfI64 b) = aOfBool (aFx61Lt a b) := by
  simp only [aFxLt, aOfI64, aOfBool, aFx61Lt, alien_isFix_of_bounds ha,
    alien_isFix_of_bounds hb, Bool.and_self, ite_true]

theorem aFxGt_aOfI64 (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    aFxGt (aOfI64 a) (aOfI64 b) = aOfBool (aFx61Gt a b) := by
  simp only [aFxGt, aOfI64, aOfBool, aFx61Gt, alien_isFix_of_bounds ha,
    alien_isFix_of_bounds hb, Bool.and_self, ite_true]

theorem aFxLe_aOfI64 (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    aFxLe (aOfI64 a) (aOfI64 b) = aOfBool (aFx61Le a b) := by
  simp only [aFxLe, aOfI64, aOfBool, aFx61Le, alien_isFix_of_bounds ha,
    alien_isFix_of_bounds hb, Bool.and_self, ite_true]

theorem aFxGe_aOfI64 (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    aFxGe (aOfI64 a) (aOfI64 b) = aOfBool (aFx61Ge a b) := by
  simp only [aFxGe, aOfI64, aOfBool, aFx61Ge, alien_isFix_of_bounds ha,
    alien_isFix_of_bounds hb, Bool.and_self, ite_true]

theorem aFxEq_aOfI64 (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    aFxEq (aOfI64 a) (aOfI64 b) = aOfBool (aFx61Eq a b) := by
  simp only [aFxEq, aOfI64, aOfBool, aFx61Eq, alien_isFix_of_bounds ha,
    alien_isFix_of_bounds hb, Bool.and_self, ite_true]

theorem aFx61Add_no_wrap (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b)
    (hsum : alienInFix61 (a.toInt + b.toInt)) :
    (aFx61Add a b).toInt = a.toInt + b.toInt := by
  simp only [aFx61Add, aFx61OfInt_toInt, aFxAddInt,
    alien_fxWrap_of_bounds ha, alien_fxWrap_of_bounds hb,
    alien_fxWrap_of_bounds hsum]

theorem aFx61Sub_no_wrap (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b)
    (hdiff : alienInFix61 (a.toInt - b.toInt)) :
    (aFx61Sub a b).toInt = a.toInt - b.toInt := by
  simp only [aFx61Sub, aFx61OfInt_toInt, aFxSubInt,
    alien_fxWrap_of_bounds ha, alien_fxWrap_of_bounds hb,
    alien_fxWrap_of_bounds hdiff]

/-! ## Section 4: Native `u64*` and 64-Bit Bit-Operation Helpers & Bridges -/

-- The high limb already fits. Keep its projection definitional for generated Int bridges.
def aU64MulHiN (a b : UInt64) : UInt64 :=
  UInt64.ofNatLT ((a.toNat * b.toNat) / 18446744073709551616) (by
    apply Nat.div_lt_of_lt_mul
    exact Nat.mul_lt_mul'' (alien_u64_toNat_lt a) (alien_u64_toNat_lt b))
def aU64AddCarryN (a b : UInt64) : Int := if a.toNat + b.toNat >= 18446744073709551616 then 1 else 0
def aU64SubBorrowN (a b : UInt64) : Int := if a.toNat < b.toNat then 1 else 0
def aU64SarN (a b : UInt64) : UInt64 :=
  let ua := a.toNat
  let sa : Int := if ua >= 9223372036854775808 then Int.ofNat ua - aU64Mod else Int.ofNat ua
  aU64OfInt (Int.fdiv sa ((2 : Int) ^ ((b &&& 63).toNat)))
def aU64RotlN (a b : UInt64) : UInt64 :=
  let k := b &&& 63
  (a <<< k) ||| (a >>> ((64 - k) &&& 63))
def aU64RotrN (a b : UInt64) : UInt64 :=
  let k := b &&& 63
  (a >>> k) ||| (a <<< ((64 - k) &&& 63))
def aU64ToI64N (a : UInt64) : Int64 :=
  Int64.ofInt (if a.toNat >= 9223372036854775808 then Int.ofNat a.toNat - aU64Mod else Int.ofNat a.toNat)
def aPopcntU64 (u : UInt64) : Nat := aPopcntLoop u 64 0
def aCtzU64 (u : UInt64) : Nat := aCtzLoop u 64 0
def aClzU64 (u : UInt64) : Nat := aClzLoop u 64 0

theorem aU64_aOfU64 (a : UInt64) : aU64 (aOfU64 a) = aOfU64 a := by
  simp only [aU64, aOfU64, aU64OfInt_aOfU64, aU64Val]

theorem aU64ToI64_aOfU64 (a : UInt64) : aU64ToI64 (aOfU64 a) = aOfI64 (aU64ToI64N a) := by
  have hlt := alien_u64_toNat_lt a
  simp only [aU64ToI64, aOfU64, aU64OfInt_aOfU64, aOfI64, aU64ToI64N, aU64Mod]
  simp only [Int.ofNat_eq_natCast]
  by_cases h : a.toNat >= 9223372036854775808
  . simp only [h, ite_true]
    rw [alien_i64_ofInt_toInt (by omega) (by omega)]
  . simp only [h, ite_false]
    rw [alien_i64_ofInt_toInt (by omega) (by omega)]

theorem aU64Not_aOfU64 (a : UInt64) : aU64Not (aOfU64 a) = aOfU64 (~~~a) := by
  simp only [aU64Not, aOfU64, aU64OfInt_aOfU64, aU64Val]

theorem aU64Bswap_aOfU64 (a : UInt64) : aU64Bswap (aOfU64 a) = aOfU64 (aU64BswapU a) := by
  simp only [aU64Bswap, aOfU64, aU64OfInt_aOfU64, aU64Val]

theorem aU64Add_aOfU64 (a b : UInt64) : aU64Add (aOfU64 a) (aOfU64 b) = aOfU64 (a + b) := by
  simp only [aU64Add, aOfU64, aU64OfInt_aOfU64, aU64Val]

theorem aU64Sub_aOfU64 (a b : UInt64) : aU64Sub (aOfU64 a) (aOfU64 b) = aOfU64 (a - b) := by
  simp only [aU64Sub, aOfU64, aU64OfInt_aOfU64, aU64Val]

theorem aU64Mul_aOfU64 (a b : UInt64) : aU64Mul (aOfU64 a) (aOfU64 b) = aOfU64 (a * b) := by
  simp only [aU64Mul, aOfU64, aU64OfInt_aOfU64, aU64Val]

theorem aU64MulHi_aOfU64 (a b : UInt64) :
    aU64MulHi (aOfU64 a) (aOfU64 b) = aOfU64 (aU64MulHiN a b) := by
  simp only [aU64MulHi, aOfU64, aU64OfInt_aOfU64, aU64MulHiN]
  <;> rfl

theorem aU64Div_aOfU64 (a b : UInt64) (hb : Ne b 0) :
    aU64Div (aOfU64 a) (aOfU64 b) = aOfU64 (a / b) := by
  have hb0 : (b == 0) = false := beq_false_of_ne hb
  simp only [aU64Div, aOfU64, aU64OfInt_aOfU64, hb0, Bool.false_eq_true, ite_false, aU64Val]

theorem aU64Rem_aOfU64 (a b : UInt64) (hb : Ne b 0) :
    aU64Rem (aOfU64 a) (aOfU64 b) = aOfU64 (a % b) := by
  have hb0 : (b == 0) = false := beq_false_of_ne hb
  simp only [aU64Rem, aOfU64, aU64OfInt_aOfU64, hb0, Bool.false_eq_true, ite_false, aU64Val]

theorem aU64AddCarry_aOfU64 (a b : UInt64) :
    aU64AddCarry (aOfU64 a) (aOfU64 b) = aOfInt (aU64AddCarryN a b) := by
  simp only [aU64AddCarry, aOfU64, aU64OfInt_aOfU64, aOfInt, aU64AddCarryN]

theorem aU64SubBorrow_aOfU64 (a b : UInt64) :
    aU64SubBorrow (aOfU64 a) (aOfU64 b) = aOfInt (aU64SubBorrowN a b) := by
  simp only [aU64SubBorrow, aOfU64, aU64OfInt_aOfU64, aOfInt, aU64SubBorrowN]

theorem aU64And_aOfU64 (a b : UInt64) : aU64And (aOfU64 a) (aOfU64 b) = aOfU64 (a &&& b) := by
  simp only [aU64And, aOfU64, aU64OfInt_aOfU64, aU64Val]

theorem aU64Or_aOfU64 (a b : UInt64) : aU64Or (aOfU64 a) (aOfU64 b) = aOfU64 (a ||| b) := by
  simp only [aU64Or, aOfU64, aU64OfInt_aOfU64, aU64Val]

theorem aU64Xor_aOfU64 (a b : UInt64) : aU64Xor (aOfU64 a) (aOfU64 b) = aOfU64 (a ^^^ b) := by
  simp only [aU64Xor, aOfU64, aU64OfInt_aOfU64, aU64Val]

theorem aU64Shl_aOfU64 (a b : UInt64) :
    aU64Shl (aOfU64 a) (aOfU64 b) = aOfU64 (a <<< (b &&& 63)) := by
  simp only [aU64Shl, aOfU64, aU64OfInt_aOfU64, aU64Val]

theorem aU64Shr_aOfU64 (a b : UInt64) :
    aU64Shr (aOfU64 a) (aOfU64 b) = aOfU64 (a >>> (b &&& 63)) := by
  simp only [aU64Shr, aOfU64, aU64OfInt_aOfU64, aU64Val]

theorem aU64Sar_aOfU64 (a b : UInt64) :
    aU64Sar (aOfU64 a) (aOfU64 b) = aOfU64 (aU64SarN a b) := by
  simp only [aU64Sar, aOfU64, aU64OfInt_aOfU64, aU64Val, aU64SarN]

theorem aU64Rotl_aOfU64 (a b : UInt64) :
    aU64Rotl (aOfU64 a) (aOfU64 b) = aOfU64 (aU64RotlN a b) := by
  simp only [aU64Rotl, aOfU64, aU64OfInt_aOfU64, aU64Val, aU64RotlN]

theorem aU64Rotr_aOfU64 (a b : UInt64) :
    aU64Rotr (aOfU64 a) (aOfU64 b) = aOfU64 (aU64RotrN a b) := by
  simp only [aU64Rotr, aOfU64, aU64OfInt_aOfU64, aU64Val, aU64RotrN]

theorem aU64Eq_aOfU64 (a b : UInt64) :
    aU64Eq (aOfU64 a) (aOfU64 b) = aOfBool (a == b) := by
  simp only [aU64Eq, aOfU64, aU64OfInt_aOfU64, aOfBool]

theorem aU64Lt_aOfU64 (a b : UInt64) :
    aU64Lt (aOfU64 a) (aOfU64 b) = aOfBool (decide (a.toNat < b.toNat)) := by
  simp only [aU64Lt, aOfU64, aU64OfInt_aOfU64, aOfBool]

theorem aU64Le_aOfU64 (a b : UInt64) :
    aU64Le (aOfU64 a) (aOfU64 b) = aOfBool (decide (a.toNat <= b.toNat)) := by
  simp only [aU64Le, aOfU64, aU64OfInt_aOfU64, aOfBool]

theorem aU64Gt_aOfU64 (a b : UInt64) :
    aU64Gt (aOfU64 a) (aOfU64 b) = aOfBool (decide (a.toNat > b.toNat)) := by
  simp only [aU64Gt, aOfU64, aU64OfInt_aOfU64, aOfBool]

theorem aU64Ge_aOfU64 (a b : UInt64) :
    aU64Ge (aOfU64 a) (aOfU64 b) = aOfBool (decide (a.toNat >= b.toNat)) := by
  simp only [aU64Ge, aOfU64, aU64OfInt_aOfU64, aOfBool]

theorem aI64Popcnt_aOfU64 [AValModel] (a : UInt64) :
    aI64Popcnt (aOfU64 a) = aOfInt (Int.ofNat (aPopcntU64 a)) := by
  simp only [aI64Popcnt, aOfU64, alien_aBitInRange_of_u64, ite_true, aU64OfInt_aOfU64,
    aOfInt, aPopcntU64]

theorem aI64Ctz_aOfU64 [AValModel] (a : UInt64) :
    aI64Ctz (aOfU64 a) = aOfInt (Int.ofNat (aCtzU64 a)) := by
  simp only [aI64Ctz, aOfU64, alien_aBitInRange_of_u64, ite_true, aU64OfInt_aOfU64,
    aOfInt, aCtzU64]

theorem aI64Clz_aOfU64 [AValModel] (a : UInt64) :
    aI64Clz (aOfU64 a) = aOfInt (Int.ofNat (aClzU64 a)) := by
  simp only [aI64Clz, aOfU64, alien_aBitInRange_of_u64, ite_true, aU64OfInt_aOfU64,
    aOfInt, aClzU64]

/-! ## Section 5: Family 2 - Packed Vector, Boxed Vector, and Indexed String Access -/

def aNormIdx (n : Nat) (i : Int) : Option Nat :=
  let r := if i < 0 then i + Int.ofNat n else i
  if 0 <= r /\ r < Int.ofNat n then some r.toNat else none

def aArrGetI {a : Type} (arr : Array a) (i : Int) (d : a) : a :=
  match aNormIdx arr.size i with | some k => arr.getD k d | none => d

def aArrTakeI {a : Type} (arr : Array a) (i : Int) : Array a :=
  if i < 0 || arr.size < i.toNat then #[] else arr.extract 0 i.toNat

def aArrDropI {a : Type} (arr : Array a) (i : Int) : Array a :=
  if i < 0 || arr.size < i.toNat then #[] else arr.extract i.toNat arr.size

def aArrSetI {a : Type} (arr : Array a) (i : Int) (v : a) : Array a :=
  match aNormIdx arr.size i with | some k => arr.setIfInBounds k v | none => arr

def aU8ArrRef (a : Array UInt8) (i : Nat) : UInt8 := a.getD i 0
def aU8ArrSet (a : Array UInt8) (i : Nat) (v : UInt8) : Array UInt8 := a.setIfInBounds i v
def aI32ArrRef (a : Array Int32) (i : Nat) : Int32 := a.getD i 0
def aI32ArrSet (a : Array Int32) (i : Nat) (v : Int32) : Array Int32 := a.setIfInBounds i v
def aI64ArrRef (a : Array Int64) (i : Nat) : Int64 := a.getD i 0
def aI64ArrSet (a : Array Int64) (i : Nat) (v : Int64) : Array Int64 := a.setIfInBounds i v
def aU8ArrRefI (a : Array UInt8) (i : Int) : UInt8 := aArrGetI a i 0
def aU8ArrSetI (a : Array UInt8) (i : Int) (v : UInt8) : Array UInt8 := aArrSetI a i v
def aI32ArrRefI (a : Array Int32) (i : Int) : Int32 := aArrGetI a i 0
def aI32ArrSetI (a : Array Int32) (i : Int) (v : Int32) : Array Int32 := aArrSetI a i v
def aI64ArrRefI (a : Array Int64) (i : Int) : Int64 := aArrGetI a i 0
def aI64ArrSetI (a : Array Int64) (i : Int) (v : Int64) : Array Int64 := aArrSetI a i v

theorem aU8ArrSet_size (a : Array UInt8) (i : Nat) (v : UInt8) :
    (aU8ArrSet a i v).size = a.size := by
  simp only [aU8ArrSet, Array.size_setIfInBounds]

theorem aI32ArrSet_size (a : Array Int32) (i : Nat) (v : Int32) :
    (aI32ArrSet a i v).size = a.size := by
  simp only [aI32ArrSet, Array.size_setIfInBounds]

theorem aI64ArrSet_size (a : Array Int64) (i : Nat) (v : Int64) :
    (aI64ArrSet a i v).size = a.size := by
  simp only [aI64ArrSet, Array.size_setIfInBounds]

theorem aU8VecLen_aOfU8Arr (a : Array UInt8) :
    aU8VecLen (aOfU8Arr a) = aOfInt (Int.ofNat a.size) := by
  simp only [aU8VecLen, aOfU8Arr, aOfInt, List.length_map, Array.length_toList, Int.ofNat_eq_natCast]

theorem aI32VecLen_aOfI32Arr (a : Array Int32) :
    aI32VecLen (aOfI32Arr a) = aOfInt (Int.ofNat a.size) := by
  simp only [aI32VecLen, aOfI32Arr, aOfInt, List.length_map, Array.length_toList, Int.ofNat_eq_natCast]

theorem aI64VecLen_aOfI64Arr (a : Array Int64) :
    aI64VecLen (aOfI64Arr a) = aOfInt (Int.ofNat a.size) := by
  simp only [aI64VecLen, aOfI64Arr, aOfInt, List.length_map, Array.length_toList, Int.ofNat_eq_natCast]

theorem aVecLen_aOfBoxedVec {a : Type} (f : a -> AVal) (v : Array a) :
    aVecLen (aOfBoxedVec f v) = aOfInt (Int.ofNat v.size) := by
  simp only [aVecLen, aOfBoxedVec, aOfInt, List.length_map, Array.length_toList, Int.ofNat_eq_natCast]

theorem aLen_aOfStr (s : Array UInt8) :
    aLen (aOfStr s) = aOfInt (Int.ofNat s.size) := by
  simp only [aLen, aOfStr, aOfInt, Array.length_toList]

theorem aLen_aOfU8Arr (a : Array UInt8) :
    aLen (aOfU8Arr a) = aOfInt (Int.ofNat a.size) := by
  simp only [aLen, aOfU8Arr, aOfInt, List.length_map, Array.length_toList, Int.ofNat_eq_natCast]

theorem aLen_aOfI32Arr (a : Array Int32) :
    aLen (aOfI32Arr a) = aOfInt (Int.ofNat a.size) := by
  simp only [aLen, aOfI32Arr, aOfInt, List.length_map, Array.length_toList, Int.ofNat_eq_natCast]

theorem aLen_aOfI64Arr (a : Array Int64) :
    aLen (aOfI64Arr a) = aOfInt (Int.ofNat a.size) := by
  simp only [aLen, aOfI64Arr, aOfInt, List.length_map, Array.length_toList, Int.ofNat_eq_natCast]

theorem aLen_aOfBoxedVec {a : Type} (f : a -> AVal) (v : Array a) :
    aLen (aOfBoxedVec f v) = aOfInt (Int.ofNat v.size) := by
  simp only [aLen, aOfBoxedVec, aOfInt, List.length_map, Array.length_toList, Int.ofNat_eq_natCast]

private theorem aLenAcc_aList (xs : List AVal) (n : Int) :
    aLenAcc (aList xs) n = Int.ofNat xs.length + n := by
  induction xs generalizing n with
  | nil => simp only [aList, aLenAcc, List.length_nil, Int.ofNat_eq_natCast]; omega
  | cons h t ih =>
    simp only [aList, aLenAcc, List.length_cons, ih, Int.ofNat_eq_natCast]
    omega

theorem aLen_aOfList {a : Type} (f : a -> AVal) (xs : List a) :
    aLen (aOfList f xs) = aOfInt (Int.ofNat xs.length) := by
  cases xs with
  | nil => rfl
  | cons h t =>
    simp only [aOfList, List.map_cons, aList, aLen, aLenAcc, aLenAcc_aList,
      List.length_map, List.length_cons, aOfInt, Int.ofNat_eq_natCast]
    congr 1

private theorem array_getD_eq_getElem {a : Type} (arr : Array a) (i : Nat) (d : a) (hi : i < arr.size) :
    arr.getD i d = arr[i] := by
  simp only [Array.getD, hi, dite_true]
  rfl

theorem aU8VecRef_aOfU8Arr [AValModel] (a : Array UInt8) (i : Nat) (hi : i < a.size) :
    aU8VecRef (aOfU8Arr a) (AVal.int (Int.ofNat i)) = aOfU8 (aU8ArrRef a i) := by
  simp only [aU8VecRef, aOfU8Arr, aU8ArrRef, aOfU8, Int.ofNat_eq_natCast]
  have h1 : Not ((i : Int) < 0) := by omega
  simp only [h1, ite_false, Int.toNat_natCast, List.getElem?_map, Array.getElem?_toList,
    Array.getElem?_eq_getElem hi, Option.map_some, array_getD_eq_getElem _ _ _ hi]
  have hu := alien_u8Wrap_of_u8 a[i]
  simp only [Int.ofNat_eq_natCast] at hu
  rw [hu]

theorem aI32VecRef_aOfI32Arr [AValModel] (a : Array Int32) (i : Nat) (hi : i < a.size) :
    aI32VecRef (aOfI32Arr a) (AVal.int (Int.ofNat i)) = aOfI32 (aI32ArrRef a i) := by
  simp only [aI32VecRef, aOfI32Arr, aI32ArrRef, aOfI32, Int.ofNat_eq_natCast]
  have h1 : Not ((i : Int) < 0) := by omega
  simp only [h1, ite_false, Int.toNat_natCast, List.getElem?_map, Array.getElem?_toList,
    Array.getElem?_eq_getElem hi, Option.map_some, array_getD_eq_getElem _ _ _ hi]
  rw [alien_i32Wrap_of_i32]

theorem aI64VecRef_aOfI64Arr [AValModel] (a : Array Int64) (i : Nat) (hi : i < a.size) :
    aI64VecRef (aOfI64Arr a) (AVal.int (Int.ofNat i)) = aOfI64 (aI64ArrRef a i) := by
  simp only [aI64VecRef, aOfI64Arr, aI64ArrRef, aOfI64, Int.ofNat_eq_natCast]
  have h1 : Not ((i : Int) < 0) := by omega
  simp only [h1, ite_false, Int.toNat_natCast, List.getElem?_map, Array.getElem?_toList,
    Array.getElem?_eq_getElem hi, Option.map_some, array_getD_eq_getElem _ _ _ hi]

theorem aU8VecSet_aOfU8Arr [AValModel] (a : Array UInt8) (i : Nat) (v : UInt8) (hi : i < a.size) :
    aU8VecSet (aOfU8Arr a) (AVal.int (Int.ofNat i)) (aOfU8 v) = aOfU8Arr (aU8ArrSet a i v) := by
  have hv := alien_u8_toNat_lt v
  simp only [aU8VecSet, aOfU8Arr, aOfU8, aU8ArrSet, Int.ofNat_eq_natCast]
  have h1 : Not ((i : Int) < 0) := by omega
  have h2 : Not ((i : Int) >= ((a.toList.map (fun b : UInt8 => (b.toNat : Int))).length : Int)) := by
    simp only [List.length_map, Array.length_toList]; omega
  have h3 : Not ((v.toNat : Int) < 0) := by omega
  have h4 : Not ((v.toNat : Int) > 255) := by omega
  have hu := alien_u8Wrap_of_u8 v
  simp only [Int.ofNat_eq_natCast] at hu
  simp only [h1, h2, h3, h4, decide_false, Bool.or_false, Bool.false_eq_true, ite_false,
    Int.toNat_natCast, hu, Array.toList_setIfInBounds, List.map_set]

theorem aI32VecSet_aOfI32Arr [AValModel] (a : Array Int32) (i : Nat) (v : Int32) (hi : i < a.size) :
    aI32VecSet (aOfI32Arr a) (AVal.int (Int.ofNat i)) (aOfI32 v) = aOfI32Arr (aI32ArrSet a i v) := by
  have hv := alien_i32_bounds v
  simp only [aI32VecSet, aOfI32Arr, aOfI32, aI32ArrSet, Int.ofNat_eq_natCast]
  have h1 : Not ((i : Int) < 0) := by omega
  have h2 : Not ((i : Int) >= ((a.toList.map Int32.toInt).length : Int)) := by
    simp only [List.length_map, Array.length_toList]; omega
  have h3 : Not (v.toInt < -2147483648) := by omega
  have h4 : Not (v.toInt > 2147483647) := by omega
  simp only [h1, h2, h3, h4, decide_false, Bool.or_false, Bool.false_eq_true, ite_false,
    Int.toNat_natCast, alien_i32Wrap_of_i32, Array.toList_setIfInBounds, List.map_set]

theorem aI64VecSet_aOfI64Arr [AValModel] (a : Array Int64) (i : Nat) (v : Int64) (hi : i < a.size) :
    aI64VecSet (aOfI64Arr a) (AVal.int (Int.ofNat i)) (aOfI64 v) = aOfI64Arr (aI64ArrSet a i v) := by
  simp only [aI64VecSet, aOfI64Arr, aOfI64, aI64ArrSet, Int.ofNat_eq_natCast]
  have h1 : Not ((i : Int) < 0) := by omega
  have h2 : Not ((i : Int) >= ((a.toList.map Int64.toInt).length : Int)) := by
    simp only [List.length_map, Array.length_toList]; omega
  simp only [h1, h2, decide_false, Bool.or_false, Bool.false_eq_true, ite_false,
    Int.toNat_natCast, Array.toList_setIfInBounds, List.map_set]

def aStrByteAt (s : Array UInt8) (i : Nat) : UInt8 := s.getD i 0
def aStrByteAtI (s : Array UInt8) (i : Int) : UInt8 := aArrGetI s i 0
def aStrU16At (s : Array UInt8) (o : Nat) : Int :=
  Int.ofNat ((s.getD o 0).toNat + 256 * (s.getD (o + 1) 0).toNat)
def aStrU16AtI (s : Array UInt8) (o : Int) : Int := if o < 0 then 0 else aStrU16At s o.toNat
def aStrU32At (s : Array UInt8) (o : Nat) : Int :=
  Int.ofNat ((s.getD o 0).toNat + 256 * ((s.getD (o + 1) 0).toNat +
    256 * ((s.getD (o + 2) 0).toNat + 256 * (s.getD (o + 3) 0).toNat)))
def aStrU32AtI (s : Array UInt8) (o : Int) : Int := if o < 0 then 0 else aStrU32At s o.toNat
def aStrU64At (s : Array UInt8) (o : Nat) : UInt64 :=
  UInt64.ofNat ((s.getD o 0).toNat + 256 * ((s.getD (o + 1) 0).toNat +
    256 * ((s.getD (o + 2) 0).toNat + 256 * ((s.getD (o + 3) 0).toNat +
      256 * ((s.getD (o + 4) 0).toNat + 256 * ((s.getD (o + 5) 0).toNat +
        256 * ((s.getD (o + 6) 0).toNat + 256 * (s.getD (o + 7) 0).toNat)))))))
def aStrU64AtI (s : Array UInt8) (o : Int) : UInt64 := if o < 0 then 0 else aStrU64At s o.toNat

theorem aStrByteAtI_eq (s : Array UInt8) (i : Int) (h0 : 0 <= i) (hlt : i < Int.ofNat s.size) :
    aStrByteAtI s i = aStrByteAt s i.toNat := by
  have h1 : Not (i < 0) := by omega
  simp only [aStrByteAtI, aStrByteAt, aArrGetI, aNormIdx, h1, ite_false, h0, hlt, and_self, ite_true]

theorem aCharCodeAt_aOfStr (s : Array UInt8) (i : Nat)
    (hfix : alienInFix61 (Int.ofNat i)) (hi : i < s.size) :
    aCharCodeAt (aOfStr s) (AVal.int (Int.ofNat i)) = aOfU8 (aStrByteAt s i) := by
  simp only [aCharCodeAt, aOfStr, aOfU8, aStrByteAt, alien_isFix_of_bounds hfix,
    Bool.not_true, Bool.false_eq_true, ite_false]
  simp only [Int.ofNat_eq_natCast]
  have h1 : Not ((i : Int) < 0) := by omega
  simp only [h1, ite_false, Int.toNat_natCast, Array.getElem?_toList,
    Array.getElem?_eq_getElem hi, array_getD_eq_getElem _ _ _ hi]

private theorem list_take_drop_2 {a : Type} (xs : List a) (o : Nat) (h : o + 2 <= xs.length) :
    (xs.drop o).take 2 = [xs[o]'(by omega), xs[o + 1]'(by omega)] := by
  apply List.ext_getElem
  . simp [List.length_take, List.length_drop]; omega
  . intro j hj1 hj2
    have hj : j = 0 \/ j = 1 := by simp at hj2; omega
    rcases hj with rfl | rfl <;> simp

private theorem list_take_drop_4 {a : Type} (xs : List a) (o : Nat) (h : o + 4 <= xs.length) :
    (xs.drop o).take 4 =
      [xs[o]'(by omega), xs[o + 1]'(by omega), xs[o + 2]'(by omega), xs[o + 3]'(by omega)] := by
  apply List.ext_getElem
  . simp [List.length_take, List.length_drop]; omega
  . intro j hj1 hj2
    have hj : j = 0 \/ j = 1 \/ j = 2 \/ j = 3 := by simp at hj2; omega
    rcases hj with rfl | rfl | rfl | rfl <;> simp

private theorem list_take_drop_8 {a : Type} (xs : List a) (o : Nat) (h : o + 8 <= xs.length) :
    (xs.drop o).take 8 =
      [xs[o]'(by omega), xs[o + 1]'(by omega), xs[o + 2]'(by omega), xs[o + 3]'(by omega),
       xs[o + 4]'(by omega), xs[o + 5]'(by omega), xs[o + 6]'(by omega), xs[o + 7]'(by omega)] := by
  apply List.ext_getElem
  . simp [List.length_take, List.length_drop]; omega
  . intro j hj1 hj2
    have hj : j = 0 \/ j = 1 \/ j = 2 \/ j = 3 \/ j = 4 \/ j = 5 \/ j = 6 \/ j = 7 := by
      simp at hj2; omega
    rcases hj with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> simp

theorem aBytesU16At_aOfStr (s : Array UInt8) (o : Nat)
    (hfix : alienInFix61 (Int.ofNat o)) (ho : o + 2 <= s.size) :
    aBytesU16At (aOfStr s) (AVal.int (Int.ofNat o)) = aOfInt (aStrU16At s o) := by
  simp only [aBytesU16At, aBytesLoad, aOfStr, aOfInt, aStrU16At,
    alien_isFix_of_bounds hfix, Bool.not_true, Bool.false_eq_true, ite_false]
  simp only [Int.ofNat_eq_natCast, Int.toNat_natCast]
  have h1 : Not ((o : Int) < 0 \/ s.toList.length < o + 2) := by
    simp only [Array.length_toList]; omega
  simp only [h1, ite_false]
  rw [list_take_drop_2 s.toList o (by simp [Array.length_toList]; omega)]
  simp only [aLeNat, Nat.mul_zero, Nat.add_zero,
    array_getD_eq_getElem _ _ _ (by omega : o < s.size),
    array_getD_eq_getElem _ _ _ (by omega : o + 1 < s.size), Array.getElem_toList]

theorem aBytesU32At_aOfStr (s : Array UInt8) (o : Nat)
    (hfix : alienInFix61 (Int.ofNat o)) (ho : o + 4 <= s.size) :
    aBytesU32At (aOfStr s) (AVal.int (Int.ofNat o)) = aOfInt (aStrU32At s o) := by
  simp only [aBytesU32At, aBytesLoad, aOfStr, aOfInt, aStrU32At,
    alien_isFix_of_bounds hfix, Bool.not_true, Bool.false_eq_true, ite_false]
  simp only [Int.ofNat_eq_natCast, Int.toNat_natCast]
  have h1 : Not ((o : Int) < 0 \/ s.toList.length < o + 4) := by
    simp only [Array.length_toList]; omega
  simp only [h1, ite_false]
  rw [list_take_drop_4 s.toList o (by simp [Array.length_toList]; omega)]
  simp only [aLeNat, Nat.mul_zero, Nat.add_zero,
    array_getD_eq_getElem _ _ _ (by omega : o < s.size),
    array_getD_eq_getElem _ _ _ (by omega : o + 1 < s.size),
    array_getD_eq_getElem _ _ _ (by omega : o + 2 < s.size),
    array_getD_eq_getElem _ _ _ (by omega : o + 3 < s.size),
    Array.getElem_toList]

theorem aBytesU64At_aOfStr (s : Array UInt8) (o : Nat)
    (hfix : alienInFix61 (Int.ofNat o)) (ho : o + 8 <= s.size) :
    aBytesU64At (aOfStr s) (AVal.int (Int.ofNat o)) = aOfU64 (aStrU64At s o) := by
  simp only [aBytesU64At, aBytesLoad, aOfStr, aOfU64, aStrU64At,
    alien_isFix_of_bounds hfix, Bool.not_true, Bool.false_eq_true, ite_false]
  simp only [Int.ofNat_eq_natCast, Int.toNat_natCast]
  have h1 : Not ((o : Int) < 0 \/ s.toList.length < o + 8) := by
    simp only [Array.length_toList]; omega
  simp only [h1, ite_false]
  rw [list_take_drop_8 s.toList o (by simp [Array.length_toList]; omega)]
  simp only [aLeNat, Nat.mul_zero, Nat.add_zero,
    array_getD_eq_getElem _ _ _ (by omega : o < s.size),
    array_getD_eq_getElem _ _ _ (by omega : o + 1 < s.size),
    array_getD_eq_getElem _ _ _ (by omega : o + 2 < s.size),
    array_getD_eq_getElem _ _ _ (by omega : o + 3 < s.size),
    array_getD_eq_getElem _ _ _ (by omega : o + 4 < s.size),
    array_getD_eq_getElem _ _ _ (by omega : o + 5 < s.size),
    array_getD_eq_getElem _ _ _ (by omega : o + 6 < s.size),
    array_getD_eq_getElem _ _ _ (by omega : o + 7 < s.size),
    Array.getElem_toList]
  have b0 := alien_u8_toNat_lt s[o]
  have b1 := alien_u8_toNat_lt s[o + 1]
  have b2 := alien_u8_toNat_lt s[o + 2]
  have b3 := alien_u8_toNat_lt s[o + 3]
  have b4 := alien_u8_toNat_lt s[o + 4]
  have b5 := alien_u8_toNat_lt s[o + 5]
  have b6 := alien_u8_toNat_lt s[o + 6]
  have b7 := alien_u8_toNat_lt s[o + 7]
  rw [UInt64.toNat_ofNat', Nat.mod_eq_of_lt (by omega)]

/-! ## Section 6: Family 4 - Fuel Elimination, Structural Folds, and WF Measures -/

theorem alien_nat_fold_zero {a : Type} (f : (i : Nat) -> i < 0 -> a -> a) (init : a) :
    Nat.fold 0 f init = init := rfl

theorem alien_nat_fold_succ {a : Type} (n : Nat) (f : (i : Nat) -> i < n + 1 -> a -> a) (init : a) :
    Nat.fold (n + 1) f init = f n (Nat.lt_succ_self n) (Nat.fold n (fun i h => f i (Nat.lt_succ_of_lt h)) init) :=
  rfl

theorem alien_nat_fold_left_step {a : Type} (n : Nat) (step : Nat -> a -> a) (init : a) :
    Nat.fold (n + 1) (fun i _ acc => step i acc) init =
      Nat.fold n (fun i _ acc => step (i + 1) acc) (step 0 init) := by
  induction n generalizing init with
  | zero => rfl
  | succ k ih =>
    rw [Nat.fold_succ]
    rw [ih]
    rw [Nat.fold_succ]

theorem alien_nat_fold_invariant {a : Type} (P : Nat -> a -> Prop) (n : Nat)
    (step : Nat -> a -> a) (init : a)
    (h0 : P 0 init)
    (hstep : forall i acc, i < n -> P i acc -> P (i + 1) (step i acc)) :
    P n (Nat.fold n (fun i _ acc => step i acc) init) := by
  induction n with
  | zero => exact h0
  | succ k ih =>
    rw [Nat.fold_succ]
    exact hstep k _ (Nat.lt_succ_self k) (ih (fun i acc hi => hstep i acc (Nat.lt_succ_of_lt hi)))

theorem alien_list_foldl_invariant {a b : Type} (P : b -> Prop) (f : b -> a -> b)
    (xs : List a) (init : b)
    (h0 : P init) (hstep : forall acc x, P acc -> List.Mem x xs -> P (f acc x)) :
    P (xs.foldl f init) := by
  induction xs generalizing init with
  | nil => exact h0
  | cons x xs ih =>
    apply ih (f init x) (hstep init x h0 (List.Mem.head xs))
    intro acc y hacc hy
    exact hstep acc y hacc (List.Mem.tail x hy)

theorem alien_array_foldl_invariant {a b : Type} (P : b -> Prop) (f : b -> a -> b)
    (arr : Array a) (init : b)
    (h0 : P init) (hstep : forall acc x, P acc -> List.Mem x arr.toList -> P (f acc x)) :
    P (arr.foldl f init) := by
  rw [<- Array.foldl_toList]
  exact alien_list_foldl_invariant P f arr.toList init h0 hstep

theorem wf_int_countup (i hi step : Int) (hstep : 0 < step) (hlt : i < hi) :
    (hi - (i + step)).toNat < (hi - i).toNat := by
  omega

theorem wf_int_countdown (i lo step : Int) (hstep : 0 < step) (hgt : lo < i) :
    ((i - step) - lo).toNat < (i - lo).toNat := by
  omega

theorem wf_fx61_countup (i hi step : Int) (hstep : 0 < step) (hlt : i < hi)
    (hfx : alienInFix61 (i + step)) :
    (hi - aFxWrap (i + step)).toNat < (hi - i).toNat := by
  rw [alien_fxWrap_of_bounds hfx]
  omega

theorem wf_fx61_countdown (i lo step : Int) (hstep : 0 < step) (hgt : lo < i)
    (hfx : alienInFix61 (i - step)) :
    (aFxWrap (i - step) - lo).toNat < (i - lo).toNat := by
  rw [alien_fxWrap_of_bounds hfx]
  omega

theorem wf_u64_shr (x : UInt64) (s : UInt64) (hx : 0 < x.toNat) (hs : 0 < (s &&& 63).toNat) :
    (x >>> (s &&& 63)).toNat < x.toNat := by
  have h1 : (x >>> (s &&& 63)).toNat = x.toNat / 2 ^ ((s &&& 63).toNat % 64) := by
    simp only [UInt64.toNat_shiftRight, Nat.shiftRight_eq_div_pow]
  rw [h1]
  have hlt64 : (s &&& 63).toNat < 64 := by
    have : (s &&& 63).toNat = s.toNat &&& 63 := rfl
    rw [this]
    exact Nat.and_lt_two_pow (n := 6) s.toNat (by omega)
  rw [Nat.mod_eq_of_lt hlt64]
  have h2 : 1 < 2 ^ (s &&& 63).toNat := Nat.one_lt_two_pow (by omega)
  exact Nat.div_lt_self hx h2

/-! ## Section 7: Family 5 - Byte & Bitwise Equivalence Lemmas -/

theorem alien_aLeNat_two (b0 b1 : UInt8) :
    aLeNat [b0, b1] = b0.toNat + 256 * b1.toNat := by
  simp only [aLeNat, Nat.mul_zero, Nat.add_zero]

theorem alien_aLeNat_four (b0 b1 b2 b3 : UInt8) :
    aLeNat [b0, b1, b2, b3] =
      b0.toNat + 256 * (b1.toNat + 256 * (b2.toNat + 256 * b3.toNat)) := by
  simp only [aLeNat, Nat.mul_zero, Nat.add_zero]

theorem alien_mod_256_lt (n : Nat) : n % 256 < 256 := Nat.mod_lt n (by omega)

theorem alien_u64_and_mask_lt (x : UInt64) (k : Nat) (hk : k < 64) :
    (x &&& UInt64.ofNat (2 ^ k - 1)).toNat < 2 ^ k := by
  have hp : 2 ^ k <= 18446744073709551616 := by
    have : 2 ^ k <= 2 ^ 64 := Nat.pow_le_pow_right (by omega) (by omega)
    omega
  have hpos : 0 < 2 ^ k := Nat.two_pow_pos k
  have hm : (UInt64.ofNat (2 ^ k - 1)).toNat = 2 ^ k - 1 := by
    rw [UInt64.toNat_ofNat', Nat.mod_eq_of_lt (by omega)]
  have hEq : (x &&& UInt64.ofNat (2 ^ k - 1)).toNat = x.toNat &&& (UInt64.ofNat (2 ^ k - 1)).toNat := rfl
  rw [hEq, hm]
  exact Nat.and_lt_two_pow x.toNat (by omega)

/-! ## Section 8: Family 6 - Struct, Tuple, and Option Projection Lemmas -/

theorem aIsTuple_aOfTuple1 {a : Type} (f1 : a -> AVal) (x : a) :
    aIsTuple 1 (aOfTuple1 f1 x) = true := rfl

theorem aIsTuple_aOfTuple2 {a b : Type} (f1 : a -> AVal) (f2 : b -> AVal) (p : Prod a b) :
    aIsTuple 2 (aOfTuple2 f1 f2 p) = true := rfl

theorem aIsTuple_aOfTuple3 {a b c : Type} (f1 : a -> AVal) (f2 : b -> AVal) (f3 : c -> AVal)
    (p : Prod a (Prod b c)) : aIsTuple 3 (aOfTuple3 f1 f2 f3 p) = true := rfl

theorem aIsTuple_aOfTuple4 {a b c d : Type} (f1 : a -> AVal) (f2 : b -> AVal) (f3 : c -> AVal)
    (f4 : d -> AVal) (p : Prod a (Prod b (Prod c d))) :
    aIsTuple 4 (aOfTuple4 f1 f2 f3 f4 p) = true := rfl

theorem aIsOpt_aOfOpt_none {a : Type} (p : AVal -> Bool) (f : a -> AVal) :
    aIsOpt p (aOfOpt f none) = true := rfl

theorem aIsOpt_aOfOpt_some {a : Type} (p : AVal -> Bool) (f : a -> AVal) (x : a)
    (hne : Ne (f x) AVal.nil) (hp : p (f x) = true) :
    aIsOpt p (aOfOpt f (some x)) = true := by
  simp only [aOfOpt]
  cases hfx : f x with
  | nil => exact absurd hfx hne
  | _ => simpa [aIsOpt, hfx] using hp

theorem aIsRawStruct_of_rawStruct (k : Nat) (tag : String) (fs : List AVal) :
    aIsRawStruct k tag fs.length (AVal.rawStruct k tag fs) = true := by
  simp only [aIsRawStruct, decide_eq_true_eq, and_self]

theorem aIsBoxedStruct_of_vec (tag : String) (fs : List AVal) :
    aIsBoxedStruct tag fs.length (AVal.vec (AVal.sym tag :: fs)) = true := by
  simp only [aIsBoxedStruct, decide_eq_true_eq, and_self]

theorem aRawStruct_vecRef [AValModel] (k : Nat) (tag : String) (fs : List AVal) (idx : Nat)
    (hi : idx < fs.length) (hne : forall e, Ne fs[idx] (AVal.err e)) :
    aVecRef (AVal.rawStruct k tag fs) (AVal.int (Int.ofNat (idx + 1))) = fs[idx] := by
  simp only [aVecRef, Int.ofNat_eq_natCast]
  have h1 : Not (((idx + 1 : Nat) : Int) < 0) := by omega
  simp only [h1, ite_false, Int.toNat_natCast, List.getElem?_cons_succ,
    List.getElem?_eq_getElem hi]

theorem aBoxedStruct_vecRef [AValModel] (tag : String) (fs : List AVal) (idx : Nat)
    (hi : idx < fs.length) (hne : forall e, Ne fs[idx] (AVal.err e)) :
    aVecRef (AVal.vec (AVal.sym tag :: fs)) (AVal.int (Int.ofNat (idx + 1))) = fs[idx] := by
  simp only [aVecRef, Int.ofNat_eq_natCast]
  have h1 : Not (((idx + 1 : Nat) : Int) < 0) := by omega
  simp only [h1, ite_false, Int.toNat_natCast, List.getElem?_cons_succ,
    List.getElem?_eq_getElem hi]

theorem aVecRef_aOfBoxedVec [AValModel] {a : Type} (f : a -> AVal) (v : Array a) (i : Nat)
    (hi : i < v.size) (hne : forall e, Ne (f v[i]) (AVal.err e)) :
    aVecRef (aOfBoxedVec f v) (AVal.int (Int.ofNat i)) = f v[i] := by
  simp only [aVecRef, aOfBoxedVec, Int.ofNat_eq_natCast]
  have h1 : Not ((i : Int) < 0) := by omega
  simp only [h1, ite_false, Int.toNat_natCast, List.getElem?_map, Array.getElem?_toList,
    Array.getElem?_eq_getElem hi, Option.map_some]

theorem aVecSet_aOfBoxedVec [AValModel] {a : Type} (f : a -> AVal) (v : Array a) (i : Nat) (x : a)
    (hi : i < v.size) :
    aVecSet (aOfBoxedVec f v) (AVal.int (Int.ofNat i)) (f x) = aOfBoxedVec f (v.setIfInBounds i x) := by
  simp only [aVecSet, aOfBoxedVec, Int.ofNat_eq_natCast]
  have h1 : Not ((i : Int) < 0) := by omega
  have h2 : Not ((i : Int) >= ((v.toList.map f).length : Int)) := by
    simp only [List.length_map, Array.length_toList]; omega
  simp only [h1, h2, decide_false, Bool.or_false, Bool.false_eq_true, ite_false,
    Int.toNat_natCast, Array.toList_setIfInBounds, List.map_set]

theorem aAdd_aOfInt (a b : Int) : aAdd (aOfInt a) (aOfInt b) = aOfInt (a + b) := rfl
theorem aSub_aOfInt (a b : Int) : aSub (aOfInt a) (aOfInt b) = aOfInt (a - b) := rfl
theorem aMul_aOfInt (a b : Int) : aMul (aOfInt a) (aOfInt b) = aOfInt (a * b) := rfl
theorem aDiv_aOfInt (a b : Int) (hb : Ne b 0) :
    aDiv (aOfInt a) (aOfInt b) = aOfInt (Int.fdiv a b) := by
  have hb0 : (b == 0) = false := beq_false_of_ne hb
  simp only [aDiv, aOfInt, hb0, Bool.false_eq_true, ite_false]
theorem aMod_aOfInt (a b : Int) (hb : Ne b 0) :
    aMod (aOfInt a) (aOfInt b) = aOfInt (Int.fmod a b) := by
  have hb0 : (b == 0) = false := beq_false_of_ne hb
  simp only [aMod, aOfInt, hb0, Bool.false_eq_true, ite_false]
theorem aLt_aOfInt (a b : Int) : aLt (aOfInt a) (aOfInt b) = aOfBool (decide (a < b)) := rfl
theorem aGt_aOfInt (a b : Int) : aGt (aOfInt a) (aOfInt b) = aOfBool (decide (a > b)) := rfl
theorem aLe_aOfInt (a b : Int) : aLe (aOfInt a) (aOfInt b) = aOfBool (decide (a <= b)) := rfl
theorem aGe_aOfInt (a b : Int) : aGe (aOfInt a) (aOfInt b) = aOfBool (decide (a >= b)) := rfl
theorem aNumEq_aOfInt (a b : Int) : aNumEq (aOfInt a) (aOfInt b) = aOfBool (decide (a = b)) := rfl
theorem aNot_aOfBool (b : Bool) : aNot (aOfBool b) = aOfBool (!b) := by
  cases b <;> rfl
theorem aCons_aOfPair {a b : Type} (f : a -> AVal) (g : b -> AVal) (x : a) (y : b) :
    aCons (f x) (g y) = aOfPair f g (x, y) := rfl
theorem aCar_aOfPair [AValModel] {a b : Type} (f : a -> AVal) (g : b -> AVal) (p : Prod a b) :
    aCar (aOfPair f g p) = f p.1 := rfl
theorem aCdr_aOfPair [AValModel] {a b : Type} (f : a -> AVal) (g : b -> AVal) (p : Prod a b) :
    aCdr (aOfPair f g p) = g p.2 := rfl
theorem aCar_aOfList_cons [AValModel] {a : Type} (f : a -> AVal) (x : a) (xs : List a) :
    aCar (aOfList f (x :: xs)) = f x := rfl
theorem aCdr_aOfList_cons [AValModel] {a : Type} (f : a -> AVal) (x : a) (xs : List a) :
    aCdr (aOfList f (x :: xs)) = aOfList f xs := rfl
theorem aNull_aOfList_nil {a : Type} (f : a -> AVal) : aNull (aOfList f []) = aOfBool true := rfl
theorem aNull_aOfList_cons {a : Type} (f : a -> AVal) (x : a) (xs : List a) :
    aNull (aOfList f (x :: xs)) = aOfBool false := rfl

theorem aI64Popcnt_aOfI64 [AValModel] (x : Int64) :
    aI64Popcnt (aOfI64 x) = aOfInt (Int.ofNat (aPopcntU64 (aU64OfInt x.toInt))) := by
  simp only [aI64Popcnt, aOfI64, alien_aBitInRange_of_i64, ite_true, aOfInt, aPopcntU64]

theorem aI64Ctz_aOfI64 [AValModel] (x : Int64) :
    aI64Ctz (aOfI64 x) = aOfInt (Int.ofNat (aCtzU64 (aU64OfInt x.toInt))) := by
  simp only [aI64Ctz, aOfI64, alien_aBitInRange_of_i64, ite_true, aOfInt, aCtzU64]

theorem aI64Clz_aOfI64 [AValModel] (x : Int64) :
    aI64Clz (aOfI64 x) = aOfInt (Int.ofNat (aClzU64 (aU64OfInt x.toInt))) := by
  simp only [aI64Clz, aOfI64, alien_aBitInRange_of_i64, ite_true, aOfInt, aClzU64]

theorem alien_fx61_facts {n : Int} (hlo : -1152921504606846976 <= n) (hhi : n < 1152921504606846976) :
    aFxWrap n = n /\ aIsFix n = true /\ aIn61 (AVal.int n) = true /\ (Int64.ofInt n).toInt = n :=
  And.intro (alien_fxWrap_of_bounds (And.intro hlo hhi))
    (And.intro (alien_isFix_of_bounds (And.intro hlo hhi))
      (And.intro (alien_in61_of_bounds (And.intro hlo hhi))
        (alien_i64_ofInt_toInt (by omega) (by omega))))

theorem alien_aOfI64_ofInt_in61 {n : Int} (h : alienInFix61 n) :
    aOfI64 (Int64.ofInt n) = AVal.int n := by
  unfold alienInFix61 aFxHalf at h
  simp only [aOfI64, (alien_fx61_facts h.1 h.2).2.2.2]

theorem alien_aOfBool_eq_aTrue (b : Bool) : aOfBool b = aTrue <-> b = true := by
  cases b <;> simp [aOfBool, aBool]

theorem alien_aBool_or_ite (a b : Bool) :
    (if a = true then aBool a else aBool b) = aBool (a || b) := by
  cases a <;> rfl

theorem alien_aBool_and_ite (a b : Bool) :
    (if a = true then aBool b else AVal.nil) = aBool (a && b) := by
  cases a <;> rfl

theorem alien_fdiv_nonneg {a b : Int} (ha : 0 <= a) (hb : 0 < b) :
    Int.fdiv a b = a / b /\ 0 <= a / b /\ a / b <= a := by
  have h2 := Int.ediv_nonneg ha (by omega : 0 <= b)
  have h3 := Int.ediv_mul_le a (by omega : Ne b 0)
  have h4 := Int.mul_le_mul_of_nonneg_left (by omega : 1 <= b) h2
  exact And.intro (Int.fdiv_eq_ediv_of_nonneg a (by omega : 0 <= b)) (And.intro h2 (by omega))

theorem alien_fxWrap_ofNat {n : Nat} (h : n < 1152921504606846976) :
    aFxWrap (Int.ofNat n) = Int.ofNat n :=
  (alien_fx61_facts (by rw [Int.ofNat_eq_natCast]; omega) (by rw [Int.ofNat_eq_natCast]; omega)).1

theorem alien_emod_aFxModVal_ofNat {n : Nat} (h : n < 1152921504606846976) :
    (Int.emod (Int.ofNat n) aFxModVal).toNat = n := by
  change ((n : Int) % 2305843009213693952).toNat = n
  rw [Int.emod_eq_of_lt (by omega) (by omega), Int.toNat_natCast]

theorem alien_fxAndInt_mask_bounds (x : Int) (m : Nat) (hm : m < 1152921504606846976) :
    0 <= aFxAndInt x (Int.ofNat m) /\ aFxAndInt x (Int.ofNat m) <= Int.ofNat m := by
  have hle : (Int.emod x aFxModVal).toNat &&& m <= m := Nat.and_le_right
  unfold aFxAndInt
  rw [alien_emod_aFxModVal_ofNat hm, alien_fxWrap_ofNat (Nat.lt_of_le_of_lt hle hm)]
  simp only [Int.ofNat_eq_natCast]
  omega

theorem alien_fxShrInt_and_mask {v s k : Nat} (hv : v < 1152921504606846976)
    (hk : 2 ^ k <= 1152921504606846976) (hs : s < 64) :
    aFxAndInt (aFxShrInt (Int.ofNat v) (Int.ofNat s)) (Int.ofNat (2 ^ k - 1)) =
      Int.ofNat ((v / 2 ^ s) % 2 ^ k) := by
  have hq : v / 2 ^ s < 1152921504606846976 := Nat.lt_of_le_of_lt (Nat.div_le_self _ _) hv
  have hms : (Int.emod (aFxWrap (Int.ofNat s)) 64).toNat = s := by
    rw [alien_fxWrap_ofNat (by omega)]
    change ((s : Int) % 64).toNat = s
    rw [Int.emod_eq_of_lt (by omega) (by omega), Int.toNat_natCast]
  have hdiv : Int.fdiv (Int.ofNat v) ((2 : Int) ^ s) = Int.ofNat (v / 2 ^ s) := by
    rw [Int.fdiv_eq_ediv_of_nonneg _ (Int.pow_nonneg (by omega)), show (2 : Int) ^ s = Int.ofNat (2 ^ s) from rfl,
      Int.ofNat_eq_natCast, Int.ofNat_eq_natCast, <- Int.natCast_ediv]
    rfl
  have hm_lt : 2 ^ k - 1 < 1152921504606846976 := by
    have hp : 0 < 2 ^ k := Nat.two_pow_pos k
    omega
  have hr_lt : (v / 2 ^ s) % 2 ^ k < 1152921504606846976 :=
    Nat.lt_of_lt_of_le (Nat.mod_lt _ (Nat.two_pow_pos k)) hk
  simp only [aFxAndInt, aFxShrInt, hms, alien_fxWrap_ofNat hv, hdiv, alien_fxWrap_ofNat hq,
    alien_emod_aFxModVal_ofNat hq, alien_emod_aFxModVal_ofNat hm_lt,
    Nat.and_two_pow_sub_one_eq_mod, alien_fxWrap_ofNat hr_lt]

theorem alien_nat_xor_two_pow_add {k x : Nat} (hx : x < 2 ^ k) :
    (2 ^ k + x) ^^^ 2 ^ k = x := by
  apply Nat.eq_of_testBit_eq
  intro i
  rw [Nat.testBit_xor, Nat.testBit_two_pow, show 2 ^ k + x = 2 ^ k * 1 + x by omega,
    Nat.testBit_two_pow_mul_add 1 hx]
  by_cases h : i < k
  case pos =>
    simp [h, Nat.ne_of_gt h]
  case neg =>
    have hb1 : (1 : Nat).testBit (i - k) = decide (k = i) := by
      rw [show (1 : Nat) = 2 ^ 0 from rfl, Nat.testBit_two_pow]
      exact Bool.eq_iff_iff.mpr (by simp; omega)
    simp [h, hb1,
      Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hx (Nat.pow_le_pow_right (by omega) (by omega : k <= i)))]

theorem alien_fxXorInt_neg_half {x : Int} (hlo : -1152921504606846976 <= x) (hhi : x < 0) :
    aFxXorInt x (-1152921504606846976) = x + 1152921504606846976 := by
  let v : Nat := (x + 1152921504606846976).toNat
  have hv : Int.ofNat v = x + 1152921504606846976 := by
    simp only [v, Int.ofNat_eq_natCast]; omega
  unfold aFxXorInt
  rw [show Int.emod x aFxModVal = x + 2305843009213693952 by
      change x % 2305843009213693952 = _
      rw [<- Int.add_emod_right]
      exact Int.emod_eq_of_lt (by omega) (by omega),
    show (Int.emod (-1152921504606846976) aFxModVal).toNat = 2 ^ 60 by decide,
    show (x + 2305843009213693952).toNat = 2 ^ 60 + v by simp only [v]; omega,
    alien_nat_xor_two_pow_add (k := 60) (by simp only [v]; omega),
    alien_fxWrap_ofNat (by simp only [v]; omega)]
  exact hv

theorem alien_aIsFix61_aInt (x : Int) : aIsFix61 (AVal.int x) = aBool (aIsFix x) := by
  rw [aIsFix61, show decide (-1152921504606846976 <= x /\ x <= 1152921504606846975) = aIsFix x from
    Bool.eq_iff_iff.mpr (by simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega)]
  cases aIsFix x <;> rfl

theorem alien_aOfOpt_pair_tuple4 [AValModel] (a b : Option (Prod Int Int)) :
    (let pa := aOfOpt (aOfPair aOfInt aOfInt) a
     let pb := aOfOpt (aOfPair aOfInt aOfInt) b
     let r := if aTruth (let x := aNull pa; if aTruth x then x else aNull pb) then AVal.nil
       else AVal.vec [aCar pa, aCdr pa, aCar pb, aCdr pb]
     aGuardTy (aIsOpt (aIsTuple 4) r) r r) =
      aOfOpt (aOfTuple4 aOfInt aOfInt aOfInt aOfInt)
        (match a, b with | some p, some q => some (p.1, p.2, q.1, q.2) | _, _ => none) := by
  cases a <;> cases b <;> rfl

/-! ## Section 9: Shared Typed `u8-vec`, `i64-vec`, `Int.fdiv`/`fmod`, and Guard Lemmas -/

theorem alien_u8Wrap_of_range {b : Int} (h0 : 0 <= b) (h1 : b <= 255) : aU8Wrap b = b := by
  unfold aU8Wrap; exact Int.emod_eq_of_lt h0 (by omega)

theorem alien_u8Wrap_bounds (b : Int) : 0 <= aU8Wrap b /\ aU8Wrap b <= 255 := by
  unfold aU8Wrap; omega

theorem alien_u8Wrap_idemp (b : Int) : aU8Wrap (aU8Wrap b) = aU8Wrap b :=
  alien_u8Wrap_of_range (alien_u8Wrap_bounds b).1 (alien_u8Wrap_bounds b).2

theorem alien_u8Len_nonneg (xs : List Int) : 0 <= aU8VecLenTyped xs :=
  Int.natCast_nonneg xs.length

theorem alien_u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only
  split
  case isTrue => split <;> first | rfl | simp only [List.length_set]
  case isFalse => simp only [List.length_set]

theorem alien_u8Len_make (n v : Int) (hn : 0 <= n) :
    aU8VecLenTyped (aU8VecMakeTyped n v) = n := by
  unfold aU8VecLenTyped aU8VecMakeTyped
  simp only [show Not (n < 0) by omega, reduceIte, List.length_replicate, Int.ofNat_eq_natCast]; omega

theorem alien_u8Ref_bounds (xs : List Int) (i : Int) :
    0 <= aU8VecRefTyped xs i /\ aU8VecRefTyped xs i <= 255 := by
  unfold aU8VecRefTyped aU8Wrap; dsimp only; split <;> (try split) <;> omega

theorem alien_u8Ref_set_same (xs : List Int) (i v : Int) (hi0 : 0 <= i)
    (hi1 : i < aU8VecLenTyped xs) (hv0 : 0 <= v) (hv1 : v <= 255) :
    aU8VecRefTyped (aU8VecSetTyped xs i v) i = v := by
  rw [show aU8VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aU8VecRefTyped aU8VecSetTyped; have hlt : i.toNat < xs.length := by omega
  simp only [show Not (i < 0) by omega, reduceIte, List.getElem?_set_self hlt, Option.getD_some]
  rw [alien_u8Wrap_of_range hv0 hv1, alien_u8Wrap_of_range hv0 hv1]

theorem alien_u8Ref_set_same_wrap (xs : List Int) (i v : Int) (hi0 : 0 <= i)
    (hi1 : i < aU8VecLenTyped xs) :
    aU8VecRefTyped (aU8VecSetTyped xs i v) i = aU8Wrap v := by
  rw [show aU8VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aU8VecRefTyped aU8VecSetTyped; have hlt : i.toNat < xs.length := by omega
  simp only [show Not (i < 0) by omega, reduceIte, List.getElem?_set_self hlt, Option.getD_some]
  exact alien_u8Wrap_idemp v

theorem alien_u8Ref_set_ne (xs : List Int) (i j v : Int) (hi0 : 0 <= i) (hj0 : 0 <= j) (hne : Ne j i) :
    aU8VecRefTyped (aU8VecSetTyped xs i v) j = aU8VecRefTyped xs j := by
  unfold aU8VecRefTyped aU8VecSetTyped
  simp only [show Not (i < 0) by omega, show Not (j < 0) by omega, reduceIte,
             List.getElem?_set_ne (show Ne i.toNat j.toNat by omega)]

theorem alien_u8Ref_make (n v i : Int) (hi0 : 0 <= i) (hi1 : i < n) :
    aU8VecRefTyped (aU8VecMakeTyped n v) i = aU8Wrap v := by
  unfold aU8VecRefTyped aU8VecMakeTyped
  have hlt : i.toNat < n.toNat := by omega
  simp only [show Not (n < 0) by omega, show Not (i < 0) by omega, reduceIte,
             List.getElem?_replicate, hlt, Option.getD_some]
  exact alien_u8Wrap_idemp v

theorem alien_i64Len_nonneg (xs : List Int) : 0 <= aI64VecLenTyped xs :=
  Int.natCast_nonneg xs.length

theorem alien_i64Len_set (xs : List Int) (i v : Int) :
    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by
  unfold aI64VecLenTyped aI64VecSetTyped; dsimp only
  split
  case isTrue => split <;> first | rfl | simp only [List.length_set]
  case isFalse => simp only [List.length_set]

theorem alien_i64Len_make (n v : Int) (hn : 0 <= n) :
    aI64VecLenTyped (aI64VecMakeTyped n v) = n := by
  unfold aI64VecLenTyped aI64VecMakeTyped
  simp only [show Not (n < 0) by omega, reduceIte, List.length_replicate, Int.ofNat_eq_natCast]; omega

theorem alien_i64Ref_set_same (xs : List Int) (i v : Int) (hi0 : 0 <= i)
    (hi1 : i < aI64VecLenTyped xs) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) i = v := by
  rw [show aI64VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aI64VecRefTyped aI64VecSetTyped; have hlt : i.toNat < xs.length := by omega
  simp only [show Not (i < 0) by omega, reduceIte, List.getElem?_set_self hlt, Option.getD_some]

theorem alien_i64Ref_set_ne (xs : List Int) (i j v : Int) (hi0 : 0 <= i) (hj0 : 0 <= j) (hne : Ne j i) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) j = aI64VecRefTyped xs j := by
  unfold aI64VecRefTyped aI64VecSetTyped
  simp only [show Not (i < 0) by omega, show Not (j < 0) by omega, reduceIte,
             List.getElem?_set_ne (show Ne i.toNat j.toNat by omega)]

theorem alien_i64Ref_make (n v i : Int) (hi0 : 0 <= i) (hi1 : i < n) :
    aI64VecRefTyped (aI64VecMakeTyped n v) i = v := by
  unfold aI64VecRefTyped aI64VecMakeTyped
  have hlt : i.toNat < n.toNat := by omega
  simp only [show Not (n < 0) by omega, show Not (i < 0) by omega, reduceIte,
             List.getElem?_replicate, hlt, Option.getD_some]

theorem alien_fdiv_pos_eq (v m : Int) (hm : 0 <= m) : Int.fdiv v m = v / m := by
  rw [Int.fdiv_eq_ediv]; simp only [hm, true_or, reduceIte, Int.sub_zero]

theorem alien_fmod_pos_eq (v m : Int) (hm : 0 <= m) : Int.fmod v m = v % m := by
  rw [Int.fmod_eq_emod]; simp only [hm, true_or, reduceIte, Int.add_zero]

theorem alien_not_bang_eq_true (b : Bool) : (!b) = true <-> b = false := by
  cases b <;> decide

/-! ## Section 10: Shared Checked-Codec Buffer, Metadata, Bitwise & Witness Helpers -/

theorem alien_dneg {c : Prop} [Decidable c] {a : Sort u} {t : c -> a} {e : Not c -> a} (h : Not c) :
    dite c t e = e h := by simp only [h, reduceDIte]

theorem alien_dpos {c : Prop} [Decidable c] {a : Sort u} {t : c -> a} {e : Not c -> a} (h : c) :
    dite c t e = t h := by simp only [h, reduceDIte]

theorem alien_not_bang_eq_true_of {b : Bool} (h : Not ((!b) = true)) : b = true := by
  cases b with | true => rfl | false => exact False.elim (h rfl)

theorem alien_dite_i64_len {P : Prop} [Decidable P] {a : P -> List Int} {b : Not P -> List Int} {n : Int}
    (ha : forall h, aI64VecLenTyped (a h) = n) (hb : forall h, aI64VecLenTyped (b h) = n) :
    aI64VecLenTyped (dite P a b) = n := by
  split <;> first | apply ha | apply hb

theorem alien_dite_u8_len {P : Prop} [Decidable P] {a : P -> List Int} {b : Not P -> List Int} {n : Int}
    (ha : forall h, aU8VecLenTyped (a h) = n) (hb : forall h, aU8VecLenTyped (b h) = n) :
    aU8VecLenTyped (dite P a b) = n := by
  split <;> first | apply ha | apply hb

theorem alien_lB : (forall a b : Bool, ((a && b) = true) = (a = true /\ b = true)) /\
    (forall a b : Bool, ((a || b) = true) = (a = true \/ b = true)) /\
    (forall b : Bool, ((!b) = true) = (b = false)) /\
    (forall b : Bool, ((!b) = false) = (b = true)) /\
    (forall a b : Bool, ((a && b) = false) = (a = false \/ b = false)) /\
    (forall a b : Bool, ((a || b) = false) = (a = false /\ b = false)) /\
    (forall {p : Prop} [Decidable p], (decide p = true) = p) /\
    (forall {p : Prop} [Decidable p], (decide p = false) = Not p) /\
    ((false = true) = False) /\ ((true = false) = False) /\
    ((!true) = false) /\ ((!false) = true) /\
    (forall a b : Prop, (Not (a \/ b)) = (Not a /\ Not b)) /\
    ((Not True) = False) /\ (forall {p : Prop} [Decidable p], (Not (Not p)) = p) :=
  And.intro Bool.and_eq_true (And.intro Bool.or_eq_true (And.intro Bool.not_eq_true'
    (And.intro Bool.not_eq_false' (And.intro (fun _ _ => propext Bool.and_eq_false_iff)
    (And.intro (fun _ _ => propext Bool.or_eq_false_iff)
    (And.intro (fun {_} {_} => decide_eq_true_eq)
    (And.intro (fun {_} {_} => propext decide_eq_false_iff_not)
    (And.intro Bool.false_eq_true (And.intro Bool.true_eq_false
    (And.intro Bool.not_true (And.intro Bool.not_false
    (And.intro (fun _ _ => propext not_or) (And.intro not_true_eq_false
    (fun {_} {_} => propext Decidable.not_not))))))))))))))

theorem alien_fxWrap_of_nonneg {x : Int} (h0 : 0 <= x) (h1 : x < aFxHalf) : aFxWrap x = x :=
  alien_fxWrap_of_bounds (And.intro (by unfold aFxHalf; omega) h1)

theorem alien_two_pow_nat_eq (k : Nat) : (2 : Int) ^ k = Int.ofNat (2 ^ k) := by
  induction k with
  | zero => rfl
  | succ n ih =>
    rw [Int.pow_succ, Nat.pow_succ, ih]
    simp only [Int.ofNat_eq_natCast, Int.natCast_mul]; rfl

theorem alien_two_pow_pos (k : Nat) : (0 : Int) < (2 : Int) ^ k := by
  rw [alien_two_pow_nat_eq]
  have h : 0 < 2 ^ k := Nat.two_pow_pos k
  simp only [Int.ofNat_eq_natCast]; omega

theorem alien_fxShr_nonneg {x : Int} {k : Nat} (h0 : 0 <= x) (h1 : x < aFxHalf) (hk : k < 64) :
    aFxShrInt x (Int.ofNat k) = x / ((2 : Int) ^ k) := by
  unfold aFxShrInt
  have hk_cast : Int.ofNat k = (k : Int) := Int.ofNat_eq_natCast k
  have hkw : aFxWrap (Int.ofNat k) = Int.ofNat k :=
    alien_fxWrap_of_nonneg (by rw [hk_cast]; omega) (by unfold aFxHalf; rw [hk_cast]; omega)
  have hmod : (Int.emod (Int.ofNat k) 64).toNat = k := by
    have : Int.emod (Int.ofNat k) 64 = Int.ofNat k :=
      Int.emod_eq_of_lt (by rw [hk_cast]; omega) (by rw [hk_cast]; omega)
    rw [this]; rfl
  simp only [hkw, hmod, alien_fxWrap_of_nonneg h0 h1]
  have hpos : (0 : Int) < (2 : Int) ^ k := alien_two_pow_pos k
  rw [alien_fdiv_pos_eq x ((2 : Int) ^ k) (by omega)]
  have hdiv0 : 0 <= x / ((2 : Int) ^ k) := Int.ediv_nonneg h0 (by omega)
  have hdiv1 : x / ((2 : Int) ^ k) <= x := Int.ediv_le_self ((2 : Int) ^ k) h0
  exact alien_fxWrap_of_nonneg hdiv0 (by omega)

theorem alien_fxAnd_pow2_sub1 {x : Int} {k : Nat}
    (h0 : 0 <= x) (h1 : x < aFxHalf) (hk : k <= 32) :
    aFxAndInt x ((2 : Int) ^ k - 1) = x % ((2 : Int) ^ k) := by
  unfold aFxAndInt
  have hpow_le : (2 : Nat) ^ k <= (2 : Nat) ^ 32 := Nat.pow_le_pow_right (by omega) hk
  have hpow_eq : (2 : Int) ^ k = Int.ofNat (2 ^ k) := alien_two_pow_nat_eq k
  have hpow_pos : (0 : Int) < (2 : Int) ^ k := alien_two_pow_pos k
  have hpow_lt_half : (2 : Int) ^ k < aFxHalf := by
    unfold aFxHalf; rw [hpow_eq, Int.ofNat_eq_natCast]; omega
  have hm : (2 : Int) ^ k - 1 < aFxModVal := by unfold aFxModVal aFxHalf at *; omega
  have hxmod : Int.emod x aFxModVal = x :=
    Int.emod_eq_of_lt h0 (by unfold aFxModVal aFxHalf at *; omega)
  have hbmod : Int.emod ((2 : Int) ^ k - 1) aFxModVal = (2 : Int) ^ k - 1 :=
    Int.emod_eq_of_lt (by omega) hm
  rw [hxmod, hbmod]
  have hpow_nat : ((2 : Int) ^ k - 1).toNat = 2 ^ k - 1 := by
    rw [hpow_eq, Int.ofNat_eq_natCast]; omega
  rw [hpow_nat, Nat.and_two_pow_sub_one_eq_mod]
  have hnat_mod : Int.ofNat (x.toNat % 2 ^ k) = x % ((2 : Int) ^ k) := by
    have hx : Int.ofNat x.toNat = x := by rw [Int.ofNat_eq_natCast]; omega
    rw [<- hx, hpow_eq]; rfl
  rw [hnat_mod]
  have hrem0 : 0 <= x % ((2 : Int) ^ k) := Int.emod_nonneg x (by omega)
  have hrem1 : x % ((2 : Int) ^ k) < (2 : Int) ^ k := Int.emod_lt_of_pos x hpow_pos
  exact alien_fxWrap_of_nonneg hrem0 (by omega)

theorem alien_fxAnd_255 {x : Int} (h0 : 0 <= x) (h1 : x < aFxHalf) :
    aFxAndInt x 255 = x % 256 := alien_fxAnd_pow2_sub1 (k := 8) h0 h1 (by omega)

theorem alien_fxAnd_255_bounds (a : Int) : 0 <= aFxAndInt a 255 /\ aFxAndInt a 255 <= 255 :=
  alien_fxAndInt_mask_bounds a 255 (by omega)

def alienCheckSpan (n pos k : Int) : Bool :=
  (((((decide (n >= 0)) && (decide (pos >= 0))) && (decide (pos <= n))) &&
    (decide (k >= 0))) && (decide (k <= (n - pos))))

theorem alien_check_span_iff (n pos k : Int) :
    alienCheckSpan n pos k = true <-> 0 <= n /\ 0 <= pos /\ pos <= n /\ 0 <= k /\ k <= n - pos := by
  unfold alienCheckSpan; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega

def alienGetU8 (buf : List Int) (i : Int) : Int :=
  (if _h : ((decide (i >= 0)) && (decide (i < (aU8VecLenTyped buf)))) then (aU8VecRefTyped buf i) else 0)

def alienPutU8 (out : List Int) (wp b : Int) : List Int :=
  (if _h : ((((decide (wp >= 0)) && (decide (wp < (aU8VecLenTyped out)))) && (decide (b >= 0))) &&
    (decide (b <= 255))) then (aU8VecSetTyped out wp b) else out)

def alienGetI64 (m : List Int) (i : Int) : Int :=
  (if _h : ((decide (i >= 0)) && (decide (i < (aI64VecLenTyped m)))) then (aI64VecRefTyped m i) else (-1))

def alienPutI64 (m : List Int) (i v : Int) : List Int :=
  (if _h : ((decide (i >= 0)) && (decide (i < (aI64VecLenTyped m)))) then (aI64VecSetTyped m i v) else m)

theorem alien_get_u8_bounds (buf : List Int) (i : Int) :
    0 <= alienGetU8 buf i /\ alienGetU8 buf i <= 255 := by
  unfold alienGetU8; split
  . exact alien_u8Ref_bounds buf i
  . omega

theorem alien_get_u8_in_bounds (buf : List Int) (i : Int) (h0 : 0 <= i) (h1 : i < aU8VecLenTyped buf) :
    alienGetU8 buf i = aU8VecRefTyped buf i := by
  unfold alienGetU8
  simp only [show ((decide (i >= 0)) && (decide (i < aU8VecLenTyped buf))) = true by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, reduceDIte]

theorem alien_get_u8_oob (buf : List Int) (i : Int) (h : i < 0 \/ aU8VecLenTyped buf <= i) :
    alienGetU8 buf i = 0 := by
  unfold alienGetU8
  simp only [show ((decide (i >= 0)) && (decide (i < aU8VecLenTyped buf))) = false by
    cases h <;> simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not] <;> omega,
    Bool.false_eq_true, reduceDIte]

theorem alien_put_u8_eq (xs : List Int) (wp b : Int) (h0 : 0 <= wp) (h1 : wp < aU8VecLenTyped xs)
    (hb0 : 0 <= b) (hb1 : b <= 255) : alienPutU8 xs wp b = aU8VecSetTyped xs wp b := by
  unfold alienPutU8
  simp only [show ((((decide (wp >= 0)) && (decide (wp < aU8VecLenTyped xs))) &&
    (decide (b >= 0))) && (decide (b <= 255))) = true by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, reduceDIte]

theorem alien_put_u8_len (xs : List Int) (wp b : Int) :
    aU8VecLenTyped (alienPutU8 xs wp b) = aU8VecLenTyped xs := by
  unfold alienPutU8; split
  . exact alien_u8Len_set xs wp b
  . rfl

theorem alien_put_u8_ref_same (xs : List Int) (wp b : Int) (h0 : 0 <= wp)
    (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 <= b) (hb1 : b <= 255) :
    aU8VecRefTyped (alienPutU8 xs wp b) wp = b := by
  rw [alien_put_u8_eq xs wp b h0 h1 hb0 hb1]
  exact alien_u8Ref_set_same xs wp b h0 h1 hb0 hb1

theorem alien_put_u8_ref_ne (xs : List Int) (wp j b : Int) (hj : 0 <= j) (hne : Ne j wp) :
    aU8VecRefTyped (alienPutU8 xs wp b) j = aU8VecRefTyped xs j := by
  unfold alienPutU8; split
  . rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact alien_u8Ref_set_ne xs wp j b (by omega) hj hne
  . rfl

theorem alien_get_u8_put_u8_same (xs : List Int) (wp b : Int) (h0 : 0 <= wp)
    (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 <= b) (hb1 : b <= 255) :
    alienGetU8 (alienPutU8 xs wp b) wp = b := by
  rw [alien_get_u8_in_bounds _ wp h0 (by rw [alien_put_u8_len]; exact h1)]
  exact alien_put_u8_ref_same xs wp b h0 h1 hb0 hb1

theorem alien_get_u8_put_u8_ne (xs : List Int) (wp j b : Int) (hne : Ne j wp) :
    alienGetU8 (alienPutU8 xs wp b) j = alienGetU8 xs j := by
  by_cases hj : 0 <= j /\ j < aU8VecLenTyped xs
  . rw [alien_get_u8_in_bounds _ j hj.1 (by rw [alien_put_u8_len]; exact hj.2),
        alien_get_u8_in_bounds _ j hj.1 hj.2]
    exact alien_put_u8_ref_ne xs wp j b hj.1 hne
  . rw [alien_get_u8_oob _ j (by rw [alien_put_u8_len]; omega), alien_get_u8_oob _ j (by omega)]

theorem alien_get_i64_in_bounds (mt : List Int) (i : Int) (h0 : 0 <= i) (h1 : i < aI64VecLenTyped mt) :
    alienGetI64 mt i = aI64VecRefTyped mt i := by
  unfold alienGetI64
  simp only [show ((decide (i >= 0)) && (decide (i < aI64VecLenTyped mt))) = true by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, reduceDIte]

theorem alien_put_i64_eq (mt : List Int) (i v : Int) (h0 : 0 <= i) (h1 : i < aI64VecLenTyped mt) :
    alienPutI64 mt i v = aI64VecSetTyped mt i v := by
  unfold alienPutI64
  simp only [show ((decide (i >= 0)) && (decide (i < aI64VecLenTyped mt))) = true by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, reduceDIte]

theorem alien_put_i64_len (mt : List Int) (i v : Int) :
    aI64VecLenTyped (alienPutI64 mt i v) = aI64VecLenTyped mt := by
  unfold alienPutI64; split
  . exact alien_i64Len_set mt i v
  . rfl

theorem alien_put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 <= i) (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (alienPutI64 mt i v) i = v := by
  rw [alien_put_i64_eq mt i v h0 h1]
  exact alien_i64Ref_set_same mt i v h0 h1

theorem alien_put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 <= j) (hne : Ne j i) :
    aI64VecRefTyped (alienPutI64 mt i v) j = aI64VecRefTyped mt j := by
  unfold alienPutI64; split
  . rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact alien_i64Ref_set_ne mt i j v (by omega) hj hne
  . rfl

def alienMetaWrite10 (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) : List Int :=
  (if _h : (aI64VecLenTyped mt) < 10 then mt else
    (alienPutI64 (alienPutI64 (alienPutI64 (alienPutI64 (alienPutI64
      (alienPutI64 (alienPutI64 (alienPutI64 (alienPutI64 (alienPutI64
        mt 0 s0) 1 s1) 2 s2) 3 s3) 4 s4) 5 s5) 6 s6) 7 s7) 8 s8) 9 s9))

def alienMetaRc10 (mt : List Int) : Int :=
  (if _h : (aI64VecLenTyped mt) < 10 then (-1) else alienGetI64 mt 0)

theorem alien_meta_rc10_in_bounds (mt : List Int) (hm : 10 <= aI64VecLenTyped mt) :
    alienMetaRc10 mt = aI64VecRefTyped mt 0 := by
  unfold alienMetaRc10
  simp only [show Not (aI64VecLenTyped mt < 10) by omega, reduceDIte]
  exact alien_get_i64_in_bounds mt 0 (by omega) (by omega)

theorem alien_meta_write10_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (alienMetaWrite10 mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = aI64VecLenTyped mt := by
  unfold alienMetaWrite10; split
  . rfl
  . simp only [alien_put_i64_len]

theorem alien_meta_write10_ref (mt : List Int) (hm : 10 <= aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 <= i) (hi1 : i < 10) :
    aI64VecRefTyped (alienMetaWrite10 mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold alienMetaWrite10
  simp only [show Not (aI64VecLenTyped mt < 10) by omega, reduceDIte]
  have hc : i = 9 \/ i = 8 \/ i = 7 \/ i = 6 \/ i = 5 \/ i = 4 \/ i = 3 \/ i = 2 \/ i = 1 \/ i = 0 := by omega
  rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [alien_put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [alien_put_i64_ref_same _ _ _ (by omega) (by (try simp only [alien_put_i64_len]); omega)]
    rfl

theorem alien_meta_write10_rc (mt : List Int) (hm : 10 <= aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    alienMetaRc10 (alienMetaWrite10 mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = s0 := by
  rw [alien_meta_rc10_in_bounds _ (by rw [alien_meta_write10_len]; exact hm)]
  exact alien_meta_write10_ref mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 0 (by omega) (by omega)

theorem alien_meta_fail10_ref_tail (mt : List Int) (e j : Int) (hm : 10 <= aI64VecLenTyped mt)
    (hj1 : 1 <= j) (hj10 : j < 10) :
    aI64VecRefTyped (alienMetaWrite10 mt e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)) j = -1 := by
  rw [alien_meta_write10_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) j (by omega) hj10]
  simp only [show Ne j 0 by omega, reduceIte, ite_self]

theorem alien_sparseBuf_exists (n : Nat) (f : Nat -> Int) :
    Exists (fun xs : List Int => xs.length = n /\ forall k : Nat, k < n -> xs[k]? = some (f k)) :=
  Exists.intro (List.ofFn (fun i : Fin n => f i.val))
    (And.intro (by simp) (fun k hk => by simp [hk]))

noncomputable def alienSparseBuf (n : Nat) (f : Nat -> Int) : List Int :=
  Classical.choose (alien_sparseBuf_exists n f)

theorem alien_sparseBuf_len (n : Nat) (f : Nat -> Int) :
    aU8VecLenTyped (alienSparseBuf n f) = (n : Int) := by
  unfold aU8VecLenTyped alienSparseBuf
  rw [(Classical.choose_spec (alien_sparseBuf_exists n f)).1]; rfl

theorem alien_sparseBuf_ref (n : Nat) (f : Nat -> Int) (j : Int)
    (hj0 : 0 <= j) (hj1 : j < (n : Int)) (hf0 : 0 <= f j.toNat) (hf1 : f j.toNat <= 255) :
    aU8VecRefTyped (alienSparseBuf n f) j = f j.toNat := by
  unfold aU8VecRefTyped alienSparseBuf
  have hspec := Classical.choose_spec (alien_sparseBuf_exists n f)
  have hlt : j.toNat < n := by omega
  simp only [show Not (j < 0) by omega, reduceIte, hspec.2 j.toNat hlt, Option.getD_some]
  exact alien_u8Wrap_of_range hf0 hf1

theorem alien_sparseBuf_get (n : Nat) (f : Nat -> Int) (j : Int)
    (hj0 : 0 <= j) (hj1 : j < (n : Int)) (hf0 : 0 <= f j.toNat) (hf1 : f j.toNat <= 255) :
    alienGetU8 (alienSparseBuf n f) j = f j.toNat := by
  rw [alien_get_u8_in_bounds _ j hj0 (by rw [alien_sparseBuf_len]; exact hj1)]
  exact alien_sparseBuf_ref n f j hj0 hj1 hf0 hf1

theorem alien_dirtyMeta_exists (n : Nat) : Exists (fun xs : List Int => xs.length = n) :=
  Exists.intro (List.replicate n 99) (by simp)

noncomputable def alienDirtyMeta (n : Nat) : List Int :=
  Classical.choose (alien_dirtyMeta_exists n)

theorem alien_dirtyMeta_len (n : Nat) : aI64VecLenTyped (alienDirtyMeta n) = (n : Int) := by
  unfold aI64VecLenTyped alienDirtyMeta
  rw [Classical.choose_spec (alien_dirtyMeta_exists n)]; rfl

-- After splitting a branch, simp_all may turn a Bool test into a proposition.
-- Distribute only the typed boxing operation, not arbitrary AlienPrelude terms.
@[simp] theorem aOfI64_ite (p : Prop) [Decidable p] (a b : Int64) :
    aOfI64 (if p then a else b) = if p then aOfI64 a else aOfI64 b := by
  split <;> rfl

@[simp] theorem aOfI64_ofInt_cond (p : Prop) [Decidable p] (a b : Int) :
    aOfI64 (Int64.ofInt (if p then a else b)) =
      if p then aOfI64 (Int64.ofInt a) else aOfI64 (Int64.ofInt b) := by
  split <;> rfl

def aU8ArrMakeI (n v : Int) : Array UInt8 :=
  if n <= 0 then #[] else Array.replicate n.toNat (UInt8.ofNat (Int.emod v 256).toNat)

def aI32ArrMakeI (n v : Int) : Array Int32 :=
  if n <= 0 then #[] else Array.replicate n.toNat (Int32.ofInt v)

def aI64ArrMakeI (n v : Int) : Array Int64 :=
  if n <= 0 then #[] else Array.replicate n.toNat (Int64.ofInt v)

def aBoxedArrMakeI {a : Type} (n : Int) (v : a) : Array a :=
  if n <= 0 then #[] else Array.replicate n.toNat v

def aU8ArrU56At (s : Array UInt8) (o : Nat) : Int :=
  Int.ofNat ((s.getD o 0).toNat + 256 * ((s.getD (o + 1) 0).toNat +
    256 * ((s.getD (o + 2) 0).toNat + 256 * ((s.getD (o + 3) 0).toNat +
      256 * ((s.getD (o + 4) 0).toNat + 256 * ((s.getD (o + 5) 0).toNat +
        256 * (s.getD (o + 6) 0).toNat))))))

def aU8ArrU56AtI (s : Array UInt8) (o : Int) : Int := if o < 0 then 0 else aU8ArrU56At s o.toNat

def aU8ArrWriteBytes (dst : Array UInt8) (off : Nat) : List UInt8 -> Array UInt8
  | [] => dst
  | b :: bs => aU8ArrWriteBytes (dst.setIfInBounds off b) (off + 1) bs

def aU8ArrSetWordI (w : Nat) (a : Array UInt8) (o x : Int) : Array UInt8 :=
  if o < 0 || a.size < o.toNat + w then a
  else aU8ArrWriteBytes a o.toNat (aLowBytes w x)

-- Replace the span at `off` in one pass over the destination list, the way the boxed prelude does.
-- The kernel sees `Array` as a list, so this stays linear there, while repeated `setIfInBounds`
-- rebuilds the prefix for every byte and runs out of recursion depth on a 64-byte span in 96-byte
-- arrays. Proof scanners bar compiler replacement attributes, so copy and fill choose by size: a
-- span above 16 bytes splices only when the destination (and, for copy, the source too) has at
-- most `aU8ArrSpliceMax` bytes, which bounds every list traversal and the compiled copies. Any
-- larger array takes the original loop, imbalanced sizes included. That loop makes one
-- `setIfInBounds` call per span byte and updates in place when the destination is exclusive,
-- though a shared destination may still copy on write. Nor does the bound promise that every
-- span at or beyond it reduces by `rfl` within the default recursion limits; the fixtures cover
-- the 96-byte cases that do, and executable checks cover the boundaries. The equivalence
-- proofs under each operation pin both branches to the original loops, guards and overlap included.
private def aU8ArrSpliceMax : Nat := 128

private def aU8ArrSplice (dst : Array UInt8) (off : Nat) (bs : List UInt8) : Array UInt8 :=
  let ds := dst.toList
  (ds.take off ++ bs.take (dst.size - off) ++ ds.drop (off + bs.length)).toArray

private theorem aU8Arr_take_succ_set (l : List UInt8) (off : Nat) (b : UInt8) (h : off < l.length) :
    (l.set off b).take (off + 1) = l.take off ++ [b] := by
  rw [List.set_eq_take_append_cons_drop]
  simp [h, List.take_append, List.length_take, List.take_take, Nat.min_eq_left (Nat.le_of_lt h)]

private theorem aU8ArrSplice_eq (dst : Array UInt8) (off : Nat) (bs : List UInt8) :
    aU8ArrSplice dst off bs = aU8ArrWriteBytes dst off bs := by
  induction bs generalizing dst off with
  | nil => simp [aU8ArrSplice, aU8ArrWriteBytes]
  | cons b bs ih =>
    rw [aU8ArrWriteBytes, <- ih]
    simp only [aU8ArrSplice, List.length_cons]
    by_cases h : off < dst.size
    case pos =>
      have e1 : dst.size - off = (dst.size - (off + 1)) + 1 := by omega
      have hlen : off < dst.toList.length := h
      have e2 : off + (bs.length + 1) = off + 1 + bs.length := by omega
      have e3 : off < off + 1 + bs.length := by omega
      simp [Array.setIfInBounds, h, e1, e2, e3, aU8Arr_take_succ_set _ _ _ hlen, List.drop_set]
    case neg =>
      have hle : dst.toList.length <= off := Nat.le_of_not_lt h
      have e1 : dst.size - off = 0 := by omega
      have e2 : dst.size - (off + 1) = 0 := by omega
      simp [Array.setIfInBounds, h, e1, e2, List.take_of_length_le hle,
        List.take_of_length_le (Nat.le_trans hle (Nat.le_succ off)),
        List.drop_eq_nil_of_le (Nat.le_trans hle (by omega : off <= off + (bs.length + 1))),
        List.drop_eq_nil_of_le (Nat.le_trans hle (by omega : off <= off + 1 + bs.length))]

def aU8ArrCopyLoop (dst : Array UInt8) (doff : Nat) (src : Array UInt8) (soff : Nat) : Nat -> Array UInt8
  | 0 => dst
  | k + 1 => aU8ArrCopyLoop (dst.setIfInBounds doff (src.getD soff 0)) (doff + 1) src (soff + 1) k

private theorem aU8ArrWriteBytes_copy (dst : Array UInt8) (doff : Nat) (src : Array UInt8) (soff k : Nat)
    (h : soff + k <= src.size) :
    aU8ArrWriteBytes dst doff ((src.toList.drop soff).take k) = aU8ArrCopyLoop dst doff src soff k := by
  induction k generalizing dst doff soff with
  | zero => rfl
  | succ k ih =>
    have hlt : soff < src.size := by omega
    have e : (src.toList.drop soff).take (k + 1) =
        src.getD soff 0 :: (src.toList.drop (soff + 1)).take k := by
      have hlen : soff < src.toList.length := hlt
      rw [List.drop_eq_getElem_cons hlen]
      simp [Array.getD, hlt]
    rw [e]
    exact ih _ _ _ (by omega)

def aU8ArrCopyI (dst : Array UInt8) (doff : Int) (src : Array UInt8) (soff cnt : Int) : Array UInt8 :=
  if doff < 0 || soff < 0 || cnt <= 0 || dst.size < doff.toNat + cnt.toNat || src.size < soff.toNat + cnt.toNat then dst
  else if 16 < cnt.toNat && dst.size <= aU8ArrSpliceMax && src.size <= aU8ArrSpliceMax then
    aU8ArrSplice dst doff.toNat ((src.toList.drop soff.toNat).take cnt.toNat)
  else aU8ArrCopyLoop dst doff.toNat src soff.toNat cnt.toNat

-- Both copy branches equal the original loop under the original guard.
private theorem aU8ArrCopyI_eq_loop (dst : Array UInt8) (doff : Int) (src : Array UInt8) (soff cnt : Int) :
    aU8ArrCopyI dst doff src soff cnt =
      if doff < 0 || soff < 0 || cnt <= 0 || dst.size < doff.toNat + cnt.toNat ||
          src.size < soff.toNat + cnt.toNat then dst
      else aU8ArrCopyLoop dst doff.toNat src soff.toNat cnt.toNat := by
  unfold aU8ArrCopyI
  by_cases h : doff < 0 || soff < 0 || cnt <= 0 || dst.size < doff.toNat + cnt.toNat ||
      src.size < soff.toNat + cnt.toNat
  case pos =>
    simp [h]
  case neg =>
    simp only [h, Bool.false_eq_true, ite_false]
    by_cases hk : 16 < cnt.toNat && dst.size <= aU8ArrSpliceMax && src.size <= aU8ArrSpliceMax
    case pos =>
      simp only [hk, ite_true]
      rw [aU8ArrSplice_eq]
      apply aU8ArrWriteBytes_copy
      simp at h
      omega
    case neg =>
      simp only [hk, Bool.false_eq_true, ite_false]

def aU8ArrFillLoop (dst : Array UInt8) (off : Nat) (b : UInt8) : Nat -> Array UInt8
  | 0 => dst
  | k + 1 => aU8ArrFillLoop (dst.setIfInBounds off b) (off + 1) b k

private theorem aU8ArrWriteBytes_fill (dst : Array UInt8) (off : Nat) (b : UInt8) (k : Nat) :
    aU8ArrWriteBytes dst off (List.replicate k b) = aU8ArrFillLoop dst off b k := by
  induction k generalizing dst off with
  | zero => rfl
  | succ k ih => exact ih _ _

def aU8ArrFillI (dst : Array UInt8) (o cnt b : Int) : Array UInt8 :=
  if o < 0 || cnt <= 0 || dst.size < o.toNat + cnt.toNat then dst
  else if 16 < cnt.toNat && dst.size <= aU8ArrSpliceMax then
    aU8ArrSplice dst o.toNat (List.replicate cnt.toNat (UInt8.ofNat (Int.emod b 256).toNat))
  else aU8ArrFillLoop dst o.toNat (UInt8.ofNat (Int.emod b 256).toNat) cnt.toNat

-- Both fill branches equal the original loop under the original guard.
private theorem aU8ArrFillI_eq_loop (dst : Array UInt8) (o cnt b : Int) :
    aU8ArrFillI dst o cnt b =
      if o < 0 || cnt <= 0 || dst.size < o.toNat + cnt.toNat then dst
      else aU8ArrFillLoop dst o.toNat (UInt8.ofNat (Int.emod b 256).toNat) cnt.toNat := by
  unfold aU8ArrFillI
  by_cases h : o < 0 || cnt <= 0 || dst.size < o.toNat + cnt.toNat
  case pos =>
    simp [h]
  case neg =>
    simp only [h, Bool.false_eq_true, ite_false]
    by_cases hk : 16 < cnt.toNat && dst.size <= aU8ArrSpliceMax
    case pos =>
      simp only [hk, ite_true, aU8ArrSplice_eq, aU8ArrWriteBytes_fill]
    case neg =>
      simp only [hk, Bool.false_eq_true, ite_false]

theorem aFx61Shl_eq_lit (a k : Int64) : aFx61Shl a k = aFx61ShlLit a k.toInt := rfl
theorem aFx61Shr_eq_lit (a k : Int64) : aFx61Shr a k = aFx61ShrLit a k.toInt := rfl

def aU8ArrSliceI (a : Array UInt8) (o n : Int) : Array UInt8 :=
  if o < 0 || n <= 0 || a.size < o.toNat + n.toNat then #[]
  else a.extract o.toNat (o.toNat + n.toNat)

theorem alien_i64_ofInt_self (x : Int64) : Int64.ofInt x.toInt = x := Int64.ofInt_toInt x

theorem alien_i64_ofInt_ite (c : Bool) (a b : Int) :
    Int64.ofInt (if c = true then a else b) =
      if c = true then Int64.ofInt a else Int64.ofInt b := by
  cases c <;> rfl

theorem aBool_false : AVal.nil = aBool false := rfl

theorem aBool_true : aTrue = aBool true := rfl

theorem aOfBool_false : AVal.nil = aOfBool false := rfl

theorem aOfBool_true : aTrue = aOfBool true := rfl

theorem aBool_and_ite_r (a b : Bool) : (if a = true then b else false) = (a && b) := by
  cases a <;> rfl

theorem aBool_or_ite_r (a b : Bool) : (if a = true then true else b) = (a || b) := by
  cases a <;> rfl

-- Keep guards on symbolic UInt64 results from reducing a large Nat literal in unary.
-- The bridge uses these forms; ordinary simp recovers the usual comparison statements.
def aIntLt (a b : Int) : Bool := decide (a - b < 0)
def aIntLe (a b : Int) : Bool := decide (a - b <= 0)
def aIntGt (a b : Int) : Bool := decide (b - a < 0)
def aIntGe (a b : Int) : Bool := decide (b - a <= 0)
def aIntEq (a b : Int) : Bool := decide (a - b = 0)

@[simp] theorem aIntLt_eq_decide (a b : Int) : aIntLt a b = decide (a < b) := by
  have h : a - b < 0 <-> a < b := .intro Int.lt_of_sub_neg Int.sub_neg_of_lt
  simp only [aIntLt, h]
@[simp] theorem aIntLe_eq_decide (a b : Int) : aIntLe a b = decide (a <= b) := by
  have h : a - b <= 0 <-> a <= b := .intro Int.le_of_sub_nonpos Int.sub_nonpos_of_le
  simp only [aIntLe, h]
@[simp] theorem aIntGt_eq_decide (a b : Int) : aIntGt a b = decide (a > b) :=
  aIntLt_eq_decide b a
@[simp] theorem aIntGe_eq_decide (a b : Int) : aIntGe a b = decide (a >= b) :=
  aIntLe_eq_decide b a
@[simp] theorem aIntEq_eq_decide (a b : Int) : aIntEq a b = decide (a = b) := by
  simp only [aIntEq, Int.sub_eq_zero]

-- Match constructors rather than unfolding boxed operations on a symbolic branch.
-- Keep shifts and rotations in the same native form on both sides of the bridge.
theorem aAdd_int (a b : Int) : aAdd (.int a) (.int b) = .int (a + b) := rfl
theorem aSub_int (a b : Int) : aSub (.int a) (.int b) = .int (a - b) := rfl
theorem aMul_int (a b : Int) : aMul (.int a) (.int b) = .int (a * b) := rfl
theorem aU64_int (a : Int) : aU64 (.int a) = .int (Int.ofNat (aU64OfInt a).toNat) := rfl
theorem aU64Not_int (a : Int) :
    aU64Not (.int a) = .int (Int.ofNat (~~~(aU64OfInt a)).toNat) := rfl
theorem aU64Bswap_int (a : Int) :
    aU64Bswap (.int a) = .int (Int.ofNat (aU64BswapU (aU64OfInt a)).toNat) := rfl
theorem aU64Add_int (a b : Int) :
    aU64Add (.int a) (.int b) = .int (Int.ofNat (aU64OfInt a + aU64OfInt b).toNat) := rfl
theorem aU64Sub_int (a b : Int) :
    aU64Sub (.int a) (.int b) = .int (Int.ofNat (aU64OfInt a - aU64OfInt b).toNat) := rfl
theorem aU64Mul_int (a b : Int) :
    aU64Mul (.int a) (.int b) = .int (Int.ofNat (aU64OfInt a * aU64OfInt b).toNat) := rfl
theorem aU64And_int (a b : Int) :
    aU64And (.int a) (.int b) = .int (Int.ofNat (aU64OfInt a &&& aU64OfInt b).toNat) := rfl
theorem aU64Or_int (a b : Int) :
    aU64Or (.int a) (.int b) = .int (Int.ofNat (aU64OfInt a ||| aU64OfInt b).toNat) := rfl
theorem aU64Xor_int (a b : Int) :
    aU64Xor (.int a) (.int b) = .int (Int.ofNat (aU64OfInt a ^^^ aU64OfInt b).toNat) := rfl
theorem aU64Shl_int (a b : Int) :
    aU64Shl (.int a) (.int b) = .int (Int.ofNat (aU64OfInt a <<< (aU64OfInt b &&& 63)).toNat) := rfl
theorem aU64Shr_int (a b : Int) :
    aU64Shr (.int a) (.int b) = .int (Int.ofNat (aU64OfInt a >>> (aU64OfInt b &&& 63)).toNat) := rfl
theorem aU64Sar_int (a b : Int) :
    aU64Sar (.int a) (.int b) = .int (Int.ofNat (aU64SarN (aU64OfInt a) (aU64OfInt b)).toNat) := rfl
theorem aU64Rotl_int (a b : Int) :
    aU64Rotl (.int a) (.int b) = .int (Int.ofNat (aU64RotlN (aU64OfInt a) (aU64OfInt b)).toNat) := rfl
theorem aU64Rotr_int (a b : Int) :
    aU64Rotr (.int a) (.int b) = .int (Int.ofNat (aU64RotrN (aU64OfInt a) (aU64OfInt b)).toNat) := rfl
theorem aU64Eq_int (a b : Int) :
    aU64Eq (.int a) (.int b) = aBool (aU64OfInt a == aU64OfInt b) := rfl
theorem aU64Lt_int (a b : Int) :
    aU64Lt (.int a) (.int b) = aBool (decide ((aU64OfInt a).toNat < (aU64OfInt b).toNat)) := rfl
theorem aU64Le_int (a b : Int) :
    aU64Le (.int a) (.int b) = aBool (decide ((aU64OfInt a).toNat <= (aU64OfInt b).toNat)) := rfl
theorem aU64Gt_int (a b : Int) :
    aU64Gt (.int a) (.int b) = aBool (decide ((aU64OfInt a).toNat > (aU64OfInt b).toNat)) := rfl
theorem aU64Ge_int (a b : Int) :
    aU64Ge (.int a) (.int b) = aBool (decide ((aU64OfInt a).toNat >= (aU64OfInt b).toNat)) := rfl
theorem aNot_aBool (b : Bool) : aNot (aBool b) = aBool (!b) := aNot_aOfBool b

theorem aLt_aIntLt (a b : Int) : aLt (.int a) (.int b) = aOfBool (aIntLt a b) := by
  rw [aIntLt_eq_decide]; rfl
theorem aLe_aIntLe (a b : Int) : aLe (.int a) (.int b) = aOfBool (aIntLe a b) := by
  rw [aIntLe_eq_decide]; rfl
theorem aGt_aIntGt (a b : Int) : aGt (.int a) (.int b) = aOfBool (aIntGt a b) := by
  rw [aIntGt_eq_decide]; rfl
theorem aGe_aIntGe (a b : Int) : aGe (.int a) (.int b) = aOfBool (aIntGe a b) := by
  rw [aIntGe_eq_decide]; rfl
theorem aNumEq_aIntEq (a b : Int) : aNumEq (.int a) (.int b) = aOfBool (aIntEq a b) := by
  rw [aIntEq_eq_decide]; rfl

theorem AVal_int_ite (c : Prop) [Decidable c] (a b : Int) :
    (if c then AVal.int a else AVal.int b) = AVal.int (if c then a else b) := by
  split <;> rfl

theorem aOfInt_ite (c : Bool) (a b : Int) :
    (if c = true then AVal.int a else AVal.int b) = AVal.int (if c = true then a else b) :=
  AVal_int_ite (c = true) a b

theorem aBool_ite (c a b : Bool) :
    (if c = true then aBool a else aBool b) = aBool (if c = true then a else b) := by
  cases c <;> rfl

theorem aOfBool_ite (c a b : Bool) :
    (if c = true then aOfBool a else aOfBool b) = aOfBool (if c = true then a else b) := by
  cases c <;> rfl

-- The reverse of `aOfI64_ite`: push a Bool branch under the box to normalize a bridge goal.
theorem aOfI64_ite_push (c : Bool) (a b : Int64) :
    (if c = true then aOfI64 a else aOfI64 b) = aOfI64 (if c = true then a else b) := by
  cases c <;> rfl

theorem aFx61_ite_inFix61 (c : Bool) (a b : Int64)
    (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    alienInFix61I64 (if c = true then a else b) := by
  cases c
  case false => exact hb
  case true => exact ha

theorem alienInFix61I64_ite (c : Bool) (a b : Int64) :
    alienInFix61I64 (if c = true then a else b) =
      if c = true then alienInFix61I64 a else alienInFix61I64 b := by
  cases c <;> rfl

def aFromValInt : AVal -> Int
  | AVal.int n => n
  | _ => 0

def aFromValU8Arr : AVal -> Array UInt8
  | AVal.u8vec xs => (xs.map (fun n => UInt8.ofNat (Int.emod n 256).toNat)).toArray
  | _ => #[]

def aFromValStr : AVal -> Array UInt8
  | AVal.str bs => bs.toArray
  | _ => #[]

def aFromValI32Arr : AVal -> Array Int32
  | AVal.i32vec xs => (xs.map Int32.ofInt).toArray
  | _ => #[]

def aFromValI64Arr : AVal -> Array Int64
  | AVal.i64vec xs => (xs.map Int64.ofInt).toArray
  | _ => #[]

def aFromValBoxedVec {a : Type} (u : AVal -> a) : AVal -> Array a
  | AVal.vec xs => (xs.map u).toArray
  | _ => #[]

def aFromValList {a : Type} (u : AVal -> a) : AVal -> List a
  | AVal.pair h t => u h :: aFromValList u t
  | _ => []

def aIsFixVal : AVal -> Bool
  | AVal.int n => aIsFix n
  | _ => false

-- Only a strict consumer demands a present element. On a failed type guard,
-- leave its interpretation to the model, not an Inhabited instance.
def aRequireSome [AValModel] {a : Type} (u : AVal -> a) : Option a -> a
  | some x => x
  | none => u (aUnmodelled "type" (AVal.pair AVal.nil AVal.nil))

-- A dynamic value crossing a strict signature must round-trip with the same tags and contents.
-- Out-of-domain calls have a type obligation, not a default element or a truncated integer.
def aCheckedCast [AValModel] {a : Type} (box : a -> AVal) (unbox : AVal -> a) (v : AVal) : a :=
  let x := unbox v
  if box x = v then x else unbox (aUnmodelled "type" v)

def aFromValOpt {a : Type} (u : AVal -> a) : AVal -> Option a
  | AVal.nil => none
  | v => some (u v)

def aFromValPair {a b : Type} (ua : AVal -> a) (ub : AVal -> b) : AVal -> Prod a b
  | AVal.pair x y => (ua x, ub y)
  | _ => (ua AVal.nil, ub AVal.nil)

def aFromValTuple2 {a b : Type} (ua : AVal -> a) (ub : AVal -> b) : AVal -> Prod a b
  | AVal.vec [x, y] => (ua x, ub y)
  | _ => (ua AVal.nil, ub AVal.nil)

def aFromValTuple3 {a b c : Type} (ua : AVal -> a) (ub : AVal -> b) (uc : AVal -> c) : AVal -> Prod a (Prod b c)
  | AVal.vec [x, y, z] => (ua x, (ub y, uc z))
  | _ => (ua AVal.nil, (ub AVal.nil, uc AVal.nil))

def aFromValTuple4 {a b c d : Type} (ua : AVal -> a) (ub : AVal -> b) (uc : AVal -> c) (ud : AVal -> d) :
    AVal -> Prod a (Prod b (Prod c d))
  | AVal.vec [w, x, y, z] => (ua w, (ub x, (uc y, ud z)))
  | _ => (ua AVal.nil, (ub AVal.nil, (uc AVal.nil, ud AVal.nil)))

def aOfF64 (bits : UInt64) : AVal := AVal.float bits

def aOfF64Arr (a : Array UInt64) : AVal := AVal.f64vec a.toList

def aFromValF64Arr : AVal -> Array UInt64
  | AVal.f64vec xs => xs.toArray
  | _ => #[]

def aF64ArrRefI (a : Array UInt64) (i : Int) : UInt64 := aArrGetI a i 0

def aF64ArrSetI (a : Array UInt64) (i : Int) (v : UInt64) : Array UInt64 := aArrSetI a i v

end AlienTypedPrelude
