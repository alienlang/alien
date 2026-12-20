/-
  CborCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/cbor_checked.aln`, extracted mechanically into `CborCheckedExtracted.lean`.
  All specifications (`Rfc8949CanonAi`, `Rfc8949SimpleValid`, `Rfc8949FloatCanon`,
  `Rfc3629Valid`, `LexBytesLt`) are written directly from RFC 8949 and RFC 3629 with zero
  reference to extracted Alien code.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import CborCheckedExtracted

namespace CborCheckedProof
open AlienPrelude CborCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Shared Byte-Buffer & Stack Lemmas -/

private theorem u8Wrap_of_range {b : Int} (h0 : 0 ≤ b) (h1 : b ≤ 255) : aU8Wrap b = b := by
  unfold aU8Wrap; have : b % 256 = b := Int.emod_eq_of_lt h0 (by omega); omega

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem u8Ref_bounds (xs : List Int) (i : Int) :
    0 ≤ aU8VecRefTyped xs i ∧ aU8VecRefTyped xs i ≤ 255 := by
  unfold aU8VecRefTyped aU8Wrap; dsimp only; split <;> (try split) <;> omega

private theorem u8Ref_set_same (xs : List Int) (i v : Int) (hi0 : 0 ≤ i)
    (hi1 : i < aU8VecLenTyped xs) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) :
    aU8VecRefTyped (aU8VecSetTyped xs i v) i = v := by
  rw [show aU8VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aU8VecRefTyped aU8VecSetTyped; have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]
  rw [u8Wrap_of_range hv0 hv1, u8Wrap_of_range hv0 hv1]

private theorem u8Ref_set_ne (xs : List Int) (i j v : Int) (hi0 : 0 ≤ i) (hj0 : 0 ≤ j) (hne : j ≠ i) :
    aU8VecRefTyped (aU8VecSetTyped xs i v) j = aU8VecRefTyped xs j := by
  unfold aU8VecRefTyped aU8VecSetTyped
  simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
             List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]

private theorem i64Len_set (xs : List Int) (i v : Int) :
    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by
  unfold aI64VecLenTyped aI64VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem i64Len_make (n v : Int) (hn : 0 ≤ n) :
    aI64VecLenTyped (aI64VecMakeTyped n v) = n := by
  unfold aI64VecLenTyped aI64VecMakeTyped
  simp only [show ¬ (n < 0) by omega, ↓reduceIte, List.length_replicate, Int.ofNat_eq_natCast]; omega

private theorem i64Ref_set_same (xs : List Int) (i v : Int) (hi0 : 0 ≤ i)
    (hi1 : i < aI64VecLenTyped xs) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) i = v := by
  rw [show aI64VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aI64VecRefTyped aI64VecSetTyped; have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]

private theorem i64Ref_set_ne (xs : List Int) (i j v : Int) (hi0 : 0 ≤ i) (hj0 : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) j = aI64VecRefTyped xs j := by
  unfold aI64VecRefTyped aI64VecSetTyped
  simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
             List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]

private theorem fdiv_pos_eq (v m : Int) (hm : 0 ≤ m) : Int.fdiv v m = v / m := by
  rw [Int.fdiv_eq_ediv]; simp [hm]

private theorem fmod_pos_eq (v m : Int) (hm : 0 ≤ m) : Int.fmod v m = v % m := by
  rw [Int.fmod_eq_emod]; simp [hm]

private theorem cbor_put_u8_eq (xs : List Int) (wp b : Int) (h0 : 0 ≤ wp)
    (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    cbor_checked_put_u8_typed xs wp b = aU8VecSetTyped xs wp b := by
  unfold cbor_checked_put_u8_typed
  simp only [show ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped xs))) && (decide (b ≥ 0))) &&
                   (decide (b ≤ 255))) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
             ↓reduceDIte]

private theorem cbor_get_u8_eq (xs : List Int) (i : Int) (h0 : 0 ≤ i) (h1 : i < aU8VecLenTyped xs) :
    cbor_checked_get_u8_typed xs i = aU8VecRefTyped xs i := by
  unfold cbor_checked_get_u8_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem cbor_put_i64_eq (xs : List Int) (i v : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped xs) :
    cbor_checked_put_i64_typed xs i v = aI64VecSetTyped xs i v := by
  unfold cbor_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped xs))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem cbor_put_i64_len (xs : List Int) (i v : Int) :
    aI64VecLenTyped (cbor_checked_put_i64_typed xs i v) = aI64VecLenTyped xs := by
  unfold cbor_checked_put_i64_typed; split
  · exact i64Len_set xs i v
  · rfl

private theorem get_i64_ib (stk : List Int) (idx : Int) (h0 : 0 ≤ idx) (h1 : idx < aI64VecLenTyped stk) :
    (if _h : ((decide (idx ≥ 0)) && (decide (idx < aI64VecLenTyped stk))) = true
     then aI64VecRefTyped stk idx else 0) = aI64VecRefTyped stk idx := by
  simp only [show ((decide (idx ≥ 0)) && (decide (idx < aI64VecLenTyped stk))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem dite_i64_len {P : Prop} [Decidable P] {a : P → List Int} {b : ¬ P → List Int} {n : Int}
    (ha : ∀ h, aI64VecLenTyped (a h) = n) (hb : ∀ h, aI64VecLenTyped (b h) = n) :
    aI64VecLenTyped (dite P a b) = n := by
  by_cases h : P
  · simp only [h, ↓reduceDIte]; exact ha h
  · simp only [h, ↓reduceDIte]; exact hb h

/-! ## Independent Textbook Specifications (RFC 8949 & RFC 3629) -/

/-- Textbook RFC 8949 Section 4.2.1 Core Deterministic shortest argument encoding predicate. -/
def Rfc8949CanonAi (ai hi lo : Int) : Prop :=
  0 ≤ hi ∧ hi ≤ 4294967295 ∧ 0 ≤ lo ∧ lo ≤ 4294967295 ∧
  ((0 ≤ ai ∧ ai ≤ 23 ∧ hi = 0 ∧ lo = ai) ∨
   (ai = 24 ∧ hi = 0 ∧ 24 ≤ lo ∧ lo ≤ 255) ∨
   (ai = 25 ∧ hi = 0 ∧ 256 ≤ lo ∧ lo ≤ 65535) ∨
   (ai = 26 ∧ hi = 0 ∧ 65536 ≤ lo) ∨
   (ai = 27 ∧ 1 ≤ hi))

/-- Textbook RFC 8949 Section 3.3 MT 7 simple value validity (`AI 0..23`, or `AI 24` with `32..255`). -/
def Rfc8949SimpleValid (ai b1 : Int) : Prop :=
  (0 ≤ ai ∧ ai ≤ 23) ∨ (ai = 24 ∧ 32 ≤ b1 ∧ b1 ≤ 255)

/-- Exact power of two `2^k` in `Int` for internal arithmetic bridge. -/
def SpecPow2 (k : Nat) : Int := (2 : Int) ^ k

/-- Independent semantic IEEE 754 mathematical value (signed zero, dyadic rational `(-1)^neg * mant * 2^exp`, signed Inf, NaN). -/
inductive IeeeSemVal where
  | nan : IeeeSemVal
  | inf (neg : Bool) : IeeeSemVal
  | zero (neg : Bool) : IeeeSemVal
  | finite (neg : Bool) (mant : Nat) (exp : Int) : IeeeSemVal

/-- Exact mathematical equality of IEEE 754 values (preserving sign of zero & Inf; exact dyadic rational equality on finites). -/
def IeeeSameVal : IeeeSemVal → IeeeSemVal → Prop
  | .nan, .nan => True
  | .inf s1, .inf s2 => s1 = s2
  | .zero s1, .zero s2 => s1 = s2
  | .finite s1 m1 e1, .finite s2 m2 e2 =>
      s1 = s2 ∧ 0 < m1 ∧ 0 < m2 ∧
      (if e1 ≥ e2 then m1 * 2 ^ (e1 - e2).toNat = m2 else m2 * 2 ^ (e2 - e1).toNat = m1)
  | _, _ => False

/-- Textbook IEEE 754 binary16 decoding of 16-bit pattern `u` (`0 ≤ u < 2^16`). -/
def decodeF16 (u : Nat) : IeeeSemVal :=
  let neg := decide (u / 32768 = 1)
  let e := (u / 1024) % 32
  let f := u % 1024
  if e = 31 then (if f = 0 then .inf neg else .nan)
  else if e = 0 then (if f = 0 then .zero neg else .finite neg f (-24))
  else .finite neg (1024 + f) ((e : Int) - 25)

/-- Textbook IEEE 754 binary32 decoding of 32-bit pattern `u` (`0 ≤ u < 2^32`). -/
def decodeF32 (u : Nat) : IeeeSemVal :=
  let neg := decide (u / 2147483648 = 1)
  let e := (u / 8388608) % 256
  let f := u % 8388608
  if e = 255 then (if f = 0 then .inf neg else .nan)
  else if e = 0 then (if f = 0 then .zero neg else .finite neg f (-149))
  else .finite neg (8388608 + f) ((e : Int) - 150)

/-- Textbook IEEE 754 binary64 decoding of 64-bit pattern `(hi, lo)` (`0 ≤ hi, lo < 2^32`). -/
def decodeF64 (hi lo : Nat) : IeeeSemVal :=
  let neg := decide (hi / 2147483648 = 1)
  let e := (hi / 1048576) % 2048
  let f := (hi % 1048576) * 4294967296 + lo
  if e = 2047 then (if f = 0 then .inf neg else .nan)
  else if e = 0 then (if f = 0 then .zero neg else .finite neg f (-1074))
  else .finite neg (4503599627370496 + f) ((e : Int) - 1075)

/-- True iff exact IEEE 754 value `v` is representable in IEEE 754 binary16. -/
def FitsInF16 (v : IeeeSemVal) : Prop := ∃ u : Nat, u < 65536 ∧ IeeeSameVal (decodeF16 u) v

/-- True iff exact IEEE 754 value `v` is representable in IEEE 754 binary32. -/
def FitsInF32 (v : IeeeSemVal) : Prop := ∃ u : Nat, u < 4294967296 ∧ IeeeSameVal (decodeF32 u) v

/-- Independent semantic RFC 8949 Section 4.2.1 canonical shortest IEEE 754 float specification:
    binary16 (`ai=25`) with unique canonical NaN `0x7E00`; binary32 (`ai=26`) not representable in binary16;
    binary64 (`ai=27`) not representable in binary32. -/
def Rfc8949FloatCanon (ai hi lo : Int) : Prop :=
  (ai = 25 ∧ hi = 0 ∧ 0 ≤ lo ∧ lo ≤ 65535 ∧ (decodeF16 lo.toNat = .nan → lo = 32256)) ∨
  (ai = 26 ∧ hi = 0 ∧ 0 ≤ lo ∧ lo ≤ 4294967295 ∧ ¬ FitsInF16 (decodeF32 lo.toNat)) ∨
  (ai = 27 ∧ 0 ≤ hi ∧ hi ≤ 4294967295 ∧ 0 ≤ lo ∧ lo ≤ 4294967295 ∧ ¬ FitsInF32 (decodeF64 hi.toNat lo.toNat))

private def Rfc8949FloatCanonArith (ai hi lo : Int) : Prop :=
  (ai = 25 ∧ hi = 0 ∧ 0 ≤ lo ∧ lo ≤ 65535 ∧ (lo % 32768 ≤ 31744 ∨ lo = 32256)) ∨
  (ai = 26 ∧ hi = 0 ∧ 0 ≤ lo ∧ lo ≤ 4294967295 ∧
    let e := (lo / 8388608) % 256
    let m := lo % 8388608
    e ≠ 255 ∧
    (e = 0 → m > 0) ∧
    (113 ≤ e ∧ e ≤ 142 → m % 8192 ≠ 0) ∧
    (103 ≤ e ∧ e ≤ 112 → m % SpecPow2 (126 - e).toNat ≠ 0)) ∨
  (ai = 27 ∧ 0 ≤ hi ∧ hi ≤ 4294967295 ∧ 0 ≤ lo ∧ lo ≤ 4294967295 ∧
    let e := (hi / 1048576) % 2048
    let fhi := hi % 1048576
    e ≠ 2047 ∧
    (e = 0 → fhi > 0 ∨ lo > 0) ∧
    (897 ≤ e ∧ e ≤ 1150 → lo % 536870912 ≠ 0) ∧
    (e = 896 → lo % 1073741824 ≠ 0) ∧
    (e = 895 → lo % 2147483648 ≠ 0) ∧
    (874 ≤ e ∧ e ≤ 894 → lo ≠ 0 ∨ fhi % SpecPow2 (894 - e).toNat ≠ 0))

/-- Textbook RFC 3629 Section 4 single UTF-8 codepoint byte-sequence rule at `buf[i..i+w)`. -/
def Rfc3629CharAt (buf : List Int) (i endp w : Int) : Prop :=
  0 ≤ i ∧ i + w ≤ endp ∧ endp ≤ aU8VecLenTyped buf ∧
  let b0 := aU8VecRefTyped buf i
  (w = 1 ∧ b0 ≤ 127) ∨
  (w = 2 ∧ 194 ≤ b0 ∧ b0 ≤ 223 ∧
    128 ≤ aU8VecRefTyped buf (i + 1) ∧ aU8VecRefTyped buf (i + 1) ≤ 191) ∨
  (w = 3 ∧
    ((b0 = 224 ∧ 160 ≤ aU8VecRefTyped buf (i + 1) ∧ aU8VecRefTyped buf (i + 1) ≤ 191) ∨
     (225 ≤ b0 ∧ b0 ≤ 236 ∧ 128 ≤ aU8VecRefTyped buf (i + 1) ∧ aU8VecRefTyped buf (i + 1) ≤ 191) ∨
     (b0 = 237 ∧ 128 ≤ aU8VecRefTyped buf (i + 1) ∧ aU8VecRefTyped buf (i + 1) ≤ 159) ∨
     (238 ≤ b0 ∧ b0 ≤ 239 ∧ 128 ≤ aU8VecRefTyped buf (i + 1) ∧ aU8VecRefTyped buf (i + 1) ≤ 191)) ∧
    128 ≤ aU8VecRefTyped buf (i + 2) ∧ aU8VecRefTyped buf (i + 2) ≤ 191) ∨
  (w = 4 ∧
    ((b0 = 240 ∧ 144 ≤ aU8VecRefTyped buf (i + 1) ∧ aU8VecRefTyped buf (i + 1) ≤ 191) ∨
     (241 ≤ b0 ∧ b0 ≤ 243 ∧ 128 ≤ aU8VecRefTyped buf (i + 1) ∧ aU8VecRefTyped buf (i + 1) ≤ 191) ∨
     (b0 = 244 ∧ 128 ≤ aU8VecRefTyped buf (i + 1) ∧ aU8VecRefTyped buf (i + 1) ≤ 143)) ∧
    128 ≤ aU8VecRefTyped buf (i + 2) ∧ aU8VecRefTyped buf (i + 2) ≤ 191 ∧
    128 ≤ aU8VecRefTyped buf (i + 3) ∧ aU8VecRefTyped buf (i + 3) ≤ 191)

/-- Textbook RFC 3629 Section 4 inductive UTF-8 validity over `buf[i..endp)`. -/
inductive Rfc3629Valid (buf : List Int) : Int → Int → Prop where
  | empty (p : Int) : Rfc3629Valid buf p p
  | cons (i endp w : Int) : Rfc3629CharAt buf i endp w → Rfc3629Valid buf (i + w) endp → Rfc3629Valid buf i endp

/-- Textbook RFC 8949 Section 4.2.1 bytewise lexicographical strict `<` on `buf[s1..e1)` vs `buf[s2..e2)`. -/
inductive LexBytesLt (buf : List Int) : Int → Int → Int → Int → Prop where
  | prefix_lt (s1 s2 e2 : Int) (h : s2 < e2) : LexBytesLt buf s1 s1 s2 e2
  | head_lt (s1 e1 s2 e2 : Int) (h1 : s1 < e1) (h2 : s2 < e2)
      (hlt : aU8VecRefTyped buf s1 < aU8VecRefTyped buf s2) : LexBytesLt buf s1 e1 s2 e2
  | head_eq (s1 e1 s2 e2 : Int) (h1 : s1 < e1) (h2 : s2 < e2)
      (heq : aU8VecRefTyped buf s1 = aU8VecRefTyped buf s2)
      (htail : LexBytesLt buf (s1 + 1) e1 (s2 + 1) e2) : LexBytesLt buf s1 e1 s2 e2

/-! ## Section 1: RFC 8949 Canonical AI, Simple Values & Shortest Floats -/

theorem cbor_canon_ai_iff (ai hi lo : Int) :
    cbor_checked_cbor_canon_ai_p_typed ai hi lo = true ↔ Rfc8949CanonAi ai hi lo := by
  unfold cbor_checked_cbor_canon_ai_p_typed Rfc8949CanonAi
  by_cases hrg : hi < 0 ∨ hi > 4294967295 ∨ lo < 0 ∨ lo > 4294967295
  · have hc : ((((decide (hi < 0)) || (decide (hi > 4294967295))) || (decide (lo < 0))) ||
               (decide (lo > 4294967295))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte, Bool.false_eq_true, false_iff]; omega
  · have hc : ((((decide (hi < 0)) || (decide (hi > 4294967295))) || (decide (lo < 0))) ||
               (decide (lo > 4294967295))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    by_cases h0 : 0 ≤ ai ∧ ai ≤ 23
    · have hc0 : ((decide (ai ≥ 0)) && (decide (ai ≤ 23))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp only [hc0, ↓reduceDIte, Bool.and_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega
    · have hc0 : ((decide (ai ≥ 0)) && (decide (ai ≤ 23))) = false := by
        simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hc0, Bool.false_eq_true, ↓reduceDIte]
      by_cases h24 : ai = 24
      · subst h24
        rw [dite_eq_left_of_eq_true (eq_true rfl)]
        simp only [Bool.and_eq_true, decide_eq_true_eq]
        constructor
        · intro ⟨⟨h1, h2⟩, h3⟩; exact ⟨by omega, by omega, by omega, by omega, Or.inr (Or.inl ⟨trivial, h1, h2, h3⟩)⟩
        · intro ⟨_, _, _, _, h⟩
          rcases h with ⟨_, _, _, _⟩ | ⟨_, h1, h2, h3⟩ | ⟨_, _, _, _⟩ | ⟨_, _, _⟩ | ⟨_, _⟩
          · omega
          · exact ⟨⟨h1, h2⟩, h3⟩
          · omega
          · omega
          · omega
      · by_cases h25 : ai = 25
        · subst h25
          rw [dite_eq_right_of_eq_false (eq_false (show ¬ ((25 : Int) = 24) by omega)),
              dite_eq_left_of_eq_true (eq_true rfl)]
          simp only [Bool.and_eq_true, decide_eq_true_eq]
          constructor
          · intro ⟨⟨h1, h2⟩, h3⟩; exact ⟨by omega, by omega, by omega, by omega, Or.inr (Or.inr (Or.inl ⟨trivial, h1, h2, h3⟩))⟩
          · intro ⟨_, _, _, _, h⟩
            rcases h with ⟨_, _, _, _⟩ | ⟨_, _, _, _⟩ | ⟨_, h1, h2, h3⟩ | ⟨_, _, _⟩ | ⟨_, _⟩
            · omega
            · omega
            · exact ⟨⟨h1, h2⟩, h3⟩
            · omega
            · omega
        · by_cases h26 : ai = 26
          · subst h26
            rw [dite_eq_right_of_eq_false (eq_false (show ¬ ((26 : Int) = 24) by omega)),
                dite_eq_right_of_eq_false (eq_false (show ¬ ((26 : Int) = 25) by omega)),
                dite_eq_left_of_eq_true (eq_true rfl)]
            simp only [Bool.and_eq_true, decide_eq_true_eq]
            constructor
            · intro ⟨h1, h2⟩; exact ⟨by omega, by omega, by omega, by omega, Or.inr (Or.inr (Or.inr (Or.inl ⟨trivial, h1, h2⟩)))⟩
            · intro ⟨_, _, _, _, h⟩
              rcases h with ⟨_, _, _, _⟩ | ⟨_, _, _, _⟩ | ⟨_, _, _, _⟩ | ⟨_, h1, h2⟩ | ⟨_, _⟩
              · omega
              · omega
              · omega
              · exact ⟨h1, h2⟩
              · omega
          · by_cases h27 : ai = 27
            · subst h27
              rw [dite_eq_right_of_eq_false (eq_false (show ¬ ((27 : Int) = 24) by omega)),
                  dite_eq_right_of_eq_false (eq_false (show ¬ ((27 : Int) = 25) by omega)),
                  dite_eq_right_of_eq_false (eq_false (show ¬ ((27 : Int) = 26) by omega)),
                  dite_eq_left_of_eq_true (eq_true rfl)]
              simp only [decide_eq_true_eq]
              constructor
              · intro h1; exact ⟨by omega, by omega, by omega, by omega, Or.inr (Or.inr (Or.inr (Or.inr ⟨trivial, by omega⟩)))⟩
              · intro ⟨_, _, _, _, h⟩
                rcases h with ⟨_, _, _, _⟩ | ⟨_, _, _, _⟩ | ⟨_, _, _, _⟩ | ⟨_, _, _⟩ | ⟨_, h1⟩
                · omega
                · omega
                · omega
                · omega
                · omega
            · rw [dite_eq_right_of_eq_false (eq_false h24), dite_eq_right_of_eq_false (eq_false h25),
                  dite_eq_right_of_eq_false (eq_false h26), dite_eq_right_of_eq_false (eq_false h27)]
              simp only [Bool.false_eq_true, false_iff]; omega

theorem cbor_simple_valid_iff (ai b1 : Int) :
    cbor_checked_cbor_simple_valid_p_typed ai b1 = true ↔ Rfc8949SimpleValid ai b1 := by
  unfold cbor_checked_cbor_simple_valid_p_typed Rfc8949SimpleValid
  by_cases h0 : 0 ≤ ai ∧ ai ≤ 23
  · have hc0 : ((decide (ai ≥ 0)) && (decide (ai ≤ 23))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [hc0, ↓reduceDIte, true_iff]; exact Or.inl h0
  · have hc0 : ((decide (ai ≥ 0)) && (decide (ai ≤ 23))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc0, Bool.false_eq_true, ↓reduceDIte]
    by_cases h24 : ai = 24
    · subst h24
      rw [dite_eq_left_of_eq_true (eq_true rfl)]
      simp only [Bool.and_eq_true, decide_eq_true_eq]
      constructor
      · intro ⟨h1, h2⟩; exact Or.inr ⟨trivial, h1, h2⟩
      · intro h; rcases h with ⟨_, _⟩ | ⟨_, h1, h2⟩
        · omega
        · exact ⟨h1, h2⟩
    · rw [dite_eq_right_of_eq_false (eq_false h24)]; simp only [Bool.false_eq_true, false_iff]; omega

private theorem pow2_small_exact (k : Int) (hk0 : 0 ≤ k) (hk1 : k ≤ 23) :
    cbor_checked_pow2_small_typed k = SpecPow2 k.toNat ∧ cbor_checked_pow2_small_typed k > 0 := by
  unfold cbor_checked_pow2_small_typed SpecPow2
  have hcases : k = 0 ∨ k = 1 ∨ k = 2 ∨ k = 3 ∨ k = 4 ∨ k = 5 ∨ k = 6 ∨ k = 7 ∨
                k = 8 ∨ k = 9 ∨ k = 10 ∨ k = 11 ∨ k = 12 ∨ k = 13 ∨ k = 14 ∨ k = 15 ∨
                k = 16 ∨ k = 17 ∨ k = 18 ∨ k = 19 ∨ k = 20 ∨ k = 21 ∨ k = 22 ∨ k = 23 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
                     rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide

private theorem pow2_le_pow2 {a b : Nat} (h : a ≤ b) : 2 ^ a ≤ 2 ^ b :=
  Nat.pow_le_pow_right (by omega) h

private theorem pow2_pos (k : Nat) : 0 < 2 ^ k := Nat.pow_pos (by omega)

private theorem pow2_8 : (2 : Nat) ^ 8 = 256 := rfl
private theorem pow2_16 : (2 : Nat) ^ 16 = 65536 := by rw [show (16 : Nat) = 8 + 8 from rfl, Nat.pow_add, pow2_8]
private theorem pow2_20 : (2 : Nat) ^ 20 = 1048576 := by
  rw [show (20 : Nat) = 16 + 4 from rfl, Nat.pow_add, pow2_16]
private theorem pow2_23 : (2 : Nat) ^ 23 = 8388608 := by
  rw [show (23 : Nat) = 16 + 7 from rfl, Nat.pow_add, pow2_16]
private theorem pow2_24 : (2 : Nat) ^ 24 = 16777216 := by
  rw [show (24 : Nat) = 16 + 8 from rfl, Nat.pow_add, pow2_16, pow2_8]
private theorem pow2_28 : (2 : Nat) ^ 28 = 268435456 := by
  rw [show (28 : Nat) = 16 + 8 + 4 from rfl, Nat.pow_add, Nat.pow_add, pow2_16, pow2_8]
private theorem pow2_29 : (2 : Nat) ^ 29 = 536870912 := by
  rw [show (29 : Nat) = 16 + 8 + 5 from rfl, Nat.pow_add, Nat.pow_add, pow2_16, pow2_8]
private theorem pow2_30 : (2 : Nat) ^ 30 = 1073741824 := by
  rw [show (30 : Nat) = 16 + 8 + 6 from rfl, Nat.pow_add, Nat.pow_add, pow2_16, pow2_8]
private theorem pow2_32 : (2 : Nat) ^ 32 = 4294967296 := by
  rw [show (32 : Nat) = 16 + 16 from rfl, Nat.pow_add, pow2_16]
private theorem pow2_53 : (2 : Nat) ^ 53 = 9007199254740992 := by
  rw [show (53 : Nat) = 32 + 21 from rfl, Nat.pow_add, pow2_32,
      show (21 : Nat) = 16 + 5 from rfl, Nat.pow_add, pow2_16]

private theorem finite_same_div {s1 s2 : Bool} {m1 m2 : Nat} {e1 e2 : Int}
    (h : IeeeSameVal (.finite s1 m1 e1) (.finite s2 m2 e2)) (hle : e2 ≤ e1) :
    m1 * 2 ^ (e1 - e2).toNat = m2 := by
  rcases h with ⟨_, _, _, heq⟩; simp only [show e1 ≥ e2 by omega, ↓reduceIte] at heq; exact heq

private theorem finite_same_div_lt {s1 s2 : Bool} {m1 m2 : Nat} {e1 e2 : Int}
    (h : IeeeSameVal (.finite s1 m1 e1) (.finite s2 m2 e2)) (hlt : e1 < e2) :
    m2 * 2 ^ (e2 - e1).toNat = m1 := by
  rcases h with ⟨_, _, _, heq⟩; simp only [show ¬ (e1 ≥ e2) by omega, ↓reduceIte] at heq; exact heq

private theorem f16_finite_bounds {u : Nat} {s : Bool} {m : Nat} {e : Int}
    (hd : decodeF16 u = .finite s m e) :
    (e = -24 ∧ 1 ≤ m ∧ m ≤ 1023) ∨ (-24 ≤ e ∧ e ≤ 5 ∧ 1024 ≤ m ∧ m ≤ 2047) := by
  unfold decodeF16 at hd; dsimp only at hd
  split at hd
  · split at hd <;> cases hd
  · split at hd
    · split at hd
      · cases hd
      · cases hd; left; omega
    · cases hd; right; omega

private theorem f32_finite_bounds {u : Nat} {s : Bool} {m : Nat} {e : Int}
    (hd : decodeF32 u = .finite s m e) :
    (e = -149 ∧ 1 ≤ m ∧ m ≤ 8388607) ∨ (-149 ≤ e ∧ e ≤ 104 ∧ 8388608 ≤ m ∧ m ≤ 16777215) := by
  unfold decodeF32 at hd; dsimp only at hd
  split at hd
  · split at hd <;> cases hd
  · split at hd
    · split at hd
      · cases hd
      · cases hd; left; omega
    · cases hd; right; omega


private theorem decodeF16_inf (neg : Bool) :
    decodeF16 ((if neg then 32768 else 0) + 31744) = .inf neg := by
  cases neg <;> simp only [Bool.false_eq_true, ↓reduceIte] <;> unfold decodeF16 <;> dsimp only
  · rw [show (0 + 31744 : Nat) / 1024 % 32 = 31 by omega, show (0 + 31744 : Nat) % 1024 = 0 by omega,
        show (0 + 31744 : Nat) / 32768 = 0 by omega]; rfl
  · rw [show (32768 + 31744 : Nat) / 1024 % 32 = 31 by omega, show (32768 + 31744 : Nat) % 1024 = 0 by omega,
        show (32768 + 31744 : Nat) / 32768 = 1 by omega]; rfl

private theorem decodeF16_nan : decodeF16 32256 = .nan := by
  unfold decodeF16; dsimp only
  rw [show (32256 : Nat) / 1024 % 32 = 31 by omega, show (32256 : Nat) % 1024 = 512 by omega]; rfl

private theorem decodeF16_zero (neg : Bool) :
    decodeF16 (if neg then 32768 else 0) = .zero neg := by
  cases neg <;> simp only [Bool.false_eq_true, ↓reduceIte] <;> unfold decodeF16 <;> dsimp only
  · rw [show (0 : Nat) / 32768 = 0 by omega]; rfl
  · rw [show (32768 : Nat) / 32768 = 1 by omega]; rfl

private theorem decodeF32_inf (neg : Bool) :
    decodeF32 ((if neg then 2147483648 else 0) + 2139095040) = .inf neg := by
  cases neg <;> simp only [Bool.false_eq_true, ↓reduceIte] <;> unfold decodeF32 <;> dsimp only
  · rw [show (0 + 2139095040 : Nat) / 8388608 % 256 = 255 by omega,
        show (0 + 2139095040 : Nat) % 8388608 = 0 by omega,
        show (0 + 2139095040 : Nat) / 2147483648 = 0 by omega]; rfl
  · rw [show (2147483648 + 2139095040 : Nat) / 8388608 % 256 = 255 by omega,
        show (2147483648 + 2139095040 : Nat) % 8388608 = 0 by omega,
        show (2147483648 + 2139095040 : Nat) / 2147483648 = 1 by omega]; rfl

private theorem decodeF32_nan : decodeF32 2143289344 = .nan := by
  unfold decodeF32; dsimp only
  rw [show (2143289344 : Nat) / 8388608 % 256 = 255 by omega,
      show (2143289344 : Nat) % 8388608 = 4194304 by omega]; rfl

private theorem decodeF32_zero (neg : Bool) :
    decodeF32 (if neg then 2147483648 else 0) = .zero neg := by
  cases neg <;> simp only [Bool.false_eq_true, ↓reduceIte] <;> unfold decodeF32 <;> dsimp only
  · rw [show (0 : Nat) / 2147483648 = 0 by omega]; rfl
  · rw [show (2147483648 : Nat) / 2147483648 = 1 by omega]; rfl

private theorem fitsInF16_decodeF32_iff (u : Nat) (hu : u < 4294967296) :
    let e := (u / 8388608) % 256
    let m := u % 8388608
    FitsInF16 (decodeF32 u) ↔
      (e = 255 ∨ (e = 0 ∧ m = 0) ∨
       (113 ≤ e ∧ e ≤ 142 ∧ m % 8192 = 0) ∨
       (103 ≤ e ∧ e ≤ 112 ∧ m % (2 ^ (126 - e)) = 0)) := by
  dsimp only
  generalize hneg : decide (u / 2147483648 = 1) = neg
  generalize he : (u / 8388608) % 256 = e
  generalize hm : u % 8388608 = m
  have hm_lt : m < 8388608 := by rw [← hm]; exact Nat.mod_lt u (by omega)
  have he_lt : e < 256 := by rw [← he]; exact Nat.mod_lt _ (by omega)
  have hdec : decodeF32 u =
      (if e = 255 then (if m = 0 then .inf neg else .nan)
       else if e = 0 then (if m = 0 then .zero neg else .finite neg m (-149))
       else .finite neg (8388608 + m) ((e : Int) - 150)) := by
    unfold decodeF32; simp only [hneg, he, hm]
  constructor
  · rintro ⟨u16, hu16, hsame⟩
    rw [hdec] at hsame
    by_cases he255 : e = 255
    · exact Or.inl he255
    · simp only [he255, ↓reduceIte] at hsame
      by_cases he0 : e = 0
      · simp only [he0, ↓reduceIte] at hsame
        by_cases hm0 : m = 0
        · exact Or.inr (Or.inl ⟨he0, hm0⟩)
        · simp only [hm0, ↓reduceIte] at hsame
          cases hd16 : decodeF16 u16 with
          | nan | inf _ | zero _ => rw [hd16] at hsame; cases hsame
          | finite s16 m16 e16 =>
            rw [hd16] at hsame
            have hb16 := f16_finite_bounds hd16
            have hmul := finite_same_div hsame (by omega)
            have hp : 2 ^ 24 ≤ 2 ^ (e16 - (-149)).toNat := pow2_le_pow2 (by omega)
            have h1 : 1 * 2 ^ 24 ≤ m16 * 2 ^ (e16 - (-149)).toNat := Nat.mul_le_mul (by omega) hp
            rw [pow2_24] at h1; omega
      · simp only [he0, ↓reduceIte] at hsame
        cases hd16 : decodeF16 u16 with
        | nan | inf _ | zero _ => rw [hd16] at hsame; cases hsame
        | finite s16 m16 e16 =>
          rw [hd16] at hsame
          have hb16 := f16_finite_bounds hd16
          by_cases hlt103 : e ≤ 102
          · have hmul := finite_same_div hsame (by omega)
            have hp : 2 ^ 24 ≤ 2 ^ (e16 - ((e : Int) - 150)).toNat := pow2_le_pow2 (by omega)
            have h1 : 1 * 2 ^ 24 ≤ m16 * 2 ^ (e16 - ((e : Int) - 150)).toNat := Nat.mul_le_mul (by omega) hp
            rw [pow2_24] at h1; omega
          · by_cases hgt142 : 143 ≤ e
            · by_cases hle : e16 ≤ (e : Int) - 150
              · by_cases heq : e16 = (e : Int) - 150
                · have hmul := finite_same_div hsame (by omega)
                  have : (e16 - ((e : Int) - 150)).toNat = 0 := by omega
                  rw [this] at hmul; omega
                · have hmul := finite_same_div_lt hsame (by omega)
                  have h1 : (8388608 + m) * 1 ≤ (8388608 + m) * 2 ^ (((e : Int) - 150) - e16).toNat :=
                    Nat.mul_le_mul_left _ (pow2_pos _)
                  omega
              · have hmul := finite_same_div hsame (by omega)
                have hp : 2 ^ (e16 - ((e : Int) - 150)).toNat ≤ 2 ^ 12 := pow2_le_pow2 (by omega)
                have h1 : m16 * 2 ^ (e16 - ((e : Int) - 150)).toNat ≤ 2047 * 2 ^ 12 := Nat.mul_le_mul (by omega) hp
                omega
            · by_cases hnorm : 113 ≤ e
              · refine Or.inr (Or.inr (Or.inl ⟨hnorm, by omega, ?_⟩))
                rcases hb16 with ⟨he16, hm16a, hm16b⟩ | ⟨he16a, he16b, hm16a, hm16b⟩
                · by_cases hge : (e : Int) - 150 ≤ e16
                  · have hmul := finite_same_div hsame hge
                    have hp : 2 ^ (e16 - ((e : Int) - 150)).toNat ≤ 2 ^ 13 := pow2_le_pow2 (by omega)
                    have h1 : m16 * 2 ^ (e16 - ((e : Int) - 150)).toNat ≤ 1023 * 2 ^ 13 := Nat.mul_le_mul hm16b hp
                    omega
                  · have hmul := finite_same_div_lt hsame (by omega)
                    have h1 : (8388608 + m) * 1 ≤ (8388608 + m) * 2 ^ (((e : Int) - 150) - e16).toNat :=
                      Nat.mul_le_mul_left _ (pow2_pos _)
                    omega
                · by_cases hbig : (e : Int) - 150 + 13 < e16
                  · have hmul := finite_same_div hsame (by omega)
                    have hp : 2 ^ 14 ≤ 2 ^ (e16 - ((e : Int) - 150)).toNat := pow2_le_pow2 (by omega)
                    have h1 : 1024 * 2 ^ 14 ≤ m16 * 2 ^ (e16 - ((e : Int) - 150)).toNat := Nat.mul_le_mul hm16a hp
                    omega
                  · by_cases hsm : e16 < (e : Int) - 150 + 13
                    · by_cases hge : (e : Int) - 150 ≤ e16
                      · have hmul := finite_same_div hsame hge
                        have hp : 2 ^ (e16 - ((e : Int) - 150)).toNat ≤ 2 ^ 12 := pow2_le_pow2 (by omega)
                        have h1 : m16 * 2 ^ (e16 - ((e : Int) - 150)).toNat ≤ 2047 * 2 ^ 12 := Nat.mul_le_mul hm16b hp
                        omega
                      · have hmul := finite_same_div_lt hsame (by omega)
                        have h1 : (8388608 + m) * 1 ≤ (8388608 + m) * 2 ^ (((e : Int) - 150) - e16).toNat :=
                          Nat.mul_le_mul_left _ (pow2_pos _)
                        omega
                    · have hmul := finite_same_div hsame (by omega)
                      have h13 : (e16 - ((e : Int) - 150)).toNat = 13 := by omega
                      rw [h13] at hmul; omega
              · refine Or.inr (Or.inr (Or.inr ⟨by omega, by omega, ?_⟩))
                rcases hb16 with ⟨he16, hm16a, hm16b⟩ | ⟨he16a, he16b, hm16a, hm16b⟩
                · have hmul := finite_same_div hsame (by omega)
                  have hk : (e16 - ((e : Int) - 150)).toNat = 126 - e := by omega
                  rw [hk] at hmul
                  have hdiv8 : 2 ^ (126 - e) ∣ 8388608 := by
                    refine ⟨2 ^ (23 - (126 - e)), ?_⟩
                    rw [← Nat.pow_add, show (126 - e) + (23 - (126 - e)) = 23 by omega, pow2_23]
                  rcases hdiv8 with ⟨q8, hq8⟩
                  have hsub : m = (m16 - q8) * 2 ^ (126 - e) := by
                    have : q8 * 2 ^ (126 - e) = 8388608 := by rw [Nat.mul_comm]; exact hq8.symm
                    rw [Nat.sub_mul, this]; omega
                  rw [hsub, Nat.mul_mod_left]
                · have hmul := finite_same_div hsame (by omega)
                  have hp : 2 ^ 14 ≤ 2 ^ (e16 - ((e : Int) - 150)).toNat := pow2_le_pow2 (by omega)
                  have h1 : 1024 * 2 ^ 14 ≤ m16 * 2 ^ (e16 - ((e : Int) - 150)).toNat := Nat.mul_le_mul hm16a hp
                  omega
  · intro h
    rw [hdec]
    let sbit : Nat := if neg then 32768 else 0
    have hsbit_le : sbit ≤ 32768 := by cases neg <;> (dsimp only [sbit]; simp only [Bool.false_eq_true, ↓reduceIte, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
    rcases h with he255 | ⟨he0, hm0⟩ | ⟨h1, h2, hmod⟩ | ⟨h1, h2, hmod⟩
    · simp only [he255, ↓reduceIte]
      by_cases hm0 : m = 0
      · simp only [hm0, ↓reduceIte]
        refine ⟨sbit + 31744, by omega, ?_⟩
        dsimp only [sbit]; rw [decodeF16_inf]; rfl
      · simp only [hm0, ↓reduceIte]
        refine ⟨32256, by omega, ?_⟩
        rw [decodeF16_nan]; trivial
    · simp only [he0, hm0, ↓reduceIte]
      refine ⟨sbit, by omega, ?_⟩
      dsimp only [sbit]; rw [decodeF16_zero]; rfl
    · simp only [show e ≠ 255 by omega, show e ≠ 0 by omega, ↓reduceIte]
      refine ⟨sbit + (e - 112) * 1024 + m / 8192, by omega, ?_⟩
      unfold decodeF16 IeeeSameVal
      have hneg' : decide ((sbit + (e - 112) * 1024 + m / 8192) / 32768 = 1) = neg := by
        cases neg <;> (dsimp only [sbit]; simp only [Bool.false_eq_true, ↓reduceIte, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
      have he16 : ((sbit + (e - 112) * 1024 + m / 8192) / 1024) % 32 = e - 112 := by
        cases neg <;> (dsimp only [sbit]; simp only [Bool.false_eq_true, ↓reduceIte, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
      have hf16 : (sbit + (e - 112) * 1024 + m / 8192) % 1024 = m / 8192 := by
        cases neg <;> (dsimp only [sbit]; simp only [Bool.false_eq_true, ↓reduceIte, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
      dsimp only; rw [hneg', he16, hf16]
      simp only [show e - 112 ≠ 31 by omega, show e - 112 ≠ 0 by omega, ↓reduceIte]
      refine ⟨trivial, by omega, by omega, ?_⟩
      simp only [show ((e - 112 : Nat) : Int) - 25 ≥ (e : Int) - 150 by omega, ↓reduceIte]
      rw [show ((((e - 112 : Nat) : Int) - 25) - ((e : Int) - 150)).toNat = 13 by omega]
      omega
    · simp only [show e ≠ 255 by omega, show e ≠ 0 by omega, ↓reduceIte]
      let d := 2 ^ (126 - e)
      have hd_pos : 0 < d := pow2_pos _
      have hd_div8 : 8388608 % d = 0 := by
        have hmul : d * 2 ^ (23 - (126 - e)) = 8388608 := by
          dsimp only [d]; rw [← Nat.pow_add, show (126 - e) + (23 - (126 - e)) = 23 by omega, pow2_23]
        rw [← hmul, Nat.mul_mod_right]
      have hsum_mod : (8388608 + m) % d = 0 := by
        rw [Nat.add_mod, hd_div8, show m % d = 0 from hmod]; simp
      let q := (8388608 + m) / d
      have hq_mul : q * d = 8388608 + m := by
        have := Nat.div_add_mod (8388608 + m) d; rw [hsum_mod, Nat.add_zero, Nat.mul_comm] at this; exact this
      have hd_ge : 2 ^ 14 ≤ d := pow2_le_pow2 (by omega)
      have hq_lo : 1 ≤ q := by
        cases hq : q with
        | zero => rw [hq, Nat.zero_mul] at hq_mul; omega
        | succ _ => omega
      have hq_hi : q < 1024 := by
        cases Nat.lt_or_ge q 1024 with
        | inl hlt => exact hlt
        | inr hge =>
          have h1 : 1024 * 2 ^ 14 ≤ q * d := Nat.mul_le_mul hge hd_ge
          rw [hq_mul] at h1; omega
      refine ⟨sbit + q, by omega, ?_⟩
      unfold decodeF16 IeeeSameVal
      have hneg' : decide ((sbit + q) / 32768 = 1) = neg := by cases neg <;> (dsimp only [sbit]; simp only [Bool.false_eq_true, ↓reduceIte, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
      have he16 : ((sbit + q) / 1024) % 32 = 0 := by cases neg <;> (dsimp only [sbit]; simp only [Bool.false_eq_true, ↓reduceIte, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
      have hf16 : (sbit + q) % 1024 = q := by cases neg <;> (dsimp only [sbit]; simp only [Bool.false_eq_true, ↓reduceIte, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
      dsimp only; rw [hneg', he16, hf16]
      simp only [show (0 : Nat) ≠ 31 by omega, ↓reduceIte, show q ≠ 0 by omega, ite_true]
      refine ⟨trivial, by omega, by omega, ?_⟩
      simp only [show (-24 : Int) ≥ (e : Int) - 150 by omega, ↓reduceIte]
      rw [show ((-24 : Int) - ((e : Int) - 150)).toNat = 126 - e by omega]
      exact hq_mul


private theorem decodeF32_normal (neg : Bool) (e32 m32 : Nat)
    (he1 : 1 ≤ e32) (he2 : e32 ≤ 254) (hm : m32 < 8388608) :
    decodeF32 ((if neg then 2147483648 else 0) + e32 * 8388608 + m32) =
      .finite neg (8388608 + m32) ((e32 : Int) - 150) := by
  cases neg <;> simp only [Bool.false_eq_true, ↓reduceIte] <;> unfold decodeF32 <;> dsimp only
  · rw [show (0 + e32 * 8388608 + m32) / 2147483648 = 0 by omega,
        show (0 + e32 * 8388608 + m32) / 8388608 % 256 = e32 by omega,
        show (0 + e32 * 8388608 + m32) % 8388608 = m32 by omega]
    simp only [show e32 ≠ 255 by omega, show e32 ≠ 0 by omega, ↓reduceIte]; rfl
  · rw [show (2147483648 + e32 * 8388608 + m32) / 2147483648 = 1 by omega,
        show (2147483648 + e32 * 8388608 + m32) / 8388608 % 256 = e32 by omega,
        show (2147483648 + e32 * 8388608 + m32) % 8388608 = m32 by omega]
    simp only [show e32 ≠ 255 by omega, show e32 ≠ 0 by omega, ↓reduceIte]; rfl

private theorem fitsInF32_decodeF64_iff (hi lo : Nat) (hhi : hi < 4294967296) (hlo : lo < 4294967296) :
    let e := (hi / 1048576) % 2048
    let fhi := hi % 1048576
    FitsInF32 (decodeF64 hi lo) ↔
      (e = 2047 ∨ (e = 0 ∧ fhi = 0 ∧ lo = 0) ∨
       (897 ≤ e ∧ e ≤ 1150 ∧ lo % 536870912 = 0) ∨
       (e = 896 ∧ lo % 1073741824 = 0) ∨
       (e = 895 ∧ lo % 2147483648 = 0) ∨
       (874 ≤ e ∧ e ≤ 894 ∧ lo = 0 ∧ fhi % (2 ^ (894 - e)) = 0)) := by
  dsimp only
  generalize hneg : decide (hi / 2147483648 = 1) = neg
  generalize he : (hi / 1048576) % 2048 = e
  generalize hfhi : hi % 1048576 = fhi
  have hfhi_lt : fhi < 1048576 := by rw [← hfhi]; exact Nat.mod_lt hi (by omega)
  have he_lt : e < 2048 := by rw [← he]; exact Nat.mod_lt _ (by omega)
  let f := fhi * 4294967296 + lo
  have hf_lt : f < 4503599627370496 := by dsimp only [f]; omega
  have hdec : decodeF64 hi lo =
      (if e = 2047 then (if f = 0 then .inf neg else .nan)
       else if e = 0 then (if f = 0 then .zero neg else .finite neg f (-1074))
       else .finite neg (4503599627370496 + f) ((e : Int) - 1075)) := by
    unfold decodeF64; simp only [hneg, he, hfhi, f]
  constructor
  · rintro ⟨u32, hu32, hsame⟩
    rw [hdec] at hsame
    by_cases he2047 : e = 2047
    · exact Or.inl he2047
    · simp only [he2047, ↓reduceIte] at hsame
      by_cases he0 : e = 0
      · simp only [he0, ↓reduceIte] at hsame
        by_cases hf0 : f = 0
        · exact Or.inr (Or.inl ⟨he0, by dsimp only [f] at hf0; omega, by dsimp only [f] at hf0; omega⟩)
        · simp only [hf0, ↓reduceIte] at hsame
          cases hd32 : decodeF32 u32 with
          | nan | inf _ | zero _ => rw [hd32] at hsame; cases hsame
          | finite s32 m32 e32 =>
            rw [hd32] at hsame
            have hb32 := f32_finite_bounds hd32
            have hmul := finite_same_div hsame (by omega)
            have hp : 2 ^ 53 ≤ 2 ^ (e32 - (-1074)).toNat := pow2_le_pow2 (by omega)
            have h1 : 1 * 2 ^ 53 ≤ m32 * 2 ^ (e32 - (-1074)).toNat := Nat.mul_le_mul (by omega) hp
            rw [pow2_53] at h1; omega
      · simp only [he0, ↓reduceIte] at hsame
        cases hd32 : decodeF32 u32 with
        | nan | inf _ | zero _ => rw [hd32] at hsame; cases hsame
        | finite s32 m32 e32 =>
          rw [hd32] at hsame
          have hb32 := f32_finite_bounds hd32
          by_cases hlt874 : e ≤ 873
          · have hmul := finite_same_div hsame (by omega)
            have hp : 2 ^ 53 ≤ 2 ^ (e32 - ((e : Int) - 1075)).toNat := pow2_le_pow2 (by omega)
            have h1 : 1 * 2 ^ 53 ≤ m32 * 2 ^ (e32 - ((e : Int) - 1075)).toNat := Nat.mul_le_mul (by omega) hp
            rw [pow2_53] at h1; omega
          · by_cases hgt1150 : 1151 ≤ e
            · by_cases hle : e32 ≤ (e : Int) - 1075
              · by_cases heq : e32 = (e : Int) - 1075
                · have hmul := finite_same_div hsame (by omega)
                  have : (e32 - ((e : Int) - 1075)).toNat = 0 := by omega
                  rw [this] at hmul; omega
                · have hmul := finite_same_div_lt hsame (by omega)
                  have h1 : (4503599627370496 + f) * 1 ≤ (4503599627370496 + f) * 2 ^ (((e : Int) - 1075) - e32).toNat :=
                    Nat.mul_le_mul_left _ (pow2_pos _)
                  omega
              · have hmul := finite_same_div hsame (by omega)
                have hp : 2 ^ (e32 - ((e : Int) - 1075)).toNat ≤ 2 ^ 28 := pow2_le_pow2 (by omega)
                have h1 : m32 * 2 ^ (e32 - ((e : Int) - 1075)).toNat ≤ 16777215 * 2 ^ 28 := Nat.mul_le_mul (by omega) hp
                rw [pow2_28] at h1; omega
            · by_cases hnorm : 897 ≤ e
              · refine Or.inr (Or.inr (Or.inl ⟨hnorm, by omega, ?_⟩))
                rcases hb32 with ⟨he32, hm32a, hm32b⟩ | ⟨he32a, he32b, hm32a, hm32b⟩
                · by_cases hge : (e : Int) - 1075 ≤ e32
                  · have hmul := finite_same_div hsame hge
                    have hp : 2 ^ (e32 - ((e : Int) - 1075)).toNat ≤ 2 ^ 29 := pow2_le_pow2 (by omega)
                    have h1 : m32 * 2 ^ (e32 - ((e : Int) - 1075)).toNat ≤ 8388607 * 2 ^ 29 := Nat.mul_le_mul hm32b hp
                    rw [pow2_29] at h1; omega
                  · have hmul := finite_same_div_lt hsame (by omega)
                    have h1 : (4503599627370496 + f) * 1 ≤ (4503599627370496 + f) * 2 ^ (((e : Int) - 1075) - e32).toNat :=
                      Nat.mul_le_mul_left _ (pow2_pos _)
                    omega
                · by_cases hbig : (e : Int) - 1075 + 29 < e32
                  · have hmul := finite_same_div hsame (by omega)
                    have hp : 2 ^ 30 ≤ 2 ^ (e32 - ((e : Int) - 1075)).toNat := pow2_le_pow2 (by omega)
                    have h1 : 8388608 * 2 ^ 30 ≤ m32 * 2 ^ (e32 - ((e : Int) - 1075)).toNat := Nat.mul_le_mul hm32a hp
                    rw [pow2_30] at h1; omega
                  · by_cases hsm : e32 < (e : Int) - 1075 + 29
                    · by_cases hge : (e : Int) - 1075 ≤ e32
                      · have hmul := finite_same_div hsame hge
                        have hp : 2 ^ (e32 - ((e : Int) - 1075)).toNat ≤ 2 ^ 28 := pow2_le_pow2 (by omega)
                        have h1 : m32 * 2 ^ (e32 - ((e : Int) - 1075)).toNat ≤ 16777215 * 2 ^ 28 := Nat.mul_le_mul hm32b hp
                        rw [pow2_28] at h1; omega
                      · have hmul := finite_same_div_lt hsame (by omega)
                        have h1 : (4503599627370496 + f) * 1 ≤ (4503599627370496 + f) * 2 ^ (((e : Int) - 1075) - e32).toNat :=
                          Nat.mul_le_mul_left _ (pow2_pos _)
                        omega
                    · have hmul := finite_same_div hsame (by omega)
                      have h29 : (e32 - ((e : Int) - 1075)).toNat = 29 := by omega
                      rw [h29, pow2_29] at hmul; dsimp only [f] at hmul; omega
              · rcases hb32 with ⟨he32, hm32a, hm32b⟩ | ⟨he32a, he32b, hm32a, hm32b⟩
                · have hmul := finite_same_div hsame (by omega)
                  have hk : (e32 - ((e : Int) - 1075)).toNat = 926 - e := by omega
                  rw [hk] at hmul
                  by_cases he896 : e = 896
                  · subst he896; refine Or.inr (Or.inr (Or.inr (Or.inl ⟨rfl, ?_⟩)))
                    rw [show (926 - 896 : Nat) = 30 from rfl, pow2_30] at hmul; dsimp only [f] at hmul; omega
                  · by_cases he895 : e = 895
                    · subst he895; refine Or.inr (Or.inr (Or.inr (Or.inr (Or.inl ⟨rfl, ?_⟩))))
                      have h31 : (2 : Nat) ^ 31 = 2147483648 := by rw [show (31 : Nat) = 30 + 1 from rfl, Nat.pow_add, pow2_30]
                      rw [show (926 - 895 : Nat) = 31 from rfl, h31] at hmul; dsimp only [f] at hmul; omega
                    · have hsplit : 2 ^ (926 - e) = 2 ^ (894 - e) * 4294967296 := by
                        rw [← pow2_32, ← Nat.pow_add, show (894 - e) + 32 = 926 - e by omega]
                      rw [hsplit, ← Nat.mul_assoc] at hmul; dsimp only [f] at hmul
                      have hlo0 : lo = 0 := by omega
                      have h1048 : m32 * 2 ^ (894 - e) = 1048576 + fhi := by omega
                      refine Or.inr (Or.inr (Or.inr (Or.inr (Or.inr ⟨by omega, by omega, hlo0, ?_⟩))))
                      have hdiv10 : 2 ^ (894 - e) ∣ 1048576 := by
                        refine ⟨2 ^ (20 - (894 - e)), ?_⟩
                        rw [← Nat.pow_add, show (894 - e) + (20 - (894 - e)) = 20 by omega, pow2_20]
                      rcases hdiv10 with ⟨q10, hq10⟩
                      have hsub : fhi = (m32 - q10) * 2 ^ (894 - e) := by
                        have : q10 * 2 ^ (894 - e) = 1048576 := by rw [Nat.mul_comm]; exact hq10.symm
                        rw [Nat.sub_mul, this]; omega
                      rw [hsub, Nat.mul_mod_left]
                · have hmul := finite_same_div hsame (by omega)
                  have hp : 2 ^ 30 ≤ 2 ^ (e32 - ((e : Int) - 1075)).toNat := pow2_le_pow2 (by omega)
                  have h1 : 8388608 * 2 ^ 30 ≤ m32 * 2 ^ (e32 - ((e : Int) - 1075)).toNat := Nat.mul_le_mul hm32a hp
                  rw [pow2_30] at h1; omega
  · intro h
    rw [hdec]
    let sbit : Nat := if neg then 2147483648 else 0
    have hsbit_le : sbit ≤ 2147483648 := by cases neg <;> (dsimp only [sbit]; simp only [Bool.false_eq_true, ↓reduceIte, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
    rcases h with he2047 | ⟨he0, hfhi0, hlo0⟩ | ⟨h1, h2, hmod⟩ | ⟨he896, hmod⟩ | ⟨he895, hmod⟩ | ⟨h1, h2, hlo0, hmod⟩
    · simp only [he2047, ↓reduceIte]
      by_cases hf0 : f = 0
      · simp only [hf0, ↓reduceIte]
        refine ⟨sbit + 2139095040, by omega, ?_⟩
        dsimp only [sbit]; rw [decodeF32_inf]; rfl
      · simp only [hf0, ↓reduceIte]
        refine ⟨2143289344, by omega, ?_⟩
        rw [decodeF32_nan]; trivial
    · have hf0 : f = 0 := by dsimp only [f]; omega
      simp only [he0, hf0, ↓reduceIte]
      refine ⟨sbit, by omega, ?_⟩
      dsimp only [sbit]; rw [decodeF32_zero]; rfl
    · simp only [show e ≠ 2047 by omega, show e ≠ 0 by omega, ↓reduceIte]
      have hlo_eq : (lo / 536870912) * 536870912 = lo := by omega
      let m32 := fhi * 8 + lo / 536870912
      have hm32_lt : m32 < 8388608 := by dsimp only [m32]; omega
      refine ⟨sbit + (e - 896) * 8388608 + m32, by omega, ?_⟩
      dsimp only [sbit]
      rw [decodeF32_normal neg (e - 896) m32 (by omega) (by omega) hm32_lt]
      unfold IeeeSameVal
      refine ⟨rfl, by omega, by omega, ?_⟩
      simp only [show ((e - 896 : Nat) : Int) - 150 ≥ (e : Int) - 1075 by omega, ↓reduceIte]
      rw [show ((((e - 896 : Nat) : Int) - 150) - ((e : Int) - 1075)).toNat = 29 by omega, pow2_29]
      dsimp only [m32, f]
      have h83 : (8388608 : Nat) * 536870912 = 4503599627370496 := by
        rw [← pow2_23, ← pow2_29, ← Nat.pow_add, show 23 + 29 = 32 + 20 from rfl, Nat.pow_add, pow2_32, pow2_20]
      have h85 : (8 : Nat) * 536870912 = 4294967296 := by
        rw [show (8 : Nat) = 2 ^ 3 from rfl, ← pow2_29, ← Nat.pow_add, show 3 + 29 = 32 from rfl, pow2_32]
      rw [Nat.add_mul, Nat.add_mul, Nat.mul_assoc, hlo_eq, h83, h85]
    · subst he896
      simp only [show (896 : Nat) ≠ 2047 by omega, show (896 : Nat) ≠ 0 by omega, ↓reduceIte]
      let q := 4194304 + fhi * 4 + lo / 1073741824
      refine ⟨sbit + q, by dsimp only [q]; omega, ?_⟩
      unfold decodeF32 IeeeSameVal
      have hneg' : decide ((sbit + q) / 2147483648 = 1) = neg := by cases neg <;> (dsimp only [sbit, q]; simp only [Bool.false_eq_true, ↓reduceIte, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
      have he32 : ((sbit + q) / 8388608) % 256 = 0 := by cases neg <;> (dsimp only [sbit, q]; simp only [Bool.false_eq_true, ↓reduceIte, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
      have hf32 : (sbit + q) % 8388608 = q := by cases neg <;> (dsimp only [sbit, q]; simp only [Bool.false_eq_true, ↓reduceIte, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
      dsimp only; rw [hneg', he32, hf32]
      simp only [show (0 : Nat) ≠ 255 by omega, ↓reduceIte, show q ≠ 0 by dsimp only [q]; omega, ite_true]
      refine ⟨trivial, by dsimp only [q]; omega, by omega, ?_⟩
      simp only [show (-149 : Int) ≥ ((896 : Nat) : Int) - 1075 by omega, ↓reduceIte]
      rw [show ((-149 : Int) - (((896 : Nat) : Int) - 1075)).toNat = 30 by omega, pow2_30]
      dsimp only [q, f]; omega
    · subst he895
      simp only [show (895 : Nat) ≠ 2047 by omega, show (895 : Nat) ≠ 0 by omega, ↓reduceIte]
      let q := 2097152 + fhi * 2 + lo / 2147483648
      refine ⟨sbit + q, by dsimp only [q]; omega, ?_⟩
      unfold decodeF32 IeeeSameVal
      have hneg' : decide ((sbit + q) / 2147483648 = 1) = neg := by cases neg <;> (dsimp only [sbit, q]; simp only [Bool.false_eq_true, ↓reduceIte, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
      have he32 : ((sbit + q) / 8388608) % 256 = 0 := by cases neg <;> (dsimp only [sbit, q]; simp only [Bool.false_eq_true, ↓reduceIte, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
      have hf32 : (sbit + q) % 8388608 = q := by cases neg <;> (dsimp only [sbit, q]; simp only [Bool.false_eq_true, ↓reduceIte, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
      dsimp only; rw [hneg', he32, hf32]
      simp only [show (0 : Nat) ≠ 255 by omega, ↓reduceIte, show q ≠ 0 by dsimp only [q]; omega, ite_true]
      refine ⟨trivial, by dsimp only [q]; omega, by omega, ?_⟩
      simp only [show (-149 : Int) ≥ ((895 : Nat) : Int) - 1075 by omega, ↓reduceIte]
      have h31 : (2 : Nat) ^ 31 = 2147483648 := by rw [show (31 : Nat) = 30 + 1 from rfl, Nat.pow_add, pow2_30]
      rw [show ((-149 : Int) - (((895 : Nat) : Int) - 1075)).toNat = 31 by omega, h31]
      dsimp only [q, f]; omega
    · simp only [show e ≠ 2047 by omega, show e ≠ 0 by omega, ↓reduceIte]
      let d := 2 ^ (894 - e)
      have hd_pos : 0 < d := pow2_pos _
      have hd_div : 1048576 % d = 0 := by
        have hmul : d * 2 ^ (20 - (894 - e)) = 1048576 := by
          dsimp only [d]; rw [← Nat.pow_add, show (894 - e) + (20 - (894 - e)) = 20 by omega, pow2_20]
        rw [← hmul, Nat.mul_mod_right]
      have hsum_mod : (1048576 + fhi) % d = 0 := by
        rw [Nat.add_mod, hd_div, show fhi % d = 0 from hmod]; simp
      let q := (1048576 + fhi) / d
      have hq_mul : q * d = 1048576 + fhi := by
        have := Nat.div_add_mod (1048576 + fhi) d; rw [hsum_mod, Nat.add_zero, Nat.mul_comm] at this; exact this
      have hq_lo : 1 ≤ q := by
        cases hq : q with
        | zero => rw [hq, Nat.zero_mul] at hq_mul; omega
        | succ _ => omega
      have hq_hi : q < 8388608 := by
        have h1 : q * 1 ≤ q * d := Nat.mul_le_mul_left q hd_pos
        rw [hq_mul] at h1; omega
      refine ⟨sbit + q, by omega, ?_⟩
      unfold decodeF32 IeeeSameVal
      have hneg' : decide ((sbit + q) / 2147483648 = 1) = neg := by cases neg <;> (dsimp only [sbit]; simp only [Bool.false_eq_true, ↓reduceIte, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
      have he32 : ((sbit + q) / 8388608) % 256 = 0 := by cases neg <;> (dsimp only [sbit]; simp only [Bool.false_eq_true, ↓reduceIte, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
      have hf32 : (sbit + q) % 8388608 = q := by cases neg <;> (dsimp only [sbit]; simp only [Bool.false_eq_true, ↓reduceIte, decide_eq_false_iff_not, decide_eq_true_eq]; omega)
      dsimp only; rw [hneg', he32, hf32]
      simp only [show (0 : Nat) ≠ 255 by omega, ↓reduceIte, show q ≠ 0 by omega, ite_true]
      refine ⟨trivial, by omega, by omega, ?_⟩
      simp only [show (-149 : Int) ≥ (e : Int) - 1075 by omega, ↓reduceIte]
      rw [show ((-149 : Int) - ((e : Int) - 1075)).toNat = 926 - e by omega]
      have hsplit : 2 ^ (926 - e) = d * 4294967296 := by
        dsimp only [d]; rw [← pow2_32, ← Nat.pow_add, show (894 - e) + 32 = 926 - e by omega]
      rw [hsplit, ← Nat.mul_assoc, hq_mul]; dsimp only [f]; rw [hlo0, Nat.add_zero]; omega

private theorem decodeF16_nan_iff (u : Nat) (hu : u < 65536) :
    decodeF16 u = .nan ↔ u % 32768 > 31744 := by
  unfold decodeF16; dsimp only
  by_cases he : u / 1024 % 32 = 31
  · simp only [he, ↓reduceIte]
    by_cases hf : u % 1024 = 0
    · simp only [hf, ↓reduceIte]; constructor <;> intro h <;> (try cases h) <;> omega
    · simp only [hf, ↓reduceIte]; exact ⟨fun _ => by omega, fun _ => trivial⟩
  · simp only [he, ↓reduceIte]
    by_cases he0 : u / 1024 % 32 = 0
    · simp only [he0, ↓reduceIte]
      by_cases hf : u % 1024 = 0 <;> simp only [hf, ↓reduceIte] <;>
        (constructor <;> intro h <;> (try cases h) <;> omega)
    · simp only [he0, ↓reduceIte]; constructor <;> intro h <;> (try cases h) <;> omega

private theorem specPow2_eq_nat (k : Nat) : SpecPow2 k = ((2 ^ k : Nat) : Int) := by
  unfold SpecPow2; induction k with
  | zero => rfl
  | succ k ih => rw [Int.pow_succ, Nat.pow_succ, Int.natCast_mul, ih]; rfl

theorem cbor_float_canon_iff (ai hi lo : Int) :
    cbor_checked_cbor_float_canon_p_typed ai hi lo = true ↔ Rfc8949FloatCanon ai hi lo := by
  have cbor_float_canon_arith_iff :
      cbor_checked_cbor_float_canon_p_typed ai hi lo = true ↔ Rfc8949FloatCanonArith ai hi lo := by
    unfold cbor_checked_cbor_float_canon_p_typed Rfc8949FloatCanonArith
    by_cases h25 : ai = 25
    · subst h25
      simp only [↓reduceDIte, fmod_pos_eq _ 32768 (by omega), Bool.and_eq_true, Bool.or_eq_true,
                 decide_eq_true_eq, show (25 : Int) ≠ 26 by omega, show (25 : Int) ≠ 27 by omega,
                 true_and, false_and, or_false]
      exact ⟨fun ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩ => ⟨h1, h2, h3, h4⟩,
             fun ⟨h1, h2, h3, h4⟩ => ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩⟩
    · by_cases h26 : ai = 26
      · subst h26
        simp only [show ¬ ((26 : Int) = 25) by omega, ↓reduceDIte,
                   show ¬ ((26 : Int) = 27) by omega, true_and, false_and, false_or, or_false]
        by_cases hrg : ¬ (hi = 0) ∨ lo < 0 ∨ lo > 4294967295
        · have hor : (((!(decide (hi = 0))) || (decide (lo < 0))) || (decide (lo > 4294967295))) = true := by
            simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]; omega
          simp only [hor, ↓reduceDIte, Bool.false_eq_true, false_iff]; omega
        · have hor : (((!(decide (hi = 0))) || (decide (lo < 0))) || (decide (lo > 4294967295))) = false := by
            simp only [Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_true_eq, decide_eq_false_iff_not]; omega
          simp only [hor, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq _ 8388608 (by omega),
                     fmod_pos_eq _ 256 (by omega), fmod_pos_eq _ 8388608 (by omega)]
          let e := lo / 8388608 % 256
          have hhi : hi = 0 := by omega
          have hlo0 : 0 ≤ lo := by omega
          have hlo1 : lo ≤ 4294967295 := by omega
          by_cases he255 : e = 255
          · simp only [show lo / 8388608 % 256 = 255 from he255, ↓reduceDIte, Bool.false_eq_true, false_iff]; omega
          · by_cases he0 : e = 0
            · rw [dite_eq_right_of_eq_false (eq_false he255), dite_eq_left_of_eq_true (eq_true he0)]
              simp only [decide_eq_true_eq]
              exact ⟨fun h => ⟨hhi, hlo0, hlo1, he255, fun _ => h, fun hc => by omega, fun hc => by omega⟩,
                     fun h => h.2.2.2.2.1 he0⟩
            · by_cases hnorm : 113 ≤ e ∧ e ≤ 142
              · have hcond : ((decide (lo / 8388608 % 256 ≥ 113)) && (decide (lo / 8388608 % 256 ≤ 142))) = true := by
                  simp only [Bool.and_eq_true, decide_eq_true_eq]; exact hnorm
                rw [dite_eq_right_of_eq_false (eq_false he255), dite_eq_right_of_eq_false (eq_false he0),
                    dite_eq_left_of_eq_true (eq_true hcond)]
                simp only [fmod_pos_eq _ 8192 (by omega), Bool.not_eq_true', decide_eq_false_iff_not]
                exact ⟨fun h => ⟨hhi, hlo0, hlo1, he255, fun hc => absurd hc he0, fun _ => h, fun hc => by omega⟩,
                       fun h => h.2.2.2.2.2.1 hnorm⟩
              · have hcond : ((decide (lo / 8388608 % 256 ≥ 113)) && (decide (lo / 8388608 % 256 ≤ 142))) = false := by
                  simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
                by_cases hsub : 103 ≤ e ∧ e ≤ 112
                · have hcond2 : ((decide (lo / 8388608 % 256 ≥ 103)) && (decide (lo / 8388608 % 256 ≤ 112))) = true := by
                    simp only [Bool.and_eq_true, decide_eq_true_eq]; exact hsub
                  have hp := pow2_small_exact (126 - e) (by omega) (by omega)
                  rw [dite_eq_right_of_eq_false (eq_false he255), dite_eq_right_of_eq_false (eq_false he0),
                      dite_eq_right_of_eq_false (eq_false (by rw [hcond]; exact Bool.false_ne_true)),
                      dite_eq_left_of_eq_true (eq_true hcond2)]
                  rw [show cbor_checked_pow2_small_typed (126 - lo / 8388608 % 256) = SpecPow2 (126 - e).toNat from hp.1,
                      dite_eq_left_of_eq_true (eq_true (show SpecPow2 (126 - e).toNat > 0 by omega))]
                  simp only [fmod_pos_eq _ (SpecPow2 (126 - e).toNat) (by omega),
                             Bool.not_eq_true', decide_eq_false_iff_not]
                  exact ⟨fun h => ⟨hhi, hlo0, hlo1, he255, fun hc => absurd hc he0, fun hc => absurd hc hnorm, fun _ => h⟩,
                         fun h => h.2.2.2.2.2.2 hsub⟩
                · have hcond2 : ((decide (lo / 8388608 % 256 ≥ 103)) && (decide (lo / 8388608 % 256 ≤ 112))) = false := by
                    simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
                  rw [dite_eq_right_of_eq_false (eq_false he255), dite_eq_right_of_eq_false (eq_false he0),
                      dite_eq_right_of_eq_false (eq_false (by rw [hcond]; exact Bool.false_ne_true)),
                      dite_eq_right_of_eq_false (eq_false (by rw [hcond2]; exact Bool.false_ne_true))]
                  simp only [true_iff]
                  exact ⟨hhi, hlo0, hlo1, he255, fun hc => absurd hc he0, fun hc => absurd hc hnorm, fun hc => absurd hc hsub⟩
      · by_cases h27 : ai = 27
        · subst h27
          simp only [show ¬ ((27 : Int) = 25) by omega, show ¬ ((27 : Int) = 26) by omega,
                     ↓reduceDIte, true_and, false_and, false_or]
          by_cases hrg : hi < 0 ∨ hi > 4294967295 ∨ lo < 0 ∨ lo > 4294967295
          · have hor : ((((decide (hi < 0)) || (decide (hi > 4294967295))) || (decide (lo < 0))) ||
                        (decide (lo > 4294967295))) = true := by
              simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
            simp only [hor, ↓reduceDIte, Bool.false_eq_true, false_iff]; omega
          · have hor : ((((decide (hi < 0)) || (decide (hi > 4294967295))) || (decide (lo < 0))) ||
                        (decide (lo > 4294967295))) = false := by
              simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
            simp only [hor, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq _ 1048576 (by omega),
                       fmod_pos_eq _ 2048 (by omega), fmod_pos_eq _ 1048576 (by omega)]
            let e := hi / 1048576 % 2048
            have hhi0 : 0 ≤ hi := by omega
            have hhi1 : hi ≤ 4294967295 := by omega
            have hlo0 : 0 ≤ lo := by omega
            have hlo1 : lo ≤ 4294967295 := by omega
            by_cases he2047 : e = 2047
            · rw [dite_eq_left_of_eq_true (eq_true he2047)]; simp only [Bool.false_eq_true, false_iff]
              intro h; exact h.2.2.2.2.1 he2047
            · rw [dite_eq_right_of_eq_false (eq_false he2047)]
              by_cases he0 : e = 0
              · rw [dite_eq_left_of_eq_true (eq_true he0)]; simp only [Bool.or_eq_true, decide_eq_true_eq]
                exact ⟨fun h => ⟨hhi0, hhi1, hlo0, hlo1, he2047, fun _ => h, fun hc => by omega,
                                 fun hc => by omega, fun hc => by omega, fun hc => by omega⟩,
                       fun h => h.2.2.2.2.2.1 he0⟩
              · rw [dite_eq_right_of_eq_false (eq_false he0)]
                by_cases hnorm : 897 ≤ e ∧ e ≤ 1150
                · have hc : ((decide (hi / 1048576 % 2048 ≥ 897)) && (decide (hi / 1048576 % 2048 ≤ 1150))) = true := by
                    simp only [Bool.and_eq_true, decide_eq_true_eq]; exact hnorm
                  rw [dite_eq_left_of_eq_true (eq_true hc)]
                  simp only [fmod_pos_eq _ 536870912 (by omega), Bool.not_eq_true', decide_eq_false_iff_not]
                  exact ⟨fun h => ⟨hhi0, hhi1, hlo0, hlo1, he2047, fun h0 => absurd h0 he0, fun _ => h,
                                   fun h8 => by omega, fun h8 => by omega, fun hs => by omega⟩,
                         fun h => h.2.2.2.2.2.2.1 hnorm⟩
                · have hc : ((decide (hi / 1048576 % 2048 ≥ 897)) && (decide (hi / 1048576 % 2048 ≤ 1150))) = false := by
                    simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
                  rw [dite_eq_right_of_eq_false (eq_false (by rw [hc]; exact Bool.false_ne_true))]
                  by_cases he896 : e = 896
                  · rw [dite_eq_left_of_eq_true (eq_true he896)]
                    simp only [fmod_pos_eq _ 1073741824 (by omega), Bool.not_eq_true', decide_eq_false_iff_not]
                    exact ⟨fun h => ⟨hhi0, hhi1, hlo0, hlo1, he2047, fun h0 => absurd h0 he0, fun hn => absurd hn hnorm,
                                     fun _ => h, fun h8 => by omega, fun hs => by omega⟩,
                           fun h => h.2.2.2.2.2.2.2.1 he896⟩
                  · rw [dite_eq_right_of_eq_false (eq_false he896)]
                    by_cases he895 : e = 895
                    · rw [dite_eq_left_of_eq_true (eq_true he895)]
                      simp only [fmod_pos_eq _ 2147483648 (by omega), Bool.not_eq_true', decide_eq_false_iff_not]
                      exact ⟨fun h => ⟨hhi0, hhi1, hlo0, hlo1, he2047, fun h0 => absurd h0 he0, fun hn => absurd hn hnorm,
                                       fun h8 => absurd h8 he896, fun _ => h, fun hs => by omega⟩,
                             fun h => h.2.2.2.2.2.2.2.2.1 he895⟩
                    · rw [dite_eq_right_of_eq_false (eq_false he895)]
                      by_cases hsub : 874 ≤ e ∧ e ≤ 894
                      · have hc2 : ((decide (hi / 1048576 % 2048 ≥ 874)) && (decide (hi / 1048576 % 2048 ≤ 894))) = true := by
                          simp only [Bool.and_eq_true, decide_eq_true_eq]; exact hsub
                        have hp := pow2_small_exact (894 - e) (by omega) (by omega)
                        rw [dite_eq_left_of_eq_true (eq_true hc2),
                            show cbor_checked_pow2_small_typed (894 - hi / 1048576 % 2048) = SpecPow2 (894 - e).toNat from hp.1,
                            dite_eq_left_of_eq_true (eq_true (show SpecPow2 (894 - e).toNat > 0 by omega))]
                        simp only [fmod_pos_eq _ (SpecPow2 (894 - e).toNat) (by omega),
                                   Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]
                        exact ⟨fun h => ⟨hhi0, hhi1, hlo0, hlo1, he2047, fun h0 => absurd h0 he0, fun hn => absurd hn hnorm,
                                         fun h8 => absurd h8 he896, fun h8 => absurd h8 he895, fun _ => h⟩,
                               fun h => h.2.2.2.2.2.2.2.2.2 hsub⟩
                      · have hc2 : ((decide (hi / 1048576 % 2048 ≥ 874)) && (decide (hi / 1048576 % 2048 ≤ 894))) = false := by
                          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
                        rw [dite_eq_right_of_eq_false (eq_false (by rw [hc2]; exact Bool.false_ne_true))]
                        simp only [true_iff]
                        exact ⟨hhi0, hhi1, hlo0, hlo1, he2047, fun h0 => absurd h0 he0, fun hn => absurd hn hnorm,
                               fun h8 => absurd h8 he896, fun h8 => absurd h8 he895, fun hs => absurd hs hsub⟩
        · simp only [h25, h26, h27, ↓reduceDIte, Bool.false_eq_true, false_and, or_self]
  rw [cbor_float_canon_arith_iff]
  unfold Rfc8949FloatCanonArith Rfc8949FloatCanon
  constructor
  · rintro (⟨h25, hhi, hl0, hl1, hnan⟩ | ⟨h26, hhi, hl0, hl1, he255, he0, hnorm, hsub⟩ |
            ⟨h27, hh0, hh1, hl0, hl1, he2047, he0, hnorm, h896, h895, hsub⟩)
    · refine Or.inl ⟨h25, hhi, hl0, hl1, fun hd => ?_⟩
      have hgt := (decodeF16_nan_iff lo.toNat (by omega)).1 hd
      have hmod : (lo.toNat % 32768 : Int) = lo % 32768 := by omega
      omega
    · refine Or.inr (Or.inl ⟨h26, hhi, hl0, hl1, fun hfits => ?_⟩)
      have hf := (fitsInF16_decodeF32_iff lo.toNat (by omega)).1 hfits
      have he_eq : ((lo.toNat / 8388608 % 256 : Nat) : Int) = lo / 8388608 % 256 := by omega
      have hm_eq : ((lo.toNat % 8388608 : Nat) : Int) = lo % 8388608 := by omega
      rcases hf with h1 | ⟨h1, h2⟩ | ⟨h1, h2, h3⟩ | ⟨h1, h2, h3⟩
      · exact he255 (by omega)
      · have := he0 (by omega); omega
      · exact hnorm ⟨by omega, by omega⟩ (by omega)
      · have hne := hsub ⟨by omega, by omega⟩
        have hk : (126 - lo / 8388608 % 256).toNat = 126 - lo.toNat / 8388608 % 256 := by omega
        rw [hk, specPow2_eq_nat] at hne
        have hmi : lo % 8388608 % ((2 ^ (126 - lo.toNat / 8388608 % 256) : Nat) : Int) =
                   ((lo.toNat % 8388608 % 2 ^ (126 - lo.toNat / 8388608 % 256) : Nat) : Int) := by
          rw [← hm_eq]; exact (Int.natCast_emod _ _).symm
        rw [hmi, h3] at hne; exact hne rfl
    · refine Or.inr (Or.inr ⟨h27, hh0, hh1, hl0, hl1, fun hfits => ?_⟩)
      have hf := (fitsInF32_decodeF64_iff hi.toNat lo.toNat (by omega) (by omega)).1 hfits
      have he_eq : ((hi.toNat / 1048576 % 2048 : Nat) : Int) = hi / 1048576 % 2048 := by omega
      have hfhi_eq : ((hi.toNat % 1048576 : Nat) : Int) = hi % 1048576 := by omega
      rcases hf with h1 | ⟨h1, h2, h3⟩ | ⟨h1, h2, h3⟩ | ⟨h1, h2⟩ | ⟨h1, h2⟩ | ⟨h1, h2, h3, h4⟩
      · exact he2047 (by omega)
      · have := he0 (by omega); omega
      · exact hnorm ⟨by omega, by omega⟩ (by omega)
      · exact h896 (by omega) (by omega)
      · exact h895 (by omega) (by omega)
      · have hne := hsub ⟨by omega, by omega⟩
        rcases hne with hlo_ne | hfhi_ne
        · exact hlo_ne (by omega)
        · have hk : (894 - hi / 1048576 % 2048).toNat = 894 - hi.toNat / 1048576 % 2048 := by omega
          rw [hk, specPow2_eq_nat] at hfhi_ne
          have hfi : hi % 1048576 % ((2 ^ (894 - hi.toNat / 1048576 % 2048) : Nat) : Int) =
                     ((hi.toNat % 1048576 % 2 ^ (894 - hi.toNat / 1048576 % 2048) : Nat) : Int) := by
            rw [← hfhi_eq]; exact (Int.natCast_emod _ _).symm
          rw [hfi, h4] at hfhi_ne; exact hfhi_ne rfl
  · rintro (⟨h25, hhi, hl0, hl1, hnan⟩ | ⟨h26, hhi, hl0, hl1, hnf⟩ | ⟨h27, hh0, hh1, hl0, hl1, hnf⟩)
    · refine Or.inl ⟨h25, hhi, hl0, hl1, ?_⟩
      by_cases hle : lo % 32768 ≤ 31744
      · exact Or.inl hle
      · exact Or.inr (hnan ((decodeF16_nan_iff lo.toNat (by omega)).2 (by omega)))
    · have hiff := fitsInF16_decodeF32_iff lo.toNat (by omega)
      have he_eq : ((lo.toNat / 8388608 % 256 : Nat) : Int) = lo / 8388608 % 256 := by omega
      have hm_eq : ((lo.toNat % 8388608 : Nat) : Int) = lo % 8388608 := by omega
      refine Or.inr (Or.inl ⟨h26, hhi, hl0, hl1, ?_, ?_, ?_, ?_⟩)
      · intro h; exact hnf (hiff.2 (Or.inl (by omega)))
      · intro h
        by_cases hm0 : lo % 8388608 = 0
        · exfalso; exact hnf (hiff.2 (Or.inr (Or.inl ⟨by omega, by omega⟩)))
        · omega
      · intro ⟨h1, h2⟩ hm0; exact hnf (hiff.2 (Or.inr (Or.inr (Or.inl ⟨by omega, by omega, by omega⟩))))
      · intro ⟨h1, h2⟩ hm0
        have hk : (126 - lo / 8388608 % 256).toNat = 126 - lo.toNat / 8388608 % 256 := by omega
        rw [hk, specPow2_eq_nat] at hm0
        have hmi : lo % 8388608 % ((2 ^ (126 - lo.toNat / 8388608 % 256) : Nat) : Int) =
                   ((lo.toNat % 8388608 % 2 ^ (126 - lo.toNat / 8388608 % 256) : Nat) : Int) := by
          rw [← hm_eq]; exact (Int.natCast_emod _ _).symm
        rw [hmi] at hm0
        exact hnf (hiff.2 (Or.inr (Or.inr (Or.inr ⟨by omega, by omega, by omega⟩))))
    · have hiff := fitsInF32_decodeF64_iff hi.toNat lo.toNat (by omega) (by omega)
      have he_eq : ((hi.toNat / 1048576 % 2048 : Nat) : Int) = hi / 1048576 % 2048 := by omega
      have hfhi_eq : ((hi.toNat % 1048576 : Nat) : Int) = hi % 1048576 := by omega
      refine Or.inr (Or.inr ⟨h27, hh0, hh1, hl0, hl1, ?_, ?_, ?_, ?_, ?_, ?_⟩)
      · intro h; exact hnf (hiff.2 (Or.inl (by omega)))
      · intro h
        by_cases h0 : hi % 1048576 = 0 ∧ lo = 0
        · exfalso; exact hnf (hiff.2 (Or.inr (Or.inl ⟨by omega, by omega, by omega⟩)))
        · omega
      · intro ⟨h1, h2⟩ hm0; exact hnf (hiff.2 (Or.inr (Or.inr (Or.inl ⟨by omega, by omega, by omega⟩))))
      · intro h1 hm0; exact hnf (hiff.2 (Or.inr (Or.inr (Or.inr (Or.inl ⟨by omega, by omega⟩)))))
      · intro h1 hm0; exact hnf (hiff.2 (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl ⟨by omega, by omega⟩))))))
      · intro ⟨h1, h2⟩
        by_cases hlo0 : lo = 0
        · right; intro hf0
          have hk : (894 - hi / 1048576 % 2048).toNat = 894 - hi.toNat / 1048576 % 2048 := by omega
          rw [hk, specPow2_eq_nat] at hf0
          have hfi : hi % 1048576 % ((2 ^ (894 - hi.toNat / 1048576 % 2048) : Nat) : Int) =
                     ((hi.toNat % 1048576 % 2 ^ (894 - hi.toNat / 1048576 % 2048) : Nat) : Int) := by
            rw [← hfhi_eq]; exact (Int.natCast_emod _ _).symm
          rw [hfi] at hf0
          exact hnf (hiff.2 (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr ⟨by omega, by omega, by omega, by omega⟩))))))
        · exact Or.inl hlo0


/-! ## Section 2: RFC 3629 UTF-8 Validator (Universal Iff) -/

private theorem utf8_cont_iff (buf : List Int) (i endp lo hi : Int)
    (he : endp ≤ aU8VecLenTyped buf) :
    cbor_checked_utf8_cont_p_typed buf i endp lo hi = true ↔
      (0 ≤ i ∧ i < endp ∧ lo ≤ aU8VecRefTyped buf i ∧ aU8VecRefTyped buf i ≤ hi) := by
  unfold cbor_checked_utf8_cont_p_typed
  by_cases h : 0 ≤ i ∧ i < endp
  · have hcond : (((decide (i ≥ 0)) && (decide (i < endp))) && (decide (i < aU8VecLenTyped buf))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [hcond, ↓reduceDIte, Bool.and_eq_true, decide_eq_true_eq]
    constructor <;> intro hx <;> omega
  · have hcond : (((decide (i ≥ 0)) && (decide (i < endp))) && (decide (i < aU8VecLenTyped buf))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hcond, Bool.false_eq_true, ↓reduceDIte, false_iff]; omega

theorem cbor_utf8_step_iff (buf : List Int) (i endp w : Int) (he : endp ≤ aU8VecLenTyped buf) :
    (w > 0 ∧ cbor_checked_utf8_step_typed buf i endp = w) ↔ Rfc3629CharAt buf i endp w := by
  unfold cbor_checked_utf8_step_typed Rfc3629CharAt
  by_cases hib : 0 ≤ i ∧ i < endp
  · have hoob : (((decide (i < 0)) || (decide (i ≥ endp))) || (decide (i ≥ aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hoob, Bool.false_eq_true, ↓reduceDIte]
    have hb := u8Ref_bounds buf i
    by_cases h1 : aU8VecRefTyped buf i < 128
    · simp only [h1, ↓reduceDIte]; constructor <;> intro h <;> omega
    · by_cases h194 : aU8VecRefTyped buf i < 194
      · simp only [h1, h194, ↓reduceDIte]; constructor <;> intro h <;> omega
      · by_cases h224 : aU8VecRefTyped buf i < 224
        · simp only [h1, h194, h224, ↓reduceDIte]
          by_cases hle : i + 2 ≤ endp
          · simp only [hle, ↓reduceDIte]
            cases hv : cbor_checked_utf8_cont_p_typed buf (i + 1) endp 128 191
            · simp only [Bool.false_eq_true, ↓reduceDIte]
              constructor
              · intro h; omega
              · intro h; exfalso
                have hc := (utf8_cont_iff buf (i + 1) endp 128 191 he).2 ⟨by omega, by omega, by omega, by omega⟩
                rw [hv] at hc; exact Bool.false_ne_true hc
            · have h2 := (utf8_cont_iff buf (i + 1) endp 128 191 he).1 hv
              simp only [↓reduceDIte]; constructor <;> intro h <;> omega
          · simp only [hle, Bool.false_eq_true, ↓reduceDIte]; constructor <;> intro h <;> omega
        · by_cases h240 : aU8VecRefTyped buf i < 240
          · simp only [h1, h194, h224, h240, ↓reduceDIte]
            let lo1 : Int := if _h : aU8VecRefTyped buf i = 224 then 160 else 128
            let hi1 : Int := if _h : aU8VecRefTyped buf i = 237 then 159 else 191
            by_cases hle : i + 3 ≤ endp
            · simp only [hle, ↓reduceDIte]
              cases hv1 : cbor_checked_utf8_cont_p_typed buf (i + 1) endp lo1 hi1
              · simp only [Bool.false_eq_true, ↓reduceDIte]
                constructor
                · intro h; omega
                · intro h; exfalso
                  have h1r : lo1 ≤ aU8VecRefTyped buf (i + 1) ∧ aU8VecRefTyped buf (i + 1) ≤ hi1 := by
                    dsimp only [lo1, hi1]; split <;> split <;> omega
                  have hc := (utf8_cont_iff buf (i + 1) endp lo1 hi1 he).2 ⟨by omega, by omega, h1r.1, h1r.2⟩
                  rw [hv1] at hc; exact Bool.false_ne_true hc
              · simp only [↓reduceDIte]
                cases hv2 : cbor_checked_utf8_cont_p_typed buf (i + 2) endp 128 191
                · simp only [Bool.false_eq_true, ↓reduceDIte]
                  constructor
                  · intro h; omega
                  · intro h; exfalso
                    have hc := (utf8_cont_iff buf (i + 2) endp 128 191 he).2 ⟨by omega, by omega, by omega, by omega⟩
                    rw [hv2] at hc; exact Bool.false_ne_true hc
                · have hc1 := (utf8_cont_iff buf (i + 1) endp lo1 hi1 he).1 hv1
                  have hc2 := (utf8_cont_iff buf (i + 2) endp 128 191 he).1 hv2
                  simp only [↓reduceDIte]; dsimp only [lo1, hi1] at hc1
                  constructor <;> intro h <;> (try split at hc1) <;> (try split at hc1) <;> omega
            · simp only [hle, Bool.false_eq_true, ↓reduceDIte]; constructor <;> intro h <;> omega
          · by_cases h245 : aU8VecRefTyped buf i < 245
            · simp only [h1, h194, h224, h240, h245, ↓reduceDIte]
              let lo1 : Int := if _h : aU8VecRefTyped buf i = 240 then 144 else 128
              let hi1 : Int := if _h : aU8VecRefTyped buf i = 244 then 143 else 191
              by_cases hle : i + 4 ≤ endp
              · simp only [hle, ↓reduceDIte]
                cases hv1 : cbor_checked_utf8_cont_p_typed buf (i + 1) endp lo1 hi1
                · simp only [Bool.false_eq_true, ↓reduceDIte]
                  constructor
                  · intro h; omega
                  · intro h; exfalso
                    have h1r : lo1 ≤ aU8VecRefTyped buf (i + 1) ∧ aU8VecRefTyped buf (i + 1) ≤ hi1 := by
                      dsimp only [lo1, hi1]; split <;> split <;> omega
                    have hc := (utf8_cont_iff buf (i + 1) endp lo1 hi1 he).2 ⟨by omega, by omega, h1r.1, h1r.2⟩
                    rw [hv1] at hc; exact Bool.false_ne_true hc
                · simp only [↓reduceDIte]
                  cases hv2 : cbor_checked_utf8_cont_p_typed buf (i + 2) endp 128 191
                  · simp only [Bool.false_eq_true, ↓reduceDIte]
                    constructor
                    · intro h; omega
                    · intro h; exfalso
                      have hc := (utf8_cont_iff buf (i + 2) endp 128 191 he).2 ⟨by omega, by omega, by omega, by omega⟩
                      rw [hv2] at hc; exact Bool.false_ne_true hc
                  · simp only [↓reduceDIte]
                    cases hv3 : cbor_checked_utf8_cont_p_typed buf (i + 3) endp 128 191
                    · simp only [Bool.false_eq_true, ↓reduceDIte]
                      constructor
                      · intro h; omega
                      · intro h; exfalso
                        have hc := (utf8_cont_iff buf (i + 3) endp 128 191 he).2 ⟨by omega, by omega, by omega, by omega⟩
                        rw [hv3] at hc; exact Bool.false_ne_true hc
                    · have hc1 := (utf8_cont_iff buf (i + 1) endp lo1 hi1 he).1 hv1
                      have hc2 := (utf8_cont_iff buf (i + 2) endp 128 191 he).1 hv2
                      have hc3 := (utf8_cont_iff buf (i + 3) endp 128 191 he).1 hv3
                      simp only [↓reduceDIte]; dsimp only [lo1, hi1] at hc1
                      constructor <;> intro h <;> (try split at hc1) <;> (try split at hc1) <;> omega
              · simp only [hle, Bool.false_eq_true, ↓reduceDIte]; constructor <;> intro h <;> omega
            · simp only [h1, h194, h224, h240, h245, ↓reduceDIte]; constructor <;> intro h <;> omega
  · have hoob : (((decide (i < 0)) || (decide (i ≥ endp))) || (decide (i ≥ aU8VecLenTyped buf))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hoob, ↓reduceDIte]; constructor <;> intro h <;> omega

private theorem utf8_char_det {buf : List Int} {i endp w1 w2 : Int}
    (h1 : Rfc3629CharAt buf i endp w1) (h2 : Rfc3629CharAt buf i endp w2) : w1 = w2 := by
  unfold Rfc3629CharAt at h1 h2; omega

private theorem utf8_loop_iff (k : Nat) :
    ∀ (buf : List Int) (i endp rem : Int) (hrem : 0 ≤ rem),
      rem = (k : Int) → 0 ≤ i → i ≤ endp → endp ≤ aU8VecLenTyped buf → endp - i ≤ rem →
      (cbor_checked_cbor_utf8_loop_typed buf i endp rem hrem = true ↔ Rfc3629Valid buf i endp) := by
  induction k with
  | zero =>
    intro buf i endp rem hrem hk hi0 hie he hdiff
    have heq : i = endp := by omega
    subst heq; rw [cbor_checked_cbor_utf8_loop_typed]
    simp only [Int.le_refl, ↓reduceDIte, decide_true, true_iff]
    exact Rfc3629Valid.empty i
  | succ k ih =>
    intro buf i endp rem hrem hk hi0 hie he hdiff
    rw [cbor_checked_cbor_utf8_loop_typed]
    by_cases hge : i ≥ endp
    · have heq : i = endp := by omega
      subst heq; simp only [Int.le_refl, ↓reduceDIte, decide_true, true_iff]; exact Rfc3629Valid.empty i
    · simp only [hge, show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
      have hst_spec : (cbor_checked_utf8_step_typed buf i endp > 0 ∧
                       cbor_checked_utf8_step_typed buf i endp = cbor_checked_utf8_step_typed buf i endp) ↔
                      Rfc3629CharAt buf i endp (cbor_checked_utf8_step_typed buf i endp) :=
        cbor_utf8_step_iff buf i endp (cbor_checked_utf8_step_typed buf i endp) he
      by_cases hok : cbor_checked_utf8_step_typed buf i endp > 0 ∧
                     cbor_checked_utf8_step_typed buf i endp ≤ endp - i
      · have hct : ((decide (cbor_checked_utf8_step_typed buf i endp > 0)) &&
                    (decide (cbor_checked_utf8_step_typed buf i endp ≤ endp - i))) = true := by
          simp only [Bool.and_eq_true, decide_eq_true_eq]; exact hok
        have hchar : Rfc3629CharAt buf i endp (cbor_checked_utf8_step_typed buf i endp) := hst_spec.1 ⟨hok.1, rfl⟩
        simp only [hct, ↓reduceDIte]
        have htail := ih buf (i + cbor_checked_utf8_step_typed buf i endp) endp (rem - 1) (by omega) (by omega)
                        (by omega) (by omega) he (by omega)
        constructor
        · intro h; exact Rfc3629Valid.cons i endp (cbor_checked_utf8_step_typed buf i endp) hchar (htail.1 h)
        · intro hv; cases hv with
          | empty => omega
          | cons _ _ w hw hrest =>
            have hweq : w = cbor_checked_utf8_step_typed buf i endp := utf8_char_det hw hchar
            subst hweq; exact htail.2 hrest
      · have hcf : ((decide (cbor_checked_utf8_step_typed buf i endp > 0)) &&
                    (decide (cbor_checked_utf8_step_typed buf i endp ≤ endp - i))) = false := by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hcf, Bool.false_eq_true, ↓reduceDIte, false_iff]
        intro hv; cases hv with
        | empty => omega
        | cons _ _ w hw _ =>
          have hst_w := (cbor_utf8_step_iff buf i endp w he).2 hw
          have hle : w ≤ endp - i := by unfold Rfc3629CharAt at hw; omega
          omega

theorem cbor_utf8_valid_iff (buf : List Int) (p endp : Int) :
    cbor_checked_cbor_utf8_valid_p_typed buf p endp = true ↔
      (0 ≤ p ∧ p ≤ endp ∧ endp ≤ aU8VecLenTyped buf ∧ Rfc3629Valid buf p endp) := by
  unfold cbor_checked_cbor_utf8_valid_p_typed
  by_cases hrg : 0 ≤ p ∧ p ≤ endp ∧ endp ≤ aU8VecLenTyped buf
  · have hbad : ((((decide (p < 0)) || (decide (endp < 0))) || (decide (p > endp))) ||
                 (decide (endp > aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hbad, Bool.false_eq_true, ↓reduceDIte]
    have hloop := utf8_loop_iff (endp - p).toNat buf p endp (endp - p) (by omega) (by omega)
                    hrg.1 hrg.2.1 hrg.2.2 (by omega)
    constructor
    · intro h; exact ⟨hrg.1, hrg.2.1, hrg.2.2, hloop.1 h⟩
    · intro h; exact hloop.2 h.2.2.2
  · have hbad : ((((decide (p < 0)) || (decide (endp < 0))) || (decide (p > endp))) ||
                 (decide (endp > aU8VecLenTyped buf))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hbad, ↓reduceDIte, Bool.false_eq_true, false_iff]; omega

/-! ## Section 3: RFC 8949 Section 4.2.1 Bytewise Lexicographical Key Order -/

theorem cbor_bytes_lt_loop_iff (k : Nat) :
    ∀ (buf : List Int) (s1 e1 s2 e2 rem : Int) (hrem : 0 ≤ rem),
      rem = (k : Int) →
      0 ≤ s1 → s1 ≤ e1 → e1 ≤ aU8VecLenTyped buf →
      0 ≤ s2 → s2 ≤ e2 → e2 ≤ aU8VecLenTyped buf →
      e1 - s1 = rem →
      (cbor_checked_bytes_lt_loop_typed buf s1 e1 s2 e2 rem hrem = true ↔
        LexBytesLt buf s1 e1 s2 e2) := by
  induction k with
  | zero =>
    intro buf s1 e1 s2 e2 rem hrem hk hs1 h1 he1 hs2 h2 he2 hdiff
    have heq : s1 = e1 := by omega
    subst heq; rw [cbor_checked_bytes_lt_loop_typed]
    simp only [Int.le_refl, ↓reduceDIte, decide_eq_true_eq]
    constructor
    · intro h; exact LexBytesLt.prefix_lt s1 s2 e2 h
    · intro h; cases h with
      | prefix_lt _ _ _ hlt => exact hlt
      | head_lt _ _ _ _ h1' _ _ => omega
      | head_eq _ _ _ _ h1' _ _ _ => omega
  | succ k ih =>
    intro buf s1 e1 s2 e2 rem hrem hk hs1 h1 he1 hs2 h2 he2 hdiff
    rw [cbor_checked_bytes_lt_loop_typed]
    have hlt1 : s1 < e1 := by omega
    simp only [show ¬ (s1 ≥ e1) by omega, ↓reduceDIte]
    by_cases hge2 : s2 ≥ e2
    · simp only [hge2, ↓reduceDIte, Bool.false_eq_true, false_iff]
      intro h; cases h with
      | prefix_lt => omega
      | head_lt _ _ _ _ _ h2' _ => omega
      | head_eq _ _ _ _ _ h2' _ _ => omega
    · simp only [hge2, show ¬ (rem ≤ 0) by omega, ↓reduceDIte,
                 cbor_get_u8_eq buf s1 hs1 (by omega), cbor_get_u8_eq buf s2 hs2 (by omega)]
      by_cases hb1 : aU8VecRefTyped buf s1 < aU8VecRefTyped buf s2
      · simp only [hb1, ↓reduceDIte, true_iff]
        exact LexBytesLt.head_lt s1 e1 s2 e2 hlt1 (by omega) hb1
      · by_cases hb2 : aU8VecRefTyped buf s1 > aU8VecRefTyped buf s2
        · simp only [hb1, hb2, ↓reduceDIte, Bool.false_eq_true, false_iff]
          intro h; cases h with
          | prefix_lt => omega
          | head_lt _ _ _ _ _ _ hlt => omega
          | head_eq _ _ _ _ _ _ heq _ => omega
        · have hbeq : aU8VecRefTyped buf s1 = aU8VecRefTyped buf s2 := by omega
          simp only [hb1, hb2, ↓reduceDIte]
          have htail := ih buf (s1 + 1) e1 (s2 + 1) e2 (rem - 1) (by omega) (by omega)
                          (by omega) (by omega) he1 (by omega) (by omega) he2 (by omega)
          constructor
          · intro h; exact LexBytesLt.head_eq s1 e1 s2 e2 hlt1 (by omega) hbeq (htail.1 h)
          · intro h; cases h with
            | prefix_lt => omega
            | head_lt _ _ _ _ _ _ hlt => omega
            | head_eq _ _ _ _ _ _ _ ht => exact htail.2 ht

theorem cbor_bytes_lt_iff (buf : List Int) (s1 e1 s2 e2 : Int) :
    cbor_checked_cbor_bytes_lt_p_typed buf s1 e1 s2 e2 = true ↔
      (0 ≤ s1 ∧ s1 ≤ e1 ∧ e1 ≤ aU8VecLenTyped buf ∧
       0 ≤ s2 ∧ s2 ≤ e2 ∧ e2 ≤ aU8VecLenTyped buf ∧
       LexBytesLt buf s1 e1 s2 e2) := by
  unfold cbor_checked_cbor_bytes_lt_p_typed
  by_cases hrg : 0 ≤ s1 ∧ s1 ≤ e1 ∧ e1 ≤ aU8VecLenTyped buf ∧
                 0 ≤ s2 ∧ s2 ≤ e2 ∧ e2 ≤ aU8VecLenTyped buf
  · have hbad : ((((((decide (s1 < 0)) || (decide (e1 < s1))) || (decide (e1 > aU8VecLenTyped buf))) ||
                   (decide (s2 < 0))) || (decide (e2 < s2))) || (decide (e2 > aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hbad, Bool.false_eq_true, ↓reduceDIte]
    have hl := cbor_bytes_lt_loop_iff (e1 - s1).toNat buf s1 e1 s2 e2 (e1 - s1) (by omega) (by omega)
                 hrg.1 hrg.2.1 hrg.2.2.1 hrg.2.2.2.1 hrg.2.2.2.2.1 hrg.2.2.2.2.2 rfl
    constructor
    · intro h; exact ⟨hrg.1, hrg.2.1, hrg.2.2.1, hrg.2.2.2.1, hrg.2.2.2.2.1, hrg.2.2.2.2.2, hl.1 h⟩
    · intro h; exact hl.2 h.2.2.2.2.2.2
  · have hbad : ((((((decide (s1 < 0)) || (decide (e1 < s1))) || (decide (e1 > aU8VecLenTyped buf))) ||
                   (decide (s2 < 0))) || (decide (e2 < s2))) || (decide (e2 > aU8VecLenTyped buf))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hbad, ↓reduceDIte, Bool.false_eq_true, false_iff]; omega

private theorem lex_bytes_lt_irrefl_aux {buf : List Int} {s1 e1 s2 e2 : Int}
    (h : LexBytesLt buf s1 e1 s2 e2) : s1 = s2 → e1 = e2 → False := by
  induction h with
  | prefix_lt _ _ _ hlt => intro hs he; omega
  | head_lt _ _ _ _ _ _ hlt => intro hs _; subst hs; omega
  | head_eq _ _ _ _ _ _ _ _ ih => intro hs he; exact ih (by omega) he

theorem cbor_bytes_lt_rejects_duplicate (buf : List Int) (s e : Int) :
    cbor_checked_cbor_bytes_lt_p_typed buf s e s e = false := by
  cases hv : cbor_checked_cbor_bytes_lt_p_typed buf s e s e
  · rfl
  · exfalso; exact lex_bytes_lt_irrefl_aux ((cbor_bytes_lt_iff buf s e s e).1 hv).2.2.2.2.2.2 rfl rfl

/-! ## Section 4: Head Size, Canonical Encode/Decode Round-Trip & Soundness -/

theorem cbor_head_size_exact (hi lo : Int) :
    (0 ≤ hi ∧ hi ≤ 4294967295 ∧ 0 ≤ lo ∧ lo ≤ 4294967295 →
      (hi = 0 ∧ lo < 24 → cbor_checked_cbor_head_size_typed hi lo = 1) ∧
      (hi = 0 ∧ 24 ≤ lo ∧ lo < 256 → cbor_checked_cbor_head_size_typed hi lo = 2) ∧
      (hi = 0 ∧ 256 ≤ lo ∧ lo < 65536 → cbor_checked_cbor_head_size_typed hi lo = 3) ∧
      (hi = 0 ∧ 65536 ≤ lo → cbor_checked_cbor_head_size_typed hi lo = 5) ∧
      (1 ≤ hi → cbor_checked_cbor_head_size_typed hi lo = 9)) ∧
    ((hi < 0 ∨ hi > 4294967295 ∨ lo < 0 ∨ lo > 4294967295) →
      cbor_checked_cbor_head_size_typed hi lo = 0) := by
  unfold cbor_checked_cbor_head_size_typed
  repeat (first | split | simp_all [Bool.or_eq_true, Bool.or_eq_false_iff]; omega)

private theorem write_be16_read_be16 (out : List Int) (wp v : Int)
    (hwp : 0 ≤ wp) (hfit : wp + 2 ≤ aU8VecLenTyped out) (hv0 : 0 ≤ v) (hv1 : v ≤ 65535) :
    aU8VecLenTyped (cbor_checked_write_be16_typed out wp v) = aU8VecLenTyped out ∧
    cbor_checked_read_be16_typed (cbor_checked_write_be16_typed out wp v) wp = v ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + 2 ≤ j) →
      aU8VecRefTyped (cbor_checked_write_be16_typed out wp v) j = aU8VecRefTyped out j) := by
  unfold cbor_checked_write_be16_typed cbor_checked_read_be16_typed; dsimp only
  simp only [fdiv_pos_eq _ 256 (by omega), fmod_pos_eq _ 256 (by omega)]
  rw [cbor_put_u8_eq out wp (v / 256 % 256) hwp (by omega) (by omega) (by omega),
      cbor_put_u8_eq _ (wp + 1) (v % 256) (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
  have hlen : aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped out wp (v / 256 % 256)) (wp + 1) (v % 256)) =
      aU8VecLenTyped out := by rw [u8Len_set, u8Len_set]
  refine ⟨hlen, ?_, ?_⟩
  · rw [cbor_get_u8_eq _ wp hwp (by rw [hlen]; omega),
        cbor_get_u8_eq _ (wp + 1) (by omega) (by rw [hlen]; omega),
        u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp (by omega),
        u8Ref_set_same _ wp _ hwp (by omega) (by omega) (by omega),
        u8Ref_set_same _ (wp + 1) _ (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
    omega
  · intro j hj ho
    rw [u8Ref_set_ne _ (wp + 1) j _ (by omega) hj (by omega),
        u8Ref_set_ne _ wp j _ hwp hj (by omega)]

private theorem write_be32_read_be32 (out : List Int) (wp v : Int)
    (hwp : 0 ≤ wp) (hfit : wp + 4 ≤ aU8VecLenTyped out) (hv0 : 0 ≤ v) (hv1 : v ≤ 4294967295) :
    aU8VecLenTyped (cbor_checked_write_be32_typed out wp v) = aU8VecLenTyped out ∧
    cbor_checked_read_be32_typed (cbor_checked_write_be32_typed out wp v) wp = v ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + 4 ≤ j) →
      aU8VecRefTyped (cbor_checked_write_be32_typed out wp v) j = aU8VecRefTyped out j) := by
  unfold cbor_checked_write_be32_typed cbor_checked_read_be32_typed; dsimp only
  simp only [fdiv_pos_eq _ 16777216 (by omega), fdiv_pos_eq _ 65536 (by omega),
             fdiv_pos_eq _ 256 (by omega), fmod_pos_eq _ 256 (by omega)]
  let b0 := v / 16777216 % 256
  let b1 := v / 65536 % 256
  let b2 := v / 256 % 256
  let b3 := v % 256
  rw [cbor_put_u8_eq out wp b0 hwp (by omega) (by omega) (by omega),
      cbor_put_u8_eq _ (wp + 1) b1 (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega),
      cbor_put_u8_eq _ (wp + 2) b2 (by omega) (by rw [u8Len_set, u8Len_set]; omega) (by omega) (by omega),
      cbor_put_u8_eq _ (wp + 3) b3 (by omega) (by rw [u8Len_set, u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
  have hlen : aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped out wp b0) (wp + 1) b1) (wp + 2) b2) (wp + 3) b3) =
      aU8VecLenTyped out := by rw [u8Len_set, u8Len_set, u8Len_set, u8Len_set]
  refine ⟨hlen, ?_, ?_⟩
  · rw [cbor_get_u8_eq _ wp hwp (by rw [hlen]; omega),
        cbor_get_u8_eq _ (wp + 1) (by omega) (by rw [hlen]; omega),
        cbor_get_u8_eq _ (wp + 2) (by omega) (by rw [hlen]; omega),
        cbor_get_u8_eq _ (wp + 3) (by omega) (by rw [hlen]; omega),
        u8Ref_set_ne _ (wp + 3) wp _ (by omega) hwp (by omega),
        u8Ref_set_ne _ (wp + 2) wp _ (by omega) hwp (by omega),
        u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp (by omega),
        u8Ref_set_same _ wp _ hwp (by omega) (by omega) (by omega),
        u8Ref_set_ne _ (wp + 3) (wp + 1) _ (by omega) (by omega) (by omega),
        u8Ref_set_ne _ (wp + 2) (wp + 1) _ (by omega) (by omega) (by omega),
        u8Ref_set_same _ (wp + 1) _ (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega),
        u8Ref_set_ne _ (wp + 3) (wp + 2) _ (by omega) (by omega) (by omega),
        u8Ref_set_same _ (wp + 2) _ (by omega) (by rw [u8Len_set, u8Len_set]; omega) (by omega) (by omega),
        u8Ref_set_same _ (wp + 3) _ (by omega) (by rw [u8Len_set, u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
    dsimp only [b0, b1, b2, b3]; omega
  · intro j hj ho
    rw [u8Ref_set_ne _ (wp + 3) j _ (by omega) hj (by omega),
        u8Ref_set_ne _ (wp + 2) j _ (by omega) hj (by omega),
        u8Ref_set_ne _ (wp + 1) j _ (by omega) hj (by omega),
        u8Ref_set_ne _ wp j _ hwp hj (by omega)]

theorem cbor_encode_decode_head_roundtrip (out : List Int) (wp endp mt hi lo : Int) (det : Bool)
    (hmt0 : 0 ≤ mt) (hmt1 : mt ≤ 6)
    (hhi0 : 0 ≤ hi) (hhi1 : hi ≤ 4294967295)
    (hlo0 : 0 ≤ lo) (hlo1 : lo ≤ 4294967295)
    (hwp : 0 ≤ wp)
    (hfit : wp + cbor_checked_cbor_head_size_typed hi lo ≤ endp)
    (hend : endp ≤ aU8VecLenTyped out) :
    let buf := cbor_checked_cbor_encode_head_typed out wp mt hi lo
    let sz := cbor_checked_cbor_head_size_typed hi lo
    aU8VecLenTyped buf = aU8VecLenTyped out ∧
    (∃ ai, Rfc8949CanonAi ai hi lo ∧
      cbor_checked_cbor_decode_head_typed buf wp endp det =
        CborCheckedCborheadres.cbor_checked_cborheadres mt ai hi lo (wp + sz)) ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + sz ≤ j) → aU8VecRefTyped buf j = aU8VecRefTyped out j) := by
  have hsz := (cbor_head_size_exact hi lo).1 ⟨hhi0, hhi1, hlo0, hlo1⟩
  by_cases hc1 : hi = 0 ∧ lo < 24
  · have hs : cbor_checked_cbor_head_size_typed hi lo = 1 := hsz.1 hc1
    rw [hs] at hfit
    have hhi : hi = 0 := hc1.1; subst hhi
    dsimp only; rw [hs]
    have henc : cbor_checked_cbor_encode_head_typed out wp mt 0 lo = aU8VecSetTyped out wp (mt * 32 + lo) := by
      unfold cbor_checked_cbor_encode_head_typed; dsimp only
      rw [hs, show (((((decide (mt < 0)) || (decide (mt > 6))) || (decide ((1 : Int) = 0))) ||
                     (decide (wp < 0))) || (decide ((1 : Int) > aU8VecLenTyped out - wp))) = false by
                simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega]
      simp only [Bool.false_eq_true, ↓reduceDIte]
      exact cbor_put_u8_eq out wp (mt * 32 + lo) hwp (by omega) (by omega) (by omega)
    rw [henc, u8Len_set]
    refine ⟨rfl, ⟨lo, ⟨by omega, by omega, hlo0, hlo1, Or.inl ⟨by omega, by omega, rfl, rfl⟩⟩, ?_⟩,
            fun j hj ho => u8Ref_set_ne out wp j _ hwp hj (by omega)⟩
    unfold cbor_checked_cbor_decode_head_typed
    have hoob : (((((decide (wp < 0)) || (decide (endp < 0))) || (decide (endp > aU8VecLenTyped (aU8VecSetTyped out wp (mt * 32 + lo))))) ||
                  (decide (wp ≥ endp))) || (decide (wp ≥ aU8VecLenTyped (aU8VecSetTyped out wp (mt * 32 + lo))))) = false := by
      rw [u8Len_set]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    rw [hoob]; simp only [Bool.false_eq_true, ↓reduceDIte]
    rw [u8Ref_set_same out wp _ hwp (by omega) (by omega) (by omega)]
    simp only [fdiv_pos_eq _ 32 (by omega), fmod_pos_eq _ 32 (by omega),
               show (mt * 32 + lo) / 32 = mt by omega, show (mt * 32 + lo) % 32 = lo by omega,
               show lo ≤ 23 by omega, ↓reduceDIte]
  · by_cases hc2 : hi = 0 ∧ 24 ≤ lo ∧ lo < 256
    · have hs : cbor_checked_cbor_head_size_typed hi lo = 2 := hsz.2.1 hc2
      have hhi : hi = 0 := hc2.1; subst hhi
      dsimp only; rw [hs]
      have henc : cbor_checked_cbor_encode_head_typed out wp mt 0 lo =
          aU8VecSetTyped (aU8VecSetTyped out wp (mt * 32 + 24)) (wp + 1) lo := by
        unfold cbor_checked_cbor_encode_head_typed; dsimp only
        rw [hs, show (((((decide (mt < 0)) || (decide (mt > 6))) || (decide ((2 : Int) = 0))) ||
                       (decide (wp < 0))) || (decide ((2 : Int) > aU8VecLenTyped out - wp))) = false by
                  simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega]
        simp only [Bool.false_eq_true, show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte]
        rw [cbor_put_u8_eq out wp (mt * 32 + 24) hwp (by omega) (by omega) (by omega),
            cbor_put_u8_eq _ (wp + 1) lo (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
      rw [henc, u8Len_set, u8Len_set]
      refine ⟨rfl, ⟨24, ⟨by omega, by omega, hlo0, hlo1, Or.inr (Or.inl ⟨rfl, rfl, by omega, by omega⟩)⟩, ?_⟩, ?_⟩
      · unfold cbor_checked_cbor_decode_head_typed
        have hoob : (((((decide (wp < 0)) || (decide (endp < 0))) ||
                       (decide (endp > aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped out wp (mt * 32 + 24)) (wp + 1) lo)))) ||
                      (decide (wp ≥ endp))) ||
                     (decide (wp ≥ aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped out wp (mt * 32 + 24)) (wp + 1) lo)))) = false := by
          rw [u8Len_set, u8Len_set]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        rw [hoob]; simp only [Bool.false_eq_true, ↓reduceDIte]
        rw [u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp (by omega),
            u8Ref_set_same out wp _ hwp (by omega) (by omega) (by omega),
            cbor_get_u8_eq _ (wp + 1) (by omega) (by rw [u8Len_set, u8Len_set]; omega),
            u8Ref_set_same _ (wp + 1) lo (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
        simp only [fdiv_pos_eq _ 32 (by omega), fmod_pos_eq _ 32 (by omega),
                   show (mt * 32 + 24) / 32 = mt by omega, show (mt * 32 + 24) % 32 = 24 by omega,
                   show ¬ ((24 : Int) ≤ 23) by omega, show ¬ (endp - wp < 2) by omega,
                   show ¬ (mt = 7) by omega, show ¬ (lo < 24) by omega, Bool.false_eq_true, ↓reduceDIte]
        cases det <;> simp
      · intro j hj ho
        rw [u8Ref_set_ne _ (wp + 1) j _ (by omega) hj (by omega), u8Ref_set_ne _ wp j _ hwp hj (by omega)]
    · by_cases hc3 : hi = 0 ∧ 256 ≤ lo ∧ lo < 65536
      · have hs : cbor_checked_cbor_head_size_typed hi lo = 3 := hsz.2.2.1 hc3
        have hhi : hi = 0 := hc3.1; subst hhi
        dsimp only; rw [hs]
        let o0 := aU8VecSetTyped out wp (mt * 32 + 25)
        have henc : cbor_checked_cbor_encode_head_typed out wp mt 0 lo =
            cbor_checked_write_be16_typed o0 (wp + 1) lo := by
          unfold cbor_checked_cbor_encode_head_typed; dsimp only
          rw [hs, show (((((decide (mt < 0)) || (decide (mt > 6))) || (decide ((3 : Int) = 0))) ||
                         (decide (wp < 0))) || (decide ((3 : Int) > aU8VecLenTyped out - wp))) = false by
                    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega]
          simp only [Bool.false_eq_true, show ¬ ((3 : Int) = 1) by omega, show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte]
          rw [cbor_put_u8_eq out wp (mt * 32 + 25) hwp (by omega) (by omega) (by omega)]
        have hbe := write_be16_read_be16 o0 (wp + 1) lo (by omega) (by dsimp only [o0]; rw [u8Len_set]; omega) (by omega) (by omega)
        have hlen : aU8VecLenTyped (cbor_checked_write_be16_typed o0 (wp + 1) lo) = aU8VecLenTyped out := by
          rw [hbe.1]; dsimp only [o0]; rw [u8Len_set]
        rw [henc]
        refine ⟨hlen, ⟨25, ⟨by omega, by omega, hlo0, hlo1, Or.inr (Or.inr (Or.inl ⟨rfl, rfl, by omega, by omega⟩))⟩, ?_⟩, ?_⟩
        · unfold cbor_checked_cbor_decode_head_typed
          have hoob : (((((decide (wp < 0)) || (decide (endp < 0))) ||
                         (decide (endp > aU8VecLenTyped (cbor_checked_write_be16_typed o0 (wp + 1) lo)))) ||
                        (decide (wp ≥ endp))) ||
                       (decide (wp ≥ aU8VecLenTyped (cbor_checked_write_be16_typed o0 (wp + 1) lo)))) = false := by
            rw [hlen]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
          rw [hoob]; simp only [Bool.false_eq_true, ↓reduceDIte]
          rw [hbe.2.2 wp hwp (Or.inl (by omega)), u8Ref_set_same out wp _ hwp (by omega) (by omega) (by omega), hbe.2.1]
          simp only [fdiv_pos_eq _ 32 (by omega), fmod_pos_eq _ 32 (by omega),
                     show (mt * 32 + 25) / 32 = mt by omega, show (mt * 32 + 25) % 32 = 25 by omega,
                     show ¬ ((25 : Int) ≤ 23) by omega, show ¬ ((25 : Int) = 24) by omega,
                     show ¬ (endp - wp < 3) by omega, show ¬ (mt = 7) by omega,
                     show ¬ (lo < 256) by omega, Bool.false_eq_true, ↓reduceDIte]
          cases det <;> simp
        · intro j hj ho
          rw [hbe.2.2 j hj (by omega)]; dsimp only [o0]; exact u8Ref_set_ne out wp j _ hwp hj (by omega)
      · by_cases hc4 : hi = 0 ∧ 65536 ≤ lo
        · have hs : cbor_checked_cbor_head_size_typed hi lo = 5 := hsz.2.2.2.1 hc4
          have hhi : hi = 0 := hc4.1; subst hhi
          dsimp only; rw [hs]
          let o0 := aU8VecSetTyped out wp (mt * 32 + 26)
          have henc : cbor_checked_cbor_encode_head_typed out wp mt 0 lo =
              cbor_checked_write_be32_typed o0 (wp + 1) lo := by
            unfold cbor_checked_cbor_encode_head_typed; dsimp only
            rw [hs, show (((((decide (mt < 0)) || (decide (mt > 6))) || (decide ((5 : Int) = 0))) ||
                           (decide (wp < 0))) || (decide ((5 : Int) > aU8VecLenTyped out - wp))) = false by
                      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega]
            simp only [Bool.false_eq_true, show ¬ ((5 : Int) = 1) by omega, show ¬ ((5 : Int) = 2) by omega,
                       show ¬ ((5 : Int) = 3) by omega, ↓reduceDIte]
            rw [cbor_put_u8_eq out wp (mt * 32 + 26) hwp (by omega) (by omega) (by omega)]
          have hbe := write_be32_read_be32 o0 (wp + 1) lo (by omega) (by dsimp only [o0]; rw [u8Len_set]; omega) (by omega) hlo1
          have hlen : aU8VecLenTyped (cbor_checked_write_be32_typed o0 (wp + 1) lo) = aU8VecLenTyped out := by
            rw [hbe.1]; dsimp only [o0]; rw [u8Len_set]
          rw [henc]
          refine ⟨hlen, ⟨26, ⟨by omega, by omega, hlo0, hlo1, Or.inr (Or.inr (Or.inr (Or.inl ⟨rfl, rfl, by omega⟩)))⟩, ?_⟩, ?_⟩
          · unfold cbor_checked_cbor_decode_head_typed
            have hoob : (((((decide (wp < 0)) || (decide (endp < 0))) ||
                           (decide (endp > aU8VecLenTyped (cbor_checked_write_be32_typed o0 (wp + 1) lo)))) ||
                          (decide (wp ≥ endp))) ||
                         (decide (wp ≥ aU8VecLenTyped (cbor_checked_write_be32_typed o0 (wp + 1) lo)))) = false := by
              rw [hlen]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
            rw [hoob]; simp only [Bool.false_eq_true, ↓reduceDIte]
            rw [hbe.2.2 wp hwp (Or.inl (by omega)), u8Ref_set_same out wp _ hwp (by omega) (by omega) (by omega), hbe.2.1]
            simp only [fdiv_pos_eq _ 32 (by omega), fmod_pos_eq _ 32 (by omega),
                       show (mt * 32 + 26) / 32 = mt by omega, show (mt * 32 + 26) % 32 = 26 by omega,
                       show ¬ ((26 : Int) ≤ 23) by omega, show ¬ ((26 : Int) = 24) by omega,
                       show ¬ ((26 : Int) = 25) by omega, show ¬ (endp - wp < 5) by omega,
                       show ¬ (mt = 7) by omega, show ¬ (lo < 65536) by omega, Bool.false_eq_true, ↓reduceDIte]
            cases det <;> simp
          · intro j hj ho
            rw [hbe.2.2 j hj (by omega)]; dsimp only [o0]; exact u8Ref_set_ne out wp j _ hwp hj (by omega)
        · have hhi_pos : 1 ≤ hi := by omega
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
            simp only [Bool.false_eq_true, show ¬ ((9 : Int) = 1) by omega, show ¬ ((9 : Int) = 2) by omega,
                       show ¬ ((9 : Int) = 3) by omega, show ¬ ((9 : Int) = 5) by omega, ↓reduceDIte]
            rw [cbor_put_u8_eq out wp (mt * 32 + 27) hwp (by omega) (by omega) (by omega)]
          have hbe1 := write_be32_read_be32 o0 (wp + 1) hi (by omega) (by dsimp only [o0]; rw [u8Len_set]; omega) hhi0 hhi1
          have hlen1 : aU8VecLenTyped o1 = aU8VecLenTyped out := by dsimp only [o1]; rw [hbe1.1]; dsimp only [o0]; rw [u8Len_set]
          have hbe2 := write_be32_read_be32 o1 (wp + 5) lo (by omega) (by rw [hlen1]; omega) hlo0 hlo1
          have hlen2 : aU8VecLenTyped (cbor_checked_write_be32_typed o1 (wp + 5) lo) = aU8VecLenTyped out := by
            rw [hbe2.1, hlen1]
          rw [henc]
          refine ⟨hlen2, ⟨27, ⟨hhi0, hhi1, hlo0, hlo1, Or.inr (Or.inr (Or.inr (Or.inr ⟨rfl, hhi_pos⟩)))⟩, ?_⟩, ?_⟩
          · unfold cbor_checked_cbor_decode_head_typed
            have hoob : (((((decide (wp < 0)) || (decide (endp < 0))) ||
                           (decide (endp > aU8VecLenTyped (cbor_checked_write_be32_typed o1 (wp + 5) lo)))) ||
                          (decide (wp ≥ endp))) ||
                         (decide (wp ≥ aU8VecLenTyped (cbor_checked_write_be32_typed o1 (wp + 5) lo)))) = false := by
              rw [hlen2]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
            rw [hoob]; simp only [Bool.false_eq_true, ↓reduceDIte]
            have hread_ib : aU8VecRefTyped (cbor_checked_write_be32_typed o1 (wp + 5) lo) wp = mt * 32 + 27 := by
              rw [hbe2.2.2 wp hwp (Or.inl (by omega))]; dsimp only [o1]
              rw [hbe1.2.2 wp hwp (Or.inl (by omega))]; dsimp only [o0]
              exact u8Ref_set_same out wp _ hwp (by omega) (by omega) (by omega)
            have hread_hi : cbor_checked_read_be32_typed (cbor_checked_write_be32_typed o1 (wp + 5) lo) (wp + 1) = hi := by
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
            simp only [fdiv_pos_eq _ 32 (by omega), fmod_pos_eq _ 32 (by omega),
                       show (mt * 32 + 27) / 32 = mt by omega, show (mt * 32 + 27) % 32 = 27 by omega,
                       show ¬ ((27 : Int) ≤ 23) by omega, show ¬ ((27 : Int) = 24) by omega,
                       show ¬ ((27 : Int) = 25) by omega, show ¬ ((27 : Int) = 26) by omega,
                       show ¬ (endp - wp < 9) by omega, show ¬ (mt = 7) by omega,
                       show ¬ (hi = 0) by omega, Bool.false_eq_true, ↓reduceDIte]
            cases det <;> simp
          · intro j hj ho
            rw [hbe2.2.2 j hj (by omega)]; dsimp only [o1]
            rw [hbe1.2.2 j hj (by omega)]; dsimp only [o0]
            exact u8Ref_set_ne out wp j _ hwp hj (by omega)

private theorem put_head5_slots (stk : List Int) (mt ai hi lo npos : Int)
    (hlen : 5 ≤ aI64VecLenTyped stk) :
    let s := cbor_checked_put_head5_typed stk mt ai hi lo npos
    aI64VecLenTyped s = aI64VecLenTyped stk ∧
    aI64VecRefTyped s 0 = mt ∧ aI64VecRefTyped s 1 = ai ∧
    aI64VecRefTyped s 2 = hi ∧ aI64VecRefTyped s 3 = lo ∧ aI64VecRefTyped s 4 = npos ∧
    (∀ j, 5 ≤ j → aI64VecRefTyped s j = aI64VecRefTyped stk j) := by
  unfold cbor_checked_put_head5_typed; dsimp only
  rw [cbor_put_i64_eq stk 0 mt (by omega) (by omega),
      cbor_put_i64_eq _ 1 ai (by omega) (by rw [i64Len_set]; omega),
      cbor_put_i64_eq _ 2 hi (by omega) (by rw [i64Len_set, i64Len_set]; omega),
      cbor_put_i64_eq _ 3 lo (by omega) (by rw [i64Len_set, i64Len_set, i64Len_set]; omega),
      cbor_put_i64_eq _ 4 npos (by omega) (by rw [i64Len_set, i64Len_set, i64Len_set, i64Len_set]; omega)]
  refine ⟨by rw [i64Len_set, i64Len_set, i64Len_set, i64Len_set, i64Len_set],
          ?_, ?_, ?_, ?_, ?_, ?_⟩
  · rw [i64Ref_set_ne _ 4 0 _ (by omega) (by omega) (by omega),
        i64Ref_set_ne _ 3 0 _ (by omega) (by omega) (by omega),
        i64Ref_set_ne _ 2 0 _ (by omega) (by omega) (by omega),
        i64Ref_set_ne _ 1 0 _ (by omega) (by omega) (by omega),
        i64Ref_set_same _ 0 _ (by omega) (by omega)]
  · rw [i64Ref_set_ne _ 4 1 _ (by omega) (by omega) (by omega),
        i64Ref_set_ne _ 3 1 _ (by omega) (by omega) (by omega),
        i64Ref_set_ne _ 2 1 _ (by omega) (by omega) (by omega),
        i64Ref_set_same _ 1 _ (by omega) (by rw [i64Len_set]; omega)]
  · rw [i64Ref_set_ne _ 4 2 _ (by omega) (by omega) (by omega),
        i64Ref_set_ne _ 3 2 _ (by omega) (by omega) (by omega),
        i64Ref_set_same _ 2 _ (by omega) (by rw [i64Len_set, i64Len_set]; omega)]
  · rw [i64Ref_set_ne _ 4 3 _ (by omega) (by omega) (by omega),
        i64Ref_set_same _ 3 _ (by omega) (by rw [i64Len_set, i64Len_set, i64Len_set]; omega)]
  · rw [i64Ref_set_same _ 4 _ (by omega) (by rw [i64Len_set, i64Len_set, i64Len_set, i64Len_set]; omega)]
  · intro j hj
    rw [i64Ref_set_ne _ 4 j _ (by omega) (by omega) (by omega),
        i64Ref_set_ne _ 3 j _ (by omega) (by omega) (by omega),
        i64Ref_set_ne _ 2 j _ (by omega) (by omega) (by omega),
        i64Ref_set_ne _ 1 j _ (by omega) (by omega) (by omega),
        i64Ref_set_ne _ 0 j _ (by omega) (by omega) (by omega)]

theorem cbor_decode_head_into_equiv (buf : List Int) (pos endp : Int) (det : Bool) (stk : List Int)
    (hlen : 5 ≤ aI64VecLenTyped stk) :
    let h := cbor_checked_cbor_decode_head_typed buf pos endp det
    let s := cbor_checked_cbor_decode_head_into_typed buf pos endp det stk
    aI64VecLenTyped s = aI64VecLenTyped stk ∧
    CborCheckedCborheadres.cbor_checked_cborheadres
      (aI64VecRefTyped s 0) (aI64VecRefTyped s 1) (aI64VecRefTyped s 2)
      (aI64VecRefTyped s 3) (aI64VecRefTyped s 4) = h ∧
    (∀ j, 5 ≤ j → aI64VecRefTyped s j = aI64VecRefTyped stk j) := by
  have hput : ∀ a b c d e,
      aI64VecLenTyped (cbor_checked_put_head5_typed stk a b c d e) = aI64VecLenTyped stk ∧
      CborCheckedCborheadres.cbor_checked_cborheadres
        (aI64VecRefTyped (cbor_checked_put_head5_typed stk a b c d e) 0)
        (aI64VecRefTyped (cbor_checked_put_head5_typed stk a b c d e) 1)
        (aI64VecRefTyped (cbor_checked_put_head5_typed stk a b c d e) 2)
        (aI64VecRefTyped (cbor_checked_put_head5_typed stk a b c d e) 3)
        (aI64VecRefTyped (cbor_checked_put_head5_typed stk a b c d e) 4) =
        CborCheckedCborheadres.cbor_checked_cborheadres a b c d e ∧
      (∀ j, 5 ≤ j → aI64VecRefTyped (cbor_checked_put_head5_typed stk a b c d e) j = aI64VecRefTyped stk j) := by
    intro a b c d e
    have hp := put_head5_slots stk a b c d e hlen
    exact ⟨hp.1, by rw [hp.2.1, hp.2.2.1, hp.2.2.2.1, hp.2.2.2.2.1, hp.2.2.2.2.2.1], hp.2.2.2.2.2.2⟩
  unfold cbor_checked_cbor_decode_head_typed cbor_checked_cbor_decode_head_into_typed; dsimp only
  by_cases hoob : (((((decide (pos < 0)) || (decide (endp < 0))) || (decide (endp > aU8VecLenTyped buf))) ||
                    (decide (pos ≥ endp))) || (decide (pos ≥ aU8VecLenTyped buf))) = true
  · rw [dite_eq_left_of_eq_true (eq_true hoob), dite_eq_left_of_eq_true (eq_true hoob)]; exact hput _ _ _ _ _
  · rw [dite_eq_right_of_eq_false (eq_false hoob), dite_eq_right_of_eq_false (eq_false hoob)]
    let ai := (aU8VecRefTyped buf pos).fmod 32
    by_cases h23 : ai ≤ 23
    · rw [dite_eq_left_of_eq_true (eq_true h23), dite_eq_left_of_eq_true (eq_true h23)]; exact hput _ _ _ _ _
    · rw [dite_eq_right_of_eq_false (eq_false h23), dite_eq_right_of_eq_false (eq_false h23)]
      by_cases h24 : ai = 24
      · rw [dite_eq_left_of_eq_true (eq_true h24), dite_eq_left_of_eq_true (eq_true h24)]
        by_cases hr : endp - pos < 2
        · rw [dite_eq_left_of_eq_true (eq_true hr), dite_eq_left_of_eq_true (eq_true hr)]; exact hput _ _ _ _ _
        · rw [dite_eq_right_of_eq_false (eq_false hr), dite_eq_right_of_eq_false (eq_false hr)]
          by_cases hm7 : (if _h : (aU8VecRefTyped buf pos).fdiv 32 = 7 then if _h : det = true then !(cbor_checked_cbor_simple_valid_p_typed 24 (cbor_checked_get_u8_typed buf (pos + 1))) else false else false) = true
          · rw [dite_eq_left_of_eq_true (eq_true hm7), dite_eq_left_of_eq_true (eq_true hm7)]; exact hput _ _ _ _ _
          · rw [dite_eq_right_of_eq_false (eq_false hm7), dite_eq_right_of_eq_false (eq_false hm7)]
            by_cases hc : (det && !(decide ((aU8VecRefTyped buf pos).fdiv 32 = 7)) && decide (cbor_checked_get_u8_typed buf (pos + 1) < 24)) = true
            · rw [dite_eq_left_of_eq_true (eq_true hc), dite_eq_left_of_eq_true (eq_true hc)]; exact hput _ _ _ _ _
            · rw [dite_eq_right_of_eq_false (eq_false hc), dite_eq_right_of_eq_false (eq_false hc)]; exact hput _ _ _ _ _
      · rw [dite_eq_right_of_eq_false (eq_false h24), dite_eq_right_of_eq_false (eq_false h24)]
        by_cases h25 : ai = 25
        · rw [dite_eq_left_of_eq_true (eq_true h25), dite_eq_left_of_eq_true (eq_true h25)]
          by_cases hr : endp - pos < 3
          · rw [dite_eq_left_of_eq_true (eq_true hr), dite_eq_left_of_eq_true (eq_true hr)]; exact hput _ _ _ _ _
          · rw [dite_eq_right_of_eq_false (eq_false hr), dite_eq_right_of_eq_false (eq_false hr)]
            by_cases hm7 : (if _h : (aU8VecRefTyped buf pos).fdiv 32 = 7 then if _h : det = true then !(cbor_checked_cbor_float_canon_p_typed 25 0 (cbor_checked_read_be16_typed buf (pos + 1))) else false else false) = true
            · rw [dite_eq_left_of_eq_true (eq_true hm7), dite_eq_left_of_eq_true (eq_true hm7)]; exact hput _ _ _ _ _
            · rw [dite_eq_right_of_eq_false (eq_false hm7), dite_eq_right_of_eq_false (eq_false hm7)]
              by_cases hc : (det && !(decide ((aU8VecRefTyped buf pos).fdiv 32 = 7)) && decide (cbor_checked_read_be16_typed buf (pos + 1) < 256)) = true
              · rw [dite_eq_left_of_eq_true (eq_true hc), dite_eq_left_of_eq_true (eq_true hc)]; exact hput _ _ _ _ _
              · rw [dite_eq_right_of_eq_false (eq_false hc), dite_eq_right_of_eq_false (eq_false hc)]; exact hput _ _ _ _ _
        · rw [dite_eq_right_of_eq_false (eq_false h25), dite_eq_right_of_eq_false (eq_false h25)]
          by_cases h26 : ai = 26
          · rw [dite_eq_left_of_eq_true (eq_true h26), dite_eq_left_of_eq_true (eq_true h26)]
            by_cases hr : endp - pos < 5
            · rw [dite_eq_left_of_eq_true (eq_true hr), dite_eq_left_of_eq_true (eq_true hr)]; exact hput _ _ _ _ _
            · rw [dite_eq_right_of_eq_false (eq_false hr), dite_eq_right_of_eq_false (eq_false hr)]
              by_cases hm7 : (if _h : (aU8VecRefTyped buf pos).fdiv 32 = 7 then if _h : det = true then !(cbor_checked_cbor_float_canon_p_typed 26 0 (cbor_checked_read_be32_typed buf (pos + 1))) else false else false) = true
              · rw [dite_eq_left_of_eq_true (eq_true hm7), dite_eq_left_of_eq_true (eq_true hm7)]; exact hput _ _ _ _ _
              · rw [dite_eq_right_of_eq_false (eq_false hm7), dite_eq_right_of_eq_false (eq_false hm7)]
                by_cases hc : (det && !(decide ((aU8VecRefTyped buf pos).fdiv 32 = 7)) && decide (cbor_checked_read_be32_typed buf (pos + 1) < 65536)) = true
                · rw [dite_eq_left_of_eq_true (eq_true hc), dite_eq_left_of_eq_true (eq_true hc)]; exact hput _ _ _ _ _
                · rw [dite_eq_right_of_eq_false (eq_false hc), dite_eq_right_of_eq_false (eq_false hc)]; exact hput _ _ _ _ _
          · rw [dite_eq_right_of_eq_false (eq_false h26), dite_eq_right_of_eq_false (eq_false h26)]
            by_cases h27 : ai = 27
            · rw [dite_eq_left_of_eq_true (eq_true h27), dite_eq_left_of_eq_true (eq_true h27)]
              by_cases hr : endp - pos < 9
              · rw [dite_eq_left_of_eq_true (eq_true hr), dite_eq_left_of_eq_true (eq_true hr)]; exact hput _ _ _ _ _
              · rw [dite_eq_right_of_eq_false (eq_false hr), dite_eq_right_of_eq_false (eq_false hr)]
                by_cases hm7 : (if _h : (aU8VecRefTyped buf pos).fdiv 32 = 7 then if _h : det = true then !(cbor_checked_cbor_float_canon_p_typed 27 (cbor_checked_read_be32_typed buf (pos + 1)) (cbor_checked_read_be32_typed buf (pos + 5))) else false else false) = true
                · rw [dite_eq_left_of_eq_true (eq_true hm7), dite_eq_left_of_eq_true (eq_true hm7)]; exact hput _ _ _ _ _
                · rw [dite_eq_right_of_eq_false (eq_false hm7), dite_eq_right_of_eq_false (eq_false hm7)]
                  by_cases hc : (det && !(decide ((aU8VecRefTyped buf pos).fdiv 32 = 7)) && decide (cbor_checked_read_be32_typed buf (pos + 1) = 0)) = true
                  · rw [dite_eq_left_of_eq_true (eq_true hc), dite_eq_left_of_eq_true (eq_true hc)]; exact hput _ _ _ _ _
                  · rw [dite_eq_right_of_eq_false (eq_false hc), dite_eq_right_of_eq_false (eq_false hc)]; exact hput _ _ _ _ _
            · rw [dite_eq_right_of_eq_false (eq_false h27), dite_eq_right_of_eq_false (eq_false h27)]
              by_cases h30 : ai ≤ 30
              · rw [dite_eq_left_of_eq_true (eq_true h30), dite_eq_left_of_eq_true (eq_true h30)]; exact hput _ _ _ _ _
              · rw [dite_eq_right_of_eq_false (eq_false h30), dite_eq_right_of_eq_false (eq_false h30)]
                by_cases h31 : (det || decide ((aU8VecRefTyped buf pos).fdiv 32 = 0) || decide ((aU8VecRefTyped buf pos).fdiv 32 = 1) || decide ((aU8VecRefTyped buf pos).fdiv 32 = 6)) = true
                · rw [dite_eq_left_of_eq_true (eq_true h31), dite_eq_left_of_eq_true (eq_true h31)]; exact hput _ _ _ _ _
                · rw [dite_eq_right_of_eq_false (eq_false h31), dite_eq_right_of_eq_false (eq_false h31)]; exact hput _ _ _ _ _

private theorem read_be16_bounds (buf : List Int) (p : Int) :
    0 ≤ cbor_checked_read_be16_typed buf p ∧ cbor_checked_read_be16_typed buf p ≤ 65535 := by
  unfold cbor_checked_read_be16_typed cbor_checked_get_u8_typed
  have h0 := u8Ref_bounds buf p; have h1 := u8Ref_bounds buf (p + 1)
  split <;> split <;> omega

private theorem read_be32_bounds (buf : List Int) (p : Int) :
    0 ≤ cbor_checked_read_be32_typed buf p ∧ cbor_checked_read_be32_typed buf p ≤ 4294967295 := by
  unfold cbor_checked_read_be32_typed cbor_checked_get_u8_typed
  have h0 := u8Ref_bounds buf p; have h1 := u8Ref_bounds buf (p + 1)
  have h2 := u8Ref_bounds buf (p + 2); have h3 := u8Ref_bounds buf (p + 3)
  split <;> split <;> split <;> split <;> omega

theorem cbor_decode_head_sound (buf : List Int) (pos endp : Int) (det : Bool) :
    match cbor_checked_cbor_decode_head_typed buf pos endp det with
    | CborCheckedCborheadres.cbor_checked_cborheadres mt ai hi lo npos =>
      (0 ≤ pos ∧ pos < endp ∧ endp ≤ aU8VecLenTyped buf →
        let ib := aU8VecRefTyped buf pos
        let emt := ib / 32
        let eai := ib % 32
        (28 ≤ eai ∧ eai ≤ 30 → npos = -3) ∧
        (eai = 31 ∧ (det = true ∨ emt = 0 ∨ emt = 1 ∨ emt = 6) → npos = -4)) ∧
      (npos ≥ 0 →
        0 ≤ mt ∧ mt ≤ 7 ∧ 0 ≤ pos ∧ pos < npos ∧ npos ≤ endp ∧
        (det = true → ai ≠ 31 ∧ (mt ≠ 7 → Rfc8949CanonAi ai hi lo))) := by
  unfold cbor_checked_cbor_decode_head_typed
  by_cases hib : 0 ≤ pos ∧ pos < endp ∧ endp ≤ aU8VecLenTyped buf
  · have hoob : (((((decide (pos < 0)) || (decide (endp < 0))) || (decide (endp > aU8VecLenTyped buf))) ||
                  (decide (pos ≥ endp))) || (decide (pos ≥ aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hoob, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq _ 32 (by omega), fmod_pos_eq _ 32 (by omega)]
    have hb := u8Ref_bounds buf pos
    have h16 := read_be16_bounds buf (pos + 1)
    have h32a := read_be32_bounds buf (pos + 1)
    have h32b := read_be32_bounds buf (pos + 5)
    have hget1 : 0 ≤ cbor_checked_get_u8_typed buf (pos + 1) ∧ cbor_checked_get_u8_typed buf (pos + 1) ≤ 255 := by
      unfold cbor_checked_get_u8_typed; have := u8Ref_bounds buf (pos + 1); split <;> omega
    let ai := aU8VecRefTyped buf pos % 32
    let mt := aU8VecRefTyped buf pos / 32
    by_cases h23 : ai ≤ 23
    · rw [dite_eq_left_of_eq_true (eq_true h23)]; dsimp only
      refine ⟨fun _ => ⟨fun _ => by omega, fun _ => by omega⟩, fun _ => ⟨by omega, by omega, hib.1, by omega, by omega,
              fun _ => ⟨by omega, fun _ => ⟨by omega, by omega, by omega, by omega, Or.inl ⟨by omega, by omega, rfl, rfl⟩⟩⟩⟩⟩
    · rw [dite_eq_right_of_eq_false (eq_false h23)]
      by_cases h24 : ai = 24
      · rw [dite_eq_left_of_eq_true (eq_true h24)]
        by_cases hr : endp - pos < 2
        · rw [dite_eq_left_of_eq_true (eq_true hr)]; dsimp only; exact ⟨fun _ => ⟨fun _ => by omega, fun _ => by omega⟩, fun h => by omega⟩
        · rw [dite_eq_right_of_eq_false (eq_false hr)]
          by_cases hm7 : (if _h : mt = 7 then if _h : det = true then !(cbor_checked_cbor_simple_valid_p_typed 24 (cbor_checked_get_u8_typed buf (pos + 1))) else false else false) = true
          · rw [dite_eq_left_of_eq_true (eq_true hm7)]; dsimp only; exact ⟨fun _ => ⟨fun _ => by omega, fun _ => by omega⟩, fun h => by omega⟩
          · rw [dite_eq_right_of_eq_false (eq_false hm7)]
            by_cases hc : (det && !(decide (mt = 7)) && decide (cbor_checked_get_u8_typed buf (pos + 1) < 24)) = true
            · rw [dite_eq_left_of_eq_true (eq_true hc)]; dsimp only; exact ⟨fun _ => ⟨fun _ => by omega, fun _ => by omega⟩, fun h => by omega⟩
            · rw [dite_eq_right_of_eq_false (eq_false hc)]; dsimp only
              refine ⟨fun _ => ⟨fun _ => by omega, fun _ => by omega⟩, fun _ => ⟨by omega, by omega, hib.1, by omega, by omega, fun hdet => ⟨by omega, fun hmt7 => ?_⟩⟩⟩
              have hge24 : 24 ≤ cbor_checked_get_u8_typed buf (pos + 1) := by
                by_cases hlt : cbor_checked_get_u8_typed buf (pos + 1) < 24
                · exfalso; apply hc; simp only [hdet, Bool.true_and, Bool.and_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]
                  exact ⟨hmt7, hlt⟩
                · omega
              exact ⟨by omega, by omega, hget1.1, by omega, Or.inr (Or.inl ⟨h24, rfl, hge24, hget1.2⟩)⟩
      · rw [dite_eq_right_of_eq_false (eq_false h24)]
        by_cases h25 : ai = 25
        · rw [dite_eq_left_of_eq_true (eq_true h25)]
          by_cases hr : endp - pos < 3
          · rw [dite_eq_left_of_eq_true (eq_true hr)]; dsimp only; exact ⟨fun _ => ⟨fun _ => by omega, fun _ => by omega⟩, fun h => by omega⟩
          · rw [dite_eq_right_of_eq_false (eq_false hr)]
            by_cases hm7 : (if _h : mt = 7 then if _h : det = true then !(cbor_checked_cbor_float_canon_p_typed 25 0 (cbor_checked_read_be16_typed buf (pos + 1))) else false else false) = true
            · rw [dite_eq_left_of_eq_true (eq_true hm7)]; dsimp only; exact ⟨fun _ => ⟨fun _ => by omega, fun _ => by omega⟩, fun h => by omega⟩
            · rw [dite_eq_right_of_eq_false (eq_false hm7)]
              by_cases hc : (det && !(decide (mt = 7)) && decide (cbor_checked_read_be16_typed buf (pos + 1) < 256)) = true
              · rw [dite_eq_left_of_eq_true (eq_true hc)]; dsimp only; exact ⟨fun _ => ⟨fun _ => by omega, fun _ => by omega⟩, fun h => by omega⟩
              · rw [dite_eq_right_of_eq_false (eq_false hc)]; dsimp only
                refine ⟨fun _ => ⟨fun _ => by omega, fun _ => by omega⟩, fun _ => ⟨by omega, by omega, hib.1, by omega, by omega, fun hdet => ⟨by omega, fun hmt7 => ?_⟩⟩⟩
                have hge : 256 ≤ cbor_checked_read_be16_typed buf (pos + 1) := by
                  by_cases hlt : cbor_checked_read_be16_typed buf (pos + 1) < 256
                  · exfalso; apply hc; simp only [hdet, Bool.true_and, Bool.and_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]
                    exact ⟨hmt7, hlt⟩
                  · omega
                exact ⟨by omega, by omega, h16.1, by omega, Or.inr (Or.inr (Or.inl ⟨h25, rfl, hge, h16.2⟩))⟩
        · rw [dite_eq_right_of_eq_false (eq_false h25)]
          by_cases h26 : ai = 26
          · rw [dite_eq_left_of_eq_true (eq_true h26)]
            by_cases hr : endp - pos < 5
            · rw [dite_eq_left_of_eq_true (eq_true hr)]; dsimp only; exact ⟨fun _ => ⟨fun _ => by omega, fun _ => by omega⟩, fun h => by omega⟩
            · rw [dite_eq_right_of_eq_false (eq_false hr)]
              by_cases hm7 : (if _h : mt = 7 then if _h : det = true then !(cbor_checked_cbor_float_canon_p_typed 26 0 (cbor_checked_read_be32_typed buf (pos + 1))) else false else false) = true
              · rw [dite_eq_left_of_eq_true (eq_true hm7)]; dsimp only; exact ⟨fun _ => ⟨fun _ => by omega, fun _ => by omega⟩, fun h => by omega⟩
              · rw [dite_eq_right_of_eq_false (eq_false hm7)]
                by_cases hc : (det && !(decide (mt = 7)) && decide (cbor_checked_read_be32_typed buf (pos + 1) < 65536)) = true
                · rw [dite_eq_left_of_eq_true (eq_true hc)]; dsimp only; exact ⟨fun _ => ⟨fun _ => by omega, fun _ => by omega⟩, fun h => by omega⟩
                · rw [dite_eq_right_of_eq_false (eq_false hc)]; dsimp only
                  refine ⟨fun _ => ⟨fun _ => by omega, fun _ => by omega⟩, fun _ => ⟨by omega, by omega, hib.1, by omega, by omega, fun hdet => ⟨by omega, fun hmt7 => ?_⟩⟩⟩
                  have hge : 65536 ≤ cbor_checked_read_be32_typed buf (pos + 1) := by
                    by_cases hlt : cbor_checked_read_be32_typed buf (pos + 1) < 65536
                    · exfalso; apply hc; simp only [hdet, Bool.true_and, Bool.and_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]
                      exact ⟨hmt7, hlt⟩
                    · omega
                  exact ⟨by omega, by omega, h32a.1, h32a.2, Or.inr (Or.inr (Or.inr (Or.inl ⟨h26, rfl, hge⟩)))⟩
          · rw [dite_eq_right_of_eq_false (eq_false h26)]
            by_cases h27 : ai = 27
            · rw [dite_eq_left_of_eq_true (eq_true h27)]
              by_cases hr : endp - pos < 9
              · rw [dite_eq_left_of_eq_true (eq_true hr)]; dsimp only; exact ⟨fun _ => ⟨fun _ => by omega, fun _ => by omega⟩, fun h => by omega⟩
              · rw [dite_eq_right_of_eq_false (eq_false hr)]
                by_cases hm7 : (if _h : mt = 7 then if _h : det = true then !(cbor_checked_cbor_float_canon_p_typed 27 (cbor_checked_read_be32_typed buf (pos + 1)) (cbor_checked_read_be32_typed buf (pos + 5))) else false else false) = true
                · rw [dite_eq_left_of_eq_true (eq_true hm7)]; dsimp only; exact ⟨fun _ => ⟨fun _ => by omega, fun _ => by omega⟩, fun h => by omega⟩
                · rw [dite_eq_right_of_eq_false (eq_false hm7)]
                  by_cases hc : (det && !(decide (mt = 7)) && decide (cbor_checked_read_be32_typed buf (pos + 1) = 0)) = true
                  · rw [dite_eq_left_of_eq_true (eq_true hc)]; dsimp only; exact ⟨fun _ => ⟨fun _ => by omega, fun _ => by omega⟩, fun h => by omega⟩
                  · rw [dite_eq_right_of_eq_false (eq_false hc)]; dsimp only
                    refine ⟨fun _ => ⟨fun _ => by omega, fun _ => by omega⟩, fun _ => ⟨by omega, by omega, hib.1, by omega, by omega, fun hdet => ⟨by omega, fun hmt7 => ?_⟩⟩⟩
                    have hhi1 : 1 ≤ cbor_checked_read_be32_typed buf (pos + 1) := by
                      by_cases hz : cbor_checked_read_be32_typed buf (pos + 1) = 0
                      · exfalso; apply hc; simp only [hdet, Bool.true_and, Bool.and_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]
                        exact ⟨hmt7, hz⟩
                      · omega
                    exact ⟨h32a.1, h32a.2, h32b.1, h32b.2, Or.inr (Or.inr (Or.inr (Or.inr ⟨h27, hhi1⟩)))⟩
            · rw [dite_eq_right_of_eq_false (eq_false h27)]
              by_cases h30 : ai ≤ 30
              · rw [dite_eq_left_of_eq_true (eq_true h30)]; dsimp only
                exact ⟨fun _ => ⟨fun _ => rfl, fun _ => by omega⟩, fun h => by omega⟩
              · rw [dite_eq_right_of_eq_false (eq_false h30)]
                by_cases h31 : (det || decide (mt = 0) || decide (mt = 1) || decide (mt = 6)) = true
                · rw [dite_eq_left_of_eq_true (eq_true h31)]; dsimp only
                  exact ⟨fun _ => ⟨fun _ => by omega, fun _ => rfl⟩, fun h => by omega⟩
                · rw [dite_eq_right_of_eq_false (eq_false h31)]; dsimp only
                  refine ⟨fun _ => ⟨fun _ => by omega, fun ⟨_, hd⟩ => ?_⟩, fun _ => ⟨by omega, by omega, hib.1, by omega, by omega, fun hdet => ?_⟩⟩
                  · exfalso; apply h31; simp only [Bool.or_eq_true, decide_eq_true_eq]
                    rcases hd with h | h | h | h
                    · exact Or.inl (Or.inl (Or.inl h))
                    · exact Or.inl (Or.inl (Or.inr h))
                    · exact Or.inl (Or.inr h)
                    · exact Or.inr h
                  · exfalso; apply h31; simp [hdet]
  · have hoob : (((((decide (pos < 0)) || (decide (endp < 0))) || (decide (endp > aU8VecLenTyped buf))) ||
                  (decide (pos ≥ endp))) || (decide (pos ≥ aU8VecLenTyped buf))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_left_of_eq_true (eq_true hoob)]; dsimp only
    exact ⟨fun h => by exfalso; exact hib h, fun h => by omega⟩

theorem cbor_encode_simple_sound (out : List Int) (wp sv : Int)
    (hwp : 0 ≤ wp) (hfit : wp + 2 ≤ aU8VecLenTyped out) :
    ((sv < 0 ∨ sv > 255 ∨ (24 ≤ sv ∧ sv ≤ 31)) →
      cbor_checked_cbor_encode_simple_typed out wp sv = out) ∧
    (0 ≤ sv ∧ sv ≤ 23 →
      aU8VecRefTyped (cbor_checked_cbor_encode_simple_typed out wp sv) wp = 224 + sv) ∧
    (32 ≤ sv ∧ sv ≤ 255 →
      aU8VecRefTyped (cbor_checked_cbor_encode_simple_typed out wp sv) wp = 248 ∧
      aU8VecRefTyped (cbor_checked_cbor_encode_simple_typed out wp sv) (wp + 1) = sv) := by
  unfold cbor_checked_cbor_encode_simple_typed
  refine ⟨fun hbad => ?_, fun hlo => ?_, fun hhi => ?_⟩
  · have hc : (((((decide (wp < 0)) || (decide (wp ≥ aU8VecLenTyped out))) || (decide (sv < 0))) ||
                (decide (sv > 255))) || ((decide (sv ≥ 24)) && (decide (sv ≤ 31)))) = true := by
      simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte]
  · have hc : (((((decide (wp < 0)) || (decide (wp ≥ aU8VecLenTyped out))) || (decide (sv < 0))) ||
                (decide (sv > 255))) || ((decide (sv ≥ 24)) && (decide (sv ≤ 31)))) = false := by
      simp only [Bool.or_eq_false_iff, Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, show sv ≤ 23 by omega, ↓reduceDIte]
    rw [cbor_put_u8_eq out wp (224 + sv) hwp (by omega) (by omega) (by omega),
        u8Ref_set_same out wp _ hwp (by omega) (by omega) (by omega)]
  · have hc : (((((decide (wp < 0)) || (decide (wp ≥ aU8VecLenTyped out))) || (decide (sv < 0))) ||
                (decide (sv > 255))) || ((decide (sv ≥ 24)) && (decide (sv ≤ 31)))) = false := by
      simp only [Bool.or_eq_false_iff, Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, show ¬ (sv ≤ 23) by omega,
               show ¬ (aU8VecLenTyped out - wp < 2) by omega, ↓reduceDIte]
    rw [cbor_put_u8_eq out wp 248 hwp (by omega) (by omega) (by omega),
        cbor_put_u8_eq _ (wp + 1) sv (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega),
        u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp (by omega),
        u8Ref_set_same out wp 248 hwp (by omega) (by omega) (by omega),
        u8Ref_set_same _ (wp + 1) sv (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
    exact ⟨rfl, rfl⟩

theorem cbor_encode_text_utf8_guarded (out src : List Int) (wp sp slen : Int)
    (hbad : ¬ Rfc3629Valid src sp (sp + slen)) :
    cbor_checked_cbor_encode_text_typed out wp src sp slen = out := by
  unfold cbor_checked_cbor_encode_text_typed
  have huf : cbor_checked_cbor_utf8_valid_p_typed src sp (sp + slen) = false := by
    cases hv : cbor_checked_cbor_utf8_valid_p_typed src sp (sp + slen)
    · rfl
    · exfalso; exact hbad ((cbor_utf8_valid_iff src sp (sp + slen)).1 hv).2.2.2
  simp only [huf, Bool.not_false]
  repeat (first | rfl | split | simp)

/-! ## Section 5: Complete-Item, MT 7 & Top-Level Validator Soundness -/

private theorem put_res2_len (stk : List Int) (r0 r1 : Int) :
    aI64VecLenTyped (cbor_checked_put_res2_typed stk r0 r1) = aI64VecLenTyped stk := by
  unfold cbor_checked_put_res2_typed; rw [cbor_put_i64_len, cbor_put_i64_len]

private theorem put_head5_len (stk : List Int) (a b c d e : Int) :
    aI64VecLenTyped (cbor_checked_put_head5_typed stk a b c d e) = aI64VecLenTyped stk := by
  unfold cbor_checked_put_head5_typed; dsimp only; repeat rw [cbor_put_i64_len]

private theorem put_step4_len (stk : List Int) (a b c d : Int) :
    aI64VecLenTyped (cbor_checked_put_step4_typed stk a b c d) = aI64VecLenTyped stk := by
  unfold cbor_checked_put_step4_typed; dsimp only; repeat rw [cbor_put_i64_len]

private theorem push_frame_len (stk : List Int) (sp kr bs mcnt : Int) :
    aI64VecLenTyped (cbor_checked_push_frame_typed stk sp kr bs mcnt) = aI64VecLenTyped stk := by
  unfold cbor_checked_push_frame_typed; dsimp only; repeat rw [cbor_put_i64_len]

private theorem start_key_len (stk : List Int) (sp pos : Int) :
    aI64VecLenTyped (cbor_checked_start_key_if_needed_typed stk sp pos) = aI64VecLenTyped stk := by
  unfold cbor_checked_start_key_if_needed_typed; dsimp only
  repeat (first | rfl | split | rw [cbor_put_i64_len])

private theorem decode_head_into_len (buf : List Int) (pos endp : Int) (det : Bool) (stk : List Int) :
    aI64VecLenTyped (cbor_checked_cbor_decode_head_into_typed buf pos endp det stk) = aI64VecLenTyped stk := by
  unfold cbor_checked_cbor_decode_head_into_typed
  apply dite_i64_len; · intro _; exact put_head5_len stk _ _ _ _ _
  intro _; apply dite_i64_len; · intro _; exact put_head5_len stk _ _ _ _ _
  intro _; apply dite_i64_len
  · intro _; apply dite_i64_len; · intro _; exact put_head5_len stk _ _ _ _ _
    intro _; apply dite_i64_len; · intro _; exact put_head5_len stk _ _ _ _ _
    intro _; apply dite_i64_len; · intro _; exact put_head5_len stk _ _ _ _ _
    intro _; exact put_head5_len stk _ _ _ _ _
  intro _; apply dite_i64_len
  · intro _; apply dite_i64_len; · intro _; exact put_head5_len stk _ _ _ _ _
    intro _; apply dite_i64_len; · intro _; exact put_head5_len stk _ _ _ _ _
    intro _; apply dite_i64_len; · intro _; exact put_head5_len stk _ _ _ _ _
    intro _; exact put_head5_len stk _ _ _ _ _
  intro _; apply dite_i64_len
  · intro _; apply dite_i64_len; · intro _; exact put_head5_len stk _ _ _ _ _
    intro _; apply dite_i64_len; · intro _; exact put_head5_len stk _ _ _ _ _
    intro _; apply dite_i64_len; · intro _; exact put_head5_len stk _ _ _ _ _
    intro _; exact put_head5_len stk _ _ _ _ _
  intro _; apply dite_i64_len
  · intro _; apply dite_i64_len; · intro _; exact put_head5_len stk _ _ _ _ _
    intro _; apply dite_i64_len; · intro _; exact put_head5_len stk _ _ _ _ _
    intro _; apply dite_i64_len; · intro _; exact put_head5_len stk _ _ _ _ _
    intro _; exact put_head5_len stk _ _ _ _ _
  intro _; apply dite_i64_len; · intro _; exact put_head5_len stk _ _ _ _ _
  intro _; apply dite_i64_len; · intro _; exact put_head5_len stk _ _ _ _ _
  intro _; exact put_head5_len stk _ _ _ _ _

private theorem scan_indef_loop_len (k : Nat) :
    ∀ (buf : List Int) (pos endp mt items : Int) (stk : List Int) (rem : Int) (hrem : 0 ≤ rem),
      rem = (k : Int) →
      aI64VecLenTyped (cbor_checked_cbor_scan_indef_loop_typed buf pos endp mt items stk rem hrem) =
        aI64VecLenTyped stk := by
  induction k with
  | zero =>
    intro buf pos endp mt items stk rem hrem hk
    rw [cbor_checked_cbor_scan_indef_loop_typed]
    simp only [show rem ≤ 0 by omega, ↓reduceDIte]; exact put_res2_len stk _ _
  | succ k ih =>
    intro buf pos endp mt items stk rem hrem hk
    rw [cbor_checked_cbor_scan_indef_loop_typed]
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
    apply dite_i64_len; · intro _; exact put_res2_len stk _ _
    intro _; apply dite_i64_len; · intro _; exact put_res2_len stk _ _
    intro _; apply dite_i64_len; · intro _; exact put_res2_len stk _ _
    intro _; apply dite_i64_len; · intro _; rw [put_res2_len, decode_head_into_len]
    intro _; apply dite_i64_len; · intro _; rw [put_res2_len, decode_head_into_len]
    intro _; apply dite_i64_len; · intro _; rw [put_res2_len, decode_head_into_len]
    intro _; apply dite_i64_len; · intro _; rw [put_res2_len, decode_head_into_len]
    intro _; apply dite_i64_len; · intro _; rw [put_res2_len, decode_head_into_len]
    intro _; rw [ih _ _ _ _ _ _ (rem - 1) (by omega) (by omega), decode_head_into_len]

private theorem scan_indef_str_len (buf : List Int) (pos endp mt items : Int) (stk : List Int) :
    aI64VecLenTyped (cbor_checked_cbor_scan_indef_str_typed buf pos endp mt items stk) = aI64VecLenTyped stk := by
  unfold cbor_checked_cbor_scan_indef_str_typed
  apply dite_i64_len; · intro _; exact put_res2_len stk _ _
  intro h
  have hle : 0 ≤ endp - pos := by simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
  exact scan_indef_loop_len (endp - pos).toNat buf pos endp mt items stk (endp - pos) hle (by omega)

private theorem complete_loop_len (k : Nat) :
    ∀ (buf : List Int) (pos sp : Int) (stk : List Int) (maxd : Int) (det : Bool) (zf : Int) (hsp : 0 ≤ sp),
      sp = (k : Int) →
      aI64VecLenTyped (cbor_checked_cbor_complete_loop_typed buf pos sp stk maxd det zf hsp) =
        aI64VecLenTyped stk := by
  induction k with
  | zero =>
    intro buf pos sp stk maxd det zf hsp hk
    rw [cbor_checked_cbor_complete_loop_typed]
    simp only [show sp ≤ 0 by omega, ↓reduceDIte]; exact put_res2_len stk _ _
  | succ k ih =>
    intro buf pos sp stk maxd det zf hsp hk
    rw [cbor_checked_cbor_complete_loop_typed]
    simp only [show ¬ (sp ≤ 0) by omega, ↓reduceDIte]
    apply dite_i64_len
    · intro _; apply dite_i64_len; · intro _; exact ih buf pos (sp - 1) stk maxd det _ (by omega) (by omega)
      intro _; rw [put_res2_len, cbor_put_i64_len]
    intro _; apply dite_i64_len
    · intro _; apply dite_i64_len; · intro _; exact put_res2_len stk _ _
      intro _; rw [put_res2_len, cbor_put_i64_len, cbor_put_i64_len, cbor_put_i64_len]
    intro _; apply dite_i64_len
    · intro _; apply dite_i64_len
      · intro _; apply dite_i64_len
        · intro _; apply dite_i64_len
          · intro _; exact put_res2_len stk _ _
          · intro _; rw [ih buf pos (sp - 1) _ maxd det _ (by omega) (by omega), cbor_put_i64_len]
        · intro _; exact ih buf pos (sp - 1) stk maxd det _ (by omega) (by omega)
      · intro _; rw [put_res2_len, cbor_put_i64_len]
    intro _; apply dite_i64_len; · intro _; rw [put_res2_len, cbor_put_i64_len]
    intro _; apply dite_i64_len; · intro _; rw [put_res2_len, cbor_put_i64_len]
    intro _; apply dite_i64_len; · intro _; rw [put_res2_len, cbor_put_i64_len]
    intro _; apply dite_i64_len; · intro _; exact ih buf pos (sp - 1) stk maxd det _ (by omega) (by omega)
    intro _; exact put_res2_len stk _ _

private theorem complete_item_len (buf : List Int) (pos sp : Int) (stk : List Int) (maxd : Int) (det : Bool) (zf : Int) :
    aI64VecLenTyped (cbor_checked_cbor_complete_item_typed buf pos sp stk maxd det zf) = aI64VecLenTyped stk := by
  unfold cbor_checked_cbor_complete_item_typed
  apply dite_i64_len; · intro _; exact put_res2_len stk _ _
  intro h; exact complete_loop_len sp.toNat buf pos sp stk maxd det zf (by omega) (by omega)

private theorem finish_item_step_len (buf : List Int) (npos sp : Int) (stk : List Int) (maxd items : Int) (det : Bool) (zf : Int) :
    aI64VecLenTyped (cbor_checked_finish_item_step_typed buf npos sp stk maxd items det zf) = aI64VecLenTyped stk := by
  unfold cbor_checked_finish_item_step_typed
  apply dite_i64_len; · intro _; rw [put_step4_len, complete_item_len]
  intro _; apply dite_i64_len; · intro _; rw [put_step4_len, complete_item_len]
  intro _; apply dite_i64_len; · intro _; rw [put_step4_len, complete_item_len]
  intro _; rw [put_step4_len, complete_item_len]

private theorem val_step_len (buf : List Int) (pos endp sp : Int) (stk : List Int) (maxd items : Int) (det : Bool) :
    aI64VecLenTyped (cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det) = aI64VecLenTyped stk := by
  unfold cbor_checked_cbor_val_step_typed
  apply dite_i64_len; · intro _; exact put_step4_len stk _ _ _ _
  intro _; apply dite_i64_len
  · intro _; apply dite_i64_len; · intro _; exact put_step4_len stk _ _ _ _
    intro _; apply dite_i64_len; · intro _; exact finish_item_step_len buf _ _ stk _ _ _ _
    intro _; exact put_step4_len stk _ _ _ _
  intro _; apply dite_i64_len; · intro _; exact put_step4_len stk _ _ _ _
  intro _; apply dite_i64_len; · intro _; rw [put_step4_len, decode_head_into_len, start_key_len]
  intro _; apply dite_i64_len; · intro _; rw [finish_item_step_len, decode_head_into_len, start_key_len]
  intro _; apply dite_i64_len
  · intro _; apply dite_i64_len
    · intro _; apply dite_i64_len; · intro _; rw [put_step4_len, scan_indef_str_len, decode_head_into_len, start_key_len]
      intro _; rw [finish_item_step_len, scan_indef_str_len, decode_head_into_len, start_key_len]
    intro _; apply dite_i64_len; · intro _; rw [put_step4_len, decode_head_into_len, start_key_len]
    intro _; apply dite_i64_len; · intro _; rw [put_step4_len, decode_head_into_len, start_key_len]
    intro _; rw [finish_item_step_len, decode_head_into_len, start_key_len]
  intro _; apply dite_i64_len
  · intro _; apply dite_i64_len; · intro _; rw [put_step4_len, decode_head_into_len, start_key_len]
    intro _; apply dite_i64_len; · intro _; rw [put_step4_len, push_frame_len, decode_head_into_len, start_key_len]
    intro _; apply dite_i64_len; · intro _; rw [put_step4_len, decode_head_into_len, start_key_len]
    intro _; apply dite_i64_len; · intro _; rw [finish_item_step_len, decode_head_into_len, start_key_len]
    intro _; rw [put_step4_len, push_frame_len, decode_head_into_len, start_key_len]
  intro _; apply dite_i64_len
  · intro _; apply dite_i64_len; · intro _; rw [put_step4_len, decode_head_into_len, start_key_len]
    intro _; apply dite_i64_len; · intro _; rw [put_step4_len, push_frame_len, decode_head_into_len, start_key_len]
    intro _; apply dite_i64_len; · intro _; rw [put_step4_len, decode_head_into_len, start_key_len]
    intro _; apply dite_i64_len; · intro _; rw [finish_item_step_len, decode_head_into_len, start_key_len]
    intro _; rw [put_step4_len, push_frame_len, decode_head_into_len, start_key_len]
  intro _; apply dite_i64_len
  · intro _; apply dite_i64_len; · intro _; rw [put_step4_len, decode_head_into_len, start_key_len]
    intro _; rw [put_step4_len, push_frame_len, decode_head_into_len, start_key_len]
  intro _; apply dite_i64_len; · intro _; rw [put_step4_len, decode_head_into_len, start_key_len]
  intro _; rw [finish_item_step_len, decode_head_into_len, start_key_len]

private theorem val_loop_len (k : Nat) :
    ∀ (buf : List Int) (pos endp sp : Int) (stk : List Int) (maxd items rem : Int) (det : Bool) (hrem : 0 ≤ rem),
      rem = (k : Int) →
      aI64VecLenTyped (cbor_checked_cbor_val_loop_typed buf pos endp sp stk maxd items det rem hrem) =
        aI64VecLenTyped stk := by
  induction k with
  | zero =>
    intro buf pos endp sp stk maxd items rem det hrem hk
    rw [cbor_checked_cbor_val_loop_typed]
    simp only [show rem ≤ 0 by omega, ↓reduceDIte]; exact cbor_put_i64_len stk 0 (-1)
  | succ k ih =>
    intro buf pos endp sp stk maxd items rem det hrem hk
    rw [cbor_checked_cbor_val_loop_typed]
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
    apply dite_i64_len; · intro _; exact val_step_len buf pos endp sp stk maxd items det
    intro _; apply dite_i64_len; · intro _; rw [cbor_put_i64_len]; exact val_step_len buf pos endp sp stk maxd items det
    intro _; rw [ih _ _ _ _ _ _ _ (rem - 1) det (by omega) (by omega)]
    exact val_step_len buf pos endp sp stk maxd items det

private theorem put_res2_slot0 (stk : List Int) (r0 r1 : Int) (hlen : 2 ≤ aI64VecLenTyped stk) :
    let s := cbor_checked_put_res2_typed stk r0 r1
    aI64VecLenTyped s = aI64VecLenTyped stk ∧ aI64VecRefTyped s 0 = r0 ∧ aI64VecRefTyped s 1 = r1 := by
  unfold cbor_checked_put_res2_typed; dsimp only
  rw [cbor_put_i64_eq stk 0 r0 (by omega) (by omega),
      cbor_put_i64_eq _ 1 r1 (by omega) (by rw [i64Len_set]; omega)]
  exact ⟨by rw [i64Len_set, i64Len_set],
         by rw [i64Ref_set_ne _ 1 0 _ (by omega) (by omega) (by omega), i64Ref_set_same _ 0 _ (by omega) (by omega)],
         by rw [i64Ref_set_same _ 1 _ (by omega) (by rw [i64Len_set]; omega)]⟩

private theorem put_step4_slot0 (stk : List Int) (st npos nsp nitems : Int) (hlen : 4 ≤ aI64VecLenTyped stk) :
    let s := cbor_checked_put_step4_typed stk st npos nsp nitems
    aI64VecLenTyped s = aI64VecLenTyped stk ∧ aI64VecRefTyped s 0 = st ∧ aI64VecRefTyped s 1 = npos := by
  unfold cbor_checked_put_step4_typed; dsimp only
  rw [cbor_put_i64_eq stk 0 st (by omega) (by omega),
      cbor_put_i64_eq _ 1 npos (by omega) (by rw [i64Len_set]; omega),
      cbor_put_i64_eq _ 2 nsp (by omega) (by rw [i64Len_set, i64Len_set]; omega),
      cbor_put_i64_eq _ 3 nitems (by omega) (by rw [i64Len_set, i64Len_set, i64Len_set]; omega)]
  refine ⟨by rw [i64Len_set, i64Len_set, i64Len_set, i64Len_set], ?_, ?_⟩
  · rw [i64Ref_set_ne _ 3 0 _ (by omega) (by omega) (by omega),
        i64Ref_set_ne _ 2 0 _ (by omega) (by omega) (by omega),
        i64Ref_set_ne _ 1 0 _ (by omega) (by omega) (by omega),
        i64Ref_set_same _ 0 _ (by omega) (by omega)]
  · rw [i64Ref_set_ne _ 3 1 _ (by omega) (by omega) (by omega),
        i64Ref_set_ne _ 2 1 _ (by omega) (by omega) (by omega),
        i64Ref_set_same _ 1 _ (by omega) (by rw [i64Len_set]; omega)]

theorem cbor_complete_item_rejects_unsorted_or_dup_key (buf stk : List Int) (pos sp maxd zf : Int)
    (hsp : 1 ≤ sp) (hlen : 6 + sp * 6 ≤ aI64VecLenTyped stk)
    (hkind : aI64VecRefTyped stk (6 + (sp - 1) * 6) % 16 = 2)
    (hps : 0 ≤ aI64VecRefTyped stk (6 + (sp - 1) * 6 + 1))
    (hnotlt : ¬ LexBytesLt buf (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 1))
                               (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 2))
                               (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 3)) pos) :
    aI64VecRefTyped (cbor_checked_cbor_complete_item_typed buf pos sp stk maxd true zf) 0 = -8 := by
  unfold cbor_checked_cbor_complete_item_typed
  simp only [show ¬ (sp < 0) by omega, ↓reduceDIte]
  rw [cbor_checked_cbor_complete_loop_typed]
  have hbltf : cbor_checked_cbor_bytes_lt_p_typed buf
      (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 1)) (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 2))
      (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 3)) pos = false := by
    cases hv : cbor_checked_cbor_bytes_lt_p_typed buf
      (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 1)) (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 2))
      (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 3)) pos
    · rfl
    · exfalso; exact hnotlt ((cbor_bytes_lt_iff _ _ _ _ _).1 hv).2.2.2.2.2.2
  simp only [show ¬ (sp ≤ 0) by omega, ↓reduceDIte,
             get_i64_ib stk (6 + (sp - 1) * 6) (by omega) (by omega),
             get_i64_ib stk (6 + (sp - 1) * 6 + 1) (by omega) (by omega),
             get_i64_ib stk (6 + (sp - 1) * 6 + 2) (by omega) (by omega),
             get_i64_ib stk (6 + (sp - 1) * 6 + 3) (by omega) (by omega),
             get_i64_ib stk (6 + (sp - 1) * 6 + 4) (by omega) (by omega),
             fmod_pos_eq _ 16 (by omega), hkind, show ¬ ((2 : Int) = 0) by omega,
             hps, hbltf, Bool.not_false, Bool.true_or]
  rw [(put_res2_slot0 stk (-8) sp (by omega)).2.1]

theorem cbor_complete_item_rejects_signed_zero_conflict (buf stk : List Int) (pos sp maxd zf : Int)
    (hsp : 1 ≤ sp) (hlen : 6 + sp * 6 ≤ aI64VecLenTyped stk)
    (hkind : aI64VecRefTyped stk (6 + (sp - 1) * 6) % 16 = 3)
    (hcnt : aI64VecRefTyped stk (6 + (sp - 1) * 6) / 256 ≤ 1)
    (hkzf : (aI64VecRefTyped stk (6 + (sp - 1) * 6) / 64) % 4 = 3)
    (hmulti : aI64VecRefTyped stk (6 + (sp - 1) * 6 + 4) < aI64VecRefTyped stk (6 + (sp - 1) * 6 + 1))
    (hdup : cbor_checked_cbor_map_check_sz_dups_typed buf
              (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 4))
              (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 2))
              (aI64VecRefTyped stk (6 + (sp - 1) * 6 + 5)) maxd (aI64VecRefTyped stk 5) = -8) :
    aI64VecRefTyped (cbor_checked_cbor_complete_item_typed buf pos sp stk maxd true zf) 0 = -8 := by
  unfold cbor_checked_cbor_complete_item_typed
  simp only [show ¬ (sp < 0) by omega, ↓reduceDIte]
  rw [cbor_checked_cbor_complete_loop_typed]
  simp only [show ¬ (sp ≤ 0) by omega, ↓reduceDIte,
             get_i64_ib stk 5 (by omega) (by omega),
             get_i64_ib stk (6 + (sp - 1) * 6) (by omega) (by omega),
             get_i64_ib stk (6 + (sp - 1) * 6 + 1) (by omega) (by omega),
             get_i64_ib stk (6 + (sp - 1) * 6 + 2) (by omega) (by omega),
             get_i64_ib stk (6 + (sp - 1) * 6 + 4) (by omega) (by omega),
             get_i64_ib stk (6 + (sp - 1) * 6 + 5) (by omega) (by omega),
             fmod_pos_eq _ 16 (by omega), hkind, show ¬ ((3 : Int) = 0) by omega,
             show ¬ ((3 : Int) = 2) by omega,
             fdiv_pos_eq _ 256 (by omega), hcnt,
             fdiv_pos_eq _ 64 (by omega), fmod_pos_eq _ 4 (by omega), hkzf,
             show aI64VecRefTyped stk (6 + (sp - 1) * 6 + 1) > aI64VecRefTyped stk (6 + (sp - 1) * 6 + 4) by omega,
             hdup, show (-8 : Int) < 0 by omega, decide_true, Bool.and_self, ↓reduceDIte]
  rw [(put_res2_slot0 stk (-8) sp (by omega)).2.1]

theorem cbor_validate_mt7_sound (ai hi lo npos : Int) (det : Bool) :
    (0 ≤ ai ∧ ai ≤ 24 ∧ Rfc8949SimpleValid ai lo → cbor_checked_validate_mt7_typed ai hi lo npos det = npos) ∧
    (0 ≤ ai ∧ ai ≤ 24 ∧ ¬ Rfc8949SimpleValid ai lo → cbor_checked_validate_mt7_typed ai hi lo npos det = -6) ∧
    (25 ≤ ai ∧ ai ≤ 27 ∧ det = true ∧ ¬ Rfc8949FloatCanon ai hi lo →
      cbor_checked_validate_mt7_typed ai hi lo npos det = -5) ∧
    (28 ≤ ai → cbor_checked_validate_mt7_typed ai hi lo npos det = -3) := by
  unfold cbor_checked_validate_mt7_typed
  refine ⟨fun ⟨_, hle, hv⟩ => ?_, fun ⟨_, hle, hnv⟩ => ?_, fun ⟨hlo, hhi, hdet, hnc⟩ => ?_, fun h28 => ?_⟩
  · have ht := (cbor_simple_valid_iff ai lo).2 hv
    simp only [hle, ht, ↓reduceDIte]
  · have hf : cbor_checked_cbor_simple_valid_p_typed ai lo = false := by
      cases hc : cbor_checked_cbor_simple_valid_p_typed ai lo
      · rfl
      · exfalso; exact hnv ((cbor_simple_valid_iff ai lo).1 hc)
    simp only [hle, hf, Bool.false_eq_true, ↓reduceDIte]
  · subst hdet
    have hf : cbor_checked_cbor_float_canon_p_typed ai hi lo = false := by
      cases hc : cbor_checked_cbor_float_canon_p_typed ai hi lo
      · rfl
      · exfalso; exact hnc ((cbor_float_canon_iff ai hi lo).1 hc)
    simp only [show ¬ (ai ≤ 24) by omega, hhi, hf, Bool.not_true, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
  · simp only [show ¬ (ai ≤ 24) by omega, show ¬ (ai ≤ 27) by omega, ↓reduceDIte]

/-! ## Universal Top-Level Validator Rejection Soundness -/

private theorem val_step_error_propagates (buf stk : List Int) (pos endp sp maxd items rem : Int) (det : Bool)
    (hrem : 1 ≤ rem) (hlen : 5 ≤ aI64VecLenTyped stk)
    (hstep : aI64VecRefTyped (cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det) 0 < 0) :
    aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf pos endp sp stk maxd items det rem (by omega)) 0 =
      aI64VecRefTyped (cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det) 0 := by
  rw [cbor_checked_cbor_val_loop_typed]
  have hsl : aI64VecLenTyped (cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det) =
      aI64VecLenTyped stk := val_step_len buf pos endp sp stk maxd items det
  have hg0 := get_i64_ib (cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det) 0 (by omega) (by omega)
  simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte, hg0, hstep]

private theorem val_step_done_returns (buf stk : List Int) (pos endp sp maxd items rem : Int) (det : Bool)
    (hrem : 1 ≤ rem) (hlen : 5 ≤ aI64VecLenTyped stk)
    (hst1 : aI64VecRefTyped (cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det) 0 = 1) :
    aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf pos endp sp stk maxd items det rem (by omega)) 0 =
      aI64VecRefTyped (cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det) 1 := by
  rw [cbor_checked_cbor_val_loop_typed]
  have hsl : aI64VecLenTyped (cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det) =
      aI64VecLenTyped stk := val_step_len buf pos endp sp stk maxd items det
  have hg0 := get_i64_ib (cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det) 0 (by omega) (by omega)
  have hg1 := get_i64_ib (cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det) 1 (by omega) (by omega)
  simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
  rw [hg0, hg1, hst1]
  simp only [show ¬ ((1 : Int) < 0) by omega, ↓reduceDIte]
  rw [cbor_put_i64_eq _ 0 _ (by omega) (by omega), i64Ref_set_same _ 0 _ (by omega) (by omega)]

private theorem finish_item_sp0 (buf stk : List Int) (npos maxd items : Int) (det : Bool) (zf : Int)
    (hlen : 5 ≤ aI64VecLenTyped stk) :
    let s := cbor_checked_finish_item_step_typed buf npos 0 stk maxd items det zf
    aI64VecRefTyped s 0 = 1 ∧ aI64VecRefTyped s 1 = npos := by
  unfold cbor_checked_finish_item_step_typed cbor_checked_cbor_complete_item_typed
  simp only [show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte]
  have hcl : cbor_checked_cbor_complete_loop_typed buf npos 0 stk maxd det zf (by omega) =
      cbor_checked_put_res2_typed stk 1 0 := by
    rw [cbor_checked_cbor_complete_loop_typed]; simp only [Int.le_refl, ↓reduceDIte]
  rw [hcl]
  have hr := put_res2_slot0 stk 1 0 (by omega)
  have hg0 := get_i64_ib (cbor_checked_put_res2_typed stk 1 0) 0 (by omega) (by rw [hr.1]; omega)
  have hg1 := get_i64_ib (cbor_checked_put_res2_typed stk 1 0) 1 (by omega) (by rw [hr.1]; omega)
  rw [hg0, hg1, hr.2.1, hr.2.2]
  simp only [show ¬ ((1 : Int) < 0) by omega, ↓reduceDIte]
  have hp := put_step4_slot0 (cbor_checked_put_res2_typed stk 1 0) 1 npos 0 items (by rw [hr.1]; omega)
  exact ⟨hp.2.1, hp.2.2⟩

theorem cbor_validate_into_exact (buf stk : List Int) (off n maxd maxit : Int) (det exact : Bool)
    (hoff : 0 ≤ off) (hn : 1 ≤ n) (hfit : off + n ≤ aU8VecLenTyped buf)
    (hd1 : 1 ≤ maxd) (hd2 : maxd ≤ 128) (hit : 1 ≤ maxit)
    (hstk : 6 + maxd * 6 ≤ aI64VecLenTyped stk) :
    let stk0 := cbor_checked_put_i64_typed stk 5 (n * 8 + 256)
    let s := cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit det n (by omega)
    let r := aI64VecRefTyped s 0
    aI64VecRefTyped (cbor_checked_cbor_validate_into_typed buf off n maxd maxit det exact stk) 0 =
      (if r ≥ 0 ∧ exact = true ∧ r ≠ off + n then -1 else r) := by
  unfold cbor_checked_cbor_validate_into_typed
  have hslen : cbor_checked_cbor_stack_len_typed maxd = 6 + maxd * 6 := by
    unfold cbor_checked_cbor_stack_len_typed
    rw [dite_eq_left_of_eq_true (eq_true (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega))]
  have hguard : (if _h : off < 0 then true
                 else if _h : n ≤ 0 then true
                 else if _h : off > aU8VecLenTyped buf then true
                 else if _h : n > aU8VecLenTyped buf - off then true
                 else if _h : maxd < 1 then true
                 else if _h : maxd > 128 then true
                 else if _h : maxit < 1 then true
                 else decide (aI64VecLenTyped stk < cbor_checked_cbor_stack_len_typed maxd)) = false := by
    simp only [show ¬ (off < 0) by omega, show ¬ (n ≤ 0) by omega,
               show ¬ (off > aU8VecLenTyped buf) by omega,
               show ¬ (n > aU8VecLenTyped buf - off) by omega,
               show ¬ (maxd < 1) by omega, show ¬ (maxd > 128) by omega,
               show ¬ (maxit < 1) by omega, ↓reduceDIte, hslen, decide_eq_false_iff_not]; omega
  simp only [hguard, Bool.false_eq_true, ↓reduceDIte]
  let stk0 := cbor_checked_put_i64_typed stk 5 (n * 8 + 256)
  have hstk0_len : aI64VecLenTyped stk0 = aI64VecLenTyped stk := cbor_put_i64_len stk 5 (n * 8 + 256)
  have hll : aI64VecLenTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit det n (by omega)) =
      aI64VecLenTyped stk := by
    rw [val_loop_len n.toNat buf off (off + n) 0 stk0 maxd maxit n det (by omega) (by omega), hstk0_len]
  have hg0 := get_i64_ib (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit det n (by omega)) 0 (by omega) (by omega)
  rw [hg0]
  by_cases hc : aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit det n (by omega)) 0 ≥ 0 ∧
                exact = true ∧
                aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit det n (by omega)) 0 ≠ off + n
  · have hct : ((decide (aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit det n (by omega)) 0 ≥ 0)) &&
                exact &&
                !(decide (aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit det n (by omega)) 0 = off + n))) = true := by
      simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]; exact ⟨⟨hc.1, hc.2.1⟩, hc.2.2⟩
    rw [dite_eq_left_of_eq_true (eq_true hct), ite_eq_left_of_eq_true _ _ (eq_true hc),
        cbor_put_i64_eq _ 0 (-1) (by omega) (by dsimp only [stk0] at hll; omega),
        i64Ref_set_same _ 0 (-1) (by omega) (by dsimp only [stk0] at hll; omega)]
  · have hcf : ((decide (aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit det n (by omega)) 0 ≥ 0)) &&
                exact &&
                !(decide (aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit det n (by omega)) 0 = off + n))) = false := by
      simp only [Bool.and_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not, decide_eq_true_eq]
      cases exact <;> simp_all <;> omega
    rw [dite_eq_right_of_eq_false (eq_false (by rw [hcf]; exact Bool.false_ne_true)), ite_eq_right_of_eq_false _ _ (eq_false hc)]

private theorem validate_into_len (buf stk : List Int) (off n maxd maxit : Int) (det exact : Bool) :
    aI64VecLenTyped (cbor_checked_cbor_validate_into_typed buf off n maxd maxit det exact stk) =
      aI64VecLenTyped stk := by
  unfold cbor_checked_cbor_validate_into_typed
  apply dite_i64_len; · intro _; exact cbor_put_i64_len stk 0 (-1)
  intro h
  have hn : 0 ≤ n := by
    by_cases h0 : 0 ≤ n
    · exact h0
    · exfalso; have hle : n ≤ 0 := by omega
      by_cases h1 : off < 0
      · exact h (by simp [h1])
      · exact h (by simp [h1, hle])
  have hll : aI64VecLenTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0
      (cbor_checked_put_i64_typed stk 5 (n * 8 + 256)) maxd maxit det n (by omega)) =
      aI64VecLenTyped stk := by
    rw [val_loop_len n.toNat buf off (off + n) 0 _ maxd maxit n det (by omega) (by omega), cbor_put_i64_len]
  apply dite_i64_len
  · intro _; rw [cbor_put_i64_len]; exact hll
  · intro _; exact hll

private theorem validate_eq_loop_res (buf : List Int) (off n maxd maxit : Int) (det exact : Bool)
    (hoff : 0 ≤ off) (hn : 1 ≤ n) (hfit : off + n ≤ aU8VecLenTyped buf)
    (hd1 : 1 ≤ maxd) (hd2 : maxd ≤ 128) (hit : 1 ≤ maxit) :
    let stk0 := cbor_checked_put_i64_typed (aI64VecMakeTyped (6 + maxd * 6) 0) 5 (n * 8 + 256)
    let s := cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit det n (by omega)
    let r := aI64VecRefTyped s 0
    cbor_checked_cbor_validate_typed buf off n maxd maxit det exact =
      (if r ≥ 0 ∧ exact = true ∧ r ≠ off + n then -1 else r) := by
  unfold cbor_checked_cbor_validate_typed cbor_checked_cbor_validate_with_stack_typed
  have hmd : ((decide (maxd ≥ 1)) && (decide (maxd ≤ 128))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have hslen : cbor_checked_cbor_stack_len_typed maxd = 6 + maxd * 6 := by
    unfold cbor_checked_cbor_stack_len_typed; rw [dite_eq_left_of_eq_true (eq_true hmd)]
  have hsl : ((decide (6 + maxd * 6 ≥ 12)) && (decide (6 + maxd * 6 ≤ 774))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  rw [dite_eq_left_of_eq_true (eq_true hmd)]
  dsimp only; rw [hslen, dite_eq_left_of_eq_true (eq_true hsl)]
  let stk0 := aI64VecMakeTyped (6 + maxd * 6) 0
  have hstk0 : aI64VecLenTyped stk0 = 6 + maxd * 6 := i64Len_make (6 + maxd * 6) 0 (by omega)
  have hws : (if _h : aI64VecLenTyped stk0 < 1 then true
              else if _h : maxd < 1 then true
              else if _h : maxd > 128 then true
              else decide (aI64VecLenTyped stk0 < 6 + maxd * 6)) = false := by
    rw [hstk0]
    simp only [show ¬ (6 + maxd * 6 < 1) by omega, show ¬ (maxd < 1) by omega,
               show ¬ (maxd > 128) by omega, ↓reduceDIte, decide_eq_false_iff_not]; omega
  rw [dite_eq_right_of_eq_false (eq_false (by rw [hws]; exact Bool.false_ne_true))]
  have hvlen : aI64VecLenTyped (cbor_checked_cbor_validate_into_typed buf off n maxd maxit det exact stk0) =
      6 + maxd * 6 := by rw [validate_into_len, hstk0]
  rw [get_i64_ib (cbor_checked_cbor_validate_into_typed buf off n maxd maxit det exact stk0) 0 (by omega) (by rw [hvlen]; omega)]
  exact cbor_validate_into_exact buf stk0 off n maxd maxit det exact hoff hn hfit hd1 hd2 hit (by omega)

private theorem val_step_neg_head (buf stk0 : List Int) (off n maxd maxit mt ai c : Int)
    (hoff : 0 ≤ off) (hn : 1 ≤ n) (hfit : off + n ≤ aU8VecLenTyped buf)
    (hit : 1 ≤ maxit) (hstk : 5 ≤ aI64VecLenTyped stk0)
    (hn255 : aU8VecRefTyped buf off ≠ 255) (hc : c < 0)
    (hdh : cbor_checked_cbor_decode_head_into_typed buf off (off + n) true stk0 =
           cbor_checked_put_head5_typed stk0 mt ai 0 0 c) :
    aI64VecRefTyped (cbor_checked_cbor_val_step_typed buf off (off + n) 0 stk0 maxd maxit true) 0 = c := by
  have hsk0 : cbor_checked_start_key_if_needed_typed stk0 0 off = stk0 := by
    unfold cbor_checked_start_key_if_needed_typed; simp
  have hoob_step : ((((decide (off < 0)) || (decide (off ≥ off + n))) || (decide (off ≥ aU8VecLenTyped buf))) ||
                    (decide ((0 : Int) < 0))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  unfold cbor_checked_cbor_val_step_typed
  simp only [hoob_step, Bool.false_eq_true, hn255, show ¬ (maxit ≤ 0) by omega, ↓reduceDIte, hsk0, hdh]
  have hp5 := put_head5_slots stk0 mt ai 0 0 c hstk
  have hpl : 5 ≤ aI64VecLenTyped (cbor_checked_put_head5_typed stk0 mt ai 0 0 c) := by rw [hp5.1]; omega
  rw [get_i64_ib _ 0 (by omega) (by omega), get_i64_ib _ 1 (by omega) (by omega),
      get_i64_ib _ 2 (by omega) (by omega), get_i64_ib _ 3 (by omega) (by omega),
      get_i64_ib _ 4 (by omega) (by omega),
      hp5.2.1, hp5.2.2.1, hp5.2.2.2.1, hp5.2.2.2.2.1, hp5.2.2.2.2.2.1]
  rw [dite_eq_left_of_eq_true (eq_true hc)]
  exact (put_step4_slot0 _ c off 0 (maxit - 1) (by omega)).2.1

private theorem val_step_mt7_err (buf stk0 : List Int) (off n maxd maxit ai lo npos c : Int)
    (hoff : 0 ≤ off) (hn : 1 ≤ n) (hfit : off + n ≤ aU8VecLenTyped buf)
    (hit : 1 ≤ maxit) (hstk : 5 ≤ aI64VecLenTyped stk0)
    (hn255 : aU8VecRefTyped buf off ≠ 255) (hnp : 0 ≤ npos) (hc : c < 0)
    (hdh : cbor_checked_cbor_decode_head_into_typed buf off (off + n) true stk0 =
           cbor_checked_put_head5_typed stk0 7 ai 0 lo npos)
    (hmt7 : cbor_checked_validate_mt7_typed ai 0 lo npos true = c) :
    aI64VecRefTyped (cbor_checked_cbor_val_step_typed buf off (off + n) 0 stk0 maxd maxit true) 0 = c := by
  have hsk0 : cbor_checked_start_key_if_needed_typed stk0 0 off = stk0 := by
    unfold cbor_checked_start_key_if_needed_typed; simp
  have hoob_step : ((((decide (off < 0)) || (decide (off ≥ off + n))) || (decide (off ≥ aU8VecLenTyped buf))) ||
                    (decide ((0 : Int) < 0))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  unfold cbor_checked_cbor_val_step_typed
  simp only [hoob_step, Bool.false_eq_true, hn255, show ¬ (maxit ≤ 0) by omega, ↓reduceDIte, hsk0, hdh]
  have hp5 := put_head5_slots stk0 7 ai 0 lo npos hstk
  generalize hs0 : cbor_checked_put_head5_typed stk0 7 ai 0 lo npos = s0
  rw [hs0] at hp5
  have hpl : 5 ≤ aI64VecLenTyped s0 := by rw [hp5.1]; omega
  rw [get_i64_ib s0 0 (by omega) (by omega), get_i64_ib s0 1 (by omega) (by omega),
      get_i64_ib s0 2 (by omega) (by omega), get_i64_ib s0 3 (by omega) (by omega),
      get_i64_ib s0 4 (by omega) (by omega),
      hp5.2.1, hp5.2.2.1, hp5.2.2.2.1, hp5.2.2.2.2.1, hp5.2.2.2.2.2.1]
  simp only [show ¬ (npos < 0) by omega, show ¬ ((7 : Int) = 0) by omega, show ¬ ((7 : Int) = 1) by omega,
             show ¬ ((7 : Int) = 2) by omega, show ¬ ((7 : Int) = 3) by omega, show ¬ ((7 : Int) = 4) by omega,
             show ¬ ((7 : Int) = 5) by omega, show ¬ ((7 : Int) = 6) by omega, Bool.or_self,
             Bool.false_eq_true, ↓reduceDIte, hmt7, hc]
  exact (put_step4_slot0 s0 c off 0 (maxit - 1) (by omega)).2.1

private theorem cbor_validate_into_sound_core (buf stk0 : List Int) (off n maxd maxit : Int) (exact : Bool)
    (hoff : 0 ≤ off) (hn : 1 ≤ n) (hfit : off + n ≤ aU8VecLenTyped buf)
    (hd1 : 1 ≤ maxd) (hd2 : maxd ≤ 128) (hit : 1 ≤ maxit)
    (hstk_len : 5 + maxd * 5 ≤ aI64VecLenTyped stk0) :
    let s := cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit true n (by omega)
    let r := aI64VecRefTyped s 0
    let res := if r ≥ 0 ∧ exact = true ∧ r ≠ off + n then -1 else r
    let ib := aU8VecRefTyped buf off
    let mt := ib / 32
    let ai := ib % 32
    (ai = 31 → res = -4) ∧
    (28 ≤ ai ∧ ai ≤ 30 → res = -3) ∧
    (mt = 7 ∧ ai = 24 ∧ 2 ≤ n ∧ aU8VecRefTyped buf (off + 1) < 32 → res = -6) ∧
    (mt ≠ 7 ∧ ai = 24 ∧ 2 ≤ n ∧ aU8VecRefTyped buf (off + 1) < 24 → res = -5) ∧
    (mt = 7 ∧ ai = 25 ∧ 3 ≤ n ∧
      ¬ Rfc8949FloatCanon 25 0 (cbor_checked_read_be16_typed buf (off + 1)) → res = -5) ∧
    (mt = 3 ∧ ai ≤ 23 ∧ 1 + ai ≤ n ∧ ¬ Rfc3629Valid buf (off + 1) (off + 1 + ai) → res = -7) ∧
    ((mt = 2 ∨ mt = 3 ∨ mt = 4) ∧ ai ≤ 23 ∧ n < 1 + ai → res = -1) ∧
    ((mt = 0 ∨ mt = 1) ∧ ai ≤ 23 ∧ exact = true ∧ 2 ≤ n → res = -1) := by
  have hval_err : ∀ c, c < 0 →
      aI64VecRefTyped (cbor_checked_cbor_val_step_typed buf off (off + n) 0 stk0 maxd maxit true) 0 = c →
      (let r := aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit true n (by omega)) 0
       if r ≥ 0 ∧ exact = true ∧ r ≠ off + n then -1 else r) = c := by
    intro c hc hst
    have hlp : aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit true n (by omega)) 0 = c := by
      rw [val_step_error_propagates buf stk0 off (off + n) 0 maxd maxit n true hn (by omega) (by omega), hst]
    dsimp only; rw [hlp]; simp only [show ¬ (c ≥ 0) by omega, false_and, ↓reduceIte]
  have hb := u8Ref_bounds buf off
  have hsk0 : cbor_checked_start_key_if_needed_typed stk0 0 off = stk0 := by
    unfold cbor_checked_start_key_if_needed_typed; simp
  have hoob_step : ((((decide (off < 0)) || (decide (off ≥ off + n))) || (decide (off ≥ aU8VecLenTyped buf))) ||
                    (decide ((0 : Int) < 0))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hoob_dh : (((((decide (off < 0)) || (decide (off + n < 0))) || (decide (off + n > aU8VecLenTyped buf))) ||
                   (decide (off ≥ off + n))) || (decide (off ≥ aU8VecLenTyped buf))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro h31
    apply hval_err (-4) (by omega)
    by_cases h255 : aU8VecRefTyped buf off = 255
    · unfold cbor_checked_cbor_val_step_typed
      simp only [hoob_step, Bool.false_eq_true, h255, Bool.true_or, ↓reduceDIte]
      exact (put_step4_slot0 stk0 (-4) off 0 maxit (by omega)).2.1
    · apply val_step_neg_head buf stk0 off n maxd maxit (aU8VecRefTyped buf off / 32) 31 (-4)
        hoff hn hfit hit (by omega) h255 (by omega)
      unfold cbor_checked_cbor_decode_head_into_typed
      simp only [hoob_dh, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq _ 32 (by omega),
                 fmod_pos_eq _ 32 (by omega), h31, show ¬ ((31 : Int) ≤ 23) by omega,
                 show ¬ ((31 : Int) = 24) by omega, show ¬ ((31 : Int) = 25) by omega,
                 show ¬ ((31 : Int) = 26) by omega, show ¬ ((31 : Int) = 27) by omega,
                 show ¬ ((31 : Int) ≤ 30) by omega, Bool.true_or]
  · intro ⟨h28, h30⟩
    apply hval_err (-3) (by omega)
    apply val_step_neg_head buf stk0 off n maxd maxit (aU8VecRefTyped buf off / 32) (aU8VecRefTyped buf off % 32) (-3)
      hoff hn hfit hit (by omega) (by omega) (by omega)
    unfold cbor_checked_cbor_decode_head_into_typed
    simp only [hoob_dh, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq _ 32 (by omega),
               fmod_pos_eq _ 32 (by omega), show ¬ (aU8VecRefTyped buf off % 32 ≤ 23) by omega,
               show ¬ (aU8VecRefTyped buf off % 32 = 24) by omega, show ¬ (aU8VecRefTyped buf off % 32 = 25) by omega,
               show ¬ (aU8VecRefTyped buf off % 32 = 26) by omega, show ¬ (aU8VecRefTyped buf off % 32 = 27) by omega,
               show aU8VecRefTyped buf off % 32 ≤ 30 by omega]
  · intro ⟨hmt7, hai24, hn2, hb1⟩
    apply hval_err (-6) (by omega)
    apply val_step_neg_head buf stk0 off n maxd maxit 7 24 (-6)
      hoff hn hfit hit (by omega) (by omega) (by omega)
    have hsf : cbor_checked_cbor_simple_valid_p_typed 24 (aU8VecRefTyped buf (off + 1)) = false := by
      cases hv : cbor_checked_cbor_simple_valid_p_typed 24 (aU8VecRefTyped buf (off + 1))
      · rfl
      · exfalso; have := (cbor_simple_valid_iff 24 _).1 hv; unfold Rfc8949SimpleValid at this; omega
    unfold cbor_checked_cbor_decode_head_into_typed
    simp only [hoob_dh, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq _ 32 (by omega),
               fmod_pos_eq _ 32 (by omega), hmt7, hai24, show ¬ ((24 : Int) ≤ 23) by omega,
               show ¬ (off + n - off < 2) by omega, cbor_get_u8_eq buf (off + 1) (by omega) (by omega),
               hsf, decide_true, Bool.true_and, Bool.not_false]
  · intro ⟨hmt7, hai24, hn2, hb1⟩
    apply hval_err (-5) (by omega)
    apply val_step_neg_head buf stk0 off n maxd maxit (aU8VecRefTyped buf off / 32) 24 (-5)
      hoff hn hfit hit (by omega) (by omega) (by omega)
    unfold cbor_checked_cbor_decode_head_into_typed
    simp only [hoob_dh, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq _ 32 (by omega),
               fmod_pos_eq _ 32 (by omega), hai24, show ¬ ((24 : Int) ≤ 23) by omega,
               show ¬ (off + n - off < 2) by omega, cbor_get_u8_eq buf (off + 1) (by omega) (by omega),
               hmt7, decide_false, Bool.not_false, Bool.true_and,
               show decide (aU8VecRefTyped buf (off + 1) < 24) = true by simp only [decide_eq_true_eq]; exact hb1]
  · intro ⟨hmt7, hai25, hn3, hnc⟩
    apply hval_err (-5) (by omega)
    apply val_step_neg_head buf stk0 off n maxd maxit 7 25 (-5)
      hoff hn hfit hit (by omega) (by omega) (by omega)
    have hff : cbor_checked_cbor_float_canon_p_typed 25 0 (cbor_checked_read_be16_typed buf (off + 1)) = false := by
      cases hv : cbor_checked_cbor_float_canon_p_typed 25 0 (cbor_checked_read_be16_typed buf (off + 1))
      · rfl
      · exfalso; exact hnc ((cbor_float_canon_iff 25 0 _).1 hv)
    unfold cbor_checked_cbor_decode_head_into_typed
    simp only [hoob_dh, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq _ 32 (by omega),
               fmod_pos_eq _ 32 (by omega), hmt7, hai25, show ¬ ((25 : Int) ≤ 23) by omega,
               show ¬ ((25 : Int) = 24) by omega, show ¬ (off + n - off < 3) by omega,
               hff, decide_true, Bool.true_and, Bool.not_false]
  · intro ⟨hmt3, hai23, hnfit, hbadu⟩
    apply hval_err (-7) (by omega)
    unfold cbor_checked_cbor_val_step_typed
    simp only [hoob_step, Bool.false_eq_true, show ¬ (aU8VecRefTyped buf off = 255) by omega,
               show ¬ (maxit ≤ 0) by omega, ↓reduceDIte, hsk0]
    have hdh : cbor_checked_cbor_decode_head_into_typed buf off (off + n) true stk0 =
        cbor_checked_put_head5_typed stk0 3 (aU8VecRefTyped buf off % 32) 0 (aU8VecRefTyped buf off % 32) (off + 1) := by
      unfold cbor_checked_cbor_decode_head_into_typed
      simp only [hoob_dh, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq _ 32 (by omega),
                 fmod_pos_eq _ 32 (by omega), hmt3, hai23]
    have hp5 := put_head5_slots stk0 3 (aU8VecRefTyped buf off % 32) 0 (aU8VecRefTyped buf off % 32) (off + 1) (by omega)
    have huf : cbor_checked_cbor_utf8_valid_p_typed buf (off + 1) (off + 1 + aU8VecRefTyped buf off % 32) = false := by
      cases hv : cbor_checked_cbor_utf8_valid_p_typed buf (off + 1) (off + 1 + aU8VecRefTyped buf off % 32)
      · rfl
      · exfalso; exact hbadu ((cbor_utf8_valid_iff buf (off + 1) (off + 1 + aU8VecRefTyped buf off % 32)).1 hv).2.2.2
    rw [hdh]
    generalize hs0 : cbor_checked_put_head5_typed stk0 3 (aU8VecRefTyped buf off % 32) 0 (aU8VecRefTyped buf off % 32) (off + 1) = s0
    rw [hs0] at hp5
    have hpl : 5 ≤ aI64VecLenTyped s0 := by rw [hp5.1]; omega
    rw [get_i64_ib s0 0 (by omega) (by omega), get_i64_ib s0 1 (by omega) (by omega),
        get_i64_ib s0 2 (by omega) (by omega), get_i64_ib s0 3 (by omega) (by omega),
        get_i64_ib s0 4 (by omega) (by omega),
        hp5.2.1, hp5.2.2.1, hp5.2.2.2.1, hp5.2.2.2.2.1, hp5.2.2.2.2.2.1]
    simp only [show ¬ (off + 1 < 0) by omega, show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 1) by omega,
               show ¬ ((3 : Int) = 2) by omega, show ¬ (aU8VecRefTyped buf off % 32 = 31) by omega,
               show (((decide ((0 : Int) > 0)) || (decide (aU8VecRefTyped buf off % 32 < 0))) ||
                     (decide (aU8VecRefTyped buf off % 32 > off + n - (off + 1)))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               huf, Bool.not_false, Bool.or_true, Bool.or_false, Bool.false_eq_true, ↓reduceDIte]
    exact (put_step4_slot0 s0 (-7) off 0 (maxit - 1) (by omega)).2.1
  · intro ⟨hmt, hai23, htrunc⟩
    apply hval_err (-1) (by omega)
    unfold cbor_checked_cbor_val_step_typed
    simp only [hoob_step, Bool.false_eq_true, show ¬ (aU8VecRefTyped buf off = 255) by omega,
               show ¬ (maxit ≤ 0) by omega, ↓reduceDIte, hsk0]
    have hdh : cbor_checked_cbor_decode_head_into_typed buf off (off + n) true stk0 =
        cbor_checked_put_head5_typed stk0 (aU8VecRefTyped buf off / 32) (aU8VecRefTyped buf off % 32) 0
          (aU8VecRefTyped buf off % 32) (off + 1) := by
      unfold cbor_checked_cbor_decode_head_into_typed
      simp only [hoob_dh, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq _ 32 (by omega),
                 fmod_pos_eq _ 32 (by omega), hai23]
    have hp5 := put_head5_slots stk0 (aU8VecRefTyped buf off / 32) (aU8VecRefTyped buf off % 32) 0
                  (aU8VecRefTyped buf off % 32) (off + 1) (by omega)
    rw [hdh]
    generalize hs0 : cbor_checked_put_head5_typed stk0 (aU8VecRefTyped buf off / 32)
                       (aU8VecRefTyped buf off % 32) 0 (aU8VecRefTyped buf off % 32) (off + 1) = s0
    rw [hs0] at hp5
    have hpl : 5 ≤ aI64VecLenTyped s0 := by rw [hp5.1]; omega
    rw [get_i64_ib s0 0 (by omega) (by omega), get_i64_ib s0 1 (by omega) (by omega),
        get_i64_ib s0 2 (by omega) (by omega), get_i64_ib s0 3 (by omega) (by omega),
        get_i64_ib s0 4 (by omega) (by omega),
        hp5.2.1, hp5.2.2.1, hp5.2.2.2.1, hp5.2.2.2.2.1, hp5.2.2.2.2.2.1]
    simp only [show ¬ (off + 1 < 0) by omega, show ¬ (aU8VecRefTyped buf off % 32 = 31) by omega]
    have hovf : (((decide ((0 : Int) > 0)) || (decide (aU8VecRefTyped buf off % 32 < 0))) ||
                 (decide (aU8VecRefTyped buf off % 32 > off + n - (off + 1)))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    rcases hmt with h2 | h3 | h4
    · simp only [h2, show ¬ ((2 : Int) = 0) by omega, show ¬ ((2 : Int) = 1) by omega,
                 hovf, Bool.true_or, Bool.or_false, Bool.false_eq_true, ↓reduceDIte]
      exact (put_step4_slot0 s0 (-1) off 0 (maxit - 1) (by omega)).2.1
    · simp only [h3, show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 1) by omega,
                 show ¬ ((3 : Int) = 2) by omega, hovf, Bool.or_true, Bool.or_false,
                 Bool.false_eq_true, ↓reduceDIte]
      exact (put_step4_slot0 s0 (-1) off 0 (maxit - 1) (by omega)).2.1
    · simp only [h4, show ¬ ((4 : Int) = 0) by omega, show ¬ ((4 : Int) = 1) by omega,
                 show ¬ ((4 : Int) = 2) by omega, show ¬ ((4 : Int) = 3) by omega,
                 show ¬ ((0 : Int) ≥ maxd) by omega, hovf, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
      exact (put_step4_slot0 s0 (-1) off 0 (maxit - 1) (by omega)).2.1
  · intro ⟨hmt, hai23, hex, hn2⟩
    have hdh : cbor_checked_cbor_decode_head_into_typed buf off (off + n) true stk0 =
        cbor_checked_put_head5_typed stk0 (aU8VecRefTyped buf off / 32) (aU8VecRefTyped buf off % 32) 0
          (aU8VecRefTyped buf off % 32) (off + 1) := by
      unfold cbor_checked_cbor_decode_head_into_typed
      simp only [hoob_dh, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq _ 32 (by omega),
                 fmod_pos_eq _ 32 (by omega), hai23]
    have hp5 := put_head5_slots stk0 (aU8VecRefTyped buf off / 32) (aU8VecRefTyped buf off % 32) 0
                  (aU8VecRefTyped buf off % 32) (off + 1) (by omega)
    have hpl : 5 ≤ aI64VecLenTyped (cbor_checked_put_head5_typed stk0 (aU8VecRefTyped buf off / 32)
                  (aU8VecRefTyped buf off % 32) 0 (aU8VecRefTyped buf off % 32) (off + 1)) := by
      rw [hp5.1]; omega
    have hstep_eq : cbor_checked_cbor_val_step_typed buf off (off + n) 0 stk0 maxd maxit true =
        cbor_checked_finish_item_step_typed buf (off + 1) 0
          (cbor_checked_put_head5_typed stk0 (aU8VecRefTyped buf off / 32) (aU8VecRefTyped buf off % 32) 0
            (aU8VecRefTyped buf off % 32) (off + 1)) maxd (maxit - 1) true 0 := by
      unfold cbor_checked_cbor_val_step_typed
      simp only [hoob_step, Bool.false_eq_true, show ¬ (aU8VecRefTyped buf off = 255) by omega,
                 show ¬ (maxit ≤ 0) by omega, ↓reduceDIte, hsk0, hdh]
      generalize hs0 : cbor_checked_put_head5_typed stk0 (aU8VecRefTyped buf off / 32)
                         (aU8VecRefTyped buf off % 32) 0 (aU8VecRefTyped buf off % 32) (off + 1) = s0
      rw [hs0] at hp5 hpl
      rw [get_i64_ib s0 0 (by omega) (by omega), get_i64_ib s0 1 (by omega) (by omega),
          get_i64_ib s0 2 (by omega) (by omega), get_i64_ib s0 3 (by omega) (by omega),
          get_i64_ib s0 4 (by omega) (by omega),
          hp5.2.1, hp5.2.2.1, hp5.2.2.2.1, hp5.2.2.2.2.1, hp5.2.2.2.2.2.1]
      simp only [show ¬ (off + 1 < 0) by omega, ↓reduceDIte]
      rcases hmt with h0 | h1
      · simp only [h0, decide_true, Bool.true_or, ↓reduceDIte]
      · simp only [h1, decide_true, Bool.or_true, ↓reduceDIte]
    have hfin := finish_item_sp0 buf
      (cbor_checked_put_head5_typed stk0 (aU8VecRefTyped buf off / 32) (aU8VecRefTyped buf off % 32) 0
        (aU8VecRefTyped buf off % 32) (off + 1)) (off + 1) maxd (maxit - 1) true 0 hpl
    have hlp : aI64VecRefTyped (cbor_checked_cbor_val_loop_typed buf off (off + n) 0 stk0 maxd maxit true n (by omega)) 0 = off + 1 := by
      rw [val_step_done_returns buf stk0 off (off + n) 0 maxd maxit n true hn (by omega) (by rw [hstep_eq]; exact hfin.1),
          hstep_eq, hfin.2]
    rw [hlp]; split
    · rfl
    · rename_i hneg; exfalso; exact hneg ⟨by omega, hex, by omega⟩

theorem cbor_validate_sound (buf : List Int) (off n maxd maxit : Int) (exact : Bool)
    (hoff : 0 ≤ off) (hn : 1 ≤ n) (hfit : off + n ≤ aU8VecLenTyped buf)
    (hd1 : 1 ≤ maxd) (hd2 : maxd ≤ 128) (hit : 1 ≤ maxit) :
    let res := cbor_checked_cbor_validate_typed buf off n maxd maxit true exact
    let ib := aU8VecRefTyped buf off
    let mt := ib / 32
    let ai := ib % 32
    (ai = 31 → res = -4) ∧
    (28 ≤ ai ∧ ai ≤ 30 → res = -3) ∧
    (mt = 7 ∧ ai = 24 ∧ 2 ≤ n ∧ aU8VecRefTyped buf (off + 1) < 32 → res = -6) ∧
    (mt ≠ 7 ∧ ai = 24 ∧ 2 ≤ n ∧ aU8VecRefTyped buf (off + 1) < 24 → res = -5) ∧
    (mt = 7 ∧ ai = 25 ∧ 3 ≤ n ∧
      ¬ Rfc8949FloatCanon 25 0 (cbor_checked_read_be16_typed buf (off + 1)) → res = -5) ∧
    (mt = 3 ∧ ai ≤ 23 ∧ 1 + ai ≤ n ∧ ¬ Rfc3629Valid buf (off + 1) (off + 1 + ai) → res = -7) ∧
    ((mt = 2 ∨ mt = 3 ∨ mt = 4) ∧ ai ≤ 23 ∧ n < 1 + ai → res = -1) ∧
    ((mt = 0 ∨ mt = 1) ∧ ai ≤ 23 ∧ exact = true ∧ 2 ≤ n → res = -1) := by
  have hveq := validate_eq_loop_res buf off n maxd maxit true exact hoff hn hfit hd1 hd2 hit
  have hcore := cbor_validate_into_sound_core buf
                  (cbor_checked_put_i64_typed (aI64VecMakeTyped (6 + maxd * 6) 0) 5 (n * 8 + 256))
                  off n maxd maxit exact hoff hn hfit hd1 hd2 hit
                  (by rw [cbor_put_i64_len, i64Len_make _ 0 (by omega)]; omega)
  rw [hveq]; exact hcore

/-! ## Section 5: Core Validator Invariants, Det MT 7 Head & Wrapper Bounds (Round-1 Hardening) -/

/-- `cbor-decode-head` in deterministic mode enforces RFC 8949 MT 7 simple value validity (`-6`)
    and canonical shortest IEEE 754 floats (`-5`) for `ai in {25, 26, 27}`. -/
theorem cbor_decode_head_det_mt7 (buf : List Int) (pos endp : Int)
    (hp : 0 ≤ pos) (hlt : pos < endp) (he : endp ≤ aU8VecLenTyped buf) :
    match cbor_checked_cbor_decode_head_typed buf pos endp true with
    | CborCheckedCborheadres.cbor_checked_cborheadres _ _ _ _ npos =>
      let ib := aU8VecRefTyped buf pos
      let mt := ib / 32
      let ai := ib % 32
      (mt = 7 ∧ ai = 24 ∧ 2 ≤ endp - pos ∧ ¬ Rfc8949SimpleValid 24 (aU8VecRefTyped buf (pos + 1)) → npos = -6) ∧
      (mt = 7 ∧ ai = 25 ∧ 3 ≤ endp - pos ∧ ¬ Rfc8949FloatCanon 25 0 (cbor_checked_read_be16_typed buf (pos + 1)) → npos = -5) ∧
      (mt = 7 ∧ ai = 26 ∧ 5 ≤ endp - pos ∧ ¬ Rfc8949FloatCanon 26 0 (cbor_checked_read_be32_typed buf (pos + 1)) → npos = -5) ∧
      (mt = 7 ∧ ai = 27 ∧ 9 ≤ endp - pos ∧
        ¬ Rfc8949FloatCanon 27 (cbor_checked_read_be32_typed buf (pos + 1)) (cbor_checked_read_be32_typed buf (pos + 5)) → npos = -5) := by
  unfold cbor_checked_cbor_decode_head_typed
  have hoob : (((((decide (pos < 0)) || (decide (endp < 0))) || (decide (endp > aU8VecLenTyped buf))) ||
                (decide (pos ≥ endp))) || (decide (pos ≥ aU8VecLenTyped buf))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [hoob, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq _ 32 (by omega), fmod_pos_eq _ 32 (by omega)]
  have hb := u8Ref_bounds buf pos
  by_cases h23 : aU8VecRefTyped buf pos % 32 ≤ 23
  · rw [dite_eq_left_of_eq_true (eq_true h23)]; dsimp only
    exact ⟨fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
  · rw [dite_eq_right_of_eq_false (eq_false h23)]
    by_cases h24 : aU8VecRefTyped buf pos % 32 = 24
    · rw [dite_eq_left_of_eq_true (eq_true h24)]
      refine ⟨fun ⟨hmt, _, hrem, hns⟩ => ?_, fun h => by omega, fun h => by omega, fun h => by omega⟩
      have hsf : cbor_checked_cbor_simple_valid_p_typed 24 (aU8VecRefTyped buf (pos + 1)) = false := by
        cases hv : cbor_checked_cbor_simple_valid_p_typed 24 (aU8VecRefTyped buf (pos + 1))
        · rfl
        · exfalso; exact hns ((cbor_simple_valid_iff 24 _).1 hv)
      rw [dite_eq_right_of_eq_false (eq_false (show ¬ (endp - pos < 2) by omega)),
          cbor_get_u8_eq buf (pos + 1) (by omega) (by omega)]
      simp only [hmt, hsf, Bool.not_false, ↓reduceDIte]
    · rw [dite_eq_right_of_eq_false (eq_false h24)]
      by_cases h25 : aU8VecRefTyped buf pos % 32 = 25
      · rw [dite_eq_left_of_eq_true (eq_true h25)]
        refine ⟨fun h => by omega, fun ⟨hmt, _, hrem, hnf⟩ => ?_, fun h => by omega, fun h => by omega⟩
        have hff : cbor_checked_cbor_float_canon_p_typed 25 0 (cbor_checked_read_be16_typed buf (pos + 1)) = false := by
          cases hv : cbor_checked_cbor_float_canon_p_typed 25 0 (cbor_checked_read_be16_typed buf (pos + 1))
          · rfl
          · exfalso; exact hnf ((cbor_float_canon_iff 25 0 _).1 hv)
        rw [dite_eq_right_of_eq_false (eq_false (show ¬ (endp - pos < 3) by omega))]
        simp only [hmt, hff, Bool.not_false, ↓reduceDIte]
      · rw [dite_eq_right_of_eq_false (eq_false h25)]
        by_cases h26 : aU8VecRefTyped buf pos % 32 = 26
        · rw [dite_eq_left_of_eq_true (eq_true h26)]
          refine ⟨fun h => by omega, fun h => by omega, fun ⟨hmt, _, hrem, hnf⟩ => ?_, fun h => by omega⟩
          have hff : cbor_checked_cbor_float_canon_p_typed 26 0 (cbor_checked_read_be32_typed buf (pos + 1)) = false := by
            cases hv : cbor_checked_cbor_float_canon_p_typed 26 0 (cbor_checked_read_be32_typed buf (pos + 1))
            · rfl
            · exfalso; exact hnf ((cbor_float_canon_iff 26 0 _).1 hv)
          rw [dite_eq_right_of_eq_false (eq_false (show ¬ (endp - pos < 5) by omega))]
          simp only [hmt, hff, Bool.not_false, ↓reduceDIte]
        · rw [dite_eq_right_of_eq_false (eq_false h26)]
          by_cases h27 : aU8VecRefTyped buf pos % 32 = 27
          · rw [dite_eq_left_of_eq_true (eq_true h27)]
            refine ⟨fun h => by omega, fun h => by omega, fun h => by omega, fun ⟨hmt, _, hrem, hnf⟩ => ?_⟩
            have hff : cbor_checked_cbor_float_canon_p_typed 27
                (cbor_checked_read_be32_typed buf (pos + 1)) (cbor_checked_read_be32_typed buf (pos + 5)) = false := by
              cases hv : cbor_checked_cbor_float_canon_p_typed 27
                  (cbor_checked_read_be32_typed buf (pos + 1)) (cbor_checked_read_be32_typed buf (pos + 5))
              · rfl
              · exfalso; exact hnf ((cbor_float_canon_iff 27 _ _).1 hv)
            rw [dite_eq_right_of_eq_false (eq_false (show ¬ (endp - pos < 9) by omega))]
            simp only [hmt, hff, Bool.not_false, ↓reduceDIte]
          · rw [dite_eq_right_of_eq_false (eq_false h27)]
            by_cases h30 : aU8VecRefTyped buf pos % 32 ≤ 30
            · rw [dite_eq_left_of_eq_true (eq_true h30)]; dsimp only
              exact ⟨fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
            · rw [dite_eq_right_of_eq_false (eq_false h30)]
              rw [dite_eq_left_of_eq_true (eq_true (by simp))]; dsimp only
              exact ⟨fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩

/-- Indefinite byte/text string chunk invariants (pins S1/C25 nested indef `-4`, S2/C26 MT mismatch `-9`,
    and S3/C27 invalid chunk UTF-8 `-7`). -/
theorem cbor_scan_indef_rejects_bad_chunks (buf stk : List Int) (pos endp mt items : Int)
    (hp : 0 ≤ pos) (hlt : pos < endp) (he : endp ≤ aU8VecLenTyped buf)
    (hmt : mt = 2 ∨ mt = 3) (hit : 1 ≤ items) (hstk : 5 ≤ aI64VecLenTyped stk) :
    let res := aI64VecRefTyped (cbor_checked_cbor_scan_indef_str_typed buf pos endp mt items stk) 0
    let ib := aU8VecRefTyped buf pos
    let cmt := ib / 32
    let cai := ib % 32
    -- S1: nested indefinite chunk (`cai = 31`, `cmt = mt`) rejected with `-4`
    (cmt = mt ∧ cai = 31 → res = -4) ∧
    -- S2: chunk with mismatched major type (`cmt ≠ mt`, `cai ≤ 23`) rejected with `-9`
    (cmt ≠ mt ∧ cai ≤ 23 → res = -9) ∧
    -- S3: indefinite MT 3 chunk with invalid RFC 3629 UTF-8 rejected with `-7`
    (mt = 3 ∧ cmt = 3 ∧ cai ≤ 23 ∧ pos + 1 + cai ≤ endp ∧
      ¬ Rfc3629Valid buf (pos + 1) (pos + 1 + cai) → res = -7) := by
  have hstr_eq : cbor_checked_cbor_scan_indef_str_typed buf pos endp mt items stk =
      cbor_checked_cbor_scan_indef_loop_typed buf pos endp mt items stk (endp - pos) (by omega) := by
    unfold cbor_checked_cbor_scan_indef_str_typed
    rw [dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega))]
  have hoob_dh : (((((decide (pos < 0)) || (decide (endp < 0))) || (decide (endp > aU8VecLenTyped buf))) ||
                   (decide (pos ≥ endp))) || (decide (pos ≥ aU8VecLenTyped buf))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hb := u8Ref_bounds buf pos
  refine ⟨?_, ?_, ?_⟩
  · -- S1: nested indefinite chunk -> -4
    intro ⟨hcmt, hcai⟩
    rw [hstr_eq, cbor_checked_cbor_scan_indef_loop_typed]
    have hdh : cbor_checked_cbor_decode_head_into_typed buf pos endp false stk =
        cbor_checked_put_head5_typed stk mt 31 0 0 (pos + 1) := by
      unfold cbor_checked_cbor_decode_head_into_typed
      simp only [hoob_dh, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq _ 32 (by omega),
                 fmod_pos_eq _ 32 (by omega), hcmt, hcai,
                 show ¬ ((31 : Int) ≤ 23) by omega, show ¬ ((31 : Int) = 24) by omega,
                 show ¬ ((31 : Int) = 25) by omega, show ¬ ((31 : Int) = 26) by omega,
                 show ¬ ((31 : Int) = 27) by omega, show ¬ ((31 : Int) ≤ 30) by omega,
                 show (((false || decide (mt = 0)) || decide (mt = 1)) || decide (mt = 6)) = false by
                   rcases hmt with rfl | rfl <;> decide,
                 Bool.false_eq_true, ↓reduceDIte]
    have hp5 := put_head5_slots stk mt 31 0 0 (pos + 1) hstk
    simp only [show ¬ (endp - pos ≤ 0) by omega,
               show ((((decide (pos < 0)) || (decide (pos ≥ endp))) || (decide (pos ≥ aU8VecLenTyped buf)))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               show ¬ (aU8VecRefTyped buf pos = 255) by omega, show ¬ (items ≤ 0) by omega,
               Bool.false_eq_true, ↓reduceDIte, hdh]
    generalize hs0 : cbor_checked_put_head5_typed stk mt 31 0 0 (pos + 1) = s0
    rw [hs0] at hp5
    have hsl : 5 ≤ aI64VecLenTyped s0 := by rw [hp5.1]; omega
    rw [get_i64_ib s0 0 (by omega) (by omega), get_i64_ib s0 1 (by omega) (by omega),
        get_i64_ib s0 2 (by omega) (by omega), get_i64_ib s0 3 (by omega) (by omega),
        get_i64_ib s0 4 (by omega) (by omega),
        hp5.2.1, hp5.2.2.1, hp5.2.2.2.1, hp5.2.2.2.2.1, hp5.2.2.2.2.2.1]
    simp only [show ¬ (pos + 1 < 0) by omega, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    exact (put_res2_slot0 s0 (-4) items (by omega)).2.1
  · -- S2: chunk MT mismatch -> -9
    intro ⟨hcmt, hcai⟩
    rw [hstr_eq, cbor_checked_cbor_scan_indef_loop_typed]
    have hdh : cbor_checked_cbor_decode_head_into_typed buf pos endp false stk =
        cbor_checked_put_head5_typed stk (aU8VecRefTyped buf pos / 32) (aU8VecRefTyped buf pos % 32)
          0 (aU8VecRefTyped buf pos % 32) (pos + 1) := by
      unfold cbor_checked_cbor_decode_head_into_typed
      simp only [hoob_dh, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq _ 32 (by omega),
                 fmod_pos_eq _ 32 (by omega), hcai]
    have hp5 := put_head5_slots stk (aU8VecRefTyped buf pos / 32) (aU8VecRefTyped buf pos % 32)
                  0 (aU8VecRefTyped buf pos % 32) (pos + 1) hstk
    simp only [show ¬ (endp - pos ≤ 0) by omega,
               show ((((decide (pos < 0)) || (decide (pos ≥ endp))) || (decide (pos ≥ aU8VecLenTyped buf)))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               show ¬ (aU8VecRefTyped buf pos = 255) by omega, show ¬ (items ≤ 0) by omega,
               Bool.false_eq_true, ↓reduceDIte, hdh]
    generalize hs0 : cbor_checked_put_head5_typed stk (aU8VecRefTyped buf pos / 32)
                       (aU8VecRefTyped buf pos % 32) 0 (aU8VecRefTyped buf pos % 32) (pos + 1) = s0
    rw [hs0] at hp5
    have hsl : 5 ≤ aI64VecLenTyped s0 := by rw [hp5.1]; omega
    rw [get_i64_ib s0 0 (by omega) (by omega), get_i64_ib s0 1 (by omega) (by omega),
        get_i64_ib s0 2 (by omega) (by omega), get_i64_ib s0 3 (by omega) (by omega),
        get_i64_ib s0 4 (by omega) (by omega),
        hp5.2.1, hp5.2.2.1, hp5.2.2.2.1, hp5.2.2.2.2.1, hp5.2.2.2.2.2.1]
    simp only [show ¬ (pos + 1 < 0) by omega,
               show (!decide (aU8VecRefTyped buf pos / 32 = mt)) = true by
                 simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hcmt,
               ↓reduceDIte]
    exact (put_res2_slot0 s0 (-9) items (by omega)).2.1
  · -- S3: indefinite MT 3 chunk with invalid UTF-8 -> -7
    intro ⟨hmt3, hcmt, hcai, hfitc, hbadu⟩
    subst hmt3
    rw [hstr_eq, cbor_checked_cbor_scan_indef_loop_typed]
    have hdh : cbor_checked_cbor_decode_head_into_typed buf pos endp false stk =
        cbor_checked_put_head5_typed stk 3 (aU8VecRefTyped buf pos % 32)
          0 (aU8VecRefTyped buf pos % 32) (pos + 1) := by
      unfold cbor_checked_cbor_decode_head_into_typed
      simp only [hoob_dh, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq _ 32 (by omega),
                 fmod_pos_eq _ 32 (by omega), hcmt, hcai]
    have hp5 := put_head5_slots stk 3 (aU8VecRefTyped buf pos % 32)
                  0 (aU8VecRefTyped buf pos % 32) (pos + 1) hstk
    have huf : cbor_checked_cbor_utf8_valid_p_typed buf (pos + 1) (pos + 1 + aU8VecRefTyped buf pos % 32) = false := by
      cases hv : cbor_checked_cbor_utf8_valid_p_typed buf (pos + 1) (pos + 1 + aU8VecRefTyped buf pos % 32)
      · rfl
      · exfalso; exact hbadu ((cbor_utf8_valid_iff buf (pos + 1) (pos + 1 + aU8VecRefTyped buf pos % 32)).1 hv).2.2.2
    simp only [show ¬ (endp - pos ≤ 0) by omega,
               show ((((decide (pos < 0)) || (decide (pos ≥ endp))) || (decide (pos ≥ aU8VecLenTyped buf)))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               show ¬ (aU8VecRefTyped buf pos = 255) by omega, show ¬ (items ≤ 0) by omega,
               Bool.false_eq_true, ↓reduceDIte, hdh]
    generalize hs0 : cbor_checked_put_head5_typed stk 3 (aU8VecRefTyped buf pos % 32)
                       0 (aU8VecRefTyped buf pos % 32) (pos + 1) = s0
    rw [hs0] at hp5
    have hsl : 5 ≤ aI64VecLenTyped s0 := by rw [hp5.1]; omega
    rw [get_i64_ib s0 0 (by omega) (by omega), get_i64_ib s0 1 (by omega) (by omega),
        get_i64_ib s0 2 (by omega) (by omega), get_i64_ib s0 3 (by omega) (by omega),
        get_i64_ib s0 4 (by omega) (by omega),
        hp5.2.1, hp5.2.2.1, hp5.2.2.2.1, hp5.2.2.2.2.1, hp5.2.2.2.2.2.1]
    simp only [show ¬ (pos + 1 < 0) by omega, decide_true, Bool.not_true,
               show ¬ (aU8VecRefTyped buf pos % 32 = 31) by omega,
               show (((decide ((0 : Int) > 0)) || (decide (aU8VecRefTyped buf pos % 32 < 0))) ||
                     (decide (aU8VecRefTyped buf pos % 32 > endp - (pos + 1)))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               huf, Bool.not_false, Bool.true_and, Bool.false_eq_true, ↓reduceDIte]
    exact (put_res2_slot0 s0 (-7) items (by omega)).2.1

/-- Core container invariants on `cbor-val-step` (pins S5/C28 definite map requires `2 * lo` bytes,
    and S6/C29 `0xFF` break while awaiting an indefinite map value `kind = 7` rejected with `-4`). -/
theorem cbor_container_invariants (buf stk : List Int) (pos endp sp maxd items : Int) (det : Bool)
    (hp : 0 ≤ pos) (hlt : pos < endp) (he : endp ≤ aU8VecLenTyped buf)
    (hsp0 : 0 ≤ sp) (hmd : 1 ≤ maxd) (hit : 1 ≤ items)
    (hstk : 6 + sp * 6 ≤ aI64VecLenTyped stk) :
    let s := cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det
    -- S5: definite map at `sp = 0` with `lo = ai ≤ 23` pairs and `endp - (pos + 1) < 2 * lo` rejected with `-1`
    (sp = 0 ∧ aU8VecRefTyped buf pos / 32 = 5 ∧ aU8VecRefTyped buf pos % 32 ≤ 23 ∧
      endp - (pos + 1) < 2 * (aU8VecRefTyped buf pos % 32) → aI64VecRefTyped s 0 = -1) ∧
    -- S6: `0xFF` break while top frame expects a map value (`kind = 7`, odd indefinite map) rejected with `-4`
    (1 ≤ sp ∧ aU8VecRefTyped buf pos = 255 ∧
      aI64VecRefTyped stk (6 + (sp - 1) * 6) % 16 = 7 → aI64VecRefTyped s 0 = -4) := by
  have hoob_step : ((((decide (pos < 0)) || (decide (pos ≥ endp))) || (decide (pos ≥ aU8VecLenTyped buf))) ||
                    (decide (sp < 0))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hoob_dh : (((((decide (pos < 0)) || (decide (endp < 0))) || (decide (endp > aU8VecLenTyped buf))) ||
                   (decide (pos ≥ endp))) || (decide (pos ≥ aU8VecLenTyped buf))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hb := u8Ref_bounds buf pos
  refine ⟨?_, ?_⟩
  · -- S5: definite map with fewer than 2 * lo remaining bytes -> -1
    intro ⟨hspz, hmt5, hai23, hshort⟩
    subst hspz
    have hsk0 : cbor_checked_start_key_if_needed_typed stk 0 pos = stk := by
      unfold cbor_checked_start_key_if_needed_typed; simp
    have hdh : cbor_checked_cbor_decode_head_into_typed buf pos endp det stk =
        cbor_checked_put_head5_typed stk 5 (aU8VecRefTyped buf pos % 32) 0 (aU8VecRefTyped buf pos % 32) (pos + 1) := by
      unfold cbor_checked_cbor_decode_head_into_typed
      simp only [hoob_dh, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq _ 32 (by omega),
                 fmod_pos_eq _ 32 (by omega), hmt5, hai23]
    have hp5 := put_head5_slots stk 5 (aU8VecRefTyped buf pos % 32) 0 (aU8VecRefTyped buf pos % 32) (pos + 1) (by omega)
    unfold cbor_checked_cbor_val_step_typed
    simp only [hoob_step, Bool.false_eq_true, show ¬ (aU8VecRefTyped buf pos = 255) by omega,
               show ¬ (items ≤ 0) by omega, ↓reduceDIte, hsk0, hdh]
    generalize hs0 : cbor_checked_put_head5_typed stk 5 (aU8VecRefTyped buf pos % 32) 0
                       (aU8VecRefTyped buf pos % 32) (pos + 1) = s0
    rw [hs0] at hp5
    have hsl : 5 ≤ aI64VecLenTyped s0 := by rw [hp5.1]; omega
    rw [get_i64_ib s0 0 (by omega) (by omega), get_i64_ib s0 1 (by omega) (by omega),
        get_i64_ib s0 2 (by omega) (by omega), get_i64_ib s0 3 (by omega) (by omega),
        get_i64_ib s0 4 (by omega) (by omega),
        hp5.2.1, hp5.2.2.1, hp5.2.2.2.1, hp5.2.2.2.2.1, hp5.2.2.2.2.2.1]
    simp only [show ¬ (pos + 1 < 0) by omega, show ¬ ((5 : Int) = 0) by omega, show ¬ ((5 : Int) = 1) by omega,
               show ¬ ((5 : Int) = 2) by omega, show ¬ ((5 : Int) = 3) by omega, show ¬ ((5 : Int) = 4) by omega,
               show ¬ ((0 : Int) ≥ maxd) by omega, show ¬ (aU8VecRefTyped buf pos % 32 = 31) by omega,
               fdiv_pos_eq _ 2 (by omega), Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
    rw [dite_eq_left_of_eq_true (eq_true (show (((decide ((0 : Int) > 0)) || (decide (aU8VecRefTyped buf pos % 32 < 0))) ||
          (decide (aU8VecRefTyped buf pos % 32 > (endp - (pos + 1)) / 2))) = true by
            simp only [Bool.or_eq_true, decide_eq_true_eq]; omega))]
    exact (put_step4_slot0 s0 (-1) pos 0 (items - 1) (by omega)).2.1
  · -- S6: 0xFF break on odd indefinite map (`kind = 7`) -> -4
    intro ⟨hsp1, h255, hk7⟩
    unfold cbor_checked_cbor_val_step_typed
    simp only [hoob_step, Bool.false_eq_true, h255, ↓reduceDIte]
    cases det
    · simp only [Bool.false_or, show decide (sp ≤ 0) = false by simp [show ¬ (sp ≤ 0) by omega],
                 Bool.false_eq_true, ↓reduceDIte]
      rw [get_i64_ib stk (6 + (sp - 1) * 6) (by omega) (by omega),
          fmod_pos_eq _ 16 (by omega), hk7,
          dite_eq_right_of_eq_false (eq_false (show ¬ (((decide ((7 : Int) = 4)) || (decide ((7 : Int) = 5))) = true) by decide))]
      exact (put_step4_slot0 stk (-4) pos sp items (by omega)).2.1
    · simp only [Bool.true_or, ↓reduceDIte]
      exact (put_step4_slot0 stk (-4) pos sp items (by omega)).2.1

/-- Wrapper soundness for `cbor-stack-len`, `cbor-validate-with-stack`, `cbor-validate`, and `cbor-valid?`
    (seals H1 negative-bounds bypass, M1 `max-depth` overflow, and M2 empty-stack `0` return). -/
theorem cbor_wrapper_bounds_sound (buf stk : List Int) (off n maxd maxit : Int) (det exact : Bool) :
    ((1 ≤ maxd ∧ maxd ≤ 128 → cbor_checked_cbor_stack_len_typed maxd = 6 + maxd * 6) ∧
     (maxd < 1 ∨ maxd > 128 → cbor_checked_cbor_stack_len_typed maxd = -1)) ∧
    ((aI64VecLenTyped stk = 0 ∨ maxd < 1 ∨ maxd > 128 ∨ aI64VecLenTyped stk < 6 + maxd * 6) →
      cbor_checked_cbor_validate_with_stack_typed buf off n maxd maxit det exact stk = -1) ∧
    ((maxd < 1 ∨ maxd > 128) →
      cbor_checked_cbor_validate_typed buf off n maxd maxit det exact = -1) ∧
    ((off < 0 ∨ n ≤ 0 ∨ off > aU8VecLenTyped buf ∨ n > aU8VecLenTyped buf - off) →
      cbor_checked_cbor_valid_p_typed buf off n maxd maxit det = false) := by
  refine ⟨⟨fun h => ?_, fun h => ?_⟩, fun h => ?_, fun h => ?_, fun h => ?_⟩
  · unfold cbor_checked_cbor_stack_len_typed
    rw [dite_eq_left_of_eq_true (eq_true (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega))]
  · unfold cbor_checked_cbor_stack_len_typed
    rw [dite_eq_right_of_eq_false (eq_false (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega))]
  · unfold cbor_checked_cbor_validate_with_stack_typed
    have hgd : (if _h : aI64VecLenTyped stk < 1 then true
                else if _h : maxd < 1 then true
                else if _h : maxd > 128 then true
                else decide (aI64VecLenTyped stk < cbor_checked_cbor_stack_len_typed maxd)) = true := by
      rcases h with h0 | h1 | h2 | h3
      · simp only [show aI64VecLenTyped stk < 1 by omega, ↓reduceDIte]
      · by_cases hlt1 : aI64VecLenTyped stk < 1
        · simp only [hlt1, ↓reduceDIte]
        · simp only [hlt1, h1, ↓reduceDIte]
      · by_cases hlt1 : aI64VecLenTyped stk < 1
        · simp only [hlt1, ↓reduceDIte]
        · by_cases hlt2 : maxd < 1
          · simp only [hlt1, hlt2, ↓reduceDIte]
          · simp only [hlt1, hlt2, h2, ↓reduceDIte]
      · by_cases hlt1 : aI64VecLenTyped stk < 1
        · simp only [hlt1, ↓reduceDIte]
        · by_cases hlt2 : maxd < 1
          · simp only [hlt1, hlt2, ↓reduceDIte]
          · by_cases hgt : maxd > 128
            · simp only [hlt1, hlt2, hgt, ↓reduceDIte]
            · simp only [hlt1, hlt2, hgt, ↓reduceDIte, decide_eq_true_eq]
              unfold cbor_checked_cbor_stack_len_typed
              rw [dite_eq_left_of_eq_true (eq_true (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega))]; omega
    rw [dite_eq_left_of_eq_true (eq_true hgd)]
  · unfold cbor_checked_cbor_validate_typed
    rw [dite_eq_right_of_eq_false (eq_false (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega))]
  · unfold cbor_checked_cbor_valid_p_typed
    rcases h with h1 | h2 | h3 | h4
    · simp only [show ¬ (off ≥ 0) by omega, ↓reduceDIte]
    · by_cases h0 : off ≥ 0
      · simp only [h0, show ¬ (n > 0) by omega, ↓reduceDIte]
      · simp only [h0, ↓reduceDIte]
    · by_cases h0 : off ≥ 0
      · by_cases hn : n > 0
        · simp only [h0, hn, show ¬ (off ≤ aU8VecLenTyped buf) by omega, ↓reduceDIte]
        · simp only [h0, hn, ↓reduceDIte]
      · simp only [h0, ↓reduceDIte]
    · by_cases h0 : off ≥ 0
      · by_cases hn : n > 0
        · by_cases ho : off ≤ aU8VecLenTyped buf
          · simp only [h0, hn, ho, show ¬ (n ≤ aU8VecLenTyped buf - off) by omega, ↓reduceDIte]
          · simp only [h0, hn, ho, ↓reduceDIte]
        · simp only [h0, hn, ↓reduceDIte]
      · simp only [h0, ↓reduceDIte]

/-! ## Section 6: Exact Signed-Zero Wire-Decoding, Structural Equivalence & End-to-End Validation -/

/-- Exact signed-zero wire-decoding classification:
    decoding `f9 00 00` yields flag `1` (`+0.0`), decoding `f9 80 00` yields flag `2` (`-0.0`),
    and decoding any other float16 (including `f9 80 01`) or non-float16 head yields `0`. -/
theorem cbor_head_sz_flag_exact (buf : List Int) (pos endp mt ai lo : Int)
    (hp : 0 ≤ pos) (hrem : pos + 3 ≤ endp) (he : endp ≤ aU8VecLenTyped buf) :
    (cbor_checked_cbor_head_sz_flag_typed mt ai lo =
      if mt = 7 ∧ ai = 25 ∧ lo = 0 then 1
      else if mt = 7 ∧ ai = 25 ∧ lo = 32768 then 2
      else 0) ∧
    (aU8VecRefTyped buf pos = 249 ∧ aU8VecRefTyped buf (pos + 1) = 0 ∧ aU8VecRefTyped buf (pos + 2) = 0 →
      match cbor_checked_cbor_decode_head_typed buf pos endp true with
      | CborCheckedCborheadres.cbor_checked_cborheadres dmt dai _ dlo dnext =>
        dmt = 7 ∧ dai = 25 ∧ dlo = 0 ∧ dnext = pos + 3 ∧
        cbor_checked_cbor_head_sz_flag_typed dmt dai dlo = 1) ∧
    (aU8VecRefTyped buf pos = 249 ∧ aU8VecRefTyped buf (pos + 1) = 128 ∧ aU8VecRefTyped buf (pos + 2) = 0 →
      match cbor_checked_cbor_decode_head_typed buf pos endp true with
      | CborCheckedCborheadres.cbor_checked_cborheadres dmt dai _ dlo dnext =>
        dmt = 7 ∧ dai = 25 ∧ dlo = 32768 ∧ dnext = pos + 3 ∧
        cbor_checked_cbor_head_sz_flag_typed dmt dai dlo = 2) ∧
    (aU8VecRefTyped buf pos = 249 ∧
      ¬ (aU8VecRefTyped buf (pos + 1) = 0 ∧ aU8VecRefTyped buf (pos + 2) = 0) ∧
      ¬ (aU8VecRefTyped buf (pos + 1) = 128 ∧ aU8VecRefTyped buf (pos + 2) = 0) →
      cbor_checked_cbor_head_sz_flag_typed 7 25 (cbor_checked_read_be16_typed buf (pos + 1)) = 0) := by
  have hoob : (((((decide (pos < 0)) || (decide (endp < 0))) || (decide (endp > aU8VecLenTyped buf))) ||
                (decide (pos ≥ endp))) || (decide (pos ≥ aU8VecLenTyped buf))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  refine ⟨?_, ?_, ?_, ?_⟩
  · unfold cbor_checked_cbor_head_sz_flag_typed
    by_cases h7 : mt = 7 ∧ ai = 25
    · rcases h7 with ⟨rfl, rfl⟩
      simp only [decide_true, Bool.and_self, ↓reduceDIte, true_and]
      by_cases h0 : lo = 0
      · subst h0; simp
      · by_cases h8 : lo = 32768
        · subst h8; simp
        · simp [h0, h8]
    · have hf : (decide (mt = 7) && decide (ai = 25)) = false := by
        simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]
        by_cases hm : mt = 7
        · exact Or.inr (fun ha => h7 ⟨hm, ha⟩)
        · exact Or.inl hm
      rw [dite_eq_right_of_eq_false (eq_false (by rw [hf]; exact Bool.false_ne_true))]
      have h1 : ¬ (mt = 7 ∧ ai = 25 ∧ lo = 0) := fun h => h7 ⟨h.1, h.2.1⟩
      have h2 : ¬ (mt = 7 ∧ ai = 25 ∧ lo = 32768) := fun h => h7 ⟨h.1, h.2.1⟩
      simp [h1, h2]
  · intro ⟨hb0, hb1, hb2⟩
    have hbe : cbor_checked_read_be16_typed buf (pos + 1) = 0 := by
      unfold cbor_checked_read_be16_typed
      rw [cbor_get_u8_eq buf (pos + 1) (by omega) (by omega),
          show pos + 1 + 1 = pos + 2 by omega,
          cbor_get_u8_eq buf (pos + 2) (by omega) (by omega), hb1, hb2]; omega
    unfold cbor_checked_cbor_decode_head_typed
    simp only [hoob, Bool.false_eq_true, ↓reduceDIte, hb0, show (249 : Int).fdiv 32 = 7 by decide,
               show (249 : Int).fmod 32 = 25 by decide, show ¬ ((25 : Int) ≤ 23) by omega,
               show ¬ ((25 : Int) = 24) by omega, show ¬ (endp - pos < 3) by omega, hbe]
    have hfc : cbor_checked_cbor_float_canon_p_typed 25 0 0 = true := by decide
    simp only [hfc, decide_true, Bool.not_true, Bool.false_eq_true, Bool.and_false, Bool.false_and, ↓reduceDIte]
    exact ⟨trivial, trivial, trivial, trivial, by decide⟩
  · intro ⟨hb0, hb1, hb2⟩
    have hbe : cbor_checked_read_be16_typed buf (pos + 1) = 32768 := by
      unfold cbor_checked_read_be16_typed
      rw [cbor_get_u8_eq buf (pos + 1) (by omega) (by omega),
          show pos + 1 + 1 = pos + 2 by omega,
          cbor_get_u8_eq buf (pos + 2) (by omega) (by omega), hb1, hb2]; omega
    unfold cbor_checked_cbor_decode_head_typed
    simp only [hoob, Bool.false_eq_true, ↓reduceDIte, hb0, show (249 : Int).fdiv 32 = 7 by decide,
               show (249 : Int).fmod 32 = 25 by decide, show ¬ ((25 : Int) ≤ 23) by omega,
               show ¬ ((25 : Int) = 24) by omega, show ¬ (endp - pos < 3) by omega, hbe]
    have hfc : cbor_checked_cbor_float_canon_p_typed 25 0 32768 = true := by decide
    simp only [hfc, decide_true, Bool.not_true, Bool.false_eq_true, Bool.and_false, Bool.false_and, ↓reduceDIte]
    exact ⟨trivial, trivial, trivial, trivial, by decide⟩
  · intro ⟨_, hne0, hne8⟩
    have hb1 := u8Ref_bounds buf (pos + 1)
    have hb2 := u8Ref_bounds buf (pos + 2)
    have hbe : cbor_checked_read_be16_typed buf (pos + 1) =
        aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2) := by
      unfold cbor_checked_read_be16_typed
      rw [cbor_get_u8_eq buf (pos + 1) (by omega) (by omega),
          show pos + 1 + 1 = pos + 2 by omega,
          cbor_get_u8_eq buf (pos + 2) (by omega) (by omega)]
    rw [hbe]
    unfold cbor_checked_cbor_head_sz_flag_typed
    simp only [decide_true, Bool.and_self, ↓reduceDIte,
               show ¬ (aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2) = 0) by omega,
               show ¬ (aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2) = 32768) by omega]

private theorem bytes_eq_loop_zero {buf : List Int} {s1 s2 : Int} :
    cbor_checked_bytes_eq_loop_typed buf s1 s2 0 (by omega) = true := by
  rw [cbor_checked_bytes_eq_loop_typed]; simp

private theorem bytes_eq_loop_eq {buf : List Int} {s1 s2 rem : Int} (hrem : 1 ≤ rem)
    (heq : cbor_checked_get_u8_typed buf s1 = cbor_checked_get_u8_typed buf s2) :
    cbor_checked_bytes_eq_loop_typed buf s1 s2 rem (by omega) =
      cbor_checked_bytes_eq_loop_typed buf (s1 + 1) (s2 + 1) (rem - 1) (by omega) := by
  rw [cbor_checked_bytes_eq_loop_typed]
  simp only [show ¬ (rem ≤ 0) by omega, heq, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]

private theorem bytes_eq_loop_ne {buf : List Int} {s1 s2 rem : Int} (hrem : 1 ≤ rem)
    (hne : cbor_checked_get_u8_typed buf s1 ≠ cbor_checked_get_u8_typed buf s2) :
    cbor_checked_bytes_eq_loop_typed buf s1 s2 rem (by omega) = false := by
  rw [cbor_checked_bytes_eq_loop_typed]
  simp only [show ¬ (rem ≤ 0) by omega,
             show (!decide (cbor_checked_get_u8_typed buf s1 = cbor_checked_get_u8_typed buf s2)) = true by
               simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hne,
             ↓reduceDIte]

private theorem skip_canon_bud_done {buf out : List Int} {pos endp bud rem : Int} (hrem : 0 ≤ rem) :
    cbor_checked_cbor_skip_canon_bud_loop_typed buf pos endp 0 bud rem out hrem =
      cbor_checked_put_i64_typed (cbor_checked_put_i64_typed out 0 pos) 1 bud := by
  rw [cbor_checked_cbor_skip_canon_bud_loop_typed]; simp

private theorem skip_canon_bud_one {buf out : List Int} {pos endp bud npos : Int}
    (hbud : 1 ≤ bud) (hp0 : 0 ≤ pos) (he0 : 0 ≤ endp) (hlt : pos < endp) (hle : endp ≤ aU8VecLenTyped buf)
    (hstep : cbor_checked_cbor_skip_step_pos_typed buf pos endp = npos) (hnp : 0 ≤ npos)
    (hneed : cbor_checked_cbor_skip_step_need_typed buf pos 1 = 0) :
    cbor_checked_cbor_skip_canon_bud_typed buf pos endp bud out =
      cbor_checked_put_i64_typed (cbor_checked_put_i64_typed out 0 npos) 1 (bud - 1) := by
  unfold cbor_checked_cbor_skip_canon_bud_typed
  have hoob : ((((decide (pos < 0)) || (decide (endp < 0))) || (decide (pos ≥ endp))) ||
               (decide (endp > aU8VecLenTyped buf))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [show ¬ (bud ≤ 0) by omega, hoob, Bool.false_eq_true, ↓reduceDIte]
  rw [cbor_checked_cbor_skip_canon_bud_loop_typed]
  simp only [show ¬ ((1 : Int) ≤ 0) by omega, show ¬ (bud ≤ 0) by omega, show ¬ (endp - pos ≤ 0) by omega,
             hstep, show ¬ (npos < 0) by omega, hneed, ↓reduceDIte]
  exact skip_canon_bud_done (by omega)

private theorem sz_hash_f16_loop {buf hstk : List Int} {pos endp maxd bud h1 h2 : Int}
    (hp : 0 ≤ pos) (hrem : pos + 3 ≤ endp) (he : endp ≤ aU8VecLenTyped buf) (hmd : 0 ≤ maxd)
    (hbud : 1 ≤ bud) (hlen : 6 + (maxd + 1) * 6 ≤ aI64VecLenTyped hstk)
    (hstep : cbor_checked_sz_hash_step_typed buf pos endp 0 (maxd + 1) (bud - 1) (cbor_checked_put_i64_typed hstk 5 bud) =
      cbor_checked_put_i64_typed
        (cbor_checked_put_i64_typed
          (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed hstk 5 bud) 0 (pos + 3)) 1 h1) 2 h2) 3 0) :
    let res := cbor_checked_cbor_sz_hash_item_typed buf pos endp maxd bud hstk
    aI64VecLenTyped res = aI64VecLenTyped hstk ∧
    aI64VecRefTyped res 0 = pos + 3 ∧
    aI64VecRefTyped res 1 = h1 ∧
    aI64VecRefTyped res 2 = h2 ∧
    aI64VecRefTyped res 4 = 1 ∧
    aI64VecRefTyped res 5 = bud - 1 := by
  have hoob : (((((decide (pos < 0)) || (decide (endp < 0))) || (decide (pos ≥ endp))) ||
                (decide (endp > aU8VecLenTyped buf))) || (decide (maxd < 0)) ||
               (decide (aI64VecLenTyped hstk < 6 + (maxd + 1) * 6))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hput_eq : ∀ (v : List Int) (i x : Int), 0 ≤ i → i < aI64VecLenTyped v →
      cbor_checked_put_i64_typed v i x = aI64VecSetTyped v i x := by
    intro v i x h0 h1; unfold cbor_checked_put_i64_typed
    simp only [h0, h1, decide_true, Bool.and_self, ↓reduceDIte]
  let h0 := cbor_checked_put_i64_typed hstk 5 bud
  have hlen0 : aI64VecLenTyped h0 = aI64VecLenTyped hstk := cbor_put_i64_len _ _ _
  have hlen1 : aI64VecLenTyped (cbor_checked_put_i64_typed h0 0 (pos + 3)) = aI64VecLenTyped hstk := by rw [cbor_put_i64_len, hlen0]
  have hlen2 : aI64VecLenTyped (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed h0 0 (pos + 3)) 1 h1) =
      aI64VecLenTyped hstk := by rw [cbor_put_i64_len, hlen1]
  have hlen3 : aI64VecLenTyped (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed h0 0 (pos + 3)) 1 h1) 2 h2) =
      aI64VecLenTyped hstk := by rw [cbor_put_i64_len, hlen2]
  let hs1 := cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed h0 0 (pos + 3)) 1 h1) 2 h2) 3 0
  have hlen4 : aI64VecLenTyped hs1 = aI64VecLenTyped hstk := by rw [cbor_put_i64_len, hlen3]
  have hs1_r0 : aI64VecRefTyped hs1 0 = pos + 3 := by
    dsimp only [hs1]
    rw [hput_eq _ 3 0 (by omega) (by rw [hlen3]; omega), i64Ref_set_ne _ 3 0 _ (by omega) (by omega) (by omega),
        hput_eq _ 2 _ (by omega) (by rw [hlen2]; omega), i64Ref_set_ne _ 2 0 _ (by omega) (by omega) (by omega),
        hput_eq _ 1 _ (by omega) (by rw [hlen1]; omega), i64Ref_set_ne _ 1 0 _ (by omega) (by omega) (by omega),
        hput_eq _ 0 _ (by omega) (by rw [hlen0]; omega), i64Ref_set_same _ 0 _ (by omega) (by rw [hlen0]; omega)]
  have hs1_r1 : aI64VecRefTyped hs1 1 = h1 := by
    dsimp only [hs1]
    rw [hput_eq _ 3 0 (by omega) (by rw [hlen3]; omega), i64Ref_set_ne _ 3 1 _ (by omega) (by omega) (by omega),
        hput_eq _ 2 _ (by omega) (by rw [hlen2]; omega), i64Ref_set_ne _ 2 1 _ (by omega) (by omega) (by omega),
        hput_eq _ 1 _ (by omega) (by rw [hlen1]; omega), i64Ref_set_same _ 1 _ (by omega) (by rw [hlen1]; omega)]
  have hs1_r2 : aI64VecRefTyped hs1 2 = h2 := by
    dsimp only [hs1]
    rw [hput_eq _ 3 0 (by omega) (by rw [hlen3]; omega), i64Ref_set_ne _ 3 2 _ (by omega) (by omega) (by omega),
        hput_eq _ 2 _ (by omega) (by rw [hlen2]; omega), i64Ref_set_same _ 2 _ (by omega) (by rw [hlen2]; omega)]
  have hs1_r3 : aI64VecRefTyped hs1 3 = 0 := by
    dsimp only [hs1]
    rw [hput_eq _ 3 0 (by omega) (by rw [hlen3]; omega), i64Ref_set_same _ 3 0 (by omega) (by rw [hlen3]; omega)]
  have hs1_r5 : aI64VecRefTyped hs1 5 = bud := by
    dsimp only [hs1]
    rw [hput_eq _ 3 0 (by omega) (by rw [hlen3]; omega), i64Ref_set_ne _ 3 5 _ (by omega) (by omega) (by omega),
        hput_eq _ 2 _ (by omega) (by rw [hlen2]; omega), i64Ref_set_ne _ 2 5 _ (by omega) (by omega) (by omega),
        hput_eq _ 1 _ (by omega) (by rw [hlen1]; omega), i64Ref_set_ne _ 1 5 _ (by omega) (by omega) (by omega),
        hput_eq _ 0 _ (by omega) (by rw [hlen0]; omega), i64Ref_set_ne _ 0 5 _ (by omega) (by omega) (by omega)]
    dsimp only [h0]
    rw [hput_eq hstk 5 bud (by omega) (by omega), i64Ref_set_same hstk 5 bud (by omega) (by omega)]
  have hres : cbor_checked_cbor_sz_hash_item_typed buf pos endp maxd bud hstk =
      cbor_checked_put_i64_typed (cbor_checked_put_i64_typed hs1 4 1) 5 (bud - 1) := by
    unfold cbor_checked_cbor_sz_hash_item_typed
    simp only [show ¬ (bud ≤ 0) by omega, hoob, Bool.false_eq_true, ↓reduceDIte]
    rw [cbor_checked_sz_hash_loop_typed]
    simp only [show ¬ (bud ≤ 0) by omega, show ¬ (endp - pos ≤ 0) by omega,
               show ¬ ((0 : Int) > 0) by omega, Bool.false_eq_true,
               ↓reduceDIte, hstep]
    rw [get_i64_ib hs1 0 (by omega) (by rw [hlen4]; omega),
        get_i64_ib hs1 3 (by omega) (by rw [hlen4]; omega),
        get_i64_ib hs1 5 (by omega) (by rw [hlen4]; omega),
        hs1_r3, hs1_r5]
    simp only [show ¬ (bud < bud - 1) by omega, show (0 : Int) ≤ 0 by omega,
               show (0 + 1 : Int) = 1 by decide, decide_true, Bool.or_true, ↓reduceDIte]
    rfl
  rw [hres]
  have hlen5 : aI64VecLenTyped (cbor_checked_put_i64_typed hs1 4 1) = aI64VecLenTyped hstk := by rw [cbor_put_i64_len, hlen4]
  refine ⟨by rw [cbor_put_i64_len, hlen5], ?_, ?_, ?_, ?_, ?_⟩
  · rw [hput_eq _ 5 (bud - 1) (by omega) (by rw [hlen5]; omega), i64Ref_set_ne _ 5 0 _ (by omega) (by omega) (by omega),
        hput_eq hs1 4 1 (by omega) (by rw [hlen4]; omega), i64Ref_set_ne hs1 4 0 1 (by omega) (by omega) (by omega), hs1_r0]
  · rw [hput_eq _ 5 (bud - 1) (by omega) (by rw [hlen5]; omega), i64Ref_set_ne _ 5 1 _ (by omega) (by omega) (by omega),
        hput_eq hs1 4 1 (by omega) (by rw [hlen4]; omega), i64Ref_set_ne hs1 4 1 1 (by omega) (by omega) (by omega), hs1_r1]
  · rw [hput_eq _ 5 (bud - 1) (by omega) (by rw [hlen5]; omega), i64Ref_set_ne _ 5 2 _ (by omega) (by omega) (by omega),
        hput_eq hs1 4 1 (by omega) (by rw [hlen4]; omega), i64Ref_set_ne hs1 4 2 1 (by omega) (by omega) (by omega), hs1_r2]
  · rw [hput_eq _ 5 (bud - 1) (by omega) (by rw [hlen5]; omega), i64Ref_set_ne _ 5 4 _ (by omega) (by omega) (by omega),
        hput_eq hs1 4 1 (by omega) (by rw [hlen4]; omega), i64Ref_set_same hs1 4 1 (by omega) (by rw [hlen4]; omega)]
  · rw [hput_eq _ 5 (bud - 1) (by omega) (by rw [hlen5]; omega), i64Ref_set_same _ 5 (bud - 1) (by omega) (by rw [hlen5]; omega)]

private theorem sz_hash_f16_lo {buf : List Int} {pos b1 b2 : Int}
    (hp : 0 ≤ pos) (hrem : pos + 3 ≤ aU8VecLenTyped buf)
    (hb1 : aU8VecRefTyped buf (pos + 1) = b1) (hb2 : aU8VecRefTyped buf (pos + 2) = b2) :
    cbor_checked_cbor_canon_lo_typed buf pos 25 = b1 * 256 + b2 := by
  unfold cbor_checked_cbor_canon_lo_typed cbor_checked_read_be16_typed
  simp only [show ¬ ((25 : Int) ≤ 23) by omega, show ¬ ((25 : Int) = 24) by omega, ↓reduceDIte]
  rw [cbor_get_u8_eq buf (pos + 1) (by omega) (by omega),
      show pos + 1 + 1 = pos + 2 by omega,
      cbor_get_u8_eq buf (pos + 2) (by omega) (by omega), hb1, hb2]

private theorem fx_and_mask60_add_comm (a b c : Int) :
    aFxAndInt (aFxAddInt (aFxAndInt (aFxAddInt a b) 1152921504606846975) c) 1152921504606846975 =
    aFxAndInt (aFxAddInt (aFxAndInt (aFxAddInt a c) 1152921504606846975) b) 1152921504606846975 := by
  have heq_mod : ∀ x m : Int, Int.emod x m = x % m := fun _ _ => rfl
  have hmod_and : ∀ x : Int, aFxAndInt x 1152921504606846975 = x % 1152921504606846976 := by
    intro x
    unfold aFxAndInt aFxWrap aFxModVal aFxHalf; dsimp only
    simp only [heq_mod]
    have hnn : 0 ≤ x % 2305843009213693952 := Int.emod_nonneg x (by omega)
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
      have hdvd : (1152921504606846976 : Int) ∣ 2305843009213693952 := ⟨2, by omega⟩
      exact Int.emod_emod_of_dvd x hdvd
    rw [hmod2]
    have h0 : 0 ≤ x % 1152921504606846976 := Int.emod_nonneg x (by omega)
    have h1 : x % 1152921504606846976 < 1152921504606846976 := Int.emod_lt_of_pos x (by omega)
    have hem : (x % 1152921504606846976) % 2305843009213693952 = x % 1152921504606846976 :=
      Int.emod_eq_of_lt h0 (by omega)
    rw [hem]; simp only [show ¬ (x % 1152921504606846976 ≥ 1152921504606846976) by omega, ↓reduceIte]
  have hwrap_mod : ∀ x : Int, aFxWrap x % 1152921504606846976 = x % 1152921504606846976 := by
    intro x
    unfold aFxWrap aFxModVal aFxHalf; dsimp only; simp only [heq_mod]
    have hdvd : (1152921504606846976 : Int) ∣ 2305843009213693952 := ⟨2, by omega⟩
    by_cases hge : x % 2305843009213693952 ≥ 1152921504606846976
    · simp only [hge, ↓reduceIte]
      rw [Int.sub_emod, Int.emod_emod_of_dvd x hdvd,
          show (2305843009213693952 : Int) % 1152921504606846976 = 0 by decide, Int.sub_zero,
          Int.emod_emod]
    · simp only [hge, ↓reduceIte]; exact Int.emod_emod_of_dvd x hdvd
  have hadd_mod : ∀ x y : Int, aFxAddInt x y % 1152921504606846976 = (x + y) % 1152921504606846976 := by
    intro x y; unfold aFxAddInt
    rw [hwrap_mod, Int.add_emod, hwrap_mod, hwrap_mod, ← Int.add_emod]
  rw [hmod_and, hadd_mod, hmod_and, hadd_mod, hmod_and, hadd_mod, hmod_and, hadd_mod]
  have hred : ∀ x y : Int, (x % 1152921504606846976 + y) % 1152921504606846976 =
                           (x + y) % 1152921504606846976 := by
    intro x y; rw [Int.add_emod, Int.emod_emod, ← Int.add_emod]
  rw [hred, hred, show a + b + c = a + c + b by omega]

private theorem fx_xor_comm_step (a b c : Int) :
    aFxXorInt (aFxXorInt a b) c = aFxXorInt (aFxXorInt a c) b := by
  have heq_mod : ∀ x m : Int, Int.emod x m = x % m := fun _ _ => rfl
  have hmod_wrap : ∀ x : Int, aFxWrap x % aFxModVal = x % aFxModVal := by
    intro x; unfold aFxWrap aFxModVal aFxHalf; dsimp only; simp only [heq_mod]
    by_cases hge : x % 2305843009213693952 ≥ 1152921504606846976
    · simp only [hge, ↓reduceIte]; rw [Int.sub_emod, Int.emod_self, Int.sub_zero, Int.emod_emod, Int.emod_emod]
    · simp only [hge, ↓reduceIte]; exact Int.emod_emod _ _
  unfold aFxXorInt
  simp only [heq_mod]
  rw [hmod_wrap, hmod_wrap]
  have hlt_xor : ∀ u v : Nat, u < 2305843009213693952 → v < 2305843009213693952 →
      (u ^^^ v) < 2305843009213693952 := by
    intro u v hu hv
    have hm : (2305843009213693952 : Nat) = 2 ^ 61 := by decide
    rw [hm] at hu hv ⊢
    exact Nat.xor_lt_two_pow hu hv
  have hu_lt : ∀ x : Int, (x % aFxModVal).toNat < 2305843009213693952 := by
    intro x; unfold aFxModVal; omega
  have hx_id : ∀ u : Nat, u < 2305843009213693952 → (Int.ofNat u % aFxModVal).toNat = u := by
    intro u hu
    have hem : Int.ofNat u % aFxModVal = Int.ofNat u := by
      change (u : Int) % 2305843009213693952 = (u : Int); omega
    rw [hem]; rfl
  rw [hx_id _ (hlt_xor _ _ (hu_lt a) (hu_lt b)),
      hx_id _ (hlt_xor _ _ (hu_lt a) (hu_lt c)),
      Nat.xor_assoc, Nat.xor_comm (b % aFxModVal).toNat (c % aFxModVal).toNat, ← Nat.xor_assoc]

/-- Signed-zero hash normalization, universal nested-map commutativity, and global work-budget fail-closed guard:
    1. For any buffer and offsets with positive budget, `f9 00 00` (`+0.0`) and `f9 80 00` (`-0.0`)
       produce the exact same 120-bit canonical fingerprint `(h1, h2)` and item count `1` under `cbor-sz-hash-item`.
    2. For ANY accumulator and ANY two map entries `(k1, v1)` and `(k2, v2)`, `sz-map-acc1` and
       `sz-map-acc2` are universally entry-order commutative (guaranteeing reordered nested maps
       yield identical 120-bit hashes).
    3. `cbor-sz-hash-item`, `cbor-items-sz-eq-iter?`, and `cbor-map-check-sz-dups` all fail closed with `-2`
       whenever global work budget `budget ≤ 0`. -/
theorem cbor_sz_hash_signed_zero_invariant (buf hstk : List Int)
    (p1 p2 end1 end2 maxd budget acc1 acc2 k1a k1b v1a v1b k2a k2b v2a v2b : Int) :
    (0 ≤ p1 ∧ p1 + 3 ≤ end1 ∧ end1 ≤ aU8VecLenTyped buf ∧
     0 ≤ p2 ∧ p2 + 3 ≤ end2 ∧ end2 ≤ aU8VecLenTyped buf ∧
     0 ≤ maxd ∧ 1 ≤ budget ∧ 6 + (maxd + 1) * 6 ≤ aI64VecLenTyped hstk ∧
     aU8VecRefTyped buf p1 = 249 ∧ aU8VecRefTyped buf (p1 + 1) = 0 ∧ aU8VecRefTyped buf (p1 + 2) = 0 ∧
     aU8VecRefTyped buf p2 = 249 ∧ aU8VecRefTyped buf (p2 + 1) = 128 ∧ aU8VecRefTyped buf (p2 + 2) = 0 →
      let r1 := cbor_checked_cbor_sz_hash_item_typed buf p1 end1 maxd budget hstk
      let r2 := cbor_checked_cbor_sz_hash_item_typed buf p2 end2 maxd budget hstk
      aI64VecRefTyped r1 0 = p1 + 3 ∧ aI64VecRefTyped r2 0 = p2 + 3 ∧
      aI64VecRefTyped r1 1 = aI64VecRefTyped r2 1 ∧
      aI64VecRefTyped r1 2 = aI64VecRefTyped r2 2 ∧
      aI64VecRefTyped r1 4 = 1 ∧ aI64VecRefTyped r2 4 = 1) ∧
    (cbor_checked_sz_map_acc1_typed (cbor_checked_sz_map_acc1_typed acc1 k1a k1b v1a v1b) k2a k2b v2a v2b =
     cbor_checked_sz_map_acc1_typed (cbor_checked_sz_map_acc1_typed acc1 k2a k2b v2a v2b) k1a k1b v1a v1b ∧
     cbor_checked_sz_map_acc2_typed (cbor_checked_sz_map_acc2_typed acc2 k1a k1b v1a v1b) k2a k2b v2a v2b =
     cbor_checked_sz_map_acc2_typed (cbor_checked_sz_map_acc2_typed acc2 k2a k2b v2a v2b) k1a k1b v1a v1b) ∧
    (budget ≤ 0 →
      cbor_checked_cbor_items_sz_eq_iter_p_typed buf p1 end1 p2 end2 1 maxd budget = -2 ∧
      cbor_checked_cbor_map_check_sz_dups_typed buf p1 end1 2 maxd budget = -2 ∧
      (6 ≤ aI64VecLenTyped hstk →
        aI64VecRefTyped (cbor_checked_cbor_sz_hash_item_typed buf p1 end1 maxd budget hstk) 0 = -2)) := by
  refine ⟨?_, ⟨?_, ?_⟩, ?_⟩
  · intro ⟨hp1, hr1, he1, hp2, hr2, he2, hmd, hbud, hlen, ha0, ha1, ha2, hb0, hb1, hb2⟩
    have hstep_pos : cbor_checked_sz_hash_step_typed buf p1 end1 0 (maxd + 1) (budget - 1) (cbor_checked_put_i64_typed hstk 5 budget) =
        cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed hstk 5 budget) 0 (p1 + 3)) 1 (cbor_checked_sz_head_h1_typed 7 25 0 0)) 2 (cbor_checked_sz_head_h2_typed 7 25 0 0)) 3 0 := by
      unfold cbor_checked_sz_hash_step_typed
      have hok : (((decide (p1 < 0)) || (decide (p1 ≥ end1))) || (decide (p1 ≥ aU8VecLenTyped buf))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [show ¬ ((0 : Int) < 0) by omega, hok, Bool.false_eq_true, ha0,
                 show (249 : Int).fdiv 32 = 7 by decide, show (249 : Int).fmod 32 = 25 by decide,
                 show ¬ ((25 : Int) ≤ 23) by omega,
                 show cbor_checked_cbor_canon_head_width_typed 25 = 3 by decide,
                 show ¬ ((3 : Int) ≤ 0) by omega, show ¬ (end1 - p1 < 3) by omega,
                 show ¬ ((25 : Int) = 27) by omega, sz_hash_f16_lo hp1 (by omega) ha1 ha2,
                 show (0 : Int) * 256 + 0 = 0 by decide, show ¬ ((0 : Int) = 32768) by omega,
                 decide_true, decide_false, Bool.or_false, Bool.false_or, Bool.or_true,
                 Bool.true_and, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]
      rw [cbor_checked_sz_hash_complete_typed]; simp
    have hstep_neg : cbor_checked_sz_hash_step_typed buf p2 end2 0 (maxd + 1) (budget - 1) (cbor_checked_put_i64_typed hstk 5 budget) =
        cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed hstk 5 budget) 0 (p2 + 3)) 1 (cbor_checked_sz_head_h1_typed 7 25 0 0)) 2 (cbor_checked_sz_head_h2_typed 7 25 0 0)) 3 0 := by
      unfold cbor_checked_sz_hash_step_typed
      have hok : (((decide (p2 < 0)) || (decide (p2 ≥ end2))) || (decide (p2 ≥ aU8VecLenTyped buf))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [show ¬ ((0 : Int) < 0) by omega, hok, Bool.false_eq_true, hb0,
                 show (249 : Int).fdiv 32 = 7 by decide, show (249 : Int).fmod 32 = 25 by decide,
                 show ¬ ((25 : Int) ≤ 23) by omega,
                 show cbor_checked_cbor_canon_head_width_typed 25 = 3 by decide,
                 show ¬ ((3 : Int) ≤ 0) by omega, show ¬ (end2 - p2 < 3) by omega,
                 show ¬ ((25 : Int) = 27) by omega, sz_hash_f16_lo hp2 (by omega) hb1 hb2,
                 show (128 : Int) * 256 + 0 = 32768 by decide,
                 decide_true, decide_false, Bool.or_false, Bool.false_or, Bool.or_true,
                 Bool.true_and, Bool.and_self, ↓reduceDIte]
      rw [cbor_checked_sz_hash_complete_typed]; simp
    have h1 := @sz_hash_f16_loop buf hstk p1 end1 maxd budget (cbor_checked_sz_head_h1_typed 7 25 0 0) (cbor_checked_sz_head_h2_typed 7 25 0 0) hp1 hr1 he1 hmd hbud hlen hstep_pos
    have h2 := @sz_hash_f16_loop buf hstk p2 end2 maxd budget (cbor_checked_sz_head_h1_typed 7 25 0 0) (cbor_checked_sz_head_h2_typed 7 25 0 0) hp2 hr2 he2 hmd hbud hlen hstep_neg
    dsimp only at h1 h2 ⊢
    rw [h1.2.1, h2.2.1, h1.2.2.1, h2.2.2.1, h1.2.2.2.1, h2.2.2.2.1, h1.2.2.2.2.1, h2.2.2.2.2.1]
    exact ⟨rfl, rfl, rfl, rfl, rfl, rfl⟩
  · unfold cbor_checked_sz_map_acc1_typed; exact fx_and_mask60_add_comm _ _ _
  · unfold cbor_checked_sz_map_acc2_typed; exact fx_xor_comm_step _ _ _
  · intro hb
    refine ⟨?_, ?_, ?_⟩
    · unfold cbor_checked_cbor_items_sz_eq_iter_p_typed; simp only [hb, ↓reduceDIte]
    · unfold cbor_checked_cbor_map_check_sz_dups_typed; simp only [hb, ↓reduceDIte]
    · intro hlen
      unfold cbor_checked_cbor_sz_hash_item_typed; simp only [hb, ↓reduceDIte]
      have hl1 : aI64VecLenTyped (cbor_checked_put_i64_typed hstk 0 (-2)) = aI64VecLenTyped hstk := cbor_put_i64_len _ _ _
      rw [cbor_put_i64_eq _ 5 0 (by omega) (by rw [hl1]; omega),
          i64Ref_set_ne _ 5 0 0 (by omega) (by omega) (by omega),
          cbor_put_i64_eq hstk 0 (-2) (by omega) (by omega),
          i64Ref_set_same hstk 0 (-2) (by omega) (by omega)]

private theorem items_sz_eq_pos_neg_zero (buf : List Int) (p1 p2 maxd : Int)
    (hmd : 0 ≤ maxd) (hp1 : 0 ≤ p1) (he1 : p1 + 3 ≤ aU8VecLenTyped buf)
    (hp2 : 0 ≤ p2) (he2 : p2 + 3 ≤ aU8VecLenTyped buf)
    (ha0 : aU8VecRefTyped buf p1 = 249) (ha1 : aU8VecRefTyped buf (p1 + 1) = 0) (ha2 : aU8VecRefTyped buf (p1 + 2) = 0)
    (hb0 : aU8VecRefTyped buf p2 = 249) (hb1 : aU8VecRefTyped buf (p2 + 1) = 128) (hb2 : aU8VecRefTyped buf (p2 + 2) = 0) :
    cbor_checked_cbor_items_sz_eq_p_typed buf p1 (p1 + 3) p2 (p2 + 3) maxd = true := by
  have hcnt : cbor_checked_cbor_count_items_typed buf p1 (p1 + 3) = 1 := by
    unfold cbor_checked_cbor_count_items_typed
    have hok : (((decide (p1 < 0)) || (decide (p1 + 3 < 0))) || (decide (p1 ≥ p1 + 3)) ||
                (decide (p1 + 3 > aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hok, Bool.false_eq_true, ↓reduceDIte]
    rw [cbor_checked_cbor_count_items_loop_typed]
    have hsp : cbor_checked_cbor_skip_step_pos_typed buf p1 (p1 + 3) = p1 + 3 := by
      unfold cbor_checked_cbor_skip_step_pos_typed
      have hok2 : (((decide (p1 < 0)) || (decide (p1 ≥ p1 + 3))) || (decide (p1 ≥ aU8VecLenTyped buf))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hok2, Bool.false_eq_true, ha0, show (249 : Int).fdiv 32 = 7 by decide,
                 show (249 : Int).fmod 32 = 25 by decide,
                 show cbor_checked_cbor_canon_head_width_typed 25 = 3 by decide,
                 show ¬ ((3 : Int) ≤ 0) by omega, show ¬ (p1 + 3 - p1 < 3) by omega,
                 decide_true, decide_false, Bool.or_false, Bool.false_or, Bool.or_true, ↓reduceDIte]
    have hsn : cbor_checked_cbor_skip_step_need_typed buf p1 1 = 0 := by
      unfold cbor_checked_cbor_skip_step_need_typed
      rw [cbor_get_u8_eq buf p1 hp1 (by omega), ha0]
      simp only [show (249 : Int).fdiv 32 = 7 by decide, show (249 : Int).fmod 32 = 25 by decide,
                 show ¬ ((7 : Int) = 4) by decide, show ¬ ((7 : Int) = 5) by decide,
                 show ¬ ((7 : Int) = 6) by decide, ↓reduceDIte]; omega
    simp only [show ¬ ((1 : Int) ≤ 0) by omega, show ¬ (p1 + 3 - p1 ≤ 0) by omega,
               hsp, show ¬ (p1 + 3 < 0) by omega, hsn, ↓reduceDIte]
    rw [cbor_checked_cbor_count_items_loop_typed]; simp
  have hcls : cbor_checked_cbor_sz_classify_typed buf p1 (p1 + 3) p2 (p2 + 3) = 1 := by
    unfold cbor_checked_cbor_sz_classify_typed
    have hok : (((((((decide (p1 < 0)) || (decide (p1 + 3 ≤ p1))) || (decide (p1 + 3 > aU8VecLenTyped buf))) ||
                    (decide (p2 < 0))) || (decide (p2 + 3 ≤ p2))) || (decide (p2 + 3 > aU8VecLenTyped buf))) ||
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
               decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    by_cases hbeq : cbor_checked_cbor_bytes_eq_p_typed buf p1 p2 3 = true
    · simp only [hbeq, ↓reduceDIte]
    · simp only [hbeq, ↓reduceDIte]; decide
  have hcost : cbor_checked_sz_leaf_cost_typed buf p1 (p1 + 3) p2 (p2 + 3) = 1 := by
    unfold cbor_checked_sz_leaf_cost_typed; simp [show p1 + 3 - p1 ≤ 9 by omega]
  unfold cbor_checked_cbor_items_sz_eq_p_typed cbor_checked_cbor_items_sz_eq_iter_p_typed cbor_checked_cbor_items_sz_eq_bud_typed
  simp only [show ¬ (maxd < 0) by omega, show ¬ (p1 + 3 < p1) by omega, hcnt,
             show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((p1 + 3 - p1) * 16 + 128 ≤ 0) by omega,
             hcls, hcost, show ¬ ((1 : Int) = 0) by omega,
             show ¬ ((p1 + 3 - p1) * 16 + 128 < 1) by omega,
             decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte, decide_true]

/-- Soundness of exact iterative signed-zero structural equivalence `cbor-items-sz-eq?`:
    distinct byte lengths and distinct major types are always unequal, `f9 00 00` (`+0.0`) and
    `f9 80 00` (`-0.0`) are equivalent, `f9 00 00` and `f9 80 01` are unequal, and distinct
    structured keys (`[+0.0]` vs `-0.0`, `[+0.0]` vs `[-0.0]`) are classified accurately. -/
theorem cbor_items_sz_eq_sound (buf : List Int) (p1 e1 p2 e2 maxd : Int) :
    -- 1. Distinct byte lengths are never sz-equivalent
    (e1 - p1 ≠ e2 - p2 → cbor_checked_cbor_items_sz_eq_p_typed buf p1 e1 p2 e2 maxd = false) ∧
    -- 2. Distinct major types on equal-length valid spans are never sz-equivalent
    (0 ≤ p1 ∧ p1 < e1 ∧ e1 ≤ aU8VecLenTyped buf ∧ 0 ≤ p2 ∧ p2 < e2 ∧ e2 ≤ aU8VecLenTyped buf ∧
      e1 - p1 = e2 - p2 ∧ aU8VecRefTyped buf p1 / 32 ≠ aU8VecRefTyped buf p2 / 32 →
      cbor_checked_cbor_items_sz_eq_p_typed buf p1 e1 p2 e2 maxd = false) ∧
    -- 3. Any canonical +0.0 (`f9 00 00`) and -0.0 (`f9 80 00`) spans in any buffer are sz-equivalent
    (0 ≤ maxd ∧ 0 ≤ p1 ∧ p1 + 3 ≤ aU8VecLenTyped buf ∧ 0 ≤ p2 ∧ p2 + 3 ≤ aU8VecLenTyped buf ∧
      aU8VecRefTyped buf p1 = 249 ∧ aU8VecRefTyped buf (p1 + 1) = 0 ∧ aU8VecRefTyped buf (p1 + 2) = 0 ∧
      aU8VecRefTyped buf p2 = 249 ∧ aU8VecRefTyped buf (p2 + 1) = 128 ∧ aU8VecRefTyped buf (p2 + 2) = 0 →
      cbor_checked_cbor_items_sz_eq_p_typed buf p1 (p1 + 3) p2 (p2 + 3) maxd = true) ∧
    -- 4. Concrete wire pairs: +0.0 == -0.0, +0.0 != f98001, [+0.0] != -0.0, [+0.0] == [-0.0]
    (cbor_checked_cbor_items_sz_eq_p_typed [249, 0, 0, 249, 128, 0] 0 3 3 6 8 = true ∧
     cbor_checked_cbor_items_sz_eq_p_typed [249, 0, 0, 249, 128, 1] 0 3 3 6 8 = false ∧
     cbor_checked_cbor_items_sz_eq_p_typed [129, 249, 0, 0, 249, 128, 0] 0 4 4 7 8 = false ∧
     cbor_checked_cbor_items_sz_eq_p_typed [129, 249, 0, 0, 129, 249, 128, 0] 0 4 4 8 8 = true) := by
  have h1_all : ∀ (buf : List Int) (p1 e1 p2 e2 maxd : Int),
      e1 - p1 ≠ e2 - p2 → cbor_checked_cbor_items_sz_eq_p_typed buf p1 e1 p2 e2 maxd = false := by
    intro buf p1 e1 p2 e2 maxd hne
    unfold cbor_checked_cbor_items_sz_eq_p_typed
    by_cases hmd : maxd < 0
    · simp only [hmd, ↓reduceDIte]
    · by_cases hlt : e1 < p1
      · simp only [hmd, hlt, ↓reduceDIte]
      · simp only [hmd, hlt, ↓reduceDIte]
        by_cases hcnt : cbor_checked_cbor_count_items_typed buf p1 e1 ≤ 0
        · simp only [hcnt, ↓reduceDIte]
        · simp only [hcnt, ↓reduceDIte]
          have hcls : cbor_checked_cbor_sz_classify_typed buf p1 e1 p2 e2 = 0 := by
            unfold cbor_checked_cbor_sz_classify_typed
            have hbad : (((((((decide (p1 < 0)) || (decide (e1 ≤ p1))) || (decide (e1 > aU8VecLenTyped buf))) ||
                             (decide (p2 < 0))) || (decide (e2 ≤ p2))) || (decide (e2 > aU8VecLenTyped buf))) ||
                         (!(decide (e1 - p1 = e2 - p2)))) = true := by
              simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; exact Or.inr hne
            rw [dite_eq_left_of_eq_true (eq_true hbad)]
          have hcost : cbor_checked_sz_leaf_cost_typed buf p1 e1 p2 e2 = 1 := by
            unfold cbor_checked_sz_leaf_cost_typed
            by_cases h9 : e1 - p1 ≤ 9
            · simp only [h9, ↓reduceDIte]
            · simp only [h9, show (!decide (e1 - p1 = e2 - p2)) = true by
                simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hne, ↓reduceDIte]
          unfold cbor_checked_cbor_items_sz_eq_iter_p_typed cbor_checked_cbor_items_sz_eq_bud_typed
          simp only [show ¬ ((e1 - p1) * 16 + 128 ≤ 0) by omega, hmd, hlt, hcls, hcost,
                     show ¬ ((e1 - p1) * 16 + 128 < 1) by omega,
                     show ¬ ((e1 - p1) * 16 + 128 - 1 = -1) by omega,
                     show ¬ ((e1 - p1) * 16 + 128 - 1 < 0) by omega,
                     decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
          decide
  have h1 := h1_all buf p1 e1 p2 e2 maxd
  have h2 : 0 ≤ p1 ∧ p1 < e1 ∧ e1 ≤ aU8VecLenTyped buf ∧ 0 ≤ p2 ∧ p2 < e2 ∧ e2 ≤ aU8VecLenTyped buf ∧
      e1 - p1 = e2 - p2 ∧ aU8VecRefTyped buf p1 / 32 ≠ aU8VecRefTyped buf p2 / 32 →
      cbor_checked_cbor_items_sz_eq_p_typed buf p1 e1 p2 e2 maxd = false := by
    intro ⟨hp1, hpe1, he1, hp2, hpe2, he2, hlen, hmtne⟩
    unfold cbor_checked_cbor_items_sz_eq_p_typed
    by_cases hmd : maxd < 0
    · simp only [hmd, ↓reduceDIte]
    · simp only [hmd, show ¬ (e1 < p1) by omega, ↓reduceDIte]
      by_cases hcnt : cbor_checked_cbor_count_items_typed buf p1 e1 ≤ 0
      · simp only [hcnt, ↓reduceDIte]
      · simp only [hcnt, ↓reduceDIte]
        have hbne : aU8VecRefTyped buf p1 ≠ aU8VecRefTyped buf p2 := fun h => hmtne (by rw [h])
        have hcls : cbor_checked_cbor_sz_classify_typed buf p1 e1 p2 e2 = 0 := by
          unfold cbor_checked_cbor_sz_classify_typed
          have hok : (((((((decide (p1 < 0)) || (decide (e1 ≤ p1))) || (decide (e1 > aU8VecLenTyped buf))) ||
                          (decide (p2 < 0))) || (decide (e2 ≤ p2))) || (decide (e2 > aU8VecLenTyped buf))) ||
                      (!(decide (e1 - p1 = e2 - p2)))) = false := by
            simp only [Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not, decide_eq_true_eq]
            exact ⟨⟨⟨⟨⟨⟨by omega, by omega⟩, by omega⟩, by omega⟩, by omega⟩, by omega⟩, hlen⟩
          rw [dite_eq_right_of_eq_false (eq_false (by rw [hok]; exact Bool.false_ne_true))]
          simp only [cbor_get_u8_eq buf p1 hp1 (by omega), cbor_get_u8_eq buf p2 hp2 (by omega),
                     fdiv_pos_eq _ 32 (by omega),
                     show (!decide (aU8VecRefTyped buf p1 / 32 = aU8VecRefTyped buf p2 / 32)) = true by
                       simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hmtne,
                     ↓reduceDIte]
        have hcost : cbor_checked_sz_leaf_cost_typed buf p1 e1 p2 e2 = 1 := by
          unfold cbor_checked_sz_leaf_cost_typed
          by_cases h9 : e1 - p1 ≤ 9
          · simp only [h9, ↓reduceDIte]
          · simp only [h9, show decide (e1 - p1 = e2 - p2) = true from decide_eq_true hlen,
                       Bool.not_true, Bool.false_eq_true,
                       cbor_get_u8_eq buf p1 hp1 (by omega), cbor_get_u8_eq buf p2 hp2 (by omega),
                       show (!decide (aU8VecRefTyped buf p1 = aU8VecRefTyped buf p2)) = true by
                         simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hbne,
                       ↓reduceDIte]
        unfold cbor_checked_cbor_items_sz_eq_iter_p_typed cbor_checked_cbor_items_sz_eq_bud_typed
        simp only [show ¬ ((e1 - p1) * 16 + 128 ≤ 0) by omega, hmd, show ¬ (e1 < p1) by omega,
                   hcls, hcost, show ¬ ((e1 - p1) * 16 + 128 < 1) by omega,
                   show ¬ ((e1 - p1) * 16 + 128 - 1 = -1) by omega,
                   show ¬ ((e1 - p1) * 16 + 128 - 1 < 0) by omega,
                   decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
        decide
  have h3 : 0 ≤ maxd ∧ 0 ≤ p1 ∧ p1 + 3 ≤ aU8VecLenTyped buf ∧ 0 ≤ p2 ∧ p2 + 3 ≤ aU8VecLenTyped buf ∧
      aU8VecRefTyped buf p1 = 249 ∧ aU8VecRefTyped buf (p1 + 1) = 0 ∧ aU8VecRefTyped buf (p1 + 2) = 0 ∧
      aU8VecRefTyped buf p2 = 249 ∧ aU8VecRefTyped buf (p2 + 1) = 128 ∧ aU8VecRefTyped buf (p2 + 2) = 0 →
      cbor_checked_cbor_items_sz_eq_p_typed buf p1 (p1 + 3) p2 (p2 + 3) maxd = true :=
    fun ⟨a, b, c, d, e, f, g, h, i, j, k⟩ => items_sz_eq_pos_neg_zero buf p1 p2 maxd a b c d e f g h i j k
  refine ⟨h1, h2, h3, ?_, ?_, ?_, ?_⟩
  · -- Concrete +0.0 == -0.0
    exact items_sz_eq_pos_neg_zero [249, 0, 0, 249, 128, 0] 0 3 8 (by omega) (by omega) (by decide)
      (by omega) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
  · -- Concrete +0.0 != f9 80 01
    have hcnt : cbor_checked_cbor_count_items_typed [249, 0, 0, 249, 128, 1] 0 3 = 1 := by
      unfold cbor_checked_cbor_count_items_typed
      rw [dite_eq_right_of_eq_false (eq_false (by decide)), cbor_checked_cbor_count_items_loop_typed]
      simp only [show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((3 - 0 : Int) ≤ 0) by omega,
                 show cbor_checked_cbor_skip_step_pos_typed [249, 0, 0, 249, 128, 1] 0 3 = 3 by decide,
                 show ¬ ((3 : Int) < 0) by omega,
                 show cbor_checked_cbor_skip_step_need_typed [249, 0, 0, 249, 128, 1] 0 1 = 0 by decide, ↓reduceDIte]
      rw [cbor_checked_cbor_count_items_loop_typed]; simp
    have hbeq : cbor_checked_cbor_bytes_eq_p_typed [249, 0, 0, 249, 128, 1] 0 3 3 = false := by
      unfold cbor_checked_cbor_bytes_eq_p_typed
      rw [dite_eq_right_of_eq_false (eq_false (by decide)),
          bytes_eq_loop_eq (by omega) (by decide), bytes_eq_loop_ne (by omega) (by decide)]
    have hcls : cbor_checked_cbor_sz_classify_typed [249, 0, 0, 249, 128, 1] 0 3 3 6 = 0 := by
      unfold cbor_checked_cbor_sz_classify_typed
      rw [dite_eq_right_of_eq_false (eq_false (by decide)),
          dite_eq_right_of_eq_false (eq_false (by decide)),
          dite_eq_left_of_eq_true (eq_true (by decide)),
          dite_eq_right_of_eq_false (eq_false (by simp only [show (3 - 0 : Int) = 3 by rfl, hbeq]; decide))]
      decide
    unfold cbor_checked_cbor_items_sz_eq_p_typed cbor_checked_cbor_items_sz_eq_iter_p_typed cbor_checked_cbor_items_sz_eq_bud_typed
    simp only [show ¬ ((8 : Int) < 0) by omega, show ¬ ((3 : Int) < 0) by omega, hcnt,
               show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((3 - 0 : Int) * 8 + 64 ≤ 0) by omega, hcls,
               show cbor_checked_sz_leaf_cost_typed [249, 0, 0, 249, 128, 1] 0 3 3 6 = 1 by decide,
               decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
    decide
  · -- Concrete [+0.0] != -0.0 (different byte lengths 4 vs 3)
    exact h1_all [129, 249, 0, 0, 249, 128, 0] 0 4 4 7 8 (by omega)
  · -- Concrete [+0.0] == [-0.0] (lockstep STREAM: array(1) -> +/-0.0 -> done!)
    let b := ([129, 249, 0, 0, 129, 249, 128, 0] : List Int)
    have hput_eq : ∀ (v : List Int) (i x : Int), 0 ≤ i → i < aI64VecLenTyped v →
        cbor_checked_put_i64_typed v i x = aI64VecSetTyped v i x := by
      intro v i x h0 h1; unfold cbor_checked_put_i64_typed
      simp only [h0, h1, decide_true, Bool.and_self, ↓reduceDIte]
    have hfr_props : ∀ (v : List Int) (k x0 x1 x2 x3 : Int), 9 ≤ aI64VecLenTyped v →
        let v' := cbor_checked_eq_put_frame_typed v 0 k x0 x1 x2 x3
        aI64VecLenTyped v' = aI64VecLenTyped v ∧
        aI64VecRefTyped v' 4 = k ∧ aI64VecRefTyped v' 5 = x0 ∧
        aI64VecRefTyped v' 6 = x1 ∧ aI64VecRefTyped v' 7 = x2 ∧ aI64VecRefTyped v' 8 = x3 := by
      intro v k x0 x1 x2 x3 hv; unfold cbor_checked_eq_put_frame_typed
      simp only [show 4 + (0 : Int) * 5 = 4 by decide, show (4 + 1 : Int) = 5 by decide,
                 show (4 + 2 : Int) = 6 by decide, show (4 + 3 : Int) = 7 by decide,
                 show (4 + 4 : Int) = 8 by decide]
      have l1 : aI64VecLenTyped (cbor_checked_put_i64_typed v 4 k) = aI64VecLenTyped v := cbor_put_i64_len _ _ _
      have l2 : aI64VecLenTyped (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed v 4 k) 5 x0) = aI64VecLenTyped v := by rw [cbor_put_i64_len, l1]
      have l3 : aI64VecLenTyped (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed v 4 k) 5 x0) 6 x1) = aI64VecLenTyped v := by rw [cbor_put_i64_len, l2]
      have l4 : aI64VecLenTyped (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed v 4 k) 5 x0) 6 x1) 7 x2) = aI64VecLenTyped v := by rw [cbor_put_i64_len, l3]
      refine ⟨by rw [cbor_put_i64_len, l4], ?_, ?_, ?_, ?_, ?_⟩
      · rw [hput_eq _ 8 x3 (by omega) (by rw [l4]; omega), i64Ref_set_ne _ 8 4 _ (by omega) (by omega) (by omega),
            hput_eq _ 7 x2 (by omega) (by rw [l3]; omega), i64Ref_set_ne _ 7 4 _ (by omega) (by omega) (by omega),
            hput_eq _ 6 x1 (by omega) (by rw [l2]; omega), i64Ref_set_ne _ 6 4 _ (by omega) (by omega) (by omega),
            hput_eq _ 5 x0 (by omega) (by rw [l1]; omega), i64Ref_set_ne _ 5 4 _ (by omega) (by omega) (by omega),
            hput_eq _ 4 k (by omega) (by omega), i64Ref_set_same _ 4 _ (by omega) (by omega)]
      · rw [hput_eq _ 8 x3 (by omega) (by rw [l4]; omega), i64Ref_set_ne _ 8 5 _ (by omega) (by omega) (by omega),
            hput_eq _ 7 x2 (by omega) (by rw [l3]; omega), i64Ref_set_ne _ 7 5 _ (by omega) (by omega) (by omega),
            hput_eq _ 6 x1 (by omega) (by rw [l2]; omega), i64Ref_set_ne _ 6 5 _ (by omega) (by omega) (by omega),
            hput_eq _ 5 x0 (by omega) (by rw [l1]; omega), i64Ref_set_same _ 5 _ (by omega) (by rw [l1]; omega)]
      · rw [hput_eq _ 8 x3 (by omega) (by rw [l4]; omega), i64Ref_set_ne _ 8 6 _ (by omega) (by omega) (by omega),
            hput_eq _ 7 x2 (by omega) (by rw [l3]; omega), i64Ref_set_ne _ 7 6 _ (by omega) (by omega) (by omega),
            hput_eq _ 6 x1 (by omega) (by rw [l2]; omega), i64Ref_set_same _ 6 _ (by omega) (by rw [l2]; omega)]
      · rw [hput_eq _ 8 x3 (by omega) (by rw [l4]; omega), i64Ref_set_ne _ 8 7 _ (by omega) (by omega) (by omega),
            hput_eq _ 7 x2 (by omega) (by rw [l3]; omega), i64Ref_set_same _ 7 _ (by omega) (by rw [l3]; omega)]
      · rw [hput_eq _ 8 x3 (by omega) (by rw [l4]; omega), i64Ref_set_same _ 8 _ (by omega) (by rw [l4]; omega)]
    have hr3_props : ∀ (v : List Int) (r0 r1 r2 : Int), 9 ≤ aI64VecLenTyped v →
        let v' := cbor_checked_eq_put_res3_typed v r0 r1 r2
        aI64VecLenTyped v' = aI64VecLenTyped v ∧
        aI64VecRefTyped v' 0 = r0 ∧ aI64VecRefTyped v' 1 = r1 ∧ aI64VecRefTyped v' 2 = r2 ∧
        (∀ j : Int, 4 ≤ j → j ≤ 8 → aI64VecRefTyped v' j = aI64VecRefTyped v j) := by
      intro v r0 r1 r2 hv; unfold cbor_checked_eq_put_res3_typed
      have l1 : aI64VecLenTyped (cbor_checked_put_i64_typed v 0 r0) = aI64VecLenTyped v := cbor_put_i64_len _ _ _
      have l2 : aI64VecLenTyped (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed v 0 r0) 1 r1) = aI64VecLenTyped v := by rw [cbor_put_i64_len, l1]
      refine ⟨by rw [cbor_put_i64_len, l2], ?_, ?_, ?_, ?_⟩
      · rw [hput_eq _ 2 r2 (by omega) (by rw [l2]; omega), i64Ref_set_ne _ 2 0 _ (by omega) (by omega) (by omega),
            hput_eq _ 1 r1 (by omega) (by rw [l1]; omega), i64Ref_set_ne _ 1 0 _ (by omega) (by omega) (by omega),
            hput_eq _ 0 r0 (by omega) (by omega), i64Ref_set_same _ 0 _ (by omega) (by omega)]
      · rw [hput_eq _ 2 r2 (by omega) (by rw [l2]; omega), i64Ref_set_ne _ 2 1 _ (by omega) (by omega) (by omega),
            hput_eq _ 1 r1 (by omega) (by rw [l1]; omega), i64Ref_set_same _ 1 _ (by omega) (by rw [l1]; omega)]
      · rw [hput_eq _ 2 r2 (by omega) (by rw [l2]; omega), i64Ref_set_same _ 2 _ (by omega) (by rw [l2]; omega)]
      · intro j hj1 hj2
        rw [hput_eq _ 2 r2 (by omega) (by rw [l2]; omega), i64Ref_set_ne _ 2 j _ (by omega) (by omega) (by omega),
            hput_eq _ 1 r1 (by omega) (by rw [l1]; omega), i64Ref_set_ne _ 1 j _ (by omega) (by omega) (by omega),
            hput_eq _ 0 r0 (by omega) (by omega), i64Ref_set_ne _ 0 j _ (by omega) (by omega) (by omega)]
    have hcnt2 : cbor_checked_cbor_count_items_typed b 0 4 = 2 := by
      unfold cbor_checked_cbor_count_items_typed
      rw [dite_eq_right_of_eq_false (eq_false (by decide)), cbor_checked_cbor_count_items_loop_typed]
      simp only [show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((4 - 0 : Int) ≤ 0) by omega,
                 show cbor_checked_cbor_skip_step_pos_typed b 0 4 = 1 by decide,
                 show ¬ ((1 : Int) < 0) by omega,
                 show cbor_checked_cbor_skip_step_need_typed b 0 1 = 1 by decide, ↓reduceDIte]
      rw [cbor_checked_cbor_count_items_loop_typed]
      simp only [show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((4 - 0 - 1 : Int) ≤ 0) by omega,
                 show cbor_checked_cbor_skip_step_pos_typed b 1 4 = 4 by decide,
                 show ¬ ((4 : Int) < 0) by omega,
                 show cbor_checked_cbor_skip_step_need_typed b 1 1 = 0 by decide, ↓reduceDIte]
      rw [cbor_checked_cbor_count_items_loop_typed]; simp
    have hbeq1 : cbor_checked_cbor_bytes_eq_p_typed b 0 4 1 = true := by
      unfold cbor_checked_cbor_bytes_eq_p_typed
      rw [dite_eq_right_of_eq_false (eq_false (by decide)), bytes_eq_loop_eq (by omega) (by decide)]
      exact @bytes_eq_loop_zero b 1 5
    have hbeq3 : cbor_checked_cbor_bytes_eq_p_typed b 1 5 3 = false := by
      unfold cbor_checked_cbor_bytes_eq_p_typed
      rw [dite_eq_right_of_eq_false (eq_false (by decide)),
          bytes_eq_loop_eq (by omega) (by decide), bytes_eq_loop_ne (by omega) (by decide)]
    have hcls4 : cbor_checked_cbor_sz_classify_typed b 0 4 4 8 = 65 := by
      unfold cbor_checked_cbor_sz_classify_typed
      rw [dite_eq_right_of_eq_false (eq_false (by decide)),
          dite_eq_right_of_eq_false (eq_false (by decide)),
          dite_eq_right_of_eq_false (eq_false (by decide)),
          dite_eq_right_of_eq_false (eq_false (by decide)),
          dite_eq_left_of_eq_true (eq_true (by decide))]
      simp only [show cbor_checked_cbor_canon_head_width_typed ((cbor_checked_get_u8_typed b 0).fmod 32) = 1 by decide,
                 hbeq1]; decide
    change cbor_checked_cbor_items_sz_eq_p_typed b 0 4 4 8 8 = true
    have hbud : cbor_checked_cbor_items_sz_eq_bud_typed b 0 4 4 8 2 8 192 = -1 := by
      unfold cbor_checked_cbor_items_sz_eq_bud_typed
      simp only [show ¬ ((192 : Int) ≤ 0) by omega, show ¬ ((8 : Int) < 0) by omega,
                 show ¬ ((4 : Int) < 0) by omega, hcls4,
                 show ¬ ((65 : Int) = 0) by omega, show ¬ ((65 : Int) = 1) by omega,
                 show ¬ ((2 : Int) ≤ 0) by omega,
                 show (2 : Int) * 2 + 8 = 12 by decide, show ¬ ((12 : Int) > 131072) by omega,
                 show 4 + (12 : Int) * 5 = 64 by decide, show (192 - 64 : Int) = 128 by decide,
                 show (decide ((12 : Int) ≥ 8) && decide ((12 : Int) ≤ 131072) && decide ((64 : Int) ≥ 4) && decide ((64 : Int) ≤ 655364) && decide ((128 : Int) > 0)) = true by decide,
                 decide_true, decide_false, Bool.or_self, Bool.and_self, Bool.false_eq_true, ↓reduceDIte]
      have hmklen : aI64VecLenTyped (aI64VecMakeTyped 64 0) = 64 := by
        unfold aI64VecLenTyped aI64VecMakeTyped
        simp only [show ¬ ((64 : Int) < 0) by omega, ↓reduceIte, List.length_replicate]; rfl
      generalize hv0 : aI64VecMakeTyped 64 0 = v0 at hmklen ⊢
      have heq_step : ∀ (sp bud : Int) (st st' : List Int) (nb : Int)
          (_hsp : 1 ≤ sp) (hbud : 1 ≤ bud) (_hl' : 3 ≤ aI64VecLenTyped st'),
          cbor_checked_sz_eq_step_ok_typed b 4 8 8 sp 12 bud st = st' →
          aI64VecRefTyped st' 0 = 0 → aI64VecRefTyped st' 1 = nb → aI64VecRefTyped st' 2 = bud - 1 →
          cbor_checked_sz_eq_loop_typed b 4 8 8 12 sp 0 bud st (by omega) =
            cbor_checked_sz_eq_loop_typed b 4 8 8 12 nb 0 (bud - 1) st' (by omega) := by
        intro sp bud st st' nb hsp hbud hl' hst h0 h1 h2
        rw [cbor_checked_sz_eq_loop_typed]
        simp only [show ¬ (bud ≤ 0) by omega, show ¬ (sp ≤ 0) by omega, ↓reduceDIte, hst,
                   show (0 : Int) ≥ 0 by omega, show (0 : Int) < aI64VecLenTyped st' by omega,
                   show (1 : Int) ≥ 0 by omega, show (1 : Int) < aI64VecLenTyped st' by omega,
                   show (2 : Int) ≥ 0 by omega, show (2 : Int) < aI64VecLenTyped st' by omega,
                   decide_true, Bool.and_self, h0, h1, h2,
                   show ¬ ((0 : Int) < 0) by omega, show ¬ (bud - 1 < bud - 1) by omega,
                   show ¬ (bud - 1 < 0) by omega]
      generalize hs0_eq : cbor_checked_eq_put_frame_typed v0 0 0 0 4 1 0 = s0
      have hp0 := hfr_props v0 0 0 4 1 0 (by rw [hmklen]; omega)
      dsimp only at hp0; rw [hs0_eq] at hp0
      have hl0 : aI64VecLenTyped s0 = 64 := by rw [hp0.1, hmklen]
      generalize hf1_eq : cbor_checked_eq_put_frame_typed s0 0 0 1 5 1 0 = f1
      have hpf1 := hfr_props s0 0 1 5 1 0 (by rw [hl0]; omega)
      dsimp only at hpf1; rw [hf1_eq] at hpf1
      have hlf1 : aI64VecLenTyped f1 = 64 := by rw [hpf1.1, hl0]
      generalize hs1_eq : cbor_checked_eq_put_res3_typed f1 0 1 127 = s1
      have hps1 := hr3_props f1 0 1 127 (by rw [hlf1]; omega)
      dsimp only at hps1; rw [hs1_eq] at hps1
      have hl1 : aI64VecLenTyped s1 = 64 := by rw [hps1.1, hlf1]
      have hs1 : cbor_checked_sz_eq_step_ok_typed b 4 8 8 1 12 128 s0 = s1 := by
        rw [← hs1_eq, ← hf1_eq]
        unfold cbor_checked_sz_eq_step_ok_typed cbor_checked_eq_adv_stream_typed
        simp only [show (1 - 1 : Int) = 0 by decide, show 4 + (0 : Int) * 5 = 4 by decide,
                   show (4 + 1 : Int) = 5 by decide, show (4 + 2 : Int) = 6 by decide,
                   show (4 + 3 : Int) = 7 by decide, hl0,
                   show (4 : Int) ≥ 0 by omega, show (4 : Int) < 64 by omega,
                   show (5 : Int) ≥ 0 by omega, show (5 : Int) < 64 by omega,
                   show (6 : Int) ≥ 0 by omega, show (6 : Int) < 64 by omega,
                   show (7 : Int) ≥ 0 by omega, show (7 : Int) < 64 by omega,
                   decide_true, Bool.and_self,
                   hp0.2.1, hp0.2.2.1, hp0.2.2.2.1, hp0.2.2.2.2.1,
                   show ¬ ((0 : Int) = 2) by omega, show ¬ ((0 : Int) = 4) by omega,
                   show ¬ ((0 : Int) = 3) by omega, show ¬ ((1 : Int) ≤ 0) by omega,
                   show cbor_checked_get_u8_typed b 0 = 129 by decide,
                   show cbor_checked_get_u8_typed b 4 = 129 by decide,
                   show (129 : Int).fdiv 32 = 4 by decide, show (129 : Int).fmod 32 = 1 by decide,
                   show cbor_checked_cbor_canon_head_width_typed 1 = 1 by decide,
                   show cbor_checked_cbor_canon_lo_typed b 0 1 = 1 by decide,
                   hbeq1, show (128 - 1 : Int) = 127 by decide,
                   show (decide ((0 : Int) < 0) || decide ((0 : Int) ≥ 4) || decide ((4 : Int) < 0) || decide ((4 : Int) ≥ 8)) = false by decide,
                   show ¬ ((4 : Int) = 7) by decide, show (4 : Int) = 4 by rfl,
                   show ¬ ((1 : Int) > 4 - 0) by omega, show ¬ ((1 : Int) > 8 - 4) by omega,
                   show ¬ ((4 : Int) = 0) by omega, show ¬ ((4 : Int) = 1) by omega,
                   show ¬ ((4 : Int) = 2) by omega, show ¬ ((4 : Int) = 3) by omega,
                   show ¬ ((1 : Int) = 31) by omega, show ¬ ((1 : Int) = 27) by omega,
                   show ¬ ((0 : Int) > 0) by omega, show ¬ ((1 : Int) < 0) by omega,
                   show ¬ ((1 : Int) > 4 - 1) by omega, show ¬ ((1 : Int) > 8 - 5) by omega,
                   show (0 + 1 : Int) = 1 by decide, show (4 + 1 : Int) = 5 by decide,
                   show ¬ ((1 : Int) ≤ 0) by omega, show (1 - 1 + 1 : Int) = 1 by decide,
                   show ¬ ((1 : Int) = 0) by omega, show ¬ ((4 : Int) = 5) by decide, show ¬ ((4 : Int) = 6) by decide,
                   decide_false, Bool.or_self, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        simp only [show (false || decide ((0 : Int) ≥ 4) || decide ((4 : Int) < 0) || decide ((4 : Int) ≥ 8)) = false by decide,
                   Bool.false_eq_true, ↓reduceDIte]
      generalize hs2_eq : cbor_checked_eq_put_res3_typed s1 0 0 126 = s2
      have hps2 := hr3_props s1 0 0 126 (by rw [hl1]; omega)
      dsimp only at hps2; rw [hs2_eq] at hps2
      have hl2 : aI64VecLenTyped s2 = 64 := by rw [hps2.1, hl1]
      have hs2 : cbor_checked_sz_eq_step_ok_typed b 4 8 8 1 12 127 s1 = s2 := by
        rw [← hs2_eq]
        unfold cbor_checked_sz_eq_step_ok_typed cbor_checked_eq_adv_stream_typed
        simp only [show (1 - 1 : Int) = 0 by decide, show 4 + (0 : Int) * 5 = 4 by decide,
                   show (4 + 1 : Int) = 5 by decide, show (4 + 2 : Int) = 6 by decide,
                   show (4 + 3 : Int) = 7 by decide, hl1,
                   show (4 : Int) ≥ 0 by omega, show (4 : Int) < 64 by omega,
                   show (5 : Int) ≥ 0 by omega, show (5 : Int) < 64 by omega,
                   show (6 : Int) ≥ 0 by omega, show (6 : Int) < 64 by omega,
                   show (7 : Int) ≥ 0 by omega, show (7 : Int) < 64 by omega,
                   decide_true, Bool.and_self,
                   hps1.2.2.2.2 4 (by omega) (by omega), hps1.2.2.2.2 5 (by omega) (by omega),
                   hps1.2.2.2.2 6 (by omega) (by omega), hps1.2.2.2.2 7 (by omega) (by omega),
                   hpf1.2.1, hpf1.2.2.1, hpf1.2.2.2.1, hpf1.2.2.2.2.1,
                   show ¬ ((0 : Int) = 2) by omega, show ¬ ((0 : Int) = 4) by omega,
                   show ¬ ((0 : Int) = 3) by omega, show ¬ ((1 : Int) ≤ 0) by omega,
                   show cbor_checked_get_u8_typed b 1 = 249 by decide,
                   show cbor_checked_get_u8_typed b 5 = 249 by decide,
                   show (249 : Int).fdiv 32 = 7 by decide, show (249 : Int).fmod 32 = 25 by decide,
                   show cbor_checked_cbor_canon_head_width_typed 25 = 3 by decide,
                   hbeq3, show (127 - 1 : Int) = 126 by decide,
                   show cbor_checked_read_be16_typed b (1 + 1) = 0 by decide,
                   show cbor_checked_read_be16_typed b (5 + 1) = 32768 by decide,
                   show cbor_checked_cbor_head_sz_flag_typed 7 25 0 = 1 by decide,
                   show cbor_checked_cbor_head_sz_flag_typed 7 25 32768 = 2 by decide,
                   show (decide ((1 : Int) < 0) || decide ((1 : Int) ≥ 4) || decide ((5 : Int) < 0) || decide ((5 : Int) ≥ 8)) = false by decide,
                   show (decide ((3 : Int) ≤ 0) || decide ((3 : Int) > 4 - 1) || decide ((3 : Int) > 8 - 5)) = false by decide,
                   show (1 + 3 : Int) = 4 by decide, show (5 + 3 : Int) = 8 by decide,
                   show (1 : Int) > 0 by omega, show (2 : Int) > 0 by omega,
                   show ¬ ((1 : Int) = 0) by omega, show ¬ ((2 : Int) = 0) by omega,
                   show (0 : Int) ≤ 0 by omega,
                   decide_false, Bool.or_self, Bool.and_false, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      have hloop : cbor_checked_sz_eq_loop_typed b 4 8 8 12 1 0 128 s0 (by omega) =
          cbor_checked_eq_put_res3_typed s2 1 0 126 := by
        rw [heq_step 1 128 s0 s1 1 (by omega) (by omega) (by rw [hl1]; omega) hs1 hps1.2.1 hps1.2.2.1 hps1.2.2.2.1]
        simp only [show (128 - 1 : Int) = 127 by decide]
        rw [heq_step 1 127 s1 s2 0 (by omega) (by omega) (by rw [hl2]; omega) hs2 hps2.2.1 hps2.2.2.1 hps2.2.2.2.1]
        simp only [show (127 - 1 : Int) = 126 by decide]
        rw [cbor_checked_sz_eq_loop_typed]
        simp only [show ¬ ((126 : Int) ≤ 0) by omega, show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
      have hres_p := hr3_props s2 1 0 126 (by rw [hl2]; omega)
      dsimp only at hres_p
      rw [hloop, get_i64_ib _ 0 (by omega) (by rw [hres_p.1, hl2]; omega),
          get_i64_ib _ 2 (by omega) (by rw [hres_p.1, hl2]; omega), hres_p.2.1, hres_p.2.2.2.1]
      decide
    unfold cbor_checked_cbor_items_sz_eq_p_typed cbor_checked_cbor_items_sz_eq_iter_p_typed
    simp only [show ¬ ((8 : Int) < 0) by omega, show ¬ ((4 : Int) < 0) by omega, hcnt2,
               show ¬ ((2 : Int) ≤ 0) by omega, show (4 - 0 : Int) * 16 + 128 = 192 by decide,
               show ¬ ((192 : Int) ≤ 0) by omega, hbud, ↓reduceDIte]
    decide

private theorem val_loop_next {buf stk stk1 : List Int} {pos endp sp maxd items rem npos nsp nitems : Int}
    {det : Bool} (hrem : 1 ≤ rem)
    (hstep : cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items det = stk1)
    (hlen : 4 ≤ aI64VecLenTyped stk1)
    (hst : aI64VecRefTyped stk1 0 = 0)
    (hnp : aI64VecRefTyped stk1 1 = npos)
    (hnsp : aI64VecRefTyped stk1 2 = nsp)
    (hni : aI64VecRefTyped stk1 3 = nitems) :
    cbor_checked_cbor_val_loop_typed buf pos endp sp stk maxd items det rem (by omega) =
      cbor_checked_cbor_val_loop_typed buf npos endp nsp stk1 maxd nitems det (rem - 1) (by omega) := by
  rw [cbor_checked_cbor_val_loop_typed]
  simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte, hstep]
  rw [get_i64_ib stk1 0 (by omega) (by omega), get_i64_ib stk1 1 (by omega) (by omega),
      get_i64_ib stk1 2 (by omega) (by omega), get_i64_ib stk1 3 (by omega) (by omega),
      hst, hnp, hnsp, hni]
  simp only [show ¬ ((0 : Int) < 0) by omega, show ¬ ((0 : Int) = 1) by omega, ↓reduceDIte]

private theorem val_step_f16 {buf stk stk0 : List Int} {pos endp sp maxd items lo npos : Int}
    (hp : 0 ≤ pos) (hlt : pos < endp) (he : endp ≤ aU8VecLenTyped buf) (hsp : 0 ≤ sp) (hit : 1 ≤ items)
    (hb : aU8VecRefTyped buf pos = 249)
    (hdh : cbor_checked_cbor_decode_head_into_typed buf pos endp true (cbor_checked_start_key_if_needed_typed stk sp pos) = stk0)
    (hlen : 5 ≤ aI64VecLenTyped stk0)
    (h0 : aI64VecRefTyped stk0 0 = 7) (h1 : aI64VecRefTyped stk0 1 = 25)
    (h2 : aI64VecRefTyped stk0 2 = 0) (h3 : aI64VecRefTyped stk0 3 = lo) (h4 : aI64VecRefTyped stk0 4 = npos)
    (hnp : 0 ≤ npos) (hmt7 : cbor_checked_validate_mt7_typed 25 0 lo npos true = npos) :
    cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items true =
      cbor_checked_finish_item_step_typed buf npos sp stk0 maxd (items - 1) true
        (cbor_checked_cbor_head_sz_flag_typed 7 25 lo) := by
  have hoob : ((((decide (pos < 0)) || (decide (pos ≥ endp))) || (decide (pos ≥ aU8VecLenTyped buf))) ||
               (decide (sp < 0))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  unfold cbor_checked_cbor_val_step_typed
  simp only [hoob, Bool.false_eq_true, hb, show ¬ ((249 : Int) = 255) by omega,
             show ¬ (items ≤ 0) by omega, ↓reduceDIte, hdh]
  rw [get_i64_ib stk0 0 (by omega) (by omega), get_i64_ib stk0 1 (by omega) (by omega),
      get_i64_ib stk0 2 (by omega) (by omega), get_i64_ib stk0 3 (by omega) (by omega),
      get_i64_ib stk0 4 (by omega) (by omega), h0, h1, h2, h3, h4]
  simp only [show ¬ (npos < 0) by omega, show ¬ ((7 : Int) = 0) by omega, show ¬ ((7 : Int) = 1) by omega,
             show ¬ ((7 : Int) = 2) by omega, show ¬ ((7 : Int) = 3) by omega, show ¬ ((7 : Int) = 4) by omega,
             show ¬ ((7 : Int) = 5) by omega, show ¬ ((7 : Int) = 6) by omega, decide_false, Bool.or_self,
             Bool.false_eq_true, ↓reduceDIte, hmt7]

private theorem val_step_uint0 {buf stk stk0 : List Int} {pos endp sp maxd items npos : Int}
    (hp : 0 ≤ pos) (hlt : pos < endp) (he : endp ≤ aU8VecLenTyped buf) (hsp : 0 ≤ sp) (hit : 1 ≤ items)
    (hb : aU8VecRefTyped buf pos = 0)
    (hdh : cbor_checked_cbor_decode_head_into_typed buf pos endp true (cbor_checked_start_key_if_needed_typed stk sp pos) = stk0)
    (hlen : 5 ≤ aI64VecLenTyped stk0)
    (h0 : aI64VecRefTyped stk0 0 = 0) (h4 : aI64VecRefTyped stk0 4 = npos) (hnp : 0 ≤ npos) :
    cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items true =
      cbor_checked_finish_item_step_typed buf npos sp stk0 maxd (items - 1) true 0 := by
  have hoob : ((((decide (pos < 0)) || (decide (pos ≥ endp))) || (decide (pos ≥ aU8VecLenTyped buf))) ||
               (decide (sp < 0))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  unfold cbor_checked_cbor_val_step_typed
  simp only [hoob, Bool.false_eq_true, hb, show ¬ ((0 : Int) = 255) by omega,
             show ¬ (items ≤ 0) by omega, ↓reduceDIte, hdh]
  rw [get_i64_ib stk0 0 (by omega) (by omega), get_i64_ib stk0 4 (by omega) (by omega), h0, h4]
  simp only [show ¬ (npos < 0) by omega, decide_true, Bool.true_or, ↓reduceDIte]

private theorem val_step_push {buf stk stk0 : List Int} {pos endp sp maxd items mt lo npos : Int}
    (hp : 0 ≤ pos) (hlt : pos < endp) (he : endp ≤ aU8VecLenTyped buf) (hsp : 0 ≤ sp) (hsp_lt : sp < maxd) (hit : 1 ≤ items)
    (hmt : mt = 4 ∨ mt = 5) (hlo : 1 ≤ lo ∧ lo ≤ 23)
    (hb : aU8VecRefTyped buf pos = mt * 32 + lo)
    (hdh : cbor_checked_cbor_decode_head_into_typed buf pos endp true (cbor_checked_start_key_if_needed_typed stk sp pos) = stk0)
    (hlen : 5 ≤ aI64VecLenTyped stk0)
    (h0 : aI64VecRefTyped stk0 0 = mt) (h1 : aI64VecRefTyped stk0 1 = lo)
    (h2 : aI64VecRefTyped stk0 2 = 0) (h3 : aI64VecRefTyped stk0 3 = lo) (h4 : aI64VecRefTyped stk0 4 = npos)
    (hnp : 0 ≤ npos) (hroom : if mt = 4 then lo ≤ endp - npos else lo ≤ (endp - npos) / 2) :
    cbor_checked_cbor_val_step_typed buf pos endp sp stk maxd items true =
      cbor_checked_put_step4_typed
        (cbor_checked_push_frame_typed stk0 sp (cbor_checked_pack_frame_typed lo 0 0 (if mt = 4 then 0 else 1)) npos (if mt = 4 then 0 else lo))
        0 npos (sp + 1) (items - 1) := by
  have hoob : ((((decide (pos < 0)) || (decide (pos ≥ endp))) || (decide (pos ≥ aU8VecLenTyped buf))) ||
               (decide (sp < 0))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  unfold cbor_checked_cbor_val_step_typed
  simp only [hoob, Bool.false_eq_true, hb,
             show ¬ (mt * 32 + lo = 255) by rcases hmt with rfl | rfl <;> omega,
             show ¬ (items ≤ 0) by omega, ↓reduceDIte, hdh]
  rw [get_i64_ib stk0 0 (by omega) (by omega), get_i64_ib stk0 1 (by omega) (by omega),
      get_i64_ib stk0 2 (by omega) (by omega), get_i64_ib stk0 3 (by omega) (by omega),
      get_i64_ib stk0 4 (by omega) (by omega), h0, h1, h2, h3, h4]
  rcases hmt with rfl | rfl
  · simp only [show ¬ (npos < 0) by omega, show ¬ ((4 : Int) = 0) by omega, show ¬ ((4 : Int) = 1) by omega,
               show ¬ ((4 : Int) = 2) by omega, show ¬ ((4 : Int) = 3) by omega,
               show ¬ (sp ≥ maxd) by omega, show ¬ (lo = 31) by omega, show ¬ (lo = 0) by omega,
               decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
    have hnr : (((decide ((0 : Int) > 0)) || (decide (lo < 0))) || (decide (lo > endp - npos))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; simp only [↓reduceIte] at hroom; omega
    rw [dite_eq_right_of_eq_false (eq_false (by rw [hnr]; exact Bool.false_ne_true))]
  · simp only [show ¬ (npos < 0) by omega, show ¬ ((5 : Int) = 0) by omega, show ¬ ((5 : Int) = 1) by omega,
               show ¬ ((5 : Int) = 2) by omega, show ¬ ((5 : Int) = 3) by omega, show ¬ ((5 : Int) = 4) by omega,
               show ¬ (sp ≥ maxd) by omega, show ¬ (lo = 31) by omega, show ¬ (lo = 0) by omega,
               fdiv_pos_eq _ 2 (by omega), decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
    have hnr : (((decide ((0 : Int) > 0)) || (decide (lo < 0))) || (decide (lo > (endp - npos) / 2))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]
      simp only [show ¬ ((5 : Int) = 4) by omega, ↓reduceIte] at hroom; omega
    rw [dite_eq_right_of_eq_false (eq_false (by rw [hnr]; exact Bool.false_ne_true))]

private theorem sz_copy10_back (h0 h1 a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 b0 b1 b2 b3 b4 b5 b6 b7 b8 b9 : Int) :
    cbor_checked_sz_copy_i64_loop_typed [h0, h1, a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, b0, b1, b2, b3, b4, b5, b6, b7, b8, b9] 2 12 10 (by omega) =
      [h0, h1, b0, b1, b2, b3, b4, b5, b6, b7, b8, b9, b0, b1, b2, b3, b4, b5, b6, b7, b8, b9] := by
  have hstep : ∀ (v v' : List Int) (d s rem d1 s1 r1 : Int) (_h : 1 ≤ rem)
      (_hd : d + 1 = d1) (_hs : s + 1 = s1) (_hr : rem - 1 = r1),
      cbor_checked_put_i64_typed v d (if _h : (decide (s ≥ 0) && decide (s < aI64VecLenTyped v)) = true then aI64VecRefTyped v s else 0) = v' →
      cbor_checked_sz_copy_i64_loop_typed v d s rem (by omega) =
        cbor_checked_sz_copy_i64_loop_typed v' d1 s1 r1 (by omega) := by
    intro v v' d s rem d1 s1 r1 h hd hs hr hv; subst hd hs hr hv
    rw [cbor_checked_sz_copy_i64_loop_typed]
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
  rw [hstep _ [h0, h1, b0, a1, a2, a3, a4, a5, a6, a7, a8, a9, b0, b1, b2, b3, b4, b5, b6, b7, b8, b9] 2 12 10 3 13 9 (by omega) rfl rfl rfl rfl,
      hstep _ [h0, h1, b0, b1, a2, a3, a4, a5, a6, a7, a8, a9, b0, b1, b2, b3, b4, b5, b6, b7, b8, b9] 3 13 9 4 14 8 (by omega) rfl rfl rfl rfl,
      hstep _ [h0, h1, b0, b1, b2, a3, a4, a5, a6, a7, a8, a9, b0, b1, b2, b3, b4, b5, b6, b7, b8, b9] 4 14 8 5 15 7 (by omega) rfl rfl rfl rfl,
      hstep _ [h0, h1, b0, b1, b2, b3, a4, a5, a6, a7, a8, a9, b0, b1, b2, b3, b4, b5, b6, b7, b8, b9] 5 15 7 6 16 6 (by omega) rfl rfl rfl rfl,
      hstep _ [h0, h1, b0, b1, b2, b3, b4, a5, a6, a7, a8, a9, b0, b1, b2, b3, b4, b5, b6, b7, b8, b9] 6 16 6 7 17 5 (by omega) rfl rfl rfl rfl,
      hstep _ [h0, h1, b0, b1, b2, b3, b4, b5, a6, a7, a8, a9, b0, b1, b2, b3, b4, b5, b6, b7, b8, b9] 7 17 5 8 18 4 (by omega) rfl rfl rfl rfl,
      hstep _ [h0, h1, b0, b1, b2, b3, b4, b5, b6, a7, a8, a9, b0, b1, b2, b3, b4, b5, b6, b7, b8, b9] 8 18 4 9 19 3 (by omega) rfl rfl rfl rfl,
      hstep _ [h0, h1, b0, b1, b2, b3, b4, b5, b6, b7, a8, a9, b0, b1, b2, b3, b4, b5, b6, b7, b8, b9] 9 19 3 10 20 2 (by omega) rfl rfl rfl rfl,
      hstep _ [h0, h1, b0, b1, b2, b3, b4, b5, b6, b7, b8, a9, b0, b1, b2, b3, b4, b5, b6, b7, b8, b9] 10 20 2 11 21 1 (by omega) rfl rfl rfl rfl,
      hstep _ [h0, h1, b0, b1, b2, b3, b4, b5, b6, b7, b8, b9, b0, b1, b2, b3, b4, b5, b6, b7, b8, b9] 11 21 1 12 22 0 (by omega) rfl rfl rfl rfl,
      cbor_checked_sz_copy_i64_loop_typed]
  simp

private theorem sz_sort_recs_two_le (h0 h1 l a b s1 c1 s2 c2 : Int) :
    cbor_checked_sz_sort_recs_typed [h0, h1, l, a, b, s1, c1, l, a, b, s2, c2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 2 =
      [h0, h1, l, a, b, s1, c1, l, a, b, s2, c2, l, a, b, s1, c1, l, a, b, s2, c2] := by
  have hle : cbor_checked_sz_fp_le_p_typed l a b l a b = true := by
    unfold cbor_checked_sz_fp_le_p_typed; simp
  have hmr : cbor_checked_sz_merge_runs_typed [h0, h1, l, a, b, s1, c1, l, a, b, s2, c2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
      2 12 0 1 1 2 0 2 (by omega) = [h0, h1, l, a, b, s1, c1, l, a, b, s2, c2, l, a, b, s1, c1, l, a, b, s2, c2] := by
    let v0 : List Int := [h0, h1, l, a, b, s1, c1, l, a, b, s2, c2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    let v1 : List Int := [h0, h1, l, a, b, s1, c1, l, a, b, s2, c2, l, a, b, s1, c1, 0, 0, 0, 0, 0]
    have hv0_len : aI64VecLenTyped v0 = 22 := rfl
    have hc1 : cbor_checked_copy_rec5_typed v0 12 2 = v1 := by
      simp [cbor_checked_copy_rec5_typed, cbor_checked_put_rec5_typed, cbor_checked_put_i64_typed, v0, v1,
            aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped]
    have hc2 : cbor_checked_copy_rec5_typed v1 17 7 = [h0, h1, l, a, b, s1, c1, l, a, b, s2, c2, l, a, b, s1, c1, l, a, b, s2, c2] := by
      simp [cbor_checked_copy_rec5_typed, cbor_checked_put_rec5_typed, cbor_checked_put_i64_typed, v1,
            aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped]
    rw [cbor_checked_sz_merge_runs_typed]
    simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((0 : Int) ≥ 1) by omega,
               show ¬ ((1 : Int) ≥ 2) by omega, show (2 : Int) + 0 * 5 = 2 by decide,
               show (2 : Int) + 1 * 5 = 7 by decide, show (2 + 1 : Int) = 3 by decide,
               show (2 + 2 : Int) = 4 by decide, show (7 + 1 : Int) = 8 by decide,
               show (7 + 2 : Int) = 9 by decide, ↓reduceDIte]
    change (if _h : cbor_checked_sz_fp_le_p_typed
              (if _h : (decide ((2 : Int) ≥ 0) && decide ((2 : Int) < aI64VecLenTyped v0)) = true then aI64VecRefTyped v0 2 else 0)
              (if _h : (decide ((3 : Int) ≥ 0) && decide ((3 : Int) < aI64VecLenTyped v0)) = true then aI64VecRefTyped v0 3 else 0)
              (if _h : (decide ((4 : Int) ≥ 0) && decide ((4 : Int) < aI64VecLenTyped v0)) = true then aI64VecRefTyped v0 4 else 0)
              (if _h : (decide ((7 : Int) ≥ 0) && decide ((7 : Int) < aI64VecLenTyped v0)) = true then aI64VecRefTyped v0 7 else 0)
              (if _h : (decide ((8 : Int) ≥ 0) && decide ((8 : Int) < aI64VecLenTyped v0)) = true then aI64VecRefTyped v0 8 else 0)
              (if _h : (decide ((9 : Int) ≥ 0) && decide ((9 : Int) < aI64VecLenTyped v0)) = true then aI64VecRefTyped v0 9 else 0) = true
            then cbor_checked_sz_merge_runs_typed (cbor_checked_copy_rec5_typed v0 (12 + 0 * 5) 2) 2 12 (0 + 1) 1 1 2 (0 + 1) (2 - 1) (by omega)
            else _) = _
    simp only [hv0_len, show aI64VecRefTyped v0 2 = l from rfl, show aI64VecRefTyped v0 3 = a from rfl,
               show aI64VecRefTyped v0 4 = b from rfl, show aI64VecRefTyped v0 7 = l from rfl,
               show aI64VecRefTyped v0 8 = a from rfl, show aI64VecRefTyped v0 9 = b from rfl,
               show (2 : Int) ≥ 0 by omega, show (2 : Int) < 22 by omega,
               show (3 : Int) ≥ 0 by omega, show (3 : Int) < 22 by omega,
               show (4 : Int) ≥ 0 by omega, show (4 : Int) < 22 by omega,
               show (7 : Int) ≥ 0 by omega, show (7 : Int) < 22 by omega,
               show (8 : Int) ≥ 0 by omega, show (8 : Int) < 22 by omega,
               show (9 : Int) ≥ 0 by omega, show (9 : Int) < 22 by omega,
               show (12 : Int) + 0 * 5 = 12 by decide, show (0 + 1 : Int) = 1 by decide,
               show (2 - 1 : Int) = 1 by decide, decide_true, Bool.and_self, hle, hc1, ↓reduceDIte]
    rw [cbor_checked_sz_merge_runs_typed]
    simp only [show ¬ ((1 : Int) ≤ 0) by omega, show (1 : Int) ≥ 1 by omega,
               show ¬ ((1 : Int) ≥ 2) by omega, show (12 : Int) + 1 * 5 = 17 by decide,
               show (2 : Int) + 1 * 5 = 7 by decide, show (1 - 1 : Int) = 0 by decide, hc2, ↓reduceDIte]
    rw [cbor_checked_sz_merge_runs_typed]; simp
  have hmp : cbor_checked_sz_merge_pass_typed [h0, h1, l, a, b, s1, c1, l, a, b, s2, c2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
      2 12 2 1 0 2 (by omega) = [h0, h1, l, a, b, s1, c1, l, a, b, s2, c2, l, a, b, s1, c1, l, a, b, s2, c2] := by
    rw [cbor_checked_sz_merge_pass_typed]
    simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((0 : Int) ≥ 2) by omega,
               show ¬ ((1 : Int) ≤ 0) by omega, show (0 + 1 : Int) = 1 by decide,
               show (1 : Int) < 2 by omega, show (0 + 1 * 2 : Int) = 2 by decide,
               show ¬ ((2 : Int) < 2) by omega, show (2 - 0 : Int) = 2 by decide,
               show (2 - 1 : Int) = 1 by decide, ↓reduceDIte, hmr]
    rw [cbor_checked_sz_merge_pass_typed]
    simp only [show ¬ ((1 : Int) ≤ 0) by omega, show (2 : Int) ≥ 2 by omega, ↓reduceDIte]
  unfold cbor_checked_sz_sort_recs_typed
  simp only [show ¬ ((2 : Int) ≤ 1) by omega,
             show aI64VecLenTyped [h0, h1, l, a, b, s1, c1, l, a, b, s2, c2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] = 22 by rfl,
             show ¬ ((22 : Int) < 2 + 2 * 10) by omega, show (2 + 2 * 5 : Int) = 12 by decide,
             decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
  rw [cbor_checked_sz_sort_loop_typed]
  simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((60 : Int) ≤ 0) by omega,
             show ¬ ((1 : Int) ≥ 2) by omega, ↓reduceDIte, hmp]
  rw [cbor_checked_sz_sort_loop_typed]
  simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((60 - 1 : Int) ≤ 0) by omega,
             show (1 * 2 : Int) ≥ 2 by omega, show ¬ ((12 : Int) = 2) by omega,
             show (2 * 5 : Int) = 10 by decide, ↓reduceDIte]
  exact sz_copy10_back h0 h1 l a b s1 c1 l a b s2 c2 l a b s1 c1 l a b s2 c2

private theorem sz_sort_recs_two_gt (h0 h1 l1 a1 b1 s1 c1 l2 a2 b2 s2 c2 : Int) (hgt : l2 < l1) :
    cbor_checked_sz_sort_recs_typed [h0, h1, l1, a1, b1, s1, c1, l2, a2, b2, s2, c2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 2 =
      [h0, h1, l2, a2, b2, s2, c2, l1, a1, b1, s1, c1, l2, a2, b2, s2, c2, l1, a1, b1, s1, c1] := by
  have hfle : cbor_checked_sz_fp_le_p_typed l1 a1 b1 l2 a2 b2 = false := by
    unfold cbor_checked_sz_fp_le_p_typed
    simp only [show ¬ (l1 < l2) by omega, show l1 > l2 by omega, ↓reduceDIte]
  have hmr : cbor_checked_sz_merge_runs_typed [h0, h1, l1, a1, b1, s1, c1, l2, a2, b2, s2, c2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
      2 12 0 1 1 2 0 2 (by omega) = [h0, h1, l1, a1, b1, s1, c1, l2, a2, b2, s2, c2, l2, a2, b2, s2, c2, l1, a1, b1, s1, c1] := by
    let v0 : List Int := [h0, h1, l1, a1, b1, s1, c1, l2, a2, b2, s2, c2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    let v1 : List Int := [h0, h1, l1, a1, b1, s1, c1, l2, a2, b2, s2, c2, l2, a2, b2, s2, c2, 0, 0, 0, 0, 0]
    have hv0_len : aI64VecLenTyped v0 = 22 := rfl
    have hc1 : cbor_checked_copy_rec5_typed v0 12 7 = v1 := by
      simp [cbor_checked_copy_rec5_typed, cbor_checked_put_rec5_typed, cbor_checked_put_i64_typed, v0, v1,
            aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped]
    have hc2 : cbor_checked_copy_rec5_typed v1 17 2 = [h0, h1, l1, a1, b1, s1, c1, l2, a2, b2, s2, c2, l2, a2, b2, s2, c2, l1, a1, b1, s1, c1] := by
      simp [cbor_checked_copy_rec5_typed, cbor_checked_put_rec5_typed, cbor_checked_put_i64_typed, v1,
            aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped]
    rw [cbor_checked_sz_merge_runs_typed]
    simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((0 : Int) ≥ 1) by omega,
               show ¬ ((1 : Int) ≥ 2) by omega, show (2 : Int) + 0 * 5 = 2 by decide,
               show (2 : Int) + 1 * 5 = 7 by decide, show (2 + 1 : Int) = 3 by decide,
               show (2 + 2 : Int) = 4 by decide, show (7 + 1 : Int) = 8 by decide,
               show (7 + 2 : Int) = 9 by decide, ↓reduceDIte]
    change (if _h : cbor_checked_sz_fp_le_p_typed
              (if _h : (decide ((2 : Int) ≥ 0) && decide ((2 : Int) < aI64VecLenTyped v0)) = true then aI64VecRefTyped v0 2 else 0)
              (if _h : (decide ((3 : Int) ≥ 0) && decide ((3 : Int) < aI64VecLenTyped v0)) = true then aI64VecRefTyped v0 3 else 0)
              (if _h : (decide ((4 : Int) ≥ 0) && decide ((4 : Int) < aI64VecLenTyped v0)) = true then aI64VecRefTyped v0 4 else 0)
              (if _h : (decide ((7 : Int) ≥ 0) && decide ((7 : Int) < aI64VecLenTyped v0)) = true then aI64VecRefTyped v0 7 else 0)
              (if _h : (decide ((8 : Int) ≥ 0) && decide ((8 : Int) < aI64VecLenTyped v0)) = true then aI64VecRefTyped v0 8 else 0)
              (if _h : (decide ((9 : Int) ≥ 0) && decide ((9 : Int) < aI64VecLenTyped v0)) = true then aI64VecRefTyped v0 9 else 0) = true
            then _
            else cbor_checked_sz_merge_runs_typed (cbor_checked_copy_rec5_typed v0 (12 + 0 * 5) 7) 2 12 0 1 (1 + 1) 2 (0 + 1) (2 - 1) (by omega)) = _
    simp only [hv0_len, show aI64VecRefTyped v0 2 = l1 from rfl, show aI64VecRefTyped v0 3 = a1 from rfl,
               show aI64VecRefTyped v0 4 = b1 from rfl, show aI64VecRefTyped v0 7 = l2 from rfl,
               show aI64VecRefTyped v0 8 = a2 from rfl, show aI64VecRefTyped v0 9 = b2 from rfl,
               show (2 : Int) ≥ 0 by omega, show (2 : Int) < 22 by omega,
               show (3 : Int) ≥ 0 by omega, show (3 : Int) < 22 by omega,
               show (4 : Int) ≥ 0 by omega, show (4 : Int) < 22 by omega,
               show (7 : Int) ≥ 0 by omega, show (7 : Int) < 22 by omega,
               show (8 : Int) ≥ 0 by omega, show (8 : Int) < 22 by omega,
               show (9 : Int) ≥ 0 by omega, show (9 : Int) < 22 by omega,
               show (12 : Int) + 0 * 5 = 12 by decide, show (1 + 1 : Int) = 2 by decide,
               show (0 + 1 : Int) = 1 by decide, show (2 - 1 : Int) = 1 by decide,
               decide_true, Bool.and_self, hfle, Bool.false_eq_true, hc1, ↓reduceDIte]
    rw [cbor_checked_sz_merge_runs_typed]
    simp only [show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((0 : Int) ≥ 1) by omega,
               show (2 : Int) ≥ 2 by omega, show (12 : Int) + 1 * 5 = 17 by decide,
               show (2 : Int) + 0 * 5 = 2 by decide, show (1 - 1 : Int) = 0 by decide, hc2, ↓reduceDIte]
    rw [cbor_checked_sz_merge_runs_typed]; simp
  have hmp : cbor_checked_sz_merge_pass_typed [h0, h1, l1, a1, b1, s1, c1, l2, a2, b2, s2, c2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
      2 12 2 1 0 2 (by omega) = [h0, h1, l1, a1, b1, s1, c1, l2, a2, b2, s2, c2, l2, a2, b2, s2, c2, l1, a1, b1, s1, c1] := by
    rw [cbor_checked_sz_merge_pass_typed]
    simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((0 : Int) ≥ 2) by omega,
               show ¬ ((1 : Int) ≤ 0) by omega, show (0 + 1 : Int) = 1 by decide,
               show (1 : Int) < 2 by omega, show (0 + 1 * 2 : Int) = 2 by decide,
               show ¬ ((2 : Int) < 2) by omega, show (2 - 0 : Int) = 2 by decide,
               show (2 - 1 : Int) = 1 by decide, ↓reduceDIte, hmr]
    rw [cbor_checked_sz_merge_pass_typed]
    simp only [show ¬ ((1 : Int) ≤ 0) by omega, show (2 : Int) ≥ 2 by omega, ↓reduceDIte]
  unfold cbor_checked_sz_sort_recs_typed
  simp only [show ¬ ((2 : Int) ≤ 1) by omega,
             show aI64VecLenTyped [h0, h1, l1, a1, b1, s1, c1, l2, a2, b2, s2, c2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] = 22 by rfl,
             show ¬ ((22 : Int) < 2 + 2 * 10) by omega, show (2 + 2 * 5 : Int) = 12 by decide,
             decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
  rw [cbor_checked_sz_sort_loop_typed]
  simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((60 : Int) ≤ 0) by omega,
             show ¬ ((1 : Int) ≥ 2) by omega, ↓reduceDIte, hmp]
  rw [cbor_checked_sz_sort_loop_typed]
  simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((60 - 1 : Int) ≤ 0) by omega,
             show (1 * 2 : Int) ≥ 2 by omega, show ¬ ((12 : Int) = 2) by omega,
             show (2 * 5 : Int) = 10 by decide, ↓reduceDIte]
  exact sz_copy10_back h0 h1 l1 a1 b1 s1 c1 l2 a2 b2 s2 c2 l2 a2 b2 s2 c2 l1 a1 b1 s1 c1

/-- Concrete deterministic validation theorem on extracted `cbor-validate`:
    rejects signed-zero duplicate map keys (`{+0.0: 0, -0.0: 0}`, `a2f9000000f9800000`) with `-8`
    at map close via `cbor-map-check-sz-dups`, and accepts distinct keys mixing `+0.0` and `-0.0`
    (`{[+0.0]: 0, -0.0: 0}`, `a281f9000000f9800000`) with `10`. -/
theorem cbor_validate_signed_zero_e2e :
    -- Negative vector `{+0.0: 0, -0.0: 0}` (`a2f9000000f9800000`) MUST REJECT (-8)
    cbor_checked_cbor_validate_typed [162, 249, 0, 0, 0, 249, 128, 0, 0] 0 9 2 100 true true = -8 ∧
    -- Positive vector `{[+0.0]: 0, -0.0: 0}` (`a281f9000000f9800000`) MUST ACCEPT (10)
    cbor_checked_cbor_validate_typed [162, 129, 249, 0, 0, 0, 249, 128, 0, 0] 0 10 2 100 true true = 10 := by
  constructor
  · -- Negative vector: `a2 f90000 00 f98000 00` -> -8 at map close
    let b : List Int := [162, 249, 0, 0, 0, 249, 128, 0, 0]
    rw [validate_eq_loop_res b 0 9 2 100 true true (by omega) (by omega) (by decide) (by omega) (by omega) (by omega)]
    simp only [Int.zero_add]
    -- Step 1: pos=0 (`a2` = map(2)) -> pushes map frame at sp=0, npos=1, sp'=1
    let s0 : List Int := [0, 0, 0, 0, 0, 328, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    have hs0_eq : cbor_checked_put_i64_typed (aI64VecMakeTyped (6 + 2 * 6) 0) 5 (9 * 8 + 256) = s0 := by decide
    rw [hs0_eq]
    have hst1 : cbor_checked_cbor_val_step_typed b 0 9 0 s0 2 100 true =
        [0, 1, 1, 99, 1, 328, 513, -1, -1, 0, 1, 2, 0, 0, 0, 0, 0, 0] := by
      rw [val_step_push (mt := 5) (lo := 2) (npos := 1) (stk0 := [5, 2, 0, 2, 1, 328, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
            (by omega) (by omega) (by decide) (by omega) (by omega) (by omega) (Or.inr rfl) (by omega)
            (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by omega) (by decide)]
      decide
    rw [@val_loop_next b s0 _ 0 9 0 2 100 9 1 1 99 true (by omega) hst1 (by decide) (by decide) (by decide) (by decide) (by decide)]
    -- Step 2: pos=1 (`f9 00 00` = +0.0) -> completes key 1 (zf=1, key-zf:=1), npos=4, sp'=1
    let s1 : List Int := [0, 1, 1, 99, 1, 328, 513, -1, -1, 0, 1, 2, 0, 0, 0, 0, 0, 0]
    have hst2 : cbor_checked_cbor_val_step_typed b 1 9 1 s1 2 99 true =
        [0, 4, 1, 98, 4, 328, 595, 1, 4, 1, 1, 2, 0, 0, 0, 0, 0, 0] := by
      rw [val_step_f16 (lo := 0) (npos := 4) (stk0 := [7, 25, 0, 0, 4, 328, 514, -1, -1, 1, 1, 2, 0, 0, 0, 0, 0, 0])
            (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) (by decide)
            (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by omega) (by decide)]
      have hci : cbor_checked_cbor_complete_item_typed b 4 1
                   [7, 25, 0, 0, 4, 328, 514, -1, -1, 1, 1, 2, 0, 0, 0, 0, 0, 0] 2 true
                   (cbor_checked_cbor_head_sz_flag_typed 7 25 0) =
                 [0, 1, 0, 0, 4, 328, 595, 1, 4, 1, 1, 2, 0, 0, 0, 0, 0, 0] := by
        unfold cbor_checked_cbor_complete_item_typed
        simp only [show ¬ ((1 : Int) < 0) by omega, show cbor_checked_cbor_head_sz_flag_typed 7 25 0 = 1 by decide, ↓reduceDIte]
        rw [cbor_checked_cbor_complete_loop_typed]
        rw [dite_eq_right_of_eq_false (eq_false (by decide)),
            dite_eq_right_of_eq_false (eq_false (by decide)),
            dite_eq_left_of_eq_true (eq_true (by decide)),
            dite_eq_right_of_eq_false (eq_false (by decide))]
        decide
      unfold cbor_checked_finish_item_step_typed; rw [hci]; decide
    rw [@val_loop_next b s1 _ 1 9 1 2 99 (9 - 1) 4 1 98 true (by omega) hst2 (by decide) (by decide) (by decide) (by decide) (by decide)]
    -- Step 3: pos=4 (`00` = 0) -> completes val 1, npos=5, sp'=1
    let s2 : List Int := [0, 4, 1, 98, 4, 328, 595, 1, 4, 1, 1, 2, 0, 0, 0, 0, 0, 0]
    have hst3 : cbor_checked_cbor_val_step_typed b 4 9 1 s2 2 98 true =
        [0, 5, 1, 97, 5, 328, 337, 1, 4, 1, 1, 2, 0, 0, 0, 0, 0, 0] := by
      rw [val_step_uint0 (npos := 5) (stk0 := [0, 0, 0, 0, 5, 328, 595, 1, 4, 1, 1, 2, 0, 0, 0, 0, 0, 0])
            (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) (by decide)
            (by decide) (by decide) (by decide) (by omega)]
      have hci : cbor_checked_cbor_complete_item_typed b 5 1
                   [0, 0, 0, 0, 5, 328, 595, 1, 4, 1, 1, 2, 0, 0, 0, 0, 0, 0] 2 true 0 =
                 [0, 1, 0, 0, 5, 328, 337, 1, 4, 1, 1, 2, 0, 0, 0, 0, 0, 0] := by
        unfold cbor_checked_cbor_complete_item_typed
        simp only [show ¬ ((1 : Int) < 0) by omega, ↓reduceDIte]
        rw [cbor_checked_cbor_complete_loop_typed]
        rw [dite_eq_right_of_eq_false (eq_false (by decide)),
            dite_eq_right_of_eq_false (eq_false (by decide)),
            dite_eq_right_of_eq_false (eq_false (by decide)),
            dite_eq_left_of_eq_true (eq_true (by decide)),
            dite_eq_right_of_eq_false (eq_false (by decide))]
        decide
      unfold cbor_checked_finish_item_step_typed; rw [hci]; decide
    rw [@val_loop_next b s2 _ 4 9 1 2 98 (9 - 1 - 1) 5 1 97 true (by omega) hst3 (by decide) (by decide) (by decide) (by decide) (by decide)]
    -- Step 4: pos=5 (`f9 80 00` = -0.0) -> bytewise-lt ok, updates key-zf := 3 (`499`), npos=8, sp'=1
    let s3 : List Int := [0, 5, 1, 97, 5, 328, 337, 1, 4, 1, 1, 2, 0, 0, 0, 0, 0, 0]
    have hblt4 : cbor_checked_cbor_bytes_lt_p_typed b 1 4 5 8 = true := by
      unfold cbor_checked_cbor_bytes_lt_p_typed
      rw [dite_eq_right_of_eq_false (eq_false (by decide)), cbor_checked_bytes_lt_loop_typed]
      simp only [show ¬ ((1 : Int) ≥ 4) by omega, show ¬ ((5 : Int) ≥ 8) by omega,
                 show ¬ ((4 - 1 : Int) ≤ 0) by omega, show cbor_checked_get_u8_typed b 1 = 249 by decide,
                 show cbor_checked_get_u8_typed b 5 = 249 by decide,
                 show ¬ ((249 : Int) < 249) by omega, show ¬ ((249 : Int) > 249) by omega, ↓reduceDIte]
      rw [cbor_checked_bytes_lt_loop_typed]; decide
    have hst4 : cbor_checked_cbor_val_step_typed b 5 9 1 s3 2 97 true =
        [0, 8, 1, 96, 8, 328, 499, 5, 8, 5, 1, 2, 0, 0, 0, 0, 0, 0] := by
      rw [val_step_f16 (lo := 32768) (npos := 8) (stk0 := [7, 25, 0, 32768, 8, 328, 338, 1, 4, 5, 1, 2, 0, 0, 0, 0, 0, 0])
            (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) (by decide)
            (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by omega) (by decide)]
      have hzf : cbor_checked_cbor_head_sz_flag_typed 7 25 32768 = 2 := by decide
      rw [hzf]
      have hci : cbor_checked_cbor_complete_item_typed b 8 1
                   [7, 25, 0, 32768, 8, 328, 338, 1, 4, 5, 1, 2, 0, 0, 0, 0, 0, 0] 2 true 2 =
                 [0, 1, 0, 32768, 8, 328, 499, 5, 8, 5, 1, 2, 0, 0, 0, 0, 0, 0] := by
        unfold cbor_checked_cbor_complete_item_typed
        simp only [show ¬ ((1 : Int) < 0) by omega, ↓reduceDIte]
        rw [cbor_checked_cbor_complete_loop_typed]
        rw [dite_eq_right_of_eq_false (eq_false (by decide)),
            dite_eq_right_of_eq_false (eq_false (by decide)),
            dite_eq_left_of_eq_true (eq_true (by decide))]
        let stk4 : List Int := [7, 25, 0, 32768, 8, 328, 338, 1, 4, 5, 1, 2, 0, 0, 0, 0, 0, 0]
        dsimp only
        rw [get_i64_ib stk4 (6 + (1 - 1) * 6) (by omega) (by decide),
            get_i64_ib stk4 (6 + (1 - 1) * 6 + 1) (by omega) (by decide),
            get_i64_ib stk4 (6 + (1 - 1) * 6 + 2) (by omega) (by decide),
            get_i64_ib stk4 (6 + (1 - 1) * 6 + 3) (by omega) (by decide)]
        simp only [show aI64VecRefTyped stk4 (6 + (1 - 1) * 6) = 338 by decide,
                   show aI64VecRefTyped stk4 (6 + (1 - 1) * 6 + 1) = 1 by decide,
                   show aI64VecRefTyped stk4 (6 + (1 - 1) * 6 + 2) = 4 by decide,
                   show aI64VecRefTyped stk4 (6 + (1 - 1) * 6 + 3) = 5 by decide, hblt4]
        rfl
      unfold cbor_checked_finish_item_step_typed; rw [hci]; decide
    rw [@val_loop_next b s3 _ 5 9 1 2 97 (9 - 1 - 1 - 1) 8 1 96 true (by omega) hst4 (by decide) (by decide) (by decide) (by decide) (by decide)]
    -- Step 5: pos=8 (`00` = 0) -> closes map with key-zf=3, ps=5 > mbs=1 -> cbor-map-check-sz-dups = -8!
    let s4 : List Int := [0, 8, 1, 96, 8, 328, 499, 5, 8, 5, 1, 2, 0, 0, 0, 0, 0, 0]
    have hdup : cbor_checked_cbor_map_check_sz_dups_typed b 1 8 2 2 328 = -8 := by
      generalize hh1_def : cbor_checked_sz_head_h1_typed 7 25 0 0 = h1
      generalize hh2_def : cbor_checked_sz_head_h2_typed 7 25 0 0 = h2
      have hcol : cbor_checked_sz_collect_map_keys_typed b 1 8 2 2 false 328 =
          [0, 325, 3, h1, h2, 1, 1, 3, h1, h2, 5, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] := by
        unfold cbor_checked_sz_collect_map_keys_typed
        simp only [show ¬ ((328 : Int) ≤ 0) by omega, show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((2 : Int) < 0) by omega,
                   show ¬ ((2 : Int) > 128) by omega, show ¬ ((1 : Int) < 0) by omega,
                   show ¬ ((8 : Int) > aU8VecLenTyped b) by decide, show ¬ ((1 : Int) ≥ 8) by omega,
                   show 6 + (2 + 2 : Int) * 6 = 30 by decide, show 2 + (2 : Int) * 10 = 22 by decide,
                   show (30 : Int) ≥ 18 by omega, show (30 : Int) ≤ 810 by omega,
                   show (22 : Int) ≥ 12 by omega, show (22 : Int) ≤ 4194304 by omega,
                   decide_true, decide_false, Bool.or_self, Bool.and_self, Bool.false_eq_true, ↓reduceDIte]
        rw [cbor_checked_sz_collect_map_keys_loop_typed]
        simp only [show ¬ ((0 : Int) ≥ 2) by omega, show ¬ ((328 : Int) ≤ 0) by omega,
                   show ¬ ((2 : Int) ≤ 0) by omega, ↓reduceDIte]
        have hst_p1 : cbor_checked_sz_hash_step_typed b 1 8 0 (2 + 1) (328 - 1)
              (cbor_checked_put_i64_typed (aI64VecMakeTyped 30 0) 5 328) =
            cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (aI64VecMakeTyped 30 0) 5 328) 0 (1 + 3)) 1 h1) 2 h2) 3 0 := by
          unfold cbor_checked_sz_hash_step_typed
          simp only [show ¬ ((328 - 1 : Int) < 0) by omega, show ¬ ((0 : Int) < 0) by omega, show ¬ ((1 : Int) < 0) by omega,
                     show ¬ ((1 : Int) ≥ 8) by omega, show ¬ ((1 : Int) ≥ aU8VecLenTyped b) by decide,
                     show aU8VecRefTyped b 1 = 249 by decide, show (249 : Int).fdiv 32 = 7 by decide,
                     show (249 : Int).fmod 32 = 25 by decide, show cbor_checked_cbor_canon_head_width_typed 25 = 3 by decide,
                     show ¬ ((3 : Int) ≤ 0) by omega, show ¬ ((8 - 1 : Int) < 3) by omega,
                     show ¬ ((25 : Int) = 27) by omega, show ¬ ((25 : Int) ≤ 23) by omega, show cbor_checked_cbor_canon_lo_typed b 1 25 = 0 by decide,
                     show ¬ ((0 : Int) = 32768) by omega, decide_true, decide_false, Bool.or_false,
                     Bool.false_or, Bool.or_true, Bool.and_false, Bool.false_eq_true, ↓reduceDIte, hh1_def, hh2_def]
          rw [cbor_checked_sz_hash_complete_typed]
          simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
        have hh1 := @sz_hash_f16_loop b (aI64VecMakeTyped 30 0) 1 8 2 328 h1 h2 (by omega) (by omega) (by decide) (by omega)
                      (by omega) (by decide) hst_p1
        dsimp only at hh1
        let hs1 := cbor_checked_cbor_sz_hash_item_typed b 1 8 2 328 (aI64VecMakeTyped 30 0)
        have hlen1 : aI64VecLenTyped hs1 = 30 := by rw [hh1.1]; decide
        rw [get_i64_ib hs1 0 (by omega) (by rw [hlen1]; omega),
            get_i64_ib hs1 1 (by omega) (by rw [hlen1]; omega),
            get_i64_ib hs1 2 (by omega) (by rw [hlen1]; omega),
            get_i64_ib hs1 4 (by omega) (by rw [hlen1]; omega),
            get_i64_ib hs1 5 (by omega) (by rw [hlen1]; omega),
            hh1.2.1, hh1.2.2.1, hh1.2.2.2.1, hh1.2.2.2.2.1, hh1.2.2.2.2.2]
        have hsk2 := @skip_canon_bud_one b hs1 4 8 327 5 (by omega) (by omega) (by omega) (by omega) (by decide) (by decide) (by omega) (by decide)
        let hs1b := cbor_checked_cbor_skip_canon_bud_typed b 4 8 327 hs1
        have hlen1b : aI64VecLenTyped hs1b = 30 := by
          dsimp only [hs1b]; rw [hsk2, cbor_put_i64_len, cbor_put_i64_len, hlen1]
        have hhs1b_0 : aI64VecRefTyped hs1b 0 = 5 := by
          dsimp only [hs1b]; rw [hsk2, cbor_put_i64_eq _ 1 (327 - 1) (by omega) (by rw [cbor_put_i64_len, hlen1]; omega),
            i64Ref_set_ne _ 1 0 _ (by omega) (by omega) (by omega),
            cbor_put_i64_eq _ 0 5 (by omega) (by rw [hlen1]; omega),
            i64Ref_set_same _ 0 5 (by omega) (by rw [hlen1]; omega)]
        have hhs1b_1 : aI64VecRefTyped hs1b 1 = 326 := by
          dsimp only [hs1b]; rw [hsk2, cbor_put_i64_eq _ 1 (327 - 1) (by omega) (by rw [cbor_put_i64_len, hlen1]; omega),
            i64Ref_set_same _ 1 (327 - 1) (by omega) (by rw [cbor_put_i64_len, hlen1]; omega)]; decide
        simp only [show (1 + 3 : Int) = 4 by decide, show (328 - 1 : Int) = 327 by decide,
                   show ¬ ((4 : Int) = -2) by omega, show ¬ ((4 : Int) ≤ 1) by omega,
                   show ¬ ((4 : Int) > 8) by omega, show ¬ ((0 + 1 : Int) = 2) by omega,
                   Bool.not_false, Bool.true_and, decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
        rw [get_i64_ib hs1b 0 (by omega) (by rw [hlen1b]; omega),
            get_i64_ib hs1b 1 (by omega) (by rw [hlen1b]; omega), hhs1b_0, hhs1b_1]
        simp only [show ¬ ((5 : Int) = -2) by omega, show ¬ ((5 : Int) ≤ 4) by omega,
                   show ¬ ((5 : Int) > 8) by omega, decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
        rw [cbor_checked_sz_collect_map_keys_loop_typed]
        simp only [show ¬ ((0 + 1 : Int) ≥ 2) by omega, show ¬ ((326 : Int) ≤ 0) by omega,
                   show ¬ ((2 - 1 : Int) ≤ 0) by omega, ↓reduceDIte]
        have hst_p2 : cbor_checked_sz_hash_step_typed b 5 8 0 (2 + 1) (326 - 1)
              (cbor_checked_put_i64_typed hs1b 5 326) =
            cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed hs1b 5 326) 0 (5 + 3)) 1 h1) 2 h2) 3 0 := by
          unfold cbor_checked_sz_hash_step_typed
          simp only [show ¬ ((326 - 1 : Int) < 0) by omega, show ¬ ((0 : Int) < 0) by omega, show ¬ ((5 : Int) < 0) by omega,
                     show ¬ ((5 : Int) ≥ 8) by omega, show ¬ ((5 : Int) ≥ aU8VecLenTyped b) by decide,
                     show aU8VecRefTyped b 5 = 249 by decide, show (249 : Int).fdiv 32 = 7 by decide,
                     show (249 : Int).fmod 32 = 25 by decide, show cbor_checked_cbor_canon_head_width_typed 25 = 3 by decide,
                     show ¬ ((3 : Int) ≤ 0) by omega, show ¬ ((8 - 5 : Int) < 3) by omega,
                     show ¬ ((25 : Int) = 27) by omega, show ¬ ((25 : Int) ≤ 23) by omega, show cbor_checked_cbor_canon_lo_typed b 5 25 = 32768 by decide,
                     decide_true, decide_false, Bool.or_false, Bool.false_or, Bool.or_true,
                     Bool.and_self, ↓reduceDIte, hh1_def, hh2_def]
          rw [cbor_checked_sz_hash_complete_typed]
          simp only [show (0 : Int) ≤ 0 by omega, Bool.false_eq_true, ↓reduceDIte]
        have hh2 := @sz_hash_f16_loop b hs1b 5 8 2 326 h1 h2 (by omega) (by omega) (by decide) (by omega)
                      (by omega) (by rw [hlen1b]; omega) hst_p2
        dsimp only at hh2
        let hs2 := cbor_checked_cbor_sz_hash_item_typed b 5 8 2 326 hs1b
        have hlen2 : aI64VecLenTyped hs2 = 30 := by rw [hh2.1, hlen1b]
        rw [get_i64_ib hs2 0 (by omega) (by rw [hlen2]; omega),
            get_i64_ib hs2 1 (by omega) (by rw [hlen2]; omega),
            get_i64_ib hs2 2 (by omega) (by rw [hlen2]; omega),
            get_i64_ib hs2 4 (by omega) (by rw [hlen2]; omega),
            get_i64_ib hs2 5 (by omega) (by rw [hlen2]; omega),
            hh2.2.1, hh2.2.2.1, hh2.2.2.2.1, hh2.2.2.2.2.1, hh2.2.2.2.2.2]
        simp only [show (5 + 3 : Int) = 8 by decide, show (326 - 1 : Int) = 325 by decide,
                   show ¬ ((8 : Int) = -2) by omega, show ¬ ((8 : Int) ≤ 5) by omega,
                   show ¬ ((8 : Int) > 8) by omega, show (0 + 1 + 1 : Int) = 2 by decide,
                   Bool.not_false, Bool.true_and, decide_true, Bool.not_true, decide_false,
                   Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
        have hpr1 : cbor_checked_put_rec5_typed (aI64VecMakeTyped 22 0) (2 + 0 * 5) (4 - 1) h1 h2 1 1 =
            [0, 0, 3, h1, h2, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] := by
          simp [cbor_checked_put_rec5_typed, cbor_checked_put_i64_typed, aI64VecMakeTyped, aI64VecLenTyped, aI64VecSetTyped]
        have hpr2 : cbor_checked_put_rec5_typed [0, 0, 3, h1, h2, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
            (2 + (0 + 1) * 5) (8 - 5) h1 h2 5 1 =
            [0, 0, 3, h1, h2, 1, 1, 3, h1, h2, 5, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] := by
          simp [cbor_checked_put_rec5_typed, cbor_checked_put_i64_typed, aI64VecLenTyped, aI64VecSetTyped]
        rw [hpr1, hpr2]
        simp [cbor_checked_put_i64_typed, aI64VecLenTyped, aI64VecSetTyped]
      have hsort : cbor_checked_sz_sort_recs_typed
            [0, 325, 3, h1, h2, 1, 1, 3, h1, h2, 5, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 2 =
          [0, 325, 3, h1, h2, 1, 1, 3, h1, h2, 5, 1, 3, h1, h2, 1, 1, 3, h1, h2, 5, 1] :=
        sz_sort_recs_two_le 0 325 3 h1 h2 1 1 5 1
      have heq : cbor_checked_cbor_items_sz_eq_bud_typed b 1 4 5 8 1 2 325 = -1 := by
        have hbeq : cbor_checked_cbor_bytes_eq_p_typed b 1 5 3 = false := by
          unfold cbor_checked_cbor_bytes_eq_p_typed
          rw [dite_eq_right_of_eq_false (eq_false (by decide)),
              bytes_eq_loop_eq (by omega) (by decide), bytes_eq_loop_ne (by omega) (by decide)]
        have hcls : cbor_checked_cbor_sz_classify_typed b 1 4 5 8 = 1 := by
          unfold cbor_checked_cbor_sz_classify_typed
          simp [b, hbeq]
        unfold cbor_checked_cbor_items_sz_eq_bud_typed
        simp only [show ¬ ((325 : Int) ≤ 0) by omega, show ¬ ((2 : Int) < 0) by omega,
                   show ¬ ((4 : Int) < 1) by omega, hcls, show ¬ ((1 : Int) = 0) by omega,
                   show cbor_checked_sz_leaf_cost_typed b 1 4 5 8 = 1 by decide,
                   show ¬ ((325 : Int) < 1) by omega,
                   decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
      have hfpeq : cbor_checked_sz_fp_eq_p_typed 3 h1 h2 3 h1 h2 = true := by
        unfold cbor_checked_sz_fp_eq_p_typed; simp
      unfold cbor_checked_cbor_map_check_sz_dups_typed
      simp only [show ¬ ((328 : Int) ≤ 0) by omega, show ¬ ((1 : Int) < 0) by omega,
                 show ¬ ((8 : Int) < 1) by omega, show ¬ ((8 : Int) > aU8VecLenTyped b) by decide,
                 show ¬ ((2 : Int) < 0) by omega, show ¬ ((1 : Int) = 8) by omega,
                 show ¬ ((2 : Int) ≤ 1) by omega, hcol, hsort,
                 decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
      generalize hsr_def : ([0, 325, 3, h1, h2, 1, 1, 3, h1, h2, 5, 1, 3, h1, h2, 1, 1, 3, h1, h2, 5, 1] : List Int) = sr'
      have hsr'_len : aI64VecLenTyped sr' = 22 := by rw [← hsr_def]; rfl
      have hsr'_r2 : aI64VecRefTyped sr' 2 = 3 := by rw [← hsr_def]; rfl
      have hsr'_r3 : aI64VecRefTyped sr' 3 = h1 := by rw [← hsr_def]; rfl
      have hsr'_r4 : aI64VecRefTyped sr' 4 = h2 := by rw [← hsr_def]; rfl
      have hsr'_r5 : aI64VecRefTyped sr' 5 = 1 := by rw [← hsr_def]; rfl
      have hsr'_r6 : aI64VecRefTyped sr' 6 = 1 := by rw [← hsr_def]; rfl
      have hsr'_r7 : aI64VecRefTyped sr' 7 = 3 := by rw [← hsr_def]; rfl
      have hsr'_r8 : aI64VecRefTyped sr' 8 = h1 := by rw [← hsr_def]; rfl
      have hsr'_r9 : aI64VecRefTyped sr' 9 = h2 := by rw [← hsr_def]; rfl
      have hsr'_r10 : aI64VecRefTyped sr' 10 = 5 := by rw [← hsr_def]; rfl
      have hcol_len : aI64VecLenTyped [0, 325, 3, h1, h2, 1, 1, 3, h1, h2, 5, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] = 22 := rfl
      have hcol_r0 : aI64VecRefTyped [0, 325, 3, h1, h2, 1, 1, 3, h1, h2, 5, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 = 0 := rfl
      have hcol_r1 : aI64VecRefTyped [0, 325, 3, h1, h2, 1, 1, 3, h1, h2, 5, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 1 = 325 := rfl
      simp only [hcol_len, hcol_r0, hcol_r1, show (0 : Int) ≥ 0 by omega, show (0 : Int) < 22 by omega,
                 show (1 : Int) ≥ 0 by omega, show (1 : Int) < 22 by omega,
                 show ¬ ((0 : Int) = -2) by omega, decide_true, Bool.and_self, Bool.not_true,
                 Bool.false_eq_true, ↓reduceDIte]
      rw [cbor_checked_sz_scan_sorted_loop_typed]
      simp only [show ¬ ((0 + 1 : Int) ≥ 2) by omega, show ¬ ((2 : Int) ≤ 0) by omega,
                 show ¬ ((325 : Int) ≤ 0) by omega, show 2 + (0 : Int) * 5 = 2 by decide,
                 show (2 + 1 : Int) = 3 by decide, show (2 + 2 : Int) = 4 by decide,
                 show 2 + (0 + 1 : Int) * 5 = 7 by decide, show (7 + 1 : Int) = 8 by decide,
                 show (7 + 2 : Int) = 9 by decide, hsr'_len,
                 show (2 : Int) ≥ 0 by omega, show (2 : Int) < 22 by omega,
                 show (3 : Int) ≥ 0 by omega, show (3 : Int) < 22 by omega,
                 show (4 : Int) ≥ 0 by omega, show (4 : Int) < 22 by omega,
                 show (7 : Int) ≥ 0 by omega, show (7 : Int) < 22 by omega,
                 show (8 : Int) ≥ 0 by omega, show (8 : Int) < 22 by omega,
                 show (9 : Int) ≥ 0 by omega, show (9 : Int) < 22 by omega,
                 hsr'_r2, hsr'_r3, hsr'_r4, hsr'_r7, hsr'_r8, hsr'_r9, hfpeq,
                 decide_true, Bool.and_self, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      have hre : cbor_checked_sz_find_run_end_typed sr' 2 0 1 (2 - 0) (by omega) = 2 := by
        rw [cbor_checked_sz_find_run_end_typed]
        simp only [show ¬ ((2 - 0 : Int) ≤ 0) by omega, show ¬ ((1 : Int) ≥ 2) by omega,
                   show 2 + (0 : Int) * 5 = 2 by decide, show (2 + 1 : Int) = 3 by decide,
                   show (2 + 2 : Int) = 4 by decide, show 2 + (1 : Int) * 5 = 7 by decide,
                   show (7 + 1 : Int) = 8 by decide, show (7 + 2 : Int) = 9 by decide, hsr'_len,
                   show (2 : Int) ≥ 0 by omega, show (2 : Int) < 22 by omega,
                   show (3 : Int) ≥ 0 by omega, show (3 : Int) < 22 by omega,
                   show (4 : Int) ≥ 0 by omega, show (4 : Int) < 22 by omega,
                   show (7 : Int) ≥ 0 by omega, show (7 : Int) < 22 by omega,
                   show (8 : Int) ≥ 0 by omega, show (8 : Int) < 22 by omega,
                   show (9 : Int) ≥ 0 by omega, show (9 : Int) < 22 by omega,
                   hsr'_r2, hsr'_r3, hsr'_r4, hsr'_r7, hsr'_r8, hsr'_r9, hfpeq,
                   decide_true, Bool.and_self, ↓reduceDIte]
        rw [cbor_checked_sz_find_run_end_typed]; simp
      have hcr : cbor_checked_sz_check_run_pairs_typed b sr' 0 1 2 2 325 (by omega) = -8 := by
        rw [cbor_checked_sz_check_run_pairs_typed]
        simp only [show ¬ ((325 : Int) ≤ 0) by omega, show ¬ ((0 + 1 : Int) ≥ 2) by omega,
                   show ¬ ((1 : Int) ≥ 2) by omega, show 2 + (0 : Int) * 5 = 2 by decide,
                   show (2 + 3 : Int) = 5 by decide, show (2 + 4 : Int) = 6 by decide,
                   show 2 + (1 : Int) * 5 = 7 by decide, show (7 + 3 : Int) = 10 by decide, hsr'_len,
                   show (2 : Int) ≥ 0 by omega, show (2 : Int) < 22 by omega,
                   show (5 : Int) ≥ 0 by omega, show (5 : Int) < 22 by omega,
                   show (6 : Int) ≥ 0 by omega, show (6 : Int) < 22 by omega,
                   show (10 : Int) ≥ 0 by omega, show (10 : Int) < 22 by omega,
                   hsr'_r2, hsr'_r5, hsr'_r6, hsr'_r10, decide_true, Bool.and_self,
                   show (1 + 3 : Int) = 4 by decide, show (5 + 3 : Int) = 8 by decide, heq, ↓reduceDIte]
      simp only [show (0 + 1 : Int) = 1 by decide, hre, hcr]; simp
    have hst5 : aI64VecRefTyped (cbor_checked_cbor_val_step_typed b 8 9 1 s4 2 96 true) 0 = -8 := by
      rw [val_step_uint0 (npos := 9) (stk0 := [0, 0, 0, 0, 9, 328, 499, 5, 8, 5, 1, 2, 0, 0, 0, 0, 0, 0])
            (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) (by decide)
            (by decide) (by decide) (by decide) (by omega)]
      have hci : aI64VecRefTyped (cbor_checked_cbor_complete_item_typed b 9 1
                   [0, 0, 0, 0, 9, 328, 499, 5, 8, 5, 1, 2, 0, 0, 0, 0, 0, 0] 2 true 0) 0 = -8 :=
        cbor_complete_item_rejects_signed_zero_conflict b
          [0, 0, 0, 0, 9, 328, 499, 5, 8, 5, 1, 2, 0, 0, 0, 0, 0, 0] 9 1 2 0
          (by omega) (by decide) (by decide) (by decide) (by decide) (by decide) hdup
      have hcl : aI64VecLenTyped (cbor_checked_cbor_complete_item_typed b 9 1
                   [0, 0, 0, 0, 9, 328, 499, 5, 8, 5, 1, 2, 0, 0, 0, 0, 0, 0] 2 true 0) = 18 := by
        rw [complete_item_len]; decide
      unfold cbor_checked_finish_item_step_typed; dsimp only
      rw [get_i64_ib _ 0 (by omega) (by omega), hci]
      simp only [show (-8 : Int) < 0 by omega, ↓reduceDIte]
      exact (put_step4_slot0 _ (-8) 9 _ (96 - 1) (by omega)).2.1
    rw [val_step_error_propagates b s4 8 9 1 2 96 (9 - 1 - 1 - 1 - 1) true (by omega) (by decide) (by rw [hst5]; omega),
        hst5]
    decide
  · -- Positive vector: `a2 81 f90000 00 f98000 00` -> 10
    let b : List Int := [162, 129, 249, 0, 0, 0, 249, 128, 0, 0]
    rw [validate_eq_loop_res b 0 10 2 100 true true (by omega) (by omega) (by decide) (by omega) (by omega) (by omega)]
    simp only [Int.zero_add]
    -- Step 1: pos=0 (`a2` = map(2)) -> sp=1, npos=1
    let s0 : List Int := [0, 0, 0, 0, 0, 336, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    have hs0_eq : cbor_checked_put_i64_typed (aI64VecMakeTyped (6 + 2 * 6) 0) 5 (10 * 8 + 256) = s0 := by decide
    rw [hs0_eq]
    have hst1 : cbor_checked_cbor_val_step_typed b 0 10 0 s0 2 100 true =
        [0, 1, 1, 99, 1, 336, 513, -1, -1, 0, 1, 2, 0, 0, 0, 0, 0, 0] := by
      rw [val_step_push (mt := 5) (lo := 2) (npos := 1) (stk0 := [5, 2, 0, 2, 1, 336, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
            (by omega) (by omega) (by decide) (by omega) (by omega) (by omega) (Or.inr rfl) (by omega)
            (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by omega) (by decide)]
      decide
    rw [@val_loop_next b s0 _ 0 10 0 2 100 10 1 1 99 true (by omega) hst1 (by decide) (by decide) (by decide) (by decide) (by decide)]
    -- Step 2: pos=1 (`81` = array(1)) -> starts key 1 at pos=1, pushes array frame at sp=1, npos=2, sp'=2
    let s1 : List Int := [0, 1, 1, 99, 1, 336, 513, -1, -1, 0, 1, 2, 0, 0, 0, 0, 0, 0]
    have hst2 : cbor_checked_cbor_val_step_typed b 1 10 1 s1 2 99 true =
        [0, 2, 2, 98, 2, 336, 514, -1, -1, 1, 1, 2, 256, -1, -1, 0, 2, 0] := by
      rw [val_step_push (mt := 4) (lo := 1) (npos := 2) (stk0 := [4, 1, 0, 1, 2, 336, 514, -1, -1, 1, 1, 2, 0, 0, 0, 0, 0, 0])
            (by omega) (by omega) (by decide) (by omega) (by omega) (by omega) (Or.inl rfl) (by omega)
            (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by omega) (by decide)]
      decide
    rw [@val_loop_next b s1 _ 1 10 1 2 99 (10 - 1) 2 2 98 true (by omega) hst2 (by decide) (by decide) (by decide) (by decide) (by decide)]
    -- Step 3: pos=2 (`f9 00 00` = +0.0) -> pops array(1) with zf=1, completes key 1 [1..5) with key-zf:=1, npos=5, sp'=1
    let s2 : List Int := [0, 2, 2, 98, 2, 336, 514, -1, -1, 1, 1, 2, 256, -1, -1, 0, 2, 0]
    have hst3 : cbor_checked_cbor_val_step_typed b 2 10 2 s2 2 98 true =
        [0, 5, 1, 97, 5, 336, 595, 1, 5, 1, 1, 2, 256, -1, -1, 0, 2, 0] := by
      rw [val_step_f16 (lo := 0) (npos := 5) (stk0 := [7, 25, 0, 0, 5, 336, 514, -1, -1, 1, 1, 2, 256, -1, -1, 0, 2, 0])
            (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) (by decide)
            (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by omega) (by decide)]
      have hci : cbor_checked_cbor_complete_item_typed b 5 2
                   [7, 25, 0, 0, 5, 336, 514, -1, -1, 1, 1, 2, 256, -1, -1, 0, 2, 0] 2 true
                   (cbor_checked_cbor_head_sz_flag_typed 7 25 0) =
                 [0, 1, 0, 0, 5, 336, 595, 1, 5, 1, 1, 2, 256, -1, -1, 0, 2, 0] := by
        unfold cbor_checked_cbor_complete_item_typed
        simp only [show ¬ ((2 : Int) < 0) by omega, show cbor_checked_cbor_head_sz_flag_typed 7 25 0 = 1 by decide, ↓reduceDIte]
        rw [cbor_checked_cbor_complete_loop_typed]
        rw [dite_eq_right_of_eq_false (eq_false (by decide)),
            dite_eq_left_of_eq_true (eq_true (by decide)),
            dite_eq_left_of_eq_true (eq_true (by decide))]
        rw [cbor_checked_cbor_complete_loop_typed]
        rw [dite_eq_right_of_eq_false (eq_false (by decide)),
            dite_eq_right_of_eq_false (eq_false (by decide)),
            dite_eq_left_of_eq_true (eq_true (by decide)),
            dite_eq_right_of_eq_false (eq_false (by decide))]
        decide
      unfold cbor_checked_finish_item_step_typed; rw [hci]; decide
    rw [@val_loop_next b s2 _ 2 10 2 2 98 (10 - 1 - 1) 5 1 97 true (by omega) hst3 (by decide) (by decide) (by decide) (by decide) (by decide)]
    -- Step 4: pos=5 (`00` = 0) -> completes val 1, npos=6, sp'=1
    let s3 : List Int := [0, 5, 1, 97, 5, 336, 595, 1, 5, 1, 1, 2, 256, -1, -1, 0, 2, 0]
    have hst4 : cbor_checked_cbor_val_step_typed b 5 10 1 s3 2 97 true =
        [0, 6, 1, 96, 6, 336, 337, 1, 5, 1, 1, 2, 256, -1, -1, 0, 2, 0] := by
      rw [val_step_uint0 (npos := 6) (stk0 := [0, 0, 0, 0, 6, 336, 595, 1, 5, 1, 1, 2, 256, -1, -1, 0, 2, 0])
            (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) (by decide)
            (by decide) (by decide) (by decide) (by omega)]
      have hci : cbor_checked_cbor_complete_item_typed b 6 1
                   [0, 0, 0, 0, 6, 336, 595, 1, 5, 1, 1, 2, 256, -1, -1, 0, 2, 0] 2 true 0 =
                 [0, 1, 0, 0, 6, 336, 337, 1, 5, 1, 1, 2, 256, -1, -1, 0, 2, 0] := by
        unfold cbor_checked_cbor_complete_item_typed
        simp only [show ¬ ((1 : Int) < 0) by omega, ↓reduceDIte]
        rw [cbor_checked_cbor_complete_loop_typed]
        rw [dite_eq_right_of_eq_false (eq_false (by decide)),
            dite_eq_right_of_eq_false (eq_false (by decide)),
            dite_eq_right_of_eq_false (eq_false (by decide)),
            dite_eq_left_of_eq_true (eq_true (by decide)),
            dite_eq_right_of_eq_false (eq_false (by decide))]
        decide
      unfold cbor_checked_finish_item_step_typed; rw [hci]; decide
    rw [@val_loop_next b s3 _ 5 10 1 2 97 (10 - 1 - 1 - 1) 6 1 96 true (by omega) hst4 (by decide) (by decide) (by decide) (by decide) (by decide)]
    -- Step 5: pos=6 (`f9 80 00` = -0.0) -> bytewise-lt ok, sets key-zf := 3 (`499`), npos=9, sp'=1
    let s4 : List Int := [0, 6, 1, 96, 6, 336, 337, 1, 5, 1, 1, 2, 256, -1, -1, 0, 2, 0]
    have hblt : cbor_checked_cbor_bytes_lt_p_typed b 1 5 6 9 = true := by
      unfold cbor_checked_cbor_bytes_lt_p_typed
      rw [dite_eq_right_of_eq_false (eq_false (by decide)), cbor_checked_bytes_lt_loop_typed]; decide
    have hst5 : cbor_checked_cbor_val_step_typed b 6 10 1 s4 2 96 true =
        [0, 9, 1, 95, 9, 336, 499, 6, 9, 6, 1, 2, 256, -1, -1, 0, 2, 0] := by
      rw [val_step_f16 (lo := 32768) (npos := 9) (stk0 := [7, 25, 0, 32768, 9, 336, 338, 1, 5, 6, 1, 2, 256, -1, -1, 0, 2, 0])
            (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) (by decide)
            (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by omega) (by decide)]
      have hzf : cbor_checked_cbor_head_sz_flag_typed 7 25 32768 = 2 := by decide
      rw [hzf]
      have hci : cbor_checked_cbor_complete_item_typed b 9 1
                   [7, 25, 0, 32768, 9, 336, 338, 1, 5, 6, 1, 2, 256, -1, -1, 0, 2, 0] 2 true 2 =
                 [0, 1, 0, 32768, 9, 336, 499, 6, 9, 6, 1, 2, 256, -1, -1, 0, 2, 0] := by
        unfold cbor_checked_cbor_complete_item_typed
        simp only [show ¬ ((1 : Int) < 0) by omega, ↓reduceDIte]
        rw [cbor_checked_cbor_complete_loop_typed]
        rw [dite_eq_right_of_eq_false (eq_false (by decide)),
            dite_eq_right_of_eq_false (eq_false (by decide)),
            dite_eq_left_of_eq_true (eq_true (by decide))]
        let stk5 : List Int := [7, 25, 0, 32768, 9, 336, 338, 1, 5, 6, 1, 2, 256, -1, -1, 0, 2, 0]
        dsimp only
        rw [get_i64_ib stk5 (6 + (1 - 1) * 6) (by omega) (by decide),
            get_i64_ib stk5 (6 + (1 - 1) * 6 + 1) (by omega) (by decide),
            get_i64_ib stk5 (6 + (1 - 1) * 6 + 2) (by omega) (by decide),
            get_i64_ib stk5 (6 + (1 - 1) * 6 + 3) (by omega) (by decide)]
        simp only [show aI64VecRefTyped stk5 (6 + (1 - 1) * 6) = 338 by decide,
                   show aI64VecRefTyped stk5 (6 + (1 - 1) * 6 + 1) = 1 by decide,
                   show aI64VecRefTyped stk5 (6 + (1 - 1) * 6 + 2) = 5 by decide,
                   show aI64VecRefTyped stk5 (6 + (1 - 1) * 6 + 3) = 6 by decide, hblt]
        rfl
      unfold cbor_checked_finish_item_step_typed; rw [hci]; decide
    rw [@val_loop_next b s4 _ 6 10 1 2 96 (10 - 1 - 1 - 1 - 1) 9 1 95 true (by omega) hst5 (by decide) (by decide) (by decide) (by decide) (by decide)]
    -- Step 6: pos=9 (`00` = 0) -> closes map, cbor-map-check-sz-dups finds klen 3 != 4 -> returns 332 -> done at npos=10!
    let s5 : List Int := [0, 9, 1, 95, 9, 336, 499, 6, 9, 6, 1, 2, 256, -1, -1, 0, 2, 0]
    have hnodup : cbor_checked_cbor_map_check_sz_dups_typed b 1 9 2 2 336 = 332 := by
      generalize hch1_def : cbor_checked_sz_head_h1_typed 4 1 0 1 = ch1
      generalize hch2_def : cbor_checked_sz_head_h2_typed 4 1 0 1 = ch2
      generalize hhb1_def : cbor_checked_sz_head_h1_typed 7 25 0 0 = hb1
      generalize hhb2_def : cbor_checked_sz_head_h2_typed 7 25 0 0 = hb2
      generalize hha1_def : cbor_checked_sz_mix1_typed (cbor_checked_sz_mix1_typed ch1 hb1) 4099 = ha1
      generalize hha2_def : cbor_checked_sz_mix2_typed (cbor_checked_sz_mix2_typed ch2 hb2) 4099 = ha2
      have hharr : cbor_checked_cbor_sz_hash_item_typed b 1 9 2 336 (aI64VecMakeTyped 30 0) =
          [5, ha1, ha2, 0, 2, 334, 2, 1, ch1, ch2,
           0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] := by
        unfold cbor_checked_cbor_sz_hash_item_typed
        simp only [show ¬ ((336 : Int) ≤ 0) by omega, ↓reduceDIte]
        rw [dite_eq_right_of_eq_false (eq_false (by decide)), cbor_checked_sz_hash_loop_typed]
        simp only [show ¬ ((336 : Int) ≤ 0) by omega, show ¬ ((9 - 1 : Int) ≤ 0) by omega,
                   show ¬ ((0 : Int) > 0) by omega, show (2 + 1 : Int) = 3 by decide,
                   Bool.false_eq_true, ↓reduceDIte]
        have hs1 : cbor_checked_sz_hash_step_typed b 1 9 0 3 (336 - 1)
              (cbor_checked_put_i64_typed (aI64VecMakeTyped 30 0) 5 336) =
            [2, 0, 0, 1, 0, 336, 2, 1, ch1, ch2,
             0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] := by
          unfold cbor_checked_sz_hash_step_typed
          simp only [show ¬ ((336 - 1 : Int) < 0) by omega, show ¬ ((0 : Int) < 0) by omega,
                     show ¬ ((1 : Int) < 0) by omega, show ¬ ((1 : Int) ≥ 9) by omega,
                     show ¬ ((1 : Int) ≥ aU8VecLenTyped b) by decide,
                     show aU8VecRefTyped b 1 = 129 by decide,
                     show (129 : Int).fdiv 32 = 4 by decide, show (129 : Int).fmod 32 = 1 by decide,
                     show cbor_checked_cbor_canon_head_width_typed 1 = 1 by decide,
                     show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((9 - 1 : Int) < 1) by omega,
                     show ¬ ((1 : Int) = 27) by omega, show (1 : Int) ≤ 23 by omega,
                     show ¬ ((4 : Int) = 7) by omega, show ¬ ((4 : Int) = 0) by omega,
                     show ¬ ((4 : Int) = 1) by omega, show ¬ ((4 : Int) = 2) by omega,
                     show ¬ ((4 : Int) = 3) by omega, show ¬ ((0 : Int) > 0) by omega,
                     show ¬ ((1 : Int) > 9 - (1 + 1)) by omega, show ¬ ((1 : Int) = 0) by omega,
                     show ¬ ((0 : Int) ≥ 3) by omega,
                     decide_true, decide_false, Bool.or_self, Bool.and_false, Bool.false_and,
                     Bool.false_eq_true, ↓reduceDIte, hch1_def, hch2_def]
          simp [cbor_checked_sz_hash_push_typed, cbor_checked_put_i64_typed, aI64VecMakeTyped, aI64VecLenTyped, aI64VecSetTyped]
        rw [hs1]
        generalize hp1_def : ([2, 0, 0, 1, 0, 336, 2, 1, ch1, ch2,
                              0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] : List Int) = p1
        have hp1_len : aI64VecLenTyped p1 = 30 := by rw [← hp1_def]; rfl
        have hp1_r0 : aI64VecRefTyped p1 0 = 2 := by rw [← hp1_def]; rfl
        have hp1_r3 : aI64VecRefTyped p1 3 = 1 := by rw [← hp1_def]; rfl
        have hp1_r5 : aI64VecRefTyped p1 5 = 336 := by rw [← hp1_def]; rfl
        simp only [hp1_len, hp1_r0, hp1_r3, hp1_r5, show (0 : Int) ≥ 0 by omega, show (0 : Int) < 30 by omega,
                   show (3 : Int) ≥ 0 by omega, show (3 : Int) < 30 by omega,
                   show (5 : Int) ≥ 0 by omega, show (5 : Int) < 30 by omega,
                   show ¬ ((336 : Int) < 336 - 1) by omega, show (336 - 1 : Int) = 335 by decide,
                   show ¬ ((336 : Int) < 335) by omega,
                   show ¬ ((2 : Int) < 0) by omega, show ¬ ((1 : Int) ≤ 0) by omega,
                   show (0 + 1 : Int) = 1 by decide,
                   decide_true, decide_false, Bool.and_self, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
        rw [cbor_checked_sz_hash_loop_typed]
        simp only [show ¬ ((335 : Int) ≤ 0) by omega, show ¬ ((9 - 1 - 1 : Int) ≤ 0) by omega,
                   show (1 : Int) > 0 by omega, show (2 : Int) < 9 by omega,
                   show cbor_checked_get_u8_typed b 2 = 249 by decide, show ¬ ((249 : Int) < 56) by omega,
                   Bool.false_eq_true, ↓reduceDIte]
        have hs2 : cbor_checked_sz_hash_step_typed b 2 9 1 3 (335 - 1) p1 =
            [5, ha1, ha2, 0, 0, 336, 2, 1, ch1, ch2,
             0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] := by
          unfold cbor_checked_sz_hash_step_typed
          simp only [show ¬ ((335 - 1 : Int) < 0) by omega, show ¬ ((1 : Int) < 0) by omega,
                     show ¬ ((2 : Int) < 0) by omega, show ¬ ((2 : Int) ≥ 9) by omega,
                     show ¬ ((2 : Int) ≥ aU8VecLenTyped b) by decide,
                     show aU8VecRefTyped b 2 = 249 by decide,
                     show (249 : Int).fdiv 32 = 7 by decide, show (249 : Int).fmod 32 = 25 by decide,
                     show cbor_checked_cbor_canon_head_width_typed 25 = 3 by decide,
                     show ¬ ((3 : Int) ≤ 0) by omega, show ¬ ((9 - 2 : Int) < 3) by omega,
                     show ¬ ((25 : Int) = 27) by omega, show ¬ ((25 : Int) ≤ 23) by omega,
                     show cbor_checked_cbor_canon_lo_typed b 2 25 = 0 by decide,
                     show ¬ ((0 : Int) = 32768) by omega,
                     decide_true, decide_false, Bool.or_false, Bool.false_or, Bool.or_true, Bool.and_false,
                     Bool.false_eq_true, ↓reduceDIte, hhb1_def, hhb2_def]
          rw [cbor_checked_sz_hash_complete_typed]
          simp only [show ¬ ((1 : Int) ≤ 0) by omega, show 6 + (1 - 1 : Int) * 6 = 6 by decide,
                     show (6 + 1 : Int) = 7 by decide, show (6 + 2 : Int) = 8 by decide,
                     show (6 + 3 : Int) = 9 by decide, ↓reduceDIte]
          rw [get_i64_ib p1 6 (by omega) (by rw [hp1_len]; omega),
              get_i64_ib p1 7 (by omega) (by rw [hp1_len]; omega),
              get_i64_ib p1 8 (by omega) (by rw [hp1_len]; omega),
              get_i64_ib p1 9 (by omega) (by rw [hp1_len]; omega)]
          have hp1_r6 : aI64VecRefTyped p1 6 = 2 := by rw [← hp1_def]; rfl
          have hp1_r7 : aI64VecRefTyped p1 7 = 1 := by rw [← hp1_def]; rfl
          have hp1_r8 : aI64VecRefTyped p1 8 = ch1 := by rw [← hp1_def]; rfl
          have hp1_r9 : aI64VecRefTyped p1 9 = ch2 := by rw [← hp1_def]; rfl
          rw [hp1_r6, hp1_r7, hp1_r8, hp1_r9]
          simp only [show ¬ ((2 : Int) = 1) by omega, show (1 : Int) ≤ 1 by omega, ↓reduceDIte, hha1_def, hha2_def]
          rw [cbor_checked_sz_hash_complete_typed]
          simp only [show (1 - 1 : Int) ≤ 0 by omega, ↓reduceDIte]
          have hl0 : aI64VecLenTyped (cbor_checked_put_i64_typed p1 0 (2 + 3)) = 30 := by rw [cbor_put_i64_len, hp1_len]
          have hl1 : aI64VecLenTyped (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed p1 0 (2 + 3)) 1 ha1) = 30 := by rw [cbor_put_i64_len, hl0]
          have hl2 : aI64VecLenTyped (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed p1 0 (2 + 3)) 1 ha1) 2 ha2) = 30 := by rw [cbor_put_i64_len, hl1]
          rw [cbor_put_i64_eq _ 3 0 (by omega) (by rw [hl2]; omega),
              cbor_put_i64_eq _ 2 ha2 (by omega) (by rw [hl1]; omega),
              cbor_put_i64_eq _ 1 ha1 (by omega) (by rw [hl0]; omega),
              cbor_put_i64_eq p1 0 (2 + 3) (by omega) (by rw [hp1_len]; omega),
              ← hp1_def]
          rfl
        rw [hs2]
        generalize hp2_def : ([5, ha1, ha2, 0, 0, 336, 2, 1, ch1, ch2,
                              0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] : List Int) = p2
        have hp2_len : aI64VecLenTyped p2 = 30 := by rw [← hp2_def]; rfl
        have hp2_r0 : aI64VecRefTyped p2 0 = 5 := by rw [← hp2_def]; rfl
        have hp2_r3 : aI64VecRefTyped p2 3 = 0 := by rw [← hp2_def]; rfl
        have hp2_r5 : aI64VecRefTyped p2 5 = 336 := by rw [← hp2_def]; rfl
        simp only [hp2_len, hp2_r0, hp2_r3, hp2_r5, show (0 : Int) ≥ 0 by omega, show (0 : Int) < 30 by omega,
                   show (3 : Int) ≥ 0 by omega, show (3 : Int) < 30 by omega,
                   show (5 : Int) ≥ 0 by omega, show (5 : Int) < 30 by omega,
                   show ¬ ((336 : Int) < 335 - 1) by omega, show (335 - 1 : Int) = 334 by decide,
                   show (0 : Int) ≤ 0 by omega, show (1 + 1 : Int) = 2 by decide,
                   decide_true, Bool.and_self, Bool.or_true, ↓reduceDIte]
        rw [← hp2_def]; simp [cbor_checked_put_i64_typed, aI64VecLenTyped, aI64VecSetTyped]
      have hcol : cbor_checked_sz_collect_map_keys_typed b 1 9 2 2 false 336 =
          [0, 332, 4, ha1, ha2, 1, 2, 3, hb1, hb2, 6, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] := by
        unfold cbor_checked_sz_collect_map_keys_typed
        simp only [show ¬ ((336 : Int) ≤ 0) by omega, show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((2 : Int) < 0) by omega,
                   show ¬ ((2 : Int) > 128) by omega, show ¬ ((1 : Int) < 0) by omega,
                   show ¬ ((9 : Int) > aU8VecLenTyped b) by decide, show ¬ ((1 : Int) ≥ 9) by omega,
                   show 6 + (2 + 2 : Int) * 6 = 30 by decide, show 2 + (2 : Int) * 10 = 22 by decide,
                   show (30 : Int) ≥ 18 by omega, show (30 : Int) ≤ 810 by omega,
                   show (22 : Int) ≥ 12 by omega, show (22 : Int) ≤ 4194304 by omega,
                   decide_true, decide_false, Bool.or_self, Bool.and_self, Bool.false_eq_true, ↓reduceDIte]
        rw [cbor_checked_sz_collect_map_keys_loop_typed]
        simp only [show ¬ ((0 : Int) ≥ 2) by omega, show ¬ ((336 : Int) ≤ 0) by omega,
                   show ¬ ((2 : Int) ≤ 0) by omega, ↓reduceDIte, hharr]
        let hs1 := [5, ha1, ha2, 0, 2, 334, 2, 1, ch1, ch2,
                    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        have hs1_len : aI64VecLenTyped hs1 = 30 := rfl
        have hs1_r0 : aI64VecRefTyped hs1 0 = 5 := rfl
        have hs1_r1 : aI64VecRefTyped hs1 1 = ha1 := rfl
        have hs1_r2 : aI64VecRefTyped hs1 2 = ha2 := rfl
        have hs1_r4 : aI64VecRefTyped hs1 4 = 2 := rfl
        have hs1_r5 : aI64VecRefTyped hs1 5 = 334 := rfl
        rw [get_i64_ib hs1 0 (by omega) (by rw [hs1_len]; omega),
            get_i64_ib hs1 1 (by omega) (by rw [hs1_len]; omega),
            get_i64_ib hs1 2 (by omega) (by rw [hs1_len]; omega),
            get_i64_ib hs1 4 (by omega) (by rw [hs1_len]; omega),
            get_i64_ib hs1 5 (by omega) (by rw [hs1_len]; omega),
            hs1_r0, hs1_r1, hs1_r2, hs1_r4, hs1_r5]
        have hsk2 := @skip_canon_bud_one b hs1 5 9 334 6 (by omega) (by omega) (by omega) (by omega) (by decide) (by decide) (by omega) (by decide)
        let hs1b := cbor_checked_cbor_skip_canon_bud_typed b 5 9 334 hs1
        have hlen1b : aI64VecLenTyped hs1b = 30 := by
          dsimp only [hs1b]; rw [hsk2, cbor_put_i64_len, cbor_put_i64_len, hs1_len]
        have hhs1b_0 : aI64VecRefTyped hs1b 0 = 6 := by
          dsimp only [hs1b]; rw [hsk2, cbor_put_i64_eq _ 1 (334 - 1) (by omega) (by rw [cbor_put_i64_len, hs1_len]; omega),
            i64Ref_set_ne _ 1 0 _ (by omega) (by omega) (by omega),
            cbor_put_i64_eq _ 0 6 (by omega) (by rw [hs1_len]; omega),
            i64Ref_set_same _ 0 6 (by omega) (by rw [hs1_len]; omega)]
        have hhs1b_1 : aI64VecRefTyped hs1b 1 = 333 := by
          dsimp only [hs1b]; rw [hsk2, cbor_put_i64_eq _ 1 (334 - 1) (by omega) (by rw [cbor_put_i64_len, hs1_len]; omega),
            i64Ref_set_same _ 1 (334 - 1) (by omega) (by rw [cbor_put_i64_len, hs1_len]; omega)]; decide
        simp only [show ¬ ((5 : Int) = -2) by omega, show ¬ ((5 : Int) ≤ 1) by omega,
                   show ¬ ((5 : Int) > 9) by omega, show ¬ ((0 + 1 : Int) = 2) by omega,
                   Bool.not_false, Bool.true_and, decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
        rw [get_i64_ib hs1b 0 (by omega) (by rw [hlen1b]; omega),
            get_i64_ib hs1b 1 (by omega) (by rw [hlen1b]; omega), hhs1b_0, hhs1b_1]
        simp only [show ¬ ((6 : Int) = -2) by omega, show ¬ ((6 : Int) ≤ 5) by omega,
                   show ¬ ((6 : Int) > 9) by omega, decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
        rw [cbor_checked_sz_collect_map_keys_loop_typed]
        simp only [show ¬ ((0 + 1 : Int) ≥ 2) by omega, show ¬ ((333 : Int) ≤ 0) by omega,
                   show ¬ ((2 - 1 : Int) ≤ 0) by omega, ↓reduceDIte]
        have hst_p2 : cbor_checked_sz_hash_step_typed b 6 9 0 (2 + 1) (333 - 1)
              (cbor_checked_put_i64_typed hs1b 5 333) =
            cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed (cbor_checked_put_i64_typed hs1b 5 333) 0 (6 + 3)) 1 hb1) 2 hb2) 3 0 := by
          unfold cbor_checked_sz_hash_step_typed
          simp only [show ¬ ((333 - 1 : Int) < 0) by omega, show ¬ ((0 : Int) < 0) by omega, show ¬ ((6 : Int) < 0) by omega,
                     show ¬ ((6 : Int) ≥ 9) by omega, show ¬ ((6 : Int) ≥ aU8VecLenTyped b) by decide,
                     show aU8VecRefTyped b 6 = 249 by decide, show (249 : Int).fdiv 32 = 7 by decide,
                     show (249 : Int).fmod 32 = 25 by decide, show cbor_checked_cbor_canon_head_width_typed 25 = 3 by decide,
                     show ¬ ((3 : Int) ≤ 0) by omega, show ¬ ((9 - 6 : Int) < 3) by omega,
                     show ¬ ((25 : Int) = 27) by omega, show ¬ ((25 : Int) ≤ 23) by omega,
                     show cbor_checked_cbor_canon_lo_typed b 6 25 = 32768 by decide,
                     decide_true, decide_false, Bool.or_false, Bool.false_or, Bool.or_true,
                     Bool.and_self, ↓reduceDIte, hhb1_def, hhb2_def]
          rw [cbor_checked_sz_hash_complete_typed]
          simp only [show (0 : Int) ≤ 0 by omega, Bool.false_eq_true, ↓reduceDIte]
        have hh2 := @sz_hash_f16_loop b hs1b 6 9 2 333 hb1 hb2 (by omega) (by omega) (by decide) (by omega)
                      (by omega) (by rw [hlen1b]; omega) hst_p2
        dsimp only at hh2
        let hs2 := cbor_checked_cbor_sz_hash_item_typed b 6 9 2 333 hs1b
        have hlen2 : aI64VecLenTyped hs2 = 30 := by rw [hh2.1, hlen1b]
        rw [get_i64_ib hs2 0 (by omega) (by rw [hlen2]; omega),
            get_i64_ib hs2 1 (by omega) (by rw [hlen2]; omega),
            get_i64_ib hs2 2 (by omega) (by rw [hlen2]; omega),
            get_i64_ib hs2 4 (by omega) (by rw [hlen2]; omega),
            get_i64_ib hs2 5 (by omega) (by rw [hlen2]; omega),
            hh2.2.1, hh2.2.2.1, hh2.2.2.2.1, hh2.2.2.2.2.1, hh2.2.2.2.2.2]
        simp only [show (6 + 3 : Int) = 9 by decide, show (333 - 1 : Int) = 332 by decide,
                   show ¬ ((9 : Int) = -2) by omega, show ¬ ((9 : Int) ≤ 6) by omega,
                   show ¬ ((9 : Int) > 9) by omega, show (0 + 1 + 1 : Int) = 2 by decide,
                   Bool.not_false, Bool.true_and, decide_true, Bool.not_true, decide_false,
                   Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
        have hpr1 : cbor_checked_put_rec5_typed (aI64VecMakeTyped 22 0) (2 + 0 * 5) (5 - 1) ha1 ha2 1 2 =
            [0, 0, 4, ha1, ha2, 1, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] := by
          simp [cbor_checked_put_rec5_typed, cbor_checked_put_i64_typed, aI64VecMakeTyped, aI64VecLenTyped, aI64VecSetTyped]
        have hpr2 : cbor_checked_put_rec5_typed [0, 0, 4, ha1, ha2, 1, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
            (2 + (0 + 1) * 5) (9 - 6) hb1 hb2 6 1 =
            [0, 0, 4, ha1, ha2, 1, 2, 3, hb1, hb2, 6, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] := by
          simp [cbor_checked_put_rec5_typed, cbor_checked_put_i64_typed, aI64VecLenTyped, aI64VecSetTyped]
        rw [hpr1, hpr2]
        simp [cbor_checked_put_i64_typed, aI64VecLenTyped, aI64VecSetTyped]
      have hsort : cbor_checked_sz_sort_recs_typed
            [0, 332, 4, ha1, ha2, 1, 2, 3, hb1, hb2, 6, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 2 =
          [0, 332, 3, hb1, hb2, 6, 1, 4, ha1, ha2, 1, 2, 3, hb1, hb2, 6, 1, 4, ha1, ha2, 1, 2] :=
        sz_sort_recs_two_gt 0 332 4 ha1 ha2 1 2 3 hb1 hb2 6 1 (by omega)
      have hfpne : cbor_checked_sz_fp_eq_p_typed 3 hb1 hb2 4 ha1 ha2 = false := by
        unfold cbor_checked_sz_fp_eq_p_typed; simp
      unfold cbor_checked_cbor_map_check_sz_dups_typed
      simp only [show ¬ ((336 : Int) ≤ 0) by omega, show ¬ ((1 : Int) < 0) by omega,
                 show ¬ ((9 : Int) < 1) by omega, show ¬ ((9 : Int) > aU8VecLenTyped b) by decide,
                 show ¬ ((2 : Int) < 0) by omega, show ¬ ((1 : Int) = 9) by omega,
                 show ¬ ((2 : Int) ≤ 1) by omega, hcol, hsort,
                 decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
      generalize hsr_def : ([0, 332, 3, hb1, hb2, 6, 1, 4, ha1, ha2, 1, 2, 3, hb1, hb2, 6, 1, 4, ha1, ha2, 1, 2] : List Int) = sr'
      have hsr'_len : aI64VecLenTyped sr' = 22 := by rw [← hsr_def]; rfl
      have hsr'_r2 : aI64VecRefTyped sr' 2 = 3 := by rw [← hsr_def]; rfl
      have hsr'_r3 : aI64VecRefTyped sr' 3 = hb1 := by rw [← hsr_def]; rfl
      have hsr'_r4 : aI64VecRefTyped sr' 4 = hb2 := by rw [← hsr_def]; rfl
      have hsr'_r7 : aI64VecRefTyped sr' 7 = 4 := by rw [← hsr_def]; rfl
      have hsr'_r8 : aI64VecRefTyped sr' 8 = ha1 := by rw [← hsr_def]; rfl
      have hsr'_r9 : aI64VecRefTyped sr' 9 = ha2 := by rw [← hsr_def]; rfl
      have hcol_len : aI64VecLenTyped [0, 332, 4, ha1, ha2, 1, 2, 3, hb1, hb2, 6, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] = 22 := rfl
      have hcol_r0 : aI64VecRefTyped [0, 332, 4, ha1, ha2, 1, 2, 3, hb1, hb2, 6, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 = 0 := rfl
      have hcol_r1 : aI64VecRefTyped [0, 332, 4, ha1, ha2, 1, 2, 3, hb1, hb2, 6, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 1 = 332 := rfl
      simp only [hcol_len, hcol_r0, hcol_r1, show (0 : Int) ≥ 0 by omega, show (0 : Int) < 22 by omega,
                 show (1 : Int) ≥ 0 by omega, show (1 : Int) < 22 by omega,
                 show ¬ ((0 : Int) = -2) by omega, decide_true, Bool.and_self, Bool.not_true,
                 Bool.false_eq_true, ↓reduceDIte]
      rw [cbor_checked_sz_scan_sorted_loop_typed]
      simp only [show ¬ ((0 + 1 : Int) ≥ 2) by omega, show ¬ ((2 : Int) ≤ 0) by omega,
                 show ¬ ((332 : Int) ≤ 0) by omega,
                 show 2 + (0 : Int) * 5 = 2 by decide, show (2 + 1 : Int) = 3 by decide,
                 show (2 + 2 : Int) = 4 by decide, show 2 + (0 + 1 : Int) * 5 = 7 by decide,
                 show (7 + 1 : Int) = 8 by decide, show (7 + 2 : Int) = 9 by decide, hsr'_len,
                 show (2 : Int) ≥ 0 by omega, show (2 : Int) < 22 by omega,
                 show (3 : Int) ≥ 0 by omega, show (3 : Int) < 22 by omega,
                 show (4 : Int) ≥ 0 by omega, show (4 : Int) < 22 by omega,
                 show (7 : Int) ≥ 0 by omega, show (7 : Int) < 22 by omega,
                 show (8 : Int) ≥ 0 by omega, show (8 : Int) < 22 by omega,
                 show (9 : Int) ≥ 0 by omega, show (9 : Int) < 22 by omega,
                 hsr'_r2, hsr'_r3, hsr'_r4, hsr'_r7, hsr'_r8, hsr'_r9, hfpne,
                 decide_true, Bool.and_self, Bool.not_false, ↓reduceDIte]
      rw [cbor_checked_sz_scan_sorted_loop_typed]; simp
    have hst6 : cbor_checked_cbor_val_step_typed b 9 10 1 s5 2 95 true =
        [1, 10, 0, 94, 10, 332, 499, 6, 9, 6, 1, 2, 256, -1, -1, 0, 2, 0] := by
      rw [val_step_uint0 (npos := 10) (stk0 := [0, 0, 0, 0, 10, 336, 499, 6, 9, 6, 1, 2, 256, -1, -1, 0, 2, 0])
            (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) (by decide)
            (by decide) (by decide) (by decide) (by omega)]
      have hci : cbor_checked_cbor_complete_item_typed b 10 1
                   [0, 0, 0, 0, 10, 336, 499, 6, 9, 6, 1, 2, 256, -1, -1, 0, 2, 0] 2 true 0 =
                 [1, 0, 0, 0, 10, 332, 499, 6, 9, 6, 1, 2, 256, -1, -1, 0, 2, 0] := by
        unfold cbor_checked_cbor_complete_item_typed
        simp only [show ¬ ((1 : Int) < 0) by omega, ↓reduceDIte]
        rw [cbor_checked_cbor_complete_loop_typed]
        rw [dite_eq_right_of_eq_false (eq_false (by decide)),
            dite_eq_right_of_eq_false (eq_false (by decide)),
            dite_eq_right_of_eq_false (eq_false (by decide)),
            dite_eq_left_of_eq_true (eq_true (by decide)),
            dite_eq_left_of_eq_true (eq_true (by decide))]
        let stk6 : List Int := [0, 0, 0, 0, 10, 336, 499, 6, 9, 6, 1, 2, 256, -1, -1, 0, 2, 0]
        dsimp only
        rw [get_i64_ib stk6 (6 + (1 - 1) * 6) (by omega) (by decide),
            get_i64_ib stk6 (6 + (1 - 1) * 6 + 1) (by omega) (by decide),
            get_i64_ib stk6 (6 + (1 - 1) * 6 + 2) (by omega) (by decide),
            get_i64_ib stk6 (6 + (1 - 1) * 6 + 4) (by omega) (by decide),
            get_i64_ib stk6 (6 + (1 - 1) * 6 + 5) (by omega) (by decide),
            get_i64_ib stk6 5 (by omega) (by decide)]
        simp only [show aI64VecRefTyped stk6 (6 + (1 - 1) * 6) = 499 by decide,
                   show aI64VecRefTyped stk6 (6 + (1 - 1) * 6 + 1) = 6 by decide,
                   show aI64VecRefTyped stk6 (6 + (1 - 1) * 6 + 2) = 9 by decide,
                   show aI64VecRefTyped stk6 (6 + (1 - 1) * 6 + 4) = 1 by decide,
                   show aI64VecRefTyped stk6 (6 + (1 - 1) * 6 + 5) = 2 by decide,
                   show aI64VecRefTyped stk6 5 = 336 by decide,
                   show ((499 : Int).fdiv 64).fmod 4 = 3 by decide,
                   show (6 : Int) > 1 by omega, hnodup,
                   show ¬ ((332 : Int) < 0) by omega, decide_true, Bool.and_self, ↓reduceDIte]
        rw [cbor_checked_cbor_complete_loop_typed]
        rw [dite_eq_left_of_eq_true (eq_true (by decide))]
        decide
      unfold cbor_checked_finish_item_step_typed; rw [hci]; decide
    rw [val_step_done_returns b s5 9 10 1 2 95 (10 - 1 - 1 - 1 - 1 - 1) true (by omega) (by decide) (by rw [hst6]; decide),
        hst6]
    decide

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
