/-
  Tls13CheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/tls13_checked.aln` (RFC 8446 TLS 1.3 record-layer, handshake-framing,
  context-aware structured extensions, reusable 2187-word zero-alloc scratch bitset with sparse
  dirty-word reset, and canonical Result-returning wire encoders), extracted directly into
  `Tls13CheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import Tls13CheckedExtracted

namespace Tls13CheckedProof
open AlienPrelude Tls13CheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Shared Byte-Buffer, Big-Endian & 60-Bit Bitset Helpers -/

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

private theorem i64Len_make (n v : Int) (hn : 0 ≤ n) :
    aI64VecLenTyped (aI64VecMakeTyped n v) = n := by
  unfold aI64VecLenTyped aI64VecMakeTyped
  simp only [show ¬ (n < 0) by omega, ↓reduceIte, List.length_replicate, Int.ofNat_eq_natCast]; omega

private theorem i64Len_set (xs : List Int) (i v : Int) :
    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by
  unfold aI64VecLenTyped aI64VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem i64Ref_make (n v i : Int) (hn : 0 ≤ n) (hi0 : 0 ≤ i) (hi1 : i < n) :
    aI64VecRefTyped (aI64VecMakeTyped n v) i = v := by
  unfold aI64VecRefTyped aI64VecMakeTyped
  simp only [show ¬ (n < 0) by omega, show ¬ (i < 0) by omega, ↓reduceIte]
  have hlt : i.toNat < n.toNat := by omega
  simp [hlt]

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

private theorem check_lit_span_iff (n pos len : Int) :
    codec_emit_check_lit_span_typed n pos len = true ↔
      0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ len ∧ len ≤ n - pos := by
  unfold codec_emit_check_lit_span_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  constructor <;> intro h <;> omega

private theorem get_u8_eq (xs : List Int) (i : Int) (h0 : 0 ≤ i) (h1 : i < aU8VecLenTyped xs) :
    tls13_checked_get_u8_typed xs i = aU8VecRefTyped xs i := by
  unfold tls13_checked_get_u8_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem get_u8_bounds (xs : List Int) (i : Int) :
    0 ≤ tls13_checked_get_u8_typed xs i ∧ tls13_checked_get_u8_typed xs i ≤ 255 := by
  unfold tls13_checked_get_u8_typed; split
  · exact u8Ref_bounds xs i
  · omega

private theorem get_u16be_eq (buf : List Int) (p : Int) (h0 : 0 ≤ p) (h1 : p + 2 ≤ aU8VecLenTyped buf) :
    tls13_checked_get_u16be_typed buf p = aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) := by
  unfold tls13_checked_get_u16be_typed
  have hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped buf) p 2 = true :=
    (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg buf, h0, by omega, by omega, by omega⟩
  simp only [hsp, ↓reduceDIte]
  rw [get_u8_eq buf p h0 (by omega), get_u8_eq buf (p + 1) (by omega) (by omega)]

private theorem get_u16be_bounds (xs : List Int) (pos : Int) :
    0 ≤ tls13_checked_get_u16be_typed xs pos ∧ tls13_checked_get_u16be_typed xs pos ≤ 65535 := by
  unfold tls13_checked_get_u16be_typed; split
  · have h0 := get_u8_bounds xs pos; have h1 := get_u8_bounds xs (pos + 1); omega
  · omega

private theorem get_u24be_eq (buf : List Int) (p : Int) (h0 : 0 ≤ p) (h1 : p + 3 ≤ aU8VecLenTyped buf) :
    tls13_checked_get_u24be_typed buf p =
      aU8VecRefTyped buf p * 65536 + aU8VecRefTyped buf (p + 1) * 256 + aU8VecRefTyped buf (p + 2) := by
  unfold tls13_checked_get_u24be_typed
  have hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped buf) p 3 = true :=
    (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg buf, h0, by omega, by omega, by omega⟩
  simp only [hsp, ↓reduceDIte]
  rw [get_u8_eq buf p h0 (by omega), get_u8_eq buf (p + 1) (by omega) (by omega),
      get_u8_eq buf (p + 2) (by omega) (by omega)]

private theorem get_u24be_bounds (xs : List Int) (pos : Int) :
    0 ≤ tls13_checked_get_u24be_typed xs pos ∧ tls13_checked_get_u24be_typed xs pos ≤ 16777215 := by
  unfold tls13_checked_get_u24be_typed; split
  · have h0 := get_u8_bounds xs pos; have h1 := get_u8_bounds xs (pos + 1)
    have h2 := get_u8_bounds xs (pos + 2); omega
  · omega

private theorem get_u32be_eq (buf : List Int) (p : Int) (h0 : 0 ≤ p) (h1 : p + 4 ≤ aU8VecLenTyped buf) :
    tls13_checked_get_u32be_typed buf p =
      aU8VecRefTyped buf p * 16777216 + aU8VecRefTyped buf (p + 1) * 65536 +
      aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3) := by
  unfold tls13_checked_get_u32be_typed
  have hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped buf) p 4 = true :=
    (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg buf, h0, by omega, by omega, by omega⟩
  simp only [hsp, ↓reduceDIte]
  rw [get_u8_eq buf p h0 (by omega), get_u8_eq buf (p + 1) (by omega) (by omega),
      get_u8_eq buf (p + 2) (by omega) (by omega), get_u8_eq buf (p + 3) (by omega) (by omega)]

private theorem put_u8_eq (xs : List Int) (wp b : Int) (h0 : 0 ≤ wp)
    (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    tls13_checked_put_u8_typed xs wp b = aU8VecSetTyped xs wp b := by
  unfold tls13_checked_put_u8_typed
  simp only [show ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped xs))) && (decide (b ≥ 0))) &&
                   (decide (b ≤ 255))) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
             ↓reduceDIte]

