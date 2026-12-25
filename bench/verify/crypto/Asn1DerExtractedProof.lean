-- @alien-proof: extracted
import Asn1DerExtracted

/-
  Proofs about general ASN.1/DER primitive validators mechanically extracted from
  shipped `lib/asn1.aln` (`between?`, `integer-ok?`, `bit-string-ok?`) by
  `alien-lean --typed`.

  Scope:
  - Exact inclusive bounds (`between?`), with auto-generated `AlienNative` bridge.
  - Exact X.690 Section 8.3 minimal two's-complement DER INTEGER acceptance (`integer-ok?`),
    rejection of empty spans, redundant leading `0x00`, and redundant `0xFF` sign extension,
    manual conditional `AlienNative` bridge, and full two's-complement canonical uniqueness
    (`asn1_integer_ok_p_canonical_unique`) coupled directly to the live extracted validator.
  - Exact X.690 Section 8.6 DER BIT STRING unused-bit and zero-pad-bit validation
    (`bit-string-ok?`), with manual conditional `AlienNative` bridge.

  Out of scope: DER length decoding (`read-length`, which returns 2 values), constructed TLV
  recursion, OID base-128 decoding, and X.509 certificate path validation (covered by
  `tests/asn1_test.aln` and `tests/stdlib/net/x509_regress_test.aln`).
-/

set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

namespace Asn1DerExtractedProof

open AlienPrelude
open AlienTypedPrelude
open Asn1DerExtracted

variable [AValModel]

private def Fix (n : Int) : Prop := -aFxHalf <= n /\ n < aFxHalf

private theorem fix_true {n : Int} (h : Fix n) : aIsFix n = true := by
  simpa only [aIsFix, decide_eq_true_eq, ge_iff_le, Fix] using h

private theorem wrap_eq {n : Int} (h : Fix n) : aFxWrap n = n := by
  unfold aFxWrap Fix at *
  change (if n % 2305843009213693952 >= 1152921504606846976 then
    n % 2305843009213693952 - 2305843009213693952 else n % 2305843009213693952) = n
  change -1152921504606846976 <= n /\ n < 1152921504606846976 at h
  split <;> omega

private theorem in61_true {n : Int} (h : aIsFix n = true) : aIn61 (AVal.int n) = true := by
  simp only [aIn61, aIsFix, aFxHalf, decide_eq_true_eq] at *
  omega

private theorem fix_of_nat_bound {n : Int} (h0 : 0 <= n) (h1 : n < 2 ^ 60) : Fix n := by
  unfold Fix aFxHalf; omega

