/-
  Asn1CheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 sorryAx)
  formal proofs for `lib/asn1_checked.aln` (ITU-T X.690 ASN.1 DER wire validator,
  RFC 3629 UTF-8 / calendar / OID / BIT STRING / minimal INTEGER validators,
  iterative bounded-stack TLV container traversal with SET OF ordering, and
  canonical checked DER encoders), extracted directly into `Asn1CheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import Asn1CheckedExtracted

namespace Asn1CheckedProof
open AlienPrelude Asn1CheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Shared Byte-Buffer, Stack-Vector & Arithmetic Helpers -/

private theorem u8Wrap_of_range {b : Int} (h0 : 0 ≤ b) (h1 : b ≤ 255) : aU8Wrap b = b := by
  unfold aU8Wrap; have : b % 256 = b := Int.emod_eq_of_lt h0 (by omega); omega

private theorem u8Len_nonneg (xs : List Int) : 0 ≤ aU8VecLenTyped xs := by
  unfold aU8VecLenTyped; exact Int.natCast_nonneg _

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem u8Len_make (n v : Int) (hn : 0 ≤ n) :
    aU8VecLenTyped (aU8VecMakeTyped n v) = n := by
  unfold aU8VecLenTyped aU8VecMakeTyped
  simp only [show ¬ (n < 0) by omega, ↓reduceIte, List.length_replicate, Int.ofNat_eq_natCast]; omega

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

private theorem i64Len_nonneg (xs : List Int) : 0 ≤ aI64VecLenTyped xs := by
  unfold aI64VecLenTyped; exact Int.natCast_nonneg _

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

private theorem not_bang_eq_true {b : Bool} (h : ¬ (!b) = true) : b = true := by
  cases b with | true => rfl | false => exact False.elim (h rfl)

private theorem check_span_iff (n pos k : Int) :
    asn1_checked_check_span_typed n pos k = true ↔
      0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ k ∧ k ≤ n - pos := by
  unfold asn1_checked_check_span_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  constructor <;> intro h <;> omega

private theorem get_u8_eq (xs : List Int) (i : Int) (h0 : 0 ≤ i) (h1 : i < aU8VecLenTyped xs) :
    asn1_checked_get_u8_typed xs i = aU8VecRefTyped xs i := by
  unfold asn1_checked_get_u8_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem get_u8_bounds (xs : List Int) (i : Int) :
    0 ≤ asn1_checked_get_u8_typed xs i ∧ asn1_checked_get_u8_typed xs i ≤ 255 := by
  unfold asn1_checked_get_u8_typed; split
  · exact u8Ref_bounds xs i
  · omega

private theorem put_u8_eq (xs : List Int) (wp b : Int) (h0 : 0 ≤ wp)
    (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    asn1_checked_put_u8_typed xs wp b = aU8VecSetTyped xs wp b := by
  unfold asn1_checked_put_u8_typed
  simp only [show ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped xs))) && (decide (b ≥ 0))) &&
                   (decide (b ≤ 255))) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
             ↓reduceDIte]

private theorem put_u8_len (xs : List Int) (wp b : Int) :
    aU8VecLenTyped (asn1_checked_put_u8_typed xs wp b) = aU8VecLenTyped xs := by
  unfold asn1_checked_put_u8_typed; split
  · exact u8Len_set xs wp b
  · rfl

private theorem st_get_eq (st : List Int) (i : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped st) :
    asn1_checked_st_get_typed st i = aI64VecRefTyped st i := by
  unfold asn1_checked_st_get_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped st))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem st_set_eq (st : List Int) (i v : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped st) :
    asn1_checked_st_set_typed st i v = aI64VecSetTyped st i v := by
  unfold asn1_checked_st_set_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped st))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem st_set_len (st : List Int) (i v : Int) :
    aI64VecLenTyped (asn1_checked_st_set_typed st i v) = aI64VecLenTyped st := by
  unfold asn1_checked_st_set_typed; split
  · exact i64Len_set st i v
  · rfl

private theorem st_ret_len (st : List Int) (r : Int) :
    aI64VecLenTyped (asn1_checked_st_ret_typed st r) = aI64VecLenTyped st := by
  unfold asn1_checked_st_ret_typed; split
  · exact st_set_len st 0 r
  · rfl

private theorem st_ret_get0 (st : List Int) (r : Int) (hlen : 0 < aI64VecLenTyped st) :
    asn1_checked_st_get_typed (asn1_checked_st_ret_typed st r) 0 = r := by
  unfold asn1_checked_st_ret_typed
  simp only [show aI64VecLenTyped st > 0 by omega, ↓reduceDIte]
  rw [st_set_eq st 0 r (by omega) hlen,
      st_get_eq _ 0 (by omega) (by rw [i64Len_set]; omega),
      i64Ref_set_same st 0 r (by omega) hlen]

private theorem st_cont_len (st : List Int) (npos ndepth nrem : Int) :
    aI64VecLenTyped (asn1_checked_st_cont_typed st npos ndepth nrem) = aI64VecLenTyped st := by
  unfold asn1_checked_st_cont_typed; dsimp only
  rw [st_set_len, st_set_len, st_set_len, st_set_len]

private theorem push_frame_len (st : List Int) (d fend is_set ps pe : Int) :
    aI64VecLenTyped (asn1_checked_push_frame_typed st d fend is_set ps pe) = aI64VecLenTyped st := by
  unfold asn1_checked_push_frame_typed; dsimp only
  rw [st_set_len, st_set_len, st_set_len, st_set_len]

private theorem set_record_elem_len (st : List Int) (base pos eend : Int) :
    aI64VecLenTyped (asn1_checked_set_record_elem_typed st base pos eend) = aI64VecLenTyped st := by
  unfold asn1_checked_set_record_elem_typed; split
  · rw [st_set_len, st_set_len]
  · rfl

private theorem push_child_frame_len (st : List Int) (d eend : Int) (ss : Bool) (cls tag : Int) :
    aI64VecLenTyped (asn1_checked_push_child_frame_typed st d eend ss cls tag) = aI64VecLenTyped st := by
  unfold asn1_checked_push_child_frame_typed; exact push_frame_len _ _ _ _ _ _

/-! ## Section 1: Independent Textbook ITU-T X.690 DER & RFC 3629 Specifications -/

/-- Independent textbook ITU-T X.680 Table 1 / X.690 §10.2 universal tag P/C classification
    (strict DER X.509 profile: universal tags `1..30` excluding reserved `15`; tags `0` and `> 30` fail closed). -/
def x690UniversalPcOkSpec (cls tag : Int) (pc : Bool) : Prop :=
  if cls ≠ 0 then True
  else if tag = 8 ∨ tag = 11 ∨ tag = 16 ∨ tag = 17 ∨ tag = 29 then pc = true
  else if (1 ≤ tag ∧ tag ≤ 7) ∨ tag = 9 ∨ tag = 10 ∨
          (12 ≤ tag ∧ tag ≤ 14) ∨ (18 ≤ tag ∧ tag ≤ 28) ∨ tag = 30 then pc = false
  else False

/-- Independent textbook 2-digit ASCII decimal parser: returns `10*(b0 - 48) + (b1 - 48)`
    iff both bytes are ASCII decimal digits `'0'..'9'` (`48..57`), else `-1`. -/
def parse2dSpec (buf : List Int) (pos : Int) : Int :=
  let b0 := asn1_checked_get_u8_typed buf pos
  let b1 := asn1_checked_get_u8_typed buf (pos + 1)
  if (48 ≤ b0 ∧ b0 ≤ 57) ∧ (48 ≤ b1 ∧ b1 ≤ 57) then
    10 * (b0 - 48) + (b1 - 48)
  else -1

/-- Independent ITU-T X.690 DER minimal definite length byte width (`1..5`), or `0` outside `0..2^31-1`. -/
def x690LenSizeSpec (n : Int) : Int :=
  if n < 0 ∨ n > 2147483647 then 0
  else if n < 128 then 1
  else if n < 256 then 2
  else if n < 65536 then 3
  else if n < 16777216 then 4
  else 5

/-- Independent Gregorian leap-year rule. -/
def x690GregorianLeap (year : Int) : Prop :=
  (year % 4 = 0 ∧ year % 100 ≠ 0) ∨ year % 400 = 0

/-- Independent Gregorian calendar month length (`0` for invalid months outside `1..12`). -/
def x690DaysInMonth (year month : Int) : Int :=
  if month = 1 ∨ month = 3 ∨ month = 5 ∨ month = 7 ∨ month = 8 ∨ month = 10 ∨ month = 12 then 31
  else if month = 4 ∨ month = 6 ∨ month = 9 ∨ month = 11 then 30
  else if month = 2 then
    if (year % 4 = 0 ∧ year % 100 ≠ 0) ∨ year % 400 = 0 then 29 else 28
  else 0

/-- Independent ITU-T X.680 Table 10 PrintableString character set. -/
def x690PrintableCharSpec (b : Int) : Prop :=
  (65 ≤ b ∧ b ≤ 90) ∨ (97 ≤ b ∧ b ≤ 122) ∨ (48 ≤ b ∧ b ≤ 57) ∨
  b = 32 ∨ b = 39 ∨ b = 40 ∨ b = 41 ∨ b = 43 ∨ b = 44 ∨
  b = 45 ∨ b = 46 ∨ b = 47 ∨ b = 58 ∨ b = 61 ∨ b = 63

/-- Independent textbook RFC 3629 Section 4 continuation byte (`0x80..0xBF`). -/
def rfc3629Tail (b : Int) : Prop := 128 ≤ b ∧ b ≤ 191

/-- Independent textbook RFC 3629 Section 4 UTF-8 grammar. -/
inductive Rfc3629Valid : List Int → Prop where
  | nil : Rfc3629Valid []
  | one {b0 : Int} {rest : List Int} :
      0 ≤ b0 → b0 ≤ 127 →
      Rfc3629Valid rest → Rfc3629Valid (b0 :: rest)
  | two {b0 b1 : Int} {rest : List Int} :
      194 ≤ b0 → b0 ≤ 223 → rfc3629Tail b1 →
      Rfc3629Valid rest → Rfc3629Valid (b0 :: b1 :: rest)
  | three_e0 {b1 b2 : Int} {rest : List Int} :
      160 ≤ b1 → b1 ≤ 191 → rfc3629Tail b2 →
      Rfc3629Valid rest → Rfc3629Valid (224 :: b1 :: b2 :: rest)
  | three_mid {b0 b1 b2 : Int} {rest : List Int} :
      ((225 ≤ b0 ∧ b0 ≤ 236) ∨ (238 ≤ b0 ∧ b0 ≤ 239)) →
      rfc3629Tail b1 → rfc3629Tail b2 →
      Rfc3629Valid rest → Rfc3629Valid (b0 :: b1 :: b2 :: rest)
  | three_ed {b1 b2 : Int} {rest : List Int} :
      128 ≤ b1 → b1 ≤ 159 → rfc3629Tail b2 →
      Rfc3629Valid rest → Rfc3629Valid (237 :: b1 :: b2 :: rest)
  | four_f0 {b1 b2 b3 : Int} {rest : List Int} :
      144 ≤ b1 → b1 ≤ 191 → rfc3629Tail b2 → rfc3629Tail b3 →
      Rfc3629Valid rest → Rfc3629Valid (240 :: b1 :: b2 :: b3 :: rest)
  | four_mid {b0 b1 b2 b3 : Int} {rest : List Int} :
      241 ≤ b0 → b0 ≤ 243 →
      rfc3629Tail b1 → rfc3629Tail b2 → rfc3629Tail b3 →
      Rfc3629Valid rest → Rfc3629Valid (b0 :: b1 :: b2 :: b3 :: rest)
  | four_f4 {b1 b2 b3 : Int} {rest : List Int} :
      128 ≤ b1 → b1 ≤ 143 → rfc3629Tail b2 → rfc3629Tail b3 →
      Rfc3629Valid rest → Rfc3629Valid (244 :: b1 :: b2 :: b3 :: rest)

/-- Pure byte slice `buf[pos..pos+n)` using wrapped `u8` semantics. -/
def bufSlice (buf : List Int) (pos : Int) : Nat → List Int
  | 0 => []
  | n + 1 => asn1_checked_get_u8_typed buf pos :: bufSlice buf (pos + 1) n

/-- Independent textbook lexicographical order on byte lists (DER SET OF §11.6). -/
inductive SliceLexLe : List Int → List Int → Prop where
  | nil_left (ys : List Int) : SliceLexLe [] ys
  | lt_head {x y : Int} {xs ys : List Int} : x < y → SliceLexLe (x :: xs) (y :: ys)
  | eq_head {x : Int} {xs ys : List Int} : SliceLexLe xs ys → SliceLexLe (x :: xs) (x :: ys)

/-- Pure big-endian unsigned byte-list value. -/
def beUintVal (acc : Int) : List Int → Int
  | [] => acc
  | b :: rest => beUintVal (acc * 256 + b) rest

/-- Independent textbook two's-complement signed integer value of a non-empty big-endian byte list. -/
def decodeTwosComp : List Int → Int
  | [] => 0
  | b0 :: rest =>
      let u := beUintVal b0 rest
      if b0 ≥ 128 then u - (256 : Int) ^ (rest.length + 1) else u

/-! ## Section 2: ITU-T X.690 DER Tag Header Decoding -/

theorem asn1_universal_pc_ok_exact (cls tag : Int) (pc : Bool) :
    asn1_checked_asn1_universal_pc_ok_p_typed cls tag pc = true ↔
      x690UniversalPcOkSpec cls tag pc := by
  unfold asn1_checked_asn1_universal_pc_ok_p_typed x690UniversalPcOkSpec
  by_cases hcls : cls = 0
  · subst hcls
    simp only [decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, ne_eq, not_true_eq_false, ↓reduceIte]
    by_cases ht0 : tag = 0
    · subst ht0; simp
    · simp only [ht0, ↓reduceDIte]
      by_cases hbad : tag < 0 ∨ tag = 15 ∨ tag > 30
      · have hbadb : ((decide (tag < 0) || decide (tag = 15)) || decide (tag > 30)) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
        have hnc : ¬ (tag = 8 ∨ tag = 11 ∨ tag = 16 ∨ tag = 17 ∨ tag = 29) := by omega
        have hnp : ¬ ((1 ≤ tag ∧ tag ≤ 7) ∨ tag = 9 ∨ tag = 10 ∨
                      (12 ≤ tag ∧ tag ≤ 14) ∨ (18 ≤ tag ∧ tag ≤ 28) ∨ tag = 30) := by omega
        simp only [hbadb, hnc, hnp, ↓reduceDIte, ↓reduceIte, Bool.false_eq_true]
      · have hbadb : ((decide (tag < 0) || decide (tag = 15)) || decide (tag > 30)) = false := by
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hbadb, Bool.false_eq_true, ↓reduceDIte]
        by_cases hcons : tag = 8 ∨ tag = 11 ∨ tag = 16 ∨ tag = 17 ∨ tag = 29
        · have hcb : ((((decide (tag = 8) || decide (tag = 11)) || decide (tag = 16)) ||
                       decide (tag = 17)) || decide (tag = 29)) = true := by
            simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
          simp only [hcb, hcons, ↓reduceDIte, ↓reduceIte]; cases pc <;> simp
        · have hcb : ((((decide (tag = 8) || decide (tag = 11)) || decide (tag = 16)) ||
                       decide (tag = 17)) || decide (tag = 29)) = false := by
            simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
          have hprim : (1 ≤ tag ∧ tag ≤ 7) ∨ tag = 9 ∨ tag = 10 ∨
                       (12 ≤ tag ∧ tag ≤ 14) ∨ (18 ≤ tag ∧ tag ≤ 28) ∨ tag = 30 := by omega
          simp only [hcb, hcons, hprim, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]; cases pc <;> simp
  · simp only [hcls, decide_false, Bool.not_false, ↓reduceDIte, ne_eq, not_false_eq_true, ↓reduceIte]

theorem asn1_universal_pc_ok_iff (cls tag : Int) (pc : Bool) :
    asn1_checked_asn1_universal_pc_ok_p_typed cls tag pc = true ↔
      x690UniversalPcOkSpec cls tag pc :=
  asn1_universal_pc_ok_exact cls tag pc

theorem asn1_scan_tag_rejects_bad_bounds_and_empty (buf : List Int) (pos endv : Int) :
    ((pos < 0 ∨ endv < 0 ∨ pos > endv ∨ endv > aU8VecLenTyped buf) →
      asn1_checked_asn1_scan_tag_typed buf pos endv =
        Asn1CheckedAsn1tagres.asn1_checked_asn1tagres 0 false 0 (-1) (-1)) ∧
    ((0 ≤ pos ∧ pos = endv ∧ endv ≤ aU8VecLenTyped buf) →
      asn1_checked_asn1_scan_tag_typed buf pos endv =
        Asn1CheckedAsn1tagres.asn1_checked_asn1tagres 0 false 0 (-1) (-2)) := by
  constructor
  · intro hbad
    have hc : (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) ||
               decide (endv > aU8VecLenTyped buf)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    unfold asn1_checked_asn1_scan_tag_typed asn1_checked_scan_tag_next_typed
    simp only [hc, ↓reduceDIte, show (-1 : Int) < 0 by omega]
  · intro hempty
    have hc : (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) ||
               decide (endv > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold asn1_checked_asn1_scan_tag_typed asn1_checked_scan_tag_next_typed
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    simp only [hempty.2.1, ↓reduceDIte, show (-2 : Int) < 0 by omega]

theorem asn1_scan_tag_short_form_exact (buf : List Int) (pos endv : Int)
    (hpos : 0 ≤ pos) (hlt : pos < endv) (hend : endv ≤ aU8VecLenTyped buf)
    (hlow : asn1_checked_get_u8_typed buf pos % 32 < 31) :
    let b0 := asn1_checked_get_u8_typed buf pos
    let cls := b0 / 64
    let pc := decide ((b0 / 32) % 2 = 1)
    let low := b0 % 32
    let r := asn1_checked_asn1_scan_tag_typed buf pos endv
    (x690UniversalPcOkSpec cls low pc →
      r = Asn1CheckedAsn1tagres.asn1_checked_asn1tagres cls pc low (pos + 1) 0) ∧
    (¬ x690UniversalPcOkSpec cls low pc →
      r = Asn1CheckedAsn1tagres.asn1_checked_asn1tagres 0 false 0 (-1) (-4)) := by
  have hc : (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) ||
             decide (endv > aU8VecLenTyped buf)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  dsimp only
  have hfd64 := fdiv_pos_eq (asn1_checked_get_u8_typed buf pos) 64 (by omega)
  have hfd32 := fdiv_pos_eq (asn1_checked_get_u8_typed buf pos) 32 (by omega)
  have hfm32 := fmod_pos_eq (asn1_checked_get_u8_typed buf pos) 32 (by omega)
  have hfm2 := fmod_pos_eq (asn1_checked_get_u8_typed buf pos / 32) 2 (by omega)
  have hpc_iff := asn1_universal_pc_ok_exact (asn1_checked_get_u8_typed buf pos / 64)
    (asn1_checked_get_u8_typed buf pos % 32) (decide ((asn1_checked_get_u8_typed buf pos / 32) % 2 = 1))
  constructor
  · intro hok
    have hokb := hpc_iff.2 hok
    unfold asn1_checked_asn1_scan_tag_typed asn1_checked_scan_tag_next_typed asn1_checked_scan_tag_val_typed
    simp only [hc, Bool.false_eq_true, show ¬ (pos = endv) by omega, hfd64, hfd32, hfm32, hfm2,
               hlow, hokb, show ¬ (pos + 1 < 0) by omega, ↓reduceDIte]
  · intro hbad
    have hbadb : asn1_checked_asn1_universal_pc_ok_p_typed (asn1_checked_get_u8_typed buf pos / 64)
        (asn1_checked_get_u8_typed buf pos % 32) (decide ((asn1_checked_get_u8_typed buf pos / 32) % 2 = 1)) = false := by
      cases h : asn1_checked_asn1_universal_pc_ok_p_typed (asn1_checked_get_u8_typed buf pos / 64)
          (asn1_checked_get_u8_typed buf pos % 32) (decide ((asn1_checked_get_u8_typed buf pos / 32) % 2 = 1))
      · rfl
      · exact False.elim (hbad (hpc_iff.1 h))
    unfold asn1_checked_asn1_scan_tag_typed asn1_checked_scan_tag_next_typed
    simp only [hc, Bool.false_eq_true, show ¬ (pos = endv) by omega, hfd64, hfd32, hfm32, hfm2,
               hlow, hbadb, show (-4 : Int) < 0 by omega, ↓reduceDIte]

private theorem scan_high_tag_next_bounds (buf : List Int) (pos endv cls : Int) (pc : Bool)
    (hpos : 0 ≤ pos) :
    let nx := asn1_checked_scan_high_tag_next_typed buf pos endv cls pc
    nx < 0 ∨
    (pos < nx ∧ nx ≤ endv ∧ nx ≤ pos + 4 ∧
     0 ≤ asn1_checked_scan_high_tag_val_typed buf pos endv ∧
     x690UniversalPcOkSpec cls (asn1_checked_scan_high_tag_val_typed buf pos endv) pc) := by
  dsimp only
  unfold asn1_checked_scan_high_tag_next_typed
  by_cases h1 : pos ≥ endv
  · simp only [h1, ↓reduceDIte]; left; omega
  · simp only [h1, ↓reduceDIte]
    have hb1 := get_u8_bounds buf pos
    by_cases h128 : asn1_checked_get_u8_typed buf pos = 128
    · simp only [h128, ↓reduceDIte]; left; omega
    · simp only [h128, ↓reduceDIte]
      by_cases hlt1 : asn1_checked_get_u8_typed buf pos < 128
      · simp only [hlt1, ↓reduceDIte]
        by_cases hge31 : asn1_checked_get_u8_typed buf pos ≥ 31
        · simp only [hge31, ↓reduceDIte]
          by_cases hpc : asn1_checked_asn1_universal_pc_ok_p_typed cls (asn1_checked_get_u8_typed buf pos) pc = true
          · simp only [hpc, ↓reduceDIte]; right
            have hv : asn1_checked_scan_high_tag_val_typed buf pos endv = asn1_checked_get_u8_typed buf pos := by
              unfold asn1_checked_scan_high_tag_val_typed; simp only [h1, hlt1, ↓reduceDIte]
            rw [hv]; exact ⟨by omega, by omega, by omega, by omega, (asn1_universal_pc_ok_exact _ _ _).1 hpc⟩
          · simp only [hpc, Bool.false_eq_true, ↓reduceDIte]; left; omega
        · simp only [hge31, Bool.false_eq_true, ↓reduceDIte]; left; omega
      · simp only [hlt1, ↓reduceDIte]
        by_cases h2 : pos + 1 ≥ endv
        · simp only [h2, ↓reduceDIte]; left; omega
        · simp only [h2, ↓reduceDIte]
          have hb2 := get_u8_bounds buf (pos + 1)
          by_cases hlt2 : asn1_checked_get_u8_typed buf (pos + 1) < 128
          · simp only [hlt2, ↓reduceDIte]
            by_cases hpc : asn1_checked_asn1_universal_pc_ok_p_typed cls
                ((asn1_checked_get_u8_typed buf pos - 128) * 128 + asn1_checked_get_u8_typed buf (pos + 1)) pc = true
            · simp only [hpc, ↓reduceDIte]; right
              have hv : asn1_checked_scan_high_tag_val_typed buf pos endv =
                  (asn1_checked_get_u8_typed buf pos - 128) * 128 + asn1_checked_get_u8_typed buf (pos + 1) := by
                unfold asn1_checked_scan_high_tag_val_typed; simp only [h1, hlt1, hlt2, ↓reduceDIte]
              rw [hv]; exact ⟨by omega, by omega, by omega, by omega, (asn1_universal_pc_ok_exact _ _ _).1 hpc⟩
            · simp only [hpc, Bool.false_eq_true, ↓reduceDIte]; left; omega
          · simp only [hlt2, ↓reduceDIte]
            by_cases h3 : pos + 2 ≥ endv
            · simp only [h3, ↓reduceDIte]; left; omega
            · simp only [h3, ↓reduceDIte]
              have hb3 := get_u8_bounds buf (pos + 2)
              by_cases hlt3 : asn1_checked_get_u8_typed buf (pos + 2) < 128
              · simp only [hlt3, ↓reduceDIte]
                by_cases hpc : asn1_checked_asn1_universal_pc_ok_p_typed cls
                    (((asn1_checked_get_u8_typed buf pos - 128) * 128 + (asn1_checked_get_u8_typed buf (pos + 1) - 128)) * 128 +
                      asn1_checked_get_u8_typed buf (pos + 2)) pc = true
                · simp only [hpc, ↓reduceDIte]; right
                  have hv : asn1_checked_scan_high_tag_val_typed buf pos endv =
                      ((asn1_checked_get_u8_typed buf pos - 128) * 128 + (asn1_checked_get_u8_typed buf (pos + 1) - 128)) * 128 +
                        asn1_checked_get_u8_typed buf (pos + 2) := by
                    unfold asn1_checked_scan_high_tag_val_typed; simp only [h1, hlt1, hlt2, hlt3, ↓reduceDIte]
                  rw [hv]; exact ⟨by omega, by omega, by omega, by omega, (asn1_universal_pc_ok_exact _ _ _).1 hpc⟩
                · simp only [hpc, Bool.false_eq_true, ↓reduceDIte]; left; omega
              · simp only [hlt3, ↓reduceDIte]
                by_cases h4 : pos + 3 ≥ endv
                · simp only [h4, ↓reduceDIte]; left; omega
                · simp only [h4, ↓reduceDIte]
                  have hb4 := get_u8_bounds buf (pos + 3)
                  by_cases hlt4 : asn1_checked_get_u8_typed buf (pos + 3) < 128
                  · simp only [hlt4, ↓reduceDIte]
                    by_cases hpc : asn1_checked_asn1_universal_pc_ok_p_typed cls
                        ((((asn1_checked_get_u8_typed buf pos - 128) * 128 + (asn1_checked_get_u8_typed buf (pos + 1) - 128)) * 128 +
                          (asn1_checked_get_u8_typed buf (pos + 2) - 128)) * 128 + asn1_checked_get_u8_typed buf (pos + 3)) pc = true
                    · simp only [hpc, ↓reduceDIte]; right
                      have hv : asn1_checked_scan_high_tag_val_typed buf pos endv =
                          (((asn1_checked_get_u8_typed buf pos - 128) * 128 + (asn1_checked_get_u8_typed buf (pos + 1) - 128)) * 128 +
                            (asn1_checked_get_u8_typed buf (pos + 2) - 128)) * 128 + asn1_checked_get_u8_typed buf (pos + 3) := by
                        unfold asn1_checked_scan_high_tag_val_typed; simp only [h1, hlt1, hlt2, hlt3, ↓reduceDIte]
                      rw [hv]; exact ⟨by omega, by omega, by omega, by omega, (asn1_universal_pc_ok_exact _ _ _).1 hpc⟩
                    · simp only [hpc, Bool.false_eq_true, ↓reduceDIte]; left; omega
                  · simp only [hlt4, Bool.false_eq_true, ↓reduceDIte]; left; omega

theorem asn1_scan_tag_high_form_minimal_and_bounds (buf : List Int) (pos endv : Int) :
    -- 1. High-tag minimal base-128 rejections (leading 0x80 and non-minimal < 31)
    ((0 ≤ pos ∧ pos + 1 < endv ∧ endv ≤ aU8VecLenTyped buf ∧
      asn1_checked_get_u8_typed buf pos % 32 = 31 ∧
      (asn1_checked_get_u8_typed buf (pos + 1) = 128 ∨ asn1_checked_get_u8_typed buf (pos + 1) < 31)) →
      asn1_checked_asn1_scan_tag_typed buf pos endv =
        Asn1CheckedAsn1tagres.asn1_checked_asn1tagres 0 false 0 (-1) (-4)) ∧
    -- 2. Truncated high-tag (no continuation octet) returns -2
    ((0 ≤ pos ∧ pos + 1 = endv ∧ endv ≤ aU8VecLenTyped buf ∧
      asn1_checked_get_u8_typed buf pos % 32 = 31) →
      asn1_checked_asn1_scan_tag_typed buf pos endv =
        Asn1CheckedAsn1tagres.asn1_checked_asn1tagres 0 false 0 (-1) (-2)) ∧
    -- 3. Universal soundness & bounds on any successful scan_tag
    (∀ cls pc tag nx,
      asn1_checked_asn1_scan_tag_typed buf pos endv =
        Asn1CheckedAsn1tagres.asn1_checked_asn1tagres cls pc tag nx 0 →
      0 ≤ pos ∧ pos < nx ∧ nx ≤ endv ∧ nx ≤ pos + 5 ∧ endv ≤ aU8VecLenTyped buf ∧
      0 ≤ cls ∧ cls ≤ 3 ∧ 0 ≤ tag ∧ x690UniversalPcOkSpec cls tag pc) := by
  refine ⟨?_, ?_, ?_⟩
  · intro ⟨hpos, hlt, hend, hlow, hbad⟩
    have hc : (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) ||
               decide (endv > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold asn1_checked_asn1_scan_tag_typed asn1_checked_scan_tag_next_typed asn1_checked_scan_high_tag_next_typed
    dsimp only
    rw [fmod_pos_eq _ 32 (by omega)]
    simp only [hc, Bool.false_eq_true, show ¬ (pos = endv) by omega, hlow, show ¬ ((31 : Int) < 31) by omega,
               show ¬ (pos + 1 ≥ endv) by omega, ↓reduceDIte]
    rcases hbad with h128 | hlt31
    · simp only [h128, show (-4 : Int) < 0 by omega, ↓reduceDIte]
    · simp only [show ¬ (asn1_checked_get_u8_typed buf (pos + 1) = 128) by omega,
                 show asn1_checked_get_u8_typed buf (pos + 1) < 128 by omega,
                 show ¬ (asn1_checked_get_u8_typed buf (pos + 1) ≥ 31) by omega,
                 Bool.false_eq_true, show (-4 : Int) < 0 by omega, ↓reduceDIte]
  · intro ⟨hpos, heq, hend, hlow⟩
    have hc : (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) ||
               decide (endv > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold asn1_checked_asn1_scan_tag_typed asn1_checked_scan_tag_next_typed asn1_checked_scan_high_tag_next_typed
    dsimp only
    rw [fmod_pos_eq _ 32 (by omega)]
    simp only [hc, Bool.false_eq_true, show ¬ (pos = endv) by omega, hlow, show ¬ ((31 : Int) < 31) by omega,
               show pos + 1 ≥ endv by omega, show (-2 : Int) < 0 by omega, ↓reduceDIte]
  · intro cls pc tag nx hres
    unfold asn1_checked_asn1_scan_tag_typed at hres
    dsimp only at hres
    split at hres
    · injection hres with _ _ _ _ herr; omega
    · rename_i hge0
      injection hres with hcls hpc htag hnx _
      unfold asn1_checked_scan_tag_next_typed at hge0 hnx
      split at hge0
      · omega
      · rename_i hbounds
        have hb : 0 ≤ pos ∧ 0 ≤ endv ∧ pos ≤ endv ∧ endv ≤ aU8VecLenTyped buf := by
          simp only [Bool.or_eq_true, decide_eq_true_eq] at hbounds; omega
        split at hge0
        · omega
        · rename_i hne
          simp only [hbounds, hne, Bool.false_eq_true, ↓reduceDIte] at hnx
          dsimp only at hge0 hnx
          have hb0 := get_u8_bounds buf pos
          rw [fdiv_pos_eq _ 64 (by omega)] at hcls hge0 hnx
          rw [fdiv_pos_eq _ 32 (by omega), fmod_pos_eq _ 2 (by omega)] at hpc hge0 hnx
          rw [fmod_pos_eq _ 32 (by omega)] at hge0 hnx
          by_cases hlow : asn1_checked_get_u8_typed buf pos % 32 < 31
          · simp only [hlow, ↓reduceDIte] at hge0 hnx
            split at hge0
            · rename_i hpcok
              simp only [hpcok, ↓reduceDIte] at hnx
              have htv : asn1_checked_scan_tag_val_typed buf pos endv = asn1_checked_get_u8_typed buf pos % 32 := by
                unfold asn1_checked_scan_tag_val_typed
                rw [fmod_pos_eq _ 32 (by omega)]; simp only [hlow, ↓reduceDIte]
              rw [htv] at htag
              subst hcls hpc htag hnx
              exact ⟨hb.1, by omega, by omega, by omega, hb.2.2.2, by omega, by omega, by omega,
                     (asn1_universal_pc_ok_exact _ _ _).1 hpcok⟩
            · omega
          · simp only [hlow, ↓reduceDIte] at hge0 hnx
            have hh := scan_high_tag_next_bounds buf (pos + 1) endv
              (asn1_checked_get_u8_typed buf pos / 64)
              (decide ((asn1_checked_get_u8_typed buf pos / 32) % 2 = 1)) (by omega)
            dsimp only at hh
            rcases hh with hneg | ⟨hgt, hle, hle4, htv0, hpcok⟩
            · omega
            · have htv : asn1_checked_scan_tag_val_typed buf pos endv =
                  asn1_checked_scan_high_tag_val_typed buf (pos + 1) endv := by
                unfold asn1_checked_scan_tag_val_typed
                rw [fmod_pos_eq _ 32 (by omega)]; simp only [hlow, ↓reduceDIte]
              rw [htv] at htag
              subst hcls hpc htag hnx
              exact ⟨hb.1, by omega, by omega, by omega, hb.2.2.2, by omega, by omega, htv0, hpcok⟩

/-! ## Section 3: ITU-T X.690 DER Definite Minimal Length Scanner -/

theorem asn1_len_size_exact (n : Int) :
    asn1_checked_asn1_len_size_typed n = x690LenSizeSpec n := by
  unfold asn1_checked_asn1_len_size_typed x690LenSizeSpec
  by_cases h0 : n < 0 ∨ n > 2147483647
  · have hc : (decide (n < 0) || decide (n > 2147483647)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h0
    simp only [hc, h0, ↓reduceDIte, ↓reduceIte]
  · have hc : (decide (n < 0) || decide (n > 2147483647)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, h0, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
    split <;> simp_all <;> split <;> simp_all <;> split <;> simp_all <;> split <;> simp_all

theorem asn1_scan_len_short_form_exact (buf : List Int) (pos endv : Int)
    (hpos : 0 ≤ pos) (hlt : pos < endv) (hend : endv ≤ aU8VecLenTyped buf)
    (hshort : asn1_checked_get_u8_typed buf pos < 128) :
    let b0 := asn1_checked_get_u8_typed buf pos
    let r := asn1_checked_asn1_scan_len_typed buf pos endv
    (b0 ≤ endv - (pos + 1) →
      r = Asn1CheckedAsn1lenres.asn1_checked_asn1lenres b0 (pos + 1) 0) ∧
    (b0 > endv - (pos + 1) →
      r = Asn1CheckedAsn1lenres.asn1_checked_asn1lenres 0 (-1) (-3)) := by
  have hc : (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) ||
             decide (endv > aU8VecLenTyped buf)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  dsimp only
  constructor
  · intro hfit
    unfold asn1_checked_asn1_scan_len_typed asn1_checked_scan_len_next_typed asn1_checked_scan_len_val_typed
    simp only [hc, Bool.false_eq_true, show ¬ (pos = endv) by omega, hshort,
               show ¬ (asn1_checked_get_u8_typed buf pos > endv - (pos + 1)) by omega,
               show ¬ (pos + 1 < 0) by omega, ↓reduceDIte]
  · intro hover
    unfold asn1_checked_asn1_scan_len_typed asn1_checked_scan_len_next_typed
    simp only [hc, Bool.false_eq_true, show ¬ (pos = endv) by omega, hshort,
               show asn1_checked_get_u8_typed buf pos > endv - (pos + 1) by omega,
               show (-3 : Int) < 0 by omega, ↓reduceDIte]

theorem asn1_scan_len_rejects_non_der (buf : List Int) (pos endv : Int) :
    -- 1. Bad bounds -> -1
    ((pos < 0 ∨ endv < 0 ∨ pos > endv ∨ endv > aU8VecLenTyped buf) →
      asn1_checked_asn1_scan_len_typed buf pos endv =
        Asn1CheckedAsn1lenres.asn1_checked_asn1lenres 0 (-1) (-1)) ∧
    -- 2. Empty -> -2
    ((0 ≤ pos ∧ pos = endv ∧ endv ≤ aU8VecLenTyped buf) →
      asn1_checked_asn1_scan_len_typed buf pos endv =
        Asn1CheckedAsn1lenres.asn1_checked_asn1lenres 0 (-1) (-2)) ∧
    -- 3. Indefinite 0x80 or reserved 0xFF or k > 4 -> -5
    ((0 ≤ pos ∧ pos < endv ∧ endv ≤ aU8VecLenTyped buf ∧
      (asn1_checked_get_u8_typed buf pos = 128 ∨
       asn1_checked_get_u8_typed buf pos = 255 ∨
       asn1_checked_get_u8_typed buf pos > 132)) →
      asn1_checked_asn1_scan_len_typed buf pos endv =
        Asn1CheckedAsn1lenres.asn1_checked_asn1lenres 0 (-1) (-5)) ∧
    -- 4. Truncated long-form -> -2
    ((0 ≤ pos ∧ pos < endv ∧ endv ≤ aU8VecLenTyped buf ∧
      129 ≤ asn1_checked_get_u8_typed buf pos ∧ asn1_checked_get_u8_typed buf pos ≤ 132 ∧
      endv - (pos + 1) < asn1_checked_get_u8_typed buf pos - 128) →
      asn1_checked_asn1_scan_len_typed buf pos endv =
        Asn1CheckedAsn1lenres.asn1_checked_asn1lenres 0 (-1) (-2)) ∧
    -- 5. Leading zero, 4-byte >= 2^31, or non-minimal 1-byte < 128 -> -5
    ((0 ≤ pos ∧ pos < endv ∧ endv ≤ aU8VecLenTyped buf ∧
      129 ≤ asn1_checked_get_u8_typed buf pos ∧ asn1_checked_get_u8_typed buf pos ≤ 132 ∧
      endv - (pos + 1) ≥ asn1_checked_get_u8_typed buf pos - 128 ∧
      (asn1_checked_get_u8_typed buf (pos + 1) = 0 ∨
       (asn1_checked_get_u8_typed buf pos = 132 ∧ asn1_checked_get_u8_typed buf (pos + 1) ≥ 128) ∨
       (asn1_checked_get_u8_typed buf pos = 129 ∧ asn1_checked_get_u8_typed buf (pos + 1) < 128))) →
      asn1_checked_asn1_scan_len_typed buf pos endv =
        Asn1CheckedAsn1lenres.asn1_checked_asn1lenres 0 (-1) (-5)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hbad
    have hc : (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) ||
               decide (endv > aU8VecLenTyped buf)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    unfold asn1_checked_asn1_scan_len_typed asn1_checked_scan_len_next_typed
    simp only [hc, show (-1 : Int) < 0 by omega, ↓reduceDIte]
  · intro hempty
    have hc : (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) ||
               decide (endv > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold asn1_checked_asn1_scan_len_typed asn1_checked_scan_len_next_typed
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    simp only [hempty.2.1, show (-2 : Int) < 0 by omega, ↓reduceDIte]
  · intro ⟨hpos, hlt, hend, hbad⟩
    have hc : (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) ||
               decide (endv > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold asn1_checked_asn1_scan_len_typed asn1_checked_scan_len_next_typed
    simp only [hc, Bool.false_eq_true, show ¬ (pos = endv) by omega,
               show ¬ (asn1_checked_get_u8_typed buf pos < 128) by omega, ↓reduceDIte]
    rcases hbad with h128 | h255 | hgt
    · simp only [h128, decide_true, Bool.true_or, show (-5 : Int) < 0 by omega, ↓reduceDIte]
    · simp only [h255, decide_true, Bool.or_true, show (-5 : Int) < 0 by omega, ↓reduceDIte]
    · by_cases h255 : asn1_checked_get_u8_typed buf pos = 255
      · simp only [h255, decide_true, Bool.or_true, show (-5 : Int) < 0 by omega, ↓reduceDIte]
      · have hne : (decide (asn1_checked_get_u8_typed buf pos = 128) ||
                    decide (asn1_checked_get_u8_typed buf pos = 255)) = false := by
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hne, Bool.false_eq_true, show asn1_checked_get_u8_typed buf pos - 128 > 4 by omega,
                   show (-5 : Int) < 0 by omega, ↓reduceDIte]
  · intro ⟨hpos, hlt, hend, hlo, hhi, htrunc⟩
    have hc : (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) ||
               decide (endv > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hne : (decide (asn1_checked_get_u8_typed buf pos = 128) ||
                decide (asn1_checked_get_u8_typed buf pos = 255)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold asn1_checked_asn1_scan_len_typed asn1_checked_scan_len_next_typed
    simp only [hc, Bool.false_eq_true, show ¬ (pos = endv) by omega,
               show ¬ (asn1_checked_get_u8_typed buf pos < 128) by omega, hne,
               show ¬ (asn1_checked_get_u8_typed buf pos - 128 > 4) by omega,
               htrunc, show (-2 : Int) < 0 by omega, ↓reduceDIte]
  · intro ⟨hpos, hlt, hend, hlo, hhi, hfit, hbad⟩
    have hc : (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) ||
               decide (endv > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hne : (decide (asn1_checked_get_u8_typed buf pos = 128) ||
                decide (asn1_checked_get_u8_typed buf pos = 255)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold asn1_checked_asn1_scan_len_typed asn1_checked_scan_len_next_typed
    simp only [hc, Bool.false_eq_true, show ¬ (pos = endv) by omega,
               show ¬ (asn1_checked_get_u8_typed buf pos < 128) by omega, hne,
               show ¬ (asn1_checked_get_u8_typed buf pos - 128 > 4) by omega,
               show ¬ (endv - (pos + 1) < asn1_checked_get_u8_typed buf pos - 128) by omega, ↓reduceDIte]
    rcases hbad with hf0 | ⟨hk4, hfhi⟩ | ⟨hk1, hflo⟩
    · simp only [hf0, show (-5 : Int) < 0 by omega, ↓reduceDIte]
    · by_cases hf0 : asn1_checked_get_u8_typed buf (pos + 1) = 0
      · simp only [hf0, show (-5 : Int) < 0 by omega, ↓reduceDIte]
      · simp only [hf0, hk4, show (132 : Int) - 128 = 4 by omega, hfhi, decide_true, Bool.and_true,
                   show (-5 : Int) < 0 by omega, ↓reduceDIte]
    · by_cases hf0 : asn1_checked_get_u8_typed buf (pos + 1) = 0
      · simp only [hf0, show (-5 : Int) < 0 by omega, ↓reduceDIte]
      · have hnot4 : (decide (asn1_checked_get_u8_typed buf pos - 128 = 4) &&
                      decide (asn1_checked_get_u8_typed buf (pos + 1) ≥ 128)) = false := by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        have hval : asn1_checked_scan_len_val_typed buf pos = asn1_checked_get_u8_typed buf (pos + 1) := by
          unfold asn1_checked_scan_len_val_typed
          simp only [hk1, show ¬ ((129 : Int) < 128) by omega, show (129 : Int) - 128 = 1 by omega, ↓reduceDIte]
        simp only [hf0, hnot4, Bool.false_eq_true, hval, hflo, show (-5 : Int) < 0 by omega, ↓reduceDIte]

theorem asn1_scan_len_success_bounds_and_minimality (buf : List Int) (pos endv len nx : Int)
    (hres : asn1_checked_asn1_scan_len_typed buf pos endv =
      Asn1CheckedAsn1lenres.asn1_checked_asn1lenres len nx 0) :
    0 ≤ pos ∧ pos < nx ∧ nx ≤ endv ∧ endv ≤ aU8VecLenTyped buf ∧
    0 ≤ len ∧ len ≤ 2147483647 ∧ len ≤ endv - nx ∧ nx - pos = x690LenSizeSpec len := by
  unfold asn1_checked_asn1_scan_len_typed at hres
  dsimp only at hres
  generalize hnx_eq : asn1_checked_scan_len_next_typed buf pos endv = nx' at hres
  by_cases hneg : nx' < 0
  · simp only [hneg, ↓reduceDIte] at hres; injection hres with _ _ herr; omega
  · simp only [hneg, ↓reduceDIte] at hres
    injection hres with hlen hnx _
    subst hnx
    unfold asn1_checked_scan_len_next_typed at hnx_eq
    dsimp only at hnx_eq
    by_cases hbounds : (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) || decide (endv > aU8VecLenTyped buf)) = true
    · simp only [hbounds, ↓reduceDIte] at hnx_eq; omega
    · simp only [Bool.eq_false_iff.2 hbounds, Bool.false_eq_true, ↓reduceDIte] at hnx_eq
      have hb : 0 ≤ pos ∧ 0 ≤ endv ∧ pos ≤ endv ∧ endv ≤ aU8VecLenTyped buf := by
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hbounds; omega
      by_cases hne : pos = endv
      · simp only [hne, ↓reduceDIte] at hnx_eq; omega
      · simp only [hne, ↓reduceDIte] at hnx_eq
        have hb0 := get_u8_bounds buf pos
        generalize hb0_eq : asn1_checked_get_u8_typed buf pos = b0 at hb0 hnx_eq
        by_cases hshort : b0 < 128
        · simp only [hshort, ↓reduceDIte] at hnx_eq
          by_cases hfit : b0 > endv - (pos + 1)
          · simp only [hfit, ↓reduceDIte] at hnx_eq; omega
          · simp only [hfit, ↓reduceDIte] at hnx_eq
            have hv : asn1_checked_scan_len_val_typed buf pos = b0 := by
              unfold asn1_checked_scan_len_val_typed; rw [hb0_eq]; simp only [hshort, ↓reduceDIte]
            rw [hv] at hlen; subst hlen hnx_eq
            unfold x690LenSizeSpec; simp only [show ¬ (b0 < 0 ∨ b0 > 2147483647) by omega, hshort, ↓reduceIte]; omega
        · simp only [hshort, ↓reduceDIte] at hnx_eq
          by_cases hne80 : (decide (b0 = 128) || decide (b0 = 255)) = true
          · simp only [hne80, ↓reduceDIte] at hnx_eq; omega
          · simp only [Bool.eq_false_iff.2 hne80, Bool.false_eq_true, ↓reduceDIte] at hnx_eq
            by_cases hk4 : b0 - 128 > 4
            · simp only [hk4, ↓reduceDIte] at hnx_eq; omega
            · simp only [hk4, ↓reduceDIte] at hnx_eq
              by_cases hrem : endv - (pos + 1) < b0 - 128
              · simp only [hrem, ↓reduceDIte] at hnx_eq; omega
              · simp only [hrem, ↓reduceDIte] at hnx_eq
                have hf1 := get_u8_bounds buf (pos + 1)
                have hf2 := get_u8_bounds buf (pos + 2)
                have hf3 := get_u8_bounds buf (pos + 3)
                have hf4b := get_u8_bounds buf (pos + 4)
                generalize hf1_eq : asn1_checked_get_u8_typed buf (pos + 1) = f1 at hf1 hnx_eq
                by_cases hf0 : f1 = 0
                · simp only [hf0, ↓reduceDIte] at hnx_eq; omega
                · simp only [hf0, ↓reduceDIte] at hnx_eq
                  by_cases hf4 : (decide (b0 - 128 = 4) && decide (f1 ≥ 128)) = true
                  · simp only [hf4, ↓reduceDIte] at hnx_eq; omega
                  · simp only [Bool.eq_false_iff.2 hf4, Bool.false_eq_true, ↓reduceDIte] at hnx_eq
                    rw [hlen] at hnx_eq
                    by_cases hmin : len < 128
                    · simp only [hmin, ↓reduceDIte] at hnx_eq; omega
                    · simp only [hmin, ↓reduceDIte] at hnx_eq
                      by_cases hfit : len > endv - (pos + 1 + (b0 - 128))
                      · simp only [hfit, ↓reduceDIte] at hnx_eq; omega
                      · simp only [hfit, ↓reduceDIte] at hnx_eq
                        subst hnx_eq
                        have hk_range : 1 ≤ b0 - 128 ∧ b0 - 128 ≤ 4 := by
                          simp only [Bool.or_eq_true, decide_eq_true_eq] at hne80; omega
                        have hf4' : b0 - 128 = 4 → f1 < 128 := by
                          simp only [Bool.and_eq_true, decide_eq_true_eq] at hf4; omega
                        unfold asn1_checked_scan_len_val_typed at hlen
                        rw [hb0_eq, hf1_eq] at hlen
                        simp only [hshort, ↓reduceDIte] at hlen
                        unfold x690LenSizeSpec
                        by_cases hk1 : b0 - 128 = 1
                        · simp only [hk1, ↓reduceDIte] at hlen; subst hlen
                          simp only [show ¬ (f1 < 0 ∨ f1 > 2147483647) by omega, hmin, show f1 < 256 by omega, ↓reduceIte]; omega
                        · by_cases hk2 : b0 - 128 = 2
                          · simp only [hk1, hk2, show ¬ ((2 : Int) = 1) by decide, ↓reduceDIte] at hlen; subst hlen
                            simp only [show ¬ (f1 * 256 + asn1_checked_get_u8_typed buf (pos + 2) < 0 ∨
                                               f1 * 256 + asn1_checked_get_u8_typed buf (pos + 2) > 2147483647) by omega,
                                       hmin, show ¬ (f1 * 256 + asn1_checked_get_u8_typed buf (pos + 2) < 256) by omega,
                                       show f1 * 256 + asn1_checked_get_u8_typed buf (pos + 2) < 65536 by omega, ↓reduceIte]; omega
                          · by_cases hk3 : b0 - 128 = 3
                            · simp only [hk1, hk2, hk3, show ¬ ((3 : Int) = 1) by decide, show ¬ ((3 : Int) = 2) by decide, ↓reduceDIte] at hlen; subst hlen
                              simp only [show ¬ (f1 * 65536 + asn1_checked_get_u8_typed buf (pos + 2) * 256 + asn1_checked_get_u8_typed buf (pos + 3) < 0 ∨
                                                 f1 * 65536 + asn1_checked_get_u8_typed buf (pos + 2) * 256 + asn1_checked_get_u8_typed buf (pos + 3) > 2147483647) by omega,
                                         hmin, show ¬ (f1 * 65536 + asn1_checked_get_u8_typed buf (pos + 2) * 256 + asn1_checked_get_u8_typed buf (pos + 3) < 256) by omega,
                                         show ¬ (f1 * 65536 + asn1_checked_get_u8_typed buf (pos + 2) * 256 + asn1_checked_get_u8_typed buf (pos + 3) < 65536) by omega,
                                         show f1 * 65536 + asn1_checked_get_u8_typed buf (pos + 2) * 256 + asn1_checked_get_u8_typed buf (pos + 3) < 16777216 by omega, ↓reduceIte]; omega
                            · have hk4eq : b0 - 128 = 4 := by omega
                              have hf4lt := hf4' hk4eq
                              simp only [hk1, hk2, hk3, hk4eq, show ¬ ((4 : Int) = 1) by decide, show ¬ ((4 : Int) = 2) by decide, show ¬ ((4 : Int) = 3) by decide, ↓reduceDIte] at hlen; subst hlen
                              simp only [show ¬ (f1 * 16777216 + asn1_checked_get_u8_typed buf (pos + 2) * 65536 + asn1_checked_get_u8_typed buf (pos + 3) * 256 + asn1_checked_get_u8_typed buf (pos + 4) < 0 ∨
                                                 f1 * 16777216 + asn1_checked_get_u8_typed buf (pos + 2) * 65536 + asn1_checked_get_u8_typed buf (pos + 3) * 256 + asn1_checked_get_u8_typed buf (pos + 4) > 2147483647) by omega,
                                         hmin, show ¬ (f1 * 16777216 + asn1_checked_get_u8_typed buf (pos + 2) * 65536 + asn1_checked_get_u8_typed buf (pos + 3) * 256 + asn1_checked_get_u8_typed buf (pos + 4) < 256) by omega,
                                         show ¬ (f1 * 16777216 + asn1_checked_get_u8_typed buf (pos + 2) * 65536 + asn1_checked_get_u8_typed buf (pos + 3) * 256 + asn1_checked_get_u8_typed buf (pos + 4) < 65536) by omega,
                                         show ¬ (f1 * 16777216 + asn1_checked_get_u8_typed buf (pos + 2) * 65536 + asn1_checked_get_u8_typed buf (pos + 3) * 256 + asn1_checked_get_u8_typed buf (pos + 4) < 16777216) by omega, ↓reduceIte]; omega

/-! ## Section 4: Universal Primitive Content Validators (ITU-T X.690 §11 & RFC 3629) -/

theorem asn1_bool_valid_exact (buf : List Int) (pos n : Int) :
    asn1_checked_asn1_bool_valid_p_typed buf pos n = true ↔
      n = 1 ∧ 0 ≤ pos ∧ pos + 1 ≤ aU8VecLenTyped buf ∧
      (asn1_checked_get_u8_typed buf pos = 0 ∨ asn1_checked_get_u8_typed buf pos = 255) := by
  unfold asn1_checked_asn1_bool_valid_p_typed
  have hln := u8Len_nonneg buf
  by_cases hn1 : n = 1
  · subst hn1
    simp only [decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    by_cases hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos 1 = true
    · simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq]
      have hs := (check_span_iff _ _ _).1 hsp
      exact ⟨fun h => ⟨trivial, hs.2.1, by omega, h⟩, fun h => h.2.2.2⟩
    · simp only [show asn1_checked_check_span_typed (aU8VecLenTyped buf) pos 1 = false by
                   cases h : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos 1
                   · rfl
                   · exact False.elim (hsp h),
                 Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
      intro ⟨_, h0, h1, _⟩
      exact hsp ((check_span_iff _ _ _).2 ⟨hln, h0, by omega, by omega, by omega⟩)
  · simp only [show decide (n = 1) = false from decide_eq_false hn1,
               Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
    intro ⟨h, _⟩; exact hn1 h

theorem asn1_null_valid_exact (buf : List Int) (pos n : Int) :
    asn1_checked_asn1_null_valid_p_typed buf pos n = true ↔
      n = 0 ∧ 0 ≤ pos ∧ pos ≤ aU8VecLenTyped buf := by
  unfold asn1_checked_asn1_null_valid_p_typed
  have hln := u8Len_nonneg buf
  by_cases hn0 : n = 0
  · subst hn0
    simp only [↓reduceDIte, check_span_iff]
    exact ⟨fun h => ⟨trivial, h.2.1, h.2.2.1⟩, fun h => ⟨hln, h.2.1, h.2.2, by omega, by omega⟩⟩
  · simp only [hn0, ↓reduceDIte, Bool.false_eq_true, false_iff]
    intro ⟨h, _⟩; exact h

theorem asn1_int_valid_exact (buf : List Int) (pos n : Int) :
    asn1_checked_asn1_int_valid_p_typed buf pos n = true ↔
      1 ≤ n ∧ 0 ≤ pos ∧ pos + n ≤ aU8VecLenTyped buf ∧
      (n = 1 ∨
       (¬ (asn1_checked_get_u8_typed buf pos = 0 ∧ asn1_checked_get_u8_typed buf (pos + 1) < 128) ∧
        ¬ (asn1_checked_get_u8_typed buf pos = 255 ∧ asn1_checked_get_u8_typed buf (pos + 1) ≥ 128))) := by
  unfold asn1_checked_asn1_int_valid_p_typed
  have hln := u8Len_nonneg buf
  by_cases hn : n < 1
  · simp only [hn, ↓reduceDIte, Bool.false_eq_true, false_iff]; omega
  · simp only [hn, ↓reduceDIte]
    by_cases hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = true
    · have hs := (check_span_iff _ _ _).1 hsp
      simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      by_cases hn1 : n = 1
      · simp only [hn1, ↓reduceDIte, true_iff]; exact ⟨by omega, hs.2.1, by omega, Or.inl trivial⟩
      · simp only [hn1, ↓reduceDIte, Bool.and_eq_true, Bool.not_eq_true', Bool.and_eq_false_iff,
                   decide_eq_false_iff_not]
        constructor
        · intro ⟨h1, h2⟩; refine ⟨by omega, hs.2.1, by omega, Or.inr ⟨?_, ?_⟩⟩
          · intro ⟨ha, hb⟩; rcases h1 with h | h <;> exact h (by assumption)
          · intro ⟨ha, hb⟩; rcases h2 with h | h <;> exact h (by assumption)
        · intro ⟨_, _, _, h⟩
          rcases h with h1 | ⟨ha, hb⟩
          · exact False.elim h1
          · constructor
            · by_cases h0 : asn1_checked_get_u8_typed buf pos = 0
              · exact Or.inr (fun hlt => ha ⟨h0, hlt⟩)
              · exact Or.inl h0
            · by_cases h255 : asn1_checked_get_u8_typed buf pos = 255
              · exact Or.inr (fun hge => hb ⟨h255, hge⟩)
              · exact Or.inl h255
    · simp only [show asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = false by
                   cases h : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n
                   · rfl
                   · exact False.elim (hsp h),
                 Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
      intro ⟨h1, h2, h3, _⟩
      exact hsp ((check_span_iff _ _ _).2 ⟨hln, h2, by omega, by omega, by omega⟩)

theorem asn1_bitstring_valid_exact (buf : List Int) (pos n : Int) :
    asn1_checked_asn1_bitstring_valid_p_typed buf pos n = true ↔
      1 ≤ n ∧ 0 ≤ pos ∧ pos + n ≤ aU8VecLenTyped buf ∧
      let unused := asn1_checked_get_u8_typed buf pos
      let last := asn1_checked_get_u8_typed buf (pos + (n - 1))
      unused ≤ 7 ∧ (n = 1 → unused = 0) ∧
      (n > 1 → unused > 0 → last % ((2 : Int) ^ unused.toNat) = 0) := by
  unfold asn1_checked_asn1_bitstring_valid_p_typed
  have hln := u8Len_nonneg buf
  have hub := get_u8_bounds buf pos
  dsimp only
  by_cases hn : n < 1
  · simp only [hn, ↓reduceDIte, Bool.false_eq_true, false_iff]; omega
  · simp only [hn, ↓reduceDIte]
    by_cases hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = true
    · have hs := (check_span_iff _ _ _).1 hsp
      simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      by_cases hu7 : asn1_checked_get_u8_typed buf pos > 7
      · simp only [hu7, ↓reduceDIte, Bool.false_eq_true, false_iff]; omega
      · simp only [hu7, ↓reduceDIte]
        by_cases hn1 : n = 1
        · simp only [hn1, ↓reduceDIte, decide_eq_true_eq]
          exact ⟨fun h => ⟨by omega, hs.2.1, by omega, by omega, fun _ => h, fun hgt => by omega⟩,
                 fun h => h.2.2.2.2.1 trivial⟩
        · simp only [hn1, ↓reduceDIte]
          by_cases hu0 : asn1_checked_get_u8_typed buf pos = 0
          · simp only [hu0, ↓reduceDIte, true_iff]
            exact ⟨by omega, hs.2.1, by omega, by omega, fun h1 => False.elim h1, fun _ hgt => by omega⟩
          · simp only [hu0, ↓reduceDIte]
            generalize hu_eq : asn1_checked_get_u8_typed buf pos = u
            rw [hu_eq] at hub hu7 hu0
            have hur : u = 1 ∨ u = 2 ∨ u = 3 ∨ u = 4 ∨ u = 5 ∨ u = 6 ∨ u = 7 := by omega
            have hmod : ∀ d : Int, 0 ≤ d → Int.fmod (asn1_checked_get_u8_typed buf (pos + (n - 1))) d =
                asn1_checked_get_u8_typed buf (pos + (n - 1)) % d := fun d hd => fmod_pos_eq _ d hd
            have hp1 : (2 : Int) ^ (1 : Int).toNat = 2 := by decide
            have hp2 : (2 : Int) ^ (2 : Int).toNat = 4 := by decide
            have hp3 : (2 : Int) ^ (3 : Int).toNat = 8 := by decide
            have hp4 : (2 : Int) ^ (4 : Int).toNat = 16 := by decide
            have hp5 : (2 : Int) ^ (5 : Int).toNat = 32 := by decide
            have hp6 : (2 : Int) ^ (6 : Int).toNat = 64 := by decide
            have hp7 : (2 : Int) ^ (7 : Int).toNat = 128 := by decide
            rcases hur with rfl | rfl | rfl | rfl | rfl | rfl | rfl
            all_goals
              simp only [show ¬ ((2 : Int) = 1) by decide, show ¬ ((3 : Int) = 1) by decide, show ¬ ((3 : Int) = 2) by decide,
                         show ¬ ((4 : Int) = 1) by decide, show ¬ ((4 : Int) = 2) by decide, show ¬ ((4 : Int) = 3) by decide,
                         show ¬ ((5 : Int) = 1) by decide, show ¬ ((5 : Int) = 2) by decide, show ¬ ((5 : Int) = 3) by decide, show ¬ ((5 : Int) = 4) by decide,
                         show ¬ ((6 : Int) = 1) by decide, show ¬ ((6 : Int) = 2) by decide, show ¬ ((6 : Int) = 3) by decide, show ¬ ((6 : Int) = 4) by decide, show ¬ ((6 : Int) = 5) by decide,
                         show ¬ ((7 : Int) = 1) by decide, show ¬ ((7 : Int) = 2) by decide, show ¬ ((7 : Int) = 3) by decide, show ¬ ((7 : Int) = 4) by decide, show ¬ ((7 : Int) = 5) by decide, show ¬ ((7 : Int) = 6) by decide,
                         ↓reduceDIte, decide_eq_true_eq, hp1, hp2, hp3, hp4, hp5, hp6, hp7]
              rw [hmod _ (by omega)]
              constructor
              · intro h
                refine ⟨by omega, hs.2.1, by omega, by omega, fun h1 => False.elim h1, fun _ _ => h⟩
              · intro h
                exact h.2.2.2.2.2 (by omega) (by omega)
    · simp only [show asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = false by
                   cases h : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n
                   · rfl
                   · exact False.elim (hsp h),
                 Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
      intro ⟨h1, h2, h3, _⟩
      exact hsp ((check_span_iff _ _ _).2 ⟨hln, h2, by omega, by omega, by omega⟩)

theorem asn1_oid_valid_sound (buf : List Int) (pos n : Int)
    (hok : asn1_checked_asn1_oid_valid_p_typed buf pos n = true) :
    1 ≤ n ∧ 0 ≤ pos ∧ pos + n ≤ aU8VecLenTyped buf ∧
    asn1_checked_get_u8_typed buf (pos + n - 1) < 128 ∧
    asn1_checked_get_u8_typed buf pos ≠ 128 ∧
    (∀ i, pos ≤ i → i + 1 < pos + n →
      asn1_checked_get_u8_typed buf i < 128 → asn1_checked_get_u8_typed buf (i + 1) ≠ 128) ∧
    (∀ i, pos ≤ i → i + 9 ≤ pos + n →
      ∃ k, 0 ≤ k ∧ k < 9 ∧ asn1_checked_get_u8_typed buf (i + k) < 128) := by
  have oid_loop_sound : ∀ (m : Nat) (buf : List Int) (pos endv arcLen : Int) (hrem : (m : Int) ≥ 0),
      asn1_checked_oid_valid_loop_typed buf pos endv arcLen (m : Int) hrem = true →
      0 ≤ arcLen → arcLen ≤ 8 →
      pos ≤ endv ∧
      (pos < endv → asn1_checked_get_u8_typed buf (endv - 1) < 128) ∧
      (pos < endv → arcLen = 0 → asn1_checked_get_u8_typed buf pos ≠ 128) ∧
      (∀ i, pos ≤ i → i + 1 < endv →
        asn1_checked_get_u8_typed buf i < 128 → asn1_checked_get_u8_typed buf (i + 1) ≠ 128) ∧
      (pos + (9 - arcLen) ≤ endv →
        ∃ k, 0 ≤ k ∧ k < 9 - arcLen ∧ asn1_checked_get_u8_typed buf (pos + k) < 128) ∧
      (∀ i, pos ≤ i → i + 9 ≤ endv →
        ∃ k, 0 ≤ k ∧ k < 9 ∧ asn1_checked_get_u8_typed buf (i + k) < 128) := by
    intro m; induction m with
    | zero =>
      intro buf pos endv arcLen hrem hok harc harc8
      rw [asn1_checked_oid_valid_loop_typed] at hok
      by_cases heq : pos = endv
      · subst heq
        simp only [↓reduceDIte, decide_eq_true_eq] at hok
        refine ⟨by omega, fun h => by omega, fun h => by omega, fun _ _ _ => by omega,
                fun h => by omega, fun _ _ _ => by omega⟩
      · simp only [heq, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte] at hok; cases hok
    | succ m ih =>
      intro buf pos endv arcLen hrem hok harc harc8
      rw [asn1_checked_oid_valid_loop_typed] at hok
      by_cases heq : pos = endv
      · subst heq
        simp only [↓reduceDIte, decide_eq_true_eq] at hok
        refine ⟨by omega, fun h => by omega, fun h => by omega, fun _ _ _ => by omega,
                fun h => by omega, fun _ _ _ => by omega⟩
      · simp only [heq, show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte] at hok
        by_cases hlead : (decide (arcLen = 0) && decide (asn1_checked_get_u8_typed buf pos = 128)) = true
        · simp only [hlead, ↓reduceDIte] at hok; cases hok
        · simp only [show (decide (arcLen = 0) && decide (asn1_checked_get_u8_typed buf pos = 128)) = false by
                       cases h : (decide (arcLen = 0) && decide (asn1_checked_get_u8_typed buf pos = 128))
                       · rfl
                       · exact False.elim (hlead h),
                     Bool.false_eq_true, ↓reduceDIte] at hok
          have hnot128 : arcLen = 0 → asn1_checked_get_u8_typed buf pos ≠ 128 := by
            intro h0 h128; apply hlead
            simp only [Bool.and_eq_true, decide_eq_true_eq]; exact ⟨h0, h128⟩
          by_cases hlt128 : asn1_checked_get_u8_typed buf pos < 128
          · simp only [hlt128, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, ↓reduceDIte] at hok
            have hrec := ih buf (pos + 1) endv 0 (by omega) hok (by omega) (by omega)
            refine ⟨by omega, ?_, fun _ h0 => hnot128 h0, ?_, ?_, ?_⟩
            · intro hlt
              by_cases h1 : pos + 1 = endv
              · rw [show endv - 1 = pos by omega]; exact hlt128
              · exact hrec.2.1 (by omega)
            · intro i hi0 hi1 hlt
              by_cases hip : i = pos
              · subst hip; exact hrec.2.2.1 (by omega) rfl
              · exact hrec.2.2.2.1 i (by omega) hi1 hlt
            · intro hspan
              exact ⟨0, by omega, by omega, by rw [Int.add_zero]; exact hlt128⟩
            · intro i hi0 hi9
              by_cases hip : i = pos
              · subst hip; exact ⟨0, by omega, by omega, by rw [Int.add_zero]; exact hlt128⟩
              · exact hrec.2.2.2.2.2 i (by omega) hi9
          · simp only [hlt128, ↓reduceDIte] at hok
            by_cases h8 : arcLen ≥ 8
            · simp only [h8, ↓reduceDIte] at hok; cases hok
            · simp only [h8, ↓reduceDIte] at hok
              by_cases hend1 : pos + 1 ≥ endv
              · simp only [hend1, ↓reduceDIte] at hok; cases hok
              · simp only [hend1, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, ↓reduceDIte] at hok
                have hrec := ih buf (pos + 1) endv (arcLen + 1) (by omega) hok (by omega) (by omega)
                refine ⟨by omega, fun _ => hrec.2.1 (by omega), fun _ h0 => hnot128 h0, ?_, ?_, ?_⟩
                · intro i hi0 hi1 hlt
                  by_cases hip : i = pos
                  · subst hip; exact False.elim (hlt128 hlt)
                  · exact hrec.2.2.2.1 i (by omega) hi1 hlt
                · intro hspan
                  rcases hrec.2.2.2.2.1 (by omega) with ⟨k, hk0, hklt, hbk⟩
                  exact ⟨k + 1, by omega, by omega, by rw [show pos + (k + 1) = pos + 1 + k by omega]; exact hbk⟩
                · intro i hi0 hi9
                  by_cases hip : i = pos
                  · subst hip
                    rcases hrec.2.2.2.2.1 (by omega) with ⟨k, hk0, hklt, hbk⟩
                    exact ⟨k + 1, by omega, by omega, by rw [show i + (k + 1) = i + 1 + k by omega]; exact hbk⟩
                  · exact hrec.2.2.2.2.2 i (by omega) hi9
  unfold asn1_checked_asn1_oid_valid_p_typed at hok
  by_cases hn : n < 1
  · simp only [hn, ↓reduceDIte] at hok; cases hok
  · simp only [hn, ↓reduceDIte] at hok
    by_cases hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = true
    · simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok
      have hs := (check_span_iff _ _ _).1 hsp
      have hmn : (n.toNat : Int) = n := by omega
      have hloop : asn1_checked_oid_valid_loop_typed buf pos (pos + n) 0 (n.toNat : Int) (by omega) = true := by
        rw [show asn1_checked_oid_valid_loop_typed buf pos (pos + n) 0 (n.toNat : Int) (by omega) =
                asn1_checked_oid_valid_loop_typed buf pos (pos + n) 0 n (by omega) by congr 1]
        exact hok
      have h := oid_loop_sound n.toNat buf pos (pos + n) 0 (by omega) hloop (by omega) (by omega)
      exact ⟨by omega, hs.2.1, by omega, h.2.1 (by omega), h.2.2.1 (by omega) rfl, h.2.2.2.1, h.2.2.2.2.2⟩
    · simp only [show asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = false by
                   cases h : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n
                   · rfl
                   · exact False.elim (hsp h),
                 Bool.not_false, ↓reduceDIte] at hok
      cases hok

private theorem utf8_cont_iff (b : Int) :
    asn1_checked_utf8_cont_p_typed b = true ↔ rfc3629Tail b := by
  unfold asn1_checked_utf8_cont_p_typed rfc3629Tail
  simp only [Bool.and_eq_true, decide_eq_true_eq]

private theorem bufSlice_cons_step (buf : List Int) (pos : Int) (k : Nat) :
    bufSlice buf pos (k + 1) = asn1_checked_get_u8_typed buf pos :: bufSlice buf (pos + 1) k := rfl

theorem asn1_utf8_step_sound (buf : List Int) (pos endv : Int) (hlt : pos < endv) :
    let st := asn1_checked_utf8_step_typed buf pos endv
    (st = 0 ∨ st = 1 ∨ st = 2 ∨ st = 3 ∨ st = 4) ∧
    (st > 0 → pos + st ≤ endv) ∧
    (st = 1 → 0 ≤ asn1_checked_get_u8_typed buf pos ∧ asn1_checked_get_u8_typed buf pos ≤ 127) ∧
    (st = 2 → 194 ≤ asn1_checked_get_u8_typed buf pos ∧ asn1_checked_get_u8_typed buf pos ≤ 223 ∧
              rfc3629Tail (asn1_checked_get_u8_typed buf (pos + 1))) ∧
    (st = 3 →
      (asn1_checked_get_u8_typed buf pos = 224 ∧
        160 ≤ asn1_checked_get_u8_typed buf (pos + 1) ∧ asn1_checked_get_u8_typed buf (pos + 1) ≤ 191 ∧
        rfc3629Tail (asn1_checked_get_u8_typed buf (pos + 2))) ∨
      (((225 ≤ asn1_checked_get_u8_typed buf pos ∧ asn1_checked_get_u8_typed buf pos ≤ 236) ∨
        (238 ≤ asn1_checked_get_u8_typed buf pos ∧ asn1_checked_get_u8_typed buf pos ≤ 239)) ∧
        rfc3629Tail (asn1_checked_get_u8_typed buf (pos + 1)) ∧
        rfc3629Tail (asn1_checked_get_u8_typed buf (pos + 2))) ∨
      (asn1_checked_get_u8_typed buf pos = 237 ∧
        128 ≤ asn1_checked_get_u8_typed buf (pos + 1) ∧ asn1_checked_get_u8_typed buf (pos + 1) ≤ 159 ∧
        rfc3629Tail (asn1_checked_get_u8_typed buf (pos + 2)))) ∧
    (st = 4 →
      (asn1_checked_get_u8_typed buf pos = 240 ∧
        144 ≤ asn1_checked_get_u8_typed buf (pos + 1) ∧ asn1_checked_get_u8_typed buf (pos + 1) ≤ 191 ∧
        rfc3629Tail (asn1_checked_get_u8_typed buf (pos + 2)) ∧
        rfc3629Tail (asn1_checked_get_u8_typed buf (pos + 3))) ∨
      (241 ≤ asn1_checked_get_u8_typed buf pos ∧ asn1_checked_get_u8_typed buf pos ≤ 243 ∧
        rfc3629Tail (asn1_checked_get_u8_typed buf (pos + 1)) ∧
        rfc3629Tail (asn1_checked_get_u8_typed buf (pos + 2)) ∧
        rfc3629Tail (asn1_checked_get_u8_typed buf (pos + 3))) ∨
      (asn1_checked_get_u8_typed buf pos = 244 ∧
        128 ≤ asn1_checked_get_u8_typed buf (pos + 1) ∧ asn1_checked_get_u8_typed buf (pos + 1) ≤ 143 ∧
        rfc3629Tail (asn1_checked_get_u8_typed buf (pos + 2)) ∧
        rfc3629Tail (asn1_checked_get_u8_typed buf (pos + 3)))) := by
  dsimp only
  generalize hst : asn1_checked_utf8_step_typed buf pos endv = st
  unfold asn1_checked_utf8_step_typed at hst
  generalize hb0 : asn1_checked_get_u8_typed buf pos = b0 at hst ⊢
  generalize hb1 : asn1_checked_get_u8_typed buf (pos + 1) = b1 at hst ⊢
  generalize hb2 : asn1_checked_get_u8_typed buf (pos + 2) = b2 at hst ⊢
  generalize hb3 : asn1_checked_get_u8_typed buf (pos + 3) = b3 at hst ⊢
  by_cases h1 : (decide (b0 ≥ 0) && decide (b0 ≤ 127)) = true
  · simp only [h1, ↓reduceDIte] at hst; subst hst
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h1
    exact ⟨Or.inr (Or.inl rfl), fun _ => by omega, fun _ => h1, fun h => by omega, fun h => by omega, fun h => by omega⟩
  · have h1f : (decide (b0 ≥ 0) && decide (b0 ≤ 127)) = false := Bool.eq_false_iff.2 h1
    simp only [h1f, Bool.false_eq_true, ↓reduceDIte] at hst
    by_cases h2 : (decide (b0 ≥ 194) && decide (b0 ≤ 223)) = true
    · simp only [h2, ↓reduceDIte] at hst
      simp only [Bool.and_eq_true, decide_eq_true_eq] at h2
      by_cases hfit : pos + 2 ≤ endv
      · simp only [hfit, ↓reduceDIte] at hst
        by_cases hc1 : asn1_checked_utf8_cont_p_typed b1 = true
        · simp only [hc1, ↓reduceDIte] at hst; subst hst; rw [utf8_cont_iff] at hc1
          exact ⟨Or.inr (Or.inr (Or.inl rfl)), fun _ => hfit, fun h => by omega, fun _ => ⟨h2.1, h2.2, hc1⟩,
                 fun h => by omega, fun h => by omega⟩
        · simp only [Bool.eq_false_iff.2 hc1, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
          exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
      · simp only [hfit, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
        exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
    · have h2f : (decide (b0 ≥ 194) && decide (b0 ≤ 223)) = false := Bool.eq_false_iff.2 h2
      simp only [h2f, Bool.false_eq_true, ↓reduceDIte] at hst
      by_cases he0 : b0 = 224
      · simp only [he0, ↓reduceDIte] at hst
        by_cases hfit : pos + 3 ≤ endv
        · simp only [hfit, ↓reduceDIte] at hst
          by_cases hbr : (decide (b1 ≥ 160) && decide (b1 ≤ 191)) = true
          · simp only [hbr, ↓reduceDIte] at hst
            simp only [Bool.and_eq_true, decide_eq_true_eq] at hbr
            by_cases hc2 : asn1_checked_utf8_cont_p_typed b2 = true
            · simp only [hc2, ↓reduceDIte] at hst; subst hst; rw [utf8_cont_iff] at hc2
              exact ⟨Or.inr (Or.inr (Or.inr (Or.inl rfl))), fun _ => hfit, fun h => by omega, fun h => by omega,
                     fun _ => Or.inl ⟨he0, hbr.1, hbr.2, hc2⟩, fun h => by omega⟩
            · simp only [Bool.eq_false_iff.2 hc2, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
              exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
          · simp only [Bool.eq_false_iff.2 hbr, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
            exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
        · simp only [hfit, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
          exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
      · simp only [he0, ↓reduceDIte] at hst
        by_cases hmid : ((decide (b0 ≥ 225) && decide (b0 ≤ 236)) || (decide (b0 ≥ 238) && decide (b0 ≤ 239))) = true
        · simp only [hmid, ↓reduceDIte] at hst
          simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq] at hmid
          by_cases hfit : pos + 3 ≤ endv
          · simp only [hfit, ↓reduceDIte] at hst
            by_cases hc1 : asn1_checked_utf8_cont_p_typed b1 = true
            · simp only [hc1, ↓reduceDIte] at hst
              by_cases hc2 : asn1_checked_utf8_cont_p_typed b2 = true
              · simp only [hc2, ↓reduceDIte] at hst; subst hst; rw [utf8_cont_iff] at hc1 hc2
                exact ⟨Or.inr (Or.inr (Or.inr (Or.inl rfl))), fun _ => hfit, fun h => by omega, fun h => by omega,
                       fun _ => Or.inr (Or.inl ⟨hmid, hc1, hc2⟩), fun h => by omega⟩
              · simp only [Bool.eq_false_iff.2 hc2, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
                exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
            · simp only [Bool.eq_false_iff.2 hc1, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
              exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
          · simp only [hfit, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
            exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
        · simp only [Bool.eq_false_iff.2 hmid, Bool.false_eq_true, ↓reduceDIte] at hst
          by_cases hed : b0 = 237
          · simp only [hed, ↓reduceDIte] at hst
            by_cases hfit : pos + 3 ≤ endv
            · simp only [hfit, ↓reduceDIte] at hst
              by_cases hbr : (decide (b1 ≥ 128) && decide (b1 ≤ 159)) = true
              · simp only [hbr, ↓reduceDIte] at hst
                simp only [Bool.and_eq_true, decide_eq_true_eq] at hbr
                by_cases hc2 : asn1_checked_utf8_cont_p_typed b2 = true
                · simp only [hc2, ↓reduceDIte] at hst; subst hst; rw [utf8_cont_iff] at hc2
                  exact ⟨Or.inr (Or.inr (Or.inr (Or.inl rfl))), fun _ => hfit, fun h => by omega, fun h => by omega,
                         fun _ => Or.inr (Or.inr ⟨hed, hbr.1, hbr.2, hc2⟩), fun h => by omega⟩
                · simp only [Bool.eq_false_iff.2 hc2, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
                  exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
              · simp only [Bool.eq_false_iff.2 hbr, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
                exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
            · simp only [hfit, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
              exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
          · simp only [hed, ↓reduceDIte] at hst
            by_cases hf0 : b0 = 240
            · simp only [hf0, ↓reduceDIte] at hst
              by_cases hfit : pos + 4 ≤ endv
              · simp only [hfit, ↓reduceDIte] at hst
                by_cases hbr : (decide (b1 ≥ 144) && decide (b1 ≤ 191)) = true
                · simp only [hbr, ↓reduceDIte] at hst
                  simp only [Bool.and_eq_true, decide_eq_true_eq] at hbr
                  by_cases hc2 : asn1_checked_utf8_cont_p_typed b2 = true
                  · simp only [hc2, ↓reduceDIte] at hst
                    by_cases hc3 : asn1_checked_utf8_cont_p_typed b3 = true
                    · simp only [hc3, ↓reduceDIte] at hst; subst hst; rw [utf8_cont_iff] at hc2 hc3
                      exact ⟨Or.inr (Or.inr (Or.inr (Or.inr rfl))), fun _ => hfit, fun h => by omega, fun h => by omega,
                             fun h => by omega, fun _ => Or.inl ⟨hf0, hbr.1, hbr.2, hc2, hc3⟩⟩
                    · simp only [Bool.eq_false_iff.2 hc3, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
                      exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
                  · simp only [Bool.eq_false_iff.2 hc2, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
                    exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
                · simp only [Bool.eq_false_iff.2 hbr, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
                  exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
              · simp only [hfit, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
                exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
            · simp only [hf0, ↓reduceDIte] at hst
              by_cases h4m : (decide (b0 ≥ 241) && decide (b0 ≤ 243)) = true
              · simp only [h4m, ↓reduceDIte] at hst
                simp only [Bool.and_eq_true, decide_eq_true_eq] at h4m
                by_cases hfit : pos + 4 ≤ endv
                · simp only [hfit, ↓reduceDIte] at hst
                  by_cases hc1 : asn1_checked_utf8_cont_p_typed b1 = true
                  · simp only [hc1, ↓reduceDIte] at hst
                    by_cases hc2 : asn1_checked_utf8_cont_p_typed b2 = true
                    · simp only [hc2, ↓reduceDIte] at hst
                      by_cases hc3 : asn1_checked_utf8_cont_p_typed b3 = true
                      · simp only [hc3, ↓reduceDIte] at hst; subst hst; rw [utf8_cont_iff] at hc1 hc2 hc3
                        exact ⟨Or.inr (Or.inr (Or.inr (Or.inr rfl))), fun _ => hfit, fun h => by omega, fun h => by omega,
                               fun h => by omega, fun _ => Or.inr (Or.inl ⟨h4m.1, h4m.2, hc1, hc2, hc3⟩)⟩
                      · simp only [Bool.eq_false_iff.2 hc3, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
                        exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
                    · simp only [Bool.eq_false_iff.2 hc2, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
                      exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
                  · simp only [Bool.eq_false_iff.2 hc1, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
                    exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
                · simp only [hfit, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
                  exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
              · simp only [Bool.eq_false_iff.2 h4m, Bool.false_eq_true, ↓reduceDIte] at hst
                by_cases hf4 : b0 = 244
                · simp only [hf4, ↓reduceDIte] at hst
                  by_cases hfit : pos + 4 ≤ endv
                  · simp only [hfit, ↓reduceDIte] at hst
                    by_cases hbr : (decide (b1 ≥ 128) && decide (b1 ≤ 143)) = true
                    · simp only [hbr, ↓reduceDIte] at hst
                      simp only [Bool.and_eq_true, decide_eq_true_eq] at hbr
                      by_cases hc2 : asn1_checked_utf8_cont_p_typed b2 = true
                      · simp only [hc2, ↓reduceDIte] at hst
                        by_cases hc3 : asn1_checked_utf8_cont_p_typed b3 = true
                        · simp only [hc3, ↓reduceDIte] at hst; subst hst; rw [utf8_cont_iff] at hc2 hc3
                          exact ⟨Or.inr (Or.inr (Or.inr (Or.inr rfl))), fun _ => hfit, fun h => by omega, fun h => by omega,
                                 fun h => by omega, fun _ => Or.inr (Or.inr ⟨hf4, hbr.1, hbr.2, hc2, hc3⟩)⟩
                        · simp only [Bool.eq_false_iff.2 hc3, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
                          exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
                      · simp only [Bool.eq_false_iff.2 hc2, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
                        exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
                    · simp only [Bool.eq_false_iff.2 hbr, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
                      exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
                  · simp only [hfit, Bool.false_eq_true, ↓reduceDIte] at hst; subst hst
                    exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
                · simp only [hf4, ↓reduceDIte] at hst; subst hst
                  exact ⟨Or.inl rfl, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩

private theorem utf8_loop_sound (m : Nat) :
    ∀ (buf : List Int) (pos endv : Int) (hrem : (m : Int) ≥ 0),
      asn1_checked_utf8_valid_loop_typed buf pos endv (m : Int) hrem = true →
      pos ≤ endv ∧ Rfc3629Valid (bufSlice buf pos (endv - pos).toNat) := by
  induction m with
  | zero =>
    intro buf pos endv hrem hok
    rw [asn1_checked_utf8_valid_loop_typed] at hok
    by_cases heq : pos = endv
    · subst heq; rw [Int.sub_self]; exact ⟨by omega, Rfc3629Valid.nil⟩
    · simp only [heq, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte] at hok; cases hok
  | succ m ih =>
    intro buf pos endv hrem hok
    rw [asn1_checked_utf8_valid_loop_typed] at hok
    by_cases heq : pos = endv
    · subst heq; rw [Int.sub_self]; exact ⟨by omega, Rfc3629Valid.nil⟩
    · simp only [heq, show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte] at hok
      by_cases hbad : (decide (pos < 0) || decide (pos > endv) || decide (pos ≥ aU8VecLenTyped buf)) = true
      · simp only [hbad, ↓reduceDIte] at hok; cases hok
      · simp only [show (decide (pos < 0) || decide (pos > endv) || decide (pos ≥ aU8VecLenTyped buf)) = false by
                     cases h : (decide (pos < 0) || decide (pos > endv) || decide (pos ≥ aU8VecLenTyped buf))
                     · rfl
                     · exact False.elim (hbad h),
                   Bool.false_eq_true, ↓reduceDIte] at hok
        have hlt : pos < endv := by
          simp only [Bool.or_eq_true, decide_eq_true_eq] at hbad; omega
        by_cases hst0 : asn1_checked_utf8_step_typed buf pos endv ≤ 0
        · simp only [hst0, ↓reduceDIte] at hok; cases hok
        · simp only [hst0, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, ↓reduceDIte] at hok
          have hs := asn1_utf8_step_sound buf pos endv hlt
          dsimp only at hs
          have hle := hs.2.1 (by omega)
          have hrec := ih buf (pos + asn1_checked_utf8_step_typed buf pos endv) endv (by omega) hok
          rcases hs.1 with h0 | h1 | h2 | h3 | h4
          · omega
          · rw [h1] at hrec
            have hsub : (endv - pos).toNat = (endv - (pos + 1)).toNat + 1 := by omega
            rw [hsub, bufSlice_cons_step]
            have hb := hs.2.2.1 h1
            exact ⟨by omega, Rfc3629Valid.one hb.1 hb.2 hrec.2⟩
          · rw [h2] at hrec
            have hsub : (endv - pos).toNat = (endv - (pos + 2)).toNat + 2 := by omega
            rw [hsub, bufSlice_cons_step, bufSlice_cons_step, show pos + 1 + 1 = pos + 2 by omega]
            have hb := hs.2.2.2.1 h2
            exact ⟨by omega, Rfc3629Valid.two hb.1 hb.2.1 hb.2.2 hrec.2⟩
          · rw [h3] at hrec
            have hsub : (endv - pos).toNat = (endv - (pos + 3)).toNat + 3 := by omega
            rw [hsub, bufSlice_cons_step, bufSlice_cons_step, bufSlice_cons_step,
                show pos + 1 + 1 = pos + 2 by omega, show pos + 2 + 1 = pos + 3 by omega]
            rcases hs.2.2.2.2.1 h3 with ⟨he, h1a, h1b, h2c⟩ | ⟨hm, h1c, h2c⟩ | ⟨he, h1a, h1b, h2c⟩
            · rw [he]; exact ⟨by omega, Rfc3629Valid.three_e0 h1a h1b h2c hrec.2⟩
            · exact ⟨by omega, Rfc3629Valid.three_mid hm h1c h2c hrec.2⟩
            · rw [he]; exact ⟨by omega, Rfc3629Valid.three_ed h1a h1b h2c hrec.2⟩
          · rw [h4] at hrec
            have hsub : (endv - pos).toNat = (endv - (pos + 4)).toNat + 4 := by omega
            rw [hsub, bufSlice_cons_step, bufSlice_cons_step, bufSlice_cons_step, bufSlice_cons_step,
                show pos + 1 + 1 = pos + 2 by omega, show pos + 2 + 1 = pos + 3 by omega,
                show pos + 3 + 1 = pos + 4 by omega]
            rcases hs.2.2.2.2.2 h4 with ⟨he, h1a, h1b, h2c, h3c⟩ | ⟨ha, hb, h1c, h2c, h3c⟩ | ⟨he, h1a, h1b, h2c, h3c⟩
            · rw [he]; exact ⟨by omega, Rfc3629Valid.four_f0 h1a h1b h2c h3c hrec.2⟩
            · exact ⟨by omega, Rfc3629Valid.four_mid ha hb h1c h2c h3c hrec.2⟩
            · rw [he]; exact ⟨by omega, Rfc3629Valid.four_f4 h1a h1b h2c h3c hrec.2⟩


theorem asn1_utf8_valid_iff_rfc3629 (buf : List Int) (pos n : Int) :
    asn1_checked_asn1_utf8_valid_p_typed buf pos n = true ↔
      0 ≤ pos ∧ 0 ≤ n ∧ pos + n ≤ aU8VecLenTyped buf ∧ Rfc3629Valid (bufSlice buf pos n.toNat) := by
  have utf8_loop_complete : ∀ (k : Nat) (buf : List Int) (pos endv rem : Int) (hrem : rem ≥ 0),
        0 ≤ pos → endv ≤ aU8VecLenTyped buf → pos + (k : Int) = endv → (k : Int) ≤ rem →
        Rfc3629Valid (bufSlice buf pos k) →
        asn1_checked_utf8_valid_loop_typed buf pos endv rem hrem = true := by
    intro k; induction k using Nat.strongRecOn with
    | _ k ih =>
      intro buf pos endv rem hrem hpos hend hpe hkrem hv
      cases k with
      | zero =>
        rw [asn1_checked_utf8_valid_loop_typed]
        simp only [show pos = endv by omega, ↓reduceDIte]
      | succ k' =>
        rw [asn1_checked_utf8_valid_loop_typed]
        have hbad : (decide (pos < 0) || decide (pos > endv) || decide (pos ≥ aU8VecLenTyped buf)) = false := by
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [show ¬ (pos = endv) by omega, show ¬ (rem ≤ 0) by omega, hbad, Bool.false_eq_true, ↓reduceDIte]
        generalize hxs : bufSlice buf pos (k' + 1) = xs at hv
        rw [bufSlice_cons_step] at hxs
        cases hv with
        | nil => cases hxs
        | one hb0 hb1 hrest =>
          injection hxs with heq0 hrest_eq
          rw [← heq0] at hb0 hb1
          have hstep : asn1_checked_utf8_step_typed buf pos endv = 1 := by
            unfold asn1_checked_utf8_step_typed
            simp only [show (decide (asn1_checked_get_u8_typed buf pos ≥ 0) && decide (asn1_checked_get_u8_typed buf pos ≤ 127)) = true by
                         simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
          simp only [hstep, show ¬ ((1 : Int) ≤ 0) by omega, ↓reduceDIte]
          rw [← hrest_eq] at hrest
          exact ih k' (by omega) buf (pos + 1) endv (rem - 1) (by omega) (by omega) hend (by omega) (by omega) hrest
        | two hb0 hb1 ht1 hrest =>
          injection hxs with heq0 hxs1
          cases k' with
          | zero => cases hxs1
          | succ k2 =>
            rw [bufSlice_cons_step] at hxs1
            injection hxs1 with heq1 hrest_eq
            rw [← heq0] at hb0 hb1; rw [← heq1] at ht1
            have hstep : asn1_checked_utf8_step_typed buf pos endv = 2 := by
              unfold asn1_checked_utf8_step_typed
              simp only [show (decide (asn1_checked_get_u8_typed buf pos ≥ 0) && decide (asn1_checked_get_u8_typed buf pos ≤ 127)) = false by
                           simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                         show (decide (asn1_checked_get_u8_typed buf pos ≥ 194) && decide (asn1_checked_get_u8_typed buf pos ≤ 223)) = true by
                           simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                         show pos + 2 ≤ endv by omega, (utf8_cont_iff _).2 ht1, Bool.false_eq_true, ↓reduceDIte]
            simp only [hstep, show ¬ ((2 : Int) ≤ 0) by omega, ↓reduceDIte]
            rw [← hrest_eq, show pos + 1 + 1 = pos + 2 by omega] at hrest
            exact ih k2 (by omega) buf (pos + 2) endv (rem - 1) (by omega) (by omega) hend (by omega) (by omega) hrest
        | three_e0 h1a h1b ht2 hrest =>
          injection hxs with heq0 hxs1
          cases k' with
          | zero => cases hxs1
          | succ k2 =>
            rw [bufSlice_cons_step] at hxs1; injection hxs1 with heq1 hxs2
            cases k2 with
            | zero => cases hxs2
            | succ k3 =>
              rw [bufSlice_cons_step] at hxs2; injection hxs2 with heq2 hrest_eq
              rw [← heq1] at h1a h1b; rw [← heq2, show pos + 1 + 1 = pos + 2 by omega] at ht2
              have hstep : asn1_checked_utf8_step_typed buf pos endv = 3 := by
                unfold asn1_checked_utf8_step_typed
                simp only [heq0, show (decide ((224 : Int) ≥ 0) && decide ((224 : Int) ≤ 127)) = false by decide,
                           show (decide ((224 : Int) ≥ 194) && decide ((224 : Int) ≤ 223)) = false by decide,
                           show pos + 3 ≤ endv by omega,
                           show (decide (asn1_checked_get_u8_typed buf (pos + 1) ≥ 160) && decide (asn1_checked_get_u8_typed buf (pos + 1) ≤ 191)) = true by
                             simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                           (utf8_cont_iff _).2 ht2, Bool.false_eq_true, ↓reduceDIte]
              simp only [hstep, show ¬ ((3 : Int) ≤ 0) by omega, ↓reduceDIte]
              rw [← hrest_eq, show pos + 1 + 1 + 1 = pos + 3 by omega] at hrest
              exact ih k3 (by omega) buf (pos + 3) endv (rem - 1) (by omega) (by omega) hend (by omega) (by omega) hrest
        | three_mid hm ht1 ht2 hrest =>
          injection hxs with heq0 hxs1
          cases k' with
          | zero => cases hxs1
          | succ k2 =>
            rw [bufSlice_cons_step] at hxs1; injection hxs1 with heq1 hxs2
            cases k2 with
            | zero => cases hxs2
            | succ k3 =>
              rw [bufSlice_cons_step] at hxs2; injection hxs2 with heq2 hrest_eq
              rw [← heq0] at hm; rw [← heq1] at ht1; rw [← heq2, show pos + 1 + 1 = pos + 2 by omega] at ht2
              have hstep : asn1_checked_utf8_step_typed buf pos endv = 3 := by
                unfold asn1_checked_utf8_step_typed
                simp only [show (decide (asn1_checked_get_u8_typed buf pos ≥ 0) && decide (asn1_checked_get_u8_typed buf pos ≤ 127)) = false by
                             simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                           show (decide (asn1_checked_get_u8_typed buf pos ≥ 194) && decide (asn1_checked_get_u8_typed buf pos ≤ 223)) = false by
                             simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                           show ¬ (asn1_checked_get_u8_typed buf pos = 224) by omega,
                           show ((decide (asn1_checked_get_u8_typed buf pos ≥ 225) && decide (asn1_checked_get_u8_typed buf pos ≤ 236)) ||
                                 (decide (asn1_checked_get_u8_typed buf pos ≥ 238) && decide (asn1_checked_get_u8_typed buf pos ≤ 239))) = true by
                             simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]; exact hm,
                           show pos + 3 ≤ endv by omega, (utf8_cont_iff _).2 ht1, (utf8_cont_iff _).2 ht2,
                           Bool.false_eq_true, ↓reduceDIte]
              simp only [hstep, show ¬ ((3 : Int) ≤ 0) by omega, ↓reduceDIte]
              rw [← hrest_eq, show pos + 1 + 1 + 1 = pos + 3 by omega] at hrest
              exact ih k3 (by omega) buf (pos + 3) endv (rem - 1) (by omega) (by omega) hend (by omega) (by omega) hrest
        | three_ed h1a h1b ht2 hrest =>
          injection hxs with heq0 hxs1
          cases k' with
          | zero => cases hxs1
          | succ k2 =>
            rw [bufSlice_cons_step] at hxs1; injection hxs1 with heq1 hxs2
            cases k2 with
            | zero => cases hxs2
            | succ k3 =>
              rw [bufSlice_cons_step] at hxs2; injection hxs2 with heq2 hrest_eq
              rw [← heq1] at h1a h1b; rw [← heq2, show pos + 1 + 1 = pos + 2 by omega] at ht2
              have hstep : asn1_checked_utf8_step_typed buf pos endv = 3 := by
                unfold asn1_checked_utf8_step_typed
                simp only [heq0, show (decide ((237 : Int) ≥ 0) && decide ((237 : Int) ≤ 127)) = false by decide,
                           show (decide ((237 : Int) ≥ 194) && decide ((237 : Int) ≤ 223)) = false by decide,
                           show ¬ ((237 : Int) = 224) by decide,
                           show ((decide ((237 : Int) ≥ 225) && decide ((237 : Int) ≤ 236)) ||
                                 (decide ((237 : Int) ≥ 238) && decide ((237 : Int) ≤ 239))) = false by decide,
                           show pos + 3 ≤ endv by omega,
                           show (decide (asn1_checked_get_u8_typed buf (pos + 1) ≥ 128) && decide (asn1_checked_get_u8_typed buf (pos + 1) ≤ 159)) = true by
                             simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                           (utf8_cont_iff _).2 ht2, Bool.false_eq_true, ↓reduceDIte]
              simp only [hstep, show ¬ ((3 : Int) ≤ 0) by omega, ↓reduceDIte]
              rw [← hrest_eq, show pos + 1 + 1 + 1 = pos + 3 by omega] at hrest
              exact ih k3 (by omega) buf (pos + 3) endv (rem - 1) (by omega) (by omega) hend (by omega) (by omega) hrest
        | four_f0 h1a h1b ht2 ht3 hrest =>
          injection hxs with heq0 hxs1
          cases k' with
          | zero => cases hxs1
          | succ k2 =>
            rw [bufSlice_cons_step] at hxs1; injection hxs1 with heq1 hxs2
            cases k2 with
            | zero => cases hxs2
            | succ k3 =>
              rw [bufSlice_cons_step] at hxs2; injection hxs2 with heq2 hxs3
              cases k3 with
              | zero => cases hxs3
              | succ k4 =>
                rw [bufSlice_cons_step] at hxs3; injection hxs3 with heq3 hrest_eq
                rw [← heq1] at h1a h1b
                rw [← heq2, show pos + 1 + 1 = pos + 2 by omega] at ht2
                rw [← heq3, show pos + 1 + 1 + 1 = pos + 3 by omega] at ht3
                have hstep : asn1_checked_utf8_step_typed buf pos endv = 4 := by
                  unfold asn1_checked_utf8_step_typed
                  simp only [heq0, show (decide ((240 : Int) ≥ 0) && decide ((240 : Int) ≤ 127)) = false by decide,
                             show (decide ((240 : Int) ≥ 194) && decide ((240 : Int) ≤ 223)) = false by decide,
                             show ¬ ((240 : Int) = 224) by decide,
                             show ((decide ((240 : Int) ≥ 225) && decide ((240 : Int) ≤ 236)) ||
                                   (decide ((240 : Int) ≥ 238) && decide ((240 : Int) ≤ 239))) = false by decide,
                             show ¬ ((240 : Int) = 237) by decide,
                             show pos + 4 ≤ endv by omega,
                             show (decide (asn1_checked_get_u8_typed buf (pos + 1) ≥ 144) && decide (asn1_checked_get_u8_typed buf (pos + 1) ≤ 191)) = true by
                               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                             (utf8_cont_iff _).2 ht2, (utf8_cont_iff _).2 ht3, Bool.false_eq_true, ↓reduceDIte]
                simp only [hstep, show ¬ ((4 : Int) ≤ 0) by omega, ↓reduceDIte]
                rw [← hrest_eq, show pos + 1 + 1 + 1 + 1 = pos + 4 by omega] at hrest
                exact ih k4 (by omega) buf (pos + 4) endv (rem - 1) (by omega) (by omega) hend (by omega) (by omega) hrest
        | four_mid ha hb ht1 ht2 ht3 hrest =>
          injection hxs with heq0 hxs1
          cases k' with
          | zero => cases hxs1
          | succ k2 =>
            rw [bufSlice_cons_step] at hxs1; injection hxs1 with heq1 hxs2
            cases k2 with
            | zero => cases hxs2
            | succ k3 =>
              rw [bufSlice_cons_step] at hxs2; injection hxs2 with heq2 hxs3
              cases k3 with
              | zero => cases hxs3
              | succ k4 =>
                rw [bufSlice_cons_step] at hxs3; injection hxs3 with heq3 hrest_eq
                rw [← heq0] at ha hb; rw [← heq1] at ht1
                rw [← heq2, show pos + 1 + 1 = pos + 2 by omega] at ht2
                rw [← heq3, show pos + 1 + 1 + 1 = pos + 3 by omega] at ht3
                have hstep : asn1_checked_utf8_step_typed buf pos endv = 4 := by
                  unfold asn1_checked_utf8_step_typed
                  simp only [show (decide (asn1_checked_get_u8_typed buf pos ≥ 0) && decide (asn1_checked_get_u8_typed buf pos ≤ 127)) = false by
                               simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                             show (decide (asn1_checked_get_u8_typed buf pos ≥ 194) && decide (asn1_checked_get_u8_typed buf pos ≤ 223)) = false by
                               simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                             show ¬ (asn1_checked_get_u8_typed buf pos = 224) by omega,
                             show ((decide (asn1_checked_get_u8_typed buf pos ≥ 225) && decide (asn1_checked_get_u8_typed buf pos ≤ 236)) ||
                                   (decide (asn1_checked_get_u8_typed buf pos ≥ 238) && decide (asn1_checked_get_u8_typed buf pos ≤ 239))) = false by
                               simp only [Bool.or_eq_false_iff, Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                             show ¬ (asn1_checked_get_u8_typed buf pos = 237) by omega,
                             show ¬ (asn1_checked_get_u8_typed buf pos = 240) by omega,
                             show (decide (asn1_checked_get_u8_typed buf pos ≥ 241) && decide (asn1_checked_get_u8_typed buf pos ≤ 243)) = true by
                               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                             show pos + 4 ≤ endv by omega, (utf8_cont_iff _).2 ht1, (utf8_cont_iff _).2 ht2, (utf8_cont_iff _).2 ht3,
                             Bool.false_eq_true, ↓reduceDIte]
                simp only [hstep, show ¬ ((4 : Int) ≤ 0) by omega, ↓reduceDIte]
                rw [← hrest_eq, show pos + 1 + 1 + 1 + 1 = pos + 4 by omega] at hrest
                exact ih k4 (by omega) buf (pos + 4) endv (rem - 1) (by omega) (by omega) hend (by omega) (by omega) hrest
        | four_f4 h1a h1b ht2 ht3 hrest =>
          injection hxs with heq0 hxs1
          cases k' with
          | zero => cases hxs1
          | succ k2 =>
            rw [bufSlice_cons_step] at hxs1; injection hxs1 with heq1 hxs2
            cases k2 with
            | zero => cases hxs2
            | succ k3 =>
              rw [bufSlice_cons_step] at hxs2; injection hxs2 with heq2 hxs3
              cases k3 with
              | zero => cases hxs3
              | succ k4 =>
                rw [bufSlice_cons_step] at hxs3; injection hxs3 with heq3 hrest_eq
                rw [← heq1] at h1a h1b
                rw [← heq2, show pos + 1 + 1 = pos + 2 by omega] at ht2
                rw [← heq3, show pos + 1 + 1 + 1 = pos + 3 by omega] at ht3
                have hstep : asn1_checked_utf8_step_typed buf pos endv = 4 := by
                  unfold asn1_checked_utf8_step_typed
                  simp only [heq0, show (decide ((244 : Int) ≥ 0) && decide ((244 : Int) ≤ 127)) = false by decide,
                             show (decide ((244 : Int) ≥ 194) && decide ((244 : Int) ≤ 223)) = false by decide,
                             show ¬ ((244 : Int) = 224) by decide,
                             show ((decide ((244 : Int) ≥ 225) && decide ((244 : Int) ≤ 236)) ||
                                   (decide ((244 : Int) ≥ 238) && decide ((244 : Int) ≤ 239))) = false by decide,
                             show ¬ ((244 : Int) = 237) by decide,
                             show ¬ ((244 : Int) = 240) by decide,
                             show (decide ((244 : Int) ≥ 241) && decide ((244 : Int) ≤ 243)) = false by decide,
                             show pos + 4 ≤ endv by omega,
                             show (decide (asn1_checked_get_u8_typed buf (pos + 1) ≥ 128) && decide (asn1_checked_get_u8_typed buf (pos + 1) ≤ 143)) = true by
                               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                             (utf8_cont_iff _).2 ht2, (utf8_cont_iff _).2 ht3, Bool.false_eq_true, ↓reduceDIte]
                simp only [hstep, show ¬ ((4 : Int) ≤ 0) by omega, ↓reduceDIte]
                rw [← hrest_eq, show pos + 1 + 1 + 1 + 1 = pos + 4 by omega] at hrest
                exact ih k4 (by omega) buf (pos + 4) endv (rem - 1) (by omega) (by omega) hend (by omega) (by omega) hrest
  unfold asn1_checked_asn1_utf8_valid_p_typed
  have hln := u8Len_nonneg buf
  by_cases hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = true
  · have hs := (check_span_iff _ _ _).1 hsp
    simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    have hmn : (n.toNat : Int) = n := by omega
    constructor
    · intro hok
      have hloop : asn1_checked_utf8_valid_loop_typed buf pos (pos + n) (n.toNat : Int) (by omega) = true := by
        simpa [hmn] using hok
      have h := utf8_loop_sound n.toNat buf pos (pos + n) (by omega) hloop
      rw [show pos + n - pos = n by omega] at h
      exact ⟨hs.2.1, hs.2.2.2.1, by omega, h.2⟩
    · intro ⟨_, _, _, hv⟩
      exact utf8_loop_complete n.toNat buf pos (pos + n) n (by omega) hs.2.1 (by omega) (by omega) (by omega) hv
  · simp only [show asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = false by
                 cases h : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n
                 · rfl
                 · exact False.elim (hsp h),
               Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
    intro ⟨h0, h1, h2, _⟩
    exact hsp ((check_span_iff _ _ _).2 ⟨hln, h0, by omega, h1, by omega⟩)

theorem asn1_printable_char_exact (b : Int) :
    asn1_checked_asn1_printable_char_p_typed b = true ↔ x690PrintableCharSpec b := by
  unfold asn1_checked_asn1_printable_char_p_typed x690PrintableCharSpec
  simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  constructor <;> intro h <;> omega

private theorem printable_loop_iff (m : Nat) :
    ∀ (buf : List Int) (pos endv : Int) (hrem : (m : Int) ≥ 0),
      endv - pos = (m : Int) →
      (asn1_checked_printable_loop_typed buf pos endv (m : Int) hrem = true ↔
        ∀ i, pos ≤ i → i < endv → x690PrintableCharSpec (asn1_checked_get_u8_typed buf i)) := by
  induction m with
  | zero =>
    intro buf pos endv hrem heq
    rw [asn1_checked_printable_loop_typed]
    simp only [show pos = endv by omega, ↓reduceDIte, true_iff]
    intro i hi0 hi1; omega
  | succ m ih =>
    intro buf pos endv hrem heq
    rw [asn1_checked_printable_loop_typed]
    simp only [show ¬ (pos = endv) by omega, show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega,
               show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, ↓reduceDIte]
    by_cases hp : asn1_checked_asn1_printable_char_p_typed (asn1_checked_get_u8_typed buf pos) = true
    · simp only [hp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      rw [ih buf (pos + 1) endv (by omega) (by omega)]
      have hpc := (asn1_printable_char_exact _).1 hp
      constructor
      · intro h i hi0 hi1
        by_cases hip : i = pos
        · subst hip; exact hpc
        · exact h i (by omega) hi1
      · intro h i hi0 hi1; exact h i (by omega) hi1
    · simp only [show asn1_checked_asn1_printable_char_p_typed (asn1_checked_get_u8_typed buf pos) = false by
                   cases h : asn1_checked_asn1_printable_char_p_typed (asn1_checked_get_u8_typed buf pos)
                   · rfl
                   · exact False.elim (hp h),
                 Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
      intro h; exact hp ((asn1_printable_char_exact _).2 (h pos (by omega) (by omega)))

theorem asn1_printable_valid_exact (buf : List Int) (pos n : Int) :
    asn1_checked_asn1_printable_valid_p_typed buf pos n = true ↔
      0 ≤ pos ∧ 0 ≤ n ∧ pos + n ≤ aU8VecLenTyped buf ∧
      ∀ i, pos ≤ i → i < pos + n → x690PrintableCharSpec (asn1_checked_get_u8_typed buf i) := by
  unfold asn1_checked_asn1_printable_valid_p_typed
  have hln := u8Len_nonneg buf
  by_cases hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = true
  · have hs := (check_span_iff _ _ _).1 hsp
    simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    have hmn : (n.toNat : Int) = n := by omega
    have hloop := printable_loop_iff n.toNat buf pos (pos + n) (by omega) (by omega)
    have heq : asn1_checked_printable_loop_typed buf pos (pos + n) n (by omega) =
        asn1_checked_printable_loop_typed buf pos (pos + n) (n.toNat : Int) (by omega) := by
      congr 1; omega
    rw [heq, hloop]
    exact ⟨fun h => ⟨hs.2.1, hs.2.2.2.1, by omega, h⟩, fun h => h.2.2.2⟩
  · simp only [show asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = false by
                 cases h : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n
                 · rfl
                 · exact False.elim (hsp h),
               Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
    intro ⟨h0, h1, h2, _⟩
    exact hsp ((check_span_iff _ _ _).2 ⟨hln, h0, by omega, h1, by omega⟩)

theorem asn1_ia5_valid_exact (buf : List Int) (pos n : Int) :
    asn1_checked_asn1_ia5_valid_p_typed buf pos n = true ↔
      0 ≤ pos ∧ 0 ≤ n ∧ pos + n ≤ aU8VecLenTyped buf ∧
      ∀ i, pos ≤ i → i < pos + n → asn1_checked_get_u8_typed buf i ≤ 127 := by
  have ia5_loop_iff : ∀ (m : Nat) (buf : List Int) (pos endv : Int) (hrem : (m : Int) ≥ 0),
      endv - pos = (m : Int) →
      (asn1_checked_ia5_loop_typed buf pos endv (m : Int) hrem = true ↔
        ∀ i, pos ≤ i → i < endv → asn1_checked_get_u8_typed buf i ≤ 127) := by
    intro m; induction m with
    | zero =>
      intro buf pos endv hrem heq
      rw [asn1_checked_ia5_loop_typed]
      simp only [show pos = endv by omega, ↓reduceDIte, true_iff]
      intro i hi0 hi1; omega
    | succ m ih =>
      intro buf pos endv hrem heq
      rw [asn1_checked_ia5_loop_typed]
      simp only [show ¬ (pos = endv) by omega, show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega,
                 show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, ↓reduceDIte]
      by_cases hgt : asn1_checked_get_u8_typed buf pos > 127
      · simp only [hgt, ↓reduceDIte, Bool.false_eq_true, false_iff]
        intro h; have := h pos (by omega) (by omega); omega
      · simp only [hgt, ↓reduceDIte]
        rw [ih buf (pos + 1) endv (by omega) (by omega)]
        constructor
        · intro h i hi0 hi1
          by_cases hip : i = pos
          · subst hip; omega
          · exact h i (by omega) hi1
        · intro h i hi0 hi1; exact h i (by omega) hi1
  unfold asn1_checked_asn1_ia5_valid_p_typed
  have hln := u8Len_nonneg buf
  by_cases hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = true
  · have hs := (check_span_iff _ _ _).1 hsp
    simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    have hmn : (n.toNat : Int) = n := by omega
    have hloop := ia5_loop_iff n.toNat buf pos (pos + n) (by omega) (by omega)
    have heq : asn1_checked_ia5_loop_typed buf pos (pos + n) n (by omega) =
        asn1_checked_ia5_loop_typed buf pos (pos + n) (n.toNat : Int) (by omega) := by
      congr 1; omega
    rw [heq, hloop]
    exact ⟨fun h => ⟨hs.2.1, hs.2.2.2.1, by omega, h⟩, fun h => h.2.2.2⟩
  · simp only [show asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = false by
                 cases h : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n
                 · rfl
                 · exact False.elim (hsp h),
               Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
    intro ⟨h0, h1, h2, _⟩
    exact hsp ((check_span_iff _ _ _).2 ⟨hln, h0, by omega, h1, by omega⟩)

theorem asn1_days_in_month_exact (year month : Int) :
    asn1_checked_asn1_days_in_month_typed year month = x690DaysInMonth year month := by
  unfold asn1_checked_asn1_days_in_month_typed x690DaysInMonth
  rw [fmod_pos_eq year 4 (by omega), fmod_pos_eq year 100 (by omega), fmod_pos_eq year 400 (by omega)]
  by_cases h31 : month = 1 ∨ month = 3 ∨ month = 5 ∨ month = 7 ∨ month = 8 ∨ month = 10 ∨ month = 12
  · have hc : ((((((decide (month = 1) || decide (month = 3)) || decide (month = 5)) || decide (month = 7)) ||
                 decide (month = 8)) || decide (month = 10)) || decide (month = 12)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, h31, ↓reduceDIte, ↓reduceIte]
  · have hc : ((((((decide (month = 1) || decide (month = 3)) || decide (month = 5)) || decide (month = 7)) ||
                 decide (month = 8)) || decide (month = 10)) || decide (month = 12)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, h31, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
    by_cases h30 : month = 4 ∨ month = 6 ∨ month = 9 ∨ month = 11
    · have hc2 : (((decide (month = 4) || decide (month = 6)) || decide (month = 9)) || decide (month = 11)) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [hc2, h30, ↓reduceDIte, ↓reduceIte]
    · have hc2 : (((decide (month = 4) || decide (month = 6)) || decide (month = 9)) || decide (month = 11)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hc2, h30, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
      by_cases h2 : month = 2
      · subst h2; simp only [↓reduceDIte, ↓reduceIte]
        by_cases hl : (year % 4 = 0 ∧ year % 100 ≠ 0) ∨ year % 400 = 0
        · have hcl : ((decide (year % 4 = 0) && !decide (year % 100 = 0)) || decide (year % 400 = 0)) = true := by
            simp only [Bool.or_eq_true, Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]
            exact hl
          simp only [hcl, hl, ↓reduceDIte, ↓reduceIte]
        · have hcl : ((decide (year % 4 = 0) && !decide (year % 100 = 0)) || decide (year % 400 = 0)) = false := by
            simp only [Bool.or_eq_false_iff, Bool.and_eq_false_iff, Bool.not_eq_false', decide_eq_true_eq, decide_eq_false_iff_not]
            constructor
            · by_cases h4 : year % 4 = 0
              · by_cases h100 : year % 100 = 0
                · exact Or.inr h100
                · exact False.elim (hl (Or.inl ⟨h4, h100⟩))
              · exact Or.inl h4
            · intro h400; exact hl (Or.inr h400)
          simp only [hcl, hl, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
      · simp only [h2, ↓reduceDIte, ↓reduceIte]

private theorem digit_iff (b : Int) :
    asn1_checked_digit_p_typed b = true ↔ 48 ≤ b ∧ b ≤ 57 := by
  unfold asn1_checked_digit_p_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq]

theorem asn1_parse_2d_exact (buf : List Int) (pos : Int) :
    asn1_checked_parse_2d_typed buf pos = parse2dSpec buf pos := by
  unfold asn1_checked_parse_2d_typed parse2dSpec
  dsimp only
  by_cases ha : 48 ≤ asn1_checked_get_u8_typed buf pos ∧ asn1_checked_get_u8_typed buf pos ≤ 57
  · have hda := (digit_iff _).2 ha
    by_cases hb : 48 ≤ asn1_checked_get_u8_typed buf (pos + 1) ∧ asn1_checked_get_u8_typed buf (pos + 1) ≤ 57
    · have hdb := (digit_iff _).2 hb
      simp only [hda, hdb, ha, hb, and_self, ↓reduceDIte, ↓reduceIte]; omega
    · have hdbf : asn1_checked_digit_p_typed (asn1_checked_get_u8_typed buf (pos + 1)) = false := by
        cases h : asn1_checked_digit_p_typed (asn1_checked_get_u8_typed buf (pos + 1))
        · rfl
        · exact False.elim (hb ((digit_iff _).1 h))
      simp only [hda, hdbf, ha, hb, and_false, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
  · have hdaf : asn1_checked_digit_p_typed (asn1_checked_get_u8_typed buf pos) = false := by
      cases h : asn1_checked_digit_p_typed (asn1_checked_get_u8_typed buf pos)
      · rfl
      · exact False.elim (ha ((digit_iff _).1 h))
    simp only [hdaf, ha, false_and, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]

private theorem digits_loop_iff (m : Nat) :
    ∀ (buf : List Int) (pos endv : Int) (hrem : (m : Int) ≥ 0),
      endv - pos = (m : Int) →
      (asn1_checked_digits_loop_typed buf pos endv (m : Int) hrem = true ↔
        ∀ i, pos ≤ i → i < endv → 48 ≤ asn1_checked_get_u8_typed buf i ∧ asn1_checked_get_u8_typed buf i ≤ 57) := by
  induction m with
  | zero =>
    intro buf pos endv hrem heq
    rw [asn1_checked_digits_loop_typed]
    simp only [show pos = endv by omega, ↓reduceDIte, true_iff]
    intro i hi0 hi1; omega
  | succ m ih =>
    intro buf pos endv hrem heq
    rw [asn1_checked_digits_loop_typed]
    simp only [show ¬ (pos = endv) by omega, show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega,
               show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, ↓reduceDIte]
    by_cases hd : asn1_checked_digit_p_typed (asn1_checked_get_u8_typed buf pos) = true
    · simp only [hd, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      rw [ih buf (pos + 1) endv (by omega) (by omega)]
      have hdb := (digit_iff _).1 hd
      constructor
      · intro h i hi0 hi1
        by_cases hip : i = pos
        · subst hip; exact hdb
        · exact h i (by omega) hi1
      · intro h i hi0 hi1; exact h i (by omega) hi1
    · simp only [show asn1_checked_digit_p_typed (asn1_checked_get_u8_typed buf pos) = false by
                   cases h : asn1_checked_digit_p_typed (asn1_checked_get_u8_typed buf pos)
                   · rfl
                   · exact False.elim (hd h),
                 Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
      intro h; exact hd ((digit_iff _).2 (h pos (by omega) (by omega)))

private theorem date_time_ok_iff (year mo da hh mi ss : Int) :
    asn1_checked_date_time_ok_p_typed year mo da hh mi ss = true ↔
      0 < x690DaysInMonth year mo ∧ 1 ≤ da ∧ da ≤ x690DaysInMonth year mo ∧
      0 ≤ hh ∧ hh ≤ 23 ∧ 0 ≤ mi ∧ mi ≤ 59 ∧ 0 ≤ ss ∧ ss ≤ 59 := by
  unfold asn1_checked_date_time_ok_p_typed
  dsimp only
  rw [asn1_days_in_month_exact]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  constructor <;> intro h <;> omega

theorem asn1_utctime_valid_exact (buf : List Int) (pos n : Int) :
    asn1_checked_asn1_utctime_valid_p_typed buf pos n = true ↔
      n = 13 ∧ 0 ≤ pos ∧ pos + 13 ≤ aU8VecLenTyped buf ∧
      asn1_checked_get_u8_typed buf (pos + 12) = 90 ∧
      let yy := parse2dSpec buf pos
      let mo := parse2dSpec buf (pos + 2)
      let da := parse2dSpec buf (pos + 4)
      let hh := parse2dSpec buf (pos + 6)
      let mi := parse2dSpec buf (pos + 8)
      let ss := parse2dSpec buf (pos + 10)
      let yr := if yy < 50 then 2000 + yy else 1900 + yy
      0 ≤ yy ∧ 0 < x690DaysInMonth yr mo ∧ 1 ≤ da ∧ da ≤ x690DaysInMonth yr mo ∧
      0 ≤ hh ∧ hh ≤ 23 ∧ 0 ≤ mi ∧ mi ≤ 59 ∧ 0 ≤ ss ∧ ss ≤ 59 := by
  unfold asn1_checked_asn1_utctime_valid_p_typed
  have hln := u8Len_nonneg buf
  dsimp only
  simp only [asn1_parse_2d_exact]
  by_cases hn13 : n = 13
  · subst hn13
    simp only [decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    by_cases hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos 13 = true
    · have hs := (check_span_iff _ _ _).1 hsp
      simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      by_cases hz : asn1_checked_get_u8_typed buf (pos + 12) = 90
      · simp only [hz, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        by_cases hyy : parse2dSpec buf pos < 0
        · simp only [hyy, ↓reduceDIte, Bool.false_eq_true, false_iff]; omega
        · simp only [hyy, ↓reduceDIte, date_time_ok_iff]
          constructor
          · intro h; refine ⟨trivial, hs.2.1, by omega, trivial, by omega, ?_⟩
            by_cases h50 : parse2dSpec buf pos < 50 <;> simp only [h50, ↓reduceDIte, ↓reduceIte] at h ⊢ <;> exact h
          · intro ⟨_, _, _, _, _, h⟩
            by_cases h50 : parse2dSpec buf pos < 50 <;> simp only [h50, ↓reduceDIte, ↓reduceIte] at h ⊢ <;> exact h
      · simp only [show decide (asn1_checked_get_u8_typed buf (pos + 12) = 90) = false from decide_eq_false hz,
                   Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
        intro ⟨_, _, _, h, _⟩; exact hz h
    · simp only [show asn1_checked_check_span_typed (aU8VecLenTyped buf) pos 13 = false by
                   cases h : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos 13
                   · rfl
                   · exact False.elim (hsp h),
                 Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
      intro ⟨_, h0, h1, _⟩
      exact hsp ((check_span_iff _ _ _).2 ⟨hln, h0, by omega, by omega, by omega⟩)
  · simp only [show decide (n = 13) = false from decide_eq_false hn13,
               Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
    intro ⟨h, _⟩; exact hn13 h

theorem asn1_gentime_valid_exact (buf : List Int) (pos n : Int) :
    asn1_checked_asn1_gentime_valid_p_typed buf pos n = true ↔
      15 ≤ n ∧ 0 ≤ pos ∧ pos + n ≤ aU8VecLenTyped buf ∧
      asn1_checked_get_u8_typed buf (pos + (n - 1)) = 90 ∧
      let cc := parse2dSpec buf pos
      let yy := parse2dSpec buf (pos + 2)
      let mo := parse2dSpec buf (pos + 4)
      let da := parse2dSpec buf (pos + 6)
      let hh := parse2dSpec buf (pos + 8)
      let mi := parse2dSpec buf (pos + 10)
      let ss := parse2dSpec buf (pos + 12)
      let yr := cc * 100 + yy
      0 ≤ cc ∧ 0 ≤ yy ∧
      0 < x690DaysInMonth yr mo ∧ 1 ≤ da ∧ da ≤ x690DaysInMonth yr mo ∧
      0 ≤ hh ∧ hh ≤ 23 ∧ 0 ≤ mi ∧ mi ≤ 59 ∧ 0 ≤ ss ∧ ss ≤ 59 ∧
      (n = 15 ∨
       (17 ≤ n ∧ asn1_checked_get_u8_typed buf (pos + 14) = 46 ∧
        asn1_checked_get_u8_typed buf (pos + (n - 2)) ≠ 48 ∧
        ∀ i, pos + 15 ≤ i → i < pos + (n - 1) →
          48 ≤ asn1_checked_get_u8_typed buf i ∧ asn1_checked_get_u8_typed buf i ≤ 57)) := by
  unfold asn1_checked_asn1_gentime_valid_p_typed
  have hln := u8Len_nonneg buf
  dsimp only
  simp only [asn1_parse_2d_exact]
  by_cases hn : n < 15
  · simp only [hn, ↓reduceDIte, Bool.false_eq_true, false_iff]; omega
  · simp only [hn, ↓reduceDIte]
    by_cases hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = true
    · have hs := (check_span_iff _ _ _).1 hsp
      simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      by_cases hz : asn1_checked_get_u8_typed buf (pos + (n - 1)) = 90
      · simp only [hz, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        by_cases hcy : parse2dSpec buf pos < 0 ∨ parse2dSpec buf (pos + 2) < 0
        · have hc : (decide (parse2dSpec buf pos < 0) || decide (parse2dSpec buf (pos + 2) < 0)) = true := by
            simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hcy
          simp only [hc, ↓reduceDIte, Bool.false_eq_true, false_iff]; omega
        · have hc : (decide (parse2dSpec buf pos < 0) || decide (parse2dSpec buf (pos + 2) < 0)) = false := by
            simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
          simp only [hc, Bool.false_eq_true, ↓reduceDIte]
          by_cases hdt : asn1_checked_date_time_ok_p_typed
              (parse2dSpec buf pos * 100 + parse2dSpec buf (pos + 2))
              (parse2dSpec buf (pos + 4)) (parse2dSpec buf (pos + 6))
              (parse2dSpec buf (pos + 8)) (parse2dSpec buf (pos + 10))
              (parse2dSpec buf (pos + 12)) = true
          · simp only [hdt, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
            have hdt' := (date_time_ok_iff _ _ _ _ _ _).1 hdt
            by_cases hn15 : n = 15
            · simp only [hn15, ↓reduceDIte, true_iff]
              exact ⟨by omega, hs.2.1, by omega, trivial, by omega, by omega, hdt'.1, hdt'.2.1, hdt'.2.2.1,
                     hdt'.2.2.2.1, hdt'.2.2.2.2.1, hdt'.2.2.2.2.2.1, hdt'.2.2.2.2.2.2.1,
                     hdt'.2.2.2.2.2.2.2.1, hdt'.2.2.2.2.2.2.2.2, Or.inl trivial⟩
            · simp only [hn15, ↓reduceDIte]
              by_cases hn17 : n < 17
              · simp only [hn17, ↓reduceDIte, Bool.false_eq_true, false_iff]
                intro ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, hf⟩
                rcases hf with h15 | ⟨h17, _⟩
                · exact h15
                · omega
              · simp only [hn17, ↓reduceDIte]
                by_cases hdot : asn1_checked_get_u8_typed buf (pos + 14) = 46
                · simp only [hdot, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
                  by_cases ht0 : asn1_checked_get_u8_typed buf (pos + (n - 2)) = 48
                  · simp only [ht0, ↓reduceDIte, Bool.false_eq_true, false_iff]
                    intro ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, hf⟩
                    rcases hf with h15 | ⟨_, _, hne0, _⟩
                    · exact h15
                    · exact hne0 rfl
                  · simp only [ht0, ↓reduceDIte]
                    have hmn : ((n - 16).toNat : Int) = n - 16 := by omega
                    have hloop := digits_loop_iff (n - 16).toNat buf (pos + 15) (pos + (n - 1)) (by omega) (by omega)
                    have heq : asn1_checked_digits_loop_typed buf (pos + 15) (pos + (n - 1)) (n - 16) (by omega) =
                        asn1_checked_digits_loop_typed buf (pos + 15) (pos + (n - 1)) ((n - 16).toNat : Int) (by omega) := by
                      congr 1; omega
                    rw [heq, hloop]
                    constructor
                    · intro hdigs
                      exact ⟨by omega, hs.2.1, by omega, trivial, by omega, by omega, hdt'.1, hdt'.2.1, hdt'.2.2.1,
                             hdt'.2.2.2.1, hdt'.2.2.2.2.1, hdt'.2.2.2.2.2.1, hdt'.2.2.2.2.2.2.1,
                             hdt'.2.2.2.2.2.2.2.1, hdt'.2.2.2.2.2.2.2.2, Or.inr ⟨by omega, trivial, ht0, hdigs⟩⟩
                    · intro ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, hf⟩
                      rcases hf with h15 | ⟨_, _, _, hdigs⟩
                      · exact False.elim h15
                      · exact hdigs
                · simp only [show decide (asn1_checked_get_u8_typed buf (pos + 14) = 46) = false from decide_eq_false hdot,
                             Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
                  intro ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, hf⟩
                  rcases hf with h15 | ⟨_, hd, _, _⟩
                  · exact h15
                  · exact hdot hd
          · simp only [show asn1_checked_date_time_ok_p_typed
                         (parse2dSpec buf pos * 100 + parse2dSpec buf (pos + 2))
                         (parse2dSpec buf (pos + 4)) (parse2dSpec buf (pos + 6))
                         (parse2dSpec buf (pos + 8)) (parse2dSpec buf (pos + 10))
                         (parse2dSpec buf (pos + 12)) = false by
                         cases h : asn1_checked_date_time_ok_p_typed
                           (parse2dSpec buf pos * 100 + parse2dSpec buf (pos + 2))
                           (parse2dSpec buf (pos + 4)) (parse2dSpec buf (pos + 6))
                           (parse2dSpec buf (pos + 8)) (parse2dSpec buf (pos + 10))
                           (parse2dSpec buf (pos + 12))
                         · rfl
                         · exact False.elim (hdt h),
                       Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
            intro ⟨_, _, _, _, _, _, h1, h2, h3, h4, h5, h6, h7, h8, h9, _⟩
            exact hdt ((date_time_ok_iff _ _ _ _ _ _).2 ⟨h1, h2, h3, h4, h5, h6, h7, h8, h9⟩)
      · simp only [show decide (asn1_checked_get_u8_typed buf (pos + (n - 1)) = 90) = false from decide_eq_false hz,
                   Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
        intro ⟨_, _, _, h, _⟩; exact hz h
    · simp only [show asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = false by
                   cases h : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n
                   · rfl
                   · exact False.elim (hsp h),
                 Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
      intro ⟨h1, h2, h3, _⟩
      exact hsp ((check_span_iff _ _ _).2 ⟨hln, h2, by omega, by omega, by omega⟩)

/-- Independent textbook ITU-T X.690 DER primitive content validity predicate for universal tags
    (including `ENUMERATED` tag 10 via minimal two's-complement integer rules and `RELATIVE-OID`
    tag 13 via minimal base-128 subidentifier rules). -/
def DerPrimValid (buf : List Int) (cls tag pos n : Int) : Prop :=
  0 ≤ pos ∧ 0 ≤ n ∧ pos + n ≤ aU8VecLenTyped buf ∧
  (cls = 0 →
    (tag = 1 → n = 1 ∧ (asn1_checked_get_u8_typed buf pos = 0 ∨ asn1_checked_get_u8_typed buf pos = 255)) ∧
    ((tag = 2 ∨ tag = 10) →
      1 ≤ n ∧
      (n = 1 ∨
       (¬ (asn1_checked_get_u8_typed buf pos = 0 ∧ asn1_checked_get_u8_typed buf (pos + 1) < 128) ∧
        ¬ (asn1_checked_get_u8_typed buf pos = 255 ∧ asn1_checked_get_u8_typed buf (pos + 1) ≥ 128)))) ∧
    (tag = 3 →
      1 ≤ n ∧
      let unused := asn1_checked_get_u8_typed buf pos
      let last := asn1_checked_get_u8_typed buf (pos + (n - 1))
      unused ≤ 7 ∧ (n = 1 → unused = 0) ∧
      (n > 1 → unused > 0 → last % ((2 : Int) ^ unused.toNat) = 0)) ∧
    (tag = 5 → n = 0) ∧
    ((tag = 6 ∨ tag = 13) →
      1 ≤ n ∧
      asn1_checked_get_u8_typed buf (pos + n - 1) < 128 ∧
      asn1_checked_get_u8_typed buf pos ≠ 128 ∧
      (∀ i, pos ≤ i → i + 1 < pos + n →
        asn1_checked_get_u8_typed buf i < 128 → asn1_checked_get_u8_typed buf (i + 1) ≠ 128) ∧
      (∀ i, pos ≤ i → i + 9 ≤ pos + n →
        ∃ k, 0 ≤ k ∧ k < 9 ∧ asn1_checked_get_u8_typed buf (i + k) < 128)) ∧
    (tag = 12 → Rfc3629Valid (bufSlice buf pos n.toNat)) ∧
    (tag = 19 → ∀ i, pos ≤ i → i < pos + n → x690PrintableCharSpec (asn1_checked_get_u8_typed buf i)) ∧
    (tag = 22 → ∀ i, pos ≤ i → i < pos + n → asn1_checked_get_u8_typed buf i ≤ 127) ∧
    (tag = 23 →
      n = 13 ∧ asn1_checked_get_u8_typed buf (pos + 12) = 90 ∧
      let yy := parse2dSpec buf pos
      let mo := parse2dSpec buf (pos + 2)
      let da := parse2dSpec buf (pos + 4)
      let hh := parse2dSpec buf (pos + 6)
      let mi := parse2dSpec buf (pos + 8)
      let ss := parse2dSpec buf (pos + 10)
      let yr := if yy < 50 then 2000 + yy else 1900 + yy
      0 ≤ yy ∧ 0 < x690DaysInMonth yr mo ∧ 1 ≤ da ∧ da ≤ x690DaysInMonth yr mo ∧
      0 ≤ hh ∧ hh ≤ 23 ∧ 0 ≤ mi ∧ mi ≤ 59 ∧ 0 ≤ ss ∧ ss ≤ 59) ∧
    (tag = 24 →
      15 ≤ n ∧ asn1_checked_get_u8_typed buf (pos + (n - 1)) = 90 ∧
      let cc := parse2dSpec buf pos
      let yy := parse2dSpec buf (pos + 2)
      let mo := parse2dSpec buf (pos + 4)
      let da := parse2dSpec buf (pos + 6)
      let hh := parse2dSpec buf (pos + 8)
      let mi := parse2dSpec buf (pos + 10)
      let ss := parse2dSpec buf (pos + 12)
      let yr := cc * 100 + yy
      0 ≤ cc ∧ 0 ≤ yy ∧
      0 < x690DaysInMonth yr mo ∧ 1 ≤ da ∧ da ≤ x690DaysInMonth yr mo ∧
      0 ≤ hh ∧ hh ≤ 23 ∧ 0 ≤ mi ∧ mi ≤ 59 ∧ 0 ≤ ss ∧ ss ≤ 59 ∧
      (n = 15 ∨
       (17 ≤ n ∧ asn1_checked_get_u8_typed buf (pos + 14) = 46 ∧
        asn1_checked_get_u8_typed buf (pos + (n - 2)) ≠ 48 ∧
        ∀ i, pos + 15 ≤ i → i < pos + (n - 1) →
          48 ≤ asn1_checked_get_u8_typed buf i ∧ asn1_checked_get_u8_typed buf i ≤ 57))))

theorem asn1_prim_content_valid_exact (buf : List Int) (cls tag pos n : Int) :
    asn1_checked_asn1_prim_content_valid_p_typed buf cls tag pos n = true ↔
      0 ≤ pos ∧ 0 ≤ n ∧ pos + n ≤ aU8VecLenTyped buf ∧
      (cls = 0 →
        (tag = 1 → asn1_checked_asn1_bool_valid_p_typed buf pos n = true) ∧
        (tag = 2 → asn1_checked_asn1_int_valid_p_typed buf pos n = true) ∧
        (tag = 3 → asn1_checked_asn1_bitstring_valid_p_typed buf pos n = true) ∧
        (tag = 5 → asn1_checked_asn1_null_valid_p_typed buf pos n = true) ∧
        (tag = 6 → asn1_checked_asn1_oid_valid_p_typed buf pos n = true) ∧
        (tag = 10 → asn1_checked_asn1_int_valid_p_typed buf pos n = true) ∧
        (tag = 12 → asn1_checked_asn1_utf8_valid_p_typed buf pos n = true) ∧
        (tag = 13 → asn1_checked_asn1_oid_valid_p_typed buf pos n = true) ∧
        (tag = 19 → asn1_checked_asn1_printable_valid_p_typed buf pos n = true) ∧
        (tag = 22 → asn1_checked_asn1_ia5_valid_p_typed buf pos n = true) ∧
        (tag = 23 → asn1_checked_asn1_utctime_valid_p_typed buf pos n = true) ∧
        (tag = 24 → asn1_checked_asn1_gentime_valid_p_typed buf pos n = true)) := by
  unfold asn1_checked_asn1_prim_content_valid_p_typed
  have hln := u8Len_nonneg buf
  by_cases hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = true
  · have hs := (check_span_iff _ _ _).1 hsp
    simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    by_cases hcls : cls = 0
    · subst hcls
      simp only [decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      by_cases h1 : tag = 1
      · subst h1; simp only [↓reduceDIte]
        exact ⟨fun h => ⟨hs.2.1, hs.2.2.2.1, by omega, fun _ => ⟨fun _ => h, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega⟩⟩,
               fun h => (h.2.2.2 trivial).1 trivial⟩
      · by_cases h2 : tag = 2
        · subst h2; simp only [h1, ↓reduceDIte]
          exact ⟨fun h => ⟨hs.2.1, hs.2.2.2.1, by omega, fun _ => ⟨False.elim, fun _ => h, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega⟩⟩,
                 fun h => (h.2.2.2 trivial).2.1 trivial⟩
        · by_cases h3 : tag = 3
          · subst h3; simp only [h1, h2, ↓reduceDIte]
            exact ⟨fun h => ⟨hs.2.1, hs.2.2.2.1, by omega, fun _ => ⟨False.elim, False.elim, fun _ => h, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega⟩⟩,
                   fun h => (h.2.2.2 trivial).2.2.1 trivial⟩
          · by_cases h5 : tag = 5
            · subst h5; simp only [h1, h2, h3, ↓reduceDIte]
              exact ⟨fun h => ⟨hs.2.1, hs.2.2.2.1, by omega, fun _ => ⟨False.elim, False.elim, False.elim, fun _ => h, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega⟩⟩,
                     fun h => (h.2.2.2 trivial).2.2.2.1 trivial⟩
            · by_cases h6 : tag = 6
              · subst h6; simp only [h1, h2, h3, h5, ↓reduceDIte]
                exact ⟨fun h => ⟨hs.2.1, hs.2.2.2.1, by omega, fun _ => ⟨False.elim, False.elim, False.elim, False.elim, fun _ => h, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega⟩⟩,
                       fun h => (h.2.2.2 trivial).2.2.2.2.1 trivial⟩
              · by_cases h10 : tag = 10
                · subst h10; simp only [h1, h2, h3, h5, h6, ↓reduceDIte]
                  exact ⟨fun h => ⟨hs.2.1, hs.2.2.2.1, by omega, fun _ => ⟨False.elim, False.elim, False.elim, False.elim, False.elim, fun _ => h, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega⟩⟩,
                         fun h => (h.2.2.2 trivial).2.2.2.2.2.1 trivial⟩
                · by_cases h12 : tag = 12
                  · subst h12; simp only [h1, h2, h3, h5, h6, h10, ↓reduceDIte]
                    exact ⟨fun h => ⟨hs.2.1, hs.2.2.2.1, by omega, fun _ => ⟨False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, fun _ => h, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega⟩⟩,
                           fun h => (h.2.2.2 trivial).2.2.2.2.2.2.1 trivial⟩
                  · by_cases h13 : tag = 13
                    · subst h13; simp only [h1, h2, h3, h5, h6, h10, h12, ↓reduceDIte]
                      exact ⟨fun h => ⟨hs.2.1, hs.2.2.2.1, by omega, fun _ => ⟨False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, fun _ => h, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega⟩⟩,
                             fun h => (h.2.2.2 trivial).2.2.2.2.2.2.2.1 trivial⟩
                    · by_cases h19 : tag = 19
                      · subst h19; simp only [h1, h2, h3, h5, h6, h10, h12, h13, ↓reduceDIte]
                        exact ⟨fun h => ⟨hs.2.1, hs.2.2.2.1, by omega, fun _ => ⟨False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, fun _ => h, fun _ => by omega, fun _ => by omega, fun _ => by omega⟩⟩,
                               fun h => (h.2.2.2 trivial).2.2.2.2.2.2.2.2.1 trivial⟩
                      · by_cases h22 : tag = 22
                        · subst h22; simp only [h1, h2, h3, h5, h6, h10, h12, h13, h19, ↓reduceDIte]
                          exact ⟨fun h => ⟨hs.2.1, hs.2.2.2.1, by omega, fun _ => ⟨False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, fun _ => h, fun _ => by omega, fun _ => by omega⟩⟩,
                                 fun h => (h.2.2.2 trivial).2.2.2.2.2.2.2.2.2.1 trivial⟩
                        · by_cases h23 : tag = 23
                          · subst h23; simp only [h1, h2, h3, h5, h6, h10, h12, h13, h19, h22, ↓reduceDIte]
                            exact ⟨fun h => ⟨hs.2.1, hs.2.2.2.1, by omega, fun _ => ⟨False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, fun _ => h, fun _ => by omega⟩⟩,
                                   fun h => (h.2.2.2 trivial).2.2.2.2.2.2.2.2.2.2.1 trivial⟩
                          · by_cases h24 : tag = 24
                            · subst h24; simp only [h1, h2, h3, h5, h6, h10, h12, h13, h19, h22, h23, ↓reduceDIte]
                              exact ⟨fun h => ⟨hs.2.1, hs.2.2.2.1, by omega, fun _ => ⟨False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, fun _ => h⟩⟩,
                                     fun h => (h.2.2.2 trivial).2.2.2.2.2.2.2.2.2.2.2 trivial⟩
                            · simp only [h1, h2, h3, h5, h6, h10, h12, h13, h19, h22, h23, h24, ↓reduceDIte, true_iff]
                              exact ⟨hs.2.1, hs.2.2.2.1, by omega, fun _ => ⟨False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim, False.elim⟩⟩
    · simp only [show decide (cls = 0) = false from decide_eq_false hcls, Bool.not_false, ↓reduceDIte, true_iff]
      exact ⟨hs.2.1, hs.2.2.2.1, by omega, fun hc => False.elim (hcls hc)⟩
  · simp only [show asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = false by
                 cases h : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n
                 · rfl
                 · exact False.elim (hsp h),
               Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
    intro ⟨h0, h1, h2, _⟩
    exact hsp ((check_span_iff _ _ _).2 ⟨hln, h0, by omega, h1, by omega⟩)

theorem asn1_prim_content_valid_sound (buf : List Int) (cls tag pos n : Int)
    (hok : asn1_checked_asn1_prim_content_valid_p_typed buf cls tag pos n = true) :
    DerPrimValid buf cls tag pos n := by
  have hx := (asn1_prim_content_valid_exact buf cls tag pos n).1 hok
  rcases hx with ⟨hpos, hn, hfit, hu⟩
  refine ⟨hpos, hn, hfit, fun hcls => ?_⟩
  have h := hu hcls
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro ht; have hb := (asn1_bool_valid_exact buf pos n).1 (h.1 ht); exact ⟨hb.1, hb.2.2.2⟩
  · intro ht
    have hi := (asn1_int_valid_exact buf pos n).1 (by rcases ht with h2 | h10; exact h.2.1 h2; exact h.2.2.2.2.2.1 h10)
    exact ⟨hi.1, hi.2.2.2⟩
  · intro ht; have hbs := (asn1_bitstring_valid_exact buf pos n).1 (h.2.2.1 ht); exact ⟨hbs.1, hbs.2.2.2⟩
  · intro ht; exact ((asn1_null_valid_exact buf pos n).1 (h.2.2.2.1 ht)).1
  · intro ht
    have ho := asn1_oid_valid_sound buf pos n (by rcases ht with h6 | h13; exact h.2.2.2.2.1 h6; exact h.2.2.2.2.2.2.2.1 h13)
    exact ⟨ho.1, ho.2.2.2⟩
  · intro ht; exact ((asn1_utf8_valid_iff_rfc3629 buf pos n).1 (h.2.2.2.2.2.2.1 ht)).2.2.2
  · intro ht; exact ((asn1_printable_valid_exact buf pos n).1 (h.2.2.2.2.2.2.2.2.1 ht)).2.2.2
  · intro ht; exact ((asn1_ia5_valid_exact buf pos n).1 (h.2.2.2.2.2.2.2.2.2.1 ht)).2.2.2
  · intro ht
    have hu' := (asn1_utctime_valid_exact buf pos n).1 (h.2.2.2.2.2.2.2.2.2.2.1 ht)
    exact ⟨hu'.1, hu'.2.2.2⟩
  · intro ht
    have hg' := (asn1_gentime_valid_exact buf pos n).1 (h.2.2.2.2.2.2.2.2.2.2.2 ht)
    exact ⟨hg'.1, hg'.2.2.2⟩

/-! ## Section 5: Iterative Bounded-Stack DER Container Traversal & SET OF Ordering -/

theorem asn1_slice_le_iff (buf : List Int) (a aEnd b bEnd : Int) :
    asn1_checked_asn1_slice_le_p_typed buf a aEnd b bEnd = true ↔
      0 ≤ a ∧ a ≤ aEnd ∧ aEnd ≤ aU8VecLenTyped buf ∧
      0 ≤ b ∧ b ≤ bEnd ∧ bEnd ≤ aU8VecLenTyped buf ∧
      SliceLexLe (bufSlice buf a (aEnd - a).toNat) (bufSlice buf b (bEnd - b).toNat) := by
  have slice_le_loop_iff : ∀ (m : Nat) (buf : List Int) (a aEnd b bEnd : Int) (hrem : (m : Int) ≥ 0),
      a ≤ aEnd → b ≤ bEnd →
      (m : Int) = (if aEnd - a < bEnd - b then aEnd - a else bEnd - b) →
      (asn1_checked_slice_le_loop_typed buf a aEnd b bEnd (m : Int) hrem = true ↔
        SliceLexLe (bufSlice buf a (aEnd - a).toNat) (bufSlice buf b (bEnd - b).toNat)) := by
    intro m; induction m with
    | zero =>
      intro buf a aEnd b bEnd hrem ha hb hm
      rw [asn1_checked_slice_le_loop_typed]
      by_cases hae : a = aEnd
      · subst hae
        simp only [↓reduceDIte, Int.sub_self, Int.toNat_zero, bufSlice, true_iff]
        exact SliceLexLe.nil_left _
      · have hbe : b = bEnd := by split at hm <;> omega
        subst hbe
        simp only [hae, ↓reduceDIte, Int.sub_self, Int.toNat_zero, bufSlice, Bool.false_eq_true, false_iff]
        have hpos : (aEnd - a).toNat = (aEnd - a - 1).toNat + 1 := by omega
        rw [hpos, bufSlice_cons_step]
        intro h; cases h
    | succ m ih =>
      intro buf a aEnd b bEnd hrem ha hb hm
      have hlt_a : a < aEnd := by split at hm <;> omega
      have hlt_b : b < bEnd := by split at hm <;> omega
      rw [asn1_checked_slice_le_loop_typed]
      simp only [show ¬ (a = aEnd) by omega, show ¬ (b = bEnd) by omega,
                 show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega,
                 show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, ↓reduceDIte]
      have hsa : (aEnd - a).toNat = (aEnd - (a + 1)).toNat + 1 := by omega
      have hsb : (bEnd - b).toNat = (bEnd - (b + 1)).toNat + 1 := by omega
      rw [hsa, hsb, bufSlice_cons_step, bufSlice_cons_step]
      by_cases hlt : asn1_checked_get_u8_typed buf a < asn1_checked_get_u8_typed buf b
      · simp only [hlt, ↓reduceDIte, true_iff]
        exact SliceLexLe.lt_head hlt
      · simp only [hlt, ↓reduceDIte]
        by_cases hgt : asn1_checked_get_u8_typed buf a > asn1_checked_get_u8_typed buf b
        · simp only [hgt, ↓reduceDIte, Bool.false_eq_true, false_iff]
          generalize hba : asn1_checked_get_u8_typed buf a = ba at hgt ⊢
          generalize hbb : asn1_checked_get_u8_typed buf b = bb at hgt ⊢
          intro h; cases h with
          | lt_head h' => omega
          | eq_head _ => omega
        · simp only [hgt, ↓reduceDIte]
          have heq : asn1_checked_get_u8_typed buf a = asn1_checked_get_u8_typed buf b := by omega
          rw [heq, ih buf (a + 1) aEnd (b + 1) bEnd (by omega) (by omega) (by omega)
              (by split at hm <;> split <;> omega)]
          constructor
          · intro h; exact SliceLexLe.eq_head h
          · intro h; cases h with
            | lt_head h' => omega
            | eq_head h' => exact h'
  unfold asn1_checked_asn1_slice_le_p_typed
  dsimp only
  by_cases hbad : a < 0 ∨ aEnd < a ∨ aEnd > aU8VecLenTyped buf ∨ b < 0 ∨ bEnd < b ∨ bEnd > aU8VecLenTyped buf
  · have hc : (((((decide (a < 0) || decide (aEnd < a)) || decide (aEnd > aU8VecLenTyped buf)) ||
                 decide (b < 0)) || decide (bEnd < b)) || decide (bEnd > aU8VecLenTyped buf)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte, Bool.false_eq_true, false_iff]; omega
  · have hc : (((((decide (a < 0) || decide (aEnd < a)) || decide (aEnd > aU8VecLenTyped buf)) ||
                 decide (b < 0)) || decide (bEnd < b)) || decide (bEnd > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    generalize hm_eq : (if aEnd - a < bEnd - b then aEnd - a else bEnd - b) = mVal
    have hm0 : 0 ≤ mVal := by rw [← hm_eq]; split <;> omega
    have hmn : (mVal.toNat : Int) = mVal := by omega
    have hloop := slice_le_loop_iff mVal.toNat buf a aEnd b bEnd (by omega) (by omega) (by omega) (hmn.trans hm_eq.symm)
    have heq : asn1_checked_slice_le_loop_typed buf a aEnd b bEnd
        (if _h : aEnd - a < bEnd - b then aEnd - a else bEnd - b) (by split <;> omega) =
        asn1_checked_slice_le_loop_typed buf a aEnd b bEnd (mVal.toNat : Int) (by omega) := by
      congr 1; rw [hmn, ← hm_eq]; split <;> rfl
    rw [heq, hloop]
    exact ⟨fun h => ⟨by omega, by omega, by omega, by omega, by omega, by omega, h⟩,
           fun h => h.2.2.2.2.2.2⟩

theorem asn1_stack_len_exact (maxDepth : Int) :
    ((1 ≤ maxDepth ∧ maxDepth ≤ 128) → asn1_checked_asn1_stack_len_typed maxDepth = 4 + maxDepth * 4) ∧
    ((maxDepth < 1 ∨ maxDepth > 128) → asn1_checked_asn1_stack_len_typed maxDepth = -1) := by
  unfold asn1_checked_asn1_stack_len_typed
  constructor
  · intro ⟨h1, h2⟩
    simp only [show (decide (maxDepth ≥ 1) && decide (maxDepth ≤ 128)) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  · intro hbad
    simp only [show (decide (maxDepth ≥ 1) && decide (maxDepth ≤ 128)) = false by
                 simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, ↓reduceDIte]

private theorem st_get_set_same (st : List Int) (i v : Int)
    (hi0 : 0 ≤ i) (hi1 : i < aI64VecLenTyped st) :
    asn1_checked_st_get_typed (asn1_checked_st_set_typed st i v) i = v := by
  rw [st_set_eq st i v hi0 hi1, st_get_eq _ i hi0 (by rw [i64Len_set]; exact hi1),
      i64Ref_set_same st i v hi0 hi1]

private theorem st_get_set_ne (st : List Int) (i j v : Int)
    (hi0 : 0 ≤ i) (hi1 : i < aI64VecLenTyped st) (hj0 : 0 ≤ j) (hj1 : j < aI64VecLenTyped st) (hne : j ≠ i) :
    asn1_checked_st_get_typed (asn1_checked_st_set_typed st i v) j = asn1_checked_st_get_typed st j := by
  rw [st_set_eq st i v hi0 hi1, st_get_eq _ j hj0 (by rw [i64Len_set]; exact hj1),
      st_get_eq st j hj0 hj1, i64Ref_set_ne st i j v hi0 hj0 hne]

private theorem st_cont_gets (st : List Int) (npos ndepth nrem : Int)
    (hlen : 4 ≤ aI64VecLenTyped st) :
    aI64VecLenTyped (asn1_checked_st_cont_typed st npos ndepth nrem) = aI64VecLenTyped st ∧
    asn1_checked_st_get_typed (asn1_checked_st_cont_typed st npos ndepth nrem) 0 = 0 ∧
    asn1_checked_st_get_typed (asn1_checked_st_cont_typed st npos ndepth nrem) 1 = npos ∧
    asn1_checked_st_get_typed (asn1_checked_st_cont_typed st npos ndepth nrem) 2 = ndepth ∧
    asn1_checked_st_get_typed (asn1_checked_st_cont_typed st npos ndepth nrem) 3 = nrem ∧
    (∀ j, 4 ≤ j → j < aI64VecLenTyped st →
      asn1_checked_st_get_typed (asn1_checked_st_cont_typed st npos ndepth nrem) j =
        asn1_checked_st_get_typed st j) := by
  have hl := st_cont_len st npos ndepth nrem
  unfold asn1_checked_st_cont_typed
  dsimp only
  have hl0 : aI64VecLenTyped (asn1_checked_st_set_typed st 0 0) = aI64VecLenTyped st := st_set_len _ _ _
  have hl1 : aI64VecLenTyped (asn1_checked_st_set_typed (asn1_checked_st_set_typed st 0 0) 1 npos) = aI64VecLenTyped st := by
    rw [st_set_len, hl0]
  have hl2 : aI64VecLenTyped (asn1_checked_st_set_typed (asn1_checked_st_set_typed (asn1_checked_st_set_typed st 0 0) 1 npos) 2 ndepth) = aI64VecLenTyped st := by
    rw [st_set_len, hl1]
  refine ⟨hl, ?_, ?_, ?_, ?_, ?_⟩
  · rw [st_get_set_ne _ 3 0 _ (by omega) (by omega) (by omega) (by omega) (by omega),
        st_get_set_ne _ 2 0 _ (by omega) (by omega) (by omega) (by omega) (by omega),
        st_get_set_ne _ 1 0 _ (by omega) (by omega) (by omega) (by omega) (by omega),
        st_get_set_same _ 0 0 (by omega) (by omega)]
  · rw [st_get_set_ne _ 3 1 _ (by omega) (by omega) (by omega) (by omega) (by omega),
        st_get_set_ne _ 2 1 _ (by omega) (by omega) (by omega) (by omega) (by omega),
        st_get_set_same _ 1 npos (by omega) (by omega)]
  · rw [st_get_set_ne _ 3 2 _ (by omega) (by omega) (by omega) (by omega) (by omega),
        st_get_set_same _ 2 ndepth (by omega) (by omega)]
  · rw [st_get_set_same _ 3 nrem (by omega) (by omega)]
  · intro j hj0 hj1
    rw [st_get_set_ne _ 3 j _ (by omega) (by omega) (by omega) (by omega) (by omega),
        st_get_set_ne _ 2 j _ (by omega) (by omega) (by omega) (by omega) (by omega),
        st_get_set_ne _ 1 j _ (by omega) (by omega) (by omega) (by omega) (by omega),
        st_get_set_ne _ 0 j _ (by omega) (by omega) (by omega) (by omega) (by omega)]

private theorem push_frame_gets (st : List Int) (d fend isSet ps pe : Int)
    (hd0 : 0 ≤ d) (hfit : 4 + d * 4 + 4 ≤ aI64VecLenTyped st) :
    aI64VecLenTyped (asn1_checked_push_frame_typed st d fend isSet ps pe) = aI64VecLenTyped st ∧
    asn1_checked_st_get_typed (asn1_checked_push_frame_typed st d fend isSet ps pe) (4 + d * 4) = fend ∧
    asn1_checked_st_get_typed (asn1_checked_push_frame_typed st d fend isSet ps pe) (4 + d * 4 + 1) = isSet ∧
    asn1_checked_st_get_typed (asn1_checked_push_frame_typed st d fend isSet ps pe) (4 + d * 4 + 2) = ps ∧
    asn1_checked_st_get_typed (asn1_checked_push_frame_typed st d fend isSet ps pe) (4 + d * 4 + 3) = pe ∧
    (∀ j, 0 ≤ j → j < aI64VecLenTyped st → (j < 4 + d * 4 ∨ 4 + d * 4 + 4 ≤ j) →
      asn1_checked_st_get_typed (asn1_checked_push_frame_typed st d fend isSet ps pe) j =
        asn1_checked_st_get_typed st j) := by
  have hl := push_frame_len st d fend isSet ps pe
  unfold asn1_checked_push_frame_typed
  dsimp only
  generalize hb : 4 + d * 4 = b
  have hb0 : 0 ≤ b := by omega
  have hbfit : b + 4 ≤ aI64VecLenTyped st := by omega
  have hl0 : aI64VecLenTyped (asn1_checked_st_set_typed st b fend) = aI64VecLenTyped st := st_set_len _ _ _
  have hl1 : aI64VecLenTyped (asn1_checked_st_set_typed (asn1_checked_st_set_typed st b fend) (b + 1) isSet) = aI64VecLenTyped st := by
    rw [st_set_len, hl0]
  have hl2 : aI64VecLenTyped (asn1_checked_st_set_typed (asn1_checked_st_set_typed (asn1_checked_st_set_typed st b fend) (b + 1) isSet) (b + 2) ps) = aI64VecLenTyped st := by
    rw [st_set_len, hl1]
  refine ⟨by rw [st_set_len, hl2], ?_, ?_, ?_, ?_, ?_⟩
  · rw [st_get_set_ne _ (b + 3) b _ (by omega) (by omega) (by omega) (by omega) (by omega),
        st_get_set_ne _ (b + 2) b _ (by omega) (by omega) (by omega) (by omega) (by omega),
        st_get_set_ne _ (b + 1) b _ (by omega) (by omega) (by omega) (by omega) (by omega),
        st_get_set_same _ b fend (by omega) (by omega)]
  · rw [st_get_set_ne _ (b + 3) (b + 1) _ (by omega) (by omega) (by omega) (by omega) (by omega),
        st_get_set_ne _ (b + 2) (b + 1) _ (by omega) (by omega) (by omega) (by omega) (by omega),
        st_get_set_same _ (b + 1) isSet (by omega) (by omega)]
  · rw [st_get_set_ne _ (b + 3) (b + 2) _ (by omega) (by omega) (by omega) (by omega) (by omega),
        st_get_set_same _ (b + 2) ps (by omega) (by omega)]
  · rw [st_get_set_same _ (b + 3) pe (by omega) (by omega)]
  · intro j hj0 hj1 hout
    rw [st_get_set_ne _ (b + 3) j _ (by omega) (by omega) (by omega) (by omega) (by omega),
        st_get_set_ne _ (b + 2) j _ (by omega) (by omega) (by omega) (by omega) (by omega),
        st_get_set_ne _ (b + 1) j _ (by omega) (by omega) (by omega) (by omega) (by omega),
        st_get_set_ne _ b j _ (by omega) (by omega) (by omega) (by omega) (by omega)]

private theorem set_record_elem_preserves_fend (st : List Int) (base pos eend j : Int)
    (hb0 : 0 ≤ base) (hb1 : base + 4 ≤ aI64VecLenTyped st)
    (hj0 : 0 ≤ j) (hj1 : j < aI64VecLenTyped st) (hne2 : j ≠ base + 2) (hne3 : j ≠ base + 3) :
    asn1_checked_st_get_typed (asn1_checked_set_record_elem_typed st base pos eend) j =
      asn1_checked_st_get_typed st j := by
  unfold asn1_checked_set_record_elem_typed
  split
  · have hl0 : aI64VecLenTyped (asn1_checked_st_set_typed st (base + 2) pos) = aI64VecLenTyped st := st_set_len _ _ _
    rw [st_get_set_ne _ (base + 3) j _ (by omega) (by omega) hj0 (by omega) hne3,
        st_get_set_ne _ (base + 2) j _ (by omega) (by omega) hj0 hj1 hne2]
  · rfl

/-- Frame-stack invariant for `walk-step` / `walk-loop`: slot 4 always holds `rootEnd` and active frames are nested. -/
def WalkStackInv (buf st : List Int) (depth maxDepth rootEnd : Int) : Prop :=
  1 ≤ depth ∧ depth ≤ maxDepth ∧ maxDepth ≤ 128 ∧
  4 + maxDepth * 4 ≤ aI64VecLenTyped st ∧
  0 < rootEnd ∧ rootEnd ≤ aU8VecLenTyped buf ∧
  asn1_checked_st_get_typed st 4 = rootEnd ∧
  (∀ k, 0 ≤ k → k < depth → asn1_checked_st_get_typed st (4 + k * 4) ≤ rootEnd)

private theorem scan_tag_next_le_end (buf : List Int) (pos endv : Int)
    (hge : ¬ asn1_checked_scan_tag_next_typed buf pos endv < 0) :
    0 ≤ pos ∧ pos < asn1_checked_scan_tag_next_typed buf pos endv ∧
    asn1_checked_scan_tag_next_typed buf pos endv ≤ endv ∧ endv ≤ aU8VecLenTyped buf := by
  have hres : asn1_checked_asn1_scan_tag_typed buf pos endv =
      Asn1CheckedAsn1tagres.asn1_checked_asn1tagres
        (Int.fdiv (asn1_checked_get_u8_typed buf pos) 64)
        (decide (Int.fmod (Int.fdiv (asn1_checked_get_u8_typed buf pos) 32) 2 = 1))
        (asn1_checked_scan_tag_val_typed buf pos endv)
        (asn1_checked_scan_tag_next_typed buf pos endv) 0 := by
    unfold asn1_checked_asn1_scan_tag_typed; dsimp only; simp only [hge, ↓reduceDIte]
  have h := (asn1_scan_tag_high_form_minimal_and_bounds buf pos endv).2.2 _ _ _ _ hres
  exact ⟨h.1, h.2.1, h.2.2.1, h.2.2.2.2.1⟩

private theorem scan_len_next_le_end (buf : List Int) (pos endv : Int)
    (hge : ¬ asn1_checked_scan_len_next_typed buf pos endv < 0) :
    0 ≤ pos ∧ pos < asn1_checked_scan_len_next_typed buf pos endv ∧
    asn1_checked_scan_len_next_typed buf pos endv ≤ endv ∧ endv ≤ aU8VecLenTyped buf ∧
    0 ≤ asn1_checked_scan_len_val_typed buf pos ∧
    asn1_checked_scan_len_next_typed buf pos endv + asn1_checked_scan_len_val_typed buf pos ≤ endv := by
  have hres : asn1_checked_asn1_scan_len_typed buf pos endv =
      Asn1CheckedAsn1lenres.asn1_checked_asn1lenres
        (asn1_checked_scan_len_val_typed buf pos)
        (asn1_checked_scan_len_next_typed buf pos endv) 0 := by
    unfold asn1_checked_asn1_scan_len_typed; dsimp only; simp only [hge, ↓reduceDIte]
  have h := asn1_scan_len_success_bounds_and_minimality buf pos endv _ _ hres
  exact ⟨h.1, h.2.1, h.2.2.1, h.2.2.2.1, h.2.2.2.2.1, by omega⟩

private theorem walk_step_preserves_inv (buf st : List Int) (pos depth maxDepth remItems rootEnd : Int)
    (strictSet : Bool) (hinv : WalkStackInv buf st depth maxDepth rootEnd) :
    let st1 := asn1_checked_walk_step_typed buf pos depth maxDepth remItems strictSet st
    aI64VecLenTyped st1 = aI64VecLenTyped st ∧
    (asn1_checked_st_get_typed st1 0 = 0 →
      WalkStackInv buf st1 (asn1_checked_st_get_typed st1 2) maxDepth rootEnd) ∧
    (asn1_checked_st_get_typed st1 0 > 0 →
      asn1_checked_st_get_typed st1 0 = rootEnd) := by
  rcases hinv with ⟨hd1, hdm, hm128, hslen, hre0, hrebuf, hslot4, hframes⟩
  dsimp only
  generalize hres : asn1_checked_walk_step_typed buf pos depth maxDepth remItems strictSet st = res
  unfold asn1_checked_walk_step_typed at hres
  dsimp only at hres
  have hstpos : 0 < aI64VecLenTyped st := by omega
  generalize hbase : 4 + (depth - 1) * 4 = base at hres
  generalize hfend : asn1_checked_st_get_typed st base = fend at hres
  by_cases hpe : pos = fend
  · simp only [hpe, ↓reduceDIte] at hres
    by_cases htop0 : depth - 1 = 0
    · simp only [htop0, ↓reduceDIte] at hres
      have hval : fend = rootEnd := by
        rw [← hfend, ← hbase, htop0]; simpa using hslot4
      subst hres
      refine ⟨st_ret_len _ _, fun h0 => ?_, fun _ => ?_⟩
      · rw [st_ret_get0 _ _ hstpos, hval] at h0; omega
      · rw [st_ret_get0 _ _ hstpos, hval]
    · simp only [htop0, ↓reduceDIte] at hres; subst hres
      have hc := st_cont_gets st fend (depth - 1) remItems (by omega)
      refine ⟨hc.1, fun _ => ?_, fun hgt => by rw [hc.2.1] at hgt; omega⟩
      rw [hc.2.2.2.1]
      refine ⟨by omega, by omega, hm128, by rw [hc.1]; exact hslen, hre0, hrebuf,
              by rw [hc.2.2.2.2.2 4 (by omega) (by omega)]; exact hslot4,
              fun k hk0 hkd => by rw [hc.2.2.2.2.2 (4 + k * 4) (by omega) (by omega)]; exact hframes k hk0 (by omega)⟩
  · simp only [hpe, ↓reduceDIte] at hres
    by_cases hpg : pos > fend
    · simp only [hpg, ↓reduceDIte] at hres; subst hres
      refine ⟨st_ret_len _ _, fun h0 => by rw [st_ret_get0 _ _ hstpos] at h0; omega,
              fun hgt => by rw [st_ret_get0 _ _ hstpos] at hgt; omega⟩
    · simp only [hpg, ↓reduceDIte] at hres
      by_cases hrem : remItems ≤ 0
      · simp only [hrem, ↓reduceDIte] at hres; subst hres
        refine ⟨st_ret_len _ _, fun h0 => by rw [st_ret_get0 _ _ hstpos] at h0; omega,
                fun hgt => by rw [st_ret_get0 _ _ hstpos] at hgt; omega⟩
      · simp only [hrem, ↓reduceDIte] at hres
        generalize htn_eq : asn1_checked_scan_tag_next_typed buf pos fend = tnext at hres
        by_cases htn : tnext < 0
        · simp only [htn, ↓reduceDIte] at hres; subst hres
          refine ⟨st_ret_len _ _, fun h0 => by rw [st_ret_get0 _ _ hstpos] at h0; omega,
                  fun hgt => by rw [st_ret_get0 _ _ hstpos] at hgt; omega⟩
        · simp only [htn, ↓reduceDIte] at hres
          generalize hvp_eq : asn1_checked_scan_len_next_typed buf tnext fend = vpos at hres
          by_cases hvp : vpos < 0
          · simp only [hvp, ↓reduceDIte] at hres; subst hres
            refine ⟨st_ret_len _ _, fun h0 => by rw [st_ret_get0 _ _ hstpos] at h0; omega,
                    fun hgt => by rw [st_ret_get0 _ _ hstpos] at hgt; omega⟩
          · simp only [hvp, ↓reduceDIte] at hres
            have hlb := scan_len_next_le_end buf tnext fend (by rw [hvp_eq]; exact hvp)
            rw [hvp_eq] at hlb
            have hfe : fend ≤ rootEnd := by rw [← hfend, ← hbase]; exact hframes (depth - 1) (by omega) (by omega)
            generalize hvl_eq : asn1_checked_scan_len_val_typed buf tnext = vlen at hres hlb
            generalize hee_eq : vpos + vlen = eend at hres hlb
            by_cases hso : asn1_checked_set_order_ok_p_typed buf st base pos eend = true
            · simp only [hso, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hres
              generalize hst1_eq : asn1_checked_set_record_elem_typed st base pos eend = st1 at hres
              have hst1_len : aI64VecLenTyped st1 = aI64VecLenTyped st := by rw [← hst1_eq]; exact set_record_elem_len _ _ _ _
              have hst1_f : ∀ k, 0 ≤ k → k < depth →
                  asn1_checked_st_get_typed st1 (4 + k * 4) = asn1_checked_st_get_typed st (4 + k * 4) := fun k hk0 hkd => by
                rw [← hst1_eq]
                exact set_record_elem_preserves_fend st base pos eend (4 + k * 4)
                  (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
              by_cases hpc : decide (Int.fmod (Int.fdiv (asn1_checked_get_u8_typed buf pos) 32) 2 = 1) = true
              · simp only [hpc, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hres
                by_cases hmd : depth ≥ maxDepth
                · simp only [hmd, ↓reduceDIte] at hres; subst hres
                  refine ⟨(st_ret_len _ _).trans hst1_len,
                          fun h0 => by rw [st_ret_get0 _ _ (by omega)] at h0; omega,
                          fun hgt => by rw [st_ret_get0 _ _ (by omega)] at hgt; omega⟩
                · simp only [hmd, ↓reduceDIte] at hres; subst hres
                  have hchild : forall (ss : Bool),
                      let st2 := asn1_checked_push_child_frame_typed st1 depth eend ss
                        (Int.fdiv (asn1_checked_get_u8_typed buf pos) 64)
                        (asn1_checked_scan_tag_val_typed buf pos fend)
                      let st3 := asn1_checked_st_cont_typed st2 vpos (depth + 1) (remItems - 1)
                      aI64VecLenTyped st3 = aI64VecLenTyped st /\
                      (asn1_checked_st_get_typed st3 0 = 0 ->
                        WalkStackInv buf st3 (asn1_checked_st_get_typed st3 2) maxDepth rootEnd) /\
                      (asn1_checked_st_get_typed st3 0 > 0 ->
                        asn1_checked_st_get_typed st3 0 = rootEnd) := fun ss => by
                    dsimp only
                    generalize hst2_eq : asn1_checked_push_child_frame_typed st1 depth eend ss
                      (Int.fdiv (asn1_checked_get_u8_typed buf pos) 64)
                      (asn1_checked_scan_tag_val_typed buf pos fend) = st2
                    have hp2 : aI64VecLenTyped st2 = aI64VecLenTyped st1 /\
                        asn1_checked_st_get_typed st2 (4 + depth * 4) = eend /\
                        (forall j, 0 <= j -> j < aI64VecLenTyped st1 -> (j < 4 + depth * 4 \/ 4 + depth * 4 + 4 <= j) ->
                          asn1_checked_st_get_typed st2 j = asn1_checked_st_get_typed st1 j) := by
                      rw [<- hst2_eq]; unfold asn1_checked_push_child_frame_typed
                      have hpf := push_frame_gets st1 depth eend
                        (if _h : (ss && decide (Int.fdiv (asn1_checked_get_u8_typed buf pos) 64 = 0) &&
                                  decide (asn1_checked_scan_tag_val_typed buf pos fend = 17)) = true then 1 else 0)
                        (-1) (-1) (by omega) (by omega)
                      exact And.intro hpf.1 (And.intro hpf.2.1 hpf.2.2.2.2.2)
                    have hc := st_cont_gets st2 vpos (depth + 1) (remItems - 1) (by omega)
                    refine And.intro ((hc.1.trans hp2.1).trans hst1_len) (And.intro (fun _ => ?_) (fun hgt => by rw [hc.2.1] at hgt; omega))
                    rw [hc.2.2.2.1]
                    refine And.intro (by omega) (And.intro (by omega) (And.intro hm128
                      (And.intro (by rw [hc.1, hp2.1, hst1_len]; exact hslen)
                        (And.intro hre0 (And.intro hrebuf (And.intro ?_ ?_))))))
                    { rw [hc.2.2.2.2.2 4 (by omega) (by omega),
                          hp2.2.2 4 (by omega) (by omega) (Or.inl (by omega)),
                          show asn1_checked_st_get_typed st1 4 = asn1_checked_st_get_typed st 4 by simpa using hst1_f 0 (by omega) (by omega)]; exact hslot4 }
                    { intro k hk0 hkd
                      rw [hc.2.2.2.2.2 (4 + k * 4) (by omega) (by omega)]
                      by_cases hke : k = depth
                      { subst hke; rw [hp2.2.1]; omega }
                      { rw [hp2.2.2 (4 + k * 4) (by omega) (by omega) (Or.inl (by omega)),
                            hst1_f k hk0 (by omega)]; exact hframes k hk0 (by omega) } }
                  exact (by
                    first
                    | with_reducible exact hchild _
                    | (have hc := st_cont_gets st1 eend depth (remItems - 1) (by omega)
                       refine And.intro (hc.1.trans hst1_len) (And.intro (fun _ => ?_) (fun hgt => by rw [hc.2.1] at hgt; omega))
                       rw [hc.2.2.2.1]
                       refine And.intro hd1 (And.intro hdm (And.intro hm128
                         (And.intro (by rw [hc.1, hst1_len]; exact hslen)
                           (And.intro hre0 (And.intro hrebuf
                             (And.intro
                               (by rw [hc.2.2.2.2.2 4 (by omega) (by omega),
                                       show asn1_checked_st_get_typed st1 4 = asn1_checked_st_get_typed st 4 by simpa using hst1_f 0 (by omega) (by omega)]; exact hslot4)
                               (fun k hk0 hkd => by rw [hc.2.2.2.2.2 (4 + k * 4) (by omega) (by omega), hst1_f k hk0 hkd]; exact hframes k hk0 hkd)))))))))
              · simp only [show decide (Int.fmod (Int.fdiv (asn1_checked_get_u8_typed buf pos) 32) 2 = 1) = false by
                             cases h : decide (Int.fmod (Int.fdiv (asn1_checked_get_u8_typed buf pos) 32) 2 = 1)
                             · rfl
                             · exact False.elim (hpc h),
                           Bool.not_false, ↓reduceDIte] at hres
                by_cases hpr : asn1_checked_asn1_prim_content_valid_p_typed buf
                    (Int.fdiv (asn1_checked_get_u8_typed buf pos) 64)
                    (asn1_checked_scan_tag_val_typed buf pos fend) vpos vlen = true
                · simp only [hpr, ↓reduceDIte] at hres; subst hres
                  have hc := st_cont_gets st1 eend depth (remItems - 1) (by omega)
                  refine ⟨hc.1.trans hst1_len, fun _ => ?_, fun hgt => by rw [hc.2.1] at hgt; omega⟩
                  rw [hc.2.2.2.1]
                  refine ⟨hd1, hdm, hm128, by rw [hc.1, hst1_len]; exact hslen, hre0, hrebuf,
                          by rw [hc.2.2.2.2.2 4 (by omega) (by omega),
                                 show asn1_checked_st_get_typed st1 4 = asn1_checked_st_get_typed st 4 by simpa using hst1_f 0 (by omega) (by omega)]; exact hslot4,
                          fun k hk0 hkd => by rw [hc.2.2.2.2.2 (4 + k * 4) (by omega) (by omega), hst1_f k hk0 hkd]; exact hframes k hk0 hkd⟩
                · simp only [show asn1_checked_asn1_prim_content_valid_p_typed buf
                               (Int.fdiv (asn1_checked_get_u8_typed buf pos) 64)
                               (asn1_checked_scan_tag_val_typed buf pos fend) vpos vlen = false by
                               cases h : asn1_checked_asn1_prim_content_valid_p_typed buf _ _ _ _
                               · rfl
                               · exact False.elim (hpr h),
                             Bool.false_eq_true, ↓reduceDIte] at hres; subst hres
                  refine ⟨(st_ret_len _ _).trans hst1_len,
                          fun h0 => by rw [st_ret_get0 _ _ (by omega)] at h0; omega,
                          fun hgt => by rw [st_ret_get0 _ _ (by omega)] at hgt; omega⟩
            · simp only [show asn1_checked_set_order_ok_p_typed buf st base pos eend = false by
                           cases h : asn1_checked_set_order_ok_p_typed buf st base pos eend
                           · rfl
                           · exact False.elim (hso h),
                         Bool.not_false, ↓reduceDIte] at hres; subst hres
              refine ⟨st_ret_len _ _, fun h0 => by rw [st_ret_get0 _ _ hstpos] at h0; omega,
                      fun hgt => by rw [st_ret_get0 _ _ hstpos] at hgt; omega⟩

private theorem walk_loop_sound (m : Nat) :
    ∀ (buf st : List Int) (pos depth maxDepth remItems rootEnd : Int) (strictSet : Bool)
      (hfuel : (m : Int) ≥ 0),
      WalkStackInv buf st depth maxDepth rootEnd →
      let out := asn1_checked_walk_loop_typed buf pos depth maxDepth remItems strictSet st (m : Int) hfuel
      aI64VecLenTyped out = aI64VecLenTyped st ∧
      (asn1_checked_st_get_typed out 0 ≥ 0 → asn1_checked_st_get_typed out 0 = rootEnd) := by
  induction m with
  | zero =>
    intro buf st pos depth maxDepth remItems rootEnd strictSet hfuel hinv
    rcases hinv with ⟨hd1, _, _, hslen, _, _, _, _⟩
    dsimp only
    rw [asn1_checked_walk_loop_typed]
    simp only [show ¬ (depth ≤ 0) by omega, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    exact ⟨st_ret_len _ _, fun hge => by rw [st_ret_get0 _ _ (by omega)] at hge; omega⟩
  | succ m ih =>
    intro buf st pos depth maxDepth remItems rootEnd strictSet hfuel hinv
    have hd1 := hinv.1
    dsimp only
    rw [asn1_checked_walk_loop_typed]
    simp only [show ¬ (depth ≤ 0) by omega, show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega,
               show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, ↓reduceDIte]
    have hstep := walk_step_preserves_inv buf st pos depth maxDepth remItems rootEnd strictSet hinv
    dsimp only at hstep
    generalize hst1 : asn1_checked_walk_step_typed buf pos depth maxDepth remItems strictSet st = st1 at hstep ⊢
    by_cases h0 : asn1_checked_st_get_typed st1 0 = 0
    · simp only [h0, ↓reduceDIte]
      have hrec := ih buf st1 (asn1_checked_st_get_typed st1 1) (asn1_checked_st_get_typed st1 2)
        maxDepth (asn1_checked_st_get_typed st1 3) rootEnd strictSet (by omega) (hstep.2.1 h0)
      exact ⟨hrec.1.trans hstep.1, hrec.2⟩
    · simp only [h0, ↓reduceDIte]
      exact ⟨hstep.1, fun hge => hstep.2.2 (by omega)⟩

theorem asn1_validate_bounds_and_guards (buf st : List Int) (off n maxDepth maxItems : Int) (strictSet : Bool) :
    -- 1. asn1-validate-with-stack fails closed with -1 on bad depth, undersized/empty stack, bad span, or bad max-items
    ((maxDepth < 1 ∨ maxDepth > 128 ∨ aI64VecLenTyped st < 1 ∨
      aI64VecLenTyped st < 4 + maxDepth * 4 ∨
      off < 0 ∨ n ≤ 0 ∨ off + n > aU8VecLenTyped buf ∨
      maxItems < 1 ∨ maxItems > 1048576) →
      asn1_checked_asn1_validate_with_stack_typed buf off n maxDepth maxItems strictSet st = -1) ∧
    -- 2. asn1-validate fails closed with -1 on bad depth, bad span, or bad max-items
    ((maxDepth < 1 ∨ maxDepth > 128 ∨
      off < 0 ∨ n ≤ 0 ∨ off + n > aU8VecLenTyped buf ∨
      maxItems < 1 ∨ maxItems > 1048576) →
      asn1_checked_asn1_validate_typed buf off n maxDepth maxItems strictSet = -1) ∧
    -- 3. asn1-valid? exact characterization
    (asn1_checked_asn1_valid_p_typed buf off n maxDepth maxItems strictSet = true ↔
      0 ≤ off ∧ 0 < n ∧ off + n ≤ aU8VecLenTyped buf ∧
      asn1_checked_asn1_validate_typed buf off n maxDepth maxItems strictSet = off + n) := by
  have validate_with_stack_rejects_bad : ∀ (st : List Int),
      (maxDepth < 1 ∨ maxDepth > 128 ∨ aI64VecLenTyped st < 1 ∨
        aI64VecLenTyped st < 4 + maxDepth * 4 ∨
        off < 0 ∨ n ≤ 0 ∨ off + n > aU8VecLenTyped buf ∨
        maxItems < 1 ∨ maxItems > 1048576) →
      asn1_checked_asn1_validate_with_stack_typed buf off n maxDepth maxItems strictSet st = -1 := by
    intro st hbad
    unfold asn1_checked_asn1_validate_with_stack_typed
    by_cases hd : maxDepth < 1 ∨ maxDepth > 128
    · simp only [show (decide (maxDepth < 1) || decide (maxDepth > 128)) = true by
                   simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hd, ↓reduceDIte]
    · simp only [show (decide (maxDepth < 1) || decide (maxDepth > 128)) = false by
                   simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                 Bool.false_eq_true, ↓reduceDIte]
      have hslen := (asn1_stack_len_exact maxDepth).1 (by omega)
      by_cases hst : aI64VecLenTyped st < 1 ∨ aI64VecLenTyped st < 4 + maxDepth * 4
      · simp only [hslen, show ((decide (4 + maxDepth * 4 < 1) || decide (aI64VecLenTyped st < 1)) ||
                     decide (aI64VecLenTyped st < 4 + maxDepth * 4)) = true by
                     simp only [Bool.or_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
      · simp only [hslen, show ((decide (4 + maxDepth * 4 < 1) || decide (aI64VecLenTyped st < 1)) ||
                     decide (aI64VecLenTyped st < 4 + maxDepth * 4)) = false by
                     simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                   Bool.false_eq_true, ↓reduceDIte]
        unfold asn1_checked_asn1_validate_into_typed
        simp only [show (decide (maxDepth < 1) || decide (maxDepth > 128)) = false by
                     simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                   hslen, show ¬ (4 + maxDepth * 4 < 1) by omega,
                   show ¬ (aI64VecLenTyped st < 4 + maxDepth * 4) by omega,
                   Bool.false_eq_true, ↓reduceDIte]
        by_cases hoff : off < 0
        · simp only [hoff, ↓reduceDIte]; exact st_ret_get0 st (-1) (by omega)
        · by_cases hn0 : n ≤ 0
          · simp only [hoff, hn0, ↓reduceDIte]; exact st_ret_get0 st (-1) (by omega)
          · by_cases hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) off n = true
            · have hs := (check_span_iff _ _ _).1 hsp
              simp only [hoff, hn0, hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
              by_cases hmi1 : maxItems < 1
              · simp only [hmi1, ↓reduceDIte]; exact st_ret_get0 st (-1) (by omega)
              · simp only [hmi1, show decide (maxItems > 1048576) = true by simp only [decide_eq_true_eq]; omega, ↓reduceDIte]
                exact st_ret_get0 st (-1) (by omega)
            · simp only [hoff, hn0, show asn1_checked_check_span_typed (aU8VecLenTyped buf) off n = false by
                           cases h : asn1_checked_check_span_typed (aU8VecLenTyped buf) off n
                           · rfl
                           · exact False.elim (hsp h),
                         Bool.not_false, ↓reduceDIte]
              exact st_ret_get0 st (-1) (by omega)
  have hln := u8Len_nonneg buf
  refine ⟨validate_with_stack_rejects_bad st, ?_, ?_⟩
  · intro hbad
    unfold asn1_checked_asn1_validate_typed
    by_cases hd : maxDepth < 1 ∨ maxDepth > 128
    · simp only [show (decide (maxDepth < 1) || decide (maxDepth > 128)) = true by
                   simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hd, ↓reduceDIte]
    · simp only [show (decide (maxDepth < 1) || decide (maxDepth > 128)) = false by
                   simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                 Bool.false_eq_true, ↓reduceDIte]
      have hslen := (asn1_stack_len_exact maxDepth).1 (by omega)
      simp only [hslen, show (decide (4 + maxDepth * 4 ≥ 1) && decide (4 + maxDepth * 4 ≤ 516)) = true by
                   simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
      exact validate_with_stack_rejects_bad _
        (by rcases hbad with h | h | h | h | h | h | h <;> omega)
  · unfold asn1_checked_asn1_valid_p_typed
    by_cases hoff : off < 0
    · simp only [hoff, ↓reduceDIte, Bool.false_eq_true, false_iff]; omega
    · by_cases hn0 : n ≤ 0
      · simp only [hoff, hn0, ↓reduceDIte, Bool.false_eq_true, false_iff]; omega
      · by_cases hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) off n = true
        · have hs := (check_span_iff _ _ _).1 hsp
          simp only [hoff, hn0, hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, Bool.and_eq_true, decide_eq_true_eq]
          exact ⟨fun ⟨_, heq⟩ => ⟨by omega, by omega, by omega, heq⟩,
                 fun ⟨_, _, _, heq⟩ => ⟨by omega, heq⟩⟩
        · simp only [hoff, hn0, show asn1_checked_check_span_typed (aU8VecLenTyped buf) off n = false by
                       cases h : asn1_checked_check_span_typed (aU8VecLenTyped buf) off n
                       · rfl
                       · exact False.elim (hsp h),
                     Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
          intro ⟨h0, h1, h2, _⟩
          exact hsp ((check_span_iff _ _ _).2 ⟨hln, h0, by omega, by omega, by omega⟩)

theorem asn1_validate_sound (buf : List Int) (off n maxDepth maxItems res : Int) (strictSet : Bool)
    (hok : asn1_checked_asn1_validate_typed buf off n maxDepth maxItems strictSet = res)
    (hge : 0 ≤ res) :
    0 ≤ off ∧ 0 < n ∧ off + n ≤ aU8VecLenTyped buf ∧
    1 ≤ maxDepth ∧ maxDepth ≤ 128 ∧ 1 ≤ maxItems ∧ maxItems ≤ 1048576 ∧
    let tnext := asn1_checked_scan_tag_next_typed buf off (off + n)
    let vpos := asn1_checked_scan_len_next_typed buf tnext (off + n)
    let vlen := asn1_checked_scan_len_val_typed buf tnext
    0 ≤ tnext ∧ 0 ≤ vpos ∧ off < res ∧ res = vpos + vlen ∧ res ≤ off + n ∧
    (decide ((asn1_checked_get_u8_typed buf off / 32) % 2 = 1) = false →
      asn1_checked_asn1_prim_content_valid_p_typed buf
        (asn1_checked_get_u8_typed buf off / 64)
        (asn1_checked_scan_tag_val_typed buf off (off + n)) vpos vlen = true) := by
  by_cases hbad : maxDepth < 1 ∨ maxDepth > 128 ∨ off < 0 ∨ n ≤ 0 ∨
      off + n > aU8VecLenTyped buf ∨ maxItems < 1 ∨ maxItems > 1048576
  · have := (asn1_validate_bounds_and_guards buf [] off n maxDepth maxItems strictSet).2.1 hbad
    rw [this] at hok; omega
  · have hd_ok : 1 ≤ maxDepth ∧ maxDepth ≤ 128 := by omega
    have hslen := (asn1_stack_len_exact maxDepth).1 hd_ok
    have hst_len := i64Len_make (4 + maxDepth * 4) 0 (by omega)
    have hsp_t : asn1_checked_check_span_typed (aU8VecLenTyped buf) off n = true :=
      (check_span_iff _ _ _).2 ⟨u8Len_nonneg buf, by omega, by omega, by omega, by omega⟩
    unfold asn1_checked_asn1_validate_typed asn1_checked_asn1_validate_with_stack_typed asn1_checked_asn1_validate_into_typed at hok
    simp only [show (decide (maxDepth < 1) || decide (maxDepth > 128)) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               hslen, hst_len, hsp_t,
               show (decide (4 + maxDepth * 4 ≥ 1) && decide (4 + maxDepth * 4 ≤ 516)) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               show ((decide (4 + maxDepth * 4 < 1) || decide (4 + maxDepth * 4 < 1)) ||
                     decide (4 + maxDepth * 4 < 4 + maxDepth * 4)) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               show ¬ (4 + maxDepth * 4 < 1) by omega,
               show ¬ (4 + maxDepth * 4 < 4 + maxDepth * 4) by omega,
               show ¬ (off < 0) by omega, show ¬ (n ≤ 0) by omega,
               show ¬ (maxItems < 1) by omega,
               show decide (maxItems > 1048576) = false by simp only [decide_eq_false_iff_not]; omega,
               decide_false, Bool.false_or, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok
    dsimp only at hok ⊢
    generalize htn_eq : asn1_checked_scan_tag_next_typed buf off (off + n) = tnext at hok ⊢
    by_cases htn : tnext < 0
    · simp only [htn, ↓reduceDIte] at hok
      rw [st_ret_get0 _ _ (by rw [hst_len]; omega)] at hok; omega
    · simp only [htn, ↓reduceDIte] at hok
      have htb := scan_tag_next_le_end buf off (off + n) (by rw [htn_eq]; exact htn)
      rw [htn_eq] at htb
      generalize hvp_eq : asn1_checked_scan_len_next_typed buf tnext (off + n) = vpos at hok ⊢
      by_cases hvp : vpos < 0
      · simp only [hvp, ↓reduceDIte] at hok
        rw [st_ret_get0 _ _ (by rw [hst_len]; omega)] at hok; omega
      · simp only [hvp, ↓reduceDIte] at hok
        have hlb := scan_len_next_le_end buf tnext (off + n) (by rw [hvp_eq]; exact hvp)
        rw [hvp_eq] at hlb
        have hfd64 := fdiv_pos_eq (asn1_checked_get_u8_typed buf off) 64 (by omega)
        have hfd32 := fdiv_pos_eq (asn1_checked_get_u8_typed buf off) 32 (by omega)
        have hfm2 := fmod_pos_eq (asn1_checked_get_u8_typed buf off / 32) 2 (by omega)
        rw [hfd64, hfd32, hfm2] at hok
        generalize hvl_eq : asn1_checked_scan_len_val_typed buf tnext = vlen at hok hlb ⊢
        generalize hee_eq : vpos + vlen = eend at hok hlb ⊢
        by_cases hpc : decide ((asn1_checked_get_u8_typed buf off / 32) % 2 = 1) = true
        · simp only [hpc, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok
          have hpf := push_frame_gets (aI64VecMakeTyped (4 + maxDepth * 4) 0) 0 eend
            (if _h : (strictSet && decide (asn1_checked_get_u8_typed buf off / 64 = 0) &&
                      decide (asn1_checked_scan_tag_val_typed buf off (off + n) = 17)) = true then 1 else 0)
            (-1) (-1) (by omega) (by rw [hst_len]; omega)
          have hinv : WalkStackInv buf
              (asn1_checked_push_frame_typed (aI64VecMakeTyped (4 + maxDepth * 4) 0) 0 eend
                (if _h : (strictSet && decide (asn1_checked_get_u8_typed buf off / 64 = 0) &&
                          decide (asn1_checked_scan_tag_val_typed buf off (off + n) = 17)) = true then 1 else 0)
                (-1) (-1))
              1 maxDepth eend := by
            refine ⟨by omega, hd_ok.1, hd_ok.2, by rw [hpf.1, hst_len]; omega, by omega, by omega,
                    by simpa using hpf.2.1, fun k hk0 hkd => ?_⟩
            have hk0' : k = 0 := by omega
            subst hk0'; have h4 := hpf.2.1; simp only [Int.zero_mul, Int.add_zero] at h4 ⊢; omega
          have hfuel0 : 0 ≤ (2 * if _h : maxItems < n then maxItems else n) + 4 := by split <;> omega
          have hfn : (((2 * if _h : maxItems < n then maxItems else n) + 4).toNat : Int) =
              (2 * if _h : maxItems < n then maxItems else n) + 4 := by omega
          have hwl := walk_loop_sound ((2 * if _h : maxItems < n then maxItems else n) + 4).toNat buf
            (asn1_checked_push_frame_typed (aI64VecMakeTyped (4 + maxDepth * 4) 0) 0 eend
              (if _h : (strictSet && decide (asn1_checked_get_u8_typed buf off / 64 = 0) &&
                        decide (asn1_checked_scan_tag_val_typed buf off (off + n) = 17)) = true then 1 else 0)
              (-1) (-1))
            vpos 1 maxDepth (maxItems - 1) eend strictSet (by omega) hinv
          have heq : asn1_checked_walk_loop_typed buf vpos 1 maxDepth (maxItems - 1) strictSet
              (asn1_checked_push_frame_typed (aI64VecMakeTyped (4 + maxDepth * 4) 0) 0 eend
                (if _h : (strictSet && decide (asn1_checked_get_u8_typed buf off / 64 = 0) &&
                          decide (asn1_checked_scan_tag_val_typed buf off (off + n) = 17)) = true then 1 else 0)
                (-1) (-1))
              ((2 * if _h : maxItems < n then maxItems else n) + 4) (by omega) =
              asn1_checked_walk_loop_typed buf vpos 1 maxDepth (maxItems - 1) strictSet
              (asn1_checked_push_frame_typed (aI64VecMakeTyped (4 + maxDepth * 4) 0) 0 eend
                (if _h : (strictSet && decide (asn1_checked_get_u8_typed buf off / 64 = 0) &&
                          decide (asn1_checked_scan_tag_val_typed buf off (off + n) = 17)) = true then 1 else 0)
                (-1) (-1))
              (((2 * if _h : maxItems < n then maxItems else n) + 4).toNat : Int) (by omega) := by
            congr 1; exact hfn.symm
          rw [heq] at hok
          have hres_eq := hwl.2 (by rw [hok]; exact hge)
          rw [hok] at hres_eq
          exact ⟨by omega, by omega, by omega, hd_ok.1, hd_ok.2, by omega, by omega,
                 by omega, by omega, by omega, hres_eq, by omega, fun hf => by rw [hpc] at hf; cases hf⟩
        · have hpcf : decide ((asn1_checked_get_u8_typed buf off / 32) % 2 = 1) = false := by
            cases h : decide ((asn1_checked_get_u8_typed buf off / 32) % 2 = 1)
            · rfl
            · exact False.elim (hpc h)
          simp only [hpcf, Bool.not_false, ↓reduceDIte] at hok
          by_cases hpr : asn1_checked_asn1_prim_content_valid_p_typed buf
              (asn1_checked_get_u8_typed buf off / 64)
              (asn1_checked_scan_tag_val_typed buf off (off + n)) vpos vlen = true
          · simp only [hpr, ↓reduceDIte] at hok
            rw [st_ret_get0 _ _ (by rw [hst_len]; omega)] at hok
            exact ⟨by omega, by omega, by omega, hd_ok.1, hd_ok.2, by omega, by omega,
                   by omega, by omega, by omega, hok.symm, by omega, fun _ => hpr⟩
          · simp only [show asn1_checked_asn1_prim_content_valid_p_typed buf
                         (asn1_checked_get_u8_typed buf off / 64)
                         (asn1_checked_scan_tag_val_typed buf off (off + n)) vpos vlen = false by
                         cases h : asn1_checked_asn1_prim_content_valid_p_typed buf _ _ _ _
                         · rfl
                         · exact False.elim (hpr h),
                       Bool.false_eq_true, ↓reduceDIte] at hok
            rw [st_ret_get0 _ _ (by rw [hst_len]; omega)] at hok; omega

theorem asn1_walk_step_rejects_items_depth_set_and_prim (buf st : List Int)
    (pos depth maxDepth remItems : Int) (strictSet : Bool)
    (hd1 : 1 ≤ depth) (hslen : 4 + depth * 4 ≤ aI64VecLenTyped st)
    (hlt : pos < asn1_checked_st_get_typed st (4 + (depth - 1) * 4)) :
    let base := 4 + (depth - 1) * 4
    let fend := asn1_checked_st_get_typed st base
    -- 1. remItems <= 0 -> -6
    (remItems ≤ 0 →
      asn1_checked_st_get_typed (asn1_checked_walk_step_typed buf pos depth maxDepth remItems strictSet st) 0 = -6) ∧
    -- 2. Strict SET OF out-of-order element -> -7
    (remItems > 0 →
      let tnext := asn1_checked_scan_tag_next_typed buf pos fend
      let vpos := asn1_checked_scan_len_next_typed buf tnext fend
      let eend := vpos + asn1_checked_scan_len_val_typed buf tnext
      0 ≤ tnext → 0 ≤ vpos →
      asn1_checked_st_get_typed st (base + 1) = 1 →
      0 ≤ asn1_checked_st_get_typed st (base + 2) →
      asn1_checked_asn1_slice_le_p_typed buf (asn1_checked_st_get_typed st (base + 2))
        (asn1_checked_st_get_typed st (base + 3)) pos eend = false →
      asn1_checked_st_get_typed (asn1_checked_walk_step_typed buf pos depth maxDepth remItems strictSet st) 0 = -7) ∧
    -- 3. Constructed child at depth >= maxDepth -> -9
    (remItems > 0 → depth ≥ maxDepth →
      let tnext := asn1_checked_scan_tag_next_typed buf pos fend
      let vpos := asn1_checked_scan_len_next_typed buf tnext fend
      let eend := vpos + asn1_checked_scan_len_val_typed buf tnext
      0 ≤ tnext → 0 ≤ vpos →
      asn1_checked_set_order_ok_p_typed buf st base pos eend = true →
      (asn1_checked_get_u8_typed buf pos / 32) % 2 = 1 →
      asn1_checked_st_get_typed (asn1_checked_walk_step_typed buf pos depth maxDepth remItems strictSet st) 0 = -9) ∧
    -- 4. Invalid primitive content -> -8
    (remItems > 0 →
      let tnext := asn1_checked_scan_tag_next_typed buf pos fend
      let vpos := asn1_checked_scan_len_next_typed buf tnext fend
      let vlen := asn1_checked_scan_len_val_typed buf tnext
      let eend := vpos + vlen
      0 ≤ tnext → 0 ≤ vpos →
      asn1_checked_set_order_ok_p_typed buf st base pos eend = true →
      (asn1_checked_get_u8_typed buf pos / 32) % 2 = 0 →
      asn1_checked_asn1_prim_content_valid_p_typed buf (asn1_checked_get_u8_typed buf pos / 64)
        (asn1_checked_scan_tag_val_typed buf pos fend) vpos vlen = false →
      asn1_checked_st_get_typed (asn1_checked_walk_step_typed buf pos depth maxDepth remItems strictSet st) 0 = -8) := by
  dsimp only
  have hstpos : 0 < aI64VecLenTyped st := by omega
  have hfd64 := fdiv_pos_eq (asn1_checked_get_u8_typed buf pos) 64 (by omega)
  have hfd32 := fdiv_pos_eq (asn1_checked_get_u8_typed buf pos) 32 (by omega)
  have hfm2 := fmod_pos_eq (asn1_checked_get_u8_typed buf pos / 32) 2 (by omega)
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hrem
    unfold asn1_checked_walk_step_typed; dsimp only
    generalize hbase : 4 + (depth - 1) * 4 = base at hlt ⊢
    generalize hfend : asn1_checked_st_get_typed st base = fend at hlt ⊢
    simp only [show ¬ (pos = fend) by omega, show ¬ (pos > fend) by omega, hrem, ↓reduceDIte]
    exact st_ret_get0 st (-6) hstpos
  · intro hrem htn hvp hiset hps hle
    unfold asn1_checked_walk_step_typed; dsimp only
    generalize hbase : 4 + (depth - 1) * 4 = base at hlt htn hvp hiset hps hle ⊢
    generalize hfend : asn1_checked_st_get_typed st base = fend at hlt htn hvp hle ⊢
    generalize htn_eq : asn1_checked_scan_tag_next_typed buf pos fend = tnext at htn hvp hle ⊢
    generalize hvp_eq : asn1_checked_scan_len_next_typed buf tnext fend = vpos at hvp hle ⊢
    generalize hee_eq : vpos + asn1_checked_scan_len_val_typed buf tnext = eend at hle ⊢
    have hso : asn1_checked_set_order_ok_p_typed buf st base pos eend = false := by
      unfold asn1_checked_set_order_ok_p_typed; dsimp only
      simp only [hiset, decide_true, show decide (asn1_checked_st_get_typed st (base + 2) ≥ 0) = true by
                   simp only [decide_eq_true_eq]; exact hps, Bool.true_and, ↓reduceDIte, hle]
    simp only [show ¬ (pos = fend) by omega, show ¬ (pos > fend) by omega,
               show ¬ (remItems ≤ 0) by omega, show ¬ (tnext < 0) by omega, show ¬ (vpos < 0) by omega,
               hso, Bool.not_false, ↓reduceDIte]
    exact st_ret_get0 st (-7) hstpos
  · intro hrem hmd htn hvp hso hpc
    unfold asn1_checked_walk_step_typed; dsimp only
    generalize hbase : 4 + (depth - 1) * 4 = base at hlt htn hvp hso ⊢
    generalize hfend : asn1_checked_st_get_typed st base = fend at hlt htn hvp hso ⊢
    generalize htn_eq : asn1_checked_scan_tag_next_typed buf pos fend = tnext at htn hvp hso ⊢
    generalize hvp_eq : asn1_checked_scan_len_next_typed buf tnext fend = vpos at hvp hso ⊢
    generalize hee_eq : vpos + asn1_checked_scan_len_val_typed buf tnext = eend at hso ⊢
    rw [hfd32, hfm2]
    simp only [show ¬ (pos = fend) by omega, show ¬ (pos > fend) by omega,
               show ¬ (remItems ≤ 0) by omega, show ¬ (tnext < 0) by omega, show ¬ (vpos < 0) by omega,
               hso, hpc, decide_true, Bool.not_true, Bool.false_eq_true, hmd, ↓reduceDIte]
    exact st_ret_get0 (asn1_checked_set_record_elem_typed st base pos eend) (-9)
      (by rw [set_record_elem_len]; exact hstpos)
  · intro hrem htn hvp hso hpc hpr
    unfold asn1_checked_walk_step_typed; dsimp only
    generalize hbase : 4 + (depth - 1) * 4 = base at hlt htn hvp hso hpr ⊢
    generalize hfend : asn1_checked_st_get_typed st base = fend at hlt htn hvp hso hpr ⊢
    generalize htn_eq : asn1_checked_scan_tag_next_typed buf pos fend = tnext at htn hvp hso hpr ⊢
    generalize hvp_eq : asn1_checked_scan_len_next_typed buf tnext fend = vpos at hvp hso hpr ⊢
    generalize hvl_eq : asn1_checked_scan_len_val_typed buf tnext = vlen at hso hpr ⊢
    generalize hee_eq : vpos + vlen = eend at hso ⊢
    rw [hfd64, hfd32, hfm2]
    simp only [show ¬ (pos = fend) by omega, show ¬ (pos > fend) by omega,
               show ¬ (remItems ≤ 0) by omega, show ¬ (tnext < 0) by omega, show ¬ (vpos < 0) by omega,
               hso, hpc, show decide ((0 : Int) = 1) = false by decide,
               Bool.not_true, Bool.not_false, Bool.false_eq_true, hpr, ↓reduceDIte]
    exact st_ret_get0 (asn1_checked_set_record_elem_typed st base pos eend) (-8)
      (by rw [set_record_elem_len]; exact hstpos)

/-! ## Section 5b: End-to-End `set-record-elem` & Nested `DerValidTree` Soundness -/

mutual
  /-- Independent textbook DER TLV tree validity on `buf[start..stop)` under `strictSet`:
      every node has a valid X.690 DER tag header (`x690UniversalPcOkSpec`), minimal definite length
      summing exactly to `stop`, primitive nodes satisfy `DerPrimValid`, and constructed nodes
      partition `[vpos, stop)` into contiguous valid `DerValidTree` children; when `strictSet = true`,
      every universal `SET` (cls = 0, tag = 17) child sequence is monotonically non-decreasing in
      `SliceLexLe` across all nesting depths. -/
  inductive DerValidTree (buf : List Int) (strictSet : Bool) : Int → Int → Prop where
    | prim {start tnext vpos vlen cls tag : Int} :
        asn1_checked_asn1_scan_tag_typed buf start (vpos + vlen) =
          Asn1CheckedAsn1tagres.asn1_checked_asn1tagres cls false tag tnext 0 →
        asn1_checked_asn1_scan_len_typed buf tnext (vpos + vlen) =
          Asn1CheckedAsn1lenres.asn1_checked_asn1lenres vlen vpos 0 →
        DerPrimValid buf cls tag vpos vlen →
        DerValidTree buf strictSet start (vpos + vlen)
    | cons {start tnext vpos vlen cls tag : Int} :
        asn1_checked_asn1_scan_tag_typed buf start (vpos + vlen) =
          Asn1CheckedAsn1tagres.asn1_checked_asn1tagres cls true tag tnext 0 →
        asn1_checked_asn1_scan_len_typed buf tnext (vpos + vlen) =
          Asn1CheckedAsn1lenres.asn1_checked_asn1lenres vlen vpos 0 →
        DerValidChildren buf strictSet ((strictSet && decide (cls = 0)) && decide (tag = 17)) none vpos (vpos + vlen) →
        DerValidTree buf strictSet start (vpos + vlen)

  inductive DerValidChildren (buf : List Int) (strictSet : Bool) : Bool → Option (Int × Int) → Int → Int → Prop where
    | done {isSet : Bool} {prev : Option (Int × Int)} {stop : Int} :
        DerValidChildren buf strictSet isSet prev stop stop
    | step {isSet : Bool} {prev : Option (Int × Int)} {cur mid stop : Int} :
        DerValidTree buf strictSet cur mid →
        (isSet = true → ∀ ps pe, prev = some (ps, pe) →
          0 ≤ ps ∧ ps ≤ pe ∧ pe ≤ aU8VecLenTyped buf ∧
          0 ≤ cur ∧ cur ≤ mid ∧ mid ≤ aU8VecLenTyped buf ∧
          SliceLexLe (bufSlice buf ps (pe - ps).toNat) (bufSlice buf cur (mid - cur).toNat)) →
        DerValidChildren buf strictSet isSet (if isSet then some (cur, mid) else prev) mid stop →
        DerValidChildren buf strictSet isSet prev cur stop
end

/-- Previously recorded sibling slice `(ps, pe)` stored in stack frame `k`, or `none` when `ps < 0`. -/
def framePrev (st : List Int) (k : Int) : Option (Int × Int) :=
  let base := 4 + k * 4
  if asn1_checked_st_get_typed st (base + 2) ≥ 0 then
    some (asn1_checked_st_get_typed st (base + 2), asn1_checked_st_get_typed st (base + 3))
  else none

/-- Inductive stack-continuation invariant for `walk-loop`: if the currently open top frame
    completes its remaining children `[pos, fend_top)`, every enclosing frame closes cleanly
    and `Goal` holds. -/
inductive ValidContStack (buf : List Int) (strictSet : Bool) (Goal : Prop) :
    List Int → Nat → Int → Prop where
  | root {st : List Int} {pos fend0 : Int} {isSet0 : Bool} :
      asn1_checked_st_get_typed st 4 = fend0 →
      (asn1_checked_st_get_typed st 5 = 1 ↔ isSet0 = true) →
      (DerValidChildren buf strictSet isSet0 (framePrev st 0) pos fend0 → Goal) →
      ValidContStack buf strictSet Goal st 1 pos
  | child {st : List Int} {d : Nat} {pos fendD : Int} {isSetD : Bool} :
      d ≥ 1 →
      asn1_checked_st_get_typed st (4 + (d : Int) * 4) = fendD →
      (asn1_checked_st_get_typed st (4 + (d : Int) * 4 + 1) = 1 ↔ isSetD = true) →
      (DerValidChildren buf strictSet isSetD (framePrev st d) pos fendD →
        ValidContStack buf strictSet Goal st d fendD) →
      ValidContStack buf strictSet Goal st (d + 1) pos

private theorem framePrev_congr {st1 st2 : List Int} {k : Int}
    (h2 : asn1_checked_st_get_typed st2 (4 + k * 4 + 2) = asn1_checked_st_get_typed st1 (4 + k * 4 + 2))
    (h3 : asn1_checked_st_get_typed st2 (4 + k * 4 + 3) = asn1_checked_st_get_typed st1 (4 + k * 4 + 3)) :
    framePrev st2 k = framePrev st1 k := by
  unfold framePrev; dsimp only; rw [h2, h3]

private theorem validContStack_congr {buf : List Int} {strictSet : Bool} {Goal : Prop}
    {st1 st2 : List Int} {d : Nat} {pos : Int}
    (h : ValidContStack buf strictSet Goal st1 d pos)
    (heq : ∀ j, 4 ≤ j → j < 4 + (d : Int) * 4 →
      asn1_checked_st_get_typed st2 j = asn1_checked_st_get_typed st1 j) :
    ValidContStack buf strictSet Goal st2 d pos := by
  induction h with
  | root hfend hiset hgoal =>
    have h4 := heq 4 (by omega) (by omega)
    have h5 := heq 5 (by omega) (by omega)
    have hfp : framePrev st2 0 = framePrev _ 0 :=
      framePrev_congr (heq 6 (by omega) (by omega)) (heq 7 (by omega) (by omega))
    exact ValidContStack.root (h4.trans hfend) (by rw [h5]; exact hiset) (by rw [hfp]; exact hgoal)
  | child hd' hfend hiset hnext ih =>
    rename_i d' pos' fendD' isSetD'
    have hf := heq (4 + (d' : Int) * 4) (by omega) (by omega)
    have hi := heq (4 + (d' : Int) * 4 + 1) (by omega) (by omega)
    have hfp : framePrev st2 d' = framePrev _ d' :=
      framePrev_congr (heq (4 + (d' : Int) * 4 + 2) (by omega) (by omega))
        (heq (4 + (d' : Int) * 4 + 3) (by omega) (by omega))
    exact ValidContStack.child hd' (hf.trans hfend) (by rw [hi]; exact hiset)
      (fun hch => ih (by rw [← hfp]; exact hch) (fun j hj0 hj1 => heq j hj0 (by omega)))

private theorem validContStack_inv_one {buf : List Int} {strictSet : Bool} {Goal : Prop}
    {st : List Int} {pos : Int}
    (h : ValidContStack buf strictSet Goal st 1 pos) :
    ∃ fend0 isSet0,
      asn1_checked_st_get_typed st 4 = fend0 ∧
      (asn1_checked_st_get_typed st 5 = 1 ↔ isSet0 = true) ∧
      (DerValidChildren buf strictSet isSet0 (framePrev st 0) pos fend0 → Goal) := by
  cases h with
  | root hf hi hg => exact ⟨_, _, hf, hi, hg⟩
  | child hd' _ _ _ => omega

private theorem validContStack_inv_succ {buf : List Int} {strictSet : Bool} {Goal : Prop}
    {st : List Int} {d : Nat} {pos : Int} (hd : d ≥ 1)
    (h : ValidContStack buf strictSet Goal st (d + 1) pos) :
    ∃ fendD isSetD,
      asn1_checked_st_get_typed st (4 + (d : Int) * 4) = fendD ∧
      (asn1_checked_st_get_typed st (4 + (d : Int) * 4 + 1) = 1 ↔ isSetD = true) ∧
      (DerValidChildren buf strictSet isSetD (framePrev st d) pos fendD →
        ValidContStack buf strictSet Goal st d fendD) := by
  cases h with
  | root => omega
  | child _ hf hi hn => exact ⟨_, _, hf, hi, hn⟩

private theorem scan_high_tag_shrink (buf : List Int) (pos end1 end2 cls : Int) (pc : Bool)
    (hpos : 0 ≤ pos)
    (hge : ¬ asn1_checked_scan_high_tag_next_typed buf pos end1 cls pc < 0)
    (hle1 : asn1_checked_scan_high_tag_next_typed buf pos end1 cls pc ≤ end2)
    (hle2 : end2 ≤ end1) :
    asn1_checked_scan_high_tag_next_typed buf pos end2 cls pc =
      asn1_checked_scan_high_tag_next_typed buf pos end1 cls pc ∧
    asn1_checked_scan_high_tag_val_typed buf pos end2 =
      asn1_checked_scan_high_tag_val_typed buf pos end1 := by
  have hb := scan_high_tag_next_bounds buf pos end1 cls pc hpos
  dsimp only at hb
  have hlt_e2 : pos < end2 := by rcases hb with hneg | ⟨h1, _⟩; exact False.elim (hge hneg); omega
  unfold asn1_checked_scan_high_tag_next_typed at hge hle1 ⊢
  unfold asn1_checked_scan_high_tag_val_typed
  by_cases h1 : pos ≥ end1
  · simp only [h1, ↓reduceDIte] at hge; omega
  · simp only [h1, show ¬ (pos ≥ end2) by omega, ↓reduceDIte] at hge hle1 ⊢
    by_cases h128 : asn1_checked_get_u8_typed buf pos = 128
    · simp only [h128, ↓reduceDIte] at hge; omega
    · simp only [h128, ↓reduceDIte] at hge hle1 ⊢
      by_cases hlt1 : asn1_checked_get_u8_typed buf pos < 128
      · simp only [hlt1, ↓reduceDIte] at hge hle1 ⊢; exact ⟨trivial, trivial⟩
      · simp only [hlt1, ↓reduceDIte] at hge hle1 ⊢
        by_cases h2 : pos + 1 ≥ end1
        · simp only [h2, ↓reduceDIte] at hge; omega
        · simp only [h2, ↓reduceDIte] at hge hle1 ⊢
          by_cases hlt2 : asn1_checked_get_u8_typed buf (pos + 1) < 128
          · simp only [hlt2, ↓reduceDIte] at hge hle1 ⊢
            by_cases hok2 : asn1_checked_asn1_universal_pc_ok_p_typed cls
                ((asn1_checked_get_u8_typed buf pos - 128) * 128 + asn1_checked_get_u8_typed buf (pos + 1)) pc = true
            · simp only [hok2, ↓reduceDIte] at hle1
              simp only [show ¬ (pos + 1 ≥ end2) by omega, hlt2, hok2, ↓reduceDIte]; exact ⟨trivial, trivial⟩
            · simp only [Bool.eq_false_iff.2 hok2, Bool.false_eq_true, ↓reduceDIte] at hge; omega
          · simp only [hlt2, ↓reduceDIte] at hge hle1 ⊢
            by_cases h3 : pos + 2 ≥ end1
            · simp only [h3, ↓reduceDIte] at hge; omega
            · simp only [h3, ↓reduceDIte] at hge hle1 ⊢
              by_cases hlt3 : asn1_checked_get_u8_typed buf (pos + 2) < 128
              · simp only [hlt3, ↓reduceDIte] at hge hle1 ⊢
                by_cases hok3 : asn1_checked_asn1_universal_pc_ok_p_typed cls
                    (((asn1_checked_get_u8_typed buf pos - 128) * 128 +
                      (asn1_checked_get_u8_typed buf (pos + 1) - 128)) * 128 +
                      asn1_checked_get_u8_typed buf (pos + 2)) pc = true
                · simp only [hok3, ↓reduceDIte] at hle1
                  simp only [show ¬ (pos + 1 ≥ end2) by omega, show ¬ (pos + 2 ≥ end2) by omega,
                             hlt2, hlt3, hok3, ↓reduceDIte]; exact ⟨trivial, trivial⟩
                · simp only [Bool.eq_false_iff.2 hok3, Bool.false_eq_true, ↓reduceDIte] at hge; omega
              · simp only [hlt3, ↓reduceDIte] at hge hle1 ⊢
                by_cases h4 : pos + 3 ≥ end1
                · simp only [h4, ↓reduceDIte] at hge; omega
                · simp only [h4, ↓reduceDIte] at hge hle1 ⊢
                  by_cases hlt4 : asn1_checked_get_u8_typed buf (pos + 3) < 128
                  · by_cases hok4 : asn1_checked_asn1_universal_pc_ok_p_typed cls
                        ((((asn1_checked_get_u8_typed buf pos - 128) * 128 +
                          (asn1_checked_get_u8_typed buf (pos + 1) - 128)) * 128 +
                          (asn1_checked_get_u8_typed buf (pos + 2) - 128)) * 128 +
                          asn1_checked_get_u8_typed buf (pos + 3)) pc = true
                    · simp only [hlt4, hok4, ↓reduceDIte] at hle1
                      simp only [show ¬ (pos + 1 ≥ end2) by omega, show ¬ (pos + 2 ≥ end2) by omega,
                                 show ¬ (pos + 3 ≥ end2) by omega, hlt2, hlt3, hlt4, hok4, ↓reduceDIte]
                      exact ⟨trivial, trivial⟩
                    · simp only [hlt4, Bool.eq_false_iff.2 hok4, Bool.false_eq_true, ↓reduceDIte] at hge; omega
                  · simp only [hlt4, Bool.false_eq_true, ↓reduceDIte] at hge; omega

private theorem scan_tag_shrink (buf : List Int) (pos end1 end2 : Int)
    (hge : ¬ asn1_checked_scan_tag_next_typed buf pos end1 < 0)
    (hle1 : asn1_checked_scan_tag_next_typed buf pos end1 ≤ end2)
    (hle2 : end2 ≤ end1) :
    asn1_checked_asn1_scan_tag_typed buf pos end2 =
      Asn1CheckedAsn1tagres.asn1_checked_asn1tagres
        (asn1_checked_get_u8_typed buf pos / 64)
        (decide ((asn1_checked_get_u8_typed buf pos / 32) % 2 = 1))
        (asn1_checked_scan_tag_val_typed buf pos end1)
        (asn1_checked_scan_tag_next_typed buf pos end1) 0 := by
  have htb := scan_tag_next_le_end buf pos end1 hge
  have hpos_lt2 : pos < end2 := by omega
  have he2_le_buf : end2 ≤ aU8VecLenTyped buf := by omega
  have hnx_eq : asn1_checked_scan_tag_next_typed buf pos end2 =
      asn1_checked_scan_tag_next_typed buf pos end1 ∧
      asn1_checked_scan_tag_val_typed buf pos end2 =
      asn1_checked_scan_tag_val_typed buf pos end1 := by
    have hc1 : (((decide (pos < 0) || decide (end1 < 0)) || decide (pos > end1)) || decide (end1 > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hc2 : (((decide (pos < 0) || decide (end2 < 0)) || decide (pos > end2)) || decide (end2 > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold asn1_checked_scan_tag_next_typed at hge hle1 ⊢
    unfold asn1_checked_scan_tag_val_typed
    simp only [hc1, hc2, Bool.false_eq_true, show ¬ (pos = end1) by omega, show ¬ (pos = end2) by omega, ↓reduceDIte] at hge hle1 ⊢
    by_cases hlow : Int.fmod (asn1_checked_get_u8_typed buf pos) 32 < 31
    · simp only [hlow, ↓reduceDIte]; exact ⟨trivial, trivial⟩
    · simp only [hlow, ↓reduceDIte] at hge hle1 ⊢
      exact scan_high_tag_shrink buf (pos + 1) end1 end2
        (Int.fdiv (asn1_checked_get_u8_typed buf pos) 64)
        (decide (Int.fmod (Int.fdiv (asn1_checked_get_u8_typed buf pos) 32) 2 = 1))
        (by omega) hge hle1 hle2
  unfold asn1_checked_asn1_scan_tag_typed; dsimp only
  rw [hnx_eq.1, hnx_eq.2, fdiv_pos_eq _ 64 (by omega), fdiv_pos_eq _ 32 (by omega), fmod_pos_eq _ 2 (by omega)]
  simp only [hge, ↓reduceDIte]

private theorem scan_len_shrink (buf : List Int) (pos end1 end2 : Int)
    (hge : ¬ asn1_checked_scan_len_next_typed buf pos end1 < 0)
    (hle1 : asn1_checked_scan_len_next_typed buf pos end1 + asn1_checked_scan_len_val_typed buf pos ≤ end2)
    (hle2 : end2 ≤ end1) :
    asn1_checked_asn1_scan_len_typed buf pos end2 =
      Asn1CheckedAsn1lenres.asn1_checked_asn1lenres
        (asn1_checked_scan_len_val_typed buf pos)
        (asn1_checked_scan_len_next_typed buf pos end1) 0 := by
  have hlb := scan_len_next_le_end buf pos end1 hge
  have hpos_lt2 : pos < end2 := by omega
  have he2_le_buf : end2 ≤ aU8VecLenTyped buf := by omega
  have hnx_eq : asn1_checked_scan_len_next_typed buf pos end2 =
      asn1_checked_scan_len_next_typed buf pos end1 := by
    have hc1 : (((decide (pos < 0) || decide (end1 < 0)) || decide (pos > end1)) || decide (end1 > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hc2 : (((decide (pos < 0) || decide (end2 < 0)) || decide (pos > end2)) || decide (end2 > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold asn1_checked_scan_len_next_typed at hge hle1 ⊢
    simp only [hc1, hc2, Bool.false_eq_true, show ¬ (pos = end1) by omega, show ¬ (pos = end2) by omega, ↓reduceDIte] at hge hle1 ⊢
    by_cases hsh : asn1_checked_get_u8_typed buf pos < 128
    · simp only [hsh, ↓reduceDIte] at hge hle1 ⊢
      have hv : asn1_checked_scan_len_val_typed buf pos = asn1_checked_get_u8_typed buf pos := by
        unfold asn1_checked_scan_len_val_typed; simp only [hsh, ↓reduceDIte]
      by_cases hov1 : asn1_checked_get_u8_typed buf pos > end1 - (pos + 1)
      · simp only [hov1, ↓reduceDIte] at hge; omega
      · simp only [hov1, ↓reduceDIte] at hle1 ⊢
        simp only [show ¬ (asn1_checked_get_u8_typed buf pos > end2 - (pos + 1)) by omega, ↓reduceDIte]
    · simp only [hsh, ↓reduceDIte] at hge hle1 ⊢
      by_cases h80 : (decide (asn1_checked_get_u8_typed buf pos = 128) || decide (asn1_checked_get_u8_typed buf pos = 255)) = true
      · simp only [h80, ↓reduceDIte] at hge; omega
      · simp only [Bool.eq_false_iff.2 h80, Bool.false_eq_true, ↓reduceDIte] at hge hle1 ⊢
        by_cases hk4 : asn1_checked_get_u8_typed buf pos - 128 > 4
        · simp only [hk4, ↓reduceDIte] at hge; omega
        · simp only [hk4, ↓reduceDIte] at hge hle1 ⊢
          by_cases htr1 : end1 - (pos + 1) < asn1_checked_get_u8_typed buf pos - 128
          · simp only [htr1, ↓reduceDIte] at hge; omega
          · simp only [htr1, ↓reduceDIte] at hge hle1 ⊢
            by_cases hf0 : asn1_checked_get_u8_typed buf (pos + 1) = 0
            · simp only [hf0, ↓reduceDIte] at hge; omega
            · simp only [hf0, ↓reduceDIte] at hge hle1 ⊢
              by_cases hf4 : (decide (asn1_checked_get_u8_typed buf pos - 128 = 4) && decide (asn1_checked_get_u8_typed buf (pos + 1) ≥ 128)) = true
              · simp only [hf4, ↓reduceDIte] at hge; omega
              · simp only [Bool.eq_false_iff.2 hf4, Bool.false_eq_true, ↓reduceDIte] at hge hle1 ⊢
                by_cases hmin : asn1_checked_scan_len_val_typed buf pos < 128
                · simp only [hmin, ↓reduceDIte] at hge; omega
                · simp only [hmin, ↓reduceDIte] at hge hle1 ⊢
                  by_cases hov1 : asn1_checked_scan_len_val_typed buf pos > end1 - (pos + 1 + (asn1_checked_get_u8_typed buf pos - 128))
                  · simp only [hov1, ↓reduceDIte] at hge; omega
                  · simp only [hov1, ↓reduceDIte] at hle1 ⊢
                    simp only [show ¬ (end2 - (pos + 1) < asn1_checked_get_u8_typed buf pos - 128) by omega,
                               show ¬ (asn1_checked_scan_len_val_typed buf pos > end2 - (pos + 1 + (asn1_checked_get_u8_typed buf pos - 128))) by omega,
                               ↓reduceDIte]
  unfold asn1_checked_asn1_scan_len_typed; dsimp only
  rw [hnx_eq]; simp only [hge, ↓reduceDIte]

theorem asn1_set_record_elem_exact (st : List Int) (base pos eend : Int)
    (hb0 : 0 ≤ base) (hb1 : base + 4 ≤ aI64VecLenTyped st) :
    let st1 := asn1_checked_set_record_elem_typed st base pos eend
    aI64VecLenTyped st1 = aI64VecLenTyped st ∧
    (asn1_checked_st_get_typed st (base + 1) = 1 →
      asn1_checked_st_get_typed st1 (base + 2) = pos ∧
      asn1_checked_st_get_typed st1 (base + 3) = eend) ∧
    (asn1_checked_st_get_typed st (base + 1) ≠ 1 → st1 = st) ∧
    (∀ j, 0 ≤ j → j < aI64VecLenTyped st → j ≠ base + 2 → j ≠ base + 3 →
      asn1_checked_st_get_typed st1 j = asn1_checked_st_get_typed st j) := by
  dsimp only
  refine ⟨set_record_elem_len st base pos eend, ?_, ?_, fun j hj0 hj1 h2 h3 =>
          set_record_elem_preserves_fend st base pos eend j hb0 hb1 hj0 hj1 h2 h3⟩
  · intro hiset
    unfold asn1_checked_set_record_elem_typed
    simp only [hiset, ↓reduceDIte]
    have hl0 : aI64VecLenTyped (asn1_checked_st_set_typed st (base + 2) pos) = aI64VecLenTyped st := st_set_len _ _ _
    constructor
    · rw [st_get_set_ne _ (base + 3) (base + 2) eend (by omega) (by omega) (by omega) (by omega) (by omega),
          st_get_set_same _ (base + 2) pos (by omega) (by omega)]
    · rw [st_get_set_same _ (base + 3) eend (by omega) (by omega)]
  · intro hne
    unfold asn1_checked_set_record_elem_typed
    simp only [hne, ↓reduceDIte]

private theorem validContStack_step_lift {buf st st1 stOut : List Int} {strictSet : Bool} {Goal : Prop}
    {depth pos eend : Int}
    (hd1 : 1 ≤ depth) (hslen : 4 + depth * 4 ≤ aI64VecLenTyped st)
    (hpos0 : 0 ≤ pos)
    (hso : asn1_checked_set_order_ok_p_typed buf st (4 + (depth - 1) * 4) pos eend = true)
    (hst1_eq : st1 = asn1_checked_set_record_elem_typed st (4 + (depth - 1) * 4) pos eend)
    (heq_out : ∀ j, 4 ≤ j → j < 4 + depth * 4 →
      asn1_checked_st_get_typed stOut j = asn1_checked_st_get_typed st1 j)
    (hcont : ValidContStack buf strictSet Goal st depth.toNat pos)
    (htree : DerValidTree buf strictSet pos eend) :
    ValidContStack buf strictSet Goal stOut depth.toNat eend := by
  let base := 4 + (depth - 1) * 4
  have hsre := asn1_set_record_elem_exact st base pos eend (by omega) (by omega)
  dsimp only at hsre; rw [← hst1_eq] at hsre
  have horder_of : ∀ (isSetTop : Bool),
      (asn1_checked_st_get_typed st (base + 1) = 1 ↔ isSetTop = true) →
      (isSetTop = true → ∀ ps pe, framePrev st (depth - 1) = some (ps, pe) →
        0 ≤ ps ∧ ps ≤ pe ∧ pe ≤ aU8VecLenTyped buf ∧
        0 ≤ pos ∧ pos ≤ eend ∧ eend ≤ aU8VecLenTyped buf ∧
        SliceLexLe (bufSlice buf ps (pe - ps).toNat) (bufSlice buf pos (eend - pos).toNat)) := by
    intro isSetTop hiset hist ps pe hfp
    have h1 : asn1_checked_st_get_typed st (4 + (depth - 1) * 4 + 1) = 1 := hiset.2 hist
    unfold framePrev at hfp; dsimp only at hfp
    by_cases hps0 : asn1_checked_st_get_typed st (4 + (depth - 1) * 4 + 2) ≥ 0
    · simp only [hps0, ↓reduceIte, Option.some.injEq, Prod.mk.injEq] at hfp
      rcases hfp with ⟨hps_eq, hpe_eq⟩
      unfold asn1_checked_set_order_ok_p_typed at hso; dsimp only at hso
      simp only [h1, decide_true, show decide (asn1_checked_st_get_typed st (4 + (depth - 1) * 4 + 2) ≥ 0) = true by
                   simp only [decide_eq_true_eq]; exact hps0, Bool.true_and, ↓reduceDIte] at hso
      rw [hps_eq, hpe_eq] at hso
      exact (asn1_slice_le_iff buf ps pe pos eend).1 hso
    · simp only [hps0, ↓reduceIte] at hfp; cases hfp
  have hfp_st1 : ∀ (isSetTop : Bool),
      (asn1_checked_st_get_typed st (base + 1) = 1 ↔ isSetTop = true) →
      framePrev st1 (depth - 1) = (if isSetTop then some (pos, eend) else framePrev st (depth - 1)) := by
    intro isSetTop hiset
    cases isSetTop with
    | true =>
      have hrec := hsre.2.1 (hiset.2 rfl)
      unfold framePrev; dsimp only
      change (if asn1_checked_st_get_typed st1 (base + 2) ≥ 0 then
        some (asn1_checked_st_get_typed st1 (base + 2), asn1_checked_st_get_typed st1 (base + 3)) else none) = some (pos, eend)
      rw [hrec.1, hrec.2]
      simp only [show pos ≥ 0 by omega, ↓reduceIte]
    | false =>
      have hne : asn1_checked_st_get_typed st (base + 1) ≠ 1 := fun h => by
        have := hiset.1 h; cases this
      rw [hsre.2.2.1 hne]; rfl
  have hfp_eq : framePrev stOut (depth - 1) = framePrev st1 (depth - 1) :=
    framePrev_congr (heq_out (base + 2) (by omega) (by omega))
      (heq_out (base + 3) (by omega) (by omega))
  have hget_f : asn1_checked_st_get_typed stOut base = asn1_checked_st_get_typed st base :=
    (heq_out base (by omega) (by omega)).trans
      (hsre.2.2.2 base (by omega) (by omega) (by omega) (by omega))
  have hget_s : asn1_checked_st_get_typed stOut (base + 1) = asn1_checked_st_get_typed st (base + 1) :=
    (heq_out (base + 1) (by omega) (by omega)).trans
      (hsre.2.2.2 (base + 1) (by omega) (by omega) (by omega) (by omega))
  by_cases hd_one : depth = 1
  · have hdn : depth.toNat = 1 := by omega
    rw [hdn] at hcont ⊢
    rcases validContStack_inv_one hcont with ⟨fend0, isSet0, hf0, his0, hgoal0⟩
    have hb4 : base = 4 := by omega
    have hf_out : asn1_checked_st_get_typed stOut 4 = fend0 := by
      rw [← hb4, hget_f, hb4]; exact hf0
    have hs_out : asn1_checked_st_get_typed stOut 5 = 1 ↔ isSet0 = true := by
      rw [show (5 : Int) = base + 1 by omega, hget_s, show base + 1 = 5 by omega]; exact his0
    have hfp0 : framePrev stOut 0 = (if isSet0 then some (pos, eend) else framePrev st 0) := by
      have h := hfp_st1 isSet0 (by rw [hb4]; exact his0)
      rw [show depth - 1 = 0 by omega] at h hfp_eq
      exact hfp_eq.trans h
    exact ValidContStack.root hf_out hs_out
      (fun hrest => hgoal0 (DerValidChildren.step htree
        (by have ho := horder_of isSet0 (by rw [hb4]; exact his0)
            rw [show depth - 1 = 0 by omega] at ho; exact ho)
        (by rw [← hfp0]; exact hrest)))
  · have hdn : depth.toNat = (depth - 1).toNat + 1 := by omega
    rw [hdn] at hcont ⊢
    rcases validContStack_inv_succ (by omega) hcont with ⟨fendD, isSetD, hfD, hisD, hnext⟩
    have hd'eq : ((depth - 1).toNat : Int) = depth - 1 := by omega
    have hbd' : 4 + ((depth - 1).toNat : Int) * 4 = base := by omega
    have hf_out : asn1_checked_st_get_typed stOut (4 + ((depth - 1).toNat : Int) * 4) = fendD := by
      rw [hbd', hget_f, ← hbd']; exact hfD
    have hs_out : asn1_checked_st_get_typed stOut (4 + ((depth - 1).toNat : Int) * 4 + 1) = 1 ↔ isSetD = true := by
      rw [hbd', hget_s, ← hbd']; exact hisD
    have hfpD : framePrev stOut (depth - 1).toNat = (if isSetD then some (pos, eend) else framePrev st (depth - 1).toNat) := by
      have h := hfp_st1 isSetD (by rw [← hbd']; exact hisD)
      rw [← hd'eq] at h hfp_eq
      exact hfp_eq.trans h
    exact ValidContStack.child (by omega) hf_out hs_out
      (fun hrest =>
        have hparent := hnext (DerValidChildren.step htree
          (by have ho := horder_of isSetD (by rw [← hbd']; exact hisD)
              rw [← hd'eq] at ho; exact ho)
          (by rw [← hfpD]; exact hrest))
        validContStack_congr hparent (fun j hj0 hj1 =>
          (heq_out j hj0 (by omega)).trans
            (hsre.2.2.2 j (by omega) (by omega) (by omega) (by omega))))

theorem asn1_walk_loop_der_tree_sound (m : Nat) :
    ∀ (buf st : List Int) (pos depth maxDepth remItems rootEnd : Int) (strictSet : Bool)
      (Goal : Prop) (hfuel : (m : Int) ≥ 0),
      WalkStackInv buf st depth maxDepth rootEnd →
      ValidContStack buf strictSet Goal st depth.toNat pos →
      asn1_checked_st_get_typed
        (asn1_checked_walk_loop_typed buf pos depth maxDepth remItems strictSet st (m : Int) hfuel) 0 ≥ 0 →
      asn1_checked_st_get_typed
        (asn1_checked_walk_loop_typed buf pos depth maxDepth remItems strictSet st (m : Int) hfuel) 0 = rootEnd ∧
      Goal := by
  have walk_step_der_tree : ∀ (buf st : List Int) (pos depth maxDepth remItems rootEnd : Int)
      (strictSet : Bool) (Goal : Prop),
      WalkStackInv buf st depth maxDepth rootEnd →
      ValidContStack buf strictSet Goal st depth.toNat pos →
      let st1 := asn1_checked_walk_step_typed buf pos depth maxDepth remItems strictSet st
      (asn1_checked_st_get_typed st1 0 = 0 →
        WalkStackInv buf st1 (asn1_checked_st_get_typed st1 2) maxDepth rootEnd ∧
        ValidContStack buf strictSet Goal st1 (asn1_checked_st_get_typed st1 2).toNat (asn1_checked_st_get_typed st1 1)) ∧
      (asn1_checked_st_get_typed st1 0 > 0 →
        asn1_checked_st_get_typed st1 0 = rootEnd ∧ Goal) := by
    intro buf st pos depth maxDepth remItems rootEnd strictSet Goal hinv hcont
    have hpres := (walk_step_preserves_inv buf st pos depth maxDepth remItems rootEnd strictSet hinv).2.1
    rcases hinv with ⟨hd1, hdm, hm128, hslen, hre0, hrebuf, hslot4, hframes⟩
    dsimp only at hpres ⊢
    generalize hres : asn1_checked_walk_step_typed buf pos depth maxDepth remItems strictSet st = res at hpres ⊢
    unfold asn1_checked_walk_step_typed at hres
    dsimp only at hres
    have hstpos : 0 < aI64VecLenTyped st := by omega
    generalize hbase : 4 + (depth - 1) * 4 = base at hres
    generalize hfend : asn1_checked_st_get_typed st base = fend at hres
    by_cases hpe : pos = fend
    · simp only [hpe, ↓reduceDIte] at hres
      by_cases htop0 : depth - 1 = 0
      · simp only [htop0, ↓reduceDIte] at hres
        have hd_eq : depth.toNat = 1 := by omega
        rw [hd_eq] at hcont
        rcases validContStack_inv_one hcont with ⟨fend0, isSet0, hf0, _, hgoal⟩
        have hfeq : fend = rootEnd := by rw [← hfend, ← hbase, htop0]; simpa using hslot4
        have hfeq0 : fend = fend0 := by rw [← hf0, ← hfend, ← hbase, htop0]; simp
        rw [hpe, hfeq0] at hgoal
        rw [← hres, st_ret_get0 _ _ hstpos, hfeq]
        exact ⟨fun h0 => by omega, fun _ => ⟨rfl, hgoal DerValidChildren.done⟩⟩
      · simp only [htop0, ↓reduceDIte] at hres
        have hdn : depth.toNat = (depth - 1).toNat + 1 := by omega
        rw [hdn] at hcont
        rcases validContStack_inv_succ (by omega) hcont with ⟨fendD, isSetD, hfD, _, hnext⟩
        have hd'eq : ((depth - 1).toNat : Int) = depth - 1 := by omega
        have hfeq : fend = fendD := by rw [← hfend, ← hbase, ← hd'eq]; exact hfD
        subst hfeq
        have hc := st_cont_gets st fend (depth - 1) remItems (by omega)
        rw [hpe] at hnext
        have hparent := hnext DerValidChildren.done
        refine ⟨fun h0 => ⟨hpres h0, ?_⟩, fun hgt => by rw [← hres, hc.2.1] at hgt; omega⟩
        rw [← hres, hc.2.2.2.1, hc.2.2.1]
        exact validContStack_congr hparent (fun j hj0 hj1 => hc.2.2.2.2.2 j hj0 (by omega))
    · simp only [hpe, ↓reduceDIte] at hres
      by_cases hpg : pos > fend
      · simp only [hpg, ↓reduceDIte] at hres
        rw [← hres, st_ret_get0 _ _ hstpos]; exact ⟨fun h => by omega, fun h => by omega⟩
      · simp only [hpg, ↓reduceDIte] at hres
        by_cases hrem : remItems ≤ 0
        · simp only [hrem, ↓reduceDIte] at hres
          rw [← hres, st_ret_get0 _ _ hstpos]; exact ⟨fun h => by omega, fun h => by omega⟩
        · simp only [hrem, ↓reduceDIte] at hres
          generalize htn_eq : asn1_checked_scan_tag_next_typed buf pos fend = tnext at hres
          by_cases htn : tnext < 0
          · simp only [htn, ↓reduceDIte] at hres
            rw [← hres, st_ret_get0 _ _ hstpos]; exact ⟨fun h => by omega, fun h => by omega⟩
          · simp only [htn, ↓reduceDIte] at hres
            have htb := scan_tag_next_le_end buf pos fend (by rw [htn_eq]; exact htn)
            rw [htn_eq] at htb
            generalize hvp_eq : asn1_checked_scan_len_next_typed buf tnext fend = vpos at hres
            by_cases hvp : vpos < 0
            · simp only [hvp, ↓reduceDIte] at hres
              rw [← hres, st_ret_get0 _ _ hstpos]; exact ⟨fun h => by omega, fun h => by omega⟩
            · simp only [hvp, ↓reduceDIte] at hres
              have hlb := scan_len_next_le_end buf tnext fend (by rw [hvp_eq]; exact hvp)
              rw [hvp_eq] at hlb
              generalize hvl_eq : asn1_checked_scan_len_val_typed buf tnext = vlen at hres hlb
              generalize hee_eq : vpos + vlen = eend at hres hlb
              by_cases hso : asn1_checked_set_order_ok_p_typed buf st base pos eend = true
              · simp only [hso, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hres
                generalize hst1_eq : asn1_checked_set_record_elem_typed st base pos eend = st1 at hres
                have hst1_len : aI64VecLenTyped st1 = aI64VecLenTyped st := by
                  rw [← hst1_eq]; exact set_record_elem_len _ _ _ _
                have htag_sh : asn1_checked_asn1_scan_tag_typed buf pos eend =
                    Asn1CheckedAsn1tagres.asn1_checked_asn1tagres
                      (asn1_checked_get_u8_typed buf pos / 64)
                      (decide ((asn1_checked_get_u8_typed buf pos / 32) % 2 = 1))
                      (asn1_checked_scan_tag_val_typed buf pos fend) tnext 0 := by
                  have h := scan_tag_shrink buf pos fend eend (by rw [htn_eq]; exact htn) (by rw [htn_eq]; omega) (by omega)
                  rw [htn_eq] at h; exact h
                have hlen_sh : asn1_checked_asn1_scan_len_typed buf tnext eend =
                    Asn1CheckedAsn1lenres.asn1_checked_asn1lenres vlen vpos 0 := by
                  have h := scan_len_shrink buf tnext fend eend (by rw [hvp_eq]; exact hvp) (by rw [hvp_eq, hvl_eq]; omega) (by omega)
                  rw [hvp_eq, hvl_eq] at h; exact h
                have hfd64 := fdiv_pos_eq (asn1_checked_get_u8_typed buf pos) 64 (by omega)
                have hfd32 := fdiv_pos_eq (asn1_checked_get_u8_typed buf pos) 32 (by omega)
                have hfm2 := fmod_pos_eq (asn1_checked_get_u8_typed buf pos / 32) 2 (by omega)
                rw [hfd64, hfd32, hfm2] at hres
                by_cases hpc : decide ((asn1_checked_get_u8_typed buf pos / 32) % 2 = 1) = true
                · simp only [hpc, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hres
                  by_cases hmd : depth ≥ maxDepth
                  · simp only [hmd, ↓reduceDIte] at hres
                    rw [← hres, st_ret_get0 _ _ (by omega)]; exact ⟨fun h => by omega, fun h => by omega⟩
                  · simp only [hmd, ↓reduceDIte] at hres
                    let isSetChild : Bool := (strictSet && decide (asn1_checked_get_u8_typed buf pos / 64 = 0)) &&
                      decide (asn1_checked_scan_tag_val_typed buf pos fend = 17)
                    generalize hst2_eq : asn1_checked_push_child_frame_typed st1 depth eend strictSet
                      (asn1_checked_get_u8_typed buf pos / 64)
                      (asn1_checked_scan_tag_val_typed buf pos fend) = st2 at hres
                    have hpf : aI64VecLenTyped st2 = aI64VecLenTyped st1 ∧
                        asn1_checked_st_get_typed st2 (4 + depth * 4) = eend ∧
                        asn1_checked_st_get_typed st2 (4 + depth * 4 + 1) = (if _h : isSetChild = true then 1 else 0) ∧
                        asn1_checked_st_get_typed st2 (4 + depth * 4 + 2) = -1 ∧
                        (∀ j, 0 ≤ j → j < aI64VecLenTyped st1 → (j < 4 + depth * 4 ∨ 4 + depth * 4 + 4 ≤ j) →
                          asn1_checked_st_get_typed st2 j = asn1_checked_st_get_typed st1 j) := by
                      rw [← hst2_eq]; unfold asn1_checked_push_child_frame_typed
                      have h := push_frame_gets st1 depth eend
                        (if _h : isSetChild = true then 1 else 0) (-1) (-1) (by omega) (by rw [hst1_len]; omega)
                      exact ⟨h.1, h.2.1, h.2.2.1, h.2.2.2.1, h.2.2.2.2.2⟩
                    have hc := st_cont_gets st2 vpos (depth + 1) (remItems - 1) (by rw [hpf.1, hst1_len]; omega)
                    refine ⟨fun h0 => ⟨hpres h0, ?_⟩, fun hgt => by rw [← hres, hc.2.1] at hgt; omega⟩
                    rw [← hres, hc.2.2.2.1, hc.2.2.1]
                    have hdn1 : (depth + 1).toNat = depth.toNat + 1 := by omega
                    have hdt : (depth.toNat : Int) = depth := by omega
                    rw [hdn1]
                    have hf_child : asn1_checked_st_get_typed (asn1_checked_st_cont_typed st2 vpos (depth + 1) (remItems - 1))
                        (4 + (depth.toNat : Int) * 4) = eend := by
                      rw [hdt, hc.2.2.2.2.2 (4 + depth * 4) (by omega) (by rw [hpf.1, hst1_len]; omega), hpf.2.1]
                    have hs_child : asn1_checked_st_get_typed (asn1_checked_st_cont_typed st2 vpos (depth + 1) (remItems - 1))
                        (4 + (depth.toNat : Int) * 4 + 1) = 1 ↔ isSetChild = true := by
                      rw [hdt, hc.2.2.2.2.2 (4 + depth * 4 + 1) (by omega) (by rw [hpf.1, hst1_len]; omega), hpf.2.2.1]
                      cases isSetChild <;> simp
                    have hfp_none : framePrev (asn1_checked_st_cont_typed st2 vpos (depth + 1) (remItems - 1)) depth.toNat = none := by
                      unfold framePrev; dsimp only
                      rw [hdt, hc.2.2.2.2.2 (4 + depth * 4 + 2) (by omega) (by rw [hpf.1, hst1_len]; omega), hpf.2.2.2.1]
                      simp
                    exact ValidContStack.child (by omega) hf_child hs_child (fun hchildren => by
                      rw [hfp_none] at hchildren
                      have htree : DerValidTree buf strictSet pos eend := by
                        rw [← hee_eq] at htag_sh hlen_sh hchildren ⊢
                        rw [hpc] at htag_sh
                        exact DerValidTree.cons htag_sh hlen_sh hchildren
                      exact validContStack_step_lift hd1 (by omega) htb.1 (by rw [hbase]; exact hso)
                        (by rw [hbase]; exact hst1_eq.symm)
                        (fun j hj0 hj1 =>
                          (hc.2.2.2.2.2 j hj0 (by rw [hpf.1, hst1_len]; omega)).trans
                            (hpf.2.2.2.2 j (by omega) (by rw [hst1_len]; omega) (Or.inl hj1)))
                        hcont htree)
                · have hpcf : decide ((asn1_checked_get_u8_typed buf pos / 32) % 2 = 1) = false := by
                    cases h : decide ((asn1_checked_get_u8_typed buf pos / 32) % 2 = 1)
                    · rfl
                    · exact False.elim (hpc h)
                  simp only [hpcf, Bool.not_false, ↓reduceDIte] at hres
                  by_cases hpr : asn1_checked_asn1_prim_content_valid_p_typed buf
                      (asn1_checked_get_u8_typed buf pos / 64)
                      (asn1_checked_scan_tag_val_typed buf pos fend) vpos vlen = true
                  · simp only [hpr, ↓reduceDIte] at hres
                    have hc := st_cont_gets st1 eend depth (remItems - 1) (by rw [hst1_len]; omega)
                    refine ⟨fun h0 => ⟨hpres h0, ?_⟩, fun hgt => by rw [← hres, hc.2.1] at hgt; omega⟩
                    rw [← hres, hc.2.2.2.1, hc.2.2.1]
                    have htree : DerValidTree buf strictSet pos eend := by
                      rw [← hee_eq] at htag_sh hlen_sh ⊢
                      rw [hpcf] at htag_sh
                      exact DerValidTree.prim htag_sh hlen_sh (asn1_prim_content_valid_sound buf _ _ vpos vlen hpr)
                    exact validContStack_step_lift hd1 (by omega) htb.1 (by rw [hbase]; exact hso)
                      (by rw [hbase]; exact hst1_eq.symm)
                      (fun j hj0 hj1 => hc.2.2.2.2.2 j hj0 (by rw [hst1_len]; omega))
                      hcont htree
                  · simp only [show asn1_checked_asn1_prim_content_valid_p_typed buf
                                 (asn1_checked_get_u8_typed buf pos / 64)
                                 (asn1_checked_scan_tag_val_typed buf pos fend) vpos vlen = false by
                                 cases h : asn1_checked_asn1_prim_content_valid_p_typed buf _ _ _ _
                                 · rfl
                                 · exact False.elim (hpr h),
                               Bool.false_eq_true, ↓reduceDIte] at hres
                    rw [← hres, st_ret_get0 _ _ (by omega)]; exact ⟨fun h => by omega, fun h => by omega⟩
              · simp only [show asn1_checked_set_order_ok_p_typed buf st base pos eend = false by
                             cases h : asn1_checked_set_order_ok_p_typed buf st base pos eend
                             · rfl
                             · exact False.elim (hso h),
                           Bool.not_false, ↓reduceDIte] at hres
                rw [← hres, st_ret_get0 _ _ hstpos]; exact ⟨fun h => by omega, fun h => by omega⟩
  induction m with
  | zero =>
    intro buf st pos depth maxDepth remItems rootEnd strictSet Goal hfuel hinv _ hge
    have hd1 := hinv.1; have hslen := hinv.2.2.2.1; have hdm := hinv.2.1
    rw [asn1_checked_walk_loop_typed] at hge ⊢
    simp only [show ¬ (depth ≤ 0) by omega, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte] at hge ⊢
    rw [st_ret_get0 _ _ (by omega)] at hge; omega
  | succ m ih =>
    intro buf st pos depth maxDepth remItems rootEnd strictSet Goal hfuel hinv hcont hge
    have hd1 := hinv.1
    rw [asn1_checked_walk_loop_typed] at hge ⊢
    simp only [show ¬ (depth ≤ 0) by omega, show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega,
               show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, ↓reduceDIte] at hge ⊢
    have hst := walk_step_der_tree buf st pos depth maxDepth remItems rootEnd strictSet Goal hinv hcont
    dsimp only at hst
    generalize hst1 : asn1_checked_walk_step_typed buf pos depth maxDepth remItems strictSet st = st1 at hst hge ⊢
    by_cases h0 : asn1_checked_st_get_typed st1 0 = 0
    · simp only [h0, ↓reduceDIte] at hge ⊢
      have hnext := hst.1 h0
      exact ih buf st1 (asn1_checked_st_get_typed st1 1) (asn1_checked_st_get_typed st1 2)
        maxDepth (asn1_checked_st_get_typed st1 3) rootEnd strictSet Goal (by omega) hnext.1 hnext.2 hge
    · simp only [h0, ↓reduceDIte] at hge ⊢
      exact hst.2 (by omega)

theorem asn1_validate_der_tree_sound (buf : List Int) (off n maxDepth maxItems res : Int) (strictSet : Bool)
    (hok : asn1_checked_asn1_validate_typed buf off n maxDepth maxItems strictSet = res)
    (hge : 0 ≤ res) :
    0 ≤ off ∧ 0 < n ∧ off < res ∧ res ≤ off + n ∧ off + n ≤ aU8VecLenTyped buf ∧
    DerValidTree buf strictSet off res := by
  by_cases hbad : maxDepth < 1 ∨ maxDepth > 128 ∨ off < 0 ∨ n ≤ 0 ∨
      off + n > aU8VecLenTyped buf ∨ maxItems < 1 ∨ maxItems > 1048576
  · have := (asn1_validate_bounds_and_guards buf [] off n maxDepth maxItems strictSet).2.1 hbad
    rw [this] at hok; omega
  · have hd_ok : 1 ≤ maxDepth ∧ maxDepth ≤ 128 := by omega
    have hslen := (asn1_stack_len_exact maxDepth).1 hd_ok
    have hst_len := i64Len_make (4 + maxDepth * 4) 0 (by omega)
    have hsp_t : asn1_checked_check_span_typed (aU8VecLenTyped buf) off n = true :=
      (check_span_iff _ _ _).2 ⟨u8Len_nonneg buf, by omega, by omega, by omega, by omega⟩
    unfold asn1_checked_asn1_validate_typed asn1_checked_asn1_validate_with_stack_typed asn1_checked_asn1_validate_into_typed at hok
    simp only [show (decide (maxDepth < 1) || decide (maxDepth > 128)) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               hslen, hst_len, hsp_t,
               show (decide (4 + maxDepth * 4 ≥ 1) && decide (4 + maxDepth * 4 ≤ 516)) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               show ((decide (4 + maxDepth * 4 < 1) || decide (4 + maxDepth * 4 < 1)) ||
                     decide (4 + maxDepth * 4 < 4 + maxDepth * 4)) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               show ¬ (4 + maxDepth * 4 < 1) by omega,
               show ¬ (4 + maxDepth * 4 < 4 + maxDepth * 4) by omega,
               show ¬ (off < 0) by omega, show ¬ (n ≤ 0) by omega,
               show ¬ (maxItems < 1) by omega,
               show decide (maxItems > 1048576) = false by simp only [decide_eq_false_iff_not]; omega,
               decide_false, Bool.false_or, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok
    generalize htn_eq : asn1_checked_scan_tag_next_typed buf off (off + n) = tnext at hok
    by_cases htn : tnext < 0
    · simp only [htn, ↓reduceDIte] at hok
      rw [st_ret_get0 _ _ (by rw [hst_len]; omega)] at hok; omega
    · simp only [htn, ↓reduceDIte] at hok
      have htb := scan_tag_next_le_end buf off (off + n) (by rw [htn_eq]; exact htn)
      rw [htn_eq] at htb
      generalize hvp_eq : asn1_checked_scan_len_next_typed buf tnext (off + n) = vpos at hok
      by_cases hvp : vpos < 0
      · simp only [hvp, ↓reduceDIte] at hok
        rw [st_ret_get0 _ _ (by rw [hst_len]; omega)] at hok; omega
      · simp only [hvp, ↓reduceDIte] at hok
        have hlb := scan_len_next_le_end buf tnext (off + n) (by rw [hvp_eq]; exact hvp)
        rw [hvp_eq] at hlb
        have hfd64 := fdiv_pos_eq (asn1_checked_get_u8_typed buf off) 64 (by omega)
        have hfd32 := fdiv_pos_eq (asn1_checked_get_u8_typed buf off) 32 (by omega)
        have hfm2 := fmod_pos_eq (asn1_checked_get_u8_typed buf off / 32) 2 (by omega)
        rw [hfd64, hfd32, hfm2] at hok
        generalize hvl_eq : asn1_checked_scan_len_val_typed buf tnext = vlen at hok hlb
        generalize hee_eq : vpos + vlen = eend at hok hlb
        have htag_sh : asn1_checked_asn1_scan_tag_typed buf off eend =
            Asn1CheckedAsn1tagres.asn1_checked_asn1tagres
              (asn1_checked_get_u8_typed buf off / 64)
              (decide ((asn1_checked_get_u8_typed buf off / 32) % 2 = 1))
              (asn1_checked_scan_tag_val_typed buf off (off + n)) tnext 0 := by
          have h := scan_tag_shrink buf off (off + n) eend (by rw [htn_eq]; exact htn) (by rw [htn_eq]; omega) (by omega)
          rw [htn_eq] at h; exact h
        have hlen_sh : asn1_checked_asn1_scan_len_typed buf tnext eend =
            Asn1CheckedAsn1lenres.asn1_checked_asn1lenres vlen vpos 0 := by
          have h := scan_len_shrink buf tnext (off + n) eend (by rw [hvp_eq]; exact hvp) (by rw [hvp_eq, hvl_eq]; omega) (by omega)
          rw [hvp_eq, hvl_eq] at h; exact h
        by_cases hpc : decide ((asn1_checked_get_u8_typed buf off / 32) % 2 = 1) = true
        · simp only [hpc, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok
          generalize hst1_eq : asn1_checked_push_frame_typed (aI64VecMakeTyped (4 + maxDepth * 4) 0) 0 eend
            (if _h : (strictSet && decide (asn1_checked_get_u8_typed buf off / 64 = 0) &&
                      decide (asn1_checked_scan_tag_val_typed buf off (off + n) = 17)) = true then 1 else 0)
            (-1) (-1) = st1 at hok
          have hpf := push_frame_gets (aI64VecMakeTyped (4 + maxDepth * 4) 0) 0 eend
            (if _h : (strictSet && decide (asn1_checked_get_u8_typed buf off / 64 = 0) &&
                      decide (asn1_checked_scan_tag_val_typed buf off (off + n) = 17)) = true then 1 else 0)
            (-1) (-1) (by omega) (by rw [hst_len]; omega)
          rw [hst1_eq] at hpf
          have hinv : WalkStackInv buf st1 1 maxDepth eend := by
            refine ⟨by omega, hd_ok.1, hd_ok.2, by rw [hpf.1, hst_len]; omega, by omega, by omega,
                    by simpa using hpf.2.1, fun k hk0 hkd => ?_⟩
            have hk0' : k = 0 := by omega
            subst hk0'; have h4 := hpf.2.1; simp only [Int.zero_mul, Int.add_zero] at h4 ⊢; omega
          have hfp0 : framePrev st1 0 = none := by
            unfold framePrev; dsimp only
            have h6 := hpf.2.2.2.1; simp only [Int.zero_mul, Int.add_zero] at h6 ⊢; rw [h6]; simp
          have hs0 : asn1_checked_st_get_typed st1 5 = 1 ↔
              ((strictSet && decide (asn1_checked_get_u8_typed buf off / 64 = 0)) &&
               decide (asn1_checked_scan_tag_val_typed buf off (off + n) = 17)) = true := by
            have h5 := hpf.2.2.1; rw [show (4 + 0 * 4 + 1 : Int) = 5 by decide] at h5
            rw [h5]
            cases ((strictSet && decide (asn1_checked_get_u8_typed buf off / 64 = 0)) &&
                   decide (asn1_checked_scan_tag_val_typed buf off (off + n) = 17)) <;> simp
          have hcont : ValidContStack buf strictSet (DerValidTree buf strictSet off eend) st1 1 vpos :=
            ValidContStack.root (by simpa using hpf.2.1) hs0 (fun hchildren => by
              rw [hfp0] at hchildren
              rw [← hee_eq] at htag_sh hlen_sh hchildren ⊢
              rw [hpc] at htag_sh
              exact DerValidTree.cons htag_sh hlen_sh hchildren)
          have hfuel0 : 0 ≤ (2 * if _h : maxItems < n then maxItems else n) + 4 := by split <;> omega
          have hfn : (((2 * if _h : maxItems < n then maxItems else n) + 4).toNat : Int) =
              (2 * if _h : maxItems < n then maxItems else n) + 4 := by omega
          have hwl := asn1_walk_loop_der_tree_sound ((2 * if _h : maxItems < n then maxItems else n) + 4).toNat
            buf st1 vpos 1 maxDepth (maxItems - 1) eend strictSet
            (DerValidTree buf strictSet off eend) (by omega) hinv hcont
          have heq : asn1_checked_walk_loop_typed buf vpos 1 maxDepth (maxItems - 1) strictSet st1
              ((2 * if _h : maxItems < n then maxItems else n) + 4) (by omega) =
              asn1_checked_walk_loop_typed buf vpos 1 maxDepth (maxItems - 1) strictSet st1
              (((2 * if _h : maxItems < n then maxItems else n) + 4).toNat : Int) (by omega) := by
            congr 1; exact hfn.symm
          rw [heq] at hok
          have hres' := hwl (by rw [hok]; exact hge)
          rw [hok] at hres'
          exact ⟨by omega, by omega, by omega, by omega, by omega, by rw [hres'.1]; exact hres'.2⟩
        · have hpcf : decide ((asn1_checked_get_u8_typed buf off / 32) % 2 = 1) = false := by
            cases h : decide ((asn1_checked_get_u8_typed buf off / 32) % 2 = 1)
            · rfl
            · exact False.elim (hpc h)
          simp only [hpcf, Bool.not_false, ↓reduceDIte] at hok
          by_cases hpr : asn1_checked_asn1_prim_content_valid_p_typed buf
              (asn1_checked_get_u8_typed buf off / 64)
              (asn1_checked_scan_tag_val_typed buf off (off + n)) vpos vlen = true
          · simp only [hpr, ↓reduceDIte] at hok
            rw [st_ret_get0 _ _ (by rw [hst_len]; omega)] at hok
            have htree : DerValidTree buf strictSet off eend := by
              rw [← hee_eq] at htag_sh hlen_sh ⊢
              rw [hpcf] at htag_sh
              exact DerValidTree.prim htag_sh hlen_sh (asn1_prim_content_valid_sound buf _ _ vpos vlen hpr)
            exact ⟨by omega, by omega, by omega, by omega, by omega, by rw [← hok]; exact htree⟩
          · simp only [show asn1_checked_asn1_prim_content_valid_p_typed buf
                         (asn1_checked_get_u8_typed buf off / 64)
                         (asn1_checked_scan_tag_val_typed buf off (off + n)) vpos vlen = false by
                         cases h : asn1_checked_asn1_prim_content_valid_p_typed buf _ _ _ _
                         · rfl
                         · exact False.elim (hpr h),
                       Bool.false_eq_true, ↓reduceDIte] at hok
            rw [st_ret_get0 _ _ (by rw [hst_len]; omega)] at hok; omega

theorem asn1_valid_der_tree_sound (buf : List Int) (off n maxDepth maxItems : Int) (strictSet : Bool)
    (hok : asn1_checked_asn1_valid_p_typed buf off n maxDepth maxItems strictSet = true) :
    0 ≤ off ∧ 0 < n ∧ off + n ≤ aU8VecLenTyped buf ∧
    DerValidTree buf strictSet off (off + n) := by
  have hv := (asn1_validate_bounds_and_guards buf [] off n maxDepth maxItems strictSet).2.2.1 hok
  have ht := asn1_validate_der_tree_sound buf off n maxDepth maxItems (off + n) strictSet hv.2.2.2 (by omega)
  exact ⟨hv.1, hv.2.1, hv.2.2.1, ht.2.2.2.2.2⟩

/-! ## Section 6: Canonical Checked DER Encoders & Decoder Roundtrips -/

private theorem get_put_same (xs : List Int) (wp b : Int) (h0 : 0 ≤ wp)
    (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    asn1_checked_get_u8_typed (asn1_checked_put_u8_typed xs wp b) wp = b := by
  rw [put_u8_eq xs wp b h0 h1 hb0 hb1, get_u8_eq _ wp h0 (by rw [u8Len_set]; exact h1),
      u8Ref_set_same xs wp b h0 h1 hb0 hb1]

private theorem get_put_ne (xs : List Int) (wp j b : Int) (h0 : 0 ≤ wp)
    (h1 : wp < aU8VecLenTyped xs) (hj0 : 0 ≤ j) (hj1 : j < aU8VecLenTyped xs) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) (hne : j ≠ wp) :
    asn1_checked_get_u8_typed (asn1_checked_put_u8_typed xs wp b) j = asn1_checked_get_u8_typed xs j := by
  rw [put_u8_eq xs wp b h0 h1 hb0 hb1, get_u8_eq _ j hj0 (by rw [u8Len_set]; exact hj1),
      get_u8_eq xs j hj0 hj1, u8Ref_set_ne xs wp j b h0 hj0 hne]

private theorem encode_len_core (out : List Int) (wp n : Int)
    (hn0 : 0 ≤ n) (hn1 : n ≤ 2147483647) (hwp0 : 0 ≤ wp)
    (hfit : wp + x690LenSizeSpec n ≤ aU8VecLenTyped out) :
    let w := asn1_checked_asn1_encode_len_typed out wp n
    let sz := x690LenSizeSpec n
    aU8VecLenTyped w = aU8VecLenTyped out ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + sz ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
    (∀ endv, wp + sz + n ≤ endv → endv ≤ aU8VecLenTyped out →
      asn1_checked_asn1_scan_len_typed w wp endv =
        Asn1CheckedAsn1lenres.asn1_checked_asn1lenres n (wp + sz) 0) := by
  dsimp only
  have hln := u8Len_nonneg out
  have hsz_eq : asn1_checked_asn1_len_size_typed n = x690LenSizeSpec n := asn1_len_size_exact n
  have hsz_rng : 1 ≤ x690LenSizeSpec n ∧ x690LenSizeSpec n ≤ 5 := by
    unfold x690LenSizeSpec; repeat (first | split | omega)
  have hsp : asn1_checked_check_span_typed (aU8VecLenTyped out) wp (x690LenSizeSpec n) = true :=
    (check_span_iff _ _ _).2 ⟨hln, hwp0, by omega, by omega, by omega⟩
  unfold asn1_checked_asn1_encode_len_typed
  dsimp only
  rw [hsz_eq]
  simp only [show ¬ (x690LenSizeSpec n = 0) by omega, hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  by_cases h1 : n < 128
  · have hs : x690LenSizeSpec n = 1 := by unfold x690LenSizeSpec; simp only [show ¬ (n < 0 ∨ n > 2147483647) by omega, h1, ↓reduceIte]
    simp only [hs, ↓reduceDIte]
    rw [put_u8_eq out wp n hwp0 (by omega) hn0 (by omega)]
    refine ⟨u8Len_set _ _ _, fun j hj ho => u8Ref_set_ne _ _ _ _ hwp0 hj (by omega), fun endv he1 he2 => ?_⟩
    have gb0 : asn1_checked_get_u8_typed (aU8VecSetTyped out wp n) wp = n := by
      rw [get_u8_eq _ wp hwp0 (by rw [u8Len_set]; omega), u8Ref_set_same out wp n hwp0 (by omega) hn0 (by omega)]
    have hsf := (asn1_scan_len_short_form_exact (aU8VecSetTyped out wp n) wp endv hwp0 (by omega) (by rw [u8Len_set]; exact he2) (by rw [gb0]; exact h1)).1
    rw [gb0] at hsf; exact hsf (by omega)
  · by_cases h2 : n < 256
    · have hs : x690LenSizeSpec n = 2 := by
        unfold x690LenSizeSpec; simp only [show ¬ (n < 0 ∨ n > 2147483647) by omega, h1, h2, ↓reduceIte]
      simp only [hs, show ¬ ((2 : Int) = 1) by decide, ↓reduceDIte]
      rw [put_u8_eq out wp 129 hwp0 (by omega) (by omega) (by omega),
          put_u8_eq _ (wp + 1) n (by omega) (by rw [u8Len_set]; omega) hn0 (by omega)]
      have hl : aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped out wp 129) (wp + 1) n) = aU8VecLenTyped out := by
        rw [u8Len_set, u8Len_set]
      refine ⟨hl, fun j hj ho => by rw [u8Ref_set_ne _ _ _ _ (by omega) hj (by omega), u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)], fun endv he1 he2 => ?_⟩
      have g0 : asn1_checked_get_u8_typed (aU8VecSetTyped (aU8VecSetTyped out wp 129) (wp + 1) n) wp = 129 := by
        rw [get_u8_eq _ wp hwp0 (by rw [hl]; omega), u8Ref_set_ne _ _ _ _ (by omega) hwp0 (by omega),
            u8Ref_set_same out wp 129 hwp0 (by omega) (by omega) (by omega)]
      have g1 : asn1_checked_get_u8_typed (aU8VecSetTyped (aU8VecSetTyped out wp 129) (wp + 1) n) (wp + 1) = n := by
        rw [get_u8_eq _ (wp + 1) (by omega) (by rw [hl]; omega),
            u8Ref_set_same _ (wp + 1) n (by omega) (by rw [u8Len_set]; omega) hn0 (by omega)]
      have hc : (((decide (wp < 0) || decide (endv < 0)) || decide (wp > endv)) || decide (endv > aU8VecLenTyped out)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      unfold asn1_checked_asn1_scan_len_typed asn1_checked_scan_len_next_typed asn1_checked_scan_len_val_typed
      dsimp only
      rw [hl, hc, g0, g1]
      simp only [show ¬ ((129 : Int) < 128) by decide,
                 show (decide ((129 : Int) = 128) || decide ((129 : Int) = 255)) = false by decide,
                 show (129 : Int) - 128 = 1 by decide, show ¬ ((1 : Int) > 4) by decide,
                 show decide ((1 : Int) = 4) = false by decide, Bool.false_and,
                 Bool.false_eq_true, show ¬ (wp = endv) by omega,
                 show ¬ (endv - (wp + 1) < 1) by omega, show ¬ (n = 0) by omega, show ¬ (n < 128) by omega,
                 show ¬ (n > endv - (wp + 2)) by omega, show ¬ (wp + 2 < 0) by omega,
                 show wp + 1 + 1 = wp + 2 by omega, ↓reduceDIte]
    · by_cases h3 : n < 65536
      · have hs : x690LenSizeSpec n = 3 := by
          unfold x690LenSizeSpec; simp only [show ¬ (n < 0 ∨ n > 2147483647) by omega, h1, h2, h3, ↓reduceIte]
        simp only [hs, show ¬ ((3 : Int) = 1) by decide, show ¬ ((3 : Int) = 2) by decide, ↓reduceDIte]
        rw [fdiv_pos_eq n 256 (by omega), fmod_pos_eq n 256 (by omega)]
        rw [put_u8_eq out wp 130 hwp0 (by omega) (by omega) (by omega),
            put_u8_eq _ (wp + 1) (n / 256) (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega),
            put_u8_eq _ (wp + 2) (n % 256) (by omega) (by rw [u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
        have hl : aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped out wp 130) (wp + 1) (n / 256)) (wp + 2) (n % 256)) = aU8VecLenTyped out := by
          rw [u8Len_set, u8Len_set, u8Len_set]
        generalize hw_eq : aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped out wp 130) (wp + 1) (n / 256)) (wp + 2) (n % 256) = w at hl ⊢
        refine ⟨hl, fun j hj ho => by
                  rw [← hw_eq, u8Ref_set_ne _ _ _ _ (by omega) hj (by omega),
                      u8Ref_set_ne _ _ _ _ (by omega) hj (by omega),
                      u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)], fun endv he1 he2 => ?_⟩
        have g0 : asn1_checked_get_u8_typed w wp = 130 := by
          rw [get_u8_eq w wp hwp0 (by rw [hl]; omega), ← hw_eq,
              u8Ref_set_ne _ _ _ _ (by omega) hwp0 (by omega),
              u8Ref_set_ne _ _ _ _ (by omega) hwp0 (by omega),
              u8Ref_set_same out wp 130 hwp0 (by omega) (by omega) (by omega)]
        have g1 : asn1_checked_get_u8_typed w (wp + 1) = n / 256 := by
          rw [get_u8_eq w (wp + 1) (by omega) (by rw [hl]; omega), ← hw_eq,
              u8Ref_set_ne _ _ _ _ (by omega) (by omega) (by omega),
              u8Ref_set_same _ (wp + 1) (n / 256) (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
        have g2 : asn1_checked_get_u8_typed w (wp + 2) = n % 256 := by
          rw [get_u8_eq w (wp + 2) (by omega) (by rw [hl]; omega), ← hw_eq,
              u8Ref_set_same _ (wp + 2) (n % 256) (by omega) (by rw [u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
        have hc : (((decide (wp < 0) || decide (endv < 0)) || decide (wp > endv)) || decide (endv > aU8VecLenTyped out)) = false := by
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        unfold asn1_checked_asn1_scan_len_typed asn1_checked_scan_len_next_typed asn1_checked_scan_len_val_typed
        dsimp only
        rw [hl, hc, g0, g1, g2]
        simp only [show ¬ ((130 : Int) < 128) by decide,
                   show (decide ((130 : Int) = 128) || decide ((130 : Int) = 255)) = false by decide,
                   show (130 : Int) - 128 = 2 by decide, show ¬ ((2 : Int) > 4) by decide,
                   show ¬ ((2 : Int) = 1) by decide, show decide ((2 : Int) = 4) = false by decide, Bool.false_and,
                   Bool.false_eq_true, show ¬ (wp = endv) by omega,
                   show ¬ (endv - (wp + 1) < 2) by omega, show ¬ (n / 256 = 0) by omega,
                   show n / 256 * 256 + n % 256 = n by omega,
                   show ¬ (n < 128) by omega, show wp + 1 + 2 = wp + 3 by omega,
                   show ¬ (n > endv - (wp + 3)) by omega, show ¬ (wp + 3 < 0) by omega, ↓reduceDIte]
      · by_cases h4 : n < 16777216
        · have hs : x690LenSizeSpec n = 4 := by
            unfold x690LenSizeSpec; simp only [show ¬ (n < 0 ∨ n > 2147483647) by omega, h1, h2, h3, h4, ↓reduceIte]
          simp only [hs, show ¬ ((4 : Int) = 1) by decide, show ¬ ((4 : Int) = 2) by decide, show ¬ ((4 : Int) = 3) by decide, ↓reduceDIte]
          rw [fdiv_pos_eq n 65536 (by omega), fdiv_pos_eq n 256 (by omega), fmod_pos_eq (n / 256) 256 (by omega), fmod_pos_eq n 256 (by omega)]
          rw [put_u8_eq out wp 131 hwp0 (by omega) (by omega) (by omega),
              put_u8_eq _ (wp + 1) (n / 65536) (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega),
              put_u8_eq _ (wp + 2) (n / 256 % 256) (by omega) (by rw [u8Len_set, u8Len_set]; omega) (by omega) (by omega),
              put_u8_eq _ (wp + 3) (n % 256) (by omega) (by rw [u8Len_set, u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
          have hl : aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped out wp 131) (wp + 1) (n / 65536)) (wp + 2) (n / 256 % 256)) (wp + 3) (n % 256)) = aU8VecLenTyped out := by
            rw [u8Len_set, u8Len_set, u8Len_set, u8Len_set]
          generalize hw_eq : aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped out wp 131) (wp + 1) (n / 65536)) (wp + 2) (n / 256 % 256)) (wp + 3) (n % 256) = w at hl ⊢
          refine ⟨hl, fun j hj ho => by
                    rw [← hw_eq, u8Ref_set_ne _ _ _ _ (by omega) hj (by omega),
                        u8Ref_set_ne _ _ _ _ (by omega) hj (by omega),
                        u8Ref_set_ne _ _ _ _ (by omega) hj (by omega),
                        u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)], fun endv he1 he2 => ?_⟩
          have g0 : asn1_checked_get_u8_typed w wp = 131 := by
            rw [get_u8_eq w wp hwp0 (by rw [hl]; omega), ← hw_eq,
                u8Ref_set_ne _ _ _ _ (by omega) hwp0 (by omega),
                u8Ref_set_ne _ _ _ _ (by omega) hwp0 (by omega),
                u8Ref_set_ne _ _ _ _ (by omega) hwp0 (by omega),
                u8Ref_set_same out wp 131 hwp0 (by omega) (by omega) (by omega)]
          have g1 : asn1_checked_get_u8_typed w (wp + 1) = n / 65536 := by
            rw [get_u8_eq w (wp + 1) (by omega) (by rw [hl]; omega), ← hw_eq,
                u8Ref_set_ne _ _ _ _ (by omega) (by omega) (by omega),
                u8Ref_set_ne _ _ _ _ (by omega) (by omega) (by omega),
                u8Ref_set_same _ (wp + 1) (n / 65536) (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
          have g2 : asn1_checked_get_u8_typed w (wp + 2) = n / 256 % 256 := by
            rw [get_u8_eq w (wp + 2) (by omega) (by rw [hl]; omega), ← hw_eq,
                u8Ref_set_ne _ _ _ _ (by omega) (by omega) (by omega),
                u8Ref_set_same _ (wp + 2) (n / 256 % 256) (by omega) (by rw [u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
          have g3 : asn1_checked_get_u8_typed w (wp + 3) = n % 256 := by
            rw [get_u8_eq w (wp + 3) (by omega) (by rw [hl]; omega), ← hw_eq,
                u8Ref_set_same _ (wp + 3) (n % 256) (by omega) (by rw [u8Len_set, u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
          have hc : (((decide (wp < 0) || decide (endv < 0)) || decide (wp > endv)) || decide (endv > aU8VecLenTyped out)) = false := by
            simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
          unfold asn1_checked_asn1_scan_len_typed asn1_checked_scan_len_next_typed asn1_checked_scan_len_val_typed
          dsimp only
          rw [hl, hc, g0, g1, g2, g3]
          simp only [show ¬ ((131 : Int) < 128) by decide,
                     show (decide ((131 : Int) = 128) || decide ((131 : Int) = 255)) = false by decide,
                     show (131 : Int) - 128 = 3 by decide, show ¬ ((3 : Int) > 4) by decide,
                     show ¬ ((3 : Int) = 1) by decide, show ¬ ((3 : Int) = 2) by decide,
                     show decide ((3 : Int) = 4) = false by decide, Bool.false_and,
                     Bool.false_eq_true, show ¬ (wp = endv) by omega,
                     show ¬ (endv - (wp + 1) < 3) by omega, show ¬ (n / 65536 = 0) by omega,
                     show n / 65536 * 65536 + n / 256 % 256 * 256 + n % 256 = n by omega,
                     show ¬ (n < 128) by omega, show wp + 1 + 3 = wp + 4 by omega,
                     show ¬ (n > endv - (wp + 4)) by omega, show ¬ (wp + 4 < 0) by omega, ↓reduceDIte]
        · have hs : x690LenSizeSpec n = 5 := by
            unfold x690LenSizeSpec; simp only [show ¬ (n < 0 ∨ n > 2147483647) by omega, h1, h2, h3, h4, ↓reduceIte]
          simp only [hs, show ¬ ((5 : Int) = 1) by decide, show ¬ ((5 : Int) = 2) by decide,
                     show ¬ ((5 : Int) = 3) by decide, show ¬ ((5 : Int) = 4) by decide, ↓reduceDIte]
          rw [fdiv_pos_eq n 16777216 (by omega), fdiv_pos_eq n 65536 (by omega), fmod_pos_eq (n / 65536) 256 (by omega),
              fdiv_pos_eq n 256 (by omega), fmod_pos_eq (n / 256) 256 (by omega), fmod_pos_eq n 256 (by omega)]
          rw [put_u8_eq out wp 132 hwp0 (by omega) (by omega) (by omega),
              put_u8_eq _ (wp + 1) (n / 16777216) (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega),
              put_u8_eq _ (wp + 2) (n / 65536 % 256) (by omega) (by rw [u8Len_set, u8Len_set]; omega) (by omega) (by omega),
              put_u8_eq _ (wp + 3) (n / 256 % 256) (by omega) (by rw [u8Len_set, u8Len_set, u8Len_set]; omega) (by omega) (by omega),
              put_u8_eq _ (wp + 4) (n % 256) (by omega) (by rw [u8Len_set, u8Len_set, u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
          have hl : aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped out wp 132) (wp + 1) (n / 16777216)) (wp + 2) (n / 65536 % 256)) (wp + 3) (n / 256 % 256)) (wp + 4) (n % 256)) = aU8VecLenTyped out := by
            rw [u8Len_set, u8Len_set, u8Len_set, u8Len_set, u8Len_set]
          generalize hw_eq : aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped out wp 132) (wp + 1) (n / 16777216)) (wp + 2) (n / 65536 % 256)) (wp + 3) (n / 256 % 256)) (wp + 4) (n % 256) = w at hl ⊢
          refine ⟨hl, fun j hj ho => by
                    rw [← hw_eq, u8Ref_set_ne _ _ _ _ (by omega) hj (by omega),
                        u8Ref_set_ne _ _ _ _ (by omega) hj (by omega),
                        u8Ref_set_ne _ _ _ _ (by omega) hj (by omega),
                        u8Ref_set_ne _ _ _ _ (by omega) hj (by omega),
                        u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)], fun endv he1 he2 => ?_⟩
          have g0 : asn1_checked_get_u8_typed w wp = 132 := by
            rw [get_u8_eq w wp hwp0 (by rw [hl]; omega), ← hw_eq,
                u8Ref_set_ne _ _ _ _ (by omega) hwp0 (by omega),
                u8Ref_set_ne _ _ _ _ (by omega) hwp0 (by omega),
                u8Ref_set_ne _ _ _ _ (by omega) hwp0 (by omega),
                u8Ref_set_ne _ _ _ _ (by omega) hwp0 (by omega),
                u8Ref_set_same out wp 132 hwp0 (by omega) (by omega) (by omega)]
          have g1 : asn1_checked_get_u8_typed w (wp + 1) = n / 16777216 := by
            rw [get_u8_eq w (wp + 1) (by omega) (by rw [hl]; omega), ← hw_eq,
                u8Ref_set_ne _ _ _ _ (by omega) (by omega) (by omega),
                u8Ref_set_ne _ _ _ _ (by omega) (by omega) (by omega),
                u8Ref_set_ne _ _ _ _ (by omega) (by omega) (by omega),
                u8Ref_set_same _ (wp + 1) (n / 16777216) (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
          have g2 : asn1_checked_get_u8_typed w (wp + 2) = n / 65536 % 256 := by
            rw [get_u8_eq w (wp + 2) (by omega) (by rw [hl]; omega), ← hw_eq,
                u8Ref_set_ne _ _ _ _ (by omega) (by omega) (by omega),
                u8Ref_set_ne _ _ _ _ (by omega) (by omega) (by omega),
                u8Ref_set_same _ (wp + 2) (n / 65536 % 256) (by omega) (by rw [u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
          have g3 : asn1_checked_get_u8_typed w (wp + 3) = n / 256 % 256 := by
            rw [get_u8_eq w (wp + 3) (by omega) (by rw [hl]; omega), ← hw_eq,
                u8Ref_set_ne _ _ _ _ (by omega) (by omega) (by omega),
                u8Ref_set_same _ (wp + 3) (n / 256 % 256) (by omega) (by rw [u8Len_set, u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
          have g4 : asn1_checked_get_u8_typed w (wp + 4) = n % 256 := by
            rw [get_u8_eq w (wp + 4) (by omega) (by rw [hl]; omega), ← hw_eq,
                u8Ref_set_same _ (wp + 4) (n % 256) (by omega) (by rw [u8Len_set, u8Len_set, u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
          have hc : (((decide (wp < 0) || decide (endv < 0)) || decide (wp > endv)) || decide (endv > aU8VecLenTyped out)) = false := by
            simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
          unfold asn1_checked_asn1_scan_len_typed asn1_checked_scan_len_next_typed asn1_checked_scan_len_val_typed
          dsimp only
          rw [hl, hc, g0, g1, g2, g3, g4]
          simp only [show ¬ ((132 : Int) < 128) by decide,
                     show (decide ((132 : Int) = 128) || decide ((132 : Int) = 255)) = false by decide,
                     show (132 : Int) - 128 = 4 by decide, show ¬ ((4 : Int) > 4) by decide,
                     show ¬ ((4 : Int) = 1) by decide, show ¬ ((4 : Int) = 2) by decide, show ¬ ((4 : Int) = 3) by decide,
                     decide_true, Bool.true_and,
                     Bool.false_eq_true, show ¬ (wp = endv) by omega,
                     show ¬ (endv - (wp + 1) < 4) by omega, show ¬ (n / 16777216 = 0) by omega,
                     show decide (n / 16777216 ≥ 128) = false by simp only [decide_eq_false_iff_not]; omega,
                     show n / 16777216 * 16777216 + n / 65536 % 256 * 65536 + n / 256 % 256 * 256 + n % 256 = n by omega,
                     show ¬ (n < 128) by omega, show wp + 1 + 4 = wp + 5 by omega,
                     show ¬ (n > endv - (wp + 5)) by omega, show ¬ (wp + 5 < 0) by omega, ↓reduceDIte]

theorem asn1_encode_len_roundtrip (out : List Int) (wp n endv : Int)
    (hn0 : 0 ≤ n) (hn1 : n ≤ 2147483647) (hwp0 : 0 ≤ wp)
    (hfit : wp + x690LenSizeSpec n + n ≤ endv) (hend : endv ≤ aU8VecLenTyped out) :
    let w := asn1_checked_asn1_encode_len_typed out wp n
    let sz := x690LenSizeSpec n
    aU8VecLenTyped w = aU8VecLenTyped out ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + sz ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
    asn1_checked_asn1_scan_len_typed w wp endv =
      Asn1CheckedAsn1lenres.asn1_checked_asn1lenres n (wp + sz) 0 := by
  have h := encode_len_core out wp n hn0 hn1 hwp0 (by omega)
  exact ⟨h.1, h.2.1, h.2.2 endv hfit hend⟩

theorem asn1_encode_tlv_hdr_roundtrip (out : List Int) (wp tagByte contentLen endv : Int)
    (ht0 : 0 ≤ tagByte) (ht1 : tagByte ≤ 255) (hshort : tagByte % 32 < 31)
    (hpc : x690UniversalPcOkSpec (tagByte / 64) (tagByte % 32) (decide ((tagByte / 32) % 2 = 1)))
    (hn0 : 0 ≤ contentLen) (hn1 : contentLen ≤ 2147483647) (hwp0 : 0 ≤ wp)
    (hfit : wp + 1 + x690LenSizeSpec contentLen + contentLen ≤ endv) (hend : endv ≤ aU8VecLenTyped out) :
    let w := asn1_checked_asn1_encode_tlv_hdr_typed out wp tagByte contentLen
    let lsz := x690LenSizeSpec contentLen
    aU8VecLenTyped w = aU8VecLenTyped out ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + 1 + lsz ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
    asn1_checked_asn1_scan_tag_typed w wp endv =
      Asn1CheckedAsn1tagres.asn1_checked_asn1tagres
        (tagByte / 64) (decide ((tagByte / 32) % 2 = 1)) (tagByte % 32) (wp + 1) 0 ∧
    asn1_checked_asn1_scan_len_typed w (wp + 1) endv =
      Asn1CheckedAsn1lenres.asn1_checked_asn1lenres contentLen (wp + 1 + lsz) 0 := by
  dsimp only
  have hln := u8Len_nonneg out
  have hsz_eq : asn1_checked_asn1_len_size_typed contentLen = x690LenSizeSpec contentLen := asn1_len_size_exact contentLen
  have hsz_rng : 1 ≤ x690LenSizeSpec contentLen ∧ x690LenSizeSpec contentLen ≤ 5 := by
    unfold x690LenSizeSpec; repeat (first | split | omega)
  have hpc_b : asn1_checked_asn1_universal_pc_ok_p_typed (tagByte / 64) (tagByte % 32)
      (decide ((tagByte / 32) % 2 = 1)) = true := (asn1_universal_pc_ok_exact _ _ _).2 hpc
  have hsp : asn1_checked_check_span_typed (aU8VecLenTyped out) wp (1 + x690LenSizeSpec contentLen) = true :=
    (check_span_iff _ _ _).2 ⟨hln, hwp0, by omega, by omega, by omega⟩
  have hw : asn1_checked_asn1_encode_tlv_hdr_typed out wp tagByte contentLen =
      asn1_checked_asn1_encode_len_typed (aU8VecSetTyped out wp tagByte) (wp + 1) contentLen := by
    unfold asn1_checked_asn1_encode_tlv_hdr_typed; dsimp only
    rw [hsz_eq, fdiv_pos_eq tagByte 64 (by omega), fdiv_pos_eq tagByte 32 (by omega),
        fmod_pos_eq tagByte 32 (by omega), fmod_pos_eq (tagByte / 32) 2 (by omega)]
    simp only [show ¬ (tagByte < 0) by omega, show ¬ (tagByte > 255) by omega,
               show ¬ (tagByte % 32 = 31) by omega, hpc_b, show ¬ (x690LenSizeSpec contentLen = 0) by omega,
               hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [put_u8_eq out wp tagByte hwp0 (by omega) ht0 ht1]
  rw [hw]
  have hel := encode_len_core (aU8VecSetTyped out wp tagByte) (wp + 1) contentLen hn0 hn1 (by omega)
    (by rw [u8Len_set]; omega)
  have hlen : aU8VecLenTyped (asn1_checked_asn1_encode_len_typed (aU8VecSetTyped out wp tagByte) (wp + 1) contentLen) =
      aU8VecLenTyped out := hel.1.trans (u8Len_set _ _ _)
  refine ⟨hlen, fun j hj ho => ?_, ?_, hel.2.2 endv (by omega) (by rw [u8Len_set]; exact hend)⟩
  · rw [hel.2.1 j hj (by omega), u8Ref_set_ne out wp j tagByte hwp0 hj (by omega)]
  · have g0 : asn1_checked_get_u8_typed (asn1_checked_asn1_encode_len_typed (aU8VecSetTyped out wp tagByte) (wp + 1) contentLen) wp = tagByte := by
      rw [get_u8_eq _ wp hwp0 (by rw [hlen]; omega),
          hel.2.1 wp hwp0 (Or.inl (by omega)),
          u8Ref_set_same out wp tagByte hwp0 (by omega) ht0 ht1]
    have hsf := (asn1_scan_tag_short_form_exact _ wp endv hwp0 (by omega) (by rw [hlen]; exact hend) (by rw [g0]; exact hshort)).1
    rw [g0] at hsf; exact hsf hpc

private theorem validate_prim_tlv_valid (buf : List Int) (off n : Int) (maxDepth maxItems : Int) (strictSet : Bool)
    (hoff0 : 0 ≤ off) (hn0 : 0 < n) (hfit : off + n ≤ aU8VecLenTyped buf)
    (hd : 1 ≤ maxDepth ∧ maxDepth ≤ 128) (hmi : 1 ≤ maxItems ∧ maxItems ≤ 1048576)
    (hshort : asn1_checked_get_u8_typed buf off % 32 < 31)
    (hprim : (asn1_checked_get_u8_typed buf off / 32) % 2 = 0)
    (hpcok : x690UniversalPcOkSpec (asn1_checked_get_u8_typed buf off / 64)
      (asn1_checked_get_u8_typed buf off % 32) false)
    (hlen_short : asn1_checked_get_u8_typed buf (off + 1) < 128)
    (hlen_eq : asn1_checked_get_u8_typed buf (off + 1) = n - 2)
    (hcontent : asn1_checked_asn1_prim_content_valid_p_typed buf
      (asn1_checked_get_u8_typed buf off / 64) (asn1_checked_get_u8_typed buf off % 32)
      (off + 2) (n - 2) = true) :
    asn1_checked_asn1_valid_p_typed buf off n maxDepth maxItems strictSet = true := by
  rw [(asn1_validate_bounds_and_guards buf [] off n maxDepth maxItems strictSet).2.2]
  refine ⟨hoff0, hn0, hfit, ?_⟩
  have hln := u8Len_nonneg buf
  have hslen := (asn1_stack_len_exact maxDepth).1 hd
  have hst_len := i64Len_make (4 + maxDepth * 4) 0 (by omega)
  have hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) off n = true :=
    (check_span_iff _ _ _).2 ⟨hln, hoff0, by omega, by omega, by omega⟩
  have hb1 := get_u8_bounds buf (off + 1)
  have htn : asn1_checked_scan_tag_next_typed buf off (off + n) = off + 1 := by
    have hc : (((decide (off < 0) || decide (off + n < 0)) || decide (off > off + n)) ||
               decide (off + n > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold asn1_checked_scan_tag_next_typed; dsimp only
    rw [fdiv_pos_eq _ 64 (by omega), fdiv_pos_eq _ 32 (by omega), fmod_pos_eq _ 32 (by omega), fmod_pos_eq _ 2 (by omega), hprim]
    have hpc_t : asn1_checked_asn1_universal_pc_ok_p_typed (asn1_checked_get_u8_typed buf off / 64)
        (asn1_checked_get_u8_typed buf off % 32) false = true := (asn1_universal_pc_ok_exact _ _ _).2 hpcok
    simp only [hc, Bool.false_eq_true, show ¬ (off = off + n) by omega, hshort,
               show decide ((0 : Int) = 1) = false by decide, hpc_t, ↓reduceDIte]
  have htv : asn1_checked_scan_tag_val_typed buf off (off + n) = asn1_checked_get_u8_typed buf off % 32 := by
    unfold asn1_checked_scan_tag_val_typed; rw [fmod_pos_eq _ 32 (by omega)]; simp only [hshort, ↓reduceDIte]
  have hvp : asn1_checked_scan_len_next_typed buf (off + 1) (off + n) = off + 2 := by
    have hc : (((decide (off + 1 < 0) || decide (off + n < 0)) || decide (off + 1 > off + n)) ||
               decide (off + n > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold asn1_checked_scan_len_next_typed; dsimp only
    simp only [hc, Bool.false_eq_true, show ¬ (off + 1 = off + n) by omega, hlen_short,
               show ¬ (asn1_checked_get_u8_typed buf (off + 1) > off + n - (off + 1 + 1)) by omega, ↓reduceDIte]
    omega
  have hvl : asn1_checked_scan_len_val_typed buf (off + 1) = n - 2 := by
    unfold asn1_checked_scan_len_val_typed; simp only [hlen_short, ↓reduceDIte]; exact hlen_eq
  unfold asn1_checked_asn1_validate_typed asn1_checked_asn1_validate_with_stack_typed asn1_checked_asn1_validate_into_typed
  simp only [show (decide (maxDepth < 1) || decide (maxDepth > 128)) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             hslen, hst_len, hsp,
             show (decide (4 + maxDepth * 4 ≥ 1) && decide (4 + maxDepth * 4 ≤ 516)) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
             show ((decide (4 + maxDepth * 4 < 1) || decide (4 + maxDepth * 4 < 1)) ||
                   decide (4 + maxDepth * 4 < 4 + maxDepth * 4)) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             show ¬ (4 + maxDepth * 4 < 1) by omega, show ¬ (4 + maxDepth * 4 < 4 + maxDepth * 4) by omega,
             show ¬ (off < 0) by omega, show ¬ (n ≤ 0) by omega, show ¬ (maxItems < 1) by omega,
             show decide (maxItems > 1048576) = false by simp only [decide_eq_false_iff_not]; omega,
             decide_false, Bool.false_or, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  rw [htn]; simp only [show ¬ (off + 1 < 0) by omega, ↓reduceDIte]
  rw [hvp]; simp only [show ¬ (off + 2 < 0) by omega, ↓reduceDIte]
  rw [fdiv_pos_eq _ 64 (by omega), fdiv_pos_eq _ 32 (by omega), fmod_pos_eq _ 2 (by omega), hprim, htv, hvl]
  simp only [show decide ((0 : Int) = 1) = false by decide, Bool.not_false, hcontent, ↓reduceDIte]
  rw [st_ret_get0 _ _ (by rw [hst_len]; omega)]; omega

theorem asn1_encode_bool_roundtrip (out : List Int) (wp : Int) (v : Bool)
    (hwp0 : 0 ≤ wp) (hfit : wp + 3 ≤ aU8VecLenTyped out) :
    let w := asn1_checked_asn1_encode_bool_typed out wp v
    aU8VecLenTyped w = aU8VecLenTyped out ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + 3 ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
    asn1_checked_get_u8_typed w wp = 1 ∧
    asn1_checked_get_u8_typed w (wp + 1) = 1 ∧
    asn1_checked_get_u8_typed w (wp + 2) = (if v then 255 else 0) ∧
    asn1_checked_asn1_bool_valid_p_typed w (wp + 2) 1 = true ∧
    asn1_checked_asn1_valid_p_typed w wp 3 1 1 true = true := by
  dsimp only
  have hln := u8Len_nonneg out
  have hsp : asn1_checked_check_span_typed (aU8VecLenTyped out) wp 3 = true :=
    (check_span_iff _ _ _).2 ⟨hln, hwp0, by omega, by omega, by omega⟩
  have hw : asn1_checked_asn1_encode_bool_typed out wp v =
      aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped out wp 1) (wp + 1) 1) (wp + 2) (if v then 255 else 0) := by
    unfold asn1_checked_asn1_encode_bool_typed; dsimp only
    simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [put_u8_eq out wp 1 hwp0 (by omega) (by omega) (by omega),
        put_u8_eq _ (wp + 1) 1 (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega),
        put_u8_eq _ (wp + 2) _ (by omega) (by rw [u8Len_set, u8Len_set]; omega)
          (by cases v <;> decide) (by cases v <;> decide)]
    cases v <;> rfl
  rw [hw]
  generalize hw_eq : aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped out wp 1) (wp + 1) 1) (wp + 2) (if v then 255 else 0) = w
  have hl : aU8VecLenTyped w = aU8VecLenTyped out := by rw [← hw_eq, u8Len_set, u8Len_set, u8Len_set]
  have g0 : asn1_checked_get_u8_typed w wp = 1 := by
    rw [get_u8_eq w wp hwp0 (by rw [hl]; omega), ← hw_eq,
        u8Ref_set_ne _ _ _ _ (by omega) hwp0 (by omega),
        u8Ref_set_ne _ _ _ _ (by omega) hwp0 (by omega),
        u8Ref_set_same out wp 1 hwp0 (by omega) (by omega) (by omega)]
  have g1 : asn1_checked_get_u8_typed w (wp + 1) = 1 := by
    rw [get_u8_eq w (wp + 1) (by omega) (by rw [hl]; omega), ← hw_eq,
        u8Ref_set_ne _ _ _ _ (by omega) (by omega) (by omega),
        u8Ref_set_same _ (wp + 1) 1 (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
  have g2 : asn1_checked_get_u8_typed w (wp + 2) = (if v then 255 else 0) := by
    rw [get_u8_eq w (wp + 2) (by omega) (by rw [hl]; omega), ← hw_eq,
        u8Ref_set_same _ (wp + 2) _ (by omega) (by rw [u8Len_set, u8Len_set]; omega)
          (by cases v <;> decide) (by cases v <;> decide)]
  have hbv : asn1_checked_asn1_bool_valid_p_typed w (wp + 2) 1 = true := by
    rw [asn1_bool_valid_exact]; exact ⟨rfl, by omega, by rw [hl]; omega, by rw [g2]; cases v <;> simp⟩
  have hprim : asn1_checked_asn1_prim_content_valid_p_typed w 0 1 (wp + 2) 1 = true := by
    rw [asn1_prim_content_valid_exact]; refine ⟨by omega, by omega, by rw [hl]; omega, fun _ => ?_⟩
    exact ⟨fun _ => hbv, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega,
           fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega,
           fun _ => by omega, fun _ => by omega⟩
  refine ⟨hl, fun j hj ho => by
            rw [← hw_eq, u8Ref_set_ne _ _ _ _ (by omega) hj (by omega),
                u8Ref_set_ne _ _ _ _ (by omega) hj (by omega),
                u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)],
          g0, g1, g2, hbv, ?_⟩
  exact validate_prim_tlv_valid w wp 3 1 1 true hwp0 (by omega) (by rw [hl]; omega) ⟨by omega, by omega⟩ ⟨by omega, by omega⟩
    (by rw [g0]; decide) (by rw [g0]; decide) (by rw [g0]; unfold x690UniversalPcOkSpec; simp)
    (by rw [g1]; decide) (by rw [g1]; omega) (by rw [g0]; exact hprim)

theorem asn1_encode_null_roundtrip (out : List Int) (wp : Int)
    (hwp0 : 0 ≤ wp) (hfit : wp + 2 ≤ aU8VecLenTyped out) :
    let w := asn1_checked_asn1_encode_null_typed out wp
    aU8VecLenTyped w = aU8VecLenTyped out ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + 2 ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
    asn1_checked_get_u8_typed w wp = 5 ∧
    asn1_checked_get_u8_typed w (wp + 1) = 0 ∧
    asn1_checked_asn1_null_valid_p_typed w (wp + 2) 0 = true ∧
    asn1_checked_asn1_valid_p_typed w wp 2 1 1 true = true := by
  dsimp only
  have hln := u8Len_nonneg out
  have hsp : asn1_checked_check_span_typed (aU8VecLenTyped out) wp 2 = true :=
    (check_span_iff _ _ _).2 ⟨hln, hwp0, by omega, by omega, by omega⟩
  have hw : asn1_checked_asn1_encode_null_typed out wp =
      aU8VecSetTyped (aU8VecSetTyped out wp 5) (wp + 1) 0 := by
    unfold asn1_checked_asn1_encode_null_typed
    simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [put_u8_eq out wp 5 hwp0 (by omega) (by omega) (by omega),
        put_u8_eq _ (wp + 1) 0 (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
  rw [hw]
  generalize hw_eq : aU8VecSetTyped (aU8VecSetTyped out wp 5) (wp + 1) 0 = w
  have hl : aU8VecLenTyped w = aU8VecLenTyped out := by rw [← hw_eq, u8Len_set, u8Len_set]
  have g0 : asn1_checked_get_u8_typed w wp = 5 := by
    rw [get_u8_eq w wp hwp0 (by rw [hl]; omega), ← hw_eq,
        u8Ref_set_ne _ _ _ _ (by omega) hwp0 (by omega),
        u8Ref_set_same out wp 5 hwp0 (by omega) (by omega) (by omega)]
  have g1 : asn1_checked_get_u8_typed w (wp + 1) = 0 := by
    rw [get_u8_eq w (wp + 1) (by omega) (by rw [hl]; omega), ← hw_eq,
        u8Ref_set_same _ (wp + 1) 0 (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
  have hnv : asn1_checked_asn1_null_valid_p_typed w (wp + 2) 0 = true := by
    rw [asn1_null_valid_exact]; exact ⟨rfl, by omega, by rw [hl]; omega⟩
  have hprim : asn1_checked_asn1_prim_content_valid_p_typed w 0 5 (wp + 2) 0 = true := by
    rw [asn1_prim_content_valid_exact]; refine ⟨by omega, by omega, by rw [hl]; omega, fun _ => ?_⟩
    exact ⟨fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => hnv, fun _ => by omega,
           fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega,
           fun _ => by omega, fun _ => by omega⟩
  refine ⟨hl, fun j hj ho => by
            rw [← hw_eq, u8Ref_set_ne _ _ _ _ (by omega) hj (by omega),
                u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)],
          g0, g1, hnv, ?_⟩
  exact validate_prim_tlv_valid w wp 2 1 1 true hwp0 (by omega) (by rw [hl]; omega) ⟨by omega, by omega⟩ ⟨by omega, by omega⟩
    (by rw [g0]; decide) (by rw [g0]; decide) (by rw [g0]; unfold x690UniversalPcOkSpec; simp)
    (by rw [g1]; decide) (by rw [g1]; omega) (by rw [g0]; exact hprim)

theorem asn1_i64_content_len_and_wire_size_exact (v : Int)
    (hvlo : -(9223372036854775808 : Int) ≤ v) (hvhi : v ≤ 9223372036854775807) :
    let k := asn1_checked_asn1_i64_content_len_typed v
    1 ≤ k ∧ k ≤ 8 ∧
    asn1_checked_asn1_i64_wire_size_typed v = 2 + k ∧
    -((2 : Int) ^ (8 * k.toNat - 1)) ≤ v ∧ v < (2 : Int) ^ (8 * k.toNat - 1) ∧
    (k > 1 → v < -((2 : Int) ^ (8 * (k - 1).toNat - 1)) ∨ (2 : Int) ^ (8 * (k - 1).toNat - 1) ≤ v) := by
  dsimp only
  have hp1 : (2 : Int) ^ (8 * (1 : Int).toNat - 1) = 128 := by decide
  have hp2 : (2 : Int) ^ (8 * (2 : Int).toNat - 1) = 32768 := by decide
  have hp3 : (2 : Int) ^ (8 * (3 : Int).toNat - 1) = 8388608 := by decide
  have hp4 : (2 : Int) ^ (8 * (4 : Int).toNat - 1) = 2147483648 := by decide
  have hp5 : (2 : Int) ^ (8 * (5 : Int).toNat - 1) = 549755813888 := by decide
  have hp6 : (2 : Int) ^ (8 * (6 : Int).toNat - 1) = 140737488355328 := by decide
  have hp7 : (2 : Int) ^ (8 * (7 : Int).toNat - 1) = 36028797018963968 := by decide
  have hp8 : (2 : Int) ^ (8 * (8 : Int).toNat - 1) = 9223372036854775808 := by decide
  have hq2 : (2 : Int) ^ (8 * ((2 : Int) - 1).toNat - 1) = 128 := by decide
  have hq3 : (2 : Int) ^ (8 * ((3 : Int) - 1).toNat - 1) = 32768 := by decide
  have hq4 : (2 : Int) ^ (8 * ((4 : Int) - 1).toNat - 1) = 8388608 := by decide
  have hq5 : (2 : Int) ^ (8 * ((5 : Int) - 1).toNat - 1) = 2147483648 := by decide
  have hq6 : (2 : Int) ^ (8 * ((6 : Int) - 1).toNat - 1) = 549755813888 := by decide
  have hq7 : (2 : Int) ^ (8 * ((7 : Int) - 1).toNat - 1) = 140737488355328 := by decide
  have hq8 : (2 : Int) ^ (8 * ((8 : Int) - 1).toNat - 1) = 36028797018963968 := by decide
  unfold asn1_checked_asn1_i64_wire_size_typed asn1_checked_asn1_i64_content_len_typed
  by_cases h1 : -128 ≤ v ∧ v ≤ 127
  · simp only [show (decide (v ≥ -128) && decide (v ≤ 127)) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    exact ⟨by omega, by omega, trivial, by omega, by omega, fun h => by omega⟩
  · simp only [show (decide (v ≥ -128) && decide (v ≤ 127)) = false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceDIte]
    by_cases h2 : -32768 ≤ v ∧ v ≤ 32767
    · simp only [show (decide (v ≥ -32768) && decide (v ≤ 32767)) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
      exact ⟨by omega, by omega, trivial, by omega, by omega, fun _ => by omega⟩
    · simp only [show (decide (v ≥ -32768) && decide (v ≤ 32767)) = false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceDIte]
      by_cases h3 : -8388608 ≤ v ∧ v ≤ 8388607
      · simp only [show (decide (v ≥ -8388608) && decide (v ≤ 8388607)) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
        exact ⟨by omega, by omega, trivial, by omega, by omega, fun _ => by omega⟩
      · simp only [show (decide (v ≥ -8388608) && decide (v ≤ 8388607)) = false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceDIte]
        by_cases h4 : -2147483648 ≤ v ∧ v ≤ 2147483647
        · simp only [show (decide (v ≥ -2147483648) && decide (v ≤ 2147483647)) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
          exact ⟨by omega, by omega, trivial, by omega, by omega, fun _ => by omega⟩
        · simp only [show (decide (v ≥ -2147483648) && decide (v ≤ 2147483647)) = false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceDIte]
          by_cases h5 : -549755813888 ≤ v ∧ v ≤ 549755813887
          · simp only [show (decide (v ≥ -549755813888) && decide (v ≤ 549755813887)) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
            exact ⟨by omega, by omega, trivial, by omega, by omega, fun _ => by omega⟩
          · simp only [show (decide (v ≥ -549755813888) && decide (v ≤ 549755813887)) = false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceDIte]
            by_cases h6 : -140737488355328 ≤ v ∧ v ≤ 140737488355327
            · simp only [show (decide (v ≥ -140737488355328) && decide (v ≤ 140737488355327)) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
              exact ⟨by omega, by omega, trivial, by omega, by omega, fun _ => by omega⟩
            · simp only [show (decide (v ≥ -140737488355328) && decide (v ≤ 140737488355327)) = false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceDIte]
              by_cases h7 : -36028797018963968 ≤ v ∧ v ≤ 36028797018963967
              · simp only [show (decide (v ≥ -36028797018963968) && decide (v ≤ 36028797018963967)) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
                exact ⟨by omega, by omega, trivial, by omega, by omega, fun _ => by omega⟩
              · simp only [show (decide (v ≥ -36028797018963968) && decide (v ≤ 36028797018963967)) = false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceDIte]
                exact ⟨by omega, by omega, trivial, by omega, by omega, fun _ => by omega⟩

private theorem beUintVal_append_one (acc : Int) (xs : List Int) (b : Int) :
    beUintVal acc (xs ++ [b]) = beUintVal acc xs * 256 + b := by
  induction xs generalizing acc with
  | nil => rfl
  | cons x rest ih => exact ih (acc * 256 + x)

private theorem bufSlice_snoc (buf : List Int) (pos : Int) (k : Nat) :
    bufSlice buf pos (k + 1) = bufSlice buf pos k ++ [asn1_checked_get_u8_typed buf (pos + (k : Int))] := by
  induction k generalizing pos with
  | zero => simp only [bufSlice, Int.ofNat_zero, Int.add_zero, List.nil_append]
  | succ k ih =>
    change asn1_checked_get_u8_typed buf pos :: bufSlice buf (pos + 1) (k + 1) =
      asn1_checked_get_u8_typed buf pos :: (bufSlice buf (pos + 1) k ++ [asn1_checked_get_u8_typed buf (pos + ((k + 1 : Nat) : Int))])
    rw [ih (pos + 1), show pos + 1 + (k : Int) = pos + ((k + 1 : Nat) : Int) by omega]

private theorem bufSlice_eq_of_pointwise (b1 b2 : List Int) (pos : Int) (k : Nat)
    (h : ∀ i, pos ≤ i → i < pos + (k : Int) → asn1_checked_get_u8_typed b1 i = asn1_checked_get_u8_typed b2 i) :
    bufSlice b1 pos k = bufSlice b2 pos k := by
  induction k generalizing pos with
  | zero => rfl
  | succ k ih =>
    simp only [bufSlice]
    rw [h pos (by omega) (by omega), ih (pos + 1) (fun i hi0 hi1 => h i (by omega) (by omega))]

private theorem bufSlice_length (buf : List Int) (pos : Int) (k : Nat) :
    (bufSlice buf pos k).length = k := by
  induction k generalizing pos with
  | zero => rfl
  | succ k ih => simp [bufSlice, ih]

private theorem write_i64_be_loop_props (k : Nat) :
    ∀ (out : List Int) (wp m : Int) (neg : Bool) (hrem : (k : Int) ≥ 0),
      0 ≤ wp → wp + (k : Int) ≤ aU8VecLenTyped out → 0 ≤ m → m < (256 : Int) ^ k →
      let w := asn1_checked_write_i64_be_loop_typed out wp m neg (k : Int) hrem
      aU8VecLenTyped w = aU8VecLenTyped out ∧
      (∀ j, 0 ≤ j → (j < wp ∨ wp + (k : Int) ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
      beUintVal 0 (bufSlice w wp k) = (if neg then (256 : Int) ^ k - 1 - m else m) := by
  induction k with
  | zero =>
    intro out wp m neg hrem hwp0 hfit hm0 hmlt
    dsimp only
    rw [asn1_checked_write_i64_be_loop_typed]
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, bufSlice, beUintVal]
    refine ⟨trivial, fun _ _ _ => trivial, ?_⟩
    cases neg <;> simp <;> omega
  | succ k ih =>
    intro out wp m neg hrem hwp0 hfit hm0 hmlt
    dsimp only
    rw [asn1_checked_write_i64_be_loop_typed]
    simp only [show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega,
               show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega, ↓reduceDIte]
    rw [fmod_pos_eq m 256 (by omega), fdiv_pos_eq m 256 (by omega)]
    have hlo : 0 ≤ m % 256 ∧ m % 256 ≤ 255 := by omega
    have hb : 0 ≤ (if _h : neg = true then 255 - m % 256 else m % 256) ∧
              (if _h : neg = true then 255 - m % 256 else m % 256) ≤ 255 := by cases neg <;> simp <;> omega
    have hdiv_lt : m / 256 < (256 : Int) ^ k := by
      have hpow : (256 : Int) ^ (k + 1) = (256 : Int) ^ k * 256 := Int.pow_succ _ _
      omega
    have ho0 : asn1_checked_put_u8_typed out (wp + (k : Int))
        (if _h : neg = true then 255 - m % 256 else m % 256) =
        aU8VecSetTyped out (wp + (k : Int))
          (if _h : neg = true then 255 - m % 256 else m % 256) :=
      put_u8_eq out (wp + (k : Int)) _ (by omega) (by omega) hb.1 hb.2
    rw [ho0]
    have hrec := ih (aU8VecSetTyped out (wp + (k : Int)) (if _h : neg = true then 255 - m % 256 else m % 256))
      wp (m / 256) neg (by omega) hwp0 (by rw [u8Len_set]; omega) (by omega) hdiv_lt
    dsimp only at hrec
    generalize hw_eq : asn1_checked_write_i64_be_loop_typed
        (aU8VecSetTyped out (wp + (k : Int)) (if _h : neg = true then 255 - m % 256 else m % 256))
        wp (m / 256) neg (k : Int) (by omega) = w at hrec ⊢
    have hlen : aU8VecLenTyped w = aU8VecLenTyped out := hrec.1.trans (u8Len_set _ _ _)
    refine ⟨hlen, fun j hj ho => ?_, ?_⟩
    · rw [hrec.2.1 j hj (by omega), u8Ref_set_ne out (wp + (k : Int)) j _ (by omega) hj (by omega)]
    · rw [bufSlice_snoc, beUintVal_append_one, hrec.2.2]
      have glast : asn1_checked_get_u8_typed w (wp + (k : Int)) =
          (if _h : neg = true then 255 - m % 256 else m % 256) := by
        rw [get_u8_eq w (wp + (k : Int)) (by omega) (by rw [hlen]; omega),
            hrec.2.1 (wp + (k : Int)) (by omega) (Or.inr (by omega)),
            u8Ref_set_same out (wp + (k : Int)) _ (by omega) (by omega) hb.1 hb.2]
      rw [glast]
      have hpow : (256 : Int) ^ (k + 1) = (256 : Int) ^ k * 256 := Int.pow_succ _ _
      cases neg <;> simp only [Bool.false_eq_true, ↓reduceIte, ↓reduceDIte] <;> omega

private theorem beUintVal_first_two_bytes (b0 b1 : Int) (rest : List Int)
    (hb : ∀ x ∈ b0 :: b1 :: rest, 0 ≤ x ∧ x ≤ 255) :
    (b0 = 0 → b1 < 128 → beUintVal 0 (b0 :: b1 :: rest) < (256 : Int) ^ (rest.length + 1) / 2) ∧
    (b0 = 255 → b1 ≥ 128 → (256 : Int) ^ (rest.length + 2) - (256 : Int) ^ (rest.length + 1) / 2 ≤ beUintVal 0 (b0 :: b1 :: rest)) := by
  have hbe_bounds : ∀ (xs : List Int) (acc : Int), 0 ≤ acc → (∀ x ∈ xs, 0 ≤ x ∧ x ≤ 255) →
      acc * (256 : Int) ^ xs.length ≤ beUintVal acc xs ∧
      beUintVal acc xs < (acc + 1) * (256 : Int) ^ xs.length := by
    intro xs; induction xs with
    | nil => intro acc _ _; simp [beUintVal]; omega
    | cons x tl ih =>
      intro acc hacc hxs
      have hx := hxs x (List.mem_cons_self ..)
      have htl := ih (acc * 256 + x) (by omega) (fun y hy => hxs y (List.mem_cons_of_mem _ hy))
      simp only [List.length_cons, beUintVal]
      have hpow : (256 : Int) ^ (tl.length + 1) = (256 : Int) ^ tl.length * 256 := Int.pow_succ _ _
      have hp0 : (0 : Int) < (256 : Int) ^ tl.length := Int.pow_pos (by omega)
      constructor
      · calc acc * (256 : Int) ^ (tl.length + 1)
            = (acc * 256) * (256 : Int) ^ tl.length := by rw [hpow, Int.mul_comm ((256 : Int) ^ tl.length) 256, Int.mul_assoc]
          _ ≤ (acc * 256 + x) * (256 : Int) ^ tl.length := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
          _ ≤ beUintVal (acc * 256 + x) tl := htl.1
      · calc beUintVal (acc * 256 + x) tl
            < (acc * 256 + x + 1) * (256 : Int) ^ tl.length := htl.2
          _ ≤ ((acc + 1) * 256) * (256 : Int) ^ tl.length := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
          _ = (acc + 1) * (256 : Int) ^ (tl.length + 1) := by rw [hpow, Int.mul_comm ((256 : Int) ^ tl.length) 256, Int.mul_assoc]
  have htl_b : ∀ x ∈ rest, 0 ≤ x ∧ x ≤ 255 := fun x hx => hb x (List.mem_cons_of_mem _ (List.mem_cons_of_mem _ hx))
  have hp1 : (256 : Int) ^ (rest.length + 1) = (256 : Int) ^ rest.length * 256 := Int.pow_succ _ _
  have hp2 : (256 : Int) ^ (rest.length + 2) = (256 : Int) ^ (rest.length + 1) * 256 := Int.pow_succ _ _
  have hp0 : (0 : Int) < (256 : Int) ^ rest.length := Int.pow_pos (by omega)
  constructor
  · intro h0 h1
    have h := (hbe_bounds rest (0 * 256 + b1) (by have := hb b1 (List.mem_cons_of_mem _ (List.mem_cons_self ..)); omega) htl_b).2
    simp only [beUintVal, Int.zero_mul, Int.zero_add, h0] at h ⊢
    have hm : (b1 + 1) * (256 : Int) ^ rest.length ≤ 128 * (256 : Int) ^ rest.length :=
      Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
    omega
  · intro h0 h1
    have h := (hbe_bounds rest (255 * 256 + b1) (by omega) htl_b).1
    simp only [beUintVal, Int.zero_mul, Int.zero_add, h0] at h ⊢
    have hm : (255 * 256 + 128) * (256 : Int) ^ rest.length ≤ (255 * 256 + b1) * (256 : Int) ^ rest.length :=
      Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
    omega

private theorem beUintVal_msb_sign (b0 : Int) (rest : List Int)
    (hb : ∀ x ∈ b0 :: rest, 0 ≤ x ∧ x ≤ 255) :
    (b0 ≥ 128 ↔ (256 : Int) ^ (rest.length + 1) / 2 ≤ beUintVal 0 (b0 :: rest)) := by
  have hbe_bounds : ∀ (xs : List Int) (acc : Int), 0 ≤ acc → (∀ x ∈ xs, 0 ≤ x ∧ x ≤ 255) →
      acc * (256 : Int) ^ xs.length ≤ beUintVal acc xs ∧
      beUintVal acc xs < (acc + 1) * (256 : Int) ^ xs.length := by
    intro xs; induction xs with
    | nil => intro acc _ _; simp [beUintVal]; omega
    | cons x tl ih =>
      intro acc hacc hxs
      have hx := hxs x (List.mem_cons_self ..)
      have htl := ih (acc * 256 + x) (by omega) (fun y hy => hxs y (List.mem_cons_of_mem _ hy))
      simp only [List.length_cons, beUintVal]
      have hpow : (256 : Int) ^ (tl.length + 1) = (256 : Int) ^ tl.length * 256 := Int.pow_succ _ _
      constructor
      · calc acc * (256 : Int) ^ (tl.length + 1)
            = (acc * 256) * (256 : Int) ^ tl.length := by rw [hpow, Int.mul_comm ((256 : Int) ^ tl.length) 256, Int.mul_assoc]
          _ ≤ (acc * 256 + x) * (256 : Int) ^ tl.length := Int.mul_le_mul_of_nonneg_right (by omega) (Int.pow_nonneg (by omega))
          _ ≤ beUintVal (acc * 256 + x) tl := htl.1
      · calc beUintVal (acc * 256 + x) tl
            < (acc * 256 + x + 1) * (256 : Int) ^ tl.length := htl.2
          _ ≤ ((acc + 1) * 256) * (256 : Int) ^ tl.length := Int.mul_le_mul_of_nonneg_right (by omega) (Int.pow_nonneg (by omega))
          _ = (acc + 1) * (256 : Int) ^ (tl.length + 1) := by rw [hpow, Int.mul_comm ((256 : Int) ^ tl.length) 256, Int.mul_assoc]
  have hb0 := hb b0 (List.mem_cons_self ..)
  have htl_b : ∀ x ∈ rest, 0 ≤ x ∧ x ≤ 255 := fun x hx => hb x (List.mem_cons_of_mem _ hx)
  have h := hbe_bounds rest b0 hb0.1 htl_b
  simp only [beUintVal, Int.zero_mul, Int.zero_add] at h ⊢
  have hp1 : (256 : Int) ^ (rest.length + 1) = (256 : Int) ^ rest.length * 256 := Int.pow_succ _ _
  have hp0 : (0 : Int) < (256 : Int) ^ rest.length := Int.pow_pos (by omega)
  constructor
  · intro hge
    have hm : 128 * (256 : Int) ^ rest.length ≤ b0 * (256 : Int) ^ rest.length :=
      Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
    omega
  · intro hge
    by_cases hlt : b0 < 128
    · have hm : (b0 + 1) * (256 : Int) ^ rest.length ≤ 128 * (256 : Int) ^ rest.length :=
        Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
      omega
    · omega

private theorem bufSlice_mem_bounds (buf : List Int) (pos : Int) (k : Nat) :
    ∀ x ∈ bufSlice buf pos k, 0 ≤ x ∧ x ≤ 255 := by
  induction k generalizing pos with
  | zero => intro x hx; cases hx
  | succ k ih =>
    intro x hx; simp only [bufSlice, List.mem_cons] at hx
    rcases hx with rfl | htl
    · exact get_u8_bounds buf pos
    · exact ih (pos + 1) x htl

theorem asn1_encode_i64_roundtrip (out : List Int) (wp v : Int)
    (hvlo : -(9223372036854775808 : Int) ≤ v) (hvhi : v ≤ 9223372036854775807)
    (hwp0 : 0 ≤ wp) (hfit : wp + asn1_checked_asn1_i64_wire_size_typed v ≤ aU8VecLenTyped out) :
    let k := asn1_checked_asn1_i64_content_len_typed v
    let w := asn1_checked_asn1_encode_i64_typed out wp v
    aU8VecLenTyped w = aU8VecLenTyped out ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + 2 + k ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
    asn1_checked_get_u8_typed w wp = 2 ∧
    asn1_checked_get_u8_typed w (wp + 1) = k ∧
    asn1_checked_asn1_int_valid_p_typed w (wp + 2) k = true ∧
    asn1_checked_asn1_valid_p_typed w wp (2 + k) 1 1 true = true ∧
    decodeTwosComp (bufSlice w (wp + 2) k.toNat) = v := by
  dsimp only
  have hln := u8Len_nonneg out
  have hk := asn1_i64_content_len_and_wire_size_exact v hvlo hvhi
  dsimp only at hk
  generalize hk_eq : asn1_checked_asn1_i64_content_len_typed v = k at hk ⊢
  rw [hk.2.2.1] at hfit
  have hkn : (k.toNat : Int) = k := by omega
  have hsp : asn1_checked_check_span_typed (aU8VecLenTyped out) wp (2 + k) = true :=
    (check_span_iff _ _ _).2 ⟨hln, hwp0, by omega, by omega, by omega⟩
  have hm_pow : (2 : Int) ^ (8 * k.toNat) = (256 : Int) ^ k.toNat := by
    have : ∀ n : Nat, (2 : Int) ^ (8 * n) = (256 : Int) ^ n := by
      intro n; induction n with
      | zero => rfl
      | succ n ih =>
        rw [show 8 * (n + 1) = 8 * n + 8 by omega, Int.pow_add, ih, Int.pow_succ]; rfl
    exact this k.toNat
  have hhalf_pow : 2 * (2 : Int) ^ (8 * k.toNat - 1) = (256 : Int) ^ k.toNat := by
    have hkpos : 1 ≤ k.toNat := by omega
    have h1 : (2 : Int) ^ (8 * k.toNat) = (2 : Int) ^ (8 * k.toNat - 1) * 2 := by
      conv => lhs; rw [show 8 * k.toNat = (8 * k.toNat - 1) + 1 by omega]
      exact Int.pow_succ _ _
    omega
  have hm0 : 0 ≤ (if _h : decide (v < 0) = true then -1 - v else v) := by
    by_cases hv : v < 0 <;> simp [hv] <;> omega
  have hmlt : (if _h : decide (v < 0) = true then -1 - v else v) < (256 : Int) ^ k.toNat := by
    by_cases hv : v < 0 <;> simp [hv] <;> omega
  have hw : asn1_checked_asn1_encode_i64_typed out wp v =
      asn1_checked_write_i64_be_loop_typed
        (aU8VecSetTyped (aU8VecSetTyped out wp 2) (wp + 1) k)
        (wp + 2) (if _h : decide (v < 0) = true then -1 - v else v) (decide (v < 0)) (k.toNat : Int) (by omega) := by
    unfold asn1_checked_asn1_encode_i64_typed; dsimp only
    simp only [hk_eq, show ¬ (k < 1) by omega, show ¬ (k > 8) by omega, hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [put_u8_eq out wp 2 hwp0 (by omega) (by omega) (by omega),
        put_u8_eq _ (wp + 1) k (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
    congr 1; exact hkn.symm
  rw [hw]
  generalize hw_eq : asn1_checked_write_i64_be_loop_typed
      (aU8VecSetTyped (aU8VecSetTyped out wp 2) (wp + 1) k) (wp + 2)
      (if _h : decide (v < 0) = true then -1 - v else v) (decide (v < 0)) (k.toNat : Int) (by omega) = w
  have hlp := write_i64_be_loop_props k.toNat (aU8VecSetTyped (aU8VecSetTyped out wp 2) (wp + 1) k)
    (wp + 2) (if _h : decide (v < 0) = true then -1 - v else v) (decide (v < 0)) (by omega)
    (by omega) (by rw [u8Len_set, u8Len_set]; omega) hm0 hmlt
  dsimp only at hlp; rw [hw_eq] at hlp
  have hlen : aU8VecLenTyped w = aU8VecLenTyped out := by rw [hlp.1, u8Len_set, u8Len_set]
  have g0 : asn1_checked_get_u8_typed w wp = 2 := by
    rw [get_u8_eq w wp hwp0 (by rw [hlen]; omega),
        hlp.2.1 wp hwp0 (Or.inl (by omega)),
        u8Ref_set_ne _ _ _ _ (by omega) hwp0 (by omega),
        u8Ref_set_same out wp 2 hwp0 (by omega) (by omega) (by omega)]
  have g1 : asn1_checked_get_u8_typed w (wp + 1) = k := by
    rw [get_u8_eq w (wp + 1) (by omega) (by rw [hlen]; omega),
        hlp.2.1 (wp + 1) (by omega) (Or.inl (by omega)),
        u8Ref_set_same _ (wp + 1) k (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
  have hbe_val : beUintVal 0 (bufSlice w (wp + 2) k.toNat) =
      if v < 0 then (256 : Int) ^ k.toNat + v else v := by
    rw [hlp.2.2]
    by_cases hv : v < 0 <;> simp [hv] <;> omega
  have hdec : decodeTwosComp (bufSlice w (wp + 2) k.toNat) = v := by
    generalize hsl_eq : bufSlice w (wp + 2) k.toNat = sl
    have hsb : ∀ x ∈ sl, 0 ≤ x ∧ x ≤ 255 := by rw [← hsl_eq]; exact bufSlice_mem_bounds w _ _
    have hlen_sl : sl.length = k.toNat := by rw [← hsl_eq]; exact bufSlice_length w _ _
    cases sl with
    | nil => simp at hlen_sl; omega
    | cons b0 rest =>
      simp only [List.length_cons] at hlen_sl
      have hmsb := beUintVal_msb_sign b0 rest hsb
      rw [hsl_eq] at hbe_val
      rw [hlen_sl] at hmsb
      unfold decodeTwosComp; dsimp only
      have hbe0 : beUintVal b0 rest = beUintVal 0 (b0 :: rest) := by simp [beUintVal]
      rw [hbe0, hlen_sl, hbe_val]
      by_cases hv : v < 0
      · simp only [hv, ↓reduceIte] at hbe_val ⊢
        have hge : b0 ≥ 128 := hmsb.2 (by rw [hbe_val]; omega)
        simp only [hge, ↓reduceIte]; omega
      · simp only [hv, ↓reduceIte] at hbe_val ⊢
        have hlt : ¬ (b0 ≥ 128) := fun hge => by have := hmsb.1 hge; rw [hbe_val] at this; omega
        simp only [hlt, ↓reduceIte]
  have hintv : asn1_checked_asn1_int_valid_p_typed w (wp + 2) k = true := by
    rw [asn1_int_valid_exact]
    refine ⟨hk.1, by omega, by rw [hlen]; omega, ?_⟩
    by_cases hk1 : k = 1
    · exact Or.inl hk1
    · right
      have hk2 : 2 ≤ k.toNat := by omega
      have hmin := hk.2.2.2.2.2 (by omega)
      have hprev_pow : 2 * (2 : Int) ^ (8 * (k - 1).toNat - 1) = (256 : Int) ^ (k.toNat - 1) := by
        have h256 : ∀ n : Nat, (2 : Int) ^ (8 * n) = (256 : Int) ^ n := by
          intro n; induction n with
          | zero => rfl
          | succ n ih => rw [show 8 * (n + 1) = 8 * n + 8 by omega, Int.pow_add, ih, Int.pow_succ]; rfl
        have h1 : (k - 1).toNat = k.toNat - 1 := by omega
        have h2 : (2 : Int) ^ (8 * (k.toNat - 1)) = (2 : Int) ^ (8 * (k.toNat - 1) - 1) * 2 := by
          conv => lhs; rw [show 8 * (k.toNat - 1) = (8 * (k.toNat - 1) - 1) + 1 by omega]
          exact Int.pow_succ _ _
        rw [h1, ← h256 (k.toNat - 1), h2]; omega
      have hslice_eq : bufSlice w (wp + 2) k.toNat =
          asn1_checked_get_u8_typed w (wp + 2) :: asn1_checked_get_u8_typed w (wp + 2 + 1) ::
            bufSlice w (wp + 2 + 1 + 1) (k.toNat - 2) := by
        rw [show k.toNat = (k.toNat - 2) + 2 by omega]; rfl
      have hsb : ∀ x ∈ bufSlice w (wp + 2) k.toNat, 0 ≤ x ∧ x ≤ 255 := bufSlice_mem_bounds w _ _
      rw [hslice_eq] at hsb hbe_val
      have hft := beUintVal_first_two_bytes _ _ _ hsb
      have hrl : (bufSlice w (wp + 2 + 1 + 1) (k.toNat - 2)).length = k.toNat - 2 := bufSlice_length w _ _
      rw [hrl, show k.toNat - 2 + 1 = k.toNat - 1 by omega, show k.toNat - 2 + 2 = k.toNat by omega] at hft
      have hp_step : (256 : Int) ^ k.toNat = (256 : Int) ^ (k.toNat - 1) * 256 := by
        conv => lhs; rw [show k.toNat = (k.toNat - 1) + 1 by omega]
        exact Int.pow_succ _ _
      constructor
      · intro ⟨hb0, hb1⟩
        have hlt := hft.1 hb0 hb1
        rw [hbe_val] at hlt
        by_cases hv : v < 0
        · simp only [hv, ↓reduceIte] at hlt; omega
        · simp only [hv, ↓reduceIte] at hlt; omega
      · intro ⟨hb0, hb1⟩
        have hge := hft.2 hb0 hb1
        rw [hbe_val] at hge
        by_cases hv : v < 0
        · simp only [hv, ↓reduceIte] at hge; omega
        · simp only [hv, ↓reduceIte] at hge; omega
  have hprim : asn1_checked_asn1_prim_content_valid_p_typed w 0 2 (wp + 2) k = true := by
    rw [asn1_prim_content_valid_exact]; refine ⟨by omega, by omega, by rw [hlen]; omega, fun _ => ?_⟩
    exact ⟨fun _ => by omega, fun _ => hintv, fun _ => by omega, fun _ => by omega, fun _ => by omega,
           fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega, fun _ => by omega,
           fun _ => by omega, fun _ => by omega⟩
  refine ⟨hlen, fun j hj ho => by
            rw [hlp.2.1 j hj (by omega),
                u8Ref_set_ne _ _ _ _ (by omega) hj (by omega),
                u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)],
          g0, g1, hintv, ?_, hdec⟩
  exact validate_prim_tlv_valid w wp (2 + k) 1 1 true hwp0 (by omega) (by rw [hlen]; omega)
    ⟨by omega, by omega⟩ ⟨by omega, by omega⟩
    (by rw [g0]; decide) (by rw [g0]; decide) (by rw [g0]; unfold x690UniversalPcOkSpec; simp)
    (by rw [g1]; omega) (by rw [g1]; omega) (by rw [g0, show 2 + k - 2 = k by omega]; exact hprim)

theorem asn1_encode_checked_sound (n tagByte contentLen v : Int) (vb : Bool) :
    -- 1. asn1-encode-len-checked
    (((n < 0 ∨ n > 2147483647) → ∃ msg, asn1_checked_asn1_encode_len_checked_typed n = ResultResult.result_err msg) ∧
     ((0 ≤ n ∧ n ≤ 2147483647) →
       ∃ b, asn1_checked_asn1_encode_len_checked_typed n = ResultResult.result_ok b ∧
            aU8VecLenTyped b = x690LenSizeSpec n)) ∧
    -- 2. asn1-encode-tlv-hdr-checked
    (((tagByte < 0 ∨ tagByte > 255 ∨ tagByte % 32 = 31 ∨
       ¬ x690UniversalPcOkSpec (tagByte / 64) (tagByte % 32) (decide ((tagByte / 32) % 2 = 1)) ∨
       contentLen < 0 ∨ contentLen > 2147483647) →
       ∃ msg, asn1_checked_asn1_encode_tlv_hdr_checked_typed tagByte contentLen = ResultResult.result_err msg) ∧
     ((0 ≤ tagByte ∧ tagByte ≤ 255 ∧ tagByte % 32 < 31 ∧
       x690UniversalPcOkSpec (tagByte / 64) (tagByte % 32) (decide ((tagByte / 32) % 2 = 1)) ∧
       0 ≤ contentLen ∧ contentLen ≤ 2147483647) →
       ∃ b, asn1_checked_asn1_encode_tlv_hdr_checked_typed tagByte contentLen = ResultResult.result_ok b ∧
            aU8VecLenTyped b = 1 + x690LenSizeSpec contentLen)) ∧
    -- 3. asn1-encode-bool-checked
    (∃ b, asn1_checked_asn1_encode_bool_checked_typed vb = ResultResult.result_ok b ∧
          aU8VecLenTyped b = 3 ∧ asn1_checked_asn1_valid_p_typed b 0 3 1 1 true = true) ∧
    -- 4. asn1-encode-null-checked
    (∃ b, asn1_checked_asn1_encode_null_checked_typed = ResultResult.result_ok b ∧
          aU8VecLenTyped b = 2 ∧ asn1_checked_asn1_valid_p_typed b 0 2 1 1 true = true) ∧
    -- 5. asn1-encode-i64-checked
    ((-(9223372036854775808 : Int) ≤ v ∧ v ≤ 9223372036854775807) →
      ∃ b, asn1_checked_asn1_encode_i64_checked_typed v = ResultResult.result_ok b ∧
           aU8VecLenTyped b = asn1_checked_asn1_i64_wire_size_typed v ∧
           asn1_checked_asn1_valid_p_typed b 0 (asn1_checked_asn1_i64_wire_size_typed v) 1 1 true = true ∧
           decodeTwosComp (bufSlice b 2 (asn1_checked_asn1_i64_content_len_typed v).toNat) = v) := by
  refine ⟨⟨?_, ?_⟩, ⟨?_, ?_⟩, ?_, ?_, ?_⟩
  · intro hbad
    unfold asn1_checked_asn1_encode_len_checked_typed; dsimp only
    rw [asn1_len_size_exact]
    have h0 : x690LenSizeSpec n = 0 := by unfold x690LenSizeSpec; simp [hbad]
    simp only [h0, show (decide ((0 : Int) < 1) || decide ((0 : Int) > 5)) = true by decide, ↓reduceDIte]
    exact ⟨_, rfl⟩
  · intro ⟨hn0, hn1⟩
    unfold asn1_checked_asn1_encode_len_checked_typed; dsimp only
    rw [asn1_len_size_exact]
    have hrng : 1 ≤ x690LenSizeSpec n ∧ x690LenSizeSpec n ≤ 5 := by unfold x690LenSizeSpec; repeat (first | split | omega)
    simp only [show (decide (x690LenSizeSpec n < 1) || decide (x690LenSizeSpec n > 5)) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceDIte]
    have hm := u8Len_make (x690LenSizeSpec n) 0 (by omega)
    have hc := encode_len_core (aU8VecMakeTyped (x690LenSizeSpec n) 0) 0 n hn0 hn1 (by omega) (by rw [hm]; omega)
    exact ⟨_, rfl, hc.1.trans hm⟩
  · intro hbad
    unfold asn1_checked_asn1_encode_tlv_hdr_checked_typed; dsimp only
    rw [asn1_len_size_exact, fdiv_pos_eq tagByte 64 (by omega), fdiv_pos_eq tagByte 32 (by omega),
        fmod_pos_eq tagByte 32 (by omega), fmod_pos_eq (tagByte / 32) 2 (by omega)]
    by_cases h1 : tagByte < 0 ∨ tagByte > 255 ∨ tagByte % 32 = 31
    · rcases h1 with h | h | h
      · simp only [h, ↓reduceDIte]; exact ⟨_, rfl⟩
      · by_cases ha : tagByte < 0
        · simp only [ha, ↓reduceDIte]; exact ⟨_, rfl⟩
        · simp only [ha, h, ↓reduceDIte]; exact ⟨_, rfl⟩
      · by_cases ha : tagByte < 0
        · simp only [ha, ↓reduceDIte]; exact ⟨_, rfl⟩
        · by_cases hb : tagByte > 255
          · simp only [ha, hb, ↓reduceDIte]; exact ⟨_, rfl⟩
          · simp only [ha, hb, h, ↓reduceDIte]; exact ⟨_, rfl⟩
    · simp only [show ¬ (tagByte < 0) by omega, show ¬ (tagByte > 255) by omega, show ¬ (tagByte % 32 = 31) by omega, ↓reduceDIte]
      by_cases hpc : asn1_checked_asn1_universal_pc_ok_p_typed (tagByte / 64) (tagByte % 32) (decide ((tagByte / 32) % 2 = 1)) = true
      · have hpc' := (asn1_universal_pc_ok_exact _ _ _).1 hpc
        have hcl : contentLen < 0 ∨ contentLen > 2147483647 := by
          rcases hbad with h | h | h | h | h | h
          · omega
          · omega
          · omega
          · exact False.elim (h hpc')
          · exact Or.inl h
          · exact Or.inr h
        have h0 : x690LenSizeSpec contentLen = 0 := by unfold x690LenSizeSpec; simp [hcl]
        simp only [hpc, h0, Bool.not_true, Bool.false_eq_true, show (0 : Int) < 1 by decide, ↓reduceDIte]
        exact ⟨_, rfl⟩
      · simp only [Bool.eq_false_iff.2 hpc, Bool.not_false, ↓reduceDIte]; exact ⟨_, rfl⟩
  · intro ⟨ht0, ht1, hsh, hpc, hn0, hn1⟩
    unfold asn1_checked_asn1_encode_tlv_hdr_checked_typed; dsimp only
    rw [asn1_len_size_exact, fdiv_pos_eq tagByte 64 (by omega), fdiv_pos_eq tagByte 32 (by omega),
        fmod_pos_eq tagByte 32 (by omega), fmod_pos_eq (tagByte / 32) 2 (by omega)]
    have hpc_b := (asn1_universal_pc_ok_exact _ _ _).2 hpc
    have hrng : 1 ≤ x690LenSizeSpec contentLen ∧ x690LenSizeSpec contentLen ≤ 5 := by
      unfold x690LenSizeSpec; repeat (first | split | omega)
    simp only [show ¬ (tagByte < 0) by omega, show ¬ (tagByte > 255) by omega, show ¬ (tagByte % 32 = 31) by omega,
               hpc_b, show ¬ (x690LenSizeSpec contentLen < 1) by omega,
               show decide (x690LenSizeSpec contentLen > 5) = false by simp only [decide_eq_false_iff_not]; omega,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    have hm := u8Len_make (1 + x690LenSizeSpec contentLen) 0 (by omega)
    have hsp : asn1_checked_check_span_typed (aU8VecLenTyped (aU8VecMakeTyped (1 + x690LenSizeSpec contentLen) 0)) 0
        (1 + x690LenSizeSpec contentLen) = true :=
      (check_span_iff _ _ _).2 ⟨by rw [hm]; omega, by omega, by rw [hm]; omega, by omega, by rw [hm]; omega⟩
    have hlen : aU8VecLenTyped (asn1_checked_asn1_encode_tlv_hdr_typed (aU8VecMakeTyped (1 + x690LenSizeSpec contentLen) 0) 0 tagByte contentLen) =
        1 + x690LenSizeSpec contentLen := by
      unfold asn1_checked_asn1_encode_tlv_hdr_typed; dsimp only
      rw [asn1_len_size_exact, fdiv_pos_eq tagByte 64 (by omega), fdiv_pos_eq tagByte 32 (by omega),
          fmod_pos_eq tagByte 32 (by omega), fmod_pos_eq (tagByte / 32) 2 (by omega)]
      simp only [show ¬ (tagByte < 0) by omega, show ¬ (tagByte > 255) by omega, show ¬ (tagByte % 32 = 31) by omega,
                 hpc_b, show ¬ (x690LenSizeSpec contentLen = 0) by omega, hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      rw [put_u8_eq _ 0 tagByte (by omega) (by rw [hm]; omega) ht0 ht1]
      have hc := encode_len_core (aU8VecSetTyped (aU8VecMakeTyped (1 + x690LenSizeSpec contentLen) 0) 0 tagByte) 1 contentLen hn0 hn1 (by omega)
        (by rw [u8Len_set, hm]; omega)
      rw [show (0 : Int) + 1 = 1 by decide, hc.1, u8Len_set, hm]
    exact ⟨_, rfl, hlen⟩
  · unfold asn1_checked_asn1_encode_bool_checked_typed
    have hm := u8Len_make 3 0 (by omega)
    have hr := asn1_encode_bool_roundtrip (aU8VecMakeTyped 3 0) 0 vb (by omega) (by rw [hm]; omega)
    exact ⟨_, rfl, hr.1.trans hm, hr.2.2.2.2.2.2⟩
  · unfold asn1_checked_asn1_encode_null_checked_typed
    have hm := u8Len_make 2 0 (by omega)
    have hr := asn1_encode_null_roundtrip (aU8VecMakeTyped 2 0) 0 (by omega) (by rw [hm]; omega)
    exact ⟨_, rfl, hr.1.trans hm, hr.2.2.2.2.2⟩
  · intro ⟨hvlo, hvhi⟩
    unfold asn1_checked_asn1_encode_i64_checked_typed; dsimp only
    have hk := asn1_i64_content_len_and_wire_size_exact v hvlo hvhi
    dsimp only at hk
    rw [hk.2.2.1]
    simp only [show (decide (2 + asn1_checked_asn1_i64_content_len_typed v < 3) ||
                     decide (2 + asn1_checked_asn1_i64_content_len_typed v > 10)) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, ↓reduceDIte]
    have hm := u8Len_make (2 + asn1_checked_asn1_i64_content_len_typed v) 0 (by omega)
    have hr := asn1_encode_i64_roundtrip (aU8VecMakeTyped (2 + asn1_checked_asn1_i64_content_len_typed v) 0) 0 v
      hvlo hvhi (by omega) (by rw [hm, hk.2.2.1]; omega)
    dsimp only at hr
    exact ⟨_, rfl, hr.1.trans hm, hr.2.2.2.2.2.1, hr.2.2.2.2.2.2⟩

/-! ## Section 6b: 61-bit `aRet61` Guarded-to-Typed Correspondence (`asn1_encode_i64` / `asn1_encode_i64_checked`) -/

private theorem aIn61_int_true {x : Int}
    (hlo : -(1152921504606846976 : Int) ≤ x) (hhi : x ≤ 1152921504606846975) :
    aIn61 (AVal.int x) = true := by
  simp only [aIn61, decide_eq_true_eq]; exact ⟨hlo, hhi⟩

private theorem truth_of_aBool (b : Bool) : aTruth (aBool b) = b := by
  cases b <;> rfl

private theorem check_span_guarded_eq (n pos k : Int)
    (hn0 : -(1152921504606846976 : Int) ≤ n) (hn1 : n ≤ 1152921504606846975)
    (hp0 : -(1152921504606846976 : Int) ≤ pos) (hp1 : pos ≤ 1152921504606846975)
    (hk0 : -(1152921504606846976 : Int) ≤ k) (hk1 : k ≤ 1152921504606846975) :
    aTruth (asn1_checked_check_span (AVal.int n) (AVal.int pos) (AVal.int k)) =
      asn1_checked_check_span_typed n pos k := by
  unfold asn1_checked_check_span asn1_checked_check_span_typed
  simp only [aIn61_int_true hn0 hn1, aIn61_int_true hp0 hp1, aIn61_int_true hk0 hk1,
             aGuard, aGe, aLe, aSub, truth_of_aBool, ↓reduceIte]
  by_cases h1 : n ≥ 0
  · simp only [h1, decide_true, ↓reduceIte, Bool.true_and]
    by_cases h2 : pos ≥ 0
    · simp only [h2, decide_true, ↓reduceIte, Bool.true_and]
      by_cases h3 : pos ≤ n
      · simp only [h3, decide_true, ↓reduceIte, Bool.true_and]
        by_cases h4 : k ≥ 0
        · simp only [h4, decide_true, ↓reduceIte, Bool.true_and, truth_of_aBool]
        · simp only [show decide (k ≥ 0) = false from decide_eq_false h4, Bool.false_eq_true, ↓reduceIte, Bool.false_and, aTruth]
      · simp only [show decide (pos ≤ n) = false from decide_eq_false h3, Bool.false_eq_true, ↓reduceIte, Bool.false_and, aTruth]
    · simp only [show decide (pos ≥ 0) = false from decide_eq_false h2, Bool.false_eq_true, ↓reduceIte, Bool.false_and, aTruth]
  · simp only [show decide (n ≥ 0) = false from decide_eq_false h1, Bool.false_eq_true, ↓reduceIte, Bool.false_and, aTruth]

private theorem put_u8_guarded_eq [AValModel] (out : List Int) (wp b : Int)
    (hwp0 : -(1152921504606846976 : Int) ≤ wp) (hwp1 : wp ≤ 1152921504606846975)
    (hb0 : -(1152921504606846976 : Int) ≤ b) (hb1 : b ≤ 1152921504606846975) :
    asn1_checked_put_u8 (AVal.u8vec out) (AVal.int wp) (AVal.int b) =
      AVal.u8vec (asn1_checked_put_u8_typed out wp b) := by
  unfold asn1_checked_put_u8 asn1_checked_put_u8_typed
  simp only [aIsU8Vec, aGuardTy, aIn61_int_true hwp0 hwp1, aIn61_int_true hb0 hb1,
             aGuard, aGe, aLt, aLe, aU8VecLen, aU8VecLenTyped, Int.ofNat_eq_natCast, truth_of_aBool, ↓reduceIte]
  by_cases h1 : wp ≥ 0
  · by_cases h2 : wp < (out.length : Int)
    · by_cases h3 : b ≥ 0
      · by_cases h4 : b ≤ 255
        · simp only [h1, h2, h3, h4, decide_true, decide_false, Bool.and_self, ↓reduceIte, ↓reduceDIte,
                     aU8VecSet, aU8VecSetTyped, Int.ofNat_eq_natCast, truth_of_aBool,
                     show ¬ (wp < 0) by omega,
                     show decide (wp < 0) = false by simp only [decide_eq_false_iff_not]; omega,
                     show decide (wp ≥ (out.length : Int)) = false by simp only [decide_eq_false_iff_not]; omega,
                     show decide (b < 0) = false by simp only [decide_eq_false_iff_not]; omega,
                     show decide (b > 255) = false by simp only [decide_eq_false_iff_not]; omega,
                     Bool.false_or, Bool.false_eq_true, aIsU8Vec]
        · simp only [h1, h2, h3, show decide (b ≤ 255) = false from decide_eq_false h4,
                     decide_true, Bool.and_false, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, truth_of_aBool, aIsU8Vec]
      · simp only [h1, h2, show decide (b ≥ 0) = false from decide_eq_false h3,
                   decide_true, Bool.and_false, Bool.false_and, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aTruth, aIsU8Vec]
    · simp only [h1, h2, decide_true, decide_false, Bool.true_and, Bool.false_and, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aTruth, aIsU8Vec]
  · simp only [show decide (wp ≥ 0) = false from decide_eq_false h1,
               Bool.false_and, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aTruth, aIsU8Vec]

private theorem i64_content_len_guarded_eq (v : Int)
    (hvlo : -(1152921504606846976 : Int) ≤ v) (hvhi : v ≤ 1152921504606846975) :
    asn1_checked_asn1_i64_content_len (AVal.int v) =
      AVal.int (asn1_checked_asn1_i64_content_len_typed v) := by
  unfold asn1_checked_asn1_i64_content_len asn1_checked_asn1_i64_content_len_typed
  simp only [aIn61_int_true hvlo hvhi, aGuard, aGe, aLe, truth_of_aBool, ↓reduceIte]
  have h1 := aIn61_int_true (x := 1) (by omega) (by omega)
  have h2 := aIn61_int_true (x := 2) (by omega) (by omega)
  have h3 := aIn61_int_true (x := 3) (by omega) (by omega)
  have h4 := aIn61_int_true (x := 4) (by omega) (by omega)
  have h5 := aIn61_int_true (x := 5) (by omega) (by omega)
  have h6 := aIn61_int_true (x := 6) (by omega) (by omega)
  have h7 := aIn61_int_true (x := 7) (by omega) (by omega)
  have h8 := aIn61_int_true (x := 8) (by omega) (by omega)
  by_cases c1 : -128 ≤ v ∧ v ≤ 127
  · simp only [show v ≥ -128 by omega, show v ≤ 127 by omega, decide_true, Bool.and_self, ↓reduceIte, ↓reduceDIte, truth_of_aBool, aRet61, h1]
  · have hc1 : aTruth (if decide (v ≥ -128) = true then aBool (decide (v ≤ 127)) else AVal.nil) = false := by
      by_cases h : v ≥ -128
      · simp only [h, decide_true, ↓reduceIte, truth_of_aBool, decide_eq_false_iff_not]; omega
      · simp only [show decide (v ≥ -128) = false from decide_eq_false h, Bool.false_eq_true, ↓reduceIte, aTruth]
    simp only [hc1, show (decide (v ≥ -128) && decide (v ≤ 127)) = false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte]
    by_cases c2 : -32768 ≤ v ∧ v ≤ 32767
    · simp only [show v ≥ -32768 by omega, show v ≤ 32767 by omega, decide_true, Bool.and_self, ↓reduceIte, ↓reduceDIte, truth_of_aBool, aRet61, h2]
    · have hc2 : aTruth (if decide (v ≥ -32768) = true then aBool (decide (v ≤ 32767)) else AVal.nil) = false := by
        by_cases h : v ≥ -32768
        · simp only [h, decide_true, ↓reduceIte, truth_of_aBool, decide_eq_false_iff_not]; omega
        · simp only [show decide (v ≥ -32768) = false from decide_eq_false h, Bool.false_eq_true, ↓reduceIte, aTruth]
      simp only [hc2, show (decide (v ≥ -32768) && decide (v ≤ 32767)) = false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte]
      by_cases c3 : -8388608 ≤ v ∧ v ≤ 8388607
      · simp only [show v ≥ -8388608 by omega, show v ≤ 8388607 by omega, decide_true, Bool.and_self, ↓reduceIte, ↓reduceDIte, truth_of_aBool, aRet61, h3]
      · have hc3 : aTruth (if decide (v ≥ -8388608) = true then aBool (decide (v ≤ 8388607)) else AVal.nil) = false := by
          by_cases h : v ≥ -8388608
          · simp only [h, decide_true, ↓reduceIte, truth_of_aBool, decide_eq_false_iff_not]; omega
          · simp only [show decide (v ≥ -8388608) = false from decide_eq_false h, Bool.false_eq_true, ↓reduceIte, aTruth]
        simp only [hc3, show (decide (v ≥ -8388608) && decide (v ≤ 8388607)) = false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte]
        by_cases c4 : -2147483648 ≤ v ∧ v ≤ 2147483647
        · simp only [show v ≥ -2147483648 by omega, show v ≤ 2147483647 by omega, decide_true, Bool.and_self, ↓reduceIte, ↓reduceDIte, truth_of_aBool, aRet61, h4]
        · have hc4 : aTruth (if decide (v ≥ -2147483648) = true then aBool (decide (v ≤ 2147483647)) else AVal.nil) = false := by
            by_cases h : v ≥ -2147483648
            · simp only [h, decide_true, ↓reduceIte, truth_of_aBool, decide_eq_false_iff_not]; omega
            · simp only [show decide (v ≥ -2147483648) = false from decide_eq_false h, Bool.false_eq_true, ↓reduceIte, aTruth]
          simp only [hc4, show (decide (v ≥ -2147483648) && decide (v ≤ 2147483647)) = false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte]
          by_cases c5 : -549755813888 ≤ v ∧ v ≤ 549755813887
          · simp only [show v ≥ -549755813888 by omega, show v ≤ 549755813887 by omega, decide_true, Bool.and_self, ↓reduceIte, ↓reduceDIte, truth_of_aBool, aRet61, h5]
          · have hc5 : aTruth (if decide (v ≥ -549755813888) = true then aBool (decide (v ≤ 549755813887)) else AVal.nil) = false := by
              by_cases h : v ≥ -549755813888
              · simp only [h, decide_true, ↓reduceIte, truth_of_aBool, decide_eq_false_iff_not]; omega
              · simp only [show decide (v ≥ -549755813888) = false from decide_eq_false h, Bool.false_eq_true, ↓reduceIte, aTruth]
            simp only [hc5, show (decide (v ≥ -549755813888) && decide (v ≤ 549755813887)) = false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte]
            by_cases c6 : -140737488355328 ≤ v ∧ v ≤ 140737488355327
            · simp only [show v ≥ -140737488355328 by omega, show v ≤ 140737488355327 by omega, decide_true, Bool.and_self, ↓reduceIte, ↓reduceDIte, truth_of_aBool, aRet61, h6]
            · have hc6 : aTruth (if decide (v ≥ -140737488355328) = true then aBool (decide (v ≤ 140737488355327)) else AVal.nil) = false := by
                by_cases h : v ≥ -140737488355328
                · simp only [h, decide_true, ↓reduceIte, truth_of_aBool, decide_eq_false_iff_not]; omega
                · simp only [show decide (v ≥ -140737488355328) = false from decide_eq_false h, Bool.false_eq_true, ↓reduceIte, aTruth]
              simp only [hc6, show (decide (v ≥ -140737488355328) && decide (v ≤ 140737488355327)) = false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte]
              by_cases c7 : -36028797018963968 ≤ v ∧ v ≤ 36028797018963967
              · simp only [show v ≥ -36028797018963968 by omega, show v ≤ 36028797018963967 by omega, decide_true, Bool.and_self, ↓reduceIte, ↓reduceDIte, truth_of_aBool, aRet61, h7]
              · have hc7 : aTruth (if decide (v ≥ -36028797018963968) = true then aBool (decide (v ≤ 36028797018963967)) else AVal.nil) = false := by
                  by_cases h : v ≥ -36028797018963968
                  · simp only [h, decide_true, ↓reduceIte, truth_of_aBool, decide_eq_false_iff_not]; omega
                  · simp only [show decide (v ≥ -36028797018963968) = false from decide_eq_false h, Bool.false_eq_true, ↓reduceIte, aTruth]
                simp only [hc7, show (decide (v ≥ -36028797018963968) && decide (v ≤ 36028797018963967)) = false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aRet61, h8]

private theorem i64_wire_size_guarded_eq (v : Int)
    (hvlo : -(1152921504606846976 : Int) ≤ v) (hvhi : v ≤ 1152921504606846975) :
    asn1_checked_asn1_i64_wire_size (AVal.int v) =
      AVal.int (asn1_checked_asn1_i64_wire_size_typed v) := by
  have hk := asn1_i64_content_len_and_wire_size_exact v (by omega) (by omega)
  dsimp only at hk
  unfold asn1_checked_asn1_i64_wire_size asn1_checked_asn1_i64_wire_size_typed
  rw [i64_content_len_guarded_eq v hvlo hvhi]
  simp only [aIn61_int_true hvlo hvhi, aGuard, aAdd, aRet61,
             aIn61_int_true (x := 2 + asn1_checked_asn1_i64_content_len_typed v) (by omega) (by omega), ↓reduceIte]

private theorem write_i64_be_loop_guarded_eq [AValModel] (k : Nat) :
    ∀ (fuel : Nat) (out : List Int) (wp m : Int) (neg : Bool),
      k + 1 ≤ fuel → (k : Int) ≤ 8 →
      0 ≤ wp → wp + (k : Int) ≤ 1152921504606846975 →
      0 ≤ m → m ≤ 1152921504606846975 →
      asn1_checked_write_i64_be_loop fuel (AVal.u8vec out) (AVal.int wp) (AVal.int m) (aBool neg) (AVal.int (k : Int)) =
        AVal.u8vec (asn1_checked_write_i64_be_loop_typed out wp m neg (k : Int) (by omega)) := by
  induction k with
  | zero =>
    intro fuel out wp m neg hfuel _ hwp0 hwp1 hm0 hm1
    cases fuel with
    | zero => omega
    | succ fuel' =>
      unfold asn1_checked_write_i64_be_loop
      rw [asn1_checked_write_i64_be_loop_typed]
      simp only [aIsU8Vec, aGuardTy, aIn61_int_true (by omega : -(1152921504606846976 : Int) ≤ wp) (by omega),
                 aIn61_int_true (by omega : -(1152921504606846976 : Int) ≤ m) hm1,
                 aIn61_int_true (by omega : -(1152921504606846976 : Int) ≤ ((0 : Nat) : Int)) (by omega),
                 aGuard, aLe, truth_of_aBool, show ((0 : Nat) : Int) ≤ 0 by omega, decide_true, ↓reduceIte, ↓reduceDIte]
  | succ k ih =>
    intro fuel out wp m neg hfuel hk8 hwp0 hwp1 hm0 hm1
    cases fuel with
    | zero => omega
    | succ fuel' =>
      unfold asn1_checked_write_i64_be_loop
      rw [asn1_checked_write_i64_be_loop_typed]
      have hpos : ¬ (((k + 1 : Nat) : Int) ≤ 0) := by omega
      have hksub : ((k + 1 : Nat) : Int) - 1 = (k : Int) := by omega
      have hfm : Int.fmod m 256 = m % 256 := fmod_pos_eq m 256 (by omega)
      have hfd : Int.fdiv m 256 = m / 256 := fdiv_pos_eq m 256 (by omega)
      have hb_rng : 0 ≤ (if _h : neg = true then 255 - m % 256 else m % 256) ∧
                    (if _h : neg = true then 255 - m % 256 else m % 256) ≤ 255 := by
        cases neg <;> simp <;> omega
      simp only [aIsU8Vec, aGuardTy, aIn61_int_true (by omega : -(1152921504606846976 : Int) ≤ wp) (by omega),
                 aIn61_int_true (by omega : -(1152921504606846976 : Int) ≤ m) hm1,
                 aIn61_int_true (by omega : -(1152921504606846976 : Int) ≤ ((k + 1 : Nat) : Int)) (by omega),
                 aGuard, aLe, aMod, aDiv, aAdd, aSub, truth_of_aBool, decide_false,
                 show decide (((k + 1 : Nat) : Int) ≤ 0) = false from decide_eq_false hpos,
                 show ((256 : Int) == 0) = false by decide,
                 hpos, hksub, hfm, hfd, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte]
      have hbyte_eq : (if neg = true then AVal.int (255 - m % 256) else AVal.int (m % 256)) =
          AVal.int (if _h : neg = true then 255 - m % 256 else m % 256) := by
        cases neg <;> rfl
      rw [hbyte_eq, put_u8_guarded_eq out (wp + (k : Int)) _ (by omega) (by omega) (by omega) (by omega),
          ih fuel' _ wp (m / 256) neg (by omega) (by omega) hwp0 (by omega) (by omega) (by omega)]
      simp only [aIsU8Vec, ↓reduceIte]

theorem asn1_encode_i64_guarded_61_correspondence [AValModel] (fuel : Nat) (out : List Int) (wp v : Int)
    (hfuel : 9 ≤ fuel)
    (hvlo : -(1152921504606846976 : Int) ≤ v) (hvhi : v ≤ 1152921504606846975)
    (hlen61 : aU8VecLenTyped out ≤ 1152921504606846975)
    (hwp0 : 0 ≤ wp) (hfit : wp + asn1_checked_asn1_i64_wire_size_typed v ≤ aU8VecLenTyped out) :
    asn1_checked_asn1_encode_i64 fuel (AVal.u8vec out) (AVal.int wp) (AVal.int v) =
      AVal.u8vec (asn1_checked_asn1_encode_i64_typed out wp v) ∧
    asn1_checked_asn1_encode_i64 fuel (AVal.u8vec out) (AVal.int wp) (AVal.int v) ≠ AVal.err "i64-range" ∧
    let k := asn1_checked_asn1_i64_content_len_typed v
    let w := asn1_checked_asn1_encode_i64_typed out wp v
    asn1_checked_asn1_valid_p_typed w wp (2 + k) 1 1 true = true ∧
    decodeTwosComp (bufSlice w (wp + 2) k.toNat) = v := by
  have hrt := asn1_encode_i64_roundtrip out wp v (by omega) (by omega) hwp0 hfit
  have hk := asn1_i64_content_len_and_wire_size_exact v (by omega) (by omega)
  dsimp only at hrt hk ⊢
  have hln := u8Len_nonneg out
  have hlen_eq : (out.length : Int) = aU8VecLenTyped out := (Int.ofNat_eq_natCast _).symm
  have hsp_t : asn1_checked_check_span_typed (aU8VecLenTyped out) wp (2 + asn1_checked_asn1_i64_content_len_typed v) = true :=
    (check_span_iff _ _ _).2 ⟨hln, hwp0, by omega, by omega, by omega⟩
  have hcorr : asn1_checked_asn1_encode_i64 fuel (AVal.u8vec out) (AVal.int wp) (AVal.int v) =
      AVal.u8vec (asn1_checked_asn1_encode_i64_typed out wp v) := by
    unfold asn1_checked_asn1_encode_i64 asn1_checked_asn1_encode_i64_typed
    rw [i64_content_len_guarded_eq v hvlo hvhi]
    simp only [aIsU8Vec, aGuardTy, aIn61_int_true (by omega : -(1152921504606846976 : Int) ≤ wp) (by omega),
               aIn61_int_true hvlo hvhi, aGuard, aLt, aGt, aAdd, aSub, aU8VecLen, aNot, truth_of_aBool, decide_false,
               show decide (asn1_checked_asn1_i64_content_len_typed v < 1) = false by simp only [decide_eq_false_iff_not]; omega,
               show decide (asn1_checked_asn1_i64_content_len_typed v > 8) = false by simp only [decide_eq_false_iff_not]; omega,
               show ¬ (asn1_checked_asn1_i64_content_len_typed v < 1) by omega,
               show ¬ (asn1_checked_asn1_i64_content_len_typed v > 8) by omega,
               Bool.false_eq_true, ↓reduceIte, ↓reduceDIte]
    rw [hlen_eq, check_span_guarded_eq (aU8VecLenTyped out) wp (2 + asn1_checked_asn1_i64_content_len_typed v)
          (by omega) hlen61 (by omega) (by omega) (by omega) (by omega)]
    simp only [hsp_t, Bool.not_true, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte]
    rw [put_u8_guarded_eq out wp 2 (by omega) (by omega) (by omega) (by omega),
        put_u8_guarded_eq _ (wp + 1) (asn1_checked_asn1_i64_content_len_typed v) (by omega) (by omega) (by omega) (by omega)]
    have hm_eq : (if decide (v < 0) = true then AVal.int (-1 - v) else AVal.int v) =
        AVal.int (if _h : decide (v < 0) = true then -1 - v else v) := by
      by_cases hv : v < 0 <;> simp [hv]
    have hm_rng : 0 ≤ (if _h : decide (v < 0) = true then -1 - v else v) ∧
                  (if _h : decide (v < 0) = true then -1 - v else v) ≤ 1152921504606846975 := by
      by_cases hv : v < 0 <;> simp [hv] <;> omega
    have hkn : ((asn1_checked_asn1_i64_content_len_typed v).toNat : Int) = asn1_checked_asn1_i64_content_len_typed v := by omega
    rw [hm_eq]
    have hloop := write_i64_be_loop_guarded_eq (asn1_checked_asn1_i64_content_len_typed v).toNat fuel
      (asn1_checked_put_u8_typed (asn1_checked_put_u8_typed out wp 2) (wp + 1) (asn1_checked_asn1_i64_content_len_typed v))
      (wp + 2) (if _h : decide (v < 0) = true then -1 - v else v) (decide (v < 0))
      (by omega) (by omega) (by omega) (by omega) hm_rng.1 hm_rng.2
    simp only [hkn] at hloop
    rw [hloop]
    simp only [aIsU8Vec, ↓reduceIte]
  refine ⟨hcorr, ?_, hrt.2.2.2.2.2.1, hrt.2.2.2.2.2.2⟩
  rw [hcorr]; intro h; cases h

theorem asn1_encode_i64_checked_guarded_61_correspondence [AValModel] (fuel : Nat) (v : Int)
    (hfuel : 9 ≤ fuel)
    (hvlo : -(1152921504606846976 : Int) ≤ v) (hvhi : v ≤ 1152921504606846975) :
    ∃ b,
      asn1_checked_asn1_encode_i64_checked_typed v = ResultResult.result_ok b ∧
      asn1_checked_asn1_encode_i64_checked fuel (AVal.int v) =
        AVal.vec [AVal.err "__data_13:result/result:result/ok", AVal.u8vec b] ∧
      asn1_checked_asn1_encode_i64_checked fuel (AVal.int v) ≠ AVal.err "i64-range" ∧
      aU8VecLenTyped b = asn1_checked_asn1_i64_wire_size_typed v ∧
      asn1_checked_asn1_valid_p_typed b 0 (asn1_checked_asn1_i64_wire_size_typed v) 1 1 true = true ∧
      decodeTwosComp (bufSlice b 2 (asn1_checked_asn1_i64_content_len_typed v).toNat) = v := by
  have hck := (asn1_encode_checked_sound 0 0 0 v false).2.2.2.2 ⟨by omega, by omega⟩
  rcases hck with ⟨b, hok_t, hblen, hbval, hbdec⟩
  have hk := asn1_i64_content_len_and_wire_size_exact v (by omega) (by omega)
  dsimp only at hk
  have hsz : 3 ≤ asn1_checked_asn1_i64_wire_size_typed v ∧ asn1_checked_asn1_i64_wire_size_typed v ≤ 10 := by omega
  have hb_eq : b = asn1_checked_asn1_encode_i64_typed
      (aU8VecMakeTyped (asn1_checked_asn1_i64_wire_size_typed v) 0) 0 v := by
    unfold asn1_checked_asn1_encode_i64_checked_typed at hok_t
    dsimp only at hok_t
    simp only [show (decide (asn1_checked_asn1_i64_wire_size_typed v < 3) ||
                     decide (asn1_checked_asn1_i64_wire_size_typed v > 10)) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, ↓reduceDIte, ResultResult.result_ok.injEq] at hok_t
    exact hok_t.symm
  have hm_len : aU8VecLenTyped (aU8VecMakeTyped (asn1_checked_asn1_i64_wire_size_typed v) 0) =
      asn1_checked_asn1_i64_wire_size_typed v := u8Len_make _ 0 (by omega)
  have hmk_eq : aU8VecMake (AVal.int (asn1_checked_asn1_i64_wire_size_typed v)) (AVal.int 0) =
      AVal.u8vec (aU8VecMakeTyped (asn1_checked_asn1_i64_wire_size_typed v) 0) := by
    unfold aU8VecMake aU8VecMakeTyped
    simp only [show ¬ (asn1_checked_asn1_i64_wire_size_typed v < 0) by omega, ↓reduceIte]
  have hcorr_inner := (asn1_encode_i64_guarded_61_correspondence fuel
    (aU8VecMakeTyped (asn1_checked_asn1_i64_wire_size_typed v) 0) 0 v hfuel hvlo hvhi
    (by rw [hm_len]; omega) (by omega) (by rw [hm_len]; omega)).1
  have hcorr : asn1_checked_asn1_encode_i64_checked fuel (AVal.int v) =
      AVal.vec [AVal.err "__data_13:result/result:result/ok", AVal.u8vec b] := by
    unfold asn1_checked_asn1_encode_i64_checked
    rw [i64_wire_size_guarded_eq v hvlo hvhi]
    simp only [aIn61_int_true hvlo hvhi, aGuard, aLt, aGt, truth_of_aBool,
               show decide (asn1_checked_asn1_i64_wire_size_typed v < 3) = false by
                 simp only [decide_eq_false_iff_not]; omega,
               show decide (asn1_checked_asn1_i64_wire_size_typed v > 10) = false by
                 simp only [decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, ↓reduceIte]
    rw [hmk_eq, hcorr_inner, ← hb_eq]
    have hdt : aIsDataTagStr "__data_13:result/result:result/ok" = true := by decide
    simp only [aGuardTy, aIsDataTag, hdt, decide_true, Bool.true_or, ↓reduceIte]
  refine ⟨b, hok_t, hcorr, ?_, hblen, hbval, hbdec⟩
  rw [hcorr]; intro h; cases h

end Asn1CheckedProof

#print axioms Asn1CheckedProof.asn1_universal_pc_ok_exact
#print axioms Asn1CheckedProof.asn1_universal_pc_ok_iff
#print axioms Asn1CheckedProof.asn1_scan_tag_rejects_bad_bounds_and_empty
#print axioms Asn1CheckedProof.asn1_scan_tag_short_form_exact
#print axioms Asn1CheckedProof.asn1_scan_tag_high_form_minimal_and_bounds
#print axioms Asn1CheckedProof.asn1_len_size_exact
#print axioms Asn1CheckedProof.asn1_scan_len_short_form_exact
#print axioms Asn1CheckedProof.asn1_scan_len_rejects_non_der
#print axioms Asn1CheckedProof.asn1_scan_len_success_bounds_and_minimality
#print axioms Asn1CheckedProof.asn1_bool_valid_exact
#print axioms Asn1CheckedProof.asn1_null_valid_exact
#print axioms Asn1CheckedProof.asn1_int_valid_exact
#print axioms Asn1CheckedProof.asn1_bitstring_valid_exact
#print axioms Asn1CheckedProof.asn1_oid_valid_sound
#print axioms Asn1CheckedProof.asn1_utf8_step_sound
#print axioms Asn1CheckedProof.asn1_utf8_valid_iff_rfc3629
#print axioms Asn1CheckedProof.asn1_printable_char_exact
#print axioms Asn1CheckedProof.asn1_printable_valid_exact
#print axioms Asn1CheckedProof.asn1_ia5_valid_exact
#print axioms Asn1CheckedProof.asn1_days_in_month_exact
#print axioms Asn1CheckedProof.asn1_parse_2d_exact
#print axioms Asn1CheckedProof.asn1_utctime_valid_exact
#print axioms Asn1CheckedProof.asn1_gentime_valid_exact
#print axioms Asn1CheckedProof.asn1_prim_content_valid_exact
#print axioms Asn1CheckedProof.asn1_prim_content_valid_sound
#print axioms Asn1CheckedProof.asn1_slice_le_iff
#print axioms Asn1CheckedProof.asn1_stack_len_exact
#print axioms Asn1CheckedProof.asn1_validate_bounds_and_guards
#print axioms Asn1CheckedProof.asn1_validate_sound
#print axioms Asn1CheckedProof.asn1_walk_step_rejects_items_depth_set_and_prim
#print axioms Asn1CheckedProof.asn1_set_record_elem_exact
#print axioms Asn1CheckedProof.asn1_walk_loop_der_tree_sound
#print axioms Asn1CheckedProof.asn1_validate_der_tree_sound
#print axioms Asn1CheckedProof.asn1_valid_der_tree_sound
#print axioms Asn1CheckedProof.asn1_encode_len_roundtrip
#print axioms Asn1CheckedProof.asn1_encode_tlv_hdr_roundtrip
#print axioms Asn1CheckedProof.asn1_encode_bool_roundtrip
#print axioms Asn1CheckedProof.asn1_encode_null_roundtrip
#print axioms Asn1CheckedProof.asn1_i64_content_len_and_wire_size_exact
#print axioms Asn1CheckedProof.asn1_encode_i64_roundtrip
#print axioms Asn1CheckedProof.asn1_encode_checked_sound
#print axioms Asn1CheckedProof.asn1_encode_i64_guarded_61_correspondence
#print axioms Asn1CheckedProof.asn1_encode_i64_checked_guarded_61_correspondence