private theorem put_u16be_props (xs : List Int) (wp v : Int)
    (hv0 : 0 ≤ v) (hv1 : v ≤ 65535) (hwp0 : 0 ≤ wp) (hfit : wp + 2 ≤ aU8VecLenTyped xs) :
    let w := tls13_checked_put_u16be_typed xs wp v
    aU8VecLenTyped w = aU8VecLenTyped xs ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + 2 ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped xs j) ∧
    tls13_checked_get_u16be_typed w wp = v := by
  dsimp only
  have hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped xs) wp 2 = true :=
    (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg xs, hwp0, by omega, by omega, by omega⟩
  have hw : tls13_checked_put_u16be_typed xs wp v =
      aU8VecSetTyped (aU8VecSetTyped xs wp (v / 256)) (wp + 1) (v % 256) := by
    unfold tls13_checked_put_u16be_typed
    simp only [hv0, hv1, hsp, ↓reduceDIte, fdiv_pos_eq v 256 (by omega), fmod_pos_eq v 256 (by omega)]
    rw [put_u8_eq xs wp (v / 256) hwp0 (by omega) (by omega) (by omega),
        put_u8_eq _ (wp + 1) (v % 256) (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
  rw [hw]
  have hlen : aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped xs wp (v / 256)) (wp + 1) (v % 256)) = aU8VecLenTyped xs := by
    rw [u8Len_set, u8Len_set]
  refine ⟨hlen, fun j hj ho => ?_, ?_⟩
  · rw [u8Ref_set_ne _ _ _ _ (by omega) hj (by omega), u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)]
  · unfold tls13_checked_get_u16be_typed
    simp only [hlen, hsp, ↓reduceDIte]
    rw [get_u8_eq _ wp hwp0 (by omega), get_u8_eq _ (wp + 1) (by omega) (by omega),
        u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp0 (by omega),
        u8Ref_set_same xs wp (v / 256) hwp0 (by omega) (by omega) (by omega),
        u8Ref_set_same _ (wp + 1) (v % 256) (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
    omega

private theorem put_u24be_props (xs : List Int) (wp v : Int)
    (hv0 : 0 ≤ v) (hv1 : v ≤ 16777215) (hwp0 : 0 ≤ wp) (hfit : wp + 3 ≤ aU8VecLenTyped xs) :
    let w := tls13_checked_put_u24be_typed xs wp v
    aU8VecLenTyped w = aU8VecLenTyped xs ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + 3 ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped xs j) ∧
    tls13_checked_get_u24be_typed w wp = v := by
  dsimp only
  have hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped xs) wp 3 = true :=
    (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg xs, hwp0, by omega, by omega, by omega⟩
  let b0 := v / 65536
  let b1 := (v / 256) % 256
  let b2 := v % 256
  have hw : tls13_checked_put_u24be_typed xs wp v =
      aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped xs wp b0) (wp + 1) b1) (wp + 2) b2 := by
    unfold tls13_checked_put_u24be_typed
    simp only [hv0, hv1, hsp, ↓reduceDIte,
               fdiv_pos_eq v 65536 (by omega), fdiv_pos_eq v 256 (by omega), fmod_pos_eq _ 256 (by omega)]
    change tls13_checked_put_u8_typed (tls13_checked_put_u8_typed (tls13_checked_put_u8_typed xs wp b0) (wp + 1) b1) (wp + 2) b2 = _
    rw [put_u8_eq xs wp b0 hwp0 (by omega) (by omega) (by omega),
        put_u8_eq _ (wp + 1) b1 (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega),
        put_u8_eq _ (wp + 2) b2 (by omega) (by rw [u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
  rw [hw]
  have hlen : aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped xs wp b0) (wp + 1) b1) (wp + 2) b2) = aU8VecLenTyped xs := by
    rw [u8Len_set, u8Len_set, u8Len_set]
  refine ⟨hlen, fun j hj ho => ?_, ?_⟩
  · rw [u8Ref_set_ne _ _ _ _ (by omega) hj (by omega), u8Ref_set_ne _ _ _ _ (by omega) hj (by omega),
        u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)]
  · unfold tls13_checked_get_u24be_typed
    simp only [hlen, hsp, ↓reduceDIte]
    rw [get_u8_eq _ wp hwp0 (by omega), get_u8_eq _ (wp + 1) (by omega) (by omega),
        get_u8_eq _ (wp + 2) (by omega) (by omega)]
    rw [u8Ref_set_ne _ (wp + 2) wp _ (by omega) hwp0 (by omega),
        u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp0 (by omega),
        u8Ref_set_same xs wp b0 hwp0 (by omega) (by omega) (by omega)]
    rw [u8Ref_set_ne _ (wp + 2) (wp + 1) _ (by omega) (by omega) (by omega),
        u8Ref_set_same _ (wp + 1) b1 (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
    rw [u8Ref_set_same _ (wp + 2) b2 (by omega) (by rw [u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
    dsimp only [b0, b1, b2]; omega

/-! ## Section 2: RFC 8446 Predicates & 2187-Word Zero-Alloc Scratch Bitset -/

theorem tls13_record_type_valid_exact (ctype : Int) :
    tls13_checked_tls13_record_type_valid_p_typed ctype = true ↔
      ctype = 20 ∨ ctype = 21 ∨ ctype = 22 ∨ ctype = 23 := by
  unfold tls13_checked_tls13_record_type_valid_p_typed
  simp only [Bool.or_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega

theorem tls13_hs_type_valid_exact (mtype : Int) :
    tls13_checked_tls13_hs_type_valid_p_typed mtype = true ↔
      mtype = 1 ∨ mtype = 2 ∨ mtype = 4 ∨ mtype = 8 ∨
      mtype = 11 ∨ mtype = 15 ∨ mtype = 20 ∨ mtype = 24 := by
  unfold tls13_checked_tls13_hs_type_valid_p_typed
  simp only [Bool.or_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega

theorem tls13_hostname_byte_exact (b : Int) :
    tls13_checked_tls13_hostname_byte_p_typed b = true ↔ 33 ≤ b ∧ b ≤ 126 := by
  unfold tls13_checked_tls13_hostname_byte_p_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq]

/-- Independent RFC 8446 Section 4.1.3 SHA-256("HelloRetryRequest") 32-byte random specification. -/
def Tls13IsHrrRandom (buf : List Int) (rpos : Int) : Prop :=
  0 ≤ rpos ∧ rpos + 32 ≤ aU8VecLenTyped buf ∧
  tls13_checked_get_u32be_typed buf rpos = 3475090804 ∧
  tls13_checked_get_u32be_typed buf (rpos + 4) = 3852099857 ∧
  tls13_checked_get_u32be_typed buf (rpos + 8) = 3189607426 ∧
  tls13_checked_get_u32be_typed buf (rpos + 12) = 509982865 ∧
  tls13_checked_get_u32be_typed buf (rpos + 16) = 3265401110 ∧
  tls13_checked_get_u32be_typed buf (rpos + 20) = 2059111518 ∧
  tls13_checked_get_u32be_typed buf (rpos + 24) = 127797730 ∧
  tls13_checked_get_u32be_typed buf (rpos + 28) = 3366466460

theorem tls13_hrr_random_iff (buf : List Int) (rpos : Int) :
    tls13_checked_tls13_hrr_random_p_typed buf rpos = true ↔ Tls13IsHrrRandom buf rpos := by
  unfold tls13_checked_tls13_hrr_random_p_typed Tls13IsHrrRandom
  have hln := u8Len_nonneg buf
  by_cases hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped buf) rpos 32 = true
  · have hsp' := (check_lit_span_iff _ _ _).1 hsp
    simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    constructor
    · intro h
      repeat (split at h <;> (try cases h))
      simp only [decide_eq_true_eq] at h
      exact ⟨by omega, by omega, by assumption, by assumption, by assumption, by assumption,
             by assumption, by assumption, by assumption, h⟩
    · rintro ⟨_, _, h0, h1, h2, h3, h4, h5, h6, h7⟩
      simp only [h0, h1, h2, h3, h4, h5, h6, h7, ↓reduceDIte, decide_true]
  · have hsp_f : (!codec_emit_check_lit_span_typed (aU8VecLenTyped buf) rpos 32) = true := by
      cases h : codec_emit_check_lit_span_typed (aU8VecLenTyped buf) rpos 32
      · rfl
      · exact False.elim (hsp h)
    simp only [hsp_f, ↓reduceDIte]
    constructor
    · intro h; cases h
    · rintro ⟨h0, h1, _⟩
      exact False.elim (hsp ((check_lit_span_iff _ _ _).2 ⟨hln, h0, by omega, by omega, by omega⟩))

private theorem fxWrap_u60 {x : Int} (h0 : 0 ≤ x) (h1 : x < 1152921504606846976) : aFxWrap x = x := by
  unfold aFxWrap aFxHalf aFxModVal
  have hm : Int.emod x 2305843009213693952 = x := Int.emod_eq_of_lt h0 (by omega)
  dsimp only; rw [hm]; simp only [show ¬ (x ≥ 1152921504606846976) by omega, ↓reduceIte]

private theorem fxShl1_u60 (b : Int) (hb0 : 0 ≤ b) (hb1 : b < 60) :
    aFxShlInt 1 b = Int.ofNat (1 <<< b.toNat) ∧ (1 <<< b.toNat) < 2 ^ 60 := by
  have hpow : 1 <<< b.toNat = 2 ^ b.toNat := by simp [Nat.shiftLeft_eq]
  have hlt : 2 ^ b.toNat < 2 ^ 60 := Nat.pow_lt_pow_right (by omega) (by omega)
  have hwb : aFxWrap b = b := fxWrap_u60 hb0 (by omega)
  have hbm : Int.emod b 64 = b := Int.emod_eq_of_lt hb0 (by omega)
  have h1m : Int.emod 1 aFxModVal = 1 := Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  have hcast : Int.ofNat (1 <<< b.toNat) = ((1 <<< b.toNat : Nat) : Int) := Int.ofNat_eq_natCast _
  have h260 : (2 ^ 60 : Nat) = 1152921504606846976 := by decide
  have hval : aFxWrap (Int.ofNat (1 <<< b.toNat)) = Int.ofNat (1 <<< b.toNat) := by
    apply fxWrap_u60 (by rw [hcast]; exact Int.natCast_nonneg _)
    rw [hcast, hpow]; omega
  refine ⟨?_, by rw [hpow]; exact hlt⟩
  unfold aFxShlInt; rw [hwb, hbm, h1m]; simpa only [Int.toNat_one] using hval

private theorem nat_and_pow2_eq_zero_iff (n k : Nat) :
    (n &&& (1 <<< k) = 0) ↔ n.testBit k = false := by
  constructor
  · intro h
    have ht := congrArg (fun x => x.testBit k) h
    simp only [Nat.testBit_and, Nat.shiftLeft_eq, Nat.one_mul, Nat.testBit_two_pow_self,
               Bool.and_true, Nat.zero_testBit] at ht
    exact ht
  · intro h
    apply Nat.eq_of_testBit_eq; intro j
    simp only [Nat.testBit_and, Nat.shiftLeft_eq, Nat.one_mul, Nat.testBit_two_pow, Nat.zero_testBit]
    by_cases hkj : k = j
    · subst hkj; simp [h]
    · simp [hkj]

private theorem bit60_has_iff_testBit (w b : Int)
    (hw0 : 0 ≤ w) (hw1 : w < 1152921504606846976) (hb0 : 0 ≤ b) (hb1 : b < 60) :
    tls13_checked_bit60_has_p_typed w b = w.toNat.testBit b.toNat := by
  have ⟨hsh, hsh_lt⟩ := fxShl1_u60 b hb0 hb1
  have h260 : (2 ^ 60 : Nat) = 1152921504606846976 := by decide
  have hwm : Int.emod w aFxModVal = w := Int.emod_eq_of_lt hw0 (by unfold aFxModVal; omega)
  have hsc : Int.ofNat (1 <<< b.toNat) = ((1 <<< b.toNat : Nat) : Int) := Int.ofNat_eq_natCast _
  have hsm : Int.emod (Int.ofNat (1 <<< b.toNat)) aFxModVal = Int.ofNat (1 <<< b.toNat) :=
    Int.emod_eq_of_lt (by rw [hsc]; exact Int.natCast_nonneg _) (by unfold aFxModVal; rw [hsc]; omega)
  have hand_lt : w.toNat &&& (1 <<< b.toNat) < 2 ^ 60 := Nat.and_lt_two_pow _ hsh_lt
  have hac : Int.ofNat (w.toNat &&& (1 <<< b.toNat)) = ((w.toNat &&& (1 <<< b.toNat) : Nat) : Int) := Int.ofNat_eq_natCast _
  have hand_eq : aFxAndInt w (aFxShlInt 1 b) = Int.ofNat (w.toNat &&& (1 <<< b.toNat)) := by
    unfold aFxAndInt; rw [hsh, hwm, hsm]
    change aFxWrap (Int.ofNat (w.toNat &&& (1 <<< b.toNat))) = _
    exact fxWrap_u60 (by rw [hac]; exact Int.natCast_nonneg _) (by rw [hac]; omega)
  unfold tls13_checked_bit60_has_p_typed; rw [hand_eq]
  have hiff := nat_and_pow2_eq_zero_iff w.toNat b.toNat
  cases ht : w.toNat.testBit b.toNat
  · have hz : w.toNat &&& (1 <<< b.toNat) = 0 := hiff.2 ht
    rw [hz]; rfl
  · have hnz : w.toNat &&& (1 <<< b.toNat) ≠ 0 := fun h => by rw [hiff.1 h] at ht; cases ht
    have hnzI : ¬ (Int.ofNat (w.toNat &&& (1 <<< b.toNat)) = 0) := by rw [hac]; omega
    simp [hnzI, hnz]

private theorem bit60_set_props (w b : Int)
    (hw0 : 0 ≤ w) (hw1 : w < 1152921504606846976) (hb0 : 0 ≤ b) (hb1 : b < 60) :
    let nw := tls13_checked_bit60_set_typed w b
    0 ≤ nw ∧ nw < 1152921504606846976 ∧
    (∀ k : Nat, nw.toNat.testBit k = (w.toNat.testBit k || decide (k = b.toNat))) := by
  have ⟨hsh, hsh_lt⟩ := fxShl1_u60 b hb0 hb1
  have h260 : (2 ^ 60 : Nat) = 1152921504606846976 := by decide
  have hwm : Int.emod w aFxModVal = w := Int.emod_eq_of_lt hw0 (by unfold aFxModVal; omega)
  have hsc : Int.ofNat (1 <<< b.toNat) = ((1 <<< b.toNat : Nat) : Int) := Int.ofNat_eq_natCast _
  have hsm : Int.emod (Int.ofNat (1 <<< b.toNat)) aFxModVal = Int.ofNat (1 <<< b.toNat) :=
    Int.emod_eq_of_lt (by rw [hsc]; exact Int.natCast_nonneg _) (by unfold aFxModVal; rw [hsc]; omega)
  have hw_lt : w.toNat < 2 ^ 60 := by omega
  have hor_lt : w.toNat ||| (1 <<< b.toNat) < 2 ^ 60 := Nat.or_lt_two_pow hw_lt hsh_lt
  have hoc : Int.ofNat (w.toNat ||| (1 <<< b.toNat)) = ((w.toNat ||| (1 <<< b.toNat) : Nat) : Int) := Int.ofNat_eq_natCast _
  have hor_eq : tls13_checked_bit60_set_typed w b = Int.ofNat (w.toNat ||| (1 <<< b.toNat)) := by
    unfold tls13_checked_bit60_set_typed aFxOrInt; rw [hsh, hwm, hsm]
    change aFxWrap (Int.ofNat (w.toNat ||| (1 <<< b.toNat))) = _
    exact fxWrap_u60 (by rw [hoc]; exact Int.natCast_nonneg _) (by rw [hoc]; omega)
  dsimp only; rw [hor_eq]
  refine ⟨by rw [hoc]; exact Int.natCast_nonneg _, by rw [hoc]; omega, fun k => ?_⟩
  change (w.toNat ||| (1 <<< b.toNat)).testBit k = _
  rw [Nat.testBit_or, Nat.shiftLeft_eq, Nat.one_mul, Nat.testBit_two_pow]
  by_cases hk : k = b.toNat <;> simp [hk, eq_comm]

/-- Reusable scratch invariant: `len st ≥ 2187` and all 2186 bitset words `st[1..2186]` are zero. -/
def ScratchZero (st : List Int) : Prop :=
  2187 ≤ aI64VecLenTyped st ∧
  ∀ i, 1 ≤ i → i < 2187 → aI64VecRefTyped st i = 0

/-- 60-bit non-negative word invariant for a 1093-word bitset slice `[base .. base + 1093)`. -/
def SliceWordsU60 (st : List Int) (base : Int) : Prop :=
  2187 ≤ aI64VecLenTyped st ∧ 1 ≤ base ∧ base + 1093 ≤ 2187 ∧
  ∀ i, base ≤ i → i < base + 1093 → 0 ≤ aI64VecRefTyped st i ∧ aI64VecRefTyped st i < 1152921504606846976

private theorem scratchZero_to_sliceU60 {st : List Int} {base : Int}
    (hz : ScratchZero st) (hb1 : 1 ≤ base) (hb2 : base + 1093 ≤ 2187) :
    SliceWordsU60 st base :=
  ⟨hz.1, hb1, hb2, fun i hi0 hi1 => by rw [hz.2 i (by omega) (by omega)]; omega⟩

private theorem st_set_rc_props (st : List Int) (rc : Int) :
    let w := tls13_checked_st_set_rc_typed st rc
    aI64VecLenTyped w = aI64VecLenTyped st ∧
    (1 ≤ aI64VecLenTyped st → tls13_checked_tls13_seen_rc_typed w = rc) ∧
    (aI64VecLenTyped st < 1 → tls13_checked_tls13_seen_rc_typed w = -1) ∧
    (∀ j, 1 ≤ j → aI64VecRefTyped w j = aI64VecRefTyped st j) := by
  dsimp only
  unfold tls13_checked_st_set_rc_typed tls13_checked_tls13_seen_rc_typed
  by_cases h1 : aI64VecLenTyped st ≥ 1
  · simp only [h1, ↓reduceDIte, i64Len_set]
    refine ⟨trivial, fun _ => i64Ref_set_same st 0 rc (by omega) (by omega), fun h => by omega,
            fun j hj => i64Ref_set_ne st 0 j rc (by omega) (by omega) (by omega)⟩
  · simp only [h1, ↓reduceDIte]
    exact ⟨trivial, (fun h => by cases h), (fun _ => trivial), (fun _ _ => trivial)⟩

private theorem st_set_rc_preserves_zero {st : List Int} (hz : ScratchZero st) (rc : Int) :
    ScratchZero (tls13_checked_st_set_rc_typed st rc) ∧
    tls13_checked_tls13_seen_rc_typed (tls13_checked_st_set_rc_typed st rc) = rc := by
  have hp := st_set_rc_props st rc
  refine ⟨⟨by rw [hp.1]; exact hz.1, fun i hi0 hi1 => by rw [hp.2.2.2 i hi0]; exact hz.2 i hi0 hi1⟩,
          hp.2.1 (by have := hz.1; omega)⟩

private theorem st_set_rc_neg1_small (st : List Int) (hsm : aI64VecLenTyped st < 2187) :
    tls13_checked_tls13_seen_rc_typed (tls13_checked_st_set_rc_typed st (-1)) = -1 := by
  have hp := st_set_rc_props st (-1)
  by_cases h1 : 1 ≤ aI64VecLenTyped st
  · exact hp.2.1 h1
  · exact hp.2.2.1 (by omega)

private theorem bitset_has_eval (st : List Int) (base key : Int)
    (hinv : SliceWordsU60 st base) (hk0 : 0 ≤ key) (hk1 : key ≤ 65535) :
    tls13_checked_bitset_has_p_typed st base key =
      (aI64VecRefTyped st (base + key / 60)).toNat.testBit (key % 60).toNat := by
  unfold tls13_checked_bitset_has_p_typed
  have ⟨hl, hb1, hb2, hw⟩ := hinv
  simp only [show ¬ (key < 0) by omega, show ¬ (key > 65535) by omega,
             show ¬ (base < 1) by omega, show ¬ (aI64VecLenTyped st < 2187) by omega,
             ↓reduceDIte, fdiv_pos_eq key 60 (by omega), fmod_pos_eq key 60 (by omega)]
  simp only [show ¬ ((decide (base + key / 60 < base)) || (decide (base + key / 60 ≥ aI64VecLenTyped st))) = true by
               simp only [Bool.or_eq_true, decide_eq_true_eq]; omega,
             show ¬ ((decide (key % 60 < 0)) || (decide (key % 60 ≥ 60))) = true by
               simp only [Bool.or_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  have hwb := hw (base + key / 60) (by omega) (by omega)
  exact bit60_has_iff_testBit _ _ hwb.1 hwb.2 (by omega) (by omega)

private theorem bitset_set_props (st : List Int) (base key : Int)
    (hinv : SliceWordsU60 st base) (hk : 0 ≤ key ∧ key ≤ 65535) :
    let s1 := tls13_checked_bitset_set_typed st base key
    SliceWordsU60 s1 base ∧ aI64VecLenTyped s1 = aI64VecLenTyped st ∧
    tls13_checked_bitset_has_p_typed s1 base key = true ∧
    (∀ k2, 0 ≤ k2 → k2 ≤ 65535 → k2 ≠ key →
      tls13_checked_bitset_has_p_typed s1 base k2 = tls13_checked_bitset_has_p_typed st base k2) ∧
    (∀ j, 0 ≤ j → j ≠ base + key / 60 → aI64VecRefTyped s1 j = aI64VecRefTyped st j) := by
  dsimp only
  have ⟨hl, hb1, hb2, hw⟩ := hinv
  have hw0 : base ≤ base + key / 60 := by omega
  have hw1 : base + key / 60 < base + 1093 := by omega
  have hold := hw (base + key / 60) hw0 hw1
  have hbit := bit60_set_props (aI64VecRefTyped st (base + key / 60)) (key % 60) hold.1 hold.2 (by omega) (by omega)
  let nw := tls13_checked_bit60_set_typed (aI64VecRefTyped st (base + key / 60)) (key % 60)
  have hs1 : tls13_checked_bitset_set_typed st base key = aI64VecSetTyped st (base + key / 60) nw := by
    unfold tls13_checked_bitset_set_typed
    have h1 : ((((decide (key ≥ 0)) && (decide (key ≤ 65535))) && (decide (base ≥ 1))) &&
               (decide (aI64VecLenTyped st ≥ 2187))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have h2 : ((decide (base + key / 60 ≥ base)) && (decide (base + key / 60 < aI64VecLenTyped st))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have h3 : ((decide (nw ≥ 0)) && (decide (nw ≤ 1152921504606846975))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; dsimp only [nw]; omega
    simp only [h1, ↓reduceDIte, fdiv_pos_eq key 60 (by omega), fmod_pos_eq key 60 (by omega), h2]
    dsimp only [nw] at h3 ⊢
    simp only [h3, ↓reduceDIte]
  rw [hs1]
  have hlen1 : aI64VecLenTyped (aI64VecSetTyped st (base + key / 60) nw) = aI64VecLenTyped st :=
    i64Len_set st _ nw
  have hinv1 : SliceWordsU60 (aI64VecSetTyped st (base + key / 60) nw) base := by
    refine ⟨by rw [hlen1]; exact hl, hb1, hb2, fun i hi0 hi1 => ?_⟩
    by_cases hwi : i = base + key / 60
    · rw [hwi, i64Ref_set_same st (base + key / 60) nw (by omega) (by omega)]; exact ⟨hbit.1, hbit.2.1⟩
    · rw [i64Ref_set_ne st (base + key / 60) i nw (by omega) (by omega) hwi]; exact hw i hi0 hi1
  refine ⟨hinv1, hlen1, ?_, fun k2 hk20 hk21 hne => ?_, fun j hj0 hne => ?_⟩
  · rw [bitset_has_eval _ base key hinv1 hk.1 hk.2, i64Ref_set_same st _ nw (by omega) (by omega)]
    rw [hbit.2.2 (key % 60).toNat]; simp
  · rw [bitset_has_eval _ base k2 hinv1 hk20 hk21, bitset_has_eval st base k2 hinv hk20 hk21]
    by_cases hwd : base + k2 / 60 = base + key / 60
    · rw [hwd, i64Ref_set_same st _ nw (by omega) (by omega)]
      have hbmod : (k2 % 60).toNat ≠ (key % 60).toNat := by omega
      rw [hbit.2.2 (k2 % 60).toNat]; simp [hbmod]
    · rw [i64Ref_set_ne st _ _ nw (by omega) (by omega) hwd]
  · exact i64Ref_set_ne st _ j nw (by omega) hj0 hne

private theorem bitset_reset_word_props (st : List Int) (base key : Int)
    (hlen : 2187 ≤ aI64VecLenTyped st) (hb1 : 1 ≤ base) (hb2 : base + 1093 ≤ 2187)
    (hk : 0 ≤ key ∧ key ≤ 65535) :
    let s1 := tls13_checked_bitset_reset_word_typed st base key
    aI64VecLenTyped s1 = aI64VecLenTyped st ∧
    aI64VecRefTyped s1 (base + key / 60) = 0 ∧
    (∀ j, 0 ≤ j → j ≠ base + key / 60 → aI64VecRefTyped s1 j = aI64VecRefTyped st j) := by
  dsimp only
  have hs1 : tls13_checked_bitset_reset_word_typed st base key =
      aI64VecSetTyped st (base + key / 60) 0 := by
    unfold tls13_checked_bitset_reset_word_typed
    have h1 : ((((decide (key ≥ 0)) && (decide (key ≤ 65535))) && (decide (base ≥ 1))) &&
               (decide (aI64VecLenTyped st ≥ 2187))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have h2 : ((decide (base + key / 60 ≥ base)) && (decide (base + key / 60 < aI64VecLenTyped st))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [h1, ↓reduceDIte, fdiv_pos_eq key 60 (by omega), h2]
  rw [hs1]
  exact ⟨i64Len_set st _ 0, i64Ref_set_same st _ 0 (by omega) (by omega),
         fun j hj0 hne => i64Ref_set_ne st _ j 0 (by omega) hj0 hne⟩

theorem tls13_seen_make_empty :
    ScratchZero tls13_checked_tls13_seen_make_typed ∧
    aI64VecLenTyped tls13_checked_tls13_seen_make_typed = 2187 ∧
    (∀ e, 0 ≤ e → e ≤ 65535 → tls13_checked_tls13_seen_has_p_typed tls13_checked_tls13_seen_make_typed e = false) := by
  have hlen : aI64VecLenTyped tls13_checked_tls13_seen_make_typed = 2187 :=
    i64Len_make 2187 0 (by omega)
  have href : ∀ i, 0 ≤ i → i < 2187 → aI64VecRefTyped tls13_checked_tls13_seen_make_typed i = 0 :=
    fun i h0 h1 => i64Ref_make 2187 0 i (by omega) h0 h1
  have hz : ScratchZero tls13_checked_tls13_seen_make_typed :=
    ⟨by omega, fun i h0 h1 => href i (by omega) h1⟩
  refine ⟨hz, hlen, fun e he0 he1 => ?_⟩
  unfold tls13_checked_tls13_seen_has_p_typed
  rw [bitset_has_eval _ 1 e (scratchZero_to_sliceU60 hz (by omega) (by omega)) he0 he1]
  rw [href (1 + e / 60) (by omega) (by omega)]; simp

private theorem seen_clear_loop_props (m : Nat) :
    ∀ (s : List Int) (i : Int), 0 ≤ i → i + (m : Int) ≤ aI64VecLenTyped s →
      let w := tls13_checked_seen_clear_loop_typed s i (m : Int) (by omega)
      aI64VecLenTyped w = aI64VecLenTyped s ∧
      (∀ j, 0 ≤ j → j < i → aI64VecRefTyped w j = aI64VecRefTyped s j) ∧
      (∀ j, i ≤ j → j < i + (m : Int) → aI64VecRefTyped w j = 0) := by
  induction m with
  | zero =>
    intro s i hi0 hfit; rw [tls13_checked_seen_clear_loop_typed]; simp; omega
  | succ m ih =>
    intro s i hi0 hfit
    rw [tls13_checked_seen_clear_loop_typed]
    have hc : ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped s))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, hc, ↓reduceDIte,
               show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
    have hrec := ih (aI64VecSetTyped s i 0) (i + 1) (by omega) (by rw [i64Len_set]; omega)
    refine ⟨by rw [hrec.1, i64Len_set], fun j hj0 hj1 => ?_, fun j hj0 hj1 => ?_⟩
    · rw [hrec.2.1 j hj0 (by omega), i64Ref_set_ne s i j 0 hi0 hj0 (by omega)]
    · by_cases heq : j = i
      · subst heq; rw [hrec.2.1 j hi0 (by omega), i64Ref_set_same s j 0 hi0 (by omega)]
      · exact hrec.2.2 j (by omega) (by omega)

theorem tls13_seen_clear_empty (st : List Int) (hlen : 2187 ≤ aI64VecLenTyped st) :
    let c := tls13_checked_tls13_seen_clear_typed st
    ScratchZero c ∧ aI64VecLenTyped c = aI64VecLenTyped st ∧
    (∀ e, 0 ≤ e → e ≤ 65535 → tls13_checked_tls13_seen_has_p_typed c e = false) := by
  dsimp only
  have hc : tls13_checked_tls13_seen_clear_typed st =
      tls13_checked_seen_clear_loop_typed st 0 (2187 : Nat) (by omega) := by
    unfold tls13_checked_tls13_seen_clear_typed
    simp only [show aI64VecLenTyped st ≥ 2187 by omega, ↓reduceDIte]; rfl
  rw [hc]
  have hp := seen_clear_loop_props 2187 st 0 (by omega) (by omega)
  have hz : ScratchZero (tls13_checked_seen_clear_loop_typed st 0 (2187 : Nat) (by omega)) :=
    ⟨by rw [hp.1]; exact hlen, fun i h0 h1 => hp.2.2 i (by omega) (by omega)⟩
  refine ⟨hz, hp.1, fun e he0 he1 => ?_⟩
  unfold tls13_checked_tls13_seen_has_p_typed
  rw [bitset_has_eval _ 1 e (scratchZero_to_sliceU60 hz (by omega) (by omega)) he0 he1]
  rw [hp.2.2 (1 + e / 60) (by omega) (by omega)]; simp

theorem tls13_seen_set_has_exact (st : List Int) (e1 : Int)
    (hinv : SliceWordsU60 st 1) (he1 : 0 ≤ e1 ∧ e1 ≤ 65535) :
    let s1 := tls13_checked_tls13_seen_set_typed st e1
    SliceWordsU60 s1 1 ∧ aI64VecLenTyped s1 = aI64VecLenTyped st ∧
    tls13_checked_tls13_seen_has_p_typed s1 e1 = true ∧
    (∀ e2, 0 ≤ e2 → e2 ≤ 65535 → e2 ≠ e1 →
      tls13_checked_tls13_seen_has_p_typed s1 e2 = tls13_checked_tls13_seen_has_p_typed st e2) ∧
    (∀ bad, (bad < 0 ∨ bad > 65535) → tls13_checked_tls13_seen_has_p_typed s1 bad = true) ∧
    (∀ small e, aI64VecLenTyped small < 2187 → tls13_checked_tls13_seen_has_p_typed small e = true) := by
  dsimp only
  unfold tls13_checked_tls13_seen_set_typed tls13_checked_tls13_seen_has_p_typed
  have hp := bitset_set_props st 1 e1 hinv he1
  refine ⟨hp.1, hp.2.1, hp.2.2.1, hp.2.2.2.1, fun bad hbad => ?_, fun small e hsm => ?_⟩
  · unfold tls13_checked_bitset_has_p_typed
    rcases hbad with hb | hb
    · simp only [hb, ↓reduceDIte]
    · simp only [show ¬ (bad < 0) by omega, hb, ↓reduceDIte]
  · unfold tls13_checked_bitset_has_p_typed
    by_cases h1 : e < 0
    · simp only [h1, ↓reduceDIte]
    · by_cases h2 : e > 65535
      · simp only [h1, h2, ↓reduceDIte]
      · simp only [h1, h2, show ¬ ((1 : Int) < 1) by omega, hsm, ↓reduceDIte]

theorem tls13_bitset_groups_exact (st : List Int) (g1 : Int)
    (hinv : SliceWordsU60 st 1094) (hg1 : 0 ≤ g1 ∧ g1 ≤ 65535) :
    let s1 := tls13_checked_bitset_set_typed st 1094 g1
    SliceWordsU60 s1 1094 ∧ aI64VecLenTyped s1 = aI64VecLenTyped st ∧
    tls13_checked_bitset_has_p_typed s1 1094 g1 = true ∧
    (∀ g2, 0 ≤ g2 → g2 ≤ 65535 → g2 ≠ g1 →
      tls13_checked_bitset_has_p_typed s1 1094 g2 = tls13_checked_bitset_has_p_typed st 1094 g2) ∧
    (∀ j, 1 ≤ j → j < 1094 → aI64VecRefTyped s1 j = aI64VecRefTyped st j) := by
  dsimp only
  have hp := bitset_set_props st 1094 g1 hinv hg1
  exact ⟨hp.1, hp.2.1, hp.2.2.1, hp.2.2.2.1, fun j hj0 hj1 => hp.2.2.2.2 j (by omega) (by omega)⟩

/-! ## Section 3: Independent RFC 8446 Section 5.1 / 5.2 Record & Stream Specification -/

/-- Independent RFC 8446 Section 5.1 / 5.2 single-record wire specification.
    Plaintext handshake records (`22`) accept legacy versions `0x0301..0x0303` (`769..771`)
    for RFC 8446 Section 5.1 / Appendix D fragmented initial ClientHello compatibility;
    CCS (`20`), Alert (`21`), and ApplicationData (`23`) require canonical `0x0303` (`771`). -/
def Tls13ValidRecord (buf : List Int) (pos next : Int) : Prop :=
  0 ≤ pos ∧ pos + 5 ≤ next ∧ next ≤ aU8VecLenTyped buf ∧
  let ctype := aU8VecRefTyped buf pos
  let ver := aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2)
  let rlen := aU8VecRefTyped buf (pos + 3) * 256 + aU8VecRefTyped buf (pos + 4)
  next = pos + 5 + rlen ∧
  ((ctype = 20 ∧ ver = 771 ∧ rlen = 1 ∧ aU8VecRefTyped buf (pos + 5) = 1) ∨
   (ctype = 21 ∧ ver = 771 ∧ rlen = 2 ∧ (aU8VecRefTyped buf (pos + 5) = 1 ∨ aU8VecRefTyped buf (pos + 5) = 2)) ∨
   (ctype = 22 ∧ 1 ≤ rlen ∧ rlen ≤ 16384 ∧ 769 ≤ ver ∧ ver ≤ 771) ∨
   (ctype = 23 ∧ ver = 771 ∧ 1 ≤ rlen ∧ rlen ≤ 16640))

/-- Independent RFC 8446 record-stream inductive specification. -/
inductive Tls13ValidRecordStream (buf : List Int) : Int → Int → Prop where
  | nil (p : Int) : Tls13ValidRecordStream buf p p
  | cons (p mid end_v : Int) :
      Tls13ValidRecord buf p mid →
      mid ≤ end_v →
      Tls13ValidRecordStream buf mid end_v →
      Tls13ValidRecordStream buf p end_v

theorem tls13_validate_record_bad_ctype_err (buf : List Int) (pos end_v : Int)
    (hbounds : 0 ≤ pos ∧ pos + 5 ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf)
    (hbad : tls13_checked_tls13_record_type_valid_p_typed (aU8VecRefTyped buf pos) = false) :
    tls13_checked_tls13_validate_record_typed buf pos end_v = -2 := by
  unfold tls13_checked_tls13_validate_record_typed
  have hok_b : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
                (decide (end_v > aU8VecLenTyped buf))) = false := by
    cases h : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
               (decide (end_v > aU8VecLenTyped buf)))
    · rfl
    · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
  simp only [hok_b, Bool.false_eq_true, show ¬ (end_v - pos < 5) by omega, ↓reduceDIte]
  rw [get_u8_eq buf pos hbounds.1 (by omega), hbad]
  simp only [Bool.not_false, ↓reduceDIte]

theorem tls13_validate_record_iff_rfc8446 (buf : List Int) (pos end_v next : Int)
    (hbounds : 0 ≤ pos ∧ pos ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf) :
    (tls13_checked_tls13_validate_record_typed buf pos end_v = next ∧ next > pos) ↔
      (Tls13ValidRecord buf pos next ∧ next ≤ end_v) := by
  have hok_b : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
                (decide (end_v > aU8VecLenTyped buf))) = false := by
    cases h : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
               (decide (end_v > aU8VecLenTyped buf)))
    · rfl
    · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
  constructor
  · rintro ⟨heq, hgt⟩
    unfold tls13_checked_tls13_validate_record_typed at heq
    simp only [hok_b, Bool.false_eq_true, ↓reduceDIte] at heq
    by_cases h5 : end_v - pos < 5
    · simp only [h5, ↓reduceDIte] at heq; omega
    · simp only [h5, ↓reduceDIte] at heq
      rw [get_u8_eq buf pos hbounds.1 (by omega),
          get_u16be_eq buf (pos + 1) (by omega) (by omega),
          get_u16be_eq buf (pos + 3) (by omega) (by omega)] at heq
      have hp2 : pos + 1 + 1 = pos + 2 := by omega
      have hp4 : pos + 3 + 1 = pos + 4 := by omega
      rw [hp2, hp4] at heq
      have hb3 := u8Ref_bounds buf (pos + 3); have hb4 := u8Ref_bounds buf (pos + 4)
      generalize hc_eq : aU8VecRefTyped buf pos = ctype at heq
      generalize hv_eq : aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2) = ver at heq
      generalize hl_eq : aU8VecRefTyped buf (pos + 3) * 256 + aU8VecRefTyped buf (pos + 4) = rlen at heq
      by_cases hct : tls13_checked_tls13_record_type_valid_p_typed ctype = true
      · simp only [hct, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at heq
        by_cases hfit : rlen > end_v - (pos + 5)
        · simp only [hfit, ↓reduceDIte] at heq; omega
        · simp only [hfit, ↓reduceDIte] at heq
          have hctv := (tls13_record_type_valid_exact ctype).1 hct
          rcases hctv with rfl | rfl | rfl | rfl
          · simp only [↓reduceDIte] at heq
            by_cases hv : ver = 771
            · simp only [hv, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at heq
              by_cases hl : rlen = 1
              · simp only [hl, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at heq
                rw [get_u8_eq buf (pos + 5) (by omega) (by omega)] at heq
                by_cases hb0 : aU8VecRefTyped buf (pos + 5) = 1
                · simp only [hb0, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at heq
                  exact ⟨⟨hbounds.1, by omega, by omega, by rw [hl_eq]; omega,
                          Or.inl ⟨hc_eq, by rw [hv_eq]; exact hv, by rw [hl_eq]; exact hl, hb0⟩⟩, by omega⟩
                · simp only [show (!(decide (aU8VecRefTyped buf (pos + 5) = 1))) = true by
                               simp only [hb0, decide_false, Bool.not_false], ↓reduceDIte] at heq; omega
              · simp only [show (!(decide (rlen = 1))) = true by simp only [hl, decide_false, Bool.not_false], ↓reduceDIte] at heq; omega
            · simp only [show (!(decide (ver = 771))) = true by simp only [hv, decide_false, Bool.not_false], ↓reduceDIte] at heq; omega
          · simp only [show ¬ ((21 : Int) = 20) by omega, ↓reduceDIte] at heq
            by_cases hv : ver = 771
            · simp only [hv, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at heq
              by_cases hl : rlen = 2
              · simp only [hl, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at heq
                rw [get_u8_eq buf (pos + 5) (by omega) (by omega)] at heq
                by_cases hlv : aU8VecRefTyped buf (pos + 5) = 1 ∨ aU8VecRefTyped buf (pos + 5) = 2
                · have hc : ((decide (aU8VecRefTyped buf (pos + 5) = 1)) || (decide (aU8VecRefTyped buf (pos + 5) = 2))) = true := by
                    simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hlv
                  simp only [hc, ↓reduceDIte] at heq
                  exact ⟨⟨hbounds.1, by omega, by omega, by rw [hl_eq]; omega,
                          Or.inr (Or.inl ⟨hc_eq, by rw [hv_eq]; exact hv, by rw [hl_eq]; exact hl, hlv⟩)⟩, by omega⟩
                · have hc : ((decide (aU8VecRefTyped buf (pos + 5) = 1)) || (decide (aU8VecRefTyped buf (pos + 5) = 2))) = false := by
                    cases h : ((decide (aU8VecRefTyped buf (pos + 5) = 1)) || (decide (aU8VecRefTyped buf (pos + 5) = 2)))
                    · rfl
                    · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; exact False.elim (hlv h)
                  simp only [hc, Bool.false_eq_true, ↓reduceDIte] at heq; omega
              · simp only [show (!(decide (rlen = 2))) = true by simp only [hl, decide_false, Bool.not_false], ↓reduceDIte] at heq; omega
            · simp only [show (!(decide (ver = 771))) = true by simp only [hv, decide_false, Bool.not_false], ↓reduceDIte] at heq; omega
          · simp only [show ¬ ((22 : Int) = 20) by omega, show ¬ ((22 : Int) = 21) by omega, ↓reduceDIte] at heq
            by_cases hl : rlen < 1 ∨ rlen > 16384
            · have hc : ((decide (rlen < 1)) || (decide (rlen > 16384))) = true := by
                simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hl
              simp only [hc, ↓reduceDIte] at heq; omega
            · have hc : ((decide (rlen < 1)) || (decide (rlen > 16384))) = false := by
                cases h : ((decide (rlen < 1)) || (decide (rlen > 16384)))
                · rfl
                · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; exact False.elim (hl h)
              simp only [hc, Bool.false_eq_true, ↓reduceDIte] at heq
              by_cases hv : 769 ≤ ver ∧ ver ≤ 771
              · have hvc : ((decide (ver ≥ 769)) && (decide (ver ≤ 771))) = true := by
                  simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
                simp only [hvc, ↓reduceDIte] at heq
                exact ⟨⟨hbounds.1, by omega, by omega, by rw [hl_eq]; omega,
                        Or.inr (Or.inr (Or.inl ⟨hc_eq, by rw [hl_eq]; omega, by rw [hl_eq]; omega,
                                by rw [hv_eq]; omega, by rw [hv_eq]; omega⟩))⟩, by omega⟩
              · have hvc : ((decide (ver ≥ 769)) && (decide (ver ≤ 771))) = false := by
                  cases h : ((decide (ver ≥ 769)) && (decide (ver ≤ 771)))
                  · rfl
                  · simp only [Bool.and_eq_true, decide_eq_true_eq] at h; exact False.elim (hv ⟨by omega, h.2⟩)
                simp only [hvc, Bool.false_eq_true, ↓reduceDIte] at heq; omega
          · simp only [show ¬ ((23 : Int) = 20) by omega, show ¬ ((23 : Int) = 21) by omega,
                       show ¬ ((23 : Int) = 22) by omega, ↓reduceDIte] at heq
            by_cases hv : ver = 771
            · simp only [hv, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at heq
              by_cases hl : rlen < 1 ∨ rlen > 16640
              · have hc : ((decide (rlen < 1)) || (decide (rlen > 16640))) = true := by
                  simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hl
                simp only [hc, ↓reduceDIte] at heq; omega
              · have hc : ((decide (rlen < 1)) || (decide (rlen > 16640))) = false := by
                  cases h : ((decide (rlen < 1)) || (decide (rlen > 16640)))
                  · rfl
                  · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; exact False.elim (hl h)
                simp only [hc, Bool.false_eq_true, ↓reduceDIte] at heq
                exact ⟨⟨hbounds.1, by omega, by omega, by rw [hl_eq]; omega,
                        Or.inr (Or.inr (Or.inr ⟨hc_eq, by rw [hv_eq]; exact hv, by rw [hl_eq]; omega, by rw [hl_eq]; omega⟩))⟩, by omega⟩
            · simp only [show (!(decide (ver = 771))) = true by simp only [hv, decide_false, Bool.not_false], ↓reduceDIte] at heq; omega
      · have hct_f : (!tls13_checked_tls13_record_type_valid_p_typed ctype) = true := by
          cases h : tls13_checked_tls13_record_type_valid_p_typed ctype
          · rfl
          · exact False.elim (hct h)
        simp only [hct_f, ↓reduceDIte] at heq; omega
  · rintro ⟨⟨_, h5, _, hnx, hbody⟩, hle⟩
    unfold tls13_checked_tls13_validate_record_typed
    simp only [hok_b, Bool.false_eq_true, show ¬ (end_v - pos < 5) by omega, ↓reduceDIte]
    rw [get_u8_eq buf pos hbounds.1 (by omega),
        get_u16be_eq buf (pos + 1) (by omega) (by omega),
        get_u16be_eq buf (pos + 3) (by omega) (by omega)]
    have hp2 : pos + 1 + 1 = pos + 2 := by omega
    have hp4 : pos + 3 + 1 = pos + 4 := by omega
    rw [hp2, hp4]
    generalize hc_eq : aU8VecRefTyped buf pos = ctype at hbody ⊢
    generalize hv_eq : aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2) = ver at hbody ⊢
    generalize hl_eq : aU8VecRefTyped buf (pos + 3) * 256 + aU8VecRefTyped buf (pos + 4) = rlen at hnx hbody ⊢
    have hfit : ¬ (rlen > end_v - (pos + 5)) := by omega
    rcases hbody with ⟨rfl, hv, hl, hb0⟩ | ⟨rfl, hv, hl, hlv⟩ | ⟨rfl, hl1, hl2, hv1, hv2⟩ | ⟨rfl, hv, hl1, hl2⟩
    · have hctb : tls13_checked_tls13_record_type_valid_p_typed 20 = true :=
        (tls13_record_type_valid_exact 20).2 (Or.inl rfl)
      simp only [hctb, Bool.not_true, Bool.false_eq_true, hv, hl,
                 show ¬ ((1 : Int) > end_v - (pos + 5)) by omega, decide_true, ↓reduceDIte]
      rw [get_u8_eq buf (pos + 5) (by omega) (by omega)]
      simp only [hb0, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]; omega
    · have hctb : tls13_checked_tls13_record_type_valid_p_typed 21 = true :=
        (tls13_record_type_valid_exact 21).2 (Or.inr (Or.inl rfl))
      simp only [hctb, Bool.not_true, Bool.false_eq_true, hv, hl,
                 show ¬ ((2 : Int) > end_v - (pos + 5)) by omega, decide_true,
                 show ¬ ((21 : Int) = 20) by omega, ↓reduceDIte]
      rw [get_u8_eq buf (pos + 5) (by omega) (by omega)]
      have hc : ((decide (aU8VecRefTyped buf (pos + 5) = 1)) || (decide (aU8VecRefTyped buf (pos + 5) = 2))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hlv
      simp only [hc, ↓reduceDIte]; omega
    · have hctb : tls13_checked_tls13_record_type_valid_p_typed 22 = true :=
        (tls13_record_type_valid_exact 22).2 (Or.inr (Or.inr (Or.inl rfl)))
      have hlr : ((decide (rlen < 1)) || (decide (rlen > 16384))) = false := by
        cases h : ((decide (rlen < 1)) || (decide (rlen > 16384)))
        · rfl
        · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
      have hvr : ((decide (ver ≥ 769)) && (decide (ver ≤ 771))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp only [hctb, Bool.not_true, Bool.false_eq_true, hfit, hlr, hvr,
                 show ¬ ((22 : Int) = 20) by omega, show ¬ ((22 : Int) = 21) by omega, ↓reduceDIte]; omega
    · have hctb : tls13_checked_tls13_record_type_valid_p_typed 23 = true :=
        (tls13_record_type_valid_exact 23).2 (Or.inr (Or.inr (Or.inr rfl)))
      have hlr : ((decide (rlen < 1)) || (decide (rlen > 16640))) = false := by
        cases h : ((decide (rlen < 1)) || (decide (rlen > 16640)))
        · rfl
        · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
      simp only [hctb, Bool.not_true, Bool.false_eq_true, hfit, hv, hlr, decide_true,
                 show ¬ ((23 : Int) = 20) by omega, show ¬ ((23 : Int) = 21) by omega,
                 show ¬ ((23 : Int) = 22) by omega, ↓reduceDIte]; omega

theorem tls13_validate_record_ccs_exact (buf : List Int) (pos end_v : Int)
    (hbounds : 0 ≤ pos ∧ pos + 5 ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf)
    (hct : aU8VecRefTyped buf pos = 20) :
    (tls13_checked_tls13_validate_record_typed buf pos end_v = pos + 6) ↔
      (aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2) = 771 ∧
       aU8VecRefTyped buf (pos + 3) * 256 + aU8VecRefTyped buf (pos + 4) = 1 ∧
       pos + 6 ≤ end_v ∧ aU8VecRefTyped buf (pos + 5) = 1) := by
  have hiff := tls13_validate_record_iff_rfc8446 buf pos end_v (pos + 6) ⟨hbounds.1, by omega, hbounds.2.2⟩
  constructor
  · intro heq
    have ⟨⟨_, _, _, _, hbody⟩, hle⟩ := hiff.1 ⟨heq, by omega⟩
    rcases hbody with ⟨_, hv, hl, hb0⟩ | ⟨h21, _⟩ | ⟨h22, _⟩ | ⟨h23, _⟩
    · exact ⟨hv, hl, hle, hb0⟩
    · omega
    · omega
    · omega
  · rintro ⟨hv, hl, hle, hb0⟩
    exact (hiff.2 ⟨⟨hbounds.1, by omega, by omega, by omega, Or.inl ⟨hct, hv, hl, hb0⟩⟩, hle⟩).1

theorem tls13_validate_record_alert_exact (buf : List Int) (pos end_v : Int)
    (hbounds : 0 ≤ pos ∧ pos + 5 ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf)
    (hct : aU8VecRefTyped buf pos = 21) :
    (tls13_checked_tls13_validate_record_typed buf pos end_v = pos + 7) ↔
      (aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2) = 771 ∧
       aU8VecRefTyped buf (pos + 3) * 256 + aU8VecRefTyped buf (pos + 4) = 2 ∧
       pos + 7 ≤ end_v ∧ (aU8VecRefTyped buf (pos + 5) = 1 ∨ aU8VecRefTyped buf (pos + 5) = 2)) := by
  have hiff := tls13_validate_record_iff_rfc8446 buf pos end_v (pos + 7) ⟨hbounds.1, by omega, hbounds.2.2⟩
  constructor
  · intro heq
    have ⟨⟨_, _, _, _, hbody⟩, hle⟩ := hiff.1 ⟨heq, by omega⟩
    rcases hbody with ⟨h20, _⟩ | ⟨_, hv, hl, hlv⟩ | ⟨h22, _⟩ | ⟨h23, _⟩
    · omega
    · exact ⟨hv, hl, hle, hlv⟩
    · omega
    · omega
  · rintro ⟨hv, hl, hle, hlv⟩
    exact (hiff.2 ⟨⟨hbounds.1, by omega, by omega, by omega, Or.inr (Or.inl ⟨hct, hv, hl, hlv⟩)⟩, hle⟩).1

theorem tls13_validate_record_limits_exact (buf : List Int) (pos end_v : Int)
    (hbounds : 0 ≤ pos ∧ pos + 5 ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf) :
    let ctype := aU8VecRefTyped buf pos
    let ver := aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2)
    let rlen := aU8VecRefTyped buf (pos + 3) * 256 + aU8VecRefTyped buf (pos + 4)
    ((ctype = 22 ∧ (rlen = 0 ∨ rlen > 16384 ∨ ver < 769 ∨ ver > 771)) →
      tls13_checked_tls13_validate_record_typed buf pos end_v < 0) ∧
    ((ctype = 23 ∧ (ver ≠ 771 ∨ rlen = 0 ∨ rlen > 16640)) →
      tls13_checked_tls13_validate_record_typed buf pos end_v < 0) := by
  dsimp only
  have hneg : ∀ (hnot : ¬ ∃ nx, Tls13ValidRecord buf pos nx ∧ nx ≤ end_v),
      tls13_checked_tls13_validate_record_typed buf pos end_v < 0 := by
    intro hnot
    by_cases hlt : tls13_checked_tls13_validate_record_typed buf pos end_v < 0
    · exact hlt
    · exfalso
      have hgt : tls13_checked_tls13_validate_record_typed buf pos end_v > pos := by
        have hor : ∀ res, tls13_checked_tls13_validate_record_typed buf pos end_v = res → res < 0 ∨ res > pos := by
          intro res hr
          unfold tls13_checked_tls13_validate_record_typed at hr; dsimp only at hr
          have hok_b : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
                        (decide (end_v > aU8VecLenTyped buf))) = false := by
            cases h : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
                       (decide (end_v > aU8VecLenTyped buf)))
            · rfl
            · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
          simp only [hok_b, Bool.false_eq_true, show ¬ (end_v - pos < 5) by omega, ↓reduceDIte] at hr
          generalize hct_eq : tls13_checked_get_u8_typed buf pos = ctype at hr
          generalize hv_eq : tls13_checked_get_u16be_typed buf (pos + 1) = ver at hr
          generalize hl_eq : tls13_checked_get_u16be_typed buf (pos + 3) = rlen at hr
          have hrlen0 : 0 ≤ rlen := by rw [← hl_eq]; exact (get_u16be_bounds buf (pos + 3)).1
          repeat (first | omega | (split at hr))
        have := hor _ rfl; omega
      exact hnot ⟨_, (tls13_validate_record_iff_rfc8446 buf pos end_v _ ⟨hbounds.1, by omega, hbounds.2.2⟩).1 ⟨rfl, hgt⟩⟩
  refine ⟨fun ⟨hct, hbad⟩ => hneg ?_, fun ⟨hct, hbad⟩ => hneg ?_⟩
  · rintro ⟨nx, ⟨_, _, _, _, h⟩, _⟩; rcases h with ⟨h20, _⟩ | ⟨h21, _⟩ | ⟨_, h1, h2, hv1, hv2⟩ | ⟨h23, _⟩ <;> omega
  · rintro ⟨nx, ⟨_, _, _, _, h⟩, _⟩; rcases h with ⟨h20, _⟩ | ⟨h21, _⟩ | ⟨h22, _⟩ | ⟨_, hv', h1, h2⟩ <;> omega

/-- Independent RFC 8446 record-layer exact return-code specification pinning every error site:
    `-1` bounds/truncation, `-2` invalid content_type, `-3` invalid legacy_record_version,
    `-4` invalid record length, `-5` invalid CCS payload byte or Alert level. -/
def Tls13RecordExpectedRc (buf : List Int) (pos end_v : Int) : Int :=
  if pos < 0 ∨ end_v < 0 ∨ pos > end_v ∨ end_v > aU8VecLenTyped buf ∨ end_v - pos < 5 then -1
  else
    let ctype := aU8VecRefTyped buf pos
    let ver := aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2)
    let rlen := aU8VecRefTyped buf (pos + 3) * 256 + aU8VecRefTyped buf (pos + 4)
    if ¬ (ctype = 20 ∨ ctype = 21 ∨ ctype = 22 ∨ ctype = 23) then -2
    else if rlen > end_v - (pos + 5) then -1
    else if ctype = 20 then
      if ver ≠ 771 then -3
      else if rlen ≠ 1 then -4
      else if aU8VecRefTyped buf (pos + 5) ≠ 1 then -5
      else pos + 6
    else if ctype = 21 then
      if ver ≠ 771 then -3
      else if rlen ≠ 2 then -4
      else if aU8VecRefTyped buf (pos + 5) = 1 ∨ aU8VecRefTyped buf (pos + 5) = 2 then pos + 7
      else -5
    else if ctype = 22 then
      if rlen < 1 ∨ rlen > 16384 then -4
      else if 769 ≤ ver ∧ ver ≤ 771 then pos + 5 + rlen
      else -3
    else
      if ver ≠ 771 then -3
      else if rlen < 1 ∨ rlen > 16640 then -4
      else pos + 5 + rlen

theorem tls13_validate_record_err_exact (buf : List Int) (pos end_v : Int) :
    tls13_checked_tls13_validate_record_typed buf pos end_v =
      Tls13RecordExpectedRc buf pos end_v := by
  unfold tls13_checked_tls13_validate_record_typed Tls13RecordExpectedRc; dsimp only
  by_cases hb : pos < 0 ∨ end_v < 0 ∨ pos > end_v ∨ end_v > aU8VecLenTyped buf
  · have hc : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
               (decide (end_v > aU8VecLenTyped buf))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    have hb5 : pos < 0 ∨ end_v < 0 ∨ pos > end_v ∨ end_v > aU8VecLenTyped buf ∨ end_v - pos < 5 := by omega
    simp only [hc, hb5, ↓reduceDIte, ↓reduceIte]
  · have hc : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
               (decide (end_v > aU8VecLenTyped buf))) = false := by
      cases h : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
                 (decide (end_v > aU8VecLenTyped buf)))
      · rfl
      · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    by_cases h5 : end_v - pos < 5
    · have hb5 : pos < 0 ∨ end_v < 0 ∨ pos > end_v ∨ end_v > aU8VecLenTyped buf ∨ end_v - pos < 5 := by omega
      rw [ite_eq_left hb5]; simp only [h5, ↓reduceDIte]
    · have hnb5 : ¬ (pos < 0 ∨ end_v < 0 ∨ pos > end_v ∨ end_v > aU8VecLenTyped buf ∨ end_v - pos < 5) := by omega
      rw [ite_eq_right hnb5]; simp only [h5, ↓reduceDIte]
      rw [get_u8_eq buf pos (by omega) (by omega),
          get_u16be_eq buf (pos + 1) (by omega) (by omega),
          get_u16be_eq buf (pos + 3) (by omega) (by omega),
          show pos + 1 + 1 = pos + 2 by omega, show pos + 3 + 1 = pos + 4 by omega]
      generalize hc_eq : aU8VecRefTyped buf pos = ctype
      generalize hv_eq : aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2) = ver
      generalize hl_eq : aU8VecRefTyped buf (pos + 3) * 256 + aU8VecRefTyped buf (pos + 4) = rlen
      by_cases hct : ctype = 20 ∨ ctype = 21 ∨ ctype = 22 ∨ ctype = 23
      · have hctb : tls13_checked_tls13_record_type_valid_p_typed ctype = true :=
          (tls13_record_type_valid_exact ctype).2 hct
        simp only [hctb, Bool.not_true, Bool.false_eq_true, hct, not_true_eq_false, ↓reduceDIte, ↓reduceIte]
        by_cases hfit : rlen > end_v - (pos + 5)
        · simp only [hfit, ↓reduceDIte, ↓reduceIte]
        · simp only [hfit, ↓reduceDIte, ↓reduceIte]
          rcases hct with rfl | rfl | rfl | rfl
          · simp only [↓reduceDIte, ↓reduceIte]
            by_cases hv : ver = 771
            · simp only [hv, decide_true, Bool.not_true, Bool.false_eq_true, ne_eq, not_true_eq_false, ↓reduceDIte, ↓reduceIte]
              by_cases hl : rlen = 1
              · simp only [hl, decide_true, Bool.not_true, Bool.false_eq_true, ne_eq, not_true_eq_false, ↓reduceDIte, ↓reduceIte]
                rw [get_u8_eq buf (pos + 5) (by omega) (by omega)]
                by_cases hp : aU8VecRefTyped buf (pos + 5) = 1
                · simp only [hp, decide_true, Bool.not_true, Bool.false_eq_true, ne_eq, not_true_eq_false, ↓reduceDIte, ↓reduceIte]; omega
                · simp only [hp, decide_false, Bool.not_false, ne_eq, not_false_eq_true, ↓reduceDIte, ↓reduceIte]
              · simp only [hl, decide_false, Bool.not_false, ne_eq, not_false_eq_true, ↓reduceDIte, ↓reduceIte]
            · simp only [hv, decide_false, Bool.not_false, ne_eq, not_false_eq_true, ↓reduceDIte, ↓reduceIte]
          · simp only [show ¬ ((21 : Int) = 20) by omega, ↓reduceDIte, ↓reduceIte]
            by_cases hv : ver = 771
            · simp only [hv, decide_true, Bool.not_true, Bool.false_eq_true, ne_eq, not_true_eq_false, ↓reduceDIte, ↓reduceIte]
              by_cases hl : rlen = 2
              · simp only [hl, decide_true, Bool.not_true, Bool.false_eq_true, ne_eq, not_true_eq_false, ↓reduceDIte, ↓reduceIte]
                rw [get_u8_eq buf (pos + 5) (by omega) (by omega)]
                by_cases hlv : aU8VecRefTyped buf (pos + 5) = 1 ∨ aU8VecRefTyped buf (pos + 5) = 2
                · have ho : ((decide (aU8VecRefTyped buf (pos + 5) = 1)) || (decide (aU8VecRefTyped buf (pos + 5) = 2))) = true := by
                    simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hlv
                  simp only [ho, hlv, ↓reduceDIte, ↓reduceIte]; omega
                · have ho : ((decide (aU8VecRefTyped buf (pos + 5) = 1)) || (decide (aU8VecRefTyped buf (pos + 5) = 2))) = false := by
                    cases h : ((decide (aU8VecRefTyped buf (pos + 5) = 1)) || (decide (aU8VecRefTyped buf (pos + 5) = 2)))
                    · rfl
                    · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; exact False.elim (hlv h)
                  simp only [ho, Bool.false_eq_true, hlv, ↓reduceDIte, ↓reduceIte]
              · simp only [hl, decide_false, Bool.not_false, ne_eq, not_false_eq_true, ↓reduceDIte, ↓reduceIte]
            · simp only [hv, decide_false, Bool.not_false, ne_eq, not_false_eq_true, ↓reduceDIte, ↓reduceIte]
          · simp only [show ¬ ((22 : Int) = 20) by omega, show ¬ ((22 : Int) = 21) by omega, ↓reduceDIte, ↓reduceIte]
            by_cases hl : rlen < 1 ∨ rlen > 16384
            · have ho : ((decide (rlen < 1)) || (decide (rlen > 16384))) = true := by
                simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hl
              simp only [ho, hl, ↓reduceDIte, ↓reduceIte]
            · have ho : ((decide (rlen < 1)) || (decide (rlen > 16384))) = false := by
                cases h : ((decide (rlen < 1)) || (decide (rlen > 16384)))
                · rfl
                · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; exact False.elim (hl h)
              simp only [ho, Bool.false_eq_true, hl, ↓reduceDIte, ↓reduceIte]
              by_cases hv : 769 ≤ ver ∧ ver ≤ 771
              · have ha : ((decide (ver ≥ 769)) && (decide (ver ≤ 771))) = true := by
                  simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
                rw [dite_eq_left ha, ite_eq_left hv]
              · have ha : ((decide (ver ≥ 769)) && (decide (ver ≤ 771))) = false := by
                  cases h : ((decide (ver ≥ 769)) && (decide (ver ≤ 771)))
                  · rfl
                  · simp only [Bool.and_eq_true, decide_eq_true_eq] at h; exact False.elim (hv ⟨by omega, h.2⟩)
                simp only [ha, Bool.false_eq_true, hv, ↓reduceDIte, ↓reduceIte]
          · simp only [show ¬ ((23 : Int) = 20) by omega, show ¬ ((23 : Int) = 21) by omega,
                       show ¬ ((23 : Int) = 22) by omega, ↓reduceDIte, ↓reduceIte]
            by_cases hv : ver = 771
            · simp only [hv, decide_true, Bool.not_true, Bool.false_eq_true, ne_eq, not_true_eq_false, ↓reduceDIte, ↓reduceIte]
              by_cases hl : rlen < 1 ∨ rlen > 16640
              · have ho : ((decide (rlen < 1)) || (decide (rlen > 16640))) = true := by
                  simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hl
                simp only [ho, hl, ↓reduceDIte, ↓reduceIte]
              · have ho : ((decide (rlen < 1)) || (decide (rlen > 16640))) = false := by
                  cases h : ((decide (rlen < 1)) || (decide (rlen > 16640)))
                  · rfl
                  · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; exact False.elim (hl h)
                simp only [ho, Bool.false_eq_true, hl, ↓reduceDIte, ↓reduceIte]
            · simp only [hv, decide_false, Bool.not_false, ne_eq, not_false_eq_true, ↓reduceDIte, ↓reduceIte]
      · have hctb : tls13_checked_tls13_record_type_valid_p_typed ctype = false := by
          cases h : tls13_checked_tls13_record_type_valid_p_typed ctype
          · rfl
          · exact False.elim (hct ((tls13_record_type_valid_exact ctype).1 h))
        simp only [hctb, Bool.not_false, hct, not_false_eq_true, ↓reduceDIte, ↓reduceIte]

private theorem record_stream_loop_sound (m : Nat) :
    ∀ (buf : List Int) (pos end_v : Int),
      0 ≤ pos → pos ≤ end_v → end_v ≤ aU8VecLenTyped buf →
      tls13_checked_record_stream_loop_typed buf pos end_v (m : Int) (by omega) = end_v →
      Tls13ValidRecordStream buf pos end_v := by
  induction m with
  | zero =>
    intro buf pos end_v hp0 hpe he heq
    rw [tls13_checked_record_stream_loop_typed] at heq
    by_cases hdone : pos = end_v
    · subst hdone; exact Tls13ValidRecordStream.nil pos
    · simp only [hdone, ↓reduceDIte, show ((0 : Nat) : Int) ≤ 0 by omega] at heq; omega
  | succ m ih =>
    intro buf pos end_v hp0 hpe he heq
    rw [tls13_checked_record_stream_loop_typed] at heq
    by_cases hdone : pos = end_v
    · subst hdone; exact Tls13ValidRecordStream.nil pos
    · simp only [hdone, show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte] at heq
      generalize hnx : tls13_checked_tls13_validate_record_typed buf pos end_v = nxt at heq
      by_cases hbad : nxt ≤ pos ∨ nxt > end_v
      · have hc : ((decide (nxt ≤ pos)) || (decide (nxt > end_v))) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
        simp only [hc, ↓reduceDIte] at heq
        split at heq <;> omega
      · have hc : ((decide (nxt ≤ pos)) || (decide (nxt > end_v))) = false := by
          cases h : ((decide (nxt ≤ pos)) || (decide (nxt > end_v)))
          · rfl
          · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; exact False.elim (hbad h)
        simp only [hc, Bool.false_eq_true, ↓reduceDIte, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega] at heq
        have hrec := (tls13_validate_record_iff_rfc8446 buf pos end_v nxt ⟨hp0, hpe, he⟩).1 ⟨hnx, by omega⟩
        have htail := ih buf nxt end_v (by omega) (by omega) he heq
        exact Tls13ValidRecordStream.cons pos nxt end_v hrec.1 (by omega) htail

theorem tls13_validate_record_stream_sound (buf : List Int) (pos end_v : Int) (hend : 0 ≤ end_v) :
    tls13_checked_tls13_validate_record_stream_typed buf pos end_v = end_v →
    0 ≤ pos ∧ pos < end_v ∧ end_v ≤ aU8VecLenTyped buf ∧
      Tls13ValidRecordStream buf pos end_v := by
  intro heq
  unfold tls13_checked_tls13_validate_record_stream_typed at heq
  by_cases hbad : pos < 0 ∨ end_v < 0 ∨ pos ≥ end_v ∨ end_v > aU8VecLenTyped buf
  · have hc : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos ≥ end_v))) ||
               (decide (end_v > aU8VecLenTyped buf))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte] at heq; omega
  · have hc : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos ≥ end_v))) ||
               (decide (end_v > aU8VecLenTyped buf))) = false := by
      cases h : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos ≥ end_v))) ||
                 (decide (end_v > aU8VecLenTyped buf)))
      · rfl
      · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte] at heq
    have hm : ((end_v - pos).toNat : Int) = end_v - pos := by omega
    refine ⟨by omega, by omega, by omega, ?_⟩
    exact record_stream_loop_sound (end_v - pos).toNat buf pos end_v (by omega) (by omega) (by omega)
      (by simpa only [hm] using heq)

theorem tls13_valid_records_fail_closed_and_sound (buf : List Int) (off n : Int) :
    ((off < 0 ∨ n ≤ 0 ∨ off > aU8VecLenTyped buf ∨ n > aU8VecLenTyped buf - off) →
      tls13_checked_tls13_valid_records_p_typed buf off n = false) ∧
    (tls13_checked_tls13_valid_records_p_typed buf off n = true →
      0 ≤ off ∧ 0 < n ∧ off + n ≤ aU8VecLenTyped buf ∧
        Tls13ValidRecordStream buf off (off + n)) := by
  refine ⟨fun hbad => ?_, fun hok => ?_⟩
  · unfold tls13_checked_tls13_valid_records_p_typed
    have hc : ((((decide (off ≥ 0)) && (decide (n > 0))) && (decide (off ≤ aU8VecLenTyped buf))) &&
               (decide (n ≤ aU8VecLenTyped buf - off))) = false := by
      cases h : ((((decide (off ≥ 0)) && (decide (n > 0))) && (decide (off ≤ aU8VecLenTyped buf))) &&
                 (decide (n ≤ aU8VecLenTyped buf - off)))
      · rfl
      · simp only [Bool.and_eq_true, decide_eq_true_eq] at h; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
  · unfold tls13_checked_tls13_valid_records_p_typed at hok
    by_cases hg : 0 ≤ off ∧ 0 < n ∧ off ≤ aU8VecLenTyped buf ∧ n ≤ aU8VecLenTyped buf - off
    · have hc : ((((decide (off ≥ 0)) && (decide (n > 0))) && (decide (off ≤ aU8VecLenTyped buf))) &&
                 (decide (n ≤ aU8VecLenTyped buf - off))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp only [hc, ↓reduceDIte, decide_eq_true_eq] at hok
      have hs := tls13_validate_record_stream_sound buf off (off + n) (by omega) hok
      exact ⟨hg.1, hg.2.1, by omega, hs.2.2.2⟩
    · have hc : ((((decide (off ≥ 0)) && (decide (n > 0))) && (decide (off ≤ aU8VecLenTyped buf))) &&
                 (decide (n ≤ aU8VecLenTyped buf - off))) = false := by
        cases h : ((((decide (off ≥ 0)) && (decide (n > 0))) && (decide (off ≤ aU8VecLenTyped buf))) &&
                   (decide (n ≤ aU8VecLenTyped buf - off)))
        · rfl
        · simp only [Bool.and_eq_true, decide_eq_true_eq] at h; exact False.elim (hg ⟨by omega, by omega, by omega, by omega⟩)
      simp only [hc, Bool.false_eq_true, ↓reduceDIte] at hok

/-! ## Section 4: Independent RFC 8446 Section 4.2 Context-Aware Extension Specs & Sparse Reset -/

/-- Independent RFC 6066 Section 3 ClientHello SNI specification: exactly ONE `host_name (0)` entry,
    length `1..255`, printable non-space ASCII, and NO trailing dot (`.`, byte 46). -/
def Tls13ValidSni (buf : List Int) (dstart dend : Int) : Prop :=
  0 ≤ dstart ∧ dstart + 6 ≤ dend ∧ dend ≤ aU8VecLenTyped buf ∧
  let llen := aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1)
  let hlen := aU8VecRefTyped buf (dstart + 3) * 256 + aU8VecRefTyped buf (dstart + 4)
  aU8VecRefTyped buf (dstart + 2) = 0 ∧
  1 ≤ hlen ∧ hlen ≤ 255 ∧ 3 + hlen = llen ∧ dstart + 5 + hlen = dend ∧
  aU8VecRefTyped buf (dend - 1) ≠ 46 ∧
  (∀ i, dstart + 5 ≤ i → i < dend → 33 ≤ aU8VecRefTyped buf i ∧ aU8VecRefTyped buf i ≤ 126)

