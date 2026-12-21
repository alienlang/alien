-- @alien-proof: extracted
/-
  JwtCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 sorryAx)
  formal proofs for `lib/jwt_checked.aln` (RFC 7515/7519 JWS/JWT Compact Serialization,
  RFC 4648 Section 5 Strict Non-Malleable Unpadded Base64URL, RFC 3629 UTF-8,
  RFC 8259 Streaming JSON Object + Algorithm-Confusion Validator, and Checked Encoders),
  extracted mechanically into `JwtCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import JwtCheckedExtracted

namespace JwtCheckedProof
open AlienPrelude JwtCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Shared Byte-Buffer, Arithmetic & Scratch Helpers -/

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

private theorem u8Ref_make (n v i : Int) (hn : 0 ≤ n) (hi0 : 0 ≤ i) (hi1 : i < n)
    (hv0 : 0 ≤ v) (hv1 : v ≤ 255) :
    aU8VecRefTyped (aU8VecMakeTyped n v) i = v := by
  unfold aU8VecRefTyped aU8VecMakeTyped
  have hlt : i.toNat < n.toNat := by omega
  simp only [show ¬ (n < 0) by omega, show ¬ (i < 0) by omega, ↓reduceIte,
             List.getElem?_replicate, hlt, ↓reduceIte, Option.getD_some]
  rw [u8Wrap_of_range hv0 hv1, u8Wrap_of_range hv0 hv1]

private theorem fdiv_pos_eq (v m : Int) (hm : 0 ≤ m) : Int.fdiv v m = v / m := by
  rw [Int.fdiv_eq_ediv]; simp [hm]

private theorem fmod_pos_eq (v m : Int) (hm : 0 ≤ m) : Int.fmod v m = v % m := by
  rw [Int.fmod_eq_emod]; simp [hm]

private theorem check_span_iff (n pos k : Int) :
    jwt_checked_check_span_typed n pos k = true ↔
      0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ k ∧ k ≤ n - pos := by
  unfold jwt_checked_check_span_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  constructor <;> intro h <;> omega

private theorem get_u8_eq (xs : List Int) (i : Int) (h0 : 0 ≤ i) (h1 : i < aU8VecLenTyped xs) :
    jwt_checked_get_u8_typed xs i = aU8VecRefTyped xs i := by
  unfold jwt_checked_get_u8_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem put_u8_eq (xs : List Int) (wp b : Int) (h0 : 0 ≤ wp)
    (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    jwt_checked_put_u8_typed xs wp b = aU8VecSetTyped xs wp b := by
  unfold jwt_checked_put_u8_typed
  simp only [show ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped xs))) && (decide (b ≥ 0))) &&
                   (decide (b ≤ 255))) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
             ↓reduceDIte]

private theorem put_u8_len (xs : List Int) (wp b : Int) :
    aU8VecLenTyped (jwt_checked_put_u8_typed xs wp b) = aU8VecLenTyped xs := by
  unfold jwt_checked_put_u8_typed; split
  · exact u8Len_set xs wp b
  · rfl

private theorem put_u8_ref_ne (xs : List Int) (wp j b : Int) (hj0 : 0 ≤ j) (hne : j ≠ wp) :
    aU8VecRefTyped (jwt_checked_put_u8_typed xs wp b) j = aU8VecRefTyped xs j := by
  unfold jwt_checked_put_u8_typed; split
  · rename_i h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact u8Ref_set_ne xs wp j b (by omega) hj0 hne
  · rfl

private theorem dite_elim {c : Prop} [Decidable c] {α : Type _} {P : α → Prop} {t : c → α} {e : ¬c → α}
    (ht : ∀ h, P (t h)) (he : ∀ h, P (e h)) : P (dite c t e) := by
  by_cases h : c <;> simp [h, ht, he]

private theorem zero_u8_span_props_nat (k : Nat) :
    ∀ (xs : List Int) (wp : Int), 0 ≤ wp → wp + ↑k ≤ aU8VecLenTyped xs →
      let out := jwt_checked_zero_u8_span_typed xs wp (↑k) (by omega)
      aU8VecLenTyped out = aU8VecLenTyped xs ∧
      (∀ j, 0 ≤ j → (j < wp ∨ wp + ↑k ≤ j) → aU8VecRefTyped out j = aU8VecRefTyped xs j) ∧
      (∀ j, wp ≤ j → j < wp + ↑k → aU8VecRefTyped out j = 0) := by
  induction k with
  | zero =>
    intro xs wp _ _
    unfold jwt_checked_zero_u8_span_typed
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    refine ⟨trivial, fun j _ _ => trivial, fun j h1 h2 => by omega⟩
  | succ m ih =>
    intro xs wp hwp hfit
    have hpos : ¬ ((↑(m + 1) : Int) ≤ 0) := by omega
    have hin : ((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped xs))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hstep : jwt_checked_zero_u8_span_typed xs wp (↑(m + 1)) (by omega) =
        jwt_checked_zero_u8_span_typed (jwt_checked_put_u8_typed xs wp 0) (wp + 1) (↑m) (by omega) := by
      conv => lhs; unfold jwt_checked_zero_u8_span_typed
      simp only [hpos, hin, ↓reduceDIte, show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    dsimp only; rw [hstep]
    have hlen1 : aU8VecLenTyped (jwt_checked_put_u8_typed xs wp 0) = aU8VecLenTyped xs := put_u8_len xs wp 0
    have hrec := ih (jwt_checked_put_u8_typed xs wp 0) (wp + 1) (by omega) (by omega)
    dsimp only at hrec
    refine ⟨by rw [hrec.1, hlen1], fun j hj ho => ?_, fun j h1 h2 => ?_⟩
    · rw [hrec.2.1 j hj (by omega), put_u8_ref_ne xs wp j 0 hj (by omega)]
    · by_cases hje : j = wp
      · subst hje
        rw [hrec.2.1 j (by omega) (by omega), put_u8_eq xs j 0 (by omega) (by omega) (by omega) (by omega),
            u8Ref_set_same xs j 0 (by omega) (by omega) (by omega) (by omega)]
      · exact hrec.2.2 j (by omega) (by omega)

private theorem zero_u8_span_props (rem : Int) (hrem : 0 ≤ rem) (xs : List Int) (wp : Int)
    (hwp : 0 ≤ wp) (hfit : wp + rem ≤ aU8VecLenTyped xs) :
    let out := jwt_checked_zero_u8_span_typed xs wp rem hrem
    aU8VecLenTyped out = aU8VecLenTyped xs ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + rem ≤ j) → aU8VecRefTyped out j = aU8VecRefTyped xs j) ∧
    (∀ j, wp ≤ j → j < wp + rem → aU8VecRefTyped out j = 0) := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le hrem
  exact zero_u8_span_props_nat k xs wp hwp hfit

private theorem scratch_set_rc_len (sc : List Int) (rc : Int) :
    aU8VecLenTyped (jwt_checked_scratch_set_rc_typed sc rc) = aU8VecLenTyped sc := by
  unfold jwt_checked_scratch_set_rc_typed; split
  · exact put_u8_len sc 0 _
  · rfl

private theorem scratch_set_rc_ref_pos (sc : List Int) (rc j : Int) (hj : 1 ≤ j) :
    aU8VecRefTyped (jwt_checked_scratch_set_rc_typed sc rc) j = aU8VecRefTyped sc j := by
  unfold jwt_checked_scratch_set_rc_typed; split
  · exact put_u8_ref_ne sc 0 j _ (by omega) (by omega)
  · rfl

private theorem scratch_rc_set_rc (sc : List Int) (rc : Int)
    (hlen : 1 ≤ aU8VecLenTyped sc) (hlo : -128 ≤ rc) (hhi : rc ≤ 127) :
    jwt_checked_jwt_scratch_rc_typed (jwt_checked_scratch_set_rc_typed sc rc) = rc := by
  have hcond : (((decide (aU8VecLenTyped sc ≥ 1)) && (decide (rc ≥ -128))) && (decide (rc ≤ 127))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  unfold jwt_checked_scratch_set_rc_typed jwt_checked_jwt_scratch_rc_typed
  simp only [hcond, ↓reduceDIte]
  by_cases hneg : rc < 0
  · simp only [hneg, ↓reduceDIte]
    rw [put_u8_eq sc 0 (256 + rc) (by omega) (by omega) (by omega) (by omega), u8Len_set]
    simp only [show ¬ (aU8VecLenTyped sc < 1) by omega, ↓reduceDIte]
    rw [get_u8_eq _ 0 (by omega) (by rw [u8Len_set]; omega),
        u8Ref_set_same sc 0 (256 + rc) (by omega) (by omega) (by omega) (by omega)]
    simp only [show 256 + rc ≥ 128 by omega, ↓reduceDIte]; omega
  · simp only [hneg, ↓reduceDIte]
    rw [put_u8_eq sc 0 rc (by omega) (by omega) (by omega) (by omega), u8Len_set]
    simp only [show ¬ (aU8VecLenTyped sc < 1) by omega, ↓reduceDIte]
    rw [get_u8_eq _ 0 (by omega) (by rw [u8Len_set]; omega),
        u8Ref_set_same sc 0 rc (by omega) (by omega) (by omega) (by omega)]
    simp only [show ¬ (rc ≥ 128) by omega, ↓reduceDIte]

/-- Scratch cleanliness invariant: all decoded-byte slots `sc[1..len)` are zero. -/
def ScratchClean (sc : List Int) : Prop :=
  ∀ i : Int, 1 ≤ i → i < aU8VecLenTyped sc → aU8VecRefTyped sc i = 0

/-- `jwt-scratch-new` always returns a clean scratch buffer (`∀ i ≥ 1, sc[i] = 0`). -/
theorem jwt_scratch_new_clean (max_dec : Int) :
    ScratchClean (jwt_checked_jwt_scratch_new_typed max_dec) := by
  intro i hi0 hi1
  unfold jwt_checked_jwt_scratch_new_typed at hi1 ⊢
  split at hi1 <;> rename_i h
  · simp only [h, ↓reduceDIte]
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    rw [u8Len_make (1 + max_dec) 0 (by omega)] at hi1
    exact u8Ref_make (1 + max_dec) 0 i (by omega) (by omega) hi1 (by omega) (by omega)
  · simp only [h, ↓reduceDIte]
    rw [u8Len_make 1 0 (by omega)] at hi1; omega

/-! ## Section 2: RFC 4648 Section 5 Strict Non-Malleable Base64URL Proofs -/

/-- Textbook RFC 4648 Section 5 Base64URL character-to-sextet specification. -/
def rfc4648CharVal (b : Int) : Int :=
  if 65 ≤ b ∧ b ≤ 90 then b - 65
  else if 97 ≤ b ∧ b ≤ 122 then b - 71
  else if 48 ≤ b ∧ b ≤ 57 then b + 4
  else if b = 45 then 62
  else if b = 95 then 63
  else -1

/-- Textbook RFC 4648 Section 5 non-malleable span predicate over `buf[pos..end_)`. -/
def ValidB64UrlSpan (buf : List Int) (pos end_ : Int) : Prop :=
  0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf ∧
  (end_ - pos) % 4 ≠ 1 ∧
  (∀ i, pos ≤ i → i < end_ → 0 ≤ rfc4648CharVal (aU8VecRefTyped buf i)) ∧
  ((end_ - pos) % 4 = 2 → rfc4648CharVal (aU8VecRefTyped buf (end_ - 1)) % 16 = 0) ∧
  ((end_ - pos) % 4 = 3 → rfc4648CharVal (aU8VecRefTyped buf (end_ - 1)) % 4 = 0)

/-- Exact characterization of `b64url-char-val` against RFC 4648 Section 5. -/
theorem b64url_char_val_exact (b : Int) :
    jwt_checked_b64url_char_val_typed b = rfc4648CharVal b := by
  unfold jwt_checked_b64url_char_val_typed rfc4648CharVal
  repeat (first | rfl | split | omega | simp_all [Bool.and_eq_true, decide_eq_true_eq])

/-- `b64url-char-val` hard-rejects standard Base64 `+`, `/`, padding `=`, whitespace, controls, and non-ASCII. -/
theorem b64url_char_val_rejects_illegal :
    jwt_checked_b64url_char_val_typed 43 = -1 ∧
    jwt_checked_b64url_char_val_typed 47 = -1 ∧
    jwt_checked_b64url_char_val_typed 61 = -1 ∧
    jwt_checked_b64url_char_val_typed 32 = -1 ∧
    jwt_checked_b64url_char_val_typed 0 = -1 ∧
    jwt_checked_b64url_char_val_typed 44 = -1 ∧
    jwt_checked_b64url_char_val_typed 46 = -1 ∧
    jwt_checked_b64url_char_val_typed 58 = -1 ∧
    jwt_checked_b64url_char_val_typed 64 = -1 ∧
    jwt_checked_b64url_char_val_typed 91 = -1 ∧
    jwt_checked_b64url_char_val_typed 94 = -1 ∧
    jwt_checked_b64url_char_val_typed 96 = -1 ∧
    jwt_checked_b64url_char_val_typed 123 = -1 ∧
    jwt_checked_b64url_char_val_typed 128 = -1 := by decide

/-- Exact bijection between `0..63` and RFC 4648 Section 5 alphabet via `b64url-val-char` and `b64url-char-val`. -/
theorem b64url_val_char_bijection (v : Int) (hv0 : 0 ≤ v) (hv1 : v ≤ 63) :
    jwt_checked_b64url_char_val_typed (jwt_checked_b64url_val_char_typed v) = v ∧
    0 ≤ jwt_checked_b64url_val_char_typed v ∧ jwt_checked_b64url_val_char_typed v ≤ 255 := by
  unfold jwt_checked_b64url_val_char_typed jwt_checked_b64url_char_val_typed
  repeat (first | split | omega | simp_all [Bool.and_eq_true, decide_eq_true_eq])

/-- Exact decoded-length formula and error codes (`-1` negative, `-3` mod 4 == 1). -/
theorem b64url_decoded_len_exact (n : Int) :
    (n < 0 → jwt_checked_b64url_decoded_len_typed n = -1) ∧
    (0 ≤ n → n % 4 = 1 → jwt_checked_b64url_decoded_len_typed n = -3) ∧
    (0 ≤ n → n % 4 = 0 → jwt_checked_b64url_decoded_len_typed n = 3 * (n / 4)) ∧
    (0 ≤ n → n % 4 = 2 → jwt_checked_b64url_decoded_len_typed n = 3 * (n / 4) + 1) ∧
    (0 ≤ n → n % 4 = 3 → jwt_checked_b64url_decoded_len_typed n = 3 * (n / 4) + 2) := by
  unfold jwt_checked_b64url_decoded_len_typed
  simp only [fdiv_pos_eq n 4 (by omega), fmod_pos_eq n 4 (by omega)]
  refine ⟨fun h => by simp [h],
          fun h0 h1 => by simp [show ¬(n < 0) by omega, h1],
          fun h0 h1 => by simp [show ¬(n < 0) by omega, h1],
          fun h0 h1 => by simp [show ¬(n < 0) by omega, h1],
          fun h0 h1 => by simp [show ¬(n < 0) by omega, h1]⟩

/-- Exact encoded-length formula (`-1` negative or > 61-bit fixnum bound `864691128455135231`, canonical unpadded length otherwise). -/
theorem b64url_encoded_len_exact (n : Int) :
    (n < 0 ∨ n > 864691128455135231 → jwt_checked_b64url_encoded_len_typed n = -1) ∧
    (0 ≤ n → n ≤ 864691128455135231 → n % 3 = 0 → jwt_checked_b64url_encoded_len_typed n = 4 * (n / 3)) ∧
    (0 ≤ n → n ≤ 864691128455135231 → n % 3 = 1 → jwt_checked_b64url_encoded_len_typed n = 4 * (n / 3) + 2) ∧
    (0 ≤ n → n ≤ 864691128455135231 → n % 3 = 2 → jwt_checked_b64url_encoded_len_typed n = 4 * (n / 3) + 3) := by
  unfold jwt_checked_b64url_encoded_len_typed
  simp only [fdiv_pos_eq n 3 (by omega), fmod_pos_eq n 3 (by omega)]
  refine ⟨fun h => ?_,
          fun h0 hhi h1 => by
            have hf : ((decide (n < 0)) || (decide (n > 864691128455135231))) = false := by
              simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
            simp only [hf, Bool.false_eq_true, ↓reduceDIte, h1],
          fun h0 hhi h1 => by
            have hf : ((decide (n < 0)) || (decide (n > 864691128455135231))) = false := by
              simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
            simp only [hf, Bool.false_eq_true, ↓reduceDIte, h1, show ¬ ((1 : Int) = 0) by omega]; omega,
          fun h0 hhi h1 => by
            have hf : ((decide (n < 0)) || (decide (n > 864691128455135231))) = false := by
              simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
            simp only [hf, Bool.false_eq_true, ↓reduceDIte, h1, show ¬ ((2 : Int) = 0) by omega]; omega⟩
  have ht : ((decide (n < 0)) || (decide (n > 864691128455135231))) = true := by
    simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h
  simp only [ht, ↓reduceDIte]

private theorem b64url_scan_chars_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ : Int), 0 ≤ i → i ≤ end_ → end_ ≤ aU8VecLenTyped buf → end_ - i = ↑k →
      (jwt_checked_b64url_scan_chars_typed buf i end_ (↑k) (by omega) = 0 ↔
        ∀ j, i ≤ j → j < end_ → 0 ≤ rfc4648CharVal (aU8VecRefTyped buf j)) ∧
      (jwt_checked_b64url_scan_chars_typed buf i end_ (↑k) (by omega) = 0 ∨
        jwt_checked_b64url_scan_chars_typed buf i end_ (↑k) (by omega) = -2) := by
  induction k with
  | zero =>
    intro buf i end_ _ _ _ hdiff
    have heq : jwt_checked_b64url_scan_chars_typed buf i end_ ((0 : Nat) : Int) (by omega) = 0 := by
      unfold jwt_checked_b64url_scan_chars_typed
      simp only [show i ≥ end_ by omega, ↓reduceDIte]
    rw [heq]
    exact ⟨⟨fun _ j h1 h2 => by omega, fun _ => rfl⟩, Or.inl rfl⟩
  | succ m ih =>
    intro buf i end_ hi0 hle hend hdiff
    have hlt : ¬ (i ≥ end_) := by omega
    have hpos : ¬ ((↑(m + 1) : Int) ≤ 0) := by omega
    have hstep : jwt_checked_b64url_scan_chars_typed buf i end_ (↑(m + 1)) (by omega) =
        if rfc4648CharVal (aU8VecRefTyped buf i) < 0 then -2
        else jwt_checked_b64url_scan_chars_typed buf (i + 1) end_ (↑m) (by omega) := by
      conv => lhs; unfold jwt_checked_b64url_scan_chars_typed
      simp only [hlt, hpos, ↓reduceDIte, get_u8_eq buf i hi0 (by omega), b64url_char_val_exact,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases hb : rfc4648CharVal (aU8VecRefTyped buf i) < 0 <;> simp [hb]
    rw [hstep]
    by_cases hbad : rfc4648CharVal (aU8VecRefTyped buf i) < 0
    · simp only [hbad, ↓reduceIte]
      exact ⟨⟨fun h => by omega, fun hall => by have := hall i (by omega) (by omega); omega⟩, Or.inr trivial⟩
    · simp only [hbad, ↓reduceIte]
      have hrec := ih buf (i + 1) end_ (by omega) (by omega) hend (by omega)
      refine ⟨⟨fun h j h1 h2 => ?_, fun hall => hrec.1.2 (fun j h1 h2 => hall j (by omega) h2)⟩, hrec.2⟩
      by_cases hje : j = i
      · subst hje; omega
      · exact hrec.1.1 h j (by omega) h2

private theorem b64url_scan_chars_iff (rem : Int) (hrem : 0 ≤ rem) (buf : List Int) (i end_ : Int)
    (hi0 : 0 ≤ i) (hle : i ≤ end_) (hend : end_ ≤ aU8VecLenTyped buf) (hdiff : end_ - i = rem) :
    (jwt_checked_b64url_scan_chars_typed buf i end_ rem hrem = 0 ↔
      ∀ j, i ≤ j → j < end_ → 0 ≤ rfc4648CharVal (aU8VecRefTyped buf j)) ∧
    (jwt_checked_b64url_scan_chars_typed buf i end_ rem hrem = 0 ∨
      jwt_checked_b64url_scan_chars_typed buf i end_ rem hrem = -2) := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le hrem
  exact b64url_scan_chars_nat k buf i end_ hi0 hle hend hdiff

/-- Complete soundness & exact error-code characterization of `b64url-validate-span` (`-1`, `-2`, `-3`, `-4`). -/
theorem b64url_validate_span_sound (buf : List Int) (pos end_ : Int) :
    (pos < 0 ∨ end_ < 0 ∨ pos > end_ ∨ end_ > aU8VecLenTyped buf →
      jwt_checked_b64url_validate_span_typed buf pos end_ = -1) ∧
    (0 ≤ pos → pos ≤ end_ → end_ ≤ aU8VecLenTyped buf → (end_ - pos) % 4 = 1 →
      jwt_checked_b64url_validate_span_typed buf pos end_ = -3) ∧
    (0 ≤ pos → pos ≤ end_ → end_ ≤ aU8VecLenTyped buf → (end_ - pos) % 4 ≠ 1 →
      (∃ j, pos ≤ j ∧ j < end_ ∧ rfc4648CharVal (aU8VecRefTyped buf j) < 0) →
      jwt_checked_b64url_validate_span_typed buf pos end_ = -2) ∧
    (0 ≤ jwt_checked_b64url_validate_span_typed buf pos end_ ↔ ValidB64UrlSpan buf pos end_) := by
  have hb_err : pos < 0 ∨ end_ < 0 ∨ pos > end_ ∨ end_ > aU8VecLenTyped buf →
      jwt_checked_b64url_validate_span_typed buf pos end_ = -1 := by
    intro h; unfold jwt_checked_b64url_validate_span_typed
    have ht : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
               (decide (end_ > aU8VecLenTyped buf))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [ht, ↓reduceDIte]
  have hlen_err : 0 ≤ pos → pos ≤ end_ → end_ ≤ aU8VecLenTyped buf → (end_ - pos) % 4 = 1 →
      jwt_checked_b64url_validate_span_typed buf pos end_ = -3 := by
    intro h0 h1 h2 h3; unfold jwt_checked_b64url_validate_span_typed
    have hf : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
               (decide (end_ > aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hf, Bool.false_eq_true, ↓reduceDIte, fmod_pos_eq _ 4 (by omega), h3]
  have hch_err : 0 ≤ pos → pos ≤ end_ → end_ ≤ aU8VecLenTyped buf → (end_ - pos) % 4 ≠ 1 →
      (∃ j, pos ≤ j ∧ j < end_ ∧ rfc4648CharVal (aU8VecRefTyped buf j) < 0) →
      jwt_checked_b64url_validate_span_typed buf pos end_ = -2 := by
    intro h0 h1 h2 h3 ⟨j, hj0, hj1, hjb⟩; unfold jwt_checked_b64url_validate_span_typed
    have hf : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
               (decide (end_ > aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hsc := b64url_scan_chars_iff (end_ - pos) (by omega) buf pos end_ h0 h1 h2 rfl
    have hneg : jwt_checked_b64url_scan_chars_typed buf pos end_ (end_ - pos) (by omega) = -2 := by
      rcases hsc.2 with h0s | h2s
      · have := hsc.1.1 h0s j hj0 hj1; omega
      · exact h2s
    simp only [hf, Bool.false_eq_true, ↓reduceDIte, fmod_pos_eq _ 4 (by omega), h3, hneg,
               show (-2 : Int) < 0 by omega]
  refine ⟨hb_err, hlen_err, hch_err, ?_⟩
  constructor
  · intro hok
    by_cases hbad : pos < 0 ∨ end_ < 0 ∨ pos > end_ ∨ end_ > aU8VecLenTyped buf
    · rw [hb_err hbad] at hok; omega
    have h0 : 0 ≤ pos := by omega
    have h1 : pos ≤ end_ := by omega
    have h2 : end_ ≤ aU8VecLenTyped buf := by omega
    have hr1 : (end_ - pos) % 4 ≠ 1 := by
      intro heq; rw [hlen_err h0 h1 h2 heq] at hok; omega
    have hsc := b64url_scan_chars_iff (end_ - pos) (by omega) buf pos end_ h0 h1 h2 rfl
    have hall : ∀ j, pos ≤ j → j < end_ → 0 ≤ rfc4648CharVal (aU8VecRefTyped buf j) := by
      intro j hj0 hj1
      by_cases hlt : rfc4648CharVal (aU8VecRefTyped buf j) < 0
      · rw [hch_err h0 h1 h2 hr1 ⟨j, hj0, hj1, hlt⟩] at hok; omega
      · omega
    have hsc0 : jwt_checked_b64url_scan_chars_typed buf pos end_ (end_ - pos) (by omega) = 0 := hsc.1.2 hall
    have hf : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
               (decide (end_ > aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold jwt_checked_b64url_validate_span_typed at hok
    simp only [hf, Bool.false_eq_true, ↓reduceDIte, fmod_pos_eq _ 4 (by omega), hr1, hsc0,
               show ¬ ((0 : Int) < 0) by omega] at hok
    refine ⟨h0, h1, h2, hr1, hall, ?_, ?_⟩
    · intro hr2
      simp only [hr2, ↓reduceDIte, get_u8_eq buf (end_ - 1) (by omega) (by omega),
                 b64url_char_val_exact, fmod_pos_eq _ 16 (by omega)] at hok
      by_cases hne : rfc4648CharVal (aU8VecRefTyped buf (end_ - 1)) % 16 = 0
      · exact hne
      · simp only [hne, decide_false, Bool.not_false, ↓reduceDIte] at hok; omega
    · intro hr3
      simp only [hr3, show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte,
                 get_u8_eq buf (end_ - 1) (by omega) (by omega),
                 b64url_char_val_exact, fmod_pos_eq _ 4 (by omega)] at hok
      by_cases hne : rfc4648CharVal (aU8VecRefTyped buf (end_ - 1)) % 4 = 0
      · exact hne
      · simp only [hne, decide_false, Bool.not_false, ↓reduceDIte] at hok; omega
  · rintro ⟨h0, h1, h2, hr1, hall, ht2, ht3⟩
    have hf : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
               (decide (end_ > aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hsc0 := (b64url_scan_chars_iff (end_ - pos) (by omega) buf pos end_ h0 h1 h2 rfl).1.2 hall
    unfold jwt_checked_b64url_validate_span_typed
    simp only [hf, Bool.false_eq_true, ↓reduceDIte, fmod_pos_eq _ 4 (by omega), hr1, hsc0,
               show ¬ ((0 : Int) < 0) by omega]
    have hdl := b64url_decoded_len_exact (end_ - pos)
    by_cases hr2 : (end_ - pos) % 4 = 2
    · simp only [hr2, ↓reduceDIte, get_u8_eq buf (end_ - 1) (by omega) (by omega),
                 b64url_char_val_exact, fmod_pos_eq _ 16 (by omega), ht2 hr2,
                 decide_true, Bool.not_true, Bool.false_eq_true]
      rw [hdl.2.2.2.1 (by omega) hr2]; omega
    · by_cases hr3 : (end_ - pos) % 4 = 3
      · simp only [hr2, hr3, show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte,
                   get_u8_eq buf (end_ - 1) (by omega) (by omega),
                   b64url_char_val_exact, fmod_pos_eq _ 4 (by omega), ht3 hr3,
                   decide_true, Bool.not_true, Bool.false_eq_true]
        rw [hdl.2.2.2.2 (by omega) hr3]; omega
      · have hr0 : (end_ - pos) % 4 = 0 := by omega
        simp only [hr2, hr3, ↓reduceDIte]
        rw [hdl.2.2.1 (by omega) hr0]; omega

/-- Universal RFC 4648 Section 5 Non-Malleability Theorem:
    for ANY valid Base64URL span `buf[pos..end_)`, replacing the final sextet with ANY valid
    Base64URL character having non-zero trailing padding bits (`rem=2`: `v' % 16 ≠ 0`; `rem=3`: `v' % 4 ≠ 0`)
    ALWAYS causes `b64url-validate-span` to return `-4`. -/
theorem b64url_non_malleability (buf : List Int) (pos end_ v' : Int)
    (hval : ValidB64UrlSpan buf pos end_)
    (hv0 : 0 ≤ v') (hv1 : v' ≤ 63) :
    let flipped := aU8VecSetTyped buf (end_ - 1) (jwt_checked_b64url_val_char_typed v')
    ((end_ - pos) % 4 = 2 → v' % 16 ≠ 0 →
      jwt_checked_b64url_validate_span_typed flipped pos end_ = -4) ∧
    ((end_ - pos) % 4 = 3 → v' % 4 ≠ 0 →
      jwt_checked_b64url_validate_span_typed flipped pos end_ = -4) := by
  dsimp only
  rcases hval with ⟨h0, h1, h2, hr1, hall, _, _⟩
  have hbij := b64url_val_char_bijection v' hv0 hv1
  have hlen : aU8VecLenTyped (aU8VecSetTyped buf (end_ - 1) (jwt_checked_b64url_val_char_typed v')) =
      aU8VecLenTyped buf := u8Len_set buf _ _
  have hchars : ∀ hr_pos : 0 < end_ - pos,
      ∀ j, pos ≤ j → j < end_ →
        0 ≤ rfc4648CharVal (aU8VecRefTyped (aU8VecSetTyped buf (end_ - 1) (jwt_checked_b64url_val_char_typed v')) j) := by
    intro hr_pos j hj0 hj1
    by_cases hlast : j = end_ - 1
    · subst hlast
      rw [u8Ref_set_same buf (end_ - 1) _ (by omega) (by omega) hbij.2.1 hbij.2.2,
          ← b64url_char_val_exact, hbij.1]; omega
    · rw [u8Ref_set_ne buf (end_ - 1) j _ (by omega) (by omega) hlast]
      exact hall j hj0 hj1
  constructor
  · intro hr2 hnz
    have hpos : 0 < end_ - pos := by omega
    have hsc0 := (b64url_scan_chars_iff (end_ - pos) (by omega) _ pos end_ h0 h1 (by omega) rfl).1.2 (hchars hpos)
    have hf : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
               (decide (end_ > aU8VecLenTyped (aU8VecSetTyped buf (end_ - 1) (jwt_checked_b64url_val_char_typed v'))))) = false := by
      rw [hlen]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold jwt_checked_b64url_validate_span_typed
    simp only [hf, Bool.false_eq_true, ↓reduceDIte, fmod_pos_eq _ 4 (by omega), hr2,
               show ¬ ((2 : Int) = 1) by omega, hsc0, show ¬ ((0 : Int) < 0) by omega,
               get_u8_eq _ (end_ - 1) (by omega) (by rw [hlen]; omega),
               u8Ref_set_same buf (end_ - 1) _ (by omega) (by omega) hbij.2.1 hbij.2.2,
               hbij.1, fmod_pos_eq v' 16 (by omega), show ¬ (v' % 16 = 0) from hnz,
               decide_false, Bool.not_false]
  · intro hr3 hnz
    have hpos : 0 < end_ - pos := by omega
    have hsc0 := (b64url_scan_chars_iff (end_ - pos) (by omega) _ pos end_ h0 h1 (by omega) rfl).1.2 (hchars hpos)
    have hf : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
               (decide (end_ > aU8VecLenTyped (aU8VecSetTyped buf (end_ - 1) (jwt_checked_b64url_val_char_typed v'))))) = false := by
      rw [hlen]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold jwt_checked_b64url_validate_span_typed
    simp only [hf, Bool.false_eq_true, ↓reduceDIte, fmod_pos_eq _ 4 (by omega), hr3,
               show ¬ ((3 : Int) = 1) by omega, show ¬ ((3 : Int) = 2) by omega,
               hsc0, show ¬ ((0 : Int) < 0) by omega,
               get_u8_eq _ (end_ - 1) (by omega) (by rw [hlen]; omega),
               u8Ref_set_same buf (end_ - 1) _ (by omega) (by omega) hbij.2.1 hbij.2.2,
               hbij.1, fmod_pos_eq v' 4 (by omega), show ¬ (v' % 4 = 0) from hnz,
               decide_false, Bool.not_false]

/-- Wrapper propagation: `b64url-validate-span` -> `b64url-decode-check` -> `b64url-decode-into` / `b64url-decode-checked`
    plus exact `-5` undersized destination check. -/
theorem b64url_decode_error_propagation (src dst : List Int) (pos end_ dst_off : Int) :
    (jwt_checked_b64url_validate_span_typed src pos end_ < 0 →
      jwt_checked_b64url_decode_check_typed src pos end_ (aU8VecLenTyped dst) dst_off =
        jwt_checked_b64url_validate_span_typed src pos end_ ∧
      jwt_checked_b64url_decode_into_typed src pos end_ dst dst_off = dst ∧
      jwt_checked_b64url_decode_checked_typed src pos end_ =
        ResultResult.result_err (jwt_checked_b64url_validate_span_typed src pos end_)) ∧
    (0 ≤ jwt_checked_b64url_validate_span_typed src pos end_ →
      (dst_off < 0 ∨ dst_off > aU8VecLenTyped dst ∨
       jwt_checked_b64url_validate_span_typed src pos end_ > aU8VecLenTyped dst - dst_off) →
      jwt_checked_b64url_decode_check_typed src pos end_ (aU8VecLenTyped dst) dst_off = -5 ∧
      jwt_checked_b64url_decode_into_typed src pos end_ dst dst_off = dst) := by
  constructor
  · intro herr
    have hchk : jwt_checked_b64url_decode_check_typed src pos end_ (aU8VecLenTyped dst) dst_off =
        jwt_checked_b64url_validate_span_typed src pos end_ := by
      unfold jwt_checked_b64url_decode_check_typed; simp [herr]
    refine ⟨hchk, ?_, ?_⟩
    · unfold jwt_checked_b64url_decode_into_typed
      simp only [hchk, herr, decide_true, Bool.true_or, ↓reduceDIte]
    · unfold jwt_checked_b64url_decode_checked_typed; simp [herr]
  · intro hok hcap
    have hln := u8Len_nonneg dst
    have hchk : jwt_checked_b64url_decode_check_typed src pos end_ (aU8VecLenTyped dst) dst_off = -5 := by
      unfold jwt_checked_b64url_decode_check_typed
      simp only [show ¬ (jwt_checked_b64url_validate_span_typed src pos end_ < 0) by omega, ↓reduceDIte]
      have ht : ((((decide (aU8VecLenTyped dst < 0)) || (decide (dst_off < 0))) ||
                  (decide (dst_off > aU8VecLenTyped dst))) ||
                 (decide (jwt_checked_b64url_validate_span_typed src pos end_ > aU8VecLenTyped dst - dst_off))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [ht, ↓reduceDIte]
    refine ⟨hchk, ?_⟩
    unfold jwt_checked_b64url_decode_into_typed
    simp only [hchk, show (-5 : Int) < 0 by omega, decide_true, Bool.true_or, ↓reduceDIte]

/-- Wrapper propagation for `b64url-encode-check` / `b64url-encode-into` (`-1` bounds/overflow, `-5` undersized). -/
theorem b64url_encode_error_propagation (src dst : List Int) (pos end_ dst_off : Int) :
    (pos < 0 ∨ end_ < 0 ∨ pos > end_ ∨ end_ > aU8VecLenTyped src →
      jwt_checked_b64url_encode_check_typed src pos end_ (aU8VecLenTyped dst) dst_off = -1 ∧
      jwt_checked_b64url_encode_into_typed src pos end_ dst dst_off = dst ∧
      jwt_checked_b64url_encode_checked_typed src pos end_ = ResultResult.result_err (-1)) ∧
    (0 ≤ pos → pos ≤ end_ → end_ ≤ aU8VecLenTyped src → end_ - pos ≤ 864691128455135231 →
      (dst_off < 0 ∨ dst_off > aU8VecLenTyped dst ∨
       jwt_checked_b64url_encoded_len_typed (end_ - pos) > aU8VecLenTyped dst - dst_off) →
      jwt_checked_b64url_encode_check_typed src pos end_ (aU8VecLenTyped dst) dst_off = -5 ∧
      jwt_checked_b64url_encode_into_typed src pos end_ dst dst_off = dst) := by
  constructor
  · intro hbad
    have ht : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
               (decide (end_ > aU8VecLenTyped src))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    have hchk : jwt_checked_b64url_encode_check_typed src pos end_ (aU8VecLenTyped dst) dst_off = -1 := by
      unfold jwt_checked_b64url_encode_check_typed; simp only [ht, ↓reduceDIte]
    refine ⟨hchk, ?_, ?_⟩
    · unfold jwt_checked_b64url_encode_into_typed
      simp only [hchk, show (-1 : Int) < 0 by omega, decide_true, Bool.true_or, ↓reduceDIte]
    · unfold jwt_checked_b64url_encode_checked_typed; simp only [ht, ↓reduceDIte]
  · intro h0 h1 h2 hmax hcap
    have hln := u8Len_nonneg dst
    have hel := b64url_encoded_len_exact (end_ - pos)
    have hel_nn : 0 ≤ jwt_checked_b64url_encoded_len_typed (end_ - pos) := by
      by_cases hr0 : (end_ - pos) % 3 = 0
      · rw [hel.2.1 (by omega) hmax hr0]; omega
      · by_cases hr1 : (end_ - pos) % 3 = 1
        · rw [hel.2.2.1 (by omega) hmax hr1]; omega
        · rw [hel.2.2.2 (by omega) hmax (by omega)]; omega
    have hf : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
               (decide (end_ > aU8VecLenTyped src))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hchk : jwt_checked_b64url_encode_check_typed src pos end_ (aU8VecLenTyped dst) dst_off = -5 := by
      unfold jwt_checked_b64url_encode_check_typed
      have ht : ((((decide (aU8VecLenTyped dst < 0)) || (decide (dst_off < 0))) ||
                  (decide (dst_off > aU8VecLenTyped dst))) ||
                 (decide (jwt_checked_b64url_encoded_len_typed (end_ - pos) > aU8VecLenTyped dst - dst_off))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [hf, Bool.false_eq_true, show ¬ (jwt_checked_b64url_encoded_len_typed (end_ - pos) < 0) by omega, ht, ↓reduceDIte]
    refine ⟨hchk, ?_⟩
    unfold jwt_checked_b64url_encode_into_typed
    simp only [hchk, show (-5 : Int) < 0 by omega, decide_true, Bool.true_or, ↓reduceDIte]

/-! ## Section 3: Universal Base64URL Encode -> Validate -> Decode Byte-for-Byte Inverse -/

private theorem encode_triples_nat (m : Nat) :
    ∀ (src dst : List Int) (sp dp : Int),
      0 ≤ sp → sp + 3 * ↑m ≤ aU8VecLenTyped src →
      0 ≤ dp → dp + 4 * ↑m ≤ aU8VecLenTyped dst →
      let out := jwt_checked_b64url_encode_triples_typed src sp dst dp (↑m) (by omega)
      aU8VecLenTyped out = aU8VecLenTyped dst ∧
      (∀ j, 0 ≤ j → (j < dp ∨ dp + 4 * ↑m ≤ j) → aU8VecRefTyped out j = aU8VecRefTyped dst j) ∧
      (∀ k, 0 ≤ k → k < ↑m →
        let b0 := aU8VecRefTyped src (sp + 3 * k)
        let b1 := aU8VecRefTyped src (sp + 3 * k + 1)
        let b2 := aU8VecRefTyped src (sp + 3 * k + 2)
        aU8VecRefTyped out (dp + 4 * k) = jwt_checked_b64url_val_char_typed (b0 / 4) ∧
        aU8VecRefTyped out (dp + 4 * k + 1) = jwt_checked_b64url_val_char_typed ((b0 % 4) * 16 + b1 / 16) ∧
        aU8VecRefTyped out (dp + 4 * k + 2) = jwt_checked_b64url_val_char_typed ((b1 % 16) * 4 + b2 / 64) ∧
        aU8VecRefTyped out (dp + 4 * k + 3) = jwt_checked_b64url_val_char_typed (b2 % 64)) := by
  induction m with
  | zero =>
    intro src dst sp dp _ _ _ _
    unfold jwt_checked_b64url_encode_triples_typed
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    exact ⟨trivial, fun j _ _ => trivial, fun k h1 h2 => by omega⟩
  | succ m ih =>
    intro src dst sp dp hsp hsp1 hdp hdp1
    have hb0 := u8Ref_bounds src sp
    have hb1 := u8Ref_bounds src (sp + 1)
    have hb2 := u8Ref_bounds src (sp + 2)
    let b0 := aU8VecRefTyped src sp
    let b1 := aU8VecRefTyped src (sp + 1)
    let b2 := aU8VecRefTyped src (sp + 2)
    let c0 := jwt_checked_b64url_val_char_typed (b0 / 4)
    let c1 := jwt_checked_b64url_val_char_typed ((b0 % 4) * 16 + b1 / 16)
    let c2 := jwt_checked_b64url_val_char_typed ((b1 % 16) * 4 + b2 / 64)
    let c3 := jwt_checked_b64url_val_char_typed (b2 % 64)
    have hc0 := b64url_val_char_bijection (b0 / 4) (by omega) (by omega)
    have hc1 := b64url_val_char_bijection ((b0 % 4) * 16 + b1 / 16) (by omega) (by omega)
    have hc2 := b64url_val_char_bijection ((b1 % 16) * 4 + b2 / 64) (by omega) (by omega)
    have hc3 := b64url_val_char_bijection (b2 % 64) (by omega) (by omega)
    let d3 := aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped dst dp c0) (dp + 1) c1) (dp + 2) c2) (dp + 3) c3
    have hstep : jwt_checked_b64url_encode_triples_typed src sp dst dp (↑(m + 1)) (by omega) =
        jwt_checked_b64url_encode_triples_typed src (sp + 3) d3 (dp + 4) (↑m) (by omega) := by
      conv => lhs; unfold jwt_checked_b64url_encode_triples_typed
      simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
                 get_u8_eq src sp hsp (by omega), get_u8_eq src (sp + 1) (by omega) (by omega),
                 get_u8_eq src (sp + 2) (by omega) (by omega),
                 fdiv_pos_eq _ 4 (by omega), fdiv_pos_eq _ 16 (by omega), fdiv_pos_eq _ 64 (by omega),
                 fmod_pos_eq _ 4 (by omega), fmod_pos_eq _ 16 (by omega), fmod_pos_eq _ 64 (by omega),
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      rw [put_u8_eq dst dp c0 hdp (by omega) hc0.2.1 hc0.2.2,
          put_u8_eq _ (dp + 1) c1 (by omega) (by rw [u8Len_set]; omega) hc1.2.1 hc1.2.2,
          put_u8_eq _ (dp + 2) c2 (by omega) (by rw [u8Len_set, u8Len_set]; omega) hc2.2.1 hc2.2.2,
          put_u8_eq _ (dp + 3) c3 (by omega) (by rw [u8Len_set, u8Len_set, u8Len_set]; omega) hc3.2.1 hc3.2.2]
    dsimp only; rw [hstep]
    have hd3_len : aU8VecLenTyped d3 = aU8VecLenTyped dst := by
      dsimp only [d3]; rw [u8Len_set, u8Len_set, u8Len_set, u8Len_set]
    have hrec := ih src d3 (sp + 3) (dp + 4) (by omega) (by omega) (by omega) (by rw [hd3_len]; omega)
    dsimp only at hrec
    refine ⟨by rw [hrec.1, hd3_len], fun j hj ho => ?_, fun k hk0 hk1 => ?_⟩
    · rw [hrec.2.1 j hj (by omega)]
      dsimp only [d3]
      rw [u8Ref_set_ne _ (dp + 3) j _ (by omega) hj (by omega),
          u8Ref_set_ne _ (dp + 2) j _ (by omega) hj (by omega),
          u8Ref_set_ne _ (dp + 1) j _ (by omega) hj (by omega),
          u8Ref_set_ne _ dp j _ hdp hj (by omega)]
    · by_cases hk : k = 0
      · subst hk
        simp only [Int.mul_zero, Int.add_zero]
        rw [hrec.2.1 dp hdp (by omega), hrec.2.1 (dp + 1) (by omega) (by omega),
            hrec.2.1 (dp + 2) (by omega) (by omega), hrec.2.1 (dp + 3) (by omega) (by omega)]
        dsimp only [d3]
        refine ⟨?_, ?_, ?_, ?_⟩
        · rw [u8Ref_set_ne _ (dp + 3) dp _ (by omega) hdp (by omega),
              u8Ref_set_ne _ (dp + 2) dp _ (by omega) hdp (by omega),
              u8Ref_set_ne _ (dp + 1) dp _ (by omega) hdp (by omega),
              u8Ref_set_same dst dp c0 hdp (by omega) hc0.2.1 hc0.2.2]
        · rw [u8Ref_set_ne _ (dp + 3) (dp + 1) _ (by omega) (by omega) (by omega),
              u8Ref_set_ne _ (dp + 2) (dp + 1) _ (by omega) (by omega) (by omega),
              u8Ref_set_same _ (dp + 1) c1 (by omega) (by rw [u8Len_set]; omega) hc1.2.1 hc1.2.2]
        · rw [u8Ref_set_ne _ (dp + 3) (dp + 2) _ (by omega) (by omega) (by omega),
              u8Ref_set_same _ (dp + 2) c2 (by omega) (by rw [u8Len_set, u8Len_set]; omega) hc2.2.1 hc2.2.2]
        · rw [u8Ref_set_same _ (dp + 3) c3 (by omega) (by rw [u8Len_set, u8Len_set, u8Len_set]; omega) hc3.2.1 hc3.2.2]
      · have hrk := hrec.2.2 (k - 1) (by omega) (by omega)
        simp only [show sp + 3 + 3 * (k - 1) = sp + 3 * k by omega,
                   show dp + 4 + 4 * (k - 1) = dp + 4 * k by omega] at hrk
        exact hrk

private theorem encode_triples_props (triples : Int) (ht : 0 ≤ triples) (src dst : List Int) (sp dp : Int)
    (hsp : 0 ≤ sp) (hsp1 : sp + 3 * triples ≤ aU8VecLenTyped src)
    (hdp : 0 ≤ dp) (hdp1 : dp + 4 * triples ≤ aU8VecLenTyped dst) :
    let out := jwt_checked_b64url_encode_triples_typed src sp dst dp triples ht
    aU8VecLenTyped out = aU8VecLenTyped dst ∧
    (∀ j, 0 ≤ j → (j < dp ∨ dp + 4 * triples ≤ j) → aU8VecRefTyped out j = aU8VecRefTyped dst j) ∧
    (∀ k, 0 ≤ k → k < triples →
      let b0 := aU8VecRefTyped src (sp + 3 * k)
      let b1 := aU8VecRefTyped src (sp + 3 * k + 1)
      let b2 := aU8VecRefTyped src (sp + 3 * k + 2)
      aU8VecRefTyped out (dp + 4 * k) = jwt_checked_b64url_val_char_typed (b0 / 4) ∧
      aU8VecRefTyped out (dp + 4 * k + 1) = jwt_checked_b64url_val_char_typed ((b0 % 4) * 16 + b1 / 16) ∧
      aU8VecRefTyped out (dp + 4 * k + 2) = jwt_checked_b64url_val_char_typed ((b1 % 16) * 4 + b2 / 64) ∧
      aU8VecRefTyped out (dp + 4 * k + 3) = jwt_checked_b64url_val_char_typed (b2 % 64)) := by
  obtain ⟨m, rfl⟩ := Int.eq_ofNat_of_zero_le ht
  exact encode_triples_nat m src dst sp dp hsp hsp1 hdp hdp1

private theorem decode_quads_nat (m : Nat) :
    ∀ (src dst : List Int) (sp dp : Int),
      0 ≤ sp → sp + 4 * ↑m ≤ aU8VecLenTyped src →
      0 ≤ dp → dp + 3 * ↑m ≤ aU8VecLenTyped dst →
      (∀ j, sp ≤ j → j < sp + 4 * ↑m → 0 ≤ jwt_checked_b64url_char_val_typed (aU8VecRefTyped src j)) →
      let out := jwt_checked_b64url_decode_quads_typed src sp dst dp (↑m) (by omega)
      aU8VecLenTyped out = aU8VecLenTyped dst ∧
      (∀ j, 0 ≤ j → (j < dp ∨ dp + 3 * ↑m ≤ j) → aU8VecRefTyped out j = aU8VecRefTyped dst j) ∧
      (∀ k, 0 ≤ k → k < ↑m →
        let v0 := jwt_checked_b64url_char_val_typed (aU8VecRefTyped src (sp + 4 * k))
        let v1 := jwt_checked_b64url_char_val_typed (aU8VecRefTyped src (sp + 4 * k + 1))
        let v2 := jwt_checked_b64url_char_val_typed (aU8VecRefTyped src (sp + 4 * k + 2))
        let v3 := jwt_checked_b64url_char_val_typed (aU8VecRefTyped src (sp + 4 * k + 3))
        aU8VecRefTyped out (dp + 3 * k) = v0 * 4 + v1 / 16 ∧
        aU8VecRefTyped out (dp + 3 * k + 1) = (v1 % 16) * 16 + v2 / 4 ∧
        aU8VecRefTyped out (dp + 3 * k + 2) = (v2 % 4) * 64 + v3) := by
  induction m with
  | zero =>
    intro src dst sp dp _ _ _ _ _
    unfold jwt_checked_b64url_decode_quads_typed
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    exact ⟨trivial, fun j _ _ => trivial, fun k h1 h2 => by omega⟩
  | succ m ih =>
    intro src dst sp dp hsp hsp1 hdp hdp1 hall
    have hv_hi : ∀ b, jwt_checked_b64url_char_val_typed b ≤ 63 := by
      intro b; rw [b64url_char_val_exact]; unfold rfc4648CharVal; repeat (first | split | omega)
    let v0 := jwt_checked_b64url_char_val_typed (aU8VecRefTyped src sp)
    let v1 := jwt_checked_b64url_char_val_typed (aU8VecRefTyped src (sp + 1))
    let v2 := jwt_checked_b64url_char_val_typed (aU8VecRefTyped src (sp + 2))
    let v3 := jwt_checked_b64url_char_val_typed (aU8VecRefTyped src (sp + 3))
    have h00 : 0 ≤ v0 := hall sp (by omega) (by omega); have h01 : v0 ≤ 63 := hv_hi _
    have h10 : 0 ≤ v1 := hall (sp + 1) (by omega) (by omega); have h11 : v1 ≤ 63 := hv_hi _
    have h20 : 0 ≤ v2 := hall (sp + 2) (by omega) (by omega); have h21 : v2 ≤ 63 := hv_hi _
    have h30 : 0 ≤ v3 := hall (sp + 3) (by omega) (by omega); have h31 : v3 ≤ 63 := hv_hi _
    let b0 := v0 * 4 + v1 / 16
    let b1 := (v1 % 16) * 16 + v2 / 4
    let b2 := (v2 % 4) * 64 + v3
    let d2 := aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped dst dp b0) (dp + 1) b1) (dp + 2) b2
    have hstep : jwt_checked_b64url_decode_quads_typed src sp dst dp (↑(m + 1)) (by omega) =
        jwt_checked_b64url_decode_quads_typed src (sp + 4) d2 (dp + 3) (↑m) (by omega) := by
      conv => lhs; unfold jwt_checked_b64url_decode_quads_typed
      simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
                 get_u8_eq src sp hsp (by omega), get_u8_eq src (sp + 1) (by omega) (by omega),
                 get_u8_eq src (sp + 2) (by omega) (by omega), get_u8_eq src (sp + 3) (by omega) (by omega),
                 fdiv_pos_eq _ 16 (by omega), fdiv_pos_eq _ 4 (by omega),
                 fmod_pos_eq _ 16 (by omega), fmod_pos_eq _ 4 (by omega),
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      rw [put_u8_eq dst dp b0 hdp (by omega) (by omega) (by omega),
          put_u8_eq _ (dp + 1) b1 (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega),
          put_u8_eq _ (dp + 2) b2 (by omega) (by rw [u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
    dsimp only; rw [hstep]
    have hd2_len : aU8VecLenTyped d2 = aU8VecLenTyped dst := by
      dsimp only [d2]; rw [u8Len_set, u8Len_set, u8Len_set]
    have hrec := ih src d2 (sp + 4) (dp + 3) (by omega) (by omega) (by omega) (by rw [hd2_len]; omega)
      (fun j hj0 hj1 => hall j (by omega) (by omega))
    dsimp only at hrec
    refine ⟨by rw [hrec.1, hd2_len], fun j hj ho => ?_, fun k hk0 hk1 => ?_⟩
    · rw [hrec.2.1 j hj (by omega)]
      dsimp only [d2]
      rw [u8Ref_set_ne _ (dp + 2) j _ (by omega) hj (by omega),
          u8Ref_set_ne _ (dp + 1) j _ (by omega) hj (by omega),
          u8Ref_set_ne _ dp j _ hdp hj (by omega)]
    · by_cases hk : k = 0
      · subst hk
        simp only [Int.mul_zero, Int.add_zero]
        rw [hrec.2.1 dp hdp (by omega), hrec.2.1 (dp + 1) (by omega) (by omega),
            hrec.2.1 (dp + 2) (by omega) (by omega)]
        dsimp only [d2]
        refine ⟨?_, ?_, ?_⟩
        · rw [u8Ref_set_ne _ (dp + 2) dp _ (by omega) hdp (by omega),
              u8Ref_set_ne _ (dp + 1) dp _ (by omega) hdp (by omega),
              u8Ref_set_same dst dp b0 hdp (by omega) (by omega) (by omega)]
        · rw [u8Ref_set_ne _ (dp + 2) (dp + 1) _ (by omega) (by omega) (by omega),
              u8Ref_set_same _ (dp + 1) b1 (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
        · rw [u8Ref_set_same _ (dp + 2) b2 (by omega) (by rw [u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
      · have hrk := hrec.2.2 (k - 1) (by omega) (by omega)
        simp only [show sp + 4 + 4 * (k - 1) = sp + 4 * k by omega,
                   show dp + 3 + 3 * (k - 1) = dp + 3 * k by omega] at hrk
        exact hrk

private theorem decode_quads_props (quads : Int) (hq : 0 ≤ quads) (src dst : List Int) (sp dp : Int)
    (hsp : 0 ≤ sp) (hsp1 : sp + 4 * quads ≤ aU8VecLenTyped src)
    (hdp : 0 ≤ dp) (hdp1 : dp + 3 * quads ≤ aU8VecLenTyped dst)
    (hall : ∀ j, sp ≤ j → j < sp + 4 * quads → 0 ≤ jwt_checked_b64url_char_val_typed (aU8VecRefTyped src j)) :
    let out := jwt_checked_b64url_decode_quads_typed src sp dst dp quads hq
    aU8VecLenTyped out = aU8VecLenTyped dst ∧
    (∀ j, 0 ≤ j → (j < dp ∨ dp + 3 * quads ≤ j) → aU8VecRefTyped out j = aU8VecRefTyped dst j) ∧
    (∀ k, 0 ≤ k → k < quads →
      let v0 := jwt_checked_b64url_char_val_typed (aU8VecRefTyped src (sp + 4 * k))
      let v1 := jwt_checked_b64url_char_val_typed (aU8VecRefTyped src (sp + 4 * k + 1))
      let v2 := jwt_checked_b64url_char_val_typed (aU8VecRefTyped src (sp + 4 * k + 2))
      let v3 := jwt_checked_b64url_char_val_typed (aU8VecRefTyped src (sp + 4 * k + 3))
      aU8VecRefTyped out (dp + 3 * k) = v0 * 4 + v1 / 16 ∧
      aU8VecRefTyped out (dp + 3 * k + 1) = (v1 % 16) * 16 + v2 / 4 ∧
      aU8VecRefTyped out (dp + 3 * k + 2) = (v2 % 4) * 64 + v3) := by
  obtain ⟨m, rfl⟩ := Int.eq_ofNat_of_zero_le hq
  exact decode_quads_nat m src dst sp dp hsp hsp1 hdp hdp1 hall

private theorem b64url_encode_into_spec (src dst : List Int) (pos end_ dst_off : Int)
    (h0 : 0 ≤ pos) (h1 : pos ≤ end_) (h2 : end_ ≤ aU8VecLenTyped src)
    (hmax : end_ - pos ≤ 864691128455135231)
    (hd0 : 0 ≤ dst_off)
    (hd1 : dst_off + jwt_checked_b64url_encoded_len_typed (end_ - pos) ≤ aU8VecLenTyped dst) :
    let elen := jwt_checked_b64url_encoded_len_typed (end_ - pos)
    let out := jwt_checked_b64url_encode_into_typed src pos end_ dst dst_off
    aU8VecLenTyped out = aU8VecLenTyped dst ∧
    ValidB64UrlSpan out dst_off (dst_off + elen) ∧
    (∀ j, 0 ≤ j → (j < dst_off ∨ dst_off + elen ≤ j) → aU8VecRefTyped out j = aU8VecRefTyped dst j) ∧
    (∀ k, 0 ≤ k → k < (end_ - pos) / 3 →
      let b0 := aU8VecRefTyped src (pos + 3 * k)
      let b1 := aU8VecRefTyped src (pos + 3 * k + 1)
      let b2 := aU8VecRefTyped src (pos + 3 * k + 2)
      aU8VecRefTyped out (dst_off + 4 * k) = jwt_checked_b64url_val_char_typed (b0 / 4) ∧
      aU8VecRefTyped out (dst_off + 4 * k + 1) = jwt_checked_b64url_val_char_typed ((b0 % 4) * 16 + b1 / 16) ∧
      aU8VecRefTyped out (dst_off + 4 * k + 2) = jwt_checked_b64url_val_char_typed ((b1 % 16) * 4 + b2 / 64) ∧
      aU8VecRefTyped out (dst_off + 4 * k + 3) = jwt_checked_b64url_val_char_typed (b2 % 64)) ∧
    ((end_ - pos) % 3 = 1 →
      let b0 := aU8VecRefTyped src (pos + 3 * ((end_ - pos) / 3))
      aU8VecRefTyped out (dst_off + 4 * ((end_ - pos) / 3)) = jwt_checked_b64url_val_char_typed (b0 / 4) ∧
      aU8VecRefTyped out (dst_off + 4 * ((end_ - pos) / 3) + 1) = jwt_checked_b64url_val_char_typed ((b0 % 4) * 16)) ∧
    ((end_ - pos) % 3 = 2 →
      let b0 := aU8VecRefTyped src (pos + 3 * ((end_ - pos) / 3))
      let b1 := aU8VecRefTyped src (pos + 3 * ((end_ - pos) / 3) + 1)
      aU8VecRefTyped out (dst_off + 4 * ((end_ - pos) / 3)) = jwt_checked_b64url_val_char_typed (b0 / 4) ∧
      aU8VecRefTyped out (dst_off + 4 * ((end_ - pos) / 3) + 1) = jwt_checked_b64url_val_char_typed ((b0 % 4) * 16 + b1 / 16) ∧
      aU8VecRefTyped out (dst_off + 4 * ((end_ - pos) / 3) + 2) = jwt_checked_b64url_val_char_typed ((b1 % 16) * 4)) := by
  dsimp only
  have hel := b64url_encoded_len_exact (end_ - pos)
  let n := end_ - pos
  let q := n / 3
  let r := n % 3
  let elen := jwt_checked_b64url_encoded_len_typed n
  have hel_eq : elen = if r = 0 then 4 * q else 4 * q + r + 1 := by
    dsimp only [elen, n, q, r]
    by_cases hr0 : (end_ - pos) % 3 = 0
    · simp only [hr0, ↓reduceIte]; exact hel.2.1 (by omega) hmax hr0
    · by_cases hr1 : (end_ - pos) % 3 = 1
      · simp only [hr0, ↓reduceIte]; rw [hel.2.2.1 (by omega) hmax hr1]; omega
      · have hr2 : (end_ - pos) % 3 = 2 := by omega
        simp only [hr0, ↓reduceIte]; rw [hel.2.2.2 (by omega) hmax hr2]; omega
  have hchk : jwt_checked_b64url_encode_check_typed src pos end_ (aU8VecLenTyped dst) dst_off = elen := by
    dsimp only [elen, n]
    unfold jwt_checked_b64url_encode_check_typed
    have hf1 : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
                (decide (end_ > aU8VecLenTyped src))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hdl := u8Len_nonneg dst
    have hf2 : ((((decide (aU8VecLenTyped dst < 0)) || (decide (dst_off < 0))) ||
                 (decide (dst_off > aU8VecLenTyped dst))) ||
                (decide (jwt_checked_b64url_encoded_len_typed (end_ - pos) > aU8VecLenTyped dst - dst_off))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hel_nn : ¬ (jwt_checked_b64url_encoded_len_typed (end_ - pos) < 0) := by
      change ¬ (elen < 0); rw [hel_eq]; split <;> omega
    simp only [hf1, hel_nn, hf2, Bool.false_eq_true, ↓reduceDIte]
  have hout : jwt_checked_b64url_encode_into_typed src pos end_ dst dst_off =
      jwt_checked_b64url_encode_tail_typed src (pos + 3 * q) r
        (jwt_checked_b64url_encode_triples_typed src pos dst dst_off q (by omega)) (dst_off + 4 * q) := by
    dsimp only [q, r, n]
    unfold jwt_checked_b64url_encode_into_typed
    simp only [hchk, show ((decide (elen < 0)) || (decide (end_ < pos))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq (end_ - pos) 3 (by omega), fmod_pos_eq (end_ - pos) 3 (by omega)]
  rw [hout]
  have htp := encode_triples_props q (by omega) src dst pos dst_off h0 (by omega) hd0 (by omega)
  dsimp only at htp
  let d0 := jwt_checked_b64url_encode_triples_typed src pos dst dst_off q (by omega)
  have hd0_len : aU8VecLenTyped d0 = aU8VecLenTyped dst := htp.1
  have hquad_valid : ∀ j, dst_off ≤ j → j < dst_off + 4 * q →
      0 ≤ rfc4648CharVal (aU8VecRefTyped d0 j) := by
    intro j hj0 hj1
    let k := (j - dst_off) / 4
    have hk0 : 0 ≤ k := by omega
    have hk1 : k < q := by omega
    have htk := htp.2.2 k hk0 hk1
    have hb0 := u8Ref_bounds src (pos + 3 * k)
    have hb1 := u8Ref_bounds src (pos + 3 * k + 1)
    have hb2 := u8Ref_bounds src (pos + 3 * k + 2)
    have hrem : j = dst_off + 4 * k ∨ j = dst_off + 4 * k + 1 ∨
                j = dst_off + 4 * k + 2 ∨ j = dst_off + 4 * k + 3 := by omega
    rcases hrem with hj | hj | hj | hj <;> rw [hj]
    · rw [htk.1, ← b64url_char_val_exact, (b64url_val_char_bijection _ (by omega) (by omega)).1]; omega
    · rw [htk.2.1, ← b64url_char_val_exact, (b64url_val_char_bijection _ (by omega) (by omega)).1]; omega
    · rw [htk.2.2.1, ← b64url_char_val_exact, (b64url_val_char_bijection _ (by omega) (by omega)).1]; omega
    · rw [htk.2.2.2, ← b64url_char_val_exact, (b64url_val_char_bijection _ (by omega) (by omega)).1]; omega
  by_cases hr0 : r = 0
  · have htail : jwt_checked_b64url_encode_tail_typed src (pos + 3 * q) r d0 (dst_off + 4 * q) = d0 := by
      unfold jwt_checked_b64url_encode_tail_typed; simp [hr0]
    rw [htail]
    have hel4 : elen = 4 * q := by rw [hel_eq]; simp [hr0]
    refine ⟨htp.1, ⟨hd0, by omega, by rw [hd0_len]; omega, by omega, fun j hj0 hj1 => hquad_valid j hj0 (by omega),
      fun h => by omega, fun h => by omega⟩,
      fun j hj ho => htp.2.1 j hj (by omega), htp.2.2, fun h => by omega, fun h => by omega⟩
  · by_cases hr1 : r = 1
    · have hel2 : elen = 4 * q + 2 := by rw [hel_eq]; simp [hr0]; omega
      have hb0 := u8Ref_bounds src (pos + 3 * q)
      let b0 := aU8VecRefTyped src (pos + 3 * q)
      let c0 := jwt_checked_b64url_val_char_typed (b0 / 4)
      let c1 := jwt_checked_b64url_val_char_typed ((b0 % 4) * 16)
      have hc0 := b64url_val_char_bijection (b0 / 4) (by omega) (by omega)
      have hc1 := b64url_val_char_bijection ((b0 % 4) * 16) (by omega) (by omega)
      have htail : jwt_checked_b64url_encode_tail_typed src (pos + 3 * q) r d0 (dst_off + 4 * q) =
          aU8VecSetTyped (aU8VecSetTyped d0 (dst_off + 4 * q) c0) (dst_off + 4 * q + 1) c1 := by
        unfold jwt_checked_b64url_encode_tail_typed
        simp only [hr1, ↓reduceDIte, get_u8_eq src (pos + 3 * q) (by omega) (by omega),
                   fdiv_pos_eq _ 4 (by omega), fmod_pos_eq _ 4 (by omega)]
        rw [put_u8_eq d0 (dst_off + 4 * q) c0 (by omega) (by rw [hd0_len]; omega) hc0.2.1 hc0.2.2,
            put_u8_eq _ (dst_off + 4 * q + 1) c1 (by omega) (by rw [u8Len_set, hd0_len]; omega) hc1.2.1 hc1.2.2]
      rw [htail]
      have hln2 : aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped d0 (dst_off + 4 * q) c0) (dst_off + 4 * q + 1) c1) =
          aU8VecLenTyped dst := by rw [u8Len_set, u8Len_set, hd0_len]
      have hrc0 : aU8VecRefTyped (aU8VecSetTyped (aU8VecSetTyped d0 (dst_off + 4 * q) c0) (dst_off + 4 * q + 1) c1) (dst_off + 4 * q) = c0 := by
        rw [u8Ref_set_ne _ (dst_off + 4 * q + 1) (dst_off + 4 * q) _ (by omega) (by omega) (by omega),
            u8Ref_set_same d0 (dst_off + 4 * q) c0 (by omega) (by rw [hd0_len]; omega) hc0.2.1 hc0.2.2]
      have hrc1 : aU8VecRefTyped (aU8VecSetTyped (aU8VecSetTyped d0 (dst_off + 4 * q) c0) (dst_off + 4 * q + 1) c1) (dst_off + 4 * q + 1) = c1 := by
        rw [u8Ref_set_same _ (dst_off + 4 * q + 1) c1 (by omega) (by rw [u8Len_set, hd0_len]; omega) hc1.2.1 hc1.2.2]
      refine ⟨hln2, ⟨hd0, by omega, by rw [hln2]; omega, by omega, ?_, ?_, fun h => by omega⟩, ?_, ?_,
              fun _ => ⟨hrc0, hrc1⟩, fun h => by omega⟩
      · intro j hj0 hj1
        by_cases hjc1 : j = dst_off + 4 * q + 1
        · subst hjc1; rw [hrc1, ← b64url_char_val_exact, hc1.1]; omega
        · by_cases hjc0 : j = dst_off + 4 * q
          · subst hjc0; rw [hrc0, ← b64url_char_val_exact, hc0.1]; omega
          · rw [u8Ref_set_ne _ _ j _ (by omega) (by omega) hjc1,
                u8Ref_set_ne _ _ j _ (by omega) (by omega) hjc0]
            exact hquad_valid j hj0 (by omega)
      · intro _
        rw [show dst_off + elen - 1 = dst_off + 4 * q + 1 by omega, hrc1, ← b64url_char_val_exact, hc1.1]; omega
      · intro j hj ho
        rw [u8Ref_set_ne _ _ j _ (by omega) hj (by omega), u8Ref_set_ne _ _ j _ (by omega) hj (by omega)]
        exact htp.2.1 j hj (by omega)
      · intro k hk0 hk1
        rw [u8Ref_set_ne _ _ (dst_off + 4 * k) _ (by omega) (by omega) (by omega),
            u8Ref_set_ne _ _ (dst_off + 4 * k) _ (by omega) (by omega) (by omega),
            u8Ref_set_ne _ _ (dst_off + 4 * k + 1) _ (by omega) (by omega) (by omega),
            u8Ref_set_ne _ _ (dst_off + 4 * k + 1) _ (by omega) (by omega) (by omega),
            u8Ref_set_ne _ _ (dst_off + 4 * k + 2) _ (by omega) (by omega) (by omega),
            u8Ref_set_ne _ _ (dst_off + 4 * k + 2) _ (by omega) (by omega) (by omega),
            u8Ref_set_ne _ _ (dst_off + 4 * k + 3) _ (by omega) (by omega) (by omega),
            u8Ref_set_ne _ _ (dst_off + 4 * k + 3) _ (by omega) (by omega) (by omega)]
        exact htp.2.2 k hk0 hk1
    · have hr2 : r = 2 := by omega
      have hel3 : elen = 4 * q + 3 := by rw [hel_eq]; simp [hr0]; omega
      have hb0 := u8Ref_bounds src (pos + 3 * q)
      have hb1 := u8Ref_bounds src (pos + 3 * q + 1)
      let b0 := aU8VecRefTyped src (pos + 3 * q)
      let b1 := aU8VecRefTyped src (pos + 3 * q + 1)
      let c0 := jwt_checked_b64url_val_char_typed (b0 / 4)
      let c1 := jwt_checked_b64url_val_char_typed ((b0 % 4) * 16 + b1 / 16)
      let c2 := jwt_checked_b64url_val_char_typed ((b1 % 16) * 4)
      have hc0 := b64url_val_char_bijection (b0 / 4) (by omega) (by omega)
      have hc1 := b64url_val_char_bijection ((b0 % 4) * 16 + b1 / 16) (by omega) (by omega)
      have hc2 := b64url_val_char_bijection ((b1 % 16) * 4) (by omega) (by omega)
      have htail : jwt_checked_b64url_encode_tail_typed src (pos + 3 * q) r d0 (dst_off + 4 * q) =
          aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped d0 (dst_off + 4 * q) c0) (dst_off + 4 * q + 1) c1) (dst_off + 4 * q + 2) c2 := by
        unfold jwt_checked_b64url_encode_tail_typed
        simp only [hr2, show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte,
                   get_u8_eq src (pos + 3 * q) (by omega) (by omega),
                   get_u8_eq src (pos + 3 * q + 1) (by omega) (by omega),
                   fdiv_pos_eq _ 4 (by omega), fdiv_pos_eq _ 16 (by omega),
                   fmod_pos_eq _ 4 (by omega), fmod_pos_eq _ 16 (by omega)]
        rw [put_u8_eq d0 (dst_off + 4 * q) c0 (by omega) (by rw [hd0_len]; omega) hc0.2.1 hc0.2.2,
            put_u8_eq _ (dst_off + 4 * q + 1) c1 (by omega) (by rw [u8Len_set, hd0_len]; omega) hc1.2.1 hc1.2.2,
            put_u8_eq _ (dst_off + 4 * q + 2) c2 (by omega) (by rw [u8Len_set, u8Len_set, hd0_len]; omega) hc2.2.1 hc2.2.2]
      rw [htail]
      have hln3 : aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped d0 (dst_off + 4 * q) c0) (dst_off + 4 * q + 1) c1) (dst_off + 4 * q + 2) c2) =
          aU8VecLenTyped dst := by rw [u8Len_set, u8Len_set, u8Len_set, hd0_len]
      have hrc0 : aU8VecRefTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped d0 (dst_off + 4 * q) c0) (dst_off + 4 * q + 1) c1) (dst_off + 4 * q + 2) c2) (dst_off + 4 * q) = c0 := by
        rw [u8Ref_set_ne _ (dst_off + 4 * q + 2) (dst_off + 4 * q) _ (by omega) (by omega) (by omega),
            u8Ref_set_ne _ (dst_off + 4 * q + 1) (dst_off + 4 * q) _ (by omega) (by omega) (by omega),
            u8Ref_set_same d0 (dst_off + 4 * q) c0 (by omega) (by rw [hd0_len]; omega) hc0.2.1 hc0.2.2]
      have hrc1 : aU8VecRefTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped d0 (dst_off + 4 * q) c0) (dst_off + 4 * q + 1) c1) (dst_off + 4 * q + 2) c2) (dst_off + 4 * q + 1) = c1 := by
        rw [u8Ref_set_ne _ (dst_off + 4 * q + 2) (dst_off + 4 * q + 1) _ (by omega) (by omega) (by omega),
            u8Ref_set_same _ (dst_off + 4 * q + 1) c1 (by omega) (by rw [u8Len_set, hd0_len]; omega) hc1.2.1 hc1.2.2]
      have hrc2 : aU8VecRefTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped d0 (dst_off + 4 * q) c0) (dst_off + 4 * q + 1) c1) (dst_off + 4 * q + 2) c2) (dst_off + 4 * q + 2) = c2 := by
        rw [u8Ref_set_same _ (dst_off + 4 * q + 2) c2 (by omega) (by rw [u8Len_set, u8Len_set, hd0_len]; omega) hc2.2.1 hc2.2.2]
      refine ⟨hln3, ⟨hd0, by omega, by rw [hln3]; omega, by omega, ?_, fun h => by omega, ?_⟩, ?_, ?_,
              fun h => by omega, fun _ => ⟨hrc0, hrc1, hrc2⟩⟩
      · intro j hj0 hj1
        by_cases hjc2 : j = dst_off + 4 * q + 2
        · subst hjc2; rw [hrc2, ← b64url_char_val_exact, hc2.1]; omega
        · by_cases hjc1 : j = dst_off + 4 * q + 1
          · subst hjc1; rw [hrc1, ← b64url_char_val_exact, hc1.1]; omega
          · by_cases hjc0 : j = dst_off + 4 * q
            · subst hjc0; rw [hrc0, ← b64url_char_val_exact, hc0.1]; omega
            · rw [u8Ref_set_ne _ _ j _ (by omega) (by omega) hjc2,
                  u8Ref_set_ne _ _ j _ (by omega) (by omega) hjc1,
                  u8Ref_set_ne _ _ j _ (by omega) (by omega) hjc0]
              exact hquad_valid j hj0 (by omega)
      · intro _
        rw [show dst_off + elen - 1 = dst_off + 4 * q + 2 by omega, hrc2, ← b64url_char_val_exact, hc2.1]; omega
      · intro j hj ho
        rw [u8Ref_set_ne _ _ j _ (by omega) hj (by omega),
            u8Ref_set_ne _ _ j _ (by omega) hj (by omega),
            u8Ref_set_ne _ _ j _ (by omega) hj (by omega)]
        exact htp.2.1 j hj (by omega)
      · intro k hk0 hk1
        rw [u8Ref_set_ne _ _ (dst_off + 4 * k) _ (by omega) (by omega) (by omega),
            u8Ref_set_ne _ _ (dst_off + 4 * k) _ (by omega) (by omega) (by omega),
            u8Ref_set_ne _ _ (dst_off + 4 * k) _ (by omega) (by omega) (by omega),
            u8Ref_set_ne _ _ (dst_off + 4 * k + 1) _ (by omega) (by omega) (by omega),
            u8Ref_set_ne _ _ (dst_off + 4 * k + 1) _ (by omega) (by omega) (by omega),
            u8Ref_set_ne _ _ (dst_off + 4 * k + 1) _ (by omega) (by omega) (by omega),
            u8Ref_set_ne _ _ (dst_off + 4 * k + 2) _ (by omega) (by omega) (by omega),
            u8Ref_set_ne _ _ (dst_off + 4 * k + 2) _ (by omega) (by omega) (by omega),
            u8Ref_set_ne _ _ (dst_off + 4 * k + 2) _ (by omega) (by omega) (by omega),
            u8Ref_set_ne _ _ (dst_off + 4 * k + 3) _ (by omega) (by omega) (by omega),
            u8Ref_set_ne _ _ (dst_off + 4 * k + 3) _ (by omega) (by omega) (by omega),
            u8Ref_set_ne _ _ (dst_off + 4 * k + 3) _ (by omega) (by omega) (by omega)]
        exact htp.2.2 k hk0 hk1

/-- Universal Base64URL Encode -> Validate -> Decode Byte-for-Byte Inverse Theorem:
    for ANY `src[pos..end_)` and sufficiently sized `enc_dst` / `dec_dst`:
    (1) `b64url-validate-span` accepts the encoded bytes and returns exact `end_ - pos`, AND
    (2) `b64url-decode-into` recovers every single byte `src[pos + j]` identically (`0 ≤ j < end_ - pos`)! -/
theorem b64url_encode_decode_inverse (src enc_dst dec_dst : List Int) (pos end_ eo doff : Int)
    (h0 : 0 ≤ pos) (h1 : pos ≤ end_) (h2 : end_ ≤ aU8VecLenTyped src)
    (hmax : end_ - pos ≤ 864691128455135231)
    (he0 : 0 ≤ eo) (he1 : eo + jwt_checked_b64url_encoded_len_typed (end_ - pos) ≤ aU8VecLenTyped enc_dst)
    (hd0 : 0 ≤ doff) (hd1 : doff + (end_ - pos) ≤ aU8VecLenTyped dec_dst) :
    let elen := jwt_checked_b64url_encoded_len_typed (end_ - pos)
    let enc := jwt_checked_b64url_encode_into_typed src pos end_ enc_dst eo
    let dec := jwt_checked_b64url_decode_into_typed enc eo (eo + elen) dec_dst doff
    jwt_checked_b64url_validate_span_typed enc eo (eo + elen) = end_ - pos ∧
    ∀ j, 0 ≤ j → j < end_ - pos → aU8VecRefTyped dec (doff + j) = aU8VecRefTyped src (pos + j) := by
  dsimp only
  have hesp := b64url_encode_into_spec src enc_dst pos end_ eo h0 h1 h2 hmax he0 he1
  dsimp only at hesp
  let n := end_ - pos
  let q := n / 3
  let r := n % 3
  let elen := jwt_checked_b64url_encoded_len_typed n
  let enc := jwt_checked_b64url_encode_into_typed src pos end_ enc_dst eo
  have he1' : eo + elen ≤ aU8VecLenTyped enc_dst := he1
  have hd1' : doff + n ≤ aU8VecLenTyped dec_dst := hd1
  have hn_def : n = end_ - pos := rfl
  have hq_def : q = n / 3 := rfl
  have hr_def : r = n % 3 := rfl
  have henc_len : aU8VecLenTyped enc = aU8VecLenTyped enc_dst := hesp.1
  have hel := b64url_encoded_len_exact n
  have hdl := b64url_decoded_len_exact elen
  have hel_eq : elen = if r = 0 then 4 * q else 4 * q + r + 1 := by
    dsimp only [elen, n, q, r]
    by_cases hr0 : (end_ - pos) % 3 = 0
    · simp only [hr0, ↓reduceIte]; exact hel.2.1 (by omega) hmax hr0
    · by_cases hr1 : (end_ - pos) % 3 = 1
      · simp only [hr0, ↓reduceIte]; rw [hel.2.2.1 (by omega) hmax hr1]; omega
      · have hr2 : (end_ - pos) % 3 = 2 := by omega
        simp only [hr0, ↓reduceIte]; rw [hel.2.2.2 (by omega) hmax hr2]; omega
  have hdl_eq : jwt_checked_b64url_decoded_len_typed elen = n := by
    by_cases hr0 : r = 0
    · have : elen = 4 * q := by rw [hel_eq]; simp [hr0]
      rw [hdl.2.2.1 (by omega) (by omega)]; omega
    · by_cases hr1 : r = 1
      · have : elen = 4 * q + 2 := by rw [hel_eq]; simp [hr0]; omega
        rw [hdl.2.2.2.1 (by omega) (by omega)]; omega
      · have hr2 : r = 2 := by omega
        have : elen = 4 * q + 3 := by rw [hel_eq]; simp [hr0]; omega
        rw [hdl.2.2.2.2 (by omega) (by omega)]; omega
  have hval_ok : jwt_checked_b64url_validate_span_typed enc eo (eo + elen) = n := by
    rcases hesp.2.1 with ⟨hv0, hv1, hv2, hvr1, hvhall, hvt2, hvt3⟩
    have hv1' : eo ≤ eo + elen := hv1
    have hvr1' : elen % 4 ≠ 1 := by
      have : eo + elen - eo = elen := by omega
      rw [← this]; exact hvr1
    have hf : ((((decide (eo < 0)) || (decide (eo + elen < 0))) || (decide (eo > eo + elen))) ||
               (decide (eo + elen > aU8VecLenTyped enc))) = false := by
      rw [henc_len]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hsc0 := (b64url_scan_chars_iff elen (by omega) enc eo (eo + elen) hv0 hv1' (by rw [henc_len]; omega) (by omega)).1.2 hvhall
    unfold jwt_checked_b64url_validate_span_typed
    simp only [hf, Bool.false_eq_true, ↓reduceDIte, show eo + elen - eo = elen by omega,
               fmod_pos_eq elen 4 (by omega), hvr1', hsc0,
               show ¬ ((0 : Int) < 0) by omega]
    by_cases he2 : elen % 4 = 2
    · have hvt2' : rfc4648CharVal (aU8VecRefTyped enc (eo + elen - 1)) % 16 = 0 :=
        hvt2 (by change (eo + elen - eo) % 4 = 2; omega)
      simp only [he2, ↓reduceDIte, get_u8_eq enc (eo + elen - 1) (by omega) (by rw [henc_len]; omega),
                 b64url_char_val_exact, fmod_pos_eq _ 16 (by omega), hvt2',
                 decide_true, Bool.not_true, Bool.false_eq_true, hdl_eq]
    · by_cases he3 : elen % 4 = 3
      · have hvt3' : rfc4648CharVal (aU8VecRefTyped enc (eo + elen - 1)) % 4 = 0 :=
          hvt3 (by change (eo + elen - eo) % 4 = 3; omega)
        simp only [he2, he3, show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte,
                   get_u8_eq enc (eo + elen - 1) (by omega) (by rw [henc_len]; omega),
                   b64url_char_val_exact, fmod_pos_eq _ 4 (by omega), hvt3',
                   decide_true, Bool.not_true, Bool.false_eq_true, hdl_eq]
      · simp only [he2, he3, ↓reduceDIte, hdl_eq]
  refine ⟨hval_ok, ?_⟩
  have hdec_chk : jwt_checked_b64url_decode_check_typed enc eo (eo + elen) (aU8VecLenTyped dec_dst) doff = n := by
    unfold jwt_checked_b64url_decode_check_typed
    have hdl0 := u8Len_nonneg dec_dst
    simp only [hval_ok, show ¬ (n < 0) by omega, ↓reduceDIte,
               show ((((decide (aU8VecLenTyped dec_dst < 0)) || (decide (doff < 0))) ||
                      (decide (doff > aU8VecLenTyped dec_dst))) ||
                     (decide (n > aU8VecLenTyped dec_dst - doff))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true]
  have hq_eq : elen / 4 = q := by by_cases hr0 : r = 0 <;> simp [hr0] at hel_eq <;> omega
  have hr_eq : elen % 4 = if r = 0 then 0 else r + 1 := by
    by_cases hr0 : r = 0 <;> simp [hr0] at hel_eq ⊢ <;> omega
  have hdec_eq : jwt_checked_b64url_decode_into_typed enc eo (eo + elen) dec_dst doff =
      jwt_checked_b64url_decode_tail_typed enc (eo + 4 * q) (elen % 4)
        (jwt_checked_b64url_decode_quads_typed enc eo dec_dst doff q (by omega)) (doff + 3 * q) := by
    unfold jwt_checked_b64url_decode_into_typed
    simp only [hdec_chk, show ((decide (n < 0)) || (decide (eo + elen < eo))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, ↓reduceDIte, show eo + elen - eo = elen by omega,
               fdiv_pos_eq elen 4 (by omega), fmod_pos_eq elen 4 (by omega), hq_eq]
  rw [hdec_eq]
  have hel_ge4q : 4 * q ≤ elen := by by_cases hr0 : r = 0 <;> simp [hr0] at hel_eq <;> omega
  have hqp := decode_quads_props q (by omega) enc dec_dst eo doff he0 (by rw [henc_len]; omega) hd0 (by omega)
    (fun j hj0 hj1 => by
      rw [b64url_char_val_exact]
      exact hesp.2.1.2.2.2.2.1 j hj0 (by change j < eo + elen; omega))
  dsimp only at hqp
  let dq := jwt_checked_b64url_decode_quads_typed enc eo dec_dst doff q (by omega)
  have hq_bytes : ∀ j, 0 ≤ j → j < 3 * q → aU8VecRefTyped dq (doff + j) = aU8VecRefTyped src (pos + j) := by
    intro j hj0 hj1
    let k := j / 3
    have hk0 : 0 ≤ k := by omega
    have hk1 : k < q := by omega
    have hdk := hqp.2.2 k hk0 hk1
    have hek := hesp.2.2.2.1 k hk0 hk1
    have hb0 := u8Ref_bounds src (pos + 3 * k)
    have hb1 := u8Ref_bounds src (pos + 3 * k + 1)
    have hb2 := u8Ref_bounds src (pos + 3 * k + 2)
    have hv0 := (b64url_val_char_bijection (aU8VecRefTyped src (pos + 3 * k) / 4) (by omega) (by omega)).1
    have hv1 := (b64url_val_char_bijection ((aU8VecRefTyped src (pos + 3 * k) % 4) * 16 + aU8VecRefTyped src (pos + 3 * k + 1) / 16) (by omega) (by omega)).1
    have hv2 := (b64url_val_char_bijection ((aU8VecRefTyped src (pos + 3 * k + 1) % 16) * 4 + aU8VecRefTyped src (pos + 3 * k + 2) / 64) (by omega) (by omega)).1
    have hv3 := (b64url_val_char_bijection (aU8VecRefTyped src (pos + 3 * k + 2) % 64) (by omega) (by omega)).1
    have hcase : j = 3 * k ∨ j = 3 * k + 1 ∨ j = 3 * k + 2 := by omega
    rcases hcase with hj | hj | hj <;> rw [hj]
    · rw [hdk.1, hek.1, hek.2.1, hv0, hv1]; omega
    · rw [show doff + (3 * k + 1) = doff + 3 * k + 1 by omega, hdk.2.1, hek.2.1, hek.2.2.1, hv1, hv2,
          show pos + (3 * k + 1) = pos + 3 * k + 1 by omega]; omega
    · rw [show doff + (3 * k + 2) = doff + 3 * k + 2 by omega, hdk.2.2, hek.2.2.1, hek.2.2.2, hv2, hv3,
          show pos + (3 * k + 2) = pos + 3 * k + 2 by omega]; omega
  intro j hj0 hj1
  by_cases hr0 : r = 0
  · have her : elen % 4 = 0 := by rw [hr_eq]; simp [hr0]
    unfold jwt_checked_b64url_decode_tail_typed
    simp only [her, show ¬ ((0 : Int) = 2) by omega, show ¬ ((0 : Int) = 3) by omega, ↓reduceDIte]
    exact hq_bytes j hj0 (by omega)
  · by_cases hr1 : r = 1
    · have her : elen % 4 = 2 := by rw [hr_eq]; simp [hr0]; omega
      have hel2 : elen = 4 * q + 2 := by rw [hel_eq]; simp [hr0]; omega
      have htb := hesp.2.2.2.2.1 hr1
      have htb0 : aU8VecRefTyped enc (eo + 4 * q) = jwt_checked_b64url_val_char_typed (aU8VecRefTyped src (pos + 3 * q) / 4) := htb.1
      have htb1 : aU8VecRefTyped enc (eo + 4 * q + 1) = jwt_checked_b64url_val_char_typed ((aU8VecRefTyped src (pos + 3 * q) % 4) * 16) := htb.2
      have hb0 := u8Ref_bounds src (pos + 3 * q)
      have hv0 := (b64url_val_char_bijection (aU8VecRefTyped src (pos + 3 * q) / 4) (by omega) (by omega)).1
      have hv1 := (b64url_val_char_bijection ((aU8VecRefTyped src (pos + 3 * q) % 4) * 16) (by omega) (by omega)).1
      unfold jwt_checked_b64url_decode_tail_typed
      simp only [her, ↓reduceDIte, get_u8_eq enc (eo + 4 * q) (by omega) (by rw [henc_len]; omega),
                 get_u8_eq enc (eo + 4 * q + 1) (by omega) (by rw [henc_len]; omega),
                 htb0, htb1, hv0, hv1, fdiv_pos_eq _ 16 (by omega)]
      rw [put_u8_eq dq (doff + 3 * q) _ (by omega) (by rw [hqp.1]; omega) (by omega) (by omega)]
      by_cases hjl : j = 3 * q
      · subst hjl
        rw [u8Ref_set_same dq (doff + 3 * q) _ (by omega) (by rw [hqp.1]; omega) (by omega) (by omega)]; omega
      · rw [u8Ref_set_ne dq (doff + 3 * q) (doff + j) _ (by omega) (by omega) (by omega)]
        exact hq_bytes j hj0 (by omega)
    · have hr2 : r = 2 := by omega
      have her : elen % 4 = 3 := by rw [hr_eq]; simp [hr0]; omega
      have hel3 : elen = 4 * q + 3 := by rw [hel_eq]; simp [hr0]; omega
      have htb := hesp.2.2.2.2.2 hr2
      have htb0 : aU8VecRefTyped enc (eo + 4 * q) = jwt_checked_b64url_val_char_typed (aU8VecRefTyped src (pos + 3 * q) / 4) := htb.1
      have htb1 : aU8VecRefTyped enc (eo + 4 * q + 1) = jwt_checked_b64url_val_char_typed ((aU8VecRefTyped src (pos + 3 * q) % 4) * 16 + aU8VecRefTyped src (pos + 3 * q + 1) / 16) := htb.2.1
      have htb2 : aU8VecRefTyped enc (eo + 4 * q + 2) = jwt_checked_b64url_val_char_typed ((aU8VecRefTyped src (pos + 3 * q + 1) % 16) * 4) := htb.2.2
      have hb0 := u8Ref_bounds src (pos + 3 * q)
      have hb1 := u8Ref_bounds src (pos + 3 * q + 1)
      have hv0 := (b64url_val_char_bijection (aU8VecRefTyped src (pos + 3 * q) / 4) (by omega) (by omega)).1
      have hv1 := (b64url_val_char_bijection ((aU8VecRefTyped src (pos + 3 * q) % 4) * 16 + aU8VecRefTyped src (pos + 3 * q + 1) / 16) (by omega) (by omega)).1
      have hv2 := (b64url_val_char_bijection ((aU8VecRefTyped src (pos + 3 * q + 1) % 16) * 4) (by omega) (by omega)).1
      unfold jwt_checked_b64url_decode_tail_typed
      simp only [her, show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte,
                 get_u8_eq enc (eo + 4 * q) (by omega) (by rw [henc_len]; omega),
                 get_u8_eq enc (eo + 4 * q + 1) (by omega) (by rw [henc_len]; omega),
                 get_u8_eq enc (eo + 4 * q + 2) (by omega) (by rw [henc_len]; omega),
                 htb0, htb1, htb2, hv0, hv1, hv2,
                 fdiv_pos_eq _ 16 (by omega), fdiv_pos_eq _ 4 (by omega), fmod_pos_eq _ 16 (by omega)]
      rw [put_u8_eq dq (doff + 3 * q) _ (by omega) (by rw [hqp.1]; omega) (by omega) (by omega),
          put_u8_eq _ (doff + 3 * q + 1) _ (by omega) (by rw [u8Len_set, hqp.1]; omega) (by omega) (by omega)]
      by_cases hjl2 : j = 3 * q + 1
      · subst hjl2
        rw [show doff + (3 * q + 1) = doff + 3 * q + 1 by omega,
            u8Ref_set_same _ (doff + 3 * q + 1) _ (by omega) (by rw [u8Len_set, hqp.1]; omega) (by omega) (by omega),
            show pos + (3 * q + 1) = pos + 3 * q + 1 by omega]; omega
      · by_cases hjl1 : j = 3 * q
        · subst hjl1
          rw [u8Ref_set_ne _ (doff + 3 * q + 1) (doff + 3 * q) _ (by omega) (by omega) (by omega),
              u8Ref_set_same dq (doff + 3 * q) _ (by omega) (by rw [hqp.1]; omega) (by omega) (by omega)]; omega
        · rw [u8Ref_set_ne _ (doff + 3 * q + 1) (doff + j) _ (by omega) (by omega) (by omega),
              u8Ref_set_ne _ (doff + 3 * q) (doff + j) _ (by omega) (by omega) (by omega)]
          exact hq_bytes j hj0 (by omega)

/-! ## Section 4: Algorithm Allowlist, Universal `alg:none` Impossibility & RFC 8259 JSON / UTF-8 Proofs -/

/-- Exact RFC 7518/8037 algorithm mask table (`1..13` -> `2^(alg-1)`, others `0`). -/
theorem jwt_alg_mask_exact :
    jwt_checked_jwt_alg_mask_typed 1 = 1 ∧
    jwt_checked_jwt_alg_mask_typed 2 = 2 ∧
    jwt_checked_jwt_alg_mask_typed 3 = 4 ∧
    jwt_checked_jwt_alg_mask_typed 4 = 8 ∧
    jwt_checked_jwt_alg_mask_typed 5 = 16 ∧
    jwt_checked_jwt_alg_mask_typed 6 = 32 ∧
    jwt_checked_jwt_alg_mask_typed 7 = 64 ∧
    jwt_checked_jwt_alg_mask_typed 8 = 128 ∧
    jwt_checked_jwt_alg_mask_typed 9 = 256 ∧
    jwt_checked_jwt_alg_mask_typed 10 = 512 ∧
    jwt_checked_jwt_alg_mask_typed 11 = 1024 ∧
    jwt_checked_jwt_alg_mask_typed 12 = 2048 ∧
    jwt_checked_jwt_alg_mask_typed 13 = 4096 ∧
    jwt_checked_jwt_alg_mask_typed 0 = 0 ∧
    jwt_checked_jwt_alg_mask_typed 14 = 0 ∧
    jwt_checked_jwt_alg_mask_typed 15 = 0 := by decide

/-- `jwt-alg-allowed?` NEVER permits `alg ∉ 1..13` (including `0`, `14` unknown, `15` none) for ANY `mask : Int`. -/
theorem jwt_alg_allowed_out_of_range_false (mask alg : Int) (hout : alg < 1 ∨ alg > 13) :
    jwt_checked_jwt_alg_allowed_p_typed mask alg = false := by
  unfold jwt_checked_jwt_alg_allowed_p_typed
  simp only [show alg ≠ 1 by omega, show alg ≠ 2 by omega, show alg ≠ 3 by omega,
             show alg ≠ 4 by omega, show alg ≠ 5 by omega, show alg ≠ 6 by omega,
             show alg ≠ 7 by omega, show alg ≠ 8 by omega, show alg ≠ 9 by omega,
             show alg ≠ 10 by omega, show alg ≠ 11 by omega, show alg ≠ 12 by omega,
             show alg ≠ 13 by omega, ↓reduceDIte]

/-- `jwt-alg-allowed?` permits `alg ∈ 1..13` iff bit `(alg - 1)` of `mask` is set. -/
theorem jwt_alg_allowed_bit_exact (mask : Int) :
    (jwt_checked_jwt_alg_allowed_p_typed mask 1 = true ↔ mask % 2 = 1) ∧
    (jwt_checked_jwt_alg_allowed_p_typed mask 4 = true ↔ (mask / 8) % 2 = 1) ∧
    (jwt_checked_jwt_alg_allowed_p_typed mask 7 = true ↔ (mask / 64) % 2 = 1) ∧
    (jwt_checked_jwt_alg_allowed_p_typed mask 13 = true ↔ (mask / 4096) % 2 = 1) := by
  unfold jwt_checked_jwt_alg_allowed_p_typed
  simp only [show ¬ ((4 : Int) = 1) by omega, show ¬ ((4 : Int) = 2) by omega, show ¬ ((4 : Int) = 3) by omega,
             show ¬ ((7 : Int) = 1) by omega, show ¬ ((7 : Int) = 2) by omega, show ¬ ((7 : Int) = 3) by omega,
             show ¬ ((7 : Int) = 4) by omega, show ¬ ((7 : Int) = 5) by omega, show ¬ ((7 : Int) = 6) by omega,
             show ¬ ((13 : Int) = 1) by omega, show ¬ ((13 : Int) = 2) by omega, show ¬ ((13 : Int) = 3) by omega,
             show ¬ ((13 : Int) = 4) by omega, show ¬ ((13 : Int) = 5) by omega, show ¬ ((13 : Int) = 6) by omega,
             show ¬ ((13 : Int) = 7) by omega, show ¬ ((13 : Int) = 8) by omega, show ¬ ((13 : Int) = 9) by omega,
             show ¬ ((13 : Int) = 10) by omega, show ¬ ((13 : Int) = 11) by omega, show ¬ ((13 : Int) = 12) by omega,
             ↓reduceDIte, fdiv_pos_eq mask 8 (by omega), fdiv_pos_eq mask 64 (by omega),
             fdiv_pos_eq mask 4096 (by omega), fmod_pos_eq _ 2 (by omega), decide_eq_true_eq]
  exact ⟨trivial, trivial, trivial, trivial⟩

/-- Universal `alg:none` Impossibility at `json-finish-alg`:
    for EVERY `mask : Int` (even `-1` / all bits set!), `alg-st = 15` ALWAYS returns `-13`. -/
theorem jwt_finish_alg_none_impossible (mask : Int) :
    jwt_checked_json_finish_alg_typed true 15 mask = -13 := by
  unfold jwt_checked_json_finish_alg_typed; simp

private theorem json_finish_alg_eq_neg13_indep (check_alg : Bool) (ast m1 m2 : Int)
    (h : jwt_checked_json_finish_alg_typed check_alg ast m1 = -13) :
    jwt_checked_json_finish_alg_typed check_alg ast m2 = -13 := by
  unfold jwt_checked_json_finish_alg_typed at h ⊢
  repeat (first | split at h | omega)
  · simp_all
  · simp_all [Bool.and_eq_true, decide_eq_true_eq]; omega

private theorem json_val_loop_none_indep_nat (k : Nat) :
    ∀ (buf : List Int) (p e st dep sb md : Int) (ca rc : Bool) (ast : Int) (wa : Bool) (m1 m2 : Int),
      jwt_checked_json_val_loop_typed buf p e st dep sb md ca rc m1 ast wa (↑k) (by omega) = -13 →
      jwt_checked_json_val_loop_typed buf p e st dep sb md ca rc m2 ast wa (↑k) (by omega) = -13 := by
  induction k with
  | zero =>
    intro buf p e st dep sb md ca rc ast wa m1 m2 h
    unfold jwt_checked_json_val_loop_typed at h ⊢
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte] at h; omega
  | succ m ih =>
    intro buf p e st dep sb md ca rc ast wa m1 m2 h
    conv at h => lhs; unfold jwt_checked_json_val_loop_typed
    conv => lhs; unfold jwt_checked_json_val_loop_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega] at h ⊢
    split at h <;> rename_i hs1
    · simp only [hs1, ↓reduceDIte]
      exact json_finish_alg_eq_neg13_indep ca ast m1 m2 h
    · simp only [hs1, ↓reduceDIte]
      split at h <;> rename_i hs2
      · omega
      · simp only [hs2, ↓reduceDIte]
        exact ih buf _ e _ _ _ md ca rc _ _ m1 m2 h

private theorem json_val_loop_fuel_congr {buf : List Int} {p e st dep sb md : Int} {ca rc : Bool}
    {mask ast : Int} {wa : Bool} {f1 f2 : Int} {h1 : f1 ≥ 0} {h2 : f2 ≥ 0} (heq : f1 = f2) :
    jwt_checked_json_val_loop_typed buf p e st dep sb md ca rc mask ast wa f1 h1 =
    jwt_checked_json_val_loop_typed buf p e st dep sb md ca rc mask ast wa f2 h2 := by
  subst heq; rfl

/-- Mask-independence of `-13` (`alg:none`): if ANY JSON header returns `-13` under `m1`,
    it ALWAYS returns `-13` under EVERY `m2 : Int` (including `-1`, `65535`, ANY allowlist)! -/
theorem jwt_validate_json_object_none_mask_indep (buf : List Int) (pos end_ md : Int) (ca rc : Bool) (m1 m2 : Int)
    (h : jwt_checked_jwt_validate_json_object_typed buf pos end_ md ca rc m1 = -13) :
    jwt_checked_jwt_validate_json_object_typed buf pos end_ md ca rc m2 = -13 := by
  unfold jwt_checked_jwt_validate_json_object_typed at h ⊢
  dsimp only at h ⊢
  split at h <;> rename_i h1
  · omega
  · simp only [h1, Bool.false_eq_true, ↓reduceDIte]
    have h1' := h1
    simp only [Bool.not_eq_true, Bool.or_eq_false_iff, decide_eq_false_iff_not] at h1'
    by_cases hp0 : jwt_checked_skip_ws_typed buf pos end_ (end_ - pos) (by omega) ≥ end_
    · simp only [hp0, ↓reduceDIte] at h; omega
    · simp only [hp0, ↓reduceDIte] at h ⊢
      split at h <;> rename_i h2
      · omega
      · simp only [h2, Bool.false_eq_true, ↓reduceDIte]
        have hf : 0 ≤ end_ - jwt_checked_skip_ws_typed buf pos end_ (end_ - pos) (by omega) + 2 := by omega
        obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le hf
        have h' : jwt_checked_json_val_loop_typed buf (jwt_checked_skip_ws_typed buf pos end_ (end_ - pos) (by omega) + 1)
            end_ 0 1 0 md ca rc m1 0 false (↑k) (by omega) = -13 := by
          rw [← json_val_loop_fuel_congr hk]; exact h
        have hres := json_val_loop_none_indep_nat k buf _ end_ 0 1 0 md ca rc 0 false m1 m2 h'
        rw [json_val_loop_fuel_congr hk]; exact hres

/-- Helper: ASCII string to byte `List Int` (kernel-reducible, no `{`/`}` inside Lean string literals). -/
def bytesOf (s : String) : List Int :=
  s.toList.map (fun c => Int.ofNat c.val.toNat)

/-- Helper: JSON object `{ inner }` as `List Int` without brace chars in string literals. -/
def jobj (inner : List Int) : List Int := 123 :: inner ++ [125]

/-- Helper: JSON quoted string `"s"` as `List Int`. -/
def jstr (s : String) : List Int := 34 :: bytesOf s ++ [34]

/-- Helper: JSON object member `"k":v`. -/
def jkv (k : String) (v : List Int) : List Int := jstr k ++ [58] ++ v

/-- Helper: JSON object with single `"alg":"<v>"` member. -/
def jalg (v : String) : List Int := jobj (jkv "alg" (jstr v))

/-- Universal case-insensitive `"none"` classification theorem:
    for ANY 4 bytes `c0, c1, c2, c3` in `{n/N, o/O, n/N, e/E}`, `json-str-tag 4 acc = 15`! -/
theorem json_str_tag_none_all_cases (c0 c1 c2 c3 : Int)
    (h0 : c0 = 110 ∨ c0 = 78) (h1 : c1 = 111 ∨ c1 = 79)
    (h2 : c2 = 110 ∨ c2 = 78) (h3 : c3 = 101 ∨ c3 = 69) :
    jwt_checked_json_str_tag_typed 4 (((c0 * 256 + c1) * 256 + c2) * 256 + c3) = 15 := by
  rcases h0 with rfl | rfl <;> rcases h1 with rfl | rfl <;>
    rcases h2 with rfl | rfl <;> rcases h3 with rfl | rfl <;> decide

/-- Structural-`Nat` kernel evaluators for the 10 `termination_by ...toNat` loop drivers.
    Every non-recursive step/validator/encoder function is evaluated directly from `JwtCheckedExtracted`. -/
private def eval_zero_u8_span (out : List Int) (wp : Int) : Nat → List Int
  | 0 => out
  | k + 1 =>
    if ((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped out))) = true then
      eval_zero_u8_span (jwt_checked_put_u8_typed out wp 0) (wp + 1) k
    else out

private theorem eval_zero_u8_span_eq (out : List Int) (wp rem : Int) (h : rem ≥ 0) :
    jwt_checked_zero_u8_span_typed out wp rem h = eval_zero_u8_span out wp rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simp only [Int.toNat_natCast]
  induction k generalizing out wp with
  | zero => unfold jwt_checked_zero_u8_span_typed eval_zero_u8_span; simp
  | succ m ih =>
    conv => lhs; unfold jwt_checked_zero_u8_span_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    unfold eval_zero_u8_span
    by_cases hc : ((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped out))) = true
    · simp only [hc, ↓reduceDIte, ↓reduceIte]; exact ih _ _ (by omega)
    · simp only [hc, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]

private def eval_b64url_scan_chars (buf : List Int) (i end_ : Int) : Nat → Int
  | 0 => if i ≥ end_ then 0 else -2
  | k + 1 =>
    if i ≥ end_ then 0
    else if jwt_checked_b64url_char_val_typed (jwt_checked_get_u8_typed buf i) < 0 then -2
    else eval_b64url_scan_chars buf (i + 1) end_ k

private theorem eval_b64url_scan_chars_eq (buf : List Int) (i end_ rem : Int) (h : rem ≥ 0) :
    jwt_checked_b64url_scan_chars_typed buf i end_ rem h = eval_b64url_scan_chars buf i end_ rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simp only [Int.toNat_natCast]
  induction k generalizing i with
  | zero =>
    unfold jwt_checked_b64url_scan_chars_typed eval_b64url_scan_chars
    by_cases h1 : i ≥ end_ <;> simp [h1]
  | succ m ih =>
    conv => lhs; unfold jwt_checked_b64url_scan_chars_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    unfold eval_b64url_scan_chars
    by_cases h1 : i ≥ end_
    · simp [h1]
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
      by_cases h2 : jwt_checked_b64url_char_val_typed (jwt_checked_get_u8_typed buf i) < 0
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
      · simp only [h2, ↓reduceDIte, ↓reduceIte]; exact ih (i + 1) (by omega)

private def eval_b64url_decode_quads (src : List Int) (sp : Int) (dst : List Int) (dp : Int) : Nat → List Int
  | 0 => dst
  | k + 1 =>
    let v0 := jwt_checked_b64url_char_val_typed (jwt_checked_get_u8_typed src sp)
    let v1 := jwt_checked_b64url_char_val_typed (jwt_checked_get_u8_typed src (sp + 1))
    let v2 := jwt_checked_b64url_char_val_typed (jwt_checked_get_u8_typed src (sp + 2))
    let v3 := jwt_checked_b64url_char_val_typed (jwt_checked_get_u8_typed src (sp + 3))
    let b0 := v0 * 4 + v1.fdiv 16
    let b1 := v1.fmod 16 * 16 + v2.fdiv 4
    let b2 := v2.fmod 4 * 64 + v3
    let d0 := jwt_checked_put_u8_typed dst dp b0
    let d1 := jwt_checked_put_u8_typed d0 (dp + 1) b1
    let d2 := jwt_checked_put_u8_typed d1 (dp + 2) b2
    eval_b64url_decode_quads src (sp + 4) d2 (dp + 3) k

private theorem eval_b64url_decode_quads_eq (src : List Int) (sp : Int) (dst : List Int) (dp q : Int) (h : q ≥ 0) :
    jwt_checked_b64url_decode_quads_typed src sp dst dp q h = eval_b64url_decode_quads src sp dst dp q.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simp only [Int.toNat_natCast]
  induction k generalizing sp dst dp with
  | zero => unfold jwt_checked_b64url_decode_quads_typed eval_b64url_decode_quads; simp
  | succ m ih =>
    conv => lhs; unfold jwt_checked_b64url_decode_quads_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    unfold eval_b64url_decode_quads
    exact ih _ _ _ (by omega)

private def eval_b64url_encode_triples (src : List Int) (sp : Int) (dst : List Int) (dp : Int) : Nat → List Int
  | 0 => dst
  | k + 1 =>
    let b0 := jwt_checked_get_u8_typed src sp
    let b1 := jwt_checked_get_u8_typed src (sp + 1)
    let b2 := jwt_checked_get_u8_typed src (sp + 2)
    let c0 := jwt_checked_b64url_val_char_typed (b0.fdiv 4)
    let c1 := jwt_checked_b64url_val_char_typed (b0.fmod 4 * 16 + b1.fdiv 16)
    let c2 := jwt_checked_b64url_val_char_typed (b1.fmod 16 * 4 + b2.fdiv 64)
    let c3 := jwt_checked_b64url_val_char_typed (b2.fmod 64)
    let d0 := jwt_checked_put_u8_typed dst dp c0
    let d1 := jwt_checked_put_u8_typed d0 (dp + 1) c1
    let d2 := jwt_checked_put_u8_typed d1 (dp + 2) c2
    let d3 := jwt_checked_put_u8_typed d2 (dp + 3) c3
    eval_b64url_encode_triples src (sp + 3) d3 (dp + 4) k

private theorem eval_b64url_encode_triples_eq (src : List Int) (sp : Int) (dst : List Int) (dp t : Int) (h : t ≥ 0) :
    jwt_checked_b64url_encode_triples_typed src sp dst dp t h = eval_b64url_encode_triples src sp dst dp t.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simp only [Int.toNat_natCast]
  induction k generalizing sp dst dp with
  | zero => unfold jwt_checked_b64url_encode_triples_typed eval_b64url_encode_triples; simp
  | succ m ih =>
    conv => lhs; unfold jwt_checked_b64url_encode_triples_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    unfold eval_b64url_encode_triples
    exact ih _ _ _ (by omega)

private def eval_utf8_loop (buf : List Int) (i end_ : Int) : Nat → Bool
  | 0 => if i ≥ end_ then decide (i = end_) else false
  | k + 1 =>
    if i ≥ end_ then decide (i = end_)
    else
      let st := jwt_checked_utf8_step_typed buf i end_
      if ((decide (st > 0)) && (decide (st ≤ end_ - i))) = true then
        eval_utf8_loop buf (i + st) end_ k
      else false

private theorem eval_utf8_loop_eq (buf : List Int) (i end_ rem : Int) (h : rem ≥ 0) :
    jwt_checked_utf8_loop_typed buf i end_ rem h = eval_utf8_loop buf i end_ rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simp only [Int.toNat_natCast]
  induction k generalizing i with
  | zero =>
    unfold jwt_checked_utf8_loop_typed eval_utf8_loop
    by_cases h1 : i ≥ end_ <;> simp [h1]
  | succ m ih =>
    conv => lhs; unfold jwt_checked_utf8_loop_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    unfold eval_utf8_loop
    by_cases h1 : i ≥ end_
    · simp [h1]
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
      by_cases hc : ((decide (jwt_checked_utf8_step_typed buf i end_ > 0)) &&
                     (decide (jwt_checked_utf8_step_typed buf i end_ ≤ end_ - i))) = true
      · simp only [hc, ↓reduceDIte, ↓reduceIte]; exact ih _ (by omega)
      · simp only [hc, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]

private def eval_skip_ws (buf : List Int) (p end_ : Int) : Nat → Int
  | 0 => p
  | k + 1 =>
    if p ≥ end_ then p
    else if jwt_checked_json_ws_p_typed (jwt_checked_get_u8_typed buf p) = true then
      eval_skip_ws buf (p + 1) end_ k
    else p

private theorem eval_skip_ws_eq (buf : List Int) (p end_ rem : Int) (h : rem ≥ 0) :
    jwt_checked_skip_ws_typed buf p end_ rem h = eval_skip_ws buf p end_ rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simp only [Int.toNat_natCast]
  induction k generalizing p with
  | zero => unfold jwt_checked_skip_ws_typed eval_skip_ws; simp
  | succ m ih =>
    conv => lhs; unfold jwt_checked_skip_ws_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    unfold eval_skip_ws
    by_cases h1 : p ≥ end_
    · simp [h1]
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
      by_cases hc : jwt_checked_json_ws_p_typed (jwt_checked_get_u8_typed buf p) = true
      · simp only [hc, ↓reduceDIte, ↓reduceIte]; exact ih _ (by omega)
      · simp only [hc, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]

private def eval_json_scan_str_loop (buf : List Int) (p end_ slen acc : Int) : Nat → Int
  | 0 => -12
  | k + 1 =>
    if p ≥ end_ then -12
    else
      let step := jwt_checked_json_str_step_typed buf p end_
      if step < 0 then -12
      else if step = 0 then (p + 1) * 32 + jwt_checked_json_str_tag_typed slen acc
      else
        let np := step.fdiv 256
        let ch := step.fmod 256
        if ((decide (ch < 128)) && (decide (slen < 5))) = true then
          eval_json_scan_str_loop buf np end_ (slen + 1) (acc * 256 + ch) k
        else eval_json_scan_str_loop buf np end_ 6 0 k

private theorem eval_json_scan_str_loop_eq (buf : List Int) (p end_ slen acc rem : Int) (h : rem ≥ 0) :
    jwt_checked_json_scan_str_loop_typed buf p end_ slen acc rem h =
      eval_json_scan_str_loop buf p end_ slen acc rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simp only [Int.toNat_natCast]
  induction k generalizing p slen acc with
  | zero => unfold jwt_checked_json_scan_str_loop_typed eval_json_scan_str_loop; simp
  | succ m ih =>
    conv => lhs; unfold jwt_checked_json_scan_str_loop_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    unfold eval_json_scan_str_loop
    by_cases h1 : p ≥ end_
    · simp [h1]
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
      by_cases h2 : jwt_checked_json_str_step_typed buf p end_ < 0
      · simp [h2]
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
        by_cases h3 : jwt_checked_json_str_step_typed buf p end_ = 0
        · simp [h3]
        · simp only [h3, ↓reduceDIte, ↓reduceIte]
          by_cases h4 : ((decide ((jwt_checked_json_str_step_typed buf p end_).fmod 256 < 128)) && (decide (slen < 5))) = true
          · simp only [h4, ↓reduceDIte, ↓reduceIte]; exact ih _ _ _ (by omega)
          · simp only [h4, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]; exact ih _ _ _ (by omega)

private def eval_skip_digits (buf : List Int) (p end_ : Int) : Nat → Int
  | 0 => p
  | k + 1 =>
    if p ≥ end_ then p
    else
      let b := jwt_checked_get_u8_typed buf p
      if ((decide (b ≥ 48)) && (decide (b ≤ 57))) = true then eval_skip_digits buf (p + 1) end_ k
      else p

private theorem eval_skip_digits_eq (buf : List Int) (p end_ rem : Int) (h : rem ≥ 0) :
    jwt_checked_skip_digits_typed buf p end_ rem h = eval_skip_digits buf p end_ rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simp only [Int.toNat_natCast]
  induction k generalizing p with
  | zero => unfold jwt_checked_skip_digits_typed eval_skip_digits; simp
  | succ m ih =>
    conv => lhs; unfold jwt_checked_skip_digits_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    unfold eval_skip_digits
    by_cases h1 : p ≥ end_
    · simp [h1]
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
      by_cases hc : ((decide (jwt_checked_get_u8_typed buf p ≥ 48)) && (decide (jwt_checked_get_u8_typed buf p ≤ 57))) = true
      · simp only [hc, ↓reduceDIte, ↓reduceIte]; exact ih _ (by omega)
      · simp only [hc, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]

private def eval_json_val_loop
    (stepFn : List Int → Int → Int → Int → Int → Int → Int → Bool → Bool → Int → Bool → Int)
    (buf : List Int) (p e st dep sb md : Int) (ca rc : Bool) (mask ast : Int) (wa : Bool) : Nat → Int
  | 0 => -12
  | k + 1 =>
    let step := stepFn buf p e st dep sb md ca rc ast wa
    if step = -1 then jwt_checked_json_finish_alg_typed ca ast mask
    else if step < 0 then -12
    else
      let tail := step.fmod 8
      let dcode := tail.fmod 4
      let nwant := decide (tail ≥ 4)
      let q1 := step.fdiv 8
      let nast := q1.fmod 32
      let q2 := q1.fdiv 32
      let nst := q2.fmod 8
      let np := q2.fdiv 8
      let ndep := if dcode = 1 then dep - 1 else if dcode ≥ 2 then dep + 1 else dep
      let nsb := if dcode = 1 then sb.fdiv 2 else if dcode = 2 then sb * 2 else if dcode = 3 then sb * 2 + 1 else sb
      eval_json_val_loop stepFn buf np e nst ndep nsb md ca rc mask nast nwant k

private theorem eval_json_val_loop_eq (buf : List Int) (p e st dep sb md : Int) (ca rc : Bool)
    (mask ast : Int) (wa : Bool) (fuel : Int) (h : fuel ≥ 0) :
    jwt_checked_json_val_loop_typed buf p e st dep sb md ca rc mask ast wa fuel h =
      eval_json_val_loop (fun b p' e' st' dep' sb' md' ca' rc' ast' wa' =>
        jwt_checked_json_val_step_typed b p' e' st' dep' sb' md' ca' rc' ast' wa')
        buf p e st dep sb md ca rc mask ast wa fuel.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simp only [Int.toNat_natCast]
  induction k generalizing p st dep sb ast wa with
  | zero => unfold jwt_checked_json_val_loop_typed eval_json_val_loop; simp
  | succ m ih =>
    conv => lhs; unfold jwt_checked_json_val_loop_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    unfold eval_json_val_loop
    dsimp only
    by_cases h1 : jwt_checked_json_val_step_typed buf p e st dep sb md ca rc ast wa = -1
    · simp [h1]
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
      by_cases h2 : jwt_checked_json_val_step_typed buf p e st dep sb md ca rc ast wa < 0
      · simp [h2]
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
        exact ih _ _ _ _ _ _ (by omega)

private def eval_find_dot_loop (buf : List Int) (i end_ : Int) : Nat → Int
  | 0 => -1
  | k + 1 =>
    if i ≥ end_ then -1
    else if jwt_checked_get_u8_typed buf i = 46 then i
    else eval_find_dot_loop buf (i + 1) end_ k

private theorem eval_find_dot_loop_eq (buf : List Int) (i end_ rem : Int) (h : rem ≥ 0) :
    jwt_checked_find_dot_loop_typed buf i end_ rem h = eval_find_dot_loop buf i end_ rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simp only [Int.toNat_natCast]
  induction k generalizing i with
  | zero => unfold jwt_checked_find_dot_loop_typed eval_find_dot_loop; simp
  | succ m ih =>
    conv => lhs; unfold jwt_checked_find_dot_loop_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    unfold eval_find_dot_loop
    by_cases h1 : i ≥ end_
    · simp [h1]
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
      by_cases h2 : jwt_checked_get_u8_typed buf i = 46
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
      · simp only [h2, ↓reduceDIte, ↓reduceIte]; exact ih (i + 1) (by omega)

/-- Universal `alg:none` Impossibility Theorem on `jwt-validate-json-object`:
    for EVERY `allowed_alg_mask : Int` (including `-1`, `65535`, `8191`, ANY integer!) and
    ANY case combination of `"none"` (`{"alg":"<c0><c1><c2><c3>"}`), `jwt-validate-json-object`
    ALWAYS returns `-13`! -/
theorem jwt_alg_none_json_impossible (mask c0 c1 c2 c3 : Int)
    (h0 : c0 = 110 ∨ c0 = 78) (h1 : c1 = 111 ∨ c1 = 79)
    (h2 : c2 = 110 ∨ c2 = 78) (h3 : c3 = 101 ∨ c3 = 69) :
    let hdr : List Int := [123, 34, 97, 108, 103, 34, 58, 34, c0, c1, c2, c3, 34, 125]
    jwt_checked_jwt_validate_json_object_typed hdr 0 14 8 true false mask = -13 := by
  have hbase : ∀ (a b c d : Int), (a = 110 ∨ a = 78) → (b = 111 ∨ b = 79) →
      (c = 110 ∨ c = 78) → (d = 101 ∨ d = 69) →
      jwt_checked_jwt_validate_json_object_typed [123, 34, 97, 108, 103, 34, 58, 34, a, b, c, d, 34, 125] 0 14 8 true false 0 = -13 := by
    intro a b c d ha hb hc hd
    simp only [jwt_checked_jwt_validate_json_object_typed, eval_skip_ws_eq, eval_json_val_loop_eq,
               jwt_checked_json_val_step_typed, jwt_checked_json_scan_key_colon_typed,
               jwt_checked_json_scan_prim_typed, jwt_checked_json_scan_num_typed,
               jwt_checked_json_scan_exp_typed, jwt_checked_json_scan_str_typed,
               eval_json_scan_str_loop_eq, eval_skip_digits_eq]
    rcases ha with rfl | rfl <;> rcases hb with rfl | rfl <;>
      rcases hc with rfl | rfl <;> rcases hd with rfl | rfl <;> decide
  exact jwt_validate_json_object_none_mask_indep _ 0 14 8 true false 0 mask (hbase c0 c1 c2 c3 h0 h1 h2 h3)

/-- Unicode-escaped `alg:none` bypass defense (`{"alg":"\u006eone"}` and `{"\u0061lg":"\u004eone"}`)
    returns `-13` for EVERY `mask : Int`! -/
theorem jwt_alg_none_escaped_impossible (mask : Int) :
    let h1 := jobj (jkv "alg" (jstr "\\u006eone"))
    let h2 := jobj (jkv "\\u0061lg" (jstr "\\u004eone"))
    jwt_checked_jwt_validate_json_object_typed h1 0 19 8 true false mask = -13 ∧
    jwt_checked_jwt_validate_json_object_typed h2 0 24 8 true false mask = -13 := by
  have hev : ∀ (b : List Int) (e : Int),
      jwt_checked_jwt_validate_json_object_typed b 0 e 8 true false 0 = -13 →
      jwt_checked_jwt_validate_json_object_typed b 0 e 8 true false mask = -13 :=
    fun b e h => jwt_validate_json_object_none_mask_indep b 0 e 8 true false 0 mask h
  have hcheck : ∀ (b : List Int) (e : Int), (b = jobj (jkv "alg" (jstr "\\u006eone")) ∧ e = 19 ∨
      b = jobj (jkv "\\u0061lg" (jstr "\\u004eone")) ∧ e = 24) →
      jwt_checked_jwt_validate_json_object_typed b 0 e 8 true false 0 = -13 := by
    intro b e hc
    simp only [jwt_checked_jwt_validate_json_object_typed, eval_skip_ws_eq, eval_json_val_loop_eq,
               jwt_checked_json_val_step_typed, jwt_checked_json_scan_key_colon_typed,
               jwt_checked_json_scan_prim_typed, jwt_checked_json_scan_num_typed,
               jwt_checked_json_scan_exp_typed, jwt_checked_json_scan_str_typed,
               eval_json_scan_str_loop_eq, eval_skip_digits_eq]
    rcases hc with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;> decide
  exact ⟨hev _ 19 (hcheck _ 19 (Or.inl ⟨rfl, rfl⟩)), hev _ 24 (hcheck _ 24 (Or.inr ⟨rfl, rfl⟩))⟩

/-- Exact RFC 7515/8725 `"alg"` policy error codes (`-14` missing, `-15` non-string, `-16` duplicate, `-17` unknown/disallowed)
    and nested-object `"alg"` scoping + `FLAG-REJECT-CRIT` (`-12`) pinning. -/
theorem jwt_json_alg_errors_exact :
    let h_empty := jobj []
    let h_noalg := jobj (jkv "typ" (jstr "JWT"))
    let h_num := jobj (jkv "alg" (bytesOf "123"))
    let h_null := jobj (jkv "alg" (bytesOf "null"))
    let h_arr := jobj (jkv "alg" (bytesOf "[]"))
    let h_obj := jobj (jkv "alg" (jobj []))
    let h_dup := jobj (jkv "alg" (jstr "HS256") ++ [44] ++ jkv "alg" (jstr "RS256"))
    let h_dupu := jobj (jkv "alg" (jstr "HS256") ++ [44] ++ jkv "\\u0061lg" (jstr "HS256"))
    let h_md5 := jalg "MD5"
    let h_hs := jalg "HS256"
    let h_nest := jobj (jkv "alg" (jstr "HS256") ++ [44] ++ jkv "x" (jalg "none"))
    let h_crit := jobj (jkv "alg" (jstr "HS256") ++ [44] ++ jkv "crit" ([91] ++ jstr "exp" ++ [93]))
    jwt_checked_jwt_validate_json_object_typed h_empty 0 2 8 true false 8191 = -14 ∧
    jwt_checked_jwt_validate_json_object_typed h_noalg 0 13 8 true false 8191 = -14 ∧
    jwt_checked_jwt_validate_json_object_typed h_num 0 11 8 true false 8191 = -15 ∧
    jwt_checked_jwt_validate_json_object_typed h_null 0 12 8 true false 8191 = -15 ∧
    jwt_checked_jwt_validate_json_object_typed h_arr 0 10 8 true false 8191 = -15 ∧
    jwt_checked_jwt_validate_json_object_typed h_obj 0 10 8 true false 8191 = -15 ∧
    jwt_checked_jwt_validate_json_object_typed h_dup 0 29 8 true false 8191 = -16 ∧
    jwt_checked_jwt_validate_json_object_typed h_dupu 0 34 8 true false 8191 = -16 ∧
    jwt_checked_jwt_validate_json_object_typed h_md5 0 13 8 true false 8191 = -17 ∧
    jwt_checked_jwt_validate_json_object_typed h_hs 0 15 8 true false 2 = -17 ∧
    jwt_checked_jwt_validate_json_object_typed h_nest 0 34 8 true false 8191 = 1 ∧
    jwt_checked_jwt_validate_json_object_typed h_crit 0 30 8 true true 8191 = -12 ∧
    jwt_checked_jwt_validate_json_object_typed h_crit 0 30 8 true false 8191 = 1 := by
  have hall : ∀ (b : List Int) (e : Int) (rc : Bool) (mk exp : Int),
      ((b = jobj [] ∧ e = 2 ∧ rc = false ∧ mk = 8191 ∧ exp = -14) ∨
       (b = jobj (jkv "typ" (jstr "JWT")) ∧ e = 13 ∧ rc = false ∧ mk = 8191 ∧ exp = -14) ∨
       (b = jobj (jkv "alg" (bytesOf "123")) ∧ e = 11 ∧ rc = false ∧ mk = 8191 ∧ exp = -15) ∨
       (b = jobj (jkv "alg" (bytesOf "null")) ∧ e = 12 ∧ rc = false ∧ mk = 8191 ∧ exp = -15) ∨
       (b = jobj (jkv "alg" (bytesOf "[]")) ∧ e = 10 ∧ rc = false ∧ mk = 8191 ∧ exp = -15) ∨
       (b = jobj (jkv "alg" (jobj [])) ∧ e = 10 ∧ rc = false ∧ mk = 8191 ∧ exp = -15) ∨
       (b = jobj (jkv "alg" (jstr "HS256") ++ [44] ++ jkv "alg" (jstr "RS256")) ∧ e = 29 ∧ rc = false ∧ mk = 8191 ∧ exp = -16) ∨
       (b = jobj (jkv "alg" (jstr "HS256") ++ [44] ++ jkv "\\u0061lg" (jstr "HS256")) ∧ e = 34 ∧ rc = false ∧ mk = 8191 ∧ exp = -16) ∨
       (b = jalg "MD5" ∧ e = 13 ∧ rc = false ∧ mk = 8191 ∧ exp = -17) ∨
       (b = jalg "HS256" ∧ e = 15 ∧ rc = false ∧ mk = 2 ∧ exp = -17) ∨
       (b = jobj (jkv "alg" (jstr "HS256") ++ [44] ++ jkv "x" (jalg "none")) ∧ e = 34 ∧ rc = false ∧ mk = 8191 ∧ exp = 1) ∨
       (b = jobj (jkv "alg" (jstr "HS256") ++ [44] ++ jkv "crit" ([91] ++ jstr "exp" ++ [93])) ∧ e = 30 ∧ rc = true ∧ mk = 8191 ∧ exp = -12) ∨
       (b = jobj (jkv "alg" (jstr "HS256") ++ [44] ++ jkv "crit" ([91] ++ jstr "exp" ++ [93])) ∧ e = 30 ∧ rc = false ∧ mk = 8191 ∧ exp = 1)) →
      jwt_checked_jwt_validate_json_object_typed b 0 e 8 true rc mk = exp := by
    intro b e rc mk exp hc
    simp only [jwt_checked_jwt_validate_json_object_typed, eval_skip_ws_eq, eval_json_val_loop_eq,
               jwt_checked_json_val_step_typed, jwt_checked_json_scan_key_colon_typed,
               jwt_checked_json_scan_prim_typed, jwt_checked_json_scan_num_typed,
               jwt_checked_json_scan_exp_typed, jwt_checked_json_scan_str_typed,
               eval_json_scan_str_loop_eq, eval_skip_digits_eq]
    rcases hc with ⟨rfl, rfl, rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl, rfl, rfl⟩ |
      ⟨rfl, rfl, rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl, rfl, rfl⟩ |
      ⟨rfl, rfl, rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl, rfl, rfl⟩ |
      ⟨rfl, rfl, rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl, rfl, rfl⟩ |
      ⟨rfl, rfl, rfl, rfl, rfl⟩ <;> decide
  refine ⟨hall _ _ _ _ _ (by simp), hall _ _ _ _ _ (by simp), hall _ _ _ _ _ (by simp),
          hall _ _ _ _ _ (by simp), hall _ _ _ _ _ (by simp), hall _ _ _ _ _ (by simp),
          hall _ _ _ _ _ (by simp), hall _ _ _ _ _ (by simp), hall _ _ _ _ _ (by simp),
          hall _ _ _ _ _ (by simp), hall _ _ _ _ _ (by simp), hall _ _ _ _ _ (by simp),
          hall _ _ _ _ _ (by simp)⟩

/-- All 13 canonical RFC 7518/8037 JWS algorithms (`HS256..EdDSA`) decode to exact enum IDs `1..13`. -/
theorem jwt_json_all_13_algs_exact :
    jwt_checked_jwt_validate_json_object_typed (jalg "HS256") 0 15 8 true false 8191 = 1 ∧
    jwt_checked_jwt_validate_json_object_typed (jalg "HS384") 0 15 8 true false 8191 = 2 ∧
    jwt_checked_jwt_validate_json_object_typed (jalg "HS512") 0 15 8 true false 8191 = 3 ∧
    jwt_checked_jwt_validate_json_object_typed (jalg "RS256") 0 15 8 true false 8191 = 4 ∧
    jwt_checked_jwt_validate_json_object_typed (jalg "RS384") 0 15 8 true false 8191 = 5 ∧
    jwt_checked_jwt_validate_json_object_typed (jalg "RS512") 0 15 8 true false 8191 = 6 ∧
    jwt_checked_jwt_validate_json_object_typed (jalg "ES256") 0 15 8 true false 8191 = 7 ∧
    jwt_checked_jwt_validate_json_object_typed (jalg "ES384") 0 15 8 true false 8191 = 8 ∧
    jwt_checked_jwt_validate_json_object_typed (jalg "ES512") 0 15 8 true false 8191 = 9 ∧
    jwt_checked_jwt_validate_json_object_typed (jalg "PS256") 0 15 8 true false 8191 = 10 ∧
    jwt_checked_jwt_validate_json_object_typed (jalg "PS384") 0 15 8 true false 8191 = 11 ∧
    jwt_checked_jwt_validate_json_object_typed (jalg "PS512") 0 15 8 true false 8191 = 12 ∧
    jwt_checked_jwt_validate_json_object_typed (jalg "EdDSA") 0 15 8 true false 8191 = 13 := by
  have hall : ∀ (nm : String) (exp : Int),
      ((nm = "HS256" ∧ exp = 1) ∨ (nm = "HS384" ∧ exp = 2) ∨ (nm = "HS512" ∧ exp = 3) ∨
       (nm = "RS256" ∧ exp = 4) ∨ (nm = "RS384" ∧ exp = 5) ∨ (nm = "RS512" ∧ exp = 6) ∨
       (nm = "ES256" ∧ exp = 7) ∨ (nm = "ES384" ∧ exp = 8) ∨ (nm = "ES512" ∧ exp = 9) ∨
       (nm = "PS256" ∧ exp = 10) ∨ (nm = "PS384" ∧ exp = 11) ∨ (nm = "PS512" ∧ exp = 12) ∨
       (nm = "EdDSA" ∧ exp = 13)) →
      jwt_checked_jwt_validate_json_object_typed (jalg nm) 0 15 8 true false 8191 = exp := by
    intro nm exp hc
    simp only [jwt_checked_jwt_validate_json_object_typed, eval_skip_ws_eq, eval_json_val_loop_eq,
               jwt_checked_json_val_step_typed, jwt_checked_json_scan_key_colon_typed,
               jwt_checked_json_scan_prim_typed, jwt_checked_json_scan_num_typed,
               jwt_checked_json_scan_exp_typed, jwt_checked_json_scan_str_typed,
               eval_json_scan_str_loop_eq, eval_skip_digits_eq]
    rcases hc with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ |
      ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;> decide
  refine ⟨hall _ _ (by simp), hall _ _ (by simp), hall _ _ (by simp), hall _ _ (by simp),
          hall _ _ (by simp), hall _ _ (by simp), hall _ _ (by simp), hall _ _ (by simp),
          hall _ _ (by simp), hall _ _ (by simp), hall _ _ (by simp), hall _ _ (by simp),
          hall _ _ (by simp)⟩

/-- Strict RFC 8259 JSON syntax, escapes, UTF-16 surrogate pairs, numbers, nesting depth, and trailing-garbage rules (`-12`, `-1`). -/
theorem jwt_json_rfc8259_strict_exact :
    let h_empty := jobj []
    let h_tcomma := jobj (jkv "a" (bytesOf "1") ++ [44])
    let h_trail := jobj (jkv "a" (bytesOf "1")) ++ bytesOf " x"
    let h_lz := jobj (jkv "a" (bytesOf "01"))
    let h_tdot := jobj (jkv "a" (bytesOf "1."))
    let h_bexp := jobj (jkv "a" (bytesOf "1e+"))
    let h_nums := jobj (jkv "a" (bytesOf "-0.5e-2") ++ [44] ++ jkv "b" (bytesOf "true") ++ [44] ++
                        jkv "c" (bytesOf "false") ++ [44] ++ jkv "d" (bytesOf "null"))
    let h_besc := jobj (jkv "a" (jstr "\\x"))
    let h_hs := jobj (jkv "a" (jstr "\\uD800"))
    let h_ls := jobj (jkv "a" (jstr "\\uDC00"))
    let h_sp := jobj (jkv "a" (jstr "\\uD83D\\uDE00"))
    let h_allesc := jobj (jkv "a" (jstr "\\\"\\\\\\/\\b\\f\\n\\r\\t"))
    let h_d2 := jobj (jkv "a" (jobj (jkv "b" (bytesOf "1"))))
    let h_d3 := jobj (jkv "a" (bytesOf "[1,[2]]"))
    jwt_checked_jwt_validate_json_object_typed h_empty 0 2 0 false false 0 = -1 ∧
    jwt_checked_jwt_validate_json_object_typed h_empty 0 2 61 false false 0 = -1 ∧
    jwt_checked_jwt_validate_json_object_typed (bytesOf "[1,2]") 0 5 8 false false 0 = -12 ∧
    jwt_checked_jwt_validate_json_object_typed h_tcomma 0 8 8 false false 0 = -12 ∧
    jwt_checked_jwt_validate_json_object_typed h_trail 0 9 8 false false 0 = -12 ∧
    jwt_checked_jwt_validate_json_object_typed h_lz 0 8 8 false false 0 = -12 ∧
    jwt_checked_jwt_validate_json_object_typed h_tdot 0 8 8 false false 0 = -12 ∧
    jwt_checked_jwt_validate_json_object_typed h_bexp 0 9 8 false false 0 = -12 ∧
    jwt_checked_jwt_validate_json_object_typed h_nums 0 41 8 false false 0 = 0 ∧
    jwt_checked_jwt_validate_json_object_typed h_besc 0 10 8 false false 0 = -12 ∧
    jwt_checked_jwt_validate_json_object_typed h_hs 0 14 8 false false 0 = -12 ∧
    jwt_checked_jwt_validate_json_object_typed h_ls 0 14 8 false false 0 = -12 ∧
    jwt_checked_jwt_validate_json_object_typed h_sp 0 20 8 false false 0 = 0 ∧
    jwt_checked_jwt_validate_json_object_typed [123, 34, 97, 34, 58, 34, 10, 34, 125] 0 9 8 false false 0 = -12 ∧
    jwt_checked_jwt_validate_json_object_typed h_allesc 0 24 8 false false 0 = 0 ∧
    jwt_checked_jwt_validate_json_object_typed h_d2 0 13 1 false false 0 = -12 ∧
    jwt_checked_jwt_validate_json_object_typed h_d2 0 13 2 false false 0 = 0 ∧
    jwt_checked_jwt_validate_json_object_typed h_d3 0 13 2 false false 0 = -12 ∧
    jwt_checked_jwt_validate_json_object_typed h_d3 0 13 3 false false 0 = 0 := by
  have hall : ∀ (b : List Int) (e md exp : Int),
      ((b = jobj [] ∧ e = 2 ∧ md = 0 ∧ exp = -1) ∨
       (b = jobj [] ∧ e = 2 ∧ md = 61 ∧ exp = -1) ∨
       (b = bytesOf "[1,2]" ∧ e = 5 ∧ md = 8 ∧ exp = -12) ∨
       (b = jobj (jkv "a" (bytesOf "1") ++ [44]) ∧ e = 8 ∧ md = 8 ∧ exp = -12) ∨
       (b = jobj (jkv "a" (bytesOf "1")) ++ bytesOf " x" ∧ e = 9 ∧ md = 8 ∧ exp = -12) ∨
       (b = jobj (jkv "a" (bytesOf "01")) ∧ e = 8 ∧ md = 8 ∧ exp = -12) ∨
       (b = jobj (jkv "a" (bytesOf "1.")) ∧ e = 8 ∧ md = 8 ∧ exp = -12) ∨
       (b = jobj (jkv "a" (bytesOf "1e+")) ∧ e = 9 ∧ md = 8 ∧ exp = -12) ∨
       (b = jobj (jkv "a" (bytesOf "-0.5e-2") ++ [44] ++ jkv "b" (bytesOf "true") ++ [44] ++ jkv "c" (bytesOf "false") ++ [44] ++ jkv "d" (bytesOf "null")) ∧ e = 41 ∧ md = 8 ∧ exp = 0) ∨
       (b = jobj (jkv "a" (jstr "\\x")) ∧ e = 10 ∧ md = 8 ∧ exp = -12) ∨
       (b = jobj (jkv "a" (jstr "\\uD800")) ∧ e = 14 ∧ md = 8 ∧ exp = -12) ∨
       (b = jobj (jkv "a" (jstr "\\uDC00")) ∧ e = 14 ∧ md = 8 ∧ exp = -12) ∨
       (b = jobj (jkv "a" (jstr "\\uD83D\\uDE00")) ∧ e = 20 ∧ md = 8 ∧ exp = 0) ∨
       (b = [123, 34, 97, 34, 58, 34, 10, 34, 125] ∧ e = 9 ∧ md = 8 ∧ exp = -12) ∨
       (b = jobj (jkv "a" (jstr "\\\"\\\\\\/\\b\\f\\n\\r\\t")) ∧ e = 24 ∧ md = 8 ∧ exp = 0) ∨
       (b = jobj (jkv "a" (jobj (jkv "b" (bytesOf "1")))) ∧ e = 13 ∧ md = 1 ∧ exp = -12) ∨
       (b = jobj (jkv "a" (jobj (jkv "b" (bytesOf "1")))) ∧ e = 13 ∧ md = 2 ∧ exp = 0) ∨
       (b = jobj (jkv "a" (bytesOf "[1,[2]]")) ∧ e = 13 ∧ md = 2 ∧ exp = -12) ∨
       (b = jobj (jkv "a" (bytesOf "[1,[2]]")) ∧ e = 13 ∧ md = 3 ∧ exp = 0)) →
      jwt_checked_jwt_validate_json_object_typed b 0 e md false false 0 = exp := by
    intro b e md exp hc
    simp only [jwt_checked_jwt_validate_json_object_typed, eval_skip_ws_eq, eval_json_val_loop_eq,
               jwt_checked_json_val_step_typed, jwt_checked_json_scan_key_colon_typed,
               jwt_checked_json_scan_prim_typed, jwt_checked_json_scan_num_typed,
               jwt_checked_json_scan_exp_typed, jwt_checked_json_scan_str_typed,
               eval_json_scan_str_loop_eq, eval_skip_digits_eq]
    rcases hc with ⟨rfl, rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl, rfl⟩ |
      ⟨rfl, rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl, rfl⟩ |
      ⟨rfl, rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl, rfl⟩ |
      ⟨rfl, rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl, rfl⟩ |
      ⟨rfl, rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl, rfl⟩ |
      ⟨rfl, rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl, rfl⟩ |
      ⟨rfl, rfl, rfl, rfl⟩ <;> decide
  refine ⟨hall _ _ _ _ (by simp), hall _ _ _ _ (by simp), hall _ _ _ _ (by simp),
          hall _ _ _ _ (by simp), hall _ _ _ _ (by simp), hall _ _ _ _ (by simp),
          hall _ _ _ _ (by simp), hall _ _ _ _ (by simp), hall _ _ _ _ (by simp),
          hall _ _ _ _ (by simp), hall _ _ _ _ (by simp), hall _ _ _ _ (by simp),
          hall _ _ _ _ (by simp), hall _ _ _ _ (by simp), hall _ _ _ _ (by simp),
          hall _ _ _ _ (by simp), hall _ _ _ _ (by simp), hall _ _ _ _ (by simp),
          hall _ _ _ _ (by simp)⟩

/-- Strict RFC 3629 UTF-8 validation: accepts valid 1..4-byte UTF-8, rejects overlongs, UTF-8 surrogates, and >U+10FFFF. -/
theorem jwt_utf8_rfc3629_exact :
    jwt_checked_jwt_utf8_valid_p_typed [65, 195, 169, 226, 130, 172, 240, 159, 152, 128] 0 10 = true ∧
    jwt_checked_jwt_utf8_valid_p_typed [192, 175] 0 2 = false ∧
    jwt_checked_jwt_utf8_valid_p_typed [193, 191] 0 2 = false ∧
    jwt_checked_jwt_utf8_valid_p_typed [224, 159, 191] 0 3 = false ∧
    jwt_checked_jwt_utf8_valid_p_typed [237, 160, 128] 0 3 = false ∧
    jwt_checked_jwt_utf8_valid_p_typed [240, 143, 191, 191] 0 4 = false ∧
    jwt_checked_jwt_utf8_valid_p_typed [244, 144, 128, 128] 0 4 = false ∧
    jwt_checked_jwt_utf8_valid_p_typed [245, 128, 128, 128] 0 4 = false ∧
    jwt_checked_jwt_validate_json_object_typed [123, 34, 97, 34, 58, 34, 237, 160, 128, 34, 125] 0 11 8 false false 0 = -12 ∧
    jwt_checked_jwt_validate_json_object_typed [123, 34, 97, 34, 58, 34, 240, 159, 152, 128, 34, 125] 0 12 8 false false 0 = 0 := by
  simp only [jwt_checked_jwt_utf8_valid_p_typed, eval_utf8_loop_eq,
             jwt_checked_jwt_validate_json_object_typed, eval_skip_ws_eq, eval_json_val_loop_eq,
             jwt_checked_json_val_step_typed, jwt_checked_json_scan_key_colon_typed,
             jwt_checked_json_scan_prim_typed, jwt_checked_json_scan_num_typed,
             jwt_checked_json_scan_exp_typed, jwt_checked_json_scan_str_typed,
             eval_json_scan_str_loop_eq, eval_skip_digits_eq]; decide

/-! ## Section 5: JWS Compact Framing, `jwt-validate-into` Soundness & Scratch Cleanliness Preservation -/

private theorem find_dot_loop_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ : Int), 0 ≤ i → i ≤ end_ → end_ ≤ aU8VecLenTyped buf → end_ - i = ↑k →
      let r := jwt_checked_find_dot_loop_typed buf i end_ (↑k) (by omega)
      (r = -1 ∧ ∀ j, i ≤ j → j < end_ → aU8VecRefTyped buf j ≠ 46) ∨
      (i ≤ r ∧ r < end_ ∧ aU8VecRefTyped buf r = 46 ∧
        ∀ j, i ≤ j → j < r → aU8VecRefTyped buf j ≠ 46) := by
  induction k with
  | zero =>
    intro buf i end_ _ _ _ hdiff
    have hz : jwt_checked_find_dot_loop_typed buf i end_ ((0 : Nat) : Int) (by omega) = -1 := by
      unfold jwt_checked_find_dot_loop_typed
      simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    dsimp only; rw [hz]
    exact Or.inl ⟨rfl, fun j h1 h2 => by omega⟩
  | succ m ih =>
    intro buf i end_ hi0 hle hend hdiff
    have hpos : ¬ ((↑(m + 1) : Int) ≤ 0) := by omega
    have hlt : ¬ (i ≥ end_) := by omega
    have hstep : jwt_checked_find_dot_loop_typed buf i end_ (↑(m + 1)) (by omega) =
        if aU8VecRefTyped buf i = 46 then i
        else jwt_checked_find_dot_loop_typed buf (i + 1) end_ (↑m) (by omega) := by
      conv => lhs; unfold jwt_checked_find_dot_loop_typed
      simp only [hpos, hlt, ↓reduceDIte, get_u8_eq buf i hi0 (by omega),
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases hd : aU8VecRefTyped buf i = 46 <;> simp [hd]
    dsimp only; rw [hstep]
    by_cases hd : aU8VecRefTyped buf i = 46
    · simp only [hd, ↓reduceIte]
      exact Or.inr ⟨by omega, by omega, trivial, fun j h1 h2 => by omega⟩
    · simp only [hd, ↓reduceIte]
      rcases ih buf (i + 1) end_ (by omega) (by omega) hend (by omega) with ⟨hr, hno⟩ | ⟨hr0, hr1, hdot, hpre⟩
      · refine Or.inl ⟨hr, fun j h1 h2 => ?_⟩
        by_cases hji : j = i
        · subst hji; exact hd
        · exact hno j (by omega) h2
      · refine Or.inr ⟨by omega, hr1, hdot, fun j h1 h2 => ?_⟩
        by_cases hji : j = i
        · subst hji; exact hd
        · exact hpre j (by omega) h2

private theorem find_dot_loop_spec (rem : Int) (hrem : 0 ≤ rem) (buf : List Int) (i end_ : Int)
    (hi0 : 0 ≤ i) (hle : i ≤ end_) (hend : end_ ≤ aU8VecLenTyped buf) (hdiff : end_ - i = rem) :
    let r := jwt_checked_find_dot_loop_typed buf i end_ rem hrem
    (r = -1 ∧ ∀ j, i ≤ j → j < end_ → aU8VecRefTyped buf j ≠ 46) ∨
    (i ≤ r ∧ r < end_ ∧ aU8VecRefTyped buf r = 46 ∧
      ∀ j, i ≤ j → j < r → aU8VecRefTyped buf j ≠ 46) := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le hrem
  exact find_dot_loop_nat k buf i end_ hi0 hle hend hdiff

/-- Exact specification of `jwt-split-compact` (`-1` bounds, `-6` <2 dots, `-7` >2 dots, `0` exact 2 dots). -/
theorem jwt_split_compact_exact (buf : List Int) (pos end_ : Int) :
    (pos < 0 ∨ end_ < 0 ∨ pos > end_ ∨ end_ > aU8VecLenTyped buf →
      jwt_checked_jwt_split_compact_typed buf pos end_ =
        JwtCheckedJwtsplitres.jwt_checked_jwtsplitres (-1) (-1) (-1)) ∧
    (∀ d1 d2, jwt_checked_jwt_split_compact_typed buf pos end_ =
        JwtCheckedJwtsplitres.jwt_checked_jwtsplitres d1 d2 0 →
      0 ≤ pos ∧ pos ≤ d1 ∧ d1 < d2 ∧ d2 < end_ ∧ end_ ≤ aU8VecLenTyped buf ∧
      aU8VecRefTyped buf d1 = 46 ∧ aU8VecRefTyped buf d2 = 46 ∧
      (∀ j, pos ≤ j → j < end_ → j ≠ d1 → j ≠ d2 → aU8VecRefTyped buf j ≠ 46)) := by
  constructor
  · intro hbad
    unfold jwt_checked_jwt_split_compact_typed
    have ht : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
               (decide (end_ > aU8VecLenTyped buf))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [ht, ↓reduceDIte]
  · intro d1 d2 heq
    unfold jwt_checked_jwt_split_compact_typed at heq
    split at heq
    · cases heq
    · rename_i hnb
      simp only [Bool.not_eq_true, Bool.or_eq_false_iff, decide_eq_false_iff_not] at hnb
      have h0 : 0 ≤ pos := by omega
      have h1 : pos ≤ end_ := by omega
      have h2 : end_ ≤ aU8VecLenTyped buf := by omega
      have hfd1 : jwt_checked_jwt_find_dot_typed buf pos end_ =
          jwt_checked_find_dot_loop_typed buf pos end_ (end_ - pos) (by omega) := by
        unfold jwt_checked_jwt_find_dot_typed
        simp only [show ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
                         (decide (end_ > aU8VecLenTyped buf))) = false by
                     simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                   Bool.false_eq_true, ↓reduceDIte]
      dsimp only at heq
      generalize hd1_def : jwt_checked_jwt_find_dot_typed buf pos end_ = r1 at heq hfd1
      split at heq
      · cases heq
      · rename_i hd1_nn
        have hs1 := find_dot_loop_spec (end_ - pos) (by omega) buf pos end_ h0 h1 h2 rfl
        rw [← hfd1] at hs1
        rcases hs1 with ⟨hneg, _⟩ | ⟨hd1_lo, hd1_hi, hd1_eq, hd1_pre⟩
        · omega
        have hfd2 : jwt_checked_jwt_find_dot_typed buf (r1 + 1) end_ =
            jwt_checked_find_dot_loop_typed buf (r1 + 1) end_ (end_ - (r1 + 1)) (by omega) := by
          unfold jwt_checked_jwt_find_dot_typed
          simp only [show ((((decide (r1 + 1 < 0)) || (decide (end_ < 0))) || (decide (r1 + 1 > end_))) ||
                           (decide (end_ > aU8VecLenTyped buf))) = false by
                       simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                     Bool.false_eq_true, ↓reduceDIte]
        generalize hd2_def : jwt_checked_jwt_find_dot_typed buf (r1 + 1) end_ = r2 at heq hfd2
        split at heq
        · cases heq
        · rename_i hd2_nn
          have hs2 := find_dot_loop_spec (end_ - (r1 + 1)) (by omega) buf (r1 + 1) end_ (by omega) (by omega) h2 rfl
          rw [← hfd2] at hs2
          rcases hs2 with ⟨hneg2, _⟩ | ⟨hd2_lo, hd2_hi, hd2_eq, hd2_pre⟩
          · omega
          split at heq
          · cases heq
          · rename_i hd3_neg
            cases heq
            have hfd3 : jwt_checked_jwt_find_dot_typed buf (d2 + 1) end_ =
                jwt_checked_find_dot_loop_typed buf (d2 + 1) end_ (end_ - (d2 + 1)) (by omega) := by
              unfold jwt_checked_jwt_find_dot_typed
              simp only [show ((((decide (d2 + 1 < 0)) || (decide (end_ < 0))) || (decide (d2 + 1 > end_))) ||
                               (decide (end_ > aU8VecLenTyped buf))) = false by
                           simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                         Bool.false_eq_true, ↓reduceDIte]
            have hs3 := find_dot_loop_spec (end_ - (d2 + 1)) (by omega) buf (d2 + 1) end_ (by omega) (by omega) h2 rfl
            rw [← hfd3] at hs3
            rcases hs3 with ⟨_, hd3_no⟩ | ⟨hd3_lo, _, _, _⟩
            · refine ⟨h0, hd1_lo, by omega, hd2_hi, h2, hd1_eq, hd2_eq, fun j hj0 hj1 hne1 hne2 => ?_⟩
              by_cases hlt1 : j < d1
              · exact hd1_pre j hj0 hlt1
              · by_cases hlt2 : j < d2
                · exact hd2_pre j (by omega) hlt2
                · exact hd3_no j (by omega) hj1
            · omega

private theorem b64url_decode_into_len_and_outside (src dst : List Int) (pos end_ dst_off : Int) :
    let out := jwt_checked_b64url_decode_into_typed src pos end_ dst dst_off
    aU8VecLenTyped out = aU8VecLenTyped dst ∧
    ∀ j, 0 ≤ j → (j < dst_off ∨ dst_off + jwt_checked_b64url_validate_span_typed src pos end_ ≤ j) →
      aU8VecRefTyped out j = aU8VecRefTyped dst j := by
  dsimp only
  by_cases hbad : jwt_checked_b64url_decode_check_typed src pos end_ (aU8VecLenTyped dst) dst_off < 0 ∨ end_ < pos
  · have heq : jwt_checked_b64url_decode_into_typed src pos end_ dst dst_off = dst := by
      unfold jwt_checked_b64url_decode_into_typed
      have ht : ((decide (jwt_checked_b64url_decode_check_typed src pos end_ (aU8VecLenTyped dst) dst_off < 0)) ||
                 (decide (end_ < pos))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
      simp only [ht, ↓reduceDIte]
    rw [heq]; exact ⟨rfl, fun j _ _ => rfl⟩
  · have hchk_nn : 0 ≤ jwt_checked_b64url_decode_check_typed src pos end_ (aU8VecLenTyped dst) dst_off := by omega
    unfold jwt_checked_b64url_decode_check_typed at hchk_nn
    dsimp only at hchk_nn
    split at hchk_nn
    · omega
    · split at hchk_nn
      · omega
      · rename_i hv_nn hcap_ok
        simp only [Bool.not_eq_true, Bool.or_eq_false_iff, decide_eq_false_iff_not] at hcap_ok
        have hv := (b64url_validate_span_sound src pos end_).2.2.2.1 (by omega)
        rcases hv with ⟨h0, h1, h2, hr1, hall, ht2, ht3⟩
        let n := end_ - pos
        let q := n / 4
        let r := n % 4
        have hdl := b64url_decoded_len_exact n
        have hv_eq : jwt_checked_b64url_validate_span_typed src pos end_ = jwt_checked_b64url_decoded_len_typed n := by
          have hf : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
                     (decide (end_ > aU8VecLenTyped src))) = false := by
            simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
          have hsc0 := (b64url_scan_chars_iff (end_ - pos) (by omega) src pos end_ h0 h1 h2 rfl).1.2 hall
          unfold jwt_checked_b64url_validate_span_typed
          dsimp only [n]
          simp only [hf, Bool.false_eq_true, ↓reduceDIte, fmod_pos_eq (end_ - pos) 4 (by omega), hr1, hsc0,
                     show ¬ ((0 : Int) < 0) by omega]
          by_cases hr2 : (end_ - pos) % 4 = 2
          · simp only [hr2, ↓reduceDIte, get_u8_eq src (end_ - 1) (by omega) (by omega),
                       b64url_char_val_exact, fmod_pos_eq _ 16 (by omega), ht2 hr2,
                       decide_true, Bool.not_true, Bool.false_eq_true]
          · by_cases hr3 : (end_ - pos) % 4 = 3
            · simp only [hr2, hr3, show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte,
                         get_u8_eq src (end_ - 1) (by omega) (by omega),
                         b64url_char_val_exact, fmod_pos_eq _ 4 (by omega), ht3 hr3,
                         decide_true, Bool.not_true, Bool.false_eq_true]
            · simp only [hr2, hr3, ↓reduceDIte]
        have hdl_val : jwt_checked_b64url_validate_span_typed src pos end_ =
            if r = 0 then 3 * q else 3 * q + (r - 1) := by
          rw [hv_eq]
          by_cases hr0 : r = 0
          · simp only [hr0, ↓reduceIte]; exact hdl.2.2.1 (by omega) hr0
          · by_cases hr2 : r = 2
            · simp only [hr0, ↓reduceIte]; rw [hdl.2.2.2.1 (by omega) hr2]; omega
            · have hr3 : r = 3 := by omega
              simp only [hr0, ↓reduceIte]; rw [hdl.2.2.2.2 (by omega) hr3]; omega
        have hout_eq : jwt_checked_b64url_decode_into_typed src pos end_ dst dst_off =
            jwt_checked_b64url_decode_tail_typed src (pos + 4 * q) r
              (jwt_checked_b64url_decode_quads_typed src pos dst dst_off q (by omega)) (dst_off + 3 * q) := by
          dsimp only [q, r, n]
          unfold jwt_checked_b64url_decode_into_typed
          have hf : ((decide (jwt_checked_b64url_decode_check_typed src pos end_ (aU8VecLenTyped dst) dst_off < 0)) ||
                     (decide (end_ < pos))) = false := by
            simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
          simp only [hf, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq (end_ - pos) 4 (by omega), fmod_pos_eq (end_ - pos) 4 (by omega)]
        rw [hout_eq]
        have hqp := decode_quads_props q (by omega) src dst pos dst_off h0 (by omega) (by omega) (by omega)
          (fun j hj0 hj1 => by rw [b64url_char_val_exact]; exact hall j hj0 (by omega))
        dsimp only at hqp
        let dq := jwt_checked_b64url_decode_quads_typed src pos dst dst_off q (by omega)
        by_cases hr2 : r = 2
        · have ht_eq : jwt_checked_b64url_decode_tail_typed src (pos + 4 * q) r dq (dst_off + 3 * q) =
              jwt_checked_put_u8_typed dq (dst_off + 3 * q)
                (jwt_checked_b64url_char_val_typed (jwt_checked_get_u8_typed src (pos + 4 * q)) * 4 +
                 (jwt_checked_b64url_char_val_typed (jwt_checked_get_u8_typed src (pos + 4 * q + 1))).fdiv 16) := by
            unfold jwt_checked_b64url_decode_tail_typed; simp [hr2]
          rw [ht_eq]
          refine ⟨by rw [put_u8_len, hqp.1], fun j hj ho => ?_⟩
          rw [put_u8_ref_ne dq (dst_off + 3 * q) j _ hj (by omega)]
          exact hqp.2.1 j hj (by omega)
        · by_cases hr3 : r = 3
          · have ht_eq : jwt_checked_b64url_decode_tail_typed src (pos + 4 * q) r dq (dst_off + 3 * q) =
                let v0 := jwt_checked_b64url_char_val_typed (jwt_checked_get_u8_typed src (pos + 4 * q))
                let v1 := jwt_checked_b64url_char_val_typed (jwt_checked_get_u8_typed src (pos + 4 * q + 1))
                let v2 := jwt_checked_b64url_char_val_typed (jwt_checked_get_u8_typed src (pos + 4 * q + 2))
                jwt_checked_put_u8_typed (jwt_checked_put_u8_typed dq (dst_off + 3 * q) (v0 * 4 + v1.fdiv 16))
                  (dst_off + 3 * q + 1) (v1.fmod 16 * 16 + v2.fdiv 4) := by
              unfold jwt_checked_b64url_decode_tail_typed; simp [hr2, hr3]
            rw [ht_eq]; dsimp only
            refine ⟨by rw [put_u8_len, put_u8_len, hqp.1], fun j hj ho => ?_⟩
            rw [put_u8_ref_ne _ (dst_off + 3 * q + 1) j _ hj (by omega),
                put_u8_ref_ne dq (dst_off + 3 * q) j _ hj (by omega)]
            exact hqp.2.1 j hj (by omega)
          · have hr0 : r = 0 := by omega
            have ht_eq : jwt_checked_b64url_decode_tail_typed src (pos + 4 * q) r dq (dst_off + 3 * q) = dq := by
              unfold jwt_checked_b64url_decode_tail_typed; simp [hr2, hr3]
            rw [ht_eq]
            exact ⟨hqp.1, fun j hj ho => hqp.2.1 j hj (by omega)⟩

/-- Direct Scratch Cleanliness Preservation Theorem on `jwt-validate-into`:
    for EVERY input buffer, flags, mask, caps, and clean reusable scratch `sc` (`∀ i ≥ 1, sc[i] = 0`),
    `jwt-validate-into` preserves `len sc' = len sc` AND leaves EVERY decoded slot `sc'[1..]` strictly `0`
    on BOTH success AND EVERY error path (`-1` .. `-17`)! -/
theorem jwt_validate_into_preserves_clean_scratch (buf sc : List Int)
    (off n flags mask max_tok max_hdr max_pay max_depth : Int)
    (hclean : ScratchClean sc) :
    let sc' := jwt_checked_jwt_validate_into_typed buf off n flags mask max_tok max_hdr max_pay max_depth sc
    aU8VecLenTyped sc' = aU8VecLenTyped sc ∧ ScratchClean sc' := by
  let P : List Int → Prop := fun s => aU8VecLenTyped s = aU8VecLenTyped sc ∧ ScratchClean s
  change P (jwt_checked_jwt_validate_into_typed buf off n flags mask max_tok max_hdr max_pay max_depth sc)
  have hrc_pres : ∀ (s : List Int) (rc : Int), aU8VecLenTyped s = aU8VecLenTyped sc → ScratchClean s →
      P (jwt_checked_scratch_set_rc_typed s rc) := by
    intro s rc hlen hcl
    refine ⟨by rw [scratch_set_rc_len, hlen], fun i hi0 hi1 => ?_⟩
    rw [scratch_set_rc_ref_pos s rc i hi0]
    rw [scratch_set_rc_len] at hi1
    exact hcl i hi0 hi1
  unfold jwt_checked_jwt_validate_into_typed
  apply dite_elim; · intro _; exact hrc_pres sc _ rfl hclean
  intro hbad1
  apply dite_elim; · intro _; exact hrc_pres sc _ rfl hclean
  intro htok
  dsimp only; apply dite_elim; · intro _; exact hrc_pres sc _ rfl hclean
  intro hd1
  apply dite_elim; · intro _; exact hrc_pres sc _ rfl hclean
  intro hd2
  apply dite_elim; · intro _; exact hrc_pres sc _ rfl hclean
  intro hd3
  apply dite_elim; · intro _; exact hrc_pres sc _ rfl hclean
  intro hhdr
  apply dite_elim; · intro _; exact hrc_pres sc _ rfl hclean
  intro hsig
  apply dite_elim; · intro _; exact hrc_pres sc _ rfl hclean
  intro hpay
  apply dite_elim; · intro _; exact hrc_pres sc _ rfl hclean
  intro hhdlen
  apply dite_elim; · intro _; exact hrc_pres sc _ rfl hclean
  intro hpdlen
  apply dite_elim; · intro _; exact hrc_pres sc _ rfl hclean
  intro hsdlen
  apply dite_elim; · intro _; exact hrc_pres sc _ rfl hclean
  intro hcaps
  apply dite_elim; · intro _; exact hrc_pres sc _ rfl hclean
  intro hsc_cap
  unfold jwt_checked_validate_decoded_into_typed
  dsimp only; apply dite_elim
  · intro _; exact hrc_pres sc (-1) rfl hclean
  · intro hnn
    have hnn' := hnn
    simp only [Bool.not_eq_true, Bool.or_eq_false_iff, decide_eq_false_iff_not] at hnn'
    let end_ := off + n
    let d1 := jwt_checked_jwt_find_dot_typed buf off end_
    let d2 := jwt_checked_jwt_find_dot_typed buf (d1 + 1) end_
    let hdr_dlen := jwt_checked_b64url_validate_span_typed buf off d1
    let pay_dlen := jwt_checked_b64url_validate_span_typed buf (d1 + 1) d2
    let sc1 := jwt_checked_b64url_decode_into_typed buf off d1 sc 1
    have hdec1 := b64url_decode_into_len_and_outside buf sc off d1 1
    dsimp only at hdec1
    have hfit1 : 1 + hdr_dlen ≤ aU8VecLenTyped sc1 := by
      rw [hdec1.1]
      dsimp only [hdr_dlen, pay_dlen, d2, d1, end_] at *
      by_cases hjp : jwt_checked_flag_set_p_typed flags 4 = true
      · simp only [hjp, Bool.true_and] at hsc_cap
        by_cases hgt : jwt_checked_b64url_validate_span_typed buf (jwt_checked_jwt_find_dot_typed buf off (off + n) + 1) (jwt_checked_jwt_find_dot_typed buf (jwt_checked_jwt_find_dot_typed buf off (off + n) + 1) (off + n)) >
                       jwt_checked_b64url_validate_span_typed buf off (jwt_checked_jwt_find_dot_typed buf off (off + n))
        · simp only [hgt, decide_true, ↓reduceDIte] at hsc_cap; omega
        · simp only [hgt, decide_false, Bool.false_eq_true, ↓reduceDIte] at hsc_cap; omega
      · simp only [Bool.eq_false_iff.2 hjp, Bool.false_and, Bool.false_eq_true, ↓reduceDIte] at hsc_cap; omega
    have hhdr_nn : 0 ≤ hdr_dlen := by dsimp only [hdr_dlen, d1, end_]; omega
    let sc2 := jwt_checked_zero_u8_span_typed sc1 1 hdr_dlen hhdr_nn
    have hz1 := zero_u8_span_props hdr_dlen hhdr_nn sc1 1 (by omega) hfit1
    dsimp only at hz1
    have hsc2_len : aU8VecLenTyped sc2 = aU8VecLenTyped sc := by rw [hz1.1, hdec1.1]
    have hsc2_cl : ScratchClean sc2 := by
      intro i hi0 hi1
      by_cases hir : i < 1 + hdr_dlen
      · exact hz1.2.2 i hi0 hir
      · rw [hz1.2.1 i (by omega) (by omega), hdec1.2 i (by omega) (by omega)]
        exact hclean i hi0 (by rw [← hsc2_len]; exact hi1)
    apply dite_elim
    · intro _; exact hrc_pres sc2 _ hsc2_len hsc2_cl
    · intro _
      apply dite_elim
      · intro _; exact hrc_pres sc2 _ hsc2_len hsc2_cl
      · intro hjp_t
        have hjp : jwt_checked_flag_set_p_typed flags 4 = true := by
          cases h : jwt_checked_flag_set_p_typed flags 4
          · rw [h] at hjp_t; exact absurd rfl hjp_t
          · rfl
        let sc3 := jwt_checked_b64url_decode_into_typed buf (d1 + 1) d2 sc2 1
        have hdec2 := b64url_decode_into_len_and_outside buf sc2 (d1 + 1) d2 1
        dsimp only at hdec2
        have hfit2 : 1 + pay_dlen ≤ aU8VecLenTyped sc3 := by
          rw [hdec2.1, hsc2_len]
          dsimp only [hdr_dlen, pay_dlen, d2, d1, end_] at *
          simp only [hjp, Bool.true_and] at hsc_cap
          by_cases hgt : jwt_checked_b64url_validate_span_typed buf (jwt_checked_jwt_find_dot_typed buf off (off + n) + 1) (jwt_checked_jwt_find_dot_typed buf (jwt_checked_jwt_find_dot_typed buf off (off + n) + 1) (off + n)) >
                         jwt_checked_b64url_validate_span_typed buf off (jwt_checked_jwt_find_dot_typed buf off (off + n))
          · simp only [hgt, decide_true, ↓reduceDIte] at hsc_cap; omega
          · simp only [hgt, decide_false, Bool.false_eq_true, ↓reduceDIte] at hsc_cap; omega
        have hpay_nn : 0 ≤ pay_dlen := by dsimp only [pay_dlen, d2, d1, end_]; omega
        let sc4 := jwt_checked_zero_u8_span_typed sc3 1 pay_dlen hpay_nn
        have hz2 := zero_u8_span_props pay_dlen hpay_nn sc3 1 (by omega) hfit2
        dsimp only at hz2
        have hsc4_len : aU8VecLenTyped sc4 = aU8VecLenTyped sc := by rw [hz2.1, hdec2.1, hsc2_len]
        have hsc4_cl : ScratchClean sc4 := by
          intro i hi0 hi1
          by_cases hir : i < 1 + pay_dlen
          · exact hz2.2.2 i hi0 hir
          · rw [hz2.2.1 i (by omega) (by omega), hdec2.2 i (by omega) (by omega)]
            exact hsc2_cl i hi0 (by rw [hsc2_len, ← hsc4_len]; exact hi1)
        apply dite_elim <;> intro _ <;> exact hrc_pres sc4 _ hsc4_len hsc4_cl

private theorem json_val_loop_bounds_nat (k : Nat) :
    ∀ (buf : List Int) (p e st dep sb md : Int) (ca rc : Bool) (mask ast : Int) (wa : Bool),
      let r := jwt_checked_json_val_loop_typed buf p e st dep sb md ca rc mask ast wa (↑k) (by omega);
      (-128) ≤ r ∧ r ≤ 13 ∧ (ca = true → r > 0 → 1 ≤ r ∧ r ≤ 13 ∧ jwt_checked_jwt_alg_allowed_p_typed mask r = true) := by
  induction k with
  | zero =>
    intro buf p e st dep sb md ca rc mask ast wa
    dsimp only; unfold jwt_checked_json_val_loop_typed
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    exact ⟨by omega, by omega, fun _ h => by omega⟩
  | succ m ih =>
    intro buf p e st dep sb md ca rc mask ast wa
    have hstep : jwt_checked_json_val_loop_typed buf p e st dep sb md ca rc mask ast wa (↑(m + 1)) (by omega) =
        let step := jwt_checked_json_val_step_typed buf p e st dep sb md ca rc ast wa
        if step = -1 then jwt_checked_json_finish_alg_typed ca ast mask
        else if step < 0 then -12
        else
          let tail := step.fmod 8
          let dcode := tail.fmod 4
          let nwant := decide (tail ≥ 4)
          let q1 := step.fdiv 8
          let nast := q1.fmod 32
          let q2 := q1.fdiv 32
          let nst := q2.fmod 8
          let np := q2.fdiv 8
          let ndep := if dcode = 1 then dep - 1 else if dcode ≥ 2 then dep + 1 else dep
          let nsb := if dcode = 1 then sb.fdiv 2 else if dcode = 2 then sb * 2 else if dcode = 3 then sb * 2 + 1 else sb
          jwt_checked_json_val_loop_typed buf np e nst ndep nsb md ca rc mask nast nwant (↑m) (by omega) := by
      conv => lhs; unfold jwt_checked_json_val_loop_typed
      simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      split <;> (try rfl)
    dsimp only; rw [hstep]; dsimp only
    split
    · unfold jwt_checked_json_finish_alg_typed
      repeat (first | split | (exact ⟨by omega, by omega, fun _ h => by omega⟩))
      · rename_i _ _ _ _ _ halg hallow
        simp only [Bool.and_eq_true, decide_eq_true_eq] at halg
        exact ⟨by omega, by omega, fun _ _ => ⟨halg.1, halg.2, hallow⟩⟩
      all_goals exact ⟨by omega, by omega, fun _ h => by omega⟩
    · split
      · exact ⟨by omega, by omega, fun _ h => by omega⟩
      · exact ih buf _ e _ _ _ md ca rc mask _ _

private theorem json_validate_obj_bounds (buf : List Int) (p e md : Int) (ca rc : Bool) (mask : Int) :
    let r := jwt_checked_jwt_validate_json_object_typed buf p e md ca rc mask;
    (-128) ≤ r ∧ r ≤ 13 ∧ (ca = true → r > 0 → 1 ≤ r ∧ r ≤ 13 ∧ jwt_checked_jwt_alg_allowed_p_typed mask r = true) := by
  dsimp only; unfold jwt_checked_jwt_validate_json_object_typed
  split
  · exact ⟨by omega, by omega, fun _ h => by omega⟩
  · rename_i h1
    have h1' := h1
    simp only [Bool.not_eq_true, Bool.or_eq_false_iff, decide_eq_false_iff_not] at h1'
    dsimp only
    by_cases hp0 : jwt_checked_skip_ws_typed buf p e (e - p) (by omega) ≥ e
    · simp only [hp0, ↓reduceDIte]; exact ⟨by omega, by omega, fun _ h => by omega⟩
    · simp only [hp0, ↓reduceDIte]
      split
      · exact ⟨by omega, by omega, fun _ h => by omega⟩
      · have hf : 0 ≤ e - jwt_checked_skip_ws_typed buf p e (e - p) (by omega) + 2 := by omega
        obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le hf
        have hres := json_val_loop_bounds_nat k buf (jwt_checked_skip_ws_typed buf p e (e - p) (by omega) + 1)
          e 0 1 0 md ca rc mask 0 false
        dsimp only at hres; rw [json_val_loop_fuel_congr hk]; exact hres

/-- Direct Soundness Theorem on `jwt-validate-into`:
    whenever `jwt-validate-into` succeeds (`rc > 0`), then:
    (1) `rc ∈ 1..13` and `jwt-alg-allowed? mask rc = true`,
    (2) span & config bounds and token/header/payload caps hold (`n ≤ max_tok`, `hdr_dlen ≤ max_hdr`, `pay_dlen ≤ max_pay`),
    (3) `jwt-split-compact` finds exact 2 dots `(d1, d2)`,
    (4) all 3 segments are strictly valid non-malleable RFC 4648 Section 5 Base64URL (`ValidB64UrlSpan`),
    (5) non-empty header holds, and empty sig/payload hold only when permitted by `flags`. -/
theorem jwt_validate_into_sound (buf sc : List Int)
    (off n flags mask max_tok max_hdr max_pay max_depth : Int)
    (hpos : jwt_checked_jwt_scratch_rc_typed
      (jwt_checked_jwt_validate_into_typed buf off n flags mask max_tok max_hdr max_pay max_depth sc) > 0) :
    let rc := jwt_checked_jwt_scratch_rc_typed
      (jwt_checked_jwt_validate_into_typed buf off n flags mask max_tok max_hdr max_pay max_depth sc)
    1 ≤ rc ∧ rc ≤ 13 ∧ jwt_checked_jwt_alg_allowed_p_typed mask rc = true ∧
    0 ≤ off ∧ 0 ≤ n ∧ off + n ≤ aU8VecLenTyped buf ∧ n ≤ max_tok ∧
    1 ≤ max_depth ∧ max_depth ≤ 60 ∧
    ∃ d1 d2,
      jwt_checked_jwt_split_compact_typed buf off (off + n) =
        JwtCheckedJwtsplitres.jwt_checked_jwtsplitres d1 d2 0 ∧
      d1 > off ∧
      (d2 - (d1 + 1) > 0 ∨ jwt_checked_flag_set_p_typed flags 2 = true) ∧
      ((off + n) - (d2 + 1) > 0 ∨ jwt_checked_flag_set_p_typed flags 1 = true) ∧
      ValidB64UrlSpan buf off d1 ∧
      ValidB64UrlSpan buf (d1 + 1) d2 ∧
      ValidB64UrlSpan buf (d2 + 1) (off + n) ∧
      jwt_checked_b64url_validate_span_typed buf off d1 ≤ max_hdr ∧
      jwt_checked_b64url_validate_span_typed buf (d1 + 1) d2 ≤ max_pay := by
  let Q : List Int → Prop := fun res =>
    let rc := jwt_checked_jwt_scratch_rc_typed res
    rc > 0 →
    1 ≤ rc ∧ rc ≤ 13 ∧ jwt_checked_jwt_alg_allowed_p_typed mask rc = true ∧
    0 ≤ off ∧ 0 ≤ n ∧ off + n ≤ aU8VecLenTyped buf ∧ n ≤ max_tok ∧
    1 ≤ max_depth ∧ max_depth ≤ 60 ∧
    ∃ d1 d2,
      jwt_checked_jwt_split_compact_typed buf off (off + n) =
        JwtCheckedJwtsplitres.jwt_checked_jwtsplitres d1 d2 0 ∧
      d1 > off ∧
      (d2 - (d1 + 1) > 0 ∨ jwt_checked_flag_set_p_typed flags 2 = true) ∧
      ((off + n) - (d2 + 1) > 0 ∨ jwt_checked_flag_set_p_typed flags 1 = true) ∧
      ValidB64UrlSpan buf off d1 ∧
      ValidB64UrlSpan buf (d1 + 1) d2 ∧
      ValidB64UrlSpan buf (d2 + 1) (off + n) ∧
      jwt_checked_b64url_validate_span_typed buf off d1 ≤ max_hdr ∧
      jwt_checked_b64url_validate_span_typed buf (d1 + 1) d2 ≤ max_pay
  suffices hQ : Q (jwt_checked_jwt_validate_into_typed buf off n flags mask max_tok max_hdr max_pay max_depth sc) from hQ hpos
  have hrc_neg : ∀ (s : List Int) (e : Int), -128 ≤ e → e ≤ 0 → Q (jwt_checked_scratch_set_rc_typed s e) := by
    intro s e he0 he1 hgt
    by_cases hln : 1 ≤ aU8VecLenTyped s
    · rw [scratch_rc_set_rc s e hln he0 (by omega)] at hgt; omega
    · unfold jwt_checked_jwt_scratch_rc_typed at hgt
      rw [scratch_set_rc_len] at hgt
      simp only [show aU8VecLenTyped s < 1 by omega, ↓reduceDIte] at hgt; omega
  have hb64_lo : ∀ (b : List Int) (p e : Int), -128 ≤ jwt_checked_b64url_validate_span_typed b p e := by
    intro b p e; unfold jwt_checked_b64url_validate_span_typed
    split
    · omega
    · dsimp only
      have hdl := b64url_decoded_len_exact (e - p)
      split; · omega
      split; · omega
      split; · split <;> omega
      split; · split <;> omega
      omega
  unfold jwt_checked_jwt_validate_into_typed
  apply dite_elim; · intro _; exact hrc_neg sc _ (by omega) (by omega)
  intro hok1
  apply dite_elim; · intro _; exact hrc_neg sc _ (by omega) (by omega)
  intro htok
  dsimp only; apply dite_elim; · intro _; exact hrc_neg sc _ (by omega) (by omega)
  intro hd1
  apply dite_elim; · intro _; exact hrc_neg sc _ (by omega) (by omega)
  intro hd2
  apply dite_elim; · intro _; exact hrc_neg sc _ (by omega) (by omega)
  intro hd3
  apply dite_elim; · intro _; exact hrc_neg sc _ (by omega) (by omega)
  intro hhdr
  apply dite_elim; · intro _; exact hrc_neg sc _ (by omega) (by omega)
  intro hsig
  apply dite_elim; · intro _; exact hrc_neg sc _ (by omega) (by omega)
  intro hpay
  apply dite_elim; · intro _; exact hrc_neg sc _ (hb64_lo _ _ _) (by omega)
  intro hhdlen
  apply dite_elim; · intro _; exact hrc_neg sc _ (hb64_lo _ _ _) (by omega)
  intro hpdlen
  apply dite_elim; · intro _; exact hrc_neg sc _ (hb64_lo _ _ _) (by omega)
  intro hsdlen
  apply dite_elim; · intro _; exact hrc_neg sc _ (by omega) (by omega)
  intro hcaps
  apply dite_elim; · intro _; exact hrc_neg sc _ (by omega) (by omega)
  intro hsc_cap
  have hok1' : 0 ≤ off ∧ 0 ≤ n ∧ off + n ≤ aU8VecLenTyped buf ∧
      0 ≤ flags ∧ flags ≤ 15 ∧ 1 ≤ max_tok ∧ 1 ≤ max_hdr ∧ 0 ≤ max_pay ∧
      1 ≤ max_depth ∧ max_depth ≤ 60 := by
    by_cases hc1 : (!jwt_checked_check_span_typed (aU8VecLenTyped buf) off n) = true
    · simp only [hc1, ↓reduceDIte] at hok1; exact absurd trivial hok1
    simp only [hc1, Bool.false_eq_true, ↓reduceDIte] at hok1
    have hsp_ok : 0 ≤ aU8VecLenTyped buf ∧ 0 ≤ off ∧ off ≤ aU8VecLenTyped buf ∧ 0 ≤ n ∧ n ≤ aU8VecLenTyped buf - off := by
      have : jwt_checked_check_span_typed (aU8VecLenTyped buf) off n = true := by
        cases h : jwt_checked_check_span_typed (aU8VecLenTyped buf) off n <;> simp_all
      exact (check_span_iff _ _ _).1 this
    by_cases hc2 : (!jwt_checked_flags_valid_p_typed flags) = true
    · simp only [hc2, ↓reduceDIte] at hok1; exact absurd trivial hok1
    simp only [hc2, Bool.false_eq_true, ↓reduceDIte] at hok1
    have hfl_ok : 0 ≤ flags ∧ flags ≤ 15 := by
      have hft : jwt_checked_flags_valid_p_typed flags = true := by
        cases h : jwt_checked_flags_valid_p_typed flags <;> simp_all
      unfold jwt_checked_flags_valid_p_typed at hft
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hft; omega
    by_cases hc3 : max_tok < 1; · simp only [hc3, ↓reduceDIte] at hok1; exact absurd trivial hok1
    simp only [hc3, ↓reduceDIte] at hok1
    by_cases hc4 : max_hdr < 1; · simp only [hc4, ↓reduceDIte] at hok1; exact absurd trivial hok1
    simp only [hc4, ↓reduceDIte] at hok1
    by_cases hc5 : max_pay < 0; · simp only [hc5, ↓reduceDIte] at hok1; exact absurd trivial hok1
    simp only [hc5, ↓reduceDIte] at hok1
    by_cases hc6 : max_depth < 1; · simp only [hc6, ↓reduceDIte] at hok1; exact absurd trivial hok1
    simp only [hc6, ↓reduceDIte] at hok1
    have hc7 : ¬ (max_depth > 60) := by
      intro hgt; apply hok1; simp only [hgt, decide_true]
    omega
  simp only [Bool.not_eq_true, Bool.or_eq_false_iff, decide_eq_false_iff_not] at hcaps
  let d1 := jwt_checked_jwt_find_dot_typed buf off (off + n)
  let d2 := jwt_checked_jwt_find_dot_typed buf (d1 + 1) (off + n)
  let hdr_dlen := jwt_checked_b64url_validate_span_typed buf off d1
  let pay_dlen := jwt_checked_b64url_validate_span_typed buf (d1 + 1) d2
  have hsplit : jwt_checked_jwt_split_compact_typed buf off (off + n) =
      JwtCheckedJwtsplitres.jwt_checked_jwtsplitres d1 d2 0 := by
    dsimp only [d2, d1]
    unfold jwt_checked_jwt_split_compact_typed
    simp only [show ((((decide (off < 0)) || (decide (off + n < 0))) ||
                      (decide (off > off + n))) ||
                     (decide (off + n > aU8VecLenTyped buf))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, ↓reduceDIte, hd1, hd2, hd3]
  have hsp := (jwt_split_compact_exact buf off (off + n)).2 d1 d2 hsplit
  have hv1 := (b64url_validate_span_sound buf off d1).2.2.2.1 (by dsimp only [d1]; omega)
  have hv2 := (b64url_validate_span_sound buf (d1 + 1) d2).2.2.2.1 (by dsimp only [d2, d1]; omega)
  have hv3 := (b64url_validate_span_sound buf (d2 + 1) (off + n)).2.2.2.1 (by dsimp only [d2, d1]; omega)
  have hsig_or : (off + n) - (d2 + 1) > 0 ∨ jwt_checked_flag_set_p_typed flags 1 = true := by
    by_cases h0 : (off + n) - (d2 + 1) = 0
    · right
      have h0' : (off + n) - (jwt_checked_jwt_find_dot_typed buf (jwt_checked_jwt_find_dot_typed buf off (off + n) + 1) (off + n) + 1) = 0 := h0
      simp only [h0', ↓reduceDIte, Bool.not_eq_true, Bool.not_eq_false'] at hsig; exact hsig
    · left; omega
  have hpay_or : d2 - (d1 + 1) > 0 ∨ jwt_checked_flag_set_p_typed flags 2 = true := by
    by_cases h0 : d2 - (d1 + 1) = 0
    · right
      have h0' : jwt_checked_jwt_find_dot_typed buf (jwt_checked_jwt_find_dot_typed buf off (off + n) + 1) (off + n) - (jwt_checked_jwt_find_dot_typed buf off (off + n) + 1) = 0 := h0
      simp only [h0', ↓reduceDIte, Bool.not_eq_true, Bool.not_eq_false'] at hpay; exact hpay
    · left; omega
  have hsc_len1 : 1 ≤ aU8VecLenTyped sc := by
    by_cases hjp : jwt_checked_flag_set_p_typed flags 4 = true
    · simp only [hjp, Bool.true_and] at hsc_cap
      by_cases hgt : jwt_checked_b64url_validate_span_typed buf (jwt_checked_jwt_find_dot_typed buf off (off + n) + 1) (jwt_checked_jwt_find_dot_typed buf (jwt_checked_jwt_find_dot_typed buf off (off + n) + 1) (off + n)) >
                     jwt_checked_b64url_validate_span_typed buf off (jwt_checked_jwt_find_dot_typed buf off (off + n))
      · simp only [hgt, decide_true, ↓reduceDIte] at hsc_cap; omega
      · simp only [hgt, decide_false, Bool.false_eq_true, ↓reduceDIte] at hsc_cap; omega
    · simp only [Bool.eq_false_iff.2 hjp, Bool.false_and, Bool.false_eq_true, ↓reduceDIte] at hsc_cap; omega
  have hfinish : ∀ (s : List Int) (rc : Int), aU8VecLenTyped s = aU8VecLenTyped sc →
      1 ≤ rc → rc ≤ 13 → jwt_checked_jwt_alg_allowed_p_typed mask rc = true →
      Q (jwt_checked_scratch_set_rc_typed s rc) := by
    intro s rc hlen hr1 hr2 hal _
    rw [scratch_rc_set_rc s rc (by rw [hlen]; exact hsc_len1) (by omega) (by omega)]
    exact ⟨hr1, hr2, hal, by omega, by omega, by omega, by omega, by omega, by omega,
           d1, d2, hsplit, by dsimp only [d1]; omega, hpay_or, hsig_or, hv1, hv2, hv3,
           by dsimp only [d1]; omega, by dsimp only [d2, d1]; omega⟩
  unfold jwt_checked_validate_decoded_into_typed
  dsimp only; apply dite_elim
  · intro _; exact hrc_neg sc (-1) (by omega) (by omega)
  · intro _
    let sc1 := jwt_checked_b64url_decode_into_typed buf off d1 sc 1
    have hdec1_len := (b64url_decode_into_len_and_outside buf sc off d1 1).1
    have hfit1 : 1 + hdr_dlen ≤ aU8VecLenTyped sc1 := by
      rw [hdec1_len]
      dsimp only [hdr_dlen, pay_dlen, d2, d1] at *
      by_cases hjp : jwt_checked_flag_set_p_typed flags 4 = true
      · simp only [hjp, Bool.true_and] at hsc_cap
        by_cases hgt : jwt_checked_b64url_validate_span_typed buf (jwt_checked_jwt_find_dot_typed buf off (off + n) + 1) (jwt_checked_jwt_find_dot_typed buf (jwt_checked_jwt_find_dot_typed buf off (off + n) + 1) (off + n)) >
                       jwt_checked_b64url_validate_span_typed buf off (jwt_checked_jwt_find_dot_typed buf off (off + n))
        · simp only [hgt, decide_true, ↓reduceDIte] at hsc_cap; omega
        · simp only [hgt, decide_false, Bool.false_eq_true, ↓reduceDIte] at hsc_cap; omega
      · simp only [Bool.eq_false_iff.2 hjp, Bool.false_and, Bool.false_eq_true, ↓reduceDIte] at hsc_cap; omega
    have hhdr_nn : 0 ≤ hdr_dlen := by dsimp only [hdr_dlen, d1]; omega
    let sc2 := jwt_checked_zero_u8_span_typed sc1 1 hdr_dlen hhdr_nn
    have hz1_len : aU8VecLenTyped sc2 = aU8VecLenTyped sc := by
      rw [(zero_u8_span_props hdr_dlen hhdr_nn sc1 1 (by omega) hfit1).1, hdec1_len]
    have hb_alg := json_validate_obj_bounds sc1 1 (1 + hdr_dlen) max_depth true (jwt_checked_flag_set_p_typed flags 8) mask
    dsimp only at hb_alg
    apply dite_elim
    · intro _; exact hrc_neg sc2 _ hb_alg.1 (by omega)
    · intro halg_nn
      have halg_nn' : ¬ jwt_checked_jwt_validate_json_object_typed sc1 1 (1 + hdr_dlen) max_depth true (jwt_checked_flag_set_p_typed flags 8) mask < 0 := halg_nn
      have halg_pos_or0 : jwt_checked_jwt_validate_json_object_typed sc1 1 (1 + hdr_dlen) max_depth true (jwt_checked_flag_set_p_typed flags 8) mask = 0 ∨
          jwt_checked_jwt_validate_json_object_typed sc1 1 (1 + hdr_dlen) max_depth true (jwt_checked_flag_set_p_typed flags 8) mask > 0 := by omega
      apply dite_elim
      · intro _
        rcases halg_pos_or0 with hz0 | hgt0
        · exact hrc_neg sc2 _ hb_alg.1 (by dsimp only [sc1, hdr_dlen, d1] at hz0 ⊢; omega)
        · have ha := hb_alg.2.2 rfl hgt0
          exact hfinish sc2 _ hz1_len ha.1 ha.2.1 ha.2.2
      · intro hjp_n
        have hjp : jwt_checked_flag_set_p_typed flags 4 = true := by
          cases h : jwt_checked_flag_set_p_typed flags 4
          · rw [h] at hjp_n; exact absurd rfl hjp_n
          · rfl
        let sc3 := jwt_checked_b64url_decode_into_typed buf (d1 + 1) d2 sc2 1
        have hdec2_len := (b64url_decode_into_len_and_outside buf sc2 (d1 + 1) d2 1).1
        have hfit2 : 1 + pay_dlen ≤ aU8VecLenTyped sc3 := by
          rw [hdec2_len, hz1_len]
          dsimp only [hdr_dlen, pay_dlen, d2, d1] at *
          simp only [hjp, Bool.true_and] at hsc_cap
          by_cases hgt : jwt_checked_b64url_validate_span_typed buf (jwt_checked_jwt_find_dot_typed buf off (off + n) + 1) (jwt_checked_jwt_find_dot_typed buf (jwt_checked_jwt_find_dot_typed buf off (off + n) + 1) (off + n)) >
                         jwt_checked_b64url_validate_span_typed buf off (jwt_checked_jwt_find_dot_typed buf off (off + n))
          · simp only [hgt, decide_true, ↓reduceDIte] at hsc_cap; omega
          · simp only [hgt, decide_false, Bool.false_eq_true, ↓reduceDIte] at hsc_cap; omega
        have hpay_nn : 0 ≤ pay_dlen := by dsimp only [pay_dlen, d2, d1]; omega
        let sc4 := jwt_checked_zero_u8_span_typed sc3 1 pay_dlen hpay_nn
        have hz2_len : aU8VecLenTyped sc4 = aU8VecLenTyped sc := by
          rw [(zero_u8_span_props pay_dlen hpay_nn sc3 1 (by omega) hfit2).1, hdec2_len, hz1_len]
        have hb_pay := json_validate_obj_bounds sc3 1 (1 + pay_dlen) max_depth false false 0
        dsimp only at hb_pay
        apply dite_elim
        · intro _; exact hrc_neg sc4 _ hb_pay.1 (by omega)
        · intro _
          rcases halg_pos_or0 with hz0 | hgt0
          · exact hrc_neg sc4 _ hb_alg.1 (by dsimp only [sc1, hdr_dlen, d1] at hz0 ⊢; omega)
          · have ha := hb_alg.2.2 rfl hgt0
            exact hfinish sc4 _ hz2_len ha.1 ha.2.1 ha.2.2

/-! ## Section 6: Exhaustive Error-Code Pinning (`-1` .. `-17`) & Wrapper Propagation -/

/-- Wrapper propagation: `jwt-validate-compact` delegates directly to `jwt-validate-into`,
    `jwt-valid?` equals `jwt-validate-compact > 0`, and `jwt-validate-checked` wraps `Ok`/`Err`. -/
theorem jwt_wrapper_propagation (buf : List Int) (off n flags mask max_tok max_hdr max_pay max_depth : Int) :
    (jwt_checked_jwt_valid_p_typed buf off n flags mask max_tok max_hdr max_pay max_depth = true ↔
      jwt_checked_jwt_validate_compact_typed buf off n flags mask max_tok max_hdr max_pay max_depth > 0) ∧
    (jwt_checked_jwt_validate_compact_typed buf off n flags mask max_tok max_hdr max_pay max_depth > 0 →
      jwt_checked_jwt_validate_checked_typed buf off n flags mask max_tok max_hdr max_pay max_depth =
        ResultResult.result_ok (jwt_checked_jwt_validate_compact_typed buf off n flags mask max_tok max_hdr max_pay max_depth)) ∧
    (jwt_checked_jwt_validate_compact_typed buf off n flags mask max_tok max_hdr max_pay max_depth ≤ 0 →
      ∃ msg, jwt_checked_jwt_validate_checked_typed buf off n flags mask max_tok max_hdr max_pay max_depth =
        ResultResult.result_err msg) := by
  refine ⟨?_, ?_, ?_⟩
  · unfold jwt_checked_jwt_valid_p_typed; simp
  · intro hpos; unfold jwt_checked_jwt_validate_checked_typed; simp [hpos]
  · intro hle; unfold jwt_checked_jwt_validate_checked_typed
    simp only [show ¬ (jwt_checked_jwt_validate_compact_typed buf off n flags mask max_tok max_hdr max_pay max_depth > 0) by omega, ↓reduceDIte]
    exact ⟨_, rfl⟩

/-- Compact non-unfolding leaf evaluators for Section 6 & 7 end-to-end token & encoder theorems. -/
private def eval_find_dot (buf : List Int) (pos end_ : Int) : Int :=
  if (decide (pos < 0) || decide (end_ < 0) || decide (pos > end_) || decide (end_ > aU8VecLenTyped buf)) = true then -1
  else eval_find_dot_loop buf pos end_ (end_ - pos).toNat

private theorem eval_find_dot_eq (buf : List Int) (pos end_ : Int) :
    jwt_checked_jwt_find_dot_typed buf pos end_ = eval_find_dot buf pos end_ := by
  unfold jwt_checked_jwt_find_dot_typed eval_find_dot
  by_cases h : (decide (pos < 0) || decide (end_ < 0) || decide (pos > end_) || decide (end_ > aU8VecLenTyped buf)) = true
  · simp only [h, ↓reduceDIte, ↓reduceIte]
  · simp only [h, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]; exact eval_find_dot_loop_eq _ _ _ _ _

private def eval_b64url_validate_span (buf : List Int) (pos end_ : Int) : Int :=
  if (decide (pos < 0) || decide (end_ < 0) || decide (pos > end_) || decide (end_ > aU8VecLenTyped buf)) = true then -1
  else
    let n := end_ - pos
    let r := n.fmod 4
    if r = 1 then -3
    else if eval_b64url_scan_chars buf pos end_ n.toNat < 0 then -2
    else if r = 2 then
      if (!decide ((jwt_checked_b64url_char_val_typed (jwt_checked_get_u8_typed buf (end_ - 1))).fmod 16 = 0)) = true then -4
      else jwt_checked_b64url_decoded_len_typed n
    else if r = 3 then
      if (!decide ((jwt_checked_b64url_char_val_typed (jwt_checked_get_u8_typed buf (end_ - 1))).fmod 4 = 0)) = true then -4
      else jwt_checked_b64url_decoded_len_typed n
    else jwt_checked_b64url_decoded_len_typed n

private theorem eval_b64url_validate_span_eq (buf : List Int) (pos end_ : Int) :
    jwt_checked_b64url_validate_span_typed buf pos end_ = eval_b64url_validate_span buf pos end_ := by
  unfold jwt_checked_b64url_validate_span_typed eval_b64url_validate_span
  by_cases h : (decide (pos < 0) || decide (end_ < 0) || decide (pos > end_) || decide (end_ > aU8VecLenTyped buf)) = true
  · simp only [h, ↓reduceDIte, ↓reduceIte]
  · simp only [h, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte, eval_b64url_scan_chars_eq]
    repeat (first | rfl | (split <;> try rfl))

private def eval_b64url_decode_into (src : List Int) (pos end_ : Int) (dst : List Int) (dst_off : Int) : List Int :=
  let dlen :=
    let dl := eval_b64url_validate_span src pos end_
    if dl < 0 then dl
    else if (decide (aU8VecLenTyped dst < 0) || decide (dst_off < 0) ||
             decide (dst_off > aU8VecLenTyped dst) || decide (dl > aU8VecLenTyped dst - dst_off)) = true then -5
    else dl
  if (decide (dlen < 0) || decide (end_ < pos)) = true then dst
  else
    let n := end_ - pos
    let q := n.fdiv 4
    let r := n.fmod 4
    let d0 := eval_b64url_decode_quads src pos dst dst_off q.toNat
    jwt_checked_b64url_decode_tail_typed src (pos + 4 * q) r d0 (dst_off + 3 * q)

private theorem eval_b64url_decode_into_eq (src : List Int) (pos end_ : Int) (dst : List Int) (dst_off : Int) :
    jwt_checked_b64url_decode_into_typed src pos end_ dst dst_off = eval_b64url_decode_into src pos end_ dst dst_off := by
  unfold jwt_checked_b64url_decode_into_typed jwt_checked_b64url_decode_check_typed eval_b64url_decode_into
  simp only [eval_b64url_validate_span_eq, eval_b64url_decode_quads_eq]
  split <;> rfl

private def eval_b64url_encode_into (src : List Int) (pos end_ : Int) (dst : List Int) (dst_off : Int) : List Int :=
  let elen := jwt_checked_b64url_encode_check_typed src pos end_ (aU8VecLenTyped dst) dst_off
  if (decide (elen < 0) || decide (end_ < pos)) = true then dst
  else
    let n := end_ - pos
    let q := n.fdiv 3
    let r := n.fmod 3
    let d0 := eval_b64url_encode_triples src pos dst dst_off q.toNat
    jwt_checked_b64url_encode_tail_typed src (pos + 3 * q) r d0 (dst_off + 4 * q)

private theorem eval_b64url_encode_into_eq (src : List Int) (pos end_ : Int) (dst : List Int) (dst_off : Int) :
    jwt_checked_b64url_encode_into_typed src pos end_ dst dst_off = eval_b64url_encode_into src pos end_ dst dst_off := by
  unfold jwt_checked_b64url_encode_into_typed eval_b64url_encode_into
  simp only [eval_b64url_encode_triples_eq]
  split <;> rfl

private def eval_json_scan_str (buf : List Int) (p end_ : Int) : Int :=
  if (if p < 0 then true else if p ≥ end_ then true else !decide (jwt_checked_get_u8_typed buf p = 34)) = true then -12
  else eval_json_scan_str_loop buf (p + 1) end_ 0 0 (end_ - p).toNat

private theorem eval_json_scan_str_eq (buf : List Int) (p end_ : Int) :
    jwt_checked_json_scan_str_typed buf p end_ = eval_json_scan_str buf p end_ := by
  unfold jwt_checked_json_scan_str_typed eval_json_scan_str
  by_cases h1 : p < 0
  · simp [h1]
  · simp only [h1, ↓reduceDIte, ↓reduceIte]
    by_cases h2 : p ≥ end_
    · simp [h2]
    · simp only [h2, ↓reduceDIte, ↓reduceIte]
      by_cases h3 : (!decide (jwt_checked_get_u8_typed buf p = 34)) = true
      · simp only [h3, ↓reduceDIte, ↓reduceIte]
      · simp only [h3, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]; exact eval_json_scan_str_loop_eq _ _ _ _ _ _ _

private def eval_json_scan_exp (buf : List Int) (p end_ : Int) : Int :=
  if (if p ≥ end_ then true else if !decide (jwt_checked_get_u8_typed buf p = 101) then !decide (jwt_checked_get_u8_typed buf p = 69) else false) = true then p
  else
    let p1 := p + 1
    let p2 := if (if p1 < end_ then if jwt_checked_get_u8_typed buf p1 = 43 then true else decide (jwt_checked_get_u8_typed buf p1 = 45) else false) = true then p1 + 1 else p1
    if (if p2 ≥ end_ then true else if jwt_checked_get_u8_typed buf p2 < 48 then true else decide (jwt_checked_get_u8_typed buf p2 > 57)) = true then -12
    else let p3 := p2 + 1; if p3 < end_ then eval_skip_digits buf p3 end_ (end_ - p3).toNat else p3

private theorem eval_json_scan_exp_eq (buf : List Int) (p end_ : Int) :
    jwt_checked_json_scan_exp_typed buf p end_ = eval_json_scan_exp buf p end_ := by
  unfold jwt_checked_json_scan_exp_typed eval_json_scan_exp
  simp only [eval_skip_digits_eq]; repeat (first | rfl | (split <;> try rfl))

private def eval_json_scan_num (buf : List Int) (p end_ : Int) : Int :=
  let p0 := if (if p < end_ then decide (jwt_checked_get_u8_typed buf p = 45) else false) = true then p + 1 else p
  if p0 ≥ end_ then -12
  else
    let b0 := jwt_checked_get_u8_typed buf p0
    if (decide (b0 < 48) || decide (b0 > 57)) = true then -12
    else
      let p0n := p0 + 1
      let p1 := if b0 = 48 then
                  if (if p0n < end_ then if jwt_checked_get_u8_typed buf p0n ≥ 48 then decide (jwt_checked_get_u8_typed buf p0n ≤ 57) else false else false) = true then -12 else p0n
                else if p0n < end_ then eval_skip_digits buf p0n end_ (end_ - p0n).toNat else p0n
      if p1 < 0 then -12
      else if (if p1 < end_ then decide (jwt_checked_get_u8_typed buf p1 = 46) else false) = true then
        let pf := p1 + 1
        if (if pf ≥ end_ then true else if jwt_checked_get_u8_typed buf pf < 48 then true else decide (jwt_checked_get_u8_typed buf pf > 57)) = true then -12
        else
          let pfn := pf + 1
          let pe := if pfn < end_ then eval_skip_digits buf pfn end_ (end_ - pfn).toNat else pfn
          eval_json_scan_exp buf pe end_
      else eval_json_scan_exp buf p1 end_

private theorem eval_json_scan_num_eq (buf : List Int) (p end_ : Int) :
    jwt_checked_json_scan_num_typed buf p end_ = eval_json_scan_num buf p end_ := by
  unfold jwt_checked_json_scan_num_typed eval_json_scan_num
  simp only [eval_skip_digits_eq, eval_json_scan_exp_eq]; repeat (first | rfl | (split <;> try rfl))

private def eval_json_scan_key_colon (buf : List Int) (p end_ : Int) : Int :=
  let pk := eval_json_scan_str buf p end_
  if pk < 0 then -12
  else
    let knext := pk.fdiv 32; let ktag := pk.fmod 32
    let pc := if knext < end_ then eval_skip_ws buf knext end_ (end_ - knext).toNat else knext
    if (if pc < end_ then decide (jwt_checked_get_u8_typed buf pc = 58) else false) = true then (pc + 1) * 32 + ktag else -12

private theorem eval_json_scan_key_colon_eq (buf : List Int) (p end_ : Int) :
    jwt_checked_json_scan_key_colon_typed buf p end_ = eval_json_scan_key_colon buf p end_ := by
  unfold jwt_checked_json_scan_key_colon_typed eval_json_scan_key_colon
  simp only [eval_json_scan_str_eq, eval_skip_ws_eq]; repeat (first | rfl | (split <;> try rfl))

private def eval_json_scan_prim (buf : List Int) (p0 end_ : Int) : Int :=
  let b := jwt_checked_get_u8_typed buf p0
  if b = 34 then
    let ps := eval_json_scan_str buf p0 end_
    if ps < 0 then -12
    else
      let sn := ps.fdiv 32; let st := ps.fmod 32
      sn * 32 + (if st = 15 then 15 else if (decide (st ≥ 1) && decide (st ≤ 13)) = true then st else 14)
  else
    let pn := if (decide (b = 45) || (decide (b ≥ 48) && decide (b ≤ 57))) = true
              then eval_json_scan_num buf p0 end_
              else jwt_checked_json_scan_lit_typed buf p0 end_
    if pn < 0 then -12 else pn * 32 + 16

private theorem eval_json_scan_prim_eq (buf : List Int) (p0 end_ : Int) :
    jwt_checked_json_scan_prim_typed buf p0 end_ = eval_json_scan_prim buf p0 end_ := by
  unfold jwt_checked_json_scan_prim_typed eval_json_scan_prim
  simp only [eval_json_scan_str_eq, eval_json_scan_num_eq]; repeat (first | rfl | (split <;> try rfl))

private def eval_json_val_step (buf : List Int) (p end_ state depth sbits max_depth : Int)
    (check_alg reject_crit : Bool) (alg_st : Int) (want_alg : Bool) : Int :=
  let p0 := if p < end_ then eval_skip_ws buf p end_ (end_ - p).toNat else p
  if state = 4 then
    if depth = 0 then if p0 = end_ then -1 else -12
    else if p0 ≥ end_ then -12
    else
      let b := jwt_checked_get_u8_typed buf p0
      let in_arr := decide (sbits.fmod 2 = 1)
      if ((in_arr && decide (b = 93)) || (!in_arr && decide (b = 125))) = true then ((((p0 + 1) * 8 + 4) * 32 + alg_st) * 8 + 1)
      else if b = 44 then ((((p0 + 1) * 8 + (if in_arr = true then 3 else 1)) * 32 + alg_st) * 8 + 0)
      else -12
  else if p0 ≥ end_ then -12
  else if (if (if state = 0 then decide (jwt_checked_get_u8_typed buf p0 = 125) else false) = true then true
           else if state = 2 then decide (jwt_checked_get_u8_typed buf p0 = 93) else false) = true then
    ((((p0 + 1) * 8 + 4) * 32 + alg_st) * 8 + 1)
  else if (decide (state = 0) || decide (state = 1)) = true then
    let pk := eval_json_scan_key_colon buf p0 end_
    if pk < 0 then -12
    else
      let kn := pk.fdiv 32; let kt := pk.fmod 32
      if (((check_alg && reject_crit) && decide (depth = 1)) && decide (kt = 17)) = true then -12
      else if ((check_alg && decide (depth = 1)) && decide (kt = 16)) = true then
        let nast := if alg_st = 0 then 0 else if alg_st = 15 then 15 else 17
        let wbit := if alg_st = 0 then 4 else 0
        ((((kn * 8 + 3) * 32 + nast) * 8) + wbit)
      else ((((kn * 8 + 3) * 32 + alg_st) * 8) + 0)
  else
    let b := jwt_checked_get_u8_typed buf p0
    if (decide (b = 123) || decide (b = 91)) = true then
      if depth ≥ max_depth then -12
      else ((((p0 + 1) * 8 + (if b = 123 then 0 else 2)) * 32 + (if want_alg = true then 16 else alg_st)) * 8 + (if b = 123 then 2 else 3))
    else
      let pr := eval_json_scan_prim buf p0 end_
      if pr < 0 then -12
      else ((((pr.fdiv 32 * 8 + 4) * 32 + (if want_alg = true then pr.fmod 32 else alg_st)) * 8) + 0)

private theorem eval_json_val_step_eq (buf : List Int) (p end_ state depth sbits max_depth : Int)
    (check_alg reject_crit : Bool) (alg_st : Int) (want_alg : Bool) :
    jwt_checked_json_val_step_typed buf p end_ state depth sbits max_depth check_alg reject_crit alg_st want_alg =
      eval_json_val_step buf p end_ state depth sbits max_depth check_alg reject_crit alg_st want_alg := by
  unfold jwt_checked_json_val_step_typed eval_json_val_step
  simp only [eval_skip_ws_eq, eval_json_scan_key_colon_eq, eval_json_scan_prim_eq]
  repeat (first | rfl | (split <;> try rfl))

private def eval_validate_json_object (buf : List Int) (pos end_ md : Int) (ca rc : Bool) (mask : Int) : Int :=
  if (decide (pos < 0) || decide (end_ < 0) || decide (pos > end_) ||
      decide (end_ > aU8VecLenTyped buf) || decide (md < 1) || decide (md > 60)) = true then -1
  else
    let p0 := eval_skip_ws buf pos end_ (end_ - pos).toNat
    if (if p0 ≥ end_ then true else !decide (jwt_checked_get_u8_typed buf p0 = 123)) = true then -12
    else eval_json_val_loop eval_json_val_step buf (p0 + 1) end_ 0 1 0 md ca rc mask 0 false (end_ - p0 + 2).toNat

private theorem eval_validate_json_object_eq (buf : List Int) (pos end_ md : Int) (ca rc : Bool) (mask : Int) :
    jwt_checked_jwt_validate_json_object_typed buf pos end_ md ca rc mask =
      eval_validate_json_object buf pos end_ md ca rc mask := by
  unfold jwt_checked_jwt_validate_json_object_typed eval_validate_json_object
  have hfn : (fun b p' e' st' dep' sb' md' ca' rc' ast' wa' =>
      jwt_checked_json_val_step_typed b p' e' st' dep' sb' md' ca' rc' ast' wa') = eval_json_val_step := by
    funext b p' e' st' dep' sb' md' ca' rc' ast' wa'; exact eval_json_val_step_eq _ _ _ _ _ _ _ _ _ _ _
  by_cases h1 : (decide (pos < 0) || decide (end_ < 0) || decide (pos > end_) ||
      decide (end_ > aU8VecLenTyped buf) || decide (md < 1) || decide (md > 60)) = true
  · simp only [h1, ↓reduceDIte, ↓reduceIte]
  · simp only [h1, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte, eval_skip_ws_eq]
    by_cases h2 : eval_skip_ws buf pos end_ (end_ - pos).toNat ≥ end_
    · simp only [h2, ↓reduceDIte, ↓reduceIte]
    · simp only [h2, ↓reduceDIte, ↓reduceIte]
      by_cases h3 : (!decide (jwt_checked_get_u8_typed buf (eval_skip_ws buf pos end_ (end_ - pos).toNat) = 123)) = true
      · simp only [h3, ↓reduceDIte, ↓reduceIte]
      · simp only [h3, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte, eval_json_val_loop_eq, hfn]

set_option maxRecDepth 4096 in
/-- Exhaustive pinning of EVERY negative error code `-1` .. `-17` on BOTH `jwt-validate-into` AND `jwt-validate-compact`
    (plus `-2`/`-3`/`-4` propagation across all 3 segments: header, payload, signature!). -/
theorem jwt_all_17_error_codes_pinned :
    let ok_tok := bytesOf "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.AQ"
    let sc := jwt_checked_jwt_scratch_new_typed 24
    -- -1: invalid bounds / config
    jwt_checked_jwt_validate_compact_typed ok_tok (-1) 39 4 8191 4096 32 32 8 = -1 ∧
    jwt_checked_jwt_validate_compact_typed ok_tok 0 39 4 8191 0 32 32 8 = -1 ∧
    jwt_checked_jwt_validate_compact_typed ok_tok 0 39 4 8191 4096 0 32 8 = -1 ∧
    jwt_checked_jwt_validate_compact_typed ok_tok 0 39 4 8191 4096 32 (-1) 8 = -1 ∧
    jwt_checked_jwt_validate_compact_typed ok_tok 0 39 4 8191 4096 32 32 0 = -1 ∧
    jwt_checked_jwt_validate_compact_typed ok_tok 0 39 4 8191 4096 32 32 61 = -1 ∧
    -- -2: bad Base64URL char in header, payload, and signature
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJ+bGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.AQ") 0 39 4 8191 4096 32 32 8 = -2 ∧
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOiJIUzI1NiJ9.eyJ/dWIiOiIxIn0.AQ") 0 39 4 8191 4096 32 32 8 = -2 ∧
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.AA==") 0 41 4 8191 4096 32 32 8 = -2 ∧
    -- -3: bad Base64URL length (mod 4 == 1) in header, payload, and signature
    jwt_checked_jwt_validate_compact_typed (bytesOf "A.AQ.AQ") 0 7 0 8191 4096 32 32 8 = -3 ∧
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOiJIUzI1NiJ9.A.AQ") 0 25 0 8191 4096 32 32 8 = -3 ∧
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.A") 0 38 0 8191 4096 32 32 8 = -3 ∧
    -- -4: non-canonical trailing padding bits in header, payload, and signature
    jwt_checked_jwt_validate_compact_typed (bytesOf "AB.AQ.AQ") 0 8 0 8191 4096 32 32 8 = -4 ∧
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOiJIUzI1NiJ9.AAB.AQ") 0 27 0 8191 4096 32 32 8 = -4 ∧
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.AB") 0 39 4 8191 4096 32 32 8 = -4 ∧
    -- -5: undersized scratch on `jwt-validate-into`
    jwt_checked_jwt_scratch_rc_typed
      (jwt_checked_jwt_validate_into_typed ok_tok 0 39 4 8191 4096 32 32 8 (jwt_checked_jwt_scratch_new_typed 2)) = -5 ∧
    -- -6: < 2 dots
    jwt_checked_jwt_validate_compact_typed (bytesOf "nodots") 0 6 0 8191 4096 32 32 8 = -6 ∧
    jwt_checked_jwt_validate_compact_typed (bytesOf "one.dot") 0 7 0 8191 4096 32 32 8 = -6 ∧
    -- -7: > 2 dots
    jwt_checked_jwt_validate_compact_typed (bytesOf "a.b.c.d") 0 7 0 8191 4096 32 32 8 = -7 ∧
    -- -8: empty protected header
    jwt_checked_jwt_validate_compact_typed (bytesOf ".AQ.AQ") 0 6 0 8191 4096 32 32 8 = -8 ∧
    -- -9: empty signature without FLAG-ALLOW-DETACHED-SIG (and accepted with flag 1)
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.") 0 37 0 8191 4096 32 32 8 = -9 ∧
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.") 0 37 1 8191 4096 32 32 8 = 1 ∧
    -- -10: empty payload without FLAG-ALLOW-EMPTY-PAYLOAD (and accepted with flag 2)
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOiJIUzI1NiJ9..AQ") 0 24 0 8191 4096 32 32 8 = -10 ∧
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOiJIUzI1NiJ9..AQ") 0 24 2 8191 4096 32 32 8 = 1 ∧
    -- -11: cap exceeded (max-token, max-hdr, max-pay)
    jwt_checked_jwt_validate_compact_typed ok_tok 0 39 4 8191 10 32 32 8 = -11 ∧
    jwt_checked_jwt_validate_compact_typed ok_tok 0 39 4 8191 4096 5 32 8 = -11 ∧
    jwt_checked_jwt_validate_compact_typed ok_tok 0 39 4 8191 4096 32 5 8 = -11 ∧
    -- -12: invalid JSON header, invalid JSON payload with FLAG-JWT-JSON-PAYLOAD=4
    jwt_checked_jwt_validate_compact_typed (bytesOf "WzFd.eyJzdWIiOiIxIn0.AQ") 0 23 4 8191 4096 32 32 8 = -12 ∧
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOiJIUzI1NiJ9.WzFd.AQ") 0 28 4 8191 4096 32 32 8 = -12 ∧
    -- -13: alg=none even with mask = -1
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOiJub25lIn0.eyJzdWIiOiIxIn0.AQ") 0 38 4 (-1) 4096 32 32 8 = -13 ∧
    -- -14: missing alg
    jwt_checked_jwt_validate_compact_typed (bytesOf "e30.eyJzdWIiOiIxIn0.AQ") 0 22 4 8191 4096 32 32 8 = -14 ∧
    -- -15: non-string alg (`{"alg":1}`)
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOjF9.eyJzdWIiOiIxIn0.AQ") 0 31 4 8191 4096 32 32 8 = -15 ∧
    -- -16: duplicate alg (`{"alg":"HS256","alg":"RS256"}`)
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOiJIUzI1NiIsImFsZyI6IlJTMjU2In0.eyJzdWIiOiIxIn0.AQ") 0 58 4 8191 4096 32 32 8 = -16 ∧
    -- -17: disallowed alg
    jwt_checked_jwt_validate_compact_typed ok_tok 0 39 4 2 4096 32 32 8 = -17 ∧
    -- Valid HS256 returns exact alg-id = 1 via both `-into` and `-compact`
    jwt_checked_jwt_scratch_rc_typed
      (jwt_checked_jwt_validate_into_typed ok_tok 0 39 4 8191 4096 32 32 8 sc) = 1 ∧
    jwt_checked_jwt_validate_compact_typed ok_tok 0 39 4 8191 4096 32 32 8 = 1 := by
  simp -zeta -zetaDelta only
    [jwt_checked_jwt_validate_compact_typed, jwt_checked_jwt_validate_into_typed,
     jwt_checked_validate_decoded_into_typed,
     eval_find_dot_eq, eval_b64url_validate_span_eq, eval_b64url_decode_into_eq,
     eval_validate_json_object_eq, eval_zero_u8_span_eq]
  decide

private theorem dite_elim2 {c : Prop} [Decidable c] {α : Type _} {R : α → α → Prop}
    {t1 t2 : c → α} {e1 e2 : ¬c → α}
    (ht : ∀ h, R (t1 h) (t2 h)) (he : ∀ h, R (e1 h) (e2 h)) : R (dite c t1 e1) (dite c t2 e2) := by
  by_cases h : c <;> simp [h, ht, he]

private theorem scratch_rc_lt1 (s : List Int) (e : Int) (h : aU8VecLenTyped s < 1) :
    jwt_checked_jwt_scratch_rc_typed (jwt_checked_scratch_set_rc_typed s e) = -1 := by
  unfold jwt_checked_jwt_scratch_rc_typed; rw [scratch_set_rc_len]; simp only [h, ↓reduceDIte]

private theorem jwt_validate_into_none_mask_indep (buf sc : List Int)
    (off n flags max_tok max_hdr max_pay max_depth m1 m2 : Int)
    (h : jwt_checked_jwt_scratch_rc_typed
      (jwt_checked_jwt_validate_into_typed buf off n flags m1 max_tok max_hdr max_pay max_depth sc) = -13) :
    jwt_checked_jwt_scratch_rc_typed
      (jwt_checked_jwt_validate_into_typed buf off n flags m2 max_tok max_hdr max_pay max_depth sc) = -13 := by
  let R : List Int → List Int → Prop := fun s1 s2 =>
    jwt_checked_jwt_scratch_rc_typed s1 = -13 → jwt_checked_jwt_scratch_rc_typed s2 = -13
  suffices hR : R (jwt_checked_jwt_validate_into_typed buf off n flags m1 max_tok max_hdr max_pay max_depth sc)
                  (jwt_checked_jwt_validate_into_typed buf off n flags m2 max_tok max_hdr max_pay max_depth sc) from hR h
  unfold jwt_checked_jwt_validate_into_typed
  apply dite_elim2; · intro _; exact id
  intro _
  apply dite_elim2; · intro _; exact id
  intro _
  apply dite_elim2; · intro _; exact id
  intro _
  apply dite_elim2; · intro _; exact id
  intro _
  apply dite_elim2; · intro _; exact id
  intro _
  dsimp only; apply dite_elim2; · intro _; exact id
  intro _
  apply dite_elim2; · intro _; exact id
  intro _
  apply dite_elim2; · intro _; exact id
  intro _
  apply dite_elim2; · intro _; exact id
  intro _
  apply dite_elim2; · intro _; exact id
  intro _
  apply dite_elim2; · intro _; exact id
  intro _
  apply dite_elim2; · intro _; exact id
  intro _
  apply dite_elim2; · intro _; exact id
  intro _
  unfold jwt_checked_validate_decoded_into_typed
  dsimp only; apply dite_elim2; · intro _; exact id
  intro hnn
  have hnn' := hnn
  simp only [Bool.not_eq_true, Bool.or_eq_false_iff, decide_eq_false_iff_not] at hnn'
  intro h13
  let d1 := jwt_checked_jwt_find_dot_typed buf off (off + n)
  let hdr_dlen := jwt_checked_b64url_validate_span_typed buf off d1
  have hhdr_nn : 0 ≤ hdr_dlen := by dsimp only [hdr_dlen, d1]; omega
  let sc1 := jwt_checked_b64url_decode_into_typed buf off d1 sc 1
  let sc2 := jwt_checked_zero_u8_span_typed sc1 1 hdr_dlen hhdr_nn
  have hb1 := json_validate_obj_bounds sc1 1 (1 + hdr_dlen) max_depth true (jwt_checked_flag_set_p_typed flags 8) m1
  dsimp only at hb1
  split at h13
  · by_cases hsc2_len : 1 ≤ aU8VecLenTyped sc2
    · rw [scratch_rc_set_rc sc2 _ hsc2_len hb1.1 (by omega)] at h13
      have h2 := jwt_validate_json_object_none_mask_indep sc1 1 (1 + hdr_dlen) max_depth true
        (jwt_checked_flag_set_p_typed flags 8) m1 m2 h13
      have h2' : jwt_checked_jwt_validate_json_object_typed
          (jwt_checked_b64url_decode_into_typed buf off (jwt_checked_jwt_find_dot_typed buf off (off + n)) sc 1) 1
          (1 + jwt_checked_b64url_validate_span_typed buf off (jwt_checked_jwt_find_dot_typed buf off (off + n)))
          max_depth true (jwt_checked_flag_set_p_typed flags 8) m2 = -13 := h2
      simp only [h2', show (-13 : Int) < 0 by omega, ↓reduceDIte]
      exact scratch_rc_set_rc sc2 (-13) hsc2_len (by omega) (by omega)
    · unfold jwt_checked_jwt_scratch_rc_typed at h13
      rw [scratch_set_rc_len] at h13
      have hlt : aU8VecLenTyped (jwt_checked_zero_u8_span_typed
          (jwt_checked_b64url_decode_into_typed buf off (jwt_checked_jwt_find_dot_typed buf off (off + n)) sc 1) 1
          (jwt_checked_b64url_validate_span_typed buf off (jwt_checked_jwt_find_dot_typed buf off (off + n))) hhdr_nn) < 1 := by
        dsimp only [sc2, sc1, hdr_dlen, d1] at hsc2_len; omega
      simp only [hlt, ↓reduceDIte] at h13; omega
  · rename_i hm1_nn
    have hm1_nn' : ¬ jwt_checked_jwt_validate_json_object_typed sc1 1 (1 + hdr_dlen) max_depth true (jwt_checked_flag_set_p_typed flags 8) m1 < 0 := hm1_nn
    split at h13
    · by_cases hlen : 1 ≤ aU8VecLenTyped sc2
      · rw [scratch_rc_set_rc sc2 _ hlen hb1.1 (by omega)] at h13; omega
      · unfold jwt_checked_jwt_scratch_rc_typed at h13; rw [scratch_set_rc_len] at h13
        have hlt : aU8VecLenTyped (jwt_checked_zero_u8_span_typed
            (jwt_checked_b64url_decode_into_typed buf off (jwt_checked_jwt_find_dot_typed buf off (off + n)) sc 1) 1
            (jwt_checked_b64url_validate_span_typed buf off (jwt_checked_jwt_find_dot_typed buf off (off + n))) hhdr_nn) < 1 := by
          dsimp only [sc2, sc1, hdr_dlen, d1] at hlen; omega
        simp only [hlt, ↓reduceDIte] at h13; omega
    · let d2 := jwt_checked_jwt_find_dot_typed buf (d1 + 1) (off + n)
      let pay_dlen := jwt_checked_b64url_validate_span_typed buf (d1 + 1) d2
      have hpay_nn : 0 ≤ pay_dlen := by dsimp only [pay_dlen, d2, d1]; omega
      let sc3 := jwt_checked_b64url_decode_into_typed buf (d1 + 1) d2 sc2 1
      let sc4 := jwt_checked_zero_u8_span_typed sc3 1 pay_dlen hpay_nn
      have hpay_ne13 : jwt_checked_jwt_validate_json_object_typed sc3 1 (1 + pay_dlen) max_depth false false 0 ≠ -13 := by
        have hl : ∀ (k : Nat) (p0 st dep sb ast : Int) (wa : Bool),
            jwt_checked_json_val_loop_typed sc3 p0 (1 + pay_dlen) st dep sb max_depth false false 0 ast wa (↑k) (by omega) ≠ -13 := by
          intro k; induction k with
          | zero => intro _ _ _ _ _ _; unfold jwt_checked_json_val_loop_typed; simp
          | succ m ih =>
            intro p0 st dep sb ast wa; unfold jwt_checked_json_val_loop_typed
            simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
                       show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
            split
            · unfold jwt_checked_json_finish_alg_typed; simp
            · split
              · omega
              · exact ih _ _ _ _ _ _
        unfold jwt_checked_jwt_validate_json_object_typed
        split
        · omega
        · rename_i h1
          have h1' := h1
          simp only [Bool.not_eq_true, Bool.or_eq_false_iff, decide_eq_false_iff_not] at h1'
          dsimp only
          by_cases hp0 : jwt_checked_skip_ws_typed sc3 1 (1 + pay_dlen) (1 + pay_dlen - 1) (by omega) ≥ 1 + pay_dlen
          · simp only [hp0, ↓reduceDIte]; omega
          · simp only [hp0, ↓reduceDIte]
            split
            · omega
            · have hf : 0 ≤ (1 + pay_dlen) - jwt_checked_skip_ws_typed sc3 1 (1 + pay_dlen) (1 + pay_dlen - 1) (by omega) + 2 := by omega
              obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le hf
              have hne := hl k (jwt_checked_skip_ws_typed sc3 1 (1 + pay_dlen) (1 + pay_dlen - 1) (by omega) + 1) 0 1 0 0 false
              rw [json_val_loop_fuel_congr hk]; exact hne
      have hbp := json_validate_obj_bounds sc3 1 (1 + pay_dlen) max_depth false false 0
      dsimp only at hbp
      split at h13
      · by_cases hlen : 1 ≤ aU8VecLenTyped sc4
        · rw [scratch_rc_set_rc sc4 _ hlen hbp.1 (by omega)] at h13; exact absurd h13 hpay_ne13
        · rw [scratch_rc_lt1 sc4 _ (by omega)] at h13; omega
      · by_cases hlen : 1 ≤ aU8VecLenTyped sc4
        · rw [scratch_rc_set_rc sc4 _ hlen hb1.1 (by omega)] at h13; omega
        · rw [scratch_rc_lt1 sc4 _ (by omega)] at h13; omega

set_option maxRecDepth 4096 in
/-- Universal `alg:none` Impossibility through `jwt-validate-into` and `jwt-validate-compact`
    for EVERY `mask : Int` (even `-1` / all bits set!). -/
theorem jwt_compact_alg_none_impossible (mask : Int) :
    let tok := bytesOf "eyJhbGciOiJub25lIn0.eyJzdWIiOiIxIn0.AQ"
    jwt_checked_jwt_validate_compact_typed tok 0 38 4 mask 4096 1024 1024 8 = -13 := by
  dsimp only
  unfold jwt_checked_jwt_validate_compact_typed
  have h0 : jwt_checked_jwt_scratch_rc_typed
      (jwt_checked_jwt_validate_into_typed (bytesOf "eyJhbGciOiJub25lIn0.eyJzdWIiOiIxIn0.AQ")
        0 38 4 0 4096 1024 1024 8 (jwt_checked_jwt_scratch_new_typed 14)) = -13 := by
    simp -zeta -zetaDelta only
      [jwt_checked_jwt_validate_into_typed, jwt_checked_validate_decoded_into_typed,
       eval_find_dot_eq, eval_b64url_validate_span_eq, eval_b64url_decode_into_eq,
       eval_validate_json_object_eq, eval_zero_u8_span_eq]
    decide
  have hm := jwt_validate_into_none_mask_indep (bytesOf "eyJhbGciOiJub25lIn0.eyJzdWIiOiIxIn0.AQ")
    (jwt_checked_jwt_scratch_new_typed 14) 0 38 4 4096 1024 1024 8 0 mask h0
  have hcond : (if _h : (!jwt_checked_check_span_typed (aU8VecLenTyped (bytesOf "eyJhbGciOiJub25lIn0.eyJzdWIiOiIxIn0.AQ")) 0 38) = true then true
      else if _h : (!jwt_checked_flags_valid_p_typed 4) = true then true
      else if _h : (4096 : Int) < 1 then true
      else if _h : (1024 : Int) < 1 then true
      else if _h : (1024 : Int) < 0 then true
      else if _h : (8 : Int) < 1 then true
      else decide ((8 : Int) > 60)) = false := by decide
  have hd1 : jwt_checked_jwt_find_dot_typed (bytesOf "eyJhbGciOiJub25lIn0.eyJzdWIiOiIxIn0.AQ") 0 38 = 19 := by
    simp only [eval_find_dot_eq]; decide
  have hd2 : jwt_checked_jwt_find_dot_typed (bytesOf "eyJhbGciOiJub25lIn0.eyJzdWIiOiIxIn0.AQ") 20 38 = 35 := by
    simp only [eval_find_dot_eq]; decide
  have hd3 : jwt_checked_jwt_find_dot_typed (bytesOf "eyJhbGciOiJub25lIn0.eyJzdWIiOiIxIn0.AQ") 36 38 = -1 := by
    simp only [eval_find_dot_eq]; decide
  have hhd : jwt_checked_b64url_decoded_len_typed 19 = 14 := by decide
  have hpd : jwt_checked_b64url_decoded_len_typed 15 = 11 := by decide
  have hf4 : jwt_checked_flag_set_p_typed 4 4 = true := by decide
  simp only [hcond, Bool.false_eq_true, show ¬ ((38 : Int) > 4096) by omega,
             show (0 : Int) + 38 = 38 by omega, hd1, show (19 : Int) ≥ 0 by omega,
             show (19 : Int) + 1 = 20 by omega, hd2, show (35 : Int) ≥ 0 by omega,
             show (35 : Int) + 1 = 36 by omega, hd3, show (-1 : Int) < 0 by omega,
             show (19 : Int) - 0 = 19 by omega, show (35 : Int) - 20 = 15 by omega,
             hhd, hpd, hf4, decide_true, decide_false, Bool.and_true, Bool.or_false,
             show ¬ ((14 : Int) < 0) by omega, show ¬ ((11 : Int) < 0) by omega,
             show ¬ ((14 : Int) > 1024) by omega, show ¬ ((11 : Int) > 1024) by omega,
             show ¬ ((11 : Int) > 14) by omega, show ¬ ((14 : Int) > 16777216) by omega,
             ↓reduceDIte]
  exact hm

/-! ## Section 7: Checked Compact Encoder Roundtrip, Exact Field Recovery & RFC 7515 Appendix A.1 -/

set_option maxRecDepth 4096 in
/-- Exact RFC 7515 Appendix A.1 official test vector verification (exact dots + HS256 alg-id = 1 + `jwt-valid? = true`). -/
theorem jwt_rfc7515_appendix_a1_exact :
    let tok := bytesOf "eyJ0eXAiOiJKV1QiLA0KICJhbGciOiJIUzI1NiJ9" ++ [46] ++
               bytesOf "eyJpc3MiOiJqb2UiLA0KICJleHAiOjEzMDA4MTkzODAsDQogImh0dHA6Ly9leGFtcGxlLmNvbS9pc19yb290Ijp0cnVlfQ" ++ [46] ++
               bytesOf "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"
    jwt_checked_jwt_split_compact_typed tok 0 179 = JwtCheckedJwtsplitres.jwt_checked_jwtsplitres 40 135 0 ∧
    jwt_checked_jwt_validate_compact_typed tok 0 179 4 1 4096 64 96 16 = 1 ∧
    jwt_checked_jwt_valid_p_typed tok 0 179 4 1 4096 64 96 16 = true := by
  simp -zeta -zetaDelta only
    [jwt_checked_jwt_valid_p_typed,
     jwt_checked_jwt_split_compact_typed, jwt_checked_jwt_validate_compact_typed,
     jwt_checked_jwt_validate_into_typed, jwt_checked_validate_decoded_into_typed,
     eval_find_dot_eq, eval_b64url_validate_span_eq, eval_b64url_decode_into_eq,
     eval_validate_json_object_eq, eval_zero_u8_span_eq]
  decide

/-- Checked compact encoder error pinning (`-1`, `-5`, `-8`, `-9`, `-10`, `-12`, `-13`, `-14`, `-15`, `-16`, `-17`)
    and wrapper propagation `jwt-encode-compact-check` -> `jwt-encode-compact-into` / `jwt-encode-compact-checked`. -/
theorem jwt_encode_compact_errors_exact :
    let h := jalg "ES256"
    let p := jobj (jkv "sub" (jstr "42"))
    let s := [1, 2, 3, 4]
    jwt_checked_jwt_encode_compact_len_typed (-1) 1 1 = -1 ∧
    jwt_checked_jwt_encode_compact_check_typed h p s 4 8191 0 256 0 = -1 ∧
    jwt_checked_jwt_encode_compact_check_typed h p s 4 8191 61 256 0 = -1 ∧
    jwt_checked_jwt_encode_compact_check_typed [] p s 4 8191 8 256 0 = -8 ∧
    jwt_checked_jwt_encode_compact_check_typed h p [] 4 8191 8 256 0 = -9 ∧
    jwt_checked_jwt_encode_compact_check_typed h [] s 0 8191 8 256 0 = -10 ∧
    jwt_checked_jwt_encode_compact_check_typed h (bytesOf "[1]") s 4 8191 8 256 0 = -12 ∧
    jwt_checked_jwt_encode_compact_check_typed (jalg "none") p s 4 (-1) 8 256 0 = -13 ∧
    jwt_checked_jwt_encode_compact_check_typed (jobj []) p s 4 8191 8 256 0 = -14 ∧
    jwt_checked_jwt_encode_compact_check_typed (jobj (jkv "alg" (bytesOf "1"))) p s 4 8191 8 256 0 = -15 ∧
    jwt_checked_jwt_encode_compact_check_typed (jobj (jkv "alg" (jstr "HS256") ++ [44] ++ jkv "alg" (jstr "HS256"))) p s 4 8191 8 256 0 = -16 ∧
    jwt_checked_jwt_encode_compact_check_typed h p s 4 1 8 256 0 = -17 ∧
    jwt_checked_jwt_encode_compact_check_typed h p s 4 8191 8 5 0 = -5 ∧
    jwt_checked_jwt_encode_compact_checked_typed (jalg "none") p s 4 (-1) 8 =
      ResultResult.result_err (-13) := by
  simp -zeta -zetaDelta only
    [jwt_checked_jwt_encode_compact_checked_typed, jwt_checked_jwt_encode_compact_check_typed,
     jwt_checked_jwt_encode_compact_into_typed, eval_b64url_encode_into_eq,
     eval_validate_json_object_eq]
  decide

set_option maxRecDepth 4096 in
/-- Exact Checked Encoder -> Validator Roundtrip & Full Field Recovery Theorem:
    encoding `(hdr, pay, sig)` with `jwt-encode-compact-into` / `jwt-encode-compact-checked` produces a
    canonical token accepted by `jwt-validate-into` and `jwt-validate-compact` that recovers:
    (1) the exact `alg-id`, (2) the exact dot boundaries `(dot1, dot2)`, and
    (3) the exact decoded header, payload, and signature bytes! -/
theorem jwt_encode_validate_roundtrip_recovery :
    let h := jobj (jkv "alg" (jstr "EdDSA") ++ [44] ++ jkv "typ" (jstr "JWT"))
    let p := jobj (jkv "sub" (jstr "u1") ++ [44] ++ jkv "exp" (bytesOf "1700000000"))
    let s := [10, 20, 30, 40, 50]
    let total := jwt_checked_jwt_encode_compact_len_typed 27 29 5
    let enc := jwt_checked_jwt_encode_compact_into_typed h p s 4 8191 8 (aU8VecMakeTyped total 0) 0
    let sp := jwt_checked_jwt_split_compact_typed enc 0 total
    let eh := jwt_checked_b64url_encoded_len_typed 27
    let ep := jwt_checked_b64url_encoded_len_typed 29
    jwt_checked_jwt_encode_compact_checked_typed h p s 4 8191 8 = ResultResult.result_ok enc ∧
    sp = JwtCheckedJwtsplitres.jwt_checked_jwtsplitres eh (eh + 1 + ep) 0 ∧
    jwt_checked_jwt_validate_compact_typed enc 0 total 4 4096 4096 32 32 8 = 13 ∧
    jwt_checked_jwt_scratch_rc_typed
      (jwt_checked_jwt_validate_into_typed enc 0 total 4 4096 4096 32 32 8 (jwt_checked_jwt_scratch_new_typed 32)) = 13 ∧
    jwt_checked_b64url_decode_checked_typed enc 0 eh = ResultResult.result_ok h ∧
    jwt_checked_b64url_decode_checked_typed enc (eh + 1) (eh + 1 + ep) = ResultResult.result_ok p ∧
    jwt_checked_b64url_decode_checked_typed enc (eh + 1 + ep + 1) total = ResultResult.result_ok s := by
  simp -zeta -zetaDelta only
    [jwt_checked_jwt_encode_compact_checked_typed, jwt_checked_jwt_encode_compact_check_typed,
     jwt_checked_jwt_encode_compact_into_typed, eval_b64url_encode_into_eq,
     jwt_checked_b64url_decode_checked_typed, eval_b64url_decode_into_eq,
     eval_b64url_validate_span_eq,
     jwt_checked_jwt_split_compact_typed, jwt_checked_jwt_validate_compact_typed,
     jwt_checked_jwt_validate_into_typed, jwt_checked_validate_decoded_into_typed,
     eval_find_dot_eq, eval_zero_u8_span_eq, eval_validate_json_object_eq]
  decide

/-! ## Section 7b: Strict Flags Bounds, 61-bit Overflow Guards, Scratch Sizing & RFC 8259 Whitespace -/

/-- Strict RFC 8259 JSON whitespace predicate (`json-ws?`) accepts ONLY SP/HT/LF/CR (`32, 9, 10, 13`),
    rejects VT (`0x0B = 11`) and FF (`0x0C = 12`), and end-to-end JSON header validation rejects VT/FF with `-12`. -/
theorem jwt_json_ws_rfc8259_exact :
    (∀ b, jwt_checked_json_ws_p_typed b = true ↔ b = 32 ∨ b = 9 ∨ b = 10 ∨ b = 13) ∧
    jwt_checked_json_ws_p_typed 11 = false ∧
    jwt_checked_json_ws_p_typed 12 = false ∧
    jwt_checked_jwt_validate_json_object_typed (123 :: 11 :: jkv "alg" (jstr "HS256") ++ [125]) 0 16 8 true false 8191 = -12 ∧
    jwt_checked_jwt_validate_json_object_typed (123 :: 12 :: jkv "alg" (jstr "HS256") ++ [125]) 0 16 8 true false 8191 = -12 := by
  refine ⟨?_, by decide, by decide, ?_, ?_⟩
  · intro b; unfold jwt_checked_json_ws_p_typed
    simp only [Bool.or_eq_true, decide_eq_true_eq]
    constructor <;> intro h <;> omega
  · simp -zeta -zetaDelta only [eval_validate_json_object_eq]; decide
  · simp -zeta -zetaDelta only [eval_validate_json_object_eq]; decide

/-- Strict `flags` bounds (`0..15`): `flags-valid?` is exact, and any out-of-range `flags`
    (including `-1`, `16`, `17`) returns `-1` across `jwt-validate-into`, `jwt-validate-compact`,
    and `jwt-encode-compact-check`. -/
theorem jwt_flags_bounds_exact (buf sc h p s : List Int) (off n mask max_tok max_hdr max_pay md dlen doff : Int) :
    (∀ f, jwt_checked_flags_valid_p_typed f = true ↔ 0 ≤ f ∧ f ≤ 15) ∧
    (∀ f, f < 0 ∨ f > 15 →
      (1 ≤ aU8VecLenTyped sc →
        jwt_checked_jwt_scratch_rc_typed
          (jwt_checked_jwt_validate_into_typed buf off n f mask max_tok max_hdr max_pay md sc) = -1) ∧
      jwt_checked_jwt_validate_compact_typed buf off n f mask max_tok max_hdr max_pay md = -1 ∧
      jwt_checked_jwt_encode_compact_check_typed h p s f mask md dlen doff = -1) ∧
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.") 0 37 (-1) 8191 4096 32 32 8 = -1 ∧
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.") 0 37 17 8191 4096 32 32 8 = -1 ∧
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.AQ") 0 39 16 8191 4096 32 32 8 = -1 := by
  have hfv : ∀ f, jwt_checked_flags_valid_p_typed f = true ↔ 0 ≤ f ∧ f ≤ 15 := by
    intro f; unfold jwt_checked_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
  refine ⟨hfv, ?_, by decide, by decide, by decide⟩
  intro f hout
  have hff : jwt_checked_flags_valid_p_typed f = false := by
    rw [Bool.eq_false_iff]; intro ht; have := (hfv f).1 ht; omega
  have hcond : (if _h : (!jwt_checked_check_span_typed (aU8VecLenTyped buf) off n) = true then true
      else if _h : (!jwt_checked_flags_valid_p_typed f) = true then true
      else if _h : max_tok < 1 then true
      else if _h : max_hdr < 1 then true
      else if _h : max_pay < 0 then true
      else if _h : md < 1 then true
      else decide (md > 60)) = true := by
    by_cases hcs : (!jwt_checked_check_span_typed (aU8VecLenTyped buf) off n) = true
    · simp only [hcs, ↓reduceDIte]
    · simp only [hcs, Bool.false_eq_true, hff, Bool.not_false, ↓reduceDIte]
  refine ⟨?_, ?_, ?_⟩
  · intro hsc1
    unfold jwt_checked_jwt_validate_into_typed
    simp only [hcond, ↓reduceDIte]
    exact scratch_rc_set_rc sc (-1) hsc1 (by omega) (by omega)
  · unfold jwt_checked_jwt_validate_compact_typed
    simp only [hcond, ↓reduceDIte]
  · unfold jwt_checked_jwt_encode_compact_check_typed; dsimp only
    simp only [hff, Bool.not_false, Bool.true_or, ↓reduceDIte]

/-- Exact 61-bit fixnum (`2^60 - 1 = 1152921504606846975`) overflow guards and 16 MiB scratch-limit alignment
    across `jwt-scratch-len`, `jwt-scratch-new`, `b64url-encoded-len`, and `jwt-encode-compact-len`. -/
theorem jwt_size_helpers_61bit_overflow_exact :
    (∀ n, (n < 0 ∨ n > 16777216) → jwt_checked_jwt_scratch_len_typed n = -1) ∧
    (∀ n, 0 ≤ n → n ≤ 16777216 → jwt_checked_jwt_scratch_len_typed n = n + 1) ∧
    aU8VecLenTyped (jwt_checked_jwt_scratch_new_typed 16777216) = 16777217 ∧
    aU8VecLenTyped (jwt_checked_jwt_scratch_new_typed 16777217) = 1 ∧
    jwt_checked_jwt_scratch_len_typed 1152921504606846975 = -1 ∧
    jwt_checked_b64url_encoded_len_typed 864691128455135231 = 1152921504606846975 ∧
    jwt_checked_b64url_encoded_len_typed 864691128455135232 = -1 ∧
    jwt_checked_b64url_encoded_len_typed 1152921504606846975 = -1 ∧
    jwt_checked_jwt_encode_compact_len_typed 576460752303423487 576460752303423487 1 = -1 ∧
    jwt_checked_jwt_encode_compact_len_typed 864691128455135231 0 0 = -1 ∧
    jwt_checked_jwt_encode_compact_len_typed 864691128455135229 0 1 = -1 ∧
    jwt_checked_jwt_encode_compact_len_typed 864691128455135229 0 0 = 1152921504606846974 ∧
    (∀ h p s, jwt_checked_jwt_encode_compact_len_typed h p s ≤ 1152921504606846975) := by
  refine ⟨?_, ?_, ?_, ?_, by decide, by decide, by decide, by decide, by decide, by decide, by decide, by decide, ?_⟩
  · intro n hbad; unfold jwt_checked_jwt_scratch_len_typed
    have ht : ((decide (n < 0)) || (decide (n > 16777216))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
    simp only [ht, ↓reduceDIte]
  · intro n h0 h1; unfold jwt_checked_jwt_scratch_len_typed
    have hf : ((decide (n < 0)) || (decide (n > 16777216))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hf, Bool.false_eq_true, ↓reduceDIte]; omega
  · unfold jwt_checked_jwt_scratch_new_typed
    have ht : ((decide ((16777216 : Int) ≥ 0)) && (decide ((16777216 : Int) ≤ 16777216))) = true := by decide
    simp only [ht, ↓reduceDIte]
    exact u8Len_make 16777217 0 (by omega)
  · unfold jwt_checked_jwt_scratch_new_typed
    have hf : ((decide ((16777217 : Int) ≥ 0)) && (decide ((16777217 : Int) ≤ 16777216))) = false := by decide
    simp only [hf, Bool.false_eq_true, ↓reduceDIte]
    exact u8Len_make 1 0 (by omega)
  · intro h p s; unfold jwt_checked_jwt_encode_compact_len_typed jwt_checked_max_fixnum_typed; dsimp only
    repeat (first | split | omega)

private theorem b64url_validate_span_eq_decoded_len (buf : List Int) (pos end_ : Int)
    (hnn : 0 ≤ jwt_checked_b64url_validate_span_typed buf pos end_) :
    jwt_checked_b64url_validate_span_typed buf pos end_ =
      jwt_checked_b64url_decoded_len_typed (end_ - pos) := by
  unfold jwt_checked_b64url_validate_span_typed at hnn ⊢
  dsimp only at hnn ⊢
  split at hnn
  · omega
  · rename_i h1; simp only [h1, Bool.false_eq_true, ↓reduceDIte]
    split at hnn
    · omega
    · rename_i h2; simp only [h2, Bool.false_eq_true, ↓reduceDIte]
      split at hnn
      · omega
      · rename_i h3; simp only [h3, Bool.false_eq_true, ↓reduceDIte]
        split at hnn
        · rename_i h4; simp only [h4, Bool.false_eq_true, ↓reduceDIte]
          split at hnn
          · omega
          · rename_i h5; simp only [h5, Bool.false_eq_true, ↓reduceDIte]
        · rename_i h4; simp only [h4, Bool.false_eq_true, ↓reduceDIte]
          split at hnn
          · rename_i h5; simp only [h5, Bool.false_eq_true, ↓reduceDIte]
            split at hnn
            · omega
            · rename_i h6; simp only [h6, Bool.false_eq_true, ↓reduceDIte]
          · rename_i h5; simp only [h5, Bool.false_eq_true, ↓reduceDIte]

/-- Universal Cap Monotonicity Theorem for `jwt-validate-compact`:
    for EVERY token buffer `buf[off..off+n)` whose 3 dot-separated segments have decoded header length
    `hdr_dlen ≤ max_hdr` and decoded payload length `pay_dlen ≤ max_pay`, raising `max_hdr` to any
    `max_hdr' ≥ max_hdr` and/or `max_pay` to any `max_pay' ≥ max_pay` (in particular raising `max_pay`
    from `16777216` to `16777217` on a token with `pay_dlen ≤ 16777216`) NEVER changes the returned
    decision of `jwt-validate-compact`. -/
theorem jwt_compact_cap_monotone (buf : List Int) (off n flags mask max_tok max_hdr max_hdr' max_pay max_pay' md : Int)
    (hspan : jwt_checked_check_span_typed (aU8VecLenTyped buf) off n = true)
    (hflags : jwt_checked_flags_valid_p_typed flags = true)
    (htok1 : 1 ≤ max_tok) (htokn : n ≤ max_tok)
    (hhdr1 : 1 ≤ max_hdr) (hhdr_le : max_hdr ≤ max_hdr')
    (hpay0 : 0 ≤ max_pay) (hpay_le : max_pay ≤ max_pay')
    (hmd1 : 1 ≤ md) (hmd60 : md ≤ 60)
    (hd1 : 0 ≤ jwt_checked_jwt_find_dot_typed buf off (off + n))
    (hd2 : 0 ≤ jwt_checked_jwt_find_dot_typed buf (jwt_checked_jwt_find_dot_typed buf off (off + n) + 1) (off + n))
    (hd3 : jwt_checked_jwt_find_dot_typed buf
      (jwt_checked_jwt_find_dot_typed buf (jwt_checked_jwt_find_dot_typed buf off (off + n) + 1) (off + n) + 1) (off + n) < 0)
    (hhdr_nn : 0 ≤ jwt_checked_b64url_decoded_len_typed (jwt_checked_jwt_find_dot_typed buf off (off + n) - off))
    (hhdr_cap : jwt_checked_b64url_decoded_len_typed (jwt_checked_jwt_find_dot_typed buf off (off + n) - off) ≤ max_hdr)
    (hpay_nn : 0 ≤ jwt_checked_b64url_decoded_len_typed
      (jwt_checked_jwt_find_dot_typed buf (jwt_checked_jwt_find_dot_typed buf off (off + n) + 1) (off + n) -
        (jwt_checked_jwt_find_dot_typed buf off (off + n) + 1)))
    (hpay_cap : jwt_checked_b64url_decoded_len_typed
      (jwt_checked_jwt_find_dot_typed buf (jwt_checked_jwt_find_dot_typed buf off (off + n) + 1) (off + n) -
        (jwt_checked_jwt_find_dot_typed buf off (off + n) + 1)) ≤ max_pay) :
    jwt_checked_jwt_validate_compact_typed buf off n flags mask max_tok max_hdr max_pay md =
      jwt_checked_jwt_validate_compact_typed buf off n flags mask max_tok max_hdr' max_pay' md := by
  have hcond1 : (if _h : (!jwt_checked_check_span_typed (aU8VecLenTyped buf) off n) = true then true
      else if _h : (!jwt_checked_flags_valid_p_typed flags) = true then true
      else if _h : max_tok < 1 then true
      else if _h : max_hdr < 1 then true
      else if _h : max_pay < 0 then true
      else if _h : md < 1 then true
      else decide (md > 60)) = false := by
    simp only [hspan, hflags, Bool.not_true, Bool.false_eq_true, show ¬ (max_tok < 1) by omega,
               show ¬ (max_hdr < 1) by omega, show ¬ (max_pay < 0) by omega,
               show ¬ (md < 1) by omega, show ¬ (md > 60) by omega, decide_false, ↓reduceDIte]
  have hcond2 : (if _h : (!jwt_checked_check_span_typed (aU8VecLenTyped buf) off n) = true then true
      else if _h : (!jwt_checked_flags_valid_p_typed flags) = true then true
      else if _h : max_tok < 1 then true
      else if _h : max_hdr' < 1 then true
      else if _h : max_pay' < 0 then true
      else if _h : md < 1 then true
      else decide (md > 60)) = false := by
    simp only [hspan, hflags, Bool.not_true, Bool.false_eq_true, show ¬ (max_tok < 1) by omega,
               show ¬ (max_hdr' < 1) by omega, show ¬ (max_pay' < 0) by omega,
               show ¬ (md < 1) by omega, show ¬ (md > 60) by omega, decide_false, ↓reduceDIte]
  unfold jwt_checked_jwt_validate_compact_typed
  simp only [hcond1, hcond2, Bool.false_eq_true, show ¬ (n > max_tok) by omega, ↓reduceDIte]
  generalize heq1 : jwt_checked_jwt_find_dot_typed buf off (off + n) = d1 at hd1 hd2 hd3 hhdr_nn hhdr_cap hpay_nn hpay_cap ⊢
  have hd1g : d1 ≥ 0 := by omega
  simp only [hd1g, ↓reduceDIte]
  generalize heq2 : jwt_checked_jwt_find_dot_typed buf (d1 + 1) (off + n) = d2 at hd2 hd3 hpay_nn hpay_cap ⊢
  have hd2g : d2 ≥ 0 := by omega
  simp only [hd2g, ↓reduceDIte]
  generalize heq3 : jwt_checked_jwt_find_dot_typed buf (d2 + 1) (off + n) = d3 at hd3 ⊢
  simp only [hd1g, hd2g, hd3, decide_true, Bool.and_true, ↓reduceDIte]
  generalize hhd_eq : jwt_checked_b64url_decoded_len_typed (d1 - off) = hd at hhdr_nn hhdr_cap ⊢
  generalize hpd_eq : jwt_checked_b64url_decoded_len_typed (d2 - (d1 + 1)) = pd at hpay_nn hpay_cap ⊢
  have hno1 : ((((decide (hd < 0)) || (decide (pd < 0))) || (decide (hd > max_hdr))) || (decide (pd > max_pay))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hno2 : ((((decide (hd < 0)) || (decide (pd < 0))) || (decide (hd > max_hdr'))) || (decide (pd > max_pay'))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [hno1, hno2, Bool.false_eq_true, ↓reduceDIte]
  generalize (if _h : jwt_checked_flag_set_p_typed flags 4 = true then (if _h : pd > hd then pd else hd) else hd) = nd
  split
  · rfl
  · congr 1
    unfold jwt_checked_jwt_validate_into_typed
    simp only [hcond1, hcond2, Bool.false_eq_true, show ¬ (n > max_tok) by omega,
               heq1, show ¬ (d1 < 0) by omega, heq2, show ¬ (d2 < 0) by omega,
               heq3, show ¬ (d3 ≥ 0) by omega, ↓reduceDIte]
    by_cases h_hl : d1 - off = 0
    · simp only [h_hl, ↓reduceDIte]
    simp only [h_hl, ↓reduceDIte]
    by_cases h_sl : (if _h : off + n - (d2 + 1) = 0 then !jwt_checked_flag_set_p_typed flags 1 else false) = true
    · simp only [h_sl, ↓reduceDIte]
    simp only [h_sl, ↓reduceDIte]
    by_cases h_pl : (if _h : d2 - (d1 + 1) = 0 then !jwt_checked_flag_set_p_typed flags 2 else false) = true
    · simp only [h_pl, ↓reduceDIte]
    simp only [h_pl, ↓reduceDIte]
    by_cases h_hs : jwt_checked_b64url_validate_span_typed buf off d1 < 0
    · simp only [h_hs, ↓reduceDIte]
    simp only [h_hs, ↓reduceDIte]
    have h_hs_eq : jwt_checked_b64url_validate_span_typed buf off d1 = hd := by
      rw [b64url_validate_span_eq_decoded_len buf off d1 (by omega), hhd_eq]
    by_cases h_ps : jwt_checked_b64url_validate_span_typed buf (d1 + 1) d2 < 0
    · simp only [h_ps, ↓reduceDIte]
    simp only [h_ps, ↓reduceDIte]
    have h_ps_eq : jwt_checked_b64url_validate_span_typed buf (d1 + 1) d2 = pd := by
      rw [b64url_validate_span_eq_decoded_len buf (d1 + 1) d2 (by omega), hpd_eq]
    by_cases h_ss : jwt_checked_b64url_validate_span_typed buf (d2 + 1) (off + n) < 0
    · simp only [h_ss, ↓reduceDIte]
    simp only [h_ss, ↓reduceDIte]
    have hcap1 : ((decide (jwt_checked_b64url_validate_span_typed buf off d1 > max_hdr)) ||
                  (decide (jwt_checked_b64url_validate_span_typed buf (d1 + 1) d2 > max_pay))) = false := by
      rw [h_hs_eq, h_ps_eq]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hcap2 : ((decide (jwt_checked_b64url_validate_span_typed buf off d1 > max_hdr')) ||
                  (decide (jwt_checked_b64url_validate_span_typed buf (d1 + 1) d2 > max_pay'))) = false := by
      rw [h_hs_eq, h_ps_eq]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hcap1, hcap2, Bool.false_eq_true, ↓reduceDIte]

set_option maxRecDepth 4096 in
/-- Exact `jwt-validate-compact` segment-based scratch-sizing policy:
    (1) when `pay_dlen = 16777217` (> 16 MiB) and `hdr_dlen = 15`:
        - with `flags = 0` (`FLAG-JWT-JSON-PAYLOAD` unset), `pay_dlen` does NOT inflate scratch sizing
          so validation delegates to `jwt-validate-into` with 16 B scratch (returning `-2` on bad header b64url, NOT `-11`),
        - with `flags = 4` (`FLAG-JWT-JSON-PAYLOAD` set) and `max_pay = 20000000`, `need_dec = 16777217 > 16777216`
          cleanly returns `-11`,
    (2) exact 16 MiB boundary (`pay_dlen = 16777216`, Sol M1):
        with `flags = 4`, BOTH `max_pay = 16777216` AND `max_pay = 16777217` allocate 16 MiB + 1 B scratch
        and delegate to `jwt-validate-into` (returning `-2` on bad header b64url, NEVER spuriously `-11`),
    (3) huge signature (`n = 22400037`, `hdr_dlen = 15`, `pay_dlen = 11`, Opus L1):
        with `max_hdr = max_pay = 20000000` under BOTH `flags = 0` and `flags = 4`, allocates only 16 B scratch
        and delegates to `jwt-validate-into` (NEVER spuriously `-11`),
    (4) valid tokens pass identically under `max_pay = 16777216` and `max_pay = 16777217` for `flags = 0` and `4`. -/
theorem jwt_compact_scratch_sizing_exact :
    (∀ buf : List Int, aU8VecLenTyped buf = 22369648 →
      jwt_checked_jwt_find_dot_typed buf 0 22369648 = 20 →
      jwt_checked_jwt_find_dot_typed buf 21 22369648 = 22369644 →
      jwt_checked_jwt_find_dot_typed buf 22369645 22369648 = -1 →
      jwt_checked_b64url_validate_span_typed buf 0 20 = -2 →
      jwt_checked_jwt_validate_compact_typed buf 0 22369648 0 1 22369648 128 20000000 8 = -2 ∧
      jwt_checked_jwt_validate_compact_typed buf 0 22369648 4 1 22369648 128 20000000 8 = -11) ∧
    (∀ buf : List Int, aU8VecLenTyped buf = 22369646 →
      jwt_checked_jwt_find_dot_typed buf 0 22369646 = 20 →
      jwt_checked_jwt_find_dot_typed buf 21 22369646 = 22369643 →
      jwt_checked_jwt_find_dot_typed buf 22369644 22369646 = -1 →
      jwt_checked_b64url_validate_span_typed buf 0 20 = -2 →
      jwt_checked_jwt_validate_compact_typed buf 0 22369646 4 1 22369646 128 16777216 8 = -2 ∧
      jwt_checked_jwt_validate_compact_typed buf 0 22369646 4 1 22369646 128 16777217 8 = -2) ∧
    (∀ buf : List Int, aU8VecLenTyped buf = 22400037 →
      jwt_checked_jwt_find_dot_typed buf 0 22400037 = 20 →
      jwt_checked_jwt_find_dot_typed buf 21 22400037 = 36 →
      jwt_checked_jwt_find_dot_typed buf 37 22400037 = -1 →
      jwt_checked_b64url_validate_span_typed buf 0 20 = -2 →
      jwt_checked_jwt_validate_compact_typed buf 0 22400037 0 1 22400037 20000000 20000000 8 = -2 ∧
      jwt_checked_jwt_validate_compact_typed buf 0 22400037 4 1 22400037 20000000 20000000 8 = -2) ∧
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.AQ") 0 39 0 1 20000000 128 16777216 8 = 1 ∧
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.AQ") 0 39 0 1 20000000 128 16777217 8 = 1 ∧
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.AQ") 0 39 4 1 20000000 128 16777216 8 = 1 ∧
    jwt_checked_jwt_validate_compact_typed (bytesOf "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.AQ") 0 39 4 1 20000000 128 16777217 8 = 1 := by
  have hhd20 : jwt_checked_b64url_decoded_len_typed 20 = 15 := by decide
  have hpd_16m1 : jwt_checked_b64url_decoded_len_typed 22369623 = 16777217 := by decide
  have hpd_16m : jwt_checked_b64url_decoded_len_typed 22369622 = 16777216 := by decide
  have hpd_15 : jwt_checked_b64url_decoded_len_typed 15 = 11 := by decide
  have hf0 : jwt_checked_flags_valid_p_typed 0 = true := by decide
  have hf4 : jwt_checked_flags_valid_p_typed 4 = true := by decide
  have hfs04 : jwt_checked_flag_set_p_typed 0 4 = false := by decide
  have hfs44 : jwt_checked_flag_set_p_typed 4 4 = true := by decide
  have hsc15 : 1 ≤ aU8VecLenTyped (jwt_checked_jwt_scratch_new_typed 15) := by
    unfold jwt_checked_jwt_scratch_new_typed
    rw [show ((decide ((15 : Int) ≥ 0)) && (decide ((15 : Int) ≤ 16777216))) = true by decide]
    simp only [↓reduceDIte]; rw [u8Len_make (1 + 15) 0 (by omega)]; omega
  have hsc16m : 1 ≤ aU8VecLenTyped (jwt_checked_jwt_scratch_new_typed 16777216) := by
    rw [jwt_size_helpers_61bit_overflow_exact.2.2.1]; omega
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro buf hlen hd1 hd2 hd3 hbad
    have hcs : jwt_checked_check_span_typed (aU8VecLenTyped buf) 0 22369648 = true := by
      rw [hlen, check_span_iff]; omega
    constructor
    · unfold jwt_checked_jwt_validate_compact_typed
      simp only [hcs, hf0, hfs04, Bool.not_true, Bool.false_eq_true,
                 show ¬ ((22369648 : Int) < 1) by omega, show ¬ ((128 : Int) < 1) by omega,
                 show ¬ ((20000000 : Int) < 0) by omega, show ¬ ((8 : Int) < 1) by omega,
                 show ¬ ((8 : Int) > 60) by omega, show ¬ ((22369648 : Int) > 22369648) by omega,
                 show (0 : Int) + 22369648 = 22369648 by omega, hd1, show (20 : Int) ≥ 0 by omega,
                 show (20 : Int) + 1 = 21 by omega, hd2, show (22369644 : Int) ≥ 0 by omega,
                 show (22369644 : Int) + 1 = 22369645 by omega, hd3, show (-1 : Int) < 0 by omega,
                 show (20 : Int) - 0 = 20 by omega, show (22369644 : Int) - 21 = 22369623 by omega,
                 hhd20, hpd_16m1, decide_true, decide_false, Bool.and_true, Bool.or_false,
                 show ¬ ((15 : Int) < 0) by omega, show ¬ ((16777217 : Int) < 0) by omega,
                 show ¬ ((15 : Int) > 128) by omega, show ¬ ((16777217 : Int) > 20000000) by omega,
                 show ¬ ((15 : Int) > 16777216) by omega, ↓reduceDIte]
      unfold jwt_checked_jwt_validate_into_typed
      simp only [hcs, hf0, Bool.not_true, Bool.false_eq_true,
                 show ¬ ((22369648 : Int) < 1) by omega, show ¬ ((128 : Int) < 1) by omega,
                 show ¬ ((20000000 : Int) < 0) by omega, show ¬ ((8 : Int) < 1) by omega,
                 show ¬ ((8 : Int) > 60) by omega, show ¬ ((22369648 : Int) > 22369648) by omega,
                 show (0 : Int) + 22369648 = 22369648 by omega, hd1, show ¬ ((20 : Int) < 0) by omega,
                 show (20 : Int) + 1 = 21 by omega, hd2, show ¬ ((22369644 : Int) < 0) by omega,
                 show (22369644 : Int) + 1 = 22369645 by omega, hd3, show ¬ ((-1 : Int) ≥ 0) by omega,
                 show (20 : Int) - 0 = 20 by omega, show (22369644 : Int) - 21 = 22369623 by omega,
                 show (22369648 : Int) - 22369645 = 3 by omega,
                 show ¬ ((20 : Int) = 0) by omega, show ¬ ((3 : Int) = 0) by omega,
                 show ¬ ((22369623 : Int) = 0) by omega, hbad, show (-2 : Int) < 0 by omega,
                 decide_false, ↓reduceDIte]
      exact scratch_rc_set_rc (jwt_checked_jwt_scratch_new_typed 15) (-2) hsc15 (by omega) (by omega)
    · unfold jwt_checked_jwt_validate_compact_typed
      simp only [hcs, hf4, hfs44, Bool.not_true, Bool.false_eq_true,
                 show ¬ ((22369648 : Int) < 1) by omega, show ¬ ((128 : Int) < 1) by omega,
                 show ¬ ((20000000 : Int) < 0) by omega, show ¬ ((8 : Int) < 1) by omega,
                 show ¬ ((8 : Int) > 60) by omega, show ¬ ((22369648 : Int) > 22369648) by omega,
                 show (0 : Int) + 22369648 = 22369648 by omega, hd1, show (20 : Int) ≥ 0 by omega,
                 show (20 : Int) + 1 = 21 by omega, hd2, show (22369644 : Int) ≥ 0 by omega,
                 show (22369644 : Int) + 1 = 22369645 by omega, hd3, show (-1 : Int) < 0 by omega,
                 show (20 : Int) - 0 = 20 by omega, show (22369644 : Int) - 21 = 22369623 by omega,
                 hhd20, hpd_16m1, decide_true, decide_false, Bool.and_true, Bool.or_false,
                 show ¬ ((15 : Int) < 0) by omega, show ¬ ((16777217 : Int) < 0) by omega,
                 show ¬ ((15 : Int) > 128) by omega, show ¬ ((16777217 : Int) > 20000000) by omega,
                 show ((16777217 : Int) > 15) by omega, show ((16777217 : Int) > 16777216) by omega,
                 ↓reduceDIte]
  · intro buf hlen hd1 hd2 hd3 hbad
    have hcs : jwt_checked_check_span_typed (aU8VecLenTyped buf) 0 22369646 = true := by
      rw [hlen, check_span_iff]; omega
    have h16m : jwt_checked_jwt_validate_compact_typed buf 0 22369646 4 1 22369646 128 16777216 8 = -2 := by
      unfold jwt_checked_jwt_validate_compact_typed
      simp only [hcs, hf4, hfs44, Bool.not_true, Bool.false_eq_true,
                 show ¬ ((22369646 : Int) < 1) by omega, show ¬ ((128 : Int) < 1) by omega,
                 show ¬ ((16777216 : Int) < 0) by omega, show ¬ ((8 : Int) < 1) by omega,
                 show ¬ ((8 : Int) > 60) by omega, show ¬ ((22369646 : Int) > 22369646) by omega,
                 show (0 : Int) + 22369646 = 22369646 by omega, hd1, show (20 : Int) ≥ 0 by omega,
                 show (20 : Int) + 1 = 21 by omega, hd2, show (22369643 : Int) ≥ 0 by omega,
                 show (22369643 : Int) + 1 = 22369644 by omega, hd3, show (-1 : Int) < 0 by omega,
                 show (20 : Int) - 0 = 20 by omega, show (22369643 : Int) - 21 = 22369622 by omega,
                 hhd20, hpd_16m, decide_true, decide_false, Bool.and_true, Bool.or_false,
                 show ¬ ((15 : Int) < 0) by omega, show ¬ ((16777216 : Int) < 0) by omega,
                 show ¬ ((15 : Int) > 128) by omega, show ¬ ((16777216 : Int) > 16777216) by omega,
                 show ((16777216 : Int) > 15) by omega, show ¬ ((16777216 : Int) > 16777216) by omega,
                 ↓reduceDIte]
      unfold jwt_checked_jwt_validate_into_typed
      simp only [hcs, hf4, Bool.not_true, Bool.false_eq_true,
                 show ¬ ((22369646 : Int) < 1) by omega, show ¬ ((128 : Int) < 1) by omega,
                 show ¬ ((16777216 : Int) < 0) by omega, show ¬ ((8 : Int) < 1) by omega,
                 show ¬ ((8 : Int) > 60) by omega, show ¬ ((22369646 : Int) > 22369646) by omega,
                 show (0 : Int) + 22369646 = 22369646 by omega, hd1, show ¬ ((20 : Int) < 0) by omega,
                 show (20 : Int) + 1 = 21 by omega, hd2, show ¬ ((22369643 : Int) < 0) by omega,
                 show (22369643 : Int) + 1 = 22369644 by omega, hd3, show ¬ ((-1 : Int) ≥ 0) by omega,
                 show (20 : Int) - 0 = 20 by omega, show (22369643 : Int) - 21 = 22369622 by omega,
                 show (22369646 : Int) - 22369644 = 2 by omega,
                 show ¬ ((20 : Int) = 0) by omega, show ¬ ((2 : Int) = 0) by omega,
                 show ¬ ((22369622 : Int) = 0) by omega, hbad, show (-2 : Int) < 0 by omega,
                 decide_false, ↓reduceDIte]
      exact scratch_rc_set_rc (jwt_checked_jwt_scratch_new_typed 16777216) (-2) hsc16m (by omega) (by omega)
    have hmono := jwt_compact_cap_monotone buf 0 22369646 4 1 22369646 128 128 16777216 16777217 8
      hcs hf4 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
      (by rw [show (0 : Int) + 22369646 = 22369646 by omega, hd1]; omega)
      (by rw [show (0 : Int) + 22369646 = 22369646 by omega, hd1, show (20 : Int) + 1 = 21 by omega, hd2]; omega)
      (by rw [show (0 : Int) + 22369646 = 22369646 by omega, hd1, show (20 : Int) + 1 = 21 by omega, hd2, show (22369643 : Int) + 1 = 22369644 by omega, hd3]; omega)
      (by rw [show (0 : Int) + 22369646 = 22369646 by omega, hd1, show (20 : Int) - 0 = 20 by omega, hhd20]; omega)
      (by rw [show (0 : Int) + 22369646 = 22369646 by omega, hd1, show (20 : Int) - 0 = 20 by omega, hhd20]; omega)
      (by rw [show (0 : Int) + 22369646 = 22369646 by omega, hd1, show (20 : Int) + 1 = 21 by omega, hd2, show (22369643 : Int) - 21 = 22369622 by omega, hpd_16m]; omega)
      (by rw [show (0 : Int) + 22369646 = 22369646 by omega, hd1, show (20 : Int) + 1 = 21 by omega, hd2, show (22369643 : Int) - 21 = 22369622 by omega, hpd_16m]; omega)
    exact ⟨h16m, hmono.symm.trans h16m⟩
  · intro buf hlen hd1 hd2 hd3 hbad
    have hcs : jwt_checked_check_span_typed (aU8VecLenTyped buf) 0 22400037 = true := by
      rw [hlen, check_span_iff]; omega
    constructor
    · unfold jwt_checked_jwt_validate_compact_typed
      simp only [hcs, hf0, hfs04, Bool.not_true, Bool.false_eq_true,
                 show ¬ ((22400037 : Int) < 1) by omega, show ¬ ((20000000 : Int) < 1) by omega,
                 show ¬ ((20000000 : Int) < 0) by omega, show ¬ ((8 : Int) < 1) by omega,
                 show ¬ ((8 : Int) > 60) by omega, show ¬ ((22400037 : Int) > 22400037) by omega,
                 show (0 : Int) + 22400037 = 22400037 by omega, hd1, show (20 : Int) ≥ 0 by omega,
                 show (20 : Int) + 1 = 21 by omega, hd2, show (36 : Int) ≥ 0 by omega,
                 show (36 : Int) + 1 = 37 by omega, hd3, show (-1 : Int) < 0 by omega,
                 show (20 : Int) - 0 = 20 by omega, show (36 : Int) - 21 = 15 by omega,
                 hhd20, hpd_15, decide_true, decide_false, Bool.and_true, Bool.or_false,
                 show ¬ ((15 : Int) < 0) by omega, show ¬ ((11 : Int) < 0) by omega,
                 show ¬ ((15 : Int) > 20000000) by omega, show ¬ ((11 : Int) > 20000000) by omega,
                 show ¬ ((15 : Int) > 16777216) by omega, ↓reduceDIte]
      unfold jwt_checked_jwt_validate_into_typed
      simp only [hcs, hf0, Bool.not_true, Bool.false_eq_true,
                 show ¬ ((22400037 : Int) < 1) by omega, show ¬ ((20000000 : Int) < 1) by omega,
                 show ¬ ((20000000 : Int) < 0) by omega, show ¬ ((8 : Int) < 1) by omega,
                 show ¬ ((8 : Int) > 60) by omega, show ¬ ((22400037 : Int) > 22400037) by omega,
                 show (0 : Int) + 22400037 = 22400037 by omega, hd1, show ¬ ((20 : Int) < 0) by omega,
                 show (20 : Int) + 1 = 21 by omega, hd2, show ¬ ((36 : Int) < 0) by omega,
                 show (36 : Int) + 1 = 37 by omega, hd3, show ¬ ((-1 : Int) ≥ 0) by omega,
                 show (20 : Int) - 0 = 20 by omega, show (36 : Int) - 21 = 15 by omega,
                 show (22400037 : Int) - 37 = 22400000 by omega,
                 show ¬ ((20 : Int) = 0) by omega, show ¬ ((22400000 : Int) = 0) by omega,
                 show ¬ ((15 : Int) = 0) by omega, hbad, show (-2 : Int) < 0 by omega,
                 decide_false, ↓reduceDIte]
      exact scratch_rc_set_rc (jwt_checked_jwt_scratch_new_typed 15) (-2) hsc15 (by omega) (by omega)
    · unfold jwt_checked_jwt_validate_compact_typed
      simp only [hcs, hf4, hfs44, Bool.not_true, Bool.false_eq_true,
                 show ¬ ((22400037 : Int) < 1) by omega, show ¬ ((20000000 : Int) < 1) by omega,
                 show ¬ ((20000000 : Int) < 0) by omega, show ¬ ((8 : Int) < 1) by omega,
                 show ¬ ((8 : Int) > 60) by omega, show ¬ ((22400037 : Int) > 22400037) by omega,
                 show (0 : Int) + 22400037 = 22400037 by omega, hd1, show (20 : Int) ≥ 0 by omega,
                 show (20 : Int) + 1 = 21 by omega, hd2, show (36 : Int) ≥ 0 by omega,
                 show (36 : Int) + 1 = 37 by omega, hd3, show (-1 : Int) < 0 by omega,
                 show (20 : Int) - 0 = 20 by omega, show (36 : Int) - 21 = 15 by omega,
                 hhd20, hpd_15, decide_true, decide_false, Bool.and_true, Bool.or_false,
                 show ¬ ((15 : Int) < 0) by omega, show ¬ ((11 : Int) < 0) by omega,
                 show ¬ ((15 : Int) > 20000000) by omega, show ¬ ((11 : Int) > 20000000) by omega,
                 show ¬ ((11 : Int) > 15) by omega, show ¬ ((15 : Int) > 16777216) by omega,
                 ↓reduceDIte]
      unfold jwt_checked_jwt_validate_into_typed
      simp only [hcs, hf4, Bool.not_true, Bool.false_eq_true,
                 show ¬ ((22400037 : Int) < 1) by omega, show ¬ ((20000000 : Int) < 1) by omega,
                 show ¬ ((20000000 : Int) < 0) by omega, show ¬ ((8 : Int) < 1) by omega,
                 show ¬ ((8 : Int) > 60) by omega, show ¬ ((22400037 : Int) > 22400037) by omega,
                 show (0 : Int) + 22400037 = 22400037 by omega, hd1, show ¬ ((20 : Int) < 0) by omega,
                 show (20 : Int) + 1 = 21 by omega, hd2, show ¬ ((36 : Int) < 0) by omega,
                 show (36 : Int) + 1 = 37 by omega, hd3, show ¬ ((-1 : Int) ≥ 0) by omega,
                 show (20 : Int) - 0 = 20 by omega, show (36 : Int) - 21 = 15 by omega,
                 show (22400037 : Int) - 37 = 22400000 by omega,
                 show ¬ ((20 : Int) = 0) by omega, show ¬ ((22400000 : Int) = 0) by omega,
                 show ¬ ((15 : Int) = 0) by omega, hbad, show (-2 : Int) < 0 by omega,
                 decide_false, ↓reduceDIte]
      exact scratch_rc_set_rc (jwt_checked_jwt_scratch_new_typed 15) (-2) hsc15 (by omega) (by omega)
  · simp -zeta -zetaDelta only
      [jwt_checked_jwt_validate_compact_typed, jwt_checked_jwt_validate_into_typed,
       jwt_checked_validate_decoded_into_typed,
       eval_find_dot_eq, eval_b64url_validate_span_eq, eval_b64url_decode_into_eq,
       eval_validate_json_object_eq, eval_zero_u8_span_eq]
    decide
  · simp -zeta -zetaDelta only
      [jwt_checked_jwt_validate_compact_typed, jwt_checked_jwt_validate_into_typed,
       jwt_checked_validate_decoded_into_typed,
       eval_find_dot_eq, eval_b64url_validate_span_eq, eval_b64url_decode_into_eq,
       eval_validate_json_object_eq, eval_zero_u8_span_eq]
    decide
  · simp -zeta -zetaDelta only
      [jwt_checked_jwt_validate_compact_typed, jwt_checked_jwt_validate_into_typed,
       jwt_checked_validate_decoded_into_typed,
       eval_find_dot_eq, eval_b64url_validate_span_eq, eval_b64url_decode_into_eq,
       eval_validate_json_object_eq, eval_zero_u8_span_eq]
    decide
  · simp -zeta -zetaDelta only
      [jwt_checked_jwt_validate_compact_typed, jwt_checked_jwt_validate_into_typed,
       jwt_checked_validate_decoded_into_typed,
       eval_find_dot_eq, eval_b64url_validate_span_eq, eval_b64url_decode_into_eq,
       eval_validate_json_object_eq, eval_zero_u8_span_eq]
    decide

/-! ## Section 8: Complete Axiom Audit (100% of Public Theorems) -/

#print axioms jwt_scratch_new_clean
#print axioms b64url_char_val_exact
#print axioms b64url_char_val_rejects_illegal
#print axioms b64url_val_char_bijection
#print axioms b64url_decoded_len_exact
#print axioms b64url_encoded_len_exact
#print axioms b64url_validate_span_sound
#print axioms b64url_non_malleability
#print axioms b64url_decode_error_propagation
#print axioms b64url_encode_error_propagation
#print axioms b64url_encode_decode_inverse
#print axioms jwt_alg_mask_exact
#print axioms jwt_alg_allowed_out_of_range_false
#print axioms jwt_alg_allowed_bit_exact
#print axioms jwt_finish_alg_none_impossible
#print axioms jwt_validate_json_object_none_mask_indep
#print axioms json_str_tag_none_all_cases
#print axioms jwt_alg_none_json_impossible
#print axioms jwt_alg_none_escaped_impossible
#print axioms jwt_json_alg_errors_exact
#print axioms jwt_json_all_13_algs_exact
#print axioms jwt_json_rfc8259_strict_exact
#print axioms jwt_utf8_rfc3629_exact
#print axioms jwt_split_compact_exact
#print axioms jwt_validate_into_preserves_clean_scratch
#print axioms jwt_validate_into_sound
#print axioms jwt_wrapper_propagation
#print axioms jwt_all_17_error_codes_pinned
#print axioms jwt_compact_alg_none_impossible
#print axioms jwt_rfc7515_appendix_a1_exact
#print axioms jwt_encode_compact_errors_exact
#print axioms jwt_encode_validate_roundtrip_recovery
#print axioms jwt_json_ws_rfc8259_exact
#print axioms jwt_flags_bounds_exact
#print axioms jwt_size_helpers_61bit_overflow_exact
#print axioms jwt_compact_cap_monotone
#print axioms jwt_compact_scratch_sizing_exact

end JwtCheckedProof
