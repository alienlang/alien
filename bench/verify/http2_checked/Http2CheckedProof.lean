/-
  Http2CheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 sorryAx)
  formal proofs for `lib/http2_checked.aln` (RFC 9113 HTTP/2 checked wire validator,
  continuation state machine, and 6 canonical frame encoders: 4 Result-returning
  checked + 2 infallible u8-vec constructors), extracted directly into
  `Http2CheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import Http2CheckedExtracted

namespace Http2CheckedProof
open AlienPrelude Http2CheckedExtracted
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

private theorem check_span_iff (blen pos n : Int) :
    http2_checked_check_span_typed blen pos n = true ↔
      0 ≤ blen ∧ 0 ≤ pos ∧ pos ≤ blen ∧ 0 ≤ n ∧ n ≤ blen - pos := by
  unfold http2_checked_check_span_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  constructor <;> intro h <;> omega

private theorem get_u8_eq (xs : List Int) (i : Int) (h0 : 0 ≤ i) (h1 : i < aU8VecLenTyped xs) :
    http2_checked_get_u8_typed xs i = aU8VecRefTyped xs i := by
  unfold http2_checked_get_u8_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem get_u8_bounds (xs : List Int) (i : Int) :
    0 ≤ http2_checked_get_u8_typed xs i ∧ http2_checked_get_u8_typed xs i ≤ 255 := by
  unfold http2_checked_get_u8_typed; split
  · exact u8Ref_bounds xs i
  · omega

private theorem put_u8_eq (xs : List Int) (wp b : Int) (h0 : 0 ≤ wp)
    (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    http2_checked_put_u8_typed xs wp b = aU8VecSetTyped xs wp b := by
  unfold http2_checked_put_u8_typed
  simp only [show ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped xs))) && (decide (b ≥ 0))) &&
                   (decide (b ≤ 255))) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
             ↓reduceDIte]

/-! ## Section 2: Independent Textbook RFC 9113 Specifications -/

/-- Textbook RFC 9113 Section 3.4 24-byte HTTP/2 client connection preface `"PRI * HTTP/2.0\r\n\r\nSM\r\n\r\n"`. -/
def rfc9113PrefaceBytes : List Int :=
  [80, 82, 73, 32, 42, 32, 72, 84, 84, 80, 47, 50, 46, 48, 13, 10, 13, 10, 83, 77, 13, 10, 13, 10]

/-- Textbook big-endian 16-bit decoder directly on `aU8VecRefTyped`. -/
def be16 (buf : List Int) (pos : Int) : Int :=
  aU8VecRefTyped buf pos * 256 + aU8VecRefTyped buf (pos + 1)

/-- Textbook big-endian 24-bit decoder directly on `aU8VecRefTyped`. -/
def be24 (buf : List Int) (pos : Int) : Int :=
  aU8VecRefTyped buf pos * 65536 + aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2)

/-- Textbook big-endian 32-bit decoder directly on `aU8VecRefTyped`. -/
def be32 (buf : List Int) (pos : Int) : Int :=
  aU8VecRefTyped buf pos * 16777216 + aU8VecRefTyped buf (pos + 1) * 65536 +
    aU8VecRefTyped buf (pos + 2) * 256 + aU8VecRefTyped buf (pos + 3)

/-- Textbook big-endian 31-bit decoder masking reserved bit `R` (`u32be & 0x7FFFFFFF`). -/
def be31 (buf : List Int) (pos : Int) : Int :=
  (aU8VecRefTyped buf pos % 128) * 16777216 + aU8VecRefTyped buf (pos + 1) * 65536 +
    aU8VecRefTyped buf (pos + 2) * 256 + aU8VecRefTyped buf (pos + 3)

private theorem get_u16be_eq (buf : List Int) (pos : Int) (h0 : 0 ≤ pos) (h1 : pos + 2 ≤ aU8VecLenTyped buf) :
    http2_checked_get_u16be_typed buf pos = be16 buf pos := by
  have hsp : http2_checked_check_span_typed (aU8VecLenTyped buf) pos 2 = true :=
    (check_span_iff _ _ _).2 ⟨u8Len_nonneg buf, h0, by omega, by omega, by omega⟩
  unfold http2_checked_get_u16be_typed be16
  simp only [hsp, ↓reduceDIte, get_u8_eq buf pos h0 (by omega), get_u8_eq buf (pos + 1) (by omega) (by omega)]

private theorem get_u24be_eq (buf : List Int) (pos : Int) (h0 : 0 ≤ pos) (h1 : pos + 3 ≤ aU8VecLenTyped buf) :
    http2_checked_get_u24be_typed buf pos = be24 buf pos := by
  have hsp : http2_checked_check_span_typed (aU8VecLenTyped buf) pos 3 = true :=
    (check_span_iff _ _ _).2 ⟨u8Len_nonneg buf, h0, by omega, by omega, by omega⟩
  unfold http2_checked_get_u24be_typed be24
  simp only [hsp, ↓reduceDIte, get_u8_eq buf pos h0 (by omega),
             get_u8_eq buf (pos + 1) (by omega) (by omega), get_u8_eq buf (pos + 2) (by omega) (by omega)]

private theorem get_u32be_eq (buf : List Int) (pos : Int) (h0 : 0 ≤ pos) (h1 : pos + 4 ≤ aU8VecLenTyped buf) :
    http2_checked_get_u32be_typed buf pos = be32 buf pos := by
  have hsp : http2_checked_check_span_typed (aU8VecLenTyped buf) pos 4 = true :=
    (check_span_iff _ _ _).2 ⟨u8Len_nonneg buf, h0, by omega, by omega, by omega⟩
  unfold http2_checked_get_u32be_typed be32
  simp only [hsp, ↓reduceDIte, get_u8_eq buf pos h0 (by omega),
             get_u8_eq buf (pos + 1) (by omega) (by omega),
             get_u8_eq buf (pos + 2) (by omega) (by omega),
             get_u8_eq buf (pos + 3) (by omega) (by omega)]

private theorem get_u31be_eq (buf : List Int) (pos : Int) (h0 : 0 ≤ pos) (h1 : pos + 4 ≤ aU8VecLenTyped buf) :
    http2_checked_get_u31be_typed buf pos = be31 buf pos := by
  have hsp : http2_checked_check_span_typed (aU8VecLenTyped buf) pos 4 = true :=
    (check_span_iff _ _ _).2 ⟨u8Len_nonneg buf, h0, by omega, by omega, by omega⟩
  unfold http2_checked_get_u31be_typed be31
  simp only [hsp, ↓reduceDIte, fmod_pos_eq _ 128 (by omega), get_u8_eq buf pos h0 (by omega),
             get_u8_eq buf (pos + 1) (by omega) (by omega),
             get_u8_eq buf (pos + 2) (by omega) (by omega),
             get_u8_eq buf (pos + 3) (by omega) (by omega)]

private theorem be24_bounds (buf : List Int) (pos : Int) : 0 ≤ be24 buf pos ∧ be24 buf pos ≤ 16777215 := by
  unfold be24; have h0 := u8Ref_bounds buf pos; have h1 := u8Ref_bounds buf (pos + 1)
  have h2 := u8Ref_bounds buf (pos + 2); omega

private theorem be31_bounds (buf : List Int) (pos : Int) : 0 ≤ be31 buf pos ∧ be31 buf pos ≤ 2147483647 := by
  unfold be31; have h0 := u8Ref_bounds buf pos; have h1 := u8Ref_bounds buf (pos + 1)
  have h2 := u8Ref_bounds buf (pos + 2); have h3 := u8Ref_bounds buf (pos + 3); omega

private theorem put_u32be_props (xs : List Int) (wp v : Int)
    (hv0 : 0 ≤ v) (hv1 : v ≤ 4294967295) (hwp0 : 0 ≤ wp) (hfit : wp + 4 ≤ aU8VecLenTyped xs) :
    let w := http2_checked_put_u32be_typed xs wp v
    aU8VecLenTyped w = aU8VecLenTyped xs ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + 4 ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped xs j) ∧
    aU8VecRefTyped w wp = v / 16777216 ∧
    be32 w wp = v := by
  dsimp only
  have hsp : http2_checked_check_span_typed (aU8VecLenTyped xs) wp 4 = true :=
    (check_span_iff _ _ _).2 ⟨u8Len_nonneg xs, hwp0, by omega, by omega, by omega⟩
  let b0 := v / 16777216; let b1 := (v / 65536) % 256; let b2 := (v / 256) % 256; let b3 := v % 256
  have hw : http2_checked_put_u32be_typed xs wp v =
      aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped xs wp b0) (wp + 1) b1) (wp + 2) b2) (wp + 3) b3 := by
    unfold http2_checked_put_u32be_typed
    simp only [hv0, hv1, hsp, ↓reduceDIte, fdiv_pos_eq v 16777216 (by omega),
               fdiv_pos_eq v 65536 (by omega), fdiv_pos_eq v 256 (by omega), fmod_pos_eq _ 256 (by omega)]
    rw [put_u8_eq xs wp b0 hwp0 (by omega) (by omega) (by omega),
        put_u8_eq _ (wp + 1) b1 (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega),
        put_u8_eq _ (wp + 2) b2 (by omega) (by rw [u8Len_set, u8Len_set]; omega) (by omega) (by omega),
        put_u8_eq _ (wp + 3) b3 (by omega) (by rw [u8Len_set, u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
  rw [hw]
  have hlen : aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped xs wp b0) (wp + 1) b1) (wp + 2) b2) (wp + 3) b3) = aU8VecLenTyped xs := by
    rw [u8Len_set, u8Len_set, u8Len_set, u8Len_set]
  have hr0 : aU8VecRefTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped xs wp b0) (wp + 1) b1) (wp + 2) b2) (wp + 3) b3) wp = b0 := by
    rw [u8Ref_set_ne _ (wp + 3) wp _ (by omega) hwp0 (by omega),
        u8Ref_set_ne _ (wp + 2) wp _ (by omega) hwp0 (by omega),
        u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp0 (by omega),
        u8Ref_set_same xs wp b0 hwp0 (by omega) (by omega) (by omega)]
  refine ⟨hlen, fun j hj ho => ?_, hr0, ?_⟩
  · rw [u8Ref_set_ne _ _ _ _ (by omega) hj (by omega), u8Ref_set_ne _ _ _ _ (by omega) hj (by omega),
        u8Ref_set_ne _ _ _ _ (by omega) hj (by omega), u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)]
  · unfold be32; rw [hr0,
        u8Ref_set_ne _ (wp + 3) (wp + 1) _ (by omega) (by omega) (by omega),
        u8Ref_set_ne _ (wp + 2) (wp + 1) _ (by omega) (by omega) (by omega),
        u8Ref_set_same _ (wp + 1) b1 (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega),
        u8Ref_set_ne _ (wp + 3) (wp + 2) _ (by omega) (by omega) (by omega),
        u8Ref_set_same _ (wp + 2) b2 (by omega) (by rw [u8Len_set, u8Len_set]; omega) (by omega) (by omega),
        u8Ref_set_same _ (wp + 3) b3 (by omega) (by rw [u8Len_set, u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
    omega

/-- Independent RFC 9113 Section 4.1 & 4.2 9-byte frame header specification. -/
def Http2ValidHeader (buf : List Int) (pos end_ mfs flen ftype flags sid : Int) : Prop :=
  16384 ≤ mfs ∧ mfs ≤ 16777215 ∧
  0 ≤ pos ∧ pos + 9 ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf ∧
  flen = be24 buf pos ∧ flen ≤ mfs ∧ flen ≤ end_ - (pos + 9) ∧
  ftype = aU8VecRefTyped buf (pos + 3) ∧
  flags = aU8VecRefTyped buf (pos + 4) ∧
  sid = be31 buf (pos + 5)

/-- Independent RFC 9113 Section 6.5.2 single SETTINGS `(id, val)` validity predicate. -/
def Rfc9113SettingOk (id val : Int) : Prop :=
  (id = 2 → 0 ≤ val ∧ val ≤ 1) ∧
  (id = 4 → 0 ≤ val ∧ val ≤ 2147483647) ∧
  (id = 5 → 16384 ≤ val ∧ val ≤ 16777215)

/-- Independent inductive specification of a valid unacknowledged RFC 9113 Section 6.5 SETTINGS payload. -/
inductive Http2ValidSettingsPayload (buf : List Int) : Int → Int → Prop where
  | nil (p : Int) (hp : 0 ≤ p) (hle : p ≤ aU8VecLenTyped buf) :
      Http2ValidSettingsPayload buf p 0
  | cons (p rem : Int) (hp : 0 ≤ p) (hrem : 0 ≤ rem) (hfit : p + 6 + rem ≤ aU8VecLenTyped buf)
      (hok : Rfc9113SettingOk (be16 buf p) (be32 buf (p + 2)))
      (htail : Http2ValidSettingsPayload buf (p + 6) rem) :
      Http2ValidSettingsPayload buf p (6 + rem)

/-- Independent inductive specification of ALL 10 RFC 9113 Section 6 frame types,
    unknown extension policy, and Section 6.2/6.6/6.10 continuation state transitions. -/
inductive Http2ValidFrame (buf : List Int) (pos flen ftype flags sid expectCont : Int)
    (strictKnown : Bool) : Int → Prop where
  | data (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ flen ≤ 16777215 ∧ pos + flen ≤ aU8VecLenTyped buf)
      (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 1 ≤ sid ∧ sid ≤ 2147483647)
      (hec : expectCont = 0) (ht : ftype = 0)
      (hpad : (flags / 8) % 2 = 1 → 1 ≤ flen ∧ aU8VecRefTyped buf pos < flen) :
      Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown 0
  | headers (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ flen ≤ 16777215 ∧ pos + flen ≤ aU8VecLenTyped buf)
      (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 1 ≤ sid ∧ sid ≤ 2147483647)
      (hec : expectCont = 0) (ht : ftype = 1)
      (hlead : (if (flags / 8) % 2 = 1 then 1 else 0) + (if (flags / 32) % 2 = 1 then 5 else 0) ≤ flen)
      (hpad : (flags / 8) % 2 = 1 →
        1 + (if (flags / 32) % 2 = 1 then 5 else 0) + aU8VecRefTyped buf pos ≤ flen)
      (hprio : (flags / 32) % 2 = 1 →
        be31 buf (pos + (if (flags / 8) % 2 = 1 then 1 else 0)) ≠ sid) :
      Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown
        (if (flags / 4) % 2 = 1 then 0 else sid)
  | priority (hspan : 0 ≤ pos ∧ flen = 5 ∧ pos + 5 ≤ aU8VecLenTyped buf)
      (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 1 ≤ sid ∧ sid ≤ 2147483647)
      (hec : expectCont = 0) (ht : ftype = 2)
      (hdep : be31 buf pos ≠ sid) :
      Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown 0
  | rst_stream (hspan : 0 ≤ pos ∧ flen = 4 ∧ pos + 4 ≤ aU8VecLenTyped buf)
      (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 1 ≤ sid ∧ sid ≤ 2147483647)
      (hec : expectCont = 0) (ht : ftype = 3) :
      Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown 0
  | settings_ack (hspan : 0 ≤ pos ∧ flen = 0 ∧ pos ≤ aU8VecLenTyped buf)
      (hfl : 0 ≤ flags ∧ flags ≤ 255 ∧ flags % 2 = 1) (hs : sid = 0)
      (hec : expectCont = 0) (ht : ftype = 4) :
      Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown 0
  | settings_vals (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ flen ≤ 16777215 ∧ pos + flen ≤ aU8VecLenTyped buf)
      (hfl : 0 ≤ flags ∧ flags ≤ 255 ∧ flags % 2 = 0) (hs : sid = 0)
      (hec : expectCont = 0) (ht : ftype = 4)
      (hp : Http2ValidSettingsPayload buf pos flen) :
      Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown 0
  | push_promise (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ flen ≤ 16777215 ∧ pos + flen ≤ aU8VecLenTyped buf)
      (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 1 ≤ sid ∧ sid ≤ 2147483647 ∧ sid % 2 = 1)
      (hec : expectCont = 0) (ht : ftype = 5)
      (hlead : (if (flags / 8) % 2 = 1 then 1 else 0) + 4 ≤ flen)
      (hpad : (flags / 8) % 2 = 1 → 5 + aU8VecRefTyped buf pos ≤ flen)
      (hprom : let pr := be31 buf (pos + (if (flags / 8) % 2 = 1 then 1 else 0))
               pr ≠ 0 ∧ pr % 2 = 0) :
      Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown
        (if (flags / 4) % 2 = 1 then 0 else sid)
  | ping (hspan : 0 ≤ pos ∧ flen = 8 ∧ pos + 8 ≤ aU8VecLenTyped buf)
      (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : sid = 0)
      (hec : expectCont = 0) (ht : ftype = 6) :
      Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown 0
  | goaway (hspan : 0 ≤ pos ∧ 8 ≤ flen ∧ flen ≤ 16777215 ∧ pos + flen ≤ aU8VecLenTyped buf)
      (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : sid = 0)
      (hec : expectCont = 0) (ht : ftype = 7) :
      Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown 0
  | window_update (hspan : 0 ≤ pos ∧ flen = 4 ∧ pos + 4 ≤ aU8VecLenTyped buf)
      (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 0 ≤ sid ∧ sid ≤ 2147483647)
      (hec : expectCont = 0) (ht : ftype = 8)
      (hinc : 1 ≤ be31 buf pos ∧ be31 buf pos ≤ 2147483647) :
      Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown 0
  | continuation (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ flen ≤ 16777215 ∧ pos + flen ≤ aU8VecLenTyped buf)
      (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 1 ≤ sid ∧ sid ≤ 2147483647)
      (hec : expectCont = sid) (ht : ftype = 9) :
      Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown
        (if (flags / 4) % 2 = 1 then 0 else expectCont)
  | unknown_ext (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ flen ≤ 16777215 ∧ pos + flen ≤ aU8VecLenTyped buf)
      (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 0 ≤ sid ∧ sid ≤ 2147483647)
      (hec : expectCont = 0) (ht : 10 ≤ ftype ∧ ftype ≤ 255) (hperm : strictKnown = false) :
      Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown 0

/-- Independent inductive specification of a complete RFC 9113 HTTP/2 frame stream
    tracking `(pos, expectCont, remFrames)` and requiring `expectCont = 0` at `pos = end_`. -/
inductive Http2ValidFrameStream (buf : List Int) (end_ mfs : Int) (strictKnown : Bool) :
    Int → Int → Int → Prop where
  | eof (rem : Int) (hrem : 0 ≤ rem) (hend : 0 ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf) :
      Http2ValidFrameStream buf end_ mfs strictKnown end_ 0 rem
  | step (pos expectCont rem flen ftype flags sid nextCont : Int)
      (hrem : 1 ≤ rem)
      (hhdr : Http2ValidHeader buf pos end_ mfs flen ftype flags sid)
      (hfr : Http2ValidFrame buf (pos + 9) flen ftype flags sid expectCont strictKnown nextCont)
      (htail : Http2ValidFrameStream buf end_ mfs strictKnown (pos + 9 + flen) nextCont (rem - 1)) :
      Http2ValidFrameStream buf end_ mfs strictKnown pos expectCont rem

/-! ## Section 3: Max Frame Size, Connection Preface & SETTINGS Proofs -/

theorem http2_valid_max_frame_size_exact (mfs : Int) :
    http2_checked_http2_valid_max_frame_size_p_typed mfs = true ↔ 16384 ≤ mfs ∧ mfs ≤ 16777215 := by
  unfold http2_checked_http2_valid_max_frame_size_p_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]

theorem http2_preface_byte_exact :
    (∀ i : Fin 24, http2_checked_http2_preface_byte_typed (i.val : Int) = rfc9113PrefaceBytes[i.val]) ∧
    (∀ idx : Int, (idx < 0 ∨ 24 ≤ idx) → http2_checked_http2_preface_byte_typed idx = -1) := by
  constructor
  · intro ⟨i, hi⟩
    match i, hi with
    | 0, _ | 1, _ | 2, _ | 3, _ | 4, _ | 5, _ | 6, _ | 7, _
    | 8, _ | 9, _ | 10, _ | 11, _ | 12, _ | 13, _ | 14, _ | 15, _
    | 16, _ | 17, _ | 18, _ | 19, _ | 20, _ | 21, _ | 22, _ | 23, _ => rfl
    | _ + 24, h => omega
  · intro idx h; unfold http2_checked_http2_preface_byte_typed
    have hne : ∀ k : Int, 0 ≤ k → k < 24 → idx ≠ k := by intro k _ _; omega
    simp (disch := omega) only [hne, ↓reduceDIte]

private theorem preface_match_loop_iff (k : Nat) (hk : k ≤ 24) (buf : List Int) (off : Int)
    (hoff : 0 ≤ off) (hfit : off + 24 ≤ aU8VecLenTyped buf) :
    http2_checked_preface_match_loop_typed buf off (24 - (k : Int)) (by omega) = true ↔
      ∀ j : Fin 24, 24 - k ≤ j.val → aU8VecRefTyped buf (off + (j.val : Int)) = rfc9113PrefaceBytes[j.val] := by
  induction k with
  | zero =>
    rw [http2_checked_preface_match_loop_typed]
    simp only [show ((0 : Nat) : Int) = 0 by rfl, Int.sub_zero, show (24 : Int) ≥ 24 by omega, ↓reduceDIte, true_iff]
    intro j hj; omega
  | succ k ih =>
    rw [http2_checked_preface_match_loop_typed]
    have hne : ¬ (24 - ((k + 1 : Nat) : Int) ≥ 24) := by omega
    have hstep : 24 - ((k + 1 : Nat) : Int) + 1 = 24 - (k : Int) := by omega
    simp only [hne, ↓reduceDIte, hstep]
    rw [get_u8_eq buf (off + (24 - ((k + 1 : Nat) : Int))) (by omega) (by omega)]
    let fi : Fin 24 := ⟨24 - (k + 1), by omega⟩
    have hfi : (fi.val : Int) = 24 - ((k + 1 : Nat) : Int) := by dsimp [fi]; omega
    have hpb : http2_checked_http2_preface_byte_typed (24 - ((k + 1 : Nat) : Int)) = rfc9113PrefaceBytes[fi.val] := by
      rw [← hfi]; exact http2_preface_byte_exact.1 fi
    rw [hpb]
    by_cases heq : aU8VecRefTyped buf (off + (24 - ((k + 1 : Nat) : Int))) = rfc9113PrefaceBytes[fi.val]
    · simp only [heq, ↓reduceDIte, ih (by omega)]
      constructor
      · intro h j hj
        by_cases hje : j.val = fi.val
        · have : j = fi := Fin.ext hje; subst this; rw [hfi]; exact heq
        · exact h j (by dsimp [fi] at hje; omega)
      · intro h j hj; exact h j (by omega)
    · simp only [heq, ↓reduceDIte, Bool.false_eq_true, false_iff]
      intro h; have := h fi (by dsimp [fi]; omega); rw [hfi] at this; exact heq this

theorem http2_preface_exact (buf : List Int) (off n : Int) :
    http2_checked_http2_preface_valid_p_typed buf off n = true ↔
      0 ≤ off ∧ 24 ≤ n ∧ off + n ≤ aU8VecLenTyped buf ∧
      ∀ j : Fin 24, aU8VecRefTyped buf (off + (j.val : Int)) = rfc9113PrefaceBytes[j.val] := by
  unfold http2_checked_http2_preface_valid_p_typed
  by_cases hok : 24 ≤ n ∧ http2_checked_check_span_typed (aU8VecLenTyped buf) off n = true
  · have hsp := (check_span_iff _ _ _).1 hok.2
    have hcond : (if _h : n ≥ 24 then http2_checked_check_span_typed (aU8VecLenTyped buf) off n else false) = true := by
      simp only [show n ≥ 24 by omega, hok.2, ↓reduceDIte]
    simp only [hcond, ↓reduceDIte]
    have hloop := preface_match_loop_iff 24 (by omega) buf off hsp.2.1 (by omega)
    simp only [show (24 : Int) - ((24 : Nat) : Int) = 0 by omega, Nat.sub_self] at hloop
    rw [hloop]; constructor
    · intro h; exact ⟨hsp.2.1, hok.1, by omega, fun j => h j (Nat.zero_le _)⟩
    · intro h j _; exact h.2.2.2 j
  · have hcond : (if _h : n ≥ 24 then http2_checked_check_span_typed (aU8VecLenTyped buf) off n else false) = false := by
      by_cases hn : n ≥ 24
      · simp only [hn, ↓reduceDIte]
        cases h : http2_checked_check_span_typed (aU8VecLenTyped buf) off n
        · rfl
        · exact False.elim (hok ⟨hn, h⟩)
      · simp only [hn, ↓reduceDIte]
    simp only [hcond, Bool.false_eq_true, ↓reduceDIte, false_iff]
    intro h; apply hok; refine ⟨h.2.1, (check_span_iff _ _ _).2 ⟨u8Len_nonneg buf, h.1, by omega, by omega, by omega⟩⟩

private theorem preface_byte_bounds (i : Fin 24) :
    0 ≤ rfc9113PrefaceBytes[i.val] ∧ rfc9113PrefaceBytes[i.val] ≤ 255 := by
  rcases i with ⟨i, hi⟩
  match i, hi with
  | 0, _ | 1, _ | 2, _ | 3, _ | 4, _ | 5, _ | 6, _ | 7, _
  | 8, _ | 9, _ | 10, _ | 11, _ | 12, _ | 13, _ | 14, _ | 15, _
  | 16, _ | 17, _ | 18, _ | 19, _ | 20, _ | 21, _ | 22, _ | 23, _ => simp [rfc9113PrefaceBytes]
  | _ + 24, h => omega

private theorem write_preface_loop_props (k : Nat) (hk : k ≤ 24) (out : List Int)
    (hlen : aU8VecLenTyped out = 24) :
    let w := http2_checked_write_preface_loop_typed out (24 - (k : Int)) (by omega)
    aU8VecLenTyped w = 24 ∧
    (∀ j : Fin 24, j.val < 24 - k → aU8VecRefTyped w (j.val : Int) = aU8VecRefTyped out (j.val : Int)) ∧
    (∀ j : Fin 24, 24 - k ≤ j.val → aU8VecRefTyped w (j.val : Int) = rfc9113PrefaceBytes[j.val]) := by
  induction k generalizing out with
  | zero =>
    dsimp only; rw [http2_checked_write_preface_loop_typed]
    simp only [show ((0 : Nat) : Int) = 0 by rfl, Int.sub_zero, show (24 : Int) ≥ 24 by omega, ↓reduceDIte]
    exact ⟨hlen, fun _ _ => trivial, fun j hj => by omega⟩
  | succ k ih =>
    dsimp only; rw [http2_checked_write_preface_loop_typed]
    have hne : ¬ (24 - ((k + 1 : Nat) : Int) ≥ 24) := by omega
    have hstep : 24 - ((k + 1 : Nat) : Int) + 1 = 24 - (k : Int) := by omega
    simp only [hne, ↓reduceDIte, hstep]
    let fi : Fin 24 := ⟨24 - (k + 1), by omega⟩
    have hfi : (fi.val : Int) = 24 - ((k + 1 : Nat) : Int) := by dsimp [fi]; omega
    have hpb : http2_checked_http2_preface_byte_typed (24 - ((k + 1 : Nat) : Int)) = rfc9113PrefaceBytes[fi.val] := by
      rw [← hfi]; exact http2_preface_byte_exact.1 fi
    have hbd := preface_byte_bounds fi
    rw [hpb, put_u8_eq out _ _ (by omega) (by omega) hbd.1 hbd.2]
    have hrec := ih (by omega) (aU8VecSetTyped out (24 - ((k + 1 : Nat) : Int)) rfc9113PrefaceBytes[fi.val]) (by rw [u8Len_set, hlen])
    refine ⟨hrec.1, fun j hj => ?_, fun j hj => ?_⟩
    · rw [hrec.2.1 j (by omega), u8Ref_set_ne _ _ _ _ (by omega) (by omega) (by omega)]
    · by_cases hje : j.val = fi.val
      · have : j = fi := Fin.ext hje; subst this
        rw [hrec.2.1 fi (by dsimp [fi]; omega), hfi,
            u8Ref_set_same out _ _ (by omega) (by omega) hbd.1 hbd.2]
      · exact hrec.2.2 j (by dsimp [fi] at hje; omega)

theorem http2_encode_preface_valid :
    let p := http2_checked_http2_encode_preface_typed
    aU8VecLenTyped p = 24 ∧
    (∀ j : Fin 24, aU8VecRefTyped p (j.val : Int) = rfc9113PrefaceBytes[j.val]) ∧
    http2_checked_http2_preface_valid_p_typed p 0 24 = true := by
  dsimp only
  have hwp := write_preface_loop_props 24 (by omega) (aU8VecMakeTyped 24 0) (u8Len_make 24 0 (by omega))
  simp only [show (24 : Int) - ((24 : Nat) : Int) = 0 by omega, Nat.sub_self] at hwp
  have hp : http2_checked_http2_encode_preface_typed =
      http2_checked_write_preface_loop_typed (aU8VecMakeTyped 24 0) 0 (by omega) := rfl
  rw [hp]
  refine ⟨hwp.1, fun j => hwp.2.2 j (Nat.zero_le _), (http2_preface_exact _ 0 24).2 ⟨by omega, by omega, by omega, ?_⟩⟩
  intro j; simpa only [Int.zero_add] using hwp.2.2 j (Nat.zero_le _)

theorem http2_setting_err_exact (id val : Int) :
    (http2_checked_http2_setting_err_typed id val = 0 ↔ Rfc9113SettingOk id val) ∧
    http2_checked_http2_setting_err_typed id val ≤ 0 := by
  unfold http2_checked_http2_setting_err_typed Rfc9113SettingOk
  by_cases h2 : id = 2
  · subst h2; simp; omega
  · by_cases h4 : id = 4
    · subst h4; simp; omega
    · by_cases h5 : id = 5
      · subst h5; simp; omega
      · simp [h2, h4, h5]

private theorem validate_settings_loop_iff (k : Nat) (buf : List Int) (p : Int)
    (hp : 0 ≤ p) (hfit : p + 6 * (k : Int) ≤ aU8VecLenTyped buf) :
    http2_checked_validate_settings_loop_typed buf p (k : Int) (by omega) = 0 ↔
      Http2ValidSettingsPayload buf p (6 * (k : Int)) := by
  induction k generalizing p with
  | zero =>
    rw [http2_checked_validate_settings_loop_typed]
    simp only [show ((0 : Nat) : Int) = 0 by rfl, Int.mul_zero, show (0 : Int) ≤ 0 by omega, ↓reduceDIte, true_iff]
    exact Http2ValidSettingsPayload.nil p hp (by omega)
  | succ k ih =>
    rw [http2_checked_validate_settings_loop_typed]
    have hne : ¬ (((k + 1 : Nat) : Int) ≤ 0) := by omega
    have hsub : ((k + 1 : Nat) : Int) - 1 = (k : Int) := by omega
    simp only [hne, hsub, ↓reduceDIte]
    rw [get_u16be_eq buf p hp (by omega), get_u32be_eq buf (p + 2) (by omega) (by omega)]
    have herr := http2_setting_err_exact (be16 buf p) (be32 buf (p + 2))
    by_cases hlt : http2_checked_http2_setting_err_typed (be16 buf p) (be32 buf (p + 2)) < 0
    · simp only [hlt, ↓reduceDIte, show http2_checked_http2_setting_err_typed (be16 buf p) (be32 buf (p + 2)) ≠ 0 by omega, false_iff]
      intro h; generalize hl : 6 * ((k + 1 : Nat) : Int) = l at h
      cases h with
      | nil => omega
      | cons _ rem _ _ _ hok _ => exact (by omega : ¬ http2_checked_http2_setting_err_typed (be16 buf p) (be32 buf (p + 2)) = 0) (herr.1.2 hok)
    · simp only [hlt, ↓reduceDIte]
      have hok0 : Rfc9113SettingOk (be16 buf p) (be32 buf (p + 2)) := herr.1.1 (by omega)
      rw [ih (p + 6) (by omega) (by omega)]
      constructor
      · intro ht
        rw [show 6 * ((k + 1 : Nat) : Int) = 6 + 6 * (k : Int) by omega]
        exact Http2ValidSettingsPayload.cons p (6 * (k : Int)) hp (by omega) (by omega) hok0 ht
      · intro h; generalize hl : 6 * ((k + 1 : Nat) : Int) = l at h
        cases h with
        | nil => omega
        | cons _ rem _ _ _ _ htail =>
          have hrem : rem = 6 * (k : Int) := by omega
          subst hrem; exact htail

theorem http2_validate_settings_payload_iff (buf : List Int) (pos flen : Int) :
    http2_checked_http2_validate_settings_payload_typed buf pos flen = 0 ↔
      0 ≤ pos ∧ 0 ≤ flen ∧ pos + flen ≤ aU8VecLenTyped buf ∧ Http2ValidSettingsPayload buf pos flen := by
  unfold http2_checked_http2_validate_settings_payload_typed
  by_cases hsp : 0 ≤ pos ∧ 0 ≤ flen ∧ pos + flen ≤ aU8VecLenTyped buf
  · have hcs : http2_checked_check_span_typed (aU8VecLenTyped buf) pos flen = true :=
      (check_span_iff _ _ _).2 ⟨u8Len_nonneg buf, hsp.1, by omega, hsp.2.1, by omega⟩
    have hnot : (if _h : flen < 0 then true else !http2_checked_check_span_typed (aU8VecLenTyped buf) pos flen) = false := by
      simp only [show ¬ (flen < 0) by omega, hcs, Bool.not_true, ↓reduceDIte]
    simp only [hnot, Bool.false_eq_true, ↓reduceDIte, fmod_pos_eq flen 6 (by omega), fdiv_pos_eq flen 6 (by omega)]
    by_cases hm : flen % 6 = 0
    · simp only [hm, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      have hk : ((flen / 6).toNat : Int) = flen / 6 := by omega
      have h6 : 6 * (flen / 6) = flen := by omega
      have hloop := validate_settings_loop_iff (flen / 6).toNat buf pos hsp.1 (by omega)
      simp only [hk, h6] at hloop; rw [hloop]
      constructor
      · intro hp; exact ⟨hsp.1, hsp.2.1, hsp.2.2, hp⟩
      · intro h; exact h.2.2.2
    · simp only [hm, decide_false, Bool.not_false, ↓reduceDIte, show (-2 : Int) ≠ 0 by omega, false_iff]
      intro h; have hmod : ∀ p l, Http2ValidSettingsPayload buf p l → l % 6 = 0 := by
        intro p l hp; induction hp with | nil => omega | cons _ _ _ _ _ _ _ ih => omega
      exact hm (hmod pos flen h.2.2.2)
  · have hbad : (if _h : flen < 0 then true else !http2_checked_check_span_typed (aU8VecLenTyped buf) pos flen) = true := by
      by_cases hf : flen < 0
      · simp only [hf, ↓reduceDIte]
      · simp only [hf, ↓reduceDIte]
        cases h : http2_checked_check_span_typed (aU8VecLenTyped buf) pos flen
        · rfl
        · have := (check_span_iff _ _ _).1 h; exact False.elim (hsp ⟨this.2.1, this.2.2.2.1, by omega⟩)
    simp only [hbad, ↓reduceDIte, show (-1 : Int) ≠ 0 by omega, false_iff]
    intro h; exact hsp ⟨h.1, h.2.1, h.2.2.1⟩

theorem http2_settings_rejects_bad_mod6 (buf : List Int) (pos flen : Int) (hm : flen % 6 ≠ 0) :
    http2_checked_http2_validate_settings_payload_typed buf pos flen < 0 ∧
    (0 ≤ pos ∧ 0 ≤ flen ∧ pos + flen ≤ aU8VecLenTyped buf →
      http2_checked_http2_validate_settings_payload_typed buf pos flen = -2) := by
  constructor
  · unfold http2_checked_http2_validate_settings_payload_typed
    by_cases h1 : (if _h : flen < 0 then true else !http2_checked_check_span_typed (aU8VecLenTyped buf) pos flen) = true
    · simp only [h1, ↓reduceDIte]; omega
    · simp only [h1, Bool.false_eq_true, ↓reduceDIte, fmod_pos_eq flen 6 (by omega), hm, decide_false, Bool.not_false]; omega
  · intro hsp
    have hcs : http2_checked_check_span_typed (aU8VecLenTyped buf) pos flen = true :=
      (check_span_iff _ _ _).2 ⟨u8Len_nonneg buf, hsp.1, by omega, hsp.2.1, by omega⟩
    unfold http2_checked_http2_validate_settings_payload_typed
    have hnot : (if _h : flen < 0 then true else !http2_checked_check_span_typed (aU8VecLenTyped buf) pos flen) = false := by
      simp only [show ¬ (flen < 0) by omega, hcs, Bool.not_true, ↓reduceDIte]
    simp only [hnot, Bool.false_eq_true, ↓reduceDIte, fmod_pos_eq flen 6 (by omega), hm, decide_false, Bool.not_false]

theorem http2_settings_rejects_enable_push (val : Int) (h : val < 0 ∨ val > 1) :
    http2_checked_http2_setting_err_typed 2 val = -3 := by
  unfold http2_checked_http2_setting_err_typed; simp; omega

theorem http2_settings_rejects_initial_window (val : Int) (h : val < 0 ∨ val > 2147483647) :
    http2_checked_http2_setting_err_typed 4 val = -4 := by
  unfold http2_checked_http2_setting_err_typed; simp; omega

theorem http2_settings_rejects_max_frame_size (val : Int) (h : val < 16384 ∨ val > 16777215) :
    http2_checked_http2_setting_err_typed 5 val = -3 := by
  unfold http2_checked_http2_setting_err_typed; simp; omega

/-! ## Section 4: All 10 RFC 9113 Frame Types, Continuation Lockout & Full Stream Proofs -/

private theorem payload_precond_false (buf : List Int) (pos flen ftype flags sid expectCont : Int)
    (hpos : 0 ≤ pos ∧ pos ≤ aU8VecLenTyped buf) (hflen : 0 ≤ flen)
    (ht : 0 ≤ ftype ∧ ftype ≤ 255) (hfl : 0 ≤ flags ∧ flags ≤ 255)
    (hs : 0 ≤ sid ∧ sid ≤ 2147483647) (hec : 0 ≤ expectCont ∧ expectCont ≤ 2147483647) :
    ((((((((((decide (flen < 0) || decide (pos < 0)) || decide (pos > aU8VecLenTyped buf)) ||
              decide (ftype < 0)) || decide (ftype > 255)) || decide (flags < 0)) ||
            decide (flags > 255)) || decide (sid < 0)) || decide (sid > 2147483647)) ||
          decide (expectCont < 0)) || decide (expectCont > 2147483647)) = false := by
  simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]
  omega

private theorem payload_precond_iff (buf : List Int) (pos flen ftype flags sid expectCont : Int) :
    ((((((((((decide (flen < 0) || decide (pos < 0)) || decide (pos > aU8VecLenTyped buf)) ||
              decide (ftype < 0)) || decide (ftype > 255)) || decide (flags < 0)) ||
            decide (flags > 255)) || decide (sid < 0)) || decide (sid > 2147483647)) ||
          decide (expectCont < 0)) || decide (expectCont > 2147483647)) = false ↔
      (0 ≤ pos ∧ pos ≤ aU8VecLenTyped buf) ∧ 0 ≤ flen ∧
      (0 ≤ ftype ∧ ftype ≤ 255) ∧ (0 ≤ flags ∧ flags ≤ 255) ∧
      (0 ≤ sid ∧ sid ≤ 2147483647) ∧ (0 ≤ expectCont ∧ expectCont ≤ 2147483647) := by
  constructor
  · intro h
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at h
    omega
  · intro ⟨h1, h2, h3, h4, h5, h6⟩
    exact payload_precond_false buf pos flen ftype flags sid expectCont h1 h2 h3 h4 h5 h6

theorem http2_validate_frame_payload_rejects_oversize_flen (buf : List Int)
    (pos flen ftype flags sid expectCont : Int) (strict : Bool)
    (hpos : 0 ≤ pos ∧ pos ≤ aU8VecLenTyped buf) (hflen : flen > 16777215)
    (ht : 0 ≤ ftype ∧ ftype ≤ 255) (hfl : 0 ≤ flags ∧ flags ≤ 255)
    (hs : 0 ≤ sid ∧ sid ≤ 2147483647) (hec : 0 ≤ expectCont ∧ expectCont ≤ 2147483647) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen ftype flags sid expectCont strict = -2 := by
  unfold http2_checked_http2_validate_frame_payload_typed
  rw [payload_precond_false buf pos flen ftype flags sid expectCont hpos (by omega) ht hfl hs hec]
  simp only [Bool.false_eq_true, hflen, ↓reduceDIte]

theorem http2_validate_frame_payload_rejects_oob (buf : List Int)
    (pos flen ftype flags sid expectCont : Int) (strict : Bool)
    (hbad : pos < 0 ∨ flen < 0 ∨ pos > aU8VecLenTyped buf ∨
            (flen ≤ 16777215 ∧ flen > aU8VecLenTyped buf - pos)) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen ftype flags sid expectCont strict = -1 := by
  unfold http2_checked_http2_validate_frame_payload_typed
  by_cases hpre : ((((((((((decide (flen < 0) || decide (pos < 0)) || decide (pos > aU8VecLenTyped buf)) ||
      decide (ftype < 0)) || decide (ftype > 255)) || decide (flags < 0)) ||
      decide (flags > 255)) || decide (sid < 0)) || decide (sid > 2147483647)) ||
      decide (expectCont < 0)) || decide (expectCont > 2147483647)) = true
  · simp only [hpre, ↓reduceDIte]
  · have hpf := (payload_precond_iff buf pos flen ftype flags sid expectCont).1 (Bool.eq_false_iff.mpr hpre)
    rw [Bool.eq_false_iff.mpr hpre]; simp only [Bool.false_eq_true, ↓reduceDIte]
    have hle : ¬ (flen > 16777215) := by omega
    have hgt : flen > aU8VecLenTyped buf - pos := by omega
    simp only [hle, hgt, ↓reduceDIte]

theorem http2_data_frame_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ pos + flen ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 0 ≤ sid ∧ sid ≤ 2147483647) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen 0 flags sid 0 strict = 0 ↔
      flen ≤ 16777215 ∧ 1 ≤ sid ∧ ((flags / 8) % 2 = 1 → 1 ≤ flen ∧ aU8VecRefTyped buf pos < flen) := by
  unfold http2_checked_http2_validate_frame_payload_typed http2_checked_validate_data_typed
  rw [payload_precond_false buf pos flen 0 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
  by_cases hf24 : flen > 16777215
  · simp only [Bool.false_eq_true, hf24, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
  · simp only [Bool.false_eq_true, hf24, show ¬ (flen > aU8VecLenTyped buf - pos) by omega,
               show ¬ ((0 : Int) > 0) by omega, ↓reduceDIte,
               fdiv_pos_eq flags 8 (by omega), fmod_pos_eq _ 2 (by omega)]
    by_cases hs0 : sid = 0
    · simp only [hs0, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
    · simp only [hs0, ↓reduceDIte]
      by_cases hp : (flags / 8) % 2 = 1
      · simp only [hp, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        by_cases hl : flen < 1
        · simp only [hl, ↓reduceDIte]; exact ⟨by omega, fun h => by have := h.2.2 trivial; omega⟩
        · simp only [hl, ↓reduceDIte, get_u8_eq buf pos hspan.1 (by omega)]
          by_cases hg : aU8VecRefTyped buf pos ≥ flen
          · simp only [hg, ↓reduceDIte]; exact ⟨by omega, fun h => by have := h.2.2 trivial; omega⟩
          · simp only [hg, ↓reduceDIte]; exact ⟨fun _ => ⟨by omega, by omega, fun _ => by omega⟩, fun _ => trivial⟩
      · simp only [hp, decide_false, Bool.not_false, ↓reduceDIte]
        exact ⟨fun _ => ⟨by omega, by omega, fun h => False.elim h⟩, fun _ => trivial⟩

theorem http2_headers_frame_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ pos + flen ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 0 ≤ sid ∧ sid ≤ 2147483647) :
    (http2_checked_http2_validate_frame_payload_typed buf pos flen 1 flags sid 0 strict = 0 ↔
      flen ≤ 16777215 ∧ 1 ≤ sid ∧
      (if (flags / 8) % 2 = 1 then 1 else 0) + (if (flags / 32) % 2 = 1 then 5 else 0) ≤ flen ∧
      ((flags / 8) % 2 = 1 → 1 + (if (flags / 32) % 2 = 1 then 5 else 0) + aU8VecRefTyped buf pos ≤ flen) ∧
      ((flags / 32) % 2 = 1 → be31 buf (pos + (if (flags / 8) % 2 = 1 then 1 else 0)) ≠ sid)) ∧
    http2_checked_http2_next_cont_sid_typed 1 flags sid 0 = (if (flags / 4) % 2 = 1 then 0 else sid) := by
  constructor
  · unfold http2_checked_http2_validate_frame_payload_typed http2_checked_validate_headers_typed
    rw [payload_precond_false buf pos flen 1 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    by_cases hf24 : flen > 16777215
    · simp only [Bool.false_eq_true, hf24, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
    · simp only [Bool.false_eq_true, hf24, show ¬ (flen > aU8VecLenTyped buf - pos) by omega,
                 show ¬ ((0 : Int) > 0) by omega, show (1 : Int) ≠ 0 by omega, ↓reduceDIte,
                 fdiv_pos_eq flags 8 (by omega), fdiv_pos_eq flags 32 (by omega), fmod_pos_eq _ 2 (by omega)]
      by_cases hs0 : sid = 0
      · simp only [hs0, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
      · simp only [hs0, ↓reduceDIte]
        by_cases hp : (flags / 8) % 2 = 1 <;> by_cases hpr : (flags / 32) % 2 = 1 <;>
          simp only [hp, hpr, decide_true, decide_false, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
        · by_cases hl : flen < 1 + 5
          · simp only [hl, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
          · simp only [hl, ↓reduceDIte, get_u8_eq buf pos hspan.1 (by omega),
                       get_u31be_eq buf (pos + 1) (by omega) (by omega)]
            by_cases hpd : 1 + 5 + aU8VecRefTyped buf pos > flen
            · simp only [hpd, decide_true, ↓reduceDIte]; exact ⟨by omega, fun h => by have := h.2.2.2.1 trivial; omega⟩
            · simp only [hpd, decide_false, Bool.false_eq_true, ↓reduceDIte]
              by_cases hsd : be31 buf (pos + 1) = sid
              · simp only [hsd, decide_true, ↓reduceDIte]; exact ⟨by omega, fun h => False.elim (h.2.2.2.2 trivial rfl)⟩
              · simp only [hsd, decide_false, Bool.false_eq_true, ↓reduceDIte]
                exact ⟨fun _ => ⟨by omega, by omega, by omega, fun _ => by omega, fun _ => hsd⟩, fun _ => trivial⟩
        · by_cases hl : flen < 1 + 0
          · simp only [hl, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
          · simp only [hl, ↓reduceDIte, get_u8_eq buf pos hspan.1 (by omega)]
            by_cases hpd : 1 + 0 + aU8VecRefTyped buf pos > flen
            · simp only [hpd, decide_true, ↓reduceDIte]; exact ⟨by omega, fun h => by have := h.2.2.2.1 trivial; omega⟩
            · simp only [hpd, decide_false, Bool.false_eq_true, ↓reduceDIte]
              exact ⟨fun _ => ⟨by omega, by omega, by omega, fun _ => by omega, fun h => False.elim h⟩, fun _ => trivial⟩
        · by_cases hl : flen < 0 + 5
          · simp only [hl, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
          · simp only [hl, ↓reduceDIte, get_u31be_eq buf (pos + 0) (by omega) (by omega)]
            by_cases hsd : be31 buf (pos + 0) = sid
            · simp only [hsd, decide_true, ↓reduceDIte]; exact ⟨by omega, fun h => False.elim (h.2.2.2.2 trivial rfl)⟩
            · simp only [hsd, decide_false, Bool.false_eq_true, ↓reduceDIte]
              exact ⟨fun _ => ⟨by omega, by omega, by omega, fun h => False.elim h, fun _ => hsd⟩, fun _ => trivial⟩
        · by_cases hl : flen < 0 + 0
          · simp only [hl, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
          · simp only [hl, ↓reduceDIte]
            exact ⟨fun _ => ⟨by omega, by omega, by omega, fun h => False.elim h, fun h => False.elim h⟩, fun _ => trivial⟩
  · unfold http2_checked_http2_next_cont_sid_typed
    simp only [fdiv_pos_eq flags 4 (by omega), fmod_pos_eq _ 2 (by omega), decide_true, Bool.true_or, ↓reduceDIte]
    split <;> split <;> simp_all

theorem http2_priority_frame_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ pos + flen ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 0 ≤ sid ∧ sid ≤ 2147483647) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen 2 flags sid 0 strict = 0 ↔
      1 ≤ sid ∧ flen = 5 ∧ be31 buf pos ≠ sid := by
  unfold http2_checked_http2_validate_frame_payload_typed
  rw [payload_precond_false buf pos flen 2 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
  by_cases hf24 : flen > 16777215
  · simp only [Bool.false_eq_true, hf24, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
  · simp only [Bool.false_eq_true, hf24, show ¬ (flen > aU8VecLenTyped buf - pos) by omega,
               show ¬ ((0 : Int) > 0) by omega,
               show (2 : Int) ≠ 0 by omega, show (2 : Int) ≠ 1 by omega, ↓reduceDIte]
    by_cases hs0 : sid = 0
    · simp only [hs0, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
    · simp only [hs0, ↓reduceDIte]
      by_cases h5 : flen = 5
      · subst h5; simp only [decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
                             get_u31be_eq buf pos hspan.1 (by omega)]
        by_cases hd : be31 buf pos = sid
        · simp only [hd, ↓reduceDIte]; exact ⟨by omega, fun h => False.elim (h.2.2 rfl)⟩
        · simp only [hd, ↓reduceDIte]; exact ⟨fun _ => ⟨by omega, trivial, hd⟩, fun _ => trivial⟩
      · simp only [h5, decide_false, Bool.not_false, ↓reduceDIte]; exact ⟨by omega, fun h => False.elim h.2.1⟩

theorem http2_rst_stream_frame_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ pos + flen ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 0 ≤ sid ∧ sid ≤ 2147483647) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen 3 flags sid 0 strict = 0 ↔
      1 ≤ sid ∧ flen = 4 := by
  unfold http2_checked_http2_validate_frame_payload_typed
  rw [payload_precond_false buf pos flen 3 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
  by_cases hf24 : flen > 16777215
  · simp only [Bool.false_eq_true, hf24, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
  · simp only [Bool.false_eq_true, hf24, show ¬ (flen > aU8VecLenTyped buf - pos) by omega,
               show ¬ ((0 : Int) > 0) by omega, show (3 : Int) ≠ 0 by omega,
               show (3 : Int) ≠ 1 by omega, show (3 : Int) ≠ 2 by omega, ↓reduceDIte]
    by_cases hs0 : sid = 0
    · simp only [hs0, ↓reduceDIte]; omega
    · by_cases h4 : flen = 4 <;> simp [hs0, h4] <;> omega

theorem http2_settings_frame_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ pos + flen ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 0 ≤ sid ∧ sid ≤ 2147483647) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen 4 flags sid 0 strict = 0 ↔
      flen ≤ 16777215 ∧ sid = 0 ∧
      ((flags % 2 = 1 ∧ flen = 0) ∨ (flags % 2 = 0 ∧ Http2ValidSettingsPayload buf pos flen)) := by
  unfold http2_checked_http2_validate_frame_payload_typed
  rw [payload_precond_false buf pos flen 4 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
  by_cases hf24 : flen > 16777215
  · simp only [Bool.false_eq_true, hf24, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
  · simp only [Bool.false_eq_true, hf24, show ¬ (flen > aU8VecLenTyped buf - pos) by omega,
               show ¬ ((0 : Int) > 0) by omega, show (4 : Int) ≠ 0 by omega,
               show (4 : Int) ≠ 1 by omega, show (4 : Int) ≠ 2 by omega, show (4 : Int) ≠ 3 by omega,
               fmod_pos_eq flags 2 (by omega), ↓reduceDIte]
    by_cases hs0 : sid = 0
    · subst hs0; simp only [decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      by_cases ha : flags % 2 = 1
      · simp only [ha, ↓reduceDIte, show ¬ ((1 : Int) = 0) by omega]
        by_cases hf : flen = 0 <;> simp [hf] <;> omega
      · have ha0 : flags % 2 = 0 := by omega
        simp only [ha0, show ¬ ((0 : Int) = 1) by omega, ↓reduceDIte, true_and, false_and, false_or]
        rw [http2_validate_settings_payload_iff]; constructor
        · intro h; exact ⟨by omega, h.2.2.2⟩
        · intro h; exact ⟨hspan.1, hspan.2.1, hspan.2.2, h.2⟩
    · simp only [hs0, decide_false, Bool.not_false, ↓reduceDIte]; exact ⟨by omega, fun h => False.elim h.2.1⟩

theorem http2_push_promise_frame_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ pos + flen ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 0 ≤ sid ∧ sid ≤ 2147483647) :
    (http2_checked_http2_validate_frame_payload_typed buf pos flen 5 flags sid 0 strict = 0 ↔
      flen ≤ 16777215 ∧ 1 ≤ sid ∧ sid % 2 = 1 ∧ (if (flags / 8) % 2 = 1 then 1 else 0) + 4 ≤ flen ∧
      ((flags / 8) % 2 = 1 → 5 + aU8VecRefTyped buf pos ≤ flen) ∧
      (let pr := be31 buf (pos + (if (flags / 8) % 2 = 1 then 1 else 0)); pr ≠ 0 ∧ pr % 2 = 0)) ∧
    http2_checked_http2_next_cont_sid_typed 5 flags sid 0 = (if (flags / 4) % 2 = 1 then 0 else sid) := by
  constructor
  · unfold http2_checked_http2_validate_frame_payload_typed http2_checked_validate_push_promise_typed
    rw [payload_precond_false buf pos flen 5 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    by_cases hf24 : flen > 16777215
    · simp only [Bool.false_eq_true, hf24, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
    · simp only [Bool.false_eq_true, hf24, show ¬ (flen > aU8VecLenTyped buf - pos) by omega,
                 show ¬ ((0 : Int) > 0) by omega, show (5 : Int) ≠ 0 by omega,
                 show (5 : Int) ≠ 1 by omega, show (5 : Int) ≠ 2 by omega, show (5 : Int) ≠ 3 by omega,
                 show (5 : Int) ≠ 4 by omega, ↓reduceDIte,
                 fdiv_pos_eq flags 8 (by omega), fmod_pos_eq _ 2 (by omega)]
      by_cases hse : sid % 2 = 0
      · simp only [hse, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
      · simp only [hse, ↓reduceDIte]
        by_cases hp : (flags / 8) % 2 = 1 <;>
          simp only [hp, decide_true, decide_false, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
        · by_cases hl : flen < 1 + 4
          · simp only [hl, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
          · simp only [hl, ↓reduceDIte, get_u8_eq buf pos hspan.1 (by omega),
                       get_u31be_eq buf (pos + 1) (by omega) (by omega)]
            by_cases hpd : 1 + 4 + aU8VecRefTyped buf pos > flen
            · simp only [hpd, decide_true, ↓reduceDIte]; exact ⟨by omega, fun h => by have := h.2.2.2.2.1 trivial; omega⟩
            · simp only [hpd, decide_false, Bool.false_eq_true, ↓reduceDIte]
              by_cases hpr : be31 buf (pos + 1) = 0 ∨ be31 buf (pos + 1) % 2 ≠ 0
              · have hc : ((decide (be31 buf (pos + 1) = 0)) || !decide (be31 buf (pos + 1) % 2 = 0)) = true := by
                  simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]; exact hpr
                simp only [hc, ↓reduceDIte]
                exact ⟨by omega, fun h => by rcases h.2.2.2.2.2 with ⟨h1, h2⟩; rcases hpr with hpr | hpr <;> contradiction⟩
              · have hc : ((decide (be31 buf (pos + 1) = 0)) || !decide (be31 buf (pos + 1) % 2 = 0)) = false := by
                  simp only [Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not, decide_eq_true_eq]; omega
                simp only [hc, Bool.false_eq_true, ↓reduceDIte]
                exact ⟨fun _ => ⟨by omega, by omega, by omega, by omega, fun _ => by omega, by omega, by omega⟩, fun _ => trivial⟩
        · by_cases hl : flen < 0 + 4
          · simp only [hl, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
          · simp only [hl, ↓reduceDIte, get_u31be_eq buf (pos + 0) (by omega) (by omega)]
            by_cases hpr : be31 buf (pos + 0) = 0 ∨ be31 buf (pos + 0) % 2 ≠ 0
            · have hc : ((decide (be31 buf (pos + 0) = 0)) || !decide (be31 buf (pos + 0) % 2 = 0)) = true := by
                simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]; exact hpr
              simp only [hc, ↓reduceDIte]
              exact ⟨by omega, fun h => by rcases h.2.2.2.2.2 with ⟨h1, h2⟩; rcases hpr with hpr | hpr <;> contradiction⟩
            · have hc : ((decide (be31 buf (pos + 0) = 0)) || !decide (be31 buf (pos + 0) % 2 = 0)) = false := by
                simp only [Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not, decide_eq_true_eq]; omega
              simp only [hc, Bool.false_eq_true, ↓reduceDIte]
              exact ⟨fun _ => ⟨by omega, by omega, by omega, by omega, fun h => False.elim h, by omega, by omega⟩, fun _ => trivial⟩
  · unfold http2_checked_http2_next_cont_sid_typed
    simp only [fdiv_pos_eq flags 4 (by omega), fmod_pos_eq _ 2 (by omega), decide_true, Bool.or_true, ↓reduceDIte]
    split <;> split <;> simp_all

theorem http2_ping_frame_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ pos + flen ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 0 ≤ sid ∧ sid ≤ 2147483647) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen 6 flags sid 0 strict = 0 ↔
      sid = 0 ∧ flen = 8 := by
  unfold http2_checked_http2_validate_frame_payload_typed
  rw [payload_precond_false buf pos flen 6 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
  by_cases hf24 : flen > 16777215
  · simp only [Bool.false_eq_true, hf24, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
  · simp only [Bool.false_eq_true, hf24, show ¬ (flen > aU8VecLenTyped buf - pos) by omega,
               show ¬ ((0 : Int) > 0) by omega, show (6 : Int) ≠ 0 by omega,
               show (6 : Int) ≠ 1 by omega, show (6 : Int) ≠ 2 by omega, show (6 : Int) ≠ 3 by omega,
               show (6 : Int) ≠ 4 by omega, show (6 : Int) ≠ 5 by omega, ↓reduceDIte]
    by_cases hs0 : sid = 0 <;> by_cases h8 : flen = 8 <;> simp [hs0, h8]

theorem http2_goaway_frame_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ pos + flen ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 0 ≤ sid ∧ sid ≤ 2147483647) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen 7 flags sid 0 strict = 0 ↔
      sid = 0 ∧ 8 ≤ flen ∧ flen ≤ 16777215 := by
  unfold http2_checked_http2_validate_frame_payload_typed
  rw [payload_precond_false buf pos flen 7 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
  by_cases hf24 : flen > 16777215
  · simp only [Bool.false_eq_true, hf24, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
  · simp only [Bool.false_eq_true, hf24, show ¬ (flen > aU8VecLenTyped buf - pos) by omega,
               show ¬ ((0 : Int) > 0) by omega, show (7 : Int) ≠ 0 by omega,
               show (7 : Int) ≠ 1 by omega, show (7 : Int) ≠ 2 by omega, show (7 : Int) ≠ 3 by omega,
               show (7 : Int) ≠ 4 by omega, show (7 : Int) ≠ 5 by omega, show (7 : Int) ≠ 6 by omega, ↓reduceDIte]
    by_cases hs0 : sid = 0 <;> by_cases h8 : flen < 8 <;> simp [hs0, h8] <;> omega

theorem http2_window_update_frame_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ pos + flen ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 0 ≤ sid ∧ sid ≤ 2147483647) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen 8 flags sid 0 strict = 0 ↔
      flen = 4 ∧ 1 ≤ be31 buf pos ∧ be31 buf pos ≤ 2147483647 := by
  unfold http2_checked_http2_validate_frame_payload_typed
  rw [payload_precond_false buf pos flen 8 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
  by_cases hf24 : flen > 16777215
  · simp only [Bool.false_eq_true, hf24, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
  · simp only [Bool.false_eq_true, hf24, show ¬ (flen > aU8VecLenTyped buf - pos) by omega,
               show ¬ ((0 : Int) > 0) by omega, show (8 : Int) ≠ 0 by omega,
               show (8 : Int) ≠ 1 by omega, show (8 : Int) ≠ 2 by omega, show (8 : Int) ≠ 3 by omega,
               show (8 : Int) ≠ 4 by omega, show (8 : Int) ≠ 5 by omega, show (8 : Int) ≠ 6 by omega,
               show (8 : Int) ≠ 7 by omega, ↓reduceDIte]
    by_cases h4 : flen = 4
    · subst h4; simp only [decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
                           get_u31be_eq buf pos hspan.1 (by omega)]
      have hb := be31_bounds buf pos
      by_cases h0 : be31 buf pos = 0 <;> simp [h0] <;> omega
    · simp only [h4, decide_false, Bool.not_false, ↓reduceDIte]; exact ⟨by omega, fun h => False.elim h.1⟩

theorem http2_continuation_lockout_exact (buf : List Int) (pos flen ftype flags sid expectCont : Int)
    (strict : Bool) (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ pos + flen ≤ aU8VecLenTyped buf)
    (ht : 0 ≤ ftype ∧ ftype ≤ 255) (hfl : 0 ≤ flags ∧ flags ≤ 255)
    (hs : 0 ≤ sid ∧ sid ≤ 2147483647) (hec : 0 ≤ expectCont ∧ expectCont ≤ 2147483647) :
    (expectCont > 0 →
      (http2_checked_http2_validate_frame_payload_typed buf pos flen ftype flags sid expectCont strict = 0 ↔
        flen ≤ 16777215 ∧ ftype = 9 ∧ sid = expectCont) ∧
      (ftype = 9 → http2_checked_http2_next_cont_sid_typed 9 flags sid expectCont =
        (if (flags / 4) % 2 = 1 then 0 else expectCont))) ∧
    (expectCont = 0 → ftype = 9 → flen ≤ 16777215 →
      http2_checked_http2_validate_frame_payload_typed buf pos flen 9 flags sid 0 strict = -3) := by
  constructor
  · intro hgt; constructor
    · unfold http2_checked_http2_validate_frame_payload_typed
      rw [payload_precond_false buf pos flen ftype flags sid expectCont ⟨hspan.1, by omega⟩ hspan.2.1 ht hfl hs hec]
      by_cases hf24 : flen > 16777215
      · simp only [Bool.false_eq_true, hf24, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
      · simp only [Bool.false_eq_true, hf24, show ¬ (flen > aU8VecLenTyped buf - pos) by omega, hgt, ↓reduceDIte]
        by_cases hok : ftype = 9 ∧ sid = expectCont
        · simp [hok.1, hok.2]; omega
        · have hf : ((decide (ftype = 9)) && (decide (sid = expectCont))) = false := by
            simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
          simp only [hf, Bool.false_eq_true, ↓reduceDIte]; omega
    · intro _; unfold http2_checked_http2_next_cont_sid_typed
      simp only [fdiv_pos_eq flags 4 (by omega), fmod_pos_eq _ 2 (by omega),
                 show (9 : Int) ≠ 1 by omega, show (9 : Int) ≠ 5 by omega, decide_false, Bool.or_self,
                 Bool.false_eq_true, ↓reduceDIte]
      split <;> split <;> simp_all
  · intro h0 h9 hf24; subst h0 h9
    unfold http2_checked_http2_validate_frame_payload_typed
    rw [payload_precond_false buf pos flen 9 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
               show ¬ (flen > aU8VecLenTyped buf - pos) by omega,
               show ¬ ((0 : Int) > 0) by omega, show (9 : Int) ≠ 0 by omega,
               show (9 : Int) ≠ 1 by omega, show (9 : Int) ≠ 2 by omega, show (9 : Int) ≠ 3 by omega,
               show (9 : Int) ≠ 4 by omega, show (9 : Int) ≠ 5 by omega, show (9 : Int) ≠ 6 by omega,
               show (9 : Int) ≠ 7 by omega, show (9 : Int) ≠ 8 by omega, ↓reduceDIte]

theorem http2_unknown_frame_policy_exact (buf : List Int) (pos flen ftype flags sid : Int) (strict : Bool)
    (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ pos + flen ≤ aU8VecLenTyped buf)
    (ht : 10 ≤ ftype ∧ ftype ≤ 255) (hfl : 0 ≤ flags ∧ flags ≤ 255)
    (hs : 0 ≤ sid ∧ sid ≤ 2147483647) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen ftype flags sid 0 strict = 0 ↔
      flen ≤ 16777215 ∧ strict = false := by
  unfold http2_checked_http2_validate_frame_payload_typed
  rw [payload_precond_false buf pos flen ftype flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
  by_cases hf24 : flen > 16777215
  · simp only [Bool.false_eq_true, hf24, ↓reduceDIte]; exact ⟨by omega, fun h => by omega⟩
  · simp only [Bool.false_eq_true, hf24, show ¬ (flen > aU8VecLenTyped buf - pos) by omega,
               show ¬ ((0 : Int) > 0) by omega,
               show ftype ≠ 0 by omega, show ftype ≠ 1 by omega, show ftype ≠ 2 by omega,
               show ftype ≠ 3 by omega, show ftype ≠ 4 by omega, show ftype ≠ 5 by omega,
               show ftype ≠ 6 by omega, show ftype ≠ 7 by omega, show ftype ≠ 8 by omega,
               show ftype ≠ 9 by omega, ↓reduceDIte]
    cases strict <;> simp <;> omega

/-! ### Exact RFC 9113 Wire Error-Code Theorems (`-2` FRAME_SIZE_ERROR, `-3` PROTOCOL_ERROR) -/

theorem http2_err_ping_bad_len (buf : List Int) (pos flen flags : Int) (strict : Bool)
    (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ flen ≤ 16777215 ∧ pos + flen ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 255) (hne : flen ≠ 8) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen 6 flags 0 0 strict = -2 := by
  unfold http2_checked_http2_validate_frame_payload_typed
  rw [payload_precond_false buf pos flen 6 flags 0 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl (by omega) (by omega)]
  simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
             show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
             show (6 : Int) ≠ 0 by omega, show (6 : Int) ≠ 1 by omega, show (6 : Int) ≠ 2 by omega,
             show (6 : Int) ≠ 3 by omega, show (6 : Int) ≠ 4 by omega, show (6 : Int) ≠ 5 by omega,
             decide_true, Bool.not_true, hne, decide_false, Bool.not_false, ↓reduceDIte]

theorem http2_err_rst_stream_bad_len (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ flen ≤ 16777215 ∧ pos + flen ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 1 ≤ sid ∧ sid ≤ 2147483647) (hne : flen ≠ 4) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen 3 flags sid 0 strict = -2 := by
  unfold http2_checked_http2_validate_frame_payload_typed
  rw [payload_precond_false buf pos flen 3 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl ⟨by omega, hs.2⟩ (by omega)]
  simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
             show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
             show (3 : Int) ≠ 0 by omega, show (3 : Int) ≠ 1 by omega, show (3 : Int) ≠ 2 by omega,
             show sid ≠ 0 by omega, hne, decide_false, Bool.not_false, ↓reduceDIte]

theorem http2_err_goaway_bad_len (buf : List Int) (pos flen flags : Int) (strict : Bool)
    (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ pos + flen ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 255) (hlt : flen < 8) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen 7 flags 0 0 strict = -2 := by
  unfold http2_checked_http2_validate_frame_payload_typed
  rw [payload_precond_false buf pos flen 7 flags 0 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl (by omega) (by omega)]
  simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
             show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
             show (7 : Int) ≠ 0 by omega, show (7 : Int) ≠ 1 by omega, show (7 : Int) ≠ 2 by omega,
             show (7 : Int) ≠ 3 by omega, show (7 : Int) ≠ 4 by omega, show (7 : Int) ≠ 5 by omega,
             show (7 : Int) ≠ 6 by omega, decide_true, Bool.not_true, hlt, ↓reduceDIte]

theorem http2_err_settings_ack_nonempty (buf : List Int) (pos flen flags : Int) (strict : Bool)
    (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ flen ≤ 16777215 ∧ pos + flen ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 255 ∧ flags % 2 = 1) (hne : flen ≠ 0) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen 4 flags 0 0 strict = -2 := by
  unfold http2_checked_http2_validate_frame_payload_typed
  rw [payload_precond_false buf pos flen 4 flags 0 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) ⟨hfl.1, hfl.2.1⟩ (by omega) (by omega)]
  simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
             show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
             show (4 : Int) ≠ 0 by omega, show (4 : Int) ≠ 1 by omega, show (4 : Int) ≠ 2 by omega,
             show (4 : Int) ≠ 3 by omega, decide_true, Bool.not_true,
             fmod_pos_eq flags 2 (by omega), hfl.2.2, hne, ↓reduceDIte]

theorem http2_err_continuation_lockout (buf : List Int) (pos flen ftype flags sid expectCont : Int)
    (strict : Bool) (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ flen ≤ 16777215 ∧ pos + flen ≤ aU8VecLenTyped buf)
    (ht : 0 ≤ ftype ∧ ftype ≤ 255) (hfl : 0 ≤ flags ∧ flags ≤ 255)
    (hs : 0 ≤ sid ∧ sid ≤ 2147483647) (hec : 1 ≤ expectCont ∧ expectCont ≤ 2147483647)
    (hviol : ftype ≠ 9 ∨ sid ≠ expectCont) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen ftype flags sid expectCont strict = -3 := by
  unfold http2_checked_http2_validate_frame_payload_typed
  rw [payload_precond_false buf pos flen ftype flags sid expectCont ⟨hspan.1, by omega⟩ hspan.2.1 ht hfl hs ⟨by omega, hec.2⟩]
  have hf : ((decide (ftype = 9)) && (decide (sid = expectCont))) = false := by
    simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
             show ¬ (flen > aU8VecLenTyped buf - pos) by omega,
             show expectCont > 0 by omega, hf, ↓reduceDIte]

theorem http2_err_window_update_zero_inc (buf : List Int) (pos flags sid : Int) (strict : Bool)
    (hspan : 0 ≤ pos ∧ pos + 4 ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 0 ≤ sid ∧ sid ≤ 2147483647) (hz : be31 buf pos = 0) :
    http2_checked_http2_validate_frame_payload_typed buf pos 4 8 flags sid 0 strict = -3 := by
  unfold http2_checked_http2_validate_frame_payload_typed
  rw [payload_precond_false buf pos 4 8 flags sid 0 ⟨hspan.1, by omega⟩ (by omega) (by omega) hfl hs (by omega)]
  simp only [Bool.false_eq_true, show ¬ ((4 : Int) > 16777215) by omega,
             show ¬ ((4 : Int) > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
             show (8 : Int) ≠ 0 by omega, show (8 : Int) ≠ 1 by omega, show (8 : Int) ≠ 2 by omega,
             show (8 : Int) ≠ 3 by omega, show (8 : Int) ≠ 4 by omega, show (8 : Int) ≠ 5 by omega,
             show (8 : Int) ≠ 6 by omega, show (8 : Int) ≠ 7 by omega,
             decide_true, Bool.not_true, get_u31be_eq buf pos hspan.1 hspan.2, hz, ↓reduceDIte]

theorem http2_err_push_promise_bad_sids (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ flen ≤ 16777215 ∧ pos + flen ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 0 ≤ sid ∧ sid ≤ 2147483647) :
    (sid % 2 = 0 →
      http2_checked_http2_validate_frame_payload_typed buf pos flen 5 flags sid 0 strict = -3) ∧
    (sid % 2 = 1 →
      (if (flags / 8) % 2 = 1 then 1 else 0) + 4 ≤ flen →
      ((flags / 8) % 2 = 1 → 5 + aU8VecRefTyped buf pos ≤ flen) →
      (let pr := be31 buf (pos + (if (flags / 8) % 2 = 1 then 1 else 0)); pr = 0 ∨ pr % 2 ≠ 0) →
      http2_checked_http2_validate_frame_payload_typed buf pos flen 5 flags sid 0 strict = -3) := by
  constructor
  · intro hev
    unfold http2_checked_http2_validate_frame_payload_typed http2_checked_validate_push_promise_typed
    rw [payload_precond_false buf pos flen 5 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
               show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
               show (5 : Int) ≠ 0 by omega, show (5 : Int) ≠ 1 by omega, show (5 : Int) ≠ 2 by omega,
               show (5 : Int) ≠ 3 by omega, show (5 : Int) ≠ 4 by omega,
               fmod_pos_eq sid 2 (by omega), hev, ↓reduceDIte]
  · intro hodd hlead hpad hpr
    unfold http2_checked_http2_validate_frame_payload_typed http2_checked_validate_push_promise_typed
    rw [payload_precond_false buf pos flen 5 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
               show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
               show (5 : Int) ≠ 0 by omega, show (5 : Int) ≠ 1 by omega, show (5 : Int) ≠ 2 by omega,
               show (5 : Int) ≠ 3 by omega, show (5 : Int) ≠ 4 by omega,
               fdiv_pos_eq flags 8 (by omega), fmod_pos_eq _ 2 (by omega),
               show sid % 2 ≠ 0 by omega, ↓reduceDIte]
    by_cases hp : (flags / 8) % 2 = 1
    · simp only [hp, decide_true, ↓reduceDIte, ↓reduceIte] at hlead hpad hpr ⊢
      have hp1 := hpad trivial
      simp only [show ¬ (flen < 1 + 4) by omega, get_u8_eq buf pos hspan.1 (by omega),
                 show ¬ (1 + 4 + aU8VecRefTyped buf pos > flen) by omega, decide_false, Bool.false_eq_true,
                 get_u31be_eq buf (pos + 1) (by omega) (by omega), ↓reduceDIte]
      have hc : ((decide (be31 buf (pos + 1) = 0)) || !decide (be31 buf (pos + 1) % 2 = 0)) = true := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]; exact hpr
      simp only [hc, ↓reduceDIte]
    · simp only [hp, decide_false, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte] at hlead hpr ⊢
      simp only [show ¬ (flen < 0 + 4) by omega, get_u31be_eq buf (pos + 0) (by omega) (by omega), ↓reduceDIte]
      have hc : ((decide (be31 buf (pos + 0) = 0)) || !decide (be31 buf (pos + 0) % 2 = 0)) = true := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]; exact hpr
      simp only [hc, ↓reduceDIte]

theorem http2_err_data_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ flen ≤ 16777215 ∧ pos + flen ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 0 ≤ sid ∧ sid ≤ 2147483647) :
    (sid = 0 →
      http2_checked_http2_validate_frame_payload_typed buf pos flen 0 flags sid 0 strict = -3) ∧
    (sid ≠ 0 → (flags / 8) % 2 = 1 → flen < 1 →
      http2_checked_http2_validate_frame_payload_typed buf pos flen 0 flags sid 0 strict = -2) ∧
    (sid ≠ 0 → (flags / 8) % 2 = 1 → 1 ≤ flen → aU8VecRefTyped buf pos ≥ flen →
      http2_checked_http2_validate_frame_payload_typed buf pos flen 0 flags sid 0 strict = -3) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hs0
    unfold http2_checked_http2_validate_frame_payload_typed http2_checked_validate_data_typed
    rw [payload_precond_false buf pos flen 0 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
               show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
               hs0, ↓reduceDIte]
  · intro hs0 hpad hlt
    unfold http2_checked_http2_validate_frame_payload_typed http2_checked_validate_data_typed
    rw [payload_precond_false buf pos flen 0 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
               show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
               hs0, fdiv_pos_eq flags 8 (by omega), fmod_pos_eq _ 2 (by omega),
               hpad, decide_true, Bool.not_true, hlt, ↓reduceDIte]
  · intro hs0 hpad hge1 hge
    unfold http2_checked_http2_validate_frame_payload_typed http2_checked_validate_data_typed
    rw [payload_precond_false buf pos flen 0 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
               show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
               hs0, fdiv_pos_eq flags 8 (by omega), fmod_pos_eq _ 2 (by omega),
               hpad, decide_true, Bool.not_true, show ¬ (flen < 1) by omega,
               get_u8_eq buf pos hspan.1 (by omega), hge, ↓reduceDIte]

theorem http2_err_headers_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ flen ≤ 16777215 ∧ pos + flen ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 0 ≤ sid ∧ sid ≤ 2147483647) :
    let padHdr := if (flags / 8) % 2 = 1 then 1 else 0
    let lead := padHdr + (if (flags / 32) % 2 = 1 then 5 else 0)
    (sid = 0 →
      http2_checked_http2_validate_frame_payload_typed buf pos flen 1 flags sid 0 strict = -3) ∧
    (sid ≠ 0 → flen < lead →
      http2_checked_http2_validate_frame_payload_typed buf pos flen 1 flags sid 0 strict = -2) ∧
    (sid ≠ 0 → lead ≤ flen → (flags / 8) % 2 = 1 → lead + aU8VecRefTyped buf pos > flen →
      http2_checked_http2_validate_frame_payload_typed buf pos flen 1 flags sid 0 strict = -3) ∧
    (sid ≠ 0 → lead ≤ flen → ((flags / 8) % 2 = 1 → lead + aU8VecRefTyped buf pos ≤ flen) →
      (flags / 32) % 2 = 1 → be31 buf (pos + padHdr) = sid →
      http2_checked_http2_validate_frame_payload_typed buf pos flen 1 flags sid 0 strict = -3) := by
  dsimp only
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hs0
    unfold http2_checked_http2_validate_frame_payload_typed http2_checked_validate_headers_typed
    rw [payload_precond_false buf pos flen 1 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
               show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
               show (1 : Int) ≠ 0 by omega, hs0, ↓reduceDIte]
  · intro hs0 hlt
    unfold http2_checked_http2_validate_frame_payload_typed http2_checked_validate_headers_typed
    rw [payload_precond_false buf pos flen 1 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
               show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
               show (1 : Int) ≠ 0 by omega, hs0, fdiv_pos_eq flags 8 (by omega),
               fdiv_pos_eq flags 32 (by omega), fmod_pos_eq _ 2 (by omega), ↓reduceDIte]
    by_cases hp : (flags / 8) % 2 = 1 <;> by_cases hpr : (flags / 32) % 2 = 1 <;>
      simp only [hp, hpr, decide_true, decide_false, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte] at hlt ⊢ <;>
      simp only [hlt, ↓reduceDIte]
  · intro hs0 hge hp hov
    unfold http2_checked_http2_validate_frame_payload_typed http2_checked_validate_headers_typed
    rw [payload_precond_false buf pos flen 1 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
               show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
               show (1 : Int) ≠ 0 by omega, hs0, fdiv_pos_eq flags 8 (by omega),
               fdiv_pos_eq flags 32 (by omega), fmod_pos_eq _ 2 (by omega), hp, decide_true, ↓reduceDIte]
    by_cases hpr : (flags / 32) % 2 = 1
    · simp only [hp, hpr, decide_true, ↓reduceDIte, ↓reduceIte] at hge hov ⊢
      simp only [show ¬ (flen < 1 + 5) by omega, get_u8_eq buf pos hspan.1 (by omega), hov, decide_true, ↓reduceDIte]
    · simp only [hp, hpr, decide_true, decide_false, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte] at hge hov ⊢
      simp only [show ¬ (flen < 1 + 0) by omega, get_u8_eq buf pos hspan.1 (by omega), hov, decide_true, ↓reduceDIte]
  · intro hs0 hge hpad hpr hdep
    unfold http2_checked_http2_validate_frame_payload_typed http2_checked_validate_headers_typed
    rw [payload_precond_false buf pos flen 1 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
               show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
               show (1 : Int) ≠ 0 by omega, hs0, fdiv_pos_eq flags 8 (by omega),
               fdiv_pos_eq flags 32 (by omega), fmod_pos_eq _ 2 (by omega), hpr, decide_true, ↓reduceDIte]
    by_cases hp : (flags / 8) % 2 = 1
    · simp only [hp, hpr, decide_true, ↓reduceDIte, ↓reduceIte] at hge hpad hdep ⊢
      have hp1 := hpad trivial
      simp only [show ¬ (flen < 1 + 5) by omega, get_u8_eq buf pos hspan.1 (by omega),
                 show ¬ (1 + 5 + aU8VecRefTyped buf pos > flen) by omega, decide_false, Bool.false_eq_true,
                 get_u31be_eq buf (pos + 1) (by omega) (by omega), hdep, decide_true, ↓reduceDIte]
    · simp only [hp, hpr, decide_false, decide_true, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte] at hge hdep ⊢
      simp only [show ¬ (flen < 0 + 5) by omega, get_u31be_eq buf (pos + 0) (by omega) (by omega),
                 hdep, decide_true, ↓reduceDIte]

theorem http2_err_priority_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ flen ≤ 16777215 ∧ pos + flen ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 0 ≤ sid ∧ sid ≤ 2147483647) :
    (sid = 0 →
      http2_checked_http2_validate_frame_payload_typed buf pos flen 2 flags sid 0 strict = -3) ∧
    (sid ≠ 0 → flen ≠ 5 →
      http2_checked_http2_validate_frame_payload_typed buf pos flen 2 flags sid 0 strict = -2) ∧
    (sid ≠ 0 → flen = 5 → be31 buf pos = sid →
      http2_checked_http2_validate_frame_payload_typed buf pos flen 2 flags sid 0 strict = -3) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hs0
    unfold http2_checked_http2_validate_frame_payload_typed
    rw [payload_precond_false buf pos flen 2 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
               show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
               show (2 : Int) ≠ 0 by omega, show (2 : Int) ≠ 1 by omega, hs0, ↓reduceDIte]
  · intro hs0 hne
    unfold http2_checked_http2_validate_frame_payload_typed
    rw [payload_precond_false buf pos flen 2 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
               show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
               show (2 : Int) ≠ 0 by omega, show (2 : Int) ≠ 1 by omega, hs0,
               hne, decide_false, Bool.not_false, ↓reduceDIte]
  · intro hs0 h5 hdep; subst h5
    unfold http2_checked_http2_validate_frame_payload_typed
    rw [payload_precond_false buf pos 5 2 flags sid 0 ⟨hspan.1, by omega⟩ (by omega) (by omega) hfl hs (by omega)]
    simp only [Bool.false_eq_true, show ¬ ((5 : Int) > 16777215) by omega,
               show ¬ ((5 : Int) > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
               show (2 : Int) ≠ 0 by omega, show (2 : Int) ≠ 1 by omega, hs0,
               decide_true, Bool.not_true, get_u31be_eq buf pos hspan.1 (by omega), hdep, ↓reduceDIte]

theorem http2_err_push_promise_len_pad_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ flen ≤ 16777215 ∧ pos + flen ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 0 ≤ sid ∧ sid ≤ 2147483647) :
    let lead := (if (flags / 8) % 2 = 1 then 1 else 0) + 4
    (sid % 2 = 1 → flen < lead →
      http2_checked_http2_validate_frame_payload_typed buf pos flen 5 flags sid 0 strict = -2) ∧
    (sid % 2 = 1 → lead ≤ flen → (flags / 8) % 2 = 1 → 5 + aU8VecRefTyped buf pos > flen →
      http2_checked_http2_validate_frame_payload_typed buf pos flen 5 flags sid 0 strict = -3) := by
  dsimp only
  refine ⟨?_, ?_⟩
  · intro hodd hlt
    unfold http2_checked_http2_validate_frame_payload_typed http2_checked_validate_push_promise_typed
    rw [payload_precond_false buf pos flen 5 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
               show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
               show (5 : Int) ≠ 0 by omega, show (5 : Int) ≠ 1 by omega, show (5 : Int) ≠ 2 by omega,
               show (5 : Int) ≠ 3 by omega, show (5 : Int) ≠ 4 by omega,
               fdiv_pos_eq flags 8 (by omega), fmod_pos_eq _ 2 (by omega),
               show sid % 2 ≠ 0 by omega, ↓reduceDIte]
    by_cases hp : (flags / 8) % 2 = 1 <;>
      simp only [hp, decide_true, decide_false, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte] at hlt ⊢ <;>
      simp only [hlt, ↓reduceDIte]
  · intro hodd hge hp hov
    unfold http2_checked_http2_validate_frame_payload_typed http2_checked_validate_push_promise_typed
    rw [payload_precond_false buf pos flen 5 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    simp only [hp, decide_true, ↓reduceIte] at hge
    simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
               show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
               show (5 : Int) ≠ 0 by omega, show (5 : Int) ≠ 1 by omega, show (5 : Int) ≠ 2 by omega,
               show (5 : Int) ≠ 3 by omega, show (5 : Int) ≠ 4 by omega,
               fdiv_pos_eq flags 8 (by omega), fmod_pos_eq _ 2 (by omega),
               show sid % 2 ≠ 0 by omega, hp, decide_true,
               show ¬ (flen < 1 + 4) by omega, get_u8_eq buf pos hspan.1 (by omega),
               show 1 + 4 + aU8VecRefTyped buf pos > flen by omega, ↓reduceDIte]

theorem http2_err_stream_zero_and_fixed_frames_exact (buf : List Int) (pos flen ftype flags sid : Int)
    (strict : Bool) (hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ flen ≤ 16777215 ∧ pos + flen ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 255) (hs : 0 ≤ sid ∧ sid ≤ 2147483647) :
    (sid = 0 →
      http2_checked_http2_validate_frame_payload_typed buf pos flen 3 flags sid 0 strict = -3) ∧
    (sid ≠ 0 →
      http2_checked_http2_validate_frame_payload_typed buf pos flen 4 flags sid 0 strict = -3) ∧
    (sid ≠ 0 →
      http2_checked_http2_validate_frame_payload_typed buf pos flen 6 flags sid 0 strict = -3) ∧
    (sid ≠ 0 →
      http2_checked_http2_validate_frame_payload_typed buf pos flen 7 flags sid 0 strict = -3) ∧
    (flen ≠ 4 →
      http2_checked_http2_validate_frame_payload_typed buf pos flen 8 flags sid 0 strict = -2) ∧
    (10 ≤ ftype ∧ ftype ≤ 255 →
      http2_checked_http2_validate_frame_payload_typed buf pos flen ftype flags sid 0 true = -3) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hs0
    unfold http2_checked_http2_validate_frame_payload_typed
    rw [payload_precond_false buf pos flen 3 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
               show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
               show (3 : Int) ≠ 0 by omega, show (3 : Int) ≠ 1 by omega, show (3 : Int) ≠ 2 by omega,
               hs0, ↓reduceDIte]
  · intro hs0
    unfold http2_checked_http2_validate_frame_payload_typed
    rw [payload_precond_false buf pos flen 4 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
               show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
               show (4 : Int) ≠ 0 by omega, show (4 : Int) ≠ 1 by omega, show (4 : Int) ≠ 2 by omega,
               show (4 : Int) ≠ 3 by omega, hs0, decide_false, Bool.not_false, ↓reduceDIte]
  · intro hs0
    unfold http2_checked_http2_validate_frame_payload_typed
    rw [payload_precond_false buf pos flen 6 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
               show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
               show (6 : Int) ≠ 0 by omega, show (6 : Int) ≠ 1 by omega, show (6 : Int) ≠ 2 by omega,
               show (6 : Int) ≠ 3 by omega, show (6 : Int) ≠ 4 by omega, show (6 : Int) ≠ 5 by omega,
               hs0, decide_false, Bool.not_false, ↓reduceDIte]
  · intro hs0
    unfold http2_checked_http2_validate_frame_payload_typed
    rw [payload_precond_false buf pos flen 7 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
               show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
               show (7 : Int) ≠ 0 by omega, show (7 : Int) ≠ 1 by omega, show (7 : Int) ≠ 2 by omega,
               show (7 : Int) ≠ 3 by omega, show (7 : Int) ≠ 4 by omega, show (7 : Int) ≠ 5 by omega,
               show (7 : Int) ≠ 6 by omega, hs0, decide_false, Bool.not_false, ↓reduceDIte]
  · intro hne
    unfold http2_checked_http2_validate_frame_payload_typed
    rw [payload_precond_false buf pos flen 8 flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
               show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
               show (8 : Int) ≠ 0 by omega, show (8 : Int) ≠ 1 by omega, show (8 : Int) ≠ 2 by omega,
               show (8 : Int) ≠ 3 by omega, show (8 : Int) ≠ 4 by omega, show (8 : Int) ≠ 5 by omega,
               show (8 : Int) ≠ 6 by omega, show (8 : Int) ≠ 7 by omega,
               hne, decide_false, Bool.not_false, ↓reduceDIte]
  · intro ht
    unfold http2_checked_http2_validate_frame_payload_typed
    rw [payload_precond_false buf pos flen ftype flags sid 0 ⟨hspan.1, by omega⟩ hspan.2.1 (by omega) hfl hs (by omega)]
    simp only [Bool.false_eq_true, show ¬ (flen > 16777215) by omega,
               show ¬ (flen > aU8VecLenTyped buf - pos) by omega, show ¬ ((0 : Int) > 0) by omega,
               show ftype ≠ 0 by omega, show ftype ≠ 1 by omega, show ftype ≠ 2 by omega,
               show ftype ≠ 3 by omega, show ftype ≠ 4 by omega, show ftype ≠ 5 by omega,
               show ftype ≠ 6 by omega, show ftype ≠ 7 by omega, show ftype ≠ 8 by omega,
               show ftype ≠ 9 by omega, ↓reduceDIte]

theorem http2_err_settings_payload_oob (buf : List Int) (pos flen : Int)
    (hbad : flen < 0 ∨ pos < 0 ∨ pos > aU8VecLenTyped buf ∨ flen > aU8VecLenTyped buf - pos) :
    http2_checked_http2_validate_settings_payload_typed buf pos flen = -1 := by
  unfold http2_checked_http2_validate_settings_payload_typed
  have h1 : (if _h : flen < 0 then true else !http2_checked_check_span_typed (aU8VecLenTyped buf) pos flen) = true := by
    by_cases hf : flen < 0
    · simp only [hf, ↓reduceDIte]
    · simp only [hf, ↓reduceDIte]
      cases h : http2_checked_check_span_typed (aU8VecLenTyped buf) pos flen
      · rfl
      · have := (check_span_iff _ _ _).1 h; omega
  simp only [h1, ↓reduceDIte]

theorem http2_err_validate_frame_exact (buf : List Int) (pos end_ mfs expectCont : Int) (strict : Bool) :
    (¬ (16384 ≤ mfs ∧ mfs ≤ 16777215) →
      http2_checked_http2_validate_frame_typed buf pos end_ mfs expectCont strict = -1) ∧
    (16384 ≤ mfs ∧ mfs ≤ 16777215 → (pos < 0 ∨ end_ < 0 ∨ pos > end_ ∨ end_ > aU8VecLenTyped buf) →
      http2_checked_http2_validate_frame_typed buf pos end_ mfs expectCont strict = -1) ∧
    (16384 ≤ mfs ∧ mfs ≤ 16777215 → 0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf ∧ end_ - pos < 9 →
      http2_checked_http2_validate_frame_typed buf pos end_ mfs expectCont strict = -1) ∧
    (16384 ≤ mfs ∧ mfs ≤ 16777215 → 0 ≤ pos ∧ pos + 9 ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf →
      be24 buf pos > mfs →
      http2_checked_http2_validate_frame_typed buf pos end_ mfs expectCont strict = -2) ∧
    (16384 ≤ mfs ∧ mfs ≤ 16777215 → 0 ≤ pos ∧ pos + 9 ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf →
      be24 buf pos ≤ mfs → be24 buf pos > end_ - (pos + 9) →
      http2_checked_http2_validate_frame_typed buf pos end_ mfs expectCont strict = -1) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold http2_checked_http2_validate_frame_typed
    have hm : http2_checked_http2_valid_max_frame_size_p_typed mfs = false := by
      cases h : http2_checked_http2_valid_max_frame_size_p_typed mfs
      · rfl
      · exact False.elim (hbad ((http2_valid_max_frame_size_exact mfs).1 h))
    simp only [hm, Bool.not_false, ↓reduceDIte]
  · intro hmfs hbad
    unfold http2_checked_http2_validate_frame_typed
    have hm := (http2_valid_max_frame_size_exact mfs).2 hmfs
    have hb : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
        (decide (end_ > aU8VecLenTyped buf))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hm, Bool.not_true, Bool.false_eq_true, hb, ↓reduceDIte]
  · intro hmfs hbd
    unfold http2_checked_http2_validate_frame_typed
    have hm := (http2_valid_max_frame_size_exact mfs).2 hmfs
    have hb : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
        (decide (end_ > aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hm, Bool.not_true, Bool.false_eq_true, hb, hbd.2.2.2, ↓reduceDIte]
  · intro hmfs hbd hov
    unfold http2_checked_http2_validate_frame_typed
    have hm := (http2_valid_max_frame_size_exact mfs).2 hmfs
    have hb : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
        (decide (end_ > aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hm, Bool.not_true, Bool.false_eq_true, hb, show ¬ (end_ - pos < 9) by omega,
               get_u24be_eq buf pos hbd.1 (by omega), hov, ↓reduceDIte]
  · intro hmfs hbd hle hov
    unfold http2_checked_http2_validate_frame_typed
    have hm := (http2_valid_max_frame_size_exact mfs).2 hmfs
    have hb : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
        (decide (end_ > aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hm, Bool.not_true, Bool.false_eq_true, hb, show ¬ (end_ - pos < 9) by omega,
               get_u24be_eq buf pos hbd.1 (by omega), show ¬ (be24 buf pos > mfs) by omega, hov, ↓reduceDIte]

theorem http2_err_validate_stream_exact (buf : List Int) (off n pos end_ mfs maxFrames expectCont rem : Int)
    (strict : Bool) (hrem : 0 ≤ rem) :
    (¬ (16384 ≤ mfs ∧ mfs ≤ 16777215) →
      http2_checked_http2_validate_stream_typed buf off n mfs maxFrames strict = -1) ∧
    (16384 ≤ mfs ∧ mfs ≤ 16777215 → maxFrames < 0 →
      http2_checked_http2_validate_stream_typed buf off n mfs maxFrames strict = -1) ∧
    (16384 ≤ mfs ∧ mfs ≤ 16777215 → 0 ≤ maxFrames →
      (off < 0 ∨ n < 0 ∨ off > aU8VecLenTyped buf ∨ n > aU8VecLenTyped buf - off) →
      http2_checked_http2_validate_stream_typed buf off n mfs maxFrames strict = -1) ∧
    (pos ≠ end_ → rem = 0 →
      http2_checked_validate_stream_loop_typed buf pos end_ mfs strict expectCont rem hrem = -5) ∧
    (pos ≠ end_ → 1 ≤ rem →
      (pos < 0 ∨ pos > end_ ∨ end_ > aU8VecLenTyped buf ∨ end_ - pos < 9) →
      http2_checked_validate_stream_loop_typed buf pos end_ mfs strict expectCont rem hrem = -1) ∧
    (pos ≠ end_ → 1 ≤ rem → 0 ≤ pos ∧ pos + 9 ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf →
      be24 buf pos > mfs →
      http2_checked_validate_stream_loop_typed buf pos end_ mfs strict expectCont rem hrem = -2) ∧
    (pos ≠ end_ → 1 ≤ rem → 0 ≤ pos ∧ pos + 9 ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf →
      be24 buf pos ≤ mfs → be24 buf pos > end_ - (pos + 9) →
      http2_checked_validate_stream_loop_typed buf pos end_ mfs strict expectCont rem hrem = -1) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold http2_checked_http2_validate_stream_typed
    have hm : http2_checked_http2_valid_max_frame_size_p_typed mfs = false := by
      cases h : http2_checked_http2_valid_max_frame_size_p_typed mfs
      · rfl
      · exact False.elim (hbad ((http2_valid_max_frame_size_exact mfs).1 h))
    simp only [hm, Bool.not_false, ↓reduceDIte]
  · intro hmfs hmf
    unfold http2_checked_http2_validate_stream_typed
    simp only [(http2_valid_max_frame_size_exact mfs).2 hmfs, Bool.not_true, Bool.false_eq_true, hmf, ↓reduceDIte]
  · intro hmfs hmf hbad
    unfold http2_checked_http2_validate_stream_typed
    have hcs : http2_checked_check_span_typed (aU8VecLenTyped buf) off n = false := by
      cases h : http2_checked_check_span_typed (aU8VecLenTyped buf) off n
      · rfl
      · have := (check_span_iff _ _ _).1 h; omega
    simp only [(http2_valid_max_frame_size_exact mfs).2 hmfs, Bool.not_true, Bool.false_eq_true,
               show ¬ (maxFrames < 0) by omega, hcs, Bool.not_false, ↓reduceDIte]
  · intro hne hr0; subst hr0
    rw [http2_checked_validate_stream_loop_typed]
    simp only [hne, show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
  · intro hne hr1 hbad
    rw [http2_checked_validate_stream_loop_typed]
    have hb : ((((decide (pos < 0)) || (decide (pos > end_))) ||
        (decide (end_ > aU8VecLenTyped buf))) || (decide (end_ - pos < 9))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hne, show ¬ (rem ≤ 0) by omega, hb, ↓reduceDIte]
  · intro hne hr1 hbd hov
    rw [http2_checked_validate_stream_loop_typed]
    have hb : ((((decide (pos < 0)) || (decide (pos > end_))) ||
        (decide (end_ > aU8VecLenTyped buf))) || (decide (end_ - pos < 9))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hne, show ¬ (rem ≤ 0) by omega, hb, Bool.false_eq_true,
               get_u24be_eq buf pos hbd.1 (by omega), hov, ↓reduceDIte]
  · intro hne hr1 hbd hle hov
    rw [http2_checked_validate_stream_loop_typed]
    have hb : ((((decide (pos < 0)) || (decide (pos > end_))) ||
        (decide (end_ > aU8VecLenTyped buf))) || (decide (end_ - pos < 9))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hne, show ¬ (rem ≤ 0) by omega, hb, Bool.false_eq_true,
               get_u24be_eq buf pos hbd.1 (by omega), show ¬ (be24 buf pos > mfs) by omega, hov, ↓reduceDIte]

theorem http2_err_frame_and_stream_propagate_payload_err
    (buf : List Int) (pos end_ mfs expectCont rem : Int) (strict : Bool) (hrem : 0 ≤ rem)
    (hmfs : 16384 ≤ mfs ∧ mfs ≤ 16777215)
    (hbd : 0 ≤ pos ∧ pos + 9 ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf)
    (hle : be24 buf pos ≤ mfs) (hfit : be24 buf pos ≤ end_ - (pos + 9))
    (herr : http2_checked_http2_validate_frame_payload_typed buf (pos + 9) (be24 buf pos)
      (aU8VecRefTyped buf (pos + 3)) (aU8VecRefTyped buf (pos + 4)) (be31 buf (pos + 5))
      expectCont strict < 0) :
    http2_checked_http2_validate_frame_typed buf pos end_ mfs expectCont strict =
      http2_checked_http2_validate_frame_payload_typed buf (pos + 9) (be24 buf pos)
        (aU8VecRefTyped buf (pos + 3)) (aU8VecRefTyped buf (pos + 4)) (be31 buf (pos + 5))
        expectCont strict ∧
    (1 ≤ rem →
      http2_checked_validate_stream_loop_typed buf pos end_ mfs strict expectCont rem hrem =
        http2_checked_http2_validate_frame_payload_typed buf (pos + 9) (be24 buf pos)
          (aU8VecRefTyped buf (pos + 3)) (aU8VecRefTyped buf (pos + 4)) (be31 buf (pos + 5))
          expectCont strict) := by
  refine ⟨?_, ?_⟩
  · unfold http2_checked_http2_validate_frame_typed
    have hm := (http2_valid_max_frame_size_exact mfs).2 hmfs
    have hb : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
        (decide (end_ > aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hm, Bool.not_true, Bool.false_eq_true, hb, show ¬ (end_ - pos < 9) by omega,
               get_u24be_eq buf pos hbd.1 (by omega), get_u8_eq buf (pos + 3) (by omega) (by omega),
               get_u8_eq buf (pos + 4) (by omega) (by omega), get_u31be_eq buf (pos + 5) (by omega) (by omega),
               show ¬ (be24 buf pos > mfs) by omega, show ¬ (be24 buf pos > end_ - (pos + 9)) by omega,
               herr, ↓reduceDIte]
  · intro hr1
    rw [http2_checked_validate_stream_loop_typed]
    have hb : ((((decide (pos < 0)) || (decide (pos > end_))) ||
        (decide (end_ > aU8VecLenTyped buf))) || (decide (end_ - pos < 9))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [show pos ≠ end_ by omega, show ¬ (rem ≤ 0) by omega, hb, Bool.false_eq_true,
               get_u24be_eq buf pos hbd.1 (by omega), get_u8_eq buf (pos + 3) (by omega) (by omega),
               get_u8_eq buf (pos + 4) (by omega) (by omega), get_u31be_eq buf (pos + 5) (by omega) (by omega),
               show ¬ (be24 buf pos > mfs) by omega, show ¬ (be24 buf pos > end_ - (pos + 9)) by omega,
               herr, ↓reduceDIte]

private theorem validate_settings_loop_le_zero (buf : List Int) (k : Nat) (p : Int) :
    http2_checked_validate_settings_loop_typed buf p (k : Int) (by omega) ≤ 0 := by
  induction k generalizing p with
  | zero => rw [http2_checked_validate_settings_loop_typed]; simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]; omega
  | succ k ih =>
    rw [http2_checked_validate_settings_loop_typed]
    simp only [show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega,
               show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega, ↓reduceDIte]
    by_cases he : http2_checked_http2_setting_err_typed (http2_checked_get_u16be_typed buf p)
        (http2_checked_get_u32be_typed buf (p + 2)) < 0
    · simp only [he, ↓reduceDIte]; omega
    · simp only [he, ↓reduceDIte]; exact ih (p + 6)

private theorem validate_frame_payload_le_zero (buf : List Int) (pos flen ftype flags sid expectCont : Int)
    (strict : Bool) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen ftype flags sid expectCont strict ≤ 0 := by
  unfold http2_checked_http2_validate_frame_payload_typed
  by_cases hpre : ((((((((((decide (flen < 0) || decide (pos < 0)) || decide (pos > aU8VecLenTyped buf)) ||
      decide (ftype < 0)) || decide (ftype > 255)) || decide (flags < 0)) ||
      decide (flags > 255)) || decide (sid < 0)) || decide (sid > 2147483647)) ||
      decide (expectCont < 0)) || decide (expectCont > 2147483647)) = true
  · simp only [hpre, ↓reduceDIte]; omega
  · have hpf_f := Bool.eq_false_iff.mpr hpre
    have hpf := (payload_precond_iff buf pos flen ftype flags sid expectCont).1 hpf_f
    rw [hpf_f]; simp only [Bool.false_eq_true, ↓reduceDIte]
    by_cases hf24 : flen > 16777215
    · simp only [hf24, ↓reduceDIte]; omega
    · simp only [hf24, ↓reduceDIte]
      by_cases hoob : flen > aU8VecLenTyped buf - pos
      · simp only [hoob, ↓reduceDIte]; omega
      · simp only [hoob, ↓reduceDIte]
        by_cases hec : expectCont > 0
        · simp only [hec, ↓reduceDIte]; by_cases h : (decide (ftype = 9) && decide (sid = expectCont)) = true <;> simp [h]
        · simp only [hec, ↓reduceDIte]
          by_cases h0 : ftype = 0
          · simp only [h0, ↓reduceDIte]; unfold http2_checked_validate_data_typed
            dsimp only; repeat (first | omega | split)
          · simp only [h0, ↓reduceDIte]
            by_cases h1 : ftype = 1
            · simp only [h1, ↓reduceDIte]; unfold http2_checked_validate_headers_typed
              dsimp only; repeat (first | omega | split)
            · simp only [h1, ↓reduceDIte]
              by_cases h2 : ftype = 2
              · simp only [h2, ↓reduceDIte]; by_cases a : sid = 0 <;> by_cases b : flen = 5 <;>
                  by_cases c : http2_checked_get_u31be_typed buf pos = sid <;> simp [a, b, c]
              · simp only [h2, ↓reduceDIte]
                by_cases h3 : ftype = 3
                · simp only [h3, ↓reduceDIte]; by_cases a : sid = 0 <;> by_cases b : flen = 4 <;> simp [a, b]
                · simp only [h3, ↓reduceDIte]
                  by_cases h4 : ftype = 4
                  · simp only [h4, ↓reduceDIte]
                    by_cases a : sid = 0
                    · simp only [a, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
                      by_cases b : Int.fmod flags 2 = 1
                      · simp only [b, ↓reduceDIte]; by_cases c : flen = 0 <;> simp [c]
                      · simp only [b, ↓reduceDIte]; unfold http2_checked_http2_validate_settings_payload_typed
                        by_cases c1 : (if _h : flen < 0 then true else !http2_checked_check_span_typed (aU8VecLenTyped buf) pos flen) = true
                        · simp only [c1, ↓reduceDIte]; omega
                        · simp only [c1, Bool.false_eq_true, ↓reduceDIte]
                          by_cases c2 : Int.fmod flen 6 = 0
                          · simp only [c2, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
                            have hnn : 0 ≤ Int.fdiv flen 6 := by rw [fdiv_pos_eq flen 6 (by omega)]; omega
                            have hk := validate_settings_loop_le_zero buf (Int.fdiv flen 6).toNat pos
                            simp only [show ((Int.fdiv flen 6).toNat : Int) = Int.fdiv flen 6 by omega] at hk
                            exact hk
                          · simp only [c2, decide_false, Bool.not_false, ↓reduceDIte]; omega
                    · simp only [a, decide_false, Bool.not_false, ↓reduceDIte]; omega
                  · simp only [h4, ↓reduceDIte]
                    by_cases h5 : ftype = 5
                    · simp only [h5, ↓reduceDIte]; unfold http2_checked_validate_push_promise_typed
                      dsimp only; repeat (first | omega | split)
                    · simp only [h5, ↓reduceDIte]
                      by_cases h6 : ftype = 6
                      · simp only [h6, ↓reduceDIte]; by_cases a : sid = 0 <;> by_cases b : flen = 8 <;> simp [a, b]
                      · simp only [h6, ↓reduceDIte]
                        by_cases h7 : ftype = 7
                        · simp only [h7, ↓reduceDIte]; by_cases a : sid = 0 <;> by_cases b : flen < 8 <;> simp [a, b]
                        · simp only [h7, ↓reduceDIte]
                          by_cases h8 : ftype = 8
                          · simp only [h8, ↓reduceDIte]; by_cases a : flen = 4 <;>
                              by_cases b : http2_checked_get_u31be_typed buf pos = 0 <;> simp [a, b]
                          · simp only [h8, ↓reduceDIte]
                            by_cases h9 : ftype = 9
                            · simp only [h9, ↓reduceDIte]; omega
                            · simp only [h9, ↓reduceDIte]; cases strict <;> simp

private theorem valid_frame_next_cont_eq {buf : List Int} {pos flen ftype flags sid expectCont nextCont : Int}
    {strict : Bool} (h : Http2ValidFrame buf pos flen ftype flags sid expectCont strict nextCont) :
    nextCont = http2_checked_http2_next_cont_sid_typed ftype flags sid expectCont := by
  cases h with
  | data _ _ _ _ ht _ | priority _ _ _ _ ht _ | rst_stream _ _ _ _ ht
  | settings_ack _ _ _ _ ht | settings_vals _ _ _ _ ht _
  | ping _ _ _ _ ht | goaway _ _ _ _ ht | window_update _ _ _ _ ht _ =>
    subst ht; unfold http2_checked_http2_next_cont_sid_typed; simp
  | unknown_ext _ _ _ _ ht _ =>
    unfold http2_checked_http2_next_cont_sid_typed
    simp [show ftype ≠ 1 by omega, show ftype ≠ 5 by omega, show ftype ≠ 9 by omega]
  | headers _ _ _ _ ht _ _ _ =>
    subst ht; unfold http2_checked_http2_next_cont_sid_typed
    simp only [fdiv_pos_eq flags 4 (by omega), fmod_pos_eq _ 2 (by omega), decide_true, Bool.true_or, ↓reduceDIte]
    by_cases heh : (flags / 4) % 2 = 1 <;> simp [heh]
  | push_promise _ _ _ _ ht _ _ _ =>
    subst ht; unfold http2_checked_http2_next_cont_sid_typed
    simp only [fdiv_pos_eq flags 4 (by omega), fmod_pos_eq _ 2 (by omega), decide_true, Bool.or_true, ↓reduceDIte]
    by_cases heh : (flags / 4) % 2 = 1 <;> simp [heh]
  | continuation _ _ _ _ ht =>
    subst ht; unfold http2_checked_http2_next_cont_sid_typed
    simp only [fdiv_pos_eq flags 4 (by omega), fmod_pos_eq _ 2 (by omega),
               show (9 : Int) ≠ 1 by omega, show (9 : Int) ≠ 5 by omega, decide_false, Bool.or_self,
               Bool.false_eq_true, ↓reduceDIte]
    by_cases heh : (flags / 4) % 2 = 1 <;> simp [heh]

theorem http2_validate_frame_payload_iff (buf : List Int) (pos flen ftype flags sid expectCont : Int)
    (strict : Bool) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen ftype flags sid expectCont strict = 0 ↔
      Http2ValidFrame buf pos flen ftype flags sid expectCont strict
        (http2_checked_http2_next_cont_sid_typed ftype flags sid expectCont) := by
  constructor
  · intro h0
    by_cases hpre : ((((((((((decide (flen < 0) || decide (pos < 0)) || decide (pos > aU8VecLenTyped buf)) ||
        decide (ftype < 0)) || decide (ftype > 255)) || decide (flags < 0)) ||
        decide (flags > 255)) || decide (sid < 0)) || decide (sid > 2147483647)) ||
        decide (expectCont < 0)) || decide (expectCont > 2147483647)) = true
    · unfold http2_checked_http2_validate_frame_payload_typed at h0; simp only [hpre, ↓reduceDIte] at h0; omega
    · have ⟨hpos, hflen, ht, hfl, hs, hec⟩ :=
        (payload_precond_iff buf pos flen ftype flags sid expectCont).1 (Bool.eq_false_iff.mpr hpre)
      by_cases hf24 : flen > 16777215
      · have := http2_validate_frame_payload_rejects_oversize_flen buf pos flen ftype flags sid expectCont strict
            hpos hf24 ht hfl hs hec
        omega
      · by_cases hoob : flen > aU8VecLenTyped buf - pos
        · have := http2_validate_frame_payload_rejects_oob buf pos flen ftype flags sid expectCont strict
              (Or.inr (Or.inr (Or.inr ⟨by omega, hoob⟩)))
          omega
        · have hspan : 0 ≤ pos ∧ 0 ≤ flen ∧ pos + flen ≤ aU8VecLenTyped buf := ⟨hpos.1, hflen, by omega⟩
          have hspan24 : 0 ≤ pos ∧ 0 ≤ flen ∧ flen ≤ 16777215 ∧ pos + flen ≤ aU8VecLenTyped buf :=
            ⟨hpos.1, hflen, by omega, by omega⟩
          by_cases hgt : expectCont > 0
          · have hcl := (http2_continuation_lockout_exact buf pos flen ftype flags sid expectCont strict
                hspan ht hfl hs hec).1 hgt
            have ⟨_, hf9, hse⟩ := hcl.1.1 h0
            subst hf9; rw [hcl.2 rfl]
            exact Http2ValidFrame.continuation hspan24 hfl ⟨by omega, hs.2⟩ hse.symm rfl
          · have he0 : expectCont = 0 := by omega
            subst he0
            by_cases h0t : ftype = 0
            · subst h0t
              have hd := (http2_data_frame_exact buf pos flen flags sid strict hspan hfl hs).1 h0
              have hn : http2_checked_http2_next_cont_sid_typed 0 flags sid 0 = 0 := by
                unfold http2_checked_http2_next_cont_sid_typed; simp
              rw [hn]; exact Http2ValidFrame.data hspan24 hfl ⟨hd.2.1, hs.2⟩ rfl rfl hd.2.2
            · by_cases h1t : ftype = 1
              · subst h1t
                have hh := http2_headers_frame_exact buf pos flen flags sid strict hspan hfl hs
                have hd := hh.1.1 h0; rw [hh.2]
                exact Http2ValidFrame.headers hspan24 hfl ⟨hd.2.1, hs.2⟩ rfl rfl hd.2.2.1 hd.2.2.2.1 hd.2.2.2.2
              · by_cases h2t : ftype = 2
                · subst h2t
                  have hd := (http2_priority_frame_exact buf pos flen flags sid strict hspan hfl hs).1 h0
                  have hn : http2_checked_http2_next_cont_sid_typed 2 flags sid 0 = 0 := by
                    unfold http2_checked_http2_next_cont_sid_typed; simp
                  rw [hn]; exact Http2ValidFrame.priority ⟨hspan.1, hd.2.1, by omega⟩ hfl ⟨hd.1, hs.2⟩ rfl rfl hd.2.2
                · by_cases h3t : ftype = 3
                  · subst h3t
                    have hd := (http2_rst_stream_frame_exact buf pos flen flags sid strict hspan hfl hs).1 h0
                    have hn : http2_checked_http2_next_cont_sid_typed 3 flags sid 0 = 0 := by
                      unfold http2_checked_http2_next_cont_sid_typed; simp
                    rw [hn]; exact Http2ValidFrame.rst_stream ⟨hspan.1, hd.2, by omega⟩ hfl ⟨hd.1, hs.2⟩ rfl rfl
                  · by_cases h4t : ftype = 4
                    · subst h4t
                      have hd := (http2_settings_frame_exact buf pos flen flags sid strict hspan hfl hs).1 h0
                      have hn : http2_checked_http2_next_cont_sid_typed 4 flags sid 0 = 0 := by
                        unfold http2_checked_http2_next_cont_sid_typed; simp
                      rw [hn]; rcases hd.2.2 with ⟨ha, hf⟩ | ⟨ha, hp⟩
                      · exact Http2ValidFrame.settings_ack ⟨hspan.1, hf, by omega⟩ ⟨hfl.1, hfl.2, ha⟩ hd.2.1 rfl rfl
                      · exact Http2ValidFrame.settings_vals hspan24 ⟨hfl.1, hfl.2, ha⟩ hd.2.1 rfl rfl hp
                    · by_cases h5t : ftype = 5
                      · subst h5t
                        have hh := http2_push_promise_frame_exact buf pos flen flags sid strict hspan hfl hs
                        have hd := hh.1.1 h0; rw [hh.2]
                        exact Http2ValidFrame.push_promise hspan24 hfl ⟨hd.2.1, hs.2, hd.2.2.1⟩ rfl rfl hd.2.2.2.1 hd.2.2.2.2.1 hd.2.2.2.2.2
                      · by_cases h6t : ftype = 6
                        · subst h6t
                          have hd := (http2_ping_frame_exact buf pos flen flags sid strict hspan hfl hs).1 h0
                          have hn : http2_checked_http2_next_cont_sid_typed 6 flags sid 0 = 0 := by
                            unfold http2_checked_http2_next_cont_sid_typed; simp
                          rw [hn]; exact Http2ValidFrame.ping ⟨hspan.1, hd.2, by omega⟩ hfl hd.1 rfl rfl
                        · by_cases h7t : ftype = 7
                          · subst h7t
                            have hd := (http2_goaway_frame_exact buf pos flen flags sid strict hspan hfl hs).1 h0
                            have hn : http2_checked_http2_next_cont_sid_typed 7 flags sid 0 = 0 := by
                              unfold http2_checked_http2_next_cont_sid_typed; simp
                            rw [hn]; exact Http2ValidFrame.goaway ⟨hspan.1, hd.2.1, hd.2.2, hspan.2.2⟩ hfl hd.1 rfl rfl
                          · by_cases h8t : ftype = 8
                            · subst h8t
                              have hd := (http2_window_update_frame_exact buf pos flen flags sid strict hspan hfl hs).1 h0
                              have hn : http2_checked_http2_next_cont_sid_typed 8 flags sid 0 = 0 := by
                                unfold http2_checked_http2_next_cont_sid_typed; simp
                              rw [hn]; exact Http2ValidFrame.window_update ⟨hspan.1, hd.1, by omega⟩ hfl hs rfl rfl hd.2
                            · by_cases h9t : ftype = 9
                              · subst h9t
                                have := (http2_continuation_lockout_exact buf pos flen 9 flags sid 0 strict
                                    hspan (by omega) hfl hs (by omega)).2 rfl rfl (by omega)
                                omega
                              · have hd := (http2_unknown_frame_policy_exact buf pos flen ftype flags sid strict
                                    hspan ⟨by omega, ht.2⟩ hfl hs).1 h0
                                have hn : http2_checked_http2_next_cont_sid_typed ftype flags sid 0 = 0 := by
                                  unfold http2_checked_http2_next_cont_sid_typed
                                  simp [show ftype ≠ 1 by omega, show ftype ≠ 5 by omega, show ftype ≠ 9 by omega]
                                rw [hn]; exact Http2ValidFrame.unknown_ext hspan24 hfl hs rfl ⟨by omega, ht.2⟩ hd.2
  · intro hv
    generalize hnc : http2_checked_http2_next_cont_sid_typed ftype flags sid expectCont = nc at hv
    cases hv with
    | data hspan hfl hs hec ht hpad =>
      subst hec ht; exact (http2_data_frame_exact buf pos flen flags sid strict ⟨hspan.1, hspan.2.1, hspan.2.2.2⟩ hfl ⟨by omega, hs.2⟩).2 ⟨hspan.2.2.1, hs.1, hpad⟩
    | headers hspan hfl hs hec ht hlead hpad hprio =>
      subst hec ht; exact (http2_headers_frame_exact buf pos flen flags sid strict ⟨hspan.1, hspan.2.1, hspan.2.2.2⟩ hfl ⟨by omega, hs.2⟩).1.2 ⟨hspan.2.2.1, hs.1, hlead, hpad, hprio⟩
    | priority hspan hfl hs hec ht hdep =>
      subst hec ht; exact (http2_priority_frame_exact buf pos flen flags sid strict ⟨hspan.1, by omega, by omega⟩ hfl ⟨by omega, hs.2⟩).2 ⟨hs.1, hspan.2.1, hdep⟩
    | rst_stream hspan hfl hs hec ht =>
      subst hec ht; exact (http2_rst_stream_frame_exact buf pos flen flags sid strict ⟨hspan.1, by omega, by omega⟩ hfl ⟨by omega, hs.2⟩).2 ⟨hs.1, hspan.2.1⟩
    | settings_ack hspan hfl hs hec ht =>
      subst hec ht; exact (http2_settings_frame_exact buf pos flen flags sid strict ⟨hspan.1, by omega, by omega⟩ ⟨hfl.1, hfl.2.1⟩ ⟨by omega, by omega⟩).2 ⟨by omega, hs, Or.inl ⟨hfl.2.2, hspan.2.1⟩⟩
    | settings_vals hspan hfl hs hec ht hp =>
      subst hec ht; exact (http2_settings_frame_exact buf pos flen flags sid strict ⟨hspan.1, hspan.2.1, hspan.2.2.2⟩ ⟨hfl.1, hfl.2.1⟩ ⟨by omega, by omega⟩).2 ⟨hspan.2.2.1, hs, Or.inr ⟨hfl.2.2, hp⟩⟩
    | push_promise hspan hfl hs hec ht hlead hpad hprom =>
      subst hec ht; exact (http2_push_promise_frame_exact buf pos flen flags sid strict ⟨hspan.1, hspan.2.1, hspan.2.2.2⟩ hfl ⟨by omega, hs.2.1⟩).1.2 ⟨hspan.2.2.1, hs.1, hs.2.2, hlead, hpad, hprom⟩
    | ping hspan hfl hs hec ht =>
      subst hec ht; exact (http2_ping_frame_exact buf pos flen flags sid strict ⟨hspan.1, by omega, by omega⟩ hfl ⟨by omega, by omega⟩).2 ⟨hs, hspan.2.1⟩
    | goaway hspan hfl hs hec ht =>
      subst hec ht; exact (http2_goaway_frame_exact buf pos flen flags sid strict ⟨hspan.1, by omega, hspan.2.2.2⟩ hfl ⟨by omega, by omega⟩).2 ⟨hs, hspan.2.1, hspan.2.2.1⟩
    | window_update hspan hfl hs hec ht hinc =>
      subst hec ht; exact (http2_window_update_frame_exact buf pos flen flags sid strict ⟨hspan.1, by omega, by omega⟩ hfl hs).2 ⟨hspan.2.1, hinc⟩
    | continuation hspan hfl hs hec ht =>
      subst hec ht
      exact ((http2_continuation_lockout_exact buf pos flen 9 flags expectCont expectCont strict ⟨hspan.1, hspan.2.1, hspan.2.2.2⟩ (by omega) hfl ⟨by omega, hs.2⟩ ⟨by omega, hs.2⟩).1 (by omega)).1.2 ⟨hspan.2.2.1, rfl, rfl⟩
    | unknown_ext hspan hfl hs hec ht hperm =>
      subst hec; exact (http2_unknown_frame_policy_exact buf pos flen ftype flags sid strict ⟨hspan.1, hspan.2.1, hspan.2.2.2⟩ ht hfl hs).2 ⟨hspan.2.2.1, hperm⟩

theorem http2_validate_frame_sound_and_complete (buf : List Int) (pos end_ mfs expectCont : Int)
    (strict : Bool) (r : Int) :
    (http2_checked_http2_validate_frame_typed buf pos end_ mfs expectCont strict = r ∧ r ≥ 0) ↔
      ∃ flen ftype flags sid nextCont,
        r = pos + 9 + flen ∧
        Http2ValidHeader buf pos end_ mfs flen ftype flags sid ∧
        Http2ValidFrame buf (pos + 9) flen ftype flags sid expectCont strict nextCont := by
  unfold http2_checked_http2_validate_frame_typed
  by_cases hmfs : 16384 ≤ mfs ∧ mfs ≤ 16777215
  · have hm : http2_checked_http2_valid_max_frame_size_p_typed mfs = true :=
      (http2_valid_max_frame_size_exact mfs).2 hmfs
    simp only [hm, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    by_cases hbd : 0 ≤ pos ∧ pos + 9 ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf
    · have hb1 : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) || (decide (end_ > aU8VecLenTyped buf))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hb1, Bool.false_eq_true, show ¬ (end_ - pos < 9) by omega, ↓reduceDIte,
                 get_u24be_eq buf pos hbd.1 (by omega), get_u8_eq buf (pos + 3) (by omega) (by omega),
                 get_u8_eq buf (pos + 4) (by omega) (by omega), get_u31be_eq buf (pos + 5) (by omega) (by omega)]
      by_cases hfl1 : be24 buf pos > mfs
      · simp only [hfl1, ↓reduceDIte]; constructor
        · intro ⟨hr, hnn⟩; omega
        · intro ⟨flen, _, _, _, _, _, hhdr, _⟩; unfold Http2ValidHeader at hhdr; omega
      · simp only [hfl1, ↓reduceDIte]
        by_cases hfl2 : be24 buf pos > end_ - (pos + 9)
        · simp only [hfl2, ↓reduceDIte]; constructor
          · intro ⟨hr, hnn⟩; omega
          · intro ⟨flen, _, _, _, _, _, hhdr, _⟩; unfold Http2ValidHeader at hhdr; omega
        · simp only [hfl2, ↓reduceDIte]
          have hle := validate_frame_payload_le_zero buf (pos + 9) (be24 buf pos)
            (aU8VecRefTyped buf (pos + 3)) (aU8VecRefTyped buf (pos + 4)) (be31 buf (pos + 5)) expectCont strict
          have hb24 := be24_bounds buf pos
          constructor
          · intro ⟨hr, hnn⟩
            by_cases herr : http2_checked_http2_validate_frame_payload_typed buf (pos + 9) (be24 buf pos)
                (aU8VecRefTyped buf (pos + 3)) (aU8VecRefTyped buf (pos + 4)) (be31 buf (pos + 5)) expectCont strict < 0
            · simp only [herr, ↓reduceDIte] at hr; omega
            · simp only [herr, ↓reduceDIte] at hr
              have h0 : http2_checked_http2_validate_frame_payload_typed buf (pos + 9) (be24 buf pos)
                  (aU8VecRefTyped buf (pos + 3)) (aU8VecRefTyped buf (pos + 4)) (be31 buf (pos + 5)) expectCont strict = 0 := by omega
              refine ⟨be24 buf pos, aU8VecRefTyped buf (pos + 3), aU8VecRefTyped buf (pos + 4), be31 buf (pos + 5), _,
                      hr.symm, ⟨hmfs.1, hmfs.2, hbd.1, hbd.2.1, hbd.2.2, rfl, by omega, by omega, rfl, rfl, rfl⟩,
                      (http2_validate_frame_payload_iff ..).1 h0⟩
          · intro ⟨flen, ftype, flags, sid, nextCont, hr, hhdr, hfr⟩
            unfold Http2ValidHeader at hhdr
            rcases hhdr with ⟨_, _, _, _, _, hflen, _, _, hft, hfl, hsid⟩
            subst hflen hft hfl hsid
            have hnc := valid_frame_next_cont_eq hfr; subst hnc
            have h0 := (http2_validate_frame_payload_iff ..).2 hfr
            simp only [h0, show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte]
            exact ⟨hr.symm, by omega⟩
    · by_cases h1 : ((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
          (decide (end_ > aU8VecLenTyped buf))) = true
      · simp only [h1, ↓reduceDIte]; constructor
        · intro ⟨hr, hnn⟩; omega
        · intro ⟨_, _, _, _, _, _, hhdr, _⟩; unfold Http2ValidHeader at hhdr; omega
      · have hlt9 : end_ - pos < 9 := by
          simp only [Bool.or_eq_true, decide_eq_true_eq] at h1; omega
        simp only [h1, Bool.false_eq_true, hlt9, ↓reduceDIte]; constructor
        · intro ⟨hr, hnn⟩; omega
        · intro ⟨_, _, _, _, _, _, hhdr, _⟩; unfold Http2ValidHeader at hhdr; omega
  · have hm : http2_checked_http2_valid_max_frame_size_p_typed mfs = false := by
      cases h : http2_checked_http2_valid_max_frame_size_p_typed mfs
      · rfl
      · exact False.elim (hmfs ((http2_valid_max_frame_size_exact mfs).1 h))
    simp only [hm, Bool.not_false, ↓reduceDIte]; constructor
    · intro ⟨hr, hnn⟩; omega
    · intro ⟨_, _, _, _, _, _, hhdr, _⟩; unfold Http2ValidHeader at hhdr; omega

private theorem validate_stream_loop_iff (k : Nat) (buf : List Int) (pos end_ mfs : Int)
    (strict : Bool) (expectCont : Int)
    (hmfs : 16384 ≤ mfs ∧ mfs ≤ 16777215)
    (hbd : 0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf) :
    http2_checked_validate_stream_loop_typed buf pos end_ mfs strict expectCont (k : Int) (by omega) = end_ ↔
      Http2ValidFrameStream buf end_ mfs strict pos expectCont (k : Int) := by
  induction k generalizing pos expectCont with
  | zero =>
    rw [http2_checked_validate_stream_loop_typed]
    by_cases heq : pos = end_
    · subst heq; simp only [↓reduceDIte]
      by_cases hec : expectCont = 0
      · subst hec; simp only [↓reduceDIte, true_iff]
        exact Http2ValidFrameStream.eof 0 (by omega) ⟨hbd.1, hbd.2.2⟩
      · simp only [hec, ↓reduceDIte, show (-3 : Int) ≠ pos by omega, false_iff]
        intro h; cases h with
        | eof => exact hec rfl
        | step => omega
    · simp only [heq, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, show (-5 : Int) ≠ end_ by omega, false_iff]
      intro h; cases h with
      | eof => exact heq rfl
      | step => omega
  | succ k ih =>
    rw [http2_checked_validate_stream_loop_typed]
    by_cases heq : pos = end_
    · subst heq; simp only [↓reduceDIte]
      by_cases hec : expectCont = 0
      · subst hec; simp only [↓reduceDIte, true_iff]
        exact Http2ValidFrameStream.eof _ (by omega) ⟨hbd.1, hbd.2.2⟩
      · simp only [hec, ↓reduceDIte, show (-3 : Int) ≠ pos by omega, false_iff]
        intro h; cases h with
        | eof => exact hec rfl
        | step _ _ _ _ _ _ _ _ _ hhdr _ _ => unfold Http2ValidHeader at hhdr; omega
    · simp only [heq, show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega,
                 show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega, ↓reduceDIte]
      by_cases h9 : end_ - pos < 9
      · have hc : ((((decide (pos < 0)) || (decide (pos > end_))) ||
            (decide (end_ > aU8VecLenTyped buf))) || (decide (end_ - pos < 9))) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
        simp only [hc, ↓reduceDIte, show (-1 : Int) ≠ end_ by omega, false_iff]
        intro h; cases h with
        | eof => exact heq rfl
        | step _ _ _ _ _ _ _ _ _ hhdr _ _ => unfold Http2ValidHeader at hhdr; omega
      · have hc : ((((decide (pos < 0)) || (decide (pos > end_))) ||
            (decide (end_ > aU8VecLenTyped buf))) || (decide (end_ - pos < 9))) = false := by
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hc, Bool.false_eq_true, ↓reduceDIte,
                   get_u24be_eq buf pos hbd.1 (by omega), get_u8_eq buf (pos + 3) (by omega) (by omega),
                   get_u8_eq buf (pos + 4) (by omega) (by omega), get_u31be_eq buf (pos + 5) (by omega) (by omega)]
        by_cases hfl1 : be24 buf pos > mfs
        · simp only [hfl1, ↓reduceDIte, show (-2 : Int) ≠ end_ by omega, false_iff]
          intro h; cases h with
          | eof => exact heq rfl
          | step _ _ _ _ _ _ _ _ _ hhdr _ _ => unfold Http2ValidHeader at hhdr; omega
        · simp only [hfl1, ↓reduceDIte]
          by_cases hfl2 : be24 buf pos > end_ - (pos + 9)
          · simp only [hfl2, ↓reduceDIte, show (-1 : Int) ≠ end_ by omega, false_iff]
            intro h; cases h with
            | eof => exact heq rfl
            | step _ _ _ _ _ _ _ _ _ hhdr _ _ => unfold Http2ValidHeader at hhdr; omega
          · simp only [hfl2, ↓reduceDIte]
            have hle := validate_frame_payload_le_zero buf (pos + 9) (be24 buf pos)
              (aU8VecRefTyped buf (pos + 3)) (aU8VecRefTyped buf (pos + 4)) (be31 buf (pos + 5)) expectCont strict
            have hb24 := be24_bounds buf pos
            by_cases herr : http2_checked_http2_validate_frame_payload_typed buf (pos + 9) (be24 buf pos)
                (aU8VecRefTyped buf (pos + 3)) (aU8VecRefTyped buf (pos + 4)) (be31 buf (pos + 5)) expectCont strict < 0
            · have hne_end : http2_checked_http2_validate_frame_payload_typed buf (pos + 9) (be24 buf pos)
                  (aU8VecRefTyped buf (pos + 3)) (aU8VecRefTyped buf (pos + 4)) (be31 buf (pos + 5)) expectCont strict ≠ end_ := by omega
              simp only [herr, ↓reduceDIte, hne_end, false_iff]
              intro h; cases h with
              | eof => exact heq rfl
              | step _ _ _ flen ftype flags sid nextCont _ hhdr hfr _ =>
                unfold Http2ValidHeader at hhdr
                rcases hhdr with ⟨_, _, _, _, _, hflen, _, _, hft, hfl, hsid⟩
                subst hflen hft hfl hsid
                have hnc := valid_frame_next_cont_eq hfr; subst hnc
                have h0 := (http2_validate_frame_payload_iff ..).2 hfr; omega
            · simp only [herr, ↓reduceDIte]
              have h0 : http2_checked_http2_validate_frame_payload_typed buf (pos + 9) (be24 buf pos)
                  (aU8VecRefTyped buf (pos + 3)) (aU8VecRefTyped buf (pos + 4)) (be31 buf (pos + 5)) expectCont strict = 0 := by omega
              have hfr0 := (http2_validate_frame_payload_iff ..).1 h0
              have hhdr0 : Http2ValidHeader buf pos end_ mfs (be24 buf pos) (aU8VecRefTyped buf (pos + 3))
                  (aU8VecRefTyped buf (pos + 4)) (be31 buf (pos + 5)) :=
                ⟨hmfs.1, hmfs.2, hbd.1, by omega, hbd.2.2, rfl, by omega, by omega, rfl, rfl, rfl⟩
              rw [ih (pos + 9 + be24 buf pos) _ ⟨by omega, by omega, hbd.2.2⟩]
              constructor
              · intro htail
                exact Http2ValidFrameStream.step pos expectCont ((k + 1 : Nat) : Int)
                  (be24 buf pos) (aU8VecRefTyped buf (pos + 3)) (aU8VecRefTyped buf (pos + 4))
                  (be31 buf (pos + 5)) _ (by omega) hhdr0 hfr0 (by simpa [show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega] using htail)
              · intro h; cases h with
                | eof => exact False.elim (heq rfl)
                | step _ _ _ flen ftype flags sid nextCont _ hhdr hfr htail =>
                  unfold Http2ValidHeader at hhdr
                  rcases hhdr with ⟨_, _, _, _, _, hflen, _, _, hft, hfl, hsid⟩
                  subst hflen hft hfl hsid
                  have hnc := valid_frame_next_cont_eq hfr; subst hnc
                  simpa [show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega] using htail

theorem http2_validate_stream_iff (buf : List Int) (off n mfs maxFrames : Int) (strict : Bool)
    (hnn : 0 ≤ off ∧ 0 ≤ n) :
    http2_checked_http2_validate_stream_typed buf off n mfs maxFrames strict = off + n ↔
      16384 ≤ mfs ∧ mfs ≤ 16777215 ∧ 0 ≤ maxFrames ∧ off + n ≤ aU8VecLenTyped buf ∧
      Http2ValidFrameStream buf (off + n) mfs strict off 0 maxFrames := by
  unfold http2_checked_http2_validate_stream_typed
  by_cases hmfs : 16384 ≤ mfs ∧ mfs ≤ 16777215
  · have hm : http2_checked_http2_valid_max_frame_size_p_typed mfs = true :=
      (http2_valid_max_frame_size_exact mfs).2 hmfs
    simp only [hm, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    by_cases hmf : maxFrames < 0
    · simp only [hmf, ↓reduceDIte]; omega
    · simp only [hmf, ↓reduceDIte]
      by_cases hsp : off + n ≤ aU8VecLenTyped buf
      · have hcs : http2_checked_check_span_typed (aU8VecLenTyped buf) off n = true :=
          (check_span_iff _ _ _).2 ⟨u8Len_nonneg buf, hnn.1, by omega, hnn.2, by omega⟩
        simp only [hcs, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        have hk : (maxFrames.toNat : Int) = maxFrames := by omega
        have hloop := validate_stream_loop_iff maxFrames.toNat buf off (off + n) mfs strict 0 hmfs ⟨hnn.1, by omega, hsp⟩
        simp only [hk] at hloop; rw [hloop]
        constructor
        · intro hs; exact ⟨hmfs.1, hmfs.2, by omega, hsp, hs⟩
        · intro hs; exact hs.2.2.2.2
      · have hcs : http2_checked_check_span_typed (aU8VecLenTyped buf) off n = false := by
          cases h : http2_checked_check_span_typed (aU8VecLenTyped buf) off n
          · rfl
          · have := (check_span_iff _ _ _).1 h; omega
        simp only [hcs, Bool.not_false, ↓reduceDIte]; omega
  · have hm : http2_checked_http2_valid_max_frame_size_p_typed mfs = false := by
      cases h : http2_checked_http2_valid_max_frame_size_p_typed mfs
      · rfl
      · exact False.elim (hmfs ((http2_valid_max_frame_size_exact mfs).1 h))
    simp only [hm, Bool.not_false, ↓reduceDIte]; omega

theorem http2_stream_rejects_dangling_cont_at_eof (buf : List Int) (pos mfs expectCont rem : Int)
    (strict : Bool) (hrem : 0 ≤ rem) (hec : expectCont ≠ 0) :
    http2_checked_validate_stream_loop_typed buf pos pos mfs strict expectCont rem hrem = -3 := by
  rw [http2_checked_validate_stream_loop_typed]
  simp only [↓reduceDIte, hec]

/-! ## Section 5: Fail-Closed `http2-valid?` & Canonical Checked Encoder Roundtrips -/

theorem http2_valid_iff (buf : List Int) (off n mfs maxFrames : Int) (strict : Bool) :
    http2_checked_http2_valid_p_typed buf off n mfs maxFrames strict = true ↔
      0 ≤ off ∧ 0 ≤ n ∧ off + n ≤ aU8VecLenTyped buf ∧
      16384 ≤ mfs ∧ mfs ≤ 16777215 ∧ 0 ≤ maxFrames ∧
      Http2ValidFrameStream buf (off + n) mfs strict off 0 maxFrames := by
  unfold http2_checked_http2_valid_p_typed
  by_cases hbd : 0 ≤ off ∧ 0 ≤ n ∧ off + n ≤ aU8VecLenTyped buf
  · have hc : ((((decide (off ≥ 0)) && (decide (n ≥ 0))) && (decide (off ≤ aU8VecLenTyped buf))) &&
        (decide (n ≤ aU8VecLenTyped buf - off))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte, decide_eq_true_eq]
    rw [http2_validate_stream_iff buf off n mfs maxFrames strict ⟨hbd.1, hbd.2.1⟩]
    constructor
    · intro ⟨hm1, hm2, hmf, _, hst⟩; exact ⟨hbd.1, hbd.2.1, hbd.2.2, hm1, hm2, hmf, hst⟩
    · intro ⟨_, _, _, hm1, hm2, hmf, hst⟩; exact ⟨hm1, hm2, hmf, hbd.2.2, hst⟩
  · have hc : ((((decide (off ≥ 0)) && (decide (n ≥ 0))) && (decide (off ≤ aU8VecLenTyped buf))) &&
        (decide (n ≤ aU8VecLenTyped buf - off))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte, false_iff]
    intro h; exact hbd ⟨h.1, h.2.1, h.2.2.1⟩

theorem http2_valid_rejects_negative_bounds (buf : List Int) (off n mfs maxFrames : Int) (strict : Bool)
    (hbad : off < 0 ∨ n < 0 ∨ off + n > aU8VecLenTyped buf) :
    http2_checked_http2_valid_p_typed buf off n mfs maxFrames strict = false := by
  unfold http2_checked_http2_valid_p_typed
  have hc : ((((decide (off ≥ 0)) && (decide (n ≥ 0))) && (decide (off ≤ aU8VecLenTyped buf))) &&
      (decide (n ≤ aU8VecLenTyped buf - off))) = false := by
    simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [hc, Bool.false_eq_true, ↓reduceDIte]

theorem http2_write_frame_hdr_roundtrip (out : List Int) (wp flen ftype flags sid : Int)
    (hfl : 0 ≤ flen ∧ flen ≤ 16777215) (ht : 0 ≤ ftype ∧ ftype ≤ 255)
    (hfg : 0 ≤ flags ∧ flags ≤ 255) (hs : 0 ≤ sid ∧ sid ≤ 2147483647)
    (hwp : 0 ≤ wp ∧ wp + 9 ≤ aU8VecLenTyped out) :
    let w := http2_checked_http2_write_frame_hdr_typed out wp flen ftype flags sid
    aU8VecLenTyped w = aU8VecLenTyped out ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + 9 ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
    be24 w wp = flen ∧
    aU8VecRefTyped w (wp + 3) = ftype ∧
    aU8VecRefTyped w (wp + 4) = flags ∧
    aU8VecRefTyped w (wp + 5) < 128 ∧
    be31 w (wp + 5) = sid := by
  dsimp only
  have hsp : http2_checked_check_span_typed (aU8VecLenTyped out) wp 9 = true :=
    (check_span_iff _ _ _).2 ⟨u8Len_nonneg out, hwp.1, by omega, by omega, by omega⟩
  let b0 := flen / 65536; let b1 := (flen / 256) % 256; let b2 := flen % 256
  let o0 := aU8VecSetTyped out wp b0
  let o1 := aU8VecSetTyped o0 (wp + 1) b1
  let o2 := aU8VecSetTyped o1 (wp + 2) b2
  let o3 := aU8VecSetTyped o2 (wp + 3) ftype
  let o4 := aU8VecSetTyped o3 (wp + 4) flags
  have hl0 : aU8VecLenTyped o0 = aU8VecLenTyped out := u8Len_set out wp b0
  have hl1 : aU8VecLenTyped o1 = aU8VecLenTyped out := (u8Len_set o0 (wp + 1) b1).trans hl0
  have hl2 : aU8VecLenTyped o2 = aU8VecLenTyped out := (u8Len_set o1 (wp + 2) b2).trans hl1
  have hl3 : aU8VecLenTyped o3 = aU8VecLenTyped out := (u8Len_set o2 (wp + 3) ftype).trans hl2
  have hl4 : aU8VecLenTyped o4 = aU8VecLenTyped out := (u8Len_set o3 (wp + 4) flags).trans hl3
  have hw : http2_checked_http2_write_frame_hdr_typed out wp flen ftype flags sid =
      http2_checked_put_u32be_typed o4 (wp + 5) sid := by
    unfold http2_checked_http2_write_frame_hdr_typed
    simp only [show ¬ (flen < 0) by omega, show ¬ (flen > 16777215) by omega,
               show ¬ (ftype < 0) by omega, show ¬ (ftype > 255) by omega,
               show ¬ (flags < 0) by omega, show ¬ (flags > 255) by omega,
               show ¬ (sid < 0) by omega, show ¬ (sid > 2147483647) by omega,
               hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
               fdiv_pos_eq flen 65536 (by omega), fdiv_pos_eq flen 256 (by omega), fmod_pos_eq _ 256 (by omega)]
    change http2_checked_put_u32be_typed (http2_checked_put_u8_typed (http2_checked_put_u8_typed
      (http2_checked_put_u8_typed (http2_checked_put_u8_typed (http2_checked_put_u8_typed out wp b0)
      (wp + 1) b1) (wp + 2) b2) (wp + 3) ftype) (wp + 4) flags) (wp + 5) sid = _
    rw [put_u8_eq out wp b0 hwp.1 (by omega) (by omega) (by omega),
        put_u8_eq o0 (wp + 1) b1 (by omega) (by rw [hl0]; omega) (by omega) (by omega),
        put_u8_eq o1 (wp + 2) b2 (by omega) (by rw [hl1]; omega) (by omega) (by omega),
        put_u8_eq o2 (wp + 3) ftype (by omega) (by rw [hl2]; omega) ht.1 ht.2,
        put_u8_eq o3 (wp + 4) flags (by omega) (by rw [hl3]; omega) hfg.1 hfg.2]
  rw [hw]
  have hp32 := put_u32be_props o4 (wp + 5) sid hs.1 (by omega) (by omega) (by rw [hl4]; omega)
  have hkeep : ∀ j, 0 ≤ j → j < wp + 5 → aU8VecRefTyped (http2_checked_put_u32be_typed o4 (wp + 5) sid) j = aU8VecRefTyped o4 j :=
    fun j hj0 hj1 => hp32.2.1 j hj0 (Or.inl hj1)
  have hbe31 : be31 (http2_checked_put_u32be_typed o4 (wp + 5) sid) (wp + 5) = sid := by
    have hlt128 : aU8VecRefTyped (http2_checked_put_u32be_typed o4 (wp + 5) sid) (wp + 5) < 128 := by
      rw [hp32.2.2.1]; omega
    have hge0 := (u8Ref_bounds (http2_checked_put_u32be_typed o4 (wp + 5) sid) (wp + 5)).1
    have hmod : aU8VecRefTyped (http2_checked_put_u32be_typed o4 (wp + 5) sid) (wp + 5) % 128 =
        aU8VecRefTyped (http2_checked_put_u32be_typed o4 (wp + 5) sid) (wp + 5) :=
      Int.emod_eq_of_lt hge0 hlt128
    unfold be31; rw [hmod]; exact hp32.2.2.2
  refine ⟨hp32.1.trans hl4, fun j hj ho => ?_, ?_, ?_, ?_, by rw [hp32.2.2.1]; omega, hbe31⟩
  · rw [hp32.2.1 j hj (by omega),
        u8Ref_set_ne o3 (wp + 4) j flags (by omega) hj (by omega),
        u8Ref_set_ne o2 (wp + 3) j ftype (by omega) hj (by omega),
        u8Ref_set_ne o1 (wp + 2) j b2 (by omega) hj (by omega),
        u8Ref_set_ne o0 (wp + 1) j b1 (by omega) hj (by omega),
        u8Ref_set_ne out wp j b0 hwp.1 hj (by omega)]
  · unfold be24
    rw [hkeep wp hwp.1 (by omega), hkeep (wp + 1) (by omega) (by omega), hkeep (wp + 2) (by omega) (by omega),
        u8Ref_set_ne o3 (wp + 4) wp flags (by omega) hwp.1 (by omega),
        u8Ref_set_ne o2 (wp + 3) wp ftype (by omega) hwp.1 (by omega),
        u8Ref_set_ne o1 (wp + 2) wp b2 (by omega) hwp.1 (by omega),
        u8Ref_set_ne o0 (wp + 1) wp b1 (by omega) hwp.1 (by omega),
        u8Ref_set_same out wp b0 hwp.1 (by omega) (by omega) (by omega),
        u8Ref_set_ne o3 (wp + 4) (wp + 1) flags (by omega) (by omega) (by omega),
        u8Ref_set_ne o2 (wp + 3) (wp + 1) ftype (by omega) (by omega) (by omega),
        u8Ref_set_ne o1 (wp + 2) (wp + 1) b2 (by omega) (by omega) (by omega),
        u8Ref_set_same o0 (wp + 1) b1 (by omega) (by rw [hl0]; omega) (by omega) (by omega),
        u8Ref_set_ne o3 (wp + 4) (wp + 2) flags (by omega) (by omega) (by omega),
        u8Ref_set_ne o2 (wp + 3) (wp + 2) ftype (by omega) (by omega) (by omega),
        u8Ref_set_same o1 (wp + 2) b2 (by omega) (by rw [hl1]; omega) (by omega) (by omega)]
    omega
  · rw [hkeep (wp + 3) (by omega) (by omega),
        u8Ref_set_ne o3 (wp + 4) (wp + 3) flags (by omega) (by omega) (by omega),
        u8Ref_set_same o2 (wp + 3) ftype (by omega) (by rw [hl2]; omega) ht.1 ht.2]
  · rw [hkeep (wp + 4) (by omega) (by omega),
        u8Ref_set_same o3 (wp + 4) flags (by omega) (by rw [hl3]; omega) hfg.1 hfg.2]

theorem http2_encode_frame_hdr_checked_sound (flen ftype flags sid : Int) :
    match http2_checked_http2_encode_frame_hdr_checked_typed flen ftype flags sid with
    | ResultResult.result_err e =>
      e = -1 ∧ ¬ (0 ≤ flen ∧ flen ≤ 16777215 ∧ 0 ≤ ftype ∧ ftype ≤ 255 ∧
                  0 ≤ flags ∧ flags ≤ 255 ∧ 0 ≤ sid ∧ sid ≤ 2147483647)
    | ResultResult.result_ok buf =>
      0 ≤ flen ∧ flen ≤ 16777215 ∧ 0 ≤ ftype ∧ ftype ≤ 255 ∧
      0 ≤ flags ∧ flags ≤ 255 ∧ 0 ≤ sid ∧ sid ≤ 2147483647 ∧
      aU8VecLenTyped buf = 9 ∧ be24 buf 0 = flen ∧ aU8VecRefTyped buf 3 = ftype ∧
      aU8VecRefTyped buf 4 = flags ∧ aU8VecRefTyped buf 5 < 128 ∧ be31 buf 5 = sid := by
  unfold http2_checked_http2_encode_frame_hdr_checked_typed
  by_cases hok : 0 ≤ flen ∧ flen ≤ 16777215 ∧ 0 ≤ ftype ∧ ftype ≤ 255 ∧
      0 ≤ flags ∧ flags ≤ 255 ∧ 0 ≤ sid ∧ sid ≤ 2147483647
  · have hc : ((((((((decide (flen < 0)) || (decide (flen > 16777215))) || (decide (ftype < 0))) ||
        (decide (ftype > 255))) || (decide (flags < 0))) || (decide (flags > 255))) ||
        (decide (sid < 0))) || (decide (sid > 2147483647))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    rw [hc]; simp only [Bool.false_eq_true, ↓reduceDIte]
    have hrt := http2_write_frame_hdr_roundtrip (aU8VecMakeTyped 9 0) 0 flen ftype flags sid
      ⟨hok.1, hok.2.1⟩ ⟨hok.2.2.1, hok.2.2.2.1⟩ ⟨hok.2.2.2.2.1, hok.2.2.2.2.2.1⟩
      ⟨hok.2.2.2.2.2.2.1, hok.2.2.2.2.2.2.2⟩ ⟨by omega, by rw [u8Len_make 9 0 (by omega)]; omega⟩
    simp only [Int.zero_add, u8Len_make 9 0 (by omega)] at hrt
    exact ⟨hok.1, hok.2.1, hok.2.2.1, hok.2.2.2.1, hok.2.2.2.2.1, hok.2.2.2.2.2.1,
           hok.2.2.2.2.2.2.1, hok.2.2.2.2.2.2.2, hrt.1, hrt.2.2.1, hrt.2.2.2.1, hrt.2.2.2.2.1, hrt.2.2.2.2.2.1, hrt.2.2.2.2.2.2⟩
  · have hc : ((((((((decide (flen < 0)) || (decide (flen > 16777215))) || (decide (ftype < 0))) ||
        (decide (ftype > 255))) || (decide (flags < 0))) || (decide (flags > 255))) ||
        (decide (sid < 0))) || (decide (sid > 2147483647))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    rw [hc]; simp only [↓reduceDIte]; exact ⟨trivial, hok⟩

theorem http2_encode_settings_ack_valid (mfs maxFrames : Int) (strict : Bool)
    (hmfs : 16384 ≤ mfs ∧ mfs ≤ 16777215) (hmf : 1 ≤ maxFrames) :
    let buf := http2_checked_http2_encode_settings_ack_typed
    buf = [0, 0, 0, 4, 1, 0, 0, 0, 0] ∧
    aU8VecLenTyped buf = 9 ∧
    be24 buf 0 = 0 ∧ aU8VecRefTyped buf 3 = 4 ∧ aU8VecRefTyped buf 4 = 1 ∧
    aU8VecRefTyped buf 5 < 128 ∧ be31 buf 5 = 0 ∧
    http2_checked_http2_valid_p_typed buf 0 9 mfs maxFrames strict = true := by
  dsimp only
  have hbytes : http2_checked_http2_encode_settings_ack_typed = [0, 0, 0, 4, 1, 0, 0, 0, 0] := by decide
  have hrt := http2_write_frame_hdr_roundtrip (aU8VecMakeTyped 9 0) 0 0 4 1 0
    (by omega) (by omega) (by omega) (by omega) ⟨by omega, by rw [u8Len_make 9 0 (by omega)]; omega⟩
  simp only [Int.zero_add, u8Len_make 9 0 (by omega)] at hrt
  have hlen : aU8VecLenTyped http2_checked_http2_encode_settings_ack_typed = 9 := hrt.1
  refine ⟨hbytes, hlen, hrt.2.2.1, hrt.2.2.2.1, hrt.2.2.2.2.1, hrt.2.2.2.2.2.1, hrt.2.2.2.2.2.2,
    (http2_valid_iff _ 0 9 mfs maxFrames strict).2
      ⟨by omega, by omega, by omega, hmfs.1, hmfs.2, by omega, ?_⟩⟩
  simp only [Int.zero_add]
  exact Http2ValidFrameStream.step 0 0 maxFrames 0 4 1 0 0 hmf
    ⟨hmfs.1, hmfs.2, by omega, by omega, by omega, hrt.2.2.1.symm, by omega, by omega,
     hrt.2.2.2.1.symm, hrt.2.2.2.2.1.symm, hrt.2.2.2.2.2.2.symm⟩
    (Http2ValidFrame.settings_ack ⟨by omega, rfl, by omega⟩ ⟨by omega, by omega, by omega⟩ rfl rfl rfl)
    (Http2ValidFrameStream.eof (maxFrames - 1) (by omega) ⟨by omega, by omega⟩)

theorem http2_encode_window_update_checked_roundtrip (sid inc mfs maxFrames : Int) (strict : Bool)
    (hmfs : 16384 ≤ mfs ∧ mfs ≤ 16777215) (hmf : 1 ≤ maxFrames) :
    match http2_checked_http2_encode_window_update_checked_typed sid inc with
    | ResultResult.result_err e => e = -1 ∧ ¬ (0 ≤ sid ∧ sid ≤ 2147483647 ∧ 1 ≤ inc ∧ inc ≤ 2147483647)
    | ResultResult.result_ok buf =>
      0 ≤ sid ∧ sid ≤ 2147483647 ∧ 1 ≤ inc ∧ inc ≤ 2147483647 ∧
      aU8VecLenTyped buf = 13 ∧
      be24 buf 0 = 4 ∧ aU8VecRefTyped buf 3 = 8 ∧ aU8VecRefTyped buf 4 = 0 ∧
      aU8VecRefTyped buf 5 < 128 ∧ be31 buf 5 = sid ∧
      aU8VecRefTyped buf 9 < 128 ∧ be31 buf 9 = inc ∧
      http2_checked_http2_valid_p_typed buf 0 13 mfs maxFrames strict = true := by
  unfold http2_checked_http2_encode_window_update_checked_typed
  by_cases hok : 0 ≤ sid ∧ sid ≤ 2147483647 ∧ 1 ≤ inc ∧ inc ≤ 2147483647
  · have hc : ((((decide (sid < 0)) || (decide (sid > 2147483647))) || (decide (inc < 1))) ||
        (decide (inc > 2147483647))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    rw [hc]; simp only [Bool.false_eq_true, ↓reduceDIte]
    let o0 := http2_checked_http2_write_frame_hdr_typed (aU8VecMakeTyped 13 0) 0 4 8 0 sid
    have hrt := http2_write_frame_hdr_roundtrip (aU8VecMakeTyped 13 0) 0 4 8 0 sid
      (by omega) (by omega) (by omega) ⟨hok.1, hok.2.1⟩ ⟨by omega, by rw [u8Len_make 13 0 (by omega)]; omega⟩
    simp only [Int.zero_add, u8Len_make 13 0 (by omega)] at hrt
    have hp := put_u32be_props o0 9 inc (by omega) (by omega) (by omega) (by rw [hrt.1]; omega)
    let w := http2_checked_put_u32be_typed o0 9 inc
    have hkeep : ∀ j, 0 ≤ j → j < 9 → aU8VecRefTyped w j = aU8VecRefTyped o0 j :=
      fun j hj0 hj1 => hp.2.1 j hj0 (Or.inl hj1)
    have hlen : aU8VecLenTyped w = 13 := hp.1.trans hrt.1
    have hbe24 : be24 w 0 = 4 := by
      unfold be24; rw [hkeep 0 (by omega) (by omega), hkeep (0 + 1) (by omega) (by omega), hkeep (0 + 2) (by omega) (by omega)]; exact hrt.2.2.1
    have hft : aU8VecRefTyped w 3 = 8 := by rw [hkeep 3 (by omega) (by omega)]; exact hrt.2.2.2.1
    have hfl : aU8VecRefTyped w 4 = 0 := by rw [hkeep 4 (by omega) (by omega)]; exact hrt.2.2.2.2.1
    have hbe31s : be31 w 5 = sid := by
      unfold be31; rw [hkeep 5 (by omega) (by omega), hkeep (5 + 1) (by omega) (by omega),
                       hkeep (5 + 2) (by omega) (by omega), hkeep (5 + 3) (by omega) (by omega)]; exact hrt.2.2.2.2.2.2
    have hbe31i : be31 w 9 = inc := by
      have hlt : aU8VecRefTyped w 9 < 128 := by rw [hp.2.2.1]; omega
      have hge := (u8Ref_bounds w 9).1
      unfold be31; rw [Int.emod_eq_of_lt hge hlt]; exact hp.2.2.2
    refine ⟨hok.1, hok.2.1, hok.2.2.1, hok.2.2.2, hlen, hbe24, hft, hfl,
            by rw [hkeep 5 (by omega) (by omega)]; exact hrt.2.2.2.2.2.1, hbe31s,
            by rw [hp.2.2.1]; omega, hbe31i,
            (http2_valid_iff w 0 13 mfs maxFrames strict).2 ⟨by omega, by omega, by omega, hmfs.1, hmfs.2, by omega, ?_⟩⟩
    simp only [Int.zero_add]
    exact Http2ValidFrameStream.step 0 0 maxFrames 4 8 0 sid 0 hmf
      ⟨hmfs.1, hmfs.2, by omega, by omega, by omega, hbe24.symm, by omega, by omega,
       by rw [Int.zero_add]; exact hft.symm,
       by rw [Int.zero_add]; exact hfl.symm, hbe31s.symm⟩
      (Http2ValidFrame.window_update ⟨by omega, rfl, by omega⟩ (by omega) ⟨hok.1, hok.2.1⟩ rfl rfl (by rw [Int.zero_add, hbe31i]; omega))
      (Http2ValidFrameStream.eof (maxFrames - 1) (by omega) ⟨by omega, by omega⟩)
  · have hc : ((((decide (sid < 0)) || (decide (sid > 2147483647))) || (decide (inc < 1))) ||
        (decide (inc > 2147483647))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    rw [hc]; simp only [↓reduceDIte]; exact ⟨trivial, hok⟩

theorem http2_encode_rst_stream_checked_roundtrip (sid errCode mfs maxFrames : Int) (strict : Bool)
    (hmfs : 16384 ≤ mfs ∧ mfs ≤ 16777215) (hmf : 1 ≤ maxFrames) :
    match http2_checked_http2_encode_rst_stream_checked_typed sid errCode with
    | ResultResult.result_err e => e = -1 ∧ ¬ (1 ≤ sid ∧ sid ≤ 2147483647 ∧ 0 ≤ errCode ∧ errCode ≤ 4294967295)
    | ResultResult.result_ok buf =>
      1 ≤ sid ∧ sid ≤ 2147483647 ∧ 0 ≤ errCode ∧ errCode ≤ 4294967295 ∧
      aU8VecLenTyped buf = 13 ∧
      be24 buf 0 = 4 ∧ aU8VecRefTyped buf 3 = 3 ∧ aU8VecRefTyped buf 4 = 0 ∧
      aU8VecRefTyped buf 5 < 128 ∧ be31 buf 5 = sid ∧
      be32 buf 9 = errCode ∧
      http2_checked_http2_valid_p_typed buf 0 13 mfs maxFrames strict = true := by
  unfold http2_checked_http2_encode_rst_stream_checked_typed
  by_cases hok : 1 ≤ sid ∧ sid ≤ 2147483647 ∧ 0 ≤ errCode ∧ errCode ≤ 4294967295
  · have hc : ((((decide (sid < 1)) || (decide (sid > 2147483647))) || (decide (errCode < 0))) ||
        (decide (errCode > 4294967295))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    rw [hc]; simp only [Bool.false_eq_true, ↓reduceDIte]
    let o0 := http2_checked_http2_write_frame_hdr_typed (aU8VecMakeTyped 13 0) 0 4 3 0 sid
    have hrt := http2_write_frame_hdr_roundtrip (aU8VecMakeTyped 13 0) 0 4 3 0 sid
      (by omega) (by omega) (by omega) ⟨by omega, hok.2.1⟩ ⟨by omega, by rw [u8Len_make 13 0 (by omega)]; omega⟩
    simp only [Int.zero_add, u8Len_make 13 0 (by omega)] at hrt
    have hp := put_u32be_props o0 9 errCode hok.2.2.1 hok.2.2.2 (by omega) (by rw [hrt.1]; omega)
    let w := http2_checked_put_u32be_typed o0 9 errCode
    have hkeep : ∀ j, 0 ≤ j → j < 9 → aU8VecRefTyped w j = aU8VecRefTyped o0 j :=
      fun j hj0 hj1 => hp.2.1 j hj0 (Or.inl hj1)
    have hlen : aU8VecLenTyped w = 13 := hp.1.trans hrt.1
    have hbe24 : be24 w 0 = 4 := by
      unfold be24; rw [hkeep 0 (by omega) (by omega), hkeep (0 + 1) (by omega) (by omega), hkeep (0 + 2) (by omega) (by omega)]; exact hrt.2.2.1
    have hft : aU8VecRefTyped w 3 = 3 := by rw [hkeep 3 (by omega) (by omega)]; exact hrt.2.2.2.1
    have hfl : aU8VecRefTyped w 4 = 0 := by rw [hkeep 4 (by omega) (by omega)]; exact hrt.2.2.2.2.1
    have hbe31s : be31 w 5 = sid := by
      unfold be31; rw [hkeep 5 (by omega) (by omega), hkeep (5 + 1) (by omega) (by omega),
                       hkeep (5 + 2) (by omega) (by omega), hkeep (5 + 3) (by omega) (by omega)]; exact hrt.2.2.2.2.2.2
    refine ⟨hok.1, hok.2.1, hok.2.2.1, hok.2.2.2, hlen, hbe24, hft, hfl,
            by rw [hkeep 5 (by omega) (by omega)]; exact hrt.2.2.2.2.2.1, hbe31s, hp.2.2.2,
            (http2_valid_iff w 0 13 mfs maxFrames strict).2 ⟨by omega, by omega, by omega, hmfs.1, hmfs.2, by omega, ?_⟩⟩
    simp only [Int.zero_add]
    exact Http2ValidFrameStream.step 0 0 maxFrames 4 3 0 sid 0 hmf
      ⟨hmfs.1, hmfs.2, by omega, by omega, by omega, hbe24.symm, by omega, by omega,
       by rw [Int.zero_add]; exact hft.symm,
       by rw [Int.zero_add]; exact hfl.symm, hbe31s.symm⟩
      (Http2ValidFrame.rst_stream ⟨by omega, rfl, by omega⟩ (by omega) ⟨hok.1, hok.2.1⟩ rfl rfl)
      (Http2ValidFrameStream.eof (maxFrames - 1) (by omega) ⟨by omega, by omega⟩)
  · have hc : ((((decide (sid < 1)) || (decide (sid > 2147483647))) || (decide (errCode < 0))) ||
        (decide (errCode > 4294967295))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    rw [hc]; simp only [↓reduceDIte]; exact ⟨trivial, hok⟩

private theorem copy_ping_loop_props (k : Nat) (hk : k ≤ 8) (out src : List Int)
    (ho : aU8VecLenTyped out = 17) (hs : aU8VecLenTyped src = 8) :
    let w := http2_checked_copy_ping_loop_typed out 9 src (8 - (k : Int)) (by omega)
    aU8VecLenTyped w = 17 ∧
    (∀ j, 0 ≤ j → j < 9 + (8 - (k : Int)) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
    (∀ j : Fin 8, 8 - k ≤ j.val → aU8VecRefTyped w (9 + (j.val : Int)) = aU8VecRefTyped src (j.val : Int)) := by
  induction k generalizing out with
  | zero =>
    dsimp only; rw [http2_checked_copy_ping_loop_typed]
    simp only [show ((0 : Nat) : Int) = 0 by rfl, Int.sub_zero, show (8 : Int) ≥ 8 by omega, ↓reduceDIte]
    exact ⟨ho, fun _ _ _ => trivial, fun j hj => by omega⟩
  | succ k ih =>
    dsimp only; rw [http2_checked_copy_ping_loop_typed]
    have hne : ¬ (8 - ((k + 1 : Nat) : Int) ≥ 8) := by omega
    have hstep : 8 - ((k + 1 : Nat) : Int) + 1 = 8 - (k : Int) := by omega
    simp only [hne, ↓reduceDIte, hstep]
    have hgs := get_u8_eq src (8 - ((k + 1 : Nat) : Int)) (by omega) (by omega)
    have hbd := u8Ref_bounds src (8 - ((k + 1 : Nat) : Int))
    rw [hgs, put_u8_eq out (9 + (8 - ((k + 1 : Nat) : Int))) _ (by omega) (by omega) hbd.1 hbd.2]
    have hrec := ih (by omega) (aU8VecSetTyped out (9 + (8 - ((k + 1 : Nat) : Int)))
        (aU8VecRefTyped src (8 - ((k + 1 : Nat) : Int)))) (by rw [u8Len_set, ho])
    refine ⟨hrec.1, fun j hj0 hj1 => ?_, fun j hj => ?_⟩
    · rw [hrec.2.1 j hj0 (by omega), u8Ref_set_ne _ _ _ _ (by omega) hj0 (by omega)]
    · by_cases hje : j.val = 8 - (k + 1)
      · have hji : (j.val : Int) = 8 - ((k + 1 : Nat) : Int) := by omega
        rw [hji, hrec.2.1 _ (by omega) (by omega), u8Ref_set_same out _ _ (by omega) (by omega) hbd.1 hbd.2]
      · exact hrec.2.2 j (by omega)

theorem http2_encode_ping_checked_roundtrip (opaque_ : List Int) (ack : Bool) (mfs maxFrames : Int)
    (strict : Bool) (hmfs : 16384 ≤ mfs ∧ mfs ≤ 16777215) (hmf : 1 ≤ maxFrames) :
    match http2_checked_http2_encode_ping_checked_typed opaque_ ack with
    | ResultResult.result_err e => e = -1 ∧ aU8VecLenTyped opaque_ ≠ 8
    | ResultResult.result_ok buf =>
      aU8VecLenTyped opaque_ = 8 ∧ aU8VecLenTyped buf = 17 ∧
      be24 buf 0 = 8 ∧ aU8VecRefTyped buf 3 = 6 ∧
      aU8VecRefTyped buf 4 = (if ack then 1 else 0) ∧
      aU8VecRefTyped buf 5 < 128 ∧ be31 buf 5 = 0 ∧
      (∀ j : Fin 8, aU8VecRefTyped buf (9 + (j.val : Int)) = aU8VecRefTyped opaque_ (j.val : Int)) ∧
      http2_checked_http2_valid_p_typed buf 0 17 mfs maxFrames strict = true := by
  unfold http2_checked_http2_encode_ping_checked_typed
  by_cases h8 : aU8VecLenTyped opaque_ = 8
  · simp only [h8, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    let fl : Int := if ack then 1 else 0
    have hfl : 0 ≤ fl ∧ fl ≤ 255 := by cases ack <;> dsimp [fl] <;> omega
    let o0 := http2_checked_http2_write_frame_hdr_typed (aU8VecMakeTyped 17 0) 0 8 6 fl 0
    have hrt := http2_write_frame_hdr_roundtrip (aU8VecMakeTyped 17 0) 0 8 6 fl 0
      (by omega) (by omega) hfl (by omega) ⟨by omega, by rw [u8Len_make 17 0 (by omega)]; omega⟩
    simp only [Int.zero_add, u8Len_make 17 0 (by omega)] at hrt
    have hcp := copy_ping_loop_props 8 (by omega) o0 opaque_ hrt.1 h8
    simp only [show (8 : Int) - ((8 : Nat) : Int) = 0 by omega, Nat.sub_self, Int.add_zero] at hcp
    let w := http2_checked_copy_ping_loop_typed o0 9 opaque_ 0 (by omega)
    have hlen : aU8VecLenTyped w = 17 := hcp.1
    have hkeep : ∀ j, 0 ≤ j → j < 9 → aU8VecRefTyped w j = aU8VecRefTyped o0 j := hcp.2.1
    have hbe24 : be24 w 0 = 8 := by
      unfold be24; rw [hkeep 0 (by omega) (by omega), hkeep (0 + 1) (by omega) (by omega), hkeep (0 + 2) (by omega) (by omega)]; exact hrt.2.2.1
    have hft : aU8VecRefTyped w 3 = 6 := by rw [hkeep 3 (by omega) (by omega)]; exact hrt.2.2.2.1
    have hf4 : aU8VecRefTyped w 4 = fl := by rw [hkeep 4 (by omega) (by omega)]; exact hrt.2.2.2.2.1
    have hr5 : aU8VecRefTyped w 5 < 128 := by rw [hkeep 5 (by omega) (by omega)]; exact hrt.2.2.2.2.2.1
    have hbe31s : be31 w 5 = 0 := by
      unfold be31; rw [hkeep 5 (by omega) (by omega), hkeep (5 + 1) (by omega) (by omega),
                       hkeep (5 + 2) (by omega) (by omega), hkeep (5 + 3) (by omega) (by omega)]; exact hrt.2.2.2.2.2.2
    refine ⟨trivial, hlen, hbe24, hft, hf4, hr5, hbe31s, fun j => hcp.2.2 j (Nat.zero_le _),
            (http2_valid_iff w 0 17 mfs maxFrames strict).2 ⟨by omega, by omega, by omega, hmfs.1, hmfs.2, by omega, ?_⟩⟩
    simp only [Int.zero_add]
    exact Http2ValidFrameStream.step 0 0 maxFrames 8 6 fl 0 0 hmf
      ⟨hmfs.1, hmfs.2, by omega, by omega, by omega, hbe24.symm, by omega, by omega,
       by rw [Int.zero_add]; exact hft.symm,
       by rw [Int.zero_add]; exact hf4.symm, hbe31s.symm⟩
      (Http2ValidFrame.ping ⟨by omega, rfl, by omega⟩ hfl rfl rfl rfl)
      (Http2ValidFrameStream.eof (maxFrames - 1) (by omega) ⟨by omega, by omega⟩)
  · simp only [h8, decide_false, Bool.not_false, ↓reduceDIte]; exact ⟨trivial, h8⟩

/-! ## Section 6: `[AValModel]` 61-Bit `aRet61` Correspondence Proofs -/

private theorem wrap_eq_self (x : Int) (hlo : -(2 ^ 60 : Int) ≤ x) (hhi : x < 2 ^ 60) :
    aFxWrap x = x := by
  show (if x % 2305843009213693952 ≥ 1152921504606846976 then
          x % 2305843009213693952 - 2305843009213693952
        else x % 2305843009213693952) = x
  split <;> omega

theorem aval_check_span_no_wrap [AValModel] :
    http2_checked_check_span (AVal.int 100) (AVal.int 10) (AVal.int (2 ^ 60 - 1)) = AVal.nil := by
  unfold http2_checked_check_span
  have h1 : aSub (AVal.int 100) (AVal.int 10) = AVal.int 90 := by
    simp [aSub, aFxSubInt, wrap_eq_self]
  simp [aGe, aLe, aBool, aTruth, aGuard, aIn61, h1]

theorem aval_valid_max_frame_size_correspondence [AValModel] (mfs : Int)
    (hm : aIn61 (AVal.int mfs) = true) :
    http2_checked_http2_valid_max_frame_size_p (AVal.int mfs) =
      aBool (http2_checked_http2_valid_max_frame_size_p_typed mfs) := by
  unfold http2_checked_http2_valid_max_frame_size_p http2_checked_http2_valid_max_frame_size_p_typed
  simp only [aGuard, hm, ↓reduceIte]
  by_cases h1 : 16384 ≤ mfs <;> by_cases h2 : mfs ≤ 16777215 <;>
    simp [aGe, aLe, aBool, aTruth, h1, h2]

theorem aval_setting_err_ret61_correspondence [AValModel] (id val : Int)
    (hid : aIn61 (AVal.int id) = true) (hval : aIn61 (AVal.int val) = true) :
    http2_checked_http2_setting_err (AVal.int id) (AVal.int val) =
      AVal.int (http2_checked_http2_setting_err_typed id val) := by
  unfold http2_checked_http2_setting_err http2_checked_http2_setting_err_typed
  simp only [aGuard, hid, hval, ↓reduceIte]
  by_cases h2 : id = 2
  · subst h2
    by_cases hv1 : val < 0
    · simp [aRet61, aIn61, aNumEq, aLt, aGt, aBool, aTruth, hv1]
    · by_cases hv2 : val > 1
      · simp [aRet61, aIn61, aNumEq, aLt, aGt, aBool, aTruth, hv1, hv2]
      · simp [aRet61, aIn61, aNumEq, aLt, aGt, aBool, aTruth, hv1, hv2]
  · by_cases h4 : id = 4
    · subst h4
      by_cases hv1 : val < 0
      · simp [aRet61, aIn61, aNumEq, aLt, aGt, aBool, aTruth, hv1]
      · by_cases hv2 : val > 2147483647
        · simp [aRet61, aIn61, aNumEq, aLt, aGt, aBool, aTruth, hv1, hv2]
        · simp [aRet61, aIn61, aNumEq, aLt, aGt, aBool, aTruth, hv1, hv2]
    · by_cases h5 : id = 5
      · subst h5
        by_cases hv1 : val < 16384
        · simp [aRet61, aIn61, aNumEq, aLt, aGt, aBool, aTruth, hv1]
        · by_cases hv2 : val > 16777215
          · simp [aRet61, aIn61, aNumEq, aLt, aGt, aBool, aTruth, hv1, hv2]
          · simp [aRet61, aIn61, aNumEq, aLt, aGt, aBool, aTruth, hv1, hv2]
      · simp [aRet61, aIn61, aNumEq, aBool, aTruth, h2, h4, h5]

theorem aval_next_cont_sid_ret61_correspondence [AValModel] (ftype flags sid expectCont : Int)
    (hft : aIn61 (AVal.int ftype) = true) (hfl : 0 ≤ flags ∧ flags ≤ 255)
    (hsid : aIn61 (AVal.int sid) = true) (hec : aIn61 (AVal.int expectCont) = true) :
    http2_checked_http2_next_cont_sid (AVal.int ftype) (AVal.int flags) (AVal.int sid) (AVal.int expectCont) =
      AVal.int (http2_checked_http2_next_cont_sid_typed ftype flags sid expectCont) := by
  have hfl61 : aIn61 (AVal.int flags) = true := by simp [aIn61]; omega
  have hdiv : aDiv (AVal.int flags) (AVal.int 4) = AVal.int (flags / 4) := by
    simp [aDiv, fdiv_pos_eq flags 4 (by omega), wrap_eq_self (flags / 4) (by omega) (by omega)]
  have hmod : aMod (AVal.int (flags / 4)) (AVal.int 2) = AVal.int ((flags / 4) % 2) := by
    simp [aMod, fmod_pos_eq (flags / 4) 2 (by omega), wrap_eq_self ((flags / 4) % 2) (by omega) (by omega)]
  unfold http2_checked_http2_next_cont_sid http2_checked_http2_next_cont_sid_typed
  simp only [aGuard, hft, hfl61, hsid, hec, ↓reduceIte, hdiv, hmod, fdiv_pos_eq flags 4 (by omega),
             fmod_pos_eq (flags / 4) 2 (by omega)]
  have hsid' : -1152921504606846976 ≤ sid ∧ sid ≤ 1152921504606846975 := by
    simp [aIn61] at hsid; exact hsid
  have hec' : -1152921504606846976 ≤ expectCont ∧ expectCont ≤ 1152921504606846975 := by
    simp [aIn61] at hec; exact hec
  by_cases h15 : ftype = 1 ∨ ftype = 5
  · rcases h15 with h1 | h5
    · subst h1; by_cases heh : (flags / 4) % 2 = 1
      · simp [aNumEq, aBool, aTruth, aRet61, aIn61, heh]
      · simp [aNumEq, aBool, aTruth, aRet61, hsid', heh]
    · subst h5; by_cases heh : (flags / 4) % 2 = 1
      · simp [aNumEq, aBool, aTruth, aRet61, aIn61, heh]
      · simp [aNumEq, aBool, aTruth, aRet61, hsid', heh]
  · by_cases h9 : ftype = 9
    · subst h9; by_cases heh : (flags / 4) % 2 = 1
      · simp [aNumEq, aBool, aTruth, aRet61, aIn61, heh]
      · simp [aNumEq, aBool, aTruth, aRet61, hec', heh]
    · simp [aNumEq, aBool, aTruth, aRet61, aIn61, show ftype ≠ 1 by omega, show ftype ≠ 5 by omega, h9]

end Http2CheckedProof

#print axioms Http2CheckedProof.http2_valid_max_frame_size_exact
#print axioms Http2CheckedProof.http2_preface_byte_exact
#print axioms Http2CheckedProof.http2_preface_exact
#print axioms Http2CheckedProof.http2_encode_preface_valid
#print axioms Http2CheckedProof.http2_setting_err_exact
#print axioms Http2CheckedProof.http2_validate_settings_payload_iff
#print axioms Http2CheckedProof.http2_settings_rejects_bad_mod6
#print axioms Http2CheckedProof.http2_settings_rejects_enable_push
#print axioms Http2CheckedProof.http2_settings_rejects_initial_window
#print axioms Http2CheckedProof.http2_settings_rejects_max_frame_size
#print axioms Http2CheckedProof.http2_validate_frame_payload_rejects_oversize_flen
#print axioms Http2CheckedProof.http2_validate_frame_payload_rejects_oob
#print axioms Http2CheckedProof.http2_data_frame_exact
#print axioms Http2CheckedProof.http2_headers_frame_exact
#print axioms Http2CheckedProof.http2_priority_frame_exact
#print axioms Http2CheckedProof.http2_rst_stream_frame_exact
#print axioms Http2CheckedProof.http2_settings_frame_exact
#print axioms Http2CheckedProof.http2_push_promise_frame_exact
#print axioms Http2CheckedProof.http2_ping_frame_exact
#print axioms Http2CheckedProof.http2_goaway_frame_exact
#print axioms Http2CheckedProof.http2_window_update_frame_exact
#print axioms Http2CheckedProof.http2_continuation_lockout_exact
#print axioms Http2CheckedProof.http2_unknown_frame_policy_exact
#print axioms Http2CheckedProof.http2_err_ping_bad_len
#print axioms Http2CheckedProof.http2_err_rst_stream_bad_len
#print axioms Http2CheckedProof.http2_err_goaway_bad_len
#print axioms Http2CheckedProof.http2_err_settings_ack_nonempty
#print axioms Http2CheckedProof.http2_err_continuation_lockout
#print axioms Http2CheckedProof.http2_err_window_update_zero_inc
#print axioms Http2CheckedProof.http2_err_push_promise_bad_sids
#print axioms Http2CheckedProof.http2_err_data_exact
#print axioms Http2CheckedProof.http2_err_headers_exact
#print axioms Http2CheckedProof.http2_err_priority_exact
#print axioms Http2CheckedProof.http2_err_push_promise_len_pad_exact
#print axioms Http2CheckedProof.http2_err_stream_zero_and_fixed_frames_exact
#print axioms Http2CheckedProof.http2_err_settings_payload_oob
#print axioms Http2CheckedProof.http2_err_validate_frame_exact
#print axioms Http2CheckedProof.http2_err_validate_stream_exact
#print axioms Http2CheckedProof.http2_err_frame_and_stream_propagate_payload_err
#print axioms Http2CheckedProof.http2_validate_frame_payload_iff
#print axioms Http2CheckedProof.http2_validate_frame_sound_and_complete
#print axioms Http2CheckedProof.http2_validate_stream_iff
#print axioms Http2CheckedProof.http2_stream_rejects_dangling_cont_at_eof
#print axioms Http2CheckedProof.http2_valid_iff
#print axioms Http2CheckedProof.http2_valid_rejects_negative_bounds
#print axioms Http2CheckedProof.http2_write_frame_hdr_roundtrip
#print axioms Http2CheckedProof.http2_encode_frame_hdr_checked_sound
#print axioms Http2CheckedProof.http2_encode_settings_ack_valid
#print axioms Http2CheckedProof.http2_encode_window_update_checked_roundtrip
#print axioms Http2CheckedProof.http2_encode_rst_stream_checked_roundtrip
#print axioms Http2CheckedProof.http2_encode_ping_checked_roundtrip
#print axioms Http2CheckedProof.aval_check_span_no_wrap
#print axioms Http2CheckedProof.aval_valid_max_frame_size_correspondence
#print axioms Http2CheckedProof.aval_setting_err_ret61_correspondence
#print axioms Http2CheckedProof.aval_next_cont_sid_ret61_correspondence