/-- Independent RFC 7301 ALPN protocol-name list inductive specification (ClientHello). -/
inductive Tls13ValidAlpnEntries (buf : List Int) : Int → Int → Prop where
  | nil (p : Int) : Tls13ValidAlpnEntries buf p p
  | cons (p plen end_v : Int) :
      0 ≤ p → p + 1 + plen ≤ end_v → end_v ≤ aU8VecLenTyped buf →
      aU8VecRefTyped buf p = plen → 1 ≤ plen →
      Tls13ValidAlpnEntries buf (p + 1 + plen) end_v →
      Tls13ValidAlpnEntries buf p end_v

/-- Independent RFC 7301 Section 3.1 EncryptedExtensions ALPN specification: exactly ONE non-empty protocol. -/
def Tls13ValidAlpnSingle (buf : List Int) (dstart dend : Int) : Prop :=
  0 ≤ dstart ∧ dstart + 4 ≤ dend ∧ dend ≤ aU8VecLenTyped buf ∧
  let llen := aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1)
  let plen := aU8VecRefTyped buf (dstart + 2)
  1 ≤ plen ∧ 1 + plen = llen ∧ dstart + 2 + llen = dend

/-- Independent RFC 8446 Section 4.2.1 predicate: ClientHello `supported_versions` list contains `0x0304`. -/
def Tls13SvHasTls13 (buf : List Int) (p end_v : Int) : Prop :=
  ∃ k : Int, 0 ≤ k ∧ p + 2 * k + 2 ≤ end_v ∧
    aU8VecRefTyped buf (p + 2 * k) * 256 + aU8VecRefTyped buf (p + 2 * k + 1) = 772

/-- Independent RFC 8446 Section 4.2.8 ClientHello KeyShareEntry list with NO duplicate named groups. -/
inductive Tls13ValidKeyShareChEntries (buf : List Int) : Int → Int → List Int → Prop where
  | nil (p : Int) (seen : List Int) : Tls13ValidKeyShareChEntries buf p p seen
  | cons (p grp kxlen end_v : Int) (seen : List Int) :
      0 ≤ p → p + 4 + kxlen ≤ end_v → end_v ≤ aU8VecLenTyped buf →
      aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = grp →
      aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3) = kxlen →
      1 ≤ kxlen → ¬ (grp ∈ seen) →
      Tls13ValidKeyShareChEntries buf (p + 4 + kxlen) end_v (grp :: seen) →
      Tls13ValidKeyShareChEntries buf p end_v seen

/-- Independent RFC 8446 Section 4.2 Table 1 extension-context specification covering all 22
    standardized TLS 1.3 extension IDs (forward-compatible `True` for unknown IDs in `0..65535`). -/
def Tls13ExtAllowedInCtx (etype ctx : Int) : Prop :=
  0 ≤ etype ∧ etype ≤ 65535 ∧ 1 ≤ ctx ∧ ctx ≤ 6 ∧
  if etype = 0 ∨ etype = 1 ∨ etype = 10 ∨ etype = 14 ∨
     etype = 15 ∨ etype = 16 ∨ etype = 19 ∨ etype = 20 then
    ctx = 1 ∨ ctx = 4
  else if etype = 5 ∨ etype = 18 then
    ctx = 1 ∨ ctx = 6
  else if etype = 13 ∨ etype = 21 ∨ etype = 45 ∨ etype = 47 ∨
          etype = 49 ∨ etype = 50 then
    ctx = 1
  else if etype = 41 then
    ctx = 1 ∨ ctx = 2
  else if etype = 42 then
    ctx = 1 ∨ ctx = 4 ∨ ctx = 5
  else if etype = 43 ∨ etype = 51 then
    ctx = 1 ∨ ctx = 2 ∨ ctx = 3
  else if etype = 44 then
    ctx = 1 ∨ ctx = 3
  else if etype = 48 then
    False
  else True

/-- Independent RFC 8446 Section 4.2.11 PskIdentity list inductive specification tracking entry count. -/
inductive Tls13ValidPskIdentities (buf : List Int) : Int → Int → Nat → Prop where
  | nil (p : Int) : Tls13ValidPskIdentities buf p p 0
  | cons (p idlen end_v : Int) (n : Nat) :
      0 ≤ p → p + 6 + idlen ≤ end_v → end_v ≤ aU8VecLenTyped buf →
      aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = idlen →
      1 ≤ idlen →
      Tls13ValidPskIdentities buf (p + 6 + idlen) end_v n →
      Tls13ValidPskIdentities buf p end_v (n + 1)

/-- Independent RFC 8446 Section 4.2.11 PskBinderEntry list inductive specification tracking entry count. -/
inductive Tls13ValidPskBinders (buf : List Int) : Int → Int → Nat → Prop where
  | nil (p : Int) : Tls13ValidPskBinders buf p p 0
  | cons (p klen end_v : Int) (n : Nat) :
      0 ≤ p → p + 1 + klen ≤ end_v → end_v ≤ aU8VecLenTyped buf →
      aU8VecRefTyped buf p = klen →
      32 ≤ klen →
      Tls13ValidPskBinders buf (p + 1 + klen) end_v n →
      Tls13ValidPskBinders buf p end_v (n + 1)

/-- Independent RFC 8446 Section 4.2.11 `pre_shared_key` (0x0029) specification:
    `ctx = 2` (SH): exact 2-byte `selected_identity`;
    `ctx = 1` (CH): `OfferedPsks` with `identities<7..2^16-1>`, `binders<33..2^16-1>`, and `ic = bc ≥ 1`. -/
def Tls13ValidPsk (buf : List Int) (dstart dend ctx : Int) : Prop :=
  0 ≤ dstart ∧ dstart ≤ dend ∧ dend ≤ aU8VecLenTyped buf ∧
  if ctx = 2 then
    dend - dstart = 2
  else if ctx = 1 then
    dstart + 4 ≤ dend ∧
    let ilen := aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1)
    let istart := dstart + 2
    let bstart := istart + ilen
    7 ≤ ilen ∧ bstart + 2 ≤ dend ∧
    let blen := aU8VecRefTyped buf bstart * 256 + aU8VecRefTyped buf (bstart + 1)
    33 ≤ blen ∧ bstart + 2 + blen = dend ∧
    ∃ k : Nat, 1 ≤ k ∧
      Tls13ValidPskIdentities buf istart bstart k ∧
      Tls13ValidPskBinders buf (bstart + 2) dend k
  else False

/-- Independent RFC 8446 Section 4.2 context-aware structured extension payload specification
    (`ctx`: 1=CH, 2=SH, 3=HRR, 4=EE, 5=NST, 6=CertEntry). -/
def Tls13ValidExtension (buf : List Int) (etype dstart dend ctx : Int) : Prop :=
  Tls13ExtAllowedInCtx etype ctx ∧
  0 ≤ dstart ∧ dstart ≤ dend ∧ dend ≤ aU8VecLenTyped buf ∧
  if etype = 0 then
    if ctx = 1 then Tls13ValidSni buf dstart dend
    else if ctx = 4 then dstart = dend
    else False
  else if etype = 13 then
    ctx = 1 ∧ dstart + 2 ≤ dend ∧
    let llen := aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1)
    2 ≤ llen ∧ llen ≤ 65534 ∧ llen % 2 = 0 ∧ dstart + 2 + llen = dend
  else if etype = 16 then
    if ctx = 1 then
      dstart + 2 ≤ dend ∧
      let llen := aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1)
      1 ≤ llen ∧ dstart + 2 + llen = dend ∧ Tls13ValidAlpnEntries buf (dstart + 2) dend
    else if ctx = 4 then Tls13ValidAlpnSingle buf dstart dend
    else False
  else if etype = 41 then
    Tls13ValidPsk buf dstart dend ctx
  else if etype = 43 then
    if ctx = 1 then
      dstart + 1 ≤ dend ∧
      let llen := aU8VecRefTyped buf dstart
      2 ≤ llen ∧ llen ≤ 254 ∧ llen % 2 = 0 ∧ dstart + 1 + llen = dend ∧
      Tls13SvHasTls13 buf (dstart + 1) dend
    else if ctx = 2 ∨ ctx = 3 then
      dend - dstart = 2 ∧ aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1) = 772
    else False
  else if etype = 51 then
    if ctx = 1 then
      dstart + 2 ≤ dend ∧
      let llen := aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1)
      dstart + 2 + llen = dend ∧ Tls13ValidKeyShareChEntries buf (dstart + 2) dend []
    else if ctx = 2 then
      dend - dstart ≥ 5 ∧
      let kxlen := aU8VecRefTyped buf (dstart + 2) * 256 + aU8VecRefTyped buf (dstart + 3)
      1 ≤ kxlen ∧ dstart + 4 + kxlen = dend
    else if ctx = 3 then
      dend - dstart = 2
    else False
  else True

/-- Independent RFC 8446 extension-vector inductive specification with:
    (1) strict duplicate-extension rejection,
    (2) context-aware structured extension bodies,
    (3) RFC 8446 Section 4.2.11 ClientHello `pre_shared_key` (0x0029) MUST be last,
    (4) RFC 8446 Section 4.2.1 CH/SH/HRR (`ctx ≤ 3`) MUST contain `supported_versions` (0x002b). -/
inductive Tls13ValidExtStream (buf : List Int) (ctx : Int) : Int → Int → List Int → Bool → Prop where
  | nil (p : Int) (seen : List Int) (hasSv : Bool) :
      (ctx ≤ 3 → hasSv = true) →
      Tls13ValidExtStream buf ctx p p seen hasSv
  | cons (p etype elen end_v : Int) (seen : List Int) (hasSv : Bool) :
      0 ≤ p → p + 4 + elen ≤ end_v → end_v ≤ aU8VecLenTyped buf →
      aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = etype →
      aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3) = elen →
      ¬ (etype ∈ seen) →
      (ctx = 1 ∧ etype = 41 → p + 4 + elen = end_v) →
      Tls13ValidExtension buf etype (p + 4) (p + 4 + elen) ctx →
      Tls13ValidExtStream buf ctx (p + 4 + elen) end_v (etype :: seen) (hasSv || decide (etype = 43)) →
      Tls13ValidExtStream buf ctx p end_v seen hasSv

private theorem hostname_bytes_loop_sound (m : Nat) :
    ∀ (buf : List Int) (p end_v : Int),
      0 ≤ p → p ≤ end_v → end_v ≤ aU8VecLenTyped buf →
      tls13_checked_hostname_bytes_loop_typed buf p end_v (m : Int) (by omega) = true →
      ∀ i, p ≤ i → i < end_v → 33 ≤ aU8VecRefTyped buf i ∧ aU8VecRefTyped buf i ≤ 126 := by
  induction m with
  | zero =>
    intro buf p end_v hp0 hpe he hok i hi0 hi1
    rw [tls13_checked_hostname_bytes_loop_typed] at hok
    by_cases hdone : p = end_v
    · omega
    · simp only [hdone, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte] at hok; cases hok
  | succ m ih =>
    intro buf p end_v hp0 hpe he hok i hi0 hi1
    rw [tls13_checked_hostname_bytes_loop_typed] at hok
    by_cases hdone : p = end_v
    · omega
    · simp only [hdone, show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte] at hok
      have hok_p : (((decide (p < 0)) || (decide (p > end_v))) || (decide (p ≥ aU8VecLenTyped buf))) = false := by
        cases h : (((decide (p < 0)) || (decide (p > end_v))) || (decide (p ≥ aU8VecLenTyped buf)))
        · rfl
        · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
      simp only [hok_p, Bool.false_eq_true, ↓reduceDIte] at hok
      rw [get_u8_eq buf p hp0 (by omega)] at hok
      by_cases hb : tls13_checked_tls13_hostname_byte_p_typed (aU8VecRefTyped buf p) = true
      · simp only [hb, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
                   show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega] at hok
        by_cases hip : i = p
        · subst hip; exact (tls13_hostname_byte_exact _).1 hb
        · exact ih buf (p + 1) end_v (by omega) (by omega) he hok i (by omega) hi1
      · have hnf : (!tls13_checked_tls13_hostname_byte_p_typed (aU8VecRefTyped buf p)) = true := by
          cases h : tls13_checked_tls13_hostname_byte_p_typed (aU8VecRefTyped buf p)
          · rfl
          · exact False.elim (hb h)
        simp only [hnf, ↓reduceDIte] at hok; cases hok

