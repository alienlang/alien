-- @alien-proof: extracted
/-
  PngCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms,
  0 AValModel) formal proofs for `lib/png_checked.aln` (RFC 2083 / ISO 15948 PNG Image
  Header & Chunk Anti-CVE Validator, Branchless IEEE CRC-32, and Minimal 1x1 RGBA8 Encoder),
  extracted mechanically into `PngCheckedExtracted.lean` (53/53 typed roots).
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import AlienTypedPrelude
import PngCheckedExtracted

namespace PngCheckedProof
open AlienPrelude AlienTypedPrelude PngCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Private Vector, Arithmetic & Bitwise Helpers (Zero `AValModel`) -/

private theorem put_i64_len (mt : List Int) (i v : Int) :
    aI64VecLenTyped (png_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold png_checked_put_i64_typed; split <;> simp only [alien_i64Len_set]

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 <= i) (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (png_checked_put_i64_typed mt i v) i = v := by
  unfold png_checked_put_i64_typed
  rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
  exact alien_i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 <= j) (hne : Ne j i) :
    aI64VecRefTyped (png_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold png_checked_put_i64_typed; split
  . rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact alien_i64Ref_set_ne mt i j v (by omega) hj hne
  . rfl

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (png_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = aI64VecLenTyped mt := by
  unfold png_checked_meta_write_typed; split <;> simp only [put_i64_len]

private theorem meta_write_ref (mt : List Int) (hm : 10 <= aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 <= i) (hi1 : i < 10) :
    aI64VecRefTyped (png_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold png_checked_meta_write_typed
  rw [dite_eq_right (by omega)]
  have hc : i = 9 \/ i = 8 \/ i = 7 \/ i = 6 \/ i = 5 \/ i = 4 \/ i = 3 \/ i = 2 \/ i = 1 \/ i = 0 := by omega
  rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
  . repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]; rfl

private theorem meta_fail_rc_typed (mt : List Int) (e : Int) (hm : 10 <= aI64VecLenTyped mt) :
    png_checked_png_meta_rc_typed (png_checked_meta_fail_typed mt e) = e := by
  unfold png_checked_png_meta_rc_typed png_checked_get_i64_typed png_checked_meta_fail_typed
  rw [meta_write_len, dite_eq_right (by omega),
    dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
  exact meta_write_ref mt hm _ _ _ _ _ _ _ _ _ _ 0 (by omega) (by omega)

private theorem get_u8_bounds (buf : List Int) (i : Int) :
    0 <= png_checked_get_u8_typed buf i /\ png_checked_get_u8_typed buf i <= 255 := by
  unfold png_checked_get_u8_typed; split
  . exact alien_u8Ref_bounds buf i
  . omega

private theorem get_be32_bounds (buf : List Int) (p : Int) :
    0 <= png_checked_get_be32_typed buf p /\ png_checked_get_be32_typed buf p <= 4294967295 := by
  have := get_u8_bounds buf p; have := get_u8_bounds buf (p + 1)
  have := get_u8_bounds buf (p + 2); have := get_u8_bounds buf (p + 3)
  unfold png_checked_get_be32_typed; omega

private theorem fxand32_lower_32 (b : Int) (hlo : 97 <= b) (hhi : b <= 122) : aFxAndInt b 32 = 32 := by
  have hk : exists k : Nat, b = 97 + (k : Int) /\ k < 26 := Exists.intro (b - 97).toNat (by omega)
  refine Exists.elim hk (fun k hk => ?_); rw [hk.1]
  have : forall k : Nat, k < 26 -> aFxAndInt (97 + (k : Int)) 32 = 32 := by decide
  exact this k hk.2

/-! ## Section 2: Universal Structural & Anti-CVE Theorems (Theorems 1..8) -/

/-- Universal Theorem 1: exact specification of `png-flags-valid?` (`0 <= flags <= 31`) and
    strict IEEE CRC-32 default-on / override policy (`FLAG-SKIP-CRC=8`, `FLAG-VERIFY-CRC=16`). -/
theorem png_flags_and_crc_policy_exact (flags : Int) :
    (png_checked_png_flags_valid_p_typed flags = true <-> 0 <= flags /\ flags <= 31) /\
    (png_checked_png_crc_enabled_p_typed flags = true <->
      png_checked_flag_set_p_typed flags 16 = true \/ png_checked_flag_set_p_typed flags 8 = false) /\
    png_checked_png_crc_enabled_p_typed 0 = true /\
    png_checked_png_crc_enabled_p_typed 8 = false /\
    png_checked_png_crc_enabled_p_typed 16 = true /\
    png_checked_png_crc_enabled_p_typed 24 = true := by
  refine And.intro (by simp only [png_checked_png_flags_valid_p_typed, Bool.and_eq_true, decide_eq_true_eq])
    (And.intro ?_ (by decide))
  unfold png_checked_png_crc_enabled_p_typed; split <;> simp_all
#print axioms png_flags_and_crc_policy_exact

/-- Universal Theorem 2: 61-bit fixnum range safety (`<= 2^60 - 1`), total byte / BE32 bounds,
    and overflow-free `check-bounds` / `check-span` characterizations. -/
theorem png_fixnum61_and_be32_bounds_safe (buf : List Int) (n pos end_ k i p : Int) :
    png_checked_max_fixnum_typed = 1152921504606846975 /\
    aIn61 (AVal.int png_checked_max_fixnum_typed) = true /\
    (0 <= png_checked_get_u8_typed buf i /\ png_checked_get_u8_typed buf i <= 255) /\
    (0 <= png_checked_get_be32_typed buf p /\ png_checked_get_be32_typed buf p <= 4294967295) /\
    (png_checked_check_bounds_typed n pos end_ = true <-> 0 <= n /\ 0 <= pos /\ pos <= end_ /\ end_ <= n) /\
    (png_checked_check_span_typed n pos k = true <-> 0 <= n /\ 0 <= pos /\ pos <= n /\ 0 <= k /\ k <= n - pos) := by
  refine And.intro rfl (And.intro (by decide) (And.intro (get_u8_bounds buf i) (And.intro (get_be32_bounds buf p) ?_)))
  simp only [png_checked_check_bounds_typed, png_checked_check_span_typed, Bool.and_eq_true, decide_eq_true_eq]
  omega
#print axioms png_fixnum61_and_be32_bounds_safe

/-- Universal Theorem 3: undersized `meta` (`len < 10`) safety across `png-meta-rc`,
    `png-parse-ihdr-into`, and `png-validate-into`, plus reuse overwrite / error-clearing hygiene.
    Undersized `meta` is left completely untouched (`png-meta-rc = -1`), while full-size `meta`
    (`len >= 10`) preserves length, overwrites all 10 slots independently of stale contents,
    and clears slots `1..9` to `-1` on every `meta-fail`. -/
theorem png_meta_undersized_and_reuse_hygiene
    (mt : List Int) (err s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped png_checked_png_meta_new_typed = 10 /\
    (aI64VecLenTyped mt < 10 ->
      png_checked_png_meta_rc_typed mt = -1 /\
      png_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 = mt /\
      png_checked_meta_fail_typed mt err = mt) /\
    (forall (buf : List Int) (off clen flags md mp mdb : Int),
      aI64VecLenTyped mt < 10 ->
      png_checked_png_parse_ihdr_into_typed buf off clen flags md mp mdb mt = mt) /\
    (forall (buf : List Int) (pos end_ flags md mp mdb mc mi ma : Int),
      aI64VecLenTyped mt < 10 ->
      png_checked_png_validate_into_typed buf pos end_ flags md mp mdb mc mi ma mt = mt) /\
    aI64VecLenTyped (png_checked_meta_fail_typed mt err) = aI64VecLenTyped mt /\
    (10 <= aI64VecLenTyped mt ->
      png_checked_png_meta_rc_typed (png_checked_meta_fail_typed mt err) = err /\
      aI64VecRefTyped (png_checked_meta_fail_typed mt err) 0 = err /\
      (forall j : Int, 1 <= j -> j < 10 -> aI64VecRefTyped (png_checked_meta_fail_typed mt err) j = -1) /\
      (forall mt2 : List Int, 10 <= aI64VecLenTyped mt2 -> forall j : Int, 0 <= j -> j < 10 ->
        aI64VecRefTyped (png_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j =
        aI64VecRefTyped (png_checked_meta_write_typed mt2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j)) := by
  have hflen : aI64VecLenTyped (png_checked_meta_fail_typed mt err) = aI64VecLenTyped mt :=
    meta_write_len mt _ _ _ _ _ _ _ _ _ _
  refine And.intro (by decide) (And.intro (fun hlt => ?_) (And.intro (fun buf off clen flags md mp mdb hlt => by
    unfold png_checked_png_parse_ihdr_into_typed; simp only [hlt, reduceDIte]) (And.intro
    (fun buf pos end_ flags md mp mdb mc mi ma hlt => by
      unfold png_checked_png_validate_into_typed; simp only [hlt, reduceDIte]) (And.intro hflen (fun hm => ?_)))))
  . exact And.intro (by simp only [png_checked_png_meta_rc_typed, hlt, reduceDIte]) (And.intro
      (by simp only [png_checked_meta_write_typed, hlt, reduceDIte])
      (by simp only [png_checked_meta_fail_typed, png_checked_meta_write_typed, hlt, reduceDIte]))
  . have href : forall j : Int, 0 <= j -> j < 10 ->
        aI64VecRefTyped (png_checked_meta_fail_typed mt err) j = if j = 0 then err else -1 := by
      intro j hj0 hj1; unfold png_checked_meta_fail_typed
      rw [meta_write_ref mt hm _ _ _ _ _ _ _ _ _ _ j hj0 hj1]; repeat (first | rfl | split)
    refine And.intro (meta_fail_rc_typed mt err hm) (And.intro (by simpa using href 0 (by omega) (by omega))
      (And.intro (fun j hj1 hj10 => by simpa [show Not (j = 0) by omega] using href j (by omega) hj10) ?_))
    intro mt2 hm2 j hj0 hj10
    rw [meta_write_ref mt hm _ _ _ _ _ _ _ _ _ _ j hj0 hj10, meta_write_ref mt2 hm2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
#print axioms png_meta_undersized_and_reuse_hygiene

/-- Universal Theorem 4: invalid bounds/flags/caps fail closed with `-1` (`meta-fail`), and
    any missing/truncated/mismatched 8-byte PNG signature (`89 50 4E 47 0D 0A 1A 0A`) fails
    closed with `-2` (`meta-fail`) across all buffers. -/
theorem png_validate_bad_args_and_magic_sig_rejected
    (buf mt : List Int) (pos end_ flags md mp mdb mc mi ma : Int)
    (hmt : 10 <= aI64VecLenTyped mt) :
    ((pos < 0 \/ end_ < pos \/ end_ > aU8VecLenTyped buf \/ flags < 0 \/ flags > 31 \/
      md < 0 \/ mp < 0 \/ mdb < 0 \/ mc < 0 \/ mi < 0 \/ ma < 0) ->
      png_checked_png_validate_into_typed buf pos end_ flags md mp mdb mc mi ma mt =
        png_checked_meta_fail_typed mt (-1)) /\
    (0 <= pos -> pos <= end_ -> end_ <= aU8VecLenTyped buf -> 0 <= flags -> flags <= 31 ->
     0 <= md -> 0 <= mp -> 0 <= mdb -> 0 <= mc -> 0 <= mi -> 0 <= ma ->
     (end_ - pos < 8 \/
      Ne (png_checked_get_u8_typed buf pos) 137 \/
      Ne (png_checked_get_u8_typed buf (pos + 1)) 80 \/
      Ne (png_checked_get_u8_typed buf (pos + 2)) 78 \/
      Ne (png_checked_get_u8_typed buf (pos + 3)) 71 \/
      Ne (png_checked_get_u8_typed buf (pos + 4)) 13 \/
      Ne (png_checked_get_u8_typed buf (pos + 5)) 10 \/
      Ne (png_checked_get_u8_typed buf (pos + 6)) 26 \/
      Ne (png_checked_get_u8_typed buf (pos + 7)) 10) ->
      png_checked_png_validate_into_typed buf pos end_ flags md mp mdb mc mi ma mt =
        png_checked_meta_fail_typed mt (-2)) := by
  have := alien_u8Len_nonneg buf
  have hc : (Not ((if _h : (!(png_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_)) = true then true
      else if _h : (!(png_checked_png_flags_valid_p_typed flags)) = true then true else if _h : md < 0 then true
      else if _h : mp < 0 then true else if _h : mdb < 0 then true else if _h : mc < 0 then true
      else if _h : mi < 0 then true else decide (ma < 0)) = true)) <->
      (0 <= pos /\ pos <= end_ /\ end_ <= aU8VecLenTyped buf /\ 0 <= flags /\ flags <= 31 /\
       0 <= md /\ 0 <= mp /\ 0 <= mdb /\ 0 <= mc /\ 0 <= mi /\ 0 <= ma) := by
    simp only [png_checked_check_bounds_typed, png_checked_png_flags_valid_p_typed]; grind
  unfold png_checked_png_validate_into_typed
  refine And.intro (fun hbad => ?_) (fun h0 h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 hsig => ?_)
  . rw [dite_eq_right (by omega), dite_eq_left (Decidable.of_not_not (fun h => by have := hc.mp h; omega))]
  . rw [dite_eq_right (by omega), dite_eq_right (hc.mpr (by omega))]
    rw [dite_eq_left (by unfold png_checked_png_has_sig_p_typed; grind)]
#print axioms png_validate_bad_args_and_magic_sig_rejected

/-- Universal Theorem 5: chunk framing anti-CVE checks in `check-chunk-frame` and `ascii-alpha?`:
    header truncation `< 12` bytes -> `-4`, length `> 2^31 - 1` -> `-3`, any non-ASCII-letter
    type byte -> `-3`, RFC 2083 Section 3.3 reserved bit set on 3rd type byte (`(t2 & 32) != 0`,
    including every lowercase `'a'..'z'` such as `tExt`) -> `-3`, and payload/CRC span truncation
    `clen > (end - cur) - 12` -> `-4`. -/
theorem png_chunk_frame_len_alpha_and_trunc_rejected
    (buf : List Int) (cur end_ flags b : Int) :
    (png_checked_ascii_alpha_p_typed b = true <-> (65 <= b /\ b <= 90) \/ (97 <= b /\ b <= 122)) /\
    (end_ - cur < 12 -> png_checked_check_chunk_frame_typed buf cur end_ flags = -4) /\
    (12 <= end_ - cur -> png_checked_get_be32_typed buf cur > 2147483647 ->
      png_checked_check_chunk_frame_typed buf cur end_ flags = -3) /\
    (12 <= end_ - cur -> png_checked_get_be32_typed buf cur <= 2147483647 ->
      (png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 4)) = false \/
       png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 5)) = false \/
       png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 6)) = false \/
       png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 7)) = false \/
       Ne (aFxAndInt (png_checked_get_u8_typed buf (cur + 6)) 32) 0 \/
       (97 <= png_checked_get_u8_typed buf (cur + 6) /\ png_checked_get_u8_typed buf (cur + 6) <= 122)) ->
      png_checked_check_chunk_frame_typed buf cur end_ flags = -3) /\
    (12 <= end_ - cur -> png_checked_get_be32_typed buf cur <= 2147483647 ->
      png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 4)) = true ->
      png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 5)) = true ->
      png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 6)) = true ->
      png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 7)) = true ->
      aFxAndInt (png_checked_get_u8_typed buf (cur + 6)) 32 = 0 ->
      png_checked_get_be32_typed buf cur > (end_ - cur) - 12 ->
      png_checked_check_chunk_frame_typed buf cur end_ flags = -4) := by
  have hl := fxand32_lower_32 (png_checked_get_u8_typed buf (cur + 6))
  refine And.intro (by simp only [png_checked_ascii_alpha_p_typed, Bool.or_eq_true, Bool.and_eq_true,
    decide_eq_true_eq]) ?_
  unfold png_checked_check_chunk_frame_typed; dsimp only; simp only [dite_eq_ite]; grind
