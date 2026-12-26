-- @alien-proof: proof-of-extracted
/-
  Http2CheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 sorryAx) formal proofs for
  `lib/http2_checked.aln` (RFC 9113 HTTP/2 checked wire validator, continuation state machine, and 6 canonical frame
  encoders: 4 Result-returning checked + 2 infallible u8-vec constructors), extracted directly into
  `Http2CheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import AlienTypedPrelude
import Http2CheckedExtracted
namespace Http2CheckedProof
open AlienPrelude AlienTypedPrelude Http2CheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false
/-! ## Section 1: Shared Byte-Buffer & Big-Endian Helpers -/
private theorem dT {c : Prop} [Decidable c] {t : c -> a} {e : Not c -> a} (h : c) : dite c t e = t h := by simp [h]
private theorem dF {c : Prop} [Decidable c] {t : c -> a} {e : Not c -> a} (h : Not c) : dite c t e = e h := by
  simp [h]
private theorem iT {a : Sort _} {c : Prop} [Decidable c] {t e : a} (h : c) : ite c t e = t := by simp [h]
private theorem iF {a : Sort _} {c : Prop} [Decidable c] {t e : a} (h : Not c) : ite c t e = e := by simp [h]
private theorem check_span_iff (blen pos n : Int) : http2_checked_check_span_typed blen pos n = true <-> 0 <= blen /\
    0 <= pos /\ pos <= blen /\ 0 <= n /\ n <= blen - pos := by
  simp only [http2_checked_check_span_typed, Bool.and_eq_true, decide_eq_true_eq]; omega
private theorem cs_f {blen pos n : Int} (h : Not (0 <= pos /\ pos <= blen /\ 0 <= n /\ n <= blen - pos))
    : http2_checked_check_span_typed blen pos n = false :=
  Bool.eq_false_iff.mpr fun hc => h (by have := (check_span_iff _ _ _).1 hc; omega)
private theorem get_u8_eq (xs : List Int) (i : Int) (h0 : 0 <= i) (h1 : i < aU8VecLenTyped xs)
    : http2_checked_get_u8_typed xs i = aU8VecRefTyped xs i := by
  simp (discharger := omega) only [http2_checked_get_u8_typed, dT, Bool.and_eq_true, decide_eq_true_eq]
private theorem put_u8_eq (xs : List Int) (wp b : Int) (h0 : 0 <= wp) (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 <= b)
    (hb1 : b <= 255) : http2_checked_put_u8_typed xs wp b = aU8VecSetTyped xs wp b := by
  simp (discharger := omega) only [http2_checked_put_u8_typed, dT, Bool.and_eq_true, decide_eq_true_eq]
private theorem rs (xs : List Int) (i j v : Int) (hi : 0 <= i) (hj : 0 <= j) (hl : i < aU8VecLenTyped xs) (h0 : 0 <= v)
    (h1 : v <= 255) : aU8VecRefTyped (aU8VecSetTyped xs i v) j = if j = i then v else aU8VecRefTyped xs j := by
  by_cases h : j = i
  . subst h; simp only [ite_true]; exact alien_u8Ref_set_same xs j v hi hl h0 h1
  . simp only [h, ite_false]; exact alien_u8Ref_set_ne xs i j v hi hj h
set_option linter.defProp false in
private def BN := And.intro @Bool.or_eq_true (And.intro @Bool.and_eq_true (And.intro @decide_eq_true_eq (And.intro
  @Bool.not_eq_true' (And.intro @decide_eq_false_iff_not (And.intro @or_false (And.intro @false_or (And.intro
  @Bool.false_eq_true (And.intro @alien_fdiv_pos_eq @alien_fmod_pos_eq))))))))
set_option linter.defProp false in
private def BL := And.intro @decide_true (And.intro @decide_false (And.intro @Bool.or_false (And.intro @Bool.false_or
  (And.intro @Bool.or_true (And.intro @Bool.true_or (And.intro @Bool.not_true @Bool.not_false))))))
/-! ## Section 2: Independent Textbook RFC 9113 Specifications -/
/-- Textbook RFC 9113 Section 3.4 24-byte HTTP/2 client connection preface `"PRI * HTTP/2.0\r\n\r\nSM\r\n\r\n"`. -/
def rfc9113PrefaceBytes : List Int := [80, 82, 73, 32, 42, 32, 72, 84, 84, 80, 47, 50, 46, 48, 13, 10, 13, 10, 83, 77,
  13, 10, 13, 10]
/-- Textbook big-endian 16-bit decoder directly on `aU8VecRefTyped`. -/
def be16 (buf : List Int) (pos : Int) : Int := aU8VecRefTyped buf pos * 256 + aU8VecRefTyped buf (pos + 1)
/-- Textbook big-endian 24-bit decoder directly on `aU8VecRefTyped`. -/
def be24 (buf : List Int) (pos : Int) : Int := aU8VecRefTyped buf pos * 65536 + aU8VecRefTyped buf (pos + 1)
  * 256 + aU8VecRefTyped buf (pos + 2)
/-- Textbook big-endian 32-bit decoder directly on `aU8VecRefTyped`. -/
def be32 (buf : List Int) (pos : Int) : Int := aU8VecRefTyped buf pos * 16777216 + aU8VecRefTyped buf (pos + 1)
  * 65536 + aU8VecRefTyped buf (pos + 2) * 256 + aU8VecRefTyped buf (pos + 3)
/-- Textbook big-endian 31-bit decoder masking reserved bit `R` (`u32be & 0x7FFFFFFF`). -/
def be31 (buf : List Int) (pos : Int) : Int := (aU8VecRefTyped buf pos % 128) * 16777216 + aU8VecRefTyped buf (pos + 1)
  * 65536 + aU8VecRefTyped buf (pos + 2) * 256 + aU8VecRefTyped buf (pos + 3)
private theorem get_u16be_eq (buf : List Int) (pos : Int) (h0 : 0 <= pos) (h1 : pos + 2 <= aU8VecLenTyped buf)
    : http2_checked_get_u16be_typed buf pos = be16 buf pos := by
  simp (discharger := omega) only [http2_checked_get_u16be_typed, be16, http2_checked_check_span_typed,
    Bool.and_eq_true, decide_eq_true_eq, dT, get_u8_eq]
private theorem get_u24be_eq (buf : List Int) (pos : Int) (h0 : 0 <= pos) (h1 : pos + 3 <= aU8VecLenTyped buf)
    : http2_checked_get_u24be_typed buf pos = be24 buf pos := by
  simp (discharger := omega) only [http2_checked_get_u24be_typed, be24, http2_checked_check_span_typed,
    Bool.and_eq_true, decide_eq_true_eq, dT, get_u8_eq]
private theorem get_u32be_eq (buf : List Int) (pos : Int) (h0 : 0 <= pos) (h1 : pos + 4 <= aU8VecLenTyped buf)
    : http2_checked_get_u32be_typed buf pos = be32 buf pos := by
  simp (discharger := omega) only [http2_checked_get_u32be_typed, be32, http2_checked_check_span_typed,
    Bool.and_eq_true, decide_eq_true_eq, dT, get_u8_eq]
private theorem get_u31be_eq (buf : List Int) (pos : Int) (h0 : 0 <= pos) (h1 : pos + 4 <= aU8VecLenTyped buf)
    : http2_checked_get_u31be_typed buf pos = be31 buf pos := by
  simp (discharger := omega) only [http2_checked_get_u31be_typed, be31, http2_checked_check_span_typed,
    Bool.and_eq_true, decide_eq_true_eq, dT, get_u8_eq, alien_fmod_pos_eq]
private theorem be24_bounds (buf : List Int) (pos : Int) : 0 <= be24 buf pos /\ be24 buf pos <= 16777215 := by
  have := alien_u8Ref_bounds buf pos; have := alien_u8Ref_bounds buf (pos + 1)
  have := alien_u8Ref_bounds buf (pos + 2); unfold be24; omega
private theorem be31_bounds (buf : List Int) (pos : Int) : 0 <= be31 buf pos /\ be31 buf pos <= 2147483647 := by
  have := alien_u8Ref_bounds buf pos; have := alien_u8Ref_bounds buf (pos + 1)
  have := alien_u8Ref_bounds buf (pos + 2); have := alien_u8Ref_bounds buf (pos + 3); unfold be31; omega
private theorem put_u32be_props (xs : List Int) (wp v : Int) (hv0 : 0 <= v) (hv1 : v <= 4294967295) (hwp0 : 0 <= wp)
    (hfit : wp + 4 <= aU8VecLenTyped xs) : let w := http2_checked_put_u32be_typed xs wp v; aU8VecLenTyped w =
    aU8VecLenTyped xs /\ (forall j, 0 <= j -> (j < wp \/ wp + 4 <= j) -> aU8VecRefTyped w j = aU8VecRefTyped xs j) /\
    aU8VecRefTyped w wp = v / 16777216 /\ be32 w wp = v := by
  have hw : http2_checked_put_u32be_typed xs wp v = aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped
      (aU8VecSetTyped xs wp (v / 16777216)) (wp + 1) ((v / 65536) % 256)) (wp + 2) ((v / 256) % 256))
      (wp + 3) (v % 256) := by
    simp (discharger := ((try simp only [alien_u8Len_set]); omega)) only [http2_checked_put_u32be_typed, dT,
      http2_checked_check_span_typed, Bool.and_eq_true, decide_eq_true_eq, alien_fdiv_pos_eq, alien_fmod_pos_eq,
      put_u8_eq]
  dsimp only; rw [hw]
  refine And.intro (by simp only [alien_u8Len_set]) (And.intro (fun j hj ho => ?_) (And.intro ?_ ?_)) <;>
    simp (discharger := ((try simp only [alien_u8Len_set]); omega)) only [be32, rs, iT, iF, reduceIte] <;> omega
/-- Independent RFC 9113 Section 4.1 & 4.2 9-byte frame header specification. -/
def Http2ValidHeader (buf : List Int) (pos end_ mfs flen ftype flags sid : Int) : Prop := 16384 <= mfs /\
  mfs <= 16777215 /\ 0 <= pos /\ pos + 9 <= end_ /\ end_ <= aU8VecLenTyped buf /\ flen = be24 buf pos /\ flen <= mfs /\
  flen <= end_ - (pos + 9) /\ ftype = aU8VecRefTyped buf (pos + 3) /\ flags = aU8VecRefTyped buf (pos + 4) /\
  sid = be31 buf (pos + 5)
/-- Independent RFC 9113 Section 6.5.2 single SETTINGS `(id, val)` validity predicate. -/
def Rfc9113SettingOk (id val : Int) : Prop := (id = 2 -> 0 <= val /\ val <= 1) /\
  (id = 4 -> 0 <= val /\ val <= 2147483647) /\ (id = 5 -> 16384 <= val /\ val <= 16777215)
/-- Independent inductive specification of a valid unacknowledged RFC 9113 Section 6.5 SETTINGS payload. -/
inductive Http2ValidSettingsPayload (buf : List Int) : Int -> Int -> Prop where
  | nil (p : Int) (hp : 0 <= p) (hle : p <= aU8VecLenTyped buf) : Http2ValidSettingsPayload buf p 0
  | cons (p rem : Int) (hp : 0 <= p) (hrem : 0 <= rem) (hfit : p + 6 + rem <= aU8VecLenTyped buf)
      (hok : Rfc9113SettingOk (be16 buf p) (be32 buf (p + 2))) (htail : Http2ValidSettingsPayload buf (p + 6) rem)
      : Http2ValidSettingsPayload buf p (6 + rem)
/-- RFC 9113 Section 6 spec of all 10 frame types, unknown-extension policy and continuation transitions. -/
inductive Http2ValidFrame (buf : List Int) (pos flen ftype flags sid expectCont : Int) (strictKnown : Bool) : Int ->
    Prop where
  | data (hspan : 0 <= pos /\ 0 <= flen /\ flen <= 16777215 /\ pos + flen <= aU8VecLenTyped buf)
      (hfl : 0 <= flags /\ flags <= 255) (hs : 1 <= sid /\ sid <= 2147483647) (hec : expectCont = 0) (ht : ftype = 0)
      (hpad : (flags / 8) % 2 = 1 -> 1 <= flen /\ aU8VecRefTyped buf pos < flen)
      : Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown 0
  | headers (hspan : 0 <= pos /\ 0 <= flen /\ flen <= 16777215 /\ pos + flen <= aU8VecLenTyped buf)
      (hfl : 0 <= flags /\ flags <= 255) (hs : 1 <= sid /\ sid <= 2147483647) (hec : expectCont = 0) (ht : ftype = 1)
      (hlead : (if (flags / 8) % 2 = 1 then 1 else 0) + (if (flags / 32) % 2 = 1 then 5 else 0) <= flen)
      (hpad : (flags / 8) % 2 = 1 -> 1 + (if (flags / 32) % 2 = 1 then 5 else 0) + aU8VecRefTyped buf pos <= flen)
      (hprio : (flags / 32) % 2 = 1 -> Ne (be31 buf (pos + (if (flags / 8) % 2 = 1 then 1 else 0))) sid)
      : Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown (if (flags / 4) % 2 = 1 then 0 else sid)
  | priority (hspan : 0 <= pos /\ flen = 5 /\ pos + 5 <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags <= 255)
      (hs : 1 <= sid /\ sid <= 2147483647) (hec : expectCont = 0) (ht : ftype = 2) (hdep : Ne (be31 buf pos) sid)
      : Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown 0
  | rst_stream (hspan : 0 <= pos /\ flen = 4 /\ pos + 4 <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags <= 255)
      (hs : 1 <= sid /\ sid <= 2147483647) (hec : expectCont = 0) (ht : ftype = 3)
      : Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown 0
  | settings_ack (hspan : 0 <= pos /\ flen = 0 /\ pos <= aU8VecLenTyped buf)
      (hfl : 0 <= flags /\ flags <= 255 /\ flags % 2 = 1) (hs : sid = 0) (hec : expectCont = 0) (ht : ftype = 4)
      : Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown 0
  | settings_vals (hspan : 0 <= pos /\ 0 <= flen /\ flen <= 16777215 /\ pos + flen <= aU8VecLenTyped buf) (hfl : 0 <=
      flags /\ flags <= 255 /\ flags % 2 = 0) (hs : sid = 0) (hec : expectCont = 0) (ht : ftype = 4) (hp :
      Http2ValidSettingsPayload buf pos flen) : Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown 0
  | push_promise (hspan : 0 <= pos /\ 0 <= flen /\ flen <= 16777215 /\ pos + flen <= aU8VecLenTyped buf) (hfl : 0 <=
      flags /\ flags <= 255) (hs : 1 <= sid /\ sid <= 2147483647 /\ sid % 2 = 1) (hec : expectCont = 0) (ht : ftype = 5)
      (hlead : (if (flags / 8) % 2 = 1 then 1 else 0) + 4 <= flen) (hpad : (flags / 8) % 2 = 1 -> 5 + aU8VecRefTyped buf
      pos <= flen) (hprom : let pr := be31 buf (pos + (if (flags / 8) % 2 = 1 then 1 else 0)); Ne pr 0 /\ pr % 2 = 0) :
      Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown (if (flags / 4) % 2 = 1 then 0 else sid)
  | ping (hspan : 0 <= pos /\ flen = 8 /\ pos + 8 <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags <= 255) (hs : sid =
      0) (hec : expectCont = 0) (ht : ftype = 6) : Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown 0
  | goaway (hspan : 0 <= pos /\ 8 <= flen /\ flen <= 16777215 /\ pos + flen <= aU8VecLenTyped buf)
      (hfl : 0 <= flags /\ flags <= 255) (hs : sid = 0) (hec : expectCont = 0) (ht : ftype = 7)
      : Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown 0
  | window_update (hspan : 0 <= pos /\ flen = 4 /\ pos + 4 <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags <= 255) (hs
      : 0 <= sid /\ sid <= 2147483647) (hec : expectCont = 0) (ht : ftype = 8) (hinc : 1 <= be31 buf pos /\ be31 buf pos
      <= 2147483647) : Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown 0
  | continuation (hspan : 0 <= pos /\ 0 <= flen /\ flen <= 16777215 /\ pos + flen <= aU8VecLenTyped buf)
      (hfl : 0 <= flags /\ flags <= 255) (hs : 1 <= sid /\ sid <= 2147483647) (hec : expectCont = sid) (ht : ftype = 9)
      : Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown
      (if (flags / 4) % 2 = 1 then 0 else expectCont)
  | unknown_ext (hspan : 0 <= pos /\ 0 <= flen /\ flen <= 16777215 /\ pos + flen <= aU8VecLenTyped buf) (hfl : 0 <=
      flags /\ flags <= 255) (hs : 0 <= sid /\ sid <= 2147483647) (hec : expectCont = 0) (ht : 10 <= ftype /\ ftype <=
      255) (hperm : strictKnown = false) : Http2ValidFrame buf pos flen ftype flags sid expectCont strictKnown 0
/-- RFC 9113 frame stream tracking `(pos, expectCont, remFrames)`, requiring `expectCont = 0` at `pos = end_`. -/
inductive Http2ValidFrameStream (buf : List Int) (end_ mfs : Int) (strictKnown : Bool) : Int -> Int -> Int -> Prop where
  | eof (rem : Int) (hrem : 0 <= rem) (hend : 0 <= end_ /\ end_ <= aU8VecLenTyped buf)
      : Http2ValidFrameStream buf end_ mfs strictKnown end_ 0 rem
  | step (pos expectCont rem flen ftype flags sid nextCont : Int) (hrem : 1 <= rem) (hhdr : Http2ValidHeader buf pos
      end_ mfs flen ftype flags sid) (hfr : Http2ValidFrame buf (pos + 9) flen ftype flags sid expectCont strictKnown
      nextCont) (htail : Http2ValidFrameStream buf end_ mfs strictKnown (pos + 9 + flen) nextCont (rem - 1)) :
      Http2ValidFrameStream buf end_ mfs strictKnown pos expectCont rem
/-! ## Section 3: Max Frame Size, Connection Preface & SETTINGS Proofs -/
theorem http2_valid_max_frame_size_exact (mfs : Int) : http2_checked_http2_valid_max_frame_size_p_typed mfs = true <->
    16384 <= mfs /\ mfs <= 16777215 := by
  simp only [http2_checked_http2_valid_max_frame_size_p_typed, Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]
theorem http2_preface_byte_exact : (forall i : Fin 24, http2_checked_http2_preface_byte_typed (i.val : Int)
    = rfc9113PrefaceBytes[i.val]) /\ (forall idx : Int, (idx < 0 \/ 24 <= idx) ->
    http2_checked_http2_preface_byte_typed idx = -1) :=
  And.intro (by decide) fun idx h => by simp (discharger := omega) only [http2_checked_http2_preface_byte_typed, dF]
private theorem preface_match_loop_iff (k : Nat) (hk : k <= 24) (buf : List Int) (off : Int) (hoff : 0 <= off)
    (hfit : off + 24 <= aU8VecLenTyped buf) : http2_checked_preface_match_loop_typed buf off (24 - (k : Int)) (by omega)
    = true <-> forall j : Fin 24, 24 - k <= j.val -> aU8VecRefTyped buf (off + (j.val : Int))
    = rfc9113PrefaceBytes[j.val] := by
  induction k with
  | zero =>
    rw [http2_checked_preface_match_loop_typed]; simp (discharger := omega) only [dT, true_iff]; intro j hj; omega
  | succ k ih =>
    rw [http2_checked_preface_match_loop_typed]; let fi : Fin 24 := Fin.mk (24 - (k + 1)) (by omega)
    have hfi : (fi.val : Int) = 24 - ((k + 1 : Nat) : Int) := by dsimp only [fi]; omega
    have hpb := http2_preface_byte_exact.1 fi; rw [hfi] at hpb
    simp (discharger := omega) only [dF, reduceDIte, get_u8_eq, hpb,
      show 24 - ((k + 1 : Nat) : Int) + 1 = 24 - (k : Int) by omega]
    by_cases heq : aU8VecRefTyped buf (off + (24 - ((k + 1 : Nat) : Int))) = rfc9113PrefaceBytes[fi.val]
    . simp only [heq, dT, ih (by omega)]; refine Iff.intro (fun h j hj => ?_) (fun h j hj => h j (by omega))
      by_cases hje : j.val = fi.val
      . rw [show j = fi from Fin.ext hje, hfi]; exact heq
      . exact h j (by dsimp only [fi] at hje; omega)
    . simp only [heq, dF, reduceDIte, Bool.false_eq_true, false_iff]
      intro h; have := h fi (by dsimp only [fi]; omega); rw [hfi] at this; exact heq this
theorem http2_preface_exact (buf : List Int) (off n : Int) : http2_checked_http2_preface_valid_p_typed buf off n = true
    <-> 0 <= off /\ 24 <= n /\ off + n <= aU8VecLenTyped buf /\ forall j : Fin 24,
    aU8VecRefTyped buf (off + (j.val : Int)) = rfc9113PrefaceBytes[j.val] := by
  unfold http2_checked_http2_preface_valid_p_typed; by_cases hok : 0 <= off /\ 24 <= n /\ off + n <= aU8VecLenTyped buf
  . have hloop := preface_match_loop_iff 24 (by omega) buf off hok.1 (by omega)
    simp only [show (24 : Int) - ((24 : Nat) : Int) = 0 by omega, Nat.sub_self] at hloop
    simp (discharger := omega) only [dT, reduceDIte, (check_span_iff _ _ _).2, alien_u8Len_nonneg, hloop]
    exact Iff.intro (fun h => And.intro hok.1 (And.intro hok.2.1 (And.intro hok.2.2 fun j => h j (Nat.zero_le _))))
      fun h j _ => h.2.2.2 j
  . have hc : (if _h : n >= 24 then http2_checked_check_span_typed (aU8VecLenTyped buf) off n else false) = false := by
      by_cases hn : n >= 24
      . simp only [hn, dT]; exact cs_f (by omega)
      . simp only [hn, dF, reduceDIte]
    simp only [hc, dF, reduceDIte, Bool.false_eq_true,
        false_iff]; intro h; exact hok (And.intro h.1 (And.intro h.2.1 h.2.2.1))
private theorem preface_byte_bounds (i : Fin 24) : 0 <= rfc9113PrefaceBytes[i.val] /\
    rfc9113PrefaceBytes[i.val] <= 255 := by revert i; decide
private theorem write_preface_loop_props (k : Nat) (hk : k <= 24) (out : List Int) (hlen : aU8VecLenTyped out = 24)
    : let w := http2_checked_write_preface_loop_typed out (24 - (k : Int)) (by omega); aU8VecLenTyped w = 24 /\
    (forall j : Fin 24, j.val < 24 - k -> aU8VecRefTyped w (j.val : Int) = aU8VecRefTyped out (j.val : Int)) /\
    (forall j : Fin 24, 24 - k <= j.val -> aU8VecRefTyped w (j.val : Int) = rfc9113PrefaceBytes[j.val]) := by
  induction k generalizing out with
  | zero =>
    dsimp only; rw [http2_checked_write_preface_loop_typed]; simp (discharger := omega) only [dT]
    exact And.intro hlen (And.intro (fun _ _ => trivial) fun j hj => by omega)
  | succ k ih =>
    dsimp only; rw [http2_checked_write_preface_loop_typed]; let fi : Fin 24 := Fin.mk (24 - (k + 1)) (by omega)
    have hfi : (fi.val : Int) = 24 - ((k + 1 : Nat) : Int) := by dsimp only [fi]; omega
    have hpb := http2_preface_byte_exact.1 fi; rw [hfi] at hpb; have hbd := preface_byte_bounds fi
    simp (discharger := omega) only [dF, show 24 - ((k + 1 : Nat) : Int) + 1 = 24 - (k : Int) by omega, hpb, put_u8_eq]
    have hrec := ih (by omega) (aU8VecSetTyped out (24 - ((k + 1 : Nat) : Int)) rfc9113PrefaceBytes[fi.val])
      (by rw [alien_u8Len_set, hlen])
    refine And.intro hrec.1 (And.intro (fun j hj => ?_) (fun j hj => ?_))
    . rw [hrec.2.1 j (by omega), alien_u8Ref_set_ne _ _ _ _ (by omega) (by omega) (by omega)]
    . by_cases hje : j.val = fi.val
      . rw [show j = fi from Fin.ext hje, hrec.2.1 fi (by dsimp only [fi]; omega), hfi,
          alien_u8Ref_set_same out _ _ (by omega) (by omega) hbd.1 hbd.2]
      . exact hrec.2.2 j (by dsimp only [fi] at hje; omega)
theorem http2_encode_preface_valid : let p := http2_checked_http2_encode_preface_typed; aU8VecLenTyped p = 24 /\
    (forall j : Fin 24, aU8VecRefTyped p (j.val : Int) = rfc9113PrefaceBytes[j.val]) /\
    http2_checked_http2_preface_valid_p_typed p 0 24 = true := by
  have hwp := write_preface_loop_props 24 (by omega) (aU8VecMakeTyped 24 0) (alien_u8Len_make 24 0 (by omega))
  simp only [show (24 : Int) - ((24 : Nat) : Int) = 0 by omega, Nat.sub_self] at hwp
  have hall := fun j => hwp.2.2 j (Nat.zero_le _)
  rw [show http2_checked_http2_encode_preface_typed =
    http2_checked_write_preface_loop_typed (aU8VecMakeTyped 24 0) 0 (by omega) from rfl]
  exact And.intro hwp.1 (And.intro hall ((http2_preface_exact _ 0 24).2 (And.intro (by omega) (And.intro
    (by omega) (And.intro (by rw [hwp.1]; omega) fun j => by simpa only [Int.zero_add] using hall j)))))
theorem http2_setting_err_exact (id val : Int) : (http2_checked_http2_setting_err_typed id val = 0 <->
    Rfc9113SettingOk id val) /\ http2_checked_http2_setting_err_typed id val <= 0 := by
  unfold http2_checked_http2_setting_err_typed Rfc9113SettingOk
  by_cases h2 : id = 2 <;> by_cases h4 : id = 4 <;> by_cases h5 : id = 5 <;> simp [h2, h4, h5] <;> omega
private theorem settings_mod6 {buf : List Int} {p l : Int} (h : Http2ValidSettingsPayload buf p l) : l % 6 = 0 := by
  induction h with | nil => omega | cons _ _ _ _ _ _ _ ih => omega
private theorem validate_settings_loop_iff (k : Nat) (buf : List Int) (p : Int) (hp : 0 <= p)
    (hfit : p + 6 * (k : Int) <= aU8VecLenTyped buf) : http2_checked_validate_settings_loop_typed buf p (k : Int)
    (by omega) = 0 <-> Http2ValidSettingsPayload buf p (6 * (k : Int)) := by
  induction k generalizing p with
  | zero =>
    rw [http2_checked_validate_settings_loop_typed]; simp (discharger := omega) only [dT, true_iff, Int.mul_zero]
    exact Http2ValidSettingsPayload.nil p hp (by omega)
  | succ k ih =>
    rw [http2_checked_validate_settings_loop_typed]
    simp (discharger := omega) only [dF, get_u16be_eq, get_u32be_eq,
        show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega]
    have herr := http2_setting_err_exact (be16 buf p) (be32 buf (p + 2))
    by_cases hlt : http2_checked_http2_setting_err_typed (be16 buf p) (be32 buf (p + 2)) < 0
    . simp only [hlt, dT, reduceDIte]; refine Iff.intro (fun h => absurd h (by omega)) (fun h => ?_)
      generalize hl : 6 * ((k + 1 : Nat) : Int) = l at h
      cases h with | nil => omega | cons _ rem _ _ _ hok _ => have := herr.1.2 hok; omega
    . simp only [hlt, dF, reduceDIte, ih (p + 6) (by omega) (by omega)]; refine Iff.intro (fun ht => ?_) (fun h => ?_)
      . rw [show 6 * ((k + 1 : Nat) : Int) = 6 + 6 * (k : Int) by omega]
        exact Http2ValidSettingsPayload.cons p _ hp (by omega) (by omega) (herr.1.1 (by omega)) ht
      generalize hl : 6 * ((k + 1 : Nat) : Int) = l at h; cases h with
      | nil => omega
      | cons _ rem _ _ _ _ htail => rw [show 6 * (k : Int) = rem by omega]; exact htail
theorem http2_validate_settings_payload_iff (buf : List Int) (pos flen : Int)
    : http2_checked_http2_validate_settings_payload_typed buf pos flen = 0 <-> 0 <= pos /\ 0 <= flen /\
    pos + flen <= aU8VecLenTyped buf /\ Http2ValidSettingsPayload buf pos flen := by
  unfold http2_checked_http2_validate_settings_payload_typed
  by_cases hsp : 0 <= pos /\ 0 <= flen /\ pos + flen <= aU8VecLenTyped buf
  . have hk := validate_settings_loop_iff (flen / 6).toNat buf pos hsp.1 (by omega)
    simp (discharger := omega) only [dF, reduceDIte, (check_span_iff _ _ _).2, alien_u8Len_nonneg, Bool.not_true,
      Bool.false_eq_true, alien_fmod_pos_eq, alien_fdiv_pos_eq, Bool.not_eq_true', decide_eq_false_iff_not]
    by_cases hm : flen % 6 = 0
    . simp only [hm, Int.toNat_of_nonneg (show 0 <= flen / 6 by omega), show 6 * (flen / 6) = flen by omega] at hk
      simp only [hm, not_true_eq_false, dF, reduceDIte, hk]
      exact Iff.intro (fun hp => And.intro hsp.1 (And.intro hsp.2.1 (And.intro hsp.2.2 hp))) fun h => h.2.2.2
    . simp only [hm, not_false_eq_true, dT, reduceDIte]
      exact Iff.intro (by omega) fun h => (hm (settings_mod6 h.2.2.2)).elim
  . have hb : (if _h : flen < 0 then true else !http2_checked_check_span_typed (aU8VecLenTyped buf) pos flen) =
        true := by
      by_cases hf : flen < 0
      . simp only [hf, dT, reduceDIte]
      . simp only [hf, dF, reduceDIte, cs_f (show Not (0 <= pos /\ pos <= aU8VecLenTyped buf /\ 0 <= flen /\
          flen <= aU8VecLenTyped buf - pos) by omega), Bool.not_false]
    simp only [hb, dT]; omega
theorem http2_settings_rejects_bad_mod6 (buf : List Int) (pos flen : Int) (hm : Ne (flen % 6) 0) :
    http2_checked_http2_validate_settings_payload_typed buf pos flen < 0 /\ (0 <= pos /\ 0 <= flen /\ pos + flen <=
    aU8VecLenTyped buf -> http2_checked_http2_validate_settings_payload_typed buf pos flen = -2) := by
  unfold http2_checked_http2_validate_settings_payload_typed; refine And.intro ?_ fun hsp => ?_
  . by_cases hf : flen < 0
    . simp only [hf, dT, reduceDIte]; omega
    . simp (discharger := omega) only [hf, dF, reduceDIte, alien_fmod_pos_eq, Bool.not_eq_true',
        decide_eq_false_iff_not, hm, not_false_eq_true, dT]; (try split) <;> omega
  . simp (discharger := omega) only [dF, reduceDIte, (check_span_iff _ _ _).2, alien_u8Len_nonneg, Bool.not_true,
      Bool.false_eq_true, alien_fmod_pos_eq, Bool.not_eq_true', decide_eq_false_iff_not, hm, not_false_eq_true, dT,
          reduceDIte]
theorem http2_settings_rejects_enable_push (val : Int) (h : val < 0 \/ val > 1)
    : http2_checked_http2_setting_err_typed 2 val = -3 := by
  unfold http2_checked_http2_setting_err_typed; simp; omega
theorem http2_settings_rejects_initial_window (val : Int) (h : val < 0 \/ val > 2147483647)
    : http2_checked_http2_setting_err_typed 4 val = -4 := by
  unfold http2_checked_http2_setting_err_typed; simp; omega
theorem http2_settings_rejects_max_frame_size (val : Int) (h : val < 16384 \/ val > 16777215)
    : http2_checked_http2_setting_err_typed 5 val = -3 := by
  unfold http2_checked_http2_setting_err_typed; simp; omega
/-! ## Section 4: All 10 RFC 9113 Frame Types, Continuation Lockout & Full Stream Proofs -/
private theorem payload_precond_iff (buf : List Int) (pos flen ftype flags sid expectCont : Int)
    : ((((((((((decide (flen < 0) || decide (pos < 0)) || decide (pos > aU8VecLenTyped buf)) || decide (ftype < 0))
    || decide (ftype > 255)) || decide (flags < 0)) || decide (flags > 255)) || decide (sid < 0))
    || decide (sid > 2147483647)) || decide (expectCont < 0)) || decide (expectCont > 2147483647)) = false <->
    (0 <= pos /\ pos <= aU8VecLenTyped buf) /\ 0 <= flen /\ (0 <= ftype /\ ftype <= 255) /\ (0 <= flags /\ flags <= 255)
    /\ (0 <= sid /\ sid <= 2147483647) /\ (0 <= expectCont /\ expectCont <= 2147483647) := by
  simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
theorem http2_validate_frame_payload_rejects_oversize_flen (buf : List Int) (pos flen ftype flags sid expectCont : Int)
    (strict : Bool) (hpos : 0 <= pos /\ pos <= aU8VecLenTyped buf) (hflen : flen > 16777215)
    (ht : 0 <= ftype /\ ftype <= 255) (hfl : 0 <= flags /\ flags <= 255) (hs : 0 <= sid /\ sid <= 2147483647)
    (hec : 0 <= expectCont /\ expectCont <= 2147483647) : http2_checked_http2_validate_frame_payload_typed buf pos flen
    ftype flags sid expectCont strict = -2 := by
  unfold http2_checked_http2_validate_frame_payload_typed
  rw [(payload_precond_iff buf pos flen ftype flags sid expectCont).2 (by omega)]
  simp only [Bool.false_eq_true, reduceDIte]; simp only [hflen, reduceDIte]
theorem http2_validate_frame_payload_rejects_oob (buf : List Int) (pos flen ftype flags sid expectCont : Int) (strict :
    Bool) (hbad : pos < 0 \/ flen < 0 \/ pos > aU8VecLenTyped buf \/ (flen <= 16777215 /\ flen > aU8VecLenTyped buf -
    pos)) : http2_checked_http2_validate_frame_payload_typed buf pos flen ftype flags sid expectCont strict = -1 := by
  unfold http2_checked_http2_validate_frame_payload_typed
  by_cases hr : (0 <= pos /\ 0 <= flen /\ pos <= aU8VecLenTyped buf) /\ (0 <= ftype /\ ftype <= 255) /\
    (0 <= flags /\ flags <= 255) /\ (0 <= sid /\ sid <= 2147483647) /\ (0 <= expectCont /\ expectCont <= 2147483647)
  . rw [(payload_precond_iff buf pos flen ftype flags sid expectCont).2 (by omega)]
    have h1 : Not (flen > 16777215) := by omega
    have h2 : flen > aU8VecLenTyped buf - pos := by omega
    simp only [Bool.false_eq_true, reduceDIte]; simp only [h1, h2, reduceDIte]
  . have hg := mt (payload_precond_iff buf pos flen ftype flags sid expectCont).1 (by omega)
    rw [dT (by simpa only [Bool.not_eq_false] using hg)]
theorem http2_data_frame_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool) (hspan : 0 <= pos /\ 0 <=
    flen /\ pos + flen <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags <= 255) (hs : 0 <= sid /\ sid <= 2147483647) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen 0 flags sid 0 strict = 0 <-> flen <= 16777215 /\ 1 <=
    sid /\ ((flags / 8) % 2 = 1 -> 1 <= flen /\ aU8VecRefTyped buf pos < flen) := by
  delta http2_checked_http2_validate_frame_payload_typed http2_checked_validate_data_typed; dsimp only
  simp only [alien_fdiv_pos_eq _ 8 (by omega), alien_fmod_pos_eq _ 2 (by omega)]
  rw [dF (by simp only [BN]; omega)]; by_cases hf : flen > 16777215
  . rw [dT hf]; omega
  rw [dF hf, dF (by omega), dF (by omega), dite_true]
  by_cases hp : (flags / 8) % 2 = 1 <;>
    simp only [hp, decide_true, decide_false, reduceDIte, reduceIte, Int.reduceAdd, Int.reduceEq, Bool.false_eq_true,
      BN, dite_eq_ite, true_implies, false_implies, and_true, Bool.not_true, Bool.not_false] <;>
    (repeat' split) <;> (try simp (discharger := omega) only [get_u8_eq, BN, true_iff, true_and, ne_eq] at *) <;> omega
theorem http2_headers_frame_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool) (hspan : 0 <= pos /\ 0 <=
    flen /\ pos + flen <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags <= 255) (hs : 0 <= sid /\ sid <= 2147483647) :
    (http2_checked_http2_validate_frame_payload_typed buf pos flen 1 flags sid 0 strict = 0 <-> flen <= 16777215 /\ 1 <=
    sid /\ (if (flags / 8) % 2 = 1 then 1 else 0) + (if (flags / 32) % 2 = 1 then 5 else 0) <= flen /\ ((flags / 8) % 2
    = 1 -> 1 + (if (flags / 32) % 2 = 1 then 5 else 0) + aU8VecRefTyped buf pos <= flen) /\ ((flags / 32) % 2 = 1 -> Ne
    (be31 buf (pos + (if (flags / 8) % 2 = 1 then 1 else 0))) sid)) /\ http2_checked_http2_next_cont_sid_typed 1 flags
    sid 0 = (if (flags / 4) % 2 = 1 then 0 else sid) := by
  refine And.intro ?_ (by simp only [http2_checked_http2_next_cont_sid_typed, Int.reduceEq, reduceDIte, reduceIte,
    alien_fdiv_pos_eq _ 4 (by omega), alien_fmod_pos_eq _ 2 (by omega), BN, true_or, dite_true, dite_eq_ite])
  delta http2_checked_http2_validate_frame_payload_typed http2_checked_validate_headers_typed; dsimp only
  simp only [alien_fdiv_pos_eq _ 8 (by omega), alien_fdiv_pos_eq _ 32 (by omega), alien_fmod_pos_eq _ 2 (by omega)]
  rw [dF (by simp only [BN]; omega)]; by_cases hf : flen > 16777215
  . rw [dT hf]; omega
  rw [dF hf, dF (by omega), dF (by omega), dF (by decide), dite_true]
  by_cases hp : (flags / 8) % 2 = 1 <;> by_cases hq : (flags / 32) % 2 = 1 <;>
    simp only [hp, hq, decide_true, decide_false, reduceDIte, reduceIte, Int.reduceAdd, Bool.false_eq_true, BN,
      dite_eq_ite, true_implies, false_implies, and_true, Int.add_zero, Int.zero_add] <;>
    (repeat' split) <;> (try simp (discharger := omega) only [get_u8_eq, get_u31be_eq, BN, true_iff, true_and, ne_eq]
        at *) <;> omega
theorem http2_priority_frame_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 <= pos /\ 0 <= flen /\ pos + flen <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags <= 255)
    (hs : 0 <= sid /\ sid <= 2147483647) : http2_checked_http2_validate_frame_payload_typed buf pos flen 2 flags sid 0
    strict = 0 <-> 1 <= sid /\ flen = 5 /\ Ne (be31 buf pos) sid := by
  simp only [http2_checked_http2_validate_frame_payload_typed, reduceDIte, reduceIte, Int.reduceEq, Int.reduceGT,
      Int.reduceLT, BL]; simp (discharger := omega) only [reduceDIte, dT, dF, BN]; repeat' split
  all_goals (try simp (discharger := omega) only [reduceDIte, reduceIte, Int.reduceEq, dT, dF, iT, iF, BN, get_u8_eq,
      get_u31be_eq, Int.add_zero, eq_self_iff_true, true_iff, false_iff] at *); all_goals omega
theorem http2_rst_stream_frame_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 <= pos /\ 0 <= flen /\ pos + flen <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags <= 255)
    (hs : 0 <= sid /\ sid <= 2147483647) : http2_checked_http2_validate_frame_payload_typed buf pos flen 3 flags sid 0
    strict = 0 <-> 1 <= sid /\ flen = 4 := by
  simp only [http2_checked_http2_validate_frame_payload_typed, reduceDIte, reduceIte, Int.reduceEq, Int.reduceGT,
      Int.reduceLT, BL]; simp (discharger := omega) only [reduceDIte, dT, dF, BN]; repeat' split
  all_goals (try simp (discharger := omega) only [reduceDIte, reduceIte, Int.reduceEq, dT, dF, iT, iF, BN, get_u8_eq,
      get_u31be_eq, Int.add_zero, eq_self_iff_true, true_iff, false_iff] at *); all_goals omega
theorem http2_settings_frame_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool) (hspan : 0 <= pos /\ 0 <=
    flen /\ pos + flen <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags <= 255) (hs : 0 <= sid /\ sid <= 2147483647) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen 4 flags sid 0 strict = 0 <-> flen <= 16777215 /\ sid =
    0 /\ ((flags % 2 = 1 /\ flen = 0) \/ (flags % 2 = 0 /\ Http2ValidSettingsPayload buf pos flen)) := by
  simp only [http2_checked_http2_validate_frame_payload_typed, reduceDIte, reduceIte, Int.reduceEq, Int.reduceGT,
      Int.reduceLT, BL]; simp (discharger := omega) only [reduceDIte, dT, dF, BN]; repeat' split
  all_goals (try simp (discharger := omega) only [reduceDIte, reduceIte, Int.reduceEq, dT, dF, iT, iF, BN, get_u8_eq,
      get_u31be_eq, Int.add_zero, eq_self_iff_true, true_iff, false_iff,
      http2_validate_settings_payload_iff, hspan, true_and] at *)
  all_goals (first | omega | exact Iff.intro (fun h => And.intro (by omega) (And.intro (by omega) (Or.inr
    (And.intro (by omega) h)))) fun h => h.2.2.elim (fun h' => absurd h'.1 (by omega)) And.right)
theorem http2_push_promise_frame_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 <= pos /\ 0 <= flen /\ pos + flen <= aU8VecLenTyped buf)
    (hfl : 0 <= flags /\ flags <= 255) (hs : 0 <= sid /\ sid <= 2147483647) :
    (http2_checked_http2_validate_frame_payload_typed buf pos flen 5 flags sid 0 strict = 0 <->
      flen <= 16777215 /\ 1 <= sid /\ sid % 2 = 1 /\ (if (flags / 8) % 2 = 1 then 1 else 0) + 4 <= flen /\
      ((flags / 8) % 2 = 1 -> 5 + aU8VecRefTyped buf pos <= flen) /\
      (let pr := be31 buf (pos + (if (flags / 8) % 2 = 1 then 1 else 0)); Ne pr 0 /\ pr % 2 = 0)) /\
    http2_checked_http2_next_cont_sid_typed 5 flags sid 0 = (if (flags / 4) % 2 = 1 then 0 else sid) := by
  refine And.intro ?_ (by simp only [http2_checked_http2_next_cont_sid_typed, Int.reduceEq, reduceDIte, reduceIte,
    alien_fdiv_pos_eq _ 4 (by omega), alien_fmod_pos_eq _ 2 (by omega), BN, true_or, or_true, dite_true, dite_eq_ite])
  delta http2_checked_http2_validate_frame_payload_typed http2_checked_validate_push_promise_typed; dsimp only
  simp only [alien_fdiv_pos_eq _ 8 (by omega), alien_fmod_pos_eq _ 2 (by omega)]
  rw [dF (by simp only [BN]; omega)]; by_cases hf : flen > 16777215
  . rw [dT hf]; omega
  rw [dF hf, dF (by omega), dF (by omega)]; simp only [reduceDIte]
  by_cases hp : (flags / 8) % 2 = 1 <;>
    simp only [hp, decide_true, decide_false, reduceDIte, reduceIte, Int.reduceAdd, Int.reduceEq, Bool.false_eq_true,
        BN,
      dite_eq_ite, true_implies, false_implies, and_true, Int.add_zero, Int.zero_add] <;>
    (repeat' split) <;> (try simp (discharger := omega) only [get_u8_eq, get_u31be_eq, BN, true_iff, true_and, ne_eq,
      alien_fmod_pos_eq _ 2 (by omega)] at *) <;> omega
theorem http2_ping_frame_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool) (hspan : 0 <= pos /\ 0 <=
    flen /\ pos + flen <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags <= 255) (hs : 0 <= sid /\ sid <= 2147483647) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen 6 flags sid 0 strict = 0 <-> sid = 0 /\ flen = 8 := by
  simp only [http2_checked_http2_validate_frame_payload_typed, reduceDIte, reduceIte, Int.reduceEq, Int.reduceGT,
      Int.reduceLT, BL]; simp (discharger := omega) only [reduceDIte, dT, dF, BN]; repeat' split
  all_goals (try simp (discharger := omega) only [reduceDIte, reduceIte, Int.reduceEq, dT, dF, iT, iF, BN, get_u8_eq,
      get_u31be_eq, Int.add_zero, eq_self_iff_true, true_iff, false_iff] at *); all_goals omega
theorem http2_goaway_frame_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 <= pos /\ 0 <= flen /\ pos + flen <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags <= 255)
    (hs : 0 <= sid /\ sid <= 2147483647) : http2_checked_http2_validate_frame_payload_typed buf pos flen 7 flags sid 0
    strict = 0 <-> sid = 0 /\ 8 <= flen /\ flen <= 16777215 := by
  simp only [http2_checked_http2_validate_frame_payload_typed, reduceDIte, reduceIte, Int.reduceEq, Int.reduceGT,
      Int.reduceLT, BL]; simp (discharger := omega) only [reduceDIte, dT, dF, BN]; repeat' split
  all_goals (try simp (discharger := omega) only [reduceDIte, reduceIte, Int.reduceEq, dT, dF, iT, iF, BN, get_u8_eq,
      get_u31be_eq, Int.add_zero, eq_self_iff_true, true_iff, false_iff] at *); all_goals omega
theorem http2_window_update_frame_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 <= pos /\ 0 <= flen /\ pos + flen <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags <= 255)
    (hs : 0 <= sid /\ sid <= 2147483647) : http2_checked_http2_validate_frame_payload_typed buf pos flen 8 flags sid 0
    strict = 0 <-> flen = 4 /\ 1 <= be31 buf pos /\ be31 buf pos <= 2147483647 := by
  have := be31_bounds buf pos
  simp only [http2_checked_http2_validate_frame_payload_typed, reduceDIte, reduceIte, Int.reduceEq, Int.reduceGT,
      Int.reduceLT, BL]; simp (discharger := omega) only [reduceDIte, dT, dF, BN]; repeat' split
  all_goals (try simp (discharger := omega) only [reduceDIte, reduceIte, Int.reduceEq, dT, dF, iT, iF, BN, get_u8_eq,
      get_u31be_eq, Int.add_zero, eq_self_iff_true, true_iff, false_iff] at *); all_goals omega
theorem http2_continuation_lockout_exact (buf : List Int) (pos flen ftype flags sid expectCont : Int) (strict : Bool)
    (hspan : 0 <= pos /\ 0 <= flen /\ pos + flen <= aU8VecLenTyped buf) (ht : 0 <= ftype /\ ftype <= 255) (hfl : 0 <=
    flags /\ flags <= 255) (hs : 0 <= sid /\ sid <= 2147483647) (hec : 0 <= expectCont /\ expectCont <= 2147483647) :
    (expectCont > 0 -> (http2_checked_http2_validate_frame_payload_typed buf pos flen ftype flags sid expectCont strict
    = 0 <-> flen <= 16777215 /\ ftype = 9 /\ sid = expectCont) /\ (ftype = 9 -> http2_checked_http2_next_cont_sid_typed
    9 flags sid expectCont = (if (flags / 4) % 2 = 1 then 0 else expectCont))) /\ (expectCont = 0 -> ftype = 9 -> flen
    <= 16777215 -> http2_checked_http2_validate_frame_payload_typed buf pos flen 9 flags sid 0 strict = -3) := by
  refine And.intro (fun hgt => And.intro ?_ fun _ => ?_) fun h0 h9 hf => ?_ <;>
    simp only [http2_checked_http2_validate_frame_payload_typed, http2_checked_http2_next_cont_sid_typed, reduceDIte,
        reduceIte, Int.reduceEq, Int.reduceGT, Int.reduceLT, BL] <;> simp (discharger := omega) only [reduceDIte, dT,
        dF, BN] <;> repeat' split
  all_goals (try simp (discharger := omega) only [reduceDIte, reduceIte, Int.reduceEq, dT, dF, iT, iF, BN, get_u8_eq,
      get_u31be_eq, Int.add_zero, eq_self_iff_true, true_iff, false_iff] at *); all_goals omega
theorem http2_unknown_frame_policy_exact (buf : List Int) (pos flen ftype flags sid : Int) (strict : Bool) (hspan : 0 <=
    pos /\ 0 <= flen /\ pos + flen <= aU8VecLenTyped buf) (ht : 10 <= ftype /\ ftype <= 255) (hfl : 0 <= flags /\ flags
    <= 255) (hs : 0 <= sid /\ sid <= 2147483647) : http2_checked_http2_validate_frame_payload_typed buf pos flen ftype
    flags sid 0 strict = 0 <-> flen <= 16777215 /\ strict = false := by
  simp only [http2_checked_http2_validate_frame_payload_typed, reduceDIte, reduceIte, Int.reduceEq, Int.reduceGT,
      Int.reduceLT, BL]; simp (discharger := omega) only [reduceDIte, dT, dF, BN]; repeat' split
  all_goals (try simp (discharger := omega) only [reduceDIte, reduceIte, Int.reduceEq, dT, dF, iT, iF, BN, get_u8_eq,
      get_u31be_eq, Int.add_zero, eq_self_iff_true, true_iff, false_iff,
      Bool.not_eq_true] at *)
  all_goals (first | omega | (cases strict <;> simp_all))
/-! ### Exact RFC 9113 Wire Error-Code Theorems (`-2` FRAME_SIZE_ERROR, `-3` PROTOCOL_ERROR) -/
theorem http2_err_ping_bad_len (buf : List Int) (pos flen flags : Int) (strict : Bool) (hspan : 0 <= pos /\ 0 <= flen /\
    flen <= 16777215 /\ pos + flen <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags <= 255) (hne : Ne flen 8) :
    http2_checked_http2_validate_frame_payload_typed buf pos flen 6 flags 0 0 strict = -2 := by
  simp only [http2_checked_http2_validate_frame_payload_typed, reduceDIte, reduceIte, Int.reduceEq, Int.reduceGT,
      Int.reduceLT, BL]; simp (discharger := omega) only [reduceDIte, dT, dF, BN]
theorem http2_err_rst_stream_bad_len (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 <= pos /\ 0 <= flen /\ flen <= 16777215 /\ pos + flen <= aU8VecLenTyped buf)
    (hfl : 0 <= flags /\ flags <= 255) (hs : 1 <= sid /\ sid <= 2147483647) (hne : Ne flen 4)
    : http2_checked_http2_validate_frame_payload_typed buf pos flen 3 flags sid 0 strict = -2 := by
  simp only [http2_checked_http2_validate_frame_payload_typed, reduceDIte, reduceIte, Int.reduceEq, Int.reduceGT,
      Int.reduceLT, BL]; simp (discharger := omega) only [reduceDIte, dT, dF, BN]
theorem http2_err_goaway_bad_len (buf : List Int) (pos flen flags : Int) (strict : Bool)
    (hspan : 0 <= pos /\ 0 <= flen /\ pos + flen <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags <= 255)
    (hlt : flen < 8) : http2_checked_http2_validate_frame_payload_typed buf pos flen 7 flags 0 0 strict = -2 := by
  simp only [http2_checked_http2_validate_frame_payload_typed, reduceDIte, reduceIte, Int.reduceEq, Int.reduceGT,
      Int.reduceLT, BL]; simp (discharger := omega) only [reduceDIte, dT, dF, BN]
theorem http2_err_settings_ack_nonempty (buf : List Int) (pos flen flags : Int) (strict : Bool) (hspan : 0 <= pos /\ 0
    <= flen /\ flen <= 16777215 /\ pos + flen <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags <= 255 /\ flags % 2 = 1)
    (hne : Ne flen 0) : http2_checked_http2_validate_frame_payload_typed buf pos flen 4 flags 0 0 strict = -2 := by
  simp only [http2_checked_http2_validate_frame_payload_typed, reduceDIte, reduceIte, Int.reduceEq, Int.reduceGT,
      Int.reduceLT, BL]; simp (discharger := omega) only [reduceDIte, dT, dF, BN]
theorem http2_err_continuation_lockout (buf : List Int) (pos flen ftype flags sid expectCont : Int) (strict : Bool)
    (hspan : 0 <= pos /\ 0 <= flen /\ flen <= 16777215 /\ pos + flen <= aU8VecLenTyped buf)
    (ht : 0 <= ftype /\ ftype <= 255) (hfl : 0 <= flags /\ flags <= 255) (hs : 0 <= sid /\ sid <= 2147483647)
    (hec : 1 <= expectCont /\ expectCont <= 2147483647) (hviol : Ne ftype 9 \/ Ne sid expectCont)
    : http2_checked_http2_validate_frame_payload_typed buf pos flen ftype flags sid expectCont strict = -3 := by
  simp only [http2_checked_http2_validate_frame_payload_typed, reduceDIte, reduceIte, Int.reduceEq, Int.reduceGT,
      Int.reduceLT, BL]; simp (discharger := omega) only [reduceDIte, dT, dF, BN]
theorem http2_err_window_update_zero_inc (buf : List Int) (pos flags sid : Int) (strict : Bool) (hspan : 0 <= pos /\ pos
    + 4 <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags <= 255) (hs : 0 <= sid /\ sid <= 2147483647) (hz : be31 buf
    pos = 0) : http2_checked_http2_validate_frame_payload_typed buf pos 4 8 flags sid 0 strict = -3 := by
  simp only [http2_checked_http2_validate_frame_payload_typed, reduceDIte, reduceIte, Int.reduceEq, Int.reduceGT,
      Int.reduceLT, BL]; simp (discharger := omega) only [reduceDIte, dT, dF, BN]; repeat' split
  all_goals (try simp (discharger := omega) only [reduceDIte, reduceIte, Int.reduceEq, dT, dF, iT, iF, BN, get_u8_eq,
      get_u31be_eq, Int.add_zero, eq_self_iff_true, true_iff, false_iff] at *); all_goals omega
theorem http2_err_push_promise_bad_sids (buf : List Int) (pos flen flags sid : Int) (strict : Bool)
    (hspan : 0 <= pos /\ 0 <= flen /\ flen <= 16777215 /\ pos + flen <= aU8VecLenTyped buf)
    (hfl : 0 <= flags /\ flags <= 255) (hs : 0 <= sid /\ sid <= 2147483647) :
    (sid % 2 = 0 -> http2_checked_http2_validate_frame_payload_typed buf pos flen 5 flags sid 0 strict = -3) /\
    (sid % 2 = 1 -> (if (flags / 8) % 2 = 1 then 1 else 0) + 4 <= flen ->
      ((flags / 8) % 2 = 1 -> 5 + aU8VecRefTyped buf pos <= flen) ->
      (let pr := be31 buf (pos + (if (flags / 8) % 2 = 1 then 1 else 0)); pr = 0 \/ Ne (pr % 2) 0) ->
      http2_checked_http2_validate_frame_payload_typed buf pos flen 5 flags sid 0 strict = -3) := by
  dsimp only; delta http2_checked_http2_validate_frame_payload_typed http2_checked_validate_push_promise_typed
  dsimp only; simp only [alien_fdiv_pos_eq _ 8 (by omega), alien_fmod_pos_eq _ 2 (by omega)]
  rw [dF (by simp only [BN]; omega), dF (by omega), dF (by omega), dF (by omega)]; simp only [reduceDIte]
  by_cases hp : (flags / 8) % 2 = 1 <;>
    simp only [hp, decide_true, decide_false, reduceDIte, reduceIte, Int.reduceAdd, Int.reduceEq, Bool.false_eq_true,
      BN, dite_eq_ite, Int.add_zero, Int.zero_add] <;> refine And.intro ?_ ?_ <;> intros <;> (repeat' split) <;>
    (try simp (discharger := omega) only [get_u8_eq, get_u31be_eq, BN, alien_fmod_pos_eq _ 2 (by omega)] at *) <;> omega
theorem http2_err_data_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool) (hspan : 0 <= pos /\ 0 <= flen
    /\ flen <= 16777215 /\ pos + flen <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags <= 255) (hs : 0 <= sid /\ sid <=
    2147483647) : (sid = 0 -> http2_checked_http2_validate_frame_payload_typed buf pos flen 0 flags sid 0 strict = -3)
    /\ (Ne sid 0 -> (flags / 8) % 2 = 1 -> flen < 1 -> http2_checked_http2_validate_frame_payload_typed buf pos flen 0
    flags sid 0 strict = -2) /\ (Ne sid 0 -> (flags / 8) % 2 = 1 -> 1 <= flen -> aU8VecRefTyped buf pos >= flen ->
    http2_checked_http2_validate_frame_payload_typed buf pos flen 0 flags sid 0 strict = -3) := by
  refine And.intro (fun _ => ?_) (And.intro (fun _ _ _ => ?_) (fun _ _ _ _ => ?_)) <;> simp only
      [http2_checked_http2_validate_frame_payload_typed, http2_checked_validate_data_typed, reduceDIte, reduceIte,
      Int.reduceEq, Int.reduceGT, Int.reduceLT, BL] <;> simp (discharger := omega) only [reduceDIte, dT, dF, BN] <;>
    repeat' split
  all_goals (try simp (discharger := omega) only [reduceDIte, reduceIte, Int.reduceEq, dT, dF, iT, iF, BN, get_u8_eq,
      get_u31be_eq, Int.add_zero, eq_self_iff_true, true_iff, false_iff] at *); all_goals omega
theorem http2_err_headers_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool) (hspan : 0 <= pos /\ 0 <=
    flen /\ flen <= 16777215 /\ pos + flen <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags <= 255) (hs : 0 <= sid /\
    sid <= 2147483647) : let padHdr := if (flags / 8) % 2 = 1 then 1 else 0;
    let lead := padHdr + (if (flags / 32) % 2 = 1 then 5 else 0); (sid = 0 ->
    http2_checked_http2_validate_frame_payload_typed buf pos flen 1 flags sid 0 strict = -3) /\ (Ne sid 0 -> flen < lead
    -> http2_checked_http2_validate_frame_payload_typed buf pos flen 1 flags sid 0 strict = -2) /\ (Ne sid 0 -> lead <=
    flen -> (flags / 8) % 2 = 1 -> lead + aU8VecRefTyped buf pos > flen ->
    http2_checked_http2_validate_frame_payload_typed buf pos flen 1 flags sid 0 strict = -3) /\ (Ne sid 0 -> lead <=
    flen -> ((flags / 8) % 2 = 1 -> lead + aU8VecRefTyped buf pos <= flen) -> (flags / 32) % 2 = 1 -> be31 buf (pos +
    padHdr) = sid -> http2_checked_http2_validate_frame_payload_typed buf pos flen 1 flags sid 0 strict = -3) := by
  dsimp only; delta http2_checked_http2_validate_frame_payload_typed http2_checked_validate_headers_typed; dsimp only
  simp only [alien_fdiv_pos_eq _ 8 (by omega), alien_fdiv_pos_eq _ 32 (by omega), alien_fmod_pos_eq _ 2 (by omega)]
  rw [dF (by simp only [BN]; omega), dF (by omega), dF (by omega), dF (by omega), dF (by decide), dite_true]
  by_cases hp : (flags / 8) % 2 = 1 <;> by_cases hq : (flags / 32) % 2 = 1 <;>
    simp only [hp, hq, decide_true, decide_false, reduceDIte, reduceIte, Int.reduceAdd, Int.reduceEq,
      Bool.false_eq_true, BN, dite_eq_ite, true_implies, false_implies, and_true, Int.add_zero, Int.zero_add] <;>
    refine And.intro ?_ (And.intro ?_ (And.intro ?_ ?_)) <;> intros <;> (repeat' split) <;>
    (try simp (discharger := omega) only [get_u8_eq, get_u31be_eq, BN] at *) <;> omega
theorem http2_err_priority_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool) (hspan : 0 <= pos /\ 0 <=
    flen /\ flen <= 16777215 /\ pos + flen <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags <= 255) (hs : 0 <= sid /\
    sid <= 2147483647) : (sid = 0 -> http2_checked_http2_validate_frame_payload_typed buf pos flen 2 flags sid 0 strict
    = -3) /\ (Ne sid 0 -> Ne flen 5 -> http2_checked_http2_validate_frame_payload_typed buf pos flen 2 flags sid 0
    strict = -2) /\ (Ne sid 0 -> flen = 5 -> be31 buf pos = sid -> http2_checked_http2_validate_frame_payload_typed buf
    pos flen 2 flags sid 0 strict = -3) := by
  refine And.intro (fun _ => ?_) (And.intro (fun _ _ => ?_) (fun _ _ _ => ?_)) <;> simp only
      [http2_checked_http2_validate_frame_payload_typed, reduceDIte, reduceIte, Int.reduceEq, Int.reduceGT,
      Int.reduceLT, BL] <;> simp (discharger := omega) only [reduceDIte, dT, dF, BN] <;> repeat' split
  all_goals (try simp (discharger := omega) only [reduceDIte, reduceIte, Int.reduceEq, dT, dF, iT, iF, BN, get_u8_eq,
      get_u31be_eq, Int.add_zero, eq_self_iff_true, true_iff, false_iff] at *); all_goals omega
theorem http2_err_push_promise_len_pad_exact (buf : List Int) (pos flen flags sid : Int) (strict : Bool) (hspan : 0 <=
    pos /\ 0 <= flen /\ flen <= 16777215 /\ pos + flen <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags <= 255) (hs : 0
    <= sid /\ sid <= 2147483647) : let lead := (if (flags / 8) % 2 = 1 then 1 else 0) + 4; (sid % 2 = 1 -> flen < lead
    -> http2_checked_http2_validate_frame_payload_typed buf pos flen 5 flags sid 0 strict = -2) /\ (sid % 2 = 1 -> lead
    <= flen -> (flags / 8) % 2 = 1 -> 5 + aU8VecRefTyped buf pos > flen ->
    http2_checked_http2_validate_frame_payload_typed buf pos flen 5 flags sid 0 strict = -3) := by
  dsimp only; delta http2_checked_http2_validate_frame_payload_typed http2_checked_validate_push_promise_typed
  dsimp only; simp only [alien_fdiv_pos_eq _ 8 (by omega), alien_fmod_pos_eq _ 2 (by omega)]
  rw [dF (by simp only [BN]; omega), dF (by omega), dF (by omega), dF (by omega)]; simp only [reduceDIte]
  by_cases hp : (flags / 8) % 2 = 1 <;>
    simp only [hp, decide_true, decide_false, reduceDIte, reduceIte, Int.reduceAdd, Int.reduceEq, Bool.false_eq_true,
      BN, dite_eq_ite, Int.add_zero, Int.zero_add] <;> refine And.intro ?_ ?_ <;> intros <;> (repeat' split) <;>
    (try simp (discharger := omega) only [get_u8_eq, get_u31be_eq, BN, alien_fmod_pos_eq _ 2 (by omega)] at *) <;> omega
theorem http2_err_stream_zero_and_fixed_frames_exact (buf : List Int) (pos flen ftype flags sid : Int) (strict : Bool)
    (hspan : 0 <= pos /\ 0 <= flen /\ flen <= 16777215 /\ pos + flen <= aU8VecLenTyped buf) (hfl : 0 <= flags /\ flags
    <= 255) (hs : 0 <= sid /\ sid <= 2147483647) : (sid = 0 -> http2_checked_http2_validate_frame_payload_typed buf pos
    flen 3 flags sid 0 strict = -3) /\ (Ne sid 0 -> http2_checked_http2_validate_frame_payload_typed buf pos flen 4
    flags sid 0 strict = -3) /\ (Ne sid 0 -> http2_checked_http2_validate_frame_payload_typed buf pos flen 6 flags sid 0
    strict = -3) /\ (Ne sid 0 -> http2_checked_http2_validate_frame_payload_typed buf pos flen 7 flags sid 0 strict =
    -3) /\ (Ne flen 4 -> http2_checked_http2_validate_frame_payload_typed buf pos flen 8 flags sid 0 strict = -2) /\ (10
    <= ftype /\ ftype <= 255 -> http2_checked_http2_validate_frame_payload_typed buf pos flen ftype flags sid 0 true =
    -3) := by
  refine And.intro (fun _ => ?_) (And.intro (fun _ => ?_) (And.intro (fun _ => ?_) (And.intro (fun _ => ?_)
    (And.intro (fun _ => ?_) (fun _ => ?_))))) <;> simp only [http2_checked_http2_validate_frame_payload_typed,
        reduceDIte, reduceIte, Int.reduceEq, Int.reduceGT, Int.reduceLT,
        BL] <;> simp (discharger := omega) only [reduceDIte, dT, dF, BN]
theorem http2_err_settings_payload_oob (buf : List Int) (pos flen : Int)
    (hbad : flen < 0 \/ pos < 0 \/ pos > aU8VecLenTyped buf \/ flen > aU8VecLenTyped buf - pos)
    : http2_checked_http2_validate_settings_payload_typed buf pos flen = -1 := by
  unfold http2_checked_http2_validate_settings_payload_typed; by_cases hf : flen < 0
  . simp only [hf, dT, reduceDIte]
  . simp only [hf, dF, reduceDIte, cs_f (show Not (0 <= pos /\ pos <= aU8VecLenTyped buf /\ 0 <= flen /\
      flen <= aU8VecLenTyped buf - pos) by omega), Bool.not_false, dT]
theorem http2_err_validate_frame_exact (buf : List Int) (pos end_ mfs expectCont : Int) (strict : Bool) : (Not (16384 <=
    mfs /\ mfs <= 16777215) -> http2_checked_http2_validate_frame_typed buf pos end_ mfs expectCont strict = -1) /\
    (16384 <= mfs /\ mfs <= 16777215 -> (pos < 0 \/ end_ < 0 \/ pos > end_ \/ end_ > aU8VecLenTyped buf) ->
    http2_checked_http2_validate_frame_typed buf pos end_ mfs expectCont strict = -1) /\ (16384 <= mfs /\ mfs <=
    16777215 -> 0 <= pos /\ pos <= end_ /\ end_ <= aU8VecLenTyped buf /\ end_ - pos < 9 ->
    http2_checked_http2_validate_frame_typed buf pos end_ mfs expectCont strict = -1) /\ (16384 <= mfs /\ mfs <=
    16777215 -> 0 <= pos /\ pos + 9 <= end_ /\ end_ <= aU8VecLenTyped buf -> be24 buf pos > mfs ->
    http2_checked_http2_validate_frame_typed buf pos end_ mfs expectCont strict = -2) /\ (16384 <= mfs /\ mfs <=
    16777215 -> 0 <= pos /\ pos + 9 <= end_ /\ end_ <= aU8VecLenTyped buf -> be24 buf pos <= mfs -> be24 buf pos > end_
    - (pos + 9) -> http2_checked_http2_validate_frame_typed buf pos end_ mfs expectCont strict = -1) := by
  delta http2_checked_http2_validate_frame_typed; dsimp only
  refine And.intro (fun hm => ?_) (And.intro (fun hm hb => ?_) (And.intro (fun hm hb => ?_) (And.intro
    (fun hm hb hf => ?_) fun hm hb hf hf2 => ?_)))
  . have hv := Bool.eq_false_iff.2 fun h => hm ((http2_valid_max_frame_size_exact mfs).1 h)
    rw [dT (show (!http2_checked_http2_valid_max_frame_size_p_typed mfs) = true by rw [Bool.not_eq_true']; exact hv)]
  all_goals rw [dF (show Not ((!http2_checked_http2_valid_max_frame_size_p_typed mfs) = true)
      by rw [(http2_valid_max_frame_size_exact mfs).2 hm]; decide)]
  . rw [dT (show (((decide (pos < 0) || decide (end_ < 0)) || decide (pos > end_)) || decide (end_ > aU8VecLenTyped
      buf)) = true by simp only [BN]; omega)]
  all_goals rw [dF (show Not ((((decide (pos < 0) || decide (end_ < 0)) || decide (pos > end_)) || decide (end_ >
      aU8VecLenTyped buf)) = true) by simp only [BN]; omega)]
  . rw [dT (show end_ - pos < 9 by omega)]
  all_goals rw [dF (show Not (end_ - pos < 9) by omega), get_u24be_eq buf pos (by omega) (by omega)]
  . rw [dT hf]
  . rw [dF (show Not (be24 buf pos > mfs) by omega), dT hf2]
theorem http2_err_validate_stream_exact (buf : List Int) (off n pos end_ mfs maxFrames expectCont rem : Int) (strict :
    Bool) (hrem : 0 <= rem) : (Not (16384 <= mfs /\ mfs <= 16777215) -> http2_checked_http2_validate_stream_typed buf
    off n mfs maxFrames strict = -1) /\ (16384 <= mfs /\ mfs <= 16777215 -> maxFrames < 0 ->
    http2_checked_http2_validate_stream_typed buf off n mfs maxFrames strict = -1) /\ (16384 <= mfs /\ mfs <= 16777215
    -> 0 <= maxFrames -> (off < 0 \/ n < 0 \/ off > aU8VecLenTyped buf \/ n > aU8VecLenTyped buf - off) ->
    http2_checked_http2_validate_stream_typed buf off n mfs maxFrames strict = -1) /\ (Ne pos end_ -> rem = 0 ->
    http2_checked_validate_stream_loop_typed buf pos end_ mfs strict expectCont rem hrem = -5) /\ (Ne pos end_ -> 1 <=
    rem -> (pos < 0 \/ pos > end_ \/ end_ > aU8VecLenTyped buf \/ end_ - pos < 9) ->
    http2_checked_validate_stream_loop_typed buf pos end_ mfs strict expectCont rem hrem = -1) /\ (Ne pos end_ -> 1 <=
    rem -> 0 <= pos /\ pos + 9 <= end_ /\ end_ <= aU8VecLenTyped buf -> be24 buf pos > mfs ->
    http2_checked_validate_stream_loop_typed buf pos end_ mfs strict expectCont rem hrem = -2) /\ (Ne pos end_ -> 1 <=
    rem -> 0 <= pos /\ pos + 9 <= end_ /\ end_ <= aU8VecLenTyped buf -> be24 buf pos <= mfs -> be24 buf pos > end_ -
    (pos + 9) -> http2_checked_validate_stream_loop_typed buf pos end_ mfs strict expectCont rem hrem = -1) := by
  refine And.intro (fun _ => ?_) (And.intro (fun _ _ => ?_) (And.intro (fun _ _ _ => ?_) ?_))
  iterate 2 simp (discharger := omega) only [http2_checked_http2_validate_stream_typed, reduceDIte, dT, dF, BN,
      http2_checked_http2_valid_max_frame_size_p_typed,
    Bool.and_eq_false_iff, get_u24be_eq, get_u8_eq, get_u31be_eq, Bool.not_false, Bool.not_true]
  . simp (discharger := omega) only [http2_checked_http2_validate_stream_typed, reduceDIte, dT, dF, BN,
      http2_checked_http2_valid_max_frame_size_p_typed,
    Bool.and_eq_false_iff, get_u24be_eq, get_u8_eq, get_u31be_eq, Bool.not_false, Bool.not_true,
      cs_f (blen := aU8VecLenTyped buf) (pos := off) (n := n) (by omega)]
  refine And.intro ?_ (And.intro ?_ (And.intro ?_ ?_)) <;> intros <;> rw [http2_checked_validate_stream_loop_typed] <;>
    simp (discharger := omega) only [reduceDIte, dT, dF, BN, http2_checked_http2_valid_max_frame_size_p_typed,
    Bool.and_eq_false_iff, get_u24be_eq, get_u8_eq, get_u31be_eq, Bool.not_false, Bool.not_true]
theorem http2_err_frame_and_stream_propagate_payload_err (buf : List Int) (pos end_ mfs expectCont rem : Int)
    (strict : Bool) (hrem : 0 <= rem) (hmfs : 16384 <= mfs /\ mfs <= 16777215)
    (hbd : 0 <= pos /\ pos + 9 <= end_ /\ end_ <= aU8VecLenTyped buf) (hle : be24 buf pos <= mfs)
    (hfit : be24 buf pos <= end_ - (pos + 9)) (herr : http2_checked_http2_validate_frame_payload_typed buf (pos + 9)
    (be24 buf pos) (aU8VecRefTyped buf (pos + 3)) (aU8VecRefTyped buf (pos + 4)) (be31 buf (pos + 5))
    expectCont strict < 0) : http2_checked_http2_validate_frame_typed buf pos end_ mfs expectCont strict =
    http2_checked_http2_validate_frame_payload_typed buf (pos + 9) (be24 buf pos) (aU8VecRefTyped buf (pos + 3))
    (aU8VecRefTyped buf (pos + 4)) (be31 buf (pos + 5)) expectCont strict /\
    (1 <= rem -> http2_checked_validate_stream_loop_typed buf pos end_ mfs strict expectCont rem hrem =
    http2_checked_http2_validate_frame_payload_typed buf (pos + 9) (be24 buf pos) (aU8VecRefTyped buf (pos + 3))
    (aU8VecRefTyped buf (pos + 4)) (be31 buf (pos + 5)) expectCont strict) := by
  refine And.intro ?_ fun _ => ?_ <;> (try rw [http2_checked_validate_stream_loop_typed]) <;>
    simp (discharger := omega) only [http2_checked_http2_validate_frame_typed, reduceDIte, dT, dF, BN,
        http2_checked_http2_valid_max_frame_size_p_typed,
    Bool.and_eq_false_iff, get_u24be_eq, get_u8_eq, get_u31be_eq, Bool.not_false, Bool.not_true]
private theorem validate_settings_loop_le_zero (buf : List Int) (p r : Int) (h : r >= 0)
    : http2_checked_validate_settings_loop_typed buf p r h <= 0 := by
  have key : forall (k : Nat) (p : Int),
      http2_checked_validate_settings_loop_typed buf p (k : Int) (by omega) <= 0 := by
    intro k; induction k with
    | zero =>
      intro p; rw [http2_checked_validate_settings_loop_typed]; simp (discharger := omega) only [dT, reduceDIte]; omega
    | succ k ih =>
      intro p; rw [http2_checked_validate_settings_loop_typed]
      simp (discharger := omega) only [dF, reduceDIte, show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega]; split
      . omega
      . exact ih (p + 6)
  have := key r.toNat p; simp only [Int.toNat_of_nonneg h] at this; exact this
private theorem dle {c : Prop} [Decidable c] {t : c -> Int} {e : Not c -> Int} (ht : forall h, t h <= 0)
    (he : forall h, e h <= 0) : dite c t e <= 0 := by by_cases h : c <;> simp [h, ht, he]
private theorem validate_frame_payload_le_zero (buf : List Int) (pos flen ftype flags sid expectCont : Int) (strict :
    Bool) : http2_checked_http2_validate_frame_payload_typed buf pos flen ftype flags sid expectCont strict <= 0 := by
  simp only [http2_checked_http2_validate_frame_payload_typed, http2_checked_validate_data_typed,
    http2_checked_validate_headers_typed, http2_checked_validate_push_promise_typed,
    http2_checked_http2_validate_settings_payload_typed]
  repeat' (first | (apply dle <;> intro _) | omega | exact validate_settings_loop_le_zero _ _ _ _)
private theorem nc0 (ftype flags sid ec : Int) (h1 : Ne ftype 1) (h5 : Ne ftype 5) (h9 : Ne ftype 9)
    : http2_checked_http2_next_cont_sid_typed ftype flags sid ec = 0 := by
  simp (discharger := omega) only [http2_checked_http2_next_cont_sid_typed, dF, reduceDIte, Bool.or_eq_true,
    decide_eq_true_eq]
private theorem valid_frame_next_cont_eq {buf : List Int} {pos flen ftype flags sid expectCont nextCont : Int}
    {strict : Bool} (h : Http2ValidFrame buf pos flen ftype flags sid expectCont strict nextCont)
    : nextCont = http2_checked_http2_next_cont_sid_typed ftype flags sid expectCont := by
  cases h
  all_goals first | (rw [nc0] <;> omega) | (subst_vars; simp only [http2_checked_http2_next_cont_sid_typed,
    alien_fdiv_pos_eq _ 4 (by omega), alien_fmod_pos_eq _ 2 (by omega), Int.reduceEq, BN, true_or, or_true, dite_true,
    reduceDIte, dite_eq_ite, reduceIte])
theorem http2_validate_frame_payload_iff (buf : List Int) (pos flen ftype flags sid expectCont : Int) (strict : Bool)
    : http2_checked_http2_validate_frame_payload_typed buf pos flen ftype flags sid expectCont strict = 0 <->
    Http2ValidFrame buf pos flen ftype flags sid expectCont strict
    (http2_checked_http2_next_cont_sid_typed ftype flags sid expectCont) := by
  refine Iff.intro (fun h0 => ?_) (fun hv => ?_)
  . by_cases hpre : (0 <= pos /\ pos <= aU8VecLenTyped buf) /\ 0 <= flen /\ (0 <= ftype /\ ftype <= 255) /\
        (0 <= flags /\ flags <= 255) /\ (0 <= sid /\ sid <= 2147483647) /\ (0 <= expectCont /\ expectCont <= 2147483647)
    case neg =>
      unfold http2_checked_http2_validate_frame_payload_typed at h0
      rw [dT (by simpa only [Bool.not_eq_false] using mt (payload_precond_iff ..).1 hpre)] at h0; omega
    have hpos := hpre.1; have hflen := hpre.2.1; have ht := hpre.2.2.1; have hfl := hpre.2.2.2.1
    have hs := hpre.2.2.2.2.1; have hec := hpre.2.2.2.2.2; by_cases hf24 : flen > 16777215
    . have := http2_validate_frame_payload_rejects_oversize_flen buf pos flen ftype flags sid expectCont strict
        hpos hf24 ht hfl hs hec; omega
    by_cases hoob : flen > aU8VecLenTyped buf - pos
    . have := http2_validate_frame_payload_rejects_oob buf pos flen ftype flags sid expectCont strict
        (Or.inr (Or.inr (Or.inr (And.intro (by omega) hoob)))); omega
    have hsp : 0 <= pos /\ 0 <= flen /\ pos + flen <= aU8VecLenTyped buf := by omega
    have hsp24 : 0 <= pos /\ 0 <= flen /\ flen <= 16777215 /\ pos + flen <= aU8VecLenTyped buf := by omega
    by_cases hgt : expectCont > 0
    . have hcl := (http2_continuation_lockout_exact buf pos flen ftype flags sid expectCont strict hsp ht hfl hs
        hec).1 hgt
      have hd := hcl.1.1 h0; rw [hd.2.1, hcl.2 hd.2.1]
      exact Http2ValidFrame.continuation hsp24 hfl (by omega) hd.2.2.symm rfl
    have he0 : expectCont = 0 := by omega
    subst he0
    have hc : ftype = 0 \/ ftype = 1 \/ ftype = 2 \/ ftype = 3 \/ ftype = 4 \/ ftype = 5 \/ ftype = 6 \/ ftype = 7 \/
      ftype = 8 \/ ftype = 9 \/ 10 <= ftype := by omega
    rcases hc with h | h | h | h | h | h | h | h | h | h | h
    all_goals first | subst h | skip
    all_goals (try rw [nc0 _ _ _ _ (by omega) (by omega) (by omega)])
    . have hd := (http2_data_frame_exact buf pos flen flags sid strict hsp hfl hs).1 h0
      exact Http2ValidFrame.data hsp24 hfl (by omega) rfl rfl hd.2.2
    . have hh := http2_headers_frame_exact buf pos flen flags sid strict hsp hfl hs; have hd := hh.1.1 h0; rw [hh.2]
      exact Http2ValidFrame.headers hsp24 hfl (by omega) rfl rfl hd.2.2.1 hd.2.2.2.1 hd.2.2.2.2
    . have hd := (http2_priority_frame_exact buf pos flen flags sid strict hsp hfl hs).1 h0
      exact Http2ValidFrame.priority (by omega) hfl (by omega) rfl rfl hd.2.2
    . have hd := (http2_rst_stream_frame_exact buf pos flen flags sid strict hsp hfl hs).1 h0
      exact Http2ValidFrame.rst_stream (by omega) hfl (by omega) rfl rfl
    . have hd := (http2_settings_frame_exact buf pos flen flags sid strict hsp hfl hs).1 h0
      exact hd.2.2.elim (fun ha => Http2ValidFrame.settings_ack (by omega) (by omega) hd.2.1 rfl rfl)
        fun hp => Http2ValidFrame.settings_vals hsp24 (by omega) hd.2.1 rfl rfl hp.2
    . have hh := http2_push_promise_frame_exact buf pos flen flags sid strict hsp hfl hs
      have hd := hh.1.1 h0; rw [hh.2]
      exact Http2ValidFrame.push_promise hsp24 hfl (by omega) rfl rfl hd.2.2.2.1 hd.2.2.2.2.1 hd.2.2.2.2.2
    . have hd := (http2_ping_frame_exact buf pos flen flags sid strict hsp hfl hs).1 h0
      exact Http2ValidFrame.ping (by omega) hfl hd.1 rfl rfl
    . have hd := (http2_goaway_frame_exact buf pos flen flags sid strict hsp hfl hs).1 h0
      exact Http2ValidFrame.goaway (by omega) hfl hd.1 rfl rfl
    . have hd := (http2_window_update_frame_exact buf pos flen flags sid strict hsp hfl hs).1 h0
      exact Http2ValidFrame.window_update (by omega) hfl hs rfl rfl hd.2
    . have := (http2_continuation_lockout_exact buf pos flen 9 flags sid 0 strict hsp (by omega) hfl hs
        (by omega)).2 rfl rfl (by omega); omega
    . have hd := (http2_unknown_frame_policy_exact buf pos flen ftype flags sid strict hsp (by omega) hfl hs).1 h0
      exact Http2ValidFrame.unknown_ext hsp24 hfl hs rfl (by omega) hd.2
  . generalize http2_checked_http2_next_cont_sid_typed ftype flags sid expectCont = nc at hv; cases hv with
    | data hspan hfl hs hec ht hpad =>
      subst hec ht; exact (http2_data_frame_exact buf pos flen flags sid strict (by omega) hfl (by omega)).2
        (And.intro hspan.2.2.1 (And.intro hs.1 hpad))
    | headers hspan hfl hs hec ht hlead hpad hprio =>
      subst hec ht; exact (http2_headers_frame_exact buf pos flen flags sid strict (by omega) hfl (by omega)).1.2
        (And.intro hspan.2.2.1 (And.intro hs.1 (And.intro hlead (And.intro hpad hprio))))
    | priority hspan hfl hs hec ht hdep =>
      subst hec ht; exact (http2_priority_frame_exact buf pos flen flags sid strict (by omega) hfl (by omega)).2
        (And.intro hs.1 (And.intro hspan.2.1 hdep))
    | rst_stream hspan hfl hs hec ht =>
      subst hec ht; exact (http2_rst_stream_frame_exact buf pos flen flags sid strict (by omega) hfl (by omega)).2
        (by omega)
    | settings_ack hspan hfl hs hec ht =>
      subst hec ht; exact (http2_settings_frame_exact buf pos flen flags sid strict (by omega) (by omega)
        (by omega)).2 (And.intro (by omega) (And.intro hs (Or.inl (by omega))))
    | settings_vals hspan hfl hs hec ht hp =>
      subst hec ht; exact (http2_settings_frame_exact buf pos flen flags sid strict (by omega) (by omega)
        (by omega)).2 (And.intro (by omega) (And.intro hs (Or.inr (And.intro hfl.2.2 hp))))
    | push_promise hspan hfl hs hec ht hlead hpad hprom =>
      subst hec ht; exact (http2_push_promise_frame_exact buf pos flen flags sid strict (by omega) hfl
        (by omega)).1.2 (And.intro hspan.2.2.1 (And.intro hs.1 (And.intro hs.2.2 (And.intro hlead
        (And.intro hpad hprom)))))
    | ping hspan hfl hs hec ht =>
      subst hec ht; exact (http2_ping_frame_exact buf pos flen flags sid strict (by omega) hfl (by omega)).2
        (And.intro hs hspan.2.1)
    | goaway hspan hfl hs hec ht =>
      subst hec ht; exact (http2_goaway_frame_exact buf pos flen flags sid strict (by omega) hfl (by omega)).2
        (by omega)
    | window_update hspan hfl hs hec ht hinc =>
      subst hec ht; exact (http2_window_update_frame_exact buf pos flen flags sid strict (by omega) hfl hs).2
        (And.intro hspan.2.1 hinc)
    | continuation hspan hfl hs hec ht =>
      subst hec ht; exact ((http2_continuation_lockout_exact buf pos flen 9 flags expectCont expectCont strict
        (by omega) (by omega) hfl (by omega) (by omega)).1 (by omega)).1.2 (And.intro hspan.2.2.1 (And.intro rfl rfl))
    | unknown_ext hspan hfl hs hec ht hperm =>
      subst hec; exact (http2_unknown_frame_policy_exact buf pos flen ftype flags sid strict (by omega) ht hfl hs).2
        (And.intro hspan.2.2.1 hperm)
private theorem step_iff (buf : List Int) (pos end_ mfs ec : Int) (strict : Bool) (Q : Int -> Int -> Prop)
    : (exists flen ftype flags sid nc, Q (pos + 9 + flen) nc /\ Http2ValidHeader buf pos end_ mfs flen ftype flags sid
    /\ Http2ValidFrame buf (pos + 9) flen ftype flags sid ec strict nc) <->
    ((16384 <= mfs /\ mfs <= 16777215 /\ 0 <= pos /\ pos + 9 <= end_ /\ end_ <= aU8VecLenTyped buf /\
    be24 buf pos <= mfs /\ be24 buf pos <= end_ - (pos + 9)) /\ http2_checked_http2_validate_frame_payload_typed buf
    (pos + 9) (be24 buf pos) (aU8VecRefTyped buf (pos + 3)) (aU8VecRefTyped buf (pos + 4)) (be31 buf (pos + 5))
    ec strict = 0 /\ Q (pos + 9 + be24 buf pos) (http2_checked_http2_next_cont_sid_typed (aU8VecRefTyped buf (pos + 3))
    (aU8VecRefTyped buf (pos + 4)) (be31 buf (pos + 5)) ec)) := by
  refine Iff.intro (fun h => ?_) (fun h => ?_)
  . match h with
    | Exists.intro flen (Exists.intro ftype (Exists.intro flags (Exists.intro sid (Exists.intro nc
        (And.intro hq (And.intro hh hf)))))) =>
      have e1 := hh.2.2.2.2.2.1; have e2 := hh.2.2.2.2.2.2.2.2.1; have e3 := hh.2.2.2.2.2.2.2.2.2.1
      have e4 := hh.2.2.2.2.2.2.2.2.2.2; subst e1 e2 e3 e4; have e5 := valid_frame_next_cont_eq hf; subst e5
      exact And.intro (by unfold Http2ValidHeader at hh; omega) (And.intro ((http2_validate_frame_payload_iff ..).2
          hf) hq)
  . exact Exists.intro _ (Exists.intro _ (Exists.intro _ (Exists.intro _ (Exists.intro _ (And.intro h.2.2
      (And.intro (by unfold Http2ValidHeader; omega) ((http2_validate_frame_payload_iff ..).1 h.2.1)))))))
theorem http2_validate_frame_sound_and_complete (buf : List Int) (pos end_ mfs expectCont : Int) (strict : Bool)
    (r : Int) : (http2_checked_http2_validate_frame_typed buf pos end_ mfs expectCont strict = r /\ r >= 0) <->
    exists flen ftype flags sid nextCont, r = pos + 9 + flen /\ Http2ValidHeader buf pos end_ mfs flen ftype flags sid
    /\ Http2ValidFrame buf (pos + 9) flen ftype flags sid expectCont strict nextCont := by
  refine Iff.trans ?_ (step_iff buf pos end_ mfs expectCont strict (fun a _ => r = a)).symm; have := be24_bounds buf pos
  have := validate_frame_payload_le_zero buf (pos + 9) (be24 buf pos) (aU8VecRefTyped buf (pos + 3))
    (aU8VecRefTyped buf (pos + 4)) (be31 buf (pos + 5)) expectCont strict
  delta http2_checked_http2_validate_frame_typed; dsimp only
  by_cases h1 : 16384 <= mfs /\ mfs <= 16777215
  case neg =>
    have hv := Bool.eq_false_iff.2 fun h => h1 ((http2_valid_max_frame_size_exact mfs).1 h)
    rw [dT (show (!http2_checked_http2_valid_max_frame_size_p_typed mfs) = true by rw [Bool.not_eq_true']; exact hv)]
    exact Iff.intro (fun h => by omega) fun h => by omega
  rw [dF (show Not ((!http2_checked_http2_valid_max_frame_size_p_typed mfs) = true)
      by rw [(http2_valid_max_frame_size_exact mfs).2 h1]; decide)]
  by_cases h2 : pos < 0 \/ end_ < 0 \/ pos > end_ \/ end_ > aU8VecLenTyped buf
  . rw [dT (show (((decide (pos < 0) || decide (end_ < 0)) || decide (pos > end_)) || decide (end_ > aU8VecLenTyped
      buf)) = true by simp only [BN]; omega)]; exact Iff.intro (fun h => by omega) fun h => by omega
  rw [dF (show Not ((((decide (pos < 0) || decide (end_ < 0)) || decide (pos > end_)) || decide (end_ > aU8VecLenTyped
      buf)) = true) by simp only [BN]; omega)]; by_cases h3 : end_ - pos < 9
  . rw [dT h3]; exact Iff.intro (fun h => by omega) fun h => by omega
  rw [dF h3, get_u24be_eq buf pos (by omega) (by omega), get_u8_eq buf (pos + 3) (by omega) (by omega),
    get_u8_eq buf (pos + 4) (by omega) (by omega), get_u31be_eq buf (pos + 5) (by omega) (by omega)]
  split <;> (try split) <;> (try split) <;> exact Iff.intro (fun h => by omega) fun h => by omega
private theorem stream_cases (buf : List Int) (end_ mfs : Int) (strict : Bool) (pos ec rem : Int) :
    Http2ValidFrameStream buf end_ mfs strict pos ec rem <-> (pos = end_ /\ ec = 0 /\ 0 <= rem /\ 0 <= end_ /\ end_ <=
    aU8VecLenTyped buf) \/ (1 <= rem /\ exists flen ftype flags sid nc, Http2ValidFrameStream buf end_ mfs strict (pos +
    9 + flen) nc (rem - 1) /\ Http2ValidHeader buf pos end_ mfs flen ftype flags sid /\ Http2ValidFrame buf (pos + 9)
    flen ftype flags sid ec strict nc) := by
  refine Iff.intro (fun h => ?_) (fun h => ?_)
  . cases h with
    | eof rem hrem hend => exact Or.inl (And.intro rfl (And.intro rfl (And.intro hrem hend)))
    | step pos ec rem flen ftype flags sid nc hrem hhdr hfr htail =>
      exact Or.inr (And.intro hrem (Exists.intro flen (Exists.intro ftype (Exists.intro flags (Exists.intro sid
        (Exists.intro nc (And.intro htail (And.intro hhdr hfr))))))))
  . match h with
    | Or.inl (And.intro e1 (And.intro e2 (And.intro hr hend))) =>
      subst e1 e2; exact Http2ValidFrameStream.eof rem hr hend
    | Or.inr (And.intro hr (Exists.intro flen (Exists.intro ftype (Exists.intro flags (Exists.intro sid (Exists.intro nc
        (And.intro ht (And.intro hh hf)))))))) =>
      exact Http2ValidFrameStream.step pos ec rem flen ftype flags sid nc hr hh hf ht
private theorem validate_stream_loop_iff (k : Nat) (buf : List Int) (pos end_ mfs : Int) (strict : Bool)
    (expectCont : Int) (hmfs : 16384 <= mfs /\ mfs <= 16777215) (hbd : 0 <= pos /\ pos <= end_ /\
    end_ <= aU8VecLenTyped buf) : http2_checked_validate_stream_loop_typed buf pos end_ mfs strict expectCont (k : Int)
    (by omega) = end_ <-> Http2ValidFrameStream buf end_ mfs strict pos expectCont (k : Int) := by
  induction k generalizing pos expectCont with
  | zero =>
    rw [http2_checked_validate_stream_loop_typed, stream_cases]
    by_cases heq : pos = end_ <;> simp (discharger := omega) only [heq, dT, dF, reduceDIte, Int.reduceLE,
      Int.natCast_zero, false_and, or_false, true_and, iff_false, eq_self_iff_true, true_iff] <;> (try split) <;> omega
  | succ k ih =>
    rw [http2_checked_validate_stream_loop_typed, stream_cases, step_iff buf pos end_ mfs expectCont strict (fun a b =>
      Http2ValidFrameStream buf end_ mfs strict a b ((k + 1 : Nat) - 1))]
    have := validate_frame_payload_le_zero buf (pos + 9) (be24 buf pos) (aU8VecRefTyped buf (pos + 3))
      (aU8VecRefTyped buf (pos + 4)) (be31 buf (pos + 5)) expectCont strict
    have := be24_bounds buf pos
    simp only [show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega]
    by_cases h0 : pos = end_
    . rw [dT h0]; split <;> exact Iff.intro (fun h => Or.inl (by omega)) fun h => h.elim (fun h => by omega) fun h =>
        by omega
    by_cases hb : pos < 0 \/ pos > end_ \/ end_ > aU8VecLenTyped buf \/ end_ - pos < 9
    . rw [dF h0, dF (by omega), dT (show (decide (pos < 0) || decide (pos > end_) || decide (end_ > aU8VecLenTyped buf)
        || decide (end_ - pos < 9)) = true by simp only [BN]; omega)]
      exact Iff.intro (fun h => by omega) fun h => h.elim (fun h => by omega) fun h => by omega
    rw [dF h0, dF (by omega), dF (show Not ((decide (pos < 0) || decide (pos > end_) || decide (end_ > aU8VecLenTyped
        buf) || decide (end_ - pos < 9)) = true) by simp only [BN]; omega), get_u24be_eq buf pos (by omega) (by omega),
      get_u8_eq buf (pos + 3) (by omega) (by omega), get_u8_eq buf (pos + 4) (by omega) (by omega),
      get_u31be_eq buf (pos + 5) (by omega) (by omega)]
    repeat' split
    all_goals first | omega | rw [ih _ _ (by omega)]
    exact Iff.intro (fun h => Or.inr (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) h))))
      fun h => h.elim (fun h' => absurd h'.1 (by omega)) fun h' => h'.2.2.2
theorem http2_validate_stream_iff (buf : List Int) (off n mfs maxFrames : Int) (strict : Bool)
    (hnn : 0 <= off /\ 0 <= n) : http2_checked_http2_validate_stream_typed buf off n mfs maxFrames strict = off + n <->
    16384 <= mfs /\ mfs <= 16777215 /\ 0 <= maxFrames /\ off + n <= aU8VecLenTyped buf /\
    Http2ValidFrameStream buf (off + n) mfs strict off 0 maxFrames := by
  by_cases hok : 16384 <= mfs /\ mfs <= 16777215 /\ 0 <= maxFrames /\ off + n <= aU8VecLenTyped buf
  . have hl := validate_stream_loop_iff maxFrames.toNat buf off (off + n) mfs strict 0 (And.intro hok.1 hok.2.1)
      (by omega)
    simp only [Int.toNat_of_nonneg hok.2.2.1] at hl
    simp (discharger := omega) only [http2_checked_http2_validate_stream_typed, reduceDIte, dT, dF, BN,
        http2_checked_http2_valid_max_frame_size_p_typed,
    Bool.and_eq_false_iff, get_u24be_eq, get_u8_eq, get_u31be_eq, Bool.not_false, Bool.not_true,
        (check_span_iff _ _ _).2, alien_u8Len_nonneg, hl]
    exact Iff.intro (fun h => And.intro hok.1 (And.intro hok.2.1 (And.intro hok.2.2.1 (And.intro hok.2.2.2 h))))
      fun h => h.2.2.2.2
  . have hn : http2_checked_http2_validate_stream_typed buf off n mfs maxFrames strict < 0 := by
      simp only [http2_checked_http2_validate_stream_typed]; simp (discharger := omega) only [reduceDIte, dT, dF, BN,
          http2_checked_http2_valid_max_frame_size_p_typed,
    Bool.and_eq_false_iff, get_u24be_eq, get_u8_eq, get_u31be_eq, Bool.not_false, Bool.not_true]
      repeat' split
      all_goals first | omega | (rename_i h; simp only [Bool.not_eq_false, Bool.not_eq_true', Bool.not_eq_true,
        Bool.not_eq_false', Classical.not_not] at h; have := (check_span_iff _ _ _).1 h; omega)
    omega
theorem http2_stream_rejects_dangling_cont_at_eof (buf : List Int) (pos mfs expectCont rem : Int) (strict : Bool)
    (hrem : 0 <= rem) (hec : Ne expectCont 0) : http2_checked_validate_stream_loop_typed buf pos pos mfs strict
    expectCont rem hrem = -3 := by
  rw [http2_checked_validate_stream_loop_typed]; simp only [hec, dT, dF, reduceDIte]
/-! ## Section 5: Fail-Closed `http2-valid?` & Canonical Checked Encoder Roundtrips -/
theorem http2_valid_iff (buf : List Int) (off n mfs maxFrames : Int) (strict : Bool) : http2_checked_http2_valid_p_typed
    buf off n mfs maxFrames strict = true <-> 0 <= off /\ 0 <= n /\ off + n <= aU8VecLenTyped buf /\ 16384 <= mfs /\ mfs
    <= 16777215 /\ 0 <= maxFrames /\ Http2ValidFrameStream buf (off + n) mfs strict off 0 maxFrames := by
  by_cases hbd : 0 <= off /\ 0 <= n /\ off + n <= aU8VecLenTyped buf
  . simp (discharger := omega) only [http2_checked_http2_valid_p_typed, dT, reduceDIte, Bool.and_eq_true,
      decide_eq_true_eq, http2_validate_stream_iff buf off n mfs maxFrames strict (And.intro hbd.1 hbd.2.1)]
    exact Iff.intro (fun h => And.intro hbd.1 (And.intro hbd.2.1 (And.intro hbd.2.2 (And.intro h.1 (And.intro h.2.1
      (And.intro h.2.2.1 h.2.2.2.2)))))) fun h => And.intro h.2.2.2.1 (And.intro h.2.2.2.2.1 (And.intro h.2.2.2.2.2.1
      (And.intro hbd.2.2 h.2.2.2.2.2.2)))
  . simp (discharger := omega) only [http2_checked_http2_valid_p_typed, dF, reduceDIte, Bool.and_eq_true,
      decide_eq_true_eq, Bool.false_eq_true, false_iff]; omega
theorem http2_valid_rejects_negative_bounds (buf : List Int) (off n mfs maxFrames : Int) (strict : Bool)
    (hbad : off < 0 \/ n < 0 \/ off + n > aU8VecLenTyped buf) : http2_checked_http2_valid_p_typed buf off n mfs
    maxFrames strict = false := by
  simp (discharger := omega) only [http2_checked_http2_valid_p_typed, dF, reduceDIte, Bool.and_eq_true,
    decide_eq_true_eq]
theorem http2_write_frame_hdr_roundtrip (out : List Int) (wp flen ftype flags sid : Int)
    (hfl : 0 <= flen /\ flen <= 16777215) (ht : 0 <= ftype /\ ftype <= 255) (hfg : 0 <= flags /\ flags <= 255)
    (hs : 0 <= sid /\ sid <= 2147483647) (hwp : 0 <= wp /\ wp + 9 <= aU8VecLenTyped out)
    : let w := http2_checked_http2_write_frame_hdr_typed out wp flen ftype flags sid; aU8VecLenTyped w = aU8VecLenTyped
    out /\ (forall j, 0 <= j -> (j < wp \/ wp + 9 <= j) -> aU8VecRefTyped w j = aU8VecRefTyped out j) /\
    be24 w wp = flen /\ aU8VecRefTyped w (wp + 3) = ftype /\ aU8VecRefTyped w (wp + 4) = flags /\
    aU8VecRefTyped w (wp + 5) < 128 /\ be31 w (wp + 5) = sid := by
  have hw : http2_checked_http2_write_frame_hdr_typed out wp flen ftype flags sid = http2_checked_put_u32be_typed
      (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped out wp (flen / 65536)) (wp + 1)
      ((flen / 256) % 256)) (wp + 2) (flen % 256)) (wp + 3) ftype) (wp + 4) flags) (wp + 5) sid := by
    simp (discharger := ((try simp only [alien_u8Len_set]); omega)) only [http2_checked_http2_write_frame_hdr_typed,
        dF, reduceDIte,
      (check_span_iff _ _ _).2, Bool.not_true, Bool.false_eq_true, alien_fdiv_pos_eq, alien_fmod_pos_eq, put_u8_eq]
  generalize ho4 : aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped out wp
    (flen / 65536)) (wp + 1) ((flen / 256) % 256)) (wp + 2) (flen % 256)) (wp + 3) ftype) (wp + 4) flags = o4 at hw
  have hl4 : aU8VecLenTyped o4 = aU8VecLenTyped out := by rw [<- ho4]; simp only [alien_u8Len_set]
  have hp := put_u32be_props o4 (wp + 5) sid hs.1 (by omega) (by omega) (by omega); dsimp only; rw [hw]
  refine And.intro (by rw [hp.1, hl4]) (And.intro (fun j hj ho => ?_) ?_)
  . rw [hp.2.1 j hj (by omega), <- ho4]; simp (discharger := ((try simp only [alien_u8Len_set]); omega)) only [rs, iF]
  have hk := fun j (h0 : 0 <= j) (h1 : j < wp + 5) => hp.2.1 j h0 (Or.inl h1)
  have h5 := hp.2.2.1; have h32 := hp.2.2.2; unfold be32 at h32
  simp (discharger := omega) only [be24, be31, hk]; subst ho4
  simp (discharger := ((try simp only [alien_u8Len_set]); omega)) only [rs, iT, iF, reduceIte, true_and]; omega
private theorem hdr_keep (w o : List Int) (hk : forall j, 0 <= j -> j < 9 -> aU8VecRefTyped w j = aU8VecRefTyped o j)
    : be24 w 0 = be24 o 0 /\ aU8VecRefTyped w 3 = aU8VecRefTyped o 3 /\ aU8VecRefTyped w 4 = aU8VecRefTyped o 4 /\
    aU8VecRefTyped w 5 = aU8VecRefTyped o 5 /\ be31 w 5 = be31 o 5 := by
  simp (discharger := omega) only [be24, be31, hk, and_self]
private theorem one_frame_valid (w : List Int) (flen ftype flags sid mfs maxFrames : Int) (strict : Bool)
    (hmfs : 16384 <= mfs /\ mfs <= 16777215) (hmf : 1 <= maxFrames) (hlen : aU8VecLenTyped w = 9 + flen)
    (h24 : be24 w 0 = flen) (h3 : aU8VecRefTyped w 3 = ftype) (h4 : aU8VecRefTyped w 4 = flags) (h31 : be31 w 5 = sid)
    (hf : 0 <= flen /\ flen <= mfs) (hfr : Http2ValidFrame w 9 flen ftype flags sid 0 strict 0)
    : http2_checked_http2_valid_p_typed w 0 (9 + flen) mfs maxFrames strict = true := by
  refine (http2_valid_iff w 0 (9 + flen) mfs maxFrames strict).2 (And.intro (by omega) (And.intro (by omega)
    (And.intro (by omega) (And.intro hmfs.1 (And.intro hmfs.2 (And.intro (by omega) ?_))))))
  refine Http2ValidFrameStream.step 0 0 maxFrames flen ftype flags sid 0 hmf
    (by unfold Http2ValidHeader; simp only [Int.zero_add]; omega) hfr ?_
  rw [show (0 : Int) + 9 + flen = 0 + (9 + flen) by omega]; exact Http2ValidFrameStream.eof _ (by omega) (by omega)
theorem http2_encode_frame_hdr_checked_sound (flen ftype flags sid : Int)
    : match http2_checked_http2_encode_frame_hdr_checked_typed flen ftype flags sid with
    | ResultResult.result_err e => e = -1 /\ Not (0 <= flen /\ flen <= 16777215 /\ 0 <= ftype /\ ftype <= 255 /\
      0 <= flags /\ flags <= 255 /\ 0 <= sid /\ sid <= 2147483647)
    | ResultResult.result_ok buf => 0 <= flen /\ flen <= 16777215 /\ 0 <= ftype /\ ftype <= 255 /\ 0 <= flags /\ flags
      <= 255 /\ 0 <= sid /\ sid <= 2147483647 /\ aU8VecLenTyped buf = 9 /\ be24 buf 0 = flen /\ aU8VecRefTyped buf 3 =
      ftype /\ aU8VecRefTyped buf 4 = flags /\ aU8VecRefTyped buf 5 < 128 /\ be31 buf 5 = sid := by
  by_cases hok : 0 <= flen /\ flen <= 16777215 /\ 0 <= ftype /\ ftype <= 255 /\
      0 <= flags /\ flags <= 255 /\ 0 <= sid /\ sid <= 2147483647
  . simp (discharger := omega) only [http2_checked_http2_encode_frame_hdr_checked_typed, dF, reduceDIte,
      Bool.or_eq_true, decide_eq_true_eq]
    have hrt := http2_write_frame_hdr_roundtrip (aU8VecMakeTyped 9 0) 0 flen ftype flags sid (by omega) (by omega)
      (by omega) (by omega) (by rw [alien_u8Len_make 9 0 (by omega)]; omega)
    simp only [Int.zero_add, alien_u8Len_make 9 0 (by omega)] at hrt
    exact And.intro hok.1 (And.intro hok.2.1 (And.intro hok.2.2.1 (And.intro hok.2.2.2.1 (And.intro hok.2.2.2.2.1
      (And.intro hok.2.2.2.2.2.1 (And.intro hok.2.2.2.2.2.2.1 (And.intro hok.2.2.2.2.2.2.2 (And.intro hrt.1
      hrt.2.2))))))))
  . simp (discharger := omega) only [http2_checked_http2_encode_frame_hdr_checked_typed, dT, reduceDIte,
      Bool.or_eq_true, decide_eq_true_eq]
    exact And.intro trivial hok
theorem http2_encode_settings_ack_valid (mfs maxFrames : Int) (strict : Bool) (hmfs : 16384 <= mfs /\ mfs <= 16777215)
    (hmf : 1 <= maxFrames) : let buf := http2_checked_http2_encode_settings_ack_typed; buf = [0, 0, 0, 4, 1, 0, 0, 0, 0]
    /\ aU8VecLenTyped buf = 9 /\ be24 buf 0 = 0 /\ aU8VecRefTyped buf 3 = 4 /\ aU8VecRefTyped buf 4 = 1 /\
    aU8VecRefTyped buf 5 < 128 /\ be31 buf 5 = 0 /\ http2_checked_http2_valid_p_typed buf 0 9 mfs maxFrames strict =
    true := by
  have hb : http2_checked_http2_encode_settings_ack_typed = [0, 0, 0, 4, 1, 0, 0, 0, 0] := by decide
  dsimp only; rw [hb]
  exact And.intro rfl (And.intro (by decide) (And.intro (by decide) (And.intro (by decide) (And.intro (by decide)
    (And.intro (by decide) (And.intro (by decide) (one_frame_valid _ 0 4 1 0 mfs maxFrames strict hmfs hmf
    (by decide) (by decide) (by decide) (by decide) (by decide) (by omega)
    (Http2ValidFrame.settings_ack (by decide) (by decide) rfl rfl rfl))))))))
theorem http2_encode_window_update_checked_roundtrip (sid inc mfs maxFrames : Int) (strict : Bool)
    (hmfs : 16384 <= mfs /\ mfs <= 16777215) (hmf : 1 <= maxFrames)
    : match http2_checked_http2_encode_window_update_checked_typed sid inc with
    | ResultResult.result_err e => e = -1 /\ Not (0 <= sid /\ sid <= 2147483647 /\ 1 <= inc /\ inc <= 2147483647)
    | ResultResult.result_ok buf => 0 <= sid /\ sid <= 2147483647 /\ 1 <= inc /\ inc <= 2147483647 /\
      aU8VecLenTyped buf = 13 /\ be24 buf 0 = 4 /\ aU8VecRefTyped buf 3 = 8 /\ aU8VecRefTyped buf 4 = 0 /\
      aU8VecRefTyped buf 5 < 128 /\ be31 buf 5 = sid /\ aU8VecRefTyped buf 9 < 128 /\ be31 buf 9 = inc /\
      http2_checked_http2_valid_p_typed buf 0 13 mfs maxFrames strict = true := by
  by_cases hok : 0 <= sid /\ sid <= 2147483647 /\ 1 <= inc /\ inc <= 2147483647
  case neg =>
    simp (discharger := omega) only [http2_checked_http2_encode_window_update_checked_typed, dT, reduceDIte,
      Bool.or_eq_true, decide_eq_true_eq]; exact And.intro trivial hok
  simp (discharger := omega) only [http2_checked_http2_encode_window_update_checked_typed, dF, reduceDIte,
    Bool.or_eq_true, decide_eq_true_eq]
  have hrt := http2_write_frame_hdr_roundtrip (aU8VecMakeTyped 13 0) 0 4 8 0 sid (by omega) (by omega) (by omega)
    (by omega) (by rw [alien_u8Len_make 13 0 (by omega)]; omega)
  simp only [Int.zero_add, alien_u8Len_make 13 0 (by omega)] at hrt
  generalize http2_checked_http2_write_frame_hdr_typed (aU8VecMakeTyped 13 0) 0 4 8 0 sid = o0 at hrt |-
  have hp := put_u32be_props o0 9 inc (by omega) (by omega) (by omega) (by omega)
  have hk := hdr_keep _ _ fun j h0 h1 => hp.2.1 j h0 (Or.inl h1)
  have hi : be31 (http2_checked_put_u32be_typed o0 9 inc) 9 = inc := by
    have := hp.2.2.2; unfold be32 at this; unfold be31; omega
  exact And.intro hok.1 (And.intro hok.2.1 (And.intro hok.2.2.1 (And.intro hok.2.2.2 (And.intro (by omega) (And.intro
    (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro
    (by omega) (And.intro hi (one_frame_valid (http2_checked_put_u32be_typed o0 9 inc) 4 8 0 sid mfs maxFrames strict
    hmfs hmf (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (Http2ValidFrame.window_update (by omega)
    (by omega) (by omega) rfl rfl (by omega))))))))))))))
theorem http2_encode_rst_stream_checked_roundtrip (sid errCode mfs maxFrames : Int) (strict : Bool)
    (hmfs : 16384 <= mfs /\ mfs <= 16777215) (hmf : 1 <= maxFrames)
    : match http2_checked_http2_encode_rst_stream_checked_typed sid errCode with
    | ResultResult.result_err e => e = -1 /\ Not (1 <= sid /\ sid <= 2147483647 /\ 0 <= errCode /\
      errCode <= 4294967295)
    | ResultResult.result_ok buf => 1 <= sid /\ sid <= 2147483647 /\ 0 <= errCode /\ errCode <= 4294967295 /\
      aU8VecLenTyped buf = 13 /\ be24 buf 0 = 4 /\ aU8VecRefTyped buf 3 = 3 /\ aU8VecRefTyped buf 4 = 0 /\
      aU8VecRefTyped buf 5 < 128 /\ be31 buf 5 = sid /\ be32 buf 9 = errCode /\
      http2_checked_http2_valid_p_typed buf 0 13 mfs maxFrames strict = true := by
  by_cases hok : 1 <= sid /\ sid <= 2147483647 /\ 0 <= errCode /\ errCode <= 4294967295
  case neg =>
    simp (discharger := omega) only [http2_checked_http2_encode_rst_stream_checked_typed, dT, reduceDIte,
      Bool.or_eq_true, decide_eq_true_eq]; exact And.intro trivial hok
  simp (discharger := omega) only [http2_checked_http2_encode_rst_stream_checked_typed, dF, reduceDIte,
    Bool.or_eq_true, decide_eq_true_eq]
  have hrt := http2_write_frame_hdr_roundtrip (aU8VecMakeTyped 13 0) 0 4 3 0 sid (by omega) (by omega) (by omega)
    (by omega) (by rw [alien_u8Len_make 13 0 (by omega)]; omega)
  simp only [Int.zero_add, alien_u8Len_make 13 0 (by omega)] at hrt
  generalize http2_checked_http2_write_frame_hdr_typed (aU8VecMakeTyped 13 0) 0 4 3 0 sid = o0 at hrt |-
  have hp := put_u32be_props o0 9 errCode (by omega) (by omega) (by omega) (by omega)
  have hk := hdr_keep _ _ fun j h0 h1 => hp.2.1 j h0 (Or.inl h1)
  exact And.intro hok.1 (And.intro hok.2.1 (And.intro hok.2.2.1 (And.intro hok.2.2.2 (And.intro (by omega)
    (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
    (And.intro hp.2.2.2 (one_frame_valid (http2_checked_put_u32be_typed o0 9 errCode) 4 3 0 sid mfs maxFrames strict
        hmfs hmf (by omega) (by omega) (by omega)
    (by omega) (by omega) (by omega) (Http2ValidFrame.rst_stream (by omega) (by omega) (by omega) rfl rfl))))))))))))
private theorem copy_ping_loop_props (k : Nat) (hk : k <= 8) (out src : List Int) (ho : aU8VecLenTyped out = 17)
    (hs : aU8VecLenTyped src = 8) : let w := http2_checked_copy_ping_loop_typed out 9 src (8 - (k : Int)) (by omega);
    aU8VecLenTyped w = 17 /\ (forall j, 0 <= j -> j < 9 + (8 - (k : Int)) -> aU8VecRefTyped w j = aU8VecRefTyped out j)
    /\ (forall j : Fin 8, 8 - k <= j.val -> aU8VecRefTyped w (9 + (j.val : Int)) = aU8VecRefTyped src (j.val : Int)) :=
    by
  induction k generalizing out with
  | zero =>
    dsimp only; rw [http2_checked_copy_ping_loop_typed]; simp (discharger := omega) only [dT, reduceDIte]
    exact And.intro ho (And.intro (fun _ _ _ => trivial) fun j hj => by omega)
  | succ k ih =>
    dsimp only; rw [http2_checked_copy_ping_loop_typed]; have hbd := alien_u8Ref_bounds src (8 - ((k + 1 : Nat) : Int))
    simp (discharger := omega) only [dF, reduceDIte, show 8 - ((k + 1 : Nat) : Int) + 1 = 8 - (k : Int) by omega,
      get_u8_eq, put_u8_eq]
    have hrec := ih (by omega) (aU8VecSetTyped out (9 + (8 - ((k + 1 : Nat) : Int)))
        (aU8VecRefTyped src (8 - ((k + 1 : Nat) : Int)))) (by rw [alien_u8Len_set, ho])
    refine And.intro hrec.1 (And.intro (fun j hj0 hj1 => ?_) fun j hj => ?_)
    . rw [hrec.2.1 j hj0 (by omega), alien_u8Ref_set_ne _ _ _ _ (by omega) hj0 (by omega)]
    . by_cases hje : j.val = 8 - (k + 1)
      . rw [show (j.val : Int) = 8 - ((k + 1 : Nat) : Int) by omega, hrec.2.1 _ (by omega) (by omega),
          alien_u8Ref_set_same out _ _ (by omega) (by omega) hbd.1 hbd.2]
      . exact hrec.2.2 j (by omega)
theorem http2_encode_ping_checked_roundtrip (opaque_ : List Int) (ack : Bool) (mfs maxFrames : Int) (strict : Bool)
    (hmfs : 16384 <= mfs /\ mfs <= 16777215) (hmf : 1 <= maxFrames)
    : match http2_checked_http2_encode_ping_checked_typed opaque_ ack with
    | ResultResult.result_err e => e = -1 /\ Ne (aU8VecLenTyped opaque_) 8
    | ResultResult.result_ok buf => aU8VecLenTyped opaque_ = 8 /\ aU8VecLenTyped buf = 17 /\ be24 buf 0 = 8 /\
      aU8VecRefTyped buf 3 = 6 /\ aU8VecRefTyped buf 4 = (if ack then 1 else 0) /\ aU8VecRefTyped buf 5 < 128 /\ be31
      buf 5 = 0 /\ (forall j : Fin 8, aU8VecRefTyped buf (9 + (j.val : Int)) = aU8VecRefTyped opaque_ (j.val : Int)) /\
      http2_checked_http2_valid_p_typed buf 0 17 mfs maxFrames strict = true := by
  by_cases h8 : aU8VecLenTyped opaque_ = 8
  case neg =>
    simp only [http2_checked_http2_encode_ping_checked_typed, h8, decide_false, Bool.not_false, dT, reduceDIte]
    exact And.intro trivial h8
  simp only [http2_checked_http2_encode_ping_checked_typed, h8, decide_true, Bool.not_true, Bool.false_eq_true, dF,
    reduceDIte, dite_eq_ite]
  have hfl : 0 <= (if ack then (1 : Int) else 0) /\ (if ack then (1 : Int) else 0) <= 255 := by cases ack <;> decide
  have hrt := http2_write_frame_hdr_roundtrip (aU8VecMakeTyped 17 0) 0 8 6 (if ack then 1 else 0) 0 (by omega)
    (by omega) hfl (by omega) (by rw [alien_u8Len_make 17 0 (by omega)]; omega)
  simp only [Int.zero_add, alien_u8Len_make 17 0 (by omega)] at hrt
  generalize http2_checked_http2_write_frame_hdr_typed (aU8VecMakeTyped 17 0) 0 8 6 (if ack then 1 else 0) 0 = o0
    at hrt |-
  have hcp := copy_ping_loop_props 8 (by omega) o0 opaque_ hrt.1 h8
  simp only [show (8 : Int) - ((8 : Nat) : Int) = 0 by omega, Nat.sub_self, Int.add_zero] at hcp
  have hk := hdr_keep _ _ hcp.2.1
  exact And.intro trivial (And.intro hcp.1 (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro
    (by omega) (And.intro (by omega) (And.intro (fun j => hcp.2.2 j (Nat.zero_le _)) (one_frame_valid _ 8 6 (if ack
        then 1 else 0) 0 mfs maxFrames strict hmfs hmf (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    (Http2ValidFrame.ping (by omega) hfl rfl rfl rfl)))))))))
/-! ## Section 6: `[AValModel]` 61-Bit `aRet61` Correspondence Proofs -/
private theorem wrap_eq_self (x : Int) (hlo : -(2 ^ 60 : Int) <= x) (hhi : x < 2 ^ 60) : aFxWrap x = x := by
  show (if x % 2305843009213693952 >= 1152921504606846976 then x % 2305843009213693952 - 2305843009213693952
        else x % 2305843009213693952) = x
  split <;> omega
theorem aval_check_span_no_wrap [AValModel] : http2_checked_check_span (AVal.int 100) (AVal.int 10)
    (AVal.int (2 ^ 60 - 1)) = AVal.nil := by
  have h1 : aSub (AVal.int 100) (AVal.int 10) = AVal.int 90 := by simp [aSub, aFxSubInt, wrap_eq_self]
  simp [http2_checked_check_span, aGe, aLe, aBool, aTruth, aGuard, aIn61, h1]
theorem aval_valid_max_frame_size_correspondence [AValModel] (mfs : Int) (hm : aIn61 (AVal.int mfs) = true)
    : http2_checked_http2_valid_max_frame_size_p (AVal.int mfs) = aBool
    (http2_checked_http2_valid_max_frame_size_p_typed mfs) := by
  simp only [http2_checked_http2_valid_max_frame_size_p, http2_checked_http2_valid_max_frame_size_p_typed, aGuard, hm,
    reduceIte]
  by_cases h1 : 16384 <= mfs <;> by_cases h2 : mfs <= 16777215 <;> simp [aGe, aLe, aBool, aTruth, h1, h2]
theorem aval_setting_err_ret61_correspondence [AValModel] (id val : Int) (hid : aIn61 (AVal.int id) = true)
    (hval : aIn61 (AVal.int val) = true) : http2_checked_http2_setting_err (AVal.int id) (AVal.int val)
    = AVal.int (http2_checked_http2_setting_err_typed id val) := by
  simp only [http2_checked_http2_setting_err, http2_checked_http2_setting_err_typed, aGuard, hid, hval, reduceIte]
  by_cases h2 : id = 2
  . subst h2; by_cases hv1 : val < 0 <;> by_cases hv2 : val > 1 <;>
      simp [aRet61, aIn61, aNumEq, aLt, aGt, aBool, aTruth, hv1, hv2]
  by_cases h4 : id = 4
  . subst h4; by_cases hv1 : val < 0 <;> by_cases hv2 : val > 2147483647 <;>
      simp [aRet61, aIn61, aNumEq, aLt, aGt, aBool, aTruth, hv1, hv2]
  by_cases h5 : id = 5
  . subst h5; by_cases hv1 : val < 16384 <;> by_cases hv2 : val > 16777215 <;>
      simp [aRet61, aIn61, aNumEq, aLt, aGt, aBool, aTruth, hv1, hv2]
  simp [aRet61, aIn61, aNumEq, aBool, aTruth, h2, h4, h5]
theorem aval_next_cont_sid_ret61_correspondence [AValModel] (ftype flags sid expectCont : Int) (hft : aIn61 (AVal.int
    ftype) = true) (hfl : 0 <= flags /\ flags <= 255) (hsid : aIn61 (AVal.int sid) = true) (hec : aIn61 (AVal.int
    expectCont) = true) : http2_checked_http2_next_cont_sid (AVal.int ftype) (AVal.int flags) (AVal.int sid) (AVal.int
    expectCont) = AVal.int (http2_checked_http2_next_cont_sid_typed ftype flags sid expectCont) := by
  have hfl61 : aIn61 (AVal.int flags) = true := by simp [aIn61]; omega
  have hdiv : aDiv (AVal.int flags) (AVal.int 4) = AVal.int (flags / 4) := by
    simp [aDiv, alien_fdiv_pos_eq flags 4 (by omega), wrap_eq_self (flags / 4) (by omega) (by omega)]
  have hmod : aMod (AVal.int (flags / 4)) (AVal.int 2) = AVal.int ((flags / 4) % 2) := by
    simp [aMod, alien_fmod_pos_eq (flags / 4) 2 (by omega), wrap_eq_self ((flags / 4) % 2) (by omega) (by omega)]
  have hsid' : -1152921504606846976 <= sid /\ sid <= 1152921504606846975 := by simp [aIn61] at hsid; exact hsid
  have hec' : -1152921504606846976 <= expectCont /\ expectCont <= 1152921504606846975 := by
    simp [aIn61] at hec; exact hec
  simp only [http2_checked_http2_next_cont_sid, http2_checked_http2_next_cont_sid_typed, aGuard, hft, hfl61, hsid, hec,
    reduceIte, hdiv, hmod, alien_fdiv_pos_eq flags 4 (by omega), alien_fmod_pos_eq (flags / 4) 2 (by omega)]
  by_cases h15 : ftype = 1 \/ ftype = 5
  . rcases h15 with h | h <;> subst h <;> by_cases heh : (flags / 4) % 2 = 1 <;>
      simp [aNumEq, aBool, aTruth, aRet61, aIn61, hsid', heh]
  by_cases h9 : ftype = 9
  . subst h9; by_cases heh : (flags / 4) % 2 = 1 <;> simp [aNumEq, aBool, aTruth, aRet61, aIn61, hec', heh]
  simp [aNumEq, aBool, aTruth, aRet61, aIn61, show Ne ftype 1 by omega, show Ne ftype 5 by omega, h9]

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
