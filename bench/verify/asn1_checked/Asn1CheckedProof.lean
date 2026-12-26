-- @alien-proof: proof-of-extracted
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
import AlienTypedPrelude
import AlienSimp
import Asn1CheckedExtracted

namespace Asn1CheckedProof
open AlienPrelude AlienTypedPrelude AlienSimp Asn1CheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Shared Byte-Buffer, Stack-Vector & Arithmetic Helpers -/

private theorem check_span_iff (n pos k : Int) : asn1_checked_check_span_typed n pos k = true <-> 0 <= n /\ 0 <= pos /\
    pos <= n /\ 0 <= k /\ k <= n - pos :=
  alien_check_span_iff n pos k

private theorem get_u8_eq (xs : List Int) (i : Int) (h0 : 0 <= i) (h1 : i < aU8VecLenTyped xs) :
    asn1_checked_get_u8_typed xs i = aU8VecRefTyped xs i :=
  alien_get_u8_in_bounds xs i h0 h1

private theorem get_u8_bounds (xs : List Int) (i : Int) : 0 <= asn1_checked_get_u8_typed xs i /\
    asn1_checked_get_u8_typed xs i <= 255 :=
  alien_get_u8_bounds xs i

private theorem put_u8_eq (xs : List Int) (wp b : Int) (h0 : 0 <= wp) (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 <= b) (hb1
    : b <= 255) : asn1_checked_put_u8_typed xs wp b = aU8VecSetTyped xs wp b :=
  alien_put_u8_eq xs wp b h0 h1 hb0 hb1

private theorem put_u8_len (xs : List Int) (wp b : Int) : aU8VecLenTyped (asn1_checked_put_u8_typed xs wp b) =
    aU8VecLenTyped xs :=
  alien_put_u8_len xs wp b

private theorem st_get_eq (st : List Int) (i : Int) (h0 : 0 <= i) (h1 : i < aI64VecLenTyped st) :
    asn1_checked_st_get_typed st i = aI64VecRefTyped st i := by
  unfold asn1_checked_st_get_typed; simp only [show ((decide (i >= 0)) && (decide (i < aI64VecLenTyped st))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, reduceDIte]

private theorem st_set_eq (st : List Int) (i v : Int) (h0 : 0 <= i) (h1 : i < aI64VecLenTyped st) :
    asn1_checked_st_set_typed st i v = aI64VecSetTyped st i v :=
  alien_put_i64_eq st i v h0 h1

private theorem st_set_len (st : List Int) (i v : Int) : aI64VecLenTyped (asn1_checked_st_set_typed st i v) =
    aI64VecLenTyped st :=
  alien_put_i64_len st i v

private theorem st_ret_len (st : List Int) (r : Int) : aI64VecLenTyped (asn1_checked_st_ret_typed st r) =
    aI64VecLenTyped st := by
  unfold asn1_checked_st_ret_typed; split
  . exact st_set_len st 0 r
  . rfl

private theorem st_ret_get0 (st : List Int) (r : Int) (hlen : 0 < aI64VecLenTyped st) : asn1_checked_st_get_typed
    (asn1_checked_st_ret_typed st r) 0 = r := by
  unfold asn1_checked_st_ret_typed; simp only [show aI64VecLenTyped st > 0 by omega, reduceDIte]
  rw [st_set_eq st 0 r (by omega) hlen, st_get_eq _ 0 (by omega) (by rw [alien_i64Len_set]; omega),
    alien_i64Ref_set_same st 0 r (by omega) hlen]

private theorem st_cont_len (st : List Int) (npos ndepth nrem : Int) : aI64VecLenTyped (asn1_checked_st_cont_typed st
    npos ndepth nrem) = aI64VecLenTyped st := by
  unfold asn1_checked_st_cont_typed; dsimp only; rw [st_set_len, st_set_len, st_set_len, st_set_len]

private theorem push_frame_len (st : List Int) (d fend is_set ps pe : Int) : aI64VecLenTyped
    (asn1_checked_push_frame_typed st d fend is_set ps pe) = aI64VecLenTyped st := by
  unfold asn1_checked_push_frame_typed; dsimp only; rw [st_set_len, st_set_len, st_set_len, st_set_len]

private theorem set_record_elem_len (st : List Int) (base pos eend : Int) : aI64VecLenTyped
    (asn1_checked_set_record_elem_typed st base pos eend) = aI64VecLenTyped st := by
  unfold asn1_checked_set_record_elem_typed; split
  . rw [st_set_len, st_set_len]
  . rfl

private theorem push_child_frame_len (st : List Int) (d eend : Int) (ss : Bool) (cls tag : Int) : aI64VecLenTyped
    (asn1_checked_push_child_frame_typed st d eend ss cls tag) = aI64VecLenTyped st := by
  unfold asn1_checked_push_child_frame_typed; exact push_frame_len _ _ _ _ _ _

/-! ## Section 1: Independent Textbook ITU-T X.690 DER & RFC 3629 Specifications -/

/-- Independent textbook ITU-T X.680 Table 1 / X.690 Sec. 10.2 universal tag P/C classification
    (strict DER X.509 profile: universal tags `1..30` excluding reserved `15`; tags `0` and `> 30` fail closed). -/
def x690UniversalPcOkSpec (cls tag : Int) (pc : Bool) : Prop :=
  if Ne cls 0 then True
  else if tag = 8 \/ tag = 11 \/ tag = 16 \/ tag = 17 \/ tag = 29 then pc = true
  else if (1 <= tag /\ tag <= 7) \/ tag = 9 \/ tag = 10 \/
          (12 <= tag /\ tag <= 14) \/ (18 <= tag /\ tag <= 28) \/ tag = 30 then pc = false
  else False

/-- Independent textbook 2-digit ASCII decimal parser: returns `10*(b0 - 48) + (b1 - 48)`
    iff both bytes are ASCII decimal digits `'0'..'9'` (`48..57`), else `-1`. -/
def parse2dSpec (buf : List Int) (pos : Int) : Int :=
  let b0 := asn1_checked_get_u8_typed buf pos
  let b1 := asn1_checked_get_u8_typed buf (pos + 1)
  if (48 <= b0 /\ b0 <= 57) /\ (48 <= b1 /\ b1 <= 57) then
    10 * (b0 - 48) + (b1 - 48)
  else -1

/-- Independent ITU-T X.690 DER minimal definite length byte width (`1..5`), or `0` outside `0..2^31-1`. -/
def x690LenSizeSpec (n : Int) : Int :=
  if n < 0 \/ n > 2147483647 then 0
  else if n < 128 then 1
  else if n < 256 then 2
  else if n < 65536 then 3
  else if n < 16777216 then 4
  else 5

/-- Independent Gregorian leap-year rule. -/
def x690GregorianLeap (year : Int) : Prop :=
  (year % 4 = 0 /\ Ne (year % 100) (0)) \/ year % 400 = 0

/-- Independent Gregorian calendar month length (`0` for invalid months outside `1..12`). -/
def x690DaysInMonth (year month : Int) : Int :=
  if month = 1 \/ month = 3 \/ month = 5 \/ month = 7 \/ month = 8 \/ month = 10 \/ month = 12 then 31
  else if month = 4 \/ month = 6 \/ month = 9 \/ month = 11 then 30
  else if month = 2 then
    if (year % 4 = 0 /\ Ne (year % 100) (0)) \/ year % 400 = 0 then 29 else 28
  else 0

/-- Independent ITU-T X.680 Table 10 PrintableString character set. -/
def x690PrintableCharSpec (b : Int) : Prop :=
  (65 <= b /\ b <= 90) \/ (97 <= b /\ b <= 122) \/ (48 <= b /\ b <= 57) \/
  b = 32 \/ b = 39 \/ b = 40 \/ b = 41 \/ b = 43 \/ b = 44 \/
  b = 45 \/ b = 46 \/ b = 47 \/ b = 58 \/ b = 61 \/ b = 63

/-- Independent textbook RFC 3629 Section 4 continuation byte (`0x80..0xBF`). -/
def rfc3629Tail (b : Int) : Prop := 128 <= b /\ b <= 191

/-- Independent textbook RFC 3629 Section 4 UTF-8 grammar. -/
inductive Rfc3629Valid : List Int -> Prop where
  | nil : Rfc3629Valid []
  | one {b0 : Int} {rest : List Int} :
      0 <= b0 -> b0 <= 127 ->
      Rfc3629Valid rest -> Rfc3629Valid (b0 :: rest)
  | two {b0 b1 : Int} {rest : List Int} :
      194 <= b0 -> b0 <= 223 -> rfc3629Tail b1 ->
      Rfc3629Valid rest -> Rfc3629Valid (b0 :: b1 :: rest)
  | three_e0 {b1 b2 : Int} {rest : List Int} :
      160 <= b1 -> b1 <= 191 -> rfc3629Tail b2 ->
      Rfc3629Valid rest -> Rfc3629Valid (224 :: b1 :: b2 :: rest)
  | three_mid {b0 b1 b2 : Int} {rest : List Int} :
      ((225 <= b0 /\ b0 <= 236) \/ (238 <= b0 /\ b0 <= 239)) ->
      rfc3629Tail b1 -> rfc3629Tail b2 ->
      Rfc3629Valid rest -> Rfc3629Valid (b0 :: b1 :: b2 :: rest)
  | three_ed {b1 b2 : Int} {rest : List Int} :
      128 <= b1 -> b1 <= 159 -> rfc3629Tail b2 ->
      Rfc3629Valid rest -> Rfc3629Valid (237 :: b1 :: b2 :: rest)
  | four_f0 {b1 b2 b3 : Int} {rest : List Int} :
      144 <= b1 -> b1 <= 191 -> rfc3629Tail b2 -> rfc3629Tail b3 ->
      Rfc3629Valid rest -> Rfc3629Valid (240 :: b1 :: b2 :: b3 :: rest)
  | four_mid {b0 b1 b2 b3 : Int} {rest : List Int} :
      241 <= b0 -> b0 <= 243 ->
      rfc3629Tail b1 -> rfc3629Tail b2 -> rfc3629Tail b3 ->
      Rfc3629Valid rest -> Rfc3629Valid (b0 :: b1 :: b2 :: b3 :: rest)
  | four_f4 {b1 b2 b3 : Int} {rest : List Int} :
      128 <= b1 -> b1 <= 143 -> rfc3629Tail b2 -> rfc3629Tail b3 ->
      Rfc3629Valid rest -> Rfc3629Valid (244 :: b1 :: b2 :: b3 :: rest)

/-- Pure byte slice `buf[pos..pos+n)` using wrapped `u8` semantics. -/
def bufSlice (buf : List Int) (pos : Int) : Nat -> List Int
  | 0 => []
  | n + 1 => asn1_checked_get_u8_typed buf pos :: bufSlice buf (pos + 1) n

/-- Independent textbook lexicographical order on byte lists (DER SET OF Sec. 11.6). -/
inductive SliceLexLe : List Int -> List Int -> Prop where
  | nil_left (ys : List Int) : SliceLexLe [] ys
  | lt_head {x y : Int} {xs ys : List Int} : x < y -> SliceLexLe (x :: xs) (y :: ys)
  | eq_head {x : Int} {xs ys : List Int} : SliceLexLe xs ys -> SliceLexLe (x :: xs) (x :: ys)

/-- Pure big-endian unsigned byte-list value. -/
def beUintVal (acc : Int) : List Int -> Int
  | [] => acc
  | b :: rest => beUintVal (acc * 256 + b) rest

/-- Independent textbook two's-complement signed integer value of a non-empty big-endian byte list. -/
def decodeTwosComp : List Int -> Int
  | [] => 0
  | b0 :: rest =>
      let u := beUintVal b0 rest
      if b0 >= 128 then u - (256 : Int) ^ (rest.length + 1) else u

/-! ## Section 2: ITU-T X.690 DER Tag Header Decoding -/

theorem asn1_universal_pc_ok_exact (cls tag : Int) (pc : Bool) : asn1_checked_asn1_universal_pc_ok_p_typed cls tag pc =
    true <-> x690UniversalPcOkSpec cls tag pc := by
  grind [asn1_checked_asn1_universal_pc_ok_p_typed, x690UniversalPcOkSpec, alien_fdiv_pos_eq, alien_fmod_pos_eq]

theorem asn1_universal_pc_ok_iff (cls tag : Int) (pc : Bool) : asn1_checked_asn1_universal_pc_ok_p_typed cls tag pc =
    true <-> x690UniversalPcOkSpec cls tag pc := by
  grind [asn1_checked_asn1_universal_pc_ok_p_typed, x690UniversalPcOkSpec, alien_fdiv_pos_eq, alien_fmod_pos_eq]

theorem asn1_scan_tag_rejects_bad_bounds_and_empty (buf : List Int) (pos endv : Int) : ((pos < 0 \/ endv < 0 \/ pos >
    endv \/ endv > aU8VecLenTyped buf) -> asn1_checked_asn1_scan_tag_typed buf pos endv =
    Asn1CheckedAsn1tagres.asn1_checked_asn1tagres 0 false 0 (-1) (-1)) /\ ((0 <= pos /\ pos = endv /\ endv <=
    aU8VecLenTyped buf) -> asn1_checked_asn1_scan_tag_typed buf pos endv = Asn1CheckedAsn1tagres.asn1_checked_asn1tagres
    0 false 0 (-1) (-2)) := by
  grind [asn1_checked_asn1_scan_tag_typed, asn1_checked_asn1_universal_pc_ok_p_typed, asn1_checked_get_u8_typed,
    asn1_checked_scan_high_tag_next_typed, asn1_checked_scan_high_tag_val_typed, asn1_checked_scan_tag_next_typed,
    asn1_checked_scan_tag_val_typed, alien_fdiv_pos_eq, alien_fmod_pos_eq]

theorem asn1_scan_tag_short_form_exact (buf : List Int) (pos endv : Int) (hpos : 0 <= pos) (hlt : pos < endv) (hend :
    endv <= aU8VecLenTyped buf) (hlow : asn1_checked_get_u8_typed buf pos % 32 < 31) :
    let b0 := asn1_checked_get_u8_typed buf pos; let cls := b0 / 64; let pc := decide ((b0 / 32) % 2 = 1);
    let low := b0 % 32; let r := asn1_checked_asn1_scan_tag_typed buf pos endv; (x690UniversalPcOkSpec cls low pc -> r =
    Asn1CheckedAsn1tagres.asn1_checked_asn1tagres cls pc low (pos + 1) 0) /\ (Not (x690UniversalPcOkSpec cls low pc) ->
    r = Asn1CheckedAsn1tagres.asn1_checked_asn1tagres 0 false 0 (-1) (-4)) := by
  grind (splits := 40) [asn1_checked_asn1_scan_tag_typed, asn1_checked_asn1_universal_pc_ok_p_typed,
    asn1_checked_get_u8_typed, asn1_checked_scan_high_tag_next_typed, asn1_checked_scan_high_tag_val_typed,
    asn1_checked_scan_tag_next_typed, asn1_checked_scan_tag_val_typed, x690UniversalPcOkSpec, alien_fdiv_pos_eq,
    alien_fmod_pos_eq]

private theorem scan_high_tag_next_bounds (buf : List Int) (pos endv cls : Int) (pc : Bool) (hpos : 0 <= pos) :
    let nx := asn1_checked_scan_high_tag_next_typed buf pos endv cls pc; nx < 0 \/ (pos < nx /\ nx <= endv /\ nx <= pos
    + 4 /\ 0 <= asn1_checked_scan_high_tag_val_typed buf pos endv /\ x690UniversalPcOkSpec cls
    (asn1_checked_scan_high_tag_val_typed buf pos endv) pc) := by
  dsimp only; have := get_u8_bounds buf pos; have := get_u8_bounds buf (pos + 1); have := get_u8_bounds buf (pos + 2)
  have := get_u8_bounds buf (pos + 3)
  grind (splits := 40) [asn1_checked_scan_high_tag_next_typed, asn1_checked_scan_high_tag_val_typed,
    asn1_universal_pc_ok_exact]

theorem asn1_scan_tag_high_form_minimal_and_bounds (buf : List Int) (pos endv : Int) :
    -- 1. High-tag minimal base-128 rejections (leading 0x80 and non-minimal < 31)
    ((0 <= pos /\ pos + 1 < endv /\ endv <= aU8VecLenTyped buf /\
      asn1_checked_get_u8_typed buf pos % 32 = 31 /\
      (asn1_checked_get_u8_typed buf (pos + 1) = 128 \/ asn1_checked_get_u8_typed buf (pos + 1) < 31)) ->
      asn1_checked_asn1_scan_tag_typed buf pos endv =
        Asn1CheckedAsn1tagres.asn1_checked_asn1tagres 0 false 0 (-1) (-4)) /\
    -- 2. Truncated high-tag (no continuation octet) returns -2
    ((0 <= pos /\ pos + 1 = endv /\ endv <= aU8VecLenTyped buf /\
      asn1_checked_get_u8_typed buf pos % 32 = 31) ->
      asn1_checked_asn1_scan_tag_typed buf pos endv =
        Asn1CheckedAsn1tagres.asn1_checked_asn1tagres 0 false 0 (-1) (-2)) /\
    -- 3. Universal soundness & bounds on any successful scan_tag
    (forall cls pc tag nx,
      asn1_checked_asn1_scan_tag_typed buf pos endv =
        Asn1CheckedAsn1tagres.asn1_checked_asn1tagres cls pc tag nx 0 ->
      0 <= pos /\ pos < nx /\ nx <= endv /\ nx <= pos + 5 /\ endv <= aU8VecLenTyped buf /\
      0 <= cls /\ cls <= 3 /\ 0 <= tag /\ x690UniversalPcOkSpec cls tag pc) := by
  have := get_u8_bounds buf pos; have := get_u8_bounds buf (pos + 1)
  grind (splits := 40) [asn1_checked_asn1_scan_tag_typed, asn1_checked_scan_tag_next_typed,
    asn1_checked_scan_tag_val_typed, asn1_checked_scan_high_tag_next_typed, asn1_universal_pc_ok_exact,
    scan_high_tag_next_bounds, alien_fdiv_pos_eq, alien_fmod_pos_eq]

/-! ## Section 3: ITU-T X.690 DER Definite Minimal Length Scanner -/

theorem asn1_len_size_exact (n : Int) : asn1_checked_asn1_len_size_typed n = x690LenSizeSpec n := by
  grind [asn1_checked_asn1_len_size_typed, x690LenSizeSpec, alien_fdiv_pos_eq, alien_fmod_pos_eq]

theorem asn1_scan_len_short_form_exact (buf : List Int) (pos endv : Int) (hpos : 0 <= pos) (hlt : pos < endv) (hend :
    endv <= aU8VecLenTyped buf) (hshort : asn1_checked_get_u8_typed buf pos < 128) :
    let b0 := asn1_checked_get_u8_typed buf pos; let r := asn1_checked_asn1_scan_len_typed buf pos endv; (b0 <= endv -
    (pos + 1) -> r = Asn1CheckedAsn1lenres.asn1_checked_asn1lenres b0 (pos + 1) 0) /\ (b0 > endv - (pos + 1) -> r =
    Asn1CheckedAsn1lenres.asn1_checked_asn1lenres 0 (-1) (-3)) := by
  grind [asn1_checked_asn1_scan_len_typed, asn1_checked_get_u8_typed, asn1_checked_scan_len_next_typed,
    asn1_checked_scan_len_val_typed, alien_fdiv_pos_eq, alien_fmod_pos_eq]

theorem asn1_scan_len_rejects_non_der (buf : List Int) (pos endv : Int) :
    -- 1. Bad bounds -> -1
    ((pos < 0 \/ endv < 0 \/ pos > endv \/ endv > aU8VecLenTyped buf) ->
      asn1_checked_asn1_scan_len_typed buf pos endv =
        Asn1CheckedAsn1lenres.asn1_checked_asn1lenres 0 (-1) (-1)) /\
    -- 2. Empty -> -2
    ((0 <= pos /\ pos = endv /\ endv <= aU8VecLenTyped buf) ->
      asn1_checked_asn1_scan_len_typed buf pos endv =
        Asn1CheckedAsn1lenres.asn1_checked_asn1lenres 0 (-1) (-2)) /\
    -- 3. Indefinite 0x80 or reserved 0xFF or k > 4 -> -5
    ((0 <= pos /\ pos < endv /\ endv <= aU8VecLenTyped buf /\
      (asn1_checked_get_u8_typed buf pos = 128 \/
       asn1_checked_get_u8_typed buf pos = 255 \/
       asn1_checked_get_u8_typed buf pos > 132)) ->
      asn1_checked_asn1_scan_len_typed buf pos endv =
        Asn1CheckedAsn1lenres.asn1_checked_asn1lenres 0 (-1) (-5)) /\
    -- 4. Truncated long-form -> -2
    ((0 <= pos /\ pos < endv /\ endv <= aU8VecLenTyped buf /\
      129 <= asn1_checked_get_u8_typed buf pos /\ asn1_checked_get_u8_typed buf pos <= 132 /\
      endv - (pos + 1) < asn1_checked_get_u8_typed buf pos - 128) ->
      asn1_checked_asn1_scan_len_typed buf pos endv =
        Asn1CheckedAsn1lenres.asn1_checked_asn1lenres 0 (-1) (-2)) /\
    -- 5. Leading zero, 4-byte >= 2^31, or non-minimal 1-byte < 128 -> -5
    ((0 <= pos /\ pos < endv /\ endv <= aU8VecLenTyped buf /\
      129 <= asn1_checked_get_u8_typed buf pos /\ asn1_checked_get_u8_typed buf pos <= 132 /\
      endv - (pos + 1) >= asn1_checked_get_u8_typed buf pos - 128 /\
      (asn1_checked_get_u8_typed buf (pos + 1) = 0 \/
       (asn1_checked_get_u8_typed buf pos = 132 /\ asn1_checked_get_u8_typed buf (pos + 1) >= 128) \/
       (asn1_checked_get_u8_typed buf pos = 129 /\ asn1_checked_get_u8_typed buf (pos + 1) < 128))) ->
      asn1_checked_asn1_scan_len_typed buf pos endv =
        Asn1CheckedAsn1lenres.asn1_checked_asn1lenres 0 (-1) (-5)) := by
  grind (splits := 40) [asn1_checked_asn1_scan_len_typed, asn1_checked_get_u8_typed,
    asn1_checked_scan_len_next_typed, asn1_checked_scan_len_val_typed, alien_fdiv_pos_eq, alien_fmod_pos_eq]

theorem asn1_scan_len_success_bounds_and_minimality (buf : List Int) (pos endv len nx : Int) (hres :
    asn1_checked_asn1_scan_len_typed buf pos endv = Asn1CheckedAsn1lenres.asn1_checked_asn1lenres len nx 0) : 0 <= pos
    /\ pos < nx /\ nx <= endv /\ endv <= aU8VecLenTyped buf /\ 0 <= len /\ len <= 2147483647 /\ len <= endv - nx /\ nx -
    pos = x690LenSizeSpec len := by
  have := get_u8_bounds buf pos; have := get_u8_bounds buf (pos + 1); have := get_u8_bounds buf (pos + 2)
  have := get_u8_bounds buf (pos + 3); have := get_u8_bounds buf (pos + 4)
  grind (splits := 40) [asn1_checked_asn1_scan_len_typed, asn1_checked_scan_len_next_typed,
    asn1_checked_scan_len_val_typed, x690LenSizeSpec]

/-! ## Section 4: Universal Primitive Content Validators (ITU-T X.690 Sec. 11 & RFC 3629) -/

theorem asn1_bool_valid_exact (buf : List Int) (pos n : Int) : asn1_checked_asn1_bool_valid_p_typed buf pos n = true <->
    n = 1 /\ 0 <= pos /\ pos + 1 <= aU8VecLenTyped buf /\ (asn1_checked_get_u8_typed buf pos = 0 \/
    asn1_checked_get_u8_typed buf pos = 255) := by
  grind [asn1_checked_asn1_bool_valid_p_typed, asn1_checked_check_span_typed, asn1_checked_get_u8_typed,
    alien_fdiv_pos_eq, alien_fmod_pos_eq]

theorem asn1_null_valid_exact (buf : List Int) (pos n : Int) : asn1_checked_asn1_null_valid_p_typed buf pos n = true <->
    n = 0 /\ 0 <= pos /\ pos <= aU8VecLenTyped buf := by
  grind [asn1_checked_asn1_null_valid_p_typed, asn1_checked_check_span_typed, alien_fdiv_pos_eq, alien_fmod_pos_eq]

theorem asn1_int_valid_exact (buf : List Int) (pos n : Int) : asn1_checked_asn1_int_valid_p_typed buf pos n = true <-> 1
    <= n /\ 0 <= pos /\ pos + n <= aU8VecLenTyped buf /\ (n = 1 \/ (Not (asn1_checked_get_u8_typed buf pos = 0 /\
    asn1_checked_get_u8_typed buf (pos + 1) < 128) /\ Not (asn1_checked_get_u8_typed buf pos = 255 /\
    asn1_checked_get_u8_typed buf (pos + 1) >= 128))) := by
  grind [asn1_checked_asn1_int_valid_p_typed, asn1_checked_check_span_typed, asn1_checked_get_u8_typed,
    alien_fdiv_pos_eq, alien_fmod_pos_eq]

theorem asn1_bitstring_valid_exact (buf : List Int) (pos n : Int) : asn1_checked_asn1_bitstring_valid_p_typed buf pos n
    = true <-> 1 <= n /\ 0 <= pos /\ pos + n <= aU8VecLenTyped buf /\ let unused := asn1_checked_get_u8_typed buf pos;
    let last := asn1_checked_get_u8_typed buf (pos + (n - 1)); unused <= 7 /\ (n = 1 -> unused = 0) /\ (n > 1 -> unused
    > 0 -> last % ((2 : Int) ^ unused.toNat) = 0) := by
  unfold asn1_checked_asn1_bitstring_valid_p_typed; have hln := alien_u8Len_nonneg buf
  have hub := get_u8_bounds buf pos; dsimp only; by_cases hn : n < 1
  . simp only [hn, reduceDIte, Bool.false_eq_true, false_iff]; omega
  . simp only [hn, reduceDIte]; by_cases hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = true
    . have hs := (check_span_iff _ _ _).1 hsp; simp only [hsp, Bool.not_true, Bool.false_eq_true, reduceDIte]
      by_cases hu7 : asn1_checked_get_u8_typed buf pos > 7
      . simp only [hu7, reduceDIte, Bool.false_eq_true, false_iff]; omega
      . simp only [hu7, reduceDIte]; by_cases hn1 : n = 1
        . simp only [hn1, reduceDIte, decide_eq_true_eq]
          exact (.intro (fun h => (.intro (by omega) (.intro hs.2.1 (.intro (by omega) (.intro (by omega) (.intro (fun _
              => h) (fun hgt => by omega))))))) (fun h => h.2.2.2.2.1 trivial))
        . simp only [hn1, reduceDIte]; by_cases hu0 : asn1_checked_get_u8_typed buf pos = 0
          . simp only [hu0, reduceDIte, true_iff]
            exact (.intro (by omega) (.intro hs.2.1 (.intro (by omega) (.intro (by omega) (.intro (fun h1 => False.elim
                h1) (fun _ hgt => by omega))))))
          . simp only [hu0, reduceDIte]; generalize hu_eq : asn1_checked_get_u8_typed buf pos = u
            rw [hu_eq] at hub hu7 hu0
            have hur : u = 1 \/ u = 2 \/ u = 3 \/ u = 4 \/ u = 5 \/ u = 6 \/ u = 7 := by omega
            have hmod : forall d : Int, 0 <= d -> Int.fmod (asn1_checked_get_u8_typed buf (pos + (n - 1))) d =
                asn1_checked_get_u8_typed buf (pos + (n - 1)) % d := fun d hd => alien_fmod_pos_eq _ d hd
            have hp1 : (2 : Int) ^ (1 : Int).toNat = 2 := by decide
            have hp2 : (2 : Int) ^ (2 : Int).toNat = 4 := by decide
            have hp3 : (2 : Int) ^ (3 : Int).toNat = 8 := by decide
            have hp4 : (2 : Int) ^ (4 : Int).toNat = 16 := by decide
            have hp5 : (2 : Int) ^ (5 : Int).toNat = 32 := by decide
            have hp6 : (2 : Int) ^ (6 : Int).toNat = 64 := by decide
            have hp7 : (2 : Int) ^ (7 : Int).toNat = 128 := by decide
            rcases hur with rfl | rfl | rfl | rfl | rfl | rfl | rfl; all_goals
              simp only [show Not ((2 : Int) = 1) by decide, show Not ((3 : Int) = 1) by decide, show Not ((3 : Int) =
                  2) by decide,
                         show Not ((4 : Int) = 1) by decide, show Not ((4 : Int) = 2) by decide, show Not ((4 : Int) =
                             3) by decide,
                         show Not ((5 : Int) = 1) by decide, show Not ((5 : Int) = 2) by decide, show Not ((5 : Int) =
                             3) by decide, show Not ((5 : Int) = 4) by decide,
                         show Not ((6 : Int) = 1) by decide, show Not ((6 : Int) = 2) by decide, show Not ((6 : Int) =
                             3) by decide, show Not ((6 : Int) = 4) by decide, show Not ((6 : Int) = 5) by decide,
                         show Not ((7 : Int) = 1) by decide, show Not ((7 : Int) = 2) by decide, show Not ((7 : Int) =
                             3) by decide, show Not ((7 : Int) = 4) by decide, show Not ((7 : Int) = 5) by decide, show
                             Not ((7 : Int) = 6) by decide,
                         reduceDIte, decide_eq_true_eq, hp1, hp2, hp3, hp4, hp5, hp6, hp7]
              rw [hmod _ (by omega)]; constructor
              . intro h
                refine (.intro (by omega) (.intro hs.2.1 (.intro (by omega) (.intro (by omega) (.intro (fun h1 =>
                    False.elim h1) (fun _ _ => h))))))
              . intro h; exact h.2.2.2.2.2 (by omega) (by omega)
    . simp only [show asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = false by
                   cases h : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n
                   . rfl
                   . exact False.elim (hsp h),
                 Bool.not_false, reduceDIte, Bool.false_eq_true, false_iff]
      intro (.intro h1 (.intro h2 (.intro h3 _)))
      exact hsp ((check_span_iff _ _ _).2 (.intro hln (.intro h2 (.intro (by omega) (.intro (by omega) (by omega))))))

theorem asn1_oid_valid_sound (buf : List Int) (pos n : Int) (hok : asn1_checked_asn1_oid_valid_p_typed buf pos n = true)
    : 1 <= n /\ 0 <= pos /\ pos + n <= aU8VecLenTyped buf /\ asn1_checked_get_u8_typed buf (pos + n - 1) < 128 /\ Ne
    (asn1_checked_get_u8_typed buf pos) (128) /\ (forall i, pos <= i -> i + 1 < pos + n -> asn1_checked_get_u8_typed buf
    i < 128 -> Ne (asn1_checked_get_u8_typed buf (i + 1)) (128)) /\ (forall i, pos <= i -> i + 9 <= pos + n -> exists k,
    0 <= k /\ k < 9 /\ asn1_checked_get_u8_typed buf (i + k) < 128) := by
  have oid_loop_sound : forall (m : Nat) (buf : List Int) (pos endv arcLen : Int) (hrem : (m : Int) >= 0),
      asn1_checked_oid_valid_loop_typed buf pos endv arcLen (m : Int) hrem = true ->
      0 <= arcLen -> arcLen <= 8 ->
      pos <= endv /\
      (pos < endv -> asn1_checked_get_u8_typed buf (endv - 1) < 128) /\
      (pos < endv -> arcLen = 0 -> Ne (asn1_checked_get_u8_typed buf pos) (128)) /\
      (forall i, pos <= i -> i + 1 < endv ->
        asn1_checked_get_u8_typed buf i < 128 -> Ne (asn1_checked_get_u8_typed buf (i + 1)) (128)) /\
      (pos + (9 - arcLen) <= endv ->
        exists k, 0 <= k /\ k < 9 - arcLen /\ asn1_checked_get_u8_typed buf (pos + k) < 128) /\
      (forall i, pos <= i -> i + 9 <= endv ->
        exists k, 0 <= k /\ k < 9 /\ asn1_checked_get_u8_typed buf (i + k) < 128) := by
    intro m; induction m with
    | zero =>
      intro buf pos endv arcLen hrem hok harc harc8; rw [asn1_checked_oid_valid_loop_typed] at hok
      by_cases heq : pos = endv
      . subst heq; simp only [reduceDIte, decide_eq_true_eq] at hok
        refine (.intro (by omega) (.intro (fun h => by omega) (.intro (fun h => by omega) (.intro (fun _ _ _
            => by omega) (.intro (fun h => by omega) (fun _ _ _ => by omega))))))
      . simp only [heq, show ((0 : Nat) : Int) <= 0 by omega, reduceDIte] at hok; cases hok
    | succ m ih =>
      intro buf pos endv arcLen hrem hok harc harc8; rw [asn1_checked_oid_valid_loop_typed] at hok
      by_cases heq : pos = endv
      . subst heq; simp only [reduceDIte, decide_eq_true_eq] at hok
        refine (.intro (by omega) (.intro (fun h => by omega) (.intro (fun h => by omega) (.intro (fun _ _ _
            => by omega) (.intro (fun h => by omega) (fun _ _ _ => by omega))))))
      . simp only [heq, show Not (((m + 1 : Nat) : Int) <= 0) by omega, reduceDIte] at hok
        by_cases hlead : (decide (arcLen = 0) && decide (asn1_checked_get_u8_typed buf pos = 128)) = true
        . simp only [hlead, reduceDIte] at hok; cases hok
        . simp only [show (decide (arcLen = 0) && decide (asn1_checked_get_u8_typed buf pos = 128)) = false by
                       cases h : (decide (arcLen = 0) && decide (asn1_checked_get_u8_typed buf pos = 128))
                       . rfl
                       . exact False.elim (hlead h),
                     Bool.false_eq_true, reduceDIte] at hok
          have hnot128 : arcLen = 0 -> Ne (asn1_checked_get_u8_typed buf pos) (128) := by
            intro h0 h128; apply hlead; simp only [Bool.and_eq_true, decide_eq_true_eq]; exact (.intro h0 h128)
          by_cases hlt128 : asn1_checked_get_u8_typed buf pos < 128
          . simp only [hlt128, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, reduceDIte] at hok
            have hrec := ih buf (pos + 1) endv 0 (by omega) hok (by omega) (by omega)
            refine (.intro (by omega) (.intro ?_ (.intro (fun _ h0 => hnot128 h0) (.intro ?_ (.intro ?_ ?_)))))
            . intro hlt; by_cases h1 : pos + 1 = endv
              . rw [show endv - 1 = pos by omega]; exact hlt128
              . exact hrec.2.1 (by omega)
            . intro i hi0 hi1 hlt; by_cases hip : i = pos
              . subst hip; exact hrec.2.2.1 (by omega) rfl
              . exact hrec.2.2.2.1 i (by omega) hi1 hlt
            . intro hspan; exact (.intro 0 (.intro (by omega) (.intro (by omega) (by rw [Int.add_zero]; exact hlt128))))
            . intro i hi0 hi9; by_cases hip : i = pos
              . subst hip; exact (.intro 0 (.intro (by omega) (.intro (by omega) (by rw [Int.add_zero]; exact hlt128))))
              . exact hrec.2.2.2.2.2 i (by omega) hi9
          . simp only [hlt128, reduceDIte] at hok; by_cases h8 : arcLen >= 8
            . simp only [h8, reduceDIte] at hok; cases hok
            . simp only [h8, reduceDIte] at hok; by_cases hend1 : pos + 1 >= endv
              . simp only [hend1, reduceDIte] at hok; cases hok
              . simp only [hend1, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, reduceDIte] at hok
                have hrec := ih buf (pos + 1) endv (arcLen + 1) (by omega) hok (by omega) (by omega)
                refine (.intro (by omega) (.intro (fun _ => hrec.2.1 (by omega)) (.intro (fun _ h0 => hnot128 h0)
                    (.intro ?_ (.intro ?_ ?_)))))
                . intro i hi0 hi1 hlt; by_cases hip : i = pos
                  . subst hip; exact False.elim (hlt128 hlt)
                  . exact hrec.2.2.2.1 i (by omega) hi1 hlt
                . intro hspan; have (.intro k (.intro hk0 (.intro hklt hbk))) := hrec.2.2.2.2.1 (by omega)
                  exact (.intro (k + 1) (.intro (by omega) (.intro (by omega)
                      (by rw [show pos + (k + 1) = pos + 1 + k by omega]; exact hbk))))
                . intro i hi0 hi9; by_cases hip : i = pos
                  . subst hip; have (.intro k (.intro hk0 (.intro hklt hbk))) := hrec.2.2.2.2.1 (by omega)
                    exact (.intro (k + 1) (.intro (by omega) (.intro (by omega)
                        (by rw [show i + (k + 1) = i + 1 + k by omega]; exact hbk))))
                  . exact hrec.2.2.2.2.2 i (by omega) hi9
  unfold asn1_checked_asn1_oid_valid_p_typed at hok; by_cases hn : n < 1
  . simp only [hn, reduceDIte] at hok; cases hok
  . simp only [hn, reduceDIte] at hok; by_cases hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = true
    . simp only [hsp, Bool.not_true, Bool.false_eq_true, reduceDIte] at hok; have hs := (check_span_iff _ _ _).1 hsp
      have hmn : (n.toNat : Int) = n := by omega
      have hloop : asn1_checked_oid_valid_loop_typed buf pos (pos + n) 0 (n.toNat : Int) (by omega) = true := by
        rw [show asn1_checked_oid_valid_loop_typed buf pos (pos + n) 0 (n.toNat : Int) (by omega) =
                asn1_checked_oid_valid_loop_typed buf pos (pos + n) 0 n (by omega) by congr 1]
        exact hok
      have h := oid_loop_sound n.toNat buf pos (pos + n) 0 (by omega) hloop (by omega) (by omega)
      exact (.intro (by omega) (.intro hs.2.1 (.intro (by omega) (.intro (h.2.1 (by omega)) (.intro (h.2.2.1 (by omega)
          rfl) (.intro h.2.2.2.1 h.2.2.2.2.2))))))
    . simp only [show asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = false by
                   cases h : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n
                   . rfl
                   . exact False.elim (hsp h),
                 Bool.not_false, reduceDIte] at hok
      cases hok

private theorem bufSlice_cons_step (buf : List Int) (pos : Int) (k : Nat) : bufSlice buf pos (k + 1) =
    asn1_checked_get_u8_typed buf pos :: bufSlice buf (pos + 1) k := rfl

/-- Flatten a Boolean `if c then b else false` guard into a conjunction. -/
private theorem ite_false_true {c : Prop} [Decidable c] {b : Bool} : ((if c then b else false) = true) = (c /\ b = true)
    := by
  by_cases h : c <;> simp [h]

/-- RFC 3629 width-`w` character classification of the bytes at `pos` (mirrors `asn1_utf8_step_sound`). -/
private def utf8CharOk (buf : List Int) (pos w : Int) : Prop :=
  let b0 := asn1_checked_get_u8_typed buf pos
  let b1 := asn1_checked_get_u8_typed buf (pos + 1)
  let b2 := asn1_checked_get_u8_typed buf (pos + 2)
  let b3 := asn1_checked_get_u8_typed buf (pos + 3)
  (w = 1 /\ 0 <= b0 /\ b0 <= 127) \/ (w = 2 /\ 194 <= b0 /\ b0 <= 223 /\ 128 <= b1 /\ b1 <= 191) \/
  (w = 3 /\ 128 <= b2 /\ b2 <= 191 /\ ((b0 = 224 /\ 160 <= b1 /\ b1 <= 191) \/
    (((225 <= b0 /\ b0 <= 236) \/ (238 <= b0 /\ b0 <= 239)) /\ 128 <= b1 /\ b1 <= 191) \/
    (b0 = 237 /\ 128 <= b1 /\ b1 <= 159))) \/
  (w = 4 /\ 128 <= b2 /\ b2 <= 191 /\ 128 <= b3 /\ b3 <= 191 /\ ((b0 = 240 /\ 144 <= b1 /\ b1 <= 191) \/
    (241 <= b0 /\ b0 <= 243 /\ 128 <= b1 /\ b1 <= 191) \/ (b0 = 244 /\ 128 <= b1 /\ b1 <= 143)))

/-- One accepted `utf8-valid-loop` step of width `w` from an in-bounds, non-final position. -/
private theorem loop_step_eq (buf : List Int) (pos endv rem : Int) (hrem : rem >= 0) (h1 : 0 <= pos) (h2 : pos < endv)
    (h3 : endv <= aU8VecLenTyped buf) (h4 : 1 <= rem) (w : Int) (hw : 0 < w) (hs : asn1_checked_utf8_step_typed buf pos
    endv = w) : asn1_checked_utf8_valid_loop_typed buf pos endv rem hrem = asn1_checked_utf8_valid_loop_typed buf (pos +
    w) endv (rem - 1) (by omega) := by
  have hb : ((decide (pos < 0) || decide (pos > endv)) || decide (pos >= aU8VecLenTyped buf)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  rw [asn1_checked_utf8_valid_loop_typed]
  simp only [show Not (pos = endv) by omega, show Not (rem <= 0) by omega, hb, Bool.false_eq_true, hs,
    show Not (w <= 0) by omega, reduceDIte]

/-- Inversion of an accepted `utf8-valid-loop` call at a non-final position. -/
private theorem loop_inv (buf : List Int) (pos endv rem : Int) (hrem : rem >= 0) (hok :
    asn1_checked_utf8_valid_loop_typed buf pos endv rem hrem = true) (hne : Not (pos = endv)) : 1 <= rem /\ 0 <= pos /\
    pos < endv /\ pos < aU8VecLenTyped buf /\ 0 < asn1_checked_utf8_step_typed buf pos endv /\ forall h,
    asn1_checked_utf8_valid_loop_typed buf (pos + asn1_checked_utf8_step_typed buf pos endv) endv (rem - 1) h = true
    := by
  rw [asn1_checked_utf8_valid_loop_typed] at hok; simp only [hne, reduceDIte] at hok; by_cases h1 : rem <= 0
  . simp only [h1, reduceDIte] at hok; cases hok
  by_cases h2 : ((decide (pos < 0) || decide (pos > endv)) || decide (pos >= aU8VecLenTyped buf)) = true
  . simp only [h1, h2, reduceDIte] at hok; cases hok
  by_cases h3 : asn1_checked_utf8_step_typed buf pos endv <= 0
  . simp only [h1, h2, h3, reduceDIte] at hok; cases hok
  simp only [h1, h2, h3, Bool.false_eq_true, reduceDIte] at hok; simp only [Bool.or_eq_true, decide_eq_true_eq] at h2
  exact And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
    (And.intro (by omega) (fun _ => hok)))))

