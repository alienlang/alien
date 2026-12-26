-- @alien-proof: proof-of-extracted
/-
  ProtoCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/proto_checked.aln`, extracted mechanically into `ProtoCheckedExtracted.lean`.
  All specifications (`ProtoFieldSpec`, `ProtoWireSpec`, `ProtoTagSpec`, `ProtoVarintSizeSpec`,
  `ProtoZigZagSpec`) are written directly from the Protocol Buffers v2/v3 wire specification
  with zero reference to extracted Alien code.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienTypedPrelude
import ProtoCheckedExtracted

namespace ProtoCheckedProof
open AlienPrelude AlienTypedPrelude ProtoCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Shared Byte-Buffer & Stack Lemmas -/

private theorem put_u8_eq (xs : List Int) (wp b : Int) (h0 : 0 <= wp)
    (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 <= b) (hb1 : b <= 255) :
    proto_checked_put_u8_typed xs wp b = aU8VecSetTyped xs wp b := by
  unfold proto_checked_put_u8_typed; rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]

private theorem put_u8_len (xs : List Int) (wp b : Int) :
    aU8VecLenTyped (proto_checked_put_u8_typed xs wp b) = aU8VecLenTyped xs := by
  unfold proto_checked_put_u8_typed; split <;> simp only [alien_u8Len_set]

private theorem put_i64_eq (xs : List Int) (i v : Int) (h0 : 0 <= i) (h1 : i < aI64VecLenTyped xs) :
    proto_checked_put_i64_typed xs i v = aI64VecSetTyped xs i v := by
  unfold proto_checked_put_i64_typed; rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]

private theorem get_i64_ib (stk : List Int) (idx : Int) (h0 : 0 <= idx) (h1 : idx < aI64VecLenTyped stk) :
    (if _h : ((decide (idx >= 0)) && (decide (idx < aI64VecLenTyped stk))) = true
     then aI64VecRefTyped stk idx else 0) = aI64VecRefTyped stk idx := by
  rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]

/-! ## Independent Textbook Protobuf v2/v3 Wire Specifications -/

/-- Textbook Protobuf field number validity (`1..2^29-1`, excluding reserved `19000..19999` in strict mode). -/
def ProtoFieldSpec (field : Int) (strictRes : Bool) : Prop :=
  1 <= field /\ field <= 536870911 /\ (strictRes = true -> Not (19000 <= field /\ field <= 19999))

/-- Textbook Protobuf wire type validity (`0/1/2/5`, plus legacy `3/4` when `allowGrp = true`; never `6/7`). -/
def ProtoWireSpec (wire : Int) (allowGrp : Bool) : Prop :=
  (wire = 0 \/ wire = 1 \/ wire = 2 \/ wire = 5) \/ (allowGrp = true /\ (wire = 3 \/ wire = 4))

/-- Textbook Protobuf tag validity combining field number and wire type specs. -/
def ProtoTagSpec (field wire : Int) (strictRes allowGrp : Bool) : Prop :=
  ProtoFieldSpec field strictRes /\ ProtoWireSpec wire allowGrp

/-- Textbook Protobuf base-128 canonical unsigned 64-bit varint byte width (`1..10`). -/
def ProtoVarintSizeSpec (val : Int) (sz : Int) : Prop := (sz = 1 /\ 0 <= val /\ val < 128) \/
  (sz = 2 /\ 128 <= val /\ val < 16384) \/ (sz = 3 /\ 16384 <= val /\ val < 2097152) \/
  (sz = 4 /\ 2097152 <= val /\ val < 268435456) \/ (sz = 5 /\ 268435456 <= val /\ val < 34359738368) \/
  (sz = 6 /\ 34359738368 <= val /\ val < 4398046511104) \/ (sz = 7 /\ 4398046511104 <= val /\ val < 562949953421312) \/
  (sz = 8 /\ 562949953421312 <= val /\ val < 72057594037927936) \/
  (sz = 9 /\ 72057594037927936 <= val /\ val < 9223372036854775808) \/
  (sz = 10 /\ 9223372036854775808 <= val /\ val < 18446744073709551616)

/-- Textbook Protobuf ZigZag encoding map `Z -> N`. -/
def ProtoZigZagSpec (x : Int) : Int := if x >= 0 then 2 * x else -2 * x - 1

/-! ## Section 1: Field, Wire, Size & ZigZag64 Bijection -/

theorem proto_field_valid_iff (field : Int) (sr : Bool) :
    proto_checked_proto_field_valid_p_typed field sr = true <-> ProtoFieldSpec field sr := by
  unfold proto_checked_proto_field_valid_p_typed ProtoFieldSpec
  cases sr <;> simp only [Bool.not_false, Bool.not_true, Bool.true_or, Bool.false_or, Bool.and_true, Bool.and_eq_true,
    Bool.or_eq_true, decide_eq_true_eq, Bool.false_eq_true, false_implies, true_implies, and_true]
  constructor <;> intro h <;> omega

theorem proto_wire_valid_iff (wire : Int) (ag : Bool) :
    proto_checked_proto_wire_valid_p_typed wire ag = true <-> ProtoWireSpec wire ag := by
  unfold proto_checked_proto_wire_valid_p_typed ProtoWireSpec
  cases ag <;> simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, Bool.false_and, Bool.true_and,
    Bool.false_eq_true, false_and, true_and, or_false] <;> split <;> (try split) <;> simp_all <;> omega

theorem proto_varint_size_bounds (hi lo : Int) : (0 <= hi /\ hi <= 4294967295 /\ 0 <= lo /\ lo <= 4294967295 ->
      1 <= proto_checked_proto_varint_size_typed hi lo /\ proto_checked_proto_varint_size_typed hi lo <= 10 /\
      ProtoVarintSizeSpec (hi * 4294967296 + lo) (proto_checked_proto_varint_size_typed hi lo)) /\
    ((hi < 0 \/ hi > 4294967295 \/ lo < 0 \/ lo > 4294967295) -> proto_checked_proto_varint_size_typed hi lo = 0) := by
  unfold proto_checked_proto_varint_size_typed ProtoVarintSizeSpec
  refine .intro (fun h => ?_) (fun hbad => dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega))
  rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
  repeat (first | omega | split)

theorem proto_tag_size_bounds (field wire : Int) (sr : Bool) : (ProtoFieldSpec field sr /\ 0 <= wire /\ wire <= 5 ->
      1 <= proto_checked_proto_tag_size_typed field wire sr /\ proto_checked_proto_tag_size_typed field wire sr <= 5) /\
    ((Not (ProtoFieldSpec field sr) \/ wire < 0 \/ wire > 5) ->
      proto_checked_proto_tag_size_typed field wire sr = 0) := by
  unfold proto_checked_proto_tag_size_typed
  refine .intro (fun h => ?_) (fun hbad => dite_eq_right ?_)
  . have hf := h.1; unfold ProtoFieldSpec at hf
    have hvs := (proto_varint_size_bounds 0 (field * 8 + wire)).1
      (.intro (by omega) (.intro (by omega) (.intro (by omega) (by omega))))
    rw [dite_eq_left (by rw [(proto_field_valid_iff field sr).2 h.1]; simp only [Bool.true_and, Bool.and_eq_true,
      decide_eq_true_eq]; omega)]
    have hsp := hvs.2.2; unfold ProtoVarintSizeSpec at hsp; exact .intro hvs.1 (by omega)
  . intro hc; simp only [Bool.and_eq_true, decide_eq_true_eq] at hc
    rcases hbad with h1 | h2 | h3
    . exact h1 ((proto_field_valid_iff field sr).1 hc.1.1)
    all_goals omega

private theorem aIn61_int_iff (v : Int) :
    aIn61 (AVal.int v) = true <-> (-1152921504606846976 <= v /\ v <= 1152921504606846975) := by
  unfold aIn61; simp only [Bool.and_eq_true, decide_eq_true_eq]

/-- Sole public scalar ZigZag64 decoder rejects every negative 61-bit input with `Err -1`
    (eliminating the raw `-1 -> 0` collision on both runtime `AVal` and typed `ResultResult`). -/
theorem proto_decode_zigzag64_checked_rejects_neg [AValModel] (z : Int)
    (hz0 : -1152921504606846976 <= z) (hz1 : z < 0) : proto_checked_proto_decode_zigzag64_checked (AVal.int z) =
      AVal.vec [AVal.err "__data_13:result/result:result/err", AVal.int (-1)] /\
    proto_checked_proto_decode_zigzag64_checked_typed z = ResultResult.result_err (-1) := by
  have hinz : aIn61 (AVal.int z) = true := (aIn61_int_iff z).2 (by omega)
  have hterr : aIsDataTagStr "__data_13:result/result:result/err" = true := by decide
  unfold proto_checked_proto_decode_zigzag64_checked aGuard aGuardTy aIsDataTag aLt aTruth aBool
    proto_checked_proto_decode_zigzag64_checked_typed
  simp only [hinz, hz1, decide_true, reduceIte, hterr, Bool.or_true, reduceDIte, and_self]

/-- Runtime `AVal`/`aRet61` + typed `ResultResult` ZigZag64 bijection on the exact non-overflowing
    61-bit domain `[-2^59, 2^59 - 1] <-> [0, 2^60 - 1]`, plus fail-closed out-of-range `-1` guard. -/
theorem proto_zigzag64_checked_bijection [AValModel] (x z : Int) :
    -- 1. Runtime AVal / aRet61 + typed encode -> checked-decode round-trip on [-2^59, 2^59 - 1]
    ((-576460752303423488 <= x /\ x <= 576460752303423487) ->
      proto_checked_proto_encode_zigzag64 (AVal.int x) = AVal.int (ProtoZigZagSpec x) /\
      0 <= ProtoZigZagSpec x /\ ProtoZigZagSpec x <= 1152921504606846975 /\
      proto_checked_proto_decode_zigzag64_checked (proto_checked_proto_encode_zigzag64 (AVal.int x)) =
        AVal.vec [AVal.err "__data_13:result/result:result/ok", AVal.int x] /\
      proto_checked_proto_decode_zigzag64_checked_typed (proto_checked_proto_encode_zigzag64_typed x) =
        ResultResult.result_ok x) /\
    -- 2. Runtime AVal / aRet61 + typed checked-decode -> encode round-trip on [0, 2^60 - 1]
    ((0 <= z /\ z <= 1152921504606846975) -> exists d : Int, proto_checked_proto_decode_zigzag64_checked (AVal.int z) =
          AVal.vec [AVal.err "__data_13:result/result:result/ok", AVal.int d] /\
        proto_checked_proto_decode_zigzag64_checked_typed z = ResultResult.result_ok d /\
        proto_checked_proto_encode_zigzag64 (AVal.int d) = AVal.int z) /\
    -- 3. Fail-closed out-of-range guard (-1) on 61-bit i64 inputs outside [-2^59, 2^59 - 1]
    ((-1152921504606846976 <= x /\ x <= 1152921504606846975 /\ (x < -576460752303423488 \/ x >= 576460752303423488)) ->
      proto_checked_proto_encode_zigzag64 (AVal.int x) = AVal.int (-1)) := by
  have h2ne0 : ((2 : Int) == 0) = false := by decide
  have htok : aIsDataTagStr "__data_13:result/result:result/ok" = true := by decide
  have f2 := fun v => alien_fmod_pos_eq v 2 (by omega); have d2 := fun v => alien_fdiv_pos_eq v 2 (by omega)
  refine .intro (fun hx => ?_) (.intro (fun hz => ?_) (fun hi => ?_))
  . have hinx : aIn61 (AVal.int x) = true := (aIn61_int_iff x).2 (by omega)
    have henc : proto_checked_proto_encode_zigzag64 (AVal.int x) = AVal.int (ProtoZigZagSpec x) := by
      unfold proto_checked_proto_encode_zigzag64 ProtoZigZagSpec aGuard aRet61 aLt aGe aMul aSub aAdd aTruth aBool
      simp only [hinx, reduceIte, show Not (x < -576460752303423488) by omega,
        show Not (x >= 576460752303423488) by omega, decide_false, Bool.false_eq_true]
      by_cases hge : x >= 0
      . simp only [hge, decide_true, reduceIte, (aIn61_int_iff (2 * x)).2 (by omega)]
      . simp only [hge, decide_false, Bool.false_eq_true, reduceIte,
          (aIn61_int_iff ((-1 - x) + (-1 - x) + 1)).2 (by omega)]; congr 1; omega
    have hsp : 0 <= ProtoZigZagSpec x /\ ProtoZigZagSpec x <= 1152921504606846975 := by
      unfold ProtoZigZagSpec; split <;> omega
    refine .intro henc (.intro hsp.1 (.intro hsp.2 (.intro ?_ ?_)))
    . rw [henc]
      have hinz : aIn61 (AVal.int (ProtoZigZagSpec x)) = true := (aIn61_int_iff _).2 (by omega)
      have hnn : proto_checked_decode_zigzag64_nonneg (AVal.int (ProtoZigZagSpec x)) = AVal.int x := by
        unfold proto_checked_decode_zigzag64_nonneg aGuard aRet61 aNumEq aMod aDiv aSub aTruth aBool
        simp only [hinz, h2ne0, Bool.false_eq_true, reduceIte, f2, d2]
        unfold ProtoZigZagSpec
        by_cases hge : x >= 0
        . simp only [hge, reduceIte, show 2 * x % 2 = 0 by omega, show 2 * x / 2 = x by omega, decide_true, hinx]
        . simp only [hge, reduceIte, show Not ((-2 * x - 1) % 2 = 0) by omega, decide_false, Bool.false_eq_true,
            show 0 - (-2 * x - 1) / 2 - 1 = x by omega, hinx]
      unfold proto_checked_proto_decode_zigzag64_checked aGuard aGuardTy aIsDataTag aLt aTruth aBool
      simp only [hinz, show Not (ProtoZigZagSpec x < 0) by omega, decide_false, Bool.false_eq_true, reduceIte,
        hnn, htok, decide_true, Bool.true_or]
    . unfold proto_checked_proto_decode_zigzag64_checked_typed proto_checked_decode_zigzag64_nonneg_typed
        proto_checked_proto_encode_zigzag64_typed
      simp only [show (decide (x < -576460752303423488) || decide (x >= 576460752303423488)) = false by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, reduceDIte]
      by_cases hge : x >= 0
      . simp only [hge, show Not (2 * x < 0) by omega, reduceDIte, f2, d2, show 2 * x % 2 = 0 by omega,
          show 2 * x / 2 = x by omega]
      . simp only [hge, show Not ((-1 - x) + (-1 - x) + 1 < 0) by omega, reduceDIte, f2, d2,
          show Not (((-1 - x) + (-1 - x) + 1) % 2 =
              0) by omega, show 0 - ((-1 - x) + (-1 - x) + 1) / 2 - 1 = x by omega]
  . have hinz : aIn61 (AVal.int z) = true := (aIn61_int_iff z).2 (by omega)
    refine .intro (if z % 2 = 0 then z / 2 else 0 - z / 2 - 1) (.intro ?_ (.intro ?_ ?_))
    . have hnn : proto_checked_decode_zigzag64_nonneg (AVal.int z) =
          AVal.int (if z % 2 = 0 then z / 2 else 0 - z / 2 - 1) := by
        unfold proto_checked_decode_zigzag64_nonneg aGuard aRet61 aNumEq aMod aDiv aSub aTruth aBool
        simp only [hinz, h2ne0, Bool.false_eq_true, reduceIte, f2, d2]
        by_cases hev : z % 2 = 0
        . simp only [hev, decide_true, reduceIte, (aIn61_int_iff (z / 2)).2 (by omega)]
        . simp only [hev, decide_false, Bool.false_eq_true, reduceIte, (aIn61_int_iff (0 - z / 2 - 1)).2 (by omega)]
      unfold proto_checked_proto_decode_zigzag64_checked aGuard aGuardTy aIsDataTag aLt aTruth aBool
      simp only [hinz, show Not (z < 0) by omega, decide_false, Bool.false_eq_true, reduceIte,
        hnn, htok, decide_true, Bool.true_or]
    . unfold proto_checked_proto_decode_zigzag64_checked_typed proto_checked_decode_zigzag64_nonneg_typed
      simp only [show Not (z < 0) by omega, reduceDIte, f2, d2]; split <;> rfl
    . unfold proto_checked_proto_encode_zigzag64 aGuard aRet61 aLt aGe aMul aSub aAdd aTruth aBool
      by_cases hev : z % 2 = 0 <;> simp only [hev, reduceIte]
      . simp only [(aIn61_int_iff (z / 2)).2 (by omega), show Not (z / 2 < -576460752303423488) by omega,
          show Not (z / 2 >= 576460752303423488) by omega, show z / 2 >= 0 by omega,
          decide_false, decide_true, Bool.false_eq_true, show 2 * (z / 2) = z by omega, hinz, reduceIte]
      . simp only [(aIn61_int_iff (0 - z / 2 - 1)).2 (by omega),
          show Not (0 - z / 2 - 1 < -576460752303423488) by omega,
          show Not (0 - z / 2 - 1 >= 576460752303423488) by omega, show Not (0 - z / 2 - 1 >= 0) by omega,
          decide_false, Bool.false_eq_true, show (-1 - (0 - z / 2 - 1)) + (-1 - (0 - z / 2 - 1)) + 1 = z by omega,
          hinz, reduceIte]
  . unfold proto_checked_proto_encode_zigzag64 aGuard aRet61 aLt aGe aTruth aBool
    simp only [(aIn61_int_iff x).2 (by omega), (aIn61_int_iff (-1)).2 (by omega)]
    have hm1 := (aIn61_int_iff (-1)).2 (by omega)
    rcases hi.2.2 with hlo | hhi
    . simp only [hlo, decide_true, reduceIte, hm1]
    . simp only [show Not (x < -576460752303423488) by omega, hhi, decide_false, decide_true,
        Bool.false_eq_true, reduceIte, hm1]

/-- Full 64-bit `(hi, lo)` 32-bit unsigned limb ZigZag64 bijection covering all `2^64` signed 64-bit integers
    (matches `ProtoZigZagSpec` on two's-complement `sint64` with zero 61-bit overflow). -/
theorem proto_zigzag64_limbs_bijection (hi lo zhi zlo : Int) :
    ((0 <= hi /\ hi <= 4294967295 /\ 0 <= lo /\ lo <= 4294967295) ->
      let ehi := proto_checked_proto_encode_zigzag64_hi_typed hi lo
      let elo := proto_checked_proto_encode_zigzag64_lo_typed hi lo
      let s64 := if hi < 2147483648 then hi * 4294967296 + lo else hi * 4294967296 + lo - 18446744073709551616
      0 <= ehi /\ ehi <= 4294967295 /\ 0 <= elo /\ elo <= 4294967295 /\ ehi * 4294967296 + elo = ProtoZigZagSpec s64 /\
      proto_checked_proto_decode_zigzag64_hi_typed ehi elo = hi /\
      proto_checked_proto_decode_zigzag64_lo_typed ehi elo = lo) /\
    ((0 <= zhi /\ zhi <= 4294967295 /\ 0 <= zlo /\ zlo <= 4294967295) ->
      let dhi := proto_checked_proto_decode_zigzag64_hi_typed zhi zlo
      let dlo := proto_checked_proto_decode_zigzag64_lo_typed zhi zlo
      0 <= dhi /\ dhi <= 4294967295 /\ 0 <= dlo /\ dlo <= 4294967295 /\
      proto_checked_proto_encode_zigzag64_hi_typed dhi dlo = zhi /\
      proto_checked_proto_encode_zigzag64_lo_typed dhi dlo = zlo) := by
  unfold proto_checked_proto_encode_zigzag64_hi_typed proto_checked_proto_encode_zigzag64_lo_typed
    proto_checked_proto_decode_zigzag64_hi_typed proto_checked_proto_decode_zigzag64_lo_typed ProtoZigZagSpec
  have f31 := fun v => alien_fmod_pos_eq v 2147483648 (by omega)
  have d31 := fun v => alien_fdiv_pos_eq v 2147483648 (by omega)
  have f2 := fun v => alien_fmod_pos_eq v 2 (by omega); have d2 := fun v => alien_fdiv_pos_eq v 2 (by omega)
  have hf : forall a b : Int, 0 <= a -> a <= 4294967295 -> 0 <= b -> b <= 4294967295 ->
      ((((decide (a < 0)) || (decide (a > 4294967295))) || (decide (b < 0))) || (decide (b > 4294967295))) = false := by
    intro a b h1 h2 h3 h4; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  refine .intro (fun h => ?_) (fun h => ?_) <;> dsimp only
  . simp only [hf hi lo (by omega) (by omega) (by omega) (by omega), Bool.false_eq_true, reduceDIte, f31, d31]
    by_cases hneg : hi >= 2147483648
    . simp only [hneg, show Not (hi < 2147483648) by omega, reduceIte, reduceDIte,
        hf (4294967295 - (hi % 2147483648 * 2 + lo / 2147483648)) (4294967295 - lo % 2147483648 * 2)
          (by omega) (by omega) (by omega) (by omega), Bool.false_eq_true, d2, f2,
        show (4294967295 - lo % 2147483648 * 2) % 2 = 1 by omega,
        show Not (hi * 4294967296 + lo - 18446744073709551616 >= 0) by omega]; omega
    . simp only [hneg, show hi < 2147483648 by omega, reduceIte, reduceDIte,
        hf (hi % 2147483648 * 2 + lo / 2147483648) (lo % 2147483648 * 2) (by omega) (by omega) (by omega) (by omega),
        Bool.false_eq_true, d2, f2, show Not (lo % 2147483648 * 2 % 2 = 1) by omega,
        show hi * 4294967296 + lo >= 0 by omega]; omega
  . simp only [hf zhi zlo (by omega) (by omega) (by omega) (by omega), Bool.false_eq_true, reduceDIte, d2, f2]
    by_cases hodd : zlo % 2 = 1
    . simp only [hodd, reduceDIte, hf (4294967295 - zhi / 2) (4294967295 - (zlo / 2 + zhi % 2 * 2147483648))
        (by omega) (by omega) (by omega) (by omega), Bool.false_eq_true, f31, d31,
        show 4294967295 - zhi / 2 >= 2147483648 by omega]; omega
    . simp only [hodd, reduceDIte, hf (zhi / 2) (zlo / 2 + zhi % 2 * 2147483648)
        (by omega) (by omega) (by omega) (by omega), Bool.false_eq_true, f31, d31,
        show Not (zhi / 2 >= 2147483648) by omega]; omega

private theorem pow128_pos (k : Nat) : 0 < (128 : Int) ^ k := by
  induction k with
  | zero => decide
  | succ k ih => rw [Int.pow_succ]; omega

private theorem write_varint64_props (k : Nat) :
    forall (out : List Int) (wp hi lo rem : Int) (hrem : 0 <= rem), rem = (k : Int) ->
      aU8VecLenTyped (proto_checked_write_varint64_loop_typed out wp hi lo rem hrem) = aU8VecLenTyped out /\
      (forall j, 0 <= j -> (j < wp \/ wp + rem <= j) ->
        aU8VecRefTyped (proto_checked_write_varint64_loop_typed out wp hi lo rem hrem) j = aU8VecRefTyped out j) := by
  induction k with
  | zero =>
    intro out wp hi lo rem hrem hk
    rw [proto_checked_write_varint64_loop_typed, dite_eq_left (show rem <= 0 by omega)]
    exact .intro rfl (fun _ _ _ => rfl)
  | succ k ih =>
    intro out wp hi lo rem hrem hk
    rw [proto_checked_write_varint64_loop_typed, dite_eq_right (show Not (rem <= 0) by omega)]; dsimp only
    let b := if _h : rem = 1 then lo.fmod 128 else lo.fmod 128 + 128
    have h := ih (proto_checked_put_u8_typed out wp b) (wp + 1) (hi.fdiv 128)
      (lo.fdiv 128 + hi.fmod 128 * 33554432) (rem - 1) (by omega) (by omega)
    refine .intro (by rw [h.1, put_u8_len]) (fun j hj ho => ?_)
    rw [h.2 j hj (by omega)]; unfold proto_checked_put_u8_typed; split
    . rename_i hc; simp only [Bool.and_eq_true, decide_eq_true_eq] at hc
      exact alien_u8Ref_set_ne out wp j b (by omega) hj (by omega)
    . rfl

private theorem varint_limbs_step (hi lo : Int) (hh0 : 0 <= hi) (hl0 : 0 <= lo) (hl1 : lo <= 4294967295) :
    let nlo := lo / 128 + hi % 128 * 33554432
    let nhi := hi / 128
    0 <= nhi /\ 0 <= nlo /\ nlo <= 4294967295 /\ (nhi * 4294967296 + nlo) * 128 + lo % 128 = hi * 4294967296 + lo := by
  dsimp only; omega

private theorem add_lo_hi_val (hi lo step d : Int) (hs0 : 0 <= step) (hs9 : step <= 9) (hd0 : 0 <= d) (hd1 : d <= 127) :
    (proto_checked_varint_add_hi_typed hi step d) * 4294967296 + (proto_checked_varint_add_lo_typed lo step d) =
      hi * 4294967296 + lo + d * (128 : Int) ^ step.toNat := by
  unfold proto_checked_varint_add_hi_typed proto_checked_varint_add_lo_typed
  rcases (show step = 0 \/ step = 1 \/ step = 2 \/ step = 3 \/ step = 4 \/ step = 5 \/ step = 6 \/ step = 7 \/ step =
      8 \/
    step = 9 by omega) with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
  (simp [alien_fdiv_pos_eq _ 16 (by omega), alien_fmod_pos_eq _ 16 (by omega)]; omega)

private theorem add_lo_hi_bounds (hi lo step d : Int) (hs0 : 0 <= step) (hs9 : step <= 9)
    (hd0 : 0 <= d) (hd1 : d <= 127) (hd9 : step = 9 -> d <= 1) (hh0 : 0 <= hi) (hl0 : 0 <= lo) (hl1 : lo <= 4294967295)
    (hval : hi * 4294967296 + lo < (128 : Int) ^ step.toNat) :
    0 <= proto_checked_varint_add_hi_typed hi step d /\ proto_checked_varint_add_hi_typed hi step d <= 4294967295 /\
    0 <= proto_checked_varint_add_lo_typed lo step d /\ proto_checked_varint_add_lo_typed lo step d <= 4294967295 := by
  unfold proto_checked_varint_add_hi_typed proto_checked_varint_add_lo_typed
  rcases (show step = 0 \/ step = 1 \/ step = 2 \/ step = 3 \/ step = 4 \/ step = 5 \/ step = 6 \/ step = 7 \/ step =
      8 \/
    step = 9 by omega) with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
  simp [alien_fdiv_pos_eq _ 16 (by omega), alien_fmod_pos_eq _ 16 (by omega)] at hval hd9 |- <;> omega

private theorem pow128_step (s : Int) (hs0 : 0 <= s) : (128 : Int) ^ (s + 1).toNat = (128 : Int) ^ s.toNat * 128 := by
  rw [show (s + 1).toNat = s.toNat + 1 by omega]; exact Int.pow_succ 128 s.toNat

/-! ## Section 2: 64-Bit Varint Canonical Round-Trip, Skip Equivalence & Soundness -/

theorem proto_write_read_varint64_loop (k : Nat) :
    forall (out : List Int) (wp endp step hi lo ahi alo : Int) (sc : Bool)
      (hk1 : 1 <= k) (hs0 : 0 <= step) (hsk : step + (k : Int) <= 10),
      0 <= hi -> hi <= 4294967295 -> 0 <= lo -> lo <= 4294967295 ->
      0 <= ahi -> 0 <= alo -> alo <= 4294967295 -> ahi * 4294967296 + alo < (128 : Int) ^ step.toNat ->
      (k = 1 -> (hi = 0 /\ lo < 128) /\ (step = 9 -> lo <= 1) /\ (step > 0 -> lo > 0)) ->
      (k >= 2 -> hi * 4294967296 + lo < (128 : Int) ^ k /\
               (step + (k : Int) = 10 -> hi * 4294967296 + lo < 2 * (128 : Int) ^ (k - 1)) /\
               (128 : Int) ^ (k - 1) <= hi * 4294967296 + lo) ->
      0 <= wp -> wp + (k : Int) <= endp -> endp <= aU8VecLenTyped out ->
      let buf := proto_checked_write_varint64_loop_typed out wp hi lo (k : Int) (by omega)
      let res := proto_checked_scan_varint_loop_typed buf wp endp step ahi alo sc (by omega)
      match res with
      | ProtoCheckedProtovarintres.proto_checked_protovarintres rhi rlo rnext =>
        rnext = wp + (k : Int) /\ 0 <= rhi /\ rhi <= 4294967295 /\ 0 <= rlo /\ rlo <= 4294967295 /\
        rhi * 4294967296 + rlo = (ahi * 4294967296 + alo) + (hi * 4294967296 + lo) * (128 : Int) ^ step.toNat := by
  induction k with
  | zero => intro _ _ _ _ _ _ _ _ _ hk; omega
  | succ k ih =>
    intro out wp endp step hi lo ahi alo sc hk1 hs0 hsk hh0 hh1 hl0 hl1 ha0 hb0 hb1 hab hbase hrec hwp hfit hend
    have hstep9 : step <= 9 := by omega
    rw [proto_checked_write_varint64_loop_typed]
    simp only [show Not (((k + 1 : Nat) : Int) <= 0) by omega, alien_fmod_pos_eq _ 128 (by omega),
      alien_fdiv_pos_eq _ 128 (by omega), reduceDIte]
    cases k with
    | zero =>
      have hb := hbase rfl; have hhi0 := hb.1.1; have hlo128 := hb.1.2; subst hhi0
      have hbuf : proto_checked_write_varint64_loop_typed (proto_checked_put_u8_typed out wp
          (if _h : ((0 + 1 : Nat) : Int) = 1 then lo % 128 else lo % 128 + 128)) (wp + 1) (0 / 128)
          (lo / 128 + 0 % 128 * 33554432) (((0 + 1 : Nat) : Int) - 1) (by omega) = aU8VecSetTyped out wp lo := by
        rw [dite_eq_left (by decide), Int.emod_eq_of_lt hl0 hlo128, put_u8_eq out wp lo hwp (by omega) hl0 (by omega),
          proto_checked_write_varint64_loop_typed, dite_eq_left (by decide)]
      rw [hbuf, proto_checked_scan_varint_loop_typed,
        dite_eq_right (by rw [alien_u8Len_set]; simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
        alien_u8Ref_set_same out wp lo hwp (by omega) hl0 (by omega)]
      have hval := add_lo_hi_val ahi alo step lo hs0 hstep9 hl0 (by omega)
      have hbnd := add_lo_hi_bounds ahi alo step lo hs0 hstep9 hl0 (by omega) hb.2.1 ha0 hb0 hb1 hab
      by_cases hs9 : step = 9
      . subst hs9; have h1 := hb.2.1 rfl; have hp := hb.2.2 (by omega)
        rw [dite_eq_left (show (9 : Int) >= 9 by omega), dite_eq_right (show Not (lo >= 128) by omega),
          dite_eq_right (show Not (lo > 1) by omega),
          dite_eq_right (by cases sc <;> simp [show Not (lo = 0) by omega])]
        have hlo_eq : proto_checked_varint_add_lo_typed alo 9 lo = alo := by
          unfold proto_checked_varint_add_lo_typed; simp
        rw [hlo_eq] at hval hbnd
        dsimp only; rw [Int.zero_mul, Int.zero_add]
        exact .intro (by omega) (.intro hbnd.1 (.intro hbnd.2.1 (.intro hbnd.2.2.1 (.intro hbnd.2.2.2 (by omega)))))
      . have hcan : (sc && decide (step > 0) && decide (lo = 0)) = false := by
          cases sc; rfl; by_cases hsp : step > 0
          . have := hb.2.2 hsp; simp [show Not (lo = 0) by omega]
          . simp [hsp]
        rw [dite_eq_right (show Not (step >= 9) by omega), dite_eq_left hlo128, dite_eq_right (by rw [hcan]; decide)]
        dsimp only; rw [Int.zero_mul, Int.zero_add]
        exact .intro (by omega) (.intro hbnd.1 (.intro hbnd.2.1 (.intro hbnd.2.2.1 (.intro hbnd.2.2.2 (by omega)))))
    | succ k' =>
      have hr := hrec (by omega); have hlt := hr.1; have h10 := hr.2.1; have hge := hr.2.2
      have hls := varint_limbs_step hi lo hh0 hl0 hl1
      let d := lo % 128
      let nlo := lo / 128 + hi % 128 * 33554432
      let nhi := hi / 128
      simp only [show Not (((k' + 1 + 1 : Nat) : Int) = 1) by omega, reduceDIte]
      rw [put_u8_eq out wp (d + 128) hwp (by omega) (by omega) (by omega)]
      let out1 := aU8VecSetTyped out wp (d + 128)
      have heq_buf : proto_checked_write_varint64_loop_typed out1 (wp + 1) nhi nlo (((k' + 1 + 1 : Nat) : Int) - 1)
          (by omega) = proto_checked_write_varint64_loop_typed out1 (wp + 1) nhi nlo ((k' + 1 : Nat) :
              Int) (by omega) := by
        congr 1 <;> omega
      have hpr := write_varint64_props (k' + 1) out1 (wp + 1) nhi nlo ((k' + 1 : Nat) : Int) (by omega) rfl
      rw [heq_buf, proto_checked_scan_varint_loop_typed,
        dite_eq_right (by rw [hpr.1, alien_u8Len_set]; simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
        hpr.2 wp hwp (Or.inl (by omega))]
      dsimp only [out1]
      rw [alien_u8Ref_set_same out wp (d + 128) hwp (by omega) (by omega) (by omega),
        dite_eq_right (show Not (step >= 9) by omega), dite_eq_right (show Not (d + 128 < 128) by omega)]
      simp only [show d + 128 - 128 = d by omega]
      have hval := add_lo_hi_val ahi alo step d hs0 hstep9 (by omega) (by omega)
      have hbnd := add_lo_hi_bounds ahi alo step d hs0 hstep9 (by omega) (by omega) (fun h => by omega) ha0 hb0 hb1 hab
      have hpow_next := pow128_step step hs0
      have hd_le : d * (128 : Int) ^ step.toNat <= 127 * (128 : Int) ^ step.toNat :=
        Int.mul_le_mul_of_nonneg_right (by omega) (by have := pow128_pos step.toNat; omega)
      have hab' : (proto_checked_varint_add_hi_typed ahi step d) * 4294967296 +
          (proto_checked_varint_add_lo_typed alo step d) < (128 : Int) ^ (step + 1).toNat := by
        rw [hval, hpow_next]; omega
      have hstep_eq := hls.2.2.2
      have hp1 : (128 : Int) ^ (k' + 1) = (128 : Int) ^ k' * 128 := Int.pow_succ 128 k'
      have hsub_lt : nhi * 4294967296 + nlo < (128 : Int) ^ (k' + 1) := by
        rw [show (128 : Int) ^ (k' + 1 + 1) = (128 : Int) ^ (k' + 1) * 128 from Int.pow_succ 128 (k' + 1)] at hlt; omega
      have hsub_ge : (128 : Int) ^ k' <= nhi * 4294967296 + nlo := by
        rw [show k' + 1 + 1 - 1 = k' + 1 by omega, hp1] at hge; omega
      have hsub_10 : step + 1 + ((k' + 1 : Nat) : Int) = 10 -> nhi * 4294967296 + nlo < 2 * (128 : Int) ^ k' := by
        intro h10'; have hprev := h10 (by omega); rw [show k' + 1 + 1 - 1 = k' + 1 by omega, hp1] at hprev; omega
      have hih := ih out1 (wp + 1) endp (step + 1) nhi nlo (proto_checked_varint_add_hi_typed ahi step d)
        (proto_checked_varint_add_lo_typed alo step d) sc (by omega) (by omega) (by omega) hls.1 (by omega) hls.2.1
        hls.2.2.1 hbnd.1 hbnd.2.2.1 hbnd.2.2.2 hab'
        (fun hk1' => by
          have hk0 : k' = 0 := by omega
          subst hk0; rw [show (128 : Int) ^ (0 + 1) = 128 by decide] at hsub_lt
          rw [show (128 : Int) ^ 0 = 1 by decide] at hsub_ge hsub_10
          exact .intro (.intro (by omega) (by omega)) (.intro (fun h9 => by have := hsub_10 (by omega); omega)
            (fun _ => by omega)))
        (fun hk2' => .intro hsub_lt (.intro (fun h10' => by rw [show k' + 1 - 1 = k' by omega]; exact hsub_10 h10')
          (by rw [show k' + 1 - 1 = k' by omega]; exact hsub_ge)))
        (by omega) (by omega) (by dsimp only [out1]; rw [alien_u8Len_set]; omega)
      dsimp only at hih |-
      match hm : proto_checked_scan_varint_loop_typed
          (proto_checked_write_varint64_loop_typed out1 (wp + 1) nhi nlo ((k' + 1 : Nat) : Int) (by omega))
          (wp + 1) endp (step + 1) (proto_checked_varint_add_hi_typed ahi step d)
          (proto_checked_varint_add_lo_typed alo step d) sc (by omega) with
      | ProtoCheckedProtovarintres.proto_checked_protovarintres rhi rlo rnext =>
        rw [hm] at hih; dsimp only at hih |-
        refine .intro (by omega) (.intro hih.2.1 (.intro hih.2.2.1 (.intro hih.2.2.2.1 (.intro hih.2.2.2.2.1 ?_))))
        rw [hih.2.2.2.2.2, hval, hpow_next]
        have hmul : (nhi * 4294967296 + nlo) * ((128 : Int) ^ step.toNat * 128) =
            ((nhi * 4294967296 + nlo) * 128) * (128 : Int) ^ step.toNat := by
          rw [Int.mul_comm ((128 : Int) ^ step.toNat) 128, <- Int.mul_assoc]
        rw [hmul, Int.add_assoc, <- Int.add_mul, Int.add_comm d, hstep_eq]

theorem proto_encode_decode_varint64_roundtrip (out : List Int) (wp endp hi lo : Int) (sc : Bool)
    (hh0 : 0 <= hi) (hh1 : hi <= 4294967295) (hl0 : 0 <= lo) (hl1 : lo <= 4294967295)
    (hwp : 0 <= wp) (hfit : wp + proto_checked_proto_varint_size_typed hi lo <= endp)
    (hend : endp <= aU8VecLenTyped out) :
    let buf := proto_checked_proto_encode_varint64_typed out wp hi lo
    let sz := proto_checked_proto_varint_size_typed hi lo
    aU8VecLenTyped buf = aU8VecLenTyped out /\ proto_checked_proto_scan_varint_typed buf wp endp sc =
      ProtoCheckedProtovarintres.proto_checked_protovarintres hi lo (wp + sz) /\
    (forall j, 0 <= j -> (j < wp \/ wp + sz <= j) -> aU8VecRefTyped buf j = aU8VecRefTyped out j) := by
  have hsz := (proto_varint_size_bounds hi lo).1 (.intro hh0 (.intro hh1 (.intro hl0 hl1)))
  let sz := proto_checked_proto_varint_size_typed hi lo
  have hsz1 : 1 <= sz := hsz.1
  have hsz10 : sz <= 10 := hsz.2.1
  have hspec := hsz.2.2; unfold ProtoVarintSizeSpec at hspec
  have henc : proto_checked_proto_encode_varint64_typed out wp hi lo =
      proto_checked_write_varint64_loop_typed out wp hi lo (sz.toNat : Int) (by omega) := by
    unfold proto_checked_proto_encode_varint64_typed
    rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]; congr 1; omega
  have hpr := write_varint64_props sz.toNat out wp hi lo (sz.toNat : Int) (by omega) rfl
  have hloop := proto_write_read_varint64_loop sz.toNat out wp endp 0 hi lo 0 0 sc
    (by omega) (by omega) (by omega) hh0 hh1 hl0 hl1 (by omega) (by omega) (by omega)
    (by simp only [show (0 : Int).toNat = 0 by decide]; decide)
    (fun hk1 => .intro (.intro (by omega) (by omega)) (.intro (fun h9 => by omega) (fun h0 => by omega)))
    (fun hk2 => by
      have e : forall i : Nat, i <= 10 -> (128 : Int) ^ i = [1, 128, 16384, 2097152, 268435456, 34359738368,
          4398046511104, 562949953421312, 72057594037927936, 9223372036854775808,
          1180591620717411303424].getD i 0 := by decide
      rw [e _ (by omega), e _ (by omega)]
      rcases (show sz.toNat = 2 \/ sz.toNat = 3 \/ sz.toNat = 4 \/ sz.toNat = 5 \/ sz.toNat = 6 \/ sz.toNat = 7 \/
        sz.toNat = 8 \/ sz.toNat = 9 \/ sz.toNat = 10 by omega) with h | h | h | h | h | h | h | h | h <;>
      (rw [h]; simp only [List.getD_cons_succ, List.getD_cons_zero, Nat.add_one_sub_one]
       exact .intro (by omega) (.intro (fun _ => by omega) (by omega))))
    hwp (by omega) hend
  dsimp only; rw [henc]
  refine .intro hpr.1 (.intro ?_ (fun j hj ho => hpr.2 j hj (by omega)))
  unfold proto_checked_proto_scan_varint_typed
  rw [dite_eq_right (by rw [hpr.1]; simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
    dite_eq_right (show Not (wp = endp) by omega)]
  dsimp only at hloop
  match hm : proto_checked_scan_varint_loop_typed
      (proto_checked_write_varint64_loop_typed out wp hi lo (sz.toNat : Int)
          (by omega)) wp endp 0 0 0 sc (by omega) with
  | ProtoCheckedProtovarintres.proto_checked_protovarintres rhi rlo rnext =>
    rw [hm] at hloop; dsimp only at hloop
    rw [show (128 : Int) ^ (0 : Int).toNat = 1 by decide] at hloop
    rw [show rhi = hi by omega, show rlo = lo by omega, show rnext = wp + sz by omega]

theorem proto_scan_varint_skip_loop_equiv (k : Nat) :
    forall (buf : List Int) (pos endp step hi lo : Int) (sc : Bool) (hs : 0 <= step /\ step <= 9),
      9 - step = (k : Int) -> match proto_checked_scan_varint_loop_typed buf pos endp step hi lo sc hs with
      | ProtoCheckedProtovarintres.proto_checked_protovarintres _ _ next =>
        proto_checked_scan_varint_skip_loop_typed buf pos endp step sc hs = next := by
  induction k with
  | zero =>
    intro buf pos endp step hi lo sc hs hk
    rw [proto_checked_scan_varint_loop_typed, proto_checked_scan_varint_skip_loop_typed]
    by_cases hoob : (((decide (pos < 0)) || (decide (pos >= endp))) || (decide (pos >= aU8VecLenTyped buf))) = true
    . rw [dite_eq_left hoob, dite_eq_left hoob]
    rw [dite_eq_right hoob, dite_eq_right hoob, dite_eq_left (show step >= 9 by omega),
      dite_eq_left (show step >= 9 by omega)]
    by_cases h128 : aU8VecRefTyped buf pos >= 128
    . rw [dite_eq_left h128, dite_eq_left h128]
    rw [dite_eq_right h128, dite_eq_right h128]
    by_cases hgt1 : aU8VecRefTyped buf pos > 1
    . rw [dite_eq_left hgt1, dite_eq_left hgt1]
    rw [dite_eq_right hgt1, dite_eq_right hgt1]
    by_cases hc : (sc && decide (aU8VecRefTyped buf pos = 0)) = true
    . rw [dite_eq_left hc, dite_eq_left hc]
    . rw [dite_eq_right hc, dite_eq_right hc]
  | succ k ih =>
    intro buf pos endp step hi lo sc hs hk
    rw [proto_checked_scan_varint_loop_typed, proto_checked_scan_varint_skip_loop_typed]
    by_cases hoob : (((decide (pos < 0)) || (decide (pos >= endp))) || (decide (pos >= aU8VecLenTyped buf))) = true
    . rw [dite_eq_left hoob, dite_eq_left hoob]
    rw [dite_eq_right hoob, dite_eq_right hoob, dite_eq_right (show Not (step >= 9) by omega),
      dite_eq_right (show Not (step >= 9) by omega)]
    by_cases hb : aU8VecRefTyped buf pos < 128
    . rw [dite_eq_left hb, dite_eq_left hb]
      by_cases hc : ((sc && decide (step > 0)) && decide (aU8VecRefTyped buf pos = 0)) = true
      . rw [dite_eq_left hc, dite_eq_left hc]
      . rw [dite_eq_right hc, dite_eq_right hc]
    . rw [dite_eq_right hb, dite_eq_right hb]; exact ih buf (pos + 1) endp (step + 1) _ _ sc (by omega) (by omega)

theorem proto_scan_varint_skip_equiv (buf : List Int) (pos endp : Int) (sc : Bool) :
    match proto_checked_proto_scan_varint_typed buf pos endp sc with
    | ProtoCheckedProtovarintres.proto_checked_protovarintres _ _ next =>
      proto_checked_proto_scan_varint_skip_typed buf pos endp sc = next := by
  unfold proto_checked_proto_scan_varint_typed proto_checked_proto_scan_varint_skip_typed
  by_cases h1 : ((((decide (pos < 0)) || (decide (endp < 0))) || (decide (endp > aU8VecLenTyped buf))) ||
    (decide (pos > endp))) = true
  . rw [dite_eq_left h1, dite_eq_left h1]
  rw [dite_eq_right h1, dite_eq_right h1]
  by_cases h2 : pos = endp
  . rw [dite_eq_left h2, dite_eq_left h2]
  rw [dite_eq_right h2, dite_eq_right h2]
  exact proto_scan_varint_skip_loop_equiv 9 buf pos endp 0 0 0 sc (by omega) (by omega)

private theorem scan_varint_loop_sound (k : Nat) :
    forall (buf : List Int) (pos endp step hi lo : Int) (sc : Bool) (hs : 0 <= step /\ step <= 9),
      9 - step = (k : Int) -> 0 <= hi -> 0 <= lo -> lo <= 4294967295 -> hi * 4294967296 + lo < (128 :
          Int) ^ step.toNat ->
      match proto_checked_scan_varint_loop_typed buf pos endp step hi lo sc hs with
      | ProtoCheckedProtovarintres.proto_checked_protovarintres rhi rlo rnext =>
        (rnext >= 0 -> 0 <= pos /\ pos < rnext /\ rnext <= endp /\ rnext - pos <= 10 - step /\
          0 <= rhi /\ rhi <= 4294967295 /\ 0 <= rlo /\ rlo <= 4294967295) /\
        (0 <= pos /\ pos < endp /\ endp <= aU8VecLenTyped buf /\ step = 9 ->
          (aU8VecRefTyped buf pos >= 128 -> rnext = -3) /\
          (aU8VecRefTyped buf pos < 128 /\ aU8VecRefTyped buf pos > 1 -> rnext = -4) /\
          (sc = true /\ aU8VecRefTyped buf pos = 0 -> rnext = -10)) := by
  induction k with
  | zero =>
    intro buf pos endp step hi lo sc hs hk hh0 hl0 hl1 hab
    have hs9 : step = 9 := by omega
    rw [proto_checked_scan_varint_loop_typed]
    by_cases hoob : (((decide (pos < 0)) || (decide (pos >= endp))) || (decide (pos >= aU8VecLenTyped buf))) = true
    . rw [dite_eq_left hoob]; simp only [Bool.or_eq_true, decide_eq_true_eq] at hoob
      exact .intro (fun h => by omega) (fun hib => by omega)
    rw [dite_eq_right hoob, dite_eq_left (show step >= 9 by omega)]
    simp only [Bool.or_eq_true, decide_eq_true_eq] at hoob
    have hb := alien_u8Ref_bounds buf pos
    by_cases h128 : aU8VecRefTyped buf pos >= 128
    . rw [dite_eq_left h128]; exact .intro (fun h => by omega) (fun _ => .intro (fun _ => rfl)
        (.intro (fun h => by omega) (fun h => by omega)))
    rw [dite_eq_right h128]
    by_cases hgt1 : aU8VecRefTyped buf pos > 1
    . rw [dite_eq_left hgt1]; exact .intro (fun h => by omega) (fun _ => .intro (fun h => by omega)
        (.intro (fun _ => rfl) (fun h => by omega)))
    rw [dite_eq_right hgt1]
    by_cases hcan : (sc && decide (aU8VecRefTyped buf pos = 0)) = true
    . rw [dite_eq_left hcan]; exact .intro (fun h => by omega) (fun _ => .intro (fun h => by omega)
        (.intro (fun h => by omega) (fun _ => rfl)))
    rw [dite_eq_right hcan]
    have hbnd := add_lo_hi_bounds hi lo 9 (aU8VecRefTyped buf pos) (by omega) (by omega) hb.1 (by omega)
      (fun _ => by omega) hh0 hl0 hl1 (by rw [<- hs9]; exact hab)
    rw [show proto_checked_varint_add_lo_typed lo 9 (aU8VecRefTyped buf pos) = lo by
      unfold proto_checked_varint_add_lo_typed; simp] at hbnd
    refine .intro (fun _ => .intro (by omega) (.intro (by omega) (.intro (by omega) (.intro (by omega)
      (.intro hbnd.1 (.intro hbnd.2.1 (.intro hbnd.2.2.1 hbnd.2.2.2))))))) (fun _ => .intro (fun h => by omega)
      (.intro (fun h => by omega) (fun hz => ?_)))
    exfalso; apply hcan; simp only [hz.1, hz.2, decide_true, Bool.and_self]
  | succ k ih =>
    intro buf pos endp step hi lo sc hs hk hh0 hl0 hl1 hab
    rw [proto_checked_scan_varint_loop_typed]
    by_cases hoob : (((decide (pos < 0)) || (decide (pos >= endp))) || (decide (pos >= aU8VecLenTyped buf))) = true
    . rw [dite_eq_left hoob]; exact .intro (fun h => by omega) (fun h => by omega)
    rw [dite_eq_right hoob, dite_eq_right (show Not (step >= 9) by omega)]
    simp only [Bool.or_eq_true, decide_eq_true_eq] at hoob
    have hb := alien_u8Ref_bounds buf pos
    by_cases h128 : aU8VecRefTyped buf pos < 128
    . rw [dite_eq_left h128]
      by_cases hcan : ((sc && decide (step > 0)) && decide (aU8VecRefTyped buf pos = 0)) = true
      . rw [dite_eq_left hcan]; exact .intro (fun h => by omega) (fun h => by omega)
      rw [dite_eq_right hcan]
      have hbnd := add_lo_hi_bounds hi lo step (aU8VecRefTyped buf pos) hs.1 hs.2 hb.1 (by omega) (fun h => by omega)
        hh0 hl0 hl1 hab
      exact .intro (fun _ => .intro (by omega) (.intro (by omega) (.intro (by omega) (.intro (by omega)
        (.intro hbnd.1 (.intro hbnd.2.1 (.intro hbnd.2.2.1 hbnd.2.2.2))))))) (fun h => by omega)
    rw [dite_eq_right h128]
    let d := aU8VecRefTyped buf pos - 128
    have hval := add_lo_hi_val hi lo step d hs.1 hs.2 (by omega) (by omega)
    have hbnd := add_lo_hi_bounds hi lo step d hs.1 hs.2 (by omega) (by omega) (fun h => by omega) hh0 hl0 hl1 hab
    have hpow_next := pow128_step step hs.1
    have hd_le : d * (128 : Int) ^ step.toNat <= 127 * (128 : Int) ^ step.toNat :=
      Int.mul_le_mul_of_nonneg_right (by omega) (by have := pow128_pos step.toNat; omega)
    have hab' : (proto_checked_varint_add_hi_typed hi step d) * 4294967296 +
        (proto_checked_varint_add_lo_typed lo step d) < (128 : Int) ^ (step + 1).toNat := by rw [hval, hpow_next]; omega
    have hih := ih buf (pos + 1) endp (step + 1) (proto_checked_varint_add_hi_typed hi step d)
      (proto_checked_varint_add_lo_typed lo step d) sc (by omega) (by omega) hbnd.1 hbnd.2.2.1 hbnd.2.2.2 hab'
    match hm : proto_checked_scan_varint_loop_typed buf (pos + 1) endp (step + 1)
        (proto_checked_varint_add_hi_typed hi step d) (proto_checked_varint_add_lo_typed lo step d) sc (by omega) with
    | ProtoCheckedProtovarintres.proto_checked_protovarintres rhi rlo rnext =>
      rw [hm] at hih
      exact .intro (fun hr => let h := hih.1 hr; .intro (by omega) (.intro (by omega) (.intro h.2.2.1 (.intro (by omega)
        h.2.2.2.2)))) (fun h => by omega)

theorem proto_scan_varint_sound (buf : List Int) (pos endp : Int) (sc : Bool) :
    match proto_checked_proto_scan_varint_typed buf pos endp sc with
    | ProtoCheckedProtovarintres.proto_checked_protovarintres hi lo next =>
      (0 <= pos /\ pos = endp /\ endp <= aU8VecLenTyped buf -> next = -2) /\
      (0 <= pos /\ pos + 1 < endp /\ endp <= aU8VecLenTyped buf /\ sc = true /\
        aU8VecRefTyped buf pos >= 128 /\ aU8VecRefTyped buf (pos + 1) = 0 -> next = -10) /\
      (0 <= pos /\ pos + 9 < endp /\ endp <= aU8VecLenTyped buf /\
        (forall j, 0 <= j -> j < 9 -> aU8VecRefTyped buf (pos + j) >= 128) ->
        (aU8VecRefTyped buf (pos + 9) >= 128 -> next = -3) /\
        (aU8VecRefTyped buf (pos + 9) < 128 /\ aU8VecRefTyped buf (pos + 9) > 1 -> next = -4)) /\ (next >= 0 ->
        0 <= pos /\ pos < next /\ next <= endp /\ next - pos <= 10 /\
        0 <= hi /\ hi <= 4294967295 /\ 0 <= lo /\ lo <= 4294967295) := by
  unfold proto_checked_proto_scan_varint_typed
  by_cases h1 : ((((decide (pos < 0)) || (decide (endp < 0))) || (decide (endp > aU8VecLenTyped buf))) ||
    (decide (pos > endp))) = true
  . rw [dite_eq_left h1]; simp only [Bool.or_eq_true, decide_eq_true_eq] at h1
    exact .intro (fun h => by omega) (.intro (fun h => by omega) (.intro (fun h => by omega) (fun h => by omega)))
  rw [dite_eq_right h1]; simp only [Bool.or_eq_true, decide_eq_true_eq] at h1
  by_cases h2 : pos = endp
  . rw [dite_eq_left h2]
    exact .intro (fun _ => rfl) (.intro (fun h => by omega) (.intro (fun h => by omega) (fun h => by omega)))
  rw [dite_eq_right h2]
  have hs0 := scan_varint_loop_sound 9 buf pos endp 0 0 0 sc (by omega) (by omega) (by omega) (by omega) (by omega)
    (by simp only [show (0 : Int).toNat = 0 by decide]; decide)
  have hstep : forall (p p1 s s1 ahi alo : Int) (hs : 0 <= s /\ s <= 8) (hp1 : p1 = p + 1) (hs1 : s1 = s + 1),
      0 <= p -> p < endp -> aU8VecRefTyped buf p >= 128 ->
      proto_checked_scan_varint_loop_typed buf p endp s ahi alo sc (by omega) =
      proto_checked_scan_varint_loop_typed buf p1 endp s1
        (proto_checked_varint_add_hi_typed ahi s (aU8VecRefTyped buf p - 128))
        (proto_checked_varint_add_lo_typed alo s (aU8VecRefTyped buf p - 128)) sc (by omega) := by
    intro p p1 s s1 ahi alo hs hp1 hs1 hp0 hpe hge; subst hp1; subst hs1
    rw [proto_checked_scan_varint_loop_typed, dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
      dite_eq_right (show Not (s >= 9) by omega), dite_eq_right (show Not (aU8VecRefTyped buf p < 128) by omega)]
  match hm : proto_checked_scan_varint_loop_typed buf pos endp 0 0 0 sc (by omega) with
  | ProtoCheckedProtovarintres.proto_checked_protovarintres rhi rlo rnext =>
    rw [hm] at hs0
    refine .intro (fun h => by omega) (.intro (fun h => ?_) (.intro (fun h => ?_) hs0.1))
    . rw [hstep pos (pos + 1) 0 1 0 0 (by omega) rfl rfl (by omega) (by omega) h.2.2.2.2.1,
        proto_checked_scan_varint_loop_typed, dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
        dite_eq_right (show Not ((1 : Int) >= 9) by omega),
        dite_eq_left (show aU8VecRefTyped buf (pos + 1) < 128 by omega),
        dite_eq_left (by simp only [h.2.2.2.1, h.2.2.2.2.2, decide_true, show (1 : Int) > 0 by omega,
          Bool.and_self])] at hm
      cases hm; rfl
    . have hall := h.2.2.2
      rw [hstep pos (pos + 1) 0 1 0 0 (by omega) rfl rfl (by omega) (by omega)
          (by simpa using hall 0 (by omega) (by omega))]
        at hm
      rw [hstep (pos + 1) (pos + 2) 1 2 _ _ (by omega) (by omega) rfl (by omega) (by omega) (hall 1 (by omega)
          (by omega)),
        hstep (pos + 2) (pos + 3) 2 3 _ _ (by omega) (by omega) rfl (by omega) (by omega) (hall 2 (by omega)
            (by omega)),
        hstep (pos + 3) (pos + 4) 3 4 _ _ (by omega) (by omega) rfl (by omega) (by omega) (hall 3 (by omega)
            (by omega)),
        hstep (pos + 4) (pos + 5) 4 5 _ _ (by omega) (by omega) rfl (by omega) (by omega) (hall 4 (by omega)
            (by omega)),
        hstep (pos + 5) (pos + 6) 5 6 _ _ (by omega) (by omega) rfl (by omega) (by omega) (hall 5 (by omega)
            (by omega)),
        hstep (pos + 6) (pos + 7) 6 7 _ _ (by omega) (by omega) rfl (by omega) (by omega) (hall 6 (by omega)
            (by omega)),
        hstep (pos + 7) (pos + 8) 7 8 _ _ (by omega) (by omega) rfl (by omega) (by omega) (hall 7 (by omega)
            (by omega)),
        hstep (pos + 8) (pos + 9) 8 9 _ _ (by omega) (by omega) rfl (by omega) (by omega) (hall 8 (by omega)
            (by omega)),
        proto_checked_scan_varint_loop_typed, dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
        dite_eq_left (show (9 : Int) >= 9 by omega)] at hm
      refine .intro (fun h128 => ?_) (fun hlt => ?_)
      . rw [dite_eq_left h128] at hm; cases hm; rfl
      . rw [dite_eq_right (show Not (aU8VecRefTyped buf (pos + 9) >= 128) by omega), dite_eq_left hlt.2] at hm
        cases hm; rfl

/-! ## Section 3: Tag Soundness, Tag Round-Trip & Packed Fixed Validators -/

theorem proto_scan_tag_sound (buf : List Int) (pos endp : Int) (sc sr : Bool) :
    match proto_checked_proto_scan_tag_typed buf pos endp sc sr with
    | ProtoCheckedPrototagres.proto_checked_prototagres fld wt next =>
      (next >= 0 -> ProtoFieldSpec fld sr /\ 0 <= wt /\ wt <= 5 /\
        0 <= pos /\ pos < next /\ next <= endp /\ next - pos <= 5) /\
      (match proto_checked_proto_scan_varint_typed buf pos endp sc with
       | ProtoCheckedProtovarintres.proto_checked_protovarintres hi lo q =>
         (q >= 0 /\ (hi > 0 \/ q - pos > 5 \/ lo / 8 = 0 \/ lo / 8 > 536870911) -> next = -5) /\
         (q >= 0 /\ hi = 0 /\ q - pos <= 5 /\ sr = true /\ 19000 <= lo / 8 /\ lo / 8 <= 19999 -> next = -6) /\
         (q >= 0 /\ hi = 0 /\ q - pos <= 5 /\ ProtoFieldSpec (lo / 8) sr /\ (lo % 8 = 6 \/ lo % 8 = 7) -> next =
             -8)) := by
  have hvs := proto_scan_varint_sound buf pos endp sc
  unfold proto_checked_proto_scan_tag_typed
  match hm : proto_checked_proto_scan_varint_typed buf pos endp sc with
  | ProtoCheckedProtovarintres.proto_checked_protovarintres hi lo q =>
    rw [hm] at hvs; dsimp only
    by_cases hq : q < 0
    . rw [dite_eq_left
        hq]; dsimp only; exact .intro (fun h => by omega) (.intro (fun h => by omega) (.intro (fun h => by omega)
        (fun h => by omega)))
    rw [dite_eq_right hq]; have hvb := hvs.2.2.2 (by omega)
    by_cases hovf : ((decide (hi > 0)) || (decide (q - pos > 5))) = true
    . rw [dite_eq_left hovf]; dsimp only; simp only [Bool.or_eq_true, decide_eq_true_eq] at hovf
      exact .intro (fun h => by omega) (.intro (fun _ => rfl) (.intro (fun h => by omega) (fun h => by omega)))
    rw [dite_eq_right hovf]; simp only [Bool.or_eq_true, decide_eq_true_eq] at hovf
    simp only [alien_fdiv_pos_eq _ 8 (by omega), alien_fmod_pos_eq _ 8 (by omega)]
    by_cases hbf : ((decide (lo / 8 < 1)) || (decide (lo / 8 > 536870911))) = true
    . rw [dite_eq_left hbf]; dsimp only; simp only [Bool.or_eq_true, decide_eq_true_eq] at hbf
      exact .intro (fun h => by omega) (.intro (fun _ => rfl) (.intro (fun h => by omega)
        (fun h => by have hfs := h.2.2.2.1; unfold ProtoFieldSpec at hfs; omega)))
    rw [dite_eq_right hbf]; simp only [Bool.or_eq_true, decide_eq_true_eq] at hbf
    by_cases hres : ((sr && decide (lo / 8 >= 19000)) && decide (lo / 8 <= 19999)) = true
    . rw [dite_eq_left hres]; dsimp only; simp only [Bool.and_eq_true, decide_eq_true_eq] at hres
      exact .intro (fun h => by omega) (.intro (fun h => by omega) (.intro (fun _ => rfl)
        (fun h => absurd (.intro hres.1.2 hres.2) (h.2.2.2.1.2.2 hres.1.1))))
    rw [dite_eq_right hres]
    have hnr : sr = true -> Not (19000 <= lo / 8 /\ lo / 8 <= 19999) := by
      intro hsr h12; apply hres; simp only [hsr, Bool.true_and, Bool.and_eq_true, decide_eq_true_eq]; exact h12
    by_cases hbw : ((decide (lo % 8 = 6)) || (decide (lo % 8 = 7))) = true
    . rw [dite_eq_left hbw]; dsimp only
      exact .intro (fun h => by omega) (.intro (fun h => by omega) (.intro (fun h => absurd (.intro h.2.2.2.2.1
        h.2.2.2.2.2) (hnr h.2.2.2.1)) (fun _ => rfl)))
    rw [dite_eq_right hbw]; dsimp only; simp only [Bool.or_eq_true, decide_eq_true_eq] at hbw
    exact .intro (fun _ => .intro (.intro (by omega) (.intro (by omega) hnr)) (.intro (by omega) (.intro (by omega)
      (.intro hvb.1 (.intro hvb.2.1 (.intro hvb.2.2.1 (by omega))))))) (.intro (fun h => by omega)
      (.intro (fun h => absurd (.intro h.2.2.2.2.1 h.2.2.2.2.2) (hnr h.2.2.2.1)) (fun h => by omega)))

theorem proto_encode_decode_tag_roundtrip (out : List Int) (wp endp field wire : Int) (sc sr : Bool)
    (hf : ProtoFieldSpec field sr) (hw0 : 0 <= wire) (hw5 : wire <= 5)
    (hwp : 0 <= wp) (hfit : wp + proto_checked_proto_tag_size_typed field wire sr <= endp)
    (hend : endp <= aU8VecLenTyped out) :
    let buf := proto_checked_proto_encode_tag_typed out wp field wire sr
    let sz := proto_checked_proto_tag_size_typed field wire sr
    proto_checked_proto_scan_tag_typed buf wp endp sc sr =
      ProtoCheckedPrototagres.proto_checked_prototagres field wire (wp + sz) := by
  have hfv := (proto_field_valid_iff field sr).2 hf
  have hts := (proto_tag_size_bounds field wire sr).1 (.intro hf (.intro hw0 hw5))
  have hf' := hf; unfold ProtoFieldSpec at hf'
  have hteq : proto_checked_proto_tag_size_typed field wire sr = proto_checked_proto_varint_size_typed 0 (field * 8 +
      wire) := by
    unfold proto_checked_proto_tag_size_typed
    rw [dite_eq_left (by rw [hfv]; simp only [Bool.true_and, Bool.and_eq_true, decide_eq_true_eq]; omega)]
  have henc : proto_checked_proto_encode_tag_typed out wp field wire sr =
      proto_checked_proto_encode_varint64_typed out wp 0 (field * 8 + wire) := by
    unfold proto_checked_proto_encode_tag_typed; rw [dite_eq_left
        (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
  have hrt := proto_encode_decode_varint64_roundtrip out wp endp 0 (field * 8 + wire) sc
    (by omega) (by omega) (by omega) (by omega) hwp (by rw [<- hteq]; exact hfit) hend
  dsimp only; rw [henc]; unfold proto_checked_proto_scan_tag_typed; rw [hrt.2.1]; dsimp only
  have hts' := hts; rw [hteq] at hts'
  simp only [alien_fdiv_pos_eq _ 8 (by omega), alien_fmod_pos_eq _ 8 (by omega),
    show (field * 8 + wire) / 8 = field by omega, show (field * 8 + wire) % 8 = wire by omega]
  rw [dite_eq_right (show Not (wp + proto_checked_proto_varint_size_typed 0 (field * 8 + wire) < 0) by omega),
    dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
    dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
    dite_eq_right (by simp only [Bool.and_eq_true, decide_eq_true_eq]; intro h; exact hf'.2.2 h.1.1 (.intro h.1.2 h.2)),
    dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega), hteq]

theorem proto_packed_fixed_sound (buf : List Int) (off n : Int)
    (hoff : 0 <= off) (hn : 0 <= n) (hfit : off + n <= aU8VecLenTyped buf) :
    (proto_checked_proto_validate_packed_fixed32_typed buf off n >= 0 <-> n % 4 = 0) /\
    (Ne (n % 4) 0 -> proto_checked_proto_validate_packed_fixed32_typed buf off n = -2) /\
    (proto_checked_proto_validate_packed_fixed64_typed buf off n >= 0 <-> n % 8 = 0) /\
    (Ne (n % 8) 0 -> proto_checked_proto_validate_packed_fixed64_typed buf off n = -2) := by
  unfold proto_checked_proto_validate_packed_fixed32_typed proto_checked_proto_validate_packed_fixed64_typed
  simp only [show ((((decide (off < 0)) || (decide (n < 0))) || (decide (off > aU8VecLenTyped buf))) ||
      (decide (n > aU8VecLenTyped buf -
          off))) = false by simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
    Bool.false_eq_true, reduceDIte, alien_fmod_pos_eq _ 4 (by omega), alien_fdiv_pos_eq _ 4 (by omega),
    alien_fmod_pos_eq _ 8 (by omega), alien_fdiv_pos_eq _ 8 (by omega)]
  refine .intro ?_ (.intro (fun h => ?_) (.intro ?_ (fun h => ?_)))
  . by_cases hm : n % 4 = 0 <;> simp [hm]; omega
  . simp [h]
  . by_cases hm : n % 8 = 0 <;> simp [hm]; omega
  . simp [h]

private theorem u32_val_1byte (buf : List Int) (pos endp : Int) (sc : Bool)
    (hp : 0 <= pos) (hlt : pos < endp) (hend : endp <= aU8VecLenTyped buf) (hb : aU8VecRefTyped buf pos < 128) :
    proto_checked_scan_u32_val_loop_typed buf pos endp 0 1 0 sc (by omega) = aU8VecRefTyped buf pos /\
    proto_checked_proto_scan_varint_skip_typed buf pos endp sc = pos + 1 := by
  have hc : Not ((((decide (pos < 0)) || (decide (pos >= endp))) || (decide (pos >= aU8VecLenTyped buf))) = true) := by
    simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
  constructor
  . rw [proto_checked_scan_u32_val_loop_typed, dite_eq_right hc, dite_eq_right (show Not ((0 : Int) >= 4) by omega),
      dite_eq_left hb, dite_eq_right (by simp)]; omega
  . unfold proto_checked_proto_scan_varint_skip_typed
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
        dite_eq_right (show Not (pos = endp) by omega),
      proto_checked_scan_varint_skip_loop_typed, dite_eq_right hc, dite_eq_right (show Not ((0 : Int) >= 9) by omega),
      dite_eq_left hb, dite_eq_right (by simp)]

/-! ## Section 4: Top-Level Protobuf v2/v3 Message Validator Soundness -/

theorem proto_validate_message_sound (buf : List Int) (off n maxf maxb maxd : Int) (sc sr : Bool)
    (hoff : 0 <= off) (hn : 0 <= n) (hfit : off + n <= aU8VecLenTyped buf)
    (hmf : 1 <= maxf) (hmb : 0 <= maxb) (hd1 : 1 <= maxd) (hd2 : maxd <= 128) :
    let res := proto_checked_proto_validate_message_typed buf off n maxf maxb maxd sc sr false
    let resGrp := proto_checked_proto_validate_message_typed buf off n maxf maxb maxd sc sr true
    -- 1. Empty message (n = 0) accepted
    (n = 0 -> res = off) /\
    -- 2. Rejects input exceeding max-bytes (-9)
    (n > maxb -> res = -9) /\
    -- 3. Rejects 1-byte field-0 tag (b < 8) (-5)
    (1 <= n /\ n <= maxb /\ aU8VecRefTyped buf off < 8 -> res = -5) /\
    -- 4. Rejects 1-byte invalid wire type 6 or 7 (-8)
    (1 <= n /\ n <= maxb /\ aU8VecRefTyped buf off >= 8 /\ aU8VecRefTyped buf off < 128 /\
      (aU8VecRefTyped buf off % 8 = 6 \/ aU8VecRefTyped buf off % 8 = 7) -> res = -8) /\
    -- 5. Rejects SGROUP (3) and EGROUP (4) in strict proto3 mode (-7)
    (1 <= n /\ n <= maxb /\ aU8VecRefTyped buf off >= 8 /\ aU8VecRefTyped buf off < 128 /\
      (aU8VecRefTyped buf off % 8 = 3 \/ aU8VecRefTyped buf off % 8 = 4) -> res = -7) /\
    -- 6. Rejects truncated I64 (wire 1, < 8 payload bytes) and truncated I32 (wire 5, < 4 payload bytes) (-2)
    (1 <= n /\ n <= maxb /\ aU8VecRefTyped buf off >= 8 /\ aU8VecRefTyped buf off < 128 /\
      ((aU8VecRefTyped buf off % 8 = 1 /\ n < 9) \/ (aU8VecRefTyped buf off % 8 = 5 /\ n < 5)) -> res = -2) /\
    -- 7. Rejects truncated LEN (wire 2, inline length > remaining bytes) (-2)
    (2 <= n /\ n <= maxb /\ aU8VecRefTyped buf off >= 8 /\ aU8VecRefTyped buf off < 128 /\
      aU8VecRefTyped buf off % 8 = 2 /\ aU8VecRefTyped buf (off + 1) < 128 /\
      aU8VecRefTyped buf (off + 1) <= maxb /\ aU8VecRefTyped buf (off + 1) > n - 2 -> res = -2) /\
    -- 8. Rejects unmatched top-level EGROUP (wire 4) even in legacy group mode (-7)
    (1 <= n /\ n <= maxb /\ aU8VecRefTyped buf off >= 8 /\ aU8VecRefTyped buf off < 128 /\
      aU8VecRefTyped buf off % 8 = 4 -> resGrp = -7) /\
    -- 9. Rejects unclosed 1-byte SGROUP (wire 3, n = 1) in legacy group mode (-7)
    (n = 1 /\ 1 <= maxb /\ aU8VecRefTyped buf off >= 8 /\ aU8VecRefTyped buf off < 128 /\
      aU8VecRefTyped buf off % 8 = 3 -> resGrp = -7) := by
  have hrg : ((((((decide (off < 0)) || (decide (n < 0))) || (decide (off > aU8VecLenTyped buf))) ||
      (decide (n > aU8VecLenTyped buf - off))) || (decide (maxf < 0))) || (decide (maxb < 0))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hnogrp_eq : forall (hnb : n <= maxb),
      proto_checked_proto_validate_message_typed buf off n maxf maxb maxd sc sr false =
      proto_checked_validate_msg_nogrp_loop_typed buf off (off + n) maxf maxb sc sr n (by omega) := by
    intro hnb; unfold proto_checked_proto_validate_message_typed
    rw [dite_eq_right (by rw [hrg]; decide), dite_eq_right (show Not (n > maxb) by omega), dite_eq_left (by decide)]
  have hgrp_eq : forall (hnb : n <= maxb),
      proto_checked_proto_validate_message_typed buf off n maxf maxb maxd sc sr true =
      proto_checked_validate_msg_grp_loop_typed buf off (off + n) 0
        (aI64VecMakeTyped (3 + maxd) 0) maxf maxb maxd sc sr n (by omega) := by
    intro hnb; unfold proto_checked_proto_validate_message_typed
    rw [dite_eq_right (by rw [hrg]; decide), dite_eq_right (show Not (n > maxb) by omega), dite_eq_right (by decide),
      dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega),
      dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
  have hb0 := alien_u8Ref_bounds buf off
  have f8 := fun v => alien_fmod_pos_eq v 8 (by omega); have d8 := fun v => alien_fdiv_pos_eq v 8 (by omega)
  refine .intro (fun hn0 => ?_) (.intro (fun hgt => ?_) (.intro (fun h => ?_) (.intro (fun h => ?_) (.intro
      (fun h => ?_)
    (.intro (fun h => ?_) (.intro (fun h => ?_) (.intro (fun h => ?_) (fun h => ?_))))))))
  . subst hn0; rw [hnogrp_eq (by omega), proto_checked_validate_msg_nogrp_loop_typed,
      dite_eq_left (by omega), dite_eq_left (by omega)]; omega
  . unfold proto_checked_proto_validate_message_typed; rw [dite_eq_right (by rw [hrg]; decide), dite_eq_left hgt]
  . rw [hnogrp_eq h.2.1, proto_checked_validate_msg_nogrp_loop_typed]
    have hu := u32_val_1byte buf off (off + n) sc hoff (by omega) hfit (by omega)
    simp (disch := omega) only [dite_eq_left, dite_eq_right, hu.1, hu.2, f8, d8, Bool.or_eq_true, Bool.and_eq_true,
      decide_eq_true_eq]
  . rw [hnogrp_eq h.2.1, proto_checked_validate_msg_nogrp_loop_typed]
    have hu := u32_val_1byte buf off (off + n) sc hoff (by omega) hfit (by omega)
    simp (disch := omega) only [dite_eq_left, dite_eq_right, hu.1, hu.2, f8, d8, Bool.or_eq_true, Bool.and_eq_true,
      decide_eq_true_eq]
  . rw [hnogrp_eq h.2.1, proto_checked_validate_msg_nogrp_loop_typed]
    have hu := u32_val_1byte buf off (off + n) sc hoff (by omega) hfit (by omega)
    simp (disch := omega) only [dite_eq_left, dite_eq_right, hu.1, hu.2, f8, d8, Bool.or_eq_true, Bool.and_eq_true,
      decide_eq_true_eq]
  . rw [hnogrp_eq h.2.1, proto_checked_validate_msg_nogrp_loop_typed]
    have hu := u32_val_1byte buf off (off + n) sc hoff (by omega) hfit (by omega)
    simp (disch := omega) only [dite_eq_left, dite_eq_right, hu.1, hu.2, f8, d8, Bool.or_eq_true, Bool.and_eq_true,
      decide_eq_true_eq]
    split <;> rfl
  . rw [hnogrp_eq h.2.1, proto_checked_validate_msg_nogrp_loop_typed]
    have hu := u32_val_1byte buf off (off + n) sc hoff (by omega) hfit (by omega)
    have hu2 := u32_val_1byte buf (off + 1) (off + n) sc (by omega) (by omega) hfit h.2.2.2.2.2.1
    have hlb := alien_u8Ref_bounds buf (off + 1)
    have hlen_err : proto_checked_scan_len_payload_typed buf (off + 1) (off + n) maxb sc = -2 := by
      unfold proto_checked_scan_len_payload_typed
      simp (disch := omega) only [dite_eq_left, dite_eq_right, hu2.1, hu2.2]
    simp (disch := omega) only [dite_eq_left, dite_eq_right, hu.1, hu.2, f8, d8, Bool.or_eq_true, Bool.and_eq_true,
      decide_eq_true_eq, hlen_err]
  . rw [hgrp_eq h.2.1, proto_checked_validate_msg_grp_loop_typed]
    have hu := u32_val_1byte buf off (off + n) sc hoff (by omega) hfit h.2.2.2.1
    have hstk0 := alien_i64Len_make (3 + maxd) 0 (by omega)
    unfold proto_checked_validate_msg_grp_step_typed
    simp (disch := omega) only [dite_eq_left, dite_eq_right, hu.1, hu.2, f8, d8, Bool.or_eq_true, Bool.and_eq_true,
      decide_eq_true_eq, put_i64_eq, alien_i64Len_set, hstk0, alien_i64Ref_set_same]
  . have hn1 := h.1; subst hn1; rw [hgrp_eq h.2.1, proto_checked_validate_msg_grp_loop_typed]
    have hu := u32_val_1byte buf off (off + 1) sc hoff (by omega) hfit h.2.2.2.1
    let stk0 := aI64VecMakeTyped (3 + maxd) 0
    have hstk0 : aI64VecLenTyped stk0 = 3 + maxd := alien_i64Len_make (3 + maxd) 0 (by omega)
    let fld := aU8VecRefTyped buf off / 8
    have hstep3 : proto_checked_validate_msg_grp_step_typed buf off (off + 1) 0 stk0 maxb maxd sc sr =
        proto_checked_put_i64_typed (proto_checked_put_i64_typed (proto_checked_put_i64_typed
          (proto_checked_put_i64_typed stk0 3 fld) 0 0) 1 (off + 1)) 2 1 := by
      unfold proto_checked_validate_msg_grp_step_typed
      simp (disch := omega) only [dite_eq_left, dite_eq_right, hu.1, hu.2, f8, d8, Bool.or_eq_true, Bool.and_eq_true,
        decide_eq_true_eq]
      simp only [Int.add_zero, show (0 : Int) + 1 = 1 by decide]; rfl
    rw [dite_eq_right (show Not (off >= off + 1) by omega), dite_eq_right (show Not ((1 : Int) <= 0) by omega),
      dite_eq_right (show Not (maxf <= 0) by omega)]
    dsimp only; rw [hstep3, put_i64_eq stk0 3 fld (by omega) (by rw [hstk0]; omega),
      put_i64_eq _ 0 0 (by omega) (by rw [alien_i64Len_set, hstk0]; omega),
      put_i64_eq _ 1 (off + 1) (by omega) (by rw [alien_i64Len_set, alien_i64Len_set, hstk0]; omega),
      put_i64_eq _ 2 1 (by omega) (by rw [alien_i64Len_set, alien_i64Len_set, alien_i64Len_set, hstk0]; omega)]
    have hlen4 : aI64VecLenTyped (aI64VecSetTyped (aI64VecSetTyped (aI64VecSetTyped (aI64VecSetTyped stk0 3 fld) 0 0) 1
        (off + 1)) 2 1) = 3 + maxd := by simp only [alien_i64Len_set, hstk0]
    rw [get_i64_ib _ 0 (by omega) (by rw [hlen4]; omega), get_i64_ib _ 1 (by omega) (by rw [hlen4]; omega),
      get_i64_ib _ 2 (by omega) (by rw [hlen4]; omega), alien_i64Ref_set_ne _ 2 0 _ (by omega) (by omega) (by omega),
      alien_i64Ref_set_ne _ 1 0 _ (by omega) (by omega) (by omega),
      alien_i64Ref_set_same _ 0 0 (by omega) (by rw [alien_i64Len_set, hstk0]; omega),
      alien_i64Ref_set_ne _ 2 1 _ (by omega) (by omega) (by omega),
      alien_i64Ref_set_same _ 1 (off + 1) (by omega) (by rw [alien_i64Len_set, alien_i64Len_set, hstk0]; omega),
      alien_i64Ref_set_same _ 2 1 (by omega) (by simp only [alien_i64Len_set, hstk0]; omega),
      dite_eq_right (show Not ((0 : Int) < 0) by omega), proto_checked_validate_msg_grp_loop_typed,
      dite_eq_left (Int.le_refl (off + 1)), dite_eq_right (by simp)]

/-! ## Section 5: Core Group, Packed-Budget & Wrapper Bounds Soundness -/

/-- Legacy v2 group stack invariants on `validate-msg-grp-step` (pins P1/P25 mismatched EGROUP field `-7`
    and P2/P26 exact `max-depth` boundary for SGROUP). -/
theorem proto_group_invariants (buf stk : List Int) (pos endp gsp maxb maxd : Int) (sc sr : Bool)
    (hp : 0 <= pos) (hlt : pos < endp) (he : endp <= aU8VecLenTyped buf)
    (hmd : 1 <= maxd) (hstk : 3 + maxd <= aI64VecLenTyped stk)
    (hb : 8 <= aU8VecRefTyped buf pos /\ aU8VecRefTyped buf pos < 128) :
    let s := proto_checked_validate_msg_grp_step_typed buf pos endp gsp stk maxb maxd sc sr
    let fld := aU8VecRefTyped buf pos / 8
    let wt := aU8VecRefTyped buf pos % 8
    -- P1: EGROUP (wire 4) whose field number differs from top-of-stack SGROUP field is rejected with `-7`
    (1 <= gsp /\ gsp <= maxd /\ wt = 4 /\ Ne (aI64VecRefTyped stk (3 + (gsp - 1))) fld -> aI64VecRefTyped s 0 = -7) /\
    -- P2a: SGROUP (wire 3) at `gsp = maxd` (exceeding `max-depth`) is rejected with `-7`
    (gsp = maxd /\ wt = 3 -> aI64VecRefTyped s 0 = -7) /\
    -- P2b: SGROUP (wire 3) at `0 <= gsp < maxd` (within `max-depth`) succeeds and pushes `gsp + 1`
    (0 <= gsp /\ gsp < maxd /\ wt = 3 ->
      aI64VecRefTyped s 0 = 0 /\ aI64VecRefTyped s 1 = pos + 1 /\ aI64VecRefTyped s 2 = gsp + 1) := by
  have hu := u32_val_1byte buf pos endp sc hp hlt he hb.2
  have f8 := fun v => alien_fmod_pos_eq v 8 (by omega); have d8 := fun v => alien_fdiv_pos_eq v 8 (by omega)
  unfold proto_checked_validate_msg_grp_step_typed; dsimp only
  refine .intro (fun h => ?_) (.intro (fun h => ?_) (fun h => ?_))
  . simp (disch := omega) only [dite_eq_left, dite_eq_right, hu.1, hu.2, f8, d8, Bool.or_eq_true, Bool.and_eq_true,
      decide_eq_true_eq, get_i64_ib, h.2.2.2, Bool.not_eq_true', decide_eq_false_iff_not, not_false_eq_true, or_true,
      put_i64_eq, alien_i64Ref_set_same, dite_true]
  . simp (disch := omega) only [dite_eq_left, dite_eq_right, hu.1, hu.2, f8, d8, Bool.or_eq_true, Bool.and_eq_true,
      decide_eq_true_eq, put_i64_eq, alien_i64Ref_set_same]
  . simp (disch := (try simp only [alien_i64Len_set]); omega) only [dite_eq_left, dite_eq_right, hu.1, hu.2, f8, d8,
      Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, put_i64_eq, alien_i64Ref_set_same, alien_i64Ref_set_ne,
      and_self]

/-- Packed repeated varint `max-items` budget boundary soundness (pins P5/P27): for any in-bounds non-empty
    span, a zero item budget (`max-items = 0`) is rejected with `-9`, and a one-byte span holding a single
    one-byte varint (`< 128`) with `max-items = 1` is accepted (returns `1`). -/
theorem proto_packed_varint_budget_sound (buf : List Int) (off n maxit : Int) (sc : Bool)
    (hoff : 0 <= off) (hn : 1 <= n) (hfit : off + n <= aU8VecLenTyped buf) :
    (maxit = 0 -> proto_checked_proto_validate_packed_varint_typed buf off n maxit sc = -9) /\
    (n = 1 /\ maxit = 1 /\ aU8VecRefTyped buf off < 128 ->
      proto_checked_proto_validate_packed_varint_typed buf off n maxit sc = 1) := by
  refine .intro (fun hm0 => ?_) (fun h => ?_)
  . subst hm0; unfold proto_checked_proto_validate_packed_varint_typed
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
        proto_checked_packed_varint_loop_typed,
      dite_eq_right (show Not (off >= off + n) by omega), dite_eq_right (show Not (n <= 0) by omega),
      dite_eq_left (show (0 : Int) >= 0 by omega)]
  . have hn1 := h.1; have hm1 := h.2.1; subst hn1; subst hm1; unfold proto_checked_proto_validate_packed_varint_typed
    have hu := u32_val_1byte buf off (off + 1) sc hoff (by omega) hfit h.2.2
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
        proto_checked_packed_varint_loop_typed,
      dite_eq_right (show Not (off >= off + 1) by omega), dite_eq_right (show Not ((1 : Int) <= 0) by omega),
      dite_eq_right (show Not ((0 : Int) >= 1) by omega)]
    dsimp only; rw [hu.2, dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
      proto_checked_packed_varint_loop_typed, dite_eq_left (Int.le_refl (off + 1)), dite_eq_left rfl]; rfl

/-- `proto-valid?` fails closed (`false`) on negative or out-of-range bounds (seals H1 negative-bounds bypass). -/
theorem proto_valid_rejects_neg_bounds (buf : List Int) (off n maxf maxb : Int) (sc : Bool)
    (hbad : off < 0 \/ n < 0 \/ off > aU8VecLenTyped buf \/ n > aU8VecLenTyped buf - off) :
    proto_checked_proto_valid_p_typed buf off n maxf maxb sc = false := by
  unfold proto_checked_proto_valid_p_typed; dsimp only
  split; split; split; rw [dite_eq_right (by omega)]
  all_goals first | rfl | omega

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
