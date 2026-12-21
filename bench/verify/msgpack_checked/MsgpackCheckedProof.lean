-- @alien-proof: extracted
/-
  MsgpackCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/msgpack_checked.aln` (MessagePack binary framing across all 256
  format bytes 0x00..0xff, strict RFC 3629 UTF-8 span validation, canonical minimal-encoding
  enforcement, IEEE-754 NaN filtering, iterative O(1)-stack zero-alloc validation with
  cleanliness preservation, and 11 canonical checked encoders), extracted mechanically into
  `MsgpackCheckedExtracted.lean`.
  All specifications (`Rfc3629Step`, `Rfc3629Valid`, `Ieee754F32NaN`, `Ieee754F64NaN`,
  canonical intervals, and big-endian decoders) are written directly from the MessagePack
  specification, RFC 3629, and IEEE 754 with zero circularity.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import MsgpackCheckedExtracted

namespace MsgpackCheckedProof
open AlienPrelude MsgpackCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Shared Byte-Buffer, Stack & Big-Endian Helpers -/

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

private theorem i64Ref_make (n v i : Int) (hn : 0 ≤ n) (hi0 : 0 ≤ i) (hi1 : i < n) :
    aI64VecRefTyped (aI64VecMakeTyped n v) i = v := by
  unfold aI64VecRefTyped aI64VecMakeTyped
  have hlt : i.toNat < n.toNat := by omega
  simp only [show ¬ (n < 0) by omega, show ¬ (i < 0) by omega, ↓reduceIte,
             List.getElem?_replicate, hlt, ↓reduceIte, Option.getD_some]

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

private theorem check_span_iff (blen pos n : Int) :
    msgpack_checked_check_span_typed blen pos n = true ↔
      0 ≤ blen ∧ 0 ≤ pos ∧ pos ≤ blen ∧ 0 ≤ n ∧ n ≤ blen - pos := by
  unfold msgpack_checked_check_span_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  constructor <;> intro h <;> omega

private theorem get_u8_eq (xs : List Int) (i : Int) (h0 : 0 ≤ i) (h1 : i < aU8VecLenTyped xs) :
    msgpack_checked_get_u8_typed xs i = aU8VecRefTyped xs i := by
  unfold msgpack_checked_get_u8_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem get_u8_bounds (xs : List Int) (i : Int) :
    0 ≤ msgpack_checked_get_u8_typed xs i ∧ msgpack_checked_get_u8_typed xs i ≤ 255 := by
  unfold msgpack_checked_get_u8_typed; split
  · exact u8Ref_bounds xs i
  · omega

private theorem put_u8_eq (xs : List Int) (wp b : Int) (h0 : 0 ≤ wp)
    (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    msgpack_checked_put_u8_typed xs wp b = aU8VecSetTyped xs wp b := by
  unfold msgpack_checked_put_u8_typed
  simp only [show ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped xs))) && (decide (b ≥ 0))) &&
                   (decide (b ≤ 255))) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
             ↓reduceDIte]

private theorem put_u8_len (xs : List Int) (wp b : Int) :
    aU8VecLenTyped (msgpack_checked_put_u8_typed xs wp b) = aU8VecLenTyped xs := by
  unfold msgpack_checked_put_u8_typed; split
  · exact u8Len_set xs wp b
  · rfl

private theorem get_i64_eq (stk : List Int) (i : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped stk) :
    msgpack_checked_get_i64_typed stk i = aI64VecRefTyped stk i := by
  unfold msgpack_checked_get_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped stk))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem put_i64_eq (stk : List Int) (i v : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped stk) :
    msgpack_checked_put_i64_typed stk i v = aI64VecSetTyped stk i v := by
  unfold msgpack_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped stk))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem put_i64_len (stk : List Int) (i v : Int) :
    aI64VecLenTyped (msgpack_checked_put_i64_typed stk i v) = aI64VecLenTyped stk := by
  unfold msgpack_checked_put_i64_typed; split
  · exact i64Len_set stk i v
  · rfl

/-- Textbook big-endian 16-bit unsigned decoder directly on `aU8VecRefTyped`. -/
def be16 (buf : List Int) (p : Int) : Int :=
  aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1)

/-- Textbook big-endian 32-bit unsigned decoder directly on `aU8VecRefTyped`. -/
def be32 (buf : List Int) (p : Int) : Int :=
  aU8VecRefTyped buf p * 16777216 + aU8VecRefTyped buf (p + 1) * 65536 +
    aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3)

private theorem read_be16_eq (buf : List Int) (p : Int) (h0 : 0 ≤ p) (h1 : p + 2 ≤ aU8VecLenTyped buf) :
    msgpack_checked_read_be16_typed buf p = be16 buf p := by
  unfold msgpack_checked_read_be16_typed be16
  rw [get_u8_eq buf p h0 (by omega), get_u8_eq buf (p + 1) (by omega) (by omega)]

private theorem read_be32_eq (buf : List Int) (p : Int) (h0 : 0 ≤ p) (h1 : p + 4 ≤ aU8VecLenTyped buf) :
    msgpack_checked_read_be32_typed buf p = be32 buf p := by
  unfold msgpack_checked_read_be32_typed be32
  rw [get_u8_eq buf p h0 (by omega), get_u8_eq buf (p + 1) (by omega) (by omega),
      get_u8_eq buf (p + 2) (by omega) (by omega), get_u8_eq buf (p + 3) (by omega) (by omega)]

private theorem read_be16_bounds (buf : List Int) (p : Int) :
    0 ≤ msgpack_checked_read_be16_typed buf p ∧ msgpack_checked_read_be16_typed buf p ≤ 65535 := by
  unfold msgpack_checked_read_be16_typed
  have h0 := get_u8_bounds buf p; have h1 := get_u8_bounds buf (p + 1); omega

private theorem read_be32_bounds (buf : List Int) (p : Int) :
    0 ≤ msgpack_checked_read_be32_typed buf p ∧ msgpack_checked_read_be32_typed buf p ≤ 4294967295 := by
  unfold msgpack_checked_read_be32_typed
  have h0 := get_u8_bounds buf p; have h1 := get_u8_bounds buf (p + 1)
  have h2 := get_u8_bounds buf (p + 2); have h3 := get_u8_bounds buf (p + 3); omega

private theorem write_be16_props (xs : List Int) (wp v : Int)
    (hv0 : 0 ≤ v) (hv1 : v ≤ 65535) (hwp0 : 0 ≤ wp) (hfit : wp + 2 ≤ aU8VecLenTyped xs) :
    let w := msgpack_checked_write_be16_typed xs wp v
    aU8VecLenTyped w = aU8VecLenTyped xs ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + 2 ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped xs j) ∧
    be16 w wp = v := by
  dsimp only
  let b0 := (v / 256) % 256; let b1 := v % 256
  have hw : msgpack_checked_write_be16_typed xs wp v =
      aU8VecSetTyped (aU8VecSetTyped xs wp b0) (wp + 1) b1 := by
    unfold msgpack_checked_write_be16_typed
    simp only [fdiv_pos_eq v 256 (by omega), fmod_pos_eq _ 256 (by omega)]
    rw [put_u8_eq xs wp b0 hwp0 (by omega) (by omega) (by omega),
        put_u8_eq _ (wp + 1) b1 (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
  rw [hw]
  refine ⟨by rw [u8Len_set, u8Len_set], fun j hj ho => ?_, ?_⟩
  · rw [u8Ref_set_ne _ (wp + 1) j _ (by omega) hj (by omega), u8Ref_set_ne xs wp j _ hwp0 hj (by omega)]
  · unfold be16
    rw [u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp0 (by omega),
        u8Ref_set_same xs wp b0 hwp0 (by omega) (by omega) (by omega),
        u8Ref_set_same _ (wp + 1) b1 (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
    omega

private theorem write_be32_props (xs : List Int) (wp v : Int)
    (hv0 : 0 ≤ v) (hv1 : v ≤ 4294967295) (hwp0 : 0 ≤ wp) (hfit : wp + 4 ≤ aU8VecLenTyped xs) :
    let w := msgpack_checked_write_be32_typed xs wp v
    aU8VecLenTyped w = aU8VecLenTyped xs ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + 4 ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped xs j) ∧
    be32 w wp = v := by
  dsimp only
  let b0 := (v / 16777216) % 256; let b1 := (v / 65536) % 256
  let b2 := (v / 256) % 256; let b3 := v % 256
  have hw : msgpack_checked_write_be32_typed xs wp v =
      aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped xs wp b0) (wp + 1) b1) (wp + 2) b2) (wp + 3) b3 := by
    unfold msgpack_checked_write_be32_typed
    simp only [fdiv_pos_eq v 16777216 (by omega), fdiv_pos_eq v 65536 (by omega),
               fdiv_pos_eq v 256 (by omega), fmod_pos_eq _ 256 (by omega)]
    rw [put_u8_eq xs wp b0 hwp0 (by omega) (by omega) (by omega),
        put_u8_eq _ (wp + 1) b1 (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega),
        put_u8_eq _ (wp + 2) b2 (by omega) (by rw [u8Len_set, u8Len_set]; omega) (by omega) (by omega),
        put_u8_eq _ (wp + 3) b3 (by omega) (by rw [u8Len_set, u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
  rw [hw]
  refine ⟨by rw [u8Len_set, u8Len_set, u8Len_set, u8Len_set], fun j hj ho => ?_, ?_⟩
  · rw [u8Ref_set_ne _ (wp + 3) j _ (by omega) hj (by omega),
        u8Ref_set_ne _ (wp + 2) j _ (by omega) hj (by omega),
        u8Ref_set_ne _ (wp + 1) j _ (by omega) hj (by omega),
        u8Ref_set_ne xs wp j _ hwp0 hj (by omega)]
  · unfold be32
    rw [u8Ref_set_ne _ (wp + 3) wp _ (by omega) hwp0 (by omega),
        u8Ref_set_ne _ (wp + 2) wp _ (by omega) hwp0 (by omega),
        u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp0 (by omega),
        u8Ref_set_same xs wp b0 hwp0 (by omega) (by omega) (by omega),
        u8Ref_set_ne _ (wp + 3) (wp + 1) _ (by omega) (by omega) (by omega),
        u8Ref_set_ne _ (wp + 2) (wp + 1) _ (by omega) (by omega) (by omega),
        u8Ref_set_same _ (wp + 1) b1 (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega),
        u8Ref_set_ne _ (wp + 3) (wp + 2) _ (by omega) (by omega) (by omega),
        u8Ref_set_same _ (wp + 2) b2 (by omega) (by rw [u8Len_set, u8Len_set]; omega) (by omega) (by omega),
        u8Ref_set_same _ (wp + 3) b3 (by omega) (by rw [u8Len_set, u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
    omega

private theorem copy_u8_span_props (rem : Nat) :
    ∀ (out : List Int) (wp : Int) (src : List Int) (sp : Int),
      0 ≤ wp → wp + (rem : Int) ≤ aU8VecLenTyped out →
      0 ≤ sp → sp + (rem : Int) ≤ aU8VecLenTyped src →
      let w := msgpack_checked_copy_u8_span_typed out wp src sp (rem : Int) (by omega)
      aU8VecLenTyped w = aU8VecLenTyped out ∧
      (∀ j, 0 ≤ j → (j < wp ∨ wp + (rem : Int) ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
      (∀ k, 0 ≤ k → k < (rem : Int) → aU8VecRefTyped w (wp + k) = aU8VecRefTyped src (sp + k)) := by
  induction rem with
  | zero =>
    intro out wp src sp _ _ _ _
    dsimp only
    rw [msgpack_checked_copy_u8_span_typed]
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    exact ⟨trivial, fun _ _ _ => trivial, fun k hk0 hk1 => by omega⟩
  | succ r ih =>
    intro out wp src sp hwp0 hwp1 hsp0 hsp1
    dsimp only
    rw [msgpack_checked_copy_u8_span_typed]
    have hgt : ¬ ((Nat.succ r : Int) ≤ 0) := by omega
    have hguard : ((((decide (sp ≥ 0)) && (decide (sp < aU8VecLenTyped src))) &&
                    (decide (wp ≥ 0))) && (decide (wp < aU8VecLenTyped out))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [hgt, hguard, ↓reduceDIte]
    have hb := u8Ref_bounds src sp
    have hp : msgpack_checked_put_u8_typed out wp (aU8VecRefTyped src sp) =
        aU8VecSetTyped out wp (aU8VecRefTyped src sp) :=
      put_u8_eq out wp (aU8VecRefTyped src sp) hwp0 (by omega) hb.1 hb.2
    rw [hp]
    have hstep := ih (aU8VecSetTyped out wp (aU8VecRefTyped src sp)) (wp + 1) src (sp + 1)
      (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)
    have hreq : (Nat.succ r : Int) - 1 = (r : Int) := by omega
    rw [show msgpack_checked_copy_u8_span_typed (aU8VecSetTyped out wp (aU8VecRefTyped src sp)) (wp + 1) src (sp + 1)
          ((Nat.succ r : Int) - 1) (by omega) =
          msgpack_checked_copy_u8_span_typed (aU8VecSetTyped out wp (aU8VecRefTyped src sp)) (wp + 1) src (sp + 1)
          (r : Int) (by omega) from by congr 1]
    refine ⟨by rw [hstep.1, u8Len_set], fun j hj ho => ?_, fun k hk0 hk1 => ?_⟩
    · rw [hstep.2.1 j hj (by omega), u8Ref_set_ne out wp j _ hwp0 hj (by omega)]
    · by_cases hk : k = 0
      · subst hk; rw [Int.add_zero, Int.add_zero]
        rw [hstep.2.1 wp hwp0 (by omega), u8Ref_set_same out wp _ hwp0 (by omega) hb.1 hb.2]
      · have hk' := hstep.2.2 (k - 1) (by omega) (by omega)
        have ha1 : wp + 1 + (k - 1) = wp + k := by omega
        have ha2 : sp + 1 + (k - 1) = sp + k := by omega
        rw [ha1, ha2] at hk'; exact hk'

/-! ## Section 2: Independent Textbook Specifications & Predicate Exactness -/

/-- Textbook IEEE 754 binary32 NaN predicate: exponent `0xFF` and non-zero 23-bit significand. -/
abbrev Ieee754F32NaN (bits : Int) : Prop :=
  0 ≤ bits ∧ bits ≤ 4294967295 ∧ (bits / 8388608) % 256 = 255 ∧ bits % 8388608 > 0

/-- Textbook IEEE 754 binary64 NaN predicate on `(hi, lo)` 32-bit big-endian limbs. -/
abbrev Ieee754F64NaN (hi lo : Int) : Prop :=
  0 ≤ hi ∧ hi ≤ 4294967295 ∧ 0 ≤ lo ∧ lo ≤ 4294967295 ∧
  (hi / 1048576) % 2048 = 2047 ∧ (hi % 1048576 > 0 ∨ lo > 0)

/-- Textbook MessagePack canonical `ext8` length predicate: `0..255` excluding `fixext` sizes `{1,2,4,8,16}`. -/
abbrev MsgpackCanonExt8Len (n : Int) : Prop :=
  0 ≤ n ∧ n ≤ 255 ∧ n ≠ 1 ∧ n ≠ 2 ∧ n ≠ 4 ∧ n ≠ 8 ∧ n ≠ 16

theorem msgpack_flags_exact :
    msgpack_checked_msgpack_flag_canonical_typed = 1 ∧
    msgpack_checked_msgpack_flag_no_nan_typed = 2 ∧
    msgpack_checked_msgpack_flag_utf8_strict_typed = 4 ∧
    msgpack_checked_msgpack_flag_strict_typed = 7 ∧
    (∀ f, msgpack_checked_flags_valid_p_typed f = true ↔ 0 ≤ f ∧ f ≤ 7) ∧
    (∀ f, msgpack_checked_flag_canon_p_typed f = true ↔ f % 2 = 1) ∧
    (∀ f, msgpack_checked_flag_no_nan_p_typed f = true ↔ (f / 2) % 2 = 1) ∧
    (∀ f, msgpack_checked_flag_utf8_p_typed f = true ↔ (f / 4) % 2 = 1) := by
  refine ⟨rfl, rfl, rfl, rfl, ?_, ?_, ?_, ?_⟩
  · intro f; unfold msgpack_checked_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
  · intro f; unfold msgpack_checked_flag_canon_p_typed
    simp only [decide_eq_true_eq, fmod_pos_eq f 2 (by omega)]
  · intro f; unfold msgpack_checked_flag_no_nan_p_typed
    simp only [decide_eq_true_eq, fdiv_pos_eq f 2 (by omega), fmod_pos_eq _ 2 (by omega)]
  · intro f; unfold msgpack_checked_flag_utf8_p_typed
    simp only [decide_eq_true_eq, fdiv_pos_eq f 4 (by omega), fmod_pos_eq _ 2 (by omega)]

theorem msgpack_f32_nan_exact (bits : Int) :
    msgpack_checked_msgpack_f32_nan_p_typed bits = true ↔ Ieee754F32NaN bits := by
  unfold msgpack_checked_msgpack_f32_nan_p_typed Ieee754F32NaN
  by_cases hr : 0 ≤ bits ∧ bits ≤ 4294967295
  · have hf : ((decide (bits < 0)) || (decide (bits > 4294967295))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hf, Bool.false_eq_true, ↓reduceDIte, Bool.and_eq_true, decide_eq_true_eq,
               fdiv_pos_eq bits 8388608 (by omega), fmod_pos_eq _ 256 (by omega),
               fmod_pos_eq bits 8388608 (by omega)]
    constructor <;> intro h <;> omega
  · have ht : ((decide (bits < 0)) || (decide (bits > 4294967295))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [ht, ↓reduceDIte, Bool.false_eq_true]
    exact ⟨fun h => False.elim h, fun h => by omega⟩

theorem msgpack_f64_nan_exact (hi lo : Int) :
    msgpack_checked_msgpack_f64_nan_p_typed hi lo = true ↔ Ieee754F64NaN hi lo := by
  unfold msgpack_checked_msgpack_f64_nan_p_typed Ieee754F64NaN
  by_cases hr : 0 ≤ hi ∧ hi ≤ 4294967295 ∧ 0 ≤ lo ∧ lo ≤ 4294967295
  · have hf : ((((decide (hi < 0)) || (decide (hi > 4294967295))) || (decide (lo < 0))) ||
               (decide (lo > 4294967295))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hf, Bool.false_eq_true, ↓reduceDIte, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
               fdiv_pos_eq hi 1048576 (by omega), fmod_pos_eq _ 2048 (by omega),
               fmod_pos_eq hi 1048576 (by omega)]
    constructor <;> intro h <;> omega
  · have ht : ((((decide (hi < 0)) || (decide (hi > 4294967295))) || (decide (lo < 0))) ||
               (decide (lo > 4294967295))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [ht, ↓reduceDIte, Bool.false_eq_true]
    exact ⟨fun h => False.elim h, fun h => by omega⟩

theorem msgpack_ext8_len_canon_exact (n : Int) :
    msgpack_checked_msgpack_ext8_len_canon_p_typed n = true ↔ MsgpackCanonExt8Len n := by
  unfold msgpack_checked_msgpack_ext8_len_canon_p_typed MsgpackCanonExt8Len
  simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]
  constructor <;> intro h <;> omega

theorem msgpack_stack_len_and_new_exact (d : Int) :
    msgpack_checked_msgpack_stack_len_typed d = (if 0 ≤ d ∧ d ≤ 1024 then d + 1 else -1) ∧
    (0 ≤ d → d ≤ 1024 →
      aI64VecLenTyped (msgpack_checked_msgpack_stack_new_typed d) = d + 1 ∧
      ∀ i, 0 ≤ i → i < d + 1 → aI64VecRefTyped (msgpack_checked_msgpack_stack_new_typed d) i = 0) := by
  refine ⟨?_, ?_⟩
  · unfold msgpack_checked_msgpack_stack_len_typed
    by_cases h : 0 ≤ d ∧ d ≤ 1024
    · have ht : ((decide (d ≥ 0)) && (decide (d ≤ 1024))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp only [ht, ↓reduceDIte]; simp only [h.1, h.2, and_self, ↓reduceIte]
    · have hf : ((decide (d ≥ 0)) && (decide (d ≤ 1024))) = false := by
        simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hf, Bool.false_eq_true, ↓reduceDIte, h, ↓reduceIte]
  · intro hd0 hd1
    unfold msgpack_checked_msgpack_stack_new_typed msgpack_checked_msgpack_stack_len_typed
    have ht1 : ((decide (d ≥ 0)) && (decide (d ≤ 1024))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have ht2 : ((decide (d + 1 ≥ 1)) && (decide (d + 1 ≤ 1025))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [ht1, ht2, ↓reduceDIte]
    exact ⟨i64Len_make (d + 1) 0 (by omega), fun i hi0 hi1 => i64Ref_make (d + 1) 0 i (by omega) hi0 hi1⟩

/-! ## Section 3: Strict RFC 3629 UTF-8 Streaming Validator Soundness & Completeness -/

/-- Textbook RFC 3629 Section 4 byte-width classifier (`1..4` for valid codepoint, `0` otherwise). -/
def Rfc3629Step (buf : List Int) (i end_ : Int) : Int :=
  if 0 ≤ i ∧ i < end_ ∧ i < aU8VecLenTyped buf then
    let b0 := aU8VecRefTyped buf i
    if b0 < 128 then 1
    else if b0 < 194 then 0
    else if b0 < 224 then
      let b1 := aU8VecRefTyped buf (i + 1)
      if i + 2 ≤ end_ ∧ i + 1 < aU8VecLenTyped buf ∧ 128 ≤ b1 ∧ b1 ≤ 191 then 2 else 0
    else if b0 < 240 then
      let b1 := aU8VecRefTyped buf (i + 1)
      let b2 := aU8VecRefTyped buf (i + 2)
      let lo1 := if b0 = 224 then 160 else 128
      let hi1 := if b0 = 237 then 159 else 191
      if i + 3 ≤ end_ ∧ i + 2 < aU8VecLenTyped buf ∧
         lo1 ≤ b1 ∧ b1 ≤ hi1 ∧ 128 ≤ b2 ∧ b2 ≤ 191 then 3 else 0
    else if b0 < 245 then
      let b1 := aU8VecRefTyped buf (i + 1)
      let b2 := aU8VecRefTyped buf (i + 2)
      let b3 := aU8VecRefTyped buf (i + 3)
      let lo1 := if b0 = 240 then 144 else 128
      let hi1 := if b0 = 244 then 143 else 191
      if i + 4 ≤ end_ ∧ i + 3 < aU8VecLenTyped buf ∧
         lo1 ≤ b1 ∧ b1 ≤ hi1 ∧ 128 ≤ b2 ∧ b2 ≤ 191 ∧ 128 ≤ b3 ∧ b3 ≤ 191 then 4 else 0
    else 0
  else 0

/-- Inductive RFC 3629 Section 4 well-formed UTF-8 span relation over `buf[i..end_)`. -/
inductive Rfc3629Valid (buf : List Int) : Int → Int → Prop where
  | empty (p : Int) : Rfc3629Valid buf p p
  | step (i end_ k : Int) :
      Rfc3629Step buf i end_ = k → 1 ≤ k → i + k ≤ end_ →
      Rfc3629Valid buf (i + k) end_ → Rfc3629Valid buf i end_

private theorem utf8_cont_iff (buf : List Int) (i end_ lo hi : Int) :
    msgpack_checked_utf8_cont_p_typed buf i end_ lo hi = true ↔
      0 ≤ i ∧ i < end_ ∧ i < aU8VecLenTyped buf ∧
      lo ≤ aU8VecRefTyped buf i ∧ aU8VecRefTyped buf i ≤ hi := by
  unfold msgpack_checked_utf8_cont_p_typed
  by_cases h : 0 ≤ i ∧ i < end_ ∧ i < aU8VecLenTyped buf
  · have ht : (((decide (i ≥ 0)) && (decide (i < end_))) && (decide (i < aU8VecLenTyped buf))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [ht, ↓reduceDIte, Bool.and_eq_true, decide_eq_true_eq]
    constructor <;> intro h1 <;> omega
  · have hf : (((decide (i ≥ 0)) && (decide (i < end_))) && (decide (i < aU8VecLenTyped buf))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hf, Bool.false_eq_true, ↓reduceDIte, Bool.false_eq_true]
    exact ⟨fun h1 => False.elim h1, fun h1 => by omega⟩

theorem msgpack_utf8_step_exact (buf : List Int) (i end_ : Int) :
    msgpack_checked_utf8_step_typed buf i end_ = Rfc3629Step buf i end_ := by
  unfold msgpack_checked_utf8_step_typed Rfc3629Step
  by_cases hin : 0 ≤ i ∧ i < end_ ∧ i < aU8VecLenTyped buf
  · have hno : (((decide (i < 0)) || (decide (i ≥ end_))) || (decide (i ≥ aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hno, Bool.false_eq_true, ↓reduceDIte, hin.1, hin.2.1, hin.2.2, and_self, ↓reduceIte]
    generalize aU8VecRefTyped buf i = b
    by_cases h1 : b < 128
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
      by_cases h2 : b < 194
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
        by_cases h3 : b < 224
        · simp only [h3, ↓reduceDIte, ↓reduceIte]
          by_cases hc : i + 2 ≤ end_ ∧ i + 1 < aU8VecLenTyped buf ∧
                        128 ≤ aU8VecRefTyped buf (i + 1) ∧ aU8VecRefTyped buf (i + 1) ≤ 191
          · have ht1 : msgpack_checked_utf8_cont_p_typed buf (i + 1) end_ 128 191 = true := by
              rw [utf8_cont_iff]; omega
            simp only [hc.1, ht1, ↓reduceDIte, hc.2.1, hc.2.2.1, hc.2.2.2, and_self, ↓reduceIte]
          · have hf : (if _h : i + 2 ≤ end_ then msgpack_checked_utf8_cont_p_typed buf (i + 1) end_ 128 191 else false) = false := by
              by_cases ha : i + 2 ≤ end_
              · simp only [ha, ↓reduceDIte, Bool.eq_false_iff]; intro hct; rw [utf8_cont_iff] at hct; omega
              · simp only [ha, ↓reduceDIte]
            simp only [hf, Bool.false_eq_true, ↓reduceDIte, hc, ↓reduceIte]
        · simp only [h3, ↓reduceDIte, ↓reduceIte]
          by_cases h4 : b < 240
          · simp only [h4, ↓reduceDIte, ↓reduceIte]
            have hlo : (if _h : b = 224 then (160 : Int) else 128) = (if b = 224 then 160 else 128) := by
              by_cases hb : b = 224 <;> simp [hb]
            have hhi : (if _h : b = 237 then (159 : Int) else 191) = (if b = 237 then 159 else 191) := by
              by_cases hb : b = 237 <;> simp [hb]
            rw [hlo, hhi]
            generalize (if b = 224 then (160 : Int) else 128) = lo1
            generalize (if b = 237 then (159 : Int) else 191) = hi1
            by_cases hc : i + 3 ≤ end_ ∧ i + 2 < aU8VecLenTyped buf ∧
                          lo1 ≤ aU8VecRefTyped buf (i + 1) ∧ aU8VecRefTyped buf (i + 1) ≤ hi1 ∧
                          128 ≤ aU8VecRefTyped buf (i + 2) ∧ aU8VecRefTyped buf (i + 2) ≤ 191
            · have ht1 : msgpack_checked_utf8_cont_p_typed buf (i + 1) end_ lo1 hi1 = true := by
                rw [utf8_cont_iff]; omega
              have ht2 : msgpack_checked_utf8_cont_p_typed buf (i + 2) end_ 128 191 = true := by
                rw [utf8_cont_iff]; omega
              simp only [hc.1, ht1, ht2, ↓reduceDIte, hc.2.1, hc.2.2.1, hc.2.2.2.1, hc.2.2.2.2.1, hc.2.2.2.2.2, and_self, ↓reduceIte]
            · have hf : (if _h : i + 3 ≤ end_ then
                          if _h : msgpack_checked_utf8_cont_p_typed buf (i + 1) end_ lo1 hi1 = true then
                            msgpack_checked_utf8_cont_p_typed buf (i + 2) end_ 128 191
                          else false else false) = false := by
                by_cases ha : i + 3 ≤ end_
                · simp only [ha, ↓reduceDIte]
                  by_cases hb1 : msgpack_checked_utf8_cont_p_typed buf (i + 1) end_ lo1 hi1 = true
                  · simp only [hb1, ↓reduceDIte, Bool.eq_false_iff]; intro hb2
                    rw [utf8_cont_iff] at hb1 hb2; omega
                  · simp only [hb1, Bool.false_eq_true, ↓reduceDIte]
                · simp only [ha, ↓reduceDIte]
              simp only [hf, Bool.false_eq_true, ↓reduceDIte, hc, ↓reduceIte]
          · simp only [h4, ↓reduceDIte, ↓reduceIte]
            by_cases h5 : b < 245
            · simp only [h5, ↓reduceDIte, ↓reduceIte]
              have hlo : (if _h : b = 240 then (144 : Int) else 128) = (if b = 240 then 144 else 128) := by
                by_cases hb : b = 240 <;> simp [hb]
              have hhi : (if _h : b = 244 then (143 : Int) else 191) = (if b = 244 then 143 else 191) := by
                by_cases hb : b = 244 <;> simp [hb]
              rw [hlo, hhi]
              generalize (if b = 240 then (144 : Int) else 128) = lo1
              generalize (if b = 244 then (143 : Int) else 191) = hi1
              by_cases hc : i + 4 ≤ end_ ∧ i + 3 < aU8VecLenTyped buf ∧
                            lo1 ≤ aU8VecRefTyped buf (i + 1) ∧ aU8VecRefTyped buf (i + 1) ≤ hi1 ∧
                            128 ≤ aU8VecRefTyped buf (i + 2) ∧ aU8VecRefTyped buf (i + 2) ≤ 191 ∧
                            128 ≤ aU8VecRefTyped buf (i + 3) ∧ aU8VecRefTyped buf (i + 3) ≤ 191
              · have ht1 : msgpack_checked_utf8_cont_p_typed buf (i + 1) end_ lo1 hi1 = true := by
                  rw [utf8_cont_iff]; omega
                have ht2 : msgpack_checked_utf8_cont_p_typed buf (i + 2) end_ 128 191 = true := by
                  rw [utf8_cont_iff]; omega
                have ht3 : msgpack_checked_utf8_cont_p_typed buf (i + 3) end_ 128 191 = true := by
                  rw [utf8_cont_iff]; omega
                simp only [hc.1, ht1, ht2, ht3, ↓reduceDIte, hc.2.1, hc.2.2.1, hc.2.2.2.1, hc.2.2.2.2.1,
                           hc.2.2.2.2.2.1, hc.2.2.2.2.2.2.1, hc.2.2.2.2.2.2.2, and_self, ↓reduceIte]
              · have hf : (if _h : i + 4 ≤ end_ then
                            if _h : msgpack_checked_utf8_cont_p_typed buf (i + 1) end_ lo1 hi1 = true then
                              if _h : msgpack_checked_utf8_cont_p_typed buf (i + 2) end_ 128 191 = true then
                                msgpack_checked_utf8_cont_p_typed buf (i + 3) end_ 128 191
                              else false else false else false) = false := by
                  by_cases ha : i + 4 ≤ end_
                  · simp only [ha, ↓reduceDIte]
                    by_cases hb1 : msgpack_checked_utf8_cont_p_typed buf (i + 1) end_ lo1 hi1 = true
                    · simp only [hb1, ↓reduceDIte]
                      by_cases hb2 : msgpack_checked_utf8_cont_p_typed buf (i + 2) end_ 128 191 = true
                      · simp only [hb2, ↓reduceDIte, Bool.eq_false_iff]; intro hb3
                        rw [utf8_cont_iff] at hb1 hb2 hb3; omega
                      · simp only [hb2, Bool.false_eq_true, ↓reduceDIte]
                    · simp only [hb1, Bool.false_eq_true, ↓reduceDIte]
                  · simp only [ha, ↓reduceDIte]
                simp only [hf, Bool.false_eq_true, ↓reduceDIte, hc, ↓reduceIte]
            · simp only [h5, ↓reduceDIte, ↓reduceIte]
  · have hy : (((decide (i < 0)) || (decide (i ≥ end_))) || (decide (i ≥ aU8VecLenTyped buf))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hy, ↓reduceDIte, hin, ↓reduceIte]

private theorem utf8_loop_iff (rem : Nat) :
    ∀ (buf : List Int) (i end_ : Int),
      0 ≤ i → i ≤ end_ → end_ ≤ aU8VecLenTyped buf → end_ - i ≤ (rem : Int) →
      (msgpack_checked_utf8_loop_typed buf i end_ (rem : Int) (by omega) = true ↔ Rfc3629Valid buf i end_) := by
  induction rem with
  | zero =>
    intro buf i end_ hi0 hle _ hrem
    have heq : i = end_ := by omega
    subst heq
    rw [msgpack_checked_utf8_loop_typed]
    simp only [show i ≥ i by omega, ↓reduceDIte, decide_eq_true_eq]
    exact ⟨fun _ => Rfc3629Valid.empty i, fun _ => trivial⟩
  | succ r ih =>
    intro buf i end_ hi0 hle hlen hrem
    rw [msgpack_checked_utf8_loop_typed]
    by_cases heq : i ≥ end_
    · have h1 : i = end_ := by omega
      subst h1
      simp only [heq, ↓reduceDIte, decide_eq_true_eq]
      exact ⟨fun _ => Rfc3629Valid.empty i, fun _ => trivial⟩
    · have hrgt : ¬ ((Nat.succ r : Int) ≤ 0) := by omega
      simp only [heq, hrgt, ↓reduceDIte, msgpack_utf8_step_exact]
      by_cases hst : Rfc3629Step buf i end_ > 0 ∧ Rfc3629Step buf i end_ ≤ end_ - i
      · have hg : ((decide (Rfc3629Step buf i end_ > 0)) && (decide (Rfc3629Step buf i end_ ≤ end_ - i))) = true := by
          simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
        simp only [hg, ↓reduceDIte]
        have hstep_eq : msgpack_checked_utf8_loop_typed buf (i + Rfc3629Step buf i end_) end_ ((Nat.succ r : Int) - 1) (by omega) =
            msgpack_checked_utf8_loop_typed buf (i + Rfc3629Step buf i end_) end_ (r : Int) (by omega) := by
          congr 1; omega
        rw [hstep_eq, ih buf (i + Rfc3629Step buf i end_) end_ (by omega) (by omega) hlen (by omega)]
        constructor
        · intro hv; exact Rfc3629Valid.step i end_ (Rfc3629Step buf i end_) rfl (by omega) (by omega) hv
        · intro hv; cases hv with
          | empty => omega
          | step _ _ k hk _ _ htail =>
            have hkeq : k = Rfc3629Step buf i end_ := hk.symm
            subst hkeq; exact htail
      · have hg : ((decide (Rfc3629Step buf i end_ > 0)) && (decide (Rfc3629Step buf i end_ ≤ end_ - i))) = false := by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hg, Bool.false_eq_true, ↓reduceDIte]
        constructor
        · intro hc; contradiction
        · intro hv; cases hv with
          | empty => omega
          | step _ _ k hk hk1 hk2 _ =>
            have hkeq : k = Rfc3629Step buf i end_ := hk.symm
            omega

theorem msgpack_utf8_valid_span_iff (buf : List Int) (pos end_ : Int) :
    msgpack_checked_msgpack_utf8_valid_span_p_typed buf pos end_ = true ↔
      0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf ∧ Rfc3629Valid buf pos end_ := by
  unfold msgpack_checked_msgpack_utf8_valid_span_p_typed
  by_cases hb : 0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf
  · have hno : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
                (decide (end_ > aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hno, Bool.false_eq_true, ↓reduceDIte]
    have hnat : ((end_ - pos).toNat : Int) = end_ - pos := by omega
    have hloop := utf8_loop_iff (end_ - pos).toNat buf pos end_ hb.1 hb.2.1 hb.2.2 (by omega)
    have hcongr : msgpack_checked_utf8_loop_typed buf pos end_ (end_ - pos) (by omega) =
        msgpack_checked_utf8_loop_typed buf pos end_ ((end_ - pos).toNat : Int) (by omega) := by
      congr 1; omega
    rw [hcongr, hloop]
    exact ⟨fun hv => ⟨hb.1, hb.2.1, hb.2.2, hv⟩, fun h => h.2.2.2⟩
  · have hy : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
               (decide (end_ > aU8VecLenTyped buf))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hy, ↓reduceDIte, Bool.false_eq_true]
    exact ⟨fun h => False.elim h, fun h => by omega⟩

private theorem utf8_reject_step0 (buf : List Int) (pos end_ : Int) (hlt : pos < end_)
    (h0 : Rfc3629Step buf pos end_ = 0) :
    msgpack_checked_msgpack_utf8_valid_span_p_typed buf pos end_ = false := by
  rw [Bool.eq_false_iff]
  intro h
  rw [msgpack_utf8_valid_span_iff] at h
  rcases h with ⟨_, _, _, hv⟩
  cases hv with
  | empty => omega
  | step _ _ k hk hk1 _ _ => rw [h0] at hk; omega

private theorem utf8_accept_1step (buf : List Int) (pos end_ k : Int)
    (hpos : 0 ≤ pos) (hend : end_ ≤ aU8VecLenTyped buf)
    (hk : Rfc3629Step buf pos end_ = k) (hk1 : 1 ≤ k) (hkeq : pos + k = end_) :
    msgpack_checked_msgpack_utf8_valid_span_p_typed buf pos end_ = true := by
  rw [msgpack_utf8_valid_span_iff]
  refine ⟨hpos, by omega, hend, Rfc3629Valid.step pos end_ k hk hk1 (by omega) (by rw [hkeq]; exact Rfc3629Valid.empty end_)⟩

theorem msgpack_utf8_rejects_all_four_classes :
    msgpack_checked_msgpack_utf8_valid_span_p_typed [128] 0 1 = false ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [193, 191] 0 2 = false ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [245, 128, 128, 128] 0 4 = false ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [192, 128] 0 2 = false ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [224, 159, 191] 0 3 = false ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [240, 143, 191, 191] 0 4 = false ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [237, 160, 128] 0 3 = false ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [237, 191, 191] 0 3 = false ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [244, 144, 128, 128] 0 4 = false ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [194, 127] 0 2 = false ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [194, 192] 0 2 = false ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [225, 128, 127] 0 3 = false ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [241, 128, 128, 127] 0 4 = false ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [194] 0 1 = false ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [225, 128] 0 2 = false ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [241, 128, 128] 0 3 = false := by
  refine ⟨utf8_reject_step0 _ 0 1 (by omega) (by decide),
          utf8_reject_step0 _ 0 2 (by omega) (by decide),
          utf8_reject_step0 _ 0 4 (by omega) (by decide),
          utf8_reject_step0 _ 0 2 (by omega) (by decide),
          utf8_reject_step0 _ 0 3 (by omega) (by decide),
          utf8_reject_step0 _ 0 4 (by omega) (by decide),
          utf8_reject_step0 _ 0 3 (by omega) (by decide),
          utf8_reject_step0 _ 0 3 (by omega) (by decide),
          utf8_reject_step0 _ 0 4 (by omega) (by decide),
          utf8_reject_step0 _ 0 2 (by omega) (by decide),
          utf8_reject_step0 _ 0 2 (by omega) (by decide),
          utf8_reject_step0 _ 0 3 (by omega) (by decide),
          utf8_reject_step0 _ 0 4 (by omega) (by decide),
          utf8_reject_step0 _ 0 1 (by omega) (by decide),
          utf8_reject_step0 _ 0 2 (by omega) (by decide),
          utf8_reject_step0 _ 0 3 (by omega) (by decide)⟩

theorem msgpack_utf8_accepts_valid_1_2_3_4_byte :
    msgpack_checked_msgpack_utf8_valid_span_p_typed [] 0 0 = true ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [0] 0 1 = true ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [127] 0 1 = true ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [194, 128] 0 2 = true ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [223, 191] 0 2 = true ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [224, 160, 128] 0 3 = true ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [237, 159, 191] 0 3 = true ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [238, 128, 128] 0 3 = true ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [239, 191, 191] 0 3 = true ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [240, 144, 128, 128] 0 4 = true ∧
    msgpack_checked_msgpack_utf8_valid_span_p_typed [244, 143, 191, 191] 0 4 = true := by
  refine ⟨(msgpack_utf8_valid_span_iff [] 0 0).2 ⟨by omega, by omega, by decide, Rfc3629Valid.empty 0⟩,
          utf8_accept_1step [0] 0 1 1 (by omega) (by decide) (by decide) (by omega) (by omega),
          utf8_accept_1step [127] 0 1 1 (by omega) (by decide) (by decide) (by omega) (by omega),
          utf8_accept_1step [194, 128] 0 2 2 (by omega) (by decide) (by decide) (by omega) (by omega),
          utf8_accept_1step [223, 191] 0 2 2 (by omega) (by decide) (by decide) (by omega) (by omega),
          utf8_accept_1step [224, 160, 128] 0 3 3 (by omega) (by decide) (by decide) (by omega) (by omega),
          utf8_accept_1step [237, 159, 191] 0 3 3 (by omega) (by decide) (by decide) (by omega) (by omega),
          utf8_accept_1step [238, 128, 128] 0 3 3 (by omega) (by decide) (by decide) (by omega) (by omega),
          utf8_accept_1step [239, 191, 191] 0 3 3 (by omega) (by decide) (by decide) (by omega) (by omega),
          utf8_accept_1step [240, 144, 128, 128] 0 4 4 (by omega) (by decide) (by decide) (by omega) (by omega),
          utf8_accept_1step [244, 143, 191, 191] 0 4 4 (by omega) (by decide) (by decide) (by omega) (by omega)⟩

/-! ## Section 4: Format Byte Classification (`0x00..0xff`), Canonical Rules & Scalar/Container Error Codes -/

/-- Textbook canonical interval checks for every MessagePack numeric, string, binary, ext, and container format. -/
def MsgpackContainerByte (b : Int) : Prop :=
  (128 ≤ b ∧ b ≤ 159) ∨ (220 ≤ b ∧ b ≤ 223)

theorem msgpack_format_byte_partition (b : Int) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    (msgpack_checked_container_byte_p_typed b = true ↔ MsgpackContainerByte b) ∧
    (MsgpackContainerByte b →
      msgpack_checked_container_hdr_len_typed b =
        if b ≤ 159 then 1 else if b = 220 ∨ b = 222 then 3 else 5) := by
  refine ⟨?_, ?_⟩
  · unfold msgpack_checked_container_byte_p_typed MsgpackContainerByte
    simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  · intro hc; unfold msgpack_checked_container_hdr_len_typed MsgpackContainerByte at *
    rcases hc with ⟨h1, h2⟩ | ⟨h1, h2⟩
    · have ht : ((decide (b ≥ 128)) && (decide (b ≤ 159))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp only [ht, ↓reduceDIte]; simp only [show b ≤ 159 by omega, ↓reduceIte]
    · have hf : ((decide (b ≥ 128)) && (decide (b ≤ 159))) = false := by
        simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
      by_cases h16 : b = 220 ∨ b = 222
      · have ht2 : ((decide (b = 220)) || (decide (b = 222))) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h16
        simp only [hf, Bool.false_eq_true, ↓reduceDIte, ht2]; simp only [show ¬ (b ≤ 159) by omega, h16, ↓reduceIte]
      · have hf2 : ((decide (b = 220)) || (decide (b = 222))) = false := by
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hf, hf2, Bool.false_eq_true, ↓reduceDIte]; simp only [show ¬ (b ≤ 159) by omega, h16, ↓reduceIte]

theorem msgpack_err_0xc1_hard_reject (buf : List Int) (pos end_ flags : Int) :
    msgpack_checked_validate_scalar_typed buf pos end_ 193 flags = -3 := by
  unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_lo_typed
  simp only [show (193 : Int) ≤ 203 by omega, ↓reduceDIte,
             show ¬ ((193 : Int) ≤ 127) by omega,
             show (((decide ((193 : Int) ≥ 160)) && (decide ((193 : Int) ≤ 191))) = false) by decide,
             Bool.false_eq_true, show ¬ ((193 : Int) = 192) by omega]

theorem msgpack_err_uint_canon_exact (buf : List Int) (pos end_ flags : Int)
    (hpos : 0 ≤ pos) (hend : end_ ≤ aU8VecLenTyped buf) :
    msgpack_checked_validate_scalar_typed buf pos end_ 204 flags =
      (if end_ - pos < 2 then -2
       else if flags % 2 = 1 ∧ aU8VecRefTyped buf (pos + 1) < 128 then -6 else pos + 2) ∧
    msgpack_checked_validate_scalar_typed buf pos end_ 205 flags =
      (if end_ - pos < 3 then -2
       else if flags % 2 = 1 ∧ be16 buf (pos + 1) < 256 then -6 else pos + 3) ∧
    msgpack_checked_validate_scalar_typed buf pos end_ 206 flags =
      (if end_ - pos < 5 then -2
       else if flags % 2 = 1 ∧ be32 buf (pos + 1) < 65536 then -6 else pos + 5) ∧
    msgpack_checked_validate_scalar_typed buf pos end_ 207 flags =
      (if end_ - pos < 9 then -2
       else if flags % 2 = 1 ∧ be32 buf (pos + 1) = 0 then -6 else pos + 9) := by
  have hfc : msgpack_checked_flag_canon_p_typed flags = decide (flags % 2 = 1) := by
    unfold msgpack_checked_flag_canon_p_typed; rw [fmod_pos_eq flags 2 (by omega)]
  refine ⟨?_, ?_, ?_, ?_⟩
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_hi_typed
    simp only [show ¬ ((204 : Int) ≤ 203) by omega, ↓reduceDIte, hfc]
    by_cases hlt : end_ - pos < 2
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, get_u8_eq buf (pos + 1) (by omega) (by omega)]
      by_cases h1 : flags % 2 = 1 <;> by_cases h2 : aU8VecRefTyped buf (pos + 1) < 128 <;>
        simp [h1, h2]
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_hi_typed
    simp only [show ¬ ((205 : Int) ≤ 203) by omega, show ¬ ((205 : Int) = 204) by omega, ↓reduceDIte, hfc]
    by_cases hlt : end_ - pos < 3
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, read_be16_eq buf (pos + 1) (by omega) (by omega)]
      by_cases h1 : flags % 2 = 1 <;> by_cases h2 : be16 buf (pos + 1) < 256 <;>
        simp [h1, h2]
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_hi_typed
    simp only [show ¬ ((206 : Int) ≤ 203) by omega, show ¬ ((206 : Int) = 204) by omega,
               show ¬ ((206 : Int) = 205) by omega, ↓reduceDIte, hfc]
    by_cases hlt : end_ - pos < 5
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, read_be32_eq buf (pos + 1) (by omega) (by omega)]
      by_cases h1 : flags % 2 = 1 <;> by_cases h2 : be32 buf (pos + 1) < 65536 <;>
        simp [h1, h2]
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_hi_typed
    simp only [show ¬ ((207 : Int) ≤ 203) by omega, show ¬ ((207 : Int) = 204) by omega,
               show ¬ ((207 : Int) = 205) by omega, show ¬ ((207 : Int) = 206) by omega, ↓reduceDIte, hfc]
    by_cases hlt : end_ - pos < 9
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, read_be32_eq buf (pos + 1) (by omega) (by omega)]
      by_cases h1 : flags % 2 = 1 <;> by_cases h2 : be32 buf (pos + 1) = 0 <;>
        simp [h1, h2]

theorem msgpack_err_sint_canon_exact (buf : List Int) (pos end_ flags : Int)
    (hpos : 0 ≤ pos) (hend : end_ ≤ aU8VecLenTyped buf) :
    msgpack_checked_validate_scalar_typed buf pos end_ 208 flags =
      (if end_ - pos < 2 then -2
       else if flags % 2 = 1 ∧ (aU8VecRefTyped buf (pos + 1) < 128 ∨ aU8VecRefTyped buf (pos + 1) > 223)
            then -6 else pos + 2) ∧
    msgpack_checked_validate_scalar_typed buf pos end_ 209 flags =
      (if end_ - pos < 3 then -2
       else if flags % 2 = 1 ∧ (be16 buf (pos + 1) < 32768 ∨ be16 buf (pos + 1) > 65407)
            then -6 else pos + 3) ∧
    msgpack_checked_validate_scalar_typed buf pos end_ 210 flags =
      (if end_ - pos < 5 then -2
       else if flags % 2 = 1 ∧ (be32 buf (pos + 1) < 2147483648 ∨ be32 buf (pos + 1) > 4294934527)
            then -6 else pos + 5) ∧
    msgpack_checked_validate_scalar_typed buf pos end_ 211 flags =
      (if end_ - pos < 9 then -2
       else if flags % 2 = 1 ∧ (be32 buf (pos + 1) < 2147483648 ∨
                                 (be32 buf (pos + 1) = 4294967295 ∧ be32 buf (pos + 5) ≥ 2147483648))
            then -6 else pos + 9) := by
  have hfc : msgpack_checked_flag_canon_p_typed flags = decide (flags % 2 = 1) := by
    unfold msgpack_checked_flag_canon_p_typed; rw [fmod_pos_eq flags 2 (by omega)]
  refine ⟨?_, ?_, ?_, ?_⟩
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_hi_typed
    simp only [show ¬ ((208 : Int) ≤ 203) by omega, show ¬ ((208 : Int) = 204) by omega,
               show ¬ ((208 : Int) = 205) by omega, show ¬ ((208 : Int) = 206) by omega,
               show ¬ ((208 : Int) = 207) by omega, ↓reduceDIte, hfc]
    by_cases hlt : end_ - pos < 2
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, get_u8_eq buf (pos + 1) (by omega) (by omega)]
      by_cases h1 : flags % 2 = 1 <;> by_cases h2 : aU8VecRefTyped buf (pos + 1) < 128 <;>
        by_cases h3 : aU8VecRefTyped buf (pos + 1) > 223 <;>
        simp only [h1, h2, h3, decide_true, decide_false, Bool.false_eq_true,
                   Bool.true_and, Bool.false_and, Bool.and_true, Bool.and_false,
                   Bool.or_true, Bool.true_or, Bool.or_false, true_and, false_and,
                   true_or, false_or, or_false, ↓reduceDIte, ↓reduceIte]
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_hi_typed
    simp only [show ¬ ((209 : Int) ≤ 203) by omega, show ¬ ((209 : Int) = 204) by omega,
               show ¬ ((209 : Int) = 205) by omega, show ¬ ((209 : Int) = 206) by omega,
               show ¬ ((209 : Int) = 207) by omega, show ¬ ((209 : Int) = 208) by omega, ↓reduceDIte, hfc]
    by_cases hlt : end_ - pos < 3
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, read_be16_eq buf (pos + 1) (by omega) (by omega)]
      by_cases h1 : flags % 2 = 1 <;> by_cases h2 : be16 buf (pos + 1) < 32768 <;>
        by_cases h3 : be16 buf (pos + 1) > 65407 <;> simp [h1, h2, h3]
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_hi_typed
    simp only [show ¬ ((210 : Int) ≤ 203) by omega, show ¬ ((210 : Int) = 204) by omega,
               show ¬ ((210 : Int) = 205) by omega, show ¬ ((210 : Int) = 206) by omega,
               show ¬ ((210 : Int) = 207) by omega, show ¬ ((210 : Int) = 208) by omega,
               show ¬ ((210 : Int) = 209) by omega, ↓reduceDIte, hfc]
    by_cases hlt : end_ - pos < 5
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, read_be32_eq buf (pos + 1) (by omega) (by omega)]
      by_cases h1 : flags % 2 = 1 <;> by_cases h2 : be32 buf (pos + 1) < 2147483648 <;>
        by_cases h3 : be32 buf (pos + 1) > 4294934527 <;> simp [h1, h2, h3]
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_hi_typed
    simp only [show ¬ ((211 : Int) ≤ 203) by omega, show ¬ ((211 : Int) = 204) by omega,
               show ¬ ((211 : Int) = 205) by omega, show ¬ ((211 : Int) = 206) by omega,
               show ¬ ((211 : Int) = 207) by omega, show ¬ ((211 : Int) = 208) by omega,
               show ¬ ((211 : Int) = 209) by omega, show ¬ ((211 : Int) = 210) by omega, ↓reduceDIte, hfc]
    by_cases hlt : end_ - pos < 9
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, read_be32_eq buf (pos + 1) (by omega) (by omega),
                 read_be32_eq buf (pos + 5) (by omega) (by omega)]
      by_cases h1 : flags % 2 = 1 <;> by_cases h2 : be32 buf (pos + 1) < 2147483648 <;>
        by_cases h3 : be32 buf (pos + 1) = 4294967295 <;> by_cases h4 : be32 buf (pos + 5) ≥ 2147483648 <;>
        simp [h1, h2, h3, h4]

theorem msgpack_err_float_nan_exact (buf : List Int) (pos end_ flags : Int)
    (hpos : 0 ≤ pos) (hend : end_ ≤ aU8VecLenTyped buf) :
    msgpack_checked_validate_scalar_typed buf pos end_ 202 flags =
      (if end_ - pos < 5 then -2
       else if (flags / 2) % 2 = 1 ∧ Ieee754F32NaN (be32 buf (pos + 1)) then -8 else pos + 5) ∧
    msgpack_checked_validate_scalar_typed buf pos end_ 203 flags =
      (if end_ - pos < 9 then -2
       else if (flags / 2) % 2 = 1 ∧ Ieee754F64NaN (be32 buf (pos + 1)) (be32 buf (pos + 5)) then -8 else pos + 9) := by
  have hfn : msgpack_checked_flag_no_nan_p_typed flags = decide ((flags / 2) % 2 = 1) := by
    unfold msgpack_checked_flag_no_nan_p_typed
    rw [fdiv_pos_eq flags 2 (by omega), fmod_pos_eq _ 2 (by omega)]
  refine ⟨?_, ?_⟩
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_lo_typed
    simp only [show (202 : Int) ≤ 203 by omega, ↓reduceDIte,
               show ¬ ((202 : Int) ≤ 127) by omega,
               show (((decide ((202 : Int) ≥ 160)) && (decide ((202 : Int) ≤ 191))) = false) by decide,
               show ¬ ((202 : Int) = 192) by omega, show ¬ ((202 : Int) = 193) by omega,
               show (((decide ((202 : Int) = 194)) || (decide ((202 : Int) = 195))) = false) by decide,
               show ¬ ((202 : Int) = 196) by omega, show ¬ ((202 : Int) = 197) by omega,
               show ¬ ((202 : Int) = 198) by omega, show ¬ ((202 : Int) = 199) by omega,
               show ¬ ((202 : Int) = 200) by omega, show ¬ ((202 : Int) = 201) by omega,
               Bool.false_eq_true, hfn]
    by_cases hlt : end_ - pos < 5
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, read_be32_eq buf (pos + 1) (by omega) (by omega)]
      by_cases h1 : (flags / 2) % 2 = 1
      · by_cases h2 : Ieee754F32NaN (be32 buf (pos + 1))
        · have hn : msgpack_checked_msgpack_f32_nan_p_typed (be32 buf (pos + 1)) = true :=
            (msgpack_f32_nan_exact _).2 h2
          simp only [h1, decide_true, ↓reduceDIte, hn]
          rw [ite_eq_left_iff.2 (fun h => False.elim (h ⟨trivial, h2⟩))]
        · have hn : msgpack_checked_msgpack_f32_nan_p_typed (be32 buf (pos + 1)) = false := by
            rw [Bool.eq_false_iff]; intro ht; exact h2 ((msgpack_f32_nan_exact _).1 ht)
          simp only [h1, decide_true, ↓reduceDIte, hn, Bool.false_eq_true]; simp only [h2, and_false, ↓reduceIte]
      · simp only [h1, decide_false, Bool.false_eq_true, ↓reduceDIte, false_and, ↓reduceIte]
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_lo_typed
    simp only [show (203 : Int) ≤ 203 by omega, ↓reduceDIte,
               show ¬ ((203 : Int) ≤ 127) by omega,
               show (((decide ((203 : Int) ≥ 160)) && (decide ((203 : Int) ≤ 191))) = false) by decide,
               show ¬ ((203 : Int) = 192) by omega, show ¬ ((203 : Int) = 193) by omega,
               show (((decide ((203 : Int) = 194)) || (decide ((203 : Int) = 195))) = false) by decide,
               show ¬ ((203 : Int) = 196) by omega, show ¬ ((203 : Int) = 197) by omega,
               show ¬ ((203 : Int) = 198) by omega, show ¬ ((203 : Int) = 199) by omega,
               show ¬ ((203 : Int) = 200) by omega, show ¬ ((203 : Int) = 201) by omega,
               show ¬ ((203 : Int) = 202) by omega, Bool.false_eq_true, hfn]
    by_cases hlt : end_ - pos < 9
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, read_be32_eq buf (pos + 1) (by omega) (by omega),
                 read_be32_eq buf (pos + 5) (by omega) (by omega)]
      by_cases h1 : (flags / 2) % 2 = 1
      · by_cases h2 : Ieee754F64NaN (be32 buf (pos + 1)) (be32 buf (pos + 5))
        · have hn : msgpack_checked_msgpack_f64_nan_p_typed (be32 buf (pos + 1)) (be32 buf (pos + 5)) = true :=
            (msgpack_f64_nan_exact _ _).2 h2
          simp only [h1, decide_true, ↓reduceDIte, hn]
          rw [ite_eq_left_iff.2 (fun h => False.elim (h ⟨trivial, h2⟩))]
        · have hn : msgpack_checked_msgpack_f64_nan_p_typed (be32 buf (pos + 1)) (be32 buf (pos + 5)) = false := by
            rw [Bool.eq_false_iff]; intro ht; exact h2 ((msgpack_f64_nan_exact _ _).1 ht)
          simp only [h1, decide_true, ↓reduceDIte, hn, Bool.false_eq_true]; simp only [h2, and_false, ↓reduceIte]
      · simp only [h1, decide_false, Bool.false_eq_true, ↓reduceDIte, false_and, ↓reduceIte]

theorem msgpack_err_str_canon_and_utf8_exact (buf : List Int) (pos end_ flags : Int)
    (hpos : 0 ≤ pos) (hend : end_ ≤ aU8VecLenTyped buf) :
    (∀ p slen,
      (slen > end_ - p → msgpack_checked_validate_str_body_typed buf p end_ slen flags = -2) ∧
      (slen ≤ end_ - p → (flags / 4) % 2 = 1 →
        ¬ (0 ≤ p ∧ p ≤ p + slen ∧ p + slen ≤ aU8VecLenTyped buf ∧ Rfc3629Valid buf p (p + slen)) →
        msgpack_checked_validate_str_body_typed buf p end_ slen flags = -7) ∧
      (slen ≤ end_ - p →
        ((flags / 4) % 2 ≠ 1 ∨ (0 ≤ p ∧ p ≤ p + slen ∧ p + slen ≤ aU8VecLenTyped buf ∧ Rfc3629Valid buf p (p + slen))) →
        msgpack_checked_validate_str_body_typed buf p end_ slen flags = p + slen)) ∧
    msgpack_checked_validate_scalar_typed buf pos end_ 217 flags =
      (if end_ - pos < 2 then -2
       else if flags % 2 = 1 ∧ aU8VecRefTyped buf (pos + 1) < 32 then -6
       else msgpack_checked_validate_str_body_typed buf (pos + 2) end_ (aU8VecRefTyped buf (pos + 1)) flags) ∧
    msgpack_checked_validate_scalar_typed buf pos end_ 218 flags =
      (if end_ - pos < 3 then -2
       else if flags % 2 = 1 ∧ be16 buf (pos + 1) < 256 then -6
       else msgpack_checked_validate_str_body_typed buf (pos + 3) end_ (be16 buf (pos + 1)) flags) ∧
    msgpack_checked_validate_scalar_typed buf pos end_ 219 flags =
      (if end_ - pos < 5 then -2
       else if flags % 2 = 1 ∧ be32 buf (pos + 1) < 65536 then -6
       else msgpack_checked_validate_str_body_typed buf (pos + 5) end_ (be32 buf (pos + 1)) flags) := by
  have hfc : msgpack_checked_flag_canon_p_typed flags = decide (flags % 2 = 1) := by
    unfold msgpack_checked_flag_canon_p_typed; rw [fmod_pos_eq flags 2 (by omega)]
  have hfu : msgpack_checked_flag_utf8_p_typed flags = decide ((flags / 4) % 2 = 1) := by
    unfold msgpack_checked_flag_utf8_p_typed; rw [fdiv_pos_eq flags 4 (by omega), fmod_pos_eq _ 2 (by omega)]
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro p slen; refine ⟨?_, ?_, ?_⟩
    · intro hgt; unfold msgpack_checked_validate_str_body_typed; simp only [hgt, ↓reduceDIte]
    · intro hle hu hbad; unfold msgpack_checked_validate_str_body_typed
      have hbf : msgpack_checked_msgpack_utf8_valid_span_p_typed buf p (p + slen) = false := by
        rw [Bool.eq_false_iff]; intro ht; exact hbad ((msgpack_utf8_valid_span_iff _ _ _).1 ht)
      simp only [show ¬ (slen > end_ - p) by omega, hfu, hu, decide_true, hbf, Bool.not_false, ↓reduceDIte]
    · intro hle hok; unfold msgpack_checked_validate_str_body_typed
      simp only [show ¬ (slen > end_ - p) by omega, hfu, ↓reduceDIte]
      rcases hok with hnu | hv
      · simp only [hnu, decide_false, Bool.false_eq_true, ↓reduceDIte]
      · have hbt : msgpack_checked_msgpack_utf8_valid_span_p_typed buf p (p + slen) = true :=
          (msgpack_utf8_valid_span_iff _ _ _).2 hv
        by_cases hu : (flags / 4) % 2 = 1 <;>
          simp only [hu, decide_true, decide_false, hbt, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_hi_typed
    simp only [show ¬ ((217 : Int) ≤ 203) by omega, show ¬ ((217 : Int) = 204) by omega,
               show ¬ ((217 : Int) = 205) by omega, show ¬ ((217 : Int) = 206) by omega,
               show ¬ ((217 : Int) = 207) by omega, show ¬ ((217 : Int) = 208) by omega,
               show ¬ ((217 : Int) = 209) by omega, show ¬ ((217 : Int) = 210) by omega,
               show ¬ ((217 : Int) = 211) by omega, show ¬ ((217 : Int) = 212) by omega,
               show ¬ ((217 : Int) = 213) by omega, show ¬ ((217 : Int) = 214) by omega,
               show ¬ ((217 : Int) = 215) by omega, show ¬ ((217 : Int) = 216) by omega, ↓reduceDIte, hfc]
    by_cases hlt : end_ - pos < 2
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, get_u8_eq buf (pos + 1) (by omega) (by omega)]
      by_cases h1 : flags % 2 = 1 <;> by_cases h2 : aU8VecRefTyped buf (pos + 1) < 32 <;>
        simp only [h1, h2, decide_true, decide_false, Bool.false_eq_true, Bool.true_and, Bool.false_and,
                   Bool.and_true, Bool.and_false, true_and, false_and, ↓reduceDIte, ↓reduceIte]
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_hi_typed
    simp only [show ¬ ((218 : Int) ≤ 203) by omega, show ¬ ((218 : Int) = 204) by omega,
               show ¬ ((218 : Int) = 205) by omega, show ¬ ((218 : Int) = 206) by omega,
               show ¬ ((218 : Int) = 207) by omega, show ¬ ((218 : Int) = 208) by omega,
               show ¬ ((218 : Int) = 209) by omega, show ¬ ((218 : Int) = 210) by omega,
               show ¬ ((218 : Int) = 211) by omega, show ¬ ((218 : Int) = 212) by omega,
               show ¬ ((218 : Int) = 213) by omega, show ¬ ((218 : Int) = 214) by omega,
               show ¬ ((218 : Int) = 215) by omega, show ¬ ((218 : Int) = 216) by omega,
               show ¬ ((218 : Int) = 217) by omega, ↓reduceDIte, hfc]
    by_cases hlt : end_ - pos < 3
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, read_be16_eq buf (pos + 1) (by omega) (by omega)]
      by_cases h1 : flags % 2 = 1 <;> by_cases h2 : be16 buf (pos + 1) < 256 <;> simp [h1, h2]
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_hi_typed
    simp only [show ¬ ((219 : Int) ≤ 203) by omega, show ¬ ((219 : Int) = 204) by omega,
               show ¬ ((219 : Int) = 205) by omega, show ¬ ((219 : Int) = 206) by omega,
               show ¬ ((219 : Int) = 207) by omega, show ¬ ((219 : Int) = 208) by omega,
               show ¬ ((219 : Int) = 209) by omega, show ¬ ((219 : Int) = 210) by omega,
               show ¬ ((219 : Int) = 211) by omega, show ¬ ((219 : Int) = 212) by omega,
               show ¬ ((219 : Int) = 213) by omega, show ¬ ((219 : Int) = 214) by omega,
               show ¬ ((219 : Int) = 215) by omega, show ¬ ((219 : Int) = 216) by omega,
               show ¬ ((219 : Int) = 217) by omega, show ¬ ((219 : Int) = 218) by omega, ↓reduceDIte, hfc]
    by_cases hlt : end_ - pos < 5
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, read_be32_eq buf (pos + 1) (by omega) (by omega)]
      by_cases h1 : flags % 2 = 1 <;> by_cases h2 : be32 buf (pos + 1) < 65536 <;> simp [h1, h2]

theorem msgpack_err_bin_and_ext_canon_exact (buf : List Int) (pos end_ flags : Int)
    (hpos : 0 ≤ pos) (hend : end_ ≤ aU8VecLenTyped buf) :
    msgpack_checked_validate_scalar_typed buf pos end_ 196 flags =
      (if end_ - pos < 2 then -2
       else if aU8VecRefTyped buf (pos + 1) > end_ - (pos + 2) then -2
       else pos + 2 + aU8VecRefTyped buf (pos + 1)) ∧
    msgpack_checked_validate_scalar_typed buf pos end_ 197 flags =
      (if end_ - pos < 3 then -2
       else if flags % 2 = 1 ∧ be16 buf (pos + 1) < 256 then -6
       else if be16 buf (pos + 1) > end_ - (pos + 3) then -2
       else pos + 3 + be16 buf (pos + 1)) ∧
    msgpack_checked_validate_scalar_typed buf pos end_ 198 flags =
      (if end_ - pos < 5 then -2
       else if flags % 2 = 1 ∧ be32 buf (pos + 1) < 65536 then -6
       else if be32 buf (pos + 1) > end_ - (pos + 5) then -2
       else pos + 5 + be32 buf (pos + 1)) ∧
    msgpack_checked_validate_scalar_typed buf pos end_ 199 flags =
      (if end_ - pos < 3 then -2
       else if flags % 2 = 1 ∧ ¬ MsgpackCanonExt8Len (aU8VecRefTyped buf (pos + 1)) then -6
       else if aU8VecRefTyped buf (pos + 1) > end_ - (pos + 3) then -2
       else pos + 3 + aU8VecRefTyped buf (pos + 1)) ∧
    msgpack_checked_validate_scalar_typed buf pos end_ 200 flags =
      (if end_ - pos < 4 then -2
       else if flags % 2 = 1 ∧ be16 buf (pos + 1) < 256 then -6
       else if be16 buf (pos + 1) > end_ - (pos + 4) then -2
       else pos + 4 + be16 buf (pos + 1)) ∧
    msgpack_checked_validate_scalar_typed buf pos end_ 201 flags =
      (if end_ - pos < 6 then -2
       else if flags % 2 = 1 ∧ be32 buf (pos + 1) < 65536 then -6
       else if be32 buf (pos + 1) > end_ - (pos + 6) then -2
       else pos + 6 + be32 buf (pos + 1)) ∧
    msgpack_checked_validate_scalar_typed buf pos end_ 212 flags = (if end_ - pos < 3 then -2 else pos + 3) ∧
    msgpack_checked_validate_scalar_typed buf pos end_ 213 flags = (if end_ - pos < 4 then -2 else pos + 4) ∧
    msgpack_checked_validate_scalar_typed buf pos end_ 214 flags = (if end_ - pos < 6 then -2 else pos + 6) ∧
    msgpack_checked_validate_scalar_typed buf pos end_ 215 flags = (if end_ - pos < 10 then -2 else pos + 10) ∧
    msgpack_checked_validate_scalar_typed buf pos end_ 216 flags = (if end_ - pos < 18 then -2 else pos + 18) := by
  have hfc : msgpack_checked_flag_canon_p_typed flags = decide (flags % 2 = 1) := by
    unfold msgpack_checked_flag_canon_p_typed; rw [fmod_pos_eq flags 2 (by omega)]
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_lo_typed
    simp only [show (196 : Int) ≤ 203 by omega, ↓reduceDIte, show ¬ ((196 : Int) ≤ 127) by omega,
               show (((decide ((196 : Int) ≥ 160)) && (decide ((196 : Int) ≤ 191))) = false) by decide,
               show ¬ ((196 : Int) = 192) by omega, show ¬ ((196 : Int) = 193) by omega,
               show (((decide ((196 : Int) = 194)) || (decide ((196 : Int) = 195))) = false) by decide, Bool.false_eq_true]
    by_cases hlt : end_ - pos < 2
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, get_u8_eq buf (pos + 1) (by omega) (by omega)]
      by_cases hn : aU8VecRefTyped buf (pos + 1) > end_ - (pos + 2) <;> simp only [hn, ↓reduceDIte, ↓reduceIte]
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_lo_typed
    simp only [show (197 : Int) ≤ 203 by omega, ↓reduceDIte, show ¬ ((197 : Int) ≤ 127) by omega,
               show (((decide ((197 : Int) ≥ 160)) && (decide ((197 : Int) ≤ 191))) = false) by decide,
               show ¬ ((197 : Int) = 192) by omega, show ¬ ((197 : Int) = 193) by omega,
               show (((decide ((197 : Int) = 194)) || (decide ((197 : Int) = 195))) = false) by decide,
               show ¬ ((197 : Int) = 196) by omega, Bool.false_eq_true, hfc]
    by_cases hlt : end_ - pos < 3
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, read_be16_eq buf (pos + 1) (by omega) (by omega)]
      by_cases h1 : flags % 2 = 1 <;> by_cases h2 : be16 buf (pos + 1) < 256 <;>
        by_cases hn : be16 buf (pos + 1) > end_ - (pos + 3) <;> simp [h1, h2, hn]
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_lo_typed
    simp only [show (198 : Int) ≤ 203 by omega, ↓reduceDIte, show ¬ ((198 : Int) ≤ 127) by omega,
               show (((decide ((198 : Int) ≥ 160)) && (decide ((198 : Int) ≤ 191))) = false) by decide,
               show ¬ ((198 : Int) = 192) by omega, show ¬ ((198 : Int) = 193) by omega,
               show (((decide ((198 : Int) = 194)) || (decide ((198 : Int) = 195))) = false) by decide,
               show ¬ ((198 : Int) = 196) by omega, show ¬ ((198 : Int) = 197) by omega, Bool.false_eq_true, hfc]
    by_cases hlt : end_ - pos < 5
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, read_be32_eq buf (pos + 1) (by omega) (by omega)]
      by_cases h1 : flags % 2 = 1 <;> by_cases h2 : be32 buf (pos + 1) < 65536 <;>
        by_cases hn : be32 buf (pos + 1) > end_ - (pos + 5) <;> simp [h1, h2, hn]
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_lo_typed
    simp only [show (199 : Int) ≤ 203 by omega, ↓reduceDIte, show ¬ ((199 : Int) ≤ 127) by omega,
               show (((decide ((199 : Int) ≥ 160)) && (decide ((199 : Int) ≤ 191))) = false) by decide,
               show ¬ ((199 : Int) = 192) by omega, show ¬ ((199 : Int) = 193) by omega,
               show (((decide ((199 : Int) = 194)) || (decide ((199 : Int) = 195))) = false) by decide,
               show ¬ ((199 : Int) = 196) by omega, show ¬ ((199 : Int) = 197) by omega,
               show ¬ ((199 : Int) = 198) by omega, Bool.false_eq_true, hfc]
    by_cases hlt : end_ - pos < 3
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, get_u8_eq buf (pos + 1) (by omega) (by omega)]
      by_cases h1 : flags % 2 = 1
      · by_cases h2 : MsgpackCanonExt8Len (aU8VecRefTyped buf (pos + 1))
        · have ht : msgpack_checked_msgpack_ext8_len_canon_p_typed (aU8VecRefTyped buf (pos + 1)) = true :=
            (msgpack_ext8_len_canon_exact _).2 h2
          by_cases hn : aU8VecRefTyped buf (pos + 1) > end_ - (pos + 3) <;>
            (simp only [h1, decide_true, ht, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, hn, ↓reduceIte];
             rw [ite_eq_right_iff.2 (fun hc => False.elim (hc.2 h2))])
        · have hf : msgpack_checked_msgpack_ext8_len_canon_p_typed (aU8VecRefTyped buf (pos + 1)) = false := by
            rw [Bool.eq_false_iff]; intro ht; exact h2 ((msgpack_ext8_len_canon_exact _).1 ht)
          simp only [h1, decide_true, hf, Bool.not_false, ↓reduceDIte]; simp only [h1, h2, not_false_eq_true, and_self, ↓reduceIte]
      · by_cases hn : aU8VecRefTyped buf (pos + 1) > end_ - (pos + 3) <;>
          simp only [h1, decide_false, Bool.false_eq_true, ↓reduceDIte, false_and, hn, ↓reduceIte]
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_lo_typed
    simp only [show (200 : Int) ≤ 203 by omega, ↓reduceDIte, show ¬ ((200 : Int) ≤ 127) by omega,
               show (((decide ((200 : Int) ≥ 160)) && (decide ((200 : Int) ≤ 191))) = false) by decide,
               show ¬ ((200 : Int) = 192) by omega, show ¬ ((200 : Int) = 193) by omega,
               show (((decide ((200 : Int) = 194)) || (decide ((200 : Int) = 195))) = false) by decide,
               show ¬ ((200 : Int) = 196) by omega, show ¬ ((200 : Int) = 197) by omega,
               show ¬ ((200 : Int) = 198) by omega, show ¬ ((200 : Int) = 199) by omega, Bool.false_eq_true, hfc]
    by_cases hlt : end_ - pos < 4
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, read_be16_eq buf (pos + 1) (by omega) (by omega)]
      by_cases h1 : flags % 2 = 1 <;> by_cases h2 : be16 buf (pos + 1) < 256 <;>
        by_cases hn : be16 buf (pos + 1) > end_ - (pos + 4) <;> simp [h1, h2, hn]
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_lo_typed
    simp only [show (201 : Int) ≤ 203 by omega, ↓reduceDIte, show ¬ ((201 : Int) ≤ 127) by omega,
               show (((decide ((201 : Int) ≥ 160)) && (decide ((201 : Int) ≤ 191))) = false) by decide,
               show ¬ ((201 : Int) = 192) by omega, show ¬ ((201 : Int) = 193) by omega,
               show (((decide ((201 : Int) = 194)) || (decide ((201 : Int) = 195))) = false) by decide,
               show ¬ ((201 : Int) = 196) by omega, show ¬ ((201 : Int) = 197) by omega,
               show ¬ ((201 : Int) = 198) by omega, show ¬ ((201 : Int) = 199) by omega,
               show ¬ ((201 : Int) = 200) by omega, Bool.false_eq_true, hfc]
    by_cases hlt : end_ - pos < 6
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, read_be32_eq buf (pos + 1) (by omega) (by omega)]
      by_cases h1 : flags % 2 = 1 <;> by_cases h2 : be32 buf (pos + 1) < 65536 <;>
        by_cases hn : be32 buf (pos + 1) > end_ - (pos + 6) <;> simp [h1, h2, hn]
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_hi_typed
    simp only [show ¬ ((212 : Int) ≤ 203) by omega, show ¬ ((212 : Int) = 204) by omega,
               show ¬ ((212 : Int) = 205) by omega, show ¬ ((212 : Int) = 206) by omega,
               show ¬ ((212 : Int) = 207) by omega, show ¬ ((212 : Int) = 208) by omega,
               show ¬ ((212 : Int) = 209) by omega, show ¬ ((212 : Int) = 210) by omega,
               show ¬ ((212 : Int) = 211) by omega, ↓reduceDIte]
    by_cases hlt : end_ - pos < 3 <;> simp only [hlt, ↓reduceDIte, ↓reduceIte]
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_hi_typed
    simp only [show ¬ ((213 : Int) ≤ 203) by omega, show ¬ ((213 : Int) = 204) by omega,
               show ¬ ((213 : Int) = 205) by omega, show ¬ ((213 : Int) = 206) by omega,
               show ¬ ((213 : Int) = 207) by omega, show ¬ ((213 : Int) = 208) by omega,
               show ¬ ((213 : Int) = 209) by omega, show ¬ ((213 : Int) = 210) by omega,
               show ¬ ((213 : Int) = 211) by omega, show ¬ ((213 : Int) = 212) by omega, ↓reduceDIte]
    by_cases hlt : end_ - pos < 4 <;> simp only [hlt, ↓reduceDIte, ↓reduceIte]
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_hi_typed
    simp only [show ¬ ((214 : Int) ≤ 203) by omega, show ¬ ((214 : Int) = 204) by omega,
               show ¬ ((214 : Int) = 205) by omega, show ¬ ((214 : Int) = 206) by omega,
               show ¬ ((214 : Int) = 207) by omega, show ¬ ((214 : Int) = 208) by omega,
               show ¬ ((214 : Int) = 209) by omega, show ¬ ((214 : Int) = 210) by omega,
               show ¬ ((214 : Int) = 211) by omega, show ¬ ((214 : Int) = 212) by omega,
               show ¬ ((214 : Int) = 213) by omega, ↓reduceDIte]
    by_cases hlt : end_ - pos < 6 <;> simp only [hlt, ↓reduceDIte, ↓reduceIte]
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_hi_typed
    simp only [show ¬ ((215 : Int) ≤ 203) by omega, show ¬ ((215 : Int) = 204) by omega,
               show ¬ ((215 : Int) = 205) by omega, show ¬ ((215 : Int) = 206) by omega,
               show ¬ ((215 : Int) = 207) by omega, show ¬ ((215 : Int) = 208) by omega,
               show ¬ ((215 : Int) = 209) by omega, show ¬ ((215 : Int) = 210) by omega,
               show ¬ ((215 : Int) = 211) by omega, show ¬ ((215 : Int) = 212) by omega,
               show ¬ ((215 : Int) = 213) by omega, show ¬ ((215 : Int) = 214) by omega, ↓reduceDIte]
    by_cases hlt : end_ - pos < 10 <;> simp only [hlt, ↓reduceDIte, ↓reduceIte]
  · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_hi_typed
    simp only [show ¬ ((216 : Int) ≤ 203) by omega, show ¬ ((216 : Int) = 204) by omega,
               show ¬ ((216 : Int) = 205) by omega, show ¬ ((216 : Int) = 206) by omega,
               show ¬ ((216 : Int) = 207) by omega, show ¬ ((216 : Int) = 208) by omega,
               show ¬ ((216 : Int) = 209) by omega, show ¬ ((216 : Int) = 210) by omega,
               show ¬ ((216 : Int) = 211) by omega, show ¬ ((216 : Int) = 212) by omega,
               show ¬ ((216 : Int) = 213) by omega, show ¬ ((216 : Int) = 214) by omega,
               show ¬ ((216 : Int) = 215) by omega, ↓reduceDIte]
    by_cases hlt : end_ - pos < 18 <;> simp only [hlt, ↓reduceDIte, ↓reduceIte]

theorem msgpack_err_container_canon_and_eof_exact (buf : List Int) (pos end_ flags : Int)
    (hpos : 0 ≤ pos) (hend : end_ ≤ aU8VecLenTyped buf) :
    (∀ b, 128 ≤ b → b ≤ 143 → msgpack_checked_container_children_typed buf pos end_ b flags = (b - 128) * 2) ∧
    (∀ b, 144 ≤ b → b ≤ 159 → msgpack_checked_container_children_typed buf pos end_ b flags = b - 144) ∧
    msgpack_checked_container_children_typed buf pos end_ 220 flags =
      (if end_ - pos < 3 then -2 else if flags % 2 = 1 ∧ be16 buf (pos + 1) < 16 then -6 else be16 buf (pos + 1)) ∧
    msgpack_checked_container_children_typed buf pos end_ 221 flags =
      (if end_ - pos < 5 then -2 else if flags % 2 = 1 ∧ be32 buf (pos + 1) < 65536 then -6 else be32 buf (pos + 1)) ∧
    msgpack_checked_container_children_typed buf pos end_ 222 flags =
      (if end_ - pos < 3 then -2 else if flags % 2 = 1 ∧ be16 buf (pos + 1) < 16 then -6 else be16 buf (pos + 1) * 2) ∧
    msgpack_checked_container_children_typed buf pos end_ 223 flags =
      (if end_ - pos < 5 then -2 else if flags % 2 = 1 ∧ be32 buf (pos + 1) < 65536 then -6 else be32 buf (pos + 1) * 2) := by
  have hfc : msgpack_checked_flag_canon_p_typed flags = decide (flags % 2 = 1) := by
    unfold msgpack_checked_flag_canon_p_typed; rw [fmod_pos_eq flags 2 (by omega)]
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro b hb1 hb2; unfold msgpack_checked_container_children_typed; simp only [hb2, ↓reduceDIte]
  · intro b hb1 hb2; unfold msgpack_checked_container_children_typed
    simp only [show ¬ (b ≤ 143) by omega, hb2, ↓reduceDIte]
  · unfold msgpack_checked_container_children_typed
    simp only [show ¬ ((220 : Int) ≤ 143) by omega, show ¬ ((220 : Int) ≤ 159) by omega, ↓reduceDIte, hfc]
    by_cases hlt : end_ - pos < 3
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, read_be16_eq buf (pos + 1) (by omega) (by omega)]
      by_cases h1 : flags % 2 = 1 <;> by_cases h2 : be16 buf (pos + 1) < 16 <;> simp [h1, h2]
  · unfold msgpack_checked_container_children_typed
    simp only [show ¬ ((221 : Int) ≤ 143) by omega, show ¬ ((221 : Int) ≤ 159) by omega,
               show ¬ ((221 : Int) = 220) by omega, ↓reduceDIte, hfc]
    by_cases hlt : end_ - pos < 5
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, read_be32_eq buf (pos + 1) (by omega) (by omega)]
      by_cases h1 : flags % 2 = 1 <;> by_cases h2 : be32 buf (pos + 1) < 65536 <;> simp [h1, h2]
  · unfold msgpack_checked_container_children_typed
    simp only [show ¬ ((222 : Int) ≤ 143) by omega, show ¬ ((222 : Int) ≤ 159) by omega,
               show ¬ ((222 : Int) = 220) by omega, show ¬ ((222 : Int) = 221) by omega, ↓reduceDIte, hfc]
    by_cases hlt : end_ - pos < 3
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, read_be16_eq buf (pos + 1) (by omega) (by omega)]
      by_cases h1 : flags % 2 = 1 <;> by_cases h2 : be16 buf (pos + 1) < 16 <;> simp [h1, h2]
  · unfold msgpack_checked_container_children_typed
    simp only [show ¬ ((223 : Int) ≤ 143) by omega, show ¬ ((223 : Int) ≤ 159) by omega,
               show ¬ ((223 : Int) = 220) by omega, show ¬ ((223 : Int) = 221) by omega,
               show ¬ ((223 : Int) = 222) by omega, ↓reduceDIte, hfc]
    by_cases hlt : end_ - pos < 5
    · simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceDIte, ↓reduceIte, read_be32_eq buf (pos + 1) (by omega) (by omega)]
      by_cases h1 : flags % 2 = 1 <;> by_cases h2 : be32 buf (pos + 1) < 65536 <;> simp [h1, h2]

private theorem dite_in_res {P : Prop} [Decidable P] {a : P → Int} {b : ¬P → Int} {pos end_ : Int}
    (ha : ∀ h, (-8 ≤ a h ∧ a h ≤ -2) ∨ (pos < a h ∧ a h ≤ end_))
    (hb : ∀ h, (-8 ≤ b h ∧ b h ≤ -2) ∨ (pos < b h ∧ b h ≤ end_)) :
    let r := dite P a b
    (-8 ≤ r ∧ r ≤ -2) ∨ (pos < r ∧ r ≤ end_) := by
  by_cases h : P
  · simp only [h, ↓reduceDIte]; exact ha h
  · simp only [h, ↓reduceDIte]; exact hb h

theorem msgpack_scalar_progress_and_bounds (buf : List Int) (pos end_ b flags : Int)
    (hpos : 0 ≤ pos) (hlt : pos < end_) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    let r := msgpack_checked_validate_scalar_typed buf pos end_ b flags
    (-8 ≤ r ∧ r ≤ -2) ∨ (pos < r ∧ r ≤ end_) := by
  dsimp only
  have hsb : ∀ p slen, pos < p → p ≤ end_ → 0 ≤ slen →
      let r := msgpack_checked_validate_str_body_typed buf p end_ slen flags
      (-8 ≤ r ∧ r ≤ -2) ∨ (pos < r ∧ r ≤ end_) := by
    intro p slen hp0 hp1 hs0
    unfold msgpack_checked_validate_str_body_typed
    exact dite_in_res (fun _ => by omega) (fun h1 => dite_in_res (fun _ => by omega) (fun _ => by omega))
  unfold msgpack_checked_validate_scalar_typed
  apply dite_in_res
  · intro hlo; unfold msgpack_checked_validate_scalar_lo_typed
    have hg1 := get_u8_bounds buf (pos + 1)
    have hr16 := read_be16_bounds buf (pos + 1)
    have hr32 := read_be32_bounds buf (pos + 1)
    apply dite_in_res (fun _ => by omega)
    intro _; apply dite_in_res
    · intro hfs
      have hge : b ≥ 160 := by simp only [Bool.and_eq_true, decide_eq_true_eq] at hfs; exact hfs.1
      exact hsb (pos + 1) (b - 160) (by omega) (by omega) (by omega)
    · intro _; apply dite_in_res (fun _ => by omega)
      intro _; apply dite_in_res (fun _ => by omega)
      intro _; apply dite_in_res (fun _ => by omega)
      intro _; apply dite_in_res
      · intro _; exact dite_in_res (fun _ => by omega) (fun h2 => dite_in_res (fun _ => by omega) (fun h3 => by omega))
      · intro _; apply dite_in_res
        · intro _; exact dite_in_res (fun _ => by omega) (fun h2 => dite_in_res (fun _ => by omega) (fun _ => dite_in_res (fun _ => by omega) (fun h3 => by omega)))
        · intro _; apply dite_in_res
          · intro _; exact dite_in_res (fun _ => by omega) (fun h2 => dite_in_res (fun _ => by omega) (fun _ => dite_in_res (fun _ => by omega) (fun h3 => by omega)))
          · intro _; apply dite_in_res
            · intro _; exact dite_in_res (fun _ => by omega) (fun h2 => dite_in_res (fun _ => by omega) (fun _ => dite_in_res (fun _ => by omega) (fun h3 => by omega)))
            · intro _; apply dite_in_res
              · intro _; exact dite_in_res (fun _ => by omega) (fun h2 => dite_in_res (fun _ => by omega) (fun _ => dite_in_res (fun _ => by omega) (fun h3 => by omega)))
              · intro _; apply dite_in_res
                · intro _; exact dite_in_res (fun _ => by omega) (fun h2 => dite_in_res (fun _ => by omega) (fun _ => dite_in_res (fun _ => by omega) (fun h3 => by omega)))
                · intro _; apply dite_in_res
                  · intro _; exact dite_in_res (fun _ => by omega) (fun h2 => dite_in_res (fun _ => by omega) (fun _ => by omega))
                  · intro _; exact dite_in_res (fun _ => by omega) (fun h2 => dite_in_res (fun _ => by omega) (fun _ => by omega))
  · intro hhi; unfold msgpack_checked_validate_scalar_hi_typed
    have hg1 := get_u8_bounds buf (pos + 1)
    have hr16 := read_be16_bounds buf (pos + 1)
    have hr32 := read_be32_bounds buf (pos + 1)
    apply dite_in_res (fun _ => dite_in_res (fun _ => by omega) (fun h2 => dite_in_res (fun _ => by omega) (fun _ => by omega)))
    intro _; apply dite_in_res (fun _ => dite_in_res (fun _ => by omega) (fun h2 => dite_in_res (fun _ => by omega) (fun _ => by omega)))
    intro _; apply dite_in_res (fun _ => dite_in_res (fun _ => by omega) (fun h2 => dite_in_res (fun _ => by omega) (fun _ => by omega)))
    intro _; apply dite_in_res (fun _ => dite_in_res (fun _ => by omega) (fun h2 => dite_in_res (fun _ => by omega) (fun _ => by omega)))
    intro _; apply dite_in_res (fun _ => dite_in_res (fun _ => by omega) (fun h2 => dite_in_res (fun _ => by omega) (fun _ => by omega)))
    intro _; apply dite_in_res (fun _ => dite_in_res (fun _ => by omega) (fun h2 => dite_in_res (fun _ => by omega) (fun _ => by omega)))
    intro _; apply dite_in_res (fun _ => dite_in_res (fun _ => by omega) (fun h2 => dite_in_res (fun _ => by omega) (fun _ => by omega)))
    intro _; apply dite_in_res (fun _ => dite_in_res (fun _ => by omega) (fun h2 => dite_in_res (fun _ => by omega) (fun _ => by omega)))
    intro _; apply dite_in_res (fun _ => dite_in_res (fun _ => by omega) (fun h2 => by omega))
    intro _; apply dite_in_res (fun _ => dite_in_res (fun _ => by omega) (fun h2 => by omega))
    intro _; apply dite_in_res (fun _ => dite_in_res (fun _ => by omega) (fun h2 => by omega))
    intro _; apply dite_in_res (fun _ => dite_in_res (fun _ => by omega) (fun h2 => by omega))
    intro _; apply dite_in_res (fun _ => dite_in_res (fun _ => by omega) (fun h2 => by omega))
    intro _; apply dite_in_res (fun _ => dite_in_res (fun _ => by omega) (fun h2 => dite_in_res (fun _ => by omega) (fun _ => hsb (pos + 2) _ (by omega) (by omega) hg1.1)))
    intro _; apply dite_in_res (fun _ => dite_in_res (fun _ => by omega) (fun h2 => dite_in_res (fun _ => by omega) (fun _ => hsb (pos + 3) _ (by omega) (by omega) hr16.1)))
    intro _; apply dite_in_res (fun _ => dite_in_res (fun _ => by omega) (fun h2 => dite_in_res (fun _ => by omega) (fun _ => hsb (pos + 5) _ (by omega) (by omega) hr32.1)))
    intro _; omega

/-! ## Section 5: Direct `msgpack-validate-into` Soundness, Cleanliness & All Wrapper Error Propagation -/

private theorem clear_stack_top_clean (sp : Nat) :
    ∀ (stk : List Int),
      let stk' := msgpack_checked_clear_stack_top_typed stk (sp : Int) (by omega)
      aI64VecLenTyped stk' = aI64VecLenTyped stk ∧
      (∀ i, 1 ≤ i → i ≤ (sp : Int) → i < aI64VecLenTyped stk → aI64VecRefTyped stk' i = 0) ∧
      (∀ i, 0 ≤ i → (i = 0 ∨ (sp : Int) < i) → i < aI64VecLenTyped stk →
        aI64VecRefTyped stk' i = aI64VecRefTyped stk i) := by
  induction sp with
  | zero =>
    intro stk; dsimp only
    rw [msgpack_checked_clear_stack_top_typed]
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    exact ⟨trivial, fun i hi1 hi2 _ => by omega, fun _ _ _ _ => trivial⟩
  | succ k ih =>
    intro stk; dsimp only
    rw [msgpack_checked_clear_stack_top_typed]
    have hgt : ¬ ((Nat.succ k : Int) ≤ 0) := by omega
    simp only [hgt, ↓reduceDIte]
    have hreq : (Nat.succ k : Int) - 1 = (k : Int) := by omega
    rw [show msgpack_checked_clear_stack_top_typed
          (msgpack_checked_put_i64_typed stk (Nat.succ k : Int) 0) ((Nat.succ k : Int) - 1) (by omega) =
          msgpack_checked_clear_stack_top_typed
          (msgpack_checked_put_i64_typed stk (Nat.succ k : Int) 0) (k : Int) (by omega) from by congr 1]
    have hstep := ih (msgpack_checked_put_i64_typed stk (Nat.succ k : Int) 0)
    have hplen := put_i64_len stk (Nat.succ k : Int) 0
    refine ⟨by rw [hstep.1, hplen], fun i hi1 hi2 hilen => ?_, fun i hi0 hio hilen => ?_⟩
    · by_cases hik : i ≤ (k : Int)
      · exact hstep.2.1 i hi1 hik (by rw [hplen]; exact hilen)
      · have hieq : i = (Nat.succ k : Int) := by omega
        subst hieq
        rw [hstep.2.2 _ (by omega) (by omega) (by rw [hplen]; exact hilen),
            put_i64_eq stk _ 0 (by omega) hilen, i64Ref_set_same stk _ 0 (by omega) hilen]
    · rw [hstep.2.2 i hi0 (by omega) (by rw [hplen]; exact hilen)]
      unfold msgpack_checked_put_i64_typed
      by_cases hkb : ((decide ((Nat.succ k : Int) ≥ 0)) && (decide ((Nat.succ k : Int) < aI64VecLenTyped stk))) = true
      · simp only [hkb, ↓reduceDIte]
        exact i64Ref_set_ne stk _ i 0 (by omega) hi0 (by omega)
      · simp only [hkb, Bool.false_eq_true, ↓reduceDIte]

private theorem fail_clean_props (stk : List Int) (sp code : Int)
    (hlen1 : 1 ≤ aI64VecLenTyped stk)
    (hclean : ∀ i, 1 ≤ i → sp < i → i < aI64VecLenTyped stk → aI64VecRefTyped stk i = 0) :
    let stk' := msgpack_checked_fail_clean_typed stk sp code
    aI64VecLenTyped stk' = aI64VecLenTyped stk ∧
    aI64VecRefTyped stk' 0 = code ∧
    (∀ i, 1 ≤ i → i < aI64VecLenTyped stk' → aI64VecRefTyped stk' i = 0) := by
  dsimp only; unfold msgpack_checked_fail_clean_typed
  by_cases hsp : sp > 0
  · simp only [hsp, ↓reduceDIte]
    have hnat : sp = (sp.toNat : Int) := by omega
    have hcl := clear_stack_top_clean sp.toNat stk
    dsimp only at hcl
    rw [show msgpack_checked_clear_stack_top_typed stk sp (by omega) =
          msgpack_checked_clear_stack_top_typed stk (sp.toNat : Int) (by omega) from by congr 1]
    rw [put_i64_eq _ 0 code (by omega) (by rw [hcl.1]; omega)]
    refine ⟨by rw [i64Len_set, hcl.1], i64Ref_set_same _ 0 code (by omega) (by rw [hcl.1]; omega),
            fun i hi1 hilen => ?_⟩
    rw [i64Len_set, hcl.1] at hilen
    rw [i64Ref_set_ne _ 0 i code (by omega) (by omega) (by omega)]
    by_cases hisp : i ≤ (sp.toNat : Int)
    · exact hcl.2.1 i hi1 hisp hilen
    · rw [hcl.2.2 i (by omega) (by omega) hilen]; exact hclean i hi1 (by omega) hilen
  · simp only [hsp, ↓reduceDIte]
    have hcl := clear_stack_top_clean 0 stk
    dsimp only at hcl
    rw [show msgpack_checked_clear_stack_top_typed stk 0 (by omega) =
          msgpack_checked_clear_stack_top_typed stk ((0 : Nat) : Int) (by omega) from by congr 1]
    rw [put_i64_eq _ 0 code (by omega) (by rw [hcl.1]; omega)]
    refine ⟨by rw [i64Len_set, hcl.1], i64Ref_set_same _ 0 code (by omega) (by rw [hcl.1]; omega),
            fun i hi1 hilen => ?_⟩
    rw [i64Len_set, hcl.1] at hilen
    rw [i64Ref_set_ne _ 0 i code (by omega) (by omega) (by omega),
        hcl.2.2 i (by omega) (by omega) hilen]
    exact hclean i hi1 (by omega) hilen

private theorem unwind_stack_clean (sp : Nat) :
    ∀ (stk : List Int),
      1 ≤ aI64VecLenTyped stk →
      (sp : Int) < aI64VecLenTyped stk →
      (∀ i, 1 ≤ i → (sp : Int) < i → i < aI64VecLenTyped stk → aI64VecRefTyped stk i = 0) →
      let stk' := msgpack_checked_unwind_stack_typed stk (sp : Int) (by omega)
      let nsp := aI64VecRefTyped stk' 0
      aI64VecLenTyped stk' = aI64VecLenTyped stk ∧
      0 ≤ nsp ∧ nsp ≤ (sp : Int) ∧
      (∀ i, 1 ≤ i → nsp < i → i < aI64VecLenTyped stk' → aI64VecRefTyped stk' i = 0) := by
  induction sp with
  | zero =>
    intro stk hlen1 _ hclean; dsimp only
    rw [msgpack_checked_unwind_stack_typed]
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    rw [put_i64_eq stk 0 0 (by omega) (by omega)]
    refine ⟨i64Len_set stk 0 0, ?_, ?_, fun i hi1 higt hilen => ?_⟩
    · rw [i64Ref_set_same stk 0 0 (by omega) (by omega)]; omega
    · rw [i64Ref_set_same stk 0 0 (by omega) (by omega)]; omega
    · rw [i64Len_set] at hilen
      rw [i64Ref_set_ne stk 0 i 0 (by omega) (by omega) (by omega)]
      exact hclean i hi1 (by omega) hilen
  | succ k ih =>
    intro stk hlen1 hspb hclean; dsimp only
    rw [msgpack_checked_unwind_stack_typed]
    have hgt : ¬ ((Nat.succ k : Int) ≤ 0) := by omega
    simp only [hgt, ↓reduceDIte, get_i64_eq stk (Nat.succ k : Int) (by omega) hspb]
    by_cases hr : aI64VecRefTyped stk (Nat.succ k : Int) > 1
    · simp only [hr, ↓reduceDIte]
      rw [put_i64_eq stk (Nat.succ k : Int) _ (by omega) hspb,
          put_i64_eq _ 0 (Nat.succ k : Int) (by omega) (by rw [i64Len_set]; omega)]
      have hrc : aI64VecRefTyped (aI64VecSetTyped (aI64VecSetTyped stk (Nat.succ k : Int)
          (aI64VecRefTyped stk (Nat.succ k : Int) - 1)) 0 (Nat.succ k : Int)) 0 = (Nat.succ k : Int) :=
        i64Ref_set_same _ 0 _ (by omega) (by rw [i64Len_set]; omega)
      refine ⟨by rw [i64Len_set, i64Len_set], by rw [hrc]; omega, by rw [hrc]; omega, fun i hi1 higt hilen => ?_⟩
      rw [hrc] at higt; rw [i64Len_set, i64Len_set] at hilen
      rw [i64Ref_set_ne _ 0 i _ (by omega) (by omega) (by omega),
          i64Ref_set_ne stk _ i _ (by omega) (by omega) (by omega)]
      exact hclean i hi1 higt hilen
    · simp only [hr, ↓reduceDIte]
      rw [put_i64_eq stk (Nat.succ k : Int) 0 (by omega) hspb]
      have hreq : (Nat.succ k : Int) - 1 = (k : Int) := by omega
      rw [show msgpack_checked_unwind_stack_typed (aI64VecSetTyped stk (Nat.succ k : Int) 0) ((Nat.succ k : Int) - 1) (by omega) =
            msgpack_checked_unwind_stack_typed (aI64VecSetTyped stk (Nat.succ k : Int) 0) (k : Int) (by omega) from by congr 1]
      have hstep := ih (aI64VecSetTyped stk (Nat.succ k : Int) 0)
        (by rw [i64Len_set]; omega) (by rw [i64Len_set]; omega)
        (fun i hi1 higt hilen => by
          rw [i64Len_set] at hilen
          by_cases hieq : i = (Nat.succ k : Int)
          · subst hieq; exact i64Ref_set_same stk _ 0 (by omega) hspb
          · rw [i64Ref_set_ne stk _ i 0 (by omega) (by omega) hieq]; exact hclean i hi1 (by omega) hilen)
      exact ⟨by rw [hstep.1, i64Len_set], hstep.2.1, by omega, hstep.2.2.2⟩

private theorem val_item_next_bounds (buf : List Int) (pos end_ sp max_depth budget flags : Int)
    (hpos : 0 ≤ pos) (hlt : pos < end_) :
    let r := msgpack_checked_val_item_next_typed buf pos end_ sp max_depth budget flags
    (-8 ≤ r ∧ r ≤ -2) ∨ (pos < r ∧ r ≤ end_) := by
  dsimp only; unfold msgpack_checked_val_item_next_typed; dsimp only
  have hb := get_u8_bounds buf pos
  by_cases hc : msgpack_checked_container_byte_p_typed (msgpack_checked_get_u8_typed buf pos) = true
  · simp only [hc, ↓reduceDIte]
    have hcb : MsgpackContainerByte (msgpack_checked_get_u8_typed buf pos) :=
      (msgpack_format_byte_partition _ hb.1 hb.2).1.1 hc
    have hhl := (msgpack_format_byte_partition _ hb.1 hb.2).2 hcb
    have hhlpos : 1 ≤ msgpack_checked_container_hdr_len_typed (msgpack_checked_get_u8_typed buf pos) := by
      rw [hhl]; by_cases h1 : msgpack_checked_get_u8_typed buf pos ≤ 159
      · simp only [h1, ↓reduceIte]; omega
      · simp only [h1, ↓reduceIte]
        by_cases h2 : msgpack_checked_get_u8_typed buf pos = 220 ∨ msgpack_checked_get_u8_typed buf pos = 222
        · simp only [h2, ↓reduceIte]; omega
        · simp only [h2, ↓reduceIte]; omega
    have hcc : let c := msgpack_checked_container_children_typed buf pos end_ (msgpack_checked_get_u8_typed buf pos) flags
               (-8 ≤ c ∧ c ≤ -2) ∨ (0 ≤ c ∧ pos + msgpack_checked_container_hdr_len_typed (msgpack_checked_get_u8_typed buf pos) ≤ end_) := by
      dsimp only; rw [hhl]
      unfold msgpack_checked_container_children_typed; dsimp only
      have hr16 := read_be16_bounds buf (pos + 1)
      have hr32 := read_be32_bounds buf (pos + 1)
      rcases hcb with ⟨h1, h2⟩ | ⟨h1, h2⟩
      · by_cases hfm : msgpack_checked_get_u8_typed buf pos ≤ 143
        · simp only [hfm, ↓reduceDIte, show msgpack_checked_get_u8_typed buf pos ≤ 159 by omega, ↓reduceIte]; omega
        · simp only [hfm, h2, ↓reduceDIte, ↓reduceIte]; omega
      · simp only [show ¬ (msgpack_checked_get_u8_typed buf pos ≤ 143) by omega,
                   show ¬ (msgpack_checked_get_u8_typed buf pos ≤ 159) by omega, ↓reduceDIte, ↓reduceIte]
        by_cases h220 : msgpack_checked_get_u8_typed buf pos = 220
        · simp only [h220, ↓reduceDIte, true_or, ↓reduceIte]
          by_cases h3 : end_ - pos < 3
          · simp only [h3, ↓reduceDIte]; omega
          · simp only [h3, ↓reduceDIte]
            by_cases hca : (msgpack_checked_flag_canon_p_typed flags && decide (msgpack_checked_read_be16_typed buf (pos + 1) < 16)) = true
            · simp only [hca, ↓reduceDIte]; omega
            · simp only [hca, Bool.false_eq_true, ↓reduceDIte]; omega
        · by_cases h221 : msgpack_checked_get_u8_typed buf pos = 221
          · simp only [h221, show ¬ ((221 : Int) = 220) by omega, ↓reduceDIte, show ¬ ((221 : Int) = 220 ∨ (221 : Int) = 222) by omega, ↓reduceIte]
            by_cases h5 : end_ - pos < 5
            · simp only [h5, ↓reduceDIte]; omega
            · simp only [h5, ↓reduceDIte]
              by_cases hca : (msgpack_checked_flag_canon_p_typed flags && decide (msgpack_checked_read_be32_typed buf (pos + 1) < 65536)) = true
              · simp only [hca, ↓reduceDIte]; omega
              · simp only [hca, Bool.false_eq_true, ↓reduceDIte]; omega
          · by_cases h222 : msgpack_checked_get_u8_typed buf pos = 222
            · simp only [h222, show ¬ ((222 : Int) = 220) by omega, show ¬ ((222 : Int) = 221) by omega, ↓reduceDIte, or_true, ↓reduceIte]
              by_cases h3 : end_ - pos < 3
              · simp only [h3, ↓reduceDIte]; omega
              · simp only [h3, ↓reduceDIte]
                by_cases hca : (msgpack_checked_flag_canon_p_typed flags && decide (msgpack_checked_read_be16_typed buf (pos + 1) < 16)) = true
                · simp only [hca, ↓reduceDIte]; omega
                · simp only [hca, Bool.false_eq_true, ↓reduceDIte]; omega
            · simp only [h220, h221, h222, ↓reduceDIte, show ¬ (msgpack_checked_get_u8_typed buf pos = 220 ∨ msgpack_checked_get_u8_typed buf pos = 222) by omega, ↓reduceIte]
              by_cases h5 : end_ - pos < 5
              · simp only [h5, ↓reduceDIte]; omega
              · simp only [h5, ↓reduceDIte]
                by_cases hca : (msgpack_checked_flag_canon_p_typed flags && decide (msgpack_checked_read_be32_typed buf (pos + 1) < 65536)) = true
                · simp only [hca, ↓reduceDIte]; omega
                · simp only [hca, Bool.false_eq_true, ↓reduceDIte]; omega
    by_cases hneg : msgpack_checked_container_children_typed buf pos end_ (msgpack_checked_get_u8_typed buf pos) flags < 0
    · simp only [hneg, ↓reduceDIte]; omega
    · simp only [hneg, ↓reduceDIte]
      by_cases hdep : sp ≥ max_depth
      · simp only [hdep, ↓reduceDIte]; omega
      · simp only [hdep, ↓reduceDIte]
        by_cases hbud : msgpack_checked_container_children_typed buf pos end_ (msgpack_checked_get_u8_typed buf pos) flags > budget
        · simp only [hbud, ↓reduceDIte]; omega
        · simp only [hbud, ↓reduceDIte]
          dsimp only at hcc; omega
  · simp only [hc, ↓reduceDIte]
    exact msgpack_scalar_progress_and_bounds buf pos end_ (msgpack_checked_get_u8_typed buf pos) flags hpos hlt hb.1 hb.2

private theorem val_step_stk_props (buf : List Int) (pos end_ sp max_depth budget flags : Int) (stk : List Int)
    (hsp0 : 0 ≤ sp) (hspmd : sp ≤ max_depth) (hmdlen : max_depth + 1 ≤ aI64VecLenTyped stk)
    (hclean : ∀ i, 1 ≤ i → sp < i → i < aI64VecLenTyped stk → aI64VecRefTyped stk i = 0)
    (hok : 0 ≤ msgpack_checked_val_item_next_typed buf pos end_ sp max_depth budget flags) :
    let stk1 := msgpack_checked_val_step_stk_typed buf pos end_ sp flags stk
    let nsp := msgpack_checked_get_i64_typed stk1 0
    aI64VecLenTyped stk1 = aI64VecLenTyped stk ∧
    0 ≤ nsp ∧ nsp ≤ max_depth ∧
    (∀ i, 1 ≤ i → nsp < i → i < aI64VecLenTyped stk1 → aI64VecRefTyped stk1 i = 0) := by
  dsimp only; unfold msgpack_checked_val_step_stk_typed; dsimp only
  by_cases hc : msgpack_checked_container_byte_p_typed (msgpack_checked_get_u8_typed buf pos) = true
  · simp only [hc, ↓reduceDIte]
    by_cases hcp : msgpack_checked_container_children_typed buf pos end_ (msgpack_checked_get_u8_typed buf pos) flags > 0
    · simp only [hcp, ↓reduceDIte]
      have hsp_lt : sp < max_depth := by
        unfold msgpack_checked_val_item_next_typed at hok; dsimp only at hok
        simp only [hc, ↓reduceDIte, show ¬ (msgpack_checked_container_children_typed buf pos end_ (msgpack_checked_get_u8_typed buf pos) flags < 0) by omega] at hok
        by_cases hge : sp ≥ max_depth
        · simp only [hge, ↓reduceDIte] at hok; omega
        · omega
      rw [put_i64_eq stk (sp + 1) _ (by omega) (by omega),
          put_i64_eq _ 0 (sp + 1) (by omega) (by rw [i64Len_set]; omega),
          get_i64_eq _ 0 (by omega) (by rw [i64Len_set, i64Len_set]; omega),
          i64Ref_set_same _ 0 (sp + 1) (by omega) (by rw [i64Len_set]; omega)]
      refine ⟨by rw [i64Len_set, i64Len_set], by omega, by omega, fun i hi1 higt hilen => ?_⟩
      rw [i64Len_set, i64Len_set] at hilen
      rw [i64Ref_set_ne _ 0 i _ (by omega) (by omega) (by omega),
          i64Ref_set_ne stk (sp + 1) i _ (by omega) (by omega) (by omega)]
      exact hclean i hi1 (by omega) hilen
    · simp only [hcp, ↓reduceDIte]
      by_cases hspz : sp ≤ 0
      · simp only [hspz, ↓reduceDIte]
        rw [put_i64_eq stk 0 0 (by omega) (by omega),
            get_i64_eq _ 0 (by omega) (by rw [i64Len_set]; omega),
            i64Ref_set_same stk 0 0 (by omega) (by omega)]
        refine ⟨i64Len_set stk 0 0, by omega, by omega, fun i hi1 _ hilen => ?_⟩
        rw [i64Len_set] at hilen
        rw [i64Ref_set_ne stk 0 i 0 (by omega) (by omega) (by omega)]
        exact hclean i hi1 (by omega) hilen
      · simp only [hspz, ↓reduceDIte]
        have hnat : sp = (sp.toNat : Int) := by omega
        have hu := unwind_stack_clean sp.toNat stk (by omega) (by omega) (fun i hi1 higt hilen => hclean i hi1 (by omega) hilen)
        rw [show msgpack_checked_unwind_stack_typed stk sp (by omega) =
              msgpack_checked_unwind_stack_typed stk (sp.toNat : Int) (by omega) from by congr 1]
        have h1 : aI64VecLenTyped (msgpack_checked_unwind_stack_typed stk (sp.toNat : Int) (by omega)) = aI64VecLenTyped stk := hu.1
        rw [get_i64_eq _ 0 (by omega) (by rw [h1]; omega)]
        exact ⟨h1, hu.2.1, by omega, hu.2.2.2⟩
  · simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    by_cases hspz : sp ≤ 0
    · simp only [hspz, ↓reduceDIte]
      rw [put_i64_eq stk 0 0 (by omega) (by omega),
          get_i64_eq _ 0 (by omega) (by rw [i64Len_set]; omega),
          i64Ref_set_same stk 0 0 (by omega) (by omega)]
      refine ⟨i64Len_set stk 0 0, by omega, by omega, fun i hi1 _ hilen => ?_⟩
      rw [i64Len_set] at hilen
      rw [i64Ref_set_ne stk 0 i 0 (by omega) (by omega) (by omega)]
      exact hclean i hi1 (by omega) hilen
    · simp only [hspz, ↓reduceDIte]
      have hnat : sp = (sp.toNat : Int) := by omega
      have hu := unwind_stack_clean sp.toNat stk (by omega) (by omega) (fun i hi1 higt hilen => hclean i hi1 (by omega) hilen)
      rw [show msgpack_checked_unwind_stack_typed stk sp (by omega) =
            msgpack_checked_unwind_stack_typed stk (sp.toNat : Int) (by omega) from by congr 1]
      have h1 : aI64VecLenTyped (msgpack_checked_unwind_stack_typed stk (sp.toNat : Int) (by omega)) = aI64VecLenTyped stk := hu.1
      rw [get_i64_eq _ 0 (by omega) (by rw [h1]; omega)]
      exact ⟨h1, hu.2.1, by omega, hu.2.2.2⟩

theorem msgpack_val_loop_sound_and_clean (rem : Nat) :
    ∀ (buf : List Int) (pos end_ sp max_depth budget flags : Int) (is_stream : Bool) (stk : List Int),
      0 ≤ pos → pos ≤ end_ → end_ ≤ aU8VecLenTyped buf →
      0 ≤ sp → sp ≤ max_depth → max_depth + 1 ≤ aI64VecLenTyped stk →
      (∀ i, 1 ≤ i → sp < i → i < aI64VecLenTyped stk → aI64VecRefTyped stk i = 0) →
      let stk' := msgpack_checked_val_loop_typed buf pos end_ sp max_depth budget flags is_stream stk (rem : Int) (by omega)
      aI64VecLenTyped stk' = aI64VecLenTyped stk ∧
      (∀ i, 1 ≤ i → i < aI64VecLenTyped stk' → aI64VecRefTyped stk' i = 0) ∧
      ((-8 ≤ aI64VecRefTyped stk' 0 ∧ aI64VecRefTyped stk' 0 ≤ -2) ∨
       (pos < aI64VecRefTyped stk' 0 ∧ aI64VecRefTyped stk' 0 ≤ end_)) := by
  induction rem with
  | zero =>
    intro buf pos end_ sp max_depth budget flags is_stream stk _ _ _ hsp0 hspmd hmdlen hclean
    dsimp only; rw [msgpack_checked_val_loop_typed]
    by_cases hge : pos ≥ end_
    · simp only [hge, ↓reduceDIte]
      have hf := fail_clean_props stk sp (-2) (by omega) hclean
      exact ⟨hf.1, hf.2.2, Or.inl (by rw [hf.2.1]; omega)⟩
    · simp only [hge, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
      have hf := fail_clean_props stk sp (-2) (by omega) hclean
      exact ⟨hf.1, hf.2.2, Or.inl (by rw [hf.2.1]; omega)⟩
  | succ r ih =>
    intro buf pos end_ sp max_depth budget flags is_stream stk hpos hle hend hsp0 hspmd hmdlen hclean
    dsimp only; rw [msgpack_checked_val_loop_typed]
    by_cases hge : pos ≥ end_
    · simp only [hge, ↓reduceDIte]
      have hf := fail_clean_props stk sp (-2) (by omega) hclean
      exact ⟨hf.1, hf.2.2, Or.inl (by rw [hf.2.1]; omega)⟩
    · have hrgt : ¬ ((Nat.succ r : Int) ≤ 0) := by omega
      simp only [hge, hrgt, ↓reduceDIte]
      have hnb := val_item_next_bounds buf pos end_ sp max_depth budget flags hpos (by omega)
      dsimp only at hnb
      by_cases hneg : msgpack_checked_val_item_next_typed buf pos end_ sp max_depth budget flags < 0
      · simp only [hneg, ↓reduceDIte]
        have hf := fail_clean_props stk sp (msgpack_checked_val_item_next_typed buf pos end_ sp max_depth budget flags) (by omega) hclean
        exact ⟨hf.1, hf.2.2, Or.inl (by rw [hf.2.1]; omega)⟩
      · simp only [hneg, ↓reduceDIte]
        have hnpos_rng : pos < msgpack_checked_val_item_next_typed buf pos end_ sp max_depth budget flags ∧
            msgpack_checked_val_item_next_typed buf pos end_ sp max_depth budget flags ≤ end_ := by omega
        have hst := val_step_stk_props buf pos end_ sp max_depth budget flags stk hsp0 hspmd hmdlen hclean (by omega)
        dsimp only at hst
        have hreq : (Nat.succ r : Int) - 1 = (r : Int) := by omega
        by_cases hnsp : msgpack_checked_get_i64_typed (msgpack_checked_val_step_stk_typed buf pos end_ sp flags stk) 0 > 0
        · simp only [hnsp, ↓reduceDIte]
          rw [show msgpack_checked_val_loop_typed buf (msgpack_checked_val_item_next_typed buf pos end_ sp max_depth budget flags) end_
                (msgpack_checked_get_i64_typed (msgpack_checked_val_step_stk_typed buf pos end_ sp flags stk) 0) max_depth
                (msgpack_checked_val_next_budget_typed buf pos end_ budget flags) flags is_stream
                (msgpack_checked_val_step_stk_typed buf pos end_ sp flags stk) ((Nat.succ r : Int) - 1) (by omega) =
                msgpack_checked_val_loop_typed buf (msgpack_checked_val_item_next_typed buf pos end_ sp max_depth budget flags) end_
                (msgpack_checked_get_i64_typed (msgpack_checked_val_step_stk_typed buf pos end_ sp flags stk) 0) max_depth
                (msgpack_checked_val_next_budget_typed buf pos end_ budget flags) flags is_stream
                (msgpack_checked_val_step_stk_typed buf pos end_ sp flags stk) (r : Int) (by omega) from by congr 1]
          have hrec := ih buf (msgpack_checked_val_item_next_typed buf pos end_ sp max_depth budget flags) end_
            (msgpack_checked_get_i64_typed (msgpack_checked_val_step_stk_typed buf pos end_ sp flags stk) 0) max_depth
            (msgpack_checked_val_next_budget_typed buf pos end_ budget flags) flags is_stream
            (msgpack_checked_val_step_stk_typed buf pos end_ sp flags stk)
            (by omega) hnpos_rng.2 hend hst.2.1 hst.2.2.1 (by rw [hst.1]; omega) hst.2.2.2
          refine ⟨by rw [hrec.1, hst.1], hrec.2.1, ?_⟩
          rcases hrec.2.2 with he | hp
          · exact Or.inl he
          · exact Or.inr ⟨by omega, hp.2⟩
        · simp only [hnsp, ↓reduceDIte]
          have hnsp0 : msgpack_checked_get_i64_typed (msgpack_checked_val_step_stk_typed buf pos end_ sp flags stk) 0 = 0 := by omega
          by_cases hns : (!is_stream) = true
          · simp only [hns, ↓reduceDIte]
            rw [put_i64_eq _ 0 _ (by omega) (by rw [hst.1]; omega)]
            refine ⟨by rw [i64Len_set, hst.1], fun i hi1 hilen => ?_,
                    Or.inr (by rw [i64Ref_set_same _ 0 _ (by omega) (by rw [hst.1]; omega)]; exact hnpos_rng)⟩
            rw [i64Len_set] at hilen
            rw [i64Ref_set_ne _ 0 i _ (by omega) (by omega) (by omega)]
            exact hst.2.2.2 i hi1 (by omega) hilen
          · simp only [hns, Bool.false_eq_true, ↓reduceDIte]
            by_cases heq : msgpack_checked_val_item_next_typed buf pos end_ sp max_depth budget flags = end_
            · simp only [heq, ↓reduceDIte]
              rw [put_i64_eq _ 0 end_ (by omega) (by rw [hst.1]; omega)]
              refine ⟨by rw [i64Len_set, hst.1], fun i hi1 hilen => ?_,
                      Or.inr (by rw [i64Ref_set_same _ 0 end_ (by omega) (by rw [hst.1]; omega)]; omega)⟩
              rw [i64Len_set] at hilen
              rw [i64Ref_set_ne _ 0 i end_ (by omega) (by omega) (by omega)]
              exact hst.2.2.2 i hi1 (by omega) hilen
            · simp only [heq, ↓reduceDIte]
              by_cases hbl : budget ≤ 0
              · simp only [hbl, ↓reduceDIte]
                rw [put_i64_eq _ 0 (-5) (by omega) (by rw [hst.1]; omega)]
                refine ⟨by rw [i64Len_set, hst.1], fun i hi1 hilen => ?_,
                        Or.inl (by rw [i64Ref_set_same _ 0 (-5) (by omega) (by rw [hst.1]; omega)]; omega)⟩
                rw [i64Len_set] at hilen
                rw [i64Ref_set_ne _ 0 i (-5) (by omega) (by omega) (by omega)]
                exact hst.2.2.2 i hi1 (by omega) hilen
              · simp only [hbl, ↓reduceDIte]
                rw [show msgpack_checked_val_loop_typed buf (msgpack_checked_val_item_next_typed buf pos end_ sp max_depth budget flags) end_
                      0 max_depth (budget - 1) flags true (msgpack_checked_val_step_stk_typed buf pos end_ sp flags stk) ((Nat.succ r : Int) - 1) (by omega) =
                      msgpack_checked_val_loop_typed buf (msgpack_checked_val_item_next_typed buf pos end_ sp max_depth budget flags) end_
                      0 max_depth (budget - 1) flags true (msgpack_checked_val_step_stk_typed buf pos end_ sp flags stk) (r : Int) (by omega) from by congr 1]
                have hrec := ih buf (msgpack_checked_val_item_next_typed buf pos end_ sp max_depth budget flags) end_ 0 max_depth (budget - 1) flags true
                  (msgpack_checked_val_step_stk_typed buf pos end_ sp flags stk)
                  (by omega) hnpos_rng.2 hend (by omega) (by omega) (by rw [hst.1]; omega)
                  (fun i hi1 higt hilen => hst.2.2.2 i hi1 (by omega) hilen)
                refine ⟨by rw [hrec.1, hst.1], hrec.2.1, ?_⟩
                rcases hrec.2.2 with he | hp
                · exact Or.inl he
                · exact Or.inr ⟨by omega, hp.2⟩

/-- Direct soundness + stack-cleanliness preservation theorem on `msgpack-validate-into`. -/
theorem msgpack_validate_into_sound_and_clean (buf : List Int) (pos end_ max_depth max_items flags : Int)
    (stk : List Int)
    (hlen1 : 1 ≤ aI64VecLenTyped stk)
    (hclean : ∀ i, 1 ≤ i → i < aI64VecLenTyped stk → aI64VecRefTyped stk i = 0) :
    let stk' := msgpack_checked_msgpack_validate_into_typed buf pos end_ max_depth max_items flags stk
    let rc := msgpack_checked_msgpack_stack_rc_typed stk'
    aI64VecLenTyped stk' = aI64VecLenTyped stk ∧
    (∀ i, 1 ≤ i → i < aI64VecLenTyped stk' → aI64VecRefTyped stk' i = 0) ∧
    ((-8 ≤ rc ∧ rc ≤ -1) ∨ (pos < rc ∧ rc ≤ end_ ∧ 0 ≤ pos ∧ end_ ≤ aU8VecLenTyped buf)) := by
  dsimp only; unfold msgpack_checked_msgpack_validate_into_typed; dsimp only
  have hbad_case : ∀ (code : Int), -8 ≤ code → code ≤ -1 →
      let stk' := msgpack_checked_put_i64_typed stk 0 code
      let rc := msgpack_checked_msgpack_stack_rc_typed stk'
      aI64VecLenTyped stk' = aI64VecLenTyped stk ∧
      (∀ i, 1 ≤ i → i < aI64VecLenTyped stk' → aI64VecRefTyped stk' i = 0) ∧
      ((-8 ≤ rc ∧ rc ≤ -1) ∨ (pos < rc ∧ rc ≤ end_ ∧ 0 ≤ pos ∧ end_ ≤ aU8VecLenTyped buf)) := by
    intro code hc1 hc2; dsimp only
    rw [put_i64_eq stk 0 code (by omega) (by omega)]
    unfold msgpack_checked_msgpack_stack_rc_typed
    simp only [show aI64VecLenTyped (aI64VecSetTyped stk 0 code) ≥ 1 by rw [i64Len_set]; omega, ↓reduceDIte,
               i64Ref_set_same stk 0 code (by omega) (by omega)]
    refine ⟨i64Len_set stk 0 code, fun i hi1 hilen => ?_, Or.inl ⟨hc1, hc2⟩⟩
    rw [i64Len_set] at hilen
    rw [i64Ref_set_ne stk 0 i code (by omega) (by omega) (by omega)]
    exact hclean i hi1 hilen
  by_cases hcond : (if _h : pos < 0 then true
                    else if _h : end_ < pos then true
                    else if _h : end_ > aU8VecLenTyped buf then true
                    else if _h : msgpack_checked_msgpack_stack_len_typed max_depth < 1 then true
                    else if _h : aI64VecLenTyped stk < msgpack_checked_msgpack_stack_len_typed max_depth then true
                    else if _h : max_items ≤ 0 then true
                    else !msgpack_checked_flags_valid_p_typed flags) = true
  · simp only [hcond, ↓reduceDIte]; exact hbad_case (-1) (by omega) (by omega)
  · simp only [hcond, Bool.false_eq_true, ↓reduceDIte]
    have hok' : 0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf ∧
                1 ≤ msgpack_checked_msgpack_stack_len_typed max_depth ∧
                msgpack_checked_msgpack_stack_len_typed max_depth ≤ aI64VecLenTyped stk ∧
                0 < max_items ∧ msgpack_checked_flags_valid_p_typed flags = true := by
      apply Classical.byContradiction; intro hc; apply hcond
      by_cases h1 : pos < 0; · simp only [h1, ↓reduceDIte]
      simp only [h1, ↓reduceDIte]
      by_cases h2 : end_ < pos; · simp only [h2, ↓reduceDIte]
      simp only [h2, ↓reduceDIte]
      by_cases h3 : end_ > aU8VecLenTyped buf; · simp only [h3, ↓reduceDIte]
      simp only [h3, ↓reduceDIte]
      by_cases h4 : msgpack_checked_msgpack_stack_len_typed max_depth < 1; · simp only [h4, ↓reduceDIte]
      simp only [h4, ↓reduceDIte]
      by_cases h5 : aI64VecLenTyped stk < msgpack_checked_msgpack_stack_len_typed max_depth; · simp only [h5, ↓reduceDIte]
      simp only [h5, ↓reduceDIte]
      by_cases h6 : max_items ≤ 0; · simp only [h6, ↓reduceDIte]
      simp only [h6, ↓reduceDIte]
      have h7 : msgpack_checked_flags_valid_p_typed flags = false := by
        rw [Bool.eq_false_iff]; intro ht; apply hc; exact ⟨by omega, by omega, by omega, by omega, by omega, by omega, ht⟩
      simp only [h7, Bool.not_false]
    by_cases heq : pos = end_
    · have h := hbad_case (-2) (by omega) (by omega)
      simp only [heq, ↓reduceDIte] at h ⊢; exact h
    · simp only [heq, ↓reduceDIte]
      have hsl := (msgpack_stack_len_and_new_exact max_depth).1
      have hmd : 0 ≤ max_depth ∧ max_depth ≤ 1024 := by
        by_cases hm : 0 ≤ max_depth ∧ max_depth ≤ 1024
        · exact hm
        · rw [hsl, ite_eq_right_iff.2 (fun hc => False.elim (hm hc))] at hok'; omega
      have hmdlen : max_depth + 1 ≤ aI64VecLenTyped stk := by
        rw [hsl, ite_eq_left_iff.2 (fun hc => False.elim (hc hmd))] at hok'; omega
      have hnat : end_ - pos = ((end_ - pos).toNat : Int) := by omega
      rw [show msgpack_checked_val_loop_typed buf pos end_ 0 max_depth (max_items - 1) flags false stk (end_ - pos) (by omega) =
            msgpack_checked_val_loop_typed buf pos end_ 0 max_depth (max_items - 1) flags false stk ((end_ - pos).toNat : Int) (by omega) from by congr 1]
      have hvl := msgpack_val_loop_sound_and_clean (end_ - pos).toNat buf pos end_ 0 max_depth (max_items - 1) flags false stk
        hok'.1 hok'.2.1 hok'.2.2.1 (by omega) hmd.1 hmdlen (fun i hi1 _ hilen => hclean i hi1 hilen)
      dsimp only at hvl
      unfold msgpack_checked_msgpack_stack_rc_typed
      simp only [show aI64VecLenTyped _ ≥ 1 by rw [hvl.1]; omega, ↓reduceDIte]
      refine ⟨hvl.1, hvl.2.1, ?_⟩
      rcases hvl.2.2 with he | hp
      · exact Or.inl ⟨he.1, by omega⟩
      · exact Or.inr ⟨hp.1, hp.2, hok'.1, hok'.2.2.1⟩

/-- Exact `-1` on invalid bounds/limits/flags/stack and `-2` on empty span `pos = end_`. -/
theorem msgpack_err_into_bounds_and_eof (buf : List Int) (pos end_ max_depth max_items flags : Int) (stk : List Int)
    (hlen1 : 1 ≤ aI64VecLenTyped stk) :
    ((pos < 0 ∨ end_ < pos ∨ end_ > aU8VecLenTyped buf ∨ max_depth < 0 ∨ max_depth > 1024 ∨
      aI64VecLenTyped stk < max_depth + 1 ∨ max_items ≤ 0 ∨ flags < 0 ∨ flags > 7) →
      msgpack_checked_msgpack_stack_rc_typed
        (msgpack_checked_msgpack_validate_into_typed buf pos end_ max_depth max_items flags stk) = -1) ∧
    ((0 ≤ pos ∧ pos = end_ ∧ end_ ≤ aU8VecLenTyped buf ∧ 0 ≤ max_depth ∧ max_depth ≤ 1024 ∧
      max_depth + 1 ≤ aI64VecLenTyped stk ∧ 0 < max_items ∧ 0 ≤ flags ∧ flags ≤ 7) →
      msgpack_checked_msgpack_stack_rc_typed
        (msgpack_checked_msgpack_validate_into_typed buf pos end_ max_depth max_items flags stk) = -2) := by
  have hsl := (msgpack_stack_len_and_new_exact max_depth).1
  have hfv := msgpack_flags_exact.2.2.2.2.1 flags
  refine ⟨?_, ?_⟩
  · intro hbad; unfold msgpack_checked_msgpack_validate_into_typed; dsimp only
    have hcond : (if _h : pos < 0 then true
                  else if _h : end_ < pos then true
                  else if _h : end_ > aU8VecLenTyped buf then true
                  else if _h : msgpack_checked_msgpack_stack_len_typed max_depth < 1 then true
                  else if _h : aI64VecLenTyped stk < msgpack_checked_msgpack_stack_len_typed max_depth then true
                  else if _h : max_items ≤ 0 then true
                  else !msgpack_checked_flags_valid_p_typed flags) = true := by
      by_cases h1 : pos < 0; · simp only [h1, ↓reduceDIte]
      simp only [h1, ↓reduceDIte]
      by_cases h2 : end_ < pos; · simp only [h2, ↓reduceDIte]
      simp only [h2, ↓reduceDIte]
      by_cases h3 : end_ > aU8VecLenTyped buf; · simp only [h3, ↓reduceDIte]
      simp only [h3, ↓reduceDIte]
      by_cases h4 : msgpack_checked_msgpack_stack_len_typed max_depth < 1; · simp only [h4, ↓reduceDIte]
      simp only [h4, ↓reduceDIte]
      have hmd : 0 ≤ max_depth ∧ max_depth ≤ 1024 := by
        by_cases hm : 0 ≤ max_depth ∧ max_depth ≤ 1024
        · exact hm
        · rw [hsl, ite_eq_right_iff.2 (fun hc => False.elim (hm hc))] at h4; omega
      have hneed : msgpack_checked_msgpack_stack_len_typed max_depth = max_depth + 1 := by
        rw [hsl, ite_eq_left_iff.2 (fun hc => False.elim (hc hmd))]
      rw [hneed]
      by_cases h5 : aI64VecLenTyped stk < max_depth + 1; · simp only [h5, ↓reduceDIte]
      simp only [h5, ↓reduceDIte]
      by_cases h6 : max_items ≤ 0; · simp only [h6, ↓reduceDIte]
      simp only [h6, ↓reduceDIte]
      have h7 : msgpack_checked_flags_valid_p_typed flags = false := by
        rw [Bool.eq_false_iff]; intro ht; rw [hfv] at ht; omega
      simp only [h7, Bool.not_false]
    simp only [hcond, ↓reduceDIte]
    rw [put_i64_eq stk 0 (-1) (by omega) (by omega)]
    unfold msgpack_checked_msgpack_stack_rc_typed
    simp only [show aI64VecLenTyped (aI64VecSetTyped stk 0 (-1)) ≥ 1 by rw [i64Len_set]; omega, ↓reduceDIte,
               i64Ref_set_same stk 0 (-1) (by omega) (by omega)]
  · intro ⟨h1, h2, h3, h4, h5, h6, h7, h8, h9⟩; unfold msgpack_checked_msgpack_validate_into_typed; dsimp only
    have hneed : msgpack_checked_msgpack_stack_len_typed max_depth = max_depth + 1 := by
      rw [hsl, ite_eq_left_iff.2 (fun hc => False.elim (hc ⟨h4, h5⟩))]
    have hfl : msgpack_checked_flags_valid_p_typed flags = true := hfv.2 ⟨h8, h9⟩
    have hcond : (if _h : pos < 0 then true
                  else if _h : end_ < pos then true
                  else if _h : end_ > aU8VecLenTyped buf then true
                  else if _h : msgpack_checked_msgpack_stack_len_typed max_depth < 1 then true
                  else if _h : aI64VecLenTyped stk < msgpack_checked_msgpack_stack_len_typed max_depth then true
                  else if _h : max_items ≤ 0 then true
                  else !msgpack_checked_flags_valid_p_typed flags) = false := by
      rw [hneed, hfl]
      simp only [show ¬ (pos < 0) by omega, show ¬ (end_ < pos) by omega, show ¬ (end_ > aU8VecLenTyped buf) by omega,
                 show ¬ (max_depth + 1 < 1) by omega, show ¬ (aI64VecLenTyped stk < max_depth + 1) by omega,
                 show ¬ (max_items ≤ 0) by omega, Bool.not_true, ↓reduceDIte]
    simp only [hcond, Bool.false_eq_true, ↓reduceDIte]; simp only [h2, ↓reduceDIte]
    rw [put_i64_eq stk 0 (-2) (by omega) (by omega)]
    unfold msgpack_checked_msgpack_stack_rc_typed
    simp only [show aI64VecLenTyped (aI64VecSetTyped stk 0 (-2)) ≥ 1 by rw [i64Len_set]; omega, ↓reduceDIte,
               i64Ref_set_same stk 0 (-2) (by omega) (by omega)]

/-- Exact `-4` max-depth rejection and `-5` max-item budget rejection (including O(1) `map32(0xffffffff)` / `array32(0xffffffff)` bombs). -/
theorem msgpack_err_depth_and_budget_exact (buf : List Int) (pos end_ sp max_depth budget flags : Int)
    (hpos : 0 ≤ pos) (hend : end_ ≤ aU8VecLenTyped buf) :
    (pos < end_ → sp ≥ max_depth →
      aU8VecRefTyped buf pos = 144 →
      msgpack_checked_val_item_next_typed buf pos end_ sp max_depth budget flags = -4) ∧
    (pos + 5 ≤ end_ → sp < max_depth → budget < 8589934590 →
      aU8VecRefTyped buf pos = 223 → be32 buf (pos + 1) = 4294967295 →
      msgpack_checked_val_item_next_typed buf pos end_ sp max_depth budget flags = -5) ∧
    (pos + 5 ≤ end_ → sp < max_depth → budget < 4294967295 →
      aU8VecRefTyped buf pos = 221 → be32 buf (pos + 1) = 4294967295 →
      msgpack_checked_val_item_next_typed buf pos end_ sp max_depth budget flags = -5) ∧
    (pos + 5 ≤ end_ → 1 ≤ max_depth → max_depth ≤ 1024 → 1 ≤ budget → budget < 8589934590 →
      0 ≤ flags → flags ≤ 7 →
      aU8VecRefTyped buf pos = 223 → be32 buf (pos + 1) = 4294967295 →
      ∀ stk, max_depth + 1 ≤ aI64VecLenTyped stk →
        msgpack_checked_msgpack_stack_rc_typed
          (msgpack_checked_msgpack_validate_into_typed buf pos end_ max_depth budget flags stk) = -5) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hlt hsp hb; unfold msgpack_checked_val_item_next_typed; dsimp only
    rw [get_u8_eq buf pos hpos (by omega), hb]
    have hcb : msgpack_checked_container_byte_p_typed 144 = true := by decide
    have hcc : msgpack_checked_container_children_typed buf pos end_ 144 flags = 0 :=
      (msgpack_err_container_canon_and_eof_exact buf pos end_ flags hpos hend).2.1 144 (by omega) (by omega)
    simp only [hcb, hcc, show ¬ ((0 : Int) < 0) by omega, hsp, ↓reduceDIte]
  · intro h5 hsp hbud hb hbe; unfold msgpack_checked_val_item_next_typed; dsimp only
    rw [get_u8_eq buf pos hpos (by omega), hb]
    have hcb : msgpack_checked_container_byte_p_typed 223 = true := by decide
    have hcc : msgpack_checked_container_children_typed buf pos end_ 223 flags = 8589934590 := by
      rw [(msgpack_err_container_canon_and_eof_exact buf pos end_ flags hpos hend).2.2.2.2.2, hbe]
      simp only [show ¬ (end_ - pos < 5) by omega, show ¬ (flags % 2 = 1 ∧ (4294967295 : Int) < 65536) by omega, ↓reduceIte]
      omega
    simp only [hcb, hcc, show ¬ ((8589934590 : Int) < 0) by omega, show ¬ (sp ≥ max_depth) by omega,
               show (8589934590 : Int) > budget by omega, ↓reduceDIte]
  · intro h5 hsp hbud hb hbe; unfold msgpack_checked_val_item_next_typed; dsimp only
    rw [get_u8_eq buf pos hpos (by omega), hb]
    have hcb : msgpack_checked_container_byte_p_typed 221 = true := by decide
    have hcc : msgpack_checked_container_children_typed buf pos end_ 221 flags = 4294967295 := by
      rw [(msgpack_err_container_canon_and_eof_exact buf pos end_ flags hpos hend).2.2.2.1, hbe]
      simp only [show ¬ (end_ - pos < 5) by omega, show ¬ (flags % 2 = 1 ∧ (4294967295 : Int) < 65536) by omega, ↓reduceIte]
    simp only [hcb, hcc, show ¬ ((4294967295 : Int) < 0) by omega, show ¬ (sp ≥ max_depth) by omega,
               show (4294967295 : Int) > budget by omega, ↓reduceDIte]
  · intro h5 hmd1 hmd2 hb1 hb2 hf1 hf2 hb hbe stk hstk
    unfold msgpack_checked_msgpack_validate_into_typed; dsimp only
    have hneed : msgpack_checked_msgpack_stack_len_typed max_depth = max_depth + 1 := by
      rw [(msgpack_stack_len_and_new_exact max_depth).1, ite_eq_left_iff.2 (fun hc => False.elim (hc ⟨by omega, hmd2⟩))]
    have hfl : msgpack_checked_flags_valid_p_typed flags = true := (msgpack_flags_exact.2.2.2.2.1 flags).2 ⟨hf1, hf2⟩
    have hcond : (if _h : pos < 0 then true
                  else if _h : end_ < pos then true
                  else if _h : end_ > aU8VecLenTyped buf then true
                  else if _h : msgpack_checked_msgpack_stack_len_typed max_depth < 1 then true
                  else if _h : aI64VecLenTyped stk < msgpack_checked_msgpack_stack_len_typed max_depth then true
                  else if _h : budget ≤ 0 then true
                  else !msgpack_checked_flags_valid_p_typed flags) = false := by
      rw [hneed, hfl]
      simp only [show ¬ (pos < 0) by omega, show ¬ (end_ < pos) by omega, show ¬ (end_ > aU8VecLenTyped buf) by omega,
                 show ¬ (max_depth + 1 < 1) by omega, show ¬ (aI64VecLenTyped stk < max_depth + 1) by omega,
                 show ¬ (budget ≤ 0) by omega, Bool.not_true, ↓reduceDIte]
    simp only [hcond, Bool.false_eq_true, show ¬ (pos = end_) by omega, ↓reduceDIte]
    rw [msgpack_checked_val_loop_typed]
    simp only [show ¬ (pos ≥ end_) by omega, show ¬ (end_ - pos ≤ 0) by omega, ↓reduceDIte]
    have hitem : msgpack_checked_val_item_next_typed buf pos end_ 0 max_depth (budget - 1) flags = -5 := by
      unfold msgpack_checked_val_item_next_typed; dsimp only
      rw [get_u8_eq buf pos hpos (by omega), hb]
      have hcb : msgpack_checked_container_byte_p_typed 223 = true := by decide
      have hcc : msgpack_checked_container_children_typed buf pos end_ 223 flags = 8589934590 := by
        rw [(msgpack_err_container_canon_and_eof_exact buf pos end_ flags hpos hend).2.2.2.2.2, hbe]
        simp only [show ¬ (end_ - pos < 5) by omega, show ¬ (flags % 2 = 1 ∧ (4294967295 : Int) < 65536) by omega, ↓reduceIte]
        omega
      simp only [hcb, hcc, show ¬ ((8589934590 : Int) < 0) by omega, show ¬ ((0 : Int) ≥ max_depth) by omega,
                 show (8589934590 : Int) > budget - 1 by omega, ↓reduceDIte]
    simp only [hitem, show (-5 : Int) < 0 by omega, ↓reduceDIte]
    unfold msgpack_checked_fail_clean_typed
    simp only [show ¬ ((0 : Int) > 0) by omega, ↓reduceDIte]
    rw [msgpack_checked_clear_stack_top_typed]
    simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
    rw [put_i64_eq stk 0 (-5) (by omega) (by omega)]
    unfold msgpack_checked_msgpack_stack_rc_typed
    simp only [show aI64VecLenTyped (aI64VecSetTyped stk 0 (-5)) ≥ 1 by rw [i64Len_set]; omega, ↓reduceDIte,
               i64Ref_set_same stk 0 (-5) (by omega) (by omega)]

/-- Exhaustive wrapper error propagation (`validate-exact`, `validate-strict`, `validate-checked`, `valid?`) and trailing-byte `-9` pinning. -/
theorem msgpack_err_exact_trailing_and_propagation (buf : List Int) (pos end_ max_depth max_items flags : Int) :
    (msgpack_checked_msgpack_validate_value_typed buf pos end_ max_depth max_items flags < 0 →
      msgpack_checked_msgpack_validate_exact_typed buf pos end_ max_depth max_items flags =
        msgpack_checked_msgpack_validate_value_typed buf pos end_ max_depth max_items flags) ∧
    (0 ≤ msgpack_checked_msgpack_validate_value_typed buf pos end_ max_depth max_items flags →
      msgpack_checked_msgpack_validate_value_typed buf pos end_ max_depth max_items flags ≠ end_ →
      msgpack_checked_msgpack_validate_exact_typed buf pos end_ max_depth max_items flags = -9) ∧
    (msgpack_checked_msgpack_validate_value_typed buf pos end_ max_depth max_items flags = end_ →
      0 ≤ end_ →
      msgpack_checked_msgpack_validate_exact_typed buf pos end_ max_depth max_items flags = end_) ∧
    (msgpack_checked_msgpack_validate_strict_typed buf pos end_ max_depth max_items =
      msgpack_checked_msgpack_validate_exact_typed buf pos end_ max_depth max_items 7) ∧
    (0 ≤ msgpack_checked_msgpack_validate_exact_typed buf pos end_ max_depth max_items flags →
      msgpack_checked_msgpack_validate_checked_typed buf pos end_ max_depth max_items flags =
        ResultResult.result_ok (msgpack_checked_msgpack_validate_exact_typed buf pos end_ max_depth max_items flags)) ∧
    (msgpack_checked_msgpack_validate_exact_typed buf pos end_ max_depth max_items flags < 0 →
      ∃ msg, msgpack_checked_msgpack_validate_checked_typed buf pos end_ max_depth max_items flags =
        ResultResult.result_err msg) := by
  refine ⟨?_, ?_, ?_, rfl, ?_, ?_⟩
  · intro hlt; unfold msgpack_checked_msgpack_validate_exact_typed; simp only [hlt, ↓reduceDIte]
  · intro hge hne; unfold msgpack_checked_msgpack_validate_exact_typed
    simp only [show ¬ (msgpack_checked_msgpack_validate_value_typed buf pos end_ max_depth max_items flags < 0) by omega,
               hne, decide_false, Bool.not_false, ↓reduceDIte]
  · intro heq hge; unfold msgpack_checked_msgpack_validate_exact_typed
    simp only [heq, show ¬ (end_ < 0) by omega, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  · intro hge; unfold msgpack_checked_msgpack_validate_checked_typed
    simp only [show msgpack_checked_msgpack_validate_exact_typed buf pos end_ max_depth max_items flags ≥ 0 by omega, ↓reduceDIte]
  · intro hlt; unfold msgpack_checked_msgpack_validate_checked_typed
    simp only [show ¬ (msgpack_checked_msgpack_validate_exact_typed buf pos end_ max_depth max_items flags ≥ 0) by omega, ↓reduceDIte]
    exact ⟨_, rfl⟩

/-- Fail-closed boolean iff and negative-bounds rejection for `msgpack-valid?`. -/
theorem msgpack_valid_iff_and_neg_bounds (buf : List Int) (pos end_ max_depth max_items flags : Int) :
    (msgpack_checked_msgpack_valid_p_typed buf pos end_ max_depth max_items flags = true ↔
      0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf ∧
      msgpack_checked_msgpack_validate_exact_typed buf pos end_ max_depth max_items flags = end_) ∧
    ((pos < 0 ∨ end_ < pos ∨ end_ > aU8VecLenTyped buf) →
      msgpack_checked_msgpack_valid_p_typed buf pos end_ max_depth max_items flags = false) := by
  refine ⟨?_, ?_⟩
  · unfold msgpack_checked_msgpack_valid_p_typed; dsimp only
    by_cases h : 0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf
    · simp only [show pos ≥ 0 by omega, show end_ ≥ pos by omega, h.2.2, ↓reduceDIte, decide_eq_true_eq]
      exact ⟨fun he => ⟨trivial, trivial, trivial, he⟩, fun h1 => h1.2.2.2⟩
    · have hf : (if _h : pos ≥ 0 then if _h : end_ ≥ pos then if _h : end_ ≤ aU8VecLenTyped buf then
                   decide (msgpack_checked_msgpack_validate_exact_typed buf pos end_ max_depth max_items flags = end_)
                 else false else false else false) = false := by
        by_cases h1 : pos ≥ 0
        · simp only [h1, ↓reduceDIte]
          by_cases h2 : end_ ≥ pos
          · simp only [h2, ↓reduceDIte]
            have h3 : ¬ (end_ ≤ aU8VecLenTyped buf) := by omega
            simp only [h3, ↓reduceDIte]
          · simp only [h2, ↓reduceDIte]
        · simp only [h1, ↓reduceDIte]
      simp only [hf, Bool.false_eq_true]
      exact ⟨fun hc => False.elim hc, fun hc => False.elim (h ⟨hc.1, hc.2.1, hc.2.2.1⟩)⟩
  · intro hbad; rw [Bool.eq_false_iff]; intro ht
    have h1 : 0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf := by
      unfold msgpack_checked_msgpack_valid_p_typed at ht; dsimp only at ht
      by_cases hp : pos ≥ 0
      · simp only [hp, ↓reduceDIte] at ht
        by_cases he : end_ ≥ pos
        · simp only [he, ↓reduceDIte] at ht
          by_cases hl : end_ ≤ aU8VecLenTyped buf
          · exact ⟨by omega, by omega, hl⟩
          · simp only [hl, ↓reduceDIte] at ht; contradiction
        · simp only [he, ↓reduceDIte] at ht; contradiction
      · simp only [hp, ↓reduceDIte] at ht; contradiction
    omega

/-- `msgpack-validate-stream` bounds `-1`, empty `-2`, error propagation (`-3` on `0xc1`), budget `-5`, and 2-item acceptance. -/
theorem msgpack_validate_stream_sound_and_err_propagation (buf : List Int) (pos end_ max_depth max_items flags : Int) :
    ((pos < 0 ∨ end_ < pos ∨ end_ > aU8VecLenTyped buf ∨ max_depth < 0 ∨ max_depth > 1024 ∨
      max_items ≤ 0 ∨ flags < 0 ∨ flags > 7) →
      msgpack_checked_msgpack_validate_stream_typed buf pos end_ max_depth max_items flags = -1) ∧
    ((0 ≤ pos ∧ pos = end_ ∧ end_ ≤ aU8VecLenTyped buf ∧ 0 ≤ max_depth ∧ max_depth ≤ 1024 ∧
      0 < max_items ∧ 0 ≤ flags ∧ flags ≤ 7) →
      msgpack_checked_msgpack_validate_stream_typed buf pos end_ max_depth max_items flags = -2) ∧
    (0 ≤ pos → pos + 2 ≤ end_ → end_ ≤ aU8VecLenTyped buf → 0 ≤ max_depth → max_depth ≤ 1024 →
      0 ≤ flags → flags ≤ 7 →
      aU8VecRefTyped buf pos = 1 → aU8VecRefTyped buf (pos + 1) = 193 →
      msgpack_checked_msgpack_validate_stream_typed buf pos end_ max_depth 10 flags = -3) ∧
    (0 ≤ pos → pos + 2 = end_ → end_ ≤ aU8VecLenTyped buf → 0 ≤ max_depth → max_depth ≤ 1024 →
      0 ≤ flags → flags ≤ 7 →
      aU8VecRefTyped buf pos = 1 → aU8VecRefTyped buf (pos + 1) = 2 →
      msgpack_checked_msgpack_validate_stream_typed buf pos end_ max_depth 1 flags = -5 ∧
      msgpack_checked_msgpack_validate_stream_typed buf pos end_ max_depth 2 flags = end_) := by
  have hsl := (msgpack_stack_len_and_new_exact max_depth).1
  have hfv := msgpack_flags_exact.2.2.2.2.1 flags
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hbad; unfold msgpack_checked_msgpack_validate_stream_typed; dsimp only
    have hcond : (if _h : pos < 0 then true
                  else if _h : end_ < pos then true
                  else if _h : end_ > aU8VecLenTyped buf then true
                  else if _h : msgpack_checked_msgpack_stack_len_typed max_depth < 1 then true
                  else if _h : max_items ≤ 0 then true
                  else !msgpack_checked_flags_valid_p_typed flags) = true := by
      by_cases h1 : pos < 0; · simp only [h1, ↓reduceDIte]
      simp only [h1, ↓reduceDIte]
      by_cases h2 : end_ < pos; · simp only [h2, ↓reduceDIte]
      simp only [h2, ↓reduceDIte]
      by_cases h3 : end_ > aU8VecLenTyped buf; · simp only [h3, ↓reduceDIte]
      simp only [h3, ↓reduceDIte]
      by_cases h4 : msgpack_checked_msgpack_stack_len_typed max_depth < 1; · simp only [h4, ↓reduceDIte]
      simp only [h4, ↓reduceDIte]
      have hmd : 0 ≤ max_depth ∧ max_depth ≤ 1024 := by
        by_cases hm : 0 ≤ max_depth ∧ max_depth ≤ 1024
        · exact hm
        · rw [hsl, ite_eq_right_iff.2 (fun hc => False.elim (hm hc))] at h4; omega
      by_cases h6 : max_items ≤ 0; · simp only [h6, ↓reduceDIte]
      simp only [h6, ↓reduceDIte]
      have h7 : msgpack_checked_flags_valid_p_typed flags = false := by
        rw [Bool.eq_false_iff]; intro ht; rw [hfv] at ht; omega
      simp only [h7, Bool.not_false]
    simp only [hcond, ↓reduceDIte]
  · intro ⟨h1, h2, h3, h4, h5, h6, h7, h8⟩; unfold msgpack_checked_msgpack_validate_stream_typed; dsimp only
    have hneed : msgpack_checked_msgpack_stack_len_typed max_depth = max_depth + 1 := by
      rw [hsl, ite_eq_left_iff.2 (fun hc => False.elim (hc ⟨h4, h5⟩))]
    have hfl : msgpack_checked_flags_valid_p_typed flags = true := hfv.2 ⟨h7, h8⟩
    have hcond : (if _h : pos < 0 then true
                  else if _h : end_ < pos then true
                  else if _h : end_ > aU8VecLenTyped buf then true
                  else if _h : msgpack_checked_msgpack_stack_len_typed max_depth < 1 then true
                  else if _h : max_items ≤ 0 then true
                  else !msgpack_checked_flags_valid_p_typed flags) = false := by
      rw [hneed, hfl]
      simp only [show ¬ (pos < 0) by omega, show ¬ (end_ < pos) by omega, show ¬ (end_ > aU8VecLenTyped buf) by omega,
                 show ¬ (max_depth + 1 < 1) by omega, show ¬ (max_items ≤ 0) by omega, Bool.not_true, ↓reduceDIte]
    simp only [hcond, Bool.false_eq_true, ↓reduceDIte]; simp only [h2, ↓reduceDIte]
  · intro hpos h2 hend hmd0 hmd1 hf0 hf1 hb0 hb1
    unfold msgpack_checked_msgpack_validate_stream_typed; dsimp only
    have hneed : msgpack_checked_msgpack_stack_len_typed max_depth = max_depth + 1 := by
      rw [hsl, ite_eq_left_iff.2 (fun hc => False.elim (hc ⟨hmd0, hmd1⟩))]
    have hfl : msgpack_checked_flags_valid_p_typed flags = true := hfv.2 ⟨hf0, hf1⟩
    have hsn := (msgpack_stack_len_and_new_exact max_depth).2 hmd0 hmd1
    have hcond : (if _h : pos < 0 then true
                  else if _h : end_ < pos then true
                  else if _h : end_ > aU8VecLenTyped buf then true
                  else if _h : msgpack_checked_msgpack_stack_len_typed max_depth < 1 then true
                  else if _h : (10 : Int) ≤ 0 then true
                  else !msgpack_checked_flags_valid_p_typed flags) = false := by
      rw [hneed, hfl]
      simp only [show ¬ (pos < 0) by omega, show ¬ (end_ < pos) by omega, show ¬ (end_ > aU8VecLenTyped buf) by omega,
                 show ¬ (max_depth + 1 < 1) by omega, show ¬ ((10 : Int) ≤ 0) by omega, Bool.not_true, ↓reduceDIte]
    simp only [hcond, Bool.false_eq_true, show ¬ (pos = end_) by omega, ↓reduceDIte]
    rw [msgpack_checked_val_loop_typed]
    simp only [show ¬ (pos ≥ end_) by omega, show ¬ (end_ - pos ≤ 0) by omega, ↓reduceDIte]
    have hi0 : msgpack_checked_val_item_next_typed buf pos end_ 0 max_depth (10 - 1) flags = pos + 1 := by
      unfold msgpack_checked_val_item_next_typed; dsimp only
      rw [get_u8_eq buf pos hpos (by omega), hb0]
      have hnc : msgpack_checked_container_byte_p_typed 1 = false := by decide
      simp only [hnc, Bool.false_eq_true, ↓reduceDIte]
      unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_lo_typed
      simp only [show (1 : Int) ≤ 203 by omega, show (1 : Int) ≤ 127 by omega, ↓reduceDIte]
    have hs0 : msgpack_checked_val_step_stk_typed buf pos end_ 0 flags (msgpack_checked_msgpack_stack_new_typed max_depth) =
        aI64VecSetTyped (msgpack_checked_msgpack_stack_new_typed max_depth) 0 0 := by
      unfold msgpack_checked_val_step_stk_typed; dsimp only
      rw [get_u8_eq buf pos hpos (by omega), hb0]
      have hnc : msgpack_checked_container_byte_p_typed 1 = false := by decide
      simp only [hnc, Bool.false_eq_true, show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
      exact put_i64_eq _ 0 0 (by omega) (by rw [hsn.1]; omega)
    have hgi0 : msgpack_checked_get_i64_typed (aI64VecSetTyped (msgpack_checked_msgpack_stack_new_typed max_depth) 0 0) 0 = 0 := by
      rw [get_i64_eq _ 0 (by omega) (by rw [i64Len_set, hsn.1]; omega),
          i64Ref_set_same _ 0 0 (by omega) (by rw [hsn.1]; omega)]
    simp only [hi0, show ¬ (pos + 1 < 0) by omega, hs0, hgi0, ↓reduceDIte,
               show ¬ ((0 : Int) > 0) by omega, Bool.not_true, Bool.false_eq_true,
               show ¬ (pos + 1 = end_) by omega, show ¬ ((10 : Int) - 1 ≤ 0) by omega]
    rw [msgpack_checked_val_loop_typed]
    simp only [show ¬ (pos + 1 ≥ end_) by omega, show ¬ (end_ - pos - 1 ≤ 0) by omega, ↓reduceDIte]
    have hi1 : msgpack_checked_val_item_next_typed buf (pos + 1) end_ 0 max_depth (10 - 1 - 1) flags = -3 := by
      unfold msgpack_checked_val_item_next_typed; dsimp only
      rw [get_u8_eq buf (pos + 1) (by omega) (by omega), hb1]
      have hnc : msgpack_checked_container_byte_p_typed 193 = false := by decide
      simp only [hnc, Bool.false_eq_true, ↓reduceDIte, msgpack_err_0xc1_hard_reject]
    simp only [hi1, show (-3 : Int) < 0 by omega, ↓reduceDIte]
    have hfc := fail_clean_props (aI64VecSetTyped (msgpack_checked_msgpack_stack_new_typed max_depth) 0 0) 0 (-3)
      (by rw [i64Len_set, hsn.1]; omega)
      (fun i hi1 _ hilen => by
        rw [i64Len_set, hsn.1] at hilen
        rw [i64Ref_set_ne _ 0 i 0 (by omega) (by omega) (by omega)]; exact hsn.2 i (by omega) hilen)
    unfold msgpack_checked_msgpack_stack_rc_typed
    simp only [show aI64VecLenTyped (msgpack_checked_fail_clean_typed (aI64VecSetTyped (msgpack_checked_msgpack_stack_new_typed max_depth) 0 0) 0 (-3)) ≥ 1 by
                 rw [hfc.1, i64Len_set, hsn.1]; omega, ↓reduceDIte, hfc.2.1]
  · intro hpos h2 hend hmd0 hmd1 hf0 hf1 hb0 hb1
    have hneed : msgpack_checked_msgpack_stack_len_typed max_depth = max_depth + 1 := by
      rw [hsl, ite_eq_left_iff.2 (fun hc => False.elim (hc ⟨hmd0, hmd1⟩))]
    have hfl : msgpack_checked_flags_valid_p_typed flags = true := hfv.2 ⟨hf0, hf1⟩
    have hsn := (msgpack_stack_len_and_new_exact max_depth).2 hmd0 hmd1
    have hs0 : msgpack_checked_val_step_stk_typed buf pos end_ 0 flags (msgpack_checked_msgpack_stack_new_typed max_depth) =
        aI64VecSetTyped (msgpack_checked_msgpack_stack_new_typed max_depth) 0 0 := by
      unfold msgpack_checked_val_step_stk_typed; dsimp only
      rw [get_u8_eq buf pos hpos (by omega), hb0]
      have hnc : msgpack_checked_container_byte_p_typed 1 = false := by decide
      simp only [hnc, Bool.false_eq_true, show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
      exact put_i64_eq _ 0 0 (by omega) (by rw [hsn.1]; omega)
    have hgi0 : msgpack_checked_get_i64_typed (aI64VecSetTyped (msgpack_checked_msgpack_stack_new_typed max_depth) 0 0) 0 = 0 := by
      rw [get_i64_eq _ 0 (by omega) (by rw [i64Len_set, hsn.1]; omega),
          i64Ref_set_same _ 0 0 (by omega) (by rw [hsn.1]; omega)]
    constructor
    · unfold msgpack_checked_msgpack_validate_stream_typed; dsimp only
      have hcond : (if _h : pos < 0 then true
                    else if _h : end_ < pos then true
                    else if _h : end_ > aU8VecLenTyped buf then true
                    else if _h : msgpack_checked_msgpack_stack_len_typed max_depth < 1 then true
                    else if _h : (1 : Int) ≤ 0 then true
                    else !msgpack_checked_flags_valid_p_typed flags) = false := by
        rw [hneed, hfl]
        simp only [show ¬ (pos < 0) by omega, show ¬ (end_ < pos) by omega, show ¬ (end_ > aU8VecLenTyped buf) by omega,
                   show ¬ (max_depth + 1 < 1) by omega, show ¬ ((1 : Int) ≤ 0) by omega, Bool.not_true, ↓reduceDIte]
      simp only [hcond, Bool.false_eq_true, show ¬ (pos = end_) by omega, ↓reduceDIte]
      rw [msgpack_checked_val_loop_typed]
      simp only [show ¬ (pos ≥ end_) by omega, show ¬ (end_ - pos ≤ 0) by omega, ↓reduceDIte]
      have hi0 : msgpack_checked_val_item_next_typed buf pos end_ 0 max_depth (1 - 1) flags = pos + 1 := by
        unfold msgpack_checked_val_item_next_typed; dsimp only
        rw [get_u8_eq buf pos hpos (by omega), hb0]
        have hnc : msgpack_checked_container_byte_p_typed 1 = false := by decide
        simp only [hnc, Bool.false_eq_true, ↓reduceDIte]
        unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_lo_typed
        simp only [show (1 : Int) ≤ 203 by omega, show (1 : Int) ≤ 127 by omega, ↓reduceDIte]
      simp only [hi0, show ¬ (pos + 1 < 0) by omega, hs0, hgi0, ↓reduceDIte,
                 show ¬ ((0 : Int) > 0) by omega, Bool.not_true, Bool.false_eq_true,
                 show ¬ (pos + 1 = end_) by omega, show (1 : Int) - 1 ≤ 0 by omega]
      rw [put_i64_eq _ 0 (-5) (by omega) (by rw [i64Len_set, hsn.1]; omega)]
      unfold msgpack_checked_msgpack_stack_rc_typed
      simp only [show aI64VecLenTyped (aI64VecSetTyped (aI64VecSetTyped (msgpack_checked_msgpack_stack_new_typed max_depth) 0 0) 0 (-5)) ≥ 1 by
                   rw [i64Len_set, i64Len_set, hsn.1]; omega, ↓reduceDIte,
                 i64Ref_set_same (aI64VecSetTyped (msgpack_checked_msgpack_stack_new_typed max_depth) 0 0) 0 (-5) (by omega) (by rw [i64Len_set, hsn.1]; omega)]
    · unfold msgpack_checked_msgpack_validate_stream_typed; dsimp only
      have hcond : (if _h : pos < 0 then true
                    else if _h : end_ < pos then true
                    else if _h : end_ > aU8VecLenTyped buf then true
                    else if _h : msgpack_checked_msgpack_stack_len_typed max_depth < 1 then true
                    else if _h : (2 : Int) ≤ 0 then true
                    else !msgpack_checked_flags_valid_p_typed flags) = false := by
        rw [hneed, hfl]
        simp only [show ¬ (pos < 0) by omega, show ¬ (end_ < pos) by omega, show ¬ (end_ > aU8VecLenTyped buf) by omega,
                   show ¬ (max_depth + 1 < 1) by omega, show ¬ ((2 : Int) ≤ 0) by omega, Bool.not_true, ↓reduceDIte]
      simp only [hcond, Bool.false_eq_true, show ¬ (pos = end_) by omega, ↓reduceDIte]
      rw [msgpack_checked_val_loop_typed]
      simp only [show ¬ (pos ≥ end_) by omega, show ¬ (end_ - pos ≤ 0) by omega, ↓reduceDIte]
      have hi0 : msgpack_checked_val_item_next_typed buf pos end_ 0 max_depth (2 - 1) flags = pos + 1 := by
        unfold msgpack_checked_val_item_next_typed; dsimp only
        rw [get_u8_eq buf pos hpos (by omega), hb0]
        have hnc : msgpack_checked_container_byte_p_typed 1 = false := by decide
        simp only [hnc, Bool.false_eq_true, ↓reduceDIte]
        unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_lo_typed
        simp only [show (1 : Int) ≤ 203 by omega, show (1 : Int) ≤ 127 by omega, ↓reduceDIte]
      simp only [hi0, show ¬ (pos + 1 < 0) by omega, hs0, hgi0, ↓reduceDIte,
                 show ¬ ((0 : Int) > 0) by omega, Bool.not_true, Bool.false_eq_true,
                 show ¬ (pos + 1 = end_) by omega, show ¬ ((2 : Int) - 1 ≤ 0) by omega]
      rw [msgpack_checked_val_loop_typed]
      simp only [show ¬ (pos + 1 ≥ end_) by omega, show ¬ (end_ - pos - 1 ≤ 0) by omega, ↓reduceDIte]
      have hi1 : msgpack_checked_val_item_next_typed buf (pos + 1) end_ 0 max_depth (2 - 1 - 1) flags = pos + 2 := by
        unfold msgpack_checked_val_item_next_typed; dsimp only
        rw [get_u8_eq buf (pos + 1) (by omega) (by omega), hb1]
        have hnc : msgpack_checked_container_byte_p_typed 2 = false := by decide
        simp only [hnc, Bool.false_eq_true, ↓reduceDIte]
        unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_lo_typed
        simp only [show (2 : Int) ≤ 203 by omega, show (2 : Int) ≤ 127 by omega, ↓reduceDIte]; omega
      have hs1 : msgpack_checked_val_step_stk_typed buf (pos + 1) end_ 0 flags
          (aI64VecSetTyped (msgpack_checked_msgpack_stack_new_typed max_depth) 0 0) =
          aI64VecSetTyped (aI64VecSetTyped (msgpack_checked_msgpack_stack_new_typed max_depth) 0 0) 0 0 := by
        unfold msgpack_checked_val_step_stk_typed; dsimp only
        rw [get_u8_eq buf (pos + 1) (by omega) (by omega), hb1]
        have hnc : msgpack_checked_container_byte_p_typed 2 = false := by decide
        simp only [hnc, Bool.false_eq_true, show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
        exact put_i64_eq _ 0 0 (by omega) (by rw [i64Len_set, hsn.1]; omega)
      have hgi1 : msgpack_checked_get_i64_typed (aI64VecSetTyped (aI64VecSetTyped (msgpack_checked_msgpack_stack_new_typed max_depth) 0 0) 0 0) 0 = 0 := by
        rw [get_i64_eq _ 0 (by omega) (by rw [i64Len_set, i64Len_set, hsn.1]; omega),
            i64Ref_set_same _ 0 0 (by omega) (by rw [i64Len_set, hsn.1]; omega)]
      simp only [hi1, show ¬ (pos + 2 < 0) by omega, hs1, hgi1, ↓reduceDIte,
                 show ¬ ((0 : Int) > 0) by omega, Bool.not_true, Bool.false_eq_true]
      simp only [h2, ↓reduceDIte]
      rw [put_i64_eq _ 0 end_ (by omega) (by rw [i64Len_set, i64Len_set, hsn.1]; omega)]
      unfold msgpack_checked_msgpack_stack_rc_typed
      simp only [show aI64VecLenTyped (aI64VecSetTyped (aI64VecSetTyped (aI64VecSetTyped (msgpack_checked_msgpack_stack_new_typed max_depth) 0 0) 0 0) 0 end_) ≥ 1 by
                   rw [i64Len_set, i64Len_set, i64Len_set, hsn.1]; omega, ↓reduceDIte,
                 i64Ref_set_same (aI64VecSetTyped (aI64VecSetTyped (msgpack_checked_msgpack_stack_new_typed max_depth) 0 0) 0 0) 0 end_ (by omega) (by rw [i64Len_set, i64Len_set, hsn.1]; omega)]

/-! ## Section 5: Canonical Minimal-Width Size Helpers & 11 Checked Encoders -/

private theorem rfc3629_step_shift (src dst : List Int) (sp wp len : Int)
    (hsp0 : 0 ≤ sp) (hwp0 : 0 ≤ wp)
    (hsrc : sp + len ≤ aU8VecLenTyped src) (hdst : wp + len ≤ aU8VecLenTyped dst)
    (heq : ∀ k, 0 ≤ k → k < len → aU8VecRefTyped dst (wp + k) = aU8VecRefTyped src (sp + k)) :
    Rfc3629Step dst wp (wp + len) = Rfc3629Step src sp (sp + len) := by
  unfold Rfc3629Step
  by_cases hpos : 0 < len
  · have h1 : 0 ≤ wp ∧ wp < wp + len ∧ wp < aU8VecLenTyped dst := by omega
    have h2 : 0 ≤ sp ∧ sp < sp + len ∧ sp < aU8VecLenTyped src := by omega
    simp only [h1, h2, ↓reduceIte]
    have hb0 : aU8VecRefTyped dst wp = aU8VecRefTyped src sp := by
      have h := heq 0 (by omega) (by omega); simp only [Int.add_zero] at h; exact h
    rw [hb0]
    by_cases hc0 : aU8VecRefTyped src sp < 128; · simp only [hc0, ↓reduceIte]
    simp only [hc0, ↓reduceIte]
    by_cases hc1 : aU8VecRefTyped src sp < 194; · simp only [hc1, ↓reduceIte]
    simp only [hc1, ↓reduceIte]
    by_cases hc2 : aU8VecRefTyped src sp < 224
    · simp only [hc2, ↓reduceIte]
      by_cases hlen2 : 2 ≤ len
      · have hb1 := heq 1 (by omega) (by omega)
        simp only [hb1, show wp + 2 ≤ wp + len by omega, show wp + 1 < aU8VecLenTyped dst by omega,
                   show sp + 2 ≤ sp + len by omega, show sp + 1 < aU8VecLenTyped src by omega, true_and]
      · simp only [show ¬ (wp + 2 ≤ wp + len) by omega, show ¬ (sp + 2 ≤ sp + len) by omega, false_and, ↓reduceIte]
    · simp only [hc2, ↓reduceIte]
      by_cases hc3 : aU8VecRefTyped src sp < 240
      · simp only [hc3, ↓reduceIte]
        by_cases hlen3 : 3 ≤ len
        · have hb1 := heq 1 (by omega) (by omega); have hb2 := heq 2 (by omega) (by omega)
          simp only [hb1, hb2, show wp + 3 ≤ wp + len by omega, show wp + 2 < aU8VecLenTyped dst by omega,
                     show sp + 3 ≤ sp + len by omega, show sp + 2 < aU8VecLenTyped src by omega, true_and]
        · simp only [show ¬ (wp + 3 ≤ wp + len) by omega, show ¬ (sp + 3 ≤ sp + len) by omega, false_and, ↓reduceIte]
      · simp only [hc3, ↓reduceIte]
        by_cases hc4 : aU8VecRefTyped src sp < 245
        · simp only [hc4, ↓reduceIte]
          by_cases hlen4 : 4 ≤ len
          · have hb1 := heq 1 (by omega) (by omega); have hb2 := heq 2 (by omega) (by omega)
            have hb3 := heq 3 (by omega) (by omega)
            simp only [hb1, hb2, hb3, show wp + 4 ≤ wp + len by omega, show wp + 3 < aU8VecLenTyped dst by omega,
                       show sp + 4 ≤ sp + len by omega, show sp + 3 < aU8VecLenTyped src by omega, true_and]
          · simp only [show ¬ (wp + 4 ≤ wp + len) by omega, show ¬ (sp + 4 ≤ sp + len) by omega, false_and, ↓reduceIte]
        · simp only [hc4, ↓reduceIte]
  · simp only [show ¬ (0 ≤ wp ∧ wp < wp + len ∧ wp < aU8VecLenTyped dst) by omega,
               show ¬ (0 ≤ sp ∧ sp < sp + len ∧ sp < aU8VecLenTyped src) by omega, ↓reduceIte]

private theorem rfc3629_valid_shift {src : List Int} {sp send : Int} (hv : Rfc3629Valid src sp send) :
    ∀ (dst : List Int) (wp : Int),
      0 ≤ sp → 0 ≤ wp → send ≤ aU8VecLenTyped src → wp + (send - sp) ≤ aU8VecLenTyped dst →
      (∀ k, 0 ≤ k → k < send - sp → aU8VecRefTyped dst (wp + k) = aU8VecRefTyped src (sp + k)) →
      Rfc3629Valid dst wp (wp + (send - sp)) := by
  induction hv with
  | empty p =>
    intro dst wp _ _ _ _ _
    simp only [Int.sub_self, Int.add_zero]
    exact Rfc3629Valid.empty wp
  | step i end_ k hk hk1 hle hrest ih =>
    intro dst wp hi0 hwp0 hend hdst heq
    have hs := rfc3629_step_shift src dst i wp (end_ - i) hi0 hwp0 (by omega) hdst heq
    rw [show i + (end_ - i) = end_ by omega, hk] at hs
    have hnext := ih dst (wp + k) (by omega) (by omega) hend (by omega) (fun j hj0 hj1 => by
      have h := heq (k + j) (by omega) (by omega)
      rw [show wp + (k + j) = wp + k + j by omega, show i + (k + j) = i + k + j by omega] at h
      exact h)
    rw [show wp + k + (end_ - (i + k)) = wp + (end_ - i) by omega] at hnext
    exact Rfc3629Valid.step wp (wp + (end_ - i)) k hs hk1 (by omega) hnext

/-- Exact piecewise byte-length formulas for all 7 canonical MessagePack size helpers. -/
theorem msgpack_encoder_sizes_exact :
    (∀ hi lo, msgpack_checked_msgpack_uint_size_typed hi lo =
      if hi < 0 ∨ hi > 4294967295 ∨ lo < 0 ∨ lo > 4294967295 then 0
      else if hi > 0 then 9
      else if lo < 128 then 1
      else if lo < 256 then 2
      else if lo < 65536 then 3 else 5) ∧
    (∀ v, msgpack_checked_msgpack_sint_size_typed v =
      if v < -1152921504606846976 ∨ v > 1152921504606846975 then 0
      else if v ≥ 0 then
        if v ≥ 4294967296 then 9 else if v < 128 then 1 else if v < 256 then 2 else if v < 65536 then 3 else 5
      else if v ≥ -32 then 1 else if v ≥ -128 then 2 else if v ≥ -32768 then 3 else if v ≥ -2147483648 then 5 else 9) ∧
    (∀ n, msgpack_checked_msgpack_str_hdr_size_typed n =
      if n < 0 ∨ n > 4294967295 then 0 else if n < 32 then 1 else if n < 256 then 2 else if n < 65536 then 3 else 5) ∧
    (∀ n, msgpack_checked_msgpack_bin_hdr_size_typed n =
      if n < 0 ∨ n > 4294967295 then 0 else if n < 256 then 2 else if n < 65536 then 3 else 5) ∧
    (∀ n, msgpack_checked_msgpack_array_hdr_size_typed n =
      if n < 0 ∨ n > 4294967295 then 0 else if n < 16 then 1 else if n < 65536 then 3 else 5) ∧
    (∀ n, msgpack_checked_msgpack_map_hdr_size_typed n = msgpack_checked_msgpack_array_hdr_size_typed n) ∧
    (∀ n, msgpack_checked_msgpack_ext_hdr_size_typed n =
      if n < 0 ∨ n > 4294967295 then 0
      else if n = 1 ∨ n = 2 ∨ n = 4 ∨ n = 8 ∨ n = 16 then 2
      else if n < 256 then 3 else if n < 65536 then 4 else 6) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, fun _ => rfl, ?_⟩
  · intro hi lo; unfold msgpack_checked_msgpack_uint_size_typed
    repeat (first | rfl | split | (simp only [Bool.or_eq_true, decide_eq_true_eq] at *; omega))
  · intro v; unfold msgpack_checked_msgpack_sint_size_typed msgpack_checked_msgpack_uint_size_typed
    simp only [fdiv_pos_eq _ 4294967296 (by omega), fmod_pos_eq _ 4294967296 (by omega)]
    repeat (first | rfl | split | (simp only [Bool.or_eq_true, decide_eq_true_eq] at *; omega))
  · intro n; unfold msgpack_checked_msgpack_str_hdr_size_typed
    repeat (first | rfl | split | (simp only [Bool.or_eq_true, decide_eq_true_eq] at *; omega))
  · intro n; unfold msgpack_checked_msgpack_bin_hdr_size_typed
    repeat (first | rfl | split | (simp only [Bool.or_eq_true, decide_eq_true_eq] at *; omega))
  · intro n; unfold msgpack_checked_msgpack_array_hdr_size_typed
    repeat (first | rfl | split | (simp only [Bool.or_eq_true, decide_eq_true_eq] at *; omega))
  · intro n; unfold msgpack_checked_msgpack_ext_hdr_size_typed
    repeat (first | rfl | split | (simp only [Bool.or_eq_true, decide_eq_true_eq] at *; omega))

/-- Exact bounds guard, byte output, and strict roundtrip validation for `msgpack-encode-nil-into` and `msgpack-encode-bool-into`. -/
theorem msgpack_encode_nil_bool_roundtrip (out : List Int) (wp : Int) (v : Bool) :
    ((wp < 0 ∨ wp + 1 > aU8VecLenTyped out) →
      msgpack_checked_msgpack_encode_nil_into_typed out wp = out ∧
      msgpack_checked_msgpack_encode_bool_into_typed out wp v = out) ∧
    (0 ≤ wp → wp + 1 ≤ aU8VecLenTyped out →
      let w0 := msgpack_checked_msgpack_encode_nil_into_typed out wp
      let w1 := msgpack_checked_msgpack_encode_bool_into_typed out wp v
      aU8VecLenTyped w0 = aU8VecLenTyped out ∧ aU8VecRefTyped w0 wp = 192 ∧
      msgpack_checked_validate_scalar_typed w0 wp (wp + 1) (aU8VecRefTyped w0 wp) 7 = wp + 1 ∧
      aU8VecLenTyped w1 = aU8VecLenTyped out ∧ aU8VecRefTyped w1 wp = (if v then 195 else 194) ∧
      msgpack_checked_validate_scalar_typed w1 wp (wp + 1) (aU8VecRefTyped w1 wp) 7 = wp + 1) := by
  have hlen := u8Len_nonneg out
  refine ⟨?_, ?_⟩
  · intro hbad
    have hcs : msgpack_checked_check_span_typed (aU8VecLenTyped out) wp 1 = false := by
      rw [Bool.eq_false_iff]; intro ht; rw [check_span_iff] at ht; omega
    unfold msgpack_checked_msgpack_encode_nil_into_typed msgpack_checked_msgpack_encode_bool_into_typed
    simp only [hcs, Bool.false_eq_true, ↓reduceDIte, and_self]
  · intro hwp0 hfit
    have hcs : msgpack_checked_check_span_typed (aU8VecLenTyped out) wp 1 = true :=
      (check_span_iff _ _ _).2 ⟨hlen, hwp0, by omega, by omega, by omega⟩
    dsimp only
    unfold msgpack_checked_msgpack_encode_nil_into_typed msgpack_checked_msgpack_encode_bool_into_typed
    simp only [hcs, ↓reduceDIte]
    rw [put_u8_eq out wp 192 hwp0 (by omega) (by omega) (by omega)]
    cases v
    · simp only [Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
      rw [put_u8_eq out wp 194 hwp0 (by omega) (by omega) (by omega),
          u8Len_set, u8Len_set,
          u8Ref_set_same out wp 192 hwp0 (by omega) (by omega) (by omega),
          u8Ref_set_same out wp 194 hwp0 (by omega) (by omega) (by omega)]
      refine ⟨rfl, rfl, ?_, rfl, rfl, ?_⟩
      · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_lo_typed; simp
      · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_lo_typed; simp
    · simp only [↓reduceDIte, ↓reduceIte]
      rw [put_u8_eq out wp 195 hwp0 (by omega) (by omega) (by omega),
          u8Len_set, u8Len_set,
          u8Ref_set_same out wp 192 hwp0 (by omega) (by omega) (by omega),
          u8Ref_set_same out wp 195 hwp0 (by omega) (by omega) (by omega)]
      refine ⟨rfl, rfl, ?_, rfl, rfl, ?_⟩
      · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_lo_typed; simp
      · unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_lo_typed; simp

/-- Exact fail-closed bounds & strict canonical roundtrip validation for `msgpack-encode-uint-into`. -/
theorem msgpack_encode_uint_roundtrip (out : List Int) (wp hi lo : Int) :
    let sz := msgpack_checked_msgpack_uint_size_typed hi lo
    ((sz = 0 ∨ wp < 0 ∨ wp + sz > aU8VecLenTyped out) →
      msgpack_checked_msgpack_encode_uint_into_typed out wp hi lo = out) ∧
    (sz > 0 → 0 ≤ wp → wp + sz ≤ aU8VecLenTyped out →
      let w := msgpack_checked_msgpack_encode_uint_into_typed out wp hi lo
      aU8VecLenTyped w = aU8VecLenTyped out ∧
      msgpack_checked_validate_scalar_typed w wp (wp + sz) (aU8VecRefTyped w wp) 7 = wp + sz) := by
  have hlen := u8Len_nonneg out
  have hsz := msgpack_encoder_sizes_exact.1 hi lo
  dsimp only
  refine ⟨?_, ?_⟩
  · intro hbad; unfold msgpack_checked_msgpack_encode_uint_into_typed; dsimp only
    by_cases hz : msgpack_checked_msgpack_uint_size_typed hi lo = 0
    · simp only [hz, ↓reduceDIte]
    · have hcs : msgpack_checked_check_span_typed (aU8VecLenTyped out) wp (msgpack_checked_msgpack_uint_size_typed hi lo) = false := by
        rw [Bool.eq_false_iff]; intro ht; rw [check_span_iff] at ht; omega
      simp only [hz, hcs, Bool.not_false, ↓reduceDIte]
  · intro hpos hwp0 hfit
    have hrange : 0 ≤ hi ∧ hi ≤ 4294967295 ∧ 0 ≤ lo ∧ lo ≤ 4294967295 := by
      rw [hsz] at hpos; split at hpos <;> omega
    have hcs : msgpack_checked_check_span_typed (aU8VecLenTyped out) wp (msgpack_checked_msgpack_uint_size_typed hi lo) = true :=
      (check_span_iff _ _ _).2 ⟨hlen, hwp0, by omega, by omega, by omega⟩
    unfold msgpack_checked_msgpack_encode_uint_into_typed; dsimp only
    simp only [show ¬ (msgpack_checked_msgpack_uint_size_typed hi lo = 0) by omega, hcs, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    by_cases hhi : hi > 0
    · have hs9 : msgpack_checked_msgpack_uint_size_typed hi lo = 9 := by
        rw [hsz]; simp only [show ¬ (hi < 0 ∨ hi > 4294967295 ∨ lo < 0 ∨ lo > 4294967295) by omega, hhi, ↓reduceIte]
      rw [hs9] at hfit ⊢
      simp only [show ¬ ((9 : Int) = 1) by omega, show ¬ ((9 : Int) = 2) by omega,
                 show ¬ ((9 : Int) = 3) by omega, show ¬ ((9 : Int) = 5) by omega, ↓reduceDIte]
      rw [put_u8_eq out wp 207 hwp0 (by omega) (by omega) (by omega)]
      have hw1 := write_be32_props (aU8VecSetTyped out wp 207) (wp + 1) hi hrange.1 hrange.2.1 (by omega) (by rw [u8Len_set]; omega)
      have hw2 := write_be32_props (msgpack_checked_write_be32_typed (aU8VecSetTyped out wp 207) (wp + 1) hi) (wp + 5) lo hrange.2.2.1 hrange.2.2.2 (by omega) (by rw [hw1.1, u8Len_set]; omega)
      dsimp only at hw1 hw2
      have htag : aU8VecRefTyped (msgpack_checked_write_be32_typed (msgpack_checked_write_be32_typed (aU8VecSetTyped out wp 207) (wp + 1) hi) (wp + 5) lo) wp = 207 := by
        rw [hw2.2.1 wp hwp0 (by omega), hw1.2.1 wp hwp0 (by omega),
            u8Ref_set_same out wp 207 hwp0 (by omega) (by omega) (by omega)]
      have hbehi : be32 (msgpack_checked_write_be32_typed (msgpack_checked_write_be32_typed (aU8VecSetTyped out wp 207) (wp + 1) hi) (wp + 5) lo) (wp + 1) = hi := by
        unfold be32 at hw1 ⊢
        rw [hw2.2.1 (wp + 1) (by omega) (by omega), hw2.2.1 (wp + 1 + 1) (by omega) (by omega),
            hw2.2.1 (wp + 1 + 2) (by omega) (by omega), hw2.2.1 (wp + 1 + 3) (by omega) (by omega)]
        exact hw1.2.2
      refine ⟨by rw [hw2.1, hw1.1, u8Len_set], ?_⟩
      rw [htag]
      have hval := (msgpack_err_uint_canon_exact _ wp (wp + 9) 7 hwp0 (by rw [hw2.1, hw1.1, u8Len_set]; omega)).2.2.2
      rw [hval, hbehi]; simp only [show ¬ (wp + 9 - wp < 9) by omega, show ¬ ((7 : Int) % 2 = 1 ∧ hi = 0) by omega, ↓reduceIte]
    · by_cases hlo1 : lo < 128
      · have hs1 : msgpack_checked_msgpack_uint_size_typed hi lo = 1 := by
          rw [hsz]; simp only [show ¬ (hi < 0 ∨ hi > 4294967295 ∨ lo < 0 ∨ lo > 4294967295) by omega, hhi, hlo1, ↓reduceIte]
        rw [hs1] at hfit ⊢; simp only [↓reduceDIte]
        rw [put_u8_eq out wp lo hwp0 (by omega) (by omega) (by omega),
            u8Len_set, u8Ref_set_same out wp lo hwp0 (by omega) (by omega) (by omega)]
        refine ⟨rfl, ?_⟩
        unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_lo_typed
        simp only [show lo ≤ 203 by omega, show lo ≤ 127 by omega, ↓reduceDIte]
      · by_cases hlo2 : lo < 256
        · have hs2 : msgpack_checked_msgpack_uint_size_typed hi lo = 2 := by
            rw [hsz]; simp only [show ¬ (hi < 0 ∨ hi > 4294967295 ∨ lo < 0 ∨ lo > 4294967295) by omega, hhi, hlo1, hlo2, ↓reduceIte]
          rw [hs2] at hfit ⊢
          simp only [show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte]
          rw [put_u8_eq out wp 204 hwp0 (by omega) (by omega) (by omega),
              put_u8_eq _ (wp + 1) lo (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
          have htag : aU8VecRefTyped (aU8VecSetTyped (aU8VecSetTyped out wp 204) (wp + 1) lo) wp = 204 := by
            rw [u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp0 (by omega),
                u8Ref_set_same out wp 204 hwp0 (by omega) (by omega) (by omega)]
          have hb1 : aU8VecRefTyped (aU8VecSetTyped (aU8VecSetTyped out wp 204) (wp + 1) lo) (wp + 1) = lo :=
            u8Ref_set_same _ (wp + 1) lo (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)
          refine ⟨by rw [u8Len_set, u8Len_set], ?_⟩
          rw [htag, (msgpack_err_uint_canon_exact _ wp (wp + 2) 7 hwp0 (by rw [u8Len_set, u8Len_set]; omega)).1, hb1]
          simp only [show ¬ (wp + 2 - wp < 2) by omega, show ¬ ((7 : Int) % 2 = 1 ∧ lo < 128) by omega, ↓reduceIte]
        · by_cases hlo3 : lo < 65536
          · have hs3 : msgpack_checked_msgpack_uint_size_typed hi lo = 3 := by
              rw [hsz]; simp only [show ¬ (hi < 0 ∨ hi > 4294967295 ∨ lo < 0 ∨ lo > 4294967295) by omega, hhi, hlo1, hlo2, hlo3, ↓reduceIte]
            rw [hs3] at hfit ⊢
            simp only [show ¬ ((3 : Int) = 1) by omega, show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte]
            rw [put_u8_eq out wp 205 hwp0 (by omega) (by omega) (by omega)]
            have hw1 := write_be16_props (aU8VecSetTyped out wp 205) (wp + 1) lo (by omega) (by omega) (by omega) (by rw [u8Len_set]; omega)
            dsimp only at hw1
            have htag : aU8VecRefTyped (msgpack_checked_write_be16_typed (aU8VecSetTyped out wp 205) (wp + 1) lo) wp = 205 := by
              rw [hw1.2.1 wp hwp0 (by omega), u8Ref_set_same out wp 205 hwp0 (by omega) (by omega) (by omega)]
            refine ⟨by rw [hw1.1, u8Len_set], ?_⟩
            rw [htag, (msgpack_err_uint_canon_exact _ wp (wp + 3) 7 hwp0 (by rw [hw1.1, u8Len_set]; omega)).2.1, hw1.2.2]
            simp only [show ¬ (wp + 3 - wp < 3) by omega, show ¬ ((7 : Int) % 2 = 1 ∧ lo < 256) by omega, ↓reduceIte]
          · have hs5 : msgpack_checked_msgpack_uint_size_typed hi lo = 5 := by
              rw [hsz]; simp only [show ¬ (hi < 0 ∨ hi > 4294967295 ∨ lo < 0 ∨ lo > 4294967295) by omega, hhi, hlo1, hlo2, hlo3, ↓reduceIte]
            rw [hs5] at hfit ⊢
            simp only [show ¬ ((5 : Int) = 1) by omega, show ¬ ((5 : Int) = 2) by omega,
                       show ¬ ((5 : Int) = 3) by omega, ↓reduceDIte]
            rw [put_u8_eq out wp 206 hwp0 (by omega) (by omega) (by omega)]
            have hw1 := write_be32_props (aU8VecSetTyped out wp 206) (wp + 1) lo (by omega) (by omega) (by omega) (by rw [u8Len_set]; omega)
            dsimp only at hw1
            have htag : aU8VecRefTyped (msgpack_checked_write_be32_typed (aU8VecSetTyped out wp 206) (wp + 1) lo) wp = 206 := by
              rw [hw1.2.1 wp hwp0 (by omega), u8Ref_set_same out wp 206 hwp0 (by omega) (by omega) (by omega)]
            refine ⟨by rw [hw1.1, u8Len_set], ?_⟩
            rw [htag, (msgpack_err_uint_canon_exact _ wp (wp + 5) 7 hwp0 (by rw [hw1.1, u8Len_set]; omega)).2.2.1, hw1.2.2]
            simp only [show ¬ (wp + 5 - wp < 5) by omega, show ¬ ((7 : Int) % 2 = 1 ∧ lo < 65536) by omega, ↓reduceIte]

/-- Exact fail-closed bounds & strict canonical roundtrip validation for `msgpack-encode-sint-into`. -/
theorem msgpack_encode_sint_roundtrip (out : List Int) (wp v : Int) :
    let sz := msgpack_checked_msgpack_sint_size_typed v
    ((sz = 0 ∨ wp < 0 ∨ wp + sz > aU8VecLenTyped out) →
      msgpack_checked_msgpack_encode_sint_into_typed out wp v = out) ∧
    (sz > 0 → 0 ≤ wp → wp + sz ≤ aU8VecLenTyped out →
      let w := msgpack_checked_msgpack_encode_sint_into_typed out wp v
      aU8VecLenTyped w = aU8VecLenTyped out ∧
      msgpack_checked_validate_scalar_typed w wp (wp + sz) (aU8VecRefTyped w wp) 7 = wp + sz) := by
  have hlen := u8Len_nonneg out
  have hsz := msgpack_encoder_sizes_exact.2.1 v
  dsimp only
  refine ⟨?_, ?_⟩
  · intro hbad; unfold msgpack_checked_msgpack_encode_sint_into_typed; dsimp only
    by_cases hz : msgpack_checked_msgpack_sint_size_typed v = 0
    · simp only [hz, ↓reduceDIte]
    · have hcs : msgpack_checked_check_span_typed (aU8VecLenTyped out) wp (msgpack_checked_msgpack_sint_size_typed v) = false := by
        rw [Bool.eq_false_iff]; intro ht; rw [check_span_iff] at ht; omega
      simp only [hz, hcs, Bool.not_false, ↓reduceDIte]
  · intro hpos hwp0 hfit
    have hrange : -1152921504606846976 ≤ v ∧ v ≤ 1152921504606846975 := by
      rw [hsz] at hpos; split at hpos <;> omega
    have hcs : msgpack_checked_check_span_typed (aU8VecLenTyped out) wp (msgpack_checked_msgpack_sint_size_typed v) = true :=
      (check_span_iff _ _ _).2 ⟨hlen, hwp0, by omega, by omega, by omega⟩
    unfold msgpack_checked_msgpack_encode_sint_into_typed; dsimp only
    simp only [show ¬ (msgpack_checked_msgpack_sint_size_typed v = 0) by omega, hcs, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    by_cases hv0 : v ≥ 0
    · simp only [hv0, ↓reduceDIte, fdiv_pos_eq _ 4294967296 (by omega), fmod_pos_eq _ 4294967296 (by omega)]
      have hsz_eq : msgpack_checked_msgpack_sint_size_typed v =
          msgpack_checked_msgpack_uint_size_typed (v / 4294967296) (v % 4294967296) := by
        unfold msgpack_checked_msgpack_sint_size_typed
        simp only [show ¬ (v < -1152921504606846976) by omega, show ¬ (v > 1152921504606846975) by omega,
                   decide_false, Bool.or_self, Bool.false_eq_true,
                   hv0, ↓reduceDIte, fdiv_pos_eq _ 4294967296 (by omega), fmod_pos_eq _ 4294967296 (by omega)]
      rw [hsz_eq] at hpos hfit ⊢
      exact (msgpack_encode_uint_roundtrip out wp (v / 4294967296) (v % 4294967296)).2 hpos hwp0 hfit
    · simp only [hv0, ↓reduceDIte]
      by_cases h1 : v ≥ -32
      · have hs1 : msgpack_checked_msgpack_sint_size_typed v = 1 := by
          rw [hsz]; simp only [show ¬ (v < -1152921504606846976 ∨ v > 1152921504606846975) by omega, hv0, h1, ↓reduceIte]
        rw [hs1] at hfit ⊢; simp only [↓reduceDIte]
        rw [put_u8_eq out wp (256 + v) hwp0 (by omega) (by omega) (by omega),
            u8Len_set, u8Ref_set_same out wp (256 + v) hwp0 (by omega) (by omega) (by omega)]
        refine ⟨rfl, ?_⟩
        unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_hi_typed
        simp only [show ¬ (256 + v ≤ 203) by omega,
                   show ¬ (256 + v = 204) by omega, show ¬ (256 + v = 205) by omega,
                   show ¬ (256 + v = 206) by omega, show ¬ (256 + v = 207) by omega,
                   show ¬ (256 + v = 208) by omega, show ¬ (256 + v = 209) by omega,
                   show ¬ (256 + v = 210) by omega, show ¬ (256 + v = 211) by omega,
                   show ¬ (256 + v = 212) by omega, show ¬ (256 + v = 213) by omega,
                   show ¬ (256 + v = 214) by omega, show ¬ (256 + v = 215) by omega,
                   show ¬ (256 + v = 216) by omega, show ¬ (256 + v = 217) by omega,
                   show ¬ (256 + v = 218) by omega, show ¬ (256 + v = 219) by omega, ↓reduceDIte]
      · by_cases h2 : v ≥ -128
        · have hs2 : msgpack_checked_msgpack_sint_size_typed v = 2 := by
            rw [hsz]; simp only [show ¬ (v < -1152921504606846976 ∨ v > 1152921504606846975) by omega, hv0, h1, h2, ↓reduceIte]
          rw [hs2] at hfit ⊢; simp only [show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte]
          rw [put_u8_eq out wp 208 hwp0 (by omega) (by omega) (by omega),
              put_u8_eq _ (wp + 1) (256 + v) (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
          have htag : aU8VecRefTyped (aU8VecSetTyped (aU8VecSetTyped out wp 208) (wp + 1) (256 + v)) wp = 208 := by
            rw [u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp0 (by omega),
                u8Ref_set_same out wp 208 hwp0 (by omega) (by omega) (by omega)]
          have hb1 : aU8VecRefTyped (aU8VecSetTyped (aU8VecSetTyped out wp 208) (wp + 1) (256 + v)) (wp + 1) = 256 + v :=
            u8Ref_set_same _ (wp + 1) (256 + v) (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)
          refine ⟨by rw [u8Len_set, u8Len_set], ?_⟩
          rw [htag, (msgpack_err_sint_canon_exact _ wp (wp + 2) 7 hwp0 (by rw [u8Len_set, u8Len_set]; omega)).1, hb1]
          simp only [show ¬ (wp + 2 - wp < 2) by omega, show ¬ ((7 : Int) % 2 = 1 ∧ (256 + v < 128 ∨ 256 + v > 223)) by omega, ↓reduceIte]
        · by_cases h3 : v ≥ -32768
          · have hs3 : msgpack_checked_msgpack_sint_size_typed v = 3 := by
              rw [hsz]; simp only [show ¬ (v < -1152921504606846976 ∨ v > 1152921504606846975) by omega, hv0, h1, h2, h3, ↓reduceIte]
            rw [hs3] at hfit ⊢
            simp only [show ¬ ((3 : Int) = 1) by omega, show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte]
            rw [put_u8_eq out wp 209 hwp0 (by omega) (by omega) (by omega)]
            have hw1 := write_be16_props (aU8VecSetTyped out wp 209) (wp + 1) (65536 + v) (by omega) (by omega) (by omega) (by rw [u8Len_set]; omega)
            dsimp only at hw1
            have htag : aU8VecRefTyped (msgpack_checked_write_be16_typed (aU8VecSetTyped out wp 209) (wp + 1) (65536 + v)) wp = 209 := by
              rw [hw1.2.1 wp hwp0 (by omega), u8Ref_set_same out wp 209 hwp0 (by omega) (by omega) (by omega)]
            refine ⟨by rw [hw1.1, u8Len_set], ?_⟩
            rw [htag, (msgpack_err_sint_canon_exact _ wp (wp + 3) 7 hwp0 (by rw [hw1.1, u8Len_set]; omega)).2.1, hw1.2.2]
            simp only [show ¬ (wp + 3 - wp < 3) by omega, show ¬ ((7 : Int) % 2 = 1 ∧ (65536 + v < 32768 ∨ 65536 + v > 65407)) by omega, ↓reduceIte]
          · by_cases h4 : v ≥ -2147483648
            · have hs5 : msgpack_checked_msgpack_sint_size_typed v = 5 := by
                rw [hsz]; simp only [show ¬ (v < -1152921504606846976 ∨ v > 1152921504606846975) by omega, hv0, h1, h2, h3, h4, ↓reduceIte]
              rw [hs5] at hfit ⊢
              simp only [show ¬ ((5 : Int) = 1) by omega, show ¬ ((5 : Int) = 2) by omega,
                         show ¬ ((5 : Int) = 3) by omega, ↓reduceDIte]
              rw [put_u8_eq out wp 210 hwp0 (by omega) (by omega) (by omega)]
              have hw1 := write_be32_props (aU8VecSetTyped out wp 210) (wp + 1) (4294967296 + v) (by omega) (by omega) (by omega) (by rw [u8Len_set]; omega)
              dsimp only at hw1
              have htag : aU8VecRefTyped (msgpack_checked_write_be32_typed (aU8VecSetTyped out wp 210) (wp + 1) (4294967296 + v)) wp = 210 := by
                rw [hw1.2.1 wp hwp0 (by omega), u8Ref_set_same out wp 210 hwp0 (by omega) (by omega) (by omega)]
              refine ⟨by rw [hw1.1, u8Len_set], ?_⟩
              rw [htag, (msgpack_err_sint_canon_exact _ wp (wp + 5) 7 hwp0 (by rw [hw1.1, u8Len_set]; omega)).2.2.1, hw1.2.2]
              simp only [show ¬ (wp + 5 - wp < 5) by omega,
                         show ¬ ((7 : Int) % 2 = 1 ∧ (4294967296 + v < 2147483648 ∨ 4294967296 + v > 4294934527)) by omega, ↓reduceIte]
            · have hs9 : msgpack_checked_msgpack_sint_size_typed v = 9 := by
                rw [hsz]; simp only [show ¬ (v < -1152921504606846976 ∨ v > 1152921504606846975) by omega, hv0, h1, h2, h3, h4, ↓reduceIte]
              rw [hs9] at hfit ⊢
              simp only [show ¬ ((9 : Int) = 1) by omega, show ¬ ((9 : Int) = 2) by omega,
                         show ¬ ((9 : Int) = 3) by omega, show ¬ ((9 : Int) = 5) by omega, ↓reduceDIte,
                         fdiv_pos_eq _ 4294967296 (by omega), fmod_pos_eq _ 4294967296 (by omega)]
              let mag := -1 - v
              let hi := 4294967295 - mag / 4294967296
              let lo := 4294967295 - mag % 4294967296
              have hhi_rng : 2147483648 ≤ hi ∧ hi ≤ 4294967295 := by omega
              have hlo_rng : 0 ≤ lo ∧ lo ≤ 4294967295 := by omega
              have hcanon64 : ¬ (hi < 2147483648 ∨ (hi = 4294967295 ∧ lo ≥ 2147483648)) := by omega
              rw [put_u8_eq out wp 211 hwp0 (by omega) (by omega) (by omega)]
              have hw1 := write_be32_props (aU8VecSetTyped out wp 211) (wp + 1) hi (by omega) hhi_rng.2 (by omega) (by rw [u8Len_set]; omega)
              have hw2 := write_be32_props (msgpack_checked_write_be32_typed (aU8VecSetTyped out wp 211) (wp + 1) hi) (wp + 5) lo hlo_rng.1 hlo_rng.2 (by omega) (by rw [hw1.1, u8Len_set]; omega)
              dsimp only at hw1 hw2
              have htag : aU8VecRefTyped (msgpack_checked_write_be32_typed (msgpack_checked_write_be32_typed (aU8VecSetTyped out wp 211) (wp + 1) hi) (wp + 5) lo) wp = 211 := by
                rw [hw2.2.1 wp hwp0 (by omega), hw1.2.1 wp hwp0 (by omega),
                    u8Ref_set_same out wp 211 hwp0 (by omega) (by omega) (by omega)]
              have hbehi : be32 (msgpack_checked_write_be32_typed (msgpack_checked_write_be32_typed (aU8VecSetTyped out wp 211) (wp + 1) hi) (wp + 5) lo) (wp + 1) = hi := by
                unfold be32 at hw1 ⊢
                rw [hw2.2.1 (wp + 1) (by omega) (by omega), hw2.2.1 (wp + 1 + 1) (by omega) (by omega),
                    hw2.2.1 (wp + 1 + 2) (by omega) (by omega), hw2.2.1 (wp + 1 + 3) (by omega) (by omega)]
                exact hw1.2.2
              refine ⟨by rw [hw2.1, hw1.1, u8Len_set], ?_⟩
              rw [htag, (msgpack_err_sint_canon_exact _ wp (wp + 9) 7 hwp0 (by rw [hw2.1, hw1.1, u8Len_set]; omega)).2.2.2, hbehi, hw2.2.2]
              simp only [show ¬ (wp + 9 - wp < 9) by omega, show ¬ ((7 : Int) % 2 = 1 ∧ (hi < 2147483648 ∨ hi = 4294967295 ∧ lo ≥ 2147483648)) by omega, ↓reduceIte]

/-- Exact UTF-8 fail-closed guard, bounds guard, and strict roundtrip for `msgpack-encode-str-into` & `msgpack-encode-bin-into`. -/
theorem msgpack_encode_str_bin_guarded_roundtrip (out src : List Int) (wp sp n : Int) :
    let sh := msgpack_checked_msgpack_str_hdr_size_typed n
    let bh := msgpack_checked_msgpack_bin_hdr_size_typed n
    ((sh = 0 ∨ sp < 0 ∨ sp + n > aU8VecLenTyped src ∨ wp < 0 ∨ wp + sh + n > aU8VecLenTyped out ∨
      ¬ Rfc3629Valid src sp (sp + n)) →
      msgpack_checked_msgpack_encode_str_into_typed out wp src sp n = out) ∧
    (sh > 0 → 0 ≤ sp → sp + n ≤ aU8VecLenTyped src → 0 ≤ wp → wp + sh + n ≤ aU8VecLenTyped out →
      Rfc3629Valid src sp (sp + n) →
      let w := msgpack_checked_msgpack_encode_str_into_typed out wp src sp n
      aU8VecLenTyped w = aU8VecLenTyped out ∧
      msgpack_checked_validate_scalar_typed w wp (wp + sh + n) (aU8VecRefTyped w wp) 7 = wp + sh + n) ∧
    ((bh = 0 ∨ sp < 0 ∨ sp + n > aU8VecLenTyped src ∨ wp < 0 ∨ wp + bh + n > aU8VecLenTyped out) →
      msgpack_checked_msgpack_encode_bin_into_typed out wp src sp n = out) ∧
    (bh > 0 → 0 ≤ sp → sp + n ≤ aU8VecLenTyped src → 0 ≤ wp → wp + bh + n ≤ aU8VecLenTyped out →
      let w := msgpack_checked_msgpack_encode_bin_into_typed out wp src sp n
      aU8VecLenTyped w = aU8VecLenTyped out ∧
      msgpack_checked_validate_scalar_typed w wp (wp + bh + n) (aU8VecRefTyped w wp) 7 = wp + bh + n) := by
  have hlen_o := u8Len_nonneg out; have hlen_s := u8Len_nonneg src
  have hsh := msgpack_encoder_sizes_exact.2.2.1 n
  have hbh := msgpack_encoder_sizes_exact.2.2.2.1 n
  dsimp only
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hbad; unfold msgpack_checked_msgpack_encode_str_into_typed; dsimp only
    have hcond : (if _h : msgpack_checked_msgpack_str_hdr_size_typed n = 0 then true
                  else if _h : !msgpack_checked_check_span_typed (aU8VecLenTyped src) sp n then true
                  else if _h : !msgpack_checked_check_span_typed (aU8VecLenTyped out) wp
                                 (msgpack_checked_msgpack_str_hdr_size_typed n + n) then true
                  else !msgpack_checked_msgpack_utf8_valid_span_p_typed src sp (sp + n)) = true := by
      by_cases h1 : msgpack_checked_msgpack_str_hdr_size_typed n = 0; · simp only [h1, ↓reduceDIte]
      simp only [h1, ↓reduceDIte]
      have hn0 : 0 ≤ n := by
        rw [hsh] at h1; split at h1 <;> omega
      cases h2 : msgpack_checked_check_span_typed (aU8VecLenTyped src) sp n
      · simp only [Bool.not_false, ↓reduceDIte]
      · simp only [Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        have hsrc_ok : 0 ≤ sp ∧ sp + n ≤ aU8VecLenTyped src := by rw [check_span_iff] at h2; omega
        cases h3 : msgpack_checked_check_span_typed (aU8VecLenTyped out) wp (msgpack_checked_msgpack_str_hdr_size_typed n + n)
        · simp only [Bool.not_false, ↓reduceDIte]
        · simp only [Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
          have hout_ok : 0 ≤ wp ∧ wp + msgpack_checked_msgpack_str_hdr_size_typed n + n ≤ aU8VecLenTyped out := by
            rw [check_span_iff] at h3; omega
          have hnv : ¬ Rfc3629Valid src sp (sp + n) := by
            rcases hbad with h | h | h | h | h | h <;> first | exact h | omega
          have huf : msgpack_checked_msgpack_utf8_valid_span_p_typed src sp (sp + n) = false := by
            rw [Bool.eq_false_iff]; intro ht; rw [msgpack_utf8_valid_span_iff] at ht; exact hnv ht.2.2.2
          simp only [huf, Bool.not_false]
    simp only [hcond, ↓reduceDIte]
  · intro hpos hsp0 hsp1 hwp0 hwp1 hv
    have hnr : 0 ≤ n ∧ n ≤ 4294967295 := by
      rw [hsh] at hpos; split at hpos <;> omega
    have hcs1 : msgpack_checked_check_span_typed (aU8VecLenTyped src) sp n = true :=
      (check_span_iff _ _ _).2 ⟨hlen_s, hsp0, by omega, hnr.1, by omega⟩
    have hcs2 : msgpack_checked_check_span_typed (aU8VecLenTyped out) wp (msgpack_checked_msgpack_str_hdr_size_typed n + n) = true :=
      (check_span_iff _ _ _).2 ⟨hlen_o, hwp0, by omega, by omega, by omega⟩
    have hu : msgpack_checked_msgpack_utf8_valid_span_p_typed src sp (sp + n) = true :=
      (msgpack_utf8_valid_span_iff src sp (sp + n)).2 ⟨hsp0, by omega, hsp1, hv⟩
    unfold msgpack_checked_msgpack_encode_str_into_typed; dsimp only
    simp only [show ¬ (msgpack_checked_msgpack_str_hdr_size_typed n = 0) by omega, hcs1, hcs2, hu,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    have hcopy_eq : ∀ (o1 : List Int) (h : Int),
        msgpack_checked_copy_u8_span_typed o1 (wp + h) src sp n hnr.1 =
        msgpack_checked_copy_u8_span_typed o1 (wp + h) src sp (n.toNat : Int) (by omega) := by
      intro o1 h; congr 1; omega
    by_cases hn1 : n < 32
    · have hs1 : msgpack_checked_msgpack_str_hdr_size_typed n = 1 := by
        rw [hsh]; simp only [show ¬ (n < 0 ∨ n > 4294967295) by omega, hn1, ↓reduceIte]
      simp only [hs1, ↓reduceDIte] at hwp1 ⊢
      rw [put_u8_eq out wp (160 + n) hwp0 (by omega) (by omega) (by omega), hcopy_eq]
      let w := msgpack_checked_copy_u8_span_typed (aU8VecSetTyped out wp (160 + n)) (wp + 1) src sp (n.toNat : Int) (by omega)
      have hcp := copy_u8_span_props n.toNat (aU8VecSetTyped out wp (160 + n)) (wp + 1) src sp (by omega) (by rw [u8Len_set]; omega) hsp0 (by omega)
      dsimp only at hcp
      have htag : aU8VecRefTyped w wp = 160 + n := by
        rw [hcp.2.1 wp hwp0 (by omega), u8Ref_set_same out wp (160 + n) hwp0 (by omega) (by omega) (by omega)]
      have hvw : Rfc3629Valid w (wp + 1) (wp + 1 + n) := by
        have h := rfc3629_valid_shift hv w (wp + 1) hsp0 (by omega) hsp1 (by rw [hcp.1, u8Len_set]; omega)
          (fun k hk0 hk1 => hcp.2.2 k hk0 (by omega))
        rw [show sp + n - sp = n by omega] at h; exact h
      change aU8VecLenTyped w = aU8VecLenTyped out ∧ msgpack_checked_validate_scalar_typed w wp (wp + 1 + n) (aU8VecRefTyped w wp) 7 = wp + 1 + n
      refine ⟨by rw [hcp.1, u8Len_set], ?_⟩
      rw [htag]
      unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_lo_typed
      simp only [show 160 + n ≤ 203 by omega, show ¬ (160 + n ≤ 127) by omega,
                 show 160 + n ≥ 160 by omega, show 160 + n ≤ 191 by omega,
                 decide_true, Bool.and_self, show 160 + n - 160 = n by omega, ↓reduceDIte]
      exact ((msgpack_err_str_canon_and_utf8_exact w wp (wp + 1 + n) 7 hwp0 (by rw [hcp.1, u8Len_set]; omega)).1 (wp + 1) n).2.2
        (by omega) (Or.inr ⟨by omega, by omega, by rw [hcp.1, u8Len_set]; omega, hvw⟩)
    · by_cases hn2 : n < 256
      · have hs2 : msgpack_checked_msgpack_str_hdr_size_typed n = 2 := by
          rw [hsh]; simp only [show ¬ (n < 0 ∨ n > 4294967295) by omega, hn1, hn2, ↓reduceIte]
        simp only [hs2, show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte] at hwp1 ⊢
        rw [put_u8_eq out wp 217 hwp0 (by omega) (by omega) (by omega),
            put_u8_eq _ (wp + 1) n (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega), hcopy_eq]
        let w := msgpack_checked_copy_u8_span_typed (aU8VecSetTyped (aU8VecSetTyped out wp 217) (wp + 1) n) (wp + 2) src sp (n.toNat : Int) (by omega)
        have hcp := copy_u8_span_props n.toNat (aU8VecSetTyped (aU8VecSetTyped out wp 217) (wp + 1) n) (wp + 2) src sp
          (by omega) (by rw [u8Len_set, u8Len_set]; omega) hsp0 (by omega)
        dsimp only at hcp
        have htag : aU8VecRefTyped w wp = 217 := by
          rw [hcp.2.1 wp hwp0 (by omega), u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp0 (by omega),
              u8Ref_set_same out wp 217 hwp0 (by omega) (by omega) (by omega)]
        have hb1 : aU8VecRefTyped w (wp + 1) = n := by
          rw [hcp.2.1 (wp + 1) (by omega) (by omega),
              u8Ref_set_same _ (wp + 1) n (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
        have hvw : Rfc3629Valid w (wp + 2) (wp + 2 + n) := by
          have h := rfc3629_valid_shift hv w (wp + 2) hsp0 (by omega) hsp1 (by rw [hcp.1, u8Len_set, u8Len_set]; omega)
            (fun k hk0 hk1 => hcp.2.2 k hk0 (by omega))
          rw [show sp + n - sp = n by omega] at h; exact h
        change aU8VecLenTyped w = aU8VecLenTyped out ∧ msgpack_checked_validate_scalar_typed w wp (wp + 2 + n) (aU8VecRefTyped w wp) 7 = wp + 2 + n
        refine ⟨by rw [hcp.1, u8Len_set, u8Len_set], ?_⟩
        rw [htag, (msgpack_err_str_canon_and_utf8_exact w wp (wp + 2 + n) 7 hwp0 (by rw [hcp.1, u8Len_set, u8Len_set]; omega)).2.1, hb1]
        simp only [show ¬ (wp + 2 + n - wp < 2) by omega, show ¬ ((7 : Int) % 2 = 1 ∧ n < 32) by omega, ↓reduceIte]
        exact ((msgpack_err_str_canon_and_utf8_exact w wp (wp + 2 + n) 7 hwp0 (by rw [hcp.1, u8Len_set, u8Len_set]; omega)).1 (wp + 2) n).2.2
          (by omega) (Or.inr ⟨by omega, by omega, by rw [hcp.1, u8Len_set, u8Len_set]; omega, hvw⟩)
      · by_cases hn3 : n < 65536
        · have hs3 : msgpack_checked_msgpack_str_hdr_size_typed n = 3 := by
            rw [hsh]; simp only [show ¬ (n < 0 ∨ n > 4294967295) by omega, hn1, hn2, hn3, ↓reduceIte]
          simp only [hs3, show ¬ ((3 : Int) = 1) by omega, show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte] at hwp1 ⊢
          rw [put_u8_eq out wp 218 hwp0 (by omega) (by omega) (by omega), hcopy_eq]
          let o1 := msgpack_checked_write_be16_typed (aU8VecSetTyped out wp 218) (wp + 1) n
          let w := msgpack_checked_copy_u8_span_typed o1 (wp + 3) src sp (n.toNat : Int) (by omega)
          have hw1 := write_be16_props (aU8VecSetTyped out wp 218) (wp + 1) n (by omega) (by omega) (by omega) (by rw [u8Len_set]; omega)
          dsimp only at hw1
          have hcp := copy_u8_span_props n.toNat o1 (wp + 3) src sp (by omega) (by rw [hw1.1, u8Len_set]; omega) hsp0 (by omega)
          dsimp only at hcp
          have htag : aU8VecRefTyped w wp = 218 := by
            rw [hcp.2.1 wp hwp0 (by omega), hw1.2.1 wp hwp0 (by omega),
                u8Ref_set_same out wp 218 hwp0 (by omega) (by omega) (by omega)]
          have hbe : be16 w (wp + 1) = n := by
            unfold be16 at hw1 ⊢
            rw [hcp.2.1 (wp + 1) (by omega) (by omega), hcp.2.1 (wp + 1 + 1) (by omega) (by omega)]
            exact hw1.2.2
          have hvw : Rfc3629Valid w (wp + 3) (wp + 3 + n) := by
            have h := rfc3629_valid_shift hv w (wp + 3) hsp0 (by omega) hsp1 (by rw [hcp.1, hw1.1, u8Len_set]; omega)
              (fun k hk0 hk1 => hcp.2.2 k hk0 (by omega))
            rw [show sp + n - sp = n by omega] at h; exact h
          change aU8VecLenTyped w = aU8VecLenTyped out ∧ msgpack_checked_validate_scalar_typed w wp (wp + 3 + n) (aU8VecRefTyped w wp) 7 = wp + 3 + n
          refine ⟨by rw [hcp.1, hw1.1, u8Len_set], ?_⟩
          rw [htag, (msgpack_err_str_canon_and_utf8_exact w wp (wp + 3 + n) 7 hwp0 (by rw [hcp.1, hw1.1, u8Len_set]; omega)).2.2.1, hbe]
          simp only [show ¬ (wp + 3 + n - wp < 3) by omega, show ¬ ((7 : Int) % 2 = 1 ∧ n < 256) by omega, ↓reduceIte]
          exact ((msgpack_err_str_canon_and_utf8_exact w wp (wp + 3 + n) 7 hwp0 (by rw [hcp.1, hw1.1, u8Len_set]; omega)).1 (wp + 3) n).2.2
            (by omega) (Or.inr ⟨by omega, by omega, by rw [hcp.1, hw1.1, u8Len_set]; omega, hvw⟩)
        · have hs5 : msgpack_checked_msgpack_str_hdr_size_typed n = 5 := by
            rw [hsh]; simp only [show ¬ (n < 0 ∨ n > 4294967295) by omega, hn1, hn2, hn3, ↓reduceIte]
          simp only [hs5, show ¬ ((5 : Int) = 1) by omega, show ¬ ((5 : Int) = 2) by omega, show ¬ ((5 : Int) = 3) by omega, ↓reduceDIte] at hwp1 ⊢
          rw [put_u8_eq out wp 219 hwp0 (by omega) (by omega) (by omega), hcopy_eq]
          let o1 := msgpack_checked_write_be32_typed (aU8VecSetTyped out wp 219) (wp + 1) n
          let w := msgpack_checked_copy_u8_span_typed o1 (wp + 5) src sp (n.toNat : Int) (by omega)
          have hw1 := write_be32_props (aU8VecSetTyped out wp 219) (wp + 1) n (by omega) (by omega) (by omega) (by rw [u8Len_set]; omega)
          dsimp only at hw1
          have hcp := copy_u8_span_props n.toNat o1 (wp + 5) src sp (by omega) (by rw [hw1.1, u8Len_set]; omega) hsp0 (by omega)
          dsimp only at hcp
          have htag : aU8VecRefTyped w wp = 219 := by
            rw [hcp.2.1 wp hwp0 (by omega), hw1.2.1 wp hwp0 (by omega),
                u8Ref_set_same out wp 219 hwp0 (by omega) (by omega) (by omega)]
          have hbe : be32 w (wp + 1) = n := by
            unfold be32 at hw1 ⊢
            rw [hcp.2.1 (wp + 1) (by omega) (by omega), hcp.2.1 (wp + 1 + 1) (by omega) (by omega),
                hcp.2.1 (wp + 1 + 2) (by omega) (by omega), hcp.2.1 (wp + 1 + 3) (by omega) (by omega)]
            exact hw1.2.2
          have hvw : Rfc3629Valid w (wp + 5) (wp + 5 + n) := by
            have h := rfc3629_valid_shift hv w (wp + 5) hsp0 (by omega) hsp1 (by rw [hcp.1, hw1.1, u8Len_set]; omega)
              (fun k hk0 hk1 => hcp.2.2 k hk0 (by omega))
            rw [show sp + n - sp = n by omega] at h; exact h
          change aU8VecLenTyped w = aU8VecLenTyped out ∧ msgpack_checked_validate_scalar_typed w wp (wp + 5 + n) (aU8VecRefTyped w wp) 7 = wp + 5 + n
          refine ⟨by rw [hcp.1, hw1.1, u8Len_set], ?_⟩
          rw [htag, (msgpack_err_str_canon_and_utf8_exact w wp (wp + 5 + n) 7 hwp0 (by rw [hcp.1, hw1.1, u8Len_set]; omega)).2.2.2, hbe]
          simp only [show ¬ (wp + 5 + n - wp < 5) by omega, show ¬ ((7 : Int) % 2 = 1 ∧ n < 65536) by omega, ↓reduceIte]
          exact ((msgpack_err_str_canon_and_utf8_exact w wp (wp + 5 + n) 7 hwp0 (by rw [hcp.1, hw1.1, u8Len_set]; omega)).1 (wp + 5) n).2.2
            (by omega) (Or.inr ⟨by omega, by omega, by rw [hcp.1, hw1.1, u8Len_set]; omega, hvw⟩)
  · intro hbad; unfold msgpack_checked_msgpack_encode_bin_into_typed; dsimp only
    have hcond : (if _h : msgpack_checked_msgpack_bin_hdr_size_typed n = 0 then true
                  else if _h : !msgpack_checked_check_span_typed (aU8VecLenTyped src) sp n then true
                  else !msgpack_checked_check_span_typed (aU8VecLenTyped out) wp
                         (msgpack_checked_msgpack_bin_hdr_size_typed n + n)) = true := by
      by_cases h1 : msgpack_checked_msgpack_bin_hdr_size_typed n = 0; · simp only [h1, ↓reduceDIte]
      simp only [h1, ↓reduceDIte]
      have hn0 : 0 ≤ n := by
        rw [hbh] at h1; split at h1 <;> omega
      cases h2 : msgpack_checked_check_span_typed (aU8VecLenTyped src) sp n
      · simp only [Bool.not_false, ↓reduceDIte]
      · simp only [Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        have hsrc_ok : 0 ≤ sp ∧ sp + n ≤ aU8VecLenTyped src := by rw [check_span_iff] at h2; omega
        have hf : msgpack_checked_check_span_typed (aU8VecLenTyped out) wp (msgpack_checked_msgpack_bin_hdr_size_typed n + n) = false := by
          rw [Bool.eq_false_iff]; intro ht; rw [check_span_iff] at ht; omega
        simp only [hf, Bool.not_false]
    simp only [hcond, ↓reduceDIte]
  · intro hpos hsp0 hsp1 hwp0 hwp1
    have hnr : 0 ≤ n ∧ n ≤ 4294967295 := by
      rw [hbh] at hpos; split at hpos <;> omega
    have hcs1 : msgpack_checked_check_span_typed (aU8VecLenTyped src) sp n = true :=
      (check_span_iff _ _ _).2 ⟨hlen_s, hsp0, by omega, hnr.1, by omega⟩
    have hcs2 : msgpack_checked_check_span_typed (aU8VecLenTyped out) wp (msgpack_checked_msgpack_bin_hdr_size_typed n + n) = true :=
      (check_span_iff _ _ _).2 ⟨hlen_o, hwp0, by omega, by omega, by omega⟩
    unfold msgpack_checked_msgpack_encode_bin_into_typed; dsimp only
    simp only [show ¬ (msgpack_checked_msgpack_bin_hdr_size_typed n = 0) by omega, hcs1, hcs2,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    have hcopy_eq : ∀ (o1 : List Int) (h : Int),
        msgpack_checked_copy_u8_span_typed o1 (wp + h) src sp n hnr.1 =
        msgpack_checked_copy_u8_span_typed o1 (wp + h) src sp (n.toNat : Int) (by omega) := by
      intro o1 h; congr 1; omega
    by_cases hn2 : n < 256
    · have hs2 : msgpack_checked_msgpack_bin_hdr_size_typed n = 2 := by
        rw [hbh]; simp only [show ¬ (n < 0 ∨ n > 4294967295) by omega, hn2, ↓reduceIte]
      simp only [hs2, ↓reduceDIte] at hwp1 ⊢
      rw [put_u8_eq out wp 196 hwp0 (by omega) (by omega) (by omega),
          put_u8_eq _ (wp + 1) n (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega), hcopy_eq]
      let w := msgpack_checked_copy_u8_span_typed (aU8VecSetTyped (aU8VecSetTyped out wp 196) (wp + 1) n) (wp + 2) src sp (n.toNat : Int) (by omega)
      have hcp := copy_u8_span_props n.toNat (aU8VecSetTyped (aU8VecSetTyped out wp 196) (wp + 1) n) (wp + 2) src sp
        (by omega) (by rw [u8Len_set, u8Len_set]; omega) hsp0 (by omega)
      dsimp only at hcp
      have htag : aU8VecRefTyped w wp = 196 := by
        rw [hcp.2.1 wp hwp0 (by omega), u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp0 (by omega),
            u8Ref_set_same out wp 196 hwp0 (by omega) (by omega) (by omega)]
      have hb1 : aU8VecRefTyped w (wp + 1) = n := by
        rw [hcp.2.1 (wp + 1) (by omega) (by omega),
            u8Ref_set_same _ (wp + 1) n (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
      change aU8VecLenTyped w = aU8VecLenTyped out ∧ msgpack_checked_validate_scalar_typed w wp (wp + 2 + n) (aU8VecRefTyped w wp) 7 = wp + 2 + n
      refine ⟨by rw [hcp.1, u8Len_set, u8Len_set], ?_⟩
      rw [htag, (msgpack_err_bin_and_ext_canon_exact w wp (wp + 2 + n) 7 hwp0 (by rw [hcp.1, u8Len_set, u8Len_set]; omega)).1, hb1]
      simp only [show ¬ (wp + 2 + n - wp < 2) by omega, show ¬ (n > wp + 2 + n - (wp + 2)) by omega, ↓reduceIte]
    · by_cases hn3 : n < 65536
      · have hs3 : msgpack_checked_msgpack_bin_hdr_size_typed n = 3 := by
          rw [hbh]; simp only [show ¬ (n < 0 ∨ n > 4294967295) by omega, hn2, hn3, ↓reduceIte]
        simp only [hs3, show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte] at hwp1 ⊢
        rw [put_u8_eq out wp 197 hwp0 (by omega) (by omega) (by omega), hcopy_eq]
        let o1 := msgpack_checked_write_be16_typed (aU8VecSetTyped out wp 197) (wp + 1) n
        let w := msgpack_checked_copy_u8_span_typed o1 (wp + 3) src sp (n.toNat : Int) (by omega)
        have hw1 := write_be16_props (aU8VecSetTyped out wp 197) (wp + 1) n (by omega) (by omega) (by omega) (by rw [u8Len_set]; omega)
        dsimp only at hw1
        have hcp := copy_u8_span_props n.toNat o1 (wp + 3) src sp (by omega) (by rw [hw1.1, u8Len_set]; omega) hsp0 (by omega)
        dsimp only at hcp
        have htag : aU8VecRefTyped w wp = 197 := by
          rw [hcp.2.1 wp hwp0 (by omega), hw1.2.1 wp hwp0 (by omega),
              u8Ref_set_same out wp 197 hwp0 (by omega) (by omega) (by omega)]
        have hbe : be16 w (wp + 1) = n := by
          unfold be16 at hw1 ⊢
          rw [hcp.2.1 (wp + 1) (by omega) (by omega), hcp.2.1 (wp + 1 + 1) (by omega) (by omega)]
          exact hw1.2.2
        change aU8VecLenTyped w = aU8VecLenTyped out ∧ msgpack_checked_validate_scalar_typed w wp (wp + 3 + n) (aU8VecRefTyped w wp) 7 = wp + 3 + n
        refine ⟨by rw [hcp.1, hw1.1, u8Len_set], ?_⟩
        rw [htag, (msgpack_err_bin_and_ext_canon_exact w wp (wp + 3 + n) 7 hwp0 (by rw [hcp.1, hw1.1, u8Len_set]; omega)).2.1, hbe]
        simp only [show ¬ (wp + 3 + n - wp < 3) by omega, show ¬ ((7 : Int) % 2 = 1 ∧ n < 256) by omega,
                   show ¬ (n > wp + 3 + n - (wp + 3)) by omega, ↓reduceIte]
      · have hs5 : msgpack_checked_msgpack_bin_hdr_size_typed n = 5 := by
          rw [hbh]; simp only [show ¬ (n < 0 ∨ n > 4294967295) by omega, hn2, hn3, ↓reduceIte]
        simp only [hs5, show ¬ ((5 : Int) = 2) by omega, show ¬ ((5 : Int) = 3) by omega, ↓reduceDIte] at hwp1 ⊢
        rw [put_u8_eq out wp 198 hwp0 (by omega) (by omega) (by omega), hcopy_eq]
        let o1 := msgpack_checked_write_be32_typed (aU8VecSetTyped out wp 198) (wp + 1) n
        let w := msgpack_checked_copy_u8_span_typed o1 (wp + 5) src sp (n.toNat : Int) (by omega)
        have hw1 := write_be32_props (aU8VecSetTyped out wp 198) (wp + 1) n (by omega) (by omega) (by omega) (by rw [u8Len_set]; omega)
        dsimp only at hw1
        have hcp := copy_u8_span_props n.toNat o1 (wp + 5) src sp (by omega) (by rw [hw1.1, u8Len_set]; omega) hsp0 (by omega)
        dsimp only at hcp
        have htag : aU8VecRefTyped w wp = 198 := by
          rw [hcp.2.1 wp hwp0 (by omega), hw1.2.1 wp hwp0 (by omega),
              u8Ref_set_same out wp 198 hwp0 (by omega) (by omega) (by omega)]
        have hbe : be32 w (wp + 1) = n := by
          unfold be32 at hw1 ⊢
          rw [hcp.2.1 (wp + 1) (by omega) (by omega), hcp.2.1 (wp + 1 + 1) (by omega) (by omega),
              hcp.2.1 (wp + 1 + 2) (by omega) (by omega), hcp.2.1 (wp + 1 + 3) (by omega) (by omega)]
          exact hw1.2.2
        change aU8VecLenTyped w = aU8VecLenTyped out ∧ msgpack_checked_validate_scalar_typed w wp (wp + 5 + n) (aU8VecRefTyped w wp) 7 = wp + 5 + n
        refine ⟨by rw [hcp.1, hw1.1, u8Len_set], ?_⟩
        rw [htag, (msgpack_err_bin_and_ext_canon_exact w wp (wp + 5 + n) 7 hwp0 (by rw [hcp.1, hw1.1, u8Len_set]; omega)).2.2.1, hbe]
        simp only [show ¬ (wp + 5 + n - wp < 5) by omega, show ¬ ((7 : Int) % 2 = 1 ∧ n < 65536) by omega,
                   show ¬ (n > wp + 5 + n - (wp + 5)) by omega, ↓reduceIte]

/-- Exact fail-closed bounds & canonical header roundtrip for `array-hdr`, `map-hdr`, and `ext-hdr` encoders. -/
theorem msgpack_encode_container_ext_hdr_roundtrip (out : List Int) (wp cnt ext_type elen : Int) :
    let ah := msgpack_checked_msgpack_array_hdr_size_typed cnt
    let eh := msgpack_checked_msgpack_ext_hdr_size_typed elen
    ((ah = 0 ∨ wp < 0 ∨ wp + ah > aU8VecLenTyped out) →
      msgpack_checked_msgpack_encode_array_hdr_into_typed out wp cnt = out ∧
      msgpack_checked_msgpack_encode_map_hdr_into_typed out wp cnt = out) ∧
    (ah > 0 → 0 ≤ wp → wp + ah ≤ aU8VecLenTyped out →
      let wa := msgpack_checked_msgpack_encode_array_hdr_into_typed out wp cnt
      let wm := msgpack_checked_msgpack_encode_map_hdr_into_typed out wp cnt
      aU8VecLenTyped wa = aU8VecLenTyped out ∧
      msgpack_checked_container_children_typed wa wp (wp + ah) (aU8VecRefTyped wa wp) 7 = cnt ∧
      aU8VecLenTyped wm = aU8VecLenTyped out ∧
      msgpack_checked_container_children_typed wm wp (wp + ah) (aU8VecRefTyped wm wp) 7 = 2 * cnt) ∧
    ((eh = 0 ∨ ext_type < -128 ∨ ext_type > 127 ∨ wp < 0 ∨ wp + eh > aU8VecLenTyped out) →
      msgpack_checked_msgpack_encode_ext_hdr_into_typed out wp ext_type elen = out) ∧
    (eh > 0 → -128 ≤ ext_type → ext_type ≤ 127 → 0 ≤ wp → wp + eh + elen ≤ aU8VecLenTyped out →
      let we := msgpack_checked_msgpack_encode_ext_hdr_into_typed out wp ext_type elen
      aU8VecLenTyped we = aU8VecLenTyped out ∧
      msgpack_checked_validate_scalar_typed we wp (wp + eh + elen) (aU8VecRefTyped we wp) 7 = wp + eh + elen) := by
  have hlen := u8Len_nonneg out
  have hah := msgpack_encoder_sizes_exact.2.2.2.2.1 cnt
  have heh := msgpack_encoder_sizes_exact.2.2.2.2.2.2 elen
  dsimp only
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold msgpack_checked_msgpack_encode_array_hdr_into_typed msgpack_checked_msgpack_encode_map_hdr_into_typed
    rw [msgpack_encoder_sizes_exact.2.2.2.2.2.1 cnt]; dsimp only
    by_cases hz : msgpack_checked_msgpack_array_hdr_size_typed cnt = 0
    · simp only [hz, ↓reduceDIte, and_self]
    · have hcs : msgpack_checked_check_span_typed (aU8VecLenTyped out) wp (msgpack_checked_msgpack_array_hdr_size_typed cnt) = false := by
        rw [Bool.eq_false_iff]; intro ht; rw [check_span_iff] at ht; omega
      simp only [hz, hcs, Bool.not_false, ↓reduceDIte, and_self]
  · intro hpos hwp0 hfit
    have hcr : 0 ≤ cnt ∧ cnt ≤ 4294967295 := by
      rw [hah] at hpos; split at hpos <;> omega
    have hcs : msgpack_checked_check_span_typed (aU8VecLenTyped out) wp (msgpack_checked_msgpack_array_hdr_size_typed cnt) = true :=
      (check_span_iff _ _ _).2 ⟨hlen, hwp0, by omega, by omega, by omega⟩
    unfold msgpack_checked_msgpack_encode_array_hdr_into_typed msgpack_checked_msgpack_encode_map_hdr_into_typed
    rw [msgpack_encoder_sizes_exact.2.2.2.2.2.1 cnt]; dsimp only
    simp only [show ¬ (msgpack_checked_msgpack_array_hdr_size_typed cnt = 0) by omega, hcs, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    by_cases hc1 : cnt < 16
    · have hs1 : msgpack_checked_msgpack_array_hdr_size_typed cnt = 1 := by
        rw [hah]; simp only [show ¬ (cnt < 0 ∨ cnt > 4294967295) by omega, hc1, ↓reduceIte]
      rw [hs1] at hfit ⊢; simp only [↓reduceDIte]
      rw [put_u8_eq out wp (144 + cnt) hwp0 (by omega) (by omega) (by omega),
          put_u8_eq out wp (128 + cnt) hwp0 (by omega) (by omega) (by omega),
          u8Len_set, u8Len_set,
          u8Ref_set_same out wp (144 + cnt) hwp0 (by omega) (by omega) (by omega),
          u8Ref_set_same out wp (128 + cnt) hwp0 (by omega) (by omega) (by omega)]
      refine ⟨rfl, ?_, rfl, ?_⟩
      · rw [(msgpack_err_container_canon_and_eof_exact _ wp (wp + 1) 7 hwp0 (by rw [u8Len_set]; omega)).2.1 (144 + cnt) (by omega) (by omega)]; omega
      · rw [(msgpack_err_container_canon_and_eof_exact _ wp (wp + 1) 7 hwp0 (by rw [u8Len_set]; omega)).1 (128 + cnt) (by omega) (by omega)]; omega
    · by_cases hc2 : cnt < 65536
      · have hs3 : msgpack_checked_msgpack_array_hdr_size_typed cnt = 3 := by
          rw [hah]; simp only [show ¬ (cnt < 0 ∨ cnt > 4294967295) by omega, hc1, hc2, ↓reduceIte]
        rw [hs3] at hfit ⊢; simp only [show ¬ ((3 : Int) = 1) by omega, ↓reduceDIte]
        rw [put_u8_eq out wp 220 hwp0 (by omega) (by omega) (by omega),
            put_u8_eq out wp 222 hwp0 (by omega) (by omega) (by omega)]
        let wa := msgpack_checked_write_be16_typed (aU8VecSetTyped out wp 220) (wp + 1) cnt
        let wm := msgpack_checked_write_be16_typed (aU8VecSetTyped out wp 222) (wp + 1) cnt
        have hwa := write_be16_props (aU8VecSetTyped out wp 220) (wp + 1) cnt (by omega) (by omega) (by omega) (by rw [u8Len_set]; omega)
        have hwm := write_be16_props (aU8VecSetTyped out wp 222) (wp + 1) cnt (by omega) (by omega) (by omega) (by rw [u8Len_set]; omega)
        dsimp only at hwa hwm
        have hta : aU8VecRefTyped wa wp = 220 := by
          rw [hwa.2.1 wp hwp0 (by omega), u8Ref_set_same out wp 220 hwp0 (by omega) (by omega) (by omega)]
        have htm : aU8VecRefTyped wm wp = 222 := by
          rw [hwm.2.1 wp hwp0 (by omega), u8Ref_set_same out wp 222 hwp0 (by omega) (by omega) (by omega)]
        refine ⟨by rw [hwa.1, u8Len_set], ?_, by rw [hwm.1, u8Len_set], ?_⟩
        · change msgpack_checked_container_children_typed wa wp (wp + 3) (aU8VecRefTyped wa wp) 7 = cnt
          rw [hta, (msgpack_err_container_canon_and_eof_exact wa wp (wp + 3) 7 hwp0 (by rw [hwa.1, u8Len_set]; omega)).2.2.1, hwa.2.2]
          simp only [show ¬ (wp + 3 - wp < 3) by omega, show ¬ ((7 : Int) % 2 = 1 ∧ cnt < 16) by omega, ↓reduceIte]
        · change msgpack_checked_container_children_typed wm wp (wp + 3) (aU8VecRefTyped wm wp) 7 = 2 * cnt
          rw [htm, (msgpack_err_container_canon_and_eof_exact wm wp (wp + 3) 7 hwp0 (by rw [hwm.1, u8Len_set]; omega)).2.2.2.2.1, hwm.2.2]
          simp only [show ¬ (wp + 3 - wp < 3) by omega, show ¬ ((7 : Int) % 2 = 1 ∧ cnt < 16) by omega, ↓reduceIte]; omega
      · have hs5 : msgpack_checked_msgpack_array_hdr_size_typed cnt = 5 := by
          rw [hah]; simp only [show ¬ (cnt < 0 ∨ cnt > 4294967295) by omega, hc1, hc2, ↓reduceIte]
        rw [hs5] at hfit ⊢; simp only [show ¬ ((5 : Int) = 1) by omega, show ¬ ((5 : Int) = 3) by omega, ↓reduceDIte]
        rw [put_u8_eq out wp 221 hwp0 (by omega) (by omega) (by omega),
            put_u8_eq out wp 223 hwp0 (by omega) (by omega) (by omega)]
        let wa := msgpack_checked_write_be32_typed (aU8VecSetTyped out wp 221) (wp + 1) cnt
        let wm := msgpack_checked_write_be32_typed (aU8VecSetTyped out wp 223) (wp + 1) cnt
        have hwa := write_be32_props (aU8VecSetTyped out wp 221) (wp + 1) cnt (by omega) (by omega) (by omega) (by rw [u8Len_set]; omega)
        have hwm := write_be32_props (aU8VecSetTyped out wp 223) (wp + 1) cnt (by omega) (by omega) (by omega) (by rw [u8Len_set]; omega)
        dsimp only at hwa hwm
        have hta : aU8VecRefTyped wa wp = 221 := by
          rw [hwa.2.1 wp hwp0 (by omega), u8Ref_set_same out wp 221 hwp0 (by omega) (by omega) (by omega)]
        have htm : aU8VecRefTyped wm wp = 223 := by
          rw [hwm.2.1 wp hwp0 (by omega), u8Ref_set_same out wp 223 hwp0 (by omega) (by omega) (by omega)]
        refine ⟨by rw [hwa.1, u8Len_set], ?_, by rw [hwm.1, u8Len_set], ?_⟩
        · change msgpack_checked_container_children_typed wa wp (wp + 5) (aU8VecRefTyped wa wp) 7 = cnt
          rw [hta, (msgpack_err_container_canon_and_eof_exact wa wp (wp + 5) 7 hwp0 (by rw [hwa.1, u8Len_set]; omega)).2.2.2.1, hwa.2.2]
          simp only [show ¬ (wp + 5 - wp < 5) by omega, show ¬ ((7 : Int) % 2 = 1 ∧ cnt < 65536) by omega, ↓reduceIte]
        · change msgpack_checked_container_children_typed wm wp (wp + 5) (aU8VecRefTyped wm wp) 7 = 2 * cnt
          rw [htm, (msgpack_err_container_canon_and_eof_exact wm wp (wp + 5) 7 hwp0 (by rw [hwm.1, u8Len_set]; omega)).2.2.2.2.2, hwm.2.2]
          simp only [show ¬ (wp + 5 - wp < 5) by omega, show ¬ ((7 : Int) % 2 = 1 ∧ cnt < 65536) by omega, ↓reduceIte]; omega
  · intro hbad; unfold msgpack_checked_msgpack_encode_ext_hdr_into_typed; dsimp only
    have hcond : (if _h : msgpack_checked_msgpack_ext_hdr_size_typed elen = 0 then true
                  else if _h : ext_type < -128 then true
                  else if _h : ext_type > 127 then true
                  else !msgpack_checked_check_span_typed (aU8VecLenTyped out) wp
                         (msgpack_checked_msgpack_ext_hdr_size_typed elen)) = true := by
      by_cases h1 : msgpack_checked_msgpack_ext_hdr_size_typed elen = 0; · simp only [h1, ↓reduceDIte]
      simp only [h1, ↓reduceDIte]
      by_cases h2 : ext_type < -128; · simp only [h2, ↓reduceDIte]
      simp only [h2, ↓reduceDIte]
      by_cases h3 : ext_type > 127; · simp only [h3, ↓reduceDIte]
      simp only [h3, ↓reduceDIte]
      have hf : msgpack_checked_check_span_typed (aU8VecLenTyped out) wp (msgpack_checked_msgpack_ext_hdr_size_typed elen) = false := by
        rw [Bool.eq_false_iff]; intro ht; rw [check_span_iff] at ht; omega
      simp only [hf, Bool.not_false]
    simp only [hcond, ↓reduceDIte]
  · intro hpos het0 het1 hwp0 hfit
    have her : 0 ≤ elen ∧ elen ≤ 4294967295 := by
      rw [heh] at hpos; split at hpos <;> omega
    have hcs : msgpack_checked_check_span_typed (aU8VecLenTyped out) wp (msgpack_checked_msgpack_ext_hdr_size_typed elen) = true :=
      (check_span_iff _ _ _).2 ⟨hlen, hwp0, by omega, by omega, by omega⟩
    let tb := if ext_type < 0 then ext_type + 256 else ext_type
    have htb : 0 ≤ tb ∧ tb ≤ 255 := by dsimp only [tb]; split <;> omega
    unfold msgpack_checked_msgpack_encode_ext_hdr_into_typed; dsimp only
    simp only [show ¬ (msgpack_checked_msgpack_ext_hdr_size_typed elen = 0) by omega,
               show ¬ (ext_type < -128) by omega, show ¬ (ext_type > 127) by omega,
               hcs, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    have htb_eq : (if _h : ext_type < 0 then ext_type + 256 else ext_type) = tb := by
      dsimp only [tb]; split <;> simp_all
    rw [htb_eq]
    by_cases he1 : elen = 1
    · subst he1
      have hs : msgpack_checked_msgpack_ext_hdr_size_typed 1 = 2 := by decide
      rw [hs] at hfit ⊢; simp only [↓reduceDIte]
      rw [put_u8_eq out wp 212 hwp0 (by omega) (by omega) (by omega),
          put_u8_eq _ (wp + 1) tb (by omega) (by rw [u8Len_set]; omega) htb.1 htb.2]
      let we := aU8VecSetTyped (aU8VecSetTyped out wp 212) (wp + 1) tb
      have htag : aU8VecRefTyped we wp = 212 := by
        rw [u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp0 (by omega), u8Ref_set_same out wp 212 hwp0 (by omega) (by omega) (by omega)]
      change aU8VecLenTyped we = aU8VecLenTyped out ∧ msgpack_checked_validate_scalar_typed we wp (wp + 2 + 1) (aU8VecRefTyped we wp) 7 = wp + 2 + 1
      refine ⟨by rw [u8Len_set, u8Len_set], ?_⟩
      rw [htag, (msgpack_err_bin_and_ext_canon_exact we wp (wp + 2 + 1) 7 hwp0 (by rw [u8Len_set, u8Len_set]; omega)).2.2.2.2.2.2.1]
      simp only [show ¬ (wp + 2 + 1 - wp < 3) by omega, ↓reduceIte]; omega
    · by_cases he2 : elen = 2
      · subst he2
        have hs : msgpack_checked_msgpack_ext_hdr_size_typed 2 = 2 := by decide
        rw [hs] at hfit ⊢; simp only [show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte]
        rw [put_u8_eq out wp 213 hwp0 (by omega) (by omega) (by omega),
            put_u8_eq _ (wp + 1) tb (by omega) (by rw [u8Len_set]; omega) htb.1 htb.2]
        let we := aU8VecSetTyped (aU8VecSetTyped out wp 213) (wp + 1) tb
        have htag : aU8VecRefTyped we wp = 213 := by
          rw [u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp0 (by omega), u8Ref_set_same out wp 213 hwp0 (by omega) (by omega) (by omega)]
        change aU8VecLenTyped we = aU8VecLenTyped out ∧ msgpack_checked_validate_scalar_typed we wp (wp + 2 + 2) (aU8VecRefTyped we wp) 7 = wp + 2 + 2
        refine ⟨by rw [u8Len_set, u8Len_set], ?_⟩
        rw [htag, (msgpack_err_bin_and_ext_canon_exact we wp (wp + 2 + 2) 7 hwp0 (by rw [u8Len_set, u8Len_set]; omega)).2.2.2.2.2.2.2.1]
        simp only [show ¬ (wp + 2 + 2 - wp < 4) by omega, ↓reduceIte]; omega
      · by_cases he4 : elen = 4
        · subst he4
          have hs : msgpack_checked_msgpack_ext_hdr_size_typed 4 = 2 := by decide
          rw [hs] at hfit ⊢; simp only [show ¬ ((4 : Int) = 1) by omega, show ¬ ((4 : Int) = 2) by omega, ↓reduceDIte]
          rw [put_u8_eq out wp 214 hwp0 (by omega) (by omega) (by omega),
              put_u8_eq _ (wp + 1) tb (by omega) (by rw [u8Len_set]; omega) htb.1 htb.2]
          let we := aU8VecSetTyped (aU8VecSetTyped out wp 214) (wp + 1) tb
          have htag : aU8VecRefTyped we wp = 214 := by
            rw [u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp0 (by omega), u8Ref_set_same out wp 214 hwp0 (by omega) (by omega) (by omega)]
          change aU8VecLenTyped we = aU8VecLenTyped out ∧ msgpack_checked_validate_scalar_typed we wp (wp + 2 + 4) (aU8VecRefTyped we wp) 7 = wp + 2 + 4
          refine ⟨by rw [u8Len_set, u8Len_set], ?_⟩
          rw [htag, (msgpack_err_bin_and_ext_canon_exact we wp (wp + 2 + 4) 7 hwp0 (by rw [u8Len_set, u8Len_set]; omega)).2.2.2.2.2.2.2.2.1]
          simp only [show ¬ (wp + 2 + 4 - wp < 6) by omega, ↓reduceIte]; omega
        · by_cases he8 : elen = 8
          · subst he8
            have hs : msgpack_checked_msgpack_ext_hdr_size_typed 8 = 2 := by decide
            rw [hs] at hfit ⊢
            simp only [show ¬ ((8 : Int) = 1) by omega, show ¬ ((8 : Int) = 2) by omega, show ¬ ((8 : Int) = 4) by omega, ↓reduceDIte]
            rw [put_u8_eq out wp 215 hwp0 (by omega) (by omega) (by omega),
                put_u8_eq _ (wp + 1) tb (by omega) (by rw [u8Len_set]; omega) htb.1 htb.2]
            let we := aU8VecSetTyped (aU8VecSetTyped out wp 215) (wp + 1) tb
            have htag : aU8VecRefTyped we wp = 215 := by
              rw [u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp0 (by omega), u8Ref_set_same out wp 215 hwp0 (by omega) (by omega) (by omega)]
            change aU8VecLenTyped we = aU8VecLenTyped out ∧ msgpack_checked_validate_scalar_typed we wp (wp + 2 + 8) (aU8VecRefTyped we wp) 7 = wp + 2 + 8
            refine ⟨by rw [u8Len_set, u8Len_set], ?_⟩
            rw [htag, (msgpack_err_bin_and_ext_canon_exact we wp (wp + 2 + 8) 7 hwp0 (by rw [u8Len_set, u8Len_set]; omega)).2.2.2.2.2.2.2.2.2.1]
            simp only [show ¬ (wp + 2 + 8 - wp < 10) by omega, ↓reduceIte]; omega
          · by_cases he16 : elen = 16
            · subst he16
              have hs : msgpack_checked_msgpack_ext_hdr_size_typed 16 = 2 := by decide
              rw [hs] at hfit ⊢
              simp only [show ¬ ((16 : Int) = 1) by omega, show ¬ ((16 : Int) = 2) by omega,
                         show ¬ ((16 : Int) = 4) by omega, show ¬ ((16 : Int) = 8) by omega, ↓reduceDIte]
              rw [put_u8_eq out wp 216 hwp0 (by omega) (by omega) (by omega),
                  put_u8_eq _ (wp + 1) tb (by omega) (by rw [u8Len_set]; omega) htb.1 htb.2]
              let we := aU8VecSetTyped (aU8VecSetTyped out wp 216) (wp + 1) tb
              have htag : aU8VecRefTyped we wp = 216 := by
                rw [u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp0 (by omega), u8Ref_set_same out wp 216 hwp0 (by omega) (by omega) (by omega)]
              change aU8VecLenTyped we = aU8VecLenTyped out ∧ msgpack_checked_validate_scalar_typed we wp (wp + 2 + 16) (aU8VecRefTyped we wp) 7 = wp + 2 + 16
              refine ⟨by rw [u8Len_set, u8Len_set], ?_⟩
              rw [htag, (msgpack_err_bin_and_ext_canon_exact we wp (wp + 2 + 16) 7 hwp0 (by rw [u8Len_set, u8Len_set]; omega)).2.2.2.2.2.2.2.2.2.2]
              simp only [show ¬ (wp + 2 + 16 - wp < 18) by omega, ↓reduceIte]; omega
            · simp only [he1, he2, he4, he8, he16, ↓reduceDIte]
              by_cases he256 : elen < 256
              · have hs : msgpack_checked_msgpack_ext_hdr_size_typed elen = 3 := by
                  rw [heh]; simp only [show ¬ (elen < 0 ∨ elen > 4294967295) by omega,
                                       show ¬ (elen = 1 ∨ elen = 2 ∨ elen = 4 ∨ elen = 8 ∨ elen = 16) by omega, he256, ↓reduceIte]
                rw [hs] at hfit ⊢; simp only [he256, ↓reduceDIte]
                rw [put_u8_eq out wp 199 hwp0 (by omega) (by omega) (by omega),
                    put_u8_eq _ (wp + 1) elen (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega),
                    put_u8_eq _ (wp + 2) tb (by omega) (by rw [u8Len_set, u8Len_set]; omega) htb.1 htb.2]
                let we := aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped out wp 199) (wp + 1) elen) (wp + 2) tb
                have htag : aU8VecRefTyped we wp = 199 := by
                  rw [u8Ref_set_ne _ (wp + 2) wp _ (by omega) hwp0 (by omega),
                      u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp0 (by omega),
                      u8Ref_set_same out wp 199 hwp0 (by omega) (by omega) (by omega)]
                have hb1 : aU8VecRefTyped we (wp + 1) = elen := by
                  rw [u8Ref_set_ne _ (wp + 2) (wp + 1) _ (by omega) (by omega) (by omega),
                      u8Ref_set_same _ (wp + 1) elen (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
                have hce : MsgpackCanonExt8Len elen := ⟨her.1, by omega, he1, he2, he4, he8, he16⟩
                change aU8VecLenTyped we = aU8VecLenTyped out ∧ msgpack_checked_validate_scalar_typed we wp (wp + 3 + elen) (aU8VecRefTyped we wp) 7 = wp + 3 + elen
                refine ⟨by rw [u8Len_set, u8Len_set, u8Len_set], ?_⟩
                rw [htag, (msgpack_err_bin_and_ext_canon_exact we wp (wp + 3 + elen) 7 hwp0 (by rw [u8Len_set, u8Len_set, u8Len_set]; omega)).2.2.2.1, hb1]
                simp only [show ¬ (wp + 3 + elen - wp < 3) by omega,
                           show ¬ ((7 : Int) % 2 = 1 ∧ ¬ MsgpackCanonExt8Len elen) from fun h => h.2 hce,
                           show ¬ (elen > wp + 3 + elen - (wp + 3)) by omega, ↓reduceIte]
              · by_cases he65536 : elen < 65536
                · have hs : msgpack_checked_msgpack_ext_hdr_size_typed elen = 4 := by
                    rw [heh]; simp only [show ¬ (elen < 0 ∨ elen > 4294967295) by omega,
                                         show ¬ (elen = 1 ∨ elen = 2 ∨ elen = 4 ∨ elen = 8 ∨ elen = 16) by omega, he256, he65536, ↓reduceIte]
                  rw [hs] at hfit ⊢; simp only [he256, he65536, ↓reduceDIte]
                  rw [put_u8_eq out wp 200 hwp0 (by omega) (by omega) (by omega)]
                  let o1 := msgpack_checked_write_be16_typed (aU8VecSetTyped out wp 200) (wp + 1) elen
                  have hw1 := write_be16_props (aU8VecSetTyped out wp 200) (wp + 1) elen (by omega) (by omega) (by omega) (by rw [u8Len_set]; omega)
                  dsimp only at hw1
                  rw [put_u8_eq o1 (wp + 3) tb (by omega) (by rw [hw1.1, u8Len_set]; omega) htb.1 htb.2]
                  let we := aU8VecSetTyped o1 (wp + 3) tb
                  have htag : aU8VecRefTyped we wp = 200 := by
                    rw [u8Ref_set_ne o1 (wp + 3) wp _ (by omega) hwp0 (by omega),
                        hw1.2.1 wp hwp0 (by omega), u8Ref_set_same out wp 200 hwp0 (by omega) (by omega) (by omega)]
                  have hbe : be16 we (wp + 1) = elen := by
                    unfold be16 at hw1 ⊢
                    rw [u8Ref_set_ne o1 (wp + 3) (wp + 1) _ (by omega) (by omega) (by omega),
                        u8Ref_set_ne o1 (wp + 3) (wp + 1 + 1) _ (by omega) (by omega) (by omega)]
                    exact hw1.2.2
                  change aU8VecLenTyped we = aU8VecLenTyped out ∧ msgpack_checked_validate_scalar_typed we wp (wp + 4 + elen) (aU8VecRefTyped we wp) 7 = wp + 4 + elen
                  refine ⟨by rw [u8Len_set, hw1.1, u8Len_set], ?_⟩
                  rw [htag, (msgpack_err_bin_and_ext_canon_exact we wp (wp + 4 + elen) 7 hwp0 (by rw [u8Len_set, hw1.1, u8Len_set]; omega)).2.2.2.2.1, hbe]
                  simp only [show ¬ (wp + 4 + elen - wp < 4) by omega, show ¬ ((7 : Int) % 2 = 1 ∧ elen < 256) by omega,
                             show ¬ (elen > wp + 4 + elen - (wp + 4)) by omega, ↓reduceIte]
                · have hs : msgpack_checked_msgpack_ext_hdr_size_typed elen = 6 := by
                    rw [heh]; simp only [show ¬ (elen < 0 ∨ elen > 4294967295) by omega,
                                         show ¬ (elen = 1 ∨ elen = 2 ∨ elen = 4 ∨ elen = 8 ∨ elen = 16) by omega, he256, he65536, ↓reduceIte]
                  rw [hs] at hfit ⊢; simp only [he256, he65536, ↓reduceDIte]
                  rw [put_u8_eq out wp 201 hwp0 (by omega) (by omega) (by omega)]
                  let o1 := msgpack_checked_write_be32_typed (aU8VecSetTyped out wp 201) (wp + 1) elen
                  have hw1 := write_be32_props (aU8VecSetTyped out wp 201) (wp + 1) elen (by omega) (by omega) (by omega) (by rw [u8Len_set]; omega)
                  dsimp only at hw1
                  rw [put_u8_eq o1 (wp + 5) tb (by omega) (by rw [hw1.1, u8Len_set]; omega) htb.1 htb.2]
                  let we := aU8VecSetTyped o1 (wp + 5) tb
                  have htag : aU8VecRefTyped we wp = 201 := by
                    rw [u8Ref_set_ne o1 (wp + 5) wp _ (by omega) hwp0 (by omega),
                        hw1.2.1 wp hwp0 (by omega), u8Ref_set_same out wp 201 hwp0 (by omega) (by omega) (by omega)]
                  have hbe : be32 we (wp + 1) = elen := by
                    unfold be32 at hw1 ⊢
                    rw [u8Ref_set_ne o1 (wp + 5) (wp + 1) _ (by omega) (by omega) (by omega),
                        u8Ref_set_ne o1 (wp + 5) (wp + 1 + 1) _ (by omega) (by omega) (by omega),
                        u8Ref_set_ne o1 (wp + 5) (wp + 1 + 2) _ (by omega) (by omega) (by omega),
                        u8Ref_set_ne o1 (wp + 5) (wp + 1 + 3) _ (by omega) (by omega) (by omega)]
                    exact hw1.2.2
                  change aU8VecLenTyped we = aU8VecLenTyped out ∧ msgpack_checked_validate_scalar_typed we wp (wp + 6 + elen) (aU8VecRefTyped we wp) 7 = wp + 6 + elen
                  refine ⟨by rw [u8Len_set, hw1.1, u8Len_set], ?_⟩
                  rw [htag, (msgpack_err_bin_and_ext_canon_exact we wp (wp + 6 + elen) 7 hwp0 (by rw [u8Len_set, hw1.1, u8Len_set]; omega)).2.2.2.2.2.1, hbe]
                  simp only [show ¬ (wp + 6 + elen - wp < 6) by omega, show ¬ ((7 : Int) % 2 = 1 ∧ elen < 65536) by omega,
                             show ¬ (elen > wp + 6 + elen - (wp + 6)) by omega, ↓reduceIte]

/-- Exact NaN fail-closed guard, bounds guard, and roundtrip validation for `f32-bits-into` and `f64-bits-into`. -/
theorem msgpack_encode_float_bits_nan_guarded_roundtrip (out : List Int) (wp bits hi lo : Int) (reject_nan : Bool) :
    ((bits < 0 ∨ bits > 4294967295 ∨ (reject_nan = true ∧ Ieee754F32NaN bits) ∨ wp < 0 ∨ wp + 5 > aU8VecLenTyped out) →
      msgpack_checked_msgpack_encode_f32_bits_into_typed out wp bits reject_nan = out) ∧
    (0 ≤ bits → bits ≤ 4294967295 → ¬ Ieee754F32NaN bits → 0 ≤ wp → wp + 5 ≤ aU8VecLenTyped out →
      let w := msgpack_checked_msgpack_encode_f32_bits_into_typed out wp bits reject_nan
      aU8VecLenTyped w = aU8VecLenTyped out ∧
      msgpack_checked_validate_scalar_typed w wp (wp + 5) (aU8VecRefTyped w wp) 7 = wp + 5) ∧
    ((hi < 0 ∨ hi > 4294967295 ∨ lo < 0 ∨ lo > 4294967295 ∨ (reject_nan = true ∧ Ieee754F64NaN hi lo) ∨
      wp < 0 ∨ wp + 9 > aU8VecLenTyped out) →
      msgpack_checked_msgpack_encode_f64_bits_into_typed out wp hi lo reject_nan = out) ∧
    (0 ≤ hi → hi ≤ 4294967295 → 0 ≤ lo → lo ≤ 4294967295 → ¬ Ieee754F64NaN hi lo → 0 ≤ wp → wp + 9 ≤ aU8VecLenTyped out →
      let w := msgpack_checked_msgpack_encode_f64_bits_into_typed out wp hi lo reject_nan
      aU8VecLenTyped w = aU8VecLenTyped out ∧
      msgpack_checked_validate_scalar_typed w wp (wp + 9) (aU8VecRefTyped w wp) 7 = wp + 9) := by
  have hlen := u8Len_nonneg out
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hbad; unfold msgpack_checked_msgpack_encode_f32_bits_into_typed
    have hcond : (if _h : bits < 0 then true
                  else if _h : bits > 4294967295 then true
                  else if _h : (if _h : reject_nan then msgpack_checked_msgpack_f32_nan_p_typed bits else false) then true
                  else !msgpack_checked_check_span_typed (aU8VecLenTyped out) wp 5) = true := by
      by_cases h1 : bits < 0; · simp only [h1, ↓reduceDIte]
      simp only [h1, ↓reduceDIte]
      by_cases h2 : bits > 4294967295; · simp only [h2, ↓reduceDIte]
      simp only [h2, ↓reduceDIte]
      by_cases h3 : (if _h : reject_nan then msgpack_checked_msgpack_f32_nan_p_typed bits else false) = true
      · simp only [h3, ↓reduceDIte]
      simp only [h3, ↓reduceDIte]
      have hnotnan : ¬ (reject_nan = true ∧ Ieee754F32NaN bits) := by
        intro ⟨hr, hn⟩; apply h3; rw [hr]; simp only [↓reduceDIte]; exact (msgpack_f32_nan_exact bits).2 hn
      have hf : msgpack_checked_check_span_typed (aU8VecLenTyped out) wp 5 = false := by
        rw [Bool.eq_false_iff]; intro ht; rw [check_span_iff] at ht
        rcases hbad with h | h | h | h | h <;> first | exact hnotnan h | omega
      simp only [hf, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
    simp only [hcond, ↓reduceDIte]
  · intro hb0 hb1 hnn hwp0 hfit; dsimp only
    have hcs : msgpack_checked_check_span_typed (aU8VecLenTyped out) wp 5 = true :=
      (check_span_iff _ _ _).2 ⟨hlen, hwp0, by omega, by omega, by omega⟩
    have hnf : msgpack_checked_msgpack_f32_nan_p_typed bits = false := by
      rw [Bool.eq_false_iff]; intro ht; exact hnn ((msgpack_f32_nan_exact bits).1 ht)
    unfold msgpack_checked_msgpack_encode_f32_bits_into_typed
    have hcond : (if _h : bits < 0 then true
                  else if _h : bits > 4294967295 then true
                  else if _h : (if _h : reject_nan then msgpack_checked_msgpack_f32_nan_p_typed bits else false) then true
                  else !msgpack_checked_check_span_typed (aU8VecLenTyped out) wp 5) = false := by
      simp only [show ¬ (bits < 0) by omega, show ¬ (bits > 4294967295) by omega, hnf, hcs, Bool.not_true, ↓reduceDIte]
      cases reject_nan <;> simp
    simp only [hcond, Bool.false_eq_true, ↓reduceDIte]
    rw [put_u8_eq out wp 202 hwp0 (by omega) (by omega) (by omega)]
    let w := msgpack_checked_write_be32_typed (aU8VecSetTyped out wp 202) (wp + 1) bits
    have hw1 := write_be32_props (aU8VecSetTyped out wp 202) (wp + 1) bits hb0 hb1 (by omega) (by rw [u8Len_set]; omega)
    dsimp only at hw1
    have htag : aU8VecRefTyped w wp = 202 := by
      rw [hw1.2.1 wp hwp0 (by omega), u8Ref_set_same out wp 202 hwp0 (by omega) (by omega) (by omega)]
    change aU8VecLenTyped w = aU8VecLenTyped out ∧ msgpack_checked_validate_scalar_typed w wp (wp + 5) (aU8VecRefTyped w wp) 7 = wp + 5
    refine ⟨by rw [hw1.1, u8Len_set], ?_⟩
    rw [htag, (msgpack_err_float_nan_exact w wp (wp + 5) 7 hwp0 (by rw [hw1.1, u8Len_set]; omega)).1, hw1.2.2]
    simp only [show ¬ (wp + 5 - wp < 5) by omega, hnn, and_false, ↓reduceIte]
  · intro hbad; unfold msgpack_checked_msgpack_encode_f64_bits_into_typed
    have hcond : (if _h : hi < 0 then true
                  else if _h : hi > 4294967295 then true
                  else if _h : lo < 0 then true
                  else if _h : lo > 4294967295 then true
                  else if _h : (if _h : reject_nan then msgpack_checked_msgpack_f64_nan_p_typed hi lo else false) then true
                  else !msgpack_checked_check_span_typed (aU8VecLenTyped out) wp 9) = true := by
      by_cases h1 : hi < 0; · simp only [h1, ↓reduceDIte]
      simp only [h1, ↓reduceDIte]
      by_cases h2 : hi > 4294967295; · simp only [h2, ↓reduceDIte]
      simp only [h2, ↓reduceDIte]
      by_cases h3 : lo < 0; · simp only [h3, ↓reduceDIte]
      simp only [h3, ↓reduceDIte]
      by_cases h4 : lo > 4294967295; · simp only [h4, ↓reduceDIte]
      simp only [h4, ↓reduceDIte]
      by_cases h5 : (if _h : reject_nan then msgpack_checked_msgpack_f64_nan_p_typed hi lo else false) = true
      · simp only [h5, ↓reduceDIte]
      simp only [h5, ↓reduceDIte]
      have hnotnan : ¬ (reject_nan = true ∧ Ieee754F64NaN hi lo) := by
        intro ⟨hr, hn⟩; apply h5; rw [hr]; simp only [↓reduceDIte]; exact (msgpack_f64_nan_exact hi lo).2 hn
      have hf : msgpack_checked_check_span_typed (aU8VecLenTyped out) wp 9 = false := by
        rw [Bool.eq_false_iff]; intro ht; rw [check_span_iff] at ht
        rcases hbad with h | h | h | h | h | h | h <;> first | exact hnotnan h | omega
      simp only [hf, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
    simp only [hcond, ↓reduceDIte]
  · intro hh0 hh1 hl0 hl1 hnn hwp0 hfit; dsimp only
    have hcs : msgpack_checked_check_span_typed (aU8VecLenTyped out) wp 9 = true :=
      (check_span_iff _ _ _).2 ⟨hlen, hwp0, by omega, by omega, by omega⟩
    have hnf : msgpack_checked_msgpack_f64_nan_p_typed hi lo = false := by
      rw [Bool.eq_false_iff]; intro ht; exact hnn ((msgpack_f64_nan_exact hi lo).1 ht)
    unfold msgpack_checked_msgpack_encode_f64_bits_into_typed
    have hcond : (if _h : hi < 0 then true
                  else if _h : hi > 4294967295 then true
                  else if _h : lo < 0 then true
                  else if _h : lo > 4294967295 then true
                  else if _h : (if _h : reject_nan then msgpack_checked_msgpack_f64_nan_p_typed hi lo else false) then true
                  else !msgpack_checked_check_span_typed (aU8VecLenTyped out) wp 9) = false := by
      simp only [show ¬ (hi < 0) by omega, show ¬ (hi > 4294967295) by omega,
                 show ¬ (lo < 0) by omega, show ¬ (lo > 4294967295) by omega, hnf, hcs, Bool.not_true, ↓reduceDIte]
      cases reject_nan <;> simp
    simp only [hcond, Bool.false_eq_true, ↓reduceDIte]
    rw [put_u8_eq out wp 203 hwp0 (by omega) (by omega) (by omega)]
    let o1 := msgpack_checked_write_be32_typed (aU8VecSetTyped out wp 203) (wp + 1) hi
    let w := msgpack_checked_write_be32_typed o1 (wp + 5) lo
    have hw1 := write_be32_props (aU8VecSetTyped out wp 203) (wp + 1) hi hh0 hh1 (by omega) (by rw [u8Len_set]; omega)
    have hw2 := write_be32_props o1 (wp + 5) lo hl0 hl1 (by omega) (by rw [hw1.1, u8Len_set]; omega)
    dsimp only at hw1 hw2
    have htag : aU8VecRefTyped w wp = 203 := by
      rw [hw2.2.1 wp hwp0 (by omega), hw1.2.1 wp hwp0 (by omega), u8Ref_set_same out wp 203 hwp0 (by omega) (by omega) (by omega)]
    have hbehi : be32 w (wp + 1) = hi := by
      unfold be32 at hw1 ⊢
      rw [hw2.2.1 (wp + 1) (by omega) (by omega), hw2.2.1 (wp + 1 + 1) (by omega) (by omega),
          hw2.2.1 (wp + 1 + 2) (by omega) (by omega), hw2.2.1 (wp + 1 + 3) (by omega) (by omega)]
      exact hw1.2.2
    change aU8VecLenTyped w = aU8VecLenTyped out ∧ msgpack_checked_validate_scalar_typed w wp (wp + 9) (aU8VecRefTyped w wp) 7 = wp + 9
    refine ⟨by rw [hw2.1, hw1.1, u8Len_set], ?_⟩
    rw [htag, (msgpack_err_float_nan_exact w wp (wp + 9) 7 hwp0 (by rw [hw2.1, hw1.1, u8Len_set]; omega)).2, hbehi, hw2.2.2]
    simp only [show ¬ (wp + 9 - wp < 9) by omega, hnn, and_false, ↓reduceIte]

/-- Container headers with positive child count `c` (`count` for arrays, `2 * count` for maps)
    push exact `c` onto `stk[sp + 1]` and set `stk[0] = sp + 1` in `val-step-stk`. -/
theorem msgpack_val_step_stk_pushes_exact_children
    (buf : List Int) (pos end_ sp flags : Int) (stk : List Int)
    (hpos : 0 ≤ pos) (hpos_lt : pos < aU8VecLenTyped buf)
    (hsp0 : 0 ≤ sp) (hstk : sp + 1 < aI64VecLenTyped stk)
    (hcont : MsgpackContainerByte (aU8VecRefTyped buf pos))
    (hc_pos : 0 < msgpack_checked_container_children_typed buf pos end_ (aU8VecRefTyped buf pos) flags) :
    let c := msgpack_checked_container_children_typed buf pos end_ (aU8VecRefTyped buf pos) flags
    let stk1 := msgpack_checked_val_step_stk_typed buf pos end_ sp flags stk
    aI64VecRefTyped stk1 0 = sp + 1 ∧
    aI64VecRefTyped stk1 (sp + 1) = c := by
  dsimp only; unfold msgpack_checked_val_step_stk_typed; dsimp only
  rw [get_u8_eq buf pos hpos hpos_lt]
  have hb := u8Ref_bounds buf pos
  have hcb : msgpack_checked_container_byte_p_typed (aU8VecRefTyped buf pos) = true :=
    (msgpack_format_byte_partition _ hb.1 hb.2).1.2 hcont
  simp only [hcb, show msgpack_checked_container_children_typed buf pos end_ (aU8VecRefTyped buf pos) flags > 0 by omega,
             ↓reduceDIte]
  rw [put_i64_eq stk (sp + 1) _ (by omega) hstk,
      put_i64_eq _ 0 (sp + 1) (by omega) (by rw [i64Len_set]; omega)]
  refine ⟨i64Ref_set_same _ 0 (sp + 1) (by omega) (by rw [i64Len_set]; omega), ?_⟩
  rw [i64Ref_set_ne _ 0 (sp + 1) (sp + 1) (by omega) (by omega) (by omega),
      i64Ref_set_same stk (sp + 1) _ (by omega) hstk]

private def eval_clear_stack_top (stk : List Int) (sp : Int) : Nat → List Int
  | 0 => stk
  | k + 1 =>
    if sp ≤ 0 then stk
    else eval_clear_stack_top (msgpack_checked_put_i64_typed stk sp 0) (sp - 1) k

private theorem eval_clear_stack_top_eq (stk : List Int) (sp : Int) (h : sp ≥ 0) :
    msgpack_checked_clear_stack_top_typed stk sp h = eval_clear_stack_top stk sp sp.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simp only [Int.toNat_natCast]
  induction k generalizing stk with
  | zero => unfold msgpack_checked_clear_stack_top_typed eval_clear_stack_top; simp
  | succ m ih =>
    conv => lhs; unfold msgpack_checked_clear_stack_top_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    unfold eval_clear_stack_top
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    exact ih _ (by omega)

private def eval_fail_clean (stk : List Int) (sp code : Int) : List Int :=
  msgpack_checked_put_i64_typed
    (if sp > 0 then eval_clear_stack_top stk sp sp.toNat else eval_clear_stack_top stk 0 0) 0 code

private theorem eval_fail_clean_eq (stk : List Int) (sp code : Int) :
    msgpack_checked_fail_clean_typed stk sp code = eval_fail_clean stk sp code := by
  unfold msgpack_checked_fail_clean_typed eval_fail_clean
  by_cases h : sp > 0
  · simp only [h, ↓reduceDIte, ↓reduceIte, eval_clear_stack_top_eq]
  · simp only [h, ↓reduceDIte, ↓reduceIte, eval_clear_stack_top_eq]; rfl

private def eval_unwind_stack (stk : List Int) (sp : Int) : Nat → List Int
  | 0 => msgpack_checked_put_i64_typed stk 0 0
  | k + 1 =>
    if sp ≤ 0 then msgpack_checked_put_i64_typed stk 0 0
    else
      let r := msgpack_checked_get_i64_typed stk sp
      if r > 1 then msgpack_checked_put_i64_typed (msgpack_checked_put_i64_typed stk sp (r - 1)) 0 sp
      else eval_unwind_stack (msgpack_checked_put_i64_typed stk sp 0) (sp - 1) k

private theorem eval_unwind_stack_eq (stk : List Int) (sp : Int) (h : sp ≥ 0) :
    msgpack_checked_unwind_stack_typed stk sp h = eval_unwind_stack stk sp sp.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simp only [Int.toNat_natCast]
  induction k generalizing stk with
  | zero => unfold msgpack_checked_unwind_stack_typed eval_unwind_stack; simp
  | succ m ih =>
    conv => lhs; unfold msgpack_checked_unwind_stack_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    unfold eval_unwind_stack
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    by_cases hr : msgpack_checked_get_i64_typed stk (↑(m + 1)) > 1
    · simp only [hr, ↓reduceDIte, ↓reduceIte]
    · simp only [hr, ↓reduceDIte, ↓reduceIte]; exact ih _ (by omega)

private def eval_utf8_loop (buf : List Int) (i end_ : Int) : Nat → Bool
  | 0 => if i ≥ end_ then decide (i = end_) else false
  | k + 1 =>
    if i ≥ end_ then decide (i = end_)
    else
      let st := msgpack_checked_utf8_step_typed buf i end_
      if ((decide (st > 0)) && (decide (st ≤ end_ - i))) = true then
        eval_utf8_loop buf (i + st) end_ k
      else false

private theorem eval_utf8_loop_eq (buf : List Int) (i end_ rem : Int) (h : rem ≥ 0) :
    msgpack_checked_utf8_loop_typed buf i end_ rem h = eval_utf8_loop buf i end_ rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simp only [Int.toNat_natCast]
  induction k generalizing i with
  | zero =>
    unfold msgpack_checked_utf8_loop_typed eval_utf8_loop
    by_cases h1 : i ≥ end_ <;> simp [h1]
  | succ m ih =>
    conv => lhs; unfold msgpack_checked_utf8_loop_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    unfold eval_utf8_loop
    by_cases h1 : i ≥ end_
    · simp [h1]
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
      by_cases hc : ((decide (msgpack_checked_utf8_step_typed buf i end_ > 0)) &&
                     (decide (msgpack_checked_utf8_step_typed buf i end_ ≤ end_ - i))) = true
      · simp only [hc, ↓reduceDIte, ↓reduceIte]; exact ih _ (by omega)
      · simp only [hc, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]

private def eval_utf8_valid_span (buf : List Int) (pos end_ : Int) : Bool :=
  if ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
      (decide (end_ > aU8VecLenTyped buf))) = true then false
  else eval_utf8_loop buf pos end_ (end_ - pos).toNat

private theorem eval_utf8_valid_span_eq (buf : List Int) (pos end_ : Int) :
    msgpack_checked_msgpack_utf8_valid_span_p_typed buf pos end_ = eval_utf8_valid_span buf pos end_ := by
  unfold msgpack_checked_msgpack_utf8_valid_span_p_typed eval_utf8_valid_span
  by_cases h : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
                (decide (end_ > aU8VecLenTyped buf))) = true
  · simp only [h, ↓reduceDIte, ↓reduceIte]
  · simp only [h, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte, eval_utf8_loop_eq]

private def eval_validate_str_body (buf : List Int) (p end_ slen flags : Int) : Int :=
  if slen > end_ - p then -2
  else if (if msgpack_checked_flag_utf8_p_typed flags = true then !eval_utf8_valid_span buf p (p + slen) else false) = true then -7
  else p + slen

private theorem eval_validate_str_body_eq (buf : List Int) (p end_ slen flags : Int) :
    msgpack_checked_validate_str_body_typed buf p end_ slen flags = eval_validate_str_body buf p end_ slen flags := by
  unfold msgpack_checked_validate_str_body_typed eval_validate_str_body
  simp only [eval_utf8_valid_span_eq]
  repeat (first | rfl | (split <;> try rfl))

private def eval_val_loop
    (itemFn : List Int → Int → Int → Int → Int → Int → Int → Int)
    (stepFn : List Int → Int → Int → Int → Int → List Int → List Int)
    (buf : List Int) (pos end_ sp max_depth budget flags : Int) (is_stream : Bool) (stk : List Int) : Nat → List Int
  | 0 => eval_fail_clean stk sp (-2)
  | k + 1 =>
    if pos ≥ end_ then eval_fail_clean stk sp (-2)
    else
      let npos := itemFn buf pos end_ sp max_depth budget flags
      if npos < 0 then eval_fail_clean stk sp npos
      else
        let stk1 := stepFn buf pos end_ sp flags stk
        let nsp := msgpack_checked_get_i64_typed stk1 0
        if nsp > 0 then
          eval_val_loop itemFn stepFn buf npos end_ nsp max_depth
            (msgpack_checked_val_next_budget_typed buf pos end_ budget flags) flags is_stream stk1 k
        else if (!is_stream) = true then msgpack_checked_put_i64_typed stk1 0 npos
        else if npos = end_ then msgpack_checked_put_i64_typed stk1 0 end_
        else if budget ≤ 0 then msgpack_checked_put_i64_typed stk1 0 (-5)
        else eval_val_loop itemFn stepFn buf npos end_ 0 max_depth (budget - 1) flags true stk1 k

private theorem eval_val_loop_eq (buf : List Int) (pos end_ sp max_depth budget flags : Int)
    (is_stream : Bool) (stk : List Int) (rem : Int) (h : rem ≥ 0) :
    msgpack_checked_val_loop_typed buf pos end_ sp max_depth budget flags is_stream stk rem h =
      eval_val_loop (fun b p e s m bu fl => msgpack_checked_val_item_next_typed b p e s m bu fl)
        (fun b p e s fl st => msgpack_checked_val_step_stk_typed b p e s fl st)
        buf pos end_ sp max_depth budget flags is_stream stk rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simp only [Int.toNat_natCast]
  induction k generalizing pos sp budget is_stream stk with
  | zero =>
    unfold msgpack_checked_val_loop_typed eval_val_loop
    by_cases h1 : pos ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte, eval_fail_clean_eq]
    · simp only [h1, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte, eval_fail_clean_eq]
  | succ m ih =>
    conv => lhs; unfold msgpack_checked_val_loop_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    unfold eval_val_loop
    dsimp only
    by_cases h1 : pos ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte, eval_fail_clean_eq]
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
      by_cases h2 : msgpack_checked_val_item_next_typed buf pos end_ sp max_depth budget flags < 0
      · simp only [h2, ↓reduceDIte, ↓reduceIte, eval_fail_clean_eq]
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
        by_cases h3 : msgpack_checked_get_i64_typed (msgpack_checked_val_step_stk_typed buf pos end_ sp flags stk) 0 > 0
        · simp only [h3, ↓reduceDIte, ↓reduceIte]; exact ih _ _ _ _ _ (by omega)
        · simp only [h3, ↓reduceDIte, ↓reduceIte]
          by_cases h4 : (!is_stream) = true
          · simp only [h4, ↓reduceDIte, ↓reduceIte]
          · simp only [h4, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
            by_cases h5 : msgpack_checked_val_item_next_typed buf pos end_ sp max_depth budget flags = end_
            · simp only [h5, ↓reduceDIte, ↓reduceIte]
            · simp only [h5, ↓reduceDIte, ↓reduceIte]
              by_cases h6 : budget ≤ 0
              · simp only [h6, ↓reduceDIte, ↓reduceIte]
              · simp only [h6, ↓reduceDIte, ↓reduceIte]; exact ih _ _ _ _ _ (by omega)

private def eval_validate_scalar (buf : List Int) (pos end_ b flags : Int) : Int :=
  if b ≤ 203 then
    let rem := end_ - pos
    let canon := msgpack_checked_flag_canon_p_typed flags
    if b ≤ 127 then pos + 1
    else if (decide (b ≥ 160) && decide (b ≤ 191)) = true then eval_validate_str_body buf (pos + 1) end_ (b - 160) flags
    else if b = 192 then pos + 1
    else if b = 193 then -3
    else if (decide (b = 194) || decide (b = 195)) = true then pos + 1
    else if b = 196 then
      if rem < 2 then -2 else let n := msgpack_checked_get_u8_typed buf (pos + 1); if n > end_ - (pos + 2) then -2 else pos + 2 + n
    else if b = 197 then
      if rem < 3 then -2 else let n := msgpack_checked_read_be16_typed buf (pos + 1); if (canon && decide (n < 256)) = true then -6 else if n > end_ - (pos + 3) then -2 else pos + 3 + n
    else if b = 198 then
      if rem < 5 then -2 else let n := msgpack_checked_read_be32_typed buf (pos + 1); if (canon && decide (n < 65536)) = true then -6 else if n > end_ - (pos + 5) then -2 else pos + 5 + n
    else if b = 199 then
      if rem < 3 then -2 else let n := msgpack_checked_get_u8_typed buf (pos + 1); if (if canon = true then !msgpack_checked_msgpack_ext8_len_canon_p_typed n else false) = true then -6 else if n > end_ - (pos + 3) then -2 else pos + 3 + n
    else if b = 200 then
      if rem < 4 then -2 else let n := msgpack_checked_read_be16_typed buf (pos + 1); if (canon && decide (n < 256)) = true then -6 else if n > end_ - (pos + 4) then -2 else pos + 4 + n
    else if b = 201 then
      if rem < 6 then -2 else let n := msgpack_checked_read_be32_typed buf (pos + 1); if (canon && decide (n < 65536)) = true then -6 else if n > end_ - (pos + 6) then -2 else pos + 6 + n
    else if b = 202 then
      if rem < 5 then -2 else if (if msgpack_checked_flag_no_nan_p_typed flags = true then msgpack_checked_msgpack_f32_nan_p_typed (msgpack_checked_read_be32_typed buf (pos + 1)) else false) = true then -8 else pos + 5
    else
      if rem < 9 then -2 else if (if msgpack_checked_flag_no_nan_p_typed flags = true then msgpack_checked_msgpack_f64_nan_p_typed (msgpack_checked_read_be32_typed buf (pos + 1)) (msgpack_checked_read_be32_typed buf (pos + 5)) else false) = true then -8 else pos + 9
  else
    let rem := end_ - pos
    let canon := msgpack_checked_flag_canon_p_typed flags
    if b = 204 then if rem < 2 then -2 else if (if canon = true then decide (msgpack_checked_get_u8_typed buf (pos + 1) < 128) else false) = true then -6 else pos + 2
    else if b = 205 then if rem < 3 then -2 else if (if canon = true then decide (msgpack_checked_read_be16_typed buf (pos + 1) < 256) else false) = true then -6 else pos + 3
    else if b = 206 then if rem < 5 then -2 else if (if canon = true then decide (msgpack_checked_read_be32_typed buf (pos + 1) < 65536) else false) = true then -6 else pos + 5
    else if b = 207 then if rem < 9 then -2 else if (if canon = true then decide (msgpack_checked_read_be32_typed buf (pos + 1) = 0) else false) = true then -6 else pos + 9
    else if b = 208 then if rem < 2 then -2 else let u := msgpack_checked_get_u8_typed buf (pos + 1); if (canon && (decide (u < 128) || decide (u > 223))) = true then -6 else pos + 2
    else if b = 209 then if rem < 3 then -2 else let u := msgpack_checked_read_be16_typed buf (pos + 1); if (canon && (decide (u < 32768) || decide (u > 65407))) = true then -6 else pos + 3
    else if b = 210 then if rem < 5 then -2 else let u := msgpack_checked_read_be32_typed buf (pos + 1); if (canon && (decide (u < 2147483648) || decide (u > 4294934527))) = true then -6 else pos + 5
    else if b = 211 then if rem < 9 then -2 else let hi := msgpack_checked_read_be32_typed buf (pos + 1); let lo := msgpack_checked_read_be32_typed buf (pos + 5); if (canon && (decide (hi < 2147483648) || (decide (hi = 4294967295) && decide (lo ≥ 2147483648)))) = true then -6 else pos + 9
    else if b = 212 then if rem < 3 then -2 else pos + 3
    else if b = 213 then if rem < 4 then -2 else pos + 4
    else if b = 214 then if rem < 6 then -2 else pos + 6
    else if b = 215 then if rem < 10 then -2 else pos + 10
    else if b = 216 then if rem < 18 then -2 else pos + 18
    else if b = 217 then if rem < 2 then -2 else let n := msgpack_checked_get_u8_typed buf (pos + 1); if (canon && decide (n < 32)) = true then -6 else eval_validate_str_body buf (pos + 2) end_ n flags
    else if b = 218 then if rem < 3 then -2 else let n := msgpack_checked_read_be16_typed buf (pos + 1); if (canon && decide (n < 256)) = true then -6 else eval_validate_str_body buf (pos + 3) end_ n flags
    else if b = 219 then if rem < 5 then -2 else let n := msgpack_checked_read_be32_typed buf (pos + 1); if (canon && decide (n < 65536)) = true then -6 else eval_validate_str_body buf (pos + 5) end_ n flags
    else pos + 1

private theorem eval_validate_scalar_eq (buf : List Int) (pos end_ b flags : Int) :
    msgpack_checked_validate_scalar_typed buf pos end_ b flags = eval_validate_scalar buf pos end_ b flags := by
  unfold msgpack_checked_validate_scalar_typed msgpack_checked_validate_scalar_lo_typed
         msgpack_checked_validate_scalar_hi_typed eval_validate_scalar
  simp only [eval_validate_str_body_eq, dite_eq_ite]
  repeat (first | rfl | (split <;> try (simp only [dite_eq_ite]; rfl)))

private def eval_val_item_next (buf : List Int) (pos end_ sp max_depth budget flags : Int) : Int :=
  let b := msgpack_checked_get_u8_typed buf pos
  if msgpack_checked_container_byte_p_typed b = true then
    let children := msgpack_checked_container_children_typed buf pos end_ b flags
    if children < 0 then children
    else if sp ≥ max_depth then -4
    else if children > budget then -5
    else pos + msgpack_checked_container_hdr_len_typed b
  else eval_validate_scalar buf pos end_ b flags

private theorem eval_val_item_next_eq (buf : List Int) (pos end_ sp max_depth budget flags : Int) :
    msgpack_checked_val_item_next_typed buf pos end_ sp max_depth budget flags =
      eval_val_item_next buf pos end_ sp max_depth budget flags := by
  unfold msgpack_checked_val_item_next_typed eval_val_item_next
  simp only [eval_validate_scalar_eq]
  repeat (first | rfl | (split <;> try rfl))

private def eval_validate_into (buf : List Int) (pos end_ max_depth max_items flags : Int) (stk : List Int) : List Int :=
  let blen := aU8VecLenTyped buf
  let need := msgpack_checked_msgpack_stack_len_typed max_depth
  if (if pos < 0 then true else if end_ < pos then true else if end_ > blen then true
      else if need < 1 then true else if aI64VecLenTyped stk < need then true
      else if max_items ≤ 0 then true else !msgpack_checked_flags_valid_p_typed flags) = true then
    msgpack_checked_put_i64_typed stk 0 (-1)
  else if pos = end_ then msgpack_checked_put_i64_typed stk 0 (-2)
  else eval_val_loop eval_val_item_next (fun b p e s fl st => msgpack_checked_val_step_stk_typed b p e s fl st)
         buf pos end_ 0 max_depth (max_items - 1) flags false stk (end_ - pos).toNat

private theorem eval_validate_into_eq (buf : List Int) (pos end_ max_depth max_items flags : Int) (stk : List Int) :
    msgpack_checked_msgpack_validate_into_typed buf pos end_ max_depth max_items flags stk =
      eval_validate_into buf pos end_ max_depth max_items flags stk := by
  unfold msgpack_checked_msgpack_validate_into_typed eval_validate_into
  have hfn : (fun b p e s m bu fl => msgpack_checked_val_item_next_typed b p e s m bu fl) = eval_val_item_next := by
    funext b p e s m bu fl; exact eval_val_item_next_eq _ _ _ _ _ _ _
  dsimp only
  simp only [dite_eq_ite]
  by_cases h1 : (if pos < 0 then true else if end_ < pos then true else if end_ > aU8VecLenTyped buf then true
      else if msgpack_checked_msgpack_stack_len_typed max_depth < 1 then true
      else if aI64VecLenTyped stk < msgpack_checked_msgpack_stack_len_typed max_depth then true
      else if max_items ≤ 0 then true else !msgpack_checked_flags_valid_p_typed flags) = true
  · simp only [h1, ↓reduceDIte, ↓reduceIte]
  · simp only [h1, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
    by_cases h2 : pos = end_
    · simp only [h2, ↓reduceDIte, ↓reduceIte]
    · simp only [h2, ↓reduceDIte, ↓reduceIte, eval_val_loop_eq, hfn]

/-- Concrete end-to-end container child-count verification on `msgpack-validate-strict` and
    `msgpack-validate-value`: pins truncated 2-element array (`-2`), valid 2-element array (`3`),
    truncated 2-entry map (`-2`), valid 1-entry map (`4`), and nested array (`4`). -/
theorem msgpack_container_child_count_end_to_end :
    msgpack_checked_msgpack_validate_strict_typed [146, 0] 0 2 16 100 = -2 ∧
    msgpack_checked_msgpack_validate_value_typed [146, 0] 0 2 16 100 7 = -2 ∧
    msgpack_checked_msgpack_validate_strict_typed [146, 0, 1] 0 3 16 100 = 3 ∧
    msgpack_checked_msgpack_validate_value_typed [146, 0, 1] 0 3 16 100 7 = 3 ∧
    msgpack_checked_msgpack_validate_strict_typed [130, 0, 0] 0 3 16 100 = -2 ∧
    msgpack_checked_msgpack_validate_strict_typed [129, 161, 97, 1] 0 4 16 100 = 4 ∧
    msgpack_checked_msgpack_validate_strict_typed [145, 146, 0, 1] 0 4 16 100 = 4 := by
  simp -zeta -zetaDelta only
    [msgpack_checked_msgpack_validate_strict_typed, msgpack_checked_msgpack_validate_exact_typed,
     msgpack_checked_msgpack_validate_value_typed, msgpack_checked_msgpack_validate_with_stack_typed,
     eval_validate_into_eq, eval_validate_into, msgpack_checked_val_step_stk_typed, eval_unwind_stack_eq]
  decide

/-- Concrete end-to-end nested container item-budget `-5` verification on `msgpack-validate-strict`:
    `[0x91, 0x91, 0x91, 0x90]` (4 total items) rejects `max-items = 2` and `3` with `-5` and accepts `4`,
    and `[0x92, 0x91, 0x01, 0x91, 0xc0]` (5 total items) rejects `max-items = 4` with `-5` and accepts `5`. -/
theorem msgpack_nested_budget_end_to_end :
    msgpack_checked_msgpack_validate_strict_typed [145, 145, 145, 144] 0 4 16 2 = -5 ∧
    msgpack_checked_msgpack_validate_strict_typed [145, 145, 145, 144] 0 4 16 3 = -5 ∧
    msgpack_checked_msgpack_validate_strict_typed [145, 145, 145, 144] 0 4 16 4 = 4 ∧
    msgpack_checked_msgpack_validate_strict_typed [146, 145, 1, 145, 192] 0 5 16 4 = -5 ∧
    msgpack_checked_msgpack_validate_strict_typed [146, 145, 1, 145, 192] 0 5 16 5 = 5 := by
  simp -zeta -zetaDelta only
    [msgpack_checked_msgpack_validate_strict_typed, msgpack_checked_msgpack_validate_exact_typed,
     msgpack_checked_msgpack_validate_value_typed, msgpack_checked_msgpack_validate_with_stack_typed,
     eval_validate_into_eq, eval_validate_into, msgpack_checked_val_step_stk_typed, eval_unwind_stack_eq]
  decide

#print axioms msgpack_flags_exact
#print axioms msgpack_f32_nan_exact
#print axioms msgpack_f64_nan_exact
#print axioms msgpack_ext8_len_canon_exact
#print axioms msgpack_stack_len_and_new_exact
#print axioms msgpack_utf8_step_exact
#print axioms msgpack_utf8_valid_span_iff
#print axioms msgpack_utf8_rejects_all_four_classes
#print axioms msgpack_utf8_accepts_valid_1_2_3_4_byte
#print axioms msgpack_format_byte_partition
#print axioms msgpack_err_0xc1_hard_reject
#print axioms msgpack_err_uint_canon_exact
#print axioms msgpack_err_sint_canon_exact
#print axioms msgpack_err_float_nan_exact
#print axioms msgpack_err_str_canon_and_utf8_exact
#print axioms msgpack_err_bin_and_ext_canon_exact
#print axioms msgpack_err_container_canon_and_eof_exact
#print axioms msgpack_scalar_progress_and_bounds
#print axioms msgpack_val_loop_sound_and_clean
#print axioms msgpack_validate_into_sound_and_clean
#print axioms msgpack_err_into_bounds_and_eof
#print axioms msgpack_err_depth_and_budget_exact
#print axioms msgpack_err_exact_trailing_and_propagation
#print axioms msgpack_valid_iff_and_neg_bounds
#print axioms msgpack_validate_stream_sound_and_err_propagation
#print axioms msgpack_encoder_sizes_exact
#print axioms msgpack_encode_nil_bool_roundtrip
#print axioms msgpack_encode_uint_roundtrip
#print axioms msgpack_encode_sint_roundtrip
#print axioms msgpack_encode_str_bin_guarded_roundtrip
#print axioms msgpack_encode_container_ext_hdr_roundtrip
#print axioms msgpack_encode_float_bits_nan_guarded_roundtrip
#print axioms msgpack_val_step_stk_pushes_exact_children
#print axioms msgpack_container_child_count_end_to_end
#print axioms msgpack_nested_budget_end_to_end

end MsgpackCheckedProof