theorem asn1_utf8_step_sound (buf : List Int) (pos endv : Int) (hlt : pos < endv) :
    let st := asn1_checked_utf8_step_typed buf pos endv; (st = 0 \/ st = 1 \/ st = 2 \/ st = 3 \/ st = 4) /\ (st > 0 ->
    pos + st <= endv) /\ (st = 1 -> 0 <= asn1_checked_get_u8_typed buf pos /\ asn1_checked_get_u8_typed buf pos <= 127)
    /\ (st = 2 -> 194 <= asn1_checked_get_u8_typed buf pos /\ asn1_checked_get_u8_typed buf pos <= 223 /\ rfc3629Tail
    (asn1_checked_get_u8_typed buf (pos + 1))) /\ (st = 3 -> (asn1_checked_get_u8_typed buf pos = 224 /\ 160 <=
    asn1_checked_get_u8_typed buf (pos + 1) /\ asn1_checked_get_u8_typed buf (pos + 1) <= 191 /\ rfc3629Tail
    (asn1_checked_get_u8_typed buf (pos + 2))) \/ (((225 <= asn1_checked_get_u8_typed buf pos /\
    asn1_checked_get_u8_typed buf pos <= 236) \/ (238 <= asn1_checked_get_u8_typed buf pos /\ asn1_checked_get_u8_typed
    buf pos <= 239)) /\ rfc3629Tail (asn1_checked_get_u8_typed buf (pos + 1)) /\ rfc3629Tail (asn1_checked_get_u8_typed
    buf (pos + 2))) \/ (asn1_checked_get_u8_typed buf pos = 237 /\ 128 <= asn1_checked_get_u8_typed buf (pos + 1) /\
    asn1_checked_get_u8_typed buf (pos + 1) <= 159 /\ rfc3629Tail (asn1_checked_get_u8_typed buf (pos + 2)))) /\ (st = 4
    -> (asn1_checked_get_u8_typed buf pos = 240 /\ 144 <= asn1_checked_get_u8_typed buf (pos + 1) /\
    asn1_checked_get_u8_typed buf (pos + 1) <= 191 /\ rfc3629Tail (asn1_checked_get_u8_typed buf (pos + 2)) /\
    rfc3629Tail (asn1_checked_get_u8_typed buf (pos + 3))) \/ (241 <= asn1_checked_get_u8_typed buf pos /\
    asn1_checked_get_u8_typed buf pos <= 243 /\ rfc3629Tail (asn1_checked_get_u8_typed buf (pos + 1)) /\ rfc3629Tail
    (asn1_checked_get_u8_typed buf (pos + 2)) /\ rfc3629Tail (asn1_checked_get_u8_typed buf (pos + 3))) \/
    (asn1_checked_get_u8_typed buf pos = 244 /\ 128 <= asn1_checked_get_u8_typed buf (pos + 1) /\
    asn1_checked_get_u8_typed buf (pos + 1) <= 143 /\ rfc3629Tail (asn1_checked_get_u8_typed buf (pos + 2)) /\
    rfc3629Tail (asn1_checked_get_u8_typed buf (pos + 3)))) := by
  dsimp only
  have h04 : asn1_checked_utf8_step_typed buf pos endv = 0 \/ asn1_checked_utf8_step_typed buf pos endv = 1 \/
      asn1_checked_utf8_step_typed buf pos endv = 2 \/ asn1_checked_utf8_step_typed buf pos endv = 3 \/
      asn1_checked_utf8_step_typed buf pos endv = 4 := by
    grind [asn1_checked_utf8_step_typed, asn1_checked_utf8_cont_p_typed]
  have hw : forall w : Int, 0 < w ->
      (asn1_checked_utf8_step_typed buf pos endv = w <-> pos + w <= endv /\ utf8CharOk buf pos w) := by
    intro w hw; have := get_u8_bounds buf pos
    unfold utf8CharOk asn1_checked_utf8_step_typed; dsimp only; simp only [dite_eq_ite]
    simp only [ite_false_true, asn1_checked_utf8_cont_p_typed, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
    repeat' split
    all_goals (constructor <;> intro h <;> (try subst h) <;>
      (try simp only [Int.reduceEq, false_and, and_false, false_or, or_false, true_and, and_true] at *) <;> omega)
  simp only [utf8CharOk, rfc3629Tail] at hw |-
  refine And.intro h04 (And.intro (fun h => ((hw _ h).mp rfl).1) (And.intro (fun h => ?_) (And.intro (fun h => ?_)
    (And.intro (fun h => ?_) (fun h => ?_))))) <;> have := (hw _ (by omega)).mp h <;> omega

private theorem slice_cons {buf : List Int} {pos : Int} {k : Nat} {b : Int} {rest : List Int} (h : bufSlice buf pos k =
    b :: rest) : 1 <= k /\ asn1_checked_get_u8_typed buf pos = b /\ bufSlice buf (pos + 1) (k - 1) = rest := by
  cases k with
  | zero => cases h
  | succ k =>
    simp only [bufSlice, List.cons.injEq] at h; exact And.intro (by omega) (And.intro h.1 (by simpa using h.2))

/-- Prepend one RFC 3629 character of width `w` to a valid slice. -/
private theorem rfc_cons (buf : List Int) (pos w : Int) (n : Nat) (hc : utf8CharOk buf pos w) (hr : Rfc3629Valid
    (bufSlice buf (pos + w) n)) : Rfc3629Valid (bufSlice buf pos (w.toNat + n)) := by
  simp only [utf8CharOk] at hc; rcases hc with h | h | h | h <;> rw [h.1] at hr |-
  . rw [show (1 : Int).toNat + n = n + 1 by omega]; simp only [bufSlice]; exact Rfc3629Valid.one h.2.1 h.2.2 hr
  . rw [show (2 : Int).toNat + n = n + 1 + 1 by omega]; simp only [bufSlice, Int.add_assoc, Int.reduceAdd]
    exact Rfc3629Valid.two h.2.1 h.2.2.1 (And.intro h.2.2.2.1 h.2.2.2.2) hr
  . rw [show (3 : Int).toNat + n = n + 1 + 1 + 1 by omega]; simp only [bufSlice, Int.add_assoc, Int.reduceAdd]
    rcases h.2.2.2 with g | g | g
    . rw [g.1]; exact Rfc3629Valid.three_e0 g.2.1 g.2.2 (And.intro h.2.1 h.2.2.1) hr
    . exact Rfc3629Valid.three_mid g.1 (And.intro g.2.1 g.2.2) (And.intro h.2.1 h.2.2.1) hr
    . rw [g.1]; exact Rfc3629Valid.three_ed g.2.1 g.2.2 (And.intro h.2.1 h.2.2.1) hr
  . rw [show (4 : Int).toNat + n = n + 1 + 1 + 1 + 1 by omega]; simp only [bufSlice, Int.add_assoc, Int.reduceAdd]
    have t2 := And.intro h.2.1 h.2.2.1; have t3 := And.intro h.2.2.2.1 h.2.2.2.2.1; rcases h.2.2.2.2.2 with g | g | g
    . rw [g.1]; exact Rfc3629Valid.four_f0 g.2.1 g.2.2 t2 t3 hr
    . exact Rfc3629Valid.four_mid g.1 g.2.1 (And.intro g.2.2.1 g.2.2.2) t2 t3 hr
    . rw [g.1]; exact Rfc3629Valid.four_f4 g.2.1 g.2.2 t2 t3 hr

private theorem utf8_loop_complete
    (hstep : forall (buf : List Int) (pos endv w : Int), pos < endv -> 0 < w ->
      (asn1_checked_utf8_step_typed buf pos endv = w <-> pos + w <= endv /\ utf8CharOk buf pos w))
    (buf : List Int) (endv : Int) (xs : List Int) (hv : Rfc3629Valid xs) : forall (pos :
    Int) (k : Nat) (rem : Int) (hrem : rem >= 0), bufSlice buf pos k = xs -> 0 <= pos -> endv <= aU8VecLenTyped buf ->
    pos + (k : Int) = endv -> (k : Int) <= rem -> asn1_checked_utf8_valid_loop_typed buf pos endv rem hrem = true := by
  induction hv with
  | nil =>
    intro pos k rem hrem hx hp hl he hk
    cases k with
    | zero => rw [asn1_checked_utf8_valid_loop_typed]; simp only [show pos = endv by omega, reduceDIte]
    | succ k => cases hx
  | _ =>
    rename_i ih; intro pos k rem hrem hx hp hl he hk; have s1 := slice_cons hx
    first
    | (have s2 := slice_cons s1.2.2; have s3 := slice_cons s2.2.2; have s4 := slice_cons s3.2.2
       simp only [Int.add_assoc, Int.reduceAdd] at s1 s2 s3 s4
       have hc : utf8CharOk buf pos 4 := by
         (((try unfold rfc3629Tail at *); simp only [utf8CharOk,
             true_and]; repeat (first | exact Or.inl (by omega) | apply Or.inr | omega)))
       rw [loop_step_eq buf pos endv rem hrem hp (by omega) hl (by omega) 4 (by omega)
         ((hstep buf pos endv 4 (by omega) (by omega)).mpr (And.intro (by omega) hc))]
       exact ih (pos + 4) (k - 1 - 1 - 1 - 1) (rem - 1) (by omega) s4.2.2 (by omega) hl (by omega) (by omega))
    | (have s2 := slice_cons s1.2.2; have s3 := slice_cons s2.2.2
       simp only [Int.add_assoc, Int.reduceAdd] at s1 s2 s3
       have hc : utf8CharOk buf pos 3 := by
         (((try unfold rfc3629Tail at *); simp only [utf8CharOk,
             true_and]; repeat (first | exact Or.inl (by omega) | apply Or.inr | omega)))
       rw [loop_step_eq buf pos endv rem hrem hp (by omega) hl (by omega) 3 (by omega)
         ((hstep buf pos endv 3 (by omega) (by omega)).mpr (And.intro (by omega) hc))]
       exact ih (pos + 3) (k - 1 - 1 - 1) (rem - 1) (by omega) s3.2.2 (by omega) hl (by omega) (by omega))
    | (have s2 := slice_cons s1.2.2; simp only [Int.add_assoc, Int.reduceAdd] at s1 s2
       have hc : utf8CharOk buf pos 2 := by
         (((try unfold rfc3629Tail at *); simp only [utf8CharOk,
             true_and]; repeat (first | exact Or.inl (by omega) | apply Or.inr | omega)))
       rw [loop_step_eq buf pos endv rem hrem hp (by omega) hl (by omega) 2 (by omega)
         ((hstep buf pos endv 2 (by omega) (by omega)).mpr (And.intro (by omega) hc))]
       exact ih (pos + 2) (k - 1 - 1) (rem - 1) (by omega) s2.2.2 (by omega) hl (by omega) (by omega))
    | (have hc : utf8CharOk buf pos 1 := by
         (((try unfold rfc3629Tail at *); simp only [utf8CharOk,
             true_and]; repeat (first | exact Or.inl (by omega) | apply Or.inr | omega)))
       rw [loop_step_eq buf pos endv rem hrem hp (by omega) hl (by omega) 1 (by omega)
         ((hstep buf pos endv 1 (by omega) (by omega)).mpr (And.intro (by omega) hc))]
       exact ih (pos + 1) (k - 1) (rem - 1) (by omega) s1.2.2 (by omega) hl (by omega) (by omega))

private theorem utf8_loop_sound
    (hstep : forall (buf : List Int) (pos endv w : Int), pos < endv -> 0 < w ->
      (asn1_checked_utf8_step_typed buf pos endv = w <-> pos + w <= endv /\ utf8CharOk buf pos w))
    (m : Nat) : forall (buf : List Int) (pos endv : Int) (hrem : (m : Int) >= 0),
    asn1_checked_utf8_valid_loop_typed buf pos endv (m : Int) hrem = true -> pos <= endv /\ Rfc3629Valid (bufSlice buf
    pos (endv - pos).toNat) := by
  induction m with
  | zero =>
    intro buf pos endv hrem hok
    by_cases heq : pos = endv
    . subst heq; simp only [Int.sub_self, Int.toNat_zero, bufSlice]; exact And.intro (Int.le_refl _) .nil
    . have := (loop_inv buf pos endv _ hrem hok heq).1; omega
  | succ m ih =>
    intro buf pos endv hrem hok
    by_cases heq : pos = endv
    . subst heq; simp only [Int.sub_self, Int.toNat_zero, bufSlice]; exact And.intro (Int.le_refl _) .nil
    . have hi := loop_inv buf pos endv _ hrem hok heq
      have hc := (hstep buf pos endv _ hi.2.2.1 hi.2.2.2.2.1).mp rfl
      have h5 := hi.2.2.2.2.2 (by omega)
      simp only [show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega] at h5
      have hr := ih buf _ endv (by omega) h5
      have hv := rfc_cons buf pos _ _ hc.2 hr.2
      rw [show (asn1_checked_utf8_step_typed buf pos endv).toNat +
        (endv - (pos + asn1_checked_utf8_step_typed buf pos endv)).toNat = (endv - pos).toNat by omega] at hv
      exact And.intro (by omega) hv

/-- Full bidirectional soundness & completeness of `asn1-utf8-valid?` against RFC 3629 Sec. 4. -/

theorem asn1_utf8_valid_iff_rfc3629 (buf : List Int) (pos n : Int) : asn1_checked_asn1_utf8_valid_p_typed buf pos n =
    true <-> 0 <= pos /\ 0 <= n /\ pos + n <= aU8VecLenTyped buf /\ Rfc3629Valid (bufSlice buf pos n.toNat) := by
  have hstep : forall (b : List Int) (p e w : Int), p < e -> 0 < w ->
      (asn1_checked_utf8_step_typed b p e = w <-> p + w <= e /\ utf8CharOk b p w) := by
    intro b p e w hlt hw; have := get_u8_bounds b p
    unfold utf8CharOk asn1_checked_utf8_step_typed; dsimp only; simp only [dite_eq_ite]
    simp only [ite_false_true, asn1_checked_utf8_cont_p_typed, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
    repeat' split
    all_goals (constructor <;> intro h <;> (try subst h) <;>
      (try simp only [Int.reduceEq, false_and, and_false, false_or, or_false, true_and, and_true] at *) <;> omega)
  unfold asn1_checked_asn1_utf8_valid_p_typed
  by_cases hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = true
  . have hr := (check_span_iff _ _ _).mp hsp; simp only [hsp, Bool.not_true, Bool.false_eq_true, reduceDIte]
    constructor
    . intro hok
      have hs := utf8_loop_sound hstep n.toNat buf pos (pos + n) (by omega)
        (by simpa [show (n.toNat : Int) = n by omega])
      rw [show (pos + n - pos).toNat = n.toNat by omega] at hs
      exact And.intro hr.2.1 (And.intro hr.2.2.2.1 (And.intro (by omega) hs.2))
    . intro h
      exact utf8_loop_complete hstep buf (pos + n) _ h.2.2.2 pos n.toNat n _ rfl hr.2.1 (by omega) (by omega) (by omega)
  . have := alien_u8Len_nonneg buf
    simp only [Bool.eq_false_iff.mpr hsp, Bool.not_false, reduceDIte, Bool.false_eq_true, false_iff]
    intro h; exact hsp ((check_span_iff _ _ _).mpr (by omega))

theorem asn1_printable_char_exact (b : Int) : asn1_checked_asn1_printable_char_p_typed b = true <->
    x690PrintableCharSpec b := by
  grind [asn1_checked_asn1_printable_char_p_typed, x690PrintableCharSpec, alien_fdiv_pos_eq, alien_fmod_pos_eq]

private theorem printable_loop_iff (m : Nat) : forall (buf : List Int) (pos endv : Int) (hrem : (m : Int) >= 0), endv -
    pos = (m : Int) -> (asn1_checked_printable_loop_typed buf pos endv (m : Int) hrem = true <-> forall i, pos <= i -> i
    < endv -> x690PrintableCharSpec (asn1_checked_get_u8_typed buf i)) := by
  induction m with
  | zero =>
    intro buf pos endv hrem heq; rw [asn1_checked_printable_loop_typed]
    simp only [show pos = endv by omega, reduceDIte, true_iff]; intro i hi0 hi1; omega
  | succ m ih =>
    intro buf pos endv hrem heq; rw [asn1_checked_printable_loop_typed]
    simp only [show Not (pos = endv) by omega, show Not (((m + 1 : Nat) : Int) <= 0) by omega,
               show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, reduceDIte]
    by_cases hp : asn1_checked_asn1_printable_char_p_typed (asn1_checked_get_u8_typed buf pos) = true
    . simp only [hp, Bool.not_true, Bool.false_eq_true, reduceDIte]; rw [ih buf (pos + 1) endv (by omega) (by omega)]
      have hpc := (asn1_printable_char_exact _).1 hp; constructor
      . intro h i hi0 hi1; by_cases hip : i = pos
        . subst hip; exact hpc
        . exact h i (by omega) hi1
      . intro h i hi0 hi1; exact h i (by omega) hi1
    . simp only [show asn1_checked_asn1_printable_char_p_typed (asn1_checked_get_u8_typed buf pos) = false by
                   cases h : asn1_checked_asn1_printable_char_p_typed (asn1_checked_get_u8_typed buf pos)
                   . rfl
                   . exact False.elim (hp h),
                 Bool.not_false, reduceDIte, Bool.false_eq_true, false_iff]
      intro h; exact hp ((asn1_printable_char_exact _).2 (h pos (by omega) (by omega)))

theorem asn1_printable_valid_exact (buf : List Int) (pos n : Int) : asn1_checked_asn1_printable_valid_p_typed buf pos n
    = true <-> 0 <= pos /\ 0 <= n /\ pos + n <= aU8VecLenTyped buf /\ forall i, pos <= i -> i < pos + n ->
    x690PrintableCharSpec (asn1_checked_get_u8_typed buf i) := by
  unfold asn1_checked_asn1_printable_valid_p_typed; have hln := alien_u8Len_nonneg buf
  by_cases hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = true
  . have hs := (check_span_iff _ _ _).1 hsp; simp only [hsp, Bool.not_true, Bool.false_eq_true, reduceDIte]
    have hmn : (n.toNat : Int) = n := by omega
    have hloop := printable_loop_iff n.toNat buf pos (pos + n) (by omega) (by omega)
    have heq : asn1_checked_printable_loop_typed buf pos (pos + n) n (by omega) =
        asn1_checked_printable_loop_typed buf pos (pos + n) (n.toNat : Int) (by omega) := by
      congr 1; omega
    rw [heq, hloop]
    exact (.intro (fun h => (.intro hs.2.1 (.intro hs.2.2.2.1 (.intro (by omega) h)))) (fun h => h.2.2.2))
  . simp only [show asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = false by
                 cases h : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n
                 . rfl
                 . exact False.elim (hsp h),
               Bool.not_false, reduceDIte, Bool.false_eq_true, false_iff]
    intro (.intro h0 (.intro h1 (.intro h2 _)))
    exact hsp ((check_span_iff _ _ _).2 (.intro hln (.intro h0 (.intro (by omega) (.intro h1 (by omega))))))

theorem asn1_ia5_valid_exact (buf : List Int) (pos n : Int) : asn1_checked_asn1_ia5_valid_p_typed buf pos n = true <-> 0
    <= pos /\ 0 <= n /\ pos + n <= aU8VecLenTyped buf /\ forall i, pos <= i -> i < pos + n -> asn1_checked_get_u8_typed
    buf i <= 127 := by
  have ia5_loop_iff : forall (m : Nat) (buf : List Int) (pos endv : Int) (hrem : (m : Int) >= 0),
      endv - pos = (m : Int) ->
      (asn1_checked_ia5_loop_typed buf pos endv (m : Int) hrem = true <->
        forall i, pos <= i -> i < endv -> asn1_checked_get_u8_typed buf i <= 127) := by
    intro m; induction m with
    | zero =>
      intro buf pos endv hrem heq; rw [asn1_checked_ia5_loop_typed]
      simp only [show pos = endv by omega, reduceDIte, true_iff]; intro i hi0 hi1; omega
    | succ m ih =>
      intro buf pos endv hrem heq; rw [asn1_checked_ia5_loop_typed]
      simp only [show Not (pos = endv) by omega, show Not (((m + 1 : Nat) : Int) <= 0) by omega,
                 show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, reduceDIte]
      by_cases hgt : asn1_checked_get_u8_typed buf pos > 127
      . simp only [hgt, reduceDIte, Bool.false_eq_true, false_iff]; intro h; have := h pos (by omega) (by omega); omega
      . simp only [hgt, reduceDIte]; rw [ih buf (pos + 1) endv (by omega) (by omega)]; constructor
        . intro h i hi0 hi1; by_cases hip : i = pos
          . subst hip; omega
          . exact h i (by omega) hi1
        . intro h i hi0 hi1; exact h i (by omega) hi1
  unfold asn1_checked_asn1_ia5_valid_p_typed; have hln := alien_u8Len_nonneg buf
  by_cases hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = true
  . have hs := (check_span_iff _ _ _).1 hsp; simp only [hsp, Bool.not_true, Bool.false_eq_true, reduceDIte]
    have hmn : (n.toNat : Int) = n := by omega
    have hloop := ia5_loop_iff n.toNat buf pos (pos + n) (by omega) (by omega)
    have heq : asn1_checked_ia5_loop_typed buf pos (pos + n) n (by omega) =
        asn1_checked_ia5_loop_typed buf pos (pos + n) (n.toNat : Int) (by omega) := by
      congr 1; omega
    rw [heq, hloop]
    exact (.intro (fun h => (.intro hs.2.1 (.intro hs.2.2.2.1 (.intro (by omega) h)))) (fun h => h.2.2.2))
  . simp only [show asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = false by
                 cases h : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n
                 . rfl
                 . exact False.elim (hsp h),
               Bool.not_false, reduceDIte, Bool.false_eq_true, false_iff]
    intro (.intro h0 (.intro h1 (.intro h2 _)))
    exact hsp ((check_span_iff _ _ _).2 (.intro hln (.intro h0 (.intro (by omega) (.intro h1 (by omega))))))

theorem asn1_days_in_month_exact (year month : Int) : asn1_checked_asn1_days_in_month_typed year month = x690DaysInMonth
    year month := by
  grind [asn1_checked_asn1_days_in_month_typed, x690DaysInMonth, alien_fdiv_pos_eq, alien_fmod_pos_eq]

private theorem digit_iff (b : Int) : asn1_checked_digit_p_typed b = true <-> 48 <= b /\ b <= 57 := by
  grind [asn1_checked_digit_p_typed, alien_fdiv_pos_eq, alien_fmod_pos_eq]

theorem asn1_parse_2d_exact (buf : List Int) (pos : Int) : asn1_checked_parse_2d_typed buf pos = parse2dSpec buf pos
    := by
  grind [asn1_checked_digit_p_typed, asn1_checked_get_u8_typed, asn1_checked_parse_2d_typed, parse2dSpec,
    alien_fdiv_pos_eq, alien_fmod_pos_eq]

private theorem digits_loop_iff (m : Nat) : forall (buf : List Int) (pos endv : Int) (hrem : (m : Int) >= 0), endv - pos
    = (m : Int) -> (asn1_checked_digits_loop_typed buf pos endv (m : Int) hrem = true <-> forall i, pos <= i -> i < endv
    -> 48 <= asn1_checked_get_u8_typed buf i /\ asn1_checked_get_u8_typed buf i <= 57) := by
  induction m with
  | zero =>
    intro buf pos endv hrem heq; rw [asn1_checked_digits_loop_typed]
    simp only [show pos = endv by omega, reduceDIte, true_iff]; intro i hi0 hi1; omega
  | succ m ih =>
    intro buf pos endv hrem heq; rw [asn1_checked_digits_loop_typed]
    simp only [show Not (pos = endv) by omega, show Not (((m + 1 : Nat) : Int) <= 0) by omega,
               show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, reduceDIte]
    by_cases hd : asn1_checked_digit_p_typed (asn1_checked_get_u8_typed buf pos) = true
    . simp only [hd, Bool.not_true, Bool.false_eq_true, reduceDIte]; rw [ih buf (pos + 1) endv (by omega) (by omega)]
      have hdb := (digit_iff _).1 hd; constructor
      . intro h i hi0 hi1; by_cases hip : i = pos
        . subst hip; exact hdb
        . exact h i (by omega) hi1
      . intro h i hi0 hi1; exact h i (by omega) hi1
    . simp only [show asn1_checked_digit_p_typed (asn1_checked_get_u8_typed buf pos) = false by
                   cases h : asn1_checked_digit_p_typed (asn1_checked_get_u8_typed buf pos)
                   . rfl
                   . exact False.elim (hd h),
                 Bool.not_false, reduceDIte, Bool.false_eq_true, false_iff]
      intro h; exact hd ((digit_iff _).2 (h pos (by omega) (by omega)))

private theorem date_time_ok_iff (year mo da hh mi ss : Int) : asn1_checked_date_time_ok_p_typed year mo da hh mi ss =
    true <-> 0 < x690DaysInMonth year mo /\ 1 <= da /\ da <= x690DaysInMonth year mo /\ 0 <= hh /\ hh <= 23 /\ 0 <= mi
    /\ mi <= 59 /\ 0 <= ss /\ ss <= 59 := by
  grind [asn1_checked_asn1_days_in_month_typed, asn1_checked_date_time_ok_p_typed, x690DaysInMonth,
    alien_fdiv_pos_eq, alien_fmod_pos_eq]

theorem asn1_utctime_valid_exact (buf : List Int) (pos n : Int) : asn1_checked_asn1_utctime_valid_p_typed buf pos n =
    true <-> n = 13 /\ 0 <= pos /\ pos + 13 <= aU8VecLenTyped buf /\ asn1_checked_get_u8_typed buf (pos + 12) = 90 /\
    let yy := parse2dSpec buf pos; let mo := parse2dSpec buf (pos + 2); let da := parse2dSpec buf (pos + 4);
    let hh := parse2dSpec buf (pos + 6); let mi := parse2dSpec buf (pos + 8); let ss := parse2dSpec buf (pos + 10);
    let yr := if yy < 50 then 2000 + yy else 1900 + yy; 0 <= yy /\ 0 < x690DaysInMonth yr mo /\ 1 <= da /\ da <=
    x690DaysInMonth yr mo /\ 0 <= hh /\ hh <= 23 /\ 0 <= mi /\ mi <= 59 /\ 0 <= ss /\ ss <= 59 := by
  unfold asn1_checked_asn1_utctime_valid_p_typed; have hln := alien_u8Len_nonneg buf; dsimp only
  simp only [asn1_parse_2d_exact]; by_cases hn13 : n = 13
  . subst hn13; simp only [decide_true, Bool.not_true, Bool.false_eq_true, reduceDIte]
    by_cases hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos 13 = true
    . have hs := (check_span_iff _ _ _).1 hsp; simp only [hsp, Bool.not_true, Bool.false_eq_true, reduceDIte]
      by_cases hz : asn1_checked_get_u8_typed buf (pos + 12) = 90
      . simp only [hz, decide_true, Bool.not_true, Bool.false_eq_true, reduceDIte]
        by_cases hyy : parse2dSpec buf pos < 0
        . simp only [hyy, reduceDIte, Bool.false_eq_true, false_iff]; omega
        . simp only [hyy, reduceDIte, date_time_ok_iff]; constructor
          . intro h; refine (.intro trivial (.intro hs.2.1 (.intro (by omega) (.intro trivial (.intro (by omega) ?_)))))
            by_cases h50 : parse2dSpec buf pos < 50 <;> simp only [h50, reduceDIte, reduceIte] at h |- <;> exact h
          . intro (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ h)))))
            by_cases h50 : parse2dSpec buf pos < 50 <;> simp only [h50, reduceDIte, reduceIte] at h |- <;> exact h
      . simp only [show decide (asn1_checked_get_u8_typed buf (pos + 12) = 90) = false from decide_eq_false hz,
                   Bool.not_false, reduceDIte, Bool.false_eq_true, false_iff]
        intro (.intro _ (.intro _ (.intro _ (.intro h _)))); exact hz h
    . simp only [show asn1_checked_check_span_typed (aU8VecLenTyped buf) pos 13 = false by
                   cases h : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos 13
                   . rfl
                   . exact False.elim (hsp h),
                 Bool.not_false, reduceDIte, Bool.false_eq_true, false_iff]
      intro (.intro _ (.intro h0 (.intro h1 _)))
      exact hsp ((check_span_iff _ _ _).2 (.intro hln (.intro h0 (.intro (by omega) (.intro (by omega) (by omega))))))
  . simp only [show decide (n = 13) = false from decide_eq_false hn13,
               Bool.not_false, reduceDIte, Bool.false_eq_true, false_iff]
    intro (.intro h _); exact hn13 h

