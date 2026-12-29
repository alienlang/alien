-- @alien-proof: proof-of-extracted
/-
  Tls13CheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms) formal proofs for
  `lib/tls13_checked.aln` (RFC 8446 TLS 1.3 record-layer, handshake-framing, context-aware structured extensions,
  reusable 2187-word zero-alloc scratch bitset with sparse dirty-word reset, and canonical Result-returning wire
  encoders), extracted directly into `Tls13CheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import AlienTypedPrelude
import Tls13CheckedExtracted
namespace Tls13CheckedProof
open AlienPrelude AlienTypedPrelude Tls13CheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false
/-! ## Section 1: Shared Byte-Buffer, Big-Endian & 60-Bit Bitset Helpers -/
private theorem dT {c : Prop} [Decidable c] {t : c -> a} {e : Not c -> a} (h : c) : dite c t e = t h := by simp [h]
private theorem dF {c : Prop} [Decidable c] {t : c -> a} {e : Not c -> a} (h : Not c) : dite c t e = e h := by
  simp [h]
private theorem iT {a : Sort _} {c : Prop} [Decidable c] {t e : a} (h : c) : ite c t e = t := by simp [h]
private theorem iF {a : Sort _} {c : Prop} [Decidable c] {t e : a} (h : Not c) : ite c t e = e := by simp [h]
set_option linter.defProp false in
private def BN := And.intro @Bool.or_eq_true (And.intro @Bool.and_eq_true (And.intro @decide_eq_true_eq (And.intro
  @Bool.not_eq_true' (And.intro @decide_eq_false_iff_not (And.intro @or_false (And.intro @false_or (And.intro
  @Bool.false_eq_true (And.intro @alien_fdiv_pos_eq (And.intro @alien_fmod_pos_eq (And.intro @Bool.or_eq_false_iff
  (And.intro @Bool.and_eq_false_iff @Bool.not_eq_false)))))))))))
private theorem check_lit_span_iff (n pos len : Int) : codec_emit_check_lit_span_typed n pos len = true <-> 0 <= n /\
    0 <= pos /\ pos <= n /\ 0 <= len /\ len <= n - pos := by
  simp only [codec_emit_check_lit_span_typed, Bool.and_eq_true, decide_eq_true_eq]; omega
private theorem cl_f {n pos len : Int} (h : Not (0 <= pos /\ pos <= n /\ 0 <= len /\ len <= n - pos))
    : codec_emit_check_lit_span_typed n pos len = false :=
  Bool.eq_false_iff.mpr fun hc => h (by have := (check_lit_span_iff _ _ _).1 hc; omega)
private theorem get_u8_eq (xs : List Int) (i : Int) (h0 : 0 <= i) (h1 : i < aU8VecLenTyped xs)
    : tls13_checked_get_u8_typed xs i = aU8VecRefTyped xs i := by
  simp (discharger := omega) only [tls13_checked_get_u8_typed, dT, Bool.and_eq_true, decide_eq_true_eq]
private theorem get_u8_bounds (xs : List Int) (i : Int) : 0 <= tls13_checked_get_u8_typed xs i /\
    tls13_checked_get_u8_typed xs i <= 255 := by
  unfold tls13_checked_get_u8_typed; split <;> (try exact alien_u8Ref_bounds xs i) <;> omega
private theorem get_u16be_eq (buf : List Int) (p : Int) (h0 : 0 <= p) (h1 : p + 2 <= aU8VecLenTyped buf)
    : tls13_checked_get_u16be_typed buf p = aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) := by
  simp (discharger := omega) only [tls13_checked_get_u16be_typed, codec_emit_check_lit_span_typed,
    Bool.and_eq_true, decide_eq_true_eq, dT, get_u8_eq]
private theorem get_u16be_bounds (xs : List Int) (pos : Int) : 0 <= tls13_checked_get_u16be_typed xs pos /\
    tls13_checked_get_u16be_typed xs pos <= 65535 := by
  have := get_u8_bounds xs pos; have := get_u8_bounds xs (pos + 1)
  unfold tls13_checked_get_u16be_typed; split <;> omega
private theorem get_u24be_eq (buf : List Int) (p : Int) (h0 : 0 <= p) (h1 : p + 3 <= aU8VecLenTyped buf)
    : tls13_checked_get_u24be_typed buf p = aU8VecRefTyped buf p * 65536 + aU8VecRefTyped buf (p + 1)
    * 256 + aU8VecRefTyped buf (p + 2) := by
  simp (discharger := omega) only [tls13_checked_get_u24be_typed, codec_emit_check_lit_span_typed,
    Bool.and_eq_true, decide_eq_true_eq, dT, get_u8_eq]
private theorem get_u32be_eq (buf : List Int) (p : Int) (h0 : 0 <= p) (h1 : p + 4 <= aU8VecLenTyped buf)
    : tls13_checked_get_u32be_typed buf p = aU8VecRefTyped buf p * 16777216 + aU8VecRefTyped buf (p + 1)
    * 65536 + aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3) := by
  simp (discharger := omega) only [tls13_checked_get_u32be_typed, codec_emit_check_lit_span_typed,
    Bool.and_eq_true, decide_eq_true_eq, dT, get_u8_eq]
private theorem put_u8_eq (xs : List Int) (wp b : Int) (h0 : 0 <= wp) (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 <= b)
    (hb1 : b <= 255) : tls13_checked_put_u8_typed xs wp b = aU8VecSetTyped xs wp b := by
  simp (discharger := omega) only [tls13_checked_put_u8_typed, dT, Bool.and_eq_true, decide_eq_true_eq]
private theorem rs (xs : List Int) (i j v : Int) (hi : 0 <= i) (hj : 0 <= j) (hl : i < aU8VecLenTyped xs) (h0 : 0 <= v)
    (h1 : v <= 255) : aU8VecRefTyped (aU8VecSetTyped xs i v) j = if j = i then v else aU8VecRefTyped xs j := by
  by_cases h : j = i
  . subst h; simp only [ite_true]; exact alien_u8Ref_set_same xs j v hi hl h0 h1
  . simp only [h, ite_false]; exact alien_u8Ref_set_ne xs i j v hi hj h
private theorem put_u16be_props (xs : List Int) (wp v : Int) (hv0 : 0 <= v) (hv1 : v <= 65535) (hwp0 : 0 <= wp)
    (hfit : wp + 2 <= aU8VecLenTyped xs) : let w := tls13_checked_put_u16be_typed xs wp v; aU8VecLenTyped w =
    aU8VecLenTyped xs /\ (forall j, 0 <= j -> (j < wp \/ wp + 2 <= j) -> aU8VecRefTyped w j = aU8VecRefTyped xs j) /\
    tls13_checked_get_u16be_typed w wp = v := by
  have hw : tls13_checked_put_u16be_typed xs wp v = aU8VecSetTyped (aU8VecSetTyped xs wp (v / 256)) (wp + 1) (v %
      256) := by
    simp (discharger := ((try simp only [alien_u8Len_set]); omega)) only [tls13_checked_put_u16be_typed, dT,
      codec_emit_check_lit_span_typed, BN, put_u8_eq]
  dsimp only; rw [hw]; refine And.intro (by simp only [alien_u8Len_set]) (And.intro (fun j hj ho => ?_) ?_) <;>
    simp (discharger := ((try simp only [alien_u8Len_set]); omega)) only [get_u16be_eq, rs, iT, iF, reduceIte] <;>
    omega
private theorem put_u24be_props (xs : List Int) (wp v : Int) (hv0 : 0 <= v) (hv1 : v <= 16777215) (hwp0 : 0 <= wp)
    (hfit : wp + 3 <= aU8VecLenTyped xs) : let w := tls13_checked_put_u24be_typed xs wp v; aU8VecLenTyped w =
    aU8VecLenTyped xs /\ (forall j, 0 <= j -> (j < wp \/ wp + 3 <= j) -> aU8VecRefTyped w j = aU8VecRefTyped xs j) /\
    tls13_checked_get_u24be_typed w wp = v := by
  have hw : tls13_checked_put_u24be_typed xs wp v = aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped xs wp (v / 65536))
      (wp + 1) ((v / 256) % 256)) (wp + 2) (v % 256) := by
    simp (discharger := ((try simp only [alien_u8Len_set]); omega)) only [tls13_checked_put_u24be_typed, dT,
      codec_emit_check_lit_span_typed, BN, put_u8_eq]
  dsimp only; rw [hw]; refine And.intro (by simp only [alien_u8Len_set]) (And.intro (fun j hj ho => ?_) ?_) <;>
    simp (discharger := ((try simp only [alien_u8Len_set]); omega)) only [get_u24be_eq, rs, iT, iF, reduceIte] <;>
    omega
/-! ## Section 2: RFC 8446 Predicates & 2187-Word Zero-Alloc Scratch Bitset -/
theorem tls13_record_type_valid_exact (ctype : Int) : tls13_checked_tls13_record_type_valid_p_typed ctype = true <->
    ctype = 20 \/ ctype = 21 \/ ctype = 22 \/ ctype = 23 := by
  simp only [tls13_checked_tls13_record_type_valid_p_typed, Bool.or_eq_true, decide_eq_true_eq]; omega
theorem tls13_hs_type_valid_exact (mtype : Int) : tls13_checked_tls13_hs_type_valid_p_typed mtype = true <->
    mtype = 1 \/ mtype = 2 \/ mtype = 4 \/ mtype = 8 \/ mtype = 11 \/ mtype = 15 \/ mtype = 20 \/ mtype = 24 := by
  simp only [tls13_checked_tls13_hs_type_valid_p_typed, Bool.or_eq_true, decide_eq_true_eq]; omega
theorem tls13_hostname_byte_exact (b : Int) : tls13_checked_tls13_hostname_byte_p_typed b = true <-> 33 <= b /\
    b <= 126 := by
  simp only [tls13_checked_tls13_hostname_byte_p_typed, Bool.and_eq_true, decide_eq_true_eq]
/-- Independent RFC 8446 Section 4.1.3 SHA-256("HelloRetryRequest") 32-byte random specification. -/
def Tls13IsHrrRandom (buf : List Int) (rpos : Int) : Prop := 0 <= rpos /\ rpos + 32 <= aU8VecLenTyped buf /\
  tls13_checked_get_u32be_typed buf rpos = 3475090804 /\ tls13_checked_get_u32be_typed buf (rpos + 4) = 3852099857 /\
  tls13_checked_get_u32be_typed buf (rpos + 8) = 3189607426 /\ tls13_checked_get_u32be_typed buf (rpos + 12)
  = 509982865 /\ tls13_checked_get_u32be_typed buf (rpos + 16) = 3265401110 /\
  tls13_checked_get_u32be_typed buf (rpos + 20) = 2059111518 /\ tls13_checked_get_u32be_typed buf (rpos + 24)
  = 127797730 /\ tls13_checked_get_u32be_typed buf (rpos + 28) = 3366466460
theorem tls13_hrr_random_iff (buf : List Int) (rpos : Int) : tls13_checked_tls13_hrr_random_p_typed buf rpos = true <->
    Tls13IsHrrRandom buf rpos := by
  unfold tls13_checked_tls13_hrr_random_p_typed Tls13IsHrrRandom
  by_cases hsp : 0 <= rpos /\ rpos + 32 <= aU8VecLenTyped buf
  . simp (discharger := omega) only [dF, reduceDIte, (check_lit_span_iff _ _ _).2, alien_u8Len_nonneg,
      Bool.not_true, Bool.false_eq_true]
    repeat' split
    all_goals simp only [Bool.false_eq_true, false_iff, decide_eq_true_eq]; omega
  . simp (discharger := omega) only [dT, reduceDIte, cl_f, Bool.not_false, Bool.false_eq_true, false_iff]; omega
private theorem fxWrap_u60 {x : Int} (h0 : 0 <= x) (h1 : x < 1152921504606846976) : aFxWrap x = x := by
  unfold aFxWrap aFxHalf aFxModVal; have hm : Int.emod x 2305843009213693952 = x := Int.emod_eq_of_lt h0 (by omega)
  dsimp only; rw [hm]; simp only [show Not (x >= 1152921504606846976) by omega, reduceIte]
private theorem fxShl1_u60 (b : Int) (hb0 : 0 <= b) (hb1 : b < 60) : aFxShlInt 1 b = Int.ofNat (1 <<< b.toNat) /\
    (1 <<< b.toNat) < 2 ^ 60 := by
  have hpow : 1 <<< b.toNat = 2 ^ b.toNat := by simp [Nat.shiftLeft_eq]
  have hlt : 2 ^ b.toNat < 2 ^ 60 := Nat.pow_lt_pow_right (by omega) (by omega)
  have hcast : Int.ofNat (1 <<< b.toNat) = ((1 <<< b.toNat : Nat) : Int) := Int.ofNat_eq_natCast _
  have h260 : (2 ^ 60 : Nat) = 1152921504606846976 := by decide
  refine And.intro ?_ (by rw [hpow]; exact hlt); have hbm : Int.emod b 64 = b := Int.emod_eq_of_lt hb0 (by omega)
  have h1m : Int.emod 1 aFxModVal = 1 := Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  unfold aFxShlInt; rw [fxWrap_u60 hb0 (by omega), hbm, h1m]
  simpa only [Int.toNat_one] using fxWrap_u60 (by rw [hcast]; exact Int.natCast_nonneg _) (by rw [hcast, hpow]; omega)
private theorem nat_and_pow2_eq_zero_iff (n k : Nat) : (n &&& (1 <<< k) = 0) <-> n.testBit k = false := by
  refine Iff.intro (fun h => ?_) (fun h => Nat.eq_of_testBit_eq fun j => ?_)
  . have ht := congrArg (fun x => x.testBit k) h
    simpa only [Nat.testBit_and, Nat.shiftLeft_eq, Nat.one_mul, Nat.testBit_two_pow_self, Bool.and_true,
      Nat.zero_testBit] using ht
  . simp only [Nat.testBit_and, Nat.shiftLeft_eq, Nat.one_mul, Nat.testBit_two_pow, Nat.zero_testBit]
    by_cases hkj : k = j
    . subst hkj; simp [h]
    . simp [hkj]
private theorem bit60_has_iff_testBit (w b : Int) (hw0 : 0 <= w) (hw1 : w < 1152921504606846976) (hb0 : 0 <= b)
    (hb1 : b < 60) : tls13_checked_bit60_has_p_typed w b = w.toNat.testBit b.toNat := by
  have hsh := fxShl1_u60 b hb0 hb1; have h260 : (2 ^ 60 : Nat) = 1152921504606846976 := by decide
  have hsc : Int.ofNat (1 <<< b.toNat) = ((1 <<< b.toNat : Nat) : Int) := Int.ofNat_eq_natCast _
  have hwm : Int.emod w aFxModVal = w := Int.emod_eq_of_lt hw0 (by unfold aFxModVal; omega)
  have hsm : Int.emod (Int.ofNat (1 <<< b.toNat)) aFxModVal = Int.ofNat (1 <<< b.toNat) :=
    Int.emod_eq_of_lt (by rw [hsc]; exact Int.natCast_nonneg _) (by unfold aFxModVal; rw [hsc]; omega)
  have hand_lt : w.toNat &&& (1 <<< b.toNat) < 2 ^ 60 := Nat.and_lt_two_pow _ hsh.2
  have hac : Int.ofNat (w.toNat &&& (1 <<< b.toNat)) = ((w.toNat &&& (1 <<< b.toNat) : Nat) : Int) :=
    Int.ofNat_eq_natCast _
  have hand_eq : aFxAndInt w (aFxShlInt 1 b) = Int.ofNat (w.toNat &&& (1 <<< b.toNat)) := by
    unfold aFxAndInt; rw [hsh.1, hwm, hsm]; change aFxWrap (Int.ofNat (w.toNat &&& (1 <<< b.toNat))) = _
    exact fxWrap_u60 (by rw [hac]; exact Int.natCast_nonneg _) (by rw [hac]; omega)
  unfold tls13_checked_bit60_has_p_typed; rw [hand_eq]; have hiff := nat_and_pow2_eq_zero_iff w.toNat b.toNat
  cases ht : w.toNat.testBit b.toNat
  . rw [hiff.2 ht]; rfl
  . have hnz : Ne (w.toNat &&& (1 <<< b.toNat)) 0 := fun h => by rw [hiff.1 h] at ht; cases ht
    have hnzI : Not (Int.ofNat (w.toNat &&& (1 <<< b.toNat)) = 0) := by rw [hac]; omega
    simp [hnzI, hnz]
private theorem bit60_set_props (w b : Int) (hw0 : 0 <= w) (hw1 : w < 1152921504606846976) (hb0 : 0 <= b) (hb1 : b < 60)
    : let nw := tls13_checked_bit60_set_typed w b; 0 <= nw /\ nw < 1152921504606846976 /\
    (forall k : Nat, nw.toNat.testBit k = (w.toNat.testBit k || decide (k = b.toNat))) := by
  have hsh := fxShl1_u60 b hb0 hb1; have h260 : (2 ^ 60 : Nat) = 1152921504606846976 := by decide
  have hsc : Int.ofNat (1 <<< b.toNat) = ((1 <<< b.toNat : Nat) : Int) := Int.ofNat_eq_natCast _
  have hwm : Int.emod w aFxModVal = w := Int.emod_eq_of_lt hw0 (by unfold aFxModVal; omega)
  have hsm : Int.emod (Int.ofNat (1 <<< b.toNat)) aFxModVal = Int.ofNat (1 <<< b.toNat) :=
    Int.emod_eq_of_lt (by rw [hsc]; exact Int.natCast_nonneg _) (by unfold aFxModVal; rw [hsc]; omega)
  have hor_lt : w.toNat ||| (1 <<< b.toNat) < 2 ^ 60 := Nat.or_lt_two_pow (by omega) hsh.2
  have hoc : Int.ofNat (w.toNat ||| (1 <<< b.toNat)) = ((w.toNat ||| (1 <<< b.toNat) : Nat) : Int) :=
    Int.ofNat_eq_natCast _
  have hor_eq : tls13_checked_bit60_set_typed w b = Int.ofNat (w.toNat ||| (1 <<< b.toNat)) := by
    unfold tls13_checked_bit60_set_typed aFxOrInt; rw [hsh.1, hwm, hsm]
    change aFxWrap (Int.ofNat (w.toNat ||| (1 <<< b.toNat))) = _
    exact fxWrap_u60 (by rw [hoc]; exact Int.natCast_nonneg _) (by rw [hoc]; omega)
  dsimp only; rw [hor_eq]
  refine And.intro (by rw [hoc]; exact Int.natCast_nonneg _) (And.intro (by rw [hoc]; omega) fun k => ?_)
  change (w.toNat ||| (1 <<< b.toNat)).testBit k = _
  rw [Nat.testBit_or, Nat.shiftLeft_eq, Nat.one_mul, Nat.testBit_two_pow]
  by_cases hk : k = b.toNat <;> simp [hk, eq_comm]
/-- Reusable scratch invariant: `len st >= 2187` and all 2186 bitset words `st[1..2186]` are zero. -/
def ScratchZero (st : List Int) : Prop := 2187 <= aI64VecLenTyped st /\ forall i, 1 <= i -> i < 2187 ->
  aI64VecRefTyped st i = 0
/-- 60-bit non-negative word invariant for a 1093-word bitset slice `[base .. base + 1093)`. -/
def SliceWordsU60 (st : List Int) (base : Int) : Prop := 2187 <= aI64VecLenTyped st /\ 1 <= base /\ base + 1093 <= 2187
  /\ forall i, base <= i -> i < base + 1093 -> 0 <= aI64VecRefTyped st i /\ aI64VecRefTyped st i < 1152921504606846976
private theorem scratchZero_to_sliceU60 {st : List Int} {base : Int} (hz : ScratchZero st) (hb1 : 1 <= base)
    (hb2 : base + 1093 <= 2187) : SliceWordsU60 st base :=
  And.intro hz.1 (And.intro hb1 (And.intro hb2 fun i hi0 hi1 => by rw [hz.2 i (by omega) (by omega)]; omega))
private theorem st_set_rc_props (st : List Int) (rc : Int) : let w := tls13_checked_st_set_rc_typed st rc;
    aI64VecLenTyped w = aI64VecLenTyped st /\ (1 <= aI64VecLenTyped st -> tls13_checked_tls13_seen_rc_typed w = rc) /\
    (aI64VecLenTyped st < 1 -> tls13_checked_tls13_seen_rc_typed w = -1) /\
    (forall j, 1 <= j -> aI64VecRefTyped w j = aI64VecRefTyped st j) := by
  dsimp only; refine And.intro ?_ (And.intro (fun h => ?_) (And.intro (fun h => ?_) fun j hj => ?_)) <;>
    by_cases h1 : aI64VecLenTyped st >= 1 <;>
    simp (discharger := omega) only [tls13_checked_st_set_rc_typed, tls13_checked_tls13_seen_rc_typed, h1, dT, dF,
      reduceDIte, alien_i64Len_set, alien_i64Ref_set_same, alien_i64Ref_set_ne] <;> omega
private theorem st_set_rc_preserves_zero {st : List Int} (hz : ScratchZero st) (rc : Int)
    : ScratchZero (tls13_checked_st_set_rc_typed st rc) /\ tls13_checked_tls13_seen_rc_typed
    (tls13_checked_st_set_rc_typed st rc) = rc := by
  have hp := st_set_rc_props st rc
  exact And.intro (And.intro (by rw [hp.1]; exact hz.1) fun i hi0 hi1 => by rw [hp.2.2.2 i hi0]; exact hz.2 i hi0 hi1)
    (hp.2.1 (by have := hz.1; omega))
private theorem st_set_rc_neg1_small (st : List Int) (hsm : aI64VecLenTyped st < 2187)
    : tls13_checked_tls13_seen_rc_typed (tls13_checked_st_set_rc_typed st (-1)) = -1 := by
  have hp := st_set_rc_props st (-1); by_cases h1 : 1 <= aI64VecLenTyped st
  . exact hp.2.1 h1
  . exact hp.2.2.1 (by omega)
private theorem bitset_has_eval (st : List Int) (base key : Int) (hinv : SliceWordsU60 st base) (hk0 : 0 <= key)
    (hk1 : key <= 65535) : tls13_checked_bitset_has_p_typed st base key =
    (aI64VecRefTyped st (base + key / 60)).toNat.testBit (key % 60).toNat := by
  have hwb := hinv.2.2.2 (base + key / 60) (by omega) (by omega); have := hinv.1; have := hinv.2.1; have := hinv.2.2.1
  simp (discharger := omega) only [tls13_checked_bitset_has_p_typed, dF, reduceDIte, BN]
  exact bit60_has_iff_testBit _ _ hwb.1 hwb.2 (by omega) (by omega)
private theorem bitset_set_props_of_eq (st : List Int) (base key : Int) (hinv : SliceWordsU60 st base)
    (hk : 0 <= key /\ key <= 65535)
    (hs1 : tls13_checked_bitset_set_typed st base key = aI64VecSetTyped st (base + key / 60)
      (tls13_checked_bit60_set_typed (aI64VecRefTyped st (base + key / 60)) (key % 60))) :
    let s1 := tls13_checked_bitset_set_typed st base key; SliceWordsU60 s1 base /\ aI64VecLenTyped s1 =
    aI64VecLenTyped st /\ tls13_checked_bitset_has_p_typed s1 base key = true /\ (forall k2, 0 <= k2 -> k2 <= 65535 ->
    Ne k2 key -> tls13_checked_bitset_has_p_typed s1 base k2 = tls13_checked_bitset_has_p_typed st base k2) /\ (forall
    j, 0 <= j -> Ne j (base + key / 60) -> aI64VecRefTyped s1 j = aI64VecRefTyped st j) := by
  have hl := hinv.1; have hb1 := hinv.2.1; have hb2 := hinv.2.2.1; have hw := hinv.2.2.2
  have hold := hw (base + key / 60) (by omega) (by omega)
  have hbit := bit60_set_props (aI64VecRefTyped st (base + key / 60)) (key % 60) hold.1 hold.2 (by omega) (by omega)
  generalize tls13_checked_bit60_set_typed (aI64VecRefTyped st (base + key / 60)) (key % 60) = nw at hbit hs1
  dsimp only; rw [hs1]; have hlen1 := alien_i64Len_set st (base + key / 60) nw
  have hinv1 : SliceWordsU60 (aI64VecSetTyped st (base + key / 60) nw) base := by
    refine And.intro (by rw [hlen1]; exact hl) (And.intro hb1 (And.intro hb2 fun i hi0 hi1 => ?_))
    by_cases hwi : i = base + key / 60
    . rw [hwi, alien_i64Ref_set_same st _ nw (by omega) (by omega)]; exact And.intro hbit.1 hbit.2.1
    . rw [alien_i64Ref_set_ne st _ i nw (by omega) (by omega) hwi]; exact hw i hi0 hi1
  refine And.intro hinv1 (And.intro hlen1 (And.intro ?_ (And.intro (fun k2 hk20 hk21 hne => ?_)
    fun j hj0 hne => alien_i64Ref_set_ne st _ j nw (by omega) hj0 hne)))
  . rw [bitset_has_eval _ base key hinv1 hk.1 hk.2, alien_i64Ref_set_same st _ nw (by omega) (by omega),
      hbit.2.2 (key % 60).toNat]; simp
  . rw [bitset_has_eval _ base k2 hinv1 hk20 hk21, bitset_has_eval st base k2 hinv hk20 hk21]
    by_cases hwd : base + k2 / 60 = base + key / 60
    . rw [hwd, alien_i64Ref_set_same st _ nw (by omega) (by omega), hbit.2.2 (k2 % 60).toNat]
      simp [show Ne (k2 % 60).toNat (key % 60).toNat by omega]
    . rw [alien_i64Ref_set_ne st _ _ nw (by omega) (by omega) hwd]
private theorem bitset_set_eq (st : List Int) (base key : Int) (hinv : SliceWordsU60 st base)
    (hk : 0 <= key /\ key <= 65535) : tls13_checked_bitset_set_typed st base key =
    aI64VecSetTyped st (base + key / 60)
      (tls13_checked_bit60_set_typed (aI64VecRefTyped st (base + key / 60)) (key % 60)) := by
  have hl := hinv.1; have hb1 := hinv.2.1; have hb2 := hinv.2.2.1; have hw := hinv.2.2.2
  have hold := hw (base + key / 60) (by omega) (by omega)
  have hbit := bit60_set_props (aI64VecRefTyped st (base + key / 60)) (key % 60) hold.1 hold.2 (by omega) (by omega)
  simp (discharger := omega) only [tls13_checked_bitset_set_typed, dT, reduceDIte, BN]
private theorem bitset_set_props (st : List Int) (base key : Int) (hinv : SliceWordsU60 st base) (hk : 0 <= key /\ key
    <= 65535) : let s1 := tls13_checked_bitset_set_typed st base key; SliceWordsU60 s1 base /\ aI64VecLenTyped s1 =
    aI64VecLenTyped st /\ tls13_checked_bitset_has_p_typed s1 base key = true /\ (forall k2, 0 <= k2 -> k2 <= 65535 ->
    Ne k2 key -> tls13_checked_bitset_has_p_typed s1 base k2 = tls13_checked_bitset_has_p_typed st base k2) /\ (forall
    j, 0 <= j -> Ne j (base + key / 60) -> aI64VecRefTyped s1 j = aI64VecRefTyped st j) :=
  bitset_set_props_of_eq st base key hinv hk (bitset_set_eq st base key hinv hk)

private theorem bitset_reset_word_props (st : List Int) (base key : Int) (hlen : 2187 <= aI64VecLenTyped st)
    (hb1 : 1 <= base) (hb2 : base + 1093 <= 2187) (hk : 0 <= key /\ key <= 65535)
    : let s1 := tls13_checked_bitset_reset_word_typed st base key; aI64VecLenTyped s1 = aI64VecLenTyped st /\
    aI64VecRefTyped s1 (base + key / 60) = 0 /\ (forall j, 0 <= j -> Ne j (base + key / 60) ->
    aI64VecRefTyped s1 j = aI64VecRefTyped st j) := by
  have hs1 : tls13_checked_bitset_reset_word_typed st base key = aI64VecSetTyped st (base + key / 60) 0 := by
    simp (discharger := omega) only [tls13_checked_bitset_reset_word_typed, dT, reduceDIte, BN]
  dsimp only; rw [hs1]
  exact And.intro (alien_i64Len_set st _ 0) (And.intro (alien_i64Ref_set_same st _ 0 (by omega) (by omega))
    fun j hj0 hne => alien_i64Ref_set_ne st _ j 0 (by omega) hj0 hne)
theorem tls13_seen_make_empty : ScratchZero tls13_checked_tls13_seen_make_typed /\ aI64VecLenTyped
    tls13_checked_tls13_seen_make_typed = 2187 /\ (forall e, 0 <= e -> e <= 65535 ->
    tls13_checked_tls13_seen_has_p_typed tls13_checked_tls13_seen_make_typed e = false) := by
  -- `rw`, not `exact`: a changed size then fails at once instead of unfolding the vector until recursion runs out
  have hlen : aI64VecLenTyped tls13_checked_tls13_seen_make_typed = 2187 := by
    unfold tls13_checked_tls13_seen_make_typed; rw [alien_i64Len_make 2187 0 (by omega)]
  have href : forall i, 0 <= i -> i < 2187 -> aI64VecRefTyped tls13_checked_tls13_seen_make_typed i = 0 :=
    fun i h0 h1 => by unfold tls13_checked_tls13_seen_make_typed; rw [alien_i64Ref_make 2187 0 i h0 h1]
  have hz : ScratchZero tls13_checked_tls13_seen_make_typed :=
    And.intro (by omega) fun i h0 h1 => href i (by omega) h1
  refine And.intro hz (And.intro hlen fun e he0 he1 => ?_); unfold tls13_checked_tls13_seen_has_p_typed
  rw [bitset_has_eval _ 1 e (scratchZero_to_sliceU60 hz (by omega) (by omega)) he0 he1,
    href (1 + e / 60) (by omega) (by omega)]; simp
private theorem seen_clear_loop_props (m : Nat) : forall (s : List Int) (i : Int), 0 <= i -> i + (m : Int)
    <= aI64VecLenTyped s -> let w := tls13_checked_seen_clear_loop_typed s i (m : Int) (by omega); aI64VecLenTyped w =
    aI64VecLenTyped s /\ (forall j, 0 <= j -> j < i -> aI64VecRefTyped w j = aI64VecRefTyped s j) /\
    (forall j, i <= j -> j < i + (m : Int) -> aI64VecRefTyped w j = 0) := by
  induction m with
  | zero => intro s i hi0 hfit; rw [tls13_checked_seen_clear_loop_typed]; simp; omega
  | succ m ih =>
    intro s i hi0 hfit; rw [tls13_checked_seen_clear_loop_typed]
    simp (discharger := omega) only [dF, dT, reduceDIte, BN, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
    have hrec := ih (aI64VecSetTyped s i 0) (i + 1) (by omega) (by rw [alien_i64Len_set]; omega)
    refine And.intro (by rw [hrec.1, alien_i64Len_set]) (And.intro (fun j hj0 hj1 => ?_) fun j hj0 hj1 => ?_)
    . rw [hrec.2.1 j hj0 (by omega), alien_i64Ref_set_ne s i j 0 hi0 hj0 (by omega)]
    . by_cases heq : j = i
      . subst heq; rw [hrec.2.1 j hi0 (by omega), alien_i64Ref_set_same s j 0 hi0 (by omega)]
      . exact hrec.2.2 j (by omega) (by omega)
theorem tls13_seen_clear_empty (st : List Int) (hlen : 2187 <= aI64VecLenTyped st)
    : let c := tls13_checked_tls13_seen_clear_typed st; ScratchZero c /\ aI64VecLenTyped c = aI64VecLenTyped st /\
    (forall e, 0 <= e -> e <= 65535 -> tls13_checked_tls13_seen_has_p_typed c e = false) := by
  have hc : tls13_checked_tls13_seen_clear_typed st =
      tls13_checked_seen_clear_loop_typed st 0 (2187 : Nat) (by omega) := by
    simp (discharger := omega) only [tls13_checked_tls13_seen_clear_typed, dT, reduceDIte]; rfl
  dsimp only; rw [hc]; have hp := seen_clear_loop_props 2187 st 0 (by omega) (by omega)
  have hz : ScratchZero (tls13_checked_seen_clear_loop_typed st 0 (2187 : Nat) (by omega)) :=
    And.intro (by rw [hp.1]; exact hlen) fun i h0 h1 => hp.2.2 i (by omega) (by omega)
  refine And.intro hz (And.intro hp.1 fun e he0 he1 => ?_); unfold tls13_checked_tls13_seen_has_p_typed
  rw [bitset_has_eval _ 1 e (scratchZero_to_sliceU60 hz (by omega) (by omega)) he0 he1,
    hp.2.2 (1 + e / 60) (by omega) (by omega)]; simp
theorem tls13_seen_set_has_exact (st : List Int) (e1 : Int) (hinv : SliceWordsU60 st 1) (he1 : 0 <= e1 /\ e1 <= 65535) :
    let s1 := tls13_checked_tls13_seen_set_typed st e1; SliceWordsU60 s1 1 /\ aI64VecLenTyped s1 = aI64VecLenTyped st /\
    tls13_checked_tls13_seen_has_p_typed s1 e1 = true /\ (forall e2, 0 <= e2 -> e2 <= 65535 -> Ne e2 e1 ->
    tls13_checked_tls13_seen_has_p_typed s1 e2 = tls13_checked_tls13_seen_has_p_typed st e2) /\ (forall bad, (bad < 0 \/
    bad > 65535) -> tls13_checked_tls13_seen_has_p_typed s1 bad = true) /\ (forall small e, aI64VecLenTyped small < 2187
    -> tls13_checked_tls13_seen_has_p_typed small e = true) := by
  have hp := bitset_set_props st 1 e1 hinv he1
  refine And.intro hp.1 (And.intro hp.2.1 (And.intro hp.2.2.1 (And.intro hp.2.2.2.1 (And.intro
    (fun bad hbad => ?_) fun small e hsm => ?_)))) <;>
    simp (discharger := omega) only [tls13_checked_tls13_seen_has_p_typed, tls13_checked_bitset_has_p_typed, dT,
      dF, reduceDIte] <;> (try split) <;> (try split) <;> first | rfl | omega
theorem tls13_bitset_groups_exact (st : List Int) (g1 : Int) (hinv : SliceWordsU60 st 1094) (hg1 : 0 <= g1 /\ g1 <=
    65535) : let s1 := tls13_checked_bitset_set_typed st 1094 g1; SliceWordsU60 s1 1094 /\ aI64VecLenTyped s1 =
    aI64VecLenTyped st /\ tls13_checked_bitset_has_p_typed s1 1094 g1 = true /\ (forall g2, 0 <= g2 -> g2 <= 65535 -> Ne
    g2 g1 -> tls13_checked_bitset_has_p_typed s1 1094 g2 = tls13_checked_bitset_has_p_typed st 1094 g2) /\ (forall j, 1
    <= j -> j < 1094 -> aI64VecRefTyped s1 j = aI64VecRefTyped st j) := by
  -- `bitset-set` is unfolded here, not in a lemma, so a change to it fails this theorem itself
  have hs1 : tls13_checked_bitset_set_typed st 1094 g1 = aI64VecSetTyped st (1094 + g1 / 60)
      (tls13_checked_bit60_set_typed (aI64VecRefTyped st (1094 + g1 / 60)) (g1 % 60)) := by
    have hl := hinv.1
    have hold := hinv.2.2.2 (1094 + g1 / 60) (by omega) (by omega)
    have hbit := bit60_set_props (aI64VecRefTyped st (1094 + g1 / 60)) (g1 % 60) hold.1 hold.2 (by omega) (by omega)
    simp (discharger := omega) only [tls13_checked_bitset_set_typed, dT, reduceDIte, BN]
  have hp := bitset_set_props_of_eq st 1094 g1 hinv hg1 hs1
  exact And.intro hp.1 (And.intro hp.2.1 (And.intro hp.2.2.1 (And.intro hp.2.2.2.1
    fun j hj0 hj1 => hp.2.2.2.2 j (by omega) (by omega))))
/-! ## Section 3: Independent RFC 8446 Section 5.1 / 5.2 Record & Stream Specification -/
/-- RFC 8446 Section 5.1/5.2 single-record spec: handshake (`22`) accepts legacy versions `769..771` (Appendix D);
    CCS (`20`), Alert (`21`), ApplicationData (`23`) require canonical `0x0303` (`771`). -/
def Tls13ValidRecord (buf : List Int) (pos next : Int) : Prop := 0 <= pos /\ pos + 5 <= next /\ next <= aU8VecLenTyped
  buf /\ let ctype := aU8VecRefTyped buf pos;
  let ver := aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2);
  let rlen := aU8VecRefTyped buf (pos + 3) * 256 + aU8VecRefTyped buf (pos + 4); next = pos + 5 + rlen /\ ((ctype = 20
  /\ ver = 771 /\ rlen = 1 /\ aU8VecRefTyped buf (pos + 5) = 1) \/ (ctype = 21 /\ ver = 771 /\ rlen = 2 /\
  (aU8VecRefTyped buf (pos + 5) = 1 \/ aU8VecRefTyped buf (pos + 5) = 2)) \/ (ctype = 22 /\ 1 <= rlen /\ rlen <= 16384
  /\ 769 <= ver /\ ver <= 771) \/ (ctype = 23 /\ ver = 771 /\ 1 <= rlen /\ rlen <= 16640))
/-- Independent RFC 8446 record-stream inductive specification. -/
inductive Tls13ValidRecordStream (buf : List Int) : Int -> Int -> Prop where
  | nil (p : Int) : Tls13ValidRecordStream buf p p
  | cons (p mid end_v : Int) : Tls13ValidRecord buf p mid -> mid <= end_v -> Tls13ValidRecordStream buf mid end_v ->
      Tls13ValidRecordStream buf p end_v
theorem tls13_validate_record_bad_ctype_err (buf : List Int) (pos end_v : Int) (hbounds : 0 <= pos /\ pos + 5 <= end_v
    /\ end_v <= aU8VecLenTyped buf) (hbad : tls13_checked_tls13_record_type_valid_p_typed (aU8VecRefTyped buf pos) =
    false) : tls13_checked_tls13_validate_record_typed buf pos end_v = -2 := by
  delta tls13_checked_tls13_validate_record_typed; dsimp only
  rw [dF (by simp only [BN]; omega), dF (by omega), get_u8_eq buf pos (by omega) (by omega), dT (by rw [hbad]; rfl)]
theorem tls13_validate_record_iff_rfc8446 (buf : List Int) (pos end_v next : Int) (hbounds : 0 <= pos /\ pos <= end_v /\
    end_v <= aU8VecLenTyped buf) : (tls13_checked_tls13_validate_record_typed buf pos end_v = next /\ next > pos) <->
    (Tls13ValidRecord buf pos next /\ next <= end_v) := by
  unfold Tls13ValidRecord; delta tls13_checked_tls13_validate_record_typed; dsimp only
  by_cases h1 : pos < 0 \/ end_v < 0 \/ pos > end_v \/ end_v > aU8VecLenTyped buf
  . rw [dT (by simp only [BN]; omega)]; omega
  by_cases h2 : end_v - pos < 5
  . rw [dF (by simp only [BN]; omega), dT h2]; omega
  rw [dF (by simp only [BN]; omega), dF h2, get_u8_eq buf pos (by omega) (by omega),
    get_u16be_eq buf (pos + 1) (by omega) (by omega), get_u16be_eq buf (pos + 3) (by omega) (by omega),
    show pos + 1 + 1 = pos + 2 by omega, show pos + 3 + 1 = pos + 4 by omega]
  generalize aU8VecRefTyped buf pos = ct; generalize aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos +
      2) = v
  generalize aU8VecRefTyped buf (pos + 3) * 256 + aU8VecRefTyped buf (pos + 4) = rl; have := get_u8_eq buf (pos + 5)
  simp only [BN, tls13_checked_tls13_record_type_valid_p_typed, Int.add_assoc, Int.reduceAdd, dite_eq_ite] at *
  rcases (show ct = 20 \/ ct = 21 \/ ct = 22 \/ ct = 23 \/ Not (ct = 20 \/ ct = 21 \/ ct = 22 \/ ct = 23) by omega)
    with h | h | h | h | h <;> (try simp only [not_or] at h) <;> simp only [h, Int.reduceEq, reduceIte, ne_eq,
      not_or, not_true_eq_false, not_false_eq_true, true_and, and_true, false_and, and_false, true_or, or_true,
      false_or, or_false, iff_false] <;> (repeat' split) <;> omega
theorem tls13_validate_record_ccs_exact (buf : List Int) (pos end_v : Int)
    (hbounds : 0 <= pos /\ pos + 5 <= end_v /\ end_v <= aU8VecLenTyped buf) (hct : aU8VecRefTyped buf pos = 20)
    : (tls13_checked_tls13_validate_record_typed buf pos end_v = pos + 6) <->
    (aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2) = 771 /\ aU8VecRefTyped buf (pos + 3)
    * 256 + aU8VecRefTyped buf (pos + 4) = 1 /\ pos + 6 <= end_v /\ aU8VecRefTyped buf (pos + 5) = 1) := by
  -- the record validator is unfolded here, not through the RFC 8446 iff, so a change to it fails this theorem
  delta tls13_checked_tls13_validate_record_typed; dsimp only
  rw [dF (by simp only [BN]; omega), dF (by omega), get_u8_eq buf pos (by omega) (by omega),
    get_u16be_eq buf (pos + 1) (by omega) (by omega), get_u16be_eq buf (pos + 3) (by omega) (by omega),
    show pos + 1 + 1 = pos + 2 by omega, show pos + 3 + 1 = pos + 4 by omega, hct]
  generalize aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2) = v
  generalize aU8VecRefTyped buf (pos + 3) * 256 + aU8VecRefTyped buf (pos + 4) = rl
  have h5 : pos + 6 <= end_v -> tls13_checked_get_u8_typed buf (pos + 5) = aU8VecRefTyped buf (pos + 5) :=
    fun h => get_u8_eq buf (pos + 5) (by omega) (by omega)
  simp only [BN, tls13_checked_tls13_record_type_valid_p_typed, Int.add_assoc, Int.reduceAdd, dite_eq_ite,
    Int.reduceEq, decide_true, decide_false, Bool.or_self, Bool.or_false, Bool.false_or, Bool.true_or,
    Bool.or_true, Bool.not_true, Bool.false_eq_true, reduceIte]
  by_cases h6 : pos + 6 <= end_v
  . rw [h5 h6]; (repeat' split) <;> refine Iff.intro (fun h => ?_) (fun h => ?_) <;> omega
  . (repeat' split) <;> refine Iff.intro (fun h => ?_) (fun h => ?_) <;> omega
theorem tls13_validate_record_alert_exact (buf : List Int) (pos end_v : Int) (hbounds : 0 <= pos /\ pos + 5 <= end_v /\
    end_v <= aU8VecLenTyped buf) (hct : aU8VecRefTyped buf pos = 21) : (tls13_checked_tls13_validate_record_typed buf
    pos end_v = pos + 7) <-> (aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2) = 771 /\ aU8VecRefTyped
    buf (pos + 3) * 256 + aU8VecRefTyped buf (pos + 4) = 2 /\ pos + 7 <= end_v /\ (aU8VecRefTyped buf (pos + 5) = 1 \/
    aU8VecRefTyped buf (pos + 5) = 2)) := by
  -- the record validator is unfolded here, not through the RFC 8446 iff, so a change to it fails this theorem
  delta tls13_checked_tls13_validate_record_typed; dsimp only
  rw [dF (by simp only [BN]; omega), dF (by omega), get_u8_eq buf pos (by omega) (by omega),
    get_u16be_eq buf (pos + 1) (by omega) (by omega), get_u16be_eq buf (pos + 3) (by omega) (by omega),
    show pos + 1 + 1 = pos + 2 by omega, show pos + 3 + 1 = pos + 4 by omega, hct]
  generalize aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2) = v
  generalize aU8VecRefTyped buf (pos + 3) * 256 + aU8VecRefTyped buf (pos + 4) = rl
  have h5 : pos + 6 <= end_v -> tls13_checked_get_u8_typed buf (pos + 5) = aU8VecRefTyped buf (pos + 5) :=
    fun h => get_u8_eq buf (pos + 5) (by omega) (by omega)
  simp only [BN, tls13_checked_tls13_record_type_valid_p_typed, Int.add_assoc, Int.reduceAdd, dite_eq_ite,
    Int.reduceEq, decide_true, decide_false, Bool.or_self, Bool.or_false, Bool.false_or, Bool.true_or,
    Bool.or_true, Bool.not_true, Bool.false_eq_true, reduceIte]
  by_cases h6 : pos + 6 <= end_v
  . rw [h5 h6]; (repeat' split) <;> refine Iff.intro (fun h => ?_) (fun h => ?_) <;> omega
  . (repeat' split) <;> refine Iff.intro (fun h => ?_) (fun h => ?_) <;> omega
/-- RFC 8446 record-layer exact return codes: `-1` bounds, `-2` content_type, `-3` legacy_record_version,
    `-4` record length, `-5` CCS payload byte or Alert level. -/
def Tls13RecordExpectedRc (buf : List Int) (pos end_v : Int) : Int := if pos < 0 \/ end_v < 0 \/ pos > end_v \/ end_v >
  aU8VecLenTyped buf \/ end_v - pos < 5 then -1 else let ctype := aU8VecRefTyped buf pos;
  let ver := aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2);
  let rlen := aU8VecRefTyped buf (pos + 3) * 256 + aU8VecRefTyped buf (pos + 4); if Not (ctype = 20 \/ ctype = 21 \/
  ctype = 22 \/ ctype = 23) then -2 else if rlen > end_v - (pos + 5) then -1 else if ctype = 20 then if Ne ver 771 then
  -3 else if Ne rlen 1 then -4 else if Ne (aU8VecRefTyped buf (pos + 5)) 1 then -5 else pos + 6 else if ctype = 21 then
  if Ne ver 771 then -3 else if Ne rlen 2 then -4 else if aU8VecRefTyped buf (pos + 5) = 1 \/ aU8VecRefTyped buf (pos +
  5) = 2 then pos + 7 else -5 else if ctype = 22 then if rlen < 1 \/ rlen > 16384 then -4 else if 769 <= ver /\ ver <=
  771 then pos + 5 + rlen else -3 else if Ne ver 771 then -3 else if rlen < 1 \/ rlen > 16640 then -4 else pos + 5 +
  rlen
theorem tls13_validate_record_err_exact (buf : List Int) (pos end_v : Int)
    : tls13_checked_tls13_validate_record_typed buf pos end_v = Tls13RecordExpectedRc buf pos end_v := by
  unfold Tls13RecordExpectedRc; delta tls13_checked_tls13_validate_record_typed; dsimp only
  by_cases h1 : pos < 0 \/ end_v < 0 \/ pos > end_v \/ end_v > aU8VecLenTyped buf
  . rw [iT (by omega), dT (by simp only [BN]; omega)]
  by_cases h2 : end_v - pos < 5
  . rw [iT (by omega), dF (by simp only [BN]; omega), dT h2]
  rw [iF (by omega), dF (by simp only [BN]; omega), dF h2, get_u8_eq buf pos (by omega) (by omega),
    get_u16be_eq buf (pos + 1) (by omega) (by omega), get_u16be_eq buf (pos + 3) (by omega) (by omega),
    show pos + 1 + 1 = pos + 2 by omega, show pos + 3 + 1 = pos + 4 by omega]
  generalize aU8VecRefTyped buf pos = ct; generalize aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos +
      2) = v
  generalize aU8VecRefTyped buf (pos + 3) * 256 + aU8VecRefTyped buf (pos + 4) = rl; have := get_u8_eq buf (pos + 5)
  simp only [BN, tls13_checked_tls13_record_type_valid_p_typed, Int.add_assoc, Int.reduceAdd, dite_eq_ite] at *
  rcases (show ct = 20 \/ ct = 21 \/ ct = 22 \/ ct = 23 \/ Not (ct = 20 \/ ct = 21 \/ ct = 22 \/ ct = 23) by omega)
    with h | h | h | h | h <;> (try simp only [not_or] at h) <;> simp only [h, Int.reduceEq, reduceIte, ne_eq,
      not_or, not_true_eq_false, not_false_eq_true, true_and, and_true, false_and, and_false, true_or, or_true,
      false_or, or_false, iff_false] <;> (repeat' split) <;> omega
private theorem rec_neg_or_ok (buf : List Int) (pos end_v : Int) : tls13_checked_tls13_validate_record_typed buf pos
    end_v < 0 \/ tls13_checked_tls13_validate_record_typed buf pos end_v > pos := by
  rw [tls13_validate_record_err_exact]; unfold Tls13RecordExpectedRc; dsimp only
  by_cases hb : pos < 0 \/ end_v < 0 \/ pos > end_v \/ end_v > aU8VecLenTyped buf \/ end_v - pos < 5
  . rw [iT hb]; omega
  rw [iF hb]; have := alien_u8Ref_bounds buf (pos + 3); have := alien_u8Ref_bounds buf (pos + 4)
  generalize aU8VecRefTyped buf pos = ct; generalize aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos +
      2) = v
  generalize aU8VecRefTyped buf (pos + 3) * 256 + aU8VecRefTyped buf (pos + 4) = rl
  rcases (show ct = 20 \/ ct = 21 \/ ct = 22 \/ ct = 23 \/ Not (ct = 20 \/ ct = 21 \/ ct = 22 \/ ct = 23) by omega)
    with h | h | h | h | h <;> (try simp only [not_or] at h) <;> simp only [h, Int.reduceEq, reduceIte, ne_eq,
      not_or, not_true_eq_false, not_false_eq_true, true_and, and_true, false_and, and_false, true_or, or_true,
      false_or, or_false, iff_false] <;> (repeat' split) <;> omega
theorem tls13_validate_record_limits_exact (buf : List Int) (pos end_v : Int) (hbounds : 0 <= pos /\ pos + 5 <= end_v /\
    end_v <= aU8VecLenTyped buf) : let ctype := aU8VecRefTyped buf pos;
    let ver := aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2);
    let rlen := aU8VecRefTyped buf (pos + 3) * 256 + aU8VecRefTyped buf (pos + 4); ((ctype = 22 /\ (rlen = 0 \/ rlen >
    16384 \/ ver < 769 \/ ver > 771)) -> tls13_checked_tls13_validate_record_typed buf pos end_v < 0) /\ ((ctype = 23 /\
    (Ne ver 771 \/ rlen = 0 \/ rlen > 16640)) -> tls13_checked_tls13_validate_record_typed buf pos end_v < 0) := by
  -- the record validator is unfolded here, not through the RFC 8446 iff, so a change to it fails this theorem
  intro ctype ver rlen
  have hver : ver = aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2) := rfl
  have hrl : rlen = aU8VecRefTyped buf (pos + 3) * 256 + aU8VecRefTyped buf (pos + 4) := rfl
  have hct : ctype = aU8VecRefTyped buf pos := rfl
  delta tls13_checked_tls13_validate_record_typed; dsimp only
  rw [dF (by simp only [BN]; omega), dF (by omega), get_u8_eq buf pos (by omega) (by omega),
    get_u16be_eq buf (pos + 1) (by omega) (by omega), get_u16be_eq buf (pos + 3) (by omega) (by omega),
    show pos + 1 + 1 = pos + 2 by omega, show pos + 3 + 1 = pos + 4 by omega, <- hct, <- hver, <- hrl]
  clear hver hrl hct
  refine And.intro (fun hc => ?_) (fun hc => ?_) <;> have hc2 := hc.2 <;> rw [hc.1] <;>
    simp only [BN, tls13_checked_tls13_record_type_valid_p_typed, Int.add_assoc, Int.reduceAdd, dite_eq_ite,
      Int.reduceEq, decide_true, decide_false, Bool.or_self, Bool.or_false, Bool.false_or, Bool.true_or,
      Bool.or_true, Bool.not_true, Bool.false_eq_true, reduceIte] <;>
    (repeat' split) <;> omega
private theorem record_stream_loop_sound (m : Nat) : forall (buf : List Int) (pos end_v : Int), 0 <= pos ->
    pos <= end_v -> end_v <= aU8VecLenTyped buf -> tls13_checked_record_stream_loop_typed buf pos end_v (m : Int)
    (by omega) = end_v -> Tls13ValidRecordStream buf pos end_v := by
  induction m with
  | zero =>
    intro buf pos end_v hp0 hpe he heq; rw [tls13_checked_record_stream_loop_typed] at heq; by_cases hdone : pos = end_v
    . subst hdone; exact Tls13ValidRecordStream.nil pos
    . simp only [hdone, dF, dT, reduceDIte, show ((0 : Nat) : Int) <= 0 by omega] at heq; omega
  | succ m ih =>
    intro buf pos end_v hp0 hpe he heq; rw [tls13_checked_record_stream_loop_typed] at heq; by_cases hdone : pos = end_v
    . subst hdone; exact Tls13ValidRecordStream.nil pos
    have hrec := tls13_validate_record_iff_rfc8446 buf pos end_v (tls13_checked_tls13_validate_record_typed buf pos
        end_v) (by omega)
    simp (discharger := omega) only [hdone, dF, reduceDIte, BN,
        show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega] at heq
    split at heq
    . split at heq <;> omega
    . have hr := hrec.1 (And.intro rfl (by omega))
      exact Tls13ValidRecordStream.cons pos _ end_v hr.1 hr.2 (ih buf _ end_v (by omega) (by omega) he heq)
theorem tls13_validate_record_stream_sound (buf : List Int) (pos end_v : Int) (hend : 0 <= end_v)
    : tls13_checked_tls13_validate_record_stream_typed buf pos end_v = end_v -> 0 <= pos /\ pos < end_v /\
    end_v <= aU8VecLenTyped buf /\ Tls13ValidRecordStream buf pos end_v := by
  intro heq; by_cases hbad : pos < 0 \/ end_v < 0 \/ pos >= end_v \/ end_v > aU8VecLenTyped buf
  . simp (discharger := omega) only [tls13_checked_tls13_validate_record_stream_typed, dT, reduceDIte, BN] at heq; omega
  simp (discharger := omega) only [tls13_checked_tls13_validate_record_stream_typed, dF, reduceDIte, BN] at heq
  have hm : ((end_v - pos).toNat : Int) = end_v - pos := by omega
  exact And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (record_stream_loop_sound (end_v - pos).toNat
    buf pos end_v (by omega) (by omega) (by omega) (by simpa only [hm] using heq))))
theorem tls13_valid_records_fail_closed_and_sound (buf : List Int) (off n : Int) : ((off < 0 \/ n <= 0 \/ off >
    aU8VecLenTyped buf \/ n > aU8VecLenTyped buf - off) -> tls13_checked_tls13_valid_records_p_typed buf off n = false)
    /\ (tls13_checked_tls13_valid_records_p_typed buf off n = true -> 0 <= off /\ 0 < n /\ off + n <= aU8VecLenTyped buf
    /\ Tls13ValidRecordStream buf off (off + n)) := by
  refine And.intro (fun hbad => ?_) (fun hok => ?_)
  . simp (discharger := omega) only [tls13_checked_tls13_valid_records_p_typed, dF, reduceDIte, BN]
  . by_cases hg : 0 <= off /\ 0 < n /\ off <= aU8VecLenTyped buf /\ n <= aU8VecLenTyped buf - off
    . simp (discharger := omega) only [tls13_checked_tls13_valid_records_p_typed, dT, reduceDIte, BN] at hok
      have hs := tls13_validate_record_stream_sound buf off (off + n) (by omega) hok
      exact And.intro hg.1 (And.intro hg.2.1 (And.intro (by omega) hs.2.2.2))
    . simp (discharger := omega) only [tls13_checked_tls13_valid_records_p_typed, dF, reduceDIte, BN] at hok
/-! ## Section 4: Independent RFC 8446 Section 4.2 Context-Aware Extension Specs & Sparse Reset -/
/-- RFC 6066 Section 3 CH SNI: exactly ONE `host_name (0)` entry, length `1..255`, printable non-space ASCII,
    no trailing dot. -/
def Tls13ValidSni (buf : List Int) (dstart dend : Int) : Prop := 0 <= dstart /\ dstart + 6 <= dend /\
  dend <= aU8VecLenTyped buf /\ let llen := aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1);
  let hlen := aU8VecRefTyped buf (dstart + 3) * 256 + aU8VecRefTyped buf (dstart + 4); aU8VecRefTyped buf (dstart + 2)
  = 0 /\ 1 <= hlen /\ hlen <= 255 /\ 3 + hlen = llen /\ dstart + 5 + hlen = dend /\ Ne (aU8VecRefTyped buf (dend - 1))
  46 /\ (forall i, dstart + 5 <= i -> i < dend -> 33 <= aU8VecRefTyped buf i /\ aU8VecRefTyped buf i <= 126)
/-- Independent RFC 7301 ALPN protocol-name list inductive specification (ClientHello). -/
inductive Tls13ValidAlpnEntries (buf : List Int) : Int -> Int -> Prop where
  | nil (p : Int) : Tls13ValidAlpnEntries buf p p
  | cons (p plen end_v : Int) : 0 <= p -> p + 1 + plen <= end_v -> end_v <= aU8VecLenTyped buf -> aU8VecRefTyped buf p =
      plen -> 1 <= plen -> Tls13ValidAlpnEntries buf (p + 1 + plen) end_v -> Tls13ValidAlpnEntries buf p end_v
/-- Independent RFC 7301 Section 3.1 EncryptedExtensions ALPN specification: exactly ONE non-empty protocol. -/
def Tls13ValidAlpnSingle (buf : List Int) (dstart dend : Int) : Prop := 0 <= dstart /\ dstart + 4 <= dend /\
  dend <= aU8VecLenTyped buf /\ let llen := aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1);
  let plen := aU8VecRefTyped buf (dstart + 2); 1 <= plen /\ 1 + plen = llen /\ dstart + 2 + llen = dend
/-- Independent RFC 8446 Section 4.2.1 predicate: ClientHello `supported_versions` list contains `0x0304`. -/
def Tls13SvHasTls13 (buf : List Int) (p end_v : Int) : Prop := exists k : Int, 0 <= k /\ p + 2 * k + 2 <= end_v /\
  aU8VecRefTyped buf (p + 2 * k) * 256 + aU8VecRefTyped buf (p + 2 * k + 1) = 772
/-- Independent RFC 8446 Section 4.2.8 ClientHello KeyShareEntry list with NO duplicate named groups. -/
inductive Tls13ValidKeyShareChEntries (buf : List Int) : Int -> Int -> List Int -> Prop where
  | nil (p : Int) (seen : List Int) : Tls13ValidKeyShareChEntries buf p p seen
  | cons (p grp kxlen end_v : Int) (seen : List Int) : 0 <= p -> p + 4 + kxlen <= end_v -> end_v <= aU8VecLenTyped buf
      -> aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = grp -> aU8VecRefTyped buf (p + 2) * 256 +
      aU8VecRefTyped buf (p + 3) = kxlen -> 1 <= kxlen -> Not (Membership.mem seen grp) -> Tls13ValidKeyShareChEntries
      buf (p + 4 + kxlen) end_v (grp :: seen) -> Tls13ValidKeyShareChEntries buf p end_v seen
/-- Independent RFC 8446 Section 4.2.4 DistinguishedName list inductive specification (ClientHello). -/
inductive Tls13ValidCertAuthEntries (buf : List Int) : Int -> Int -> Prop where
  | nil (p : Int) : Tls13ValidCertAuthEntries buf p p
  | cons (p dlen end_v : Int) : 0 <= p -> p + 2 + dlen <= end_v -> end_v <= aU8VecLenTyped buf ->
      aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = dlen -> 1 <= dlen ->
      Tls13ValidCertAuthEntries buf (p + 2 + dlen) end_v -> Tls13ValidCertAuthEntries buf p end_v
/-- RFC 8446 Section 4.2.4 `certificate_authorities` (0x002f): `authorities<3..2^16-1>` covering
    the body exactly, each `DistinguishedName<1..2^16-1>`; the list is non-empty. -/
def Tls13ValidCertificateAuthorities (buf : List Int) (dstart dend : Int) : Prop := 0 <= dstart /\
  dstart + 2 <= dend /\ dend <= aU8VecLenTyped buf /\
  let llen := aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1); 3 <= llen /\
  dstart + 2 + llen = dend /\ Tls13ValidCertAuthEntries buf (dstart + 2) dend
/-- RFC 8446 Section 4.2 Table 1 extension contexts for all 22 TLS 1.3 IDs (unknown IDs in `0..65535` allowed). -/
def Tls13ExtAllowedInCtx (etype ctx : Int) : Prop := 0 <= etype /\ etype <= 65535 /\ 1 <= ctx /\ ctx <= 6 /\
  if etype = 0 \/ etype = 1 \/ etype = 10 \/ etype = 14 \/ etype = 15 \/ etype = 16 \/ etype = 19 \/
  etype = 20 then ctx = 1 \/ ctx = 4 else if etype = 5 \/ etype = 18 then ctx = 1 \/ ctx = 6 else if etype = 13 \/
  etype = 21 \/ etype = 45 \/ etype = 47 \/ etype = 49 \/ etype = 50 then ctx = 1 else if etype = 41 then ctx = 1 \/
  ctx = 2 else if etype = 42 then ctx = 1 \/ ctx = 4 \/ ctx = 5 else if etype = 43 \/ etype = 51 then ctx = 1 \/
  ctx = 2 \/ ctx = 3 else if etype = 44 then ctx = 1 \/ ctx = 3 else if etype = 48 then False else True
/-- Independent RFC 8446 Section 4.2.11 PskIdentity list inductive specification tracking entry count. -/
inductive Tls13ValidPskIdentities (buf : List Int) : Int -> Int -> Nat -> Prop where
  | nil (p : Int) : Tls13ValidPskIdentities buf p p 0
  | cons (p idlen end_v : Int) (n : Nat) : 0 <= p -> p + 6 + idlen <= end_v -> end_v <= aU8VecLenTyped buf ->
      aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = idlen -> 1 <= idlen ->
      Tls13ValidPskIdentities buf (p + 6 + idlen) end_v n -> Tls13ValidPskIdentities buf p end_v (n + 1)
/-- Independent RFC 8446 Section 4.2.11 PskBinderEntry list inductive specification tracking entry count. -/
inductive Tls13ValidPskBinders (buf : List Int) : Int -> Int -> Nat -> Prop where
  | nil (p : Int) : Tls13ValidPskBinders buf p p 0
  | cons (p klen end_v : Int) (n : Nat) : 0 <= p -> p + 1 + klen <= end_v -> end_v <= aU8VecLenTyped buf ->
      aU8VecRefTyped buf p = klen -> 32 <= klen -> Tls13ValidPskBinders buf (p + 1 + klen) end_v n ->
      Tls13ValidPskBinders buf p end_v (n + 1)
/-- RFC 8446 Section 4.2.11 `pre_shared_key`: `ctx = 2` (SH) exact 2-byte `selected_identity`; `ctx = 1` (CH)
    `OfferedPsks` with `identities<7..2^16-1>`, `binders<33..2^16-1>`, and `ic = bc >= 1`. -/
def Tls13ValidPsk (buf : List Int) (dstart dend ctx : Int) : Prop := 0 <= dstart /\ dstart <= dend /\
  dend <= aU8VecLenTyped buf /\ if ctx = 2 then dend - dstart = 2 else if ctx = 1 then dstart + 4 <= dend /\
  let ilen := aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1); let istart := dstart + 2;
  let bstart := istart + ilen; 7 <= ilen /\ bstart + 2 <= dend /\
  let blen := aU8VecRefTyped buf bstart * 256 + aU8VecRefTyped buf (bstart + 1); 33 <= blen /\
  bstart + 2 + blen = dend /\ exists k : Nat, 1 <= k /\ Tls13ValidPskIdentities buf istart bstart k /\
  Tls13ValidPskBinders buf (bstart + 2) dend k else False
/-- RFC 8446 Section 4.2 context-aware extension payload spec (`ctx`: 1=CH, 2=SH, 3=HRR, 4=EE, 5=NST, 6=CertEntry). -/
def Tls13ValidExtension (buf : List Int) (etype dstart dend ctx : Int) : Prop := Tls13ExtAllowedInCtx etype ctx /\ 0 <=
  dstart /\ dstart <= dend /\ dend <= aU8VecLenTyped buf /\ if etype = 0 then if ctx = 1 then Tls13ValidSni buf dstart
  dend else if ctx = 4 then dstart = dend else False else if etype = 13 then ctx = 1 /\ dstart + 2 <= dend /\
  let llen := aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1); 2 <= llen /\ llen <= 65534 /\ llen % 2
  = 0 /\ dstart + 2 + llen = dend else if etype = 16 then if ctx = 1 then dstart + 2 <= dend /\
  let llen := aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1); 1 <= llen /\ dstart + 2 + llen = dend
  /\ Tls13ValidAlpnEntries buf (dstart + 2) dend else if ctx = 4 then Tls13ValidAlpnSingle buf dstart dend else False
  else if etype = 41 then Tls13ValidPsk buf dstart dend ctx else if etype = 43 then if ctx = 1 then dstart + 1 <= dend
  /\ let llen := aU8VecRefTyped buf dstart; 2 <= llen /\ llen <= 254 /\ llen % 2 = 0 /\ dstart + 1 + llen = dend /\
  Tls13SvHasTls13 buf (dstart + 1) dend else if ctx = 2 \/ ctx = 3 then dend - dstart = 2 /\ aU8VecRefTyped buf dstart *
  256 + aU8VecRefTyped buf (dstart + 1) = 772 else False else if etype = 51 then if ctx = 1 then dstart + 2 <= dend /\
  let llen := aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1); dstart + 2 + llen = dend /\
  Tls13ValidKeyShareChEntries buf (dstart + 2) dend [] else if ctx = 2 then dend - dstart >= 5 /\
  let kxlen := aU8VecRefTyped buf (dstart + 2) * 256 + aU8VecRefTyped buf (dstart + 3); 1 <= kxlen /\ dstart + 4 + kxlen
  = dend else if ctx = 3 then dend - dstart = 2 else False else if etype = 42 then if ctx = 5 then dend - dstart = 4
  else dend - dstart = 0 else if etype = 44 then (ctx = 1 \/ ctx = 3) /\ dstart + 2 <= dend /\
  let llen := aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1); 1 <= llen /\
  dstart + 2 + llen = dend else if etype = 45 then ctx = 1 /\ dstart + 1 <= dend /\
  let llen := aU8VecRefTyped buf dstart; 1 <= llen /\ dstart + 1 + llen = dend else if etype = 49 then ctx = 1 /\
  dend - dstart = 0 else if etype = 10 then (ctx = 1 \/ ctx = 4) /\ dstart + 2 <= dend /\
  let llen := aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1); 2 <= llen /\ llen <= 65534 /\
  llen % 2 = 0 /\ dstart + 2 + llen = dend else if etype = 47 then ctx = 1 /\
  Tls13ValidCertificateAuthorities buf dstart dend else if etype = 50 then ctx = 1 /\ dstart + 2 <= dend /\
  let llen := aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1); 2 <= llen /\ llen <= 65534 /\
  llen % 2 = 0 /\ dstart + 2 + llen = dend else True
/-- RFC 8446 extension vector: no duplicates, context-aware bodies, CH `pre_shared_key` (0x0029) MUST be last,
    and CH/SH/HRR (`ctx <= 3`) MUST contain `supported_versions` (0x002b). -/
inductive Tls13ValidExtStream (buf : List Int) (ctx : Int) : Int -> Int -> List Int -> Bool -> Prop where
  | nil (p : Int) (seen : List Int) (hasSv : Bool) : (ctx <= 3 -> hasSv = true) ->
      Tls13ValidExtStream buf ctx p p seen hasSv
  | cons (p etype elen end_v : Int) (seen : List Int) (hasSv : Bool) : 0 <= p -> p + 4 + elen <= end_v -> end_v <=
      aU8VecLenTyped buf -> aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = etype -> aU8VecRefTyped buf (p +
      2) * 256 + aU8VecRefTyped buf (p + 3) = elen -> Not (Membership.mem seen etype) -> (ctx = 1 /\ etype = 41 -> p + 4
      + elen = end_v) -> Tls13ValidExtension buf etype (p + 4) (p + 4 + elen) ctx -> Tls13ValidExtStream buf ctx (p + 4
      + elen) end_v (etype :: seen) (hasSv || decide (etype = 43)) -> Tls13ValidExtStream buf ctx p end_v seen hasSv
private theorem hostname_bytes_loop_sound (m : Nat) : forall (buf : List Int) (p end_v : Int), 0 <= p -> p <= end_v ->
    end_v <= aU8VecLenTyped buf -> tls13_checked_hostname_bytes_loop_typed buf p end_v (m : Int) (by omega) = true ->
    forall i, p <= i -> i < end_v -> 33 <= aU8VecRefTyped buf i /\ aU8VecRefTyped buf i <= 126 := by
  induction m with
  | zero =>
    intro buf p end_v hp0 hpe he hok i hi0 hi1; rw [tls13_checked_hostname_bytes_loop_typed] at hok
    simp (discharger := omega) only [dF, reduceDIte, show ((0 : Nat) : Int) <= 0 by omega, dT,
      Bool.false_eq_true] at hok
  | succ m ih =>
    intro buf p end_v hp0 hpe he hok i hi0 hi1; rw [tls13_checked_hostname_bytes_loop_typed] at hok
    simp (discharger := omega) only [dF, reduceDIte, BN, get_u8_eq, tls13_checked_tls13_hostname_byte_p_typed,
      show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega] at hok
    split at hok
    . simp only [Bool.false_eq_true] at hok
    . by_cases hip : i = p
      . subst hip; omega
      . exact ih buf (p + 1) end_v (by omega) (by omega) he hok i (by omega) hi1
theorem tls13_validate_sni_sound (buf : List Int) (dstart dend : Int)
    : tls13_checked_tls13_validate_sni_typed buf dstart dend = true -> Tls13ValidSni buf dstart dend := by
  intro hok; unfold Tls13ValidSni
  by_cases hbad : dstart < 0 \/ dend < 0 \/ dstart > dend \/ dend > aU8VecLenTyped buf \/ dend - dstart < 6
  . simp (discharger := omega) only [tls13_checked_tls13_validate_sni_typed, dT, reduceDIte, BN] at hok
  simp (discharger := omega) only [tls13_checked_tls13_validate_sni_typed, dF, reduceDIte, BN, get_u8_eq, get_u16be_eq,
    Int.add_assoc, Int.reduceAdd] at hok
  repeat' split at hok
  all_goals (try simp only [Bool.false_eq_true] at hok)
  have hX : 0 <= aU8VecRefTyped buf (dstart + 3) * 256 + aU8VecRefTyped buf (dstart + 4) := by
    have := alien_u8Ref_bounds buf (dstart + 3); have := alien_u8Ref_bounds buf (dstart + 4); omega
  have hb := hostname_bytes_loop_sound (aU8VecRefTyped buf (dstart + 3) * 256 + aU8VecRefTyped buf (dstart + 4)).toNat
    buf (dstart + 5) dend (by omega) (by omega) (by omega) (by simpa only [Int.toNat_of_nonneg hX] using hok)
  dsimp only
  exact And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
    (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) hb))))))))
theorem tls13_validate_sig_algs_iff (buf : List Int) (dstart dend : Int) :
    tls13_checked_tls13_validate_sig_algs_typed buf dstart dend = true <->
      (0 <= dstart /\ dstart + 2 <= dend /\ dend <= aU8VecLenTyped buf /\
       let llen := aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1)
       2 <= llen /\ llen <= 65534 /\ llen % 2 = 0 /\ dstart + 2 + llen = dend) := by
  by_cases hbad : dstart < 0 \/ dend < 0 \/ dstart > dend \/ dend > aU8VecLenTyped buf \/ dend - dstart < 2
  . simp (discharger := omega) only [tls13_checked_tls13_validate_sig_algs_typed, dT, reduceDIte, BN, false_iff]; omega
  simp (discharger := omega) only [tls13_checked_tls13_validate_sig_algs_typed, dF, reduceDIte, BN, get_u16be_eq]; omega
theorem tls13_alpn_entries_loop_sound (m : Nat) : forall (buf : List Int) (p end_v : Int), 0 <= p -> p <= end_v ->
    end_v <= aU8VecLenTyped buf -> tls13_checked_alpn_entries_loop_typed buf p end_v (m : Int) (by omega) = true ->
    Tls13ValidAlpnEntries buf p end_v := by
  induction m with
  | zero =>
    intro buf p end_v hp0 hpe he hok; rw [tls13_checked_alpn_entries_loop_typed] at hok; by_cases hdone : p = end_v
    . subst hdone; exact Tls13ValidAlpnEntries.nil p
    . simp (discharger := omega) only [hdone, dF, dT, reduceDIte, Bool.false_eq_true] at hok
  | succ m ih =>
    intro buf p end_v hp0 hpe he hok; rw [tls13_checked_alpn_entries_loop_typed] at hok; by_cases hdone : p = end_v
    . subst hdone; exact Tls13ValidAlpnEntries.nil p
    simp (discharger := omega) only [hdone, dF, reduceDIte, BN, get_u8_eq,
      show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega] at hok
    split at hok
    . simp only [Bool.false_eq_true] at hok
    . exact Tls13ValidAlpnEntries.cons p _ end_v hp0 (by omega) he rfl (by omega)
        (ih buf _ end_v (by omega) (by omega) he hok)
theorem tls13_validate_alpn_sound (buf : List Int) (dstart dend : Int) : tls13_checked_tls13_validate_alpn_typed buf
    dstart dend = true -> 0 <= dstart /\ dstart + 2 <= dend /\ dend <= aU8VecLenTyped buf /\ 1 <= aU8VecRefTyped buf
    dstart * 256 + aU8VecRefTyped buf (dstart + 1) /\ dstart + 2 + (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf
    (dstart + 1)) = dend /\ Tls13ValidAlpnEntries buf (dstart + 2) dend := by
  intro hok; by_cases hbad : dstart < 0 \/ dend < 0 \/ dstart > dend \/ dend > aU8VecLenTyped buf \/ dend - dstart < 2
  . simp (discharger := omega) only [tls13_checked_tls13_validate_alpn_typed, dT, reduceDIte, BN] at hok
  simp (discharger := omega) only [tls13_checked_tls13_validate_alpn_typed, dF, reduceDIte, BN, get_u16be_eq] at hok
  split at hok
  . simp only [Bool.false_eq_true] at hok
  have hX : 0 <= aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1) := by
    have := alien_u8Ref_bounds buf dstart; have := alien_u8Ref_bounds buf (dstart + 1); omega
  exact And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
    (tls13_alpn_entries_loop_sound (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1)).toNat buf
    (dstart + 2) dend (by omega) (by omega) (by omega) (by simpa only [Int.toNat_of_nonneg hX] using hok))))))
theorem tls13_validate_alpn_single_iff (buf : List Int) (dstart dend : Int) :
    tls13_checked_tls13_validate_alpn_single_typed buf dstart dend = true <-> Tls13ValidAlpnSingle buf dstart dend := by
  unfold Tls13ValidAlpnSingle
  by_cases hbad : dstart < 0 \/ dend < 0 \/ dstart > dend \/ dend > aU8VecLenTyped buf \/ dend - dstart < 4
  . simp (discharger := omega) only [tls13_checked_tls13_validate_alpn_single_typed, dT, reduceDIte, BN, false_iff]
    omega
  simp (discharger := omega) only [tls13_checked_tls13_validate_alpn_single_typed, dF, reduceDIte, BN, get_u16be_eq,
    get_u8_eq]; omega
theorem tls13_cert_auth_entries_loop_sound (m : Nat) : forall (buf : List Int) (p end_v : Int), 0 <= p -> p <= end_v ->
    end_v <= aU8VecLenTyped buf -> tls13_checked_cert_auth_entries_loop_typed buf p end_v (m : Int) (by omega) = true ->
    Tls13ValidCertAuthEntries buf p end_v := by
  induction m with
  | zero =>
    intro buf p end_v hp0 hpe he hok; rw [tls13_checked_cert_auth_entries_loop_typed] at hok; by_cases hdone : p = end_v
    . subst hdone; exact Tls13ValidCertAuthEntries.nil p
    . simp (discharger := omega) only [hdone, dF, dT, reduceDIte, Bool.false_eq_true] at hok
  | succ m ih =>
    intro buf p end_v hp0 hpe he hok; rw [tls13_checked_cert_auth_entries_loop_typed] at hok; by_cases hdone : p = end_v
    . subst hdone; exact Tls13ValidCertAuthEntries.nil p
    by_cases h2 : p + 2 > end_v
    . simp (discharger := omega) only [hdone, h2, dF, dT, reduceDIte, BN, Bool.false_eq_true] at hok
    simp (discharger := omega) only [hdone, h2, dF, reduceDIte, BN, get_u16be_eq,
      show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega] at hok
    have := alien_u8Ref_bounds buf p; have := alien_u8Ref_bounds buf (p + 1)
    split at hok
    . simp only [Bool.false_eq_true] at hok
    . exact Tls13ValidCertAuthEntries.cons p _ end_v hp0 (by omega) he rfl (by omega)
        (ih buf _ end_v (by omega) (by omega) he hok)
theorem tls13_validate_certificate_authorities_sound (buf : List Int) (dstart dend : Int) :
    tls13_checked_tls13_validate_certificate_authorities_typed buf dstart dend = true ->
    Tls13ValidCertificateAuthorities buf dstart dend := by
  intro hok; unfold Tls13ValidCertificateAuthorities
  by_cases hbad : dstart < 0 \/ dend < 0 \/ dstart > dend \/ dend > aU8VecLenTyped buf \/ dend - dstart < 2
  . simp (discharger := omega) only [tls13_checked_tls13_validate_certificate_authorities_typed, dT, reduceDIte, BN] at hok
  simp (discharger := omega) only [tls13_checked_tls13_validate_certificate_authorities_typed, dF, reduceDIte, BN,
    get_u16be_eq] at hok
  split at hok
  . simp only [Bool.false_eq_true] at hok
  have hX : 0 <= aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1) := by
    have := alien_u8Ref_bounds buf dstart; have := alien_u8Ref_bounds buf (dstart + 1); omega
  exact And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
    (tls13_cert_auth_entries_loop_sound (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1)).toNat buf
    (dstart + 2) dend (by omega) (by omega) (by omega) (by simpa only [Int.toNat_of_nonneg hX] using hok))))))
private theorem sv_has_tls13_loop_iff (m : Nat) : forall (buf : List Int) (p end_v r : Int) (hr : r >= 0), r = (m : Int)
    -> 0 <= p -> p <= end_v -> end_v <= aU8VecLenTyped buf -> end_v - p <= 2 * r ->
    (tls13_checked_sv_has_tls13_loop_typed buf p end_v r hr = true <-> Tls13SvHasTls13 buf p end_v) := by
  unfold Tls13SvHasTls13; induction m with
  | zero =>
    intro buf p end_v r hr hrm hp0 hpe he hfuel; subst hrm; rw [tls13_checked_sv_has_tls13_loop_typed]
    simp (discharger := omega) only [dT, reduceDIte, Bool.false_eq_true, false_iff]
    intro h; cases h with | intro k hk => omega
  | succ m ih =>
    intro buf p end_v r hr hrm hp0 hpe he hfuel; subst hrm; rw [tls13_checked_sv_has_tls13_loop_typed]
    by_cases hge : p + 2 > end_v
    . simp (discharger := omega) only [dF, dT, reduceDIte, dite_eq_ite, ite_self, Bool.false_eq_true, false_iff]
      intro h; cases h with | intro k hk => omega
    simp (discharger := omega) only [dF, reduceDIte, get_u16be_eq]; split
    . exact Iff.intro (fun _ => Exists.intro 0 (by simp only [Int.mul_zero, Int.add_zero]; omega)) fun _ => rfl
    . rw [ih buf (p + 2) end_v _ _ (by omega) (by omega) (by omega) he (by omega)]
      refine Iff.intro (fun h => h.elim fun k hk => Exists.intro (k + 1) ?_) (fun h => h.elim fun k hk => ?_)
      . rw [show p + 2 * (k + 1) = p + 2 + 2 * k by omega]; omega
      . by_cases hk0 : k = 0
        . subst hk0; simp only [Int.mul_zero, Int.add_zero] at hk; omega
        . exact Exists.intro (k - 1) (by rw [show p + 2 + 2 * (k - 1) = p + 2 * k by omega]; omega)
theorem tls13_validate_supported_versions_iff (buf : List Int) (dstart dend ctx : Int) :
    tls13_checked_tls13_validate_supported_versions_typed buf dstart dend ctx = true <->
      (0 <= dstart /\ dstart <= dend /\ dend <= aU8VecLenTyped buf /\ if ctx = 1 then dstart + 1 <= dend /\
         let llen := aU8VecRefTyped buf dstart
         2 <= llen /\ llen <= 254 /\ llen % 2 = 0 /\ dstart + 1 + llen = dend /\ Tls13SvHasTls13 buf (dstart + 1) dend
       else if ctx = 2 \/ ctx = 3 then
         dend - dstart = 2 /\ aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1) = 772 else False) := by
  by_cases hbad : dstart < 0 \/ dend < 0 \/ dstart > dend \/ dend > aU8VecLenTyped buf
  . simp (discharger := omega) only [tls13_checked_tls13_validate_supported_versions_typed, dT, reduceDIte, BN,
      false_iff]; omega
  by_cases hc1 : ctx = 1
  . subst hc1; by_cases h1 : dend - dstart < 1
    . simp (discharger := omega) only [tls13_checked_tls13_validate_supported_versions_typed, dT, dF, reduceDIte,
        reduceIte, Int.reduceEq, BN, false_iff]; omega
    have hb := alien_u8Ref_bounds buf dstart
    have hsv := sv_has_tls13_loop_iff (aU8VecRefTyped buf dstart).toNat buf (dstart + 1) dend (aU8VecRefTyped buf
        dstart) (by omega) (by omega) (by omega) (by omega) (by omega)
    simp (discharger := omega) only [tls13_checked_tls13_validate_supported_versions_typed, dF, reduceDIte, reduceIte,
      BN, get_u8_eq, hsv]
    repeat' split
    all_goals (try simp only [Bool.false_eq_true, false_iff, true_and, iff_self, true_iff])
    all_goals first | omega | (rw [hsv (by omega)]; simp only [<- and_assoc]; exact (and_iff_right (by omega)).symm)
  . simp (discharger := omega) only [tls13_checked_tls13_validate_supported_versions_typed, dF, reduceDIte, reduceIte,
      BN, iF, hc1, get_u16be_eq]
    repeat' split
    all_goals (try simp only [Bool.false_eq_true, false_iff, true_and, decide_eq_true_eq, and_false, iff_false])
    all_goals omega
/-- Every non-zero word in slice `[base .. base + 1093)` is covered by some key in `ks`. -/
def SeenCovered (st : List Int) (base : Int) (ks : List Int) : Prop := 2187 <= aI64VecLenTyped st /\ 1 <= base /\
  base + 1093 <= 2187 /\ forall j, base <= j -> j < base + 1093 -> Ne (aI64VecRefTyped st j) 0 -> exists k,
  Membership.mem ks k /\ 0 <= k /\ k <= 65535 /\ j = base + k / 60
/-- Correspondence between a 1093-word bitset slice at `base` and a mathematical list of seen keys. -/
def SliceMatches (st : List Int) (base : Int) (seen : List Int) : Prop := SliceWordsU60 st base /\
  SeenCovered st base seen /\ forall e, 0 <= e -> e <= 65535 -> (tls13_checked_bitset_has_p_typed st base e = true <->
  Membership.mem seen e)
/-- Parsed prefix of KeyShareEntry headers in `buf[p..stop)` whose named groups form `gs`. -/
inductive KsChain (buf : List Int) : Int -> Int -> List Int -> Prop where
  | nil (p : Int) : KsChain buf p p []
  | cons (p grp kxlen stop : Int) (gs : List Int) : 0 <= p -> p + 4 + kxlen <= stop -> stop <= aU8VecLenTyped buf ->
      aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = grp -> aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped
      buf (p + 3) = kxlen -> 0 <= kxlen -> KsChain buf (p + 4 + kxlen) stop gs -> KsChain buf p stop (grp :: gs)
private theorem KsChain.le {buf : List Int} {p stop : Int} {gs : List Int} (h : KsChain buf p stop gs) : p <= stop := by
  induction h with
  | nil _ => omega
  | cons _ _ _ _ _ _ _ _ _ _ _ _ ih => omega
private theorem KsChain.snoc {buf : List Int} {pstart p nxt grp kxlen : Int} {gs : List Int} (hc : KsChain buf pstart p
    gs) (hp0 : 0 <= p) (hfit : p + 4 + kxlen <= nxt) (hn : nxt <= aU8VecLenTyped buf) (hg : aU8VecRefTyped buf p * 256 +
    aU8VecRefTyped buf (p + 1) = grp) (hkx : aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3) = kxlen)
    (hkx0 : 0 <= kxlen) (heq : p + 4 + kxlen = nxt) : KsChain buf pstart nxt (gs ++ [grp]) := by
  induction hc with
  | nil q => exact KsChain.cons q grp kxlen nxt [] hp0 hfit hn hg hkx hkx0 (by rw [heq]; exact KsChain.nil nxt)
  | cons q g l s rest hq0 hqfit hs hg' hkx' hl0 hrest ih =>
    exact KsChain.cons q g l nxt (rest ++ [grp]) hq0 (by have := hrest.le; omega) hn hg' hkx' hl0
      (ih hp0 hfit hg hkx heq)
private theorem cov_step {st st1 : List Int} {base x : Int} {ks : List Int} (hcov : SeenCovered st base (x :: ks)) (hl :
    aI64VecLenTyped st1 = aI64VecLenTyped st) (hz : aI64VecRefTyped st1 (base + x / 60) = 0) (hk : forall j, 0 <= j ->
    Ne j (base + x / 60) -> aI64VecRefTyped st1 j = aI64VecRefTyped st j) : SeenCovered st1 base ks := by
  refine And.intro (by rw [hl]; exact hcov.1) (And.intro hcov.2.1 (And.intro hcov.2.2.1 fun j hj0 hj1 hnz => ?_))
  by_cases hjg : j = base + x / 60
  . rw [hjg] at hnz; exact absurd hz hnz
  . rw [hk j (by have := hcov.2.1; omega) hjg] at hnz; match hcov.2.2.2 j hj0 hj1 hnz with
    | Exists.intro k (And.intro hmem hk') =>
      rcases List.mem_cons.1 hmem with h | hmem'
      . subst h; exact absurd hk'.2.2 hjg
      . exact Exists.intro k (And.intro hmem' hk')
private theorem cov_nil_zero {st : List Int} {base j : Int} (hcov : SeenCovered st base []) (hj0 : base <= j)
    (hj1 : j < base + 1093) : aI64VecRefTyped st j = 0 :=
  Decidable.byContradiction fun hz => (hcov.2.2.2 j hj0 hj1 hz).elim fun _ h => by cases h.1
private theorem key_share_ch_reset_loop_clears {buf : List Int} {p stop : Int} {gs : List Int}
    (hc : KsChain buf p stop gs) : forall (m : Nat) (st : List Int), stop - p <= (m : Int) -> SeenCovered st 1094 gs ->
    let st' := tls13_checked_key_share_ch_reset_loop_typed buf p stop st (m : Int) (by omega); aI64VecLenTyped st' =
    aI64VecLenTyped st /\ (forall j, 0 <= j -> j < 1094 -> aI64VecRefTyped st' j = aI64VecRefTyped st j) /\
    (forall j, 1094 <= j -> j < 2187 -> aI64VecRefTyped st' j = 0) := by
  induction hc with
  | nil p =>
    intro m st hm hcov; rw [tls13_checked_key_share_ch_reset_loop_typed]
    simp only [dite_eq_ite, ite_self, show p >= p by omega, dT, reduceDIte]
    exact And.intro trivial (And.intro (fun _ _ _ => trivial) fun j hj0 hj1 => cov_nil_zero hcov hj0 hj1)
  | cons p grp kxlen stop rest hp0 hfit hstop hgrp hkx hkx0 hrest ih =>
    intro m st hm hcov; cases m with
    | zero => omega
    | succ m' =>
      rw [tls13_checked_key_share_ch_reset_loop_typed]
      simp (discharger := omega) only [dF, reduceDIte, get_u16be_eq, Int.add_assoc, Int.reduceAdd, hgrp, hkx,
        show ((m' + 1 : Nat) : Int) - 1 = (m' : Int) by omega]
      have := alien_u8Ref_bounds buf p; have := alien_u8Ref_bounds buf (p + 1)
      have hrst := bitset_reset_word_props st 1094 grp hcov.1 (by omega) (by omega) (by omega)
      have hrec := ih m' _ (by omega) (cov_step hcov hrst.1 hrst.2.1 hrst.2.2); simp only [Int.add_assoc] at hrec
      exact And.intro (hrec.1.trans hrst.1) (And.intro (fun j hj0 hj1 => by
        rw [hrec.2.1 j hj0 hj1, hrst.2.2 j hj0 (by omega)]) hrec.2.2)
private theorem key_share_ch_reset_clears {buf : List Int} {pstart stop : Int} {gs : List Int}
    (hc : KsChain buf pstart stop gs) (st : List Int) (hcov : SeenCovered st 1094 gs)
    : let st' := tls13_checked_key_share_ch_reset_typed buf pstart stop st; aI64VecLenTyped st' = aI64VecLenTyped st /\
    (forall j, 0 <= j -> j < 1094 -> aI64VecRefTyped st' j = aI64VecRefTyped st j) /\
    (forall j, 1094 <= j -> j < 2187 -> aI64VecRefTyped st' j = 0) := by
  have hle := hc.le; unfold tls13_checked_key_share_ch_reset_typed; by_cases hgt : stop > pstart
  . simp only [hgt, dT, reduceDIte]; simpa only [Int.toNat_of_nonneg (show 0 <= stop - pstart by omega)] using
      key_share_ch_reset_loop_clears hc (stop - pstart).toNat st (by omega) hcov
  . simp only [hgt, dF, reduceDIte]; have heq : stop = pstart := by omega
    subst heq; cases hc with
    | nil _ => exact And.intro trivial (And.intro (fun _ _ _ => trivial) fun j hj0 hj1 => cov_nil_zero hcov hj0 hj1)
    | cons _ _ _ _ _ _ _ _ _ _ _ hrest => have := hrest.le; omega
private theorem ks_fin {buf : List Int} {pstart p end_v rc : Int} {st gs : List Int} (hc : KsChain buf pstart p gs)
    (hsm : SliceMatches st 1094 gs) (hrc : rc = 1 \/ rc = 0) (hv : rc = 1 -> Tls13ValidKeyShareChEntries buf p end_v gs)
    : let st' := tls13_checked_st_set_rc_typed (tls13_checked_key_share_ch_reset_typed buf pstart p st) rc;
    aI64VecLenTyped st' = aI64VecLenTyped st /\ (forall j, 1 <= j -> j < 1094 ->
    aI64VecRefTyped st' j = aI64VecRefTyped st j) /\ (forall j, 1094 <= j -> j < 2187 -> aI64VecRefTyped st' j = 0) /\
    (tls13_checked_tls13_seen_rc_typed st' = 1 \/ tls13_checked_tls13_seen_rc_typed st' = 0) /\
    (tls13_checked_tls13_seen_rc_typed st' = 1 -> Tls13ValidKeyShareChEntries buf p end_v gs) := by
  have hcl := key_share_ch_reset_clears hc st hsm.2.1
  have hr := st_set_rc_props (tls13_checked_key_share_ch_reset_typed buf pstart p st) rc
  have hv' := hr.2.1 (by rw [hcl.1]; have := hsm.1.1; omega)
  exact And.intro (hr.1.trans hcl.1) (And.intro (fun j hj0 hj1 => by rw [hr.2.2.2 j hj0, hcl.2.1 j (by omega) hj1])
    (And.intro (fun j hj0 hj1 => by rw [hr.2.2.2 j (by omega), hcl.2.2 j hj0 hj1]) (And.intro (by rw [hv']; exact hrc)
    fun h => hv (by rw [<- hv']; exact h))))
private theorem ks_perm {buf : List Int} {p e : Int} {s1 s2 : List Int} (heqv : forall x, Membership.mem s1 x <->
    Membership.mem s2 x) (ht : Tls13ValidKeyShareChEntries buf p e s1) : Tls13ValidKeyShareChEntries buf p e s2 := by
  induction ht generalizing s2 with
  | nil q _ => exact Tls13ValidKeyShareChEntries.nil q s2
  | cons q g l e'' s1' hq0 hqf he' hg' hl' hl1 hnm hrest iht =>
    exact Tls13ValidKeyShareChEntries.cons q g l e'' s2 hq0 hqf he' hg' hl' hl1 (fun hm => hnm ((heqv g).2 hm))
      (iht fun x => by simp [heqv x])
private theorem key_share_ch_loop_sound (m : Nat) : forall (buf : List Int) (pstart p end_v : Int) (st : List Int)
    (gs : List Int), 0 <= pstart -> pstart <= p -> p <= end_v -> end_v <= aU8VecLenTyped buf ->
    KsChain buf pstart p gs -> SliceMatches st 1094 gs ->
    let st' := tls13_checked_key_share_ch_loop_typed buf pstart p end_v st (m : Int) (by omega); aI64VecLenTyped st' =
    aI64VecLenTyped st /\ (forall j, 1 <= j -> j < 1094 -> aI64VecRefTyped st' j = aI64VecRefTyped st j) /\
    (forall j, 1094 <= j -> j < 2187 -> aI64VecRefTyped st' j = 0) /\
    (tls13_checked_tls13_seen_rc_typed st' = 1 \/ tls13_checked_tls13_seen_rc_typed st' = 0) /\
    (tls13_checked_tls13_seen_rc_typed st' = 1 -> Tls13ValidKeyShareChEntries buf p end_v gs) := by
  induction m with
  | zero =>
    intro buf pstart p end_v st gs hps0 hpsp hpe he hc hsm; rw [tls13_checked_key_share_ch_loop_typed]
    by_cases hdone : p = end_v
    . subst hdone; simp only [dT, reduceDIte]; exact ks_fin hc hsm (Or.inl rfl) fun _ => .nil p gs
    . simp (discharger := omega) only [hdone, dF, dT, reduceDIte]; exact ks_fin hc hsm (Or.inr rfl) fun h => by omega
  | succ m ih =>
    intro buf pstart p end_v st gs hps0 hpsp hpe he hc hsm; rw [tls13_checked_key_share_ch_loop_typed]
    by_cases hdone : p = end_v
    . subst hdone; simp only [dT, reduceDIte]; exact ks_fin hc hsm (Or.inl rfl) fun _ => .nil p gs
    by_cases h4 : p + 4 > end_v
    . simp (discharger := omega) only [hdone, dF, dT, reduceDIte]; exact ks_fin hc hsm (Or.inr rfl) fun h => by omega
    simp (discharger := omega) only [hdone, dF, reduceDIte, get_u16be_eq, Int.add_assoc, Int.reduceAdd,
      show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
    have := alien_u8Ref_bounds buf p; have := alien_u8Ref_bounds buf (p + 1)
    have := alien_u8Ref_bounds buf (p + 2); have := alien_u8Ref_bounds buf (p + 3)
    generalize hgr : aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = grp
    generalize hkx : aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3) = kxlen; by_cases hk1 : kxlen < 1
    . simp only [hk1, dT, reduceDIte]; exact ks_fin hc hsm (Or.inr rfl) fun h => by omega
    by_cases hnx : p + (4 + kxlen) > end_v
    . simp only [hk1, hnx, dT, dF, reduceDIte]; exact ks_fin hc hsm (Or.inr rfl) fun h => by omega
    by_cases hhas : tls13_checked_bitset_has_p_typed st 1094 grp = true
    . simp only [hk1, hnx, hhas, dT, dF, reduceDIte]; exact ks_fin hc hsm (Or.inr rfl) fun h => by omega
    simp only [Bool.not_eq_true] at hhas; simp only [hk1, hnx, hhas, dF, reduceDIte, Bool.false_eq_true]
    have hnotmem : Not (Membership.mem gs grp) := fun hm => by
      have := (hsm.2.2 grp (by omega) (by omega)).2 hm; rw [this] at hhas; cases hhas
    have hset := bitset_set_props st 1094 grp hsm.1 (by omega)
    have hc' : KsChain buf pstart (p + (4 + kxlen)) (gs ++ [grp]) := hc.snoc (by omega) (by omega) (by omega) hgr hkx
      (by omega) (by omega)
    have hsm' : SliceMatches (tls13_checked_bitset_set_typed st 1094 grp) 1094 (gs ++ [grp]) := by
      refine And.intro hset.1 (And.intro (And.intro (by rw [hset.2.1]; exact hsm.1.1) (And.intro (by omega)
        (And.intro (by omega) fun j hj0 hj1 hnz => ?_))) fun e he0 he1 => ?_)
      . by_cases hjg : j = 1094 + grp / 60
        . exact Exists.intro grp (And.intro (List.mem_append_right gs (List.mem_singleton_self grp))
            (And.intro (by omega) (And.intro (by omega) hjg)))
        . rw [hset.2.2.2.2 j (by omega) hjg] at hnz; exact (hsm.2.1.2.2.2 j hj0 hj1 hnz).elim fun k hk =>
            Exists.intro k (And.intro (List.mem_append_left [grp] hk.1) hk.2)
      . by_cases heg : e = grp
        . subst heg; simp [hset.2.2.1]
        . rw [hset.2.2.2.1 e he0 he1 heg, hsm.2.2 e he0 he1]; simp [heg]
    have hrec := ih buf pstart (p + (4 + kxlen)) end_v _ (gs ++ [grp]) hps0 (by omega) (by omega) he hc' hsm'
    refine And.intro (hrec.1.trans hset.2.1) (And.intro (fun j hj0 hj1 => ?_) (And.intro hrec.2.2.1
      (And.intro hrec.2.2.2.1 fun h1 => ?_)))
    . rw [hrec.2.1 j hj0 hj1, hset.2.2.2.2 j (by omega) (by omega)]
    . exact Tls13ValidKeyShareChEntries.cons p grp kxlen end_v gs (by omega) (by omega) he hgr hkx (by omega)
        hnotmem (by rw [Int.add_assoc]; exact ks_perm (fun x => by simp [or_comm]) (hrec.2.2.2.2 h1))
private theorem sm_empty {st : List Int} {base : Int} (hlen : 2187 <= aI64VecLenTyped st) (hb1 : 1 <= base)
    (hb2 : base + 1093 <= 2187) (hgz : forall j, base <= j -> j < base + 1093 -> aI64VecRefTyped st j = 0)
    : SliceMatches st base [] := by
  have hw : SliceWordsU60 st base :=
    And.intro hlen (And.intro hb1 (And.intro hb2 fun i hi0 hi1 => by rw [hgz i hi0 hi1]; omega))
  refine And.intro hw (And.intro (And.intro hlen (And.intro hb1 (And.intro hb2 fun j hj0 hj1 hnz =>
    absurd (hgz j hj0 hj1) hnz))) fun e he0 he1 => ?_)
  rw [bitset_has_eval st base e hw he0 he1, hgz (base + e / 60) (by omega) (by omega)]; simp
theorem tls13_validate_key_share_ch_into_sound (buf : List Int) (dstart dend : Int) (st : List Int) (hlen : 2187 <=
    aI64VecLenTyped st) (hgz : forall j, 1094 <= j -> j < 2187 -> aI64VecRefTyped st j = 0) :
    let st' := tls13_checked_validate_key_share_ch_into_typed buf dstart dend st; aI64VecLenTyped st' = aI64VecLenTyped
    st /\ (forall j, 1 <= j -> j < 1094 -> aI64VecRefTyped st' j = aI64VecRefTyped st j) /\ (forall j, 1094 <= j -> j <
    2187 -> aI64VecRefTyped st' j = 0) /\ (tls13_checked_tls13_seen_rc_typed st' = 1 -> 0 <= dstart /\ dstart + 2 <=
    dend /\ dend <= aU8VecLenTyped buf /\ dstart + 2 + (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart +
    1)) = dend /\ Tls13ValidKeyShareChEntries buf (dstart + 2) dend []) := by
  have fin : forall rc, (rc = 1 -> 0 <= dstart /\ dstart + 2 <= dend /\ dend <= aU8VecLenTyped buf /\
      dstart + 2 + (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1)) = dend /\
      Tls13ValidKeyShareChEntries buf (dstart + 2) dend []) ->
      let st' := tls13_checked_st_set_rc_typed st rc
      aI64VecLenTyped st' = aI64VecLenTyped st /\ (forall j, 1 <= j -> j < 1094 -> aI64VecRefTyped st' j =
      aI64VecRefTyped st j) /\ (forall j, 1094 <= j -> j < 2187 -> aI64VecRefTyped st' j =
      0) /\ (tls13_checked_tls13_seen_rc_typed st' = 1 -> 0 <= dstart /\ dstart + 2 <= dend /\ dend <= aU8VecLenTyped
      buf /\ dstart + 2 + (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart +
      1)) = dend /\ Tls13ValidKeyShareChEntries buf (dstart + 2) dend []) := fun rc hv => by
    have hr := st_set_rc_props st rc; have := hr.2.1 (by omega)
    exact And.intro hr.1 (And.intro (fun j hj0 _ => hr.2.2.2 j hj0) (And.intro (fun j hj0 hj1 => by
      rw [hr.2.2.2 j (by omega)]; exact hgz j hj0 hj1) fun h => hv (by omega)))
  dsimp only; unfold tls13_checked_validate_key_share_ch_into_typed
  by_cases hbad : dstart < 0 \/ dend < 0 \/ dstart > dend \/ dend > aU8VecLenTyped buf \/ dend - dstart < 2
  . simp (discharger := omega) only [dT, reduceDIte, BN]; exact fin 0 fun h => by omega
  simp (discharger := omega) only [dF, reduceDIte, BN, show Not (aI64VecLenTyped st < 2187) by omega, get_u16be_eq]
  have := alien_u8Ref_bounds buf dstart; have := alien_u8Ref_bounds buf (dstart + 1); split
  . exact fin 0 fun h => by omega
  split
  . exact fin 1 fun _ => And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
      (by rw [show dend = dstart + 2 by omega]; exact .nil _ []))))
  have hlp := key_share_ch_loop_sound (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1)).toNat
    buf (dstart + 2) (dstart + 2) dend st [] (by omega) (by omega) (by omega) (by omega) (.nil _)
    (sm_empty hlen (by omega) (by omega) hgz)
  simp only [Int.toNat_of_nonneg (show 0 <= aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1) by omega)]
    at hlp
  exact And.intro hlp.1 (And.intro hlp.2.1 (And.intro hlp.2.2.1 fun h1 => And.intro (by omega) (And.intro (by omega)
    (And.intro (by omega) (And.intro (by omega) (hlp.2.2.2.2 h1))))))
theorem tls13_validate_key_share_sound (buf : List Int) (dstart dend ctx : Int) :
    tls13_checked_tls13_validate_key_share_typed buf dstart dend ctx = true -> 0 <= dstart /\ dstart <= dend /\ dend <=
    aU8VecLenTyped buf /\ (if ctx = 1 then dstart + 2 <= dend /\ dstart + 2 + (aU8VecRefTyped buf dstart * 256 +
    aU8VecRefTyped buf (dstart + 1)) = dend /\ Tls13ValidKeyShareChEntries buf (dstart + 2) dend [] else if ctx = 2 then
    dend - dstart >= 5 /\ 1 <= aU8VecRefTyped buf (dstart + 2) * 256 + aU8VecRefTyped buf (dstart + 3) /\ dstart + 4 +
    (aU8VecRefTyped buf (dstart + 2) * 256 + aU8VecRefTyped buf (dstart + 3)) = dend else if ctx = 3 then dend - dstart
    = 2 else False) := by
  intro hok; by_cases hbad : dstart < 0 \/ dend < 0 \/ dstart > dend \/ dend > aU8VecLenTyped buf
  . simp (discharger := omega) only [tls13_checked_tls13_validate_key_share_typed, dT, reduceDIte, BN] at hok
  refine And.intro (by omega) (And.intro (by omega) (And.intro (by omega) ?_)); by_cases hc1 : ctx = 1
  . subst hc1; simp only [reduceIte]; by_cases h2 : dend - dstart < 2
    . simp (discharger := omega) only [tls13_checked_tls13_validate_key_share_typed, dT, dF, reduceDIte, BN] at hok
    simp (discharger := omega) only [tls13_checked_tls13_validate_key_share_typed, dF, reduceDIte, BN,
      get_u16be_eq] at hok
    split at hok
    . simp only [Bool.false_eq_true] at hok
    split at hok
    . exact And.intro (by omega) (And.intro (by omega) (by rw [show dend = dstart + 2 by omega]; exact .nil _ []))
    have hmk := tls13_seen_make_empty; simp only [decide_eq_true_eq] at hok
    have hs := (tls13_validate_key_share_ch_into_sound buf dstart dend tls13_checked_tls13_seen_make_typed hmk.1.1
      fun j hj0 hj1 => hmk.1.2 j (by omega) hj1).2.2.2 hok
    exact And.intro hs.2.1 (And.intro hs.2.2.2.1 hs.2.2.2.2)
  by_cases hc2 : ctx = 2
  . subst hc2; simp only [Int.reduceEq, reduceIte]; by_cases h5 : dend - dstart < 5
    . simp (discharger := omega) only [tls13_checked_tls13_validate_key_share_typed, dT, dF, reduceDIte, BN,
        Int.reduceEq] at hok
    simp (discharger := omega) only [tls13_checked_tls13_validate_key_share_typed, dF, reduceDIte, BN, Int.reduceEq,
      get_u16be_eq, Int.add_assoc, Int.reduceAdd] at hok; omega
  by_cases hc3 : ctx = 3
  . subst hc3; simp only [Int.reduceEq, reduceIte]
    simp (discharger := omega) only [tls13_checked_tls13_validate_key_share_typed, dF, reduceDIte, BN, Int.reduceEq,
      dT] at hok; omega
  . simp (discharger := omega) only [tls13_checked_tls13_validate_key_share_typed, dF, reduceDIte, BN, hc1, hc2,
      hc3] at hok
theorem tls13_ext_allowed_in_ctx_iff (etype ctx : Int) : tls13_checked_tls13_ext_allowed_in_ctx_p_typed etype ctx = true
    <-> Tls13ExtAllowedInCtx etype ctx := by
  unfold tls13_checked_tls13_ext_allowed_in_ctx_p_typed Tls13ExtAllowedInCtx; simp only [BN]
  by_cases h0 : etype < 0 \/ etype > 65535 \/ ctx < 1 \/ ctx > 6
  . rw [dT (by omega)]; simp only [Bool.false_eq_true, false_iff]; omega
  rw [dF (by omega)]; by_cases h1 : etype = 0 \/ etype = 1 \/ etype = 10 \/ etype = 14 \/ etype = 15 \/ etype = 16 \/
    etype = 19 \/ etype = 20
  . rw [dT (by omega), iT h1]; simp only [BN]; omega
  rw [dF (by omega), iF h1]; by_cases h2 : etype = 5 \/ etype = 18
  . rw [dT (by omega), iT h2]; simp only [BN]; omega
  rw [dF (by omega), iF
      h2]; by_cases h3 : etype = 13 \/ etype = 21 \/ etype = 45 \/ etype = 47 \/ etype = 49 \/ etype = 50
  . rw [dT (by omega), iT h3]; simp only [BN]; omega
  rw [dF (by omega), iF h3]; repeat' (split <;> (try simp only [BN, Bool.false_eq_true, false_iff, iff_true, true_iff,
    and_false, and_true, not_false_eq_true]) <;> try omega)
private theorem ids_pp {buf : List Int} {p : Int} {k : Nat} : Tls13ValidPskIdentities buf p p k <-> k = 0 :=
  Iff.intro (fun h =>
      by cases h with | nil => rfl | cons _ _ _ _ _ hfit _ _ hid1 _ => omega) fun h => by subst h; exact .nil p
private theorem bnd_pp {buf : List Int} {p : Int} {k : Nat} : Tls13ValidPskBinders buf p p k <-> k = 0 :=
  Iff.intro (fun h =>
      by cases h with | nil => rfl | cons _ _ _ _ _ hfit _ _ hk32 _ => omega) fun h => by subst h; exact .nil p
private theorem psk_identities_loop_ge (m : Nat) : forall (buf : List Int) (p end_v cnt : Int),
    let r := tls13_checked_psk_identities_loop_typed buf p end_v cnt (m : Int) (by omega); r = -1 \/ cnt <= r := by
  induction m with
  | zero => intro buf p end_v cnt; dsimp only; rw [tls13_checked_psk_identities_loop_typed]; split <;> simp
  | succ m ih =>
    intro buf p end_v cnt; dsimp only; rw [tls13_checked_psk_identities_loop_typed]; dsimp only
    have := ih buf (p + 6 + tls13_checked_get_u16be_typed buf p) end_v (cnt + 1)
    simp only [show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]; repeat' split
    all_goals omega
private theorem psk_identities_loop_iff (m : Nat) : forall (buf : List Int) (p end_v cnt : Int) (k : Nat), 0 <= p ->
    p <= end_v -> end_v <= aU8VecLenTyped buf -> end_v - p <= (m : Int) -> 0 <= cnt ->
    (tls13_checked_psk_identities_loop_typed buf p end_v cnt (m : Int) (by omega) = cnt + (k : Int) <->
    Tls13ValidPskIdentities buf p end_v k) := by
  induction m with
  | zero =>
    intro buf p end_v cnt k hp0 hpe he hfuel hcnt
    rw [show p = end_v by omega, tls13_checked_psk_identities_loop_typed, ids_pp]; simp only [dT, reduceDIte]; omega
  | succ m ih =>
    intro buf p end_v cnt k hp0 hpe he hfuel hcnt; rw [tls13_checked_psk_identities_loop_typed]
    by_cases hdone : p = end_v
    . subst hdone; rw [ids_pp]; simp only [dT, reduceDIte]; omega
    by_cases h6 : p + 6 > end_v
    . simp (discharger := omega) only [hdone, dF, dT, reduceDIte]
      exact Iff.intro (by omega) fun hv => by cases hv with | nil => exact absurd rfl hdone | cons => omega
    simp (discharger := omega) only [hdone, h6, dF, reduceDIte, BN, get_u16be_eq,
      show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
    generalize hid : aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = idlen; split
    . refine Iff.intro (by omega) fun hv => ?_
      cases hv with
      | nil => exact absurd rfl hdone
      | cons _ idlen' _ _ _ hfit _ hid' hid1 _ => rw [hid] at hid'; subst hid'; omega
    . cases k with
      | zero =>
        refine Iff.intro (fun h => ?_) fun hv => by cases hv with | nil => exact absurd rfl hdone
        rcases psk_identities_loop_ge m buf (p + 6 + idlen) end_v (cnt + 1) with h1 | h2 <;> omega
      | succ k' =>
        rw [show cnt + ((k' + 1 : Nat) : Int) = (cnt + 1) + (k' : Int) by omega,
          ih buf (p + 6 + idlen) end_v (cnt + 1) k' (by omega) (by omega) he (by omega) (by omega)]
        refine Iff.intro (fun ht => .cons p idlen end_v k' hp0 (by omega) he hid (by omega) ht) fun hv => ?_
        cases hv with
        | cons _ idlen' _ _ _ _ _ hid' _ htail => rw [hid] at hid'; subst hid'; exact htail
private theorem psk_binders_loop_ge (m : Nat) : forall (buf : List Int) (p end_v cnt : Int),
    let r := tls13_checked_psk_binders_loop_typed buf p end_v cnt (m : Int) (by omega); r = -1 \/ cnt <= r := by
  induction m with
  | zero => intro buf p end_v cnt; dsimp only; rw [tls13_checked_psk_binders_loop_typed]; split <;> simp
  | succ m ih =>
    intro buf p end_v cnt; dsimp only; rw [tls13_checked_psk_binders_loop_typed]; dsimp only
    have := ih buf (p + 1 + tls13_checked_get_u8_typed buf p) end_v (cnt + 1)
    simp only [show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]; repeat' split
    all_goals omega
private theorem psk_binders_loop_iff (m : Nat) : forall (buf : List Int) (p end_v cnt : Int) (k : Nat), 0 <= p -> p <=
    end_v -> end_v <= aU8VecLenTyped buf -> end_v - p <= (m : Int) -> 0 <= cnt -> (tls13_checked_psk_binders_loop_typed
    buf p end_v cnt (m : Int) (by omega) = cnt + (k : Int) <-> Tls13ValidPskBinders buf p end_v k) := by
  induction m with
  | zero =>
    intro buf p end_v cnt k hp0 hpe he hfuel hcnt
    rw [show p = end_v by omega, tls13_checked_psk_binders_loop_typed, bnd_pp]; simp only [dT, reduceDIte]; omega
  | succ m ih =>
    intro buf p end_v cnt k hp0 hpe he hfuel hcnt; rw [tls13_checked_psk_binders_loop_typed]; by_cases hdone : p = end_v
    . subst hdone; rw [bnd_pp]; simp only [dT, reduceDIte]; omega
    simp (discharger := omega) only [hdone, dF, reduceDIte, BN, get_u8_eq,
      show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
    generalize hkl : aU8VecRefTyped buf p = klen; split
    . refine Iff.intro (by omega) fun hv => ?_
      cases hv with
      | nil => exact absurd rfl hdone
      | cons _ klen' _ _ _ hfit _ hkl' hk32 _ => rw [hkl] at hkl'; subst hkl'; omega
    . cases k with
      | zero =>
        refine Iff.intro (fun h => ?_) fun hv => by cases hv with | nil => exact absurd rfl hdone
        rcases psk_binders_loop_ge m buf (p + 1 + klen) end_v (cnt + 1) with h1 | h2 <;> omega
      | succ k' =>
        rw [show cnt + ((k' + 1 : Nat) : Int) = (cnt + 1) + (k' : Int) by omega,
          ih buf (p + 1 + klen) end_v (cnt + 1) k' (by omega) (by omega) he (by omega) (by omega)]
        refine Iff.intro (fun ht => .cons p klen end_v k' hp0 (by omega) he hkl (by omega) ht) fun hv => ?_
        cases hv with
        | cons _ klen' _ _ _ _ _ hkl' _ htail => rw [hkl] at hkl'; subst hkl'; exact htail
theorem tls13_validate_psk_iff (buf : List Int) (dstart dend ctx : Int)
    : tls13_checked_tls13_validate_psk_typed buf dstart dend ctx = true <-> Tls13ValidPsk buf dstart dend ctx := by
  unfold Tls13ValidPsk; by_cases hbad : dstart < 0 \/ dend < 0 \/ dstart > dend \/ dend > aU8VecLenTyped buf
  . simp (discharger := omega) only [tls13_checked_tls13_validate_psk_typed, dT, reduceDIte, BN, false_iff]; omega
  by_cases hc2 : ctx = 2
  . subst hc2; simp (discharger := omega) only [tls13_checked_tls13_validate_psk_typed, dF, dT, reduceDIte, reduceIte,
      BN]; omega
  by_cases hc1 : ctx = 1
  case neg =>
    simp (discharger := omega) only [tls13_checked_tls13_validate_psk_typed, dF, reduceDIte, reduceIte, BN, hc1, hc2,
      and_false]
  subst hc1; have := alien_u8Ref_bounds buf dstart; have := alien_u8Ref_bounds buf (dstart + 1)
  by_cases h4 : dend - dstart < 4
  . simp (discharger := omega) only [tls13_checked_tls13_validate_psk_typed, dT, dF, reduceDIte, reduceIte,
      Int.reduceEq, BN, false_iff]; omega
  simp (discharger := omega) only [tls13_checked_tls13_validate_psk_typed, dF, reduceDIte, reduceIte, Int.reduceEq, BN,
    get_u16be_eq buf dstart]
  by_cases h7 : (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1)) < 7
  . simp only [h7, dT, reduceDIte, Bool.false_eq_true, false_iff]; omega
  by_cases hb2 : dstart + 2 + (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1)) + 2 > dend
  . simp only [h7, hb2, dT, dF, reduceDIte, Bool.false_eq_true, false_iff]; omega
  simp only [get_u16be_eq buf (dstart + 2 + (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1)))
      (by omega) (by omega)]
  have := alien_u8Ref_bounds buf (dstart + 2 + (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart +
      1))); have := alien_u8Ref_bounds buf (dstart + 2 + (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart
      + 1)) + 1)
  by_cases h33 : (aU8VecRefTyped buf (dstart + 2 + (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart +
      1))) * 256 + aU8VecRefTyped buf (dstart + 2 + (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart +
      1)) + 1)) < 33
  . simp only [h7, hb2, h33, dT, dF, reduceDIte, Bool.false_eq_true, false_iff]; omega
  by_cases heq : dstart + 2 + (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart +
      1)) + 2 + (aU8VecRefTyped buf (dstart + 2 + (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1)))
      * 256 + aU8VecRefTyped buf (dstart + 2 + (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1)) +
      1)) = dend
  case neg =>
    simp only [h7, hb2, h33, heq, dT, dF, reduceDIte, decide_false, Bool.not_false, Bool.false_eq_true, false_iff,
      not_false_eq_true, and_false, false_and, not_false_eq_true]
  simp only [h7, hb2, h33, heq, dF, reduceDIte, decide_true, Bool.not_true, Bool.false_eq_true, not_true_eq_false]
  have hI := fun (k : Nat) => psk_identities_loop_iff (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart +
      1)).toNat buf (dstart + 2) (dstart + 2 + (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart +
      1))) 0 k (by omega) (by omega) (by omega) (by omega) (by omega)
  have hB := fun (k : Nat) => psk_binders_loop_iff (aU8VecRefTyped buf (dstart + 2 + (aU8VecRefTyped buf dstart * 256
      + aU8VecRefTyped buf (dstart + 1))) * 256 + aU8VecRefTyped buf (dstart + 2 + (aU8VecRefTyped buf dstart * 256 +
      aU8VecRefTyped buf (dstart + 1)) + 1)).toNat buf (dstart + 2 + (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped
      buf (dstart + 1)) + 2) dend 0 k (by omega) (by omega) (by omega) (by omega) (by omega)
  simp only [Int.toNat_of_nonneg (show 0 <= (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1))
      by omega), Int.toNat_of_nonneg (show 0 <= (aU8VecRefTyped buf (dstart + 2 + (aU8VecRefTyped buf dstart * 256 +
      aU8VecRefTyped buf (dstart + 1))) * 256 + aU8VecRefTyped buf (dstart + 2 + (aU8VecRefTyped buf dstart * 256 +
      aU8VecRefTyped buf (dstart + 1)) + 1)) by omega)] at hI hB
  generalize tls13_checked_psk_identities_loop_typed buf (dstart + 2) (dstart + 2 + (aU8VecRefTyped buf dstart * 256 +
      aU8VecRefTyped buf (dstart + 1))) 0 (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart +
      1)) _ = ic at hI |-
  generalize tls13_checked_psk_binders_loop_typed buf (dstart + 2 + (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped
      buf (dstart + 1)) + 2) dend 0 (aU8VecRefTyped buf (dstart + 2 + (aU8VecRefTyped buf dstart * 256 +
      aU8VecRefTyped buf (dstart + 1))) * 256 + aU8VecRefTyped buf (dstart + 2 + (aU8VecRefTyped buf dstart * 256 +
      aU8VecRefTyped buf (dstart + 1)) + 1)) _ = bc at hB |-
  refine Iff.intro (fun h => ?_) (fun h => ?_)
  . split at h
    . cases h
    simp only [decide_eq_true_eq] at h
    exact And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
      (And.intro (by omega) (And.intro (by omega) (And.intro trivial (Exists.intro ic.toNat (And.intro (by omega)
      (And.intro ((hI _).1 (by omega)) ((hB _).1 (by omega))))))))))))
  . match h.2.2.2.2.2.2.2.2 with
    | Exists.intro k (And.intro hk1 (And.intro hids hbnd)) =>
      have e1 := (hI k).2 hids; have e2 := (hB k).2 hbnd
      simp only [show Not (ic < 1) by omega, dF, reduceDIte, decide_eq_true_eq]; omega
theorem tls13_validate_ext_body_sound (buf : List Int) (etype dstart dend ctx : Int)
    : tls13_checked_tls13_validate_ext_body_typed buf etype dstart dend ctx = true ->
    Tls13ValidExtension buf etype dstart dend ctx := by
  intro hok; delta tls13_checked_tls13_validate_ext_body_typed at hok; dsimp only at hok
  by_cases hbad : dstart < 0 \/ dend < 0 \/ dstart > dend \/ dend > aU8VecLenTyped buf
  . rw [dT (by simp only [BN]; omega)] at hok; cases hok
  by_cases hal : tls13_checked_tls13_ext_allowed_in_ctx_p_typed etype ctx = true
  case neg => rw [dF (by simp only [BN]; omega), dT
      (by simpa only [Bool.not_eq_true', Bool.not_eq_true] using hal)] at hok; cases hok
  rw [dF (by simp only [BN]; omega), dF (by rw [hal]; decide)] at hok; have ha := (tls13_ext_allowed_in_ctx_iff etype
      ctx).1 hal
  refine And.intro ha (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) ?_)))
  unfold Tls13ExtAllowedInCtx at ha; by_cases h0 : etype = 0
  . subst h0; simp only [reduceIte, reduceDIte] at hok |-
    simp only [Int.reduceEq, true_or, reduceIte] at ha; by_cases hc1 : ctx = 1
    . subst hc1; simp only [reduceDIte, reduceIte] at hok |-; exact tls13_validate_sni_sound buf dstart dend hok
    . simp only [hc1, reduceDIte, reduceIte, decide_eq_true_eq, show ctx = 4 by omega, Int.reduceEq] at hok |-
      exact hok
  by_cases h13 : etype = 13
  . subst h13; simp only [h0, Int.reduceEq, reduceDIte, reduceIte, false_or, or_false] at hok ha |-
    have hs := (tls13_validate_sig_algs_iff buf dstart dend).1 hok
    exact And.intro ha.2.2.2.2 (And.intro hs.2.1 hs.2.2.2)
  by_cases h16 : etype = 16
  . subst h16; simp only [h0, h13, Int.reduceEq, reduceDIte, reduceIte, true_or, or_true] at hok ha |-
    by_cases hc1 : ctx = 1
    . subst hc1; simp only [reduceDIte, reduceIte] at hok |-
      have hs := tls13_validate_alpn_sound buf dstart dend hok
      exact And.intro hs.2.1 (And.intro hs.2.2.2.1 (And.intro hs.2.2.2.2.1 hs.2.2.2.2.2))
    . simp only [hc1, reduceDIte, reduceIte, show ctx = 4 by omega, Int.reduceEq] at hok |-
      exact (tls13_validate_alpn_single_iff buf dstart dend).1 hok
  by_cases h41 : etype = 41
  . subst h41; simp only [Int.reduceEq, reduceDIte, reduceIte] at hok |-
    exact (tls13_validate_psk_iff buf dstart dend ctx).1 hok
  by_cases h43 : etype = 43
  . subst h43; simp only [Int.reduceEq, reduceDIte, reduceIte] at hok |-
    exact ((tls13_validate_supported_versions_iff buf dstart dend ctx).1 hok).2.2.2
  by_cases h51 : etype = 51
  . subst h51; simp only [Int.reduceEq, reduceDIte, reduceIte] at hok |-
    exact (tls13_validate_key_share_sound buf dstart dend ctx hok).2.2.2
  by_cases h42 : etype = 42
  . subst h42; simp only [h0, h13, h16, h41, h43, h51, Int.reduceEq, reduceDIte, reduceIte] at hok |-
    by_cases hc5 : ctx = 5
    . subst hc5; simp only [reduceDIte, reduceIte, decide_eq_true_eq] at hok |-; omega
    . simp only [hc5, reduceDIte, reduceIte, decide_eq_true_eq] at hok |-; omega
  by_cases h44 : etype = 44
  . subst h44; simp only [h0, h13, h16, h41, h43, h51, h42, Int.reduceEq, reduceDIte, reduceIte] at hok ha |-
    have hb := alien_u8Ref_bounds buf dstart; have hb1 := alien_u8Ref_bounds buf (dstart + 1)
    simp (discharger := omega) only [dF, reduceDIte, BN, get_u16be_eq, decide_eq_true_eq, Bool.and_eq_true] at hok
    split at hok
    . simp only [Bool.false_eq_true] at hok
    . simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
      exact And.intro ha.2.2.2.2 (And.intro (by omega) hok)
  by_cases h45 : etype = 45
  . subst h45; simp only [h0, h13, h16, h41, h43, h51, h42, h44, Int.reduceEq, reduceDIte, reduceIte] at hok ha |-
    have hb := alien_u8Ref_bounds buf dstart
    simp (discharger := omega) only [dF, reduceDIte, BN, get_u8_eq, decide_eq_true_eq, Bool.and_eq_true] at hok
    split at hok
    . simp only [Bool.false_eq_true] at hok
    . simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
      exact And.intro ha.2.2.2.2 (And.intro (by omega) hok)
  by_cases h49 : etype = 49
  . subst h49; simp only [h0, h13, h16, h41, h43, h51, h42, h44, h45, Int.reduceEq, reduceDIte, reduceIte] at hok ha |-
    simp only [decide_eq_true_eq] at hok
    exact And.intro ha.2.2.2.2 (by omega)
  by_cases h10 : etype = 10
  . subst h10; simp only [h0, h13, h16, h41, h43, h51, h42, h44, h45, h49, Int.reduceEq, reduceDIte, reduceIte] at hok ha |-
    have hs := (tls13_validate_sig_algs_iff buf dstart dend).1 hok
    exact And.intro ha.2.2.2.2 (And.intro hs.2.1 hs.2.2.2)
  by_cases h47 : etype = 47
  . subst h47; simp only [h0, h13, h16, h41, h43, h51, h42, h44, h45, h49, h10, Int.reduceEq, reduceDIte, reduceIte] at hok ha |-
    exact And.intro ha.2.2.2.2 (tls13_validate_certificate_authorities_sound buf dstart dend hok)
  by_cases h50 : etype = 50
  . subst h50; simp only [h0, h13, h16, h41, h43, h51, h42, h44, h45, h49, h10, h47, Int.reduceEq, reduceDIte, reduceIte] at hok ha |-
    have hs := (tls13_validate_sig_algs_iff buf dstart dend).1 hok
    exact And.intro ha.2.2.2.2 (And.intro hs.2.1 hs.2.2.2)
  simp only [h0, h13, h16, h41, h43, h51, h42, h44, h45, h49, h10, h47, h50, reduceIte]
/-- Parsed prefix of extension headers in `buf[p..stop)` whose types form `es`. -/
inductive ExtChain (buf : List Int) : Int -> Int -> List Int -> Prop where
  | nil (p : Int) : ExtChain buf p p []
  | cons (p etype elen stop : Int) (es : List Int) : 0 <= p -> p + 4 + elen <= stop -> stop <= aU8VecLenTyped buf ->
      aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = etype -> aU8VecRefTyped buf (p + 2)
      * 256 + aU8VecRefTyped buf (p + 3) = elen -> 0 <= elen -> ExtChain buf (p + 4 + elen) stop es ->
      ExtChain buf p stop (etype :: es)
private theorem ExtChain.le {buf : List Int} {p stop : Int} {es : List Int} (h : ExtChain buf p stop es) : p <= stop :=
    by
  induction h with
  | nil _ => omega
  | cons _ _ _ _ _ _ _ _ _ _ _ _ ih => omega
private theorem ExtChain.snoc {buf : List Int} {pstart p nxt etype elen : Int} {es : List Int} (hc : ExtChain buf pstart
    p es) (hp0 : 0 <= p) (hfit : p + 4 + elen <= nxt) (hn : nxt <= aU8VecLenTyped buf) (het : aU8VecRefTyped buf p * 256
    + aU8VecRefTyped buf (p + 1) = etype) (hel : aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3) = elen)
    (hel0 : 0 <= elen) (heq : p + 4 + elen = nxt) : ExtChain buf pstart nxt (es ++ [etype]) := by
  induction hc with
  | nil q => exact ExtChain.cons q etype elen nxt [] hp0 hfit hn het hel hel0 (by rw [heq]; exact ExtChain.nil nxt)
  | cons q e l s rest hq0 hqfit hs het' hel' hl0 hrest ih =>
    exact ExtChain.cons q e l nxt (rest ++ [etype]) hq0 (by have := hrest.le; omega) hn het' hel' hl0
      (ih hp0 hfit het hel heq)
private theorem sz_of_cov {st : List Int} (hcov : SeenCovered st 1 [])
    (hgz : forall j, 1094 <= j -> j < 2187 -> aI64VecRefTyped st j = 0) : ScratchZero st :=
  And.intro hcov.1 fun j hj0 hj1 => if hlt : j < 1094 then cov_nil_zero hcov hj0 hlt else hgz j (by omega) hj1
private theorem ext_reset_loop_clears {buf : List Int} {p stop : Int} {es : List Int} (hc : ExtChain buf p stop es) :
    forall (m : Nat) (st : List Int), stop - p <= (m : Int) -> SeenCovered st 1 es -> (forall j, 1094 <= j -> j < 2187
    -> aI64VecRefTyped st j = 0) -> let st' := tls13_checked_ext_reset_loop_typed buf p stop st (m : Int) (by omega);
    aI64VecLenTyped st' = aI64VecLenTyped st /\ ScratchZero st' := by
  induction hc with
  | nil p =>
    intro m st hm hcov hgz; rw [tls13_checked_ext_reset_loop_typed]
    simp only [dite_eq_ite, ite_self,
        show p >= p by omega, dT, reduceDIte]; exact And.intro trivial (sz_of_cov hcov hgz)
  | cons p etype elen stop rest hp0 hfit hstop het hel hel0 hrest ih =>
    intro m st hm hcov hgz; cases m with
    | zero => omega
    | succ m' =>
      rw [tls13_checked_ext_reset_loop_typed]
      simp (discharger := omega) only [dF, reduceDIte, get_u16be_eq, Int.add_assoc, Int.reduceAdd, het, hel,
        show ((m' + 1 : Nat) : Int) - 1 = (m' : Int) by omega]
      have := alien_u8Ref_bounds buf p; have := alien_u8Ref_bounds buf (p + 1)
      have hrst := bitset_reset_word_props st 1 etype hcov.1 (by omega) (by omega) (by omega)
      have hrec := ih m' _ (by omega) (cov_step hcov hrst.1 hrst.2.1 hrst.2.2) fun j hj0 hj1 => by
        rw [hrst.2.2 j (by omega) (by omega)]; exact hgz j hj0 hj1
      simp only [Int.add_assoc] at hrec; exact And.intro (hrec.1.trans hrst.1) hrec.2
private theorem ext_reset_clears {buf : List Int} {pstart stop : Int} {es : List Int} (hc : ExtChain buf pstart stop es)
    (st : List Int) (hcov : SeenCovered st 1 es) (hgz : forall j, 1094 <= j -> j < 2187 -> aI64VecRefTyped st j = 0)
    : let st' := tls13_checked_ext_reset_typed buf pstart stop st; aI64VecLenTyped st' = aI64VecLenTyped st /\
    ScratchZero st' := by
  have hle := hc.le; unfold tls13_checked_ext_reset_typed; by_cases hgt : stop > pstart
  . simp only [hgt, dT, reduceDIte]; simpa only [Int.toNat_of_nonneg (show 0 <= stop - pstart by omega)] using
      ext_reset_loop_clears hc (stop - pstart).toNat st (by omega) hcov hgz
  . simp only [hgt, dF, reduceDIte]; have heq : stop = pstart := by omega
    subst heq; cases hc with
    | nil _ => exact And.intro trivial (sz_of_cov hcov hgz)
    | cons _ _ _ _ _ _ _ _ _ _ _ hrest => have := hrest.le; omega
theorem tls13_extensions_duplicate_rejected (buf : List Int) (pos end_v ctx : Int) (st : List Int)
    (hbounds : 0 <= pos /\ pos + 4 <= end_v /\ end_v <= aU8VecLenTyped buf) (hlen : 1 <= aI64VecLenTyped st)
    (hseen : tls13_checked_bitset_has_p_typed st 1 (aU8VecRefTyped buf pos * 256 + aU8VecRefTyped buf (pos + 1)) = true)
    (hfit : pos + 4 + (aU8VecRefTyped buf (pos + 2) * 256 + aU8VecRefTyped buf (pos + 3)) <= end_v)
    : tls13_checked_tls13_seen_rc_typed (tls13_checked_ext_entry_next_into_typed buf pos end_v ctx st) = -6 := by
  simp (discharger := omega) only [tls13_checked_ext_entry_next_into_typed, dF, dT, reduceDIte, get_u16be_eq,
    Int.add_assoc, Int.reduceAdd, hseen]
  exact (st_set_rc_props st (-6)).2.1 hlen
theorem tls13_extensions_psk_non_last_rejected (buf : List Int) (pos end_v : Int) (st : List Int) (hbounds : 0 <= pos /\
    pos + 4 <= end_v /\ end_v <= aU8VecLenTyped buf) (hlen : 1 <= aI64VecLenTyped st) (hpsk : aU8VecRefTyped buf pos *
    256 + aU8VecRefTyped buf (pos + 1) = 41) (hnotseen : tls13_checked_bitset_has_p_typed st 1 41 = false) (hfit : pos +
    4 + (aU8VecRefTyped buf (pos + 2) * 256 + aU8VecRefTyped buf (pos + 3)) < end_v) : tls13_checked_tls13_seen_rc_typed
    (tls13_checked_ext_entry_next_into_typed buf pos end_v 1 st) = -7 := by
  simp (discharger := omega) only [tls13_checked_ext_entry_next_into_typed, dF, dT, reduceDIte, get_u16be_eq,
    Int.add_assoc, Int.reduceAdd, hpsk, hnotseen, BN, Bool.false_eq_true, and_self, true_and]
  exact (st_set_rc_props st (-7)).2.1 hlen
private theorem fail_lift {A B C D E : Prop} (h : A /\ B /\ C /\ (D -> False)) : A /\ B /\ C /\ (D -> E) :=
  And.intro h.1 (And.intro h.2.1 (And.intro h.2.2.1 fun hd => (h.2.2.2 hd).elim))
private theorem ext_entry_next_into_props (buf : List Int) (p end_v ctx : Int) (st : List Int) (es : List Int)
    (hp0 : 0 <= p) (hpe : p <= end_v) (he : end_v <= aU8VecLenTyped buf) (hctx : 1 <= ctx /\ ctx <= 6)
    (hsm : SliceMatches st 1 es) (hgz : forall j, 1094 <= j -> j < 2187 -> aI64VecRefTyped st j = 0) :
    let st1 := tls13_checked_ext_entry_next_into_typed buf p end_v ctx st
    let dend := tls13_checked_tls13_seen_rc_typed st1
    aI64VecLenTyped st1 = aI64VecLenTyped st /\
    (forall j, 1094 <= j -> j < 2187 -> aI64VecRefTyped st1 j = 0) /\
    (dend < 0 -> SeenCovered st1 1 es) /\
    (dend >= 0 ->
      let etype := aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1)
      let elen := aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3)
      p + 4 + elen = dend /\ dend <= end_v /\ 0 <= elen /\ Not (Membership.mem es etype) /\
      (ctx = 1 /\ etype = 41 -> dend = end_v) /\ Tls13ValidExtension buf etype (p + 4) dend ctx /\
      SliceMatches st1 1 (es ++ [etype])) := by
  have hlen := hsm.1.1
  have fail_g : forall (s0 : List Int) (r : Int), r < 0 -> aI64VecLenTyped s0 = aI64VecLenTyped st ->
      (forall j, 1 <= j -> j < 2187 -> aI64VecRefTyped s0 j = aI64VecRefTyped st j) ->
      let st1 := tls13_checked_st_set_rc_typed s0 r
      aI64VecLenTyped st1 = aI64VecLenTyped st /\ (forall j, 1094 <= j -> j < 2187 -> aI64VecRefTyped st1 j = 0) /\
      (tls13_checked_tls13_seen_rc_typed st1 < 0 -> SeenCovered st1 1 es) /\
      (tls13_checked_tls13_seen_rc_typed st1 >= 0 -> False) := fun s0 r hr hl0 hk0 => by
    have hrc := st_set_rc_props s0 r; have hrv := hrc.2.1 (by omega)
    refine And.intro (hrc.1.trans hl0) (And.intro (fun j hj0 hj1 => ?_) (And.intro (fun _ => ?_) fun h => by omega))
    . rw [hrc.2.2.2 j (by omega), hk0 j (by omega) hj1]; exact hgz j hj0 hj1
    refine And.intro (by rw [hrc.1, hl0]; exact hlen) (And.intro (by omega) (And.intro (by omega) fun j hj0 hj1 hnz =>
      hsm.2.1.2.2.2 j hj0 hj1 ?_))
    rw [hrc.2.2.2 j hj0, hk0 j hj0 (by omega)] at hnz; exact hnz
  have fail := fun r hr => fail_g st r hr rfl fun _ _ _ => rfl
  dsimp only; unfold tls13_checked_ext_entry_next_into_typed; by_cases h4 : p + 4 > end_v
  . rw [dT h4]; exact fail_lift (fail (-1) (by omega))
  rw [dF h4]; simp (discharger := omega) only [get_u16be_eq, Int.add_assoc, Int.reduceAdd]
  have := alien_u8Ref_bounds buf p; have := alien_u8Ref_bounds buf (p + 1)
  have := alien_u8Ref_bounds buf (p + 2); have := alien_u8Ref_bounds buf (p + 3)
  generalize het : aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = etype
  have hrng : 0 <= etype /\ etype <= 65535 := by omega
  by_cases hfit : p + (4 + (aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3))) > end_v
  . rw [dT hfit]; exact fail_lift (fail (-1) (by omega))
  rw [dF hfit]; by_cases hdup : tls13_checked_bitset_has_p_typed st 1 etype = true
  . rw [dT hdup]; exact fail_lift (fail (-6) (by omega))
  rw [dF hdup]
  have hnotmem : Not (Membership.mem es etype) := fun hm => hdup ((hsm.2.2 etype hrng.1 hrng.2).2 hm)
  by_cases hpsk : ctx = 1 /\ etype = 41 /\ Ne (p + (4 + (aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p +
      3)))) end_v
  . rw [dT (by simp only [BN]; omega)]; exact fail_lift (fail (-7) (by omega))
  rw [dF (by simp only [BN]; omega)]
  have ok_mark : forall (elen nxt : Int) (st0 : List Int), elen = aU8VecRefTyped buf (p + 2) * 256 +
      aU8VecRefTyped buf (p + 3) -> nxt = p + (4 + elen) -> aI64VecLenTyped st0 = aI64VecLenTyped st ->
      (forall j, 1 <= j -> j < 1094 -> aI64VecRefTyped st0 j = aI64VecRefTyped st j) ->
      (forall j, 1094 <= j -> j < 2187 -> aI64VecRefTyped st0 j = 0) ->
      Tls13ValidExtension buf etype (p + 4) nxt ctx ->
      let st2 := tls13_checked_st_set_rc_typed (tls13_checked_bitset_set_typed st0 1 etype) nxt
      aI64VecLenTyped st2 = aI64VecLenTyped st /\ (forall j, 1094 <= j -> j < 2187 -> aI64VecRefTyped st2 j = 0) /\
      (tls13_checked_tls13_seen_rc_typed st2 < 0 -> SeenCovered st2 1 es) /\
      (tls13_checked_tls13_seen_rc_typed st2 >= 0 -> nxt = tls13_checked_tls13_seen_rc_typed st2 /\
        tls13_checked_tls13_seen_rc_typed st2 <= end_v /\ 0 <= elen /\ Not (Membership.mem es etype) /\ (ctx = 1 /\
        etype = 41 -> tls13_checked_tls13_seen_rc_typed st2 = end_v) /\ Tls13ValidExtension buf etype (p +
        4) (tls13_checked_tls13_seen_rc_typed st2) ctx /\ SliceMatches st2 1 (es ++ [etype])) := by
    intro elen nxt st0 hel hnx hl0 hlow0 hgz0 hve; dsimp only
    have hw0 : SliceWordsU60 st0 1 := And.intro (by rw [hl0]; exact hlen) (And.intro (by omega) (And.intro (by omega)
      fun i hi0 hi1 => by rw [hlow0 i hi0 hi1]; exact hsm.1.2.2.2 i hi0 hi1))
    have hset := bitset_set_props st0 1 etype hw0 hrng
    have hrc := st_set_rc_props (tls13_checked_bitset_set_typed st0 1 etype) nxt
    have hrv := hrc.2.1 (by rw [hset.2.1, hl0]; omega)
    have hw2 : SliceWordsU60 (tls13_checked_st_set_rc_typed (tls13_checked_bitset_set_typed st0 1 etype)
        nxt) 1 := And.intro (by rw [hrc.1, hset.2.1, hl0]; exact hlen) (And.intro (by omega)
        (And.intro (by omega) fun i hi0 hi1 => by rw [hrc.2.2.2 i hi0]; exact hset.1.2.2.2 i hi0 hi1))
    have hl2 : aI64VecLenTyped (tls13_checked_st_set_rc_typed (tls13_checked_bitset_set_typed st0 1 etype)
        nxt) = aI64VecLenTyped st := by rw [hrc.1, hset.2.1, hl0]
    refine And.intro hl2 (And.intro (fun j hj0 hj1 => ?_) (And.intro (fun h => by omega) fun _ => And.intro (by omega)
      (And.intro (by omega) (And.intro (by omega) (And.intro hnotmem (And.intro (fun hp =>
          by rw [hrv]; exact Decidable.byContradiction fun hne => hpsk (And.intro hp.1 (And.intro hp.2
          (by subst hnx hel; exact hne))))
      (And.intro (by rw [hrv]; exact hve) (And.intro hw2 (And.intro (And.intro (by rw [hl2]; exact hlen)
      (And.intro (by omega) (And.intro (by omega) fun j hj0 hj1 hnz => ?_))) fun e he0 he1 => ?_)))))))))
    . rw [hrc.2.2.2 j (by omega), hset.2.2.2.2 j (by omega) (by omega), hgz0 j hj0 hj1]
    . rw [hrc.2.2.2 j hj0] at hnz; by_cases hje : j = 1 + etype / 60
      . exact Exists.intro etype (And.intro (List.mem_append_right es (List.mem_singleton_self etype))
          (And.intro hrng.1 (And.intro hrng.2 hje)))
      . rw [hset.2.2.2.2 j (by omega) hje, hlow0 j hj0 hj1] at hnz; exact (hsm.2.1.2.2.2 j hj0 hj1 hnz).elim fun k hk =>
          Exists.intro k (And.intro (List.mem_append_left [etype] hk.1) hk.2)
    . rw [bitset_has_eval _ 1 e hw2 he0 he1, hrc.2.2.2 (1 + e / 60) (by omega), <- bitset_has_eval _ 1 e hset.1 he0 he1]
      by_cases hee : e = etype
      . subst hee; simp [hset.2.2.1]
      . rw [hset.2.2.2.1 e he0 he1 hee, bitset_has_eval st0 1 e hw0 he0 he1, hlow0 (1 + e / 60) (by omega) (by omega),
          <- bitset_has_eval st 1 e hsm.1 he0 he1, hsm.2.2 e he0 he1]; simp [hee]
  by_cases hks : ctx = 1 /\ etype = 51
  . rw [dT (by simp only [BN]; omega)]
    have hks_p := tls13_validate_key_share_ch_into_sound buf (p + 4) (p + (4 + (aU8VecRefTyped buf (p + 2) * 256 +
        aU8VecRefTyped buf (p + 3)))) st hlen hgz
    by_cases hok1 : tls13_checked_tls13_seen_rc_typed (tls13_checked_validate_key_share_ch_into_typed buf (p + 4) (p +
        (4 + (aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3)))) st) = 1
    . rw [dT hok1]; have hvks := hks_p.2.2.2 hok1
      refine ok_mark _ _ _ rfl rfl hks_p.1 hks_p.2.1 hks_p.2.2.1 ?_; rw [hks.1, hks.2]; unfold Tls13ValidExtension
      refine And.intro ((tls13_ext_allowed_in_ctx_iff 51 1).1 (by decide)) (And.intro (by omega) (And.intro (by omega)
        (And.intro (by omega) ?_)))
      simp only [Int.reduceEq, reduceIte]; exact And.intro hvks.2.1 (And.intro hvks.2.2.2.1 hvks.2.2.2.2)
    . rw [dF hok1]
      exact fail_lift (fail_g _ (-7) (by omega) hks_p.1 fun j hj0 hj1 => if h : j < 1094 then hks_p.2.1 j hj0 h else
        by rw [hks_p.2.2.1 j (by omega) hj1, hgz j (by omega) hj1])
  rw [dF (by simp only [BN]; omega)]
  by_cases heb : tls13_checked_tls13_validate_ext_body_typed buf etype (p + 4) (p + (4 + (aU8VecRefTyped buf (p + 2) *
      256 + aU8VecRefTyped buf (p + 3)))) ctx = true
  . rw [dF (by rw [heb]; decide)]
    exact ok_mark _ _ st rfl rfl rfl (fun _ _ _ => rfl) hgz (tls13_validate_ext_body_sound buf etype (p + 4) _ ctx heb)
  . rw [dT (by simpa only [Bool.not_eq_true', Bool.not_eq_true] using heb)]; exact fail_lift (fail (-7) (by omega))
private theorem ext_perm {buf : List Int} {ctx p e : Int} {s1 s2 : List Int} {hs : Bool}
    (heqv : forall x, Membership.mem s1 x <-> Membership.mem s2 x) (ht : Tls13ValidExtStream buf ctx p e s1 hs)
    : Tls13ValidExtStream buf ctx p e s2 hs := by
  induction ht generalizing s2 with
  | nil q _ h_sv hok_sv => exact Tls13ValidExtStream.nil q s2 h_sv hok_sv
  | cons q e l e'' s1' h_sv hq0 hqf he' het' hel' hnm hpsk hve hrest iht =>
    exact Tls13ValidExtStream.cons q e l e'' s2 h_sv hq0 hqf he' het' hel' (fun hm => hnm ((heqv e).2 hm)) hpsk hve
      (iht fun x => by simp [heqv x])
private theorem ext_fin {st0 st : List Int} {rc end_v : Int} {P : Prop} (hz : ScratchZero st0)
    (hl : aI64VecLenTyped st0 = aI64VecLenTyped st) (hrc : rc < 0 \/ rc = end_v) (hp : rc = end_v -> P)
    : let st' := tls13_checked_st_set_rc_typed st0 rc; aI64VecLenTyped st' = aI64VecLenTyped st /\ ScratchZero st' /\
    (tls13_checked_tls13_seen_rc_typed st' = end_v \/ tls13_checked_tls13_seen_rc_typed st' < 0) /\
    (tls13_checked_tls13_seen_rc_typed st' = end_v -> P) := by
  have h := st_set_rc_preserves_zero hz rc
  exact And.intro ((st_set_rc_props _ _).1.trans hl) (And.intro h.1 (And.intro (by rw [h.2]; omega)
    fun he => hp (by rw [<- h.2]; exact he)))
private theorem ext_fin2 {st0 st : List Int} {rc end_v : Int} {P : Prop} (hz : ScratchZero st0)
    (hl : aI64VecLenTyped st0 = aI64VecLenTyped st) (hrc : rc < 0 \/ rc = end_v) (hp : 0 <= end_v -> rc = end_v -> P)
    : let st' := tls13_checked_st_set_rc_typed st0 rc; aI64VecLenTyped st' = aI64VecLenTyped st /\ ScratchZero st' /\
    (tls13_checked_tls13_seen_rc_typed st' = end_v \/ tls13_checked_tls13_seen_rc_typed st' < 0) /\
    (0 <= end_v -> tls13_checked_tls13_seen_rc_typed st' = end_v -> P) :=
  have h := ext_fin (P := 0 <= end_v -> P) hz hl hrc fun h1 h2 => hp h2 h1
  And.intro h.1 (And.intro h.2.1 (And.intro h.2.2.1 fun h0 he => h.2.2.2 he h0))
private theorem extensions_loop_sound (m : Nat) : forall (buf : List Int) (pstart p end_v ctx : Int) (hasSv : Bool) (st
    : List Int) (es : List Int), 0 <= pstart -> pstart <= p -> p <= end_v -> end_v <= aU8VecLenTyped buf -> 1 <= ctx ->
    ctx <= 6 -> ExtChain buf pstart p es -> SliceMatches st 1 es -> (forall j, 1094 <= j -> j < 2187 -> aI64VecRefTyped
    st j = 0) -> let st' := tls13_checked_extensions_loop_typed buf pstart p end_v ctx hasSv st (m : Int) (by omega);
    aI64VecLenTyped st' = aI64VecLenTyped st /\ ScratchZero st' /\ (tls13_checked_tls13_seen_rc_typed st' = end_v \/
    tls13_checked_tls13_seen_rc_typed st' < 0) /\ (tls13_checked_tls13_seen_rc_typed st' = end_v -> Tls13ValidExtStream
    buf ctx p end_v es hasSv) := by
  intro buf pstart p end_v ctx hasSv st es hps0 hpsp hpe he hctx1 hctx6 hc hsm hgz
  induction m generalizing p st es hasSv with
  | zero =>
    rw [tls13_checked_extensions_loop_typed]; have hcl := ext_reset_clears hc st hsm.2.1 hgz; by_cases hdone : p = end_v
    . subst hdone; simp only [dT, reduceDIte, BN]; split
      . exact ext_fin hcl.2 hcl.1 (Or.inl (by omega)) fun h => by omega
      . rename_i hmsv; exact ext_fin hcl.2 hcl.1 (Or.inr rfl) fun _ => .nil p es hasSv fun h3 => by
          cases hasSv <;> simp_all
    . simp (discharger := omega) only [hdone, dF, dT, reduceDIte]
      exact ext_fin hcl.2 hcl.1 (Or.inl (by omega)) fun h => by omega
  | succ m ih =>
    rw [tls13_checked_extensions_loop_typed]; by_cases hdone : p = end_v
    . have hcl := ext_reset_clears hc st hsm.2.1 hgz; subst hdone; simp only [dT, reduceDIte, BN]; split
      . exact ext_fin hcl.2 hcl.1 (Or.inl (by omega)) fun h => by omega
      . rename_i hmsv; exact ext_fin hcl.2 hcl.1 (Or.inr rfl) fun _ => .nil p es hasSv fun h3 => by
          cases hasSv <;> simp_all
    simp (discharger := omega) only [hdone, dF, reduceDIte, BN, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
    have hent := ext_entry_next_into_props buf p end_v ctx st es (by omega) hpe he (And.intro hctx1 hctx6) hsm hgz
    generalize hs1 : tls13_checked_ext_entry_next_into_typed buf p end_v ctx st = st1 at hent |-
    split
    . rename_i hbad; have hdneg : tls13_checked_tls13_seen_rc_typed st1 < 0 := Decidable.byContradiction fun hge => by
        have := hent.2.2.2 (by omega); omega
      have hcl := ext_reset_clears hc _ (hent.2.2.1 hdneg) hent.2.1; simp only [hdneg, dT, reduceDIte]
      exact ext_fin hcl.2 (hcl.1.trans hent.1) (Or.inl hdneg) fun h => by omega
    rename_i hok0; have hok := hent.2.2.2 (by omega)
    simp (discharger := omega) only [get_u16be_eq, Int.add_assoc, Int.reduceAdd] at hok |-
    have hor : (if _h : hasSv = true then true else
        decide (aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = 43)) =
        (hasSv || decide (aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = 43)) := by cases hasSv <;> simp
    rw [hor]; have hc' : ExtChain buf pstart (tls13_checked_tls13_seen_rc_typed st1)
        (es ++ [aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1)]) :=
      hc.snoc (by omega) (by omega) (by omega) rfl rfl hok.2.2.1 (by omega)
    have hrec := ih (tls13_checked_tls13_seen_rc_typed st1)
      (hasSv || decide (aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = 43)) _ _ (by omega) (by omega) hc'
      hok.2.2.2.2.2.2 hent.2.1
    refine And.intro (hrec.1.trans hent.1) (And.intro hrec.2.1 (And.intro hrec.2.2.1 fun hend => ?_))
    have hperm : forall x, Membership.mem (es ++ [aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1)]) x <->
        Membership.mem ((aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1)) :: es) x := fun x => by
      simp only [List.mem_append, List.mem_cons, List.mem_singleton, List.not_mem_nil, or_false]; exact Or.comm
    have htail := ext_perm hperm (hrec.2.2.2 hend)
    have hq : p + 4 + (aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3)) =
        tls13_checked_tls13_seen_rc_typed st1 := by omega
    rw [<- hq] at htail
    exact Tls13ValidExtStream.cons p _ _ end_v es hasSv (by omega) (by omega) he rfl rfl hok.2.2.2.1
      (fun hp => by rw [hq]; exact hok.2.2.2.2.1 hp) (by rw [hq]; exact hok.2.2.2.2.2.1) htail
theorem tls13_validate_extensions_into_sound (buf : List Int) (pos end_v ctx : Int) (st : List Int) :
    (aI64VecLenTyped st < 2187 ->
      tls13_checked_tls13_seen_rc_typed (tls13_checked_tls13_validate_extensions_into_typed buf pos end_v ctx
          st) = -1) /\ (ScratchZero st ->
      let st' := tls13_checked_tls13_validate_extensions_into_typed buf pos end_v ctx st
      aI64VecLenTyped st' = aI64VecLenTyped st /\ ScratchZero st' /\
      (tls13_checked_tls13_seen_rc_typed st' = end_v \/ tls13_checked_tls13_seen_rc_typed st' < 0) /\
      (0 <= end_v -> tls13_checked_tls13_seen_rc_typed st' = end_v ->
        0 <= pos /\ pos <= end_v /\ end_v <= aU8VecLenTyped buf /\ 1 <= ctx /\ ctx <= 6 /\
        Tls13ValidExtStream buf ctx pos end_v [] false)) := by
  refine And.intro (fun hsm => ?_) (fun hz => ?_)
  . simp only [tls13_checked_tls13_validate_extensions_into_typed, hsm, dT, reduceDIte, dite_eq_ite, ite_self]
    exact st_set_rc_neg1_small st hsm
  have hl := hz.1
  by_cases hbad : pos < 0 \/ end_v < 0 \/ pos > end_v \/ end_v > aU8VecLenTyped buf \/ ctx < 1 \/ ctx > 6
  . simp (discharger := omega) only [tls13_checked_tls13_validate_extensions_into_typed, dT, reduceDIte, BN]
    exact ext_fin2 hz rfl (Or.inl (by omega)) fun h0 h => by omega
  simp (discharger := omega) only [tls13_checked_tls13_validate_extensions_into_typed, dF, reduceDIte, BN]
  by_cases hdone : pos = end_v
  . subst hdone; simp only [dT, reduceDIte]; split
    . exact ext_fin2 hz rfl (Or.inl (by omega)) fun h0 h => by omega
    . exact ext_fin2 hz rfl (Or.inr rfl) fun _ _ => And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
        (And.intro (by omega) (And.intro (by omega) (.nil pos [] false fun h => by omega)))))
  simp only [hdone, dF, reduceDIte]
  have hlp := extensions_loop_sound (end_v - pos).toNat buf pos pos end_v ctx false st [] (by omega) (by omega)
    (by omega) (by omega) (by omega) (by omega) (.nil pos) (sm_empty hl (by omega) (by omega) fun j hj0 hj1 => hz.2 j
    (by omega) (by omega)) fun j hj0 hj1 => hz.2 j (by omega) hj1
  simp only [Int.toNat_of_nonneg (show 0 <= end_v - pos by omega)] at hlp
  exact And.intro hlp.1 (And.intro hlp.2.1 (And.intro hlp.2.2.1 fun _ hok => And.intro (by omega) (And.intro (by omega)
    (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (hlp.2.2.2 hok)))))))
theorem tls13_validate_extensions_sound (buf : List Int) (pos end_v ctx : Int) (hend : 0 <= end_v)
    : tls13_checked_tls13_validate_extensions_typed buf pos end_v ctx = end_v -> 0 <= pos /\ pos <= end_v /\
    end_v <= aU8VecLenTyped buf /\ 1 <= ctx /\ ctx <= 6 /\ Tls13ValidExtStream buf ctx pos end_v [] false := by
  intro hok; by_cases hbad : pos < 0 \/ end_v < 0 \/ pos > end_v \/ end_v > aU8VecLenTyped buf \/ ctx < 1 \/ ctx > 6
  . simp (discharger := omega) only [tls13_checked_tls13_validate_extensions_typed, dT, reduceDIte, BN] at hok; omega
  simp (discharger := omega) only [tls13_checked_tls13_validate_extensions_typed, dF, reduceDIte, BN] at hok
  by_cases hdone : pos = end_v
  . subst hdone; simp only [dT, reduceDIte] at hok; split at hok
    . omega
    . exact And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
        (.nil pos [] false fun h => by omega)))))
  simp only [hdone, dF, reduceDIte] at hok
  exact ((tls13_validate_extensions_into_sound buf pos end_v ctx _).2 tls13_seen_make_empty.1).2.2.2 hend hok
/-! ## Section 5: Independent RFC 8446 Section 4 Handshake Specifications & Zero-Alloc Theorems -/
/-- Independent RFC 8446 Section 4.4.2 CertificateEntry list inductive specification (`ctx = 6`). -/
inductive Tls13ValidCertEntries (buf : List Int) : Int -> Int -> Prop where
  | nil (p : Int) : Tls13ValidCertEntries buf p p
  | cons (p clen elen end_v : Int) : 0 <= p -> p + 3 + clen + 2 + elen <= end_v -> end_v <= aU8VecLenTyped buf ->
      aU8VecRefTyped buf p * 65536 + aU8VecRefTyped buf (p + 1) * 256 + aU8VecRefTyped buf (p + 2) = clen ->
      1 <= clen -> aU8VecRefTyped buf (p + 3 + clen) * 256 + aU8VecRefTyped buf (p + 3 + clen + 1) = elen ->
      Tls13ValidExtStream buf 6 (p + 3 + clen + 2) (p + 3 + clen + 2 + elen) [] false ->
      Tls13ValidCertEntries buf (p + 3 + clen + 2 + elen) end_v -> Tls13ValidCertEntries buf p end_v
/-- Independent RFC 8446 Section 4.1.2 ClientHello body specification (`elen >= 8`, `ctx = 1`). -/
def Tls13ValidClientHello (buf : List Int) (bpos bend : Int) : Prop := 0 <= bpos /\ bpos + 35 <= bend /\ bend <=
  aU8VecLenTyped buf /\ aU8VecRefTyped buf bpos * 256 + aU8VecRefTyped buf (bpos + 1) = 771 /\
  let sidLen := aU8VecRefTyped buf (bpos + 34); let csPos := bpos + 35 + sidLen; sidLen <= 32 /\ csPos + 2 <= bend /\
  let csLen := aU8VecRefTyped buf csPos * 256 + aU8VecRefTyped buf (csPos + 1); let cmPos := csPos + 2 + csLen; 2 <=
  csLen /\ csLen <= 65534 /\ csLen % 2 = 0 /\ cmPos + 4 <= bend /\ aU8VecRefTyped buf cmPos = 1 /\ aU8VecRefTyped buf
  (cmPos + 1) = 0 /\ let elen := aU8VecRefTyped buf (cmPos + 2) * 256 + aU8VecRefTyped buf (cmPos + 3); 8 <= elen /\
  cmPos + 4 + elen = bend /\ Tls13ValidExtStream buf 1 (cmPos + 4) bend [] false
/-- RFC 8446 Section 4.1.3 SH/HRR body (`elen >= 6`; `ctx = 3` iff the exact HRR random, else `ctx = 2`). -/
def Tls13ValidServerHello (buf : List Int) (bpos bend : Int) : Prop := 0 <= bpos /\ bpos + 35 <= bend /\
  bend <= aU8VecLenTyped buf /\ aU8VecRefTyped buf bpos * 256 + aU8VecRefTyped buf (bpos + 1) = 771 /\
  let sidLen := aU8VecRefTyped buf (bpos + 34); let csPos := bpos + 35 + sidLen; sidLen <= 32 /\ csPos + 5 <= bend /\
  aU8VecRefTyped buf (csPos + 2) = 0 /\
  let elen := aU8VecRefTyped buf (csPos + 3) * 256 + aU8VecRefTyped buf (csPos + 4); 6 <= elen /\
  csPos + 5 + elen = bend /\ ((Tls13IsHrrRandom buf (bpos + 2) /\ Tls13ValidExtStream buf 3 (csPos + 5) bend [] false)
  \/ (Not (Tls13IsHrrRandom buf (bpos + 2)) /\ Tls13ValidExtStream buf 2 (csPos + 5) bend [] false))
/-- Independent RFC 8446 Section 4.6.1 NewSessionTicket body specification (`elen <= 65534`, `ctx = 5`). -/
def Tls13ValidNewSessionTicket (buf : List Int) (bpos bend : Int) : Prop := 0 <= bpos /\ bpos + 9 <= bend /\
  bend <= aU8VecLenTyped buf /\ aU8VecRefTyped buf bpos * 16777216 + aU8VecRefTyped buf (bpos + 1)
  * 65536 + aU8VecRefTyped buf (bpos + 2) * 256 + aU8VecRefTyped buf (bpos + 3) <= 604800 /\
  let nlen := aU8VecRefTyped buf (bpos + 8); let tpos := bpos + 9 + nlen; tpos + 2 <= bend /\
  let tlen := aU8VecRefTyped buf tpos * 256 + aU8VecRefTyped buf (tpos + 1); let epos := tpos + 2 + tlen; 1 <= tlen /\
  epos + 2 <= bend /\ let elen := aU8VecRefTyped buf epos * 256 + aU8VecRefTyped buf (epos + 1); elen <= 65534 /\
  epos + 2 + elen = bend /\ Tls13ValidExtStream buf 5 (epos + 2) bend [] false
/-- Independent RFC 8446 Section 4.3.1 EncryptedExtensions body specification (`ctx = 4`). -/
def Tls13ValidEncryptedExtensions (buf : List Int) (bpos bend : Int) : Prop := 0 <= bpos /\ bpos + 2 <= bend /\
  bend <= aU8VecLenTyped buf /\ let elen := aU8VecRefTyped buf bpos * 256 + aU8VecRefTyped buf (bpos + 1); bpos + 2 +
  elen = bend /\ Tls13ValidExtStream buf 4 (bpos + 2) bend [] false
/-- Independent RFC 8446 Section 4.4.2 Certificate body specification. -/
def Tls13ValidCertificate (buf : List Int) (bpos bend : Int) : Prop := 0 <= bpos /\ bpos < bend /\
  bend <= aU8VecLenTyped buf /\ let ctxLen := aU8VecRefTyped buf bpos; let lpos := bpos + 1 + ctxLen; lpos + 3 <= bend
  /\ let llen := aU8VecRefTyped buf lpos * 65536 + aU8VecRefTyped buf (lpos + 1) * 256 + aU8VecRefTyped buf (lpos + 2);
  lpos + 3 + llen = bend /\ Tls13ValidCertEntries buf (lpos + 3) bend
/-- RFC 8446 Section 4 handshake message spec for all 8 core types (Section 4.4.4 Finished sizes 32/48). -/
def Tls13ValidHandshake (buf : List Int) (pos next : Int) : Prop := 0 <= pos /\ pos + 4 <= next /\ next <=
  aU8VecLenTyped buf /\ let mtype := aU8VecRefTyped buf pos;
  let blen := aU8VecRefTyped buf (pos + 1) * 65536 + aU8VecRefTyped buf (pos + 2) * 256 + aU8VecRefTyped buf (pos + 3);
  next = pos + 4 + blen /\ ((mtype = 1 /\ Tls13ValidClientHello buf (pos + 4) next) \/ (mtype = 2 /\
  Tls13ValidServerHello buf (pos + 4) next) \/ (mtype = 4 /\ Tls13ValidNewSessionTicket buf (pos + 4) next) \/ (mtype =
  8 /\ Tls13ValidEncryptedExtensions buf (pos + 4) next) \/ (mtype = 11 /\ Tls13ValidCertificate buf (pos + 4) next) \/
  (mtype = 15 /\ pos + 8 <= next /\ let slen := aU8VecRefTyped buf (pos + 6) * 256 + aU8VecRefTyped buf (pos + 7); 1 <=
  slen /\ pos + 8 + slen = next) \/ (mtype = 20 /\ (blen = 32 \/ blen = 48)) \/ (mtype = 24 /\ blen = 1 /\
  (aU8VecRefTyped buf (pos + 4) = 0 \/ aU8VecRefTyped buf (pos + 4) = 1)))
private theorem validate_ext_vec_into_props (buf : List Int) (pos bend ctx minE maxE : Int) (st : List Int)
    (hbounds : 0 <= pos /\ pos <= bend /\ bend <= aU8VecLenTyped buf) (hz : ScratchZero st) :
    let st' := tls13_checked_validate_ext_vec_into_typed buf pos bend ctx minE maxE st
    aI64VecLenTyped st' = aI64VecLenTyped st /\
    ScratchZero st' /\
    (tls13_checked_tls13_seen_rc_typed st' = bend \/ tls13_checked_tls13_seen_rc_typed st' < 0) /\
    (tls13_checked_tls13_seen_rc_typed st' = bend -> pos + 2 <= bend /\
      let elen := aU8VecRefTyped buf pos * 256 + aU8VecRefTyped buf (pos + 1)
      minE <= elen /\ elen <= maxE /\ pos + 2 + elen = bend /\
      Tls13ValidExtStream buf ctx (pos + 2) bend [] false) := by
  dsimp only; unfold tls13_checked_validate_ext_vec_into_typed; by_cases h2 : pos + 2 > bend
  . simp only [h2, dT, reduceDIte]; exact ext_fin hz rfl (Or.inl (by omega)) fun h => by omega
  simp (discharger := omega) only [h2, dF, reduceDIte, BN, get_u16be_eq]; split
  . exact ext_fin hz rfl (Or.inl (by omega)) fun h => by omega
  split
  . exact ext_fin hz rfl (Or.inl (by omega)) fun h => by omega
  have hs := (tls13_validate_extensions_into_sound buf (pos + 2) bend ctx st).2 hz
  exact And.intro hs.1 (And.intro hs.2.1 (And.intro hs.2.2.1 fun hok => And.intro (by omega) (And.intro (by omega)
    (And.intro (by omega) (And.intro (by omega) (hs.2.2.2 (by omega) hok).2.2.2.2.2)))))
private theorem ev_step {buf : List Int} {P bend ctx minE maxE : Int} {st : List Int} {Q : Prop} (hb : 0 <= P /\ P <=
    bend /\ bend <= aU8VecLenTyped buf) (hz : ScratchZero st) (hq : (P + 2 <= bend /\ minE <= aU8VecRefTyped buf P * 256
    + aU8VecRefTyped buf (P + 1) /\ aU8VecRefTyped buf P * 256 + aU8VecRefTyped buf (P + 1) <= maxE /\ P + 2 +
    (aU8VecRefTyped buf P * 256 + aU8VecRefTyped buf (P + 1)) = bend /\ Tls13ValidExtStream buf ctx (P + 2) bend []
    false) -> Q) : let st' := tls13_checked_validate_ext_vec_into_typed buf P bend ctx minE maxE st; aI64VecLenTyped st'
    = aI64VecLenTyped st /\ ScratchZero st' /\ (tls13_checked_tls13_seen_rc_typed st' = bend \/
    tls13_checked_tls13_seen_rc_typed st' < 0) /\ (tls13_checked_tls13_seen_rc_typed st' = bend -> Q) :=
  have hev := validate_ext_vec_into_props buf P bend ctx minE maxE st hb hz
  And.intro hev.1 (And.intro hev.2.1 (And.intro hev.2.2.1 fun hok => hq (hev.2.2.2 hok)))
theorem tls13_validate_client_hello_into_sound (buf : List Int) (bpos bend : Int) (st : List Int)
    (hbounds : 0 <= bpos /\ bpos <= bend /\ bend <= aU8VecLenTyped buf) (hz : ScratchZero st)
    : let st' := tls13_checked_validate_client_hello_into_typed buf bpos bend st; aI64VecLenTyped st' = aI64VecLenTyped
    st /\ ScratchZero st' /\ (tls13_checked_tls13_seen_rc_typed st' = bend \/ tls13_checked_tls13_seen_rc_typed st' < 0)
    /\ (tls13_checked_tls13_seen_rc_typed st' = bend -> Tls13ValidClientHello buf bpos bend) := by
  dsimp only; unfold tls13_checked_validate_client_hello_into_typed Tls13ValidClientHello
  by_cases h35 : bpos + 35 > bend
  . simp only [h35, dT, reduceDIte]; exact ext_fin hz rfl (Or.inl (by omega)) fun h => by omega
  have := alien_u8Ref_bounds buf (bpos + 34)
  rw [dF h35]; simp (discharger := omega) only [BN, get_u16be_eq, get_u8_eq, Int.add_assoc, Int.reduceAdd]
  repeat' (split; (exact ext_fin hz rfl (Or.inl (by omega)) fun h => by omega))
  (try simp only [Bool.not_eq_true', Bool.not_eq_false, decide_eq_false_iff_not, decide_eq_true_eq,
    Decidable.not_not] at *)
  refine ev_step (by omega) hz fun h' => ?_
  simp only [Int.add_assoc, Int.reduceAdd] at h' |-
  exact And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
    (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
    (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) h'.2.2.2.2)))))))))))))
theorem tls13_validate_server_hello_into_sound (buf : List Int) (bpos bend : Int) (st : List Int)
    (hbounds : 0 <= bpos /\ bpos <= bend /\ bend <= aU8VecLenTyped buf) (hz : ScratchZero st)
    : let st' := tls13_checked_validate_server_hello_into_typed buf bpos bend st; aI64VecLenTyped st' = aI64VecLenTyped
    st /\ ScratchZero st' /\ (tls13_checked_tls13_seen_rc_typed st' = bend \/ tls13_checked_tls13_seen_rc_typed st' < 0)
    /\ (tls13_checked_tls13_seen_rc_typed st' = bend -> Tls13ValidServerHello buf bpos bend) := by
  dsimp only; unfold tls13_checked_validate_server_hello_into_typed Tls13ValidServerHello
  by_cases h35 : bpos + 35 > bend
  . simp only [h35, dT, reduceDIte]; exact ext_fin hz rfl (Or.inl (by omega)) fun h => by omega
  have := alien_u8Ref_bounds buf (bpos + 34)
  rw [dF h35]; simp (discharger := omega) only [BN, get_u16be_eq, get_u8_eq, Int.add_assoc, Int.reduceAdd]
  repeat' (split; (exact ext_fin hz rfl (Or.inl (by omega)) fun h => by omega))
  (try simp only [Bool.not_eq_true', Bool.not_eq_false, decide_eq_false_iff_not, decide_eq_true_eq,
    Decidable.not_not] at *)
  have hh := tls13_hrr_random_iff buf (bpos + 2)
  split <;> rename_i hr <;> refine ev_step (by omega) hz fun h' => ?_ <;>
    simp only [Int.add_assoc, Int.reduceAdd] at h' |- <;>
    refine And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
      (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) ?_))))))))
  . exact Or.inl (And.intro (hh.1 hr) h'.2.2.2.2)
  . exact Or.inr (And.intro (fun h => hr (hh.2 h)) h'.2.2.2.2)
theorem tls13_validate_new_session_ticket_into_sound (buf : List Int) (bpos bend : Int) (st : List Int)
    (hbounds : 0 <= bpos /\ bpos <= bend /\ bend <= aU8VecLenTyped buf) (hz : ScratchZero st)
    : let st' := tls13_checked_validate_new_session_ticket_into_typed buf bpos bend st; aI64VecLenTyped st' =
    aI64VecLenTyped st /\ ScratchZero st' /\ (tls13_checked_tls13_seen_rc_typed st' = bend \/
    tls13_checked_tls13_seen_rc_typed st' < 0) /\ (tls13_checked_tls13_seen_rc_typed st' = bend ->
    Tls13ValidNewSessionTicket buf bpos bend) := by
  dsimp only; unfold tls13_checked_validate_new_session_ticket_into_typed Tls13ValidNewSessionTicket
  by_cases h9 : bpos + 9 > bend
  . simp only [h9, dT, reduceDIte]; exact ext_fin hz rfl (Or.inl (by omega)) fun h => by omega
  have := alien_u8Ref_bounds buf (bpos + 8)
  rw [dF h9]; simp (discharger := omega) only [BN, get_u32be_eq, get_u8_eq, Int.add_assoc, Int.reduceAdd]
  repeat' (split; (exact ext_fin hz rfl (Or.inl (by omega)) fun h => by omega))
  (try simp (discharger := omega) only [get_u16be_eq, Int.add_assoc, Int.reduceAdd] at *)
  (try simp only [Bool.not_eq_true', Bool.not_eq_false, decide_eq_false_iff_not, decide_eq_true_eq,
    Decidable.not_not] at *)
  refine ev_step (by omega) hz fun h' => ?_
  simp only [Int.add_assoc, Int.reduceAdd] at h' |-
  exact And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
    (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) h'.2.2.2.2))))))))
theorem tls13_validate_encrypted_extensions_into_sound (buf : List Int) (bpos bend : Int) (st : List Int)
    (hbounds : 0 <= bpos /\ bpos <= bend /\ bend <= aU8VecLenTyped buf) (hz : ScratchZero st)
    : let st' := tls13_checked_validate_ext_vec_into_typed buf bpos bend 4 0 65535 st; aI64VecLenTyped st' =
    aI64VecLenTyped st /\ ScratchZero st' /\ (tls13_checked_tls13_seen_rc_typed st' = bend \/
    tls13_checked_tls13_seen_rc_typed st' < 0) /\ (tls13_checked_tls13_seen_rc_typed st' = bend ->
    Tls13ValidEncryptedExtensions buf bpos bend) := by
  -- the vector validator is unfolded here, not through `ev_step`, so a change to it fails this theorem itself
  dsimp only; unfold tls13_checked_validate_ext_vec_into_typed Tls13ValidEncryptedExtensions
  by_cases h2 : bpos + 2 > bend
  . simp only [h2, dT, reduceDIte]; exact ext_fin hz rfl (Or.inl (by omega)) fun h => by omega
  simp (discharger := omega) only [h2, dF, reduceDIte, BN, get_u16be_eq]; split
  . exact ext_fin hz rfl (Or.inl (by omega)) fun h => by omega
  split
  . exact ext_fin hz rfl (Or.inl (by omega)) fun h => by omega
  have hs := (tls13_validate_extensions_into_sound buf (bpos + 2) bend 4 st).2 hz
  exact And.intro hs.1 (And.intro hs.2.1 (And.intro hs.2.2.1 fun hok => And.intro hbounds.1 (And.intro (by omega)
    (And.intro hbounds.2.2 (And.intro (by omega) (hs.2.2.2 (by omega) hok).2.2.2.2.2)))))
private theorem ei_facts {buf : List Int} {a b : Int} {st S : List Int} (hz : ScratchZero st) (hS :
    tls13_checked_tls13_validate_extensions_into_typed buf a b 6 st = S) : aI64VecLenTyped S = aI64VecLenTyped st /\
    ScratchZero S /\ (tls13_checked_tls13_seen_rc_typed S = b \/ tls13_checked_tls13_seen_rc_typed S < 0) /\ (0 <= b ->
    tls13_checked_tls13_seen_rc_typed S = b -> Tls13ValidExtStream buf 6 a b [] false) := by
  subst hS; have h := (tls13_validate_extensions_into_sound buf a b 6 st).2 hz
  exact And.intro h.1 (And.intro h.2.1 (And.intro h.2.2.1 fun h0 h1 => (h.2.2.2 h0 h1).2.2.2.2.2))
private theorem ce_fail {st : List Int} {p r : Int} {Q : Prop} (hz : ScratchZero st) (hr : r < 0) (hp : 0 <= p)
    : let st1 := tls13_checked_st_set_rc_typed st r; aI64VecLenTyped st1 = aI64VecLenTyped st /\ ScratchZero st1 /\
    (tls13_checked_tls13_seen_rc_typed st1 > p -> Q) := by
  have h := st_set_rc_preserves_zero hz r; exact And.intro (st_set_rc_props _ _).1 (And.intro h.1 fun hg => by omega)
private theorem cert_entry_next_into_props (buf : List Int) (p end_v : Int) (st : List Int)
    (hp0 : 0 <= p) (hpe : p <= end_v) (he : end_v <= aU8VecLenTyped buf) (hz : ScratchZero st) :
    let st1 := tls13_checked_cert_entry_next_into_typed buf p end_v st
    let nxt := tls13_checked_tls13_seen_rc_typed st1
    aI64VecLenTyped st1 = aI64VecLenTyped st /\
    ScratchZero st1 /\
    (nxt > p ->
      let clen := aU8VecRefTyped buf p * 65536 + aU8VecRefTyped buf (p + 1) * 256 + aU8VecRefTyped buf (p + 2)
      let elen := aU8VecRefTyped buf (p + 3 + clen) * 256 + aU8VecRefTyped buf (p + 3 + clen + 1)
      1 <= clen /\ p + 3 + clen + 2 + elen = nxt /\ nxt <= end_v /\
      Tls13ValidExtStream buf 6 (p + 3 + clen + 2) nxt [] false) := by
  dsimp only; unfold tls13_checked_cert_entry_next_into_typed; by_cases h3 : p + 3 > end_v
  . simp only [h3, dT, reduceDIte]; exact ce_fail hz (by omega) hp0
  have := alien_u8Ref_bounds buf p; have := alien_u8Ref_bounds buf (p + 1); have := alien_u8Ref_bounds buf (p + 2)
  simp (discharger := omega) only [h3, dF, reduceDIte, get_u24be_eq, Int.add_assoc, Int.reduceAdd]
  repeat' (split; (exact ce_fail hz (by omega) hp0))
  (try simp (discharger := omega) only [get_u16be_eq, Int.add_assoc, Int.reduceAdd] at *)
  generalize hS : tls13_checked_tls13_validate_extensions_into_typed buf _ _ 6 st = S; have hs := ei_facts hz hS
  refine And.intro hs.1 (And.intro hs.2.1 fun hgt => ?_); have hrc := hs.2.2.1.resolve_right (by omega)
  have hst := hs.2.2.2 (by omega) hrc; simp only [Int.add_assoc, Int.reduceAdd, hrc] at hst |-
  exact And.intro (by omega) (And.intro trivial (And.intro (by omega) hst))
theorem tls13_cert_entries_loop_into_sound (m : Nat) : forall (buf : List Int) (p end_v : Int) (st : List Int),
    0 <= p -> p <= end_v -> end_v <= aU8VecLenTyped buf -> ScratchZero st ->
    let st' := tls13_checked_cert_entries_loop_into_typed buf p end_v st (m : Int) (by omega); aI64VecLenTyped st' =
    aI64VecLenTyped st /\ ScratchZero st' /\ (tls13_checked_tls13_seen_rc_typed st' = end_v \/
    tls13_checked_tls13_seen_rc_typed st' < 0) /\ (tls13_checked_tls13_seen_rc_typed st' = end_v ->
    Tls13ValidCertEntries buf p end_v) := by
  intro buf p end_v st hp0 hpe he hz; induction m generalizing p st with
  | zero =>
    rw [tls13_checked_cert_entries_loop_into_typed]; by_cases hdone : p = end_v
    . subst hdone; simp only [dT, reduceDIte]; exact ext_fin hz rfl (Or.inr rfl) fun _ => .nil p
    . simp (discharger := omega) only [hdone, dF, dT, reduceDIte]; exact ext_fin hz rfl (Or.inl (by omega)) fun h => by
        omega
  | succ m ih =>
    rw [tls13_checked_cert_entries_loop_into_typed]; by_cases hdone : p = end_v
    . subst hdone; simp only [dT, reduceDIte]; exact ext_fin hz rfl (Or.inr rfl) fun _ => .nil p
    simp (discharger := omega) only [hdone, dF, reduceDIte, BN, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
    have hent := cert_entry_next_into_props buf p end_v st hp0 hpe he hz
    generalize tls13_checked_cert_entry_next_into_typed buf p end_v st = st1 at hent |-
    split
    . split
      . rename_i hneg; exact And.intro hent.1 (And.intro hent.2.1 (And.intro (Or.inr hneg) fun h => by omega))
      . exact ext_fin hent.2.1 hent.1 (Or.inl (by omega)) fun h => by omega
    have hok := hent.2.2 (by omega)
    have hrec := ih (tls13_checked_tls13_seen_rc_typed st1) st1 (by omega) (by omega) hent.2.1
    refine And.intro (hrec.1.trans hent.1) (And.intro hrec.2.1 (And.intro hrec.2.2.1 fun hend => ?_))
    have htail := hrec.2.2.2 hend; rw [<- hok.2.1] at htail
    exact Tls13ValidCertEntries.cons p _ _ end_v hp0 (by omega) he rfl hok.1 rfl (by rw [hok.2.1]; exact hok.2.2.2)
      htail
theorem tls13_validate_certificate_into_sound (buf : List Int) (bpos bend : Int) (st : List Int)
    (hbounds : 0 <= bpos /\ bpos <= bend /\ bend <= aU8VecLenTyped buf) (hz : ScratchZero st)
    : let st' := tls13_checked_validate_certificate_into_typed buf bpos bend st; aI64VecLenTyped st' = aI64VecLenTyped
    st /\ ScratchZero st' /\ (tls13_checked_tls13_seen_rc_typed st' = bend \/ tls13_checked_tls13_seen_rc_typed st' < 0)
    /\ (tls13_checked_tls13_seen_rc_typed st' = bend -> Tls13ValidCertificate buf bpos bend) := by
  dsimp only; unfold tls13_checked_validate_certificate_into_typed Tls13ValidCertificate; by_cases hge : bpos >= bend
  . simp only [hge, dT, reduceDIte]; exact ext_fin hz rfl (Or.inl (by omega)) fun h => by omega
  have := alien_u8Ref_bounds buf bpos
  simp (discharger := omega) only [hge, dF, reduceDIte, BN, get_u8_eq, Int.add_assoc, Int.reduceAdd]
  repeat' (split; (exact ext_fin hz rfl (Or.inl (by omega)) fun h => by omega))
  (try simp only [Bool.not_eq_true', Bool.not_eq_false, decide_eq_false_iff_not, decide_eq_true_eq,
    Decidable.not_not] at *)
  have h24 := get_u24be_eq buf (bpos + (1 + aU8VecRefTyped buf bpos)); simp only [Int.add_assoc, Int.reduceAdd] at h24
  have hlp := tls13_cert_entries_loop_into_sound (bend - (bpos + (1 + (aU8VecRefTyped buf bpos + 3)))).toNat buf
    (bpos + (1 + (aU8VecRefTyped buf bpos + 3))) bend st (by omega) (by omega) (by omega) hz
  simp only [Int.toNat_of_nonneg (show 0 <= bend - (bpos + (1 + (aU8VecRefTyped buf bpos + 3))) by omega)] at hlp
  refine And.intro hlp.1 (And.intro hlp.2.1 (And.intro hlp.2.2.1 fun hok => ?_))
  (try simp only [Int.add_assoc, Int.reduceAdd])
  exact And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
    (hlp.2.2.2 hok)))))
theorem tls13_validate_cert_verify_iff (buf : List Int) (bpos bend : Int)
    (hbounds : 0 <= bpos /\ bpos <= bend /\ bend <= aU8VecLenTyped buf) :
    tls13_checked_validate_cert_verify_typed buf bpos bend = bend <-> (bpos + 4 <= bend /\
       let slen := aU8VecRefTyped buf (bpos + 2) * 256 + aU8VecRefTyped buf (bpos + 3)
       1 <= slen /\ bpos + 4 + slen = bend) := by
  by_cases h4 : bpos + 4 > bend
  . simp only [tls13_checked_validate_cert_verify_typed, h4, dT, reduceDIte]; omega
  simp (discharger := omega) only [tls13_checked_validate_cert_verify_typed, h4, dF, reduceDIte, BN, get_u16be_eq,
    Int.add_assoc, Int.reduceAdd]
  split <;> omega
theorem tls13_validate_finished_iff (bpos bend : Int) (hb0 : 0 <= bend)
    : tls13_checked_validate_finished_typed bpos bend = bend <-> (bend - bpos = 32 \/ bend - bpos = 48) := by
  simp only [tls13_checked_validate_finished_typed, BN]; split <;> omega
theorem tls13_validate_key_update_iff (buf : List Int) (bpos bend : Int) (hbounds : 0 <= bpos /\ bpos <= bend /\ bend <=
    aU8VecLenTyped buf) : tls13_checked_validate_key_update_typed buf bpos bend = bend <-> (bend - bpos = 1 /\
    (aU8VecRefTyped buf bpos = 0 \/ aU8VecRefTyped buf bpos = 1)) := by
  have := get_u8_eq buf bpos; simp only [tls13_checked_validate_key_update_typed, BN]; repeat' split
  all_goals omega
theorem tls13_validate_key_update_err_exact (buf : List Int) (bpos bend : Int) (hbounds : 0 <= bpos /\ bpos <= bend /\
    bend <= aU8VecLenTyped buf) : (Ne (bend - bpos) 1 -> tls13_checked_validate_key_update_typed buf bpos bend = -4) /\
    (bend - bpos = 1 /\ Ne (aU8VecRefTyped buf bpos) 0 /\ Ne (aU8VecRefTyped buf bpos) 1 ->
    tls13_checked_validate_key_update_typed buf bpos bend = -5) /\ (bend - bpos = 1 /\ (aU8VecRefTyped buf bpos = 0 \/
    aU8VecRefTyped buf bpos = 1) -> tls13_checked_validate_key_update_typed buf bpos bend = bend) := by
  have := get_u8_eq buf bpos; simp only [tls13_checked_validate_key_update_typed, BN]; repeat' split
  all_goals omega
private theorem hs_lift {buf : List Int} {pos blen end_v : Int} {st S : List Int} {B : Prop} (h : aI64VecLenTyped S =
    aI64VecLenTyped st /\ ScratchZero S /\ (tls13_checked_tls13_seen_rc_typed S = pos + 4 + blen \/
    tls13_checked_tls13_seen_rc_typed S < 0) /\ (tls13_checked_tls13_seen_rc_typed S = pos + 4 + blen -> B)) (hspec : B
    -> Tls13ValidHandshake buf pos (pos + 4 + blen)) (hfit : pos + 4 + blen <= end_v) : aI64VecLenTyped S =
    aI64VecLenTyped st /\ ScratchZero S /\ (forall next, 0 <= next -> tls13_checked_tls13_seen_rc_typed S = next -> next
    <= end_v /\ Tls13ValidHandshake buf pos next) :=
  And.intro h.1 (And.intro h.2.1 fun next hnx hrc => by
    have hbe : next = pos + 4 + blen := by rcases h.2.2.1 with ha | hb <;> omega
    subst hbe; exact And.intro hfit (hspec (h.2.2.2 hrc)))
private theorem hs_fail {buf : List Int} {pos end_v r : Int} {st : List Int} (hz : ScratchZero st) (hr : r < 0)
    : let S := tls13_checked_st_set_rc_typed st r; aI64VecLenTyped S = aI64VecLenTyped st /\ ScratchZero S /\
    (forall next, 0 <= next -> tls13_checked_tls13_seen_rc_typed S = next -> next <= end_v /\
    Tls13ValidHandshake buf pos next) := by
  have h := st_set_rc_preserves_zero hz r
  exact And.intro (st_set_rc_props _ _).1 (And.intro h.1 fun next hnx hrc => by omega)
private theorem hs_rc {buf : List Int} {pos blen end_v v : Int} {st : List Int} (hz : ScratchZero st)
    (hv : v < 0 \/ v = pos + 4 + blen) (hspec : v = pos + 4 + blen -> Tls13ValidHandshake buf pos (pos + 4 + blen))
    (hfit : pos + 4 + blen <= end_v) : let S := tls13_checked_st_set_rc_typed st v; aI64VecLenTyped S = aI64VecLenTyped
    st /\ ScratchZero S /\ (forall next, 0 <= next -> tls13_checked_tls13_seen_rc_typed S = next -> next <= end_v /\
    Tls13ValidHandshake buf pos next) := by
  have h := st_set_rc_preserves_zero hz v
  refine And.intro (st_set_rc_props _ _).1 (And.intro h.1 fun next hnx hrc => ?_)
  have e := hv.resolve_left (by omega); rw [h.2] at hrc; subst hrc; rw [e]; exact And.intro hfit (hspec e)
theorem tls13_validate_handshake_into_sound (buf : List Int) (pos end_v : Int) (st : List Int) :
    (aI64VecLenTyped st < 2187 ->
      tls13_checked_tls13_seen_rc_typed (tls13_checked_tls13_validate_handshake_into_typed buf pos end_v st) = -1) /\
    (0 <= pos /\ pos + 4 <= end_v /\ end_v <= aU8VecLenTyped buf /\ 2187 <= aI64VecLenTyped st /\
     pos + 4 + (aU8VecRefTyped buf (pos + 1) * 65536 + aU8VecRefTyped buf (pos + 2) * 256 +
       aU8VecRefTyped buf (pos + 3)) <= end_v /\
     tls13_checked_tls13_hs_type_valid_p_typed (aU8VecRefTyped buf pos) = false ->
      tls13_checked_tls13_seen_rc_typed (tls13_checked_tls13_validate_handshake_into_typed buf pos end_v st) = -2) /\
    (ScratchZero st ->
      let st' := tls13_checked_tls13_validate_handshake_into_typed buf pos end_v st
      aI64VecLenTyped st' = aI64VecLenTyped st /\ ScratchZero st' /\
      (forall next, 0 <= next -> tls13_checked_tls13_seen_rc_typed st' = next ->
        next <= end_v /\ Tls13ValidHandshake buf pos next)) := by
  refine And.intro (fun hsm => ?_) (And.intro (fun h => ?_) fun hz => ?_)
  . simp only [tls13_checked_tls13_validate_handshake_into_typed, hsm, dT, reduceDIte, dite_eq_ite, ite_self]
    exact st_set_rc_neg1_small st hsm
  . have hunk := h.2.2.2.2.2; simp only [tls13_checked_tls13_hs_type_valid_p_typed, BN] at hunk
    simp (discharger := omega) only [tls13_checked_tls13_validate_handshake_into_typed, dF, reduceDIte, BN, get_u8_eq,
      get_u24be_eq, Int.add_assoc, Int.reduceAdd]
    exact (st_set_rc_props st (-2)).2.1 (by omega)
  have hl := hz.1; dsimp only; delta tls13_checked_tls13_validate_handshake_into_typed; dsimp only
  by_cases hb1 : pos < 0 \/ end_v < 0 \/ pos > end_v \/ end_v > aU8VecLenTyped buf
  . rw [dT (by simp only [BN]; omega)]; exact hs_fail hz (by omega)
  by_cases hb2 : end_v - pos < 4
  . rw [dF (by simp only [BN]; omega), dF (by omega), dT hb2]; exact hs_fail hz (by omega)
  have := alien_u8Ref_bounds buf (pos + 1); have := alien_u8Ref_bounds buf (pos + 2)
  have := alien_u8Ref_bounds buf (pos + 3)
  rw [dF (by simp only [BN]; omega), dF (by omega), dF hb2, get_u8_eq buf pos (by omega) (by omega),
    get_u24be_eq buf (pos + 1) (by omega) (by omega)]
  generalize hmt : aU8VecRefTyped buf pos = mtype
  generalize hbl : aU8VecRefTyped buf (pos + 1) * 65536 + aU8VecRefTyped buf (pos + 1 + 1) * 256 +
    aU8VecRefTyped buf (pos + 1 + 2) = blen
  simp only [show pos + 1 + 1 = pos + 2 by omega, show pos + 1 + 2 = pos + 3 by omega] at hbl
  by_cases hfit : pos + 4 + blen > end_v
  . rw [dT hfit]; exact hs_fail hz (by omega)
  rw [dF hfit]
  have hsub : 0 <= pos + 4 /\ pos + 4 <= pos + 4 + blen /\ pos + 4 + blen <= aU8VecLenTyped buf := by omega
  rcases (show mtype = 1 \/ mtype = 2 \/ mtype = 4 \/ mtype = 8 \/ mtype = 11 \/ mtype = 15 \/ mtype = 20 \/ mtype = 24
      \/
    Not (mtype = 1 \/ mtype = 2 \/ mtype = 4 \/ mtype = 8 \/ mtype = 11 \/ mtype = 15 \/ mtype = 20 \/ mtype =
        24) by omega)
    with h | h | h | h | h | h | h | h | h <;> (try simp only [not_or] at h) <;>
    simp only [h, Int.reduceEq, reduceDIte] <;> unfold Tls13ValidHandshake
  . exact hs_lift (tls13_validate_client_hello_into_sound buf _ _ st hsub hz) (fun hb => And.intro (by omega) (And.intro
      (by omega) (And.intro (by omega) (And.intro (by omega) (Or.inl (And.intro (by omega) hb)))))) (by omega)
  . exact hs_lift (tls13_validate_server_hello_into_sound buf _ _ st hsub hz) (fun hb => And.intro (by omega) (And.intro
      (by omega) (And.intro (by omega) (And.intro (by omega) (Or.inr (Or.inl (And.intro (by omega) hb))))))) (by omega)
  . exact hs_lift (tls13_validate_new_session_ticket_into_sound buf _ _ st hsub hz) (fun hb => And.intro (by omega)
      (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (Or.inr (Or.inr (Or.inl (And.intro (by omega)
      hb)))))))) (by omega)
  . exact hs_lift (tls13_validate_encrypted_extensions_into_sound buf _ _ st hsub hz) (fun hb => And.intro (by omega)
      (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (Or.inr (Or.inr (Or.inr (Or.inl (And.intro
      (by omega) hb))))))))) (by omega)
  . exact hs_lift (tls13_validate_certificate_into_sound buf _ _ st hsub hz) (fun hb => And.intro (by omega)
      (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl
          (And.intro (by omega) hb)))))))))) (by omega)
  . refine hs_rc (pos := pos) (blen := blen) (end_v := end_v) (v := tls13_checked_validate_cert_verify_typed buf (pos +
      4) (pos + 4 + blen)) hz ?_ (fun h => ?_) (by omega)
    . unfold tls13_checked_validate_cert_verify_typed; dsimp only; split <;> (try split) <;> omega
    have hcv := (tls13_validate_cert_verify_iff buf _ _ hsub).1 h; simp only [Int.add_assoc, Int.reduceAdd] at hcv
    exact And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (Or.inr (Or.inr (Or.inr
      (Or.inr (Or.inr (Or.inl (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (by omega)))))))))))))
  . refine hs_rc (pos := pos) (blen := blen) (end_v := end_v) (v := tls13_checked_validate_finished_typed (pos + 4) (pos
      + 4 + blen)) hz ?_ (fun h => ?_) (by omega)
    . unfold tls13_checked_validate_finished_typed; dsimp only; split <;> omega
    have hf := (tls13_validate_finished_iff _ _ (by omega)).1 h
    exact And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (Or.inr (Or.inr
      (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl (And.intro (by omega) (by omega))))))))))))
  . refine hs_rc (pos := pos) (blen := blen) (end_v := end_v) (v := tls13_checked_validate_key_update_typed buf (pos +
      4) (pos + 4 + blen)) hz ?_ (fun h => ?_) (by omega)
    . unfold tls13_checked_validate_key_update_typed; dsimp only; split <;> (try split) <;> omega
    have hk := (tls13_validate_key_update_iff buf _ _ hsub).1 h
    exact And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (Or.inr (Or.inr
      (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (And.intro (by omega) (And.intro (by omega) hk.2))))))))))))
  . exact hs_fail hz (by omega)
/-- Reusing the SAME `st` across two `tls13-validate-handshake-into` calls preserves `ScratchZero` and soundness, and
    a badly framed second message still reports exactly -1 rather than anything left over from the first call. -/
theorem tls13_validate_handshake_into_compose (buf1 buf2 : List Int) (p1 e1 p2 e2 : Int) (st : List Int)
    (hz : ScratchZero st) : let st1 := tls13_checked_tls13_validate_handshake_into_typed buf1 p1 e1 st;
    let st2 := tls13_checked_tls13_validate_handshake_into_typed buf2 p2 e2 st1; ScratchZero st1 /\ ScratchZero st2 /\
    (forall n1, 0 <= n1 -> tls13_checked_tls13_seen_rc_typed st1 = n1 -> n1 <= e1 /\ Tls13ValidHandshake buf1 p1 n1) /\
    (forall n2, 0 <= n2 -> tls13_checked_tls13_seen_rc_typed st2 = n2 -> n2 <= e2 /\ Tls13ValidHandshake buf2 p2 n2) /\
    ((p2 < 0 \/ e2 < 0 \/ p2 > e2 \/ e2 > aU8VecLenTyped buf2 \/ e2 - p2 < 4 \/ e2 - p2 - 4 <
      aU8VecRefTyped buf2 (p2 + 1) * 65536 + aU8VecRefTyped buf2 (p2 + 2) * 256 + aU8VecRefTyped buf2 (p2 + 3)) ->
      tls13_checked_tls13_seen_rc_typed st2 = -1) := by
  have h1 := (tls13_validate_handshake_into_sound buf1 p1 e1 st).2.2 hz
  have h2 := (tls13_validate_handshake_into_sound buf2 p2 e2 _).2.2 h1.2.1
  refine And.intro h1.2.1 (And.intro h2.2.1 (And.intro h1.2.2 (And.intro h2.2.2 fun hbad => ?_)))
  have hl := h1.2.1.1
  generalize tls13_checked_tls13_validate_handshake_into_typed buf1 p1 e1 st = s1 at hl |-
  have hrc := (st_set_rc_props s1 (-1)).2.1 (by omega)
  delta tls13_checked_tls13_validate_handshake_into_typed; dsimp only
  by_cases hb1 : p2 < 0 \/ e2 < 0 \/ p2 > e2 \/ e2 > aU8VecLenTyped buf2
  . rw [dT (by simp only [BN]; omega)]; exact hrc
  by_cases hb2 : e2 - p2 < 4
  . rw [dF (by simp only [BN]; omega), dF (by omega), dT hb2]; exact hrc
  have := alien_u8Ref_bounds buf2 (p2 + 1); have := alien_u8Ref_bounds buf2 (p2 + 2)
  have := alien_u8Ref_bounds buf2 (p2 + 3)
  rw [dF (by simp only [BN]; omega), dF (by omega), dF hb2, get_u8_eq buf2 p2 (by omega) (by omega),
    get_u24be_eq buf2 (p2 + 1) (by omega) (by omega)]
  rw [dT (by simp only [Int.add_assoc, Int.reduceAdd]; omega)]; exact hrc
theorem tls13_validate_handshake_sound (buf : List Int) (pos end_v : Int) : (0 <= pos /\ pos + 4 <= end_v /\ end_v <=
    aU8VecLenTyped buf /\ pos + 4 + (aU8VecRefTyped buf (pos + 1) * 65536 + aU8VecRefTyped buf (pos + 2) * 256 +
    aU8VecRefTyped buf (pos + 3)) <= end_v /\ tls13_checked_tls13_hs_type_valid_p_typed (aU8VecRefTyped buf pos) = false
    -> tls13_checked_tls13_validate_handshake_typed buf pos end_v = -2) /\ (forall next, 0 <= next ->
    tls13_checked_tls13_validate_handshake_typed buf pos end_v = next -> next <= end_v /\ Tls13ValidHandshake buf pos
    next) := by
  have hmk := tls13_seen_make_empty
  have hs := tls13_validate_handshake_into_sound buf pos end_v tls13_checked_tls13_seen_make_typed
  exact And.intro (fun h => hs.2.1 (And.intro h.1 (And.intro h.2.1 (And.intro h.2.2.1 (And.intro hmk.1.1
    (And.intro h.2.2.2.1 h.2.2.2.2)))))) (hs.2.2 hmk.1).2.2
theorem tls13_valid_handshake_fail_closed_and_sound (buf : List Int) (off n : Int) : ((off < 0 \/ n <= 0 \/ off >
    aU8VecLenTyped buf \/ n > aU8VecLenTyped buf - off) -> tls13_checked_tls13_valid_handshake_p_typed buf off n =
    false) /\ (tls13_checked_tls13_valid_handshake_p_typed buf off n = true -> 0 <= off /\ 0 < n /\ off + n <=
    aU8VecLenTyped buf /\ Tls13ValidHandshake buf off (off + n)) := by
  refine And.intro (fun hbad => ?_) (fun hok => ?_)
  . simp (discharger := omega) only [tls13_checked_tls13_valid_handshake_p_typed, dF, reduceDIte, BN]
  . by_cases hg : 0 <= off /\ 0 < n /\ off <= aU8VecLenTyped buf /\ n <= aU8VecLenTyped buf - off
    . simp (discharger := omega) only [tls13_checked_tls13_valid_handshake_p_typed, dT, reduceDIte, BN] at hok
      exact And.intro hg.1 (And.intro hg.2.1 (And.intro (by omega)
        ((tls13_validate_handshake_sound buf off (off + n)).2 (off + n) (by omega) hok).2))
    . simp (discharger := omega) only [tls13_checked_tls13_valid_handshake_p_typed, dF, reduceDIte, BN] at hok
/-! ## Section 6: Canonical Checked Wire Encoder Soundness & Exact Field Recovery Roundtrips -/
private theorem hdr5 (ctype ver length : Int) (hc : 0 <= ctype /\ ctype <= 255) (hv : 0 <= ver /\ ver <= 65535)
    (hl : 0 <= length /\ length <= 65535) :
    let out := tls13_checked_put_u16be_typed (tls13_checked_put_u16be_typed (tls13_checked_put_u8_typed
      (aU8VecMakeTyped 5 0) 0 ctype) 1 ver) 3 length
    aU8VecLenTyped out = 5 /\ aU8VecRefTyped out 0 = ctype /\
    tls13_checked_get_u16be_typed out 1 = ver /\ tls13_checked_get_u16be_typed out 3 = length := by
  have hlz := alien_u8Len_make 5 0 (by omega)
  have ho0 := put_u8_eq (aU8VecMakeTyped 5 0) 0 ctype (by omega) (by omega) hc.1 hc.2
  have hp1 := put_u16be_props (tls13_checked_put_u8_typed (aU8VecMakeTyped 5 0) 0 ctype) 1 ver hv.1 hv.2 (by omega)
    (by rw [ho0, alien_u8Len_set]; omega)
  have hp2 := put_u16be_props (tls13_checked_put_u16be_typed (tls13_checked_put_u8_typed (aU8VecMakeTyped 5 0) 0 ctype)
    1 ver) 3 length hl.1 hl.2 (by omega) (by rw [hp1.1, ho0, alien_u8Len_set]; omega)
  dsimp only; refine And.intro (by rw [hp2.1, hp1.1, ho0, alien_u8Len_set, hlz]) (And.intro ?_ (And.intro ?_ hp2.2.2))
  . rw [hp2.2.1 0 (by omega) (Or.inl (by omega)), hp1.2.1 0 (by omega) (Or.inl (by omega)), ho0,
      alien_u8Ref_set_same _ 0 ctype (by omega) (by omega) hc.1 hc.2]
  . rw [get_u16be_eq _ 1 (by omega) (by rw [hp2.1, hp1.1, ho0, alien_u8Len_set]; omega),
      hp2.2.1 1 (by omega) (Or.inl (by omega)), hp2.2.1 (1 + 1) (by omega) (Or.inl (by omega)),
      <- get_u16be_eq _ 1 (by omega) (by rw [hp1.1, ho0, alien_u8Len_set]; omega)]; exact hp1.2.2
theorem tls13_encode_record_hdr_checked_sound (ctype ver length : Int) : (((ctype = 20 /\ ver = 771 /\ length = 1) \/
    (ctype = 21 /\ ver = 771 /\ length = 2) \/ (ctype = 22 /\ ver = 771 /\ 1 <= length /\ length <= 16384) \/ (ctype =
    23 /\ ver = 771 /\ 1 <= length /\ length <= 16640)) -> exists out,
    tls13_checked_tls13_encode_record_hdr_checked_typed ctype ver length = ResultResult.result_ok out /\ aU8VecLenTyped
    out = 5 /\ aU8VecRefTyped out 0 = ctype /\ tls13_checked_get_u16be_typed out 1 = ver /\
    tls13_checked_get_u16be_typed out 3 = length) /\ ((Not ((ctype = 20 /\ ver = 771 /\ length = 1) \/ (ctype = 21 /\
    ver = 771 /\ length = 2) \/ (ctype = 22 /\ ver = 771 /\ 1 <= length /\ length <= 16384) \/ (ctype = 23 /\ ver = 771
    /\ 1 <= length /\ length <= 16640))) -> tls13_checked_tls13_encode_record_hdr_checked_typed ctype ver length =
    ResultResult.result_err (-1)) := by
  refine And.intro (fun hgood => ?_) (fun hbad => ?_)
  . have hh := hdr5 ctype ver length (by omega) (by omega) (by omega)
    rcases hgood with h | h | h | h <;> simp (discharger := omega) only
      [tls13_checked_tls13_encode_record_hdr_checked_typed, h.1, dT, dF, BN, reduceDIte, Int.reduceEq, Bool.not_true,
      Bool.false_eq_true] at hh |- <;> exact Exists.intro _ (And.intro rfl hh)
  . by_cases h20 : ctype = 20 <;> by_cases h21 : ctype = 21 <;> by_cases h22 : ctype = 22 <;>
      by_cases h23 : ctype = 23 <;> simp (discharger := omega) only
      [tls13_checked_tls13_encode_record_hdr_checked_typed, dT, dF, BN, reduceDIte, Int.reduceEq, Bool.not_false,
      Bool.false_eq_true, h20, h21, h22, h23] <;> omega
theorem tls13_encode_hs_hdr_checked_sound (mtype blen : Int) : ((tls13_checked_tls13_hs_type_valid_p_typed mtype = true
    /\ 0 <= blen /\ blen <= 16777215) -> exists out, tls13_checked_tls13_encode_hs_hdr_checked_typed mtype blen =
    ResultResult.result_ok out /\ aU8VecLenTyped out = 4 /\ aU8VecRefTyped out 0 = mtype /\
    tls13_checked_get_u24be_typed out 1 = blen) /\ ((tls13_checked_tls13_hs_type_valid_p_typed mtype = false \/
    blen < 0 \/ blen > 16777215) -> tls13_checked_tls13_encode_hs_hdr_checked_typed mtype blen = ResultResult.result_err
    (-1)) := by
  refine And.intro (fun h => ?_) (fun hbad => ?_)
  . have hmt := (tls13_hs_type_valid_exact mtype).1 h.1; have hlz := alien_u8Len_make 4 0 (by omega)
    have ho0 := put_u8_eq (aU8VecMakeTyped 4 0) 0 mtype (by omega) (by omega) (by omega) (by omega)
    have hp := put_u24be_props (tls13_checked_put_u8_typed (aU8VecMakeTyped 4 0) 0 mtype) 1 blen h.2.1 h.2.2 (by omega)
      (by rw [ho0, alien_u8Len_set]; omega)
    simp (discharger := omega) only [tls13_checked_tls13_encode_hs_hdr_checked_typed, h.1, BN, dF, reduceDIte,
      Bool.not_true, Bool.false_or]
    exact Exists.intro _ (And.intro rfl (And.intro (by rw [hp.1, ho0, alien_u8Len_set, hlz]) (And.intro
      (by rw [hp.2.1 0 (by omega) (Or.inl (by omega)), ho0, alien_u8Ref_set_same _ 0 mtype (by omega) (by omega)
      (by omega) (by omega)]) hp.2.2)))
  . unfold tls13_checked_tls13_encode_hs_hdr_checked_typed
    rcases hbad with h | h | h <;> simp (discharger := omega) only [BN, dT, reduceDIte, h, true_or, or_true, dite_true]
/-- KeyUpdate roundtrip: exact type `24`, length `1`, `out[4] = req`, and `tls13-valid-handshake?` acceptance. -/
theorem tls13_encode_key_update_checked_roundtrip (req : Int) : ((req = 0 \/ req = 1) -> exists out,
    tls13_checked_tls13_encode_key_update_checked_typed req = ResultResult.result_ok out /\ aU8VecLenTyped out = 5 /\
    aU8VecRefTyped out 0 = 24 /\ tls13_checked_get_u24be_typed out 1 = 1 /\ aU8VecRefTyped out 4 = req /\
    tls13_checked_tls13_valid_handshake_p_typed out 0 5 = true) /\ ((Ne req 0 /\ Ne req 1) ->
    tls13_checked_tls13_encode_key_update_checked_typed req = ResultResult.result_err (-1)) := by
  have hval_ku : forall r : Int, (r = 0 \/ r = 1) -> tls13_checked_tls13_valid_handshake_p_typed [24, 0, 0, 1, r] 0 5 =
      true := by
    intro r hr; have hmk := tls13_seen_make_empty; have hlen5 : aU8VecLenTyped [24, 0, 0, 1, r] = 5 := rfl
    have hg0 : tls13_checked_get_u8_typed [24, 0, 0, 1, r] 0 = 24 := by rcases hr with h | h <;> subst h <;> decide
    have hg1 : tls13_checked_get_u24be_typed [24, 0, 0, 1, r] (0 + 1) = 1 := by
      rcases hr with h | h <;> subst h <;> decide
    have hku : tls13_checked_validate_key_update_typed [24, 0, 0, 1, r] (0 + 4) (0 + 4 + 1) = 5 := by
      rcases hr with h | h <;> subst h <;> decide
    simp (discharger := omega) only [tls13_checked_tls13_valid_handshake_p_typed,
      tls13_checked_tls13_validate_handshake_typed, tls13_checked_tls13_validate_handshake_into_typed, hlen5, BN, dT,
      dF, reduceDIte, hg0, hg1, Int.reduceEq, hku, decide_eq_true_eq]
    exact (st_set_rc_props _ 5).2.1 (by have := hmk.1.1; omega)
  refine And.intro (fun hreq => ?_) (fun h => ?_)
  . rcases hreq with h | h <;> subst h
    . exact Exists.intro [24, 0, 0, 1, 0] (And.intro (by decide) (And.intro (by decide) (And.intro (by decide)
        (And.intro (by decide) (And.intro (by decide) (hval_ku 0 (Or.inl rfl)))))))
    . exact Exists.intro [24, 0, 0, 1, 1] (And.intro (by decide) (And.intro (by decide) (And.intro (by decide)
        (And.intro (by decide) (And.intro (by decide) (hval_ku 1 (Or.inr rfl)))))))
  . simp (discharger := omega) only [tls13_checked_tls13_encode_key_update_checked_typed, BN, dF, reduceDIte]
theorem tls13_encode_supported_versions_sh_checked_roundtrip : exists out,
    tls13_checked_tls13_encode_supported_versions_sh_checked_typed = ResultResult.result_ok out /\
    out = [0, 43, 0, 2, 3, 4] /\ tls13_checked_tls13_validate_ext_body_typed out 43 4 6 2 = true /\
    tls13_checked_tls13_validate_ext_body_typed out 43 4 6 3 = true :=
  Exists.intro [0, 43, 0, 2, 3, 4] (And.intro (by decide) (And.intro rfl (And.intro (by decide) (by decide))))
private theorem copy_u8_span_props (m : Nat) : forall (out src : List Int) (wp sp : Int), 0 <= wp -> wp + (m : Int)
    <= aU8VecLenTyped out -> 0 <= sp -> sp + (m : Int) <= aU8VecLenTyped src ->
    let w := tls13_checked_copy_u8_span_typed out wp src sp (m : Int) (by omega); aU8VecLenTyped w = aU8VecLenTyped out
    /\ (forall j, 0 <= j -> (j < wp \/ wp + (m : Int) <= j) -> aU8VecRefTyped w j = aU8VecRefTyped out j) /\
    (forall j, 0 <= j -> j < (m : Int) -> aU8VecRefTyped w (wp + j) = aU8VecRefTyped src (sp + j)) := by
  induction m with
  | zero => intro out src wp sp _ _ _ _; rw [tls13_checked_copy_u8_span_typed]; simp; omega
  | succ m ih =>
    intro out src wp sp hwp0 hwpf hsp0 hspf; have hsb := alien_u8Ref_bounds src sp
    rw [tls13_checked_copy_u8_span_typed]
    simp (discharger := omega) only [dF, dT, BN, reduceDIte, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega,
      get_u8_eq, put_u8_eq]
    have hrec := ih (aU8VecSetTyped out wp (aU8VecRefTyped src sp)) src (wp + 1) (sp + 1)
      (by omega) (by rw [alien_u8Len_set]; omega) (by omega) (by omega)
    refine And.intro (by rw [hrec.1, alien_u8Len_set]) (And.intro (fun j hj ho => ?_) fun j hj0 hj1 => ?_)
    . rw [hrec.2.1 j hj (by omega), alien_u8Ref_set_ne out wp j _ hwp0 hj (by omega)]
    . by_cases h0 : j = 0
      . subst h0; simp only [Int.add_zero]
        rw [hrec.2.1 wp hwp0 (Or.inl (by omega)), alien_u8Ref_set_same out wp _ hwp0 (by omega) hsb.1 hsb.2]
      . have h := hrec.2.2 (j - 1) (by omega) (by omega)
        rw [show wp + 1 + (j - 1) = wp + j by omega, show sp + 1 + (j - 1) = sp + j by omega] at h; exact h
private theorem alpn_both_ok (w : List Int) (k : Int) (hk : 1 <= k) (hlw : aU8VecLenTyped w = 7 + k)
    (hw4 : tls13_checked_get_u16be_typed w 4 = 1 + k) (hw6 : tls13_checked_get_u8_typed w 6 = k)
    : tls13_checked_tls13_validate_alpn_typed w 4 (7 + k) = true /\
    tls13_checked_tls13_validate_alpn_single_typed w 4 (7 + k) = true := by
  refine And.intro ?_ ((tls13_validate_alpn_single_iff w 4 (7 + k)).2 ?_)
  . unfold tls13_checked_tls13_validate_alpn_typed
    simp (discharger := omega) only [hlw, hw4, BN, dF, reduceDIte, Int.reduceAdd]
    rw [tls13_checked_alpn_entries_loop_typed]
    simp (discharger := omega) only [hlw, hw4, BN, dF, reduceDIte, Int.reduceAdd, hw6]
    rw [tls13_checked_alpn_entries_loop_typed]
    simp (discharger := omega) only [hlw, hw4, BN, dT, reduceDIte, Int.reduceAdd, hw6]
  . rw [get_u16be_eq w 4 (by omega) (by omega)] at hw4; rw [get_u8_eq w 6 (by omega) (by omega)] at hw6
    unfold Tls13ValidAlpnSingle; simp only [Int.reduceAdd] at hw4 hw6 |-; omega
private theorem alpn_hdr_refs_ok (proto : List Int) (plen : Int) (hplen : plen = aU8VecLenTyped proto) (hp1 : 1 <= plen)
    (hp2 : plen <= 255) : let o0 := tls13_checked_put_u16be_typed (aU8VecMakeTyped (7 + plen) 0) 0 16;
    let o1 := tls13_checked_put_u16be_typed o0 2 (3 + plen); let o2 := tls13_checked_put_u16be_typed o1 4 (1 + plen);
    let o3 := tls13_checked_put_u8_typed o2 6 plen;
    let out := tls13_checked_copy_u8_span_typed o3 7 proto 0 plen (by omega); aU8VecLenTyped out = 7 + plen /\
    tls13_checked_get_u16be_typed out 0 = 16 /\ tls13_checked_get_u16be_typed out 2 = 3 + plen /\
    tls13_checked_get_u16be_typed out 4 = 1 + plen /\ tls13_checked_get_u8_typed out 6 = plen /\
    (forall j, 0 <= j -> j < plen -> aU8VecRefTyped out (7 + j) = aU8VecRefTyped proto j) := by
  refine Exists.elim (Int.eq_ofNat_of_zero_le (show 0 <= plen by omega)) fun n hn => ?_
  subst hn; dsimp only; have hlz := alien_u8Len_make (7 + (n : Int)) 0 (by omega)
  generalize aU8VecMakeTyped (7 + (n : Int)) 0 = z at hlz |-
  have h0 := put_u16be_props z 0 16 (by omega) (by omega) (by omega) (by omega); have l0 := h0.1
  generalize tls13_checked_put_u16be_typed z 0 16 = o0 at h0 l0 |-
  have h1 := put_u16be_props o0 2 (3 + n) (by omega) (by omega) (by omega) (by omega); have l1 := h1.1
  generalize tls13_checked_put_u16be_typed o0 2 (3 + n) = o1 at h1 l1 |-
  have h2 := put_u16be_props o1 4 (1 + n) (by omega) (by omega) (by omega) (by omega); have l2 := h2.1
  generalize tls13_checked_put_u16be_typed o1 4 (1 + n) = o2 at h2 l2 |-
  rw [put_u8_eq o2 6 n (by omega) (by omega) (by omega) (by omega)]
  have hcp := copy_u8_span_props n (aU8VecSetTyped o2 6 n) proto 7 0 (by omega) (by rw [alien_u8Len_set]; omega)
    (by omega) (by omega)
  have lo := hcp.1; rw [alien_u8Len_set] at lo; have e := fun j (hj : 0 <= j) (hj7 : j < 7) => hcp.2.1 j hj (Or.inl hj7)
  have g0 := h0.2.2; have g1 := h1.2.2; have g2 := h2.2.2
  generalize tls13_checked_copy_u8_span_typed (aU8VecSetTyped o2 6 n) 7 proto 0 n _ = out at lo e hcp |-
  refine And.intro (by omega) (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro (by
    rw [get_u8_eq out 6 (by omega) (by omega), e 6 (by omega) (by omega),
      alien_u8Ref_set_same o2 6 n (by omega) (by omega) (by omega) (by omega)]) fun j hj0 hj1 => by
    simpa only [Int.zero_add] using hcp.2.2 j hj0 hj1))))
  all_goals (simp (discharger := omega) only [get_u16be_eq, get_u8_eq, e, rs, iT, iF, h2.2.1, h1.2.1, h0.2.1,
    Int.reduceAdd] at g0 g1 g2 |- <;> omega)
theorem tls13_encode_alpn_ext_checked_roundtrip (proto : List Int) : ((1 <= aU8VecLenTyped proto /\ aU8VecLenTyped proto
    <= 255) -> exists out, tls13_checked_tls13_encode_alpn_ext_checked_typed proto = ResultResult.result_ok out /\
    aU8VecLenTyped out = 7 + aU8VecLenTyped proto /\ tls13_checked_get_u16be_typed out 0 = 16 /\
    tls13_checked_get_u16be_typed out 2 = 3 + aU8VecLenTyped proto /\ tls13_checked_tls13_validate_alpn_typed out 4 (7 +
    aU8VecLenTyped proto) = true /\ tls13_checked_tls13_validate_alpn_single_typed out 4 (7 + aU8VecLenTyped proto) =
    true /\ (forall j, 0 <= j -> j < aU8VecLenTyped proto -> aU8VecRefTyped out (7 + j) = aU8VecRefTyped proto j)) /\
    ((aU8VecLenTyped proto < 1 \/ aU8VecLenTyped proto > 255) -> tls13_checked_tls13_encode_alpn_ext_checked_typed proto
    = ResultResult.result_err (-1)) := by
  refine And.intro (fun h => ?_) (fun hbad => ?_)
  . simp (discharger := omega) only [tls13_checked_tls13_encode_alpn_ext_checked_typed, BN, dF, reduceDIte]
    have hr := alpn_hdr_refs_ok proto (aU8VecLenTyped proto) rfl h.1 h.2
    have hboth := alpn_both_ok _ (aU8VecLenTyped proto) h.1 hr.1 hr.2.2.2.1 hr.2.2.2.2.1
    exact Exists.intro _ (And.intro rfl (And.intro hr.1 (And.intro hr.2.1 (And.intro hr.2.2.1 (And.intro hboth.1
      (And.intro hboth.2 hr.2.2.2.2.2))))))
  . simp (discharger := omega) only [tls13_checked_tls13_encode_alpn_ext_checked_typed, BN, dT, reduceDIte]
/-! ## Section 7: `[AValModel]` 61-Bit `aRet61` Correspondence Bridges -/
/-- Raw 61-bit `AValModel` correspondence for RFC 8446 predicates & 60-bit bitset boundary `b = 59` (`2^59 < 2^60`). -/
theorem aval_tls13_predicates_and_bit60_bridge [AValModel] : tls13_checked_tls13_record_type_valid_p (AVal.int 22)
    = aTrue /\ tls13_checked_tls13_record_type_valid_p (AVal.int 24) = AVal.nil /\
    tls13_checked_tls13_hs_type_valid_p (AVal.int 24) = aTrue /\ tls13_checked_tls13_hs_type_valid_p (AVal.int 99)
    = AVal.nil /\ tls13_checked_tls13_hostname_byte_p (AVal.int 97) = aTrue /\
    tls13_checked_tls13_hostname_byte_p (AVal.int 32) = AVal.nil /\ tls13_checked_bit60_set (AVal.int 0) (AVal.int 59)
    = AVal.int 576460752303423488 /\ tls13_checked_bit60_has_p (AVal.int 576460752303423488) (AVal.int 59) = aTrue /\
    tls13_checked_bit60_has_p (AVal.int 576460752303423488) (AVal.int 58) = AVal.nil := by
  refine And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_
    (And.intro ?_ ?_)))))))
  all_goals first
    | (unfold tls13_checked_bit60_set; rfl)
    | (unfold tls13_checked_bit60_has_p; rfl)
    | simp [tls13_checked_tls13_record_type_valid_p, tls13_checked_tls13_hs_type_valid_p,
        tls13_checked_tls13_hostname_byte_p, aGuard, aIn61, aFxHalf, aNumEq, aGe, aLe, aBool, aTruth]
/-- Raw 61-bit `AValModel` correspondence for fail-closed negative-bounds guards & Finished/KeyUpdate `aRet61`. -/
theorem aval_tls13_bounds_and_key_update_bridge [AValModel] (xs : List Int) : tls13_checked_tls13_valid_records_p 10
    (AVal.u8vec xs) (AVal.int (-1)) (AVal.int 6) = AVal.nil /\ tls13_checked_tls13_valid_handshake_p 10 (AVal.u8vec xs)
    (AVal.int (-1)) (AVal.int 5) = AVal.nil /\ tls13_checked_validate_finished (AVal.int 4) (AVal.int 36) = AVal.int 36
    /\ tls13_checked_validate_finished (AVal.int 4) (AVal.int 68) = AVal.int (-4) /\ tls13_checked_validate_key_update
    (AVal.u8vec [24, 0, 0, 1, 1]) (AVal.int 4) (AVal.int 5) = AVal.int 5 /\ tls13_checked_validate_key_update
    (AVal.u8vec [24, 0, 0, 1, 2]) (AVal.int 4) (AVal.int 5) = AVal.int (-5) := by
  refine And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ ?_)))) <;>
    simp [tls13_checked_tls13_valid_records_p, tls13_checked_tls13_valid_handshake_p, tls13_checked_validate_finished,
      tls13_checked_validate_key_update, tls13_checked_get_u8, aGuardTy, aIsU8Vec, aGuard, aIn61, aRet61, aSub, aNumEq,
      aNot, aGe, aLt, aU8VecLen, aU8VecRef, aU8Wrap, aFxHalf, aBool, aTruth]

end Tls13CheckedProof

#print axioms Tls13CheckedProof.tls13_record_type_valid_exact
#print axioms Tls13CheckedProof.tls13_hs_type_valid_exact
#print axioms Tls13CheckedProof.tls13_hostname_byte_exact
#print axioms Tls13CheckedProof.tls13_hrr_random_iff
#print axioms Tls13CheckedProof.tls13_seen_make_empty
#print axioms Tls13CheckedProof.tls13_seen_clear_empty
#print axioms Tls13CheckedProof.tls13_seen_set_has_exact
#print axioms Tls13CheckedProof.tls13_bitset_groups_exact
#print axioms Tls13CheckedProof.tls13_validate_record_bad_ctype_err
#print axioms Tls13CheckedProof.tls13_validate_record_iff_rfc8446
#print axioms Tls13CheckedProof.tls13_validate_record_ccs_exact
#print axioms Tls13CheckedProof.tls13_validate_record_alert_exact
#print axioms Tls13CheckedProof.tls13_validate_record_limits_exact
#print axioms Tls13CheckedProof.tls13_validate_record_err_exact
#print axioms Tls13CheckedProof.tls13_validate_record_stream_sound
#print axioms Tls13CheckedProof.tls13_valid_records_fail_closed_and_sound
#print axioms Tls13CheckedProof.tls13_validate_sni_sound
#print axioms Tls13CheckedProof.tls13_validate_sig_algs_iff
#print axioms Tls13CheckedProof.tls13_alpn_entries_loop_sound
#print axioms Tls13CheckedProof.tls13_validate_alpn_sound
#print axioms Tls13CheckedProof.tls13_validate_alpn_single_iff
#print axioms Tls13CheckedProof.tls13_cert_auth_entries_loop_sound
#print axioms Tls13CheckedProof.tls13_validate_certificate_authorities_sound
#print axioms Tls13CheckedProof.tls13_validate_supported_versions_iff
#print axioms Tls13CheckedProof.tls13_validate_key_share_ch_into_sound
#print axioms Tls13CheckedProof.tls13_validate_key_share_sound
#print axioms Tls13CheckedProof.tls13_ext_allowed_in_ctx_iff
#print axioms Tls13CheckedProof.tls13_validate_psk_iff
#print axioms Tls13CheckedProof.tls13_validate_ext_body_sound
#print axioms Tls13CheckedProof.tls13_extensions_duplicate_rejected
#print axioms Tls13CheckedProof.tls13_extensions_psk_non_last_rejected
#print axioms Tls13CheckedProof.tls13_validate_extensions_into_sound
#print axioms Tls13CheckedProof.tls13_validate_extensions_sound
#print axioms Tls13CheckedProof.tls13_validate_client_hello_into_sound
#print axioms Tls13CheckedProof.tls13_validate_server_hello_into_sound
#print axioms Tls13CheckedProof.tls13_validate_new_session_ticket_into_sound
#print axioms Tls13CheckedProof.tls13_validate_encrypted_extensions_into_sound
#print axioms Tls13CheckedProof.tls13_cert_entries_loop_into_sound
#print axioms Tls13CheckedProof.tls13_validate_certificate_into_sound
#print axioms Tls13CheckedProof.tls13_validate_cert_verify_iff
#print axioms Tls13CheckedProof.tls13_validate_finished_iff
#print axioms Tls13CheckedProof.tls13_validate_key_update_iff
#print axioms Tls13CheckedProof.tls13_validate_key_update_err_exact
#print axioms Tls13CheckedProof.tls13_validate_handshake_into_sound
#print axioms Tls13CheckedProof.tls13_validate_handshake_into_compose
#print axioms Tls13CheckedProof.tls13_validate_handshake_sound
#print axioms Tls13CheckedProof.tls13_valid_handshake_fail_closed_and_sound
#print axioms Tls13CheckedProof.tls13_encode_record_hdr_checked_sound
#print axioms Tls13CheckedProof.tls13_encode_hs_hdr_checked_sound
#print axioms Tls13CheckedProof.tls13_encode_key_update_checked_roundtrip
#print axioms Tls13CheckedProof.tls13_encode_supported_versions_sh_checked_roundtrip
#print axioms Tls13CheckedProof.tls13_encode_alpn_ext_checked_roundtrip
#print axioms Tls13CheckedProof.aval_tls13_predicates_and_bit60_bridge
#print axioms Tls13CheckedProof.aval_tls13_bounds_and_key_update_bridge