#print axioms png_chunk_frame_len_alpha_and_trunc_rejected

/-- Universal Theorem 6: RFC 2083 s11.2.2 exhaustive `(color-type, bit-depth)` validity matrix,
    exact `png-bpp` formula (`1..64` iff valid, `-1` iff invalid), and standalone `IHDR` length
    `!= 13` structural rejection (`-6`). -/
theorem png_ct_bd_exhaustive_matrix_and_bpp (ct bd : Int) :
    (png_checked_png_ct_bd_valid_p_typed ct bd = true <->
      (ct = 0 /\ (bd = 1 \/ bd = 2 \/ bd = 4 \/ bd = 8 \/ bd = 16)) \/
      (ct = 2 /\ (bd = 8 \/ bd = 16)) \/
      (ct = 3 /\ (bd = 1 \/ bd = 2 \/ bd = 4 \/ bd = 8)) \/
      (ct = 4 /\ (bd = 8 \/ bd = 16)) \/
      (ct = 6 /\ (bd = 8 \/ bd = 16))) /\
    (png_checked_png_ct_bd_valid_p_typed ct bd = false -> png_checked_png_bpp_typed ct bd = -1) /\
    (png_checked_png_ct_bd_valid_p_typed ct bd = true ->
      1 <= png_checked_png_bpp_typed ct bd /\ png_checked_png_bpp_typed ct bd <= 64 /\
      png_checked_png_bpp_typed ct bd =
        if ct = 0 \/ ct = 3 then bd else if ct = 2 then 3 * bd else if ct = 4 then 2 * bd else 4 * bd) /\
    (forall (buf mt : List Int) (off clen flags md mp mdb : Int),
      10 <= aI64VecLenTyped mt ->
      0 <= off -> off <= aU8VecLenTyped buf -> 0 <= clen -> clen <= aU8VecLenTyped buf - off ->
      0 <= flags -> flags <= 31 -> 0 <= md -> 0 <= mp -> 0 <= mdb ->
      Ne clen 13 ->
      png_checked_png_parse_ihdr_into_typed buf off clen flags md mp mdb mt =
        png_checked_meta_fail_typed mt (-6)) := by
  have hmat : png_checked_png_ct_bd_valid_p_typed ct bd = true <->
      (ct = 0 /\ (bd = 1 \/ bd = 2 \/ bd = 4 \/ bd = 8 \/ bd = 16)) \/ (ct = 2 /\ (bd = 8 \/ bd = 16)) \/
      (ct = 3 /\ (bd = 1 \/ bd = 2 \/ bd = 4 \/ bd = 8)) \/ (ct = 4 /\ (bd = 8 \/ bd = 16)) \/
      (ct = 6 /\ (bd = 8 \/ bd = 16)) := by
    unfold png_checked_png_ct_bd_valid_p_typed; grind
  refine And.intro hmat (And.intro (fun hinv => by simp only [png_checked_png_bpp_typed, hinv, Bool.not_false,
    reduceDIte]) (And.intro (fun hv => ?_) (fun buf mt off clen flags md mp mdb hmt ho0 ho1 hc0 hc1 hf0 hf1 hmd0 hmp0
    hmdb0 hne13 => ?_)))
  . have hm := hmat.mp hv; unfold png_checked_png_bpp_typed
    simp only [hv, Bool.not_true, Bool.false_eq_true, reduceDIte]; grind
  . have := alien_u8Len_nonneg buf
    have hc : Not ((if _h : (!(png_checked_check_span_typed (aU8VecLenTyped buf) off clen)) = true then true
        else if _h : (!(png_checked_png_flags_valid_p_typed flags)) = true then true else if _h : md < 0 then true
        else if _h : mp < 0 then true else decide (mdb < 0)) = true) := by
      simp only [png_checked_check_span_typed, png_checked_png_flags_valid_p_typed]; grind
    unfold png_checked_png_parse_ihdr_into_typed
    rw [dite_eq_right (by omega), dite_eq_right hc, dite_eq_left (by simp only [hne13]; decide)]
#print axioms png_ct_bd_exhaustive_matrix_and_bpp

/-- Universal Theorem 7: overflow-free decoded scanline byte calculation `png-decoded-bytes`
    for both non-interlaced (`interlace = 0`: `h * (1 + ceil(w * bpp / 8))`) and RFC 2083
    Adam7 interlaced (`interlace = 1`: exact O(1) sum over all 7 passes):
    rejects invalid dims, invalid `(ct, bd)`, or `interlace notin {0, 1}` with `-1`,
    rejects 61-bit fixnum overflow bombs with `-1`, guarantees every return value is either `-1`
    or strictly within `[1, 2^60 - 1]`, and pins exact Adam7 byte counts (`2x2 RGBA8 -> 19`,
    `8x8 1-bit gray -> 30`, `5x1 1-bit gray -> 8`). -/