theorem asn1_gentime_valid_exact (buf : List Int) (pos n : Int) : asn1_checked_asn1_gentime_valid_p_typed buf pos n =
    true <-> 15 <= n /\ 0 <= pos /\ pos + n <= aU8VecLenTyped buf /\ asn1_checked_get_u8_typed buf (pos + (n - 1)) = 90
    /\ let cc := parse2dSpec buf pos; let yy := parse2dSpec buf (pos + 2); let mo := parse2dSpec buf (pos + 4);
    let da := parse2dSpec buf (pos + 6); let hh := parse2dSpec buf (pos + 8); let mi := parse2dSpec buf (pos + 10);
    let ss := parse2dSpec buf (pos + 12); let yr := cc * 100 + yy; 0 <= cc /\ 0 <= yy /\ 0 < x690DaysInMonth yr mo /\ 1
    <= da /\ da <= x690DaysInMonth yr mo /\ 0 <= hh /\ hh <= 23 /\ 0 <= mi /\ mi <= 59 /\ 0 <= ss /\ ss <= 59 /\ (n = 15
    \/ (17 <= n /\ asn1_checked_get_u8_typed buf (pos + 14) = 46 /\ Ne (asn1_checked_get_u8_typed buf (pos + (n - 2)))
    (48) /\ forall i, pos + 15 <= i -> i < pos + (n - 1) -> 48 <= asn1_checked_get_u8_typed buf i /\
    asn1_checked_get_u8_typed buf i <= 57)) := by
  unfold asn1_checked_asn1_gentime_valid_p_typed
  have hln := alien_u8Len_nonneg buf
  dsimp only
  simp only [asn1_parse_2d_exact]
  by_cases hn : n < 15
  . simp only [hn, reduceDIte, Bool.false_eq_true, false_iff]; omega
  . simp only [hn, reduceDIte]
    by_cases hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = true
    . have hs := (check_span_iff _ _ _).1 hsp
      simp only [hsp, Bool.not_true, Bool.false_eq_true, reduceDIte]
      by_cases hz : asn1_checked_get_u8_typed buf (pos + (n - 1)) = 90
      . simp only [hz, decide_true, Bool.not_true, Bool.false_eq_true, reduceDIte]
        by_cases hcy : parse2dSpec buf pos < 0 \/ parse2dSpec buf (pos + 2) < 0
        . have hc : (decide (parse2dSpec buf pos < 0) || decide (parse2dSpec buf (pos + 2) < 0)) = true := by
            simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hcy
          simp only [hc, reduceDIte, Bool.false_eq_true, false_iff]; omega
        . have hc : (decide (parse2dSpec buf pos < 0) || decide (parse2dSpec buf (pos + 2) < 0)) = false := by
            simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
          simp only [hc, Bool.false_eq_true, reduceDIte]
          by_cases hdt : asn1_checked_date_time_ok_p_typed
              (parse2dSpec buf pos * 100 + parse2dSpec buf (pos + 2))
              (parse2dSpec buf (pos + 4)) (parse2dSpec buf (pos + 6))
              (parse2dSpec buf (pos + 8)) (parse2dSpec buf (pos + 10))
              (parse2dSpec buf (pos + 12)) = true
          . simp only [hdt, Bool.not_true, Bool.false_eq_true, reduceDIte]
            have hdt' := (date_time_ok_iff _ _ _ _ _ _).1 hdt
            by_cases hn15 : n = 15
            . simp only [hn15, reduceDIte, true_iff]
              exact (.intro (by omega) (.intro hs.2.1 (.intro (by omega) (.intro trivial (.intro (by omega) (.intro
                  (by omega) (.intro hdt'.1 (.intro hdt'.2.1 (.intro hdt'.2.2.1 (.intro hdt'.2.2.2.1 (.intro
                  hdt'.2.2.2.2.1 (.intro hdt'.2.2.2.2.2.1 (.intro hdt'.2.2.2.2.2.2.1 (.intro hdt'.2.2.2.2.2.2.2.1
                  (.intro hdt'.2.2.2.2.2.2.2.2 (Or.inl trivial))))))))))))))))
            . simp only [hn15, reduceDIte]
              by_cases hn17 : n < 17
              . simp only [hn17, reduceDIte, Bool.false_eq_true, false_iff]
                intro (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro
                    _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ hf)))))))))))))))
                rcases hf with h15 | hX
                . exact h15
                . have (.intro h17 _) := hX; omega
              . simp only [hn17, reduceDIte]
                by_cases hdot : asn1_checked_get_u8_typed buf (pos + 14) = 46
                . simp only [hdot, decide_true, Bool.not_true, Bool.false_eq_true, reduceDIte]
                  by_cases ht0 : asn1_checked_get_u8_typed buf (pos + (n - 2)) = 48
                  . simp only [ht0, reduceDIte, Bool.false_eq_true, false_iff]
                    intro (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _
                        (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ hf)))))))))))))))
                    rcases hf with h15 | hX
                    . exact h15
                    . have (.intro _ (.intro _ (.intro hne0 _))) := hX; exact hne0 rfl
                  . simp only [ht0, reduceDIte]
                    have hmn : ((n - 16).toNat : Int) = n - 16 := by omega
                    have hloop := digits_loop_iff (n - 16).toNat buf (pos + 15) (pos + (n - 1)) (by omega) (by omega)
                    have heq : asn1_checked_digits_loop_typed buf (pos + 15) (pos + (n - 1)) (n - 16) (by omega) =
                        asn1_checked_digits_loop_typed buf (pos + 15) (pos + (n - 1)) ((n - 16).toNat :
                            Int) (by omega) := by
                      congr 1; omega
                    rw [heq, hloop]
                    constructor
                    . intro hdigs
                      exact (.intro (by omega) (.intro hs.2.1 (.intro (by omega) (.intro trivial (.intro (by omega)
                          (.intro (by omega) (.intro hdt'.1 (.intro hdt'.2.1 (.intro hdt'.2.2.1 (.intro hdt'.2.2.2.1
                          (.intro hdt'.2.2.2.2.1 (.intro hdt'.2.2.2.2.2.1 (.intro hdt'.2.2.2.2.2.2.1 (.intro
                          hdt'.2.2.2.2.2.2.2.1 (.intro hdt'.2.2.2.2.2.2.2.2 (Or.inr (.intro (by omega) (.intro trivial
                          (.intro ht0 hdigs)))))))))))))))))))
                    . intro (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _
                          (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ hf)))))))))))))))
                      rcases hf with h15 | hX
                      . exact False.elim h15
                      . have (.intro _ (.intro _ (.intro _ hdigs))) := hX; exact hdigs
                . simp only [show decide (asn1_checked_get_u8_typed buf (pos + 14) = 46) = false from decide_eq_false
                      hdot,
                             Bool.not_false, reduceDIte, Bool.false_eq_true, false_iff]
                  intro (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _
                      (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ hf)))))))))))))))
                  rcases hf with h15 | hX
                  . exact h15
                  . have (.intro _ (.intro hd (.intro _ _))) := hX; exact hdot hd
          . simp only [show asn1_checked_date_time_ok_p_typed
                         (parse2dSpec buf pos * 100 + parse2dSpec buf (pos + 2))
                         (parse2dSpec buf (pos + 4)) (parse2dSpec buf (pos + 6))
                         (parse2dSpec buf (pos + 8)) (parse2dSpec buf (pos + 10))
                         (parse2dSpec buf (pos + 12)) = false by
                         cases h : asn1_checked_date_time_ok_p_typed
                           (parse2dSpec buf pos * 100 + parse2dSpec buf (pos + 2))
                           (parse2dSpec buf (pos + 4)) (parse2dSpec buf (pos + 6))
                           (parse2dSpec buf (pos + 8)) (parse2dSpec buf (pos + 10))
                           (parse2dSpec buf (pos + 12))
                         . rfl
                         . exact False.elim (hdt h),
                       Bool.not_false, reduceDIte, Bool.false_eq_true, false_iff]
            intro (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro h1 (.intro h2 (.intro h3 (.intro
                h4 (.intro h5 (.intro h6 (.intro h7 (.intro h8 (.intro h9 _)))))))))))))))
            exact hdt ((date_time_ok_iff _ _ _ _ _ _).2 (.intro h1 (.intro h2 (.intro h3 (.intro h4 (.intro h5 (.intro
                h6 (.intro h7 (.intro h8 h9)))))))))
      . simp only [show decide (asn1_checked_get_u8_typed buf (pos + (n - 1)) = 90) = false from decide_eq_false hz,
                   Bool.not_false, reduceDIte, Bool.false_eq_true, false_iff]
        intro (.intro _ (.intro _ (.intro _ (.intro h _)))); exact hz h
    . simp only [show asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = false by
                   cases h : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n
                   . rfl
                   . exact False.elim (hsp h),
                 Bool.not_false, reduceDIte, Bool.false_eq_true, false_iff]
      intro (.intro h1 (.intro h2 (.intro h3 _)))
      exact hsp ((check_span_iff _ _ _).2 (.intro hln (.intro h2 (.intro (by omega) (.intro (by omega) (by omega))))))

/-- Independent textbook ITU-T X.690 DER primitive content validity predicate for universal tags
    (including `ENUMERATED` tag 10 via minimal two's-complement integer rules and `RELATIVE-OID`
    tag 13 via minimal base-128 subidentifier rules). -/
def DerPrimValid (buf : List Int) (cls tag pos n : Int) : Prop :=
  0 <= pos /\ 0 <= n /\ pos + n <= aU8VecLenTyped buf /\
  (cls = 0 ->
    (tag = 1 -> n = 1 /\ (asn1_checked_get_u8_typed buf pos = 0 \/ asn1_checked_get_u8_typed buf pos = 255)) /\
    ((tag = 2 \/ tag = 10) ->
      1 <= n /\
      (n = 1 \/
       (Not (asn1_checked_get_u8_typed buf pos = 0 /\ asn1_checked_get_u8_typed buf (pos + 1) < 128) /\
        Not (asn1_checked_get_u8_typed buf pos = 255 /\ asn1_checked_get_u8_typed buf (pos + 1) >= 128)))) /\
    (tag = 3 ->
      1 <= n /\
      let unused := asn1_checked_get_u8_typed buf pos
      let last := asn1_checked_get_u8_typed buf (pos + (n - 1))
      unused <= 7 /\ (n = 1 -> unused = 0) /\
      (n > 1 -> unused > 0 -> last % ((2 : Int) ^ unused.toNat) = 0)) /\
    (tag = 5 -> n = 0) /\
    ((tag = 6 \/ tag = 13) ->
      1 <= n /\
      asn1_checked_get_u8_typed buf (pos + n - 1) < 128 /\
      Ne (asn1_checked_get_u8_typed buf pos) (128) /\
      (forall i, pos <= i -> i + 1 < pos + n ->
        asn1_checked_get_u8_typed buf i < 128 -> Ne (asn1_checked_get_u8_typed buf (i + 1)) (128)) /\
      (forall i, pos <= i -> i + 9 <= pos + n ->
        exists k, 0 <= k /\ k < 9 /\ asn1_checked_get_u8_typed buf (i + k) < 128)) /\
    (tag = 12 -> Rfc3629Valid (bufSlice buf pos n.toNat)) /\
    (tag = 19 -> forall i, pos <= i -> i < pos + n -> x690PrintableCharSpec (asn1_checked_get_u8_typed buf i)) /\
    (tag = 22 -> forall i, pos <= i -> i < pos + n -> asn1_checked_get_u8_typed buf i <= 127) /\
    (tag = 23 ->
      n = 13 /\ asn1_checked_get_u8_typed buf (pos + 12) = 90 /\
      let yy := parse2dSpec buf pos
      let mo := parse2dSpec buf (pos + 2)
      let da := parse2dSpec buf (pos + 4)
      let hh := parse2dSpec buf (pos + 6)
      let mi := parse2dSpec buf (pos + 8)
      let ss := parse2dSpec buf (pos + 10)
      let yr := if yy < 50 then 2000 + yy else 1900 + yy
      0 <= yy /\ 0 < x690DaysInMonth yr mo /\ 1 <= da /\ da <= x690DaysInMonth yr mo /\
      0 <= hh /\ hh <= 23 /\ 0 <= mi /\ mi <= 59 /\ 0 <= ss /\ ss <= 59) /\
    (tag = 24 ->
      15 <= n /\ asn1_checked_get_u8_typed buf (pos + (n - 1)) = 90 /\
      let cc := parse2dSpec buf pos
      let yy := parse2dSpec buf (pos + 2)
      let mo := parse2dSpec buf (pos + 4)
      let da := parse2dSpec buf (pos + 6)
      let hh := parse2dSpec buf (pos + 8)
      let mi := parse2dSpec buf (pos + 10)
      let ss := parse2dSpec buf (pos + 12)
      let yr := cc * 100 + yy
      0 <= cc /\ 0 <= yy /\
      0 < x690DaysInMonth yr mo /\ 1 <= da /\ da <= x690DaysInMonth yr mo /\
      0 <= hh /\ hh <= 23 /\ 0 <= mi /\ mi <= 59 /\ 0 <= ss /\ ss <= 59 /\
      (n = 15 \/
       (17 <= n /\ asn1_checked_get_u8_typed buf (pos + 14) = 46 /\
        Ne (asn1_checked_get_u8_typed buf (pos + (n - 2))) (48) /\
        forall i, pos + 15 <= i -> i < pos + (n - 1) ->
          48 <= asn1_checked_get_u8_typed buf i /\ asn1_checked_get_u8_typed buf i <= 57))))

theorem asn1_prim_content_valid_exact (buf : List Int) (cls tag pos n : Int) :
    asn1_checked_asn1_prim_content_valid_p_typed buf cls tag pos n = true <-> 0 <= pos /\ 0 <= n /\ pos + n <=
    aU8VecLenTyped buf /\ (cls = 0 -> (tag = 1 -> asn1_checked_asn1_bool_valid_p_typed buf pos n = true) /\ (tag = 2 ->
    asn1_checked_asn1_int_valid_p_typed buf pos n = true) /\ (tag = 3 -> asn1_checked_asn1_bitstring_valid_p_typed buf
    pos n = true) /\ (tag = 5 -> asn1_checked_asn1_null_valid_p_typed buf pos n = true) /\ (tag = 6 ->
    asn1_checked_asn1_oid_valid_p_typed buf pos n = true) /\ (tag = 10 -> asn1_checked_asn1_int_valid_p_typed buf pos n
    = true) /\ (tag = 12 -> asn1_checked_asn1_utf8_valid_p_typed buf pos n = true) /\ (tag = 13 ->
    asn1_checked_asn1_oid_valid_p_typed buf pos n = true) /\ (tag = 19 -> asn1_checked_asn1_printable_valid_p_typed buf
    pos n = true) /\ (tag = 22 -> asn1_checked_asn1_ia5_valid_p_typed buf pos n = true) /\ (tag = 23 ->
    asn1_checked_asn1_utctime_valid_p_typed buf pos n = true) /\ (tag = 24 -> asn1_checked_asn1_gentime_valid_p_typed
    buf pos n = true)) := by
  unfold asn1_checked_asn1_prim_content_valid_p_typed; have hln := alien_u8Len_nonneg buf
  by_cases hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = true
  . have hs := (check_span_iff _ _ _).1 hsp; simp only [hsp, Bool.not_true, Bool.false_eq_true, reduceDIte]
    by_cases hcls : cls = 0
    . subst hcls; simp only [decide_true, Bool.not_true, Bool.false_eq_true, reduceDIte]; by_cases h1 : tag = 1
      . subst h1; simp only [reduceDIte]
        exact (.intro (fun h => (.intro hs.2.1 (.intro hs.2.2.2.1 (.intro (by omega) (fun _ => (.intro (fun _ => h)
            (.intro (fun _ => by omega) (.intro (fun _ => by omega) (.intro (fun _ => by omega) (.intro (fun _
            => by omega) (.intro (fun _ => by omega) (.intro (fun _ => by omega) (.intro (fun _ => by omega) (.intro
            (fun _ => by omega) (.intro (fun _ => by omega) (.intro (fun _ => by omega) (fun _
            => by omega))))))))))))))))) (fun h => (h.2.2.2 trivial).1 trivial))
      . by_cases h2 : tag = 2
        . subst h2; simp only [h1, reduceDIte]
          exact (.intro (fun h => (.intro hs.2.1 (.intro hs.2.2.2.1 (.intro (by omega) (fun _ => (.intro False.elim
              (.intro (fun _ => h) (.intro (fun _ => by omega) (.intro (fun _ => by omega) (.intro (fun _ => by omega)
              (.intro (fun _ => by omega) (.intro (fun _ => by omega) (.intro (fun _ => by omega) (.intro (fun _
              => by omega) (.intro (fun _ => by omega) (.intro (fun _ => by omega) (fun _ => by omega)))))))))))))))))
              (fun h => (h.2.2.2 trivial).2.1 trivial))
        . by_cases h3 : tag = 3
          . subst h3; simp only [h1, h2, reduceDIte]
            exact (.intro (fun h => (.intro hs.2.1 (.intro hs.2.2.2.1 (.intro (by omega) (fun _ => (.intro False.elim
                (.intro False.elim (.intro (fun _ => h) (.intro (fun _ => by omega) (.intro (fun _ => by omega) (.intro
                (fun _ => by omega) (.intro (fun _ => by omega) (.intro (fun _ => by omega) (.intro (fun _ => by omega)
                (.intro (fun _ => by omega) (.intro (fun _ => by omega) (fun _ => by omega))))))))))))))))) (fun h =>
                (h.2.2.2 trivial).2.2.1 trivial))
          . by_cases h5 : tag = 5
            . subst h5; simp only [h1, h2, h3, reduceDIte]
              exact (.intro (fun h => (.intro hs.2.1 (.intro hs.2.2.2.1 (.intro (by omega) (fun _ => (.intro False.elim
                  (.intro False.elim (.intro False.elim (.intro (fun _ => h) (.intro (fun _ => by omega) (.intro (fun _
                  => by omega) (.intro (fun _ => by omega) (.intro (fun _ => by omega) (.intro (fun _ => by omega)
                  (.intro (fun _ => by omega) (.intro (fun _ => by omega) (fun _ => by omega))))))))))))))))) (fun h =>
                  (h.2.2.2 trivial).2.2.2.1 trivial))
            . by_cases h6 : tag = 6
              . subst h6; simp only [h1, h2, h3, h5, reduceDIte]
                exact (.intro (fun h => (.intro hs.2.1 (.intro hs.2.2.2.1 (.intro (by omega) (fun _ => (.intro
                    False.elim (.intro False.elim (.intro False.elim (.intro False.elim (.intro (fun _ => h) (.intro
                    (fun _ => by omega) (.intro (fun _ => by omega) (.intro (fun _ => by omega) (.intro (fun _
                    => by omega) (.intro (fun _ => by omega) (.intro (fun _ => by omega) (fun _
                    => by omega))))))))))))))))) (fun h => (h.2.2.2 trivial).2.2.2.2.1 trivial))
              . by_cases h10 : tag = 10
                . subst h10; simp only [h1, h2, h3, h5, h6, reduceDIte]
                  exact (.intro (fun h => (.intro hs.2.1 (.intro hs.2.2.2.1 (.intro (by omega) (fun _ => (.intro
                      False.elim (.intro False.elim (.intro False.elim (.intro False.elim (.intro False.elim (.intro
                      (fun _ => h) (.intro (fun _ => by omega) (.intro (fun _ => by omega) (.intro (fun _ => by omega)
                      (.intro (fun _ => by omega) (.intro (fun _ => by omega) (fun _ => by omega))))))))))))))))) (fun h
                      => (h.2.2.2 trivial).2.2.2.2.2.1 trivial))
                . by_cases h12 : tag = 12
                  . subst h12; simp only [h1, h2, h3, h5, h6, h10, reduceDIte]
                    exact (.intro (fun h => (.intro hs.2.1 (.intro hs.2.2.2.1 (.intro (by omega) (fun _ => (.intro
                        False.elim (.intro False.elim (.intro False.elim (.intro False.elim (.intro False.elim (.intro
                        False.elim (.intro (fun _ => h) (.intro (fun _ => by omega) (.intro (fun _ => by omega) (.intro
                        (fun _ => by omega) (.intro (fun _ => by omega) (fun _ => by omega))))))))))))))))) (fun h =>
                        (h.2.2.2 trivial).2.2.2.2.2.2.1 trivial))
                  . by_cases h13 : tag = 13
                    . subst h13; simp only [h1, h2, h3, h5, h6, h10, h12, reduceDIte]
                      exact (.intro (fun h => (.intro hs.2.1 (.intro hs.2.2.2.1 (.intro (by omega) (fun _ => (.intro
                          False.elim (.intro False.elim (.intro False.elim (.intro False.elim (.intro False.elim (.intro
                          False.elim (.intro False.elim (.intro (fun _ => h) (.intro (fun _ => by omega) (.intro (fun _
                          => by omega) (.intro (fun _ => by omega) (fun _ => by omega))))))))))))))))) (fun h =>
                          (h.2.2.2 trivial).2.2.2.2.2.2.2.1 trivial))
                    . by_cases h19 : tag = 19
                      . subst h19; simp only [h1, h2, h3, h5, h6, h10, h12, h13, reduceDIte]
                        exact (.intro (fun h => (.intro hs.2.1 (.intro hs.2.2.2.1 (.intro (by omega) (fun _ => (.intro
                            False.elim (.intro False.elim (.intro False.elim (.intro False.elim (.intro False.elim
                            (.intro False.elim (.intro False.elim (.intro False.elim (.intro (fun _ => h) (.intro (fun _
                            => by omega) (.intro (fun _ => by omega) (fun _ => by omega))))))))))))))))) (fun h =>
                            (h.2.2.2 trivial).2.2.2.2.2.2.2.2.1 trivial))
                      . by_cases h22 : tag = 22
                        . subst h22; simp only [h1, h2, h3, h5, h6, h10, h12, h13, h19, reduceDIte]
                          exact (.intro (fun h => (.intro hs.2.1 (.intro hs.2.2.2.1 (.intro (by omega) (fun _ => (.intro
                              False.elim (.intro False.elim (.intro False.elim (.intro False.elim (.intro False.elim
                              (.intro False.elim (.intro False.elim (.intro False.elim (.intro False.elim (.intro (fun _
                              => h) (.intro (fun _ => by omega) (fun _ => by omega))))))))))))))))) (fun h => (h.2.2.2
                              trivial).2.2.2.2.2.2.2.2.2.1 trivial))
                        . by_cases h23 : tag = 23
                          . subst h23; simp only [h1, h2, h3, h5, h6, h10, h12, h13, h19, h22, reduceDIte]
                            exact (.intro (fun h => (.intro hs.2.1 (.intro hs.2.2.2.1 (.intro (by omega) (fun _ =>
                                (.intro False.elim (.intro False.elim (.intro False.elim (.intro False.elim (.intro
                                False.elim (.intro False.elim (.intro False.elim (.intro False.elim (.intro False.elim
                                (.intro False.elim (.intro (fun _ => h) (fun _ => by omega))))))))))))))))) (fun h =>
                                (h.2.2.2 trivial).2.2.2.2.2.2.2.2.2.2.1 trivial))
                          . by_cases h24 : tag = 24
                            . subst h24; simp only [h1, h2, h3, h5, h6, h10, h12, h13, h19, h22, h23, reduceDIte]
                              exact (.intro (fun h => (.intro hs.2.1 (.intro hs.2.2.2.1 (.intro (by omega) (fun _ =>
                                  (.intro False.elim (.intro False.elim (.intro False.elim (.intro False.elim (.intro
                                  False.elim (.intro False.elim (.intro False.elim (.intro False.elim (.intro False.elim
                                  (.intro False.elim (.intro False.elim (fun _ => h))))))))))))))))) (fun h => (h.2.2.2
                                  trivial).2.2.2.2.2.2.2.2.2.2.2 trivial))
                            . simp only [h1, h2, h3, h5, h6, h10, h12, h13, h19, h22, h23, h24, reduceDIte, true_iff]
                              exact (.intro hs.2.1 (.intro hs.2.2.2.1 (.intro (by omega) (fun _ => (.intro False.elim
                                  (.intro False.elim (.intro False.elim (.intro False.elim (.intro False.elim (.intro
                                  False.elim (.intro False.elim (.intro False.elim (.intro False.elim (.intro False.elim
                                  (.intro False.elim False.elim)))))))))))))))
    . simp only [show decide (cls = 0) = false from decide_eq_false hcls, Bool.not_false, reduceDIte, true_iff]
      exact (.intro hs.2.1 (.intro hs.2.2.2.1 (.intro (by omega) (fun hc => False.elim (hcls hc)))))
  . simp only [show asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = false by
                 cases h : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n
                 . rfl
                 . exact False.elim (hsp h),
               Bool.not_false, reduceDIte, Bool.false_eq_true, false_iff]
    intro (.intro h0 (.intro h1 (.intro h2 _)))
    exact hsp ((check_span_iff _ _ _).2 (.intro hln (.intro h0 (.intro (by omega) (.intro h1 (by omega))))))

theorem asn1_prim_content_valid_sound (buf : List Int) (cls tag pos n : Int) (hok :
    asn1_checked_asn1_prim_content_valid_p_typed buf cls tag pos n = true) : DerPrimValid buf cls tag pos n := by
  -- the dispatcher is unfolded here, not through `asn1_prim_content_valid_exact`, so a change to it fails
  -- this theorem itself
  have hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n = true := by
    cases h : asn1_checked_check_span_typed (aU8VecLenTyped buf) pos n
    . unfold asn1_checked_asn1_prim_content_valid_p_typed at hok
      simp only [h, Bool.not_false, reduceDIte, Bool.false_eq_true] at hok
    . rfl
  have hs := (check_span_iff _ _ _).1 hsp
  unfold asn1_checked_asn1_prim_content_valid_p_typed at hok
  have hpos : 0 <= pos := hs.2.1
  have hn : 0 <= n := hs.2.2.2.1
  have hfit : pos + n <= aU8VecLenTyped buf := by omega
  refine (.intro hpos (.intro hn (.intro hfit (fun hcls => ?_))))
  have h : (tag = 1 -> asn1_checked_asn1_bool_valid_p_typed buf pos n = true) /\
      (tag = 2 -> asn1_checked_asn1_int_valid_p_typed buf pos n = true) /\
      (tag = 3 -> asn1_checked_asn1_bitstring_valid_p_typed buf pos n = true) /\
      (tag = 5 -> asn1_checked_asn1_null_valid_p_typed buf pos n = true) /\
      (tag = 6 -> asn1_checked_asn1_oid_valid_p_typed buf pos n = true) /\
      (tag = 10 -> asn1_checked_asn1_int_valid_p_typed buf pos n = true) /\
      (tag = 12 -> asn1_checked_asn1_utf8_valid_p_typed buf pos n = true) /\
      (tag = 13 -> asn1_checked_asn1_oid_valid_p_typed buf pos n = true) /\
      (tag = 19 -> asn1_checked_asn1_printable_valid_p_typed buf pos n = true) /\
      (tag = 22 -> asn1_checked_asn1_ia5_valid_p_typed buf pos n = true) /\
      (tag = 23 -> asn1_checked_asn1_utctime_valid_p_typed buf pos n = true) /\
      (tag = 24 -> asn1_checked_asn1_gentime_valid_p_typed buf pos n = true) := by
    subst hcls
    repeat' apply And.intro
    all_goals
      intro ht; subst ht
      simpa only [hsp, Bool.not_true, Bool.false_eq_true, decide_true, Int.reduceEq, reduceDIte] using hok
  refine (.intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ ?_)))))))))
  . intro ht; have hb := (asn1_bool_valid_exact buf pos n).1 (h.1 ht); exact (.intro hb.1 hb.2.2.2)
  . intro ht
    have hi := (asn1_int_valid_exact buf pos n).1 (by rcases ht with h2 | h10; exact h.2.1 h2; exact h.2.2.2.2.2.1 h10)
    exact (.intro hi.1 hi.2.2.2)
  . intro ht; have hbs := (asn1_bitstring_valid_exact buf pos n).1 (h.2.2.1 ht); exact (.intro hbs.1 hbs.2.2.2)
  . intro ht; exact ((asn1_null_valid_exact buf pos n).1 (h.2.2.2.1 ht)).1
  . intro ht
    have ho := asn1_oid_valid_sound buf pos n (by rcases ht with h6 | h13; exact h.2.2.2.2.1 h6;
                                                  exact h.2.2.2.2.2.2.2.1 h13)
    exact (.intro ho.1 ho.2.2.2)
  . intro ht; exact ((asn1_utf8_valid_iff_rfc3629 buf pos n).1 (h.2.2.2.2.2.2.1 ht)).2.2.2
  . intro ht; exact ((asn1_printable_valid_exact buf pos n).1 (h.2.2.2.2.2.2.2.2.1 ht)).2.2.2
  . intro ht; exact ((asn1_ia5_valid_exact buf pos n).1 (h.2.2.2.2.2.2.2.2.2.1 ht)).2.2.2
  . intro ht; have hu' := (asn1_utctime_valid_exact buf pos n).1 (h.2.2.2.2.2.2.2.2.2.2.1 ht)
    exact (.intro hu'.1 hu'.2.2.2)
  . intro ht; have hg' := (asn1_gentime_valid_exact buf pos n).1 (h.2.2.2.2.2.2.2.2.2.2.2 ht)
    exact (.intro hg'.1 hg'.2.2.2)

/-! ## Section 5: Iterative Bounded-Stack DER Container Traversal & SET OF Ordering -/

