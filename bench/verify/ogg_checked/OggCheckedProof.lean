-- @alien-proof: extracted
/-
  OggCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, zero custom axioms,
  pure typed extraction) formal proofs for `lib/ogg_checked.aln` (Ogg RFC 3533 page
  framing, MSB-first unreflected CRC-32 `0x04C11DB7` with zeroed checksum bytes 22..25,
  BOS/EOS/single-stream/continued/seqno/lacing/64-bit-granule anti-CVE validator,
  and canonical single-page encoder), extracted mechanically into
  `OggCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import OggCheckedExtracted

namespace OggCheckedProof
open AlienPrelude OggCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Private Vector, Arithmetic, Little-Endian, CRC-32 & Witness Helpers -/

private theorem i64Len_set (xs : List Int) (i v : Int) :
    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by
  unfold aI64VecLenTyped aI64VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem i64Ref_set_same (xs : List Int) (i v : Int) (hi0 : 0 ≤ i)
    (hi1 : i < aI64VecLenTyped xs) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) i = v := by
  rw [show aI64VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aI64VecRefTyped aI64VecSetTyped
  have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]

private theorem i64Ref_set_ne (xs : List Int) (i j v : Int) (hi0 : 0 ≤ i) (hj0 : 0 ≤ j)
    (hne : j ≠ i) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) j = aI64VecRefTyped xs j := by
  unfold aI64VecRefTyped aI64VecSetTyped
  simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
             List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]

private theorem put_i64_len (mt : List Int) (i v : Int) :
    aI64VecLenTyped (ogg_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold ogg_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (ogg_checked_put_i64_typed mt i v) i = v := by
  unfold ogg_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (ogg_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold ogg_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem get_i64_in_bounds (mt : List Int) (i : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    ogg_checked_get_i64_typed mt i = aI64VecRefTyped mt i := by
  unfold ogg_checked_get_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem meta_rc_in_bounds (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    ogg_checked_ogg_meta_rc_typed mt = aI64VecRefTyped mt 0 := by
  unfold ogg_checked_ogg_meta_rc_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  exact get_i64_in_bounds mt 0 (by omega) (by omega)

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (ogg_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold ogg_checked_meta_write_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_fail_len (mt : List Int) (e : Int) :
    aI64VecLenTyped (ogg_checked_meta_fail_typed mt e) = aI64VecLenTyped mt :=
  meta_write_len mt e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)

private theorem meta_write_ref (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (ogg_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold ogg_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem meta_write_rc (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    ogg_checked_ogg_meta_rc_typed
      (ogg_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = s0 := by
  rw [meta_rc_in_bounds _ (by rw [meta_write_len]; omega)]
  exact meta_write_ref mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 0 (by omega) (by omega)

private theorem meta_fail_rc_typed (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    ogg_checked_ogg_meta_rc_typed (ogg_checked_meta_fail_typed mt e) = e :=
  meta_write_rc mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)

private theorem meta_fail_ref_tail (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (j : Int) (hj1 : 1 ≤ j) (hj10 : j < 10) :
    aI64VecRefTyped (ogg_checked_meta_fail_typed mt e) j = -1 := by
  unfold ogg_checked_meta_fail_typed
  rw [meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) j (by omega) hj10]
  have hcases : j = 9 ∨ j = 8 ∨ j = 7 ∨ j = 6 ∨ j = 5 ∨ j = 4 ∨ j = 3 ∨ j = 2 ∨ j = 1 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> rfl

private theorem clear_short_meta_loop_len (mt : List Int) (i rem : Int) (hrem : rem ≥ 0) :
    aI64VecLenTyped (ogg_checked_clear_short_meta_loop_typed mt i rem hrem) = aI64VecLenTyped mt := by
  fun_induction ogg_checked_clear_short_meta_loop_typed mt i rem hrem
  · rfl
  · rfl
  · rename_i ih
    rw [ih, put_i64_len]

private theorem clear_short_meta_loop_ref (mt : List Int) (i rem : Int) (hrem : rem ≥ 0) (j : Int)
    (hi0 : 0 ≤ i) (hj0 : i ≤ j) (hj1 : j < i + rem) (hjn : j < aI64VecLenTyped mt) :
    aI64VecRefTyped (ogg_checked_clear_short_meta_loop_typed mt i rem hrem) j = -1 := by
  fun_induction ogg_checked_clear_short_meta_loop_typed mt i rem hrem generalizing j
  · omega
  · omega
  · rename_i mt1 i1 rem1 hrem1 _ _ ih
    by_cases hjeq : j = i1
    · subst hjeq
      have hne_loop : ∀ (m : List Int) (i2 r2 : Int) (hr2 : r2 ≥ 0) (k : Int),
          0 ≤ k → k < i2 →
          aI64VecRefTyped (ogg_checked_clear_short_meta_loop_typed m i2 r2 hr2) k =
            aI64VecRefTyped m k := by
        intro m i2 r2 hr2
        fun_induction ogg_checked_clear_short_meta_loop_typed m i2 r2 hr2
        · intro k _ _; rfl
        · intro k _ _; rfl
        · rename_i m3 i3 r3 hr3 _ _ ih3
          intro k hk0 hklt
          rw [ih3 k hk0 (by omega), put_i64_ref_ne _ _ _ _ hk0 (by omega)]
      rw [hne_loop _ _ _ _ j (by omega) (by omega)]
      exact put_i64_ref_same mt1 j (-1) (by omega) (by omega)
    · exact ih j (by omega) (by omega) (by omega) (by rw [put_i64_len]; omega)

private theorem clear_short_meta_len (mt : List Int) :
    aI64VecLenTyped (ogg_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt := by
  unfold ogg_checked_clear_short_meta_typed; dsimp only; split
  · rfl
  · exact clear_short_meta_loop_len mt 0 (aI64VecLenTyped mt) (by omega)

private theorem clear_short_meta_ref (mt : List Int) (j : Int)
    (hj0 : 0 ≤ j) (hj1 : j < aI64VecLenTyped mt) :
    aI64VecRefTyped (ogg_checked_clear_short_meta_typed mt) j = -1 := by
  unfold ogg_checked_clear_short_meta_typed; dsimp only
  simp only [show ¬ (aI64VecLenTyped mt ≤ 0) by omega, ↓reduceDIte]
  exact clear_short_meta_loop_ref mt 0 (aI64VecLenTyped mt) (by omega) j (by omega) hj0 (by omega) hj1

private theorem u8Len_nonneg (xs : List Int) : 0 ≤ aU8VecLenTyped xs := by
  unfold aU8VecLenTyped
  exact Int.natCast_nonneg _

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem put_u8_len (xs : List Int) (i v : Int) :
    aU8VecLenTyped (ogg_checked_put_u8_typed xs i v) = aU8VecLenTyped xs := by
  unfold ogg_checked_put_u8_typed; split
  · exact u8Len_set xs i v
  · rfl

private theorem get_u8_bounds (xs : List Int) (i : Int) :
    0 ≤ ogg_checked_get_u8_typed xs i ∧ ogg_checked_get_u8_typed xs i ≤ 255 := by
  unfold ogg_checked_get_u8_typed
  split
  · rename_i h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    unfold aU8VecRefTyped aU8Wrap
    simp only [show ¬ (i < 0) by omega, ↓reduceIte]
    omega
  · omega

private theorem get_u8_put_u8_same (xs : List Int) (i v : Int)
    (hi0 : 0 ≤ i) (hi1 : i < aU8VecLenTyped xs) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) :
    ogg_checked_get_u8_typed (ogg_checked_put_u8_typed xs i v) i = v := by
  unfold ogg_checked_get_u8_typed ogg_checked_put_u8_typed
  have hcond : ((((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) &&
                 (decide (v ≥ 0))) && (decide (v ≤ 255))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hcond, ↓reduceDIte]
  rw [u8Len_set]
  have hcond2 : ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hcond2, ↓reduceDIte]
  rw [show aU8VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aU8VecRefTyped aU8VecSetTyped aU8Wrap
  have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]
  omega

private theorem get_u8_put_u8_ne (xs : List Int) (i j v : Int) (hne : j ≠ i) :
    ogg_checked_get_u8_typed (ogg_checked_put_u8_typed xs i v) j = ogg_checked_get_u8_typed xs j := by
  unfold ogg_checked_put_u8_typed
  split
  · rename_i h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    unfold ogg_checked_get_u8_typed
    rw [u8Len_set]
    split
    · rename_i hj
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hj
      unfold aU8VecRefTyped aU8VecSetTyped
      simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
                 List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]
    · rfl
  · rfl

private theorem put_le32_len (dst : List Int) (wp v : Int) :
    aU8VecLenTyped (ogg_checked_put_le32_typed dst wp v) = aU8VecLenTyped dst := by
  unfold ogg_checked_put_le32_typed
  repeat rw [put_u8_len]

private theorem get_u8_put_le32_ne (dst : List Int) (wp v j : Int)
    (hne : j < wp ∨ wp + 4 ≤ j) :
    ogg_checked_get_u8_typed (ogg_checked_put_le32_typed dst wp v) j =
      ogg_checked_get_u8_typed dst j := by
  unfold ogg_checked_put_le32_typed
  repeat rw [get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem check_span_iff (n pos k : Int) :
    ogg_checked_check_span_typed n pos k = true ↔
      0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ k ∧ k ≤ n - pos := by
  unfold ogg_checked_check_span_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq]; omega

private theorem fxWrap_of_nonneg (x : Int) (h0 : 0 ≤ x) (h1 : x < aFxHalf) :
    aFxWrap x = x := by
  unfold aFxWrap
  have hlt : x < aFxModVal := by unfold aFxModVal aFxHalf at *; omega
  have hmod : x.emod aFxModVal = x := Int.emod_eq_of_lt h0 hlt
  simp only [hmod, show ¬ (x ≥ aFxHalf) by omega, ↓reduceIte]

private theorem aFxAndInt_255_bounds (a : Int) :
    0 ≤ aFxAndInt a 255 ∧ aFxAndInt a 255 < 256 := by
  unfold aFxAndInt
  have h255 : (Int.emod (255 : Int) aFxModVal).toNat = 255 := by decide
  have hlt : ((Int.emod a aFxModVal).toNat &&& (Int.emod 255 aFxModVal).toNat) < 256 := by
    rw [h255]
    exact Nat.and_lt_two_pow _ (n := 8) (by decide)
  rw [Int.ofNat_eq_natCast, fxWrap_of_nonneg _ (by omega) (by unfold aFxHalf; omega)]
  omega

/-- Reference 1-bit MSB-first Ogg CRC-32 step (`poly = 0x04C11DB7 = 79764919`). -/
private def crc32BitStepRef (c : Nat) : Nat :=
  let shifted := (c * 2) % 4294967296
  if c >= 2147483648 then shifted ^^^ 79764919 else shifted

/-- Reference 8-bit MSB-first Ogg CRC-32 byte basis for `x ∈ 0..255`. -/
private def crc32ByteBasisRef (x : Nat) : Int :=
  let c0 := (x % 256) * 16777216
  let c1 := crc32BitStepRef c0
  let c2 := crc32BitStepRef c1
  let c3 := crc32BitStepRef c2
  let c4 := crc32BitStepRef c3
  let c5 := crc32BitStepRef c4
  let c6 := crc32BitStepRef c5
  let c7 := crc32BitStepRef c6
  Int.ofNat (crc32BitStepRef c7)

/-- Extracted branchless GF(2) basis expression as a function of `x`. -/
private def crc32BasisExtracted (x : Int) : Int :=
  let m0 := aFxAndInt (aFxSubInt 0 (aFxAndInt x 1)) 79764919
  let m1 := aFxAndInt (aFxSubInt 0 (aFxAndInt (aFxShrInt x 1) 1)) 159529838
  let m2 := aFxAndInt (aFxSubInt 0 (aFxAndInt (aFxShrInt x 2) 1)) 319059676
  let m3 := aFxAndInt (aFxSubInt 0 (aFxAndInt (aFxShrInt x 3) 1)) 638119352
  let m4 := aFxAndInt (aFxSubInt 0 (aFxAndInt (aFxShrInt x 4) 1)) 1276238704
  let m5 := aFxAndInt (aFxSubInt 0 (aFxAndInt (aFxShrInt x 5) 1)) 2552477408
  let m6 := aFxAndInt (aFxSubInt 0 (aFxAndInt (aFxShrInt x 6) 1)) 881225847
  let m7 := aFxAndInt (aFxSubInt 0 (aFxShrInt x 7)) 1762451694
  let t0 := aFxXorInt (aFxXorInt m0 m1) (aFxXorInt m2 m3)
  let t1 := aFxXorInt (aFxXorInt m4 m5) (aFxXorInt m6 m7)
  aFxXorInt t0 t1

private theorem aFxAndInt_sub0_bit (bit k : Int) (hbit : bit = 0 ∨ bit = 1)
    (hk0 : 0 ≤ k) (hk1 : k < 4294967296) :
    aFxAndInt (aFxSubInt 0 bit) k = if bit = 1 then k else 0 := by
  rcases hbit with rfl | rfl
  · have h0 : aFxSubInt 0 0 = 0 := by decide
    rw [h0]
    unfold aFxAndInt
    have hm0 : (Int.emod (0 : Int) aFxModVal).toNat = 0 := by decide
    rw [hm0, Nat.zero_and]
    simp only [show ¬ ((0 : Int) = 1) by omega, ↓reduceIte]
    decide
  · have h1 : aFxSubInt 0 1 = -1 := by decide
    rw [h1]
    unfold aFxAndInt
    have hm1 : (Int.emod (-1 : Int) aFxModVal).toNat = 2305843009213693951 := by decide
    have hmk : Int.emod k aFxModVal = k := Int.emod_eq_of_lt hk0 (by unfold aFxModVal; omega)
    rw [hm1, hmk]
    have hpow : (2305843009213693951 : Nat) = 2 ^ 61 - 1 := by decide
    rw [hpow, Nat.and_comm, Nat.and_two_pow_sub_one_eq_mod]
    have hlt : k.toNat < 2 ^ 61 := by omega
    rw [Nat.mod_eq_of_lt hlt, Int.ofNat_eq_natCast, Int.toNat_of_nonneg hk0,
        fxWrap_of_nonneg k hk0 (by unfold aFxHalf; omega)]
    rfl

private def crc32BasisNat (x : Nat) : Nat :=
  let m0 := if x &&& 1 = 1 then 79764919 else 0
  let m1 := if (x >>> 1) &&& 1 = 1 then 159529838 else 0
  let m2 := if (x >>> 2) &&& 1 = 1 then 319059676 else 0
  let m3 := if (x >>> 3) &&& 1 = 1 then 638119352 else 0
  let m4 := if (x >>> 4) &&& 1 = 1 then 1276238704 else 0
  let m5 := if (x >>> 5) &&& 1 = 1 then 2552477408 else 0
  let m6 := if (x >>> 6) &&& 1 = 1 then 881225847 else 0
  let m7 := if (x >>> 7) = 1 then 1762451694 else 0
  ((m0 ^^^ m1) ^^^ (m2 ^^^ m3)) ^^^ ((m4 ^^^ m5) ^^^ (m6 ^^^ m7))

private theorem crc32BasisNat_eq_ref_16 (hi lo : Fin 16) :
    Int.ofNat (crc32BasisNat (hi.val * 16 + lo.val)) = crc32ByteBasisRef (hi.val * 16 + lo.val) := by
  revert hi lo; decide

private theorem aFxXorInt_u32 (a b : Nat) (ha : a < 4294967296) (hb : b < 4294967296) :
    aFxXorInt (Int.ofNat a) (Int.ofNat b) = Int.ofNat (a ^^^ b) := by
  simp only [Int.ofNat_eq_natCast]
  unfold aFxXorInt
  have hma : Int.emod (a : Int) aFxModVal = (a : Int) :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  have hmb : Int.emod (b : Int) aFxModVal = (b : Int) :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  rw [hma, hmb, Int.toNat_natCast, Int.toNat_natCast, Int.ofNat_eq_natCast]
  have hlt : a ^^^ b < 4294967296 := Nat.xor_lt_two_pow (n := 32) ha hb
  rw [fxWrap_of_nonneg _ (by omega) (by unfold aFxHalf; omega)]

private theorem aFxAndInt_1_nat (x : Nat) (hx : x < 256) :
    aFxAndInt (Int.ofNat x) (Int.ofNat 1) = Int.ofNat (x &&& 1) := by
  simp only [Int.ofNat_eq_natCast]
  unfold aFxAndInt
  have hmx : Int.emod (x : Int) aFxModVal = (x : Int) :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  have hm1 : (Int.emod ((1 : Nat) : Int) aFxModVal).toNat = 1 := by decide
  rw [hmx, hm1, Int.toNat_natCast, Int.ofNat_eq_natCast]
  have hlt : x &&& 1 < 2 := Nat.and_lt_two_pow x (n := 1) (by decide)
  rw [fxWrap_of_nonneg _ (by omega) (by unfold aFxHalf; omega)]

private theorem aFxShrInt_nat (x s : Nat) (hx : x < 256) (hs : s < 8) :
    aFxShrInt (Int.ofNat x) (Int.ofNat s) = Int.ofNat (x >>> s) := by
  simp only [Int.ofNat_eq_natCast]
  unfold aFxShrInt
  have hws : aFxWrap (s : Int) = (s : Int) :=
    fxWrap_of_nonneg _ (by omega) (by unfold aFxHalf; omega)
  have hms : (Int.emod (s : Int) 64).toNat = s := by
    have h : Int.emod (s : Int) 64 = (s : Int) := Int.emod_eq_of_lt (by omega) (by omega)
    rw [h]; exact Int.toNat_natCast s
  have hwx : aFxWrap (x : Int) = (x : Int) :=
    fxWrap_of_nonneg _ (by omega) (by unfold aFxHalf; omega)
  rw [hws, hms, hwx]
  dsimp only
  have hpow : (2 : Int) ^ s = ((2 ^ s : Nat) : Int) := by simp
  have h2s : (0 : Int) ≤ ((2 ^ s : Nat) : Int) := Int.natCast_nonneg _
  rw [hpow, Int.fdiv_eq_ediv_of_nonneg (x : Int) h2s,
      show ((x : Int) / ((2 ^ s : Nat) : Int)) = ((x / 2 ^ s : Nat) : Int) from rfl,
      ← Nat.shiftRight_eq_div_pow]
  have hlt : x >>> s < 256 := by rw [Nat.shiftRight_eq_div_pow]; exact Nat.lt_of_le_of_lt (Nat.div_le_self _ _) hx
  exact fxWrap_of_nonneg _ (Int.natCast_nonneg _) (by unfold aFxHalf; omega)

private theorem crc32Basis_eq_ref_nat (x : Nat) (hx : x < 256) :
    crc32BasisExtracted (Int.ofNat x) = crc32ByteBasisRef x := by
  have hbit : ∀ b : Nat, b < 2 → (Int.ofNat b = 0 ∨ Int.ofNat b = 1) := by
    intro b hb
    cases b with
    | zero => exact Or.inl rfl
    | succ b' =>
      cases b' with
      | zero => exact Or.inr rfl
      | succ _ => omega
  have hnat : crc32BasisExtracted (Int.ofNat x) = Int.ofNat (crc32BasisNat x) := by
    unfold crc32BasisExtracted crc32BasisNat
    dsimp only
    have hs1 := aFxShrInt_nat x 1 hx (by omega)
    have hs2 := aFxShrInt_nat x 2 hx (by omega)
    have hs3 := aFxShrInt_nat x 3 hx (by omega)
    have hs4 := aFxShrInt_nat x 4 hx (by omega)
    have hs5 := aFxShrInt_nat x 5 hx (by omega)
    have hs6 := aFxShrInt_nat x 6 hx (by omega)
    have hs7 := aFxShrInt_nat x 7 hx (by omega)
    have hlt_s : ∀ s : Nat, x >>> s < 256 := fun s => by
      rw [Nat.shiftRight_eq_div_pow]; exact Nat.lt_of_le_of_lt (Nat.div_le_self _ _) hx
    have h7_lt : x >>> 7 < 2 := by rw [Nat.shiftRight_eq_div_pow]; omega
    rw [show (1 : Int) = Int.ofNat 1 from rfl, show (2 : Int) = Int.ofNat 2 from rfl,
        show (3 : Int) = Int.ofNat 3 from rfl, show (4 : Int) = Int.ofNat 4 from rfl,
        show (5 : Int) = Int.ofNat 5 from rfl, show (6 : Int) = Int.ofNat 6 from rfl,
        show (7 : Int) = Int.ofNat 7 from rfl,
        hs1, hs2, hs3, hs4, hs5, hs6, hs7,
        aFxAndInt_1_nat x hx,
        aFxAndInt_1_nat _ (hlt_s 1), aFxAndInt_1_nat _ (hlt_s 2), aFxAndInt_1_nat _ (hlt_s 3),
        aFxAndInt_1_nat _ (hlt_s 4), aFxAndInt_1_nat _ (hlt_s 5), aFxAndInt_1_nat _ (hlt_s 6)]
    have ha_lt : ∀ n : Nat, n &&& 1 < 2 := fun n => Nat.and_lt_two_pow n (n := 1) (by decide)
    rw [aFxAndInt_sub0_bit _ 79764919 (hbit _ (ha_lt _)) (by omega) (by omega),
        aFxAndInt_sub0_bit _ 159529838 (hbit _ (ha_lt _)) (by omega) (by omega),
        aFxAndInt_sub0_bit _ 319059676 (hbit _ (ha_lt _)) (by omega) (by omega),
        aFxAndInt_sub0_bit _ 638119352 (hbit _ (ha_lt _)) (by omega) (by omega),
        aFxAndInt_sub0_bit _ 1276238704 (hbit _ (ha_lt _)) (by omega) (by omega),
        aFxAndInt_sub0_bit _ 2552477408 (hbit _ (ha_lt _)) (by omega) (by omega),
        aFxAndInt_sub0_bit _ 881225847 (hbit _ (ha_lt _)) (by omega) (by omega),
        aFxAndInt_sub0_bit _ 1762451694 (hbit _ h7_lt) (by omega) (by omega)]
    have hite : ∀ (n m : Nat), (if Int.ofNat n = 1 then Int.ofNat m else 0) =
        Int.ofNat (if n = 1 then m else 0) := by
      intro n m
      by_cases h : n = 1
      · subst h; rfl
      · have hne : ¬ (Int.ofNat n = 1) := by rw [Int.ofNat_eq_natCast]; omega
        simp only [h, hne, ↓reduceIte]; rfl
    rw [show (79764919 : Int) = Int.ofNat 79764919 from rfl,
        show (159529838 : Int) = Int.ofNat 159529838 from rfl,
        show (319059676 : Int) = Int.ofNat 319059676 from rfl,
        show (638119352 : Int) = Int.ofNat 638119352 from rfl,
        show (1276238704 : Int) = Int.ofNat 1276238704 from rfl,
        show (2552477408 : Int) = Int.ofNat 2552477408 from rfl,
        show (881225847 : Int) = Int.ofNat 881225847 from rfl,
        show (1762451694 : Int) = Int.ofNat 1762451694 from rfl,
        hite, hite, hite, hite, hite, hite, hite, hite]
    have hxor_lt : ∀ a b : Nat, a < 4294967296 → b < 4294967296 → a ^^^ b < 4294967296 :=
      fun a b ha hb => Nat.xor_lt_two_pow (n := 32) ha hb
    rw [aFxXorInt_u32 _ _ (by split <;> omega) (by split <;> omega),
        aFxXorInt_u32 _ _ (by split <;> omega) (by split <;> omega),
        aFxXorInt_u32 _ _ (hxor_lt _ _ (by split <;> omega) (by split <;> omega))
                          (hxor_lt _ _ (by split <;> omega) (by split <;> omega)),
        aFxXorInt_u32 _ _ (by split <;> omega) (by split <;> omega),
        aFxXorInt_u32 _ _ (by split <;> omega) (by split <;> omega),
        aFxXorInt_u32 _ _ (hxor_lt _ _ (by split <;> omega) (by split <;> omega))
                          (hxor_lt _ _ (by split <;> omega) (by split <;> omega)),
        aFxXorInt_u32 _ _ (hxor_lt _ _ (hxor_lt _ _ (by split <;> omega) (by split <;> omega))
                                       (hxor_lt _ _ (by split <;> omega) (by split <;> omega)))
                          (hxor_lt _ _ (hxor_lt _ _ (by split <;> omega) (by split <;> omega))
                                       (hxor_lt _ _ (by split <;> omega) (by split <;> omega)))]
  rw [hnat]
  have h := crc32BasisNat_eq_ref_16 ⟨x / 16, by omega⟩ ⟨x % 16, by omega⟩
  simpa [show x / 16 * 16 + x % 16 = x by omega] using h

private theorem crc32_range_loop_congr (buf1 buf2 : List Int) (i end_v c rem : Int) (hrem : rem ≥ 0)
    (heq : ∀ k : Int, i ≤ k → k < end_v →
      ogg_checked_get_u8_typed buf1 k = ogg_checked_get_u8_typed buf2 k) :
    ogg_checked_crc32_range_loop_typed buf1 i end_v c rem hrem =
      ogg_checked_crc32_range_loop_typed buf2 i end_v c rem hrem := by
  fun_induction ogg_checked_crc32_range_loop_typed buf1 i end_v c rem hrem generalizing buf2
  · rename_i hge
    rw [ogg_checked_crc32_range_loop_typed]
    simp only [hge, ↓reduceDIte]
  · rename_i hge hle
    rw [ogg_checked_crc32_range_loop_typed]
    simp only [hge, hle, ↓reduceDIte]
  · rename_i i' c' rem' hrem' hge hle ih
    have hrhs : ogg_checked_crc32_range_loop_typed buf2 i' end_v c' rem' hrem' =
        ogg_checked_crc32_range_loop_typed buf2 (i' + 1) end_v
          (ogg_checked_ogg_crc32_step_typed c' (ogg_checked_get_u8_typed buf2 i'))
          (rem' - 1) (by omega) := by
      rw [ogg_checked_crc32_range_loop_typed]
      simp only [hge, hle, ↓reduceDIte]
    rw [hrhs, ← heq i' (by omega) (by omega)]
    exact ih buf2 (fun k hk1 hk2 => heq k (by omega) hk2)

private theorem sparseBuf_exists (n : Nat) (f : Nat → Int) :
    ∃ xs : List Int, xs.length = n ∧ ∀ k : Nat, k < n → xs[k]? = some (f k) :=
  ⟨List.ofFn (fun i : Fin n => f i.val), by simp, fun k hk => by simp [hk]⟩

private noncomputable def sparseBuf (n : Nat) (f : Nat → Int) : List Int :=
  Classical.choose (sparseBuf_exists n f)

private theorem sparseBuf_len (n : Nat) (f : Nat → Int) :
    aU8VecLenTyped (sparseBuf n f) = (n : Int) := by
  unfold aU8VecLenTyped sparseBuf
  rw [(Classical.choose_spec (sparseBuf_exists n f)).1]; rfl

private theorem sparseBuf_get (n : Nat) (f : Nat → Int) (j : Int)
    (hj0 : 0 ≤ j) (hj1 : j < (n : Int)) (hf0 : 0 ≤ f j.toNat) (hf1 : f j.toNat < 256) :
    ogg_checked_get_u8_typed (sparseBuf n f) j = f j.toNat := by
  unfold ogg_checked_get_u8_typed sparseBuf aU8VecLenTyped aU8VecRefTyped aU8Wrap
  have hspec := Classical.choose_spec (sparseBuf_exists n f)
  rw [hspec.1]
  have hcond : ((decide (j ≥ 0)) && (decide (j < Int.ofNat n))) = true := by
    rw [Int.ofNat_eq_natCast]
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hcond, ↓reduceDIte, show ¬ (j < 0) by omega, ↓reduceIte,
             hspec.2 j.toNat (by omega), Option.getD_some]
  omega

/-! ## Section 2: Universal Theorems (1..19) -/

/-- 1. Flag constants (`1, 2, 4, 8`), `MAX_FIXNUM = 2^60 - 1`, `ogg-flags-valid?` iff
    `0 <= flags <= 15`, and exact `flag-set?` decoding across all 16 flag masks `0..15`. -/
theorem ogg_flags_and_constants_universal (flags : Int) :
    ogg_checked_ogg_flag_allow_trailing_typed = 1 ∧
    ogg_checked_ogg_flag_require_eos_typed = 2 ∧
    ogg_checked_ogg_flag_single_stream_typed = 4 ∧
    ogg_checked_ogg_flag_forbid_continued_typed = 8 ∧
    ogg_checked_max_fixnum_typed = 1152921504606846975 ∧
    (ogg_checked_ogg_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 15) ∧
    (∀ f : Fin 16,
      ogg_checked_flag_set_p_typed (Int.ofNat f.val) 1 = decide (f.val % 2 = 1) ∧
      ogg_checked_flag_set_p_typed (Int.ofNat f.val) 2 = decide ((f.val / 2) % 2 = 1) ∧
      ogg_checked_flag_set_p_typed (Int.ofNat f.val) 4 = decide ((f.val / 4) % 2 = 1) ∧
      ogg_checked_flag_set_p_typed (Int.ofNat f.val) 8 = decide ((f.val / 8) % 2 = 1)) := by
  refine ⟨rfl, rfl, rfl, rfl, rfl, ?_, ?_⟩
  · unfold ogg_checked_ogg_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
  · intro f; revert f; decide

/-- 2. `ogg-has-magic?` holds iff `[off, off + len)` is a valid span with `len >= 27`
    and bytes `off..off+3` equal `"OggS"` (`79, 103, 103, 83`). -/
theorem ogg_has_magic_iff_universal (buf : List Int) (off len : Int) :
    ogg_checked_ogg_has_magic_p_typed buf off len = true ↔
      0 ≤ off ∧ 27 ≤ len ∧ off + len ≤ aU8VecLenTyped buf ∧
      ogg_checked_get_u8_typed buf off = 79 ∧
      ogg_checked_get_u8_typed buf (off + 1) = 103 ∧
      ogg_checked_get_u8_typed buf (off + 2) = 103 ∧
      ogg_checked_get_u8_typed buf (off + 3) = 83 := by
  have hn := u8Len_nonneg buf
  unfold ogg_checked_ogg_has_magic_p_typed ogg_checked_oggs_prefix_at_p_typed
  constructor
  · intro h
    split at h
    · cases h
    · rename_i hok
      simp only [Bool.or_eq_true, Bool.not_eq_true', Bool.not_eq_false, decide_eq_true_eq,
                 not_or, Bool.not_eq_false'] at hok
      have hs := (check_span_iff (aU8VecLenTyped buf) off len).mp hok.1
      split at h
      · split at h
        · rename_i h79
          split at h
          · rename_i h103a
            split at h
            · rename_i h103b
              simp only [decide_eq_true_eq] at h
              exact ⟨hs.2.1, by omega, by omega, h79, h103a, h103b, h⟩
            · cases h
          · cases h
        · cases h
      · cases h
  · rintro ⟨hoff, hlen, hbound, h0, h1, h2, h3⟩
    have hsp : ogg_checked_check_span_typed (aU8VecLenTyped buf) off len = true :=
      (check_span_iff _ _ _).mpr ⟨hn, hoff, by omega, by omega, by omega⟩
    simp only [hsp, Bool.not_true, show ¬ (len < 27) by omega, decide_false, Bool.or_self,
               Bool.false_eq_true, ↓reduceDIte, show (off + len - off) ≥ 4 by omega,
               h0, h1, h2, h3, decide_true]

/-- 3. `ogg-crc32-step` matches the exact 8-bit MSB-first GF(2) basis for polynomial
    `0x04C11DB7`; `ogg-crc32-page` returns `-1` on bad span or `page-len < 27`, and is
    invariant to any bytes stored in checksum positions `pos + 22 .. pos + 25`. -/
theorem ogg_crc32_step_and_zeroed_checksum_universal (buf1 buf2 : List Int)
    (pos page_len c b : Int) :
    (let c32 := aFxAndInt c 4294967295
     let x := aFxAndInt (aFxXorInt (aFxShrInt c32 24) b) 255
     ogg_checked_ogg_crc32_step_typed c b =
       aFxXorInt (aFxMulInt (aFxAndInt c32 16777215) 256) (crc32ByteBasisRef x.toNat)) ∧
    ((¬ (0 ≤ pos ∧ 27 ≤ page_len ∧ pos + page_len ≤ aU8VecLenTyped buf1)) →
      ogg_checked_ogg_crc32_page_typed buf1 pos page_len = -1) ∧
    (0 ≤ pos → 27 ≤ page_len → pos + page_len ≤ aU8VecLenTyped buf1 →
      pos + page_len ≤ aU8VecLenTyped buf2 →
      (∀ k : Int, pos ≤ k → k < pos + page_len → (k < pos + 22 ∨ pos + 26 ≤ k) →
        ogg_checked_get_u8_typed buf1 k = ogg_checked_get_u8_typed buf2 k) →
      ogg_checked_ogg_crc32_page_typed buf1 pos page_len =
        ogg_checked_ogg_crc32_page_typed buf2 pos page_len) := by
  refine ⟨?_, ?_, ?_⟩
  · dsimp only
    let c32 := aFxAndInt c 4294967295
    let x := aFxAndInt (aFxXorInt (aFxShrInt c32 24) b) 255
    have hx := aFxAndInt_255_bounds (aFxXorInt (aFxShrInt c32 24) b)
    have hxeq : x = Int.ofNat x.toNat := (Int.toNat_of_nonneg hx.1).symm
    have hbasis : crc32BasisExtracted x = crc32ByteBasisRef x.toNat := by
      rw [hxeq]; exact crc32Basis_eq_ref_nat x.toNat (by omega)
    unfold ogg_checked_ogg_crc32_step_typed
    change aFxXorInt (aFxMulInt (aFxAndInt c32 16777215) 256) (crc32BasisExtracted x) = _
    rw [hbasis]
  · intro hbad
    unfold ogg_checked_ogg_crc32_page_typed
    have hn := u8Len_nonneg buf1
    have hor : ((!(ogg_checked_check_span_typed (aU8VecLenTyped buf1) pos page_len)) ||
                (decide (page_len < 27))) = true := by
      by_cases hlt : page_len < 27
      · simp only [hlt, decide_true, Bool.or_true]
      · have hns : ogg_checked_check_span_typed (aU8VecLenTyped buf1) pos page_len = false := by
          cases hsp : ogg_checked_check_span_typed (aU8VecLenTyped buf1) pos page_len
          · rfl
          · exfalso
            have hs := (check_span_iff _ _ _).mp hsp
            exact hbad ⟨hs.2.1, by omega, by omega⟩
        simp only [hns, Bool.not_false, Bool.true_or]
    simp only [hor, ↓reduceDIte]
  · intro hp hpl hb1 hb2 heq
    have hn1 := u8Len_nonneg buf1
    have hn2 := u8Len_nonneg buf2
    have hsp1 : ogg_checked_check_span_typed (aU8VecLenTyped buf1) pos page_len = true :=
      (check_span_iff _ _ _).mpr ⟨hn1, hp, by omega, by omega, by omega⟩
    have hsp2 : ogg_checked_check_span_typed (aU8VecLenTyped buf2) pos page_len = true :=
      (check_span_iff _ _ _).mpr ⟨hn2, hp, by omega, by omega, by omega⟩
    unfold ogg_checked_ogg_crc32_page_typed
    simp only [hsp1, hsp2, Bool.not_true, show ¬ (page_len < 27) by omega,
               decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
    have hc1 : ogg_checked_crc32_range_loop_typed buf1 pos (pos + 22) 0 22 =
               ogg_checked_crc32_range_loop_typed buf2 pos (pos + 22) 0 22 :=
      crc32_range_loop_congr buf1 buf2 pos (pos + 22) 0 22 (by omega)
        (fun k hk1 hk2 => heq k hk1 (by omega) (Or.inl hk2))
    rw [hc1]
    exact crc32_range_loop_congr buf1 buf2 (pos + 26) (pos + page_len) _ (page_len - 26) (by omega)
      (fun k hk1 hk2 => heq k (by omega) hk2 (Or.inr hk1))

/-- 4. `ogg-meta-new`, `ogg-meta-rc`, `clear-short-meta`, and undersized-`meta` handling in
    `ogg-validate-into`: every slot of `< 10`-slot `meta` is cleared to `-1` while preserving
    length, and `ogg-meta-rc` returns `-1` for `< 10` slots or `meta[0]` otherwise. -/
theorem ogg_meta_new_rc_and_clear_short_universal (buf mt : List Int)
    (off len flags max_pages max_bytes : Int) :
    (aI64VecLenTyped ogg_checked_ogg_meta_new_typed = 10 ∧
      ogg_checked_ogg_meta_rc_typed ogg_checked_ogg_meta_new_typed = -1 ∧
      ∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped ogg_checked_ogg_meta_new_typed j = -1) ∧
    (ogg_checked_ogg_meta_rc_typed mt =
      if aI64VecLenTyped mt < 10 then -1 else aI64VecRefTyped mt 0) ∧
    (aI64VecLenTyped (ogg_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt ∧
      ∀ j : Int, 0 ≤ j → j < aI64VecLenTyped mt →
        aI64VecRefTyped (ogg_checked_clear_short_meta_typed mt) j = -1) ∧
    (aI64VecLenTyped mt < 10 →
      let out := ogg_checked_ogg_validate_into_typed buf off len flags max_pages max_bytes mt
      aI64VecLenTyped out = aI64VecLenTyped mt ∧
      ogg_checked_ogg_meta_rc_typed out = -1 ∧
      ∀ j : Int, 0 ≤ j → j < aI64VecLenTyped mt → aI64VecRefTyped out j = -1) := by
  refine ⟨⟨by decide, by decide, ?_⟩, ?_, ⟨clear_short_meta_len mt, fun j h0 h1 => clear_short_meta_ref mt j h0 h1⟩, ?_⟩
  · intro j h0 h1
    have hc : j = 0 ∨ j = 1 ∨ j = 2 ∨ j = 3 ∨ j = 4 ∨ j = 5 ∨ j = 6 ∨ j = 7 ∨ j = 8 ∨ j = 9 := by omega
    rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  · by_cases hlt : aI64VecLenTyped mt < 10
    · unfold ogg_checked_ogg_meta_rc_typed
      simp only [hlt, ↓reduceDIte, ↓reduceIte]
    · simp only [hlt, ↓reduceIte]
      exact meta_rc_in_bounds mt (by omega)
  · intro hshort
    unfold ogg_checked_ogg_validate_into_typed
    simp only [hshort, ↓reduceDIte]
    refine ⟨clear_short_meta_len mt, ?_, fun j h0 h1 => clear_short_meta_ref mt j h0 h1⟩
    unfold ogg_checked_ogg_meta_rc_typed
    rw [clear_short_meta_len]
    simp only [hshort, ↓reduceDIte]

/-- 5. `meta-write` and `meta-fail` preserve length and overwrite all 10 slots `0..9`
    (with `meta-fail` writing `err` into slot `0` and clearing slots `1..9` to `-1`). -/
theorem ogg_meta_fail_and_write_slots_universal (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 err : Int) :
    (let w := ogg_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9
     aI64VecLenTyped w = aI64VecLenTyped mt ∧
     ogg_checked_ogg_meta_rc_typed w = s0 ∧
     aI64VecRefTyped w 0 = s0 ∧ aI64VecRefTyped w 1 = s1 ∧
     aI64VecRefTyped w 2 = s2 ∧ aI64VecRefTyped w 3 = s3 ∧
     aI64VecRefTyped w 4 = s4 ∧ aI64VecRefTyped w 5 = s5 ∧
     aI64VecRefTyped w 6 = s6 ∧ aI64VecRefTyped w 7 = s7 ∧
     aI64VecRefTyped w 8 = s8 ∧ aI64VecRefTyped w 9 = s9) ∧
    (let f := ogg_checked_meta_fail_typed mt err
     aI64VecLenTyped f = aI64VecLenTyped mt ∧
     ogg_checked_ogg_meta_rc_typed f = err ∧
     aI64VecRefTyped f 0 = err ∧
     ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped f j = -1) := by
  refine ⟨⟨meta_write_len mt _ _ _ _ _ _ _ _ _ _, meta_write_rc mt hm _ _ _ _ _ _ _ _ _ _,
           ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩,
          ⟨meta_fail_len mt err, meta_fail_rc_typed mt err hm,
           meta_write_ref mt hm err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) 0 (by omega) (by omega),
           fun j h1 h10 => meta_fail_ref_tail mt err hm j h1 h10⟩⟩
  all_goals exact meta_write_ref mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 _ (by omega) (by omega)

/-- 6. `ogg-validate-into` returns `meta-fail meta -1` (and `ogg-validate = -1`,
    `ogg-valid? = false`) whenever `len(meta) >= 10` and any of: invalid span `[off, off+len)`,
    invalid `flags` (`< 0` or `> 15`), `max-pages` outside `1..65536`, or `max-bytes` outside
    `1..MAX_FIXNUM`. -/
theorem ogg_validate_bad_args_rc_minus1_universal (buf mt : List Int)
    (off len flags max_pages max_bytes : Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (hbad : off < 0 ∨ len < 0 ∨ off + len > aU8VecLenTyped buf ∨
            flags < 0 ∨ flags > 15 ∨
            max_pages < 1 ∨ max_pages > 65536 ∨
            max_bytes < 1 ∨ max_bytes > 1152921504606846975) :
    ogg_checked_ogg_validate_into_typed buf off len flags max_pages max_bytes mt =
      ogg_checked_meta_fail_typed mt (-1) ∧
    ogg_checked_ogg_validate_typed buf off len flags max_pages max_bytes = -1 ∧
    ogg_checked_ogg_valid_p_typed buf off len flags max_pages max_bytes = false := by
  have hcond :
      (if _h : (!(ogg_checked_check_span_typed (aU8VecLenTyped buf) off len)) then true
       else if _h : (!(ogg_checked_ogg_flags_valid_p_typed flags)) then true
       else if _h : max_pages < 1 then true
       else if _h : max_pages > 65536 then true
       else if _h : max_bytes < 1 then true
       else decide (max_bytes > ogg_checked_max_fixnum_typed)) = true := by
    have hn := u8Len_nonneg buf
    by_cases hs : ogg_checked_check_span_typed (aU8VecLenTyped buf) off len = true
    · have hsp := (check_span_iff _ _ _).mp hs
      by_cases hf : ogg_checked_ogg_flags_valid_p_typed flags = true
      · have hfv : 0 ≤ flags ∧ flags ≤ 15 := (ogg_flags_and_constants_universal flags).2.2.2.2.2.1.mp hf
        simp only [hs, hf, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
                   ogg_checked_max_fixnum_typed]
        by_cases h1 : max_pages < 1
        · simp [h1]
        · by_cases h2 : max_pages > 65536
          · simp [h1, h2]
          · by_cases h3 : max_bytes < 1
            · simp only [h1, h2, h3, ↓reduceDIte]
            · simp only [h1, h2, h3, ↓reduceDIte,
                         show max_bytes > 1152921504606846975 by omega, decide_true]
      · simp only [hs, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
                   show (!ogg_checked_ogg_flags_valid_p_typed flags) = true by
                     cases h : ogg_checked_ogg_flags_valid_p_typed flags
                     · rfl
                     · exact absurd h hf]
    · simp only [show (!ogg_checked_check_span_typed (aU8VecLenTyped buf) off len) = true by
                   cases h : ogg_checked_check_span_typed (aU8VecLenTyped buf) off len
                   · rfl
                   · exact absurd h hs, ↓reduceDIte]
  have hinto : ∀ m : List Int, 10 ≤ aI64VecLenTyped m →
      ogg_checked_ogg_validate_into_typed buf off len flags max_pages max_bytes m =
        ogg_checked_meta_fail_typed m (-1) := by
    intro m hm'
    unfold ogg_checked_ogg_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped m < 10) by omega, ↓reduceDIte, hcond]
  have hval : ogg_checked_ogg_validate_typed buf off len flags max_pages max_bytes = -1 := by
    unfold ogg_checked_ogg_validate_typed
    rw [hinto ogg_checked_ogg_meta_new_typed (by decide)]
    exact meta_fail_rc_typed _ (-1) (by decide)
  refine ⟨hinto mt hm, hval, ?_⟩
  unfold ogg_checked_ogg_valid_p_typed
  rw [hval]; decide

/-- 7. `validate-one-page` header prefix guards:
    `-2` on `end - p < 27` or missing `"OggS"`,
    `-3` on `stream_structure_version != 0`,
    `-4` on reserved `header_type_flag` bits `3..7` (`(htype & 248) != 0`). -/
theorem ogg_validate_one_page_magic_version_htype_universal (buf : List Int)
    (p end_v flags max_pages max_bytes pages total_bytes
     first_serial st_bits p_ghi p_glo : Int) :
    ((end_v - p < 27 ∨ ogg_checked_oggs_prefix_at_p_typed buf p end_v = false) →
      ogg_checked_validate_one_page_typed buf p end_v flags max_pages max_bytes pages total_bytes
        first_serial st_bits p_ghi p_glo = -2) ∧
    (27 ≤ end_v - p → ogg_checked_oggs_prefix_at_p_typed buf p end_v = true →
      ogg_checked_get_u8_typed buf (p + 4) ≠ 0 →
      ogg_checked_validate_one_page_typed buf p end_v flags max_pages max_bytes pages total_bytes
        first_serial st_bits p_ghi p_glo = -3) ∧
    (27 ≤ end_v - p → ogg_checked_oggs_prefix_at_p_typed buf p end_v = true →
      ogg_checked_get_u8_typed buf (p + 4) = 0 →
      aFxAndInt (ogg_checked_get_u8_typed buf (p + 5)) 248 ≠ 0 →
      ogg_checked_validate_one_page_typed buf p end_v flags max_pages max_bytes pages total_bytes
        first_serial st_bits p_ghi p_glo = -4) := by
  refine ⟨?_, ?_, ?_⟩
  · intro h
    unfold ogg_checked_validate_one_page_typed
    rcases h with hlt | hno
    · simp only [hlt, ↓reduceDIte]
    · by_cases hlt : end_v - p < 27
      · simp only [hlt, ↓reduceDIte]
      · simp only [hlt, hno, Bool.not_false, ↓reduceDIte]
  · intro hav hmag hver
    unfold ogg_checked_validate_one_page_typed
    simp only [show ¬ (end_v - p < 27) by omega, hmag, Bool.not_true, Bool.false_eq_true,
               hver, decide_false, Bool.not_false, ↓reduceDIte]
  · intro hav hmag hver hht
    unfold ogg_checked_validate_one_page_typed
    simp only [show ¬ (end_v - p < 27) by omega, hmag, Bool.not_true, Bool.false_eq_true,
               hver, decide_true, hht, decide_false, Bool.not_false, ↓reduceDIte]

/-- 8. `validate-one-page` truncation (`-5`) and page/byte cap (`-6`) guards:
    `-5` when segment table `27 + nseg > avail` or full page `27 + nseg + body_len > avail`;
    `-6` when `pages >= max_pages` or `page_len > max_bytes - total_bytes`. -/
theorem ogg_validate_one_page_trunc_and_caps_universal (buf : List Int)
    (p end_v flags max_pages max_bytes pages total_bytes
     first_serial st_bits p_ghi p_glo : Int)
    (hav : 27 ≤ end_v - p)
    (hmag : ogg_checked_oggs_prefix_at_p_typed buf p end_v = true)
    (hver : ogg_checked_get_u8_typed buf (p + 4) = 0)
    (hht : aFxAndInt (ogg_checked_get_u8_typed buf (p + 5)) 248 = 0) :
    let nseg := ogg_checked_get_u8_typed buf (p + 26)
    let linfo := ogg_checked_scan_lacing_loop_typed buf (p + 27) nseg 0 0 0
      (by have := get_u8_bounds buf (p + 26); omega)
    let page_len := 27 + nseg + aFxShrInt linfo 9
    ((27 + nseg > end_v - p ∨ page_len > end_v - p) →
      ogg_checked_validate_one_page_typed buf p end_v flags max_pages max_bytes pages total_bytes
        first_serial st_bits p_ghi p_glo = -5) ∧
    (27 + nseg ≤ end_v - p → page_len ≤ end_v - p →
      (pages ≥ max_pages ∨ page_len > max_bytes - total_bytes) →
      ogg_checked_validate_one_page_typed buf p end_v flags max_pages max_bytes pages total_bytes
        first_serial st_bits p_ghi p_glo = -6) := by
  have hnseg0 : 0 ≤ ogg_checked_get_u8_typed buf (p + 26) := (get_u8_bounds buf (p + 26)).1
  dsimp only
  refine ⟨?_, ?_⟩
  · intro htrunc
    unfold ogg_checked_validate_one_page_typed
    simp only [show ¬ (end_v - p < 27) by omega, hmag, Bool.not_true, Bool.false_eq_true,
               hver, hht, decide_true, ↓reduceDIte]
    rcases htrunc with h1 | h2
    · simp only [show ((decide (ogg_checked_get_u8_typed buf (p + 26) < 0)) ||
                       (decide (27 + ogg_checked_get_u8_typed buf (p + 26) > end_v - p))) = true by
                   simp only [Bool.or_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    · by_cases h1 : 27 + ogg_checked_get_u8_typed buf (p + 26) > end_v - p
      · simp only [show ((decide (ogg_checked_get_u8_typed buf (p + 26) < 0)) ||
                         (decide (27 + ogg_checked_get_u8_typed buf (p + 26) > end_v - p))) = true by
                     simp only [Bool.or_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
      · simp only [show ((decide (ogg_checked_get_u8_typed buf (p + 26) < 0)) ||
                         (decide (27 + ogg_checked_get_u8_typed buf (p + 26) > end_v - p))) = false by
                     simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                   Bool.false_eq_true, ↓reduceDIte]
        simp only [h2, ↓reduceDIte]
  · intro hseg hpl hcap
    unfold ogg_checked_validate_one_page_typed
    simp only [show ¬ (end_v - p < 27) by omega, hmag, Bool.not_true, Bool.false_eq_true,
               hver, hht, decide_true,
               show ((decide (ogg_checked_get_u8_typed buf (p + 26) < 0)) ||
                     (decide (27 + ogg_checked_get_u8_typed buf (p + 26) > end_v - p))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               ↓reduceDIte]
    simp only [show ¬ (27 + ogg_checked_get_u8_typed buf (p + 26) +
                       aFxShrInt (ogg_checked_scan_lacing_loop_typed buf (p + 27)
                         (ogg_checked_get_u8_typed buf (p + 26)) 0 0 0 (by omega)) 9 > end_v - p) by omega,
               ↓reduceDIte]
    rcases hcap with hp | hb
    · simp only [hp, ↓reduceDIte]
    · by_cases hp : pages ≥ max_pages
      · simp only [hp, ↓reduceDIte]
      · simp only [hp, hb, ↓reduceDIte]

/-- 9. `validate-one-page` CRC-32 mismatch (`-7`): when header, segment table, payload bounds,
    and page/byte caps all pass, a mismatch between `ogg-crc32-page` and `get-le32(p+22)`
    returns `-7`. -/
theorem ogg_validate_one_page_crc_mismatch_universal (buf : List Int)
    (p end_v flags max_pages max_bytes pages total_bytes
     first_serial st_bits p_ghi p_glo : Int)
    (hav : 27 ≤ end_v - p)
    (hmag : ogg_checked_oggs_prefix_at_p_typed buf p end_v = true)
    (hver : ogg_checked_get_u8_typed buf (p + 4) = 0)
    (hht : aFxAndInt (ogg_checked_get_u8_typed buf (p + 5)) 248 = 0)
    (hseg : 27 + ogg_checked_get_u8_typed buf (p + 26) ≤ end_v - p)
    (hpl : 27 + ogg_checked_get_u8_typed buf (p + 26) +
           aFxShrInt (ogg_checked_scan_lacing_loop_typed buf (p + 27)
             (ogg_checked_get_u8_typed buf (p + 26)) 0 0 0
             (by have := get_u8_bounds buf (p + 26); omega)) 9 ≤ end_v - p)
    (hmp : pages < max_pages)
    (hmb : 27 + ogg_checked_get_u8_typed buf (p + 26) +
           aFxShrInt (ogg_checked_scan_lacing_loop_typed buf (p + 27)
             (ogg_checked_get_u8_typed buf (p + 26)) 0 0 0
             (by have := get_u8_bounds buf (p + 26); omega)) 9 ≤ max_bytes - total_bytes)
    (hcrc : ogg_checked_ogg_crc32_page_typed buf p
              (27 + ogg_checked_get_u8_typed buf (p + 26) +
               aFxShrInt (ogg_checked_scan_lacing_loop_typed buf (p + 27)
                 (ogg_checked_get_u8_typed buf (p + 26)) 0 0 0
                 (by have := get_u8_bounds buf (p + 26); omega)) 9) ≠
            ogg_checked_get_le32_typed buf (p + 22)) :
    ogg_checked_validate_one_page_typed buf p end_v flags max_pages max_bytes pages total_bytes
      first_serial st_bits p_ghi p_glo = -7 := by
  have hnseg0 : 0 ≤ ogg_checked_get_u8_typed buf (p + 26) := (get_u8_bounds buf (p + 26)).1
  unfold ogg_checked_validate_one_page_typed
  simp only [show ¬ (end_v - p < 27) by omega, hmag, Bool.not_true, Bool.false_eq_true,
             hver, hht, decide_true,
             show ((decide (ogg_checked_get_u8_typed buf (p + 26) < 0)) ||
                   (decide (27 + ogg_checked_get_u8_typed buf (p + 26) > end_v - p))) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             show ¬ (27 + ogg_checked_get_u8_typed buf (p + 26) +
                     aFxShrInt (ogg_checked_scan_lacing_loop_typed buf (p + 27)
                       (ogg_checked_get_u8_typed buf (p + 26)) 0 0 0 (by omega)) 9 > end_v - p) by omega,
             show ¬ (pages ≥ max_pages) by omega,
             show ¬ (27 + ogg_checked_get_u8_typed buf (p + 26) +
                     aFxShrInt (ogg_checked_scan_lacing_loop_typed buf (p + 27)
                       (ogg_checked_get_u8_typed buf (p + 26)) 0 0 0 (by omega)) 9 >
                     max_bytes - total_bytes) by omega,
             hcrc, decide_false, Bool.not_false, ↓reduceDIte]

/-- 10. Signed 64-bit granule `(hi32, lo32)` semantics:
    `granule-unset?` matches `0xFFFFFFFFFFFFFFFF` iff `hi = 4294967295 ∧ lo = 4294967295`,
    `signed-hi32` maps unsigned 32-bit `hi` to signed `[-2^31, 2^31 - 1]`, and
    `granule-lt?` is a strict total order on `(hi, lo)` pairs (irreflexive, asymmetric,
    transitive) matching signed 64-bit integer order `signed_hi32(hi) * 2^32 + lo`. -/
theorem ogg_granule_signed64_sentinel_and_order_universal
    (a_hi a_lo b_hi b_lo c_hi c_lo : Int) :
    (ogg_checked_granule_unset_p_typed a_hi a_lo = true ↔
      a_hi = 4294967295 ∧ a_lo = 4294967295) ∧
    (0 ≤ a_hi → a_hi < 4294967296 →
      -2147483648 ≤ ogg_checked_signed_hi32_typed a_hi ∧
      ogg_checked_signed_hi32_typed a_hi ≤ 2147483647) ∧
    (ogg_checked_granule_lt_p_typed a_hi a_lo a_hi a_lo = false) ∧
    (ogg_checked_granule_lt_p_typed a_hi a_lo b_hi b_lo = true →
      ogg_checked_granule_lt_p_typed b_hi b_lo a_hi a_lo = false) ∧
    (ogg_checked_granule_lt_p_typed a_hi a_lo b_hi b_lo = true →
      ogg_checked_granule_lt_p_typed b_hi b_lo c_hi c_lo = true →
      ogg_checked_granule_lt_p_typed a_hi a_lo c_hi c_lo = true) ∧
    (0 ≤ a_lo → a_lo < 4294967296 → 0 ≤ b_lo → b_lo < 4294967296 →
      (ogg_checked_granule_lt_p_typed a_hi a_lo b_hi b_lo = true ↔
        ogg_checked_signed_hi32_typed a_hi * 4294967296 + a_lo <
          ogg_checked_signed_hi32_typed b_hi * 4294967296 + b_lo)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold ogg_checked_granule_unset_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
  · intro h0 h1
    unfold ogg_checked_signed_hi32_typed
    split <;> omega
  · unfold ogg_checked_granule_lt_p_typed
    simp only [Bool.or_eq_false_iff, Bool.and_eq_false_iff, decide_eq_false_iff_not]
    exact ⟨by omega, Or.inr (by omega)⟩
  · intro h
    unfold ogg_checked_granule_lt_p_typed at h ⊢
    simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq] at h
    simp only [Bool.or_eq_false_iff, Bool.and_eq_false_iff, decide_eq_false_iff_not]
    rcases h with hlt | ⟨heq, hlo⟩
    · exact ⟨by omega, Or.inl (by omega)⟩
    · exact ⟨by omega, Or.inr (by omega)⟩
  · intro h1 h2
    unfold ogg_checked_granule_lt_p_typed at h1 h2 ⊢
    simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq] at h1 h2 ⊢
    omega
  · intro ha0 ha1 hb0 hb1
    unfold ogg_checked_granule_lt_p_typed
    simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
    omega

/-- 11. `check-page-rules` structural `-8` rejections:
    (1) page 0 missing BOS, (2) page 0 with CONTINUED, (3) BOS+CONTINUED together,
    (4) CONTINUED under `FORBID-CONTINUED`, (5) non-first BOS under `SINGLE-STREAM`,
    (6) serial number change under `SINGLE-STREAM`. -/
theorem ogg_check_page_rules_bos_cont_serial_minus8_universal
    (flags pages htype nseg pkts_done last255 serial seqno first_serial st_bits ghi glo p_ghi p_glo : Int) :
    let is_cont := !(decide (aFxAndInt htype 1 = 0))
    let is_bos := !(decide (aFxAndInt htype 2 = 0))
    let single := ogg_checked_flag_set_p_typed flags 4
    let forbid_cont := ogg_checked_flag_set_p_typed flags 8
    (((pages = 0 ∧ is_bos = false) ∨
      (pages = 0 ∧ is_cont = true) ∨
      (is_bos = true ∧ is_cont = true) ∨
      (is_cont = true ∧ forbid_cont = true) ∨
      (pages > 0 ∧ single = true ∧ is_bos = true) ∨
      (pages > 0 ∧ single = true ∧ serial ≠ first_serial)) →
      ogg_checked_check_page_rules_typed flags pages htype nseg pkts_done last255 serial seqno first_serial
        st_bits ghi glo p_ghi p_glo = -8) := by
  dsimp only
  intro h
  unfold ogg_checked_check_page_rules_typed
  dsimp only
  rcases h with ⟨h1, h2⟩ | ⟨h1, h2⟩ | ⟨h1, h2⟩ | ⟨h1, h2⟩ | ⟨h1, h2, h3⟩ | ⟨h1, h2, h3⟩
  · exact dite_eq_left_of_eq_true (eq_true (by rw [decide_eq_true h1, h2]; rfl))
  · by_cases c1 : ((decide (pages = 0)) && !(!(decide (aFxAndInt htype 2 = 0)))) = true
    · exact dite_eq_left_of_eq_true (eq_true c1)
    · rw [dite_eq_right_of_eq_false (eq_false c1)]
      exact dite_eq_left_of_eq_true (eq_true (by rw [decide_eq_true h1, h2]; rfl))
  · by_cases c1 : ((decide (pages = 0)) && !(!(decide (aFxAndInt htype 2 = 0)))) = true
    · exact dite_eq_left_of_eq_true (eq_true c1)
    · rw [dite_eq_right_of_eq_false (eq_false c1)]
      by_cases c2 : ((decide (pages = 0)) && !(decide (aFxAndInt htype 1 = 0))) = true
      · exact dite_eq_left_of_eq_true (eq_true c2)
      · rw [dite_eq_right_of_eq_false (eq_false c2)]
        exact dite_eq_left_of_eq_true (eq_true (by rw [h1, h2]; rfl))
  · by_cases c1 : ((decide (pages = 0)) && !(!(decide (aFxAndInt htype 2 = 0)))) = true
    · exact dite_eq_left_of_eq_true (eq_true c1)
    · rw [dite_eq_right_of_eq_false (eq_false c1)]
      by_cases c2 : ((decide (pages = 0)) && !(decide (aFxAndInt htype 1 = 0))) = true
      · exact dite_eq_left_of_eq_true (eq_true c2)
      · rw [dite_eq_right_of_eq_false (eq_false c2)]
        by_cases c3 : (!(decide (aFxAndInt htype 2 = 0)) && !(decide (aFxAndInt htype 1 = 0))) = true
        · exact dite_eq_left_of_eq_true (eq_true c3)
        · rw [dite_eq_right_of_eq_false (eq_false c3)]
          exact dite_eq_left_of_eq_true (eq_true (by rw [h1, h2]; rfl))
  · by_cases c1 : ((decide (pages = 0)) && !(!(decide (aFxAndInt htype 2 = 0)))) = true
    · exact dite_eq_left_of_eq_true (eq_true c1)
    · rw [dite_eq_right_of_eq_false (eq_false c1)]
      by_cases c2 : ((decide (pages = 0)) && !(decide (aFxAndInt htype 1 = 0))) = true
      · exact dite_eq_left_of_eq_true (eq_true c2)
      · rw [dite_eq_right_of_eq_false (eq_false c2)]
        by_cases c3 : (!(decide (aFxAndInt htype 2 = 0)) && !(decide (aFxAndInt htype 1 = 0))) = true
        · exact dite_eq_left_of_eq_true (eq_true c3)
        · rw [dite_eq_right_of_eq_false (eq_false c3)]
          by_cases c4 : (!(decide (aFxAndInt htype 1 = 0)) && ogg_checked_flag_set_p_typed flags 8) = true
          · exact dite_eq_left_of_eq_true (eq_true c4)
          · rw [dite_eq_right_of_eq_false (eq_false c4)]
            exact dite_eq_left_of_eq_true (eq_true (by rw [decide_eq_true h1, h2, h3]; rfl))
  · by_cases c1 : ((decide (pages = 0)) && !(!(decide (aFxAndInt htype 2 = 0)))) = true
    · exact dite_eq_left_of_eq_true (eq_true c1)
    · rw [dite_eq_right_of_eq_false (eq_false c1)]
      by_cases c2 : ((decide (pages = 0)) && !(decide (aFxAndInt htype 1 = 0))) = true
      · exact dite_eq_left_of_eq_true (eq_true c2)
      · rw [dite_eq_right_of_eq_false (eq_false c2)]
        by_cases c3 : (!(decide (aFxAndInt htype 2 = 0)) && !(decide (aFxAndInt htype 1 = 0))) = true
        · exact dite_eq_left_of_eq_true (eq_true c3)
        · rw [dite_eq_right_of_eq_false (eq_false c3)]
          by_cases c4 : (!(decide (aFxAndInt htype 1 = 0)) && ogg_checked_flag_set_p_typed flags 8) = true
          · exact dite_eq_left_of_eq_true (eq_true c4)
          · rw [dite_eq_right_of_eq_false (eq_false c4)]
            by_cases c5 : (((decide (pages > 0)) && ogg_checked_flag_set_p_typed flags 4) &&
                           !(decide (aFxAndInt htype 2 = 0))) = true
            · exact dite_eq_left_of_eq_true (eq_true c5)
            · rw [dite_eq_right_of_eq_false (eq_false c5)]
              exact dite_eq_left_of_eq_true (eq_true (by rw [decide_eq_true h1, h2, decide_eq_false h3]; rfl))

/-- 12. `check-page-rules` sequence-number, zero-segment, EOS-255, and lacing-continuation `-9`
    rejections: when all `-8` structural rules pass, returns `-9` on:
    (1) `SINGLE-STREAM` with `seqno != pages`,
    (2) zero-segment `CONTINUED` (`nseg = 0 ∧ is_cont`),
    (3) unfinished packet on EOS (`is_eos ∧ last255 = 1`),
    (4) zero-segment EOS with open packet under `SINGLE-STREAM`,
    (5) `SINGLE-STREAM` page `> 0` with `!prev_open ∧ is_cont`,
    (6) `SINGLE-STREAM` page `> 0` with `prev_open ∧ nseg > 0 ∧ !is_cont`,
    (6) `SINGLE-STREAM` page `> 0` with `prev_open ∧ nseg > 0 ∧ !is_cont`. -/
theorem ogg_check_page_rules_seqno_lacing_minus9_universal
    (flags pages htype nseg pkts_done last255 serial seqno first_serial st_bits ghi glo p_ghi p_glo : Int) :
    let is_cont := !(decide (aFxAndInt htype 1 = 0))
    let is_bos := !(decide (aFxAndInt htype 2 = 0))
    let is_eos := !(decide (aFxAndInt htype 4 = 0))
    let single := ogg_checked_flag_set_p_typed flags 4
    let forbid_cont := ogg_checked_flag_set_p_typed flags 8
    let prev_open := !(decide (aFxAndInt st_bits 8 = 0))
    (¬ (pages = 0 ∧ is_bos = false)) →
    (¬ (pages = 0 ∧ is_cont = true)) →
    (¬ (is_bos = true ∧ is_cont = true)) →
    (¬ (is_cont = true ∧ forbid_cont = true)) →
    (¬ (pages > 0 ∧ single = true ∧ is_bos = true)) →
    (¬ (pages > 0 ∧ single = true ∧ serial ≠ first_serial)) →
    ((single = true ∧ seqno ≠ pages) ∨
     (nseg = 0 ∧ is_cont = true) ∨
     (is_eos = true ∧ last255 = 1) ∨
     (is_eos = true ∧ nseg = 0 ∧ pages > 0 ∧ single = true ∧ prev_open = true) ∨
     (pages > 0 ∧ single = true ∧ prev_open = false ∧ is_cont = true) ∨
     (pages > 0 ∧ single = true ∧ prev_open = true ∧ nseg > 0 ∧ is_cont = false)) →
    ogg_checked_check_page_rules_typed flags pages htype nseg pkts_done last255 serial seqno first_serial
      st_bits ghi glo p_ghi p_glo = -9 := by
  dsimp only
  intro h8a h8b h8c h8d h8e h8f h9
  unfold ogg_checked_check_page_rules_typed
  dsimp only
  have hn1 : ((decide (pages = 0)) && !(!(decide (aFxAndInt htype 2 = 0)))) = false := by
    cases hb : !(decide (aFxAndInt htype 2 = 0)) <;>
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not, Bool.not_false, Bool.not_true]
    · exact Or.inl (fun hp => h8a ⟨hp, hb⟩)
    · exact Or.inr trivial
  have hn2 : ((decide (pages = 0)) && !(decide (aFxAndInt htype 1 = 0))) = false := by
    cases hc : !(decide (aFxAndInt htype 1 = 0)) <;>
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]
    · exact Or.inr trivial
    · exact Or.inl (fun hp => h8b ⟨hp, hc⟩)
  have hn3 : (!(decide (aFxAndInt htype 2 = 0)) && !(decide (aFxAndInt htype 1 = 0))) = false := by
    cases hb : !(decide (aFxAndInt htype 2 = 0))
    · rfl
    · cases hc : !(decide (aFxAndInt htype 1 = 0))
      · rfl
      · exact absurd ⟨hb, hc⟩ h8c
  have hn4 : (!(decide (aFxAndInt htype 1 = 0)) && ogg_checked_flag_set_p_typed flags 8) = false := by
    cases hc : !(decide (aFxAndInt htype 1 = 0))
    · rfl
    · cases hf : ogg_checked_flag_set_p_typed flags 8
      · rfl
      · exact absurd ⟨hc, hf⟩ h8d
  have hn5 : (((decide (pages > 0)) && ogg_checked_flag_set_p_typed flags 4) &&
              !(decide (aFxAndInt htype 2 = 0))) = false := by
    cases hs : ogg_checked_flag_set_p_typed flags 4 <;> cases hb : !(decide (aFxAndInt htype 2 = 0)) <;>
      simp only [Bool.and_false, Bool.false_and, Bool.and_true, decide_eq_false_iff_not]
    exact fun hp => h8e ⟨hp, hs, hb⟩
  have hn6 : (((decide (pages > 0)) && ogg_checked_flag_set_p_typed flags 4) &&
              !(decide (serial = first_serial))) = false := by
    cases hs : ogg_checked_flag_set_p_typed flags 4 <;>
      simp only [Bool.and_false, Bool.false_and, Bool.and_true, Bool.and_eq_false_iff,
                 decide_eq_false_iff_not, Bool.not_eq_false', decide_eq_true_eq]
    by_cases hp : pages > 0
    · exact Or.inr (Classical.byContradiction (fun hne => h8f ⟨hp, hs, hne⟩))
    · exact Or.inl hp
  simp only [hn1, hn2, hn3, hn4, hn5, hn6, Bool.false_eq_true, ↓reduceDIte]
  rcases h9 with ⟨h1, h2⟩ | ⟨h1, h2⟩ | ⟨h1, h2⟩ | ⟨h1, h2, h3, h4, h5⟩ |
                 ⟨h1, h2, h3, h4⟩ | ⟨h1, h2, h3, h4, h5⟩
  · exact dite_eq_left_of_eq_true (eq_true (by rw [h1, decide_eq_false h2]; rfl))
  · by_cases c7 : (ogg_checked_flag_set_p_typed flags 4 && !(decide (seqno = pages))) = true
    · exact dite_eq_left_of_eq_true (eq_true c7)
    · rw [dite_eq_right_of_eq_false (eq_false c7)]
      exact dite_eq_left_of_eq_true (eq_true (by rw [decide_eq_true h1, h2]; rfl))
  · by_cases c7 : (ogg_checked_flag_set_p_typed flags 4 && !(decide (seqno = pages))) = true
    · exact dite_eq_left_of_eq_true (eq_true c7)
    · rw [dite_eq_right_of_eq_false (eq_false c7)]
      by_cases c8 : ((decide (nseg = 0)) && !(decide (aFxAndInt htype 1 = 0))) = true
      · exact dite_eq_left_of_eq_true (eq_true c8)
      · rw [dite_eq_right_of_eq_false (eq_false c8)]
        exact dite_eq_left_of_eq_true (eq_true (by rw [h1, decide_eq_true h2]; rfl))
  · by_cases c7 : (ogg_checked_flag_set_p_typed flags 4 && !(decide (seqno = pages))) = true
    · exact dite_eq_left_of_eq_true (eq_true c7)
    · rw [dite_eq_right_of_eq_false (eq_false c7)]
      by_cases c8 : ((decide (nseg = 0)) && !(decide (aFxAndInt htype 1 = 0))) = true
      · exact dite_eq_left_of_eq_true (eq_true c8)
      · rw [dite_eq_right_of_eq_false (eq_false c8)]
        by_cases c9 : (!(decide (aFxAndInt htype 4 = 0)) && (decide (last255 = 1))) = true
        · exact dite_eq_left_of_eq_true (eq_true c9)
        · rw [dite_eq_right_of_eq_false (eq_false c9)]
          exact dite_eq_left_of_eq_true (eq_true (by rw [h1, decide_eq_true h2, decide_eq_true h3, h4, h5]; rfl))
  · by_cases c7 : (ogg_checked_flag_set_p_typed flags 4 && !(decide (seqno = pages))) = true
    · exact dite_eq_left_of_eq_true (eq_true c7)
    · rw [dite_eq_right_of_eq_false (eq_false c7)]
      by_cases c8 : ((decide (nseg = 0)) && !(decide (aFxAndInt htype 1 = 0))) = true
      · exact dite_eq_left_of_eq_true (eq_true c8)
      · rw [dite_eq_right_of_eq_false (eq_false c8)]
        by_cases c9 : (!(decide (aFxAndInt htype 4 = 0)) && (decide (last255 = 1))) = true
        · exact dite_eq_left_of_eq_true (eq_true c9)
        · rw [dite_eq_right_of_eq_false (eq_false c9)]
          by_cases c10 : ((((!(decide (aFxAndInt htype 4 = 0)) && (decide (nseg = 0))) &&
                            (decide (pages > 0))) && ogg_checked_flag_set_p_typed flags 4) &&
                          !(decide (aFxAndInt st_bits 8 = 0))) = true
          · exact dite_eq_left_of_eq_true (eq_true c10)
          · rw [dite_eq_right_of_eq_false (eq_false c10)]
            exact dite_eq_left_of_eq_true (eq_true (by rw [decide_eq_true h1, h2, h3, h4]; rfl))
  · by_cases c7 : (ogg_checked_flag_set_p_typed flags 4 && !(decide (seqno = pages))) = true
    · exact dite_eq_left_of_eq_true (eq_true c7)
    · rw [dite_eq_right_of_eq_false (eq_false c7)]
      by_cases c8 : ((decide (nseg = 0)) && !(decide (aFxAndInt htype 1 = 0))) = true
      · exact dite_eq_left_of_eq_true (eq_true c8)
      · rw [dite_eq_right_of_eq_false (eq_false c8)]
        by_cases c9 : (!(decide (aFxAndInt htype 4 = 0)) && (decide (last255 = 1))) = true
        · exact dite_eq_left_of_eq_true (eq_true c9)
        · rw [dite_eq_right_of_eq_false (eq_false c9)]
          by_cases c10 : ((((!(decide (aFxAndInt htype 4 = 0)) && (decide (nseg = 0))) &&
                            (decide (pages > 0))) && ogg_checked_flag_set_p_typed flags 4) &&
                          !(decide (aFxAndInt st_bits 8 = 0))) = true
          · exact dite_eq_left_of_eq_true (eq_true c10)
          · rw [dite_eq_right_of_eq_false (eq_false c10)]
            by_cases c11 : ((((decide (pages > 0)) && ogg_checked_flag_set_p_typed flags 4) &&
                             !(!(decide (aFxAndInt st_bits 8 = 0)))) && !(decide (aFxAndInt htype 1 = 0))) = true
            · exact dite_eq_left_of_eq_true (eq_true c11)
            · rw [dite_eq_right_of_eq_false (eq_false c11)]
              exact dite_eq_left_of_eq_true (eq_true (by rw [decide_eq_true h1, h2, h3, decide_eq_true h4, h5]; rfl))

/-- 13. `check-page-rules` RFC 3533 §6 packet-less granule / granule regression (`-10`) and
    acceptance (`0`): when all `-8` and `-9` rules pass, returns `-10` iff either
    `nseg > 0 ∧ pkts_done = 0 ∧ !granule-unset?(ghi, glo)` (RFC 3533 §6) or
    `SINGLE-STREAM ∧ has_gran ∧ !granule-unset?(ghi, glo) ∧ granule-lt?(ghi, glo, p_ghi, p_glo)`;
    otherwise `0`. -/
theorem ogg_check_page_rules_granule_minus10_and_ok_universal
    (flags pages htype nseg pkts_done last255 serial seqno first_serial st_bits ghi glo p_ghi p_glo : Int) :
    let is_cont := !(decide (aFxAndInt htype 1 = 0))
    let is_bos := !(decide (aFxAndInt htype 2 = 0))
    let is_eos := !(decide (aFxAndInt htype 4 = 0))
    let single := ogg_checked_flag_set_p_typed flags 4
    let forbid_cont := ogg_checked_flag_set_p_typed flags 8
    let prev_open := !(decide (aFxAndInt st_bits 8 = 0))
    let has_gran := !(decide (aFxAndInt st_bits 16 = 0))
    (¬ (pages = 0 ∧ is_bos = false)) →
    (¬ (pages = 0 ∧ is_cont = true)) →
    (¬ (is_bos = true ∧ is_cont = true)) →
    (¬ (is_cont = true ∧ forbid_cont = true)) →
    (¬ (pages > 0 ∧ single = true ∧ is_bos = true)) →
    (¬ (pages > 0 ∧ single = true ∧ serial ≠ first_serial)) →
    (¬ (single = true ∧ seqno ≠ pages)) →
    (¬ (nseg = 0 ∧ is_cont = true)) →
    (¬ (is_eos = true ∧ last255 = 1)) →
    (¬ (is_eos = true ∧ nseg = 0 ∧ pages > 0 ∧ single = true ∧ prev_open = true)) →
    (¬ (pages > 0 ∧ single = true ∧ prev_open = false ∧ is_cont = true)) →
    (¬ (pages > 0 ∧ single = true ∧ prev_open = true ∧ nseg > 0 ∧ is_cont = false)) →
    ogg_checked_check_page_rules_typed flags pages htype nseg pkts_done last255 serial seqno first_serial
      st_bits ghi glo p_ghi p_glo =
    if (nseg > 0 ∧ pkts_done = 0 ∧ ogg_checked_granule_unset_p_typed ghi glo = false) ∨
       (single = true ∧ has_gran = true ∧
        ogg_checked_granule_unset_p_typed ghi glo = false ∧
        ogg_checked_granule_lt_p_typed ghi glo p_ghi p_glo = true)
    then -10 else 0 := by
  dsimp only
  intro h8a h8b h8c h8d h8e h8f h9a h9z h9e1 h9e2 h9b h9c
  unfold ogg_checked_check_page_rules_typed
  dsimp only
  have h1 : ((decide (pages = 0)) && !(!(decide (aFxAndInt htype 2 = 0)))) = false := by
    cases hb : !(decide (aFxAndInt htype 2 = 0)) <;>
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not, Bool.not_false, Bool.not_true]
    · exact Or.inl (fun hp => h8a ⟨hp, hb⟩)
    · exact Or.inr trivial
  have h2 : ((decide (pages = 0)) && !(decide (aFxAndInt htype 1 = 0))) = false := by
    cases hc : !(decide (aFxAndInt htype 1 = 0)) <;>
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]
    · exact Or.inr trivial
    · exact Or.inl (fun hp => h8b ⟨hp, hc⟩)
  have h3 : (!(decide (aFxAndInt htype 2 = 0)) && !(decide (aFxAndInt htype 1 = 0))) = false := by
    cases hb : !(decide (aFxAndInt htype 2 = 0))
    · rfl
    · cases hc : !(decide (aFxAndInt htype 1 = 0))
      · rfl
      · exact absurd ⟨hb, hc⟩ h8c
  have h4 : (!(decide (aFxAndInt htype 1 = 0)) && ogg_checked_flag_set_p_typed flags 8) = false := by
    cases hc : !(decide (aFxAndInt htype 1 = 0))
    · rfl
    · cases hf : ogg_checked_flag_set_p_typed flags 8
      · rfl
      · exact absurd ⟨hc, hf⟩ h8d
  have h5 : (((decide (pages > 0)) && ogg_checked_flag_set_p_typed flags 4) &&
             !(decide (aFxAndInt htype 2 = 0))) = false := by
    cases hs : ogg_checked_flag_set_p_typed flags 4 <;> cases hb : !(decide (aFxAndInt htype 2 = 0)) <;>
      simp only [Bool.and_false, Bool.false_and, Bool.and_true, decide_eq_false_iff_not]
    exact fun hp => h8e ⟨hp, hs, hb⟩
  have h6 : (((decide (pages > 0)) && ogg_checked_flag_set_p_typed flags 4) &&
             !(decide (serial = first_serial))) = false := by
    cases hs : ogg_checked_flag_set_p_typed flags 4 <;>
      simp only [Bool.and_false, Bool.false_and, Bool.and_true, Bool.and_eq_false_iff,
                 decide_eq_false_iff_not, Bool.not_eq_false', decide_eq_true_eq]
    by_cases hp : pages > 0
    · exact Or.inr (Classical.byContradiction (fun hne => h8f ⟨hp, hs, hne⟩))
    · exact Or.inl hp
  have h7 : (ogg_checked_flag_set_p_typed flags 4 && !(decide (seqno = pages))) = false := by
    cases hs : ogg_checked_flag_set_p_typed flags 4 <;>
      simp only [Bool.false_and, Bool.true_and, Bool.not_eq_false', decide_eq_true_eq]
    exact Classical.byContradiction (fun hne => h9a ⟨hs, hne⟩)
  have h7z : ((decide (nseg = 0)) && !(decide (aFxAndInt htype 1 = 0))) = false := by
    cases hc : !(decide (aFxAndInt htype 1 = 0)) <;>
      simp only [Bool.and_false, Bool.and_true, decide_eq_false_iff_not]
    exact fun hn => h9z ⟨hn, hc⟩
  have h7e1 : (!(decide (aFxAndInt htype 4 = 0)) && (decide (last255 = 1))) = false := by
    cases he : !(decide (aFxAndInt htype 4 = 0)) <;>
      simp only [Bool.false_and, Bool.true_and, decide_eq_false_iff_not]
    exact fun hl => h9e1 ⟨he, hl⟩
  have h7e2 : ((((!(decide (aFxAndInt htype 4 = 0)) && (decide (nseg = 0))) &&
                 (decide (pages > 0))) && ogg_checked_flag_set_p_typed flags 4) &&
               !(decide (aFxAndInt st_bits 8 = 0))) = false := by
    cases he : !(decide (aFxAndInt htype 4 = 0)) <;>
      cases hs : ogg_checked_flag_set_p_typed flags 4 <;>
      cases ho : !(decide (aFxAndInt st_bits 8 = 0)) <;>
      simp only [Bool.and_false, Bool.false_and, Bool.and_true, Bool.true_and,
                 Bool.and_eq_false_iff, decide_eq_false_iff_not]
    by_cases hn : nseg = 0
    · exact Or.inr (fun hp => h9e2 ⟨he, hn, hp, hs, ho⟩)
    · exact Or.inl hn
  have h8 : ((((decide (pages > 0)) && ogg_checked_flag_set_p_typed flags 4) &&
              !(!(decide (aFxAndInt st_bits 8 = 0)))) && !(decide (aFxAndInt htype 1 = 0))) = false := by
    cases hs : ogg_checked_flag_set_p_typed flags 4 <;>
      cases ho : !(decide (aFxAndInt st_bits 8 = 0)) <;>
      cases hc : !(decide (aFxAndInt htype 1 = 0)) <;>
      simp only [Bool.and_false, Bool.false_and, Bool.and_true, Bool.not_true, Bool.not_false,
                 decide_eq_false_iff_not]
    exact fun hp => h9b ⟨hp, hs, ho, hc⟩
  have h9 : (((((decide (pages > 0)) && ogg_checked_flag_set_p_typed flags 4) &&
               !(decide (aFxAndInt st_bits 8 = 0))) && (decide (nseg > 0))) &&
             !(!(decide (aFxAndInt htype 1 = 0)))) = false := by
    cases hs : ogg_checked_flag_set_p_typed flags 4 <;>
      cases ho : !(decide (aFxAndInt st_bits 8 = 0)) <;>
      cases hc : !(decide (aFxAndInt htype 1 = 0)) <;>
      simp only [Bool.and_false, Bool.false_and, Bool.and_true, Bool.not_true, Bool.not_false,
                 Bool.and_eq_false_iff, decide_eq_false_iff_not]
    by_cases hp : pages > 0
    · exact Or.inr (fun hns => h9c ⟨hp, hs, ho, hns, hc⟩)
    · exact Or.inl hp
  simp only [h1, h2, h3, h4, h5, h6, h7, h7z, h7e1, h7e2, h8, h9, Bool.false_eq_true, ↓reduceDIte]
  by_cases hc1 : (nseg > 0 ∧ pkts_done = 0 ∧ ogg_checked_granule_unset_p_typed ghi glo = false)
  · rcases hc1 with ⟨hns, hpk, hu⟩
    simp only [hns, hpk, hu, decide_true, Bool.not_false, Bool.and_true, and_self, true_or, ↓reduceDIte, ↓reduceIte]
  · have hf1 : (if _h : nseg > 0 then if _h : pkts_done = 0 then !(ogg_checked_granule_unset_p_typed ghi glo) else false else false) = false := by
      by_cases hns : nseg > 0
      · by_cases hpk : pkts_done = 0
        · cases hu : ogg_checked_granule_unset_p_typed ghi glo
          · exact absurd ⟨hns, hpk, hu⟩ hc1
          · simp only [hns, hpk, Bool.not_true, ↓reduceDIte]
        · simp only [hns, hpk, ↓reduceDIte]
      · simp only [hns, ↓reduceDIte]
    simp only [hf1, hc1, Bool.false_eq_true, false_or, ↓reduceDIte]
    cases hs : ogg_checked_flag_set_p_typed flags 4 <;>
      cases hg : !(decide (aFxAndInt st_bits 16 = 0)) <;>
      cases hu : ogg_checked_granule_unset_p_typed ghi glo <;>
      cases hl : ogg_checked_granule_lt_p_typed ghi glo p_ghi p_glo <;>
      simp only [Bool.false_eq_true, Bool.not_true, Bool.not_false, Bool.true_eq_false,
                 Bool.and_true, Bool.and_false, Bool.false_and, Bool.true_and,
                 and_true, and_false, false_and, true_and, ↓reduceDIte, ↓reduceIte]

/-- 14. `loop-stop-rc` and `finish-stream` complete specification:
    covers continue (`0`), clean EOF (`1`), `SINGLE-STREAM` post-EOS page (`-8`),
    trailing bytes without `ALLOW-TRAILING` (`-11`), trailing bytes with `ALLOW-TRAILING` (`1`),
    `REQUIRE-EOS` missing EOS (`-8`), and 10-slot metadata write on clean completion. -/
theorem ogg_loop_stop_and_finish_stream_universal (buf mt : List Int)
    (p end_v flags pages packets total_body first_serial last_seqno
     bos_cnt eos_cnt cont_cnt st_bits : Int) :
    (pages ≤ 0 → ogg_checked_loop_stop_rc_typed buf p end_v flags pages eos_cnt = 0) ∧
    (pages > 0 → p = end_v → ogg_checked_loop_stop_rc_typed buf p end_v flags pages eos_cnt = 1) ∧
    (pages > 0 → p ≠ end_v → ogg_checked_flag_set_p_typed flags 4 = true → eos_cnt > 0 →
      ogg_checked_loop_stop_rc_typed buf p end_v flags pages eos_cnt =
        if ogg_checked_flag_set_p_typed flags 1 = true then 1
        else if ogg_checked_oggs_prefix_at_p_typed buf p end_v = true then -8
        else -11) ∧
    (pages > 0 → p ≠ end_v →
      ogg_checked_flag_set_p_typed flags 1 = true → eos_cnt > 0 →
      ogg_checked_oggs_prefix_at_p_typed buf p end_v = false →
      ogg_checked_loop_stop_rc_typed buf p end_v flags pages eos_cnt = 1) ∧
    (ogg_checked_flag_set_p_typed flags 2 = true → aFxAndInt st_bits 8 ≠ 0 →
      ogg_checked_finish_stream_typed flags p pages packets total_body first_serial last_seqno
        bos_cnt eos_cnt cont_cnt st_bits mt = ogg_checked_meta_fail_typed mt (-9)) ∧
    (ogg_checked_flag_set_p_typed flags 2 = true → aFxAndInt st_bits 8 = 0 →
      (eos_cnt ≤ 0 ∨ eos_cnt < bos_cnt) →
      ogg_checked_finish_stream_typed flags p pages packets total_body first_serial last_seqno
        bos_cnt eos_cnt cont_cnt st_bits mt = ogg_checked_meta_fail_typed mt (-8)) ∧
    ((ogg_checked_flag_set_p_typed flags 2 = false ∨
      (eos_cnt > 0 ∧ eos_cnt ≥ bos_cnt ∧ aFxAndInt st_bits 8 = 0)) →
      ogg_checked_finish_stream_typed flags p pages packets total_body first_serial last_seqno
        bos_cnt eos_cnt cont_cnt st_bits mt =
      ogg_checked_meta_write_typed mt p pages packets total_body first_serial last_seqno
        bos_cnt eos_cnt cont_cnt (aFxAndInt st_bits 7)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hp
    unfold ogg_checked_loop_stop_rc_typed
    simp only [hp, ↓reduceDIte]
  · intro hp heq
    unfold ogg_checked_loop_stop_rc_typed
    simp only [show ¬ (pages ≤ 0) by omega, heq, ↓reduceDIte]
  · intro hp hne hs heos
    unfold ogg_checked_loop_stop_rc_typed
    simp only [show ¬ (pages ≤ 0) by omega, hne, hs, heos, decide_true, Bool.and_true, ↓reduceDIte]
    cases ha : ogg_checked_flag_set_p_typed flags 1
    · simp only [Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
      cases hm : ogg_checked_oggs_prefix_at_p_typed buf p end_v <;>
        simp only [Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
    · simp only [↓reduceDIte, ↓reduceIte]
  · intro hp hne ha heos hno
    unfold ogg_checked_loop_stop_rc_typed
    simp only [show ¬ (pages ≤ 0) by omega, hne, ha, heos, hno, Bool.not_false,
               decide_true, Bool.and_true, ↓reduceDIte]
    cases hs : ogg_checked_flag_set_p_typed flags 4 <;>
      simp only [Bool.false_and, Bool.true_and, Bool.false_eq_true, ↓reduceDIte]
  · intro hreq hopen
    unfold ogg_checked_finish_stream_typed
    simp only [hreq, hopen, decide_false, Bool.not_false, Bool.and_true, ↓reduceDIte]
  · intro hreq hclosed hbad
    unfold ogg_checked_finish_stream_typed
    have hcond1 : (ogg_checked_flag_set_p_typed flags 2 &&
                   !(decide (aFxAndInt st_bits 8 = 0))) = false := by
      simp only [hreq, hclosed, decide_true, Bool.not_true, Bool.and_false]
    rw [dite_eq_right_of_eq_false (eq_false (by rw [hcond1]; decide))]
    have hor : ((decide (eos_cnt ≤ 0)) || (decide (eos_cnt < bos_cnt))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
    simp only [hreq, hor, Bool.and_true, ↓reduceDIte]
  · intro hok
    unfold ogg_checked_finish_stream_typed
    have hcond1 : (ogg_checked_flag_set_p_typed flags 2 &&
                   !(decide (aFxAndInt st_bits 8 = 0))) = false := by
      rcases hok with hf | ⟨_, _, h3⟩
      · simp only [hf, Bool.false_and]
      · simp only [h3, decide_true, Bool.not_true, Bool.and_false]
    have hcond2 : (ogg_checked_flag_set_p_typed flags 2 &&
                   ((decide (eos_cnt ≤ 0)) || (decide (eos_cnt < bos_cnt)))) = false := by
      rcases hok with hf | ⟨h1, h2, _⟩
      · simp only [hf, Bool.false_and]
      · simp only [show ¬ (eos_cnt ≤ 0) by omega, show ¬ (eos_cnt < bos_cnt) by omega,
                   decide_false, Bool.or_self, Bool.and_false]
    simp only [hcond1, hcond2, Bool.false_eq_true, ↓reduceDIte]

/-- 15. `scan-lacing-loop` exact evaluation on canonical lacing tables:
    `k` bytes of `255` add `255 * k` to `body`, `0` to `pkts`, and set `last255 = 1` (if `k > 0`);
    a final lacing byte `r < 255` adds `r` to `body`, `1` to `pkts`, and clears `last255 = 0`. -/
theorem ogg_scan_lacing_bounds_and_canonical_universal (buf : List Int)
    (i k r body pkts last255 : Int) (hk : 0 ≤ k) :
    (ogg_checked_scan_lacing_loop_typed buf i 0 body pkts last255 (by omega) =
      body * 512 + pkts * 2 + last255) ∧
    ((∀ j : Int, 0 ≤ j → j < k → ogg_checked_get_u8_typed buf (i + j) = 255) →
      ogg_checked_scan_lacing_loop_typed buf i k body pkts last255 (by omega) =
        (body + k * 255) * 512 + pkts * 2 + (if k = 0 then last255 else 1)) ∧
    (0 ≤ r → r < 255 →
      (∀ j : Int, 0 ≤ j → j < k → ogg_checked_get_u8_typed buf (i + j) = 255) →
      ogg_checked_get_u8_typed buf (i + k) = r →
      ogg_checked_scan_lacing_loop_typed buf i (k + 1) body pkts last255 (by omega) =
        (body + k * 255 + r) * 512 + (pkts + 1) * 2) := by
  have h255 : ∀ (p rem b pk l255 : Int) (hrem : rem ≥ 0),
      (∀ j : Int, 0 ≤ j → j < rem → ogg_checked_get_u8_typed buf (p + j) = 255) →
      ogg_checked_scan_lacing_loop_typed buf p rem b pk l255 hrem =
        (b + rem * 255) * 512 + pk * 2 + (if rem = 0 then l255 else 1) := by
    intro p rem b pk l255 hrem
    fun_induction ogg_checked_scan_lacing_loop_typed buf p rem b pk l255 hrem
    · rename_i p' rem' b' pk' l255' hrem' hle
      intro _
      have hr0 : rem' = 0 := by omega
      subst hr0
      simp only [Int.zero_mul, Int.add_zero, ↓reduceIte]
    · rename_i p' rem' b' pk' l255' hrem' hpos lv ih
      intro hall
      have hcur : lv = 255 := by
        have h0 := hall 0 (by omega) (by omega)
        rwa [Int.add_zero] at h0
      have hstep := ih (fun j hj0 hj1 => by
        have h := hall (j + 1) (by omega) (by omega)
        rwa [show p' + (j + 1) = p' + 1 + j by omega] at h)
      rw [hstep, hcur]
      simp only [show ¬ ((255 : Int) < 255) by omega, ↓reduceDIte]
      by_cases hr1 : rem' - 1 = 0
      · simp only [hr1, show rem' ≠ 0 by omega, ↓reduceIte]; omega
      · simp only [hr1, show rem' ≠ 0 by omega, ↓reduceIte]; omega
  have h255r : ∀ (p rem b pk l255 : Int) (hrem : rem ≥ 0),
      0 ≤ r → r < 255 → rem ≥ 1 →
      (∀ j : Int, 0 ≤ j → j < rem - 1 → ogg_checked_get_u8_typed buf (p + j) = 255) →
      ogg_checked_get_u8_typed buf (p + (rem - 1)) = r →
      ogg_checked_scan_lacing_loop_typed buf p rem b pk l255 hrem =
        (b + (rem - 1) * 255 + r) * 512 + (pk + 1) * 2 := by
    intro p rem b pk l255 hrem
    fun_induction ogg_checked_scan_lacing_loop_typed buf p rem b pk l255 hrem
    · intros; omega
    · rename_i p' rem' b' pk' l255' hrem' hpos lv ih
      intro hr0 hr1 hge1 hall hlast
      by_cases h1 : rem' = 1
      · have hcur : lv = r := by
          have h := hlast
          rw [show rem' - 1 = 0 by omega, Int.add_zero] at h
          exact h
        rw [ogg_checked_scan_lacing_loop_typed]
        simp only [show rem' - 1 ≤ 0 by omega, ↓reduceDIte]
        rw [hcur]
        simp only [hr1, show ¬ (r = 255) by omega, ↓reduceDIte]
        rw [show rem' - 1 = 0 by omega]; omega
      · have hcur : lv = 255 := by
          have h0 := hall 0 (by omega) (by omega)
          rwa [Int.add_zero] at h0
        have hstep := ih hr0 hr1 (by omega)
          (fun j hj0 hj1 => by
            have h := hall (j + 1) (by omega) (by omega)
            rwa [show p' + (j + 1) = p' + 1 + j by omega] at h)
          (by
            have h := hlast
            rwa [show p' + (rem' - 1) = p' + 1 + (rem' - 1 - 1) by omega] at h)
        rw [hstep, hcur]
        simp only [show ¬ ((255 : Int) < 255) by omega, ↓reduceDIte]
        omega
  refine ⟨?_, ?_, ?_⟩
  · unfold ogg_checked_scan_lacing_loop_typed
    simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
  · intro hall
    exact h255 i k body pkts last255 hk hall
  · intro hr0 hr1 hall hlast
    have h := h255r i (k + 1) body pkts last255 (by omega) hr0 hr1 (by omega)
      (by intro j hj0 hj1; exact hall j hj0 (by omega))
      (by rwa [show k + 1 - 1 = k by omega])
    rwa [show k + 1 - 1 = k by omega] at h

/-! ## Section 3: Encoder, Round-Trip & Wrapper Helpers and Theorems (16..19) -/

private theorem aFxAndInt_255_eq_mod (v : Int) (hv0 : 0 ≤ v) (hv1 : v < aFxHalf) :
    aFxAndInt v 255 = v % 256 := by
  unfold aFxAndInt
  have hmodv : Int.emod v aFxModVal = v := Int.emod_eq_of_lt hv0 (by unfold aFxModVal aFxHalf at *; omega)
  have h255 : (Int.emod (255 : Int) aFxModVal).toNat = 255 := by decide
  rw [hmodv, h255]
  have hand : v.toNat &&& 255 = v.toNat % 256 := Nat.and_two_pow_sub_one_eq_mod v.toNat 8
  rw [hand, Int.ofNat_eq_natCast, fxWrap_of_nonneg _ (by omega) (by unfold aFxHalf; omega)]
  omega

private theorem aFxAndInt_1_eq_mod2 (v : Int) (hv0 : 0 ≤ v) (hv1 : v < aFxHalf) :
    aFxAndInt v 1 = v % 2 := by
  unfold aFxAndInt
  have hmodv : Int.emod v aFxModVal = v := Int.emod_eq_of_lt hv0 (by unfold aFxModVal aFxHalf at *; omega)
  have h1 : (Int.emod (1 : Int) aFxModVal).toNat = 1 := by decide
  rw [hmodv, h1]
  have hand : v.toNat &&& 1 = v.toNat % 2 := Nat.and_two_pow_sub_one_eq_mod v.toNat 1
  rw [hand, Int.ofNat_eq_natCast, fxWrap_of_nonneg _ (by omega) (by unfold aFxHalf; omega)]
  omega

private theorem aFxShrInt_eq_div (v : Int) (s : Nat) (hv0 : 0 ≤ v) (hv1 : v < aFxHalf)
    (hs : s < 64) :
    aFxShrInt v (Int.ofNat s) = v / ((2 : Int) ^ s) := by
  unfold aFxShrInt
  have hws : aFxWrap (Int.ofNat s) = Int.ofNat s := by
    rw [Int.ofNat_eq_natCast]
    exact fxWrap_of_nonneg _ (by omega) (by unfold aFxHalf; omega)
  have hms : (Int.emod (Int.ofNat s) 64).toNat = s := by
    rw [Int.ofNat_eq_natCast]
    have : Int.emod (s : Int) 64 = (s : Int) := Int.emod_eq_of_lt (by omega) (by omega)
    rw [this]; exact Int.toNat_natCast s
  have hwv : aFxWrap v = v := fxWrap_of_nonneg v hv0 hv1
  rw [hws, hms, hwv]
  dsimp only
  have hpow_pos : (0 : Int) < (2 : Int) ^ s := by
    have : 0 < 2 ^ s := Nat.pow_pos (by omega)
    exact_mod_cast this
  have hfdiv : Int.fdiv v ((2 : Int) ^ s) = v / ((2 : Int) ^ s) :=
    Int.fdiv_eq_ediv_of_nonneg v (by omega)
  rw [hfdiv]
  have hdiv0 : 0 ≤ v / ((2 : Int) ^ s) := Int.ediv_nonneg hv0 (by omega)
  have hdiv1 : v / ((2 : Int) ^ s) ≤ v := Int.ediv_le_self ((2 : Int) ^ s) hv0
  exact fxWrap_of_nonneg _ hdiv0 (by omega)

private theorem get_le32_put_le32 (dst : List Int) (wp v : Int)
    (hwp0 : 0 ≤ wp) (hwp1 : wp + 4 ≤ aU8VecLenTyped dst)
    (hv0 : 0 ≤ v) (hv1 : v < 4294967296) :
    ogg_checked_get_le32_typed (ogg_checked_put_le32_typed dst wp v) wp = v := by
  have hv_half : v < aFxHalf := by unfold aFxHalf; omega
  have hb0 : aFxAndInt v 255 = v % 256 := aFxAndInt_255_eq_mod v hv0 hv_half
  have hb1 : aFxAndInt (aFxShrInt v 8) 255 = (v / 256) % 256 := by
    rw [show (8 : Int) = Int.ofNat 8 from rfl, aFxShrInt_eq_div v 8 hv0 hv_half (by omega)]
    exact aFxAndInt_255_eq_mod (v / 256) (by omega) (by unfold aFxHalf; omega)
  have hb2 : aFxAndInt (aFxShrInt v 16) 255 = (v / 65536) % 256 := by
    rw [show (16 : Int) = Int.ofNat 16 from rfl, aFxShrInt_eq_div v 16 hv0 hv_half (by omega)]
    exact aFxAndInt_255_eq_mod (v / 65536) (by omega) (by unfold aFxHalf; omega)
  have hb3 : aFxAndInt (aFxShrInt v 24) 255 = (v / 16777216) % 256 := by
    rw [show (24 : Int) = Int.ofNat 24 from rfl, aFxShrInt_eq_div v 24 hv0 hv_half (by omega)]
    exact aFxAndInt_255_eq_mod (v / 16777216) (by omega) (by unfold aFxHalf; omega)
  unfold ogg_checked_get_le32_typed ogg_checked_put_le32_typed
  rw [hb0, hb1, hb2, hb3]
  have g0 : ogg_checked_get_u8_typed
      (ogg_checked_put_u8_typed (ogg_checked_put_u8_typed (ogg_checked_put_u8_typed
        (ogg_checked_put_u8_typed dst wp (v % 256)) (wp + 1) (v / 256 % 256))
        (wp + 2) (v / 65536 % 256)) (wp + 3) (v / 16777216 % 256)) wp = v % 256 := by
    rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_same _ _ _ (by omega) (by omega) (by omega) (by omega)]
  have g1 : ogg_checked_get_u8_typed
      (ogg_checked_put_u8_typed (ogg_checked_put_u8_typed (ogg_checked_put_u8_typed
        (ogg_checked_put_u8_typed dst wp (v % 256)) (wp + 1) (v / 256 % 256))
        (wp + 2) (v / 65536 % 256)) (wp + 3) (v / 16777216 % 256)) (wp + 1) = v / 256 % 256 := by
    rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len]; omega) (by omega) (by omega)]
  have g2 : ogg_checked_get_u8_typed
      (ogg_checked_put_u8_typed (ogg_checked_put_u8_typed (ogg_checked_put_u8_typed
        (ogg_checked_put_u8_typed dst wp (v % 256)) (wp + 1) (v / 256 % 256))
        (wp + 2) (v / 65536 % 256)) (wp + 3) (v / 16777216 % 256)) (wp + 2) = v / 65536 % 256 := by
    rw [get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len]; omega) (by omega) (by omega)]
  have g3 : ogg_checked_get_u8_typed
      (ogg_checked_put_u8_typed (ogg_checked_put_u8_typed (ogg_checked_put_u8_typed
        (ogg_checked_put_u8_typed dst wp (v % 256)) (wp + 1) (v / 256 % 256))
        (wp + 2) (v / 65536 % 256)) (wp + 3) (v / 16777216 % 256)) (wp + 3) = v / 16777216 % 256 := by
    rw [get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len, put_u8_len]; omega) (by omega) (by omega)]
  rw [g0, g1, g2, g3]; omega

private theorem crc32ByteBasisRef_lt (x : Nat) :
    0 ≤ crc32ByteBasisRef x ∧ crc32ByteBasisRef x < 4294967296 := by
  have hstep : ∀ c : Nat, crc32BitStepRef c < 4294967296 := by
    intro c
    unfold crc32BitStepRef
    dsimp only
    split
    · exact Nat.xor_lt_two_pow (n := 32) (by omega) (by decide)
    · omega
  unfold crc32ByteBasisRef
  dsimp only
  have h := hstep (crc32BitStepRef (crc32BitStepRef (crc32BitStepRef
    (crc32BitStepRef (crc32BitStepRef (crc32BitStepRef (crc32BitStepRef (x % 256 * 16777216))))))))
  rw [Int.ofNat_eq_natCast]; omega

private theorem ogg_crc32_step_u32 (c b : Int) :
    0 ≤ ogg_checked_ogg_crc32_step_typed c b ∧ ogg_checked_ogg_crc32_step_typed c b < 4294967296 := by
  have hstep := (ogg_crc32_step_and_zeroed_checksum_universal [] [] 0 0 c b).1
  dsimp only at hstep
  rw [hstep]
  let c32 := aFxAndInt c 4294967295
  let x := aFxAndInt (aFxXorInt (aFxShrInt c32 24) b) 255
  have hlo : 0 ≤ aFxAndInt c32 16777215 ∧ aFxAndInt c32 16777215 < 16777216 := by
    unfold aFxAndInt
    have hm : (Int.emod (16777215 : Int) aFxModVal).toNat = 16777215 := by decide
    have hlt : ((Int.emod c32 aFxModVal).toNat &&& (Int.emod 16777215 aFxModVal).toNat) < 16777216 := by
      rw [hm]; exact Nat.and_lt_two_pow _ (n := 24) (by decide)
    rw [Int.ofNat_eq_natCast, fxWrap_of_nonneg _ (by omega) (by unfold aFxHalf; omega)]
    omega
  have hmul : 0 ≤ aFxMulInt (aFxAndInt c32 16777215) 256 ∧
              aFxMulInt (aFxAndInt c32 16777215) 256 < 4294967296 := by
    unfold aFxMulInt
    rw [fxWrap_of_nonneg _ hlo.1 (by unfold aFxHalf; omega),
        fxWrap_of_nonneg 256 (by omega) (by unfold aFxHalf; omega),
        fxWrap_of_nonneg _ (by omega) (by unfold aFxHalf; omega)]
    omega
  have hbas := crc32ByteBasisRef_lt x.toNat
  have hm1_eq : Int.emod (aFxMulInt (aFxAndInt c32 16777215) 256) aFxModVal =
                aFxMulInt (aFxAndInt c32 16777215) 256 :=
    Int.emod_eq_of_lt hmul.1 (by unfold aFxModVal; omega)
  have hm2_eq : Int.emod (crc32ByteBasisRef x.toNat) aFxModVal = crc32ByteBasisRef x.toNat :=
    Int.emod_eq_of_lt hbas.1 (by unfold aFxModVal; omega)
  have hm1 : (Int.emod (aFxMulInt (aFxAndInt c32 16777215) 256) aFxModVal).toNat < 4294967296 := by
    rw [hm1_eq]; omega
  have hm2 : (Int.emod (crc32ByteBasisRef x.toNat) aFxModVal).toNat < 4294967296 := by
    rw [hm2_eq]; omega
  have hxor : ((Int.emod (aFxMulInt (aFxAndInt c32 16777215) 256) aFxModVal).toNat ^^^
               (Int.emod (crc32ByteBasisRef x.toNat) aFxModVal).toNat) < 4294967296 :=
    Nat.xor_lt_two_pow (n := 32) hm1 hm2
  change 0 ≤ aFxWrap (Int.ofNat ((Int.emod (aFxMulInt (aFxAndInt c32 16777215) 256) aFxModVal).toNat ^^^
               (Int.emod (crc32ByteBasisRef x.toNat) aFxModVal).toNat)) ∧
         aFxWrap (Int.ofNat ((Int.emod (aFxMulInt (aFxAndInt c32 16777215) 256) aFxModVal).toNat ^^^
               (Int.emod (crc32ByteBasisRef x.toNat) aFxModVal).toNat)) < 4294967296
  rw [Int.ofNat_eq_natCast, fxWrap_of_nonneg _ (by omega) (by unfold aFxHalf; omega)]
  omega

private theorem crc32_range_loop_u32 (buf : List Int) (i end_v c rem : Int) (hrem : rem ≥ 0)
    (hc0 : 0 ≤ c) (hc1 : c < 4294967296) :
    0 ≤ ogg_checked_crc32_range_loop_typed buf i end_v c rem hrem ∧
    ogg_checked_crc32_range_loop_typed buf i end_v c rem hrem < 4294967296 := by
  fun_induction ogg_checked_crc32_range_loop_typed buf i end_v c rem hrem
  · exact ⟨hc0, hc1⟩
  · exact ⟨hc0, hc1⟩
  · rename_i i' c' rem' hrem' _ _ ih
    have hs := ogg_crc32_step_u32 c' (ogg_checked_get_u8_typed buf i')
    exact ih hs.1 hs.2

private theorem ogg_crc32_page_u32 (buf : List Int) (pos page_len : Int)
    (hp : 0 ≤ pos) (hpl : 27 ≤ page_len) (hb : pos + page_len ≤ aU8VecLenTyped buf) :
    0 ≤ ogg_checked_ogg_crc32_page_typed buf pos page_len ∧
    ogg_checked_ogg_crc32_page_typed buf pos page_len < 4294967296 := by
  have hn := u8Len_nonneg buf
  have hsp : ogg_checked_check_span_typed (aU8VecLenTyped buf) pos page_len = true :=
    (check_span_iff _ _ _).mpr ⟨hn, hp, by omega, by omega, by omega⟩
  unfold ogg_checked_ogg_crc32_page_typed
  simp only [hsp, Bool.not_true, show ¬ (page_len < 27) by omega,
             decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
  have hs := ogg_crc32_step_u32
    (ogg_checked_ogg_crc32_step_typed (ogg_checked_ogg_crc32_step_typed
      (ogg_checked_ogg_crc32_step_typed
        (ogg_checked_crc32_range_loop_typed buf pos (pos + 22) 0 22 (by omega)) 0) 0) 0) 0
  exact crc32_range_loop_u32 buf (pos + 26) (pos + page_len) _ (page_len - 26) (by omega) hs.1 hs.2

private theorem u8Make_len (n v : Int) (hn : 0 ≤ n) :
    aU8VecLenTyped (aU8VecMakeTyped n v) = n := by
  unfold aU8VecLenTyped aU8VecMakeTyped
  simp only [show ¬ (n < 0) by omega, ↓reduceIte, List.length_replicate, Int.ofNat_eq_natCast]
  exact Int.toNat_of_nonneg hn

private theorem write_lace255_loop_len (dst : List Int) (wp rem : Int) (hrem : rem ≥ 0) :
    aU8VecLenTyped (ogg_checked_write_lace255_loop_typed dst wp rem hrem) = aU8VecLenTyped dst := by
  fun_induction ogg_checked_write_lace255_loop_typed dst wp rem hrem
  · rfl
  · rename_i ih; rw [ih, put_u8_len]

private theorem write_lace255_loop_get_out (dst : List Int) (wp rem : Int) (hrem : rem ≥ 0) (j : Int)
    (hout : j < wp ∨ wp + rem ≤ j) :
    ogg_checked_get_u8_typed (ogg_checked_write_lace255_loop_typed dst wp rem hrem) j =
      ogg_checked_get_u8_typed dst j := by
  fun_induction ogg_checked_write_lace255_loop_typed dst wp rem hrem generalizing j
  · rfl
  · rename_i dst' wp' rem' hrem' hpos ih
    rw [ih j (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem write_lace255_loop_get_in (dst : List Int) (wp rem : Int) (hrem : rem ≥ 0) (j : Int)
    (hwp0 : 0 ≤ wp) (hwp1 : wp + rem ≤ aU8VecLenTyped dst) (hj0 : wp ≤ j) (hj1 : j < wp + rem) :
    ogg_checked_get_u8_typed (ogg_checked_write_lace255_loop_typed dst wp rem hrem) j = 255 := by
  fun_induction ogg_checked_write_lace255_loop_typed dst wp rem hrem generalizing j
  · omega
  · rename_i dst' wp' rem' hrem' hpos ih
    by_cases hjeq : j = wp'
    · subst hjeq
      rw [write_lace255_loop_get_out _ _ _ _ _ (Or.inl (by omega)),
          get_u8_put_u8_same _ _ _ (by omega) (by omega) (by omega) (by omega)]
    · exact ih j (by omega) (by rw [put_u8_len]; omega) (by omega) (by omega)

private theorem copy_payload_loop_len (src : List Int) (sp : Int) (dst : List Int) (wp rem : Int)
    (hrem : rem ≥ 0) :
    aU8VecLenTyped (ogg_checked_copy_payload_loop_typed src sp dst wp rem hrem) = aU8VecLenTyped dst := by
  fun_induction ogg_checked_copy_payload_loop_typed src sp dst wp rem hrem
  · rfl
  · rename_i ih; rw [ih, put_u8_len]

private theorem copy_payload_loop_get_out (src : List Int) (sp : Int) (dst : List Int)
    (wp rem : Int) (hrem : rem ≥ 0) (j : Int) (hout : j < wp ∨ wp + rem ≤ j) :
    ogg_checked_get_u8_typed (ogg_checked_copy_payload_loop_typed src sp dst wp rem hrem) j =
      ogg_checked_get_u8_typed dst j := by
  fun_induction ogg_checked_copy_payload_loop_typed src sp dst wp rem hrem generalizing j
  · rfl
  · rename_i sp' dst' wp' rem' hrem' hpos ih
    rw [ih j (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

/-- 16. `ogg-encode-page-size` and `ogg-encode-page-check`: exact output length formula
    (`28..65307`) on `0 <= payload_len <= 65025`, `-12` on out-of-range `payload_len`,
    `BOS | CONTINUED`, `65025` with `EOS` or `granule != -1`, or undersized `dst`, and
    `-1` on invalid header fields or source/destination bounds. -/
theorem ogg_encode_page_size_and_check_universal
    (htype gran_lo gran_hi serial seqno src_len src_off payload_len dst_len wp : Int) :
    (ogg_checked_ogg_encode_page_size_typed payload_len =
      if payload_len < 0 ∨ payload_len > 65025 then -12
      else 27 + (if payload_len = 65025 then 255 else Int.fdiv payload_len 255 + 1) + payload_len) ∧
    ((payload_len < 0 ∨ payload_len > 65025) →
      ogg_checked_ogg_encode_page_check_typed htype gran_lo gran_hi serial seqno
        src_len src_off payload_len dst_len wp = -12) ∧
    (0 ≤ payload_len → payload_len ≤ 65025 →
      0 ≤ htype → htype ≤ 7 →
      0 ≤ gran_lo → gran_lo ≤ 4294967295 →
      0 ≤ gran_hi → gran_hi ≤ 4294967295 →
      0 ≤ serial → serial ≤ 4294967295 →
      0 ≤ seqno → seqno ≤ 4294967295 →
      0 ≤ src_len → 0 ≤ src_off → src_off + payload_len ≤ src_len →
      0 ≤ dst_len → 0 ≤ wp → wp ≤ dst_len →
      ogg_checked_ogg_encode_page_check_typed htype gran_lo gran_hi serial seqno
        src_len src_off payload_len dst_len wp =
      if aFxAndInt htype 3 = 3 ∨
         (payload_len = 65025 ∧
          (aFxAndInt htype 4 ≠ 0 ∨ ogg_checked_granule_unset_p_typed gran_hi gran_lo = false)) ∨
         dst_len - wp < ogg_checked_ogg_encode_page_size_typed payload_len
      then -12
      else ogg_checked_ogg_encode_page_size_typed payload_len) := by
  refine ⟨?_, ?_, ?_⟩
  · unfold ogg_checked_ogg_encode_page_size_typed
    by_cases hbad : payload_len < 0 ∨ payload_len > 65025
    · have hor : ((decide (payload_len < 0)) || (decide (payload_len > 65025))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
      simp only [hor, hbad, ↓reduceDIte, ↓reduceIte]
    · have hor : ((decide (payload_len < 0)) || (decide (payload_len > 65025))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hor, hbad, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
      by_cases hmax : payload_len = 65025
      · simp only [hmax, ↓reduceDIte, ↓reduceIte]
      · simp only [hmax, ↓reduceDIte, ↓reduceIte]
  · intro hbad
    unfold ogg_checked_ogg_encode_page_check_typed
    have hor : ((decide (payload_len < 0)) || (decide (payload_len > 65025))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
    simp only [hor, ↓reduceDIte]
  · intro hp0 hp1 hh0 hh1 gl0 gl1 gh0 gh1 sr0 sr1 sq0 sq1 sl0 so0 sob dl0 wp0 wpb
    unfold ogg_checked_ogg_encode_page_check_typed
    have hsp : ogg_checked_check_span_typed src_len src_off payload_len = true :=
      (check_span_iff _ _ _).mpr ⟨sl0, so0, by omega, hp0, by omega⟩
    have hor : ((decide (payload_len < 0)) || (decide (payload_len > 65025))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hor, hsp, Bool.not_true, Bool.false_eq_true,
               show ¬ (htype < 0) by omega, show ¬ (htype > 7) by omega,
               show ¬ (gran_lo < 0) by omega, show ¬ (gran_lo > 4294967295) by omega,
               show ¬ (gran_hi < 0) by omega, show ¬ (gran_hi > 4294967295) by omega,
               show ¬ (serial < 0) by omega, show ¬ (serial > 4294967295) by omega,
               show ¬ (seqno < 0) by omega, show ¬ (seqno > 4294967295) by omega,
               show ¬ (dst_len < 0) by omega, show ¬ (wp < 0) by omega,
               show ¬ (wp > dst_len) by omega, decide_false, ↓reduceDIte]
    by_cases hbc : aFxAndInt htype 3 = 3
    · simp only [hbc, true_or, ↓reduceDIte, ↓reduceIte]
    · simp only [hbc, false_or, ↓reduceDIte]
      by_cases hm65 : payload_len = 65025
      · by_cases heos : aFxAndInt htype 4 = 0
        · cases hu : ogg_checked_granule_unset_p_typed gran_hi gran_lo
          · simp only [hm65, heos, hu, decide_true, Bool.not_true, Bool.not_false, Bool.false_eq_true,
                       Bool.and_true, not_true_eq_false, false_or, true_and, true_or, or_true, ↓reduceDIte, ↓reduceIte]
          · simp only [hm65, heos, hu, decide_true, Bool.not_true, Bool.and_false,
                       Bool.false_eq_true, not_true_eq_false, Bool.true_eq_false, ne_eq,
                       not_true, or_self, and_false, false_or, ↓reduceDIte]
            by_cases hcap : dst_len - wp < ogg_checked_ogg_encode_page_size_typed 65025
            · simp only [hcap, ↓reduceDIte, ↓reduceIte]
            · simp only [hcap, ↓reduceDIte, ↓reduceIte]
        · simp only [hm65, heos, decide_true, decide_false, Bool.not_false, Bool.and_true,
                     ne_eq, not_false_eq_true, true_or, true_and, ↓reduceDIte, ↓reduceIte]
      · simp only [hm65, decide_false, Bool.false_and, Bool.false_eq_true, false_and, false_or, ↓reduceDIte]
        by_cases hcap : dst_len - wp < ogg_checked_ogg_encode_page_size_typed payload_len
        · simp only [hcap, ↓reduceDIte, ↓reduceIte]
        · simp only [hcap, ↓reduceDIte, ↓reduceIte]

/-- 17. `ogg-encode-page-into` error-untouched and canary-preservation theorem:
    on any `-1`/`-12` check failure, returns `dst` identically unchanged; on success (`out_len > 0`),
    preserves `len(dst)` and leaves every byte outside `[wp, wp + out_len)` (including any `0xAA`
    canaries) completely untouched. -/
theorem ogg_encode_page_into_error_untouched_and_canary_universal
    (htype gran_lo gran_hi serial seqno src_off payload_len wp : Int)
    (payload dst : List Int) :
    let out_len := ogg_checked_ogg_encode_page_check_typed htype gran_lo gran_hi serial seqno
      (aU8VecLenTyped payload) src_off payload_len (aU8VecLenTyped dst) wp
    let out := ogg_checked_ogg_encode_page_into_typed htype gran_lo gran_hi serial seqno
      payload src_off payload_len dst wp
    (out_len < 0 → out = dst) ∧
    (0 ≤ out_len →
      aU8VecLenTyped out = aU8VecLenTyped dst ∧
      ∀ j : Int, (j < wp ∨ wp + out_len ≤ j) →
        ogg_checked_get_u8_typed out j = ogg_checked_get_u8_typed dst j) := by
  dsimp only
  refine ⟨?_, ?_⟩
  · intro hneg
    unfold ogg_checked_ogg_encode_page_into_typed
    simp only [hneg, decide_true, Bool.true_or, ↓reduceDIte]
  · intro hok
    have hp_bounds : 0 ≤ payload_len ∧ payload_len ≤ 65025 := by
      refine Classical.byContradiction (fun h => ?_)
      have hbad : payload_len < 0 ∨ payload_len > 65025 := by omega
      have h12 := (ogg_encode_page_size_and_check_universal htype gran_lo gran_hi serial seqno
        (aU8VecLenTyped payload) src_off payload_len (aU8VecLenTyped dst) wp).2.1 hbad
      omega
    have hsz_eq : ogg_checked_ogg_encode_page_check_typed htype gran_lo gran_hi serial seqno
        (aU8VecLenTyped payload) src_off payload_len (aU8VecLenTyped dst) wp =
        ogg_checked_ogg_encode_page_size_typed payload_len := by
      unfold ogg_checked_ogg_encode_page_check_typed at hok ⊢
      have hor : ((decide (payload_len < 0)) || (decide (payload_len > 65025))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      rw [dite_eq_right_of_eq_false (eq_false (by rw [hor]; decide))] at hok ⊢
      by_cases hargs :
          (if _h : htype < 0 then true
           else if _h : htype > 7 then true
           else if _h : gran_lo < 0 then true
           else if _h : gran_lo > 4294967295 then true
           else if _h : gran_hi < 0 then true
           else if _h : gran_hi > 4294967295 then true
           else if _h : serial < 0 then true
           else if _h : serial > 4294967295 then true
           else if _h : seqno < 0 then true
           else if _h : seqno > 4294967295 then true
           else if _h : !(ogg_checked_check_span_typed (aU8VecLenTyped payload) src_off payload_len) then true
           else if _h : aU8VecLenTyped dst < 0 then true
           else if _h : wp < 0 then true
           else decide (wp > aU8VecLenTyped dst)) = true
      · rw [dite_eq_left_of_eq_true (eq_true hargs)] at hok; omega
      · rw [dite_eq_right_of_eq_false (eq_false hargs)] at hok ⊢
        by_cases hbc : aFxAndInt htype 3 = 3
        · rw [dite_eq_left_of_eq_true (eq_true hbc)] at hok; omega
        · rw [dite_eq_right_of_eq_false (eq_false hbc)] at hok ⊢
          by_cases h65 : (if _h : payload_len = 65025 then
                            (if _h : (!(decide (aFxAndInt htype 4 = 0))) = true then true
                             else !(ogg_checked_granule_unset_p_typed gran_hi gran_lo))
                          else false) = true
          · rw [dite_eq_left_of_eq_true (eq_true h65)] at hok; omega
          · rw [dite_eq_right_of_eq_false (eq_false h65)] at hok ⊢
            by_cases hcap : aU8VecLenTyped dst - wp < ogg_checked_ogg_encode_page_size_typed payload_len
            · rw [dite_eq_left_of_eq_true (eq_true hcap)] at hok; omega
            · exact dite_eq_right_of_eq_false (eq_false hcap)
    have hsz_formula := (ogg_encode_page_size_and_check_universal 0 0 0 0 0 0 0 payload_len 0 0).1
    have hsz_val : ogg_checked_ogg_encode_page_size_typed payload_len =
        27 + (if payload_len = 65025 then 255 else Int.fdiv payload_len 255 + 1) + payload_len := by
      rw [hsz_formula]; simp only [show ¬ (payload_len < 0 ∨ payload_len > 65025) by omega, ↓reduceIte]
    have hfdiv : Int.fdiv payload_len 255 = payload_len / 255 :=
      Int.fdiv_eq_ediv_of_nonneg payload_len (by omega)
    unfold ogg_checked_ogg_encode_page_into_typed
    have hno_err : (((decide (ogg_checked_ogg_encode_page_check_typed htype gran_lo gran_hi serial seqno
        (aU8VecLenTyped payload) src_off payload_len (aU8VecLenTyped dst) wp < 0)) ||
        (decide (payload_len < 0))) || (decide (payload_len > 65025))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    dsimp only
    rw [dite_eq_right_of_eq_false (eq_false (by rw [hno_err]; decide))]
    constructor
    · rw [put_le32_len, copy_payload_loop_len]
      split
      · rw [write_lace255_loop_len, put_u8_len]
        repeat rw [put_le32_len]
        repeat rw [put_u8_len]
      · rw [put_u8_len, write_lace255_loop_len, put_u8_len]
        repeat rw [put_le32_len]
        repeat rw [put_u8_len]
    · intro j hout
      rw [hsz_eq, hsz_val, hfdiv] at hout
      by_cases hm65 : payload_len = 65025
      · simp only [hm65, ↓reduceIte, ↓reduceDIte] at hout ⊢
        have hf65 : Int.fdiv 65025 255 = 255 := by decide
        rw [get_u8_put_le32_ne _ _ _ _ (by omega),
            copy_payload_loop_get_out _ _ _ _ _ _ j (by omega),
            write_lace255_loop_get_out _ _ _ _ j (by rw [hf65]; omega),
            get_u8_put_u8_ne _ _ _ _ (by omega)]
        repeat rw [get_u8_put_le32_ne _ _ _ _ (by omega)]
        repeat rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
      · simp only [hm65, ↓reduceIte, ↓reduceDIte] at hout ⊢
        rw [get_u8_put_le32_ne _ _ _ _ (by omega),
            copy_payload_loop_get_out _ _ _ _ _ _ j (by rw [hfdiv]; omega),
            get_u8_put_u8_ne _ _ _ _ (by rw [hfdiv]; omega),
            write_lace255_loop_get_out _ _ _ _ j (by rw [hfdiv]; omega),
            get_u8_put_u8_ne _ _ _ _ (by omega)]
        repeat rw [get_u8_put_le32_ne _ _ _ _ (by omega)]
        repeat rw [get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem encode_page_into_fields
    (htype gran_lo gran_hi serial seqno src_off payload_len wp : Int)
    (payload dst : List Int)
    (hht0 : 0 ≤ htype) (hht1 : htype ≤ 7) (hbc : aFxAndInt htype 3 ≠ 3)
    (h65 : payload_len = 65025 →
      aFxAndInt htype 4 = 0 ∧ ogg_checked_granule_unset_p_typed gran_hi gran_lo = true)
    (hgl0 : 0 ≤ gran_lo) (hgl1 : gran_lo ≤ 4294967295)
    (hgh0 : 0 ≤ gran_hi) (hgh1 : gran_hi ≤ 4294967295)
    (hsr0 : 0 ≤ serial) (hsr1 : serial ≤ 4294967295)
    (hsq0 : 0 ≤ seqno) (hsq1 : seqno ≤ 4294967295)
    (hso0 : 0 ≤ src_off) (hpl0 : 0 ≤ payload_len) (hpl1 : payload_len ≤ 65025)
    (hsrc : src_off + payload_len ≤ aU8VecLenTyped payload)
    (hwp0 : 0 ≤ wp)
    (hdst : wp + ogg_checked_ogg_encode_page_size_typed payload_len ≤ aU8VecLenTyped dst) :
    let out_len := ogg_checked_ogg_encode_page_size_typed payload_len
    let nseg := if _h : payload_len = 65025 then (255 : Int) else Int.fdiv payload_len 255 + 1
    let out := ogg_checked_ogg_encode_page_into_typed htype gran_lo gran_hi serial seqno
      payload src_off payload_len dst wp
    out_len = 27 + nseg + payload_len ∧
    1 ≤ nseg ∧ nseg ≤ 255 ∧
    aU8VecLenTyped out = aU8VecLenTyped dst ∧
    ogg_checked_oggs_prefix_at_p_typed out wp (wp + out_len) = true ∧
    ogg_checked_get_u8_typed out (wp + 4) = 0 ∧
    ogg_checked_get_u8_typed out (wp + 5) = htype ∧
    ogg_checked_get_u8_typed out (wp + 26) = nseg ∧
    ogg_checked_scan_lacing_loop_typed out (wp + 27) nseg 0 0 0
      (by by_cases hm65 : payload_len = 65025
          · simp only [nseg, hm65, ↓reduceDIte]; omega
          · have hns : nseg = Int.fdiv payload_len 255 + 1 := dite_eq_right_of_eq_false (eq_false hm65)
            have hf : Int.fdiv payload_len 255 = payload_len / 255 := Int.fdiv_eq_ediv_of_nonneg payload_len (by omega)
            omega) =
      payload_len * 512 + (if payload_len = 65025 then 0 else 1) * 2 +
        (if payload_len = 65025 then 1 else 0) ∧
    ogg_checked_ogg_crc32_page_typed out wp out_len = ogg_checked_get_le32_typed out (wp + 22) ∧
    ogg_checked_get_le32_typed out (wp + 6) = gran_lo ∧
    ogg_checked_get_le32_typed out (wp + 10) = gran_hi ∧
    ogg_checked_get_le32_typed out (wp + 14) = serial ∧
    ogg_checked_get_le32_typed out (wp + 18) = seqno ∧
    (∃ d3 : List Int, aU8VecLenTyped d3 = aU8VecLenTyped dst ∧
      ∀ k : Int, wp + 27 + nseg ≤ k →
        ogg_checked_get_u8_typed out k =
          ogg_checked_get_u8_typed
            (ogg_checked_copy_payload_loop_typed payload src_off d3 (wp + 27 + nseg) payload_len (by omega)) k) := by
  dsimp only
  have hdst_nonneg := u8Len_nonneg dst
  have hsrc_nonneg := u8Len_nonneg payload
  have hsz_formula := (ogg_encode_page_size_and_check_universal 0 0 0 0 0 0 0 payload_len 0 0).1
  have hsz_val : ogg_checked_ogg_encode_page_size_typed payload_len =
      27 + (if payload_len = 65025 then 255 else Int.fdiv payload_len 255 + 1) + payload_len := by
    rw [hsz_formula]; simp only [show ¬ (payload_len < 0 ∨ payload_len > 65025) by omega, ↓reduceIte]
  have hfdiv : Int.fdiv payload_len 255 = payload_len / 255 :=
    Int.fdiv_eq_ediv_of_nonneg payload_len (by omega)
  have hfmod : Int.fmod payload_len 255 = payload_len % 255 :=
    Int.fmod_eq_emod_of_nonneg payload_len (by omega)
  let out_len := ogg_checked_ogg_encode_page_size_typed payload_len
  let full := Int.fdiv payload_len 255
  let nseg := if _h : payload_len = 65025 then (255 : Int) else full + 1
  have hout_eq : out_len = 27 + nseg + payload_len := by
    by_cases hm65 : payload_len = 65025
    · simp only [out_len, nseg, hm65, ↓reduceDIte, hsz_val, ↓reduceIte]
    · simp only [out_len, nseg, hm65, ↓reduceDIte, hsz_val, ↓reduceIte, full]
  have hnseg_bounds : 1 ≤ nseg ∧ nseg ≤ 255 := by
    by_cases hm65 : payload_len = 65025
    · have h : nseg = 255 := dite_eq_left_of_eq_true (eq_true hm65); omega
    · have h : nseg = full + 1 := dite_eq_right_of_eq_false (eq_false hm65)
      have hf : full = payload_len / 255 := hfdiv
      omega
  have hchk : ogg_checked_ogg_encode_page_check_typed htype gran_lo gran_hi serial seqno
      (aU8VecLenTyped payload) src_off payload_len (aU8VecLenTyped dst) wp = out_len := by
    rw [(ogg_encode_page_size_and_check_universal htype gran_lo gran_hi serial seqno
          (aU8VecLenTyped payload) src_off payload_len (aU8VecLenTyped dst) wp).2.2
          hpl0 hpl1 hht0 hht1 hgl0 hgl1 hgh0 hgh1 hsr0 hsr1 hsq0 hsq1
          hsrc_nonneg hso0 hsrc hdst_nonneg hwp0 (by omega)]
    have hno12 : ¬ (aFxAndInt htype 3 = 3 ∨
        (payload_len = 65025 ∧
         (aFxAndInt htype 4 ≠ 0 ∨ ogg_checked_granule_unset_p_typed gran_hi gran_lo = false)) ∨
        aU8VecLenTyped dst - wp < ogg_checked_ogg_encode_page_size_typed payload_len) := by
      rintro (h1 | ⟨h1, h2 | h2⟩ | h1)
      · exact hbc h1
      · exact h2 (h65 h1).1
      · rw [(h65 h1).2] at h2; cases h2
      · omega
    simp only [hno12, ↓reduceIte]
    rfl
  let d0 := ogg_checked_put_u8_typed (ogg_checked_put_u8_typed (ogg_checked_put_u8_typed
    (ogg_checked_put_u8_typed (ogg_checked_put_u8_typed (ogg_checked_put_u8_typed dst wp 79)
      (wp + 1) 103) (wp + 2) 103) (wp + 3) 83) (wp + 4) 0) (wp + 5) htype
  let d1 := ogg_checked_put_u8_typed (ogg_checked_put_le32_typed (ogg_checked_put_le32_typed
    (ogg_checked_put_le32_typed (ogg_checked_put_le32_typed (ogg_checked_put_le32_typed d0
      (wp + 6) gran_lo) (wp + 10) gran_hi) (wp + 14) serial) (wp + 18) seqno) (wp + 22) 0) (wp + 26) nseg
  let d2 := ogg_checked_write_lace255_loop_typed d1 (wp + 27) full (by omega)
  let d3 := if _h : payload_len = 65025 then d2
            else ogg_checked_put_u8_typed d2 (wp + 27 + full) (Int.fmod payload_len 255)
  let d4 := ogg_checked_copy_payload_loop_typed payload src_off d3 (wp + 27 + nseg) payload_len (by omega)
  let crc := ogg_checked_ogg_crc32_page_typed d4 wp out_len
  let out := ogg_checked_put_le32_typed d4 (wp + 22) crc
  have hout_def : ogg_checked_ogg_encode_page_into_typed htype gran_lo gran_hi serial seqno
      payload src_off payload_len dst wp = out := by
    unfold ogg_checked_ogg_encode_page_into_typed
    dsimp only
    have hno : (((decide (ogg_checked_ogg_encode_page_check_typed htype gran_lo gran_hi serial seqno
        (aU8VecLenTyped payload) src_off payload_len (aU8VecLenTyped dst) wp < 0)) ||
        (decide (payload_len < 0))) || (decide (payload_len > 65025))) = false := by
      rw [hchk]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    rw [dite_eq_right_of_eq_false (eq_false (by rw [hno]; decide))]
    change ogg_checked_put_le32_typed d4 (wp + 22)
      (ogg_checked_ogg_crc32_page_typed d4 wp
        (ogg_checked_ogg_encode_page_check_typed htype gran_lo gran_hi serial seqno
          (aU8VecLenTyped payload) src_off payload_len (aU8VecLenTyped dst) wp)) = out
    rw [hchk]
  have hd0_len : aU8VecLenTyped d0 = aU8VecLenTyped dst :=
    (put_u8_len _ _ _).trans ((put_u8_len _ _ _).trans ((put_u8_len _ _ _).trans
      ((put_u8_len _ _ _).trans ((put_u8_len _ _ _).trans (put_u8_len _ _ _)))))
  have hd1_len : aU8VecLenTyped d1 = aU8VecLenTyped dst :=
    (put_u8_len _ _ _).trans ((put_le32_len _ _ _).trans ((put_le32_len _ _ _).trans
      ((put_le32_len _ _ _).trans ((put_le32_len _ _ _).trans ((put_le32_len _ _ _).trans hd0_len)))))
  have hd2_len : aU8VecLenTyped d2 = aU8VecLenTyped dst :=
    (write_lace255_loop_len d1 (wp + 27) full (by omega)).trans hd1_len
  have hd3_len : aU8VecLenTyped d3 = aU8VecLenTyped dst := by
    by_cases hm65 : payload_len = 65025
    · have h3 : d3 = d2 := dite_eq_left_of_eq_true (eq_true hm65)
      rw [h3]; exact hd2_len
    · have h3 : d3 = ogg_checked_put_u8_typed d2 (wp + 27 + full) (Int.fmod payload_len 255) :=
        dite_eq_right_of_eq_false (eq_false hm65)
      rw [h3]; exact (put_u8_len _ _ _).trans hd2_len
  have hd4_len : aU8VecLenTyped d4 = aU8VecLenTyped dst :=
    (copy_payload_loop_len payload src_off d3 (wp + 27 + nseg) payload_len (by omega)).trans hd3_len
  have hout_len_dst : aU8VecLenTyped out = aU8VecLenTyped dst :=
    (put_le32_len d4 (wp + 22) crc).trans hd4_len
  have hget_hdr : ∀ k : Int, k < wp + 27 → k ≠ wp + 22 → k ≠ wp + 23 → k ≠ wp + 24 → k ≠ wp + 25 →
      ogg_checked_get_u8_typed out k = ogg_checked_get_u8_typed d1 k := by
    intro k hk h22 h23 h24 h25
    have s1 : ogg_checked_get_u8_typed out k = ogg_checked_get_u8_typed d4 k :=
      get_u8_put_le32_ne d4 (wp + 22) crc k (by omega)
    have s2 : ogg_checked_get_u8_typed d4 k = ogg_checked_get_u8_typed d3 k :=
      copy_payload_loop_get_out payload src_off d3 (wp + 27 + nseg) payload_len (by omega) k (Or.inl (by omega))
    have s3 : ogg_checked_get_u8_typed d3 k = ogg_checked_get_u8_typed d2 k := by
      by_cases hm65 : payload_len = 65025
      · have h3 : d3 = d2 := dite_eq_left_of_eq_true (eq_true hm65); rw [h3]
      · have h3 : d3 = ogg_checked_put_u8_typed d2 (wp + 27 + full) (Int.fmod payload_len 255) :=
          dite_eq_right_of_eq_false (eq_false hm65)
        rw [h3]; exact get_u8_put_u8_ne d2 (wp + 27 + full) k _ (by rw [show full = payload_len / 255 from hfdiv]; omega)
    have s4 : ogg_checked_get_u8_typed d2 k = ogg_checked_get_u8_typed d1 k :=
      write_lace255_loop_get_out d1 (wp + 27) full (by omega) k (Or.inl (by omega))
    exact s1.trans (s2.trans (s3.trans s4))
  have hget_d0 : ∀ k : Int, wp ≤ k → k < wp + 6 →
      ogg_checked_get_u8_typed out k = ogg_checked_get_u8_typed d0 k := by
    intro k hk0 hk1
    rw [hget_hdr k (by omega) (by omega) (by omega) (by omega) (by omega)]
    dsimp only [d1]
    rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
    repeat rw [get_u8_put_le32_ne _ _ _ _ (by omega)]
  have hb0 : ogg_checked_get_u8_typed out wp = 79 := by
    rw [hget_d0 wp (by omega) (by omega)]; dsimp only [d0]
    repeat rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_u8_put_u8_same _ _ _ (by omega) (by omega) (by omega) (by omega)
  have hb1 : ogg_checked_get_u8_typed out (wp + 1) = 103 := by
    rw [hget_d0 (wp + 1) (by omega) (by omega)]; dsimp only [d0]
    repeat rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_u8_put_u8_same _ _ _ (by omega) (by (repeat rw [put_u8_len]); omega) (by omega) (by omega)
  have hb2 : ogg_checked_get_u8_typed out (wp + 2) = 103 := by
    rw [hget_d0 (wp + 2) (by omega) (by omega)]; dsimp only [d0]
    repeat rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_u8_put_u8_same _ _ _ (by omega) (by (repeat rw [put_u8_len]); omega) (by omega) (by omega)
  have hb3 : ogg_checked_get_u8_typed out (wp + 3) = 83 := by
    rw [hget_d0 (wp + 3) (by omega) (by omega)]; dsimp only [d0]
    repeat rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_u8_put_u8_same _ _ _ (by omega) (by (repeat rw [put_u8_len]); omega) (by omega) (by omega)
  have hb4 : ogg_checked_get_u8_typed out (wp + 4) = 0 := by
    rw [hget_d0 (wp + 4) (by omega) (by omega)]; dsimp only [d0]
    rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_u8_put_u8_same _ _ _ (by omega) (by (repeat rw [put_u8_len]); omega) (by omega) (by omega)
  have hb5 : ogg_checked_get_u8_typed out (wp + 5) = htype := by
    rw [hget_d0 (wp + 5) (by omega) (by omega)]; dsimp only [d0]
    exact get_u8_put_u8_same _ _ _ (by omega) (by (repeat rw [put_u8_len]); omega) (by omega) (by omega)
  have hb26 : ogg_checked_get_u8_typed out (wp + 26) = nseg := by
    rw [hget_hdr (wp + 26) (by omega) (by omega) (by omega) (by omega) (by omega)]; dsimp only [d1]
    exact get_u8_put_u8_same _ _ _ (by omega) (by (repeat rw [put_le32_len]); rw [hd0_len]; omega)
      (by omega) (by omega)
  have hmagic : ogg_checked_oggs_prefix_at_p_typed out wp (wp + out_len) = true := by
    unfold ogg_checked_oggs_prefix_at_p_typed
    simp only [show wp + out_len - wp ≥ 4 by omega, hb0, hb1, hb2, hb3, decide_true, ↓reduceDIte]
  have hfull_eq : full = payload_len / 255 := hfdiv
  have hlace255 : ∀ j : Int, 0 ≤ j → j < full → ogg_checked_get_u8_typed out (wp + 27 + j) = 255 := by
    intro j hj0 hj1
    have s1 : ogg_checked_get_u8_typed out (wp + 27 + j) = ogg_checked_get_u8_typed d4 (wp + 27 + j) :=
      get_u8_put_le32_ne d4 (wp + 22) crc (wp + 27 + j) (by omega)
    have s2 : ogg_checked_get_u8_typed d4 (wp + 27 + j) = ogg_checked_get_u8_typed d3 (wp + 27 + j) :=
      copy_payload_loop_get_out payload src_off d3 (wp + 27 + nseg) payload_len (by omega)
        (wp + 27 + j) (Or.inl (by by_cases hm65 : payload_len = 65025 <;> simp only [nseg, hm65, ↓reduceDIte] <;> omega))
    have s3 : ogg_checked_get_u8_typed d3 (wp + 27 + j) = ogg_checked_get_u8_typed d2 (wp + 27 + j) := by
      by_cases hm65 : payload_len = 65025
      · have h3 : d3 = d2 := dite_eq_left_of_eq_true (eq_true hm65); rw [h3]
      · have h3 : d3 = ogg_checked_put_u8_typed d2 (wp + 27 + full) (Int.fmod payload_len 255) :=
          dite_eq_right_of_eq_false (eq_false hm65)
        rw [h3]; exact get_u8_put_u8_ne d2 (wp + 27 + full) (wp + 27 + j) _ (by omega)
    rw [s1, s2, s3]
    exact write_lace255_loop_get_in d1 (wp + 27) full (by omega) (wp + 27 + j)
      (by omega) (by rw [hd1_len, hfull_eq]; omega) (by omega) (by omega)
  have hlinfo : ogg_checked_scan_lacing_loop_typed out (wp + 27) nseg 0 0 0 (by omega) =
      payload_len * 512 + (if payload_len = 65025 then 0 else 1) * 2 +
        (if payload_len = 65025 then 1 else 0) := by
    by_cases hm65 : payload_len = 65025
    · have hfull255 : full = 255 := by simp only [full, hfdiv, hm65]; decide
      have hnseg255 : nseg = 255 := by simp only [nseg, hm65, ↓reduceDIte]
      have hsc := (ogg_scan_lacing_bounds_and_canonical_universal out (wp + 27) 255 0 0 0 0 (by omega)).2.1
        (fun j hj0 hj1 => hlace255 j hj0 (by omega))
      simp only [hnseg255, hm65, ↓reduceIte] at hsc ⊢
      exact hsc
    · have hnseg_eq : nseg = full + 1 := by simp only [nseg, hm65, ↓reduceDIte]
      have hlast : ogg_checked_get_u8_typed out (wp + 27 + full) = payload_len % 255 := by
        have s1 : ogg_checked_get_u8_typed out (wp + 27 + full) = ogg_checked_get_u8_typed d4 (wp + 27 + full) :=
          get_u8_put_le32_ne d4 (wp + 22) crc (wp + 27 + full) (by omega)
        have s2 : ogg_checked_get_u8_typed d4 (wp + 27 + full) = ogg_checked_get_u8_typed d3 (wp + 27 + full) :=
          copy_payload_loop_get_out payload src_off d3 (wp + 27 + nseg) payload_len (by omega)
            (wp + 27 + full) (Or.inl (by omega))
        have hd3_eq : d3 = ogg_checked_put_u8_typed d2 (wp + 27 + full) (Int.fmod payload_len 255) :=
          dite_eq_right_of_eq_false (eq_false hm65)
        rw [s1, s2, hd3_eq, hfmod]
        exact get_u8_put_u8_same d2 (wp + 27 + full) (payload_len % 255)
          (by omega) (by rw [hd2_len]; omega) (by omega) (by omega)
      have hsc := (ogg_scan_lacing_bounds_and_canonical_universal out (wp + 27) full (payload_len % 255) 0 0 0
        (by omega)).2.2 (by omega) (by omega) hlace255 hlast
      simp only [hnseg_eq, hm65, ↓reduceIte]
      rw [hsc, hfull_eq]; omega
  have hcrc_u32 := ogg_crc32_page_u32 d4 wp out_len hwp0 (by omega) (by rw [hd4_len]; omega)
  have hcrc_eq : ogg_checked_ogg_crc32_page_typed out wp out_len = crc :=
    (ogg_crc32_step_and_zeroed_checksum_universal out d4 wp out_len 0 0).2.2
      hwp0 (by omega) (by rw [hout_len_dst]; omega) (by rw [hd4_len]; omega)
      (fun k _ _ hne => get_u8_put_le32_ne d4 (wp + 22) crc k (by omega))
  have hle_crc : ogg_checked_get_le32_typed out (wp + 22) = crc :=
    get_le32_put_le32 d4 (wp + 22) crc (by omega) (by rw [hd4_len]; omega) hcrc_u32.1 hcrc_u32.2
  have hle_glo : ogg_checked_get_le32_typed out (wp + 6) = gran_lo := by
    have h6 : ∀ j : Int, wp + 6 ≤ j → j < wp + 10 →
        ogg_checked_get_u8_typed out j =
        ogg_checked_get_u8_typed (ogg_checked_put_le32_typed d0 (wp + 6) gran_lo) j := by
      intro j hj0 hj1
      rw [hget_hdr j (by omega) (by omega) (by omega) (by omega) (by omega)]
      dsimp only [d1]
      rw [get_u8_put_u8_ne _ _ _ _ (by omega),
          get_u8_put_le32_ne _ _ _ _ (Or.inl (by omega)),
          get_u8_put_le32_ne _ _ _ _ (Or.inl (by omega)),
          get_u8_put_le32_ne _ _ _ _ (Or.inl (by omega)),
          get_u8_put_le32_ne _ _ _ _ (Or.inl (by omega))]
    unfold ogg_checked_get_le32_typed
    rw [h6 (wp + 6) (by omega) (by omega), h6 (wp + 6 + 1) (by omega) (by omega),
        h6 (wp + 6 + 2) (by omega) (by omega), h6 (wp + 6 + 3) (by omega) (by omega)]
    exact get_le32_put_le32 _ (wp + 6) gran_lo (by omega) (by rw [hd0_len]; omega) hgl0 (by omega)
  have hle_ghi : ogg_checked_get_le32_typed out (wp + 10) = gran_hi := by
    have h10 : ∀ j : Int, wp + 10 ≤ j → j < wp + 14 →
        ogg_checked_get_u8_typed out j =
        ogg_checked_get_u8_typed (ogg_checked_put_le32_typed
          (ogg_checked_put_le32_typed d0 (wp + 6) gran_lo) (wp + 10) gran_hi) j := by
      intro j hj0 hj1
      rw [hget_hdr j (by omega) (by omega) (by omega) (by omega) (by omega)]
      dsimp only [d1]
      rw [get_u8_put_u8_ne _ _ _ _ (by omega),
          get_u8_put_le32_ne _ _ _ _ (Or.inl (by omega)),
          get_u8_put_le32_ne _ _ _ _ (Or.inl (by omega)),
          get_u8_put_le32_ne _ _ _ _ (Or.inl (by omega))]
    unfold ogg_checked_get_le32_typed
    rw [h10 (wp + 10) (by omega) (by omega), h10 (wp + 10 + 1) (by omega) (by omega),
        h10 (wp + 10 + 2) (by omega) (by omega), h10 (wp + 10 + 3) (by omega) (by omega)]
    exact get_le32_put_le32 _ (wp + 10) gran_hi (by omega)
      (by rw [put_le32_len, hd0_len]; omega) hgh0 (by omega)
  have hle_serial : ogg_checked_get_le32_typed out (wp + 14) = serial := by
    have h14 : ∀ j : Int, wp + 14 ≤ j → j < wp + 18 →
        ogg_checked_get_u8_typed out j =
        ogg_checked_get_u8_typed (ogg_checked_put_le32_typed
          (ogg_checked_put_le32_typed (ogg_checked_put_le32_typed d0 (wp + 6) gran_lo)
            (wp + 10) gran_hi) (wp + 14) serial) j := by
      intro j hj0 hj1
      rw [hget_hdr j (by omega) (by omega) (by omega) (by omega) (by omega)]
      dsimp only [d1]
      rw [get_u8_put_u8_ne _ _ _ _ (by omega),
          get_u8_put_le32_ne _ _ _ _ (Or.inl (by omega)),
          get_u8_put_le32_ne _ _ _ _ (Or.inl (by omega))]
    unfold ogg_checked_get_le32_typed
    rw [h14 (wp + 14) (by omega) (by omega), h14 (wp + 14 + 1) (by omega) (by omega),
        h14 (wp + 14 + 2) (by omega) (by omega), h14 (wp + 14 + 3) (by omega) (by omega)]
    exact get_le32_put_le32 _ (wp + 14) serial (by omega)
      (by rw [put_le32_len, put_le32_len, hd0_len]; omega) hsr0 (by omega)
  have hle_seqno : ogg_checked_get_le32_typed out (wp + 18) = seqno := by
    have h18 : ∀ j : Int, wp + 18 ≤ j → j < wp + 22 →
        ogg_checked_get_u8_typed out j =
        ogg_checked_get_u8_typed (ogg_checked_put_le32_typed
          (ogg_checked_put_le32_typed (ogg_checked_put_le32_typed
            (ogg_checked_put_le32_typed d0 (wp + 6) gran_lo) (wp + 10) gran_hi)
            (wp + 14) serial) (wp + 18) seqno) j := by
      intro j hj0 hj1
      rw [hget_hdr j (by omega) (by omega) (by omega) (by omega) (by omega)]
      dsimp only [d1]
      rw [get_u8_put_u8_ne _ _ _ _ (by omega),
          get_u8_put_le32_ne _ _ _ _ (Or.inl (by omega))]
    unfold ogg_checked_get_le32_typed
    rw [h18 (wp + 18) (by omega) (by omega), h18 (wp + 18 + 1) (by omega) (by omega),
        h18 (wp + 18 + 2) (by omega) (by omega), h18 (wp + 18 + 3) (by omega) (by omega)]
    exact get_le32_put_le32 _ (wp + 18) seqno (by omega)
      (by rw [put_le32_len, put_le32_len, put_le32_len, hd0_len]; omega) hsq0 (by omega)
  have hpay_d3 : ∃ d3' : List Int, aU8VecLenTyped d3' = aU8VecLenTyped dst ∧
      ∀ k : Int, wp + 27 + nseg ≤ k →
        ogg_checked_get_u8_typed out k =
          ogg_checked_get_u8_typed
            (ogg_checked_copy_payload_loop_typed payload src_off d3' (wp + 27 + nseg) payload_len (by omega)) k :=
    ⟨d3, hd3_len, fun k hk => get_u8_put_le32_ne d4 (wp + 22) crc k (Or.inr (by omega))⟩
  rw [hout_def]
  exact ⟨hout_eq, hnseg_bounds.1, hnseg_bounds.2, hout_len_dst, hmagic, hb4, hb5, hb26, hlinfo,
         hcrc_eq.trans hle_crc.symm, hle_glo, hle_ghi, hle_serial, hle_seqno, hpay_d3⟩

/-- 18. Canonical single-page BOS+EOS encoder round-trip & byte-for-byte payload identity theorem:
    encoding ANY payload of `0 <= payload_len <= 65024` with `htype = 6` (`BOS | EOS`),
    `seqno = 0`, arbitrary 32-bit `(gran_lo, gran_hi, serial)`, and arbitrary `src_off`/`wp`
    passes `ogg-validate-into` under strict `flags = 14` (`REQUIRE-EOS | SINGLE-STREAM |
    FORBID-CONTINUED`) with exact `end_off = wp + out_len`, all 10 metadata slots verified,
    AND exact payload identity `out[wp + 27 + nseg + i] = payload[src_off + i]` for all `0 <= i < payload_len`. -/
theorem ogg_encode_page_into_roundtrip_universal
    (gran_lo gran_hi serial src_off payload_len wp max_pages max_bytes : Int)
    (payload dst mt : List Int)
    (hgl0 : 0 ≤ gran_lo) (hgl1 : gran_lo ≤ 4294967295)
    (hgh0 : 0 ≤ gran_hi) (hgh1 : gran_hi ≤ 4294967295)
    (hsr0 : 0 ≤ serial) (hsr1 : serial ≤ 4294967295)
    (hso0 : 0 ≤ src_off) (hpl0 : 0 ≤ payload_len) (hpl1 : payload_len ≤ 65024)
    (hsrc : src_off + payload_len ≤ aU8VecLenTyped payload)
    (hwp0 : 0 ≤ wp)
    (hdst : wp + ogg_checked_ogg_encode_page_size_typed payload_len ≤ aU8VecLenTyped dst)
    (hmp0 : 1 ≤ max_pages) (hmp1 : max_pages ≤ 65536)
    (hmb0 : ogg_checked_ogg_encode_page_size_typed payload_len ≤ max_bytes)
    (hmb1 : max_bytes ≤ 1152921504606846975)
    (hm : 10 ≤ aI64VecLenTyped mt) :
    let out_len := ogg_checked_ogg_encode_page_size_typed payload_len
    let nseg := Int.fdiv payload_len 255 + 1
    let out := ogg_checked_ogg_encode_page_into_typed 6 gran_lo gran_hi serial 0
      payload src_off payload_len dst wp
    let res := ogg_checked_ogg_validate_into_typed out wp out_len 14 max_pages max_bytes mt
    ogg_checked_ogg_meta_rc_typed res = wp + out_len ∧
    aI64VecRefTyped res 1 = 1 ∧
    aI64VecRefTyped res 2 = 1 ∧
    aI64VecRefTyped res 3 = payload_len ∧
    aI64VecRefTyped res 4 = serial ∧
    aI64VecRefTyped res 5 = 0 ∧
    aI64VecRefTyped res 6 = 1 ∧
    aI64VecRefTyped res 7 = 1 ∧
    aI64VecRefTyped res 8 = 0 ∧
    aI64VecRefTyped res 9 = 6 ∧
    ogg_checked_ogg_validate_typed out wp out_len 14 max_pages max_bytes = wp + out_len ∧
    ogg_checked_ogg_valid_p_typed out wp out_len 14 max_pages max_bytes = true ∧
    (∀ i : Int, 0 ≤ i → i < payload_len →
      ogg_checked_get_u8_typed out (wp + 27 + nseg + i) =
        ogg_checked_get_u8_typed payload (src_off + i)) := by
  dsimp only
  have hdst_nonneg := u8Len_nonneg dst
  have hne65 : payload_len ≠ 65025 := by omega
  have hf := encode_page_into_fields 6 gran_lo gran_hi serial 0 src_off payload_len wp
    payload dst (by omega) (by omega) (by decide) (fun h => absurd h hne65)
    hgl0 hgl1 hgh0 hgh1 hsr0 hsr1 (by omega) (by omega) hso0 hpl0 (by omega) hsrc hwp0 hdst
  dsimp only at hf
  simp only [hne65, ↓reduceDIte, ↓reduceIte] at hf
  rcases hf with ⟨hout_eq, hnseg1, hnseg255, hout_len_dst, hmagic, hb4, hb5, hb26, hlinfo,
                  hcrc_eq, _hle_glo, _hle_ghi, hle_serial, hle_seqno, hpay_d3⟩
  have hcopy_in : ∀ (sp : Int) (d : List Int) (dp rem : Int) (hrem : rem ≥ 0) (i : Int),
      0 ≤ dp → dp + rem ≤ aU8VecLenTyped d → 0 ≤ i → i < rem →
      ogg_checked_get_u8_typed (ogg_checked_copy_payload_loop_typed payload sp d dp rem hrem) (dp + i) =
        ogg_checked_get_u8_typed payload (sp + i) := by
    intro sp d dp rem hrem i
    fun_induction ogg_checked_copy_payload_loop_typed payload sp d dp rem hrem generalizing i
    · intro _ _ _ _; omega
    · rename_i sp' dst' wp' rem' hrem' hpos ih
      intro hdp0 hdp1 hi0 hi1
      by_cases hi : i = 0
      · subst hi
        have hb := get_u8_bounds payload sp'
        rw [Int.add_zero, Int.add_zero,
            copy_payload_loop_get_out _ _ _ _ _ _ wp' (Or.inl (by omega)),
            get_u8_put_u8_same _ _ _ (by omega) (by omega) hb.1 hb.2]
      · have h := ih (i - 1) (by omega) (by rw [put_u8_len]; omega) (by omega) (by omega)
        rw [show wp' + 1 + (i - 1) = wp' + i by omega,
            show sp' + 1 + (i - 1) = sp' + i by omega] at h
        exact h
  have hpay_id : ∀ i : Int, 0 ≤ i → i < payload_len →
      ogg_checked_get_u8_typed
        (ogg_checked_ogg_encode_page_into_typed 6 gran_lo gran_hi serial 0
          payload src_off payload_len dst wp)
        (wp + 27 + (Int.fdiv payload_len 255 + 1) + i) =
        ogg_checked_get_u8_typed payload (src_off + i) := by
    rcases hpay_d3 with ⟨d3, hd3_len, hd3_eq⟩
    intro i hi0 hi1
    rw [hd3_eq _ (by omega)]
    exact hcopy_in src_off d3 (wp + 27 + (Int.fdiv payload_len 255 + 1)) payload_len (by omega)
      i (by omega) (by rw [hd3_len]; omega) hi0 hi1
  generalize h_out : ogg_checked_ogg_encode_page_into_typed 6 gran_lo gran_hi serial 0
      payload src_off payload_len dst wp = out at *
  generalize h_ol : ogg_checked_ogg_encode_page_size_typed payload_len = out_len at *
  let nseg := Int.fdiv payload_len 255 + 1
  have hbody_eq : aFxShrInt (ogg_checked_scan_lacing_loop_typed out (wp + 27) nseg 0 0 0 (by omega)) 9 =
      payload_len := by
    rw [hlinfo]
    have h := aFxShrInt_eq_div (payload_len * 512 + 1 * 2 + 0) 9
      (by omega) (by unfold aFxHalf; omega) (by omega)
    rw [show (9 : Int) = Int.ofNat 9 from rfl, h]; omega
  have hpkts_eq : aFxAndInt (aFxShrInt (ogg_checked_scan_lacing_loop_typed out (wp + 27) nseg 0 0 0 (by omega)) 1) 255 =
      1 := by
    rw [hlinfo]
    have h := aFxShrInt_eq_div (payload_len * 512 + 1 * 2 + 0) 1
      (by omega) (by unfold aFxHalf; omega) (by omega)
    change aFxAndInt (aFxShrInt _ (Int.ofNat 1)) 255 = _
    rw [h, aFxAndInt_255_eq_mod _ (by omega) (by unfold aFxHalf; omega)]; omega
  have hlast255_eq : aFxAndInt (ogg_checked_scan_lacing_loop_typed out (wp + 27) nseg 0 0 0 (by omega)) 1 =
      0 := by
    rw [hlinfo, aFxAndInt_1_eq_mod2 _ (by omega) (by unfold aFxHalf; omega)]; omega
  have hrules : ogg_checked_check_page_rules_typed 14 0 6 nseg 1 0 serial 0 0 0
      (ogg_checked_get_le32_typed out (wp + 10)) (ogg_checked_get_le32_typed out (wp + 6)) 0 0 = 0 := by
    have h := ogg_check_page_rules_granule_minus10_and_ok_universal 14 0 6 nseg 1 0 serial 0 0 0
      (ogg_checked_get_le32_typed out (wp + 10)) (ogg_checked_get_le32_typed out (wp + 6)) 0 0
      (by decide) (by decide) (by decide) (by decide) (by decide) (fun hx => by omega)
      (by decide) (fun hx => by omega) (by decide) (fun hx => by omega)
      (by decide) (fun hx => by omega)
    rw [h]
    have hg0 : (!(decide (aFxAndInt 0 16 = 0))) = false := by decide
    rw [hg0]
    simp only [show (1 : Int) ≠ 0 by omega, Bool.false_eq_true, false_and, and_false, or_self, ↓reduceIte]
  have hone : ogg_checked_validate_one_page_typed out wp (wp + out_len) 14 max_pages max_bytes
      0 0 0 0 0 0 = out_len * 512 + 1 * 2 + 0 := by
    unfold ogg_checked_validate_one_page_typed
    dsimp only [nseg] at hbody_eq hpkts_eq hlast255_eq hrules
    have hnseg_cond : ((decide (Int.fdiv payload_len 255 + 1 < 0)) ||
                       (decide (27 + (Int.fdiv payload_len 255 + 1) > wp + out_len - wp))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [show ¬ (wp + out_len - wp < 27) by omega, hmagic, Bool.not_true, Bool.false_eq_true,
               hb4, hb5, hb26, show aFxAndInt 6 248 = 0 by decide, decide_true,
               hnseg_cond, hbody_eq, hpkts_eq, hlast255_eq,
               show 27 + (Int.fdiv payload_len 255 + 1) + payload_len = out_len from hout_eq.symm,
               show ¬ (out_len > wp + out_len - wp) by omega,
               show ¬ ((0 : Int) ≥ max_pages) by omega,
               show ¬ (out_len > max_bytes - 0) by omega,
               hcrc_eq, hle_serial, hle_seqno, hrules,
               show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte]
  have hval_into : ∀ m : List Int, 10 ≤ aI64VecLenTyped m →
      ogg_checked_ogg_validate_into_typed out wp out_len 14 max_pages max_bytes m =
      ogg_checked_meta_write_typed m (wp + out_len) 1 1 payload_len serial 0 1 1 0 6 := by
    intro m hm'
    unfold ogg_checked_ogg_validate_into_typed
    have hsp : ogg_checked_check_span_typed (aU8VecLenTyped out) wp out_len = true :=
      (check_span_iff _ _ _).mpr ⟨by rw [hout_len_dst]; exact hdst_nonneg, hwp0,
        by rw [hout_len_dst]; omega, by omega, by rw [hout_len_dst]; omega⟩
    simp only [show ¬ (aI64VecLenTyped m < 10) by omega, hsp, Bool.not_true, Bool.false_eq_true,
               show ogg_checked_ogg_flags_valid_p_typed 14 = true by decide,
               show ¬ (max_pages < 1) by omega, show ¬ (max_pages > 65536) by omega,
               show ¬ (max_bytes < 1) by omega,
               show ¬ (max_bytes > ogg_checked_max_fixnum_typed) by
                 unfold ogg_checked_max_fixnum_typed; omega,
               decide_false, ↓reduceDIte]
    rw [ogg_checked_validate_pages_loop_typed]
    have hstop0 : ogg_checked_loop_stop_rc_typed out wp (wp + out_len) 14 0 0 = 0 :=
      (ogg_loop_stop_and_finish_stream_universal out m wp (wp + out_len) 14 0 0 0 0 0 0 0 0 0).1 (by omega)
    simp only [hstop0, show ¬ ((0 : Int) > 0) by omega, show ¬ ((0 : Int) < 0) by omega,
               show ¬ (max_pages + 1 ≤ 0) by omega, Int.sub_self, hone,
               show ¬ (out_len * 512 + 1 * 2 + 0 < 0) by omega, ↓reduceDIte]
    have hr_pl : aFxShrInt (out_len * 512 + 1 * 2 + 0) 9 = out_len := by
      have h := aFxShrInt_eq_div (out_len * 512 + 1 * 2 + 0) 9
        (by omega) (by unfold aFxHalf; omega) (by omega)
      change aFxShrInt _ (Int.ofNat 9) = _
      rw [h]; omega
    have hr_pk : aFxAndInt (aFxShrInt (out_len * 512 + 1 * 2 + 0) 1) 255 = 1 := by
      have h := aFxShrInt_eq_div (out_len * 512 + 1 * 2 + 0) 1
        (by omega) (by unfold aFxHalf; omega) (by omega)
      change aFxAndInt (aFxShrInt _ (Int.ofNat 1)) 255 = _
      rw [h, aFxAndInt_255_eq_mod _ (by omega) (by unfold aFxHalf; omega)]; omega
    have hr_l2 : aFxAndInt (out_len * 512 + 1 * 2 + 0) 1 = 0 := by
      rw [aFxAndInt_1_eq_mod2 _ (by omega) (by unfold aFxHalf; omega)]; omega
    simp only [hr_pl, hr_pk, hr_l2, hb5, hb26, hle_serial, hle_seqno,
               show out_len - 27 - (Int.fdiv payload_len 255 + 1) = payload_len by omega,
               show (0 : Int) + 1 = 1 from rfl,
               show (0 : Int) + payload_len = payload_len from Int.zero_add _,
               show ogg_checked_pick_i64_typed (decide ((0 : Int) = 0)) serial 0 = serial from rfl,
               show ogg_checked_pick_i64_typed (decide True) serial 0 = serial from rfl,
               show ogg_checked_bit_one_typed 6 2 = 1 by decide,
               show ogg_checked_bit_one_typed 6 4 = 1 by decide,
               show ogg_checked_bit_one_typed 6 1 = 0 by decide,
               Int.zero_add]
    rw [ogg_checked_validate_pages_loop_typed]
    have hstop1 : ogg_checked_loop_stop_rc_typed out (wp + out_len) (wp + out_len) 14 1 1 = 1 :=
      (ogg_loop_stop_and_finish_stream_universal out m (wp + out_len) (wp + out_len) 14 1 0 0 0 0 0 1 0 0).2.1
        (by omega) rfl
    simp only [hstop1, show (1 : Int) > 0 by omega, ↓reduceDIte]
    have hst_eq : ogg_checked_next_st_bits_typed 0 6 (Int.fdiv payload_len 255 + 1) 0
        (ogg_checked_granule_unset_p_typed (ogg_checked_get_le32_typed out (wp + 10))
          (ogg_checked_get_le32_typed out (wp + 6))) =
        if ogg_checked_granule_unset_p_typed (ogg_checked_get_le32_typed out (wp + 10))
          (ogg_checked_get_le32_typed out (wp + 6)) = true then 6 else 22 := by
      unfold ogg_checked_next_st_bits_typed
      simp only [show ¬ (Int.fdiv payload_len 255 + 1 = 0) by omega, show ¬ ((0 : Int) = 1) by omega,
                 ↓reduceDIte]
      cases ogg_checked_granule_unset_p_typed (ogg_checked_get_le32_typed out (wp + 10))
          (ogg_checked_get_le32_typed out (wp + 6)) <;> decide
    have hst8 : aFxAndInt (ogg_checked_next_st_bits_typed 0 6 (Int.fdiv payload_len 255 + 1) 0
        (ogg_checked_granule_unset_p_typed (ogg_checked_get_le32_typed out (wp + 10))
          (ogg_checked_get_le32_typed out (wp + 6)))) 8 = 0 := by
      rw [hst_eq]; split <;> decide
    have hst7 : aFxAndInt (ogg_checked_next_st_bits_typed 0 6 (Int.fdiv payload_len 255 + 1) 0
        (ogg_checked_granule_unset_p_typed (ogg_checked_get_le32_typed out (wp + 10))
          (ogg_checked_get_le32_typed out (wp + 6)))) 7 = 6 := by
      rw [hst_eq]; split <;> decide
    rw [(ogg_loop_stop_and_finish_stream_universal out m (wp + out_len) (wp + out_len) 14 1
          1 payload_len serial 0 1 1 0 _).2.2.2.2.2.2
          (Or.inr ⟨by omega, by omega, hst8⟩), hst7]
  have hres := hval_into mt hm
  have hval_rc : ogg_checked_ogg_validate_typed out wp out_len 14 max_pages max_bytes = wp + out_len := by
    unfold ogg_checked_ogg_validate_typed
    rw [hval_into ogg_checked_ogg_meta_new_typed (by decide)]
    exact meta_write_rc _ (by decide) _ _ _ _ _ _ _ _ _ _
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hval_rc, ?_, hpay_id⟩
  · rw [hres]; exact meta_write_rc mt hm _ _ _ _ _ _ _ _ _ _
  · rw [hres]; exact meta_write_ref mt hm _ _ _ _ _ _ _ _ _ _ 1 (by omega) (by omega)
  · rw [hres]; exact meta_write_ref mt hm _ _ _ _ _ _ _ _ _ _ 2 (by omega) (by omega)
  · rw [hres]; exact meta_write_ref mt hm _ _ _ _ _ _ _ _ _ _ 3 (by omega) (by omega)
  · rw [hres]; exact meta_write_ref mt hm _ _ _ _ _ _ _ _ _ _ 4 (by omega) (by omega)
  · rw [hres]; exact meta_write_ref mt hm _ _ _ _ _ _ _ _ _ _ 5 (by omega) (by omega)
  · rw [hres]; exact meta_write_ref mt hm _ _ _ _ _ _ _ _ _ _ 6 (by omega) (by omega)
  · rw [hres]; exact meta_write_ref mt hm _ _ _ _ _ _ _ _ _ _ 7 (by omega) (by omega)
  · rw [hres]; exact meta_write_ref mt hm _ _ _ _ _ _ _ _ _ _ 8 (by omega) (by omega)
  · rw [hres]; exact meta_write_ref mt hm _ _ _ _ _ _ _ _ _ _ 9 (by omega) (by omega)
  · unfold ogg_checked_ogg_valid_p_typed; rw [hval_rc]; simp only [decide_eq_true_eq]; omega

/-- 19. Convenience wrappers (`ogg-valid?`, `ogg-encode-page`) and `ogg-err-msg` diagnostics
    covering all 12 error codes `-1..-12` plus default fallback. -/
theorem ogg_encode_page_wrapper_and_err_msg_universal (buf payload : List Int)
    (off len flags max_pages max_bytes htype gran_lo gran_hi serial seqno : Int) :
    (ogg_checked_ogg_valid_p_typed buf off len flags max_pages max_bytes = true ↔
      ogg_checked_ogg_validate_typed buf off len flags max_pages max_bytes > 0) ∧
    (0 ≤ htype → htype ≤ 7 → aFxAndInt htype 3 ≠ 3 →
      (aU8VecLenTyped payload = 65025 →
        aFxAndInt htype 4 = 0 ∧ ogg_checked_granule_unset_p_typed gran_hi gran_lo = true) →
      0 ≤ gran_lo → gran_lo ≤ 4294967295 →
      0 ≤ gran_hi → gran_hi ≤ 4294967295 →
      0 ≤ serial → serial ≤ 4294967295 →
      0 ≤ seqno → seqno ≤ 4294967295 →
      aU8VecLenTyped payload ≤ 65025 →
      aU8VecLenTyped (ogg_checked_ogg_encode_page_typed htype gran_lo gran_hi serial seqno payload) =
        ogg_checked_ogg_encode_page_size_typed (aU8VecLenTyped payload)) ∧
    ((∀ e : Fin 12,
      (ogg_checked_ogg_err_msg_typed (-(Int.ofNat (e.val + 1)))).length > 0 ∧
      ogg_checked_ogg_err_msg_typed (-(Int.ofNat (e.val + 1))) ≠ ogg_checked_ogg_err_msg_typed 0) ∧
      (ogg_checked_ogg_err_msg_typed 0).length > 0) := by
  refine ⟨?_, ?_, ?_⟩
  · unfold ogg_checked_ogg_valid_p_typed
    simp only [decide_eq_true_eq]
  · intro hh0 hh1 hbc h65 gl0 gl1 gh0 gh1 sr0 sr1 sq0 sq1 hpl1
    have hpl0 := u8Len_nonneg payload
    have hsz_formula := (ogg_encode_page_size_and_check_universal 0 0 0 0 0 0 0
      (aU8VecLenTyped payload) 0 0).1
    have hsz_val : ogg_checked_ogg_encode_page_size_typed (aU8VecLenTyped payload) =
        27 + (if aU8VecLenTyped payload = 65025 then 255
              else Int.fdiv (aU8VecLenTyped payload) 255 + 1) + aU8VecLenTyped payload := by
      rw [hsz_formula]
      simp only [show ¬ (aU8VecLenTyped payload < 0 ∨ aU8VecLenTyped payload > 65025) by omega, ↓reduceIte]
    have hfdiv : Int.fdiv (aU8VecLenTyped payload) 255 = aU8VecLenTyped payload / 255 :=
      Int.fdiv_eq_ediv_of_nonneg (aU8VecLenTyped payload) (by omega)
    have hsz_bounds : 28 ≤ ogg_checked_ogg_encode_page_size_typed (aU8VecLenTyped payload) ∧
                      ogg_checked_ogg_encode_page_size_typed (aU8VecLenTyped payload) ≤ 65307 := by
      rw [hsz_val, hfdiv]; split <;> omega
    have hchk : ogg_checked_ogg_encode_page_check_typed htype gran_lo gran_hi serial seqno
        (aU8VecLenTyped payload) 0 (aU8VecLenTyped payload)
        (ogg_checked_ogg_encode_page_size_typed (aU8VecLenTyped payload)) 0 =
        ogg_checked_ogg_encode_page_size_typed (aU8VecLenTyped payload) := by
      rw [(ogg_encode_page_size_and_check_universal htype gran_lo gran_hi serial seqno
            (aU8VecLenTyped payload) 0 (aU8VecLenTyped payload)
            (ogg_checked_ogg_encode_page_size_typed (aU8VecLenTyped payload)) 0).2.2
            hpl0 hpl1 hh0 hh1 gl0 gl1 gh0 gh1 sr0 sr1 sq0 sq1 hpl0 (by omega) (by omega)
            (by omega) (by omega) (by omega)]
      have hno12 : ¬ (aFxAndInt htype 3 = 3 ∨
          (aU8VecLenTyped payload = 65025 ∧
           (aFxAndInt htype 4 ≠ 0 ∨ ogg_checked_granule_unset_p_typed gran_hi gran_lo = false)) ∨
          ogg_checked_ogg_encode_page_size_typed (aU8VecLenTyped payload) - 0 <
            ogg_checked_ogg_encode_page_size_typed (aU8VecLenTyped payload)) := by
        rintro (h1 | ⟨h1, h2 | h2⟩ | h1)
        · exact hbc h1
        · exact h2 (h65 h1).1
        · rw [(h65 h1).2] at h2; cases h2
        · omega
      simp only [hno12, ↓reduceIte]
    unfold ogg_checked_ogg_encode_page_typed
    simp only [hchk, show ((decide (ogg_checked_ogg_encode_page_size_typed (aU8VecLenTyped payload) < 0)) ||
                           (decide (ogg_checked_ogg_encode_page_size_typed (aU8VecLenTyped payload) > 65307))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, ↓reduceDIte]
    have hmk_len : aU8VecLenTyped (aU8VecMakeTyped
        (ogg_checked_ogg_encode_page_size_typed (aU8VecLenTyped payload)) 0) =
        ogg_checked_ogg_encode_page_size_typed (aU8VecLenTyped payload) :=
      u8Make_len _ 0 (by omega)
    have hcan := (ogg_encode_page_into_error_untouched_and_canary_universal
      htype gran_lo gran_hi serial seqno 0 (aU8VecLenTyped payload) 0 payload
      (aU8VecMakeTyped (ogg_checked_ogg_encode_page_size_typed (aU8VecLenTyped payload)) 0)).2
    rw [hmk_len, hchk] at hcan
    exact (hcan (by omega)).1
  · refine ⟨fun e => ?_, by decide⟩
    revert e; decide

/-! ## Section 4: Concrete Witnesses (20..24) -/

private noncomputable def witnessDst40Buf : List Int :=
  sparseBuf 40 (fun _ => 170)

private noncomputable def witnessOpusPayload : List Int :=
  sparseBuf 4 (fun k => if k = 0 then 79 else if k = 1 then 112 else if k = 2 then 117 else 115)

private noncomputable def witnessZero28Buf : List Int :=
  sparseBuf 28 (fun _ => 0)

private def badVerFn (k : Nat) : Int :=
  if k = 0 then 79 else if k = 1 then 103 else if k = 2 then 103 else if k = 3 then 83
  else if k = 4 then 1 else 0

private noncomputable def witnessBadVer28Buf : List Int :=
  sparseBuf 28 badVerFn

private def badHtypeFn (k : Nat) : Int :=
  if k = 0 then 79 else if k = 1 then 103 else if k = 2 then 103 else if k = 3 then 83
  else if k = 5 then 8 else 0

private noncomputable def witnessBadHtype28Buf : List Int :=
  sparseBuf 28 badHtypeFn

private def truncSegFn (k : Nat) : Int :=
  if k = 0 then 79 else if k = 1 then 103 else if k = 2 then 103 else if k = 3 then 83
  else if k = 5 then 6 else if k = 26 then 2 else 0

private noncomputable def witnessTruncSeg28Buf : List Int :=
  sparseBuf 28 truncSegFn

private def validHdr28Fn (k : Nat) : Int :=
  if k = 0 then 79 else if k = 1 then 103 else if k = 2 then 103 else if k = 3 then 83
  else if k = 5 then 6 else if k = 26 then 1 else 0

private noncomputable def witnessValidHdr28Buf : List Int :=
  sparseBuf 28 validHdr28Fn

private theorem validate_page0_fail (buf : List Int) (off len flags max_pages max_bytes err : Int)
    (hoff : 0 ≤ off) (hlen : 0 ≤ len) (hb : off + len ≤ aU8VecLenTyped buf)
    (hf0 : 0 ≤ flags) (hf1 : flags ≤ 15)
    (hmp0 : 1 ≤ max_pages) (hmp1 : max_pages ≤ 65536)
    (hmb0 : 1 ≤ max_bytes) (hmb1 : max_bytes ≤ 1152921504606846975)
    (herr : err < 0)
    (hone : ogg_checked_validate_one_page_typed buf off (off + len) flags max_pages max_bytes
              0 0 0 0 0 0 = err) :
    ogg_checked_ogg_validate_typed buf off len flags max_pages max_bytes = err := by
  have hn := u8Len_nonneg buf
  have hsp : ogg_checked_check_span_typed (aU8VecLenTyped buf) off len = true :=
    (check_span_iff _ _ _).mpr ⟨hn, hoff, by omega, hlen, by omega⟩
  have hfv : ogg_checked_ogg_flags_valid_p_typed flags = true :=
    (ogg_flags_and_constants_universal flags).2.2.2.2.2.1.mpr ⟨hf0, hf1⟩
  unfold ogg_checked_ogg_validate_typed ogg_checked_ogg_validate_into_typed
  simp only [show ¬ (aI64VecLenTyped ogg_checked_ogg_meta_new_typed < 10) by decide,
             hsp, hfv, Bool.not_true, Bool.false_eq_true,
             show ¬ (max_pages < 1) by omega, show ¬ (max_pages > 65536) by omega,
             show ¬ (max_bytes < 1) by omega,
             show ¬ (max_bytes > ogg_checked_max_fixnum_typed) by
               unfold ogg_checked_max_fixnum_typed; omega,
             decide_false, ↓reduceDIte]
  rw [ogg_checked_validate_pages_loop_typed]
  have hstop : ogg_checked_loop_stop_rc_typed buf off (off + len) flags 0 0 = 0 :=
    (ogg_loop_stop_and_finish_stream_universal buf ogg_checked_ogg_meta_new_typed
      off (off + len) flags 0 0 0 0 0 0 0 0 0).1 (by omega)
  simp only [hstop, show ¬ ((0 : Int) > 0) by omega, show ¬ ((0 : Int) < 0) by omega,
             show ¬ (max_pages + 1 ≤ 0) by omega, Int.sub_self, hone, herr, ↓reduceDIte]
  exact meta_fail_rc_typed _ err (by decide)

/-- 20. Concrete Ogg MSB-first CRC-32 (`0x04C11DB7`, init `0`, xorout `0`) witness:
    `"123456789"` hashes to `0x89A1897F` (`2309065087`), and modifying checksum bytes
    `22..25` leaves `ogg-crc32-page` invariant. -/
theorem witness_crc32_ogg_123456789 :
    let c := [49, 50, 51, 52, 53, 54, 55, 56, 57].foldl ogg_checked_ogg_crc32_step_typed 0
    c = 2309065087 ∧
    (let p := ogg_checked_ogg_encode_page_into_typed 6 1000 0 287454020 0
       witnessOpusPayload 0 4 witnessDst40Buf 2
     ogg_checked_ogg_crc32_page_typed (ogg_checked_put_le32_typed p 24 0) 2 32 =
       ogg_checked_ogg_crc32_page_typed p 2 32) := by
  refine ⟨?_, ?_⟩
  · have h1 : ogg_checked_ogg_crc32_step_typed 0 49 = 3505614887 := by decide
    have h2 : ogg_checked_ogg_crc32_step_typed 3505614887 50 = 1062943255 := by decide
    have h3 : ogg_checked_ogg_crc32_step_typed 1062943255 51 = 1849068644 := by decide
    have h4 : ogg_checked_ogg_crc32_step_typed 1849068644 52 = 1636899281 := by decide
    have h5 : ogg_checked_ogg_crc32_step_typed 1636899281 53 = 4203351259 := by decide
    have h6 : ogg_checked_ogg_crc32_step_typed 4203351259 54 = 3800748285 := by decide
    have h7 : ogg_checked_ogg_crc32_step_typed 3800748285 55 = 2358173058 := by decide
    have h8 : ogg_checked_ogg_crc32_step_typed 2358173058 56 = 552040866 := by decide
    have h9 : ogg_checked_ogg_crc32_step_typed 552040866 57 = 2309065087 := by decide
    simp only [List.foldl, h1, h2, h3, h4, h5, h6, h7, h8, h9]
  · have hdst40 : aU8VecLenTyped witnessDst40Buf = 40 := sparseBuf_len 40 _
    have hsrc4 : aU8VecLenTyped witnessOpusPayload = 4 := sparseBuf_len 4 _
    have hcan := (ogg_encode_page_into_error_untouched_and_canary_universal
      6 1000 0 287454020 0 0 4 2 witnessOpusPayload witnessDst40Buf).2
    have hchk : ogg_checked_ogg_encode_page_check_typed 6 1000 0 287454020 0 4 0 4 40 2 = 32 := by decide
    rw [hsrc4, hdst40, hchk] at hcan
    have hplen : aU8VecLenTyped (ogg_checked_ogg_encode_page_into_typed 6 1000 0 287454020 0
        witnessOpusPayload 0 4 witnessDst40Buf 2) = 40 := (hcan (by omega)).1
    exact (ogg_crc32_step_and_zeroed_checksum_universal _ _ 2 32 0 0).2.2
      (by omega) (by omega) (by rw [put_le32_len, hplen]; omega) (by rw [hplen]; omega)
      (fun k _ _ hne => get_u8_put_le32_ne _ 24 0 k (by omega))

private noncomputable def witnessZero65025Buf : List Int :=
  sparseBuf 65025 (fun _ => 0)

private noncomputable def witnessDst65339Buf : List Int :=
  sparseBuf 65339 (fun _ => 170)

/-- 21. Concrete single-page BOS+EOS encoder round-trip + `0xAA` canary preservation +
    `65025`-byte non-EOS (`htype = 2`, `granule = -1`) round-trip witness:
    encoding 4-byte `"Opus"` at `wp = 2` into a 40-byte `0xAA`-filled buffer produces `out_len = 32`,
    preserves `0xAA` at `0, 1, 34, 39`, preserves exact payload bytes, and passes strict `flags = 14`;
    encoding `65025` bytes with `htype = 2` (BOS, non-EOS) and `granule = -1` (`0xFFFFFFFFFFFFFFFF`)
    produces `out_len = 65307` and passes `flags = 12` (`SINGLE-STREAM | FORBID-CONTINUED`) with
    `pages = 1, packets = 0, total_body = 65025`. -/
theorem witness_encode_page_roundtrip_and_canary :
    (let out := ogg_checked_ogg_encode_page_into_typed 6 1000 0 287454020 0
       witnessOpusPayload 0 4 witnessDst40Buf 2
     let res := ogg_checked_ogg_validate_into_typed out 2 32 14 16 1024 ogg_checked_ogg_meta_new_typed
     ogg_checked_ogg_meta_rc_typed res = 34 ∧
     aI64VecRefTyped res 1 = 1 ∧ aI64VecRefTyped res 2 = 1 ∧ aI64VecRefTyped res 3 = 4 ∧
     aI64VecRefTyped res 4 = 287454020 ∧ aI64VecRefTyped res 5 = 0 ∧
     aI64VecRefTyped res 6 = 1 ∧ aI64VecRefTyped res 7 = 1 ∧
     aI64VecRefTyped res 8 = 0 ∧ aI64VecRefTyped res 9 = 6 ∧
     ogg_checked_ogg_valid_p_typed out 2 32 14 16 1024 = true ∧
     ogg_checked_get_u8_typed out 0 = 170 ∧ ogg_checked_get_u8_typed out 1 = 170 ∧
     ogg_checked_get_u8_typed out 34 = 170 ∧ ogg_checked_get_u8_typed out 39 = 170) ∧
    (let out65 := ogg_checked_ogg_encode_page_into_typed 2 4294967295 4294967295 7 0
       witnessZero65025Buf 0 65025 witnessDst65339Buf 0
     let res65 := ogg_checked_ogg_validate_into_typed out65 0 65307 12 16 100000 ogg_checked_ogg_meta_new_typed
     ogg_checked_ogg_meta_rc_typed res65 = 65307 ∧
     aI64VecRefTyped res65 1 = 1 ∧ aI64VecRefTyped res65 2 = 0 ∧
     aI64VecRefTyped res65 3 = 65025 ∧ aI64VecRefTyped res65 9 = 2) := by
  constructor
  · have hdst40 : aU8VecLenTyped witnessDst40Buf = 40 := sparseBuf_len 40 _
    have hsrc4 : aU8VecLenTyped witnessOpusPayload = 4 := sparseBuf_len 4 _
    have hsz4 : ogg_checked_ogg_encode_page_size_typed 4 = 32 := by decide
    have hrt := ogg_encode_page_into_roundtrip_universal 1000 0 287454020 0 4 2 16 1024
      witnessOpusPayload witnessDst40Buf ogg_checked_ogg_meta_new_typed
      (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
      (by omega) (by omega) (by omega) (by rw [hsrc4]; omega)
      (by omega) (by rw [hdst40, hsz4]; omega) (by omega) (by omega)
      (by rw [hsz4]; omega) (by omega) (by decide)
    dsimp only at hrt
    rw [hsz4] at hrt
    have hcan := (ogg_encode_page_into_error_untouched_and_canary_universal
      6 1000 0 287454020 0 0 4 2 witnessOpusPayload witnessDst40Buf).2
    have hchk : ogg_checked_ogg_encode_page_check_typed 6 1000 0 287454020 0 4 0 4 40 2 = 32 := by decide
    rw [hsrc4, hdst40, hchk] at hcan
    have hout_c := (hcan (by omega)).2
    refine ⟨hrt.1, hrt.2.1, hrt.2.2.1, hrt.2.2.2.1, hrt.2.2.2.2.1, hrt.2.2.2.2.2.1,
            hrt.2.2.2.2.2.2.1, hrt.2.2.2.2.2.2.2.1, hrt.2.2.2.2.2.2.2.2.1, hrt.2.2.2.2.2.2.2.2.2.1,
            hrt.2.2.2.2.2.2.2.2.2.2.2.1, ?_, ?_, ?_, ?_⟩
    · rw [hout_c 0 (Or.inl (by omega))]; exact sparseBuf_get 40 _ 0 (by omega) (by omega) (by omega) (by omega)
    · rw [hout_c 1 (Or.inl (by omega))]; exact sparseBuf_get 40 _ 1 (by omega) (by omega) (by omega) (by omega)
    · rw [hout_c 34 (Or.inr (by omega))]; exact sparseBuf_get 40 _ 34 (by omega) (by omega) (by omega) (by omega)
    · rw [hout_c 39 (Or.inr (by omega))]; exact sparseBuf_get 40 _ 39 (by omega) (by omega) (by omega) (by omega)
  · dsimp only
    have hdst : aU8VecLenTyped witnessDst65339Buf = 65339 := sparseBuf_len 65339 _
    have hsrc : aU8VecLenTyped witnessZero65025Buf = 65025 := sparseBuf_len 65025 _
    have hsz65 : ogg_checked_ogg_encode_page_size_typed 65025 = 65307 := by decide
    have hf := encode_page_into_fields 2 4294967295 4294967295 7 0 0 65025 0
      witnessZero65025Buf witnessDst65339Buf (by omega) (by omega) (by decide)
      (fun _ => ⟨by decide, by decide⟩) (by omega) (by omega) (by omega) (by omega)
      (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
      (by rw [hsrc]; omega) (by omega) (by rw [hdst, hsz65]; omega)
    dsimp only at hf
    simp only [hsz65, ↓reduceDIte, ↓reduceIte, Int.zero_add] at hf
    rcases hf with ⟨_, _, _, hout_len, hmagic, hb4, hb5, hb26, hlinfo,
                    hcrc_eq, hle_glo, hle_ghi, hle_serial, hle_seqno, _⟩
    generalize h_out : ogg_checked_ogg_encode_page_into_typed 2 4294967295 4294967295 7 0
      witnessZero65025Buf 0 65025 witnessDst65339Buf 0 = out at *
    have hbody_eq : aFxShrInt (ogg_checked_scan_lacing_loop_typed out 27 255 0 0 0 (by omega)) 9 = 65025 := by
      rw [hlinfo]; decide
    have hpkts_eq : aFxAndInt (aFxShrInt (ogg_checked_scan_lacing_loop_typed out 27 255 0 0 0 (by omega)) 1) 255 = 0 := by
      rw [hlinfo]; decide
    have hlast_eq : aFxAndInt (ogg_checked_scan_lacing_loop_typed out 27 255 0 0 0 (by omega)) 1 = 1 := by
      rw [hlinfo]; decide
    have hone : ogg_checked_validate_one_page_typed out 0 65307 12 16 100000 0 0 0 0 0 0 =
        65307 * 512 + 0 * 2 + 1 := by
      unfold ogg_checked_validate_one_page_typed
      simp only [Int.zero_add, Int.sub_zero, hb4, hb5, hb26, hmagic, hbody_eq, hpkts_eq, hlast_eq,
                 show (27 + 255 + 65025 : Int) = 65307 from rfl,
                 hcrc_eq, hle_glo, hle_ghi, hle_serial, hle_seqno,
                 show ¬ ((65307 : Int) < 27) by omega,
                 show ¬ ((255 : Int) < 0) by omega,
                 show ¬ ((27 + 255 : Int) > 65307) by omega,
                 show ¬ ((65307 : Int) > 65307) by omega,
                 show ¬ ((0 : Int) ≥ 16) by omega,
                 show ¬ ((65307 : Int) > 100000) by omega,
                 show ¬ ((0 : Int) < 0) by omega,
                 show aFxAndInt 2 248 = 0 by decide,
                 show ogg_checked_check_page_rules_typed 12 0 2 255 0 1 7 0 0 0 4294967295 4294967295 0 0 = 0 by decide,
                 Bool.not_true, Bool.false_eq_true, Bool.or_self, decide_true, decide_false, ↓reduceDIte]
    have hres : ogg_checked_ogg_validate_into_typed out 0 65307 12 16 100000 ogg_checked_ogg_meta_new_typed =
        ogg_checked_meta_write_typed ogg_checked_ogg_meta_new_typed 65307 1 0 65025 7 0 1 0 0 2 := by
      unfold ogg_checked_ogg_validate_into_typed
      have hsp : ogg_checked_check_span_typed (aU8VecLenTyped out) 0 65307 = true :=
        (check_span_iff _ _ _).mpr ⟨by rw [hout_len, hdst]; omega, by omega,
          by rw [hout_len, hdst]; omega, by omega, by rw [hout_len, hdst]; omega⟩
      simp only [show ¬ (aI64VecLenTyped ogg_checked_ogg_meta_new_typed < 10) by decide,
                 hsp, Bool.not_true, Bool.false_eq_true,
                 show ogg_checked_ogg_flags_valid_p_typed 12 = true by decide,
                 show ¬ ((16 : Int) < 1) by omega, show ¬ ((16 : Int) > 65536) by omega,
                 show ¬ ((100000 : Int) < 1) by omega,
                 show ¬ ((100000 : Int) > ogg_checked_max_fixnum_typed) by decide,
                 decide_false, ↓reduceDIte]
      rw [ogg_checked_validate_pages_loop_typed]
      have hstop0 : ogg_checked_loop_stop_rc_typed out 0 65307 12 0 0 = 0 :=
        (ogg_loop_stop_and_finish_stream_universal out ogg_checked_ogg_meta_new_typed
          0 65307 12 0 0 0 0 0 0 0 0 0).1 (by omega)
      simp only [Int.zero_add, Int.sub_self, hstop0, hone, hb5, hb26, hle_glo, hle_ghi,
                 hle_serial, hle_seqno,
                 show ¬ ((0 : Int) > 0) by omega, show ¬ ((0 : Int) < 0) by omega,
                 show ¬ ((16 + 1 : Int) ≤ 0) by omega,
                 show ¬ ((65307 * 512 + 0 * 2 + 1 : Int) < 0) by omega,
                 show aFxShrInt (65307 * 512 + 0 * 2 + 1) 9 = 65307 by decide,
                 show aFxAndInt (aFxShrInt (65307 * 512 + 0 * 2 + 1) 1) 255 = 0 by decide,
                 show aFxAndInt (65307 * 512 + 0 * 2 + 1) 1 = 1 by decide,
                 show (65307 - 27 - 255 : Int) = 65025 from rfl,
                 show (0 + 1 : Int) = 1 from rfl,
                 show (0 + 0 : Int) = 0 from rfl,
                 show (0 + 65025 : Int) = 65025 from rfl,
                 show ogg_checked_granule_unset_p_typed 4294967295 4294967295 = true by decide,
                 show ogg_checked_next_st_bits_typed 0 2 255 1 true = 10 by decide,
                 show ogg_checked_pick_i64_typed (decide ((0 : Int) = 0)) 7 0 = 7 by decide,
                 show ogg_checked_pick_i64_typed (decide True) 7 0 = 7 by decide,
                 show ogg_checked_pick_i64_typed true 0 4294967295 = 0 by decide,
                 show ogg_checked_bit_one_typed 2 2 = 1 by decide,
                 show ogg_checked_bit_one_typed 2 4 = 0 by decide,
                 show ogg_checked_bit_one_typed 2 1 = 0 by decide,
                 ↓reduceDIte]
      rw [ogg_checked_validate_pages_loop_typed]
      have hstop1 : ogg_checked_loop_stop_rc_typed out 65307 65307 12 1 0 = 1 :=
        (ogg_loop_stop_and_finish_stream_universal out ogg_checked_ogg_meta_new_typed
          65307 65307 12 1 0 0 0 0 0 0 0 0).2.1 (by omega) rfl
      simp only [hstop1, show (1 : Int) > 0 by omega, ↓reduceDIte]
      rw [(ogg_loop_stop_and_finish_stream_universal out ogg_checked_ogg_meta_new_typed
            65307 65307 12 1 0 65025 7 0 1 0 0 10).2.2.2.2.2.2 (Or.inl (by decide))]
      rfl
    rw [hres]
    refine ⟨meta_write_rc _ (by decide) _ _ _ _ _ _ _ _ _ _,
            meta_write_ref _ (by decide) _ _ _ _ _ _ _ _ _ _ 1 (by omega) (by omega),
            meta_write_ref _ (by decide) _ _ _ _ _ _ _ _ _ _ 2 (by omega) (by omega),
            meta_write_ref _ (by decide) _ _ _ _ _ _ _ _ _ _ 3 (by omega) (by omega),
            meta_write_ref _ (by decide) _ _ _ _ _ _ _ _ _ _ 9 (by omega) (by omega)⟩

/-- 22. Concrete end-to-end error-code witnesses covering `-1, -2, -3, -4, -5, -6, -7`:
    bad flags (`-1`), missing `"OggS"` (`-2`), `version = 1` (`-3`), reserved `htype = 8` (`-4`),
    truncated segment table (`-5`), `max_bytes` cap (`-6`), and 1-bit CRC-32 flip (`-7`). -/
theorem witness_errors_minus1_to_minus7 :
    ogg_checked_ogg_validate_typed witnessZero28Buf 0 28 16 16 1024 = -1 ∧
    ogg_checked_ogg_validate_typed witnessZero28Buf 0 28 0 16 1024 = -2 ∧
    ogg_checked_ogg_validate_typed witnessBadVer28Buf 0 28 0 16 1024 = -3 ∧
    ogg_checked_ogg_validate_typed witnessBadHtype28Buf 0 28 0 16 1024 = -4 ∧
    ogg_checked_ogg_validate_typed witnessTruncSeg28Buf 0 28 0 16 1024 = -5 ∧
    ogg_checked_ogg_validate_typed witnessValidHdr28Buf 0 28 0 16 27 = -6 ∧
    (let p := ogg_checked_ogg_encode_page_into_typed 6 1000 0 287454020 0
       witnessOpusPayload 0 4 witnessDst40Buf 2
     let bad := ogg_checked_put_u8_typed p 24 ((ogg_checked_get_u8_typed p 24 + 1) % 256)
     ogg_checked_ogg_validate_typed bad 2 32 14 16 1024 = -7) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · exact (ogg_validate_bad_args_rc_minus1_universal witnessZero28Buf ogg_checked_ogg_meta_new_typed
      0 28 16 16 1024 (by decide) (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl (by omega))))))).2.1
  · have hlen : aU8VecLenTyped witnessZero28Buf = 28 := sparseBuf_len 28 _
    have h0 : ogg_checked_get_u8_typed witnessZero28Buf 0 = 0 :=
      sparseBuf_get 28 _ 0 (by omega) (by omega) (by omega) (by omega)
    have hnomag : ogg_checked_oggs_prefix_at_p_typed witnessZero28Buf 0 28 = false := by
      unfold ogg_checked_oggs_prefix_at_p_typed; rw [h0]; decide
    exact validate_page0_fail witnessZero28Buf 0 28 0 16 1024 (-2)
      (by omega) (by omega) (by rw [hlen]; omega) (by omega) (by omega)
      (by omega) (by omega) (by omega) (by omega) (by omega)
      ((ogg_validate_one_page_magic_version_htype_universal witnessZero28Buf
        0 28 0 16 1024 0 0 0 0 0 0).1 (Or.inr hnomag))
  · have hlen : aU8VecLenTyped witnessBadVer28Buf = 28 := sparseBuf_len 28 _
    have hmag : ogg_checked_oggs_prefix_at_p_typed witnessBadVer28Buf 0 28 = true := by
      unfold ogg_checked_oggs_prefix_at_p_typed witnessBadVer28Buf
      rw [sparseBuf_get 28 badVerFn 0 (by omega) (by omega) (by decide) (by decide),
          show (0 + 1 : Int) = 1 from rfl,
          sparseBuf_get 28 badVerFn 1 (by omega) (by omega) (by decide) (by decide),
          show (0 + 2 : Int) = 2 from rfl,
          sparseBuf_get 28 badVerFn 2 (by omega) (by omega) (by decide) (by decide),
          show (0 + 3 : Int) = 3 from rfl,
          sparseBuf_get 28 badVerFn 3 (by omega) (by omega) (by decide) (by decide)]; decide
    have hv : ogg_checked_get_u8_typed witnessBadVer28Buf 4 = 1 :=
      sparseBuf_get 28 badVerFn 4 (by omega) (by omega) (by decide) (by decide)
    exact validate_page0_fail witnessBadVer28Buf 0 28 0 16 1024 (-3)
      (by omega) (by omega) (by rw [hlen]; omega) (by omega) (by omega)
      (by omega) (by omega) (by omega) (by omega) (by omega)
      ((ogg_validate_one_page_magic_version_htype_universal witnessBadVer28Buf
        0 28 0 16 1024 0 0 0 0 0 0).2.1 (by omega) hmag (by rw [Int.zero_add, hv]; omega))
  · have hlen : aU8VecLenTyped witnessBadHtype28Buf = 28 := sparseBuf_len 28 _
    have hmag : ogg_checked_oggs_prefix_at_p_typed witnessBadHtype28Buf 0 28 = true := by
      unfold ogg_checked_oggs_prefix_at_p_typed witnessBadHtype28Buf
      rw [sparseBuf_get 28 badHtypeFn 0 (by omega) (by omega) (by decide) (by decide),
          show (0 + 1 : Int) = 1 from rfl,
          sparseBuf_get 28 badHtypeFn 1 (by omega) (by omega) (by decide) (by decide),
          show (0 + 2 : Int) = 2 from rfl,
          sparseBuf_get 28 badHtypeFn 2 (by omega) (by omega) (by decide) (by decide),
          show (0 + 3 : Int) = 3 from rfl,
          sparseBuf_get 28 badHtypeFn 3 (by omega) (by omega) (by decide) (by decide)]; decide
    have hv : ogg_checked_get_u8_typed witnessBadHtype28Buf 4 = 0 :=
      sparseBuf_get 28 badHtypeFn 4 (by omega) (by omega) (by decide) (by decide)
    have hht : ogg_checked_get_u8_typed witnessBadHtype28Buf 5 = 8 :=
      sparseBuf_get 28 badHtypeFn 5 (by omega) (by omega) (by decide) (by decide)
    exact validate_page0_fail witnessBadHtype28Buf 0 28 0 16 1024 (-4)
      (by omega) (by omega) (by rw [hlen]; omega) (by omega) (by omega)
      (by omega) (by omega) (by omega) (by omega) (by omega)
      ((ogg_validate_one_page_magic_version_htype_universal witnessBadHtype28Buf
        0 28 0 16 1024 0 0 0 0 0 0).2.2 (by omega) hmag (by rw [Int.zero_add, hv])
        (by rw [Int.zero_add, hht]; decide))
  · have hlen : aU8VecLenTyped witnessTruncSeg28Buf = 28 := sparseBuf_len 28 _
    have hmag : ogg_checked_oggs_prefix_at_p_typed witnessTruncSeg28Buf 0 28 = true := by
      unfold ogg_checked_oggs_prefix_at_p_typed witnessTruncSeg28Buf
      rw [sparseBuf_get 28 truncSegFn 0 (by omega) (by omega) (by decide) (by decide),
          show (0 + 1 : Int) = 1 from rfl,
          sparseBuf_get 28 truncSegFn 1 (by omega) (by omega) (by decide) (by decide),
          show (0 + 2 : Int) = 2 from rfl,
          sparseBuf_get 28 truncSegFn 2 (by omega) (by omega) (by decide) (by decide),
          show (0 + 3 : Int) = 3 from rfl,
          sparseBuf_get 28 truncSegFn 3 (by omega) (by omega) (by decide) (by decide)]; decide
    have hv : ogg_checked_get_u8_typed witnessTruncSeg28Buf 4 = 0 :=
      sparseBuf_get 28 truncSegFn 4 (by omega) (by omega) (by decide) (by decide)
    have hht : ogg_checked_get_u8_typed witnessTruncSeg28Buf 5 = 6 :=
      sparseBuf_get 28 truncSegFn 5 (by omega) (by omega) (by decide) (by decide)
    have hns : ogg_checked_get_u8_typed witnessTruncSeg28Buf 26 = 2 :=
      sparseBuf_get 28 truncSegFn 26 (by omega) (by omega) (by decide) (by decide)
    exact validate_page0_fail witnessTruncSeg28Buf 0 28 0 16 1024 (-5)
      (by omega) (by omega) (by rw [hlen]; omega) (by omega) (by omega)
      (by omega) (by omega) (by omega) (by omega) (by omega)
      ((ogg_validate_one_page_trunc_and_caps_universal witnessTruncSeg28Buf
        0 28 0 16 1024 0 0 0 0 0 0 (by omega) hmag (by rw [Int.zero_add, hv])
        (by rw [Int.zero_add, hht]; decide)).1 (Or.inl (by rw [Int.zero_add, hns]; omega)))
  · have hlen : aU8VecLenTyped witnessValidHdr28Buf = 28 := sparseBuf_len 28 _
    have hmag : ogg_checked_oggs_prefix_at_p_typed witnessValidHdr28Buf 0 28 = true := by
      unfold ogg_checked_oggs_prefix_at_p_typed witnessValidHdr28Buf
      rw [sparseBuf_get 28 validHdr28Fn 0 (by omega) (by omega) (by decide) (by decide),
          show (0 + 1 : Int) = 1 from rfl,
          sparseBuf_get 28 validHdr28Fn 1 (by omega) (by omega) (by decide) (by decide),
          show (0 + 2 : Int) = 2 from rfl,
          sparseBuf_get 28 validHdr28Fn 2 (by omega) (by omega) (by decide) (by decide),
          show (0 + 3 : Int) = 3 from rfl,
          sparseBuf_get 28 validHdr28Fn 3 (by omega) (by omega) (by decide) (by decide)]; decide
    have hv : ogg_checked_get_u8_typed witnessValidHdr28Buf 4 = 0 :=
      sparseBuf_get 28 validHdr28Fn 4 (by omega) (by omega) (by decide) (by decide)
    have hht : ogg_checked_get_u8_typed witnessValidHdr28Buf 5 = 6 :=
      sparseBuf_get 28 validHdr28Fn 5 (by omega) (by omega) (by decide) (by decide)
    have hns : ogg_checked_get_u8_typed witnessValidHdr28Buf 26 = 1 :=
      sparseBuf_get 28 validHdr28Fn 26 (by omega) (by omega) (by decide) (by decide)
    have hl0 : ogg_checked_get_u8_typed witnessValidHdr28Buf 27 = 0 :=
      sparseBuf_get 28 validHdr28Fn 27 (by omega) (by omega) (by decide) (by decide)
    have hsc : ogg_checked_scan_lacing_loop_typed witnessValidHdr28Buf 27 1 0 0 0 (by omega) = 2 := by
      have h := (ogg_scan_lacing_bounds_and_canonical_universal witnessValidHdr28Buf 27 0 0 0 0 0 (by omega)).2.2
        (by omega) (by omega) (fun j hj0 hj1 => by omega) (by rw [Int.add_zero]; exact hl0)
      exact h
    have hshr : aFxShrInt (ogg_checked_scan_lacing_loop_typed witnessValidHdr28Buf 27 1 0 0 0 (by omega)) 9 = 0 := by
      rw [hsc]; decide
    exact validate_page0_fail witnessValidHdr28Buf 0 28 0 16 27 (-6)
      (by omega) (by omega) (by rw [hlen]; omega) (by omega) (by omega)
      (by omega) (by omega) (by omega) (by omega) (by omega)
      ((ogg_validate_one_page_trunc_and_caps_universal witnessValidHdr28Buf
        0 28 0 16 27 0 0 0 0 0 0 (by omega) hmag (by rw [Int.zero_add, hv])
        (by rw [Int.zero_add, hht]; decide)).2
        (by rw [Int.zero_add, hns]; omega)
        (by simp only [Int.zero_add, hns, hshr]; omega)
        (Or.inr (by simp only [Int.zero_add, hns, hshr]; omega)))
  · dsimp only
    have hdst40 : aU8VecLenTyped witnessDst40Buf = 40 := sparseBuf_len 40 _
    have hsrc4 : aU8VecLenTyped witnessOpusPayload = 4 := sparseBuf_len 4 _
    have hsz4 : ogg_checked_ogg_encode_page_size_typed 4 = 32 := by decide
    have hf := encode_page_into_fields 6 1000 0 287454020 0 0 4 2 witnessOpusPayload witnessDst40Buf
      (by omega) (by omega) (by decide) (fun h => by omega)
      (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
      (by omega) (by omega) (by omega) (by rw [hsrc4]; omega) (by omega) (by rw [hdst40, hsz4]; omega)
    dsimp only at hf
    rw [hsz4] at hf
    let p := ogg_checked_ogg_encode_page_into_typed 6 1000 0 287454020 0
      witnessOpusPayload 0 4 witnessDst40Buf 2
    let bad := ogg_checked_put_u8_typed p 24 ((ogg_checked_get_u8_typed p 24 + 1) % 256)
    have hplen : aU8VecLenTyped p = 40 := hf.2.2.2.1.trans hdst40
    have hblen : aU8VecLenTyped bad = 40 := (put_u8_len p 24 _).trans hplen
    have hne_get : ∀ k : Int, k ≠ 24 → ogg_checked_get_u8_typed bad k = ogg_checked_get_u8_typed p k :=
      fun k hk => get_u8_put_u8_ne p 24 k _ hk
    have hmag : ogg_checked_oggs_prefix_at_p_typed bad 2 34 = true := by
      unfold ogg_checked_oggs_prefix_at_p_typed
      rw [hne_get 2 (by omega), hne_get (2 + 1) (by omega),
          hne_get (2 + 2) (by omega), hne_get (2 + 3) (by omega)]
      exact hf.2.2.2.2.1
    have hns : ogg_checked_get_u8_typed bad (2 + 26) = 1 := by
      rw [hne_get (2 + 26) (by omega)]; exact hf.2.2.2.2.2.2.2.1
    have hsc : ogg_checked_scan_lacing_loop_typed bad (2 + 27) 1 0 0 0 (by omega) = 4 * 512 + 2 := by
      have hl : ogg_checked_get_u8_typed bad (2 + 27) = ogg_checked_get_u8_typed p (2 + 27) :=
        hne_get (2 + 27) (by omega)
      rw [ogg_checked_scan_lacing_loop_typed]
      simp only [show ¬ ((1 : Int) ≤ 0) by omega, ↓reduceDIte, hl]
      have hp_sc : ogg_checked_scan_lacing_loop_typed p (2 + 27) 1 0 0 0 (by omega) = 4 * 512 + 2 :=
        hf.2.2.2.2.2.2.2.2.1
      rw [ogg_checked_scan_lacing_loop_typed] at hp_sc
      simp only [show ¬ ((1 : Int) ≤ 0) by omega, ↓reduceDIte] at hp_sc
      rw [ogg_checked_scan_lacing_loop_typed] at hp_sc ⊢
      simp only [show (1 - 1 : Int) ≤ 0 by omega, ↓reduceDIte] at hp_sc ⊢
      exact hp_sc
    have hshr : aFxShrInt (ogg_checked_scan_lacing_loop_typed bad (2 + 27) 1 0 0 0 (by omega)) 9 = 4 := by
      rw [hsc]; decide
    have hcrc_same : ogg_checked_ogg_crc32_page_typed bad 2 32 = ogg_checked_ogg_crc32_page_typed p 2 32 :=
      (ogg_crc32_step_and_zeroed_checksum_universal bad p 2 32 0 0).2.2
        (by omega) (by omega) (by rw [hblen]; omega) (by rw [hplen]; omega)
        (fun k _ _ hne => hne_get k (by omega))
    have hle_ne : ogg_checked_get_le32_typed bad (2 + 22) ≠ ogg_checked_get_le32_typed p (2 + 22) := by
      have hb0 := get_u8_bounds p 24
      have hg24 : ogg_checked_get_u8_typed bad 24 = (ogg_checked_get_u8_typed p 24 + 1) % 256 :=
        get_u8_put_u8_same p 24 _ (by omega) (by rw [hplen]; omega) (by omega) (by omega)
      unfold ogg_checked_get_le32_typed
      rw [show (2 + 22 : Int) = 24 from rfl, hg24,
          hne_get (24 + 1) (by omega), hne_get (24 + 2) (by omega), hne_get (24 + 3) (by omega)]
      omega
    exact validate_page0_fail bad 2 32 14 16 1024 (-7)
      (by omega) (by omega) (by rw [hblen]; omega) (by omega) (by omega)
      (by omega) (by omega) (by omega) (by omega) (by omega)
      (ogg_validate_one_page_crc_mismatch_universal bad 2 (2 + 32) 14 16 1024 0 0 0 0 0 0
        (by omega) hmag (by rw [hne_get (2 + 4) (by omega)]; exact hf.2.2.2.2.2.1)
        (by rw [hne_get (2 + 5) (by omega), hf.2.2.2.2.2.2.1]; decide)
        (by rw [hns]; omega) (by simp only [hns, hshr]; omega) (by omega) (by simp only [hns, hshr]; omega)
        (by simp only [hns, hshr]
            rw [show (27 + 1 + 4 : Int) = 32 from rfl, hcrc_same, hf.2.2.2.2.2.2.2.2.2.1]
            exact hle_ne.symm))

/-- 23. Concrete error-code witnesses covering `-8, -9, -10, -11, -12` plus `ALLOW-TRAILING`:
    `-8` (BOS+CONTINUED & missing EOS under `REQUIRE-EOS`), `-9` (seqno discontinuity, EOS with
    `last255 = 1`, zero-segment `CONTINUED`, and `REQUIRE-EOS` finishing with open packet),
    `-10` (granule regression & RFC 3533 §6 nonempty packet-less page with non-`-1` granule),
    `-11` (trailing `0xAA` bytes after EOS without `ALLOW-TRAILING`, accepted under `ALLOW-TRAILING`),
    and `-12` (oversized `65026`, `65025` with `EOS`, `BOS|CONTINUED`, & undersized `dst`). -/
theorem witness_errors_minus8_to_minus12 :
    ogg_checked_check_page_rules_typed 4 0 3 1 1 0 1 0 0 0 0 0 0 0 = -8 ∧
    ogg_checked_ogg_meta_rc_typed
      (ogg_checked_finish_stream_typed 2 28 1 1 0 1 0 1 0 0 2 ogg_checked_ogg_meta_new_typed) = -8 ∧
    ogg_checked_check_page_rules_typed 4 0 2 1 1 0 1 1 0 0 0 0 0 0 = -9 ∧
    ogg_checked_check_page_rules_typed 0 0 6 1 0 1 1 0 0 0 4294967295 4294967295 0 0 = -9 ∧
    ogg_checked_check_page_rules_typed 0 1 1 0 0 0 1 1 1 8 4294967295 4294967295 0 0 = -9 ∧
    ogg_checked_ogg_meta_rc_typed
      (ogg_checked_finish_stream_typed 6 28 1 0 0 1 0 1 0 0 10 ogg_checked_ogg_meta_new_typed) = -9 ∧
    ogg_checked_check_page_rules_typed 4 1 4 1 1 0 1 1 1 16 0 50 0 100 = -10 ∧
    ogg_checked_check_page_rules_typed 0 0 2 1 0 1 1 0 0 0 0 100 0 0 = -10 ∧
    (let p := ogg_checked_ogg_encode_page_into_typed 6 1000 0 287454020 0
       witnessOpusPayload 0 4 witnessDst40Buf 2
     ogg_checked_loop_stop_rc_typed p 34 36 6 1 1 = -11 ∧
     ogg_checked_loop_stop_rc_typed p 34 36 7 1 1 = 1) ∧
    ogg_checked_ogg_encode_page_check_typed 6 0 0 1 0 65026 0 65026 70000 0 = -12 ∧
    ogg_checked_ogg_encode_page_check_typed 6 4294967295 4294967295 1 0 65025 0 65025 70000 0 = -12 ∧
    ogg_checked_ogg_encode_page_check_typed 3 0 0 1 0 4 0 4 64 0 = -12 ∧
    ogg_checked_ogg_encode_page_check_typed 6 0 0 1 0 0 0 0 27 0 = -12 := by
  refine ⟨by decide, by decide, by decide, by decide, by decide, by decide, by decide, by decide,
          ?_, by decide, by decide, by decide, by decide⟩
  dsimp only
  have hdst40 : aU8VecLenTyped witnessDst40Buf = 40 := sparseBuf_len 40 _
  have hsrc4 : aU8VecLenTyped witnessOpusPayload = 4 := sparseBuf_len 4 _
  have hcan := (ogg_encode_page_into_error_untouched_and_canary_universal
    6 1000 0 287454020 0 0 4 2 witnessOpusPayload witnessDst40Buf).2
  have hchk : ogg_checked_ogg_encode_page_check_typed 6 1000 0 287454020 0 4 0 4 40 2 = 32 := by decide
  rw [hsrc4, hdst40, hchk] at hcan
  have h34 : ogg_checked_get_u8_typed
      (ogg_checked_ogg_encode_page_into_typed 6 1000 0 287454020 0
        witnessOpusPayload 0 4 witnessDst40Buf 2) 34 = 170 := by
    rw [(hcan (by omega)).2 34 (Or.inr (by omega))]
    exact sparseBuf_get 40 _ 34 (by omega) (by omega) (by omega) (by omega)
  have hnomag : ogg_checked_oggs_prefix_at_p_typed
      (ogg_checked_ogg_encode_page_into_typed 6 1000 0 287454020 0
        witnessOpusPayload 0 4 witnessDst40Buf 2) 34 36 = false := by
    unfold ogg_checked_oggs_prefix_at_p_typed
    simp only [show ¬ ((36 - 34 : Int) ≥ 4) by omega, ↓reduceDIte]
  constructor
  · rw [(ogg_loop_stop_and_finish_stream_universal _ ogg_checked_ogg_meta_new_typed
          34 36 6 1 0 0 0 0 0 1 0 0).2.2.1 (by omega) (by omega) (by decide) (by omega)]
    rw [show ogg_checked_flag_set_p_typed 6 1 = false by decide, hnomag]; rfl
  · rw [(ogg_loop_stop_and_finish_stream_universal _ ogg_checked_ogg_meta_new_typed
          34 36 7 1 0 0 0 0 0 1 0 0).2.2.1 (by omega) (by omega) (by decide) (by omega)]
    rw [show ogg_checked_flag_set_p_typed 7 1 = true by decide]; rfl

private theorem scan_lacing_loop_congr (b1 b2 : List Int) (i rem body pkts last255 : Int)
    (hrem : rem ≥ 0)
    (heq : ∀ k : Int, i ≤ k → k < i + rem → ogg_checked_get_u8_typed b1 k = ogg_checked_get_u8_typed b2 k) :
    ogg_checked_scan_lacing_loop_typed b1 i rem body pkts last255 hrem =
      ogg_checked_scan_lacing_loop_typed b2 i rem body pkts last255 hrem := by
  induction hn : rem.toNat generalizing i rem body pkts last255 with
  | zero =>
    have hle : rem ≤ 0 := by omega
    rw [ogg_checked_scan_lacing_loop_typed, ogg_checked_scan_lacing_loop_typed]
    simp only [hle, ↓reduceDIte]
  | succ n ih =>
    have hgt : ¬ (rem ≤ 0) := by omega
    rw [ogg_checked_scan_lacing_loop_typed, ogg_checked_scan_lacing_loop_typed]
    simp only [hgt, ↓reduceDIte, heq i (by omega) (by omega)]
    exact ih (i + 1) (rem - 1) _ _ _ (by omega) (fun k hk0 hk1 => heq k (by omega) (by omega)) (by omega)

/-- 24. Concrete 2-page single-stream `255`-lacing continuation, zero-segment `open_pkt`
    preservation, signed 64-bit granule monotonicity/sentinel, AND end-to-end two-page
    `ogg-validate-into` witness (Page 0: `65025`-byte `BOS` with `255x255` lacing & `granule = -1`;
    Page 1: `4`-byte `CONTINUED | EOS` with `granule = 200` -> `end_off = 65339`, `pages = 2`,
    `packets = 1`, `total_body = 65029`, `cont_cnt = 1`, `flags_seen = 7`). -/
theorem witness_two_page_lacing_continuation_and_granule :
    ogg_checked_next_st_bits_typed 0 2 1 1 true = 10 ∧
    ogg_checked_next_st_bits_typed 10 0 0 0 true = 10 ∧
    ogg_checked_check_page_rules_typed 6 1 5 1 1 0 7 1 7 26 0 200 0 100 = 0 ∧
    ogg_checked_check_page_rules_typed 6 1 4 1 1 0 7 1 7 26 0 200 0 100 = -9 ∧
    ogg_checked_check_page_rules_typed 6 1 5 1 1 0 7 1 7 26 0 50 0 100 = -10 ∧
    ogg_checked_check_page_rules_typed 6 1 5 1 1 0 7 1 7 26 4294967295 4294967295 0 100 = 0 ∧
    ogg_checked_check_page_rules_typed 14 1 5 1 1 0 7 1 7 26 0 200 0 100 = -8 ∧
    (let p0 := ogg_checked_ogg_encode_page_into_typed 2 4294967295 4294967295 7 0
       witnessZero65025Buf 0 65025 witnessDst65339Buf 0
     let two := ogg_checked_ogg_encode_page_into_typed 5 200 0 7 1
       witnessOpusPayload 0 4 p0 65307
     let res := ogg_checked_ogg_validate_into_typed two 0 65339 6 16 100000 ogg_checked_ogg_meta_new_typed
     ogg_checked_ogg_meta_rc_typed res = 65339 ∧
     aI64VecRefTyped res 1 = 2 ∧ aI64VecRefTyped res 2 = 1 ∧
     aI64VecRefTyped res 3 = 65029 ∧ aI64VecRefTyped res 4 = 7 ∧
     aI64VecRefTyped res 5 = 1 ∧ aI64VecRefTyped res 6 = 1 ∧
     aI64VecRefTyped res 7 = 1 ∧ aI64VecRefTyped res 8 = 1 ∧
     aI64VecRefTyped res 9 = 7) := by
  refine ⟨by decide, by decide, by decide, by decide, by decide, by decide, by decide, ?_⟩
  dsimp only
  have hdst : aU8VecLenTyped witnessDst65339Buf = 65339 := sparseBuf_len 65339 _
  have hsrc0 : aU8VecLenTyped witnessZero65025Buf = 65025 := sparseBuf_len 65025 _
  have hsrc1 : aU8VecLenTyped witnessOpusPayload = 4 := sparseBuf_len 4 _
  have hsz0 : ogg_checked_ogg_encode_page_size_typed 65025 = 65307 := by decide
  have hsz1 : ogg_checked_ogg_encode_page_size_typed 4 = 32 := by decide
  have hf0 := encode_page_into_fields 2 4294967295 4294967295 7 0 0 65025 0
    witnessZero65025Buf witnessDst65339Buf (by omega) (by omega) (by decide)
    (fun _ => ⟨by decide, by decide⟩) (by omega) (by omega) (by omega) (by omega)
    (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    (by rw [hsrc0]; omega) (by omega) (by rw [hdst, hsz0]; omega)
  dsimp only at hf0
  simp only [hsz0, ↓reduceDIte, ↓reduceIte, Int.zero_add] at hf0
  rcases hf0 with ⟨_, _, _, hp0_len, hp0_magic, hp0_b4, hp0_b5, hp0_b26, hp0_linfo,
                   hp0_crc, hp0_glo, hp0_ghi, hp0_ser, hp0_seq, _⟩
  generalize h_p0 : ogg_checked_ogg_encode_page_into_typed 2 4294967295 4294967295 7 0
    witnessZero65025Buf 0 65025 witnessDst65339Buf 0 = p0 at *
  have hp0_len' : aU8VecLenTyped p0 = 65339 := hp0_len.trans hdst
  have hf1 := encode_page_into_fields 5 200 0 7 1 0 4 65307
    witnessOpusPayload p0 (by omega) (by omega) (by decide)
    (fun h => by omega) (by omega) (by omega) (by omega) (by omega)
    (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    (by rw [hsrc1]; omega) (by omega) (by rw [hp0_len', hsz1]; omega)
  dsimp only at hf1
  simp only [hsz1, show (4 : Int) ≠ 65025 by omega, ↓reduceDIte, ↓reduceIte] at hf1
  rcases hf1 with ⟨_, _, _, htwo_len, hp1_magic, hp1_b4, hp1_b5, hp1_b26, hp1_linfo,
                   hp1_crc, hp1_glo, hp1_ghi, hp1_ser, hp1_seq, _⟩
  have hcan1 := (ogg_encode_page_into_error_untouched_and_canary_universal
    5 200 0 7 1 0 4 65307 witnessOpusPayload p0).2
  have hchk1 : ogg_checked_ogg_encode_page_check_typed 5 200 0 7 1 4 0 4 65339 65307 = 32 := by decide
  rw [hsrc1, hp0_len', hchk1] at hcan1
  let two := ogg_checked_ogg_encode_page_into_typed 5 200 0 7 1 witnessOpusPayload 0 4 p0 65307
  have htwo_len' : aU8VecLenTyped two = 65339 := htwo_len.trans hp0_len'
  have hkeep0 : ∀ j : Int, j < 65307 → ogg_checked_get_u8_typed two j = ogg_checked_get_u8_typed p0 j :=
    fun j hj => (hcan1 (by omega)).2 j (Or.inl hj)
  have hkeep0_le : ∀ j : Int, j + 3 < 65307 →
      ogg_checked_get_le32_typed two j = ogg_checked_get_le32_typed p0 j := by
    intro j hj; unfold ogg_checked_get_le32_typed
    rw [hkeep0 j (by omega), hkeep0 (j + 1) (by omega),
        hkeep0 (j + 2) (by omega), hkeep0 (j + 3) (by omega)]
  have ht0_magic : ogg_checked_oggs_prefix_at_p_typed two 0 65339 = true := by
    unfold ogg_checked_oggs_prefix_at_p_typed at hp0_magic ⊢
    rw [hkeep0 0 (by omega), hkeep0 (0 + 1) (by omega),
        hkeep0 (0 + 2) (by omega), hkeep0 (0 + 3) (by omega)]
    simp only [show (65339 - 0 : Int) ≥ 4 by omega, show (65307 - 0 : Int) ≥ 4 by omega, ↓reduceDIte] at hp0_magic ⊢
    exact hp0_magic
  have ht0_linfo : ogg_checked_scan_lacing_loop_typed two 27 255 0 0 0 (by omega) =
      65025 * 512 + 0 * 2 + 1 := by
    rw [scan_lacing_loop_congr two p0 27 255 0 0 0 (by omega) (fun k _ hk1 => hkeep0 k (by omega))]
    exact hp0_linfo
  have ht0_crc : ogg_checked_ogg_crc32_page_typed two 0 65307 = ogg_checked_get_le32_typed two 22 := by
    rw [(ogg_crc32_step_and_zeroed_checksum_universal two p0 0 65307 0 0).2.2
          (by omega) (by omega) (by rw [htwo_len']; omega) (by rw [hp0_len']; omega)
          (fun k _ hk1 _ => hkeep0 k (by omega)),
        hp0_crc, hkeep0_le 22 (by omega)]
  have ht0_body : aFxShrInt (ogg_checked_scan_lacing_loop_typed two 27 255 0 0 0 (by omega)) 9 = 65025 := by
    rw [ht0_linfo]; decide
  have ht0_pkts : aFxAndInt (aFxShrInt (ogg_checked_scan_lacing_loop_typed two 27 255 0 0 0 (by omega)) 1) 255 = 0 := by
    rw [ht0_linfo]; decide
  have ht0_last : aFxAndInt (ogg_checked_scan_lacing_loop_typed two 27 255 0 0 0 (by omega)) 1 = 1 := by
    rw [ht0_linfo]; decide
  have hone0 : ogg_checked_validate_one_page_typed two 0 65339 6 16 100000 0 0 0 0 0 0 =
      65307 * 512 + 0 * 2 + 1 := by
    unfold ogg_checked_validate_one_page_typed
    simp only [Int.zero_add, Int.sub_zero, ht0_magic,
               hkeep0 4 (by omega), hkeep0 5 (by omega), hkeep0 26 (by omega),
               hp0_b4, hp0_b5, hp0_b26, ht0_body, ht0_pkts, ht0_last,
               show (27 + 255 + 65025 : Int) = 65307 from rfl,
               ht0_crc, hkeep0_le 6 (by omega), hkeep0_le 10 (by omega),
               hkeep0_le 14 (by omega), hkeep0_le 18 (by omega),
               hp0_glo, hp0_ghi, hp0_ser, hp0_seq,
               show ¬ ((65339 : Int) < 27) by omega,
               show ¬ ((255 : Int) < 0) by omega,
               show ¬ ((27 + 255 : Int) > 65339) by omega,
               show ¬ ((65307 : Int) > 65339) by omega,
               show ¬ ((0 : Int) ≥ 16) by omega,
               show ¬ ((65307 : Int) > 100000) by omega,
               show ¬ ((0 : Int) < 0) by omega,
               show aFxAndInt 2 248 = 0 by decide,
               show ogg_checked_check_page_rules_typed 6 0 2 255 0 1 7 0 0 0 4294967295 4294967295 0 0 = 0 by decide,
               Bool.not_true, Bool.false_eq_true, Bool.or_self, decide_true, decide_false, ↓reduceDIte]
  have hf4 : Int.fdiv 4 255 + 1 = 1 := by decide
  rw [hf4] at hp1_b26
  have hp1_linfo1 : ogg_checked_scan_lacing_loop_typed two (65307 + 27) 1 0 0 0 (by omega) =
      4 * 512 + 1 * 2 + 0 := by
    simpa only [hf4] using hp1_linfo
  have ht1_body : aFxShrInt (ogg_checked_scan_lacing_loop_typed two (65307 + 27) 1 0 0 0 (by omega)) 9 = 4 := by
    rw [hp1_linfo1]; decide
  have ht1_pkts : aFxAndInt (aFxShrInt (ogg_checked_scan_lacing_loop_typed two (65307 + 27) 1 0 0 0 (by omega)) 1) 255 = 1 := by
    rw [hp1_linfo1]; decide
  have ht1_last : aFxAndInt (ogg_checked_scan_lacing_loop_typed two (65307 + 27) 1 0 0 0 (by omega)) 1 = 0 := by
    rw [hp1_linfo1]; decide
  have hone1 : ogg_checked_validate_one_page_typed two 65307 65339 6 16 100000 1 65307 7 10 0 0 =
      32 * 512 + 1 * 2 + 0 := by
    unfold ogg_checked_validate_one_page_typed
    simp only [show (65307 + 32 : Int) = 65339 from rfl] at hp1_magic
    dsimp only [two] at ht1_body ht1_pkts ht1_last ⊢
    simp only [hp1_magic, hp1_b4, hp1_b5, hp1_b26, ht1_body, ht1_pkts, ht1_last, hp1_crc,
               hp1_glo, hp1_ghi, hp1_ser, hp1_seq,
               show (65339 - 65307 : Int) = 32 from rfl,
               show (27 + 1 + 4 : Int) = 32 from rfl,
               show (100000 - 65307 : Int) = 34693 from rfl,
               show ¬ ((32 : Int) < 27) by omega,
               show ¬ ((1 : Int) < 0) by omega,
               show ¬ ((27 + 1 : Int) > 32) by omega,
               show ¬ ((32 : Int) > 32) by omega,
               show ¬ ((1 : Int) ≥ 16) by omega,
               show ¬ ((32 : Int) > 34693) by omega,
               show ¬ ((0 : Int) < 0) by omega,
               show aFxAndInt 5 248 = 0 by decide,
               show ogg_checked_check_page_rules_typed 6 1 5 1 1 0 7 1 7 10 0 200 0 0 = 0 by decide,
               Bool.not_true, Bool.false_eq_true, Bool.or_self, decide_true, decide_false, ↓reduceDIte]
  have hres : ogg_checked_ogg_validate_into_typed two 0 65339 6 16 100000 ogg_checked_ogg_meta_new_typed =
      ogg_checked_meta_write_typed ogg_checked_ogg_meta_new_typed 65339 2 1 65029 7 1 1 1 1 7 := by
    unfold ogg_checked_ogg_validate_into_typed
    have hsp : ogg_checked_check_span_typed (aU8VecLenTyped two) 0 65339 = true :=
      (check_span_iff _ _ _).mpr ⟨by rw [htwo_len']; omega, by omega,
        by rw [htwo_len']; omega, by omega, by rw [htwo_len']; omega⟩
    simp only [show ¬ (aI64VecLenTyped ogg_checked_ogg_meta_new_typed < 10) by decide,
               hsp, Bool.not_true, Bool.false_eq_true,
               show ogg_checked_ogg_flags_valid_p_typed 6 = true by decide,
               show ¬ ((16 : Int) < 1) by omega, show ¬ ((16 : Int) > 65536) by omega,
               show ¬ ((100000 : Int) < 1) by omega,
               show ¬ ((100000 : Int) > ogg_checked_max_fixnum_typed) by decide,
               decide_false, ↓reduceDIte]
    rw [ogg_checked_validate_pages_loop_typed]
    have hstop0 : ogg_checked_loop_stop_rc_typed two 0 65339 6 0 0 = 0 :=
      (ogg_loop_stop_and_finish_stream_universal two ogg_checked_ogg_meta_new_typed
        0 65339 6 0 0 0 0 0 0 0 0 0).1 (by omega)
    simp only [Int.zero_add, Int.sub_self, hstop0, hone0,
               hkeep0 5 (by omega), hkeep0 26 (by omega), hp0_b5, hp0_b26,
               hkeep0_le 6 (by omega), hkeep0_le 10 (by omega),
               hkeep0_le 14 (by omega), hkeep0_le 18 (by omega),
               hp0_glo, hp0_ghi, hp0_ser, hp0_seq,
               show ¬ ((0 : Int) > 0) by omega, show ¬ ((0 : Int) < 0) by omega,
               show ¬ ((16 + 1 : Int) ≤ 0) by omega,
               show ¬ ((65307 * 512 + 0 * 2 + 1 : Int) < 0) by omega,
               show aFxShrInt (65307 * 512 + 0 * 2 + 1) 9 = 65307 by decide,
               show aFxAndInt (aFxShrInt (65307 * 512 + 0 * 2 + 1) 1) 255 = 0 by decide,
               show aFxAndInt (65307 * 512 + 0 * 2 + 1) 1 = 1 by decide,
               show (65307 - 27 - 255 : Int) = 65025 from rfl,
               show (0 + 1 : Int) = 1 from rfl,
               show (0 + 0 : Int) = 0 from rfl,
               show (0 + 65025 : Int) = 65025 from rfl,
               show (16 + 1 - 1 : Int) = 16 from rfl,
               show ogg_checked_granule_unset_p_typed 4294967295 4294967295 = true by decide,
               show ogg_checked_next_st_bits_typed 0 2 255 1 true = 10 by decide,
               show ogg_checked_pick_i64_typed (decide ((0 : Int) = 0)) 7 0 = 7 by decide,
               show ogg_checked_pick_i64_typed (decide True) 7 0 = 7 by decide,
               show ogg_checked_pick_i64_typed true 0 4294967295 = 0 by decide,
               show ogg_checked_bit_one_typed 2 2 = 1 by decide,
               show ogg_checked_bit_one_typed 2 4 = 0 by decide,
               show ogg_checked_bit_one_typed 2 1 = 0 by decide,
               ↓reduceDIte]
    rw [ogg_checked_validate_pages_loop_typed]
    have hstop1 : ogg_checked_loop_stop_rc_typed two 65307 65339 6 1 0 = 0 := by
      unfold ogg_checked_loop_stop_rc_typed
      simp only [show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((65307 : Int) = 65339) by omega,
                 show ¬ ((0 : Int) > 0) by omega,
                 show ogg_checked_flag_set_p_typed 6 1 = false by decide,
                 decide_false, Bool.and_false, Bool.false_and,
                 Bool.false_eq_true, ↓reduceDIte]
    simp only [hstop1, hone1,
               show ogg_checked_get_u8_typed two (65307 + 5) = 5 from hp1_b5,
               show ogg_checked_get_u8_typed two (65307 + 26) = 1 from hp1_b26,
               show ogg_checked_get_le32_typed two (65307 + 6) = 200 from hp1_glo,
               show ogg_checked_get_le32_typed two (65307 + 10) = 0 from hp1_ghi,
               show ogg_checked_get_le32_typed two (65307 + 14) = 7 from hp1_ser,
               show ogg_checked_get_le32_typed two (65307 + 18) = 1 from hp1_seq,
               show (65307 - 0 : Int) = 65307 from rfl,
               show (65307 + 32 : Int) = 65339 from rfl,
               show (32 - 27 - 1 : Int) = 4 from rfl,
               show (65025 + 4 : Int) = 65029 from rfl,
               show (0 + 1 : Int) = 1 from rfl,
               show (1 + 1 : Int) = 2 from rfl,
               show (1 + 0 : Int) = 1 from rfl,
               show ¬ ((0 : Int) > 0) by omega, show ¬ ((0 : Int) < 0) by omega,
               show ¬ ((16 : Int) ≤ 0) by omega,
               show ¬ ((32 * 512 + 1 * 2 + 0 : Int) < 0) by omega,
               show aFxShrInt (32 * 512 + 1 * 2 + 0) 9 = 32 by decide,
               show aFxAndInt (aFxShrInt (32 * 512 + 1 * 2 + 0) 1) 255 = 1 by decide,
               show aFxAndInt (32 * 512 + 1 * 2 + 0) 1 = 0 by decide,
               show ogg_checked_granule_unset_p_typed 0 200 = false by decide,
               show ogg_checked_next_st_bits_typed 10 5 1 0 false = 23 by decide,
               show ogg_checked_pick_i64_typed (decide ((1 : Int) = 0)) 7 7 = 7 by decide,
               show ogg_checked_pick_i64_typed (decide False) 7 7 = 7 by decide,
               show ogg_checked_pick_i64_typed false 0 0 = 0 by decide,
               show ogg_checked_pick_i64_typed false 0 200 = 200 by decide,
               show ogg_checked_bit_one_typed 5 2 = 0 by decide,
               show ogg_checked_bit_one_typed 5 4 = 1 by decide,
               show ogg_checked_bit_one_typed 5 1 = 1 by decide,
               ↓reduceDIte]
    rw [ogg_checked_validate_pages_loop_typed]
    have hstop2 : ogg_checked_loop_stop_rc_typed two 65339 65339 6 2 1 = 1 :=
      (ogg_loop_stop_and_finish_stream_universal two ogg_checked_ogg_meta_new_typed
        65339 65339 6 2 0 0 0 0 0 1 0 0).2.1 (by omega) rfl
    simp only [hstop2, show (1 : Int) > 0 by omega, ↓reduceDIte]
    rw [(ogg_loop_stop_and_finish_stream_universal two ogg_checked_ogg_meta_new_typed
          65339 65339 6 2 1 65029 7 1 1 1 1 23).2.2.2.2.2.2
          (Or.inr ⟨by omega, by omega, by decide⟩)]
    rfl
  rw [hres]
  refine ⟨meta_write_rc _ (by decide) _ _ _ _ _ _ _ _ _ _,
          meta_write_ref _ (by decide) _ _ _ _ _ _ _ _ _ _ 1 (by omega) (by omega),
          meta_write_ref _ (by decide) _ _ _ _ _ _ _ _ _ _ 2 (by omega) (by omega),
          meta_write_ref _ (by decide) _ _ _ _ _ _ _ _ _ _ 3 (by omega) (by omega),
          meta_write_ref _ (by decide) _ _ _ _ _ _ _ _ _ _ 4 (by omega) (by omega),
          meta_write_ref _ (by decide) _ _ _ _ _ _ _ _ _ _ 5 (by omega) (by omega),
          meta_write_ref _ (by decide) _ _ _ _ _ _ _ _ _ _ 6 (by omega) (by omega),
          meta_write_ref _ (by decide) _ _ _ _ _ _ _ _ _ _ 7 (by omega) (by omega),
          meta_write_ref _ (by decide) _ _ _ _ _ _ _ _ _ _ 8 (by omega) (by omega),
          meta_write_ref _ (by decide) _ _ _ _ _ _ _ _ _ _ 9 (by omega) (by omega)⟩

end OggCheckedProof

#print axioms OggCheckedProof.ogg_flags_and_constants_universal
#print axioms OggCheckedProof.ogg_has_magic_iff_universal
#print axioms OggCheckedProof.ogg_crc32_step_and_zeroed_checksum_universal
#print axioms OggCheckedProof.ogg_meta_new_rc_and_clear_short_universal
#print axioms OggCheckedProof.ogg_meta_fail_and_write_slots_universal
#print axioms OggCheckedProof.ogg_validate_bad_args_rc_minus1_universal
#print axioms OggCheckedProof.ogg_validate_one_page_magic_version_htype_universal
#print axioms OggCheckedProof.ogg_validate_one_page_trunc_and_caps_universal
#print axioms OggCheckedProof.ogg_validate_one_page_crc_mismatch_universal
#print axioms OggCheckedProof.ogg_granule_signed64_sentinel_and_order_universal
#print axioms OggCheckedProof.ogg_check_page_rules_bos_cont_serial_minus8_universal
#print axioms OggCheckedProof.ogg_check_page_rules_seqno_lacing_minus9_universal
#print axioms OggCheckedProof.ogg_check_page_rules_granule_minus10_and_ok_universal
#print axioms OggCheckedProof.ogg_loop_stop_and_finish_stream_universal
#print axioms OggCheckedProof.ogg_scan_lacing_bounds_and_canonical_universal
#print axioms OggCheckedProof.ogg_encode_page_size_and_check_universal
#print axioms OggCheckedProof.ogg_encode_page_into_error_untouched_and_canary_universal
#print axioms OggCheckedProof.ogg_encode_page_into_roundtrip_universal
#print axioms OggCheckedProof.ogg_encode_page_wrapper_and_err_msg_universal
#print axioms OggCheckedProof.witness_crc32_ogg_123456789
#print axioms OggCheckedProof.witness_encode_page_roundtrip_and_canary
#print axioms OggCheckedProof.witness_errors_minus1_to_minus7
#print axioms OggCheckedProof.witness_errors_minus8_to_minus12
#print axioms OggCheckedProof.witness_two_page_lacing_continuation_and_granule