theorem png_decoded_bytes_overflow_free_safe (w h ct bd interlace : Int) :
    ((w < 1 \/ w > 2147483647 \/ h < 1 \/ h > 2147483647 \/
      png_checked_png_ct_bd_valid_p_typed ct bd = false \/ (Ne interlace 0 /\ Ne interlace 1)) ->
      png_checked_png_decoded_bytes_typed w h ct bd interlace = -1) /\
    (1 <= w -> w <= 2147483647 -> 1 <= h -> h <= 2147483647 ->
     png_checked_png_ct_bd_valid_p_typed ct bd = true ->
      let bpp := png_checked_png_bpp_typed ct bd
      let row_bytes := 1 + Int.fdiv (w * bpp + 7) 8
      (h > Int.fdiv 1152921504606846975 row_bytes ->
        png_checked_png_decoded_bytes_typed w h ct bd 0 = -1) /\
      (h <= Int.fdiv 1152921504606846975 row_bytes ->
        png_checked_png_decoded_bytes_typed w h ct bd 0 = h * row_bytes /\
        1 <= h * row_bytes /\ h * row_bytes <= 1152921504606846975)) /\
    (png_checked_png_decoded_bytes_typed w h ct bd interlace = -1 \/
     (1 <= png_checked_png_decoded_bytes_typed w h ct bd interlace /\
      png_checked_png_decoded_bytes_typed w h ct bd interlace <= 1152921504606846975)) /\
    png_checked_png_decoded_bytes_typed 2 2 6 8 1 = 19 /\
    png_checked_png_decoded_bytes_typed 8 8 0 1 1 = 30 /\
    png_checked_png_decoded_bytes_typed 5 1 0 1 1 = 8 /\
    png_checked_png_decoded_bytes_typed 1 1 6 8 1 = 5 /\
    png_checked_png_decoded_bytes_typed 2147483647 2147483647 6 16 1 = -1 := by
  have h6 := png_ct_bd_exhaustive_matrix_and_bpp ct bd
  have hbad : (w < 1 \/ w > 2147483647 \/ h < 1 \/ h > 2147483647 \/
      png_checked_png_ct_bd_valid_p_typed ct bd = false \/ (Ne interlace 0 /\ Ne interlace 1)) ->
      png_checked_png_decoded_bytes_typed w h ct bd interlace = -1 := by
    intro hb; have := h6.2.1; unfold png_checked_png_decoded_bytes_typed; dsimp only
    simp only [dite_eq_ite, Bool.or_eq_true, decide_eq_true_eq]; grind
  have hi0 : 1 <= w -> w <= 2147483647 -> 1 <= h -> h <= 2147483647 ->
      png_checked_png_ct_bd_valid_p_typed ct bd = true ->
      let row_bytes := 1 + Int.fdiv (w * png_checked_png_bpp_typed ct bd + 7) 8
      (h > Int.fdiv 1152921504606846975 row_bytes -> png_checked_png_decoded_bytes_typed w h ct bd 0 = -1) /\
      (h <= Int.fdiv 1152921504606846975 row_bytes ->
        png_checked_png_decoded_bytes_typed w h ct bd 0 = h * row_bytes /\
        1 <= h * row_bytes /\ h * row_bytes <= 1152921504606846975) := by
    intro hw1 hw2 hh1 hh2 hv; dsimp only; have hb := (h6.2.2.1 hv).1
    have hm : 1 <= w * png_checked_png_bpp_typed ct bd := Int.mul_pos (by omega) (by omega)
    rw [alien_fdiv_pos_eq _ 8 (by omega), alien_fdiv_pos_eq _ _ (by omega)]
    have hiff := Int.le_ediv_iff_mul_le (show 0 < 1 + (w * png_checked_png_bpp_typed ct bd + 7) / 8 by omega)
      (a := h) (b := 1152921504606846975)
    have hpos := Int.mul_le_mul hh1 (show 1 <= 1 + (w * png_checked_png_bpp_typed ct bd + 7) / 8 by omega)
      (by omega) (by omega)
    unfold png_checked_png_decoded_bytes_typed png_checked_pass_decoded_bytes_typed png_checked_div_pos_typed
    dsimp only
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega), dite_eq_left rfl,
      dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega), alien_fdiv_pos_eq _ 8 (by omega)]
    simp only [show Not (1 + (w * png_checked_png_bpp_typed ct bd + 7) / 8 <= 0) by omega, reduceDIte,
      png_checked_max_fixnum_typed]
    rw [alien_fdiv_pos_eq 1152921504606846975 (1 + (w * png_checked_png_bpp_typed ct bd + 7) / 8) (by omega)]
    exact And.intro (fun hov => dite_eq_left hov) (fun hle => And.intro (dite_eq_right (by omega))
      (And.intro (by omega) (hiff.mp hle)))
  refine And.intro hbad (And.intro hi0 (And.intro ?_ (by decide)))
  by_cases hb : w < 1 \/ w > 2147483647 \/ h < 1 \/ h > 2147483647 \/
      png_checked_png_ct_bd_valid_p_typed ct bd = false \/ (Ne interlace 0 /\ Ne interlace 1)
  . exact Or.inl (hbad hb)
  . have hv : png_checked_png_ct_bd_valid_p_typed ct bd = true := by
      cases hv : png_checked_png_ct_bd_valid_p_typed ct bd <;> simp_all
    have hbpp := (h6.2.2.1 hv).1
    by_cases hi : interlace = 0
    . subst hi; have hm := hi0 (by omega) (by omega) (by omega) (by omega) hv; dsimp only at hm
      by_cases hov : h > Int.fdiv 1152921504606846975 (1 + Int.fdiv (w * png_checked_png_bpp_typed ct bd + 7) 8)
      . exact Or.inl (hm.1 hov)
      . have h2 := hm.2 (by omega); rw [h2.1]; exact Or.inr h2.2
    . rw [show interlace = 1 by omega]
      have hpb : forall pw ph : Int,
          let p := png_checked_pass_decoded_bytes_typed pw ph (png_checked_png_bpp_typed ct bd)
          (p = -1 \/ (0 <= p /\ p <= 1152921504606846975)) /\ (1 <= pw -> 1 <= ph -> p = -1 \/ 1 <= p) := by
        intro pw ph; dsimp only; unfold png_checked_pass_decoded_bytes_typed png_checked_div_pos_typed
          png_checked_max_fixnum_typed
        by_cases he : pw <= 0 \/ ph <= 0
        . rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact he)]
          exact And.intro (Or.inr (by omega)) (by omega)
        . have hwb : 1 <= pw * png_checked_png_bpp_typed ct bd := Int.mul_pos (by omega) (by omega)
          rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact he)]; dsimp only
          rw [alien_fdiv_pos_eq _ 8 (by omega)]
          simp only [show Not (1 + (pw * png_checked_png_bpp_typed ct bd + 7) / 8 <= 0) by omega, reduceDIte]
          rw [alien_fdiv_pos_eq _ _ (by omega)]
          have hiff := Int.le_ediv_iff_mul_le (show 0 < 1 + (pw * png_checked_png_bpp_typed ct bd + 7) / 8 by omega)
            (a := ph) (b := 1152921504606846975)
          have hpos := Int.mul_le_mul (show 1 <= ph by omega)
            (show 1 <= 1 + (pw * png_checked_png_bpp_typed ct bd + 7) / 8 by omega) (by omega) (by omega)
          split
          . exact And.intro (Or.inl rfl) (fun _ _ => Or.inl rfl)
          . rename_i hno; have := hiff.mp (by omega)
            exact And.intro (Or.inr (by omega)) (fun _ _ => Or.inr (by omega))
      have hstep : forall s x0 dx y0 dy : Int, (s = -1 \/ (1 <= s /\ s <= 1152921504606846975)) ->
          let r := png_checked_add_adam7_pass_typed s w h (png_checked_png_bpp_typed ct bd) x0 dx y0 dy
          r = -1 \/ (1 <= r /\ r <= 1152921504606846975) := by
        intro s x0 dx y0 dy hs; dsimp only; unfold png_checked_add_adam7_pass_typed png_checked_max_fixnum_typed
        rcases hs with rfl | hs
        . rw [dite_eq_left (by omega)]; exact Or.inl rfl
        . rw [dite_eq_right (by omega)]; dsimp only
          generalize (if _h : w <= x0 then 0 else 1 + png_checked_div_pos_typed ((w - 1) - x0) dx) = pw
          generalize (if _h : h <= y0 then 0 else 1 + png_checked_div_pos_typed ((h - 1) - y0) dy) = ph
          have hp := (hpb pw ph).1
          generalize png_checked_pass_decoded_bytes_typed pw ph (png_checked_png_bpp_typed ct bd) = pb at hp |-
          rcases hp with rfl | hp
          . simp only [show (-1 : Int) < 0 by omega, reduceDIte, true_or]
          . simp only [show Not (pb < 0) by omega, reduceDIte, decide_eq_true_eq]
            split; exact Or.inl rfl; exact Or.inr (by omega)
      have ha1 : let r := png_checked_add_adam7_pass_typed 0 w h (png_checked_png_bpp_typed ct bd) 0 8 0 8
          r = -1 \/ (1 <= r /\ r <= 1152921504606846975) := by
        dsimp only; unfold png_checked_add_adam7_pass_typed png_checked_max_fixnum_typed
        simp only [show Not ((0 : Int) < 0) by omega, show Not (w <= 0) by omega, show Not (h <= 0) by omega,
          reduceDIte]
        have hpw : 1 <= 1 + png_checked_div_pos_typed ((w - 1) - 0) 8 := by
          unfold png_checked_div_pos_typed; rw [dite_eq_right (by omega), alien_fdiv_pos_eq _ 8 (by omega)]; omega
        have hph : 1 <= 1 + png_checked_div_pos_typed ((h - 1) - 0) 8 := by
          unfold png_checked_div_pos_typed; rw [dite_eq_right (by omega), alien_fdiv_pos_eq _ 8 (by omega)]; omega
        have hp := hpb (1 + png_checked_div_pos_typed ((w - 1) - 0) 8)
          (1 + png_checked_div_pos_typed ((h - 1) - 0) 8); dsimp only at hp
        generalize png_checked_pass_decoded_bytes_typed (1 + png_checked_div_pos_typed ((w - 1) - 0) 8)
          (1 + png_checked_div_pos_typed ((h - 1) - 0) 8) (png_checked_png_bpp_typed ct bd) = pb at hp |-
        rcases hp.1 with rfl | h1
        . simp only [show (-1 : Int) < 0 by omega, reduceDIte, true_or]
        . have h2 := hp.2 hpw hph
          simp only [show Not (pb < 0) by omega, reduceDIte, decide_eq_true_eq]
          rw [dite_eq_right (by omega)]; rcases h2 with h2 | h2; omega; exact Or.inr (by omega)
      unfold png_checked_png_decoded_bytes_typed; dsimp only
      rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega), dite_eq_right (by omega),
        dite_eq_left rfl]
      exact hstep _ _ _ _ _ (hstep _ _ _ _ _ (hstep _ _ _ _ _ (hstep _ _ _ _ _ (hstep _ _ _ _ _
        (hstep _ _ _ _ _ ha1)))))
