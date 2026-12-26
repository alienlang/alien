-- @alien-proof: proof-of-extracted
import TlsQuicKeyScheduleExtracted

/-
  Input-output proofs about six production helpers in lib/acr_tls_crypto.aln and lib/acr_quic_crypto.aln:
  bytes-ct-eq, bytes-u24-be, bytes-u32-be, u24-be-at, pref-cipher and pref-classic. The definitions come from
  the same alien-lean extraction as TlsQuicKeyScheduleExtractedProof.lean, which has no theorem that constrains them.

  bytes-ct-eq takes two strings in the source. The first argument of the extracted `bytes_ct_eq` is recursion fuel
  that the extractor adds, and the loop returns nil when it runs out. The loop takes one step per four bytes and one
  per leftover byte. The runtime has no such limit.

  A negative offset counts from the end of the string in the source. The `u24-be-at` theorems do not cover negative
  offsets.

  These theorems say what each function returns. They say nothing about how long it takes, so they do not show that
  bytes-ct-eq runs in constant time. A trap at run time is an `AVal.err` or an unmodelled type value here.
-/

set_option linter.unusedSectionVars false

namespace TlsQuicHelpersExtractedProof

open AlienPrelude
open TlsQuicKeyScheduleExtracted

variable [AValModel]

private theorem fix_iff {n : Int} :
    aIsFix n = true ↔ -1152921504606846976 ≤ n ∧ n < 1152921504606846976 := by
  simp only [aIsFix, aFxHalf, decide_eq_true_eq, ge_iff_le]

private theorem in61_fix {n : Int} (h : aIsFix n = true) : aIn61 (AVal.int n) = true := by
  have := fix_iff.mp h
  simp only [aIn61, decide_eq_true_eq]
  omega

private theorem in61_not_fix {n : Int} (h : aIsFix n = false) : aIn61 (AVal.int n) = false := by
  have h' : ¬(aIsFix n = true) := by simp only [h, Bool.false_eq_true, not_false_eq_true]
  rw [fix_iff] at h'
  simp only [aIn61, decide_eq_false_iff_not]
  omega

private theorem wrap_fix {n : Int} (h : aIsFix n = true) : aFxWrap n = n :=
  aFxWrap_of_bounds (fix_iff.mp h).1 (fix_iff.mp h).2

private theorem truth_bool (b : Bool) : aTruth (aBool b) = b := by cases b <;> rfl

private theorem fxeq_fix {a b : Int} (ha : aIsFix a = true) (hb : aIsFix b = true) :
    aFxEq (AVal.int a) (AVal.int b) = aBool (decide (a = b)) := by
  simp only [aFxEq, ha, hb, Bool.and_self, ite_true]

private theorem add_fix {a b : Int} (ha : aIsFix a = true) (hb : aIsFix b = true) (hab : aIsFix (a + b) = true) :
    aFxAdd (AVal.int a) (AVal.int b) = AVal.int (a + b) := by
  simp only [aFxAdd, ha, hb, Bool.and_self, ite_true, aFxAddInt, wrap_fix ha, wrap_fix hb, wrap_fix hab]

/-- A right shift by `k` is floor division by `d = 2 ^ k`. -/
private theorem shr_fix {v k d : Int} (hv : aIsFix v = true) (hk : aIsFix k = true)
    (hd : (2 : Int) ^ (Int.emod (aFxWrap k) 64).toNat = d) (h0 : 0 ≤ d) (hq : aIsFix (v / d) = true) :
    aFxShr (AVal.int v) (AVal.int k) = AVal.int (v / d) := by
  simp only [aFxShr, hv, hk, Bool.and_self, ite_true, aFxShrInt, hd, wrap_fix hv,
    Int.fdiv_eq_ediv_of_nonneg v h0, wrap_fix hq]

private theorem shr_8_16_24 {v : Int} (hv : aIsFix v = true) :
    aFxShr (AVal.int v) (AVal.int 8) = AVal.int (v / 256) ∧
    aFxShr (AVal.int v) (AVal.int 16) = AVal.int (v / 65536) ∧
    aFxShr (AVal.int v) (AVal.int 24) = AVal.int (v / 16777216) := by
  have hb := fix_iff.mp hv
  exact ⟨shr_fix hv rfl rfl (by decide) (fix_iff.mpr (by omega)),
    shr_fix hv rfl rfl (by decide) (fix_iff.mpr (by omega)),
    shr_fix hv rfl rfl (by decide) (fix_iff.mpr (by omega))⟩