theorem asn1_slice_le_iff (buf : List Int) (a aEnd b bEnd : Int) : asn1_checked_asn1_slice_le_p_typed buf a aEnd b bEnd
    = true <-> 0 <= a /\ a <= aEnd /\ aEnd <= aU8VecLenTyped buf /\ 0 <= b /\ b <= bEnd /\ bEnd <= aU8VecLenTyped buf /\
    SliceLexLe (bufSlice buf a (aEnd - a).toNat) (bufSlice buf b (bEnd - b).toNat) := by
  have slice_le_loop_iff : forall (m : Nat) (buf : List Int) (a aEnd b bEnd : Int) (hrem : (m : Int) >= 0),
      a <= aEnd -> b <= bEnd ->
      (m : Int) = (if aEnd - a < bEnd - b then aEnd - a else bEnd - b) ->
      (asn1_checked_slice_le_loop_typed buf a aEnd b bEnd (m : Int) hrem = true <->
        SliceLexLe (bufSlice buf a (aEnd - a).toNat) (bufSlice buf b (bEnd - b).toNat)) := by
    intro m; induction m with
    | zero =>
      intro buf a aEnd b bEnd hrem ha hb hm
      rw [asn1_checked_slice_le_loop_typed]
      by_cases hae : a = aEnd
      . subst hae
        simp only [reduceDIte, Int.sub_self, Int.toNat_zero, bufSlice, true_iff]
        exact SliceLexLe.nil_left _
      . have hbe : b = bEnd := by split at hm <;> omega
        subst hbe
        simp only [hae, reduceDIte, Int.sub_self, Int.toNat_zero, bufSlice, Bool.false_eq_true, false_iff]
        have hpos : (aEnd - a).toNat = (aEnd - a - 1).toNat + 1 := by omega
        rw [hpos, bufSlice_cons_step]
        intro h; cases h
    | succ m ih =>
      intro buf a aEnd b bEnd hrem ha hb hm
      have hlt_a : a < aEnd := by split at hm <;> omega
      have hlt_b : b < bEnd := by split at hm <;> omega
      rw [asn1_checked_slice_le_loop_typed]
      simp only [show Not (a = aEnd) by omega, show Not (b = bEnd) by omega, show Not (((m + 1 : Nat) : Int) <= 0) by
        omega, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, reduceDIte]
      have hsa : (aEnd - a).toNat = (aEnd - (a + 1)).toNat + 1 := by omega
      have hsb : (bEnd - b).toNat = (bEnd - (b + 1)).toNat + 1 := by omega
      rw [hsa, hsb, bufSlice_cons_step, bufSlice_cons_step]
      by_cases hlt : asn1_checked_get_u8_typed buf a < asn1_checked_get_u8_typed buf b
      . simp only [hlt, reduceDIte, true_iff]
        exact SliceLexLe.lt_head hlt
      . simp only [hlt, reduceDIte]
        by_cases hgt : asn1_checked_get_u8_typed buf a > asn1_checked_get_u8_typed buf b
        . simp only [hgt, reduceDIte, Bool.false_eq_true, false_iff]
          generalize hba : asn1_checked_get_u8_typed buf a = ba at hgt |-
          generalize hbb : asn1_checked_get_u8_typed buf b = bb at hgt |-
          intro h; cases h with
          | lt_head h' => omega
          | eq_head _ => omega
        . simp only [hgt, reduceDIte]
          have heq : asn1_checked_get_u8_typed buf a = asn1_checked_get_u8_typed buf b := by omega
          rw [heq, ih buf (a + 1) aEnd (b + 1) bEnd (by omega) (by omega) (by omega)
              (by split at hm <;> split <;> omega)]
          constructor
          . intro h; exact SliceLexLe.eq_head h
          . intro h; cases h with
            | lt_head h' => omega
            | eq_head h' => exact h'
  unfold asn1_checked_asn1_slice_le_p_typed
  dsimp only
  by_cases hbad : a < 0 \/ aEnd < a \/ aEnd > aU8VecLenTyped buf \/ b < 0 \/ bEnd < b \/ bEnd > aU8VecLenTyped buf
  . have hc : (((((decide (a < 0) || decide (aEnd < a)) || decide (aEnd > aU8VecLenTyped buf)) ||
                 decide (b < 0)) || decide (bEnd < b)) || decide (bEnd > aU8VecLenTyped buf)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, reduceDIte, Bool.false_eq_true, false_iff]; omega
  . have hc : (((((decide (a < 0) || decide (aEnd < a)) || decide (aEnd > aU8VecLenTyped buf)) ||
                 decide (b < 0)) || decide (bEnd < b)) || decide (bEnd > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, reduceDIte]
    generalize hm_eq : (if aEnd - a < bEnd - b then aEnd - a else bEnd - b) = mVal
    have hm0 : 0 <= mVal := by rw [<- hm_eq]; split <;> omega
    have hmn : (mVal.toNat : Int) = mVal := by omega
    have hloop := slice_le_loop_iff mVal.toNat buf a aEnd b bEnd (by omega) (by omega) (by omega) (hmn.trans hm_eq.symm)
    have heq : asn1_checked_slice_le_loop_typed buf a aEnd b bEnd
        (if _h : aEnd - a < bEnd - b then aEnd - a else bEnd - b) (by split <;> omega) =
        asn1_checked_slice_le_loop_typed buf a aEnd b bEnd (mVal.toNat : Int) (by omega) := by
      congr 1; rw [hmn, <- hm_eq]; split <;> rfl
    rw [heq, hloop]
    exact (.intro (fun h => (.intro (by omega) (.intro (by omega) (.intro (by omega) (.intro (by omega) (.intro
        (by omega) (.intro (by omega) h))))))) (fun h => h.2.2.2.2.2.2))

theorem asn1_stack_len_exact (maxDepth : Int) : ((1 <= maxDepth /\ maxDepth <= 128) -> asn1_checked_asn1_stack_len_typed
    maxDepth = 4 + maxDepth * 4) /\ ((maxDepth < 1 \/ maxDepth > 128) -> asn1_checked_asn1_stack_len_typed maxDepth =
    -1) := by
  grind [asn1_checked_asn1_stack_len_typed, alien_fdiv_pos_eq, alien_fmod_pos_eq]

private theorem st_get_set_same (st : List Int) (i v : Int) (hi0 : 0 <= i) (hi1 : i < aI64VecLenTyped st) :
    asn1_checked_st_get_typed (asn1_checked_st_set_typed st i v) i = v := by
  rw [st_set_eq st i v hi0 hi1, st_get_eq _ i hi0 (by rw [alien_i64Len_set]; exact hi1),
      alien_i64Ref_set_same st i v hi0 hi1]

private theorem st_get_set_ne (st : List Int) (i j v : Int) (hi0 : 0 <= i) (hi1 : i < aI64VecLenTyped st) (hj0 : 0 <= j)
    (hj1 : j < aI64VecLenTyped st) (hne : Ne (j) (i)) : asn1_checked_st_get_typed (asn1_checked_st_set_typed st i v) j =
    asn1_checked_st_get_typed st j := by
  rw [st_set_eq st i v hi0 hi1, st_get_eq _ j hj0 (by rw [alien_i64Len_set]; exact hj1),
      st_get_eq st j hj0 hj1, alien_i64Ref_set_ne st i j v hi0 hj0 hne]

private theorem st_cont_gets (st : List Int) (npos ndepth nrem : Int) (hlen : 4 <= aI64VecLenTyped st) : aI64VecLenTyped
    (asn1_checked_st_cont_typed st npos ndepth nrem) = aI64VecLenTyped st /\ asn1_checked_st_get_typed
    (asn1_checked_st_cont_typed st npos ndepth nrem) 0 = 0 /\ asn1_checked_st_get_typed (asn1_checked_st_cont_typed st
    npos ndepth nrem) 1 = npos /\ asn1_checked_st_get_typed (asn1_checked_st_cont_typed st npos ndepth nrem) 2 = ndepth
    /\ asn1_checked_st_get_typed (asn1_checked_st_cont_typed st npos ndepth nrem) 3 = nrem /\ (forall j, 4 <= j -> j <
    aI64VecLenTyped st -> asn1_checked_st_get_typed (asn1_checked_st_cont_typed st npos ndepth nrem) j =
    asn1_checked_st_get_typed st j) := by
  unfold asn1_checked_st_cont_typed; dsimp only
  refine .intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ (fun j h1 h2 => ?_))))); all_goals
      (simp (disch := ((try simp only [st_set_len]); omega)) only [st_get_set_same, st_get_set_ne, st_set_len])

private theorem push_frame_gets (st : List Int) (d fend isSet ps pe : Int) (hd0 : 0 <= d) (hfit : 4 + d * 4 + 4 <=
    aI64VecLenTyped st) : aI64VecLenTyped (asn1_checked_push_frame_typed st d fend isSet ps pe) = aI64VecLenTyped st /\
    asn1_checked_st_get_typed (asn1_checked_push_frame_typed st d fend isSet ps pe) (4 + d * 4) = fend /\
    asn1_checked_st_get_typed (asn1_checked_push_frame_typed st d fend isSet ps pe) (4 + d * 4 + 1) = isSet /\
    asn1_checked_st_get_typed (asn1_checked_push_frame_typed st d fend isSet ps pe) (4 + d * 4 + 2) = ps /\
    asn1_checked_st_get_typed (asn1_checked_push_frame_typed st d fend isSet ps pe) (4 + d * 4 + 3) = pe /\ (forall j, 0
    <= j -> j < aI64VecLenTyped st -> (j < 4 + d * 4 \/ 4 + d * 4 + 4 <= j) -> asn1_checked_st_get_typed
    (asn1_checked_push_frame_typed st d fend isSet ps pe) j = asn1_checked_st_get_typed st j) := by
  unfold asn1_checked_push_frame_typed; dsimp only
  refine .intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ (fun j h1 h2 h3 => ?_))))); all_goals
      (simp (disch := ((try simp only [st_set_len]); omega)) only [st_get_set_same, st_get_set_ne, st_set_len])

private theorem set_record_elem_preserves_fend (st : List Int) (base pos eend j : Int) (hb0 : 0 <= base) (hb1 : base + 4
    <= aI64VecLenTyped st) (hj0 : 0 <= j) (hj1 : j < aI64VecLenTyped st) (hne2 : Ne (j) (base + 2)) (hne3 : Ne (j) (base
    + 3)) : asn1_checked_st_get_typed (asn1_checked_set_record_elem_typed st base pos eend) j =
    asn1_checked_st_get_typed st j := by
  unfold asn1_checked_set_record_elem_typed; split
  . have hl0 : aI64VecLenTyped (asn1_checked_st_set_typed st (base + 2) pos) = aI64VecLenTyped st := st_set_len _ _ _
    rw [st_get_set_ne _ (base + 3) j _ (by omega) (by omega) hj0 (by omega) hne3,
        st_get_set_ne _ (base + 2) j _ (by omega) (by omega) hj0 hj1 hne2]
  . rfl

/-- Frame-stack invariant for `walk-step` / `walk-loop`: slot 4 always holds `rootEnd` and active frames are nested. -/
def WalkStackInv (buf st : List Int) (depth maxDepth rootEnd : Int) : Prop :=
  1 <= depth /\ depth <= maxDepth /\ maxDepth <= 128 /\
  4 + maxDepth * 4 <= aI64VecLenTyped st /\
  0 < rootEnd /\ rootEnd <= aU8VecLenTyped buf /\
  asn1_checked_st_get_typed st 4 = rootEnd /\
  (forall k, 0 <= k -> k < depth -> asn1_checked_st_get_typed st (4 + k * 4) <= rootEnd)

private theorem scan_tag_next_le_end (buf : List Int) (pos endv : Int) (hge : Not (asn1_checked_scan_tag_next_typed buf
    pos endv < 0)) : 0 <= pos /\ pos < asn1_checked_scan_tag_next_typed buf pos endv /\ asn1_checked_scan_tag_next_typed
    buf pos endv <= endv /\ endv <= aU8VecLenTyped buf := by
  grind (splits := 40) [asn1_checked_asn1_universal_pc_ok_p_typed, asn1_checked_get_u8_typed,
    asn1_checked_scan_high_tag_next_typed, asn1_checked_scan_tag_next_typed, alien_fdiv_pos_eq, alien_fmod_pos_eq]

private theorem scan_len_next_le_end (buf : List Int) (pos endv : Int) (hge : Not (asn1_checked_scan_len_next_typed buf
    pos endv < 0)) : 0 <= pos /\ pos < asn1_checked_scan_len_next_typed buf pos endv /\ asn1_checked_scan_len_next_typed
    buf pos endv <= endv /\ endv <= aU8VecLenTyped buf /\ 0 <= asn1_checked_scan_len_val_typed buf pos /\
    asn1_checked_scan_len_next_typed buf pos endv + asn1_checked_scan_len_val_typed buf pos <= endv := by
  have := get_u8_bounds buf pos; have := get_u8_bounds buf (pos + 1); have := get_u8_bounds buf (pos + 2)
  have := get_u8_bounds buf (pos + 3); have := get_u8_bounds buf (pos + 4)
  grind (splits := 40) [asn1_checked_asn1_scan_len_typed, asn1_checked_scan_len_next_typed,
    asn1_checked_scan_len_val_typed]

