/-
  QuicCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 sorryAx)
  formal proofs for `lib/quic_checked.aln` (RFC 9000 QUIC v1/v2 varint 62-bit limb
  codec, Long & Short packet headers, RFC 3629 UTF-8 reason phrases, and decrypted
  frame validator/encoders), extracted directly into `QuicCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import QuicCheckedExtracted

namespace QuicCheckedProof
open AlienPrelude QuicCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Shared Byte-Buffer & Big-Endian Helpers -/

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

private theorem fdiv_pos_eq (v m : Int) (hm : 0 ≤ m) : Int.fdiv v m = v / m := by
  rw [Int.fdiv_eq_ediv]; simp [hm]

private theorem fmod_pos_eq (v m : Int) (hm : 0 ≤ m) : Int.fmod v m = v % m := by
  rw [Int.fmod_eq_emod]; simp [hm]

private theorem check_span_iff (n pos k : Int) :
    quic_checked_check_span_typed n pos k = true ↔
      0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ k ∧ k ≤ n - pos := by
  unfold quic_checked_check_span_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  constructor <;> intro h <;> omega

private theorem quic_get_eq (xs : List Int) (i : Int) (h0 : 0 ≤ i) (h1 : i < aU8VecLenTyped xs) :
    quic_checked_get_u8_typed xs i = aU8VecRefTyped xs i := by
  unfold quic_checked_get_u8_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem quic_get_bounds (xs : List Int) (i : Int) :
    0 ≤ quic_checked_get_u8_typed xs i ∧ quic_checked_get_u8_typed xs i ≤ 255 := by
  unfold quic_checked_get_u8_typed; split
  · exact u8Ref_bounds xs i
  · omega

private theorem quic_put_len (out : List Int) (wp b : Int) :
    aU8VecLenTyped (quic_checked_put_u8_typed out wp b) = aU8VecLenTyped out := by
  unfold quic_checked_put_u8_typed; split
  · exact u8Len_set out wp b
  · rfl

private theorem quic_put_same (out : List Int) (wp b : Int)
    (h0 : 0 ≤ wp) (h1 : wp < aU8VecLenTyped out) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    quic_checked_get_u8_typed (quic_checked_put_u8_typed out wp b) wp = b := by
  have hlen : aU8VecLenTyped (quic_checked_put_u8_typed out wp b) = aU8VecLenTyped out := quic_put_len out wp b
  rw [quic_get_eq _ wp h0 (by omega)]
  unfold quic_checked_put_u8_typed
  simp only [show ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped out))) &&
                   (decide (b ≥ 0))) && (decide (b ≤ 255))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact u8Ref_set_same out wp b h0 h1 hb0 hb1

private theorem quic_put_ne (out : List Int) (wp j b : Int)
    (h0 : 0 ≤ wp) (hj0 : 0 ≤ j) (hj1 : j < aU8VecLenTyped out) (hne : j ≠ wp) :
    quic_checked_get_u8_typed (quic_checked_put_u8_typed out wp b) j = quic_checked_get_u8_typed out j := by
  have hlen : aU8VecLenTyped (quic_checked_put_u8_typed out wp b) = aU8VecLenTyped out := quic_put_len out wp b
  rw [quic_get_eq _ j hj0 (by omega), quic_get_eq _ j hj0 hj1]
  unfold quic_checked_put_u8_typed; split
  · exact u8Ref_set_ne out wp j b h0 hj0 hne
  · rfl

private theorem quic_put_u32be_len (out : List Int) (wp v : Int) :
    aU8VecLenTyped (quic_checked_put_u32be_typed out wp v) = aU8VecLenTyped out := by
  unfold quic_checked_put_u32be_typed; split
  · repeat (first | rfl | split | rw [quic_put_len])
  · rfl

private theorem quic_put_u32be_ne (out : List Int) (wp v j : Int)
    (hwp : 0 ≤ wp) (hj0 : 0 ≤ j) (hj1 : j < aU8VecLenTyped out)
    (hne : j < wp ∨ j ≥ wp + 4) :
    quic_checked_get_u8_typed (quic_checked_put_u32be_typed out wp v) j = quic_checked_get_u8_typed out j := by
  unfold quic_checked_put_u32be_typed
  by_cases hcond : (if _h : v ≥ 0 then (if _h : v ≤ 4294967295 then
      quic_checked_check_span_typed (aU8VecLenTyped out) wp 4 else false) else false) = true
  · simp only [hcond, ↓reduceDIte]
    rw [quic_put_ne _ (wp + 3) j _ (by omega) hj0 (by simp only [quic_put_len]; omega) (by omega)]
    rw [quic_put_ne _ (wp + 2) j _ (by omega) hj0 (by simp only [quic_put_len]; omega) (by omega)]
    rw [quic_put_ne _ (wp + 1) j _ (by omega) hj0 (by simp only [quic_put_len]; omega) (by omega)]
    rw [quic_put_ne _ wp j _ hwp hj0 hj1 (by omega)]
  · have hcf := Bool.eq_false_iff.mpr hcond
    simp only [hcf, Bool.false_eq_true, ↓reduceDIte]

private theorem quic_get_put_u32be_roundtrip (out : List Int) (wp v : Int)
    (hv0 : 0 ≤ v) (hv1 : v ≤ 4294967295)
    (hspan : quic_checked_check_span_typed (aU8VecLenTyped out) wp 4 = true) :
    quic_checked_get_u32be_typed (quic_checked_put_u32be_typed out wp v) wp = v := by
  have hsp := (check_span_iff _ _ _).mp hspan
  have hlen := quic_put_u32be_len out wp v
  unfold quic_checked_get_u32be_typed
  simp only [hlen, hspan, ↓reduceDIte]
  unfold quic_checked_put_u32be_typed
  simp only [show (if _h : v ≥ 0 then (if _h : v ≤ 4294967295 then
                     quic_checked_check_span_typed (aU8VecLenTyped out) wp 4 else false) else false) = true by
               simp only [show v ≥ 0 by omega, show v ≤ 4294967295 by omega, ↓reduceDIte, hspan], ↓reduceDIte]
  simp only [fdiv_pos_eq _ 16777216 (by omega), fdiv_pos_eq _ 65536 (by omega),
             fdiv_pos_eq _ 256 (by omega), fmod_pos_eq _ 256 (by omega)]
  have hb0 : 0 ≤ v / 16777216 ∧ v / 16777216 ≤ 255 := by omega
  have hb1 : 0 ≤ v / 65536 % 256 ∧ v / 65536 % 256 ≤ 255 := by omega
  have hb2 : 0 ≤ v / 256 % 256 ∧ v / 256 % 256 ≤ 255 := by omega
  have hb3 : 0 ≤ v % 256 ∧ v % 256 ≤ 255 := by omega
  rw [quic_put_ne _ (wp + 3) wp _ (by omega) (by omega) (by simp only [quic_put_len]; omega) (by omega)]
  rw [quic_put_ne _ (wp + 2) wp _ (by omega) (by omega) (by simp only [quic_put_len]; omega) (by omega)]
  rw [quic_put_ne _ (wp + 1) wp _ (by omega) (by omega) (by simp only [quic_put_len]; omega) (by omega)]
  rw [quic_put_same out wp _ (by omega) (by omega) hb0.1 hb0.2]
  rw [quic_put_ne _ (wp + 3) (wp + 1) _ (by omega) (by omega) (by simp only [quic_put_len]; omega) (by omega)]
  rw [quic_put_ne _ (wp + 2) (wp + 1) _ (by omega) (by omega) (by simp only [quic_put_len]; omega) (by omega)]
  rw [quic_put_same _ (wp + 1) _ (by omega) (by simp only [quic_put_len]; omega) hb1.1 hb1.2]
  rw [quic_put_ne _ (wp + 3) (wp + 2) _ (by omega) (by omega) (by simp only [quic_put_len]; omega) (by omega)]
  rw [quic_put_same _ (wp + 2) _ (by omega) (by simp only [quic_put_len]; omega) hb2.1 hb2.2]
  rw [quic_put_same _ (wp + 3) _ (by omega) (by simp only [quic_put_len]; omega) hb3.1 hb3.2]
  omega

/-! ## Section 2: RFC 9000 §16 62-bit Limb Helpers & Variable-Length Integer Codec -/

def u62Val (hi lo : Int) : Int := hi * 4294967296 + lo

theorem quic_u62_valid_iff (hi lo : Int) :
    quic_checked_quic_u62_valid_p_typed hi lo = true ↔
      0 ≤ hi ∧ hi ≤ 1073741823 ∧ 0 ≤ lo ∧ lo ≤ 4294967295 := by
  unfold quic_checked_quic_u62_valid_p_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  constructor <;> intro h <;> omega

theorem quic_u62_le_iff_val (ahi alo bhi blo : Int) :
    quic_checked_quic_u62_le_p_typed ahi alo bhi blo = true ↔
      quic_checked_quic_u62_valid_p_typed ahi alo = true ∧
      quic_checked_quic_u62_valid_p_typed bhi blo = true ∧
      u62Val ahi alo ≤ u62Val bhi blo := by
  unfold quic_checked_quic_u62_le_p_typed u62Val
  by_cases ha : quic_checked_quic_u62_valid_p_typed ahi alo = true
  · by_cases hb : quic_checked_quic_u62_valid_p_typed bhi blo = true
    · have har := (quic_u62_valid_iff ahi alo).mp ha
      have hbr := (quic_u62_valid_iff bhi blo).mp hb
      simp only [ha, hb, ↓reduceDIte, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, true_and]
      constructor <;> intro h <;> omega
    · simp only [ha, hb, ↓reduceDIte, Bool.false_eq_true, true_and, false_and]
  · simp only [ha, ↓reduceDIte, Bool.false_eq_true, false_and]

theorem quic_u62_add_fits_iff_val (ahi alo bhi blo : Int) :
    quic_checked_quic_u62_add_fits_p_typed ahi alo bhi blo = true ↔
      quic_checked_quic_u62_valid_p_typed ahi alo = true ∧
      quic_checked_quic_u62_valid_p_typed bhi blo = true ∧
      u62Val ahi alo + u62Val bhi blo ≤ 4611686018427387903 := by
  unfold quic_checked_quic_u62_add_fits_p_typed u62Val
  by_cases ha : quic_checked_quic_u62_valid_p_typed ahi alo = true
  · by_cases hb : quic_checked_quic_u62_valid_p_typed bhi blo = true
    · have har := (quic_u62_valid_iff ahi alo).mp ha
      have hbr := (quic_u62_valid_iff bhi blo).mp hb
      simp only [ha, hb, Bool.not_true, ↓reduceDIte, Bool.false_eq_true, true_and]
      split <;> simp only [decide_eq_true_eq] <;> omega
    · have hbf : quic_checked_quic_u62_valid_p_typed bhi blo = false := Bool.eq_false_iff.mpr hb
      simp only [ha, hbf, Bool.not_true, Bool.not_false, ↓reduceDIte, Bool.false_eq_true, true_and, false_and]
  · have haf : quic_checked_quic_u62_valid_p_typed ahi alo = false := Bool.eq_false_iff.mpr ha
    simp only [haf, Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_and]

theorem quic_u62_le_2p60_iff_val (hi lo : Int) :
    quic_checked_quic_u62_le_2p60_p_typed hi lo = true ↔
      quic_checked_quic_u62_valid_p_typed hi lo = true ∧
      u62Val hi lo ≤ 1152921504606846976 := by
  unfold quic_checked_quic_u62_le_2p60_p_typed u62Val
  by_cases hv : quic_checked_quic_u62_valid_p_typed hi lo = true
  · have hr := (quic_u62_valid_iff hi lo).mp hv
    simp only [hv, Bool.true_and, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, true_and]
    constructor <;> intro h <;> omega
  · have hvf : quic_checked_quic_u62_valid_p_typed hi lo = false := Bool.eq_false_iff.mpr hv
    simp only [hvf, Bool.false_and, Bool.false_eq_true, false_and]

theorem quic_u62_sub_no_underflow (ahi alo bhi blo : Int)
    (hle : quic_checked_quic_u62_le_p_typed bhi blo ahi alo = true) :
    quic_checked_quic_u62_valid_p_typed
      (quic_checked_u62_sub_hi_typed ahi alo bhi blo)
      (quic_checked_u62_sub_lo_typed alo blo) = true ∧
    u62Val (quic_checked_u62_sub_hi_typed ahi alo bhi blo)
           (quic_checked_u62_sub_lo_typed alo blo) = u62Val ahi alo - u62Val bhi blo ∧
    aRet61 (AVal.int (quic_checked_u62_sub_hi_typed ahi alo bhi blo)) =
      AVal.int (quic_checked_u62_sub_hi_typed ahi alo bhi blo) ∧
    aRet61 (AVal.int (quic_checked_u62_sub_lo_typed alo blo)) =
      AVal.int (quic_checked_u62_sub_lo_typed alo blo) := by
  have ⟨hbv, hav, hval⟩ := (quic_u62_le_iff_val bhi blo ahi alo).mp hle
  have har := (quic_u62_valid_iff ahi alo).mp hav
  have hbr := (quic_u62_valid_iff bhi blo).mp hbv
  unfold quic_checked_u62_sub_hi_typed quic_checked_u62_sub_lo_typed u62Val at *
  simp only [quic_u62_valid_iff, aRet61, aIn61, decide_eq_true_eq]
  split <;> simp_all <;> omega

theorem quic_varint_size_u62_classification (hi lo : Int) :
    (quic_checked_quic_varint_size_u62_typed hi lo = 0 ↔
      quic_checked_quic_u62_valid_p_typed hi lo = false) ∧
    (quic_checked_quic_varint_size_u62_typed hi lo = 1 ↔
      quic_checked_quic_u62_valid_p_typed hi lo = true ∧ u62Val hi lo < 64) ∧
    (quic_checked_quic_varint_size_u62_typed hi lo = 2 ↔
      quic_checked_quic_u62_valid_p_typed hi lo = true ∧ 64 ≤ u62Val hi lo ∧ u62Val hi lo < 16384) ∧
    (quic_checked_quic_varint_size_u62_typed hi lo = 4 ↔
      quic_checked_quic_u62_valid_p_typed hi lo = true ∧ 16384 ≤ u62Val hi lo ∧ u62Val hi lo < 1073741824) ∧
    (quic_checked_quic_varint_size_u62_typed hi lo = 8 ↔
      quic_checked_quic_u62_valid_p_typed hi lo = true ∧ 1073741824 ≤ u62Val hi lo) := by
  unfold quic_checked_quic_varint_size_u62_typed u62Val
  by_cases hv : quic_checked_quic_u62_valid_p_typed hi lo = true
  · have hr := (quic_u62_valid_iff hi lo).mp hv
    simp only [hv, Bool.not_true, ↓reduceDIte, Bool.false_eq_true, Bool.true_eq_false, true_and]
    by_cases h1 : hi > 0
    · simp only [h1, ↓reduceDIte]; refine ⟨by simp, ?_, ?_, ?_, ?_⟩ <;> (constructor <;> intro _ <;> (try trivial) <;> omega)
    · simp only [h1, ↓reduceDIte]
      by_cases h2 : lo < 64
      · simp only [h2, ↓reduceDIte]; refine ⟨by simp, ?_, ?_, ?_, ?_⟩ <;> (constructor <;> intro _ <;> (try trivial) <;> omega)
      · simp only [h2, ↓reduceDIte]
        by_cases h3 : lo < 16384
        · simp only [h3, ↓reduceDIte]; refine ⟨by simp, ?_, ?_, ?_, ?_⟩ <;> (constructor <;> intro _ <;> (try trivial) <;> omega)
        · simp only [h3, ↓reduceDIte]
          by_cases h4 : lo < 1073741824
          · simp only [h4, ↓reduceDIte]; refine ⟨by simp, ?_, ?_, ?_, ?_⟩ <;> (constructor <;> intro _ <;> (try trivial) <;> omega)
          · simp only [h4, ↓reduceDIte]; refine ⟨by simp, ?_, ?_, ?_, ?_⟩ <;> (constructor <;> intro _ <;> (try trivial) <;> omega)
  · have hvf : quic_checked_quic_u62_valid_p_typed hi lo = false := Bool.eq_false_iff.mpr hv
    simp only [hvf, Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_and]
    refine ⟨by simp, by simp, by simp, by simp, by simp⟩

private theorem quic_encode_varint_u62_len (out : List Int) (wp hi lo : Int) :
    aU8VecLenTyped (quic_checked_quic_encode_varint_u62_typed out wp hi lo) = aU8VecLenTyped out := by
  unfold quic_checked_quic_encode_varint_u62_typed; dsimp only
  repeat (first | rfl | split | dsimp only | rw [quic_put_len] | rw [quic_put_u32be_len])

private theorem quic_encode_varint_u62_ne (out : List Int) (wp hi lo j : Int)
    (hwp : 0 ≤ wp) (hj0 : 0 ≤ j) (hj1 : j < aU8VecLenTyped out)
    (hne : j < wp ∨ j ≥ wp + quic_checked_quic_varint_size_u62_typed hi lo) :
    quic_checked_get_u8_typed (quic_checked_quic_encode_varint_u62_typed out wp hi lo) j =
      quic_checked_get_u8_typed out j := by
  unfold quic_checked_quic_encode_varint_u62_typed
  by_cases hguard : (if _h : quic_checked_quic_varint_size_u62_typed hi lo = 0 then true
      else !(quic_checked_check_span_typed (aU8VecLenTyped out) wp
               (quic_checked_quic_varint_size_u62_typed hi lo))) = true
  · simp only [hguard, ↓reduceDIte]
  · have hgf := Bool.eq_false_iff.mpr hguard
    simp only [hgf, Bool.false_eq_true, ↓reduceDIte]
    have hne0 : quic_checked_quic_varint_size_u62_typed hi lo ≠ 0 := by
      intro hz; apply hguard; simp only [hz, ↓reduceDIte]
    by_cases h1 : quic_checked_quic_varint_size_u62_typed hi lo = 1
    · simp only [h1, ↓reduceDIte]; rw [quic_put_ne out wp j _ hwp hj0 hj1 (by omega)]
    · simp only [h1, ↓reduceDIte]
      by_cases h2 : quic_checked_quic_varint_size_u62_typed hi lo = 2
      · simp only [h2, ↓reduceDIte]
        rw [quic_put_ne _ (wp + 1) j _ (by omega) hj0 (by simp only [quic_put_len]; omega) (by omega)]
        rw [quic_put_ne out wp j _ hwp hj0 hj1 (by omega)]
      · simp only [h2, ↓reduceDIte]
        by_cases h4 : quic_checked_quic_varint_size_u62_typed hi lo = 4
        · simp only [h4, ↓reduceDIte]
          rw [quic_put_ne _ (wp + 3) j _ (by omega) hj0 (by simp only [quic_put_len]; omega) (by omega)]
          rw [quic_put_ne _ (wp + 2) j _ (by omega) hj0 (by simp only [quic_put_len]; omega) (by omega)]
          rw [quic_put_ne _ (wp + 1) j _ (by omega) hj0 (by simp only [quic_put_len]; omega) (by omega)]
          rw [quic_put_ne out wp j _ hwp hj0 hj1 (by omega)]
        · simp only [h4, ↓reduceDIte]
          have hsz8 : quic_checked_quic_varint_size_u62_typed hi lo = 8 := by
            have hc := quic_varint_size_u62_classification hi lo
            by_cases hv : quic_checked_quic_u62_valid_p_typed hi lo = true
            · have hlt : ¬ (u62Val hi lo < 64) := fun hm => h1 (hc.2.1.mpr ⟨hv, hm⟩)
              have hlt2 : ¬ (u62Val hi lo < 16384) := fun hm => h2 (hc.2.2.1.mpr ⟨hv, by omega, hm⟩)
              have hlt4 : ¬ (u62Val hi lo < 1073741824) := fun hm => h4 (hc.2.2.2.1.mpr ⟨hv, by omega, hm⟩)
              exact hc.2.2.2.2.mpr ⟨hv, by omega⟩
            · exact False.elim (hne0 (hc.1.mpr (Bool.eq_false_iff.mpr hv)))
          rw [quic_put_u32be_ne _ (wp + 4) _ j (by omega) hj0 (by simp only [quic_put_len]; omega) (by omega)]
          rw [quic_put_ne _ (wp + 3) j _ (by omega) hj0 (by simp only [quic_put_len]; omega) (by omega)]
          rw [quic_put_ne _ (wp + 2) j _ (by omega) hj0 (by simp only [quic_put_len]; omega) (by omega)]
          rw [quic_put_ne _ (wp + 1) j _ (by omega) hj0 (by simp only [quic_put_len]; omega) (by omega)]
          rw [quic_put_ne out wp j _ hwp hj0 hj1 (by omega)]

private theorem varint_hi_lo_valid (buf : List Int) (pos : Int) :
    quic_checked_quic_u62_valid_p_typed
      (quic_checked_varint_hi_typed buf pos)
      (quic_checked_varint_lo_typed buf pos) = true := by
  have hb0 := quic_get_bounds buf pos
  have hb1 := quic_get_bounds buf (pos + 1)
  have hb2 := quic_get_bounds buf (pos + 2)
  have hb3 := quic_get_bounds buf (pos + 3)
  have hb4 := quic_get_bounds buf (pos + 4)
  have hb5 := quic_get_bounds buf (pos + 4 + 1)
  have hb6 := quic_get_bounds buf (pos + 4 + 2)
  have hb7 := quic_get_bounds buf (pos + 4 + 3)
  rw [quic_u62_valid_iff]
  unfold quic_checked_varint_hi_typed quic_checked_varint_lo_typed quic_checked_get_u32be_typed
  simp only [fdiv_pos_eq _ 64 (by omega), fmod_pos_eq _ 64 (by omega)]
  repeat (first | omega | split)

private theorem aRet61_of_bounds {v : Int}
    (h0 : -1152921504606846976 ≤ v) (h1 : v ≤ 1152921504606846975) :
    aRet61 (AVal.int v) = AVal.int v := by
  unfold aRet61 aIn61
  simp only [show decide (-1152921504606846976 ≤ v ∧ v ≤ 1152921504606846975) = true by
               simp only [decide_eq_true_eq]; omega, ↓reduceIte]

theorem quic_varint_encode_scan_roundtrip (out : List Int) (wp end_v hi lo : Int) (strict : Bool)
    (hv : quic_checked_quic_u62_valid_p_typed hi lo = true)
    (hwp : 0 ≤ wp)
    (hend : wp + quic_checked_quic_varint_size_u62_typed hi lo ≤ end_v)
    (hlen : end_v ≤ aU8VecLenTyped out) :
    let sz := quic_checked_quic_varint_size_u62_typed hi lo
    let enc := quic_checked_quic_encode_varint_u62_typed out wp hi lo
    aU8VecLenTyped enc = aU8VecLenTyped out ∧
    quic_checked_quic_scan_varint_typed enc wp end_v strict =
      QuicCheckedQuicvarintres.quic_checked_quicvarintres hi lo (wp + sz) 0 := by
  have hr := (quic_u62_valid_iff hi lo).mp hv
  have hcl := quic_varint_size_u62_classification hi lo
  have hsz_cases :
      quic_checked_quic_varint_size_u62_typed hi lo = 1 ∨
      quic_checked_quic_varint_size_u62_typed hi lo = 2 ∨
      quic_checked_quic_varint_size_u62_typed hi lo = 4 ∨
      quic_checked_quic_varint_size_u62_typed hi lo = 8 := by
    unfold quic_checked_quic_varint_size_u62_typed
    simp only [hv, Bool.not_true, ↓reduceDIte, Bool.false_eq_true]
    repeat (split <;> try omega)
  dsimp only
  refine ⟨quic_encode_varint_u62_len out wp hi lo, ?_⟩
  have hspan : quic_checked_check_span_typed (aU8VecLenTyped out) wp
      (quic_checked_quic_varint_size_u62_typed hi lo) = true := by
    rw [check_span_iff]; omega
  let enc := quic_checked_quic_encode_varint_u62_typed out wp hi lo
  have henc_len : aU8VecLenTyped enc = aU8VecLenTyped out := quic_encode_varint_u62_len out wp hi lo
  have hnot_bad : ((((decide (wp < 0)) || (decide (end_v < 0))) || (decide (wp > end_v))) ||
      (decide (end_v > aU8VecLenTyped enc))) = false := by
    rw [henc_len]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  rcases hsz_cases with hsz | hsz | hsz | hsz
  · have hv1 := (hcl.2.1.mp hsz).2; unfold u62Val at hv1
    have hhi0 : hi = 0 := by omega
    rw [hsz] at hspan
    have henc_eq : enc = quic_checked_put_u8_typed out wp lo := by
      change quic_checked_quic_encode_varint_u62_typed out wp hi lo = _
      unfold quic_checked_quic_encode_varint_u62_typed
      simp only [hsz, show ¬ ((1 : Int) = 0) by omega, ↓reduceDIte, hspan, Bool.not_true, Bool.false_eq_true]
    have hg0 : quic_checked_get_u8_typed enc wp = lo := by
      rw [henc_eq]; exact quic_put_same out wp lo hwp (by omega) (by omega) (by omega)
    have hhi_eq : quic_checked_varint_hi_typed enc wp = hi := by
      unfold quic_checked_varint_hi_typed; rw [hg0]
      simp only [fdiv_pos_eq _ 64 (by omega), show ¬ (lo / 64 = 3) by omega, ↓reduceDIte, hhi0]
    have hlo_eq : quic_checked_varint_lo_typed enc wp = lo := by
      unfold quic_checked_varint_lo_typed; rw [hg0]
      simp only [fdiv_pos_eq _ 64 (by omega), fmod_pos_eq _ 64 (by omega),
                 show lo / 64 = 0 by omega, show lo % 64 = lo by omega, ↓reduceDIte]
    have hnx : quic_checked_scan_varint_next_typed enc wp end_v strict = wp + 1 := by
      unfold quic_checked_scan_varint_next_typed
      simp only [hnot_bad, Bool.false_eq_true, ↓reduceDIte, show ¬ (wp = end_v) by omega]
      rw [hg0]; simp only [fdiv_pos_eq _ 64 (by omega), show lo / 64 = 0 by omega, ↓reduceDIte]
    unfold quic_checked_quic_scan_varint_typed
    change (if _h : quic_checked_scan_varint_next_typed enc wp end_v strict < 0 then _ else _) = _
    rw [hnx, hhi_eq, hlo_eq, hsz]
    simp only [show ¬ (wp + 1 < 0) by omega, ↓reduceDIte]
  · have hv2 := (hcl.2.2.1.mp hsz).2; unfold u62Val at hv2
    have hhi0 : hi = 0 := by omega
    rw [hsz] at hspan
    have henc_eq : enc = quic_checked_put_u8_typed (quic_checked_put_u8_typed out wp (64 + lo / 256))
        (wp + 1) (lo % 256) := by
      change quic_checked_quic_encode_varint_u62_typed out wp hi lo = _
      unfold quic_checked_quic_encode_varint_u62_typed
      simp only [hsz, show ¬ ((2 : Int) = 0) by omega, show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte,
                 hspan, Bool.not_true, Bool.false_eq_true,
                 fdiv_pos_eq _ 256 (by omega), fmod_pos_eq _ 256 (by omega)]
    have hg0 : quic_checked_get_u8_typed enc wp = 64 + lo / 256 := by
      rw [henc_eq]
      rw [quic_put_ne _ (wp + 1) wp _ (by omega) hwp (by simp only [quic_put_len]; omega) (by omega)]
      exact quic_put_same out wp _ hwp (by omega) (by omega) (by omega)
    have hg1 : quic_checked_get_u8_typed enc (wp + 1) = lo % 256 := by
      rw [henc_eq]; exact quic_put_same _ (wp + 1) _ (by omega) (by simp only [quic_put_len]; omega) (by omega) (by omega)
    have hhi_eq : quic_checked_varint_hi_typed enc wp = hi := by
      unfold quic_checked_varint_hi_typed; rw [hg0]
      simp only [fdiv_pos_eq _ 64 (by omega), show ¬ ((64 + lo / 256) / 64 = 3) by omega, ↓reduceDIte, hhi0]
    have hlo_eq : quic_checked_varint_lo_typed enc wp = lo := by
      unfold quic_checked_varint_lo_typed; rw [hg0, hg1]
      simp only [fdiv_pos_eq _ 64 (by omega), fmod_pos_eq _ 64 (by omega),
                 show (64 + lo / 256) / 64 = 1 by omega, show ¬ ((1 : Int) = 0) by omega, ↓reduceDIte]; omega
    have hnx : quic_checked_scan_varint_next_typed enc wp end_v strict = wp + 2 := by
      unfold quic_checked_scan_varint_next_typed
      simp only [hnot_bad, Bool.false_eq_true, ↓reduceDIte, show ¬ (wp = end_v) by omega]
      rw [hg0, hlo_eq]
      simp only [fdiv_pos_eq _ 64 (by omega), show (64 + lo / 256) / 64 = 1 by omega,
                 show ¬ ((1 : Int) = 0) by omega, show ¬ (end_v - wp < 2) by omega, ↓reduceDIte]
      have hnot_lt : (if _h : strict = true then decide (lo < 64) else false) = false := by
        cases strict <;> simp only [Bool.false_eq_true, ↓reduceDIte, decide_eq_false_iff_not] <;> omega
      simp only [hnot_lt, Bool.false_eq_true, ↓reduceDIte]
    unfold quic_checked_quic_scan_varint_typed
    change (if _h : quic_checked_scan_varint_next_typed enc wp end_v strict < 0 then _ else _) = _
    rw [hnx, hhi_eq, hlo_eq, hsz]
    simp only [show ¬ (wp + 2 < 0) by omega, ↓reduceDIte]
  · have hv4 := (hcl.2.2.2.1.mp hsz).2; unfold u62Val at hv4
    have hhi0 : hi = 0 := by omega
    rw [hsz] at hspan
    have henc_eq : enc = quic_checked_put_u8_typed (quic_checked_put_u8_typed
        (quic_checked_put_u8_typed (quic_checked_put_u8_typed out wp (128 + lo / 16777216))
          (wp + 1) (lo / 65536 % 256)) (wp + 2) (lo / 256 % 256)) (wp + 3) (lo % 256) := by
      change quic_checked_quic_encode_varint_u62_typed out wp hi lo = _
      unfold quic_checked_quic_encode_varint_u62_typed
      simp only [hsz, show ¬ ((4 : Int) = 0) by omega, show ¬ ((4 : Int) = 1) by omega,
                 show ¬ ((4 : Int) = 2) by omega, ↓reduceDIte, hspan, Bool.not_true, Bool.false_eq_true,
                 fdiv_pos_eq _ 16777216 (by omega), fdiv_pos_eq _ 65536 (by omega),
                 fdiv_pos_eq _ 256 (by omega), fmod_pos_eq _ 256 (by omega)]
    have hg0 : quic_checked_get_u8_typed enc wp = 128 + lo / 16777216 := by
      rw [henc_eq]
      rw [quic_put_ne _ (wp + 3) wp _ (by omega) hwp (by simp only [quic_put_len]; omega) (by omega)]
      rw [quic_put_ne _ (wp + 2) wp _ (by omega) hwp (by simp only [quic_put_len]; omega) (by omega)]
      rw [quic_put_ne _ (wp + 1) wp _ (by omega) hwp (by simp only [quic_put_len]; omega) (by omega)]
      exact quic_put_same out wp _ hwp (by omega) (by omega) (by omega)
    have hg1 : quic_checked_get_u8_typed enc (wp + 1) = lo / 65536 % 256 := by
      rw [henc_eq]
      rw [quic_put_ne _ (wp + 3) (wp + 1) _ (by omega) (by omega) (by simp only [quic_put_len]; omega) (by omega)]
      rw [quic_put_ne _ (wp + 2) (wp + 1) _ (by omega) (by omega) (by simp only [quic_put_len]; omega) (by omega)]
      exact quic_put_same _ (wp + 1) _ (by omega) (by simp only [quic_put_len]; omega) (by omega) (by omega)
    have hg2 : quic_checked_get_u8_typed enc (wp + 2) = lo / 256 % 256 := by
      rw [henc_eq]
      rw [quic_put_ne _ (wp + 3) (wp + 2) _ (by omega) (by omega) (by simp only [quic_put_len]; omega) (by omega)]
      exact quic_put_same _ (wp + 2) _ (by omega) (by simp only [quic_put_len]; omega) (by omega) (by omega)
    have hg3 : quic_checked_get_u8_typed enc (wp + 3) = lo % 256 := by
      rw [henc_eq]
      exact quic_put_same _ (wp + 3) _ (by omega) (by simp only [quic_put_len]; omega) (by omega) (by omega)
    have hhi_eq : quic_checked_varint_hi_typed enc wp = hi := by
      unfold quic_checked_varint_hi_typed; rw [hg0]
      simp only [fdiv_pos_eq _ 64 (by omega), show ¬ ((128 + lo / 16777216) / 64 = 3) by omega, ↓reduceDIte, hhi0]
    have hlo_eq : quic_checked_varint_lo_typed enc wp = lo := by
      unfold quic_checked_varint_lo_typed; rw [hg0, hg1, hg2, hg3]
      simp only [fdiv_pos_eq _ 64 (by omega), fmod_pos_eq _ 64 (by omega),
                 show (128 + lo / 16777216) / 64 = 2 by omega,
                 show ¬ ((2 : Int) = 0) by omega, show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte]; omega
    have hnx : quic_checked_scan_varint_next_typed enc wp end_v strict = wp + 4 := by
      unfold quic_checked_scan_varint_next_typed
      simp only [hnot_bad, Bool.false_eq_true, ↓reduceDIte, show ¬ (wp = end_v) by omega]
      rw [hg0, hlo_eq]
      simp only [fdiv_pos_eq _ 64 (by omega), show (128 + lo / 16777216) / 64 = 2 by omega,
                 show ¬ ((2 : Int) = 0) by omega, show ¬ ((2 : Int) = 1) by omega,
                 show ¬ (end_v - wp < 4) by omega, ↓reduceDIte]
      have hnot_lt : (if _h : strict = true then decide (lo < 16384) else false) = false := by
        cases strict <;> simp only [Bool.false_eq_true, ↓reduceDIte, decide_eq_false_iff_not] <;> omega
      simp only [hnot_lt, Bool.false_eq_true, ↓reduceDIte]
    unfold quic_checked_quic_scan_varint_typed
    change (if _h : quic_checked_scan_varint_next_typed enc wp end_v strict < 0 then _ else _) = _
    rw [hnx, hhi_eq, hlo_eq, hsz]
    simp only [show ¬ (wp + 4 < 0) by omega, ↓reduceDIte]
  · have hv8 := (hcl.2.2.2.2.mp hsz).2; unfold u62Val at hv8
    rw [hsz] at hspan
    let o3 := quic_checked_put_u8_typed (quic_checked_put_u8_typed (quic_checked_put_u8_typed
      (quic_checked_put_u8_typed out wp (192 + hi / 16777216)) (wp + 1) (hi / 65536 % 256))
      (wp + 2) (hi / 256 % 256)) (wp + 3) (hi % 256)
    have ho3_len : aU8VecLenTyped o3 = aU8VecLenTyped out := by
      change aU8VecLenTyped (quic_checked_put_u8_typed _ _ _) = _; simp only [quic_put_len]
    have henc_eq : enc = quic_checked_put_u32be_typed o3 (wp + 4) lo := by
      change quic_checked_quic_encode_varint_u62_typed out wp hi lo = _
      unfold quic_checked_quic_encode_varint_u62_typed
      simp only [hsz, show ¬ ((8 : Int) = 0) by omega, show ¬ ((8 : Int) = 1) by omega,
                 show ¬ ((8 : Int) = 2) by omega, show ¬ ((8 : Int) = 4) by omega,
                 ↓reduceDIte, hspan, Bool.not_true, Bool.false_eq_true,
                 fdiv_pos_eq _ 16777216 (by omega), fdiv_pos_eq _ 65536 (by omega),
                 fdiv_pos_eq _ 256 (by omega), fmod_pos_eq _ 256 (by omega)]
      rfl
    have hg_u32 : quic_checked_get_u32be_typed enc (wp + 4) = lo := by
      rw [henc_eq]
      exact quic_get_put_u32be_roundtrip o3 (wp + 4) lo hr.2.2.1 hr.2.2.2
        (by rw [check_span_iff, ho3_len]; omega)
    have hg0 : quic_checked_get_u8_typed enc wp = 192 + hi / 16777216 := by
      rw [henc_eq, quic_put_u32be_ne o3 (wp + 4) lo wp (by omega) hwp (by rw [ho3_len]; omega) (by omega)]
      change quic_checked_get_u8_typed (quic_checked_put_u8_typed _ _ _) wp = _
      rw [quic_put_ne _ (wp + 3) wp _ (by omega) hwp (by simp only [quic_put_len]; omega) (by omega)]
      rw [quic_put_ne _ (wp + 2) wp _ (by omega) hwp (by simp only [quic_put_len]; omega) (by omega)]
      rw [quic_put_ne _ (wp + 1) wp _ (by omega) hwp (by simp only [quic_put_len]; omega) (by omega)]
      exact quic_put_same out wp _ hwp (by omega) (by omega) (by omega)
    have hg1 : quic_checked_get_u8_typed enc (wp + 1) = hi / 65536 % 256 := by
      rw [henc_eq, quic_put_u32be_ne o3 (wp + 4) lo (wp + 1) (by omega) (by omega) (by rw [ho3_len]; omega) (by omega)]
      change quic_checked_get_u8_typed (quic_checked_put_u8_typed _ _ _) (wp + 1) = _
      rw [quic_put_ne _ (wp + 3) (wp + 1) _ (by omega) (by omega) (by simp only [quic_put_len]; omega) (by omega)]
      rw [quic_put_ne _ (wp + 2) (wp + 1) _ (by omega) (by omega) (by simp only [quic_put_len]; omega) (by omega)]
      exact quic_put_same _ (wp + 1) _ (by omega) (by simp only [quic_put_len]; omega) (by omega) (by omega)
    have hg2 : quic_checked_get_u8_typed enc (wp + 2) = hi / 256 % 256 := by
      rw [henc_eq, quic_put_u32be_ne o3 (wp + 4) lo (wp + 2) (by omega) (by omega) (by rw [ho3_len]; omega) (by omega)]
      change quic_checked_get_u8_typed (quic_checked_put_u8_typed _ _ _) (wp + 2) = _
      rw [quic_put_ne _ (wp + 3) (wp + 2) _ (by omega) (by omega) (by simp only [quic_put_len]; omega) (by omega)]
      exact quic_put_same _ (wp + 2) _ (by omega) (by simp only [quic_put_len]; omega) (by omega) (by omega)
    have hg3 : quic_checked_get_u8_typed enc (wp + 3) = hi % 256 := by
      rw [henc_eq, quic_put_u32be_ne o3 (wp + 4) lo (wp + 3) (by omega) (by omega) (by rw [ho3_len]; omega) (by omega)]
      change quic_checked_get_u8_typed (quic_checked_put_u8_typed _ _ _) (wp + 3) = _
      exact quic_put_same _ (wp + 3) _ (by omega) (by simp only [quic_put_len]; omega) (by omega) (by omega)
    have hhi_eq : quic_checked_varint_hi_typed enc wp = hi := by
      unfold quic_checked_varint_hi_typed; rw [hg0, hg1, hg2, hg3]
      simp only [fdiv_pos_eq _ 64 (by omega), fmod_pos_eq _ 64 (by omega),
                 show (192 + hi / 16777216) / 64 = 3 by omega, ↓reduceDIte]; omega
    have hlo_eq : quic_checked_varint_lo_typed enc wp = lo := by
      unfold quic_checked_varint_lo_typed; rw [hg0, hg_u32]
      simp only [fdiv_pos_eq _ 64 (by omega), show (192 + hi / 16777216) / 64 = 3 by omega,
                 show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 1) by omega,
                 show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte]
    have hnx : quic_checked_scan_varint_next_typed enc wp end_v strict = wp + 8 := by
      unfold quic_checked_scan_varint_next_typed
      simp only [hnot_bad, Bool.false_eq_true, ↓reduceDIte, show ¬ (wp = end_v) by omega]
      rw [hg0, hhi_eq, hlo_eq]
      simp only [fdiv_pos_eq _ 64 (by omega), show (192 + hi / 16777216) / 64 = 3 by omega,
                 show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 1) by omega,
                 show ¬ ((3 : Int) = 2) by omega, show ¬ (end_v - wp < 8) by omega, ↓reduceDIte]
      have hnot_lt : (if _h : strict = true then (if _h : hi = 0 then decide (lo < 1073741824) else false) else false) = false := by
        cases strict
        · rfl
        · by_cases hh : hi = 0
          · simp only [hh, ↓reduceDIte, decide_eq_false_iff_not]; omega
          · simp only [hh, ↓reduceDIte]
      simp only [hnot_lt, Bool.false_eq_true, ↓reduceDIte]
    unfold quic_checked_quic_scan_varint_typed
    change (if _h : quic_checked_scan_varint_next_typed enc wp end_v strict < 0 then _ else _) = _
    rw [hnx, hhi_eq, hlo_eq, hsz]
    simp only [show ¬ (wp + 8 < 0) by omega, ↓reduceDIte]

theorem quic_scan_varint_strict_rejects_nonminimal (buf : List Int) (pos end_v : Int)
    (hpos : 0 ≤ pos) (hend : end_v ≤ aU8VecLenTyped buf) (hlt : pos < end_v)
    (hnm :
      ((quic_checked_get_u8_typed buf pos / 64 = 1 ∧ 2 ≤ end_v - pos ∧
        quic_checked_varint_lo_typed buf pos < 64) ∨
       (quic_checked_get_u8_typed buf pos / 64 = 2 ∧ 4 ≤ end_v - pos ∧
        quic_checked_varint_lo_typed buf pos < 16384) ∨
       (quic_checked_get_u8_typed buf pos / 64 = 3 ∧ 8 ≤ end_v - pos ∧
        quic_checked_varint_hi_typed buf pos = 0 ∧
        quic_checked_varint_lo_typed buf pos < 1073741824))) :
    quic_checked_quic_scan_varint_typed buf pos end_v true =
      QuicCheckedQuicvarintres.quic_checked_quicvarintres 0 0 (-1) (-3) := by
  have hnot_bad : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
      (decide (end_v > aU8VecLenTyped buf))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hnx : quic_checked_scan_varint_next_typed buf pos end_v true = -3 := by
    unfold quic_checked_scan_varint_next_typed
    simp only [hnot_bad, Bool.false_eq_true, ↓reduceDIte, show ¬ (pos = end_v) by omega]
    simp only [fdiv_pos_eq _ 64 (by omega)]
    rcases hnm with ⟨ht, hrem, hlo⟩ | ⟨ht, hrem, hlo⟩ | ⟨ht, hrem, hhi, hlo⟩
    · simp only [ht, show ¬ ((1 : Int) = 0) by omega, ↓reduceDIte, show ¬ (end_v - pos < 2) by omega,
                 show decide (quic_checked_varint_lo_typed buf pos < 64) = true by
                   simp only [decide_eq_true_eq]; exact hlo]
    · simp only [ht, show ¬ ((2 : Int) = 0) by omega, show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte,
                 show ¬ (end_v - pos < 4) by omega,
                 show decide (quic_checked_varint_lo_typed buf pos < 16384) = true by
                   simp only [decide_eq_true_eq]; exact hlo]
    · simp only [ht, show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 1) by omega,
                 show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte, show ¬ (end_v - pos < 8) by omega, hhi,
                 show decide (quic_checked_varint_lo_typed buf pos < 1073741824) = true by
                   simp only [decide_eq_true_eq]; exact hlo]
  unfold quic_checked_quic_scan_varint_typed
  rw [hnx]
  simp only [show (-3 : Int) < 0 by omega, ↓reduceDIte]

theorem quic_scan_varint_bounds_and_aRet61 (buf : List Int) (pos end_v : Int) (strict : Bool)
    (hok : 0 ≤ quic_checked_scan_varint_next_typed buf pos end_v strict) :
    let nx := quic_checked_scan_varint_next_typed buf pos end_v strict
    let hi := quic_checked_varint_hi_typed buf pos
    let lo := quic_checked_varint_lo_typed buf pos
    0 ≤ pos ∧ pos < nx ∧ nx ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf ∧
    (nx = pos + 1 ∨ nx = pos + 2 ∨ nx = pos + 4 ∨ nx = pos + 8) ∧
    quic_checked_quic_u62_valid_p_typed hi lo = true ∧
    aRet61 (AVal.int hi) = AVal.int hi ∧
    aRet61 (AVal.int lo) = AVal.int lo := by
  have hv := varint_hi_lo_valid buf pos
  have hr := (quic_u62_valid_iff _ _).mp hv
  have hmain : 0 ≤ pos ∧ pos < quic_checked_scan_varint_next_typed buf pos end_v strict ∧
      quic_checked_scan_varint_next_typed buf pos end_v strict ≤ end_v ∧
      end_v ≤ aU8VecLenTyped buf ∧
      (quic_checked_scan_varint_next_typed buf pos end_v strict = pos + 1 ∨
       quic_checked_scan_varint_next_typed buf pos end_v strict = pos + 2 ∨
       quic_checked_scan_varint_next_typed buf pos end_v strict = pos + 4 ∨
       quic_checked_scan_varint_next_typed buf pos end_v strict = pos + 8) := by
    unfold quic_checked_scan_varint_next_typed at hok ⊢
    by_cases hbad : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
        (decide (end_v > aU8VecLenTyped buf))) = true
    · simp only [hbad, ↓reduceDIte] at hok; omega
    · have hbadf : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
          (decide (end_v > aU8VecLenTyped buf))) = false := Bool.eq_false_iff.mpr hbad
      simp only [hbadf, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
      have hbd : 0 ≤ pos ∧ 0 ≤ end_v ∧ pos ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at hbadf; omega
      by_cases heq : pos = end_v
      · simp only [heq, ↓reduceDIte] at hok; omega
      · simp only [heq, ↓reduceDIte] at hok ⊢
        by_cases ht0 : (quic_checked_get_u8_typed buf pos).fdiv 64 = 0
        · simp only [ht0, ↓reduceDIte] at hok ⊢
          exact ⟨by omega, by omega, by omega, by omega, Or.inl trivial⟩
        · simp only [ht0, ↓reduceDIte] at hok ⊢
          by_cases ht1 : (quic_checked_get_u8_typed buf pos).fdiv 64 = 1
          · simp only [ht1, ↓reduceDIte] at hok ⊢
            by_cases hr2 : end_v - pos < 2
            · simp only [hr2, ↓reduceDIte] at hok; omega
            · simp only [hr2, ↓reduceDIte] at hok ⊢
              by_cases hnm : (if _h : strict = true then decide (quic_checked_varint_lo_typed buf pos < 64) else false) = true
              · simp only [hnm, ↓reduceDIte] at hok; omega
              · simp only [hnm, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
                exact ⟨by omega, by omega, by omega, by omega, Or.inr (Or.inl trivial)⟩
          · simp only [ht1, ↓reduceDIte] at hok ⊢
            by_cases ht2 : (quic_checked_get_u8_typed buf pos).fdiv 64 = 2
            · simp only [ht2, ↓reduceDIte] at hok ⊢
              by_cases hr4 : end_v - pos < 4
              · simp only [hr4, ↓reduceDIte] at hok; omega
              · simp only [hr4, ↓reduceDIte] at hok ⊢
                by_cases hnm : (if _h : strict = true then decide (quic_checked_varint_lo_typed buf pos < 16384) else false) = true
                · simp only [hnm, ↓reduceDIte] at hok; omega
                · simp only [hnm, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
                  exact ⟨by omega, by omega, by omega, by omega, Or.inr (Or.inr (Or.inl trivial))⟩
            · simp only [ht2, ↓reduceDIte] at hok ⊢
              by_cases hr8 : end_v - pos < 8
              · simp only [hr8, ↓reduceDIte] at hok; omega
              · simp only [hr8, ↓reduceDIte] at hok ⊢
                by_cases hnm : (if _h : strict = true then (if _h : quic_checked_varint_hi_typed buf pos = 0 then decide (quic_checked_varint_lo_typed buf pos < 1073741824) else false) else false) = true
                · simp only [hnm, ↓reduceDIte] at hok; omega
                · simp only [hnm, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
                  exact ⟨by omega, by omega, by omega, by omega, Or.inr (Or.inr (Or.inr trivial))⟩
  dsimp only
  exact ⟨hmain.1, hmain.2.1, hmain.2.2.1, hmain.2.2.2.1, hmain.2.2.2.2, hv,
         aRet61_of_bounds (by omega) (by omega), aRet61_of_bounds (by omega) (by omega)⟩

theorem quic_scan_varint_rejects_invalid_and_truncated (buf : List Int) (pos end_v : Int) (strict : Bool) :
    ((pos < 0 ∨ end_v < 0 ∨ pos > end_v ∨ end_v > aU8VecLenTyped buf) →
      quic_checked_scan_varint_next_typed buf pos end_v strict = -1) ∧
    (0 ≤ pos ∧ pos = end_v ∧ end_v ≤ aU8VecLenTyped buf →
      quic_checked_scan_varint_next_typed buf pos end_v strict = -2) := by
  constructor
  · intro hbad
    unfold quic_checked_scan_varint_next_typed
    have hb : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
        (decide (end_v > aU8VecLenTyped buf))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hb, ↓reduceDIte]
  · intro ⟨h0, heq, hlen⟩
    unfold quic_checked_scan_varint_next_typed
    have hnb : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
        (decide (end_v > aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hnb, Bool.false_eq_true, ↓reduceDIte]
    simp only [heq, ↓reduceDIte]

/-! ## Section 3: RFC 9000 §17 Long & Short Headers & RFC 3629 UTF-8 -/

theorem quic_long_pkt_type_v1_v2 (ver raw : Int) :
    (ver ≠ 1798521807 → quic_checked_quic_long_pkt_type_typed ver raw = raw) ∧
    (ver = 1798521807 →
      (raw = 1 → quic_checked_quic_long_pkt_type_typed ver raw = 0) ∧
      (raw = 2 → quic_checked_quic_long_pkt_type_typed ver raw = 1) ∧
      (raw = 3 → quic_checked_quic_long_pkt_type_typed ver raw = 2) ∧
      (raw = 0 → quic_checked_quic_long_pkt_type_typed ver raw = 3)) := by
  unfold quic_checked_quic_long_pkt_type_typed
  refine ⟨fun hne => by simp only [hne, ↓reduceDIte], fun heq => ?_⟩
  simp only [heq, ↓reduceDIte]
  refine ⟨fun h => by simp [h], fun h => by simp [h], fun h => by simp [h], fun h => by simp [h]⟩

theorem quic_validate_short_hdr_exact (buf : List Int) (pos n dcid_len : Int) :
    ((pos < 0 ∨ n ≤ 0 ∨ quic_checked_check_span_typed (aU8VecLenTyped buf) pos n = false) →
      quic_checked_quic_validate_short_hdr_typed buf pos n dcid_len = -1) ∧
    (0 ≤ pos ∧ 0 < n ∧ quic_checked_check_span_typed (aU8VecLenTyped buf) pos n = true →
      ((dcid_len < 0 ∨ dcid_len > 20) →
        quic_checked_quic_validate_short_hdr_typed buf pos n dcid_len = -6) ∧
      (0 ≤ dcid_len ∧ dcid_len ≤ 20 ∧ n < dcid_len + 2 →
        quic_checked_quic_validate_short_hdr_typed buf pos n dcid_len = -2) ∧
      (0 ≤ dcid_len ∧ dcid_len ≤ 20 ∧ dcid_len + 2 ≤ n ∧ quic_checked_get_u8_typed buf pos ≥ 128 →
        quic_checked_quic_validate_short_hdr_typed buf pos n dcid_len = -4) ∧
      (0 ≤ dcid_len ∧ dcid_len ≤ 20 ∧ dcid_len + 2 ≤ n ∧ quic_checked_get_u8_typed buf pos < 128 ∧
       (quic_checked_get_u8_typed buf pos / 64) % 2 ≠ 1 →
        quic_checked_quic_validate_short_hdr_typed buf pos n dcid_len = -5) ∧
      (0 ≤ dcid_len ∧ dcid_len ≤ 20 ∧ dcid_len + 2 ≤ n ∧ quic_checked_get_u8_typed buf pos < 128 ∧
       (quic_checked_get_u8_typed buf pos / 64) % 2 = 1 →
        quic_checked_quic_validate_short_hdr_typed buf pos n dcid_len = pos + 1 + dcid_len)) := by
  constructor
  · intro hbad
    unfold quic_checked_quic_validate_short_hdr_typed
    rcases hbad with h1 | h2 | h3
    · simp only [h1, ↓reduceDIte]
    · by_cases hp : pos < 0
      · simp only [hp, ↓reduceDIte]
      · simp only [hp, h2, ↓reduceDIte]
    · by_cases hp : pos < 0
      · simp only [hp, ↓reduceDIte]
      · by_cases hn : n ≤ 0
        · simp only [hp, hn, ↓reduceDIte]
        · simp only [hp, hn, h3, Bool.not_false, ↓reduceDIte]
  · intro ⟨hpos, hn, hspan⟩
    have hnot_bad : (if _h : pos < 0 then true else
        if _h : n ≤ 0 then true else !(quic_checked_check_span_typed (aU8VecLenTyped buf) pos n)) = false := by
      simp only [show ¬ (pos < 0) by omega, show ¬ (n ≤ 0) by omega, hspan, Bool.not_true, ↓reduceDIte]
    refine ⟨?_, ?_, ?_, ?_, ?_⟩
    · intro hd; unfold quic_checked_quic_validate_short_hdr_typed
      simp only [hnot_bad, Bool.false_eq_true, ↓reduceDIte]
      have hdo : (decide (dcid_len < 0) || decide (dcid_len > 20)) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [hdo, ↓reduceDIte]
    · intro ⟨hd0, hd1, htr⟩; unfold quic_checked_quic_validate_short_hdr_typed
      have hdo : (decide (dcid_len < 0) || decide (dcid_len > 20)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hnot_bad, hdo, Bool.false_eq_true, htr, ↓reduceDIte]
    · intro ⟨hd0, hd1, htr, hb0⟩; unfold quic_checked_quic_validate_short_hdr_typed
      have hdo : (decide (dcid_len < 0) || decide (dcid_len > 20)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hnot_bad, hdo, Bool.false_eq_true, show ¬ (n < dcid_len + 2) by omega, hb0, ↓reduceDIte]
    · intro ⟨hd0, hd1, htr, hb0, hfix⟩; unfold quic_checked_quic_validate_short_hdr_typed
      have hdo : (decide (dcid_len < 0) || decide (dcid_len > 20)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hnot_bad, hdo, Bool.false_eq_true, show ¬ (n < dcid_len + 2) by omega,
                 show ¬ (quic_checked_get_u8_typed buf pos ≥ 128) by omega,
                 fdiv_pos_eq _ 64 (by omega), fmod_pos_eq _ 2 (by omega), ↓reduceDIte]
      have hnf : (!decide ((quic_checked_get_u8_typed buf pos / 64) % 2 = 1)) = true := by
        simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hfix
      simp only [hnf, ↓reduceDIte]
    · intro ⟨hd0, hd1, htr, hb0, hfix⟩; unfold quic_checked_quic_validate_short_hdr_typed
      have hdo : (decide (dcid_len < 0) || decide (dcid_len > 20)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hnot_bad, hdo, Bool.false_eq_true, show ¬ (n < dcid_len + 2) by omega,
                 show ¬ (quic_checked_get_u8_typed buf pos ≥ 128) by omega,
                 fdiv_pos_eq _ 64 (by omega), fmod_pos_eq _ 2 (by omega), hfix,
                 decide_true, Bool.not_true, ↓reduceDIte]; omega

theorem quic_validate_long_hdr_rejects_form_fixed_cid (buf : List Int) (pos end_v : Int) :
    ((pos < 0 ∨ end_v < 0 ∨ pos > end_v ∨ end_v > aU8VecLenTyped buf) →
      quic_checked_quic_validate_long_hdr_typed buf pos end_v = quic_checked_long_hdr_err_typed (-1)) ∧
    (0 ≤ pos ∧ pos ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf ∧ end_v - pos < 6 →
      quic_checked_quic_validate_long_hdr_typed buf pos end_v = quic_checked_long_hdr_err_typed (-2)) ∧
    (0 ≤ pos ∧ pos + 6 ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf →
      let b0 := quic_checked_get_u8_typed buf pos
      let ver := quic_checked_get_u32be_typed buf (pos + 1)
      let dlen := quic_checked_get_u8_typed buf (pos + 5)
      (b0 < 128 →
        quic_checked_quic_validate_long_hdr_typed buf pos end_v = quic_checked_long_hdr_err_typed (-4)) ∧
      (b0 ≥ 128 ∧ (ver = 1 ∨ ver = 1798521807) ∧ (b0 / 64) % 2 ≠ 1 →
        quic_checked_quic_validate_long_hdr_typed buf pos end_v = quic_checked_long_hdr_err_typed (-5)) ∧
      (b0 ≥ 128 ∧ (ver = 1 ∨ ver = 1798521807) ∧ (b0 / 64) % 2 = 1 ∧ dlen > 20 →
        quic_checked_quic_validate_long_hdr_typed buf pos end_v = quic_checked_long_hdr_err_typed (-6)) ∧
      (b0 ≥ 128 ∧ (ver = 1 ∨ ver = 1798521807) ∧ (b0 / 64) % 2 = 1 ∧ dlen ≤ 20 ∧ dlen + 1 ≤ end_v - (pos + 6) ∧
       quic_checked_get_u8_typed buf (pos + 6 + dlen) > 20 →
        quic_checked_quic_validate_long_hdr_typed buf pos end_v = quic_checked_long_hdr_err_typed (-6))) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hbad; unfold quic_checked_quic_validate_long_hdr_typed
    have hb : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
        (decide (end_v > aU8VecLenTyped buf))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hb, ↓reduceDIte]
  · intro ⟨h0, hle, hlen, htr⟩; unfold quic_checked_quic_validate_long_hdr_typed
    have hnb : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
        (decide (end_v > aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hnb, Bool.false_eq_true, htr, ↓reduceDIte]
  · intro ⟨h0, h6, hlen⟩
    have hnb : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
        (decide (end_v > aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hge6 : ¬ (end_v - pos < 6) := by omega
    dsimp only
    refine ⟨?_, ?_, ?_, ?_⟩
    · intro hb0; unfold quic_checked_quic_validate_long_hdr_typed
      simp only [hnb, Bool.false_eq_true, hge6, hb0, ↓reduceDIte]
    · intro ⟨hb0, hver, hfix⟩; unfold quic_checked_quic_validate_long_hdr_typed
      have hv0 : quic_checked_get_u32be_typed buf (pos + 1) ≠ 0 := by omega
      have hsup : ((!decide (quic_checked_get_u32be_typed buf (pos + 1) = 1)) &&
                   (!decide (quic_checked_get_u32be_typed buf (pos + 1) = 1798521807))) = false := by
        rcases hver with h | h <;> (rw [h]; decide)
      simp only [hnb, Bool.false_eq_true, hge6, show ¬ (quic_checked_get_u8_typed buf pos < 128) by omega,
                 hv0, hsup, fdiv_pos_eq _ 64 (by omega), fmod_pos_eq _ 2 (by omega), ↓reduceDIte]
      have hnf : (!decide ((quic_checked_get_u8_typed buf pos / 64) % 2 = 1)) = true := by
        simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hfix
      simp only [hnf, ↓reduceDIte]
    · intro ⟨hb0, hver, hfix, hd20⟩; unfold quic_checked_quic_validate_long_hdr_typed
      have hv0 : quic_checked_get_u32be_typed buf (pos + 1) ≠ 0 := by omega
      have hsup : ((!decide (quic_checked_get_u32be_typed buf (pos + 1) = 1)) &&
                   (!decide (quic_checked_get_u32be_typed buf (pos + 1) = 1798521807))) = false := by
        rcases hver with h | h <;> (rw [h]; decide)
      simp only [hnb, Bool.false_eq_true, hge6, show ¬ (quic_checked_get_u8_typed buf pos < 128) by omega,
                 hv0, hsup, fdiv_pos_eq _ 64 (by omega), fmod_pos_eq _ 2 (by omega), hfix,
                 decide_true, Bool.not_true, hd20, ↓reduceDIte]
    · intro ⟨hb0, hver, hfix, hd20, hroom, hs20⟩; unfold quic_checked_quic_validate_long_hdr_typed
      have hv0 : quic_checked_get_u32be_typed buf (pos + 1) ≠ 0 := by omega
      have hsup : ((!decide (quic_checked_get_u32be_typed buf (pos + 1) = 1)) &&
                   (!decide (quic_checked_get_u32be_typed buf (pos + 1) = 1798521807))) = false := by
        rcases hver with h | h <;> (rw [h]; decide)
      simp only [hnb, Bool.false_eq_true, hge6, show ¬ (quic_checked_get_u8_typed buf pos < 128) by omega,
                 hv0, hsup, fdiv_pos_eq _ 64 (by omega), fmod_pos_eq _ 2 (by omega), hfix,
                 decide_true, Bool.not_true, show ¬ (quic_checked_get_u8_typed buf (pos + 5) > 20) by omega,
                 show ¬ (quic_checked_get_u8_typed buf (pos + 5) + 1 > end_v - (pos + 6)) by omega,
                 hs20, ↓reduceDIte]

theorem quic_validate_long_hdr_rejects_unsupported_version (buf : List Int) (pos end_v : Int)
    (h0 : 0 ≤ pos) (h6 : pos + 6 ≤ end_v) (hlen : end_v ≤ aU8VecLenTyped buf)
    (hb0 : quic_checked_get_u8_typed buf pos ≥ 128)
    (hv0 : quic_checked_get_u32be_typed buf (pos + 1) ≠ 0)
    (hv1 : quic_checked_get_u32be_typed buf (pos + 1) ≠ 1)
    (hv2 : quic_checked_get_u32be_typed buf (pos + 1) ≠ 1798521807) :
    quic_checked_quic_validate_long_hdr_typed buf pos end_v = quic_checked_long_hdr_err_typed (-14) := by
  have hnb : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
      (decide (end_v > aU8VecLenTyped buf))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hunsup : ((!decide (quic_checked_get_u32be_typed buf (pos + 1) = 1)) &&
                 (!decide (quic_checked_get_u32be_typed buf (pos + 1) = 1798521807))) = true := by
    simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; exact ⟨hv1, hv2⟩
  unfold quic_checked_quic_validate_long_hdr_typed
  simp only [hnb, Bool.false_eq_true, show ¬ (end_v - pos < 6) by omega,
             show ¬ (quic_checked_get_u8_typed buf pos < 128) by omega, hv0, hunsup, ↓reduceDIte]

theorem quic_validate_long_hdr_vn_exact (buf : List Int) (pos end_v : Int)
    (h0 : 0 ≤ pos) (h6 : pos + 6 ≤ end_v) (hlen : end_v ≤ aU8VecLenTyped buf)
    (hb0 : quic_checked_get_u8_typed buf pos ≥ 128)
    (hver : quic_checked_get_u32be_typed buf (pos + 1) = 0)
    (hd_room : quic_checked_get_u8_typed buf (pos + 5) + 1 ≤ end_v - (pos + 6))
    (hs_room : quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5)) ≤
               end_v - (pos + 6 + quic_checked_get_u8_typed buf (pos + 5) + 1)) :
    let dlen := quic_checked_get_u8_typed buf (pos + 5)
    let slen := quic_checked_get_u8_typed buf (pos + 6 + dlen)
    let after := pos + 6 + dlen + 1 + slen
    let rem := end_v - after
    ((rem < 4 ∨ rem % 4 ≠ 0) →
      quic_checked_quic_validate_long_hdr_typed buf pos end_v = quic_checked_long_hdr_err_typed (-2)) ∧
    (4 ≤ rem ∧ rem % 4 = 0 →
      quic_checked_quic_validate_long_hdr_typed buf pos end_v =
        QuicCheckedQuiclonghdrres.quic_checked_quiclonghdrres
          0 4 (pos + 6) dlen (pos + 6 + dlen + 1) slen (-1) 0 after rem end_v 0) := by
  have hnb : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
      (decide (end_v > aU8VecLenTyped buf))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  dsimp only
  constructor
  · intro hbad; unfold quic_checked_quic_validate_long_hdr_typed
    simp only [hnb, Bool.false_eq_true, show ¬ (end_v - pos < 6) by omega,
               show ¬ (quic_checked_get_u8_typed buf pos < 128) by omega, hver,
               show ¬ (quic_checked_get_u8_typed buf (pos + 5) + 1 > end_v - (pos + 6)) by omega,
               show ¬ (quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5)) >
                       end_v - (pos + 6 + quic_checked_get_u8_typed buf (pos + 5) + 1)) by omega,
               fmod_pos_eq _ 4 (by omega), ↓reduceDIte]
    have hcond : (decide (end_v - (pos + 6 + quic_checked_get_u8_typed buf (pos + 5) + 1 +
        quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5))) < 4) ||
      !decide ((end_v - (pos + 6 + quic_checked_get_u8_typed buf (pos + 5) + 1 +
        quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5)))) % 4 = 0)) = true := by
      simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]; omega
    simp only [hcond, ↓reduceDIte]
  · intro ⟨h4, hm4⟩; unfold quic_checked_quic_validate_long_hdr_typed
    simp only [hnb, Bool.false_eq_true, show ¬ (end_v - pos < 6) by omega,
               show ¬ (quic_checked_get_u8_typed buf pos < 128) by omega, hver,
               show ¬ (quic_checked_get_u8_typed buf (pos + 5) + 1 > end_v - (pos + 6)) by omega,
               show ¬ (quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5)) >
                       end_v - (pos + 6 + quic_checked_get_u8_typed buf (pos + 5) + 1)) by omega,
               fmod_pos_eq _ 4 (by omega), ↓reduceDIte]
    have hcond : (decide (end_v - (pos + 6 + quic_checked_get_u8_typed buf (pos + 5) + 1 +
        quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5))) < 4) ||
      !decide ((end_v - (pos + 6 + quic_checked_get_u8_typed buf (pos + 5) + 1 +
        quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5)))) % 4 = 0)) = false := by
      simp only [Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not, decide_eq_true_eq]; omega
    simp only [hcond, Bool.false_eq_true, ↓reduceDIte]

theorem quic_validate_long_hdr_retry_min_tag (buf : List Int) (pos end_v : Int)
    (h0 : 0 ≤ pos) (h6 : pos + 6 ≤ end_v) (hlen : end_v ≤ aU8VecLenTyped buf)
    (hb0 : quic_checked_get_u8_typed buf pos ≥ 128)
    (hver : quic_checked_get_u32be_typed buf (pos + 1) = 1 ∨
            quic_checked_get_u32be_typed buf (pos + 1) = 1798521807)
    (hfix : (quic_checked_get_u8_typed buf pos / 64) % 2 = 1)
    (hd20 : quic_checked_get_u8_typed buf (pos + 5) ≤ 20)
    (hd_room : quic_checked_get_u8_typed buf (pos + 5) + 1 ≤ end_v - (pos + 6))
    (hs20 : quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5)) ≤ 20)
    (hs_room : quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5)) ≤
               end_v - (pos + 6 + quic_checked_get_u8_typed buf (pos + 5) + 1))
    (hretry : quic_checked_quic_long_pkt_type_typed
      (quic_checked_get_u32be_typed buf (pos + 1))
      ((quic_checked_get_u8_typed buf pos / 16) % 4) = 3) :
    let dlen := quic_checked_get_u8_typed buf (pos + 5)
    let slen := quic_checked_get_u8_typed buf (pos + 6 + dlen)
    let after := pos + 6 + dlen + 1 + slen
    let rem := end_v - after
    (rem < 17 →
      quic_checked_quic_validate_long_hdr_typed buf pos end_v = quic_checked_long_hdr_err_typed (-2)) ∧
    (17 ≤ rem →
      quic_checked_quic_validate_long_hdr_typed buf pos end_v =
        QuicCheckedQuiclonghdrres.quic_checked_quiclonghdrres
          (quic_checked_get_u32be_typed buf (pos + 1)) 3
          (pos + 6) dlen (pos + 6 + dlen + 1) slen after (rem - 16) (after + (rem - 16)) 16 end_v 0) := by
  have hnb : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
      (decide (end_v > aU8VecLenTyped buf))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hv0 : quic_checked_get_u32be_typed buf (pos + 1) ≠ 0 := by omega
  have hsup : ((!decide (quic_checked_get_u32be_typed buf (pos + 1) = 1)) &&
               (!decide (quic_checked_get_u32be_typed buf (pos + 1) = 1798521807))) = false := by
    rcases hver with h | h <;> (rw [h]; decide)
  dsimp only
  constructor
  · intro h17; unfold quic_checked_quic_validate_long_hdr_typed
    simp only [hnb, Bool.false_eq_true, show ¬ (end_v - pos < 6) by omega,
               show ¬ (quic_checked_get_u8_typed buf pos < 128) by omega, hv0, hsup,
               fdiv_pos_eq _ 64 (by omega), fmod_pos_eq _ 2 (by omega), hfix, decide_true, Bool.not_true,
               show ¬ (quic_checked_get_u8_typed buf (pos + 5) > 20) by omega,
               show ¬ (quic_checked_get_u8_typed buf (pos + 5) + 1 > end_v - (pos + 6)) by omega,
               show ¬ (quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5)) > 20) by omega,
               show ¬ (quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5)) >
                       end_v - (pos + 6 + quic_checked_get_u8_typed buf (pos + 5) + 1)) by omega,
               fdiv_pos_eq _ 16 (by omega), fmod_pos_eq _ 4 (by omega), hretry, h17, ↓reduceDIte]
  · intro h17; unfold quic_checked_quic_validate_long_hdr_typed
    simp only [hnb, Bool.false_eq_true, show ¬ (end_v - pos < 6) by omega,
               show ¬ (quic_checked_get_u8_typed buf pos < 128) by omega, hv0, hsup,
               fdiv_pos_eq _ 64 (by omega), fmod_pos_eq _ 2 (by omega), hfix, decide_true, Bool.not_true,
               show ¬ (quic_checked_get_u8_typed buf (pos + 5) > 20) by omega,
               show ¬ (quic_checked_get_u8_typed buf (pos + 5) + 1 > end_v - (pos + 6)) by omega,
               show ¬ (quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5)) > 20) by omega,
               show ¬ (quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5)) >
                       end_v - (pos + 6 + quic_checked_get_u8_typed buf (pos + 5) + 1)) by omega,
               fdiv_pos_eq _ 16 (by omega), fmod_pos_eq _ 4 (by omega), hretry,
               show ¬ (end_v - (pos + 6 + quic_checked_get_u8_typed buf (pos + 5) + 1 +
                       quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5))) < 17) by omega,
               ↓reduceDIte]

theorem quic_validate_long_hdr_ok_bounds (buf : List Int) (pos end_v : Int)
    (ver ptype dpos dlen spos slen tpos tlen ppos plen nx : Int)
    (hok : quic_checked_quic_validate_long_hdr_typed buf pos end_v =
      QuicCheckedQuiclonghdrres.quic_checked_quiclonghdrres
        ver ptype dpos dlen spos slen tpos tlen ppos plen nx 0) :
    0 ≤ pos ∧ pos + 6 = dpos ∧ 0 ≤ dlen ∧ dpos + dlen + 1 = spos ∧
    0 ≤ slen ∧ spos + slen ≤ ppos ∧ 1 ≤ plen ∧ ppos + plen = nx ∧
    nx ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf ∧
    (ver = 0 ∨ ver = 1 ∨ ver = 1798521807) ∧
    (ptype = 3 → 1 ≤ tlen) ∧
    (ver ≠ 0 → dlen ≤ 20 ∧ slen ≤ 20) := by
  have hd_b := quic_get_bounds buf (pos + 5)
  have hs_b := quic_get_bounds buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5))
  unfold quic_checked_quic_validate_long_hdr_typed at hok
  by_cases hbad : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
      (decide (end_v > aU8VecLenTyped buf))) = true
  · simp only [hbad, ↓reduceDIte, quic_checked_long_hdr_err_typed] at hok; cases hok
  · have hnb := Bool.eq_false_iff.mpr hbad
    have hbd : 0 ≤ pos ∧ 0 ≤ end_v ∧ pos ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at hnb; omega
    simp only [hnb, Bool.false_eq_true, ↓reduceDIte] at hok
    by_cases h6 : end_v - pos < 6
    · simp only [h6, ↓reduceDIte, quic_checked_long_hdr_err_typed] at hok; cases hok
    · simp only [h6, ↓reduceDIte] at hok
      by_cases hb0 : quic_checked_get_u8_typed buf pos < 128
      · simp only [hb0, ↓reduceDIte, quic_checked_long_hdr_err_typed] at hok; cases hok
      · simp only [hb0, ↓reduceDIte] at hok
        by_cases hv0 : quic_checked_get_u32be_typed buf (pos + 1) = 0
        · simp only [hv0, ↓reduceDIte] at hok
          by_cases hdr : quic_checked_get_u8_typed buf (pos + 5) + 1 > end_v - (pos + 6)
          · simp only [hdr, ↓reduceDIte, quic_checked_long_hdr_err_typed] at hok; cases hok
          · simp only [hdr, ↓reduceDIte] at hok
            by_cases hsr : quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5)) >
                end_v - (pos + 6 + quic_checked_get_u8_typed buf (pos + 5) + 1)
            · simp only [hsr, ↓reduceDIte, quic_checked_long_hdr_err_typed] at hok; cases hok
            · simp only [hsr, ↓reduceDIte] at hok
              split at hok
              · unfold quic_checked_long_hdr_err_typed at hok; cases hok
              · rename_i hvn_ok
                have hrem4 : 4 ≤ end_v - (pos + 6 + quic_checked_get_u8_typed buf (pos + 5) + 1 +
                    quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5))) := by
                  simp only [Bool.or_eq_true, decide_eq_true_eq] at hvn_ok; omega
                cases hok
                refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, Or.inl rfl, fun h => by omega, fun h => False.elim (h rfl)⟩
        · simp only [hv0, ↓reduceDIte] at hok
          by_cases hunsup : ((!decide (quic_checked_get_u32be_typed buf (pos + 1) = 1)) &&
                             (!decide (quic_checked_get_u32be_typed buf (pos + 1) = 1798521807))) = true
          · simp only [hunsup, ↓reduceDIte, quic_checked_long_hdr_err_typed] at hok; cases hok
          · have hsup_v : quic_checked_get_u32be_typed buf (pos + 1) = 1 ∨
                          quic_checked_get_u32be_typed buf (pos + 1) = 1798521807 := by
              have hf := Bool.eq_false_iff.mpr hunsup
              simp only [Bool.and_eq_false_iff, Bool.not_eq_false', decide_eq_true_eq] at hf
              exact hf
            simp only [Bool.eq_false_iff.mpr hunsup, Bool.false_eq_true, ↓reduceDIte] at hok
            by_cases hfix : (!decide (((quic_checked_get_u8_typed buf pos).fdiv 64).fmod 2 = 1)) = true
            · simp only [hfix, ↓reduceDIte, quic_checked_long_hdr_err_typed] at hok; cases hok
            · simp only [hfix, ↓reduceDIte] at hok
              by_cases hd20 : quic_checked_get_u8_typed buf (pos + 5) > 20
              · simp only [hd20, ↓reduceDIte, quic_checked_long_hdr_err_typed] at hok; cases hok
              · simp only [hd20, ↓reduceDIte] at hok
                by_cases hdr : quic_checked_get_u8_typed buf (pos + 5) + 1 > end_v - (pos + 6)
                · simp only [hdr, ↓reduceDIte, quic_checked_long_hdr_err_typed] at hok; cases hok
                · simp only [hdr, ↓reduceDIte] at hok
                  by_cases hs20 : quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5)) > 20
                  · simp only [hs20, ↓reduceDIte, quic_checked_long_hdr_err_typed] at hok; cases hok
                  · simp only [hs20, ↓reduceDIte] at hok
                    by_cases hsr : quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5)) >
                        end_v - (pos + 6 + quic_checked_get_u8_typed buf (pos + 5) + 1)
                    · simp only [hsr, ↓reduceDIte, quic_checked_long_hdr_err_typed] at hok; cases hok
                    · simp only [hsr, ↓reduceDIte] at hok
                      let after := pos + 6 + quic_checked_get_u8_typed buf (pos + 5) + 1 +
                          quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5))
                      by_cases hpt3 : quic_checked_quic_long_pkt_type_typed (quic_checked_get_u32be_typed buf (pos + 1))
                          (((quic_checked_get_u8_typed buf pos).fdiv 16).fmod 4) = 3
                      · simp only [hpt3, ↓reduceDIte] at hok
                        by_cases hrem17 : end_v - after < 17
                        · simp only [after] at hrem17
                          simp only [hrem17, ↓reduceDIte, quic_checked_long_hdr_err_typed] at hok; cases hok
                        · simp only [after] at hrem17
                          simp only [hrem17, ↓reduceDIte] at hok
                          cases hok
                          refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, Or.inr hsup_v, fun _ => by omega, fun _ => ⟨by omega, by omega⟩⟩
                      · simp only [hpt3, ↓reduceDIte] at hok
                        by_cases hpt0 : quic_checked_quic_long_pkt_type_typed (quic_checked_get_u32be_typed buf (pos + 1))
                            (((quic_checked_get_u8_typed buf pos).fdiv 16).fmod 4) = 0
                        · simp only [hpt0, ↓reduceDIte] at hok
                          by_cases htneg : quic_checked_scan_varint_next_typed buf after end_v false < 0
                          · have htneg_raw := htneg; simp only [after] at htneg_raw
                            simp only [htneg_raw, ↓reduceDIte, quic_checked_long_hdr_err_typed] at hok
                            injection hok with _ _ _ _ _ _ _ _ _ _ _ herr; omega
                          · have htbd := quic_scan_varint_bounds_and_aRet61 buf after end_v false (by omega)
                            simp only [after] at htneg
                            simp only [htneg, ↓reduceDIte] at hok
                            by_cases htfits : (!quic_checked_u62_fits_rem_p_typed
                                (quic_checked_varint_hi_typed buf after)
                                (quic_checked_varint_lo_typed buf after)
                                (end_v - quic_checked_scan_varint_next_typed buf after end_v false)) = true
                            · simp only [after] at htfits
                              simp only [htfits, ↓reduceDIte, quic_checked_long_hdr_err_typed] at hok; cases hok
                            · have htf : quic_checked_u62_fits_rem_p_typed
                                  (quic_checked_varint_hi_typed buf after)
                                  (quic_checked_varint_lo_typed buf after)
                                  (end_v - quic_checked_scan_varint_next_typed buf after end_v false) = true := by
                                cases h : quic_checked_u62_fits_rem_p_typed _ _ _
                                · exact False.elim (htfits (by rw [h]; rfl))
                                · rfl
                              have htf_raw := htf
                              simp only [after] at htf_raw
                              simp only [htf_raw, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok
                              unfold quic_checked_u62_fits_rem_p_typed at htf
                              simp only [Bool.and_eq_true, decide_eq_true_eq] at htf
                              let atok := quic_checked_scan_varint_next_typed buf after end_v false +
                                  quic_checked_varint_lo_typed buf after
                              by_cases hpneg : quic_checked_scan_varint_next_typed buf atok end_v false < 0
                              · have hpneg_raw := hpneg; simp only [atok, after] at hpneg_raw
                                simp only [hpneg_raw, ↓reduceDIte, quic_checked_long_hdr_err_typed] at hok
                                injection hok with _ _ _ _ _ _ _ _ _ _ _ herr; omega
                              · have hpbd := quic_scan_varint_bounds_and_aRet61 buf atok end_v false (by omega)
                                simp only [atok, after] at hpneg
                                simp only [hpneg, ↓reduceDIte] at hok
                                by_cases hlbad : (if _h : (decide (quic_checked_varint_hi_typed buf atok = 0) &&
                                      decide (quic_checked_varint_lo_typed buf atok = 0)) = true then true else
                                      !(quic_checked_u62_fits_rem_p_typed
                                        (quic_checked_varint_hi_typed buf atok)
                                        (quic_checked_varint_lo_typed buf atok)
                                        (end_v - quic_checked_scan_varint_next_typed buf atok end_v false))) = true
                                · simp only [atok, after] at hlbad
                                  simp only [hlbad, ↓reduceDIte, quic_checked_long_hdr_err_typed] at hok; cases hok
                                · have hlf : quic_checked_u62_fits_rem_p_typed
                                      (quic_checked_varint_hi_typed buf atok)
                                      (quic_checked_varint_lo_typed buf atok)
                                      (end_v - quic_checked_scan_varint_next_typed buf atok end_v false) = true ∧
                                      ¬ (quic_checked_varint_hi_typed buf atok = 0 ∧
                                         quic_checked_varint_lo_typed buf atok = 0) := by
                                    by_cases hz : (decide (quic_checked_varint_hi_typed buf atok = 0) &&
                                        decide (quic_checked_varint_lo_typed buf atok = 0)) = true
                                    · exact False.elim (hlbad (by simp only [hz, ↓reduceDIte]))
                                    · cases h : quic_checked_u62_fits_rem_p_typed _ _ _
                                      · exact False.elim (hlbad (by simp only [Bool.eq_false_iff.mpr hz, Bool.false_eq_true, ↓reduceDIte, h]; rfl))
                                      · simp only [Bool.and_eq_true, decide_eq_true_eq] at hz
                                        exact ⟨rfl, hz⟩
                                  have hlbad_f := Bool.eq_false_iff.mpr hlbad
                                  simp only [atok, after] at hlbad_f
                                  simp only [hlbad_f, Bool.false_eq_true, ↓reduceDIte] at hok
                                  have hlf1 := hlf.1
                                  unfold quic_checked_u62_fits_rem_p_typed at hlf1
                                  simp only [Bool.and_eq_true, decide_eq_true_eq] at hlf1
                                  cases hok
                                  dsimp only [atok, after] at htbd hpbd htf hlf hlf1
                                  refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, Or.inr hsup_v, fun h => by omega, fun _ => ⟨by omega, by omega⟩⟩
                        · simp only [hpt0, ↓reduceDIte] at hok
                          by_cases hpneg : quic_checked_scan_varint_next_typed buf after end_v false < 0
                          · have hpneg_raw := hpneg; simp only [after] at hpneg_raw
                            simp only [hpneg_raw, ↓reduceDIte, quic_checked_long_hdr_err_typed] at hok
                            injection hok with _ _ _ _ _ _ _ _ _ _ _ herr; omega
                          · have hpbd := quic_scan_varint_bounds_and_aRet61 buf after end_v false (by omega)
                            simp only [after] at hpneg
                            simp only [hpneg, ↓reduceDIte] at hok
                            by_cases hlbad : (if _h : (decide (quic_checked_varint_hi_typed buf after = 0) &&
                                  decide (quic_checked_varint_lo_typed buf after = 0)) = true then true else
                                  !(quic_checked_u62_fits_rem_p_typed
                                    (quic_checked_varint_hi_typed buf after)
                                    (quic_checked_varint_lo_typed buf after)
                                    (end_v - quic_checked_scan_varint_next_typed buf after end_v false))) = true
                            · simp only [after] at hlbad
                              simp only [hlbad, ↓reduceDIte, quic_checked_long_hdr_err_typed] at hok; cases hok
                            · have hlf : quic_checked_u62_fits_rem_p_typed
                                  (quic_checked_varint_hi_typed buf after)
                                  (quic_checked_varint_lo_typed buf after)
                                  (end_v - quic_checked_scan_varint_next_typed buf after end_v false) = true ∧
                                  ¬ (quic_checked_varint_hi_typed buf after = 0 ∧
                                     quic_checked_varint_lo_typed buf after = 0) := by
                                by_cases hz : (decide (quic_checked_varint_hi_typed buf after = 0) &&
                                    decide (quic_checked_varint_lo_typed buf after = 0)) = true
                                · exact False.elim (hlbad (by simp only [hz, ↓reduceDIte]))
                                · cases h : quic_checked_u62_fits_rem_p_typed _ _ _
                                  · exact False.elim (hlbad (by simp only [Bool.eq_false_iff.mpr hz, Bool.false_eq_true, ↓reduceDIte, h]; rfl))
                                  · simp only [Bool.and_eq_true, decide_eq_true_eq] at hz
                                    exact ⟨rfl, hz⟩
                              have hlbad_f := Bool.eq_false_iff.mpr hlbad
                              simp only [after] at hlbad_f
                              simp only [hlbad_f, Bool.false_eq_true, ↓reduceDIte] at hok
                              have hlf1 := hlf.1
                              unfold quic_checked_u62_fits_rem_p_typed at hlf1
                              simp only [Bool.and_eq_true, decide_eq_true_eq] at hlf1
                              cases hok
                              dsimp only [after] at hpbd hlf hlf1
                              refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, Or.inr hsup_v, fun h => False.elim (hpt3 h), fun _ => ⟨by omega, by omega⟩⟩

private theorem utf8_cont_iff (b : Int) :
    quic_checked_utf8_cont_p_typed b = true ↔ 128 ≤ b ∧ b ≤ 191 := by
  unfold quic_checked_utf8_cont_p_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq]

private theorem dite_nonneg {P : Prop} [Decidable P] {a : P → Int} {b : ¬P → Int}
    (ha : ∀ h, 0 ≤ a h) (hb : ∀ h, 0 ≤ b h) :
    0 ≤ (if h : P then a h else b h) := by
  by_cases h : P
  · simp only [h, ↓reduceDIte]; exact ha h
  · simp only [h, ↓reduceDIte]; exact hb h

theorem quic_utf8_step_rfc3629_sound (buf : List Int) (pos end_v : Int)
    (hlt : pos < end_v)
    (hok : 0 < quic_checked_utf8_step_typed buf pos end_v) :
    let k := quic_checked_utf8_step_typed buf pos end_v
    let b0 := quic_checked_get_u8_typed buf pos
    let b1 := quic_checked_get_u8_typed buf (pos + 1)
    let b2 := quic_checked_get_u8_typed buf (pos + 2)
    let b3 := quic_checked_get_u8_typed buf (pos + 3)
    pos + k ≤ end_v ∧
    ((k = 1 ∧ 0 ≤ b0 ∧ b0 ≤ 127) ∨
     (k = 2 ∧ 194 ≤ b0 ∧ b0 ≤ 223 ∧ 128 ≤ b1 ∧ b1 ≤ 191) ∨
     (k = 3 ∧ 128 ≤ b2 ∧ b2 ≤ 191 ∧
       ((b0 = 224 ∧ 160 ≤ b1 ∧ b1 ≤ 191) ∨
        (((225 ≤ b0 ∧ b0 ≤ 236) ∨ (238 ≤ b0 ∧ b0 ≤ 239)) ∧ 128 ≤ b1 ∧ b1 ≤ 191) ∨
        (b0 = 237 ∧ 128 ≤ b1 ∧ b1 ≤ 159))) ∨
     (k = 4 ∧ 128 ≤ b2 ∧ b2 ≤ 191 ∧ 128 ≤ b3 ∧ b3 ≤ 191 ∧
       ((b0 = 240 ∧ 144 ≤ b1 ∧ b1 ≤ 191) ∨
        (241 ≤ b0 ∧ b0 ≤ 243 ∧ 128 ≤ b1 ∧ b1 ≤ 191) ∨
        (b0 = 244 ∧ 128 ≤ b1 ∧ b1 ≤ 143)))) := by
  dsimp only
  have hb0 := quic_get_bounds buf pos
  unfold quic_checked_utf8_step_typed at hok ⊢
  generalize quic_checked_get_u8_typed buf pos = b0 at hb0 hok ⊢
  generalize quic_checked_get_u8_typed buf (pos + 1) = b1 at hok ⊢
  generalize quic_checked_get_u8_typed buf (pos + 2) = b2 at hok ⊢
  generalize quic_checked_get_u8_typed buf (pos + 3) = b3 at hok ⊢
  by_cases c1 : b0 ≤ 127
  · have h1 : (decide (b0 ≥ 0) && decide (b0 ≤ 127)) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [h1, ↓reduceDIte] at hok ⊢
    exact ⟨by omega, Or.inl ⟨trivial, by omega, by omega⟩⟩
  · have h1 : (decide (b0 ≥ 0) && decide (b0 ≤ 127)) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [h1, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
    by_cases c2 : 194 ≤ b0 ∧ b0 ≤ 223
    · have h2 : (decide (b0 ≥ 194) && decide (b0 ≤ 223)) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp only [h2, ↓reduceDIte] at hok ⊢
      by_cases p2 : (if _h : pos + 2 ≤ end_v then quic_checked_utf8_cont_p_typed b1 else false) = true
      · simp only [p2, ↓reduceDIte] at hok ⊢
        by_cases hl2 : pos + 2 ≤ end_v
        · simp only [hl2, ↓reduceDIte, utf8_cont_iff] at p2
          exact ⟨hl2, Or.inr (Or.inl ⟨trivial, c2.1, c2.2, p2.1, p2.2⟩)⟩
        · simp only [hl2, ↓reduceDIte] at p2; cases p2
      · simp only [Bool.eq_false_iff.mpr p2, Bool.false_eq_true, ↓reduceDIte] at hok; omega
    · have h2 : (decide (b0 ≥ 194) && decide (b0 ≤ 223)) = false := by
        simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [h2, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
      by_cases c3 : b0 = 224
      · simp only [c3, ↓reduceDIte] at hok ⊢
        by_cases p3 : (if _h : pos + 3 ≤ end_v then
            if _h : (decide (b1 ≥ 160) && decide (b1 ≤ 191)) = true then
              quic_checked_utf8_cont_p_typed b2 else false else false) = true
        · simp only [p3, ↓reduceDIte] at hok ⊢
          by_cases hl3 : pos + 3 ≤ end_v
          · simp only [hl3, ↓reduceDIte] at p3
            by_cases hb1 : (decide (b1 ≥ 160) && decide (b1 ≤ 191)) = true
            · simp only [hb1, ↓reduceDIte, utf8_cont_iff] at p3
              simp only [Bool.and_eq_true, decide_eq_true_eq] at hb1
              exact ⟨hl3, Or.inr (Or.inr (Or.inl ⟨trivial, p3.1, p3.2, Or.inl ⟨trivial, by omega, by omega⟩⟩))⟩
            · simp only [hb1, ↓reduceDIte] at p3; cases p3
          · simp only [hl3, ↓reduceDIte] at p3; cases p3
        · simp only [Bool.eq_false_iff.mpr p3, Bool.false_eq_true, ↓reduceDIte] at hok; omega
      · simp only [c3, ↓reduceDIte] at hok ⊢
        by_cases c4 : (225 ≤ b0 ∧ b0 ≤ 236) ∨ (238 ≤ b0 ∧ b0 ≤ 239)
        · have h4 : ((decide (b0 ≥ 225) && decide (b0 ≤ 236)) || (decide (b0 ≥ 238) && decide (b0 ≤ 239))) = true := by
            simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]; omega
          simp only [h4, ↓reduceDIte] at hok ⊢
          by_cases p4 : (if _h : pos + 3 ≤ end_v then
              if _h : quic_checked_utf8_cont_p_typed b1 = true then
                quic_checked_utf8_cont_p_typed b2 else false else false) = true
          · simp only [p4, ↓reduceDIte] at hok ⊢
            by_cases hl3 : pos + 3 ≤ end_v
            · simp only [hl3, ↓reduceDIte] at p4
              by_cases hb1 : quic_checked_utf8_cont_p_typed b1 = true
              · simp only [hb1, ↓reduceDIte, utf8_cont_iff] at p4
                rw [utf8_cont_iff] at hb1
                exact ⟨hl3, Or.inr (Or.inr (Or.inl ⟨trivial, p4.1, p4.2, Or.inr (Or.inl ⟨c4, hb1.1, hb1.2⟩)⟩))⟩
              · simp only [hb1, ↓reduceDIte] at p4; cases p4
            · simp only [hl3, ↓reduceDIte] at p4; cases p4
          · simp only [Bool.eq_false_iff.mpr p4, Bool.false_eq_true, ↓reduceDIte] at hok; omega
        · have h4 : ((decide (b0 ≥ 225) && decide (b0 ≤ 236)) || (decide (b0 ≥ 238) && decide (b0 ≤ 239))) = false := by
            simp only [Bool.or_eq_false_iff, Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
          simp only [h4, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
          by_cases c5 : b0 = 237
          · simp only [c5, ↓reduceDIte] at hok ⊢
            by_cases p5 : (if _h : pos + 3 ≤ end_v then
                if _h : (decide (b1 ≥ 128) && decide (b1 ≤ 159)) = true then
                  quic_checked_utf8_cont_p_typed b2 else false else false) = true
            · simp only [p5, ↓reduceDIte] at hok ⊢
              by_cases hl3 : pos + 3 ≤ end_v
              · simp only [hl3, ↓reduceDIte] at p5
                by_cases hb1 : (decide (b1 ≥ 128) && decide (b1 ≤ 159)) = true
                · simp only [hb1, ↓reduceDIte, utf8_cont_iff] at p5
                  simp only [Bool.and_eq_true, decide_eq_true_eq] at hb1
                  exact ⟨hl3, Or.inr (Or.inr (Or.inl ⟨trivial, p5.1, p5.2, Or.inr (Or.inr ⟨trivial, by omega, by omega⟩)⟩))⟩
                · simp only [hb1, ↓reduceDIte] at p5; cases p5
              · simp only [hl3, ↓reduceDIte] at p5; cases p5
            · simp only [Bool.eq_false_iff.mpr p5, Bool.false_eq_true, ↓reduceDIte] at hok; omega
          · simp only [c5, ↓reduceDIte] at hok ⊢
            by_cases c6 : b0 = 240
            · simp only [c6, ↓reduceDIte] at hok ⊢
              by_cases p6 : (if _h : pos + 4 ≤ end_v then
                  if _h : (decide (b1 ≥ 144) && decide (b1 ≤ 191)) = true then
                    if _h : quic_checked_utf8_cont_p_typed b2 = true then
                      quic_checked_utf8_cont_p_typed b3 else false else false else false) = true
              · simp only [p6, ↓reduceDIte] at hok ⊢
                by_cases hl4 : pos + 4 ≤ end_v
                · simp only [hl4, ↓reduceDIte] at p6
                  by_cases hb1 : (decide (b1 ≥ 144) && decide (b1 ≤ 191)) = true
                  · simp only [hb1, ↓reduceDIte] at p6
                    by_cases hb2 : quic_checked_utf8_cont_p_typed b2 = true
                    · simp only [hb2, ↓reduceDIte, utf8_cont_iff] at p6
                      rw [utf8_cont_iff] at hb2
                      simp only [Bool.and_eq_true, decide_eq_true_eq] at hb1
                      exact ⟨hl4, Or.inr (Or.inr (Or.inr ⟨trivial, hb2.1, hb2.2, p6.1, p6.2, Or.inl ⟨trivial, by omega, by omega⟩⟩))⟩
                    · simp only [hb2, ↓reduceDIte] at p6; cases p6
                  · simp only [hb1, ↓reduceDIte] at p6; cases p6
                · simp only [hl4, ↓reduceDIte] at p6; cases p6
              · simp only [Bool.eq_false_iff.mpr p6, Bool.false_eq_true, ↓reduceDIte] at hok; omega
            · simp only [c6, ↓reduceDIte] at hok ⊢
              by_cases c7 : 241 ≤ b0 ∧ b0 ≤ 243
              · have h7 : (decide (b0 ≥ 241) && decide (b0 ≤ 243)) = true := by
                  simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
                simp only [h7, ↓reduceDIte] at hok ⊢
                by_cases p7 : (if _h : pos + 4 ≤ end_v then
                    if _h : quic_checked_utf8_cont_p_typed b1 = true then
                      if _h : quic_checked_utf8_cont_p_typed b2 = true then
                        quic_checked_utf8_cont_p_typed b3 else false else false else false) = true
                · simp only [p7, ↓reduceDIte] at hok ⊢
                  by_cases hl4 : pos + 4 ≤ end_v
                  · simp only [hl4, ↓reduceDIte] at p7
                    by_cases hb1 : quic_checked_utf8_cont_p_typed b1 = true
                    · simp only [hb1, ↓reduceDIte] at p7
                      by_cases hb2 : quic_checked_utf8_cont_p_typed b2 = true
                      · simp only [hb2, ↓reduceDIte, utf8_cont_iff] at p7
                        rw [utf8_cont_iff] at hb1 hb2
                        exact ⟨hl4, Or.inr (Or.inr (Or.inr ⟨trivial, hb2.1, hb2.2, p7.1, p7.2, Or.inr (Or.inl ⟨c7.1, c7.2, hb1.1, hb1.2⟩)⟩))⟩
                      · simp only [hb2, ↓reduceDIte] at p7; cases p7
                    · simp only [hb1, ↓reduceDIte] at p7; cases p7
                  · simp only [hl4, ↓reduceDIte] at p7; cases p7
                · simp only [Bool.eq_false_iff.mpr p7, Bool.false_eq_true, ↓reduceDIte] at hok; omega
              · have h7 : (decide (b0 ≥ 241) && decide (b0 ≤ 243)) = false := by
                  simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
                simp only [h7, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
                by_cases c8 : b0 = 244
                · simp only [c8, ↓reduceDIte] at hok ⊢
                  by_cases p8 : (if _h : pos + 4 ≤ end_v then
                      if _h : (decide (b1 ≥ 128) && decide (b1 ≤ 143)) = true then
                        if _h : quic_checked_utf8_cont_p_typed b2 = true then
                          quic_checked_utf8_cont_p_typed b3 else false else false else false) = true
                  · simp only [p8, ↓reduceDIte] at hok ⊢
                    by_cases hl4 : pos + 4 ≤ end_v
                    · simp only [hl4, ↓reduceDIte] at p8
                      by_cases hb1 : (decide (b1 ≥ 128) && decide (b1 ≤ 143)) = true
                      · simp only [hb1, ↓reduceDIte] at p8
                        by_cases hb2 : quic_checked_utf8_cont_p_typed b2 = true
                        · simp only [hb2, ↓reduceDIte, utf8_cont_iff] at p8
                          rw [utf8_cont_iff] at hb2
                          simp only [Bool.and_eq_true, decide_eq_true_eq] at hb1
                          exact ⟨hl4, Or.inr (Or.inr (Or.inr ⟨trivial, hb2.1, hb2.2, p8.1, p8.2, Or.inr (Or.inr ⟨trivial, by omega, by omega⟩)⟩))⟩
                        · simp only [hb2, ↓reduceDIte] at p8; cases p8
                      · simp only [hb1, ↓reduceDIte] at p8; cases p8
                    · simp only [hl4, ↓reduceDIte] at p8; cases p8
                  · simp only [Bool.eq_false_iff.mpr p8, Bool.false_eq_true, ↓reduceDIte] at hok; omega
                · simp only [c8, ↓reduceDIte] at hok; omega

private theorem utf8_step_nonneg (buf : List Int) (pos end_v : Int) :
    0 ≤ quic_checked_utf8_step_typed buf pos end_v := by
  unfold quic_checked_utf8_step_typed; dsimp only
  apply dite_nonneg; · intro _; omega
  intro _; apply dite_nonneg; · intro _; apply dite_nonneg <;> intro _ <;> omega
  intro _; apply dite_nonneg; · intro _; apply dite_nonneg <;> intro _ <;> omega
  intro _; apply dite_nonneg; · intro _; apply dite_nonneg <;> intro _ <;> omega
  intro _; apply dite_nonneg; · intro _; apply dite_nonneg <;> intro _ <;> omega
  intro _; apply dite_nonneg; · intro _; apply dite_nonneg <;> intro _ <;> omega
  intro _; apply dite_nonneg; · intro _; apply dite_nonneg <;> intro _ <;> omega
  intro _; apply dite_nonneg; · intro _; apply dite_nonneg <;> intro _ <;> omega
  intro _; omega

theorem quic_utf8_rejects_overlong_and_surrogates (buf : List Int) (pos end_v : Int)
    (hlt : pos < end_v) :
    let b0 := quic_checked_get_u8_typed buf pos
    let b1 := quic_checked_get_u8_typed buf (pos + 1)
    ((128 ≤ b0 ∧ b0 ≤ 193) ∨
     (b0 = 224 ∧ b1 < 160) ∨
     (b0 = 237 ∧ b1 ≥ 160) ∨
     (b0 = 240 ∧ b1 < 144) ∨
     (b0 = 244 ∧ b1 ≥ 144) ∨
     (245 ≤ b0)) →
    quic_checked_utf8_step_typed buf pos end_v = 0 := by
  dsimp only; intro hbad
  by_cases hpos : 0 < quic_checked_utf8_step_typed buf pos end_v
  · have hs := quic_utf8_step_rfc3629_sound buf pos end_v hlt hpos
    rcases hs.2 with h1 | h2 | h3 | h4 <;> rcases hbad with hb | hb | hb | hb | hb | hb <;> omega
  · have hge := utf8_step_nonneg buf pos end_v; omega

private theorem utf8_valid_loop_ascii (buf : List Int) (pos end_v rem : Int)
    (hrem : 0 ≤ rem) (hpos : 0 ≤ pos) (hle : pos ≤ end_v)
    (hend : end_v ≤ aU8VecLenTyped buf) (hfit : end_v - pos ≤ rem)
    (hascii : ∀ i, pos ≤ i → i < end_v → quic_checked_get_u8_typed buf i ≤ 127) :
    quic_checked_utf8_valid_loop_typed buf pos end_v rem hrem = true := by
  induction hn : (end_v - pos).toNat generalizing pos rem with
  | zero =>
    have heq : pos = end_v := by omega
    unfold quic_checked_utf8_valid_loop_typed
    simp only [heq, ↓reduceDIte]
  | succ k ih =>
    have hlt : pos < end_v := by omega
    have hstep : quic_checked_utf8_step_typed buf pos end_v = 1 := by
      have hb0 := quic_get_bounds buf pos
      have ha0 := hascii pos (by omega) hlt
      unfold quic_checked_utf8_step_typed
      have hc : (decide (quic_checked_get_u8_typed buf pos ≥ 0) &&
                 decide (quic_checked_get_u8_typed buf pos ≤ 127)) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp only [hc, ↓reduceDIte]
    unfold quic_checked_utf8_valid_loop_typed
    have hnb : (((decide (pos < 0)) || (decide (pos > end_v))) || (decide (pos ≥ aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [show ¬ (pos = end_v) by omega, show ¬ (rem ≤ 0) by omega,
               hnb, Bool.false_eq_true, hstep, show ¬ ((1 : Int) ≤ 0) by omega, ↓reduceDIte]
    exact ih (pos + 1) (rem - 1) (by omega) (by omega) (by omega) (by omega)
      (fun i hi0 hi1 => hascii i (by omega) hi1) (by omega)

/-- Independent RFC 3629 §4 UTF-8 continuation byte (`0x80..0xBF`). -/
def rfc3629Tail (b : Int) : Prop := 128 ≤ b ∧ b ≤ 191

/-- Independent RFC 3629 §4 UTF-8 grammar. -/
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

/-- Pure byte slice `buf[pos..pos+n)` under safe `u8` semantics. -/
def quicBufSlice (buf : List Int) (pos : Int) : Nat → List Int
  | 0 => []
  | n + 1 => quic_checked_get_u8_typed buf pos :: quicBufSlice buf (pos + 1) n

private theorem quicBufSlice_cons_step (buf : List Int) (pos : Int) (n : Nat) :
    quicBufSlice buf pos (n + 1) =
      quic_checked_get_u8_typed buf pos :: quicBufSlice buf (pos + 1) n := rfl

private theorem utf8_loop_complete (k : Nat) :
    ∀ (buf : List Int) (pos end_v rem : Int) (hrem : rem ≥ 0),
      0 ≤ pos → end_v ≤ aU8VecLenTyped buf → pos + (k : Int) = end_v → (k : Int) ≤ rem →
      Rfc3629Valid (quicBufSlice buf pos k) →
      quic_checked_utf8_valid_loop_typed buf pos end_v rem hrem = true := by
  induction k using Nat.strongRecOn with
  | _ k ih =>
    intro buf pos end_v rem hrem hpos hend hpe hkrem hv
    cases k with
    | zero =>
      rw [quic_checked_utf8_valid_loop_typed]
      simp only [show pos = end_v by omega, ↓reduceDIte]
    | succ k' =>
      rw [quic_checked_utf8_valid_loop_typed]
      have hbad : (((decide (pos < 0)) || (decide (pos > end_v))) || (decide (pos ≥ aU8VecLenTyped buf))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [show ¬ (pos = end_v) by omega, show ¬ (rem ≤ 0) by omega, hbad, Bool.false_eq_true, ↓reduceDIte]
      generalize hxs : quicBufSlice buf pos (k' + 1) = xs at hv
      rw [quicBufSlice_cons_step] at hxs
      cases hv with
      | nil => cases hxs
      | one hb0 hb1 hrest =>
        injection hxs with heq0 hrest_eq
        rw [← heq0] at hb0 hb1
        have hstep : quic_checked_utf8_step_typed buf pos end_v = 1 := by
          unfold quic_checked_utf8_step_typed
          simp only [show (decide (quic_checked_get_u8_typed buf pos ≥ 0) &&
                           decide (quic_checked_get_u8_typed buf pos ≤ 127)) = true by
                       simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
        simp only [hstep, show ¬ ((1 : Int) ≤ 0) by omega, ↓reduceDIte]
        exact ih k' (by omega) buf (pos + 1) end_v (rem - 1) (by omega) (by omega) hend (by omega) (by omega)
          (hrest_eq ▸ hrest)
      | two hb0a hb0b hb1 hrest =>
        injection hxs with heq0 hrest_eq
        cases k' with
        | zero => simp [quicBufSlice] at hrest_eq
        | succ k2 =>
          rw [quicBufSlice_cons_step] at hrest_eq
          injection hrest_eq with heq1 hrest2
          rw [← heq0] at hb0a hb0b; rw [← heq1] at hb1
          have hstep : quic_checked_utf8_step_typed buf pos end_v = 2 := by
            unfold quic_checked_utf8_step_typed
            have hc1 : (decide (quic_checked_get_u8_typed buf pos ≥ 0) &&
                        decide (quic_checked_get_u8_typed buf pos ≤ 127)) = false := by
              simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
            have hc2 : (decide (quic_checked_get_u8_typed buf pos ≥ 194) &&
                        decide (quic_checked_get_u8_typed buf pos ≤ 223)) = true := by
              simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
            have hct1 : quic_checked_utf8_cont_p_typed (quic_checked_get_u8_typed buf (pos + 1)) = true :=
              (utf8_cont_iff _).mpr hb1
            simp only [hc1, Bool.false_eq_true, hc2, show pos + 2 ≤ end_v by omega, hct1, ↓reduceDIte]
          simp only [hstep, show ¬ ((2 : Int) ≤ 0) by omega, ↓reduceDIte]
          rw [show pos + 1 + 1 = pos + 2 by omega] at hrest2
          exact ih k2 (by omega) buf (pos + 2) end_v (rem - 1) (by omega) (by omega) hend (by omega) (by omega)
            (hrest2 ▸ hrest)
      | three_e0 hb1a hb1b hb2 hrest =>
        injection hxs with heq0 hrest_eq
        cases k' with
        | zero => simp [quicBufSlice] at hrest_eq
        | succ k2 =>
          rw [quicBufSlice_cons_step] at hrest_eq
          injection hrest_eq with heq1 hrest2
          cases k2 with
          | zero => simp [quicBufSlice] at hrest2
          | succ k3 =>
            rw [quicBufSlice_cons_step] at hrest2
            injection hrest2 with heq2 hrest3
            rw [← heq1] at hb1a hb1b; rw [show pos + 1 + 1 = pos + 2 by omega] at heq2 hrest3; rw [← heq2] at hb2
            have hstep : quic_checked_utf8_step_typed buf pos end_v = 3 := by
              unfold quic_checked_utf8_step_typed
              rw [heq0]
              have hc1 : (decide ((224 : Int) ≥ 0) && decide ((224 : Int) ≤ 127)) = false := by decide
              have hc2 : (decide ((224 : Int) ≥ 194) && decide ((224 : Int) ≤ 223)) = false := by decide
              have hct1 : (decide (quic_checked_get_u8_typed buf (pos + 1) ≥ 160) &&
                           decide (quic_checked_get_u8_typed buf (pos + 1) ≤ 191)) = true := by
                simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
              have hct2 : quic_checked_utf8_cont_p_typed (quic_checked_get_u8_typed buf (pos + 2)) = true :=
                (utf8_cont_iff _).mpr hb2
              simp only [hc1, hc2, Bool.false_eq_true, show pos + 3 ≤ end_v by omega, hct1, hct2, ↓reduceDIte]
            simp only [hstep, show ¬ ((3 : Int) ≤ 0) by omega, ↓reduceDIte]
            rw [show pos + 2 + 1 = pos + 3 by omega] at hrest3
            exact ih k3 (by omega) buf (pos + 3) end_v (rem - 1) (by omega) (by omega) hend (by omega) (by omega)
              (hrest3 ▸ hrest)
      | three_mid hm hb1 hb2 hrest =>
        injection hxs with heq0 hrest_eq
        cases k' with
        | zero => simp [quicBufSlice] at hrest_eq
        | succ k2 =>
          rw [quicBufSlice_cons_step] at hrest_eq
          injection hrest_eq with heq1 hrest2
          cases k2 with
          | zero => simp [quicBufSlice] at hrest2
          | succ k3 =>
            rw [quicBufSlice_cons_step] at hrest2
            injection hrest2 with heq2 hrest3
            rw [← heq0] at hm; rw [← heq1] at hb1
            rw [show pos + 1 + 1 = pos + 2 by omega] at heq2 hrest3; rw [← heq2] at hb2
            have hstep : quic_checked_utf8_step_typed buf pos end_v = 3 := by
              unfold quic_checked_utf8_step_typed
              have hc1 : (decide (quic_checked_get_u8_typed buf pos ≥ 0) &&
                          decide (quic_checked_get_u8_typed buf pos ≤ 127)) = false := by
                simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
              have hc2 : (decide (quic_checked_get_u8_typed buf pos ≥ 194) &&
                          decide (quic_checked_get_u8_typed buf pos ≤ 223)) = false := by
                simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
              have hc4 : ((decide (quic_checked_get_u8_typed buf pos ≥ 225) &&
                           decide (quic_checked_get_u8_typed buf pos ≤ 236)) ||
                          (decide (quic_checked_get_u8_typed buf pos ≥ 238) &&
                           decide (quic_checked_get_u8_typed buf pos ≤ 239))) = true := by
                simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]; omega
              have hct1 : quic_checked_utf8_cont_p_typed (quic_checked_get_u8_typed buf (pos + 1)) = true :=
                (utf8_cont_iff _).mpr hb1
              have hct2 : quic_checked_utf8_cont_p_typed (quic_checked_get_u8_typed buf (pos + 2)) = true :=
                (utf8_cont_iff _).mpr hb2
              simp only [hc1, hc2, Bool.false_eq_true, show ¬ (quic_checked_get_u8_typed buf pos = 224) by omega,
                         hc4, show pos + 3 ≤ end_v by omega, hct1, hct2, ↓reduceDIte]
            simp only [hstep, show ¬ ((3 : Int) ≤ 0) by omega, ↓reduceDIte]
            rw [show pos + 2 + 1 = pos + 3 by omega] at hrest3
            exact ih k3 (by omega) buf (pos + 3) end_v (rem - 1) (by omega) (by omega) hend (by omega) (by omega)
              (hrest3 ▸ hrest)
      | three_ed hb1a hb1b hb2 hrest =>
        injection hxs with heq0 hrest_eq
        cases k' with
        | zero => simp [quicBufSlice] at hrest_eq
        | succ k2 =>
          rw [quicBufSlice_cons_step] at hrest_eq
          injection hrest_eq with heq1 hrest2
          cases k2 with
          | zero => simp [quicBufSlice] at hrest2
          | succ k3 =>
            rw [quicBufSlice_cons_step] at hrest2
            injection hrest2 with heq2 hrest3
            rw [← heq1] at hb1a hb1b; rw [show pos + 1 + 1 = pos + 2 by omega] at heq2 hrest3; rw [← heq2] at hb2
            have hstep : quic_checked_utf8_step_typed buf pos end_v = 3 := by
              unfold quic_checked_utf8_step_typed
              rw [heq0]
              have hc1 : (decide ((237 : Int) ≥ 0) && decide ((237 : Int) ≤ 127)) = false := by decide
              have hc2 : (decide ((237 : Int) ≥ 194) && decide ((237 : Int) ≤ 223)) = false := by decide
              have hc4 : ((decide ((237 : Int) ≥ 225) && decide ((237 : Int) ≤ 236)) ||
                          (decide ((237 : Int) ≥ 238) && decide ((237 : Int) ≤ 239))) = false := by decide
              have hct1 : (decide (quic_checked_get_u8_typed buf (pos + 1) ≥ 128) &&
                           decide (quic_checked_get_u8_typed buf (pos + 1) ≤ 159)) = true := by
                simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
              have hct2 : quic_checked_utf8_cont_p_typed (quic_checked_get_u8_typed buf (pos + 2)) = true :=
                (utf8_cont_iff _).mpr hb2
              simp only [hc1, hc2, hc4, Bool.false_eq_true, show ¬ ((237 : Int) = 224) by omega,
                         show pos + 3 ≤ end_v by omega, hct1, hct2, ↓reduceDIte]
            simp only [hstep, show ¬ ((3 : Int) ≤ 0) by omega, ↓reduceDIte]
            rw [show pos + 2 + 1 = pos + 3 by omega] at hrest3
            exact ih k3 (by omega) buf (pos + 3) end_v (rem - 1) (by omega) (by omega) hend (by omega) (by omega)
              (hrest3 ▸ hrest)
      | four_f0 hb1a hb1b hb2 hb3 hrest =>
        injection hxs with heq0 hrest_eq
        cases k' with
        | zero => simp [quicBufSlice] at hrest_eq
        | succ k2 =>
          rw [quicBufSlice_cons_step] at hrest_eq
          injection hrest_eq with heq1 hrest2
          cases k2 with
          | zero => simp [quicBufSlice] at hrest2
          | succ k3 =>
            rw [quicBufSlice_cons_step] at hrest2
            injection hrest2 with heq2 hrest3
            cases k3 with
            | zero => simp [quicBufSlice] at hrest3
            | succ k4 =>
              rw [quicBufSlice_cons_step] at hrest3
              injection hrest3 with heq3 hrest4
              rw [← heq1] at hb1a hb1b
              rw [show pos + 1 + 1 = pos + 2 by omega] at heq2 heq3 hrest4
              rw [show pos + 2 + 1 = pos + 3 by omega] at heq3 hrest4
              rw [← heq2] at hb2; rw [← heq3] at hb3
              have hstep : quic_checked_utf8_step_typed buf pos end_v = 4 := by
                unfold quic_checked_utf8_step_typed
                rw [heq0]
                have hc1 : (decide ((240 : Int) ≥ 0) && decide ((240 : Int) ≤ 127)) = false := by decide
                have hc2 : (decide ((240 : Int) ≥ 194) && decide ((240 : Int) ≤ 223)) = false := by decide
                have hc4 : ((decide ((240 : Int) ≥ 225) && decide ((240 : Int) ≤ 236)) ||
                            (decide ((240 : Int) ≥ 238) && decide ((240 : Int) ≤ 239))) = false := by decide
                have hct1 : (decide (quic_checked_get_u8_typed buf (pos + 1) ≥ 144) &&
                             decide (quic_checked_get_u8_typed buf (pos + 1) ≤ 191)) = true := by
                  simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
                have hct2 : quic_checked_utf8_cont_p_typed (quic_checked_get_u8_typed buf (pos + 2)) = true :=
                  (utf8_cont_iff _).mpr hb2
                have hct3 : quic_checked_utf8_cont_p_typed (quic_checked_get_u8_typed buf (pos + 3)) = true :=
                  (utf8_cont_iff _).mpr hb3
                simp only [hc1, hc2, hc4, Bool.false_eq_true, show ¬ ((240 : Int) = 224) by omega,
                           show ¬ ((240 : Int) = 237) by omega, show pos + 4 ≤ end_v by omega,
                           hct1, hct2, hct3, ↓reduceDIte]
              simp only [hstep, show ¬ ((4 : Int) ≤ 0) by omega, ↓reduceDIte]
              rw [show pos + 3 + 1 = pos + 4 by omega] at hrest4
              exact ih k4 (by omega) buf (pos + 4) end_v (rem - 1) (by omega) (by omega) hend (by omega) (by omega)
                (hrest4 ▸ hrest)
      | four_mid ha hb hb1 hb2 hb3 hrest =>
        injection hxs with heq0 hrest_eq
        cases k' with
        | zero => simp [quicBufSlice] at hrest_eq
        | succ k2 =>
          rw [quicBufSlice_cons_step] at hrest_eq
          injection hrest_eq with heq1 hrest2
          cases k2 with
          | zero => simp [quicBufSlice] at hrest2
          | succ k3 =>
            rw [quicBufSlice_cons_step] at hrest2
            injection hrest2 with heq2 hrest3
            cases k3 with
            | zero => simp [quicBufSlice] at hrest3
            | succ k4 =>
              rw [quicBufSlice_cons_step] at hrest3
              injection hrest3 with heq3 hrest4
              rw [← heq0] at ha hb; rw [← heq1] at hb1
              rw [show pos + 1 + 1 = pos + 2 by omega] at heq2 heq3 hrest4
              rw [show pos + 2 + 1 = pos + 3 by omega] at heq3 hrest4
              rw [← heq2] at hb2; rw [← heq3] at hb3
              have hstep : quic_checked_utf8_step_typed buf pos end_v = 4 := by
                unfold quic_checked_utf8_step_typed
                have hc1 : (decide (quic_checked_get_u8_typed buf pos ≥ 0) &&
                            decide (quic_checked_get_u8_typed buf pos ≤ 127)) = false := by
                  simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
                have hc2 : (decide (quic_checked_get_u8_typed buf pos ≥ 194) &&
                            decide (quic_checked_get_u8_typed buf pos ≤ 223)) = false := by
                  simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
                have hc4 : ((decide (quic_checked_get_u8_typed buf pos ≥ 225) &&
                             decide (quic_checked_get_u8_typed buf pos ≤ 236)) ||
                            (decide (quic_checked_get_u8_typed buf pos ≥ 238) &&
                             decide (quic_checked_get_u8_typed buf pos ≤ 239))) = false := by
                  simp only [Bool.or_eq_false_iff, Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
                have hc7 : (decide (quic_checked_get_u8_typed buf pos ≥ 241) &&
                            decide (quic_checked_get_u8_typed buf pos ≤ 243)) = true := by
                  simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
                have hct1 : quic_checked_utf8_cont_p_typed (quic_checked_get_u8_typed buf (pos + 1)) = true :=
                  (utf8_cont_iff _).mpr hb1
                have hct2 : quic_checked_utf8_cont_p_typed (quic_checked_get_u8_typed buf (pos + 2)) = true :=
                  (utf8_cont_iff _).mpr hb2
                have hct3 : quic_checked_utf8_cont_p_typed (quic_checked_get_u8_typed buf (pos + 3)) = true :=
                  (utf8_cont_iff _).mpr hb3
                simp only [hc1, hc2, hc4, Bool.false_eq_true,
                           show ¬ (quic_checked_get_u8_typed buf pos = 224) by omega,
                           show ¬ (quic_checked_get_u8_typed buf pos = 237) by omega,
                           show ¬ (quic_checked_get_u8_typed buf pos = 240) by omega,
                           hc7, show pos + 4 ≤ end_v by omega, hct1, hct2, hct3, ↓reduceDIte]
              simp only [hstep, show ¬ ((4 : Int) ≤ 0) by omega, ↓reduceDIte]
              rw [show pos + 3 + 1 = pos + 4 by omega] at hrest4
              exact ih k4 (by omega) buf (pos + 4) end_v (rem - 1) (by omega) (by omega) hend (by omega) (by omega)
                (hrest4 ▸ hrest)
      | four_f4 hb1a hb1b hb2 hb3 hrest =>
        injection hxs with heq0 hrest_eq
        cases k' with
        | zero => simp [quicBufSlice] at hrest_eq
        | succ k2 =>
          rw [quicBufSlice_cons_step] at hrest_eq
          injection hrest_eq with heq1 hrest2
          cases k2 with
          | zero => simp [quicBufSlice] at hrest2
          | succ k3 =>
            rw [quicBufSlice_cons_step] at hrest2
            injection hrest2 with heq2 hrest3
            cases k3 with
            | zero => simp [quicBufSlice] at hrest3
            | succ k4 =>
              rw [quicBufSlice_cons_step] at hrest3
              injection hrest3 with heq3 hrest4
              rw [← heq1] at hb1a hb1b
              rw [show pos + 1 + 1 = pos + 2 by omega] at heq2 heq3 hrest4
              rw [show pos + 2 + 1 = pos + 3 by omega] at heq3 hrest4
              rw [← heq2] at hb2; rw [← heq3] at hb3
              have hstep : quic_checked_utf8_step_typed buf pos end_v = 4 := by
                unfold quic_checked_utf8_step_typed
                rw [heq0]
                have hc1 : (decide ((244 : Int) ≥ 0) && decide ((244 : Int) ≤ 127)) = false := by decide
                have hc2 : (decide ((244 : Int) ≥ 194) && decide ((244 : Int) ≤ 223)) = false := by decide
                have hc4 : ((decide ((244 : Int) ≥ 225) && decide ((244 : Int) ≤ 236)) ||
                            (decide ((244 : Int) ≥ 238) && decide ((244 : Int) ≤ 239))) = false := by decide
                have hc7 : (decide ((244 : Int) ≥ 241) && decide ((244 : Int) ≤ 243)) = false := by decide
                have hct1 : (decide (quic_checked_get_u8_typed buf (pos + 1) ≥ 128) &&
                             decide (quic_checked_get_u8_typed buf (pos + 1) ≤ 143)) = true := by
                  simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
                have hct2 : quic_checked_utf8_cont_p_typed (quic_checked_get_u8_typed buf (pos + 2)) = true :=
                  (utf8_cont_iff _).mpr hb2
                have hct3 : quic_checked_utf8_cont_p_typed (quic_checked_get_u8_typed buf (pos + 3)) = true :=
                  (utf8_cont_iff _).mpr hb3
                simp only [hc1, hc2, hc4, hc7, Bool.false_eq_true, show ¬ ((244 : Int) = 224) by omega,
                           show ¬ ((244 : Int) = 237) by omega, show ¬ ((244 : Int) = 240) by omega,
                           show pos + 4 ≤ end_v by omega, hct1, hct2, hct3, ↓reduceDIte]
              simp only [hstep, show ¬ ((4 : Int) ≤ 0) by omega, ↓reduceDIte]
              rw [show pos + 3 + 1 = pos + 4 by omega] at hrest4
              exact ih k4 (by omega) buf (pos + 4) end_v (rem - 1) (by omega) (by omega) hend (by omega) (by omega)
                (hrest4 ▸ hrest)

/-- Full bidirectional soundness & completeness of `quic-utf8-valid?` against RFC 3629 §4. -/
theorem quic_utf8_valid_iff_rfc3629 (buf : List Int) (pos n : Int) :
    quic_checked_quic_utf8_valid_p_typed buf pos n = true ↔
      0 ≤ pos ∧ 0 ≤ n ∧ pos + n ≤ aU8VecLenTyped buf ∧
      Rfc3629Valid (quicBufSlice buf pos n.toNat) := by
  have utf8_loop_sound : ∀ (m : Nat) (buf : List Int) (pos end_v : Int) (hrem : (m : Int) ≥ 0),
      quic_checked_utf8_valid_loop_typed buf pos end_v (m : Int) hrem = true →
      pos ≤ end_v ∧ Rfc3629Valid (quicBufSlice buf pos (end_v - pos).toNat) := by
    intro m; induction m with
    | zero =>
      intro buf pos end_v hrem hok
      rw [quic_checked_utf8_valid_loop_typed] at hok
      by_cases heq : pos = end_v
      · subst heq; rw [Int.sub_self]; exact ⟨by omega, Rfc3629Valid.nil⟩
      · simp only [heq, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte] at hok; cases hok
    | succ m ih =>
      intro buf pos end_v hrem hok
      rw [quic_checked_utf8_valid_loop_typed] at hok
      by_cases heq : pos = end_v
      · subst heq; rw [Int.sub_self]; exact ⟨by omega, Rfc3629Valid.nil⟩
      · simp only [heq, show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte] at hok
        by_cases hbad : (((decide (pos < 0)) || (decide (pos > end_v))) || (decide (pos ≥ aU8VecLenTyped buf))) = true
        · simp only [hbad, ↓reduceDIte] at hok; cases hok
        · simp only [Bool.eq_false_iff.mpr hbad, Bool.false_eq_true, ↓reduceDIte] at hok
          have hlt : pos < end_v := by
            have hf := Bool.eq_false_iff.mpr hbad
            simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at hf; omega
          by_cases hst0 : quic_checked_utf8_step_typed buf pos end_v ≤ 0
          · simp only [hst0, ↓reduceDIte] at hok; cases hok
          · simp only [hst0, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, ↓reduceDIte] at hok
            have hs := quic_utf8_step_rfc3629_sound buf pos end_v hlt (by omega)
            dsimp only at hs
            have hrec := ih buf (pos + quic_checked_utf8_step_typed buf pos end_v) end_v (by omega) hok
            rcases hs.2 with ⟨hk, hb0a, hb0b⟩ | ⟨hk, hb0a, hb0b, hb1a, hb1b⟩ |
                ⟨hk, hb2a, hb2b, h3⟩ | ⟨hk, hb2a, hb2b, hb3a, hb3b, h4⟩
            · rw [hk] at hs hrec
              have hsub : (end_v - pos).toNat = (end_v - (pos + 1)).toNat + 1 := by omega
              rw [hsub, quicBufSlice_cons_step]
              exact ⟨by omega, Rfc3629Valid.one hb0a hb0b hrec.2⟩
            · rw [hk] at hs hrec
              have hsub : (end_v - pos).toNat = (end_v - (pos + 2)).toNat + 2 := by omega
              rw [hsub, quicBufSlice_cons_step, quicBufSlice_cons_step, show pos + 1 + 1 = pos + 2 by omega]
              exact ⟨by omega, Rfc3629Valid.two hb0a hb0b ⟨hb1a, hb1b⟩ hrec.2⟩
            · rw [hk] at hs hrec
              have hsub : (end_v - pos).toNat = (end_v - (pos + 3)).toNat + 3 := by omega
              rw [hsub, quicBufSlice_cons_step, quicBufSlice_cons_step, quicBufSlice_cons_step,
                  show pos + 1 + 1 = pos + 2 by omega, show pos + 2 + 1 = pos + 3 by omega]
              rcases h3 with ⟨he, h1a, h1b⟩ | ⟨hm, h1a, h1b⟩ | ⟨he, h1a, h1b⟩
              · rw [he]; exact ⟨by omega, Rfc3629Valid.three_e0 h1a h1b ⟨hb2a, hb2b⟩ hrec.2⟩
              · exact ⟨by omega, Rfc3629Valid.three_mid hm ⟨h1a, h1b⟩ ⟨hb2a, hb2b⟩ hrec.2⟩
              · rw [he]; exact ⟨by omega, Rfc3629Valid.three_ed h1a h1b ⟨hb2a, hb2b⟩ hrec.2⟩
            · rw [hk] at hs hrec
              have hsub : (end_v - pos).toNat = (end_v - (pos + 4)).toNat + 4 := by omega
              rw [hsub, quicBufSlice_cons_step, quicBufSlice_cons_step, quicBufSlice_cons_step, quicBufSlice_cons_step,
                  show pos + 1 + 1 = pos + 2 by omega, show pos + 2 + 1 = pos + 3 by omega,
                  show pos + 3 + 1 = pos + 4 by omega]
              rcases h4 with ⟨he, h1a, h1b⟩ | ⟨ha, hb, h1a, h1b⟩ | ⟨he, h1a, h1b⟩
              · rw [he]; exact ⟨by omega, Rfc3629Valid.four_f0 h1a h1b ⟨hb2a, hb2b⟩ ⟨hb3a, hb3b⟩ hrec.2⟩
              · exact ⟨by omega, Rfc3629Valid.four_mid ha hb ⟨h1a, h1b⟩ ⟨hb2a, hb2b⟩ ⟨hb3a, hb3b⟩ hrec.2⟩
              · rw [he]; exact ⟨by omega, Rfc3629Valid.four_f4 h1a h1b ⟨hb2a, hb2b⟩ ⟨hb3a, hb3b⟩ hrec.2⟩
  constructor
  · intro hok
    unfold quic_checked_quic_utf8_valid_p_typed at hok
    by_cases hsp : quic_checked_check_span_typed (aU8VecLenTyped buf) pos n = true
    · have hr := (check_span_iff _ _ _).mp hsp
      simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok
      have hcast : (n.toNat : Int) = n := by omega
      have hok' : quic_checked_utf8_valid_loop_typed buf pos (pos + n) (n.toNat : Int) (by omega) = true := by
        simpa [hcast] using hok
      have hs := utf8_loop_sound n.toNat buf pos (pos + n) (by omega) hok'
      have heq : (pos + n - pos).toNat = n.toNat := by omega
      rw [heq] at hs
      exact ⟨hr.2.1, hr.2.2.2.1, by omega, hs.2⟩
    · simp only [Bool.eq_false_iff.mpr hsp, Bool.not_false, ↓reduceDIte] at hok; cases hok
  · intro ⟨hpos, hn, hlen, hrf⟩
    have hsp : quic_checked_check_span_typed (aU8VecLenTyped buf) pos n = true := by
      rw [check_span_iff]; have := u8Len_nonneg buf; omega
    unfold quic_checked_quic_utf8_valid_p_typed
    simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    exact utf8_loop_complete n.toNat buf pos (pos + n) n (by omega) hpos hlen (by omega) (by omega) hrf

theorem quic_utf8_valid_bounds_and_ascii (buf : List Int) (pos n : Int) :
    (quic_checked_quic_utf8_valid_p_typed buf pos n = true →
      quic_checked_check_span_typed (aU8VecLenTyped buf) pos n = true) ∧
    (quic_checked_check_span_typed (aU8VecLenTyped buf) pos n = true →
      (∀ i, pos ≤ i → i < pos + n → quic_checked_get_u8_typed buf i ≤ 127) →
      quic_checked_quic_utf8_valid_p_typed buf pos n = true) := by
  constructor
  · intro hok; unfold quic_checked_quic_utf8_valid_p_typed at hok
    cases hc : quic_checked_check_span_typed (aU8VecLenTyped buf) pos n
    · simp only [hc, Bool.not_false, ↓reduceDIte] at hok; cases hok
    · rfl
  · intro hsp hascii
    have hr := (check_span_iff _ _ _).mp hsp
    unfold quic_checked_quic_utf8_valid_p_typed
    simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    exact utf8_valid_loop_ascii buf pos (pos + n) n (by omega) hr.2.1 (by omega) (by omega) (by omega) hascii

/-! ## Section 4: RFC 9000 §19 Decrypted Frame Validator Invariants -/

theorem quic_ack_range_no_underflow (ghi glo rhi rlo shi slo : Int) :
    (quic_checked_ack_range_valid_p_typed ghi glo rhi rlo shi slo = true ↔
      quic_checked_quic_u62_valid_p_typed ghi glo = true ∧
      quic_checked_quic_u62_valid_p_typed rhi rlo = true ∧
      quic_checked_quic_u62_valid_p_typed shi slo = true ∧
      u62Val ghi glo + 2 + u62Val rhi rlo ≤ u62Val shi slo) ∧
    (quic_checked_ack_range_valid_p_typed ghi glo rhi rlo shi slo = true →
      let nhi := quic_checked_ack_next_shi_typed ghi glo rhi rlo shi slo
      let nlo := quic_checked_ack_next_slo_typed glo rlo slo
      quic_checked_quic_u62_valid_p_typed nhi nlo = true ∧
      u62Val nhi nlo = u62Val shi slo - (u62Val ghi glo + 2 + u62Val rhi rlo) ∧
      aRet61 (AVal.int nhi) = AVal.int nhi ∧
      aRet61 (AVal.int nlo) = AVal.int nlo) := by
  have hiff : quic_checked_ack_range_valid_p_typed ghi glo rhi rlo shi slo = true ↔
      quic_checked_quic_u62_valid_p_typed ghi glo = true ∧
      quic_checked_quic_u62_valid_p_typed rhi rlo = true ∧
      quic_checked_quic_u62_valid_p_typed shi slo = true ∧
      u62Val ghi glo + 2 + u62Val rhi rlo ≤ u62Val shi slo := by
    unfold quic_checked_ack_range_valid_p_typed
    by_cases hfit : quic_checked_quic_u62_add_fits_p_typed ghi glo 0 2 = true
    · have ⟨hgv, _, hgf⟩ := (quic_u62_add_fits_iff_val ghi glo 0 2).mp hfit
      have hgr := (quic_u62_valid_iff ghi glo).mp hgv
      have hg2v : quic_checked_quic_u62_valid_p_typed
          (quic_checked_u62_add_hi_typed ghi glo 0 2)
          (quic_checked_u62_add_lo_typed glo 2) = true := by
        rw [quic_u62_valid_iff]; unfold quic_checked_u62_add_hi_typed quic_checked_u62_add_lo_typed u62Val at *
        by_cases hc : glo + 2 ≥ 4294967296 <;> simp only [hc, ↓reduceDIte] <;> omega
      have hg2val : u62Val (quic_checked_u62_add_hi_typed ghi glo 0 2)
          (quic_checked_u62_add_lo_typed glo 2) = u62Val ghi glo + 2 := by
        unfold quic_checked_u62_add_hi_typed quic_checked_u62_add_lo_typed u62Val
        by_cases hc : glo + 2 ≥ 4294967296 <;> simp only [hc, ↓reduceDIte] <;> omega
      simp only [hfit, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      by_cases hle1 : quic_checked_quic_u62_le_p_typed
          (quic_checked_u62_add_hi_typed ghi glo 0 2)
          (quic_checked_u62_add_lo_typed glo 2) shi slo = true
      · have ⟨_, hsv, hle1v⟩ := (quic_u62_le_iff_val _ _ _ _).mp hle1
        have hsub := quic_u62_sub_no_underflow shi slo
          (quic_checked_u62_add_hi_typed ghi glo 0 2)
          (quic_checked_u62_add_lo_typed glo 2) hle1
        simp only [hle1, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, quic_u62_le_iff_val,
                   hsub.1, hsub.2.1, hg2val, hgv, hsv, true_and, and_true]
        constructor <;> intro h
        · exact ⟨h.1, by omega⟩
        · exact ⟨h.1, by omega⟩
      · have hle1f := Bool.eq_false_iff.mpr hle1
        simp only [hle1f, Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
        rintro ⟨_, hrv, hsv, hle⟩
        have hrr := (quic_u62_valid_iff rhi rlo).mp hrv
        have hsr := (quic_u62_valid_iff shi slo).mp hsv
        apply hle1; rw [quic_u62_le_iff_val]
        refine ⟨hg2v, hsv, ?_⟩; unfold u62Val at *; omega
    · have hfitf := Bool.eq_false_iff.mpr hfit
      simp only [hfitf, Bool.not_false, ↓reduceDIte, Bool.false_eq_true, false_iff]
      rintro ⟨hgv, hrv, hsv, hle⟩
      have hgr := (quic_u62_valid_iff ghi glo).mp hgv
      have hrr := (quic_u62_valid_iff rhi rlo).mp hrv
      have hsr := (quic_u62_valid_iff shi slo).mp hsv
      apply hfit; rw [quic_u62_add_fits_iff_val]
      refine ⟨hgv, (quic_u62_valid_iff 0 2).mpr (by omega), ?_⟩
      unfold u62Val at *; omega
  refine ⟨hiff, fun hok => ?_⟩
  have ⟨hgv, hrv, hsv, hle⟩ := hiff.mp hok
  have hgr := (quic_u62_valid_iff ghi glo).mp hgv
  have hrr := (quic_u62_valid_iff rhi rlo).mp hrv
  have hsr := (quic_u62_valid_iff shi slo).mp hsv
  have hfit : quic_checked_quic_u62_add_fits_p_typed ghi glo 0 2 = true := by
    rw [quic_u62_add_fits_iff_val]
    refine ⟨hgv, (quic_u62_valid_iff 0 2).mpr (by omega), ?_⟩; unfold u62Val at *; omega
  have hg2v : quic_checked_quic_u62_valid_p_typed
      (quic_checked_u62_add_hi_typed ghi glo 0 2)
      (quic_checked_u62_add_lo_typed glo 2) = true := by
    rw [quic_u62_valid_iff]; unfold quic_checked_u62_add_hi_typed quic_checked_u62_add_lo_typed u62Val at *
    by_cases hc : glo + 2 ≥ 4294967296 <;> simp only [hc, ↓reduceDIte] <;> omega
  have hg2val : u62Val (quic_checked_u62_add_hi_typed ghi glo 0 2)
      (quic_checked_u62_add_lo_typed glo 2) = u62Val ghi glo + 2 := by
    unfold quic_checked_u62_add_hi_typed quic_checked_u62_add_lo_typed u62Val
    by_cases hc : glo + 2 ≥ 4294967296 <;> simp only [hc, ↓reduceDIte] <;> omega
  have hle1 : quic_checked_quic_u62_le_p_typed
      (quic_checked_u62_add_hi_typed ghi glo 0 2)
      (quic_checked_u62_add_lo_typed glo 2) shi slo = true := by
    rw [quic_u62_le_iff_val]; refine ⟨hg2v, hsv, ?_⟩; unfold u62Val at *; omega
  have hsub1 := quic_u62_sub_no_underflow shi slo
    (quic_checked_u62_add_hi_typed ghi glo 0 2)
    (quic_checked_u62_add_lo_typed glo 2) hle1
  have hle2 : quic_checked_quic_u62_le_p_typed rhi rlo
      (quic_checked_u62_sub_hi_typed shi slo
        (quic_checked_u62_add_hi_typed ghi glo 0 2) (quic_checked_u62_add_lo_typed glo 2))
      (quic_checked_u62_sub_lo_typed slo (quic_checked_u62_add_lo_typed glo 2)) = true := by
    rw [quic_u62_le_iff_val]; refine ⟨hrv, hsub1.1, ?_⟩; rw [hsub1.2.1, hg2val]; omega
  have hsub2 := quic_u62_sub_no_underflow _ _ rhi rlo hle2
  unfold quic_checked_ack_next_shi_typed quic_checked_ack_next_slo_typed
  dsimp only
  refine ⟨hsub2.1, ?_, hsub2.2.2.1, hsub2.2.2.2⟩
  rw [hsub2.2.1, hsub1.2.1, hg2val]; omega

/-- Independent multi-range ACK monotonicity specification (RFC 9000 §19.3.1). -/
inductive QuicValidAckRanges (buf : List Int) (end_v : Int) (strict : Bool) :
    Int → Int → Nat → Int → Prop where
  | nil {pos s : Int} : QuicValidAckRanges buf end_v strict pos s 0 pos
  | cons {pos p1 p2 s nx : Int} {rem : Nat} :
      quic_checked_scan_varint_next_typed buf pos end_v strict = p1 → 0 ≤ p1 →
      quic_checked_scan_varint_next_typed buf p1 end_v strict = p2 → 0 ≤ p2 →
      u62Val (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) + 2 +
        u62Val (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1) ≤ s →
      QuicValidAckRanges buf end_v strict p2
        (s - (u62Val (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) + 2 +
              u62Val (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1)))
        rem nx →
      QuicValidAckRanges buf end_v strict pos s (rem + 1) nx

/-- Complete inductive multi-range monotonicity soundness of `ack-ranges-loop`. -/
theorem quic_ack_ranges_loop_sound (m : Nat) :
    ∀ (buf : List Int) (pos end_v : Int) (strict : Bool) (shi slo : Int) (hrem : (m : Int) ≥ 0),
      quic_checked_quic_u62_valid_p_typed shi slo = true →
      0 ≤ quic_checked_ack_ranges_loop_typed buf pos end_v strict shi slo (m : Int) hrem →
      let nx := quic_checked_ack_ranges_loop_typed buf pos end_v strict shi slo (m : Int) hrem
      QuicValidAckRanges buf end_v strict pos (u62Val shi slo) m nx ∧
      pos ≤ nx ∧ (0 < m → pos < nx ∧ nx ≤ end_v) := by
  induction m with
  | zero =>
    intro buf pos end_v strict shi slo hrem _ _
    rw [quic_checked_ack_ranges_loop_typed]
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    exact ⟨QuicValidAckRanges.nil, by omega, fun h => by omega⟩
  | succ m ih =>
    intro buf pos end_v strict shi slo hrem hsv hok
    rw [quic_checked_ack_ranges_loop_typed] at hok ⊢
    simp only [show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte] at hok ⊢
    by_cases hp1 : quic_checked_scan_varint_next_typed buf pos end_v strict < 0
    · simp only [hp1, ↓reduceDIte] at hok; omega
    · simp only [hp1, ↓reduceDIte] at hok ⊢
      have hb1 := quic_scan_varint_bounds_and_aRet61 buf pos end_v strict (by omega)
      by_cases hp2 : quic_checked_scan_varint_next_typed buf
          (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict < 0
      · simp only [hp2, ↓reduceDIte] at hok; omega
      · simp only [hp2, ↓reduceDIte] at hok ⊢
        have hb2 := quic_scan_varint_bounds_and_aRet61 buf
          (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict (by omega)
        by_cases hrv : quic_checked_ack_range_valid_p_typed
            (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos)
            (quic_checked_varint_hi_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
            (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
            shi slo = true
        · simp only [hrv, Bool.not_true, Bool.false_eq_true,
                     show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, ↓reduceDIte] at hok ⊢
          have har := quic_ack_range_no_underflow
            (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos)
            (quic_checked_varint_hi_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
            (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
            shi slo
          have hle := (har.1.mp hrv).2.2.2
          have hnxt := har.2 hrv
          dsimp only at hnxt
          have hrec := ih buf
            (quic_checked_scan_varint_next_typed buf
              (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict)
            end_v strict
            (quic_checked_ack_next_shi_typed
              (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos)
              (quic_checked_varint_hi_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
              (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
              shi slo)
            (quic_checked_ack_next_slo_typed
              (quic_checked_varint_lo_typed buf pos)
              (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
              slo)
            (by omega) hnxt.1 hok
          dsimp only at hrec
          rw [hnxt.2.1] at hrec
          refine ⟨QuicValidAckRanges.cons rfl (by omega) rfl (by omega) hle hrec.1, by omega, ?_⟩
          intro _
          cases m with
          | zero =>
            have hnil : quic_checked_ack_ranges_loop_typed buf
                (quic_checked_scan_varint_next_typed buf
                  (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict)
                end_v strict
                (quic_checked_ack_next_shi_typed
                  (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos)
                  (quic_checked_varint_hi_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
                  (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
                  shi slo)
                (quic_checked_ack_next_slo_typed
                  (quic_checked_varint_lo_typed buf pos)
                  (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
                  slo) ((0 : Nat) : Int) (by omega) =
                quic_checked_scan_varint_next_typed buf
                  (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict := by
              rw [quic_checked_ack_ranges_loop_typed]; simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
            rw [hnil]; omega
          | succ m' =>
            have hmpos := hrec.2.2 (by omega)
            exact ⟨by omega, hmpos.2⟩
        · simp only [Bool.eq_false_iff.mpr hrv, Bool.not_false, ↓reduceDIte] at hok; omega

theorem quic_scan_ack_frame_rejects_underflow_and_excess_ranges
    (buf : List Int) (pos end_v : Int) (strict has_ecn : Bool) :
    let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
    let lhi := quic_checked_varint_hi_typed buf pos
    let llo := quic_checked_varint_lo_typed buf pos
    let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict
    let p3 := quic_checked_scan_varint_next_typed buf p2 end_v strict
    let chi := quic_checked_varint_hi_typed buf p2
    let clo := quic_checked_varint_lo_typed buf p2
    let p4 := quic_checked_scan_varint_next_typed buf p3 end_v strict
    let fhi := quic_checked_varint_hi_typed buf p3
    let flo := quic_checked_varint_lo_typed buf p3
    0 ≤ p1 → 0 ≤ p2 → 0 ≤ p3 → 0 ≤ p4 →
    ((u62Val lhi llo < u62Val fhi flo →
        quic_checked_scan_ack_frame_typed buf pos end_v strict has_ecn = -7) ∧
     (u62Val fhi flo ≤ u62Val lhi llo ∧ (chi > 0 ∨ clo > (end_v - p4) / 2) →
        quic_checked_scan_ack_frame_typed buf pos end_v strict has_ecn = -2)) := by
  dsimp only; intro hp1 hp2 hp3 hp4
  let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
  let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict
  let p3 := quic_checked_scan_varint_next_typed buf p2 end_v strict
  let p4 := quic_checked_scan_varint_next_typed buf p3 end_v strict
  change 0 ≤ p1 at hp1; change 0 ≤ p2 at hp2; change 0 ≤ p3 at hp3; change 0 ≤ p4 at hp4
  have hlv := varint_hi_lo_valid buf pos
  have hcv := varint_hi_lo_valid buf p2
  have hcr := (quic_u62_valid_iff _ _).mp hcv
  have hfv := varint_hi_lo_valid buf p3
  have hn1 : ¬ (p1 < 0) := by omega
  have hn2 : ¬ (p2 < 0) := by omega
  have hn3 : ¬ (p3 < 0) := by omega
  have hn4 : ¬ (p4 < 0) := by omega
  constructor
  · intro hlt
    change u62Val (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) <
           u62Val (quic_checked_varint_hi_typed buf p3) (quic_checked_varint_lo_typed buf p3) at hlt
    have hnot_le : quic_checked_quic_u62_le_p_typed
        (quic_checked_varint_hi_typed buf p3) (quic_checked_varint_lo_typed buf p3)
        (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) = false := by
      apply Bool.eq_false_iff.mpr; intro h; have := (quic_u62_le_iff_val _ _ _ _).mp h; omega
    unfold quic_checked_scan_ack_frame_typed
    simp only [p1, p2, p3, p4] at hn1 hn2 hn3 hn4 hnot_le
    simp only [hn1, hn2, hn3, hn4, hnot_le, Bool.not_false, ↓reduceDIte]
  · intro ⟨hle, hbig⟩
    change u62Val (quic_checked_varint_hi_typed buf p3) (quic_checked_varint_lo_typed buf p3) ≤
           u62Val (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) at hle
    change quic_checked_varint_hi_typed buf p2 > 0 ∨
           quic_checked_varint_lo_typed buf p2 > (end_v - p4) / 2 at hbig
    have hle_t : quic_checked_quic_u62_le_p_typed
        (quic_checked_varint_hi_typed buf p3) (quic_checked_varint_lo_typed buf p3)
        (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) = true := by
      rw [quic_u62_le_iff_val]; exact ⟨hfv, hlv, hle⟩
    have hclo_nn : ¬ (quic_checked_varint_lo_typed buf p2 < 0) := by omega
    have hor : (decide (quic_checked_varint_hi_typed buf p2 > 0) ||
      decide (quic_checked_varint_lo_typed buf p2 > (end_v - p4) / 2)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbig
    unfold quic_checked_scan_ack_frame_typed
    simp only [p1, p2, p3, p4] at hn1 hn2 hn3 hn4 hle_t hclo_nn hor
    simp only [hn1, hn2, hn3, hn4, hle_t, Bool.not_true, Bool.false_eq_true, hclo_nn,
               fdiv_pos_eq _ 2 (by omega), hor, ↓reduceDIte]

theorem quic_scan_crypto_frame_rejects_u62_overflow_and_truncation
    (buf : List Int) (pos end_v : Int) (strict : Bool) :
    let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
    let ohi := quic_checked_varint_hi_typed buf pos
    let olo := quic_checked_varint_lo_typed buf pos
    let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict
    let lhi := quic_checked_varint_hi_typed buf p1
    let llo := quic_checked_varint_lo_typed buf p1
    (0 ≤ p1 → 0 ≤ p2 →
      (u62Val ohi olo + u62Val lhi llo > 4611686018427387903 →
        quic_checked_scan_crypto_frame_typed buf pos end_v strict = -8) ∧
      (u62Val ohi olo + u62Val lhi llo ≤ 4611686018427387903 ∧
       quic_checked_u62_fits_rem_p_typed lhi llo (end_v - p2) = false →
        quic_checked_scan_crypto_frame_typed buf pos end_v strict = -2)) ∧
    (0 ≤ quic_checked_scan_crypto_frame_typed buf pos end_v strict →
      pos < quic_checked_scan_crypto_frame_typed buf pos end_v strict ∧
      quic_checked_scan_crypto_frame_typed buf pos end_v strict ≤ end_v ∧
      u62Val ohi olo + u62Val lhi llo ≤ 4611686018427387903) := by
  dsimp only
  have hov := varint_hi_lo_valid buf pos
  have hlv := varint_hi_lo_valid buf (quic_checked_scan_varint_next_typed buf pos end_v strict)
  constructor
  · intro hp1 hp2
    constructor
    · intro hovf
      have hnf : quic_checked_quic_u62_add_fits_p_typed
          (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos)
          (quic_checked_varint_hi_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
          (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict)) = false := by
        apply Bool.eq_false_iff.mpr; intro h; have := (quic_u62_add_fits_iff_val _ _ _ _).mp h; omega
      unfold quic_checked_scan_crypto_frame_typed
      simp only [show ¬ (quic_checked_scan_varint_next_typed buf pos end_v strict < 0) by omega,
                 show ¬ (quic_checked_scan_varint_next_typed buf
                   (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict < 0) by omega,
                 hnf, Bool.not_false, ↓reduceDIte]
    · intro ⟨hfit, htr⟩
      have hf : quic_checked_quic_u62_add_fits_p_typed
          (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos)
          (quic_checked_varint_hi_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
          (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict)) = true := by
        rw [quic_u62_add_fits_iff_val]; exact ⟨hov, hlv, hfit⟩
      unfold quic_checked_scan_crypto_frame_typed
      simp only [show ¬ (quic_checked_scan_varint_next_typed buf pos end_v strict < 0) by omega,
                 show ¬ (quic_checked_scan_varint_next_typed buf
                   (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict < 0) by omega,
                 hf, Bool.not_true, Bool.false_eq_true, htr, Bool.not_false, ↓reduceDIte]
  · intro hok
    unfold quic_checked_scan_crypto_frame_typed at hok ⊢
    by_cases hp1 : quic_checked_scan_varint_next_typed buf pos end_v strict < 0
    · simp only [hp1, ↓reduceDIte] at hok; omega
    · simp only [hp1, ↓reduceDIte] at hok ⊢
      have hb1 := quic_scan_varint_bounds_and_aRet61 buf pos end_v strict (by omega)
      by_cases hp2 : quic_checked_scan_varint_next_typed buf
          (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict < 0
      · simp only [hp2, ↓reduceDIte] at hok; omega
      · simp only [hp2, ↓reduceDIte] at hok ⊢
        have hb2 := quic_scan_varint_bounds_and_aRet61 buf
          (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict (by omega)
        by_cases hfit : quic_checked_quic_u62_add_fits_p_typed
            (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos)
            (quic_checked_varint_hi_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
            (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict)) = true
        · have hfv := (quic_u62_add_fits_iff_val _ _ _ _).mp hfit
          simp only [hfit, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
          by_cases hrem : quic_checked_u62_fits_rem_p_typed
              (quic_checked_varint_hi_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
              (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
              (end_v - quic_checked_scan_varint_next_typed buf
                (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict) = true
          · simp only [hrem, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
            unfold quic_checked_u62_fits_rem_p_typed at hrem
            simp only [Bool.and_eq_true, decide_eq_true_eq] at hrem
            exact ⟨by omega, by omega, hfv.2.2⟩
          · simp only [Bool.eq_false_iff.mpr hrem, Bool.not_false, ↓reduceDIte] at hok; omega
        · simp only [Bool.eq_false_iff.mpr hfit, Bool.not_false, ↓reduceDIte] at hok; omega

theorem quic_scan_stream_frame_rejects_u62_overflow_and_bounds
    (buf : List Int) (pos end_v flags : Int) (strict : Bool) :
    (0 ≤ quic_checked_scan_stream_frame_typed buf pos end_v strict flags →
      pos < quic_checked_scan_stream_frame_typed buf pos end_v strict flags ∧
      quic_checked_scan_stream_frame_typed buf pos end_v strict flags ≤ end_v) ∧
    (let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
     let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict
     let p3 := quic_checked_scan_varint_next_typed buf p2 end_v strict
     flags ≥ 4 → (flags / 2) % 2 = 1 → 0 ≤ p1 → 0 ≤ p2 → 0 ≤ p3 →
     u62Val (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1) +
     u62Val (quic_checked_varint_hi_typed buf p2) (quic_checked_varint_lo_typed buf p2) >
       4611686018427387903 →
     quic_checked_scan_stream_frame_typed buf pos end_v strict flags = -8) := by
  constructor
  · intro hok
    unfold quic_checked_scan_stream_frame_typed at hok ⊢
    by_cases hp1 : quic_checked_scan_varint_next_typed buf pos end_v strict < 0
    · simp only [hp1, ↓reduceDIte] at hok; omega
    · simp only [hp1, ↓reduceDIte] at hok ⊢
      have hb1 := quic_scan_varint_bounds_and_aRet61 buf pos end_v strict (by omega)
      by_cases hoff : flags ≥ 4
      · have hdoff : decide (flags ≥ 4) = true := decide_eq_true hoff
        simp only [hdoff, ↓reduceDIte] at hok ⊢
        by_cases hp2 : quic_checked_scan_varint_next_typed buf
            (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict < 0
        · simp only [hp2, ↓reduceDIte] at hok; omega
        · simp only [hp2, ↓reduceDIte] at hok ⊢
          have hb2 := quic_scan_varint_bounds_and_aRet61 buf
            (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict (by omega)
          by_cases hlen : decide ((flags.fdiv 2).fmod 2 = 1) = true
          · simp only [hlen, ↓reduceDIte] at hok ⊢
            by_cases hp3 : quic_checked_scan_varint_next_typed buf
                (quic_checked_scan_varint_next_typed buf
                  (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict) end_v strict < 0
            · simp only [hp3, ↓reduceDIte] at hok; omega
            · simp only [hp3, ↓reduceDIte] at hok ⊢
              have hb3 := quic_scan_varint_bounds_and_aRet61 buf
                (quic_checked_scan_varint_next_typed buf
                  (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict) end_v strict (by omega)
              by_cases hadd : (!quic_checked_quic_u62_add_fits_p_typed
                  (quic_checked_varint_hi_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
                  (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
                  (quic_checked_varint_hi_typed buf (quic_checked_scan_varint_next_typed buf
                    (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict))
                  (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf
                    (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict))) = true
              · simp only [hadd, ↓reduceDIte] at hok; omega
              · simp only [Bool.eq_false_iff.mpr hadd, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
                by_cases hrem : quic_checked_u62_fits_rem_p_typed
                    (quic_checked_varint_hi_typed buf (quic_checked_scan_varint_next_typed buf
                      (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict))
                    (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf
                      (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict))
                    (end_v - quic_checked_scan_varint_next_typed buf (quic_checked_scan_varint_next_typed buf
                      (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict) end_v strict) = true
                · simp only [hrem, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
                  unfold quic_checked_u62_fits_rem_p_typed at hrem
                  simp only [Bool.and_eq_true, decide_eq_true_eq] at hrem; omega
                · simp only [Bool.eq_false_iff.mpr hrem, Bool.not_false, ↓reduceDIte] at hok; omega
          · simp only [Bool.eq_false_iff.mpr hlen, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
            by_cases hadd : (!quic_checked_quic_u62_add_fits_p_typed
                (quic_checked_varint_hi_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
                (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
                0 (end_v - quic_checked_scan_varint_next_typed buf
                  (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict)) = true
            · simp only [hadd, ↓reduceDIte] at hok; omega
            · simp only [Bool.eq_false_iff.mpr hadd, Bool.false_eq_true, ↓reduceDIte] at hok ⊢; omega
      · have hdoff : decide (flags ≥ 4) = false := decide_eq_false hoff
        simp only [hdoff, Bool.false_eq_true, ↓reduceDIte, hp1] at hok ⊢
        by_cases hlen : decide ((flags.fdiv 2).fmod 2 = 1) = true
        · simp only [hlen, ↓reduceDIte] at hok ⊢
          by_cases hp3 : quic_checked_scan_varint_next_typed buf
              (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict < 0
          · simp only [hp3, ↓reduceDIte] at hok; omega
          · simp only [hp3, ↓reduceDIte] at hok ⊢
            have hb3 := quic_scan_varint_bounds_and_aRet61 buf
              (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict (by omega)
            by_cases hadd : (!quic_checked_quic_u62_add_fits_p_typed 0 0
                (quic_checked_varint_hi_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
                (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))) = true
            · simp only [hadd, ↓reduceDIte] at hok; omega
            · simp only [Bool.eq_false_iff.mpr hadd, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
              by_cases hrem : quic_checked_u62_fits_rem_p_typed
                  (quic_checked_varint_hi_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
                  (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
                  (end_v - quic_checked_scan_varint_next_typed buf
                    (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict) = true
              · simp only [hrem, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
                unfold quic_checked_u62_fits_rem_p_typed at hrem
                simp only [Bool.and_eq_true, decide_eq_true_eq] at hrem; omega
              · simp only [Bool.eq_false_iff.mpr hrem, Bool.not_false, ↓reduceDIte] at hok; omega
        · simp only [Bool.eq_false_iff.mpr hlen, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
          by_cases hadd : (!quic_checked_quic_u62_add_fits_p_typed 0 0 0
              (end_v - quic_checked_scan_varint_next_typed buf pos end_v strict)) = true
          · simp only [hadd, ↓reduceDIte] at hok; omega
          · simp only [Bool.eq_false_iff.mpr hadd, Bool.false_eq_true, ↓reduceDIte] at hok ⊢; omega
  · dsimp only; intro hoff hlen hp1 hp2 hp3 hovf
    let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
    let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict
    let p3 := quic_checked_scan_varint_next_typed buf p2 end_v strict
    change 0 ≤ p1 at hp1; change 0 ≤ p2 at hp2; change 0 ≤ p3 at hp3
    change u62Val (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1) +
           u62Val (quic_checked_varint_hi_typed buf p2) (quic_checked_varint_lo_typed buf p2) >
             4611686018427387903 at hovf
    have hn1 : ¬ (p1 < 0) := by omega
    have hn2 : ¬ (p2 < 0) := by omega
    have hn3 : ¬ (p3 < 0) := by omega
    have hnf : quic_checked_quic_u62_add_fits_p_typed
        (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1)
        (quic_checked_varint_hi_typed buf p2) (quic_checked_varint_lo_typed buf p2) = false := by
      apply Bool.eq_false_iff.mpr; intro h; have := (quic_u62_add_fits_iff_val _ _ _ _).mp h; omega
    unfold quic_checked_scan_stream_frame_typed
    simp only [p1, p2, p3] at hn1 hn2 hn3 hnf
    simp only [hn1, decide_eq_true hoff, fdiv_pos_eq _ 2 (by omega), fmod_pos_eq _ 2 (by omega),
               decide_eq_true hlen, hn2, hn3, hnf, Bool.not_false, ↓reduceDIte]

theorem quic_scan_max_streams_rejects_over_2p60 (buf : List Int) (pos end_v : Int) (strict : Bool)
    (hp1 : 0 ≤ quic_checked_scan_varint_next_typed buf pos end_v strict) :
    let hi := quic_checked_varint_hi_typed buf pos
    let lo := quic_checked_varint_lo_typed buf pos
    (u62Val hi lo > 1152921504606846976 →
      quic_checked_scan_max_streams_frame_typed buf pos end_v strict = -10) ∧
    (u62Val hi lo ≤ 1152921504606846976 →
      quic_checked_scan_max_streams_frame_typed buf pos end_v strict =
        quic_checked_scan_varint_next_typed buf pos end_v strict) := by
  have hv := varint_hi_lo_valid buf pos
  dsimp only; constructor
  · intro hgt
    have hnf : quic_checked_quic_u62_le_2p60_p_typed
        (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) = false := by
      apply Bool.eq_false_iff.mpr; intro h; have := (quic_u62_le_2p60_iff_val _ _).mp h; omega
    unfold quic_checked_scan_max_streams_frame_typed
    simp only [show ¬ (quic_checked_scan_varint_next_typed buf pos end_v strict < 0) by omega,
               hnf, Bool.false_eq_true, ↓reduceDIte]
  · intro hle
    have ht : quic_checked_quic_u62_le_2p60_p_typed
        (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) = true := by
      rw [quic_u62_le_2p60_iff_val]; exact ⟨hv, hle⟩
    unfold quic_checked_scan_max_streams_frame_typed
    simp only [show ¬ (quic_checked_scan_varint_next_typed buf pos end_v strict < 0) by omega,
               ht, ↓reduceDIte]

theorem quic_scan_new_cid_enforces_retire_and_cid_len
    (buf : List Int) (pos end_v : Int) (strict : Bool) :
    let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
    let shi := quic_checked_varint_hi_typed buf pos
    let slo := quic_checked_varint_lo_typed buf pos
    let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict
    let rhi := quic_checked_varint_hi_typed buf p1
    let rlo := quic_checked_varint_lo_typed buf p1
    0 ≤ p1 → 0 ≤ p2 →
    ((u62Val rhi rlo > u62Val shi slo →
        quic_checked_scan_new_cid_frame_typed buf pos end_v strict = -11) ∧
     (u62Val rhi rlo ≤ u62Val shi slo ∧ p2 < end_v ∧
      (quic_checked_get_u8_typed buf p2 < 1 ∨ quic_checked_get_u8_typed buf p2 > 20) →
        quic_checked_scan_new_cid_frame_typed buf pos end_v strict = -6) ∧
     (u62Val rhi rlo ≤ u62Val shi slo ∧ p2 < end_v ∧
      1 ≤ quic_checked_get_u8_typed buf p2 ∧ quic_checked_get_u8_typed buf p2 ≤ 20 ∧
      end_v - (p2 + 1) < quic_checked_get_u8_typed buf p2 + 16 →
        quic_checked_scan_new_cid_frame_typed buf pos end_v strict = -2)) := by
  dsimp only; intro hp1 hp2
  let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
  let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict
  change 0 ≤ p1 at hp1; change 0 ≤ p2 at hp2
  have hn1 : ¬ (p1 < 0) := by omega
  have hn2 : ¬ (p2 < 0) := by omega
  have hsv := varint_hi_lo_valid buf pos
  have hrv := varint_hi_lo_valid buf p1
  refine ⟨?_, ?_, ?_⟩
  · intro hgt
    change u62Val (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1) >
           u62Val (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) at hgt
    have hnf : quic_checked_quic_u62_le_p_typed
        (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1)
        (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) = false := by
      apply Bool.eq_false_iff.mpr; intro h; have := (quic_u62_le_iff_val _ _ _ _).mp h; omega
    unfold quic_checked_scan_new_cid_frame_typed
    simp only [p1, p2] at hn1 hn2 hnf
    simp only [hn1, hn2, hnf, Bool.not_false, ↓reduceDIte]
  · intro ⟨hle, hlt, hcid⟩
    change u62Val (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1) ≤
           u62Val (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) at hle
    change p2 < end_v at hlt
    change quic_checked_get_u8_typed buf p2 < 1 ∨ quic_checked_get_u8_typed buf p2 > 20 at hcid
    have ht : quic_checked_quic_u62_le_p_typed
        (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1)
        (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) = true := by
      rw [quic_u62_le_iff_val]; exact ⟨hrv, hsv, hle⟩
    have hge : ¬ (p2 ≥ end_v) := by omega
    have hor : (decide (quic_checked_get_u8_typed buf p2 < 1) ||
                decide (quic_checked_get_u8_typed buf p2 > 20)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hcid
    unfold quic_checked_scan_new_cid_frame_typed
    simp only [p1, p2] at hn1 hn2 ht hge hor
    simp only [hn1, hn2, ht, Bool.not_true, Bool.false_eq_true, hge, hor, ↓reduceDIte]
  · intro ⟨hle, hlt, hc1, hc20, htr⟩
    change u62Val (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1) ≤
           u62Val (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) at hle
    change p2 < end_v at hlt
    change 1 ≤ quic_checked_get_u8_typed buf p2 at hc1
    change quic_checked_get_u8_typed buf p2 ≤ 20 at hc20
    have ht : quic_checked_quic_u62_le_p_typed
        (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1)
        (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) = true := by
      rw [quic_u62_le_iff_val]; exact ⟨hrv, hsv, hle⟩
    have hge : ¬ (p2 ≥ end_v) := by omega
    have hnor : (decide (quic_checked_get_u8_typed buf p2 < 1) ||
                 decide (quic_checked_get_u8_typed buf p2 > 20)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold quic_checked_scan_new_cid_frame_typed
    simp only [p1, p2] at hn1 hn2 ht hge hnor
    simp only [hn1, hn2, ht, Bool.not_true, Bool.false_eq_true, hge, hnor, htr, ↓reduceDIte]

theorem quic_scan_new_token_rejects_zero_len (buf : List Int) (pos end_v : Int) (strict : Bool)
    (hp1 : 0 ≤ quic_checked_scan_varint_next_typed buf pos end_v strict)
    (hhi0 : quic_checked_varint_hi_typed buf pos = 0)
    (hlo0 : quic_checked_varint_lo_typed buf pos = 0) :
    quic_checked_scan_new_token_frame_typed buf pos end_v strict = -9 := by
  unfold quic_checked_scan_new_token_frame_typed
  simp only [show ¬ (quic_checked_scan_varint_next_typed buf pos end_v strict < 0) by omega,
             hhi0, hlo0, decide_true, Bool.and_self, ↓reduceDIte]

/-- Independent RFC 9000 §19.19 CONNECTION_CLOSE (`0x1C` transport vs `0x1D` application) layout + UTF-8 spec. -/
def QuicValidCloseFrame (buf : List Int) (pos end_v : Int)
    (strict is_transport check_utf8 : Bool) (nx : Int) : Prop :=
  let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
  if is_transport = true then
    let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict
    let p3 := quic_checked_scan_varint_next_typed buf p2 end_v strict
    let lhi := quic_checked_varint_hi_typed buf p2
    let llo := quic_checked_varint_lo_typed buf p2
    0 ≤ p1 ∧ 0 ≤ p2 ∧ 0 ≤ p3 ∧ lhi = 0 ∧ 0 ≤ llo ∧ llo ≤ end_v - p3 ∧
    nx = p3 + llo ∧ (check_utf8 = true → Rfc3629Valid (quicBufSlice buf p3 llo.toNat))
  else
    let p3 := quic_checked_scan_varint_next_typed buf p1 end_v strict
    let lhi := quic_checked_varint_hi_typed buf p1
    let llo := quic_checked_varint_lo_typed buf p1
    0 ≤ p1 ∧ 0 ≤ p3 ∧ lhi = 0 ∧ 0 ≤ llo ∧ llo ≤ end_v - p3 ∧
    nx = p3 + llo ∧ (check_utf8 = true → Rfc3629Valid (quicBufSlice buf p3 llo.toNat))

/-- Complete soundness of `scan-close-frame` (`0x1C` 3 varints vs `0x1D` 2 varints + strict `-12` UTF-8 gate). -/
theorem quic_scan_close_frame_exact (buf : List Int) (pos end_v : Int)
    (strict is_transport check_utf8 : Bool) :
    (0 ≤ quic_checked_scan_close_frame_typed buf pos end_v strict is_transport check_utf8 →
      let nx := quic_checked_scan_close_frame_typed buf pos end_v strict is_transport check_utf8
      QuicValidCloseFrame buf pos end_v strict is_transport check_utf8 nx ∧
      pos < nx ∧ nx ≤ end_v) ∧
    (let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
     let p2 := if is_transport = true then quic_checked_scan_varint_next_typed buf p1 end_v strict else p1
     let p3 := quic_checked_scan_varint_next_typed buf p2 end_v strict
     let lhi := quic_checked_varint_hi_typed buf p2
     let llo := quic_checked_varint_lo_typed buf p2
     0 ≤ p1 → 0 ≤ p2 → 0 ≤ p3 → lhi = 0 → 0 ≤ llo → llo ≤ end_v - p3 →
     check_utf8 = true → ¬ Rfc3629Valid (quicBufSlice buf p3 llo.toNat) →
     quic_checked_scan_close_frame_typed buf pos end_v strict is_transport check_utf8 = -12) := by
  constructor
  · intro hok
    dsimp only
    unfold quic_checked_scan_close_frame_typed at hok ⊢
    by_cases hp1 : quic_checked_scan_varint_next_typed buf pos end_v strict < 0
    · simp only [hp1, ↓reduceDIte] at hok; omega
    · simp only [hp1, ↓reduceDIte] at hok ⊢
      have hb1 := quic_scan_varint_bounds_and_aRet61 buf pos end_v strict (by omega)
      cases is_transport
      · simp only [Bool.false_eq_true, hp1, ↓reduceDIte] at hok ⊢
        by_cases hp3 : quic_checked_scan_varint_next_typed buf
            (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict < 0
        · simp only [hp3, ↓reduceDIte] at hok; omega
        · simp only [hp3, ↓reduceDIte] at hok ⊢
          have hb3 := quic_scan_varint_bounds_and_aRet61 buf
            (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict (by omega)
          by_cases hrem : quic_checked_u62_fits_rem_p_typed
              (quic_checked_varint_hi_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
              (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
              (end_v - quic_checked_scan_varint_next_typed buf
                (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict) = true
          · simp only [hrem, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
            unfold quic_checked_u62_fits_rem_p_typed at hrem
            simp only [Bool.and_eq_true, decide_eq_true_eq] at hrem
            by_cases hcu : (if _h : check_utf8 = true then
                !(quic_checked_quic_utf8_valid_p_typed buf
                  (quic_checked_scan_varint_next_typed buf
                    (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict)
                  (quic_checked_varint_lo_typed buf
                    (quic_checked_scan_varint_next_typed buf pos end_v strict))) else false) = true
            · simp only [hcu, ↓reduceDIte] at hok; omega
            · simp only [Bool.eq_false_iff.mpr hcu, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
              refine ⟨?_, by omega, by omega⟩
              unfold QuicValidCloseFrame
              simp only [Bool.false_eq_true, ↓reduceIte]
              refine ⟨by omega, by omega, hrem.1.1, hrem.1.2, hrem.2, trivial, fun hct => ?_⟩
              have hu : quic_checked_quic_utf8_valid_p_typed buf
                  (quic_checked_scan_varint_next_typed buf
                    (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict)
                  (quic_checked_varint_lo_typed buf
                    (quic_checked_scan_varint_next_typed buf pos end_v strict)) = true := by
                cases h : quic_checked_quic_utf8_valid_p_typed _ _ _
                · exfalso; apply hcu; simp only [hct, h, Bool.not_false, ↓reduceDIte]
                · rfl
              exact ((quic_utf8_valid_iff_rfc3629 _ _ _).mp hu).2.2.2
          · simp only [Bool.eq_false_iff.mpr hrem, Bool.not_false, ↓reduceDIte] at hok; omega
      · simp only [↓reduceDIte] at hok ⊢
        by_cases hp2 : quic_checked_scan_varint_next_typed buf
            (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict < 0
        · simp only [hp2, ↓reduceDIte] at hok; omega
        · simp only [hp2, ↓reduceDIte] at hok ⊢
          have hb2 := quic_scan_varint_bounds_and_aRet61 buf
            (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict (by omega)
          by_cases hp3 : quic_checked_scan_varint_next_typed buf
              (quic_checked_scan_varint_next_typed buf
                (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict) end_v strict < 0
          · simp only [hp3, ↓reduceDIte] at hok; omega
          · simp only [hp3, ↓reduceDIte] at hok ⊢
            have hb3 := quic_scan_varint_bounds_and_aRet61 buf
              (quic_checked_scan_varint_next_typed buf
                (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict) end_v strict (by omega)
            by_cases hrem : quic_checked_u62_fits_rem_p_typed
                (quic_checked_varint_hi_typed buf (quic_checked_scan_varint_next_typed buf
                  (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict))
                (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf
                  (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict))
                (end_v - quic_checked_scan_varint_next_typed buf (quic_checked_scan_varint_next_typed buf
                  (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict) end_v strict) = true
            · simp only [hrem, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
              unfold quic_checked_u62_fits_rem_p_typed at hrem
              simp only [Bool.and_eq_true, decide_eq_true_eq] at hrem
              by_cases hcu : (if _h : check_utf8 = true then
                  !(quic_checked_quic_utf8_valid_p_typed buf
                    (quic_checked_scan_varint_next_typed buf (quic_checked_scan_varint_next_typed buf
                      (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict) end_v strict)
                    (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf
                      (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict))) else false) = true
              · simp only [hcu, ↓reduceDIte] at hok; omega
              · simp only [Bool.eq_false_iff.mpr hcu, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
                refine ⟨?_, by omega, by omega⟩
                unfold QuicValidCloseFrame
                simp only [↓reduceIte]
                refine ⟨by omega, by omega, by omega, hrem.1.1, hrem.1.2, hrem.2, trivial, fun hct => ?_⟩
                have hu : quic_checked_quic_utf8_valid_p_typed buf
                    (quic_checked_scan_varint_next_typed buf (quic_checked_scan_varint_next_typed buf
                      (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict) end_v strict)
                    (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf
                      (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict)) = true := by
                  cases h : quic_checked_quic_utf8_valid_p_typed _ _ _
                  · exfalso; apply hcu; simp only [hct, h, Bool.not_false, ↓reduceDIte]
                  · rfl
                exact ((quic_utf8_valid_iff_rfc3629 _ _ _).mp hu).2.2.2
            · simp only [Bool.eq_false_iff.mpr hrem, Bool.not_false, ↓reduceDIte] at hok; omega
  · dsimp only
    intro hp1 hp2 hp3 hlhi hllo0 hllor hcu hbad
    have hfit : quic_checked_u62_fits_rem_p_typed
        (quic_checked_varint_hi_typed buf (if is_transport = true then
          quic_checked_scan_varint_next_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict
          else quic_checked_scan_varint_next_typed buf pos end_v strict))
        (quic_checked_varint_lo_typed buf (if is_transport = true then
          quic_checked_scan_varint_next_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict
          else quic_checked_scan_varint_next_typed buf pos end_v strict))
        (end_v - quic_checked_scan_varint_next_typed buf (if is_transport = true then
          quic_checked_scan_varint_next_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict
          else quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict) = true := by
      unfold quic_checked_u62_fits_rem_p_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; exact ⟨⟨hlhi, hllo0⟩, hllor⟩
    have huf : quic_checked_quic_utf8_valid_p_typed buf
        (quic_checked_scan_varint_next_typed buf (if is_transport = true then
          quic_checked_scan_varint_next_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict
          else quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict)
        (quic_checked_varint_lo_typed buf (if is_transport = true then
          quic_checked_scan_varint_next_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict
          else quic_checked_scan_varint_next_typed buf pos end_v strict)) = false := by
      apply Bool.eq_false_iff.mpr; intro hu
      exact hbad ((quic_utf8_valid_iff_rfc3629 _ _ _).mp hu).2.2.2
    unfold quic_checked_scan_close_frame_typed
    cases is_transport <;> simp only [Bool.false_eq_true, ↓reduceIte, ↓reduceDIte] at hp2 hp3 hfit huf ⊢
    · simp only [show ¬ (quic_checked_scan_varint_next_typed buf pos end_v strict < 0) by omega,
                 show ¬ (quic_checked_scan_varint_next_typed buf
                   (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict < 0) by omega,
                 hfit, hcu, huf, Bool.not_true, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
    · simp only [show ¬ (quic_checked_scan_varint_next_typed buf pos end_v strict < 0) by omega,
                 show ¬ (quic_checked_scan_varint_next_typed buf
                   (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict < 0) by omega,
                 show ¬ (quic_checked_scan_varint_next_typed buf (quic_checked_scan_varint_next_typed buf
                   (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict) end_v strict < 0) by omega,
                 hfit, hcu, huf, Bool.not_true, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]

/-- Independent specification of consuming exactly `k` RFC 9000 varints. -/
inductive QuicSkipVarints (buf : List Int) (end_v : Int) (strict : Bool) :
    Int → Nat → Int → Prop where
  | zero {pos : Int} : QuicSkipVarints buf end_v strict pos 0 pos
  | step {pos p1 nx : Int} {k : Nat} :
      quic_checked_scan_varint_next_typed buf pos end_v strict = p1 → 0 ≤ p1 →
      QuicSkipVarints buf end_v strict p1 k nx →
      QuicSkipVarints buf end_v strict pos (k + 1) nx

private theorem skip_varints_sound (k : Nat) :
    ∀ (buf : List Int) (pos end_v : Int) (strict : Bool) (hk : (k : Int) ≥ 0),
      0 ≤ quic_checked_skip_varints_typed buf pos end_v strict (k : Int) hk →
      let nx := quic_checked_skip_varints_typed buf pos end_v strict (k : Int) hk
      QuicSkipVarints buf end_v strict pos k nx ∧
      pos ≤ nx ∧ (0 < k → pos < nx ∧ nx ≤ end_v) := by
  induction k with
  | zero =>
    intro buf pos end_v strict hk _
    rw [quic_checked_skip_varints_typed]
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    exact ⟨QuicSkipVarints.zero, by omega, fun h => by omega⟩
  | succ k ih =>
    intro buf pos end_v strict hk hok
    rw [quic_checked_skip_varints_typed] at hok ⊢
    simp only [show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte] at hok ⊢
    by_cases hp1 : quic_checked_scan_varint_next_typed buf pos end_v strict < 0
    · simp only [hp1, ↓reduceDIte] at hok; omega
    · simp only [hp1, show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega, ↓reduceDIte] at hok ⊢
      have hb1 := quic_scan_varint_bounds_and_aRet61 buf pos end_v strict (by omega)
      have hrec := ih buf (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict (by omega) hok
      dsimp only at hrec
      refine ⟨QuicSkipVarints.step rfl (by omega) hrec.1, by omega, fun _ => ?_⟩
      cases k with
      | zero =>
        have h0 : quic_checked_skip_varints_typed buf
            (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict ((0 : Nat) : Int) (by omega) =
            quic_checked_scan_varint_next_typed buf pos end_v strict := by
          rw [quic_checked_skip_varints_typed]; simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
        rw [h0]; omega
      | succ k' =>
        have hm := hrec.2.2 (by omega)
        exact ⟨by omega, hm.2⟩

/-- Independent RFC 9000 §19.3 ACK (`0x02`) / ACK_ECN (`0x03`, exact 3 ECN varints) frame body spec. -/
def QuicValidAckFrame (buf : List Int) (pos end_v : Int) (strict has_ecn : Bool) (nx : Int) : Prop :=
  let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
  let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict
  let p3 := quic_checked_scan_varint_next_typed buf p2 end_v strict
  let p4 := quic_checked_scan_varint_next_typed buf p3 end_v strict
  let lhi := quic_checked_varint_hi_typed buf pos
  let llo := quic_checked_varint_lo_typed buf pos
  let chi := quic_checked_varint_hi_typed buf p2
  let clo := quic_checked_varint_lo_typed buf p2
  let fhi := quic_checked_varint_hi_typed buf p3
  let flo := quic_checked_varint_lo_typed buf p3
  0 ≤ p1 ∧ 0 ≤ p2 ∧ 0 ≤ p3 ∧ 0 ≤ p4 ∧
  u62Val fhi flo ≤ u62Val lhi llo ∧ chi = 0 ∧ 0 ≤ clo ∧ clo ≤ (end_v - p4) / 2 ∧
  ∃ p5, QuicValidAckRanges buf end_v strict p4 (u62Val lhi llo - u62Val fhi flo) clo.toNat p5 ∧
        (if has_ecn = true then QuicSkipVarints buf end_v strict p5 3 nx else nx = p5)

/-- Complete soundness of `scan-ack-frame` (`0x02` ACK & `0x03` ACK_ECN with exact 3 ECN varints). -/
theorem quic_scan_ack_frame_sound (buf : List Int) (pos end_v : Int) (strict has_ecn : Bool)
    (hok : 0 ≤ quic_checked_scan_ack_frame_typed buf pos end_v strict has_ecn) :
    let nx := quic_checked_scan_ack_frame_typed buf pos end_v strict has_ecn
    QuicValidAckFrame buf pos end_v strict has_ecn nx ∧ pos < nx ∧ nx ≤ end_v := by
  dsimp only
  unfold quic_checked_scan_ack_frame_typed at hok ⊢
  by_cases hp1 : quic_checked_scan_varint_next_typed buf pos end_v strict < 0
  · simp only [hp1, ↓reduceDIte] at hok; omega
  · simp only [hp1, ↓reduceDIte] at hok ⊢
    have hb1 := quic_scan_varint_bounds_and_aRet61 buf pos end_v strict (by omega)
    let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
    by_cases hp2 : quic_checked_scan_varint_next_typed buf p1 end_v strict < 0
    · simp only [p1] at hp2; simp only [hp2, ↓reduceDIte] at hok; omega
    · have hb2 := quic_scan_varint_bounds_and_aRet61 buf p1 end_v strict (by omega)
      simp only [p1] at hp2; simp only [hp2, ↓reduceDIte] at hok ⊢
      let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict
      by_cases hp3 : quic_checked_scan_varint_next_typed buf p2 end_v strict < 0
      · simp only [p2, p1] at hp3; simp only [hp3, ↓reduceDIte] at hok; omega
      · have hb3 := quic_scan_varint_bounds_and_aRet61 buf p2 end_v strict (by omega)
        simp only [p2, p1] at hp3; simp only [hp3, ↓reduceDIte] at hok ⊢
        let p3 := quic_checked_scan_varint_next_typed buf p2 end_v strict
        by_cases hp4 : quic_checked_scan_varint_next_typed buf p3 end_v strict < 0
        · simp only [p3, p2, p1] at hp4; simp only [hp4, ↓reduceDIte] at hok; omega
        · have hb4 := quic_scan_varint_bounds_and_aRet61 buf p3 end_v strict (by omega)
          simp only [p3, p2, p1] at hp4; simp only [hp4, ↓reduceDIte] at hok ⊢
          let p4 := quic_checked_scan_varint_next_typed buf p3 end_v strict
          by_cases hle : quic_checked_quic_u62_le_p_typed
              (quic_checked_varint_hi_typed buf p3) (quic_checked_varint_lo_typed buf p3)
              (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) = true
          · have hle_raw := hle; simp only [p3, p2, p1] at hle_raw
            simp only [hle_raw, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
            have hle_v := (quic_u62_le_iff_val _ _ _ _).mp hle
            have hsub := quic_u62_sub_no_underflow _ _ _ _ hle
            have hcv := (quic_u62_valid_iff _ _).mp (varint_hi_lo_valid buf p2)
            have hclo_nn : ¬ (quic_checked_varint_lo_typed buf p2 < 0) := by omega
            have hclo_raw := hclo_nn; simp only [p2, p1] at hclo_raw
            simp only [hclo_raw, ↓reduceDIte] at hok ⊢
            by_cases hbig : (decide (quic_checked_varint_hi_typed buf p2 > 0) ||
                decide (quic_checked_varint_lo_typed buf p2 > (end_v - p4).fdiv 2)) = true
            · simp only [p4, p3, p2, p1] at hbig; simp only [hbig, ↓reduceDIte] at hok; omega
            · have hbigf := Bool.eq_false_iff.mpr hbig
              have hbig_raw := hbigf; simp only [p4, p3, p2, p1] at hbig_raw
              simp only [hbig_raw, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
              simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not, fdiv_pos_eq _ 2 (by omega)] at hbigf
              have hchi0 : quic_checked_varint_hi_typed buf p2 = 0 := by omega
              let clo := quic_checked_varint_lo_typed buf p2
              have hcast : (clo.toNat : Int) = clo := by omega
              let p5 := quic_checked_ack_ranges_loop_typed buf p4 end_v strict
                (quic_checked_u62_sub_hi_typed (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos)
                  (quic_checked_varint_hi_typed buf p3) (quic_checked_varint_lo_typed buf p3))
                (quic_checked_u62_sub_lo_typed (quic_checked_varint_lo_typed buf pos) (quic_checked_varint_lo_typed buf p3))
                clo (by omega)
              by_cases hp5 : p5 < 0
              · have hp5_raw := hp5; simp only [p5, clo, p4, p3, p2, p1] at hp5_raw
                simp only [hp5_raw, ↓reduceDIte] at hok; omega
              · have hp5_raw := hp5; simp only [p5, clo, p4, p3, p2, p1] at hp5_raw
                simp only [hp5_raw, ↓reduceDIte] at hok ⊢
                have hp5_cast : 0 ≤ quic_checked_ack_ranges_loop_typed buf p4 end_v strict
                    (quic_checked_u62_sub_hi_typed (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos)
                      (quic_checked_varint_hi_typed buf p3) (quic_checked_varint_lo_typed buf p3))
                    (quic_checked_u62_sub_lo_typed (quic_checked_varint_lo_typed buf pos) (quic_checked_varint_lo_typed buf p3))
                    (clo.toNat : Int) (by omega) := by simpa [p5, hcast] using (show 0 ≤ p5 by omega)
                have har := quic_ack_ranges_loop_sound clo.toNat buf p4 end_v strict _ _ (by omega) hsub.1 hp5_cast
                dsimp only at har
                have har_p5 : QuicValidAckRanges buf end_v strict p4
                    (u62Val (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) -
                     u62Val (quic_checked_varint_hi_typed buf p3) (quic_checked_varint_lo_typed buf p3))
                    clo.toNat p5 ∧ p4 ≤ p5 ∧ p5 ≤ end_v := by
                  rw [hsub.2.1] at har
                  have heq_p5 : quic_checked_ack_ranges_loop_typed buf p4 end_v strict
                      (quic_checked_u62_sub_hi_typed (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos)
                        (quic_checked_varint_hi_typed buf p3) (quic_checked_varint_lo_typed buf p3))
                      (quic_checked_u62_sub_lo_typed (quic_checked_varint_lo_typed buf pos) (quic_checked_varint_lo_typed buf p3))
                      (clo.toNat : Int) (by omega) = p5 := by simp [p5, hcast]
                  rw [heq_p5] at har
                  by_cases hcz : clo.toNat = 0
                  · have h0 : p5 = p4 := by
                      dsimp only [p5]; rw [quic_checked_ack_ranges_loop_typed]
                      simp only [show clo ≤ 0 by omega, ↓reduceDIte]
                    exact ⟨har.1, by omega, by omega⟩
                  · exact ⟨har.1, har.2.1, (har.2.2 (by omega)).2⟩
                have hpos_lt_p4 : pos < p4 := by omega
                have hp4_le_p5 : p4 ≤ p5 := har_p5.2.1
                have hp5_le_end : p5 ≤ end_v := har_p5.2.2
                have hclo_le : clo ≤ (end_v - p4) / 2 := by omega
                cases has_ecn
                · simp only [Bool.false_eq_true, ↓reduceDIte] at hok ⊢
                  refine ⟨?_, ?_, ?_⟩
                  · unfold QuicValidAckFrame
                    simp only [Bool.false_eq_true, ↓reduceIte]
                    exact ⟨by omega, by omega, by omega, by omega, hle_v.2.2, hchi0, by omega, hclo_le,
                           p5, har_p5.1, rfl⟩
                  · exact Int.lt_of_lt_of_le hpos_lt_p4 hp4_le_p5
                  · exact hp5_le_end
                · simp only [↓reduceDIte] at hok ⊢
                  have hsk := skip_varints_sound 3 buf p5 end_v strict (by omega) (by simpa [p5, clo, p4, p3, p2, p1] using hok)
                  dsimp only at hsk
                  have hsk_b := hsk.2.2 (by omega)
                  refine ⟨?_, ?_, ?_⟩
                  · unfold QuicValidAckFrame
                    simp only [↓reduceIte]
                    exact ⟨by omega, by omega, by omega, by omega, hle_v.2.2, hchi0, by omega, hclo_le,
                           p5, har_p5.1, hsk.1⟩
                  · exact Int.lt_trans (Int.lt_of_lt_of_le hpos_lt_p4 hp4_le_p5) hsk_b.1
                  · exact hsk_b.2
          · have hle_raw : quic_checked_quic_u62_le_p_typed
                (quic_checked_varint_hi_typed buf p3) (quic_checked_varint_lo_typed buf p3)
                (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) = false :=
              Bool.eq_false_iff.mpr hle
            simp only [p3, p2, p1] at hle_raw
            simp only [hle_raw, Bool.not_false, ↓reduceDIte] at hok; omega

/-- Independent RFC 9000 §19.6 CRYPTO (`0x06`) frame body spec. -/
def QuicValidCryptoFrame (buf : List Int) (pos end_v : Int) (strict : Bool) (nx : Int) : Prop :=
  let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
  let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict
  let ohi := quic_checked_varint_hi_typed buf pos
  let olo := quic_checked_varint_lo_typed buf pos
  let lhi := quic_checked_varint_hi_typed buf p1
  let llo := quic_checked_varint_lo_typed buf p1
  0 ≤ p1 ∧ 0 ≤ p2 ∧ u62Val ohi olo + u62Val lhi llo ≤ 4611686018427387903 ∧
  lhi = 0 ∧ 0 ≤ llo ∧ llo ≤ end_v - p2 ∧ nx = p2 + llo

private theorem scan_crypto_frame_sound (buf : List Int) (pos end_v : Int) (strict : Bool)
    (hok : 0 ≤ quic_checked_scan_crypto_frame_typed buf pos end_v strict) :
    let nx := quic_checked_scan_crypto_frame_typed buf pos end_v strict
    QuicValidCryptoFrame buf pos end_v strict nx ∧ pos < nx ∧ nx ≤ end_v := by
  dsimp only
  unfold quic_checked_scan_crypto_frame_typed at hok ⊢
  by_cases hp1 : quic_checked_scan_varint_next_typed buf pos end_v strict < 0
  · simp only [hp1, ↓reduceDIte] at hok; omega
  · simp only [hp1, ↓reduceDIte] at hok ⊢
    have hb1 := quic_scan_varint_bounds_and_aRet61 buf pos end_v strict (by omega)
    by_cases hp2 : quic_checked_scan_varint_next_typed buf
        (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict < 0
    · simp only [hp2, ↓reduceDIte] at hok; omega
    · simp only [hp2, ↓reduceDIte] at hok ⊢
      have hb2 := quic_scan_varint_bounds_and_aRet61 buf
        (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict (by omega)
      by_cases hfit : quic_checked_quic_u62_add_fits_p_typed
          (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos)
          (quic_checked_varint_hi_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
          (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict)) = true
      · have hfv := (quic_u62_add_fits_iff_val _ _ _ _).mp hfit
        simp only [hfit, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
        by_cases hrem : quic_checked_u62_fits_rem_p_typed
            (quic_checked_varint_hi_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
            (quic_checked_varint_lo_typed buf (quic_checked_scan_varint_next_typed buf pos end_v strict))
            (end_v - quic_checked_scan_varint_next_typed buf
              (quic_checked_scan_varint_next_typed buf pos end_v strict) end_v strict) = true
        · simp only [hrem, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
          unfold quic_checked_u62_fits_rem_p_typed at hrem
          simp only [Bool.and_eq_true, decide_eq_true_eq] at hrem
          refine ⟨⟨by omega, by omega, hfv.2.2, hrem.1.1, hrem.1.2, hrem.2, rfl⟩, by omega, by omega⟩
        · simp only [Bool.eq_false_iff.mpr hrem, Bool.not_false, ↓reduceDIte] at hok; omega
      · simp only [Bool.eq_false_iff.mpr hfit, Bool.not_false, ↓reduceDIte] at hok; omega

/-- Independent RFC 9000 §19.7 NEW_TOKEN (`0x07`, `1 <= token_len <= rem`) frame body spec. -/
def QuicValidNewTokenFrame (buf : List Int) (pos end_v : Int) (strict : Bool) (nx : Int) : Prop :=
  let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
  let lhi := quic_checked_varint_hi_typed buf pos
  let llo := quic_checked_varint_lo_typed buf pos
  0 ≤ p1 ∧ lhi = 0 ∧ 1 ≤ llo ∧ llo ≤ end_v - p1 ∧ nx = p1 + llo

private theorem scan_new_token_frame_sound (buf : List Int) (pos end_v : Int) (strict : Bool)
    (hok : 0 ≤ quic_checked_scan_new_token_frame_typed buf pos end_v strict) :
    let nx := quic_checked_scan_new_token_frame_typed buf pos end_v strict
    QuicValidNewTokenFrame buf pos end_v strict nx ∧ pos < nx ∧ nx ≤ end_v := by
  dsimp only
  unfold quic_checked_scan_new_token_frame_typed at hok ⊢
  by_cases hp1 : quic_checked_scan_varint_next_typed buf pos end_v strict < 0
  · simp only [hp1, ↓reduceDIte] at hok; omega
  · simp only [hp1, ↓reduceDIte] at hok ⊢
    have hb1 := quic_scan_varint_bounds_and_aRet61 buf pos end_v strict (by omega)
    by_cases hz : (decide (quic_checked_varint_hi_typed buf pos = 0) &&
                   decide (quic_checked_varint_lo_typed buf pos = 0)) = true
    · simp only [hz, ↓reduceDIte] at hok; omega
    · simp only [Bool.eq_false_iff.mpr hz, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
      by_cases hrem : quic_checked_u62_fits_rem_p_typed
          (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos)
          (end_v - quic_checked_scan_varint_next_typed buf pos end_v strict) = true
      · simp only [hrem, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
        unfold quic_checked_u62_fits_rem_p_typed at hrem
        simp only [Bool.and_eq_true, decide_eq_true_eq] at hrem
        simp only [Bool.and_eq_true, decide_eq_true_eq] at hz
        refine ⟨⟨by omega, hrem.1.1, by omega, hrem.2, rfl⟩, by omega, by omega⟩
      · simp only [Bool.eq_false_iff.mpr hrem, Bool.not_false, ↓reduceDIte] at hok; omega

/-- Independent RFC 9000 §19.8 STREAM (`0x08..0x0F`) frame body spec. -/
def QuicValidStreamFrame (buf : List Int) (pos end_v flags : Int) (strict : Bool) (nx : Int) : Prop :=
  let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
  let has_off := decide (flags ≥ 4)
  let has_len := decide ((flags / 2) % 2 = 1)
  let p2 := if has_off = true then quic_checked_scan_varint_next_typed buf p1 end_v strict else p1
  let ohi := if has_off = true then quic_checked_varint_hi_typed buf p1 else 0
  let olo := if has_off = true then quic_checked_varint_lo_typed buf p1 else 0
  0 ≤ p1 ∧ 0 ≤ p2 ∧
  if has_len = true then
    let p3 := quic_checked_scan_varint_next_typed buf p2 end_v strict
    let lhi := quic_checked_varint_hi_typed buf p2
    let llo := quic_checked_varint_lo_typed buf p2
    0 ≤ p3 ∧ u62Val ohi olo + u62Val lhi llo ≤ 4611686018427387903 ∧
    lhi = 0 ∧ 0 ≤ llo ∧ llo ≤ end_v - p3 ∧ nx = p3 + llo
  else
    u62Val ohi olo + (end_v - p2) ≤ 4611686018427387903 ∧ nx = end_v

private theorem scan_stream_frame_sound (buf : List Int) (pos end_v flags : Int) (strict : Bool)
    (hok : 0 ≤ quic_checked_scan_stream_frame_typed buf pos end_v strict flags) :
    let nx := quic_checked_scan_stream_frame_typed buf pos end_v strict flags
    QuicValidStreamFrame buf pos end_v flags strict nx ∧ pos < nx ∧ nx ≤ end_v := by
  dsimp only
  unfold quic_checked_scan_stream_frame_typed at hok ⊢
  by_cases hp1 : quic_checked_scan_varint_next_typed buf pos end_v strict < 0
  · simp only [hp1, ↓reduceDIte] at hok; omega
  · simp only [hp1, ↓reduceDIte] at hok ⊢
    have hb1 := quic_scan_varint_bounds_and_aRet61 buf pos end_v strict (by omega)
    let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
    by_cases hoff : flags ≥ 4
    · have hdoff : decide (flags ≥ 4) = true := decide_eq_true hoff
      simp only [hdoff, ↓reduceDIte] at hok ⊢
      by_cases hp2 : quic_checked_scan_varint_next_typed buf p1 end_v strict < 0
      · simp only [p1] at hp2; simp only [hp2, ↓reduceDIte] at hok; omega
      · have hb2 := quic_scan_varint_bounds_and_aRet61 buf p1 end_v strict (by omega)
        simp only [p1] at hp2; simp only [hp2, ↓reduceDIte] at hok ⊢
        let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict
        by_cases hlen : (flags / 2) % 2 = 1
        · have hdlen : decide ((flags.fdiv 2).fmod 2 = 1) = true := by
            simp only [fdiv_pos_eq _ 2 (by omega), fmod_pos_eq _ 2 (by omega), decide_eq_true hlen]
          simp only [hdlen, ↓reduceDIte] at hok ⊢
          by_cases hp3 : quic_checked_scan_varint_next_typed buf p2 end_v strict < 0
          · simp only [p2, p1] at hp3; simp only [hp3, ↓reduceDIte] at hok; omega
          · have hb3 := quic_scan_varint_bounds_and_aRet61 buf p2 end_v strict (by omega)
            simp only [p2, p1] at hp3; simp only [hp3, ↓reduceDIte] at hok ⊢
            by_cases hfit : quic_checked_quic_u62_add_fits_p_typed
                (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1)
                (quic_checked_varint_hi_typed buf p2) (quic_checked_varint_lo_typed buf p2) = true
            · have hfv := (quic_u62_add_fits_iff_val _ _ _ _).mp hfit
              have hfit_raw := hfit; simp only [p2, p1] at hfit_raw
              simp only [hfit_raw, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
              by_cases hrem : quic_checked_u62_fits_rem_p_typed
                  (quic_checked_varint_hi_typed buf p2) (quic_checked_varint_lo_typed buf p2)
                  (end_v - quic_checked_scan_varint_next_typed buf p2 end_v strict) = true
              · have hrem_raw := hrem; simp only [p2, p1] at hrem_raw
                simp only [hrem_raw, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
                unfold quic_checked_u62_fits_rem_p_typed at hrem
                simp only [Bool.and_eq_true, decide_eq_true_eq] at hrem
                refine ⟨?_, by dsimp only [p2, p1] at hb1 hb2 hb3 hrem; omega,
                            by dsimp only [p2, p1] at hb3 hrem; omega⟩
                unfold QuicValidStreamFrame
                simp only [hdoff, decide_eq_true hlen, ↓reduceIte]
                exact ⟨by omega, by omega, by omega, hfv.2.2, hrem.1.1, hrem.1.2, hrem.2, trivial⟩
              · have hrem_raw := Bool.eq_false_iff.mpr hrem; simp only [p2, p1] at hrem_raw
                simp only [hrem_raw, Bool.not_false, ↓reduceDIte] at hok; omega
            · have hfit_raw := Bool.eq_false_iff.mpr hfit; simp only [p2, p1] at hfit_raw
              simp only [hfit_raw, Bool.not_false, ↓reduceDIte] at hok; omega
        · have hdlen : decide ((flags.fdiv 2).fmod 2 = 1) = false := by
            simp only [fdiv_pos_eq _ 2 (by omega), fmod_pos_eq _ 2 (by omega), decide_eq_false hlen]
          simp only [hdlen, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
          by_cases hfit : quic_checked_quic_u62_add_fits_p_typed
              (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1)
              0 (end_v - p2) = true
          · have hfv := (quic_u62_add_fits_iff_val _ _ _ _).mp hfit
            have hfit_raw := hfit; simp only [p2, p1] at hfit_raw
            simp only [hfit_raw, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
            refine ⟨?_, by omega, by omega⟩
            unfold QuicValidStreamFrame
            simp only [hdoff, decide_eq_false hlen, Bool.false_eq_true, ↓reduceIte]
            have hz : u62Val 0 (end_v - p2) = end_v - p2 := by unfold u62Val; omega
            exact ⟨by omega, by omega, by rw [hz] at hfv; exact hfv.2.2, trivial⟩
          · have hfit_raw := Bool.eq_false_iff.mpr hfit; simp only [p2, p1] at hfit_raw
            simp only [hfit_raw, Bool.not_false, ↓reduceDIte] at hok; omega
    · have hdoff : decide (flags ≥ 4) = false := decide_eq_false hoff
      simp only [hdoff, Bool.false_eq_true, hp1, ↓reduceDIte] at hok ⊢
      by_cases hlen : (flags / 2) % 2 = 1
      · have hdlen : decide ((flags.fdiv 2).fmod 2 = 1) = true := by
          simp only [fdiv_pos_eq _ 2 (by omega), fmod_pos_eq _ 2 (by omega), decide_eq_true hlen]
        simp only [hdlen, ↓reduceDIte] at hok ⊢
        by_cases hp3 : quic_checked_scan_varint_next_typed buf p1 end_v strict < 0
        · simp only [p1] at hp3; simp only [hp3, ↓reduceDIte] at hok; omega
        · have hb3 := quic_scan_varint_bounds_and_aRet61 buf p1 end_v strict (by omega)
          simp only [p1] at hp3; simp only [hp3, ↓reduceDIte] at hok ⊢
          by_cases hfit : quic_checked_quic_u62_add_fits_p_typed 0 0
              (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1) = true
          · have hfv := (quic_u62_add_fits_iff_val _ _ _ _).mp hfit
            have hfit_raw := hfit; simp only [p1] at hfit_raw
            simp only [hfit_raw, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
            by_cases hrem : quic_checked_u62_fits_rem_p_typed
                (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1)
                (end_v - quic_checked_scan_varint_next_typed buf p1 end_v strict) = true
            · have hrem_raw := hrem; simp only [p1] at hrem_raw
              simp only [hrem_raw, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
              unfold quic_checked_u62_fits_rem_p_typed at hrem
              simp only [Bool.and_eq_true, decide_eq_true_eq] at hrem
              refine ⟨?_, by dsimp only [p1] at hb1 hb3 hrem; omega,
                          by dsimp only [p1] at hb3 hrem; omega⟩
              unfold QuicValidStreamFrame
              simp only [hdoff, decide_eq_true hlen, Bool.false_eq_true, ↓reduceIte]
              exact ⟨by omega, by omega, by omega, hfv.2.2, hrem.1.1, hrem.1.2, hrem.2, trivial⟩
            · have hrem_raw := Bool.eq_false_iff.mpr hrem; simp only [p1] at hrem_raw
              simp only [hrem_raw, Bool.not_false, ↓reduceDIte] at hok; omega
          · have hfit_raw := Bool.eq_false_iff.mpr hfit; simp only [p1] at hfit_raw
            simp only [hfit_raw, Bool.not_false, ↓reduceDIte] at hok; omega
      · have hdlen : decide ((flags.fdiv 2).fmod 2 = 1) = false := by
          simp only [fdiv_pos_eq _ 2 (by omega), fmod_pos_eq _ 2 (by omega), decide_eq_false hlen]
        simp only [hdlen, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
        by_cases hfit : quic_checked_quic_u62_add_fits_p_typed 0 0 0 (end_v - p1) = true
        · have hfv := (quic_u62_add_fits_iff_val _ _ _ _).mp hfit
          have hfit_raw := hfit; simp only [p1] at hfit_raw
          simp only [hfit_raw, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
          refine ⟨?_, by omega, by omega⟩
          unfold QuicValidStreamFrame
          simp only [hdoff, decide_eq_false hlen, Bool.false_eq_true, ↓reduceIte]
          have hz : u62Val 0 (end_v - p1) = end_v - p1 := by unfold u62Val; omega
          exact ⟨by omega, by omega, by rw [hz] at hfv; exact hfv.2.2, trivial⟩
        · have hfit_raw := Bool.eq_false_iff.mpr hfit; simp only [p1] at hfit_raw
          simp only [hfit_raw, Bool.not_false, ↓reduceDIte] at hok; omega

/-- Independent RFC 9000 §19.11 / §19.14 MAX_STREAMS & STREAMS_BLOCKED (`<= 2^60`) body spec. -/
def QuicValidMaxStreamsFrame (buf : List Int) (pos end_v : Int) (strict : Bool) (nx : Int) : Prop :=
  let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
  0 ≤ p1 ∧ u62Val (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) ≤
    1152921504606846976 ∧ nx = p1

private theorem scan_max_streams_frame_sound (buf : List Int) (pos end_v : Int) (strict : Bool)
    (hok : 0 ≤ quic_checked_scan_max_streams_frame_typed buf pos end_v strict) :
    let nx := quic_checked_scan_max_streams_frame_typed buf pos end_v strict
    QuicValidMaxStreamsFrame buf pos end_v strict nx ∧ pos < nx ∧ nx ≤ end_v := by
  dsimp only
  unfold quic_checked_scan_max_streams_frame_typed at hok ⊢
  by_cases hp1 : quic_checked_scan_varint_next_typed buf pos end_v strict < 0
  · simp only [hp1, ↓reduceDIte] at hok; omega
  · simp only [hp1, ↓reduceDIte] at hok ⊢
    have hb1 := quic_scan_varint_bounds_and_aRet61 buf pos end_v strict (by omega)
    by_cases hle : quic_checked_quic_u62_le_2p60_p_typed
        (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) = true
    · simp only [hle, ↓reduceDIte] at hok ⊢
      have hlv := (quic_u62_le_2p60_iff_val _ _).mp hle
      exact ⟨⟨by omega, hlv.2, rfl⟩, by omega, by omega⟩
    · simp only [Bool.eq_false_iff.mpr hle, Bool.false_eq_true, ↓reduceDIte] at hok; omega

/-- Independent RFC 9000 §19.15 NEW_CONNECTION_ID (`0x18`) frame body spec. -/
def QuicValidNewCidFrame (buf : List Int) (pos end_v : Int) (strict : Bool) (nx : Int) : Prop :=
  let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
  let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict
  let clen := quic_checked_get_u8_typed buf p2
  0 ≤ p1 ∧ 0 ≤ p2 ∧ p2 < end_v ∧
  u62Val (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1) ≤
    u62Val (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) ∧
  1 ≤ clen ∧ clen ≤ 20 ∧ clen + 16 ≤ end_v - (p2 + 1) ∧ nx = p2 + 1 + (clen + 16)

private theorem scan_new_cid_frame_sound (buf : List Int) (pos end_v : Int) (strict : Bool)
    (hok : 0 ≤ quic_checked_scan_new_cid_frame_typed buf pos end_v strict) :
    let nx := quic_checked_scan_new_cid_frame_typed buf pos end_v strict
    QuicValidNewCidFrame buf pos end_v strict nx ∧ pos < nx ∧ nx ≤ end_v := by
  dsimp only
  unfold quic_checked_scan_new_cid_frame_typed at hok ⊢
  by_cases hp1 : quic_checked_scan_varint_next_typed buf pos end_v strict < 0
  · simp only [hp1, ↓reduceDIte] at hok; omega
  · simp only [hp1, ↓reduceDIte] at hok ⊢
    have hb1 := quic_scan_varint_bounds_and_aRet61 buf pos end_v strict (by omega)
    let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
    by_cases hp2 : quic_checked_scan_varint_next_typed buf p1 end_v strict < 0
    · simp only [p1] at hp2; simp only [hp2, ↓reduceDIte] at hok; omega
    · have hb2 := quic_scan_varint_bounds_and_aRet61 buf p1 end_v strict (by omega)
      simp only [p1] at hp2; simp only [hp2, ↓reduceDIte] at hok ⊢
      let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict
      by_cases hle : quic_checked_quic_u62_le_p_typed
          (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1)
          (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) = true
      · have hlv := (quic_u62_le_iff_val _ _ _ _).mp hle
        have hle_raw := hle; simp only [p1] at hle_raw
        simp only [hle_raw, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
        by_cases hge : p2 ≥ end_v
        · simp only [p2, p1] at hge; simp only [hge, ↓reduceDIte] at hok; omega
        · simp only [p2, p1] at hge; simp only [hge, ↓reduceDIte] at hok ⊢
          by_cases hcid : (decide (quic_checked_get_u8_typed buf p2 < 1) ||
                           decide (quic_checked_get_u8_typed buf p2 > 20)) = true
          · simp only [p2, p1] at hcid; simp only [hcid, ↓reduceDIte] at hok; omega
          · have hcidf := Bool.eq_false_iff.mpr hcid
            have hcid_raw := hcidf; simp only [p2, p1] at hcid_raw
            simp only [hcid_raw, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
            simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at hcidf
            by_cases htr : end_v - (p2 + 1) < quic_checked_get_u8_typed buf p2 + 16
            · simp only [p2, p1] at htr; simp only [htr, ↓reduceDIte] at hok; omega
            · simp only [p2, p1] at htr; simp only [htr, ↓reduceDIte] at hok ⊢
              dsimp only [p2, p1] at hcidf hb1 hb2
              exact ⟨⟨by omega, by omega, by omega, hlv.2.2,
                      by omega, by omega, by omega, rfl⟩,
                     by omega, by omega⟩
      · have hle_raw := Bool.eq_false_iff.mpr hle; simp only [p1] at hle_raw
        simp only [hle_raw, Bool.not_false, ↓reduceDIte] at hok; omega

/-- Complete independent inductive RFC 9000 §19 frame grammar (`0x00..0x1E`, unconditional minimal Frame Type). -/
inductive QuicValidFrame (buf : List Int) (end_v : Int) (strict check_utf8 : Bool) (pos nx : Int) : Prop where
  | padding_ping_done {p0 ft : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 → 0 ≤ p0 →
      quic_checked_varint_hi_typed buf pos = 0 →
      quic_checked_varint_lo_typed buf pos = ft →
      (ft = 0 ∨ ft = 1 ∨ ft = 30) → nx = p0 →
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | ack {p0 : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 → 0 ≤ p0 →
      quic_checked_varint_hi_typed buf pos = 0 → quic_checked_varint_lo_typed buf pos = 2 →
      QuicValidAckFrame buf p0 end_v strict false nx →
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | ack_ecn {p0 : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 → 0 ≤ p0 →
      quic_checked_varint_hi_typed buf pos = 0 → quic_checked_varint_lo_typed buf pos = 3 →
      QuicValidAckFrame buf p0 end_v strict true nx →
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | reset_stream {p0 : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 → 0 ≤ p0 →
      quic_checked_varint_hi_typed buf pos = 0 → quic_checked_varint_lo_typed buf pos = 4 →
      QuicSkipVarints buf end_v strict p0 3 nx →
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | stop_sending {p0 : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 → 0 ≤ p0 →
      quic_checked_varint_hi_typed buf pos = 0 → quic_checked_varint_lo_typed buf pos = 5 →
      QuicSkipVarints buf end_v strict p0 2 nx →
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | crypto {p0 : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 → 0 ≤ p0 →
      quic_checked_varint_hi_typed buf pos = 0 → quic_checked_varint_lo_typed buf pos = 6 →
      QuicValidCryptoFrame buf p0 end_v strict nx →
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | new_token {p0 : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 → 0 ≤ p0 →
      quic_checked_varint_hi_typed buf pos = 0 → quic_checked_varint_lo_typed buf pos = 7 →
      QuicValidNewTokenFrame buf p0 end_v strict nx →
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | stream {p0 ft : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 → 0 ≤ p0 →
      quic_checked_varint_hi_typed buf pos = 0 → quic_checked_varint_lo_typed buf pos = ft →
      8 ≤ ft → ft ≤ 15 →
      QuicValidStreamFrame buf p0 end_v (ft - 8) strict nx →
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | one_varint {p0 ft : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 → 0 ≤ p0 →
      quic_checked_varint_hi_typed buf pos = 0 → quic_checked_varint_lo_typed buf pos = ft →
      (ft = 16 ∨ ft = 20 ∨ ft = 25) →
      QuicSkipVarints buf end_v strict p0 1 nx →
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | two_varints {p0 ft : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 → 0 ≤ p0 →
      quic_checked_varint_hi_typed buf pos = 0 → quic_checked_varint_lo_typed buf pos = ft →
      (ft = 17 ∨ ft = 21) →
      QuicSkipVarints buf end_v strict p0 2 nx →
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | max_streams {p0 ft : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 → 0 ≤ p0 →
      quic_checked_varint_hi_typed buf pos = 0 → quic_checked_varint_lo_typed buf pos = ft →
      (ft = 18 ∨ ft = 19 ∨ ft = 22 ∨ ft = 23) →
      QuicValidMaxStreamsFrame buf p0 end_v strict nx →
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | new_cid {p0 : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 → 0 ≤ p0 →
      quic_checked_varint_hi_typed buf pos = 0 → quic_checked_varint_lo_typed buf pos = 24 →
      QuicValidNewCidFrame buf p0 end_v strict nx →
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | path_chal_resp {p0 ft : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 → 0 ≤ p0 →
      quic_checked_varint_hi_typed buf pos = 0 → quic_checked_varint_lo_typed buf pos = ft →
      (ft = 26 ∨ ft = 27) → 8 ≤ end_v - p0 → nx = p0 + 8 →
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | close_transport {p0 : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 → 0 ≤ p0 →
      quic_checked_varint_hi_typed buf pos = 0 → quic_checked_varint_lo_typed buf pos = 28 →
      QuicValidCloseFrame buf p0 end_v strict true check_utf8 nx →
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | close_app {p0 : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 → 0 ≤ p0 →
      quic_checked_varint_hi_typed buf pos = 0 → quic_checked_varint_lo_typed buf pos = 29 →
      QuicValidCloseFrame buf p0 end_v strict false check_utf8 nx →
      QuicValidFrame buf end_v strict check_utf8 pos nx

/-- RFC 9000 §12.4 / §16: `quic-scan-frame` rejects non-minimal Frame Type varints even when `strict = false`. -/
theorem quic_scan_frame_rejects_nonminimal_type (buf : List Int) (pos end_v : Int)
    (strict check_utf8 : Bool)
    (hpos : 0 ≤ pos) (hend : end_v ≤ aU8VecLenTyped buf) (hlt : pos < end_v)
    (hnm :
      ((quic_checked_get_u8_typed buf pos / 64 = 1 ∧ 2 ≤ end_v - pos ∧
        quic_checked_varint_lo_typed buf pos < 64) ∨
       (quic_checked_get_u8_typed buf pos / 64 = 2 ∧ 4 ≤ end_v - pos ∧
        quic_checked_varint_lo_typed buf pos < 16384) ∨
       (quic_checked_get_u8_typed buf pos / 64 = 3 ∧ 8 ≤ end_v - pos ∧
        quic_checked_varint_hi_typed buf pos = 0 ∧
        quic_checked_varint_lo_typed buf pos < 1073741824))) :
    quic_checked_quic_scan_frame_typed buf pos end_v strict check_utf8 = -3 := by
  have hsv := quic_scan_varint_strict_rejects_nonminimal buf pos end_v hpos hend hlt hnm
  unfold quic_checked_quic_scan_varint_typed at hsv
  have hp0 : quic_checked_scan_varint_next_typed buf pos end_v true = -3 := by
    by_cases hneg : quic_checked_scan_varint_next_typed buf pos end_v true < 0
    · simp only [hneg, ↓reduceDIte] at hsv; injection hsv with _ _ _ herr
    · simp only [hneg, ↓reduceDIte] at hsv; injection hsv with _ _ _ herr; omega
  unfold quic_checked_quic_scan_frame_typed
  rw [hp0]; simp only [show (-3 : Int) < 0 by omega, ↓reduceDIte]

/-- End-to-end single-frame soundness: every accepted `quic-scan-frame` satisfies `QuicValidFrame` across `0x00..0x1E`. -/
theorem quic_scan_frame_sound (buf : List Int) (pos end_v : Int) (strict check_utf8 : Bool)
    (hok : 0 ≤ quic_checked_quic_scan_frame_typed buf pos end_v strict check_utf8) :
    let nx := quic_checked_quic_scan_frame_typed buf pos end_v strict check_utf8
    QuicValidFrame buf end_v strict check_utf8 pos nx ∧ pos < nx ∧ nx ≤ end_v := by
  dsimp only
  unfold quic_checked_quic_scan_frame_typed at hok ⊢
  by_cases hp0 : quic_checked_scan_varint_next_typed buf pos end_v true < 0
  · simp only [hp0, ↓reduceDIte] at hok; omega
  · simp only [hp0, ↓reduceDIte] at hok ⊢
    have hb0 := quic_scan_varint_bounds_and_aRet61 buf pos end_v true (by omega)
    let p0 := quic_checked_scan_varint_next_typed buf pos end_v true
    let ft := quic_checked_varint_lo_typed buf pos
    by_cases hhi : quic_checked_varint_hi_typed buf pos = 0
    · simp only [hhi, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
      by_cases c0 : (((decide (ft = 0)) || (decide (ft = 1))) || (decide (ft = 30))) = true
      · simp only [ft] at c0; simp only [c0, ↓reduceDIte] at hok ⊢
        have hc0 : ft = 0 ∨ ft = 1 ∨ ft = 30 := by
          simp only [Bool.or_eq_true, decide_eq_true_eq] at c0; omega
        exact ⟨QuicValidFrame.padding_ping_done rfl (by omega) hhi rfl hc0 rfl, by omega, by omega⟩
      · have c0f := Bool.eq_false_iff.mpr c0
        simp only [ft] at c0f; simp only [c0f, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
        by_cases c2 : ft = 2
        · simp only [ft] at c2; simp only [c2, ↓reduceDIte] at hok ⊢
          have hs := quic_scan_ack_frame_sound buf p0 end_v strict false hok
          exact ⟨QuicValidFrame.ack rfl (by omega) hhi c2 hs.1, Int.lt_trans hb0.2.1 hs.2.1, hs.2.2⟩
        · simp only [ft] at c2; simp only [c2, ↓reduceDIte] at hok ⊢
          by_cases c3 : ft = 3
          · simp only [ft] at c3; simp only [c3, ↓reduceDIte] at hok ⊢
            have hs := quic_scan_ack_frame_sound buf p0 end_v strict true hok
            exact ⟨QuicValidFrame.ack_ecn rfl (by omega) hhi c3 hs.1, Int.lt_trans hb0.2.1 hs.2.1, hs.2.2⟩
          · simp only [ft] at c3; simp only [c3, ↓reduceDIte] at hok ⊢
            by_cases c4 : ft = 4
            · simp only [ft] at c4; simp only [c4, ↓reduceDIte] at hok ⊢
              have hs := skip_varints_sound 3 buf p0 end_v strict (by omega) hok
              have hsb := hs.2.2 (by omega)
              exact ⟨QuicValidFrame.reset_stream rfl (by omega) hhi c4 hs.1, Int.lt_trans hb0.2.1 hsb.1, hsb.2⟩
            · simp only [ft] at c4; simp only [c4, ↓reduceDIte] at hok ⊢
              by_cases c5 : ft = 5
              · simp only [ft] at c5; simp only [c5, ↓reduceDIte] at hok ⊢
                have hs := skip_varints_sound 2 buf p0 end_v strict (by omega) hok
                have hsb := hs.2.2 (by omega)
                exact ⟨QuicValidFrame.stop_sending rfl (by omega) hhi c5 hs.1, Int.lt_trans hb0.2.1 hsb.1, hsb.2⟩
              · simp only [ft] at c5; simp only [c5, ↓reduceDIte] at hok ⊢
                by_cases c6 : ft = 6
                · simp only [ft] at c6; simp only [c6, ↓reduceDIte] at hok ⊢
                  have hs := scan_crypto_frame_sound buf p0 end_v strict hok
                  exact ⟨QuicValidFrame.crypto rfl (by omega) hhi c6 hs.1, Int.lt_trans hb0.2.1 hs.2.1, hs.2.2⟩
                · simp only [ft] at c6; simp only [c6, ↓reduceDIte] at hok ⊢
                  by_cases c7 : ft = 7
                  · simp only [ft] at c7; simp only [c7, ↓reduceDIte] at hok ⊢
                    have hs := scan_new_token_frame_sound buf p0 end_v strict hok
                    exact ⟨QuicValidFrame.new_token rfl (by omega) hhi c7 hs.1, Int.lt_trans hb0.2.1 hs.2.1, hs.2.2⟩
                  · simp only [ft] at c7; simp only [c7, ↓reduceDIte] at hok ⊢
                    by_cases c8 : ((decide (ft ≥ 8)) && (decide (ft ≤ 15))) = true
                    · simp only [ft] at c8; simp only [c8, ↓reduceDIte] at hok ⊢
                      have h8 : 8 ≤ ft ∧ ft ≤ 15 := by
                        simp only [Bool.and_eq_true, decide_eq_true_eq] at c8; omega
                      have hs := scan_stream_frame_sound buf p0 end_v (ft - 8) strict hok
                      exact ⟨QuicValidFrame.stream rfl (by omega) hhi rfl h8.1 h8.2 hs.1, Int.lt_trans hb0.2.1 hs.2.1, hs.2.2⟩
                    · have c8f := Bool.eq_false_iff.mpr c8
                      simp only [ft] at c8f; simp only [c8f, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
                      by_cases c16 : (((decide (ft = 16)) || (decide (ft = 20))) || (decide (ft = 25))) = true
                      · simp only [ft] at c16; simp only [c16, ↓reduceDIte] at hok ⊢
                        have h16 : ft = 16 ∨ ft = 20 ∨ ft = 25 := by
                          simp only [Bool.or_eq_true, decide_eq_true_eq] at c16; omega
                        have hs := skip_varints_sound 1 buf p0 end_v strict (by omega) hok
                        have hsb := hs.2.2 (by omega)
                        exact ⟨QuicValidFrame.one_varint rfl (by omega) hhi rfl h16 hs.1, Int.lt_trans hb0.2.1 hsb.1, hsb.2⟩
                      · have c16f := Bool.eq_false_iff.mpr c16
                        simp only [ft] at c16f; simp only [c16f, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
                        by_cases c17 : ((decide (ft = 17)) || (decide (ft = 21))) = true
                        · simp only [ft] at c17; simp only [c17, ↓reduceDIte] at hok ⊢
                          have h17 : ft = 17 ∨ ft = 21 := by
                            simp only [Bool.or_eq_true, decide_eq_true_eq] at c17; omega
                          have hs := skip_varints_sound 2 buf p0 end_v strict (by omega) hok
                          have hsb := hs.2.2 (by omega)
                          exact ⟨QuicValidFrame.two_varints rfl (by omega) hhi rfl h17 hs.1, Int.lt_trans hb0.2.1 hsb.1, hsb.2⟩
                        · have c17f := Bool.eq_false_iff.mpr c17
                          simp only [ft] at c17f; simp only [c17f, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
                          by_cases c18 : ((((decide (ft = 18)) || (decide (ft = 19))) || (decide (ft = 22))) ||
                                          (decide (ft = 23))) = true
                          · simp only [ft] at c18; simp only [c18, ↓reduceDIte] at hok ⊢
                            have h18 : ft = 18 ∨ ft = 19 ∨ ft = 22 ∨ ft = 23 := by
                              simp only [Bool.or_eq_true, decide_eq_true_eq] at c18; omega
                            have hs := scan_max_streams_frame_sound buf p0 end_v strict hok
                            exact ⟨QuicValidFrame.max_streams rfl (by omega) hhi rfl h18 hs.1, Int.lt_trans hb0.2.1 hs.2.1, hs.2.2⟩
                          · have c18f := Bool.eq_false_iff.mpr c18
                            simp only [ft] at c18f; simp only [c18f, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
                            by_cases c24 : ft = 24
                            · simp only [ft] at c24; simp only [c24, ↓reduceDIte] at hok ⊢
                              have hs := scan_new_cid_frame_sound buf p0 end_v strict hok
                              exact ⟨QuicValidFrame.new_cid rfl (by omega) hhi c24 hs.1, Int.lt_trans hb0.2.1 hs.2.1, hs.2.2⟩
                            · simp only [ft] at c24; simp only [c24, ↓reduceDIte] at hok ⊢
                              by_cases c26 : ((decide (ft = 26)) || (decide (ft = 27))) = true
                              · simp only [ft] at c26; simp only [c26, ↓reduceDIte] at hok ⊢
                                have h26 : ft = 26 ∨ ft = 27 := by
                                  simp only [Bool.or_eq_true, decide_eq_true_eq] at c26; omega
                                by_cases h8 : end_v - p0 < 8
                                · simp only [p0] at h8; simp only [h8, ↓reduceDIte] at hok; omega
                                · simp only [p0] at h8; simp only [h8, ↓reduceDIte] at hok ⊢
                                  exact ⟨QuicValidFrame.path_chal_resp rfl (by omega) hhi rfl h26 (by omega) rfl,
                                         by omega, by omega⟩
                              · have c26f := Bool.eq_false_iff.mpr c26
                                simp only [ft] at c26f; simp only [c26f, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
                                by_cases c28 : ft = 28
                                · simp only [ft] at c28; simp only [c28, ↓reduceDIte] at hok ⊢
                                  have hs := (quic_scan_close_frame_exact buf p0 end_v strict true check_utf8).1 hok
                                  exact ⟨QuicValidFrame.close_transport rfl (by omega) hhi c28 hs.1, Int.lt_trans hb0.2.1 hs.2.1, hs.2.2⟩
                                · simp only [ft] at c28; simp only [c28, ↓reduceDIte] at hok ⊢
                                  by_cases c29 : ft = 29
                                  · simp only [ft] at c29; simp only [c29, ↓reduceDIte] at hok ⊢
                                    have hs := (quic_scan_close_frame_exact buf p0 end_v strict false check_utf8).1 hok
                                    exact ⟨QuicValidFrame.close_app rfl (by omega) hhi c29 hs.1, Int.lt_trans hb0.2.1 hs.2.1, hs.2.2⟩
                                  · simp only [ft] at c29; simp only [c29, ↓reduceDIte] at hok; omega
    · have hnhi : (!decide (quic_checked_varint_hi_typed buf pos = 0)) = true := by
        simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hhi
      simp only [hnhi, ↓reduceDIte] at hok; omega

/-- Independent inductive decrypted RFC 9000 frame-stream specification partitioning `[pos, end_v)`. -/
inductive QuicValidFrameStream (buf : List Int) (end_v : Int) (strict check_utf8 : Bool) :
    Int → Nat → Prop where
  | done : QuicValidFrameStream buf end_v strict check_utf8 end_v 0
  | cons {pos nx : Int} {k : Nat} :
      QuicValidFrame buf end_v strict check_utf8 pos nx →
      pos < nx → nx ≤ end_v →
      QuicValidFrameStream buf end_v strict check_utf8 nx k →
      QuicValidFrameStream buf end_v strict check_utf8 pos (k + 1)

private theorem frames_loop_stream_sound (m : Nat) :
    ∀ (buf : List Int) (pos end_v : Int) (strict check_utf8 : Bool) (hrem : (m : Int) ≥ 0),
      0 ≤ quic_checked_frames_loop_typed buf pos end_v strict check_utf8 (m : Int) hrem →
      ∃ k, k ≤ m ∧ QuicValidFrameStream buf end_v strict check_utf8 pos k ∧ (pos < end_v → 1 ≤ k) := by
  induction m with
  | zero =>
    intro buf pos end_v strict check_utf8 hrem hok
    rw [quic_checked_frames_loop_typed] at hok
    by_cases heq : pos = end_v
    · subst heq; exact ⟨0, by omega, QuicValidFrameStream.done, fun h => by omega⟩
    · simp only [heq, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte] at hok; omega
  | succ m ih =>
    intro buf pos end_v strict check_utf8 hrem hok
    rw [quic_checked_frames_loop_typed] at hok
    by_cases heq : pos = end_v
    · subst heq; exact ⟨0, by omega, QuicValidFrameStream.done, fun h => by omega⟩
    · simp only [heq, show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte] at hok
      by_cases hneg : quic_checked_quic_scan_frame_typed buf pos end_v strict check_utf8 < 0
      · simp only [hneg, ↓reduceDIte] at hok; omega
      · simp only [hneg, ↓reduceDIte] at hok
        by_cases hle : quic_checked_quic_scan_frame_typed buf pos end_v strict check_utf8 ≤ pos
        · simp only [hle, ↓reduceDIte] at hok; omega
        · simp only [hle, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, ↓reduceDIte] at hok
          have hf := quic_scan_frame_sound buf pos end_v strict check_utf8 (by omega)
          have hrec := ih buf (quic_checked_quic_scan_frame_typed buf pos end_v strict check_utf8)
            end_v strict check_utf8 (by omega) hok
          rcases hrec with ⟨k, hkm, hst, _⟩
          exact ⟨k + 1, by omega, QuicValidFrameStream.cons hf.1 hf.2.1 hf.2.2 hst, fun _ => by omega⟩

/-- End-to-end inductive frame-stream soundness for `quic-validate-frames` and `quic-valid?`. -/
theorem quic_validate_frames_stream_sound
    (buf : List Int) (off n max_frames : Int) (req_ne strict utf8 : Bool) :
    (0 ≤ quic_checked_quic_validate_frames_typed buf off n max_frames req_ne strict utf8 →
      0 ≤ off ∧ 0 ≤ n ∧ off + n ≤ aU8VecLenTyped buf ∧
      1 ≤ max_frames ∧ max_frames ≤ 1048576 ∧ (req_ne = true → 0 < n) ∧
      ∃ k, k ≤ max_frames.toNat ∧ QuicValidFrameStream buf (off + n) strict utf8 off k) ∧
    (quic_checked_quic_valid_p_typed buf off n max_frames = true →
      0 ≤ off ∧ 0 < n ∧ off + n ≤ aU8VecLenTyped buf ∧
      1 ≤ max_frames ∧ max_frames ≤ 1048576 ∧
      ∃ k, 1 ≤ k ∧ k ≤ max_frames.toNat ∧ QuicValidFrameStream buf (off + n) false true off k) := by
  constructor
  · intro hok
    unfold quic_checked_quic_validate_frames_typed at hok
    by_cases hcond : (if _h : off < 0 then true else if _h : n < 0 then true else
        if _h : (!quic_checked_check_span_typed (aU8VecLenTyped buf) off n) = true then true else
        if _h : max_frames < 1 then true else decide (max_frames > 1048576)) = true
    · simp only [hcond, ↓reduceDIte] at hok; omega
    · have hcf := Bool.eq_false_iff.mpr hcond
      simp only [hcf, Bool.false_eq_true, ↓reduceDIte] at hok
      have hgood : 0 ≤ off ∧ 0 ≤ n ∧ quic_checked_check_span_typed (aU8VecLenTyped buf) off n = true ∧
          1 ≤ max_frames ∧ max_frames ≤ 1048576 := by
        by_cases h1 : off < 0
        · exfalso; apply hcond; simp only [h1, ↓reduceDIte]
        · by_cases h2 : n < 0
          · exfalso; apply hcond; simp only [h1, h2, ↓reduceDIte]
          · cases h3 : quic_checked_check_span_typed (aU8VecLenTyped buf) off n
            · exfalso; apply hcond; simp only [h1, h2, h3, Bool.not_false, ↓reduceDIte]
            · by_cases h4 : max_frames < 1
              · exfalso; apply hcond; simp only [h1, h2, h3, Bool.not_true, Bool.false_eq_true, h4, ↓reduceDIte]
              · by_cases h5 : max_frames > 1048576
                · exfalso; apply hcond
                  simp only [h1, h2, h3, Bool.not_true, Bool.false_eq_true, h4, decide_eq_true h5, ↓reduceDIte]
                · exact ⟨by omega, by omega, rfl, by omega, by omega⟩
      have hsp := (check_span_iff _ _ _).mp hgood.2.2.1
      by_cases hn0 : n = 0
      · simp only [hn0, ↓reduceDIte] at hok
        cases req_ne
        · refine ⟨hgood.1, hgood.2.1, by omega, hgood.2.2.2.1, hgood.2.2.2.2, (fun h => by cases h),
                  0, by omega, ?_⟩
          rw [hn0, Int.add_zero]; exact QuicValidFrameStream.done
        · simp only [↓reduceDIte] at hok; omega
      · simp only [hn0, ↓reduceDIte] at hok
        have hcast : (max_frames.toNat : Int) = max_frames := by omega
        have hok' : 0 ≤ quic_checked_frames_loop_typed buf off (off + n) strict utf8
            (max_frames.toNat : Int) (by omega) := by simpa [hcast] using hok
        have hs := frames_loop_stream_sound max_frames.toNat buf off (off + n) strict utf8 (by omega) hok'
        rcases hs with ⟨k, hkm, hst, _⟩
        exact ⟨hgood.1, hgood.2.1, by omega, hgood.2.2.2.1, hgood.2.2.2.2, fun _ => by omega, k, hkm, hst⟩
  · intro hok
    unfold quic_checked_quic_valid_p_typed at hok
    by_cases hpre : (if _h : off < 0 then true else if _h : n ≤ 0 then true else
        !(quic_checked_check_span_typed (aU8VecLenTyped buf) off n)) = true
    · simp only [hpre, ↓reduceDIte] at hok; cases hok
    · simp only [Bool.eq_false_iff.mpr hpre, Bool.false_eq_true, ↓reduceDIte,
                 Bool.and_eq_true, decide_eq_true_eq] at hok
      have hgood : 0 ≤ off ∧ 0 < n ∧ quic_checked_check_span_typed (aU8VecLenTyped buf) off n = true := by
        by_cases h1 : off < 0
        · exfalso; apply hpre; simp only [h1, ↓reduceDIte]
        · by_cases h2 : n ≤ 0
          · exfalso; apply hpre; simp only [h1, h2, ↓reduceDIte]
          · cases h3 : quic_checked_check_span_typed (aU8VecLenTyped buf) off n
            · exfalso; apply hpre; simp only [h1, h2, h3, Bool.not_false, ↓reduceDIte]
            · exact ⟨by omega, by omega, rfl⟩
      have hv_ok : 0 ≤ quic_checked_quic_validate_frames_typed buf off n max_frames true false true := hok.1
      unfold quic_checked_quic_validate_frames_typed at hv_ok
      by_cases hcond : (if _h : off < 0 then true else if _h : n < 0 then true else
          if _h : (!quic_checked_check_span_typed (aU8VecLenTyped buf) off n) = true then true else
          if _h : max_frames < 1 then true else decide (max_frames > 1048576)) = true
      · simp only [hcond, ↓reduceDIte] at hv_ok; omega
      · have hcf := Bool.eq_false_iff.mpr hcond
        simp only [hcf, Bool.false_eq_true, show ¬ (n = 0) by omega, ↓reduceDIte] at hv_ok
        have hm : 1 ≤ max_frames ∧ max_frames ≤ 1048576 := by
          by_cases h4 : max_frames < 1
          · exfalso; apply hcond
            simp only [show ¬ (off < 0) by omega, show ¬ (n < 0) by omega, hgood.2.2,
                       Bool.not_true, Bool.false_eq_true, h4, ↓reduceDIte]
          · by_cases h5 : max_frames > 1048576
            · exfalso; apply hcond
              simp only [show ¬ (off < 0) by omega, show ¬ (n < 0) by omega, hgood.2.2,
                         Bool.not_true, Bool.false_eq_true, h4, decide_eq_true h5, ↓reduceDIte]
            · omega
        have hsp := (check_span_iff _ _ _).mp hgood.2.2
        have hcast : (max_frames.toNat : Int) = max_frames := by omega
        have hok' : 0 ≤ quic_checked_frames_loop_typed buf off (off + n) false true
            (max_frames.toNat : Int) (by omega) := by simpa [hcast] using hv_ok
        have hs := frames_loop_stream_sound max_frames.toNat buf off (off + n) false true (by omega) hok'
        rcases hs with ⟨k, hkm, hst, hk1⟩
        exact ⟨hgood.1, hgood.2.1, by omega, hm.1, hm.2, k, hk1 (by omega), hkm, hst⟩

theorem quic_scan_frame_rejects_unknown (buf : List Int) (pos end_v : Int)
    (strict check_utf8 : Bool)
    (hp0 : 0 ≤ quic_checked_scan_varint_next_typed buf pos end_v true)
    (hunk : quic_checked_varint_hi_typed buf pos ≠ 0 ∨
            quic_checked_varint_lo_typed buf pos > 30) :
    quic_checked_quic_scan_frame_typed buf pos end_v strict check_utf8 = -13 := by
  have hv := varint_hi_lo_valid buf pos
  have hr := (quic_u62_valid_iff _ _).mp hv
  unfold quic_checked_quic_scan_frame_typed
  simp only [show ¬ (quic_checked_scan_varint_next_typed buf pos end_v true < 0) by omega, ↓reduceDIte]
  rcases hunk with hhi | hgt
  · have hnhi : (!decide (quic_checked_varint_hi_typed buf pos = 0)) = true := by
      simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hhi
    simp only [hnhi, ↓reduceDIte]
  · by_cases hhi0 : quic_checked_varint_hi_typed buf pos = 0
    · simp only [hhi0, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      have hf1 : (((decide (quic_checked_varint_lo_typed buf pos = 0)) ||
                   (decide (quic_checked_varint_lo_typed buf pos = 1))) ||
                   (decide (quic_checked_varint_lo_typed buf pos = 30))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      have hf2 : ((decide (quic_checked_varint_lo_typed buf pos ≥ 8)) &&
                  (decide (quic_checked_varint_lo_typed buf pos ≤ 15))) = false := by
        simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
      have hf3 : (((decide (quic_checked_varint_lo_typed buf pos = 16)) ||
                   (decide (quic_checked_varint_lo_typed buf pos = 20))) ||
                   (decide (quic_checked_varint_lo_typed buf pos = 25))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      have hf4 : ((decide (quic_checked_varint_lo_typed buf pos = 17)) ||
                  (decide (quic_checked_varint_lo_typed buf pos = 21))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      have hf5 : ((((decide (quic_checked_varint_lo_typed buf pos = 18)) ||
                    (decide (quic_checked_varint_lo_typed buf pos = 19))) ||
                    (decide (quic_checked_varint_lo_typed buf pos = 22))) ||
                    (decide (quic_checked_varint_lo_typed buf pos = 23))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      have hf6 : ((decide (quic_checked_varint_lo_typed buf pos = 26)) ||
                  (decide (quic_checked_varint_lo_typed buf pos = 27))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hf1, hf2, hf3, hf4, hf5, hf6, Bool.false_eq_true,
                 show ¬ (quic_checked_varint_lo_typed buf pos = 2) by omega,
                 show ¬ (quic_checked_varint_lo_typed buf pos = 3) by omega,
                 show ¬ (quic_checked_varint_lo_typed buf pos = 4) by omega,
                 show ¬ (quic_checked_varint_lo_typed buf pos = 5) by omega,
                 show ¬ (quic_checked_varint_lo_typed buf pos = 6) by omega,
                 show ¬ (quic_checked_varint_lo_typed buf pos = 7) by omega,
                 show ¬ (quic_checked_varint_lo_typed buf pos = 24) by omega,
                 show ¬ (quic_checked_varint_lo_typed buf pos = 28) by omega,
                 show ¬ (quic_checked_varint_lo_typed buf pos = 29) by omega, ↓reduceDIte]
    · have hnhi : (!decide (quic_checked_varint_hi_typed buf pos = 0)) = true := by
        simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hhi0
      simp only [hnhi, ↓reduceDIte]

private theorem frames_loop_exact_end (buf : List Int) (pos end_v : Int)
    (strict check_utf8 : Bool) (rem : Int) (hrem : 0 ≤ rem)
    (hok : 0 ≤ quic_checked_frames_loop_typed buf pos end_v strict check_utf8 rem hrem) :
    quic_checked_frames_loop_typed buf pos end_v strict check_utf8 rem hrem = end_v := by
  induction hn : rem.toNat generalizing pos rem with
  | zero =>
    unfold quic_checked_frames_loop_typed at hok ⊢
    by_cases heq : pos = end_v
    · simp only [heq, ↓reduceDIte]
    · simp only [heq, show rem ≤ 0 by omega, ↓reduceDIte] at hok; omega
  | succ k ih =>
    unfold quic_checked_frames_loop_typed at hok ⊢
    by_cases heq : pos = end_v
    · simp only [heq, ↓reduceDIte]
    · simp only [heq, show ¬ (rem ≤ 0) by omega, ↓reduceDIte] at hok ⊢
      by_cases hneg : quic_checked_quic_scan_frame_typed buf pos end_v strict check_utf8 < 0
      · simp only [hneg, ↓reduceDIte] at hok; omega
      · simp only [hneg, ↓reduceDIte] at hok ⊢
        by_cases hle : quic_checked_quic_scan_frame_typed buf pos end_v strict check_utf8 ≤ pos
        · simp only [hle, ↓reduceDIte] at hok; omega
        · simp only [hle, ↓reduceDIte] at hok ⊢
          exact ih (quic_checked_quic_scan_frame_typed buf pos end_v strict check_utf8)
            (rem - 1) (by omega) hok (by omega)

theorem quic_validate_frames_exact_and_fail_closed
    (buf : List Int) (off n max_frames : Int) (req_ne strict utf8 : Bool) :
    ((off < 0 ∨ n < 0 ∨ quic_checked_check_span_typed (aU8VecLenTyped buf) off n = false ∨
      max_frames < 1 ∨ max_frames > 1048576) →
      quic_checked_quic_validate_frames_typed buf off n max_frames req_ne strict utf8 = -1) ∧
    (0 ≤ off ∧ n = 0 ∧ off ≤ aU8VecLenTyped buf ∧ 1 ≤ max_frames ∧ max_frames ≤ 1048576 ∧
     req_ne = true →
      quic_checked_quic_validate_frames_typed buf off n max_frames req_ne strict utf8 = -14) ∧
    (0 ≤ quic_checked_quic_validate_frames_typed buf off n max_frames req_ne strict utf8 →
      quic_checked_quic_validate_frames_typed buf off n max_frames req_ne strict utf8 = off + n) ∧
    ((off < 0 ∨ n ≤ 0 ∨ quic_checked_check_span_typed (aU8VecLenTyped buf) off n = false ∨
      max_frames < 1 ∨ max_frames > 1048576) →
      quic_checked_quic_valid_p_typed buf off n max_frames = false) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hbad; unfold quic_checked_quic_validate_frames_typed
    have hcond : (if _h : off < 0 then true else if _h : n < 0 then true else
        if _h : (!quic_checked_check_span_typed (aU8VecLenTyped buf) off n) = true then true else
        if _h : max_frames < 1 then true else decide (max_frames > 1048576)) = true := by
      by_cases h1 : off < 0
      · simp only [h1, ↓reduceDIte]
      · simp only [h1, ↓reduceDIte]
        by_cases h2 : n < 0
        · simp only [h2, ↓reduceDIte]
        · simp only [h2, ↓reduceDIte]
          by_cases h3 : quic_checked_check_span_typed (aU8VecLenTyped buf) off n = true
          · simp only [h3, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
            by_cases h4 : max_frames < 1
            · simp only [h4, ↓reduceDIte]
            · simp only [h4, ↓reduceDIte, decide_eq_true_eq]
              rcases hbad with h | h | h | h | h
              · omega
              · omega
              · rw [h3] at h; cases h
              · omega
              · omega
          · simp only [Bool.eq_false_iff.mpr h3, Bool.not_false, ↓reduceDIte]
    simp only [hcond, ↓reduceDIte]
  · intro ⟨h0, hn0, hlen, hm1, hm2, hne⟩; unfold quic_checked_quic_validate_frames_typed
    have hsp : quic_checked_check_span_typed (aU8VecLenTyped buf) off n = true := by
      rw [check_span_iff]; omega
    have hcond : (if _h : off < 0 then true else if _h : n < 0 then true else
        if _h : (!quic_checked_check_span_typed (aU8VecLenTyped buf) off n) = true then true else
        if _h : max_frames < 1 then true else decide (max_frames > 1048576)) = false := by
      simp only [show ¬ (off < 0) by omega, show ¬ (n < 0) by omega, hsp, Bool.not_true,
                 Bool.false_eq_true, show ¬ (max_frames < 1) by omega,
                 show decide (max_frames > 1048576) = false by
                   simp only [decide_eq_false_iff_not]; omega, ↓reduceDIte]
    simp only [hcond, Bool.false_eq_true, ↓reduceDIte]
    simp only [hn0, hne, ↓reduceDIte]
  · intro hok; unfold quic_checked_quic_validate_frames_typed at hok ⊢
    by_cases hcond : (if _h : off < 0 then true else if _h : n < 0 then true else
        if _h : (!quic_checked_check_span_typed (aU8VecLenTyped buf) off n) = true then true else
        if _h : max_frames < 1 then true else decide (max_frames > 1048576)) = true
    · simp only [hcond, ↓reduceDIte] at hok; omega
    · have hcf := Bool.eq_false_iff.mpr hcond
      simp only [hcf, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
      have hm1 : 1 ≤ max_frames := by
        by_cases hlt : max_frames < 1
        · exfalso; apply hcond
          by_cases h1 : off < 0
          · simp only [h1, ↓reduceDIte]
          · simp only [h1, ↓reduceDIte]
            by_cases h2 : n < 0
            · simp only [h2, ↓reduceDIte]
            · simp only [h2, ↓reduceDIte]
              by_cases h3 : (!quic_checked_check_span_typed (aU8VecLenTyped buf) off n) = true
              · simp only [h3, ↓reduceDIte]
              · simp only [Bool.eq_false_iff.mpr h3, Bool.false_eq_true, ↓reduceDIte, hlt]
        · omega
      by_cases hn0 : n = 0
      · simp only [hn0, ↓reduceDIte] at hok ⊢
        cases req_ne
        · simp only [Bool.false_eq_true, ↓reduceDIte]; omega
        · simp only [↓reduceDIte] at hok; omega
      · simp only [hn0, ↓reduceDIte] at hok ⊢
        exact frames_loop_exact_end buf off (off + n) strict utf8 max_frames (by omega) hok
  · intro hbad; unfold quic_checked_quic_valid_p_typed
    by_cases hpre : (if _h : off < 0 then true else if _h : n ≤ 0 then true else
        !(quic_checked_check_span_typed (aU8VecLenTyped buf) off n)) = true
    · simp only [hpre, ↓reduceDIte]
    · have hpf := Bool.eq_false_iff.mpr hpre
      simp only [hpf, Bool.false_eq_true, ↓reduceDIte]
      have hgood : 0 ≤ off ∧ 0 < n ∧ quic_checked_check_span_typed (aU8VecLenTyped buf) off n = true := by
        by_cases h1 : off < 0
        · exfalso; apply hpre; simp only [h1, ↓reduceDIte]
        · by_cases h2 : n ≤ 0
          · exfalso; apply hpre; simp only [h1, h2, ↓reduceDIte]
          · cases h3 : quic_checked_check_span_typed (aU8VecLenTyped buf) off n
            · exfalso; apply hpre; simp only [h1, h2, h3, Bool.not_false, ↓reduceDIte]
            · exact ⟨by omega, by omega, rfl⟩
      have hneg : quic_checked_quic_validate_frames_typed buf off n max_frames true false true = -1 := by
        unfold quic_checked_quic_validate_frames_typed
        have hc : (if _h : off < 0 then true else if _h : n < 0 then true else
            if _h : (!quic_checked_check_span_typed (aU8VecLenTyped buf) off n) = true then true else
            if _h : max_frames < 1 then true else decide (max_frames > 1048576)) = true := by
          simp only [show ¬ (off < 0) by omega, show ¬ (n < 0) by omega, hgood.2.2,
                     Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
          by_cases hm : max_frames < 1
          · simp only [hm, ↓reduceDIte]
          · simp only [hm, ↓reduceDIte, decide_eq_true_eq]
            rcases hbad with h | h | h | h | h
            · omega
            · omega
            · rw [hgood.2.2] at h; cases h
            · omega
            · omega
        simp only [hc, ↓reduceDIte]
      rw [hneg]; rfl

/-! ## Section 5: Checked Result Encoders & Frame Roundtrips -/

theorem quic_encode_varint_u62_checked_roundtrip (hi lo : Int) :
    (quic_checked_quic_u62_valid_p_typed hi lo = false →
      ∃ msg, quic_checked_quic_encode_varint_u62_checked_typed hi lo = ResultResult.result_err msg) ∧
    (quic_checked_quic_u62_valid_p_typed hi lo = true →
      ∃ enc, quic_checked_quic_encode_varint_u62_checked_typed hi lo = ResultResult.result_ok enc ∧
        aU8VecLenTyped enc = quic_checked_quic_varint_size_u62_typed hi lo ∧
        quic_checked_quic_scan_varint_typed enc 0 (aU8VecLenTyped enc) true =
          QuicCheckedQuicvarintres.quic_checked_quicvarintres hi lo (aU8VecLenTyped enc) 0) := by
  have hcl := quic_varint_size_u62_classification hi lo
  constructor
  · intro hinv
    have hsz0 : quic_checked_quic_varint_size_u62_typed hi lo = 0 := hcl.1.mpr hinv
    unfold quic_checked_quic_encode_varint_u62_checked_typed
    simp only [hsz0, show (0 : Int) < 1 by omega, decide_true, Bool.true_or, ↓reduceDIte]
    exact ⟨_, rfl⟩
  · intro hv
    have hsz_rng : 1 ≤ quic_checked_quic_varint_size_u62_typed hi lo ∧
                   quic_checked_quic_varint_size_u62_typed hi lo ≤ 8 := by
      unfold quic_checked_quic_varint_size_u62_typed
      simp only [hv, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      repeat (split <;> try omega)
    let sz := quic_checked_quic_varint_size_u62_typed hi lo
    let enc := quic_checked_quic_encode_varint_u62_typed (aU8VecMakeTyped sz 0) 0 hi lo
    have hbad : (decide (sz < 1) || decide (sz > 8)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hrt := quic_varint_encode_scan_roundtrip (aU8VecMakeTyped sz 0) 0 sz hi lo true
      hv (by omega) (by omega) (by rw [u8Len_make sz 0 (by omega)]; omega)
    refine ⟨enc, ?_, ?_, ?_⟩
    · unfold quic_checked_quic_encode_varint_u62_checked_typed
      dsimp only [sz] at hbad
      simp only [hbad, Bool.false_eq_true, ↓reduceDIte]; rfl
    · rw [hrt.1, u8Len_make sz 0 (by omega)]
    · rw [hrt.1, u8Len_make sz 0 (by omega)]
      have h2 := hrt.2; simp only [Int.zero_add] at h2; exact h2

theorem quic_encode_crypto_hdr_checked_roundtrip (ohi olo lhi llo : Int) :
    (quic_checked_quic_u62_add_fits_p_typed ohi olo lhi llo = false →
      ∃ msg, quic_checked_quic_encode_crypto_hdr_checked_typed ohi olo lhi llo = ResultResult.result_err msg) ∧
    (quic_checked_quic_u62_add_fits_p_typed ohi olo lhi llo = true →
      ∃ enc, quic_checked_quic_encode_crypto_hdr_checked_typed ohi olo lhi llo = ResultResult.result_ok enc ∧
        aU8VecLenTyped enc = quic_checked_quic_crypto_hdr_size_typed ohi olo lhi llo ∧
        quic_checked_get_u8_typed enc 0 = 6 ∧
        quic_checked_quic_scan_varint_typed enc 1 (aU8VecLenTyped enc) true =
          QuicCheckedQuicvarintres.quic_checked_quicvarintres ohi olo
            (1 + quic_checked_quic_varint_size_u62_typed ohi olo) 0 ∧
        quic_checked_quic_scan_varint_typed enc
            (1 + quic_checked_quic_varint_size_u62_typed ohi olo) (aU8VecLenTyped enc) true =
          QuicCheckedQuicvarintres.quic_checked_quicvarintres lhi llo (aU8VecLenTyped enc) 0) := by
  constructor
  · intro hnf
    have hsz0 : quic_checked_quic_crypto_hdr_size_typed ohi olo lhi llo = 0 := by
      unfold quic_checked_quic_crypto_hdr_size_typed; simp only [hnf, Bool.not_false, ↓reduceDIte]
    unfold quic_checked_quic_encode_crypto_hdr_checked_typed
    simp only [hsz0, show (0 : Int) < 3 by omega, decide_true, Bool.true_or, ↓reduceDIte]
    exact ⟨_, rfl⟩
  · intro hfit
    have ⟨hov, hlv, _⟩ := (quic_u62_add_fits_iff_val ohi olo lhi llo).mp hfit
    have hosz_rng : 1 ≤ quic_checked_quic_varint_size_u62_typed ohi olo ∧
                    quic_checked_quic_varint_size_u62_typed ohi olo ≤ 8 := by
      unfold quic_checked_quic_varint_size_u62_typed
      simp only [hov, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]; repeat (split <;> try omega)
    have hlsz_rng : 1 ≤ quic_checked_quic_varint_size_u62_typed lhi llo ∧
                    quic_checked_quic_varint_size_u62_typed lhi llo ≤ 8 := by
      unfold quic_checked_quic_varint_size_u62_typed
      simp only [hlv, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]; repeat (split <;> try omega)
    have hsz_eq : quic_checked_quic_crypto_hdr_size_typed ohi olo lhi llo =
        1 + (quic_checked_quic_varint_size_u62_typed ohi olo + quic_checked_quic_varint_size_u62_typed lhi llo) := by
      unfold quic_checked_quic_crypto_hdr_size_typed
      simp only [hfit, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    let sz := quic_checked_quic_crypto_hdr_size_typed ohi olo lhi llo
    let osz := quic_checked_quic_varint_size_u62_typed ohi olo
    let lsz := quic_checked_quic_varint_size_u62_typed lhi llo
    let o0 := quic_checked_put_u8_typed (aU8VecMakeTyped sz 0) 0 6
    let o1 := quic_checked_quic_encode_varint_u62_typed o0 1 ohi olo
    let enc := quic_checked_quic_encode_varint_u62_typed o1 (1 + osz) lhi llo
    have ho0_len : aU8VecLenTyped o0 = sz := by rw [quic_put_len, u8Len_make sz 0 (by omega)]
    have ho1_len : aU8VecLenTyped o1 = sz := by rw [quic_encode_varint_u62_len, ho0_len]
    have henc_len : aU8VecLenTyped enc = sz := by rw [quic_encode_varint_u62_len, ho1_len]
    have henc_eq : quic_checked_quic_encode_crypto_hdr_typed (aU8VecMakeTyped sz 0) 0 ohi olo lhi llo = enc := by
      unfold quic_checked_quic_encode_crypto_hdr_typed
      have hsp : quic_checked_check_span_typed (aU8VecLenTyped (aU8VecMakeTyped sz 0)) 0 sz = true := by
        rw [u8Len_make sz 0 (by omega), check_span_iff]; omega
      have hsz_ne : ¬ (sz = 0) := by omega
      change (if _h : (if _h : sz = 0 then true else !(quic_checked_check_span_typed (aU8VecLenTyped (aU8VecMakeTyped sz 0)) 0 sz)) = true then _ else _) = enc
      simp only [hsz_ne, hsp, Bool.not_true, Bool.false_eq_true, Int.zero_add, ↓reduceDIte]; rfl
    have hbad : (decide (sz < 3) || decide (sz > 17)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hb0 : quic_checked_get_u8_typed enc 0 = 6 := by
      rw [quic_encode_varint_u62_ne o1 (1 + osz) lhi llo 0 (by omega) (by omega) (by rw [ho1_len]; omega) (by omega)]
      rw [quic_encode_varint_u62_ne o0 1 ohi olo 0 (by omega) (by omega) (by rw [ho0_len]; omega) (by omega)]
      exact quic_put_same (aU8VecMakeTyped sz 0) 0 6 (by omega) (by rw [u8Len_make sz 0 (by omega)]; omega) (by omega) (by omega)
    have hrt_l := quic_varint_encode_scan_roundtrip o1 (1 + osz) sz lhi llo true
      hlv (by omega) (by omega) (by rw [ho1_len]; omega)
    have hrt_o := quic_varint_encode_scan_roundtrip o0 1 (1 + osz) ohi olo true
      hov (by omega) (by omega) (by rw [ho0_len]; omega)
    have hbytes_o : ∀ j, 1 ≤ j → j < 1 + osz →
        quic_checked_get_u8_typed enc j = quic_checked_get_u8_typed o1 j := fun j hj0 hj1 =>
      quic_encode_varint_u62_ne o1 (1 + osz) lhi llo j (by omega) (by omega) (by rw [ho1_len]; omega) (Or.inl hj1)
    have hnx_o1 : quic_checked_scan_varint_next_typed o1 1 (1 + osz) true = 1 + osz := by
      have h1 := hrt_o.2; unfold quic_checked_quic_scan_varint_typed at h1
      change (if _h : quic_checked_scan_varint_next_typed o1 1 (1 + osz) true < 0 then _ else _) = _ at h1
      by_cases hneg : quic_checked_scan_varint_next_typed o1 1 (1 + osz) true < 0
      · simp only [hneg, ↓reduceDIte] at h1; injection h1 with _ _ hnext _; omega
      · simp only [hneg, ↓reduceDIte] at h1; injection h1 with _ _ hnx
    have hnb_o1 : ((((decide ((1 : Int) < 0)) || (decide (1 + osz < 0))) || (decide (1 > 1 + osz))) ||
        (decide (1 + osz > aU8VecLenTyped o1))) = false := by
      rw [ho1_len]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hscan_o : quic_checked_quic_scan_varint_typed enc 1 sz true =
        QuicCheckedQuicvarintres.quic_checked_quicvarintres ohi olo (1 + osz) 0 := by
      have hrt_o2 := quic_varint_encode_scan_roundtrip o0 1 sz ohi olo true
        hov (by omega) (by omega) (by rw [ho0_len]; omega)
      have hhi_eq : quic_checked_varint_hi_typed enc 1 = quic_checked_varint_hi_typed o1 1 := by
        unfold quic_checked_varint_hi_typed
        rw [hbytes_o 1 (by omega) (by omega)]
        by_cases h3 : (quic_checked_get_u8_typed o1 1).fdiv 64 = 3
        · have hosz8 : osz = 8 := by
            have h1 := hnx_o1; unfold quic_checked_scan_varint_next_typed at h1
            simp only [hnb_o1, Bool.false_eq_true, show ¬ ((1 : Int) = 1 + osz) by omega, h3,
                       show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 1) by omega,
                       show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte] at h1
            by_cases hr8 : 1 + osz - 1 < 8
            · simp only [hr8, ↓reduceDIte] at h1; omega
            · omega
          simp only [h3, ↓reduceDIte, hbytes_o (1 + 1) (by omega) (by omega),
                     hbytes_o (1 + 2) (by omega) (by omega), hbytes_o (1 + 3) (by omega) (by omega)]
        · simp only [h3, ↓reduceDIte]
      have hlo_eq : quic_checked_varint_lo_typed enc 1 = quic_checked_varint_lo_typed o1 1 := by
        unfold quic_checked_varint_lo_typed
        rw [hbytes_o 1 (by omega) (by omega)]
        have h1 := hnx_o1; unfold quic_checked_scan_varint_next_typed at h1
        simp only [hnb_o1, Bool.false_eq_true, show ¬ ((1 : Int) = 1 + osz) by omega, ↓reduceDIte] at h1
        by_cases ht0 : (quic_checked_get_u8_typed o1 1).fdiv 64 = 0
        · simp only [ht0, ↓reduceDIte]
        · simp only [ht0, ↓reduceDIte] at h1 ⊢
          by_cases ht1 : (quic_checked_get_u8_typed o1 1).fdiv 64 = 1
          · simp only [ht1, ↓reduceDIte] at h1 ⊢
            have hge2 : 2 ≤ osz := by
              by_cases hlt : 1 + osz - 1 < 2
              · simp only [hlt, ↓reduceDIte] at h1; omega
              · omega
            rw [hbytes_o (1 + 1) (by omega) (by omega)]
          · simp only [ht1, ↓reduceDIte] at h1 ⊢
            by_cases ht2 : (quic_checked_get_u8_typed o1 1).fdiv 64 = 2
            · simp only [ht2, ↓reduceDIte] at h1 ⊢
              have hge4 : 4 ≤ osz := by
                by_cases hlt : 1 + osz - 1 < 4
                · simp only [hlt, ↓reduceDIte] at h1; omega
                · omega
              rw [hbytes_o (1 + 1) (by omega) (by omega), hbytes_o (1 + 2) (by omega) (by omega),
                  hbytes_o (1 + 3) (by omega) (by omega)]
            · simp only [ht2, ↓reduceDIte] at h1 ⊢
              have hge8 : 8 ≤ osz := by
                by_cases hlt : 1 + osz - 1 < 8
                · simp only [hlt, ↓reduceDIte] at h1; omega
                · omega
              unfold quic_checked_get_u32be_typed
              rw [henc_len, ho1_len,
                  hbytes_o (1 + 4) (by omega) (by omega), hbytes_o (1 + 4 + 1) (by omega) (by omega),
                  hbytes_o (1 + 4 + 2) (by omega) (by omega), hbytes_o (1 + 4 + 3) (by omega) (by omega)]
      have hnx_eq : quic_checked_scan_varint_next_typed enc 1 sz true =
          quic_checked_scan_varint_next_typed o1 1 sz true := by
        unfold quic_checked_scan_varint_next_typed
        rw [henc_len, ho1_len, hbytes_o 1 (by omega) (by omega), hhi_eq, hlo_eq]
      unfold quic_checked_quic_scan_varint_typed
      rw [hnx_eq, hhi_eq, hlo_eq]
      exact hrt_o2.2
    refine ⟨enc, ?_, henc_len, hb0, ?_, ?_⟩
    · unfold quic_checked_quic_encode_crypto_hdr_checked_typed
      dsimp only [sz] at hbad
      simp only [hbad, Bool.false_eq_true, ↓reduceDIte]; rw [henc_eq]
    · rw [henc_len]; exact hscan_o
    · rw [henc_len]; have h2 := hrt_l.2
      have hsum_sz : 1 + osz + lsz = sz := by omega
      rw [hsum_sz] at h2; exact h2

theorem quic_encode_stream_hdr_checked_bounds (fin has_off has_len : Bool)
    (shi slo ohi olo lhi llo : Int) :
    (quic_checked_quic_stream_hdr_size_typed has_off has_len shi slo ohi olo lhi llo = 0 →
      ∃ msg, quic_checked_quic_encode_stream_hdr_checked_typed
        fin has_off has_len shi slo ohi olo lhi llo = ResultResult.result_err msg) ∧
    (quic_checked_quic_u62_valid_p_typed shi slo = true →
     (has_off = true → quic_checked_quic_u62_valid_p_typed ohi olo = true) →
     (has_len = true → quic_checked_quic_u62_valid_p_typed lhi llo = true) →
     (has_off = true → has_len = true → quic_checked_quic_u62_add_fits_p_typed ohi olo lhi llo = true) →
      ∃ enc, quic_checked_quic_encode_stream_hdr_checked_typed
        fin has_off has_len shi slo ohi olo lhi llo = ResultResult.result_ok enc ∧
        aU8VecLenTyped enc =
          quic_checked_quic_stream_hdr_size_typed has_off has_len shi slo ohi olo lhi llo ∧
        quic_checked_get_u8_typed enc 0 =
          ((8 + (if has_off = true then 4 else 0)) + (if has_len = true then 2 else 0)) +
          (if fin = true then 1 else 0)) := by
  constructor
  · intro hsz0
    unfold quic_checked_quic_encode_stream_hdr_checked_typed
    simp only [hsz0, show (0 : Int) < 2 by omega, decide_true, Bool.true_or, ↓reduceDIte]
    exact ⟨_, rfl⟩
  · intro hsv hov hlv hsum
    have hssz_rng : 1 ≤ quic_checked_quic_varint_size_u62_typed shi slo ∧
                    quic_checked_quic_varint_size_u62_typed shi slo ≤ 8 := by
      unfold quic_checked_quic_varint_size_u62_typed
      simp only [hsv, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]; repeat (split <;> try omega)
    have hosz_rng : 0 ≤ (if has_off = true then quic_checked_quic_varint_size_u62_typed ohi olo else 0) ∧
                    (if has_off = true then quic_checked_quic_varint_size_u62_typed ohi olo else 0) ≤ 8 := by
      cases has_off
      · simp only [Bool.false_eq_true, ↓reduceIte]; omega
      · simp only [↓reduceIte]
        have hv := hov rfl
        unfold quic_checked_quic_varint_size_u62_typed
        simp only [hv, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]; repeat (split <;> try omega)
    have hlsz_rng : 0 ≤ (if has_len = true then quic_checked_quic_varint_size_u62_typed lhi llo else 0) ∧
                    (if has_len = true then quic_checked_quic_varint_size_u62_typed lhi llo else 0) ≤ 8 := by
      cases has_len
      · simp only [Bool.false_eq_true, ↓reduceIte]; omega
      · simp only [↓reduceIte]
        have hv := hlv rfl
        unfold quic_checked_quic_varint_size_u62_typed
        simp only [hv, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]; repeat (split <;> try omega)
    have hsz_eq : quic_checked_quic_stream_hdr_size_typed has_off has_len shi slo ohi olo lhi llo =
        (1 + quic_checked_quic_varint_size_u62_typed shi slo) +
        ((if has_off = true then quic_checked_quic_varint_size_u62_typed ohi olo else 0) +
         (if has_len = true then quic_checked_quic_varint_size_u62_typed lhi llo else 0)) := by
      unfold quic_checked_quic_stream_hdr_size_typed
      have ho_ok : (if _h : has_off = true then quic_checked_quic_u62_valid_p_typed ohi olo else true) = true := by
        cases has_off
        · rfl
        · exact hov rfl
      have hl_ok : (if _h : has_len = true then quic_checked_quic_u62_valid_p_typed lhi llo else true) = true := by
        cases has_len
        · rfl
        · exact hlv rfl
      have hs_ok : (if _h : (has_off && has_len) = true then quic_checked_quic_u62_add_fits_p_typed ohi olo lhi llo else true) = true := by
        cases has_off <;> cases has_len
        · rfl
        · rfl
        · rfl
        · exact hsum rfl rfl
      simp only [hsv, ho_ok, hl_ok, hs_ok, Bool.not_true, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
      cases has_off <;> cases has_len <;> simp only [Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
    let sz : Int := quic_checked_quic_stream_hdr_size_typed has_off has_len shi slo ohi olo lhi llo
    have hsz_rng : 2 ≤ sz ∧ sz ≤ 25 := by omega
    have hbad : (decide (sz < 2) || decide (sz > 25)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    let ft : Int := (((8 + (if has_off = true then 4 else 0)) + (if has_len = true then 2 else 0)) +
               (if fin = true then 1 else 0))
    let ssz : Int := quic_checked_quic_varint_size_u62_typed shi slo
    let osz : Int := if has_off = true then quic_checked_quic_varint_size_u62_typed ohi olo else 0
    let o0 := quic_checked_put_u8_typed (aU8VecMakeTyped sz 0) 0 ft
    let o1 := quic_checked_quic_encode_varint_u62_typed o0 1 shi slo
    let o2 := if has_off = true then quic_checked_quic_encode_varint_u62_typed o1 (1 + ssz) ohi olo else o1
    let enc := if has_len = true then quic_checked_quic_encode_varint_u62_typed o2 (1 + ssz + osz) lhi llo else o2
    have ho0_len : aU8VecLenTyped o0 = sz := by rw [quic_put_len, u8Len_make sz 0 (by omega)]
    have ho1_len : aU8VecLenTyped o1 = sz := by rw [quic_encode_varint_u62_len, ho0_len]
    have ho2_len : aU8VecLenTyped o2 = sz := by
      change aU8VecLenTyped (if has_off = true then _ else _) = sz
      cases has_off <;> simp only [Bool.false_eq_true, ↓reduceIte, quic_encode_varint_u62_len, ho1_len]
    have henc_len : aU8VecLenTyped enc = sz := by
      change aU8VecLenTyped (if has_len = true then _ else _) = sz
      cases has_len <;> simp only [Bool.false_eq_true, ↓reduceIte, quic_encode_varint_u62_len, ho2_len]
    have henc_eq : quic_checked_quic_encode_stream_hdr_typed (aU8VecMakeTyped sz 0) 0
        fin has_off has_len shi slo ohi olo lhi llo = enc := by
      unfold quic_checked_quic_encode_stream_hdr_typed
      have hsp : quic_checked_check_span_typed (aU8VecLenTyped (aU8VecMakeTyped sz 0)) 0 sz = true := by
        rw [u8Len_make sz 0 (by omega), check_span_iff]; omega
      have hsz_ne : ¬ (sz = 0) := by omega
      change (if _h : (if _h : sz = 0 then true else !(quic_checked_check_span_typed (aU8VecLenTyped (aU8VecMakeTyped sz 0)) 0 sz)) = true then _ else _) = enc
      simp only [hsz_ne, hsp, Bool.not_true, Bool.false_eq_true, Int.zero_add, ↓reduceDIte]
      cases fin <;> cases has_off <;> cases has_len <;>
        simp only [Bool.false_eq_true, ↓reduceDIte, ↓reduceIte, enc, o2, o1, o0, ft, osz, ssz]
    have hft_rng : 0 ≤ ft ∧ ft ≤ 255 := by
      dsimp only [ft]; cases fin <;> cases has_off <;> cases has_len <;> simp only [Bool.false_eq_true, ↓reduceIte] <;> omega
    have hb0 : quic_checked_get_u8_typed enc 0 = ft := by
      have h2 : quic_checked_get_u8_typed enc 0 = quic_checked_get_u8_typed o2 0 := by
        change quic_checked_get_u8_typed (if has_len = true then _ else _) 0 = _
        cases has_len
        · rfl
        · simp only [↓reduceIte]
          exact quic_encode_varint_u62_ne o2 (1 + ssz + osz) lhi llo 0 (by omega) (by omega) (by rw [ho2_len]; omega) (by omega)
      have h1 : quic_checked_get_u8_typed o2 0 = quic_checked_get_u8_typed o1 0 := by
        change quic_checked_get_u8_typed (if has_off = true then _ else _) 0 = _
        cases has_off
        · rfl
        · simp only [↓reduceIte]
          exact quic_encode_varint_u62_ne o1 (1 + ssz) ohi olo 0 (by omega) (by omega) (by rw [ho1_len]; omega) (by omega)
      have h0 : quic_checked_get_u8_typed o1 0 = quic_checked_get_u8_typed o0 0 :=
        quic_encode_varint_u62_ne o0 1 shi slo 0 (by omega) (by omega) (by rw [ho0_len]; omega) (by omega)
      rw [h2, h1, h0]
      exact quic_put_same (aU8VecMakeTyped sz 0) 0 ft (by omega) (by rw [u8Len_make sz 0 (by omega)]; omega) hft_rng.1 hft_rng.2
    refine ⟨enc, ?_, henc_len, hb0⟩
    unfold quic_checked_quic_encode_stream_hdr_checked_typed
    dsimp only [sz] at hbad
    simp only [hbad, Bool.false_eq_true, ↓reduceDIte]; rw [henc_eq]

theorem quic_encode_ping_valid_frame (out : List Int) (wp : Int)
    (hwp : 0 ≤ wp) (hlen : wp + 1 ≤ aU8VecLenTyped out) :
    let enc := quic_checked_quic_encode_ping_typed out wp
    aU8VecLenTyped enc = aU8VecLenTyped out ∧
    quic_checked_get_u8_typed enc wp = 1 ∧
    quic_checked_quic_valid_p_typed enc wp 1 1 = true := by
  have hsp : quic_checked_check_span_typed (aU8VecLenTyped out) wp 1 = true := by
    rw [check_span_iff]; omega
  let enc := quic_checked_quic_encode_ping_typed out wp
  have henc_eq : enc = quic_checked_put_u8_typed out wp 1 := by
    change quic_checked_quic_encode_ping_typed out wp = _
    unfold quic_checked_quic_encode_ping_typed
    simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  have henc_len : aU8VecLenTyped enc = aU8VecLenTyped out := by rw [henc_eq, quic_put_len]
  have hb0 : quic_checked_get_u8_typed enc wp = 1 := by
    rw [henc_eq]; exact quic_put_same out wp 1 hwp (by omega) (by omega) (by omega)
  refine ⟨henc_len, hb0, ?_⟩
  have hsp2 : quic_checked_check_span_typed (aU8VecLenTyped enc) wp 1 = true := by
    rw [henc_len]; exact hsp
  have hscan_v : quic_checked_scan_varint_next_typed enc wp (wp + 1) true = wp + 1 := by
    unfold quic_checked_scan_varint_next_typed
    have hnb : ((((decide (wp < 0)) || (decide (wp + 1 < 0))) || (decide (wp > wp + 1))) ||
        (decide (wp + 1 > aU8VecLenTyped enc))) = false := by
      rw [henc_len]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hnb, Bool.false_eq_true, show ¬ (wp = wp + 1) by omega, hb0,
               fdiv_pos_eq 1 64 (by omega), show (1 : Int) / 64 = 0 by omega, ↓reduceDIte]
  have hhi0 : quic_checked_varint_hi_typed enc wp = 0 := by
    unfold quic_checked_varint_hi_typed; rw [hb0]
    simp only [fdiv_pos_eq 1 64 (by omega), show ¬ ((1 : Int) / 64 = 3) by omega, ↓reduceDIte]
  have hlo1 : quic_checked_varint_lo_typed enc wp = 1 := by
    unfold quic_checked_varint_lo_typed; rw [hb0]
    simp only [fdiv_pos_eq 1 64 (by omega), fmod_pos_eq 1 64 (by omega),
               show (1 : Int) / 64 = 0 by omega, show (1 : Int) % 64 = 1 by omega, ↓reduceDIte]
  have hscan_f : quic_checked_quic_scan_frame_typed enc wp (wp + 1) false true = wp + 1 := by
    unfold quic_checked_quic_scan_frame_typed
    rw [hscan_v, hhi0, hlo1]
    simp only [show ¬ (wp + 1 < 0) by omega, decide_true, Bool.not_true, Bool.false_eq_true,
               Bool.or_true, Bool.true_or, ↓reduceDIte]
  have hloop : quic_checked_frames_loop_typed enc wp (wp + 1) false true 1 (by omega) = wp + 1 := by
    unfold quic_checked_frames_loop_typed
    simp only [show ¬ (wp = wp + 1) by omega, show ¬ ((1 : Int) ≤ 0) by omega, hscan_f,
               show ¬ (wp + 1 < 0) by omega, show ¬ (wp + 1 ≤ wp) by omega, ↓reduceDIte]
    unfold quic_checked_frames_loop_typed
    simp only [↓reduceDIte]
  have hval : quic_checked_quic_validate_frames_typed enc wp 1 1 true false true = wp + 1 := by
    unfold quic_checked_quic_validate_frames_typed
    simp only [show ¬ (wp < 0) by omega, show ¬ ((1 : Int) < 0) by omega, hsp2,
               Bool.not_true, Bool.false_eq_true, show ¬ ((1 : Int) < 1) by omega,
               show decide ((1 : Int) > 1048576) = false by decide,
               show ¬ ((1 : Int) = 0) by omega, ↓reduceDIte]
    exact hloop
  unfold quic_checked_quic_valid_p_typed
  change (if _h : (if _h : wp < 0 then true else if _h : (1 : Int) ≤ 0 then true else !(quic_checked_check_span_typed (aU8VecLenTyped enc) wp 1)) = true then false else
    (decide (quic_checked_quic_validate_frames_typed enc wp 1 1 true false true ≥ 0) &&
     decide (quic_checked_quic_validate_frames_typed enc wp 1 1 true false true = wp + 1))) = true
  simp only [show ¬ (wp < 0) by omega, show ¬ ((1 : Int) ≤ 0) by omega, hsp2,
             Bool.not_true, Bool.false_eq_true, ↓reduceDIte, Bool.and_eq_true, decide_eq_true_eq]
  rw [hval]
  omega

/-! ## Section 6: 61-Bit `aRet61` Guarded-to-Typed `AVal` Correspondence -/

private theorem aval_in61_of_range {v : Int}
    (h0 : -1152921504606846976 ≤ v) (h1 : v ≤ 1152921504606846975) :
    aIn61 (AVal.int v) = true := by
  unfold aIn61; simp only [decide_eq_true_eq]; exact ⟨h0, h1⟩

private theorem aval_check_span_eq [AValModel] (n pos k : Int)
    (hn : -1152921504606846976 ≤ n ∧ n ≤ 1152921504606846975)
    (hp : -1152921504606846976 ≤ pos ∧ pos ≤ 1152921504606846975)
    (hk : -1152921504606846976 ≤ k ∧ k ≤ 1152921504606846975) :
    quic_checked_check_span (AVal.int n) (AVal.int pos) (AVal.int k) =
      aBool (quic_checked_check_span_typed n pos k) := by
  unfold quic_checked_check_span quic_checked_check_span_typed
  simp only [aval_in61_of_range hn.1 hn.2, aval_in61_of_range hp.1 hp.2, aval_in61_of_range hk.1 hk.2,
             aGuard, ↓reduceIte, aGe, aLe, aSub, aBool, aTruth]
  by_cases h1 : n ≥ 0 <;> by_cases h2 : pos ≥ 0 <;> by_cases h3 : pos ≤ n <;>
    by_cases h4 : k ≥ 0 <;> by_cases h5 : k ≤ n - pos <;> simp [h1, h2, h3, h4, h5]

private theorem aval_get_u8_eq [AValModel] (buf : List Int) (i : Int)
    (hi : -1152921504606846976 ≤ i ∧ i ≤ 1152921504606846975) :
    quic_checked_get_u8 (AVal.u8vec buf) (AVal.int i) =
      AVal.int (quic_checked_get_u8_typed buf i) := by
  have hb := u8Ref_bounds buf i
  unfold quic_checked_get_u8 quic_checked_get_u8_typed
  simp only [aIsU8Vec, aGuardTy, aval_in61_of_range hi.1 hi.2, aGuard, ↓reduceIte,
             aGe, aLt, aU8VecLen, aU8VecLenTyped, aBool, aTruth, Int.ofNat_eq_natCast]
  by_cases h1 : i ≥ 0
  · by_cases h2 : i < (buf.length : Int)
    · have href : aU8VecRef (AVal.u8vec buf) (AVal.int i) = AVal.int (aU8VecRefTyped buf i) := by
        have hlt : i.toNat < buf.length := by omega
        unfold aU8VecRef aU8VecRefTyped
        simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_eq_getElem hlt, Option.getD_some]
      simp only [h1, h2, ↓reduceIte, Bool.and_self, ↓reduceDIte, href, aTrue]
      exact aRet61_of_bounds (by omega) (by omega)
    · simp only [h1, h2, ↓reduceIte, Bool.and_false, Bool.false_eq_true, ↓reduceDIte, aTrue]
      exact aRet61_of_bounds (by omega) (by omega)
  · simp only [h1, ↓reduceIte, Bool.false_and, Bool.false_eq_true, ↓reduceDIte]
    exact aRet61_of_bounds (by omega) (by omega)

/-- 61-bit `aRet61` guarded-to-typed correspondence across core `quic_checked` `AVal` entrypoints:
    for all 61-bit in-range inputs, the runtime-guarded `AVal` functions never fault with
    `AVal.err "i64-range"` and match their `_typed` counterparts identically. -/
theorem quic_aval_guarded_correspondence [AValModel] :
    (∀ n pos k : Int,
      (-1152921504606846976 ≤ n ∧ n ≤ 1152921504606846975) →
      (-1152921504606846976 ≤ pos ∧ pos ≤ 1152921504606846975) →
      (-1152921504606846976 ≤ k ∧ k ≤ 1152921504606846975) →
      quic_checked_check_span (AVal.int n) (AVal.int pos) (AVal.int k) =
        aBool (quic_checked_check_span_typed n pos k)) ∧
    (∀ hi lo : Int,
      (-1152921504606846976 ≤ hi ∧ hi ≤ 1152921504606846975) →
      (-1152921504606846976 ≤ lo ∧ lo ≤ 1152921504606846975) →
      quic_checked_quic_u62_valid_p (AVal.int hi) (AVal.int lo) =
        aBool (quic_checked_quic_u62_valid_p_typed hi lo) ∧
      quic_checked_quic_varint_size_u62 (AVal.int hi) (AVal.int lo) =
        AVal.int (quic_checked_quic_varint_size_u62_typed hi lo)) ∧
    (∀ ver raw : Int,
      (-1152921504606846976 ≤ ver ∧ ver ≤ 1152921504606846975) →
      (-1152921504606846976 ≤ raw ∧ raw ≤ 1152921504606846975) →
      quic_checked_quic_long_pkt_type (AVal.int ver) (AVal.int raw) =
        AVal.int (quic_checked_quic_long_pkt_type_typed ver raw)) ∧
    (∀ (buf : List Int) (pos n dcid_len : Int),
      aU8VecLenTyped buf ≤ 1152921504606846975 →
      (-1152921504606846976 ≤ pos ∧ pos ≤ 1152921504606846975) →
      (-1152921504606846976 ≤ n ∧ n ≤ 1152921504606846975) →
      (-1152921504606846976 ≤ dcid_len ∧ dcid_len ≤ 1152921504606846975) →
      quic_checked_quic_validate_short_hdr
        (AVal.u8vec buf) (AVal.int pos) (AVal.int n) (AVal.int dcid_len) =
        AVal.int (quic_checked_quic_validate_short_hdr_typed buf pos n dcid_len)) := by
  refine ⟨aval_check_span_eq, ?_, ?_, ?_⟩
  · intro hi lo hhi hlo
    have hvalid : quic_checked_quic_u62_valid_p (AVal.int hi) (AVal.int lo) =
        aBool (quic_checked_quic_u62_valid_p_typed hi lo) := by
      unfold quic_checked_quic_u62_valid_p quic_checked_quic_u62_valid_p_typed
      simp only [aval_in61_of_range hhi.1 hhi.2, aval_in61_of_range hlo.1 hlo.2,
                 aGuard, ↓reduceIte, aGe, aLe, aBool, aTruth]
      by_cases h1 : hi ≥ 0 <;> by_cases h2 : hi ≤ 1073741823 <;>
        by_cases h3 : lo ≥ 0 <;> by_cases h4 : lo ≤ 4294967295 <;> simp [h1, h2, h3, h4]
    refine ⟨hvalid, ?_⟩
    unfold quic_checked_quic_varint_size_u62 quic_checked_quic_varint_size_u62_typed
    rw [hvalid]
    simp only [aval_in61_of_range hhi.1 hhi.2, aval_in61_of_range hlo.1 hlo.2, aGuard, ↓reduceIte]
    cases hv : quic_checked_quic_u62_valid_p_typed hi lo
    · simp only [aBool, aNot, aTruth, Bool.not_false, ↓reduceIte, ↓reduceDIte]
      exact aRet61_of_bounds (by omega) (by omega)
    · simp only [aBool, aNot, aTruth, aTrue, Bool.not_true, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte,
                 aGt, aLt]
      by_cases h1 : hi > 0
      · simp only [h1, ↓reduceIte, ↓reduceDIte]; exact aRet61_of_bounds (by omega) (by omega)
      · simp only [h1, ↓reduceIte, ↓reduceDIte]
        by_cases h2 : lo < 64
        · simp only [h2, ↓reduceIte, ↓reduceDIte]; exact aRet61_of_bounds (by omega) (by omega)
        · simp only [h2, ↓reduceIte, ↓reduceDIte]
          by_cases h3 : lo < 16384
          · simp only [h3, ↓reduceIte, ↓reduceDIte]; exact aRet61_of_bounds (by omega) (by omega)
          · simp only [h3, ↓reduceIte, ↓reduceDIte]
            by_cases h4 : lo < 1073741824
            · simp only [h4, ↓reduceIte, ↓reduceDIte]; exact aRet61_of_bounds (by omega) (by omega)
            · simp only [h4, ↓reduceIte, ↓reduceDIte]; exact aRet61_of_bounds (by omega) (by omega)
  · intro ver raw hver hraw
    unfold quic_checked_quic_long_pkt_type quic_checked_quic_long_pkt_type_typed
    simp only [aval_in61_of_range hver.1 hver.2, aval_in61_of_range hraw.1 hraw.2,
               aGuard, ↓reduceIte, aNumEq, aBool, aTruth]
    by_cases hv : ver = 1798521807
    · simp only [hv, ↓reduceIte, ↓reduceDIte]
      by_cases r1 : raw = 1
      · simp only [r1, ↓reduceIte, ↓reduceDIte]; exact aRet61_of_bounds (by omega) (by omega)
      · simp only [r1, ↓reduceIte, ↓reduceDIte]
        by_cases r2 : raw = 2
        · simp only [r2, ↓reduceIte, ↓reduceDIte]; exact aRet61_of_bounds (by omega) (by omega)
        · simp only [r2, ↓reduceIte, ↓reduceDIte]
          by_cases r3 : raw = 3
          · simp only [r3, ↓reduceIte, ↓reduceDIte]; exact aRet61_of_bounds (by omega) (by omega)
          · simp only [r3, ↓reduceIte, ↓reduceDIte]; exact aRet61_of_bounds (by omega) (by omega)
    · simp only [hv, ↓reduceIte, ↓reduceDIte]; exact aRet61_of_bounds hraw.1 hraw.2
  · intro buf pos n dcid_len hblen hpos hn hd
    have hblen0 : 0 ≤ aU8VecLenTyped buf := u8Len_nonneg buf
    have hcs := aval_check_span_eq (aU8VecLenTyped buf) pos n ⟨by omega, hblen⟩ hpos hn
    have hgu := aval_get_u8_eq buf pos hpos
    unfold quic_checked_quic_validate_short_hdr quic_checked_quic_validate_short_hdr_typed
    simp only [aIsU8Vec, aGuardTy, aval_in61_of_range hpos.1 hpos.2,
               aval_in61_of_range hn.1 hn.2, aval_in61_of_range hd.1 hd.2, aGuard, ↓reduceIte]
    have hlen_eq : aU8VecLen (AVal.u8vec buf) = AVal.int (aU8VecLenTyped buf) := rfl
    rw [hlen_eq, hcs]
    by_cases hp0 : pos < 0
    · simp only [aLt, hp0, aBool, aTruth, aTrue, ↓reduceIte, ↓reduceDIte]
      exact aRet61_of_bounds (by omega) (by omega)
    · by_cases hn0 : n ≤ 0
      · simp only [aLt, aLe, hp0, hn0, aBool, aTruth, aTrue, ↓reduceIte, ↓reduceDIte]
        exact aRet61_of_bounds (by omega) (by omega)
      · cases hsp : quic_checked_check_span_typed (aU8VecLenTyped buf) pos n
        · simp only [aLt, aLe, hp0, hn0, aBool, aNot, aTruth, aTrue, Bool.not_false, ↓reduceIte, ↓reduceDIte]
          exact aRet61_of_bounds (by omega) (by omega)
        · have hspr := (check_span_iff _ _ _).mp hsp
          simp only [aLt, aLe, hp0, hn0, aBool, aNot, aTruth, aTrue, Bool.not_true, Bool.false_eq_true,
                     ↓reduceIte, ↓reduceDIte]
          by_cases hd0 : dcid_len < 0
          · simp only [aLt, hd0, aBool, aTruth, aTrue, decide_true, Bool.true_or, ↓reduceIte, ↓reduceDIte]
            exact aRet61_of_bounds (by omega) (by omega)
          · by_cases hd20 : dcid_len > 20
            · simp only [aLt, aGt, hd0, hd20, aBool, aTruth, aTrue, decide_true, Bool.or_true, ↓reduceIte, ↓reduceDIte]
              exact aRet61_of_bounds (by omega) (by omega)
            · have hdo : (decide (dcid_len < 0) || decide (dcid_len > 20)) = false := by
                simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
              simp only [aLt, aGt, aAdd, hd0, hd20, hdo, aBool, aTruth, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte]
              by_cases htr : n < dcid_len + 2
              · simp only [htr, aTrue, ↓reduceIte, ↓reduceDIte]
                exact aRet61_of_bounds (by omega) (by omega)
              · simp only [htr, ↓reduceIte, ↓reduceDIte]
                rw [hgu]
                by_cases hb128 : quic_checked_get_u8_typed buf pos ≥ 128
                · simp only [aGe, hb128, aBool, aTruth, aTrue, ↓reduceIte, ↓reduceDIte]
                  exact aRet61_of_bounds (by omega) (by omega)
                · generalize quic_checked_get_u8_typed buf pos = b0 at hb128 ⊢
                  by_cases hfix : (b0.fdiv 64).fmod 2 = 1
                  · simp [hfix, hb128, aTrue, aRet61, aIn61]; omega
                  · simp [hfix, hb128, aTrue, aRet61, aIn61]

end QuicCheckedProof

-- Axiom audit for every public theorem in QuicCheckedProof (Init-only, zero sorry/custom axioms).
#print axioms QuicCheckedProof.quic_u62_valid_iff
#print axioms QuicCheckedProof.quic_u62_le_iff_val
#print axioms QuicCheckedProof.quic_u62_add_fits_iff_val
#print axioms QuicCheckedProof.quic_u62_le_2p60_iff_val
#print axioms QuicCheckedProof.quic_u62_sub_no_underflow
#print axioms QuicCheckedProof.quic_varint_size_u62_classification
#print axioms QuicCheckedProof.quic_varint_encode_scan_roundtrip
#print axioms QuicCheckedProof.quic_scan_varint_strict_rejects_nonminimal
#print axioms QuicCheckedProof.quic_scan_varint_bounds_and_aRet61
#print axioms QuicCheckedProof.quic_scan_varint_rejects_invalid_and_truncated
#print axioms QuicCheckedProof.quic_long_pkt_type_v1_v2
#print axioms QuicCheckedProof.quic_validate_short_hdr_exact
#print axioms QuicCheckedProof.quic_validate_long_hdr_rejects_form_fixed_cid
#print axioms QuicCheckedProof.quic_validate_long_hdr_rejects_unsupported_version
#print axioms QuicCheckedProof.quic_validate_long_hdr_vn_exact
#print axioms QuicCheckedProof.quic_validate_long_hdr_retry_min_tag
#print axioms QuicCheckedProof.quic_validate_long_hdr_ok_bounds
#print axioms QuicCheckedProof.quic_utf8_step_rfc3629_sound
#print axioms QuicCheckedProof.quic_utf8_rejects_overlong_and_surrogates
#print axioms QuicCheckedProof.quic_utf8_valid_iff_rfc3629
#print axioms QuicCheckedProof.quic_utf8_valid_bounds_and_ascii
#print axioms QuicCheckedProof.quic_ack_range_no_underflow
#print axioms QuicCheckedProof.quic_ack_ranges_loop_sound
#print axioms QuicCheckedProof.quic_scan_ack_frame_rejects_underflow_and_excess_ranges
#print axioms QuicCheckedProof.quic_scan_crypto_frame_rejects_u62_overflow_and_truncation
#print axioms QuicCheckedProof.quic_scan_stream_frame_rejects_u62_overflow_and_bounds
#print axioms QuicCheckedProof.quic_scan_max_streams_rejects_over_2p60
#print axioms QuicCheckedProof.quic_scan_new_cid_enforces_retire_and_cid_len
#print axioms QuicCheckedProof.quic_scan_new_token_rejects_zero_len
#print axioms QuicCheckedProof.quic_scan_close_frame_exact
#print axioms QuicCheckedProof.quic_scan_ack_frame_sound
#print axioms QuicCheckedProof.quic_scan_frame_rejects_nonminimal_type
#print axioms QuicCheckedProof.quic_scan_frame_sound
#print axioms QuicCheckedProof.quic_validate_frames_stream_sound
#print axioms QuicCheckedProof.quic_scan_frame_rejects_unknown
#print axioms QuicCheckedProof.quic_validate_frames_exact_and_fail_closed
#print axioms QuicCheckedProof.quic_encode_varint_u62_checked_roundtrip
#print axioms QuicCheckedProof.quic_encode_crypto_hdr_checked_roundtrip
#print axioms QuicCheckedProof.quic_encode_stream_hdr_checked_bounds
#print axioms QuicCheckedProof.quic_encode_ping_valid_frame
#print axioms QuicCheckedProof.quic_aval_guarded_correspondence