private theorem and_mask (v : Int) (k : Nat) (hk : k ≤ 24) :
    aFxAndInt v (2 ^ k - 1) = v % 2 ^ k := by
  have hp : (2 : Nat) ^ k ≤ 2 ^ 24 := Nat.pow_le_pow_right (by decide) hk
  have hp0 : 0 < (2 : Nat) ^ k := Nat.two_pow_pos k
  have hc : ((2 : Int) ^ k) = ((2 ^ k : Nat) : Int) := by simp only [Int.natCast_pow]; rfl
  have hd : ((2 ^ k : Nat) : Int) ∣ 2305843009213693952 := by
    refine ⟨((2 ^ (61 - k) : Nat) : Int), ?_⟩
    rw [← Int.natCast_mul, ← Nat.pow_add, show k + (61 - k) = 61 by omega]; rfl
  rw [hc]
  generalize hm : (2 : Nat) ^ k = m at *
  have hr0 : 0 ≤ v % (m : Int) := Int.emod_nonneg _ (by omega)
  have hr1 : v % (m : Int) < m := Int.emod_lt_of_pos _ (by omega)
  have hmask : (Int.emod ((m : Int) - 1) 2305843009213693952).toNat = 2 ^ k - 1 := by
    have : Int.emod ((m : Int) - 1) 2305843009213693952 = (m : Int) - 1 := Int.emod_eq_of_lt (by omega) (by omega)
    rw [this]; omega
  have hn : Int.ofNat ((Int.emod v 2305843009213693952).toNat % m) = v % (m : Int) := by
    have hv0 : 0 ≤ Int.emod v 2305843009213693952 := Int.emod_nonneg _ (by decide)
    rw [Int.ofNat_eq_natCast, Int.natCast_emod, Int.toNat_of_nonneg hv0]
    exact Int.emod_emod_of_dvd v hd
  simp only [aFxAndInt, aFxModVal]
  rw [hmask, Nat.and_two_pow_sub_one_eq_mod, hm, hn]
  exact wrap_fix (fix_iff.mpr (by omega))

private theorem and_255 {v : Int} (hv : aIsFix v = true) :
    aFxAnd (AVal.int v) (AVal.int 255) = AVal.int (v % 256) := by
  simp only [aFxAnd, hv, show aIsFix 255 = true by rfl, Bool.and_self, ite_true]
  exact congrArg AVal.int (and_mask v 8 (by decide))

private theorem byte_of_int (x : Int) : aBytesByte (AVal.int x) = AVal.str [UInt8.ofNat (x % 256).toNat] := by
  have h : (x % 256).toNat % 256 = (x % 256).toNat := Nat.mod_eq_of_lt (by omega)
  simp only [aBytesByte, aBytesOfInt, aLowBytes, aLeBytes, show ((2 : Int) ^ (8 * 1)) = 256 by decide, h]

/-- For every fixnum, `bytes-u24-be` returns exactly three bytes: bits 16-23, then 8-15, then 0-7. Higher bits and the
    sign are dropped, so the output determines `v` only for `0 ≤ v < 2^24`. -/
theorem tls_u24_be_encode_exact (v : Int) (hv : aIsFix v = true) :
    bytes_u24_be (AVal.int v) = AVal.str [UInt8.ofNat (v / 65536 % 256).toNat,
      UInt8.ofNat (v / 256 % 256).toNat, UInt8.ofNat (v % 256).toNat] := by
  have hb := fix_iff.mp hv
  obtain ⟨h8, h16, _⟩ := shr_8_16_24 hv
  simp only [bytes_u24_be, aGuard, in61_fix hv, ite_true, h8, h16, and_255 hv,
    and_255 (fix_iff.mpr (by omega) : aIsFix (v / 256) = true),
    and_255 (fix_iff.mpr (by omega) : aIsFix (v / 65536) = true),
    byte_of_int, Int.emod_emod, aStrAppend, List.cons_append, List.nil_append, aGuardTy, aIsStr]

/-- For every fixnum, `bytes-u32-be` returns exactly four bytes: bits 24-31, 16-23, 8-15, then 0-7. Higher bits and the
    sign are dropped, so the output determines `v` only for `0 ≤ v < 2^32`. -/
theorem tls_u32_be_encode_exact (v : Int) (hv : aIsFix v = true) :
    bytes_u32_be (AVal.int v) = AVal.str [UInt8.ofNat (v / 16777216 % 256).toNat,
      UInt8.ofNat (v / 65536 % 256).toNat, UInt8.ofNat (v / 256 % 256).toNat, UInt8.ofNat (v % 256).toNat] := by
  obtain ⟨h8, h16, h24⟩ := shr_8_16_24 hv
  simp only [bytes_u32_be, aGuard, in61_fix hv, ite_true, h8, h16, h24, byte_of_int,
    aStrAppend, List.cons_append, List.nil_append, aGuardTy, aIsStr]

/-- Outside the fixnum range neither encoder returns bytes. -/
theorem tls_be_encode_rejects_non_fixnum (v : Int) (hv : aIsFix v = false) :
    bytes_u24_be (AVal.int v) = AVal.err "i64-range" ∧ bytes_u32_be (AVal.int v) = AVal.err "i64-range" := by
  simp only [bytes_u24_be, bytes_u32_be, aGuard, in61_not_fix hv, Bool.false_eq_true, ite_false, and_self]

private theorem byte_at {bs : List UInt8} {i : Nat} (h : i < bs.length) (hlen : bs.length < 2 ^ 60) :
    aCharCodeAt (AVal.str bs) (AVal.int i) = AVal.int (bs[i].toNat : Int) := by
  have hf : aIsFix (i : Int) = true := fix_iff.mpr (by omega)
  have h0 : ¬((i : Int) < 0) := by omega
  simp only [aCharCodeAt, hf, Bool.not_true, Bool.false_eq_true, ite_false, h0, Int.toNat_natCast,
    List.getElem?_eq_getElem h, Int.ofNat_eq_natCast]