private theorem walk_step_preserves_inv (buf st : List Int) (pos depth maxDepth remItems rootEnd : Int) (strictSet :
    Bool) (hinv : WalkStackInv buf st depth maxDepth rootEnd) :
    let st1 := asn1_checked_walk_step_typed buf pos depth maxDepth remItems strictSet st; aI64VecLenTyped st1 =
    aI64VecLenTyped st /\ (asn1_checked_st_get_typed st1 0 = 0 -> WalkStackInv buf st1 (asn1_checked_st_get_typed st1 2)
    maxDepth rootEnd) /\ (asn1_checked_st_get_typed st1 0 > 0 -> asn1_checked_st_get_typed st1 0 = rootEnd) := by
  have (.intro hd1 (.intro hdm (.intro hm128 (.intro hslen (.intro hre0 (.intro hrebuf (.intro hslot4 hframes))))))) :=
      hinv
  dsimp only; generalize hres : asn1_checked_walk_step_typed buf pos depth maxDepth remItems strictSet st = res
  unfold asn1_checked_walk_step_typed at hres; dsimp only at hres; have hstpos : 0 < aI64VecLenTyped st := by omega
  generalize hbase : 4 + (depth - 1) * 4 = base at hres
  generalize hfend : asn1_checked_st_get_typed st base = fend at hres; by_cases hpe : pos = fend
  . simp only [hpe, reduceDIte] at hres; by_cases htop0 : depth - 1 = 0
    . simp only [htop0, reduceDIte] at hres; have hval : fend = rootEnd := by
        rw [<- hfend, <- hbase, htop0]; simpa using hslot4
      subst hres; refine (.intro (st_ret_len _ _) (.intro (fun h0 => ?_) (fun _ => ?_)))
      . rw [st_ret_get0 _ _ hstpos, hval] at h0; omega
      . rw [st_ret_get0 _ _ hstpos, hval]
    . simp only [htop0, reduceDIte] at hres; subst hres; have hc := st_cont_gets st fend (depth - 1) remItems (by omega)
      refine (.intro hc.1 (.intro (fun _ => ?_) (fun hgt => by rw [hc.2.1] at hgt; omega))); rw [hc.2.2.2.1]
      refine (.intro (by omega) (.intro (by omega) (.intro hm128 (.intro (by rw [hc.1]; exact hslen) (.intro hre0
          (.intro hrebuf (.intro (by rw [hc.2.2.2.2.2 4 (by omega) (by omega)]; exact hslot4) (fun k hk0 hkd
          => by rw [hc.2.2.2.2.2 (4 + k * 4) (by omega) (by omega)]; exact hframes k hk0 (by omega)))))))))
  . simp only [hpe, reduceDIte] at hres; by_cases hpg : pos > fend
    . simp only [hpg, reduceDIte] at hres; subst hres
      refine (.intro (st_ret_len _ _) (.intro (fun h0 => by rw [st_ret_get0 _ _ hstpos] at h0; omega) (fun hgt
          => by rw [st_ret_get0 _ _ hstpos] at hgt; omega)))
    . simp only [hpg, reduceDIte] at hres; by_cases hrem : remItems <= 0
      . simp only [hrem, reduceDIte] at hres; subst hres
        refine (.intro (st_ret_len _ _) (.intro (fun h0 => by rw [st_ret_get0 _ _ hstpos] at h0; omega) (fun hgt
            => by rw [st_ret_get0 _ _ hstpos] at hgt; omega)))
      . simp only [hrem, reduceDIte] at hres
        generalize htn_eq : asn1_checked_scan_tag_next_typed buf pos fend = tnext at hres; by_cases htn : tnext < 0
        . simp only [htn, reduceDIte] at hres; subst hres
          refine (.intro (st_ret_len _ _) (.intro (fun h0 => by rw [st_ret_get0 _ _ hstpos] at h0; omega) (fun hgt
              => by rw [st_ret_get0 _ _ hstpos] at hgt; omega)))
        . simp only [htn, reduceDIte] at hres
          generalize hvp_eq : asn1_checked_scan_len_next_typed buf tnext fend = vpos at hres; by_cases hvp : vpos < 0
          . simp only [hvp, reduceDIte] at hres; subst hres
            refine (.intro (st_ret_len _ _) (.intro (fun h0 => by rw [st_ret_get0 _ _ hstpos] at h0; omega) (fun hgt
                => by rw [st_ret_get0 _ _ hstpos] at hgt; omega)))
          . simp only [hvp, reduceDIte] at hres
            have hlb := scan_len_next_le_end buf tnext fend (by rw [hvp_eq]; exact hvp); rw [hvp_eq] at hlb
            have hfe : fend <= rootEnd := by rw [<- hfend, <- hbase]; exact hframes (depth - 1) (by omega) (by omega)
            generalize hvl_eq : asn1_checked_scan_len_val_typed buf tnext = vlen at hres hlb
            generalize hee_eq : vpos + vlen = eend at hres hlb
            by_cases hso : asn1_checked_set_order_ok_p_typed buf st base pos eend = true
            . simp only [hso, Bool.not_true, Bool.false_eq_true, reduceDIte] at hres
              generalize hst1_eq : asn1_checked_set_record_elem_typed st base pos eend = st1 at hres
              have hst1_len : aI64VecLenTyped st1 = aI64VecLenTyped st := by
                rw [<- hst1_eq]; exact set_record_elem_len _ _ _ _
              have hst1_f : forall k, 0 <= k -> k < depth ->
                  asn1_checked_st_get_typed st1 (4 + k * 4) = asn1_checked_st_get_typed st (4 + k *
                      4) := fun k hk0 hkd => by
                rw [<- hst1_eq]; exact set_record_elem_preserves_fend st base pos eend (4 + k * 4)
                  (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
              by_cases hpc : decide (Int.fmod (Int.fdiv (asn1_checked_get_u8_typed buf pos) 32) 2 = 1) = true
              . simp only [hpc, Bool.not_true, Bool.false_eq_true, reduceDIte] at hres; by_cases hmd : depth >= maxDepth
                . simp only [hmd, reduceDIte] at hres; subst hres
                  refine (.intro ((st_ret_len _ _).trans hst1_len) (.intro (fun h0
                      => by rw [st_ret_get0 _ _ (by omega)] at h0; omega) (fun hgt
                      => by rw [st_ret_get0 _ _ (by omega)] at hgt; omega)))
                . simp only [hmd, reduceDIte] at hres; subst hres; have hchild : forall (ss : Bool),
                      let st2 := asn1_checked_push_child_frame_typed st1 depth eend ss
                        (Int.fdiv (asn1_checked_get_u8_typed buf pos) 64)
                        (asn1_checked_scan_tag_val_typed buf pos fend)
                      let st3 := asn1_checked_st_cont_typed st2 vpos (depth + 1) (remItems - 1)
                      aI64VecLenTyped st3 = aI64VecLenTyped st /\
                      (asn1_checked_st_get_typed st3 0 = 0 ->
                        WalkStackInv buf st3 (asn1_checked_st_get_typed st3 2) maxDepth rootEnd) /\
                      (asn1_checked_st_get_typed st3 0 > 0 ->
                        asn1_checked_st_get_typed st3 0 = rootEnd) := fun ss => by
                    dsimp only; generalize hst2_eq : asn1_checked_push_child_frame_typed st1 depth eend ss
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
                    refine And.intro ((hc.1.trans hp2.1).trans hst1_len) (And.intro (fun _ => ?_) (fun hgt
                        => by rw [hc.2.1] at hgt; omega))
                    rw [hc.2.2.2.1]; refine And.intro (by omega) (And.intro (by omega) (And.intro hm128
                      (And.intro (by rw [hc.1, hp2.1, hst1_len]; exact hslen)
                        (And.intro hre0 (And.intro hrebuf (And.intro ?_ ?_))))))
                    { rw [hc.2.2.2.2.2 4 (by omega) (by omega),
                          hp2.2.2 4 (by omega) (by omega) (Or.inl (by omega)),
                          show asn1_checked_st_get_typed st1 4 = asn1_checked_st_get_typed st
                              4 by simpa using hst1_f 0 (by omega) (by omega)]; exact hslot4 }
                    { intro k hk0 hkd
                      rw [hc.2.2.2.2.2 (4 + k * 4) (by omega) (by omega)]; by_cases hke : k = depth
                      { subst hke; rw [hp2.2.1]; omega }
                      { rw [hp2.2.2 (4 + k * 4) (by omega) (by omega) (Or.inl (by omega)),
                            hst1_f k hk0 (by omega)]; exact hframes k hk0 (by omega) } }
                  exact (by
                    first
                    | with_reducible exact hchild _
                    | (have hc := st_cont_gets st1 eend depth (remItems - 1) (by omega)
                       refine And.intro (hc.1.trans hst1_len) (And.intro (fun _ => ?_) (fun hgt
                           => by rw [hc.2.1] at hgt; omega))
                       rw [hc.2.2.2.1]; refine And.intro hd1 (And.intro hdm (And.intro hm128
                         (And.intro (by rw [hc.1, hst1_len]; exact hslen)
                           (And.intro hre0 (And.intro hrebuf
                             (And.intro
                               (by rw [hc.2.2.2.2.2 4 (by omega) (by omega),
                                       show asn1_checked_st_get_typed st1 4 = asn1_checked_st_get_typed st
                                           4 by simpa using hst1_f 0 (by omega) (by omega)]; exact hslot4)
                               (fun k hk0 hkd
                                   => by rw [hc.2.2.2.2.2 (4 + k * 4) (by omega) (by omega), hst1_f k hk0 hkd];
                                         exact hframes k hk0 hkd)))))))))
              . simp only [show decide (Int.fmod (Int.fdiv (asn1_checked_get_u8_typed buf pos) 32) 2 = 1) = false by
                             cases h : decide (Int.fmod (Int.fdiv (asn1_checked_get_u8_typed buf pos) 32) 2 = 1)
                             . rfl
                             . exact False.elim (hpc h),
                           Bool.not_false, reduceDIte] at hres
                by_cases hpr : asn1_checked_asn1_prim_content_valid_p_typed buf
                    (Int.fdiv (asn1_checked_get_u8_typed buf pos) 64)
                    (asn1_checked_scan_tag_val_typed buf pos fend) vpos vlen = true
                . simp only [hpr, reduceDIte] at hres; subst hres
                  have hc := st_cont_gets st1 eend depth (remItems - 1) (by omega)
                  refine (.intro (hc.1.trans hst1_len) (.intro (fun _ => ?_) (fun hgt => by rw [hc.2.1] at hgt; omega)))
                  rw [hc.2.2.2.1]
                  refine (.intro hd1 (.intro hdm (.intro hm128 (.intro (by rw [hc.1, hst1_len]; exact hslen) (.intro
                      hre0 (.intro hrebuf (.intro (by rw [hc.2.2.2.2.2 4 (by omega) (by omega),
                                 show asn1_checked_st_get_typed st1 4 = asn1_checked_st_get_typed st
                                     4 by simpa using hst1_f 0 (by omega) (by omega)]; exact hslot4) (fun k hk0 hkd
                                     => by rw [hc.2.2.2.2.2 (4 + k * 4) (by omega) (by omega), hst1_f k hk0 hkd];
                                           exact hframes k hk0 hkd))))))))
                . simp only [show asn1_checked_asn1_prim_content_valid_p_typed buf
                               (Int.fdiv (asn1_checked_get_u8_typed buf pos) 64)
                               (asn1_checked_scan_tag_val_typed buf pos fend) vpos vlen = false by
                               cases h : asn1_checked_asn1_prim_content_valid_p_typed buf _ _ _ _
                               . rfl
                               . exact False.elim (hpr h),
                             Bool.false_eq_true, reduceDIte] at hres; subst hres
                  refine (.intro ((st_ret_len _ _).trans hst1_len) (.intro (fun h0
                      => by rw [st_ret_get0 _ _ (by omega)] at h0; omega) (fun hgt
                      => by rw [st_ret_get0 _ _ (by omega)] at hgt; omega)))
            . simp only [show asn1_checked_set_order_ok_p_typed buf st base pos eend = false by
                           cases h : asn1_checked_set_order_ok_p_typed buf st base pos eend
                           . rfl
                           . exact False.elim (hso h),
                         Bool.not_false, reduceDIte] at hres; subst hres
              refine (.intro (st_ret_len _ _) (.intro (fun h0 => by rw [st_ret_get0 _ _ hstpos] at h0; omega) (fun hgt
                  => by rw [st_ret_get0 _ _ hstpos] at hgt; omega)))

private theorem walk_loop_sound (m : Nat) : forall (buf st : List Int) (pos depth maxDepth remItems rootEnd : Int)
    (strictSet : Bool) (hfuel : (m : Int) >= 0), WalkStackInv buf st depth maxDepth rootEnd ->
    let out := asn1_checked_walk_loop_typed buf pos depth maxDepth remItems strictSet st (m : Int) hfuel;
    aI64VecLenTyped out = aI64VecLenTyped st /\ (asn1_checked_st_get_typed out 0 >= 0 -> asn1_checked_st_get_typed out 0
    = rootEnd) := by
  induction m with
  | zero =>
    intro buf st pos depth maxDepth remItems rootEnd strictSet hfuel hinv
    have (.intro hd1 (.intro _ (.intro _ (.intro hslen (.intro _ (.intro _ (.intro _ _))))))) := hinv; dsimp only
    rw [asn1_checked_walk_loop_typed]
    simp only [show Not (depth <= 0) by omega, show ((0 : Nat) : Int) <= 0 by omega, reduceDIte]
    exact (.intro (st_ret_len _ _) (fun hge => by rw [st_ret_get0 _ _ (by omega)] at hge; omega))
  | succ m ih =>
    intro buf st pos depth maxDepth remItems rootEnd strictSet hfuel hinv; have hd1 := hinv.1; dsimp only
    rw [asn1_checked_walk_loop_typed]
    simp only [show Not (depth <= 0) by omega, show Not (((m + 1 : Nat) : Int) <= 0) by omega,
               show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, reduceDIte]
    have hstep := walk_step_preserves_inv buf st pos depth maxDepth remItems rootEnd strictSet hinv; dsimp only at hstep
    generalize hst1 : asn1_checked_walk_step_typed buf pos depth maxDepth remItems strictSet st = st1 at hstep |-
    by_cases h0 : asn1_checked_st_get_typed st1 0 = 0
    . simp only [h0, reduceDIte]
      have hrec := ih buf st1 (asn1_checked_st_get_typed st1 1) (asn1_checked_st_get_typed st1 2)
        maxDepth (asn1_checked_st_get_typed st1 3) rootEnd strictSet (by omega) (hstep.2.1 h0)
      exact (.intro (hrec.1.trans hstep.1) hrec.2)
    . simp only [h0, reduceDIte]; exact (.intro hstep.1 (fun hge => hstep.2.2 (by omega)))

theorem asn1_validate_bounds_and_guards (buf st : List Int) (off n maxDepth maxItems : Int) (strictSet : Bool) :
    -- 1. asn1-validate-with-stack fails closed with -1 on bad depth, undersized/empty stack, bad span, or bad max-items
    ((maxDepth < 1 \/ maxDepth > 128 \/ aI64VecLenTyped st < 1 \/
      aI64VecLenTyped st < 4 + maxDepth * 4 \/
      off < 0 \/ n <= 0 \/ off + n > aU8VecLenTyped buf \/
      maxItems < 1 \/ maxItems > 1048576) ->
      asn1_checked_asn1_validate_with_stack_typed buf off n maxDepth maxItems strictSet st = -1) /\
    -- 2. asn1-validate fails closed with -1 on bad depth, bad span, or bad max-items
    ((maxDepth < 1 \/ maxDepth > 128 \/
      off < 0 \/ n <= 0 \/ off + n > aU8VecLenTyped buf \/
      maxItems < 1 \/ maxItems > 1048576) ->
      asn1_checked_asn1_validate_typed buf off n maxDepth maxItems strictSet = -1) /\
    -- 3. asn1-valid? exact characterization
    (asn1_checked_asn1_valid_p_typed buf off n maxDepth maxItems strictSet = true <->
      0 <= off /\ 0 < n /\ off + n <= aU8VecLenTyped buf /\
      asn1_checked_asn1_validate_typed buf off n maxDepth maxItems strictSet = off + n) := by
  have := check_span_iff (aU8VecLenTyped buf) off n; have := alien_u8Len_nonneg buf
  have hs := asn1_stack_len_exact maxDepth
  grind (splits := 30) [asn1_checked_asn1_validate_with_stack_typed, asn1_checked_asn1_validate_typed,
    asn1_checked_asn1_valid_p_typed, asn1_checked_asn1_validate_into_typed, st_ret_get0, st_ret_len, alien_i64Len_make]

theorem asn1_validate_sound (buf : List Int) (off n maxDepth maxItems res : Int) (strictSet : Bool) (hok :
    asn1_checked_asn1_validate_typed buf off n maxDepth maxItems strictSet = res) (hge : 0 <= res) : 0 <= off /\ 0 < n
    /\ off + n <= aU8VecLenTyped buf /\ 1 <= maxDepth /\ maxDepth <= 128 /\ 1 <= maxItems /\ maxItems <= 1048576 /\
    let tnext := asn1_checked_scan_tag_next_typed buf off (off + n);
    let vpos := asn1_checked_scan_len_next_typed buf tnext (off + n);
    let vlen := asn1_checked_scan_len_val_typed buf tnext; 0 <= tnext /\ 0 <= vpos /\ off < res /\ res = vpos + vlen /\
    res <= off + n /\ (decide ((asn1_checked_get_u8_typed buf off / 32) % 2 = 1) = false ->
    asn1_checked_asn1_prim_content_valid_p_typed buf (asn1_checked_get_u8_typed buf off / 64)
    (asn1_checked_scan_tag_val_typed buf off (off + n)) vpos vlen = true) := by
  by_cases hbad : maxDepth < 1 \/ maxDepth > 128 \/ off < 0 \/ n <= 0 \/
      off + n > aU8VecLenTyped buf \/ maxItems < 1 \/ maxItems > 1048576
  . have := (asn1_validate_bounds_and_guards buf [] off n maxDepth maxItems strictSet).2.1 hbad
    rw [this] at hok; omega
  . have hd_ok : 1 <= maxDepth /\ maxDepth <= 128 := by omega
    have hslen := (asn1_stack_len_exact maxDepth).1 hd_ok
    have hst_len := alien_i64Len_make (4 + maxDepth * 4) 0 (by omega)
    have hsp_t : asn1_checked_check_span_typed (aU8VecLenTyped buf) off n = true :=
      (check_span_iff _ _ _).2 (.intro (alien_u8Len_nonneg buf) (.intro (by omega) (.intro (by omega) (.intro (by omega)
          (by omega)))))
    unfold asn1_checked_asn1_validate_typed asn1_checked_asn1_validate_with_stack_typed
        asn1_checked_asn1_validate_into_typed at hok
    simp only [show (decide (maxDepth < 1) || decide (maxDepth > 128)) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               hslen, hst_len, hsp_t,
               show (decide (4 + maxDepth * 4 >= 1) && decide (4 + maxDepth * 4 <= 516)) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               show ((decide (4 + maxDepth * 4 < 1) || decide (4 + maxDepth * 4 < 1)) ||
                     decide (4 + maxDepth * 4 < 4 + maxDepth * 4)) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               show Not (4 + maxDepth * 4 < 1) by omega,
               show Not (4 + maxDepth * 4 < 4 + maxDepth * 4) by omega,
               show Not (off < 0) by omega, show Not (n <= 0) by omega,
               show Not (maxItems < 1) by omega,
               show decide (maxItems > 1048576) = false by simp only [decide_eq_false_iff_not]; omega,
               decide_false, Bool.false_or, Bool.not_true, Bool.false_eq_true, reduceDIte] at hok
    dsimp only at hok |-
    generalize htn_eq : asn1_checked_scan_tag_next_typed buf off (off + n) = tnext at hok |-
    by_cases htn : tnext < 0
    . simp only [htn, reduceDIte] at hok
      rw [st_ret_get0 _ _ (by rw [hst_len]; omega)] at hok; omega
    . simp only [htn, reduceDIte] at hok
      have htb := scan_tag_next_le_end buf off (off + n) (by rw [htn_eq]; exact htn)
      rw [htn_eq] at htb
      generalize hvp_eq : asn1_checked_scan_len_next_typed buf tnext (off + n) = vpos at hok |-
      by_cases hvp : vpos < 0
      . simp only [hvp, reduceDIte] at hok
        rw [st_ret_get0 _ _ (by rw [hst_len]; omega)] at hok; omega
      . simp only [hvp, reduceDIte] at hok
        have hlb := scan_len_next_le_end buf tnext (off + n) (by rw [hvp_eq]; exact hvp)
        rw [hvp_eq] at hlb
        have hfd64 := alien_fdiv_pos_eq (asn1_checked_get_u8_typed buf off) 64 (by omega)
        have hfd32 := alien_fdiv_pos_eq (asn1_checked_get_u8_typed buf off) 32 (by omega)
        have hfm2 := alien_fmod_pos_eq (asn1_checked_get_u8_typed buf off / 32) 2 (by omega)
        rw [hfd64, hfd32, hfm2] at hok
        generalize hvl_eq : asn1_checked_scan_len_val_typed buf tnext = vlen at hok hlb |-
        generalize hee_eq : vpos + vlen = eend at hok hlb |-
        by_cases hpc : decide ((asn1_checked_get_u8_typed buf off / 32) % 2 = 1) = true
        . simp only [hpc, Bool.not_true, Bool.false_eq_true, reduceDIte] at hok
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
            refine (.intro (by omega) (.intro hd_ok.1 (.intro hd_ok.2 (.intro (by rw [hpf.1, hst_len]; omega) (.intro
                (by omega) (.intro (by omega) (.intro (by simpa using hpf.2.1) (fun k hk0 hkd => ?_))))))))
            have hk0' : k = 0 := by omega
            subst hk0'; have h4 := hpf.2.1; simp only [Int.zero_mul, Int.add_zero] at h4 |-; omega
          have hfuel0 : 0 <= (2 * if _h : maxItems < n then maxItems else n) + 4 := by split <;> omega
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
          exact (.intro (by omega) (.intro (by omega) (.intro (by omega) (.intro hd_ok.1 (.intro hd_ok.2 (.intro
              (by omega) (.intro (by omega) (.intro (by omega) (.intro (by omega) (.intro (by omega) (.intro hres_eq
              (.intro (by omega) (fun hf => by rw [hpc] at hf; cases hf)))))))))))))
        . have hpcf : decide ((asn1_checked_get_u8_typed buf off / 32) % 2 = 1) = false := by
            cases h : decide ((asn1_checked_get_u8_typed buf off / 32) % 2 = 1)
            . rfl
            . exact False.elim (hpc h)
          simp only [hpcf, Bool.not_false, reduceDIte] at hok
          by_cases hpr : asn1_checked_asn1_prim_content_valid_p_typed buf
              (asn1_checked_get_u8_typed buf off / 64)
              (asn1_checked_scan_tag_val_typed buf off (off + n)) vpos vlen = true
          . simp only [hpr, reduceDIte] at hok
            rw [st_ret_get0 _ _ (by rw [hst_len]; omega)] at hok
            exact (.intro (by omega) (.intro (by omega) (.intro (by omega) (.intro hd_ok.1 (.intro hd_ok.2 (.intro
                (by omega) (.intro (by omega) (.intro (by omega) (.intro (by omega) (.intro (by omega) (.intro hok.symm
                (.intro (by omega) (fun _ => hpr)))))))))))))
          . simp only [show asn1_checked_asn1_prim_content_valid_p_typed buf
                         (asn1_checked_get_u8_typed buf off / 64)
                         (asn1_checked_scan_tag_val_typed buf off (off + n)) vpos vlen = false by
                         cases h : asn1_checked_asn1_prim_content_valid_p_typed buf _ _ _ _
                         . rfl
                         . exact False.elim (hpr h),
                       Bool.false_eq_true, reduceDIte] at hok
            rw [st_ret_get0 _ _ (by rw [hst_len]; omega)] at hok; omega

theorem asn1_walk_step_rejects_items_depth_set_and_prim (buf st : List Int)
    (pos depth maxDepth remItems : Int) (strictSet : Bool)
    (hd1 : 1 <= depth) (hslen : 4 + depth * 4 <= aI64VecLenTyped st)
    (hlt : pos < asn1_checked_st_get_typed st (4 + (depth - 1) * 4)) :
    let base := 4 + (depth - 1) * 4
    let fend := asn1_checked_st_get_typed st base
    -- 1. remItems <= 0 -> -6
    (remItems <= 0 ->
      asn1_checked_st_get_typed (asn1_checked_walk_step_typed buf pos depth maxDepth remItems strictSet st) 0 = -6) /\
    -- 2. Strict SET OF out-of-order element -> -7
    (remItems > 0 ->
      let tnext := asn1_checked_scan_tag_next_typed buf pos fend
      let vpos := asn1_checked_scan_len_next_typed buf tnext fend
      let eend := vpos + asn1_checked_scan_len_val_typed buf tnext
      0 <= tnext -> 0 <= vpos ->
      asn1_checked_st_get_typed st (base + 1) = 1 ->
      0 <= asn1_checked_st_get_typed st (base + 2) ->
      asn1_checked_asn1_slice_le_p_typed buf (asn1_checked_st_get_typed st (base + 2))
        (asn1_checked_st_get_typed st (base + 3)) pos eend = false ->
      asn1_checked_st_get_typed (asn1_checked_walk_step_typed buf pos depth maxDepth remItems strictSet st) 0 = -7) /\
    -- 3. Constructed child at depth >= maxDepth -> -9
    (remItems > 0 -> depth >= maxDepth ->
      let tnext := asn1_checked_scan_tag_next_typed buf pos fend
      let vpos := asn1_checked_scan_len_next_typed buf tnext fend
      let eend := vpos + asn1_checked_scan_len_val_typed buf tnext
      0 <= tnext -> 0 <= vpos ->
      asn1_checked_set_order_ok_p_typed buf st base pos eend = true ->
      (asn1_checked_get_u8_typed buf pos / 32) % 2 = 1 ->
      asn1_checked_st_get_typed (asn1_checked_walk_step_typed buf pos depth maxDepth remItems strictSet st) 0 = -9) /\
    -- 4. Invalid primitive content -> -8
    (remItems > 0 ->
      let tnext := asn1_checked_scan_tag_next_typed buf pos fend
      let vpos := asn1_checked_scan_len_next_typed buf tnext fend
      let vlen := asn1_checked_scan_len_val_typed buf tnext
      let eend := vpos + vlen
      0 <= tnext -> 0 <= vpos ->
      asn1_checked_set_order_ok_p_typed buf st base pos eend = true ->
      (asn1_checked_get_u8_typed buf pos / 32) % 2 = 0 ->
      asn1_checked_asn1_prim_content_valid_p_typed buf (asn1_checked_get_u8_typed buf pos / 64)
        (asn1_checked_scan_tag_val_typed buf pos fend) vpos vlen = false ->
      asn1_checked_st_get_typed (asn1_checked_walk_step_typed buf pos depth maxDepth remItems strictSet st) 0 = -8)
    := by
  dsimp only; have := get_u8_bounds buf pos
  grind (splits := 40) [asn1_checked_walk_step_typed, asn1_checked_set_order_ok_p_typed, st_ret_get0,
    set_record_elem_len, alien_fdiv_pos_eq, alien_fmod_pos_eq]

/-! ## Section 5b: End-to-End `set-record-elem` & Nested `DerValidTree` Soundness -/

mutual
  /-- Independent textbook DER TLV tree validity on `buf[start..stop)` under `strictSet`:
      every node has a valid X.690 DER tag header (`x690UniversalPcOkSpec`), minimal definite length
      summing exactly to `stop`, primitive nodes satisfy `DerPrimValid`, and constructed nodes
      partition `[vpos, stop)` into contiguous valid `DerValidTree` children; when `strictSet = true`,
      every universal `SET` (cls = 0, tag = 17) child sequence is monotonically non-decreasing in
      `SliceLexLe` across all nesting depths. -/
  inductive DerValidTree (buf : List Int) (strictSet : Bool) : Int -> Int -> Prop where
    | prim {start tnext vpos vlen cls tag : Int} :
        asn1_checked_asn1_scan_tag_typed buf start (vpos + vlen) =
          Asn1CheckedAsn1tagres.asn1_checked_asn1tagres cls false tag tnext 0 ->
        asn1_checked_asn1_scan_len_typed buf tnext (vpos + vlen) =
          Asn1CheckedAsn1lenres.asn1_checked_asn1lenres vlen vpos 0 ->
        DerPrimValid buf cls tag vpos vlen ->
        DerValidTree buf strictSet start (vpos + vlen)
    | cons {start tnext vpos vlen cls tag : Int} :
        asn1_checked_asn1_scan_tag_typed buf start (vpos + vlen) =
          Asn1CheckedAsn1tagres.asn1_checked_asn1tagres cls true tag tnext 0 ->
        asn1_checked_asn1_scan_len_typed buf tnext (vpos + vlen) =
          Asn1CheckedAsn1lenres.asn1_checked_asn1lenres vlen vpos 0 ->
        DerValidChildren buf strictSet ((strictSet && decide (cls = 0)) && decide (tag = 17)) none vpos (vpos + vlen) ->
        DerValidTree buf strictSet start (vpos + vlen)

  inductive DerValidChildren (buf : List Int) (strictSet : Bool) : Bool -> Option (Prod Int
      Int) -> Int -> Int -> Prop where
    | done {isSet : Bool} {prev : Option (Prod Int Int)} {stop : Int} :
        DerValidChildren buf strictSet isSet prev stop stop
    | step {isSet : Bool} {prev : Option (Prod Int Int)} {cur mid stop : Int} :
        DerValidTree buf strictSet cur mid ->
        (isSet = true -> forall ps pe, prev = some (ps, pe) ->
          0 <= ps /\ ps <= pe /\ pe <= aU8VecLenTyped buf /\
          0 <= cur /\ cur <= mid /\ mid <= aU8VecLenTyped buf /\
          SliceLexLe (bufSlice buf ps (pe - ps).toNat) (bufSlice buf cur (mid - cur).toNat)) ->
        DerValidChildren buf strictSet isSet (if isSet then some (cur, mid) else prev) mid stop ->
        DerValidChildren buf strictSet isSet prev cur stop
end

/-- Previously recorded sibling slice `(ps, pe)` stored in stack frame `k`, or `none` when `ps < 0`. -/
def framePrev (st : List Int) (k : Int) : Option (Prod Int Int) :=
  let base := 4 + k * 4
  if asn1_checked_st_get_typed st (base + 2) >= 0 then
    some (asn1_checked_st_get_typed st (base + 2), asn1_checked_st_get_typed st (base + 3))
  else none

/-- Inductive stack-continuation invariant for `walk-loop`: if the currently open top frame
    completes its remaining children `[pos, fend_top)`, every enclosing frame closes cleanly
    and `Goal` holds. -/
inductive ValidContStack (buf : List Int) (strictSet : Bool) (Goal : Prop) :
    List Int -> Nat -> Int -> Prop where
  | root {st : List Int} {pos fend0 : Int} {isSet0 : Bool} :
      asn1_checked_st_get_typed st 4 = fend0 ->
      (asn1_checked_st_get_typed st 5 = 1 <-> isSet0 = true) ->
      (DerValidChildren buf strictSet isSet0 (framePrev st 0) pos fend0 -> Goal) ->
      ValidContStack buf strictSet Goal st 1 pos
  | child {st : List Int} {d : Nat} {pos fendD : Int} {isSetD : Bool} :
      d >= 1 ->
      asn1_checked_st_get_typed st (4 + (d : Int) * 4) = fendD ->
      (asn1_checked_st_get_typed st (4 + (d : Int) * 4 + 1) = 1 <-> isSetD = true) ->
      (DerValidChildren buf strictSet isSetD (framePrev st d) pos fendD ->
        ValidContStack buf strictSet Goal st d fendD) ->
      ValidContStack buf strictSet Goal st (d + 1) pos

private theorem framePrev_congr {st1 st2 : List Int} {k : Int} (h2 : asn1_checked_st_get_typed st2 (4 + k * 4 + 2) =
    asn1_checked_st_get_typed st1 (4 + k * 4 + 2)) (h3 : asn1_checked_st_get_typed st2 (4 + k * 4 + 3) =
    asn1_checked_st_get_typed st1 (4 + k * 4 + 3)) : framePrev st2 k = framePrev st1 k := by
  unfold framePrev; dsimp only; rw [h2, h3]

private theorem validContStack_congr {buf : List Int} {strictSet : Bool} {Goal : Prop} {st1 st2 : List Int} {d : Nat}
    {pos : Int} (h : ValidContStack buf strictSet Goal st1 d pos) (heq : forall j, 4 <= j -> j < 4 + (d : Int) * 4 ->
    asn1_checked_st_get_typed st2 j = asn1_checked_st_get_typed st1 j) : ValidContStack buf strictSet Goal st2 d pos
    := by
  induction h with
  | root hfend hiset hgoal =>
    have h4 := heq 4 (by omega) (by omega); have h5 := heq 5 (by omega) (by omega)
    have hfp : framePrev st2 0 = framePrev _ 0 :=
      framePrev_congr (heq 6 (by omega) (by omega)) (heq 7 (by omega) (by omega))
    exact ValidContStack.root (h4.trans hfend) (by rw [h5]; exact hiset) (by rw [hfp]; exact hgoal)
  | child hd' hfend hiset hnext ih =>
    rename_i d' pos' fendD' isSetD'; have hf := heq (4 + (d' : Int) * 4) (by omega) (by omega)
    have hi := heq (4 + (d' : Int) * 4 + 1) (by omega) (by omega); have hfp : framePrev st2 d' = framePrev _ d' :=
      framePrev_congr (heq (4 + (d' : Int) * 4 + 2) (by omega) (by omega))
        (heq (4 + (d' : Int) * 4 + 3) (by omega) (by omega))
    exact ValidContStack.child hd' (hf.trans hfend) (by rw [hi]; exact hiset)
      (fun hch => ih (by rw [<- hfp]; exact hch) (fun j hj0 hj1 => heq j hj0 (by omega)))

private theorem validContStack_inv_one {buf : List Int} {strictSet : Bool} {Goal : Prop} {st : List Int} {pos : Int} (h
    : ValidContStack buf strictSet Goal st 1 pos) : exists fend0 isSet0, asn1_checked_st_get_typed st 4 = fend0 /\
    (asn1_checked_st_get_typed st 5 = 1 <-> isSet0 = true) /\ (DerValidChildren buf strictSet isSet0 (framePrev st 0)
    pos fend0 -> Goal) := by
  cases h with
  | root hf hi hg => exact (.intro _ (.intro _ (.intro hf (.intro hi hg))))
  | child hd' _ _ _ => omega

private theorem validContStack_inv_succ {buf : List Int} {strictSet : Bool} {Goal : Prop} {st : List Int} {d : Nat} {pos
    : Int} (hd : d >= 1) (h : ValidContStack buf strictSet Goal st (d + 1) pos) : exists fendD isSetD,
    asn1_checked_st_get_typed st (4 + (d : Int) * 4) = fendD /\ (asn1_checked_st_get_typed st (4 + (d : Int) * 4 + 1) =
    1 <-> isSetD = true) /\ (DerValidChildren buf strictSet isSetD (framePrev st d) pos fendD -> ValidContStack buf
    strictSet Goal st d fendD) := by
  cases h with
  | root => omega
  | child _ hf hi hn => exact (.intro _ (.intro _ (.intro hf (.intro hi hn))))

private theorem scan_high_tag_shrink (buf : List Int) (pos end1 end2 cls : Int) (pc : Bool) (hpos : 0 <= pos) (hge : Not
    (asn1_checked_scan_high_tag_next_typed buf pos end1 cls pc < 0)) (hle1 : asn1_checked_scan_high_tag_next_typed buf
    pos end1 cls pc <= end2) (hle2 : end2 <= end1) : asn1_checked_scan_high_tag_next_typed buf pos end2 cls pc =
    asn1_checked_scan_high_tag_next_typed buf pos end1 cls pc /\ asn1_checked_scan_high_tag_val_typed buf pos end2 =
    asn1_checked_scan_high_tag_val_typed buf pos end1 := by
  grind (splits := 40) [asn1_checked_asn1_universal_pc_ok_p_typed, asn1_checked_get_u8_typed,
    asn1_checked_scan_high_tag_next_typed, asn1_checked_scan_high_tag_val_typed, alien_fdiv_pos_eq, alien_fmod_pos_eq]

private theorem scan_tag_shrink (buf : List Int) (pos end1 end2 : Int) (hge : Not (asn1_checked_scan_tag_next_typed buf
    pos end1 < 0)) (hle1 : asn1_checked_scan_tag_next_typed buf pos end1 <= end2) (hle2 : end2 <= end1) :
    asn1_checked_asn1_scan_tag_typed buf pos end2 = Asn1CheckedAsn1tagres.asn1_checked_asn1tagres
    (asn1_checked_get_u8_typed buf pos / 64) (decide ((asn1_checked_get_u8_typed buf pos / 32) % 2 = 1))
    (asn1_checked_scan_tag_val_typed buf pos end1) (asn1_checked_scan_tag_next_typed buf pos end1) 0 := by
  grind (splits := 40) [asn1_checked_asn1_scan_tag_typed, asn1_checked_asn1_universal_pc_ok_p_typed,
    asn1_checked_get_u8_typed, asn1_checked_scan_high_tag_next_typed, asn1_checked_scan_high_tag_val_typed,
    asn1_checked_scan_tag_next_typed, asn1_checked_scan_tag_val_typed, alien_fdiv_pos_eq, alien_fmod_pos_eq]

private theorem scan_len_shrink (buf : List Int) (pos end1 end2 : Int) (hge : Not (asn1_checked_scan_len_next_typed buf
    pos end1 < 0)) (hle1 : asn1_checked_scan_len_next_typed buf pos end1 + asn1_checked_scan_len_val_typed buf pos <=
    end2) (hle2 : end2 <= end1) : asn1_checked_asn1_scan_len_typed buf pos end2 =
    Asn1CheckedAsn1lenres.asn1_checked_asn1lenres (asn1_checked_scan_len_val_typed buf pos)
    (asn1_checked_scan_len_next_typed buf pos end1) 0 := by
  have := get_u8_bounds buf pos; have := get_u8_bounds buf (pos + 1); have := get_u8_bounds buf (pos + 2)
  have := get_u8_bounds buf (pos + 3); have := get_u8_bounds buf (pos + 4)
  grind (splits := 40) [asn1_checked_asn1_scan_len_typed, asn1_checked_scan_len_next_typed,
    asn1_checked_scan_len_val_typed]

theorem asn1_set_record_elem_exact (st : List Int) (base pos eend : Int) (hb0 : 0 <= base) (hb1 : base + 4 <=
    aI64VecLenTyped st) : let st1 := asn1_checked_set_record_elem_typed st base pos eend; aI64VecLenTyped st1 =
    aI64VecLenTyped st /\ (asn1_checked_st_get_typed st (base + 1) = 1 -> asn1_checked_st_get_typed st1 (base + 2) = pos
    /\ asn1_checked_st_get_typed st1 (base + 3) = eend) /\ (Ne (asn1_checked_st_get_typed st (base + 1)) (1) -> st1 =
    st) /\ (forall j, 0 <= j -> j < aI64VecLenTyped st -> Ne (j) (base + 2) -> Ne (j) (base + 3) ->
    asn1_checked_st_get_typed st1 j = asn1_checked_st_get_typed st j) := by
  dsimp only; unfold asn1_checked_set_record_elem_typed
  refine .intro ?_ (.intro (fun h => ?_) (.intro (fun h => ?_) (fun j h1 h2 h3 h4 => ?_)))
  . split <;> (simp (disch := ((try simp only [st_set_len]); omega)) only [st_get_set_same, st_get_set_ne, st_set_len])
  . simp only [h,
        reduceDIte]; refine .intro ?_ ?_; all_goals (simp (disch := ((try simp only [st_set_len]);
                                                                     omega)) only [st_get_set_same, st_get_set_ne,
            st_set_len])
  . simp only [h, reduceDIte]
  . split <;> (simp (disch := ((try simp only [st_set_len]); omega)) only [st_get_set_same, st_get_set_ne, st_set_len])

private theorem validContStack_step_lift {buf st st1 stOut : List Int} {strictSet : Bool} {Goal : Prop} {depth pos eend
    : Int} (hd1 : 1 <= depth) (hslen : 4 + depth * 4 <= aI64VecLenTyped st) (hpos0 : 0 <= pos) (hso :
    asn1_checked_set_order_ok_p_typed buf st (4 + (depth - 1) * 4) pos eend = true) (hst1_eq : st1 =
    asn1_checked_set_record_elem_typed st (4 + (depth - 1) * 4) pos eend) (heq_out : forall j, 4 <= j -> j < 4 + depth *
    4 -> asn1_checked_st_get_typed stOut j = asn1_checked_st_get_typed st1 j) (hcont : ValidContStack buf strictSet Goal
    st depth.toNat pos) (htree : DerValidTree buf strictSet pos eend) : ValidContStack buf strictSet Goal stOut
    depth.toNat eend := by
  let base := 4 + (depth - 1) * 4
  have hsre := asn1_set_record_elem_exact st base pos eend (by omega) (by omega)
  dsimp only at hsre; rw [<- hst1_eq] at hsre
  have horder_of : forall (isSetTop : Bool),
      (asn1_checked_st_get_typed st (base + 1) = 1 <-> isSetTop = true) ->
      (isSetTop = true -> forall ps pe, framePrev st (depth - 1) = some (ps, pe) ->
        0 <= ps /\ ps <= pe /\ pe <= aU8VecLenTyped buf /\
        0 <= pos /\ pos <= eend /\ eend <= aU8VecLenTyped buf /\
        SliceLexLe (bufSlice buf ps (pe - ps).toNat) (bufSlice buf pos (eend - pos).toNat)) := by
    intro isSetTop hiset hist ps pe hfp
    have h1 : asn1_checked_st_get_typed st (4 + (depth - 1) * 4 + 1) = 1 := hiset.2 hist
    unfold framePrev at hfp; dsimp only at hfp
    by_cases hps0 : asn1_checked_st_get_typed st (4 + (depth - 1) * 4 + 2) >= 0
    . simp only [hps0, reduceIte, Option.some.injEq, Prod.mk.injEq] at hfp
      have (.intro hps_eq hpe_eq) := hfp
      unfold asn1_checked_set_order_ok_p_typed at hso; dsimp only at hso
      simp only [h1, decide_true, show decide (asn1_checked_st_get_typed st (4 + (depth - 1) * 4 + 2) >= 0) = true by
                   simp only [decide_eq_true_eq]; exact hps0, Bool.true_and, reduceDIte] at hso
      rw [hps_eq, hpe_eq] at hso
      exact (asn1_slice_le_iff buf ps pe pos eend).1 hso
    . simp only [hps0, reduceIte] at hfp; cases hfp
  have hfp_st1 : forall (isSetTop : Bool),
      (asn1_checked_st_get_typed st (base + 1) = 1 <-> isSetTop = true) ->
      framePrev st1 (depth - 1) = (if isSetTop then some (pos, eend) else framePrev st (depth - 1)) := by
    intro isSetTop hiset
    cases isSetTop with
    | true =>
      have hrec := hsre.2.1 (hiset.2 rfl)
      unfold framePrev; dsimp only
      change (if asn1_checked_st_get_typed st1 (base + 2) >= 0 then
        some (asn1_checked_st_get_typed st1 (base + 2), asn1_checked_st_get_typed st1 (base + 3)) else none) = some
            (pos, eend)
      rw [hrec.1, hrec.2]
      simp only [show pos >= 0 by omega, reduceIte]
    | false =>
      have hne : Ne (asn1_checked_st_get_typed st (base + 1)) (1) := fun h => by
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
  . have hdn : depth.toNat = 1 := by omega
    rw [hdn] at hcont |-
    have (.intro fend0 (.intro isSet0 (.intro hf0 (.intro his0 hgoal0)))) := validContStack_inv_one hcont
    have hb4 : base = 4 := by omega
    have hf_out : asn1_checked_st_get_typed stOut 4 = fend0 := by
      rw [<- hb4, hget_f, hb4]; exact hf0
    have hs_out : asn1_checked_st_get_typed stOut 5 = 1 <-> isSet0 = true := by
      rw [show (5 : Int) = base + 1 by omega, hget_s, show base + 1 = 5 by omega]; exact his0
    have hfp0 : framePrev stOut 0 = (if isSet0 then some (pos, eend) else framePrev st 0) := by
      have h := hfp_st1 isSet0 (by rw [hb4]; exact his0)
      rw [show depth - 1 = 0 by omega] at h hfp_eq
      exact hfp_eq.trans h
    exact ValidContStack.root hf_out hs_out
      (fun hrest => hgoal0 (DerValidChildren.step htree
        (by have ho := horder_of isSet0 (by rw [hb4]; exact his0)
            rw [show depth - 1 = 0 by omega] at ho; exact ho)
        (by rw [<- hfp0]; exact hrest)))
  . have hdn : depth.toNat = (depth - 1).toNat + 1 := by omega
    rw [hdn] at hcont |-
    have (.intro fendD (.intro isSetD (.intro hfD (.intro hisD hnext)))) := validContStack_inv_succ (by omega) hcont
    have hd'eq : ((depth - 1).toNat : Int) = depth - 1 := by omega
    have hbd' : 4 + ((depth - 1).toNat : Int) * 4 = base := by omega
    have hf_out : asn1_checked_st_get_typed stOut (4 + ((depth - 1).toNat : Int) * 4) = fendD := by
      rw [hbd', hget_f, <- hbd']; exact hfD
    have hs_out : asn1_checked_st_get_typed stOut (4 + ((depth - 1).toNat : Int) * 4 + 1) = 1 <-> isSetD = true := by
      rw [hbd', hget_s, <- hbd']; exact hisD
    have hfpD : framePrev stOut (depth - 1).toNat = (if isSetD then some (pos, eend) else framePrev st (depth -
        1).toNat) := by
      have h := hfp_st1 isSetD (by rw [<- hbd']; exact hisD)
      rw [<- hd'eq] at h hfp_eq
      exact hfp_eq.trans h
    exact ValidContStack.child (by omega) hf_out hs_out
      (fun hrest =>
        have hparent := hnext (DerValidChildren.step htree
          (by have ho := horder_of isSetD (by rw [<- hbd']; exact hisD)
              rw [<- hd'eq] at ho; exact ho)
          (by rw [<- hfpD]; exact hrest))
        validContStack_congr hparent (fun j hj0 hj1 =>
          (heq_out j hj0 (by omega)).trans
            (hsre.2.2.2 j (by omega) (by omega) (by omega) (by omega))))

theorem asn1_walk_loop_der_tree_sound (m : Nat) : forall (buf st : List Int) (pos depth maxDepth remItems rootEnd : Int)
    (strictSet : Bool) (Goal : Prop) (hfuel : (m : Int) >= 0), WalkStackInv buf st depth maxDepth rootEnd ->
    ValidContStack buf strictSet Goal st depth.toNat pos -> asn1_checked_st_get_typed (asn1_checked_walk_loop_typed buf
    pos depth maxDepth remItems strictSet st (m : Int) hfuel) 0 >= 0 -> asn1_checked_st_get_typed
    (asn1_checked_walk_loop_typed buf pos depth maxDepth remItems strictSet st (m : Int) hfuel) 0 = rootEnd /\ Goal
    := by
  have walk_step_der_tree : forall (buf st : List Int) (pos depth maxDepth remItems rootEnd : Int)
      (strictSet : Bool) (Goal : Prop),
      WalkStackInv buf st depth maxDepth rootEnd ->
      ValidContStack buf strictSet Goal st depth.toNat pos ->
      let st1 := asn1_checked_walk_step_typed buf pos depth maxDepth remItems strictSet st
      (asn1_checked_st_get_typed st1 0 = 0 ->
        WalkStackInv buf st1 (asn1_checked_st_get_typed st1 2) maxDepth rootEnd /\
        ValidContStack buf strictSet Goal st1 (asn1_checked_st_get_typed st1 2).toNat (asn1_checked_st_get_typed st1 1))
            /\
      (asn1_checked_st_get_typed st1 0 > 0 ->
        asn1_checked_st_get_typed st1 0 = rootEnd /\ Goal) := by
    intro buf st pos depth maxDepth remItems rootEnd strictSet Goal hinv hcont
    have hpres := (walk_step_preserves_inv buf st pos depth maxDepth remItems rootEnd strictSet hinv).2.1
    have (.intro hd1 (.intro hdm (.intro hm128 (.intro hslen (.intro hre0 (.intro hrebuf (.intro hslot4
        hframes))))))) := hinv
    dsimp only at hpres |-
    generalize hres : asn1_checked_walk_step_typed buf pos depth maxDepth remItems strictSet st = res at hpres |-
    unfold asn1_checked_walk_step_typed at hres
    dsimp only at hres
    have hstpos : 0 < aI64VecLenTyped st := by omega
    generalize hbase : 4 + (depth - 1) * 4 = base at hres
    generalize hfend : asn1_checked_st_get_typed st base = fend at hres
    by_cases hpe : pos = fend
    . simp only [hpe, reduceDIte] at hres
      by_cases htop0 : depth - 1 = 0
      . simp only [htop0, reduceDIte] at hres
        have hd_eq : depth.toNat = 1 := by omega
        rw [hd_eq] at hcont
        have (.intro fend0 (.intro isSet0 (.intro hf0 (.intro _ hgoal)))) := validContStack_inv_one hcont
        have hfeq : fend = rootEnd := by rw [<- hfend, <- hbase, htop0]; simpa using hslot4
        have hfeq0 : fend = fend0 := by rw [<- hf0, <- hfend, <- hbase, htop0]; simp
        rw [hpe, hfeq0] at hgoal
        rw [<- hres, st_ret_get0 _ _ hstpos, hfeq]
        exact (.intro (fun h0 => by omega) (fun _ => (.intro rfl (hgoal DerValidChildren.done))))
      . simp only [htop0, reduceDIte] at hres
        have hdn : depth.toNat = (depth - 1).toNat + 1 := by omega
        rw [hdn] at hcont
        have (.intro fendD (.intro isSetD (.intro hfD (.intro _ hnext)))) := validContStack_inv_succ (by omega) hcont
        have hd'eq : ((depth - 1).toNat : Int) = depth - 1 := by omega
        have hfeq : fend = fendD := by rw [<- hfend, <- hbase, <- hd'eq]; exact hfD
        subst hfeq
        have hc := st_cont_gets st fend (depth - 1) remItems (by omega)
        rw [hpe] at hnext
        have hparent := hnext DerValidChildren.done
        refine (.intro (fun h0 => (.intro (hpres h0) ?_)) (fun hgt => by rw [<- hres, hc.2.1] at hgt; omega))
        rw [<- hres, hc.2.2.2.1, hc.2.2.1]
        exact validContStack_congr hparent (fun j hj0 hj1 => hc.2.2.2.2.2 j hj0 (by omega))
    . simp only [hpe, reduceDIte] at hres
      by_cases hpg : pos > fend
      . simp only [hpg, reduceDIte] at hres
        rw [<- hres, st_ret_get0 _ _ hstpos]; exact (.intro (fun h => by omega) (fun h => by omega))
      . simp only [hpg, reduceDIte] at hres
        by_cases hrem : remItems <= 0
        . simp only [hrem, reduceDIte] at hres
          rw [<- hres, st_ret_get0 _ _ hstpos]; exact (.intro (fun h => by omega) (fun h => by omega))
        . simp only [hrem, reduceDIte] at hres
          generalize htn_eq : asn1_checked_scan_tag_next_typed buf pos fend = tnext at hres
          by_cases htn : tnext < 0
          . simp only [htn, reduceDIte] at hres
            rw [<- hres, st_ret_get0 _ _ hstpos]; exact (.intro (fun h => by omega) (fun h => by omega))
          . simp only [htn, reduceDIte] at hres
            have htb := scan_tag_next_le_end buf pos fend (by rw [htn_eq]; exact htn)
            rw [htn_eq] at htb
            generalize hvp_eq : asn1_checked_scan_len_next_typed buf tnext fend = vpos at hres
            by_cases hvp : vpos < 0
            . simp only [hvp, reduceDIte] at hres
              rw [<- hres, st_ret_get0 _ _ hstpos]; exact (.intro (fun h => by omega) (fun h => by omega))
            . simp only [hvp, reduceDIte] at hres
              have hlb := scan_len_next_le_end buf tnext fend (by rw [hvp_eq]; exact hvp)
              rw [hvp_eq] at hlb
              generalize hvl_eq : asn1_checked_scan_len_val_typed buf tnext = vlen at hres hlb
              generalize hee_eq : vpos + vlen = eend at hres hlb
              by_cases hso : asn1_checked_set_order_ok_p_typed buf st base pos eend = true
              . simp only [hso, Bool.not_true, Bool.false_eq_true, reduceDIte] at hres
                generalize hst1_eq : asn1_checked_set_record_elem_typed st base pos eend = st1 at hres
                have hst1_len : aI64VecLenTyped st1 = aI64VecLenTyped st := by
                  rw [<- hst1_eq]; exact set_record_elem_len _ _ _ _
                have htag_sh : asn1_checked_asn1_scan_tag_typed buf pos eend =
                    Asn1CheckedAsn1tagres.asn1_checked_asn1tagres
                      (asn1_checked_get_u8_typed buf pos / 64)
                      (decide ((asn1_checked_get_u8_typed buf pos / 32) % 2 = 1))
                      (asn1_checked_scan_tag_val_typed buf pos fend) tnext 0 := by
                  have h := scan_tag_shrink buf pos fend eend (by rw [htn_eq]; exact htn) (by rw [htn_eq]; omega)
                      (by omega)
                  rw [htn_eq] at h; exact h
                have hlen_sh : asn1_checked_asn1_scan_len_typed buf tnext eend =
                    Asn1CheckedAsn1lenres.asn1_checked_asn1lenres vlen vpos 0 := by
                  have h := scan_len_shrink buf tnext fend eend (by rw [hvp_eq]; exact hvp) (by rw [hvp_eq, hvl_eq];
                                                                                                omega) (by omega)
                  rw [hvp_eq, hvl_eq] at h; exact h
                have hfd64 := alien_fdiv_pos_eq (asn1_checked_get_u8_typed buf pos) 64 (by omega)
                have hfd32 := alien_fdiv_pos_eq (asn1_checked_get_u8_typed buf pos) 32 (by omega)
                have hfm2 := alien_fmod_pos_eq (asn1_checked_get_u8_typed buf pos / 32) 2 (by omega)
                rw [hfd64, hfd32, hfm2] at hres
                by_cases hpc : decide ((asn1_checked_get_u8_typed buf pos / 32) % 2 = 1) = true
                . simp only [hpc, Bool.not_true, Bool.false_eq_true, reduceDIte] at hres
                  by_cases hmd : depth >= maxDepth
                  . simp only [hmd, reduceDIte] at hres
                    rw [<- hres, st_ret_get0 _ _ (by omega)]; exact (.intro (fun h => by omega) (fun h => by omega))
                  . simp only [hmd, reduceDIte] at hres
                    let isSetChild : Bool := (strictSet && decide (asn1_checked_get_u8_typed buf pos / 64 = 0)) &&
                      decide (asn1_checked_scan_tag_val_typed buf pos fend = 17)
                    generalize hst2_eq : asn1_checked_push_child_frame_typed st1 depth eend strictSet
                      (asn1_checked_get_u8_typed buf pos / 64)
                      (asn1_checked_scan_tag_val_typed buf pos fend) = st2 at hres
                    have hpf : aI64VecLenTyped st2 = aI64VecLenTyped st1 /\
                        asn1_checked_st_get_typed st2 (4 + depth * 4) = eend /\
                        asn1_checked_st_get_typed st2 (4 + depth * 4 + 1) = (if _h : isSetChild = true then 1 else 0) /\
                        asn1_checked_st_get_typed st2 (4 + depth * 4 + 2) = -1 /\
                        (forall j, 0 <= j -> j < aI64VecLenTyped st1 -> (j < 4 + depth * 4 \/ 4 + depth * 4 + 4 <= j) ->
                          asn1_checked_st_get_typed st2 j = asn1_checked_st_get_typed st1 j) := by
                      rw [<- hst2_eq]; unfold asn1_checked_push_child_frame_typed
                      have h := push_frame_gets st1 depth eend
                        (if _h : isSetChild = true then 1 else 0) (-1) (-1) (by omega) (by rw [hst1_len]; omega)
                      exact (.intro h.1 (.intro h.2.1 (.intro h.2.2.1 (.intro h.2.2.2.1 h.2.2.2.2.2))))
                    have hc := st_cont_gets st2 vpos (depth + 1) (remItems - 1) (by rw [hpf.1, hst1_len]; omega)
                    refine (.intro (fun h0 => (.intro (hpres h0) ?_)) (fun hgt => by rw [<- hres, hc.2.1] at hgt;
                                                                                     omega))
                    rw [<- hres, hc.2.2.2.1, hc.2.2.1]
                    have hdn1 : (depth + 1).toNat = depth.toNat + 1 := by omega
                    have hdt : (depth.toNat : Int) = depth := by omega
                    rw [hdn1]
                    have hf_child : asn1_checked_st_get_typed (asn1_checked_st_cont_typed st2 vpos (depth + 1) (remItems
                        - 1))
                        (4 + (depth.toNat : Int) * 4) = eend := by
                      rw [hdt, hc.2.2.2.2.2 (4 + depth * 4) (by omega) (by rw [hpf.1, hst1_len]; omega), hpf.2.1]
                    have hs_child : asn1_checked_st_get_typed (asn1_checked_st_cont_typed st2 vpos (depth + 1) (remItems
                        - 1))
                        (4 + (depth.toNat : Int) * 4 + 1) = 1 <-> isSetChild = true := by
                      rw [hdt, hc.2.2.2.2.2 (4 + depth * 4 + 1) (by omega) (by rw [hpf.1, hst1_len]; omega), hpf.2.2.1]
                      cases isSetChild <;> simp
                    have hfp_none : framePrev (asn1_checked_st_cont_typed st2 vpos (depth + 1) (remItems -
                        1)) depth.toNat = none := by
                      unfold framePrev; dsimp only
                      rw [hdt, hc.2.2.2.2.2 (4 + depth * 4 + 2) (by omega) (by rw [hpf.1, hst1_len]; omega),
                          hpf.2.2.2.1]
                      simp
                    exact ValidContStack.child (by omega) hf_child hs_child (fun hchildren => by
                      rw [hfp_none] at hchildren
                      have htree : DerValidTree buf strictSet pos eend := by
                        rw [<- hee_eq] at htag_sh hlen_sh hchildren |-
                        rw [hpc] at htag_sh
                        exact DerValidTree.cons htag_sh hlen_sh hchildren
                      exact validContStack_step_lift hd1 (by omega) htb.1 (by rw [hbase]; exact hso)
                        (by rw [hbase]; exact hst1_eq.symm)
                        (fun j hj0 hj1 =>
                          (hc.2.2.2.2.2 j hj0 (by rw [hpf.1, hst1_len]; omega)).trans
                            (hpf.2.2.2.2 j (by omega) (by rw [hst1_len]; omega) (Or.inl hj1)))
                        hcont htree)
                . have hpcf : decide ((asn1_checked_get_u8_typed buf pos / 32) % 2 = 1) = false := by
                    cases h : decide ((asn1_checked_get_u8_typed buf pos / 32) % 2 = 1)
                    . rfl
                    . exact False.elim (hpc h)
                  simp only [hpcf, Bool.not_false, reduceDIte] at hres
                  by_cases hpr : asn1_checked_asn1_prim_content_valid_p_typed buf
                      (asn1_checked_get_u8_typed buf pos / 64)
                      (asn1_checked_scan_tag_val_typed buf pos fend) vpos vlen = true
                  . simp only [hpr, reduceDIte] at hres
                    have hc := st_cont_gets st1 eend depth (remItems - 1) (by rw [hst1_len]; omega)
                    refine (.intro (fun h0 => (.intro (hpres h0) ?_)) (fun hgt => by rw [<- hres, hc.2.1] at hgt;
                                                                                     omega))
                    rw [<- hres, hc.2.2.2.1, hc.2.2.1]
                    have htree : DerValidTree buf strictSet pos eend := by
                      rw [<- hee_eq] at htag_sh hlen_sh |-
                      rw [hpcf] at htag_sh
                      exact DerValidTree.prim htag_sh hlen_sh (asn1_prim_content_valid_sound buf _ _ vpos vlen hpr)
                    exact validContStack_step_lift hd1 (by omega) htb.1 (by rw [hbase]; exact hso)
                      (by rw [hbase]; exact hst1_eq.symm)
                      (fun j hj0 hj1 => hc.2.2.2.2.2 j hj0 (by rw [hst1_len]; omega))
                      hcont htree
                  . simp only [show asn1_checked_asn1_prim_content_valid_p_typed buf
                                 (asn1_checked_get_u8_typed buf pos / 64)
                                 (asn1_checked_scan_tag_val_typed buf pos fend) vpos vlen = false by
                                 cases h : asn1_checked_asn1_prim_content_valid_p_typed buf _ _ _ _
                                 . rfl
                                 . exact False.elim (hpr h),
                               Bool.false_eq_true, reduceDIte] at hres
                    rw [<- hres, st_ret_get0 _ _ (by omega)]; exact (.intro (fun h => by omega) (fun h => by omega))
              . simp only [show asn1_checked_set_order_ok_p_typed buf st base pos eend = false by
                             cases h : asn1_checked_set_order_ok_p_typed buf st base pos eend
                             . rfl
                             . exact False.elim (hso h),
                           Bool.not_false, reduceDIte] at hres
                rw [<- hres, st_ret_get0 _ _ hstpos]; exact (.intro (fun h => by omega) (fun h => by omega))
  induction m with
  | zero =>
    intro buf st pos depth maxDepth remItems rootEnd strictSet Goal hfuel hinv _ hge
    have hd1 := hinv.1; have hslen := hinv.2.2.2.1; have hdm := hinv.2.1
    rw [asn1_checked_walk_loop_typed] at hge |-
    simp only [show Not (depth <= 0) by omega, show ((0 : Nat) : Int) <= 0 by omega, reduceDIte] at hge |-
    rw [st_ret_get0 _ _ (by omega)] at hge; omega
  | succ m ih =>
    intro buf st pos depth maxDepth remItems rootEnd strictSet Goal hfuel hinv hcont hge
    have hd1 := hinv.1
    rw [asn1_checked_walk_loop_typed] at hge |-
    simp only [show Not (depth <= 0) by omega, show Not (((m + 1 : Nat) : Int) <= 0) by omega,
               show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, reduceDIte] at hge |-
    have hst := walk_step_der_tree buf st pos depth maxDepth remItems rootEnd strictSet Goal hinv hcont
    dsimp only at hst
    generalize hst1 : asn1_checked_walk_step_typed buf pos depth maxDepth remItems strictSet st = st1 at hst hge |-
    by_cases h0 : asn1_checked_st_get_typed st1 0 = 0
    . simp only [h0, reduceDIte] at hge |-
      have hnext := hst.1 h0
      exact ih buf st1 (asn1_checked_st_get_typed st1 1) (asn1_checked_st_get_typed st1 2)
        maxDepth (asn1_checked_st_get_typed st1 3) rootEnd strictSet Goal (by omega) hnext.1 hnext.2 hge
    . simp only [h0, reduceDIte] at hge |-
      exact hst.2 (by omega)

theorem asn1_validate_der_tree_sound (buf : List Int) (off n maxDepth maxItems res : Int) (strictSet : Bool) (hok :
    asn1_checked_asn1_validate_typed buf off n maxDepth maxItems strictSet = res) (hge : 0 <= res) : 0 <= off /\ 0 < n
    /\ off < res /\ res <= off + n /\ off + n <= aU8VecLenTyped buf /\ DerValidTree buf strictSet off res := by
  by_cases hbad : maxDepth < 1 \/ maxDepth > 128 \/ off < 0 \/ n <= 0 \/
      off + n > aU8VecLenTyped buf \/ maxItems < 1 \/ maxItems > 1048576
  . have := (asn1_validate_bounds_and_guards buf [] off n maxDepth maxItems strictSet).2.1 hbad
    rw [this] at hok; omega
  . have hd_ok : 1 <= maxDepth /\ maxDepth <= 128 := by omega
    have hslen := (asn1_stack_len_exact maxDepth).1 hd_ok
    have hst_len := alien_i64Len_make (4 + maxDepth * 4) 0 (by omega)
    have hsp_t : asn1_checked_check_span_typed (aU8VecLenTyped buf) off n = true :=
      (check_span_iff _ _ _).2 (.intro (alien_u8Len_nonneg buf) (.intro (by omega) (.intro (by omega) (.intro (by omega)
          (by omega)))))
    unfold asn1_checked_asn1_validate_typed asn1_checked_asn1_validate_with_stack_typed
        asn1_checked_asn1_validate_into_typed at hok
    simp only [show (decide (maxDepth < 1) || decide (maxDepth > 128)) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               hslen, hst_len, hsp_t,
               show (decide (4 + maxDepth * 4 >= 1) && decide (4 + maxDepth * 4 <= 516)) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               show ((decide (4 + maxDepth * 4 < 1) || decide (4 + maxDepth * 4 < 1)) ||
                     decide (4 + maxDepth * 4 < 4 + maxDepth * 4)) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               show Not (4 + maxDepth * 4 < 1) by omega,
               show Not (4 + maxDepth * 4 < 4 + maxDepth * 4) by omega,
               show Not (off < 0) by omega, show Not (n <= 0) by omega,
               show Not (maxItems < 1) by omega,
               show decide (maxItems > 1048576) = false by simp only [decide_eq_false_iff_not]; omega,
               decide_false, Bool.false_or, Bool.not_true, Bool.false_eq_true, reduceDIte] at hok
    generalize htn_eq : asn1_checked_scan_tag_next_typed buf off (off + n) = tnext at hok
    by_cases htn : tnext < 0
    . simp only [htn, reduceDIte] at hok
      rw [st_ret_get0 _ _ (by rw [hst_len]; omega)] at hok; omega
    . simp only [htn, reduceDIte] at hok
      have htb := scan_tag_next_le_end buf off (off + n) (by rw [htn_eq]; exact htn)
      rw [htn_eq] at htb
      generalize hvp_eq : asn1_checked_scan_len_next_typed buf tnext (off + n) = vpos at hok
      by_cases hvp : vpos < 0
      . simp only [hvp, reduceDIte] at hok
        rw [st_ret_get0 _ _ (by rw [hst_len]; omega)] at hok; omega
      . simp only [hvp, reduceDIte] at hok
        have hlb := scan_len_next_le_end buf tnext (off + n) (by rw [hvp_eq]; exact hvp)
        rw [hvp_eq] at hlb
        have hfd64 := alien_fdiv_pos_eq (asn1_checked_get_u8_typed buf off) 64 (by omega)
        have hfd32 := alien_fdiv_pos_eq (asn1_checked_get_u8_typed buf off) 32 (by omega)
        have hfm2 := alien_fmod_pos_eq (asn1_checked_get_u8_typed buf off / 32) 2 (by omega)
        rw [hfd64, hfd32, hfm2] at hok
        generalize hvl_eq : asn1_checked_scan_len_val_typed buf tnext = vlen at hok hlb
        generalize hee_eq : vpos + vlen = eend at hok hlb
        have htag_sh : asn1_checked_asn1_scan_tag_typed buf off eend =
            Asn1CheckedAsn1tagres.asn1_checked_asn1tagres
              (asn1_checked_get_u8_typed buf off / 64)
              (decide ((asn1_checked_get_u8_typed buf off / 32) % 2 = 1))
              (asn1_checked_scan_tag_val_typed buf off (off + n)) tnext 0 := by
          have h := scan_tag_shrink buf off (off + n) eend (by rw [htn_eq]; exact htn) (by rw [htn_eq]; omega)
              (by omega)
          rw [htn_eq] at h; exact h
        have hlen_sh : asn1_checked_asn1_scan_len_typed buf tnext eend =
            Asn1CheckedAsn1lenres.asn1_checked_asn1lenres vlen vpos 0 := by
          have h := scan_len_shrink buf tnext (off + n) eend (by rw [hvp_eq]; exact hvp) (by rw [hvp_eq, hvl_eq]; omega)
              (by omega)
          rw [hvp_eq, hvl_eq] at h; exact h
        by_cases hpc : decide ((asn1_checked_get_u8_typed buf off / 32) % 2 = 1) = true
        . simp only [hpc, Bool.not_true, Bool.false_eq_true, reduceDIte] at hok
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
            refine (.intro (by omega) (.intro hd_ok.1 (.intro hd_ok.2 (.intro (by rw [hpf.1, hst_len]; omega) (.intro
                (by omega) (.intro (by omega) (.intro (by simpa using hpf.2.1) (fun k hk0 hkd => ?_))))))))
            have hk0' : k = 0 := by omega
            subst hk0'; have h4 := hpf.2.1; simp only [Int.zero_mul, Int.add_zero] at h4 |-; omega
          have hfp0 : framePrev st1 0 = none := by
            unfold framePrev; dsimp only
            have h6 := hpf.2.2.2.1; simp only [Int.zero_mul, Int.add_zero] at h6 |-; rw [h6]; simp
          have hs0 : asn1_checked_st_get_typed st1 5 = 1 <->
              ((strictSet && decide (asn1_checked_get_u8_typed buf off / 64 = 0)) &&
               decide (asn1_checked_scan_tag_val_typed buf off (off + n) = 17)) = true := by
            have h5 := hpf.2.2.1; rw [show (4 + 0 * 4 + 1 : Int) = 5 by decide] at h5
            rw [h5]
            cases ((strictSet && decide (asn1_checked_get_u8_typed buf off / 64 = 0)) &&
                   decide (asn1_checked_scan_tag_val_typed buf off (off + n) = 17)) <;> simp
          have hcont : ValidContStack buf strictSet (DerValidTree buf strictSet off eend) st1 1 vpos :=
            ValidContStack.root (by simpa using hpf.2.1) hs0 (fun hchildren => by
              rw [hfp0] at hchildren
              rw [<- hee_eq] at htag_sh hlen_sh hchildren |-
              rw [hpc] at htag_sh
              exact DerValidTree.cons htag_sh hlen_sh hchildren)
          have hfuel0 : 0 <= (2 * if _h : maxItems < n then maxItems else n) + 4 := by split <;> omega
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
          exact (.intro (by omega) (.intro (by omega) (.intro (by omega) (.intro (by omega) (.intro (by omega)
              (by rw [hres'.1]; exact hres'.2))))))
        . have hpcf : decide ((asn1_checked_get_u8_typed buf off / 32) % 2 = 1) = false := by
            cases h : decide ((asn1_checked_get_u8_typed buf off / 32) % 2 = 1)
            . rfl
            . exact False.elim (hpc h)
          simp only [hpcf, Bool.not_false, reduceDIte] at hok
          by_cases hpr : asn1_checked_asn1_prim_content_valid_p_typed buf
              (asn1_checked_get_u8_typed buf off / 64)
              (asn1_checked_scan_tag_val_typed buf off (off + n)) vpos vlen = true
          . simp only [hpr, reduceDIte] at hok
            rw [st_ret_get0 _ _ (by rw [hst_len]; omega)] at hok
            have htree : DerValidTree buf strictSet off eend := by
              rw [<- hee_eq] at htag_sh hlen_sh |-
              rw [hpcf] at htag_sh
              exact DerValidTree.prim htag_sh hlen_sh (asn1_prim_content_valid_sound buf _ _ vpos vlen hpr)
            exact (.intro (by omega) (.intro (by omega) (.intro (by omega) (.intro (by omega) (.intro (by omega)
                (by rw [<- hok]; exact htree))))))
          . simp only [show asn1_checked_asn1_prim_content_valid_p_typed buf
                         (asn1_checked_get_u8_typed buf off / 64)
                         (asn1_checked_scan_tag_val_typed buf off (off + n)) vpos vlen = false by
                         cases h : asn1_checked_asn1_prim_content_valid_p_typed buf _ _ _ _
                         . rfl
                         . exact False.elim (hpr h),
                       Bool.false_eq_true, reduceDIte] at hok
            rw [st_ret_get0 _ _ (by rw [hst_len]; omega)] at hok; omega

theorem asn1_valid_der_tree_sound (buf : List Int) (off n maxDepth maxItems : Int) (strictSet : Bool) (hok :
    asn1_checked_asn1_valid_p_typed buf off n maxDepth maxItems strictSet = true) : 0 <= off /\ 0 < n /\ off + n <=
    aU8VecLenTyped buf /\ DerValidTree buf strictSet off (off + n) := by
  -- `asn1-valid?` is unfolded here, not through the guards lemma, so a change to it fails this theorem itself
  have hv : 0 <= off /\ 0 < n /\ off + n <= aU8VecLenTyped buf /\
      asn1_checked_asn1_validate_typed buf off n maxDepth maxItems strictSet = off + n := by
    unfold asn1_checked_asn1_valid_p_typed at hok
    by_cases h1 : off < 0
    . simp only [h1, reduceDIte, Bool.false_eq_true] at hok
    by_cases h2 : n <= 0
    . simp only [h1, h2, reduceDIte, Bool.false_eq_true] at hok
    cases h3 : asn1_checked_check_span_typed (aU8VecLenTyped buf) off n
    . simp only [h1, h2, h3, Bool.not_false, reduceDIte, Bool.false_eq_true] at hok
    . simp only [h1, h2, h3, Bool.not_true, Bool.false_eq_true, reduceDIte, Bool.and_eq_true,
        decide_eq_true_eq] at hok
      have := (check_span_iff _ _ _).1 h3
      exact (.intro (by omega) (.intro (by omega) (.intro (by omega) hok.2)))
  have ht := asn1_validate_der_tree_sound buf off n maxDepth maxItems (off + n) strictSet hv.2.2.2 (by omega)
  exact (.intro hv.1 (.intro hv.2.1 (.intro hv.2.2.1 ht.2.2.2.2.2)))

/-! ## Section 6: Canonical Checked DER Encoders & Decoder Roundtrips -/

private theorem get_put_same (xs : List Int) (wp b : Int) (h0 : 0 <= wp) (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 <= b)
    (hb1 : b <= 255) : asn1_checked_get_u8_typed (asn1_checked_put_u8_typed xs wp b) wp = b := by
  rw [put_u8_eq xs wp b h0 h1 hb0 hb1, get_u8_eq _ wp h0 (by rw [alien_u8Len_set]; exact h1),
      alien_u8Ref_set_same xs wp b h0 h1 hb0 hb1]

private theorem get_put_ne (xs : List Int) (wp j b : Int) (h0 : 0 <= wp) (h1 : wp < aU8VecLenTyped xs) (hj0 : 0 <= j)
    (hj1 : j < aU8VecLenTyped xs) (hb0 : 0 <= b) (hb1 : b <= 255) (hne : Ne (j) (wp)) : asn1_checked_get_u8_typed
    (asn1_checked_put_u8_typed xs wp b) j = asn1_checked_get_u8_typed xs j := by
  rw [put_u8_eq xs wp b h0 h1 hb0 hb1, get_u8_eq _ j hj0 (by rw [alien_u8Len_set]; exact hj1),
      get_u8_eq xs j hj0 hj1, alien_u8Ref_set_ne xs wp j b h0 hj0 hne]

private theorem ref_put_ne (xs : List Int) (wp j b : Int) (h0 : 0 <= wp) (hj : 0 <= j) (hne : Ne j wp) : aU8VecRefTyped
    (asn1_checked_put_u8_typed xs wp b) j = aU8VecRefTyped xs j := by
  unfold asn1_checked_put_u8_typed; split <;> first | exact alien_u8Ref_set_ne xs wp j b h0 hj hne | rfl

private theorem encode_len_frame (out : List Int) (wp n : Int) (hn0 : 0 <= n) (hn1 : n <= 2147483647) (hwp0 : 0 <= wp)
    (hfit : wp + x690LenSizeSpec n <= aU8VecLenTyped out) : let w := asn1_checked_asn1_encode_len_typed out wp n;
    let sz := x690LenSizeSpec n; aU8VecLenTyped w = aU8VecLenTyped out /\ (forall j, 0 <= j -> (j < wp \/ wp + sz <= j)
    -> aU8VecRefTyped w j = aU8VecRefTyped out j) := by
  dsimp only
  have hln := alien_u8Len_nonneg out
  have hc : (x690LenSizeSpec n = 1 /\ n < 128) \/ (x690LenSizeSpec n = 2 /\ 128 <= n /\ n < 256) \/
      (x690LenSizeSpec n = 3 /\ 256 <= n /\ n < 65536) \/ (x690LenSizeSpec n = 4 /\ 65536 <= n /\ n < 16777216) \/
      (x690LenSizeSpec n = 5 /\ 16777216 <= n) := by
    unfold x690LenSizeSpec; repeat' split
    all_goals omega
  have hsp := (check_span_iff (aU8VecLenTyped out) wp (x690LenSizeSpec n)).mpr
    (by rcases hc with h | h | h | h | h <;> omega)
  have hE := asn1_checked_asn1_encode_len_typed.eq_1 out wp n; rw [asn1_len_size_exact n] at hE
  have hL : aU8VecLenTyped (asn1_checked_asn1_encode_len_typed out wp n) = aU8VecLenTyped out := by
    rw [hE]; dsimp only; repeat' split
    all_goals simp only [put_u8_len]
  have hF : forall j, 0 <= j -> (j < wp \/ wp + x690LenSizeSpec n <= j) ->
      aU8VecRefTyped (asn1_checked_asn1_encode_len_typed out wp n) j = aU8VecRefTyped out j := by
    intro j hj ho; rw [hE]; dsimp only; repeat' split
    all_goals first | rfl | (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same,
        put_u8_len, ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
  exact And.intro hL hF

theorem asn1_encode_len_roundtrip (out : List Int) (wp n endv : Int) (hn0 : 0 <= n) (hn1 : n <= 2147483647) (hwp0 : 0 <=
    wp) (hfit : wp + x690LenSizeSpec n + n <= endv) (hend : endv <= aU8VecLenTyped out) :
    let w := asn1_checked_asn1_encode_len_typed out wp n; let sz := x690LenSizeSpec n; aU8VecLenTyped w = aU8VecLenTyped
    out /\ (forall j, 0 <= j -> (j < wp \/ wp + sz <= j) -> aU8VecRefTyped w j = aU8VecRefTyped out j) /\
    asn1_checked_asn1_scan_len_typed w wp endv = Asn1CheckedAsn1lenres.asn1_checked_asn1lenres n (wp + sz) 0 := by
  -- the scan proof is here, not in a lemma, so a change to the encoder or the scanner fails this theorem itself
  have hfit' : wp + x690LenSizeSpec n <= aU8VecLenTyped out := by omega
  have hfr := encode_len_frame out wp n hn0 hn1 hwp0 hfit'; dsimp only at hfr
  refine And.intro hfr.1 (And.intro hfr.2 ?_)
  have hfit0 := hfit'

  have hln := alien_u8Len_nonneg out
  have hc : (x690LenSizeSpec n = 1 /\ n < 128) \/ (x690LenSizeSpec n = 2 /\ 128 <= n /\ n < 256) \/
      (x690LenSizeSpec n = 3 /\ 256 <= n /\ n < 65536) \/ (x690LenSizeSpec n = 4 /\ 65536 <= n /\ n < 16777216) \/
      (x690LenSizeSpec n = 5 /\ 16777216 <= n) := by
    unfold x690LenSizeSpec; repeat' split
    all_goals omega
  have hsp := (check_span_iff (aU8VecLenTyped out) wp (x690LenSizeSpec n)).mpr
    (by rcases hc with h | h | h | h | h <;> omega)
  have hE := asn1_checked_asn1_encode_len_typed.eq_1 out wp n; rw [asn1_len_size_exact n] at hE
  have hL := hfr.1
  revert hfit hend
  generalize asn1_checked_asn1_encode_len_typed out wp n = w at hE hL |-
  rcases hc with h | h | h | h | h <;> rw [h.1] at hsp hfit0 <;> simp only [h.1, hsp, reduceDIte, Int.reduceEq,
    Bool.not_true, Bool.false_eq_true] at hE <;> intro he1 he2 <;>
    unfold asn1_checked_asn1_scan_len_typed asn1_checked_scan_len_next_typed asn1_checked_scan_len_val_typed
  . have g0 : asn1_checked_get_u8_typed w (wp) = n := by
      rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
          ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    simp only [hL, g0]; rw [h.1] at he1
    ((simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true',
        decide_eq_false_iff_not]; simp (disch := omega) only [dite_eq_left, dite_eq_right]))
    all_goals first | rfl | (simp only [Asn1CheckedAsn1lenres.asn1_checked_asn1lenres.injEq, true_and, and_true]; omega)
  . have g0 : asn1_checked_get_u8_typed w (wp) = 129 := by
      rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
          ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have g1 : asn1_checked_get_u8_typed w (wp + 1) = n := by
      rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
          ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    simp only [hL, g0, g1]; rw [h.1] at he1
    ((simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true',
        decide_eq_false_iff_not]; simp (disch := omega) only [dite_eq_left, dite_eq_right]))
    all_goals first | rfl | (simp only [Asn1CheckedAsn1lenres.asn1_checked_asn1lenres.injEq, true_and, and_true]; omega)
  . have g0 : asn1_checked_get_u8_typed w (wp) = 130 := by
      rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
          ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have g1 : asn1_checked_get_u8_typed w (wp + 1) = n / 256 := by
      rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
          ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have g2 : asn1_checked_get_u8_typed w (wp + 2) = n % 256 := by
      rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
          ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    simp only [hL, g0, g1, g2]; rw [h.1] at he1
    ((simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true',
        decide_eq_false_iff_not]; simp (disch := omega) only [dite_eq_left, dite_eq_right]))
    all_goals first | rfl | (simp only [Asn1CheckedAsn1lenres.asn1_checked_asn1lenres.injEq, true_and, and_true]; omega)
  . have g0 : asn1_checked_get_u8_typed w (wp) = 131 := by
      rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
          ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have g1 : asn1_checked_get_u8_typed w (wp + 1) = n / 65536 := by
      rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
          ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have g2 : asn1_checked_get_u8_typed w (wp + 2) = n / 256 % 256 := by
      rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
          ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have g3 : asn1_checked_get_u8_typed w (wp + 3) = n % 256 := by
      rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
          ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    simp only [hL, g0, g1, g2, g3]; rw [h.1] at he1
    ((simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true',
        decide_eq_false_iff_not]; simp (disch := omega) only [dite_eq_left, dite_eq_right]))
    all_goals first | rfl | (simp only [Asn1CheckedAsn1lenres.asn1_checked_asn1lenres.injEq, true_and, and_true]; omega)
  . have g0 : asn1_checked_get_u8_typed w (wp) = 132 := by
      rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
          ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have g1 : asn1_checked_get_u8_typed w (wp + 1) = n / 16777216 := by
      rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
          ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have g2 : asn1_checked_get_u8_typed w (wp + 2) = n / 65536 % 256 := by
      rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
          ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have g3 : asn1_checked_get_u8_typed w (wp + 3) = n / 256 % 256 := by
      rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
          ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have g4 : asn1_checked_get_u8_typed w (wp + 4) = n % 256 := by
      rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
          ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    simp only [hL, g0, g1, g2, g3, g4]; rw [h.1] at he1
    ((simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true',
        decide_eq_false_iff_not]; simp (disch := omega) only [dite_eq_left, dite_eq_right]))
    all_goals first | rfl | (simp only [Asn1CheckedAsn1lenres.asn1_checked_asn1lenres.injEq, true_and, and_true]; omega)

private theorem encode_len_core (out : List Int) (wp n : Int) (hn0 : 0 <= n) (hn1 : n <= 2147483647) (hwp0 : 0 <= wp)
    (hfit : wp + x690LenSizeSpec n <= aU8VecLenTyped out) : let w := asn1_checked_asn1_encode_len_typed out wp n;
    let sz := x690LenSizeSpec n; aU8VecLenTyped w = aU8VecLenTyped out /\ (forall j, 0 <= j -> (j < wp \/ wp + sz <= j)
    -> aU8VecRefTyped w j = aU8VecRefTyped out j) /\ (forall endv, wp + sz + n <= endv -> endv <= aU8VecLenTyped out ->
    asn1_checked_asn1_scan_len_typed w wp endv = Asn1CheckedAsn1lenres.asn1_checked_asn1lenres n (wp + sz) 0) := by
  have hfr := encode_len_frame out wp n hn0 hn1 hwp0 hfit; dsimp only at hfr |-
  exact And.intro hfr.1 (And.intro hfr.2 (fun endv he1 he2 =>
    (asn1_encode_len_roundtrip out wp n endv hn0 hn1 hwp0 he1 he2).2.2))

theorem asn1_encode_tlv_hdr_roundtrip (out : List Int) (wp tagByte contentLen endv : Int) (ht0 : 0 <= tagByte) (ht1 :
    tagByte <= 255) (hshort : tagByte % 32 < 31) (hpc : x690UniversalPcOkSpec (tagByte / 64) (tagByte % 32) (decide
    ((tagByte / 32) % 2 = 1))) (hn0 : 0 <= contentLen) (hn1 : contentLen <= 2147483647) (hwp0 : 0 <= wp) (hfit : wp + 1
    + x690LenSizeSpec contentLen + contentLen <= endv) (hend : endv <= aU8VecLenTyped out) :
    let w := asn1_checked_asn1_encode_tlv_hdr_typed out wp tagByte contentLen; let lsz := x690LenSizeSpec contentLen;
    aU8VecLenTyped w = aU8VecLenTyped out /\ (forall j, 0 <= j -> (j < wp \/ wp + 1 + lsz <= j) -> aU8VecRefTyped w j =
    aU8VecRefTyped out j) /\ asn1_checked_asn1_scan_tag_typed w wp endv = Asn1CheckedAsn1tagres.asn1_checked_asn1tagres
    (tagByte / 64) (decide ((tagByte / 32) % 2 = 1)) (tagByte % 32) (wp + 1) 0 /\ asn1_checked_asn1_scan_len_typed w (wp
    + 1) endv = Asn1CheckedAsn1lenres.asn1_checked_asn1lenres contentLen (wp + 1 + lsz) 0 := by
  dsimp only; have hln := alien_u8Len_nonneg out
  have hsz_eq : asn1_checked_asn1_len_size_typed contentLen = x690LenSizeSpec contentLen := asn1_len_size_exact
      contentLen
  have hsz_rng : 1 <= x690LenSizeSpec contentLen /\ x690LenSizeSpec contentLen <= 5 := by
    unfold x690LenSizeSpec; repeat (first | split | omega)
  have hpc_b : asn1_checked_asn1_universal_pc_ok_p_typed (tagByte / 64) (tagByte % 32)
      (decide ((tagByte / 32) % 2 = 1)) = true := (asn1_universal_pc_ok_exact _ _ _).2 hpc
  have hsp : asn1_checked_check_span_typed (aU8VecLenTyped out) wp (1 + x690LenSizeSpec contentLen) = true :=
    (check_span_iff _ _ _).2 (.intro hln (.intro hwp0 (.intro (by omega) (.intro (by omega) (by omega)))))
  have hw : asn1_checked_asn1_encode_tlv_hdr_typed out wp tagByte contentLen =
      asn1_checked_asn1_encode_len_typed (aU8VecSetTyped out wp tagByte) (wp + 1) contentLen := by
    unfold asn1_checked_asn1_encode_tlv_hdr_typed; dsimp only
    rw [hsz_eq, alien_fdiv_pos_eq tagByte 64 (by omega), alien_fdiv_pos_eq tagByte 32 (by omega),
        alien_fmod_pos_eq tagByte 32 (by omega), alien_fmod_pos_eq (tagByte / 32) 2 (by omega)]
    simp only [show Not (tagByte < 0) by omega, show Not (tagByte > 255) by omega,
               show Not (tagByte % 32 = 31) by omega, hpc_b, show Not (x690LenSizeSpec contentLen = 0) by omega,
               hsp, Bool.not_true, Bool.false_eq_true, reduceDIte]
    rw [put_u8_eq out wp tagByte hwp0 (by omega) ht0 ht1]
  rw [hw]; have hel := encode_len_core (aU8VecSetTyped out wp tagByte) (wp + 1) contentLen hn0 hn1 (by omega)
    (by rw [alien_u8Len_set]; omega)
  have hlen : aU8VecLenTyped (asn1_checked_asn1_encode_len_typed (aU8VecSetTyped out wp tagByte) (wp + 1) contentLen) =
      aU8VecLenTyped out := hel.1.trans (alien_u8Len_set _ _ _)
  refine (.intro hlen (.intro (fun j hj ho => ?_) (.intro ?_ (hel.2.2 endv (by omega) (by rw [alien_u8Len_set];
                                                                                          exact hend)))))
  . rw [hel.2.1 j hj (by omega), alien_u8Ref_set_ne out wp j tagByte hwp0 hj (by omega)]
  . have g0 : asn1_checked_get_u8_typed (asn1_checked_asn1_encode_len_typed (aU8VecSetTyped out wp tagByte) (wp + 1)
        contentLen) wp = tagByte := by
      rw [get_u8_eq _ wp hwp0 (by rw [hlen]; omega), hel.2.1 wp hwp0 (Or.inl (by omega)), alien_u8Ref_set_same out wp
        tagByte hwp0 (by omega) ht0 ht1]
    have hsf := (asn1_scan_tag_short_form_exact _ wp endv hwp0 (by omega) (by rw [hlen]; exact hend) (by rw [g0];
                                                                                                         exact
        hshort)).1
    rw [g0] at hsf; exact hsf hpc

private theorem validate_prim_tlv_valid (buf : List Int) (off n : Int) (maxDepth maxItems : Int) (strictSet : Bool)
    (hoff0 : 0 <= off) (hn0 : 0 < n) (hfit : off + n <= aU8VecLenTyped buf) (hd : 1 <= maxDepth /\ maxDepth <= 128) (hmi
    : 1 <= maxItems /\ maxItems <= 1048576) (hshort : asn1_checked_get_u8_typed buf off % 32 < 31) (hprim :
    (asn1_checked_get_u8_typed buf off / 32) % 2 = 0) (hpcok : x690UniversalPcOkSpec (asn1_checked_get_u8_typed buf off
    / 64) (asn1_checked_get_u8_typed buf off % 32) false) (hlen_short : asn1_checked_get_u8_typed buf (off + 1) < 128)
    (hlen_eq : asn1_checked_get_u8_typed buf (off + 1) = n - 2) (hcontent : asn1_checked_asn1_prim_content_valid_p_typed
    buf (asn1_checked_get_u8_typed buf off / 64) (asn1_checked_get_u8_typed buf off % 32) (off + 2) (n - 2) = true) :
    asn1_checked_asn1_valid_p_typed buf off n maxDepth maxItems strictSet = true := by
  rw [(asn1_validate_bounds_and_guards buf [] off n maxDepth maxItems strictSet).2.2]
  refine (.intro hoff0 (.intro hn0 (.intro hfit ?_))); have hln := alien_u8Len_nonneg buf
  have hslen := (asn1_stack_len_exact maxDepth).1 hd; have hst_len := alien_i64Len_make (4 + maxDepth * 4) 0 (by omega)
  have hsp : asn1_checked_check_span_typed (aU8VecLenTyped buf) off n = true :=
    (check_span_iff _ _ _).2 (.intro hln (.intro hoff0 (.intro (by omega) (.intro (by omega) (by omega)))))
  have hb1 := get_u8_bounds buf (off + 1); have htn : asn1_checked_scan_tag_next_typed buf off (off + n) = off + 1 := by
    have hc : (((decide (off < 0) || decide (off + n < 0)) || decide (off > off + n)) ||
               decide (off + n > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold asn1_checked_scan_tag_next_typed; dsimp only
    rw [alien_fdiv_pos_eq _ 64 (by omega), alien_fdiv_pos_eq _ 32 (by omega), alien_fmod_pos_eq _ 32 (by omega),
        alien_fmod_pos_eq _ 2 (by omega), hprim]
    have hpc_t : asn1_checked_asn1_universal_pc_ok_p_typed (asn1_checked_get_u8_typed buf off / 64)
        (asn1_checked_get_u8_typed buf off % 32) false = true := (asn1_universal_pc_ok_exact _ _ _).2 hpcok
    simp only [hc, Bool.false_eq_true, show Not (off = off + n) by omega, hshort,
               show decide ((0 : Int) = 1) = false by decide, hpc_t, reduceDIte]
  have htv : asn1_checked_scan_tag_val_typed buf off (off + n) = asn1_checked_get_u8_typed buf off % 32 := by
    unfold asn1_checked_scan_tag_val_typed; rw [alien_fmod_pos_eq _ 32 (by omega)]; simp only [hshort, reduceDIte]
  have hvp : asn1_checked_scan_len_next_typed buf (off + 1) (off + n) = off + 2 := by
    have hc : (((decide (off + 1 < 0) || decide (off + n < 0)) || decide (off + 1 > off + n)) ||
               decide (off + n > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold asn1_checked_scan_len_next_typed; dsimp only
    simp only [hc, Bool.false_eq_true, show Not (off + 1 = off + n) by omega, hlen_short,
               show Not (asn1_checked_get_u8_typed buf (off + 1) > off + n - (off + 1 + 1)) by omega, reduceDIte]
    omega
  have hvl : asn1_checked_scan_len_val_typed buf (off + 1) = n - 2 := by
    unfold asn1_checked_scan_len_val_typed; simp only [hlen_short, reduceDIte]; exact hlen_eq
  unfold asn1_checked_asn1_validate_typed asn1_checked_asn1_validate_with_stack_typed
      asn1_checked_asn1_validate_into_typed
  simp only [show (decide (maxDepth < 1) || decide (maxDepth > 128)) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             hslen, hst_len, hsp,
             show (decide (4 + maxDepth * 4 >= 1) && decide (4 + maxDepth * 4 <= 516)) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
             show ((decide (4 + maxDepth * 4 < 1) || decide (4 + maxDepth * 4 < 1)) ||
                   decide (4 + maxDepth * 4 < 4 + maxDepth * 4)) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             show Not (4 + maxDepth * 4 < 1) by omega, show Not (4 + maxDepth * 4 < 4 + maxDepth * 4) by omega,
             show Not (off < 0) by omega, show Not (n <= 0) by omega, show Not (maxItems < 1) by omega,
             show decide (maxItems > 1048576) = false by simp only [decide_eq_false_iff_not]; omega,
             decide_false, Bool.false_or, Bool.not_true, Bool.false_eq_true, reduceDIte]
  rw [htn]; simp only [show Not (off + 1 < 0) by omega, reduceDIte]
  rw [hvp]; simp only [show Not (off + 2 < 0) by omega, reduceDIte]
  rw [alien_fdiv_pos_eq _ 64 (by omega), alien_fdiv_pos_eq _ 32 (by omega), alien_fmod_pos_eq _ 2 (by omega), hprim,
      htv, hvl]
  simp only [show decide ((0 : Int) = 1) = false by decide, Bool.not_false, hcontent, reduceDIte]
  rw [st_ret_get0 _ _ (by rw [hst_len]; omega)]; omega

theorem asn1_encode_bool_roundtrip (out : List Int) (wp : Int) (v : Bool) (hwp0 : 0 <= wp) (hfit : wp + 3 <=
    aU8VecLenTyped out) : let w := asn1_checked_asn1_encode_bool_typed out wp v; aU8VecLenTyped w = aU8VecLenTyped out
    /\ (forall j, 0 <= j -> (j < wp \/ wp + 3 <= j) -> aU8VecRefTyped w j = aU8VecRefTyped out j) /\
    asn1_checked_get_u8_typed w wp = 1 /\ asn1_checked_get_u8_typed w (wp + 1) = 1 /\ asn1_checked_get_u8_typed w (wp +
    2) = (if v then 255 else 0) /\ asn1_checked_asn1_bool_valid_p_typed w (wp + 2) 1 = true /\
    asn1_checked_asn1_valid_p_typed w wp 3 1 1 true = true := by
  dsimp only; have := alien_u8Len_nonneg out
  have hsp := (check_span_iff (aU8VecLenTyped out) wp 3).mpr (by omega)
  have hE := asn1_checked_asn1_encode_bool_typed.eq_1 out wp v
  simp only [hsp, Bool.not_true, Bool.false_eq_true, reduceDIte, dite_eq_ite, reduceIte] at hE
  generalize asn1_checked_asn1_encode_bool_typed out wp v = w at hE |-
  have hvb : 0 <= (if v then (255 : Int) else 0) /\ (if v then (255 : Int) else 0) <= 255 := by cases v <;> decide
  have hl : aU8VecLenTyped w = aU8VecLenTyped out := by
    rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
        ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
  have g0 : asn1_checked_get_u8_typed w wp = 1 := by
    rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
        ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
  have g1 : asn1_checked_get_u8_typed w (wp + 1) = 1 := by
    rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
        ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
  have g2 : asn1_checked_get_u8_typed w (wp + 2) = (if v then 255 else 0) := by
    rw [hE]; cases v <;> (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same,
        put_u8_len, ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
  have hbv : asn1_checked_asn1_bool_valid_p_typed w (wp + 2) 1 = true := by
    rw [asn1_bool_valid_exact, g2]; refine .intro rfl (.intro (by omega) (.intro (by omega) ?_)); cases v <;> simp
  have hprim : asn1_checked_asn1_prim_content_valid_p_typed w 0 1 (wp + 2) 1 = true := by
    rw [asn1_prim_content_valid_exact]; refine .intro (by omega) (.intro (by omega) (.intro (by omega) (fun _ => ?_)))
    repeat' apply And.intro
    all_goals intro h; first | exact hbv | omega
  refine .intro hl (.intro (fun j hj ho => by rw [hE]; (simp (disch := ((try simp only [put_u8_len]);
                                                                        omega)) only [get_put_ne, get_put_same,
      put_u8_len, ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])) (.intro g0 (.intro g1 (.intro g2 (.intro hbv
      ?_)))))
  exact validate_prim_tlv_valid w wp 3 1 1 true (by omega) (by omega) (by omega) (by omega) (by omega)
    (by rw [g0]; decide) (by rw [g0]; decide) (by rw [g0]; unfold x690UniversalPcOkSpec; simp)
    (by rw [g1]; decide) (by rw [g1]; omega) (by rw [g0]; exact hprim)

theorem asn1_encode_null_roundtrip (out : List Int) (wp : Int) (hwp0 : 0 <= wp) (hfit : wp + 2 <= aU8VecLenTyped out) :
    let w := asn1_checked_asn1_encode_null_typed out wp; aU8VecLenTyped w = aU8VecLenTyped out /\ (forall j, 0 <= j ->
    (j < wp \/ wp + 2 <= j) -> aU8VecRefTyped w j = aU8VecRefTyped out j) /\ asn1_checked_get_u8_typed w wp = 5 /\
    asn1_checked_get_u8_typed w (wp + 1) = 0 /\ asn1_checked_asn1_null_valid_p_typed w (wp + 2) 0 = true /\
    asn1_checked_asn1_valid_p_typed w wp 2 1 1 true = true := by
  dsimp only; have := alien_u8Len_nonneg out
  have hsp := (check_span_iff (aU8VecLenTyped out) wp 2).mpr (by omega)
  have hE := asn1_checked_asn1_encode_null_typed.eq_1 out wp
  simp only [hsp, Bool.not_true, Bool.false_eq_true, reduceDIte, dite_eq_ite, reduceIte] at hE
  generalize asn1_checked_asn1_encode_null_typed out wp = w at hE |-
  have hl : aU8VecLenTyped w = aU8VecLenTyped out := by
    rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
        ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
  have g0 : asn1_checked_get_u8_typed w wp = 5 := by
    rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
        ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
  have g1 : asn1_checked_get_u8_typed w (wp + 1) = 0 := by
    rw [hE]; (simp (disch := ((try simp only [put_u8_len]); omega)) only [get_put_ne, get_put_same, put_u8_len,
        ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])
  have hnv : asn1_checked_asn1_null_valid_p_typed w (wp + 2) 0 = true := by rw [asn1_null_valid_exact]; omega
  have hprim : asn1_checked_asn1_prim_content_valid_p_typed w 0 5 (wp + 2) 0 = true := by
    rw [asn1_prim_content_valid_exact]; refine .intro (by omega) (.intro (by omega) (.intro (by omega) (fun _ => ?_)))
    repeat' apply And.intro
    all_goals intro h; first | exact hnv | omega
  refine .intro hl (.intro (fun j hj ho => by rw [hE]; (simp (disch := ((try simp only [put_u8_len]);
                                                                        omega)) only [get_put_ne, get_put_same,
      put_u8_len, ref_put_ne, alien_fdiv_pos_eq, alien_fmod_pos_eq])) (.intro g0 (.intro g1 (.intro hnv ?_))))
  exact validate_prim_tlv_valid w wp 2 1 1 true (by omega) (by omega) (by omega) (by omega) (by omega)
    (by rw [g0]; decide) (by rw [g0]; decide) (by rw [g0]; unfold x690UniversalPcOkSpec; simp)
    (by rw [g1]; decide) (by rw [g1]; omega) (by rw [g0]; exact hprim)

theorem asn1_i64_content_len_and_wire_size_exact (v : Int) (hvlo : -(9223372036854775808 : Int) <= v) (hvhi : v <=
    9223372036854775807) : let k := asn1_checked_asn1_i64_content_len_typed v; 1 <= k /\ k <= 8 /\
    asn1_checked_asn1_i64_wire_size_typed v = 2 + k /\ -((2 : Int) ^ (8 * k.toNat - 1)) <= v /\ v < (2 : Int) ^ (8 *
    k.toNat - 1) /\ (k > 1 -> v < -((2 : Int) ^ (8 * (k - 1).toNat - 1)) \/ (2 : Int) ^ (8 * (k - 1).toNat - 1) <= v)
    := by
  grind (splits := 40) [asn1_checked_asn1_i64_content_len_typed, asn1_checked_asn1_i64_wire_size_typed,
    alien_fdiv_pos_eq, alien_fmod_pos_eq]

private theorem beUintVal_append_one (acc : Int) (xs : List Int) (b : Int) : beUintVal acc (xs ++ [b]) = beUintVal acc
    xs * 256 + b := by
  induction xs generalizing acc with
  | nil => rfl
  | cons x rest ih => exact ih (acc * 256 + x)

private theorem bufSlice_snoc (buf : List Int) (pos : Int) (k : Nat) : bufSlice buf pos (k + 1) = bufSlice buf pos k ++
    [asn1_checked_get_u8_typed buf (pos + (k : Int))] := by
  induction k generalizing pos with
  | zero => simp only [bufSlice, Int.ofNat_zero, Int.add_zero, List.nil_append]
  | succ k ih =>
    change asn1_checked_get_u8_typed buf pos :: bufSlice buf (pos + 1) (k + 1) =
      asn1_checked_get_u8_typed buf pos :: (bufSlice buf (pos + 1) k ++ [asn1_checked_get_u8_typed buf (pos + ((k + 1 :
          Nat) : Int))])
    rw [ih (pos + 1), show pos + 1 + (k : Int) = pos + ((k + 1 : Nat) : Int) by omega]

private theorem bufSlice_eq_of_pointwise (b1 b2 : List Int) (pos : Int) (k : Nat) (h : forall i, pos <= i -> i < pos +
    (k : Int) -> asn1_checked_get_u8_typed b1 i = asn1_checked_get_u8_typed b2 i) : bufSlice b1 pos k = bufSlice b2 pos
    k := by
  induction k generalizing pos with
  | zero => rfl
  | succ k ih =>
    simp only [bufSlice]; rw [h pos (by omega) (by omega), ih (pos + 1) (fun i hi0 hi1 => h i (by omega) (by omega))]

private theorem bufSlice_length (buf : List Int) (pos : Int) (k : Nat) : (bufSlice buf pos k).length = k := by
  induction k generalizing pos with
  | zero => rfl
  | succ k ih => simp [bufSlice, ih]

private theorem write_i64_be_loop_props (k : Nat) : forall (out : List Int) (wp m : Int) (neg : Bool) (hrem : (k : Int)
    >= 0), 0 <= wp -> wp + (k : Int) <= aU8VecLenTyped out -> 0 <= m -> m < (256 : Int) ^ k ->
    let w := asn1_checked_write_i64_be_loop_typed out wp m neg (k : Int) hrem; aU8VecLenTyped w = aU8VecLenTyped out /\
    (forall j, 0 <= j -> (j < wp \/ wp + (k : Int) <= j) -> aU8VecRefTyped w j = aU8VecRefTyped out j) /\ beUintVal 0
    (bufSlice w wp k) = (if neg then (256 : Int) ^ k - 1 - m else m) := by
  induction k with
  | zero =>
    intro out wp m neg hrem hwp0 hfit hm0 hmlt; dsimp only; rw [asn1_checked_write_i64_be_loop_typed]
    simp only [show ((0 : Nat) : Int) <= 0 by omega, reduceDIte, bufSlice, beUintVal]
    refine (.intro trivial (.intro (fun _ _ _ => trivial) ?_)); cases neg <;> simp <;> omega
  | succ k ih =>
    intro out wp m neg hrem hwp0 hfit hm0 hmlt; dsimp only; rw [asn1_checked_write_i64_be_loop_typed]
    simp only [show Not (((k + 1 : Nat) : Int) <= 0) by omega,
               show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega, reduceDIte]
    rw [alien_fmod_pos_eq m 256 (by omega), alien_fdiv_pos_eq m 256 (by omega)]
    have hlo : 0 <= m % 256 /\ m % 256 <= 255 := by omega
    have hb : 0 <= (if _h : neg = true then 255 - m % 256 else m % 256) /\
              (if _h : neg = true then 255 - m % 256 else m % 256) <= 255 := by cases neg <;> simp <;> omega
    have hdiv_lt : m / 256 < (256 : Int) ^ k := by
      have hpow : (256 : Int) ^ (k + 1) = (256 : Int) ^ k * 256 := Int.pow_succ _ _; omega
    have ho0 : asn1_checked_put_u8_typed out (wp + (k : Int))
        (if _h : neg = true then 255 - m % 256 else m % 256) =
        aU8VecSetTyped out (wp + (k : Int))
          (if _h : neg = true then 255 - m % 256 else m % 256) :=
      put_u8_eq out (wp + (k : Int)) _ (by omega) (by omega) hb.1 hb.2
    rw [ho0]; have hrec := ih (aU8VecSetTyped out (wp + (k : Int)) (if _h : neg = true then 255 - m % 256 else m % 256))
      wp (m / 256) neg (by omega) hwp0 (by rw [alien_u8Len_set]; omega) (by omega) hdiv_lt
    dsimp only at hrec; generalize hw_eq : asn1_checked_write_i64_be_loop_typed
        (aU8VecSetTyped out (wp + (k : Int)) (if _h : neg = true then 255 - m % 256 else m % 256))
        wp (m / 256) neg (k : Int) (by omega) = w at hrec |-
    have hlen : aU8VecLenTyped w = aU8VecLenTyped out := hrec.1.trans (alien_u8Len_set _ _ _)
    refine (.intro hlen (.intro (fun j hj ho => ?_) ?_))
    . rw [hrec.2.1 j hj (by omega), alien_u8Ref_set_ne out (wp + (k : Int)) j _ (by omega) hj (by omega)]
    . rw [bufSlice_snoc, beUintVal_append_one, hrec.2.2]; have glast : asn1_checked_get_u8_typed w (wp + (k : Int)) =
          (if _h : neg = true then 255 - m % 256 else m % 256) := by
        rw [get_u8_eq w (wp + (k : Int)) (by omega) (by rw [hlen]; omega), hrec.2.1 (wp + (k : Int)) (by omega) (Or.inr
          (by omega)), alien_u8Ref_set_same out (wp + (k : Int)) _ (by omega) (by omega) hb.1 hb.2]
      rw [glast]; have hpow : (256 : Int) ^ (k + 1) = (256 : Int) ^ k * 256 := Int.pow_succ _ _
      cases neg <;> simp only [Bool.false_eq_true, reduceIte, reduceDIte] <;> omega

private theorem beUintVal_first_two_bytes (b0 b1 : Int) (rest : List Int) (hb : forall x, Membership.mem (b0 :: b1 ::
    rest) x -> 0 <= x /\ x <= 255) : (b0 = 0 -> b1 < 128 -> beUintVal 0 (b0 :: b1 :: rest) < (256 : Int) ^ (rest.length
    + 1) / 2) /\ (b0 = 255 -> b1 >= 128 -> (256 : Int) ^ (rest.length + 2) - (256 : Int) ^ (rest.length + 1) / 2 <=
    beUintVal 0 (b0 :: b1 :: rest)) := by
  have hbe_bounds : forall (xs : List Int) (acc : Int), 0 <= acc -> (forall x, Membership.mem (xs) x -> 0 <= x /\ x <=
      255) ->
      acc * (256 : Int) ^ xs.length <= beUintVal acc xs /\
      beUintVal acc xs < (acc + 1) * (256 : Int) ^ xs.length := by
    intro xs; induction xs with
    | nil => intro acc _ _; simp [beUintVal]; omega
    | cons x tl ih =>
      intro acc hacc hxs; have hx := hxs x (List.mem_cons_self ..)
      have htl := ih (acc * 256 + x) (by omega) (fun y hy => hxs y (List.mem_cons_of_mem _ hy))
      simp only [List.length_cons, beUintVal]
      have hpow : (256 : Int) ^ (tl.length + 1) = (256 : Int) ^ tl.length * 256 := Int.pow_succ _ _
      have hp0 : (0 : Int) < (256 : Int) ^ tl.length := Int.pow_pos (by omega); constructor
      . calc acc * (256 : Int) ^ (tl.length + 1)
            = (acc * 256) * (256 : Int) ^ tl.length := by
              rw [hpow, Int.mul_comm ((256 : Int) ^ tl.length) 256, Int.mul_assoc]
          _ <= (acc * 256 + x) * (256 : Int) ^ tl.length := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
          _ <= beUintVal (acc * 256 + x) tl := htl.1
      . calc beUintVal (acc * 256 + x) tl
            < (acc * 256 + x + 1) * (256 : Int) ^ tl.length := htl.2
          _ <= ((acc + 1) * 256) * (256 : Int) ^ tl.length := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
          _ = (acc + 1) * (256 : Int) ^ (tl.length + 1) := by
            rw [hpow, Int.mul_comm ((256 : Int) ^ tl.length) 256, Int.mul_assoc]
  have htl_b : forall x, Membership.mem (rest) x -> 0 <= x /\ x <= 255 := fun x hx => hb x (List.mem_cons_of_mem _
      (List.mem_cons_of_mem _ hx))
  have hp1 : (256 : Int) ^ (rest.length + 1) = (256 : Int) ^ rest.length * 256 := Int.pow_succ _ _
  have hp2 : (256 : Int) ^ (rest.length + 2) = (256 : Int) ^ (rest.length + 1) * 256 := Int.pow_succ _ _
  have hp0 : (0 : Int) < (256 : Int) ^ rest.length := Int.pow_pos (by omega); constructor
  . intro h0 h1
    have h := (hbe_bounds rest (0 * 256 + b1) (by have := hb b1 (List.mem_cons_of_mem _ (List.mem_cons_self ..)); omega)
        htl_b).2
    simp only [beUintVal, Int.zero_mul, Int.zero_add, h0] at h |-
    have hm : (b1 + 1) * (256 : Int) ^ rest.length <= 128 * (256 : Int) ^ rest.length :=
      Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
    omega
  . intro h0 h1; have h := (hbe_bounds rest (255 * 256 + b1) (by omega) htl_b).1
    simp only [beUintVal, Int.zero_mul, Int.zero_add, h0] at h |-
    have hm : (255 * 256 + 128) * (256 : Int) ^ rest.length <= (255 * 256 + b1) * (256 : Int) ^ rest.length :=
      Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
    omega

private theorem beUintVal_msb_sign (b0 : Int) (rest : List Int) (hb : forall x, Membership.mem (b0 :: rest) x -> 0 <= x
    /\ x <= 255) : (b0 >= 128 <-> (256 : Int) ^ (rest.length + 1) / 2 <= beUintVal 0 (b0 :: rest)) := by
  have hbe_bounds : forall (xs : List Int) (acc : Int), 0 <= acc -> (forall x, Membership.mem (xs) x -> 0 <= x /\ x <=
      255) ->
      acc * (256 : Int) ^ xs.length <= beUintVal acc xs /\
      beUintVal acc xs < (acc + 1) * (256 : Int) ^ xs.length := by
    intro xs; induction xs with
    | nil => intro acc _ _; simp [beUintVal]; omega
    | cons x tl ih =>
      intro acc hacc hxs; have hx := hxs x (List.mem_cons_self ..)
      have htl := ih (acc * 256 + x) (by omega) (fun y hy => hxs y (List.mem_cons_of_mem _ hy))
      simp only [List.length_cons, beUintVal]
      have hpow : (256 : Int) ^ (tl.length + 1) = (256 : Int) ^ tl.length * 256 := Int.pow_succ _ _; constructor
      . calc acc * (256 : Int) ^ (tl.length + 1)
            = (acc * 256) * (256 : Int) ^ tl.length := by
              rw [hpow, Int.mul_comm ((256 : Int) ^ tl.length) 256, Int.mul_assoc]
          _ <= (acc * 256 + x) * (256 : Int) ^ tl.length := Int.mul_le_mul_of_nonneg_right (by omega) (Int.pow_nonneg
              (by omega))
          _ <= beUintVal (acc * 256 + x) tl := htl.1
      . calc beUintVal (acc * 256 + x) tl
            < (acc * 256 + x + 1) * (256 : Int) ^ tl.length := htl.2
          _ <= ((acc + 1) * 256) * (256 : Int) ^ tl.length := Int.mul_le_mul_of_nonneg_right (by omega) (Int.pow_nonneg
              (by omega))
          _ = (acc + 1) * (256 : Int) ^ (tl.length + 1) := by
            rw [hpow, Int.mul_comm ((256 : Int) ^ tl.length) 256, Int.mul_assoc]
  have hb0 := hb b0 (List.mem_cons_self ..)
  have htl_b : forall x, Membership.mem (rest) x -> 0 <= x /\ x <= 255 := fun x hx => hb x (List.mem_cons_of_mem _ hx)
  have h := hbe_bounds rest b0 hb0.1 htl_b; simp only [beUintVal, Int.zero_mul, Int.zero_add] at h |-
  have hp1 : (256 : Int) ^ (rest.length + 1) = (256 : Int) ^ rest.length * 256 := Int.pow_succ _ _
  have hp0 : (0 : Int) < (256 : Int) ^ rest.length := Int.pow_pos (by omega); constructor
  . intro hge; have hm : 128 * (256 : Int) ^ rest.length <= b0 * (256 : Int) ^ rest.length :=
      Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
    omega
  . intro hge; by_cases hlt : b0 < 128
    . have hm : (b0 + 1) * (256 : Int) ^ rest.length <= 128 * (256 : Int) ^ rest.length :=
        Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
      omega
    . omega

private theorem bufSlice_mem_bounds (buf : List Int) (pos : Int) (k : Nat) : forall x, Membership.mem (bufSlice buf pos
    k) x -> 0 <= x /\ x <= 255 := by
  induction k generalizing pos with
  | zero => intro x hx; cases hx
  | succ k ih =>
    intro x hx; simp only [bufSlice, List.mem_cons] at hx; rcases hx with rfl | htl
    . exact get_u8_bounds buf pos
    . exact ih (pos + 1) x htl

theorem asn1_encode_i64_roundtrip (out : List Int) (wp v : Int) (hvlo : -(9223372036854775808 : Int) <= v) (hvhi : v <=
    9223372036854775807) (hwp0 : 0 <= wp) (hfit : wp + asn1_checked_asn1_i64_wire_size_typed v <= aU8VecLenTyped out) :
    let k := asn1_checked_asn1_i64_content_len_typed v; let w := asn1_checked_asn1_encode_i64_typed out wp v;
    aU8VecLenTyped w = aU8VecLenTyped out /\ (forall j, 0 <= j -> (j < wp \/ wp + 2 + k <= j) -> aU8VecRefTyped w j =
    aU8VecRefTyped out j) /\ asn1_checked_get_u8_typed w wp = 2 /\ asn1_checked_get_u8_typed w (wp + 1) = k /\
    asn1_checked_asn1_int_valid_p_typed w (wp + 2) k = true /\ asn1_checked_asn1_valid_p_typed w wp (2 + k) 1 1 true =
    true /\ decodeTwosComp (bufSlice w (wp + 2) k.toNat) = v := by
  dsimp only
  have hln := alien_u8Len_nonneg out
  have hk := asn1_i64_content_len_and_wire_size_exact v hvlo hvhi
  dsimp only at hk
  generalize hk_eq : asn1_checked_asn1_i64_content_len_typed v = k at hk |-
  rw [hk.2.2.1] at hfit
  have hkn : (k.toNat : Int) = k := by omega
  have hsp : asn1_checked_check_span_typed (aU8VecLenTyped out) wp (2 + k) = true :=
    (check_span_iff _ _ _).2 (.intro hln (.intro hwp0 (.intro (by omega) (.intro (by omega) (by omega)))))
  have hm_pow : (2 : Int) ^ (8 * k.toNat) = (256 : Int) ^ k.toNat := by
    have : forall n : Nat, (2 : Int) ^ (8 * n) = (256 : Int) ^ n := by
      intro n; induction n with
      | zero => rfl
      | succ n ih =>
        rw [show 8 * (n + 1) = 8 * n + 8 by omega, Int.pow_add, ih, Int.pow_succ]; rfl
    exact this k.toNat
  have hhalf_pow : 2 * (2 : Int) ^ (8 * k.toNat - 1) = (256 : Int) ^ k.toNat := by
    have hkpos : 1 <= k.toNat := by omega
    have h1 : (2 : Int) ^ (8 * k.toNat) = (2 : Int) ^ (8 * k.toNat - 1) * 2 := by
      conv => lhs; rw [show 8 * k.toNat = (8 * k.toNat - 1) + 1 by omega]
      exact Int.pow_succ _ _
    omega
  have hm0 : 0 <= (if _h : decide (v < 0) = true then -1 - v else v) := by
    by_cases hv : v < 0 <;> simp [hv] <;> omega
  have hmlt : (if _h : decide (v < 0) = true then -1 - v else v) < (256 : Int) ^ k.toNat := by
    by_cases hv : v < 0 <;> simp [hv] <;> omega
  have hw : asn1_checked_asn1_encode_i64_typed out wp v =
      asn1_checked_write_i64_be_loop_typed
        (aU8VecSetTyped (aU8VecSetTyped out wp 2) (wp + 1) k)
        (wp + 2) (if _h : decide (v < 0) = true then -1 - v else v) (decide (v < 0)) (k.toNat : Int) (by omega) := by
    unfold asn1_checked_asn1_encode_i64_typed; dsimp only
    simp only [hk_eq, show Not (k < 1) by omega, show Not (k > 8) by omega, hsp, Bool.not_true, Bool.false_eq_true,
        reduceDIte]
    rw [put_u8_eq out wp 2 hwp0 (by omega) (by omega) (by omega),
        put_u8_eq _ (wp + 1) k (by omega) (by rw [alien_u8Len_set]; omega) (by omega) (by omega)]
    congr 1; exact hkn.symm
  rw [hw]
  generalize hw_eq : asn1_checked_write_i64_be_loop_typed
      (aU8VecSetTyped (aU8VecSetTyped out wp 2) (wp + 1) k) (wp + 2)
      (if _h : decide (v < 0) = true then -1 - v else v) (decide (v < 0)) (k.toNat : Int) (by omega) = w
  have hlp := write_i64_be_loop_props k.toNat (aU8VecSetTyped (aU8VecSetTyped out wp 2) (wp + 1) k)
    (wp + 2) (if _h : decide (v < 0) = true then -1 - v else v) (decide (v < 0)) (by omega)
    (by omega) (by rw [alien_u8Len_set, alien_u8Len_set]; omega) hm0 hmlt
  dsimp only at hlp; rw [hw_eq] at hlp
  have hlen : aU8VecLenTyped w = aU8VecLenTyped out := by rw [hlp.1, alien_u8Len_set, alien_u8Len_set]
  have g0 : asn1_checked_get_u8_typed w wp = 2 := by
    rw [get_u8_eq w wp hwp0 (by rw [hlen]; omega), hlp.2.1 wp hwp0 (Or.inl (by omega)), alien_u8Ref_set_ne _ _ _ _ (by
      omega) hwp0 (by omega), alien_u8Ref_set_same out wp 2 hwp0 (by omega) (by omega) (by omega)]
  have g1 : asn1_checked_get_u8_typed w (wp + 1) = k := by
    rw [get_u8_eq w (wp + 1) (by omega) (by rw [hlen]; omega), hlp.2.1 (wp + 1) (by omega) (Or.inl (by omega)),
      alien_u8Ref_set_same _ (wp + 1) k (by omega) (by rw [alien_u8Len_set]; omega) (by omega) (by omega)]
  have hbe_val : beUintVal 0 (bufSlice w (wp + 2) k.toNat) =
      if v < 0 then (256 : Int) ^ k.toNat + v else v := by
    rw [hlp.2.2]
    by_cases hv : v < 0 <;> simp [hv] <;> omega
  have hdec : decodeTwosComp (bufSlice w (wp + 2) k.toNat) = v := by
    generalize hsl_eq : bufSlice w (wp + 2) k.toNat = sl
    have hsb : forall x, Membership.mem (sl) x -> 0 <= x /\ x <= 255 := by
      rw [<- hsl_eq]; exact bufSlice_mem_bounds w _ _
    have hlen_sl : sl.length = k.toNat := by rw [<- hsl_eq]; exact bufSlice_length w _ _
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
      . simp only [hv, reduceIte] at hbe_val |-
        have hge : b0 >= 128 := hmsb.2 (by rw [hbe_val]; omega)
        simp only [hge, reduceIte]; omega
      . simp only [hv, reduceIte] at hbe_val |-
        have hlt : Not (b0 >= 128) := fun hge => by have := hmsb.1 hge; rw [hbe_val] at this; omega
        simp only [hlt, reduceIte]
  have hintv : asn1_checked_asn1_int_valid_p_typed w (wp + 2) k = true := by
    rw [asn1_int_valid_exact]
    refine (.intro hk.1 (.intro (by omega) (.intro (by rw [hlen]; omega) ?_)))
    by_cases hk1 : k = 1
    . exact Or.inl hk1
    . right
      have hk2 : 2 <= k.toNat := by omega
      have hmin := hk.2.2.2.2.2 (by omega)
      have hprev_pow : 2 * (2 : Int) ^ (8 * (k - 1).toNat - 1) = (256 : Int) ^ (k.toNat - 1) := by
        have h256 : forall n : Nat, (2 : Int) ^ (8 * n) = (256 : Int) ^ n := by
          intro n; induction n with
          | zero => rfl
          | succ n ih => rw [show 8 * (n + 1) = 8 * n + 8 by omega, Int.pow_add, ih, Int.pow_succ]; rfl
        have h1 : (k - 1).toNat = k.toNat - 1 := by omega
        have h2 : (2 : Int) ^ (8 * (k.toNat - 1)) = (2 : Int) ^ (8 * (k.toNat - 1) - 1) * 2 := by
          conv => lhs; rw [show 8 * (k.toNat - 1) = (8 * (k.toNat - 1) - 1) + 1 by omega]
          exact Int.pow_succ _ _
        rw [h1, <- h256 (k.toNat - 1), h2]; omega
      have hslice_eq : bufSlice w (wp + 2) k.toNat =
          asn1_checked_get_u8_typed w (wp + 2) :: asn1_checked_get_u8_typed w (wp + 2 + 1) ::
            bufSlice w (wp + 2 + 1 + 1) (k.toNat - 2) := by
        rw [show k.toNat = (k.toNat - 2) + 2 by omega]; rfl
      have hsb : forall x, Membership.mem (bufSlice w (wp + 2) k.toNat) x -> 0 <= x /\ x <= 255 := bufSlice_mem_bounds w
          _ _
      rw [hslice_eq] at hsb hbe_val
      have hft := beUintVal_first_two_bytes _ _ _ hsb
      have hrl : (bufSlice w (wp + 2 + 1 + 1) (k.toNat - 2)).length = k.toNat - 2 := bufSlice_length w _ _
      rw [hrl, show k.toNat - 2 + 1 = k.toNat - 1 by omega, show k.toNat - 2 + 2 = k.toNat by omega] at hft
      have hp_step : (256 : Int) ^ k.toNat = (256 : Int) ^ (k.toNat - 1) * 256 := by
        conv => lhs; rw [show k.toNat = (k.toNat - 1) + 1 by omega]
        exact Int.pow_succ _ _
      constructor
      . intro (.intro hb0 hb1)
        have hlt := hft.1 hb0 hb1
        rw [hbe_val] at hlt
        by_cases hv : v < 0
        . simp only [hv, reduceIte] at hlt; omega
        . simp only [hv, reduceIte] at hlt; omega
      . intro (.intro hb0 hb1)
        have hge := hft.2 hb0 hb1
        rw [hbe_val] at hge
        by_cases hv : v < 0
        . simp only [hv, reduceIte] at hge; omega
        . simp only [hv, reduceIte] at hge; omega
  have hprim : asn1_checked_asn1_prim_content_valid_p_typed w 0 2 (wp + 2) k = true := by
    rw [asn1_prim_content_valid_exact]; refine (.intro (by omega) (.intro (by omega) (.intro (by rw [hlen]; omega) (fun
        _ => ?_))))
    exact (.intro (fun _ => by omega) (.intro (fun _ => hintv) (.intro (fun _ => by omega) (.intro (fun _ => by omega)
        (.intro (fun _ => by omega) (.intro (fun _ => by omega) (.intro (fun _ => by omega) (.intro (fun _ => by omega)
        (.intro (fun _ => by omega) (.intro (fun _ => by omega) (.intro (fun _ => by omega) (fun _
        => by omega))))))))))))
  refine (.intro hlen (.intro (fun j hj ho => by rw [hlp.2.1 j hj (by omega), alien_u8Ref_set_ne _ _ _ _ (by omega) hj
    (by omega), alien_u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)]) (.intro g0 (.intro g1 (.intro hintv (.intro ?_
    hdec))))))
  exact validate_prim_tlv_valid w wp (2 + k) 1 1 true hwp0 (by omega) (by rw [hlen]; omega)
    (.intro (by omega) (by omega)) (.intro (by omega) (by omega))
    (by rw [g0]; decide) (by rw [g0]; decide) (by rw [g0]; unfold x690UniversalPcOkSpec; simp)
    (by rw [g1]; omega) (by rw [g1]; omega) (by rw [g0, show 2 + k - 2 = k by omega]; exact hprim)

theorem asn1_encode_checked_sound (n tagByte contentLen v : Int) (vb : Bool) :
    -- 1. asn1-encode-len-checked
    (((n < 0 \/ n > 2147483647) -> exists msg, asn1_checked_asn1_encode_len_checked_typed n = ResultResult.result_err
        msg) /\
     ((0 <= n /\ n <= 2147483647) ->
       exists b, asn1_checked_asn1_encode_len_checked_typed n = ResultResult.result_ok b /\
            aU8VecLenTyped b = x690LenSizeSpec n)) /\
    -- 2. asn1-encode-tlv-hdr-checked
    (((tagByte < 0 \/ tagByte > 255 \/ tagByte % 32 = 31 \/
       Not (x690UniversalPcOkSpec (tagByte / 64) (tagByte % 32) (decide ((tagByte / 32) % 2 = 1))) \/
       contentLen < 0 \/ contentLen > 2147483647) ->
       exists msg, asn1_checked_asn1_encode_tlv_hdr_checked_typed tagByte contentLen = ResultResult.result_err msg) /\
     ((0 <= tagByte /\ tagByte <= 255 /\ tagByte % 32 < 31 /\
       x690UniversalPcOkSpec (tagByte / 64) (tagByte % 32) (decide ((tagByte / 32) % 2 = 1)) /\
       0 <= contentLen /\ contentLen <= 2147483647) ->
       exists b, asn1_checked_asn1_encode_tlv_hdr_checked_typed tagByte contentLen = ResultResult.result_ok b /\
            aU8VecLenTyped b = 1 + x690LenSizeSpec contentLen)) /\
    -- 3. asn1-encode-bool-checked
    (exists b, asn1_checked_asn1_encode_bool_checked_typed vb = ResultResult.result_ok b /\
          aU8VecLenTyped b = 3 /\ asn1_checked_asn1_valid_p_typed b 0 3 1 1 true = true) /\
    -- 4. asn1-encode-null-checked
    (exists b, asn1_checked_asn1_encode_null_checked_typed = ResultResult.result_ok b /\
          aU8VecLenTyped b = 2 /\ asn1_checked_asn1_valid_p_typed b 0 2 1 1 true = true) /\
    -- 5. asn1-encode-i64-checked
    ((-(9223372036854775808 : Int) <= v /\ v <= 9223372036854775807) ->
      exists b, asn1_checked_asn1_encode_i64_checked_typed v = ResultResult.result_ok b /\
           aU8VecLenTyped b = asn1_checked_asn1_i64_wire_size_typed v /\
           asn1_checked_asn1_valid_p_typed b 0 (asn1_checked_asn1_i64_wire_size_typed v) 1 1 true = true /\
           decodeTwosComp (bufSlice b 2 (asn1_checked_asn1_i64_content_len_typed v).toNat) = v) := by
  refine (.intro (.intro ?_ ?_) (.intro (.intro ?_ ?_) (.intro ?_ (.intro ?_ ?_))))
  . intro hbad; unfold asn1_checked_asn1_encode_len_checked_typed; dsimp only; rw [asn1_len_size_exact]
    have h0 : x690LenSizeSpec n = 0 := by unfold x690LenSizeSpec; simp [hbad]
    simp only [h0, show (decide ((0 : Int) < 1) || decide ((0 : Int) > 5)) = true by decide, reduceDIte]
    exact (.intro _ rfl)
  . intro (.intro hn0 hn1); unfold asn1_checked_asn1_encode_len_checked_typed; dsimp only; rw [asn1_len_size_exact]
    have hrng : 1 <= x690LenSizeSpec n /\ x690LenSizeSpec n <= 5 := by
      unfold x690LenSizeSpec; repeat (first | split | omega)
    simp only [show (decide (x690LenSizeSpec n < 1) || decide (x690LenSizeSpec n > 5)) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, reduceDIte]
    have hm := alien_u8Len_make (x690LenSizeSpec n) 0 (by omega)
    have hc := encode_len_core (aU8VecMakeTyped (x690LenSizeSpec n) 0) 0 n hn0 hn1 (by omega) (by rw [hm]; omega)
    exact (.intro _ (.intro rfl (hc.1.trans hm)))
  . intro hbad; unfold asn1_checked_asn1_encode_tlv_hdr_checked_typed; dsimp only
    rw [asn1_len_size_exact, alien_fdiv_pos_eq tagByte 64 (by omega), alien_fdiv_pos_eq tagByte 32 (by omega),
        alien_fmod_pos_eq tagByte 32 (by omega), alien_fmod_pos_eq (tagByte / 32) 2 (by omega)]
    by_cases h1 : tagByte < 0 \/ tagByte > 255 \/ tagByte % 32 = 31
    . rcases h1 with h | h | h
      . simp only [h, reduceDIte]; exact (.intro _ rfl)
      . by_cases ha : tagByte < 0
        . simp only [ha, reduceDIte]; exact (.intro _ rfl)
        . simp only [ha, h, reduceDIte]; exact (.intro _ rfl)
      . by_cases ha : tagByte < 0
        . simp only [ha, reduceDIte]; exact (.intro _ rfl)
        . by_cases hb : tagByte > 255
          . simp only [ha, hb, reduceDIte]; exact (.intro _ rfl)
          . simp only [ha, hb, h, reduceDIte]; exact (.intro _ rfl)
    . simp only [show Not (tagByte < 0) by omega, show Not (tagByte > 255) by omega, show Not (tagByte % 32 =
          31) by omega, reduceDIte]
      by_cases hpc : asn1_checked_asn1_universal_pc_ok_p_typed (tagByte / 64) (tagByte %
          32) (decide ((tagByte / 32) % 2 = 1)) = true
      . have hpc' := (asn1_universal_pc_ok_exact _ _ _).1 hpc
        have hcl : contentLen < 0 \/ contentLen > 2147483647 := by
          rcases hbad with h | h | h | h | h | h
          . omega
          . omega
          . omega
          . exact False.elim (h hpc')
          . exact Or.inl h
          . exact Or.inr h
        have h0 : x690LenSizeSpec contentLen = 0 := by unfold x690LenSizeSpec; simp [hcl]
        simp only [hpc, h0, Bool.not_true, Bool.false_eq_true, show (0 : Int) < 1 by decide, reduceDIte]
        exact (.intro _ rfl)
      . simp only [Bool.eq_false_iff.2 hpc, Bool.not_false, reduceDIte]; exact (.intro _ rfl)
  . intro (.intro ht0 (.intro ht1 (.intro hsh (.intro hpc (.intro hn0 hn1)))))
    unfold asn1_checked_asn1_encode_tlv_hdr_checked_typed; dsimp only
    rw [asn1_len_size_exact, alien_fdiv_pos_eq tagByte 64 (by omega), alien_fdiv_pos_eq tagByte 32 (by omega),
        alien_fmod_pos_eq tagByte 32 (by omega), alien_fmod_pos_eq (tagByte / 32) 2 (by omega)]
    have hpc_b := (asn1_universal_pc_ok_exact _ _ _).2 hpc
    have hrng : 1 <= x690LenSizeSpec contentLen /\ x690LenSizeSpec contentLen <= 5 := by
      unfold x690LenSizeSpec; repeat (first | split | omega)
    simp only [show Not (tagByte < 0) by omega, show Not (tagByte > 255) by omega, show Not (tagByte % 32 =
        31) by omega,
               hpc_b, show Not (x690LenSizeSpec contentLen < 1) by omega,
               show decide (x690LenSizeSpec contentLen > 5) = false by simp only [decide_eq_false_iff_not]; omega,
               Bool.not_true, Bool.false_eq_true, reduceDIte]
    have hm := alien_u8Len_make (1 + x690LenSizeSpec contentLen) 0 (by omega)
    have hsp : asn1_checked_check_span_typed (aU8VecLenTyped (aU8VecMakeTyped (1 + x690LenSizeSpec contentLen) 0)) 0
        (1 + x690LenSizeSpec contentLen) = true :=
      (check_span_iff _ _ _).2 (.intro (by rw [hm]; omega) (.intro (by omega) (.intro (by rw [hm]; omega) (.intro
          (by omega) (by rw [hm]; omega)))))
    have hlen : aU8VecLenTyped (asn1_checked_asn1_encode_tlv_hdr_typed (aU8VecMakeTyped (1 + x690LenSizeSpec contentLen)
        0) 0 tagByte contentLen) =
        1 + x690LenSizeSpec contentLen := by
      unfold asn1_checked_asn1_encode_tlv_hdr_typed; dsimp only
      rw [asn1_len_size_exact, alien_fdiv_pos_eq tagByte 64 (by omega), alien_fdiv_pos_eq tagByte 32 (by omega),
          alien_fmod_pos_eq tagByte 32 (by omega), alien_fmod_pos_eq (tagByte / 32) 2 (by omega)]
      simp only [show Not (tagByte < 0) by omega, show Not (tagByte > 255) by omega, show Not (tagByte % 32 =
          31) by omega,
                 hpc_b, show Not (x690LenSizeSpec contentLen = 0) by omega, hsp, Bool.not_true, Bool.false_eq_true,
                     reduceDIte]
      rw [put_u8_eq _ 0 tagByte (by omega) (by rw [hm]; omega) ht0 ht1]
      have hc := encode_len_core (aU8VecSetTyped (aU8VecMakeTyped (1 + x690LenSizeSpec contentLen) 0) 0 tagByte) 1
          contentLen hn0 hn1 (by omega)
        (by rw [alien_u8Len_set, hm]; omega)
      rw [show (0 : Int) + 1 = 1 by decide, hc.1, alien_u8Len_set, hm]
    exact (.intro _ (.intro rfl hlen))
  . unfold asn1_checked_asn1_encode_bool_checked_typed; have hm := alien_u8Len_make 3 0 (by omega)
    have hr := asn1_encode_bool_roundtrip (aU8VecMakeTyped 3 0) 0 vb (by omega) (by rw [hm]; omega)
    exact (.intro _ (.intro rfl (.intro (hr.1.trans hm) hr.2.2.2.2.2.2)))
  . unfold asn1_checked_asn1_encode_null_checked_typed; have hm := alien_u8Len_make 2 0 (by omega)
    have hr := asn1_encode_null_roundtrip (aU8VecMakeTyped 2 0) 0 (by omega) (by rw [hm]; omega)
    exact (.intro _ (.intro rfl (.intro (hr.1.trans hm) hr.2.2.2.2.2)))
  . intro (.intro hvlo hvhi); unfold asn1_checked_asn1_encode_i64_checked_typed; dsimp only
    have hk := asn1_i64_content_len_and_wire_size_exact v hvlo hvhi; dsimp only at hk; rw [hk.2.2.1]
    simp only [show (decide (2 + asn1_checked_asn1_i64_content_len_typed v < 3) ||
                     decide (2 + asn1_checked_asn1_i64_content_len_typed v > 10)) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, reduceDIte]
    have hm := alien_u8Len_make (2 + asn1_checked_asn1_i64_content_len_typed v) 0 (by omega)
    have hr := asn1_encode_i64_roundtrip (aU8VecMakeTyped (2 + asn1_checked_asn1_i64_content_len_typed v) 0) 0 v
      hvlo hvhi (by omega) (by rw [hm, hk.2.2.1]; omega)
    dsimp only at hr; exact (.intro _ (.intro rfl (.intro (hr.1.trans hm) (.intro hr.2.2.2.2.2.1 hr.2.2.2.2.2.2))))

/-! ## Section 6b: 61-bit `aRet61` Guarded-to-Typed Correspondence (`asn1_encode_i64` / `asn1_encode_i64_checked`) -/

private theorem aIn61_int_true {x : Int} (hlo : -(1152921504606846976 : Int) <= x) (hhi : x <= 1152921504606846975) :
    aIn61 (AVal.int x) = true := by
  simp only [aIn61, decide_eq_true_eq]; exact (.intro hlo hhi)

private theorem truth_of_aBool (b : Bool) : aTruth (aBool b) = b := by
  cases b <;> rfl

private theorem check_span_guarded_eq (n pos k : Int) (hn0 : -(1152921504606846976 : Int) <= n) (hn1 : n <=
    1152921504606846975) (hp0 : -(1152921504606846976 : Int) <= pos) (hp1 : pos <= 1152921504606846975) (hk0 :
    -(1152921504606846976 : Int) <= k) (hk1 : k <= 1152921504606846975) : aTruth (asn1_checked_check_span (AVal.int n)
    (AVal.int pos) (AVal.int k)) = asn1_checked_check_span_typed n pos k := by
  unfold asn1_checked_check_span asn1_checked_check_span_typed
  simp only [aIn61_int_true hn0 hn1, aIn61_int_true hp0 hp1, aIn61_int_true hk0 hk1,
             aGuard, aGe, aLe, aSub, truth_of_aBool, reduceIte]
  by_cases h1 : n >= 0
  . simp only [h1, decide_true, reduceIte, Bool.true_and]; by_cases h2 : pos >= 0
    . simp only [h2, decide_true, reduceIte, Bool.true_and]; by_cases h3 : pos <= n
      . simp only [h3, decide_true, reduceIte, Bool.true_and]; by_cases h4 : k >= 0
        . simp only [h4, decide_true, reduceIte, Bool.true_and, truth_of_aBool]
        . simp only [show decide (k >= 0) = false from decide_eq_false h4, Bool.false_eq_true, reduceIte,
              Bool.false_and, aTruth]
      . simp only [show decide (pos <= n) = false from decide_eq_false h3, Bool.false_eq_true, reduceIte,
            Bool.false_and, aTruth]
    . simp only [show decide (pos >= 0) = false from decide_eq_false h2, Bool.false_eq_true, reduceIte, Bool.false_and,
          aTruth]
  . simp only [show decide (n >= 0) = false from decide_eq_false h1, Bool.false_eq_true, reduceIte, Bool.false_and,
        aTruth]

private theorem put_u8_guarded_eq [AValModel] (out : List Int) (wp b : Int) (hwp0 : -(1152921504606846976 : Int) <= wp)
    (hwp1 : wp <= 1152921504606846975) (hb0 : -(1152921504606846976 : Int) <= b) (hb1 : b <= 1152921504606846975) :
    asn1_checked_put_u8 (AVal.u8vec out) (AVal.int wp) (AVal.int b) = AVal.u8vec (asn1_checked_put_u8_typed out wp b)
    := by
  unfold asn1_checked_put_u8 asn1_checked_put_u8_typed
  simp only [aIsU8Vec, aGuardTy, aIn61_int_true hwp0 hwp1, aIn61_int_true hb0 hb1,
             aGuard, aGe, aLt, aLe, aU8VecLen, aU8VecLenTyped, Int.ofNat_eq_natCast, truth_of_aBool, reduceIte]
  by_cases h1 : wp >= 0
  . by_cases h2 : wp < (out.length : Int)
    . by_cases h3 : b >= 0
      . by_cases h4 : b <= 255
        . simp only [h1, h2, h3, h4, decide_true, decide_false, Bool.and_self, reduceIte, reduceDIte,
                     aU8VecSet, aU8VecSetTyped, Int.ofNat_eq_natCast, truth_of_aBool,
                     show Not (wp < 0) by omega,
                     show decide (wp < 0) = false by simp only [decide_eq_false_iff_not]; omega,
                     show decide (wp >= (out.length : Int)) = false by simp only [decide_eq_false_iff_not]; omega,
                     show decide (b < 0) = false by simp only [decide_eq_false_iff_not]; omega,
                     show decide (b > 255) = false by simp only [decide_eq_false_iff_not]; omega,
                     Bool.false_or, Bool.false_eq_true, aIsU8Vec]
        . simp only [h1, h2, h3, show decide (b <= 255) = false from decide_eq_false h4,
                     decide_true, Bool.and_false, Bool.false_eq_true, reduceIte, reduceDIte, truth_of_aBool, aIsU8Vec]
      . simp only [h1, h2, show decide (b >= 0) = false from decide_eq_false h3,
                   decide_true, Bool.and_false, Bool.false_and, Bool.false_eq_true, reduceIte, reduceDIte, aTruth,
                       aIsU8Vec]
    . simp only [h1, h2, decide_true, decide_false, Bool.true_and, Bool.false_and, Bool.false_eq_true, reduceIte,
          reduceDIte, aTruth, aIsU8Vec]
  . simp only [show decide (wp >= 0) = false from decide_eq_false h1,
               Bool.false_and, Bool.false_eq_true, reduceIte, reduceDIte, aTruth, aIsU8Vec]

private theorem i64_content_len_guarded_eq (v : Int) (hvlo : -(1152921504606846976 : Int) <= v) (hvhi : v <=
    1152921504606846975) : asn1_checked_asn1_i64_content_len (AVal.int v) = AVal.int
    (asn1_checked_asn1_i64_content_len_typed v) := by
  unfold asn1_checked_asn1_i64_content_len asn1_checked_asn1_i64_content_len_typed
  simp only [aIn61_int_true hvlo hvhi, aGuard, aGe, aLe, truth_of_aBool, reduceIte]
  have h1 := aIn61_int_true (x := 1) (by omega) (by omega); have h2 := aIn61_int_true (x := 2) (by omega) (by omega)
  have h3 := aIn61_int_true (x := 3) (by omega) (by omega); have h4 := aIn61_int_true (x := 4) (by omega) (by omega)
  have h5 := aIn61_int_true (x := 5) (by omega) (by omega); have h6 := aIn61_int_true (x := 6) (by omega) (by omega)
  have h7 := aIn61_int_true (x := 7) (by omega) (by omega); have h8 := aIn61_int_true (x := 8) (by omega) (by omega)
  by_cases c1 : -128 <= v /\ v <= 127
  . simp only [show v >= -128 by omega, show v <= 127 by omega, decide_true, Bool.and_self, reduceIte, reduceDIte,
        truth_of_aBool, aRet61, h1]
  . have hc1 : aTruth (if decide (v >= -128) = true then aBool (decide (v <= 127)) else AVal.nil) = false := by
      by_cases h : v >= -128
      . simp only [h, decide_true, reduceIte, truth_of_aBool, decide_eq_false_iff_not]; omega
      . simp only [show decide (v >= -128) = false from decide_eq_false h, Bool.false_eq_true, reduceIte, aTruth]
    simp only [hc1, show (decide (v >= -128) && decide (v <= 127)) =
        false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, reduceIte,
        reduceDIte]
    by_cases c2 : -32768 <= v /\ v <= 32767
    . simp only [show v >= -32768 by omega, show v <= 32767 by omega, decide_true, Bool.and_self, reduceIte, reduceDIte,
          truth_of_aBool, aRet61, h2]
    . have hc2 : aTruth (if decide (v >= -32768) = true then aBool (decide (v <= 32767)) else AVal.nil) = false := by
        by_cases h : v >= -32768
        . simp only [h, decide_true, reduceIte, truth_of_aBool, decide_eq_false_iff_not]; omega
        . simp only [show decide (v >= -32768) = false from decide_eq_false h, Bool.false_eq_true, reduceIte, aTruth]
      simp only [hc2, show (decide (v >= -32768) && decide (v <= 32767)) =
          false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, reduceIte,
          reduceDIte]
      by_cases c3 : -8388608 <= v /\ v <= 8388607
      . simp only [show v >= -8388608 by omega, show v <= 8388607 by omega, decide_true, Bool.and_self, reduceIte,
            reduceDIte, truth_of_aBool, aRet61, h3]
      . have hc3 : aTruth (if decide (v >= -8388608) = true then aBool (decide (v <= 8388607)) else
            AVal.nil) = false := by
          by_cases h : v >= -8388608
          . simp only [h, decide_true, reduceIte, truth_of_aBool, decide_eq_false_iff_not]; omega
          . simp only [show decide (v >= -8388608) = false from decide_eq_false h, Bool.false_eq_true, reduceIte,
                aTruth]
        simp only [hc3, show (decide (v >= -8388608) && decide (v <= 8388607)) =
            false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, reduceIte,
            reduceDIte]
        by_cases c4 : -2147483648 <= v /\ v <= 2147483647
        . simp only [show v >= -2147483648 by omega, show v <= 2147483647 by omega, decide_true, Bool.and_self,
              reduceIte, reduceDIte, truth_of_aBool, aRet61, h4]
        . have hc4 : aTruth (if decide (v >= -2147483648) = true then aBool (decide (v <= 2147483647)) else
              AVal.nil) = false := by
            by_cases h : v >= -2147483648
            . simp only [h, decide_true, reduceIte, truth_of_aBool, decide_eq_false_iff_not]; omega
            . simp only [show decide (v >= -2147483648) = false from decide_eq_false h, Bool.false_eq_true, reduceIte,
                  aTruth]
          simp only [hc4, show (decide (v >= -2147483648) && decide (v <= 2147483647)) =
              false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, reduceIte,
              reduceDIte]
          by_cases c5 : -549755813888 <= v /\ v <= 549755813887
          . simp only [show v >= -549755813888 by omega, show v <= 549755813887 by omega, decide_true, Bool.and_self,
                reduceIte, reduceDIte, truth_of_aBool, aRet61, h5]
          . have hc5 : aTruth (if decide (v >= -549755813888) = true then aBool (decide (v <= 549755813887)) else
                AVal.nil) = false := by
              by_cases h : v >= -549755813888
              . simp only [h, decide_true, reduceIte, truth_of_aBool, decide_eq_false_iff_not]; omega
              . simp only [show decide (v >= -549755813888) = false from decide_eq_false h, Bool.false_eq_true,
                    reduceIte, aTruth]
            simp only [hc5, show (decide (v >= -549755813888) && decide (v <= 549755813887)) =
                false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true,
                reduceIte, reduceDIte]
            by_cases c6 : -140737488355328 <= v /\ v <= 140737488355327
            . simp only [show v >= -140737488355328 by omega, show v <= 140737488355327 by omega, decide_true,
                  Bool.and_self, reduceIte, reduceDIte, truth_of_aBool, aRet61, h6]
            . have hc6 : aTruth (if decide (v >= -140737488355328) = true then aBool (decide (v <= 140737488355327))
                  else AVal.nil) = false := by
                by_cases h : v >= -140737488355328
                . simp only [h, decide_true, reduceIte, truth_of_aBool, decide_eq_false_iff_not]; omega
                . simp only [show decide (v >= -140737488355328) = false from decide_eq_false h, Bool.false_eq_true,
                      reduceIte, aTruth]
              simp only [hc6, show (decide (v >= -140737488355328) && decide (v <= 140737488355327)) =
                  false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true,
                  reduceIte, reduceDIte]
              by_cases c7 : -36028797018963968 <= v /\ v <= 36028797018963967
              . simp only [show v >= -36028797018963968 by omega, show v <= 36028797018963967 by omega, decide_true,
                    Bool.and_self, reduceIte, reduceDIte, truth_of_aBool, aRet61, h7]
              . have hc7 : aTruth (if decide (v >= -36028797018963968) = true then aBool
                    (decide (v <= 36028797018963967)) else AVal.nil) = false := by
                  by_cases h : v >= -36028797018963968
                  . simp only [h, decide_true, reduceIte, truth_of_aBool, decide_eq_false_iff_not]; omega
                  . simp only [show decide (v >= -36028797018963968) = false from decide_eq_false h, Bool.false_eq_true,
                        reduceIte, aTruth]
                simp only [hc7, show (decide (v >= -36028797018963968) && decide (v <= 36028797018963967)) =
                    false by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true,
                    reduceIte, reduceDIte, aRet61, h8]

private theorem i64_wire_size_guarded_eq (v : Int) (hvlo : -(1152921504606846976 : Int) <= v) (hvhi : v <=
    1152921504606846975) : asn1_checked_asn1_i64_wire_size (AVal.int v) = AVal.int
    (asn1_checked_asn1_i64_wire_size_typed v) := by
  have hk := asn1_i64_content_len_and_wire_size_exact v (by omega) (by omega); dsimp only at hk
  unfold asn1_checked_asn1_i64_wire_size asn1_checked_asn1_i64_wire_size_typed
  rw [i64_content_len_guarded_eq v hvlo hvhi]; simp only [aIn61_int_true hvlo hvhi, aGuard, aAdd, aRet61,
             aIn61_int_true (x := 2 + asn1_checked_asn1_i64_content_len_typed v) (by omega) (by omega), reduceIte]

private theorem write_i64_be_loop_guarded_eq [AValModel] (k : Nat) : forall (fuel : Nat) (out : List Int) (wp m : Int)
    (neg : Bool), k + 1 <= fuel -> (k : Int) <= 8 -> 0 <= wp -> wp + (k : Int) <= 1152921504606846975 -> 0 <= m -> m <=
    1152921504606846975 -> asn1_checked_write_i64_be_loop fuel (AVal.u8vec out) (AVal.int wp) (AVal.int m) (aBool neg)
    (AVal.int (k : Int)) = AVal.u8vec (asn1_checked_write_i64_be_loop_typed out wp m neg (k : Int) (by omega)) := by
  induction k with
  | zero =>
    intro fuel out wp m neg hfuel _ hwp0 hwp1 hm0 hm1; cases fuel with
    | zero => omega
    | succ fuel' =>
      unfold asn1_checked_write_i64_be_loop; rw [asn1_checked_write_i64_be_loop_typed]
      simp only [aIsU8Vec, aGuardTy, aIn61_int_true (by omega : -(1152921504606846976 : Int) <= wp) (by omega),
                 aIn61_int_true (by omega : -(1152921504606846976 : Int) <= m) hm1,
                 aIn61_int_true (by omega : -(1152921504606846976 : Int) <= ((0 : Nat) : Int)) (by omega),
                 aGuard, aLe, truth_of_aBool, show ((0 : Nat) : Int) <= 0 by omega, decide_true, reduceIte, reduceDIte]
  | succ k ih =>
    intro fuel out wp m neg hfuel hk8 hwp0 hwp1 hm0 hm1; cases fuel with
    | zero => omega
    | succ fuel' =>
      unfold asn1_checked_write_i64_be_loop; rw [asn1_checked_write_i64_be_loop_typed]
      have hpos : Not (((k + 1 : Nat) : Int) <= 0) := by omega
      have hksub : ((k + 1 : Nat) : Int) - 1 = (k : Int) := by omega
      have hfm : Int.fmod m 256 = m % 256 := alien_fmod_pos_eq m 256 (by omega)
      have hfd : Int.fdiv m 256 = m / 256 := alien_fdiv_pos_eq m 256 (by omega)
      have hb_rng : 0 <= (if _h : neg = true then 255 - m % 256 else m % 256) /\
                    (if _h : neg = true then 255 - m % 256 else m % 256) <= 255 := by
        cases neg <;> simp <;> omega
      simp only [aIsU8Vec, aGuardTy, aIn61_int_true (by omega : -(1152921504606846976 : Int) <= wp) (by omega),
        aIn61_int_true (by omega : -(1152921504606846976 : Int) <= m) hm1, aIn61_int_true (by omega :
        -(1152921504606846976 : Int) <= ((k + 1 : Nat) : Int)) (by omega), aGuard, aLe, aMod, aDiv, aAdd, aSub,
        truth_of_aBool, decide_false, show decide (((k + 1 : Nat) : Int) <= 0) = false from decide_eq_false hpos, show
        ((256 : Int) == 0) = false by decide, hpos, hksub, hfm, hfd, Bool.false_eq_true, reduceIte, reduceDIte]
      have hbyte_eq : (if neg = true then AVal.int (255 - m % 256) else AVal.int (m % 256)) =
          AVal.int (if _h : neg = true then 255 - m % 256 else m % 256) := by
        cases neg <;> rfl
      rw [hbyte_eq, put_u8_guarded_eq out (wp + (k : Int)) _ (by omega) (by omega) (by omega) (by omega),
          ih fuel' _ wp (m / 256) neg (by omega) (by omega) hwp0 (by omega) (by omega) (by omega)]
      simp only [aIsU8Vec, reduceIte]

theorem asn1_encode_i64_guarded_61_correspondence [AValModel] (fuel : Nat) (out : List Int) (wp v : Int) (hfuel : 9 <=
    fuel) (hvlo : -(1152921504606846976 : Int) <= v) (hvhi : v <= 1152921504606846975) (hlen61 : aU8VecLenTyped out <=
    1152921504606846975) (hwp0 : 0 <= wp) (hfit : wp + asn1_checked_asn1_i64_wire_size_typed v <= aU8VecLenTyped out) :
    asn1_checked_asn1_encode_i64 fuel (AVal.u8vec out) (AVal.int wp) (AVal.int v) = AVal.u8vec
    (asn1_checked_asn1_encode_i64_typed out wp v) /\ Ne (asn1_checked_asn1_encode_i64 fuel (AVal.u8vec out) (AVal.int
    wp) (AVal.int v)) (AVal.err "i64-range") /\ let k := asn1_checked_asn1_i64_content_len_typed v;
    let w := asn1_checked_asn1_encode_i64_typed out wp v; asn1_checked_asn1_valid_p_typed w wp (2 + k) 1 1 true = true
    /\ decodeTwosComp (bufSlice w (wp + 2) k.toNat) = v := by
  have hrt := asn1_encode_i64_roundtrip out wp v (by omega) (by omega) hwp0 hfit
  have hk := asn1_i64_content_len_and_wire_size_exact v (by omega) (by omega); dsimp only at hrt hk |-
  have hln := alien_u8Len_nonneg out
  have hlen_eq : (out.length : Int) = aU8VecLenTyped out := (Int.ofNat_eq_natCast _).symm
  have hsp_t : asn1_checked_check_span_typed (aU8VecLenTyped out) wp (2 + asn1_checked_asn1_i64_content_len_typed
      v) = true :=
    (check_span_iff _ _ _).2 (.intro hln (.intro hwp0 (.intro (by omega) (.intro (by omega) (by omega)))))
  have hcorr : asn1_checked_asn1_encode_i64 fuel (AVal.u8vec out) (AVal.int wp) (AVal.int v) =
      AVal.u8vec (asn1_checked_asn1_encode_i64_typed out wp v) := by
    unfold asn1_checked_asn1_encode_i64 asn1_checked_asn1_encode_i64_typed; rw [i64_content_len_guarded_eq v hvlo hvhi]
    simp only [aIsU8Vec, aGuardTy, aIn61_int_true (by omega : -(1152921504606846976 : Int) <= wp) (by omega),
      aIn61_int_true hvlo hvhi, aGuard, aLt, aGt, aAdd, aSub, aU8VecLen, aNot, truth_of_aBool, decide_false, show decide
      (asn1_checked_asn1_i64_content_len_typed v < 1) = false by simp only [decide_eq_false_iff_not]; omega, show decide
      (asn1_checked_asn1_i64_content_len_typed v > 8) = false by simp only [decide_eq_false_iff_not]; omega, show Not
      (asn1_checked_asn1_i64_content_len_typed v < 1) by omega, show Not (asn1_checked_asn1_i64_content_len_typed v > 8)
      by omega, Bool.false_eq_true, reduceIte, reduceDIte]
    rw [hlen_eq, check_span_guarded_eq (aU8VecLenTyped out) wp (2 + asn1_checked_asn1_i64_content_len_typed v)
          (by omega) hlen61 (by omega) (by omega) (by omega) (by omega)]
    simp only [hsp_t, Bool.not_true, Bool.false_eq_true, reduceIte, reduceDIte]
    rw [put_u8_guarded_eq out wp 2 (by omega) (by omega) (by omega) (by omega),
        put_u8_guarded_eq _ (wp + 1) (asn1_checked_asn1_i64_content_len_typed v) (by omega) (by omega) (by omega)
            (by omega)]
    have hm_eq : (if decide (v < 0) = true then AVal.int (-1 - v) else AVal.int v) =
        AVal.int (if _h : decide (v < 0) = true then -1 - v else v) := by
      by_cases hv : v < 0 <;> simp [hv]
    have hm_rng : 0 <= (if _h : decide (v < 0) = true then -1 - v else v) /\
                  (if _h : decide (v < 0) = true then -1 - v else v) <= 1152921504606846975 := by
      by_cases hv : v < 0 <;> simp [hv] <;> omega
    have hkn : ((asn1_checked_asn1_i64_content_len_typed v).toNat :
        Int) = asn1_checked_asn1_i64_content_len_typed v := by omega
    rw [hm_eq]; have hloop := write_i64_be_loop_guarded_eq (asn1_checked_asn1_i64_content_len_typed v).toNat fuel
      (asn1_checked_put_u8_typed (asn1_checked_put_u8_typed out wp 2) (wp + 1) (asn1_checked_asn1_i64_content_len_typed
          v))
      (wp + 2) (if _h : decide (v < 0) = true then -1 - v else v) (decide (v < 0))
      (by omega) (by omega) (by omega) (by omega) hm_rng.1 hm_rng.2
    simp only [hkn] at hloop; rw [hloop]; simp only [aIsU8Vec, reduceIte]
  refine (.intro hcorr (.intro ?_ (.intro hrt.2.2.2.2.2.1 hrt.2.2.2.2.2.2))); rw [hcorr]; intro h; cases h

theorem asn1_encode_i64_checked_guarded_61_correspondence [AValModel] (fuel : Nat) (v : Int) (hfuel : 9 <= fuel) (hvlo :
    -(1152921504606846976 : Int) <= v) (hvhi : v <= 1152921504606846975) : exists b,
    asn1_checked_asn1_encode_i64_checked_typed v = ResultResult.result_ok b /\ asn1_checked_asn1_encode_i64_checked fuel
    (AVal.int v) = AVal.vec [AVal.err "__data_13:result/result:result/ok", AVal.u8vec b] /\ Ne
    (asn1_checked_asn1_encode_i64_checked fuel (AVal.int v)) (AVal.err "i64-range") /\ aU8VecLenTyped b =
    asn1_checked_asn1_i64_wire_size_typed v /\ asn1_checked_asn1_valid_p_typed b 0
    (asn1_checked_asn1_i64_wire_size_typed v) 1 1 true = true /\ decodeTwosComp (bufSlice b 2
    (asn1_checked_asn1_i64_content_len_typed v).toNat) = v := by
  have hck := (asn1_encode_checked_sound 0 0 0 v false).2.2.2.2 (.intro (by omega) (by omega))
  have (.intro b (.intro hok_t (.intro hblen (.intro hbval hbdec)))) := hck
  have hk := asn1_i64_content_len_and_wire_size_exact v (by omega) (by omega); dsimp only at hk
  have hsz : 3 <= asn1_checked_asn1_i64_wire_size_typed v /\ asn1_checked_asn1_i64_wire_size_typed v <= 10 := by omega
  have hb_eq : b = asn1_checked_asn1_encode_i64_typed
      (aU8VecMakeTyped (asn1_checked_asn1_i64_wire_size_typed v) 0) 0 v := by
    unfold asn1_checked_asn1_encode_i64_checked_typed at hok_t; dsimp only at hok_t
    simp only [show (decide (asn1_checked_asn1_i64_wire_size_typed v < 3) ||
                     decide (asn1_checked_asn1_i64_wire_size_typed v > 10)) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, reduceDIte, ResultResult.result_ok.injEq] at hok_t
    exact hok_t.symm
  have hm_len : aU8VecLenTyped (aU8VecMakeTyped (asn1_checked_asn1_i64_wire_size_typed v) 0) =
      asn1_checked_asn1_i64_wire_size_typed v := alien_u8Len_make _ 0 (by omega)
  have hmk_eq : aU8VecMake (AVal.int (asn1_checked_asn1_i64_wire_size_typed v)) (AVal.int 0) =
      AVal.u8vec (aU8VecMakeTyped (asn1_checked_asn1_i64_wire_size_typed v) 0) := by
    unfold aU8VecMake aU8VecMakeTyped
    simp only [show Not (asn1_checked_asn1_i64_wire_size_typed v < 0) by omega, reduceIte]
  have hcorr_inner := (asn1_encode_i64_guarded_61_correspondence fuel
    (aU8VecMakeTyped (asn1_checked_asn1_i64_wire_size_typed v) 0) 0 v hfuel hvlo hvhi
    (by rw [hm_len]; omega) (by omega) (by rw [hm_len]; omega)).1
  have hcorr : asn1_checked_asn1_encode_i64_checked fuel (AVal.int v) =
      AVal.vec [AVal.err "__data_13:result/result:result/ok", AVal.u8vec b] := by
    unfold asn1_checked_asn1_encode_i64_checked; rw [i64_wire_size_guarded_eq v hvlo hvhi]
    simp only [aIn61_int_true hvlo hvhi, aGuard, aLt, aGt, truth_of_aBool,
               show decide (asn1_checked_asn1_i64_wire_size_typed v < 3) = false by
                 simp only [decide_eq_false_iff_not]; omega,
               show decide (asn1_checked_asn1_i64_wire_size_typed v > 10) = false by
                 simp only [decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, reduceIte]
    rw [hmk_eq, hcorr_inner, <- hb_eq]; have hdt : aIsDataTagStr "__data_13:result/result:result/ok" = true := by decide
    simp only [aGuardTy, aIsDataTag, hdt, decide_true, Bool.true_or, reduceIte]
  refine (.intro b (.intro hok_t (.intro hcorr (.intro ?_ (.intro hblen (.intro hbval hbdec))))))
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