#print axioms png_decoded_bytes_overflow_free_safe

/-- Universal Theorem 8: `parse-ihdr-core` anti-CVE bomb & field enforcement (`-7`) and
    exact `meta[0..9]` population on success (including `meta[5] = im` for Adam7 and
    `meta[6] = png-decoded-bytes w h ct bd im`):
    rejects zero/overflow dims, `w > max_dim`, `h > max_dim`, overflow-free pixel bombs
    (`h > max_pixels / w`), invalid `(ct, bd)`, non-zero compression/filter methods,
    invalid or forbidden Adam7 interlace (`FLAG-FORBID-INTERLACE = 2`), and decoded-bytes
    bombs (`dec < 1` or `dec > max_decoded_bytes`, for BOTH non-interlaced and Adam7) with `-7`. -/
theorem png_ihdr_pixel_and_decoded_bomb_caps
    (buf mt : List Int) (off flags md mp mdb : Int) :
    let w := png_checked_get_be32_typed buf off
    let h := png_checked_get_be32_typed buf (off + 4)
    let bd := png_checked_get_u8_typed buf (off + 8)
    let ct := png_checked_get_u8_typed buf (off + 9)
    let cm := png_checked_get_u8_typed buf (off + 10)
    let fm := png_checked_get_u8_typed buf (off + 11)
    let im := png_checked_get_u8_typed buf (off + 12)
    let dec := png_checked_png_decoded_bytes_typed w h ct bd im
    (((w < 1 \/ w > 2147483647 \/ h < 1 \/ h > 2147483647) \/
      (1 <= w /\ (w > md \/ h > md \/ h > Int.fdiv mp w)) \/
      (png_checked_png_ct_bd_valid_p_typed ct bd = false \/ Ne cm 0 \/ Ne fm 0) \/
      ((Ne im 0 /\ Ne im 1) \/ (im = 1 /\ png_checked_flag_set_p_typed flags 2 = true)) \/
      (dec < 1 \/ dec > mdb)) ->
     png_checked_parse_ihdr_core_typed buf off flags md mp mdb mt =
       png_checked_meta_fail_typed mt (-7)) /\
    (1 <= w -> w <= 2147483647 -> 1 <= h -> h <= 2147483647 ->
     w <= md -> h <= md -> h <= Int.fdiv mp w ->
     png_checked_png_ct_bd_valid_p_typed ct bd = true -> cm = 0 -> fm = 0 ->
     (im = 0 \/ (im = 1 /\ png_checked_flag_set_p_typed flags 2 = false)) ->
     1 <= dec -> dec <= mdb ->
     png_checked_parse_ihdr_core_typed buf off flags md mp mdb mt =
       png_checked_meta_write_typed mt (off + 13) w h bd ct im dec 1 0 0) := by
  dsimp only; unfold png_checked_parse_ihdr_core_typed png_checked_div_pos_typed; dsimp only
  simp only [dite_eq_ite, Bool.ite_true_left]; grind
#print axioms png_ihdr_pixel_and_decoded_bomb_caps

/-! ## Section 3: Universal Protocol, Scanner-State & Encoder Theorems (Theorems 9..18) -/

/-- Universal Theorem 9: RFC 2083 `PLTE` palette rules (`-8`):
    (1) Color types `0` (grayscale) and `4` (grayscale+alpha), duplicate `PLTE`, `PLTE` after `IDAT`,
        and `PLTE` after `tRNS` are universally rejected with `-8`;
    (2) Length `< 3`, `> 768`, or `clen % 3 != 0` is universally rejected with `-8`;
    (3) For indexed color (`ct = 3`), `clen / 3 > 2^bd` (`indexed-max-plte bd`) is rejected with `-8`;
    (4) Otherwise `check-plte` returns exact palette entry count `clen / 3` in `[1, 256]`. -/
theorem png_plte_rules_and_prohibitions
    (ct bd clen idat_state plte_entries : Int) (has_trns : Bool) :
    (png_checked_indexed_max_plte_typed 1 = 2 /\ png_checked_indexed_max_plte_typed 2 = 4 /\
     png_checked_indexed_max_plte_typed 4 = 16 /\ png_checked_indexed_max_plte_typed 8 = 256) /\
    ((ct = 0 \/ ct = 4 \/ plte_entries > 0 \/ idat_state > 0 \/ has_trns = true) ->
      png_checked_check_plte_typed ct bd clen idat_state plte_entries has_trns = -8) /\
    ((clen < 3 \/ clen > 768 \/ Ne (Int.fmod clen 3) 0) ->
      png_checked_check_plte_typed ct bd clen idat_state plte_entries has_trns = -8) /\
    (ct = 3 -> Int.fdiv clen 3 > png_checked_indexed_max_plte_typed bd ->
      png_checked_check_plte_typed ct bd clen idat_state plte_entries has_trns = -8) /\
    (Ne ct 0 -> Ne ct 4 -> plte_entries <= 0 -> idat_state <= 0 -> has_trns = false ->
     3 <= clen -> clen <= 768 -> Int.fmod clen 3 = 0 ->
     (ct = 3 -> Int.fdiv clen 3 <= png_checked_indexed_max_plte_typed bd) ->
      png_checked_check_plte_typed ct bd clen idat_state plte_entries has_trns = Int.fdiv clen 3 /\
      1 <= Int.fdiv clen 3 /\ Int.fdiv clen 3 <= 256) := by
  refine And.intro (by decide) ?_
  unfold png_checked_check_plte_typed; dsimp only; simp only [dite_eq_ite, alien_fdiv_pos_eq _ 3 (by omega),
    alien_fmod_pos_eq _ 3 (by omega)]
  have : forall b, png_checked_indexed_max_plte_typed b <= 256 := by
    intro b; unfold png_checked_indexed_max_plte_typed; split <;> (try split) <;> (try split) <;> (try split) <;> omega
  grind
#print axioms png_plte_rules_and_prohibitions

/-- Universal Theorem 10: RFC 2083 `tRNS` transparency rules (`-8`):
    (1) Duplicate `tRNS`, `tRNS` after `IDAT`, and alpha color types `4` and `6` are universally `-8`;
    (2) `ct = 0` accepts iff `clen = 2`, `ct = 2` accepts iff `clen = 6`, `ct = 3` accepts iff
        `plte_entries > 0` and `1 <= clen <= plte_entries`, and all other color types return `-8`. -/
theorem png_trns_rules_and_prohibitions
    (ct clen idat_state plte_entries : Int) (has_trns : Bool) :
    ((has_trns = true \/ idat_state > 0 \/ ct = 4 \/ ct = 6) ->
      png_checked_check_trns_typed ct clen idat_state plte_entries has_trns = -8) /\
    (has_trns = false -> idat_state <= 0 ->
      (ct = 0 -> png_checked_check_trns_typed 0 clen idat_state plte_entries false =
                  if clen = 2 then 0 else -8) /\
      (ct = 2 -> png_checked_check_trns_typed 2 clen idat_state plte_entries false =
                  if clen = 6 then 0 else -8) /\
      (ct = 3 -> png_checked_check_trns_typed 3 clen idat_state plte_entries false =
                  if plte_entries > 0 /\ 1 <= clen /\ clen <= plte_entries then 0 else -8) /\
      (Ne ct 0 -> Ne ct 2 -> Ne ct 3 ->
        png_checked_check_trns_typed ct clen idat_state plte_entries false = -8)) := by
  unfold png_checked_check_trns_typed
  refine And.intro (fun h => ?_) (by simp only [dite_eq_ite]; grind)
  rw [dite_eq_left (by rcases h with h | h | h | h <;> simp [h])]
#print axioms png_trns_rules_and_prohibitions

/-- Universal Theorem 11: duplicate `IHDR` (`-6`) and unknown critical chunk (`-9`) rejection:
    for ANY unknown chunk tag (outside `{IHDR, PLTE, tRNS, iCCP, zTXt, iTXt}`),
    `(t0 & 32) == 0` (including every uppercase ASCII first letter `'A'..'Z'`) is universally
    rejected with `-9`, while `(t0 & 32) != 0` (including every lowercase `'a'..'z'`) returns `0`. -/
theorem png_unknown_critical_and_dup_ihdr_rejected
    (tag t0 clen flags ct bd max_anc idat_state plte_entries : Int) (has_trns : Bool) :
    png_checked_check_other_chunk_typed 1229472850 t0 clen flags ct bd max_anc
      idat_state plte_entries has_trns = -6 /\
    (Ne tag 1229472850 -> Ne tag 1347179589 -> Ne tag 1951551059 ->
     Ne tag 1766015824 -> Ne tag 2052348020 -> Ne tag 1767135348 ->
      (aFxAndInt t0 32 = 0 ->
        png_checked_check_other_chunk_typed tag t0 clen flags ct bd max_anc
          idat_state plte_entries has_trns = -9) /\
      (65 <= t0 -> t0 <= 90 ->
        png_checked_check_other_chunk_typed tag t0 clen flags ct bd max_anc
          idat_state plte_entries has_trns = -9) /\
      (Ne (aFxAndInt t0 32) 0 ->
        png_checked_check_other_chunk_typed tag t0 clen flags ct bd max_anc
          idat_state plte_entries has_trns = 0) /\
      (97 <= t0 -> t0 <= 122 ->
        png_checked_check_other_chunk_typed tag t0 clen flags ct bd max_anc
          idat_state plte_entries has_trns = 0)) := by
  have hl := fxand32_lower_32 t0
  have hu : 65 <= t0 -> t0 <= 90 -> aFxAndInt t0 32 = 0 := by
    intro h1 h2
    have hk : exists k : Nat, t0 = 65 + (k : Int) /\ k < 26 := Exists.intro (t0 - 65).toNat (by omega)
    refine Exists.elim hk (fun k hk => ?_); rw [hk.1]
    have : forall k : Nat, k < 26 -> aFxAndInt (65 + (k : Int)) 32 = 0 := by decide
    exact this k hk.2
  refine And.intro (by unfold png_checked_check_other_chunk_typed; rfl) (fun h1 h2 h3 h4 h5 h6 => ?_)
  unfold png_checked_check_other_chunk_typed png_checked_ancillary_bomb_tag_p_typed
  simp only [h1, h2, h3, h4, h5, h6, decide_false, Bool.or_self, Bool.false_eq_true, reduceDIte]; grind
#print axioms png_unknown_critical_and_dup_ihdr_rejected