private theorem byte_past_end {bs : List UInt8} {i : Int} (h : (bs.length : Int) ≤ i) :
    ∃ e, aCharCodeAt (AVal.str bs) (AVal.int i) = AVal.err e := by
  have h0 : ¬(i < 0) := by omega
  have hn : bs[i.toNat]? = none := List.getElem?_eq_none (by omega)
  by_cases hf : aIsFix i = true
  · exact ⟨"oob", by simp only [aCharCodeAt, hf, Bool.not_true, Bool.false_eq_true, ite_false, h0, hn]⟩
  · exact ⟨"not-fixnum", by simp only [aCharCodeAt, hf, Bool.not_false, ite_true]⟩

private theorem or_shifted (hi lo k : Nat) (hh : hi < 256) (hl : lo < 2 ^ k) (hk : k ≤ 16) :
    aFxOr (aFxShl (AVal.int (hi : Int)) (AVal.int (k : Int))) (AVal.int (lo : Int)) =
      AVal.int ((hi * 2 ^ k + lo : Nat) : Int) := by
  have hp : (2 : Nat) ^ k ≤ 2 ^ 16 := Nat.pow_le_pow_right (by decide) hk
  have hm : hi * 2 ^ k ≤ 255 * 2 ^ 16 := Nat.mul_le_mul (by omega) hp
  have fixn : ∀ n : Nat, n < 2 ^ 32 → aIsFix (n : Int) = true := fun n hn => fix_iff.mpr (by omega)
  have modn : ∀ n : Nat, n < 2 ^ 32 → (Int.emod (n : Int) 2305843009213693952).toNat = n := by
    intro n hn
    have : Int.emod (n : Int) 2305843009213693952 = n := Int.emod_eq_of_lt (by omega) (by omega)
    rw [this, Int.toNat_natCast]
  have hs : (Int.emod (k : Int) 64).toNat = k := by
    have : Int.emod (k : Int) 64 = k := Int.emod_eq_of_lt (by omega) (by omega)
    rw [this, Int.toNat_natCast]
  have hshl : aFxShl (AVal.int (hi : Int)) (AVal.int (k : Int)) = AVal.int ((hi * 2 ^ k : Nat) : Int) := by
    simp only [aFxShl, fixn hi (by omega), fixn k (by omega), Bool.and_self, ite_true, aFxShlInt, aFxModVal,
      wrap_fix (fixn k (by omega)), hs, modn hi (by omega), Nat.shiftLeft_eq, Int.ofNat_eq_natCast,
      wrap_fix (fixn (hi * 2 ^ k) (by omega))]
  have hor : (hi * 2 ^ k) ||| lo = hi * 2 ^ k + lo := by
    rw [Nat.mul_comm, Nat.two_pow_add_eq_or_of_lt hl]
  rw [hshl]
  simp only [aFxOr, fixn (hi * 2 ^ k) (by omega), fixn lo (by omega), Bool.and_self, ite_true, aFxOrInt, aFxModVal,
    modn (hi * 2 ^ k) (by omega), modn lo (by omega), hor, Int.ofNat_eq_natCast,
    wrap_fix (fixn (hi * 2 ^ k + lo) (by omega))]

/-- For every offset with three bytes left, `u24-be-at` returns those bytes as a big-endian number. -/
theorem tls_u24_be_at_exact (bs : List UInt8) (i : Nat) (h : i + 2 < bs.length) (hlen : bs.length < 2 ^ 60) :
    u24_be_at (AVal.str bs) (AVal.int i) =
      AVal.int ((bs[i].toNat * 65536 + bs[i + 1].toNat * 256 + bs[i + 2].toNat : Nat) : Int) := by
  have hfi : aIsFix (i : Int) = true := fix_iff.mpr (by omega)
  have h1 : aFxAdd (AVal.int i) (AVal.int 1) = AVal.int ((i + 1 : Nat) : Int) :=
    add_fix hfi rfl (fix_iff.mpr (by omega))
  have h2 : aFxAdd (AVal.int i) (AVal.int 2) = AVal.int ((i + 2 : Nat) : Int) :=
    add_fix hfi rfl (fix_iff.mpr (by omega))
  have b0 := bs[i].toNat_lt; have b1 := bs[i + 1].toNat_lt; have b2 := bs[i + 2].toNat_lt
  have ho1 := or_shifted bs[i + 1].toNat bs[i + 2].toNat 8 b1 b2 (by decide)
  have ho2 := or_shifted bs[i].toNat (bs[i + 1].toNat * 2 ^ 8 + bs[i + 2].toNat) 16 b0 (by omega) (by decide)
  have hr : aIn61 (AVal.int ((bs[i].toNat * 2 ^ 16 + (bs[i + 1].toNat * 2 ^ 8 + bs[i + 2].toNat) : Nat) : Int)) =
      true := in61_fix (fix_iff.mpr (by omega))
  simp only [Int.cast_ofNat_Int] at ho1 ho2
  simp only [u24_be_at, aGuardTy, aIsStr, ite_true, aGuard, in61_fix hfi, h1, h2,
    byte_at (by omega : i < bs.length) hlen, byte_at (by omega : i + 1 < bs.length) hlen, byte_at h hlen]
  rw [ho1, ho2]
  simp only [aRet61, hr, ite_true]
  exact congrArg (fun n : Nat => AVal.int (n : Int)) (by omega)

