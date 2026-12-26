-- @alien-proof: proof-of-extracted
/-
  CborCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/cbor_checked.aln`, extracted mechanically into `CborCheckedExtracted.lean`.
  All specifications (`Rfc8949CanonAi`, `Rfc8949SimpleValid`, `Rfc8949FloatCanon`,
  `Rfc3629Valid`, `LexBytesLt`) are written directly from RFC 8949 and RFC 3629 with zero
  reference to extracted Alien code.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienTypedPrelude
import AlienSimp
import CborCheckedExtracted

namespace CborCheckedProof
open AlienPrelude AlienTypedPrelude AlienSimp CborCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Shared Byte-Buffer & Stack Lemmas -/

private theorem cbor_put_u8_eq (xs : List Int) (wp b : Int) (h0 : 0 <= wp)
    (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 <= b) (hb1 : b <= 255) :
    cbor_checked_put_u8_typed xs wp b = aU8VecSetTyped xs wp b :=
  alien_put_u8_eq xs wp b h0 h1 hb0 hb1

private theorem cbor_get_u8_eq (xs : List Int) (i : Int) (h0 : 0 <= i) (h1 : i < aU8VecLenTyped xs) :
    cbor_checked_get_u8_typed xs i = aU8VecRefTyped xs i :=
  alien_get_u8_in_bounds xs i h0 h1

private theorem cbor_put_i64_eq (xs : List Int) (i v : Int) (h0 : 0 <= i) (h1 : i < aI64VecLenTyped xs) :
    cbor_checked_put_i64_typed xs i v = aI64VecSetTyped xs i v :=
  alien_put_i64_eq xs i v h0 h1

private theorem cbor_put_i64_len (xs : List Int) (i v : Int) :
    aI64VecLenTyped (cbor_checked_put_i64_typed xs i v) = aI64VecLenTyped xs :=
  alien_put_i64_len xs i v

private theorem get_i64_ib (stk : List Int) (idx : Int) (h0 : 0 <= idx) (h1 : idx < aI64VecLenTyped stk) :
    (if _h : ((decide (idx >= 0)) && (decide (idx < aI64VecLenTyped stk))) = true
     then aI64VecRefTyped stk idx else 0) = aI64VecRefTyped stk idx := by
  simp only [h0, h1, decide_true, Bool.and_self, reduceDIte, dite_true, dite_false]

private theorem put_i64_ref_same (xs : List Int) (i v : Int) (h0 : 0 <= i)
    (h1 : i < aI64VecLenTyped xs) : aI64VecRefTyped (cbor_checked_put_i64_typed xs i v) i = v :=
  alien_put_i64_ref_same xs i v h0 h1

private theorem put_i64_ref_ne (xs : List Int) (i j v : Int) (_hi : 0 <= i)
    (_hib : i < aI64VecLenTyped xs) (hj : 0 <= j) (hne : Ne j i) :
    aI64VecRefTyped (cbor_checked_put_i64_typed xs i v) j = aI64VecRefTyped xs j :=
  alien_put_i64_ref_ne xs i j v hj hne

/-! ## Independent Textbook Specifications (RFC 8949 & RFC 3629) -/

/-- Textbook RFC 8949 Section 4.2.1 Core Deterministic shortest argument encoding predicate. -/
def Rfc8949CanonAi (ai hi lo : Int) : Prop :=
  0 <= hi /\ hi <= 4294967295 /\ 0 <= lo /\ lo <= 4294967295 /\
  ((0 <= ai /\ ai <= 23 /\ hi = 0 /\ lo = ai) \/
   (ai = 24 /\ hi = 0 /\ 24 <= lo /\ lo <= 255) \/
   (ai = 25 /\ hi = 0 /\ 256 <= lo /\ lo <= 65535) \/
   (ai = 26 /\ hi = 0 /\ 65536 <= lo) \/
   (ai = 27 /\ 1 <= hi))

/-- Textbook RFC 8949 Section 3.3 MT 7 simple value validity (`AI 0..23`, or `AI 24` with `32..255`). -/
def Rfc8949SimpleValid (ai b1 : Int) : Prop :=
  (0 <= ai /\ ai <= 23) \/ (ai = 24 /\ 32 <= b1 /\ b1 <= 255)

/-- Exact power of two `2^k` in `Int` for internal arithmetic bridge. -/
def SpecPow2 (k : Nat) : Int := (2 : Int) ^ k

/-- Independent semantic IEEE 754 mathematical value (signed zero, dyadic rational `(-1)^neg * mant * 2^exp`,
  signed Inf, NaN). -/
inductive IeeeSemVal where
  | nan : IeeeSemVal
  | inf (neg : Bool) : IeeeSemVal
  | zero (neg : Bool) : IeeeSemVal
  | finite (neg : Bool) (mant : Nat) (exp : Int) : IeeeSemVal

/-- Exact mathematical equality of IEEE 754 values (preserving sign of zero & Inf; exact dyadic rational equality on
  finites). -/
def IeeeSameVal : IeeeSemVal -> IeeeSemVal -> Prop
  | .nan, .nan => True
  | .inf s1, .inf s2 => s1 = s2
  | .zero s1, .zero s2 => s1 = s2
  | .finite s1 m1 e1, .finite s2 m2 e2 =>
      s1 = s2 /\ 0 < m1 /\ 0 < m2 /\
      (if e1 >= e2 then m1 * 2 ^ (e1 - e2).toNat = m2 else m2 * 2 ^ (e2 - e1).toNat = m1)
  | _, _ => False

/-- Textbook IEEE 754 binary16 decoding of 16-bit pattern `u` (`0 <= u < 2^16`). -/
def decodeF16 (u : Nat) : IeeeSemVal :=
  let neg := decide (u / 32768 = 1)
  let e := (u / 1024) % 32
  let f := u % 1024
  if e = 31 then (if f = 0 then .inf neg else .nan)
  else if e = 0 then (if f = 0 then .zero neg else .finite neg f (-24))
  else .finite neg (1024 + f) ((e : Int) - 25)

/-- Textbook IEEE 754 binary32 decoding of 32-bit pattern `u` (`0 <= u < 2^32`). -/
def decodeF32 (u : Nat) : IeeeSemVal :=
  let neg := decide (u / 2147483648 = 1)
  let e := (u / 8388608) % 256
  let f := u % 8388608
  if e = 255 then (if f = 0 then .inf neg else .nan)
  else if e = 0 then (if f = 0 then .zero neg else .finite neg f (-149))
  else .finite neg (8388608 + f) ((e : Int) - 150)

/-- Textbook IEEE 754 binary64 decoding of 64-bit pattern `(hi, lo)` (`0 <= hi, lo < 2^32`). -/
def decodeF64 (hi lo : Nat) : IeeeSemVal :=
  let neg := decide (hi / 2147483648 = 1)
  let e := (hi / 1048576) % 2048
  let f := (hi % 1048576) * 4294967296 + lo
  if e = 2047 then (if f = 0 then .inf neg else .nan)
  else if e = 0 then (if f = 0 then .zero neg else .finite neg f (-1074))
  else .finite neg (4503599627370496 + f) ((e : Int) - 1075)

/-- True iff exact IEEE 754 value `v` is representable in IEEE 754 binary16. -/
def FitsInF16 (v : IeeeSemVal) : Prop := Exists (fun u : Nat => u < 65536 /\ IeeeSameVal (decodeF16 u) v)

/-- True iff exact IEEE 754 value `v` is representable in IEEE 754 binary32. -/
def FitsInF32 (v : IeeeSemVal) : Prop := Exists (fun u : Nat => u < 4294967296 /\ IeeeSameVal (decodeF32 u) v)

/-- Independent semantic RFC 8949 Section 4.2.1 canonical shortest IEEE 754 float specification:
    binary16 (`ai=25`) with unique canonical NaN `0x7E00`; binary32 (`ai=26`) not representable in binary16;
    binary64 (`ai=27`) not representable in binary32. -/
def Rfc8949FloatCanon (ai hi lo : Int) : Prop :=
  (ai = 25 /\ hi = 0 /\ 0 <= lo /\ lo <= 65535 /\ (decodeF16 lo.toNat = .nan -> lo = 32256)) \/
  (ai = 26 /\ hi = 0 /\ 0 <= lo /\ lo <= 4294967295 /\ Not (FitsInF16 (decodeF32 lo.toNat))) \/
  (ai = 27 /\ 0 <= hi /\ hi <= 4294967295 /\ 0 <= lo /\ lo <= 4294967295 /\ Not (FitsInF32 (decodeF64 hi.toNat
    lo.toNat)))

private def Rfc8949FloatCanonArith (ai hi lo : Int) : Prop :=
  (ai = 25 /\ hi = 0 /\ 0 <= lo /\ lo <= 65535 /\ (lo % 32768 <= 31744 \/ lo = 32256)) \/
  (ai = 26 /\ hi = 0 /\ 0 <= lo /\ lo <= 4294967295 /\
    let e := (lo / 8388608) % 256
    let m := lo % 8388608
    Ne e 255 /\
    (e = 0 -> m > 0) /\
    (113 <= e /\ e <= 142 -> Ne (m % 8192) 0) /\
    (103 <= e /\ e <= 112 -> Ne (m % SpecPow2 (126 - e).toNat) 0)) \/
  (ai = 27 /\ 0 <= hi /\ hi <= 4294967295 /\ 0 <= lo /\ lo <= 4294967295 /\
    let e := (hi / 1048576) % 2048
    let fhi := hi % 1048576
    Ne e 2047 /\
    (e = 0 -> fhi > 0 \/ lo > 0) /\
    (897 <= e /\ e <= 1150 -> Ne (lo % 536870912) 0) /\
    (e = 896 -> Ne (lo % 1073741824) 0) /\
    (e = 895 -> Ne (lo % 2147483648) 0) /\
    (874 <= e /\ e <= 894 -> Ne lo 0 \/ Ne (fhi % SpecPow2 (894 - e).toNat) 0))

/-- Textbook RFC 3629 Section 4 single UTF-8 codepoint byte-sequence rule at `buf[i..i+w)`. -/
def Rfc3629CharAt (buf : List Int) (i endp w : Int) : Prop :=
  0 <= i /\ i + w <= endp /\ endp <= aU8VecLenTyped buf /\
  let b0 := aU8VecRefTyped buf i
  (w = 1 /\ b0 <= 127) \/
  (w = 2 /\ 194 <= b0 /\ b0 <= 223 /\
    128 <= aU8VecRefTyped buf (i + 1) /\ aU8VecRefTyped buf (i + 1) <= 191) \/
  (w = 3 /\
    ((b0 = 224 /\ 160 <= aU8VecRefTyped buf (i + 1) /\ aU8VecRefTyped buf (i + 1) <= 191) \/
     (225 <= b0 /\ b0 <= 236 /\ 128 <= aU8VecRefTyped buf (i + 1) /\ aU8VecRefTyped buf (i + 1) <= 191) \/
     (b0 = 237 /\ 128 <= aU8VecRefTyped buf (i + 1) /\ aU8VecRefTyped buf (i + 1) <= 159) \/
     (238 <= b0 /\ b0 <= 239 /\ 128 <= aU8VecRefTyped buf (i + 1) /\ aU8VecRefTyped buf (i + 1) <= 191)) /\
    128 <= aU8VecRefTyped buf (i + 2) /\ aU8VecRefTyped buf (i + 2) <= 191) \/
  (w = 4 /\
    ((b0 = 240 /\ 144 <= aU8VecRefTyped buf (i + 1) /\ aU8VecRefTyped buf (i + 1) <= 191) \/
     (241 <= b0 /\ b0 <= 243 /\ 128 <= aU8VecRefTyped buf (i + 1) /\ aU8VecRefTyped buf (i + 1) <= 191) \/
     (b0 = 244 /\ 128 <= aU8VecRefTyped buf (i + 1) /\ aU8VecRefTyped buf (i + 1) <= 143)) /\
    128 <= aU8VecRefTyped buf (i + 2) /\ aU8VecRefTyped buf (i + 2) <= 191 /\
    128 <= aU8VecRefTyped buf (i + 3) /\ aU8VecRefTyped buf (i + 3) <= 191)

/-- Textbook RFC 3629 Section 4 inductive UTF-8 validity over `buf[i..endp)`. -/
inductive Rfc3629Valid (buf : List Int) : Int -> Int -> Prop where
  | empty (p : Int) : Rfc3629Valid buf p p
  | cons (i endp w : Int) : Rfc3629CharAt buf i endp w -> Rfc3629Valid buf (i + w) endp -> Rfc3629Valid buf i endp

/-- Textbook RFC 8949 Section 4.2.1 bytewise lexicographical strict `<` on `buf[s1..e1)` vs `buf[s2..e2)`. -/
inductive LexBytesLt (buf : List Int) : Int -> Int -> Int -> Int -> Prop where
  | prefix_lt (s1 s2 e2 : Int) (h : s2 < e2) : LexBytesLt buf s1 s1 s2 e2
  | head_lt (s1 e1 s2 e2 : Int) (h1 : s1 < e1) (h2 : s2 < e2)
      (hlt : aU8VecRefTyped buf s1 < aU8VecRefTyped buf s2) : LexBytesLt buf s1 e1 s2 e2
  | head_eq (s1 e1 s2 e2 : Int) (h1 : s1 < e1) (h2 : s2 < e2)
      (heq : aU8VecRefTyped buf s1 = aU8VecRefTyped buf s2)
      (htail : LexBytesLt buf (s1 + 1) e1 (s2 + 1) e2) : LexBytesLt buf s1 e1 s2 e2

/-! ## Section 1: RFC 8949 Canonical AI, Simple Values & Shortest Floats -/

theorem cbor_canon_ai_iff (ai hi lo : Int) :
    cbor_checked_cbor_canon_ai_p_typed ai hi lo = true <-> Rfc8949CanonAi ai hi lo := by
  unfold cbor_checked_cbor_canon_ai_p_typed Rfc8949CanonAi
  repeat' (first | (simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, Bool.false_eq_true,
    false_iff, true_iff] at * <;> omega) | split)

theorem cbor_simple_valid_iff (ai b1 : Int) :
    cbor_checked_cbor_simple_valid_p_typed ai b1 = true <-> Rfc8949SimpleValid ai b1 := by
  unfold cbor_checked_cbor_simple_valid_p_typed Rfc8949SimpleValid
  repeat' (first | (simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, Bool.false_eq_true,
    false_iff, true_iff] at * <;> omega) | split)

private theorem pow2_small_exact (k : Int) (hk0 : 0 <= k) (hk1 : k <= 23) :
    cbor_checked_pow2_small_typed k = SpecPow2 k.toNat /\ cbor_checked_pow2_small_typed k > 0 := by
  unfold cbor_checked_pow2_small_typed SpecPow2
  have hcases : k = 0 \/ k = 1 \/ k = 2 \/ k = 3 \/ k = 4 \/ k = 5 \/ k = 6 \/ k = 7 \/
                k = 8 \/ k = 9 \/ k = 10 \/ k = 11 \/ k = 12 \/ k = 13 \/ k = 14 \/ k = 15 \/
                k = 16 \/ k = 17 \/ k = 18 \/ k = 19 \/ k = 20 \/ k = 21 \/ k = 22 \/ k = 23 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
                     rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide

private theorem pow2_le_pow2 {a b : Nat} (h : a <= b) : 2 ^ a <= 2 ^ b :=
  Nat.pow_le_pow_right (by omega) h

private theorem pow2_pos (k : Nat) : 0 < 2 ^ k := Nat.pow_pos (by omega)

private theorem pow2_16 : (2 : Nat) ^ 16 = 65536 := by decide
private theorem pow2_20 : (2 : Nat) ^ 20 = 1048576 := by decide
private theorem pow2_23 : (2 : Nat) ^ 23 = 8388608 := by decide
private theorem pow2_24 : (2 : Nat) ^ 24 = 16777216 := by decide
private theorem pow2_28 : (2 : Nat) ^ 28 = 268435456 := by decide
private theorem pow2_29 : (2 : Nat) ^ 29 = 536870912 := by decide
private theorem pow2_30 : (2 : Nat) ^ 30 = 1073741824 := by decide
private theorem pow2_32 : (2 : Nat) ^ 32 = 4294967296 := by decide
private theorem pow2_53 : (2 : Nat) ^ 53 = 9007199254740992 := by decide

private theorem finite_same_div {s1 s2 : Bool} {m1 m2 : Nat} {e1 e2 : Int}
    (h : IeeeSameVal (.finite s1 m1 e1) (.finite s2 m2 e2)) (hle : e2 <= e1) :
    m1 * 2 ^ (e1 - e2).toNat = m2 := by
  cases h; rename_i _ rest1; cases rest1; rename_i _ rest2; cases rest2; rename_i _ heq;
    simp only [show e1 >= e2 by omega, reduceIte, ite_true, ite_false] at heq; exact heq

private theorem finite_same_div_lt {s1 s2 : Bool} {m1 m2 : Nat} {e1 e2 : Int}
    (h : IeeeSameVal (.finite s1 m1 e1) (.finite s2 m2 e2)) (hlt : e1 < e2) :
    m2 * 2 ^ (e2 - e1).toNat = m1 := by
  cases h; rename_i _ rest1; cases rest1; rename_i _ rest2; cases rest2; rename_i _ heq;
    simp only [show Not (e1 >= e2) by omega, reduceIte, ite_true, ite_false] at heq; exact heq

private theorem f16_finite_bounds {u : Nat} {s : Bool} {m : Nat} {e : Int}
    (hd : decodeF16 u = .finite s m e) :
    (e = -24 /\ 1 <= m /\ m <= 1023) \/ (-24 <= e /\ e <= 5 /\ 1024 <= m /\ m <= 2047) := by
  unfold decodeF16 at hd; dsimp only at hd
  split at hd
  . split at hd <;> cases hd
  . split at hd
    . split at hd
      . cases hd
      . cases hd; left; omega
    . cases hd; right; omega

private theorem f32_finite_bounds {u : Nat} {s : Bool} {m : Nat} {e : Int}
    (hd : decodeF32 u = .finite s m e) :
    (e = -149 /\ 1 <= m /\ m <= 8388607) \/ (-149 <= e /\ e <= 104 /\ 8388608 <= m /\ m <= 16777215) := by
  unfold decodeF32 at hd; dsimp only at hd
  split at hd
  . split at hd <;> cases hd
  . split at hd
    . split at hd
      . cases hd
      . cases hd; left; omega
    . cases hd; right; omega


private theorem decodeF16_inf (neg : Bool) :
    decodeF16 ((if neg then 32768 else 0) + 31744) = .inf neg := by
  cases neg <;> simp only [Bool.false_eq_true, reduceIte, ite_true, ite_false] <;> unfold decodeF16 <;> dsimp only
  . rw [show (0 + 31744 : Nat) / 1024 % 32 = 31 by omega, show (0 + 31744 : Nat) % 1024 = 0 by omega,
        show (0 + 31744 : Nat) / 32768 = 0 by omega]; rfl
  . rw [show (32768 + 31744 : Nat) / 1024 % 32 = 31 by omega, show (32768 + 31744 : Nat) % 1024 = 0 by omega,
        show (32768 + 31744 : Nat) / 32768 = 1 by omega]; rfl

private theorem decodeF16_nan : decodeF16 32256 = .nan := by
  unfold decodeF16; dsimp only
  rw [show (32256 : Nat) / 1024 % 32 = 31 by omega, show (32256 : Nat) % 1024 = 512 by omega]; rfl

private theorem decodeF16_zero (neg : Bool) :
    decodeF16 (if neg then 32768 else 0) = .zero neg := by
  cases neg <;> simp only [Bool.false_eq_true, reduceIte, ite_true, ite_false] <;> unfold decodeF16 <;> dsimp only
  . rw [show (0 : Nat) / 32768 = 0 by omega]; rfl
  . rw [show (32768 : Nat) / 32768 = 1 by omega]; rfl

private theorem decodeF32_inf (neg : Bool) :
    decodeF32 ((if neg then 2147483648 else 0) + 2139095040) = .inf neg := by
  cases neg <;> simp only [Bool.false_eq_true, reduceIte, ite_true, ite_false] <;> unfold decodeF32 <;> dsimp only
  . rw [show (0 + 2139095040 : Nat) / 8388608 % 256 = 255 by omega,
        show (0 + 2139095040 : Nat) % 8388608 = 0 by omega,
        show (0 + 2139095040 : Nat) / 2147483648 = 0 by omega]; rfl
  . rw [show (2147483648 + 2139095040 : Nat) / 8388608 % 256 = 255 by omega,
        show (2147483648 + 2139095040 : Nat) % 8388608 = 0 by omega,
        show (2147483648 + 2139095040 : Nat) / 2147483648 = 1 by omega]; rfl

private theorem decodeF32_nan : decodeF32 2143289344 = .nan := by
  unfold decodeF32; dsimp only
  rw [show (2143289344 : Nat) / 8388608 % 256 = 255 by omega,
      show (2143289344 : Nat) % 8388608 = 4194304 by omega]; rfl

private theorem decodeF32_zero (neg : Bool) :
    decodeF32 (if neg then 2147483648 else 0) = .zero neg := by
  cases neg <;> simp only [Bool.false_eq_true, reduceIte, ite_true, ite_false] <;> unfold decodeF32 <;> dsimp only
  . rw [show (0 : Nat) / 2147483648 = 0 by omega]; rfl
  . rw [show (2147483648 : Nat) / 2147483648 = 1 by omega]; rfl

private theorem fitsInF16_decodeF32_iff (u : Nat) (hu : u < 4294967296) :
    let e := (u / 8388608) % 256
    let m := u % 8388608
    FitsInF16 (decodeF32 u) <->
      (e = 255 \/ (e = 0 /\ m = 0) \/
       (113 <= e /\ e <= 142 /\ m % 8192 = 0) \/
       (103 <= e /\ e <= 112 /\ m % (2 ^ (126 - e)) = 0)) := by
  dsimp only
  generalize hneg : decide (u / 2147483648 = 1) = neg
  generalize he : (u / 8388608) % 256 = e
  generalize hm : u % 8388608 = m
  have hm_lt : m < 8388608 := by rw [<- hm]; exact Nat.mod_lt u (by omega)
  have he_lt : e < 256 := by rw [<- he]; exact Nat.mod_lt _ (by omega)
  have hdec : decodeF32 u =
      (if e = 255 then (if m = 0 then .inf neg else .nan)
       else if e = 0 then (if m = 0 then .zero neg else .finite neg m (-149))
       else .finite neg (8388608 + m) ((e : Int) - 150)) := by
    unfold decodeF32; simp only [hneg, he, hm]
  constructor
  . refine fun (.intro u16 (.intro hu16 hsame)) => ?_
    rw [hdec] at hsame
    by_cases he255 : e = 255
    . exact Or.inl he255
    . simp only [he255, reduceIte, ite_true, ite_false] at hsame
      by_cases he0 : e = 0
      . simp only [he0, reduceIte, ite_true, ite_false] at hsame
        by_cases hm0 : m = 0
        . exact Or.inr (Or.inl (.intro he0 hm0))
        . simp only [hm0, reduceIte, ite_true, ite_false] at hsame
          cases hd16 : decodeF16 u16 with
          | nan | inf _ | zero _ => rw [hd16] at hsame; cases hsame
          | finite s16 m16 e16 =>
            rw [hd16] at hsame
            have hb16 := f16_finite_bounds hd16
            have hmul := finite_same_div hsame (by omega)
            have hp : 2 ^ 24 <= 2 ^ (e16 - (-149)).toNat := pow2_le_pow2 (by omega)
            have h1 : 1 * 2 ^ 24 <= m16 * 2 ^ (e16 - (-149)).toNat := Nat.mul_le_mul (by omega) hp
            rw [pow2_24] at h1; omega
      . simp only [he0, reduceIte, ite_true, ite_false] at hsame
        cases hd16 : decodeF16 u16 with
        | nan | inf _ | zero _ => rw [hd16] at hsame; cases hsame
        | finite s16 m16 e16 =>
          rw [hd16] at hsame
          have hb16 := f16_finite_bounds hd16
          by_cases hlt103 : e <= 102
          . have hmul := finite_same_div hsame (by omega)
            have hp : 2 ^ 24 <= 2 ^ (e16 - ((e : Int) - 150)).toNat := pow2_le_pow2 (by omega)
            have h1 : 1 * 2 ^ 24 <= m16 * 2 ^ (e16 - ((e : Int) - 150)).toNat := Nat.mul_le_mul (by omega) hp
            rw [pow2_24] at h1; omega
          . by_cases hgt142 : 143 <= e
            . by_cases hle : e16 <= (e : Int) - 150
              . by_cases heq : e16 = (e : Int) - 150
                . have hmul := finite_same_div hsame (by omega)
                  have : (e16 - ((e : Int) - 150)).toNat = 0 := by omega
                  rw [this] at hmul; omega
                . have hmul := finite_same_div_lt hsame (by omega)
                  have h1 : (8388608 + m) * 1 <= (8388608 + m) * 2 ^ (((e : Int) - 150) - e16).toNat :=
                    Nat.mul_le_mul_left _ (pow2_pos _)
                  omega
              . have hmul := finite_same_div hsame (by omega)
                have hp : 2 ^ (e16 - ((e : Int) - 150)).toNat <= 2 ^ 12 := pow2_le_pow2 (by omega)
                have h1 : m16 * 2 ^ (e16 - ((e : Int) - 150)).toNat <= 2047 * 2 ^ 12 := Nat.mul_le_mul (by omega) hp
                omega
            . by_cases hnorm : 113 <= e
              . refine Or.inr (Or.inr (Or.inl (.intro hnorm (.intro (by omega) ?_))))
                rcases hb16 with arm1 | arm2
                . cases arm1; rename_i he16 rest1; cases rest1; rename_i hm16a hm16b
                  by_cases hge : (e : Int) - 150 <= e16
                  . have hmul := finite_same_div hsame hge
                    have hp : 2 ^ (e16 - ((e : Int) - 150)).toNat <= 2 ^ 13 := pow2_le_pow2 (by omega)
                    have h1 : m16 * 2 ^ (e16 - ((e : Int) - 150)).toNat <= 1023 * 2 ^ 13 := Nat.mul_le_mul hm16b hp
                    omega
                  . have hmul := finite_same_div_lt hsame (by omega)
                    have h1 : (8388608 + m) * 1 <= (8388608 + m) * 2 ^ (((e : Int) - 150) - e16).toNat :=
                      Nat.mul_le_mul_left _ (pow2_pos _)
                    omega
                . cases arm2; rename_i he16a rest1; cases rest1; rename_i he16b rest2; cases rest2; rename_i hm16a hm16b
                  by_cases hbig : (e : Int) - 150 + 13 < e16
                  . have hmul := finite_same_div hsame (by omega)
                    have hp : 2 ^ 14 <= 2 ^ (e16 - ((e : Int) - 150)).toNat := pow2_le_pow2 (by omega)
                    have h1 : 1024 * 2 ^ 14 <= m16 * 2 ^ (e16 - ((e : Int) - 150)).toNat := Nat.mul_le_mul hm16a hp
                    omega
                  . by_cases hsm : e16 < (e : Int) - 150 + 13
                    . by_cases hge : (e : Int) - 150 <= e16
                      . have hmul := finite_same_div hsame hge
                        have hp : 2 ^ (e16 - ((e : Int) - 150)).toNat <= 2 ^ 12 := pow2_le_pow2 (by omega)
                        have h1 : m16 * 2 ^ (e16 - ((e : Int) - 150)).toNat <= 2047 * 2 ^ 12 := Nat.mul_le_mul hm16b hp
                        omega
                      . have hmul := finite_same_div_lt hsame (by omega)
                        have h1 : (8388608 + m) * 1 <= (8388608 + m) * 2 ^ (((e : Int) - 150) - e16).toNat :=
                          Nat.mul_le_mul_left _ (pow2_pos _)
                        omega
                    . have hmul := finite_same_div hsame (by omega)
                      have h13 : (e16 - ((e : Int) - 150)).toNat = 13 := by omega
                      rw [h13] at hmul; omega
              . refine Or.inr (Or.inr (Or.inr (.intro (by omega) (.intro (by omega) ?_))))
                rcases hb16 with arm1 | arm2
                . cases arm1; rename_i he16 rest1; cases rest1; rename_i hm16a hm16b
                  have hmul := finite_same_div hsame (by omega)
                  have hk : (e16 - ((e : Int) - 150)).toNat = 126 - e := by omega
                  rw [hk] at hmul
                  have hdiv8 : Dvd.dvd (2 ^ (126 - e)) 8388608 := by
                    refine (.intro (2 ^ (23 - (126 - e))) ?_)
                    rw [<- Nat.pow_add, show (126 - e) + (23 - (126 - e)) = 23 by omega, pow2_23]
                  cases hdiv8; rename_i q8 hq8
                  have hsub : m = (m16 - q8) * 2 ^ (126 - e) := by
                    have : q8 * 2 ^ (126 - e) = 8388608 := by rw [Nat.mul_comm]; exact hq8.symm
                    rw [Nat.sub_mul, this]; omega
                  rw [hsub, Nat.mul_mod_left]
                . cases arm2; rename_i he16a rest1; cases rest1; rename_i he16b rest2; cases rest2; rename_i hm16a hm16b
                  have hmul := finite_same_div hsame (by omega)
                  have hp : 2 ^ 14 <= 2 ^ (e16 - ((e : Int) - 150)).toNat := pow2_le_pow2 (by omega)
                  have h1 : 1024 * 2 ^ 14 <= m16 * 2 ^ (e16 - ((e : Int) - 150)).toNat := Nat.mul_le_mul hm16a hp
                  omega
  . intro h
    rw [hdec]
    let sbit : Nat := if neg then 32768 else 0
    have hsbit_le : sbit <= 32768 := by cases neg <;> simp [sbit] <;> omega
    rcases h with he255 | arm2 | arm3 | arm4
    . simp only [he255, reduceIte, ite_true, ite_false]
      by_cases hm0 : m = 0
      . simp only [hm0, reduceIte, ite_true, ite_false]
        refine (.intro (sbit + 31744) (.intro (by omega) ?_))
        dsimp only [sbit]; rw [decodeF16_inf]; rfl
      . simp only [hm0, reduceIte, ite_true, ite_false]
        refine (.intro 32256 (.intro (by omega) ?_))
        rw [decodeF16_nan]; trivial
    . cases arm2; rename_i he0 hm0
      simp only [he0, hm0, reduceIte, ite_true, ite_false]
      refine (.intro sbit (.intro (by omega) ?_))
      dsimp only [sbit]; rw [decodeF16_zero]; rfl
    . cases arm3; rename_i h1 rest1; cases rest1; rename_i h2 hmod
      simp only [show Ne (e) 255 by omega, show Ne (e) 0 by omega, reduceIte, ite_true, ite_false]
      refine (.intro (sbit + (e - 112) * 1024 + m / 8192) (.intro (by omega) ?_))
      unfold decodeF16 IeeeSameVal
      have hneg' : decide ((sbit + (e - 112) * 1024 + m / 8192) / 32768 = 1) = neg := by
        cases neg <;> simp [sbit] <;> omega
      have he16 : ((sbit + (e - 112) * 1024 + m / 8192) / 1024) % 32 = e - 112 := by
        cases neg <;> simp [sbit] <;> omega
      have hf16 : (sbit + (e - 112) * 1024 + m / 8192) % 1024 = m / 8192 := by
        cases neg <;> simp [sbit] <;> omega
      dsimp only; rw [hneg', he16, hf16]
      simp only [show Ne (e - 112) 31 by omega, show Ne (e - 112) 0 by omega, reduceIte, ite_true, ite_false]
      refine (.intro trivial (.intro (by omega) (.intro (by omega) ?_)))
      simp only [show ((e - 112 : Nat) : Int) - 25 >= (e : Int) - 150 by omega, reduceIte, ite_true, ite_false]
      rw [show ((((e - 112 : Nat) : Int) - 25) - ((e : Int) - 150)).toNat = 13 by omega]
      omega
    . cases arm4; rename_i h1 rest1; cases rest1; rename_i h2 hmod
      simp only [show Ne (e) 255 by omega, show Ne (e) 0 by omega, reduceIte, ite_true, ite_false]
      let d := 2 ^ (126 - e)
      have hd_pos : 0 < d := pow2_pos _
      have hd_div8 : 8388608 % d = 0 := by
        have hmul : d * 2 ^ (23 - (126 - e)) = 8388608 := by
          dsimp only [d]; rw [<- Nat.pow_add, show (126 - e) + (23 - (126 - e)) = 23 by omega, pow2_23]
        rw [<- hmul, Nat.mul_mod_right]
      have hsum_mod : (8388608 + m) % d = 0 := by
        rw [Nat.add_mod, hd_div8, show m % d = 0 from hmod]; simp
      let q := (8388608 + m) / d
      have hq_mul : q * d = 8388608 + m := by
        have := Nat.div_add_mod (8388608 + m) d; rw [hsum_mod, Nat.add_zero, Nat.mul_comm] at this; exact this
      have hd_ge : 2 ^ 14 <= d := pow2_le_pow2 (by omega)
      have hq_lo : 1 <= q := by
        cases hq : q with
        | zero => rw [hq, Nat.zero_mul] at hq_mul; omega
        | succ _ => omega
      have hq_hi : q < 1024 := by
        cases Nat.lt_or_ge q 1024 with
        | inl hlt => exact hlt
        | inr hge =>
          have h1 : 1024 * 2 ^ 14 <= q * d := Nat.mul_le_mul hge hd_ge
          rw [hq_mul] at h1; omega
      refine (.intro (sbit + q) (.intro (by omega) ?_))
      unfold decodeF16 IeeeSameVal
      have hneg' : decide ((sbit + q) / 32768 = 1) = neg := by
        cases neg <;> simp [sbit] <;> omega
      have he16 : ((sbit + q) / 1024) % 32 = 0 := by cases neg <;> (dsimp only [sbit]; simp only [Bool.false_eq_true,
        reduceIte, ite_true, ite_false, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
      have hf16 : (sbit + q) % 1024 = q := by cases neg <;> (dsimp only [sbit]; simp only [Bool.false_eq_true,
        reduceIte, ite_true, ite_false, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
      dsimp only; rw [hneg', he16, hf16]
      simp only [show Ne ((0 : Nat)) 31 by omega, reduceIte, ite_true, ite_false, show Ne q 0 by omega]
      refine (.intro trivial (.intro (by omega) (.intro (by omega) ?_)))
      simp only [show (-24 : Int) >= (e : Int) - 150 by omega, reduceIte, ite_true, ite_false]
      rw [show ((-24 : Int) - ((e : Int) - 150)).toNat = 126 - e by omega]
      exact hq_mul


private theorem decodeF32_normal (neg : Bool) (e32 m32 : Nat)
    (he1 : 1 <= e32) (he2 : e32 <= 254) (hm : m32 < 8388608) :
    decodeF32 ((if neg then 2147483648 else 0) + e32 * 8388608 + m32) =
      .finite neg (8388608 + m32) ((e32 : Int) - 150) := by
  cases neg <;> simp only [Bool.false_eq_true, reduceIte, ite_true, ite_false] <;> unfold decodeF32 <;> dsimp only
  . rw [show (0 + e32 * 8388608 + m32) / 2147483648 = 0 by omega,
        show (0 + e32 * 8388608 + m32) / 8388608 % 256 = e32 by omega,
        show (0 + e32 * 8388608 + m32) % 8388608 = m32 by omega]
    simp only [show Ne (e32) 255 by omega, show Ne (e32) 0 by omega, reduceIte, ite_true, ite_false]; rfl
  . rw [show (2147483648 + e32 * 8388608 + m32) / 2147483648 = 1 by omega,
        show (2147483648 + e32 * 8388608 + m32) / 8388608 % 256 = e32 by omega,
        show (2147483648 + e32 * 8388608 + m32) % 8388608 = m32 by omega]
    simp only [show Ne (e32) 255 by omega, show Ne (e32) 0 by omega, reduceIte, ite_true, ite_false]; rfl

private theorem fitsInF32_decodeF64_iff (hi lo : Nat) (hhi : hi < 4294967296) (hlo : lo < 4294967296) :
    let e := (hi / 1048576) % 2048
    let fhi := hi % 1048576
    FitsInF32 (decodeF64 hi lo) <->
      (e = 2047 \/ (e = 0 /\ fhi = 0 /\ lo = 0) \/
       (897 <= e /\ e <= 1150 /\ lo % 536870912 = 0) \/
       (e = 896 /\ lo % 1073741824 = 0) \/
       (e = 895 /\ lo % 2147483648 = 0) \/
       (874 <= e /\ e <= 894 /\ lo = 0 /\ fhi % (2 ^ (894 - e)) = 0)) := by
  dsimp only
  generalize hneg : decide (hi / 2147483648 = 1) = neg
  generalize he : (hi / 1048576) % 2048 = e
  generalize hfhi : hi % 1048576 = fhi
  have hfhi_lt : fhi < 1048576 := by rw [<- hfhi]; exact Nat.mod_lt hi (by omega)
  have he_lt : e < 2048 := by rw [<- he]; exact Nat.mod_lt _ (by omega)
  let f := fhi * 4294967296 + lo
  have hf_lt : f < 4503599627370496 := by dsimp only [f]; omega
  have hdec : decodeF64 hi lo =
      (if e = 2047 then (if f = 0 then .inf neg else .nan)
       else if e = 0 then (if f = 0 then .zero neg else .finite neg f (-1074))
       else .finite neg (4503599627370496 + f) ((e : Int) - 1075)) := by
    unfold decodeF64; simp only [hneg, he, hfhi, f]
  constructor
  . refine fun (.intro u32 (.intro hu32 hsame)) => ?_
    rw [hdec] at hsame
    by_cases he2047 : e = 2047
    . exact Or.inl he2047
    . simp only [he2047, reduceIte, ite_true, ite_false] at hsame
      by_cases he0 : e = 0
      . simp only [he0, reduceIte, ite_true, ite_false] at hsame
        by_cases hf0 : f = 0
        . dsimp only [f] at hf0
          exact Or.inr (Or.inl (.intro he0 (.intro (by omega) (by omega))))
        . simp only [hf0, reduceIte, ite_true, ite_false] at hsame
          cases hd32 : decodeF32 u32 with
          | nan | inf _ | zero _ => rw [hd32] at hsame; cases hsame
          | finite s32 m32 e32 =>
            rw [hd32] at hsame
            have hb32 := f32_finite_bounds hd32
            have hmul := finite_same_div hsame (by omega)
            have hp : 2 ^ 53 <= 2 ^ (e32 - (-1074)).toNat := pow2_le_pow2 (by omega)
            have h1 : 1 * 2 ^ 53 <= m32 * 2 ^ (e32 - (-1074)).toNat := Nat.mul_le_mul (by omega) hp
            rw [pow2_53] at h1; omega
      . simp only [he0, reduceIte, ite_true, ite_false] at hsame
        cases hd32 : decodeF32 u32 with
        | nan | inf _ | zero _ => rw [hd32] at hsame; cases hsame
        | finite s32 m32 e32 =>
          rw [hd32] at hsame
          have hb32 := f32_finite_bounds hd32
          by_cases hlt874 : e <= 873
          . have hmul := finite_same_div hsame (by omega)
            have hp : 2 ^ 53 <= 2 ^ (e32 - ((e : Int) - 1075)).toNat := pow2_le_pow2 (by omega)
            have h1 : 1 * 2 ^ 53 <= m32 * 2 ^ (e32 - ((e : Int) - 1075)).toNat := Nat.mul_le_mul (by omega) hp
            rw [pow2_53] at h1; omega
          . by_cases hgt1150 : 1151 <= e
            . by_cases hle : e32 <= (e : Int) - 1075
              . by_cases heq : e32 = (e : Int) - 1075
                . have hmul := finite_same_div hsame (by omega)
                  have : (e32 - ((e : Int) - 1075)).toNat = 0 := by omega
                  rw [this] at hmul; omega
                . have hmul := finite_same_div_lt hsame (by omega)
                  have h1 : (4503599627370496 + f) * 1 <= (4503599627370496 + f) * 2 ^ (((e : Int) - 1075) - e32).toNat
                    :=
                    Nat.mul_le_mul_left _ (pow2_pos _)
                  omega
              . have hmul := finite_same_div hsame (by omega)
                have hp : 2 ^ (e32 - ((e : Int) - 1075)).toNat <= 2 ^ 28 := pow2_le_pow2 (by omega)
                have h1 : m32 * 2 ^ (e32 - ((e : Int) - 1075)).toNat <= 16777215 * 2 ^ 28 := Nat.mul_le_mul
                  (by omega) hp
                rw [pow2_28] at h1; omega
            . by_cases hnorm : 897 <= e
              . refine Or.inr (Or.inr (Or.inl (.intro hnorm (.intro (by omega) ?_))))
                rcases hb32 with arm1 | arm2
                . cases arm1; rename_i he32 rest1; cases rest1; rename_i hm32a hm32b
                  by_cases hge : (e : Int) - 1075 <= e32
                  . have hmul := finite_same_div hsame hge
                    have hp : 2 ^ (e32 - ((e : Int) - 1075)).toNat <= 2 ^ 29 := pow2_le_pow2 (by omega)
                    have h1 : m32 * 2 ^ (e32 - ((e : Int) - 1075)).toNat <= 8388607 * 2 ^ 29 := Nat.mul_le_mul hm32b hp
                    rw [pow2_29] at h1; omega
                  . have hmul := finite_same_div_lt hsame (by omega)
                    have h1 : (4503599627370496 + f) * 1 <= (4503599627370496 + f) * 2 ^ (((e : Int) - 1075) -
                      e32).toNat :=
                      Nat.mul_le_mul_left _ (pow2_pos _)
                    omega
                . cases arm2; rename_i he32a rest1; cases rest1; rename_i he32b rest2; cases rest2; rename_i hm32a hm32b
                  by_cases hbig : (e : Int) - 1075 + 29 < e32
                  . have hmul := finite_same_div hsame (by omega)
                    have hp : 2 ^ 30 <= 2 ^ (e32 - ((e : Int) - 1075)).toNat := pow2_le_pow2 (by omega)
                    have h1 : 8388608 * 2 ^ 30 <= m32 * 2 ^ (e32 - ((e : Int) - 1075)).toNat := Nat.mul_le_mul hm32a hp
                    rw [pow2_30] at h1; omega
                  . by_cases hsm : e32 < (e : Int) - 1075 + 29
                    . by_cases hge : (e : Int) - 1075 <= e32
                      . have hmul := finite_same_div hsame hge
                        have hp : 2 ^ (e32 - ((e : Int) - 1075)).toNat <= 2 ^ 28 := pow2_le_pow2 (by omega)
                        have h1 : m32 * 2 ^ (e32 - ((e : Int) - 1075)).toNat <= 16777215 * 2 ^ 28 := Nat.mul_le_mul
                          hm32b hp
                        rw [pow2_28] at h1; omega
                      . have hmul := finite_same_div_lt hsame (by omega)
                        have h1 : (4503599627370496 + f) * 1 <= (4503599627370496 + f) * 2 ^ (((e : Int) - 1075) -
                          e32).toNat :=
                          Nat.mul_le_mul_left _ (pow2_pos _)
                        omega
                    . have hmul := finite_same_div hsame (by omega)
                      have h29 : (e32 - ((e : Int) - 1075)).toNat = 29 := by omega
                      rw [h29, pow2_29] at hmul; dsimp only [f] at hmul; omega
              . rcases hb32 with arm1 | arm2
                . cases arm1; rename_i he32 rest1; cases rest1; rename_i hm32a hm32b
                  have hmul := finite_same_div hsame (by omega)
                  have hk : (e32 - ((e : Int) - 1075)).toNat = 926 - e := by omega
                  rw [hk] at hmul
                  by_cases he896 : e = 896
                  . subst he896; refine Or.inr (Or.inr (Or.inr (Or.inl (.intro rfl ?_))))
                    rw [show (926 - 896 : Nat) = 30 from rfl, pow2_30] at hmul; dsimp only [f] at hmul; omega
                  . by_cases he895 : e = 895
                    . subst he895; refine Or.inr (Or.inr (Or.inr (Or.inr (Or.inl (.intro rfl ?_)))))
                      have h31 : (2 : Nat) ^ 31 = 2147483648 := by rw [show (31 : Nat) = 30 + 1 from rfl, Nat.pow_add,
                        pow2_30]
                      rw [show (926 - 895 : Nat) = 31 from rfl, h31] at hmul; dsimp only [f] at hmul; omega
                    . have hsplit : 2 ^ (926 - e) = 2 ^ (894 - e) * 4294967296 := by
                        rw [<- pow2_32, <- Nat.pow_add, show (894 - e) + 32 = 926 - e by omega]
                      rw [hsplit, <- Nat.mul_assoc] at hmul; dsimp only [f] at hmul
                      have hlo0 : lo = 0 := by omega
                      have h1048 : m32 * 2 ^ (894 - e) = 1048576 + fhi := by omega
                      refine Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (.intro (by omega) (.intro (by omega)
                        (.intro hlo0 ?_)))))))
                      have hdiv10 : Dvd.dvd (2 ^ (894 - e)) 1048576 := by
                        refine (.intro (2 ^ (20 - (894 - e))) ?_)
                        rw [<- Nat.pow_add, show (894 - e) + (20 - (894 - e)) = 20 by omega, pow2_20]
                      cases hdiv10; rename_i q10 hq10
                      have hsub : fhi = (m32 - q10) * 2 ^ (894 - e) := by
                        have : q10 * 2 ^ (894 - e) = 1048576 := by rw [Nat.mul_comm]; exact hq10.symm
                        rw [Nat.sub_mul, this]; omega
                      rw [hsub, Nat.mul_mod_left]
                . cases arm2; rename_i he32a rest1; cases rest1; rename_i he32b rest2; cases rest2; rename_i hm32a hm32b
                  have hmul := finite_same_div hsame (by omega)
                  have hp : 2 ^ 30 <= 2 ^ (e32 - ((e : Int) - 1075)).toNat := pow2_le_pow2 (by omega)
                  have h1 : 8388608 * 2 ^ 30 <= m32 * 2 ^ (e32 - ((e : Int) - 1075)).toNat := Nat.mul_le_mul hm32a hp
                  rw [pow2_30] at h1; omega
  . intro h
    rw [hdec]
    let sbit : Nat := if neg then 2147483648 else 0
    have hsbit_le : sbit <= 2147483648 := by cases neg <;> simp [sbit] <;> omega
    rcases h with he2047 | arm2 | arm3 | arm4 | arm5 | arm6
    . simp only [he2047, reduceIte, ite_true, ite_false]
      by_cases hf0 : f = 0
      . simp only [hf0, reduceIte, ite_true, ite_false]
        refine (.intro (sbit + 2139095040) (.intro (by omega) ?_))
        dsimp only [sbit]; rw [decodeF32_inf]; rfl
      . simp only [hf0, reduceIte, ite_true, ite_false]
        refine (.intro 2143289344 (.intro (by omega) ?_))
        rw [decodeF32_nan]; trivial
    . cases arm2; rename_i he0 rest1; cases rest1; rename_i hfhi0 hlo0
      have hf0 : f = 0 := by dsimp only [f]; omega
      simp only [he0, hf0, reduceIte, ite_true, ite_false]
      refine (.intro sbit (.intro (by omega) ?_))
      dsimp only [sbit]; rw [decodeF32_zero]; rfl
    . cases arm3; rename_i h1 rest1; cases rest1; rename_i h2 hmod
      simp only [show Ne (e) 2047 by omega, show Ne (e) 0 by omega, reduceIte, ite_true, ite_false]
      have hlo_eq : (lo / 536870912) * 536870912 = lo := by omega
      let m32 := fhi * 8 + lo / 536870912
      have hm32_lt : m32 < 8388608 := by dsimp only [m32]; omega
      refine (.intro (sbit + (e - 896) * 8388608 + m32) (.intro (by omega) ?_))
      dsimp only [sbit]
      rw [decodeF32_normal neg (e - 896) m32 (by omega) (by omega) hm32_lt]
      unfold IeeeSameVal
      refine (.intro rfl (.intro (by omega) (.intro (by omega) ?_)))
      simp only [show ((e - 896 : Nat) : Int) - 150 >= (e : Int) - 1075 by omega, reduceIte, ite_true, ite_false]
      rw [show ((((e - 896 : Nat) : Int) - 150) - ((e : Int) - 1075)).toNat = 29 by omega, pow2_29]
      dsimp only [m32, f]
      have h83 : (8388608 : Nat) * 536870912 = 4503599627370496 := by
        rw [<- pow2_23, <- pow2_29, <- Nat.pow_add, show 23 + 29 = 32 + 20 from rfl, Nat.pow_add, pow2_32, pow2_20]
      have h85 : (8 : Nat) * 536870912 = 4294967296 := by
        rw [show (8 : Nat) = 2 ^ 3 from rfl, <- pow2_29, <- Nat.pow_add, show 3 + 29 = 32 from rfl, pow2_32]
      rw [Nat.add_mul, Nat.add_mul, Nat.mul_assoc, hlo_eq, h83, h85]
    . cases arm4; rename_i he896 hmod
      subst he896
      simp only [show Ne ((896 : Nat)) 2047 by omega, show Ne ((896 : Nat)) 0 by omega, reduceIte, ite_true, ite_false]
      let q := 4194304 + fhi * 4 + lo / 1073741824
      refine (.intro (sbit + q) (.intro (by dsimp only [q]; omega) ?_))
      unfold decodeF32 IeeeSameVal
      have hneg' : decide ((sbit + q) / 2147483648 = 1) = neg := by cases neg <;> simp [sbit, q] <;> omega
      have he32 : ((sbit + q) / 8388608) % 256 = 0 := by cases neg <;> simp [sbit, q] <;> omega
      have hf32 : (sbit + q) % 8388608 = q := by cases neg <;> (dsimp only [sbit, q]; simp only [Bool.false_eq_true,
        reduceIte, ite_true, ite_false, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
      dsimp only; rw [hneg', he32, hf32]
      simp only [show Ne ((0 : Nat)) 255 by omega, reduceIte, ite_true, ite_false, show Ne q 0 by dsimp only [q]; omega]
      refine (.intro trivial (.intro (by dsimp only [q]; omega) (.intro (by omega) ?_)))
      simp only [show (-149 : Int) >= ((896 : Nat) : Int) - 1075 by omega, reduceIte, ite_true, ite_false]
      rw [show ((-149 : Int) - (((896 : Nat) : Int) - 1075)).toNat = 30 by omega, pow2_30]
      dsimp only [q, f]; omega
    . cases arm5; rename_i he895 hmod
      subst he895
      simp only [show Ne ((895 : Nat)) 2047 by omega, show Ne ((895 : Nat)) 0 by omega, reduceIte, ite_true, ite_false]
      let q := 2097152 + fhi * 2 + lo / 2147483648
      refine (.intro (sbit + q) (.intro (by dsimp only [q]; omega) ?_))
      unfold decodeF32 IeeeSameVal
      have hneg' : decide ((sbit + q) / 2147483648 = 1) = neg := by cases neg <;> simp [sbit, q] <;> omega
      have he32 : ((sbit + q) / 8388608) % 256 = 0 := by cases neg <;> simp [sbit, q] <;> omega
      have hf32 : (sbit + q) % 8388608 = q := by cases neg <;> (dsimp only [sbit, q]; simp only [Bool.false_eq_true,
        reduceIte, ite_true, ite_false, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
      dsimp only; rw [hneg', he32, hf32]
      simp only [show Ne ((0 : Nat)) 255 by omega, reduceIte, ite_true, ite_false, show Ne q 0 by dsimp only [q]; omega]
      refine (.intro trivial (.intro (by dsimp only [q]; omega) (.intro (by omega) ?_)))
      simp only [show (-149 : Int) >= ((895 : Nat) : Int) - 1075 by omega, reduceIte, ite_true, ite_false]
      have h31 : (2 : Nat) ^ 31 = 2147483648 := by rw [show (31 : Nat) = 30 + 1 from rfl, Nat.pow_add, pow2_30]
      rw [show ((-149 : Int) - (((895 : Nat) : Int) - 1075)).toNat = 31 by omega, h31]
      dsimp only [q, f]; omega
    . cases arm6; rename_i h1 rest1; cases rest1; rename_i h2 rest2; cases rest2; rename_i hlo0 hmod
      simp only [show Ne (e) 2047 by omega, show Ne (e) 0 by omega, reduceIte, ite_true, ite_false]
      let d := 2 ^ (894 - e)
      have hd_pos : 0 < d := pow2_pos _
      have hd_div : 1048576 % d = 0 := by
        have hmul : d * 2 ^ (20 - (894 - e)) = 1048576 := by
          dsimp only [d]; rw [<- Nat.pow_add, show (894 - e) + (20 - (894 - e)) = 20 by omega, pow2_20]
        rw [<- hmul, Nat.mul_mod_right]
      have hsum_mod : (1048576 + fhi) % d = 0 := by
        rw [Nat.add_mod, hd_div, show fhi % d = 0 from hmod]; simp
      let q := (1048576 + fhi) / d
      have hq_mul : q * d = 1048576 + fhi := by
        have := Nat.div_add_mod (1048576 + fhi) d; rw [hsum_mod, Nat.add_zero, Nat.mul_comm] at this; exact this
      have hq_lo : 1 <= q := by
        cases hq : q with
        | zero => rw [hq, Nat.zero_mul] at hq_mul; omega
        | succ _ => omega
      have hq_hi : q < 8388608 := by
        have h1 : q * 1 <= q * d := Nat.mul_le_mul_left q hd_pos
        rw [hq_mul] at h1; omega
      refine (.intro (sbit + q) (.intro (by omega) ?_))
      unfold decodeF32 IeeeSameVal
      have hneg' : decide ((sbit + q) / 2147483648 = 1) = neg := by cases neg <;> simp [sbit] <;> omega
      have he32 : ((sbit + q) / 8388608) % 256 = 0 := by cases neg <;> simp [sbit] <;> omega
      have hf32 : (sbit + q) % 8388608 = q := by cases neg <;> (dsimp only [sbit]; simp only [Bool.false_eq_true,
        reduceIte, ite_true, ite_false, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
      dsimp only; rw [hneg', he32, hf32]
      simp only [show Ne ((0 : Nat)) 255 by omega, reduceIte, ite_true, ite_false, show Ne q 0 by omega]
      refine (.intro trivial (.intro (by omega) (.intro (by omega) ?_)))
      simp only [show (-149 : Int) >= (e : Int) - 1075 by omega, reduceIte, ite_true, ite_false]
      rw [show ((-149 : Int) - ((e : Int) - 1075)).toNat = 926 - e by omega]
      have hsplit : 2 ^ (926 - e) = d * 4294967296 := by
        dsimp only [d]; rw [<- pow2_32, <- Nat.pow_add, show (894 - e) + 32 = 926 - e by omega]
      rw [hsplit, <- Nat.mul_assoc, hq_mul]; dsimp only [f]; rw [hlo0, Nat.add_zero]; omega

private theorem decodeF16_nan_iff (u : Nat) (hu : u < 65536) :
    decodeF16 u = .nan <-> u % 32768 > 31744 := by
  unfold decodeF16; dsimp only
  by_cases he : u / 1024 % 32 = 31
  . simp only [he, reduceIte, ite_true, ite_false]
    by_cases hf : u % 1024 = 0
    . simp only [hf, reduceIte, ite_true, ite_false]; constructor <;> intro h <;> (try cases h) <;> omega
    . simp only [hf, reduceIte, ite_true, ite_false]; exact (.intro (fun _ => by omega) (fun _ => trivial))
  . simp only [he, reduceIte, ite_true, ite_false]
    by_cases he0 : u / 1024 % 32 = 0
    . simp only [he0, reduceIte, ite_true, ite_false]
      by_cases hf : u % 1024 = 0 <;> simp only [hf, reduceIte, ite_true, ite_false] <;>
        (constructor <;> intro h <;> (try cases h) <;> omega)
    . simp only [he0, reduceIte, ite_true, ite_false]; constructor <;> intro h <;> (try cases h) <;> omega

private theorem specPow2_eq_nat (k : Nat) : SpecPow2 k = ((2 ^ k : Nat) : Int) := by
  unfold SpecPow2; induction k with
  | zero => rfl
  | succ k ih => rw [Int.pow_succ, Nat.pow_succ, Int.natCast_mul, ih]; rfl

theorem cbor_float_canon_iff (ai hi lo : Int) :
    cbor_checked_cbor_float_canon_p_typed ai hi lo = true <-> Rfc8949FloatCanon ai hi lo := by
  have cbor_float_canon_arith_iff :
      cbor_checked_cbor_float_canon_p_typed ai hi lo = true <-> Rfc8949FloatCanonArith ai hi lo := by
    unfold cbor_checked_cbor_float_canon_p_typed Rfc8949FloatCanonArith
    by_cases h25 : ai = 25
    . subst h25
      simp only [reduceDIte, dite_true, dite_false, alien_fmod_pos_eq _ 32768 (by omega), Bool.and_eq_true,
        Bool.or_eq_true,
                 decide_eq_true_eq, show Ne ((25 : Int)) 26 by omega, show Ne ((25 : Int)) 27 by omega,
                 true_and, false_and, or_false]
      exact (.intro (fun (.intro (.intro (.intro h1 h2) h3) h4) => (.intro h1 (.intro h2 (.intro h3 h4)))) (fun
        (.intro h1 (.intro h2 (.intro h3 h4))) => (.intro (.intro (.intro h1 h2) h3) h4)))
    . by_cases h26 : ai = 26
      . subst h26
        simp only [show Not ((26 : Int) = 25) by omega, reduceDIte, dite_true, dite_false,
                   show Not ((26 : Int) = 27) by omega, true_and, false_and, false_or, or_false]
        by_cases hrg : Not (hi = 0) \/ lo < 0 \/ lo > 4294967295
        . have hor : (((!(decide (hi = 0))) || (decide (lo < 0))) || (decide (lo > 4294967295))) = true := by
            simp only [Bool.or_eq_true, alien_not_bang_eq_true, decide_eq_false_iff_not, decide_eq_true_eq]; omega
          simp only [hor, reduceDIte, dite_true, dite_false, Bool.false_eq_true, false_iff]; omega
        . have hor : (((!(decide (hi = 0))) || (decide (lo < 0))) || (decide (lo > 4294967295))) = false := by
            simp only [Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_true_eq, decide_eq_false_iff_not]; omega
          simp only [hor, Bool.false_eq_true, reduceDIte, dite_true, dite_false, alien_fdiv_pos_eq _ 8388608 (by omega),
                     alien_fmod_pos_eq _ 256 (by omega), alien_fmod_pos_eq _ 8388608 (by omega)]
          let e := lo / 8388608 % 256
          have hhi : hi = 0 := by omega
          have hlo0 : 0 <= lo := by omega
          have hlo1 : lo <= 4294967295 := by omega
          by_cases he255 : e = 255
          . simp only [show lo / 8388608 % 256 = 255 from he255, reduceDIte, dite_true, dite_false, Bool.false_eq_true,
              false_iff]; omega
          . by_cases he0 : e = 0
            . rw [dite_eq_right_of_eq_false (eq_false he255), dite_eq_left_of_eq_true (eq_true he0)]
              simp only [decide_eq_true_eq]
              exact (.intro (fun h => (.intro hhi (.intro hlo0 (.intro hlo1 (.intro he255 (.intro (fun _ => h)
                (.intro (fun hc => by omega) (fun hc => by omega)))))))) (fun h => h.2.2.2.2.1 he0))
            . by_cases hnorm : 113 <= e /\ e <= 142
              . have hcond : ((decide (lo / 8388608 % 256 >= 113)) && (decide (lo / 8388608 % 256 <= 142))) = true := by
                  simp only [Bool.and_eq_true, decide_eq_true_eq]; exact hnorm
                rw [dite_eq_right_of_eq_false (eq_false he255), dite_eq_right_of_eq_false (eq_false he0),
                    dite_eq_left_of_eq_true (eq_true hcond)]
                simp only [alien_fmod_pos_eq _ 8192 (by omega), alien_not_bang_eq_true, decide_eq_false_iff_not]
                exact (.intro (fun h => (.intro hhi (.intro hlo0 (.intro hlo1 (.intro he255
                  (.intro (fun hc => absurd hc he0) (.intro (fun _ => h) (fun hc => by omega)))))))) (fun h =>
                  h.2.2.2.2.2.1 hnorm))
              . have hcond : ((decide (lo / 8388608 % 256 >= 113)) && (decide (lo / 8388608 % 256 <= 142))) = false :=
                  by
                  simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
                by_cases hsub : 103 <= e /\ e <= 112
                . have hcond2 : ((decide (lo / 8388608 % 256 >= 103)) && (decide (lo / 8388608 % 256 <= 112))) = true :=
                    by
                    simp only [Bool.and_eq_true, decide_eq_true_eq]; exact hsub
                  have hp := pow2_small_exact (126 - e) (by omega) (by omega)
                  rw [dite_eq_right_of_eq_false (eq_false he255), dite_eq_right_of_eq_false (eq_false he0),
                      dite_eq_right_of_eq_false (eq_false (by rw [hcond]; exact Bool.false_ne_true)),
                      dite_eq_left_of_eq_true (eq_true hcond2)]
                  rw [show cbor_checked_pow2_small_typed (126 - lo / 8388608 % 256) = SpecPow2 (126 - e).toNat from
                    hp.1,
                      dite_eq_left_of_eq_true (eq_true (show SpecPow2 (126 - e).toNat > 0 by omega))]
                  simp only [alien_fmod_pos_eq _ (SpecPow2 (126 - e).toNat) (by omega),
                             alien_not_bang_eq_true, decide_eq_false_iff_not]
                  exact (.intro (fun h => (.intro hhi (.intro hlo0 (.intro hlo1 (.intro he255
                    (.intro (fun hc => absurd hc he0) (.intro (fun hc => absurd hc hnorm) (fun _ => h)))))))) (fun h =>
                    h.2.2.2.2.2.2 hsub))
                . have hcond2 : ((decide (lo / 8388608 % 256 >= 103)) && (decide (lo / 8388608 % 256 <= 112))) = false
                    := by
                    simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
                  rw [dite_eq_right_of_eq_false (eq_false he255), dite_eq_right_of_eq_false (eq_false he0),
                      dite_eq_right_of_eq_false (eq_false (by rw [hcond]; exact Bool.false_ne_true)),
                      dite_eq_right_of_eq_false (eq_false (by rw [hcond2]; exact Bool.false_ne_true))]
                  simp only [true_iff]
                  exact (.intro hhi (.intro hlo0 (.intro hlo1 (.intro he255 (.intro (fun hc => absurd hc he0)
                    (.intro (fun hc => absurd hc hnorm) (fun hc => absurd hc hsub)))))))
      . by_cases h27 : ai = 27
        . subst h27
          simp only [show Not ((27 : Int) = 25) by omega, show Not ((27 : Int) = 26) by omega,
                     reduceDIte, dite_true, dite_false, true_and, false_and, false_or]
          by_cases hrg : hi < 0 \/ hi > 4294967295 \/ lo < 0 \/ lo > 4294967295
          . have hor : ((((decide (hi < 0)) || (decide (hi > 4294967295))) || (decide (lo < 0))) ||
                        (decide (lo > 4294967295))) = true := by
              simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
            simp only [hor, reduceDIte, dite_true, dite_false, Bool.false_eq_true, false_iff]; omega
          . have hor : ((((decide (hi < 0)) || (decide (hi > 4294967295))) || (decide (lo < 0))) ||
                        (decide (lo > 4294967295))) = false := by
              simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
            simp only [hor, Bool.false_eq_true, reduceDIte, dite_true, dite_false, alien_fdiv_pos_eq _ 1048576
              (by omega),
                       alien_fmod_pos_eq _ 2048 (by omega), alien_fmod_pos_eq _ 1048576 (by omega)]
            let e := hi / 1048576 % 2048
            have hhi0 : 0 <= hi := by omega
            have hhi1 : hi <= 4294967295 := by omega
            have hlo0 : 0 <= lo := by omega
            have hlo1 : lo <= 4294967295 := by omega
            by_cases he2047 : e = 2047
            . rw [dite_eq_left_of_eq_true (eq_true he2047)]; simp only [Bool.false_eq_true, false_iff]
              intro h; exact h.2.2.2.2.1 he2047
            . rw [dite_eq_right_of_eq_false (eq_false he2047)]
              by_cases he0 : e = 0
              . rw [dite_eq_left_of_eq_true (eq_true he0)]; simp only [Bool.or_eq_true, decide_eq_true_eq]
                exact (.intro (fun h => (.intro hhi0 (.intro hhi1 (.intro hlo0 (.intro hlo1 (.intro he2047
                  (.intro (fun _ => h) (.intro (fun hc => by omega) (.intro (fun hc => by omega)
                  (.intro (fun hc => by omega) (fun hc => by omega))))))))))) (fun h => h.2.2.2.2.2.1 he0))
              . rw [dite_eq_right_of_eq_false (eq_false he0)]
                by_cases hnorm : 897 <= e /\ e <= 1150
                . have hc : ((decide (hi / 1048576 % 2048 >= 897)) && (decide (hi / 1048576 % 2048 <= 1150))) = true :=
                    by
                    simp only [Bool.and_eq_true, decide_eq_true_eq]; exact hnorm
                  rw [dite_eq_left_of_eq_true (eq_true hc)]
                  simp only [alien_fmod_pos_eq _ 536870912 (by omega), alien_not_bang_eq_true, decide_eq_false_iff_not]
                  exact (.intro (fun h => (.intro hhi0 (.intro hhi1 (.intro hlo0 (.intro hlo1 (.intro he2047
                    (.intro (fun h0 => absurd h0 he0) (.intro (fun _ => h) (.intro (fun h8 => by omega)
                    (.intro (fun h8 => by omega) (fun hs => by omega))))))))))) (fun h => h.2.2.2.2.2.2.1 hnorm))
                . have hc : ((decide (hi / 1048576 % 2048 >= 897)) && (decide (hi / 1048576 % 2048 <= 1150))) = false :=
                    by
                    simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
                  rw [dite_eq_right_of_eq_false (eq_false (by rw [hc]; exact Bool.false_ne_true))]
                  by_cases he896 : e = 896
                  . rw [dite_eq_left_of_eq_true (eq_true he896)]
                    simp only [alien_fmod_pos_eq _ 1073741824 (by omega), alien_not_bang_eq_true,
                      decide_eq_false_iff_not]
                    exact (.intro (fun h => (.intro hhi0 (.intro hhi1 (.intro hlo0 (.intro hlo1 (.intro he2047
                      (.intro (fun h0 => absurd h0 he0) (.intro (fun hn => absurd hn hnorm) (.intro (fun _ => h)
                      (.intro (fun h8 => by omega) (fun hs => by omega))))))))))) (fun h => h.2.2.2.2.2.2.2.1 he896))
                  . rw [dite_eq_right_of_eq_false (eq_false he896)]
                    by_cases he895 : e = 895
                    . rw [dite_eq_left_of_eq_true (eq_true he895)]
                      simp only [alien_fmod_pos_eq _ 2147483648 (by omega), alien_not_bang_eq_true,
                        decide_eq_false_iff_not]
                      exact (.intro (fun h => (.intro hhi0 (.intro hhi1 (.intro hlo0 (.intro hlo1 (.intro he2047
                        (.intro (fun h0 => absurd h0 he0) (.intro (fun hn => absurd hn hnorm)
                        (.intro (fun h8 => absurd h8 he896) (.intro (fun _ => h) (fun hs => by omega))))))))))) (fun h
                        => h.2.2.2.2.2.2.2.2.1 he895))
                    . rw [dite_eq_right_of_eq_false (eq_false he895)]
                      by_cases hsub : 874 <= e /\ e <= 894
                      . have hc2 : ((decide (hi / 1048576 % 2048 >= 874)) && (decide (hi / 1048576 % 2048 <= 894))) =
                          true := by
                          simp only [Bool.and_eq_true, decide_eq_true_eq]; exact hsub
                        have hp := pow2_small_exact (894 - e) (by omega) (by omega)
                        rw [dite_eq_left_of_eq_true (eq_true hc2),
                            show cbor_checked_pow2_small_typed (894 - hi / 1048576 % 2048) = SpecPow2 (894 - e).toNat
                              from hp.1,
                            dite_eq_left_of_eq_true (eq_true (show SpecPow2 (894 - e).toNat > 0 by omega))]
                        simp only [alien_fmod_pos_eq _ (SpecPow2 (894 - e).toNat) (by omega),
                                   Bool.or_eq_true, alien_not_bang_eq_true, decide_eq_false_iff_not]
                        exact (.intro (fun h => (.intro hhi0 (.intro hhi1 (.intro hlo0 (.intro hlo1 (.intro he2047
                          (.intro (fun h0 => absurd h0 he0) (.intro (fun hn => absurd hn hnorm)
                          (.intro (fun h8 => absurd h8 he896) (.intro (fun h8 => absurd h8 he895) (fun _ => h)))))))))))
                          (fun h => h.2.2.2.2.2.2.2.2.2 hsub))
                      . have hc2 : ((decide (hi / 1048576 % 2048 >= 874)) && (decide (hi / 1048576 % 2048 <= 894))) =
                          false := by
                          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
                        rw [dite_eq_right_of_eq_false (eq_false (by rw [hc2]; exact Bool.false_ne_true))]
                        simp only [true_iff]
                        exact (.intro hhi0 (.intro hhi1 (.intro hlo0 (.intro hlo1 (.intro he2047
                          (.intro (fun h0 => absurd h0 he0) (.intro (fun hn => absurd hn hnorm)
                          (.intro (fun h8 => absurd h8 he896) (.intro (fun h8 => absurd h8 he895) (fun hs => absurd hs
                          hsub))))))))))
        . simp only [h25, h26, h27, reduceDIte, dite_true, dite_false, Bool.false_eq_true, false_and, or_self]
  rw [cbor_float_canon_arith_iff]
  unfold Rfc8949FloatCanonArith Rfc8949FloatCanon
  constructor
  . intro alternatives; rcases alternatives with arm1 | arm2 | arm3
    . cases arm1; rename_i h25 rest1; cases rest1; rename_i hhi rest2; cases rest2; rename_i hl0 rest3; cases rest3;
        rename_i hl1 hnan
      refine Or.inl (.intro h25 (.intro hhi (.intro hl0 (.intro hl1 (fun hd => ?_)))))
      have hgt := (decodeF16_nan_iff lo.toNat (by omega)).1 hd
      have hmod : (lo.toNat % 32768 : Int) = lo % 32768 := by omega
      omega
    . cases arm2; rename_i h26 rest1; cases rest1; rename_i hhi rest2; cases rest2; rename_i hl0 rest3; cases rest3;
        rename_i hl1 rest4; cases rest4; rename_i he255 rest5; cases rest5; rename_i he0 rest6; cases rest6;
        rename_i hnorm hsub
      refine Or.inr (Or.inl (.intro h26 (.intro hhi (.intro hl0 (.intro hl1 (fun hfits => ?_))))))
      have hf := (fitsInF16_decodeF32_iff lo.toNat (by omega)).1 hfits
      have he_eq : ((lo.toNat / 8388608 % 256 : Nat) : Int) = lo / 8388608 % 256 := by omega
      have hm_eq : ((lo.toNat % 8388608 : Nat) : Int) = lo % 8388608 := by omega
      rcases hf with h1 | arm2 | arm3 | arm4
      . exact he255 (by omega)
      . cases arm2; rename_i h1 h2
        have := he0 (by omega); omega
      . cases arm3; rename_i h1 rest1; cases rest1; rename_i h2 h3
        exact hnorm (.intro (by omega) (by omega)) (by omega)
      . cases arm4; rename_i h1 rest1; cases rest1; rename_i h2 h3
        have hne := hsub (.intro (by omega) (by omega))
        have hk : (126 - lo / 8388608 % 256).toNat = 126 - lo.toNat / 8388608 % 256 := by omega
        rw [hk, specPow2_eq_nat] at hne
        have hmi : lo % 8388608 % ((2 ^ (126 - lo.toNat / 8388608 % 256) : Nat) : Int) =
                   ((lo.toNat % 8388608 % 2 ^ (126 - lo.toNat / 8388608 % 256) : Nat) : Int) := by
          rw [<- hm_eq]; exact (Int.natCast_emod _ _).symm
        rw [hmi, h3] at hne; exact hne rfl
    . cases arm3; rename_i h27 rest1; cases rest1; rename_i hh0 rest2; cases rest2; rename_i hh1 rest3; cases rest3;
        rename_i hl0 rest4; cases rest4; rename_i hl1 rest5; cases rest5; rename_i he2047 rest6; cases rest6;
        rename_i he0 rest7; cases rest7; rename_i hnorm rest8; cases rest8; rename_i h896 rest9; cases rest9;
        rename_i h895 hsub
      refine Or.inr (Or.inr (.intro h27 (.intro hh0 (.intro hh1 (.intro hl0 (.intro hl1 (fun hfits => ?_)))))))
      have hf := (fitsInF32_decodeF64_iff hi.toNat lo.toNat (by omega) (by omega)).1 hfits
      have he_eq : ((hi.toNat / 1048576 % 2048 : Nat) : Int) = hi / 1048576 % 2048 := by omega
      have hfhi_eq : ((hi.toNat % 1048576 : Nat) : Int) = hi % 1048576 := by omega
      rcases hf with h1 | arm2 | arm3 | arm4 | arm5 | arm6
      . exact he2047 (by omega)
      . cases arm2; rename_i h1 rest1; cases rest1; rename_i h2 h3
        have := he0 (by omega); omega
      . cases arm3; rename_i h1 rest1; cases rest1; rename_i h2 h3
        exact hnorm (.intro (by omega) (by omega)) (by omega)
      . cases arm4; rename_i h1 h2
        exact h896 (by omega) (by omega)
      . cases arm5; rename_i h1 h2
        exact h895 (by omega) (by omega)
      . cases arm6; rename_i h1 rest1; cases rest1; rename_i h2 rest2; cases rest2; rename_i h3 h4
        have hne := hsub (.intro (by omega) (by omega))
        rcases hne with hlo_ne | hfhi_ne
        . exact hlo_ne (by omega)
        . have hk : (894 - hi / 1048576 % 2048).toNat = 894 - hi.toNat / 1048576 % 2048 := by omega
          rw [hk, specPow2_eq_nat] at hfhi_ne
          have hfi : hi % 1048576 % ((2 ^ (894 - hi.toNat / 1048576 % 2048) : Nat) : Int) =
                     ((hi.toNat % 1048576 % 2 ^ (894 - hi.toNat / 1048576 % 2048) : Nat) : Int) := by
            rw [<- hfhi_eq]; exact (Int.natCast_emod _ _).symm
          rw [hfi, h4] at hfhi_ne; exact hfhi_ne rfl
  . intro alternatives; rcases alternatives with arm1 | arm2 | arm3
    . cases arm1; rename_i h25 rest1; cases rest1; rename_i hhi rest2; cases rest2; rename_i hl0 rest3; cases rest3;
        rename_i hl1 hnan
      refine Or.inl (.intro h25 (.intro hhi (.intro hl0 (.intro hl1 ?_))))
      by_cases hle : lo % 32768 <= 31744
      . exact Or.inl hle
      . exact Or.inr (hnan ((decodeF16_nan_iff lo.toNat (by omega)).2 (by omega)))
    . cases arm2; rename_i h26 rest1; cases rest1; rename_i hhi rest2; cases rest2; rename_i hl0 rest3; cases rest3;
        rename_i hl1 hnf
      have hiff := fitsInF16_decodeF32_iff lo.toNat (by omega)
      have he_eq : ((lo.toNat / 8388608 % 256 : Nat) : Int) = lo / 8388608 % 256 := by omega
      have hm_eq : ((lo.toNat % 8388608 : Nat) : Int) = lo % 8388608 := by omega
      refine Or.inr (Or.inl (.intro h26 (.intro hhi (.intro hl0 (.intro hl1 (.intro ?_ (.intro ?_ (.intro ?_ ?_))))))))
      . intro h; exact hnf (hiff.2 (Or.inl (by omega)))
      . intro h
        by_cases hm0 : lo % 8388608 = 0
        . exfalso; exact hnf (hiff.2 (Or.inr (Or.inl (.intro (by omega) (by omega)))))
        . omega
      . refine fun (.intro h1 h2) hm0 => ?_; exact hnf (hiff.2 (Or.inr (Or.inr (Or.inl (.intro (by omega) (.intro
          (by omega) (by omega)))))))
      . refine fun (.intro h1 h2) hm0 => ?_
        have hk : (126 - lo / 8388608 % 256).toNat = 126 - lo.toNat / 8388608 % 256 := by omega
        rw [hk, specPow2_eq_nat] at hm0
        have hmi : lo % 8388608 % ((2 ^ (126 - lo.toNat / 8388608 % 256) : Nat) : Int) =
                   ((lo.toNat % 8388608 % 2 ^ (126 - lo.toNat / 8388608 % 256) : Nat) : Int) := by
          rw [<- hm_eq]; exact (Int.natCast_emod _ _).symm
        rw [hmi] at hm0
        exact hnf (hiff.2 (Or.inr (Or.inr (Or.inr (.intro (by omega) (.intro (by omega) (by omega)))))))
    . cases arm3; rename_i h27 rest1; cases rest1; rename_i hh0 rest2; cases rest2; rename_i hh1 rest3; cases rest3;
        rename_i hl0 rest4; cases rest4; rename_i hl1 hnf
      have hiff := fitsInF32_decodeF64_iff hi.toNat lo.toNat (by omega) (by omega)
      have he_eq : ((hi.toNat / 1048576 % 2048 : Nat) : Int) = hi / 1048576 % 2048 := by omega
      have hfhi_eq : ((hi.toNat % 1048576 : Nat) : Int) = hi % 1048576 := by omega
      refine Or.inr (Or.inr (.intro h27 (.intro hh0 (.intro hh1 (.intro hl0 (.intro hl1 (.intro ?_ (.intro ?_ (.intro ?_
        (.intro ?_ (.intro ?_ ?_)))))))))))
      . intro h; exact hnf (hiff.2 (Or.inl (by omega)))
      . intro h
        by_cases h0 : hi % 1048576 = 0 /\ lo = 0
        . exfalso; exact hnf (hiff.2 (Or.inr (Or.inl (.intro (by omega) (.intro (by omega) (by omega))))))
        . omega
      . refine fun (.intro h1 h2) hm0 => ?_; exact hnf (hiff.2 (Or.inr (Or.inr (Or.inl (.intro (by omega) (.intro
          (by omega) (by omega)))))))
      . intro h1 hm0; exact hnf (hiff.2 (Or.inr (Or.inr (Or.inr (Or.inl (.intro (by omega) (by omega)))))))
      . intro h1 hm0; exact hnf (hiff.2 (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl (.intro (by omega) (by omega))))))))
      . refine fun (.intro h1 h2) => ?_
        by_cases hlo0 : lo = 0
        . right; intro hf0
          have hk : (894 - hi / 1048576 % 2048).toNat = 894 - hi.toNat / 1048576 % 2048 := by omega
          rw [hk, specPow2_eq_nat] at hf0
          have hfi : hi % 1048576 % ((2 ^ (894 - hi.toNat / 1048576 % 2048) : Nat) : Int) =
                     ((hi.toNat % 1048576 % 2 ^ (894 - hi.toNat / 1048576 % 2048) : Nat) : Int) := by
            rw [<- hfhi_eq]; exact (Int.natCast_emod _ _).symm
          rw [hfi] at hf0
          exact hnf (hiff.2 (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (.intro (by omega) (.intro (by omega) (.intro
            (by omega) (by omega))))))))))
        . exact Or.inl hlo0


/-! ## Section 2: RFC 3629 UTF-8 Validator (Universal Iff) -/

private theorem utf8_cont_iff (buf : List Int) (i endp lo hi : Int)
    (he : endp <= aU8VecLenTyped buf) :
    cbor_checked_utf8_cont_p_typed buf i endp lo hi = true <->
      (0 <= i /\ i < endp /\ lo <= aU8VecRefTyped buf i /\ aU8VecRefTyped buf i <= hi) := by
  unfold cbor_checked_utf8_cont_p_typed
  split <;> simp only [Bool.and_eq_true, decide_eq_true_eq, Bool.false_eq_true, false_iff] at * <;> omega

private theorem guard_bool_true {p : Prop} [Decidable p] (b : Bool) :
    (if _h : p then b else false) = true <-> p /\ b = true := by
  by_cases h : p <;> simp only [h, dite_true, dite_false, true_and, false_and, Bool.false_eq_true]

theorem cbor_utf8_step_iff (buf : List Int) (i endp w : Int) (he : endp <= aU8VecLenTyped buf) :
    (w > 0 /\ cbor_checked_utf8_step_typed buf i endp = w) <-> Rfc3629CharAt buf i endp w := by
  unfold cbor_checked_utf8_step_typed Rfc3629CharAt
  simp only [guard_bool_true, Bool.or_eq_true, decide_eq_true_eq, utf8_cont_iff _ _ _ _ _ he]
  repeat' (first | omega | (split <;> (try dsimp only)))
  all_goals
    rename_i h
    repeat' (first | omega | split at h)

private theorem utf8_char_det {buf : List Int} {i endp w1 w2 : Int}
    (h1 : Rfc3629CharAt buf i endp w1) (h2 : Rfc3629CharAt buf i endp w2) : w1 = w2 := by
  unfold Rfc3629CharAt at h1 h2; omega

private theorem utf8_loop_iff (k : Nat) :
    forall (buf : List Int) (i endp rem : Int) (hrem : 0 <= rem),
      rem = (k : Int) -> 0 <= i -> i <= endp -> endp <= aU8VecLenTyped buf -> endp - i <= rem ->
      (cbor_checked_cbor_utf8_loop_typed buf i endp rem hrem = true <-> Rfc3629Valid buf i endp) := by
  induction k with
  | zero =>
    intro buf i endp rem hrem hk hi0 hie he hdiff
    have heq : i = endp := by omega
    subst heq; rw [cbor_checked_cbor_utf8_loop_typed]
    simp only [Int.le_refl, reduceDIte, dite_true, dite_false, decide_true, true_iff]
    exact Rfc3629Valid.empty i
  | succ k ih =>
    intro buf i endp rem hrem hk hi0 hie he hdiff
    rw [cbor_checked_cbor_utf8_loop_typed]
    by_cases hge : i >= endp
    . have heq : i = endp := by omega
      subst heq; simp only [Int.le_refl, reduceDIte, dite_true, dite_false, decide_true, true_iff];
        exact Rfc3629Valid.empty i
    . simp only [hge, show Not (rem <= 0) by omega, reduceDIte, dite_true, dite_false]
      have hst_spec : (cbor_checked_utf8_step_typed buf i endp > 0 /\
                       cbor_checked_utf8_step_typed buf i endp = cbor_checked_utf8_step_typed buf i endp) <->
                      Rfc3629CharAt buf i endp (cbor_checked_utf8_step_typed buf i endp) :=
        cbor_utf8_step_iff buf i endp (cbor_checked_utf8_step_typed buf i endp) he
      by_cases hok : cbor_checked_utf8_step_typed buf i endp > 0 /\
                     cbor_checked_utf8_step_typed buf i endp <= endp - i
      . have hct : ((decide (cbor_checked_utf8_step_typed buf i endp > 0)) &&
                    (decide (cbor_checked_utf8_step_typed buf i endp <= endp - i))) = true := by
          simp only [Bool.and_eq_true, decide_eq_true_eq]; exact hok
        have hchar : Rfc3629CharAt buf i endp (cbor_checked_utf8_step_typed buf i endp) := hst_spec.1 (.intro hok.1 rfl)
        simp only [hct, reduceDIte, dite_true, dite_false]
        have htail := ih buf (i + cbor_checked_utf8_step_typed buf i endp) endp (rem - 1) (by omega) (by omega)
                        (by omega) (by omega) he (by omega)
        constructor
        . intro h; exact Rfc3629Valid.cons i endp (cbor_checked_utf8_step_typed buf i endp) hchar (htail.1 h)
        . intro hv; cases hv with
          | empty => omega
          | cons _ _ w hw hrest =>
            have hweq : w = cbor_checked_utf8_step_typed buf i endp := utf8_char_det hw hchar
            subst hweq; exact htail.2 hrest
      . have hcf : ((decide (cbor_checked_utf8_step_typed buf i endp > 0)) &&
                    (decide (cbor_checked_utf8_step_typed buf i endp <= endp - i))) = false := by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hcf, Bool.false_eq_true, reduceDIte, dite_true, dite_false, false_iff]
        intro hv; cases hv with
        | empty => omega
        | cons _ _ w hw _ =>
          have hst_w := (cbor_utf8_step_iff buf i endp w he).2 hw
          have hle : w <= endp - i := by unfold Rfc3629CharAt at hw; omega
          omega

theorem cbor_utf8_valid_iff (buf : List Int) (p endp : Int) :
    cbor_checked_cbor_utf8_valid_p_typed buf p endp = true <->
      (0 <= p /\ p <= endp /\ endp <= aU8VecLenTyped buf /\ Rfc3629Valid buf p endp) := by
  unfold cbor_checked_cbor_utf8_valid_p_typed
  by_cases hrg : 0 <= p /\ p <= endp /\ endp <= aU8VecLenTyped buf
  . have hbad : ((((decide (p < 0)) || (decide (endp < 0))) || (decide (p > endp))) ||
                 (decide (endp > aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hbad, Bool.false_eq_true, reduceDIte, dite_true, dite_false]
    have hloop := utf8_loop_iff (endp - p).toNat buf p endp (endp - p) (by omega) (by omega)
                    hrg.1 hrg.2.1 hrg.2.2 (by omega)
    constructor
    . intro h; exact (.intro hrg.1 (.intro hrg.2.1 (.intro hrg.2.2 (hloop.1 h))))
    . intro h; exact hloop.2 h.2.2.2
  . have hbad : ((((decide (p < 0)) || (decide (endp < 0))) || (decide (p > endp))) ||
                 (decide (endp > aU8VecLenTyped buf))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hbad, reduceDIte, dite_true, dite_false, Bool.false_eq_true, false_iff]; omega

/-! ## Section 3: RFC 8949 Section 4.2.1 Bytewise Lexicographical Key Order -/

theorem cbor_bytes_lt_loop_iff (k : Nat) :
    forall (buf : List Int) (s1 e1 s2 e2 rem : Int) (hrem : 0 <= rem),
      rem = (k : Int) ->
      0 <= s1 -> s1 <= e1 -> e1 <= aU8VecLenTyped buf ->
      0 <= s2 -> s2 <= e2 -> e2 <= aU8VecLenTyped buf ->
      e1 - s1 = rem ->
      (cbor_checked_bytes_lt_loop_typed buf s1 e1 s2 e2 rem hrem = true <->
        LexBytesLt buf s1 e1 s2 e2) := by
  induction k with
  | zero =>
    intro buf s1 e1 s2 e2 rem hrem hk hs1 h1 he1 hs2 h2 he2 hdiff
    have heq : s1 = e1 := by omega
    subst heq; rw [cbor_checked_bytes_lt_loop_typed]
    simp only [Int.le_refl, reduceDIte, dite_true, dite_false, decide_eq_true_eq]
    constructor
    . intro h; exact LexBytesLt.prefix_lt s1 s2 e2 h
    . intro h; cases h with
      | prefix_lt _ _ _ hlt => exact hlt
      | head_lt _ _ _ _ h1' _ _ => omega
      | head_eq _ _ _ _ h1' _ _ _ => omega
  | succ k ih =>
    intro buf s1 e1 s2 e2 rem hrem hk hs1 h1 he1 hs2 h2 he2 hdiff
    rw [cbor_checked_bytes_lt_loop_typed]
    have hlt1 : s1 < e1 := by omega
    simp only [show Not (s1 >= e1) by omega, reduceDIte, dite_true, dite_false]
    by_cases hge2 : s2 >= e2
    . simp only [hge2, reduceDIte, dite_true, dite_false, Bool.false_eq_true, false_iff]
      intro h; cases h with
      | prefix_lt => omega
      | head_lt _ _ _ _ _ h2' _ => omega
      | head_eq _ _ _ _ _ h2' _ _ => omega
    . simp only [hge2, show Not (rem <= 0) by omega, reduceDIte, dite_true, dite_false,
                 cbor_get_u8_eq buf s1 hs1 (by omega), cbor_get_u8_eq buf s2 hs2 (by omega)]
      by_cases hb1 : aU8VecRefTyped buf s1 < aU8VecRefTyped buf s2
      . simp only [hb1, reduceDIte, dite_true, dite_false, true_iff]
        exact LexBytesLt.head_lt s1 e1 s2 e2 hlt1 (by omega) hb1
      . by_cases hb2 : aU8VecRefTyped buf s1 > aU8VecRefTyped buf s2
        . simp only [hb1, hb2, reduceDIte, dite_true, dite_false, Bool.false_eq_true, false_iff]
          intro h; cases h with
          | prefix_lt => omega
          | head_lt _ _ _ _ _ _ hlt => omega
          | head_eq _ _ _ _ _ _ heq _ => omega
        . have hbeq : aU8VecRefTyped buf s1 = aU8VecRefTyped buf s2 := by omega
          simp only [hb1, hb2, reduceDIte, dite_true, dite_false]
          have htail := ih buf (s1 + 1) e1 (s2 + 1) e2 (rem - 1) (by omega) (by omega)
                          (by omega) (by omega) he1 (by omega) (by omega) he2 (by omega)
          constructor
          . intro h; exact LexBytesLt.head_eq s1 e1 s2 e2 hlt1 (by omega) hbeq (htail.1 h)
          . intro h; cases h with
            | prefix_lt => omega
            | head_lt _ _ _ _ _ _ hlt => omega
            | head_eq _ _ _ _ _ _ _ ht => exact htail.2 ht

theorem cbor_bytes_lt_iff (buf : List Int) (s1 e1 s2 e2 : Int) :
    cbor_checked_cbor_bytes_lt_p_typed buf s1 e1 s2 e2 = true <->
      (0 <= s1 /\ s1 <= e1 /\ e1 <= aU8VecLenTyped buf /\
       0 <= s2 /\ s2 <= e2 /\ e2 <= aU8VecLenTyped buf /\
       LexBytesLt buf s1 e1 s2 e2) := by
  unfold cbor_checked_cbor_bytes_lt_p_typed
  by_cases hrg : 0 <= s1 /\ s1 <= e1 /\ e1 <= aU8VecLenTyped buf /\
                 0 <= s2 /\ s2 <= e2 /\ e2 <= aU8VecLenTyped buf
  . have hbad : ((((((decide (s1 < 0)) || (decide (e1 < s1))) || (decide (e1 > aU8VecLenTyped buf))) ||
                   (decide (s2 < 0))) || (decide (e2 < s2))) || (decide (e2 > aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hbad, Bool.false_eq_true, reduceDIte, dite_true, dite_false]
    have hl := cbor_bytes_lt_loop_iff (e1 - s1).toNat buf s1 e1 s2 e2 (e1 - s1) (by omega) (by omega)
                 hrg.1 hrg.2.1 hrg.2.2.1 hrg.2.2.2.1 hrg.2.2.2.2.1 hrg.2.2.2.2.2 rfl
    constructor
    . intro h; exact (.intro hrg.1 (.intro hrg.2.1 (.intro hrg.2.2.1 (.intro hrg.2.2.2.1 (.intro hrg.2.2.2.2.1
        (.intro hrg.2.2.2.2.2 (hl.1 h)))))))
    . intro h; exact hl.2 h.2.2.2.2.2.2
  . have hbad : ((((((decide (s1 < 0)) || (decide (e1 < s1))) || (decide (e1 > aU8VecLenTyped buf))) ||
                   (decide (s2 < 0))) || (decide (e2 < s2))) || (decide (e2 > aU8VecLenTyped buf))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hbad, reduceDIte, dite_true, dite_false, Bool.false_eq_true, false_iff]; omega

private theorem lex_bytes_lt_irrefl_aux {buf : List Int} {s1 e1 s2 e2 : Int}
    (h : LexBytesLt buf s1 e1 s2 e2) : s1 = s2 -> e1 = e2 -> False := by
  induction h with
  | prefix_lt _ _ _ hlt => intro hs he; omega
  | head_lt _ _ _ _ _ _ hlt => intro hs _; subst hs; omega
  | head_eq _ _ _ _ _ _ _ _ ih => intro hs he; exact ih (by omega) he

theorem cbor_bytes_lt_rejects_duplicate (buf : List Int) (s e : Int) :
    cbor_checked_cbor_bytes_lt_p_typed buf s e s e = false := by
  cases hv : cbor_checked_cbor_bytes_lt_p_typed buf s e s e
  . rfl
  . -- Run the shipped comparison here, not only through the iff, so a changed body is rejected by this theorem.
    exfalso
    unfold cbor_checked_cbor_bytes_lt_p_typed at hv; dsimp only at hv
    split at hv
    . cases hv
    . have hirr : forall (k : Nat) (i rem : Int) (h : rem >= 0), (e - i).toNat = k ->
          cbor_checked_bytes_lt_loop_typed buf i e i e rem h = false := by
        intro k
        induction k with
        | zero =>
          intro i rem h hk; rw [cbor_checked_bytes_lt_loop_typed]
          simp only [show i >= e by omega, reduceDIte, decide_eq_false_iff_not]; omega
        | succ k ih =>
          intro i rem h hk; rw [cbor_checked_bytes_lt_loop_typed]
          simp only [show Not (i >= e) by omega, reduceDIte]
          split
          . rfl
          . simp only [Int.lt_irrefl, gt_iff_lt, reduceDIte]
            exact ih (i + 1) (rem - 1) (by omega) (by omega)
      rw [hirr _ s _ _ rfl] at hv; cases hv

/-! ## Section 4: Head Size, Canonical Encode/Decode Round-Trip & Soundness -/

theorem cbor_head_size_exact (hi lo : Int) :
    (0 <= hi /\ hi <= 4294967295 /\ 0 <= lo /\ lo <= 4294967295 ->
      (hi = 0 /\ lo < 24 -> cbor_checked_cbor_head_size_typed hi lo = 1) /\
      (hi = 0 /\ 24 <= lo /\ lo < 256 -> cbor_checked_cbor_head_size_typed hi lo = 2) /\
      (hi = 0 /\ 256 <= lo /\ lo < 65536 -> cbor_checked_cbor_head_size_typed hi lo = 3) /\
      (hi = 0 /\ 65536 <= lo -> cbor_checked_cbor_head_size_typed hi lo = 5) /\
      (1 <= hi -> cbor_checked_cbor_head_size_typed hi lo = 9)) /\
    ((hi < 0 \/ hi > 4294967295 \/ lo < 0 \/ lo > 4294967295) ->
      cbor_checked_cbor_head_size_typed hi lo = 0) := by
  unfold cbor_checked_cbor_head_size_typed
  repeat (first | split | simp_all [Bool.or_eq_true, Bool.or_eq_false_iff]; omega)

private theorem write_be16_read_be16 (out : List Int) (wp v : Int)
    (hwp : 0 <= wp) (hfit : wp + 2 <= aU8VecLenTyped out) (hv0 : 0 <= v) (hv1 : v <= 65535) :
    aU8VecLenTyped (cbor_checked_write_be16_typed out wp v) = aU8VecLenTyped out /\
    cbor_checked_read_be16_typed (cbor_checked_write_be16_typed out wp v) wp = v /\
    (forall j, 0 <= j -> (j < wp \/ wp + 2 <= j) ->
      aU8VecRefTyped (cbor_checked_write_be16_typed out wp v) j = aU8VecRefTyped out j) := by
  unfold cbor_checked_write_be16_typed cbor_checked_read_be16_typed
  simp (disch := (try simp only [alien_u8Len_set]); omega) only
    [alien_fdiv_pos_eq _ 256 (by decide), alien_fmod_pos_eq _ 256 (by decide),
      cbor_put_u8_eq, cbor_get_u8_eq, alien_u8Len_set, alien_u8Ref_set_same, alien_u8Ref_set_ne, true_and]
  constructor
  . omega
  . intro j hj hne
    simp (disch := (try simp only [alien_u8Len_set]); omega) only [alien_u8Ref_set_ne]

private theorem write_be32_read_be32 (out : List Int) (wp v : Int)
    (hwp : 0 <= wp) (hfit : wp + 4 <= aU8VecLenTyped out) (hv0 : 0 <= v) (hv1 : v <= 4294967295) :
    aU8VecLenTyped (cbor_checked_write_be32_typed out wp v) = aU8VecLenTyped out /\
    cbor_checked_read_be32_typed (cbor_checked_write_be32_typed out wp v) wp = v /\
    (forall j, 0 <= j -> (j < wp \/ wp + 4 <= j) ->
      aU8VecRefTyped (cbor_checked_write_be32_typed out wp v) j = aU8VecRefTyped out j) := by
  unfold cbor_checked_write_be32_typed cbor_checked_read_be32_typed
  simp (disch := (try simp only [alien_u8Len_set]); omega) only
    [alien_fdiv_pos_eq _ 16777216 (by decide), alien_fdiv_pos_eq _ 65536 (by decide), alien_fdiv_pos_eq _ 256
      (by decide), alien_fmod_pos_eq _ 256 (by decide),
      cbor_put_u8_eq, cbor_get_u8_eq, alien_u8Len_set, alien_u8Ref_set_same, alien_u8Ref_set_ne, true_and]
  constructor
  . omega
  . intro j hj hne
    simp (disch := (try simp only [alien_u8Len_set]); omega) only [alien_u8Ref_set_ne]

theorem cbor_encode_decode_head_roundtrip (out : List Int) (wp endp mt hi lo : Int) (det : Bool)
    (hmt0 : 0 <= mt) (hmt1 : mt <= 6)
    (hhi0 : 0 <= hi) (hhi1 : hi <= 4294967295)
    (hlo0 : 0 <= lo) (hlo1 : lo <= 4294967295)
    (hwp : 0 <= wp)
    (hfit : wp + cbor_checked_cbor_head_size_typed hi lo <= endp)
    (hend : endp <= aU8VecLenTyped out) :
    let buf := cbor_checked_cbor_encode_head_typed out wp mt hi lo
    let sz := cbor_checked_cbor_head_size_typed hi lo
    aU8VecLenTyped buf = aU8VecLenTyped out /\
    (Exists fun ai => Rfc8949CanonAi ai hi lo /\
      cbor_checked_cbor_decode_head_typed buf wp endp det =
        CborCheckedCborheadres.cbor_checked_cborheadres mt ai hi lo (wp + sz)) /\
    (forall j, 0 <= j -> (j < wp \/ wp + sz <= j) -> aU8VecRefTyped buf j = aU8VecRefTyped out j) := by
  have hsz := (cbor_head_size_exact hi lo).1 (.intro hhi0 (.intro hhi1 (.intro hlo0 hlo1)))
  by_cases hc1 : hi = 0 /\ lo < 24
  . have hs : cbor_checked_cbor_head_size_typed hi lo = 1 := hsz.1 hc1
    rw [hs] at hfit
    have hhi : hi = 0 := hc1.1; subst hhi
    dsimp only; rw [hs]
    have henc : cbor_checked_cbor_encode_head_typed out wp mt 0 lo = aU8VecSetTyped out wp (mt * 32 + lo) := by
      unfold cbor_checked_cbor_encode_head_typed; dsimp only
      rw [hs, show (((((decide (mt < 0)) || (decide (mt > 6))) || (decide ((1 : Int) = 0))) ||
                     (decide (wp < 0))) || (decide ((1 : Int) > aU8VecLenTyped out - wp))) = false by
                simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega]
      simp only [Bool.false_eq_true, reduceDIte, dite_true, dite_false]
      exact cbor_put_u8_eq out wp (mt * 32 + lo) hwp (by omega) (by omega) (by omega)
    rw [henc, alien_u8Len_set]
    refine (.intro rfl (.intro (.intro lo (.intro (.intro (by omega) (.intro (by omega) (.intro hlo0
      (.intro hlo1 (Or.inl (.intro (by omega) (.intro (by omega) (.intro rfl rfl)))))))) ?_)) (fun j hj ho =>
      alien_u8Ref_set_ne out wp j _ hwp hj (by omega))))
    unfold cbor_checked_cbor_decode_head_typed
    have hoob : (((((decide (wp < 0)) || (decide (endp < 0))) || (decide (endp > aU8VecLenTyped (aU8VecSetTyped out wp
      (mt * 32 + lo))))) ||
                  (decide (wp >= endp))) || (decide (wp >= aU8VecLenTyped (aU8VecSetTyped out wp (mt * 32 + lo))))) =
                    false := by
      rw [alien_u8Len_set]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    rw [hoob]; simp only [Bool.false_eq_true, reduceDIte, dite_true, dite_false]
    rw [alien_u8Ref_set_same out wp _ hwp (by omega) (by omega) (by omega)]
    simp only [alien_fdiv_pos_eq _ 32 (by omega), alien_fmod_pos_eq _ 32 (by omega),
               show (mt * 32 + lo) / 32 = mt by omega, show (mt * 32 + lo) % 32 = lo by omega,
               show lo <= 23 by omega, reduceDIte, dite_true, dite_false]
  . by_cases hc2 : hi = 0 /\ 24 <= lo /\ lo < 256
    . have hs : cbor_checked_cbor_head_size_typed hi lo = 2 := hsz.2.1 hc2
      have hhi : hi = 0 := hc2.1; subst hhi
      dsimp only; rw [hs]
      have henc : cbor_checked_cbor_encode_head_typed out wp mt 0 lo =
          aU8VecSetTyped (aU8VecSetTyped out wp (mt * 32 + 24)) (wp + 1) lo := by
        unfold cbor_checked_cbor_encode_head_typed; dsimp only
        rw [hs, show (((((decide (mt < 0)) || (decide (mt > 6))) || (decide ((2 : Int) = 0))) ||
                       (decide (wp < 0))) || (decide ((2 : Int) > aU8VecLenTyped out - wp))) = false by
                  simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega]
        simp only [Bool.false_eq_true, show Not ((2 : Int) = 1) by omega, reduceDIte, dite_true, dite_false]
        rw [cbor_put_u8_eq out wp (mt * 32 + 24) hwp (by omega) (by omega) (by omega),
            cbor_put_u8_eq _ (wp + 1) lo (by omega) (by rw [alien_u8Len_set]; omega) (by omega) (by omega)]
      rw [henc, alien_u8Len_set, alien_u8Len_set]
      refine (.intro rfl (.intro (.intro 24 (.intro (.intro (by omega) (.intro (by omega) (.intro hlo0
        (.intro hlo1 (Or.inr (Or.inl (.intro rfl (.intro rfl (.intro (by omega) (by omega)))))))))) ?_)) ?_))
      . unfold cbor_checked_cbor_decode_head_typed
        have hoob : (((((decide (wp < 0)) || (decide (endp < 0))) ||
                       (decide (endp > aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped out wp (mt * 32 + 24)) (wp + 1)
                         lo)))) ||
                      (decide (wp >= endp))) ||
                     (decide (wp >= aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped out wp (mt * 32 + 24)) (wp + 1)
                       lo)))) = false := by
          rw [alien_u8Len_set, alien_u8Len_set]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        rw [hoob]; simp only [Bool.false_eq_true, reduceDIte, dite_true, dite_false]
        rw [alien_u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp (by omega),
            alien_u8Ref_set_same out wp _ hwp (by omega) (by omega) (by omega),
            cbor_get_u8_eq _ (wp + 1) (by omega) (by rw [alien_u8Len_set, alien_u8Len_set]; omega),
            alien_u8Ref_set_same _ (wp + 1) lo (by omega) (by rw [alien_u8Len_set]; omega) (by omega) (by omega)]
        simp only [alien_fdiv_pos_eq _ 32 (by omega), alien_fmod_pos_eq _ 32 (by omega),
                   show (mt * 32 + 24) / 32 = mt by omega, show (mt * 32 + 24) % 32 = 24 by omega,
                   show Not ((24 : Int) <= 23) by omega, show Not (endp - wp < 2) by omega,
                   show Not (mt = 7) by omega, show Not (lo < 24) by omega, Bool.false_eq_true, reduceDIte, dite_true,
                     dite_false]
        cases det <;> simp
      . intro j hj ho
        rw [alien_u8Ref_set_ne _ (wp + 1) j _ (by omega) hj (by omega), alien_u8Ref_set_ne _ wp j _ hwp hj (by omega)]
    . by_cases hc3 : hi = 0 /\ 256 <= lo /\ lo < 65536
      . have hs : cbor_checked_cbor_head_size_typed hi lo = 3 := hsz.2.2.1 hc3
        have hhi : hi = 0 := hc3.1; subst hhi
        dsimp only; rw [hs]
        let o0 := aU8VecSetTyped out wp (mt * 32 + 25)
        have henc : cbor_checked_cbor_encode_head_typed out wp mt 0 lo =
            cbor_checked_write_be16_typed o0 (wp + 1) lo := by
          unfold cbor_checked_cbor_encode_head_typed; dsimp only
          rw [hs, show (((((decide (mt < 0)) || (decide (mt > 6))) || (decide ((3 : Int) = 0))) ||
                         (decide (wp < 0))) || (decide ((3 : Int) > aU8VecLenTyped out - wp))) = false by
                    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega]
          simp only [Bool.false_eq_true, show Not ((3 : Int) = 1) by omega, show Not ((3 : Int) = 2) by omega,
            reduceDIte, dite_true, dite_false]
          rw [cbor_put_u8_eq out wp (mt * 32 + 25) hwp (by omega) (by omega) (by omega)]
        have hbe := write_be16_read_be16 o0 (wp + 1) lo (by omega) (by dsimp only [o0]; rw [alien_u8Len_set]; omega)
          (by omega) (by omega)
        have hlen : aU8VecLenTyped (cbor_checked_write_be16_typed o0 (wp + 1) lo) = aU8VecLenTyped out := by
          rw [hbe.1]; dsimp only [o0]; rw [alien_u8Len_set]
        rw [henc]
        refine (.intro hlen (.intro (.intro 25 (.intro (.intro (by omega) (.intro (by omega) (.intro hlo0
          (.intro hlo1 (Or.inr (Or.inr (Or.inl (.intro rfl (.intro rfl (.intro (by omega) (by omega))))))))))) ?_)) ?_))
        . unfold cbor_checked_cbor_decode_head_typed
          have hoob : (((((decide (wp < 0)) || (decide (endp < 0))) ||
                         (decide (endp > aU8VecLenTyped (cbor_checked_write_be16_typed o0 (wp + 1) lo)))) ||
                        (decide (wp >= endp))) ||
                       (decide (wp >= aU8VecLenTyped (cbor_checked_write_be16_typed o0 (wp + 1) lo)))) = false := by
            rw [hlen]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
          rw [hoob]; simp only [Bool.false_eq_true, reduceDIte, dite_true, dite_false]
          rw [hbe.2.2 wp hwp (Or.inl (by omega)), alien_u8Ref_set_same out wp _ hwp (by omega) (by omega) (by omega),
            hbe.2.1]
          simp only [alien_fdiv_pos_eq _ 32 (by omega), alien_fmod_pos_eq _ 32 (by omega),
                     show (mt * 32 + 25) / 32 = mt by omega, show (mt * 32 + 25) % 32 = 25 by omega,
                     show Not ((25 : Int) <= 23) by omega, show Not ((25 : Int) = 24) by omega,
                     show Not (endp - wp < 3) by omega, show Not (mt = 7) by omega,
                     show Not (lo < 256) by omega, Bool.false_eq_true, reduceDIte, dite_true, dite_false]
          cases det <;> simp
        . intro j hj ho
          rw [hbe.2.2 j hj (by omega)]; dsimp only [o0]; exact alien_u8Ref_set_ne out wp j _ hwp hj (by omega)
      . by_cases hc4 : hi = 0 /\ 65536 <= lo
        . have hs : cbor_checked_cbor_head_size_typed hi lo = 5 := hsz.2.2.2.1 hc4
          have hhi : hi = 0 := hc4.1; subst hhi
          dsimp only; rw [hs]
          let o0 := aU8VecSetTyped out wp (mt * 32 + 26)
          have henc : cbor_checked_cbor_encode_head_typed out wp mt 0 lo =
              cbor_checked_write_be32_typed o0 (wp + 1) lo := by
            unfold cbor_checked_cbor_encode_head_typed; dsimp only
            rw [hs, show (((((decide (mt < 0)) || (decide (mt > 6))) || (decide ((5 : Int) = 0))) ||
                           (decide (wp < 0))) || (decide ((5 : Int) > aU8VecLenTyped out - wp))) = false by
                      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega]
            simp only [Bool.false_eq_true, show Not ((5 : Int) = 1) by omega, show Not ((5 : Int) = 2) by omega,
                       show Not ((5 : Int) = 3) by omega, reduceDIte, dite_true, dite_false]
            rw [cbor_put_u8_eq out wp (mt * 32 + 26) hwp (by omega) (by omega) (by omega)]
          have hbe := write_be32_read_be32 o0 (wp + 1) lo (by omega) (by dsimp only [o0]; rw [alien_u8Len_set]; omega)
            (by omega) hlo1
          have hlen : aU8VecLenTyped (cbor_checked_write_be32_typed o0 (wp + 1) lo) = aU8VecLenTyped out := by
            rw [hbe.1]; dsimp only [o0]; rw [alien_u8Len_set]
          rw [henc]
          refine (.intro hlen (.intro (.intro 26 (.intro (.intro (by omega) (.intro (by omega) (.intro hlo0
            (.intro hlo1 (Or.inr (Or.inr (Or.inr (Or.inl (.intro rfl (.intro rfl (by omega))))))))))) ?_)) ?_))
          . unfold cbor_checked_cbor_decode_head_typed
            have hoob : (((((decide (wp < 0)) || (decide (endp < 0))) ||
                           (decide (endp > aU8VecLenTyped (cbor_checked_write_be32_typed o0 (wp + 1) lo)))) ||
                          (decide (wp >= endp))) ||
                         (decide (wp >= aU8VecLenTyped (cbor_checked_write_be32_typed o0 (wp + 1) lo)))) = false := by
              rw [hlen]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
            rw [hoob]; simp only [Bool.false_eq_true, reduceDIte, dite_true, dite_false]
            rw [hbe.2.2 wp hwp (Or.inl (by omega)), alien_u8Ref_set_same out wp _ hwp (by omega) (by omega) (by omega),
              hbe.2.1]
            simp only [alien_fdiv_pos_eq _ 32 (by omega), alien_fmod_pos_eq _ 32 (by omega),
                       show (mt * 32 + 26) / 32 = mt by omega, show (mt * 32 + 26) % 32 = 26 by omega,
                       show Not ((26 : Int) <= 23) by omega, show Not ((26 : Int) = 24) by omega,
                       show Not ((26 : Int) = 25) by omega, show Not (endp - wp < 5) by omega,
                       show Not (mt = 7) by omega, show Not (lo < 65536) by omega, Bool.false_eq_true, reduceDIte,
                         dite_true, dite_false]
            cases det <;> simp
          . intro j hj ho
            rw [hbe.2.2 j hj (by omega)]; dsimp only [o0]; exact alien_u8Ref_set_ne out wp j _ hwp hj (by omega)
        . have hhi_pos : 1 <= hi := by omega
          have hs : cbor_checked_cbor_head_size_typed hi lo = 9 := hsz.2.2.2.2 hhi_pos
          dsimp only; rw [hs]
          let o0 := aU8VecSetTyped out wp (mt * 32 + 27)
          let o1 := cbor_checked_write_be32_typed o0 (wp + 1) hi
          have henc : cbor_checked_cbor_encode_head_typed out wp mt hi lo =
              cbor_checked_write_be32_typed o1 (wp + 5) lo := by
            unfold cbor_checked_cbor_encode_head_typed; dsimp only
            rw [hs, show (((((decide (mt < 0)) || (decide (mt > 6))) || (decide ((9 : Int) = 0))) ||
                           (decide (wp < 0))) || (decide ((9 : Int) > aU8VecLenTyped out - wp))) = false by
                      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega]
            simp only [Bool.false_eq_true, show Not ((9 : Int) = 1) by omega, show Not ((9 : Int) = 2) by omega,
                       show Not ((9 : Int) = 3) by omega, show Not ((9 : Int) = 5) by omega, reduceDIte, dite_true,
                         dite_false]
            rw [cbor_put_u8_eq out wp (mt * 32 + 27) hwp (by omega) (by omega) (by omega)]
          have hbe1 := write_be32_read_be32 o0 (wp + 1) hi (by omega)
            (by dsimp only [o0]; rw [alien_u8Len_set]; omega) hhi0 hhi1
          have hlen1 : aU8VecLenTyped o1 = aU8VecLenTyped out := by
            dsimp only [o1]; rw [hbe1.1]; dsimp only [o0]; rw [alien_u8Len_set]
          have hbe2 := write_be32_read_be32 o1 (wp + 5) lo (by omega) (by rw [hlen1]; omega) hlo0 hlo1
          have hlen2 : aU8VecLenTyped (cbor_checked_write_be32_typed o1 (wp + 5) lo) = aU8VecLenTyped out := by
            rw [hbe2.1, hlen1]
          rw [henc]
          refine (.intro hlen2 (.intro (.intro 27 (.intro (.intro hhi0 (.intro hhi1 (.intro hlo0
            (.intro hlo1 (Or.inr (Or.inr (Or.inr (Or.inr (.intro rfl hhi_pos))))))))) ?_)) ?_))
          . unfold cbor_checked_cbor_decode_head_typed
            have hoob : (((((decide (wp < 0)) || (decide (endp < 0))) ||
                           (decide (endp > aU8VecLenTyped (cbor_checked_write_be32_typed o1 (wp + 5) lo)))) ||
                          (decide (wp >= endp))) ||
                         (decide (wp >= aU8VecLenTyped (cbor_checked_write_be32_typed o1 (wp + 5) lo)))) = false := by
              rw [hlen2]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
            rw [hoob]; simp only [Bool.false_eq_true, reduceDIte, dite_true, dite_false]
            have hread_ib : aU8VecRefTyped (cbor_checked_write_be32_typed o1 (wp + 5) lo) wp = mt * 32 + 27 := by
              rw [hbe2.2.2 wp hwp (Or.inl (by omega))]; dsimp only [o1]
              rw [hbe1.2.2 wp hwp (Or.inl (by omega))]; dsimp only [o0]
              exact alien_u8Ref_set_same out wp _ hwp (by omega) (by omega) (by omega)
            have hread_hi : cbor_checked_read_be32_typed (cbor_checked_write_be32_typed o1 (wp + 5) lo) (wp + 1) = hi :=
              by
              have hsame : cbor_checked_read_be32_typed (cbor_checked_write_be32_typed o1 (wp + 5) lo) (wp + 1) =
                           cbor_checked_read_be32_typed o1 (wp + 1) := by
                unfold cbor_checked_read_be32_typed
                rw [cbor_get_u8_eq _ (wp + 1) (by omega) (by rw [hlen2]; omega),
                    cbor_get_u8_eq _ (wp + 1 + 1) (by omega) (by rw [hlen2]; omega),
                    cbor_get_u8_eq _ (wp + 1 + 2) (by omega) (by rw [hlen2]; omega),
                    cbor_get_u8_eq _ (wp + 1 + 3) (by omega) (by rw [hlen2]; omega),
                    cbor_get_u8_eq o1 (wp + 1) (by omega) (by rw [hlen1]; omega),
                    cbor_get_u8_eq o1 (wp + 1 + 1) (by omega) (by rw [hlen1]; omega),
                    cbor_get_u8_eq o1 (wp + 1 + 2) (by omega) (by rw [hlen1]; omega),
                    cbor_get_u8_eq o1 (wp + 1 + 3) (by omega) (by rw [hlen1]; omega),
                    hbe2.2.2 (wp + 1) (by omega) (Or.inl (by omega)),
                    hbe2.2.2 (wp + 1 + 1) (by omega) (Or.inl (by omega)),
                    hbe2.2.2 (wp + 1 + 2) (by omega) (Or.inl (by omega)),
                    hbe2.2.2 (wp + 1 + 3) (by omega) (Or.inl (by omega))]
              rw [hsame]; exact hbe1.2.1
            rw [hread_ib, hread_hi, hbe2.2.1]
            simp only [alien_fdiv_pos_eq _ 32 (by omega), alien_fmod_pos_eq _ 32 (by omega),
                       show (mt * 32 + 27) / 32 = mt by omega, show (mt * 32 + 27) % 32 = 27 by omega,
                       show Not ((27 : Int) <= 23) by omega, show Not ((27 : Int) = 24) by omega,
                       show Not ((27 : Int) = 25) by omega, show Not ((27 : Int) = 26) by omega,
                       show Not (endp - wp < 9) by omega, show Not (mt = 7) by omega,
                       show Not (hi = 0) by omega, Bool.false_eq_true, reduceDIte, dite_true, dite_false]
            cases det <;> simp
          . intro j hj ho
            rw [hbe2.2.2 j hj (by omega)]; dsimp only [o1]
            rw [hbe1.2.2 j hj (by omega)]; dsimp only [o0]
            exact alien_u8Ref_set_ne out wp j _ hwp hj (by omega)

private theorem put_head5_slots (stk : List Int) (mt ai hi lo npos : Int)
    (hlen : 5 <= aI64VecLenTyped stk) :
    let s := cbor_checked_put_head5_typed stk mt ai hi lo npos
    aI64VecLenTyped s = aI64VecLenTyped stk /\
    aI64VecRefTyped s 0 = mt /\ aI64VecRefTyped s 1 = ai /\
    aI64VecRefTyped s 2 = hi /\ aI64VecRefTyped s 3 = lo /\ aI64VecRefTyped s 4 = npos /\
    (forall j, 5 <= j -> aI64VecRefTyped s j = aI64VecRefTyped stk j) := by
  simp (disch := (try simp only [cbor_put_i64_len]); omega) only [cbor_checked_put_head5_typed,
    cbor_put_i64_len, put_i64_ref_same, put_i64_ref_ne, true_and, and_self]
  intro j hj
  simp (disch := (try simp only [cbor_put_i64_len]); alien_omega) only [put_i64_ref_ne]

theorem cbor_decode_head_into_equiv (buf : List Int) (pos endp : Int) (det : Bool) (stk : List Int)
    (hlen : 5 <= aI64VecLenTyped stk) :
    let h := cbor_checked_cbor_decode_head_typed buf pos endp det
    let s := cbor_checked_cbor_decode_head_into_typed buf pos endp det stk
    aI64VecLenTyped s = aI64VecLenTyped stk /\
    CborCheckedCborheadres.cbor_checked_cborheadres
      (aI64VecRefTyped s 0) (aI64VecRefTyped s 1) (aI64VecRefTyped s 2)
      (aI64VecRefTyped s 3) (aI64VecRefTyped s 4) = h /\
    (forall j, 5 <= j -> aI64VecRefTyped s j = aI64VecRefTyped stk j) := by
  have hput : forall a b c d e,
      aI64VecLenTyped (cbor_checked_put_head5_typed stk a b c d e) = aI64VecLenTyped stk /\
      CborCheckedCborheadres.cbor_checked_cborheadres
        (aI64VecRefTyped (cbor_checked_put_head5_typed stk a b c d e) 0)
        (aI64VecRefTyped (cbor_checked_put_head5_typed stk a b c d e) 1)
        (aI64VecRefTyped (cbor_checked_put_head5_typed stk a b c d e) 2)
        (aI64VecRefTyped (cbor_checked_put_head5_typed stk a b c d e) 3)
        (aI64VecRefTyped (cbor_checked_put_head5_typed stk a b c d e) 4) =
        CborCheckedCborheadres.cbor_checked_cborheadres a b c d e /\
      (forall j, 5 <= j -> aI64VecRefTyped (cbor_checked_put_head5_typed stk a b c d e) j = aI64VecRefTyped stk j) := by
    intro a b c d e
    have hp := put_head5_slots stk a b c d e hlen
    exact (.intro hp.1 (.intro (by rw [hp.2.1, hp.2.2.1, hp.2.2.2.1, hp.2.2.2.2.1, hp.2.2.2.2.2.1]) hp.2.2.2.2.2.2))
  let putHead : CborCheckedCborheadres -> List Int := fun
    | .cbor_checked_cborheadres a b c d e => cbor_checked_put_head5_typed stk a b c d e
  have heq : cbor_checked_cbor_decode_head_into_typed buf pos endp det stk =
      putHead (cbor_checked_cbor_decode_head_typed buf pos endp det) := by
    simp only [cbor_checked_cbor_decode_head_typed, cbor_checked_cbor_decode_head_into_typed, apply_dite putHead, putHead]
    repeat' (with_reducible apply dite_congr rfl <;> intro _)
    all_goals (try congr 1); rfl
  dsimp only
  rw [heq]
  cases cbor_checked_cbor_decode_head_typed buf pos endp det
  exact hput _ _ _ _ _

private theorem read_be16_bounds (buf : List Int) (p : Int) :
    0 <= cbor_checked_read_be16_typed buf p /\ cbor_checked_read_be16_typed buf p <= 65535 := by
  unfold cbor_checked_read_be16_typed cbor_checked_get_u8_typed
  have h0 := alien_u8Ref_bounds buf p; have h1 := alien_u8Ref_bounds buf (p + 1)
  split <;> split <;> omega

private theorem read_be32_bounds (buf : List Int) (p : Int) :
    0 <= cbor_checked_read_be32_typed buf p /\ cbor_checked_read_be32_typed buf p <= 4294967295 := by
  unfold cbor_checked_read_be32_typed cbor_checked_get_u8_typed
  have h0 := alien_u8Ref_bounds buf p; have h1 := alien_u8Ref_bounds buf (p + 1)
  have h2 := alien_u8Ref_bounds buf (p + 2); have h3 := alien_u8Ref_bounds buf (p + 3)
  split <;> split <;> split <;> split <;> omega

theorem cbor_decode_head_sound (buf : List Int) (pos endp : Int) (det : Bool) :
    match cbor_checked_cbor_decode_head_typed buf pos endp det with
    | CborCheckedCborheadres.cbor_checked_cborheadres mt ai hi lo npos =>
      (0 <= pos /\ pos < endp /\ endp <= aU8VecLenTyped buf ->
        let ib := aU8VecRefTyped buf pos
        let emt := ib / 32
        let eai := ib % 32
        (28 <= eai /\ eai <= 30 -> npos = -3) /\
        (eai = 31 /\ (det = true \/ emt = 0 \/ emt = 1 \/ emt = 6) -> npos = -4)) /\
      (npos >= 0 ->
        0 <= mt /\ mt <= 7 /\ 0 <= pos /\ pos < npos /\ npos <= endp /\
        (det = true -> Ne ai 31 /\ (Ne mt 7 -> Rfc8949CanonAi ai hi lo))) := by
  unfold cbor_checked_cbor_decode_head_typed
  by_cases hib : 0 <= pos /\ pos < endp /\ endp <= aU8VecLenTyped buf
  . have hoob : (((((decide (pos < 0)) || (decide (endp < 0))) || (decide (endp > aU8VecLenTyped buf))) ||
                  (decide (pos >= endp))) || (decide (pos >= aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hoob, Bool.false_eq_true, reduceDIte, dite_true, dite_false, alien_fdiv_pos_eq _ 32 (by omega),
      alien_fmod_pos_eq _ 32 (by omega)]
    have hb := alien_u8Ref_bounds buf pos
    have h16 := read_be16_bounds buf (pos + 1)
    have h32a := read_be32_bounds buf (pos + 1)
    have h32b := read_be32_bounds buf (pos + 5)
    have hget1 : 0 <= cbor_checked_get_u8_typed buf (pos + 1) /\ cbor_checked_get_u8_typed buf (pos + 1) <= 255 := by
      unfold cbor_checked_get_u8_typed; have := alien_u8Ref_bounds buf (pos + 1); split <;> omega
    let ai := aU8VecRefTyped buf pos % 32
    let mt := aU8VecRefTyped buf pos / 32
    by_cases h23 : ai <= 23
    . rw [dite_eq_left_of_eq_true (eq_true h23)]; dsimp only
      refine (.intro (fun _ => (.intro (fun _ => by omega) (fun _ => by omega))) (fun _ => (.intro (by omega) (.intro
        (by omega) (.intro hib.1 (.intro (by omega) (.intro (by omega) (fun _ => (.intro (by omega) (fun _ => (.intro
        (by omega) (.intro (by omega) (.intro (by omega) (.intro (by omega) (Or.inl (.intro (by omega) (.intro
        (by omega) (.intro rfl rfl))))))))))))))))))
    . rw [dite_eq_right_of_eq_false (eq_false h23)]
      by_cases h24 : ai = 24
      . rw [dite_eq_left_of_eq_true (eq_true h24)]
        by_cases hr : endp - pos < 2
        . rw [dite_eq_left_of_eq_true (eq_true hr)]; dsimp only; exact (.intro (fun _ =>
            (.intro (fun _ => by omega) (fun _ => by omega))) (fun h => by omega))
        . rw [dite_eq_right_of_eq_false (eq_false hr)]
          by_cases hm7 : (if _h : mt = 7 then if _h : det = true then !(cbor_checked_cbor_simple_valid_p_typed 24
            (cbor_checked_get_u8_typed buf (pos + 1))) else false else false) = true
          . rw [dite_eq_left_of_eq_true (eq_true hm7)]; dsimp only; exact (.intro (fun _ =>
              (.intro (fun _ => by omega) (fun _ => by omega))) (fun h => by omega))
          . rw [dite_eq_right_of_eq_false (eq_false hm7)]
            by_cases hc : (det && !(decide (mt = 7)) && decide (cbor_checked_get_u8_typed buf (pos + 1) < 24)) = true
            . rw [dite_eq_left_of_eq_true (eq_true hc)]; dsimp only; exact (.intro (fun _ =>
                (.intro (fun _ => by omega) (fun _ => by omega))) (fun h => by omega))
            . rw [dite_eq_right_of_eq_false (eq_false hc)]; dsimp only
              refine (.intro (fun _ => (.intro (fun _ => by omega) (fun _ => by omega))) (fun _ => (.intro (by omega)
                (.intro (by omega) (.intro hib.1 (.intro (by omega) (.intro (by omega) (fun hdet => (.intro
                (by omega) (fun hmt7 => ?_))))))))))
              have hge24 : 24 <= cbor_checked_get_u8_typed buf (pos + 1) := by
                by_cases hlt : cbor_checked_get_u8_typed buf (pos + 1) < 24
                . exfalso; apply hc; simp only [hdet, Bool.true_and, Bool.and_eq_true, alien_not_bang_eq_true,
                    decide_eq_false_iff_not, decide_eq_true_eq]
                  exact (.intro hmt7 hlt)
                . omega
              exact (.intro (by omega) (.intro (by omega) (.intro hget1.1 (.intro (by omega) (Or.inr (Or.inl (.intro h24
                (.intro rfl (.intro hge24 hget1.2)))))))))
      . rw [dite_eq_right_of_eq_false (eq_false h24)]
        by_cases h25 : ai = 25
        . rw [dite_eq_left_of_eq_true (eq_true h25)]
          by_cases hr : endp - pos < 3
          . rw [dite_eq_left_of_eq_true (eq_true hr)]; dsimp only; exact (.intro (fun _ =>
              (.intro (fun _ => by omega) (fun _ => by omega))) (fun h => by omega))
          . rw [dite_eq_right_of_eq_false (eq_false hr)]
            by_cases hm7 : (if _h : mt = 7 then if _h : det = true then !(cbor_checked_cbor_float_canon_p_typed 25 0
              (cbor_checked_read_be16_typed buf (pos + 1))) else false else false) = true
            . rw [dite_eq_left_of_eq_true (eq_true hm7)]; dsimp only; exact (.intro (fun _ =>
                (.intro (fun _ => by omega) (fun _ => by omega))) (fun h => by omega))
            . rw [dite_eq_right_of_eq_false (eq_false hm7)]
              by_cases hc : (det && !(decide (mt = 7)) && decide (cbor_checked_read_be16_typed buf (pos + 1) < 256)) =
                true
              . rw [dite_eq_left_of_eq_true (eq_true hc)]; dsimp only; exact (.intro (fun _ =>
                  (.intro (fun _ => by omega) (fun _ => by omega))) (fun h => by omega))
              . rw [dite_eq_right_of_eq_false (eq_false hc)]; dsimp only
                refine (.intro (fun _ => (.intro (fun _ => by omega) (fun _ => by omega))) (fun _ => (.intro (by omega)
                  (.intro (by omega) (.intro hib.1 (.intro (by omega) (.intro (by omega) (fun hdet => (.intro
                  (by omega) (fun hmt7 => ?_))))))))))
                have hge : 256 <= cbor_checked_read_be16_typed buf (pos + 1) := by
                  by_cases hlt : cbor_checked_read_be16_typed buf (pos + 1) < 256
                  . exfalso; apply hc; simp only [hdet, Bool.true_and, Bool.and_eq_true, alien_not_bang_eq_true,
                      decide_eq_false_iff_not, decide_eq_true_eq]
                    exact (.intro hmt7 hlt)
                  . omega
                exact (.intro (by omega) (.intro (by omega) (.intro h16.1 (.intro (by omega) (Or.inr (Or.inr (Or.inl
                  (.intro h25 (.intro rfl (.intro hge h16.2))))))))))
        . rw [dite_eq_right_of_eq_false (eq_false h25)]
          by_cases h26 : ai = 26
          . rw [dite_eq_left_of_eq_true (eq_true h26)]
            by_cases hr : endp - pos < 5
            . rw [dite_eq_left_of_eq_true (eq_true hr)]; dsimp only; exact (.intro (fun _ =>
                (.intro (fun _ => by omega) (fun _ => by omega))) (fun h => by omega))
            . rw [dite_eq_right_of_eq_false (eq_false hr)]
              by_cases hm7 : (if _h : mt = 7 then if _h : det = true then !(cbor_checked_cbor_float_canon_p_typed 26 0
                (cbor_checked_read_be32_typed buf (pos + 1))) else false else false) = true
              . rw [dite_eq_left_of_eq_true (eq_true hm7)]; dsimp only; exact (.intro (fun _ =>
                  (.intro (fun _ => by omega) (fun _ => by omega))) (fun h => by omega))
              . rw [dite_eq_right_of_eq_false (eq_false hm7)]
                by_cases hc : (det && !(decide (mt = 7)) && decide (cbor_checked_read_be32_typed buf (pos + 1) < 65536))
                  = true
                . rw [dite_eq_left_of_eq_true (eq_true hc)]; dsimp only; exact (.intro (fun _ =>
                    (.intro (fun _ => by omega) (fun _ => by omega))) (fun h => by omega))
                . rw [dite_eq_right_of_eq_false (eq_false hc)]; dsimp only
                  refine (.intro (fun _ => (.intro (fun _ => by omega) (fun _ => by omega))) (fun _ => (.intro
                    (by omega) (.intro (by omega) (.intro hib.1 (.intro (by omega) (.intro (by omega) (fun hdet =>
                    (.intro (by omega) (fun hmt7 => ?_))))))))))
                  have hge : 65536 <= cbor_checked_read_be32_typed buf (pos + 1) := by
                    by_cases hlt : cbor_checked_read_be32_typed buf (pos + 1) < 65536
                    . exfalso; apply hc; simp only [hdet, Bool.true_and, Bool.and_eq_true, alien_not_bang_eq_true,
                        decide_eq_false_iff_not, decide_eq_true_eq]
                      exact (.intro hmt7 hlt)
                    . omega
                  exact (.intro (by omega) (.intro (by omega) (.intro h32a.1 (.intro h32a.2 (Or.inr (Or.inr (Or.inr
                    (Or.inl (.intro h26 (.intro rfl hge))))))))))
          . rw [dite_eq_right_of_eq_false (eq_false h26)]
            by_cases h27 : ai = 27
            . rw [dite_eq_left_of_eq_true (eq_true h27)]
              by_cases hr : endp - pos < 9
              . rw [dite_eq_left_of_eq_true (eq_true hr)]; dsimp only; exact (.intro (fun _ =>
                  (.intro (fun _ => by omega) (fun _ => by omega))) (fun h => by omega))
              . rw [dite_eq_right_of_eq_false (eq_false hr)]
                by_cases hm7 : (if _h : mt = 7 then if _h : det = true then !(cbor_checked_cbor_float_canon_p_typed 27
                  (cbor_checked_read_be32_typed buf (pos + 1)) (cbor_checked_read_be32_typed buf (pos + 5))) else false
                  else false) = true
                . rw [dite_eq_left_of_eq_true (eq_true hm7)]; dsimp only; exact (.intro (fun _ =>
                    (.intro (fun _ => by omega) (fun _ => by omega))) (fun h => by omega))
                . rw [dite_eq_right_of_eq_false (eq_false hm7)]
                  by_cases hc : (det && !(decide (mt = 7)) && decide (cbor_checked_read_be32_typed buf (pos + 1) = 0)) =
                    true
                  . rw [dite_eq_left_of_eq_true (eq_true hc)]; dsimp only; exact (.intro (fun _ =>
                      (.intro (fun _ => by omega) (fun _ => by omega))) (fun h => by omega))
                  . rw [dite_eq_right_of_eq_false (eq_false hc)]; dsimp only
                    refine (.intro (fun _ => (.intro (fun _ => by omega) (fun _ => by omega))) (fun _ => (.intro
                      (by omega) (.intro (by omega) (.intro hib.1 (.intro (by omega) (.intro (by omega) (fun hdet =>
                      (.intro (by omega) (fun hmt7 => ?_))))))))))
                    have hhi1 : 1 <= cbor_checked_read_be32_typed buf (pos + 1) := by
                      by_cases hz : cbor_checked_read_be32_typed buf (pos + 1) = 0
                      . exfalso; apply hc; simp only [hdet, Bool.true_and, Bool.and_eq_true, alien_not_bang_eq_true,
                          decide_eq_false_iff_not, decide_eq_true_eq]
                        exact (.intro hmt7 hz)
                      . omega
                    exact (.intro h32a.1 (.intro h32a.2 (.intro h32b.1 (.intro h32b.2 (Or.inr (Or.inr (Or.inr (Or.inr
                      (.intro h27 hhi1)))))))))
            . rw [dite_eq_right_of_eq_false (eq_false h27)]
              by_cases h30 : ai <= 30
              . rw [dite_eq_left_of_eq_true (eq_true h30)]; dsimp only
                exact (.intro (fun _ => (.intro (fun _ => rfl) (fun _ => by omega))) (fun h => by omega))
              . rw [dite_eq_right_of_eq_false (eq_false h30)]
                by_cases h31 : (det || decide (mt = 0) || decide (mt = 1) || decide (mt = 6)) = true
                . rw [dite_eq_left_of_eq_true (eq_true h31)]; dsimp only
                  exact (.intro (fun _ => (.intro (fun _ => by omega) (fun _ => rfl))) (fun h => by omega))
                . rw [dite_eq_right_of_eq_false (eq_false h31)]; dsimp only
                  refine (.intro (fun _ => (.intro (fun _ => by omega) (fun (.intro _ hd) => ?_))) (fun _ => (.intro
                    (by omega) (.intro (by omega) (.intro hib.1 (.intro (by omega) (.intro
                    (by omega) (fun hdet => ?_))))))))
                  . exfalso; apply h31; simp only [Bool.or_eq_true, decide_eq_true_eq]
                    rcases hd with h | h | h | h
                    . exact Or.inl (Or.inl (Or.inl h))
                    . exact Or.inl (Or.inl (Or.inr h))
                    . exact Or.inl (Or.inr h)
                    . exact Or.inr h
                  . exfalso; apply h31; simp [hdet]
  . have hoob : (((((decide (pos < 0)) || (decide (endp < 0))) || (decide (endp > aU8VecLenTyped buf))) ||
                  (decide (pos >= endp))) || (decide (pos >= aU8VecLenTyped buf))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_left_of_eq_true (eq_true hoob)]; dsimp only
    exact (.intro (fun h => by exfalso; exact hib h) (fun h => by omega))

theorem cbor_encode_simple_sound (out : List Int) (wp sv : Int)
    (hwp : 0 <= wp) (hfit : wp + 2 <= aU8VecLenTyped out) :
    ((sv < 0 \/ sv > 255 \/ (24 <= sv /\ sv <= 31)) ->
      cbor_checked_cbor_encode_simple_typed out wp sv = out) /\
    (0 <= sv /\ sv <= 23 ->
      aU8VecRefTyped (cbor_checked_cbor_encode_simple_typed out wp sv) wp = 224 + sv) /\
    (32 <= sv /\ sv <= 255 ->
      aU8VecRefTyped (cbor_checked_cbor_encode_simple_typed out wp sv) wp = 248 /\
      aU8VecRefTyped (cbor_checked_cbor_encode_simple_typed out wp sv) (wp + 1) = sv) := by
  unfold cbor_checked_cbor_encode_simple_typed
  refine (.intro (fun hbad => ?_) (.intro (fun hlo => ?_) (fun hhi => ?_)))
  . have hc : (((((decide (wp < 0)) || (decide (wp >= aU8VecLenTyped out))) || (decide (sv < 0))) ||
                (decide (sv > 255))) || ((decide (sv >= 24)) && (decide (sv <= 31)))) = true := by
      simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [hc, reduceDIte, dite_true, dite_false]
  . have hc : (((((decide (wp < 0)) || (decide (wp >= aU8VecLenTyped out))) || (decide (sv < 0))) ||
                (decide (sv > 255))) || ((decide (sv >= 24)) && (decide (sv <= 31)))) = false := by
      simp only [Bool.or_eq_false_iff, Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, show sv <= 23 by omega, reduceDIte, dite_true, dite_false]
    rw [cbor_put_u8_eq out wp (224 + sv) hwp (by omega) (by omega) (by omega),
        alien_u8Ref_set_same out wp _ hwp (by omega) (by omega) (by omega)]
  . have hc : (((((decide (wp < 0)) || (decide (wp >= aU8VecLenTyped out))) || (decide (sv < 0))) ||
                (decide (sv > 255))) || ((decide (sv >= 24)) && (decide (sv <= 31)))) = false := by
      simp only [Bool.or_eq_false_iff, Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, show Not (sv <= 23) by omega,
               show Not (aU8VecLenTyped out - wp < 2) by omega, reduceDIte, dite_true, dite_false]
    rw [cbor_put_u8_eq out wp 248 hwp (by omega) (by omega) (by omega),
        cbor_put_u8_eq _ (wp + 1) sv (by omega) (by rw [alien_u8Len_set]; omega) (by omega) (by omega),
        alien_u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp (by omega),
        alien_u8Ref_set_same out wp 248 hwp (by omega) (by omega) (by omega),
        alien_u8Ref_set_same _ (wp + 1) sv (by omega) (by rw [alien_u8Len_set]; omega) (by omega) (by omega)]
    exact (.intro rfl rfl)

theorem cbor_encode_text_utf8_guarded (out src : List Int) (wp sp slen : Int)
    (hbad : Not (Rfc3629Valid src sp (sp + slen))) :
    cbor_checked_cbor_encode_text_typed out wp src sp slen = out := by
  unfold cbor_checked_cbor_encode_text_typed
  have huf : cbor_checked_cbor_utf8_valid_p_typed src sp (sp + slen) = false := by
    cases hv : cbor_checked_cbor_utf8_valid_p_typed src sp (sp + slen)
    . rfl
    . exfalso; exact hbad ((cbor_utf8_valid_iff src sp (sp + slen)).1 hv).2.2.2
  simp only [huf, Bool.not_false]
  repeat (first | rfl | split | simp)

/-! ## Section 5: Complete-Item, MT 7 & Top-Level Validator Soundness -/

private theorem put_res2_len (stk : List Int) (r0 r1 : Int) :
    aI64VecLenTyped (cbor_checked_put_res2_typed stk r0 r1) = aI64VecLenTyped stk := by
  simp only [cbor_checked_put_res2_typed, cbor_put_i64_len]

private theorem put_head5_len (stk : List Int) (a b c d e : Int) :
    aI64VecLenTyped (cbor_checked_put_head5_typed stk a b c d e) = aI64VecLenTyped stk := by
  simp only [cbor_checked_put_head5_typed, cbor_put_i64_len]

private theorem put_step4_len (stk : List Int) (a b c d : Int) :
    aI64VecLenTyped (cbor_checked_put_step4_typed stk a b c d) = aI64VecLenTyped stk := by
  simp only [cbor_checked_put_step4_typed, cbor_put_i64_len]

private theorem push_frame_len (stk : List Int) (sp kr bs mcnt : Int) :
    aI64VecLenTyped (cbor_checked_push_frame_typed stk sp kr bs mcnt) = aI64VecLenTyped stk := by
  simp only [cbor_checked_push_frame_typed, cbor_put_i64_len]

private theorem start_key_len (stk : List Int) (sp pos : Int) :
    aI64VecLenTyped (cbor_checked_start_key_if_needed_typed stk sp pos) = aI64VecLenTyped stk := by
  unfold cbor_checked_start_key_if_needed_typed; dsimp only
  repeat (first | rfl | split | rw [cbor_put_i64_len])

private theorem decode_head_into_len (buf : List Int) (pos endp : Int) (det : Bool) (stk : List Int) :
    aI64VecLenTyped (cbor_checked_cbor_decode_head_into_typed buf pos endp det stk) = aI64VecLenTyped stk := by
  unfold cbor_checked_cbor_decode_head_into_typed
  repeat' (first | (simp only [put_head5_len]; done) | (split <;> (try dsimp only)))

private theorem scan_indef_loop_len (k : Nat) :
    forall (buf : List Int) (pos endp mt items : Int) (stk : List Int) (rem : Int) (hrem : 0 <= rem),
      rem = (k : Int) ->
      aI64VecLenTyped (cbor_checked_cbor_scan_indef_loop_typed buf pos endp mt items stk rem hrem) =
        aI64VecLenTyped stk := by
  induction k with
  | zero =>
    intro buf pos endp mt items stk rem hrem hk
    rw [cbor_checked_cbor_scan_indef_loop_typed]
    simp only [show rem <= 0 by omega, reduceDIte, dite_true, dite_false]; exact put_res2_len stk _ _
  | succ k ih =>
    intro buf pos endp mt items stk rem hrem hk
    rw [cbor_checked_cbor_scan_indef_loop_typed]
    simp only [show Not (rem <= 0) by omega, reduceDIte, dite_true, dite_false]
    apply alien_dite_i64_len; . intro _; exact put_res2_len stk _ _
    intro _; apply alien_dite_i64_len; . intro _; exact put_res2_len stk _ _
    intro _; apply alien_dite_i64_len; . intro _; exact put_res2_len stk _ _
    intro _; apply alien_dite_i64_len; . intro _; rw [put_res2_len, decode_head_into_len]
    intro _; apply alien_dite_i64_len; . intro _; rw [put_res2_len, decode_head_into_len]
    intro _; apply alien_dite_i64_len; . intro _; rw [put_res2_len, decode_head_into_len]
    intro _; apply alien_dite_i64_len; . intro _; rw [put_res2_len, decode_head_into_len]
    intro _; apply alien_dite_i64_len; . intro _; rw [put_res2_len, decode_head_into_len]
    intro _; rw [ih _ _ _ _ _ _ (rem - 1) (by omega) (by omega), decode_head_into_len]

private theorem scan_indef_str_len (buf : List Int) (pos endp mt items : Int) (stk : List Int) :
    aI64VecLenTyped (cbor_checked_cbor_scan_indef_str_typed buf pos endp mt items stk) = aI64VecLenTyped stk := by
  unfold cbor_checked_cbor_scan_indef_str_typed
  apply alien_dite_i64_len; . intro _; exact put_res2_len stk _ _
  intro h
  have hle : 0 <= endp - pos := by simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
  exact scan_indef_loop_len (endp - pos).toNat buf pos endp mt items stk (endp - pos) hle (by omega)

private theorem complete_loop_len (k : Nat) :
    forall (buf : List Int) (pos sp : Int) (stk : List Int) (maxd : Int) (det : Bool) (zf : Int) (hsp : 0 <= sp),
      sp = (k : Int) ->
      aI64VecLenTyped (cbor_checked_cbor_complete_loop_typed buf pos sp stk maxd det zf hsp) =
        aI64VecLenTyped stk := by
  induction k with
  | zero =>
    intro buf pos sp stk maxd det zf hsp hk
    rw [cbor_checked_cbor_complete_loop_typed]
    simp only [show sp <= 0 by omega, reduceDIte, dite_true, dite_false]; exact put_res2_len stk _ _
  | succ k ih =>
    intro buf pos sp stk maxd det zf hsp hk
    rw [cbor_checked_cbor_complete_loop_typed]
    simp only [show Not (sp <= 0) by omega, reduceDIte, dite_true, dite_false]
    apply alien_dite_i64_len
    . intro _; apply alien_dite_i64_len; . intro _; exact ih buf pos (sp - 1) stk maxd det _ (by omega) (by omega)
      intro _; rw [put_res2_len, cbor_put_i64_len]
    intro _; apply alien_dite_i64_len
    . intro _; apply alien_dite_i64_len; . intro _; exact put_res2_len stk _ _
      intro _; rw [put_res2_len, cbor_put_i64_len, cbor_put_i64_len, cbor_put_i64_len]
    intro _; apply alien_dite_i64_len
    . intro _; apply alien_dite_i64_len
      . intro _; apply alien_dite_i64_len
        . intro _; apply alien_dite_i64_len
          . intro _; exact put_res2_len stk _ _
          . intro _; rw [ih buf pos (sp - 1) _ maxd det _ (by omega) (by omega), cbor_put_i64_len]
        . intro _; exact ih buf pos (sp - 1) stk maxd det _ (by omega) (by omega)
      . intro _; rw [put_res2_len, cbor_put_i64_len]
    intro _; apply alien_dite_i64_len; . intro _; rw [put_res2_len, cbor_put_i64_len]
    intro _; apply alien_dite_i64_len; . intro _; rw [put_res2_len, cbor_put_i64_len]
    intro _; apply alien_dite_i64_len; . intro _; rw [put_res2_len, cbor_put_i64_len]
    intro _; apply alien_dite_i64_len; . intro _; exact ih buf pos (sp - 1) stk maxd det _ (by omega) (by omega)
    intro _; exact put_res2_len stk _ _

private theorem complete_item_len (buf : List Int) (pos sp : Int) (stk : List Int) (maxd : Int) (det : Bool) (zf : Int)
  :
    aI64VecLenTyped (cbor_checked_cbor_complete_item_typed buf pos sp stk maxd det zf) = aI64VecLenTyped stk := by
  unfold cbor_checked_cbor_complete_item_typed
  apply alien_dite_i64_len; . intro _; exact put_res2_len stk _ _
  intro h; exact complete_loop_len sp.toNat buf pos sp stk maxd det zf (by omega) (by omega)

private theorem finish_item_step_len (buf : List Int) (npos sp : Int) (stk : List Int) (maxd items : Int) (det : Bool)
  (zf : Int) :
    aI64VecLenTyped (cbor_checked_finish_item_step_typed buf npos sp stk maxd items det zf) = aI64VecLenTyped stk := by
  unfold cbor_checked_finish_item_step_typed
  repeat' (first | (simp only [put_step4_len, complete_item_len]; done) |
    (apply alien_dite_i64_len <;> intro _))

private theorem val_step_len (buf : List Int) (pos endp sp : Int) (stk : List Int) (maxd items : Int) (det : Bool) :
    aI64VecLenTyped (cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det) = aI64VecLenTyped stk := by
  unfold cbor_checked_cbor_val_step_typed
  repeat' (first | (simp only [put_step4_len, finish_item_step_len, push_frame_len,
    scan_indef_str_len, decode_head_into_len, start_key_len]; done) | (apply alien_dite_i64_len <;> intro _))

private theorem val_loop_len (k : Nat) :
    forall (buf : List Int) (pos endp sp : Int) (stk : List Int) (maxd items rem : Int) (det : Bool) (hrem : 0 <= rem),
      rem = (k : Int) ->
      aI64VecLenTyped (cbor_checked_cbor_val_loop_typed buf pos endp sp stk maxd items det rem hrem) =
        aI64VecLenTyped stk := by
  induction k with
  | zero =>
    intro buf pos endp sp stk maxd items rem det hrem hk
    rw [cbor_checked_cbor_val_loop_typed]
    simp only [show rem <= 0 by omega, reduceDIte, dite_true, dite_false]; exact cbor_put_i64_len stk 0 (-1)
  | succ k ih =>
    intro buf pos endp sp stk maxd items rem det hrem hk
    rw [cbor_checked_cbor_val_loop_typed]
    simp only [show Not (rem <= 0) by omega, reduceDIte, dite_true, dite_false]
    apply alien_dite_i64_len; . intro _; exact val_step_len buf pos endp sp stk maxd items det
    intro _; apply alien_dite_i64_len
    . intro _; rw [cbor_put_i64_len]; exact val_step_len buf pos endp sp stk maxd items det
    intro _; rw [ih _ _ _ _ _ _ _ (rem - 1) det (by omega) (by omega)]
    exact val_step_len buf pos endp sp stk maxd items det

private theorem put_res2_slot0 (stk : List Int) (r0 r1 : Int) (hlen : 2 <= aI64VecLenTyped stk) :
    let s := cbor_checked_put_res2_typed stk r0 r1
    aI64VecLenTyped s = aI64VecLenTyped stk /\ aI64VecRefTyped s 0 = r0 /\ aI64VecRefTyped s 1 = r1 := by
  simp (disch := (try simp only [cbor_put_i64_len]); omega) only [cbor_checked_put_res2_typed,
    cbor_put_i64_len, put_i64_ref_same, put_i64_ref_ne, and_self]

private theorem put_step4_slot0 (stk : List Int) (st npos nsp nitems : Int) (hlen : 4 <= aI64VecLenTyped stk) :
    let s := cbor_checked_put_step4_typed stk st npos nsp nitems
    aI64VecLenTyped s = aI64VecLenTyped stk /\ aI64VecRefTyped s 0 = st /\ aI64VecRefTyped s 1 = npos := by
  simp (disch := (try simp only [cbor_put_i64_len]); omega) only [cbor_checked_put_step4_typed,
    cbor_put_i64_len, put_i64_ref_same, put_i64_ref_ne, and_self]

theorem cbor_complete_item_rejects_unsorted_or_dup_key (buf stk : List Int) (pos sp maxd zf : Int)
    (hsp : 1 <= sp) (hlen : 6 + sp * 6 <= aI64VecLenTyped stk)
    (hkind : aI64VecRefTyped stk (6 + (sp - 1) * 6) % 16 = 2)
    (hps : 0 <= aI64VecRefTyped stk (6 + (sp - 1) * 6 + 1))
    (hnotlt : Not (LexBytesLt buf (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 1))
                               (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 2))
                               (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 3)) pos)) :
    aI64VecRefTyped (cbor_checked_cbor_complete_item_typed buf pos sp stk maxd true zf) 0 = -8 := by
  unfold cbor_checked_cbor_complete_item_typed
  simp only [show Not (sp < 0) by omega, reduceDIte, dite_true, dite_false]
  rw [cbor_checked_cbor_complete_loop_typed]
  have hbltf : cbor_checked_cbor_bytes_lt_p_typed buf
      (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 1)) (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 2))
      (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 3)) pos = false := by
    cases hv : cbor_checked_cbor_bytes_lt_p_typed buf
      (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 1)) (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 2))
      (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 3)) pos
    . rfl
    . exfalso; exact hnotlt ((cbor_bytes_lt_iff _ _ _ _ _).1 hv).2.2.2.2.2.2
  simp only [show Not (sp <= 0) by omega, reduceDIte, dite_true, dite_false,
             get_i64_ib stk (6 + (sp - 1) * 6) (by omega) (by omega),
             get_i64_ib stk (6 + (sp - 1) * 6 + 1) (by omega) (by omega),
             get_i64_ib stk (6 + (sp - 1) * 6 + 2) (by omega) (by omega),
             get_i64_ib stk (6 + (sp - 1) * 6 + 3) (by omega) (by omega),
             get_i64_ib stk (6 + (sp - 1) * 6 + 4) (by omega) (by omega),
             alien_fmod_pos_eq _ 16 (by omega), hkind, show Not ((2 : Int) = 0) by omega,
             hps, hbltf, Bool.not_false, Bool.true_or]
  rw [(put_res2_slot0 stk (-8) sp (by omega)).2.1]

theorem cbor_complete_item_rejects_signed_zero_conflict (buf stk : List Int) (pos sp maxd zf : Int)
    (hsp : 1 <= sp) (hlen : 6 + sp * 6 <= aI64VecLenTyped stk)
    (hkind : aI64VecRefTyped stk (6 + (sp - 1) * 6) % 16 = 3)
    (hcnt : aI64VecRefTyped stk (6 + (sp - 1) * 6) / 256 <= 1)
    (hkzf : (aI64VecRefTyped stk (6 + (sp - 1) * 6) / 64) % 4 = 3)
    (hmulti : aI64VecRefTyped stk (6 + (sp - 1) * 6 + 4) < aI64VecRefTyped stk (6 + (sp - 1) * 6 + 1))
    (hdup : cbor_checked_cbor_map_check_sz_dups_typed buf
              (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 4))
              (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 2))
              (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 5)) maxd (aI64VecRefTyped stk 5) = -8) :
    aI64VecRefTyped (cbor_checked_cbor_complete_item_typed buf pos sp stk maxd true zf) 0 = -8 := by
  unfold cbor_checked_cbor_complete_item_typed
  simp only [show Not (sp < 0) by omega, reduceDIte, dite_true, dite_false]
  rw [cbor_checked_cbor_complete_loop_typed]
  simp only [show Not (sp <= 0) by omega, reduceDIte, dite_true, dite_false,
             get_i64_ib stk 5 (by omega) (by omega),
             get_i64_ib stk (6 + (sp - 1) * 6) (by omega) (by omega),
             get_i64_ib stk (6 + (sp - 1) * 6 + 1) (by omega) (by omega),
             get_i64_ib stk (6 + (sp - 1) * 6 + 2) (by omega) (by omega),
             get_i64_ib stk (6 + (sp - 1) * 6 + 4) (by omega) (by omega),
             get_i64_ib stk (6 + (sp - 1) * 6 + 5) (by omega) (by omega),
             alien_fmod_pos_eq _ 16 (by omega), hkind, show Not ((3 : Int) = 0) by omega,
             show Not ((3 : Int) = 2) by omega,
             alien_fdiv_pos_eq _ 256 (by omega), hcnt,
             alien_fdiv_pos_eq _ 64 (by omega), alien_fmod_pos_eq _ 4 (by omega), hkzf,
             show aI64VecRefTyped stk (6 + (sp - 1) * 6 + 1) > aI64VecRefTyped stk (6 + (sp - 1) * 6 + 4) by omega,
             hdup, show (-8 : Int) < 0 by omega, decide_true, Bool.and_self, reduceDIte, dite_true, dite_false]
  rw [(put_res2_slot0 stk (-8) sp (by omega)).2.1]

theorem cbor_validate_mt7_sound (ai hi lo npos : Int) (det : Bool) :
    (0 <= ai /\ ai <= 24 /\ Rfc8949SimpleValid ai lo -> cbor_checked_validate_mt7_typed ai hi lo npos det = npos) /\
    (0 <= ai /\ ai <= 24 /\ Not (Rfc8949SimpleValid ai lo) -> cbor_checked_validate_mt7_typed ai hi lo npos det = -6) /\
    (25 <= ai /\ ai <= 27 /\ det = true /\ Not (Rfc8949FloatCanon ai hi lo) ->
      cbor_checked_validate_mt7_typed ai hi lo npos det = -5) /\
    (28 <= ai -> cbor_checked_validate_mt7_typed ai hi lo npos det = -3) := by
  unfold cbor_checked_validate_mt7_typed
  refine (.intro (fun (.intro _ (.intro hle hv)) => ?_) (.intro (fun (.intro _ (.intro hle hnv)) => ?_) (.intro (fun
    (.intro hlo (.intro hhi (.intro hdet hnc))) => ?_) (fun h28 => ?_))))
  . have ht := (cbor_simple_valid_iff ai lo).2 hv
    simp only [hle, ht, reduceDIte, dite_true, dite_false]
  . have hf : cbor_checked_cbor_simple_valid_p_typed ai lo = false := by
      cases hc : cbor_checked_cbor_simple_valid_p_typed ai lo
      . rfl
      . exfalso; exact hnv ((cbor_simple_valid_iff ai lo).1 hc)
    simp only [hle, hf, Bool.false_eq_true, reduceDIte, dite_true, dite_false]
  . subst hdet
    have hf : cbor_checked_cbor_float_canon_p_typed ai hi lo = false := by
      cases hc : cbor_checked_cbor_float_canon_p_typed ai hi lo
      . rfl
      . exfalso; exact hnc ((cbor_float_canon_iff ai hi lo).1 hc)
    simp only [show Not (ai <= 24) by omega, hhi, hf, Bool.not_true, Bool.false_or, Bool.false_eq_true, reduceDIte,
      dite_true, dite_false]
  . simp only [show Not (ai <= 24) by omega, show Not (ai <= 27) by omega, reduceDIte, dite_true, dite_false]

/-! ## Universal Top-Level Validator Rejection Soundness -/

private theorem val_step_error_propagates (buf stk : List Int) (pos endp sp maxd items rem : Int) (det : Bool)
    (hrem : 1 <= rem) (hlen : 5 <= aI64VecLenTyped stk)
    (hstep : aI64VecRefTyped (cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det) 0 < 0) :
    aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf pos endp sp stk maxd items det rem (by omega)) 0 =
      aI64VecRefTyped (cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det) 0 := by
  rw [cbor_checked_cbor_val_loop_typed]
  have hsl : aI64VecLenTyped (cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det) =
      aI64VecLenTyped stk := val_step_len buf pos endp sp stk maxd items det
  have hg0 := get_i64_ib (cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det) 0 (by omega) (by omega)
  simp only [show Not (rem <= 0) by omega, reduceDIte, dite_true, dite_false, hg0, hstep]

private theorem val_step_done_returns (buf stk : List Int) (pos endp sp maxd items rem : Int) (det : Bool)
    (hrem : 1 <= rem) (hlen : 5 <= aI64VecLenTyped stk)
    (hst1 : aI64VecRefTyped (cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det) 0 = 1) :
    aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf pos endp sp stk maxd items det rem (by omega)) 0 =
      aI64VecRefTyped (cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det) 1 := by
  rw [cbor_checked_cbor_val_loop_typed]
  have hsl : aI64VecLenTyped (cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det) =
      aI64VecLenTyped stk := val_step_len buf pos endp sp stk maxd items det
  have hg0 := get_i64_ib (cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det) 0 (by omega) (by omega)
  have hg1 := get_i64_ib (cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det) 1 (by omega) (by omega)
  simp only [show Not (rem <= 0) by omega, reduceDIte, dite_true, dite_false]
  rw [hg0, hg1, hst1]
  simp only [show Not ((1 : Int) < 0) by omega, reduceDIte, dite_true, dite_false]
  rw [cbor_put_i64_eq _ 0 _ (by omega) (by omega), alien_i64Ref_set_same _ 0 _ (by omega) (by omega)]

private theorem finish_item_sp0 (buf stk : List Int) (npos maxd items : Int) (det : Bool) (zf : Int)
    (hlen : 5 <= aI64VecLenTyped stk) :
    let s := cbor_checked_finish_item_step_typed buf npos 0 stk maxd items det zf
    aI64VecRefTyped s 0 = 1 /\ aI64VecRefTyped s 1 = npos := by
  unfold cbor_checked_finish_item_step_typed cbor_checked_cbor_complete_item_typed
  simp only [show Not ((0 : Int) < 0) by omega, reduceDIte, dite_true, dite_false]
  have hcl : cbor_checked_cbor_complete_loop_typed buf npos 0 stk maxd det zf (by omega) =
      cbor_checked_put_res2_typed stk 1 0 := by
    rw [cbor_checked_cbor_complete_loop_typed]; simp only [Int.le_refl, reduceDIte, dite_true, dite_false]
  rw [hcl]
  have hr := put_res2_slot0 stk 1 0 (by omega)
  have hg0 := get_i64_ib (cbor_checked_put_res2_typed stk 1 0) 0 (by omega) (by rw [hr.1]; omega)
  have hg1 := get_i64_ib (cbor_checked_put_res2_typed stk 1 0) 1 (by omega) (by rw [hr.1]; omega)
  rw [hg0, hg1, hr.2.1, hr.2.2]
  simp only [show Not ((1 : Int) < 0) by omega, reduceDIte, dite_true, dite_false]
  have hp := put_step4_slot0 (cbor_checked_put_res2_typed stk 1 0) 1 npos 0 items (by rw [hr.1]; omega)
  exact (.intro hp.2.1 hp.2.2)

theorem cbor_validate_into_exact (buf stk : List Int) (off n maxd maxit : Int) (det exact : Bool)
    (hoff : 0 <= off) (hn : 1 <= n) (hfit : off + n <= aU8VecLenTyped buf)
    (hd1 : 1 <= maxd) (hd2 : maxd <= 128) (hit : 1 <= maxit)
    (hstk : 6 + maxd * 6 <= aI64VecLenTyped stk) :
    let stk0 := cbor_checked_put_i64_typed stk 5 (n * 8 + 256)
    let s := cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit det n (by omega)
    let r := aI64VecRefTyped s 0
    aI64VecRefTyped (cbor_checked_cbor_validate_into_typed buf off n maxd maxit det exact stk) 0 =
      (if r >= 0 /\ exact = true /\ Ne r (off + n) then -1 else r) := by
  unfold cbor_checked_cbor_validate_into_typed
  have hslen : cbor_checked_cbor_stack_len_typed maxd = 6 + maxd * 6 := by
    unfold cbor_checked_cbor_stack_len_typed
    rw [dite_eq_left_of_eq_true (eq_true (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega))]
  have hguard : (if _h : off < 0 then true
                 else if _h : n <= 0 then true
                 else if _h : off > aU8VecLenTyped buf then true
                 else if _h : n > aU8VecLenTyped buf - off then true
                 else if _h : maxd < 1 then true
                 else if _h : maxd > 128 then true
                 else if _h : maxit < 1 then true
                 else decide (aI64VecLenTyped stk < cbor_checked_cbor_stack_len_typed maxd)) = false := by
    simp only [show Not (off < 0) by omega, show Not (n <= 0) by omega,
               show Not (off > aU8VecLenTyped buf) by omega,
               show Not (n > aU8VecLenTyped buf - off) by omega,
               show Not (maxd < 1) by omega, show Not (maxd > 128) by omega,
               show Not (maxit < 1) by omega, reduceDIte, dite_true, dite_false, hslen, decide_eq_false_iff_not]; omega
  simp only [hguard, Bool.false_eq_true, reduceDIte, dite_true, dite_false]
  let stk0 := cbor_checked_put_i64_typed stk 5 (n * 8 + 256)
  have hstk0_len : aI64VecLenTyped stk0 = aI64VecLenTyped stk := cbor_put_i64_len stk 5 (n * 8 + 256)
  have hll : aI64VecLenTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit det n (by omega)) =
      aI64VecLenTyped stk := by
    rw [val_loop_len n.toNat buf off (off + n) 0 stk0 maxd maxit n det (by omega) (by omega), hstk0_len]
  have hg0 := get_i64_ib (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit det n (by omega)) 0
    (by omega) (by omega)
  rw [hg0]
  by_cases hc : aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit det n
    (by omega)) 0 >= 0 /\
                exact = true /\
                Ne (aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit det n
                  (by omega)) 0) (off + n)
  . have hct : ((decide (aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit det n
      (by omega)) 0 >= 0)) &&
                exact &&
                !(decide (aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit det n
                  (by omega)) 0 = off + n))) = true := by
      simp only [Bool.and_eq_true, alien_not_bang_eq_true, decide_eq_true_eq, decide_eq_false_iff_not]; exact (.intro
        (.intro hc.1 hc.2.1) hc.2.2)
    rw [dite_eq_left_of_eq_true (eq_true hct), ite_eq_left_of_eq_true _ _ (eq_true hc),
        cbor_put_i64_eq _ 0 (-1) (by omega) (by dsimp only [stk0] at hll; omega),
        alien_i64Ref_set_same _ 0 (-1) (by omega) (by dsimp only [stk0] at hll; omega)]
  . have hcf : ((decide (aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit det n
      (by omega)) 0 >= 0)) &&
                exact &&
                !(decide (aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit det n
                  (by omega)) 0 = off + n))) = false := by
      simp only [Bool.and_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not, decide_eq_true_eq]
      cases exact <;> simp_all <;> omega
    rw [dite_eq_right_of_eq_false (eq_false (by rw [hcf]; exact Bool.false_ne_true)),
      ite_eq_right_of_eq_false _ _ (eq_false hc)]

private theorem validate_into_len (buf stk : List Int) (off n maxd maxit : Int) (det exact : Bool) :
    aI64VecLenTyped (cbor_checked_cbor_validate_into_typed buf off n maxd maxit det exact stk) =
      aI64VecLenTyped stk := by
  unfold cbor_checked_cbor_validate_into_typed
  apply alien_dite_i64_len; . intro _; exact cbor_put_i64_len stk 0 (-1)
  intro h
  have hn : 0 <= n := by
    by_cases h0 : 0 <= n
    . exact h0
    . exfalso; have hle : n <= 0 := by omega
      by_cases h1 : off < 0
      . exact h (by simp [h1])
      . exact h (by simp [h1, hle])
  have hll : aI64VecLenTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0
      (cbor_checked_put_i64_typed stk 5 (n * 8 + 256)) maxd maxit det n (by omega)) =
      aI64VecLenTyped stk := by
    rw [val_loop_len n.toNat buf off (off + n) 0 _ maxd maxit n det (by omega) (by omega), cbor_put_i64_len]
  apply alien_dite_i64_len
  . intro _; rw [cbor_put_i64_len]; exact hll
  . intro _; exact hll

private theorem val_step_neg_head (buf stk0 : List Int) (off n maxd maxit mt ai c : Int)
    (hoff : 0 <= off) (hn : 1 <= n) (hfit : off + n <= aU8VecLenTyped buf)
    (hit : 1 <= maxit) (hstk : 5 <= aI64VecLenTyped stk0)
    (hn255 : Ne (aU8VecRefTyped buf off) 255) (hc : c < 0)
    (hdh : cbor_checked_cbor_decode_head_into_typed buf off (off + n) true stk0 =
           cbor_checked_put_head5_typed stk0 mt ai 0 0 c) :
    aI64VecRefTyped (cbor_checked_cbor_val_step_typed buf off (off + n) 0 stk0 maxd maxit true) 0 = c := by
  have hsk0 : cbor_checked_start_key_if_needed_typed stk0 0 off = stk0 := by
    unfold cbor_checked_start_key_if_needed_typed; simp
  have hoob_step : ((((decide (off < 0)) || (decide (off >= off + n))) || (decide (off >= aU8VecLenTyped buf))) ||
                    (decide ((0 : Int) < 0))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  unfold cbor_checked_cbor_val_step_typed
  simp only [hoob_step, Bool.false_eq_true, hn255, show Not (maxit <= 0) by omega, reduceDIte, dite_true, dite_false,
    hsk0, hdh]
  have hp5 := put_head5_slots stk0 mt ai 0 0 c hstk
  have hpl : 5 <= aI64VecLenTyped (cbor_checked_put_head5_typed stk0 mt ai 0 0 c) := by rw [hp5.1]; omega
  rw [get_i64_ib _ 0 (by omega) (by omega), get_i64_ib _ 1 (by omega) (by omega),
      get_i64_ib _ 2 (by omega) (by omega), get_i64_ib _ 3 (by omega) (by omega),
      get_i64_ib _ 4 (by omega) (by omega),
      hp5.2.1, hp5.2.2.1, hp5.2.2.2.1, hp5.2.2.2.2.1, hp5.2.2.2.2.2.1]
  rw [dite_eq_left_of_eq_true (eq_true hc)]
  exact (put_step4_slot0 _ c off 0 (maxit - 1) (by omega)).2.1

private theorem cbor_validate_into_sound_core (buf stk0 : List Int) (off n maxd maxit : Int) (exact : Bool)
    (hoff : 0 <= off) (hn : 1 <= n) (hfit : off + n <= aU8VecLenTyped buf)
    (hd1 : 1 <= maxd) (hd2 : maxd <= 128) (hit : 1 <= maxit)
    (hstk_len : 5 + maxd * 5 <= aI64VecLenTyped stk0) :
    let s := cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit true n (by omega)
    let r := aI64VecRefTyped s 0
    let res := if r >= 0 /\ exact = true /\ Ne r (off + n) then -1 else r
    let ib := aU8VecRefTyped buf off
    let mt := ib / 32
    let ai := ib % 32
    (ai = 31 -> res = -4) /\
    (28 <= ai /\ ai <= 30 -> res = -3) /\
    (mt = 7 /\ ai = 24 /\ 2 <= n /\ aU8VecRefTyped buf (off + 1) < 32 -> res = -6) /\
    (Ne mt 7 /\ ai = 24 /\ 2 <= n /\ aU8VecRefTyped buf (off + 1) < 24 -> res = -5) /\
    (mt = 7 /\ ai = 25 /\ 3 <= n /\
      Not (Rfc8949FloatCanon 25 0 (cbor_checked_read_be16_typed buf (off + 1))) -> res = -5) /\
    (mt = 3 /\ ai <= 23 /\ 1 + ai <= n /\ Not (Rfc3629Valid buf (off + 1) (off + 1 + ai)) -> res = -7) /\
    ((mt = 2 \/ mt = 3 \/ mt = 4) /\ ai <= 23 /\ n < 1 + ai -> res = -1) /\
    ((mt = 0 \/ mt = 1) /\ ai <= 23 /\ exact = true /\ 2 <= n -> res = -1) := by
  have hval_err : forall c, c < 0 ->
      aI64VecRefTyped (cbor_checked_cbor_val_step_typed buf off (off + n) 0 stk0 maxd maxit true) 0 = c ->
      (let r := aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit true n
        (by omega)) 0
       if r >= 0 /\ exact = true /\ Ne r (off + n) then -1 else r) = c := by
    intro c hc hst
    have hlp : aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit true n
      (by omega)) 0 = c := by
      rw [val_step_error_propagates buf stk0 off (off + n) 0 maxd maxit n true hn (by omega) (by omega), hst]
    dsimp only; rw [hlp]; simp only [show Not (c >= 0) by omega, false_and, reduceIte, ite_true, ite_false]
  have hb := alien_u8Ref_bounds buf off
  have hsk0 : cbor_checked_start_key_if_needed_typed stk0 0 off = stk0 := by
    unfold cbor_checked_start_key_if_needed_typed; simp
  have hoob_step : ((((decide (off < 0)) || (decide (off >= off + n))) || (decide (off >= aU8VecLenTyped buf))) ||
                    (decide ((0 : Int) < 0))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hoob_dh : (((((decide (off < 0)) || (decide (off + n < 0))) || (decide (off + n > aU8VecLenTyped buf))) ||
                   (decide (off >= off + n))) || (decide (off >= aU8VecLenTyped buf))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  refine (.intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ ?_)))))))
  . intro h31
    apply hval_err (-4) (by omega)
    by_cases h255 : aU8VecRefTyped buf off = 255
    . unfold cbor_checked_cbor_val_step_typed
      simp only [hoob_step, Bool.false_eq_true, h255, Bool.true_or, reduceDIte, dite_true, dite_false]
      exact (put_step4_slot0 stk0 (-4) off 0 maxit (by omega)).2.1
    . apply val_step_neg_head buf stk0 off n maxd maxit (aU8VecRefTyped buf off / 32) 31 (-4)
        hoff hn hfit hit (by omega) h255 (by omega)
      unfold cbor_checked_cbor_decode_head_into_typed
      simp only [hoob_dh, Bool.false_eq_true, reduceDIte, dite_true, dite_false, alien_fdiv_pos_eq _ 32 (by omega),
                 alien_fmod_pos_eq _ 32 (by omega), h31, show Not ((31 : Int) <= 23) by omega,
                 show Not ((31 : Int) = 24) by omega, show Not ((31 : Int) = 25) by omega,
                 show Not ((31 : Int) = 26) by omega, show Not ((31 : Int) = 27) by omega,
                 show Not ((31 : Int) <= 30) by omega, Bool.true_or]
  . refine fun (.intro h28 h30) => ?_
    apply hval_err (-3) (by omega)
    apply val_step_neg_head buf stk0 off n maxd maxit (aU8VecRefTyped buf off / 32) (aU8VecRefTyped buf off % 32) (-3)
      hoff hn hfit hit (by omega) (by omega) (by omega)
    unfold cbor_checked_cbor_decode_head_into_typed
    simp only [hoob_dh, Bool.false_eq_true, reduceDIte, dite_true, dite_false, alien_fdiv_pos_eq _ 32 (by omega),
               alien_fmod_pos_eq _ 32 (by omega), show Not (aU8VecRefTyped buf off % 32 <= 23) by omega,
               show Not (aU8VecRefTyped buf off % 32 = 24) by omega, show Not (aU8VecRefTyped buf off % 32 = 25) by
                 omega,
               show Not (aU8VecRefTyped buf off % 32 = 26) by omega, show Not (aU8VecRefTyped buf off % 32 = 27) by
                 omega,
               show aU8VecRefTyped buf off % 32 <= 30 by omega]
  . refine fun (.intro hmt7 (.intro hai24 (.intro hn2 hb1))) => ?_
    apply hval_err (-6) (by omega)
    apply val_step_neg_head buf stk0 off n maxd maxit 7 24 (-6)
      hoff hn hfit hit (by omega) (by omega) (by omega)
    have hsf : cbor_checked_cbor_simple_valid_p_typed 24 (aU8VecRefTyped buf (off + 1)) = false := by
      cases hv : cbor_checked_cbor_simple_valid_p_typed 24 (aU8VecRefTyped buf (off + 1))
      . rfl
      . exfalso; have := (cbor_simple_valid_iff 24 _).1 hv; unfold Rfc8949SimpleValid at this; omega
    unfold cbor_checked_cbor_decode_head_into_typed
    simp only [hoob_dh, Bool.false_eq_true, reduceDIte, dite_true, dite_false, alien_fdiv_pos_eq _ 32 (by omega),
               alien_fmod_pos_eq _ 32 (by omega), hmt7, hai24, show Not ((24 : Int) <= 23) by omega,
               show Not (off + n - off < 2) by omega, cbor_get_u8_eq buf (off + 1) (by omega) (by omega),
               hsf, decide_true, Bool.true_and, Bool.not_false]
  . refine fun (.intro hmt7 (.intro hai24 (.intro hn2 hb1))) => ?_
    apply hval_err (-5) (by omega)
    apply val_step_neg_head buf stk0 off n maxd maxit (aU8VecRefTyped buf off / 32) 24 (-5)
      hoff hn hfit hit (by omega) (by omega) (by omega)
    unfold cbor_checked_cbor_decode_head_into_typed
    simp only [hoob_dh, Bool.false_eq_true, reduceDIte, dite_true, dite_false, alien_fdiv_pos_eq _ 32 (by omega),
               alien_fmod_pos_eq _ 32 (by omega), hai24, show Not ((24 : Int) <= 23) by omega,
               show Not (off + n - off < 2) by omega, cbor_get_u8_eq buf (off + 1) (by omega) (by omega),
               hmt7, decide_false, Bool.not_false, Bool.true_and,
               show decide (aU8VecRefTyped buf (off + 1) < 24) = true by simp only [decide_eq_true_eq]; exact hb1]
  . refine fun (.intro hmt7 (.intro hai25 (.intro hn3 hnc))) => ?_
    apply hval_err (-5) (by omega)
    apply val_step_neg_head buf stk0 off n maxd maxit 7 25 (-5)
      hoff hn hfit hit (by omega) (by omega) (by omega)
    have hff : cbor_checked_cbor_float_canon_p_typed 25 0 (cbor_checked_read_be16_typed buf (off + 1)) = false := by
      cases hv : cbor_checked_cbor_float_canon_p_typed 25 0 (cbor_checked_read_be16_typed buf (off + 1))
      . rfl
      . exfalso; exact hnc ((cbor_float_canon_iff 25 0 _).1 hv)
    unfold cbor_checked_cbor_decode_head_into_typed
    simp only [hoob_dh, Bool.false_eq_true, reduceDIte, dite_true, dite_false, alien_fdiv_pos_eq _ 32 (by omega),
               alien_fmod_pos_eq _ 32 (by omega), hmt7, hai25, show Not ((25 : Int) <= 23) by omega,
               show Not ((25 : Int) = 24) by omega, show Not (off + n - off < 3) by omega,
               hff, decide_true, Bool.true_and, Bool.not_false]
  . refine fun (.intro hmt3 (.intro hai23 (.intro hnfit hbadu))) => ?_
    apply hval_err (-7) (by omega)
    unfold cbor_checked_cbor_val_step_typed
    simp only [hoob_step, Bool.false_eq_true, show Not (aU8VecRefTyped buf off = 255) by omega,
               show Not (maxit <= 0) by omega, reduceDIte, dite_true, dite_false, hsk0]
    have hdh : cbor_checked_cbor_decode_head_into_typed buf off (off + n) true stk0 =
        cbor_checked_put_head5_typed stk0 3 (aU8VecRefTyped buf off % 32) 0 (aU8VecRefTyped buf off % 32) (off + 1) :=
          by
      unfold cbor_checked_cbor_decode_head_into_typed
      simp only [hoob_dh, Bool.false_eq_true, reduceDIte, dite_true, dite_false, alien_fdiv_pos_eq _ 32 (by omega),
                 alien_fmod_pos_eq _ 32 (by omega), hmt3, hai23]
    have hp5 := put_head5_slots stk0 3 (aU8VecRefTyped buf off % 32) 0 (aU8VecRefTyped buf off % 32) (off + 1)
      (by omega)
    have huf : cbor_checked_cbor_utf8_valid_p_typed buf (off + 1) (off + 1 + aU8VecRefTyped buf off % 32) = false := by
      cases hv : cbor_checked_cbor_utf8_valid_p_typed buf (off + 1) (off + 1 + aU8VecRefTyped buf off % 32)
      . rfl
      . exfalso; exact hbadu ((cbor_utf8_valid_iff buf (off + 1) (off + 1 + aU8VecRefTyped buf off % 32)).1 hv).2.2.2
    rw [hdh]
    generalize hs0 : cbor_checked_put_head5_typed stk0 3 (aU8VecRefTyped buf off % 32) 0 (aU8VecRefTyped buf off % 32)
      (off + 1) = s0
    rw [hs0] at hp5
    have hpl : 5 <= aI64VecLenTyped s0 := by rw [hp5.1]; omega
    rw [get_i64_ib s0 0 (by omega) (by omega), get_i64_ib s0 1 (by omega) (by omega),
        get_i64_ib s0 2 (by omega) (by omega), get_i64_ib s0 3 (by omega) (by omega),
        get_i64_ib s0 4 (by omega) (by omega),
        hp5.2.1, hp5.2.2.1, hp5.2.2.2.1, hp5.2.2.2.2.1, hp5.2.2.2.2.2.1]
    simp only [show Not (off + 1 < 0) by omega, show Not ((3 : Int) = 0) by omega, show Not ((3 : Int) = 1) by omega,
               show Not ((3 : Int) = 2) by omega, show Not (aU8VecRefTyped buf off % 32 = 31) by omega,
               show (((decide ((0 : Int) > 0)) || (decide (aU8VecRefTyped buf off % 32 < 0))) ||
                     (decide (aU8VecRefTyped buf off % 32 > off + n - (off + 1)))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               huf, Bool.not_false, Bool.or_true, Bool.or_false, Bool.false_eq_true, reduceDIte, dite_true, dite_false]
    exact (put_step4_slot0 s0 (-7) off 0 (maxit - 1) (by omega)).2.1
  . refine fun (.intro hmt (.intro hai23 htrunc)) => ?_
    apply hval_err (-1) (by omega)
    unfold cbor_checked_cbor_val_step_typed
    simp only [hoob_step, Bool.false_eq_true, show Not (aU8VecRefTyped buf off = 255) by omega,
               show Not (maxit <= 0) by omega, reduceDIte, dite_true, dite_false, hsk0]
    have hdh : cbor_checked_cbor_decode_head_into_typed buf off (off + n) true stk0 =
        cbor_checked_put_head5_typed stk0 (aU8VecRefTyped buf off / 32) (aU8VecRefTyped buf off % 32) 0
          (aU8VecRefTyped buf off % 32) (off + 1) := by
      unfold cbor_checked_cbor_decode_head_into_typed
      simp only [hoob_dh, Bool.false_eq_true, reduceDIte, dite_true, dite_false, alien_fdiv_pos_eq _ 32 (by omega),
                 alien_fmod_pos_eq _ 32 (by omega), hai23]
    have hp5 := put_head5_slots stk0 (aU8VecRefTyped buf off / 32) (aU8VecRefTyped buf off % 32) 0
                  (aU8VecRefTyped buf off % 32) (off + 1) (by omega)
    rw [hdh]
    generalize hs0 : cbor_checked_put_head5_typed stk0 (aU8VecRefTyped buf off / 32)
                       (aU8VecRefTyped buf off % 32) 0 (aU8VecRefTyped buf off % 32) (off + 1) = s0
    rw [hs0] at hp5
    have hpl : 5 <= aI64VecLenTyped s0 := by rw [hp5.1]; omega
    rw [get_i64_ib s0 0 (by omega) (by omega), get_i64_ib s0 1 (by omega) (by omega),
        get_i64_ib s0 2 (by omega) (by omega), get_i64_ib s0 3 (by omega) (by omega),
        get_i64_ib s0 4 (by omega) (by omega),
        hp5.2.1, hp5.2.2.1, hp5.2.2.2.1, hp5.2.2.2.2.1, hp5.2.2.2.2.2.1]
    simp only [show Not (off + 1 < 0) by omega, show Not (aU8VecRefTyped buf off % 32 = 31) by omega]
    have hovf : (((decide ((0 : Int) > 0)) || (decide (aU8VecRefTyped buf off % 32 < 0))) ||
                 (decide (aU8VecRefTyped buf off % 32 > off + n - (off + 1)))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    rcases hmt with h2 | h3 | h4
    . simp only [h2, show Not ((2 : Int) = 0) by omega, show Not ((2 : Int) = 1) by omega,
                 hovf, Bool.true_or, Bool.or_false, Bool.false_eq_true, reduceDIte, dite_true, dite_false]
      exact (put_step4_slot0 s0 (-1) off 0 (maxit - 1) (by omega)).2.1
    . simp only [h3, show Not ((3 : Int) = 0) by omega, show Not ((3 : Int) = 1) by omega,
                 show Not ((3 : Int) = 2) by omega, hovf, Bool.or_true, Bool.or_false,
                 Bool.false_eq_true, reduceDIte, dite_true, dite_false]
      exact (put_step4_slot0 s0 (-1) off 0 (maxit - 1) (by omega)).2.1
    . simp only [h4, show Not ((4 : Int) = 0) by omega, show Not ((4 : Int) = 1) by omega,
                 show Not ((4 : Int) = 2) by omega, show Not ((4 : Int) = 3) by omega,
                 show Not ((0 : Int) >= maxd) by omega, hovf, Bool.or_self, Bool.false_eq_true, reduceDIte, dite_true,
                   dite_false]
      exact (put_step4_slot0 s0 (-1) off 0 (maxit - 1) (by omega)).2.1
  . refine fun (.intro hmt (.intro hai23 (.intro hex hn2))) => ?_
    have hdh : cbor_checked_cbor_decode_head_into_typed buf off (off + n) true stk0 =
        cbor_checked_put_head5_typed stk0 (aU8VecRefTyped buf off / 32) (aU8VecRefTyped buf off % 32) 0
          (aU8VecRefTyped buf off % 32) (off + 1) := by
      unfold cbor_checked_cbor_decode_head_into_typed
      simp only [hoob_dh, Bool.false_eq_true, reduceDIte, dite_true, dite_false, alien_fdiv_pos_eq _ 32 (by omega),
                 alien_fmod_pos_eq _ 32 (by omega), hai23]
    have hp5 := put_head5_slots stk0 (aU8VecRefTyped buf off / 32) (aU8VecRefTyped buf off % 32) 0
                  (aU8VecRefTyped buf off % 32) (off + 1) (by omega)
    have hpl : 5 <= aI64VecLenTyped (cbor_checked_put_head5_typed stk0 (aU8VecRefTyped buf off / 32)
                  (aU8VecRefTyped buf off % 32) 0 (aU8VecRefTyped buf off % 32) (off + 1)) := by
      rw [hp5.1]; omega
    have hstep_eq : cbor_checked_cbor_val_step_typed buf off (off + n) 0 stk0 maxd maxit true =
        cbor_checked_finish_item_step_typed buf (off + 1) 0
          (cbor_checked_put_head5_typed stk0 (aU8VecRefTyped buf off / 32) (aU8VecRefTyped buf off % 32) 0
            (aU8VecRefTyped buf off % 32) (off + 1)) maxd (maxit - 1) true 0 := by
      unfold cbor_checked_cbor_val_step_typed
      simp only [hoob_step, Bool.false_eq_true, show Not (aU8VecRefTyped buf off = 255) by omega,
                 show Not (maxit <= 0) by omega, reduceDIte, dite_true, dite_false, hsk0, hdh]
      generalize hs0 : cbor_checked_put_head5_typed stk0 (aU8VecRefTyped buf off / 32)
                         (aU8VecRefTyped buf off % 32) 0 (aU8VecRefTyped buf off % 32) (off + 1) = s0
      rw [hs0] at hp5 hpl
      rw [get_i64_ib s0 0 (by omega) (by omega), get_i64_ib s0 1 (by omega) (by omega),
          get_i64_ib s0 2 (by omega) (by omega), get_i64_ib s0 3 (by omega) (by omega),
          get_i64_ib s0 4 (by omega) (by omega),
          hp5.2.1, hp5.2.2.1, hp5.2.2.2.1, hp5.2.2.2.2.1, hp5.2.2.2.2.2.1]
      simp only [show Not (off + 1 < 0) by omega, reduceDIte, dite_true, dite_false]
      rcases hmt with h0 | h1
      . simp only [h0, decide_true, Bool.true_or, reduceDIte, dite_true, dite_false]
      . simp only [h1, decide_true, Bool.or_true, reduceDIte, dite_true, dite_false]
    have hfin := finish_item_sp0 buf
      (cbor_checked_put_head5_typed stk0 (aU8VecRefTyped buf off / 32) (aU8VecRefTyped buf off % 32) 0
        (aU8VecRefTyped buf off % 32) (off + 1)) (off + 1) maxd (maxit - 1) true 0 hpl
    have hlp : aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit true n
      (by omega)) 0 = off + 1 := by
      rw [val_step_done_returns buf stk0 off (off + n) 0 maxd maxit n true hn (by omega)
        (by rw [hstep_eq]; exact hfin.1), hstep_eq, hfin.2]
    rw [hlp]; split
    . rfl
    . rename_i hneg; exfalso; exact hneg (.intro (by omega) (.intro hex (by omega)))

theorem cbor_validate_sound (buf : List Int) (off n maxd maxit : Int) (exact : Bool)
    (hoff : 0 <= off) (hn : 1 <= n) (hfit : off + n <= aU8VecLenTyped buf)
    (hd1 : 1 <= maxd) (hd2 : maxd <= 128) (hit : 1 <= maxit) :
    let res := cbor_checked_cbor_validate_typed buf off n maxd maxit true exact
    let ib := aU8VecRefTyped buf off
    let mt := ib / 32
    let ai := ib % 32
    (ai = 31 -> res = -4) /\
    (28 <= ai /\ ai <= 30 -> res = -3) /\
    (mt = 7 /\ ai = 24 /\ 2 <= n /\ aU8VecRefTyped buf (off + 1) < 32 -> res = -6) /\
    (Ne mt 7 /\ ai = 24 /\ 2 <= n /\ aU8VecRefTyped buf (off + 1) < 24 -> res = -5) /\
    (mt = 7 /\ ai = 25 /\ 3 <= n /\
      Not (Rfc8949FloatCanon 25 0 (cbor_checked_read_be16_typed buf (off + 1))) -> res = -5) /\
    (mt = 3 /\ ai <= 23 /\ 1 + ai <= n /\ Not (Rfc3629Valid buf (off + 1) (off + 1 + ai)) -> res = -7) /\
    ((mt = 2 \/ mt = 3 \/ mt = 4) /\ ai <= 23 /\ n < 1 + ai -> res = -1) /\
    ((mt = 0 \/ mt = 1) /\ ai <= 23 /\ exact = true /\ 2 <= n -> res = -1) := by
  -- Unfold the shipped public wrappers here, not in a lemma, so a changed wrapper is rejected by this theorem.
  have hveq : cbor_checked_cbor_validate_typed buf off n maxd maxit true exact =
      (let stk0 := cbor_checked_put_i64_typed (aI64VecMakeTyped (6 + maxd * 6) 0) 5 (n * 8 + 256)
       let r := aI64VecRefTyped
         (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit true n (by omega)) 0
       if r >= 0 /\ exact = true /\ Ne r (off + n) then -1 else r) := by
    dsimp only
    unfold cbor_checked_cbor_validate_typed cbor_checked_cbor_validate_with_stack_typed
    have hmd : ((decide (maxd >= 1)) && (decide (maxd <= 128))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hslen : cbor_checked_cbor_stack_len_typed maxd = 6 + maxd * 6 := by
      unfold cbor_checked_cbor_stack_len_typed; rw [dite_eq_left_of_eq_true (eq_true hmd)]
    have hsl : ((decide (6 + maxd * 6 >= 12)) && (decide (6 + maxd * 6 <= 774))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_left_of_eq_true (eq_true hmd)]
    dsimp only; rw [hslen, dite_eq_left_of_eq_true (eq_true hsl)]
    let stk0 := aI64VecMakeTyped (6 + maxd * 6) 0
    have hstk0 : aI64VecLenTyped stk0 = 6 + maxd * 6 := alien_i64Len_make (6 + maxd * 6) 0 (by omega)
    have hws : (if _h : aI64VecLenTyped stk0 < 1 then true
                else if _h : maxd < 1 then true
                else if _h : maxd > 128 then true
                else decide (aI64VecLenTyped stk0 < 6 + maxd * 6)) = false := by
      rw [hstk0]
      simp only [show Not (6 + maxd * 6 < 1) by omega, show Not (maxd < 1) by omega,
                 show Not (maxd > 128) by omega, reduceDIte, dite_true, dite_false, decide_eq_false_iff_not]; omega
    rw [dite_eq_right_of_eq_false (eq_false (by rw [hws]; exact Bool.false_ne_true))]
    have hvlen : aI64VecLenTyped (cbor_checked_cbor_validate_into_typed buf off n maxd maxit true exact stk0) =
        6 + maxd * 6 := by rw [validate_into_len, hstk0]
    rw [get_i64_ib (cbor_checked_cbor_validate_into_typed buf off n maxd maxit true exact stk0) 0 (by omega)
      (by rw [hvlen]; omega)]
    exact cbor_validate_into_exact buf stk0 off n maxd maxit true exact hoff hn hfit hd1 hd2 hit (by omega)
  have hcore := cbor_validate_into_sound_core buf
                  (cbor_checked_put_i64_typed (aI64VecMakeTyped (6 + maxd * 6) 0) 5 (n * 8 + 256))
                  off n maxd maxit exact hoff hn hfit hd1 hd2 hit
                  (by rw [cbor_put_i64_len, alien_i64Len_make _ 0 (by omega)]; omega)
  rw [hveq]; exact hcore

/-! ## Section 5: Core Validator Invariants, Det MT 7 Head & Wrapper Bounds (Round-1 Hardening) -/

/-- `cbor-decode-head` in deterministic mode enforces RFC 8949 MT 7 simple value validity (`-6`)
    and canonical shortest IEEE 754 floats (`-5`) for `ai in {25, 26, 27}`. -/
theorem cbor_decode_head_det_mt7 (buf : List Int) (pos endp : Int)
    (hp : 0 <= pos) (hlt : pos < endp) (he : endp <= aU8VecLenTyped buf) :
    match cbor_checked_cbor_decode_head_typed buf pos endp true with
    | CborCheckedCborheadres.cbor_checked_cborheadres _ _ _ _ npos =>
      let ib := aU8VecRefTyped buf pos
      let mt := ib / 32
      let ai := ib % 32
      (mt = 7 /\ ai = 24 /\ 2 <= endp - pos /\ Not (Rfc8949SimpleValid 24 (aU8VecRefTyped buf (pos + 1)))
        -> npos = -6) /\
      (mt = 7 /\ ai = 25 /\ 3 <= endp - pos /\ Not (Rfc8949FloatCanon 25 0 (cbor_checked_read_be16_typed buf (pos + 1)))
        -> npos = -5) /\
      (mt = 7 /\ ai = 26 /\ 5 <= endp - pos /\ Not (Rfc8949FloatCanon 26 0 (cbor_checked_read_be32_typed buf (pos + 1)))
        -> npos = -5) /\
      (mt = 7 /\ ai = 27 /\ 9 <= endp - pos /\
        Not (Rfc8949FloatCanon 27 (cbor_checked_read_be32_typed buf (pos + 1)) (cbor_checked_read_be32_typed buf (pos +
          5))) -> npos = -5) := by
  unfold cbor_checked_cbor_decode_head_typed
  have hoob : (((((decide (pos < 0)) || (decide (endp < 0))) || (decide (endp > aU8VecLenTyped buf))) ||
                (decide (pos >= endp))) || (decide (pos >= aU8VecLenTyped buf))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [hoob, Bool.false_eq_true, reduceDIte, dite_true, dite_false, alien_fdiv_pos_eq _ 32 (by omega),
    alien_fmod_pos_eq _ 32 (by omega)]
  have hb := alien_u8Ref_bounds buf pos
  by_cases h23 : aU8VecRefTyped buf pos % 32 <= 23
  . rw [dite_eq_left_of_eq_true (eq_true h23)]; dsimp only
    exact (.intro (fun h => by omega) (.intro (fun h => by omega) (.intro (fun h => by omega) (fun h => by omega))))
  . rw [dite_eq_right_of_eq_false (eq_false h23)]
    by_cases h24 : aU8VecRefTyped buf pos % 32 = 24
    . rw [dite_eq_left_of_eq_true (eq_true h24)]
      refine (.intro (fun (.intro hmt (.intro _ (.intro hrem hns))) => ?_) (.intro (fun h => by omega)
        (.intro (fun h => by omega) (fun h => by omega))))
      have hsf : cbor_checked_cbor_simple_valid_p_typed 24 (aU8VecRefTyped buf (pos + 1)) = false := by
        cases hv : cbor_checked_cbor_simple_valid_p_typed 24 (aU8VecRefTyped buf (pos + 1))
        . rfl
        . exfalso; exact hns ((cbor_simple_valid_iff 24 _).1 hv)
      rw [dite_eq_right_of_eq_false (eq_false (show Not (endp - pos < 2) by omega)),
          cbor_get_u8_eq buf (pos + 1) (by omega) (by omega)]
      simp only [hmt, hsf, Bool.not_false, reduceDIte, dite_true, dite_false]
    . rw [dite_eq_right_of_eq_false (eq_false h24)]
      by_cases h25 : aU8VecRefTyped buf pos % 32 = 25
      . rw [dite_eq_left_of_eq_true (eq_true h25)]
        refine (.intro (fun h => by omega) (.intro (fun (.intro hmt (.intro _ (.intro hrem hnf))) => ?_)
          (.intro (fun h => by omega) (fun h => by omega))))
        have hff : cbor_checked_cbor_float_canon_p_typed 25 0 (cbor_checked_read_be16_typed buf (pos + 1)) = false := by
          cases hv : cbor_checked_cbor_float_canon_p_typed 25 0 (cbor_checked_read_be16_typed buf (pos + 1))
          . rfl
          . exfalso; exact hnf ((cbor_float_canon_iff 25 0 _).1 hv)
        rw [dite_eq_right_of_eq_false (eq_false (show Not (endp - pos < 3) by omega))]
        simp only [hmt, hff, Bool.not_false, reduceDIte, dite_true, dite_false]
      . rw [dite_eq_right_of_eq_false (eq_false h25)]
        by_cases h26 : aU8VecRefTyped buf pos % 32 = 26
        . rw [dite_eq_left_of_eq_true (eq_true h26)]
          refine (.intro (fun h => by omega) (.intro (fun h => by omega) (.intro (fun (.intro hmt (.intro _
            (.intro hrem hnf))) => ?_) (fun h => by omega))))
          have hff : cbor_checked_cbor_float_canon_p_typed 26 0 (cbor_checked_read_be32_typed buf (pos + 1)) = false :=
            by
            cases hv : cbor_checked_cbor_float_canon_p_typed 26 0 (cbor_checked_read_be32_typed buf (pos + 1))
            . rfl
            . exfalso; exact hnf ((cbor_float_canon_iff 26 0 _).1 hv)
          rw [dite_eq_right_of_eq_false (eq_false (show Not (endp - pos < 5) by omega))]
          simp only [hmt, hff, Bool.not_false, reduceDIte, dite_true, dite_false]
        . rw [dite_eq_right_of_eq_false (eq_false h26)]
          by_cases h27 : aU8VecRefTyped buf pos % 32 = 27
          . rw [dite_eq_left_of_eq_true (eq_true h27)]
            refine (.intro (fun h => by omega) (.intro (fun h => by omega) (.intro (fun h => by omega) (fun (.intro hmt
              (.intro _ (.intro hrem hnf))) => ?_))))
            have hff : cbor_checked_cbor_float_canon_p_typed 27
                (cbor_checked_read_be32_typed buf (pos + 1)) (cbor_checked_read_be32_typed buf (pos + 5)) = false := by
              cases hv : cbor_checked_cbor_float_canon_p_typed 27
                  (cbor_checked_read_be32_typed buf (pos + 1)) (cbor_checked_read_be32_typed buf (pos + 5))
              . rfl
              . exfalso; exact hnf ((cbor_float_canon_iff 27 _ _).1 hv)
            rw [dite_eq_right_of_eq_false (eq_false (show Not (endp - pos < 9) by omega))]
            simp only [hmt, hff, Bool.not_false, reduceDIte, dite_true, dite_false]
          . rw [dite_eq_right_of_eq_false (eq_false h27)]
            by_cases h30 : aU8VecRefTyped buf pos % 32 <= 30
            . rw [dite_eq_left_of_eq_true (eq_true h30)]; dsimp only
              exact (.intro (fun h => by omega) (.intro (fun h => by omega) (.intro (fun h => by omega) (fun h => by
                omega))))
            . rw [dite_eq_right_of_eq_false (eq_false h30)]
              rw [dite_eq_left_of_eq_true (eq_true (by simp))]; dsimp only
              exact (.intro (fun h => by omega) (.intro (fun h => by omega) (.intro (fun h => by omega) (fun h => by
                omega))))

/-- Indefinite byte/text string chunk invariants (pins S1/C25 nested indef `-4`, S2/C26 MT mismatch `-9`,
    and S3/C27 invalid chunk UTF-8 `-7`). -/
theorem cbor_scan_indef_rejects_bad_chunks (buf stk : List Int) (pos endp mt items : Int)
    (hp : 0 <= pos) (hlt : pos < endp) (he : endp <= aU8VecLenTyped buf)
    (hmt : mt = 2 \/ mt = 3) (hit : 1 <= items) (hstk : 5 <= aI64VecLenTyped stk) :
    let res := aI64VecRefTyped (cbor_checked_cbor_scan_indef_str_typed buf pos endp mt items stk) 0
    let ib := aU8VecRefTyped buf pos
    let cmt := ib / 32
    let cai := ib % 32
    -- S1: nested indefinite chunk (`cai = 31`, `cmt = mt`) rejected with `-4`
    (cmt = mt /\ cai = 31 -> res = -4) /\
    -- S2: chunk with mismatched major type (`Ne cmt mt`, `cai <= 23`) rejected with `-9`
    (Ne cmt mt /\ cai <= 23 -> res = -9) /\
    -- S3: indefinite MT 3 chunk with invalid RFC 3629 UTF-8 rejected with `-7`
    (mt = 3 /\ cmt = 3 /\ cai <= 23 /\ pos + 1 + cai <= endp /\
      Not (Rfc3629Valid buf (pos + 1) (pos + 1 + cai)) -> res = -7) := by
  have hstr_eq : cbor_checked_cbor_scan_indef_str_typed buf pos endp mt items stk =
      cbor_checked_cbor_scan_indef_loop_typed buf pos endp mt items stk (endp - pos) (by omega) := by
    unfold cbor_checked_cbor_scan_indef_str_typed
    rw [dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega))]
  have hoob_dh : (((((decide (pos < 0)) || (decide (endp < 0))) || (decide (endp > aU8VecLenTyped buf))) ||
                   (decide (pos >= endp))) || (decide (pos >= aU8VecLenTyped buf))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hb := alien_u8Ref_bounds buf pos
  refine (.intro ?_ (.intro ?_ ?_))
  . -- S1: nested indefinite chunk -> -4
    refine fun (.intro hcmt hcai) => ?_
    rw [hstr_eq, cbor_checked_cbor_scan_indef_loop_typed]
    have hdh : cbor_checked_cbor_decode_head_into_typed buf pos endp false stk =
        cbor_checked_put_head5_typed stk mt 31 0 0 (pos + 1) := by
      unfold cbor_checked_cbor_decode_head_into_typed
      simp only [hoob_dh, Bool.false_eq_true, reduceDIte, dite_true, dite_false, alien_fdiv_pos_eq _ 32 (by omega),
                 alien_fmod_pos_eq _ 32 (by omega), hcmt, hcai,
                 show Not ((31 : Int) <= 23) by omega, show Not ((31 : Int) = 24) by omega,
                 show Not ((31 : Int) = 25) by omega, show Not ((31 : Int) = 26) by omega,
                 show Not ((31 : Int) = 27) by omega, show Not ((31 : Int) <= 30) by omega,
                 show (((false || decide (mt = 0)) || decide (mt = 1)) || decide (mt = 6)) = false by
                   rcases hmt with rfl | rfl <;> decide,
                 Bool.false_eq_true, reduceDIte, dite_true, dite_false]
    have hp5 := put_head5_slots stk mt 31 0 0 (pos + 1) hstk
    simp only [show Not (endp - pos <= 0) by omega,
               show ((((decide (pos < 0)) || (decide (pos >= endp))) || (decide (pos >= aU8VecLenTyped buf)))) = false
                 by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               show Not (aU8VecRefTyped buf pos = 255) by omega, show Not (items <= 0) by omega,
               Bool.false_eq_true, reduceDIte, dite_true, dite_false, hdh]
    generalize hs0 : cbor_checked_put_head5_typed stk mt 31 0 0 (pos + 1) = s0
    rw [hs0] at hp5
    have hsl : 5 <= aI64VecLenTyped s0 := by rw [hp5.1]; omega
    rw [get_i64_ib s0 0 (by omega) (by omega), get_i64_ib s0 1 (by omega) (by omega),
        get_i64_ib s0 2 (by omega) (by omega), get_i64_ib s0 3 (by omega) (by omega),
        get_i64_ib s0 4 (by omega) (by omega),
        hp5.2.1, hp5.2.2.1, hp5.2.2.2.1, hp5.2.2.2.2.1, hp5.2.2.2.2.2.1]
    simp only [show Not (pos + 1 < 0) by omega, decide_true, Bool.not_true, Bool.false_eq_true, reduceDIte, dite_true,
      dite_false]
    exact (put_res2_slot0 s0 (-4) items (by omega)).2.1
  . -- S2: chunk MT mismatch -> -9
    refine fun (.intro hcmt hcai) => ?_
    rw [hstr_eq, cbor_checked_cbor_scan_indef_loop_typed]
    have hdh : cbor_checked_cbor_decode_head_into_typed buf pos endp false stk =
        cbor_checked_put_head5_typed stk (aU8VecRefTyped buf pos / 32) (aU8VecRefTyped buf pos % 32)
          0 (aU8VecRefTyped buf pos % 32) (pos + 1) := by
      unfold cbor_checked_cbor_decode_head_into_typed
      simp only [hoob_dh, Bool.false_eq_true, reduceDIte, dite_true, dite_false, alien_fdiv_pos_eq _ 32 (by omega),
                 alien_fmod_pos_eq _ 32 (by omega), hcai]
    have hp5 := put_head5_slots stk (aU8VecRefTyped buf pos / 32) (aU8VecRefTyped buf pos % 32)
                  0 (aU8VecRefTyped buf pos % 32) (pos + 1) hstk
    simp only [show Not (endp - pos <= 0) by omega,
               show ((((decide (pos < 0)) || (decide (pos >= endp))) || (decide (pos >= aU8VecLenTyped buf)))) = false
                 by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               show Not (aU8VecRefTyped buf pos = 255) by omega, show Not (items <= 0) by omega,
               Bool.false_eq_true, reduceDIte, dite_true, dite_false, hdh]
    generalize hs0 : cbor_checked_put_head5_typed stk (aU8VecRefTyped buf pos / 32)
                       (aU8VecRefTyped buf pos % 32) 0 (aU8VecRefTyped buf pos % 32) (pos + 1) = s0
    rw [hs0] at hp5
    have hsl : 5 <= aI64VecLenTyped s0 := by rw [hp5.1]; omega
    rw [get_i64_ib s0 0 (by omega) (by omega), get_i64_ib s0 1 (by omega) (by omega),
        get_i64_ib s0 2 (by omega) (by omega), get_i64_ib s0 3 (by omega) (by omega),
        get_i64_ib s0 4 (by omega) (by omega),
        hp5.2.1, hp5.2.2.1, hp5.2.2.2.1, hp5.2.2.2.2.1, hp5.2.2.2.2.2.1]
    simp only [show Not (pos + 1 < 0) by omega,
               show (!decide (aU8VecRefTyped buf pos / 32 = mt)) = true by
                 simp only [alien_not_bang_eq_true, decide_eq_false_iff_not]; exact hcmt,
               reduceDIte, dite_true, dite_false]
    exact (put_res2_slot0 s0 (-9) items (by omega)).2.1
  . -- S3: indefinite MT 3 chunk with invalid UTF-8 -> -7
    refine fun (.intro hmt3 (.intro hcmt (.intro hcai (.intro hfitc hbadu)))) => ?_
    subst hmt3
    rw [hstr_eq, cbor_checked_cbor_scan_indef_loop_typed]
    have hdh : cbor_checked_cbor_decode_head_into_typed buf pos endp false stk =
        cbor_checked_put_head5_typed stk 3 (aU8VecRefTyped buf pos % 32)
          0 (aU8VecRefTyped buf pos % 32) (pos + 1) := by
      unfold cbor_checked_cbor_decode_head_into_typed
      simp only [hoob_dh, Bool.false_eq_true, reduceDIte, dite_true, dite_false, alien_fdiv_pos_eq _ 32 (by omega),
                 alien_fmod_pos_eq _ 32 (by omega), hcmt, hcai]
    have hp5 := put_head5_slots stk 3 (aU8VecRefTyped buf pos % 32)
                  0 (aU8VecRefTyped buf pos % 32) (pos + 1) hstk
    have huf : cbor_checked_cbor_utf8_valid_p_typed buf (pos + 1) (pos + 1 + aU8VecRefTyped buf pos % 32) = false := by
      cases hv : cbor_checked_cbor_utf8_valid_p_typed buf (pos + 1) (pos + 1 + aU8VecRefTyped buf pos % 32)
      . rfl
      . exfalso; exact hbadu ((cbor_utf8_valid_iff buf (pos + 1) (pos + 1 + aU8VecRefTyped buf pos % 32)).1 hv).2.2.2
    simp only [show Not (endp - pos <= 0) by omega,
               show ((((decide (pos < 0)) || (decide (pos >= endp))) || (decide (pos >= aU8VecLenTyped buf)))) = false
                 by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               show Not (aU8VecRefTyped buf pos = 255) by omega, show Not (items <= 0) by omega,
               Bool.false_eq_true, reduceDIte, dite_true, dite_false, hdh]
    generalize hs0 : cbor_checked_put_head5_typed stk 3 (aU8VecRefTyped buf pos % 32)
                       0 (aU8VecRefTyped buf pos % 32) (pos + 1) = s0
    rw [hs0] at hp5
    have hsl : 5 <= aI64VecLenTyped s0 := by rw [hp5.1]; omega
    rw [get_i64_ib s0 0 (by omega) (by omega), get_i64_ib s0 1 (by omega) (by omega),
        get_i64_ib s0 2 (by omega) (by omega), get_i64_ib s0 3 (by omega) (by omega),
        get_i64_ib s0 4 (by omega) (by omega),
        hp5.2.1, hp5.2.2.1, hp5.2.2.2.1, hp5.2.2.2.2.1, hp5.2.2.2.2.2.1]
    simp only [show Not (pos + 1 < 0) by omega, decide_true, Bool.not_true,
               show Not (aU8VecRefTyped buf pos % 32 = 31) by omega,
               show (((decide ((0 : Int) > 0)) || (decide (aU8VecRefTyped buf pos % 32 < 0))) ||
                     (decide (aU8VecRefTyped buf pos % 32 > endp - (pos + 1)))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               huf, Bool.not_false, Bool.true_and, Bool.false_eq_true, reduceDIte, dite_true, dite_false]
    exact (put_res2_slot0 s0 (-7) items (by omega)).2.1

/-- Core container invariants on `cbor-val-step` (pins S5/C28 definite map requires `2 * lo` bytes,
    and S6/C29 `0xFF` break while awaiting an indefinite map value `kind = 7` rejected with `-4`). -/
theorem cbor_container_invariants (buf stk : List Int) (pos endp sp maxd items : Int) (det : Bool)
    (hp : 0 <= pos) (hlt : pos < endp) (he : endp <= aU8VecLenTyped buf)
    (hsp0 : 0 <= sp) (hmd : 1 <= maxd) (hit : 1 <= items)
    (hstk : 6 + sp * 6 <= aI64VecLenTyped stk) :
    let s := cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det
    -- S5: definite map at `sp = 0` with `lo = ai <= 23` pairs and `endp - (pos + 1) < 2 * lo` rejected with `-1`
    (sp = 0 /\ aU8VecRefTyped buf pos / 32 = 5 /\ aU8VecRefTyped buf pos % 32 <= 23 /\
      endp - (pos + 1) < 2 * (aU8VecRefTyped buf pos % 32) -> aI64VecRefTyped s 0 = -1) /\
    -- S6: `0xFF` break while top frame expects a map value (`kind = 7`, odd indefinite map) rejected with `-4`
    (1 <= sp /\ aU8VecRefTyped buf pos = 255 /\
      aI64VecRefTyped stk (6 + (sp - 1) * 6) % 16 = 7 -> aI64VecRefTyped s 0 = -4) := by
  have hoob_step : ((((decide (pos < 0)) || (decide (pos >= endp))) || (decide (pos >= aU8VecLenTyped buf))) ||
                    (decide (sp < 0))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hoob_dh : (((((decide (pos < 0)) || (decide (endp < 0))) || (decide (endp > aU8VecLenTyped buf))) ||
                   (decide (pos >= endp))) || (decide (pos >= aU8VecLenTyped buf))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hb := alien_u8Ref_bounds buf pos
  refine (.intro ?_ ?_)
  . -- S5: definite map with fewer than 2 * lo remaining bytes -> -1
    refine fun (.intro hspz (.intro hmt5 (.intro hai23 hshort))) => ?_
    subst hspz
    have hsk0 : cbor_checked_start_key_if_needed_typed stk 0 pos = stk := by
      unfold cbor_checked_start_key_if_needed_typed; simp
    have hdh : cbor_checked_cbor_decode_head_into_typed buf pos endp det stk =
        cbor_checked_put_head5_typed stk 5 (aU8VecRefTyped buf pos % 32) 0 (aU8VecRefTyped buf pos % 32) (pos + 1) := by
      unfold cbor_checked_cbor_decode_head_into_typed
      simp only [hoob_dh, Bool.false_eq_true, reduceDIte, dite_true, dite_false, alien_fdiv_pos_eq _ 32 (by omega),
                 alien_fmod_pos_eq _ 32 (by omega), hmt5, hai23]
    have hp5 := put_head5_slots stk 5 (aU8VecRefTyped buf pos % 32) 0 (aU8VecRefTyped buf pos % 32) (pos + 1) (by omega)
    unfold cbor_checked_cbor_val_step_typed
    simp only [hoob_step, Bool.false_eq_true, show Not (aU8VecRefTyped buf pos = 255) by omega,
               show Not (items <= 0) by omega, reduceDIte, dite_true, dite_false, hsk0, hdh]
    generalize hs0 : cbor_checked_put_head5_typed stk 5 (aU8VecRefTyped buf pos % 32) 0
                       (aU8VecRefTyped buf pos % 32) (pos + 1) = s0
    rw [hs0] at hp5
    have hsl : 5 <= aI64VecLenTyped s0 := by rw [hp5.1]; omega
    rw [get_i64_ib s0 0 (by omega) (by omega), get_i64_ib s0 1 (by omega) (by omega),
        get_i64_ib s0 2 (by omega) (by omega), get_i64_ib s0 3 (by omega) (by omega),
        get_i64_ib s0 4 (by omega) (by omega),
        hp5.2.1, hp5.2.2.1, hp5.2.2.2.1, hp5.2.2.2.2.1, hp5.2.2.2.2.2.1]
    simp only [show Not (pos + 1 < 0) by omega, show Not ((5 : Int) = 0) by omega, show Not ((5 : Int) = 1) by omega,
               show Not ((5 : Int) = 2) by omega, show Not ((5 : Int) = 3) by omega, show Not ((5 : Int) = 4) by omega,
               show Not ((0 : Int) >= maxd) by omega, show Not (aU8VecRefTyped buf pos % 32 = 31) by omega,
               alien_fdiv_pos_eq _ 2 (by omega), Bool.or_self, Bool.false_eq_true, reduceDIte, dite_true, dite_false]
    rw [dite_eq_left_of_eq_true (eq_true (show (((decide ((0 : Int) > 0)) || (decide (aU8VecRefTyped buf pos % 32 < 0)))
      ||
          (decide (aU8VecRefTyped buf pos % 32 > (endp - (pos + 1)) / 2))) = true by
            simp only [Bool.or_eq_true, decide_eq_true_eq]; omega))]
    exact (put_step4_slot0 s0 (-1) pos 0 (items - 1) (by omega)).2.1
  . -- S6: 0xFF break on odd indefinite map (`kind = 7`) -> -4
    refine fun (.intro hsp1 (.intro h255 hk7)) => ?_
    unfold cbor_checked_cbor_val_step_typed
    simp only [hoob_step, Bool.false_eq_true, h255, reduceDIte, dite_true, dite_false]
    cases det
    . simp only [Bool.false_or, show decide (sp <= 0) = false by simp [show Not (sp <= 0) by omega],
                 Bool.false_eq_true, reduceDIte, dite_true, dite_false]
      rw [get_i64_ib stk (6 + (sp - 1) * 6) (by omega) (by omega),
          alien_fmod_pos_eq _ 16 (by omega), hk7,
          dite_eq_right_of_eq_false (eq_false (show Not (((decide ((7 : Int) = 4)) || (decide ((7 : Int) = 5))) = true)
            by decide))]
      exact (put_step4_slot0 stk (-4) pos sp items (by omega)).2.1
    . simp only [Bool.true_or, reduceDIte, dite_true, dite_false]
      exact (put_step4_slot0 stk (-4) pos sp items (by omega)).2.1

/-- Wrapper soundness for `cbor-stack-len`, `cbor-validate-with-stack`, `cbor-validate`, and `cbor-valid?`
    (seals H1 negative-bounds bypass, M1 `max-depth` overflow, and M2 empty-stack `0` return). -/
theorem cbor_wrapper_bounds_sound (buf stk : List Int) (off n maxd maxit : Int) (det exact : Bool) :
    ((1 <= maxd /\ maxd <= 128 -> cbor_checked_cbor_stack_len_typed maxd = 6 + maxd * 6) /\
     (maxd < 1 \/ maxd > 128 -> cbor_checked_cbor_stack_len_typed maxd = -1)) /\
    ((aI64VecLenTyped stk = 0 \/ maxd < 1 \/ maxd > 128 \/ aI64VecLenTyped stk < 6 + maxd * 6) ->
      cbor_checked_cbor_validate_with_stack_typed buf off n maxd maxit det exact stk = -1) /\
    ((maxd < 1 \/ maxd > 128) ->
      cbor_checked_cbor_validate_typed buf off n maxd maxit det exact = -1) /\
    ((off < 0 \/ n <= 0 \/ off > aU8VecLenTyped buf \/ n > aU8VecLenTyped buf - off) ->
      cbor_checked_cbor_valid_p_typed buf off n maxd maxit det = false) := by
  refine (.intro (.intro (fun h => ?_) (fun h => ?_)) (.intro (fun h => ?_) (.intro (fun h => ?_) (fun h => ?_))))
  . unfold cbor_checked_cbor_stack_len_typed
    rw [dite_eq_left_of_eq_true (eq_true (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega))]
  . unfold cbor_checked_cbor_stack_len_typed
    rw [dite_eq_right_of_eq_false (eq_false (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega))]
  . unfold cbor_checked_cbor_validate_with_stack_typed
    have hgd : (if _h : aI64VecLenTyped stk < 1 then true
                else if _h : maxd < 1 then true
                else if _h : maxd > 128 then true
                else decide (aI64VecLenTyped stk < cbor_checked_cbor_stack_len_typed maxd)) = true := by
      rcases h with h0 | h1 | h2 | h3
      . simp only [show aI64VecLenTyped stk < 1 by omega, reduceDIte, dite_true, dite_false]
      . by_cases hlt1 : aI64VecLenTyped stk < 1
        . simp only [hlt1, reduceDIte, dite_true, dite_false]
        . simp only [hlt1, h1, reduceDIte, dite_true, dite_false]
      . by_cases hlt1 : aI64VecLenTyped stk < 1
        . simp only [hlt1, reduceDIte, dite_true, dite_false]
        . by_cases hlt2 : maxd < 1
          . simp only [hlt1, hlt2, reduceDIte, dite_true, dite_false]
          . simp only [hlt1, hlt2, h2, reduceDIte, dite_true, dite_false]
      . by_cases hlt1 : aI64VecLenTyped stk < 1
        . simp only [hlt1, reduceDIte, dite_true, dite_false]
        . by_cases hlt2 : maxd < 1
          . simp only [hlt1, hlt2, reduceDIte, dite_true, dite_false]
          . by_cases hgt : maxd > 128
            . simp only [hlt1, hlt2, hgt, reduceDIte, dite_true, dite_false]
            . simp only [hlt1, hlt2, hgt, reduceDIte, dite_true, dite_false, decide_eq_true_eq]
              unfold cbor_checked_cbor_stack_len_typed
              rw [dite_eq_left_of_eq_true (eq_true (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega))]; omega
    rw [dite_eq_left_of_eq_true (eq_true hgd)]
  . unfold cbor_checked_cbor_validate_typed
    rw [dite_eq_right_of_eq_false (eq_false (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega))]
  . unfold cbor_checked_cbor_valid_p_typed
    rcases h with h1 | h2 | h3 | h4
    . simp only [show Not (off >= 0) by omega, reduceDIte, dite_true, dite_false]
    . by_cases h0 : off >= 0
      . simp only [h0, show Not (n > 0) by omega, reduceDIte, dite_true, dite_false]
      . simp only [h0, reduceDIte, dite_true, dite_false]
    . by_cases h0 : off >= 0
      . by_cases hn : n > 0
        . simp only [h0, hn, show Not (off <= aU8VecLenTyped buf) by omega, reduceDIte, dite_true, dite_false]
        . simp only [h0, hn, reduceDIte, dite_true, dite_false]
      . simp only [h0, reduceDIte, dite_true, dite_false]
    . by_cases h0 : off >= 0
      . by_cases hn : n > 0
        . by_cases ho : off <= aU8VecLenTyped buf
          . simp only [h0, hn, ho, show Not (n <= aU8VecLenTyped buf - off) by omega, reduceDIte, dite_true, dite_false]
          . simp only [h0, hn, ho, reduceDIte, dite_true, dite_false]
        . simp only [h0, hn, reduceDIte, dite_true, dite_false]
      . simp only [h0, reduceDIte, dite_true, dite_false]

/-! ## Section 6: Exact Signed-Zero Wire-Decoding, Structural Equivalence & End-to-End Validation -/

/-- Exact signed-zero wire-decoding classification:
    decoding `f9 00 00` yields flag `1` (`+0.0`), decoding `f9 80 00` yields flag `2` (`-0.0`),
    and decoding any other float16 (including `f9 80 01`) or non-float16 head yields `0`. -/
theorem cbor_head_sz_flag_exact (buf : List Int) (pos endp mt ai lo : Int)
    (hp : 0 <= pos) (hrem : pos + 3 <= endp) (he : endp <= aU8VecLenTyped buf) :
    (cbor_checked_cbor_head_sz_flag_typed mt ai lo =
      if mt = 7 /\ ai = 25 /\ lo = 0 then 1
      else if mt = 7 /\ ai = 25 /\ lo = 32768 then 2
      else 0) /\
    (aU8VecRefTyped buf pos = 249 /\ aU8VecRefTyped buf (pos + 1) = 0 /\ aU8VecRefTyped buf (pos + 2) = 0 ->
      match cbor_checked_cbor_decode_head_typed buf pos endp true with
      | CborCheckedCborheadres.cbor_checked_cborheadres dmt dai _ dlo dnext =>
        dmt = 7 /\ dai = 25 /\ dlo = 0 /\ dnext = pos + 3 /\
        cbor_checked_cbor_head_sz_flag_typed dmt dai dlo = 1) /\
    (aU8VecRefTyped buf pos = 249 /\ aU8VecRefTyped buf (pos + 1) = 128 /\ aU8VecRefTyped buf (pos + 2) = 0 ->
      match cbor_checked_cbor_decode_head_typed buf pos endp true with
      | CborCheckedCborheadres.cbor_checked_cborheadres dmt dai _ dlo dnext =>
        dmt = 7 /\ dai = 25 /\ dlo = 32768 /\ dnext = pos + 3 /\
        cbor_checked_cbor_head_sz_flag_typed dmt dai dlo = 2) /\
    (aU8VecRefTyped buf pos = 249 /\
      Not (aU8VecRefTyped buf (pos + 1) = 0 /\ aU8VecRefTyped buf (pos + 2) = 0) /\
      Not (aU8VecRefTyped buf (pos + 1) = 128 /\ aU8VecRefTyped buf (pos + 2) = 0) ->
      cbor_checked_cbor_head_sz_flag_typed 7 25 (cbor_checked_read_be16_typed buf (pos + 1)) = 0) := by
  have hoob : (((((decide (pos < 0)) || (decide (endp < 0))) || (decide (endp > aU8VecLenTyped buf))) ||
                (decide (pos >= endp))) || (decide (pos >= aU8VecLenTyped buf))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  refine (.intro ?_ (.intro ?_ (.intro ?_ ?_)))
  . unfold cbor_checked_cbor_head_sz_flag_typed
    by_cases h7 : mt = 7 /\ ai = 25
    . cases h7; rename_i eq0 eq1; subst eq0; subst eq1
      simp only [decide_true, Bool.and_self, reduceDIte, dite_true, dite_false, true_and]
      by_cases h0 : lo = 0
      . subst h0; simp
      . by_cases h8 : lo = 32768
        . subst h8; simp
        . simp [h0, h8]
    . have hf : (decide (mt = 7) && decide (ai = 25)) = false := by
        simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]
        by_cases hm : mt = 7
        . exact Or.inr (fun ha => h7 (.intro hm ha))
        . exact Or.inl hm
      rw [dite_eq_right_of_eq_false (eq_false (by rw [hf]; exact Bool.false_ne_true))]
      have h1 : Not (mt = 7 /\ ai = 25 /\ lo = 0) := fun h => h7 (.intro h.1 h.2.1)
      have h2 : Not (mt = 7 /\ ai = 25 /\ lo = 32768) := fun h => h7 (.intro h.1 h.2.1)
      simp [h1, h2]
  . refine fun (.intro hb0 (.intro hb1 hb2)) => ?_
    have hbe : cbor_checked_read_be16_typed buf (pos + 1) = 0 := by
      unfold cbor_checked_read_be16_typed
      rw [cbor_get_u8_eq buf (pos + 1) (by omega) (by omega),
          show pos + 1 + 1 = pos + 2 by omega,
          cbor_get_u8_eq buf (pos + 2) (by omega) (by omega), hb1, hb2]; omega
    unfold cbor_checked_cbor_decode_head_typed
    simp only [hoob, Bool.false_eq_true, reduceDIte, dite_true, dite_false, hb0, show (249 : Int).fdiv 32 = 7 by decide,
               show (249 : Int).fmod 32 = 25 by decide, show Not ((25 : Int) <= 23) by omega,
               show Not ((25 : Int) = 24) by omega, show Not (endp - pos < 3) by omega, hbe]
    have hfc : cbor_checked_cbor_float_canon_p_typed 25 0 0 = true := by decide
    simp only [hfc, decide_true, Bool.not_true, Bool.false_eq_true, Bool.and_false, Bool.false_and, reduceDIte,
      dite_true, dite_false]
    exact (.intro trivial (.intro trivial (.intro trivial (.intro trivial (by decide)))))
  . refine fun (.intro hb0 (.intro hb1 hb2)) => ?_
    have hbe : cbor_checked_read_be16_typed buf (pos + 1) = 32768 := by
      unfold cbor_checked_read_be16_typed
      rw [cbor_get_u8_eq buf (pos + 1) (by omega) (by omega),
          show pos + 1 + 1 = pos + 2 by omega,
          cbor_get_u8_eq buf (pos + 2) (by omega) (by omega), hb1, hb2]; omega
    unfold cbor_checked_cbor_decode_head_typed
    simp only [hoob, Bool.false_eq_true, reduceDIte, dite_true, dite_false, hb0, show (249 : Int).fdiv 32 = 7 by decide,
               show (249 : Int).fmod 32 = 25 by decide, show Not ((25 : Int) <= 23) by omega,
               show Not ((25 : Int) = 24) by omega, show Not (endp - pos < 3) by omega, hbe]
    have hfc : cbor_checked_cbor_float_canon_p_typed 25 0 32768 = true := by decide
    simp only [hfc, decide_true, Bool.not_true, Bool.false_eq_true, Bool.and_false, Bool.false_and, reduceDIte,
      dite_true, dite_false]
    exact (.intro trivial (.intro trivial (.intro trivial (.intro trivial (by decide)))))
  . refine fun (.intro _ (.intro hne0 hne8)) => ?_
    have hb1 := alien_u8Ref_bounds buf (pos + 1)
    have hb2 := alien_u8Ref_bounds buf (pos + 2)
    have hbe : cbor_checked_read_be16_typed buf (pos + 1) =
        aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2) := by
      unfold cbor_checked_read_be16_typed
      rw [cbor_get_u8_eq buf (pos + 1) (by omega) (by omega),
          show pos + 1 + 1 = pos + 2 by omega,
          cbor_get_u8_eq buf (pos + 2) (by omega) (by omega)]
    rw [hbe]
    unfold cbor_checked_cbor_head_sz_flag_typed
    simp only [decide_true, Bool.and_self, reduceDIte, dite_true, dite_false,
               show Not (aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2) = 0) by omega,
               show Not (aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2) = 32768) by omega]

private theorem sz_hash_f16_loop {buf hstk : List Int} {pos endp maxd bud h1 h2 : Int}
    (hp : 0 <= pos) (hrem : pos + 3 <= endp) (he : endp <= aU8VecLenTyped buf) (hmd : 0 <= maxd)
    (hbud : 1 <= bud) (hlen : 6 + (maxd + 1) * 6 <= aI64VecLenTyped hstk)
    (hstep : cbor_checked_sz_hash_step_typed buf pos endp 0 (maxd + 1) (bud - 1) (cbor_checked_put_i64_typed hstk 5 bud)
      =
      cbor_checked_put_i64_typed
        (cbor_checked_put_i64_typed
          (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed hstk 5 bud) 0 (pos + 3)) 1
            h1) 2 h2) 3 0) :
    let res := cbor_checked_cbor_sz_hash_item_typed buf pos endp maxd bud hstk
    aI64VecLenTyped res = aI64VecLenTyped hstk /\
    aI64VecRefTyped res 0 = pos + 3 /\
    aI64VecRefTyped res 1 = h1 /\
    aI64VecRefTyped res 2 = h2 /\
    aI64VecRefTyped res 4 = 1 /\
    aI64VecRefTyped res 5 = bud - 1 := by
  have hoob : (((((decide (pos < 0)) || (decide (endp < 0))) || (decide (pos >= endp))) ||
                (decide (endp > aU8VecLenTyped buf))) || (decide (maxd < 0)) ||
               (decide (aI64VecLenTyped hstk < 6 + (maxd + 1) * 6))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  let hs1 := cbor_checked_put_i64_typed
    (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed
      (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed hstk 5 bud) 0 (pos + 3)) 1 h1) 2 h2) 3 0
  have hlen4 : aI64VecLenTyped hs1 = aI64VecLenTyped hstk := by simp only [hs1, cbor_put_i64_len]
  have hs1_r3 : aI64VecRefTyped hs1 3 = 0 := by
    simp (disch := (try simp only [cbor_put_i64_len]); omega) only [hs1, put_i64_ref_same]
  have hs1_r5 : aI64VecRefTyped hs1 5 = bud := by
    simp (disch := (try simp only [cbor_put_i64_len]); omega) only [hs1, put_i64_ref_same, put_i64_ref_ne]
  have hres : cbor_checked_cbor_sz_hash_item_typed buf pos endp maxd bud hstk =
      cbor_checked_put_i64_typed (cbor_checked_put_i64_typed hs1 4 1) 5 (bud - 1) := by
    unfold cbor_checked_cbor_sz_hash_item_typed
    simp only [show Not (bud <= 0) by omega, hoob, Bool.false_eq_true, reduceDIte, dite_true, dite_false]
    rw [cbor_checked_sz_hash_loop_typed]
    simp only [show Not (bud <= 0) by omega, show Not (endp - pos <= 0) by omega,
               show Not ((0 : Int) > 0) by omega, Bool.false_eq_true,
               reduceDIte, dite_true, dite_false, hstep]
    rw [get_i64_ib hs1 0 (by omega) (by rw [hlen4]; omega),
        get_i64_ib hs1 3 (by omega) (by rw [hlen4]; omega),
        get_i64_ib hs1 5 (by omega) (by rw [hlen4]; omega),
        hs1_r3, hs1_r5]
    simp only [show Not (bud < bud - 1) by omega, show (0 : Int) <= 0 by omega,
               show (0 + 1 : Int) = 1 by decide, decide_true, Bool.or_true, reduceDIte, dite_true, dite_false]
    rfl
  rw [hres]
  simp (disch := (try simp only [cbor_put_i64_len]); omega) only
    [hs1, cbor_put_i64_len, put_i64_ref_same, put_i64_ref_ne, and_self]

private theorem sz_hash_f16_lo {buf : List Int} {pos b1 b2 : Int}
    (hp : 0 <= pos) (hrem : pos + 3 <= aU8VecLenTyped buf)
    (hb1 : aU8VecRefTyped buf (pos + 1) = b1) (hb2 : aU8VecRefTyped buf (pos + 2) = b2) :
    cbor_checked_cbor_canon_lo_typed buf pos 25 = b1 * 256 + b2 := by
  unfold cbor_checked_cbor_canon_lo_typed cbor_checked_read_be16_typed
  simp only [show Not ((25 : Int) <= 23) by omega, show Not ((25 : Int) = 24) by omega, reduceDIte, dite_true,
    dite_false]
  rw [cbor_get_u8_eq buf (pos + 1) (by omega) (by omega),
      show pos + 1 + 1 = pos + 2 by omega,
      cbor_get_u8_eq buf (pos + 2) (by omega) (by omega), hb1, hb2]

private theorem fx_and_mask60_add_comm (a b c : Int) :
    aFxAndInt (aFxAddInt (aFxAndInt (aFxAddInt a b) 1152921504606846975) c) 1152921504606846975 =
    aFxAndInt (aFxAddInt (aFxAndInt (aFxAddInt a c) 1152921504606846975) b) 1152921504606846975 := by
  have heq_mod : forall x m : Int, Int.emod x m = x % m := fun _ _ => rfl
  have hmod_and : forall x : Int, aFxAndInt x 1152921504606846975 = x % 1152921504606846976 := by
    intro x
    unfold aFxAndInt aFxWrap aFxModVal aFxHalf; dsimp only
    simp only [heq_mod]
    have hnn : 0 <= x % 2305843009213693952 := Int.emod_nonneg x (by omega)
    have hlt : x % 2305843009213693952 < 2305843009213693952 := Int.emod_lt_of_pos x (by omega)
    have hmask : (1152921504606846975 : Int) % 2305843009213693952 = 1152921504606846975 := by decide
    rw [hmask]
    have hnat : (x % 2305843009213693952).toNat &&& (1152921504606846975 : Int).toNat =
                (x % 2305843009213693952).toNat % 1152921504606846976 := by
      have hm : (1152921504606846975 : Int).toNat = 2 ^ 60 - 1 := by decide
      have hm2 : (1152921504606846976 : Nat) = 2 ^ 60 := by decide
      rw [hm, hm2, Nat.and_two_pow_sub_one_eq_mod]
    rw [hnat]
    have heq1 : Int.ofNat ((x % 2305843009213693952).toNat % 1152921504606846976) =
                (x % 2305843009213693952) % 1152921504606846976 := by
      change (((x % 2305843009213693952).toNat % 1152921504606846976 : Nat) : Int) = _
      omega
    rw [heq1]
    have hmod2 : (x % 2305843009213693952) % 1152921504606846976 = x % 1152921504606846976 := by
      have hdvd : Dvd.dvd ((1152921504606846976 : Int)) 2305843009213693952 := (.intro 2 (by omega))
      exact Int.emod_emod_of_dvd x hdvd
    rw [hmod2]
    have h0 : 0 <= x % 1152921504606846976 := Int.emod_nonneg x (by omega)
    have h1 : x % 1152921504606846976 < 1152921504606846976 := Int.emod_lt_of_pos x (by omega)
    have hem : (x % 1152921504606846976) % 2305843009213693952 = x % 1152921504606846976 :=
      Int.emod_eq_of_lt h0 (by omega)
    rw [hem]; simp only [show Not (x % 1152921504606846976 >= 1152921504606846976) by omega, reduceIte, ite_true,
      ite_false]
  have hwrap_mod : forall x : Int, aFxWrap x % 1152921504606846976 = x % 1152921504606846976 := by
    intro x
    unfold aFxWrap aFxModVal aFxHalf; dsimp only; simp only [heq_mod]
    have hdvd : Dvd.dvd ((1152921504606846976 : Int)) 2305843009213693952 := (.intro 2 (by omega))
    by_cases hge : x % 2305843009213693952 >= 1152921504606846976
    . simp only [hge, reduceIte, ite_true, ite_false]
      rw [Int.sub_emod, Int.emod_emod_of_dvd x hdvd,
          show (2305843009213693952 : Int) % 1152921504606846976 = 0 by decide, Int.sub_zero,
          Int.emod_emod]
    . simp only [hge, reduceIte, ite_true, ite_false]; exact Int.emod_emod_of_dvd x hdvd
  have hadd_mod : forall x y : Int, aFxAddInt x y % 1152921504606846976 = (x + y) % 1152921504606846976 := by
    intro x y; unfold aFxAddInt
    rw [hwrap_mod, Int.add_emod, hwrap_mod, hwrap_mod, <- Int.add_emod]
  rw [hmod_and, hadd_mod, hmod_and, hadd_mod, hmod_and, hadd_mod, hmod_and, hadd_mod]
  have hred : forall x y : Int, (x % 1152921504606846976 + y) % 1152921504606846976 =
                           (x + y) % 1152921504606846976 := by
    intro x y; rw [Int.add_emod, Int.emod_emod, <- Int.add_emod]
  rw [hred, hred, show a + b + c = a + c + b by omega]

private theorem fx_xor_comm_step (a b c : Int) :
    aFxXorInt (aFxXorInt a b) c = aFxXorInt (aFxXorInt a c) b := by
  have heq_mod : forall x m : Int, Int.emod x m = x % m := fun _ _ => rfl
  have hmod_wrap : forall x : Int, aFxWrap x % aFxModVal = x % aFxModVal := by
    intro x; unfold aFxWrap aFxModVal aFxHalf; dsimp only; simp only [heq_mod]
    by_cases hge : x % 2305843009213693952 >= 1152921504606846976
    . simp only [hge, reduceIte, ite_true, ite_false]; rw [Int.sub_emod, Int.emod_self, Int.sub_zero, Int.emod_emod,
        Int.emod_emod]
    . simp only [hge, reduceIte, ite_true, ite_false]; exact Int.emod_emod _ _
  unfold aFxXorInt
  simp only [heq_mod]
  rw [hmod_wrap, hmod_wrap]
  have hlt_xor : forall u v : Nat, u < 2305843009213693952 -> v < 2305843009213693952 ->
      (u ^^^ v) < 2305843009213693952 := by
    intro u v hu hv
    have hm : (2305843009213693952 : Nat) = 2 ^ 61 := by decide
    rw [hm] at hu hv
    rw [hm]
    exact Nat.xor_lt_two_pow hu hv
  have hu_lt : forall x : Int, (x % aFxModVal).toNat < 2305843009213693952 := by
    intro x; unfold aFxModVal; omega
  have hx_id : forall u : Nat, u < 2305843009213693952 -> (Int.ofNat u % aFxModVal).toNat = u := by
    intro u hu
    have hem : Int.ofNat u % aFxModVal = Int.ofNat u := by
      change (u : Int) % 2305843009213693952 = (u : Int); omega
    rw [hem]; rfl
  rw [hx_id _ (hlt_xor _ _ (hu_lt a) (hu_lt b)),
      hx_id _ (hlt_xor _ _ (hu_lt a) (hu_lt c)),
      Nat.xor_assoc, Nat.xor_comm (b % aFxModVal).toNat (c % aFxModVal).toNat, <- Nat.xor_assoc]

/-- Signed-zero hash normalization, universal nested-map commutativity, and global work-budget fail-closed guard:
    1. For any buffer and offsets with positive budget, `f9 00 00` (`+0.0`) and `f9 80 00` (`-0.0`)
       produce the exact same 120-bit canonical fingerprint `(h1, h2)` and item count `1` under `cbor-sz-hash-item`.
    2. For ANY accumulator and ANY two map entries `(k1, v1)` and `(k2, v2)`, `sz-map-acc1` and
       `sz-map-acc2` are universally entry-order commutative (guaranteeing reordered nested maps
       yield identical 120-bit hashes).
    3. `cbor-sz-hash-item`, `cbor-items-sz-eq-iter?`, and `cbor-map-check-sz-dups` all fail closed with `-2`
       whenever global work budget `budget <= 0`. -/
theorem cbor_sz_hash_signed_zero_invariant (buf hstk : List Int)
    (p1 p2 end1 end2 maxd budget acc1 acc2 k1a k1b v1a v1b k2a k2b v2a v2b : Int) :
    (0 <= p1 /\ p1 + 3 <= end1 /\ end1 <= aU8VecLenTyped buf /\
     0 <= p2 /\ p2 + 3 <= end2 /\ end2 <= aU8VecLenTyped buf /\
     0 <= maxd /\ 1 <= budget /\ 6 + (maxd + 1) * 6 <= aI64VecLenTyped hstk /\
     aU8VecRefTyped buf p1 = 249 /\ aU8VecRefTyped buf (p1 + 1) = 0 /\ aU8VecRefTyped buf (p1 + 2) = 0 /\
     aU8VecRefTyped buf p2 = 249 /\ aU8VecRefTyped buf (p2 + 1) = 128 /\ aU8VecRefTyped buf (p2 + 2) = 0 ->
      let r1 := cbor_checked_cbor_sz_hash_item_typed buf p1 end1 maxd budget hstk
      let r2 := cbor_checked_cbor_sz_hash_item_typed buf p2 end2 maxd budget hstk
      aI64VecRefTyped r1 0 = p1 + 3 /\ aI64VecRefTyped r2 0 = p2 + 3 /\
      aI64VecRefTyped r1 1 = aI64VecRefTyped r2 1 /\
      aI64VecRefTyped r1 2 = aI64VecRefTyped r2 2 /\
      aI64VecRefTyped r1 4 = 1 /\ aI64VecRefTyped r2 4 = 1) /\
    (cbor_checked_sz_map_acc1_typed (cbor_checked_sz_map_acc1_typed acc1 k1a k1b v1a v1b) k2a k2b v2a v2b =
     cbor_checked_sz_map_acc1_typed (cbor_checked_sz_map_acc1_typed acc1 k2a k2b v2a v2b) k1a k1b v1a v1b /\
     cbor_checked_sz_map_acc2_typed (cbor_checked_sz_map_acc2_typed acc2 k1a k1b v1a v1b) k2a k2b v2a v2b =
     cbor_checked_sz_map_acc2_typed (cbor_checked_sz_map_acc2_typed acc2 k2a k2b v2a v2b) k1a k1b v1a v1b) /\
    (budget <= 0 ->
      cbor_checked_cbor_items_sz_eq_iter_p_typed buf p1 end1 p2 end2 1 maxd budget = -2 /\
      cbor_checked_cbor_map_check_sz_dups_typed buf p1 end1 2 maxd budget = -2 /\
      (6 <= aI64VecLenTyped hstk ->
        aI64VecRefTyped (cbor_checked_cbor_sz_hash_item_typed buf p1 end1 maxd budget hstk) 0 = -2)) := by
  refine (.intro ?_ (.intro (.intro ?_ ?_) ?_))
  . refine fun (.intro hp1 (.intro hr1 (.intro he1 (.intro hp2 (.intro hr2 (.intro he2 (.intro hmd (.intro hbud
      (.intro hlen (.intro ha0 (.intro ha1 (.intro ha2 (.intro hb0 (.intro hb1 hb2)))))))))))))) => ?_
    have hstep_pos : cbor_checked_sz_hash_step_typed buf p1 end1 0 (maxd + 1) (budget - 1) (cbor_checked_put_i64_typed
      hstk 5 budget) =
        cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed
          (cbor_checked_put_i64_typed hstk 5 budget) 0 (p1 + 3)) 1 (cbor_checked_sz_head_h1_typed 7 25 0 0)) 2
          (cbor_checked_sz_head_h2_typed 7 25 0 0)) 3 0 := by
      unfold cbor_checked_sz_hash_step_typed
      have hok : (((decide (p1 < 0)) || (decide (p1 >= end1))) || (decide (p1 >= aU8VecLenTyped buf))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [show Not ((0 : Int) < 0) by omega, hok, Bool.false_eq_true, ha0,
                 show (249 : Int).fdiv 32 = 7 by decide, show (249 : Int).fmod 32 = 25 by decide,
                 show Not ((25 : Int) <= 23) by omega,
                 show cbor_checked_cbor_canon_head_width_typed 25 = 3 by decide,
                 show Not ((3 : Int) <= 0) by omega, show Not (end1 - p1 < 3) by omega,
                 show Not ((25 : Int) = 27) by omega, sz_hash_f16_lo hp1 (by omega) ha1 ha2,
                 show (0 : Int) * 256 + 0 = 0 by decide, show Not ((0 : Int) = 32768) by omega,
                 decide_true, decide_false, Bool.or_false, Bool.false_or, Bool.or_true,
                 Bool.true_and, Bool.and_false, Bool.false_eq_true, reduceDIte, dite_true, dite_false]
      rw [cbor_checked_sz_hash_complete_typed]; simp
    have hstep_neg : cbor_checked_sz_hash_step_typed buf p2 end2 0 (maxd + 1) (budget - 1) (cbor_checked_put_i64_typed
      hstk 5 budget) =
        cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed
          (cbor_checked_put_i64_typed hstk 5 budget) 0 (p2 + 3)) 1 (cbor_checked_sz_head_h1_typed 7 25 0 0)) 2
          (cbor_checked_sz_head_h2_typed 7 25 0 0)) 3 0 := by
      unfold cbor_checked_sz_hash_step_typed
      have hok : (((decide (p2 < 0)) || (decide (p2 >= end2))) || (decide (p2 >= aU8VecLenTyped buf))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [show Not ((0 : Int) < 0) by omega, hok, Bool.false_eq_true, hb0,
                 show (249 : Int).fdiv 32 = 7 by decide, show (249 : Int).fmod 32 = 25 by decide,
                 show Not ((25 : Int) <= 23) by omega,
                 show cbor_checked_cbor_canon_head_width_typed 25 = 3 by decide,
                 show Not ((3 : Int) <= 0) by omega, show Not (end2 - p2 < 3) by omega,
                 show Not ((25 : Int) = 27) by omega, sz_hash_f16_lo hp2 (by omega) hb1 hb2,
                 show (128 : Int) * 256 + 0 = 32768 by decide,
                 decide_true, decide_false, Bool.or_false, Bool.false_or, Bool.or_true,
                 Bool.true_and, Bool.and_self, reduceDIte, dite_true, dite_false]
      rw [cbor_checked_sz_hash_complete_typed]; simp
    have h1 := @sz_hash_f16_loop buf hstk p1 end1 maxd budget (cbor_checked_sz_head_h1_typed 7 25 0 0)
      (cbor_checked_sz_head_h2_typed 7 25 0 0) hp1 hr1 he1 hmd hbud hlen hstep_pos
    have h2 := @sz_hash_f16_loop buf hstk p2 end2 maxd budget (cbor_checked_sz_head_h1_typed 7 25 0 0)
      (cbor_checked_sz_head_h2_typed 7 25 0 0) hp2 hr2 he2 hmd hbud hlen hstep_neg
    dsimp only at h1 h2; dsimp only
    rw [h1.2.1, h2.2.1, h1.2.2.1, h2.2.2.1, h1.2.2.2.1, h2.2.2.2.1, h1.2.2.2.2.1, h2.2.2.2.2.1]
    exact (.intro rfl (.intro rfl (.intro rfl (.intro rfl (.intro rfl rfl)))))
  . unfold cbor_checked_sz_map_acc1_typed; exact fx_and_mask60_add_comm _ _ _
  . unfold cbor_checked_sz_map_acc2_typed; exact fx_xor_comm_step _ _ _
  . intro hb
    refine (.intro ?_ (.intro ?_ ?_))
    . unfold cbor_checked_cbor_items_sz_eq_iter_p_typed; simp only [hb, reduceDIte, dite_true, dite_false]
    . unfold cbor_checked_cbor_map_check_sz_dups_typed; simp only [hb, reduceDIte, dite_true, dite_false]
    . intro hlen
      unfold cbor_checked_cbor_sz_hash_item_typed; simp only [hb, reduceDIte, dite_true, dite_false]
      have hl1 : aI64VecLenTyped (cbor_checked_put_i64_typed hstk 0 (-2)) = aI64VecLenTyped hstk := cbor_put_i64_len _ _
        _
      rw [cbor_put_i64_eq _ 5 0 (by omega) (by rw [hl1]; omega),
          alien_i64Ref_set_ne _ 5 0 0 (by omega) (by omega) (by omega),
          cbor_put_i64_eq hstk 0 (-2) (by omega) (by omega),
          alien_i64Ref_set_same hstk 0 (-2) (by omega) (by omega)]

private theorem items_sz_eq_pos_neg_zero (buf : List Int) (p1 p2 maxd : Int)
    (hmd : 0 <= maxd) (hp1 : 0 <= p1) (he1 : p1 + 3 <= aU8VecLenTyped buf)
    (hp2 : 0 <= p2) (he2 : p2 + 3 <= aU8VecLenTyped buf)
    (ha0 : aU8VecRefTyped buf p1 = 249) (ha1 : aU8VecRefTyped buf (p1 + 1) = 0) (ha2 : aU8VecRefTyped buf (p1 + 2) = 0)
    (hb0 : aU8VecRefTyped buf p2 = 249) (hb1 : aU8VecRefTyped buf (p2 + 1) = 128) (hb2 : aU8VecRefTyped buf (p2 + 2) =
      0) :
    cbor_checked_cbor_items_sz_eq_p_typed buf p1 (p1 + 3) p2 (p2 + 3) maxd = true := by
  have hcnt : cbor_checked_cbor_count_items_typed buf p1 (p1 + 3) = 1 := by
    unfold cbor_checked_cbor_count_items_typed
    have hok : (((decide (p1 < 0)) || (decide (p1 + 3 < 0))) || (decide (p1 >= p1 + 3)) ||
                (decide (p1 + 3 > aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hok, Bool.false_eq_true, reduceDIte, dite_true, dite_false]
    rw [cbor_checked_cbor_count_items_loop_typed]
    have hsp : cbor_checked_cbor_skip_step_pos_typed buf p1 (p1 + 3) = p1 + 3 := by
      unfold cbor_checked_cbor_skip_step_pos_typed
      have hok2 : (((decide (p1 < 0)) || (decide (p1 >= p1 + 3))) || (decide (p1 >= aU8VecLenTyped buf))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hok2, Bool.false_eq_true, ha0, show (249 : Int).fdiv 32 = 7 by decide,
                 show (249 : Int).fmod 32 = 25 by decide,
                 show cbor_checked_cbor_canon_head_width_typed 25 = 3 by decide,
                 show Not ((3 : Int) <= 0) by omega, show Not (p1 + 3 - p1 < 3) by omega,
                 decide_true, decide_false, Bool.or_false, Bool.false_or, Bool.or_true, reduceDIte, dite_true,
                   dite_false]
    have hsn : cbor_checked_cbor_skip_step_need_typed buf p1 1 = 0 := by
      unfold cbor_checked_cbor_skip_step_need_typed
      rw [cbor_get_u8_eq buf p1 hp1 (by omega), ha0]
      simp only [show (249 : Int).fdiv 32 = 7 by decide, show (249 : Int).fmod 32 = 25 by decide,
                 show Not ((7 : Int) = 4) by decide, show Not ((7 : Int) = 5) by decide,
                 show Not ((7 : Int) = 6) by decide, reduceDIte, dite_true, dite_false]; omega
    simp only [show Not ((1 : Int) <= 0) by omega, show Not (p1 + 3 - p1 <= 0) by omega,
               hsp, show Not (p1 + 3 < 0) by omega, hsn, reduceDIte, dite_true, dite_false]
    rw [cbor_checked_cbor_count_items_loop_typed]; simp
  have hcls : cbor_checked_cbor_sz_classify_typed buf p1 (p1 + 3) p2 (p2 + 3) = 1 := by
    unfold cbor_checked_cbor_sz_classify_typed
    have hok : (((((((decide (p1 < 0)) || (decide (p1 + 3 <= p1))) || (decide (p1 + 3 > aU8VecLenTyped buf))) ||
                    (decide (p2 < 0))) || (decide (p2 + 3 <= p2))) || (decide (p2 + 3 > aU8VecLenTyped buf))) ||
                (!(decide (p1 + 3 - p1 = p2 + 3 - p2)))) = false := by
      simp only [Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not, decide_eq_true_eq]; omega
    rw [dite_eq_right_of_eq_false (eq_false (by rw [hok]; exact Bool.false_ne_true))]
    have hbe1 : cbor_checked_read_be16_typed buf (p1 + 1) = 0 := by
      unfold cbor_checked_read_be16_typed
      rw [cbor_get_u8_eq buf (p1 + 1) (by omega) (by omega),
          show p1 + 1 + 1 = p1 + 2 by omega,
          cbor_get_u8_eq buf (p1 + 2) (by omega) (by omega), ha1, ha2]; omega
    have hbe2 : cbor_checked_read_be16_typed buf (p2 + 1) = 32768 := by
      unfold cbor_checked_read_be16_typed
      rw [cbor_get_u8_eq buf (p2 + 1) (by omega) (by omega),
          show p2 + 1 + 1 = p2 + 2 by omega,
          cbor_get_u8_eq buf (p2 + 2) (by omega) (by omega), hb1, hb2]; omega
    simp only [cbor_get_u8_eq buf p1 hp1 (by omega), cbor_get_u8_eq buf p2 hp2 (by omega),
               ha0, hb0, show (249 : Int).fdiv 32 = 7 by decide, show (249 : Int).fmod 32 = 25 by decide,
               hbe1, hbe2, show p1 + 3 - p1 = 3 by omega,
               show cbor_checked_cbor_head_sz_flag_typed 7 25 0 = 1 by decide,
               show cbor_checked_cbor_head_sz_flag_typed 7 25 32768 = 2 by decide,
               decide_true, Bool.not_true, Bool.false_eq_true, reduceDIte, dite_true, dite_false]
    by_cases hbeq : cbor_checked_cbor_bytes_eq_p_typed buf p1 p2 3 = true
    . simp only [hbeq, reduceDIte, dite_true, dite_false]
    . simp only [hbeq, reduceDIte, dite_true, dite_false]; decide
  have hcost : cbor_checked_sz_leaf_cost_typed buf p1 (p1 + 3) p2 (p2 + 3) = 1 := by
    unfold cbor_checked_sz_leaf_cost_typed; simp [show p1 + 3 - p1 <= 9 by omega]
  unfold cbor_checked_cbor_items_sz_eq_p_typed cbor_checked_cbor_items_sz_eq_iter_p_typed
    cbor_checked_cbor_items_sz_eq_bud_typed
  simp only [show Not (maxd < 0) by omega, show Not (p1 + 3 < p1) by omega, hcnt,
             show Not ((1 : Int) <= 0) by omega, show Not ((p1 + 3 - p1) * 16 + 128 <= 0) by omega,
             hcls, hcost, show Not ((1 : Int) = 0) by omega,
             show Not ((p1 + 3 - p1) * 16 + 128 < 1) by omega,
             decide_false, Bool.or_self, Bool.false_eq_true, reduceDIte, dite_true, dite_false, decide_true]

/-- Soundness of exact iterative signed-zero structural equivalence `cbor-items-sz-eq?`:
    distinct byte lengths and distinct major types are always unequal, `f9 00 00` (`+0.0`) and
    `f9 80 00` (`-0.0`) are equivalent, `f9 00 00` and `f9 80 01` are unequal, and distinct
    structured keys (`[+0.0]` vs `-0.0`, `[+0.0]` vs `[-0.0]`) are classified accurately. -/
theorem cbor_items_sz_eq_sound (buf : List Int) (p1 e1 p2 e2 maxd : Int) :
    -- 1. Distinct byte lengths are never sz-equivalent
    (Ne (e1 - p1) (e2 - p2) -> cbor_checked_cbor_items_sz_eq_p_typed buf p1 e1 p2 e2 maxd = false) /\
    -- 2. Distinct major types on equal-length valid spans are never sz-equivalent
    (0 <= p1 /\ p1 < e1 /\ e1 <= aU8VecLenTyped buf /\ 0 <= p2 /\ p2 < e2 /\ e2 <= aU8VecLenTyped buf /\
      e1 - p1 = e2 - p2 /\ Ne (aU8VecRefTyped buf p1 / 32) (aU8VecRefTyped buf p2 / 32) ->
      cbor_checked_cbor_items_sz_eq_p_typed buf p1 e1 p2 e2 maxd = false) /\
    -- 3. Any canonical +0.0 (`f9 00 00`) and -0.0 (`f9 80 00`) spans in any buffer are sz-equivalent
    (0 <= maxd /\ 0 <= p1 /\ p1 + 3 <= aU8VecLenTyped buf /\ 0 <= p2 /\ p2 + 3 <= aU8VecLenTyped buf /\
      aU8VecRefTyped buf p1 = 249 /\ aU8VecRefTyped buf (p1 + 1) = 0 /\ aU8VecRefTyped buf (p1 + 2) = 0 /\
      aU8VecRefTyped buf p2 = 249 /\ aU8VecRefTyped buf (p2 + 1) = 128 /\ aU8VecRefTyped buf (p2 + 2) = 0 ->
      cbor_checked_cbor_items_sz_eq_p_typed buf p1 (p1 + 3) p2 (p2 + 3) maxd = true) /\
    -- 4. Concrete wire pairs: +0.0 == -0.0, +0.0 != f98001, [+0.0] != -0.0, [+0.0] == [-0.0]
    (cbor_checked_cbor_items_sz_eq_p_typed [249, 0, 0, 249, 128, 0] 0 3 3 6 8 = true /\
     cbor_checked_cbor_items_sz_eq_p_typed [249, 0, 0, 249, 128, 1] 0 3 3 6 8 = false /\
     cbor_checked_cbor_items_sz_eq_p_typed [129, 249, 0, 0, 249, 128, 0] 0 4 4 7 8 = false /\
     cbor_checked_cbor_items_sz_eq_p_typed [129, 249, 0, 0, 129, 249, 128, 0] 0 4 4 8 8 = true) := by
  have h1_all : forall (buf : List Int) (p1 e1 p2 e2 maxd : Int),
      Ne (e1 - p1) (e2 - p2) -> cbor_checked_cbor_items_sz_eq_p_typed buf p1 e1 p2 e2 maxd = false := by
    intro buf p1 e1 p2 e2 maxd hne
    unfold cbor_checked_cbor_items_sz_eq_p_typed
    by_cases hmd : maxd < 0
    . simp only [hmd, reduceDIte, dite_true, dite_false]
    . by_cases hlt : e1 < p1
      . simp only [hmd, hlt, reduceDIte, dite_true, dite_false]
      . simp only [hmd, hlt, reduceDIte, dite_true, dite_false]
        by_cases hcnt : cbor_checked_cbor_count_items_typed buf p1 e1 <= 0
        . simp only [hcnt, reduceDIte, dite_true, dite_false]
        . simp only [hcnt, reduceDIte, dite_true, dite_false]
          have hcls : cbor_checked_cbor_sz_classify_typed buf p1 e1 p2 e2 = 0 := by
            unfold cbor_checked_cbor_sz_classify_typed
            have hbad : (((((((decide (p1 < 0)) || (decide (e1 <= p1))) || (decide (e1 > aU8VecLenTyped buf))) ||
                             (decide (p2 < 0))) || (decide (e2 <= p2))) || (decide (e2 > aU8VecLenTyped buf))) ||
                         (!(decide (e1 - p1 = e2 - p2)))) = true := by
              simp only [Bool.or_eq_true, alien_not_bang_eq_true, decide_eq_false_iff_not]; exact Or.inr hne
            rw [dite_eq_left_of_eq_true (eq_true hbad)]
          have hcost : cbor_checked_sz_leaf_cost_typed buf p1 e1 p2 e2 = 1 := by
            unfold cbor_checked_sz_leaf_cost_typed
            by_cases h9 : e1 - p1 <= 9
            . simp only [h9, reduceDIte, dite_true, dite_false]
            . simp only [h9, show (!decide (e1 - p1 = e2 - p2)) = true by
                simp only [alien_not_bang_eq_true, decide_eq_false_iff_not]; exact hne, reduceDIte, dite_true,
                  dite_false]
          unfold cbor_checked_cbor_items_sz_eq_iter_p_typed cbor_checked_cbor_items_sz_eq_bud_typed
          simp only [show Not ((e1 - p1) * 16 + 128 <= 0) by omega, hmd, hlt, hcls, hcost,
                     show Not ((e1 - p1) * 16 + 128 < 1) by omega,
                     show Not ((e1 - p1) * 16 + 128 - 1 = -1) by omega,
                     show Not ((e1 - p1) * 16 + 128 - 1 < 0) by omega,
                     decide_false, Bool.or_self, Bool.false_eq_true, reduceDIte, dite_true, dite_false]
          decide
  have h1 := h1_all buf p1 e1 p2 e2 maxd
  have h2 : 0 <= p1 /\ p1 < e1 /\ e1 <= aU8VecLenTyped buf /\ 0 <= p2 /\ p2 < e2 /\ e2 <= aU8VecLenTyped buf /\
      e1 - p1 = e2 - p2 /\ Ne (aU8VecRefTyped buf p1 / 32) (aU8VecRefTyped buf p2 / 32) ->
      cbor_checked_cbor_items_sz_eq_p_typed buf p1 e1 p2 e2 maxd = false := by
    refine fun (.intro hp1 (.intro hpe1 (.intro he1 (.intro hp2 (.intro hpe2 (.intro he2 (.intro hlen hmtne))))))) => ?_
    unfold cbor_checked_cbor_items_sz_eq_p_typed
    by_cases hmd : maxd < 0
    . simp only [hmd, reduceDIte, dite_true, dite_false]
    . simp only [hmd, show Not (e1 < p1) by omega, reduceDIte, dite_true, dite_false]
      by_cases hcnt : cbor_checked_cbor_count_items_typed buf p1 e1 <= 0
      . simp only [hcnt, reduceDIte, dite_true, dite_false]
      . simp only [hcnt, reduceDIte, dite_true, dite_false]
        have hbne : Ne (aU8VecRefTyped buf p1) (aU8VecRefTyped buf p2) := fun h => hmtne (by rw [h])
        have hcls : cbor_checked_cbor_sz_classify_typed buf p1 e1 p2 e2 = 0 := by
          unfold cbor_checked_cbor_sz_classify_typed
          have hok : (((((((decide (p1 < 0)) || (decide (e1 <= p1))) || (decide (e1 > aU8VecLenTyped buf))) ||
                          (decide (p2 < 0))) || (decide (e2 <= p2))) || (decide (e2 > aU8VecLenTyped buf))) ||
                      (!(decide (e1 - p1 = e2 - p2)))) = false := by
            simp only [Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not, decide_eq_true_eq]
            exact (.intro (.intro (.intro (.intro (.intro (.intro (by omega) (by omega)) (by omega)) (by omega))
              (by omega)) (by omega)) hlen)
          rw [dite_eq_right_of_eq_false (eq_false (by rw [hok]; exact Bool.false_ne_true))]
          simp only [cbor_get_u8_eq buf p1 hp1 (by omega), cbor_get_u8_eq buf p2 hp2 (by omega),
                     alien_fdiv_pos_eq _ 32 (by omega),
                     show (!decide (aU8VecRefTyped buf p1 / 32 = aU8VecRefTyped buf p2 / 32)) = true by
                       simp only [alien_not_bang_eq_true, decide_eq_false_iff_not]; exact hmtne,
                     reduceDIte, dite_true, dite_false]
        have hcost : cbor_checked_sz_leaf_cost_typed buf p1 e1 p2 e2 = 1 := by
          unfold cbor_checked_sz_leaf_cost_typed
          by_cases h9 : e1 - p1 <= 9
          . simp only [h9, reduceDIte, dite_true, dite_false]
          . simp only [h9, show decide (e1 - p1 = e2 - p2) = true from decide_eq_true hlen,
                       Bool.not_true, Bool.false_eq_true,
                       cbor_get_u8_eq buf p1 hp1 (by omega), cbor_get_u8_eq buf p2 hp2 (by omega),
                       show (!decide (aU8VecRefTyped buf p1 = aU8VecRefTyped buf p2)) = true by
                         simp only [alien_not_bang_eq_true, decide_eq_false_iff_not]; exact hbne,
                       reduceDIte, dite_true, dite_false]
        unfold cbor_checked_cbor_items_sz_eq_iter_p_typed cbor_checked_cbor_items_sz_eq_bud_typed
        simp only [show Not ((e1 - p1) * 16 + 128 <= 0) by omega, hmd, show Not (e1 < p1) by omega,
                   hcls, hcost, show Not ((e1 - p1) * 16 + 128 < 1) by omega,
                   show Not ((e1 - p1) * 16 + 128 - 1 = -1) by omega,
                   show Not ((e1 - p1) * 16 + 128 - 1 < 0) by omega,
                   decide_false, Bool.or_self, Bool.false_eq_true, reduceDIte, dite_true, dite_false]
        decide
  have h3 : 0 <= maxd /\ 0 <= p1 /\ p1 + 3 <= aU8VecLenTyped buf /\ 0 <= p2 /\ p2 + 3 <= aU8VecLenTyped buf /\
      aU8VecRefTyped buf p1 = 249 /\ aU8VecRefTyped buf (p1 + 1) = 0 /\ aU8VecRefTyped buf (p1 + 2) = 0 /\
      aU8VecRefTyped buf p2 = 249 /\ aU8VecRefTyped buf (p2 + 1) = 128 /\ aU8VecRefTyped buf (p2 + 2) = 0 ->
      cbor_checked_cbor_items_sz_eq_p_typed buf p1 (p1 + 3) p2 (p2 + 3) maxd = true :=
    fun (.intro a (.intro b (.intro c (.intro d (.intro e (.intro f (.intro g (.intro h (.intro i
      (.intro j k)))))))))) => items_sz_eq_pos_neg_zero buf p1 p2 maxd a b c d e f g h i j k
  refine (.intro h1 (.intro h2 (.intro h3 (.intro ?_ (.intro ?_ (.intro ?_ ?_)))))) <;> cbv

/-- Concrete deterministic validation theorem on extracted `cbor-validate`:
    rejects signed-zero duplicate map keys (`{+0.0: 0, -0.0: 0}`, `a2f9000000f9800000`) with `-8`
    at map close via `cbor-map-check-sz-dups`, and accepts distinct keys mixing `+0.0` and `-0.0`
    (`{[+0.0]: 0, -0.0: 0}`, `a281f9000000f9800000`) with `10`. -/
theorem cbor_validate_signed_zero_e2e :
    -- Negative vector `{+0.0: 0, -0.0: 0}` (`a2f9000000f9800000`) MUST REJECT (-8)
    cbor_checked_cbor_validate_typed [162, 249, 0, 0, 0, 249, 128, 0, 0] 0 9 2 100 true true = -8 /\
    -- Positive vector `{[+0.0]: 0, -0.0: 0}` (`a281f9000000f9800000`) MUST ACCEPT (10)
    cbor_checked_cbor_validate_typed [162, 129, 249, 0, 0, 0, 249, 128, 0, 0] 0 10 2 100 true true = 10 := by
  constructor <;> cbv

#print axioms cbor_canon_ai_iff
#print axioms cbor_simple_valid_iff
#print axioms cbor_float_canon_iff
#print axioms cbor_utf8_step_iff
#print axioms cbor_utf8_valid_iff
#print axioms cbor_bytes_lt_loop_iff
#print axioms cbor_bytes_lt_iff
#print axioms cbor_bytes_lt_rejects_duplicate
#print axioms cbor_head_size_exact
#print axioms cbor_encode_decode_head_roundtrip
#print axioms cbor_decode_head_into_equiv
#print axioms cbor_decode_head_sound
#print axioms cbor_decode_head_det_mt7
#print axioms cbor_encode_simple_sound
#print axioms cbor_encode_text_utf8_guarded
#print axioms cbor_complete_item_rejects_unsorted_or_dup_key
#print axioms cbor_complete_item_rejects_signed_zero_conflict
#print axioms cbor_validate_mt7_sound
#print axioms cbor_validate_into_exact
#print axioms cbor_validate_sound
#print axioms cbor_scan_indef_rejects_bad_chunks
#print axioms cbor_container_invariants
#print axioms cbor_wrapper_bounds_sound
#print axioms cbor_head_sz_flag_exact
#print axioms cbor_sz_hash_signed_zero_invariant
#print axioms cbor_items_sz_eq_sound
#print axioms cbor_validate_signed_zero_e2e

end CborCheckedProof