/-- Universal Theorem 12: ancillary decompression-bomb caps (`-11` for `iCCP`/`zTXt`/`iTXt`) and
    DoS caps (`-10` for `max-chunks` and `max-idat-bytes`). -/
theorem png_ancillary_bomb_and_dos_caps_rejected
    (tag t0 clen flags ct bd max_anc idat_state plte_entries : Int) (has_trns : Bool) :
    (png_checked_ancillary_bomb_tag_p_typed tag = true <->
      tag = 1766015824 \/ tag = 2052348020 \/ tag = 1767135348) /\
    (png_checked_ancillary_bomb_tag_p_typed tag = true ->
      png_checked_check_other_chunk_typed tag t0 clen flags ct bd max_anc
        idat_state plte_entries has_trns =
        if png_checked_flag_set_p_typed flags 4 = true \/ clen > max_anc then -11 else 0) /\
    (forall (buf mt : List Int) (cur end_ mc mi ma chunks is_ ib pe rem : Int) (ht : Bool) (hrem : rem >= 0),
      cur < end_ -> rem > 0 -> end_ - cur >= 12 -> chunks >= mc ->
      png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc mi ma
        chunks is_ ib pe ht mt rem hrem = png_checked_meta_fail_typed mt (-10)) /\
    (forall (buf mt : List Int) (pos end_ md mp mdb mi ma : Int),
      10 <= aI64VecLenTyped mt ->
      0 <= pos -> pos + 20 <= end_ -> end_ <= aU8VecLenTyped buf -> 0 <= flags -> flags <= 31 ->
      0 <= md -> 0 <= mp -> 0 <= mdb -> 0 <= mi -> 0 <= ma ->
      png_checked_png_has_sig_p_typed buf pos end_ = true ->
      png_checked_png_validate_into_typed buf pos end_ flags md mp mdb 0 mi ma mt =
        png_checked_meta_fail_typed mt (-10)) := by
  refine And.intro (by simp only [png_checked_ancillary_bomb_tag_p_typed, Bool.or_eq_true, decide_eq_true_eq,
    or_assoc]) (And.intro (fun hb => ?_) (And.intro
    (fun buf mt cur end_ mc mi ma chunks is_ ib pe rem ht hrem hlt hr h12 hc => ?_)
    (fun buf mt pos end_ md mp mdb mi ma hmt h0 h1 h2 hf0 hf1 hmd hmp hmdb hmi hma hsig => ?_)))
  . have : Ne tag 1229472850 /\ Ne tag 1347179589 /\ Ne tag 1951551059 := by
      simp only [png_checked_ancillary_bomb_tag_p_typed, Bool.or_eq_true, decide_eq_true_eq] at hb; omega
    unfold png_checked_check_other_chunk_typed; simp only [this.1, this.2.1, this.2.2, hb, reduceDIte, dite_eq_ite,
      Bool.or_eq_true, decide_eq_true_eq, reduceIte]
  . rw [png_checked_scan_chunks_loop_typed]
    simp only [show Not (cur >= end_) by omega, show Not (rem <= 0) by omega, show Not (end_ - cur < 12) by omega,
      hc, reduceDIte]
  . have := alien_u8Len_nonneg buf
    have hc : Not ((if _h : (!(png_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_)) = true then true
        else if _h : (!(png_checked_png_flags_valid_p_typed flags)) = true then true else if _h : md < 0 then true
        else if _h : mp < 0 then true else if _h : mdb < 0 then true else if _h : (0 : Int) < 0 then true
        else if _h : mi < 0 then true else decide (ma < 0)) = true) := by
      simp only [png_checked_check_bounds_typed, png_checked_png_flags_valid_p_typed]; grind
    unfold png_checked_png_validate_into_typed
    rw [dite_eq_right (by omega), dite_eq_right hc, dite_eq_right (by simp [hsig])]; dsimp only
    rw [dite_eq_right (by omega), dite_eq_left (by decide)]
#print axioms png_ancillary_bomb_and_dos_caps_rejected

/-- Universal Theorem 13: full chunk-scanner DoS cap monotonicity across `max-chunks`,
    `max-idat-bytes`, and `max-ancillary-bytes`: if `scan-chunks-start` succeeds (`rc >= 0`)
    under tighter caps `(mc1, mi1, ma1)`, it produces the EXACT same metadata vector under
    any looser caps `(mc2, mi2, ma2)` (contrapositively, tightening caps never accepts a rejected stream). -/
theorem png_scan_chunks_dos_cap_monotonicity
    (buf mt : List Int) (p1 end_ flags ct bd mc1 mc2 mi1 mi2 ma1 ma2 : Int)
    (hmt : 10 <= aI64VecLenTyped mt) (hmc : mc1 <= mc2) (hmi : mi1 <= mi2) (hma : ma1 <= ma2)
    (hok : 0 <= png_checked_png_meta_rc_typed
      (png_checked_scan_chunks_start_typed buf p1 end_ flags ct bd mc1 mi1 ma1 mt)) :
    png_checked_scan_chunks_start_typed buf p1 end_ flags ct bd mc2 mi2 ma2 mt =
      png_checked_scan_chunks_start_typed buf p1 end_ flags ct bd mc1 mi1 ma1 mt := by
  have hrc := fun e => meta_fail_rc_typed mt e hmt
  have key : forall (k : Nat) (cur chunks is_ ib pe : Int) (ht : Bool),
      0 <= png_checked_png_meta_rc_typed (png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc1 mi1 ma1
        chunks is_ ib pe ht mt (k : Int) (by omega)) ->
      png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc2 mi2 ma2 chunks is_ ib pe ht mt (k : Int)
        (by omega) =
      png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc1 mi1 ma1 chunks is_ ib pe ht mt (k : Int)
        (by omega) := by
    intro k; induction k with
    | zero => intro cur chunks is_ ib pe ht _; unfold png_checked_scan_chunks_loop_typed; simp
    | succ m ih =>
      intro cur chunks is_ ib pe ht hok; unfold png_checked_scan_chunks_loop_typed at hok |-
      simp only [show Not (((m + 1 : Nat) : Int) <= 0) by omega, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega,
        reduceDIte] at hok |-
      by_cases h1 : cur >= end_; simp only [h1, reduceDIte]; simp only [h1, reduceDIte] at hok |-
      by_cases h2 : end_ - cur < 12; simp only [h2, reduceDIte]; simp only [h2, reduceDIte] at hok |-
      by_cases h3 : chunks >= mc1; simp only [h3, reduceDIte, hrc] at hok; omega
      simp only [h3, reduceDIte] at hok; simp only [h3, show Not (chunks >= mc2) by omega, reduceDIte]
      generalize png_checked_check_chunk_frame_typed buf cur end_ flags = cl at hok |-
      by_cases h4 : cl < 0; simp only [h4, reduceDIte]; simp only [h4, reduceDIte] at hok |-
      by_cases h5 : png_checked_get_be32_typed buf (cur + 4) = 1229278788; simp only [h5, reduceDIte]
      simp only [h5, reduceDIte] at hok |-
      by_cases h6 : png_checked_get_be32_typed buf (cur + 4) = 1229209940
      . simp only [h6, reduceDIte] at hok |-
        by_cases h7 : ((decide (is_ = 2)) || ((decide (ct = 3)) && (decide (pe = 0)))) = true
        . simp only [h7, reduceDIte]
        simp only [h7, Bool.false_eq_true, reduceDIte] at hok |-
        by_cases h8 : cl > mi1 - ib; simp only [h8, reduceDIte, hrc] at hok; omega
        simp only [h8, reduceDIte] at hok; simp only [h8, show Not (cl > mi2 - ib) by omega, reduceDIte]
        exact ih _ _ _ _ _ _ hok
      . simp only [h6, reduceDIte] at hok |-
        generalize (if _h : is_ = 1 then 2 else is_) = nis at hok |-
        by_cases h9 : png_checked_check_other_chunk_typed (png_checked_get_be32_typed buf (cur + 4))
            (png_checked_get_u8_typed buf (cur + 4)) cl flags ct bd ma1 nis pe ht < 0
        . simp only [h9, reduceDIte, hrc] at hok; omega
        have hmono : png_checked_check_other_chunk_typed (png_checked_get_be32_typed buf (cur + 4))
            (png_checked_get_u8_typed buf (cur + 4)) cl flags ct bd ma2 nis pe ht =
            png_checked_check_other_chunk_typed (png_checked_get_be32_typed buf (cur + 4))
            (png_checked_get_u8_typed buf (cur + 4)) cl flags ct bd ma1 nis pe ht := by
          revert h9; unfold png_checked_check_other_chunk_typed; simp only [dite_eq_ite]; grind
        rw [hmono]; simp only [h9, reduceDIte] at hok |-; exact ih _ _ _ _ _ _ hok
  unfold png_checked_scan_chunks_start_typed at hok |-
  split; rfl
  rename_i hb; simp only [hb, reduceDIte] at hok
  refine Exists.elim (show exists k : Nat, (end_ - p1) + 1 = (k : Int) from Exists.intro ((end_ - p1) + 1).toNat
    (by simp only [Bool.or_eq_true, decide_eq_true_eq] at hb; omega)) (fun k hk => ?_)
  have := key k p1 1 0 0 0 false; simp only [hk] at hok this |-; exact this hok
#print axioms png_scan_chunks_dos_cap_monotonicity

/-- Universal Theorem 14: IEEE 802.3 CRC-32 out-of-bounds `-1`, exact 8-bit GF(2) reflected
    basis constants for `0xEDB88320`, exact `"IEND"` and `""` CRC-32 vectors, and universal
    `check-chunk-frame` CRC-32 mismatch (`-5`) vs match / `FLAG-SKIP-CRC` acceptance. -/
