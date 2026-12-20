/-
  ProtoCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/proto_checked.aln`, extracted mechanically into `ProtoCheckedExtracted.lean`.
  All specifications (`ProtoFieldSpec`, `ProtoWireSpec`, `ProtoTagSpec`, `ProtoVarintSizeSpec`,
  `ProtoZigZagEncodeSpec`) are written directly from the Protocol Buffers v2/v3 wire specification
  with zero reference to extracted Alien code.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import ProtoCheckedExtracted

namespace ProtoCheckedProof
open AlienPrelude ProtoCheckedExtracted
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

private theorem proto_put_u8_eq (xs : List Int) (wp b : Int) (h0 : 0 ≤ wp)
    (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    proto_checked_put_u8_typed xs wp b = aU8VecSetTyped xs wp b := by
  unfold proto_checked_put_u8_typed
  simp only [show ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped xs))) && (decide (b ≥ 0))) &&
                   (decide (b ≤ 255))) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
             ↓reduceDIte]

private theorem proto_put_u8_len (xs : List Int) (wp b : Int) :
    aU8VecLenTyped (proto_checked_put_u8_typed xs wp b) = aU8VecLenTyped xs := by
  unfold proto_checked_put_u8_typed; split
  · exact u8Len_set xs wp b
  · rfl

private theorem proto_put_i64_eq (xs : List Int) (i v : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped xs) :
    proto_checked_put_i64_typed xs i v = aI64VecSetTyped xs i v := by
  unfold proto_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped xs))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem get_i64_ib (stk : List Int) (idx : Int) (h0 : 0 ≤ idx) (h1 : idx < aI64VecLenTyped stk) :
    (if _h : ((decide (idx ≥ 0)) && (decide (idx < aI64VecLenTyped stk))) = true
     then aI64VecRefTyped stk idx else 0) = aI64VecRefTyped stk idx := by
  simp only [show ((decide (idx ≥ 0)) && (decide (idx < aI64VecLenTyped stk))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

/-! ## Independent Textbook Protobuf v2/v3 Wire Specifications -/

/-- Textbook Protobuf field number validity (`1..2^29-1`, excluding reserved `19000..19999` in strict mode). -/
def ProtoFieldSpec (field : Int) (strictRes : Bool) : Prop :=
  1 ≤ field ∧ field ≤ 536870911 ∧ (strictRes = true → ¬ (19000 ≤ field ∧ field ≤ 19999))

/-- Textbook Protobuf wire type validity (`0/1/2/5`, plus legacy `3/4` when `allowGrp = true`; never `6/7`). -/
def ProtoWireSpec (wire : Int) (allowGrp : Bool) : Prop :=
  (wire = 0 ∨ wire = 1 ∨ wire = 2 ∨ wire = 5) ∨ (allowGrp = true ∧ (wire = 3 ∨ wire = 4))

/-- Textbook Protobuf tag validity combining field number and wire type specs. -/
def ProtoTagSpec (field wire : Int) (strictRes allowGrp : Bool) : Prop :=
  ProtoFieldSpec field strictRes ∧ ProtoWireSpec wire allowGrp

/-- Textbook Protobuf base-128 canonical unsigned 64-bit varint byte width (`1..10`). -/
def ProtoVarintSizeSpec (val : Int) (sz : Int) : Prop :=
  (sz = 1 ∧ 0 ≤ val ∧ val < 128) ∨
  (sz = 2 ∧ 128 ≤ val ∧ val < 16384) ∨
  (sz = 3 ∧ 16384 ≤ val ∧ val < 2097152) ∨
  (sz = 4 ∧ 2097152 ≤ val ∧ val < 268435456) ∨
  (sz = 5 ∧ 268435456 ≤ val ∧ val < 34359738368) ∨
  (sz = 6 ∧ 34359738368 ≤ val ∧ val < 4398046511104) ∨
  (sz = 7 ∧ 4398046511104 ≤ val ∧ val < 562949953421312) ∨
  (sz = 8 ∧ 562949953421312 ≤ val ∧ val < 72057594037927936) ∨
  (sz = 9 ∧ 72057594037927936 ≤ val ∧ val < 9223372036854775808) ∨
  (sz = 10 ∧ 9223372036854775808 ≤ val ∧ val < 18446744073709551616)

/-- Textbook Protobuf ZigZag encoding map `Z -> N`. -/
def ProtoZigZagSpec (x : Int) : Int :=
  if x ≥ 0 then 2 * x else -2 * x - 1

/-! ## Section 1: Field, Wire, Size & ZigZag64 Bijection -/

theorem proto_field_valid_iff (field : Int) (sr : Bool) :
    proto_checked_proto_field_valid_p_typed field sr = true ↔ ProtoFieldSpec field sr := by
  unfold proto_checked_proto_field_valid_p_typed ProtoFieldSpec
  cases sr
  · simp only [Bool.not_false, Bool.true_or, Bool.and_true, Bool.and_eq_true, decide_eq_true_eq,
               Bool.false_eq_true, false_implies, and_true]
  · simp only [Bool.not_true, Bool.false_or, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, true_implies]
    constructor <;> intro h <;> omega

theorem proto_wire_valid_iff (wire : Int) (ag : Bool) :
    proto_checked_proto_wire_valid_p_typed wire ag = true ↔ ProtoWireSpec wire ag := by
  unfold proto_checked_proto_wire_valid_p_typed ProtoWireSpec
  cases ag
  · simp only [Bool.false_and, Bool.false_eq_true, ↓reduceDIte, false_and, or_false]
    by_cases h : wire = 0 ∨ wire = 1 ∨ wire = 2 ∨ wire = 5
    · have ht : ((((decide (wire = 0)) || (decide (wire = 1))) || (decide (wire = 2))) || (decide (wire = 5))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [ht, ↓reduceDIte, true_iff]; exact h
    · have hf : ((((decide (wire = 0)) || (decide (wire = 1))) || (decide (wire = 2))) || (decide (wire = 5))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hf, Bool.false_eq_true, ↓reduceDIte, false_iff]; exact h
  · simp only [Bool.true_and, true_and]
    by_cases h1 : wire = 0 ∨ wire = 1 ∨ wire = 2 ∨ wire = 5
    · have ht : ((((decide (wire = 0)) || (decide (wire = 1))) || (decide (wire = 2))) || (decide (wire = 5))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [ht, ↓reduceDIte, true_iff]; exact Or.inl h1
    · have hf : ((((decide (wire = 0)) || (decide (wire = 1))) || (decide (wire = 2))) || (decide (wire = 5))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hf, Bool.false_eq_true, ↓reduceDIte]
      by_cases h2 : wire = 3 ∨ wire = 4
      · have ht2 : ((decide (wire = 3)) || (decide (wire = 4))) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h2
        simp only [ht2, ↓reduceDIte, true_iff]; exact Or.inr h2
      · have hf2 : ((decide (wire = 3)) || (decide (wire = 4))) = false := by
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hf2, Bool.false_eq_true, ↓reduceDIte, false_iff]; omega

theorem proto_varint_size_bounds (hi lo : Int) :
    (0 ≤ hi ∧ hi ≤ 4294967295 ∧ 0 ≤ lo ∧ lo ≤ 4294967295 →
      1 ≤ proto_checked_proto_varint_size_typed hi lo ∧
      proto_checked_proto_varint_size_typed hi lo ≤ 10 ∧
      ProtoVarintSizeSpec (hi * 4294967296 + lo) (proto_checked_proto_varint_size_typed hi lo)) ∧
    ((hi < 0 ∨ hi > 4294967295 ∨ lo < 0 ∨ lo > 4294967295) →
      proto_checked_proto_varint_size_typed hi lo = 0) := by
  unfold proto_checked_proto_varint_size_typed ProtoVarintSizeSpec
  refine ⟨fun ⟨hh0, hh1, hl0, hl1⟩ => ?_, fun hbad => ?_⟩
  · have hrg : ((((decide (hi < 0)) || (decide (hi > 4294967295))) || (decide (lo < 0))) ||
                (decide (lo > 4294967295))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    rw [dite_eq_right_of_eq_false (eq_false (by rw [hrg]; exact Bool.false_ne_true))]
    by_cases hhi0 : hi = 0
    · rw [dite_eq_left_of_eq_true (eq_true hhi0)]
      by_cases h1 : lo < 128
      · rw [dite_eq_left_of_eq_true (eq_true h1)]; omega
      · rw [dite_eq_right_of_eq_false (eq_false h1)]
        by_cases h2 : lo < 16384
        · rw [dite_eq_left_of_eq_true (eq_true h2)]; omega
        · rw [dite_eq_right_of_eq_false (eq_false h2)]
          by_cases h3 : lo < 2097152
          · rw [dite_eq_left_of_eq_true (eq_true h3)]; omega
          · rw [dite_eq_right_of_eq_false (eq_false h3)]
            by_cases h4 : lo < 268435456
            · rw [dite_eq_left_of_eq_true (eq_true h4)]; omega
            · rw [dite_eq_right_of_eq_false (eq_false h4)]; omega
    · rw [dite_eq_right_of_eq_false (eq_false hhi0)]
      by_cases h5 : hi < 8
      · rw [dite_eq_left_of_eq_true (eq_true h5)]; omega
      · rw [dite_eq_right_of_eq_false (eq_false h5)]
        by_cases h6 : hi < 1024
        · rw [dite_eq_left_of_eq_true (eq_true h6)]; omega
        · rw [dite_eq_right_of_eq_false (eq_false h6)]
          by_cases h7 : hi < 131072
          · rw [dite_eq_left_of_eq_true (eq_true h7)]; omega
          · rw [dite_eq_right_of_eq_false (eq_false h7)]
            by_cases h8 : hi < 16777216
            · rw [dite_eq_left_of_eq_true (eq_true h8)]; omega
            · rw [dite_eq_right_of_eq_false (eq_false h8)]
              by_cases h9 : hi < 2147483648
              · rw [dite_eq_left_of_eq_true (eq_true h9)]; omega
              · rw [dite_eq_right_of_eq_false (eq_false h9)]; omega
  · have hrg : ((((decide (hi < 0)) || (decide (hi > 4294967295))) || (decide (lo < 0))) ||
                (decide (lo > 4294967295))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_left_of_eq_true (eq_true hrg)]

theorem proto_tag_size_bounds (field wire : Int) (sr : Bool) :
    (ProtoFieldSpec field sr ∧ 0 ≤ wire ∧ wire ≤ 5 →
      1 ≤ proto_checked_proto_tag_size_typed field wire sr ∧
      proto_checked_proto_tag_size_typed field wire sr ≤ 5) ∧
    ((¬ ProtoFieldSpec field sr ∨ wire < 0 ∨ wire > 5) →
      proto_checked_proto_tag_size_typed field wire sr = 0) := by
  unfold proto_checked_proto_tag_size_typed
  refine ⟨fun ⟨hf, hw0, hw5⟩ => ?_, fun hbad => ?_⟩
  · have hfv := (proto_field_valid_iff field sr).2 hf
    have hcond : ((proto_checked_proto_field_valid_p_typed field sr && decide (wire ≥ 0)) && decide (wire ≤ 5)) = true := by
      rw [hfv]; simp only [Bool.true_and, Bool.and_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_left_of_eq_true (eq_true hcond)]
    have hfs : 1 ≤ field ∧ field ≤ 536870911 := ⟨hf.1, hf.2.1⟩
    have hvs := (proto_varint_size_bounds 0 (field * 8 + wire)).1 ⟨by omega, by omega, by omega, by omega⟩
    have hsp := hvs.2.2; unfold ProtoVarintSizeSpec at hsp
    refine ⟨hvs.1, ?_⟩; omega
  · have hcond : ((proto_checked_proto_field_valid_p_typed field sr && decide (wire ≥ 0)) && decide (wire ≤ 5)) = false := by
      by_cases hfv : proto_checked_proto_field_valid_p_typed field sr = true
      · have hf := (proto_field_valid_iff field sr).1 hfv
        rw [hfv]; simp only [Bool.true_and, Bool.and_eq_false_iff, decide_eq_false_iff_not]
        rcases hbad with h1 | h2 | h3
        · exact absurd hf h1
        · omega
        · omega
      · have hff : proto_checked_proto_field_valid_p_typed field sr = false := by
          cases h : proto_checked_proto_field_valid_p_typed field sr
          · rfl
          · exact absurd h hfv
        rw [hff]; rfl
    rw [dite_eq_right_of_eq_false (eq_false (by rw [hcond]; exact Bool.false_ne_true))]

private theorem aIn61_int_iff (v : Int) :
    aIn61 (AVal.int v) = true ↔ (-1152921504606846976 ≤ v ∧ v ≤ 1152921504606846975) := by
  unfold aIn61
  simp only [Bool.and_eq_true, decide_eq_true_eq]

/-- Sole public scalar ZigZag64 decoder rejects every negative 61-bit input with `Err -1`
    (eliminating the raw `-1 -> 0` collision on both runtime `AVal` and typed `ResultResult`). -/
theorem proto_decode_zigzag64_checked_rejects_neg [AValModel] (z : Int)
    (hz0 : -1152921504606846976 ≤ z) (hz1 : z < 0) :
    proto_checked_proto_decode_zigzag64_checked (AVal.int z) =
      AVal.vec [AVal.err "__data_13:result/result:result/err", AVal.int (-1)] ∧
    proto_checked_proto_decode_zigzag64_checked_typed z = ResultResult.result_err (-1) := by
  have hinz : aIn61 (AVal.int z) = true := (aIn61_int_iff z).2 (by omega)
  constructor
  · have hterr : aIsDataTagStr "__data_13:result/result:result/err" = true := by decide
    unfold proto_checked_proto_decode_zigzag64_checked aGuard aGuardTy aIsDataTag aLt aTruth aBool
    simp only [hinz, hz1, decide_true, ↓reduceIte, hterr, Bool.or_true]
  · unfold proto_checked_proto_decode_zigzag64_checked_typed
    simp only [hz1, ↓reduceDIte]

/-- Runtime `AVal`/`aRet61` + typed `ResultResult` ZigZag64 bijection on the exact non-overflowing
    61-bit domain `[-2^59, 2^59 - 1] <-> [0, 2^60 - 1]`, plus fail-closed out-of-range `-1` guard. -/
theorem proto_zigzag64_checked_bijection [AValModel] (x z : Int) :
    -- 1. Runtime AVal / aRet61 + typed encode -> checked-decode round-trip on [-2^59, 2^59 - 1]
    ((-576460752303423488 ≤ x ∧ x ≤ 576460752303423487) →
      proto_checked_proto_encode_zigzag64 (AVal.int x) = AVal.int (ProtoZigZagSpec x) ∧
      0 ≤ ProtoZigZagSpec x ∧ ProtoZigZagSpec x ≤ 1152921504606846975 ∧
      proto_checked_proto_decode_zigzag64_checked (proto_checked_proto_encode_zigzag64 (AVal.int x)) =
        AVal.vec [AVal.err "__data_13:result/result:result/ok", AVal.int x] ∧
      proto_checked_proto_decode_zigzag64_checked_typed (proto_checked_proto_encode_zigzag64_typed x) =
        ResultResult.result_ok x) ∧
    -- 2. Runtime AVal / aRet61 + typed checked-decode -> encode round-trip on [0, 2^60 - 1]
    ((0 ≤ z ∧ z ≤ 1152921504606846975) →
      ∃ d : Int,
        proto_checked_proto_decode_zigzag64_checked (AVal.int z) =
          AVal.vec [AVal.err "__data_13:result/result:result/ok", AVal.int d] ∧
        proto_checked_proto_decode_zigzag64_checked_typed z = ResultResult.result_ok d ∧
        proto_checked_proto_encode_zigzag64 (AVal.int d) = AVal.int z) ∧
    -- 3. Fail-closed out-of-range guard (-1) on 61-bit i64 inputs outside [-2^59, 2^59 - 1]
    ((-1152921504606846976 ≤ x ∧ x ≤ 1152921504606846975 ∧
      (x < -576460752303423488 ∨ x ≥ 576460752303423488)) →
      proto_checked_proto_encode_zigzag64 (AVal.int x) = AVal.int (-1)) := by
  have h2ne0 : ((2 : Int) == 0) = false := by decide
  refine ⟨fun ⟨hx0, hx1⟩ => ?_, fun ⟨hz0, hz1⟩ => ?_, fun ⟨hi0, hi1, hout⟩ => ?_⟩
  · have hinx : aIn61 (AVal.int x) = true := (aIn61_int_iff x).2 (by omega)
    have henc : proto_checked_proto_encode_zigzag64 (AVal.int x) = AVal.int (ProtoZigZagSpec x) := by
      unfold proto_checked_proto_encode_zigzag64 ProtoZigZagSpec aGuard aRet61 aLt aGe aMul aSub aAdd aTruth aBool
      simp only [hinx, ↓reduceIte, show ¬ (x < -576460752303423488) by omega,
                 show ¬ (x ≥ 576460752303423488) by omega, decide_false, Bool.false_eq_true]
      by_cases hge : x ≥ 0
      · have hin2 : aIn61 (AVal.int (2 * x)) = true := (aIn61_int_iff (2 * x)).2 (by omega)
        simp only [hge, decide_true, ↓reduceIte, hin2]
      · have hin2 : aIn61 (AVal.int ((-1 - x) + (-1 - x) + 1)) = true := (aIn61_int_iff _).2 (by omega)
        simp only [hge, decide_false, Bool.false_eq_true, ↓reduceIte, hin2]; congr 1; omega
    have hsp : 0 ≤ ProtoZigZagSpec x ∧ ProtoZigZagSpec x ≤ 1152921504606846975 := by
      unfold ProtoZigZagSpec; split <;> omega
    refine ⟨henc, hsp.1, hsp.2, ?_, ?_⟩
    · rw [henc]
      have hinz : aIn61 (AVal.int (ProtoZigZagSpec x)) = true := (aIn61_int_iff _).2 (by omega)
      have hnn : proto_checked_decode_zigzag64_nonneg (AVal.int (ProtoZigZagSpec x)) = AVal.int x := by
        unfold proto_checked_decode_zigzag64_nonneg aGuard aRet61 aNumEq aMod aDiv aSub aTruth aBool
        simp only [hinz, h2ne0, Bool.false_eq_true, ↓reduceIte,
                   fmod_pos_eq _ 2 (by omega), fdiv_pos_eq _ 2 (by omega)]
        unfold ProtoZigZagSpec
        by_cases hge : x ≥ 0
        · simp only [hge, ↓reduceIte, show 2 * x % 2 = 0 by omega, show 2 * x / 2 = x by omega, decide_true, hinx]
        · simp only [hge, ↓reduceIte, show ¬ ((-2 * x - 1) % 2 = 0) by omega, decide_false, Bool.false_eq_true,
                     show 0 - (-2 * x - 1) / 2 - 1 = x by omega, hinx]
      have htok : aIsDataTagStr "__data_13:result/result:result/ok" = true := by decide
      unfold proto_checked_proto_decode_zigzag64_checked aGuard aGuardTy aIsDataTag aLt aTruth aBool
      simp only [hinz, show ¬ (ProtoZigZagSpec x < 0) by omega, decide_false, Bool.false_eq_true, ↓reduceIte,
                 hnn, htok, decide_true, Bool.true_or]
    · unfold proto_checked_proto_decode_zigzag64_checked_typed proto_checked_decode_zigzag64_nonneg_typed
             proto_checked_proto_encode_zigzag64_typed
      have hrg : (decide (x < -576460752303423488) || decide (x ≥ 576460752303423488)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hrg, Bool.false_eq_true, ↓reduceDIte]
      by_cases hge : x ≥ 0
      · simp only [hge, show ¬ (2 * x < 0) by omega, ↓reduceDIte,
                   fmod_pos_eq _ 2 (by omega), fdiv_pos_eq _ 2 (by omega),
                   show 2 * x % 2 = 0 by omega, show 2 * x / 2 = x by omega]
      · simp only [hge, show ¬ ((-1 - x) + (-1 - x) + 1 < 0) by omega, ↓reduceDIte,
                   fmod_pos_eq _ 2 (by omega), fdiv_pos_eq _ 2 (by omega),
                   show ¬ (((-1 - x) + (-1 - x) + 1) % 2 = 0) by omega,
                   show 0 - ((-1 - x) + (-1 - x) + 1) / 2 - 1 = x by omega]
  · have hinz : aIn61 (AVal.int z) = true := (aIn61_int_iff z).2 (by omega)
    refine ⟨if z % 2 = 0 then z / 2 else 0 - z / 2 - 1, ?_, ?_, ?_⟩
    · have hnn : proto_checked_decode_zigzag64_nonneg (AVal.int z) =
          AVal.int (if z % 2 = 0 then z / 2 else 0 - z / 2 - 1) := by
        unfold proto_checked_decode_zigzag64_nonneg aGuard aRet61 aNumEq aMod aDiv aSub aTruth aBool
        simp only [hinz, h2ne0, Bool.false_eq_true, ↓reduceIte,
                   fmod_pos_eq _ 2 (by omega), fdiv_pos_eq _ 2 (by omega)]
        by_cases hev : z % 2 = 0
        · have hin : aIn61 (AVal.int (z / 2)) = true := (aIn61_int_iff _).2 (by omega)
          simp only [hev, decide_true, ↓reduceIte, hin]
        · have hin : aIn61 (AVal.int (0 - z / 2 - 1)) = true := (aIn61_int_iff _).2 (by omega)
          simp only [hev, decide_false, Bool.false_eq_true, ↓reduceIte, hin]
      have htok : aIsDataTagStr "__data_13:result/result:result/ok" = true := by decide
      unfold proto_checked_proto_decode_zigzag64_checked aGuard aGuardTy aIsDataTag aLt aTruth aBool
      simp only [hinz, show ¬ (z < 0) by omega, decide_false, Bool.false_eq_true, ↓reduceIte,
                 hnn, htok, decide_true, Bool.true_or]
    · unfold proto_checked_proto_decode_zigzag64_checked_typed proto_checked_decode_zigzag64_nonneg_typed
      simp only [show ¬ (z < 0) by omega, ↓reduceDIte,
                 fmod_pos_eq _ 2 (by omega), fdiv_pos_eq _ 2 (by omega)]
      split <;> rfl
    · by_cases hev : z % 2 = 0
      · simp only [hev, ↓reduceIte]
        have hinx : aIn61 (AVal.int (z / 2)) = true := (aIn61_int_iff (z / 2)).2 (by omega)
        unfold proto_checked_proto_encode_zigzag64 aGuard aRet61 aLt aGe aMul aSub aAdd aTruth aBool
        simp only [hinx, show ¬ (z / 2 < -576460752303423488) by omega,
                   show ¬ (z / 2 ≥ 576460752303423488) by omega, show z / 2 ≥ 0 by omega,
                   decide_false, decide_true, Bool.false_eq_true, show 2 * (z / 2) = z by omega, hinz, ↓reduceIte]
      · simp only [hev, ↓reduceIte]
        have hinx : aIn61 (AVal.int (0 - z / 2 - 1)) = true := (aIn61_int_iff _).2 (by omega)
        unfold proto_checked_proto_encode_zigzag64 aGuard aRet61 aLt aGe aMul aSub aAdd aTruth aBool
        simp only [hinx, show ¬ (0 - z / 2 - 1 < -576460752303423488) by omega,
                   show ¬ (0 - z / 2 - 1 ≥ 576460752303423488) by omega, show ¬ (0 - z / 2 - 1 ≥ 0) by omega,
                   decide_false, Bool.false_eq_true,
                   show (-1 - (0 - z / 2 - 1)) + (-1 - (0 - z / 2 - 1)) + 1 = z by omega, hinz, ↓reduceIte]
  · have hinx : aIn61 (AVal.int x) = true := (aIn61_int_iff x).2 (by omega)
    have hinm1 : aIn61 (AVal.int (-1)) = true := (aIn61_int_iff (-1)).2 (by omega)
    unfold proto_checked_proto_encode_zigzag64 aGuard aRet61 aLt aGe aTruth aBool
    rcases hout with hlo | hhi
    · simp only [hinx, hinm1, hlo, decide_true, ↓reduceIte]
    · simp only [hinx, hinm1, show ¬ (x < -576460752303423488) by omega, hhi, decide_false, decide_true,
                 Bool.false_eq_true, ↓reduceIte]

/-- Full 64-bit `(hi, lo)` 32-bit unsigned limb ZigZag64 bijection covering all `2^64` signed 64-bit integers
    (matches `ProtoZigZagSpec` on two's-complement `sint64` with zero 61-bit overflow). -/
theorem proto_zigzag64_limbs_bijection (hi lo zhi zlo : Int) :
    ((0 ≤ hi ∧ hi ≤ 4294967295 ∧ 0 ≤ lo ∧ lo ≤ 4294967295) →
      let ehi := proto_checked_proto_encode_zigzag64_hi_typed hi lo
      let elo := proto_checked_proto_encode_zigzag64_lo_typed hi lo
      let s64 := if hi < 2147483648 then hi * 4294967296 + lo else hi * 4294967296 + lo - 18446744073709551616
      0 ≤ ehi ∧ ehi ≤ 4294967295 ∧ 0 ≤ elo ∧ elo ≤ 4294967295 ∧
      ehi * 4294967296 + elo = ProtoZigZagSpec s64 ∧
      proto_checked_proto_decode_zigzag64_hi_typed ehi elo = hi ∧
      proto_checked_proto_decode_zigzag64_lo_typed ehi elo = lo) ∧
    ((0 ≤ zhi ∧ zhi ≤ 4294967295 ∧ 0 ≤ zlo ∧ zlo ≤ 4294967295) →
      let dhi := proto_checked_proto_decode_zigzag64_hi_typed zhi zlo
      let dlo := proto_checked_proto_decode_zigzag64_lo_typed zhi zlo
      0 ≤ dhi ∧ dhi ≤ 4294967295 ∧ 0 ≤ dlo ∧ dlo ≤ 4294967295 ∧
      proto_checked_proto_encode_zigzag64_hi_typed dhi dlo = zhi ∧
      proto_checked_proto_encode_zigzag64_lo_typed dhi dlo = zlo) := by
  unfold proto_checked_proto_encode_zigzag64_hi_typed proto_checked_proto_encode_zigzag64_lo_typed
         proto_checked_proto_decode_zigzag64_hi_typed proto_checked_proto_decode_zigzag64_lo_typed ProtoZigZagSpec
  refine ⟨fun ⟨hh0, hh1, hl0, hl1⟩ => ?_, fun ⟨hh0, hh1, hl0, hl1⟩ => ?_⟩
  · have hrg : ((((decide (hi < 0)) || (decide (hi > 4294967295))) || (decide (lo < 0))) || (decide (lo > 4294967295))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hrg, Bool.false_eq_true, ↓reduceDIte,
               fmod_pos_eq _ 2147483648 (by omega), fdiv_pos_eq _ 2147483648 (by omega)]
    by_cases hneg : hi ≥ 2147483648
    · have hrg2 : ((((decide (4294967295 - (hi % 2147483648 * 2 + lo / 2147483648) < 0)) ||
                     (decide (4294967295 - (hi % 2147483648 * 2 + lo / 2147483648) > 4294967295))) ||
                    (decide (4294967295 - lo % 2147483648 * 2 < 0))) ||
                   (decide (4294967295 - lo % 2147483648 * 2 > 4294967295))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hneg, show ¬ (hi < 2147483648) by omega, hrg2, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte,
                 fdiv_pos_eq _ 2 (by omega), fmod_pos_eq _ 2 (by omega),
                 show (4294967295 - lo % 2147483648 * 2) % 2 = 1 by omega]
      refine ⟨by omega, by omega, by omega, by omega, ?_, by omega, by omega⟩
      simp only [show ¬ (hi * 4294967296 + lo - 18446744073709551616 ≥ 0) by omega, ↓reduceIte]; omega
    · have hrg2 : ((((decide (hi % 2147483648 * 2 + lo / 2147483648 < 0)) ||
                     (decide (hi % 2147483648 * 2 + lo / 2147483648 > 4294967295))) ||
                    (decide (lo % 2147483648 * 2 < 0))) ||
                   (decide (lo % 2147483648 * 2 > 4294967295))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hneg, show hi < 2147483648 by omega, hrg2, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte,
                 fdiv_pos_eq _ 2 (by omega), fmod_pos_eq _ 2 (by omega),
                 show ¬ (lo % 2147483648 * 2 % 2 = 1) by omega]
      refine ⟨by omega, by omega, by omega, by omega, ?_, by omega, by omega⟩
      simp only [show hi * 4294967296 + lo ≥ 0 by omega, ↓reduceIte]; omega
  · have hrg : ((((decide (zhi < 0)) || (decide (zhi > 4294967295))) || (decide (zlo < 0))) || (decide (zlo > 4294967295))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hrg, Bool.false_eq_true, ↓reduceDIte,
               fdiv_pos_eq _ 2 (by omega), fmod_pos_eq _ 2 (by omega)]
    by_cases hodd : zlo % 2 = 1
    · have hrg2 : ((((decide (4294967295 - zhi / 2 < 0)) || (decide (4294967295 - zhi / 2 > 4294967295))) ||
                    (decide (4294967295 - (zlo / 2 + zhi % 2 * 2147483648) < 0))) ||
                   (decide (4294967295 - (zlo / 2 + zhi % 2 * 2147483648) > 4294967295))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hodd, hrg2, Bool.false_eq_true, ↓reduceDIte,
                 fmod_pos_eq _ 2147483648 (by omega), fdiv_pos_eq _ 2147483648 (by omega),
                 show 4294967295 - zhi / 2 ≥ 2147483648 by omega]
      omega
    · have hrg2 : ((((decide (zhi / 2 < 0)) || (decide (zhi / 2 > 4294967295))) ||
                    (decide (zlo / 2 + zhi % 2 * 2147483648 < 0))) ||
                   (decide (zlo / 2 + zhi % 2 * 2147483648 > 4294967295))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hodd, hrg2, Bool.false_eq_true, ↓reduceDIte,
                 fmod_pos_eq _ 2147483648 (by omega), fdiv_pos_eq _ 2147483648 (by omega),
                 show ¬ (zhi / 2 ≥ 2147483648) by omega]
      omega

/-! ## Section 2: 64-Bit Varint Canonical Round-Trip, Skip Equivalence & Soundness -/

private theorem pow128_pos (k : Nat) : 0 < (128 : Int) ^ k := by
  induction k with
  | zero => decide
  | succ k ih => rw [Int.pow_succ]; omega

private theorem write_varint64_props (k : Nat) :
    ∀ (out : List Int) (wp hi lo rem : Int) (hrem : 0 ≤ rem),
      rem = (k : Int) →
      aU8VecLenTyped (proto_checked_write_varint64_loop_typed out wp hi lo rem hrem) = aU8VecLenTyped out ∧
      (∀ j, 0 ≤ j → (j < wp ∨ wp + rem ≤ j) →
        aU8VecRefTyped (proto_checked_write_varint64_loop_typed out wp hi lo rem hrem) j = aU8VecRefTyped out j) := by
  induction k with
  | zero =>
    intro out wp hi lo rem hrem hk
    rw [proto_checked_write_varint64_loop_typed, dite_eq_left_of_eq_true (eq_true (show rem ≤ 0 by omega))]
    exact ⟨rfl, fun _ _ _ => rfl⟩
  | succ k ih =>
    intro out wp hi lo rem hrem hk
    rw [proto_checked_write_varint64_loop_typed, dite_eq_right_of_eq_false (eq_false (show ¬ (rem ≤ 0) by omega))]
    dsimp only
    let b := if _h : rem = 1 then lo.fmod 128 else lo.fmod 128 + 128
    have h := ih (proto_checked_put_u8_typed out wp b) (wp + 1) (hi.fdiv 128)
                (lo.fdiv 128 + hi.fmod 128 * 33554432) (rem - 1) (by omega) (by omega)
    refine ⟨by rw [h.1, proto_put_u8_len], fun j hj ho => ?_⟩
    rw [h.2 j hj (by omega)]
    unfold proto_checked_put_u8_typed
    by_cases hc : ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped out))) && (decide (b ≥ 0))) && (decide (b ≤ 255))) = true
    · rw [dite_eq_left_of_eq_true (eq_true hc)]
      have hwp0 : 0 ≤ wp := by simp only [Bool.and_eq_true, decide_eq_true_eq] at hc; omega
      exact u8Ref_set_ne out wp j b hwp0 hj (by omega)
    · rw [dite_eq_right_of_eq_false (eq_false hc)]

private theorem varint_limbs_step (hi lo : Int) (hh0 : 0 ≤ hi) (hl0 : 0 ≤ lo) (hl1 : lo ≤ 4294967295) :
    let nlo := lo / 128 + hi % 128 * 33554432
    let nhi := hi / 128
    0 ≤ nhi ∧ 0 ≤ nlo ∧ nlo ≤ 4294967295 ∧
    (nhi * 4294967296 + nlo) * 128 + lo % 128 = hi * 4294967296 + lo := by
  dsimp only; refine ⟨by omega, by omega, by omega, by omega⟩

private theorem add_lo_hi_val (hi lo step d : Int) (hs0 : 0 ≤ step) (hs9 : step ≤ 9) (hd0 : 0 ≤ d) (hd1 : d ≤ 127) :
    (proto_checked_varint_add_hi_typed hi step d) * 4294967296 + (proto_checked_varint_add_lo_typed lo step d) =
      hi * 4294967296 + lo + d * (128 : Int) ^ step.toNat := by
  unfold proto_checked_varint_add_hi_typed proto_checked_varint_add_lo_typed
  have hc : step = 0 ∨ step = 1 ∨ step = 2 ∨ step = 3 ∨ step = 4 ∨
            step = 5 ∨ step = 6 ∨ step = 7 ∨ step = 8 ∨ step = 9 := by omega
  rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    simp [fdiv_pos_eq _ 16 (by omega), fmod_pos_eq _ 16 (by omega)]
    omega

private theorem add_lo_hi_bounds (hi lo step d : Int) (hs0 : 0 ≤ step) (hs9 : step ≤ 9)
    (hd0 : 0 ≤ d) (hd1 : d ≤ 127) (hd9 : step = 9 → d ≤ 1)
    (hh0 : 0 ≤ hi) (hl0 : 0 ≤ lo) (hl1 : lo ≤ 4294967295)
    (hval : hi * 4294967296 + lo < (128 : Int) ^ step.toNat) :
    0 ≤ proto_checked_varint_add_hi_typed hi step d ∧
    proto_checked_varint_add_hi_typed hi step d ≤ 4294967295 ∧
    0 ≤ proto_checked_varint_add_lo_typed lo step d ∧
    proto_checked_varint_add_lo_typed lo step d ≤ 4294967295 := by
  unfold proto_checked_varint_add_hi_typed proto_checked_varint_add_lo_typed
  have hc : step = 0 ∨ step = 1 ∨ step = 2 ∨ step = 3 ∨ step = 4 ∨
            step = 5 ∨ step = 6 ∨ step = 7 ∨ step = 8 ∨ step = 9 := by omega
  rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  · simp; have : (128 : Int) ^ (0 : Int).toNat = 1 := by decide
    omega
  · simp; have : (128 : Int) ^ (1 : Int).toNat = 128 := by decide
    omega
  · simp; have : (128 : Int) ^ (2 : Int).toNat = 16384 := by decide
    omega
  · simp; have : (128 : Int) ^ (3 : Int).toNat = 2097152 := by decide
    omega
  · simp [fdiv_pos_eq _ 16 (by omega), fmod_pos_eq _ 16 (by omega)]
    have : (128 : Int) ^ (4 : Int).toNat = 268435456 := by decide
    omega
  · simp; have : (128 : Int) ^ (5 : Int).toNat = 34359738368 := by decide
    omega
  · simp; have : (128 : Int) ^ (6 : Int).toNat = 4398046511104 := by decide
    omega
  · simp; have : (128 : Int) ^ (7 : Int).toNat = 562949953421312 := by decide
    omega
  · simp; have : (128 : Int) ^ (8 : Int).toNat = 72057594037927936 := by decide
    omega
  · simp; have : (128 : Int) ^ (9 : Int).toNat = 9223372036854775808 := by decide
    have := hd9 rfl; omega

private theorem pow128_step (s : Int) (hs0 : 0 ≤ s) :
    (128 : Int) ^ (s + 1).toNat = (128 : Int) ^ s.toNat * 128 := by
  rw [show (s + 1).toNat = s.toNat + 1 by omega]; exact Int.pow_succ 128 s.toNat

theorem proto_write_read_varint64_loop (k : Nat) :
    ∀ (out : List Int) (wp endp step hi lo ahi alo : Int) (sc : Bool)
      (hk1 : 1 ≤ k) (hs0 : 0 ≤ step) (hsk : step + (k : Int) ≤ 10),
      0 ≤ hi → hi ≤ 4294967295 → 0 ≤ lo → lo ≤ 4294967295 →
      0 ≤ ahi → 0 ≤ alo → alo ≤ 4294967295 → ahi * 4294967296 + alo < (128 : Int) ^ step.toNat →
      (k = 1 → (hi = 0 ∧ lo < 128) ∧ (step = 9 → lo ≤ 1) ∧ (step > 0 → lo > 0)) →
      (k ≥ 2 → hi * 4294967296 + lo < (128 : Int) ^ k ∧
               (step + (k : Int) = 10 → hi * 4294967296 + lo < 2 * (128 : Int) ^ (k - 1)) ∧
               (128 : Int) ^ (k - 1) ≤ hi * 4294967296 + lo) →
      0 ≤ wp → wp + (k : Int) ≤ endp → endp ≤ aU8VecLenTyped out →
      let buf := proto_checked_write_varint64_loop_typed out wp hi lo (k : Int) (by omega)
      let res := proto_checked_scan_varint_loop_typed buf wp endp step ahi alo sc (by omega)
      match res with
      | ProtoCheckedProtovarintres.proto_checked_protovarintres rhi rlo rnext =>
        rnext = wp + (k : Int) ∧
        0 ≤ rhi ∧ rhi ≤ 4294967295 ∧ 0 ≤ rlo ∧ rlo ≤ 4294967295 ∧
        rhi * 4294967296 + rlo = (ahi * 4294967296 + alo) + (hi * 4294967296 + lo) * (128 : Int) ^ step.toNat := by
  induction k with
  | zero => intro _ _ _ _ _ _ _ _ _ hk; omega
  | succ k ih =>
    intro out wp endp step hi lo ahi alo sc hk1 hs0 hsk hh0 hh1 hl0 hl1 ha0 hb0 hb1 hab hbase hrec hwp hfit hend
    have hstep9 : step ≤ 9 := by omega
    rw [proto_checked_write_varint64_loop_typed]
    simp only [show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega, fmod_pos_eq _ 128 (by omega),
               fdiv_pos_eq _ 128 (by omega), ↓reduceDIte]
    cases k with
    | zero =>
      have ⟨⟨hhi0, hlo128⟩, hlo1, hgt0⟩ := hbase rfl
      subst hhi0
      have hlo_mod : lo % 128 = lo := Int.emod_eq_of_lt hl0 hlo128
      have hput : proto_checked_put_u8_typed out wp (lo % 128) = aU8VecSetTyped out wp lo := by
        rw [hlo_mod]; exact proto_put_u8_eq out wp lo hwp (by omega) hl0 (by omega)
      have hbuf : proto_checked_write_varint64_loop_typed (proto_checked_put_u8_typed out wp (if _h : ((0 + 1 : Nat) : Int) = 1 then lo % 128 else lo % 128 + 128))
                    (wp + 1) (0 / 128) (lo / 128 + 0 % 128 * 33554432) (((0 + 1 : Nat) : Int) - 1) (by omega) =
                  aU8VecSetTyped out wp lo := by
        rw [dite_eq_left_of_eq_true (eq_true (by decide)), hput, proto_checked_write_varint64_loop_typed,
            dite_eq_left_of_eq_true (eq_true (by decide))]
      rw [hbuf, proto_checked_scan_varint_loop_typed]
      have hoob : (((decide (wp < 0)) || (decide (wp ≥ endp))) ||
                   (decide (wp ≥ aU8VecLenTyped (aU8VecSetTyped out wp lo)))) = false := by
        rw [u8Len_set]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      rw [dite_eq_right_of_eq_false (eq_false (by rw [hoob]; exact Bool.false_ne_true)),
          u8Ref_set_same out wp lo hwp (by omega) hl0 (by omega)]
      have hval := add_lo_hi_val ahi alo step lo hs0 hstep9 hl0 (by omega)
      have hbnd := add_lo_hi_bounds ahi alo step lo hs0 hstep9 hl0 (by omega) hlo1 ha0 hb0 hb1 hab
      by_cases hs9 : step = 9
      · subst hs9
        have h1 := hlo1 rfl; have hp := hgt0 (by omega)
        rw [dite_eq_left_of_eq_true (eq_true (show (9 : Int) ≥ 9 by omega)),
            dite_eq_right_of_eq_false (eq_false (show ¬ (lo ≥ 128) by omega)),
            dite_eq_right_of_eq_false (eq_false (show ¬ (lo > 1) by omega)),
            dite_eq_right_of_eq_false (eq_false (by cases sc <;> simp [show ¬ (lo = 0) by omega]))]
        have hlo_eq : proto_checked_varint_add_lo_typed alo 9 lo = alo := by
          unfold proto_checked_varint_add_lo_typed; simp
        rw [hlo_eq] at hval hbnd
        dsimp only; rw [Int.zero_mul, Int.zero_add]; exact ⟨by omega, hbnd.1, hbnd.2.1, hbnd.2.2.1, hbnd.2.2.2, by omega⟩
      · have hnot9 : ¬ (step ≥ 9) := by omega
        have hcan : (sc && decide (step > 0) && decide (lo = 0)) = false := by
          cases sc
          · rfl
          · by_cases hsp : step > 0
            · have := hgt0 hsp; simp [show ¬ (lo = 0) by omega]
            · simp [hsp]
        rw [dite_eq_right_of_eq_false (eq_false hnot9),
            dite_eq_left_of_eq_true (eq_true hlo128),
            dite_eq_right_of_eq_false (eq_false (by rw [hcan]; exact Bool.false_ne_true))]
        dsimp only; rw [Int.zero_mul, Int.zero_add]; exact ⟨by omega, hbnd.1, hbnd.2.1, hbnd.2.2.1, hbnd.2.2.2, by omega⟩
    | succ k' =>
      have hk2 : k' + 2 ≥ 2 := by omega
      have ⟨hlt, h10, hge⟩ := hrec hk2
      have hls := varint_limbs_step hi lo hh0 hl0 hl1
      let d := lo % 128
      let nlo := lo / 128 + hi % 128 * 33554432
      let nhi := hi / 128
      have hput : proto_checked_put_u8_typed out wp (d + 128) = aU8VecSetTyped out wp (d + 128) :=
        proto_put_u8_eq out wp (d + 128) hwp (by omega) (by omega) (by omega)
      simp only [show ¬ (((k' + 1 + 1 : Nat) : Int) = 1) by omega, ↓reduceDIte]
      rw [hput]
      let out1 := aU8VecSetTyped out wp (d + 128)
      have hrem_eq : ((k' + 1 + 1 : Nat) : Int) - 1 = ((k' + 1 : Nat) : Int) := by omega
      have heq_buf : proto_checked_write_varint64_loop_typed out1 (wp + 1) nhi nlo (((k' + 1 + 1 : Nat) : Int) - 1) (by omega) =
                     proto_checked_write_varint64_loop_typed out1 (wp + 1) nhi nlo ((k' + 1 : Nat) : Int) (by omega) := by
        congr 1
      have hpr := write_varint64_props (k' + 1) out1 (wp + 1) nhi nlo ((k' + 1 : Nat) : Int) (by omega) rfl
      rw [heq_buf, proto_checked_scan_varint_loop_typed]
      have hoob : (((decide (wp < 0)) || (decide (wp ≥ endp))) ||
                   (decide (wp ≥ aU8VecLenTyped (proto_checked_write_varint64_loop_typed out1 (wp + 1) nhi nlo ((k' + 1 : Nat) : Int) (by omega))))) = false := by
        rw [hpr.1]; dsimp only [out1]; rw [u8Len_set]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      have hbyte : aU8VecRefTyped (proto_checked_write_varint64_loop_typed out1 (wp + 1) nhi nlo ((k' + 1 : Nat) : Int) (by omega)) wp = d + 128 := by
        rw [hpr.2 wp hwp (Or.inl (by omega))]; dsimp only [out1]
        exact u8Ref_set_same out wp (d + 128) hwp (by omega) (by omega) (by omega)
      rw [dite_eq_right_of_eq_false (eq_false (by rw [hoob]; exact Bool.false_ne_true)),
          hbyte, dite_eq_right_of_eq_false (eq_false (show ¬ (step ≥ 9) by omega)),
          dite_eq_right_of_eq_false (eq_false (show ¬ (d + 128 < 128) by omega))]
      simp only [show d + 128 - 128 = d by omega]
      have hval := add_lo_hi_val ahi alo step d hs0 hstep9 (by omega) (by omega)
      have hbnd := add_lo_hi_bounds ahi alo step d hs0 hstep9 (by omega) (by omega) (fun h => by omega) ha0 hb0 hb1 hab
      have hpow_next := pow128_step step hs0
      have hd_le : d * (128 : Int) ^ step.toNat ≤ 127 * (128 : Int) ^ step.toNat :=
        Int.mul_le_mul_of_nonneg_right (by omega) (by have := pow128_pos step.toNat; omega)
      have hab' : (proto_checked_varint_add_hi_typed ahi step d) * 4294967296 +
                  (proto_checked_varint_add_lo_typed alo step d) < (128 : Int) ^ (step + 1).toNat := by
        rw [hval, hpow_next]; omega
      have hsub_lt : nhi * 4294967296 + nlo < (128 : Int) ^ (k' + 1) := by
        have hp : (128 : Int) ^ (k' + 2) = (128 : Int) ^ (k' + 1) * 128 := Int.pow_succ 128 (k' + 1)
        have hstep_eq := hls.2.2.2; rw [hp] at hlt; omega
      have hsub_ge : (128 : Int) ^ k' ≤ nhi * 4294967296 + nlo := by
        have hp : (128 : Int) ^ (k' + 1) = (128 : Int) ^ k' * 128 := Int.pow_succ 128 k'
        have hstep_eq := hls.2.2.2; rw [show k' + 2 - 1 = k' + 1 by omega, hp] at hge; omega
      have hsub_10 : step + 1 + ((k' + 1 : Nat) : Int) = 10 → nhi * 4294967296 + nlo < 2 * (128 : Int) ^ k' := by
        intro h10'; have hprev := h10 (by omega)
        have hp : (128 : Int) ^ (k' + 1) = (128 : Int) ^ k' * 128 := Int.pow_succ 128 k'
        have hstep_eq := hls.2.2.2; rw [show k' + 2 - 1 = k' + 1 by omega, hp] at hprev; omega
      have hih := ih out1 (wp + 1) endp (step + 1) nhi nlo
                    (proto_checked_varint_add_hi_typed ahi step d)
                    (proto_checked_varint_add_lo_typed alo step d) sc
                    (by omega) (by omega) (by omega) hls.1 (by omega) hls.2.1 hls.2.2.1
                    hbnd.1 hbnd.2.2.1 hbnd.2.2.2 hab'
                    (fun hk1' => by
                      have hk0 : k' = 0 := by omega
                      subst hk0
                      have h128 : (128 : Int) ^ 1 = 128 := by decide
                      have h1p : (128 : Int) ^ 0 = 1 := by decide
                      rw [h128] at hsub_lt; rw [h1p] at hsub_ge hsub_10
                      exact ⟨⟨by omega, by omega⟩, fun h9 => by have := hsub_10 (by omega); omega, fun _ => by omega⟩)
                    (fun hk2' => ⟨hsub_lt, fun h10' => by rw [show k' + 1 - 1 = k' by omega]; exact hsub_10 h10',
                                  by rw [show k' + 1 - 1 = k' by omega]; exact hsub_ge⟩)
                    (by omega) (by omega) (by dsimp only [out1]; rw [u8Len_set]; omega)
      dsimp only at hih ⊢
      match hm : proto_checked_scan_varint_loop_typed
          (proto_checked_write_varint64_loop_typed out1 (wp + 1) nhi nlo ((k' + 1 : Nat) : Int) (by omega))
          (wp + 1) endp (step + 1) (proto_checked_varint_add_hi_typed ahi step d)
          (proto_checked_varint_add_lo_typed alo step d) sc (by omega) with
      | ProtoCheckedProtovarintres.proto_checked_protovarintres rhi rlo rnext =>
        rw [hm] at hih; dsimp only at hih ⊢
        refine ⟨by omega, hih.2.1, hih.2.2.1, hih.2.2.2.1, hih.2.2.2.2.1, ?_⟩
        rw [hih.2.2.2.2.2, hval, hpow_next]
        have hstep_eq := hls.2.2.2
        have hmul : (nhi * 4294967296 + nlo) * ((128 : Int) ^ step.toNat * 128) =
                    ((nhi * 4294967296 + nlo) * 128) * (128 : Int) ^ step.toNat := by
          rw [Int.mul_comm ((128 : Int) ^ step.toNat) 128, ← Int.mul_assoc]
        rw [hmul, Int.add_assoc, ← Int.add_mul, Int.add_comm d, hstep_eq]

theorem proto_encode_decode_varint64_roundtrip (out : List Int) (wp endp hi lo : Int) (sc : Bool)
    (hh0 : 0 ≤ hi) (hh1 : hi ≤ 4294967295) (hl0 : 0 ≤ lo) (hl1 : lo ≤ 4294967295)
    (hwp : 0 ≤ wp) (hfit : wp + proto_checked_proto_varint_size_typed hi lo ≤ endp)
    (hend : endp ≤ aU8VecLenTyped out) :
    let buf := proto_checked_proto_encode_varint64_typed out wp hi lo
    let sz := proto_checked_proto_varint_size_typed hi lo
    aU8VecLenTyped buf = aU8VecLenTyped out ∧
    proto_checked_proto_scan_varint_typed buf wp endp sc =
      ProtoCheckedProtovarintres.proto_checked_protovarintres hi lo (wp + sz) ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + sz ≤ j) → aU8VecRefTyped buf j = aU8VecRefTyped out j) := by
  have hsz := (proto_varint_size_bounds hi lo).1 ⟨hh0, hh1, hl0, hl1⟩
  let sz := proto_checked_proto_varint_size_typed hi lo
  have hsz1 : 1 ≤ sz := hsz.1
  have hsz10 : sz ≤ 10 := hsz.2.1
  have hspec := hsz.2.2
  have henc : proto_checked_proto_encode_varint64_typed out wp hi lo =
      proto_checked_write_varint64_loop_typed out wp hi lo (sz.toNat : Int) (by omega) := by
    unfold proto_checked_proto_encode_varint64_typed
    have hc : (((decide (sz ≥ 1)) && (decide (wp ≥ 0))) && (decide (sz ≤ aU8VecLenTyped out - wp))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_left_of_eq_true (eq_true hc)]
    congr 1; omega
  have hpr := write_varint64_props sz.toNat out wp hi lo (sz.toNat : Int) (by omega) rfl
  have hloop := proto_write_read_varint64_loop sz.toNat out wp endp 0 hi lo 0 0 sc
                  (by omega) (by omega) (by omega) hh0 hh1 hl0 hl1 (by omega) (by omega) (by omega)
                  (by simp only [show (0 : Int).toNat = 0 by decide]; decide)
                  (fun hk1 => by
                    have hsz_eq : proto_checked_proto_varint_size_typed hi lo = 1 := by omega
                    unfold ProtoVarintSizeSpec at hspec; rw [hsz_eq] at hspec
                    exact ⟨⟨by omega, by omega⟩, fun h9 => by omega, fun h0 => by omega⟩)
                  (fun hk2 => by
                    have hcases : sz.toNat = 2 ∨ sz.toNat = 3 ∨ sz.toNat = 4 ∨ sz.toNat = 5 ∨
                                  sz.toNat = 6 ∨ sz.toNat = 7 ∨ sz.toNat = 8 ∨ sz.toNat = 9 ∨
                                  sz.toNat = 10 := by omega
                    unfold ProtoVarintSizeSpec at hspec
                    rcases hcases with h | h | h | h | h | h | h | h | h
                    all_goals
                      rw [h]; have hsz_v : proto_checked_proto_varint_size_typed hi lo = (sz.toNat : Int) := by omega
                      rw [h] at hsz_v; rw [hsz_v] at hspec
                      have h1 : (128 : Int) ^ 1 = 128 := by decide
                      have h2 : (128 : Int) ^ 2 = 16384 := by decide
                      have h3 : (128 : Int) ^ 3 = 2097152 := by decide
                      have h4 : (128 : Int) ^ 4 = 268435456 := by decide
                      have h5 : (128 : Int) ^ 5 = 34359738368 := by decide
                      have h6 : (128 : Int) ^ 6 = 4398046511104 := by decide
                      have h7 : (128 : Int) ^ 7 = 562949953421312 := by decide
                      have h8 : (128 : Int) ^ 8 = 72057594037927936 := by decide
                      have h9 : (128 : Int) ^ 9 = 9223372036854775808 := by decide
                      have h10 : (128 : Int) ^ 10 = 1180591620717411303424 := by decide
                      refine ⟨by omega, fun _ => by omega, by omega⟩)
                  hwp (by omega) hend
  dsimp only; rw [henc]
  refine ⟨hpr.1, ?_, fun j hj ho => hpr.2 j hj (by omega)⟩
  unfold proto_checked_proto_scan_varint_typed
  have hoob : ((((decide (wp < 0)) || (decide (endp < 0))) ||
                (decide (endp > aU8VecLenTyped (proto_checked_write_varint64_loop_typed out wp hi lo (sz.toNat : Int) (by omega))))) ||
               (decide (wp > endp))) = false := by
    rw [hpr.1]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  rw [dite_eq_right_of_eq_false (eq_false (by rw [hoob]; exact Bool.false_ne_true)),
      dite_eq_right_of_eq_false (eq_false (show ¬ (wp = endp) by omega))]
  dsimp only at hloop
  match hm : proto_checked_scan_varint_loop_typed
      (proto_checked_write_varint64_loop_typed out wp hi lo (sz.toNat : Int) (by omega))
      wp endp 0 0 0 sc (by omega) with
  | ProtoCheckedProtovarintres.proto_checked_protovarintres rhi rlo rnext =>
    rw [hm] at hloop; dsimp only at hloop
    have hpow0 : (128 : Int) ^ (0 : Int).toNat = 1 := by decide
    rw [hpow0] at hloop
    have hhi_eq : rhi = hi := by omega
    have hlo_eq : rlo = lo := by omega
    have hnx_eq : rnext = wp + sz := by omega
    rw [hhi_eq, hlo_eq, hnx_eq]

theorem proto_scan_varint_skip_loop_equiv (k : Nat) :
    ∀ (buf : List Int) (pos endp step hi lo : Int) (sc : Bool) (hs : 0 ≤ step ∧ step ≤ 9),
      9 - step = (k : Int) →
      match proto_checked_scan_varint_loop_typed buf pos endp step hi lo sc hs with
      | ProtoCheckedProtovarintres.proto_checked_protovarintres _ _ next =>
        proto_checked_scan_varint_skip_loop_typed buf pos endp step sc hs = next := by
  induction k with
  | zero =>
    intro buf pos endp step hi lo sc hs hk
    rw [proto_checked_scan_varint_loop_typed, proto_checked_scan_varint_skip_loop_typed]
    by_cases hoob : (((decide (pos < 0)) || (decide (pos ≥ endp))) || (decide (pos ≥ aU8VecLenTyped buf))) = true
    · rw [dite_eq_left_of_eq_true (eq_true hoob), dite_eq_left_of_eq_true (eq_true hoob)]
    · rw [dite_eq_right_of_eq_false (eq_false hoob), dite_eq_right_of_eq_false (eq_false hoob)]
      have h9 : step ≥ 9 := by omega
      rw [dite_eq_left_of_eq_true (eq_true h9), dite_eq_left_of_eq_true (eq_true h9)]
      by_cases h128 : aU8VecRefTyped buf pos ≥ 128
      · rw [dite_eq_left_of_eq_true (eq_true h128), dite_eq_left_of_eq_true (eq_true h128)]
      · rw [dite_eq_right_of_eq_false (eq_false h128), dite_eq_right_of_eq_false (eq_false h128)]
        by_cases hgt1 : aU8VecRefTyped buf pos > 1
        · rw [dite_eq_left_of_eq_true (eq_true hgt1), dite_eq_left_of_eq_true (eq_true hgt1)]
        · rw [dite_eq_right_of_eq_false (eq_false hgt1), dite_eq_right_of_eq_false (eq_false hgt1)]
          by_cases hc : (sc && decide (aU8VecRefTyped buf pos = 0)) = true
          · rw [dite_eq_left_of_eq_true (eq_true hc), dite_eq_left_of_eq_true (eq_true hc)]
          · rw [dite_eq_right_of_eq_false (eq_false hc), dite_eq_right_of_eq_false (eq_false hc)]
  | succ k ih =>
    intro buf pos endp step hi lo sc hs hk
    rw [proto_checked_scan_varint_loop_typed, proto_checked_scan_varint_skip_loop_typed]
    by_cases hoob : (((decide (pos < 0)) || (decide (pos ≥ endp))) || (decide (pos ≥ aU8VecLenTyped buf))) = true
    · rw [dite_eq_left_of_eq_true (eq_true hoob), dite_eq_left_of_eq_true (eq_true hoob)]
    · rw [dite_eq_right_of_eq_false (eq_false hoob), dite_eq_right_of_eq_false (eq_false hoob)]
      have hn9 : ¬ (step ≥ 9) := by omega
      rw [dite_eq_right_of_eq_false (eq_false hn9), dite_eq_right_of_eq_false (eq_false hn9)]
      by_cases hb : aU8VecRefTyped buf pos < 128
      · rw [dite_eq_left_of_eq_true (eq_true hb), dite_eq_left_of_eq_true (eq_true hb)]
        by_cases hc : ((sc && decide (step > 0)) && decide (aU8VecRefTyped buf pos = 0)) = true
        · rw [dite_eq_left_of_eq_true (eq_true hc), dite_eq_left_of_eq_true (eq_true hc)]
        · rw [dite_eq_right_of_eq_false (eq_false hc), dite_eq_right_of_eq_false (eq_false hc)]
      · rw [dite_eq_right_of_eq_false (eq_false hb), dite_eq_right_of_eq_false (eq_false hb)]
        exact ih buf (pos + 1) endp (step + 1) _ _ sc (by omega) (by omega)

theorem proto_scan_varint_skip_equiv (buf : List Int) (pos endp : Int) (sc : Bool) :
    match proto_checked_proto_scan_varint_typed buf pos endp sc with
    | ProtoCheckedProtovarintres.proto_checked_protovarintres _ _ next =>
      proto_checked_proto_scan_varint_skip_typed buf pos endp sc = next := by
  unfold proto_checked_proto_scan_varint_typed proto_checked_proto_scan_varint_skip_typed
  by_cases h1 : ((((decide (pos < 0)) || (decide (endp < 0))) || (decide (endp > aU8VecLenTyped buf))) ||
                 (decide (pos > endp))) = true
  · rw [dite_eq_left_of_eq_true (eq_true h1), dite_eq_left_of_eq_true (eq_true h1)]
  · rw [dite_eq_right_of_eq_false (eq_false h1), dite_eq_right_of_eq_false (eq_false h1)]
    by_cases h2 : pos = endp
    · rw [dite_eq_left_of_eq_true (eq_true h2), dite_eq_left_of_eq_true (eq_true h2)]
    · rw [dite_eq_right_of_eq_false (eq_false h2), dite_eq_right_of_eq_false (eq_false h2)]
      exact proto_scan_varint_skip_loop_equiv 9 buf pos endp 0 0 0 sc (by omega) (by omega)

private theorem scan_varint_loop_sound (k : Nat) :
    ∀ (buf : List Int) (pos endp step hi lo : Int) (sc : Bool) (hs : 0 ≤ step ∧ step ≤ 9),
      9 - step = (k : Int) →
      0 ≤ hi → 0 ≤ lo → lo ≤ 4294967295 → hi * 4294967296 + lo < (128 : Int) ^ step.toNat →
      match proto_checked_scan_varint_loop_typed buf pos endp step hi lo sc hs with
      | ProtoCheckedProtovarintres.proto_checked_protovarintres rhi rlo rnext =>
        (rnext ≥ 0 →
          0 ≤ pos ∧ pos < rnext ∧ rnext ≤ endp ∧ rnext - pos ≤ 10 - step ∧
          0 ≤ rhi ∧ rhi ≤ 4294967295 ∧ 0 ≤ rlo ∧ rlo ≤ 4294967295) ∧
        (0 ≤ pos ∧ pos < endp ∧ endp ≤ aU8VecLenTyped buf ∧ step = 9 →
          (aU8VecRefTyped buf pos ≥ 128 → rnext = -3) ∧
          (aU8VecRefTyped buf pos < 128 ∧ aU8VecRefTyped buf pos > 1 → rnext = -4) ∧
          (sc = true ∧ aU8VecRefTyped buf pos = 0 → rnext = -10)) := by
  induction k with
  | zero =>
    intro buf pos endp step hi lo sc hs hk hh0 hl0 hl1 hab
    have hs9 : step = 9 := by omega
    rw [proto_checked_scan_varint_loop_typed]
    by_cases hoob : (((decide (pos < 0)) || (decide (pos ≥ endp))) || (decide (pos ≥ aU8VecLenTyped buf))) = true
    · rw [dite_eq_left_of_eq_true (eq_true hoob)]; dsimp only
      refine ⟨fun h => by omega, fun hib => by
        exfalso; simp only [Bool.or_eq_true, decide_eq_true_eq] at hoob; omega⟩
    · rw [dite_eq_right_of_eq_false (eq_false hoob), dite_eq_left_of_eq_true (eq_true (show step ≥ 9 by omega))]
      have hib : 0 ≤ pos ∧ pos < endp ∧ pos < aU8VecLenTyped buf := by
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hoob; omega
      have hb := u8Ref_bounds buf pos
      by_cases h128 : aU8VecRefTyped buf pos ≥ 128
      · rw [dite_eq_left_of_eq_true (eq_true h128)]; dsimp only
        exact ⟨fun h => by omega, fun _ => ⟨fun _ => rfl, fun h => by omega, fun h => by omega⟩⟩
      · rw [dite_eq_right_of_eq_false (eq_false h128)]
        by_cases hgt1 : aU8VecRefTyped buf pos > 1
        · rw [dite_eq_left_of_eq_true (eq_true hgt1)]; dsimp only
          exact ⟨fun h => by omega, fun _ => ⟨fun h => by omega, fun _ => rfl, fun h => by omega⟩⟩
        · rw [dite_eq_right_of_eq_false (eq_false hgt1)]
          by_cases hcan : (sc && decide (aU8VecRefTyped buf pos = 0)) = true
          · rw [dite_eq_left_of_eq_true (eq_true hcan)]; dsimp only
            exact ⟨fun h => by omega, fun _ => ⟨fun h => by omega, fun h => by omega, fun _ => rfl⟩⟩
          · rw [dite_eq_right_of_eq_false (eq_false hcan)]; dsimp only
            have hbnd := add_lo_hi_bounds hi lo 9 (aU8VecRefTyped buf pos) (by omega) (by omega)
                           hb.1 (by omega) (fun _ => by omega) hh0 hl0 hl1 (by rw [← hs9]; exact hab)
            have hlo_eq : proto_checked_varint_add_lo_typed lo 9 (aU8VecRefTyped buf pos) = lo := by
              unfold proto_checked_varint_add_lo_typed; simp
            rw [hlo_eq] at hbnd
            refine ⟨fun _ => ⟨hib.1, by omega, by omega, by omega, hbnd.1, hbnd.2.1, hbnd.2.2.1, hbnd.2.2.2⟩,
                    fun _ => ⟨fun h => by omega, fun h => by omega, fun ⟨hsc, hz⟩ => ?_⟩⟩
            exfalso; apply hcan; simp only [hsc, hz, decide_true, Bool.and_self]
  | succ k ih =>
    intro buf pos endp step hi lo sc hs hk hh0 hl0 hl1 hab
    rw [proto_checked_scan_varint_loop_typed]
    by_cases hoob : (((decide (pos < 0)) || (decide (pos ≥ endp))) || (decide (pos ≥ aU8VecLenTyped buf))) = true
    · rw [dite_eq_left_of_eq_true (eq_true hoob)]; dsimp only
      exact ⟨fun h => by omega, fun h => by omega⟩
    · rw [dite_eq_right_of_eq_false (eq_false hoob),
          dite_eq_right_of_eq_false (eq_false (show ¬ (step ≥ 9) by omega))]
      have hib : 0 ≤ pos ∧ pos < endp ∧ pos < aU8VecLenTyped buf := by
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hoob; omega
      have hb := u8Ref_bounds buf pos
      by_cases h128 : aU8VecRefTyped buf pos < 128
      · rw [dite_eq_left_of_eq_true (eq_true h128)]
        by_cases hcan : ((sc && decide (step > 0)) && decide (aU8VecRefTyped buf pos = 0)) = true
        · rw [dite_eq_left_of_eq_true (eq_true hcan)]; dsimp only
          exact ⟨fun h => by omega, fun h => by omega⟩
        · rw [dite_eq_right_of_eq_false (eq_false hcan)]; dsimp only
          have hbnd := add_lo_hi_bounds hi lo step (aU8VecRefTyped buf pos) hs.1 hs.2
                         hb.1 (by omega) (fun h => by omega) hh0 hl0 hl1 hab
          exact ⟨fun _ => ⟨hib.1, by omega, by omega, by omega, hbnd.1, hbnd.2.1, hbnd.2.2.1, hbnd.2.2.2⟩,
                 fun h => by omega⟩
      · rw [dite_eq_right_of_eq_false (eq_false h128)]
        let d := aU8VecRefTyped buf pos - 128
        have hval := add_lo_hi_val hi lo step d hs.1 hs.2 (by omega) (by omega)
        have hbnd := add_lo_hi_bounds hi lo step d hs.1 hs.2 (by omega) (by omega) (fun h => by omega) hh0 hl0 hl1 hab
        have hpow_next := pow128_step step hs.1
        have hd_le : d * (128 : Int) ^ step.toNat ≤ 127 * (128 : Int) ^ step.toNat :=
          Int.mul_le_mul_of_nonneg_right (by omega) (by have := pow128_pos step.toNat; omega)
        have hab' : (proto_checked_varint_add_hi_typed hi step d) * 4294967296 +
                    (proto_checked_varint_add_lo_typed lo step d) < (128 : Int) ^ (step + 1).toNat := by
          rw [hval, hpow_next]; omega
        have hih := ih buf (pos + 1) endp (step + 1)
                      (proto_checked_varint_add_hi_typed hi step d)
                      (proto_checked_varint_add_lo_typed lo step d) sc (by omega) (by omega)
                      hbnd.1 hbnd.2.2.1 hbnd.2.2.2 hab'
        match hm : proto_checked_scan_varint_loop_typed buf (pos + 1) endp (step + 1)
            (proto_checked_varint_add_hi_typed hi step d) (proto_checked_varint_add_lo_typed lo step d) sc (by omega) with
        | ProtoCheckedProtovarintres.proto_checked_protovarintres rhi rlo rnext =>
          rw [hm] at hih
          exact ⟨fun hr => let h := hih.1 hr; ⟨hib.1, by omega, h.2.2.1, by omega, h.2.2.2.2⟩,
                 fun h => by omega⟩

theorem proto_scan_varint_sound (buf : List Int) (pos endp : Int) (sc : Bool) :
    match proto_checked_proto_scan_varint_typed buf pos endp sc with
    | ProtoCheckedProtovarintres.proto_checked_protovarintres hi lo next =>
      (0 ≤ pos ∧ pos = endp ∧ endp ≤ aU8VecLenTyped buf → next = -2) ∧
      (0 ≤ pos ∧ pos + 1 < endp ∧ endp ≤ aU8VecLenTyped buf ∧ sc = true ∧
        aU8VecRefTyped buf pos ≥ 128 ∧ aU8VecRefTyped buf (pos + 1) = 0 → next = -10) ∧
      (0 ≤ pos ∧ pos + 9 < endp ∧ endp ≤ aU8VecLenTyped buf ∧
        (∀ j, 0 ≤ j → j < 9 → aU8VecRefTyped buf (pos + j) ≥ 128) →
        (aU8VecRefTyped buf (pos + 9) ≥ 128 → next = -3) ∧
        (aU8VecRefTyped buf (pos + 9) < 128 ∧ aU8VecRefTyped buf (pos + 9) > 1 → next = -4)) ∧
      (next ≥ 0 →
        0 ≤ pos ∧ pos < next ∧ next ≤ endp ∧ next - pos ≤ 10 ∧
        0 ≤ hi ∧ hi ≤ 4294967295 ∧ 0 ≤ lo ∧ lo ≤ 4294967295) := by
  unfold proto_checked_proto_scan_varint_typed
  by_cases h1 : ((((decide (pos < 0)) || (decide (endp < 0))) || (decide (endp > aU8VecLenTyped buf))) ||
                 (decide (pos > endp))) = true
  · rw [dite_eq_left_of_eq_true (eq_true h1)]; dsimp only
    have hb : pos < 0 ∨ endp < 0 ∨ endp > aU8VecLenTyped buf ∨ pos > endp := by
      simp only [Bool.or_eq_true, decide_eq_true_eq] at h1; omega
    exact ⟨fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
  · rw [dite_eq_right_of_eq_false (eq_false h1)]
    have hrg : 0 ≤ pos ∧ 0 ≤ endp ∧ endp ≤ aU8VecLenTyped buf ∧ pos ≤ endp := by
      simp only [Bool.or_eq_true, decide_eq_true_eq] at h1; omega
    by_cases h2 : pos = endp
    · rw [dite_eq_left_of_eq_true (eq_true h2)]; dsimp only
      exact ⟨fun _ => rfl, fun h => by omega, fun h => by omega, fun h => by omega⟩
    · rw [dite_eq_right_of_eq_false (eq_false h2)]
      have hs0 := scan_varint_loop_sound 9 buf pos endp 0 0 0 sc (by omega) (by omega) (by omega) (by omega) (by omega)
                    (by simp only [show (0 : Int).toNat = 0 by decide]; decide)
      have hstep : ∀ (p p1 s s1 ahi alo : Int) (hs : 0 ≤ s ∧ s ≤ 8) (hp1 : p1 = p + 1) (hs1 : s1 = s + 1),
          0 ≤ p → p < endp → aU8VecRefTyped buf p ≥ 128 →
          proto_checked_scan_varint_loop_typed buf p endp s ahi alo sc (by omega) =
          proto_checked_scan_varint_loop_typed buf p1 endp s1
            (proto_checked_varint_add_hi_typed ahi s (aU8VecRefTyped buf p - 128))
            (proto_checked_varint_add_lo_typed alo s (aU8VecRefTyped buf p - 128)) sc (by omega) := by
        intro p p1 s s1 ahi alo hs hp1 hs1 hp0 hpe hge
        subst hp1; subst hs1
        rw [proto_checked_scan_varint_loop_typed]
        have hoob : (((decide (p < 0)) || (decide (p ≥ endp))) || (decide (p ≥ aU8VecLenTyped buf))) = false := by
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        rw [dite_eq_right_of_eq_false (eq_false (by rw [hoob]; exact Bool.false_ne_true)),
            dite_eq_right_of_eq_false (eq_false (show ¬ (s ≥ 9) by omega)),
            dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf p < 128) by omega))]
      match hm : proto_checked_scan_varint_loop_typed buf pos endp 0 0 0 sc (by omega) with
      | ProtoCheckedProtovarintres.proto_checked_protovarintres rhi rlo rnext =>
        rw [hm] at hs0
        refine ⟨fun h => by omega, ?_, ?_, hs0.1⟩
        · intro ⟨_, hlt, _, hsc, hb0, hb1⟩
          rw [hstep pos (pos + 1) 0 1 0 0 (by omega) rfl rfl hrg.1 (by omega) hb0] at hm
          rw [proto_checked_scan_varint_loop_typed] at hm
          have hoob1 : (((decide (pos + 1 < 0)) || (decide (pos + 1 ≥ endp))) || (decide (pos + 1 ≥ aU8VecLenTyped buf))) = false := by
            simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
          rw [dite_eq_right_of_eq_false (eq_false (by rw [hoob1]; exact Bool.false_ne_true)),
              dite_eq_right_of_eq_false (eq_false (show ¬ ((1 : Int) ≥ 9) by omega)),
              dite_eq_left_of_eq_true (eq_true (show aU8VecRefTyped buf (pos + 1) < 128 by omega)),
              dite_eq_left_of_eq_true (eq_true (by simp only [hsc, hb1, decide_true, show (1 : Int) > 0 by omega, Bool.and_self]))] at hm
          cases hm; rfl
        · intro ⟨_, h9lt, _, hall⟩
          rw [hstep pos (pos + 1) 0 1 0 0 (by omega) rfl rfl hrg.1 (by omega) (by simpa using hall 0 (by omega) (by omega))] at hm
          rw [hstep (pos + 1) (pos + 2) 1 2 _ _ (by omega) (by omega) rfl (by omega) (by omega) (hall 1 (by omega) (by omega))] at hm
          rw [hstep (pos + 2) (pos + 3) 2 3 _ _ (by omega) (by omega) rfl (by omega) (by omega) (hall 2 (by omega) (by omega))] at hm
          rw [hstep (pos + 3) (pos + 4) 3 4 _ _ (by omega) (by omega) rfl (by omega) (by omega) (hall 3 (by omega) (by omega))] at hm
          rw [hstep (pos + 4) (pos + 5) 4 5 _ _ (by omega) (by omega) rfl (by omega) (by omega) (hall 4 (by omega) (by omega))] at hm
          rw [hstep (pos + 5) (pos + 6) 5 6 _ _ (by omega) (by omega) rfl (by omega) (by omega) (hall 5 (by omega) (by omega))] at hm
          rw [hstep (pos + 6) (pos + 7) 6 7 _ _ (by omega) (by omega) rfl (by omega) (by omega) (hall 6 (by omega) (by omega))] at hm
          rw [hstep (pos + 7) (pos + 8) 7 8 _ _ (by omega) (by omega) rfl (by omega) (by omega) (hall 7 (by omega) (by omega))] at hm
          rw [hstep (pos + 8) (pos + 9) 8 9 _ _ (by omega) (by omega) rfl (by omega) (by omega) (hall 8 (by omega) (by omega))] at hm
          rw [proto_checked_scan_varint_loop_typed] at hm
          have hoob9 : (((decide (pos + 9 < 0)) || (decide (pos + 9 ≥ endp))) || (decide (pos + 9 ≥ aU8VecLenTyped buf))) = false := by
            simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
          rw [dite_eq_right_of_eq_false (eq_false (by rw [hoob9]; exact Bool.false_ne_true)),
              dite_eq_left_of_eq_true (eq_true (show (9 : Int) ≥ 9 by omega))] at hm
          refine ⟨fun h128 => ?_, fun ⟨hlt128, hgt1⟩ => ?_⟩
          · rw [dite_eq_left_of_eq_true (eq_true h128)] at hm; cases hm; rfl
          · rw [dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf (pos + 9) ≥ 128) by omega)),
                dite_eq_left_of_eq_true (eq_true hgt1)] at hm; cases hm; rfl

/-! ## Section 3: Tag Soundness, Tag Round-Trip & Packed Fixed Validators -/

theorem proto_scan_tag_sound (buf : List Int) (pos endp : Int) (sc sr : Bool) :
    match proto_checked_proto_scan_tag_typed buf pos endp sc sr with
    | ProtoCheckedPrototagres.proto_checked_prototagres fld wt next =>
      (next ≥ 0 →
        ProtoFieldSpec fld sr ∧ 0 ≤ wt ∧ wt ≤ 5 ∧
        0 ≤ pos ∧ pos < next ∧ next ≤ endp ∧ next - pos ≤ 5) ∧
      (match proto_checked_proto_scan_varint_typed buf pos endp sc with
       | ProtoCheckedProtovarintres.proto_checked_protovarintres hi lo q =>
         (q ≥ 0 ∧ (hi > 0 ∨ q - pos > 5 ∨ lo / 8 = 0 ∨ lo / 8 > 536870911) → next = -5) ∧
         (q ≥ 0 ∧ hi = 0 ∧ q - pos ≤ 5 ∧ sr = true ∧ 19000 ≤ lo / 8 ∧ lo / 8 ≤ 19999 → next = -6) ∧
         (q ≥ 0 ∧ hi = 0 ∧ q - pos ≤ 5 ∧ ProtoFieldSpec (lo / 8) sr ∧ (lo % 8 = 6 ∨ lo % 8 = 7) → next = -8)) := by
  have hvs := proto_scan_varint_sound buf pos endp sc
  unfold proto_checked_proto_scan_tag_typed
  match hm : proto_checked_proto_scan_varint_typed buf pos endp sc with
  | ProtoCheckedProtovarintres.proto_checked_protovarintres hi lo q =>
    rw [hm] at hvs; dsimp only
    by_cases hq : q < 0
    · rw [dite_eq_left_of_eq_true (eq_true hq)]; dsimp only
      exact ⟨fun h => by omega, ⟨fun h => by omega, fun h => by omega, fun h => by omega⟩⟩
    · rw [dite_eq_right_of_eq_false (eq_false hq)]
      have hvb := hvs.2.2.2 (by omega)
      by_cases hovf : ((decide (hi > 0)) || (decide (q - pos > 5))) = true
      · rw [dite_eq_left_of_eq_true (eq_true hovf)]; dsimp only
        have hov : hi > 0 ∨ q - pos > 5 := by simp only [Bool.or_eq_true, decide_eq_true_eq] at hovf; exact hovf
        exact ⟨fun h => by omega, ⟨fun _ => rfl, fun h => by omega, fun h => by omega⟩⟩
      · rw [dite_eq_right_of_eq_false (eq_false hovf)]
        have hok : hi = 0 ∧ q - pos ≤ 5 := by simp only [Bool.or_eq_true, decide_eq_true_eq] at hovf; omega
        simp only [fdiv_pos_eq _ 8 (by omega), fmod_pos_eq _ 8 (by omega)]
        by_cases hbf : ((decide (lo / 8 < 1)) || (decide (lo / 8 > 536870911))) = true
        · rw [dite_eq_left_of_eq_true (eq_true hbf)]; dsimp only
          have hbf' : lo / 8 < 1 ∨ lo / 8 > 536870911 := by simp only [Bool.or_eq_true, decide_eq_true_eq] at hbf; exact hbf
          exact ⟨fun h => by omega, ⟨fun _ => rfl, fun h => by omega, fun ⟨_, _, _, hfs, _⟩ => by unfold ProtoFieldSpec at hfs; omega⟩⟩
        · rw [dite_eq_right_of_eq_false (eq_false hbf)]
          have hgf : 1 ≤ lo / 8 ∧ lo / 8 ≤ 536870911 := by simp only [Bool.or_eq_true, decide_eq_true_eq] at hbf; omega
          by_cases hres : ((sr && decide (lo / 8 ≥ 19000)) && decide (lo / 8 ≤ 19999)) = true
          · rw [dite_eq_left_of_eq_true (eq_true hres)]; dsimp only
            have hres' : sr = true ∧ 19000 ≤ lo / 8 ∧ lo / 8 ≤ 19999 := by
              simp only [Bool.and_eq_true, decide_eq_true_eq] at hres; exact ⟨hres.1.1, hres.1.2, hres.2⟩
            exact ⟨fun h => by omega, ⟨fun h => by omega, fun _ => rfl,
              fun ⟨_, _, _, hfs, _⟩ => by exfalso; exact hfs.2.2 hres'.1 ⟨hres'.2.1, hres'.2.2⟩⟩⟩
          · rw [dite_eq_right_of_eq_false (eq_false hres)]
            have hnr : sr = true → ¬ (19000 ≤ lo / 8 ∧ lo / 8 ≤ 19999) := by
              intro hsr ⟨h1, h2⟩; apply hres
              simp only [hsr, Bool.true_and, Bool.and_eq_true, decide_eq_true_eq]; exact ⟨h1, h2⟩
            by_cases hbw : ((decide (lo % 8 = 6)) || (decide (lo % 8 = 7))) = true
            · rw [dite_eq_left_of_eq_true (eq_true hbw)]; dsimp only
              exact ⟨fun h => by omega, ⟨fun h => by omega, fun h => by exfalso; exact hnr h.2.2.2.1 ⟨h.2.2.2.2.1, h.2.2.2.2.2⟩, fun _ => rfl⟩⟩
            · rw [dite_eq_right_of_eq_false (eq_false hbw)]; dsimp only
              have hgw : 0 ≤ lo % 8 ∧ lo % 8 ≤ 5 := by simp only [Bool.or_eq_true, decide_eq_true_eq] at hbw; omega
              exact ⟨fun _ => ⟨⟨hgf.1, hgf.2, hnr⟩, hgw.1, hgw.2, hvb.1, hvb.2.1, hvb.2.2.1, hok.2⟩,
                     ⟨fun h => by omega, fun h => by exfalso; exact hnr h.2.2.2.1 ⟨h.2.2.2.2.1, h.2.2.2.2.2⟩,
                      fun h => by omega⟩⟩

theorem proto_encode_decode_tag_roundtrip (out : List Int) (wp endp field wire : Int) (sc sr : Bool)
    (hf : ProtoFieldSpec field sr) (hw0 : 0 ≤ wire) (hw5 : wire ≤ 5)
    (hwp : 0 ≤ wp) (hfit : wp + proto_checked_proto_tag_size_typed field wire sr ≤ endp)
    (hend : endp ≤ aU8VecLenTyped out) :
    let buf := proto_checked_proto_encode_tag_typed out wp field wire sr
    let sz := proto_checked_proto_tag_size_typed field wire sr
    proto_checked_proto_scan_tag_typed buf wp endp sc sr =
      ProtoCheckedPrototagres.proto_checked_prototagres field wire (wp + sz) := by
  have hts := (proto_tag_size_bounds field wire sr).1 ⟨hf, hw0, hw5⟩
  have hfv := (proto_field_valid_iff field sr).2 hf
  have hteq : proto_checked_proto_tag_size_typed field wire sr = proto_checked_proto_varint_size_typed 0 (field * 8 + wire) := by
    unfold proto_checked_proto_tag_size_typed
    rw [dite_eq_left_of_eq_true (eq_true (by rw [hfv]; simp only [Bool.true_and, Bool.and_eq_true, decide_eq_true_eq]; omega))]
  have henc : proto_checked_proto_encode_tag_typed out wp field wire sr =
      proto_checked_proto_encode_varint64_typed out wp 0 (field * 8 + wire) := by
    unfold proto_checked_proto_encode_tag_typed
    rw [dite_eq_left_of_eq_true (eq_true (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega))]
  have hlo1 : field * 8 + wire ≤ 4294967295 := by unfold ProtoFieldSpec at hf; omega
  have hrt := proto_encode_decode_varint64_roundtrip out wp endp 0 (field * 8 + wire) sc
                (by omega) (by omega) (by unfold ProtoFieldSpec at hf; omega) hlo1 hwp (by rw [← hteq]; exact hfit) hend
  dsimp only; rw [henc]
  unfold proto_checked_proto_scan_tag_typed
  rw [hrt.2.1]; dsimp only
  simp only [fdiv_pos_eq _ 8 (by omega), fmod_pos_eq _ 8 (by omega),
             show (field * 8 + wire) / 8 = field by omega, show (field * 8 + wire) % 8 = wire by omega]
  have hn1 : ¬ (wp + proto_checked_proto_varint_size_typed 0 (field * 8 + wire) < 0) := by omega
  have hn2 : ¬ (((decide ((0 : Int) > 0)) || (decide (wp + proto_checked_proto_varint_size_typed 0 (field * 8 + wire) - wp > 5))) = true) := by
    simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
  have hn3 : ¬ (((decide (field < 1)) || (decide (field > 536870911))) = true) := by
    unfold ProtoFieldSpec at hf; simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
  have hn4 : ¬ (((sr && decide (field ≥ 19000)) && decide (field ≤ 19999)) = true) := by
    unfold ProtoFieldSpec at hf; simp only [Bool.and_eq_true, decide_eq_true_eq]
    intro ⟨⟨hsr, h1⟩, h2⟩; exact hf.2.2 hsr ⟨h1, h2⟩
  have hn5 : ¬ (((decide (wire = 6)) || (decide (wire = 7))) = true) := by
    simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
  rw [dite_eq_right_of_eq_false (eq_false hn1), dite_eq_right_of_eq_false (eq_false hn2),
      dite_eq_right_of_eq_false (eq_false hn3), dite_eq_right_of_eq_false (eq_false hn4),
      dite_eq_right_of_eq_false (eq_false hn5), hteq]

theorem proto_packed_fixed_sound (buf : List Int) (off n : Int)
    (hoff : 0 ≤ off) (hn : 0 ≤ n) (hfit : off + n ≤ aU8VecLenTyped buf) :
    (proto_checked_proto_validate_packed_fixed32_typed buf off n ≥ 0 ↔ n % 4 = 0) ∧
    (n % 4 ≠ 0 → proto_checked_proto_validate_packed_fixed32_typed buf off n = -2) ∧
    (proto_checked_proto_validate_packed_fixed64_typed buf off n ≥ 0 ↔ n % 8 = 0) ∧
    (n % 8 ≠ 0 → proto_checked_proto_validate_packed_fixed64_typed buf off n = -2) := by
  unfold proto_checked_proto_validate_packed_fixed32_typed proto_checked_proto_validate_packed_fixed64_typed
  have hrg : ((((decide (off < 0)) || (decide (n < 0))) || (decide (off > aU8VecLenTyped buf))) ||
              (decide (n > aU8VecLenTyped buf - off))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [hrg, Bool.false_eq_true, ↓reduceDIte, fmod_pos_eq _ 4 (by omega), fdiv_pos_eq _ 4 (by omega),
             fmod_pos_eq _ 8 (by omega), fdiv_pos_eq _ 8 (by omega)]
  refine ⟨?_, fun h => ?_, ?_, fun h => ?_⟩
  · by_cases hm : n % 4 = 0 <;> simp [hm]; omega
  · simp [h]
  · by_cases hm : n % 8 = 0 <;> simp [hm]; omega
  · simp [h]

/-! ## Section 4: Top-Level Protobuf v2/v3 Message Validator Soundness -/

private theorem u32_val_1byte (buf : List Int) (pos endp : Int) (sc : Bool)
    (hp : 0 ≤ pos) (hlt : pos < endp) (hend : endp ≤ aU8VecLenTyped buf)
    (hb : aU8VecRefTyped buf pos < 128) :
    proto_checked_scan_u32_val_loop_typed buf pos endp 0 1 0 sc (by omega) = aU8VecRefTyped buf pos ∧
    proto_checked_proto_scan_varint_skip_typed buf pos endp sc = pos + 1 := by
  constructor
  · rw [proto_checked_scan_u32_val_loop_typed]
    have hoob : (((decide (pos < 0)) || (decide (pos ≥ endp))) || (decide (pos ≥ aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    rw [dite_eq_right_of_eq_false (eq_false (by rw [hoob]; exact Bool.false_ne_true)),
        dite_eq_right_of_eq_false (eq_false (show ¬ ((0 : Int) ≥ 4) by omega)),
        dite_eq_left_of_eq_true (eq_true hb),
        dite_eq_right_of_eq_false (eq_false (by simp))]
    omega
  · unfold proto_checked_proto_scan_varint_skip_typed
    have h1 : ((((decide (pos < 0)) || (decide (endp < 0))) || (decide (endp > aU8VecLenTyped buf))) ||
               (decide (pos > endp))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    rw [dite_eq_right_of_eq_false (eq_false (by rw [h1]; exact Bool.false_ne_true)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (pos = endp) by omega)),
        proto_checked_scan_varint_skip_loop_typed]
    have hoob : (((decide (pos < 0)) || (decide (pos ≥ endp))) || (decide (pos ≥ aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    rw [dite_eq_right_of_eq_false (eq_false (by rw [hoob]; exact Bool.false_ne_true)),
        dite_eq_right_of_eq_false (eq_false (show ¬ ((0 : Int) ≥ 9) by omega)),
        dite_eq_left_of_eq_true (eq_true hb),
        dite_eq_right_of_eq_false (eq_false (by simp))]

theorem proto_validate_message_sound (buf : List Int) (off n maxf maxb maxd : Int) (sc sr : Bool)
    (hoff : 0 ≤ off) (hn : 0 ≤ n) (hfit : off + n ≤ aU8VecLenTyped buf)
    (hmf : 1 ≤ maxf) (hmb : 0 ≤ maxb) (hd1 : 1 ≤ maxd) (hd2 : maxd ≤ 128) :
    let res := proto_checked_proto_validate_message_typed buf off n maxf maxb maxd sc sr false
    let resGrp := proto_checked_proto_validate_message_typed buf off n maxf maxb maxd sc sr true
    -- 1. Empty message (n = 0) accepted
    (n = 0 → res = off) ∧
    -- 2. Rejects input exceeding max-bytes (-9)
    (n > maxb → res = -9) ∧
    -- 3. Rejects 1-byte field-0 tag (b < 8) (-5)
    (1 ≤ n ∧ n ≤ maxb ∧ aU8VecRefTyped buf off < 8 → res = -5) ∧
    -- 4. Rejects 1-byte invalid wire type 6 or 7 (-8)
    (1 ≤ n ∧ n ≤ maxb ∧ aU8VecRefTyped buf off ≥ 8 ∧ aU8VecRefTyped buf off < 128 ∧
      (aU8VecRefTyped buf off % 8 = 6 ∨ aU8VecRefTyped buf off % 8 = 7) → res = -8) ∧
    -- 5. Rejects SGROUP (3) and EGROUP (4) in strict proto3 mode (-7)
    (1 ≤ n ∧ n ≤ maxb ∧ aU8VecRefTyped buf off ≥ 8 ∧ aU8VecRefTyped buf off < 128 ∧
      (aU8VecRefTyped buf off % 8 = 3 ∨ aU8VecRefTyped buf off % 8 = 4) → res = -7) ∧
    -- 6. Rejects truncated I64 (wire 1, < 8 payload bytes) and truncated I32 (wire 5, < 4 payload bytes) (-2)
    (1 ≤ n ∧ n ≤ maxb ∧ aU8VecRefTyped buf off ≥ 8 ∧ aU8VecRefTyped buf off < 128 ∧
      ((aU8VecRefTyped buf off % 8 = 1 ∧ n < 9) ∨ (aU8VecRefTyped buf off % 8 = 5 ∧ n < 5)) → res = -2) ∧
    -- 7. Rejects truncated LEN (wire 2, inline length > remaining bytes) (-2)
    (2 ≤ n ∧ n ≤ maxb ∧ aU8VecRefTyped buf off ≥ 8 ∧ aU8VecRefTyped buf off < 128 ∧
      aU8VecRefTyped buf off % 8 = 2 ∧ aU8VecRefTyped buf (off + 1) < 128 ∧
      aU8VecRefTyped buf (off + 1) ≤ maxb ∧ aU8VecRefTyped buf (off + 1) > n - 2 → res = -2) ∧
    -- 8. Rejects unmatched top-level EGROUP (wire 4) even in legacy group mode (-7)
    (1 ≤ n ∧ n ≤ maxb ∧ aU8VecRefTyped buf off ≥ 8 ∧ aU8VecRefTyped buf off < 128 ∧
      aU8VecRefTyped buf off % 8 = 4 → resGrp = -7) ∧
    -- 9. Rejects unclosed 1-byte SGROUP (wire 3, n = 1) in legacy group mode (-7)
    (n = 1 ∧ 1 ≤ maxb ∧ aU8VecRefTyped buf off ≥ 8 ∧ aU8VecRefTyped buf off < 128 ∧
      aU8VecRefTyped buf off % 8 = 3 → resGrp = -7) := by
  have hrg : ((((((decide (off < 0)) || (decide (n < 0))) || (decide (off > aU8VecLenTyped buf))) ||
                (decide (n > aU8VecLenTyped buf - off))) || (decide (maxf < 0))) ||
              (decide (maxb < 0))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hnogrp_eq : ∀ (hnb : n ≤ maxb),
      proto_checked_proto_validate_message_typed buf off n maxf maxb maxd sc sr false =
      proto_checked_validate_msg_nogrp_loop_typed buf off (off + n) maxf maxb sc sr n (by omega) := by
    intro hnb; unfold proto_checked_proto_validate_message_typed
    rw [dite_eq_right_of_eq_false (eq_false (by rw [hrg]; exact Bool.false_ne_true)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (n > maxb) by omega)),
        dite_eq_left_of_eq_true (eq_true (by decide))]
  have hgrp_eq : ∀ (hnb : n ≤ maxb),
      proto_checked_proto_validate_message_typed buf off n maxf maxb maxd sc sr true =
      proto_checked_validate_msg_grp_loop_typed buf off (off + n) 0
        (aI64VecMakeTyped (3 + maxd) 0) maxf maxb maxd sc sr n (by omega) := by
    intro hnb; unfold proto_checked_proto_validate_message_typed
    rw [dite_eq_right_of_eq_false (eq_false (by rw [hrg]; exact Bool.false_ne_true)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (n > maxb) by omega)),
        dite_eq_right_of_eq_false (eq_false (by decide)),
        dite_eq_left_of_eq_true (eq_true (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_left_of_eq_true (eq_true (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega))]
  have hb0 := u8Ref_bounds buf off
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · -- 1. Empty message
    intro hn0; subst hn0; rw [hnogrp_eq (by omega), proto_checked_validate_msg_nogrp_loop_typed]
    rw [dite_eq_left_of_eq_true (eq_true (by omega)), dite_eq_left_of_eq_true (eq_true (by omega))]; omega
  · -- 2. n > maxb -> -9
    intro hgt; unfold proto_checked_proto_validate_message_typed
    rw [dite_eq_right_of_eq_false (eq_false (by rw [hrg]; exact Bool.false_ne_true)),
        dite_eq_left_of_eq_true (eq_true hgt)]
  · -- 3. field = 0 -> -5
    intro ⟨hn1, hnb, hlt8⟩
    rw [hnogrp_eq hnb, proto_checked_validate_msg_nogrp_loop_typed]
    have hu := u32_val_1byte buf off (off + n) sc hoff (by omega) hfit (by omega)
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (off ≥ off + n) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (n ≤ 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (maxf ≤ 0) by omega))]
    dsimp only; rw [hu.1, hu.2]
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (off + 1 < 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf off < 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (off + 1 - off > 5) by omega))]
    simp only [fdiv_pos_eq _ 8 (by omega), fmod_pos_eq _ 8 (by omega)]
    rw [dite_eq_left_of_eq_true (eq_true (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega))]
  · -- 4. wire 6/7 -> -8
    intro ⟨hn1, hnb, hge8, hlt128, hw67⟩
    rw [hnogrp_eq hnb, proto_checked_validate_msg_nogrp_loop_typed]
    have hu := u32_val_1byte buf off (off + n) sc hoff (by omega) hfit hlt128
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (off ≥ off + n) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (n ≤ 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (maxf ≤ 0) by omega))]
    dsimp only; rw [hu.1, hu.2]
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (off + 1 < 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf off < 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (off + 1 - off > 5) by omega))]
    simp only [fdiv_pos_eq _ 8 (by omega), fmod_pos_eq _ 8 (by omega)]
    rw [dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_right_of_eq_false (eq_false (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_left_of_eq_true (eq_true (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hw67))]
  · -- 5. wire 3/4 in strict proto3 -> -7
    intro ⟨hn1, hnb, hge8, hlt128, hw34⟩
    rw [hnogrp_eq hnb, proto_checked_validate_msg_nogrp_loop_typed]
    have hu := u32_val_1byte buf off (off + n) sc hoff (by omega) hfit hlt128
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (off ≥ off + n) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (n ≤ 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (maxf ≤ 0) by omega))]
    dsimp only; rw [hu.1, hu.2]
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (off + 1 < 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf off < 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (off + 1 - off > 5) by omega))]
    simp only [fdiv_pos_eq _ 8 (by omega), fmod_pos_eq _ 8 (by omega)]
    rw [dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_right_of_eq_false (eq_false (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_left_of_eq_true (eq_true (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hw34))]
  · -- 6. truncated I64 / I32 -> -2
    intro ⟨hn1, hnb, hge8, hlt128, htr⟩
    rw [hnogrp_eq hnb, proto_checked_validate_msg_nogrp_loop_typed]
    have hu := u32_val_1byte buf off (off + n) sc hoff (by omega) hfit hlt128
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (off ≥ off + n) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (n ≤ 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (maxf ≤ 0) by omega))]
    dsimp only; rw [hu.1, hu.2]
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (off + 1 < 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf off < 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (off + 1 - off > 5) by omega))]
    simp only [fdiv_pos_eq _ 8 (by omega), fmod_pos_eq _ 8 (by omega)]
    rw [dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_right_of_eq_false (eq_false (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf off % 8 = 0) by omega))]
    rcases htr with ⟨hw1, hlt9⟩ | ⟨hw5, hlt5⟩
    · rw [dite_eq_left_of_eq_true (eq_true hw1), dite_eq_left_of_eq_true (eq_true (by omega))]
    · rw [dite_eq_right_of_eq_false (eq_false (by omega)),
          dite_eq_right_of_eq_false (eq_false (by omega)),
          dite_eq_left_of_eq_true (eq_true (by omega))]
  · -- 7. truncated LEN -> -2
    intro ⟨hn2, hnb, hge8, hlt128, hw2, hl128, hlmb, hlovf⟩
    rw [hnogrp_eq hnb, proto_checked_validate_msg_nogrp_loop_typed]
    have hu := u32_val_1byte buf off (off + n) sc hoff (by omega) hfit hlt128
    have hu2 := u32_val_1byte buf (off + 1) (off + n) sc (by omega) (by omega) hfit hl128
    have hlen_err : proto_checked_scan_len_payload_typed buf (off + 1) (off + n) maxb sc = -2 := by
      unfold proto_checked_scan_len_payload_typed; rw [hu2.2]
      rw [dite_eq_right_of_eq_false (eq_false (show ¬ (off + 1 + 1 < 0) by omega)),
          dite_eq_right_of_eq_false (eq_false (show ¬ (off + 1 + 1 - (off + 1) > 5) by omega))]
      dsimp only; rw [hu2.1]
      have hlb := u8Ref_bounds buf (off + 1)
      rw [dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf (off + 1) < 0) by omega)),
          dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf (off + 1) > maxb) by omega)),
          dite_eq_left_of_eq_true (eq_true (by omega))]
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (off ≥ off + n) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (n ≤ 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (maxf ≤ 0) by omega))]
    dsimp only; rw [hu.1, hu.2]
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (off + 1 < 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf off < 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (off + 1 - off > 5) by omega))]
    simp only [fdiv_pos_eq _ 8 (by omega), fmod_pos_eq _ 8 (by omega)]
    rw [dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_right_of_eq_false (eq_false (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf off % 8 = 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf off % 8 = 1) by omega)),
        dite_eq_left_of_eq_true (eq_true hw2)]
    rw [hlen_err, dite_eq_left_of_eq_true (eq_true (show (-2 : Int) < 0 by omega))]
  · -- 8. unmatched top-level EGROUP in group mode -> -7
    intro ⟨hn1, hnb, hge8, hlt128, hw4⟩
    rw [hgrp_eq hnb, proto_checked_validate_msg_grp_loop_typed]
    have hu := u32_val_1byte buf off (off + n) sc hoff (by omega) hfit hlt128
    let stk0 := aI64VecMakeTyped (3 + maxd) 0
    have hstk0 : aI64VecLenTyped stk0 = 3 + maxd := i64Len_make (3 + maxd) 0 (by omega)
    have hstep4 : proto_checked_validate_msg_grp_step_typed buf off (off + n) 0 stk0 maxb maxd sc sr =
        proto_checked_put_i64_typed stk0 0 (-7) := by
      unfold proto_checked_validate_msg_grp_step_typed; dsimp only; rw [hu.1, hu.2]
      rw [dite_eq_right_of_eq_false (eq_false (show ¬ (off + 1 < 0) by omega)),
          dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf off < 0) by omega)),
          dite_eq_right_of_eq_false (eq_false (show ¬ (off + 1 - off > 5) by omega))]
      simp only [fdiv_pos_eq _ 8 (by omega), fmod_pos_eq _ 8 (by omega)]
      rw [dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
          dite_eq_right_of_eq_false (eq_false (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)),
          dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
          dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf off % 8 = 0) by omega)),
          dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf off % 8 = 1) by omega)),
          dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf off % 8 = 2) by omega)),
          dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf off % 8 = 3) by omega)),
          dite_eq_left_of_eq_true (eq_true hw4),
          dite_eq_left_of_eq_true (eq_true (by simp))]
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (off ≥ off + n) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (n ≤ 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (maxf ≤ 0) by omega)),
        hstep4, proto_put_i64_eq stk0 0 (-7) (by omega) (by rw [hstk0]; omega)]
    dsimp only
    rw [get_i64_ib (aI64VecSetTyped stk0 0 (-7)) 0 (by omega) (by rw [i64Len_set, hstk0]; omega),
        i64Ref_set_same stk0 0 (-7) (by omega) (by rw [hstk0]; omega),
        dite_eq_left_of_eq_true (eq_true (show (-7 : Int) < 0 by omega))]
  · -- 9. unclosed SGROUP at EOF -> -7
    intro ⟨hn1, hnb, hge8, hlt128, hw3⟩
    subst hn1
    rw [hgrp_eq hnb, proto_checked_validate_msg_grp_loop_typed]
    have hu := u32_val_1byte buf off (off + 1) sc hoff (by omega) hfit hlt128
    let stk0 := aI64VecMakeTyped (3 + maxd) 0
    have hstk0 : aI64VecLenTyped stk0 = 3 + maxd := i64Len_make (3 + maxd) 0 (by omega)
    let fld := aU8VecRefTyped buf off / 8
    have hstep3 : proto_checked_validate_msg_grp_step_typed buf off (off + 1) 0 stk0 maxb maxd sc sr =
        proto_checked_put_i64_typed (proto_checked_put_i64_typed (proto_checked_put_i64_typed
          (proto_checked_put_i64_typed stk0 3 fld) 0 0) 1 (off + 1)) 2 1 := by
      unfold proto_checked_validate_msg_grp_step_typed; dsimp only; rw [hu.1, hu.2]
      rw [dite_eq_right_of_eq_false (eq_false (show ¬ (off + 1 < 0) by omega)),
          dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf off < 0) by omega)),
          dite_eq_right_of_eq_false (eq_false (show ¬ (off + 1 - off > 5) by omega))]
      simp only [fdiv_pos_eq _ 8 (by omega), fmod_pos_eq _ 8 (by omega)]
      rw [dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
          dite_eq_right_of_eq_false (eq_false (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)),
          dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
          dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf off % 8 = 0) by omega)),
          dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf off % 8 = 1) by omega)),
          dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf off % 8 = 2) by omega)),
          dite_eq_left_of_eq_true (eq_true hw3),
          dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega))]
      simp only [Int.add_zero, show (0 : Int) + 1 = 1 by decide]; rfl
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (off ≥ off + 1) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ ((1 : Int) ≤ 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (maxf ≤ 0) by omega))]
    dsimp only; rw [hstep3]
    rw [proto_put_i64_eq stk0 3 fld (by omega) (by rw [hstk0]; omega),
        proto_put_i64_eq _ 0 0 (by omega) (by rw [i64Len_set, hstk0]; omega),
        proto_put_i64_eq _ 1 (off + 1) (by omega) (by rw [i64Len_set, i64Len_set, hstk0]; omega),
        proto_put_i64_eq _ 2 1 (by omega) (by rw [i64Len_set, i64Len_set, i64Len_set, hstk0]; omega)]
    have hlen4 : aI64VecLenTyped (aI64VecSetTyped (aI64VecSetTyped (aI64VecSetTyped (aI64VecSetTyped stk0 3 fld) 0 0) 1 (off + 1)) 2 1) = 3 + maxd := by
      rw [i64Len_set, i64Len_set, i64Len_set, i64Len_set, hstk0]
    rw [get_i64_ib _ 0 (by omega) (by rw [hlen4]; omega),
        get_i64_ib _ 1 (by omega) (by rw [hlen4]; omega),
        get_i64_ib _ 2 (by omega) (by rw [hlen4]; omega),
        i64Ref_set_ne _ 2 0 _ (by omega) (by omega) (by omega),
        i64Ref_set_ne _ 1 0 _ (by omega) (by omega) (by omega),
        i64Ref_set_same _ 0 0 (by omega) (by rw [i64Len_set, hstk0]; omega),
        i64Ref_set_ne _ 2 1 _ (by omega) (by omega) (by omega),
        i64Ref_set_same _ 1 (off + 1) (by omega) (by rw [i64Len_set, i64Len_set, hstk0]; omega),
        i64Ref_set_same _ 2 1 (by omega) (by rw [i64Len_set, i64Len_set, i64Len_set, hstk0]; omega),
        dite_eq_right_of_eq_false (eq_false (show ¬ ((0 : Int) < 0) by omega))]
    rw [proto_checked_validate_msg_grp_loop_typed]
    rw [dite_eq_left_of_eq_true (eq_true (Int.le_refl (off + 1))),
        dite_eq_right_of_eq_false (eq_false (by simp))]

/-! ## Section 5: Core Group, Packed-Budget & Wrapper Bounds Soundness (Round-1 Hardening) -/

/-- Legacy v2 group stack invariants on `validate-msg-grp-step` (pins P1/P25 mismatched EGROUP field `-7`
    and P2/P26 exact `max-depth` boundary for SGROUP). -/
theorem proto_group_invariants (buf stk : List Int) (pos endp gsp maxb maxd : Int) (sc sr : Bool)
    (hp : 0 ≤ pos) (hlt : pos < endp) (he : endp ≤ aU8VecLenTyped buf)
    (hmd : 1 ≤ maxd) (hstk : 3 + maxd ≤ aI64VecLenTyped stk)
    (hb : 8 ≤ aU8VecRefTyped buf pos ∧ aU8VecRefTyped buf pos < 128) :
    let s := proto_checked_validate_msg_grp_step_typed buf pos endp gsp stk maxb maxd sc sr
    let fld := aU8VecRefTyped buf pos / 8
    let wt := aU8VecRefTyped buf pos % 8
    -- P1: EGROUP (wire 4) whose field number differs from top-of-stack SGROUP field is rejected with `-7`
    (1 ≤ gsp ∧ gsp ≤ maxd ∧ wt = 4 ∧ aI64VecRefTyped stk (3 + (gsp - 1)) ≠ fld →
      aI64VecRefTyped s 0 = -7) ∧
    -- P2a: SGROUP (wire 3) at `gsp = maxd` (exceeding `max-depth`) is rejected with `-7`
    (gsp = maxd ∧ wt = 3 → aI64VecRefTyped s 0 = -7) ∧
    -- P2b: SGROUP (wire 3) at `0 ≤ gsp < maxd` (within `max-depth`) succeeds and pushes `gsp + 1`
    (0 ≤ gsp ∧ gsp < maxd ∧ wt = 3 →
      aI64VecRefTyped s 0 = 0 ∧ aI64VecRefTyped s 1 = pos + 1 ∧ aI64VecRefTyped s 2 = gsp + 1) := by
  have hu := u32_val_1byte buf pos endp sc hp hlt he hb.2
  refine ⟨?_, ?_, ?_⟩
  · -- P1: mismatched EGROUP field -> -7
    intro ⟨hg1, hgm, hw4, hne⟩
    unfold proto_checked_validate_msg_grp_step_typed; dsimp only; rw [hu.1, hu.2]
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (pos + 1 < 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf pos < 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (pos + 1 - pos > 5) by omega))]
    simp only [fdiv_pos_eq _ 8 (by omega), fmod_pos_eq _ 8 (by omega)]
    rw [dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_right_of_eq_false (eq_false (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf pos % 8 = 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf pos % 8 = 1) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf pos % 8 = 2) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf pos % 8 = 3) by omega)),
        dite_eq_left_of_eq_true (eq_true hw4)]
    rw [get_i64_ib stk (3 + (gsp - 1)) (by omega) (by omega),
        dite_eq_left_of_eq_true (eq_true (show ((decide (gsp ≤ 0)) || !(decide (aI64VecRefTyped stk (3 + (gsp - 1)) = aU8VecRefTyped buf pos / 8))) = true by
          simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; exact Or.inr hne))]
    rw [proto_put_i64_eq stk 0 (-7) (by omega) (by omega), i64Ref_set_same stk 0 (-7) (by omega) (by omega)]
  · -- P2a: SGROUP at gsp = maxd -> -7
    intro ⟨hg, hw3⟩
    unfold proto_checked_validate_msg_grp_step_typed; dsimp only; rw [hu.1, hu.2]
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (pos + 1 < 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf pos < 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (pos + 1 - pos > 5) by omega))]
    simp only [fdiv_pos_eq _ 8 (by omega), fmod_pos_eq _ 8 (by omega)]
    rw [dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_right_of_eq_false (eq_false (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf pos % 8 = 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf pos % 8 = 1) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf pos % 8 = 2) by omega)),
        dite_eq_left_of_eq_true (eq_true hw3),
        dite_eq_left_of_eq_true (eq_true (show ((decide (gsp < 0)) || (decide (gsp ≥ maxd))) = true by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; omega))]
    rw [proto_put_i64_eq stk 0 (-7) (by omega) (by omega), i64Ref_set_same stk 0 (-7) (by omega) (by omega)]
  · -- P2b: SGROUP at 0 <= gsp < maxd -> ok, ngsp = gsp + 1
    intro ⟨hg0, hglt, hw3⟩
    unfold proto_checked_validate_msg_grp_step_typed; dsimp only; rw [hu.1, hu.2]
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (pos + 1 < 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf pos < 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (pos + 1 - pos > 5) by omega))]
    simp only [fdiv_pos_eq _ 8 (by omega), fmod_pos_eq _ 8 (by omega)]
    rw [dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_right_of_eq_false (eq_false (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf pos % 8 = 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf pos % 8 = 1) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (aU8VecRefTyped buf pos % 8 = 2) by omega)),
        dite_eq_left_of_eq_true (eq_true hw3),
        dite_eq_right_of_eq_false (eq_false (show ¬ (((decide (gsp < 0)) || (decide (gsp ≥ maxd))) = true) by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; omega))]
    rw [proto_put_i64_eq stk (3 + gsp) _ (by omega) (by omega),
        proto_put_i64_eq _ 0 0 (by omega) (by rw [i64Len_set]; omega),
        proto_put_i64_eq _ 1 (pos + 1) (by omega) (by rw [i64Len_set, i64Len_set]; omega),
        proto_put_i64_eq _ 2 (gsp + 1) (by omega) (by rw [i64Len_set, i64Len_set, i64Len_set]; omega)]
    refine ⟨?_, ?_, ?_⟩
    · rw [i64Ref_set_ne _ 2 0 _ (by omega) (by omega) (by omega),
          i64Ref_set_ne _ 1 0 _ (by omega) (by omega) (by omega),
          i64Ref_set_same _ 0 0 (by omega) (by rw [i64Len_set]; omega)]
    · rw [i64Ref_set_ne _ 2 1 _ (by omega) (by omega) (by omega),
          i64Ref_set_same _ 1 (pos + 1) (by omega) (by rw [i64Len_set, i64Len_set]; omega)]
    · rw [i64Ref_set_same _ 2 (gsp + 1) (by omega) (by rw [i64Len_set, i64Len_set, i64Len_set]; omega)]

/-- Packed repeated varint `max-items` budget boundary soundness (pins P5/P27 exact `cnt ≥ max-items` -> `-9`,
    and exact `max-items` acceptance). -/
theorem proto_packed_varint_budget_sound (buf : List Int) (off n maxit : Int) (sc : Bool)
    (hoff : 0 ≤ off) (hn : 1 ≤ n) (hfit : off + n ≤ aU8VecLenTyped buf) :
    (maxit = 0 → proto_checked_proto_validate_packed_varint_typed buf off n maxit sc = -9) ∧
    (n = 1 ∧ maxit = 1 ∧ aU8VecRefTyped buf off < 128 →
      proto_checked_proto_validate_packed_varint_typed buf off n maxit sc = 1) := by
  refine ⟨fun hm0 => ?_, fun ⟨hn1, hm1, hb⟩ => ?_⟩
  · subst hm0; unfold proto_checked_proto_validate_packed_varint_typed
    rw [dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
        proto_checked_packed_varint_loop_typed,
        dite_eq_right_of_eq_false (eq_false (show ¬ (off ≥ off + n) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ (n ≤ 0) by omega)),
        dite_eq_left_of_eq_true (eq_true (show (0 : Int) ≥ 0 by omega))]
  · subst hn1; subst hm1; unfold proto_checked_proto_validate_packed_varint_typed
    have hu := u32_val_1byte buf off (off + 1) sc hoff (by omega) hfit hb
    rw [dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
        proto_checked_packed_varint_loop_typed,
        dite_eq_right_of_eq_false (eq_false (show ¬ (off ≥ off + 1) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ ((1 : Int) ≤ 0) by omega)),
        dite_eq_right_of_eq_false (eq_false (show ¬ ((0 : Int) ≥ 1) by omega))]
    dsimp only; rw [hu.2,
        dite_eq_right_of_eq_false (eq_false (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)),
        proto_checked_packed_varint_loop_typed,
        dite_eq_left_of_eq_true (eq_true (Int.le_refl (off + 1))),
        dite_eq_left_of_eq_true (eq_true rfl)]; rfl

/-- `proto-valid?` fails closed (`false`) on negative or out-of-range bounds (seals H1 negative-bounds bypass). -/
theorem proto_valid_rejects_neg_bounds (buf : List Int) (off n maxf maxb : Int) (sc : Bool)
    (hbad : off < 0 ∨ n < 0 ∨ off > aU8VecLenTyped buf ∨ n > aU8VecLenTyped buf - off) :
    proto_checked_proto_valid_p_typed buf off n maxf maxb sc = false := by
  unfold proto_checked_proto_valid_p_typed
  rcases hbad with h1 | h2 | h3 | h4
  · simp only [show ¬ (off ≥ 0) by omega, ↓reduceDIte]
  · by_cases h0 : off ≥ 0
    · simp only [h0, show ¬ (n ≥ 0) by omega, ↓reduceDIte]
    · simp only [h0, ↓reduceDIte]
  · by_cases h0 : off ≥ 0
    · by_cases hn : n ≥ 0
      · simp only [h0, hn, show ¬ (off ≤ aU8VecLenTyped buf) by omega, ↓reduceDIte]
      · simp only [h0, hn, ↓reduceDIte]
    · simp only [h0, ↓reduceDIte]
  · by_cases h0 : off ≥ 0
    · by_cases hn : n ≥ 0
      · by_cases ho : off ≤ aU8VecLenTyped buf
        · simp only [h0, hn, ho, show ¬ (n ≤ aU8VecLenTyped buf - off) by omega, ↓reduceDIte]
        · simp only [h0, hn, ho, ↓reduceDIte]
      · simp only [h0, hn, ↓reduceDIte]
    · simp only [h0, ↓reduceDIte]

#print axioms proto_field_valid_iff
#print axioms proto_wire_valid_iff
#print axioms proto_varint_size_bounds
#print axioms proto_tag_size_bounds
#print axioms proto_decode_zigzag64_checked_rejects_neg
#print axioms proto_zigzag64_checked_bijection
#print axioms proto_zigzag64_limbs_bijection
#print axioms proto_write_read_varint64_loop
#print axioms proto_encode_decode_varint64_roundtrip
#print axioms proto_scan_varint_skip_loop_equiv
#print axioms proto_scan_varint_skip_equiv
#print axioms proto_scan_varint_sound
#print axioms proto_scan_tag_sound
#print axioms proto_encode_decode_tag_roundtrip
#print axioms proto_packed_fixed_sound
#print axioms proto_validate_message_sound
#print axioms proto_group_invariants
#print axioms proto_packed_varint_budget_sound
#print axioms proto_valid_rejects_neg_bounds

end ProtoCheckedProof