/-- A nonnegative offset with fewer than three bytes left never gives a number. -/
theorem tls_u24_be_at_rejects_short (bs : List UInt8) (i : Int) (hi : aIsFix i = true) (h0 : 0 ≤ i)
    (h : (bs.length : Int) ≤ i + 2) (hlen : bs.length < 2 ^ 60) :
    u24_be_at (AVal.str bs) (AVal.int i) = AVal.err "i64-range" := by
  have hb := fix_iff.mp hi
  have or_err : ∀ (x : AVal) (e : String), aFxOr x (AVal.err e) = AVal.err "not-fixnum" := by
    intro x e; cases x <;> rfl
  have fin : ∀ x e, x = AVal.err e → aRet61 x = AVal.err "i64-range" := by
    intro x e hx; rw [hx]; rfl
  simp only [u24_be_at, aGuardTy, aIsStr, ite_true, aGuard, in61_fix hi]
  apply fin _ "not-fixnum"
  by_cases h3 : (bs.length : Int) ≤ i
  · obtain ⟨e, he⟩ := byte_past_end h3
    rw [he]; rfl
  · have hlast : ∃ e, aCharCodeAt (AVal.str bs) (aFxAdd (AVal.int i) (AVal.int 2)) = AVal.err e := by
      by_cases hw : i + 2 < 1152921504606846976
      · rw [add_fix hi rfl (fix_iff.mpr (by omega))]; exact byte_past_end h
      · have hwrap : aFxAddInt i 2 = i + 2 - 2305843009213693952 := by
          have hm : Int.emod (i + 2) 2305843009213693952 = i + 2 := Int.emod_eq_of_lt (by omega) (by omega)
          simp only [aFxAddInt, wrap_fix hi, show aFxWrap 2 = 2 by rfl]
          simp only [aFxWrap, aFxModVal, aFxHalf, hm]
          exact ite_eq_left_of_eq_true _ _ (eq_true (by omega))
        have hneg : i + 2 - 2305843009213693952 < 0 := by omega
        have hneg' : i + 2 - 2305843009213693952 + (bs.length : Int) < 0 := by omega
        refine ⟨"oob", ?_⟩
        simp only [aFxAdd, hi, show aIsFix 2 = true by rfl, Bool.and_self, ite_true, hwrap, aCharCodeAt,
          (fix_iff.mpr (by omega) : aIsFix (i + 2 - 2305843009213693952) = true), Bool.not_true, Bool.false_eq_true,
          ite_false, hneg, hneg', Int.ofNat_eq_natCast]
    obtain ⟨e, he⟩ := hlast
    rw [he, or_err, or_err]

/-- Decoding what `bytes-u24-be` wrote gives back `v` modulo `2^24`, so it gives back `v` itself exactly
    when `0 ≤ v < 2^24`. -/
theorem tls_u24_be_roundtrip (v : Int) (hv : aIsFix v = true) :
    u24_be_at (bytes_u24_be (AVal.int v)) (AVal.int 0) = AVal.int (v % 16777216) ∧
    (u24_be_at (bytes_u24_be (AVal.int v)) (AVal.int 0) = AVal.int v ↔ 0 ≤ v ∧ v < 16777216) := by
  have h : u24_be_at (bytes_u24_be (AVal.int v)) (AVal.int 0) = AVal.int (v % 16777216) := by
    have byte_nat : ∀ n : Nat, n < 256 → (UInt8.ofNat n).toNat = n := by
      intro n hn; simp only [UInt8.toNat_ofNat', Nat.mod_eq_of_lt hn]
    rw [tls_u24_be_encode_exact v hv]
    refine (tls_u24_be_at_exact [_, _, _] 0 (by simp only [List.length_cons, List.length_nil]; decide)
      (by simp only [List.length_cons, List.length_nil]; decide)).trans (congrArg AVal.int ?_)
    simp only [List.getElem_cons_zero, List.getElem_cons_succ, Nat.zero_add]
    rw [byte_nat _ (by omega), byte_nat _ (by omega), byte_nat _ (by omega)]
    omega
  refine ⟨h, ?_⟩
  rw [h, AVal.int.injEq]
  omega

/-- `bytes-ct-eq-loop` steps needed for `r` remaining bytes: one per four-byte lane, then one per leftover byte. -/
private def steps (r : Nat) : Nat := r / 4 + r % 4

private theorem xor_zero {x y : Nat} (hx : x < 2 ^ 32) (hy : y < 2 ^ 32) :
    ∃ z : Nat, aFxXor (AVal.int (x : Int)) (AVal.int (y : Int)) = AVal.int (z : Int) ∧ z < 2 ^ 32 ∧
      (z = 0 ↔ x = y) := by
  have fixn : ∀ n : Nat, n < 2 ^ 32 → aIsFix (n : Int) = true := fun n hn => fix_iff.mpr (by omega)
  have modn : ∀ n : Nat, n < 2 ^ 32 → (Int.emod (n : Int) 2305843009213693952).toNat = n := by
    intro n hn
    have : Int.emod (n : Int) 2305843009213693952 = n := Int.emod_eq_of_lt (by omega) (by omega)
    rw [this, Int.toNat_natCast]
  have hz : x ^^^ y < 2 ^ 32 := Nat.xor_lt_two_pow hx hy
  have h0 : x ^^^ y = 0 ↔ x = y := by
    constructor
    · intro h
      have h' : x ^^^ y ^^^ y = 0 ^^^ y := by rw [h]
      rwa [Nat.xor_assoc, Nat.xor_self, Nat.xor_zero, Nat.zero_xor] at h'
    · intro h; rw [h, Nat.xor_self]
  refine ⟨x ^^^ y, ?_, hz, h0⟩
  simp only [aFxXor, fixn x hx, fixn y hy, Bool.and_self, ite_true, aFxXorInt, aFxModVal, modn x hx, modn y hy,
    Int.ofNat_eq_natCast, wrap_fix (fixn _ hz)]

private theorem or_zero {x y : Nat} (hx : x < 2 ^ 32) (hy : y < 2 ^ 32) :
    ∃ z : Nat, aFxOr (AVal.int (x : Int)) (AVal.int (y : Int)) = AVal.int (z : Int) ∧ z < 2 ^ 32 ∧
      (z = 0 ↔ x = 0 ∧ y = 0) := by
  have fixn : ∀ n : Nat, n < 2 ^ 32 → aIsFix (n : Int) = true := fun n hn => fix_iff.mpr (by omega)
  have modn : ∀ n : Nat, n < 2 ^ 32 → (Int.emod (n : Int) 2305843009213693952).toNat = n := by
    intro n hn
    have : Int.emod (n : Int) 2305843009213693952 = n := Int.emod_eq_of_lt (by omega) (by omega)
    rw [this, Int.toNat_natCast]
  have hz : x ||| y < 2 ^ 32 := Nat.or_lt_two_pow hx hy
  refine ⟨x ||| y, ?_, hz, Nat.or_eq_zero_iff⟩
  simp only [aFxOr, fixn x hx, fixn y hy, Bool.and_self, ite_true, aFxOrInt, aFxModVal, modn x hx, modn y hy,
    Int.ofNat_eq_natCast, wrap_fix (fixn _ hz)]

private theorem leNat4_lt (l : List UInt8) (h : l.length = 4) : aLeNat l < 2 ^ 32 := by
  match l, h with
  | [a, b, c, d], _ =>
    have := a.toNat_lt; have := b.toNat_lt; have := c.toNat_lt; have := d.toNat_lt
    simp only [aLeNat]; omega

private theorem leNat4_inj (l m : List UInt8) (hl : l.length = 4) (hm : m.length = 4) :
    aLeNat l = aLeNat m ↔ l = m := by
  match l, hl, m, hm with
  | [a, b, c, d], _, [a', b', c', d'], _ =>
    have := a.toNat_lt; have := b.toNat_lt; have := c.toNat_lt; have := d.toNat_lt
    have := a'.toNat_lt; have := b'.toNat_lt; have := c'.toNat_lt; have := d'.toNat_lt
    simp only [aLeNat, List.cons.injEq, and_true, ← UInt8.toNat_inj]
    omega

private theorem u32_load {s : List UInt8} {i : Nat} (h : i + 4 ≤ s.length) (hlen : s.length < 2 ^ 60) :
    aBytesU32At (AVal.str s) (AVal.int (i : Int)) = AVal.int ((aLeNat ((s.drop i).take 4) : Nat) : Int) := by
  have hf : aIsFix (i : Int) = true := fix_iff.mpr (by omega)
  have hb : ((i : Int) < 0 ∨ s.length < i + 4) = False := eq_false (by omega)
  simp only [aBytesU32At, aBytesLoad, hf, Bool.not_true, Bool.false_eq_true, ite_false, Int.toNat_natCast, hb,
    Int.ofNat_eq_natCast]

private theorem drop_lane (a b : List UInt8) (i : Nat) :
    a.drop i = b.drop i ↔ (a.drop i).take 4 = (b.drop i).take 4 ∧ a.drop (i + 4) = b.drop (i + 4) := by
  constructor
  · intro h; rw [← List.drop_drop, ← List.drop_drop, h]; exact ⟨rfl, rfl⟩
  · rintro ⟨h1, h2⟩
    rw [← List.take_append_drop 4 (a.drop i), ← List.take_append_drop 4 (b.drop i), h1, List.drop_drop,
      List.drop_drop, h2]

/-- From offset `i`, the loop is true exactly when nothing differed before `i`, the rest of the two strings is equal
    and the fuel covers every remaining step. -/
private theorem ct_loop_exact (a b : List UInt8) (hab : a.length = b.length) (hlen : a.length + 4 ≤ 2 ^ 60)
    (fuel : Nat) :
    ∀ i diff : Nat, i ≤ a.length → diff < 2 ^ 32 →
      bytes_ct_eq_loop fuel (AVal.str a) (AVal.str b) (AVal.int i) (AVal.int a.length) (AVal.int diff) =
        aBool (decide (steps (a.length - i) < fuel ∧ diff = 0 ∧ a.drop i = b.drop i)) := by
  have hfn : aIsFix (a.length : Int) = true := fix_iff.mpr (by omega)
  induction fuel with
  | zero => intro i diff _ _; simp only [bytes_ct_eq_loop, Nat.not_lt_zero, false_and, decide_false]; rfl
  | succ fuel ih =>
    intro i diff hi hd
    have hfi : aIsFix (i : Int) = true := fix_iff.mpr (by omega)
    have hfd : aIsFix (diff : Int) = true := fix_iff.mpr (by omega)
    have hge : aFxGe (AVal.int i) (AVal.int a.length) = aBool (decide ((i : Int) ≥ a.length)) := by
      simp only [aFxGe, hfi, hfn, Bool.and_self, ite_true]
    simp only [bytes_ct_eq_loop, aGuardTy, aIsStr, ite_true, aGuard, in61_fix hfi, in61_fix hfn, in61_fix hfd,
      hge, truth_bool]
    by_cases hend : a.length ≤ i
    · have hge' : ((i : Int) ≥ a.length) = True := eq_true (by omega)
      have hs : steps (a.length - i) < fuel + 1 := by simp only [steps]; omega
      simp only [hge', decide_true, ite_true, fxeq_fix hfd (rfl : aIsFix 0 = true), hs, true_and,
        List.drop_eq_nil_of_le hend, List.drop_eq_nil_of_le (hab ▸ hend : b.length ≤ i), and_true]
      exact congrArg aBool (decide_eq_decide.mpr (by omega))
    · have hge' : ((i : Int) ≥ a.length) = False := eq_false (by omega)
      have h4 : aFxAdd (AVal.int i) (AVal.int 4) = AVal.int ((i + 4 : Nat) : Int) :=
        add_fix hfi rfl (fix_iff.mpr (by omega))
      have h1 : aFxAdd (AVal.int i) (AVal.int 1) = AVal.int ((i + 1 : Nat) : Int) :=
        add_fix hfi rfl (fix_iff.mpr (by omega))
      have hle : aFxLe (AVal.int ((i + 4 : Nat) : Int)) (AVal.int a.length) = aBool (decide (i + 4 ≤ a.length)) := by
        simp only [aFxLe, (fix_iff.mpr (by omega) : aIsFix ((i + 4 : Nat) : Int) = true), hfn, Bool.and_self, ite_true]
        exact congrArg aBool (decide_eq_decide.mpr (by omega))
      simp only [hge', decide_false, Bool.false_eq_true, ite_false, h4, hle, truth_bool, decide_eq_true_eq, h1]
      by_cases hlane : i + 4 ≤ a.length
      · have la : ((a.drop i).take 4).length = 4 := by rw [List.length_take, List.length_drop]; omega
        have lb : ((b.drop i).take 4).length = 4 := by rw [List.length_take, List.length_drop]; omega
        obtain ⟨x, hx, hx1, hx0⟩ := xor_zero (leNat4_lt _ la) (leNat4_lt _ lb)
        obtain ⟨z, hz, hz1, hz0⟩ := or_zero hd hx1
        simp only [hlane, ite_true, u32_load hlane (by omega), u32_load (hab ▸ hlane : i + 4 ≤ b.length) (by omega),
          hx, hz, ih (i + 4) z hlane hz1]
        refine congrArg aBool (decide_eq_decide.mpr ?_)
        have hs : steps (a.length - (i + 4)) < fuel ↔ steps (a.length - i) < fuel + 1 := by simp only [steps]; omega
        rw [hs, hz0, hx0, leNat4_inj _ _ la lb, drop_lane a b i, and_assoc]
      · have hia : i < a.length := by omega
        have hib : i < b.length := by omega
        have ba := a[i].toNat_lt; have bb := b[i].toNat_lt
        obtain ⟨x, hx, hx1, hx0⟩ := xor_zero (x := a[i].toNat) (y := b[i].toNat) (by omega) (by omega)
        obtain ⟨z, hz, hz1, hz0⟩ := or_zero hd hx1
        simp only [hlane, ite_false, byte_at hia (by omega), byte_at hib (by omega), hx, hz, ih (i + 1) z hia hz1]
        refine congrArg aBool (decide_eq_decide.mpr ?_)
        have hs : steps (a.length - (i + 1)) < fuel ↔ steps (a.length - i) < fuel + 1 := by simp only [steps]; omega
        rw [hs, hz0, hx0, List.drop_eq_getElem_cons hia, List.drop_eq_getElem_cons hib, List.cons.injEq,
          UInt8.toNat_inj, and_assoc]

/-- `bytes-ct-eq` for every pair of strings and every fuel: true exactly when the strings are equal and the fuel
    covers the loop, and nil otherwise. Strings of different lengths give nil. The length bounds keep the offsets in
    the fixnum range. -/
theorem tls_bytes_ct_eq_exact (fuel : Nat) (a b : List UInt8) (ha : a.length + 4 ≤ 2 ^ 60) (hb : b.length < 2 ^ 60) :
    bytes_ct_eq fuel (AVal.str a) (AVal.str b) =
      aBool (decide (a.length / 4 + a.length % 4 < fuel ∧ a = b)) := by
  have hfa : aIsFix (a.length : Int) = true := fix_iff.mpr (by omega)
  have hfb : aIsFix (b.length : Int) = true := fix_iff.mpr (by omega)
  have hla : aLen (AVal.str a) = AVal.int (a.length : Int) := rfl
  have hlb : aLen (AVal.str b) = AVal.int (b.length : Int) := rfl
  simp only [bytes_ct_eq, aGuardTy, aIsStr, ite_true, hla, hlb, fxeq_fix hfa hfb, aNot, truth_bool]
  by_cases hab : a.length = b.length
  · have hi : ((a.length : Int) = b.length) = True := eq_true (by omega)
    have h := ct_loop_exact a b hab ha fuel 0 0 (Nat.zero_le _) (by decide)
    simp only [Int.cast_ofNat_Int, List.drop_zero, Nat.sub_zero, true_and, steps] at h
    simp only [hi, decide_true, Bool.not_true, Bool.false_eq_true, ite_false]
    rw [h]
  · have hi : ((a.length : Int) = b.length) = False := eq_false (by omega)
    have hne : (a.length / 4 + a.length % 4 < fuel ∧ a = b) = False :=
      eq_false (fun h => hab (congrArg List.length h.2))
    simp only [hi, hne, decide_false, Bool.not_false, ite_true]
    rfl

/-- With enough fuel, `bytes-ct-eq` is true exactly when the two strings have the same bytes. -/
theorem tls_bytes_ct_eq_iff (fuel : Nat) (a b : List UInt8) (ha : a.length + 4 ≤ 2 ^ 60) (hb : b.length < 2 ^ 60)
    (hfuel : a.length / 4 + a.length % 4 < fuel) :
    (bytes_ct_eq fuel (AVal.str a) (AVal.str b) = aTrue ↔ a = b) ∧
    (bytes_ct_eq fuel (AVal.str a) (AVal.str b) = AVal.nil ↔ a ≠ b) := by
  rw [tls_bytes_ct_eq_exact fuel a b ha hb]
  by_cases h : a = b
  · subst h; simp only [hfuel, and_self, decide_true, aBool, ite_true, ne_eq, not_true_eq_false, iff_false, true_and]
    intro hn; cases hn
  · simp only [h, and_false, decide_false, aBool, Bool.false_eq_true, ite_false, ne_eq, not_false_eq_true, iff_false,
      and_true]
    intro hn; cases hn

/-- An argument that is not a string reaches the type guard, which stands for the runtime type error. -/
theorem tls_bytes_ct_eq_type_guard (fuel : Nat) (a b : AVal) :
    (aIsStr a = false → ∃ v, bytes_ct_eq fuel a b = aUnmodelled "type" (AVal.pair a v)) ∧
    (aIsStr a = true → aIsStr b = false → ∃ v, bytes_ct_eq fuel a b = aUnmodelled "type" (AVal.pair b v)) := by
  constructor
  · intro h; exact ⟨_, by simp only [bytes_ct_eq, aGuardTy, h, Bool.false_eq_true, ite_false]; rfl⟩
  · intro h h'; exact ⟨_, by simp only [bytes_ct_eq, aGuardTy, h, h', Bool.false_eq_true, ite_false, ite_true]; rfl⟩

private theorem and_bit17 (v : Int) : aFxAndInt v 131072 = 131072 * (v / 131072 % 2) := by
  have hv0 : 0 ≤ Int.emod v 2305843009213693952 := Int.emod_nonneg _ (by decide)
  have hdm : v % 2305843009213693952 = Int.emod v 2305843009213693952 := rfl
  have hn : ∀ n : Nat, n &&& 131072 = 131072 * (n / 131072 % 2) := by
    intro n
    apply Nat.eq_of_testBit_eq; intro i
    rw [Nat.mul_comm, show (131072 : Nat) = 2 ^ 17 from rfl, show n / 2 ^ 17 % 2 = n / 2 ^ 17 % 2 ^ 1 from rfl]
    simp only [Nat.testBit_and, Nat.testBit_two_pow, Nat.testBit_mul_two_pow, Nat.testBit_mod_two_pow,
      Nat.testBit_div_two_pow]
    by_cases hi : i = 17
    · subst hi; simp
    · by_cases h : 17 ≤ i
      · have h1 : ¬(i - 17 < 1) := by omega
        have h2 : ¬(17 = i) := by omega
        simp only [h1, h2, decide_false, Bool.and_false, Bool.false_and]
      · have h2 : ¬(17 = i) := by omega
        simp only [h, h2, decide_false, Bool.and_false, Bool.false_and]
  have hk : (Int.emod 131072 2305843009213693952).toNat = 131072 := by decide
  simp only [aFxAndInt, aFxModVal]
  rw [hk, hn, ← hdm]
  have he : Int.ofNat (131072 * ((v % 2305843009213693952).toNat / 131072 % 2)) = 131072 * (v / 131072 % 2) := by
    rw [Int.ofNat_eq_natCast]; omega
  rw [he]
  exact wrap_fix (fix_iff.mpr (by omega))

/-- The cipher field is the low 16 bits of the preference word, whatever the higher bits hold. -/
theorem quic_pref_cipher_exact (pref : Int) :
    pref_cipher_typed pref = pref % 65536 ∧
    (aIsFix pref = true → pref_cipher (AVal.int pref) = AVal.int (pref % 65536)) := by
  have h : aFxAndInt pref 65535 = pref % 65536 := and_mask pref 16 (by decide)
  refine ⟨h, fun hf => ?_⟩
  simp only [pref_cipher, aGuard, in61_fix hf, ite_true, aFxAnd, hf, show aIsFix 65535 = true by rfl, Bool.and_self,
    h, aRet61, in61_fix (fix_iff.mpr (by omega) : aIsFix (pref % 65536) = true)]

/-- The classic flag is bit 17 (131072) of the preference word and depends on no other bit. -/
theorem quic_pref_classic_exact (pref : Int) :
    pref_classic_typed pref = decide (pref / 131072 % 2 = 1) ∧
    (aIsFix pref = true → pref_classic (AVal.int pref) = aBool (decide (pref / 131072 % 2 = 1))) := by
  have hd : decide (131072 * (pref / 131072 % 2) = 131072) = decide (pref / 131072 % 2 = 1) :=
    decide_eq_decide.mpr (by omega)
  have hf1 : aIsFix (131072 * (pref / 131072 % 2)) = true := fix_iff.mpr (by omega)
  constructor
  · simp only [pref_classic_typed, and_bit17, wrap_fix hf1, show aFxWrap 131072 = 131072 by rfl, hd]
  · intro hf
    simp only [pref_classic, aGuard, in61_fix hf, ite_true, aFxAnd, hf, show aIsFix 131072 = true by rfl,
      Bool.and_self, and_bit17, fxeq_fix hf1 (rfl : aIsFix 131072 = true), hd]

/-- Both fields of a packed word: a 16-bit cipher suite plus the offer-hybrid (65536), classic-only (131072) and
    hybrid-only (262144) flags, the values of kex-pq-flag, kex-classic-flag and kex-pq-only-flag in the source. -/
theorem quic_pref_packed_fields (cipher : Int) (offer classic only : Bool) (h0 : 0 ≤ cipher) (h1 : cipher < 65536) :
    let pref := cipher + (if offer then 65536 else 0) + (if classic then 131072 else 0) + (if only then 262144 else 0)
    pref_cipher (AVal.int pref) = AVal.int cipher ∧ pref_classic (AVal.int pref) = aBool classic := by
  intro pref
  have hp : pref = cipher + (if offer then 65536 else 0) + (if classic then 131072 else 0) +
    (if only then 262144 else 0) := rfl
  have hf : aIsFix pref = true := by
    rw [hp, fix_iff]
    cases offer <;> cases classic <;> cases only <;> simp only [ite_true, ite_false, Bool.false_eq_true] <;> omega
  rw [(quic_pref_cipher_exact pref).2 hf, (quic_pref_classic_exact pref).2 hf]
  constructor
  · refine congrArg AVal.int ?_
    rw [hp]
    cases offer <;> cases classic <;> cases only <;> simp only [ite_true, ite_false, Bool.false_eq_true] <;> omega
  · refine congrArg aBool ?_
    rw [hp]; cases classic <;> cases offer <;> cases only <;>
      simp only [ite_true, ite_false, Bool.false_eq_true, decide_eq_true_eq, decide_eq_false_iff_not] <;> omega

/-- Outside the fixnum range the preference helpers return neither a cipher nor a flag. -/
theorem quic_pref_rejects_non_fixnum (pref : Int) (hf : aIsFix pref = false) :
    pref_cipher (AVal.int pref) = AVal.err "i64-range" ∧ pref_classic (AVal.int pref) = AVal.err "i64-range" := by
  simp only [pref_cipher, pref_classic, aGuard, in61_not_fix hf, Bool.false_eq_true, ite_false, and_self]

#print axioms tls_u24_be_encode_exact
#print axioms tls_u32_be_encode_exact
#print axioms tls_be_encode_rejects_non_fixnum
#print axioms tls_u24_be_at_exact
#print axioms tls_u24_be_at_rejects_short
#print axioms tls_u24_be_roundtrip
#print axioms tls_bytes_ct_eq_exact
#print axioms tls_bytes_ct_eq_iff
#print axioms tls_bytes_ct_eq_type_guard
#print axioms quic_pref_cipher_exact
#print axioms quic_pref_classic_exact
#print axioms quic_pref_packed_fields
#print axioms quic_pref_rejects_non_fixnum

end TlsQuicHelpersExtractedProof
