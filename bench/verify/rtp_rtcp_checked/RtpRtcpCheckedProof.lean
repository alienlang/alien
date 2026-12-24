-- @alien-proof: extracted
/-
  RtpRtcpCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, zero custom axioms,
  pure typed extraction) formal proofs for `lib/rtp_rtcp_checked.aln` (RFC 3550 /
  RFC 8285 / RFC 5761 RTP + RTCP compound packet & header-extension checked
  validator and canonical RFC 3550 RTP v2 packet encoder), extracted mechanically into
  `RtpRtcpCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import RtpRtcpCheckedExtracted

namespace RtpRtcpCheckedProof
open AlienPrelude RtpRtcpCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Private Vector, Arithmetic, Bitwise & Metadata Helpers -/

private theorem u8Len_nonneg (xs : List Int) : 0 ≤ aU8VecLenTyped xs := by
  unfold aU8VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _

private theorem i64Len_nonneg (xs : List Int) : 0 ≤ aI64VecLenTyped xs := by
  unfold aI64VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _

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
    aI64VecLenTyped (rtp_rtcp_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold rtp_rtcp_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (rtp_rtcp_checked_put_i64_typed mt i v) i = v := by
  unfold rtp_rtcp_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (rtp_rtcp_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold rtp_rtcp_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem get_i64_in_bounds (mt : List Int) (i : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    rtp_rtcp_checked_get_i64_typed mt i = aI64VecRefTyped mt i := by
  unfold rtp_rtcp_checked_get_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem meta_rc_in_bounds (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    rtp_rtcp_checked_rtp_meta_rc_typed mt = aI64VecRefTyped mt 0 := by
  unfold rtp_rtcp_checked_rtp_meta_rc_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  exact get_i64_in_bounds mt 0 (by omega) (by omega)

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (rtp_rtcp_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold rtp_rtcp_checked_meta_write_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_fail_len (mt : List Int) (e : Int) :
    aI64VecLenTyped (rtp_rtcp_checked_meta_fail_typed mt e) = aI64VecLenTyped mt := by
  unfold rtp_rtcp_checked_meta_fail_typed
  exact meta_write_len mt e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)

private theorem meta_write_ref (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (rtp_rtcp_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold rtp_rtcp_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem meta_fail_rc (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    rtp_rtcp_checked_rtp_meta_rc_typed (rtp_rtcp_checked_meta_fail_typed mt e) = e := by
  rw [meta_rc_in_bounds _ (by rw [meta_fail_len]; exact hm)]
  unfold rtp_rtcp_checked_meta_fail_typed
  rw [meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) 0 (by omega) (by omega)]
  rfl

private theorem meta_fail_ref_hi (mt : List Int) (e j : Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (hj1 : 1 ≤ j) (hj10 : j < 10) :
    aI64VecRefTyped (rtp_rtcp_checked_meta_fail_typed mt e) j = -1 := by
  unfold rtp_rtcp_checked_meta_fail_typed
  rw [meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) j (by omega) hj10]
  simp only [show j ≠ 0 by omega, ↓reduceIte, ite_self]

private theorem u8Wrap_id (v : Int) (h0 : 0 ≤ v) (h1 : v ≤ 255) : aU8Wrap v = v := by
  unfold aU8Wrap; omega

private theorem u8Wrap_bounds (v : Int) : 0 ≤ aU8Wrap v ∧ aU8Wrap v ≤ 255 := by
  unfold aU8Wrap; omega

private theorem u8Ref_bounds (xs : List Int) (i : Int) :
    0 ≤ aU8VecRefTyped xs i ∧ aU8VecRefTyped xs i ≤ 255 := by
  unfold aU8VecRefTyped; dsimp only
  by_cases hr : (if i < 0 then i + Int.ofNat xs.length else i) < 0
  · simp only [hr, ↓reduceIte]; omega
  · simp only [hr, ↓reduceIte]; exact u8Wrap_bounds _

private theorem get_u8_bounds (xs : List Int) (i : Int) :
    0 ≤ rtp_rtcp_checked_get_u8_typed xs i ∧ rtp_rtcp_checked_get_u8_typed xs i ≤ 255 := by
  unfold rtp_rtcp_checked_get_u8_typed; split
  · exact u8Ref_bounds xs i
  · omega

private theorem get_u8_in_bounds (xs : List Int) (i : Int) (h0 : 0 ≤ i)
    (h1 : i < aU8VecLenTyped xs) :
    rtp_rtcp_checked_get_u8_typed xs i = aU8VecRefTyped xs i := by
  unfold rtp_rtcp_checked_get_u8_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem get_be16_nonneg (xs : List Int) (p : Int) :
    0 ≤ rtp_rtcp_checked_get_be16_typed xs p := by
  unfold rtp_rtcp_checked_get_be16_typed
  have h0 := get_u8_bounds xs p
  have h1 := get_u8_bounds xs (p + 1)
  omega

private theorem u8Ref_set_same (xs : List Int) (i v : Int) (hi0 : 0 ≤ i)
    (hi1 : i < aU8VecLenTyped xs) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) :
    aU8VecRefTyped (aU8VecSetTyped xs i v) i = v := by
  rw [show aU8VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aU8VecRefTyped aU8VecSetTyped
  have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some,
             u8Wrap_id v hv0 hv1]

private theorem u8Ref_set_ne (xs : List Int) (i j v : Int) (hi0 : 0 ≤ i) (hj0 : 0 ≤ j)
    (hne : j ≠ i) :
    aU8VecRefTyped (aU8VecSetTyped xs i v) j = aU8VecRefTyped xs j := by
  unfold aU8VecRefTyped aU8VecSetTyped
  simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
             List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem put_u8_len (xs : List Int) (i v : Int) :
    aU8VecLenTyped (rtp_rtcp_checked_put_u8_typed xs i v) = aU8VecLenTyped xs := by
  unfold rtp_rtcp_checked_put_u8_typed; split
  · exact u8Len_set xs i v
  · rfl

private theorem put_u8_ref_same (xs : List Int) (i v : Int) (h0 : 0 ≤ i)
    (h1 : i < aU8VecLenTyped xs) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) :
    aU8VecRefTyped (rtp_rtcp_checked_put_u8_typed xs i v) i = v := by
  unfold rtp_rtcp_checked_put_u8_typed
  simp only [show ((((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) && (decide (v ≥ 0))) &&
                   (decide (v ≤ 255))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact u8Ref_set_same xs i v h0 h1 hv0 hv1

private theorem put_u8_ref_ne (xs : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aU8VecRefTyped (rtp_rtcp_checked_put_u8_typed xs i v) j = aU8VecRefTyped xs j := by
  unfold rtp_rtcp_checked_put_u8_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact u8Ref_set_ne xs i j v (by omega) hj hne
  · rfl

private theorem put_be16_len (dst : List Int) (p v : Int) :
    aU8VecLenTyped (rtp_rtcp_checked_put_be16_typed dst p v) = aU8VecLenTyped dst := by
  unfold rtp_rtcp_checked_put_be16_typed; rw [put_u8_len, put_u8_len]

private theorem put_be32_len (dst : List Int) (p v : Int) :
    aU8VecLenTyped (rtp_rtcp_checked_put_be32_typed dst p v) = aU8VecLenTyped dst := by
  unfold rtp_rtcp_checked_put_be32_typed; repeat rw [put_u8_len]

private theorem put_be16_ref_ne (dst : List Int) (p j v : Int) (hj : 0 ≤ j)
    (hne0 : j ≠ p) (hne1 : j ≠ p + 1) :
    aU8VecRefTyped (rtp_rtcp_checked_put_be16_typed dst p v) j = aU8VecRefTyped dst j := by
  unfold rtp_rtcp_checked_put_be16_typed
  rw [put_u8_ref_ne _ _ _ _ hj hne1, put_u8_ref_ne _ _ _ _ hj hne0]

private theorem put_be32_ref_ne (dst : List Int) (p j v : Int) (hj : 0 ≤ j)
    (hne0 : j ≠ p) (hne1 : j ≠ p + 1) (hne2 : j ≠ p + 2) (hne3 : j ≠ p + 3) :
    aU8VecRefTyped (rtp_rtcp_checked_put_be32_typed dst p v) j = aU8VecRefTyped dst j := by
  unfold rtp_rtcp_checked_put_be32_typed
  rw [put_u8_ref_ne _ _ _ _ hj hne3, put_u8_ref_ne _ _ _ _ hj hne2,
      put_u8_ref_ne _ _ _ _ hj hne1, put_u8_ref_ne _ _ _ _ hj hne0]

private theorem fxWrap_small (x : Int) (h0 : 0 ≤ x) (h1 : x < aFxHalf) : aFxWrap x = x := by
  unfold aFxWrap aFxModVal aFxHalf at *
  have hm : Int.emod x 2305843009213693952 = x := Int.emod_eq_of_lt h0 (by omega)
  dsimp only; rw [hm]
  simp only [show ¬ (x ≥ 1152921504606846976) by omega, ↓reduceIte]

private theorem fxAnd_255_eq (x : Int) (h0 : 0 ≤ x) (h1 : x < aFxHalf) :
    aFxAndInt x 255 = x % 256 := by
  unfold aFxAndInt
  have hmodx : Int.emod x aFxModVal = x := Int.emod_eq_of_lt h0 (by unfold aFxModVal aFxHalf at *; omega)
  have hmod255 : Int.emod 255 aFxModVal = 255 := by unfold aFxModVal; decide
  rw [hmodx, hmod255]
  have h255 : (255 : Int).toNat = 2 ^ 8 - 1 := by decide
  rw [h255, Nat.and_two_pow_sub_one_eq_mod, Int.ofNat_eq_natCast]
  have hlt_nat : x.toNat % 2 ^ 8 < 256 := Nat.mod_lt _ (by decide)
  have hlt : ((x.toNat % 2 ^ 8 : Nat) : Int) < aFxHalf := by unfold aFxHalf; omega
  rw [fxWrap_small _ (Int.natCast_nonneg _) hlt]; omega

private theorem fxAnd_15_nonneg (x : Int) : 0 ≤ aFxAndInt x 15 := by
  unfold aFxAndInt
  have h15 : (Int.emod 15 aFxModVal).toNat = 2 ^ 4 - 1 := by unfold aFxModVal; decide
  rw [h15, Nat.and_two_pow_sub_one_eq_mod, Int.ofNat_eq_natCast]
  have hlt_nat : (Int.emod x aFxModVal).toNat % 2 ^ 4 < 16 := Nat.mod_lt _ (by decide)
  have hlt : (((Int.emod x aFxModVal).toNat % 2 ^ 4 : Nat) : Int) < aFxHalf := by unfold aFxHalf; omega
  rw [fxWrap_small _ (Int.natCast_nonneg _) hlt]; exact Int.natCast_nonneg _

private theorem fxShr_nonneg_eq (x s : Int) (hx0 : 0 ≤ x) (hx1 : x < aFxHalf)
    (hs0 : 0 ≤ s) (hs1 : s < 64) :
    aFxShrInt x s = x / ((2 : Int) ^ s.toNat) := by
  unfold aFxShrInt
  have hws : aFxWrap s = s := fxWrap_small s hs0 (by unfold aFxHalf; omega)
  have hms : (Int.emod s 64).toNat = s.toNat := by
    change (s % 64).toNat = s.toNat
    rw [Int.emod_eq_of_lt hs0 hs1]
  have hwx : aFxWrap x = x := fxWrap_small x hx0 hx1
  simp only [hws, hms, hwx]
  have hpow : (1 : Int) ≤ (2 : Int) ^ s.toNat := by
    have : 1 ≤ 2 ^ s.toNat := Nat.one_le_two_pow
    exact_mod_cast this
  have hdiv : Int.fdiv x ((2 : Int) ^ s.toNat) = x / ((2 : Int) ^ s.toNat) := by
    rw [Int.fdiv_eq_ediv]; omega
  rw [hdiv]
  have hle : x / ((2 : Int) ^ s.toNat) ≤ x := Int.ediv_le_self _ hx0
  exact fxWrap_small _ (Int.ediv_nonneg hx0 (by omega)) (by omega)

private theorem fxAnd_255_bounds (x : Int) (h0 : 0 ≤ x) (h1 : x < aFxHalf) :
    0 ≤ aFxAndInt x 255 ∧ aFxAndInt x 255 ≤ 255 := by
  rw [fxAnd_255_eq x h0 h1]; omega

private theorem put_be16_bytes (dst : List Int) (p v : Int) (hp0 : 0 ≤ p)
    (hp1 : p + 2 ≤ aU8VecLenTyped dst) (hv0 : 0 ≤ v) (hv1 : v ≤ 65535) :
    aU8VecRefTyped (rtp_rtcp_checked_put_be16_typed dst p v) p = (v / 256) % 256 ∧
    aU8VecRefTyped (rtp_rtcp_checked_put_be16_typed dst p v) (p + 1) = v % 256 := by
  have hhalf : v < aFxHalf := by unfold aFxHalf; omega
  have hs8 : aFxShrInt v 8 = v / 256 := by
    rw [fxShr_nonneg_eq v 8 hv0 hhalf (by omega) (by omega)]; rfl
  have hb0 : aFxAndInt (aFxShrInt v 8) 255 = (v / 256) % 256 := by
    rw [hs8, fxAnd_255_eq (v / 256) (by omega) (by unfold aFxHalf; omega)]
  have hb1 : aFxAndInt v 255 = v % 256 := fxAnd_255_eq v hv0 hhalf
  unfold rtp_rtcp_checked_put_be16_typed
  rw [hb0, hb1]
  refine ⟨?_, ?_⟩
  · rw [put_u8_ref_ne _ _ _ _ hp0 (by omega)]
    exact put_u8_ref_same dst p ((v / 256) % 256) hp0 (by omega) (by omega) (by omega)
  · exact put_u8_ref_same _ (p + 1) (v % 256) (by omega) (by rw [put_u8_len]; omega) (by omega) (by omega)

private theorem put_be32_bytes (dst : List Int) (p v : Int) (hp0 : 0 ≤ p)
    (hp1 : p + 4 ≤ aU8VecLenTyped dst) (hv0 : 0 ≤ v) (hv1 : v ≤ 4294967295) :
    aU8VecRefTyped (rtp_rtcp_checked_put_be32_typed dst p v) p = (v / 16777216) % 256 ∧
    aU8VecRefTyped (rtp_rtcp_checked_put_be32_typed dst p v) (p + 1) = (v / 65536) % 256 ∧
    aU8VecRefTyped (rtp_rtcp_checked_put_be32_typed dst p v) (p + 2) = (v / 256) % 256 ∧
    aU8VecRefTyped (rtp_rtcp_checked_put_be32_typed dst p v) (p + 3) = v % 256 := by
  have hhalf : v < aFxHalf := by unfold aFxHalf; omega
  have hs24 : aFxShrInt v 24 = v / 16777216 := by
    rw [fxShr_nonneg_eq v 24 hv0 hhalf (by omega) (by omega)]; rfl
  have hs16 : aFxShrInt v 16 = v / 65536 := by
    rw [fxShr_nonneg_eq v 16 hv0 hhalf (by omega) (by omega)]; rfl
  have hs8 : aFxShrInt v 8 = v / 256 := by
    rw [fxShr_nonneg_eq v 8 hv0 hhalf (by omega) (by omega)]; rfl
  have hb0 : aFxAndInt (aFxShrInt v 24) 255 = (v / 16777216) % 256 := by
    rw [hs24, fxAnd_255_eq (v / 16777216) (by omega) (by unfold aFxHalf; omega)]
  have hb1 : aFxAndInt (aFxShrInt v 16) 255 = (v / 65536) % 256 := by
    rw [hs16, fxAnd_255_eq (v / 65536) (by omega) (by unfold aFxHalf; omega)]
  have hb2 : aFxAndInt (aFxShrInt v 8) 255 = (v / 256) % 256 := by
    rw [hs8, fxAnd_255_eq (v / 256) (by omega) (by unfold aFxHalf; omega)]
  have hb3 : aFxAndInt v 255 = v % 256 := fxAnd_255_eq v hv0 hhalf
  unfold rtp_rtcp_checked_put_be32_typed
  rw [hb0, hb1, hb2, hb3]
  refine ⟨?_, ?_, ?_, ?_⟩
  · rw [put_u8_ref_ne _ _ _ _ hp0 (by omega), put_u8_ref_ne _ _ _ _ hp0 (by omega),
        put_u8_ref_ne _ _ _ _ hp0 (by omega)]
    exact put_u8_ref_same dst p _ hp0 (by omega) (by omega) (by omega)
  · rw [put_u8_ref_ne _ _ _ _ (by omega) (by omega), put_u8_ref_ne _ _ _ _ (by omega) (by omega)]
    exact put_u8_ref_same _ (p + 1) _ (by omega) (by rw [put_u8_len]; omega) (by omega) (by omega)
  · rw [put_u8_ref_ne _ _ _ _ (by omega) (by omega)]
    exact put_u8_ref_same _ (p + 2) _ (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)
  · exact put_u8_ref_same _ (p + 3) _ (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)

/-! ## Section 2: Constants, Flags, Span, Error Messages, Metadata & Argument Guards -/

/-- Theorem 1: Flag constants, `max-fixnum`, `rtp-flags-valid?`, exact `flag-set?` bit decode for
    all 5 bits `{1, 2, 4, 8, 16}` (and false elsewhere), and `check-span` exact characterizations. -/
theorem rtp_flags_constants_and_span_universal (flags bit n off slen : Int) :
    rtp_rtcp_checked_rtp_flag_none_typed = 0 ∧
    rtp_rtcp_checked_rtp_flag_rfc5761_mux_typed = 1 ∧
    rtp_rtcp_checked_rtp_flag_forbid_extensions_typed = 2 ∧
    rtp_rtcp_checked_rtp_flag_forbid_padding_typed = 4 ∧
    rtp_rtcp_checked_rtp_flag_forbid_nonzero_pad_typed = 8 ∧
    rtp_rtcp_checked_rtp_flag_strict_rtcp_compound_typed = 16 ∧
    rtp_rtcp_checked_max_fixnum_typed = 1152921504606846975 ∧
    (rtp_rtcp_checked_rtp_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 31) ∧
    (rtp_rtcp_checked_flag_set_p_typed flags 1 = decide (Int.fmod flags 2 = 1)) ∧
    (rtp_rtcp_checked_flag_set_p_typed flags 2 = decide (Int.fmod (Int.fdiv flags 2) 2 = 1)) ∧
    (rtp_rtcp_checked_flag_set_p_typed flags 4 = decide (Int.fmod (Int.fdiv flags 4) 2 = 1)) ∧
    (rtp_rtcp_checked_flag_set_p_typed flags 8 = decide (Int.fmod (Int.fdiv flags 8) 2 = 1)) ∧
    (rtp_rtcp_checked_flag_set_p_typed flags 16 = decide (Int.fmod (Int.fdiv flags 16) 2 = 1)) ∧
    ((bit ≠ 1 ∧ bit ≠ 2 ∧ bit ≠ 4 ∧ bit ≠ 8 ∧ bit ≠ 16) →
      rtp_rtcp_checked_flag_set_p_typed flags bit = false) ∧
    (rtp_rtcp_checked_check_span_typed n off slen = true ↔
      0 ≤ n ∧ 0 ≤ off ∧ off ≤ n ∧ 0 ≤ slen ∧ slen ≤ n - off) := by
  refine ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold rtp_rtcp_checked_rtp_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
  · unfold rtp_rtcp_checked_flag_set_p_typed; simp only [↓reduceDIte]
  · unfold rtp_rtcp_checked_flag_set_p_typed
    simp only [show (2 : Int) ≠ 1 by omega, ↓reduceDIte]
  · unfold rtp_rtcp_checked_flag_set_p_typed
    simp only [show (4 : Int) ≠ 1 by omega, show (4 : Int) ≠ 2 by omega, ↓reduceDIte]
  · unfold rtp_rtcp_checked_flag_set_p_typed
    simp only [show (8 : Int) ≠ 1 by omega, show (8 : Int) ≠ 2 by omega,
               show (8 : Int) ≠ 4 by omega, ↓reduceDIte]
  · unfold rtp_rtcp_checked_flag_set_p_typed
    simp only [show (16 : Int) ≠ 1 by omega, show (16 : Int) ≠ 2 by omega,
               show (16 : Int) ≠ 4 by omega, show (16 : Int) ≠ 8 by omega, ↓reduceDIte]
  · intro hne
    unfold rtp_rtcp_checked_flag_set_p_typed
    simp only [hne.1, hne.2.1, hne.2.2.1, hne.2.2.2.1, hne.2.2.2.2, ↓reduceDIte]
  · unfold rtp_rtcp_checked_check_span_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
    constructor <;> (intro h; omega)

private def asciiBytes (s : String) : List UInt8 :=
  s.toList.map (fun c => UInt8.ofNat c.toNat)

/-- Theorem 2: `rtp-err-msg` returns exact diagnostic strings for `-1..-12` and `"rtp_rtcp: malformed"`
    elsewhere (always non-empty); `rtp-meta-new` allocates 10 slots initialized to `-1`;
    `rtp-meta-rc` returns `-1` on short metadata (`< 10`) and `meta[0]` otherwise. -/
theorem rtp_err_msg_and_meta_new_universal (r : Int) (mt : List Int) :
    (rtp_rtcp_checked_rtp_err_msg_typed r).length > 0 ∧
    rtp_rtcp_checked_rtp_err_msg_typed (-1) =
      asciiBytes "rtp_rtcp: bad arguments, bounds, flags, caps, or undersized meta" ∧
    rtp_rtcp_checked_rtp_err_msg_typed (-2) =
      asciiBytes "rtp_rtcp: truncated RTP (<12 B) or RTCP (<4 B) packet" ∧
    rtp_rtcp_checked_rtp_err_msg_typed (-3) =
      asciiBytes "rtp_rtcp: invalid RTP/RTCP version (!= 2)" ∧
    rtp_rtcp_checked_rtp_err_msg_typed (-4) =
      asciiBytes "rtp_rtcp: RTP CSRC bounds overflow or reserved/forbidden PT (72..73 / RFC 5761 64..95)" ∧
    rtp_rtcp_checked_rtp_err_msg_typed (-5) =
      asciiBytes "rtp_rtcp: malformed, truncated, or forbidden RTP header extension" ∧
    rtp_rtcp_checked_rtp_err_msg_typed (-6) =
      asciiBytes "rtp_rtcp: invalid, underflow, forbidden, or non-zero padding" ∧
    rtp_rtcp_checked_rtp_err_msg_typed (-7) =
      asciiBytes "rtp_rtcp: unknown RTCP PT, length overrun, or trailing partial bytes" ∧
    rtp_rtcp_checked_rtp_err_msg_typed (-8) =
      asciiBytes "rtp_rtcp: malformed RTCP SR/RR bounds or RFC 3550 s6.1 compound violation" ∧
    rtp_rtcp_checked_rtp_err_msg_typed (-9) =
      asciiBytes "rtp_rtcp: malformed RTCP SDES, BYE, APP, RTPFB/PSFB, XR, or AVB/RSI block" ∧
    rtp_rtcp_checked_rtp_err_msg_typed (-10) =
      asciiBytes "rtp_rtcp: RTCP compound sub-packet count exceeds max-rtcp-pkts" ∧
    rtp_rtcp_checked_rtp_err_msg_typed (-11) =
      asciiBytes "rtp_rtcp: payload length exceeds max-payload" ∧
    rtp_rtcp_checked_rtp_err_msg_typed (-12) =
      asciiBytes "rtp_rtcp: encoder invalid arguments or destination buffer too small" ∧
    ((r < -12 ∨ r > -1) →
      rtp_rtcp_checked_rtp_err_msg_typed r = asciiBytes "rtp_rtcp: malformed") ∧
    aI64VecLenTyped rtp_rtcp_checked_rtp_meta_new_typed = 10 ∧
    (∀ i : Int, 0 ≤ i → i < 10 → aI64VecRefTyped rtp_rtcp_checked_rtp_meta_new_typed i = -1) ∧
    (aI64VecLenTyped mt < 10 → rtp_rtcp_checked_rtp_meta_rc_typed mt = -1) ∧
    (10 ≤ aI64VecLenTyped mt → rtp_rtcp_checked_rtp_meta_rc_typed mt = aI64VecRefTyped mt 0) := by
  refine ⟨?_, by decide, by decide, by decide, by decide, by decide, by decide,
          by decide, by decide, by decide, by decide, by decide, by decide, ?_, ?_, ?_, ?_, ?_⟩
  · unfold rtp_rtcp_checked_rtp_err_msg_typed
    by_cases h1 : r = -1; · simp only [h1, ↓reduceDIte]; decide
    simp only [h1, ↓reduceDIte]
    by_cases h2 : r = -2; · simp only [h2, ↓reduceDIte]; decide
    simp only [h2, ↓reduceDIte]
    by_cases h3 : r = -3; · simp only [h3, ↓reduceDIte]; decide
    simp only [h3, ↓reduceDIte]
    by_cases h4 : r = -4; · simp only [h4, ↓reduceDIte]; decide
    simp only [h4, ↓reduceDIte]
    by_cases h5 : r = -5; · simp only [h5, ↓reduceDIte]; decide
    simp only [h5, ↓reduceDIte]
    by_cases h6 : r = -6; · simp only [h6, ↓reduceDIte]; decide
    simp only [h6, ↓reduceDIte]
    by_cases h7 : r = -7; · simp only [h7, ↓reduceDIte]; decide
    simp only [h7, ↓reduceDIte]
    by_cases h8 : r = -8; · simp only [h8, ↓reduceDIte]; decide
    simp only [h8, ↓reduceDIte]
    by_cases h9 : r = -9; · simp only [h9, ↓reduceDIte]; decide
    simp only [h9, ↓reduceDIte]
    by_cases h10 : r = -10; · simp only [h10, ↓reduceDIte]; decide
    simp only [h10, ↓reduceDIte]
    by_cases h11 : r = -11; · simp only [h11, ↓reduceDIte]; decide
    simp only [h11, ↓reduceDIte]
    by_cases h12 : r = -12; · simp only [h12, ↓reduceDIte]; decide
    simp only [h12, ↓reduceDIte]; decide
  · intro hor
    unfold rtp_rtcp_checked_rtp_err_msg_typed
    simp only [show r ≠ -1 by omega, show r ≠ -2 by omega, show r ≠ -3 by omega,
               show r ≠ -4 by omega, show r ≠ -5 by omega, show r ≠ -6 by omega,
               show r ≠ -7 by omega, show r ≠ -8 by omega, show r ≠ -9 by omega,
               show r ≠ -10 by omega, show r ≠ -11 by omega, show r ≠ -12 by omega,
               ↓reduceDIte]
    decide
  · decide
  · intro i hi0 hi1
    have hc : i = 0 ∨ i = 1 ∨ i = 2 ∨ i = 3 ∨ i = 4 ∨ i = 5 ∨ i = 6 ∨ i = 7 ∨ i = 8 ∨ i = 9 := by omega
    rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  · intro hlt
    unfold rtp_rtcp_checked_rtp_meta_rc_typed
    simp only [hlt, ↓reduceDIte]
  · intro hge; exact meta_rc_in_bounds mt hge

private theorem clear_short_meta_loop_props (mt : List Int) (rem : Int) (hrem : 0 ≤ rem)
    (hle : rem ≤ aI64VecLenTyped mt) :
    aI64VecLenTyped (rtp_rtcp_checked_clear_short_meta_loop_typed mt rem hrem) = aI64VecLenTyped mt ∧
    (∀ j : Int, 0 ≤ j → j < rem →
      aI64VecRefTyped (rtp_rtcp_checked_clear_short_meta_loop_typed mt rem hrem) j = -1) ∧
    (∀ j : Int, rem ≤ j →
      aI64VecRefTyped (rtp_rtcp_checked_clear_short_meta_loop_typed mt rem hrem) j =
        aI64VecRefTyped mt j) := by
  induction hn : rem.toNat generalizing mt rem with
  | zero =>
    have h0 : rem ≤ 0 := by omega
    rw [rtp_rtcp_checked_clear_short_meta_loop_typed]
    simp only [h0, ↓reduceDIte]
    exact ⟨trivial, fun j hj0 hj1 => by omega, fun _ _ => trivial⟩
  | succ k ih =>
    have hpos : ¬ (rem ≤ 0) := by omega
    rw [rtp_rtcp_checked_clear_short_meta_loop_typed]
    simp only [hpos, ↓reduceDIte]
    have h1 : 0 ≤ rem - 1 := by omega
    have hmt1 : aI64VecLenTyped (rtp_rtcp_checked_put_i64_typed mt (rem - 1) (-1)) = aI64VecLenTyped mt :=
      put_i64_len mt (rem - 1) (-1)
    have hrec := ih (rtp_rtcp_checked_put_i64_typed mt (rem - 1) (-1)) (rem - 1) h1 (by omega) (by omega)
    refine ⟨by rw [hrec.1, hmt1], ?_, ?_⟩
    · intro j hj0 hj1
      by_cases hj : j < rem - 1
      · exact hrec.2.1 j hj0 hj
      · have hjeq : j = rem - 1 := by omega
        subst hjeq
        rw [hrec.2.2 (rem - 1) (by omega)]
        exact put_i64_ref_same mt (rem - 1) (-1) (by omega) (by omega)
    · intro j hj
      rw [hrec.2.2 j (by omega)]
      exact put_i64_ref_ne mt (rem - 1) j (-1) (by omega) (by omega)

/-- Theorem 3: `clear-short-meta` preserves length and clears every slot `0..len(meta)-1` to `-1`,
    and all three `*-validate-into` entry points invoke it when `len(meta) < 10`. -/
theorem rtp_clear_short_meta_universal (buf mt : List Int) (off slen flags meb mee mrp mp : Int) :
    aI64VecLenTyped (rtp_rtcp_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt ∧
    (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped mt →
      aI64VecRefTyped (rtp_rtcp_checked_clear_short_meta_typed mt) j = -1) ∧
    (aI64VecLenTyped mt < 10 →
      rtp_rtcp_checked_rtp_validate_into_typed buf off slen flags meb mee mp mt =
        rtp_rtcp_checked_clear_short_meta_typed mt ∧
      rtp_rtcp_checked_rtcp_validate_into_typed buf off slen flags mrp mp mt =
        rtp_rtcp_checked_clear_short_meta_typed mt ∧
      rtp_rtcp_checked_rtp_rtcp_validate_into_typed buf off slen flags meb mee mrp mp mt =
        rtp_rtcp_checked_clear_short_meta_typed mt) := by
  have hlen_nn := i64Len_nonneg mt
  have hclear :
      aI64VecLenTyped (rtp_rtcp_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt ∧
      (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped mt →
        aI64VecRefTyped (rtp_rtcp_checked_clear_short_meta_typed mt) j = -1) := by
    unfold rtp_rtcp_checked_clear_short_meta_typed; dsimp only
    by_cases h0 : aI64VecLenTyped mt ≤ 0
    · simp only [h0, ↓reduceDIte]
      exact ⟨trivial, fun j hj0 hj1 => by omega⟩
    · simp only [h0, ↓reduceDIte]
      have hp := clear_short_meta_loop_props mt (aI64VecLenTyped mt) (by omega) (by omega)
      exact ⟨hp.1, hp.2.1⟩
  refine ⟨hclear.1, hclear.2, ?_⟩
  intro hshort
  refine ⟨?_, ?_, ?_⟩
  · unfold rtp_rtcp_checked_rtp_validate_into_typed; simp only [hshort, ↓reduceDIte]
  · unfold rtp_rtcp_checked_rtcp_validate_into_typed; simp only [hshort, ↓reduceDIte]
  · unfold rtp_rtcp_checked_rtp_rtcp_validate_into_typed; simp only [hshort, ↓reduceDIte]

/-- Theorem 4: Universal `-1` argument, span, flag, and `MAX_FIXNUM` cap guards across all three
    `*-validate-into` validators (when `len(meta) >= 10`), and exact forwarding of valid
    arguments, including all policy flags, by the dedicated RTP and RTCP validators. -/
theorem rtp_validate_bad_args_and_caps_universal
    (buf mt : List Int) (off slen flags meb mee mrp mp : Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    ((rtp_rtcp_checked_check_span_typed (aU8VecLenTyped buf) off slen = false ∨
      rtp_rtcp_checked_rtp_flags_valid_p_typed flags = false ∨
      meb < 0 ∨ meb > rtp_rtcp_checked_max_fixnum_typed ∨
      mee < 0 ∨ mee > rtp_rtcp_checked_max_fixnum_typed ∨
      mp < 0 ∨ mp > rtp_rtcp_checked_max_fixnum_typed) →
      rtp_rtcp_checked_rtp_validate_into_typed buf off slen flags meb mee mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-1) ∧
      rtp_rtcp_checked_rtp_meta_rc_typed
        (rtp_rtcp_checked_rtp_validate_into_typed buf off slen flags meb mee mp mt) = -1) ∧
    ((rtp_rtcp_checked_check_span_typed (aU8VecLenTyped buf) off slen = false ∨
      rtp_rtcp_checked_rtp_flags_valid_p_typed flags = false ∨
      mrp < 1 ∨ mrp > rtp_rtcp_checked_max_fixnum_typed ∨
      mp < 0 ∨ mp > rtp_rtcp_checked_max_fixnum_typed) →
      rtp_rtcp_checked_rtcp_validate_into_typed buf off slen flags mrp mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-1) ∧
      rtp_rtcp_checked_rtp_meta_rc_typed
        (rtp_rtcp_checked_rtcp_validate_into_typed buf off slen flags mrp mp mt) = -1) ∧
    ((rtp_rtcp_checked_check_span_typed (aU8VecLenTyped buf) off slen = false ∨
      rtp_rtcp_checked_rtp_flags_valid_p_typed flags = false ∨
      meb < 0 ∨ meb > rtp_rtcp_checked_max_fixnum_typed ∨
      mee < 0 ∨ mee > rtp_rtcp_checked_max_fixnum_typed ∨
      mrp < 1 ∨ mrp > rtp_rtcp_checked_max_fixnum_typed ∨
      mp < 0 ∨ mp > rtp_rtcp_checked_max_fixnum_typed) →
      rtp_rtcp_checked_rtp_rtcp_validate_into_typed buf off slen flags meb mee mrp mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-1) ∧
      rtp_rtcp_checked_rtp_meta_rc_typed
        (rtp_rtcp_checked_rtp_rtcp_validate_into_typed buf off slen flags meb mee mrp mp mt) = -1) ∧
    (rtp_rtcp_checked_check_span_typed (aU8VecLenTyped buf) off slen = true →
      rtp_rtcp_checked_rtp_flags_valid_p_typed flags = true →
      0 ≤ meb → meb ≤ rtp_rtcp_checked_max_fixnum_typed →
      0 ≤ mee → mee ≤ rtp_rtcp_checked_max_fixnum_typed →
      0 ≤ mp → mp ≤ rtp_rtcp_checked_max_fixnum_typed →
      rtp_rtcp_checked_rtp_validate_into_typed buf off slen flags meb mee mp mt =
        rtp_rtcp_checked_validate_rtp_body_typed buf off slen flags meb mee mp mt) ∧
    (rtp_rtcp_checked_check_span_typed (aU8VecLenTyped buf) off slen = true →
      rtp_rtcp_checked_rtp_flags_valid_p_typed flags = true →
      1 ≤ mrp → mrp ≤ rtp_rtcp_checked_max_fixnum_typed →
      0 ≤ mp → mp ≤ rtp_rtcp_checked_max_fixnum_typed →
      rtp_rtcp_checked_rtcp_validate_into_typed buf off slen flags mrp mp mt =
        rtp_rtcp_checked_validate_rtcp_body_typed buf off slen flags mrp mp mt) := by
  have hge : ¬ (aI64VecLenTyped mt < 10) := by omega
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hbad
    have hcond :
        (if _h : (!(rtp_rtcp_checked_check_span_typed (aU8VecLenTyped buf) off slen)) = true then true else
         if _h : (!(rtp_rtcp_checked_rtp_flags_valid_p_typed flags)) = true then true else
         if _h : meb < 0 then true else
         if _h : meb > rtp_rtcp_checked_max_fixnum_typed then true else
         if _h : mee < 0 then true else
         if _h : mee > rtp_rtcp_checked_max_fixnum_typed then true else
         if _h : mp < 0 then true else
         decide (mp > rtp_rtcp_checked_max_fixnum_typed)) = true := by
      rcases hbad with h | h | h | h | h | h | h | h
      · simp only [h, Bool.not_false, ↓reduceDIte]
      · split; · rfl
        simp only [h, Bool.not_false, ↓reduceDIte]
      · repeat (first | rfl | (simp only [h, ↓reduceDIte]; rfl) | (split <;> try rfl))
      · repeat (first | rfl | (simp only [h, ↓reduceDIte]; rfl) | (split <;> try rfl))
      · repeat (first | rfl | (simp only [h, ↓reduceDIte]; rfl) | (split <;> try rfl))
      · repeat (first | rfl | (simp only [h, ↓reduceDIte]; rfl) | (split <;> try rfl))
      · repeat (first | rfl | (simp only [h, ↓reduceDIte]; rfl) | (split <;> try rfl))
      · repeat (first | rfl | (simp only [decide_eq_true_eq]; exact h) | (split <;> try rfl))
    have heq : rtp_rtcp_checked_rtp_validate_into_typed buf off slen flags meb mee mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-1) := by
      unfold rtp_rtcp_checked_rtp_validate_into_typed
      simp only [hge, hcond, ↓reduceDIte]
    exact ⟨heq, by rw [heq]; exact meta_fail_rc mt (-1) hm⟩
  · intro hbad
    have hcond :
        (if _h : (!(rtp_rtcp_checked_check_span_typed (aU8VecLenTyped buf) off slen)) = true then true else
         if _h : (!(rtp_rtcp_checked_rtp_flags_valid_p_typed flags)) = true then true else
         if _h : mrp < 1 then true else
         if _h : mrp > rtp_rtcp_checked_max_fixnum_typed then true else
         if _h : mp < 0 then true else
         decide (mp > rtp_rtcp_checked_max_fixnum_typed)) = true := by
      rcases hbad with h | h | h | h | h | h
      · simp only [h, Bool.not_false, ↓reduceDIte]
      · split; · rfl
        simp only [h, Bool.not_false, ↓reduceDIte]
      · repeat (first | rfl | (simp only [h, ↓reduceDIte]; rfl) | (split <;> try rfl))
      · repeat (first | rfl | (simp only [h, ↓reduceDIte]; rfl) | (split <;> try rfl))
      · repeat (first | rfl | (simp only [h, ↓reduceDIte]; rfl) | (split <;> try rfl))
      · repeat (first | rfl | (simp only [decide_eq_true_eq]; exact h) | (split <;> try rfl))
    have heq : rtp_rtcp_checked_rtcp_validate_into_typed buf off slen flags mrp mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-1) := by
      unfold rtp_rtcp_checked_rtcp_validate_into_typed
      simp only [hge, hcond, ↓reduceDIte]
    exact ⟨heq, by rw [heq]; exact meta_fail_rc mt (-1) hm⟩
  · intro hbad
    have hcond :
        (if _h : (!(rtp_rtcp_checked_check_span_typed (aU8VecLenTyped buf) off slen)) = true then true else
         if _h : (!(rtp_rtcp_checked_rtp_flags_valid_p_typed flags)) = true then true else
         if _h : meb < 0 then true else
         if _h : meb > rtp_rtcp_checked_max_fixnum_typed then true else
         if _h : mee < 0 then true else
         if _h : mee > rtp_rtcp_checked_max_fixnum_typed then true else
         if _h : mrp < 1 then true else
         if _h : mrp > rtp_rtcp_checked_max_fixnum_typed then true else
         if _h : mp < 0 then true else
         decide (mp > rtp_rtcp_checked_max_fixnum_typed)) = true := by
      rcases hbad with h | h | h | h | h | h | h | h | h | h
      · simp only [h, Bool.not_false, ↓reduceDIte]
      · split; · rfl
        simp only [h, Bool.not_false, ↓reduceDIte]
      · repeat (first | rfl | (simp only [h, ↓reduceDIte]; rfl) | (split <;> try rfl))
      · repeat (first | rfl | (simp only [h, ↓reduceDIte]; rfl) | (split <;> try rfl))
      · repeat (first | rfl | (simp only [h, ↓reduceDIte]; rfl) | (split <;> try rfl))
      · repeat (first | rfl | (simp only [h, ↓reduceDIte]; rfl) | (split <;> try rfl))
      · repeat (first | rfl | (simp only [h, ↓reduceDIte]; rfl) | (split <;> try rfl))
      · repeat (first | rfl | (simp only [h, ↓reduceDIte]; rfl) | (split <;> try rfl))
      · repeat (first | rfl | (simp only [h, ↓reduceDIte]; rfl) | (split <;> try rfl))
      · repeat (first | rfl | (simp only [decide_eq_true_eq]; exact h) | (split <;> try rfl))
    have heq : rtp_rtcp_checked_rtp_rtcp_validate_into_typed buf off slen flags meb mee mrp mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-1) := by
      unfold rtp_rtcp_checked_rtp_rtcp_validate_into_typed
      simp only [hge, hcond, ↓reduceDIte]
    exact ⟨heq, by rw [heq]; exact meta_fail_rc mt (-1) hm⟩
  · intro hs hf hb0 hb1 he0 he1 hp0 hp1
    simp only [rtp_rtcp_checked_rtp_validate_into_typed, hge, hs, hf, Bool.not_true,
      Bool.false_eq_true, Int.not_lt.mpr hb0, Int.not_lt.mpr hb1, Int.not_lt.mpr he0, Int.not_lt.mpr he1,
      Int.not_lt.mpr hp0, decide_eq_false (Int.not_lt.mpr hp1), ↓reduceDIte]
  · intro hs hf hr0 hr1 hp0 hp1
    simp only [rtp_rtcp_checked_rtcp_validate_into_typed, hge, hs, hf, Bool.not_true,
      Bool.false_eq_true, Int.not_lt.mpr hr0, Int.not_lt.mpr hr1, Int.not_lt.mpr hp0,
      decide_eq_false (Int.not_lt.mpr hp1), ↓reduceDIte]

private theorem flag_set_fxOr_1 (flags : Int) (h0 : 0 ≤ flags) (h1 : flags ≤ 31) :
    rtp_rtcp_checked_flag_set_p_typed
      (aFxOrInt flags rtp_rtcp_checked_rtp_flag_rfc5761_mux_typed) 1 = true := by
  have hc : flags = 0 ∨ flags = 1 ∨ flags = 2 ∨ flags = 3 ∨ flags = 4 ∨ flags = 5 ∨ flags = 6 ∨ flags = 7 ∨
            flags = 8 ∨ flags = 9 ∨ flags = 10 ∨ flags = 11 ∨ flags = 12 ∨ flags = 13 ∨ flags = 14 ∨ flags = 15 ∨
            flags = 16 ∨ flags = 17 ∨ flags = 18 ∨ flags = 19 ∨ flags = 20 ∨ flags = 21 ∨ flags = 22 ∨ flags = 23 ∨
            flags = 24 ∨ flags = 25 ∨ flags = 26 ∨ flags = 27 ∨ flags = 28 ∨ flags = 29 ∨ flags = 30 ∨ flags = 31 := by omega
  rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
                 rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide

private theorem fxAnd_127_small (x : Int) (h0 : 0 ≤ x) (h1 : x ≤ 127) :
    aFxAndInt x 127 = x := by
  unfold aFxAndInt
  have hmodx : Int.emod x aFxModVal = x := Int.emod_eq_of_lt h0 (by unfold aFxModVal; omega)
  have hmod127 : Int.emod 127 aFxModVal = 127 := by unfold aFxModVal; decide
  rw [hmodx, hmod127]
  have h127 : (127 : Int).toNat = 2 ^ 7 - 1 := by decide
  rw [h127, Nat.and_two_pow_sub_one_eq_mod, Int.ofNat_eq_natCast]
  have hlt : ((x.toNat % 2 ^ 7 : Nat) : Int) < aFxHalf := by unfold aFxHalf; omega
  rw [fxWrap_small _ (Int.natCast_nonneg _) hlt]; omega

/-- Theorem 5: exact scalar wrapper forwarding, `rtp-rtcp-valid?` iff `rc >= 0`, and RFC 5761 s4 auto-demux
    routing (`slen < 4 -> -2`, `ver != 2 -> -3`, `192 <= b1 <= 223 -> RTCP` so unsupported RTCP
    PTs in `192..199` / `210..223` fail closed with `-7`, else RTP with forced
    `RTP-FLAG-RFC5761-MUX` so `M=0, PT=64..95` fails closed with `-4`). -/
theorem rtp_rtcp_demux_and_valid_iff_universal
    (buf mt : List Int) (off slen flags meb mee mrp mp : Int)
    (hm : 10 ≤ aI64VecLenTyped mt)
    (hspan : rtp_rtcp_checked_check_span_typed (aU8VecLenTyped buf) off slen = true)
    (hfl : rtp_rtcp_checked_rtp_flags_valid_p_typed flags = true)
    (hmeb0 : 0 ≤ meb) (hmeb1 : meb ≤ rtp_rtcp_checked_max_fixnum_typed)
    (hmee0 : 0 ≤ mee) (hmee1 : mee ≤ rtp_rtcp_checked_max_fixnum_typed)
    (hmrp0 : 1 ≤ mrp) (hmrp1 : mrp ≤ rtp_rtcp_checked_max_fixnum_typed)
    (hmp0 : 0 ≤ mp) (hmp1 : mp ≤ rtp_rtcp_checked_max_fixnum_typed) :
    (rtp_rtcp_checked_rtp_rtcp_valid_p_typed buf off slen flags meb mee mrp mp = true ↔
      rtp_rtcp_checked_rtp_rtcp_validate_typed buf off slen flags meb mee mrp mp ≥ 0) ∧
    (slen < 4 →
      rtp_rtcp_checked_rtp_rtcp_validate_into_typed buf off slen flags meb mee mrp mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-2)) ∧
    (4 ≤ slen → aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 ≠ 2 →
      rtp_rtcp_checked_rtp_rtcp_validate_into_typed buf off slen flags meb mee mrp mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-3)) ∧
    (4 ≤ slen → aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 = 2 →
      192 ≤ rtp_rtcp_checked_get_u8_typed buf (off + 1) →
      rtp_rtcp_checked_get_u8_typed buf (off + 1) ≤ 223 →
      rtp_rtcp_checked_rtp_rtcp_validate_into_typed buf off slen flags meb mee mrp mp mt =
        rtp_rtcp_checked_validate_rtcp_body_typed buf off slen flags mrp mp mt) ∧
    (4 ≤ slen → aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 = 2 →
      (rtp_rtcp_checked_get_u8_typed buf (off + 1) < 192 ∨
       rtp_rtcp_checked_get_u8_typed buf (off + 1) > 223) →
      rtp_rtcp_checked_rtp_rtcp_validate_into_typed buf off slen flags meb mee mrp mp mt =
        rtp_rtcp_checked_validate_rtp_body_typed buf off slen
          (aFxOrInt flags rtp_rtcp_checked_rtp_flag_rfc5761_mux_typed) meb mee mp mt) ∧
    (4 ≤ slen → slen ≤ mp → aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 = 2 →
      ((192 ≤ rtp_rtcp_checked_get_u8_typed buf (off + 1) ∧
        rtp_rtcp_checked_get_u8_typed buf (off + 1) ≤ 199) ∨
       (210 ≤ rtp_rtcp_checked_get_u8_typed buf (off + 1) ∧
        rtp_rtcp_checked_get_u8_typed buf (off + 1) ≤ 223)) →
      rtp_rtcp_checked_rtp_meta_rc_typed
        (rtp_rtcp_checked_rtp_rtcp_validate_into_typed buf off slen flags meb mee mrp mp mt) = -7) ∧
    (12 ≤ slen → aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 = 2 →
      64 ≤ rtp_rtcp_checked_get_u8_typed buf (off + 1) →
      rtp_rtcp_checked_get_u8_typed buf (off + 1) ≤ 95 →
      rtp_rtcp_checked_rtp_rtcp_validate_into_typed buf off slen flags meb mee mrp mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-4)) ∧
    (rtp_rtcp_checked_rtp_rtcp_validate_typed buf off slen flags meb mee mrp mp =
      rtp_rtcp_checked_rtp_meta_rc_typed
        (rtp_rtcp_checked_rtp_rtcp_validate_into_typed buf off slen flags meb mee mrp mp
          rtp_rtcp_checked_rtp_meta_new_typed)) := by
  have hguards :
      rtp_rtcp_checked_rtp_rtcp_validate_into_typed buf off slen flags meb mee mrp mp mt =
      (if _h : slen < 4 then rtp_rtcp_checked_meta_fail_typed mt (-2)
       else
         let ver := aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6
         let b1 := rtp_rtcp_checked_get_u8_typed buf (off + 1)
         if _h : !(decide (ver = 2)) then rtp_rtcp_checked_meta_fail_typed mt (-3)
         else if _h : (decide (b1 ≥ 192)) && (decide (b1 ≤ 223)) then
           rtp_rtcp_checked_validate_rtcp_body_typed buf off slen flags mrp mp mt
         else
           rtp_rtcp_checked_validate_rtp_body_typed buf off slen
             (aFxOrInt flags rtp_rtcp_checked_rtp_flag_rfc5761_mux_typed) meb mee mp mt) := by
    unfold rtp_rtcp_checked_rtp_rtcp_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hspan, hfl, Bool.not_true,
               show ¬ (meb < 0) by omega, show ¬ (meb > rtp_rtcp_checked_max_fixnum_typed) by omega,
               show ¬ (mee < 0) by omega, show ¬ (mee > rtp_rtcp_checked_max_fixnum_typed) by omega,
               show ¬ (mrp < 1) by omega, show ¬ (mrp > rtp_rtcp_checked_max_fixnum_typed) by omega,
               show ¬ (mp < 0) by omega,
               show decide (mp > rtp_rtcp_checked_max_fixnum_typed) = false by
                 simp only [decide_eq_false_iff_not]; omega,
               ↓reduceDIte, Bool.false_eq_true]
  have hfl_b : 0 ≤ flags ∧ flags ≤ 31 := by
    unfold rtp_rtcp_checked_rtp_flags_valid_p_typed at hfl
    simp only [Bool.and_eq_true, decide_eq_true_eq] at hfl; exact hfl
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold rtp_rtcp_checked_rtp_rtcp_valid_p_typed
    simp only [decide_eq_true_eq]
  · intro hlt; rw [hguards]; simp only [hlt, ↓reduceDIte]
  · intro hge hne; rw [hguards]
    simp only [show ¬ (slen < 4) by omega, ↓reduceDIte]
    rw [dite_eq_left_of_eq_true (eq_true (show (!decide (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 = 2)) = true by
                   rw [decide_eq_false hne]; rfl))]
  · intro hge hv hb0 hb1; rw [hguards]
    simp only [show ¬ (slen < 4) by omega, hv, decide_true, Bool.not_true, Bool.false_eq_true,
               show ((decide (rtp_rtcp_checked_get_u8_typed buf (off + 1) ≥ 192)) &&
                     (decide (rtp_rtcp_checked_get_u8_typed buf (off + 1) ≤ 223))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               ↓reduceDIte]
  · intro hge hv hor; rw [hguards]
    simp only [show ¬ (slen < 4) by omega, hv, decide_true, Bool.not_true, Bool.false_eq_true,
               show ((decide (rtp_rtcp_checked_get_u8_typed buf (off + 1) ≥ 192)) &&
                     (decide (rtp_rtcp_checked_get_u8_typed buf (off + 1) ≤ 223))) = false by
                 simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
               ↓reduceDIte]
  · intro hge hmp hv hunsup
    rw [hguards]
    simp only [show ¬ (slen < 4) by omega, hv, decide_true, Bool.not_true, Bool.false_eq_true,
               show ((decide (rtp_rtcp_checked_get_u8_typed buf (off + 1) ≥ 192)) &&
                     (decide (rtp_rtcp_checked_get_u8_typed buf (off + 1) ≤ 223))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               ↓reduceDIte]
    unfold rtp_rtcp_checked_validate_rtcp_body_typed
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (slen < 4) by omega))]
    rw [dite_eq_right_of_eq_false (eq_false (show (!decide (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 = 2)) ≠ true by
      simp only [hv, decide_true, Bool.not_true]; decide))]
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (slen > mp) by omega))]
    rw [rtp_rtcp_checked_scan_rtcp_loop_typed]
    simp only [show ¬ (off ≥ off + slen) by omega, show ¬ (slen ≤ 0) by omega, ↓reduceDIte]
    have hm0_len : aI64VecLenTyped (rtp_rtcp_checked_meta_write_typed mt off 0 0 0 0 0 off slen 0 0) =
        aI64VecLenTyped mt := meta_write_len mt _ _ _ _ _ _ _ _ _ _
    have hm0_2 : rtp_rtcp_checked_get_i64_typed (rtp_rtcp_checked_meta_write_typed mt off 0 0 0 0 0 off slen 0 0) 2 = 0 := by
      rw [get_i64_in_bounds _ 2 (by omega) (by rw [hm0_len]; omega)]
      rw [meta_write_ref mt hm _ _ _ _ _ _ _ _ _ _ 2 (by omega) (by omega)]; rfl
    have hstep : rtp_rtcp_checked_step_rtcp_pkt_typed buf off (off + slen) flags mrp
        (rtp_rtcp_checked_meta_write_typed mt off 0 0 0 0 0 off slen 0 0) =
        rtp_rtcp_checked_meta_fail_typed (rtp_rtcp_checked_meta_write_typed mt off 0 0 0 0 0 off slen 0 0) (-7) := by
      unfold rtp_rtcp_checked_step_rtcp_pkt_typed
      simp only [hm0_2, show ¬ ((0 : Int) ≥ mrp) by omega, show ¬ (off + slen - off < 4) by omega,
                 hv, decide_true, Bool.not_true, Bool.false_eq_true,
                 show ((decide (rtp_rtcp_checked_get_u8_typed buf (off + 1) < 200)) ||
                       (decide (rtp_rtcp_checked_get_u8_typed buf (off + 1) > 209))) = true by
                   simp only [Bool.or_eq_true, decide_eq_true_eq]; omega,
                 ↓reduceDIte]
    have hfail0 : rtp_rtcp_checked_get_i64_typed
        (rtp_rtcp_checked_meta_fail_typed (rtp_rtcp_checked_meta_write_typed mt off 0 0 0 0 0 off slen 0 0) (-7)) 0 = -7 := by
      rw [get_i64_in_bounds _ 0 (by omega) (by rw [meta_fail_len, hm0_len]; omega)]
      unfold rtp_rtcp_checked_meta_fail_typed
      rw [meta_write_ref _ (by rw [hm0_len]; exact hm) (-7) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)
            0 (by omega) (by omega)]
      rfl
    rw [hstep, hfail0]
    simp only [show (-7 : Int) < 0 by omega, ↓reduceDIte]
    exact meta_fail_rc _ (-7) (by rw [hm0_len]; exact hm)
  · intro hge12 hv hb0 hb1
    rw [hguards]
    simp only [show ¬ (slen < 4) by omega, hv, decide_true, Bool.not_true, Bool.false_eq_true,
               show ((decide (rtp_rtcp_checked_get_u8_typed buf (off + 1) ≥ 192)) &&
                     (decide (rtp_rtcp_checked_get_u8_typed buf (off + 1) ≤ 223))) = false by
                 simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
               ↓reduceDIte]
    unfold rtp_rtcp_checked_validate_rtp_body_typed
    have hpt : aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 =
        rtp_rtcp_checked_get_u8_typed buf (off + 1) := fxAnd_127_small _ (by omega) (by omega)
    simp only [show ¬ (slen < 12) by omega, hv, decide_true, Bool.not_true, Bool.false_eq_true,
               flag_set_fxOr_1 flags hfl_b.1 hfl_b.2, Bool.true_and, hpt,
               show ((decide (rtp_rtcp_checked_get_u8_typed buf (off + 1) ≥ 64)) &&
                     (decide (rtp_rtcp_checked_get_u8_typed buf (off + 1) ≤ 95))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               ↓reduceDIte]
  · unfold rtp_rtcp_checked_rtp_rtcp_validate_typed; with_reducible rfl

/-! ## Section 3: Zero-Bytes Helper, RTP Header, RFC 8285 Extensions, Padding & Payload Bounds -/

private theorem zero_bytes_loop_iff (buf : List Int) (p rem : Int) (hrem : 0 ≤ rem) :
    rtp_rtcp_checked_zero_bytes_loop_typed buf p rem hrem = true ↔
      ∀ k : Int, 0 ≤ k → k < rem → rtp_rtcp_checked_get_u8_typed buf (p + k) = 0 := by
  induction hn : rem.toNat generalizing p rem with
  | zero =>
    have h0 : rem ≤ 0 := by omega
    rw [rtp_rtcp_checked_zero_bytes_loop_typed]
    simp only [h0, ↓reduceDIte]
    exact ⟨fun _ k hk0 hk1 => by omega, fun _ => trivial⟩
  | succ m ih =>
    have hpos : ¬ (rem ≤ 0) := by omega
    rw [rtp_rtcp_checked_zero_bytes_loop_typed]
    simp only [hpos, ↓reduceDIte]
    by_cases h0 : rtp_rtcp_checked_get_u8_typed buf p = 0
    · simp only [h0, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      rw [ih (p + 1) (rem - 1) (by omega) (by omega)]
      constructor
      · intro hall k hk0 hk1
        by_cases hk : k = 0
        · subst hk; simpa only [Int.add_zero] using h0
        · have hstep := hall (k - 1) (by omega) (by omega)
          have heq : p + 1 + (k - 1) = p + k := by omega
          rw [heq] at hstep; exact hstep
      · intro hall k hk0 hk1
        have hstep := hall (k + 1) (by omega) (by omega)
        have heq : p + (k + 1) = p + 1 + k := by omega
        rw [heq] at hstep; exact hstep
    · rw [dite_eq_left_of_eq_true (eq_true (show (!decide (rtp_rtcp_checked_get_u8_typed buf p = 0)) = true by
                     rw [decide_eq_false h0]; rfl))]
      constructor
      · intro hf; cases hf
      · intro hall
        have hzero := hall 0 (by omega) (by omega)
        simp only [Int.add_zero] at hzero
        exact False.elim (h0 hzero)

/-- Theorem 6: Universal characterization of `zero-bytes-ok?` and `zero-bytes-loop`: returns `true`
    iff every byte `get-u8 buf (start + k)` for `0 <= k < n` equals `0`. -/
theorem rtp_zero_bytes_ok_universal (buf : List Int) (start n : Int) :
    rtp_rtcp_checked_zero_bytes_ok_p_typed buf start n = true ↔
      ∀ k : Int, 0 ≤ k → k < n → rtp_rtcp_checked_get_u8_typed buf (start + k) = 0 := by
  unfold rtp_rtcp_checked_zero_bytes_ok_p_typed
  by_cases h0 : n ≤ 0
  · simp only [h0, ↓reduceDIte]
    exact ⟨fun _ k hk0 hk1 => by omega, fun _ => trivial⟩
  · simp only [h0, ↓reduceDIte]
    exact zero_bytes_loop_iff buf start n (by omega)

/-- Theorem 7: Universal RTP fixed header (`< 12 B -> -2`), version (`!= 2 -> -3`), RFC 5761
    mux PT (`64..95 -> -4`), unconditional RFC 3550 s12 reserved PT (`72..73 -> -4`), and CSRC
    list bounds (`12 + 4*CC > slen -> -4`) guards, plus exact non-extension dispatch. -/
theorem rtp_header_version_mux_csrc_guards_universal
    (buf mt : List Int) (off slen flags meb mee mp : Int) :
    (slen < 12 →
      rtp_rtcp_checked_validate_rtp_body_typed buf off slen flags meb mee mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-2)) ∧
    (12 ≤ slen → aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 ≠ 2 →
      rtp_rtcp_checked_validate_rtp_body_typed buf off slen flags meb mee mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-3)) ∧
    (12 ≤ slen → aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 = 2 →
      rtp_rtcp_checked_flag_set_p_typed flags 1 = true →
      64 ≤ aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 →
      aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 ≤ 95 →
      rtp_rtcp_checked_validate_rtp_body_typed buf off slen flags meb mee mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-4)) ∧
    (12 ≤ slen → aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 = 2 →
      (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 = 72 ∨
       aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 = 73) →
      rtp_rtcp_checked_validate_rtp_body_typed buf off slen flags meb mee mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-4)) ∧
    (12 ≤ slen → aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 = 2 →
      12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4 > slen →
      rtp_rtcp_checked_validate_rtp_body_typed buf off slen flags meb mee mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-4)) ∧
    (let b0 := rtp_rtcp_checked_get_u8_typed buf off
     let pt := aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127
     let csrc_bytes := 12 + aFxAndInt b0 15 * 4
     12 ≤ slen → aFxShrInt b0 6 = 2 →
     (rtp_rtcp_checked_flag_set_p_typed flags 1 && decide (pt ≥ 64) && decide (pt ≤ 95)) = false →
     pt ≠ 72 → pt ≠ 73 → csrc_bytes ≤ slen → aFxAndInt (aFxShrInt b0 4) 1 ≠ 1 →
     rtp_rtcp_checked_validate_rtp_body_typed buf off slen flags meb mee mp mt =
       rtp_rtcp_checked_finish_rtp_typed buf off (off + slen) (aFxAndInt (aFxShrInt b0 5) 1) pt
         (rtp_rtcp_checked_get_be16_typed buf (off + 2))
         (rtp_rtcp_checked_get_be32_typed buf (off + 4))
         (rtp_rtcp_checked_get_be32_typed buf (off + 8)) (off + csrc_bytes) 0 flags mp mt) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hlt
    unfold rtp_rtcp_checked_validate_rtp_body_typed
    simp only [hlt, ↓reduceDIte]
  · intro hge hne
    unfold rtp_rtcp_checked_validate_rtp_body_typed
    simp only [show ¬ (slen < 12) by omega, ↓reduceDIte]
    rw [dite_eq_left_of_eq_true (eq_true (show (!decide (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 = 2)) = true by
                   rw [decide_eq_false hne]; rfl))]
  · intro hge hv hfl hpt0 hpt1
    unfold rtp_rtcp_checked_validate_rtp_body_typed
    simp only [show ¬ (slen < 12) by omega, hv, decide_true, Bool.not_true, Bool.false_eq_true,
               hfl, Bool.true_and,
               show ((decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 ≥ 64)) &&
                     (decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 ≤ 95))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               ↓reduceDIte]
  · intro hge hv hres
    unfold rtp_rtcp_checked_validate_rtp_body_typed
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (slen < 12) by omega))]
    rw [dite_eq_right_of_eq_false (eq_false (show (!decide (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 = 2)) ≠ true by
      simp only [hv, decide_true, Bool.not_true]; decide))]
    by_cases hmux : (((rtp_rtcp_checked_flag_set_p_typed flags 1) &&
                      (decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 ≥ 64))) &&
                     (decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 ≤ 95))) = true
    · simp only [hmux, ↓reduceDIte]
    · simp only [hmux, Bool.false_eq_true,
                 show ((decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 = 72)) ||
                       (decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 = 73))) = true by
                   simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hres,
                 ↓reduceDIte]
  · intro hge hv hcsrc
    unfold rtp_rtcp_checked_validate_rtp_body_typed
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (slen < 12) by omega))]
    rw [dite_eq_right_of_eq_false (eq_false (show (!decide (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 = 2)) ≠ true by
      simp only [hv, decide_true, Bool.not_true]; decide))]
    by_cases hmux : (((rtp_rtcp_checked_flag_set_p_typed flags 1) &&
                      (decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 ≥ 64))) &&
                     (decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 ≤ 95))) = true
    · simp only [hmux, ↓reduceDIte]
    · simp only [hmux, Bool.false_eq_true, ↓reduceDIte]
      by_cases hres : ((decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 = 72)) ||
                       (decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 = 73))) = true
      · simp only [hres, ↓reduceDIte]
      · simp only [hres, Bool.false_eq_true, ↓reduceDIte, hcsrc]
  · dsimp only
    intro hlen hver hmux h72 h73 hcsrc hx
    simp only [rtp_rtcp_checked_validate_rtp_body_typed, Int.not_lt.mpr hlen, hver, decide_true,
      Bool.not_true, Bool.false_eq_true, hmux, decide_eq_false h72, decide_eq_false h73,
      Bool.or_self, Int.not_lt.mpr hcsrc, hx, ↓reduceDIte]

/-- Helper: whenever `scan_ext_one_byte_typed` returns `>= 0`, the count is `<= max_elems`. -/
private theorem scan_ext_one_byte_le_max (buf : List Int) (p ext_end max_elems elems rem : Int)
    (hrem : 0 ≤ rem) (hle : elems ≤ max_elems) :
    let res := rtp_rtcp_checked_scan_ext_one_byte_typed buf p ext_end max_elems elems rem hrem
    res ≥ 0 → res ≤ max_elems := by
  induction hn : rem.toNat generalizing p elems rem with
  | zero =>
    dsimp only; rw [rtp_rtcp_checked_scan_ext_one_byte_typed]
    split
    · intro _; exact hle
    · simp only [show rem ≤ 0 by omega, ↓reduceDIte]; omega
  | succ k ih =>
    dsimp only; rw [rtp_rtcp_checked_scan_ext_one_byte_typed]
    split
    · intro _; exact hle
    · simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
      split
      · exact ih (p + 1) elems (rem - 1) (by omega) hle (by omega)
      · split
        · intro _; exact hle
        · split
          · intro _; exact hle
          · split
            · omega
            · split
              · omega
              · exact ih ((p + 1) + (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf p) 15 + 1))
                  (elems + 1) (rem - 1) (by omega) (by omega) (by omega)

private theorem scan_ext_two_byte_le_max (buf : List Int) (p ext_end max_elems elems rem : Int)
    (hrem : 0 ≤ rem) (hle : elems ≤ max_elems) :
    let res := rtp_rtcp_checked_scan_ext_two_byte_typed buf p ext_end max_elems elems rem hrem
    res ≥ 0 → res ≤ max_elems := by
  induction hn : rem.toNat generalizing p elems rem with
  | zero =>
    dsimp only; rw [rtp_rtcp_checked_scan_ext_two_byte_typed]
    split
    · intro _; exact hle
    · simp only [show rem ≤ 0 by omega, ↓reduceDIte]; omega
  | succ k ih =>
    dsimp only; rw [rtp_rtcp_checked_scan_ext_two_byte_typed]
    split
    · intro _; exact hle
    · simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
      split
      · exact ih (p + 1) elems (rem - 1) (by omega) hle (by omega)
      · split
        · omega
        · split
          · omega
          · split
            · omega
            · exact ih ((p + 2) + rtp_rtcp_checked_get_u8_typed buf (p + 1))
                (elems + 1) (rem - 1) (by omega) (by omega) (by omega)

/-- Theorem 8: Universal RFC 8285 one-byte (`0xBEDE`, immediate stop on `ID=15` and on `ID=0`
    with non-zero length nibble `0x01..0x0F`), two-byte appbits (`0x1000..0x100F`), and opaque
    RTP header extension element-scanner bounds and cap enforcement (`-5` on overrun or
    `elems >= max_elems`). -/
theorem rtp_ext_one_byte_and_two_byte_bounds_universal
    (buf : List Int) (profile start ext_bytes max_elems p ext_end elems rem : Int)
    (hrem : 0 ≤ rem) :
    (ext_bytes < 0 →
      rtp_rtcp_checked_check_rtp_ext_elems_typed buf profile start ext_bytes max_elems = -5) ∧
    ((he : 0 ≤ ext_bytes) → 4096 ≤ profile → profile ≤ 4111 →
      rtp_rtcp_checked_check_rtp_ext_elems_typed buf profile start ext_bytes max_elems =
        rtp_rtcp_checked_scan_ext_two_byte_typed buf start (start + ext_bytes) max_elems 0 ext_bytes he) ∧
    (0 ≤ ext_bytes → profile ≠ 48862 → aFxShrInt profile 4 ≠ 256 →
      rtp_rtcp_checked_check_rtp_ext_elems_typed buf profile start ext_bytes max_elems = 0) ∧
    (0 ≤ ext_bytes → 0 ≤ max_elems →
      let r := rtp_rtcp_checked_check_rtp_ext_elems_typed buf profile start ext_bytes max_elems
      r ≥ 0 → r ≤ max_elems) ∧
    (p < ext_end → 0 < rem →
      rtp_rtcp_checked_get_u8_typed buf p ≠ 0 →
      (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf p) 4 = 15 ∨
       aFxShrInt (rtp_rtcp_checked_get_u8_typed buf p) 4 = 0) →
      rtp_rtcp_checked_scan_ext_one_byte_typed buf p ext_end max_elems elems rem hrem = elems) ∧
    (p < ext_end → 0 < rem →
      rtp_rtcp_checked_get_u8_typed buf p ≠ 0 →
      aFxShrInt (rtp_rtcp_checked_get_u8_typed buf p) 4 ≠ 15 →
      aFxShrInt (rtp_rtcp_checked_get_u8_typed buf p) 4 ≠ 0 →
      (elems ≥ max_elems ∨
       1 + (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf p) 15 + 1) > ext_end - p) →
      rtp_rtcp_checked_scan_ext_one_byte_typed buf p ext_end max_elems elems rem hrem = -5) ∧
    (p < ext_end → 0 < rem →
      rtp_rtcp_checked_get_u8_typed buf p ≠ 0 →
      (elems ≥ max_elems ∨ ext_end - p < 2 ∨
       2 + rtp_rtcp_checked_get_u8_typed buf (p + 1) > ext_end - p) →
      rtp_rtcp_checked_scan_ext_two_byte_typed buf p ext_end max_elems elems rem hrem = -5) ∧
    (rtp_rtcp_checked_check_rtp_ext_elems_typed buf profile start 0 max_elems = 0) ∧
    ((hrem1 : 0 ≤ rem - 1) → p < ext_end → 0 < rem →
      rtp_rtcp_checked_get_u8_typed buf p = 0 →
      rtp_rtcp_checked_scan_ext_one_byte_typed buf p ext_end max_elems elems rem hrem =
        rtp_rtcp_checked_scan_ext_one_byte_typed buf (p + 1) ext_end max_elems elems (rem - 1) hrem1) ∧
    ((hrem1 : 0 ≤ rem - 1) → p < ext_end → 0 < rem →
      rtp_rtcp_checked_get_u8_typed buf p = 0 →
      rtp_rtcp_checked_scan_ext_two_byte_typed buf p ext_end max_elems elems rem hrem =
        rtp_rtcp_checked_scan_ext_two_byte_typed buf (p + 1) ext_end max_elems elems (rem - 1) hrem1) ∧
    ((hrem1 : 0 ≤ rem - 1) → p < ext_end → 0 < rem →
      rtp_rtcp_checked_get_u8_typed buf p ≠ 0 →
      aFxShrInt (rtp_rtcp_checked_get_u8_typed buf p) 4 ≠ 15 →
      aFxShrInt (rtp_rtcp_checked_get_u8_typed buf p) 4 ≠ 0 →
      elems < max_elems →
      1 + (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf p) 15 + 1) ≤ ext_end - p →
      rtp_rtcp_checked_scan_ext_one_byte_typed buf p ext_end max_elems elems rem hrem =
        rtp_rtcp_checked_scan_ext_one_byte_typed buf
          (p + 1 + (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf p) 15 + 1))
          ext_end max_elems (elems + 1) (rem - 1) hrem1) ∧
    ((hrem1 : 0 ≤ rem - 1) → p < ext_end → 0 < rem →
      rtp_rtcp_checked_get_u8_typed buf p ≠ 0 →
      elems < max_elems →
      2 + rtp_rtcp_checked_get_u8_typed buf (p + 1) ≤ ext_end - p →
      rtp_rtcp_checked_scan_ext_two_byte_typed buf p ext_end max_elems elems rem hrem =
        rtp_rtcp_checked_scan_ext_two_byte_typed buf
          (p + 2 + rtp_rtcp_checked_get_u8_typed buf (p + 1))
          ext_end max_elems (elems + 1) (rem - 1) hrem1) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hlt
    unfold rtp_rtcp_checked_check_rtp_ext_elems_typed
    simp only [hlt, ↓reduceDIte]
  · intro hge hp0 hp1
    have hshr : aFxShrInt profile 4 = 256 := by
      rw [fxShr_nonneg_eq profile 4 (by omega) (by unfold aFxHalf; omega) (by omega) (by omega)]
      change profile / 16 = 256; omega
    unfold rtp_rtcp_checked_check_rtp_ext_elems_typed
    simp only [show ¬ (ext_bytes < 0) by omega, show profile ≠ 48862 by omega, hshr, ↓reduceDIte]
  · intro hge h1 h2
    unfold rtp_rtcp_checked_check_rtp_ext_elems_typed
    simp only [show ¬ (ext_bytes < 0) by omega, h1, h2, ↓reduceDIte]
  · intro hge hm0
    dsimp only; unfold rtp_rtcp_checked_check_rtp_ext_elems_typed
    simp only [show ¬ (ext_bytes < 0) by omega, ↓reduceDIte]
    split
    · exact scan_ext_one_byte_le_max buf start (start + ext_bytes) max_elems 0 ext_bytes hge hm0
    · split
      · exact scan_ext_two_byte_le_max buf start (start + ext_bytes) max_elems 0 ext_bytes hge hm0
      · intro _; exact hm0
  · intro hlt hpos hnz hstop
    rw [rtp_rtcp_checked_scan_ext_one_byte_typed]
    simp only [show ¬ (p ≥ ext_end) by omega, show ¬ (rem ≤ 0) by omega, hnz, ↓reduceDIte]
    rcases hstop with h15 | h0
    · simp only [h15, ↓reduceDIte]
    · simp only [h0, show (0 : Int) ≠ 15 by omega, ↓reduceDIte]
  · intro hlt hpos hnz hid15 hid0 hor
    rw [rtp_rtcp_checked_scan_ext_one_byte_typed]
    simp only [show ¬ (p ≥ ext_end) by omega, show ¬ (rem ≤ 0) by omega, hnz, hid15, hid0, ↓reduceDIte]
    rcases hor with hcap | hov
    · simp only [hcap, ↓reduceDIte]
    · split
      · rfl
      · simp only [hov, ↓reduceDIte]
  · intro hlt hpos hnz hor
    rw [rtp_rtcp_checked_scan_ext_two_byte_typed]
    simp only [show ¬ (p ≥ ext_end) by omega, show ¬ (rem ≤ 0) by omega, hnz, ↓reduceDIte]
    rcases hor with hcap | htr | hov
    · simp only [hcap, ↓reduceDIte]
    · split
      · rfl
      · simp only [htr, ↓reduceDIte]
    · split
      · rfl
      · split
        · rfl
        · simp only [hov, ↓reduceDIte]
  · unfold rtp_rtcp_checked_check_rtp_ext_elems_typed
    simp only [show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte]
    split
    · rw [rtp_rtcp_checked_scan_ext_one_byte_typed]
      simp only [show start ≥ start + 0 by omega, ↓reduceDIte]
    · split
      · rw [rtp_rtcp_checked_scan_ext_two_byte_typed]
        simp only [show start ≥ start + 0 by omega, ↓reduceDIte]
      · rfl
  · intro hrem1 hlt hpos hz
    rw [rtp_rtcp_checked_scan_ext_one_byte_typed]
    simp only [show ¬ (p ≥ ext_end) by omega, show ¬ (rem ≤ 0) by omega, hz, ↓reduceDIte]
  · intro hrem1 hlt hpos hz
    rw [rtp_rtcp_checked_scan_ext_two_byte_typed]
    simp only [show ¬ (p ≥ ext_end) by omega, show ¬ (rem ≤ 0) by omega, hz, ↓reduceDIte]
  · intro hrem1 hlt hpos hnz hid15 hid0 hcap hfit
    rw [rtp_rtcp_checked_scan_ext_one_byte_typed]
    simp only [show ¬ (p ≥ ext_end) by omega, show ¬ (rem ≤ 0) by omega, hnz, hid15, hid0,
               show ¬ (elems ≥ max_elems) by omega,
               show ¬ (1 + (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf p) 15 + 1) > ext_end - p) by omega,
               ↓reduceDIte]
  · intro hrem1 hlt hpos hnz hcap hfit
    have hu8 := get_u8_bounds buf (p + 1)
    rw [rtp_rtcp_checked_scan_ext_two_byte_typed]
    simp only [show ¬ (p ≥ ext_end) by omega, show ¬ (rem ≤ 0) by omega, hnz,
               show ¬ (elems ≥ max_elems) by omega, show ¬ (ext_end - p < 2) by omega,
               show ¬ (2 + rtp_rtcp_checked_get_u8_typed buf (p + 1) > ext_end - p) by omega,
               ↓reduceDIte]

/-- Theorem 9: Universal RTP extension header (`X == 1`) guards in `validate-rtp-body`:
    `FORBID-EXTENSIONS`, truncated 4-byte ext header, ext body overrun or `max-ext-bytes`, and
    failing RFC 8285 element scan all return `-5`. -/
theorem rtp_extension_guards_universal
    (buf mt : List Int) (off slen flags meb mee mp : Int)
    (hlen : 12 ≤ slen)
    (hver : aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 = 2)
    (hmux : (((rtp_rtcp_checked_flag_set_p_typed flags 1) &&
              (decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 ≥ 64))) &&
             (decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 ≤ 95))) = false)
    (hpt72 : aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 ≠ 72)
    (hpt73 : aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 ≠ 73)
    (hcsrc : 12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4 ≤ slen)
    (hx : aFxAndInt (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 4) 1 = 1) :
    let csrc_end := off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4)
    let end_v := off + slen
    let profile := rtp_rtcp_checked_get_be16_typed buf csrc_end
    let ext_bytes := rtp_rtcp_checked_get_be16_typed buf (csrc_end + 2) * 4
    let ext_start := csrc_end + 4
    (rtp_rtcp_checked_flag_set_p_typed flags 2 = true →
      rtp_rtcp_checked_validate_rtp_body_typed buf off slen flags meb mee mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-5)) ∧
    (end_v - csrc_end < 4 →
      rtp_rtcp_checked_validate_rtp_body_typed buf off slen flags meb mee mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-5)) ∧
    ((ext_bytes > end_v - ext_start ∨ ext_bytes > meb) →
      rtp_rtcp_checked_validate_rtp_body_typed buf off slen flags meb mee mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-5)) ∧
    (rtp_rtcp_checked_check_rtp_ext_elems_typed buf profile ext_start ext_bytes mee < 0 →
      rtp_rtcp_checked_validate_rtp_body_typed buf off slen flags meb mee mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-5)) ∧
    (rtp_rtcp_checked_flag_set_p_typed flags 2 = false →
     4 ≤ end_v - csrc_end →
     ext_bytes ≤ end_v - ext_start →
     ext_bytes ≤ meb →
     0 ≤ rtp_rtcp_checked_check_rtp_ext_elems_typed buf profile ext_start ext_bytes mee →
     rtp_rtcp_checked_validate_rtp_body_typed buf off slen flags meb mee mp mt =
       rtp_rtcp_checked_finish_rtp_typed buf off end_v
         (aFxAndInt (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 5) 1)
         (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127)
         (rtp_rtcp_checked_get_be16_typed buf (off + 2))
         (rtp_rtcp_checked_get_be32_typed buf (off + 4))
         (rtp_rtcp_checked_get_be32_typed buf (off + 8))
         (ext_start + ext_bytes)
         (rtp_rtcp_checked_check_rtp_ext_elems_typed buf profile ext_start ext_bytes mee)
         flags mp mt) := by
  dsimp only
  have hbase :
      rtp_rtcp_checked_validate_rtp_body_typed buf off slen flags meb mee mp mt =
      (let csrc_end := off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4)
       let end_v := off + slen
       if _h : rtp_rtcp_checked_flag_set_p_typed flags 2 then rtp_rtcp_checked_meta_fail_typed mt (-5)
       else if _h : end_v - csrc_end < 4 then rtp_rtcp_checked_meta_fail_typed mt (-5)
       else
         let profile := rtp_rtcp_checked_get_be16_typed buf csrc_end
         let ext_bytes := rtp_rtcp_checked_get_be16_typed buf (csrc_end + 2) * 4
         let ext_start := csrc_end + 4
         if _h : (decide (ext_bytes > end_v - ext_start)) || (decide (ext_bytes > meb)) then
           rtp_rtcp_checked_meta_fail_typed mt (-5)
         else
           let elems := rtp_rtcp_checked_check_rtp_ext_elems_typed buf profile ext_start ext_bytes mee
           if _h : elems < 0 then rtp_rtcp_checked_meta_fail_typed mt (-5)
           else rtp_rtcp_checked_finish_rtp_typed buf off end_v
                  (aFxAndInt (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 5) 1)
                  (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127)
                  (rtp_rtcp_checked_get_be16_typed buf (off + 2))
                  (rtp_rtcp_checked_get_be32_typed buf (off + 4))
                  (rtp_rtcp_checked_get_be32_typed buf (off + 8))
                  (ext_start + ext_bytes) elems flags mp mt) := by
    unfold rtp_rtcp_checked_validate_rtp_body_typed
    simp only [show ¬ (slen < 12) by omega, hver, decide_true, Bool.not_true, Bool.false_eq_true,
               hmux, show ((decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 = 72)) ||
                           (decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 = 73))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; exact ⟨hpt72, hpt73⟩,
               show ¬ (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4 > slen) by omega,
               hx, ↓reduceDIte]
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hf; rw [hbase]; simp only [hf, ↓reduceDIte]
  · intro htr; rw [hbase]; dsimp only; split
    · rfl
    · simp only [htr, ↓reduceDIte]
  · intro hor; rw [hbase]; dsimp only; split
    · rfl
    · split
      · rfl
      · simp only [show ((decide (rtp_rtcp_checked_get_be16_typed buf (off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4) + 2) * 4 >
                          off + slen - (off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4) + 4))) ||
                         (decide (rtp_rtcp_checked_get_be16_typed buf (off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4) + 2) * 4 > meb))) = true by
                     simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hor,
                   ↓reduceDIte]
  · intro hel; rw [hbase]; dsimp only; split
    · rfl
    · split
      · rfl
      · split
        · rfl
        · simp only [hel, ↓reduceDIte]
  · intro hf2 h4 hfit hmeb hel
    rw [hbase]; dsimp only
    simp only [hf2, Bool.false_eq_true, show ¬ (off + slen - (off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4)) < 4) by omega,
               show ((decide (rtp_rtcp_checked_get_be16_typed buf (off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4) + 2) * 4 >
                       off + slen - (off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4) + 4))) ||
                     (decide (rtp_rtcp_checked_get_be16_typed buf (off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4) + 2) * 4 > meb))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               show ¬ (rtp_rtcp_checked_check_rtp_ext_elems_typed buf
                         (rtp_rtcp_checked_get_be16_typed buf (off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4)))
                         (off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4) + 4)
                         (rtp_rtcp_checked_get_be16_typed buf (off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4) + 2) * 4)
                         mee < 0) by omega,
               ↓reduceDIte]

/-- Theorem 10: Universal RTP padding anti-underflow (`-6`), forbidden padding (`-6`), non-zero
    padding (`-6`) for `P=1`, `max-payload` (`-11`) for both paths, and exact success
    metadata including `ext_elems` for `P=0` (the `p_bit ≠ 1` path) in `finish-rtp`. -/
theorem rtp_finish_padding_and_max_payload_universal
    (buf mt : List Int) (off end_v p_bit pt seq ts ssrc header_end ext_elems flags mp : Int) :
    let rem_after := end_v - header_end
    let pad_len := rtp_rtcp_checked_get_u8_typed buf (end_v - 1)
    (p_bit = 1 →
      (rtp_rtcp_checked_flag_set_p_typed flags 4 = true ∨ rem_after < 1 ∨
       pad_len < 1 ∨ pad_len > rem_after ∨
       (rtp_rtcp_checked_flag_set_p_typed flags 8 = true ∧
        rtp_rtcp_checked_zero_bytes_ok_p_typed buf (end_v - pad_len) (pad_len - 1) = false)) →
      rtp_rtcp_checked_finish_rtp_typed buf off end_v p_bit pt seq ts ssrc header_end ext_elems flags mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-6)) ∧
    (p_bit = 1 →
      rtp_rtcp_checked_flag_set_p_typed flags 4 = false →
      1 ≤ rem_after → 1 ≤ pad_len → pad_len ≤ rem_after →
      (rtp_rtcp_checked_flag_set_p_typed flags 8 = false ∨
       rtp_rtcp_checked_zero_bytes_ok_p_typed buf (end_v - pad_len) (pad_len - 1) = true) →
      rem_after - pad_len > mp →
      rtp_rtcp_checked_finish_rtp_typed buf off end_v p_bit pt seq ts ssrc header_end ext_elems flags mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-11)) ∧
    (p_bit ≠ 1 → rem_after > mp →
      rtp_rtcp_checked_finish_rtp_typed buf off end_v p_bit pt seq ts ssrc header_end ext_elems flags mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-11)) ∧
    (p_bit ≠ 1 → rem_after ≤ mp →
      rtp_rtcp_checked_finish_rtp_typed buf off end_v p_bit pt seq ts ssrc header_end ext_elems flags mp mt =
        rtp_rtcp_checked_meta_write_typed mt 1 pt seq ts ssrc (header_end - off) header_end rem_after ext_elems 0) := by
  dsimp only
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hp hor
    unfold rtp_rtcp_checked_finish_rtp_typed
    simp only [hp, ↓reduceDIte]
    rcases hor with hf | hr | hp1 | hp2 | ⟨hf8, hz⟩
    · simp only [hf, ↓reduceDIte]
    · split; · rfl
      simp only [hr, ↓reduceDIte]
    · split; · rfl
      split; · rfl
      simp only [show ((decide (rtp_rtcp_checked_get_u8_typed buf (end_v - 1) < 1)) ||
                       (decide (rtp_rtcp_checked_get_u8_typed buf (end_v - 1) > end_v - header_end))) = true by
                   simp only [Bool.or_eq_true, decide_eq_true_eq]; left; exact hp1, ↓reduceDIte]
    · split; · rfl
      split; · rfl
      simp only [show ((decide (rtp_rtcp_checked_get_u8_typed buf (end_v - 1) < 1)) ||
                       (decide (rtp_rtcp_checked_get_u8_typed buf (end_v - 1) > end_v - header_end))) = true by
                   simp only [Bool.or_eq_true, decide_eq_true_eq]; right; exact hp2, ↓reduceDIte]
    · split; · rfl
      split; · rfl
      split; · rfl
      simp only [hf8, hz, Bool.not_false, ↓reduceDIte]
  · intro hp hf4 hr hp1 hp2 hz hmp
    unfold rtp_rtcp_checked_finish_rtp_typed
    rw [dite_eq_left_of_eq_true (eq_true hp)]
    rw [dite_eq_right_of_eq_false (eq_false (show rtp_rtcp_checked_flag_set_p_typed flags 4 ≠ true by rw [hf4]; decide))]
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (end_v - header_end < 1) by omega))]
    rw [dite_eq_right_of_eq_false (eq_false (show ((decide (rtp_rtcp_checked_get_u8_typed buf (end_v - 1) < 1)) ||
                     (decide (rtp_rtcp_checked_get_u8_typed buf (end_v - 1) > end_v - header_end))) ≠ true by
                   intro h; simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega))]
    rcases hz with h8f | hzt
    · simp only [h8f, Bool.false_eq_true, hmp, ↓reduceDIte]
    · by_cases hf8 : rtp_rtcp_checked_flag_set_p_typed flags 8 = true
      · simp only [hf8, hzt, Bool.not_true, Bool.false_eq_true, hmp, ↓reduceDIte]
      · simp only [hf8, Bool.false_eq_true, hmp, ↓reduceDIte]
  · intro hnp hmp
    unfold rtp_rtcp_checked_finish_rtp_typed
    simp only [hnp, hmp, ↓reduceDIte]
  · intro hnp hmp
    unfold rtp_rtcp_checked_finish_rtp_typed
    simp only [hnp, show ¬ (end_v - header_end > mp) by omega, ↓reduceDIte]

private theorem finish_rtp_payload_in_bounds
    (buf mt : List Int) (off end_v p_bit pt seq ts ssrc header_end ext_elems flags mp : Int)
    (hm : 10 ≤ aI64VecLenTyped mt)
    (hhe0 : off + 12 ≤ header_end) (hhe1 : header_end ≤ end_v) :
    let res := rtp_rtcp_checked_finish_rtp_typed buf off end_v p_bit pt seq ts ssrc header_end ext_elems flags mp mt
    rtp_rtcp_checked_rtp_meta_rc_typed res ≥ 0 →
      rtp_rtcp_checked_rtp_meta_rc_typed res = 1 ∧
      aI64VecRefTyped res 5 = aI64VecRefTyped res 6 - off ∧
      12 ≤ aI64VecRefTyped res 5 ∧
      off ≤ aI64VecRefTyped res 6 ∧
      0 ≤ aI64VecRefTyped res 7 ∧
      0 ≤ aI64VecRefTyped res 9 ∧
      aI64VecRefTyped res 6 + aI64VecRefTyped res 7 ≤ end_v ∧
      aI64VecRefTyped res 6 + aI64VecRefTyped res 7 + aI64VecRefTyped res 9 = end_v ∧
      aI64VecRefTyped res 7 ≤ mp := by
  intro res hrc
  have hfail : ∀ e : Int, e < 0 → res = rtp_rtcp_checked_meta_fail_typed mt e → False := by
    intro e he hEq; rw [hEq, meta_fail_rc mt e hm] at hrc; omega
  have hdef : res = rtp_rtcp_checked_finish_rtp_typed buf off end_v p_bit pt seq ts ssrc header_end ext_elems flags mp mt := rfl
  unfold rtp_rtcp_checked_finish_rtp_typed at hdef
  dsimp only at hdef
  by_cases hp : p_bit = 1
  · simp only [hp, ↓reduceDIte] at hdef
    by_cases hf4 : rtp_rtcp_checked_flag_set_p_typed flags 4 = true
    · rw [dite_eq_left_of_eq_true (eq_true hf4)] at hdef; exact False.elim (hfail (-6) (by omega) hdef)
    rw [dite_eq_right_of_eq_false (eq_false hf4)] at hdef
    by_cases hr1 : end_v - header_end < 1
    · rw [dite_eq_left_of_eq_true (eq_true hr1)] at hdef; exact False.elim (hfail (-6) (by omega) hdef)
    rw [dite_eq_right_of_eq_false (eq_false hr1)] at hdef
    by_cases hpb : ((decide (rtp_rtcp_checked_get_u8_typed buf (end_v - 1) < 1)) ||
                    (decide (rtp_rtcp_checked_get_u8_typed buf (end_v - 1) > end_v - header_end))) = true
    · rw [dite_eq_left_of_eq_true (eq_true hpb)] at hdef; exact False.elim (hfail (-6) (by omega) hdef)
    rw [dite_eq_right_of_eq_false (eq_false hpb)] at hdef
    simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hpb
    by_cases hz : (if _h : rtp_rtcp_checked_flag_set_p_typed flags 8 = true then
                     !(rtp_rtcp_checked_zero_bytes_ok_p_typed buf (end_v - rtp_rtcp_checked_get_u8_typed buf (end_v - 1))
                       (rtp_rtcp_checked_get_u8_typed buf (end_v - 1) - 1))
                   else false) = true
    · rw [dite_eq_left_of_eq_true (eq_true hz)] at hdef; exact False.elim (hfail (-6) (by omega) hdef)
    rw [dite_eq_right_of_eq_false (eq_false hz)] at hdef
    by_cases hmp : end_v - header_end - rtp_rtcp_checked_get_u8_typed buf (end_v - 1) > mp
    · rw [dite_eq_left_of_eq_true (eq_true hmp)] at hdef; exact False.elim (hfail (-11) (by omega) hdef)
    rw [dite_eq_right_of_eq_false (eq_false hmp)] at hdef
    rw [hdef]
    rw [meta_rc_in_bounds _ (by rw [meta_write_len]; exact hm)]
    have hr0 := meta_write_ref mt hm 1 pt seq ts ssrc (header_end - off) header_end
      (end_v - header_end - rtp_rtcp_checked_get_u8_typed buf (end_v - 1)) ext_elems
      (rtp_rtcp_checked_get_u8_typed buf (end_v - 1)) 0 (by omega) (by omega)
    have hr5 := meta_write_ref mt hm 1 pt seq ts ssrc (header_end - off) header_end
      (end_v - header_end - rtp_rtcp_checked_get_u8_typed buf (end_v - 1)) ext_elems
      (rtp_rtcp_checked_get_u8_typed buf (end_v - 1)) 5 (by omega) (by omega)
    have hr6 := meta_write_ref mt hm 1 pt seq ts ssrc (header_end - off) header_end
      (end_v - header_end - rtp_rtcp_checked_get_u8_typed buf (end_v - 1)) ext_elems
      (rtp_rtcp_checked_get_u8_typed buf (end_v - 1)) 6 (by omega) (by omega)
    have hr7 := meta_write_ref mt hm 1 pt seq ts ssrc (header_end - off) header_end
      (end_v - header_end - rtp_rtcp_checked_get_u8_typed buf (end_v - 1)) ext_elems
      (rtp_rtcp_checked_get_u8_typed buf (end_v - 1)) 7 (by omega) (by omega)
    have hr9 := meta_write_ref mt hm 1 pt seq ts ssrc (header_end - off) header_end
      (end_v - header_end - rtp_rtcp_checked_get_u8_typed buf (end_v - 1)) ext_elems
      (rtp_rtcp_checked_get_u8_typed buf (end_v - 1)) 9 (by omega) (by omega)
    rw [hr0, hr5, hr6, hr7, hr9]; omega
  · simp only [hp, ↓reduceDIte] at hdef
    by_cases hmp : end_v - header_end > mp
    · simp only [hmp, ↓reduceDIte] at hdef; exact False.elim (hfail (-11) (by omega) hdef)
    simp only [hmp, ↓reduceDIte] at hdef
    rw [hdef]
    rw [meta_rc_in_bounds _ (by rw [meta_write_len]; exact hm)]
    have hr0 := meta_write_ref mt hm 1 pt seq ts ssrc (header_end - off) header_end
      (end_v - header_end) ext_elems 0 0 (by omega) (by omega)
    have hr5 := meta_write_ref mt hm 1 pt seq ts ssrc (header_end - off) header_end
      (end_v - header_end) ext_elems 0 5 (by omega) (by omega)
    have hr6 := meta_write_ref mt hm 1 pt seq ts ssrc (header_end - off) header_end
      (end_v - header_end) ext_elems 0 6 (by omega) (by omega)
    have hr7 := meta_write_ref mt hm 1 pt seq ts ssrc (header_end - off) header_end
      (end_v - header_end) ext_elems 0 7 (by omega) (by omega)
    have hr9 := meta_write_ref mt hm 1 pt seq ts ssrc (header_end - off) header_end
      (end_v - header_end) ext_elems 0 9 (by omega) (by omega)
    rw [hr0, hr5, hr6, hr7, hr9]; omega

/-- Theorem 11: **End-to-end RTP payload-in-bounds theorem**: for arbitrary `buf, off, slen, flags,
    caps, meta` (`len(meta) >= 10`), whenever `rtp-validate-into` succeeds (`rc >= 0`), the return
    code is `1` and the reported `header_len = res[5]`, `payload_off = res[6]`,
    `payload_len = res[7]`, `pad_len = res[9]` satisfy `off <= payload_off`,
    `payload_off + payload_len <= off + slen`, `payload_off + payload_len + pad_len = off + slen`,
    `0 <= payload_len <= max_payload`, and `12 <= header_len = payload_off - off`. -/
theorem rtp_payload_in_bounds_end_to_end_universal
    (buf mt : List Int) (off slen flags meb mee mp : Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    let res := rtp_rtcp_checked_rtp_validate_into_typed buf off slen flags meb mee mp mt
    rtp_rtcp_checked_rtp_meta_rc_typed res ≥ 0 →
      rtp_rtcp_checked_rtp_meta_rc_typed res = 1 ∧
      aI64VecRefTyped res 5 = aI64VecRefTyped res 6 - off ∧
      12 ≤ aI64VecRefTyped res 5 ∧
      off ≤ aI64VecRefTyped res 6 ∧
      0 ≤ aI64VecRefTyped res 7 ∧
      0 ≤ aI64VecRefTyped res 9 ∧
      aI64VecRefTyped res 6 + aI64VecRefTyped res 7 ≤ off + slen ∧
      aI64VecRefTyped res 6 + aI64VecRefTyped res 7 + aI64VecRefTyped res 9 = off + slen ∧
      aI64VecRefTyped res 7 ≤ mp := by
  intro res hrc
  have hfail : ∀ e : Int, e < 0 → res = rtp_rtcp_checked_meta_fail_typed mt e → False := by
    intro e he hEq; rw [hEq, meta_fail_rc mt e hm] at hrc; omega
  have hdef : res = rtp_rtcp_checked_rtp_validate_into_typed buf off slen flags meb mee mp mt := rfl
  unfold rtp_rtcp_checked_rtp_validate_into_typed at hdef
  rw [dite_eq_right_of_eq_false (eq_false (show ¬ (aI64VecLenTyped mt < 10) by omega))] at hdef
  by_cases hbad :
      (if _h : (!(rtp_rtcp_checked_check_span_typed (aU8VecLenTyped buf) off slen)) = true then true else
       if _h : (!(rtp_rtcp_checked_rtp_flags_valid_p_typed flags)) = true then true else
       if _h : meb < 0 then true else
       if _h : meb > rtp_rtcp_checked_max_fixnum_typed then true else
       if _h : mee < 0 then true else
       if _h : mee > rtp_rtcp_checked_max_fixnum_typed then true else
       if _h : mp < 0 then true else
       decide (mp > rtp_rtcp_checked_max_fixnum_typed)) = true
  · rw [dite_eq_left_of_eq_true (eq_true hbad)] at hdef; exact False.elim (hfail _ (by omega) hdef)
  · rw [dite_eq_right_of_eq_false (eq_false hbad)] at hdef
    unfold rtp_rtcp_checked_validate_rtp_body_typed at hdef
    split at hdef
    · exact False.elim (hfail _ (by omega) hdef)
    · dsimp only at hdef
      have hcc_nn : 0 ≤ aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 := fxAnd_15_nonneg _
      split at hdef
      · exact False.elim (hfail _ (by omega) hdef)
      · split at hdef
        · exact False.elim (hfail _ (by omega) hdef)
        · split at hdef
          · exact False.elim (hfail _ (by omega) hdef)
          · split at hdef
            · exact False.elim (hfail _ (by omega) hdef)
            · rename_i hcsrc_ok
              split at hdef
              · split at hdef
                · exact False.elim (hfail _ (by omega) hdef)
                · split at hdef
                  · exact False.elim (hfail _ (by omega) hdef)
                  · rename_i h4
                    have heb_nn : 0 ≤ rtp_rtcp_checked_get_be16_typed buf (off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4) + 2) * 4 := by
                      have := get_be16_nonneg buf (off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4) + 2)
                      omega
                    split at hdef
                    · exact False.elim (hfail _ (by omega) hdef)
                    · rename_i hext_ok
                      simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hext_ok
                      split at hdef
                      · exact False.elim (hfail _ (by omega) hdef)
                      · rw [hdef] at hrc ⊢
                        -- Bounds hold for any policy; infer the flags from the actual finish call.
                        exact finish_rtp_payload_in_bounds buf mt off (off + slen) _ _ _ _ _ _ _ _ mp hm
                          (by omega) (by omega) hrc
              · rw [hdef] at hrc ⊢
                exact finish_rtp_payload_in_bounds buf mt off (off + slen) _ _ _ _ _ _ _ _ mp hm
                  (by omega) (by omega) hrc

/-! ## Section 4: RTCP Padding, Sub-Packet Bodies, Compound Framing & RFC 3550 s6.1 Policy -/

/-- Theorem 12: Universal RTCP padding validation (`check-rtcp-pad`): `p_bit = 0 -> 0`; forbids
    padding under `flag 4`, requires `pkt_bytes >= 8`, `1 <= pad_len <= pkt_bytes - 4`,
    4-byte alignment (`pad_len & 3 = 0`), and optional zero padding bytes under `flag 8` (`-6`). -/
theorem rtcp_pad_check_universal (buf : List Int) (next_cur pkt_bytes p_bit flags : Int) :
    let pad_len := rtp_rtcp_checked_get_u8_typed buf (next_cur - 1)
    (p_bit = 0 → rtp_rtcp_checked_check_rtcp_pad_typed buf next_cur pkt_bytes p_bit flags = 0) ∧
    (p_bit ≠ 0 →
      (rtp_rtcp_checked_flag_set_p_typed flags 4 = true ∨ pkt_bytes < 8 ∨
       pad_len < 1 ∨ pad_len > pkt_bytes - 4 ∨ aFxAndInt pad_len 3 ≠ 0 ∨
       (rtp_rtcp_checked_flag_set_p_typed flags 8 = true ∧
        rtp_rtcp_checked_zero_bytes_ok_p_typed buf (next_cur - pad_len) (pad_len - 1) = false)) →
      rtp_rtcp_checked_check_rtcp_pad_typed buf next_cur pkt_bytes p_bit flags = -6) ∧
    (p_bit ≠ 0 →
      rtp_rtcp_checked_flag_set_p_typed flags 4 = false →
      8 ≤ pkt_bytes → 1 ≤ pad_len → pad_len ≤ pkt_bytes - 4 → aFxAndInt pad_len 3 = 0 →
      (rtp_rtcp_checked_flag_set_p_typed flags 8 = false ∨
       rtp_rtcp_checked_zero_bytes_ok_p_typed buf (next_cur - pad_len) (pad_len - 1) = true) →
      rtp_rtcp_checked_check_rtcp_pad_typed buf next_cur pkt_bytes p_bit flags = pad_len) := by
  dsimp only
  refine ⟨?_, ?_, ?_⟩
  · intro hp0; unfold rtp_rtcp_checked_check_rtcp_pad_typed; simp only [hp0, ↓reduceDIte]
  · intro hnp hor
    unfold rtp_rtcp_checked_check_rtcp_pad_typed
    simp only [hnp, ↓reduceDIte]
    rcases hor with hf4 | hlt8 | hp1 | hp2 | hal | ⟨hf8, hz⟩
    · simp only [hf4, ↓reduceDIte]
    · split; · rfl
      simp only [hlt8, ↓reduceDIte]
    · split; · rfl
      split; · rfl
      simp only [show (((decide (rtp_rtcp_checked_get_u8_typed buf (next_cur - 1) < 1)) ||
                        (decide (rtp_rtcp_checked_get_u8_typed buf (next_cur - 1) > pkt_bytes - 4))) ||
                       !(decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (next_cur - 1)) 3 = 0))) = true by
                   simp only [Bool.or_eq_true, decide_eq_true_eq]; left; left; exact hp1, ↓reduceDIte]
    · split; · rfl
      split; · rfl
      simp only [show (((decide (rtp_rtcp_checked_get_u8_typed buf (next_cur - 1) < 1)) ||
                        (decide (rtp_rtcp_checked_get_u8_typed buf (next_cur - 1) > pkt_bytes - 4))) ||
                       !(decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (next_cur - 1)) 3 = 0))) = true by
                   simp only [Bool.or_eq_true, decide_eq_true_eq]; left; right; exact hp2, ↓reduceDIte]
    · split; · rfl
      split; · rfl
      simp only [show (((decide (rtp_rtcp_checked_get_u8_typed buf (next_cur - 1) < 1)) ||
                        (decide (rtp_rtcp_checked_get_u8_typed buf (next_cur - 1) > pkt_bytes - 4))) ||
                       !(decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (next_cur - 1)) 3 = 0))) = true by
                   simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; right; exact hal,
                 ↓reduceDIte]
    · split; · rfl
      split; · rfl
      split; · rfl
      simp only [hf8, hz, Bool.not_false, ↓reduceDIte]
  · intro hnp hf4 h8 hp1 hp2 hal hz
    unfold rtp_rtcp_checked_check_rtcp_pad_typed
    simp only [hnp, hf4, Bool.false_eq_true, show ¬ (pkt_bytes < 8) by omega,
               show (((decide (rtp_rtcp_checked_get_u8_typed buf (next_cur - 1) < 1)) ||
                      (decide (rtp_rtcp_checked_get_u8_typed buf (next_cur - 1) > pkt_bytes - 4))) ||
                     !(decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (next_cur - 1)) 3 = 0))) = false by
                 simp only [Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not, decide_eq_true_eq]
                 exact ⟨⟨by omega, by omega⟩, hal⟩,
               ↓reduceDIte]
    rcases hz with h8f | hzt
    · simp only [h8f, Bool.false_eq_true, ↓reduceDIte]
    · simp only [hzt, Bool.not_true, ↓reduceDIte]; split <;> rfl

/-- Theorem 13: Universal RTCP PT body bounds for SR (`200`, `-8`), RR (`201`, `-8`), BYE (`203`,
    `-9` including exact 32-bit aligned reason extent and unconditional null alignment octets),
    APP (`204`, `>= 12 B`), RTPFB (`205`, `>= 16 B` for FMT=1 Generic NACK else `>= 12 B`),
    PSFB (`206`, `>= 12 B`), AVB (`208`, `>= 8 B`), RSI (`209`, `>= 20 B`), and unknown PT (`-7`). -/
theorem rtcp_sr_rr_and_simple_pt_body_universal (buf : List Int) (cur pt rc_sc body_bytes : Int) :
    (rtp_rtcp_checked_check_rtcp_pt_body_typed buf cur 200 rc_sc body_bytes =
      if body_bytes < 28 + rc_sc * 24 then -8 else 0) ∧
    (rtp_rtcp_checked_check_rtcp_pt_body_typed buf cur 201 rc_sc body_bytes =
      if body_bytes < 8 + rc_sc * 24 then -8 else 0) ∧
    (body_bytes < 4 + rc_sc * 4 →
      rtp_rtcp_checked_check_rtcp_pt_body_typed buf cur 203 rc_sc body_bytes = -9) ∧
    (body_bytes = 4 + rc_sc * 4 →
      rtp_rtcp_checked_check_rtcp_pt_body_typed buf cur 203 rc_sc body_bytes = 0) ∧
    (body_bytes > 4 + rc_sc * 4 →
      let pos := cur + (4 + rc_sc * 4)
      let rlen := rtp_rtcp_checked_get_u8_typed buf pos
      let reason_end := pos + 1 + rlen
      let pad_bytes := aFxAndInt (aFxSubInt 4 (aFxAndInt (aFxAddInt 1 rlen) 3)) 3
      let aligned_end := reason_end + pad_bytes
      let body_end := cur + body_bytes
      rtp_rtcp_checked_check_rtcp_pt_body_typed buf cur 203 rc_sc body_bytes =
        if reason_end > body_end ∨ aligned_end ≠ body_end ∨
           rtp_rtcp_checked_zero_bytes_ok_p_typed buf reason_end pad_bytes = false
        then -9 else 0) ∧
    ((pt = 204 ∨ pt = 206) →
      rtp_rtcp_checked_check_rtcp_pt_body_typed buf cur pt rc_sc body_bytes =
        if body_bytes < 12 then -9 else 0) ∧
    (rtp_rtcp_checked_check_rtcp_pt_body_typed buf cur 205 rc_sc body_bytes =
      if (rc_sc = 1 ∧ body_bytes < 16) ∨ body_bytes < 12 then -9 else 0) ∧
    (rtp_rtcp_checked_check_rtcp_pt_body_typed buf cur 208 rc_sc body_bytes =
      if body_bytes < 8 then -9 else 0) ∧
    (rtp_rtcp_checked_check_rtcp_pt_body_typed buf cur 209 rc_sc body_bytes =
      if body_bytes < 20 then -9 else 0) ∧
    ((pt < 200 ∨ pt > 209) →
      rtp_rtcp_checked_check_rtcp_pt_body_typed buf cur pt rc_sc body_bytes = -7) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold rtp_rtcp_checked_check_rtcp_pt_body_typed; simp only [↓reduceDIte]; split <;> rfl
  · unfold rtp_rtcp_checked_check_rtcp_pt_body_typed
    simp only [show (201 : Int) ≠ 200 by omega, ↓reduceDIte]; split <;> rfl
  · intro hlt
    unfold rtp_rtcp_checked_check_rtcp_pt_body_typed
    simp only [show (203 : Int) ≠ 200 by omega, show (203 : Int) ≠ 201 by omega,
               show (203 : Int) ≠ 202 by omega, hlt, ↓reduceDIte]
  · intro heq
    unfold rtp_rtcp_checked_check_rtcp_pt_body_typed
    simp only [show (203 : Int) ≠ 200 by omega, show (203 : Int) ≠ 201 by omega,
               show (203 : Int) ≠ 202 by omega, heq,
               show ¬ (4 + rc_sc * 4 < 4 + rc_sc * 4) by omega, ↓reduceDIte]
  · intro hgt
    dsimp only; unfold rtp_rtcp_checked_check_rtcp_pt_body_typed
    simp only [show (203 : Int) ≠ 200 by omega, show (203 : Int) ≠ 201 by omega,
               show (203 : Int) ≠ 202 by omega, show ¬ (body_bytes < 4 + rc_sc * 4) by omega,
               show body_bytes ≠ 4 + rc_sc * 4 by omega, ↓reduceDIte]
    by_cases h1 : cur + (4 + rc_sc * 4) + 1 + rtp_rtcp_checked_get_u8_typed buf (cur + (4 + rc_sc * 4)) > cur + body_bytes
    · simp only [h1, true_or, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, false_or, ↓reduceDIte]
      by_cases h2 : cur + (4 + rc_sc * 4) + 1 + rtp_rtcp_checked_get_u8_typed buf (cur + (4 + rc_sc * 4)) +
          aFxAndInt (aFxSubInt 4 (aFxAndInt (aFxAddInt 1 (rtp_rtcp_checked_get_u8_typed buf (cur + (4 + rc_sc * 4)))) 3)) 3 =
          cur + body_bytes
      · simp only [h2, decide_true, Bool.not_true, Bool.false_eq_true, ne_eq, not_true_eq_false,
                   false_or, ↓reduceDIte]
        by_cases hz : rtp_rtcp_checked_zero_bytes_ok_p_typed buf
            (cur + (4 + rc_sc * 4) + 1 + rtp_rtcp_checked_get_u8_typed buf (cur + (4 + rc_sc * 4)))
            (aFxAndInt (aFxSubInt 4 (aFxAndInt (aFxAddInt 1 (rtp_rtcp_checked_get_u8_typed buf (cur + (4 + rc_sc * 4)))) 3)) 3) = false
        · simp only [hz, Bool.not_false, ↓reduceDIte, ↓reduceIte]
        · have hzt : rtp_rtcp_checked_zero_bytes_ok_p_typed buf
              (cur + (4 + rc_sc * 4) + 1 + rtp_rtcp_checked_get_u8_typed buf (cur + (4 + rc_sc * 4)))
              (aFxAndInt (aFxSubInt 4 (aFxAndInt (aFxAddInt 1 (rtp_rtcp_checked_get_u8_typed buf (cur + (4 + rc_sc * 4)))) 3)) 3) = true := by
            cases hv : rtp_rtcp_checked_zero_bytes_ok_p_typed buf
                (cur + (4 + rc_sc * 4) + 1 + rtp_rtcp_checked_get_u8_typed buf (cur + (4 + rc_sc * 4)))
                (aFxAndInt (aFxSubInt 4 (aFxAndInt (aFxAddInt 1 (rtp_rtcp_checked_get_u8_typed buf (cur + (4 + rc_sc * 4)))) 3)) 3)
            · exact False.elim (hz hv)
            · rfl
          simp only [hzt, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]; decide
      · rw [dite_eq_left_of_eq_true (eq_true (show (!decide (
              cur + (4 + rc_sc * 4) + 1 + rtp_rtcp_checked_get_u8_typed buf (cur + (4 + rc_sc * 4)) +
              aFxAndInt (aFxSubInt 4 (aFxAndInt (aFxAddInt 1 (rtp_rtcp_checked_get_u8_typed buf (cur + (4 + rc_sc * 4)))) 3)) 3 =
              cur + body_bytes)) = true by rw [decide_eq_false h2]; rfl))]
        exact (ite_eq_left_iff.mpr (fun hn => False.elim (hn (Or.inl h2)))).symm
  · intro hpt; rcases hpt with rfl | rfl <;>
    (unfold rtp_rtcp_checked_check_rtcp_pt_body_typed
     simp only [show ¬ ((204 : Int) = 200) by omega, show ¬ ((204 : Int) = 201) by omega,
                show ¬ ((204 : Int) = 202) by omega, show ¬ ((204 : Int) = 203) by omega,
                show ¬ ((206 : Int) = 200) by omega, show ¬ ((206 : Int) = 201) by omega,
                show ¬ ((206 : Int) = 202) by omega, show ¬ ((206 : Int) = 203) by omega,
                show ¬ ((206 : Int) = 204) by omega, show ¬ ((206 : Int) = 205) by omega,
                ↓reduceDIte]
     split <;> rfl)
  · unfold rtp_rtcp_checked_check_rtcp_pt_body_typed
    simp only [show ¬ ((205 : Int) = 200) by omega, show ¬ ((205 : Int) = 201) by omega,
               show ¬ ((205 : Int) = 202) by omega, show ¬ ((205 : Int) = 203) by omega,
               show ¬ ((205 : Int) = 204) by omega, ↓reduceDIte]
    by_cases h1 : rc_sc = 1 ∧ body_bytes < 16
    · simp only [show ((decide (rc_sc = 1)) && (decide (body_bytes < 16))) = true by
                   simp only [Bool.and_eq_true, decide_eq_true_eq]; exact h1,
                 show (rc_sc = 1 ∧ body_bytes < 16) ∨ body_bytes < 12 from Or.inl h1,
                 ↓reduceDIte, ↓reduceIte]
    · simp only [show ((decide (rc_sc = 1)) && (decide (body_bytes < 16))) = false by
                   simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                 h1, false_or, Bool.false_eq_true, ↓reduceDIte]
      split <;> rfl
  · unfold rtp_rtcp_checked_check_rtcp_pt_body_typed
    simp only [show ¬ ((208 : Int) = 200) by omega, show ¬ ((208 : Int) = 201) by omega,
               show ¬ ((208 : Int) = 202) by omega, show ¬ ((208 : Int) = 203) by omega,
               show ¬ ((208 : Int) = 204) by omega, show ¬ ((208 : Int) = 205) by omega,
               show ¬ ((208 : Int) = 206) by omega, show ¬ ((208 : Int) = 207) by omega,
               ↓reduceDIte]
    split <;> rfl
  · unfold rtp_rtcp_checked_check_rtcp_pt_body_typed
    simp only [show ¬ ((209 : Int) = 200) by omega, show ¬ ((209 : Int) = 201) by omega,
               show ¬ ((209 : Int) = 202) by omega, show ¬ ((209 : Int) = 203) by omega,
               show ¬ ((209 : Int) = 204) by omega, show ¬ ((209 : Int) = 205) by omega,
               show ¬ ((209 : Int) = 206) by omega, show ¬ ((209 : Int) = 207) by omega,
               show ¬ ((209 : Int) = 208) by omega, ↓reduceDIte]
    split <;> rfl
  · intro hout
    unfold rtp_rtcp_checked_check_rtcp_pt_body_typed
    simp only [show pt ≠ 200 by omega, show pt ≠ 201 by omega, show pt ≠ 202 by omega,
               show pt ≠ 203 by omega, show pt ≠ 204 by omega, show pt ≠ 205 by omega,
               show pt ≠ 206 by omega, show pt ≠ 207 by omega, show pt ≠ 208 by omega,
               show pt ≠ 209 by omega, ↓reduceDIte]

/-- Theorem 14: Universal RTCP SDES (`PT = 202`) item & chunk scanner and top-level PT 202
    dispatch: `-9` on missing END, short/non-zero 32-bit alignment padding relative to `cur`,
    truncated TLV item, trailing/short chunk bytes, or negative `rc_sc`; exact 32-bit aligned
    advance relative to `cur` on valid END; non-empty CNAME (`itype = 1 ∧ ilen > 0`) tracking
    on TLV items; and exact top-level `check-rtcp-pt-body` dispatch for `PT = 202` at `cur + 4`. -/
theorem rtcp_sdes_items_and_chunks_universal
    (buf : List Int) (cur p body_end chunks_left rem rc_sc body_bytes : Int)
    (saw_cname : Bool) (hrem : 0 ≤ rem) :
    let after := p + 1
    let rem4 := Int.fmod (after - cur) 4
    let pad_z := if rem4 = 0 then 0 else 4 - rem4
    ((p ≥ body_end ∨ rem ≤ 0) →
      rtp_rtcp_checked_scan_sdes_items_typed buf cur p body_end saw_cname rem hrem = -9) ∧
    (p < body_end → 0 < rem → rtp_rtcp_checked_get_u8_typed buf p = 0 →
      (pad_z > body_end - after ∨
       rtp_rtcp_checked_zero_bytes_ok_p_typed buf after pad_z = false) →
      rtp_rtcp_checked_scan_sdes_items_typed buf cur p body_end saw_cname rem hrem = -9) ∧
    (p < body_end → 0 < rem → rtp_rtcp_checked_get_u8_typed buf p = 0 →
      pad_z ≤ body_end - after →
      rtp_rtcp_checked_zero_bytes_ok_p_typed buf after pad_z = true →
      rtp_rtcp_checked_scan_sdes_items_typed buf cur p body_end saw_cname rem hrem =
        (after + pad_z) * 2 + (if saw_cname then 1 else 0)) ∧
    (p < body_end → 0 < rem → rtp_rtcp_checked_get_u8_typed buf p ≠ 0 →
      (body_end - p < 2 ∨ 2 + rtp_rtcp_checked_get_u8_typed buf (p + 1) > body_end - p) →
      rtp_rtcp_checked_scan_sdes_items_typed buf cur p body_end saw_cname rem hrem = -9) ∧
    (p < body_end → (hpos : 0 < rem) → rtp_rtcp_checked_get_u8_typed buf p ≠ 0 →
      2 ≤ body_end - p → 2 + rtp_rtcp_checked_get_u8_typed buf (p + 1) ≤ body_end - p →
      rtp_rtcp_checked_scan_sdes_items_typed buf cur p body_end saw_cname rem hrem =
        rtp_rtcp_checked_scan_sdes_items_typed buf cur
          (p + 2 + rtp_rtcp_checked_get_u8_typed buf (p + 1)) body_end
          (saw_cname || ((decide (rtp_rtcp_checked_get_u8_typed buf p = 1)) &&
                         (decide (rtp_rtcp_checked_get_u8_typed buf (p + 1) > 0))))
          (rem - 1) (by omega)) ∧
    (chunks_left ≤ 0 →
      rtp_rtcp_checked_scan_sdes_chunks_typed buf cur p body_end chunks_left saw_cname rem hrem =
        if p = body_end then (if saw_cname then 1 else 0) else -9) ∧
    (0 < chunks_left → (rem ≤ 0 ∨ body_end - p < 4) →
      rtp_rtcp_checked_scan_sdes_chunks_typed buf cur p body_end chunks_left saw_cname rem hrem = -9) ∧
    (0 < chunks_left → 0 < rem → (h4 : 4 ≤ body_end - p) →
      rtp_rtcp_checked_scan_sdes_items_typed buf cur (p + 4) body_end saw_cname (body_end - (p + 4)) (by omega) < 0 →
      rtp_rtcp_checked_scan_sdes_chunks_typed buf cur p body_end chunks_left saw_cname rem hrem = -9) ∧
    (0 < chunks_left → (hpos : 0 < rem) → (h4 : 4 ≤ body_end - p) →
      let res := rtp_rtcp_checked_scan_sdes_items_typed buf cur (p + 4) body_end saw_cname (body_end - (p + 4)) (by omega)
      0 ≤ res →
      rtp_rtcp_checked_scan_sdes_chunks_typed buf cur p body_end chunks_left saw_cname rem hrem =
        rtp_rtcp_checked_scan_sdes_chunks_typed buf cur (Int.fdiv res 2) body_end (chunks_left - 1)
          (decide (Int.fmod res 2 = 1)) (rem - 1) (by omega)) ∧
    (rc_sc < 0 →
      rtp_rtcp_checked_check_rtcp_pt_body_typed buf cur 202 rc_sc body_bytes = -9) ∧
    ((hnn : 0 ≤ rc_sc) →
      rtp_rtcp_checked_check_rtcp_pt_body_typed buf cur 202 rc_sc body_bytes =
        rtp_rtcp_checked_scan_sdes_chunks_typed buf cur (cur + 4) (cur + body_bytes) rc_sc false rc_sc hnn) := by
  dsimp only
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hor
    rw [rtp_rtcp_checked_scan_sdes_items_typed]
    rcases hor with hge | hle
    · simp only [hge, ↓reduceDIte]
    · split; · rfl
      simp only [hle, ↓reduceDIte]
  · intro hlt hpos h0 hor
    rw [rtp_rtcp_checked_scan_sdes_items_typed]
    simp only [show ¬ (p ≥ body_end) by omega, show ¬ (rem ≤ 0) by omega, h0, ↓reduceDIte]
    by_cases hm4 : Int.fmod (p + 1 - cur) 4 = 0
    · simp only [hm4, ↓reduceDIte, ↓reduceIte] at hor ⊢
      rcases hor with hov | hnz
      · simp only [hov, ↓reduceDIte]
      · split; · rfl
        simp only [hnz, Bool.not_false, ↓reduceDIte]
    · simp only [hm4, ↓reduceDIte, ↓reduceIte] at hor ⊢
      rcases hor with hov | hnz
      · simp only [hov, ↓reduceDIte]
      · split; · rfl
        simp only [hnz, Bool.not_false, ↓reduceDIte]
  · intro hlt hpos h0 hle hz
    rw [rtp_rtcp_checked_scan_sdes_items_typed]
    simp only [show ¬ (p ≥ body_end) by omega, show ¬ (rem ≤ 0) by omega, h0, ↓reduceDIte]
    by_cases hm4 : Int.fmod (p + 1 - cur) 4 = 0
    · simp only [hm4, ↓reduceDIte, ↓reduceIte] at hle hz ⊢
      simp only [show ¬ ((0 : Int) > body_end - (p + 1)) by omega, hz,
                 Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      cases saw_cname <;> simp only [Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
    · simp only [hm4, ↓reduceDIte, ↓reduceIte] at hle hz ⊢
      simp only [show ¬ (4 - Int.fmod (p + 1 - cur) 4 > body_end - (p + 1)) by omega, hz,
                 Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      cases saw_cname <;> simp only [Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
  · intro hlt hpos hnz hor
    rw [rtp_rtcp_checked_scan_sdes_items_typed]
    simp only [show ¬ (p ≥ body_end) by omega, show ¬ (rem ≤ 0) by omega, hnz, ↓reduceDIte]
    rcases hor with h2 | hov
    · simp only [h2, ↓reduceDIte]
    · split; · rfl
      simp only [hov, ↓reduceDIte]
  · intro hlt hpos hnz h2 hov
    rw [rtp_rtcp_checked_scan_sdes_items_typed]
    simp only [show ¬ (p ≥ body_end) by omega, show ¬ (rem ≤ 0) by omega, hnz,
               show ¬ (body_end - p < 2) by omega,
               show ¬ (2 + rtp_rtcp_checked_get_u8_typed buf (p + 1) > body_end - p) by omega,
               ↓reduceDIte]
  · intro hle
    rw [rtp_rtcp_checked_scan_sdes_chunks_typed]
    simp only [hle, ↓reduceDIte]; split <;> (try split) <;> rfl
  · intro hpos hor
    rw [rtp_rtcp_checked_scan_sdes_chunks_typed]
    simp only [show ¬ (chunks_left ≤ 0) by omega, ↓reduceDIte]
    rcases hor with hle | h4
    · simp only [hle, ↓reduceDIte]
    · split; · rfl
      simp only [h4, ↓reduceDIte]
  · intro hpos hremp h4 hneg
    rw [rtp_rtcp_checked_scan_sdes_chunks_typed]
    simp only [show ¬ (chunks_left ≤ 0) by omega, show ¬ (rem ≤ 0) by omega,
               show ¬ (body_end - p < 4) by omega, hneg, ↓reduceDIte]
  · intro hpos hremp h4 hres
    rw [rtp_rtcp_checked_scan_sdes_chunks_typed]
    simp only [show ¬ (chunks_left ≤ 0) by omega, show ¬ (rem ≤ 0) by omega,
               show ¬ (body_end - p < 4) by omega,
               show ¬ (rtp_rtcp_checked_scan_sdes_items_typed buf cur (p + 4) body_end saw_cname
                         (body_end - (p + 4)) (by omega) < 0) by omega,
               ↓reduceDIte]
  · intro hneg
    unfold rtp_rtcp_checked_check_rtcp_pt_body_typed
    simp only [show (202 : Int) ≠ 200 by omega, show (202 : Int) ≠ 201 by omega, hneg, ↓reduceDIte]
  · intro hnn
    unfold rtp_rtcp_checked_check_rtcp_pt_body_typed
    simp only [show (202 : Int) ≠ 200 by omega, show (202 : Int) ≠ 201 by omega,
               show ¬ (rc_sc < 0) by omega, ↓reduceDIte]

/-- Theorem 15: Universal RTCP XR (`PT = 207`) report-block scanner bounds, recursive block step,
    and top-level PT 207 dispatch (`-9` on short body `< 8 B`, truncated block header, or block
    length overrun; `0` on exact end; recursive advance by `bbytes = (len + 1) * 4`; report-block
    scan dispatched starting at `cur + 8` when `body_bytes >= 8`). -/
theorem rtcp_xr_blocks_universal (buf : List Int) (cur p body_end rem rc_sc body_bytes : Int)
    (hrem : 0 ≤ rem) :
    (p = body_end → rtp_rtcp_checked_scan_xr_blocks_typed buf p body_end rem hrem = 0) ∧
    ((p > body_end ∨ (p < body_end ∧ (rem ≤ 0 ∨ body_end - p < 4 ∨
      (rtp_rtcp_checked_get_be16_typed buf (p + 2) + 1) * 4 > body_end - p))) →
      rtp_rtcp_checked_scan_xr_blocks_typed buf p body_end rem hrem = -9) ∧
    (p < body_end → (hpos : 0 < rem) → 4 ≤ body_end - p →
      (rtp_rtcp_checked_get_be16_typed buf (p + 2) + 1) * 4 ≤ body_end - p →
      rtp_rtcp_checked_scan_xr_blocks_typed buf p body_end rem hrem =
        rtp_rtcp_checked_scan_xr_blocks_typed buf
          (p + (rtp_rtcp_checked_get_be16_typed buf (p + 2) + 1) * 4)
          body_end (rem - 1) (by omega)) ∧
    (body_bytes < 8 →
      rtp_rtcp_checked_check_rtcp_pt_body_typed buf cur 207 rc_sc body_bytes = -9) ∧
    ((hge : 8 ≤ body_bytes) →
      rtp_rtcp_checked_check_rtcp_pt_body_typed buf cur 207 rc_sc body_bytes =
        rtp_rtcp_checked_scan_xr_blocks_typed buf (cur + 8) (cur + body_bytes) (body_bytes - 8) (by omega)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro heq; rw [rtp_rtcp_checked_scan_xr_blocks_typed]; simp only [heq, ↓reduceDIte]
  · intro hor
    rw [rtp_rtcp_checked_scan_xr_blocks_typed]
    rcases hor with hgt | ⟨hlt, hbad⟩
    · simp only [show p ≠ body_end by omega, hgt, ↓reduceDIte]
    · simp only [show p ≠ body_end by omega, show ¬ (p > body_end) by omega, ↓reduceDIte]
      rcases hbad with hr | h4 | hov
      · simp only [hr, ↓reduceDIte]
      · split; · rfl
        simp only [h4, ↓reduceDIte]
      · split; · rfl
        split; · rfl
        simp only [hov, ↓reduceDIte]
  · intro hlt hpos h4 hfit
    rw [rtp_rtcp_checked_scan_xr_blocks_typed]
    simp only [show p ≠ body_end by omega, show ¬ (p > body_end) by omega,
               show ¬ (rem ≤ 0) by omega, show ¬ (body_end - p < 4) by omega,
               show ¬ ((rtp_rtcp_checked_get_be16_typed buf (p + 2) + 1) * 4 > body_end - p) by omega,
               ↓reduceDIte]
  · intro hlt
    unfold rtp_rtcp_checked_check_rtcp_pt_body_typed
    simp only [show (207 : Int) ≠ 200 by omega, show (207 : Int) ≠ 201 by omega,
               show (207 : Int) ≠ 202 by omega, show (207 : Int) ≠ 203 by omega,
               show (207 : Int) ≠ 204 by omega, show (207 : Int) ≠ 205 by omega,
               show (207 : Int) ≠ 206 by omega, hlt, ↓reduceDIte]
  · intro hge
    unfold rtp_rtcp_checked_check_rtcp_pt_body_typed
    simp only [show (207 : Int) ≠ 200 by omega, show (207 : Int) ≠ 201 by omega,
               show (207 : Int) ≠ 202 by omega, show (207 : Int) ≠ 203 by omega,
               show (207 : Int) ≠ 204 by omega, show (207 : Int) ≠ 205 by omega,
               show (207 : Int) ≠ 206 by omega, show ¬ (body_bytes < 8) by omega, ↓reduceDIte]

/-- Theorem 16: Universal RTCP compound framing (`step-rtcp-pkt`): `max-rtcp-pkts` (`-10`),
    truncated header (`-7`), invalid version (`-3`), unknown PT or length overrun (`-7`),
    strict RFC 3550 s6.1 policy (first packet must be SR/RR, `P` only on last packet -> `-8`),
    exact dispatch to `check-rtcp-pad` and `check-rtcp-pt-body` with `aFxAndInt b0 31` and
    `pkt_bytes - pad_len`, and exact success metadata slots including zero `meta[4]` for a
    first packet shorter than 8 unpadded bytes or a zero-source BYE, and `meta[6]` preservation. -/
theorem rtcp_step_framing_and_strict_s61_universal
    (buf mt : List Int) (cur end_v flags mrp : Int) :
    let subpkts := rtp_rtcp_checked_get_i64_typed mt 2
    let b0 := rtp_rtcp_checked_get_u8_typed buf cur
    let ver := aFxShrInt b0 6
    let p_bit := aFxAndInt (aFxShrInt b0 5) 1
    let rc_sc := aFxAndInt b0 31
    let pt := rtp_rtcp_checked_get_u8_typed buf (cur + 1)
    let pkt_bytes := (rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4
    let next_cur := cur + pkt_bytes
    let pad_len := rtp_rtcp_checked_check_rtcp_pad_typed buf next_cur pkt_bytes p_bit flags
    let body_bytes := pkt_bytes - pad_len
    let brc := rtp_rtcp_checked_check_rtcp_pt_body_typed buf cur pt rc_sc body_bytes
    (subpkts ≥ mrp →
      rtp_rtcp_checked_step_rtcp_pkt_typed buf cur end_v flags mrp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-10)) ∧
    (subpkts < mrp → end_v - cur < 4 →
      rtp_rtcp_checked_step_rtcp_pkt_typed buf cur end_v flags mrp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-7)) ∧
    (subpkts < mrp → 4 ≤ end_v - cur → ver ≠ 2 →
      rtp_rtcp_checked_step_rtcp_pkt_typed buf cur end_v flags mrp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-3)) ∧
    (subpkts < mrp → 4 ≤ end_v - cur → ver = 2 →
      (pt < 200 ∨ pt > 209 ∨ pkt_bytes > end_v - cur) →
      rtp_rtcp_checked_step_rtcp_pkt_typed buf cur end_v flags mrp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-7)) ∧
    (subpkts < mrp → 4 ≤ end_v - cur → ver = 2 → 200 ≤ pt → pt ≤ 209 → pkt_bytes ≤ end_v - cur →
      rtp_rtcp_checked_flag_set_p_typed flags 16 = true →
      ((subpkts = 0 ∧ pt ≠ 200 ∧ pt ≠ 201) ∨ (p_bit = 1 ∧ next_cur < end_v)) →
      rtp_rtcp_checked_step_rtcp_pkt_typed buf cur end_v flags mrp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-8)) ∧
    (subpkts < mrp → 4 ≤ end_v - cur → ver = 2 → 200 ≤ pt → pt ≤ 209 → pkt_bytes ≤ end_v - cur →
      (rtp_rtcp_checked_flag_set_p_typed flags 16 = false ∨ subpkts ≠ 0 ∨ pt = 200 ∨ pt = 201) →
      (rtp_rtcp_checked_flag_set_p_typed flags 16 = false ∨ p_bit ≠ 1 ∨ next_cur ≥ end_v) →
      (pad_len < 0 →
        rtp_rtcp_checked_step_rtcp_pkt_typed buf cur end_v flags mrp mt =
          rtp_rtcp_checked_meta_fail_typed mt pad_len) ∧
      (0 ≤ pad_len → brc < 0 →
        rtp_rtcp_checked_step_rtcp_pkt_typed buf cur end_v flags mrp mt =
          rtp_rtcp_checked_meta_fail_typed mt brc) ∧
      (0 ≤ pad_len → 0 ≤ brc → 10 ≤ aI64VecLenTyped mt →
        let res := rtp_rtcp_checked_step_rtcp_pkt_typed buf cur end_v flags mrp mt
        aI64VecLenTyped res = aI64VecLenTyped mt ∧
        rtp_rtcp_checked_get_i64_typed res 0 = next_cur ∧
        rtp_rtcp_checked_get_i64_typed res 1 = (if subpkts = 0 then pt else rtp_rtcp_checked_get_i64_typed mt 1) ∧
        rtp_rtcp_checked_get_i64_typed res 2 = subpkts + 1 ∧
        rtp_rtcp_checked_get_i64_typed res 3 =
          (if pt = 200 then rtp_rtcp_checked_get_i64_typed mt 3 + 1 else rtp_rtcp_checked_get_i64_typed mt 3) ∧
        rtp_rtcp_checked_get_i64_typed res 4 =
          (if subpkts = 0 then
             (if decide (body_bytes ≥ 8) && !(decide (pt = 203) && decide (rc_sc = 0))
              then rtp_rtcp_checked_get_be32_typed buf (cur + 4) else 0)
           else rtp_rtcp_checked_get_i64_typed mt 4) ∧
        rtp_rtcp_checked_get_i64_typed res 5 = (if brc = 1 then 1 else rtp_rtcp_checked_get_i64_typed mt 5) ∧
        rtp_rtcp_checked_get_i64_typed res 6 = rtp_rtcp_checked_get_i64_typed mt 6 ∧
        rtp_rtcp_checked_get_i64_typed res 7 = rtp_rtcp_checked_get_i64_typed mt 7 ∧
        rtp_rtcp_checked_get_i64_typed res 8 =
          (if pt = 202 then rtp_rtcp_checked_get_i64_typed mt 8 + 1 else rtp_rtcp_checked_get_i64_typed mt 8) ∧
        rtp_rtcp_checked_get_i64_typed res 9 = rtp_rtcp_checked_get_i64_typed mt 9 + pad_len)) := by
  dsimp only
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hcap
    unfold rtp_rtcp_checked_step_rtcp_pkt_typed
    simp only [hcap, ↓reduceDIte]
  · intro hlt h4
    unfold rtp_rtcp_checked_step_rtcp_pkt_typed
    simp only [show ¬ (rtp_rtcp_checked_get_i64_typed mt 2 ≥ mrp) by omega, h4, ↓reduceDIte]
  · intro hlt h4 hv
    unfold rtp_rtcp_checked_step_rtcp_pkt_typed
    simp only [show ¬ (rtp_rtcp_checked_get_i64_typed mt 2 ≥ mrp) by omega,
               show ¬ (end_v - cur < 4) by omega, ↓reduceDIte]
    rw [dite_eq_left_of_eq_true (eq_true (show (!decide (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf cur) 6 = 2)) = true by
                   rw [decide_eq_false hv]; rfl))]
  · intro hlt h4 hv hor
    unfold rtp_rtcp_checked_step_rtcp_pkt_typed
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (rtp_rtcp_checked_get_i64_typed mt 2 ≥ mrp) by omega))]
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (end_v - cur < 4) by omega))]
    rw [dite_eq_right_of_eq_false (eq_false (show (!decide (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf cur) 6 = 2)) ≠ true by
      simp only [hv, decide_true, Bool.not_true]; decide))]
    rcases hor with hpt0 | hpt1 | hov
    · simp only [show ((decide (rtp_rtcp_checked_get_u8_typed buf (cur + 1) < 200)) ||
                       (decide (rtp_rtcp_checked_get_u8_typed buf (cur + 1) > 209))) = true by
                   simp only [Bool.or_eq_true, decide_eq_true_eq]; left; exact hpt0, ↓reduceDIte]
    · simp only [show ((decide (rtp_rtcp_checked_get_u8_typed buf (cur + 1) < 200)) ||
                       (decide (rtp_rtcp_checked_get_u8_typed buf (cur + 1) > 209))) = true by
                   simp only [Bool.or_eq_true, decide_eq_true_eq]; right; exact hpt1, ↓reduceDIte]
    · by_cases hpt : ((decide (rtp_rtcp_checked_get_u8_typed buf (cur + 1) < 200)) ||
                      (decide (rtp_rtcp_checked_get_u8_typed buf (cur + 1) > 209))) = true
      · simp only [hpt, ↓reduceDIte]
      · simp only [hpt, Bool.false_eq_true, ↓reduceDIte, hov]
  · intro hlt h4 hv hpt0 hpt1 hle hfl16 hor
    unfold rtp_rtcp_checked_step_rtcp_pkt_typed
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (rtp_rtcp_checked_get_i64_typed mt 2 ≥ mrp) by omega))]
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ (end_v - cur < 4) by omega))]
    rw [dite_eq_right_of_eq_false (eq_false (show (!decide (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf cur) 6 = 2)) ≠ true by
      simp only [hv, decide_true, Bool.not_true]; decide))]
    rw [dite_eq_right_of_eq_false (eq_false (show ((decide (rtp_rtcp_checked_get_u8_typed buf (cur + 1) < 200)) ||
                     (decide (rtp_rtcp_checked_get_u8_typed buf (cur + 1) > 209))) ≠ true by
                   intro h; simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega))]
    rw [dite_eq_right_of_eq_false (eq_false (show ¬ ((rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4 > end_v - cur) by omega))]
    rcases hor with ⟨hs0, h200, h201⟩ | ⟨hp1, hnc⟩
    · simp only [hfl16, hs0, decide_true, Bool.true_and,
                 show (!((decide (rtp_rtcp_checked_get_u8_typed buf (cur + 1) = 200)) ||
                         (decide (rtp_rtcp_checked_get_u8_typed buf (cur + 1) = 201)))) = true by
                   rw [decide_eq_false h200, decide_eq_false h201]; rfl,
                 ↓reduceDIte]
    · by_cases hs1 : (((rtp_rtcp_checked_flag_set_p_typed flags 16) &&
                       (decide (rtp_rtcp_checked_get_i64_typed mt 2 = 0))) &&
                      !((decide (rtp_rtcp_checked_get_u8_typed buf (cur + 1) = 200)) ||
                        (decide (rtp_rtcp_checked_get_u8_typed buf (cur + 1) = 201)))) = true
      · simp only [hs1, ↓reduceDIte]
      · rw [dite_eq_right_of_eq_false (eq_false hs1)]
        simp only [hfl16, hp1, decide_true, Bool.true_and,
                   show decide (cur + (rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4 < end_v) = true by
                     simp only [decide_eq_true_eq]; exact hnc,
                   ↓reduceDIte]
  · intro hlt h4 hv hpt0 hpt1 hle hs1 hs2
    have hno_s1 : (((rtp_rtcp_checked_flag_set_p_typed flags 16) &&
                    (decide (rtp_rtcp_checked_get_i64_typed mt 2 = 0))) &&
                   !((decide (rtp_rtcp_checked_get_u8_typed buf (cur + 1) = 200)) ||
                     (decide (rtp_rtcp_checked_get_u8_typed buf (cur + 1) = 201)))) = false := by
      rcases hs1 with hf | hne | h200 | h201
      · simp only [hf, Bool.false_and]
      · simp only [decide_eq_false hne, Bool.and_false, Bool.false_and]
      · simp only [h200, decide_true, Bool.true_or, Bool.not_true, Bool.and_false]
      · simp only [h201, decide_true, Bool.or_true, Bool.not_true, Bool.and_false]
    have hno_s2 : (((rtp_rtcp_checked_flag_set_p_typed flags 16) &&
                    (decide (aFxAndInt (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf cur) 5) 1 = 1))) &&
                   (decide (cur + (rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4 < end_v))) = false := by
      rcases hs2 with hf | hnp | hge
      · simp only [hf, Bool.false_and]
      · simp only [decide_eq_false hnp, Bool.and_false, Bool.false_and]
      · simp only [show decide (cur + (rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4 < end_v) = false by
                     simp only [decide_eq_false_iff_not]; omega, Bool.and_false]
    have hstep_body :
        rtp_rtcp_checked_step_rtcp_pkt_typed buf cur end_v flags mrp mt =
        (let subpkts := rtp_rtcp_checked_get_i64_typed mt 2
         let b0 := rtp_rtcp_checked_get_u8_typed buf cur
         let p_bit := aFxAndInt (aFxShrInt b0 5) 1
         let rc_sc := aFxAndInt b0 31
         let pt := rtp_rtcp_checked_get_u8_typed buf (cur + 1)
         let pkt_bytes := (rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4
         let next_cur := cur + pkt_bytes
         let pad_len := rtp_rtcp_checked_check_rtcp_pad_typed buf next_cur pkt_bytes p_bit flags
         if _h : pad_len < 0 then rtp_rtcp_checked_meta_fail_typed mt pad_len
         else
           let body_bytes := pkt_bytes - pad_len
           let brc := rtp_rtcp_checked_check_rtcp_pt_body_typed buf cur pt rc_sc body_bytes
           if _h : brc < 0 then rtp_rtcp_checked_meta_fail_typed mt brc
           else
             let sr_cnt := rtp_rtcp_checked_get_i64_typed mt 3
             let has_cn := rtp_rtcp_checked_get_i64_typed mt 5
             let sdes_cnt := rtp_rtcp_checked_get_i64_typed mt 8
             let tot_pad := rtp_rtcp_checked_get_i64_typed mt 9
             let n_fpt := if _h : subpkts = 0 then pt else rtp_rtcp_checked_get_i64_typed mt 1
             let n_fssrc := if _h : subpkts = 0 then
                              (if _h : decide (body_bytes ≥ 8) && !(decide (pt = 203) && decide (rc_sc = 0))
                               then rtp_rtcp_checked_get_be32_typed buf (cur + 4) else 0)
                            else rtp_rtcp_checked_get_i64_typed mt 4
             let m1 := rtp_rtcp_checked_put_i64_typed (rtp_rtcp_checked_put_i64_typed mt 0 next_cur) 1 n_fpt
             let m2 := rtp_rtcp_checked_put_i64_typed (rtp_rtcp_checked_put_i64_typed m1 2 (subpkts + 1)) 3
                         (if _h : pt = 200 then sr_cnt + 1 else sr_cnt)
             let m3 := rtp_rtcp_checked_put_i64_typed (rtp_rtcp_checked_put_i64_typed m2 4 n_fssrc) 5
                         (if _h : brc = 1 then 1 else has_cn)
             rtp_rtcp_checked_put_i64_typed
               (rtp_rtcp_checked_put_i64_typed m3 8 (if _h : pt = 202 then sdes_cnt + 1 else sdes_cnt))
               9 (tot_pad + pad_len)) := by
      unfold rtp_rtcp_checked_step_rtcp_pkt_typed
      simp only [show ¬ (rtp_rtcp_checked_get_i64_typed mt 2 ≥ mrp) by omega,
                 show ¬ (end_v - cur < 4) by omega, hv, decide_true, Bool.not_true, Bool.false_eq_true,
                 show ((decide (rtp_rtcp_checked_get_u8_typed buf (cur + 1) < 200)) ||
                       (decide (rtp_rtcp_checked_get_u8_typed buf (cur + 1) > 209))) = false by
                   simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                 show ¬ ((rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4 > end_v - cur) by omega,
                 hno_s1, hno_s2, ↓reduceDIte]
    refine ⟨?_, ?_, ?_⟩
    · intro hpad
      rw [hstep_body]; dsimp only
      simp only [hpad, ↓reduceDIte]
    · intro hpad hbrc
      rw [hstep_body]; dsimp only
      simp only [show ¬ (rtp_rtcp_checked_check_rtcp_pad_typed buf
                   (cur + (rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4)
                   ((rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4)
                   (aFxAndInt (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf cur) 5) 1) flags < 0) by omega,
                 hbrc, ↓reduceDIte]
    · intro hpad hbrc hm
      rw [hstep_body]; dsimp only
      simp only [show ¬ (rtp_rtcp_checked_check_rtcp_pad_typed buf
                   (cur + (rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4)
                   ((rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4)
                   (aFxAndInt (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf cur) 5) 1) flags < 0) by omega,
                 show ¬ (rtp_rtcp_checked_check_rtcp_pt_body_typed buf cur
                   (rtp_rtcp_checked_get_u8_typed buf (cur + 1))
                   (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf cur) 31)
                   ((rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4 -
                    rtp_rtcp_checked_check_rtcp_pad_typed buf
                      (cur + (rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4)
                      ((rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4)
                      (aFxAndInt (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf cur) 5) 1) flags) < 0) by omega,
                 ↓reduceDIte]
      have hput_len : ∀ (xs : List Int) (i v : Int), aI64VecLenTyped (rtp_rtcp_checked_put_i64_typed xs i v) = aI64VecLenTyped xs :=
        put_i64_len
      have hget_same : ∀ (xs : List Int) (i v : Int), 0 ≤ i → i < 10 → 10 ≤ aI64VecLenTyped xs →
          rtp_rtcp_checked_get_i64_typed (rtp_rtcp_checked_put_i64_typed xs i v) i = v := by
        intro xs i v hi0 hi1 hxs
        rw [get_i64_in_bounds _ i hi0 (by rw [hput_len]; omega),
            put_i64_ref_same xs i v hi0 (by omega)]
      have hget_ne : ∀ (xs : List Int) (i j v : Int), 0 ≤ j → j < 10 → j ≠ i → 10 ≤ aI64VecLenTyped xs →
          rtp_rtcp_checked_get_i64_typed (rtp_rtcp_checked_put_i64_typed xs i v) j =
            rtp_rtcp_checked_get_i64_typed xs j := by
        intro xs i j v hj0 hj1 hne hxs
        rw [get_i64_in_bounds _ j hj0 (by rw [hput_len]; omega),
            put_i64_ref_ne xs i j v hj0 hne,
            get_i64_in_bounds xs j hj0 (by omega)]
      refine ⟨by simp only [hput_len], ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
      · repeat (first | rw [hget_ne _ _ 0 _ (by omega) (by omega) (by omega) (by (try simp only [hput_len]); exact hm)]
                      | rw [hget_same _ 0 _ (by omega) (by omega) (by (try simp only [hput_len]); exact hm)])
      · repeat (first | rw [hget_ne _ _ 1 _ (by omega) (by omega) (by omega) (by (try simp only [hput_len]); exact hm)]
                      | rw [hget_same _ 1 _ (by omega) (by omega) (by (try simp only [hput_len]); exact hm)])
        split <;> rfl
      · repeat (first | rw [hget_ne _ _ 2 _ (by omega) (by omega) (by omega) (by (try simp only [hput_len]); exact hm)]
                      | rw [hget_same _ 2 _ (by omega) (by omega) (by (try simp only [hput_len]); exact hm)])
      · repeat (first | rw [hget_ne _ _ 3 _ (by omega) (by omega) (by omega) (by (try simp only [hput_len]); exact hm)]
                      | rw [hget_same _ 3 _ (by omega) (by omega) (by (try simp only [hput_len]); exact hm)])
        split <;> rfl
      · repeat (first | rw [hget_ne _ _ 4 _ (by omega) (by omega) (by omega) (by (try simp only [hput_len]); exact hm)]
                      | rw [hget_same _ 4 _ (by omega) (by omega) (by (try simp only [hput_len]); exact hm)])
        split
        · split <;> rfl
        · rfl
      · repeat (first | rw [hget_ne _ _ 5 _ (by omega) (by omega) (by omega) (by (try simp only [hput_len]); exact hm)]
                      | rw [hget_same _ 5 _ (by omega) (by omega) (by (try simp only [hput_len]); exact hm)])
        split <;> rfl
      · repeat (rw [hget_ne _ _ 6 _ (by omega) (by omega) (by omega) (by (try simp only [hput_len]); exact hm)])
      · repeat (rw [hget_ne _ _ 7 _ (by omega) (by omega) (by omega) (by (try simp only [hput_len]); exact hm)])
      · repeat (first | rw [hget_ne _ _ 8 _ (by omega) (by omega) (by omega) (by (try simp only [hput_len]); exact hm)]
                      | rw [hget_same _ 8 _ (by omega) (by omega) (by (try simp only [hput_len]); exact hm)])
        split <;> rfl
      · rw [hget_same _ 9 _ (by omega) (by omega) (by (try simp only [hput_len]); exact hm)]

private theorem step_rtcp_pkt_preserves_meta67 (buf mt : List Int) (cur end_v flags mrp : Int)
    (hm : 10 ≤ aI64VecLenTyped mt)
    (hok : 0 ≤ rtp_rtcp_checked_get_i64_typed (rtp_rtcp_checked_step_rtcp_pkt_typed buf cur end_v flags mrp mt) 0) :
    aI64VecLenTyped (rtp_rtcp_checked_step_rtcp_pkt_typed buf cur end_v flags mrp mt) = aI64VecLenTyped mt ∧
    rtp_rtcp_checked_get_i64_typed (rtp_rtcp_checked_step_rtcp_pkt_typed buf cur end_v flags mrp mt) 6 =
      rtp_rtcp_checked_get_i64_typed mt 6 ∧
    rtp_rtcp_checked_get_i64_typed (rtp_rtcp_checked_step_rtcp_pkt_typed buf cur end_v flags mrp mt) 7 =
      rtp_rtcp_checked_get_i64_typed mt 7 := by
  have hst := rtcp_step_framing_and_strict_s61_universal buf mt cur end_v flags mrp
  dsimp only at hst
  have hfail_neg : ∀ e : Int, e < 0 →
      rtp_rtcp_checked_get_i64_typed (rtp_rtcp_checked_meta_fail_typed mt e) 0 < 0 := by
    intro e he
    rw [get_i64_in_bounds _ 0 (by omega) (by rw [meta_fail_len]; omega)]
    unfold rtp_rtcp_checked_meta_fail_typed
    rw [meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) 0 (by omega) (by omega)]
    simp only [↓reduceIte]; exact he
  by_cases h1 : rtp_rtcp_checked_get_i64_typed mt 2 ≥ mrp
  · rw [hst.1 h1] at hok; have := hfail_neg (-10) (by omega); omega
  by_cases h2 : end_v - cur < 4
  · rw [hst.2.1 (by omega) h2] at hok; have := hfail_neg (-7) (by omega); omega
  by_cases h3 : aFxShrInt (rtp_rtcp_checked_get_u8_typed buf cur) 6 ≠ 2
  · rw [hst.2.2.1 (by omega) (by omega) h3] at hok; have := hfail_neg (-3) (by omega); omega
  have hv : aFxShrInt (rtp_rtcp_checked_get_u8_typed buf cur) 6 = 2 := by omega
  by_cases h4 : rtp_rtcp_checked_get_u8_typed buf (cur + 1) < 200 ∨
                rtp_rtcp_checked_get_u8_typed buf (cur + 1) > 209 ∨
                (rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4 > end_v - cur
  · rw [hst.2.2.2.1 (by omega) (by omega) hv h4] at hok; have := hfail_neg (-7) (by omega); omega
  have hpt0 : 200 ≤ rtp_rtcp_checked_get_u8_typed buf (cur + 1) := by omega
  have hpt1 : rtp_rtcp_checked_get_u8_typed buf (cur + 1) ≤ 209 := by omega
  have hle : (rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4 ≤ end_v - cur := by omega
  by_cases hs1 : rtp_rtcp_checked_flag_set_p_typed flags 16 = true ∧
                 rtp_rtcp_checked_get_i64_typed mt 2 = 0 ∧
                 rtp_rtcp_checked_get_u8_typed buf (cur + 1) ≠ 200 ∧
                 rtp_rtcp_checked_get_u8_typed buf (cur + 1) ≠ 201
  · rw [hst.2.2.2.2.1 (by omega) (by omega) hv hpt0 hpt1 hle hs1.1 (Or.inl hs1.2)] at hok
    have := hfail_neg (-8) (by omega); omega
  by_cases hs2 : rtp_rtcp_checked_flag_set_p_typed flags 16 = true ∧
                 aFxAndInt (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf cur) 5) 1 = 1 ∧
                 cur + (rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4 < end_v
  · rw [hst.2.2.2.2.1 (by omega) (by omega) hv hpt0 hpt1 hle hs2.1 (Or.inr hs2.2)] at hok
    have := hfail_neg (-8) (by omega); omega
  have hs1' : rtp_rtcp_checked_flag_set_p_typed flags 16 = false ∨
              rtp_rtcp_checked_get_i64_typed mt 2 ≠ 0 ∨
              rtp_rtcp_checked_get_u8_typed buf (cur + 1) = 200 ∨
              rtp_rtcp_checked_get_u8_typed buf (cur + 1) = 201 := by
    cases hf : rtp_rtcp_checked_flag_set_p_typed flags 16
    · left; rfl
    · right
      by_cases hsub : rtp_rtcp_checked_get_i64_typed mt 2 = 0
      · by_cases hp200 : rtp_rtcp_checked_get_u8_typed buf (cur + 1) = 200
        · right; left; exact hp200
        · by_cases hp201 : rtp_rtcp_checked_get_u8_typed buf (cur + 1) = 201
          · right; right; exact hp201
          · exfalso; exact hs1 ⟨hf, hsub, hp200, hp201⟩
      · left; exact hsub
  have hs2' : rtp_rtcp_checked_flag_set_p_typed flags 16 = false ∨
              aFxAndInt (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf cur) 5) 1 ≠ 1 ∨
              cur + (rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4 ≥ end_v := by
    cases hf : rtp_rtcp_checked_flag_set_p_typed flags 16
    · left; rfl
    · right
      by_cases hp : aFxAndInt (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf cur) 5) 1 = 1
      · right
        by_cases hlt : cur + (rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4 < end_v
        · exfalso; exact hs2 ⟨hf, hp, hlt⟩
        · omega
      · left; exact hp
  have hcont := hst.2.2.2.2.2 (by omega) (by omega) hv hpt0 hpt1 hle hs1' hs2'
  by_cases hpad : rtp_rtcp_checked_check_rtcp_pad_typed buf
      (cur + (rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4)
      ((rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4)
      (aFxAndInt (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf cur) 5) 1) flags < 0
  · rw [hcont.1 hpad] at hok; have := hfail_neg _ hpad; omega
  by_cases hbrc : rtp_rtcp_checked_check_rtcp_pt_body_typed buf cur
      (rtp_rtcp_checked_get_u8_typed buf (cur + 1))
      (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf cur) 31)
      ((rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4 -
       rtp_rtcp_checked_check_rtcp_pad_typed buf
         (cur + (rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4)
         ((rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4)
         (aFxAndInt (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf cur) 5) 1) flags) < 0
  · rw [hcont.2.1 (by omega) hbrc] at hok; have := hfail_neg _ hbrc; omega
  have hok_slots := hcont.2.2 (by omega) (by omega) hm
  exact ⟨hok_slots.1, hok_slots.2.2.2.2.2.2.2.1, hok_slots.2.2.2.2.2.2.2.2.1⟩

private theorem scan_rtcp_loop_preserves_meta67 (buf : List Int) (end_v flags mrp : Int)
    (rem : Int) (hrem : 0 ≤ rem) :
    ∀ (cur : Int) (mt : List Int), 10 ≤ aI64VecLenTyped mt →
      0 ≤ rtp_rtcp_checked_get_i64_typed
            (rtp_rtcp_checked_scan_rtcp_loop_typed buf cur end_v flags mrp mt rem hrem) 0 →
      rtp_rtcp_checked_get_i64_typed
        (rtp_rtcp_checked_scan_rtcp_loop_typed buf cur end_v flags mrp mt rem hrem) 6 =
          rtp_rtcp_checked_get_i64_typed mt 6 ∧
      rtp_rtcp_checked_get_i64_typed
        (rtp_rtcp_checked_scan_rtcp_loop_typed buf cur end_v flags mrp mt rem hrem) 7 =
          rtp_rtcp_checked_get_i64_typed mt 7 := by
  have hfail_neg : ∀ (xs : List Int) (e : Int), 10 ≤ aI64VecLenTyped xs → e < 0 →
      rtp_rtcp_checked_get_i64_typed (rtp_rtcp_checked_meta_fail_typed xs e) 0 < 0 := by
    intro xs e hxs he
    rw [get_i64_in_bounds _ 0 (by omega) (by rw [meta_fail_len]; omega)]
    unfold rtp_rtcp_checked_meta_fail_typed
    rw [meta_write_ref xs hxs e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) 0 (by omega) (by omega)]
    simp only [↓reduceIte]; exact he
  have hdone : ∀ (xs : List Int), 10 ≤ aI64VecLenTyped xs →
      rtp_rtcp_checked_get_i64_typed
        (rtp_rtcp_checked_put_i64_typed (rtp_rtcp_checked_put_i64_typed xs 0 2) 5
          (rtp_rtcp_checked_get_i64_typed xs 2 * 4)) 6 = rtp_rtcp_checked_get_i64_typed xs 6 ∧
      rtp_rtcp_checked_get_i64_typed
        (rtp_rtcp_checked_put_i64_typed (rtp_rtcp_checked_put_i64_typed xs 0 2) 5
          (rtp_rtcp_checked_get_i64_typed xs 2 * 4)) 7 = rtp_rtcp_checked_get_i64_typed xs 7 := by
    intro xs hxs
    constructor
    · rw [get_i64_in_bounds _ 6 (by omega) (by rw [put_i64_len, put_i64_len]; omega),
          put_i64_ref_ne _ 5 6 _ (by omega) (by omega),
          put_i64_ref_ne xs 0 6 2 (by omega) (by omega),
          get_i64_in_bounds xs 6 (by omega) (by omega)]
    · rw [get_i64_in_bounds _ 7 (by omega) (by rw [put_i64_len, put_i64_len]; omega),
          put_i64_ref_ne _ 5 7 _ (by omega) (by omega),
          put_i64_ref_ne xs 0 7 2 (by omega) (by omega),
          get_i64_in_bounds xs 7 (by omega) (by omega)]
  induction hn : rem.toNat generalizing rem with
  | zero =>
    intro cur mt hm hok
    have hrem0 : rem = 0 := by omega
    subst hrem0
    rw [rtp_rtcp_checked_scan_rtcp_loop_typed] at hok ⊢
    by_cases hge : cur ≥ end_v
    · simp only [hge, ↓reduceDIte] at hok ⊢
      by_cases h8 : ((rtp_rtcp_checked_flag_set_p_typed flags 16) &&
                     !(decide (rtp_rtcp_checked_get_i64_typed mt 5 = 1))) = true
      · simp only [h8, ↓reduceDIte] at hok
        have := hfail_neg mt (-8) hm (by omega); omega
      · simp only [h8, ↓reduceDIte]; exact hdone mt hm
    · simp only [hge, show (0 : Int) ≤ 0 by omega, ↓reduceDIte] at hok
      have := hfail_neg mt (-7) hm (by omega); omega
  | succ k ih =>
    intro cur mt hm hok
    have hpos : 0 < rem := by omega
    rw [rtp_rtcp_checked_scan_rtcp_loop_typed] at hok ⊢
    by_cases hge : cur ≥ end_v
    · simp only [hge, ↓reduceDIte] at hok ⊢
      by_cases h8 : ((rtp_rtcp_checked_flag_set_p_typed flags 16) &&
                     !(decide (rtp_rtcp_checked_get_i64_typed mt 5 = 1))) = true
      · simp only [h8, ↓reduceDIte] at hok
        have := hfail_neg mt (-8) hm (by omega); omega
      · simp only [h8, ↓reduceDIte]; exact hdone mt hm
    · simp only [hge, show ¬ (rem ≤ 0) by omega, ↓reduceDIte] at hok ⊢
      by_cases hneg : rtp_rtcp_checked_get_i64_typed
          (rtp_rtcp_checked_step_rtcp_pkt_typed buf cur end_v flags mrp mt) 0 < 0
      · simp only [hneg, ↓reduceDIte] at hok; omega
      · simp only [hneg, ↓reduceDIte] at hok ⊢
        have hstep67 := step_rtcp_pkt_preserves_meta67 buf mt cur end_v flags mrp hm (by omega)
        have hrec := ih (rem - 1) (by omega) (by omega)
                       (rtp_rtcp_checked_get_i64_typed
                         (rtp_rtcp_checked_step_rtcp_pkt_typed buf cur end_v flags mrp mt) 0)
                       (rtp_rtcp_checked_step_rtcp_pkt_typed buf cur end_v flags mrp mt)
                       (by rw [hstep67.1]; exact hm) hok
        exact ⟨by rw [hrec.1, hstep67.2.1], by rw [hrec.2, hstep67.2.2]⟩

/-- Theorem 17: Universal RTCP preflight precedence (`validate-rtcp-body`: `< 4 B -> -2`,
    `ver != 2 -> -3`, `O(1)` `slen > max-payload -> -11` before scanning any sub-packets),
    compound loop termination (`scan-rtcp-loop`: missing strict non-empty SDES CNAME -> `-8`,
    otherwise `meta[0] = 2` and `meta[5] = subpkts * 4`; plus immediate error propagation from
    `step-rtcp-pkt`), and exact `meta[6] = off` / `meta[7] = slen` preservation on valid RTCP. -/
theorem rtcp_scan_loop_termination_and_strict_cname_universal
    (buf mt : List Int) (off slen cur end_v flags mrp mp rem : Int) (hrem : 0 ≤ rem) :
    (slen < 4 →
      rtp_rtcp_checked_validate_rtcp_body_typed buf off slen flags mrp mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-2)) ∧
    (4 ≤ slen → aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 ≠ 2 →
      rtp_rtcp_checked_validate_rtcp_body_typed buf off slen flags mrp mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-3)) ∧
    (4 ≤ slen → aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 = 2 →
      slen > mp →
      rtp_rtcp_checked_validate_rtcp_body_typed buf off slen flags mrp mp mt =
        rtp_rtcp_checked_meta_fail_typed mt (-11)) ∧
    (cur ≥ end_v → rtp_rtcp_checked_flag_set_p_typed flags 16 = true →
      rtp_rtcp_checked_get_i64_typed mt 5 ≠ 1 →
      rtp_rtcp_checked_scan_rtcp_loop_typed buf cur end_v flags mrp mt rem hrem =
        rtp_rtcp_checked_meta_fail_typed mt (-8)) ∧
    (cur ≥ end_v →
      (rtp_rtcp_checked_flag_set_p_typed flags 16 = false ∨ rtp_rtcp_checked_get_i64_typed mt 5 = 1) →
      rtp_rtcp_checked_scan_rtcp_loop_typed buf cur end_v flags mrp mt rem hrem =
        rtp_rtcp_checked_put_i64_typed
          (rtp_rtcp_checked_put_i64_typed mt 0 2) 5 (rtp_rtcp_checked_get_i64_typed mt 2 * 4)) ∧
    (cur < end_v → 0 < rem →
      let m1 := rtp_rtcp_checked_step_rtcp_pkt_typed buf cur end_v flags mrp mt
      rtp_rtcp_checked_get_i64_typed m1 0 < 0 →
      rtp_rtcp_checked_scan_rtcp_loop_typed buf cur end_v flags mrp mt rem hrem = m1) ∧
    (10 ≤ aI64VecLenTyped mt →
      let res := rtp_rtcp_checked_validate_rtcp_body_typed buf off slen flags mrp mp mt
      0 ≤ rtp_rtcp_checked_get_i64_typed res 0 →
      rtp_rtcp_checked_get_i64_typed res 6 = off ∧
      rtp_rtcp_checked_get_i64_typed res 7 = slen) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hlt; unfold rtp_rtcp_checked_validate_rtcp_body_typed; simp only [hlt, ↓reduceDIte]
  · intro hge hne
    unfold rtp_rtcp_checked_validate_rtcp_body_typed
    simp only [show ¬ (slen < 4) by omega, ↓reduceDIte]
    rw [dite_eq_left_of_eq_true (eq_true (show (!decide (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 = 2)) = true by
                   rw [decide_eq_false hne]; rfl))]
  · intro hge hv hmp
    unfold rtp_rtcp_checked_validate_rtcp_body_typed
    simp only [show ¬ (slen < 4) by omega, hv, decide_true, Bool.not_true, Bool.false_eq_true,
               hmp, ↓reduceDIte]
  · intro hge hf16 hcn
    rw [rtp_rtcp_checked_scan_rtcp_loop_typed]
    simp only [hge, hf16, Bool.true_and, ↓reduceDIte]
    rw [dite_eq_left_of_eq_true (eq_true (show (!decide (rtp_rtcp_checked_get_i64_typed mt 5 = 1)) = true by
                   rw [decide_eq_false hcn]; rfl))]
  · intro hge hok
    rw [rtp_rtcp_checked_scan_rtcp_loop_typed]
    simp only [hge, ↓reduceDIte]
    have hno8 : ((rtp_rtcp_checked_flag_set_p_typed flags 16) &&
                 !(decide (rtp_rtcp_checked_get_i64_typed mt 5 = 1))) = false := by
      rcases hok with hf | hc
      · simp only [hf, Bool.false_and]
      · simp only [hc, decide_true, Bool.not_true, Bool.and_false]
    simp only [hno8, Bool.false_eq_true, ↓reduceDIte]
  · intro hlt hpos m1 hneg
    rw [rtp_rtcp_checked_scan_rtcp_loop_typed]
    simp only [show ¬ (cur ≥ end_v) by omega, show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
    dsimp only [m1] at hneg ⊢
    rw [dite_eq_left_of_eq_true (eq_true hneg)]
  · intro hm res hok
    have hfail_neg : ∀ e : Int, e < 0 →
        rtp_rtcp_checked_get_i64_typed (rtp_rtcp_checked_meta_fail_typed mt e) 0 < 0 := by
      intro e he
      rw [get_i64_in_bounds _ 0 (by omega) (by rw [meta_fail_len]; omega)]
      unfold rtp_rtcp_checked_meta_fail_typed
      rw [meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) 0 (by omega) (by omega)]
      simp only [↓reduceIte]; exact he
    dsimp only [res] at hok ⊢
    unfold rtp_rtcp_checked_validate_rtcp_body_typed at hok ⊢
    by_cases h4 : slen < 4
    · simp only [h4, ↓reduceDIte] at hok
      have := hfail_neg (-2) (by omega); omega
    by_cases hv : aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 = 2
    · by_cases hmp : slen > mp
      · rw [dite_eq_right_of_eq_false (eq_false h4)] at hok
        rw [dite_eq_right_of_eq_false (eq_false (show (!decide (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 = 2)) ≠ true by
          simp only [hv, decide_true, Bool.not_true]; decide))] at hok
        rw [dite_eq_left_of_eq_true (eq_true hmp)] at hok
        have := hfail_neg (-11) (by omega); omega
      · rw [dite_eq_right_of_eq_false (eq_false h4)] at hok ⊢
        rw [dite_eq_right_of_eq_false (eq_false (show (!decide (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 = 2)) ≠ true by
          simp only [hv, decide_true, Bool.not_true]; decide))] at hok ⊢
        rw [dite_eq_right_of_eq_false (eq_false hmp)] at hok ⊢
        let m0 := rtp_rtcp_checked_meta_write_typed mt off 0 0 0 0 0 off slen 0 0
        have hm0_len : 10 ≤ aI64VecLenTyped m0 := by
          change 10 ≤ aI64VecLenTyped (rtp_rtcp_checked_meta_write_typed mt off 0 0 0 0 0 off slen 0 0)
          rw [meta_write_len]; exact hm
        have hpr := scan_rtcp_loop_preserves_meta67 buf (off + slen) flags mrp slen (by omega) off m0 hm0_len hok
        have hm6 : rtp_rtcp_checked_get_i64_typed m0 6 = off := by
          rw [get_i64_in_bounds m0 6 (by omega) (by omega)]
          rw [meta_write_ref mt hm off 0 0 0 0 0 off slen 0 0 6 (by omega) (by omega)]
          simp only [show (6 : Int) ≠ 0 by omega, show (6 : Int) ≠ 1 by omega, show (6 : Int) ≠ 2 by omega,
                     show (6 : Int) ≠ 3 by omega, show (6 : Int) ≠ 4 by omega, show (6 : Int) ≠ 5 by omega, ↓reduceIte]
        have hm7 : rtp_rtcp_checked_get_i64_typed m0 7 = slen := by
          rw [get_i64_in_bounds m0 7 (by omega) (by omega)]
          rw [meta_write_ref mt hm off 0 0 0 0 0 off slen 0 0 7 (by omega) (by omega)]
          simp only [show (7 : Int) ≠ 0 by omega, show (7 : Int) ≠ 1 by omega, show (7 : Int) ≠ 2 by omega,
                     show (7 : Int) ≠ 3 by omega, show (7 : Int) ≠ 4 by omega, show (7 : Int) ≠ 5 by omega,
                     show (7 : Int) ≠ 6 by omega, ↓reduceIte]
        exact ⟨by rw [hpr.1, hm6], by rw [hpr.2, hm7]⟩
    · simp only [h4, show (!decide (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 = 2)) = true by
                   rw [decide_eq_false hv]; rfl, ↓reduceDIte] at hok
      have := hfail_neg (-3) (by omega); omega

private theorem finish_rtp_len (buf mt : List Int) (off end_v p_bit pt seq ts ssrc he ee flags mp : Int) :
    aI64VecLenTyped (rtp_rtcp_checked_finish_rtp_typed buf off end_v p_bit pt seq ts ssrc he ee flags mp mt) =
      aI64VecLenTyped mt := by
  unfold rtp_rtcp_checked_finish_rtp_typed; dsimp only
  by_cases hp : p_bit = 1
  · rw [dite_eq_left_of_eq_true (eq_true hp)]
    by_cases h1 : rtp_rtcp_checked_flag_set_p_typed flags 4 = true
    · rw [dite_eq_left_of_eq_true (eq_true h1)]; exact meta_fail_len mt _
    rw [dite_eq_right_of_eq_false (eq_false h1)]
    by_cases h2 : end_v - he < 1
    · rw [dite_eq_left_of_eq_true (eq_true h2)]; exact meta_fail_len mt _
    rw [dite_eq_right_of_eq_false (eq_false h2)]
    by_cases h3 : ((decide (rtp_rtcp_checked_get_u8_typed buf (end_v - 1) < 1)) ||
                   (decide (rtp_rtcp_checked_get_u8_typed buf (end_v - 1) > end_v - he))) = true
    · rw [dite_eq_left_of_eq_true (eq_true h3)]; exact meta_fail_len mt _
    rw [dite_eq_right_of_eq_false (eq_false h3)]
    by_cases h4 : (if _h : rtp_rtcp_checked_flag_set_p_typed flags 8 = true then
                     !(rtp_rtcp_checked_zero_bytes_ok_p_typed buf (end_v - rtp_rtcp_checked_get_u8_typed buf (end_v - 1))
                       (rtp_rtcp_checked_get_u8_typed buf (end_v - 1) - 1))
                   else false) = true
    · rw [dite_eq_left_of_eq_true (eq_true h4)]; exact meta_fail_len mt _
    rw [dite_eq_right_of_eq_false (eq_false h4)]
    by_cases h5 : end_v - he - rtp_rtcp_checked_get_u8_typed buf (end_v - 1) > mp
    · rw [dite_eq_left_of_eq_true (eq_true h5)]; exact meta_fail_len mt _
    rw [dite_eq_right_of_eq_false (eq_false h5)]; exact meta_write_len mt _ _ _ _ _ _ _ _ _ _
  · rw [dite_eq_right_of_eq_false (eq_false hp)]
    by_cases h5 : end_v - he > mp
    · rw [dite_eq_left_of_eq_true (eq_true h5)]; exact meta_fail_len mt _
    rw [dite_eq_right_of_eq_false (eq_false h5)]; exact meta_write_len mt _ _ _ _ _ _ _ _ _ _

private theorem validate_rtp_body_len (buf mt : List Int) (off slen flags meb mee mp : Int) :
    aI64VecLenTyped (rtp_rtcp_checked_validate_rtp_body_typed buf off slen flags meb mee mp mt) =
      aI64VecLenTyped mt := by
  unfold rtp_rtcp_checked_validate_rtp_body_typed
  by_cases h1 : slen < 12
  · rw [dite_eq_left_of_eq_true (eq_true h1)]; exact meta_fail_len mt _
  rw [dite_eq_right_of_eq_false (eq_false h1)]; dsimp only
  by_cases h2 : (!decide (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 6 = 2)) = true
  · rw [dite_eq_left_of_eq_true (eq_true h2)]; exact meta_fail_len mt _
  rw [dite_eq_right_of_eq_false (eq_false h2)]
  by_cases h3 : (((rtp_rtcp_checked_flag_set_p_typed flags 1) &&
                  (decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 ≥ 64))) &&
                 (decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 ≤ 95))) = true
  · rw [dite_eq_left_of_eq_true (eq_true h3)]; exact meta_fail_len mt _
  rw [dite_eq_right_of_eq_false (eq_false h3)]
  by_cases h3b : ((decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 = 72)) ||
                  (decide (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf (off + 1)) 127 = 73))) = true
  · rw [dite_eq_left_of_eq_true (eq_true h3b)]; exact meta_fail_len mt _
  rw [dite_eq_right_of_eq_false (eq_false h3b)]
  by_cases h4 : 12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4 > slen
  · rw [dite_eq_left_of_eq_true (eq_true h4)]; exact meta_fail_len mt _
  rw [dite_eq_right_of_eq_false (eq_false h4)]
  by_cases hx : aFxAndInt (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf off) 4) 1 = 1
  · rw [dite_eq_left_of_eq_true (eq_true hx)]
    by_cases h5 : rtp_rtcp_checked_flag_set_p_typed flags 2 = true
    · rw [dite_eq_left_of_eq_true (eq_true h5)]; exact meta_fail_len mt _
    rw [dite_eq_right_of_eq_false (eq_false h5)]
    by_cases h6 : off + slen - (off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4)) < 4
    · rw [dite_eq_left_of_eq_true (eq_true h6)]; exact meta_fail_len mt _
    rw [dite_eq_right_of_eq_false (eq_false h6)]
    by_cases h7 : ((decide (rtp_rtcp_checked_get_be16_typed buf (off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4) + 2) * 4 >
                      off + slen - (off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4) + 4))) ||
                   (decide (rtp_rtcp_checked_get_be16_typed buf (off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4) + 2) * 4 > meb))) = true
    · rw [dite_eq_left_of_eq_true (eq_true h7)]; exact meta_fail_len mt _
    rw [dite_eq_right_of_eq_false (eq_false h7)]
    by_cases h8 : rtp_rtcp_checked_check_rtp_ext_elems_typed buf
        (rtp_rtcp_checked_get_be16_typed buf (off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4)))
        (off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4) + 4)
        (rtp_rtcp_checked_get_be16_typed buf (off + (12 + aFxAndInt (rtp_rtcp_checked_get_u8_typed buf off) 15 * 4) + 2) * 4) mee < 0
    · rw [dite_eq_left_of_eq_true (eq_true h8)]; exact meta_fail_len mt _
    rw [dite_eq_right_of_eq_false (eq_false h8)]
    exact finish_rtp_len buf mt _ _ _ _ _ _ _ _ _ _ _
  · rw [dite_eq_right_of_eq_false (eq_false hx)]
    exact finish_rtp_len buf mt _ _ _ _ _ _ _ _ _ _ _

private theorem step_rtcp_pkt_len (buf mt : List Int) (cur end_v flags mrp : Int) :
    aI64VecLenTyped (rtp_rtcp_checked_step_rtcp_pkt_typed buf cur end_v flags mrp mt) =
      aI64VecLenTyped mt := by
  unfold rtp_rtcp_checked_step_rtcp_pkt_typed
  by_cases h1 : rtp_rtcp_checked_get_i64_typed mt 2 ≥ mrp
  · rw [dite_eq_left_of_eq_true (eq_true h1)]; exact meta_fail_len mt _
  rw [dite_eq_right_of_eq_false (eq_false h1)]
  by_cases h2 : end_v - cur < 4
  · rw [dite_eq_left_of_eq_true (eq_true h2)]; exact meta_fail_len mt _
  rw [dite_eq_right_of_eq_false (eq_false h2)]
  dsimp only
  by_cases h3 : (!decide (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf cur) 6 = 2)) = true
  · rw [dite_eq_left_of_eq_true (eq_true h3)]; exact meta_fail_len mt _
  rw [dite_eq_right_of_eq_false (eq_false h3)]
  by_cases h4 : ((decide (rtp_rtcp_checked_get_u8_typed buf (cur + 1) < 200)) ||
                 (decide (rtp_rtcp_checked_get_u8_typed buf (cur + 1) > 209))) = true
  · rw [dite_eq_left_of_eq_true (eq_true h4)]; exact meta_fail_len mt _
  rw [dite_eq_right_of_eq_false (eq_false h4)]
  by_cases h5 : (rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4 > end_v - cur
  · rw [dite_eq_left_of_eq_true (eq_true h5)]; exact meta_fail_len mt _
  rw [dite_eq_right_of_eq_false (eq_false h5)]
  by_cases h6 : ((rtp_rtcp_checked_flag_set_p_typed flags 16 && decide (rtp_rtcp_checked_get_i64_typed mt 2 = 0)) &&
                 !(decide (rtp_rtcp_checked_get_u8_typed buf (cur + 1) = 200) ||
                   decide (rtp_rtcp_checked_get_u8_typed buf (cur + 1) = 201))) = true
  · rw [dite_eq_left_of_eq_true (eq_true h6)]; exact meta_fail_len mt _
  rw [dite_eq_right_of_eq_false (eq_false h6)]
  by_cases h7 : ((rtp_rtcp_checked_flag_set_p_typed flags 16 &&
                  decide (aFxAndInt (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf cur) 5) 1 = 1)) &&
                 decide (cur + (rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4 < end_v)) = true
  · rw [dite_eq_left_of_eq_true (eq_true h7)]; exact meta_fail_len mt _
  rw [dite_eq_right_of_eq_false (eq_false h7)]
  by_cases h8 : rtp_rtcp_checked_check_rtcp_pad_typed buf
      (cur + (rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4)
      ((rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4)
      (aFxAndInt (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf cur) 5) 1) flags < 0
  · rw [dite_eq_left_of_eq_true (eq_true h8)]; exact meta_fail_len mt _
  rw [dite_eq_right_of_eq_false (eq_false h8)]
  by_cases h9 : rtp_rtcp_checked_check_rtcp_pt_body_typed buf cur
      (rtp_rtcp_checked_get_u8_typed buf (cur + 1))
      (aFxAndInt (rtp_rtcp_checked_get_u8_typed buf cur) 31)
      ((rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4 -
        rtp_rtcp_checked_check_rtcp_pad_typed buf
          (cur + (rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4)
          ((rtp_rtcp_checked_get_be16_typed buf (cur + 2) + 1) * 4)
          (aFxAndInt (aFxShrInt (rtp_rtcp_checked_get_u8_typed buf cur) 5) 1) flags) < 0
  · rw [dite_eq_left_of_eq_true (eq_true h9)]; exact meta_fail_len mt _
  rw [dite_eq_right_of_eq_false (eq_false h9)]
  repeat rw [put_i64_len]

private theorem scan_rtcp_loop_len (buf mt : List Int) (cur end_v flags mrp rem : Int) (hrem : 0 ≤ rem) :
    aI64VecLenTyped (rtp_rtcp_checked_scan_rtcp_loop_typed buf cur end_v flags mrp mt rem hrem) =
      aI64VecLenTyped mt := by
  induction hn : rem.toNat generalizing cur mt rem with
  | zero =>
    rw [rtp_rtcp_checked_scan_rtcp_loop_typed]; dsimp only
    split
    · split
      · exact meta_fail_len mt _
      · rw [put_i64_len, put_i64_len]
    · simp only [show rem ≤ 0 by omega, ↓reduceDIte]; exact meta_fail_len mt _
  | succ k ih =>
    rw [rtp_rtcp_checked_scan_rtcp_loop_typed]; dsimp only
    split
    · split
      · exact meta_fail_len mt _
      · rw [put_i64_len, put_i64_len]
    · simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
      split
      · exact step_rtcp_pkt_len buf mt cur end_v flags mrp
      · rw [ih _ _ (rem - 1) (by omega) (by omega)]
        exact step_rtcp_pkt_len buf mt cur end_v flags mrp

private theorem validate_rtcp_body_len (buf mt : List Int) (off slen flags mrp mp : Int) :
    aI64VecLenTyped (rtp_rtcp_checked_validate_rtcp_body_typed buf off slen flags mrp mp mt) =
      aI64VecLenTyped mt := by
  unfold rtp_rtcp_checked_validate_rtcp_body_typed; dsimp only
  split; · exact meta_fail_len mt _
  split; · exact meta_fail_len mt _
  split; · exact meta_fail_len mt _
  rw [scan_rtcp_loop_len, meta_write_len]

/-- Theorem 18: Universal metadata vector length preservation across all three top-level
    `*-validate-into` entry points. -/
theorem rtp_rtcp_meta_len_preserved_universal
    (buf mt : List Int) (off slen flags meb mee mrp mp : Int) :
    aI64VecLenTyped (rtp_rtcp_checked_rtp_validate_into_typed buf off slen flags meb mee mp mt) =
      aI64VecLenTyped mt ∧
    aI64VecLenTyped (rtp_rtcp_checked_rtcp_validate_into_typed buf off slen flags mrp mp mt) =
      aI64VecLenTyped mt ∧
    aI64VecLenTyped (rtp_rtcp_checked_rtp_rtcp_validate_into_typed buf off slen flags meb mee mrp mp mt) =
      aI64VecLenTyped mt := by
  have hcl := (rtp_clear_short_meta_universal buf mt off slen flags meb mee mrp mp).1
  refine ⟨?_, ?_, ?_⟩
  · unfold rtp_rtcp_checked_rtp_validate_into_typed
    by_cases h0 : aI64VecLenTyped mt < 10
    · rw [dite_eq_left_of_eq_true (eq_true h0)]; exact hcl
    rw [dite_eq_right_of_eq_false (eq_false h0)]
    by_cases h1 : (if _h : (!(rtp_rtcp_checked_check_span_typed (aU8VecLenTyped buf) off slen)) = true then true else
                   if _h : (!(rtp_rtcp_checked_rtp_flags_valid_p_typed flags)) = true then true else
                   if _h : meb < 0 then true else if _h : meb > rtp_rtcp_checked_max_fixnum_typed then true else
                   if _h : mee < 0 then true else if _h : mee > rtp_rtcp_checked_max_fixnum_typed then true else
                   if _h : mp < 0 then true else decide (mp > rtp_rtcp_checked_max_fixnum_typed)) = true
    · rw [dite_eq_left_of_eq_true (eq_true h1)]; exact meta_fail_len mt _
    rw [dite_eq_right_of_eq_false (eq_false h1)]; exact validate_rtp_body_len buf mt _ _ _ _ _ _
  · unfold rtp_rtcp_checked_rtcp_validate_into_typed
    by_cases h0 : aI64VecLenTyped mt < 10
    · rw [dite_eq_left_of_eq_true (eq_true h0)]; exact hcl
    rw [dite_eq_right_of_eq_false (eq_false h0)]
    by_cases h1 : (if _h : (!(rtp_rtcp_checked_check_span_typed (aU8VecLenTyped buf) off slen)) = true then true else
                   if _h : (!(rtp_rtcp_checked_rtp_flags_valid_p_typed flags)) = true then true else
                   if _h : mrp < 1 then true else if _h : mrp > rtp_rtcp_checked_max_fixnum_typed then true else
                   if _h : mp < 0 then true else decide (mp > rtp_rtcp_checked_max_fixnum_typed)) = true
    · rw [dite_eq_left_of_eq_true (eq_true h1)]; exact meta_fail_len mt _
    rw [dite_eq_right_of_eq_false (eq_false h1)]; exact validate_rtcp_body_len buf mt _ _ _ _ _
  · unfold rtp_rtcp_checked_rtp_rtcp_validate_into_typed
    by_cases h0 : aI64VecLenTyped mt < 10
    · rw [dite_eq_left_of_eq_true (eq_true h0)]; exact hcl
    rw [dite_eq_right_of_eq_false (eq_false h0)]
    by_cases h1 : (if _h : (!(rtp_rtcp_checked_check_span_typed (aU8VecLenTyped buf) off slen)) = true then true else
                   if _h : (!(rtp_rtcp_checked_rtp_flags_valid_p_typed flags)) = true then true else
                   if _h : meb < 0 then true else if _h : meb > rtp_rtcp_checked_max_fixnum_typed then true else
                   if _h : mee < 0 then true else if _h : mee > rtp_rtcp_checked_max_fixnum_typed then true else
                   if _h : mrp < 1 then true else if _h : mrp > rtp_rtcp_checked_max_fixnum_typed then true else
                   if _h : mp < 0 then true else decide (mp > rtp_rtcp_checked_max_fixnum_typed)) = true
    · rw [dite_eq_left_of_eq_true (eq_true h1)]; exact meta_fail_len mt _
    rw [dite_eq_right_of_eq_false (eq_false h1)]
    by_cases h2 : slen < 4
    · rw [dite_eq_left_of_eq_true (eq_true h2)]; exact meta_fail_len mt _
    rw [dite_eq_right_of_eq_false (eq_false h2)]; dsimp only
    split; · exact meta_fail_len mt _
    split
    · exact validate_rtcp_body_len buf mt _ _ _ _ _
    · exact validate_rtp_body_len buf mt _ _ _ _ _ _

/-! ## Section 5: Canonical RTP v2 Encoder Size, Check, Canary & Byte-for-Byte Identity -/

/-- Theorem 19: Universal exact characterization of `rtp-encode-size` and `rtp-encode-check`
    (`-12` on any out-of-range header field, RFC 3550 s12 reserved PT `72`/`73`, bad payload span,
    or insufficient `dst` capacity; `12 + pay_len` otherwise). -/
theorem rtp_encode_size_and_check_universal
    (marker pt seq ts ssrc : Int) (payload : List Int) (pay_off pay_len dst_len wp : Int) :
    (rtp_rtcp_checked_rtp_encode_size_typed pay_len =
      if pay_len < 0 ∨ pay_len > rtp_rtcp_checked_max_fixnum_typed - 12 then -12 else 12 + pay_len) ∧
    ((0 ≤ marker ∧ marker ≤ 1 ∧ 0 ≤ pt ∧ pt ≤ 127 ∧ pt ≠ 72 ∧ pt ≠ 73 ∧ 0 ≤ seq ∧ seq ≤ 65535 ∧
      0 ≤ ts ∧ ts ≤ 4294967295 ∧ 0 ≤ ssrc ∧ ssrc ≤ 4294967295 ∧
      0 ≤ pay_len ∧ pay_len ≤ rtp_rtcp_checked_max_fixnum_typed - 12 ∧
      0 ≤ dst_len ∧ 0 ≤ wp ∧ wp ≤ dst_len ∧
      rtp_rtcp_checked_check_span_typed (aU8VecLenTyped payload) pay_off pay_len = true ∧
      12 + pay_len ≤ dst_len - wp) ↔
     (rtp_rtcp_checked_rtp_encode_check_typed marker pt seq ts ssrc payload pay_off pay_len dst_len wp =
        12 + pay_len ∧
      rtp_rtcp_checked_rtp_encode_check_typed marker pt seq ts ssrc payload pay_off pay_len dst_len wp ≥ 12)) ∧
    (rtp_rtcp_checked_rtp_encode_check_typed marker pt seq ts ssrc payload pay_off pay_len dst_len wp < 12 →
     rtp_rtcp_checked_rtp_encode_check_typed marker pt seq ts ssrc payload pay_off pay_len dst_len wp = -12) := by
  refine ⟨?_, ?_, ?_⟩
  · unfold rtp_rtcp_checked_rtp_encode_size_typed
    by_cases h1 : pay_len < 0
    · simp only [h1, true_or, ↓reduceDIte, ↓reduceIte]
    · by_cases h2 : pay_len > rtp_rtcp_checked_max_fixnum_typed - 12
      · simp only [h1, h2, or_true, decide_true, ↓reduceDIte, ↓reduceIte]
      · simp only [h1, h2, or_self, decide_false, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
  · constructor
    · rintro ⟨hm0, hm1, hpt0, hpt1, hpt72, hpt73, hsq0, hsq1, hts0, hts1, hss0, hss1, hpl0, hpl1, hd0, hw0, hw1, hsp, hcap⟩
      have heq : rtp_rtcp_checked_rtp_encode_check_typed marker pt seq ts ssrc payload pay_off pay_len dst_len wp =
          12 + pay_len := by
        unfold rtp_rtcp_checked_rtp_encode_check_typed
        simp only [show ¬ (marker < 0) by omega, show ¬ (marker > 1) by omega,
                   show ¬ (pt < 0) by omega, show ¬ (pt > 127) by omega,
                   hpt72, hpt73,
                   show ¬ (seq < 0) by omega, show ¬ (seq > 65535) by omega,
                   show ¬ (ts < 0) by omega, show ¬ (ts > 4294967295) by omega,
                   show ¬ (ssrc < 0) by omega, show ¬ (ssrc > 4294967295) by omega,
                   show ¬ (pay_len < 0) by omega, show ¬ (pay_len > rtp_rtcp_checked_max_fixnum_typed - 12) by omega,
                   show ¬ (dst_len < 0) by omega, show ¬ (wp < 0) by omega,
                   show decide (wp > dst_len) = false by simp only [decide_eq_false_iff_not]; omega,
                   hsp, Bool.not_true, Bool.false_eq_true,
                   show ¬ (dst_len - wp < 12 + pay_len) by omega, ↓reduceDIte]
      exact ⟨heq, by omega⟩
    · rintro ⟨_, hge⟩
      unfold rtp_rtcp_checked_rtp_encode_check_typed at hge
      by_cases hnbad :
          (if _h : marker < 0 then true else if _h : marker > 1 then true else
           if _h : pt < 0 then true else if _h : pt > 127 then true else
           if _h : pt = 72 then true else if _h : pt = 73 then true else
           if _h : seq < 0 then true else if _h : seq > 65535 then true else
           if _h : ts < 0 then true else if _h : ts > 4294967295 then true else
           if _h : ssrc < 0 then true else if _h : ssrc > 4294967295 then true else
           if _h : pay_len < 0 then true else if _h : pay_len > rtp_rtcp_checked_max_fixnum_typed - 12 then true else
           if _h : dst_len < 0 then true else if _h : wp < 0 then true else
           decide (wp > dst_len)) = true
      · rw [dite_eq_left_of_eq_true (eq_true hnbad)] at hge; omega
      rw [dite_eq_right_of_eq_false (eq_false hnbad)] at hge
      by_cases hsp : (!(rtp_rtcp_checked_check_span_typed (aU8VecLenTyped payload) pay_off pay_len)) = true
      · rw [dite_eq_left_of_eq_true (eq_true hsp)] at hge; omega
      rw [dite_eq_right_of_eq_false (eq_false hsp)] at hge
      by_cases hcap : dst_len - wp < 12 + pay_len
      · rw [dite_eq_left_of_eq_true (eq_true hcap)] at hge; omega
      have hsp_t : rtp_rtcp_checked_check_span_typed (aU8VecLenTyped payload) pay_off pay_len = true := by
        cases h : rtp_rtcp_checked_check_span_typed (aU8VecLenTyped payload) pay_off pay_len
        · simp only [h, Bool.not_false] at hsp; exact False.elim (hsp trivial)
        · rfl
      have h01 : ¬ (marker < 0) := fun h => hnbad (by rw [dite_eq_left_of_eq_true (eq_true h)])
      rw [dite_eq_right_of_eq_false (eq_false h01)] at hnbad
      have h02 : ¬ (marker > 1) := fun h => hnbad (by rw [dite_eq_left_of_eq_true (eq_true h)])
      rw [dite_eq_right_of_eq_false (eq_false h02)] at hnbad
      have h03 : ¬ (pt < 0) := fun h => hnbad (by rw [dite_eq_left_of_eq_true (eq_true h)])
      rw [dite_eq_right_of_eq_false (eq_false h03)] at hnbad
      have h04 : ¬ (pt > 127) := fun h => hnbad (by rw [dite_eq_left_of_eq_true (eq_true h)])
      rw [dite_eq_right_of_eq_false (eq_false h04)] at hnbad
      have h04a : pt ≠ 72 := fun h => hnbad (by rw [dite_eq_left_of_eq_true (eq_true h)])
      rw [dite_eq_right_of_eq_false (eq_false h04a)] at hnbad
      have h04b : pt ≠ 73 := fun h => hnbad (by rw [dite_eq_left_of_eq_true (eq_true h)])
      rw [dite_eq_right_of_eq_false (eq_false h04b)] at hnbad
      have h05 : ¬ (seq < 0) := fun h => hnbad (by rw [dite_eq_left_of_eq_true (eq_true h)])
      rw [dite_eq_right_of_eq_false (eq_false h05)] at hnbad
      have h06 : ¬ (seq > 65535) := fun h => hnbad (by rw [dite_eq_left_of_eq_true (eq_true h)])
      rw [dite_eq_right_of_eq_false (eq_false h06)] at hnbad
      have h07 : ¬ (ts < 0) := fun h => hnbad (by rw [dite_eq_left_of_eq_true (eq_true h)])
      rw [dite_eq_right_of_eq_false (eq_false h07)] at hnbad
      have h08 : ¬ (ts > 4294967295) := fun h => hnbad (by rw [dite_eq_left_of_eq_true (eq_true h)])
      rw [dite_eq_right_of_eq_false (eq_false h08)] at hnbad
      have h09 : ¬ (ssrc < 0) := fun h => hnbad (by rw [dite_eq_left_of_eq_true (eq_true h)])
      rw [dite_eq_right_of_eq_false (eq_false h09)] at hnbad
      have h10 : ¬ (ssrc > 4294967295) := fun h => hnbad (by rw [dite_eq_left_of_eq_true (eq_true h)])
      rw [dite_eq_right_of_eq_false (eq_false h10)] at hnbad
      have h11 : ¬ (pay_len < 0) := fun h => hnbad (by rw [dite_eq_left_of_eq_true (eq_true h)])
      rw [dite_eq_right_of_eq_false (eq_false h11)] at hnbad
      have h12 : ¬ (pay_len > rtp_rtcp_checked_max_fixnum_typed - 12) := fun h => hnbad (by rw [dite_eq_left_of_eq_true (eq_true h)])
      rw [dite_eq_right_of_eq_false (eq_false h12)] at hnbad
      have h13 : ¬ (dst_len < 0) := fun h => hnbad (by rw [dite_eq_left_of_eq_true (eq_true h)])
      rw [dite_eq_right_of_eq_false (eq_false h13)] at hnbad
      have h14 : ¬ (wp < 0) := fun h => hnbad (by rw [dite_eq_left_of_eq_true (eq_true h)])
      rw [dite_eq_right_of_eq_false (eq_false h14)] at hnbad
      have h15 : ¬ (wp > dst_len) := fun h => hnbad (decide_eq_true h)
      exact ⟨by omega, by omega, by omega, by omega, h04a, h04b, by omega, by omega, by omega, by omega,
             by omega, by omega, by omega, by omega, by omega, by omega, by omega, hsp_t, by omega⟩
  · intro hlt
    unfold rtp_rtcp_checked_rtp_encode_check_typed at hlt ⊢
    by_cases hb :
        (if _h : marker < 0 then true else if _h : marker > 1 then true else
         if _h : pt < 0 then true else if _h : pt > 127 then true else
         if _h : pt = 72 then true else if _h : pt = 73 then true else
         if _h : seq < 0 then true else if _h : seq > 65535 then true else
         if _h : ts < 0 then true else if _h : ts > 4294967295 then true else
         if _h : ssrc < 0 then true else if _h : ssrc > 4294967295 then true else
         if _h : pay_len < 0 then true else if _h : pay_len > rtp_rtcp_checked_max_fixnum_typed - 12 then true else
         if _h : dst_len < 0 then true else if _h : wp < 0 then true else
         decide (wp > dst_len)) = true
    · rw [dite_eq_left_of_eq_true (eq_true hb)]
    · rw [dite_eq_right_of_eq_false (eq_false hb)] at hlt ⊢
      by_cases hsp : (!(rtp_rtcp_checked_check_span_typed (aU8VecLenTyped payload) pay_off pay_len)) = true
      · rw [dite_eq_left_of_eq_true (eq_true hsp)]
      · rw [dite_eq_right_of_eq_false (eq_false hsp)] at hlt ⊢
        by_cases hcap : dst_len - wp < 12 + pay_len
        · rw [dite_eq_left_of_eq_true (eq_true hcap)]
        · rw [dite_eq_right_of_eq_false (eq_false hcap)] at hlt
          have h01 : ¬ (marker < 0) := fun h => hb (by rw [dite_eq_left_of_eq_true (eq_true h)])
          rw [dite_eq_right_of_eq_false (eq_false h01)] at hb
          have h02 : ¬ (marker > 1) := fun h => hb (by rw [dite_eq_left_of_eq_true (eq_true h)])
          rw [dite_eq_right_of_eq_false (eq_false h02)] at hb
          have h03 : ¬ (pt < 0) := fun h => hb (by rw [dite_eq_left_of_eq_true (eq_true h)])
          rw [dite_eq_right_of_eq_false (eq_false h03)] at hb
          have h04 : ¬ (pt > 127) := fun h => hb (by rw [dite_eq_left_of_eq_true (eq_true h)])
          rw [dite_eq_right_of_eq_false (eq_false h04)] at hb
          have h04a : pt ≠ 72 := fun h => hb (by rw [dite_eq_left_of_eq_true (eq_true h)])
          rw [dite_eq_right_of_eq_false (eq_false h04a)] at hb
          have h04b : pt ≠ 73 := fun h => hb (by rw [dite_eq_left_of_eq_true (eq_true h)])
          rw [dite_eq_right_of_eq_false (eq_false h04b)] at hb
          have h05 : ¬ (seq < 0) := fun h => hb (by rw [dite_eq_left_of_eq_true (eq_true h)])
          rw [dite_eq_right_of_eq_false (eq_false h05)] at hb
          have h06 : ¬ (seq > 65535) := fun h => hb (by rw [dite_eq_left_of_eq_true (eq_true h)])
          rw [dite_eq_right_of_eq_false (eq_false h06)] at hb
          have h07 : ¬ (ts < 0) := fun h => hb (by rw [dite_eq_left_of_eq_true (eq_true h)])
          rw [dite_eq_right_of_eq_false (eq_false h07)] at hb
          have h08 : ¬ (ts > 4294967295) := fun h => hb (by rw [dite_eq_left_of_eq_true (eq_true h)])
          rw [dite_eq_right_of_eq_false (eq_false h08)] at hb
          have h09 : ¬ (ssrc < 0) := fun h => hb (by rw [dite_eq_left_of_eq_true (eq_true h)])
          rw [dite_eq_right_of_eq_false (eq_false h09)] at hb
          have h10 : ¬ (ssrc > 4294967295) := fun h => hb (by rw [dite_eq_left_of_eq_true (eq_true h)])
          rw [dite_eq_right_of_eq_false (eq_false h10)] at hb
          have h11 : ¬ (pay_len < 0) := fun h => hb (by rw [dite_eq_left_of_eq_true (eq_true h)])
          omega

/-- Theorem 20: Universal byte-for-byte identity, prefix/suffix canary preservation, and length
    preservation for `copy-span-loop` at arbitrary `dp`, `sp`, `i`, and `rem`. -/
theorem rtp_copy_span_loop_universal
    (dst src : List Int) (dp sp i rem : Int) (hrem : 0 ≤ rem)
    (hdp0 : 0 ≤ dp + i) (hdp1 : dp + i + rem ≤ aU8VecLenTyped dst)
    (hsp0 : 0 ≤ sp + i) (hsp1 : sp + i + rem ≤ aU8VecLenTyped src) :
    let out := rtp_rtcp_checked_copy_span_loop_typed dst dp src sp i rem hrem
    aU8VecLenTyped out = aU8VecLenTyped dst ∧
    (∀ k : Int, 0 ≤ k → k < rem →
      aU8VecRefTyped out (dp + i + k) = aU8VecRefTyped src (sp + i + k)) ∧
    (∀ j : Int, 0 ≤ j → (j < dp + i ∨ dp + i + rem ≤ j) →
      aU8VecRefTyped out j = aU8VecRefTyped dst j) := by
  induction hn : rem.toNat generalizing dst i rem with
  | zero =>
    have h0 : rem ≤ 0 := by omega
    dsimp only; rw [rtp_rtcp_checked_copy_span_loop_typed]
    simp only [h0, ↓reduceDIte]
    exact ⟨trivial, fun k hk0 hk1 => by omega, fun _ _ _ => trivial⟩
  | succ m ih =>
    have hpos : ¬ (rem ≤ 0) := by omega
    dsimp only; rw [rtp_rtcp_checked_copy_span_loop_typed]
    simp only [hpos, ↓reduceDIte]
    let b := rtp_rtcp_checked_get_u8_typed src (sp + i)
    let dst1 := rtp_rtcp_checked_put_u8_typed dst (dp + i) b
    have hb_eq : b = aU8VecRefTyped src (sp + i) := get_u8_in_bounds src (sp + i) hsp0 (by omega)
    have hb_bnd : 0 ≤ b ∧ b ≤ 255 := get_u8_bounds src (sp + i)
    have hlen1 : aU8VecLenTyped dst1 = aU8VecLenTyped dst := put_u8_len dst (dp + i) b
    have hrec := ih dst1 (i + 1) (rem - 1) (by omega) (by omega) (by rw [hlen1]; omega)
                   (by omega) (by omega) (by omega)
    refine ⟨by rw [hrec.1, hlen1], ?_, ?_⟩
    · intro k hk0 hk1
      by_cases hk : k = 0
      · subst hk
        simp only [Int.add_zero]
        rw [hrec.2.2 (dp + i) hdp0 (Or.inl (by omega))]
        rw [put_u8_ref_same dst (dp + i) b hdp0 (by omega) hb_bnd.1 hb_bnd.2, hb_eq]
      · have hstep := hrec.2.1 (k - 1) (by omega) (by omega)
        have heq1 : dp + (i + 1) + (k - 1) = dp + i + k := by omega
        have heq2 : sp + (i + 1) + (k - 1) = sp + i + k := by omega
        rw [heq1, heq2] at hstep; exact hstep
    · intro j hj0 hor
      rw [hrec.2.2 j hj0 (by omega)]
      exact put_u8_ref_ne dst (dp + i) j b hj0 (by omega)

/-- Theorem 21: **Universal encoder canary & exact byte-for-byte payload identity theorem** for
    `rtp-encode-into` at **arbitrary `pay_off` and arbitrary `wp`**:
    1. On invalid args or insufficient `dst` (`-12`), `dst` is returned completely untouched.
    2. On valid args, `len(out) = len(dst)`, all prefix (`0 <= j < wp`) and suffix
       (`wp + 12 + pay_len <= j`) canaries in `dst` are untouched, the 12-byte RTP v2 header at
       `wp..wp+11` encodes `(V=2, marker, pt, seq, ts, ssrc)` exactly, and every payload byte
       `out[wp + 12 + k]` equals `payload[pay_off + k]` for `0 <= k < pay_len`! -/
theorem rtp_encode_into_canary_and_payload_identity_universal
    (marker pt seq ts ssrc : Int) (payload : List Int) (pay_off pay_len : Int)
    (dst : List Int) (wp : Int) :
    ((pay_len < 0 ∨
      rtp_rtcp_checked_rtp_encode_check_typed marker pt seq ts ssrc payload pay_off pay_len
        (aU8VecLenTyped dst) wp < 12) →
      rtp_rtcp_checked_rtp_encode_into_typed marker pt seq ts ssrc payload pay_off pay_len dst wp = dst) ∧
    (0 ≤ marker → marker ≤ 1 → 0 ≤ pt → pt ≤ 127 → pt ≠ 72 → pt ≠ 73 → 0 ≤ seq → seq ≤ 65535 →
     0 ≤ ts → ts ≤ 4294967295 → 0 ≤ ssrc → ssrc ≤ 4294967295 →
     0 ≤ pay_len → pay_len ≤ rtp_rtcp_checked_max_fixnum_typed - 12 →
     0 ≤ wp → wp + 12 + pay_len ≤ aU8VecLenTyped dst →
     0 ≤ pay_off → pay_off + pay_len ≤ aU8VecLenTyped payload →
     let out := rtp_rtcp_checked_rtp_encode_into_typed marker pt seq ts ssrc payload pay_off pay_len dst wp
     aU8VecLenTyped out = aU8VecLenTyped dst ∧
     (∀ j : Int, 0 ≤ j → j < wp → aU8VecRefTyped out j = aU8VecRefTyped dst j) ∧
     (∀ j : Int, wp + 12 + pay_len ≤ j → aU8VecRefTyped out j = aU8VecRefTyped dst j) ∧
     aU8VecRefTyped out wp = 128 ∧
     aU8VecRefTyped out (wp + 1) = marker * 128 + pt ∧
     rtp_rtcp_checked_get_be16_typed out (wp + 2) = seq ∧
     rtp_rtcp_checked_get_be32_typed out (wp + 4) = ts ∧
     rtp_rtcp_checked_get_be32_typed out (wp + 8) = ssrc ∧
     (∀ k : Int, 0 ≤ k → k < pay_len →
       aU8VecRefTyped out (wp + 12 + k) = aU8VecRefTyped payload (pay_off + k))) := by
  refine ⟨?_, ?_⟩
  · intro hor
    unfold rtp_rtcp_checked_rtp_encode_into_typed
    rcases hor with hlt | hchk
    · simp only [hlt, ↓reduceDIte]
    · by_cases hneg : pay_len < 0
      · simp only [hneg, ↓reduceDIte]
      · simp only [hneg, show decide (rtp_rtcp_checked_rtp_encode_check_typed marker pt seq ts ssrc payload
          pay_off pay_len (aU8VecLenTyped dst) wp < 12) = true by
          simp only [decide_eq_true_eq]; exact hchk, ↓reduceDIte]
  · intro hm0 hm1 hpt0 hpt1 hpt72 hpt73 hsq0 hsq1 hts0 hts1 hss0 hss1 hpl0 hpl1 hw0 hcap hpo0 hpo1
    have hd_nn := u8Len_nonneg dst
    have hp_nn := u8Len_nonneg payload
    have hsp : rtp_rtcp_checked_check_span_typed (aU8VecLenTyped payload) pay_off pay_len = true := by
      unfold rtp_rtcp_checked_check_span_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hchk : rtp_rtcp_checked_rtp_encode_check_typed marker pt seq ts ssrc payload pay_off pay_len
        (aU8VecLenTyped dst) wp = 12 + pay_len := by
      unfold rtp_rtcp_checked_rtp_encode_check_typed
      simp only [show ¬ (marker < 0) by omega, show ¬ (marker > 1) by omega,
                 show ¬ (pt < 0) by omega, show ¬ (pt > 127) by omega,
                 hpt72, hpt73,
                 show ¬ (seq < 0) by omega, show ¬ (seq > 65535) by omega,
                 show ¬ (ts < 0) by omega, show ¬ (ts > 4294967295) by omega,
                 show ¬ (ssrc < 0) by omega, show ¬ (ssrc > 4294967295) by omega,
                 show ¬ (pay_len < 0) by omega, show ¬ (pay_len > rtp_rtcp_checked_max_fixnum_typed - 12) by omega,
                 show ¬ (aU8VecLenTyped dst < 0) by omega, show ¬ (wp < 0) by omega,
                 show decide (wp > aU8VecLenTyped dst) = false by simp only [decide_eq_false_iff_not]; omega,
                 hsp, Bool.not_true, Bool.false_eq_true,
                 show ¬ (aU8VecLenTyped dst - wp < 12 + pay_len) by omega, ↓reduceDIte]
    dsimp only; unfold rtp_rtcp_checked_rtp_encode_into_typed
    simp only [show ¬ (pay_len < 0) by omega, hchk,
               show decide (12 + pay_len < 12) = false by simp only [decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, ↓reduceDIte]
    let d0 := rtp_rtcp_checked_put_u8_typed dst wp 128
    let d1 := rtp_rtcp_checked_put_u8_typed d0 (wp + 1) (marker * 128 + pt)
    let d2 := rtp_rtcp_checked_put_be16_typed d1 (wp + 2) seq
    let d3 := rtp_rtcp_checked_put_be32_typed d2 (wp + 4) ts
    let d4 := rtp_rtcp_checked_put_be32_typed d3 (wp + 8) ssrc
    have hd0_len : aU8VecLenTyped d0 = aU8VecLenTyped dst := put_u8_len _ _ _
    have hd1_len : aU8VecLenTyped d1 = aU8VecLenTyped dst := by rw [put_u8_len, hd0_len]
    have hd2_len : aU8VecLenTyped d2 = aU8VecLenTyped dst := by rw [put_be16_len, hd1_len]
    have hd3_len : aU8VecLenTyped d3 = aU8VecLenTyped dst := by rw [put_be32_len, hd2_len]
    have hd4_len : aU8VecLenTyped d4 = aU8VecLenTyped dst := by rw [put_be32_len, hd3_len]
    have hcp := rtp_copy_span_loop_universal d4 payload (wp + 12) pay_off 0 pay_len hpl0
                  (by omega) (by rw [hd4_len]; omega) (by omega) (by omega)
    have hout_len : aU8VecLenTyped (rtp_rtcp_checked_copy_span_loop_typed d4 (wp + 12) payload pay_off 0 pay_len) =
        aU8VecLenTyped dst := by rw [hcp.1, hd4_len]
    have hpres_hdr : ∀ j : Int, 0 ≤ j → j < wp + 12 →
        aU8VecRefTyped (rtp_rtcp_checked_copy_span_loop_typed d4 (wp + 12) payload pay_off 0 pay_len) j =
          aU8VecRefTyped d4 j :=
      fun j hj0 hj1 => hcp.2.2 j hj0 (Or.inl (by omega))
    have hcan : ∀ j : Int, 0 ≤ j → (j < wp ∨ wp + 12 ≤ j) → aU8VecRefTyped d4 j = aU8VecRefTyped dst j := by
      intro j hj0 hor
      rw [put_be32_ref_ne d3 (wp + 8) j ssrc hj0 (by omega) (by omega) (by omega) (by omega),
          put_be32_ref_ne d2 (wp + 4) j ts hj0 (by omega) (by omega) (by omega) (by omega),
          put_be16_ref_ne d1 (wp + 2) j seq hj0 (by omega) (by omega),
          put_u8_ref_ne d0 (wp + 1) j _ hj0 (by omega),
          put_u8_ref_ne dst wp j 128 hj0 (by omega)]
    have hb2 := put_be16_bytes d1 (wp + 2) seq (by omega) (by rw [hd1_len]; omega) hsq0 hsq1
    have hb4 := put_be32_bytes d2 (wp + 4) ts (by omega) (by rw [hd2_len]; omega) hts0 hts1
    have hb8 := put_be32_bytes d3 (wp + 8) ssrc (by omega) (by rw [hd3_len]; omega) hss0 hss1
    refine ⟨hout_len, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    · intro j hj0 hj1
      rw [hpres_hdr j hj0 (by omega), hcan j hj0 (Or.inl hj1)]
    · intro j hj
      rw [hcp.2.2 j (by omega) (Or.inr (by omega)), hcan j (by omega) (Or.inr (by omega))]
    · rw [hpres_hdr wp hw0 (by omega),
          put_be32_ref_ne d3 (wp + 8) wp ssrc hw0 (by omega) (by omega) (by omega) (by omega),
          put_be32_ref_ne d2 (wp + 4) wp ts hw0 (by omega) (by omega) (by omega) (by omega),
          put_be16_ref_ne d1 (wp + 2) wp seq hw0 (by omega) (by omega),
          put_u8_ref_ne d0 (wp + 1) wp _ hw0 (by omega)]
      exact put_u8_ref_same dst wp 128 hw0 (by omega) (by omega) (by omega)
    · rw [hpres_hdr (wp + 1) (by omega) (by omega),
          put_be32_ref_ne d3 (wp + 8) (wp + 1) ssrc (by omega) (by omega) (by omega) (by omega) (by omega),
          put_be32_ref_ne d2 (wp + 4) (wp + 1) ts (by omega) (by omega) (by omega) (by omega) (by omega),
          put_be16_ref_ne d1 (wp + 2) (wp + 1) seq (by omega) (by omega) (by omega)]
      exact put_u8_ref_same d0 (wp + 1) (marker * 128 + pt) (by omega) (by rw [hd0_len]; omega) (by omega) (by omega)
    · unfold rtp_rtcp_checked_get_be16_typed
      rw [get_u8_in_bounds _ (wp + 2) (by omega) (by rw [hout_len]; omega),
          get_u8_in_bounds _ (wp + 2 + 1) (by omega) (by rw [hout_len]; omega),
          hpres_hdr (wp + 2) (by omega) (by omega),
          hpres_hdr (wp + 2 + 1) (by omega) (by omega),
          put_be32_ref_ne d3 (wp + 8) (wp + 2) ssrc (by omega) (by omega) (by omega) (by omega) (by omega),
          put_be32_ref_ne d2 (wp + 4) (wp + 2) ts (by omega) (by omega) (by omega) (by omega) (by omega),
          put_be32_ref_ne d3 (wp + 8) (wp + 2 + 1) ssrc (by omega) (by omega) (by omega) (by omega) (by omega),
          put_be32_ref_ne d2 (wp + 4) (wp + 2 + 1) ts (by omega) (by omega) (by omega) (by omega) (by omega),
          hb2.1, hb2.2]
      omega
    · unfold rtp_rtcp_checked_get_be32_typed
      rw [get_u8_in_bounds _ (wp + 4) (by omega) (by rw [hout_len]; omega),
          get_u8_in_bounds _ (wp + 4 + 1) (by omega) (by rw [hout_len]; omega),
          get_u8_in_bounds _ (wp + 4 + 2) (by omega) (by rw [hout_len]; omega),
          get_u8_in_bounds _ (wp + 4 + 3) (by omega) (by rw [hout_len]; omega),
          hpres_hdr (wp + 4) (by omega) (by omega),
          hpres_hdr (wp + 4 + 1) (by omega) (by omega),
          hpres_hdr (wp + 4 + 2) (by omega) (by omega),
          hpres_hdr (wp + 4 + 3) (by omega) (by omega),
          put_be32_ref_ne d3 (wp + 8) (wp + 4) ssrc (by omega) (by omega) (by omega) (by omega) (by omega),
          put_be32_ref_ne d3 (wp + 8) (wp + 4 + 1) ssrc (by omega) (by omega) (by omega) (by omega) (by omega),
          put_be32_ref_ne d3 (wp + 8) (wp + 4 + 2) ssrc (by omega) (by omega) (by omega) (by omega) (by omega),
          put_be32_ref_ne d3 (wp + 8) (wp + 4 + 3) ssrc (by omega) (by omega) (by omega) (by omega) (by omega),
          hb4.1, hb4.2.1, hb4.2.2.1, hb4.2.2.2]
      omega
    · unfold rtp_rtcp_checked_get_be32_typed
      rw [get_u8_in_bounds _ (wp + 8) (by omega) (by rw [hout_len]; omega),
          get_u8_in_bounds _ (wp + 8 + 1) (by omega) (by rw [hout_len]; omega),
          get_u8_in_bounds _ (wp + 8 + 2) (by omega) (by rw [hout_len]; omega),
          get_u8_in_bounds _ (wp + 8 + 3) (by omega) (by rw [hout_len]; omega),
          hpres_hdr (wp + 8) (by omega) (by omega),
          hpres_hdr (wp + 8 + 1) (by omega) (by omega),
          hpres_hdr (wp + 8 + 2) (by omega) (by omega),
          hpres_hdr (wp + 8 + 3) (by omega) (by omega),
          hb8.1, hb8.2.1, hb8.2.2.1, hb8.2.2.2]
      omega
    · intro k hk0 hk1
      have hstep := hcp.2.1 k hk0 hk1
      simp only [Int.add_zero] at hstep
      exact hstep

/-- Theorem 22: Universal `rtp-encode` wrapper: returns `[]` on invalid size (`> 268435456` or
    `< 0`) or failed `rtp-encode-check`, otherwise delegates to `rtp-encode-into` on a zeroed
    `12 + pay_len` buffer at `wp = 0`. -/
theorem rtp_encode_wrapper_universal
    (marker pt seq ts ssrc : Int) (payload : List Int) (pay_off pay_len : Int) :
    ((pay_len < 0 ∨ 12 + pay_len > 268435456) →
      rtp_rtcp_checked_rtp_encode_typed marker pt seq ts ssrc payload pay_off pay_len = []) ∧
    (0 ≤ pay_len → 12 + pay_len ≤ 268435456 →
      rtp_rtcp_checked_rtp_encode_check_typed marker pt seq ts ssrc payload pay_off pay_len (12 + pay_len) 0 < 12 →
      rtp_rtcp_checked_rtp_encode_typed marker pt seq ts ssrc payload pay_off pay_len = []) ∧
    (0 ≤ pay_len → 12 + pay_len ≤ 268435456 →
      rtp_rtcp_checked_rtp_encode_check_typed marker pt seq ts ssrc payload pay_off pay_len (12 + pay_len) 0 ≥ 12 →
      rtp_rtcp_checked_rtp_encode_typed marker pt seq ts ssrc payload pay_off pay_len =
        rtp_rtcp_checked_rtp_encode_into_typed marker pt seq ts ssrc payload pay_off pay_len
          (aU8VecMakeTyped (12 + pay_len) 0) 0) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hor
    unfold rtp_rtcp_checked_rtp_encode_typed rtp_rtcp_checked_rtp_encode_size_typed
    rcases hor with hneg | hbig
    · simp only [hneg, ↓reduceDIte]
      have hf : ((decide ((-12 : Int) ≥ 12)) && (decide ((-12 : Int) ≤ 268435456))) = false := by decide
      simp only [hf, Bool.false_eq_true, ↓reduceDIte]; rfl
    · by_cases hlt : pay_len < 0
      · simp only [hlt, ↓reduceDIte]
        have hf : ((decide ((-12 : Int) ≥ 12)) && (decide ((-12 : Int) ≤ 268435456))) = false := by decide
        simp only [hf, Bool.false_eq_true, ↓reduceDIte]; rfl
      · by_cases hmax : pay_len > rtp_rtcp_checked_max_fixnum_typed - 12
        · simp only [hlt, hmax, decide_true, ↓reduceDIte]
          have hf : ((decide ((-12 : Int) ≥ 12)) && (decide ((-12 : Int) ≤ 268435456))) = false := by decide
          simp only [hf, Bool.false_eq_true, ↓reduceDIte]; rfl
        · simp only [hlt, show decide (pay_len > rtp_rtcp_checked_max_fixnum_typed - 12) = false by
                       simp only [decide_eq_false_iff_not]; exact hmax,
                     Bool.false_eq_true, ↓reduceDIte,
                     show ((decide (12 + pay_len ≥ 12)) && (decide (12 + pay_len ≤ 268435456))) = false by
                       simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; right; omega]
          rfl
  all_goals
    intro hpl0 hpl1 hchk
    unfold rtp_rtcp_checked_rtp_encode_typed rtp_rtcp_checked_rtp_encode_size_typed
    simp only [show ¬ (pay_len < 0) by omega,
               show decide (pay_len > rtp_rtcp_checked_max_fixnum_typed - 12) = false by
                 unfold rtp_rtcp_checked_max_fixnum_typed
                 simp only [decide_eq_false_iff_not]; omega,
               Bool.false_eq_true,
               show ((decide (12 + pay_len ≥ 12)) && (decide (12 + pay_len ≤ 268435456))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               ↓reduceDIte]
  · rw [dite_eq_right (Int.not_le.mpr hchk)]; rfl
  · rw [dite_eq_left hchk]

private theorem fxAnd_127_marker (marker pt : Int) (hm0 : 0 ≤ marker) (hm1 : marker ≤ 1)
    (hpt0 : 0 ≤ pt) (hpt1 : pt ≤ 127) :
    aFxAndInt (marker * 128 + pt) 127 = pt := by
  unfold aFxAndInt
  have hmodx : Int.emod (marker * 128 + pt) aFxModVal = marker * 128 + pt :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  have hmod127 : Int.emod 127 aFxModVal = 127 := by unfold aFxModVal; decide
  rw [hmodx, hmod127]
  have h127 : (127 : Int).toNat = 2 ^ 7 - 1 := by decide
  rw [h127, Nat.and_two_pow_sub_one_eq_mod, Int.ofNat_eq_natCast]
  have hlt : (((marker * 128 + pt).toNat % 2 ^ 7 : Nat) : Int) < aFxHalf := by unfold aFxHalf; omega
  rw [fxWrap_small _ (Int.natCast_nonneg _) hlt]
  omega

/-- Theorem 23: Universal encoder-to-validator round-trip for `rtp-encode-into`:
    for all valid `(marker, pt, seq, ts, ssrc, payload, pay_off, pay_len, dst, wp)`,
    (a) `rtp-validate-into` on `out[wp .. wp + 12 + pay_len)` accepts with exact metadata
        `meta_write mt 1 pt seq ts ssrc 12 (wp + 12) pay_len 0 0` under any valid `flags`
        satisfying non-mux policy (`flag_set? flags 1 = false ∨ pt < 64 ∨ pt > 95`), and
    (b) `rtp-rtcp-validate-into` (RFC 5761 auto-demux) accepts with the same exact metadata
        whenever `pt < 64 ∨ pt > 95`. -/
theorem rtp_encode_roundtrip_validate_universal
    (marker pt seq ts ssrc : Int) (payload dst mt : List Int)
    (pay_off pay_len wp flags meb mee mrp mp : Int)
    (hm0 : 0 ≤ marker) (hm1 : marker ≤ 1)
    (hpt0 : 0 ≤ pt) (hpt1 : pt ≤ 127) (hpt72 : pt ≠ 72) (hpt73 : pt ≠ 73)
    (hsq0 : 0 ≤ seq) (hsq1 : seq ≤ 65535)
    (hts0 : 0 ≤ ts) (hts1 : ts ≤ 4294967295)
    (hss0 : 0 ≤ ssrc) (hss1 : ssrc ≤ 4294967295)
    (hpl0 : 0 ≤ pay_len) (hpl1 : pay_len ≤ rtp_rtcp_checked_max_fixnum_typed - 12)
    (hw0 : 0 ≤ wp) (hcap : wp + 12 + pay_len ≤ aU8VecLenTyped dst)
    (hpo0 : 0 ≤ pay_off) (hpo1 : pay_off + pay_len ≤ aU8VecLenTyped payload)
    (hfl0 : 0 ≤ flags) (hfl1 : flags ≤ 31)
    (hmeb0 : 0 ≤ meb) (hmeb1 : meb ≤ rtp_rtcp_checked_max_fixnum_typed)
    (hmee0 : 0 ≤ mee) (hmee1 : mee ≤ rtp_rtcp_checked_max_fixnum_typed)
    (hmp0 : pay_len ≤ mp) (hmp1 : mp ≤ rtp_rtcp_checked_max_fixnum_typed)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    let out := rtp_rtcp_checked_rtp_encode_into_typed marker pt seq ts ssrc payload pay_off pay_len dst wp
    ((rtp_rtcp_checked_flag_set_p_typed flags 1 = false ∨ pt < 64 ∨ pt > 95) →
      rtp_rtcp_checked_rtp_validate_into_typed out wp (12 + pay_len) flags meb mee mp mt =
        rtp_rtcp_checked_meta_write_typed mt 1 pt seq ts ssrc 12 (wp + 12) pay_len 0 0) ∧
    (1 ≤ mrp → mrp ≤ rtp_rtcp_checked_max_fixnum_typed → (pt < 64 ∨ pt > 95) →
      rtp_rtcp_checked_rtp_rtcp_validate_into_typed out wp (12 + pay_len) flags meb mee mrp mp mt =
        rtp_rtcp_checked_meta_write_typed mt 1 pt seq ts ssrc 12 (wp + 12) pay_len 0 0) := by
  dsimp only
  have henc := (rtp_encode_into_canary_and_payload_identity_universal
                  marker pt seq ts ssrc payload pay_off pay_len dst wp).2
                 hm0 hm1 hpt0 hpt1 hpt72 hpt73 hsq0 hsq1 hts0 hts1 hss0 hss1 hpl0 hpl1 hw0 hcap hpo0 hpo1
  dsimp only at henc
  let out := rtp_rtcp_checked_rtp_encode_into_typed marker pt seq ts ssrc payload pay_off pay_len dst wp
  have hout_len : aU8VecLenTyped out = aU8VecLenTyped dst := henc.1
  have hb0 : rtp_rtcp_checked_get_u8_typed out wp = 128 := by
    rw [get_u8_in_bounds out wp hw0 (by rw [hout_len]; omega)]; exact henc.2.2.2.1
  have hb1 : rtp_rtcp_checked_get_u8_typed out (wp + 1) = marker * 128 + pt := by
    rw [get_u8_in_bounds out (wp + 1) (by omega) (by rw [hout_len]; omega)]; exact henc.2.2.2.2.1
  have hseq : rtp_rtcp_checked_get_be16_typed out (wp + 2) = seq := henc.2.2.2.2.2.1
  have hts : rtp_rtcp_checked_get_be32_typed out (wp + 4) = ts := henc.2.2.2.2.2.2.1
  have hssrc : rtp_rtcp_checked_get_be32_typed out (wp + 8) = ssrc := henc.2.2.2.2.2.2.2.1
  have hpt_dec : aFxAndInt (marker * 128 + pt) 127 = pt := fxAnd_127_marker marker pt hm0 hm1 hpt0 hpt1
  have hsp : rtp_rtcp_checked_check_span_typed (aU8VecLenTyped out) wp (12 + pay_len) = true := by
    unfold rtp_rtcp_checked_check_span_typed
    have hd_nn := u8Len_nonneg dst
    rw [hout_len]; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have hfl_v : rtp_rtcp_checked_rtp_flags_valid_p_typed flags = true := by
    unfold rtp_rtcp_checked_rtp_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have hbody : ∀ fl : Int,
      (rtp_rtcp_checked_flag_set_p_typed fl 1 = false ∨ pt < 64 ∨ pt > 95) →
      rtp_rtcp_checked_validate_rtp_body_typed out wp (12 + pay_len) fl meb mee mp mt =
        rtp_rtcp_checked_meta_write_typed mt 1 pt seq ts ssrc 12 (wp + 12) pay_len 0 0 := by
    intro fl hnomux
    have hmux_f : (((rtp_rtcp_checked_flag_set_p_typed fl 1) && (decide (pt ≥ 64))) && (decide (pt ≤ 95))) = false := by
      rcases hnomux with hf | hlt | hgt
      · simp only [hf, Bool.false_and]
      · simp only [show decide (pt ≥ 64) = false by simp only [decide_eq_false_iff_not]; omega,
                   Bool.and_false, Bool.false_and]
      · simp only [show decide (pt ≤ 95) = false by simp only [decide_eq_false_iff_not]; omega,
                   Bool.and_false]
    have hres_f : ((decide (pt = 72)) || (decide (pt = 73))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; exact ⟨hpt72, hpt73⟩
    unfold rtp_rtcp_checked_validate_rtp_body_typed
    simp only [show ¬ (12 + pay_len < 12) by omega, hb0, hb1, hpt_dec, hseq, hts, hssrc,
               show aFxShrInt 128 6 = 2 by decide,
               show aFxAndInt (aFxShrInt 128 5) 1 = 0 by decide,
               show aFxAndInt (aFxShrInt 128 4) 1 = 0 by decide,
               show aFxAndInt 128 15 = 0 by decide,
               decide_true, Bool.not_true, Bool.false_eq_true, hmux_f, hres_f,
               show (0 : Int) * 4 = 0 by omega, show (12 : Int) + 0 = 12 by omega,
               show ¬ ((12 : Int) > 12 + pay_len) by omega,
               show ¬ ((0 : Int) = 1) by omega, ↓reduceDIte]
    unfold rtp_rtcp_checked_finish_rtp_typed
    simp only [show wp + (12 + pay_len) - (wp + 12) = pay_len by omega,
               show wp + 12 - wp = 12 by omega,
               show ¬ ((0 : Int) = 1) by omega,
               show ¬ (pay_len > mp) by omega, ↓reduceDIte]
  refine ⟨?_, ?_⟩
  · intro hnomux
    change rtp_rtcp_checked_rtp_validate_into_typed out wp (12 + pay_len) flags meb mee mp mt = _
    unfold rtp_rtcp_checked_rtp_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hsp, hfl_v, Bool.not_true, Bool.false_eq_true,
               show ¬ (meb < 0) by omega, show ¬ (meb > rtp_rtcp_checked_max_fixnum_typed) by omega,
               show ¬ (mee < 0) by omega, show ¬ (mee > rtp_rtcp_checked_max_fixnum_typed) by omega,
               show ¬ (mp < 0) by omega,
               show decide (mp > rtp_rtcp_checked_max_fixnum_typed) = false by
                 simp only [decide_eq_false_iff_not]; omega,
               Bool.false_or, ↓reduceDIte]
    exact hbody flags hnomux
  · intro hmrp0 hmrp1 hpt_out
    have hnot_rtcp : ((decide (marker * 128 + pt ≥ 192)) && (decide (marker * 128 + pt ≤ 223))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    change rtp_rtcp_checked_rtp_rtcp_validate_into_typed out wp (12 + pay_len) flags meb mee mrp mp mt = _
    unfold rtp_rtcp_checked_rtp_rtcp_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hsp, hfl_v, Bool.not_true, Bool.false_eq_true,
               show ¬ (meb < 0) by omega, show ¬ (meb > rtp_rtcp_checked_max_fixnum_typed) by omega,
               show ¬ (mee < 0) by omega, show ¬ (mee > rtp_rtcp_checked_max_fixnum_typed) by omega,
               show ¬ (mrp < 1) by omega, show ¬ (mrp > rtp_rtcp_checked_max_fixnum_typed) by omega,
               show ¬ (mp < 0) by omega,
               show decide (mp > rtp_rtcp_checked_max_fixnum_typed) = false by
                 simp only [decide_eq_false_iff_not]; omega,
               Bool.false_or, show ¬ (12 + pay_len < 4) by omega,
               hb0, hb1, show aFxShrInt 128 6 = 2 by decide, decide_true, hnot_rtcp, ↓reduceDIte]
    exact hbody (aFxOrInt flags rtp_rtcp_checked_rtp_flag_rfc5761_mux_typed) (Or.inr hpt_out)

/-! ## Section 6: Concrete End-to-End Witness Theorems (Zero WHNF Explosion) -/

-- Witness 1: Valid RTP v2 packet (36 bytes):
--   0..11:  12-byte RTP v2 fixed header: V=2, P=1, X=1, CC=1 -> b0 = 0xB1 = 177;
--           M=1, PT=96 -> b1 = 0xE0 = 224; seq = 0x0102 = 258;
--           ts = 0x00001234 = 4660; ssrc = 0x11223344 = 287454020
--   12..15: 1 CSRC = [0xAA, 0xBB, 0xCC, 0xDD]
--   16..19: Ext header: profile = 0xBEDE (190, 222), len_words = 2 (0, 2 -> 8 bytes)
--   20..27: RFC 8285 one-byte ext body (8 bytes):
--           elem 1: id=1, len=2 (L=1 -> byte 0x11=17), data [0x0A, 0x0B]  (3 bytes: 20..22)
--           elem 2: id=2, len=1 (L=0 -> byte 0x20=32), data [0x0C]        (2 bytes: 23..24)
--           pad:    [0, 0, 0]                                             (3 bytes: 25..27)
--   28..31: 4-byte payload = [0xDE, 0xAD, 0xBE, 0xEF]
--   32..35: 4-byte zero padding = [0, 0, 0, 4]
private theorem witnessRtpBuf_exists :
    ∃ b : List Int, b =
      [177, 224, 1, 2, 0, 0, 18, 52, 17, 34, 51, 68,
       170, 187, 204, 221,
       190, 222, 0, 2,
       17, 10, 11, 32, 12, 0, 0, 0,
       222, 173, 190, 239,
       0, 0, 0, 4] :=
  ⟨_, rfl⟩

private noncomputable def witnessRtpBuf : List Int := Classical.choose witnessRtpBuf_exists
private theorem witnessRtpBuf_eq : witnessRtpBuf =
    [177, 224, 1, 2, 0, 0, 18, 52, 17, 34, 51, 68,
     170, 187, 204, 221,
     190, 222, 0, 2,
     17, 10, 11, 32, 12, 0, 0, 0,
     222, 173, 190, 239,
     0, 0, 0, 4] := Classical.choose_spec witnessRtpBuf_exists

/-- Theorem 24 (Witness 1): Valid RTP v2 packet with CSRC + RFC 8285 `0xBEDE` header extension
    (2 elements) + 4-byte zero padding validated end-to-end under `flags = 9` (`RFC5761-MUX +
    FORBID-NONZERO-PAD`), producing `rc = 1 >= 0` (`rtp-rtcp-valid? = true`) and exact 10-slot
    metadata `[1, 96, 258, 4660, 287454020, 28, 28, 4, 2, 4]`. -/
theorem witness_valid_rtp_csrc_ext_pad_end_to_end :
    let res1 := rtp_rtcp_checked_rtp_validate_into_typed
                  witnessRtpBuf 0 36 9 64 8 1024 rtp_rtcp_checked_rtp_meta_new_typed
    let res2 := rtp_rtcp_checked_rtp_rtcp_validate_into_typed
                  witnessRtpBuf 0 36 9 64 8 8 1024 rtp_rtcp_checked_rtp_meta_new_typed
    res1 = res2 ∧
    rtp_rtcp_checked_rtp_meta_rc_typed res2 = 1 ∧
    rtp_rtcp_checked_rtp_rtcp_valid_p_typed witnessRtpBuf 0 36 9 64 8 8 1024 = true ∧
    res2 = [1, 96, 258, 4660, 287454020, 28, 28, 4, 2, 4] := by
  dsimp only
  have hext : rtp_rtcp_checked_scan_ext_one_byte_typed witnessRtpBuf 20 28 8 0 8 (by omega) = 2 := by
    have hb20 : rtp_rtcp_checked_get_u8_typed witnessRtpBuf 20 = 17 := by rw [witnessRtpBuf_eq]; decide
    have hb23 : rtp_rtcp_checked_get_u8_typed witnessRtpBuf 23 = 32 := by rw [witnessRtpBuf_eq]; decide
    have hb25 : rtp_rtcp_checked_get_u8_typed witnessRtpBuf 25 = 0 := by rw [witnessRtpBuf_eq]; decide
    have hb26 : rtp_rtcp_checked_get_u8_typed witnessRtpBuf 26 = 0 := by rw [witnessRtpBuf_eq]; decide
    have hb27 : rtp_rtcp_checked_get_u8_typed witnessRtpBuf 27 = 0 := by rw [witnessRtpBuf_eq]; decide
    rw [rtp_rtcp_checked_scan_ext_one_byte_typed]
    simp only [hb20, show ¬ ((20 : Int) ≥ 28) by omega, show ¬ ((8 : Int) ≤ 0) by omega,
               show (17 : Int) ≠ 0 by omega, show aFxShrInt 17 4 ≠ 15 by decide,
               show aFxShrInt 17 4 ≠ 0 by decide,
               show ¬ ((0 : Int) ≥ 8) by omega, show ¬ (1 + (aFxAndInt 17 15 + 1) > 28 - 20) by decide,
               show (20 : Int) + 1 + (aFxAndInt 17 15 + 1) = 23 by decide,
               show (0 : Int) + 1 = 1 by omega, show (8 : Int) - 1 = 7 by omega, ↓reduceDIte]
    rw [rtp_rtcp_checked_scan_ext_one_byte_typed]
    simp only [hb23, show ¬ ((23 : Int) ≥ 28) by omega, show ¬ ((7 : Int) ≤ 0) by omega,
               show (32 : Int) ≠ 0 by omega, show aFxShrInt 32 4 ≠ 15 by decide,
               show aFxShrInt 32 4 ≠ 0 by decide,
               show ¬ ((1 : Int) ≥ 8) by omega, show ¬ (1 + (aFxAndInt 32 15 + 1) > 28 - 23) by decide,
               show (23 : Int) + 1 + (aFxAndInt 32 15 + 1) = 25 by decide,
               show (1 : Int) + 1 = 2 by omega, show (7 : Int) - 1 = 6 by omega, ↓reduceDIte]
    rw [rtp_rtcp_checked_scan_ext_one_byte_typed]
    simp only [hb25, show ¬ ((25 : Int) ≥ 28) by omega, show ¬ ((6 : Int) ≤ 0) by omega,
               show (25 : Int) + 1 = 26 by omega, show (6 : Int) - 1 = 5 by omega, ↓reduceDIte]
    rw [rtp_rtcp_checked_scan_ext_one_byte_typed]
    simp only [hb26, show ¬ ((26 : Int) ≥ 28) by omega, show ¬ ((5 : Int) ≤ 0) by omega,
               show (26 : Int) + 1 = 27 by omega, show (5 : Int) - 1 = 4 by omega, ↓reduceDIte]
    rw [rtp_rtcp_checked_scan_ext_one_byte_typed]
    simp only [hb27, show ¬ ((27 : Int) ≥ 28) by omega, show ¬ ((4 : Int) ≤ 0) by omega,
               show (27 : Int) + 1 = 28 by omega, show (4 : Int) - 1 = 3 by omega, ↓reduceDIte]
    rw [rtp_rtcp_checked_scan_ext_one_byte_typed]
    simp only [show (28 : Int) ≥ 28 by omega, ↓reduceDIte]
  have hzero : rtp_rtcp_checked_zero_bytes_ok_p_typed witnessRtpBuf 32 3 = true := by
    rw [rtp_zero_bytes_ok_universal, witnessRtpBuf_eq]
    intro k hk0 hk1
    have hc : k = 0 ∨ k = 1 ∨ k = 2 := by omega
    rcases hc with rfl | rfl | rfl <;> decide
  have hbody : rtp_rtcp_checked_validate_rtp_body_typed
      witnessRtpBuf 0 36 9 64 8 1024 rtp_rtcp_checked_rtp_meta_new_typed =
      [1, 96, 258, 4660, 287454020, 28, 28, 4, 2, 4] := by
    unfold rtp_rtcp_checked_validate_rtp_body_typed rtp_rtcp_checked_check_rtp_ext_elems_typed
           rtp_rtcp_checked_finish_rtp_typed
    have hb0 : rtp_rtcp_checked_get_u8_typed witnessRtpBuf 0 = 177 := by rw [witnessRtpBuf_eq]; decide
    have hb1 : rtp_rtcp_checked_get_u8_typed witnessRtpBuf (0 + 1) = 224 := by rw [witnessRtpBuf_eq]; decide
    have hseq : rtp_rtcp_checked_get_be16_typed witnessRtpBuf (0 + 2) = 258 := by rw [witnessRtpBuf_eq]; decide
    have hts : rtp_rtcp_checked_get_be32_typed witnessRtpBuf (0 + 4) = 4660 := by rw [witnessRtpBuf_eq]; decide
    have hssrc : rtp_rtcp_checked_get_be32_typed witnessRtpBuf (0 + 8) = 287454020 := by rw [witnessRtpBuf_eq]; decide
    have hprof : rtp_rtcp_checked_get_be16_typed witnessRtpBuf 16 = 48862 := by rw [witnessRtpBuf_eq]; decide
    have helen : rtp_rtcp_checked_get_be16_typed witnessRtpBuf 18 = 2 := by rw [witnessRtpBuf_eq]; decide
    have hp4 : rtp_rtcp_checked_get_u8_typed witnessRtpBuf 35 = 4 := by rw [witnessRtpBuf_eq]; decide
    simp only [hb0, hb1, hseq, hts, hssrc,
               show (0 : Int) + (12 + aFxAndInt 177 15 * 4) = 16 by decide,
               show (16 : Int) + 2 = 18 by omega, show (16 : Int) + 4 = 20 by omega,
               show (0 : Int) + 36 = 36 by omega, show (36 : Int) - 1 = 35 by omega,
               hprof, helen, hp4, show (2 : Int) * 4 = 8 by omega, show (20 : Int) + 8 = 28 by omega,
               show (36 : Int) - 4 = 32 by omega, show (4 : Int) - 1 = 3 by omega,
               hext, hzero, show ¬ ((8 : Int) < 0) by omega, ↓reduceDIte]
    decide
  have hres1 : rtp_rtcp_checked_rtp_validate_into_typed
      witnessRtpBuf 0 36 9 64 8 1024 rtp_rtcp_checked_rtp_meta_new_typed =
      [1, 96, 258, 4660, 287454020, 28, 28, 4, 2, 4] := by
    unfold rtp_rtcp_checked_rtp_validate_into_typed
    have hlen : aU8VecLenTyped witnessRtpBuf = 36 := by rw [witnessRtpBuf_eq]; decide
    simp only [hlen]
    rw [show (if _h : aI64VecLenTyped rtp_rtcp_checked_rtp_meta_new_typed < 10 then
                rtp_rtcp_checked_clear_short_meta_typed rtp_rtcp_checked_rtp_meta_new_typed
              else if _h : (if _h : (!rtp_rtcp_checked_check_span_typed 36 0 36) = true then true else
                if _h : (!rtp_rtcp_checked_rtp_flags_valid_p_typed 9) = true then true else
                if _h : (64 : Int) < 0 then true else
                if _h : (64 : Int) > rtp_rtcp_checked_max_fixnum_typed then true else
                if _h : (8 : Int) < 0 then true else
                if _h : (8 : Int) > rtp_rtcp_checked_max_fixnum_typed then true else
                if _h : (1024 : Int) < 0 then true else
                decide ((1024 : Int) > rtp_rtcp_checked_max_fixnum_typed)) = true then
                rtp_rtcp_checked_meta_fail_typed rtp_rtcp_checked_rtp_meta_new_typed (-1)
              else rtp_rtcp_checked_validate_rtp_body_typed witnessRtpBuf 0 36 9 64 8 1024 rtp_rtcp_checked_rtp_meta_new_typed) =
             rtp_rtcp_checked_validate_rtp_body_typed witnessRtpBuf 0 36 9 64 8 1024 rtp_rtcp_checked_rtp_meta_new_typed by
         simp only [show ¬ (aI64VecLenTyped rtp_rtcp_checked_rtp_meta_new_typed < 10) by decide,
                    show (if _h : (!rtp_rtcp_checked_check_span_typed 36 0 36) = true then true else
                      if _h : (!rtp_rtcp_checked_rtp_flags_valid_p_typed 9) = true then true else
                      if _h : (64 : Int) < 0 then true else
                      if _h : (64 : Int) > rtp_rtcp_checked_max_fixnum_typed then true else
                      if _h : (8 : Int) < 0 then true else
                      if _h : (8 : Int) > rtp_rtcp_checked_max_fixnum_typed then true else
                      if _h : (1024 : Int) < 0 then true else
                      decide ((1024 : Int) > rtp_rtcp_checked_max_fixnum_typed)) = false by decide,
                    Bool.false_eq_true, ↓reduceDIte]]
    exact hbody
  have hres2 : rtp_rtcp_checked_rtp_rtcp_validate_into_typed
      witnessRtpBuf 0 36 9 64 8 8 1024 rtp_rtcp_checked_rtp_meta_new_typed =
      [1, 96, 258, 4660, 287454020, 28, 28, 4, 2, 4] := by
    have hdemux := (rtp_rtcp_demux_and_valid_iff_universal witnessRtpBuf rtp_rtcp_checked_rtp_meta_new_typed
      0 36 9 64 8 8 1024 (by decide) (by rw [witnessRtpBuf_eq]; decide) (by decide)
      (by omega) (by unfold rtp_rtcp_checked_max_fixnum_typed; omega)
      (by omega) (by unfold rtp_rtcp_checked_max_fixnum_typed; omega)
      (by omega) (by unfold rtp_rtcp_checked_max_fixnum_typed; omega)
      (by omega) (by unfold rtp_rtcp_checked_max_fixnum_typed; omega)).2.2.2.2.1
      (by omega) (by rw [witnessRtpBuf_eq]; decide) (Or.inr (by rw [witnessRtpBuf_eq]; decide))
    rw [hdemux, show aFxOrInt 9 rtp_rtcp_checked_rtp_flag_rfc5761_mux_typed = 9 by decide, hbody]
  refine ⟨by rw [hres1, hres2], by rw [hres2]; decide, ?_, hres2⟩
  unfold rtp_rtcp_checked_rtp_rtcp_valid_p_typed rtp_rtcp_checked_rtp_rtcp_validate_typed
  rw [hres2]; decide

-- Witness 2: Valid strict 3-packet RTCP compound (52 bytes) under flags = 16 and 24 (STRICT + NONZERO_PAD):
private theorem witnessRtcpBuf_exists :
    ∃ b : List Int, b =
      [128, 200, 0, 6, 1, 2, 3, 4,
       0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
       129, 202, 0, 2, 1, 2, 3, 4, 1, 1, 97, 0,
       161, 203, 0, 2, 1, 2, 3, 4, 0, 0, 0, 4] :=
  ⟨_, rfl⟩

private noncomputable def witnessRtcpBuf : List Int := Classical.choose witnessRtcpBuf_exists
private theorem witnessRtcpBuf_eq : witnessRtcpBuf =
    [128, 200, 0, 6, 1, 2, 3, 4,
     0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
     129, 202, 0, 2, 1, 2, 3, 4, 1, 1, 97, 0,
     161, 203, 0, 2, 1, 2, 3, 4, 0, 0, 0, 4] := Classical.choose_spec witnessRtcpBuf_exists

/-- Theorem 25 (Witness 2): Valid strict 3-packet RTCP compound (`SR + SDES(CNAME) + BYE(P=1)`)
    under `flags = 16` (`STRICT-RTCP-COMPOUND`) and `flags = 24` (`STRICT + FORBID-NONZERO-PAD`),
    validated end-to-end returning `rc = 2 >= 0` (`rtp-rtcp-valid? = true`) and exact 10-slot
    metadata `[2, 200, 3, 1, 16909060, 12, 0, 52, 1, 4]`. -/
theorem witness_valid_strict_rtcp_compound_end_to_end :
    let res1 := rtp_rtcp_checked_rtcp_validate_into_typed
                  witnessRtcpBuf 0 52 16 8 1024 rtp_rtcp_checked_rtp_meta_new_typed
    let res2 := rtp_rtcp_checked_rtp_rtcp_validate_into_typed
                  witnessRtcpBuf 0 52 16 64 8 8 1024 rtp_rtcp_checked_rtp_meta_new_typed
    let res3 := rtp_rtcp_checked_rtp_rtcp_validate_into_typed
                  witnessRtcpBuf 0 52 24 64 8 8 1024 rtp_rtcp_checked_rtp_meta_new_typed
    res1 = res2 ∧
    res2 = res3 ∧
    rtp_rtcp_checked_rtp_meta_rc_typed res2 = 2 ∧
    rtp_rtcp_checked_rtp_rtcp_valid_p_typed witnessRtcpBuf 0 52 16 64 8 8 1024 = true ∧
    res2 = [2, 200, 3, 1, 16909060, 12, 0, 52, 1, 4] := by
  dsimp only
  have hsdes_items : rtp_rtcp_checked_scan_sdes_items_typed witnessRtcpBuf 28 36 40 false 4 (by omega) = 81 := by
    have hb36 : rtp_rtcp_checked_get_u8_typed witnessRtcpBuf 36 = 1 := by rw [witnessRtcpBuf_eq]; decide
    have hb37 : rtp_rtcp_checked_get_u8_typed witnessRtcpBuf 37 = 1 := by rw [witnessRtcpBuf_eq]; decide
    have hb39 : rtp_rtcp_checked_get_u8_typed witnessRtcpBuf 39 = 0 := by rw [witnessRtcpBuf_eq]; decide
    rw [rtp_rtcp_checked_scan_sdes_items_typed]
    simp only [hb36, show ¬ ((36 : Int) ≥ 40) by omega, show ¬ ((4 : Int) ≤ 0) by omega,
               show (1 : Int) ≠ 0 by omega, show ¬ ((40 : Int) - 36 < 2) by omega,
               show (36 : Int) + 1 = 37 by omega, hb37,
               show ¬ ((2 : Int) + 1 > 40 - 36) by omega, show (36 : Int) + 2 + 1 = 39 by omega,
               show (false || ((decide ((1 : Int) = 1)) && (decide ((1 : Int) > 0)))) = true by decide,
               show (4 : Int) - 1 = 3 by omega, ↓reduceDIte]
    rw [rtp_rtcp_checked_scan_sdes_items_typed]
    simp only [hb39, show ¬ ((39 : Int) ≥ 40) by omega, show ¬ ((3 : Int) ≤ 0) by omega,
               show (39 : Int) + 1 = 40 by omega, show Int.fmod ((40 : Int) - 28) 4 = 0 by decide,
               ↓reduceDIte]
    decide
  have hsdes_chunks : rtp_rtcp_checked_scan_sdes_chunks_typed witnessRtcpBuf 28 32 40 1 false 1 (by omega) = 1 := by
    rw [rtp_rtcp_checked_scan_sdes_chunks_typed]
    simp only [show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((40 : Int) - 32 < 4) by omega,
               show (32 : Int) + 4 = 36 by omega, show (40 : Int) - 36 = 4 by omega,
               hsdes_items, show ¬ ((81 : Int) < 0) by omega,
               show Int.fdiv (81 : Int) 2 = 40 by decide,
               show decide (Int.fmod (81 : Int) 2 = 1) = true by decide,
               show (1 : Int) - 1 = 0 by omega, ↓reduceDIte]
    rw [rtp_rtcp_checked_scan_sdes_chunks_typed]
    simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
  have hbye_zero : rtp_rtcp_checked_zero_bytes_ok_p_typed witnessRtcpBuf 48 3 = true := by
    rw [rtp_zero_bytes_ok_universal, witnessRtcpBuf_eq]
    intro k hk0 hk1
    have hc : k = 0 ∨ k = 1 ∨ k = 2 := by omega
    rcases hc with rfl | rfl | rfl <;> decide
  have hbody : ∀ fl : Int, (fl = 16 ∨ fl = 24) →
      rtp_rtcp_checked_validate_rtcp_body_typed witnessRtcpBuf 0 52 fl 8 1024 rtp_rtcp_checked_rtp_meta_new_typed =
      [2, 200, 3, 1, 16909060, 12, 0, 52, 1, 4] := by
    intro fl hfl
    have hm0 : rtp_rtcp_checked_meta_write_typed rtp_rtcp_checked_rtp_meta_new_typed 0 0 0 0 0 0 0 52 0 0 =
        [0, 0, 0, 0, 0, 0, 0, 52, 0, 0] := by decide
    have hs1 : rtp_rtcp_checked_step_rtcp_pkt_typed witnessRtcpBuf 0 52 fl 8 [0, 0, 0, 0, 0, 0, 0, 52, 0, 0] =
        [28, 200, 1, 1, 16909060, 0, 0, 52, 0, 0] := by
      rcases hfl with rfl | rfl <;> (rw [witnessRtcpBuf_eq]; decide)
    have hs2 : rtp_rtcp_checked_step_rtcp_pkt_typed witnessRtcpBuf 28 52 fl 8 [28, 200, 1, 1, 16909060, 0, 0, 52, 0, 0] =
        [40, 200, 2, 1, 16909060, 1, 0, 52, 1, 0] := by
      unfold rtp_rtcp_checked_step_rtcp_pkt_typed rtp_rtcp_checked_check_rtcp_pt_body_typed
      have hb28 : rtp_rtcp_checked_get_u8_typed witnessRtcpBuf 28 = 129 := by rw [witnessRtcpBuf_eq]; decide
      have hpt : rtp_rtcp_checked_get_u8_typed witnessRtcpBuf (28 + 1) = 202 := by rw [witnessRtcpBuf_eq]; decide
      have hpb : (rtp_rtcp_checked_get_be16_typed witnessRtcpBuf (28 + 2) + 1) * 4 = 12 := by rw [witnessRtcpBuf_eq]; decide
      have hpad : rtp_rtcp_checked_check_rtcp_pad_typed witnessRtcpBuf 40 12 (aFxAndInt (aFxShrInt 129 5) 1) fl = 0 := by
        rcases hfl with rfl | rfl <;> (rw [witnessRtcpBuf_eq]; decide)
      simp only [hb28, hpt, hpb, show (28 : Int) + 12 = 40 by omega, hpad,
                 show (12 : Int) - 0 = 12 by omega, show (28 : Int) + 4 = 32 by omega,
                 show aFxAndInt 129 31 = 1 by decide, hsdes_chunks,
                 show ¬ ((202 : Int) = 200) by omega, show ¬ ((202 : Int) = 201) by omega,
                 show ¬ ((1 : Int) < 0) by omega, ↓reduceDIte]
      rcases hfl with rfl | rfl <;> decide
    have hs3 : rtp_rtcp_checked_step_rtcp_pkt_typed witnessRtcpBuf 40 52 fl 8 [40, 200, 2, 1, 16909060, 1, 0, 52, 1, 0] =
        [52, 200, 3, 1, 16909060, 1, 0, 52, 1, 4] := by
      unfold rtp_rtcp_checked_step_rtcp_pkt_typed rtp_rtcp_checked_check_rtcp_pad_typed
      have hb40 : rtp_rtcp_checked_get_u8_typed witnessRtcpBuf 40 = 161 := by rw [witnessRtcpBuf_eq]; decide
      have hb41 : rtp_rtcp_checked_get_u8_typed witnessRtcpBuf (40 + 1) = 203 := by rw [witnessRtcpBuf_eq]; decide
      have hpb : (rtp_rtcp_checked_get_be16_typed witnessRtcpBuf (40 + 2) + 1) * 4 = 12 := by rw [witnessRtcpBuf_eq]; decide
      have hp4 : rtp_rtcp_checked_get_u8_typed witnessRtcpBuf 51 = 4 := by rw [witnessRtcpBuf_eq]; decide
      simp only [hb40, hb41, hpb, show (40 : Int) + 12 = 52 by omega, show (52 : Int) - 1 = 51 by omega,
                 hp4, show (52 : Int) - 4 = 48 by omega, show (4 : Int) - 1 = 3 by omega, hbye_zero, ↓reduceDIte]
      rcases hfl with rfl | rfl <;> (rw [witnessRtcpBuf_eq]; decide)
    unfold rtp_rtcp_checked_validate_rtcp_body_typed; dsimp only
    have hv0 : aFxShrInt (rtp_rtcp_checked_get_u8_typed witnessRtcpBuf 0) 6 = 2 := by
      rw [witnessRtcpBuf_eq]; decide
    simp only [show ¬ ((52 : Int) < 4) by omega, hv0, decide_true, Bool.not_true, Bool.false_eq_true,
               show ¬ ((52 : Int) > 1024) by omega, hm0, show (0 : Int) + 52 = 52 by omega, ↓reduceDIte]
    rw [rtp_rtcp_checked_scan_rtcp_loop_typed]
    simp only [show ¬ ((0 : Int) ≥ 52) by omega, show ¬ ((52 : Int) ≤ 0) by omega, hs1, ↓reduceDIte,
               show ¬ (rtp_rtcp_checked_get_i64_typed [28, 200, 1, 1, 16909060, 0, 0, 52, 0, 0] 0 < 0) by decide]
    rw [show rtp_rtcp_checked_get_i64_typed [28, 200, 1, 1, 16909060, 0, 0, 52, 0, 0] 0 = 28 by decide]
    rw [rtp_rtcp_checked_scan_rtcp_loop_typed]
    simp only [show ¬ ((28 : Int) ≥ 52) by omega, show ¬ ((52 - 1 : Int) ≤ 0) by omega, hs2, ↓reduceDIte,
               show ¬ (rtp_rtcp_checked_get_i64_typed [40, 200, 2, 1, 16909060, 1, 0, 52, 1, 0] 0 < 0) by decide]
    rw [show rtp_rtcp_checked_get_i64_typed [40, 200, 2, 1, 16909060, 1, 0, 52, 1, 0] 0 = 40 by decide]
    rw [rtp_rtcp_checked_scan_rtcp_loop_typed]
    simp only [show ¬ ((40 : Int) ≥ 52) by omega, show ¬ ((52 - 1 - 1 : Int) ≤ 0) by omega, hs3, ↓reduceDIte,
               show ¬ (rtp_rtcp_checked_get_i64_typed [52, 200, 3, 1, 16909060, 1, 0, 52, 1, 4] 0 < 0) by decide]
    rw [show rtp_rtcp_checked_get_i64_typed [52, 200, 3, 1, 16909060, 1, 0, 52, 1, 4] 0 = 52 by decide]
    rw [rtp_rtcp_checked_scan_rtcp_loop_typed]
    simp only [show (52 : Int) ≥ 52 by omega, ↓reduceDIte]
    rcases hfl with rfl | rfl <;> decide
  have hres1 : rtp_rtcp_checked_rtcp_validate_into_typed
      witnessRtcpBuf 0 52 16 8 1024 rtp_rtcp_checked_rtp_meta_new_typed =
      [2, 200, 3, 1, 16909060, 12, 0, 52, 1, 4] := by
    unfold rtp_rtcp_checked_rtcp_validate_into_typed
    have hlen : aU8VecLenTyped witnessRtcpBuf = 52 := by rw [witnessRtcpBuf_eq]; decide
    simp only [hlen, show ¬ (aI64VecLenTyped rtp_rtcp_checked_rtp_meta_new_typed < 10) by decide,
               show (if _h : (!rtp_rtcp_checked_check_span_typed 52 0 52) = true then true else
                 if _h : (!rtp_rtcp_checked_rtp_flags_valid_p_typed 16) = true then true else
                 if _h : (8 : Int) < 1 then true else
                 if _h : (8 : Int) > rtp_rtcp_checked_max_fixnum_typed then true else
                 if _h : (1024 : Int) < 0 then true else
                 decide ((1024 : Int) > rtp_rtcp_checked_max_fixnum_typed)) = false by decide,
               Bool.false_eq_true, ↓reduceDIte]
    exact hbody 16 (Or.inl rfl)
  have hres2 : rtp_rtcp_checked_rtp_rtcp_validate_into_typed
      witnessRtcpBuf 0 52 16 64 8 8 1024 rtp_rtcp_checked_rtp_meta_new_typed =
      [2, 200, 3, 1, 16909060, 12, 0, 52, 1, 4] := by
    have hd := (rtp_rtcp_demux_and_valid_iff_universal witnessRtcpBuf rtp_rtcp_checked_rtp_meta_new_typed
      0 52 16 64 8 8 1024 (by decide) (by rw [witnessRtcpBuf_eq]; decide) (by decide)
      (by omega) (by unfold rtp_rtcp_checked_max_fixnum_typed; omega)
      (by omega) (by unfold rtp_rtcp_checked_max_fixnum_typed; omega)
      (by omega) (by unfold rtp_rtcp_checked_max_fixnum_typed; omega)
      (by omega) (by unfold rtp_rtcp_checked_max_fixnum_typed; omega)).2.2.2.1
      (by omega) (by rw [witnessRtcpBuf_eq]; decide) (by rw [witnessRtcpBuf_eq]; decide) (by rw [witnessRtcpBuf_eq]; decide)
    rw [hd]; exact hbody 16 (Or.inl rfl)
  have hres3 : rtp_rtcp_checked_rtp_rtcp_validate_into_typed
      witnessRtcpBuf 0 52 24 64 8 8 1024 rtp_rtcp_checked_rtp_meta_new_typed =
      [2, 200, 3, 1, 16909060, 12, 0, 52, 1, 4] := by
    have hd := (rtp_rtcp_demux_and_valid_iff_universal witnessRtcpBuf rtp_rtcp_checked_rtp_meta_new_typed
      0 52 24 64 8 8 1024 (by decide) (by rw [witnessRtcpBuf_eq]; decide) (by decide)
      (by omega) (by unfold rtp_rtcp_checked_max_fixnum_typed; omega)
      (by omega) (by unfold rtp_rtcp_checked_max_fixnum_typed; omega)
      (by omega) (by unfold rtp_rtcp_checked_max_fixnum_typed; omega)
      (by omega) (by unfold rtp_rtcp_checked_max_fixnum_typed; omega)).2.2.2.1
      (by omega) (by rw [witnessRtcpBuf_eq]; decide) (by rw [witnessRtcpBuf_eq]; decide) (by rw [witnessRtcpBuf_eq]; decide)
    rw [hd]; exact hbody 24 (Or.inr rfl)
  refine ⟨by rw [hres1, hres2], by rw [hres2, hres3], by rw [hres2]; decide, ?_, hres2⟩
  unfold rtp_rtcp_checked_rtp_rtcp_valid_p_typed rtp_rtcp_checked_rtp_rtcp_validate_typed
  rw [hres2]; decide

-- Witness 3: Concrete error buffers for -1..-12
private theorem witnessErrBufs_exists :
    ∃ t : List Int × List Int × List Int × List Int × List Int × List Int × List Int × List Int,
      t = (
        [128, 96, 0],                                              -- e2: 3 B truncated (-2)
        [64, 96, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0],                   -- e3: V=1 (-3)
        [128, 72, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0],                  -- e4: RFC 5761 PT 72 (-4)
        [144, 96, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],      -- e5: X=1 ext (-5 under flag 2)
        [160, 96, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0],               -- e6: P=1 pad_len=0 (-6)
        [128, 201, 0, 10, 0, 0, 0, 0],                            -- e7: RTCP len overrun (-7)
        [130, 203, 0, 1, 0, 0, 0, 0],                             -- e9: BYE SC=2 on 8 B (-9)
        [128, 201, 0, 1, 0, 0, 0, 0, 128, 201, 0, 1, 0, 0, 0, 0]  -- e10: 2 RR pkts (-10 with cap=1)
      ) :=
  ⟨_, rfl⟩

private noncomputable def witnessErrBufs := Classical.choose witnessErrBufs_exists
private theorem witnessErrBufs_eq : witnessErrBufs = (
    [128, 96, 0],
    [64, 96, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0],
    [128, 72, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0],
    [144, 96, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    [160, 96, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    [128, 201, 0, 10, 0, 0, 0, 0],
    [130, 203, 0, 1, 0, 0, 0, 0],
    [128, 201, 0, 1, 0, 0, 0, 0, 128, 201, 0, 1, 0, 0, 0, 0]
  ) := Classical.choose_spec witnessErrBufs_exists

/-- Theorem 26 (Witness 3): All 12 deterministic error codes `-1` through `-12` witnessed
    end-to-end (including encoder `-12` leaving `dst` completely untouched). -/
theorem witness_all_error_codes_end_to_end :
    let (e2, e3, e4, e5, e6, e7, e9, e10) := witnessErrBufs
    let m := rtp_rtcp_checked_rtp_meta_new_typed
    let dstSmall : List Int := [170, 170, 170, 170]
    rtp_rtcp_checked_rtp_meta_rc_typed
      (rtp_rtcp_checked_rtp_rtcp_validate_into_typed e4 0 12 32 64 8 8 1024 m) = -1 ∧
    rtp_rtcp_checked_rtp_meta_rc_typed
      (rtp_rtcp_checked_rtp_rtcp_validate_into_typed e2 0 3 0 64 8 8 1024 m) = -2 ∧
    rtp_rtcp_checked_rtp_meta_rc_typed
      (rtp_rtcp_checked_rtp_rtcp_validate_into_typed e3 0 12 0 64 8 8 1024 m) = -3 ∧
    rtp_rtcp_checked_rtp_meta_rc_typed
      (rtp_rtcp_checked_rtp_validate_into_typed e4 0 12 1 64 8 1024 m) = -4 ∧
    rtp_rtcp_checked_rtp_meta_rc_typed
      (rtp_rtcp_checked_rtp_validate_into_typed e5 0 16 2 64 8 1024 m) = -5 ∧
    rtp_rtcp_checked_rtp_meta_rc_typed
      (rtp_rtcp_checked_rtp_validate_into_typed e6 0 13 0 64 8 1024 m) = -6 ∧
    rtp_rtcp_checked_rtp_meta_rc_typed
      (rtp_rtcp_checked_rtcp_validate_into_typed e7 0 8 0 8 1024 m) = -7 ∧
    rtp_rtcp_checked_rtp_meta_rc_typed
      (rtp_rtcp_checked_rtcp_validate_into_typed e10 0 8 16 8 1024 m) = -8 ∧
    rtp_rtcp_checked_rtp_meta_rc_typed
      (rtp_rtcp_checked_rtcp_validate_into_typed e9 0 8 0 8 1024 m) = -9 ∧
    rtp_rtcp_checked_rtp_meta_rc_typed
      (rtp_rtcp_checked_rtcp_validate_into_typed e10 0 16 0 1 1024 m) = -10 ∧
    rtp_rtcp_checked_rtp_meta_rc_typed
      (rtp_rtcp_checked_rtcp_validate_into_typed e10 0 16 0 8 12 m) = -11 ∧
    rtp_rtcp_checked_rtp_encode_check_typed 1 96 1 2 3 e4 0 4 4 0 = -12 ∧
    rtp_rtcp_checked_rtp_encode_into_typed 1 96 1 2 3 e4 0 4 dstSmall 0 = dstSmall := by
  dsimp only; rw [witnessErrBufs_eq]
  refine ⟨by decide, by decide, by decide, by decide, by decide, by decide,
          ?_, ?_, ?_, ?_, by decide, by decide, by decide⟩
  · unfold rtp_rtcp_checked_rtcp_validate_into_typed rtp_rtcp_checked_validate_rtcp_body_typed
    simp only [show ¬ (aI64VecLenTyped rtp_rtcp_checked_rtp_meta_new_typed < 10) by decide,
               show (if _h : (!rtp_rtcp_checked_check_span_typed (aU8VecLenTyped [128, 201, 0, 10, 0, 0, 0, 0]) 0 8) = true then true else
                 if _h : (!rtp_rtcp_checked_rtp_flags_valid_p_typed 0) = true then true else
                 if _h : (8 : Int) < 1 then true else
                 if _h : (8 : Int) > rtp_rtcp_checked_max_fixnum_typed then true else
                 if _h : (1024 : Int) < 0 then true else
                 decide ((1024 : Int) > rtp_rtcp_checked_max_fixnum_typed)) = false by decide,
               show ¬ ((8 : Int) < 4) by omega,
               show (!decide (aFxShrInt (rtp_rtcp_checked_get_u8_typed [128, 201, 0, 10, 0, 0, 0, 0] 0) 6 = 2)) = false by decide,
               show ¬ ((8 : Int) > 1024) by omega, Bool.false_eq_true, ↓reduceDIte]
    rw [rtp_rtcp_checked_scan_rtcp_loop_typed]; decide
  · unfold rtp_rtcp_checked_rtcp_validate_into_typed rtp_rtcp_checked_validate_rtcp_body_typed
    simp only [show ¬ (aI64VecLenTyped rtp_rtcp_checked_rtp_meta_new_typed < 10) by decide,
               show (if _h : (!rtp_rtcp_checked_check_span_typed (aU8VecLenTyped [128, 201, 0, 1, 0, 0, 0, 0, 128, 201, 0, 1, 0, 0, 0, 0]) 0 8) = true then true else
                 if _h : (!rtp_rtcp_checked_rtp_flags_valid_p_typed 16) = true then true else
                 if _h : (8 : Int) < 1 then true else
                 if _h : (8 : Int) > rtp_rtcp_checked_max_fixnum_typed then true else
                 if _h : (1024 : Int) < 0 then true else
                 decide ((1024 : Int) > rtp_rtcp_checked_max_fixnum_typed)) = false by decide,
               show ¬ ((8 : Int) < 4) by omega,
               show (!decide (aFxShrInt (rtp_rtcp_checked_get_u8_typed [128, 201, 0, 1, 0, 0, 0, 0, 128, 201, 0, 1, 0, 0, 0, 0] 0) 6 = 2)) = false by decide,
               show ¬ ((8 : Int) > 1024) by omega, Bool.false_eq_true, ↓reduceDIte]
    have hs1 : rtp_rtcp_checked_step_rtcp_pkt_typed [128, 201, 0, 1, 0, 0, 0, 0, 128, 201, 0, 1, 0, 0, 0, 0]
        0 8 16 8 [0, 0, 0, 0, 0, 0, 0, 8, 0, 0] = [8, 201, 1, 0, 0, 0, 0, 8, 0, 0] := by decide
    have hm0 : rtp_rtcp_checked_meta_write_typed rtp_rtcp_checked_rtp_meta_new_typed 0 0 0 0 0 0 0 8 0 0 =
        [0, 0, 0, 0, 0, 0, 0, 8, 0, 0] := by decide
    simp only [hm0, show (0 : Int) + 8 = 8 by omega]
    rw [rtp_rtcp_checked_scan_rtcp_loop_typed]
    simp only [show ¬ ((0 : Int) ≥ 8) by omega, show ¬ ((8 : Int) ≤ 0) by omega, hs1,
               show rtp_rtcp_checked_get_i64_typed [8, 201, 1, 0, 0, 0, 0, 8, 0, 0] 0 = 8 by decide,
               show ¬ ((8 : Int) < 0) by omega, show (8 : Int) - 1 = 7 by omega, ↓reduceDIte]
    rw [rtp_rtcp_checked_scan_rtcp_loop_typed]; decide
  · unfold rtp_rtcp_checked_rtcp_validate_into_typed rtp_rtcp_checked_validate_rtcp_body_typed
    simp only [show ¬ (aI64VecLenTyped rtp_rtcp_checked_rtp_meta_new_typed < 10) by decide,
               show (if _h : (!rtp_rtcp_checked_check_span_typed (aU8VecLenTyped [130, 203, 0, 1, 0, 0, 0, 0]) 0 8) = true then true else
                 if _h : (!rtp_rtcp_checked_rtp_flags_valid_p_typed 0) = true then true else
                 if _h : (8 : Int) < 1 then true else
                 if _h : (8 : Int) > rtp_rtcp_checked_max_fixnum_typed then true else
                 if _h : (1024 : Int) < 0 then true else
                 decide ((1024 : Int) > rtp_rtcp_checked_max_fixnum_typed)) = false by decide,
               show ¬ ((8 : Int) < 4) by omega,
               show (!decide (aFxShrInt (rtp_rtcp_checked_get_u8_typed [130, 203, 0, 1, 0, 0, 0, 0] 0) 6 = 2)) = false by decide,
               show ¬ ((8 : Int) > 1024) by omega, Bool.false_eq_true, ↓reduceDIte]
    rw [rtp_rtcp_checked_scan_rtcp_loop_typed]; decide
  · unfold rtp_rtcp_checked_rtcp_validate_into_typed rtp_rtcp_checked_validate_rtcp_body_typed
    simp only [show ¬ (aI64VecLenTyped rtp_rtcp_checked_rtp_meta_new_typed < 10) by decide,
               show (if _h : (!rtp_rtcp_checked_check_span_typed (aU8VecLenTyped [128, 201, 0, 1, 0, 0, 0, 0, 128, 201, 0, 1, 0, 0, 0, 0]) 0 16) = true then true else
                 if _h : (!rtp_rtcp_checked_rtp_flags_valid_p_typed 0) = true then true else
                 if _h : (1 : Int) < 1 then true else
                 if _h : (1 : Int) > rtp_rtcp_checked_max_fixnum_typed then true else
                 if _h : (1024 : Int) < 0 then true else
                 decide ((1024 : Int) > rtp_rtcp_checked_max_fixnum_typed)) = false by decide,
               show ¬ ((16 : Int) < 4) by omega,
               show (!decide (aFxShrInt (rtp_rtcp_checked_get_u8_typed [128, 201, 0, 1, 0, 0, 0, 0, 128, 201, 0, 1, 0, 0, 0, 0] 0) 6 = 2)) = false by decide,
               show ¬ ((16 : Int) > 1024) by omega, Bool.false_eq_true, ↓reduceDIte]
    have hs1 : rtp_rtcp_checked_step_rtcp_pkt_typed [128, 201, 0, 1, 0, 0, 0, 0, 128, 201, 0, 1, 0, 0, 0, 0]
        0 16 0 1 [0, 0, 0, 0, 0, 0, 0, 16, 0, 0] = [8, 201, 1, 0, 0, 0, 0, 16, 0, 0] := by decide
    have hm0 : rtp_rtcp_checked_meta_write_typed rtp_rtcp_checked_rtp_meta_new_typed 0 0 0 0 0 0 0 16 0 0 =
        [0, 0, 0, 0, 0, 0, 0, 16, 0, 0] := by decide
    simp only [hm0, show (0 : Int) + 16 = 16 by omega]
    rw [rtp_rtcp_checked_scan_rtcp_loop_typed]
    simp only [show ¬ ((0 : Int) ≥ 16) by omega, show ¬ ((16 : Int) ≤ 0) by omega, hs1,
               show rtp_rtcp_checked_get_i64_typed [8, 201, 1, 0, 0, 0, 0, 16, 0, 0] 0 = 8 by decide,
               show ¬ ((8 : Int) < 0) by omega, show (16 : Int) - 1 = 15 by omega, ↓reduceDIte]
    rw [rtp_rtcp_checked_scan_rtcp_loop_typed]; decide

-- Witness 4: Encoder canary + roundtrip at non-zero pay_off = 3 and non-zero wp = 5
private theorem witnessEncBufs_exists :
    ∃ p : List Int × List Int,
      p = ([1, 2, 3, 17, 34, 51, 68, 8, 9],
           List.replicate 26 170) :=
  ⟨_, rfl⟩

private noncomputable def witnessEncBufs := Classical.choose witnessEncBufs_exists
private theorem witnessEncBufs_eq : witnessEncBufs =
    ([1, 2, 3, 17, 34, 51, 68, 8, 9], List.replicate 26 170) :=
  Classical.choose_spec witnessEncBufs_exists

/-- Theorem 27 (Witness 4): Canonical `rtp-encode-into` at non-zero `pay_off = 3` and non-zero
    `wp = 5` with `0xAA` (`170`) prefix (`0..4`) and suffix (`21..25`) canaries, roundtripping
    through `rtp-rtcp-validate-into` at `off = 5, slen = 16` with `rc = 1 >= 0`
    (`rtp-rtcp-valid? = true`) and exact 10-slot metadata `[1, 96, 513, 16909060, 287454020, 12, 17, 4, 0, 0]`. -/
theorem witness_encode_canary_roundtrip_end_to_end :
    let (src, dst0) := witnessEncBufs
    let chk := rtp_rtcp_checked_rtp_encode_check_typed 1 96 513 16909060 287454020 src 3 4 26 5
    let out := rtp_rtcp_checked_rtp_encode_into_typed 1 96 513 16909060 287454020 src 3 4 dst0 5
    let meta_res := rtp_rtcp_checked_rtp_rtcp_validate_into_typed
                      out 5 16 1 64 8 8 1024 rtp_rtcp_checked_rtp_meta_new_typed
    chk = 16 ∧
    (∀ j : Int, 0 ≤ j → j < 5 → aU8VecRefTyped out j = 170) ∧
    (∀ j : Int, 21 ≤ j → j < 26 → aU8VecRefTyped out j = 170) ∧
    rtp_rtcp_checked_rtp_meta_rc_typed meta_res = 1 ∧
    rtp_rtcp_checked_rtp_rtcp_valid_p_typed out 5 16 1 64 8 8 1024 = true ∧
    meta_res = [1, 96, 513, 16909060, 287454020, 12, 17, 4, 0, 0] := by
  dsimp only
  have hout :
      rtp_rtcp_checked_rtp_encode_into_typed 1 96 513 16909060 287454020 witnessEncBufs.1 3 4 witnessEncBufs.2 5 =
      [170, 170, 170, 170, 170,
       128, 224, 2, 1, 1, 2, 3, 4, 17, 34, 51, 68,
       17, 34, 51, 68,
       170, 170, 170, 170, 170] := by
    rw [witnessEncBufs_eq]
    unfold rtp_rtcp_checked_rtp_encode_into_typed
    simp only [show (if _h : (4 : Int) < 0 then true else
                 decide (rtp_rtcp_checked_rtp_encode_check_typed 1 96 513 16909060 287454020
                   ([1, 2, 3, 17, 34, 51, 68, 8, 9], List.replicate 26 170).1 3 4
                   (aU8VecLenTyped ([1, 2, 3, 17, 34, 51, 68, 8, 9], List.replicate 26 170).2) 5 < 12)) = false by decide,
               Bool.false_eq_true, ↓reduceDIte]
    have hd4 :
        rtp_rtcp_checked_put_be32_typed
          (rtp_rtcp_checked_put_be32_typed
            (rtp_rtcp_checked_put_be16_typed
              (rtp_rtcp_checked_put_u8_typed
                (rtp_rtcp_checked_put_u8_typed ([1, 2, 3, 17, 34, 51, 68, 8, 9], List.replicate 26 170).2 5 128)
                (5 + 1) (1 * 128 + 96))
              (5 + 2) 513)
            (5 + 4) 16909060)
          (5 + 8) 287454020 =
        [170, 170, 170, 170, 170,
         128, 224, 2, 1, 1, 2, 3, 4, 17, 34, 51, 68,
         170, 170, 170, 170,
         170, 170, 170, 170, 170] := by decide
    simp only [hd4, show (5 : Int) + 12 = 17 by omega]
    rw [rtp_rtcp_checked_copy_span_loop_typed]
    simp only [show ¬ ((4 : Int) ≤ 0) by omega, show (0 : Int) + 1 = 1 by omega, show (4 : Int) - 1 = 3 by omega, ↓reduceDIte]
    rw [rtp_rtcp_checked_copy_span_loop_typed]
    simp only [show ¬ ((3 : Int) ≤ 0) by omega, show (1 : Int) + 1 = 2 by omega, show (3 : Int) - 1 = 2 by omega, ↓reduceDIte]
    rw [rtp_rtcp_checked_copy_span_loop_typed]
    simp only [show ¬ ((2 : Int) ≤ 0) by omega, show (2 : Int) + 1 = 3 by omega, show (2 : Int) - 1 = 1 by omega, ↓reduceDIte]
    rw [rtp_rtcp_checked_copy_span_loop_typed]
    simp only [show ¬ ((1 : Int) ≤ 0) by omega, show (3 : Int) + 1 = 4 by omega, show (1 : Int) - 1 = 0 by omega, ↓reduceDIte]
    rw [rtp_rtcp_checked_copy_span_loop_typed]
    simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
    decide
  rw [hout]
  refine ⟨by rw [witnessEncBufs_eq]; decide, ?_, ?_, by decide, by decide, by decide⟩
  · intro j hj0 hj1
    have hc : j = 0 ∨ j = 1 ∨ j = 2 ∨ j = 3 ∨ j = 4 := by omega
    rcases hc with rfl | rfl | rfl | rfl | rfl <;> decide
  · intro j hj0 hj1
    have hc : j = 21 ∨ j = 22 ∨ j = 23 ∨ j = 24 ∨ j = 25 := by omega
    rcases hc with rfl | rfl | rfl | rfl | rfl <;> decide

/-! ## Section 7: Axiom Audit (1:1 for All 27 Public Theorems) -/

#print axioms rtp_flags_constants_and_span_universal
#print axioms rtp_err_msg_and_meta_new_universal
#print axioms rtp_clear_short_meta_universal
#print axioms rtp_validate_bad_args_and_caps_universal
#print axioms rtp_rtcp_demux_and_valid_iff_universal
#print axioms rtp_zero_bytes_ok_universal
#print axioms rtp_header_version_mux_csrc_guards_universal
#print axioms rtp_ext_one_byte_and_two_byte_bounds_universal
#print axioms rtp_extension_guards_universal
#print axioms rtp_finish_padding_and_max_payload_universal
#print axioms rtp_payload_in_bounds_end_to_end_universal
#print axioms rtcp_pad_check_universal
#print axioms rtcp_sr_rr_and_simple_pt_body_universal
#print axioms rtcp_sdes_items_and_chunks_universal
#print axioms rtcp_xr_blocks_universal
#print axioms rtcp_step_framing_and_strict_s61_universal
#print axioms rtcp_scan_loop_termination_and_strict_cname_universal
#print axioms rtp_rtcp_meta_len_preserved_universal
#print axioms rtp_encode_size_and_check_universal
#print axioms rtp_copy_span_loop_universal
#print axioms rtp_encode_into_canary_and_payload_identity_universal
#print axioms rtp_encode_wrapper_universal
#print axioms rtp_encode_roundtrip_validate_universal
#print axioms witness_valid_rtp_csrc_ext_pad_end_to_end
#print axioms witness_valid_strict_rtcp_compound_end_to_end
#print axioms witness_all_error_codes_end_to_end
#print axioms witness_encode_canary_roundtrip_end_to_end

end RtpRtcpCheckedProof