theorem png_crc32_and_frame_mismatch_exact (buf : List Int) (pos clen cur end_ flags : Int) :
    (png_checked_check_span_typed (aU8VecLenTyped buf) pos clen = false ->
      png_checked_png_crc32_typed buf pos clen = -1) /\
    (png_checked_crc32_step_byte_typed 0 1 = 1996959894 /\
     png_checked_crc32_step_byte_typed 0 2 = 3993919788 /\
     png_checked_crc32_step_byte_typed 0 4 = 124634137 /\
     png_checked_crc32_step_byte_typed 0 8 = 249268274 /\
     png_checked_crc32_step_byte_typed 0 16 = 498536548 /\
     png_checked_crc32_step_byte_typed 0 32 = 997073096 /\
     png_checked_crc32_step_byte_typed 0 64 = 1994146192 /\
     png_checked_crc32_step_byte_typed 0 128 = 3988292384) /\
    png_checked_png_crc32_typed [] 0 0 = 0 /\
    png_checked_png_crc32_typed [73, 69, 78, 68] 0 4 = 2923585666 /\
    png_checked_crc32_iend_typed = 2923585666 /\
    (12 <= end_ - cur ->
     let flen := png_checked_get_be32_typed buf cur
     flen <= 2147483647 ->
     png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 4)) = true ->
     png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 5)) = true ->
     png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 6)) = true ->
     png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 7)) = true ->
     aFxAndInt (png_checked_get_u8_typed buf (cur + 6)) 32 = 0 ->
     flen <= (end_ - cur) - 12 ->
     (png_checked_png_crc_enabled_p_typed flags = true ->
      Ne (png_checked_png_crc32_typed buf (cur + 4) (4 + flen))
        (png_checked_get_be32_typed buf (cur + 8 + flen)) ->
      png_checked_check_chunk_frame_typed buf cur end_ flags = -5) /\
     ((png_checked_png_crc_enabled_p_typed flags = false \/
       png_checked_png_crc32_typed buf (cur + 4) (4 + flen) =
         png_checked_get_be32_typed buf (cur + 8 + flen)) ->
      png_checked_check_chunk_frame_typed buf cur end_ flags = flen)) := by
  refine And.intro (fun h => by simp only [png_checked_png_crc32_typed, h, Bool.not_false, reduceDIte])
    (And.intro (by decide) (And.intro (by decide +kernel) (And.intro (by decide +kernel) (And.intro
    (by decide +kernel) ?_))))
  unfold png_checked_check_chunk_frame_typed; dsimp only; simp only [dite_eq_ite]; grind
#print axioms png_crc32_and_frame_mismatch_exact

/-- Universal Theorem 15: post-IHDR chunk scanner rules (`scan-chunks-loop`) and first-chunk
    IHDR placement/length enforcement (`png-validate-into`): missing IEND at EOF (`-4`),
    non-empty IEND, missing IDAT, or zero-byte total IDAT payload (`idat-bytes <= 0`) -> `-8`,
    trailing bytes after IEND (`-12` vs `FLAG-ALLOW-TRAILING`), non-consecutive IDAT or indexed
    `ct = 3` without PLTE (`-8`), cumulative `max-idat-bytes` DoS cap (`-10`), and first chunk
    not `IHDR` or `len != 13` (`-6`). -/
theorem png_scan_chunks_iend_idat_and_trailing_rules
    (buf mt : List Int) (cur end_ flags ct bd mc mi ma chunks is_ ib pe rem : Int)
    (ht : Bool) (hrem : rem >= 0) :
    (cur >= end_ ->
      png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc mi ma
        chunks is_ ib pe ht mt rem hrem = png_checked_meta_fail_typed mt (-4)) /\
    (forall clen : Int, cur < end_ -> rem > 0 -> end_ - cur >= 12 -> chunks < mc -> 0 <= clen ->
      png_checked_check_chunk_frame_typed buf cur end_ flags = clen ->
      png_checked_get_be32_typed buf (cur + 4) = 1229278788 ->
      ((Ne clen 0 \/ is_ = 0 \/ ib <= 0) ->
        png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc mi ma
          chunks is_ ib pe ht mt rem hrem = png_checked_meta_fail_typed mt (-8)) /\
      (clen = 0 -> Ne is_ 0 -> 0 < ib -> png_checked_flag_set_p_typed flags 1 = false -> cur + 12 < end_ ->
        png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc mi ma
          chunks is_ ib pe ht mt rem hrem = png_checked_meta_fail_typed mt (-12)) /\
      (clen = 0 -> Ne is_ 0 -> 0 < ib -> (png_checked_flag_set_p_typed flags 1 = true \/ cur + 12 >= end_) ->
        png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc mi ma
          chunks is_ ib pe ht mt rem hrem =
          png_checked_meta_finish_typed mt (cur + 12) (chunks + 1) ib pe ht)) /\
    (forall clen : Int, cur < end_ -> rem > 0 -> end_ - cur >= 12 -> chunks < mc -> 0 <= clen ->
      png_checked_check_chunk_frame_typed buf cur end_ flags = clen ->
      png_checked_get_be32_typed buf (cur + 4) = 1229209940 ->
      ((is_ = 2 \/ (ct = 3 /\ pe = 0)) ->
        png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc mi ma
          chunks is_ ib pe ht mt rem hrem = png_checked_meta_fail_typed mt (-8)) /\
      (Ne is_ 2 -> Not (ct = 3 /\ pe = 0) -> clen > mi - ib ->
        png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc mi ma
          chunks is_ ib pe ht mt rem hrem = png_checked_meta_fail_typed mt (-10))) /\
    (forall (pos md mp mdb clen : Int),
      10 <= aI64VecLenTyped mt ->
      0 <= pos -> pos <= end_ -> end_ <= aU8VecLenTyped buf -> 0 <= flags -> flags <= 31 ->
      0 <= md -> 0 <= mp -> 0 <= mdb -> 1 <= mc -> 0 <= mi -> 0 <= ma ->
      png_checked_png_has_sig_p_typed buf pos end_ = true ->
      12 <= end_ - (pos + 8) -> 0 <= clen ->
      png_checked_check_chunk_frame_typed buf (pos + 8) end_ flags = clen ->
      (Ne (png_checked_get_be32_typed buf (pos + 12)) 1229472850 \/ Ne clen 13) ->
      png_checked_png_validate_into_typed buf pos end_ flags md mp mdb mc mi ma mt =
        png_checked_meta_fail_typed mt (-6)) := by
  refine And.intro (fun h => by rw [png_checked_scan_chunks_loop_typed, dite_eq_left h]) (And.intro
    (fun clen hlt hr h12 hc hcl hf htag => ?_) (And.intro (fun clen hlt hr h12 hc hcl hf htag => ?_)
    (fun pos md mp mdb clen hmt h0 h1 h2 hf0 hf1 hmd hmp hmdb hmc hmi hma hsig h12 hcl hf hbad => ?_)))
  . rw [png_checked_scan_chunks_loop_typed]
    simp only [show Not (cur >= end_) by omega, show Not (rem <= 0) by omega, show Not (end_ - cur < 12) by omega,
      show Not (chunks >= mc) by omega, hf, show Not (clen < 0) by omega, htag, reduceDIte, dite_eq_ite]; grind
  . rw [png_checked_scan_chunks_loop_typed]
    simp only [show Not (cur >= end_) by omega, show Not (rem <= 0) by omega, show Not (end_ - cur < 12) by omega,
      show Not (chunks >= mc) by omega, hf, show Not (clen < 0) by omega, htag, reduceDIte,
      show Not ((1229209940 : Int) = 1229278788) by decide, dite_eq_ite]; grind
  . have := alien_u8Len_nonneg buf
    have hc : Not ((if _h : (!(png_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_)) = true then true
        else if _h : (!(png_checked_png_flags_valid_p_typed flags)) = true then true else if _h : md < 0 then true
        else if _h : mp < 0 then true else if _h : mdb < 0 then true else if _h : mc < 0 then true
        else if _h : mi < 0 then true else decide (ma < 0)) = true) := by
      simp only [png_checked_check_bounds_typed, png_checked_png_flags_valid_p_typed]; grind
    unfold png_checked_png_validate_into_typed
    rw [dite_eq_right (by omega), dite_eq_right hc, dite_eq_right (by simp [hsig])]; dsimp only
    have hb6 : ((!(decide (png_checked_get_be32_typed buf (pos + 12) = 1229472850))) || (!(decide (clen = 13)))) =
        true := by simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; exact hbad
    rw [dite_eq_right (by omega), dite_eq_right (by omega), show pos + 8 + 4 = pos + 12 by omega, hf,
      dite_eq_right (by omega), dite_eq_left hb6]
#print axioms png_scan_chunks_iend_idat_and_trailing_rules

/-- Universal Theorem 16: scanner-state transition step theorem for the non-`IDAT`/non-`IEND`
    branch of `scan-chunks-loop` plus `meta[5]` interlace preservation in `meta-finish`:
    (1) Valid `PLTE` with `1 <= entries <= 256` (including valid 1-entry `PLTE` with `ores = 1`)
        updates `plte-entries` to `ores` while preserving `has-trns`;
    (2) Valid `tRNS` (`ores = 1024`) sets `has-trns = true`, and any subsequent ancillary chunk
        (`ores = 0`) keeps `has-trns = true` sticky (so `tRNS -> tEXt -> tRNS` and
        `tRNS -> tEXt -> PLTE` are universally rejected with `-8`);
    (3) `meta-finish` preserves `meta[5]` (`interlace`) written by `parse-ihdr-core` (so Adam7
        sets `meta[5] = 1`). -/