private theorem aCharCodeAt_valid (s : List UInt8) (k : Int)
    (hk : Fix k) (h0 : 0 <= k) (h1 : k < s.length) :
    aCharCodeAt (AVal.str s) (AVal.int k) = AVal.int ((s[k.toNat]'(by omega)).toNat : Int) := by
  have hneg : (k < 0) = False := by simp; omega
  have hlt : k.toNat < s.length := by omega
  have hfx : aIsFix k = true := fix_true hk
  simp only [aCharCodeAt, hneg, hfx, Bool.not_true, ite_false]
  rw [List.getElem?_eq_getElem hlt]
  rfl

private theorem aStrByteAtI_valid (s : Array UInt8) (k : Int) (h0 : 0 <= k) (h1 : k < s.size) :
    aStrByteAtI s k = s[k.toNat]'(by omega) := by
  have hneg : Not (k < 0) := by omega
  have hlt : k.toNat < s.size := by omega
  have hnorm : aNormIdx s.size k = some k.toNat := by
    unfold aNormIdx
    simp only [hneg, ite_false, show Int.ofNat s.size = (s.size : Int) from rfl, h0, h1, and_self, ite_true]
  simp only [aStrByteAtI, aArrGetI, hnorm, Array.getD, hlt, dite_true]
  rfl

private theorem u8_toNat_fix (b : UInt8) : Fix (b.toNat : Int) := by
  have hb := b.toNat_lt
  unfold Fix aFxHalf; omega

private theorem i64_u8_toInt (b : UInt8) :
    (Int64.ofInt (Int.ofNat b.toNat)).toInt = (b.toNat : Int) := by
  have hb := b.toNat_lt
  change (Int64.ofInt (b.toNat : Int)).toInt = (b.toNat : Int)
  exact alien_i64_ofInt_toInt (by omega) (by omega)

private theorem i64_small_toInt {k : Int} (hlo : -2 ^ 60 <= k) (hhi : k < 2 ^ 60) :
    (Int64.ofInt k).toInt = k :=
  alien_i64_ofInt_toInt (by omega) (by omega)

private theorem aFx61Add_valid (x y : Int64) (hx : Fix x.toInt) (hy : Fix y.toInt) (hxy : Fix (x.toInt + y.toInt)) :
    (aFx61Add x y).toInt = x.toInt + y.toInt := by
  unfold aFx61Add aFxAddInt
  rw [aFx61OfInt_toInt, wrap_eq hx, wrap_eq hy, wrap_eq hxy, wrap_eq hxy]

private theorem aFx61Sub_valid (x y : Int64) (hx : Fix x.toInt) (hy : Fix y.toInt) (hxy : Fix (x.toInt - y.toInt)) :
    (aFx61Sub x y).toInt = x.toInt - y.toInt := by
  unfold aFx61Sub aFxSubInt
  rw [aFx61OfInt_toInt, wrap_eq hx, wrap_eq hy, wrap_eq hxy, wrap_eq hxy]

private theorem aFx61_cmp_eq (a b : Int64) : aFx61Eq a b = decide (a.toInt = b.toInt) := rfl
private theorem aFx61_cmp_lt (a b : Int64) : aFx61Lt a b = decide (a.toInt < b.toInt) := rfl
private theorem aFx61_cmp_le (a b : Int64) : aFx61Le a b = decide (a.toInt <= b.toInt) := rfl
private theorem aFx61_cmp_ge (a b : Int64) : aFx61Ge a b = decide (a.toInt >= b.toInt) := rfl

private theorem aFxAdd_valid {a b : Int} (ha : Fix a) (hb : Fix b) (hab : Fix (a + b)) :
    aFxAdd (AVal.int a) (AVal.int b) = AVal.int (a + b) := by
  simp only [aFxAdd, fix_true ha, fix_true hb, Bool.and_self, ite_true,
    aFxAddInt, wrap_eq ha, wrap_eq hb, wrap_eq hab]

private theorem aFxSub_valid {a b : Int} (ha : Fix a) (hb : Fix b) (hab : Fix (a - b)) :
    aFxSub (AVal.int a) (AVal.int b) = AVal.int (a - b) := by
  simp only [aFxSub, fix_true ha, fix_true hb, Bool.and_self, ite_true,
    aFxSubInt, wrap_eq ha, wrap_eq hb, wrap_eq hab]

private theorem aFxEq_valid {a b : Int} (ha : Fix a) (hb : Fix b) :
    aFxEq (AVal.int a) (AVal.int b) = aBool (decide (a = b)) := by
  simp only [aFxEq, fix_true ha, fix_true hb, Bool.and_self, ite_true]

private theorem aFxLt_valid {a b : Int} (ha : Fix a) (hb : Fix b) :
    aFxLt (AVal.int a) (AVal.int b) = aBool (decide (a < b)) := by
  simp only [aFxLt, fix_true ha, fix_true hb, Bool.and_self, ite_true]

private theorem aFxLe_valid {a b : Int} (ha : Fix a) (hb : Fix b) :
    aFxLe (AVal.int a) (AVal.int b) = aBool (decide (a <= b)) := by
  simp only [aFxLe, fix_true ha, fix_true hb, Bool.and_self, ite_true]

private theorem aFxGe_valid {a b : Int} (ha : Fix a) (hb : Fix b) :
    aFxGe (AVal.int a) (AVal.int b) = aBool (decide (a >= b)) := by
  simp only [aFxGe, fix_true ha, fix_true hb, Bool.and_self, ite_true]

/-- Slice `[i, e)` of a byte buffer as a list of byte values (`0..255`). -/
def sliceBytes (s : List UInt8) (i e : Nat) : List Nat :=
  ((s.drop i).take (e - i)).map UInt8.toNat

/-- Unsigned big-endian value of a byte list. -/
def beVal : List Nat -> Nat
  | [] => 0
  | b :: rest => b * (256 ^ rest.length) + beVal rest

/-- Exact signed two's-complement integer value of a non-empty byte list. -/
def derIntVal : List Nat -> Int
  | [] => 0
  | b :: rest =>
    if b < 128 then
      ((beVal (b :: rest)) : Int)
    else
      ((beVal (b :: rest)) : Int) - (((256 ^ (rest.length + 1)) : Nat) : Int)

private theorem list_map_u8_lt (xs : List UInt8) :
    forall b, List.Mem b (xs.map UInt8.toNat) -> b < 256 := by
  induction xs with
  | nil =>
    intro b hb; cases hb
  | cons u rest ih =>
    intro b hb
    cases hb with
    | head _ => exact u.toNat_lt
    | tail _ htail => exact ih b htail

private theorem sliceBytes_bytes_lt (s : List UInt8) (i e : Nat) :
    forall b, List.Mem b (sliceBytes s i e) -> b < 256 :=
  list_map_u8_lt ((s.drop i).take (e - i))

private theorem sliceBytes_length (s : List UInt8) (i e : Nat) (h : e <= s.length) :
    (sliceBytes s i e).length = e - i := by
  simp only [sliceBytes, List.length_map, List.length_take, List.length_drop]
  omega

private theorem sliceBytes_head (s : List UInt8) (i e : Nat) (hie : i < e) (hes : e <= s.length) :
    exists tail, sliceBytes s i e = (s[i]'(by omega)).toNat :: tail /\
      tail.length = e - i - 1 /\
      (forall (h2 : i + 1 < e), exists tail2, tail = (s[i + 1]'(by omega)).toNat :: tail2) := by
  have h1 : i < s.length := by omega
  have hdrop : s.drop i = s[i]'h1 :: s.drop (i + 1) := List.drop_eq_getElem_cons h1
  have hsub : e - i = (e - i - 1) + 1 := by omega
  unfold sliceBytes
  rw [hdrop, hsub, List.take_succ_cons, List.map_cons]
  refine Exists.intro (((s.drop (i + 1)).take (e - i - 1)).map UInt8.toNat) (And.intro rfl (And.intro ?_ ?_))
  . simp only [List.length_map, List.length_take, List.length_drop]; omega
  . intro h2
    have h1' : i + 1 < s.length := by omega
    have hdrop2 : s.drop (i + 1) = s[i + 1]'h1' :: s.drop (i + 2) := List.drop_eq_getElem_cons h1'
    have hsub2 : e - i - 1 = (e - i - 2) + 1 := by omega
    rw [hdrop2, hsub2, List.take_succ_cons, List.map_cons]
    exact Exists.intro _ rfl

private theorem beVal_lt (bs : List Nat) (hBytes : forall b, List.Mem b bs -> b < 256) :
    beVal bs < 256 ^ bs.length := by
  induction bs with
  | nil => simp [beVal]
  | cons b rest ih =>
    have hb : b < 256 := hBytes b (List.Mem.head rest)
    have hRest : forall x, List.Mem x rest -> x < 256 := fun x hx => hBytes x (List.Mem.tail b hx)
    have ih' := ih hRest
    simp only [beVal, List.length_cons, Nat.pow_succ]
    have hmul : b * 256 ^ rest.length + 256 ^ rest.length <= 256 * 256 ^ rest.length := by
      have hle : (b + 1) * 256 ^ rest.length <= 256 * 256 ^ rest.length :=
        Nat.mul_le_mul_right _ (Nat.succ_le_of_lt hb)
      rw [Nat.add_mul, Nat.one_mul] at hle
      exact hle
    omega

private theorem beVal_inj_same_len : forall (bs1 bs2 : List Nat),
    bs1.length = bs2.length ->
    (forall b, List.Mem b bs1 -> b < 256) ->
    (forall b, List.Mem b bs2 -> b < 256) ->
    beVal bs1 = beVal bs2 -> bs1 = bs2
  | [], [], _, _, _, _ => rfl
  | b1 :: r1, b2 :: r2, hLen, hB1, hB2, hEq => by
    have hrLen : r1.length = r2.length := by simpa using hLen
    have hr1B : forall x, List.Mem x r1 -> x < 256 := fun x hx => hB1 x (List.Mem.tail b1 hx)
    have hr2B : forall x, List.Mem x r2 -> x < 256 := fun x hx => hB2 x (List.Mem.tail b2 hx)
    have hlt1 : beVal r1 < 256 ^ r1.length := beVal_lt r1 hr1B
    have hlt2 : beVal r2 < 256 ^ r1.length := by rw [hrLen]; exact beVal_lt r2 hr2B
    have hEq' : b1 * 256 ^ r1.length + beVal r1 = b2 * 256 ^ r1.length + beVal r2 := by
      simpa [beVal, hrLen] using hEq
    have hbEq : b1 = b2 := by
      have hpos : 0 < 256 ^ r1.length := Nat.pow_pos (by decide : 0 < 256)
      have hd1 : (b1 * 256 ^ r1.length + beVal r1) / 256 ^ r1.length = b1 := by
        rw [Nat.mul_comm, Nat.mul_add_div hpos, Nat.div_eq_of_lt hlt1, Nat.add_zero]
      have hd2 : (b2 * 256 ^ r1.length + beVal r2) / 256 ^ r1.length = b2 := by
        rw [Nat.mul_comm, Nat.mul_add_div hpos, Nat.div_eq_of_lt hlt2, Nat.add_zero]
      rw [<- hd1, hEq', hd2]
    subst hbEq
    have hrEq : beVal r1 = beVal r2 := by omega
    exact congrArg (fun r => b1 :: r) (beVal_inj_same_len r1 r2 hrLen hr1B hr2B hrEq)

private theorem derIntVal_nonneg_upper (a : Nat) (rest : List Nat)
    (ha : a < 128) (hRest : forall x, List.Mem x rest -> x < 256) :
    0 <= derIntVal (a :: rest) /\ derIntVal (a :: rest) < (((128 * (256 ^ rest.length)) : Nat) : Int) := by
  have hlt := beVal_lt rest hRest
  have hmul : a * 256 ^ rest.length + 256 ^ rest.length <= 128 * 256 ^ rest.length := by
    have hle : (a + 1) * 256 ^ rest.length <= 128 * 256 ^ rest.length :=
      Nat.mul_le_mul_right _ (Nat.succ_le_of_lt ha)
    rw [Nat.add_mul, Nat.one_mul] at hle
    exact hle
  have hnat : beVal (a :: rest) < 128 * 256 ^ rest.length := by simp only [beVal]; omega
  simp only [derIntVal, ha, ite_true]
  omega

private theorem derIntVal_nonneg_lower (a b : Nat) (tail : List Nat)
    (ha : a < 128) (hMin : Not (a = 0 /\ b < 128)) :
    (((128 * (256 ^ tail.length)) : Nat) : Int) <= derIntVal (a :: b :: tail) := by
  have hnat : 128 * 256 ^ tail.length <= beVal (a :: b :: tail) := by
    simp only [beVal, List.length_cons, Nat.pow_succ]
    by_cases ha0 : a = 0
    . subst ha0
      have hb : 128 <= b := by
        by_cases h : b < 128
        . exact False.elim (hMin (And.intro rfl h))
        . omega
      have hmul : 128 * 256 ^ tail.length <= b * 256 ^ tail.length := Nat.mul_le_mul_right _ hb
      omega
    . have ha1 : 1 <= a := by omega
      have hmul : 1 * (256 ^ tail.length * 256) <= a * (256 ^ tail.length * 256) :=
        Nat.mul_le_mul_right _ ha1
      omega
  simp only [derIntVal, ha, ite_true]
  omega

private theorem derIntVal_neg_lower (a : Nat) (rest : List Nat)
    (ha1 : 128 <= a) (ha2 : a < 256) (hRest : forall x, List.Mem x rest -> x < 256) :
    -((((128 * (256 ^ rest.length)) : Nat) : Int)) <= derIntVal (a :: rest) /\ derIntVal (a :: rest) < 0 := by
  have hlt := beVal_lt rest hRest
  have hlo : 128 * 256 ^ rest.length <= a * 256 ^ rest.length := Nat.mul_le_mul_right _ ha1
  have hhi : a * 256 ^ rest.length + 256 ^ rest.length <= 256 * 256 ^ rest.length := by
    have hle : (a + 1) * 256 ^ rest.length <= 256 * 256 ^ rest.length :=
      Nat.mul_le_mul_right _ (Nat.succ_le_of_lt ha2)
    rw [Nat.add_mul, Nat.one_mul] at hle
    exact hle
  have hltAll : beVal (a :: rest) < 256 ^ (rest.length + 1) := by
    simp only [beVal, Nat.pow_succ]; omega
  have hgeHalf : 128 * 256 ^ rest.length <= beVal (a :: rest) := by
    simp only [beVal]; omega
  have hhalf : 256 ^ (rest.length + 1) = 128 * 256 ^ rest.length + 128 * 256 ^ rest.length := by
    rw [Nat.pow_succ]; omega
  have hnotlt : Not (a < 128) := by omega
  simp only [derIntVal, hnotlt, ite_false]
  omega

private theorem derIntVal_neg_upper (a b : Nat) (tail : List Nat)
    (ha1 : 128 <= a) (ha2 : a < 256) (hb2 : b < 256)
    (hTail : forall x, List.Mem x tail -> x < 256) (hMin : Not (a = 255 /\ 128 <= b)) :
    derIntVal (a :: b :: tail) < -((((128 * (256 ^ tail.length)) : Nat) : Int)) := by
  have hnotlt : Not (a < 128) := by omega
  have hltT := beVal_lt tail hTail
  have hnat : beVal (a :: b :: tail) + 128 * 256 ^ tail.length < 256 ^ (tail.length + 1 + 1) := by
    simp only [beVal, List.length_cons, Nat.pow_succ]
    by_cases ha255 : a = 255
    . subst ha255
      have hb : b < 128 := by
        by_cases h : 128 <= b
        . exact False.elim (hMin (And.intro rfl h))
        . omega
      have hmul : (b + 1) * 256 ^ tail.length <= 128 * 256 ^ tail.length :=
        Nat.mul_le_mul_right _ (Nat.succ_le_of_lt hb)
      rw [Nat.add_mul, Nat.one_mul] at hmul
      omega
    . have haLe : a + 1 <= 255 := by omega
      have hmulA : (a + 1) * (256 ^ tail.length * 256) <= 255 * (256 ^ tail.length * 256) :=
        Nat.mul_le_mul_right _ haLe
      rw [Nat.add_mul, Nat.one_mul] at hmulA
      have hmulB : (b + 1) * 256 ^ tail.length <= 256 * 256 ^ tail.length :=
        Nat.mul_le_mul_right _ (Nat.succ_le_of_lt hb2)
      rw [Nat.add_mul, Nat.one_mul] at hmulB
      omega
  simp only [derIntVal, hnotlt, ite_false, List.length_cons]
  omega

private theorem pow256_mono {m n : Nat} (h : m <= n) : 256 ^ m <= 256 ^ n :=
  Nat.pow_le_pow_right (by decide : 0 < 256) h

private def DerIntMinimal (bs : List Nat) : Prop :=
  Not (bs = []) /\
  (forall b, List.Mem b bs -> b < 256) /\
  (forall a b tail, bs = a :: b :: tail ->
    Not (a = 0 /\ b < 128) /\ Not (a = 255 /\ 128 <= b))

private theorem derIntMinimal_canonical_unique (bs1 bs2 : List Nat)
    (h1 : DerIntMinimal bs1) (h2 : DerIntMinimal bs2)
    (hEq : derIntVal bs1 = derIntVal bs2) : bs1 = bs2 := by
  cases bs1 with
  | nil => exact False.elim (h1.1 rfl)
  | cons a1 r1 =>
    cases bs2 with
    | nil => exact False.elim (h2.1 rfl)
    | cons a2 r2 =>
      have ha1B : a1 < 256 := h1.2.1 a1 (List.Mem.head r1)
      have ha2B : a2 < 256 := h2.2.1 a2 (List.Mem.head r2)
      have hr1B : forall x, List.Mem x r1 -> x < 256 := fun x hx => h1.2.1 x (List.Mem.tail a1 hx)
      have hr2B : forall x, List.Mem x r2 -> x < 256 := fun x hx => h2.2.1 x (List.Mem.tail a2 hx)
      have hLenEq : r1.length = r2.length := by
        by_cases hlt1 : a1 < 128
        . have hb1 := derIntVal_nonneg_upper a1 r1 hlt1 hr1B
          have hlt2 : a2 < 128 := by
            by_cases h : a2 < 128
            . exact h
            . have hb2 := derIntVal_neg_lower a2 r2 (by omega) ha2B hr2B; omega
          have hb2 := derIntVal_nonneg_upper a2 r2 hlt2 hr2B
          by_cases hcmp : r1.length < r2.length
          . cases r2 with
            | nil => simp at hcmp
            | cons b2 t2 =>
              have hlo2 := derIntVal_nonneg_lower a2 b2 t2 hlt2 (h2.2.2 a2 b2 t2 rfl).1
              have hle : r1.length <= t2.length := by simp at hcmp; omega
              have hpow : 128 * 256 ^ r1.length <= 128 * 256 ^ t2.length :=
                Nat.mul_le_mul_left 128 (pow256_mono hle)
              omega
          . by_cases hcmp2 : r2.length < r1.length
            . cases r1 with
              | nil => simp at hcmp2
              | cons b1 t1 =>
                have hlo1 := derIntVal_nonneg_lower a1 b1 t1 hlt1 (h1.2.2 a1 b1 t1 rfl).1
                have hle : r2.length <= t1.length := by simp at hcmp2; omega
                have hpow : 128 * 256 ^ r2.length <= 128 * 256 ^ t1.length :=
                  Nat.mul_le_mul_left 128 (pow256_mono hle)
                omega
            . omega
        . have hb1 := derIntVal_neg_lower a1 r1 (by omega) ha1B hr1B
          have hge2 : 128 <= a2 := by
            by_cases h : a2 < 128
            . have hb2 := derIntVal_nonneg_upper a2 r2 h hr2B; omega
            . omega
          have hb2 := derIntVal_neg_lower a2 r2 hge2 ha2B hr2B
          by_cases hcmp : r1.length < r2.length
          . cases r2 with
            | nil => simp at hcmp
            | cons b2 t2 =>
              have hup2 := derIntVal_neg_upper a2 b2 t2 hge2 ha2B
                (hr2B b2 (List.Mem.head t2))
                (fun x hx => hr2B x (List.Mem.tail b2 hx))
                (h2.2.2 a2 b2 t2 rfl).2
              have hle : r1.length <= t2.length := by simp at hcmp; omega
              have hpow : 128 * 256 ^ r1.length <= 128 * 256 ^ t2.length :=
                Nat.mul_le_mul_left 128 (pow256_mono hle)
              omega
          . by_cases hcmp2 : r2.length < r1.length
            . cases r1 with
              | nil => simp at hcmp2
              | cons b1 t1 =>
                have hup1 := derIntVal_neg_upper a1 b1 t1 (by omega) ha1B
                  (hr1B b1 (List.Mem.head t1))
                  (fun x hx => hr1B x (List.Mem.tail b1 hx))
                  (h1.2.2 a1 b1 t1 rfl).2
                have hle : r2.length <= t1.length := by simp at hcmp2; omega
                have hpow : 128 * 256 ^ r2.length <= 128 * 256 ^ t1.length :=
                  Nat.mul_le_mul_left 128 (pow256_mono hle)
                omega
            . omega
      have hBeEq : beVal (a1 :: r1) = beVal (a2 :: r2) := by
        by_cases hlt1 : a1 < 128
        . have hlt2 : a2 < 128 := by
            by_cases h : a2 < 128
            . exact h
            . have hb1 := derIntVal_nonneg_upper a1 r1 hlt1 hr1B
              have hb2 := derIntVal_neg_lower a2 r2 (by omega) ha2B hr2B
              omega
          simp only [derIntVal, hlt1, hlt2, ite_true] at hEq
          omega
        . have hnot2 : Not (a2 < 128) := by
            by_cases h : a2 < 128
            . have hb1 := derIntVal_neg_lower a1 r1 (by omega) ha1B hr1B
              have hb2 := derIntVal_nonneg_upper a2 r2 h hr2B
              omega
            . exact h
          simp only [derIntVal, hlt1, hnot2, ite_false, hLenEq] at hEq
          omega
      exact beVal_inj_same_len (a1 :: r1) (a2 :: r2) (by simpa using hLenEq) h1.2.1 h2.2.1 hBeEq

/-- Exact inclusive bounds biconditional for live extracted `between?` on fixnum inputs. -/
theorem asn1_between_p_iff (n lo hi : Int) (hn : Fix n) (hlo : Fix lo) (hhi : Fix hi) :
    between_p_typed n lo hi = true <-> (lo <= n /\ n <= hi) := by
  simp only [between_p_typed, wrap_eq hn, wrap_eq hlo, wrap_eq hhi,
    Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]

private theorem integer_ok_p_eval (s : List UInt8) (i e : Int)
    (hs : s.length < 2 ^ 60) (hi0 : 0 <= i) (hie : i <= e) (hes : e <= s.length) :
    integer_ok_p (AVal.str s) (AVal.int i) (AVal.int e) =
      if hlt : i < e then
        if h1 : i + 1 = e then aTrue
        else
          let a := (s[i.toNat]'(by omega)).toNat
          let b := (s[(i + 1).toNat]'(by omega)).toNat
          aBool (decide (Not ((a = 0 /\ b < 128) \/ (a = 255 /\ 128 <= b))))
      else AVal.nil := by
  have hfi : Fix i := fix_of_nat_bound hi0 (by omega)
  have hfe : Fix e := fix_of_nat_bound (by omega) (by omega)
  have hf1 : Fix 1 := by unfold Fix aFxHalf; omega
  simp only [integer_ok_p, aGuardTy, aIsStr, aGuard, in61_true (fix_true hfi),
    in61_true (fix_true hfe), ite_true, aFxLt_valid hfi hfe, aTruth_aBool]
  by_cases hlt : i < e
  . have hfi1 : Fix (i + 1) := fix_of_nat_bound (by omega) (by omega)
    simp only [hlt, decide_true, dite_true, ite_true, aFxAdd_valid hfi hf1 hfi1,
      aFxEq_valid hfi1 hfe, aTruth_aBool]
    by_cases h1 : i + 1 = e
    . simp only [h1, decide_true, dite_true, ite_true]; rfl
    . have hidx1 : i + 1 < s.length := by omega
      have hcc0 := aCharCodeAt_valid s i hfi hi0 (by omega)
      have hcc1 := aCharCodeAt_valid s (i + 1) hfi1 (by omega) hidx1
      simp only [h1, decide_false, dite_false, ite_false, Bool.false_eq_true]
      rw [hcc0, hcc1]
      have ha : (s[i.toNat]'(by omega)).toNat < 256 := (s[i.toNat]'(by omega)).toNat_lt
      have hb : (s[(i + 1).toNat]'(by omega)).toNat < 256 := (s[(i + 1).toNat]'(by omega)).toNat_lt
      generalize (s[i.toNat]'(by omega)).toNat = a at ha
      generalize (s[(i + 1).toNat]'(by omega)).toNat = b at hb
      have hfa : Fix (a : Int) := by unfold Fix aFxHalf; omega
      have hfb : Fix (b : Int) := by unfold Fix aFxHalf; omega
      have hf0 : Fix 0 := by unfold Fix aFxHalf; omega
      have hf128 : Fix 128 := by unfold Fix aFxHalf; omega
      have hf255 : Fix 255 := by unfold Fix aFxHalf; omega
      rw [aFxEq_valid hfa hf0, aFxLt_valid hfb hf128, aFxEq_valid hfa hf255, aFxGe_valid hfb hf128]
      by_cases ha0 : a = 0
      . subst ha0
        by_cases hb128 : b < 128
        . have h1' : decide (((0 : Nat) : Int) = 0) = true := by decide
          have h2' : decide ((b : Int) < 128) = true := by rw [decide_eq_true_eq]; omega
          have hbad : decide (Not ((0 = 0 /\ b < 128) \/ (0 = 255 /\ 128 <= b))) = false := by
            rw [decide_eq_false_iff_not]; exact fun h => h (Or.inl (And.intro rfl hb128))
          rw [h1', h2', hbad]; rfl
        . have h1' : decide (((0 : Nat) : Int) = 0) = true := by decide
          have h2' : decide ((b : Int) < 128) = false := by rw [decide_eq_false_iff_not]; omega
          have h3' : decide (((0 : Nat) : Int) = 255) = false := by decide
          have hok : decide (Not ((0 = 0 /\ b < 128) \/ (0 = 255 /\ 128 <= b))) = true := by
            rw [decide_eq_true_eq]; omega
          rw [h1', h2', h3', hok]; rfl
      . have ha0' : decide ((a : Int) = 0) = false := by rw [decide_eq_false_iff_not]; omega
        by_cases ha255 : a = 255
        . subst ha255
          by_cases hb128 : 128 <= b
          . have h1' : decide (((255 : Nat) : Int) = 255) = true := by decide
            have h2' : decide ((b : Int) >= 128) = true := by rw [decide_eq_true_eq]; omega
            have hbad : decide (Not ((255 = 0 /\ b < 128) \/ (255 = 255 /\ 128 <= b))) = false := by
              rw [decide_eq_false_iff_not]; exact fun h => h (Or.inr (And.intro rfl hb128))
            rw [ha0', h1', h2', hbad]; rfl
          . have h1' : decide (((255 : Nat) : Int) = 255) = true := by decide
            have h2' : decide ((b : Int) >= 128) = false := by rw [decide_eq_false_iff_not]; omega
            have hok : decide (Not ((255 = 0 /\ b < 128) \/ (255 = 255 /\ 128 <= b))) = true := by
              rw [decide_eq_true_eq]; omega
            rw [ha0', h1', h2', hok]; rfl
        . have ha255' : decide ((a : Int) = 255) = false := by rw [decide_eq_false_iff_not]; omega
          have hok : decide (Not ((a = 0 /\ b < 128) \/ (a = 255 /\ 128 <= b))) = true := by
            rw [decide_eq_true_eq]; omega
          rw [ha0', ha255', hok]; rfl
  . simp only [hlt, decide_false, dite_false, ite_false, Bool.false_eq_true]

/-- Exact X.690 Section 8.3 minimal signed INTEGER acceptance biconditional over live extracted `integer-ok?`. -/
theorem asn1_integer_ok_p_iff (s : List UInt8) (i e : Int)
    (hs : s.length < 2 ^ 60) (hi0 : 0 <= i) (hie : i <= e) (hes : e <= s.length) :
    integer_ok_p (AVal.str s) (AVal.int i) (AVal.int e) = aTrue <->
      (i < e /\
        (i + 1 = e \/
          exists (h1 : i.toNat < s.length) (h2 : (i + 1).toNat < s.length),
            let a := (s[i.toNat]'h1).toNat
            let b := (s[(i + 1).toNat]'h2).toNat
            Not ((a = 0 /\ b < 128) \/ (a = 255 /\ 128 <= b)))) := by
  rw [integer_ok_p_eval s i e hs hi0 hie hes]
  by_cases hlt : i < e
  . rw [dite_eq_left hlt]
    by_cases h1 : i + 1 = e
    . rw [dite_eq_left h1]
      exact Iff.intro (fun _ => And.intro hlt (Or.inl h1)) (fun _ => rfl)
    . rw [dite_eq_right h1]
      constructor
      . intro htrue
        have hok : Not (((s[i.toNat]'(by omega)).toNat = 0 /\ (s[(i + 1).toNat]'(by omega)).toNat < 128) \/
                        ((s[i.toNat]'(by omega)).toNat = 255 /\ 128 <= (s[(i + 1).toNat]'(by omega)).toNat)) := by
          by_cases hc : Not (((s[i.toNat]'(by omega)).toNat = 0 /\ (s[(i + 1).toNat]'(by omega)).toNat < 128) \/
                             ((s[i.toNat]'(by omega)).toNat = 255 /\ 128 <= (s[(i + 1).toNat]'(by omega)).toNat))
          . exact hc
          . simp [hc, aBool, aTrue] at htrue
        exact And.intro hlt (Or.inr (Exists.intro (by omega) (Exists.intro (by omega) hok)))
      . intro h
        cases h.2 with
        | inl h1' => exact False.elim (h1 h1')
        | inr hex =>
          cases hex with
          | intro _ hex2 =>
            cases hex2 with
            | intro _ hok => simp [hok, aBool]
  . rw [dite_eq_right hlt]
    exact Iff.intro (fun h => by cases h) (fun h => False.elim (hlt h.1))

/-- Manual conditional `AlienNative` bridge for live extracted `integer-ok?` on valid spans. -/
theorem asn1_integer_ok_p_aval_bridge (s : Array UInt8) (i e : Int64)
    (hs : s.size < 2 ^ 60)
    (hi0 : 0 <= i.toInt) (hie : i.toInt <= e.toInt) (hes : e.toInt <= s.size) :
    integer_ok_p (AVal.str s.toList) (aOfI64 i) (aOfI64 e) =
      aOfBool (AlienNative.integer_ok_p s i e) := by
  have hfi : Fix i.toInt := fix_of_nat_bound hi0 (by omega)
  have hf1 : Fix 1 := by unfold Fix aFxHalf; omega
  have h1_val : (Int64.ofInt 1).toInt = 1 := i64_small_toInt (by omega) (by omega)
  rw [aOfI64, aOfI64, integer_ok_p_eval s.toList i.toInt e.toInt (by rw [Array.length_toList]; exact hs) hi0 hie (by rw [Array.length_toList]; exact hes)]
  unfold AlienNative.integer_ok_p
  simp only [aFx61_cmp_lt, aFx61_cmp_eq, aFx61_cmp_ge]
  by_cases hlt : i.toInt < e.toInt
  . have hfi1 : Fix (i.toInt + 1) := fix_of_nat_bound (by omega) (by omega)
    have hadd : (aFx61Add i (Int64.ofInt 1)).toInt = i.toInt + 1 := by
      have := aFx61Add_valid i (Int64.ofInt 1) hfi (by rw [h1_val]; exact hf1) (by rw [h1_val]; exact hfi1)
      rwa [h1_val] at this
    rw [dite_eq_left hlt]
    simp only [hlt, decide_true, Bool.true_and, hadd]
    by_cases h1 : i.toInt + 1 = e.toInt
    . rw [dite_eq_left h1]
      simp only [h1, decide_true, Bool.true_or]; rfl
    . rw [dite_eq_right h1]
      have hidx1 : i.toInt + 1 < s.size := by omega
      simp only [h1, decide_false, Bool.false_or,
        aStrByteAtI_valid s i.toInt hi0 (by omega),
        aStrByteAtI_valid s (i.toInt + 1) (by omega) hidx1,
        i64_u8_toInt,
        i64_small_toInt (k := 0) (by omega) (by omega),
        i64_small_toInt (k := 128) (by omega) (by omega),
        i64_small_toInt (k := 255) (by omega) (by omega)]
      have hsame0 : (s.toList[i.toInt.toNat]'(by rw [Array.length_toList]; omega)).toNat =
          (s[i.toInt.toNat]'(by omega)).toNat := rfl
      have hsame1 : (s.toList[(i.toInt + 1).toNat]'(by rw [Array.length_toList]; omega)).toNat =
          (s[(i.toInt + 1).toNat]'(by omega)).toNat := rfl
      rw [hsame0, hsame1]
      generalize (s[i.toInt.toNat]'(by omega)).toNat = a
      generalize (s[(i.toInt + 1).toNat]'(by omega)).toNat = b
      unfold aOfBool
      apply congrArg aBool
      by_cases ha0 : a = 0
      . subst ha0
        by_cases hb128 : b < 128
        . have h1' : decide (((0 : Nat) : Int) = 0) = true := by decide
          have h2' : decide ((b : Int) < 128) = true := by rw [decide_eq_true_eq]; omega
          have hbad : decide (Not ((0 = 0 /\ b < 128) \/ (0 = 255 /\ 128 <= b))) = false := by
            rw [decide_eq_false_iff_not]; exact fun h => h (Or.inl (And.intro rfl hb128))
          rw [h1', h2', hbad]; rfl
        . have h1' : decide (((0 : Nat) : Int) = 0) = true := by decide
          have h2' : decide ((b : Int) < 128) = false := by rw [decide_eq_false_iff_not]; omega
          have h3' : decide (((0 : Nat) : Int) = 255) = false := by decide
          have hok : decide (Not ((0 = 0 /\ b < 128) \/ (0 = 255 /\ 128 <= b))) = true := by
            rw [decide_eq_true_eq]; omega
          rw [h1', h2', h3', hok]; rfl
      . have ha0' : decide ((a : Int) = 0) = false := by rw [decide_eq_false_iff_not]; omega
        by_cases ha255 : a = 255
        . subst ha255
          by_cases hb128 : 128 <= b
          . have h1' : decide (((255 : Nat) : Int) = 255) = true := by decide
            have h2' : decide ((b : Int) >= 128) = true := by rw [decide_eq_true_eq]; omega
            have hbad : decide (Not ((255 = 0 /\ b < 128) \/ (255 = 255 /\ 128 <= b))) = false := by
              rw [decide_eq_false_iff_not]; exact fun h => h (Or.inr (And.intro rfl hb128))
            rw [ha0', h1', h2', hbad]; rfl
          . have h1' : decide (((255 : Nat) : Int) = 255) = true := by decide
            have h2' : decide ((b : Int) >= 128) = false := by rw [decide_eq_false_iff_not]; omega
            have hok : decide (Not ((255 = 0 /\ b < 128) \/ (255 = 255 /\ 128 <= b))) = true := by
              rw [decide_eq_true_eq]; omega
            rw [ha0', h1', h2', hok]; rfl
        . have ha255' : decide ((a : Int) = 255) = false := by rw [decide_eq_false_iff_not]; omega
          have hok : decide (Not ((a = 0 /\ b < 128) \/ (a = 255 /\ 128 <= b))) = true := by
            rw [decide_eq_true_eq]; omega
          rw [ha0', ha255', hok]; rfl
  . rw [dite_eq_right hlt]
    simp only [hlt, decide_false, Bool.false_and]; rfl

/-- Live extracted `integer-ok?` rejects every in-range empty span (`i = e`). -/
theorem asn1_integer_ok_p_rejects_empty (s : List UInt8) (i : Int)
    (hs : s.length < 2 ^ 60) (hi0 : 0 <= i) (his : i <= s.length) :
    integer_ok_p (AVal.str s) (AVal.int i) (AVal.int i) = AVal.nil := by
  rw [integer_ok_p_eval s i i hs hi0 (by omega) his]
  have hlt : Not (i < i) := by omega
  simp [hlt]

/-- Live extracted `integer-ok?` rejects any multi-byte DER INTEGER with redundant leading `0x00`. -/
theorem asn1_integer_ok_p_rejects_redundant_zero (s : List UInt8) (i e : Int)
    (hs : s.length < 2 ^ 60) (hi0 : 0 <= i) (h2 : i + 1 < e) (hes : e <= s.length)
    (ha : (s[i.toNat]'(by omega)).toNat = 0)
    (hb : (s[(i + 1).toNat]'(by omega)).toNat < 128) :
    integer_ok_p (AVal.str s) (AVal.int i) (AVal.int e) = AVal.nil := by
  rw [integer_ok_p_eval s i e hs hi0 (by omega) hes]
  have hlt : i < e := by omega
  have hne : Not (i + 1 = e) := by omega
  have hbad : Not (Not (((s[i.toNat]'(by omega)).toNat = 0 /\ (s[(i + 1).toNat]'(by omega)).toNat < 128) \/
                        ((s[i.toNat]'(by omega)).toNat = 255 /\ 128 <= (s[(i + 1).toNat]'(by omega)).toNat))) :=
    fun h => h (Or.inl (And.intro ha hb))
  simp [hlt, hne, hbad, aBool]

/-- Live extracted `integer-ok?` rejects any multi-byte DER INTEGER with redundant `0xFF` sign extension. -/
theorem asn1_integer_ok_p_rejects_redundant_sign_ext (s : List UInt8) (i e : Int)
    (hs : s.length < 2 ^ 60) (hi0 : 0 <= i) (h2 : i + 1 < e) (hes : e <= s.length)
    (ha : (s[i.toNat]'(by omega)).toNat = 255)
    (hb : 128 <= (s[(i + 1).toNat]'(by omega)).toNat) :
    integer_ok_p (AVal.str s) (AVal.int i) (AVal.int e) = AVal.nil := by
  rw [integer_ok_p_eval s i e hs hi0 (by omega) hes]
  have hlt : i < e := by omega
  have hne : Not (i + 1 = e) := by omega
  have hbad : Not (Not (((s[i.toNat]'(by omega)).toNat = 0 /\ (s[(i + 1).toNat]'(by omega)).toNat < 128) \/
                        ((s[i.toNat]'(by omega)).toNat = 255 /\ 128 <= (s[(i + 1).toNat]'(by omega)).toNat))) :=
    fun h => h (Or.inr (And.intro ha hb))
  simp [hlt, hne, hbad, aBool]

private theorem integer_ok_eval_implies_derIntMinimal (s : List UInt8) (i e : Nat)
    (hes : e <= s.length)
    (hok : (if hlt : (i : Int) < (e : Int) then
              if h1 : (i : Int) + 1 = (e : Int) then aTrue
              else
                let a := (s[((i : Int)).toNat]'(by omega)).toNat
                let b := (s[((i : Int) + 1).toNat]'(by omega)).toNat
                aBool (decide (Not ((a = 0 /\ b < 128) \/ (a = 255 /\ 128 <= b))))
            else AVal.nil) = aTrue) :
    DerIntMinimal (sliceBytes s i e) := by
  by_cases hlt : (i : Int) < (e : Int)
  . rw [dite_eq_left hlt] at hok
    have hlt' : i < e := by omega
    refine And.intro ?_ (And.intro (sliceBytes_bytes_lt s i e) ?_)
    . intro hemp
      have hlen := sliceBytes_length s i e hes
      rw [hemp] at hlen; simp at hlen; omega
    . intro a b tail heq
      have hlen : (sliceBytes s i e).length = tail.length + 2 := by rw [heq]; simp
      have hlen' := sliceBytes_length s i e hes
      have h2 : i + 1 < e := by omega
      have hne1 : Not ((i : Int) + 1 = (e : Int)) := by omega
      rw [dite_eq_right hne1] at hok
      have hnot : Not (((s[i]'(by omega)).toNat = 0 /\ (s[i + 1]'(by omega)).toNat < 128) \/
                       ((s[i]'(by omega)).toNat = 255 /\ 128 <= (s[i + 1]'(by omega)).toNat)) := by
        by_cases hc : Not (((s[i]'(by omega)).toNat = 0 /\ (s[i + 1]'(by omega)).toNat < 128) \/
                           ((s[i]'(by omega)).toNat = 255 /\ 128 <= (s[i + 1]'(by omega)).toNat))
        . exact hc
        . have hc' : Not (((s[((i : Int)).toNat]'(by omega)).toNat = 0 /\ (s[((i : Int) + 1).toNat]'(by omega)).toNat < 128) \/
                          ((s[((i : Int)).toNat]'(by omega)).toNat = 255 /\ 128 <= (s[((i : Int) + 1).toNat]'(by omega)).toNat)) -> False := by
            intro h; apply hc
            simpa [show ((i : Int)).toNat = i from rfl, show ((i : Int) + 1).toNat = i + 1 by omega] using h
          simp [hc', aBool, aTrue] at hok; omega
      cases sliceBytes_head s i e hlt' hes with
      | intro t1 hpair =>
        cases hpair.2.2 h2 with
        | intro t2 hcons2 =>
          rw [hpair.1, hcons2] at heq
          injection heq with ha htail
          injection htail with hb _
          rw [<- ha, <- hb]
          exact And.intro (fun h0 => hnot (Or.inl h0)) (fun hff => hnot (Or.inr hff))
  . rw [dite_eq_right hlt] at hok; cases hok

/-- Canonical uniqueness directly over live extracted `lib/asn1.aln` `integer-ok?`:
    any two valid spans accepted by `integer-ok?` that decode to the same signed two's-complement
    integer have byte-for-byte identical slices. -/
theorem asn1_integer_ok_p_canonical_unique
    (s1 s2 : List UInt8) (i1 e1 i2 e2 : Nat)
    (hs1 : s1.length < 2 ^ 60) (hs2 : s2.length < 2 ^ 60)
    (h1 : i1 <= e1) (he1 : e1 <= s1.length)
    (h2 : i2 <= e2) (he2 : e2 <= s2.length)
    (hok1 : integer_ok_p (AVal.str s1) (AVal.int (i1 : Int)) (AVal.int (e1 : Int)) = aTrue)
    (hok2 : integer_ok_p (AVal.str s2) (AVal.int (i2 : Int)) (AVal.int (e2 : Int)) = aTrue)
    (hval : derIntVal (sliceBytes s1 i1 e1) = derIntVal (sliceBytes s2 i2 e2)) :
    sliceBytes s1 i1 e1 = sliceBytes s2 i2 e2 := by
  rw [integer_ok_p_eval s1 (i1 : Int) (e1 : Int) hs1 (by omega) (by omega) (by omega)] at hok1
  rw [integer_ok_p_eval s2 (i2 : Int) (e2 : Int) hs2 (by omega) (by omega) (by omega)] at hok2
  exact derIntMinimal_canonical_unique (sliceBytes s1 i1 e1) (sliceBytes s2 i2 e2)
    (integer_ok_eval_implies_derIntMinimal s1 i1 e1 he1 hok1)
    (integer_ok_eval_implies_derIntMinimal s2 i2 e2 he2 hok2)
    hval

private theorem mask_nat_eq (n : Nat) (hn : n <= 7) :
    (aFxShl (AVal.int 1) (AVal.int (n : Int))) = AVal.int ((1 <<< n) : Int) := by
  have hcases : n = 0 \/ n = 1 \/ n = 2 \/ n = 3 \/ n = 4 \/ n = 5 \/ n = 6 \/ n = 7 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide

private theorem pow2_le_128 (n : Nat) (hn : n <= 7) : 1 <= 1 <<< n /\ 1 <<< n <= 128 := by
  have hcases : n = 0 \/ n = 1 \/ n = 2 \/ n = 3 \/ n = 4 \/ n = 5 \/ n = 6 \/ n = 7 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide

private theorem emod_small_toNat {k : Nat} (hk : k < 256) : ((k : Int).emod aFxModVal).toNat = k := by
  have heq : (k : Int).emod aFxModVal = (k : Int) := by
    unfold aFxModVal
    exact Int.emod_eq_of_lt (by omega) (by omega)
  rw [heq]
  rfl

private theorem bit_and_eq (last n : Nat) (hlast : last < 256) (hn : n <= 7) :
    aFxAnd (AVal.int (last : Int)) (AVal.int ((((1 <<< n) - 1) : Nat) : Int)) =
      AVal.int ((last &&& ((1 <<< n) - 1)) : Int) := by
  have hpow := pow2_le_128 n hn
  have hfl : aIsFix (last : Int) = true := fix_true (by unfold Fix aFxHalf; omega)
  have hfm : aIsFix ((((1 <<< n) - 1) : Nat) : Int) = true := fix_true (by unfold Fix aFxHalf; omega)
  have hres : last &&& ((1 <<< n) - 1) <= last := Nat.and_le_left
  have hw : aFxWrap ((last &&& ((1 <<< n) - 1)) : Int) = ((last &&& ((1 <<< n) - 1)) : Int) :=
    wrap_eq (by unfold Fix aFxHalf; omega)
  have hm1 := emod_small_toNat hlast
  have hm2 : (((((1 <<< n) - 1) : Nat) : Int).emod aFxModVal).toNat = (1 <<< n) - 1 :=
    emod_small_toNat (by omega)
  simp only [aFxAnd, hfl, hfm, Bool.and_self, ite_true, aFxAndInt, hm1, hm2]
  exact congrArg AVal.int hw

private theorem bit_string_ok_p_eval (s : List UInt8) (i e : Int)
    (hs : s.length < 2 ^ 60) (hi0 : 0 <= i) (hie : i <= e) (hes : e <= s.length) :
    bit_string_ok_p (AVal.str s) (AVal.int i) (AVal.int e) =
      if hlt : i < e then
        let n := (s[i.toNat]'(by omega)).toNat
        if n <= 7 then
          if n = 0 then aTrue
          else if h2 : i + 1 < e then
            aBool (decide (((s[(e - 1).toNat]'(by omega)).toNat &&& ((1 <<< n) - 1)) = 0))
          else AVal.nil
        else AVal.nil
      else AVal.nil := by
  have hfi : Fix i := fix_of_nat_bound hi0 (by omega)
  have hfe : Fix e := fix_of_nat_bound (by omega) (by omega)
  have hf0 : Fix 0 := by unfold Fix aFxHalf; omega
  have hf1 : Fix 1 := by unfold Fix aFxHalf; omega
  have hf7 : Fix 7 := by unfold Fix aFxHalf; omega
  simp only [bit_string_ok_p, aGuardTy, aIsStr, aGuard, in61_true (fix_true hfi),
    in61_true (fix_true hfe), ite_true, aFxLt_valid hfi hfe, aTruth_aBool]
  by_cases hlt : i < e
  . have hfn : Fix ((s[i.toNat]'(by omega)).toNat : Int) := u8_toNat_fix _
    simp only [hlt, dite_true, decide_true, ite_true,
      aCharCodeAt_valid s i hfi hi0 (by omega)]
    rw [aFxLe_valid hfn hf7, aTruth_aBool]
    by_cases hn7 : (s[i.toNat]'(by omega)).toNat <= 7
    . have hn7' : ((s[i.toNat]'(by omega)).toNat : Int) <= 7 := by omega
      simp only [hn7, hn7', ite_true, decide_true, aFxEq_valid hfn hf0, aTruth_aBool]
      by_cases hn0 : (s[i.toNat]'(by omega)).toNat = 0
      . have hn0' : decide (((s[i.toNat]'(by omega)).toNat : Int) = 0) = true := by rw [decide_eq_true_eq]; omega
        rw [ite_eq_left hn0, hn0']; rfl
      . have hn0' : decide (((s[i.toNat]'(by omega)).toNat : Int) = 0) = false := by rw [decide_eq_false_iff_not]; omega
        have hfi1 : Fix (i + 1) := fix_of_nat_bound (by omega) (by omega)
        rw [ite_eq_right hn0, hn0']
        simp only [ite_false, Bool.false_eq_true, aFxAdd_valid hfi hf1 hfi1,
          aFxLt_valid hfi1 hfe, aTruth_aBool]
        by_cases h2 : i + 1 < e
        . have hfe1 : Fix (e - 1) := fix_of_nat_bound (by omega) (by omega)
          have hpow := pow2_le_128 (s[i.toNat]'(by omega)).toNat hn7
          have hfpow : Fix ((1 <<< (s[i.toNat]'(by omega)).toNat) : Int) := by unfold Fix aFxHalf; omega
          have hfmask : Fix ((((1 <<< (s[i.toNat]'(by omega)).toNat) - 1) : Nat) : Int) := by unfold Fix aFxHalf; omega
          have hsubeq : ((1 <<< (s[i.toNat]'(by omega)).toNat) : Int) - (1 : Int) =
              ((((1 <<< (s[i.toNat]'(by omega)).toNat) - 1) : Nat) : Int) := by omega
          have hsub : aFxSub (AVal.int ((1 <<< (s[i.toNat]'(by omega)).toNat) : Int)) (AVal.int 1) =
              AVal.int ((((1 <<< (s[i.toNat]'(by omega)).toNat) - 1) : Nat) : Int) := by
            have h := aFxSub_valid hfpow hf1 (by rw [hsubeq]; exact hfmask)
            rwa [hsubeq] at h
          have hlb_lt : (s[(e - 1).toNat]'(by omega)).toNat < 256 := (s[(e - 1).toNat]'(by omega)).toNat_lt
          have hfand : Fix (((s[(e - 1).toNat]'(by omega)).toNat &&& ((1 <<< (s[i.toNat]'(by omega)).toNat) - 1)) : Int) := by
            have : (s[(e - 1).toNat]'(by omega)).toNat &&& ((1 <<< (s[i.toNat]'(by omega)).toNat) - 1) <=
                (s[(e - 1).toNat]'(by omega)).toNat := Nat.and_le_left
            unfold Fix aFxHalf; omega
          rw [dite_eq_left h2]
          simp only [h2, decide_true, ite_true, aFxSub_valid hfe hf1 hfe1,
            aCharCodeAt_valid s (e - 1) hfe1 (by omega) (by omega),
            mask_nat_eq _ hn7]
          rw [hsub, bit_and_eq _ _ hlb_lt hn7, aFxEq_valid hf0 hfand]
          apply congrArg aBool
          generalize ((s[(e - 1).toNat]'(by omega)).toNat &&& ((1 <<< (s[i.toNat]'(by omega)).toNat) - 1)) = v
          by_cases hv : v = 0
          . subst hv; decide
          . have hv' : Not ((0 : Int) = (v : Int)) := by omega
            simp [hv, hv']
        . rw [dite_eq_right h2]
          simp only [h2, decide_false, ite_false, Bool.false_eq_true]
    . have hn7' : Not (((s[i.toNat]'(by omega)).toNat : Int) <= 7) := by omega
      rw [ite_eq_right hn7]
      simp only [hn7', decide_false, ite_false, Bool.false_eq_true]
  . rw [dite_eq_right hlt]
    simp only [hlt, decide_false, ite_false, Bool.false_eq_true]

/-- Exact X.690 Section 8.6 DER BIT STRING acceptance biconditional over live extracted `bit-string-ok?`. -/
theorem asn1_bit_string_ok_p_iff (s : List UInt8) (i e : Int)
    (hs : s.length < 2 ^ 60) (hi0 : 0 <= i) (hie : i <= e) (hes : e <= s.length) :
    bit_string_ok_p (AVal.str s) (AVal.int i) (AVal.int e) = aTrue <->
      (exists (h1 : i.toNat < s.length),
        i < e /\
        let n := (s[i.toNat]'h1).toNat
        n <= 7 /\
        (n = 0 \/
          (i + 1 < e /\
            exists (hlast : (e - 1).toNat < s.length),
              ((s[(e - 1).toNat]'hlast).toNat &&& ((1 <<< n) - 1)) = 0))) := by
  rw [bit_string_ok_p_eval s i e hs hi0 hie hes]
  by_cases hlt : i < e
  . rw [dite_eq_left hlt]
    by_cases hn7 : (s[i.toNat]'(by omega)).toNat <= 7
    . rw [ite_eq_left hn7]
      by_cases hn0 : (s[i.toNat]'(by omega)).toNat = 0
      . rw [ite_eq_left hn0]
        exact Iff.intro (fun _ => Exists.intro (by omega) (And.intro hlt (And.intro hn7 (Or.inl hn0)))) (fun _ => rfl)
      . rw [ite_eq_right hn0]
        by_cases h2 : i + 1 < e
        . rw [dite_eq_left h2]
          constructor
          . intro htrue
            have hz : ((s[(e - 1).toNat]'(by omega)).toNat &&& ((1 <<< (s[i.toNat]'(by omega)).toNat) - 1)) = 0 := by
              by_cases hc : ((s[(e - 1).toNat]'(by omega)).toNat &&& ((1 <<< (s[i.toNat]'(by omega)).toNat) - 1)) = 0
              . exact hc
              . rw [decide_eq_false hc] at htrue; cases htrue
            exact Exists.intro (by omega) (And.intro hlt (And.intro hn7 (Or.inr (And.intro h2 (Exists.intro (by omega) hz)))))
          . intro hex
            cases hex with
            | intro _ hrest =>
              cases hrest.2.2 with
              | inl hn0' => exact False.elim (hn0 hn0')
              | inr hpair =>
                cases hpair.2 with
                | intro _ hz => rw [decide_eq_true hz]; rfl
        . rw [dite_eq_right h2]
          exact Iff.intro (fun h => by cases h) (fun hex => by
            cases hex with
            | intro _ hrest =>
              cases hrest.2.2 with
              | inl hn0' => exact False.elim (hn0 hn0')
              | inr hpair => exact False.elim (h2 hpair.1))
    . rw [ite_eq_right hn7]
      exact Iff.intro (fun h => by cases h) (fun hex => by
        cases hex with
        | intro _ hrest => exact False.elim (hn7 hrest.2.1))
  . rw [dite_eq_right hlt]
    exact Iff.intro (fun h => by cases h) (fun hex => by
      cases hex with
      | intro _ hrest => exact False.elim (hlt hrest.1))

/-- Manual conditional `AlienNative` bridge for live extracted `bit-string-ok?` on valid spans. -/
theorem asn1_bit_string_ok_p_aval_bridge (s : Array UInt8) (i e : Int64)
    (hs : s.size < 2 ^ 60)
    (hi0 : 0 <= i.toInt) (hie : i.toInt <= e.toInt) (hes : e.toInt <= s.size) :
    bit_string_ok_p (AVal.str s.toList) (aOfI64 i) (aOfI64 e) =
      aOfBool (AlienNative.bit_string_ok_p s i e) := by
  have hfi : Fix i.toInt := fix_of_nat_bound hi0 (by omega)
  have hfe : Fix e.toInt := fix_of_nat_bound (by omega) (by omega)
  have hf1 : Fix 1 := by unfold Fix aFxHalf; omega
  have h1_val : (Int64.ofInt 1).toInt = 1 := i64_small_toInt (by omega) (by omega)
  rw [aOfI64, aOfI64, bit_string_ok_p_eval s.toList i.toInt e.toInt (by rw [Array.length_toList]; exact hs) hi0 hie (by rw [Array.length_toList]; exact hes)]
  unfold AlienNative.bit_string_ok_p
  simp only [aFx61_cmp_lt, aFx61_cmp_le, aFx61_cmp_eq]
  by_cases hlt : i.toInt < e.toInt
  . have hidx0 : i.toInt < s.size := by omega
    rw [dite_eq_left hlt]
    simp only [hlt, decide_true, Bool.true_and,
      aStrByteAtI_valid s i.toInt hi0 hidx0, i64_u8_toInt,
      i64_small_toInt (k := 7) (by omega) (by omega),
      i64_small_toInt (k := 0) (by omega) (by omega)]
    have hsame0 : (s.toList[i.toInt.toNat]'(by rw [Array.length_toList]; omega)).toNat =
        (s[i.toInt.toNat]'(by omega)).toNat := rfl
    rw [hsame0]
    by_cases hn7 : (s[i.toInt.toNat]'(by omega)).toNat <= 7
    . have hn7' : decide (((s[i.toInt.toNat]'(by omega)).toNat : Int) <= 7) = true := by rw [decide_eq_true_eq]; omega
      rw [ite_eq_left hn7, hn7', Bool.true_and]
      by_cases hn0 : (s[i.toInt.toNat]'(by omega)).toNat = 0
      . have hn0' : decide (((s[i.toInt.toNat]'(by omega)).toNat : Int) = 0) = true := by rw [decide_eq_true_eq]; omega
        rw [ite_eq_left hn0, hn0', Bool.true_or]; rfl
      . have hn0' : decide (((s[i.toInt.toNat]'(by omega)).toNat : Int) = 0) = false := by rw [decide_eq_false_iff_not]; omega
        have hfi1 : Fix (i.toInt + 1) := fix_of_nat_bound (by omega) (by omega)
        have hadd : (aFx61Add i (Int64.ofInt 1)).toInt = i.toInt + 1 := by
          have := aFx61Add_valid i (Int64.ofInt 1) hfi (by rw [h1_val]; exact hf1) (by rw [h1_val]; exact hfi1)
          rwa [h1_val] at this
        rw [ite_eq_right hn0, hn0', Bool.false_or, hadd]
        by_cases h2 : i.toInt + 1 < e.toInt
        . have hfe1 : Fix (e.toInt - 1) := fix_of_nat_bound (by omega) (by omega)
          have hsub_e : (aFx61Sub e (Int64.ofInt 1)).toInt = e.toInt - 1 := by
            have := aFx61Sub_valid e (Int64.ofInt 1) hfe (by rw [h1_val]; exact hf1) (by rw [h1_val]; exact hfe1)
            rwa [h1_val] at this
          have hidx_last : e.toInt - 1 < s.size := by omega
          rw [dite_eq_left h2]
          simp only [h2, decide_true, Bool.true_and, hsub_e,
            aStrByteAtI_valid s (e.toInt - 1) (by omega) hidx_last]
          have hsame1 : (s.toList[(e.toInt - 1).toNat]'(by rw [Array.length_toList]; omega)).toNat =
              (s[(e.toInt - 1).toNat]'(by omega)).toNat := rfl
          rw [hsame1]
          have hlb_lt : (s[(e.toInt - 1).toNat]'(by omega)).toNat < 256 := (s[(e.toInt - 1).toNat]'(by omega)).toNat_lt
          generalize (s[i.toInt.toNat]'(by omega)).toNat = n at hn7
          generalize (s[(e.toInt - 1).toNat]'(by omega)).toNat = lb at hlb_lt
          have hshl_toInt : (aFx61Sub (aFx61Shl (Int64.ofInt 1) (Int64.ofInt (Int.ofNat n))) (Int64.ofInt 1)).toInt =
              ((((1 <<< n) - 1) : Nat) : Int) := by
            have hc : n = 0 \/ n = 1 \/ n = 2 \/ n = 3 \/ n = 4 \/ n = 5 \/ n = 6 \/ n = 7 := by omega
            rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
          have hand_toInt : (aFx61And (Int64.ofInt (Int.ofNat lb))
              (aFx61Sub (aFx61Shl (Int64.ofInt 1) (Int64.ofInt (Int.ofNat n))) (Int64.ofInt 1))).toInt =
              ((lb &&& ((1 <<< n) - 1)) : Int) := by
            have hpow := pow2_le_128 n hn7
            have hres : lb &&& ((1 <<< n) - 1) <= lb := Nat.and_le_left
            have hwrap : aFxWrap ((lb &&& ((1 <<< n) - 1)) : Int) = ((lb &&& ((1 <<< n) - 1)) : Int) :=
              wrap_eq (by unfold Fix aFxHalf; omega)
            have hlb_i64 : (Int64.ofInt (Int.ofNat lb)).toInt = (lb : Int) := by
              change (Int64.ofInt (lb : Int)).toInt = (lb : Int)
              exact alien_i64_ofInt_toInt (by omega) (by omega)
            have hm1 := emod_small_toNat hlb_lt
            have hm2 : (((((1 <<< n) - 1) : Nat) : Int).emod aFxModVal).toNat = (1 <<< n) - 1 :=
              emod_small_toNat (by omega)
            unfold aFx61And aFxAndInt
            rw [aFx61OfInt_toInt, hlb_i64, hshl_toInt, hm1, hm2]
            change aFxWrap (aFxWrap ((lb &&& ((1 <<< n) - 1)) : Int)) = _
            rw [hwrap, hwrap]
          rw [hand_toInt]
          unfold aOfBool
          apply congrArg aBool
          generalize (lb &&& ((1 <<< n) - 1)) = v
          by_cases hv : v = 0
          . subst hv; decide
          . have hv' : Not ((0 : Int) = (v : Int)) := by omega
            simp [hv, hv']
        . rw [dite_eq_right h2]
          simp only [h2, decide_false, Bool.false_and]; rfl
    . have hn7' : decide (((s[i.toInt.toNat]'(by omega)).toNat : Int) <= 7) = false := by rw [decide_eq_false_iff_not]; omega
      rw [ite_eq_right hn7, hn7', Bool.false_and]; rfl
  . rw [dite_eq_right hlt]
    simp only [hlt, decide_false, Bool.false_and]; rfl

#print axioms asn1_between_p_iff
#print axioms asn1_integer_ok_p_iff
#print axioms asn1_integer_ok_p_aval_bridge
#print axioms asn1_integer_ok_p_rejects_empty
#print axioms asn1_integer_ok_p_rejects_redundant_zero
#print axioms asn1_integer_ok_p_rejects_redundant_sign_ext
#print axioms asn1_integer_ok_p_canonical_unique
#print axioms asn1_bit_string_ok_p_iff
#print axioms asn1_bit_string_ok_p_aval_bridge

end Asn1DerExtractedProof