theorem tls13_validate_sni_sound (buf : List Int) (dstart dend : Int) :
    tls13_checked_tls13_validate_sni_typed buf dstart dend = true →
    Tls13ValidSni buf dstart dend := by
  intro hok
  unfold tls13_checked_tls13_validate_sni_typed at hok; dsimp only at hok
  by_cases hbad : dstart < 0 ∨ dend < 0 ∨ dstart > dend ∨ dend > aU8VecLenTyped buf ∨ dend - dstart < 6
  · have hc : (((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
                (decide (dend > aU8VecLenTyped buf))) || (decide (dend - dstart < 6))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte] at hok; cases hok
  · have hc : (((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
                (decide (dend > aU8VecLenTyped buf))) || (decide (dend - dstart < 6))) = false := by
      cases h : (((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
                  (decide (dend > aU8VecLenTyped buf))) || (decide (dend - dstart < 6)))
      · rfl
      · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte] at hok
    have hl_eq := get_u16be_eq buf dstart (by omega) (by omega)
    have hnt_eq := get_u8_eq buf (dstart + 2) (by omega) (by omega)
    have hhl_eq := get_u16be_eq buf (dstart + 3) (by omega) (by omega)
    have hd_eq := get_u8_eq buf (dend - 1) (by omega) (by omega)
    rw [show dstart + 3 + 1 = dstart + 4 by omega] at hhl_eq
    by_cases hnt0 : tls13_checked_get_u8_typed buf (dstart + 2) = 0
    · simp only [hnt0, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok
      by_cases hhr : tls13_checked_get_u16be_typed buf (dstart + 3) < 1 ∨ tls13_checked_get_u16be_typed buf (dstart + 3) > 255
      · have hr : ((decide (tls13_checked_get_u16be_typed buf (dstart + 3) < 1)) ||
                   (decide (tls13_checked_get_u16be_typed buf (dstart + 3) > 255))) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hhr
        simp only [hr, ↓reduceDIte] at hok; cases hok
      · have hr : ((decide (tls13_checked_get_u16be_typed buf (dstart + 3) < 1)) ||
                   (decide (tls13_checked_get_u16be_typed buf (dstart + 3) > 255))) = false := by
          cases h : ((decide (tls13_checked_get_u16be_typed buf (dstart + 3) < 1)) ||
                     (decide (tls13_checked_get_u16be_typed buf (dstart + 3) > 255)))
          · rfl
          · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; exact False.elim (hhr h)
        simp only [hr, Bool.false_eq_true, ↓reduceDIte] at hok
        by_cases h3l : 3 + tls13_checked_get_u16be_typed buf (dstart + 3) = tls13_checked_get_u16be_typed buf dstart
        · simp only [h3l, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok
          by_cases h5e : dstart + 5 + tls13_checked_get_u16be_typed buf (dstart + 3) = dend
          · simp only [h5e, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok
            by_cases hdot : tls13_checked_get_u8_typed buf (dend - 1) = 46
            · simp only [hdot, ↓reduceDIte] at hok; cases hok
            · simp only [hdot, ↓reduceDIte] at hok
              have hhn : ((tls13_checked_get_u16be_typed buf (dstart + 3)).toNat : Int) =
                         tls13_checked_get_u16be_typed buf (dstart + 3) := by omega
              have hbytes := hostname_bytes_loop_sound (tls13_checked_get_u16be_typed buf (dstart + 3)).toNat buf
                (dstart + 5) dend (by omega) (by omega) (by omega) (by simpa only [hhn] using hok)
              unfold Tls13ValidSni; dsimp only
              rw [← hl_eq, ← hhl_eq, ← hnt_eq, ← hd_eq]
              exact ⟨by omega, by omega, by omega, hnt0, by omega, by omega, h3l, h5e, hdot, hbytes⟩
          · simp only [show (!decide (dstart + 5 + tls13_checked_get_u16be_typed buf (dstart + 3) = dend)) = true by
                         simp only [h5e, decide_false, Bool.not_false], ↓reduceDIte] at hok; cases hok
        · simp only [show (!decide (3 + tls13_checked_get_u16be_typed buf (dstart + 3) = tls13_checked_get_u16be_typed buf dstart)) = true by
                       simp only [h3l, decide_false, Bool.not_false], ↓reduceDIte] at hok; cases hok
    · simp only [show (!decide (tls13_checked_get_u8_typed buf (dstart + 2) = 0)) = true by
                   simp only [hnt0, decide_false, Bool.not_false], ↓reduceDIte] at hok; cases hok

theorem tls13_validate_sig_algs_iff (buf : List Int) (dstart dend : Int) :
    tls13_checked_tls13_validate_sig_algs_typed buf dstart dend = true ↔
      (0 ≤ dstart ∧ dstart + 2 ≤ dend ∧ dend ≤ aU8VecLenTyped buf ∧
       let llen := aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1)
       2 ≤ llen ∧ llen ≤ 65534 ∧ llen % 2 = 0 ∧ dstart + 2 + llen = dend) := by
  unfold tls13_checked_tls13_validate_sig_algs_typed; dsimp only
  by_cases hbad : dstart < 0 ∨ dend < 0 ∨ dstart > dend ∨ dend > aU8VecLenTyped buf ∨ dend - dstart < 2
  · have hc : (((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
                (decide (dend > aU8VecLenTyped buf))) || (decide (dend - dstart < 2))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte]; constructor <;> intro h <;> (try cases h) <;> omega
  · have hc : (((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
                (decide (dend > aU8VecLenTyped buf))) || (decide (dend - dstart < 2))) = false := by
      cases h : (((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
                  (decide (dend > aU8VecLenTyped buf))) || (decide (dend - dstart < 2)))
      · rfl
      · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    rw [get_u16be_eq buf dstart (by omega) (by omega), fmod_pos_eq _ 2 (by omega)]
    simp only [Bool.and_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega

theorem tls13_alpn_entries_loop_sound (m : Nat) :
    ∀ (buf : List Int) (p end_v : Int),
      0 ≤ p → p ≤ end_v → end_v ≤ aU8VecLenTyped buf →
      tls13_checked_alpn_entries_loop_typed buf p end_v (m : Int) (by omega) = true →
      Tls13ValidAlpnEntries buf p end_v := by
  induction m with
  | zero =>
    intro buf p end_v hp0 hpe he hok
    rw [tls13_checked_alpn_entries_loop_typed] at hok
    by_cases hdone : p = end_v
    · subst hdone; exact Tls13ValidAlpnEntries.nil p
    · simp only [hdone, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte] at hok; cases hok
  | succ m ih =>
    intro buf p end_v hp0 hpe he hok
    rw [tls13_checked_alpn_entries_loop_typed] at hok
    by_cases hdone : p = end_v
    · subst hdone; exact Tls13ValidAlpnEntries.nil p
    · simp only [hdone, show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte] at hok
      have hok_p : (((decide (p < 0)) || (decide (p > end_v))) || (decide (p ≥ aU8VecLenTyped buf))) = false := by
        cases h : (((decide (p < 0)) || (decide (p > end_v))) || (decide (p ≥ aU8VecLenTyped buf)))
        · rfl
        · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
      simp only [hok_p, Bool.false_eq_true, ↓reduceDIte] at hok
      rw [get_u8_eq buf p hp0 (by omega)] at hok
      generalize hpl : aU8VecRefTyped buf p = plen at hok
      by_cases hbad : plen < 1 ∨ p + 1 + plen > end_v
      · have hc : ((decide (plen < 1)) || (decide (p + 1 + plen > end_v))) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
        simp only [hc, ↓reduceDIte] at hok; cases hok
      · have hc : ((decide (plen < 1)) || (decide (p + 1 + plen > end_v))) = false := by
          cases h : ((decide (plen < 1)) || (decide (p + 1 + plen > end_v)))
          · rfl
          · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; exact False.elim (hbad h)
        simp only [hc, Bool.false_eq_true, ↓reduceDIte,
                   show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega] at hok
        have htail := ih buf (p + 1 + plen) end_v (by omega) (by omega) he hok
        exact Tls13ValidAlpnEntries.cons p plen end_v hp0 (by omega) he hpl (by omega) htail

theorem tls13_validate_alpn_sound (buf : List Int) (dstart dend : Int) :
    tls13_checked_tls13_validate_alpn_typed buf dstart dend = true →
    0 ≤ dstart ∧ dstart + 2 ≤ dend ∧ dend ≤ aU8VecLenTyped buf ∧
      1 ≤ aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1) ∧
      dstart + 2 + (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1)) = dend ∧
      Tls13ValidAlpnEntries buf (dstart + 2) dend := by
  intro hok
  unfold tls13_checked_tls13_validate_alpn_typed at hok; dsimp only at hok
  by_cases hbad : dstart < 0 ∨ dend < 0 ∨ dstart > dend ∨ dend > aU8VecLenTyped buf ∨ dend - dstart < 2
  · have hc : (((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
                (decide (dend > aU8VecLenTyped buf))) || (decide (dend - dstart < 2))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte] at hok; cases hok
  · have hc : (((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
                (decide (dend > aU8VecLenTyped buf))) || (decide (dend - dstart < 2))) = false := by
      cases h : (((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
                  (decide (dend > aU8VecLenTyped buf))) || (decide (dend - dstart < 2)))
      · rfl
      · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte] at hok
    have hl_eq := get_u16be_eq buf dstart (by omega) (by omega)
    by_cases hbl : tls13_checked_get_u16be_typed buf dstart < 1 ∨ dstart + 2 + tls13_checked_get_u16be_typed buf dstart ≠ dend
    · have hc2 : ((decide (tls13_checked_get_u16be_typed buf dstart < 1)) ||
                  (!decide (dstart + 2 + tls13_checked_get_u16be_typed buf dstart = dend))) = true := by
        rcases hbl with h1 | h2
        · simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inl h1
        · simp only [Bool.or_eq_true, h2, decide_false, Bool.not_false, or_true]
      simp only [hc2, ↓reduceDIte] at hok; cases hok
    · have hc2 : ((decide (tls13_checked_get_u16be_typed buf dstart < 1)) ||
                  (!decide (dstart + 2 + tls13_checked_get_u16be_typed buf dstart = dend))) = false := by
        cases h : ((decide (tls13_checked_get_u16be_typed buf dstart < 1)) ||
                   (!decide (dstart + 2 + tls13_checked_get_u16be_typed buf dstart = dend)))
        · rfl
        · simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not] at h
          exact False.elim (hbl h)
      simp only [hc2, Bool.false_eq_true, ↓reduceDIte] at hok
      have hln : ((tls13_checked_get_u16be_typed buf dstart).toNat : Int) = tls13_checked_get_u16be_typed buf dstart := by omega
      have hent := tls13_alpn_entries_loop_sound (tls13_checked_get_u16be_typed buf dstart).toNat buf (dstart + 2) dend
        (by omega) (by omega) (by omega) (by simpa only [hln] using hok)
      exact ⟨by omega, by omega, by omega, by rw [← hl_eq]; omega, by rw [← hl_eq]; omega, hent⟩

theorem tls13_validate_alpn_single_iff (buf : List Int) (dstart dend : Int) :
    tls13_checked_tls13_validate_alpn_single_typed buf dstart dend = true ↔
      Tls13ValidAlpnSingle buf dstart dend := by
  unfold tls13_checked_tls13_validate_alpn_single_typed Tls13ValidAlpnSingle; dsimp only
  by_cases hbad : dstart < 0 ∨ dend < 0 ∨ dstart > dend ∨ dend > aU8VecLenTyped buf ∨ dend - dstart < 4
  · have hc : (((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
                (decide (dend > aU8VecLenTyped buf))) || (decide (dend - dstart < 4))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte]; constructor <;> intro h <;> (try cases h) <;> omega
  · have hc : (((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
                (decide (dend > aU8VecLenTyped buf))) || (decide (dend - dstart < 4))) = false := by
      cases h : (((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
                  (decide (dend > aU8VecLenTyped buf))) || (decide (dend - dstart < 4)))
      · rfl
      · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    rw [get_u16be_eq buf dstart (by omega) (by omega), get_u8_eq buf (dstart + 2) (by omega) (by omega)]
    simp only [Bool.and_eq_true, decide_eq_true_eq]
    constructor <;> intro h <;> omega

private theorem sv_has_tls13_loop_iff (m : Nat) :
    ∀ (buf : List Int) (p end_v : Int),
      0 ≤ p → p ≤ end_v → end_v ≤ aU8VecLenTyped buf → end_v - p ≤ 2 * (m : Int) →
      (tls13_checked_sv_has_tls13_loop_typed buf p end_v (m : Int) (by omega) = true ↔
        Tls13SvHasTls13 buf p end_v) := by
  induction m with
  | zero =>
    intro buf p end_v hp0 hpe he hfuel
    rw [tls13_checked_sv_has_tls13_loop_typed]
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    constructor
    · intro h; cases h
    · rintro ⟨k, hk0, hk2, _⟩; omega
  | succ m ih =>
    intro buf p end_v hp0 hpe he hfuel
    rw [tls13_checked_sv_has_tls13_loop_typed]
    simp only [show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte]
    by_cases hge : p ≥ end_v
    · simp only [hge, ↓reduceDIte]
      constructor
      · intro h; cases h
      · rintro ⟨k, hk0, hk2, _⟩; omega
    · simp only [hge, ↓reduceDIte]
      by_cases h2 : p + 2 > end_v
      · simp only [h2, ↓reduceDIte]
        constructor
        · intro h; cases h
        · rintro ⟨k, hk0, hk2, _⟩; omega
      · simp only [h2, ↓reduceDIte]
        rw [get_u16be_eq buf p hp0 (by omega)]
        by_cases heq : aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = 772
        · simp only [heq, ↓reduceDIte]
          exact ⟨fun _ => ⟨0, by omega, by omega, by simpa using heq⟩, fun _ => trivial⟩
        · simp only [heq, ↓reduceDIte, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
          rw [ih buf (p + 2) end_v (by omega) (by omega) he (by omega)]
          constructor
          · rintro ⟨k, hk0, hk2, hv⟩
            refine ⟨k + 1, by omega, by omega, ?_⟩
            simpa only [show p + 2 * (k + 1) = p + 2 + 2 * k by omega,
                        show p + 2 * (k + 1) + 1 = p + 2 + 2 * k + 1 by omega] using hv
          · rintro ⟨k, hk0, hk2, hv⟩
            by_cases hkzero : k = 0
            · subst hkzero; simp only [Int.mul_zero, Int.add_zero] at hv; exact False.elim (heq hv)
            · refine ⟨k - 1, by omega, by omega, ?_⟩
              simpa only [show p + 2 + 2 * (k - 1) = p + 2 * k by omega,
                          show p + 2 + 2 * (k - 1) + 1 = p + 2 * k + 1 by omega] using hv

theorem tls13_validate_supported_versions_iff (buf : List Int) (dstart dend ctx : Int) :
    tls13_checked_tls13_validate_supported_versions_typed buf dstart dend ctx = true ↔
      (0 ≤ dstart ∧ dstart ≤ dend ∧ dend ≤ aU8VecLenTyped buf ∧
       if ctx = 1 then
         dstart + 1 ≤ dend ∧
         let llen := aU8VecRefTyped buf dstart
         2 ≤ llen ∧ llen ≤ 254 ∧ llen % 2 = 0 ∧ dstart + 1 + llen = dend ∧
         Tls13SvHasTls13 buf (dstart + 1) dend
       else if ctx = 2 ∨ ctx = 3 then
         dend - dstart = 2 ∧ aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1) = 772
       else False) := by
  unfold tls13_checked_tls13_validate_supported_versions_typed; dsimp only
  by_cases hbad : dstart < 0 ∨ dend < 0 ∨ dstart > dend ∨ dend > aU8VecLenTyped buf
  · have hc : ((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
               (decide (dend > aU8VecLenTyped buf))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte]; constructor <;> intro h <;> (try cases h) <;> omega
  · have hc : ((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
               (decide (dend > aU8VecLenTyped buf))) = false := by
      cases h : ((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
                 (decide (dend > aU8VecLenTyped buf)))
      · rfl
      · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    by_cases hc1 : ctx = 1
    · subst hc1; simp only [↓reduceDIte, ↓reduceIte]
      by_cases h1 : dend - dstart < 1
      · simp only [h1, ↓reduceDIte]; constructor <;> intro h <;> (try cases h) <;> omega
      · simp only [h1, ↓reduceDIte]
        have hll_eq := get_u8_eq buf dstart (by omega) (by omega)
        have hlb := get_u8_bounds buf dstart
        constructor
        · intro h
          repeat (split at h <;> (try cases h))
          rename_i hge2 hle254 hmod heq
          have hln : ((tls13_checked_get_u8_typed buf dstart).toNat : Int) = tls13_checked_get_u8_typed buf dstart := by omega
          have hsv := (sv_has_tls13_loop_iff (tls13_checked_get_u8_typed buf dstart).toNat buf (dstart + 1) dend
            (by omega) (by omega) (by omega) (by omega)).1 (by simpa only [hln] using h)
          rw [fmod_pos_eq _ 2 (by omega)] at hmod
          rw [← hll_eq]
          exact ⟨by omega, by omega, by omega, by omega, hge2, hle254, hmod, heq, hsv⟩
        · rintro ⟨_, _, _, _, hge2, hle254, hmod, heq, hsv⟩
          rw [← hll_eq] at hge2 hle254 hmod heq
          have hmod' : Int.fmod (tls13_checked_get_u8_typed buf dstart) 2 = 0 := by
            rw [fmod_pos_eq _ 2 (by omega)]; exact hmod
          simp only [hge2, hle254, hmod', heq, ↓reduceDIte]
          have hln : ((tls13_checked_get_u8_typed buf dstart).toNat : Int) = tls13_checked_get_u8_typed buf dstart := by omega
          have hres := (sv_has_tls13_loop_iff (tls13_checked_get_u8_typed buf dstart).toNat buf (dstart + 1) dend
            (by omega) (by omega) (by omega) (by omega)).2 hsv
          simpa only [hln] using hres
    · simp only [hc1, ↓reduceDIte, ↓reduceIte]
      by_cases hc23 : ctx = 2 ∨ ctx = 3
      · have hor : ((decide (ctx = 2)) || (decide (ctx = 3))) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hc23
        simp only [hor, hc23, ↓reduceDIte, ↓reduceIte]
        by_cases hd2 : dend - dstart = 2
        · simp only [hd2, ↓reduceDIte, decide_eq_true_eq]
          rw [get_u16be_eq buf dstart (by omega) (by omega)]
          exact ⟨fun hv => ⟨by omega, by omega, by omega, trivial, hv⟩, fun h => h.2.2.2.2⟩
        · simp only [hd2, ↓reduceDIte]
          exact ⟨(fun h => by cases h), (fun h => False.elim h.2.2.2.1)⟩
      · have hor : ((decide (ctx = 2)) || (decide (ctx = 3))) = false := by
          cases h : ((decide (ctx = 2)) || (decide (ctx = 3)))
          · rfl
          · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; exact False.elim (hc23 h)
        simp only [hor, Bool.false_eq_true, hc23, ↓reduceDIte, ↓reduceIte]
        exact ⟨(fun h => by cases h), (fun h => False.elim h.2.2.2)⟩

/-- Every non-zero word in slice `[base .. base + 1093)` is covered by some key in `ks`. -/
def SeenCovered (st : List Int) (base : Int) (ks : List Int) : Prop :=
  2187 ≤ aI64VecLenTyped st ∧ 1 ≤ base ∧ base + 1093 ≤ 2187 ∧
  ∀ j, base ≤ j → j < base + 1093 → aI64VecRefTyped st j ≠ 0 →
    ∃ k ∈ ks, 0 ≤ k ∧ k ≤ 65535 ∧ j = base + k / 60

/-- Correspondence between a 1093-word bitset slice at `base` and a mathematical list of seen keys. -/
def SliceMatches (st : List Int) (base : Int) (seen : List Int) : Prop :=
  SliceWordsU60 st base ∧ SeenCovered st base seen ∧
  ∀ e, 0 ≤ e → e ≤ 65535 → (tls13_checked_bitset_has_p_typed st base e = true ↔ e ∈ seen)

/-- Parsed prefix of KeyShareEntry headers in `buf[p..stop)` whose named groups form `gs`. -/
inductive KsChain (buf : List Int) : Int → Int → List Int → Prop where
  | nil (p : Int) : KsChain buf p p []
  | cons (p grp kxlen stop : Int) (gs : List Int) :
      0 ≤ p → p + 4 + kxlen ≤ stop → stop ≤ aU8VecLenTyped buf →
      aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = grp →
      aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3) = kxlen →
      0 ≤ kxlen →
      KsChain buf (p + 4 + kxlen) stop gs →
      KsChain buf p stop (grp :: gs)

private theorem KsChain.le {buf : List Int} {p stop : Int} {gs : List Int}
    (h : KsChain buf p stop gs) : p ≤ stop := by
  induction h with
  | nil _ => omega
  | cons _ _ _ _ _ _ _ _ _ _ _ _ ih => omega

private theorem KsChain.snoc {buf : List Int} {pstart p nxt grp kxlen : Int} {gs : List Int}
    (hc : KsChain buf pstart p gs) (hp0 : 0 ≤ p) (hfit : p + 4 + kxlen ≤ nxt)
    (hn : nxt ≤ aU8VecLenTyped buf)
    (hg : aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = grp)
    (hkx : aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3) = kxlen)
    (hkx0 : 0 ≤ kxlen) (heq : p + 4 + kxlen = nxt) :
    KsChain buf pstart nxt (gs ++ [grp]) := by
  induction hc with
  | nil q =>
    exact KsChain.cons q grp kxlen nxt [] hp0 hfit hn hg hkx hkx0 (by rw [heq]; exact KsChain.nil nxt)
  | cons q g l s rest hq0 hqfit hs hg' hkx' hl0 hrest ih =>
    have hsle := hrest.le
    exact KsChain.cons q g l nxt (rest ++ [grp]) hq0 (by omega) hn hg' hkx' hl0
      (ih hp0 hfit hg hkx heq)

private theorem key_share_ch_reset_loop_clears {buf : List Int} {p stop : Int} {gs : List Int}
    (hc : KsChain buf p stop gs) :
    ∀ (m : Nat) (st : List Int), stop - p ≤ (m : Int) →
      SeenCovered st 1094 gs →
      let st' := tls13_checked_key_share_ch_reset_loop_typed buf p stop st (m : Int) (by omega)
      aI64VecLenTyped st' = aI64VecLenTyped st ∧
      (∀ j, 0 ≤ j → j < 1094 → aI64VecRefTyped st' j = aI64VecRefTyped st j) ∧
      (∀ j, 1094 ≤ j → j < 2187 → aI64VecRefTyped st' j = 0) := by
  induction hc with
  | nil p =>
    intro m st hm hcov; dsimp only
    have hst : tls13_checked_key_share_ch_reset_loop_typed buf p p st (m : Int) (by omega) = st := by
      rw [tls13_checked_key_share_ch_reset_loop_typed]
      by_cases hm0 : (m : Int) ≤ 0
      · simp only [hm0, ↓reduceDIte]
      · simp only [hm0, show p ≥ p by omega, ↓reduceDIte]
    rw [hst]
    refine ⟨rfl, fun _ _ _ => rfl, fun j hj0 hj1 => ?_⟩
    by_cases hz : aI64VecRefTyped st j = 0
    · exact hz
    · obtain ⟨k, hmem, _⟩ := hcov.2.2.2 j hj0 hj1 hz; cases hmem
  | cons p grp kxlen stop rest hp0 hfit hstop hgrp hkx hkx0 hrest ih =>
    intro m st hm hcov; dsimp only
    have hmpos : 1 ≤ m := by omega
    obtain ⟨m', rfl⟩ : ∃ m', m = m' + 1 := ⟨m - 1, by omega⟩
    rw [tls13_checked_key_share_ch_reset_loop_typed]
    simp only [show ¬ (((m' + 1 : Nat) : Int) ≤ 0) by omega, show ¬ (p ≥ stop) by omega,
               show ¬ (p + 4 > stop) by omega, ↓reduceDIte,
               show ((m' + 1 : Nat) : Int) - 1 = (m' : Int) by omega]
    rw [get_u16be_eq buf p hp0 (by omega), get_u16be_eq buf (p + 2) (by omega) (by omega),
        show p + 2 + 1 = p + 3 by omega, hgrp, hkx]
    simp only [show ¬ (p + 4 + kxlen > stop) by omega, ↓reduceDIte]
    have hb0 := u8Ref_bounds buf p; have hb1 := u8Ref_bounds buf (p + 1)
    have hgr : 0 ≤ grp ∧ grp ≤ 65535 := by omega
    have hrst := bitset_reset_word_props st 1094 grp hcov.1 (by omega) (by omega) hgr
    let st1 := tls13_checked_bitset_reset_word_typed st 1094 grp
    have hcov1 : SeenCovered st1 1094 rest := by
      refine ⟨by rw [hrst.1]; exact hcov.1, by omega, by omega, fun j hj0 hj1 hnz => ?_⟩
      by_cases hjg : j = 1094 + grp / 60
      · rw [hjg] at hnz; exact False.elim (hnz hrst.2.1)
      · rw [hrst.2.2 j (by omega) hjg] at hnz
        obtain ⟨k, hmem, hk0, hk1, hjk⟩ := hcov.2.2.2 j hj0 hj1 hnz
        rcases List.mem_cons.1 hmem with rfl | hmem'
        · exact False.elim (hjg hjk)
        · exact ⟨k, hmem', hk0, hk1, hjk⟩
    have hrec := ih m' st1 (by omega) hcov1
    refine ⟨hrec.1.trans hrst.1, fun j hj0 hj1 => ?_, hrec.2.2⟩
    rw [hrec.2.1 j hj0 hj1, hrst.2.2 j hj0 (by omega)]

private theorem key_share_ch_reset_clears {buf : List Int} {pstart stop : Int} {gs : List Int}
    (hc : KsChain buf pstart stop gs) (st : List Int) (hcov : SeenCovered st 1094 gs) :
    let st' := tls13_checked_key_share_ch_reset_typed buf pstart stop st
    aI64VecLenTyped st' = aI64VecLenTyped st ∧
    (∀ j, 0 ≤ j → j < 1094 → aI64VecRefTyped st' j = aI64VecRefTyped st j) ∧
    (∀ j, 1094 ≤ j → j < 2187 → aI64VecRefTyped st' j = 0) := by
  dsimp only; unfold tls13_checked_key_share_ch_reset_typed
  have hle := hc.le
  by_cases hgt : stop > pstart
  · simp only [hgt, ↓reduceDIte]
    have hm : ((stop - pstart).toNat : Int) = stop - pstart := by omega
    simpa only [hm] using key_share_ch_reset_loop_clears hc (stop - pstart).toNat st (by omega) hcov
  · simp only [hgt, ↓reduceDIte]
    have heq : stop = pstart := by omega
    subst heq
    have hnil : gs = [] := by
      cases hc with
      | nil _ => rfl
      | cons _ _ _ _ _ _ _ _ _ _ _ hrest => have := hrest.le; omega
    subst hnil
    refine ⟨trivial, fun _ _ _ => trivial, fun j hj0 hj1 => ?_⟩
    by_cases hz : aI64VecRefTyped st j = 0
    · exact hz
    · obtain ⟨_, hmem, _⟩ := hcov.2.2.2 j hj0 hj1 hz; cases hmem

private theorem key_share_ch_loop_sound (m : Nat) :
    ∀ (buf : List Int) (pstart p end_v : Int) (st : List Int) (gs : List Int),
      0 ≤ pstart → pstart ≤ p → p ≤ end_v → end_v ≤ aU8VecLenTyped buf →
      KsChain buf pstart p gs →
      SliceMatches st 1094 gs →
      let st' := tls13_checked_key_share_ch_loop_typed buf pstart p end_v st (m : Int) (by omega)
      aI64VecLenTyped st' = aI64VecLenTyped st ∧
      (∀ j, 1 ≤ j → j < 1094 → aI64VecRefTyped st' j = aI64VecRefTyped st j) ∧
      (∀ j, 1094 ≤ j → j < 2187 → aI64VecRefTyped st' j = 0) ∧
      (tls13_checked_tls13_seen_rc_typed st' = 1 ∨ tls13_checked_tls13_seen_rc_typed st' = 0) ∧
      (tls13_checked_tls13_seen_rc_typed st' = 1 → Tls13ValidKeyShareChEntries buf p end_v gs) := by
  induction m with
  | zero =>
    intro buf pstart p end_v st gs hps0 hpsp hpe he hc hsm; dsimp only
    rw [tls13_checked_key_share_ch_loop_typed]
    have hcl := key_share_ch_reset_clears hc st hsm.2.1
    by_cases hdone : p = end_v
    · subst hdone; simp only [↓reduceDIte]
      have hrc := st_set_rc_props (tls13_checked_key_share_ch_reset_typed buf pstart p st) 1
      refine ⟨hrc.1.trans hcl.1, fun j hj0 hj1 => ?_, fun j hj0 hj1 => ?_,
              Or.inl (hrc.2.1 (by rw [hcl.1]; have := hsm.1.1; omega)),
              fun _ => Tls13ValidKeyShareChEntries.nil p gs⟩
      · rw [hrc.2.2.2 j hj0, hcl.2.1 j (by omega) hj1]
      · rw [hrc.2.2.2 j (by omega), hcl.2.2 j hj0 hj1]
    · simp only [hdone, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
      have hrc := st_set_rc_props (tls13_checked_key_share_ch_reset_typed buf pstart p st) 0
      have hrc0 := hrc.2.1 (by rw [hcl.1]; have := hsm.1.1; omega)
      refine ⟨hrc.1.trans hcl.1, fun j hj0 hj1 => ?_, fun j hj0 hj1 => ?_, Or.inr hrc0, fun h => by omega⟩
      · rw [hrc.2.2.2 j hj0, hcl.2.1 j (by omega) hj1]
      · rw [hrc.2.2.2 j (by omega), hcl.2.2 j hj0 hj1]
  | succ m ih =>
    intro buf pstart p end_v st gs hps0 hpsp hpe he hc hsm; dsimp only
    rw [tls13_checked_key_share_ch_loop_typed]
    have hcl := key_share_ch_reset_clears hc st hsm.2.1
    by_cases hdone : p = end_v
    · subst hdone; simp only [↓reduceDIte]
      have hrc := st_set_rc_props (tls13_checked_key_share_ch_reset_typed buf pstart p st) 1
      refine ⟨hrc.1.trans hcl.1, fun j hj0 hj1 => ?_, fun j hj0 hj1 => ?_,
              Or.inl (hrc.2.1 (by rw [hcl.1]; have := hsm.1.1; omega)),
              fun _ => Tls13ValidKeyShareChEntries.nil p gs⟩
      · rw [hrc.2.2.2 j hj0, hcl.2.1 j (by omega) hj1]
      · rw [hrc.2.2.2 j (by omega), hcl.2.2 j hj0 hj1]
    · simp only [hdone, show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte]
      by_cases h4 : p + 4 > end_v
      · simp only [h4, ↓reduceDIte]
        have hrc := st_set_rc_props (tls13_checked_key_share_ch_reset_typed buf pstart p st) 0
        have hrc0 := hrc.2.1 (by rw [hcl.1]; have := hsm.1.1; omega)
        refine ⟨hrc.1.trans hcl.1, fun j hj0 hj1 => ?_, fun j hj0 hj1 => ?_, Or.inr hrc0, fun h => by omega⟩
        · rw [hrc.2.2.2 j hj0, hcl.2.1 j (by omega) hj1]
        · rw [hrc.2.2.2 j (by omega), hcl.2.2 j hj0 hj1]
      · simp only [h4, ↓reduceDIte]
        rw [get_u16be_eq buf p (by omega) (by omega), get_u16be_eq buf (p + 2) (by omega) (by omega),
            show p + 2 + 1 = p + 3 by omega]
        have hb0 := u8Ref_bounds buf p; have hb1 := u8Ref_bounds buf (p + 1)
        have hb2 := u8Ref_bounds buf (p + 2); have hb3 := u8Ref_bounds buf (p + 3)
        generalize hgr : aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = grp
        generalize hkx : aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3) = kxlen
        have hgr_rng : 0 ≤ grp ∧ grp ≤ 65535 := by omega
        by_cases hbad : kxlen < 1 ∨ p + 4 + kxlen > end_v ∨ tls13_checked_bitset_has_p_typed st 1094 grp = true
        · have hbc : (if _h : kxlen < 1 then true
                      else if _h : p + 4 + kxlen > end_v then true
                      else tls13_checked_bitset_has_p_typed st 1094 grp) = true := by
            rcases hbad with h1 | h2 | h3
            · simp only [h1, ↓reduceDIte]
            · by_cases h1 : kxlen < 1 <;> simp only [h1, h2, ↓reduceDIte]
            · by_cases h1 : kxlen < 1
              · simp only [h1, ↓reduceDIte]
              · by_cases h2 : p + 4 + kxlen > end_v <;> simp only [h1, h2, h3, ↓reduceDIte]
          simp only [hbc, ↓reduceDIte]
          have hrc := st_set_rc_props (tls13_checked_key_share_ch_reset_typed buf pstart p st) 0
          have hrc0 := hrc.2.1 (by rw [hcl.1]; have := hsm.1.1; omega)
          refine ⟨hrc.1.trans hcl.1, fun j hj0 hj1 => ?_, fun j hj0 hj1 => ?_, Or.inr hrc0, fun h => by omega⟩
          · rw [hrc.2.2.2 j hj0, hcl.2.1 j (by omega) hj1]
          · rw [hrc.2.2.2 j (by omega), hcl.2.2 j hj0 hj1]
        · have hbc : (if _h : kxlen < 1 then true
                      else if _h : p + 4 + kxlen > end_v then true
                      else tls13_checked_bitset_has_p_typed st 1094 grp) = false := by
            have h1 : ¬ (kxlen < 1) := fun h => hbad (Or.inl h)
            have h2 : ¬ (p + 4 + kxlen > end_v) := fun h => hbad (Or.inr (Or.inl h))
            have h3 : tls13_checked_bitset_has_p_typed st 1094 grp = false := by
              cases h : tls13_checked_bitset_has_p_typed st 1094 grp
              · rfl
              · exact False.elim (hbad (Or.inr (Or.inr h)))
            simp only [h1, h2, h3, ↓reduceDIte]
          simp only [hbc, Bool.false_eq_true, ↓reduceDIte,
                     show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
          have hnotmem : ¬ (grp ∈ gs) := fun hm => hbad (Or.inr (Or.inr ((hsm.2.2 grp hgr_rng.1 hgr_rng.2).2 hm)))
          have hset := bitset_set_props st 1094 grp hsm.1 hgr_rng
          let st1 := tls13_checked_bitset_set_typed st 1094 grp
          have hc' : KsChain buf pstart (p + 4 + kxlen) (gs ++ [grp]) :=
            hc.snoc (by omega) (by omega) (by omega) hgr hkx (by omega) rfl
          have hsm' : SliceMatches st1 1094 (gs ++ [grp]) := by
            refine ⟨hset.1, ⟨by rw [hset.2.1]; exact hsm.1.1, by omega, by omega, fun j hj0 hj1 hnz => ?_⟩,
                    fun e he0 he1 => ?_⟩
            · by_cases hjg : j = 1094 + grp / 60
              · exact ⟨grp, List.mem_append_right gs (List.mem_singleton_self grp), hgr_rng.1, hgr_rng.2, hjg⟩
              · rw [hset.2.2.2.2 j (by omega) hjg] at hnz
                obtain ⟨k, hkmem, hk0, hk1, hjk⟩ := hsm.2.1.2.2.2 j hj0 hj1 hnz
                exact ⟨k, List.mem_append_left [grp] hkmem, hk0, hk1, hjk⟩
            · by_cases heg : e = grp
              · subst heg; simp [st1, hset.2.2.1]
              · rw [hset.2.2.2.1 e he0 he1 heg, hsm.2.2 e he0 he1]
                simp [heg]
          have hrec := ih buf pstart (p + 4 + kxlen) end_v st1 (gs ++ [grp]) hps0 (by omega) (by omega) he hc' hsm'
          refine ⟨hrec.1.trans hset.2.1, fun j hj0 hj1 => ?_, hrec.2.2.1, hrec.2.2.2.1, fun h1 => ?_⟩
          · rw [hrec.2.1 j hj0 hj1, hset.2.2.2.2 j (by omega) (by omega)]
          · have htail := hrec.2.2.2.2 h1
            have hperm : ∀ p' e' (s1 s2 : List Int), (∀ x, x ∈ s1 ↔ x ∈ s2) →
                Tls13ValidKeyShareChEntries buf p' e' s1 → Tls13ValidKeyShareChEntries buf p' e' s2 := by
              intro p' e' s1 s2 heqv ht
              induction ht generalizing s2 with
              | nil q _ => exact Tls13ValidKeyShareChEntries.nil q s2
              | cons q g l e'' s1' hq0 hqf he' hg' hl' hl1 hnm hrest iht =>
                refine Tls13ValidKeyShareChEntries.cons q g l e'' s2 hq0 hqf he' hg' hl' hl1
                  (fun hm => hnm ((heqv g).2 hm)) (iht (g :: s2) (fun x => by simp [heqv x]))
            exact Tls13ValidKeyShareChEntries.cons p grp kxlen end_v gs (by omega) (by omega) he hgr hkx (by omega)
              hnotmem (hperm (p + 4 + kxlen) end_v (gs ++ [grp]) (grp :: gs) (fun x => by simp [or_comm]) htail)

theorem tls13_validate_key_share_ch_into_sound (buf : List Int) (dstart dend : Int) (st : List Int)
    (hlen : 2187 ≤ aI64VecLenTyped st)
    (hgz : ∀ j, 1094 ≤ j → j < 2187 → aI64VecRefTyped st j = 0) :
    let st' := tls13_checked_validate_key_share_ch_into_typed buf dstart dend st
    aI64VecLenTyped st' = aI64VecLenTyped st ∧
    (∀ j, 1 ≤ j → j < 1094 → aI64VecRefTyped st' j = aI64VecRefTyped st j) ∧
    (∀ j, 1094 ≤ j → j < 2187 → aI64VecRefTyped st' j = 0) ∧
    (tls13_checked_tls13_seen_rc_typed st' = 1 →
      0 ≤ dstart ∧ dstart + 2 ≤ dend ∧ dend ≤ aU8VecLenTyped buf ∧
      dstart + 2 + (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1)) = dend ∧
      Tls13ValidKeyShareChEntries buf (dstart + 2) dend []) := by
  dsimp only; unfold tls13_checked_validate_key_share_ch_into_typed; dsimp only
  by_cases hbad : dstart < 0 ∨ dend < 0 ∨ dstart > dend ∨ dend > aU8VecLenTyped buf ∨ dend - dstart < 2
  · have hc : (((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
                (decide (dend > aU8VecLenTyped buf))) || (decide (dend - dstart < 2))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte]
    have hrc := st_set_rc_props st 0
    have h0 := hrc.2.1 (by omega)
    exact ⟨hrc.1, fun j hj0 _ => hrc.2.2.2 j hj0, fun j hj0 hj1 => by rw [hrc.2.2.2 j (by omega)]; exact hgz j hj0 hj1,
           fun h => by omega⟩
  · have hc : (((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
                (decide (dend > aU8VecLenTyped buf))) || (decide (dend - dstart < 2))) = false := by
      cases h : (((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
                  (decide (dend > aU8VecLenTyped buf))) || (decide (dend - dstart < 2)))
      · rfl
      · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
    simp only [hc, Bool.false_eq_true, show ¬ (aI64VecLenTyped st < 2187) by omega, ↓reduceDIte]
    have hl_eq := get_u16be_eq buf dstart (by omega) (by omega)
    have hlb := get_u16be_bounds buf dstart
    by_cases heq : dstart + 2 + tls13_checked_get_u16be_typed buf dstart = dend
    · simp only [heq, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      by_cases hll0 : tls13_checked_get_u16be_typed buf dstart = 0
      · simp only [hll0, ↓reduceDIte]
        have hrc := st_set_rc_props st 1
        refine ⟨hrc.1, fun j hj0 _ => hrc.2.2.2 j hj0,
                fun j hj0 hj1 => by rw [hrc.2.2.2 j (by omega)]; exact hgz j hj0 hj1,
                fun _ => ⟨by omega, by omega, by omega, by rw [← hl_eq]; exact heq,
                  by rw [show dend = dstart + 2 by omega]; exact Tls13ValidKeyShareChEntries.nil _ []⟩⟩
      · simp only [hll0, ↓reduceDIte]
        have hsm0 : SliceMatches st 1094 [] := by
          refine ⟨⟨hlen, by omega, by omega, fun i hi0 hi1 => by rw [hgz i hi0 hi1]; omega⟩,
                  ⟨hlen, by omega, by omega, fun j hj0 hj1 hnz => False.elim (hnz (hgz j hj0 hj1))⟩,
                  fun e he0 he1 => ?_⟩
          rw [bitset_has_eval st 1094 e ⟨hlen, by omega, by omega, fun i hi0 hi1 => by rw [hgz i hi0 hi1]; omega⟩ he0 he1]
          rw [hgz (1094 + e / 60) (by omega) (by omega)]; simp
        have hln : ((tls13_checked_get_u16be_typed buf dstart).toNat : Int) = tls13_checked_get_u16be_typed buf dstart := by omega
        have hlp := key_share_ch_loop_sound (tls13_checked_get_u16be_typed buf dstart).toNat buf (dstart + 2) (dstart + 2) dend st []
          (by omega) (by omega) (by omega) (by omega) (KsChain.nil _) hsm0
        simp only [hln] at hlp
        exact ⟨hlp.1, hlp.2.1, hlp.2.2.1, fun h1 => ⟨by omega, by omega, by omega, by rw [← hl_eq]; exact heq, hlp.2.2.2.2 h1⟩⟩
    · simp only [show (!decide (dstart + 2 + tls13_checked_get_u16be_typed buf dstart = dend)) = true by
                   simp only [heq, decide_false, Bool.not_false], ↓reduceDIte]
      have hrc := st_set_rc_props st 0
      have h0 := hrc.2.1 (by omega)
      exact ⟨hrc.1, fun j hj0 _ => hrc.2.2.2 j hj0, fun j hj0 hj1 => by rw [hrc.2.2.2 j (by omega)]; exact hgz j hj0 hj1,
             fun h => by omega⟩

theorem tls13_validate_key_share_sound (buf : List Int) (dstart dend ctx : Int) :
    tls13_checked_tls13_validate_key_share_typed buf dstart dend ctx = true →
    0 ≤ dstart ∧ dstart ≤ dend ∧ dend ≤ aU8VecLenTyped buf ∧
      (if ctx = 1 then
         dstart + 2 ≤ dend ∧
         dstart + 2 + (aU8VecRefTyped buf dstart * 256 + aU8VecRefTyped buf (dstart + 1)) = dend ∧
         Tls13ValidKeyShareChEntries buf (dstart + 2) dend []
       else if ctx = 2 then
         dend - dstart ≥ 5 ∧
         1 ≤ aU8VecRefTyped buf (dstart + 2) * 256 + aU8VecRefTyped buf (dstart + 3) ∧
         dstart + 4 + (aU8VecRefTyped buf (dstart + 2) * 256 + aU8VecRefTyped buf (dstart + 3)) = dend
       else if ctx = 3 then
         dend - dstart = 2
       else False) := by
  intro hok
  unfold tls13_checked_tls13_validate_key_share_typed at hok; dsimp only at hok
  by_cases hbad : dstart < 0 ∨ dend < 0 ∨ dstart > dend ∨ dend > aU8VecLenTyped buf
  · have hc : ((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
               (decide (dend > aU8VecLenTyped buf))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte] at hok; cases hok
  · have hc : ((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
               (decide (dend > aU8VecLenTyped buf))) = false := by
      cases h : ((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
                 (decide (dend > aU8VecLenTyped buf)))
      · rfl
      · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte] at hok
    by_cases hc1 : ctx = 1
    · subst hc1; simp only [↓reduceDIte, ↓reduceIte] at hok ⊢
      by_cases h2 : dend - dstart < 2
      · simp only [h2, ↓reduceDIte] at hok; cases hok
      · simp only [h2, ↓reduceDIte] at hok
        have hl_eq := get_u16be_eq buf dstart (by omega) (by omega)
        by_cases heq : dstart + 2 + tls13_checked_get_u16be_typed buf dstart = dend
        · simp only [heq, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok
          by_cases h0 : tls13_checked_get_u16be_typed buf dstart = 0
          · rw [hl_eq] at heq h0
            exact ⟨by omega, by omega, by omega, by omega, heq,
                   by rw [show dend = dstart + 2 by omega]; exact Tls13ValidKeyShareChEntries.nil _ []⟩
          · simp only [h0, ↓reduceDIte, decide_eq_true_eq] at hok
            have hmk := tls13_seen_make_empty
            have hs := tls13_validate_key_share_ch_into_sound buf dstart dend tls13_checked_tls13_seen_make_typed
              hmk.1.1 (fun j hj0 hj1 => hmk.1.2 j (by omega) hj1)
            have hok' := hs.2.2.2 hok
            exact ⟨hok'.1, by omega, hok'.2.2.1, hok'.2.1, hok'.2.2.2.1, hok'.2.2.2.2⟩
        · simp only [show (!decide (dstart + 2 + tls13_checked_get_u16be_typed buf dstart = dend)) = true by
                       simp only [heq, decide_false, Bool.not_false], ↓reduceDIte] at hok; cases hok
    · simp only [hc1, ↓reduceDIte, ↓reduceIte] at hok ⊢
      by_cases hc2 : ctx = 2
      · subst hc2; simp only [↓reduceDIte, ↓reduceIte] at hok ⊢
        by_cases h5 : dend - dstart < 5
        · simp only [h5, ↓reduceDIte] at hok; cases hok
        · simp only [h5, ↓reduceDIte, Bool.and_eq_true, decide_eq_true_eq] at hok
          rw [get_u16be_eq buf (dstart + 2) (by omega) (by omega), show dstart + 2 + 1 = dstart + 3 by omega] at hok
          exact ⟨by omega, by omega, by omega, by omega, hok.1, hok.2⟩
      · simp only [hc2, ↓reduceDIte, ↓reduceIte] at hok ⊢
        by_cases hc3 : ctx = 3
        · subst hc3; simp only [↓reduceDIte, ↓reduceIte, decide_eq_true_eq] at hok ⊢
          exact ⟨by omega, by omega, by omega, hok⟩
        · simp only [hc3, ↓reduceDIte, ↓reduceIte] at hok ⊢; cases hok

theorem tls13_ext_allowed_in_ctx_iff (etype ctx : Int) :
    tls13_checked_tls13_ext_allowed_in_ctx_p_typed etype ctx = true ↔
      Tls13ExtAllowedInCtx etype ctx := by
  unfold tls13_checked_tls13_ext_allowed_in_ctx_p_typed Tls13ExtAllowedInCtx
  by_cases hb : etype < 0 ∨ etype > 65535 ∨ ctx < 1 ∨ ctx > 6
  · have hc : ((((decide (etype < 0)) || (decide (etype > 65535))) || (decide (ctx < 1))) ||
               (decide (ctx > 6))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte]; constructor <;> intro h <;> (try cases h) <;> omega
  · have hc : ((((decide (etype < 0)) || (decide (etype > 65535))) || (decide (ctx < 1))) ||
               (decide (ctx > 6))) = false := by
      cases h : ((((decide (etype < 0)) || (decide (etype > 65535))) || (decide (ctx < 1))) ||
                 (decide (ctx > 6)))
      · rfl
      · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    have hpre : 0 ≤ etype ∧ etype ≤ 65535 ∧ 1 ≤ ctx ∧ ctx ≤ 6 := by omega
    by_cases h14 : etype = 0 ∨ etype = 1 ∨ etype = 10 ∨ etype = 14 ∨
                   etype = 15 ∨ etype = 16 ∨ etype = 19 ∨ etype = 20
    · have hb14 : ((((((((decide (etype = 0)) || (decide (etype = 1))) || (decide (etype = 10))) ||
                      (decide (etype = 14))) || (decide (etype = 15))) || (decide (etype = 16))) ||
                    (decide (etype = 19))) || (decide (etype = 20))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [hb14, h14, ↓reduceDIte, ↓reduceIte, Bool.or_eq_true, decide_eq_true_eq]
      exact ⟨fun h => ⟨hpre.1, hpre.2.1, hpre.2.2.1, hpre.2.2.2, h⟩, fun h => h.2.2.2.2⟩
    · have hb14 : ((((((((decide (etype = 0)) || (decide (etype = 1))) || (decide (etype = 10))) ||
                      (decide (etype = 14))) || (decide (etype = 15))) || (decide (etype = 16))) ||
                    (decide (etype = 19))) || (decide (etype = 20))) = false := by
        cases h : ((((((((decide (etype = 0)) || (decide (etype = 1))) || (decide (etype = 10))) ||
                      (decide (etype = 14))) || (decide (etype = 15))) || (decide (etype = 16))) ||
                    (decide (etype = 19))) || (decide (etype = 20)))
        · rfl
        · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
      simp only [hb14, Bool.false_eq_true, h14, ↓reduceDIte, ↓reduceIte]
      by_cases h16 : etype = 5 ∨ etype = 18
      · have hb16 : ((decide (etype = 5)) || (decide (etype = 18))) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h16
        simp only [hb16, h16, ↓reduceDIte, ↓reduceIte, Bool.or_eq_true, decide_eq_true_eq]
        exact ⟨fun h => ⟨hpre.1, hpre.2.1, hpre.2.2.1, hpre.2.2.2, h⟩, fun h => h.2.2.2.2⟩
      · have hb16 : ((decide (etype = 5)) || (decide (etype = 18))) = false := by
          cases h : ((decide (etype = 5)) || (decide (etype = 18)))
          · rfl
          · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; exact False.elim (h16 h)
        simp only [hb16, Bool.false_eq_true, h16, ↓reduceDIte, ↓reduceIte]
        by_cases h1 : etype = 13 ∨ etype = 21 ∨ etype = 45 ∨ etype = 47 ∨ etype = 49 ∨ etype = 50
        · have hb1 : ((((((decide (etype = 13)) || (decide (etype = 21))) || (decide (etype = 45))) ||
                        (decide (etype = 47))) || (decide (etype = 49))) || (decide (etype = 50))) = true := by
            simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
          simp only [hb1, h1, ↓reduceDIte, ↓reduceIte, decide_eq_true_eq]
          exact ⟨fun h => ⟨hpre.1, hpre.2.1, hpre.2.2.1, hpre.2.2.2, h⟩, fun h => h.2.2.2.2⟩
        · have hb1 : ((((((decide (etype = 13)) || (decide (etype = 21))) || (decide (etype = 45))) ||
                        (decide (etype = 47))) || (decide (etype = 49))) || (decide (etype = 50))) = false := by
            cases h : ((((((decide (etype = 13)) || (decide (etype = 21))) || (decide (etype = 45))) ||
                        (decide (etype = 47))) || (decide (etype = 49))) || (decide (etype = 50)))
            · rfl
            · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
          simp only [hb1, Bool.false_eq_true, h1, ↓reduceDIte, ↓reduceIte]
          by_cases h41 : etype = 41
          · simp only [h41, ↓reduceDIte, ↓reduceIte, Bool.or_eq_true, decide_eq_true_eq]
            exact ⟨fun h => ⟨by omega, by omega, hpre.2.2.1, hpre.2.2.2, h⟩, fun h => h.2.2.2.2⟩
          · simp only [h41, ↓reduceDIte, ↓reduceIte]
            by_cases h42 : etype = 42
            · simp only [h42, ↓reduceDIte, ↓reduceIte, Bool.or_eq_true, decide_eq_true_eq]
              exact ⟨fun h => ⟨by omega, by omega, hpre.2.2.1, hpre.2.2.2, by omega⟩, fun h => by omega⟩
            · simp only [h42, ↓reduceDIte, ↓reduceIte]
              by_cases h43 : etype = 43 ∨ etype = 51
              · have hb43 : ((decide (etype = 43)) || (decide (etype = 51))) = true := by
                  simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h43
                simp only [hb43, h43, ↓reduceDIte, ↓reduceIte, Bool.or_eq_true, decide_eq_true_eq]
                exact ⟨fun h => ⟨hpre.1, hpre.2.1, hpre.2.2.1, hpre.2.2.2, by omega⟩, fun h => by omega⟩
              · have hb43 : ((decide (etype = 43)) || (decide (etype = 51))) = false := by
                  cases h : ((decide (etype = 43)) || (decide (etype = 51)))
                  · rfl
                  · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; exact False.elim (h43 h)
                simp only [hb43, Bool.false_eq_true, h43, ↓reduceDIte, ↓reduceIte]
                by_cases h44 : etype = 44
                · simp only [h44, ↓reduceDIte, ↓reduceIte, Bool.or_eq_true, decide_eq_true_eq]
                  exact ⟨fun h => ⟨by omega, by omega, hpre.2.2.1, hpre.2.2.2, h⟩, fun h => h.2.2.2.2⟩
                · simp only [h44, ↓reduceDIte, ↓reduceIte]
                  by_cases h48 : etype = 48
                  · simp only [h48, ↓reduceDIte, ↓reduceIte]
                    exact ⟨(fun h => by cases h), (fun h => False.elim h.2.2.2.2)⟩
                  · simp only [h48, ↓reduceDIte, ↓reduceIte]
                    exact ⟨fun _ => ⟨hpre.1, hpre.2.1, hpre.2.2.1, hpre.2.2.2, trivial⟩, fun _ => trivial⟩

private theorem psk_identities_loop_ge (m : Nat) :
    ∀ (buf : List Int) (p end_v cnt : Int),
      let r := tls13_checked_psk_identities_loop_typed buf p end_v cnt (m : Int) (by omega)
      r = -1 ∨ cnt ≤ r := by
  induction m with
  | zero =>
    intro buf p end_v cnt; dsimp only; rw [tls13_checked_psk_identities_loop_typed]
    by_cases hp : p = end_v
    · simp only [hp, ↓reduceDIte]; exact Or.inr (by omega)
    · simp only [hp, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]; exact Or.inl trivial
  | succ m ih =>
    intro buf p end_v cnt; dsimp only; rw [tls13_checked_psk_identities_loop_typed]
    by_cases hp : p = end_v
    · simp only [hp, ↓reduceDIte]; exact Or.inr (by omega)
    · simp only [hp, show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte]
      by_cases h6 : p + 6 > end_v
      · simp only [h6, ↓reduceDIte]; exact Or.inl trivial
      · simp only [h6, ↓reduceDIte]
        by_cases hb : ((decide (tls13_checked_get_u16be_typed buf p < 1)) ||
                       (decide (p + 6 + tls13_checked_get_u16be_typed buf p > end_v))) = true
        · simp only [hb, ↓reduceDIte]; exact Or.inl trivial
        · simp only [hb, Bool.false_eq_true, ↓reduceDIte, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
          rcases ih buf (p + 6 + tls13_checked_get_u16be_typed buf p) end_v (cnt + 1) with h1 | h2
          · exact Or.inl h1
          · exact Or.inr (by omega)

private theorem psk_identities_loop_iff (m : Nat) :
    ∀ (buf : List Int) (p end_v cnt : Int) (k : Nat),
      0 ≤ p → p ≤ end_v → end_v ≤ aU8VecLenTyped buf → end_v - p ≤ (m : Int) → 0 ≤ cnt →
      (tls13_checked_psk_identities_loop_typed buf p end_v cnt (m : Int) (by omega) = cnt + (k : Int) ↔
        Tls13ValidPskIdentities buf p end_v k) := by
  induction m with
  | zero =>
    intro buf p end_v cnt k hp0 hpe he hfuel hcnt
    have hpeq : p = end_v := by omega
    subst hpeq
    rw [tls13_checked_psk_identities_loop_typed]; simp only [↓reduceDIte]
    constructor
    · intro h; have hk0 : k = 0 := by omega
      subst hk0; exact Tls13ValidPskIdentities.nil p
    · intro hv; cases hv with
      | nil _ => omega
      | cons _ idlen _ _ _ hfit _ _ hid1 _ => omega
  | succ m ih =>
    intro buf p end_v cnt k hp0 hpe he hfuel hcnt
    rw [tls13_checked_psk_identities_loop_typed]
    by_cases hdone : p = end_v
    · subst hdone; simp only [↓reduceDIte]
      constructor
      · intro h; have hk0 : k = 0 := by omega
        subst hk0; exact Tls13ValidPskIdentities.nil p
      · intro hv; cases hv with
        | nil _ => omega
        | cons _ idlen _ _ _ hfit _ _ hid1 _ => omega
    · simp only [hdone, show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte]
      by_cases h6 : p + 6 > end_v
      · simp only [h6, ↓reduceDIte]
        constructor
        · intro h; omega
        · intro hv; cases hv with
          | nil _ => exact False.elim (hdone rfl)
          | cons _ idlen _ _ _ hfit _ _ hid1 _ => omega
      · simp only [h6, ↓reduceDIte]
        rw [get_u16be_eq buf p hp0 (by omega)]
        generalize hid : aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = idlen
        by_cases hbad : idlen < 1 ∨ p + 6 + idlen > end_v
        · have hc : ((decide (idlen < 1)) || (decide (p + 6 + idlen > end_v))) = true := by
            simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
          simp only [hc, ↓reduceDIte]
          constructor
          · intro h; omega
          · intro hv; cases hv with
            | nil _ => exact False.elim (hdone rfl)
            | cons _ idlen' _ _ _ hfit _ hid' hid1 _ => rw [hid] at hid'; subst hid'; omega
        · have hc : ((decide (idlen < 1)) || (decide (p + 6 + idlen > end_v))) = false := by
            cases h : ((decide (idlen < 1)) || (decide (p + 6 + idlen > end_v)))
            · rfl
            · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; exact False.elim (hbad h)
          simp only [hc, Bool.false_eq_true, ↓reduceDIte, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
          cases k with
          | zero =>
            constructor
            · intro h
              rcases psk_identities_loop_ge m buf (p + 6 + idlen) end_v (cnt + 1) with h1 | h2 <;> omega
            · intro hv; cases hv with
              | nil _ => exact False.elim (hdone rfl)
          | succ k' =>
            rw [show cnt + ((k' + 1 : Nat) : Int) = (cnt + 1) + (k' : Int) by omega]
            rw [ih buf (p + 6 + idlen) end_v (cnt + 1) k' (by omega) (by omega) he (by omega) (by omega)]
            constructor
            · intro htail
              exact Tls13ValidPskIdentities.cons p idlen end_v k' hp0 (by omega) he hid (by omega) htail
            · intro hv; cases hv with
              | cons _ idlen' _ _ _ _ _ hid' _ htail => rw [hid] at hid'; subst hid'; exact htail

private theorem psk_binders_loop_ge (m : Nat) :
    ∀ (buf : List Int) (p end_v cnt : Int),
      let r := tls13_checked_psk_binders_loop_typed buf p end_v cnt (m : Int) (by omega)
      r = -1 ∨ cnt ≤ r := by
  induction m with
  | zero =>
    intro buf p end_v cnt; dsimp only; rw [tls13_checked_psk_binders_loop_typed]
    by_cases hp : p = end_v
    · simp only [hp, ↓reduceDIte]; exact Or.inr (by omega)
    · simp only [hp, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]; exact Or.inl trivial
  | succ m ih =>
    intro buf p end_v cnt; dsimp only; rw [tls13_checked_psk_binders_loop_typed]
    by_cases hp : p = end_v
    · simp only [hp, ↓reduceDIte]; exact Or.inr (by omega)
    · simp only [hp, show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte]
      by_cases hge : p ≥ end_v
      · simp only [hge, ↓reduceDIte]; exact Or.inl trivial
      · simp only [hge, ↓reduceDIte]
        by_cases hb : ((decide (tls13_checked_get_u8_typed buf p < 32)) ||
                       (decide (p + 1 + tls13_checked_get_u8_typed buf p > end_v))) = true
        · simp only [hb, ↓reduceDIte]; exact Or.inl trivial
        · simp only [hb, Bool.false_eq_true, ↓reduceDIte, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
          rcases ih buf (p + 1 + tls13_checked_get_u8_typed buf p) end_v (cnt + 1) with h1 | h2
          · exact Or.inl h1
          · exact Or.inr (by omega)

private theorem psk_binders_loop_iff (m : Nat) :
    ∀ (buf : List Int) (p end_v cnt : Int) (k : Nat),
      0 ≤ p → p ≤ end_v → end_v ≤ aU8VecLenTyped buf → end_v - p ≤ (m : Int) → 0 ≤ cnt →
      (tls13_checked_psk_binders_loop_typed buf p end_v cnt (m : Int) (by omega) = cnt + (k : Int) ↔
        Tls13ValidPskBinders buf p end_v k) := by
  induction m with
  | zero =>
    intro buf p end_v cnt k hp0 hpe he hfuel hcnt
    have hpeq : p = end_v := by omega
    subst hpeq
    rw [tls13_checked_psk_binders_loop_typed]; simp only [↓reduceDIte]
    constructor
    · intro h; have hk0 : k = 0 := by omega
      subst hk0; exact Tls13ValidPskBinders.nil p
    · intro hv; cases hv with
      | nil _ => omega
      | cons _ klen _ _ _ hfit _ _ hk32 _ => omega
  | succ m ih =>
    intro buf p end_v cnt k hp0 hpe he hfuel hcnt
    rw [tls13_checked_psk_binders_loop_typed]
    by_cases hdone : p = end_v
    · subst hdone; simp only [↓reduceDIte]
      constructor
      · intro h; have hk0 : k = 0 := by omega
        subst hk0; exact Tls13ValidPskBinders.nil p
      · intro hv; cases hv with
        | nil _ => omega
        | cons _ klen _ _ _ hfit _ _ hk32 _ => omega
    · simp only [hdone, show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, show ¬ (p ≥ end_v) by omega, ↓reduceDIte]
      rw [get_u8_eq buf p hp0 (by omega)]
      generalize hkl : aU8VecRefTyped buf p = klen
      by_cases hbad : klen < 32 ∨ p + 1 + klen > end_v
      · have hc : ((decide (klen < 32)) || (decide (p + 1 + klen > end_v))) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
        simp only [hc, ↓reduceDIte]
        constructor
        · intro h; omega
        · intro hv; cases hv with
          | nil _ => exact False.elim (hdone rfl)
          | cons _ klen' _ _ _ hfit _ hkl' hk32 _ => rw [hkl] at hkl'; subst hkl'; omega
      · have hc : ((decide (klen < 32)) || (decide (p + 1 + klen > end_v))) = false := by
          cases h : ((decide (klen < 32)) || (decide (p + 1 + klen > end_v)))
          · rfl
          · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; exact False.elim (hbad h)
        simp only [hc, Bool.false_eq_true, ↓reduceDIte, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
        cases k with
        | zero =>
          constructor
          · intro h
            rcases psk_binders_loop_ge m buf (p + 1 + klen) end_v (cnt + 1) with h1 | h2 <;> omega
          · intro hv; cases hv with
            | nil _ => exact False.elim (hdone rfl)
        | succ k' =>
          rw [show cnt + ((k' + 1 : Nat) : Int) = (cnt + 1) + (k' : Int) by omega]
          rw [ih buf (p + 1 + klen) end_v (cnt + 1) k' (by omega) (by omega) he (by omega) (by omega)]
          constructor
          · intro htail
            exact Tls13ValidPskBinders.cons p klen end_v k' hp0 (by omega) he hkl (by omega) htail
          · intro hv; cases hv with
            | cons _ klen' _ _ _ _ _ hkl' _ htail => rw [hkl] at hkl'; subst hkl'; exact htail

theorem tls13_validate_psk_iff (buf : List Int) (dstart dend ctx : Int) :
    tls13_checked_tls13_validate_psk_typed buf dstart dend ctx = true ↔
      Tls13ValidPsk buf dstart dend ctx := by
  unfold tls13_checked_tls13_validate_psk_typed Tls13ValidPsk; dsimp only
  by_cases hbad : dstart < 0 ∨ dend < 0 ∨ dstart > dend ∨ dend > aU8VecLenTyped buf
  · have hc : ((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
               (decide (dend > aU8VecLenTyped buf))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte]; constructor <;> intro h <;> (try cases h) <;> omega
  · have hc : ((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
               (decide (dend > aU8VecLenTyped buf))) = false := by
      cases h : ((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
                 (decide (dend > aU8VecLenTyped buf)))
      · rfl
      · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    by_cases hc2 : ctx = 2
    · subst hc2; simp only [↓reduceDIte, ↓reduceIte, decide_eq_true_eq]
      exact ⟨fun h => ⟨by omega, by omega, by omega, h⟩, fun h => h.2.2.2⟩
    · simp only [hc2, ↓reduceDIte, ↓reduceIte]
      by_cases hc1 : ctx = 1
      · subst hc1; simp only [↓reduceDIte, ↓reduceIte]
        by_cases h4 : dend - dstart < 4
        · simp only [h4, ↓reduceDIte]; constructor <;> intro h <;> (try cases h) <;> omega
        · simp only [h4, ↓reduceDIte]
          have hil_eq := get_u16be_eq buf dstart (by omega) (by omega)
          by_cases hil7 : tls13_checked_get_u16be_typed buf dstart < 7
          · simp only [hil7, ↓reduceDIte]; rw [hil_eq] at hil7; constructor <;> intro h <;> (try cases h) <;> omega
          · simp only [hil7, ↓reduceDIte]
            by_cases hib2 : dstart + 2 + tls13_checked_get_u16be_typed buf dstart + 2 > dend
            · simp only [hib2, ↓reduceDIte]; rw [hil_eq] at hib2; constructor <;> intro h <;> (try cases h) <;> omega
            · simp only [hib2, ↓reduceDIte]
              have hbl_eq := get_u16be_eq buf (dstart + 2 + tls13_checked_get_u16be_typed buf dstart) (by omega) (by omega)
              by_cases hbl33 : tls13_checked_get_u16be_typed buf (dstart + 2 + tls13_checked_get_u16be_typed buf dstart) < 33
              · simp only [hbl33, ↓reduceDIte]
                rw [hbl_eq, hil_eq] at hbl33; constructor <;> intro h <;> (try cases h) <;> omega
              · simp only [hbl33, ↓reduceDIte]
                by_cases hbeq : dstart + 2 + tls13_checked_get_u16be_typed buf dstart + 2 +
                                tls13_checked_get_u16be_typed buf (dstart + 2 + tls13_checked_get_u16be_typed buf dstart) = dend
                · simp only [hbeq, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
                  let ilen := tls13_checked_get_u16be_typed buf dstart
                  let blen := tls13_checked_get_u16be_typed buf (dstart + 2 + ilen)
                  have hil7' : 7 ≤ ilen := by dsimp only [ilen]; omega
                  have hbl33' : 33 ≤ blen := by dsimp only [blen, ilen]; omega
                  have hbeq' : dstart + 2 + ilen + 2 + blen = dend := hbeq
                  have hiln : (ilen.toNat : Int) = ilen := by omega
                  have hbln : (blen.toNat : Int) = blen := by omega
                  constructor
                  · intro hok
                    change (if _h : tls13_checked_psk_identities_loop_typed buf (dstart + 2) (dstart + 2 + ilen) 0 ilen _ < 1 then false
                            else decide (tls13_checked_psk_binders_loop_typed buf (dstart + 2 + ilen + 2) dend 0 blen _ =
                                         tls13_checked_psk_identities_loop_typed buf (dstart + 2) (dstart + 2 + ilen) 0 ilen _)) = true at hok
                    by_cases hic1 : tls13_checked_psk_identities_loop_typed buf (dstart + 2) (dstart + 2 + ilen) 0 ilen (by omega) < 1
                    · simp only [hic1, ↓reduceDIte] at hok; cases hok
                    · simp only [hic1, ↓reduceDIte, decide_eq_true_eq] at hok
                      let k := (tls13_checked_psk_identities_loop_typed buf (dstart + 2) (dstart + 2 + ilen) 0 ilen (by omega)).toNat
                      have hk_eq : (0 : Int) + (k : Int) = tls13_checked_psk_identities_loop_typed buf (dstart + 2) (dstart + 2 + ilen) 0 ilen (by omega) := by
                        dsimp only [k]; omega
                      have hids := (psk_identities_loop_iff ilen.toNat buf (dstart + 2) (dstart + 2 + ilen) 0 k
                        (by omega) (by omega) (by omega) (by omega) (by omega)).1 (by simpa only [hiln] using hk_eq.symm)
                      have hbnd := (psk_binders_loop_iff blen.toNat buf (dstart + 2 + ilen + 2) dend 0 k
                        (by omega) (by omega) (by omega) (by omega) (by omega)).1 (by simpa only [hbln, hk_eq] using hok)
                      rw [← hil_eq]
                      have hbl_eq' : aU8VecRefTyped buf (dstart + 2 + ilen) * 256 +
                                     aU8VecRefTyped buf (dstart + 2 + ilen + 1) = blen := hbl_eq.symm
                      rw [hbl_eq']
                      exact ⟨by omega, by omega, by omega, by omega, hil7', by omega, hbl33', hbeq',
                             ⟨k, by dsimp only [k]; omega, hids, hbnd⟩⟩
                  · rintro ⟨_, _, _, _, _, _, _, _, ⟨k, hk1, hids, hbnd⟩⟩
                    rw [← hil_eq] at hids hbnd
                    have hic := (psk_identities_loop_iff ilen.toNat buf (dstart + 2) (dstart + 2 + ilen) 0 k
                      (by omega) (by omega) (by omega) (by omega) (by omega)).2 hids
                    have hbc := (psk_binders_loop_iff blen.toNat buf (dstart + 2 + ilen + 2) dend 0 k
                      (by omega) (by omega) (by omega) (by omega) (by omega)).2 hbnd
                    simp only [hiln] at hic; simp only [hbln] at hbc
                    change (if _h : tls13_checked_psk_identities_loop_typed buf (dstart + 2) (dstart + 2 + ilen) 0 ilen _ < 1 then false
                            else decide (tls13_checked_psk_binders_loop_typed buf (dstart + 2 + ilen + 2) dend 0 blen _ =
                                         tls13_checked_psk_identities_loop_typed buf (dstart + 2) (dstart + 2 + ilen) 0 ilen _)) = true
                    simp only [hic, show ¬ ((0 : Int) + (k : Int) < 1) by omega, ↓reduceDIte, hbc, decide_true]
                · simp only [show (!decide (dstart + 2 + tls13_checked_get_u16be_typed buf dstart + 2 +
                                            tls13_checked_get_u16be_typed buf (dstart + 2 + tls13_checked_get_u16be_typed buf dstart) = dend)) = true by
                               simp only [hbeq, decide_false, Bool.not_false], ↓reduceDIte]
                  rw [hbl_eq, hil_eq] at hbeq; constructor <;> intro h <;> (try cases h) <;> omega
      · simp only [hc1, ↓reduceDIte, ↓reduceIte]
        exact ⟨(fun h => by cases h), (fun h => False.elim h.2.2.2)⟩

theorem tls13_validate_ext_body_sound (buf : List Int) (etype dstart dend ctx : Int) :
    tls13_checked_tls13_validate_ext_body_typed buf etype dstart dend ctx = true →
    Tls13ValidExtension buf etype dstart dend ctx := by
  intro hok
  unfold tls13_checked_tls13_validate_ext_body_typed at hok; dsimp only at hok
  by_cases hbad : dstart < 0 ∨ dend < 0 ∨ dstart > dend ∨ dend > aU8VecLenTyped buf
  · have hc : ((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
               (decide (dend > aU8VecLenTyped buf))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte] at hok; cases hok
  · have hc : ((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
               (decide (dend > aU8VecLenTyped buf))) = false := by
      cases h : ((((decide (dstart < 0)) || (decide (dend < 0))) || (decide (dstart > dend))) ||
                 (decide (dend > aU8VecLenTyped buf)))
      · rfl
      · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte] at hok
    by_cases hallow_b : tls13_checked_tls13_ext_allowed_in_ctx_p_typed etype ctx = true
    · simp only [hallow_b, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hok
      have hallow : Tls13ExtAllowedInCtx etype ctx := (tls13_ext_allowed_in_ctx_iff etype ctx).1 hallow_b
      unfold Tls13ValidExtension
      refine ⟨hallow, by omega, by omega, by omega, ?_⟩
      by_cases h0 : etype = 0
      · subst h0; simp only [↓reduceDIte, ↓reduceIte] at hok ⊢
        have hc14 : ctx = 1 ∨ ctx = 4 := by
          unfold Tls13ExtAllowedInCtx at hallow; simp only [true_or, ↓reduceIte] at hallow; exact hallow.2.2.2.2
        by_cases hc1 : ctx = 1
        · subst hc1; simp only [↓reduceDIte, ↓reduceIte] at hok ⊢; exact tls13_validate_sni_sound buf dstart dend hok
        · have hc4 : ctx = 4 := by rcases hc14 with h | h <;> (try exact False.elim (hc1 h)); exact h
          subst hc4; simp only [show ¬ ((4 : Int) = 1) by omega, ↓reduceDIte, ↓reduceIte, decide_eq_true_eq] at hok ⊢; exact hok
      · simp only [h0, ↓reduceDIte, ↓reduceIte] at hok ⊢
        by_cases h13 : etype = 13
        · subst h13; simp only [↓reduceDIte, ↓reduceIte] at hok ⊢
          have hc1 : ctx = 1 := by
            unfold Tls13ExtAllowedInCtx at hallow
            simp only [show ¬ ((13 : Int) = 0 ∨ (13 : Int) = 1 ∨ (13 : Int) = 10 ∨ (13 : Int) = 14 ∨
                               (13 : Int) = 15 ∨ (13 : Int) = 16 ∨ (13 : Int) = 19 ∨ (13 : Int) = 20) by omega,
                       show ¬ ((13 : Int) = 5 ∨ (13 : Int) = 18) by omega, true_or, ↓reduceIte] at hallow
            exact hallow.2.2.2.2
          have hs := (tls13_validate_sig_algs_iff buf dstart dend).1 hok
          exact ⟨hc1, hs.2.1, hs.2.2.2.1, hs.2.2.2.2.1, hs.2.2.2.2.2.1, hs.2.2.2.2.2.2⟩
        · simp only [h13, ↓reduceDIte, ↓reduceIte] at hok ⊢
          by_cases h16 : etype = 16
          · subst h16; simp only [↓reduceDIte, ↓reduceIte] at hok ⊢
            have hc14 : ctx = 1 ∨ ctx = 4 := by
              unfold Tls13ExtAllowedInCtx at hallow
              simp only [show ((16 : Int) = 0 ∨ (16 : Int) = 1 ∨ (16 : Int) = 10 ∨ (16 : Int) = 14 ∨
                               (16 : Int) = 15 ∨ (16 : Int) = 16 ∨ (16 : Int) = 19 ∨ (16 : Int) = 20) by omega,
                         ↓reduceIte] at hallow
              exact hallow.2.2.2.2
            by_cases hc1 : ctx = 1
            · subst hc1; simp only [↓reduceDIte, ↓reduceIte] at hok ⊢
              have hs := tls13_validate_alpn_sound buf dstart dend hok
              exact ⟨hs.2.1, hs.2.2.2.1, hs.2.2.2.2.1, hs.2.2.2.2.2⟩
            · have hc4 : ctx = 4 := by rcases hc14 with h | h <;> (try exact False.elim (hc1 h)); exact h
              subst hc4; simp only [show ¬ ((4 : Int) = 1) by omega, ↓reduceDIte, ↓reduceIte] at hok ⊢
              exact (tls13_validate_alpn_single_iff buf dstart dend).1 hok
          · simp only [h16, ↓reduceDIte, ↓reduceIte] at hok ⊢
            by_cases h41 : etype = 41
            · subst h41; simp only [↓reduceDIte, ↓reduceIte] at hok ⊢
              exact (tls13_validate_psk_iff buf dstart dend ctx).1 hok
            · simp only [h41, ↓reduceDIte, ↓reduceIte] at hok ⊢
              by_cases h43 : etype = 43
              · subst h43; simp only [↓reduceDIte, ↓reduceIte] at hok ⊢
                exact ((tls13_validate_supported_versions_iff buf dstart dend ctx).1 hok).2.2.2
              · simp only [h43, ↓reduceDIte, ↓reduceIte] at hok ⊢
                by_cases h51 : etype = 51
                · subst h51; simp only [↓reduceDIte, ↓reduceIte] at hok ⊢
                  exact (tls13_validate_key_share_sound buf dstart dend ctx hok).2.2.2
                · simp only [h51, ↓reduceIte]
    · have hnf : (!tls13_checked_tls13_ext_allowed_in_ctx_p_typed etype ctx) = true := by
        cases h : tls13_checked_tls13_ext_allowed_in_ctx_p_typed etype ctx
        · rfl
        · exact False.elim (hallow_b h)
      simp only [hnf, ↓reduceDIte] at hok; cases hok

/-- Parsed prefix of extension headers in `buf[p..stop)` whose types form `es`. -/
inductive ExtChain (buf : List Int) : Int → Int → List Int → Prop where
  | nil (p : Int) : ExtChain buf p p []
  | cons (p etype elen stop : Int) (es : List Int) :
      0 ≤ p → p + 4 + elen ≤ stop → stop ≤ aU8VecLenTyped buf →
      aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = etype →
      aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3) = elen →
      0 ≤ elen →
      ExtChain buf (p + 4 + elen) stop es →
      ExtChain buf p stop (etype :: es)

private theorem ExtChain.le {buf : List Int} {p stop : Int} {es : List Int}
    (h : ExtChain buf p stop es) : p ≤ stop := by
  induction h with
  | nil _ => omega
  | cons _ _ _ _ _ _ _ _ _ _ _ _ ih => omega

private theorem ExtChain.snoc {buf : List Int} {pstart p nxt etype elen : Int} {es : List Int}
    (hc : ExtChain buf pstart p es) (hp0 : 0 ≤ p) (hfit : p + 4 + elen ≤ nxt)
    (hn : nxt ≤ aU8VecLenTyped buf)
    (het : aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = etype)
    (hel : aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3) = elen)
    (hel0 : 0 ≤ elen) (heq : p + 4 + elen = nxt) :
    ExtChain buf pstart nxt (es ++ [etype]) := by
  induction hc with
  | nil q =>
    exact ExtChain.cons q etype elen nxt [] hp0 hfit hn het hel hel0 (by rw [heq]; exact ExtChain.nil nxt)
  | cons q e l s rest hq0 hqfit hs het' hel' hl0 hrest ih =>
    have hsle := hrest.le
    exact ExtChain.cons q e l nxt (rest ++ [etype]) hq0 (by omega) hn het' hel' hl0
      (ih hp0 hfit het hel heq)

private theorem ext_reset_loop_clears {buf : List Int} {p stop : Int} {es : List Int}
    (hc : ExtChain buf p stop es) :
    ∀ (m : Nat) (st : List Int), stop - p ≤ (m : Int) →
      SeenCovered st 1 es →
      (∀ j, 1094 ≤ j → j < 2187 → aI64VecRefTyped st j = 0) →
      let st' := tls13_checked_ext_reset_loop_typed buf p stop st (m : Int) (by omega)
      aI64VecLenTyped st' = aI64VecLenTyped st ∧ ScratchZero st' := by
  induction hc with
  | nil p =>
    intro m st hm hcov hgz; dsimp only
    have hst : tls13_checked_ext_reset_loop_typed buf p p st (m : Int) (by omega) = st := by
      rw [tls13_checked_ext_reset_loop_typed]
      by_cases hm0 : (m : Int) ≤ 0
      · simp only [hm0, ↓reduceDIte]
      · simp only [hm0, show p ≥ p by omega, ↓reduceDIte]
    rw [hst]
    refine ⟨rfl, hcov.1, fun j hj0 hj1 => ?_⟩
    by_cases hlt : j < 1094
    · by_cases hz : aI64VecRefTyped st j = 0
      · exact hz
      · obtain ⟨_, hmem, _⟩ := hcov.2.2.2 j hj0 hlt hz; cases hmem
    · exact hgz j (by omega) hj1
  | cons p etype elen stop rest hp0 hfit hstop het hel hel0 hrest ih =>
    intro m st hm hcov hgz; dsimp only
    have hmpos : 1 ≤ m := by omega
    obtain ⟨m', rfl⟩ : ∃ m', m = m' + 1 := ⟨m - 1, by omega⟩
    rw [tls13_checked_ext_reset_loop_typed]
    simp only [show ¬ (((m' + 1 : Nat) : Int) ≤ 0) by omega, show ¬ (p ≥ stop) by omega,
               show ¬ (p + 4 > stop) by omega, ↓reduceDIte,
               show ((m' + 1 : Nat) : Int) - 1 = (m' : Int) by omega]
    rw [get_u16be_eq buf p hp0 (by omega), get_u16be_eq buf (p + 2) (by omega) (by omega),
        show p + 2 + 1 = p + 3 by omega, het, hel]
    simp only [show ¬ (p + 4 + elen > stop) by omega, ↓reduceDIte]
    have hb0 := u8Ref_bounds buf p; have hb1 := u8Ref_bounds buf (p + 1)
    have her : 0 ≤ etype ∧ etype ≤ 65535 := by omega
    have hrst := bitset_reset_word_props st 1 etype hcov.1 (by omega) (by omega) her
    let st1 := tls13_checked_bitset_reset_word_typed st 1 etype
    have hcov1 : SeenCovered st1 1 rest := by
      refine ⟨by rw [hrst.1]; exact hcov.1, by omega, by omega, fun j hj0 hj1 hnz => ?_⟩
      by_cases hje : j = 1 + etype / 60
      · rw [hje] at hnz; exact False.elim (hnz hrst.2.1)
      · rw [hrst.2.2 j (by omega) hje] at hnz
        obtain ⟨k, hmem, hk0, hk1, hjk⟩ := hcov.2.2.2 j hj0 hj1 hnz
        rcases List.mem_cons.1 hmem with rfl | hmem'
        · exact False.elim (hje hjk)
        · exact ⟨k, hmem', hk0, hk1, hjk⟩
    have hgz1 : ∀ j, 1094 ≤ j → j < 2187 → aI64VecRefTyped st1 j = 0 := fun j hj0 hj1 => by
      rw [hrst.2.2 j (by omega) (by omega)]; exact hgz j hj0 hj1
    have hrec := ih m' st1 (by omega) hcov1 hgz1
    exact ⟨hrec.1.trans hrst.1, hrec.2⟩

private theorem ext_reset_clears {buf : List Int} {pstart stop : Int} {es : List Int}
    (hc : ExtChain buf pstart stop es) (st : List Int) (hcov : SeenCovered st 1 es)
    (hgz : ∀ j, 1094 ≤ j → j < 2187 → aI64VecRefTyped st j = 0) :
    let st' := tls13_checked_ext_reset_typed buf pstart stop st
    aI64VecLenTyped st' = aI64VecLenTyped st ∧ ScratchZero st' := by
  dsimp only; unfold tls13_checked_ext_reset_typed
  have hle := hc.le
  by_cases hgt : stop > pstart
  · simp only [hgt, ↓reduceDIte]
    have hm : ((stop - pstart).toNat : Int) = stop - pstart := by omega
    simpa only [hm] using ext_reset_loop_clears hc (stop - pstart).toNat st (by omega) hcov hgz
  · simp only [hgt, ↓reduceDIte]
    have heq : stop = pstart := by omega
    subst heq
    have hnil : es = [] := by
      cases hc with
      | nil _ => rfl
      | cons _ _ _ _ _ _ _ _ _ _ _ hrest => have := hrest.le; omega
    subst hnil
    refine ⟨trivial, hcov.1, fun j hj0 hj1 => ?_⟩
    by_cases hlt : j < 1094
    · by_cases hz : aI64VecRefTyped st j = 0
      · exact hz
      · obtain ⟨_, hmem, _⟩ := hcov.2.2.2 j hj0 hlt hz; cases hmem
    · exact hgz j (by omega) hj1

theorem tls13_extensions_duplicate_rejected (buf : List Int) (pos end_v ctx : Int) (st : List Int)
    (hbounds : 0 ≤ pos ∧ pos + 4 ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf)
    (hlen : 1 ≤ aI64VecLenTyped st)
    (hseen : tls13_checked_bitset_has_p_typed st 1
               (aU8VecRefTyped buf pos * 256 + aU8VecRefTyped buf (pos + 1)) = true)
    (hfit : pos + 4 + (aU8VecRefTyped buf (pos + 2) * 256 + aU8VecRefTyped buf (pos + 3)) ≤ end_v) :
    tls13_checked_tls13_seen_rc_typed (tls13_checked_ext_entry_next_into_typed buf pos end_v ctx st) = -6 := by
  unfold tls13_checked_ext_entry_next_into_typed
  simp only [show ¬ (pos + 4 > end_v) by omega, ↓reduceDIte]
  rw [get_u16be_eq buf pos hbounds.1 (by omega), get_u16be_eq buf (pos + 2) (by omega) (by omega),
      show pos + 2 + 1 = pos + 3 by omega]
  simp only [show ¬ (pos + 4 + (aU8VecRefTyped buf (pos + 2) * 256 + aU8VecRefTyped buf (pos + 3)) > end_v) by omega,
             hseen, ↓reduceDIte]
  exact (st_set_rc_props st (-6)).2.1 hlen

theorem tls13_extensions_psk_non_last_rejected (buf : List Int) (pos end_v : Int) (st : List Int)
    (hbounds : 0 ≤ pos ∧ pos + 4 ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf)
    (hlen : 1 ≤ aI64VecLenTyped st)
    (hpsk : aU8VecRefTyped buf pos * 256 + aU8VecRefTyped buf (pos + 1) = 41)
    (hnotseen : tls13_checked_bitset_has_p_typed st 1 41 = false)
    (hfit : pos + 4 + (aU8VecRefTyped buf (pos + 2) * 256 + aU8VecRefTyped buf (pos + 3)) < end_v) :
    tls13_checked_tls13_seen_rc_typed (tls13_checked_ext_entry_next_into_typed buf pos end_v 1 st) = -7 := by
  unfold tls13_checked_ext_entry_next_into_typed
  simp only [show ¬ (pos + 4 > end_v) by omega, ↓reduceDIte]
  rw [get_u16be_eq buf pos hbounds.1 (by omega), get_u16be_eq buf (pos + 2) (by omega) (by omega),
      show pos + 2 + 1 = pos + 3 by omega, hpsk]
  have hne : pos + 4 + (aU8VecRefTyped buf (pos + 2) * 256 + aU8VecRefTyped buf (pos + 3)) ≠ end_v := by omega
  simp only [show ¬ (pos + 4 + (aU8VecRefTyped buf (pos + 2) * 256 + aU8VecRefTyped buf (pos + 3)) > end_v) by omega,
             hnotseen, Bool.false_eq_true, decide_true, hne, decide_false, Bool.not_false, Bool.and_true, ↓reduceDIte]
  exact (st_set_rc_props st (-7)).2.1 hlen

private theorem ext_entry_next_into_props (buf : List Int) (p end_v ctx : Int) (st : List Int) (es : List Int)
    (hp0 : 0 ≤ p) (hpe : p ≤ end_v) (he : end_v ≤ aU8VecLenTyped buf) (hctx : 1 ≤ ctx ∧ ctx ≤ 6)
    (hsm : SliceMatches st 1 es) (hgz : ∀ j, 1094 ≤ j → j < 2187 → aI64VecRefTyped st j = 0) :
    let st1 := tls13_checked_ext_entry_next_into_typed buf p end_v ctx st
    let dend := tls13_checked_tls13_seen_rc_typed st1
    aI64VecLenTyped st1 = aI64VecLenTyped st ∧
    (∀ j, 1094 ≤ j → j < 2187 → aI64VecRefTyped st1 j = 0) ∧
    (dend < 0 → SeenCovered st1 1 es) ∧
    (dend ≥ 0 →
      let etype := aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1)
      let elen := aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3)
      p + 4 + elen = dend ∧ dend ≤ end_v ∧ 0 ≤ elen ∧ ¬ (etype ∈ es) ∧
      (ctx = 1 ∧ etype = 41 → dend = end_v) ∧
      Tls13ValidExtension buf etype (p + 4) dend ctx ∧
      SliceMatches st1 1 (es ++ [etype])) := by
  dsimp only; unfold tls13_checked_ext_entry_next_into_typed
  have hlen := hsm.1.1
  have fail_case : ∀ r : Int, r < 0 →
      let st1 := tls13_checked_st_set_rc_typed st r
      let dend := tls13_checked_tls13_seen_rc_typed st1
      aI64VecLenTyped st1 = aI64VecLenTyped st ∧
      (∀ j, 1094 ≤ j → j < 2187 → aI64VecRefTyped st1 j = 0) ∧
      (dend < 0 → SeenCovered st1 1 es) ∧
      (dend ≥ 0 →
        let etype := aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1)
        let elen := aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3)
        p + 4 + elen = dend ∧ dend ≤ end_v ∧ 0 ≤ elen ∧ ¬ (etype ∈ es) ∧
        (ctx = 1 ∧ etype = 41 → dend = end_v) ∧
        Tls13ValidExtension buf etype (p + 4) dend ctx ∧
        SliceMatches st1 1 (es ++ [etype])) := by
    intro r hr; dsimp only
    have hrc := st_set_rc_props st r
    have hrv := hrc.2.1 (by omega)
    refine ⟨hrc.1, fun j hj0 hj1 => by rw [hrc.2.2.2 j (by omega)]; exact hgz j hj0 hj1,
            fun _ => ⟨by rw [hrc.1]; exact hlen, by omega, by omega,
                      fun j hj0 hj1 hnz => hsm.2.1.2.2.2 j hj0 hj1 (by rwa [hrc.2.2.2 j hj0] at hnz)⟩,
            fun h => by omega⟩
  by_cases h4 : p + 4 > end_v
  · simp only [h4, ↓reduceDIte]; exact fail_case (-1) (by omega)
  · simp only [h4, ↓reduceDIte]
    rw [get_u16be_eq buf p hp0 (by omega), get_u16be_eq buf (p + 2) (by omega) (by omega),
        show p + 2 + 1 = p + 3 by omega]
    have hb0 := u8Ref_bounds buf p; have hb1 := u8Ref_bounds buf (p + 1)
    have hb2 := u8Ref_bounds buf (p + 2); have hb3 := u8Ref_bounds buf (p + 3)
    generalize het : aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1) = etype
    generalize hel : aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3) = elen
    have het_rng : 0 ≤ etype ∧ etype ≤ 65535 := by omega
    have hel0 : 0 ≤ elen := by omega
    by_cases hfit : p + 4 + elen > end_v
    · rw [dite_eq_left hfit]; simpa only [het, hel] using fail_case (-1) (by omega)
    · rw [dite_eq_right hfit]
      by_cases hdup : tls13_checked_bitset_has_p_typed st 1 etype = true
      · rw [dite_eq_left hdup]; simpa only [het, hel] using fail_case (-6) (by omega)
      · rw [dite_eq_right hdup]
        have hnotmem : ¬ (etype ∈ es) := fun hm => hdup ((hsm.2.2 etype het_rng.1 het_rng.2).2 hm)
        by_cases hpsk : ctx = 1 ∧ etype = 41 ∧ p + 4 + elen ≠ end_v
        · have hc : (((decide (ctx = 1)) && (decide (etype = 41))) && (!decide (p + 4 + elen = end_v))) = true := by
            simp only [hpsk.1, hpsk.2.1, hpsk.2.2, decide_true, decide_false, Bool.not_false, Bool.and_true]
          rw [dite_eq_left hc]; simpa only [het, hel] using fail_case (-7) (by omega)
        · have hc : ¬ ((((decide (ctx = 1)) && (decide (etype = 41))) && (!decide (p + 4 + elen = end_v))) = true) := by
            intro h; simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not] at h
            exact hpsk ⟨h.1.1, h.1.2, h.2⟩
          rw [dite_eq_right hc]
          have hpsk_ok : ctx = 1 ∧ etype = 41 → p + 4 + elen = end_v := by
            rintro ⟨hc1, he41⟩
            by_cases hne : p + 4 + elen = end_v
            · exact hne
            · exact False.elim (hpsk ⟨hc1, he41, hne⟩)
          have ok_mark : ∀ (st0 : List Int),
              aI64VecLenTyped st0 = aI64VecLenTyped st →
              (∀ j, 1 ≤ j → j < 1094 → aI64VecRefTyped st0 j = aI64VecRefTyped st j) →
              (∀ j, 1094 ≤ j → j < 2187 → aI64VecRefTyped st0 j = 0) →
              Tls13ValidExtension buf etype (p + 4) (p + 4 + elen) ctx →
              let st2 := tls13_checked_st_set_rc_typed (tls13_checked_bitset_set_typed st0 1 etype) (p + 4 + elen)
              aI64VecLenTyped st2 = aI64VecLenTyped st ∧
              (∀ j, 1094 ≤ j → j < 2187 → aI64VecRefTyped st2 j = 0) ∧
              (tls13_checked_tls13_seen_rc_typed st2 < 0 → SeenCovered st2 1 es) ∧
              (tls13_checked_tls13_seen_rc_typed st2 ≥ 0 →
                p + 4 + elen = tls13_checked_tls13_seen_rc_typed st2 ∧
                tls13_checked_tls13_seen_rc_typed st2 ≤ end_v ∧ 0 ≤ elen ∧ ¬ (etype ∈ es) ∧
                (ctx = 1 ∧ etype = 41 → tls13_checked_tls13_seen_rc_typed st2 = end_v) ∧
                Tls13ValidExtension buf etype (p + 4) (tls13_checked_tls13_seen_rc_typed st2) ctx ∧
                SliceMatches st2 1 (es ++ [etype])) := by
            intro st0 hl0 hlow0 hgz0 hve; dsimp only
            have hsm0 : SliceMatches st0 1 es := by
              have hw0 : SliceWordsU60 st0 1 := ⟨by rw [hl0]; exact hlen, by omega, by omega,
                fun i hi0 hi1 => by rw [hlow0 i hi0 hi1]; exact hsm.1.2.2.2 i hi0 hi1⟩
              refine ⟨hw0, ⟨by rw [hl0]; exact hlen, by omega, by omega,
                      fun j hj0 hj1 hnz => hsm.2.1.2.2.2 j hj0 hj1 (by rwa [hlow0 j hj0 hj1] at hnz)⟩,
                      fun e he0 he1 => ?_⟩
              rw [bitset_has_eval st0 1 e hw0 he0 he1, hlow0 (1 + e / 60) (by omega) (by omega),
                  ← bitset_has_eval st 1 e hsm.1 he0 he1]
              exact hsm.2.2 e he0 he1
            have hset := bitset_set_props st0 1 etype hsm0.1 het_rng
            have hrc := st_set_rc_props (tls13_checked_bitset_set_typed st0 1 etype) (p + 4 + elen)
            have hrv : tls13_checked_tls13_seen_rc_typed
                (tls13_checked_st_set_rc_typed (tls13_checked_bitset_set_typed st0 1 etype) (p + 4 + elen)) =
                p + 4 + elen := hrc.2.1 (by rw [hset.2.1, hl0]; omega)
            have hsm2 : SliceMatches
                (tls13_checked_st_set_rc_typed (tls13_checked_bitset_set_typed st0 1 etype) (p + 4 + elen))
                1 (es ++ [etype]) := by
              have hw2 : SliceWordsU60
                  (tls13_checked_st_set_rc_typed (tls13_checked_bitset_set_typed st0 1 etype) (p + 4 + elen)) 1 :=
                ⟨by rw [hrc.1, hset.2.1, hl0]; exact hlen, by omega, by omega,
                 fun i hi0 hi1 => by rw [hrc.2.2.2 i hi0]; exact hset.1.2.2.2 i hi0 hi1⟩
              refine ⟨hw2, ⟨by rw [hrc.1, hset.2.1, hl0]; exact hlen, by omega, by omega, fun j hj0 hj1 hnz => ?_⟩,
                      fun e he0 he1 => ?_⟩
              · rw [hrc.2.2.2 j hj0] at hnz
                by_cases hje : j = 1 + etype / 60
                · exact ⟨etype, List.mem_append_right es (List.mem_singleton_self etype), het_rng.1, het_rng.2, hje⟩
                · rw [hset.2.2.2.2 j (by omega) hje] at hnz
                  obtain ⟨k, hkmem, hk0, hk1, hjk⟩ := hsm0.2.1.2.2.2 j hj0 hj1 hnz
                  exact ⟨k, List.mem_append_left [etype] hkmem, hk0, hk1, hjk⟩
              · rw [bitset_has_eval _ 1 e hw2 he0 he1, hrc.2.2.2 (1 + e / 60) (by omega),
                    ← bitset_has_eval _ 1 e hset.1 he0 he1]
                by_cases hee : e = etype
                · subst hee; simp [hset.2.2.1]
                · rw [hset.2.2.2.1 e he0 he1 hee, hsm0.2.2 e he0 he1]; simp [hee]
            refine ⟨by rw [hrc.1, hset.2.1, hl0], fun j hj0 hj1 => ?_, fun hneg => by omega,
                    fun _ => ⟨hrv.symm, by omega, hel0, hnotmem, fun hp => by rw [hrv]; exact hpsk_ok hp,
                              by rw [hrv]; exact hve, hsm2⟩⟩
            rw [hrc.2.2.2 j (by omega), hset.2.2.2.2 j (by omega) (by omega), hgz0 j hj0 hj1]
          by_cases hks : ctx = 1 ∧ etype = 51
          · have hkc : ((decide (ctx = 1)) && (decide (etype = 51))) = true := by
              simp only [hks.1, hks.2, decide_true, Bool.and_true]
            rw [dite_eq_left hkc]
            have hks_p := tls13_validate_key_share_ch_into_sound buf (p + 4) (p + 4 + elen) st hlen hgz
            by_cases hok1 : tls13_checked_tls13_seen_rc_typed
                (tls13_checked_validate_key_share_ch_into_typed buf (p + 4) (p + 4 + elen) st) = 1
            · rw [dite_eq_left hok1]
              have hvks := hks_p.2.2.2 hok1
              have hve : Tls13ValidExtension buf etype (p + 4) (p + 4 + elen) ctx := by
                rcases hks with ⟨rfl, rfl⟩
                unfold Tls13ValidExtension
                have ha51 : Tls13ExtAllowedInCtx 51 1 := (tls13_ext_allowed_in_ctx_iff 51 1).1 (by decide)
                refine ⟨ha51, by omega, by omega, by omega, ?_⟩
                simp only [show ¬ ((51 : Int) = 0) by omega, show ¬ ((51 : Int) = 13) by omega,
                           show ¬ ((51 : Int) = 16) by omega, show ¬ ((51 : Int) = 41) by omega,
                           show ¬ ((51 : Int) = 43) by omega, ↓reduceIte]
                exact ⟨hvks.2.1, hvks.2.2.2.1, hvks.2.2.2.2⟩
              exact ok_mark _ hks_p.1 hks_p.2.1 hks_p.2.2.1 hve
            · rw [dite_eq_right hok1]
              have hrc := st_set_rc_props (tls13_checked_validate_key_share_ch_into_typed buf (p + 4) (p + 4 + elen) st) (-7)
              have hrv := hrc.2.1 (by rw [hks_p.1]; omega)
              refine ⟨hrc.1.trans hks_p.1,
                      fun j hj0 hj1 => by rw [hrc.2.2.2 j (by omega)]; exact hks_p.2.2.1 j hj0 hj1,
                      fun _ => ⟨by rw [hrc.1, hks_p.1]; exact hlen, by omega, by omega, fun j hj0 hj1 hnz =>
                        hsm.2.1.2.2.2 j hj0 hj1 (by rwa [hrc.2.2.2 j hj0, hks_p.2.1 j hj0 hj1] at hnz)⟩,
                      fun h => by omega⟩
          · have hkc : ¬ (((decide (ctx = 1)) && (decide (etype = 51))) = true) := by
              intro h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h; exact hks h
            rw [dite_eq_right hkc]
            by_cases heb : tls13_checked_tls13_validate_ext_body_typed buf etype (p + 4) (p + 4 + elen) ctx = true
            · have hnf : ¬ ((!tls13_checked_tls13_validate_ext_body_typed buf etype (p + 4) (p + 4 + elen) ctx) = true) := by
                rw [heb]; decide
              rw [dite_eq_right hnf]
              exact ok_mark st rfl (fun _ _ _ => rfl) hgz (tls13_validate_ext_body_sound buf etype (p + 4) (p + 4 + elen) ctx heb)
            · have hnf : (!tls13_checked_tls13_validate_ext_body_typed buf etype (p + 4) (p + 4 + elen) ctx) = true := by
                cases h : tls13_checked_tls13_validate_ext_body_typed buf etype (p + 4) (p + 4 + elen) ctx
                · rfl
                · exact False.elim (heb h)
              rw [dite_eq_left hnf]; simpa only [het, hel] using fail_case (-7) (by omega)

private theorem extensions_loop_sound (m : Nat) :
    ∀ (buf : List Int) (pstart p end_v ctx : Int) (hasSv : Bool) (st : List Int) (es : List Int),
      0 ≤ pstart → pstart ≤ p → p ≤ end_v → end_v ≤ aU8VecLenTyped buf →
      1 ≤ ctx → ctx ≤ 6 →
      ExtChain buf pstart p es →
      SliceMatches st 1 es →
      (∀ j, 1094 ≤ j → j < 2187 → aI64VecRefTyped st j = 0) →
      let st' := tls13_checked_extensions_loop_typed buf pstart p end_v ctx hasSv st (m : Int) (by omega)
      aI64VecLenTyped st' = aI64VecLenTyped st ∧
      ScratchZero st' ∧
      (tls13_checked_tls13_seen_rc_typed st' = end_v ∨ tls13_checked_tls13_seen_rc_typed st' < 0) ∧
      (tls13_checked_tls13_seen_rc_typed st' = end_v →
        Tls13ValidExtStream buf ctx p end_v es hasSv) := by
  induction m with
  | zero =>
    intro buf pstart p end_v ctx hasSv st es hps0 hpsp hpe he hctx1 hctx6 hc hsm hgz; dsimp only
    rw [tls13_checked_extensions_loop_typed]
    have hcl := ext_reset_clears hc st hsm.2.1 hgz
    by_cases hdone : p = end_v
    · subst hdone; simp only [↓reduceDIte]
      by_cases hmsv : ctx ≤ 3 ∧ hasSv = false
      · have hmc : ((decide (ctx ≤ 3)) && (!hasSv)) = true := by
          simp only [hmsv.1, hmsv.2, decide_true, Bool.not_false, Bool.and_true]
        simp only [hmc, ↓reduceDIte]
        have hrc := st_set_rc_preserves_zero hcl.2 (-7)
        refine ⟨(st_set_rc_props _ _).1.trans hcl.1, hrc.1, Or.inr (by rw [hrc.2]; omega), fun h => by rw [hrc.2] at h; omega⟩
      · have hmc : ((decide (ctx ≤ 3)) && (!hasSv)) = false := by
          cases h : ((decide (ctx ≤ 3)) && (!hasSv))
          · rfl
          · simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq] at h; exact False.elim (hmsv h)
        simp only [hmc, Bool.false_eq_true, ↓reduceDIte]
        have hrc := st_set_rc_preserves_zero hcl.2 p
        have hsv_ok : ctx ≤ 3 → hasSv = true := fun h3 => by
          cases hb : hasSv
          · exact False.elim (hmsv ⟨h3, hb⟩)
          · rfl
        refine ⟨(st_set_rc_props _ _).1.trans hcl.1, hrc.1, Or.inl hrc.2, fun _ => Tls13ValidExtStream.nil p es hasSv hsv_ok⟩
    · simp only [hdone, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
      have hrc := st_set_rc_preserves_zero hcl.2 (-1)
      refine ⟨(st_set_rc_props _ _).1.trans hcl.1, hrc.1, Or.inr (by rw [hrc.2]; omega), fun h => by rw [hrc.2] at h; omega⟩
  | succ m ih =>
    intro buf pstart p end_v ctx hasSv st es hps0 hpsp hpe he hctx1 hctx6 hc hsm hgz; dsimp only
    rw [tls13_checked_extensions_loop_typed]
    by_cases hdone : p = end_v
    · subst hdone; simp only [↓reduceDIte]
      have hcl := ext_reset_clears hc st hsm.2.1 hgz
      by_cases hmsv : ctx ≤ 3 ∧ hasSv = false
      · have hmc : ((decide (ctx ≤ 3)) && (!hasSv)) = true := by
          simp only [hmsv.1, hmsv.2, decide_true, Bool.not_false, Bool.and_true]
        simp only [hmc, ↓reduceDIte]
        have hrc := st_set_rc_preserves_zero hcl.2 (-7)
        refine ⟨(st_set_rc_props _ _).1.trans hcl.1, hrc.1, Or.inr (by rw [hrc.2]; omega), fun h => by rw [hrc.2] at h; omega⟩
      · have hmc : ((decide (ctx ≤ 3)) && (!hasSv)) = false := by
          cases h : ((decide (ctx ≤ 3)) && (!hasSv))
          · rfl
          · simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq] at h; exact False.elim (hmsv h)
        simp only [hmc, Bool.false_eq_true, ↓reduceDIte]
        have hrc := st_set_rc_preserves_zero hcl.2 p
        have hsv_ok : ctx ≤ 3 → hasSv = true := fun h3 => by
          cases hb : hasSv
          · exact False.elim (hmsv ⟨h3, hb⟩)
          · rfl
        refine ⟨(st_set_rc_props _ _).1.trans hcl.1, hrc.1, Or.inl hrc.2, fun _ => Tls13ValidExtStream.nil p es hasSv hsv_ok⟩
    · simp only [hdone, show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte]
      have hent := ext_entry_next_into_props buf p end_v ctx st es (by omega) hpe he ⟨hctx1, hctx6⟩ hsm hgz
      by_cases hbad : tls13_checked_tls13_seen_rc_typed (tls13_checked_ext_entry_next_into_typed buf p end_v ctx st) ≤ p ∨
                      tls13_checked_tls13_seen_rc_typed (tls13_checked_ext_entry_next_into_typed buf p end_v ctx st) > end_v
      · have hbc : ((decide (tls13_checked_tls13_seen_rc_typed (tls13_checked_ext_entry_next_into_typed buf p end_v ctx st) ≤ p)) ||
                    (decide (tls13_checked_tls13_seen_rc_typed (tls13_checked_ext_entry_next_into_typed buf p end_v ctx st) > end_v))) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
        rw [dite_eq_left hbc]
        have hdneg : tls13_checked_tls13_seen_rc_typed (tls13_checked_ext_entry_next_into_typed buf p end_v ctx st) < 0 := by
          by_cases hge : tls13_checked_tls13_seen_rc_typed (tls13_checked_ext_entry_next_into_typed buf p end_v ctx st) < 0
          · exact hge
          · have hok := hent.2.2.2 (by omega)
            omega
        have hcl := ext_reset_clears hc _ (hent.2.2.1 hdneg) hent.2.1
        have hrc := st_set_rc_preserves_zero hcl.2
          (if _h : tls13_checked_tls13_seen_rc_typed (tls13_checked_ext_entry_next_into_typed buf p end_v ctx st) < 0 then
             tls13_checked_tls13_seen_rc_typed (tls13_checked_ext_entry_next_into_typed buf p end_v ctx st)
           else -1)
        have herr : (if _h : tls13_checked_tls13_seen_rc_typed (tls13_checked_ext_entry_next_into_typed buf p end_v ctx st) < 0 then
                       tls13_checked_tls13_seen_rc_typed (tls13_checked_ext_entry_next_into_typed buf p end_v ctx st)
                     else -1) < 0 := by split <;> omega
        refine ⟨(st_set_rc_props _ _).1.trans (hcl.1.trans hent.1), hrc.1,
                Or.inr (by rw [hrc.2]; exact herr), fun h => by rw [hrc.2] at h; omega⟩
      · have hbc : ¬ (((decide (tls13_checked_tls13_seen_rc_typed (tls13_checked_ext_entry_next_into_typed buf p end_v ctx st) ≤ p)) ||
                       (decide (tls13_checked_tls13_seen_rc_typed (tls13_checked_ext_entry_next_into_typed buf p end_v ctx st) > end_v))) = true) := by
          intro h; simp only [Bool.or_eq_true, decide_eq_true_eq] at h; exact hbad h
        rw [dite_eq_right hbc]
        simp only [show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
        have hok := hent.2.2.2 (by omega)
        have het_eq := get_u16be_eq buf p (by omega) (by omega)
        rw [het_eq]
        let etype := aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1)
        let elen := aU8VecRefTyped buf (p + 2) * 256 + aU8VecRefTyped buf (p + 3)
        have hor_eq : (if _h : hasSv = true then true else decide (etype = 43)) = (hasSv || decide (etype = 43)) := by
          cases hasSv <;> simp
        rw [hor_eq]
        have hc' : ExtChain buf pstart
            (tls13_checked_tls13_seen_rc_typed (tls13_checked_ext_entry_next_into_typed buf p end_v ctx st))
            (es ++ [etype]) :=
          hc.snoc (by omega) (by omega) (by omega) rfl rfl hok.2.2.1 hok.1
        have hrec := ih buf pstart
          (tls13_checked_tls13_seen_rc_typed (tls13_checked_ext_entry_next_into_typed buf p end_v ctx st))
          end_v ctx (hasSv || decide (etype = 43)) (tls13_checked_ext_entry_next_into_typed buf p end_v ctx st)
          (es ++ [etype]) hps0 (by omega) (by omega) he hctx1 hctx6 hc' hok.2.2.2.2.2.2 hent.2.1
        refine ⟨hrec.1.trans hent.1, hrec.2.1, hrec.2.2.1, fun hend => ?_⟩
        have htail := hrec.2.2.2 hend
        have hperm : ∀ p' e' (s1 s2 : List Int) (hs : Bool), (∀ x, x ∈ s1 ↔ x ∈ s2) →
            Tls13ValidExtStream buf ctx p' e' s1 hs → Tls13ValidExtStream buf ctx p' e' s2 hs := by
          intro p' e' s1 s2 hs heqv ht
          induction ht generalizing s2 with
          | nil q _ h_sv hok_sv => exact Tls13ValidExtStream.nil q s2 h_sv hok_sv
          | cons q e l e'' s1' h_sv hq0 hqf he' het' hel' hnm hpsk hve hrest iht =>
            exact Tls13ValidExtStream.cons q e l e'' s2 h_sv hq0 hqf he' het' hel'
              (fun hm => hnm ((heqv e).2 hm)) hpsk hve (iht (e :: s2) (fun x => by simp [heqv x]))
        have htail' := hperm _ end_v (es ++ [etype]) (etype :: es) (hasSv || decide (etype = 43))
          (fun x => by simp [or_comm]) htail
        rw [← hok.1] at htail'
        exact Tls13ValidExtStream.cons p etype elen end_v es hasSv (by omega) (by omega) he rfl rfl
          hok.2.2.2.1 (fun hp => by rw [hok.1]; exact hok.2.2.2.2.1 hp)
          (by rw [hok.1]; exact hok.2.2.2.2.2.1) htail'

theorem tls13_validate_extensions_into_sound (buf : List Int) (pos end_v ctx : Int) (st : List Int) :
    (aI64VecLenTyped st < 2187 →
      tls13_checked_tls13_seen_rc_typed (tls13_checked_tls13_validate_extensions_into_typed buf pos end_v ctx st) = -1) ∧
    (ScratchZero st →
      let st' := tls13_checked_tls13_validate_extensions_into_typed buf pos end_v ctx st
      aI64VecLenTyped st' = aI64VecLenTyped st ∧
      ScratchZero st' ∧
      (tls13_checked_tls13_seen_rc_typed st' = end_v ∨ tls13_checked_tls13_seen_rc_typed st' < 0) ∧
      (0 ≤ end_v → tls13_checked_tls13_seen_rc_typed st' = end_v →
        0 ≤ pos ∧ pos ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf ∧ 1 ≤ ctx ∧ ctx ≤ 6 ∧
        Tls13ValidExtStream buf ctx pos end_v [] false)) := by
  constructor
  · intro hsm
    unfold tls13_checked_tls13_validate_extensions_into_typed; dsimp only
    by_cases hbad : ((((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
                       (decide (end_v > aU8VecLenTyped buf))) || (decide (ctx < 1))) || (decide (ctx > 6))) = true
    · rw [dite_eq_left hbad]; exact st_set_rc_neg1_small st hsm
    · rw [dite_eq_right hbad, dite_eq_left hsm]; exact st_set_rc_neg1_small st hsm
  · intro hz; dsimp only; unfold tls13_checked_tls13_validate_extensions_into_typed; dsimp only
    by_cases hbad : pos < 0 ∨ end_v < 0 ∨ pos > end_v ∨ end_v > aU8VecLenTyped buf ∨ ctx < 1 ∨ ctx > 6
    · have hc : ((((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
                   (decide (end_v > aU8VecLenTyped buf))) || (decide (ctx < 1))) || (decide (ctx > 6))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [hc, ↓reduceDIte]
      have hrc := st_set_rc_preserves_zero hz (-1)
      refine ⟨(st_set_rc_props st (-1)).1, hrc.1, Or.inr (by rw [hrc.2]; omega), fun hend h => by rw [hrc.2] at h; omega⟩
    · have hc : ((((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
                   (decide (end_v > aU8VecLenTyped buf))) || (decide (ctx < 1))) || (decide (ctx > 6))) = false := by
        cases h : ((((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
                     (decide (end_v > aU8VecLenTyped buf))) || (decide (ctx < 1))) || (decide (ctx > 6)))
        · rfl
        · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
      simp only [hc, Bool.false_eq_true, show ¬ (aI64VecLenTyped st < 2187) by have := hz.1; omega, ↓reduceDIte]
      by_cases hdone : pos = end_v
      · subst hdone; simp only [↓reduceDIte]
        by_cases hle3 : ctx ≤ 3
        · simp only [hle3, ↓reduceDIte]
          have hrc := st_set_rc_preserves_zero hz (-7)
          refine ⟨(st_set_rc_props st (-7)).1, hrc.1, Or.inr (by rw [hrc.2]; omega), fun hend h => by rw [hrc.2] at h; omega⟩
        · simp only [hle3, ↓reduceDIte]
          have hrc := st_set_rc_preserves_zero hz pos
          refine ⟨(st_set_rc_props st pos).1, hrc.1, Or.inl hrc.2, fun _ _ =>
            ⟨by omega, by omega, by omega, by omega, by omega, Tls13ValidExtStream.nil pos [] false (fun h => by omega)⟩⟩
      · simp only [hdone, ↓reduceDIte]
        have hsm0 : SliceMatches st 1 [] := by
          have hw0 : SliceWordsU60 st 1 := scratchZero_to_sliceU60 (base := 1) hz (by omega) (by omega)
          refine ⟨hw0, ⟨hz.1, by omega, by omega, fun j hj0 hj1 hnz => False.elim (hnz (hz.2 j hj0 (by omega)))⟩,
                  fun e he0 he1 => ?_⟩
          rw [bitset_has_eval st 1 e hw0 he0 he1, hz.2 (1 + e / 60) (by omega) (by omega)]; simp
        have hgz : ∀ j, 1094 ≤ j → j < 2187 → aI64VecRefTyped st j = 0 := fun j hj0 hj1 => hz.2 j (by omega) hj1
        have hm : ((end_v - pos).toNat : Int) = end_v - pos := by omega
        have hlp := extensions_loop_sound (end_v - pos).toNat buf pos pos end_v ctx false st []
          (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (ExtChain.nil pos) hsm0 hgz
        simp only [hm] at hlp
        exact ⟨hlp.1, hlp.2.1, hlp.2.2.1, fun _ hok =>
          ⟨by omega, by omega, by omega, by omega, by omega, hlp.2.2.2 hok⟩⟩

theorem tls13_validate_extensions_sound (buf : List Int) (pos end_v ctx : Int) (hend : 0 ≤ end_v) :
    tls13_checked_tls13_validate_extensions_typed buf pos end_v ctx = end_v →
    0 ≤ pos ∧ pos ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf ∧ 1 ≤ ctx ∧ ctx ≤ 6 ∧
      Tls13ValidExtStream buf ctx pos end_v [] false := by
  intro hok
  unfold tls13_checked_tls13_validate_extensions_typed at hok; dsimp only at hok
  by_cases hbad : pos < 0 ∨ end_v < 0 ∨ pos > end_v ∨ end_v > aU8VecLenTyped buf ∨ ctx < 1 ∨ ctx > 6
  · have hc : ((((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
                 (decide (end_v > aU8VecLenTyped buf))) || (decide (ctx < 1))) || (decide (ctx > 6))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte] at hok; omega
  · have hc : ((((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
                 (decide (end_v > aU8VecLenTyped buf))) || (decide (ctx < 1))) || (decide (ctx > 6))) = false := by
      cases h : ((((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
                   (decide (end_v > aU8VecLenTyped buf))) || (decide (ctx < 1))) || (decide (ctx > 6)))
      · rfl
      · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte] at hok
    by_cases hdone : pos = end_v
    · subst hdone; simp only [↓reduceDIte] at hok
      by_cases hle3 : ctx ≤ 3
      · simp only [hle3, ↓reduceDIte] at hok; omega
      · exact ⟨by omega, by omega, by omega, by omega, by omega, Tls13ValidExtStream.nil pos [] false (fun h => by omega)⟩
    · simp only [hdone, ↓reduceDIte] at hok
      exact ((tls13_validate_extensions_into_sound buf pos end_v ctx tls13_checked_tls13_seen_make_typed).2
        tls13_seen_make_empty.1).2.2.2 hend hok

/-! ## Section 5: Independent RFC 8446 Section 4 Handshake Specifications & Zero-Alloc Theorems -/

/-- Independent RFC 8446 Section 4.4.2 CertificateEntry list inductive specification (`ctx = 6`). -/
inductive Tls13ValidCertEntries (buf : List Int) : Int → Int → Prop where
  | nil (p : Int) : Tls13ValidCertEntries buf p p
  | cons (p clen elen end_v : Int) :
      0 ≤ p → p + 3 + clen + 2 + elen ≤ end_v → end_v ≤ aU8VecLenTyped buf →
      aU8VecRefTyped buf p * 65536 + aU8VecRefTyped buf (p + 1) * 256 + aU8VecRefTyped buf (p + 2) = clen →
      1 ≤ clen →
      aU8VecRefTyped buf (p + 3 + clen) * 256 + aU8VecRefTyped buf (p + 3 + clen + 1) = elen →
      Tls13ValidExtStream buf 6 (p + 3 + clen + 2) (p + 3 + clen + 2 + elen) [] false →
      Tls13ValidCertEntries buf (p + 3 + clen + 2 + elen) end_v →
      Tls13ValidCertEntries buf p end_v

/-- Independent RFC 8446 Section 4.1.2 ClientHello body specification (`elen ≥ 8`, `ctx = 1`). -/
def Tls13ValidClientHello (buf : List Int) (bpos bend : Int) : Prop :=
  0 ≤ bpos ∧ bpos + 35 ≤ bend ∧ bend ≤ aU8VecLenTyped buf ∧
  aU8VecRefTyped buf bpos * 256 + aU8VecRefTyped buf (bpos + 1) = 771 ∧
  let sidLen := aU8VecRefTyped buf (bpos + 34)
  let csPos := bpos + 35 + sidLen
  sidLen ≤ 32 ∧ csPos + 2 ≤ bend ∧
  let csLen := aU8VecRefTyped buf csPos * 256 + aU8VecRefTyped buf (csPos + 1)
  let cmPos := csPos + 2 + csLen
  2 ≤ csLen ∧ csLen ≤ 65534 ∧ csLen % 2 = 0 ∧ cmPos + 4 ≤ bend ∧
  aU8VecRefTyped buf cmPos = 1 ∧ aU8VecRefTyped buf (cmPos + 1) = 0 ∧
  let elen := aU8VecRefTyped buf (cmPos + 2) * 256 + aU8VecRefTyped buf (cmPos + 3)
  8 ≤ elen ∧ cmPos + 4 + elen = bend ∧ Tls13ValidExtStream buf 1 (cmPos + 4) bend [] false

/-- Independent RFC 8446 Section 4.1.3 ServerHello / HelloRetryRequest body specification
    (`elen ≥ 6`; `ctx = 3` iff exact 32-byte SHA-256("HelloRetryRequest") random, else `ctx = 2`). -/
def Tls13ValidServerHello (buf : List Int) (bpos bend : Int) : Prop :=
  0 ≤ bpos ∧ bpos + 35 ≤ bend ∧ bend ≤ aU8VecLenTyped buf ∧
  aU8VecRefTyped buf bpos * 256 + aU8VecRefTyped buf (bpos + 1) = 771 ∧
  let sidLen := aU8VecRefTyped buf (bpos + 34)
  let csPos := bpos + 35 + sidLen
  sidLen ≤ 32 ∧ csPos + 5 ≤ bend ∧
  aU8VecRefTyped buf (csPos + 2) = 0 ∧
  let elen := aU8VecRefTyped buf (csPos + 3) * 256 + aU8VecRefTyped buf (csPos + 4)
  6 ≤ elen ∧ csPos + 5 + elen = bend ∧
  ((Tls13IsHrrRandom buf (bpos + 2) ∧ Tls13ValidExtStream buf 3 (csPos + 5) bend [] false) ∨
   (¬ Tls13IsHrrRandom buf (bpos + 2) ∧ Tls13ValidExtStream buf 2 (csPos + 5) bend [] false))

/-- Independent RFC 8446 Section 4.6.1 NewSessionTicket body specification (`elen ≤ 65534`, `ctx = 5`). -/
def Tls13ValidNewSessionTicket (buf : List Int) (bpos bend : Int) : Prop :=
  0 ≤ bpos ∧ bpos + 9 ≤ bend ∧ bend ≤ aU8VecLenTyped buf ∧
  aU8VecRefTyped buf bpos * 16777216 + aU8VecRefTyped buf (bpos + 1) * 65536 +
    aU8VecRefTyped buf (bpos + 2) * 256 + aU8VecRefTyped buf (bpos + 3) ≤ 604800 ∧
  let nlen := aU8VecRefTyped buf (bpos + 8)
  let tpos := bpos + 9 + nlen
  tpos + 2 ≤ bend ∧
  let tlen := aU8VecRefTyped buf tpos * 256 + aU8VecRefTyped buf (tpos + 1)
  let epos := tpos + 2 + tlen
  1 ≤ tlen ∧ epos + 2 ≤ bend ∧
  let elen := aU8VecRefTyped buf epos * 256 + aU8VecRefTyped buf (epos + 1)
  elen ≤ 65534 ∧ epos + 2 + elen = bend ∧ Tls13ValidExtStream buf 5 (epos + 2) bend [] false

/-- Independent RFC 8446 Section 4.3.1 EncryptedExtensions body specification (`ctx = 4`). -/
def Tls13ValidEncryptedExtensions (buf : List Int) (bpos bend : Int) : Prop :=
  0 ≤ bpos ∧ bpos + 2 ≤ bend ∧ bend ≤ aU8VecLenTyped buf ∧
  let elen := aU8VecRefTyped buf bpos * 256 + aU8VecRefTyped buf (bpos + 1)
  bpos + 2 + elen = bend ∧ Tls13ValidExtStream buf 4 (bpos + 2) bend [] false

/-- Independent RFC 8446 Section 4.4.2 Certificate body specification. -/
def Tls13ValidCertificate (buf : List Int) (bpos bend : Int) : Prop :=
  0 ≤ bpos ∧ bpos < bend ∧ bend ≤ aU8VecLenTyped buf ∧
  let ctxLen := aU8VecRefTyped buf bpos
  let lpos := bpos + 1 + ctxLen
  lpos + 3 ≤ bend ∧
  let llen := aU8VecRefTyped buf lpos * 65536 + aU8VecRefTyped buf (lpos + 1) * 256 + aU8VecRefTyped buf (lpos + 2)
  lpos + 3 + llen = bend ∧ Tls13ValidCertEntries buf (lpos + 3) bend

/-- Independent RFC 8446 Section 4 full handshake message specification covering all 8 core types
    (including RFC 8446 Section 8.4 SHA-256/384 Finished sizes 32/48). -/
def Tls13ValidHandshake (buf : List Int) (pos next : Int) : Prop :=
  0 ≤ pos ∧ pos + 4 ≤ next ∧ next ≤ aU8VecLenTyped buf ∧
  let mtype := aU8VecRefTyped buf pos
  let blen := aU8VecRefTyped buf (pos + 1) * 65536 + aU8VecRefTyped buf (pos + 2) * 256 + aU8VecRefTyped buf (pos + 3)
  next = pos + 4 + blen ∧
  ((mtype = 1 ∧ Tls13ValidClientHello buf (pos + 4) next) ∨
   (mtype = 2 ∧ Tls13ValidServerHello buf (pos + 4) next) ∨
   (mtype = 4 ∧ Tls13ValidNewSessionTicket buf (pos + 4) next) ∨
   (mtype = 8 ∧ Tls13ValidEncryptedExtensions buf (pos + 4) next) ∨
   (mtype = 11 ∧ Tls13ValidCertificate buf (pos + 4) next) ∨
   (mtype = 15 ∧ pos + 8 ≤ next ∧
     let slen := aU8VecRefTyped buf (pos + 6) * 256 + aU8VecRefTyped buf (pos + 7)
     1 ≤ slen ∧ pos + 8 + slen = next) ∨
   (mtype = 20 ∧ (blen = 32 ∨ blen = 48)) ∨
   (mtype = 24 ∧ blen = 1 ∧ (aU8VecRefTyped buf (pos + 4) = 0 ∨ aU8VecRefTyped buf (pos + 4) = 1)))

private theorem validate_ext_vec_into_props (buf : List Int) (pos bend ctx minE maxE : Int) (st : List Int)
    (hbounds : 0 ≤ pos ∧ pos ≤ bend ∧ bend ≤ aU8VecLenTyped buf) (hz : ScratchZero st) :
    let st' := tls13_checked_validate_ext_vec_into_typed buf pos bend ctx minE maxE st
    aI64VecLenTyped st' = aI64VecLenTyped st ∧
    ScratchZero st' ∧
    (tls13_checked_tls13_seen_rc_typed st' = bend ∨ tls13_checked_tls13_seen_rc_typed st' < 0) ∧
    (tls13_checked_tls13_seen_rc_typed st' = bend →
      pos + 2 ≤ bend ∧
      let elen := aU8VecRefTyped buf pos * 256 + aU8VecRefTyped buf (pos + 1)
      minE ≤ elen ∧ elen ≤ maxE ∧ pos + 2 + elen = bend ∧
      Tls13ValidExtStream buf ctx (pos + 2) bend [] false) := by
  dsimp only; unfold tls13_checked_validate_ext_vec_into_typed
  by_cases h2 : pos + 2 > bend
  · simp only [h2, ↓reduceDIte]
    have hrc := st_set_rc_preserves_zero hz (-1)
    exact ⟨(st_set_rc_props _ _).1, hrc.1, Or.inr (by rw [hrc.2]; omega), fun h => by rw [hrc.2] at h; omega⟩
  · simp only [h2, ↓reduceDIte]
    rw [get_u16be_eq buf pos hbounds.1 (by omega)]
    generalize hel : aU8VecRefTyped buf pos * 256 + aU8VecRefTyped buf (pos + 1) = elen
    by_cases hrg : elen < minE ∨ elen > maxE
    · have hc : ((decide (elen < minE)) || (decide (elen > maxE))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hrg
      simp only [hc, ↓reduceDIte]
      have hrc := st_set_rc_preserves_zero hz (-4)
      exact ⟨(st_set_rc_props _ _).1, hrc.1, Or.inr (by rw [hrc.2]; omega), fun h => by rw [hrc.2] at h; omega⟩
    · have hc : ((decide (elen < minE)) || (decide (elen > maxE))) = false := by
        cases h : ((decide (elen < minE)) || (decide (elen > maxE)))
        · rfl
        · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; exact False.elim (hrg h)
      simp only [hc, Bool.false_eq_true, ↓reduceDIte]
      by_cases heq : pos + 2 + elen = bend
      · simp only [heq, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        have hs := (tls13_validate_extensions_into_sound buf (pos + 2) bend ctx st).2 hz
        refine ⟨hs.1, hs.2.1, hs.2.2.1, fun hok => ?_⟩
        have hst := hs.2.2.2 (by omega) hok
        exact ⟨by omega, by omega, by omega, trivial, hst.2.2.2.2.2⟩
      · simp only [show (!decide (pos + 2 + elen = bend)) = true by simp only [heq, decide_false, Bool.not_false],
                   ↓reduceDIte]
        have hrc := st_set_rc_preserves_zero hz (-1)
        exact ⟨(st_set_rc_props _ _).1, hrc.1, Or.inr (by rw [hrc.2]; omega), fun h => by rw [hrc.2] at h; omega⟩

theorem tls13_validate_client_hello_into_sound (buf : List Int) (bpos bend : Int) (st : List Int)
    (hbounds : 0 ≤ bpos ∧ bpos ≤ bend ∧ bend ≤ aU8VecLenTyped buf) (hz : ScratchZero st) :
    let st' := tls13_checked_validate_client_hello_into_typed buf bpos bend st
    aI64VecLenTyped st' = aI64VecLenTyped st ∧
    ScratchZero st' ∧
    (tls13_checked_tls13_seen_rc_typed st' = bend ∨ tls13_checked_tls13_seen_rc_typed st' < 0) ∧
    (tls13_checked_tls13_seen_rc_typed st' = bend → Tls13ValidClientHello buf bpos bend) := by
  dsimp only; unfold tls13_checked_validate_client_hello_into_typed
  have fail : ∀ r : Int, r < 0 →
      let st' := tls13_checked_st_set_rc_typed st r
      aI64VecLenTyped st' = aI64VecLenTyped st ∧ ScratchZero st' ∧
      (tls13_checked_tls13_seen_rc_typed st' = bend ∨ tls13_checked_tls13_seen_rc_typed st' < 0) ∧
      (tls13_checked_tls13_seen_rc_typed st' = bend → Tls13ValidClientHello buf bpos bend) := fun r hr => by
    have hrc := st_set_rc_preserves_zero hz r
    exact ⟨(st_set_rc_props _ _).1, hrc.1, Or.inr (by rw [hrc.2]; omega), fun h => by rw [hrc.2] at h; omega⟩
  by_cases h35 : bpos + 35 > bend
  · simp only [h35, ↓reduceDIte]; exact fail (-1) (by omega)
  · simp only [h35, ↓reduceDIte]
    rw [get_u16be_eq buf bpos hbounds.1 (by omega)]
    by_cases hv : aU8VecRefTyped buf bpos * 256 + aU8VecRefTyped buf (bpos + 1) = 771
    · simp only [hv, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      rw [get_u8_eq buf (bpos + 34) (by omega) (by omega)]
      have hsb := u8Ref_bounds buf (bpos + 34)
      generalize hsid : aU8VecRefTyped buf (bpos + 34) = sidLen
      by_cases hsid32 : sidLen > 32
      · simp only [hsid32, ↓reduceDIte]; exact fail (-4) (by omega)
      · simp only [hsid32, ↓reduceDIte]
        by_cases hcs2 : bpos + 35 + sidLen + 2 > bend
        · simp only [hcs2, ↓reduceDIte]; exact fail (-1) (by omega)
        · simp only [hcs2, ↓reduceDIte]
          rw [get_u16be_eq buf (bpos + 35 + sidLen) (by omega) (by omega)]
          have hb0 := u8Ref_bounds buf (bpos + 35 + sidLen); have hb1 := u8Ref_bounds buf (bpos + 35 + sidLen + 1)
          generalize hcs : aU8VecRefTyped buf (bpos + 35 + sidLen) * 256 +
                           aU8VecRefTyped buf (bpos + 35 + sidLen + 1) = csLen
          rw [fmod_pos_eq csLen 2 (by omega)]
          by_cases hcsb : csLen < 2 ∨ csLen > 65534 ∨ csLen % 2 ≠ 0
          · have hc : (((decide (csLen < 2)) || (decide (csLen > 65534))) || (!decide (csLen % 2 = 0))) = true := by
              rcases hcsb with h1 | h2 | h3
              · simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inl (Or.inl h1)
              · simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inl (Or.inr h2)
              · simp only [Bool.or_eq_true, h3, decide_false, Bool.not_false, or_true]
            simp only [hc, ↓reduceDIte]; exact fail (-4) (by omega)
          · have hc : (((decide (csLen < 2)) || (decide (csLen > 65534))) || (!decide (csLen % 2 = 0))) = false := by
              cases h : (((decide (csLen < 2)) || (decide (csLen > 65534))) || (!decide (csLen % 2 = 0)))
              · rfl
              · simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not] at h
                rcases h with (h1 | h2) | h3 <;> exact False.elim (hcsb (by omega))
            simp only [hc, Bool.false_eq_true, ↓reduceDIte]
            by_cases hcm2 : bpos + 35 + sidLen + 2 + csLen + 2 > bend
            · simp only [hcm2, ↓reduceDIte]; exact fail (-1) (by omega)
            · simp only [hcm2, ↓reduceDIte]
              rw [get_u8_eq buf (bpos + 35 + sidLen + 2 + csLen) (by omega) (by omega),
                  get_u8_eq buf (bpos + 35 + sidLen + 2 + csLen + 1) (by omega) (by omega)]
              by_cases hcm1 : aU8VecRefTyped buf (bpos + 35 + sidLen + 2 + csLen) = 1
              · simp only [hcm1, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
                by_cases hcm0 : aU8VecRefTyped buf (bpos + 35 + sidLen + 2 + csLen + 1) = 0
                · simp only [hcm0, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
                  have hev := validate_ext_vec_into_props buf (bpos + 35 + sidLen + 2 + csLen + 2) bend 1 8 65535 st
                    ⟨by omega, by omega, hbounds.2.2⟩ hz
                  refine ⟨hev.1, hev.2.1, hev.2.2.1, fun hok => ?_⟩
                  have h' := hev.2.2.2 hok
                  rw [show bpos + 35 + sidLen + 2 + csLen + 2 + 1 = bpos + 35 + sidLen + 2 + csLen + 3 by omega,
                      show bpos + 35 + sidLen + 2 + csLen + 2 + 2 = bpos + 35 + sidLen + 2 + csLen + 4 by omega] at h'
                  unfold Tls13ValidClientHello; dsimp only; rw [hsid, hcs]
                  exact ⟨hbounds.1, by omega, hbounds.2.2, hv, by omega, by omega,
                         by omega, by omega, by omega, by omega, hcm1, hcm0, h'.2.1, h'.2.2.2.1, h'.2.2.2.2⟩
                · simp only [show (!decide (aU8VecRefTyped buf (bpos + 35 + sidLen + 2 + csLen + 1) = 0)) = true by
                               simp only [hcm0, decide_false, Bool.not_false], ↓reduceDIte]; exact fail (-5) (by omega)
              · simp only [show (!decide (aU8VecRefTyped buf (bpos + 35 + sidLen + 2 + csLen) = 1)) = true by
                             simp only [hcm1, decide_false, Bool.not_false], ↓reduceDIte]; exact fail (-5) (by omega)
    · simp only [show (!decide (aU8VecRefTyped buf bpos * 256 + aU8VecRefTyped buf (bpos + 1) = 771)) = true by
                   simp only [hv, decide_false, Bool.not_false], ↓reduceDIte]; exact fail (-3) (by omega)

theorem tls13_validate_server_hello_into_sound (buf : List Int) (bpos bend : Int) (st : List Int)
    (hbounds : 0 ≤ bpos ∧ bpos ≤ bend ∧ bend ≤ aU8VecLenTyped buf) (hz : ScratchZero st) :
    let st' := tls13_checked_validate_server_hello_into_typed buf bpos bend st
    aI64VecLenTyped st' = aI64VecLenTyped st ∧
    ScratchZero st' ∧
    (tls13_checked_tls13_seen_rc_typed st' = bend ∨ tls13_checked_tls13_seen_rc_typed st' < 0) ∧
    (tls13_checked_tls13_seen_rc_typed st' = bend → Tls13ValidServerHello buf bpos bend) := by
  dsimp only; unfold tls13_checked_validate_server_hello_into_typed
  have fail : ∀ r : Int, r < 0 →
      let st' := tls13_checked_st_set_rc_typed st r
      aI64VecLenTyped st' = aI64VecLenTyped st ∧ ScratchZero st' ∧
      (tls13_checked_tls13_seen_rc_typed st' = bend ∨ tls13_checked_tls13_seen_rc_typed st' < 0) ∧
      (tls13_checked_tls13_seen_rc_typed st' = bend → Tls13ValidServerHello buf bpos bend) := fun r hr => by
    have hrc := st_set_rc_preserves_zero hz r
    exact ⟨(st_set_rc_props _ _).1, hrc.1, Or.inr (by rw [hrc.2]; omega), fun h => by rw [hrc.2] at h; omega⟩
  by_cases h35 : bpos + 35 > bend
  · simp only [h35, ↓reduceDIte]; exact fail (-1) (by omega)
  · simp only [h35, ↓reduceDIte]
    rw [get_u16be_eq buf bpos hbounds.1 (by omega)]
    by_cases hv : aU8VecRefTyped buf bpos * 256 + aU8VecRefTyped buf (bpos + 1) = 771
    · simp only [hv, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      rw [get_u8_eq buf (bpos + 34) (by omega) (by omega)]
      have hsb := u8Ref_bounds buf (bpos + 34)
      generalize hsid : aU8VecRefTyped buf (bpos + 34) = sidLen
      by_cases hsid32 : sidLen > 32
      · simp only [hsid32, ↓reduceDIte]; exact fail (-4) (by omega)
      · simp only [hsid32, ↓reduceDIte]
        by_cases hcs3 : bpos + 35 + sidLen + 3 > bend
        · simp only [hcs3, ↓reduceDIte]; exact fail (-1) (by omega)
        · simp only [hcs3, ↓reduceDIte]
          rw [get_u8_eq buf (bpos + 35 + sidLen + 2) (by omega) (by omega)]
          by_cases hcm0 : aU8VecRefTyped buf (bpos + 35 + sidLen + 2) = 0
          · simp only [hcm0, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
            by_cases hhrr : tls13_checked_tls13_hrr_random_p_typed buf (bpos + 2) = true
            · simp only [hhrr, ↓reduceDIte]
              have hev := validate_ext_vec_into_props buf (bpos + 35 + sidLen + 3) bend 3 6 65535 st
                ⟨by omega, by omega, hbounds.2.2⟩ hz
              refine ⟨hev.1, hev.2.1, hev.2.2.1, fun hok => ?_⟩
              have h' := hev.2.2.2 hok
              rw [show bpos + 35 + sidLen + 3 + 1 = bpos + 35 + sidLen + 4 by omega,
                  show bpos + 35 + sidLen + 3 + 2 = bpos + 35 + sidLen + 5 by omega] at h'
              unfold Tls13ValidServerHello; dsimp only; rw [hsid]
              exact ⟨hbounds.1, by omega, hbounds.2.2, hv, by omega, by omega, hcm0,
                     h'.2.1, h'.2.2.2.1, Or.inl ⟨(tls13_hrr_random_iff buf (bpos + 2)).1 hhrr, h'.2.2.2.2⟩⟩
            · simp only [hhrr, ↓reduceDIte]
              have hev := validate_ext_vec_into_props buf (bpos + 35 + sidLen + 3) bend 2 6 65535 st
                ⟨by omega, by omega, hbounds.2.2⟩ hz
              refine ⟨hev.1, hev.2.1, hev.2.2.1, fun hok => ?_⟩
              have h' := hev.2.2.2 hok
              rw [show bpos + 35 + sidLen + 3 + 1 = bpos + 35 + sidLen + 4 by omega,
                  show bpos + 35 + sidLen + 3 + 2 = bpos + 35 + sidLen + 5 by omega] at h'
              unfold Tls13ValidServerHello; dsimp only; rw [hsid]
              exact ⟨hbounds.1, by omega, hbounds.2.2, hv, by omega, by omega, hcm0,
                     h'.2.1, h'.2.2.2.1, Or.inr ⟨fun hr => hhrr ((tls13_hrr_random_iff buf (bpos + 2)).2 hr), h'.2.2.2.2⟩⟩
          · simp only [show (!decide (aU8VecRefTyped buf (bpos + 35 + sidLen + 2) = 0)) = true by
                         simp only [hcm0, decide_false, Bool.not_false], ↓reduceDIte]; exact fail (-5) (by omega)
    · simp only [show (!decide (aU8VecRefTyped buf bpos * 256 + aU8VecRefTyped buf (bpos + 1) = 771)) = true by
                   simp only [hv, decide_false, Bool.not_false], ↓reduceDIte]; exact fail (-3) (by omega)

theorem tls13_validate_new_session_ticket_into_sound (buf : List Int) (bpos bend : Int) (st : List Int)
    (hbounds : 0 ≤ bpos ∧ bpos ≤ bend ∧ bend ≤ aU8VecLenTyped buf) (hz : ScratchZero st) :
    let st' := tls13_checked_validate_new_session_ticket_into_typed buf bpos bend st
    aI64VecLenTyped st' = aI64VecLenTyped st ∧
    ScratchZero st' ∧
    (tls13_checked_tls13_seen_rc_typed st' = bend ∨ tls13_checked_tls13_seen_rc_typed st' < 0) ∧
    (tls13_checked_tls13_seen_rc_typed st' = bend → Tls13ValidNewSessionTicket buf bpos bend) := by
  dsimp only; unfold tls13_checked_validate_new_session_ticket_into_typed
  have fail : ∀ r : Int, r < 0 →
      let st' := tls13_checked_st_set_rc_typed st r
      aI64VecLenTyped st' = aI64VecLenTyped st ∧ ScratchZero st' ∧
      (tls13_checked_tls13_seen_rc_typed st' = bend ∨ tls13_checked_tls13_seen_rc_typed st' < 0) ∧
      (tls13_checked_tls13_seen_rc_typed st' = bend → Tls13ValidNewSessionTicket buf bpos bend) := fun r hr => by
    have hrc := st_set_rc_preserves_zero hz r
    exact ⟨(st_set_rc_props _ _).1, hrc.1, Or.inr (by rw [hrc.2]; omega), fun h => by rw [hrc.2] at h; omega⟩
  by_cases h9 : bpos + 9 > bend
  · simp only [h9, ↓reduceDIte]; exact fail (-1) (by omega)
  · simp only [h9, ↓reduceDIte]
    rw [get_u32be_eq buf bpos hbounds.1 (by omega)]
    by_cases hlt : aU8VecRefTyped buf bpos * 16777216 + aU8VecRefTyped buf (bpos + 1) * 65536 +
                   aU8VecRefTyped buf (bpos + 2) * 256 + aU8VecRefTyped buf (bpos + 3) > 604800
    · simp only [hlt, ↓reduceDIte]; exact fail (-4) (by omega)
    · simp only [hlt, ↓reduceDIte]
      rw [get_u8_eq buf (bpos + 8) (by omega) (by omega)]
      have hnb := u8Ref_bounds buf (bpos + 8)
      generalize hnl : aU8VecRefTyped buf (bpos + 8) = nlen
      by_cases ht2 : bpos + 9 + nlen + 2 > bend
      · simp only [ht2, ↓reduceDIte]; exact fail (-1) (by omega)
      · simp only [ht2, ↓reduceDIte]
        rw [get_u16be_eq buf (bpos + 9 + nlen) (by omega) (by omega)]
        generalize htl : aU8VecRefTyped buf (bpos + 9 + nlen) * 256 +
                         aU8VecRefTyped buf (bpos + 9 + nlen + 1) = tlen
        by_cases htb : tlen < 1 ∨ bpos + 9 + nlen + 2 + tlen > bend
        · have hc : ((decide (tlen < 1)) || (decide (bpos + 9 + nlen + 2 + tlen > bend))) = true := by
            simp only [Bool.or_eq_true, decide_eq_true_eq]; exact htb
          simp only [hc, ↓reduceDIte]; exact fail (-4) (by omega)
        · have hc : ((decide (tlen < 1)) || (decide (bpos + 9 + nlen + 2 + tlen > bend))) = false := by
            cases h : ((decide (tlen < 1)) || (decide (bpos + 9 + nlen + 2 + tlen > bend)))
            · rfl
            · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; exact False.elim (htb h)
          simp only [hc, Bool.false_eq_true, ↓reduceDIte]
          have hev := validate_ext_vec_into_props buf (bpos + 9 + nlen + 2 + tlen) bend 5 0 65534 st
            ⟨by omega, by omega, hbounds.2.2⟩ hz
          refine ⟨hev.1, hev.2.1, hev.2.2.1, fun hok => ?_⟩
          have h' := hev.2.2.2 hok
          unfold Tls13ValidNewSessionTicket; dsimp only; rw [hnl, htl]
          exact ⟨hbounds.1, by omega, hbounds.2.2, by omega, by omega, by omega, h'.1,
                 h'.2.2.1, h'.2.2.2.1, h'.2.2.2.2⟩

theorem tls13_validate_encrypted_extensions_into_sound (buf : List Int) (bpos bend : Int) (st : List Int)
    (hbounds : 0 ≤ bpos ∧ bpos ≤ bend ∧ bend ≤ aU8VecLenTyped buf) (hz : ScratchZero st) :
    let st' := tls13_checked_validate_ext_vec_into_typed buf bpos bend 4 0 65535 st
    aI64VecLenTyped st' = aI64VecLenTyped st ∧
    ScratchZero st' ∧
    (tls13_checked_tls13_seen_rc_typed st' = bend ∨ tls13_checked_tls13_seen_rc_typed st' < 0) ∧
    (tls13_checked_tls13_seen_rc_typed st' = bend → Tls13ValidEncryptedExtensions buf bpos bend) := by
  have hev := validate_ext_vec_into_props buf bpos bend 4 0 65535 st hbounds hz
  exact ⟨hev.1, hev.2.1, hev.2.2.1, fun hok =>
    let h' := hev.2.2.2 hok
    ⟨hbounds.1, h'.1, hbounds.2.2, h'.2.2.2.1, h'.2.2.2.2⟩⟩

private theorem cert_entry_next_into_props (buf : List Int) (p end_v : Int) (st : List Int)
    (hp0 : 0 ≤ p) (hpe : p ≤ end_v) (he : end_v ≤ aU8VecLenTyped buf) (hz : ScratchZero st) :
    let st1 := tls13_checked_cert_entry_next_into_typed buf p end_v st
    let nxt := tls13_checked_tls13_seen_rc_typed st1
    aI64VecLenTyped st1 = aI64VecLenTyped st ∧
    ScratchZero st1 ∧
    (nxt > p →
      let clen := aU8VecRefTyped buf p * 65536 + aU8VecRefTyped buf (p + 1) * 256 + aU8VecRefTyped buf (p + 2)
      let elen := aU8VecRefTyped buf (p + 3 + clen) * 256 + aU8VecRefTyped buf (p + 3 + clen + 1)
      1 ≤ clen ∧ p + 3 + clen + 2 + elen = nxt ∧ nxt ≤ end_v ∧
      Tls13ValidExtStream buf 6 (p + 3 + clen + 2) nxt [] false) := by
  dsimp only; unfold tls13_checked_cert_entry_next_into_typed
  have fail : ∀ r : Int, r < 0 →
      let st1 := tls13_checked_st_set_rc_typed st r
      aI64VecLenTyped st1 = aI64VecLenTyped st ∧ ScratchZero st1 ∧
      (tls13_checked_tls13_seen_rc_typed st1 > p →
        let clen := aU8VecRefTyped buf p * 65536 + aU8VecRefTyped buf (p + 1) * 256 + aU8VecRefTyped buf (p + 2)
        let elen := aU8VecRefTyped buf (p + 3 + clen) * 256 + aU8VecRefTyped buf (p + 3 + clen + 1)
        1 ≤ clen ∧ p + 3 + clen + 2 + elen = tls13_checked_tls13_seen_rc_typed st1 ∧
        tls13_checked_tls13_seen_rc_typed st1 ≤ end_v ∧
        Tls13ValidExtStream buf 6 (p + 3 + clen + 2) (tls13_checked_tls13_seen_rc_typed st1) [] false) := fun r hr => by
    have hrc := st_set_rc_preserves_zero hz r
    exact ⟨(st_set_rc_props _ _).1, hrc.1, fun h => by rw [hrc.2] at h; omega⟩
  by_cases h3 : p + 3 > end_v
  · simp only [h3, ↓reduceDIte]; exact fail (-1) (by omega)
  · simp only [h3, ↓reduceDIte]
    rw [get_u24be_eq buf p hp0 (by omega)]
    have hb0 := u8Ref_bounds buf p; have hb1 := u8Ref_bounds buf (p + 1); have hb2 := u8Ref_bounds buf (p + 2)
    generalize hcl : aU8VecRefTyped buf p * 65536 + aU8VecRefTyped buf (p + 1) * 256 + aU8VecRefTyped buf (p + 2) = clen
    by_cases hcl1 : clen < 1
    · simp only [hcl1, ↓reduceDIte]; simpa only [hcl] using fail (-4) (by omega)
    · simp only [hcl1, ↓reduceDIte]
      by_cases he2 : p + 3 + clen + 2 > end_v
      · simp only [he2, ↓reduceDIte]; simpa only [hcl] using fail (-1) (by omega)
      · simp only [he2, ↓reduceDIte]
        rw [get_u16be_eq buf (p + 3 + clen) (by omega) (by omega)]
        have heb0 := u8Ref_bounds buf (p + 3 + clen); have heb1 := u8Ref_bounds buf (p + 3 + clen + 1)
        generalize hel : aU8VecRefTyped buf (p + 3 + clen) * 256 + aU8VecRefTyped buf (p + 3 + clen + 1) = elen
        by_cases hfit : p + 3 + clen + 2 + elen > end_v
        · simp only [hfit, ↓reduceDIte]; simpa only [hcl, hel] using fail (-1) (by omega)
        · simp only [hfit, ↓reduceDIte]
          have hstep : ∀ c : Int, c = 6 →
              let r := tls13_checked_tls13_validate_extensions_into_typed buf (p + 3 + clen + 2) (p + 3 + clen + 2 + elen) c st
              aI64VecLenTyped r = aI64VecLenTyped st ∧ ScratchZero r ∧
              (tls13_checked_tls13_seen_rc_typed r > p →
                1 ≤ clen ∧ p + 3 + clen + 2 + elen = tls13_checked_tls13_seen_rc_typed r ∧
                tls13_checked_tls13_seen_rc_typed r ≤ end_v ∧
                Tls13ValidExtStream buf 6 (p + 3 + clen + 2) (tls13_checked_tls13_seen_rc_typed r) [] false) := by
            rintro c rfl
            have hs := (tls13_validate_extensions_into_sound buf (p + 3 + clen + 2) (p + 3 + clen + 2 + elen) 6 st).2 hz
            refine ⟨hs.1, hs.2.1, fun hgt => ?_⟩
            have hrc_eq : tls13_checked_tls13_seen_rc_typed
                (tls13_checked_tls13_validate_extensions_into_typed buf (p + 3 + clen + 2) (p + 3 + clen + 2 + elen) 6 st) =
                p + 3 + clen + 2 + elen := by
              rcases hs.2.2.1 with h1 | h2
              · exact h1
              · omega
            have hst := hs.2.2.2 (by omega) hrc_eq
            exact ⟨by omega, hrc_eq.symm, by omega, by rw [hrc_eq]; exact hst.2.2.2.2.2⟩
          apply hstep; rfl

theorem tls13_cert_entries_loop_into_sound (m : Nat) :
    ∀ (buf : List Int) (p end_v : Int) (st : List Int),
      0 ≤ p → p ≤ end_v → end_v ≤ aU8VecLenTyped buf → ScratchZero st →
      let st' := tls13_checked_cert_entries_loop_into_typed buf p end_v st (m : Int) (by omega)
      aI64VecLenTyped st' = aI64VecLenTyped st ∧
      ScratchZero st' ∧
      (tls13_checked_tls13_seen_rc_typed st' = end_v ∨ tls13_checked_tls13_seen_rc_typed st' < 0) ∧
      (tls13_checked_tls13_seen_rc_typed st' = end_v → Tls13ValidCertEntries buf p end_v) := by
  induction m with
  | zero =>
    intro buf p end_v st hp0 hpe he hz; dsimp only
    rw [tls13_checked_cert_entries_loop_into_typed]
    by_cases hdone : p = end_v
    · subst hdone; simp only [↓reduceDIte]
      have hrc := st_set_rc_preserves_zero hz p
      exact ⟨(st_set_rc_props _ _).1, hrc.1, Or.inl hrc.2, fun _ => Tls13ValidCertEntries.nil p⟩
    · simp only [hdone, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
      have hrc := st_set_rc_preserves_zero hz (-1)
      exact ⟨(st_set_rc_props _ _).1, hrc.1, Or.inr (by rw [hrc.2]; omega), fun h => by rw [hrc.2] at h; omega⟩
  | succ m ih =>
    intro buf p end_v st hp0 hpe he hz; dsimp only
    rw [tls13_checked_cert_entries_loop_into_typed]
    by_cases hdone : p = end_v
    · subst hdone; simp only [↓reduceDIte]
      have hrc := st_set_rc_preserves_zero hz p
      exact ⟨(st_set_rc_props _ _).1, hrc.1, Or.inl hrc.2, fun _ => Tls13ValidCertEntries.nil p⟩
    · simp only [hdone, show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte]
      have hent := cert_entry_next_into_props buf p end_v st hp0 hpe he hz
      by_cases hbad : tls13_checked_tls13_seen_rc_typed (tls13_checked_cert_entry_next_into_typed buf p end_v st) ≤ p ∨
                      tls13_checked_tls13_seen_rc_typed (tls13_checked_cert_entry_next_into_typed buf p end_v st) > end_v
      · have hbc : ((decide (tls13_checked_tls13_seen_rc_typed (tls13_checked_cert_entry_next_into_typed buf p end_v st) ≤ p)) ||
                    (decide (tls13_checked_tls13_seen_rc_typed (tls13_checked_cert_entry_next_into_typed buf p end_v st) > end_v))) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
        rw [dite_eq_left hbc]
        by_cases hneg : tls13_checked_tls13_seen_rc_typed (tls13_checked_cert_entry_next_into_typed buf p end_v st) < 0
        · rw [dite_eq_left hneg]
          exact ⟨hent.1, hent.2.1, Or.inr hneg, fun h => by omega⟩
        · rw [dite_eq_right hneg]
          have hrc := st_set_rc_preserves_zero hent.2.1 (-1)
          exact ⟨(st_set_rc_props _ _).1.trans hent.1, hrc.1, Or.inr (by rw [hrc.2]; omega), fun h => by rw [hrc.2] at h; omega⟩
      · have hbc : ¬ (((decide (tls13_checked_tls13_seen_rc_typed (tls13_checked_cert_entry_next_into_typed buf p end_v st) ≤ p)) ||
                       (decide (tls13_checked_tls13_seen_rc_typed (tls13_checked_cert_entry_next_into_typed buf p end_v st) > end_v))) = true) := by
          intro h; simp only [Bool.or_eq_true, decide_eq_true_eq] at h; exact hbad h
        rw [dite_eq_right hbc]
        simp only [show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
        have hok := hent.2.2 (by omega)
        have hrec := ih buf (tls13_checked_tls13_seen_rc_typed (tls13_checked_cert_entry_next_into_typed buf p end_v st))
          end_v (tls13_checked_cert_entry_next_into_typed buf p end_v st) (by omega) (by omega) he hent.2.1
        refine ⟨hrec.1.trans hent.1, hrec.2.1, hrec.2.2.1, fun hend => ?_⟩
        have htail := hrec.2.2.2 hend
        rw [← hok.2.1] at htail
        exact Tls13ValidCertEntries.cons p _ _ end_v hp0 (by omega) he rfl hok.1 rfl
          (by rw [hok.2.1]; exact hok.2.2.2) htail

theorem tls13_validate_certificate_into_sound (buf : List Int) (bpos bend : Int) (st : List Int)
    (hbounds : 0 ≤ bpos ∧ bpos ≤ bend ∧ bend ≤ aU8VecLenTyped buf) (hz : ScratchZero st) :
    let st' := tls13_checked_validate_certificate_into_typed buf bpos bend st
    aI64VecLenTyped st' = aI64VecLenTyped st ∧
    ScratchZero st' ∧
    (tls13_checked_tls13_seen_rc_typed st' = bend ∨ tls13_checked_tls13_seen_rc_typed st' < 0) ∧
    (tls13_checked_tls13_seen_rc_typed st' = bend → Tls13ValidCertificate buf bpos bend) := by
  dsimp only; unfold tls13_checked_validate_certificate_into_typed
  have fail : ∀ r : Int, r < 0 →
      let st' := tls13_checked_st_set_rc_typed st r
      aI64VecLenTyped st' = aI64VecLenTyped st ∧ ScratchZero st' ∧
      (tls13_checked_tls13_seen_rc_typed st' = bend ∨ tls13_checked_tls13_seen_rc_typed st' < 0) ∧
      (tls13_checked_tls13_seen_rc_typed st' = bend → Tls13ValidCertificate buf bpos bend) := fun r hr => by
    have hrc := st_set_rc_preserves_zero hz r
    exact ⟨(st_set_rc_props _ _).1, hrc.1, Or.inr (by rw [hrc.2]; omega), fun h => by rw [hrc.2] at h; omega⟩
  by_cases hge : bpos ≥ bend
  · simp only [hge, ↓reduceDIte]; exact fail (-1) (by omega)
  · simp only [hge, ↓reduceDIte]
    have hctx_eq := get_u8_eq buf bpos hbounds.1 (by omega)
    have hcb := get_u8_bounds buf bpos
    by_cases hl3 : bpos + 1 + tls13_checked_get_u8_typed buf bpos + 3 > bend
    · simp only [hl3, ↓reduceDIte]; exact fail (-1) (by omega)
    · simp only [hl3, ↓reduceDIte]
      have hll_eq := get_u24be_eq buf (bpos + 1 + tls13_checked_get_u8_typed buf bpos) (by omega) (by omega)
      by_cases heq : bpos + 1 + tls13_checked_get_u8_typed buf bpos + 3 +
                     tls13_checked_get_u24be_typed buf (bpos + 1 + tls13_checked_get_u8_typed buf bpos) = bend
      · simp only [heq, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        have hm : ((bend - (bpos + 1 + tls13_checked_get_u8_typed buf bpos + 3)).toNat : Int) =
                  bend - (bpos + 1 + tls13_checked_get_u8_typed buf bpos + 3) := by omega
        have hlp := tls13_cert_entries_loop_into_sound (bend - (bpos + 1 + tls13_checked_get_u8_typed buf bpos + 3)).toNat buf
          (bpos + 1 + tls13_checked_get_u8_typed buf bpos + 3) bend st (by omega) (by omega) hbounds.2.2 hz
        simp only [hm] at hlp
        refine ⟨hlp.1, hlp.2.1, hlp.2.2.1, fun hok => ?_⟩
        unfold Tls13ValidCertificate; dsimp only
        rw [← hctx_eq, ← hll_eq]
        exact ⟨hbounds.1, by omega, hbounds.2.2, by omega, heq, hlp.2.2.2 hok⟩
      · simp only [show (!decide (bpos + 1 + tls13_checked_get_u8_typed buf bpos + 3 +
                                  tls13_checked_get_u24be_typed buf (bpos + 1 + tls13_checked_get_u8_typed buf bpos) = bend)) = true by
                     simp only [heq, decide_false, Bool.not_false], ↓reduceDIte]; exact fail (-1) (by omega)

theorem tls13_validate_cert_verify_iff (buf : List Int) (bpos bend : Int)
    (hbounds : 0 ≤ bpos ∧ bpos ≤ bend ∧ bend ≤ aU8VecLenTyped buf) :
    tls13_checked_validate_cert_verify_typed buf bpos bend = bend ↔
      (bpos + 4 ≤ bend ∧
       let slen := aU8VecRefTyped buf (bpos + 2) * 256 + aU8VecRefTyped buf (bpos + 3)
       1 ≤ slen ∧ bpos + 4 + slen = bend) := by
  unfold tls13_checked_validate_cert_verify_typed
  by_cases h4 : bpos + 4 > bend
  · simp only [h4, ↓reduceDIte]; constructor <;> intro h <;> omega
  · simp only [h4, ↓reduceDIte]
    rw [get_u16be_eq buf (bpos + 2) (by omega) (by omega), show bpos + 2 + 1 = bpos + 3 by omega]
    generalize hsl : aU8VecRefTyped buf (bpos + 2) * 256 + aU8VecRefTyped buf (bpos + 3) = slen
    by_cases hok : 1 ≤ slen ∧ bpos + 4 + slen = bend
    · have hc : ((decide (slen ≥ 1)) && (decide (bpos + 4 + slen = bend))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp only [hc, ↓reduceDIte]; exact ⟨fun _ => ⟨by omega, hok.1, hok.2⟩, fun _ => trivial⟩
    · have hc : ((decide (slen ≥ 1)) && (decide (bpos + 4 + slen = bend))) = false := by
        cases h : ((decide (slen ≥ 1)) && (decide (bpos + 4 + slen = bend)))
        · rfl
        · simp only [Bool.and_eq_true, decide_eq_true_eq] at h; exact False.elim (hok ⟨by omega, h.2⟩)
      simp only [hc, Bool.false_eq_true, ↓reduceDIte]
      exact ⟨fun h => by omega, fun h => False.elim (hok ⟨h.2.1, h.2.2⟩)⟩

theorem tls13_validate_finished_iff (bpos bend : Int) (hb0 : 0 ≤ bend) :
    tls13_checked_validate_finished_typed bpos bend = bend ↔
      (bend - bpos = 32 ∨ bend - bpos = 48) := by
  unfold tls13_checked_validate_finished_typed; dsimp only
  by_cases h : bend - bpos = 32 ∨ bend - bpos = 48
  · have hc : ((decide (bend - bpos = 32)) || (decide (bend - bpos = 48))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h
    simp only [hc, ↓reduceDIte]; exact ⟨fun _ => h, fun _ => trivial⟩
  · have hc : ((decide (bend - bpos = 32)) || (decide (bend - bpos = 48))) = false := by
      cases hh : ((decide (bend - bpos = 32)) || (decide (bend - bpos = 48)))
      · rfl
      · simp only [Bool.or_eq_true, decide_eq_true_eq] at hh; exact False.elim (h hh)
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    exact ⟨fun hx => by omega, fun hx => False.elim (h hx)⟩

theorem tls13_validate_key_update_iff (buf : List Int) (bpos bend : Int)
    (hbounds : 0 ≤ bpos ∧ bpos ≤ bend ∧ bend ≤ aU8VecLenTyped buf) :
    tls13_checked_validate_key_update_typed buf bpos bend = bend ↔
      (bend - bpos = 1 ∧ (aU8VecRefTyped buf bpos = 0 ∨ aU8VecRefTyped buf bpos = 1)) := by
  unfold tls13_checked_validate_key_update_typed
  by_cases h1 : bend - bpos = 1
  · simp only [h1, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [get_u8_eq buf bpos hbounds.1 (by omega)]
    by_cases hv : aU8VecRefTyped buf bpos = 0 ∨ aU8VecRefTyped buf bpos = 1
    · have hc : ((decide (aU8VecRefTyped buf bpos = 0)) || (decide (aU8VecRefTyped buf bpos = 1))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hv
      simp only [hc, ↓reduceDIte]; exact ⟨fun _ => ⟨trivial, hv⟩, fun _ => trivial⟩
    · have hc : ((decide (aU8VecRefTyped buf bpos = 0)) || (decide (aU8VecRefTyped buf bpos = 1))) = false := by
        cases h : ((decide (aU8VecRefTyped buf bpos = 0)) || (decide (aU8VecRefTyped buf bpos = 1)))
        · rfl
        · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; exact False.elim (hv h)
      simp only [hc, Bool.false_eq_true, ↓reduceDIte]
      exact ⟨fun hx => by omega, fun hx => False.elim (hv hx.2)⟩
  · simp only [show (!decide (bend - bpos = 1)) = true by simp only [h1, decide_false, Bool.not_false], ↓reduceDIte]
    constructor <;> intro hx <;> omega

theorem tls13_validate_key_update_err_exact (buf : List Int) (bpos bend : Int)
    (hbounds : 0 ≤ bpos ∧ bpos ≤ bend ∧ bend ≤ aU8VecLenTyped buf) :
    (bend - bpos ≠ 1 → tls13_checked_validate_key_update_typed buf bpos bend = -4) ∧
    (bend - bpos = 1 ∧ aU8VecRefTyped buf bpos ≠ 0 ∧ aU8VecRefTyped buf bpos ≠ 1 →
      tls13_checked_validate_key_update_typed buf bpos bend = -5) ∧
    (bend - bpos = 1 ∧ (aU8VecRefTyped buf bpos = 0 ∨ aU8VecRefTyped buf bpos = 1) →
      tls13_checked_validate_key_update_typed buf bpos bend = bend) := by
  refine ⟨fun hne1 => ?_, fun ⟨h1, h0, h1v⟩ => ?_, fun ⟨h1, hv⟩ => ?_⟩
  · unfold tls13_checked_validate_key_update_typed
    simp only [show (!decide (bend - bpos = 1)) = true by simp [hne1], ↓reduceDIte]
  · unfold tls13_checked_validate_key_update_typed
    simp only [h1, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [get_u8_eq buf bpos hbounds.1 (by omega)]
    have hc : ((decide (aU8VecRefTyped buf bpos = 0)) || (decide (aU8VecRefTyped buf bpos = 1))) = false := by
      simp only [h0, h1v, decide_false, Bool.or_false]
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
  · exact (tls13_validate_key_update_iff buf bpos bend hbounds).2 ⟨h1, hv⟩

theorem tls13_validate_handshake_into_sound (buf : List Int) (pos end_v : Int) (st : List Int) :
    (aI64VecLenTyped st < 2187 →
      tls13_checked_tls13_seen_rc_typed (tls13_checked_tls13_validate_handshake_into_typed buf pos end_v st) = -1) ∧
    (0 ≤ pos ∧ pos + 4 ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf ∧ 2187 ≤ aI64VecLenTyped st ∧
     pos + 4 + (aU8VecRefTyped buf (pos + 1) * 65536 + aU8VecRefTyped buf (pos + 2) * 256 + aU8VecRefTyped buf (pos + 3)) ≤ end_v ∧
     tls13_checked_tls13_hs_type_valid_p_typed (aU8VecRefTyped buf pos) = false →
      tls13_checked_tls13_seen_rc_typed (tls13_checked_tls13_validate_handshake_into_typed buf pos end_v st) = -2) ∧
    (ScratchZero st →
      let st' := tls13_checked_tls13_validate_handshake_into_typed buf pos end_v st
      aI64VecLenTyped st' = aI64VecLenTyped st ∧
      ScratchZero st' ∧
      (∀ next, 0 ≤ next → tls13_checked_tls13_seen_rc_typed st' = next →
        next ≤ end_v ∧ Tls13ValidHandshake buf pos next)) := by
  refine ⟨fun hsm => ?_, ?_, fun hz => ?_⟩
  · unfold tls13_checked_tls13_validate_handshake_into_typed; dsimp only
    by_cases hbad : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
                     (decide (end_v > aU8VecLenTyped buf))) = true
    · rw [dite_eq_left hbad]; exact st_set_rc_neg1_small st hsm
    · rw [dite_eq_right hbad, dite_eq_left hsm]; exact st_set_rc_neg1_small st hsm
  · rintro ⟨hp0, hp4, he, hst, hfit, hunk⟩
    unfold tls13_checked_tls13_validate_handshake_into_typed; dsimp only
    have hok_b : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
                  (decide (end_v > aU8VecLenTyped buf))) = false := by
      cases h : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
                 (decide (end_v > aU8VecLenTyped buf)))
      · rfl
      · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
    simp only [hok_b, Bool.false_eq_true, show ¬ (aI64VecLenTyped st < 2187) by omega,
               show ¬ (end_v - pos < 4) by omega, ↓reduceDIte]
    rw [get_u8_eq buf pos hp0 (by omega), get_u24be_eq buf (pos + 1) (by omega) (by omega),
        show pos + 1 + 1 = pos + 2 by omega, show pos + 1 + 2 = pos + 3 by omega]
    have hne : ∀ k, (k = 1 ∨ k = 2 ∨ k = 4 ∨ k = 8 ∨ k = 11 ∨ k = 15 ∨ k = 20 ∨ k = 24) →
        aU8VecRefTyped buf pos ≠ k := fun k hk heq => by
      have ht := (tls13_hs_type_valid_exact (aU8VecRefTyped buf pos)).2 (by rw [heq]; exact hk)
      rw [ht] at hunk; cases hunk
    simp only [show ¬ (pos + 4 + (aU8VecRefTyped buf (pos + 1) * 65536 + aU8VecRefTyped buf (pos + 2) * 256 +
                                  aU8VecRefTyped buf (pos + 3)) > end_v) by omega,
               hne 1 (Or.inl rfl), hne 2 (Or.inr (Or.inl rfl)), hne 4 (Or.inr (Or.inr (Or.inl rfl))),
               hne 8 (Or.inr (Or.inr (Or.inr (Or.inl rfl)))),
               hne 11 (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl rfl))))),
               hne 15 (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl rfl)))))),
               hne 20 (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl rfl))))))),
               hne 24 (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr rfl))))))), ↓reduceDIte]
    exact (st_set_rc_props st (-2)).2.1 (by omega)
  · dsimp only; unfold tls13_checked_tls13_validate_handshake_into_typed; dsimp only
    have fail : ∀ r : Int, r < 0 →
        let st' := tls13_checked_st_set_rc_typed st r
        aI64VecLenTyped st' = aI64VecLenTyped st ∧ ScratchZero st' ∧
        (∀ next, 0 ≤ next → tls13_checked_tls13_seen_rc_typed st' = next →
          next ≤ end_v ∧ Tls13ValidHandshake buf pos next) := fun r hr => by
      have hrc := st_set_rc_preserves_zero hz r
      exact ⟨(st_set_rc_props _ _).1, hrc.1, fun next hnx h => by rw [hrc.2] at h; omega⟩
    by_cases hbad : pos < 0 ∨ end_v < 0 ∨ pos > end_v ∨ end_v > aU8VecLenTyped buf
    · have hc : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
                 (decide (end_v > aU8VecLenTyped buf))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [hc, ↓reduceDIte]; exact fail (-1) (by omega)
    · have hc : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
                 (decide (end_v > aU8VecLenTyped buf))) = false := by
        cases h : ((((decide (pos < 0)) || (decide (end_v < 0))) || (decide (pos > end_v))) ||
                   (decide (end_v > aU8VecLenTyped buf)))
        · rfl
        · simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
      simp only [hc, Bool.false_eq_true, show ¬ (aI64VecLenTyped st < 2187) by have := hz.1; omega, ↓reduceDIte]
      by_cases h4 : end_v - pos < 4
      · simp only [h4, ↓reduceDIte]; exact fail (-1) (by omega)
      · simp only [h4, ↓reduceDIte]
        rw [get_u8_eq buf pos (by omega) (by omega), get_u24be_eq buf (pos + 1) (by omega) (by omega),
            show pos + 1 + 1 = pos + 2 by omega, show pos + 1 + 2 = pos + 3 by omega]
        have hb1 := u8Ref_bounds buf (pos + 1); have hb2 := u8Ref_bounds buf (pos + 2); have hb3 := u8Ref_bounds buf (pos + 3)
        generalize hmt : aU8VecRefTyped buf pos = mtype
        generalize hbl : aU8VecRefTyped buf (pos + 1) * 65536 + aU8VecRefTyped buf (pos + 2) * 256 +
                         aU8VecRefTyped buf (pos + 3) = blen
        have hbl0 : 0 ≤ blen := by omega
        by_cases hfit : pos + 4 + blen > end_v
        · simp only [hfit, ↓reduceDIte]; exact fail (-1) (by omega)
        · simp only [hfit, ↓reduceDIte]
          have hsub : 0 ≤ pos + 4 ∧ pos + 4 ≤ pos + 4 + blen ∧ pos + 4 + blen ≤ aU8VecLenTyped buf := by omega
          by_cases h1 : mtype = 1
          · simp only [h1, ↓reduceDIte]
            have hch := tls13_validate_client_hello_into_sound buf (pos + 4) (pos + 4 + blen) st hsub hz
            refine ⟨hch.1, hch.2.1, fun next hnx hrc => ?_⟩
            have hbe : next = pos + 4 + blen := by rcases hch.2.2.1 with ha | hb <;> omega
            subst hbe
            exact ⟨by omega, ⟨by omega, by omega, by omega, by rw [hbl], Or.inl ⟨by rw [hmt]; exact h1, hch.2.2.2 hrc⟩⟩⟩
          · simp only [h1, ↓reduceDIte]
            by_cases h2 : mtype = 2
            · simp only [h2, ↓reduceDIte]
              have hsh := tls13_validate_server_hello_into_sound buf (pos + 4) (pos + 4 + blen) st hsub hz
              refine ⟨hsh.1, hsh.2.1, fun next hnx hrc => ?_⟩
              have hbe : next = pos + 4 + blen := by rcases hsh.2.2.1 with ha | hb <;> omega
              subst hbe
              exact ⟨by omega, ⟨by omega, by omega, by omega, by rw [hbl], Or.inr (Or.inl ⟨by rw [hmt]; exact h2, hsh.2.2.2 hrc⟩)⟩⟩
            · simp only [h2, ↓reduceDIte]
              by_cases h4m : mtype = 4
              · simp only [h4m, ↓reduceDIte]
                have hnst := tls13_validate_new_session_ticket_into_sound buf (pos + 4) (pos + 4 + blen) st hsub hz
                refine ⟨hnst.1, hnst.2.1, fun next hnx hrc => ?_⟩
                have hbe : next = pos + 4 + blen := by rcases hnst.2.2.1 with ha | hb <;> omega
                subst hbe
                exact ⟨by omega, ⟨by omega, by omega, by omega, by rw [hbl],
                       Or.inr (Or.inr (Or.inl ⟨by rw [hmt]; exact h4m, hnst.2.2.2 hrc⟩))⟩⟩
              · simp only [h4m, ↓reduceDIte]
                by_cases h8 : mtype = 8
                · simp only [h8, ↓reduceDIte]
                  have hee := tls13_validate_encrypted_extensions_into_sound buf (pos + 4) (pos + 4 + blen) st hsub hz
                  refine ⟨hee.1, hee.2.1, fun next hnx hrc => ?_⟩
                  have hbe : next = pos + 4 + blen := by rcases hee.2.2.1 with ha | hb <;> omega
                  subst hbe
                  exact ⟨by omega, ⟨by omega, by omega, by omega, by rw [hbl],
                         Or.inr (Or.inr (Or.inr (Or.inl ⟨by rw [hmt]; exact h8, hee.2.2.2 hrc⟩)))⟩⟩
                · simp only [h8, ↓reduceDIte]
                  by_cases h11 : mtype = 11
                  · simp only [h11, ↓reduceDIte]
                    have hcert := tls13_validate_certificate_into_sound buf (pos + 4) (pos + 4 + blen) st hsub hz
                    refine ⟨hcert.1, hcert.2.1, fun next hnx hrc => ?_⟩
                    have hbe : next = pos + 4 + blen := by rcases hcert.2.2.1 with ha | hb <;> omega
                    subst hbe
                    exact ⟨by omega, ⟨by omega, by omega, by omega, by rw [hbl],
                           Or.inr (Or.inr (Or.inr (Or.inr (Or.inl ⟨by rw [hmt]; exact h11, hcert.2.2.2 hrc⟩))))⟩⟩
                  · simp only [h11, ↓reduceDIte]
                    by_cases h15 : mtype = 15
                    · simp only [h15, ↓reduceDIte]
                      have hrc := st_set_rc_preserves_zero hz (tls13_checked_validate_cert_verify_typed buf (pos + 4) (pos + 4 + blen))
                      refine ⟨(st_set_rc_props _ _).1, hrc.1, fun next hnx hrv => ?_⟩
                      rw [hrc.2] at hrv
                      have hbe : next = pos + 4 + blen := by
                        unfold tls13_checked_validate_cert_verify_typed at hrv
                        split at hrv
                        · omega
                        · dsimp only at hrv; split at hrv <;> omega
                      rw [hbe] at hrv
                      have hcv := (tls13_validate_cert_verify_iff buf (pos + 4) (pos + 4 + blen) hsub).1 hrv
                      rw [show pos + 4 + 2 = pos + 6 by omega, show pos + 4 + 3 = pos + 7 by omega,
                          show pos + 4 + 4 = pos + 8 by omega] at hcv
                      exact ⟨by omega, ⟨by omega, by omega, by omega, by rw [hbl]; exact hbe,
                             Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl ⟨by rw [hmt]; exact h15, by omega, hcv.2.1, by omega⟩)))))⟩⟩
                    · simp only [h15, ↓reduceDIte]
                      by_cases h20 : mtype = 20
                      · simp only [h20, ↓reduceDIte]
                        have hrc := st_set_rc_preserves_zero hz (tls13_checked_validate_finished_typed (pos + 4) (pos + 4 + blen))
                        refine ⟨(st_set_rc_props _ _).1, hrc.1, fun next hnx hrv => ?_⟩
                        rw [hrc.2] at hrv
                        have hbe : next = pos + 4 + blen := by
                          unfold tls13_checked_validate_finished_typed at hrv; dsimp only at hrv
                          split at hrv <;> omega
                        rw [hbe] at hrv
                        have hf := (tls13_validate_finished_iff (pos + 4) (pos + 4 + blen) (by omega)).1 hrv
                        exact ⟨by omega, ⟨by omega, by omega, by omega, by rw [hbl]; exact hbe,
                               Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl ⟨by rw [hmt]; exact h20, by rw [hbl]; omega⟩))))))⟩⟩
                      · simp only [h20, ↓reduceDIte]
                        by_cases h24 : mtype = 24
                        · simp only [h24, ↓reduceDIte]
                          have hrc := st_set_rc_preserves_zero hz (tls13_checked_validate_key_update_typed buf (pos + 4) (pos + 4 + blen))
                          refine ⟨(st_set_rc_props _ _).1, hrc.1, fun next hnx hrv => ?_⟩
                          rw [hrc.2] at hrv
                          have hbe : next = pos + 4 + blen := by
                            unfold tls13_checked_validate_key_update_typed at hrv
                            split at hrv
                            · omega
                            · dsimp only at hrv; split at hrv <;> omega
                          rw [hbe] at hrv
                          have hku := (tls13_validate_key_update_iff buf (pos + 4) (pos + 4 + blen) hsub).1 hrv
                          exact ⟨by omega, ⟨by omega, by omega, by omega, by rw [hbl]; exact hbe,
                                 Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr ⟨by rw [hmt]; exact h24, by rw [hbl]; omega, hku.2⟩))))))⟩⟩
                        · simp only [h24, ↓reduceDIte]; exact fail (-2) (by omega)

/-- Consecutive zero-alloc composition theorem: reusing the SAME `st` across two back-to-back
    `tls13-validate-handshake-into` calls preserves `ScratchZero` and full `Tls13ValidHandshake` soundness. -/
theorem tls13_validate_handshake_into_compose (buf1 buf2 : List Int) (p1 e1 p2 e2 : Int) (st : List Int)
    (hz : ScratchZero st) :
    let st1 := tls13_checked_tls13_validate_handshake_into_typed buf1 p1 e1 st
    let st2 := tls13_checked_tls13_validate_handshake_into_typed buf2 p2 e2 st1
    ScratchZero st1 ∧ ScratchZero st2 ∧
    (∀ n1, 0 ≤ n1 → tls13_checked_tls13_seen_rc_typed st1 = n1 → n1 ≤ e1 ∧ Tls13ValidHandshake buf1 p1 n1) ∧
    (∀ n2, 0 ≤ n2 → tls13_checked_tls13_seen_rc_typed st2 = n2 → n2 ≤ e2 ∧ Tls13ValidHandshake buf2 p2 n2) := by
  have h1 := (tls13_validate_handshake_into_sound buf1 p1 e1 st).2.2 hz
  have h2 := (tls13_validate_handshake_into_sound buf2 p2 e2 _).2.2 h1.2.1
  exact ⟨h1.2.1, h2.2.1, h1.2.2, h2.2.2⟩

theorem tls13_validate_handshake_sound (buf : List Int) (pos end_v : Int) :
    (0 ≤ pos ∧ pos + 4 ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf ∧
     pos + 4 + (aU8VecRefTyped buf (pos + 1) * 65536 + aU8VecRefTyped buf (pos + 2) * 256 + aU8VecRefTyped buf (pos + 3)) ≤ end_v ∧
     tls13_checked_tls13_hs_type_valid_p_typed (aU8VecRefTyped buf pos) = false →
      tls13_checked_tls13_validate_handshake_typed buf pos end_v = -2) ∧
    (∀ next, 0 ≤ next → tls13_checked_tls13_validate_handshake_typed buf pos end_v = next →
      next ≤ end_v ∧ Tls13ValidHandshake buf pos next) := by
  unfold tls13_checked_tls13_validate_handshake_typed
  have hmk := tls13_seen_make_empty
  have hs := tls13_validate_handshake_into_sound buf pos end_v tls13_checked_tls13_seen_make_typed
  exact ⟨fun ⟨hp0, hp4, he, hfit, hunk⟩ => hs.2.1 ⟨hp0, hp4, he, hmk.1.1, hfit, hunk⟩,
         (hs.2.2 hmk.1).2.2⟩

theorem tls13_valid_handshake_fail_closed_and_sound (buf : List Int) (off n : Int) :
    ((off < 0 ∨ n ≤ 0 ∨ off > aU8VecLenTyped buf ∨ n > aU8VecLenTyped buf - off) →
      tls13_checked_tls13_valid_handshake_p_typed buf off n = false) ∧
    (tls13_checked_tls13_valid_handshake_p_typed buf off n = true →
      0 ≤ off ∧ 0 < n ∧ off + n ≤ aU8VecLenTyped buf ∧
        Tls13ValidHandshake buf off (off + n)) := by
  refine ⟨fun hbad => ?_, fun hok => ?_⟩
  · unfold tls13_checked_tls13_valid_handshake_p_typed
    have hc : ((((decide (off ≥ 0)) && (decide (n > 0))) && (decide (off ≤ aU8VecLenTyped buf))) &&
               (decide (n ≤ aU8VecLenTyped buf - off))) = false := by
      cases h : ((((decide (off ≥ 0)) && (decide (n > 0))) && (decide (off ≤ aU8VecLenTyped buf))) &&
                 (decide (n ≤ aU8VecLenTyped buf - off)))
      · rfl
      · simp only [Bool.and_eq_true, decide_eq_true_eq] at h; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
  · unfold tls13_checked_tls13_valid_handshake_p_typed at hok
    by_cases hg : 0 ≤ off ∧ 0 < n ∧ off ≤ aU8VecLenTyped buf ∧ n ≤ aU8VecLenTyped buf - off
    · have hc : ((((decide (off ≥ 0)) && (decide (n > 0))) && (decide (off ≤ aU8VecLenTyped buf))) &&
                 (decide (n ≤ aU8VecLenTyped buf - off))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp only [hc, ↓reduceDIte, decide_eq_true_eq] at hok
      have hs := (tls13_validate_handshake_sound buf off (off + n)).2 (off + n) (by omega) hok
      exact ⟨hg.1, hg.2.1, by omega, hs.2⟩
    · have hc : ((((decide (off ≥ 0)) && (decide (n > 0))) && (decide (off ≤ aU8VecLenTyped buf))) &&
                 (decide (n ≤ aU8VecLenTyped buf - off))) = false := by
        cases h : ((((decide (off ≥ 0)) && (decide (n > 0))) && (decide (off ≤ aU8VecLenTyped buf))) &&
                   (decide (n ≤ aU8VecLenTyped buf - off)))
        · rfl
        · simp only [Bool.and_eq_true, decide_eq_true_eq] at h; exact False.elim (hg ⟨by omega, by omega, by omega, by omega⟩)
      simp only [hc, Bool.false_eq_true, ↓reduceDIte] at hok

/-! ## Section 6: Canonical Checked Wire Encoder Soundness & Exact Field Recovery Roundtrips -/

theorem tls13_encode_record_hdr_checked_sound (ctype ver length : Int) :
    (((ctype = 20 ∧ ver = 771 ∧ length = 1) ∨
      (ctype = 21 ∧ ver = 771 ∧ length = 2) ∨
      (ctype = 22 ∧ ver = 771 ∧ 1 ≤ length ∧ length ≤ 16384) ∨
      (ctype = 23 ∧ ver = 771 ∧ 1 ≤ length ∧ length ≤ 16640)) →
      ∃ out, tls13_checked_tls13_encode_record_hdr_checked_typed ctype ver length = ResultResult.result_ok out ∧
        aU8VecLenTyped out = 5 ∧ aU8VecRefTyped out 0 = ctype ∧
        tls13_checked_get_u16be_typed out 1 = ver ∧ tls13_checked_get_u16be_typed out 3 = length) ∧
    ((¬ ((ctype = 20 ∧ ver = 771 ∧ length = 1) ∨
         (ctype = 21 ∧ ver = 771 ∧ length = 2) ∨
         (ctype = 22 ∧ ver = 771 ∧ 1 ≤ length ∧ length ≤ 16384) ∨
         (ctype = 23 ∧ ver = 771 ∧ 1 ≤ length ∧ length ≤ 16640))) →
      tls13_checked_tls13_encode_record_hdr_checked_typed ctype ver length = ResultResult.result_err (-1)) := by
  have hok_iff :
      (if _h : ctype = 20 then (decide (ver = 771) && decide (length = 1))
       else if _h : ctype = 21 then (decide (ver = 771) && decide (length = 2))
       else if _h : ctype = 22 then (decide (ver = 771) && decide (length ≥ 1) && decide (length ≤ 16384))
       else if _h : ctype = 23 then (decide (ver = 771) && decide (length ≥ 1) && decide (length ≤ 16640))
       else false) = true ↔
      ((ctype = 20 ∧ ver = 771 ∧ length = 1) ∨
       (ctype = 21 ∧ ver = 771 ∧ length = 2) ∨
       (ctype = 22 ∧ ver = 771 ∧ 1 ≤ length ∧ length ≤ 16384) ∨
       (ctype = 23 ∧ ver = 771 ∧ 1 ≤ length ∧ length ≤ 16640)) := by
    by_cases h20 : ctype = 20
    · subst h20; simp only [↓reduceDIte, Bool.and_eq_true, decide_eq_true_eq]
      exact ⟨fun ⟨hv, hl⟩ => Or.inl ⟨trivial, hv, hl⟩,
             fun h => by rcases h with ⟨_, hv, hl⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ <;> (try cases h); exact ⟨hv, hl⟩⟩
    · simp only [h20, ↓reduceDIte]
      by_cases h21 : ctype = 21
      · subst h21; simp only [↓reduceDIte, Bool.and_eq_true, decide_eq_true_eq]
        exact ⟨fun ⟨hv, hl⟩ => Or.inr (Or.inl ⟨trivial, hv, hl⟩),
               fun h => by rcases h with ⟨h, _⟩ | ⟨_, hv, hl⟩ | ⟨h, _⟩ | ⟨h, _⟩ <;> (try cases h); exact ⟨hv, hl⟩⟩
      · simp only [h21, ↓reduceDIte]
        by_cases h22 : ctype = 22
        · subst h22; simp only [↓reduceDIte, Bool.and_eq_true, decide_eq_true_eq]
          exact ⟨fun ⟨⟨hv, hl1⟩, hl2⟩ => Or.inr (Or.inr (Or.inl ⟨trivial, hv, hl1, hl2⟩)),
                 fun h => by rcases h with ⟨h, _⟩ | ⟨h, _⟩ | ⟨_, hv, hl1, hl2⟩ | ⟨h, _⟩ <;> (try cases h); exact ⟨⟨hv, hl1⟩, hl2⟩⟩
        · simp only [h22, ↓reduceDIte]
          by_cases h23 : ctype = 23
          · subst h23; simp only [↓reduceDIte, Bool.and_eq_true, decide_eq_true_eq]
            exact ⟨fun ⟨⟨hv, hl1⟩, hl2⟩ => Or.inr (Or.inr (Or.inr ⟨trivial, hv, hl1, hl2⟩)),
                   fun h => by rcases h with ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨_, hv, hl1, hl2⟩ <;> (try cases h); exact ⟨⟨hv, hl1⟩, hl2⟩⟩
          · simp only [h23, ↓reduceDIte, Bool.false_eq_true]
            exact ⟨(fun h => by cases h), (fun h => by rcases h with ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ <;> omega)⟩
  constructor
  · intro hgood
    unfold tls13_checked_tls13_encode_record_hdr_checked_typed; dsimp only
    have ht := hok_iff.2 hgood
    simp only [ht, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    have hct_r : 0 ≤ ctype ∧ ctype ≤ 255 := by rcases hgood with ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ <;> omega
    have hv_r : 0 ≤ ver ∧ ver ≤ 65535 := by rcases hgood with ⟨_, h, _⟩ | ⟨_, h, _⟩ | ⟨_, h, _⟩ | ⟨_, h, _⟩ <;> omega
    have hl_r : 0 ≤ length ∧ length ≤ 65535 := by rcases hgood with ⟨_, _, h⟩ | ⟨_, _, h⟩ | ⟨_, _, h1, h2⟩ | ⟨_, _, h1, h2⟩ <;> omega
    let z5 := aU8VecMakeTyped 5 0
    have hlz : aU8VecLenTyped z5 = 5 := u8Len_make 5 0 (by omega)
    let o0 := tls13_checked_put_u8_typed z5 0 ctype
    have ho0_eq : o0 = aU8VecSetTyped z5 0 ctype := put_u8_eq z5 0 ctype (by omega) (by rw [hlz]; omega) hct_r.1 hct_r.2
    have hlo0 : aU8VecLenTyped o0 = 5 := by rw [ho0_eq, u8Len_set, hlz]
    have hp1 := put_u16be_props o0 1 ver hv_r.1 hv_r.2 (by omega) (by rw [hlo0]; omega)
    let o1 := tls13_checked_put_u16be_typed o0 1 ver
    have hlo1 : aU8VecLenTyped o1 = 5 := hp1.1.trans hlo0
    have hp2 := put_u16be_props o1 3 length hl_r.1 hl_r.2 (by omega) (by rw [hlo1]; omega)
    let o2 := tls13_checked_put_u16be_typed o1 3 length
    refine ⟨o2, rfl, hp2.1.trans hlo1, ?_, ?_, hp2.2.2⟩
    · rw [hp2.2.1 0 (by omega) (Or.inl (by omega)), hp1.2.1 0 (by omega) (Or.inl (by omega)),
          ho0_eq, u8Ref_set_same z5 0 ctype (by omega) (by rw [hlz]; omega) hct_r.1 hct_r.2]
    · have hget : tls13_checked_get_u16be_typed o2 1 = tls13_checked_get_u16be_typed o1 1 := by
        rw [get_u16be_eq o2 1 (by omega) (by rw [hp2.1, hlo1]; omega),
            get_u16be_eq o1 1 (by omega) (by rw [hlo1]; omega),
            show (1 : Int) + 1 = 2 by omega,
            hp2.2.1 1 (by omega) (Or.inl (by omega)), hp2.2.1 2 (by omega) (Or.inl (by omega))]
      rw [hget, hp1.2.2]
  · intro hbad
    unfold tls13_checked_tls13_encode_record_hdr_checked_typed; dsimp only
    have hf : (if _h : ctype = 20 then (decide (ver = 771) && decide (length = 1))
               else if _h : ctype = 21 then (decide (ver = 771) && decide (length = 2))
               else if _h : ctype = 22 then (decide (ver = 771) && decide (length ≥ 1) && decide (length ≤ 16384))
               else if _h : ctype = 23 then (decide (ver = 771) && decide (length ≥ 1) && decide (length ≤ 16640))
               else false) = false := by
      cases h : (if _h : ctype = 20 then (decide (ver = 771) && decide (length = 1))
                 else if _h : ctype = 21 then (decide (ver = 771) && decide (length = 2))
                 else if _h : ctype = 22 then (decide (ver = 771) && decide (length ≥ 1) && decide (length ≤ 16384))
                 else if _h : ctype = 23 then (decide (ver = 771) && decide (length ≥ 1) && decide (length ≤ 16640))
                 else false)
      · rfl
      · exact False.elim (hbad (hok_iff.1 h))
    simp only [hf, Bool.not_false, ↓reduceDIte]

theorem tls13_encode_hs_hdr_checked_sound (mtype blen : Int) :
    ((tls13_checked_tls13_hs_type_valid_p_typed mtype = true ∧ 0 ≤ blen ∧ blen ≤ 16777215) →
      ∃ out, tls13_checked_tls13_encode_hs_hdr_checked_typed mtype blen = ResultResult.result_ok out ∧
        aU8VecLenTyped out = 4 ∧ aU8VecRefTyped out 0 = mtype ∧
        tls13_checked_get_u24be_typed out 1 = blen) ∧
    ((tls13_checked_tls13_hs_type_valid_p_typed mtype = false ∨ blen < 0 ∨ blen > 16777215) →
      tls13_checked_tls13_encode_hs_hdr_checked_typed mtype blen = ResultResult.result_err (-1)) := by
  constructor
  · rintro ⟨hmt, hbl0, hbl1⟩
    unfold tls13_checked_tls13_encode_hs_hdr_checked_typed
    have hmt_r : 0 ≤ mtype ∧ mtype ≤ 255 := by have := (tls13_hs_type_valid_exact mtype).1 hmt; omega
    have hgood : (((!tls13_checked_tls13_hs_type_valid_p_typed mtype) || (decide (blen < 0))) || (decide (blen > 16777215))) = false := by
      simp only [hmt, Bool.not_true, Bool.false_or, show ¬ (blen < 0) by omega, show ¬ (blen > 16777215) by omega,
                 decide_false, Bool.or_false]
    simp only [hgood, Bool.false_eq_true, ↓reduceDIte]
    let z4 := aU8VecMakeTyped 4 0
    have hlz : aU8VecLenTyped z4 = 4 := u8Len_make 4 0 (by omega)
    let o0 := tls13_checked_put_u8_typed z4 0 mtype
    have ho0 : o0 = aU8VecSetTyped z4 0 mtype := put_u8_eq z4 0 mtype (by omega) (by rw [hlz]; omega) hmt_r.1 hmt_r.2
    have hlo0 : aU8VecLenTyped o0 = 4 := by rw [ho0, u8Len_set, hlz]
    have hp := put_u24be_props o0 1 blen hbl0 hbl1 (by omega) (by rw [hlo0]; omega)
    refine ⟨tls13_checked_put_u24be_typed o0 1 blen, rfl, hp.1.trans hlo0, ?_, hp.2.2⟩
    rw [hp.2.1 0 (by omega) (Or.inl (by omega)), ho0, u8Ref_set_same z4 0 mtype (by omega) (by rw [hlz]; omega) hmt_r.1 hmt_r.2]
  · intro hbad
    unfold tls13_checked_tls13_encode_hs_hdr_checked_typed
    have hc : (((!tls13_checked_tls13_hs_type_valid_p_typed mtype) || (decide (blen < 0))) || (decide (blen > 16777215))) = true := by
      rcases hbad with h1 | h2 | h3
      · simp only [h1, Bool.not_false, Bool.true_or]
      · simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inl (Or.inr h2)
      · simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inr h3
    simp only [hc, ↓reduceDIte]

/-- Strengthened KeyUpdate roundtrip asserting exact recovery of type `24`, length `1`, and
    `request_update` byte at index `4` (`out[4] = req`), plus full `tls13-valid-handshake?` acceptance. -/
theorem tls13_encode_key_update_checked_roundtrip (req : Int) :
    ((req = 0 ∨ req = 1) →
      ∃ out, tls13_checked_tls13_encode_key_update_checked_typed req = ResultResult.result_ok out ∧
        aU8VecLenTyped out = 5 ∧ aU8VecRefTyped out 0 = 24 ∧
        tls13_checked_get_u24be_typed out 1 = 1 ∧ aU8VecRefTyped out 4 = req ∧
        tls13_checked_tls13_valid_handshake_p_typed out 0 5 = true) ∧
    ((req ≠ 0 ∧ req ≠ 1) →
      tls13_checked_tls13_encode_key_update_checked_typed req = ResultResult.result_err (-1)) := by
  have hval_ku : ∀ r : Int, (r = 0 ∨ r = 1) →
      tls13_checked_tls13_valid_handshake_p_typed [24, 0, 0, 1, r] 0 5 = true := by
    intro r hr
    unfold tls13_checked_tls13_valid_handshake_p_typed tls13_checked_tls13_validate_handshake_typed
    unfold tls13_checked_tls13_validate_handshake_into_typed
    have hmk := tls13_seen_make_empty
    have hlen5 : aU8VecLenTyped [24, 0, 0, 1, r] = 5 := rfl
    simp only [hlen5, show ((((decide ((0 : Int) ≥ 0)) && (decide ((5 : Int) > 0))) &&
                (decide ((0 : Int) ≤ 5))) && (decide ((5 : Int) ≤ 5 - 0))) = true by decide,
               show ((((decide ((0 : Int) < 0)) || (decide ((0 : Int) + 5 < 0))) ||
                (decide ((0 : Int) > 0 + 5))) || (decide ((0 : Int) + 5 > 5))) = false by decide,
               Bool.false_eq_true, show ¬ (aI64VecLenTyped tls13_checked_tls13_seen_make_typed < 2187) by omega,
               show ¬ ((0 : Int) + 5 - 0 < 4) by omega, ↓reduceDIte]
    have hg0 : tls13_checked_get_u8_typed [24, 0, 0, 1, r] 0 = 24 := by rcases hr with rfl | rfl <;> decide
    have hg1 : tls13_checked_get_u24be_typed [24, 0, 0, 1, r] (0 + 1) = 1 := by rcases hr with rfl | rfl <;> decide
    have hku : tls13_checked_validate_key_update_typed [24, 0, 0, 1, r] (0 + 4) (0 + 4 + 1) = 5 := by
      rcases hr with rfl | rfl <;> decide
    rw [hg0, hg1]
    simp only [show ¬ ((0 : Int) + 4 + 1 > 0 + 5) by omega,
               show ¬ ((24 : Int) = 1) by omega, show ¬ ((24 : Int) = 2) by omega,
               show ¬ ((24 : Int) = 4) by omega, show ¬ ((24 : Int) = 8) by omega,
               show ¬ ((24 : Int) = 11) by omega, show ¬ ((24 : Int) = 15) by omega,
               show ¬ ((24 : Int) = 20) by omega, ↓reduceDIte, hku]
    rw [(st_set_rc_props _ 5).2.1 (by have := hmk.1.1; omega)]; decide
  constructor
  · intro hreq
    rcases hreq with rfl | rfl
    · exact ⟨[24, 0, 0, 1, 0], by decide, by decide, by decide, by decide, by decide, hval_ku 0 (Or.inl rfl)⟩
    · exact ⟨[24, 0, 0, 1, 1], by decide, by decide, by decide, by decide, by decide, hval_ku 1 (Or.inr rfl)⟩
  · rintro ⟨h0, h1⟩
    unfold tls13_checked_tls13_encode_key_update_checked_typed
    have hc : ((decide (req = 0)) || (decide (req = 1))) = false := by
      simp only [h0, h1, decide_false, Bool.or_false]
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]

theorem tls13_encode_supported_versions_sh_checked_roundtrip :
    ∃ out, tls13_checked_tls13_encode_supported_versions_sh_checked_typed = ResultResult.result_ok out ∧
      out = [0, 43, 0, 2, 3, 4] ∧
      tls13_checked_tls13_validate_ext_body_typed out 43 4 6 2 = true ∧
      tls13_checked_tls13_validate_ext_body_typed out 43 4 6 3 = true := by
  exact ⟨[0, 43, 0, 2, 3, 4], by decide, rfl, by decide, by decide⟩

private theorem copy_u8_span_props (m : Nat) :
    ∀ (out src : List Int) (wp sp : Int),
      0 ≤ wp → wp + (m : Int) ≤ aU8VecLenTyped out →
      0 ≤ sp → sp + (m : Int) ≤ aU8VecLenTyped src →
      let w := tls13_checked_copy_u8_span_typed out wp src sp (m : Int) (by omega)
      aU8VecLenTyped w = aU8VecLenTyped out ∧
      (∀ j, 0 ≤ j → (j < wp ∨ wp + (m : Int) ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
      (∀ j, 0 ≤ j → j < (m : Int) → aU8VecRefTyped w (wp + j) = aU8VecRefTyped src (sp + j)) := by
  induction m with
  | zero =>
    intro out src wp sp _ _ _ _; rw [tls13_checked_copy_u8_span_typed]; simp; omega
  | succ m ih =>
    intro out src wp sp hwp0 hwpf hsp0 hspf
    rw [tls13_checked_copy_u8_span_typed]
    have hc : ((((decide (sp ≥ 0)) && (decide (sp < aU8VecLenTyped src))) &&
                (decide (wp ≥ 0))) && (decide (wp < aU8VecLenTyped out))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, hc, ↓reduceDIte,
               show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
    have hsb := u8Ref_bounds src sp
    rw [get_u8_eq src sp hsp0 (by omega), put_u8_eq out wp _ hwp0 (by omega) hsb.1 hsb.2]
    have hrec := ih (aU8VecSetTyped out wp (aU8VecRefTyped src sp)) src (wp + 1) (sp + 1)
      (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)
    refine ⟨by rw [hrec.1, u8Len_set], fun j hj ho => ?_, fun j hj0 hj1 => ?_⟩
    · rw [hrec.2.1 j hj (by omega), u8Ref_set_ne out wp j _ hwp0 hj (by omega)]
    · by_cases h0 : j = 0
      · subst h0; simp only [Int.add_zero]
        rw [hrec.2.1 wp hwp0 (Or.inl (by omega)), u8Ref_set_same out wp _ hwp0 (by omega) hsb.1 hsb.2]
      · have h := hrec.2.2 (j - 1) (by omega) (by omega)
        rw [show wp + 1 + (j - 1) = wp + j by omega, show sp + 1 + (j - 1) = sp + j by omega] at h
        exact h

private theorem alpn_both_ok (w : List Int) (k : Int) (hk : 1 ≤ k) (hlw : aU8VecLenTyped w = 7 + k)
    (hw4 : tls13_checked_get_u16be_typed w 4 = 1 + k) (hw6 : tls13_checked_get_u8_typed w 6 = k) :
    tls13_checked_tls13_validate_alpn_typed w 4 (7 + k) = true ∧
    tls13_checked_tls13_validate_alpn_single_typed w 4 (7 + k) = true := by
  constructor
  · unfold tls13_checked_tls13_validate_alpn_typed; dsimp only
    have hbad_ne : ¬ (((((decide ((4 : Int) < 0)) || (decide (7 + k < 0))) || (decide (4 > 7 + k))) ||
                       (decide (7 + k > aU8VecLenTyped w))) || (decide (7 + k - 4 < 2))) = true := by
      rw [hlw]; simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_right hbad_ne]
    have hc2_ne : ¬ ((decide (tls13_checked_get_u16be_typed w 4 < 1)) ||
                     (!decide (4 + 2 + tls13_checked_get_u16be_typed w 4 = 7 + k))) = true := by
      rw [hw4]; simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]; omega
    rw [dite_eq_right hc2_ne, tls13_checked_alpn_entries_loop_typed]
    have hne : ¬ ((4 : Int) + 2 = 7 + k) := by omega
    have hrem : ¬ (tls13_checked_get_u16be_typed w 4 ≤ 0) := by rw [hw4]; omega
    have hok_p : ¬ (((decide ((4 : Int) + 2 < 0)) || (decide (4 + 2 > 7 + k))) ||
                    (decide (4 + 2 ≥ aU8VecLenTyped w))) = true := by
      rw [hlw]; simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_right hne, dite_eq_right hrem, dite_eq_right hok_p]
    have hw6' : tls13_checked_get_u8_typed w (4 + 2) = k := by simpa only [show (4 : Int) + 2 = 6 by omega] using hw6
    have hpl_ne : ¬ ((decide (tls13_checked_get_u8_typed w (4 + 2) < 1)) ||
                     (decide (4 + 2 + 1 + tls13_checked_get_u8_typed w (4 + 2) > 7 + k))) = true := by
      rw [hw6']; simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_right hpl_ne, tls13_checked_alpn_entries_loop_typed]
    have hdone : 4 + 2 + 1 + tls13_checked_get_u8_typed w (4 + 2) = 7 + k := by rw [hw6']; omega
    rw [dite_eq_left hdone]
  · rw [tls13_validate_alpn_single_iff]
    unfold Tls13ValidAlpnSingle; dsimp only
    rw [← get_u16be_eq w 4 (by omega) (by rw [hlw]; omega),
        show (4 : Int) + 2 = 6 by omega,
        ← get_u8_eq w 6 (by omega) (by rw [hlw]; omega), hw4, hw6]
    exact ⟨by omega, by omega, by rw [hlw]; omega, hk, by omega, by omega⟩

private theorem alpn_hdr_refs_ok (proto : List Int) (plen : Int) (hplen : plen = aU8VecLenTyped proto)
    (hp1 : 1 ≤ plen) (hp2 : plen ≤ 255) :
    let o0 := tls13_checked_put_u16be_typed (aU8VecMakeTyped (7 + plen) 0) 0 16
    let o1 := tls13_checked_put_u16be_typed o0 2 (3 + plen)
    let o2 := tls13_checked_put_u16be_typed o1 4 (1 + plen)
    let o3 := tls13_checked_put_u8_typed o2 6 plen
    let out := tls13_checked_copy_u8_span_typed o3 7 proto 0 plen (by omega)
    aU8VecLenTyped out = 7 + plen ∧
    tls13_checked_get_u16be_typed out 0 = 16 ∧
    tls13_checked_get_u16be_typed out 2 = 3 + plen ∧
    tls13_checked_get_u16be_typed out 4 = 1 + plen ∧
    tls13_checked_get_u8_typed out 6 = plen ∧
    (∀ j, 0 ≤ j → j < plen → aU8VecRefTyped out (7 + j) = aU8VecRefTyped proto j) := by
  dsimp only
  generalize hz_eq : aU8VecMakeTyped (7 + plen) 0 = z
  have hlz : aU8VecLenTyped z = 7 + plen := by rw [← hz_eq]; exact u8Len_make (7 + plen) 0 (by omega)
  have h0 := put_u16be_props z 0 16 (by omega) (by omega) (by omega) (by rw [hlz]; omega)
  generalize ho0_eq : tls13_checked_put_u16be_typed z 0 16 = o0
  rw [ho0_eq] at h0
  have hlo0 : aU8VecLenTyped o0 = 7 + plen := h0.1.trans hlz
  have h1 := put_u16be_props o0 2 (3 + plen) (by omega) (by omega) (by omega) (by rw [hlo0]; omega)
  generalize ho1_eq : tls13_checked_put_u16be_typed o0 2 (3 + plen) = o1
  rw [ho1_eq] at h1
  have hlo1 : aU8VecLenTyped o1 = 7 + plen := h1.1.trans hlo0
  have h2 := put_u16be_props o1 4 (1 + plen) (by omega) (by omega) (by omega) (by rw [hlo1]; omega)
  generalize ho2_eq : tls13_checked_put_u16be_typed o1 4 (1 + plen) = o2
  rw [ho2_eq] at h2
  have hlo2 : aU8VecLenTyped o2 = 7 + plen := h2.1.trans hlo1
  have ho3_set : tls13_checked_put_u8_typed o2 6 plen = aU8VecSetTyped o2 6 plen :=
    put_u8_eq o2 6 plen (by omega) (by rw [hlo2]; omega) (by omega) (by omega)
  generalize ho3_eq : tls13_checked_put_u8_typed o2 6 plen = o3
  rw [ho3_eq] at ho3_set
  have hlo3 : aU8VecLenTyped o3 = 7 + plen := by rw [ho3_set, u8Len_set, hlo2]
  have hpn : (plen.toNat : Int) = plen := by omega
  have hcp := copy_u8_span_props plen.toNat o3 proto 7 0 (by omega) (by rw [hlo3]; omega) (by omega) (by omega)
  have hout_eq : tls13_checked_copy_u8_span_typed o3 7 proto 0 plen (by omega) =
      tls13_checked_copy_u8_span_typed o3 7 proto 0 (plen.toNat : Int) (by omega) := by simp only [hpn]
  generalize hout_def : tls13_checked_copy_u8_span_typed o3 7 proto 0 plen (by omega) = out
  rw [hout_def] at hout_eq
  have hlout : aU8VecLenTyped out = 7 + plen := by rw [hout_eq]; exact hcp.1.trans hlo3
  have hout_lt7 : ∀ j, 0 ≤ j → j < 7 → aU8VecRefTyped out j = aU8VecRefTyped o3 j := fun j hj0 hj1 => by
    rw [hout_eq]; exact hcp.2.1 j hj0 (Or.inl hj1)
  refine ⟨hlout, ?_, ?_, ?_, ?_, fun j hj0 hj1 => ?_⟩
  · have hg0 : tls13_checked_get_u16be_typed out 0 = tls13_checked_get_u16be_typed o0 0 := by
      rw [get_u16be_eq out 0 (by omega) (by rw [hlout]; omega),
          get_u16be_eq o0 0 (by omega) (by rw [hlo0]; omega), show (0 : Int) + 1 = 1 by omega,
          hout_lt7 0 (by omega) (by omega), hout_lt7 1 (by omega) (by omega),
          ho3_set, u8Ref_set_ne o2 6 0 plen (by omega) (by omega) (by omega),
          u8Ref_set_ne o2 6 1 plen (by omega) (by omega) (by omega),
          h2.2.1 0 (by omega) (Or.inl (by omega)), h2.2.1 1 (by omega) (Or.inl (by omega)),
          h1.2.1 0 (by omega) (Or.inl (by omega)), h1.2.1 1 (by omega) (Or.inl (by omega))]
    exact hg0.trans h0.2.2
  · have hg1 : tls13_checked_get_u16be_typed out 2 = tls13_checked_get_u16be_typed o1 2 := by
      rw [get_u16be_eq out 2 (by omega) (by rw [hlout]; omega),
          get_u16be_eq o1 2 (by omega) (by rw [hlo1]; omega), show (2 : Int) + 1 = 3 by omega,
          hout_lt7 2 (by omega) (by omega), hout_lt7 3 (by omega) (by omega),
          ho3_set, u8Ref_set_ne o2 6 2 plen (by omega) (by omega) (by omega),
          u8Ref_set_ne o2 6 3 plen (by omega) (by omega) (by omega),
          h2.2.1 2 (by omega) (Or.inl (by omega)), h2.2.1 3 (by omega) (Or.inl (by omega))]
    exact hg1.trans h1.2.2
  · have hg2 : tls13_checked_get_u16be_typed out 4 = tls13_checked_get_u16be_typed o2 4 := by
      rw [get_u16be_eq out 4 (by omega) (by rw [hlout]; omega),
          get_u16be_eq o2 4 (by omega) (by rw [hlo2]; omega), show (4 : Int) + 1 = 5 by omega,
          hout_lt7 4 (by omega) (by omega), hout_lt7 5 (by omega) (by omega),
          ho3_set, u8Ref_set_ne o2 6 4 plen (by omega) (by omega) (by omega),
          u8Ref_set_ne o2 6 5 plen (by omega) (by omega) (by omega)]
    exact hg2.trans h2.2.2
  · rw [get_u8_eq out 6 (by omega) (by rw [hlout]; omega), hout_lt7 6 (by omega) (by omega), ho3_set,
        u8Ref_set_same o2 6 plen (by omega) (by rw [hlo2]; omega) (by omega) (by omega)]
  · rw [hout_eq]; simpa only [Int.zero_add] using hcp.2.2 j hj0 (by omega)

theorem tls13_encode_alpn_ext_checked_roundtrip (proto : List Int) :
    ((1 ≤ aU8VecLenTyped proto ∧ aU8VecLenTyped proto ≤ 255) →
      ∃ out, tls13_checked_tls13_encode_alpn_ext_checked_typed proto = ResultResult.result_ok out ∧
        aU8VecLenTyped out = 7 + aU8VecLenTyped proto ∧
        tls13_checked_get_u16be_typed out 0 = 16 ∧
        tls13_checked_get_u16be_typed out 2 = 3 + aU8VecLenTyped proto ∧
        tls13_checked_tls13_validate_alpn_typed out 4 (7 + aU8VecLenTyped proto) = true ∧
        tls13_checked_tls13_validate_alpn_single_typed out 4 (7 + aU8VecLenTyped proto) = true ∧
        (∀ j, 0 ≤ j → j < aU8VecLenTyped proto → aU8VecRefTyped out (7 + j) = aU8VecRefTyped proto j)) ∧
    ((aU8VecLenTyped proto < 1 ∨ aU8VecLenTyped proto > 255) →
      tls13_checked_tls13_encode_alpn_ext_checked_typed proto = ResultResult.result_err (-1)) := by
  constructor
  · rintro ⟨hp1, hp2⟩
    unfold tls13_checked_tls13_encode_alpn_ext_checked_typed; dsimp only
    have hok : ((decide (aU8VecLenTyped proto < 1)) || (decide (aU8VecLenTyped proto > 255))) = false := by
      simp only [show ¬ (aU8VecLenTyped proto < 1) by omega, show ¬ (aU8VecLenTyped proto > 255) by omega,
                 decide_false, Bool.or_false]
    simp only [hok, Bool.false_eq_true, ↓reduceDIte]
    have hr := alpn_hdr_refs_ok proto (aU8VecLenTyped proto) rfl hp1 hp2
    have hboth := alpn_both_ok _ (aU8VecLenTyped proto) hp1 hr.1 hr.2.2.2.1 hr.2.2.2.2.1
    exact ⟨_, rfl, hr.1, hr.2.1, hr.2.2.1, hboth.1, hboth.2, hr.2.2.2.2.2⟩
  · intro hbad
    unfold tls13_checked_tls13_encode_alpn_ext_checked_typed; dsimp only
    have hc : ((decide (aU8VecLenTyped proto < 1)) || (decide (aU8VecLenTyped proto > 255))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
    simp only [hc, ↓reduceDIte]

/-! ## Section 7: `[AValModel]` 61-Bit `aRet61` Correspondence Bridges -/

/-- Raw 61-bit `AValModel` correspondence for RFC 8446 predicates & 60-bit bitset boundary `b = 59` (`2^59 < 2^60`). -/
theorem aval_tls13_predicates_and_bit60_bridge [AValModel] :
    tls13_checked_tls13_record_type_valid_p (AVal.int 22) = aTrue ∧
    tls13_checked_tls13_record_type_valid_p (AVal.int 24) = AVal.nil ∧
    tls13_checked_tls13_hs_type_valid_p (AVal.int 24) = aTrue ∧
    tls13_checked_tls13_hs_type_valid_p (AVal.int 99) = AVal.nil ∧
    tls13_checked_tls13_hostname_byte_p (AVal.int 97) = aTrue ∧
    tls13_checked_tls13_hostname_byte_p (AVal.int 32) = AVal.nil ∧
    tls13_checked_bit60_set (AVal.int 0) (AVal.int 59) = AVal.int 576460752303423488 ∧
    tls13_checked_bit60_has_p (AVal.int 576460752303423488) (AVal.int 59) = aTrue ∧
    tls13_checked_bit60_has_p (AVal.int 576460752303423488) (AVal.int 58) = AVal.nil := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold tls13_checked_tls13_record_type_valid_p; simp [aGuard, aIn61, aFxHalf, aNumEq, aBool, aTruth]
  · unfold tls13_checked_tls13_record_type_valid_p; simp [aGuard, aIn61, aFxHalf, aNumEq, aBool, aTruth]
  · unfold tls13_checked_tls13_hs_type_valid_p; simp [aGuard, aIn61, aFxHalf, aNumEq, aBool, aTruth]
  · unfold tls13_checked_tls13_hs_type_valid_p; simp [aGuard, aIn61, aFxHalf, aNumEq, aBool, aTruth]
  · unfold tls13_checked_tls13_hostname_byte_p; simp [aGuard, aIn61, aFxHalf, aGe, aLe, aBool, aTruth]
  · unfold tls13_checked_tls13_hostname_byte_p; simp [aGuard, aIn61, aFxHalf, aGe, aLe, aBool, aTruth]
  · unfold tls13_checked_bit60_set; rfl
  · unfold tls13_checked_bit60_has_p; rfl
  · unfold tls13_checked_bit60_has_p; rfl

/-- Raw 61-bit `AValModel` correspondence for fail-closed negative-bounds guards & Finished/KeyUpdate `aRet61`. -/
theorem aval_tls13_bounds_and_key_update_bridge [AValModel] (xs : List Int) :
    tls13_checked_tls13_valid_records_p 10 (AVal.u8vec xs) (AVal.int (-1)) (AVal.int 6) = AVal.nil ∧
    tls13_checked_tls13_valid_handshake_p 10 (AVal.u8vec xs) (AVal.int (-1)) (AVal.int 5) = AVal.nil ∧
    tls13_checked_validate_finished (AVal.int 4) (AVal.int 36) = AVal.int 36 ∧
    tls13_checked_validate_finished (AVal.int 4) (AVal.int 68) = AVal.int (-4) ∧
    tls13_checked_validate_key_update (AVal.u8vec [24, 0, 0, 1, 1]) (AVal.int 4) (AVal.int 5) = AVal.int 5 ∧
    tls13_checked_validate_key_update (AVal.u8vec [24, 0, 0, 1, 2]) (AVal.int 4) (AVal.int 5) = AVal.int (-5) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold tls13_checked_tls13_valid_records_p
    simp [aGuardTy, aIsU8Vec, aGuard, aIn61, aFxHalf, aGe, aBool, aTruth]
  · unfold tls13_checked_tls13_valid_handshake_p
    simp [aGuardTy, aIsU8Vec, aGuard, aIn61, aFxHalf, aGe, aBool, aTruth]
  · unfold tls13_checked_validate_finished
    simp [aGuard, aIn61, aRet61, aSub, aNumEq, aFxHalf, aBool, aTruth]
  · unfold tls13_checked_validate_finished
    simp [aGuard, aIn61, aRet61, aSub, aNumEq, aFxHalf, aBool, aTruth]
  · unfold tls13_checked_validate_key_update tls13_checked_get_u8
    simp [aGuardTy, aIsU8Vec, aGuard, aIn61, aRet61, aSub, aNumEq, aNot, aGe, aLt, aU8VecLen, aU8VecRef, aU8Wrap, aFxHalf, aBool, aTruth]
  · unfold tls13_checked_validate_key_update tls13_checked_get_u8
    simp [aGuardTy, aIsU8Vec, aGuard, aIn61, aRet61, aSub, aNumEq, aNot, aGe, aLt, aU8VecLen, aU8VecRef, aU8Wrap, aFxHalf, aBool, aTruth]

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