theorem png_scan_chunks_state_step_universal
    (buf mt : List Int) (cur end_ flags ct bd mc mi ma chunks is_ ib pe rem clen : Int)
    (ht : Bool) (hrem : rem >= 0) :
    (cur < end_ -> (hrp : rem > 0) -> end_ - cur >= 12 -> chunks < mc -> 0 <= clen ->
     png_checked_check_chunk_frame_typed buf cur end_ flags = clen ->
     let tag := png_checked_get_be32_typed buf (cur + 4)
     let t0 := png_checked_get_u8_typed buf (cur + 4)
     let nis := if is_ = 1 then 2 else is_
     let ores := png_checked_check_other_chunk_typed tag t0 clen flags ct bd ma nis pe ht
     Ne tag 1229278788 -> Ne tag 1229209940 -> 0 <= ores ->
     png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc mi ma
       chunks is_ ib pe ht mt rem hrem =
     png_checked_scan_chunks_loop_typed buf ((cur + 12) + clen) end_ flags ct bd mc mi ma
       (chunks + 1) nis ib
       (if 1 <= ores /\ ores <= 256 then ores else pe)
       (ores = 1024 \/ ht = true) mt (rem - 1) (by omega)) /\
    (10 <= aI64VecLenTyped mt ->
     forall (np ch idat_b plte_e : Int) (ht' : Bool),
      aI64VecRefTyped (png_checked_meta_finish_typed mt np ch idat_b plte_e ht') 5 =
        aI64VecRefTyped mt 5) := by
  refine And.intro (fun hlt hrp h12 hc hcl hf => ?_) (fun hmt np ch idat_b plte_e ht' => ?_)
  . dsimp only; intro h1 h2 hores; rw [png_checked_scan_chunks_loop_typed]
    simp only [show Not (cur >= end_) by omega, show Not (rem <= 0) by omega, show Not (end_ - cur < 12) by omega,
      show Not (chunks >= mc) by omega, hf, show Not (clen < 0) by omega, h1, h2, reduceDIte, dite_eq_ite]
    simp only [show Not (png_checked_check_other_chunk_typed (png_checked_get_be32_typed buf (cur + 4))
      (png_checked_get_u8_typed buf (cur + 4)) clen flags ct bd ma (if is_ = 1 then 2 else is_) pe ht < 0) by omega,
      reduceIte]
    congr 1 <;> simp
  . unfold png_checked_meta_finish_typed; rw [dite_eq_right (by omega)]
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
#print axioms png_scan_chunks_state_step_universal

/-- Universal Theorem 17: wrapper propagation (`png-validate`, `png-valid?`, `png-validate-checked`)
    directly from `png-validate-into` across arbitrary buffers and limits. -/
theorem png_validate_wrapper_propagation
    (buf : List Int) (pos end_ flags md mp mdb mc mi ma r : Int)
    (hrc : png_checked_png_meta_rc_typed
      (png_checked_png_validate_into_typed buf pos end_ flags md mp mdb mc mi ma
        png_checked_png_meta_new_typed) = r) :
    png_checked_png_validate_typed buf pos end_ flags md mp mdb mc mi ma = r /\
    png_checked_png_valid_p_typed buf pos end_ flags md mp mdb mc mi ma = decide (r > 0) /\
    png_checked_png_validate_checked_typed buf pos end_ flags md mp mdb mc mi ma =
      if r > 0 then ResultResult.result_ok r
      else ResultResult.result_err (png_checked_png_err_msg_typed r) := by
  have hv : png_checked_png_validate_typed buf pos end_ flags md mp mdb mc mi ma = r := hrc
  refine And.intro hv (And.intro (by simp only [png_checked_png_valid_p_typed, hv]) ?_)
  simp only [png_checked_png_validate_checked_typed, hv, dite_eq_ite]
#print axioms png_validate_wrapper_propagation

/-- Universal Theorem 18: minimal 1x1 RGBA8 encoder size (`73`), exact pre-check specification
    (`-1` bad channels/bounds, `-13` undersized `dst`, `73` ok), and universal `dst`-unchanged
    guarantee on every error (`-1` or `-13`) in `png-encode-1x1-rgba-into`. -/
theorem png_encode_1x1_rgba_error_leaves_dst_untouched
    (r g b a dst_len dst_off : Int) (dst : List Int) :
    png_checked_png_encode_1x1_rgba_size_typed = 73 /\
    ((r < 0 \/ r > 255 \/ g < 0 \/ g > 255 \/ b < 0 \/ b > 255 \/ a < 0 \/ a > 255 \/
      dst_len < 0 \/ dst_off < 0 \/ dst_off > dst_len) ->
      png_checked_png_encode_1x1_rgba_check_typed r g b a dst_len dst_off = -1) /\
    (0 <= r -> r <= 255 -> 0 <= g -> g <= 255 -> 0 <= b -> b <= 255 -> 0 <= a -> a <= 255 ->
     0 <= dst_len -> 0 <= dst_off -> dst_off <= dst_len -> dst_len - dst_off < 73 ->
      png_checked_png_encode_1x1_rgba_check_typed r g b a dst_len dst_off = -13) /\
    (0 <= r -> r <= 255 -> 0 <= g -> g <= 255 -> 0 <= b -> b <= 255 -> 0 <= a -> a <= 255 ->
     0 <= dst_len -> 0 <= dst_off -> dst_off <= dst_len -> 73 <= dst_len - dst_off ->
      png_checked_png_encode_1x1_rgba_check_typed r g b a dst_len dst_off = 73) /\
    (png_checked_png_encode_1x1_rgba_check_typed r g b a (aU8VecLenTyped dst) dst_off < 0 ->
      png_checked_png_encode_1x1_rgba_into_typed r g b a dst dst_off = dst) /\
    (aU8VecLenTyped dst - dst_off < 73 ->
      png_checked_png_encode_1x1_rgba_into_typed r g b a dst dst_off = dst) := by
  have := alien_u8Len_nonneg dst
  have hck : forall l : Int, l - dst_off < 73 -> png_checked_png_encode_1x1_rgba_check_typed r g b a l dst_off < 0 := by
    intro l hl; unfold png_checked_png_encode_1x1_rgba_check_typed; split <;> (try split) <;> omega
  unfold png_checked_png_encode_1x1_rgba_into_typed
  refine And.intro (by decide) (And.intro (fun h => ?_) (And.intro (fun h0 h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 => ?_)
    (And.intro (fun h0 h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 => ?_) (And.intro (fun h => ?_) (fun h => ?_)))))
  . unfold png_checked_png_encode_1x1_rgba_check_typed
    rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
  . unfold png_checked_png_encode_1x1_rgba_check_typed
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega), dite_eq_left h11]
  . unfold png_checked_png_encode_1x1_rgba_check_typed
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega), dite_eq_right (by omega)]
  . rw [dite_eq_left h]
  . rw [dite_eq_left (hck _ h)]
#print axioms png_encode_1x1_rgba_error_leaves_dst_untouched

/-! ## Section 4: Concrete End-to-End Witness Theorem (Theorem 19) -/

/-- Concrete Witness Theorem 19: minimal 1x1 RGBA8 encoder writes all 73 bytes cleanly over a
    `0xAA`-filled (`170`) buffer (including every `0x00`/`0xFF` byte, exact PNG signature, IHDR,
    IDAT zlib/DEFLATE/pixel/Adler-32, IEND, and IEEE CRC-32 values), preserves `0xAA` prefix
    canary bytes at `dst_off = 7`, AND passes `png-validate-into` end-to-end with exact 10-slot
    metadata `[73, 1, 1, 8, 6, 0, 5, 3, 16, 0]`. -/
theorem png_encode_1x1_rgba_roundtrip_and_0xAA_hygiene :
    let enc := png_checked_png_encode_1x1_rgba_into_typed 255 128 64 200 (List.replicate 73 170) 0
    let enc_off := png_checked_png_encode_1x1_rgba_into_typed 255 128 64 200 (List.replicate 80 170) 7
    let val_meta := png_checked_png_validate_into_typed enc 0 73 0 16 256 1024 16 1024 1024
                      png_checked_png_meta_new_typed
    enc.length = 73 /\
    png_checked_png_has_sig_p_typed enc 0 73 = true /\
    png_checked_get_u8_typed enc_off 0 = 170 /\
    png_checked_get_u8_typed enc_off 6 = 170 /\
    png_checked_png_has_sig_p_typed enc_off 7 80 = true /\
    val_meta = [73, 1, 1, 8, 6, 0, 5, 3, 16, 0] /\
    enc =
      [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21,
       196, 137, 0, 0, 0, 16, 73, 68, 65, 84, 120, 1, 1, 5, 0, 250, 255, 0, 255, 128, 64, 200, 6, 201, 2, 136, 7,
       148, 185, 164, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130] := by
  have henc : png_checked_png_encode_1x1_rgba_into_typed 255 128 64 200 (List.replicate 73 170) 0 =
      [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21,
       196, 137, 0, 0, 0, 16, 73, 68, 65, 84, 120, 1, 1, 5, 0, 250, 255, 0, 255, 128, 64, 200, 6, 201, 2, 136, 7,
       148, 185, 164, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130] := by decide +kernel
  dsimp only; rw [henc]; decide +kernel
#print axioms png_encode_1x1_rgba_roundtrip_and_0xAA_hygiene

/-! ## Section 5: Independent Universal Exact 7-Pass RFC 2083 Adam7 Specification -/

/-- Independent RFC 2083 Section 8.2 single-pass Adam7 decoded byte count:
    for pass starting at `(x0, y0)` with stride `(dx, dy)`, pass dimensions are
    `pw = ceil((w - x0) / dx)` (0 if `w <= x0`) and `ph = ceil((h - y0) / dy)` (0 if `h <= y0`);
    each non-empty pass has `ph` scanlines of `1 + ceil(pw * bpp / 8)` bytes. -/
def adam7PassBytes (w h bpp x0 dx y0 dy : Int) : Int :=
  let pw := if w <= x0 then 0 else (w - x0 + dx - 1) / dx
  let ph := if h <= y0 then 0 else (h - y0 + dy - 1) / dy
  if pw <= 0 \/ ph <= 0 then 0 else ph * (1 + (pw * bpp + 7) / 8)

/-- Independent RFC 2083 Section 8.2 total Adam7 decoded byte count across all 7 passes. -/
def adam7DecodedBytesSpec (w h bpp : Int) : Int :=
  adam7PassBytes w h bpp 0 8 0 8 +
  adam7PassBytes w h bpp 4 8 0 8 +
  adam7PassBytes w h bpp 0 4 4 8 +
  adam7PassBytes w h bpp 2 4 0 4 +
  adam7PassBytes w h bpp 0 2 2 4 +
  adam7PassBytes w h bpp 1 2 0 2 +
  adam7PassBytes w h bpp 0 1 1 2

private theorem add_adam7_pass_neg1 (w h bpp x0 dx y0 dy : Int) :
    png_checked_add_adam7_pass_typed (-1) w h bpp x0 dx y0 dy = -1 := by
  unfold png_checked_add_adam7_pass_typed; rfl

private theorem adam7_dim_eq (n x0 d : Int) (hd : 0 < d) :
    (if _h : n <= x0 then 0 else 1 + png_checked_div_pos_typed ((n - 1) - x0) d) =
    (if n <= x0 then 0 else (n - x0 + d - 1) / d) := by
  rw [dite_eq_ite]; split; rfl
  unfold png_checked_div_pos_typed; rw [dite_eq_right (by omega), alien_fdiv_pos_eq _ d (by omega),
    show n - x0 + d - 1 = (n - 1 - x0) + d by omega, Int.add_ediv_of_dvd_right (Int.dvd_refl d),
    Int.ediv_self (by omega)]; omega

private theorem adam7_pass_bytes_nonneg (w h bpp x0 dx y0 dy : Int) (hbpp : 1 <= bpp) :
    0 <= adam7PassBytes w h bpp x0 dx y0 dy := by
  unfold adam7PassBytes; dsimp only
  generalize (if w <= x0 then 0 else (w - x0 + dx - 1) / dx) = pw
  generalize (if h <= y0 then 0 else (h - y0 + dy - 1) / dy) = ph
  split; omega
  exact Int.mul_nonneg (by omega) (by have := Int.mul_pos (show 0 < pw by omega) (show 0 < bpp by omega); omega)

private theorem pass_decoded_bytes_eq_spec
    (w h bpp x0 dx y0 dy : Int) (hbpp : 1 <= bpp) (hdx : 0 < dx) (hdy : 0 < dy) :
    png_checked_pass_decoded_bytes_typed (if _h : w <= x0 then 0 else 1 + png_checked_div_pos_typed ((w - 1) - x0) dx)
      (if _h : h <= y0 then 0 else 1 + png_checked_div_pos_typed ((h - 1) - y0) dy) bpp =
      if adam7PassBytes w h bpp x0 dx y0 dy <= png_checked_max_fixnum_typed
      then adam7PassBytes w h bpp x0 dx y0 dy else -1 := by
  rw [adam7_dim_eq w x0 dx hdx, adam7_dim_eq h y0 dy hdy]; unfold adam7PassBytes; dsimp only
  generalize (if w <= x0 then 0 else (w - x0 + dx - 1) / dx) = pw
  generalize (if h <= y0 then 0 else (h - y0 + dy - 1) / dy) = ph
  unfold png_checked_pass_decoded_bytes_typed png_checked_div_pos_typed png_checked_max_fixnum_typed
  by_cases hempty : pw <= 0 \/ ph <= 0
  . rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hempty), ite_eq_left hempty]; decide
  . have hwb : 1 <= pw * bpp := Int.mul_pos (by omega) (by omega)
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hempty), ite_eq_right hempty]
    dsimp only; rw [alien_fdiv_pos_eq _ 8 (by omega)]
    simp only [show Not (1 + (pw * bpp + 7) / 8 <= 0) by omega, reduceDIte]
    rw [alien_fdiv_pos_eq _ _ (by omega)]
    have hiff := Int.le_ediv_iff_mul_le (show 0 < 1 + (pw * bpp + 7) / 8 by omega)
      (a := ph) (b := 1152921504606846975)
    by_cases hle : ph * (1 + (pw * bpp + 7) / 8) <= 1152921504606846975
    . rw [dite_eq_right (by omega), ite_eq_left hle]
    . rw [dite_eq_left (by omega), ite_eq_right hle]

private theorem add_adam7_pass_eq_spec
    (s w h bpp x0 dx y0 dy : Int) (hs : 0 <= s) (hbpp : 1 <= bpp) (hdx : 0 < dx) (hdy : 0 < dy) :
    png_checked_add_adam7_pass_typed
      (if s <= png_checked_max_fixnum_typed then s else -1) w h bpp x0 dx y0 dy =
    if s + adam7PassBytes w h bpp x0 dx y0 dy <= png_checked_max_fixnum_typed
    then s + adam7PassBytes w h bpp x0 dx y0 dy else -1 := by
  have hp0 := adam7_pass_bytes_nonneg w h bpp x0 dx y0 dy hbpp
  by_cases hsle : s <= png_checked_max_fixnum_typed
  . rw [ite_eq_left hsle]; unfold png_checked_add_adam7_pass_typed; rw [dite_eq_right (by omega)]; dsimp only
    rw [pass_decoded_bytes_eq_spec w h bpp x0 dx y0 dy hbpp hdx hdy]
    by_cases hp : adam7PassBytes w h bpp x0 dx y0 dy <= png_checked_max_fixnum_typed
    . rw [ite_eq_left hp]; by_cases hsum : s + adam7PassBytes w h bpp x0 dx y0 dy <= png_checked_max_fixnum_typed
      . rw [ite_eq_left hsum, dite_eq_right (by simp only [show Not (adam7PassBytes w h bpp x0 dx y0 dy < 0) by
          omega, reduceDIte, decide_eq_true_eq]; omega)]
      . rw [ite_eq_right hsum, dite_eq_left (by simp only [show Not (adam7PassBytes w h bpp x0 dx y0 dy < 0) by
          omega, reduceDIte, decide_eq_true_eq]; omega)]
    . rw [ite_eq_right hp, ite_eq_right (by omega), dite_eq_left (by simp)]
  . rw [ite_eq_right hsle, ite_eq_right (by omega)]; exact add_adam7_pass_neg1 w h bpp x0 dx y0 dy

private theorem adam7_spec_ge_two (w h bpp : Int) (hw : 1 <= w) (hh : 1 <= h) (hbpp : 1 <= bpp) :
    2 <= adam7DecodedBytesSpec w h bpp := by
  have := adam7_pass_bytes_nonneg w h bpp 4 8 0 8 hbpp; have := adam7_pass_bytes_nonneg w h bpp 0 4 4 8 hbpp
  have := adam7_pass_bytes_nonneg w h bpp 2 4 0 4 hbpp; have := adam7_pass_bytes_nonneg w h bpp 0 2 2 4 hbpp
  have := adam7_pass_bytes_nonneg w h bpp 1 2 0 2 hbpp; have := adam7_pass_bytes_nonneg w h bpp 0 1 1 2 hbpp
  have h1 : 2 <= adam7PassBytes w h bpp 0 8 0 8 := by
    unfold adam7PassBytes; dsimp only
    rw [ite_eq_right (by omega), ite_eq_right (by omega), ite_eq_right (by omega)]
    have hm : 1 <= ((w - 0 + 8 - 1) / 8) * bpp := Int.mul_pos (by omega) (by omega)
    have := Int.mul_le_mul (show 1 <= (h - 0 + 8 - 1) / 8 by omega)
      (show 2 <= 1 + (((w - 0 + 8 - 1) / 8) * bpp + 7) / 8 by omega) (by omega) (by omega)
    omega
  unfold adam7DecodedBytesSpec; omega

/-- Universal Theorem 20: exact equivalence between `png-decoded-bytes w h ct bd 1` and the
    independent mathematical 7-pass RFC 2083 Adam7 specification `adam7DecodedBytesSpec`
    for ALL valid `1 <= w <= 2147483647`, `1 <= h <= 2147483647`, and valid `(ct, bd)`
    (`bpp in {1, 2, 4, 8, 16, 24, 32, 48, 64}`), including exact 61-bit fixnum capping
    (`png_checked_max_fixnum_typed = 2^60 - 1`) and arbitrary caller `maxDec >= 1` cap
    (`min maxDec png_checked_max_fixnum_typed`). -/
theorem png_adam7_decoded_bytes_exact_spec
    (w h ct bd maxDec : Int)
    (hw1 : 1 <= w) (hw2 : w <= 2147483647)
    (hh1 : 1 <= h) (hh2 : h <= 2147483647)
    (hvalid : png_checked_png_ct_bd_valid_p_typed ct bd = true) :
    let bpp := png_checked_png_bpp_typed ct bd
    let spec := adam7DecodedBytesSpec w h bpp
    (bpp = 1 \/ bpp = 2 \/ bpp = 4 \/ bpp = 8 \/ bpp = 16 \/ bpp = 24 \/ bpp = 32 \/ bpp = 48 \/ bpp = 64) /\
    2 <= spec /\
    png_checked_png_decoded_bytes_typed w h ct bd 1 =
      (if spec <= png_checked_max_fixnum_typed then spec else -1) /\
    (1 <= maxDec ->
      let dec := png_checked_png_decoded_bytes_typed w h ct bd 1
      (if dec < 1 \/ dec > maxDec then -1 else dec) =
        (if spec <= min maxDec png_checked_max_fixnum_typed then spec else -1)) := by
  dsimp only
  have hb := (png_ct_bd_exhaustive_matrix_and_bpp ct bd).2.2.1 hvalid
  have hm := (png_ct_bd_exhaustive_matrix_and_bpp ct bd).1.mp hvalid
  have hspec := adam7_spec_ge_two w h (png_checked_png_bpp_typed ct bd) hw1 hh1 hb.1
  have hbpp1 := hb.1
  -- proved here, not in a lemma, so that a change to `png-decoded-bytes` fails this theorem itself
  have hexact : png_checked_png_decoded_bytes_typed w h ct bd 1 =
        (if adam7DecodedBytesSpec w h (png_checked_png_bpp_typed ct bd) <= png_checked_max_fixnum_typed
         then adam7DecodedBytesSpec w h (png_checked_png_bpp_typed ct bd) else -1) := by
    have hc : (decide (w < 1) || decide (w > 2147483647) || decide (h < 1) || decide (h > 2147483647) ||
        decide (png_checked_png_bpp_typed ct bd < 1)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold png_checked_png_decoded_bytes_typed; dsimp only
    simp only [hc, Bool.false_eq_true, Int.reduceEq, reduceDIte]
    have := adam7_pass_bytes_nonneg w h _ 0 8 0 8 hbpp1; have := adam7_pass_bytes_nonneg w h _ 4 8 0 8 hbpp1
    have := adam7_pass_bytes_nonneg w h _ 0 4 4 8 hbpp1; have := adam7_pass_bytes_nonneg w h _ 2 4 0 4 hbpp1
    have := adam7_pass_bytes_nonneg w h _ 0 2 2 4 hbpp1; have := adam7_pass_bytes_nonneg w h _ 1 2 0 2 hbpp1
    have h1 := add_adam7_pass_eq_spec 0 w h (png_checked_png_bpp_typed ct bd) 0 8 0 8 (by omega) hbpp1 (by omega)
      (by omega)
    rw [ite_eq_left (by decide)] at h1
    rw [h1, add_adam7_pass_eq_spec _ w h _ 4 8 0 8 (by omega) hbpp1 (by omega) (by omega),
      add_adam7_pass_eq_spec _ w h _ 0 4 4 8 (by omega) hbpp1 (by omega) (by omega),
      add_adam7_pass_eq_spec _ w h _ 2 4 0 4 (by omega) hbpp1 (by omega) (by omega),
      add_adam7_pass_eq_spec _ w h _ 0 2 2 4 (by omega) hbpp1 (by omega) (by omega),
      add_adam7_pass_eq_spec _ w h _ 1 2 0 2 (by omega) hbpp1 (by omega) (by omega),
      add_adam7_pass_eq_spec _ w h _ 0 1 1 2 (by omega) hbpp1 (by omega) (by omega)]
    unfold adam7DecodedBytesSpec; simp only [Int.zero_add]
  refine And.intro (by rw [hb.2.2]; grind) (And.intro hspec (And.intro hexact (fun hmd => ?_)))
  rw [hexact]; generalize adam7DecodedBytesSpec w h (png_checked_png_bpp_typed ct bd) = sp at hspec |-
  by_cases h1 : sp <= png_checked_max_fixnum_typed
  . rw [ite_eq_left h1]; by_cases h2 : sp <= maxDec
    . rw [ite_eq_right (by omega), ite_eq_left (Int.le_min.mpr (And.intro h2 h1))]
    . rw [ite_eq_left (by omega), ite_eq_right (fun h => h2 (Int.le_min.mp h).1)]
  . rw [ite_eq_right h1, ite_eq_left (by omega), ite_eq_right (fun h => h1 (Int.le_min.mp h).2)]
#print axioms png_adam7_decoded_bytes_exact_spec

end PngCheckedProof
