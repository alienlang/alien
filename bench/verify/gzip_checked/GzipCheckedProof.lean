-- @alien-proof: extracted
/-
  GzipCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, zero unverified axioms,
  pure typed extraction) formal proofs for `lib/gzip_checked.aln` (RFC 1952 Gzip + RFC 1950
  Zlib Container Framing Anti-CVE Validator, Branchless IEEE CRC-32, RFC 1950 Adler-32, and
  Stored-DEFLATE Canonical Encoders), extracted mechanically into `GzipCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import AlienTypedPrelude
import AlienSimp
import GzipCheckedExtracted

namespace GzipCheckedProof
open AlienPrelude AlienTypedPrelude AlienSimp GzipCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Private Vector, Arithmetic & Bitwise Helpers -/

private theorem put_i64_len (mt : List Int) (i v : Int) :
    aI64VecLenTyped (gzip_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold gzip_checked_put_i64_typed; split <;> simp only [alien_i64Len_set]

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 <= i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (gzip_checked_put_i64_typed mt i v) i = v := by
  unfold gzip_checked_put_i64_typed
  rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
  exact alien_i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 <= j) (hne : Not (j = i)) :
    aI64VecRefTyped (gzip_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold gzip_checked_put_i64_typed; split
  . rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact alien_i64Ref_set_ne mt i j v (by omega) hj hne
  . rfl

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (gzip_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold gzip_checked_meta_write_typed; split <;> simp only [put_i64_len]

private theorem meta_write_ref (mt : List Int) (hm : 10 <= aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 <= i) (hi1 : i < 10) :
    aI64VecRefTyped (gzip_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold gzip_checked_meta_write_typed
  rw [dite_eq_right (by omega)]
  have hc : i = 9 \/ i = 8 \/ i = 7 \/ i = 6 \/ i = 5 \/ i = 4 \/ i = 3 \/ i = 2 \/ i = 1 \/ i = 0 := by omega
  rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
  . repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]; rfl

private theorem meta_fail_rc_typed (mt : List Int) (e : Int) (hm : 10 <= aI64VecLenTyped mt) :
    gzip_checked_gzip_meta_rc_typed (gzip_checked_meta_fail_typed mt e) = e := by
  have hlen := meta_write_len mt e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)
  unfold gzip_checked_gzip_meta_rc_typed gzip_checked_get_i64_typed gzip_checked_meta_fail_typed
  rw [hlen, dite_eq_right (by omega), dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
  exact meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) 0 (by omega) (by omega)

private theorem get_u8_bounds (buf : List Int) (i : Int) :
    0 <= gzip_checked_get_u8_typed buf i /\ gzip_checked_get_u8_typed buf i <= 255 := by
  unfold gzip_checked_get_u8_typed; split
  . exact alien_u8Ref_bounds buf i
  . omega

private theorem get_le16_bounds (buf : List Int) (p : Int) :
    0 <= gzip_checked_get_le16_typed buf p /\ gzip_checked_get_le16_typed buf p <= 65535 := by
  have := get_u8_bounds buf p; have := get_u8_bounds buf (p + 1)
  unfold gzip_checked_get_le16_typed; omega

private theorem get_le32_bounds (buf : List Int) (p : Int) :
    0 <= gzip_checked_get_le32_typed buf p /\ gzip_checked_get_le32_typed buf p <= 4294967295 := by
  have := get_u8_bounds buf p; have := get_u8_bounds buf (p + 1)
  have := get_u8_bounds buf (p + 2); have := get_u8_bounds buf (p + 3)
  unfold gzip_checked_get_le32_typed; omega

private theorem get_be32_bounds (buf : List Int) (p : Int) :
    0 <= gzip_checked_get_be32_typed buf p /\ gzip_checked_get_be32_typed buf p <= 4294967295 := by
  have := get_u8_bounds buf p; have := get_u8_bounds buf (p + 1)
  have := get_u8_bounds buf (p + 2); have := get_u8_bounds buf (p + 3)
  unfold gzip_checked_get_be32_typed; omega

/-! ## Section 2: Universal Invariant & Anti-CVE Theorems (Theorems 1..20) -/

/-- Universal Theorem 1: exact `gzip-flags-valid?`, `flag-set?`, `check-bounds`, `check-span` specs
    and total bounds on `get-u8`, `get-le16`, `get-le32`, and `get-be32`. -/
theorem gzip_flags_bounds_and_word_ranges_universal
    (buf : List Int) (n pos end_ k i p flags bit : Int) :
    (gzip_checked_gzip_flags_valid_p_typed flags = true <-> 0 <= flags /\ flags <= 31) /\
    (Not (bit = 1) -> Not (bit = 2) -> Not (bit = 4) -> Not (bit = 8) -> Not (bit = 16) ->
      gzip_checked_flag_set_p_typed flags bit = false) /\
    (gzip_checked_check_bounds_typed n pos end_ = true <->
      0 <= n /\ 0 <= pos /\ pos <= end_ /\ end_ <= n) /\
    (gzip_checked_check_span_typed n pos k = true <->
      0 <= n /\ 0 <= pos /\ pos <= n /\ 0 <= k /\ k <= n - pos) /\
    (0 <= gzip_checked_get_u8_typed buf i /\ gzip_checked_get_u8_typed buf i <= 255) /\
    (0 <= gzip_checked_get_le16_typed buf p /\ gzip_checked_get_le16_typed buf p <= 65535) /\
    (0 <= gzip_checked_get_le32_typed buf p /\ gzip_checked_get_le32_typed buf p <= 4294967295) /\
    (0 <= gzip_checked_get_be32_typed buf p /\ gzip_checked_get_be32_typed buf p <= 4294967295) := by
  have := get_u8_bounds buf i; have := get_le16_bounds buf p
  have := get_le32_bounds buf p; have := get_be32_bounds buf p
  and_intros <;> try omega
  . simp only [gzip_checked_gzip_flags_valid_p_typed, Bool.and_eq_true, decide_eq_true_eq]
  . intro h1 h2 h4 h8 h16; unfold gzip_checked_flag_set_p_typed; simp only [h1, h2, h4, h8, h16, reduceDIte]
  all_goals simp only [gzip_checked_check_bounds_typed, gzip_checked_check_span_typed, Bool.and_eq_true,
    decide_eq_true_eq]; omega
#print axioms gzip_flags_bounds_and_word_ranges_universal

/-- Universal Theorem 2: undersized `mt` (`len < 10`) is returned untouched with `rc = -1`; full-size
    `mt` is overwritten independently of stale contents, clearing slots `1..9` to `-1` on errors. -/
theorem gzip_meta_undersized_and_reuse_hygiene_universal
    (mt : List Int) (err s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped gzip_checked_gzip_meta_new_typed = 10 /\
    gzip_checked_gzip_meta_rc_typed gzip_checked_gzip_meta_new_typed = -1 /\
    (aI64VecLenTyped mt < 10 ->
      gzip_checked_gzip_meta_rc_typed mt = -1 /\
      gzip_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 = mt /\
      gzip_checked_meta_fail_typed mt err = mt) /\
    (forall (buf : List Int) (pos end_ flags me ms : Int),
      aI64VecLenTyped mt < 10 ->
      gzip_checked_gzip_parse_header_into_typed buf pos end_ flags me ms mt = mt) /\
    (forall (buf : List Int) (pos end_ flags me ms mi mr : Int),
      aI64VecLenTyped mt < 10 ->
      gzip_checked_gzip_validate_single_into_typed buf pos end_ flags me ms mi mr mt = mt) /\
    (forall (buf : List Int) (pos end_ flags : Int),
      aI64VecLenTyped mt < 10 ->
      gzip_checked_zlib_validate_into_typed buf pos end_ flags mt = mt) /\
    aI64VecLenTyped (gzip_checked_meta_fail_typed mt err) = aI64VecLenTyped mt /\
    (10 <= aI64VecLenTyped mt ->
      gzip_checked_gzip_meta_rc_typed (gzip_checked_meta_fail_typed mt err) = err /\
      aI64VecRefTyped (gzip_checked_meta_fail_typed mt err) 0 = err /\
      (forall j : Int, 1 <= j -> j < 10 ->
        aI64VecRefTyped (gzip_checked_meta_fail_typed mt err) j = -1) /\
      (forall mt2 : List Int, 10 <= aI64VecLenTyped mt2 -> forall j : Int, 0 <= j -> j < 10 ->
        aI64VecRefTyped (gzip_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j =
        aI64VecRefTyped (gzip_checked_meta_write_typed mt2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j)) := by
  have hflen : aI64VecLenTyped (gzip_checked_meta_fail_typed mt err) = aI64VecLenTyped mt :=
    meta_write_len mt _ _ _ _ _ _ _ _ _ _
  and_intros
  . decide
  . decide
  . intro h; and_intros <;> simp only [gzip_checked_gzip_meta_rc_typed, gzip_checked_meta_write_typed,
      gzip_checked_meta_fail_typed, h, reduceDIte]
  . intro buf pos end_ flags me ms h; unfold gzip_checked_gzip_parse_header_into_typed; simp only [h, reduceDIte]
  . intro buf pos end_ flags me ms mi mr h
    unfold gzip_checked_gzip_validate_single_into_typed; simp only [h, reduceDIte]
  . intro buf pos end_ flags h; unfold gzip_checked_zlib_validate_into_typed; simp only [h, reduceDIte]
  . exact hflen
  . intro hge
    have href : forall j : Int, 0 <= j -> j < 10 ->
        aI64VecRefTyped (gzip_checked_meta_fail_typed mt err) j = if j = 0 then err else -1 := by
      intro j hj0 hj1; unfold gzip_checked_meta_fail_typed
      rw [meta_write_ref mt hge _ _ _ _ _ _ _ _ _ _ j hj0 hj1]; repeat (first | rfl | split)
    refine And.intro (meta_fail_rc_typed mt err hge) (And.intro (by simpa using href 0 (by omega) (by omega))
      (And.intro (fun j hj1 hj10 => by simpa [show Not (j = 0) by omega] using href j (by omega) hj10) ?_))
    intro mt2 hge2 j hj0 hj10
    rw [meta_write_ref mt hge _ _ _ _ _ _ _ _ _ _ j hj0 hj10, meta_write_ref mt2 hge2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
#print axioms gzip_meta_undersized_and_reuse_hygiene_universal

/-- Universal Theorem 3: invalid bounds/flags/caps reject with `-1`; truncation (`< 10 B` header /
    `< 18 B` member) or bad magic (`buf[pos] != 0x1F` or `buf[pos+1] != 0x8B`) reject with `-2`. -/
theorem gzip_header_and_single_invalid_args_and_magic_universal
    (buf mt : List Int) (pos end_ flags me ms mi mr : Int)
    (hmt : 10 <= aI64VecLenTyped mt) :
    ((pos < 0 \/ end_ < pos \/ end_ > aU8VecLenTyped buf \/ flags < 0 \/ flags > 31 \/
      me < 0 \/ ms < 0) ->
      gzip_checked_gzip_parse_header_into_typed buf pos end_ flags me ms mt =
        gzip_checked_meta_fail_typed mt (-1)) /\
    ((pos < 0 \/ end_ < pos \/ end_ > aU8VecLenTyped buf \/ flags < 0 \/ flags > 31 \/
      me < 0 \/ ms < 0 \/ mi < 0 \/ mr < 0) ->
      gzip_checked_gzip_validate_single_into_typed buf pos end_ flags me ms mi mr mt =
        gzip_checked_meta_fail_typed mt (-1)) /\
    (0 <= pos -> pos <= end_ -> end_ <= aU8VecLenTyped buf -> 0 <= flags -> flags <= 31 ->
     0 <= me -> 0 <= ms ->
     (end_ - pos < 10 \/
      Not (gzip_checked_get_u8_typed buf pos = 31) \/
      Not (gzip_checked_get_u8_typed buf (pos + 1) = 139)) ->
      gzip_checked_gzip_parse_header_into_typed buf pos end_ flags me ms mt =
        gzip_checked_meta_fail_typed mt (-2)) /\
    (0 <= pos -> pos <= end_ -> end_ <= aU8VecLenTyped buf -> 0 <= flags -> flags <= 31 ->
     0 <= me -> 0 <= ms -> 0 <= mi -> 0 <= mr ->
     (end_ - pos < 18 \/
      Not (gzip_checked_get_u8_typed buf pos = 31) \/
      Not (gzip_checked_get_u8_typed buf (pos + 1) = 139)) ->
      gzip_checked_gzip_validate_single_into_typed buf pos end_ flags me ms mi mr mt =
        gzip_checked_meta_fail_typed mt (-2)) := by
  have := alien_u8Len_nonneg buf; have hrc := fun e => meta_fail_rc_typed mt e hmt
  have h1 : Not (aI64VecLenTyped mt < 10) := by omega
  have hcb_iff : gzip_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true <->
      (0 <= pos /\ pos <= end_ /\ end_ <= aU8VecLenTyped buf) := by
    unfold gzip_checked_check_bounds_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have hfl_iff : gzip_checked_gzip_flags_valid_p_typed flags = true <-> (0 <= flags /\ flags <= 31) := by
    unfold gzip_checked_gzip_flags_valid_p_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]
  refine And.intro ?_ (And.intro ?_ (And.intro ?_ ?_))
  . intro h
    unfold gzip_checked_gzip_parse_header_into_typed; simp only [h1, dite_false]
    have hbad : (if _h : (!(gzip_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_)) = true then true
      else if _h : (!(gzip_checked_gzip_flags_valid_p_typed flags)) = true then true
      else if _h : me < 0 then true else decide (ms < 0)) = true := by
      by_cases hb : gzip_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true
      . simp only [hb, Bool.not_true, Bool.false_eq_true, dite_false]
        by_cases hf : gzip_checked_gzip_flags_valid_p_typed flags = true
        . simp only [hf, Bool.not_true, Bool.false_eq_true, dite_false]
          by_cases hme : me < 0
          . simp only [hme, dite_true]
          . simp only [hme, dite_false, decide_eq_true_eq]; have := hcb_iff.mp hb; have := hfl_iff.mp hf; omega
        . simp only [Bool.eq_false_iff.mpr hf, Bool.not_false, dite_true]
      . simp only [Bool.eq_false_iff.mpr hb, Bool.not_false, dite_true]
    simp only [hbad, dite_true]
  . intro h
    unfold gzip_checked_gzip_validate_single_into_typed; simp only [h1, dite_false]
    have hbad : (if _h : (!(gzip_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_)) = true then true
      else if _h : (!(gzip_checked_gzip_flags_valid_p_typed flags)) = true then true
      else if _h : me < 0 then true else if _h : ms < 0 then true
      else if _h : mi < 0 then true else decide (mr < 0)) = true := by
      by_cases hb : gzip_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true
      . simp only [hb, Bool.not_true, Bool.false_eq_true, dite_false]
        by_cases hf : gzip_checked_gzip_flags_valid_p_typed flags = true
        . simp only [hf, Bool.not_true, Bool.false_eq_true, dite_false]
          by_cases hme : me < 0
          . simp only [hme, dite_true]
          . simp only [hme, dite_false]
            by_cases hms : ms < 0
            . simp only [hms, dite_true]
            . simp only [hms, dite_false]
              by_cases hmi : mi < 0
              . simp only [hmi, dite_true]
              . simp only [hmi, dite_false, decide_eq_true_eq]; have := hcb_iff.mp hb; have := hfl_iff.mp hf; omega
        . simp only [Bool.eq_false_iff.mpr hf, Bool.not_false, dite_true]
      . simp only [Bool.eq_false_iff.mpr hb, Bool.not_false, dite_true]
    simp only [hbad, dite_true]
  . intro hpos hend hlen hfl0 hfl1 hme hms hbad
    have hb : gzip_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true :=
      hcb_iff.mpr (And.intro hpos (And.intro hend hlen))
    have hf : gzip_checked_gzip_flags_valid_p_typed flags = true := hfl_iff.mpr (And.intro hfl0 hfl1)
    unfold gzip_checked_gzip_parse_header_into_typed
    simp only [h1, hb, hf, Bool.not_true, Bool.false_eq_true, dite_false,
      show Not (me < 0) by omega, show Not (ms < 0) by omega, decide_eq_true_eq]
    by_cases hlt : end_ - pos < 10
    . simp only [hlt, dite_true]
    . simp only [hlt, dite_false]; unfold gzip_checked_parse_gzip_header_core_typed; dsimp only
      have hmag : ((!(decide (gzip_checked_get_u8_typed buf pos = 31))) || (!(decide (gzip_checked_get_u8_typed buf (pos + 1) = 139)))) = true := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]
        rcases hbad with hlt' | hid1 | hid2
        . omega
        . exact Or.inl hid1
        . exact Or.inr hid2
      simp only [hmag, dite_true]
  . intro hpos hend hlen hfl0 hfl1 hme hms hmi hmr hbad
    have hb : gzip_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true :=
      hcb_iff.mpr (And.intro hpos (And.intro hend hlen))
    have hf : gzip_checked_gzip_flags_valid_p_typed flags = true := hfl_iff.mpr (And.intro hfl0 hfl1)
    unfold gzip_checked_gzip_validate_single_into_typed
    simp only [h1, hb, hf, Bool.not_true, Bool.false_eq_true, dite_false,
      show Not (me < 0) by omega, show Not (ms < 0) by omega,
      show Not (mi < 0) by omega, show Not (mr < 0) by omega, decide_eq_true_eq]
    by_cases hlt : end_ - pos < 18
    . simp only [hlt, dite_true]
    . simp only [hlt, dite_false]
      have hcore : gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt = gzip_checked_meta_fail_typed mt (-2) := by
        unfold gzip_checked_parse_gzip_header_core_typed; dsimp only
        have hmag : ((!(decide (gzip_checked_get_u8_typed buf pos = 31))) || (!(decide (gzip_checked_get_u8_typed buf (pos + 1) = 139)))) = true := by
          simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]
          rcases hbad with hlt' | hid1 | hid2
          . omega
          . exact Or.inl hid1
          . exact Or.inr hid2
        simp only [hmag, dite_true]
      rw [hcore, hrc (-2)]; simp only [show ((-2 : Int) < 0) by omega, dite_true]
#print axioms gzip_header_and_single_invalid_args_and_magic_universal

/-- Universal Theorem 4: `CM != 8` fails closed with `-3`, reserved `FLG & 0xE0 != 0` with `-4`, and
    under `FLAG-STRICT-XFL` any `XFL not in {0, 2, 4}` with `-4`. -/
theorem gzip_cm_reserved_flg_and_strict_xfl_universal
    (buf mt : List Int) (pos end_ flags me ms : Int)
    (hid1 : gzip_checked_get_u8_typed buf pos = 31)
    (hid2 : gzip_checked_get_u8_typed buf (pos + 1) = 139) :
    (Not (gzip_checked_get_u8_typed buf (pos + 2) = 8) ->
      gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt =
        gzip_checked_meta_fail_typed mt (-3)) /\
    (gzip_checked_get_u8_typed buf (pos + 2) = 8 ->
     Not (aFxAndInt (gzip_checked_get_u8_typed buf (pos + 3)) 224 = 0) ->
      gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt =
        gzip_checked_meta_fail_typed mt (-4)) /\
    (gzip_checked_get_u8_typed buf (pos + 2) = 8 ->
     aFxAndInt (gzip_checked_get_u8_typed buf (pos + 3)) 224 = 0 ->
     gzip_checked_flag_set_p_typed flags 2 = true ->
     Not (gzip_checked_get_u8_typed buf (pos + 8) = 0) ->
     Not (gzip_checked_get_u8_typed buf (pos + 8) = 2) ->
     Not (gzip_checked_get_u8_typed buf (pos + 8) = 4) ->
      gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt =
        gzip_checked_meta_fail_typed mt (-4)) := by
  unfold gzip_checked_parse_gzip_header_core_typed; grind
#print axioms gzip_cm_reserved_flg_and_strict_xfl_universal

/-- Universal Theorem 5: `FEXTRA` is skipped when `flg & 4 == 0` and rejected with `-5` on XLEN
    truncation/cap/overrun or a dangling/truncated RFC 1952 subfield `(SI1, SI2, LEN)` TLV. -/
theorem gzip_fextra_xlen_cap_and_subfield_tlv_universal
    (buf : List Int) (p end_ flg flags me cur extra_end rem : Int) (hrem : rem >= 0) :
    (aFxAndInt flg 4 = 0 ->
      gzip_checked_parse_fextra_typed buf p end_ flg flags me = p) /\
    (Not (aFxAndInt flg 4 = 0) ->
      (end_ - p < 2 \/
       gzip_checked_get_le16_typed buf p > me \/
       gzip_checked_get_le16_typed buf p > end_ - (p + 2)) ->
      gzip_checked_parse_fextra_typed buf p end_ flg flags me = -5) /\
    (cur = extra_end ->
      gzip_checked_scan_fextra_subfields_typed buf cur extra_end rem hrem = extra_end) /\
    (Not (cur = extra_end) ->
      (rem <= 0 \/ extra_end - cur < 4 \/
       gzip_checked_get_u8_typed buf (cur + 1) = 0 \/
       gzip_checked_get_le16_typed buf (cur + 2) > (extra_end - cur) - 4) ->
      gzip_checked_scan_fextra_subfields_typed buf cur extra_end rem hrem = -5) := by
  and_intros <;> intros <;>
    (first | simp only [gzip_checked_parse_fextra_typed] | (rw [gzip_checked_scan_fextra_subfields_typed]; dsimp only))
  all_goals repeat' (first | omega | with_reducible rfl | (simp only [Bool.and_eq_true, Bool.or_eq_true,
      Bool.not_eq_true', Bool.and_eq_false_iff, Bool.or_eq_false_iff, decide_eq_true_eq, decide_eq_false_iff_not,
      Decidable.not_not, Bool.true_and, Bool.false_and, Bool.false_eq_true, Bool.true_eq_false, Bool.not_true,
      Bool.not_false, Bool.and_true, Bool.and_false, true_and, false_and, or_false,
      eq_self_iff_true] at * <;> omega) | split)
#print axioms gzip_fextra_xlen_cap_and_subfield_tlv_universal

/-- Universal Theorem 6: `FNAME` is skipped when `flg & 8 == 0`, advances to `cur + 1` on NUL, and
    is rejected with `-6` on missing NUL, length cap, control bytes, or `FLAG-SAFE-FNAME` traversal. -/
theorem gzip_fname_control_nul_cap_and_traversal_universal
    (buf : List Int) (p cur end_ flg flags flen ms prev rem : Int) (safe : Bool) (hrem : rem >= 0) :
    (aFxAndInt flg 8 = 0 ->
      gzip_checked_parse_fname_typed buf p end_ flg flags ms = p) /\
    (Not (aFxAndInt flg 8 = 0) -> p >= end_ ->
      gzip_checked_parse_fname_typed buf p end_ flg flags ms = -6) /\
    ((cur >= end_ \/ rem <= 0) ->
      gzip_checked_scan_fname_loop_typed buf cur end_ flen ms safe prev rem hrem = -6) /\
    (cur < end_ -> rem > 0 -> gzip_checked_get_u8_typed buf cur = 0 ->
      gzip_checked_scan_fname_loop_typed buf cur end_ flen ms safe prev rem hrem = cur + 1) /\
    (cur < end_ -> rem > 0 -> Not (gzip_checked_get_u8_typed buf cur = 0) ->
      (flen >= ms \/
       gzip_checked_get_u8_typed buf cur < 32 \/
       gzip_checked_get_u8_typed buf cur = 127 \/
       (safe = true /\
        (gzip_checked_get_u8_typed buf cur = 47 \/
         gzip_checked_get_u8_typed buf cur = 92 \/
         gzip_checked_get_u8_typed buf cur = 58 \/
         (gzip_checked_get_u8_typed buf cur = 46 /\ prev = 46) \/
         (gzip_checked_get_u8_typed buf cur >= 128 /\ gzip_checked_get_u8_typed buf cur <= 159)))) ->
      gzip_checked_scan_fname_loop_typed buf cur end_ flen ms safe prev rem hrem = -6) := by
  and_intros <;> intros <;>
    (first | simp only [gzip_checked_parse_fname_typed] | (rw [gzip_checked_scan_fname_loop_typed]; dsimp only))
  all_goals cases safe
  all_goals repeat' (first | omega | with_reducible rfl | (simp only [Bool.and_eq_true, Bool.or_eq_true,
      Bool.not_eq_true', Bool.and_eq_false_iff, Bool.or_eq_false_iff, decide_eq_true_eq, decide_eq_false_iff_not,
      Decidable.not_not, Bool.true_and, Bool.false_and, Bool.false_eq_true, Bool.true_eq_false, Bool.not_true,
      Bool.not_false, Bool.and_true, Bool.and_false, true_and, false_and, or_false,
      eq_self_iff_true] at * <;> omega) | split)
#print axioms gzip_fname_control_nul_cap_and_traversal_universal

/-- Universal Theorem 7: `FCOMMENT` is skipped when `flg & 16 == 0`, advances to `cur + 1` on NUL,
    and is rejected with `-7` on missing NUL or length `> max-str`. -/
theorem gzip_fcomment_missing_nul_and_cap_universal
    (buf : List Int) (p cur end_ flg clen ms rem : Int) (hrem : rem >= 0) :
    (aFxAndInt flg 16 = 0 ->
      gzip_checked_parse_fcomment_typed buf p end_ flg ms = p) /\
    (Not (aFxAndInt flg 16 = 0) -> p >= end_ ->
      gzip_checked_parse_fcomment_typed buf p end_ flg ms = -7) /\
    ((cur >= end_ \/ rem <= 0) ->
      gzip_checked_scan_fcomment_loop_typed buf cur end_ clen ms rem hrem = -7) /\
    (cur < end_ -> rem > 0 -> gzip_checked_get_u8_typed buf cur = 0 ->
      gzip_checked_scan_fcomment_loop_typed buf cur end_ clen ms rem hrem = cur + 1) /\
    (cur < end_ -> rem > 0 -> Not (gzip_checked_get_u8_typed buf cur = 0) -> clen >= ms ->
      gzip_checked_scan_fcomment_loop_typed buf cur end_ clen ms rem hrem = -7) := by
  unfold gzip_checked_parse_fcomment_typed; rw [gzip_checked_scan_fcomment_loop_typed]; dsimp only; grind
#print axioms gzip_fcomment_missing_nul_and_cap_universal

/-- Universal Theorem 8: `FHCRC` truncation/mismatch (`-8`) and exact low-half match (`p + 2`),
    `gzip-crc32` invalid (`-1`) / empty (`0`) spans, and the exact 1-step `crc32-loop` recurrence. -/
theorem gzip_fhcrc_trunc_mismatch_and_crc32_step_universal
    (buf : List Int) (pos p end_ flg i c rem : Int) (hrem : rem >= 0) :
    (aFxAndInt flg 2 = 0 ->
      gzip_checked_parse_fhcrc_typed buf pos p end_ flg = p) /\
    (Not (aFxAndInt flg 2 = 0) -> end_ - p < 2 ->
      gzip_checked_parse_fhcrc_typed buf pos p end_ flg = -8) /\
    (Not (aFxAndInt flg 2 = 0) -> end_ - p >= 2 ->
      gzip_checked_parse_fhcrc_typed buf pos p end_ flg =
        if aFxAndInt (gzip_checked_gzip_crc32_typed buf pos (p - pos)) 65535 =
           gzip_checked_get_le16_typed buf p
        then p + 2 else -8) /\
    (gzip_checked_check_span_typed (aU8VecLenTyped buf) pos rem = false ->
      gzip_checked_gzip_crc32_typed buf pos rem = -1) /\
    (0 <= pos -> pos <= aU8VecLenTyped buf ->
      gzip_checked_gzip_crc32_typed buf pos 0 = 0) /\
    (i < end_ -> forall (hr : rem > 0),
      gzip_checked_crc32_loop_typed buf i end_ c rem hrem =
        gzip_checked_crc32_loop_typed buf (i + 1) end_
          (gzip_checked_crc32_step_byte_typed c (gzip_checked_get_u8_typed buf i))
          (rem - 1) (by omega)) /\
    (gzip_checked_crc32_step_byte_typed c i = gzip_checked_crc32_step_byte_int c i) := by
  have := alien_u8Len_nonneg buf
  and_intros <;> try intros
  rotate_left 4
  . simp only [gzip_checked_gzip_crc32_typed]
    rw [dite_eq_right (by simp only [gzip_checked_check_span_typed, Bool.and_eq_true, decide_eq_true_eq,
      Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega), gzip_checked_crc32_loop_typed,
      dite_eq_left (by omega)]; decide
  . rw [gzip_checked_crc32_loop_typed.eq_1 buf i]
    simp only [dite_eq_right (show Not (i >= end_) by omega), dite_eq_right (show Not (rem <= 0) by omega)]
  . rfl
  all_goals unfold gzip_checked_parse_fhcrc_typed gzip_checked_gzip_crc32_typed gzip_checked_check_span_typed at *
  all_goals grind
#print axioms gzip_fhcrc_trunc_mismatch_and_crc32_step_universal

/-- Universal Theorem 9: DEFLATE framing rejects short spans, `BTYPE = 3`, malformed or overlong stored
    blocks, and bad `BFINAL` trailing with `-9`; returns `0` for compressed blocks, exact `5 + LEN` for
    a final stored block, and advances the chain scanners by `5 + LEN` past a nonfinal stored block. -/
theorem gzip_deflate_framing_short_btype3_stored_and_trailing_universal
    (buf : List Int) (hdr_end avail flags : Int) :
    (avail < 2 ->
      gzip_checked_check_deflate_framing_typed buf hdr_end avail flags = -9) /\
    (avail >= 2 -> aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 6 = 6 ->
      gzip_checked_check_deflate_framing_typed buf hdr_end avail flags = -9) /\
    (0 <= hdr_end -> avail >= 2 -> aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 6 = 0 ->
      (avail < 5 \/
       Not (gzip_checked_get_le16_typed buf (hdr_end + 1) +
         gzip_checked_get_le16_typed buf (hdr_end + 3) = 65535) \/
       5 + gzip_checked_get_le16_typed buf (hdr_end + 1) > avail \/
       (aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 1 = 1 /\
        5 + gzip_checked_get_le16_typed buf (hdr_end + 1) < avail /\
        gzip_checked_flag_set_p_typed flags 1 = false) \/
       (Not (aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 1 = 1) /\
        5 + gzip_checked_get_le16_typed buf (hdr_end + 1) >= avail)) ->
      gzip_checked_check_deflate_framing_typed buf hdr_end avail flags = -9) /\
    (avail >= 2 -> Not (aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 6 = 6) ->
     Not (aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 6 = 0) ->
      gzip_checked_check_deflate_framing_typed buf hdr_end avail flags = 0) /\
    (0 <= hdr_end -> avail >= 5 ->
      aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 6 = 0 ->
      aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 1 = 1 ->
      gzip_checked_get_le16_typed buf (hdr_end + 1) +
        gzip_checked_get_le16_typed buf (hdr_end + 3) = 65535 ->
      5 + gzip_checked_get_le16_typed buf (hdr_end + 1) <= avail ->
      (5 + gzip_checked_get_le16_typed buf (hdr_end + 1) = avail \/
        gzip_checked_flag_set_p_typed flags 1 = true) ->
      gzip_checked_check_deflate_framing_typed buf hdr_end avail flags =
        5 + gzip_checked_get_le16_typed buf (hdr_end + 1)) /\
    (0 <= hdr_end -> forall (h5 : avail >= 5),
      aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 6 = 0 ->
      Not (aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 1 = 1) ->
      gzip_checked_get_le16_typed buf (hdr_end + 1) +
        gzip_checked_get_le16_typed buf (hdr_end + 3) = 65535 ->
      5 + gzip_checked_get_le16_typed buf (hdr_end + 1) < avail ->
      gzip_checked_check_deflate_framing_typed buf hdr_end avail flags =
        gzip_checked_scan_deflate_chain_typed buf hdr_end
          ((hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1))
          (hdr_end + avail) (gzip_checked_flag_set_p_typed flags 1) (avail - 1) (by omega) /\
      forall (acc rem : Int) (hrem : 1 <= rem),
        gzip_checked_stored_chain_uncomp_len_typed buf hdr_end (hdr_end + avail) acc rem (by omega) =
        gzip_checked_stored_chain_uncomp_len_typed buf
          ((hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1))
          (hdr_end + avail) (acc + gzip_checked_get_le16_typed buf (hdr_end + 1))
          (rem - 1) (by omega)) := by
  have hb := (get_le16_bounds buf (hdr_end + 1)).1
  and_intros <;> intros
  rotate_right
  . refine And.intro ?_ (fun acc rem hrem => ?_)
    . simp only [gzip_checked_check_deflate_framing_typed, dite_eq_right (show Not (avail < 2) by omega)]
      rw [gzip_checked_scan_deflate_chain_typed.eq_1 buf hdr_end hdr_end]; dsimp only
      generalize hn : gzip_checked_deflate_block_next_typed buf hdr_end (hdr_end + avail) = n
      unfold gzip_checked_deflate_block_next_typed at hn; dsimp only at hn
      repeat' (first | omega | with_reducible rfl | (simp only [Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true',
          Bool.and_eq_false_iff, Bool.or_eq_false_iff, decide_eq_true_eq, decide_eq_false_iff_not, Decidable.not_not,
          Bool.true_and, Bool.false_and, Bool.false_eq_true, Bool.true_eq_false, Bool.not_true, Bool.not_false,
          Bool.and_true, Bool.and_false, true_and, false_and, or_false,
          eq_self_iff_true] at * <;> omega) | split | split at hn)
      all_goals (subst hn; rfl)
    . rw [gzip_checked_stored_chain_uncomp_len_typed.eq_1 buf hdr_end]; dsimp only
      repeat' (first | omega | with_reducible rfl | (simp only [Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true',
          Bool.and_eq_false_iff, Bool.or_eq_false_iff, decide_eq_true_eq, decide_eq_false_iff_not, Decidable.not_not,
          Bool.true_and, Bool.false_and, Bool.false_eq_true, Bool.true_eq_false, Bool.not_true, Bool.not_false,
          Bool.and_true, Bool.and_false, true_and, false_and, or_false, eq_self_iff_true] at * <;> omega) | split)
  all_goals (simp only [gzip_checked_check_deflate_framing_typed]; split)
  all_goals (try (rw [gzip_checked_scan_deflate_chain_typed]; dsimp only))
  all_goals (try generalize hn : gzip_checked_deflate_block_next_typed buf hdr_end (hdr_end + avail) = n)
  all_goals (try (unfold gzip_checked_deflate_block_next_typed at hn; dsimp only at hn))
  all_goals (try simp only [gzip_checked_flag_set_p_typed, dite_true] at *)
  all_goals repeat' (first | omega | with_reducible rfl | (simp only [Bool.and_eq_true, Bool.or_eq_true,
      Bool.not_eq_true', Bool.and_eq_false_iff, Bool.or_eq_false_iff, decide_eq_true_eq, decide_eq_false_iff_not,
      Decidable.not_not, Bool.true_and, Bool.false_and, Bool.false_eq_true, Bool.true_eq_false, Bool.not_true,
      Bool.not_false, Bool.and_true, Bool.and_false, true_and, false_and, or_false,
      eq_self_iff_true] at * <;> omega) | split | split at hn)
#print axioms gzip_deflate_framing_short_btype3_stored_and_trailing_universal

/-- Universal Theorem 10: the 61-bit overflow-safe bomb guard (`ratio-exceeded?` via `div-pos`) is
    exactly `isize > dlen * max_ratio` for all `isize >= 0`, `dlen >= 1`, `max_ratio >= 0`. -/
theorem gzip_decompression_bomb_ratio_overflow_safe_universal
    (isize dlen max_ratio : Int)
    (hi : 0 <= isize) (hd : 1 <= dlen) (hmr : 0 <= max_ratio) :
    (gzip_checked_ratio_exceeded_p_typed isize dlen max_ratio = true <->
      isize > dlen * max_ratio) /\
    (gzip_checked_div_pos_typed isize 0 = 0) := by
  refine And.intro ?_ (by simp only [gzip_checked_div_pos_typed, dite_eq_left (show (0 : Int) <= 0 by omega)])
  simp only [gzip_checked_ratio_exceeded_p_typed, gzip_checked_div_pos_typed, Bool.or_eq_true, Bool.and_eq_true,
    dite_eq_right (show Not (dlen <= 0) by omega), alien_fdiv_pos_eq isize dlen (by omega), decide_eq_true_eq]
  have h1 := Int.emod_nonneg isize (show Not (dlen = 0) by omega)
  have h2 := Int.emod_lt_of_pos isize (show 0 < dlen by omega)
  have h3 := Int.emod_add_mul_ediv isize dlen; rw [Int.mul_comm (isize / dlen) dlen]
  constructor
  . intro h; rcases h with h | h
    . have := Int.mul_le_mul_of_nonneg_left (show max_ratio + 1 <= isize / dlen by omega) (show 0 <= dlen by omega)
      rw [Int.mul_add, Int.mul_one] at this; omega
    . rw [h.1] at h3 h; omega
  . intro h; by_cases hq : isize / dlen > max_ratio
    . exact Or.inl hq
    . by_cases he : isize / dlen = max_ratio
      . exact Or.inr (And.intro he (by rw [he]; rw [he] at h3; omega))
      . have := Int.mul_le_mul_of_nonneg_left (show isize / dlen + 1 <= max_ratio by omega) (show 0 <= dlen by omega)
        rw [Int.mul_add, Int.mul_one] at this; omega
#print axioms gzip_decompression_bomb_ratio_overflow_safe_universal

/-- Universal Theorem 11: `zlib-validate-into` rejects invalid bounds/flags with `-1`, truncation
    (`< 8 B`) with `-2`, and `CM != 8` or `CINFO > 7` with `-3`. -/
theorem zlib_invalid_args_trunc_cm_cinfo_universal
    (buf mt : List Int) (pos end_ flags : Int)
    (hmt : 10 <= aI64VecLenTyped mt) :
    ((pos < 0 \/ end_ < pos \/ end_ > aU8VecLenTyped buf \/ flags < 0 \/ flags > 31) ->
      gzip_checked_zlib_validate_into_typed buf pos end_ flags mt =
        gzip_checked_meta_fail_typed mt (-1)) /\
    (0 <= pos -> pos <= end_ -> end_ <= aU8VecLenTyped buf -> 0 <= flags -> flags <= 31 ->
     end_ - pos < 8 ->
      gzip_checked_zlib_validate_into_typed buf pos end_ flags mt =
        gzip_checked_meta_fail_typed mt (-2)) /\
    (0 <= pos -> pos <= end_ -> end_ <= aU8VecLenTyped buf -> 0 <= flags -> flags <= 31 ->
     end_ - pos >= 8 ->
     (Not (aFxAndInt (gzip_checked_get_u8_typed buf pos) 15 = 8) \/
      aFxShrInt (gzip_checked_get_u8_typed buf pos) 4 > 7) ->
      gzip_checked_zlib_validate_into_typed buf pos end_ flags mt =
        gzip_checked_meta_fail_typed mt (-3)) := by
  have := alien_u8Len_nonneg buf
  unfold gzip_checked_zlib_validate_into_typed gzip_checked_check_bounds_typed gzip_checked_gzip_flags_valid_p_typed
  dsimp only; grind
#print axioms zlib_invalid_args_trunc_cm_cinfo_universal

/-- Universal Theorem 12: exact RFC 1950 FCHECK mod-31 (`-4`), `FDICT` rejection without
    `FLAG-ALLOW-FDICT` (`-11`), and `< 12 B` truncation when `FDICT` is allowed (`-2`). -/
theorem zlib_fcheck_mod31_and_fdict_policy_universal
    (buf mt : List Int) (pos end_ flags : Int)
    (hmt : 10 <= aI64VecLenTyped mt)
    (hp : 0 <= pos) (hpe : pos <= end_) (he : end_ <= aU8VecLenTyped buf)
    (hf0 : 0 <= flags) (hf1 : flags <= 31) (hge8 : end_ - pos >= 8)
    (hcm : aFxAndInt (gzip_checked_get_u8_typed buf pos) 15 = 8)
    (hcinfo : aFxShrInt (gzip_checked_get_u8_typed buf pos) 4 <= 7) :
    let cmf := gzip_checked_get_u8_typed buf pos
    let flg := gzip_checked_get_u8_typed buf (pos + 1)
    (Not (Int.fmod (cmf * 256 + flg) 31 = 0) ->
      gzip_checked_zlib_validate_into_typed buf pos end_ flags mt =
        gzip_checked_meta_fail_typed mt (-4)) /\
    (Int.fmod (cmf * 256 + flg) 31 = 0 ->
     Not (aFxAndInt flg 32 = 0) ->
     gzip_checked_flag_set_p_typed flags 16 = false ->
      gzip_checked_zlib_validate_into_typed buf pos end_ flags mt =
        gzip_checked_meta_fail_typed mt (-11)) /\
    (Int.fmod (cmf * 256 + flg) 31 = 0 ->
     Not (aFxAndInt flg 32 = 0) ->
     gzip_checked_flag_set_p_typed flags 16 = true ->
     end_ - pos < 12 ->
      gzip_checked_zlib_validate_into_typed buf pos end_ flags mt =
        gzip_checked_meta_fail_typed mt (-2)) := by
  have := alien_u8Len_nonneg buf
  unfold gzip_checked_zlib_validate_into_typed gzip_checked_check_bounds_typed gzip_checked_gzip_flags_valid_p_typed
  dsimp only; grind
#print axioms zlib_fcheck_mod31_and_fdict_policy_universal

/-- Universal Theorem 13: `zlib-validate-into` propagates DEFLATE failures (`meta-fail mt dlen`), rejects
    bad stored trailers with `-8`, and populates all 10 slots exactly on valid Zlib containers. -/
theorem zlib_deflate_failure_and_success_slots_universal
    (buf mt : List Int) (pos end_ flags : Int)
    (hmt : 10 <= aI64VecLenTyped mt)
    (hp : 0 <= pos) (hpe : pos <= end_) (he : end_ <= aU8VecLenTyped buf)
    (hf0 : 0 <= flags) (hf1 : flags <= 31) (hge8 : end_ - pos >= 8)
    (hcm : aFxAndInt (gzip_checked_get_u8_typed buf pos) 15 = 8)
    (hcinfo : aFxShrInt (gzip_checked_get_u8_typed buf pos) 4 <= 7)
    (hfchk : Int.fmod (gzip_checked_get_u8_typed buf pos * 256 +
                       gzip_checked_get_u8_typed buf (pos + 1)) 31 = 0)
    (hfdict_ok : aFxAndInt (gzip_checked_get_u8_typed buf (pos + 1)) 32 = 0 \/
                 (gzip_checked_flag_set_p_typed flags 16 = true /\ end_ - pos >= 12)) :
    let cmf := gzip_checked_get_u8_typed buf pos
    let flg := gzip_checked_get_u8_typed buf (pos + 1)
    let fdict := if aFxAndInt flg 32 = 0 then 0 else 1
    let hdr_end := pos + if fdict = 1 then 6 else 2
    let dictid := if fdict = 1 then gzip_checked_get_be32_typed buf (pos + 2) else 0
    let avail := (end_ - 4) - hdr_end
    let res := gzip_checked_check_deflate_framing_typed buf hdr_end avail flags
    let dlen := if res > 0 then res else avail
    let adler := gzip_checked_get_be32_typed buf (hdr_end + dlen)
    (res < 0 ->
      gzip_checked_zlib_validate_into_typed buf pos end_ flags mt =
        gzip_checked_meta_fail_typed mt res) /\
    (res > 0 -> gzip_checked_verify_stored_zlib_trailer_typed buf hdr_end dlen adler = false ->
      gzip_checked_zlib_validate_into_typed buf pos end_ flags mt =
        gzip_checked_meta_fail_typed mt (-8)) /\
    (res >= 0 ->
      (res = 0 \/ gzip_checked_verify_stored_zlib_trailer_typed buf hdr_end dlen adler = true) ->
      gzip_checked_zlib_validate_into_typed buf pos end_ flags mt =
        gzip_checked_meta_write_typed mt (hdr_end + dlen + 4) 8 (aFxShrInt cmf 4)
          (aFxAndInt (aFxShrInt flg 6) 3) fdict hdr_end dlen adler dictid 0) := by
  have := alien_u8Len_nonneg buf
  unfold gzip_checked_zlib_validate_into_typed gzip_checked_check_bounds_typed gzip_checked_gzip_flags_valid_p_typed
  dsimp only; grind
#print axioms zlib_deflate_failure_and_success_slots_universal

/-- Universal Theorem 14: `zlib-adler32` returns `-1` on invalid spans and `1` on empty spans, and
    `adler32-loop` satisfies the exact 1-step mod-65521 recurrence preserving `s1, s2 < 65521`. -/
theorem zlib_adler32_step_and_empty_universal
    (buf : List Int) (pos i end_ s1 s2 rem : Int) (hrem : rem >= 0) :
    (gzip_checked_check_span_typed (aU8VecLenTyped buf) pos rem = false ->
      gzip_checked_zlib_adler32_typed buf pos rem = -1) /\
    (0 <= pos -> pos <= aU8VecLenTyped buf ->
      gzip_checked_zlib_adler32_typed buf pos 0 = 1) /\
    (i < end_ -> forall (hr : rem > 0),
      let a1 := s1 + gzip_checked_get_u8_typed buf i
      let ns1 := if a1 >= 65521 then a1 - 65521 else a1
      let a2 := s2 + ns1
      let ns2 := if a2 >= 65521 then a2 - 65521 else a2
      gzip_checked_adler32_loop_typed buf i end_ s1 s2 rem hrem =
        gzip_checked_adler32_loop_typed buf (i + 1) end_ ns1 ns2 (rem - 1) (by omega) /\
      (0 <= s1 -> s1 < 65521 -> 0 <= s2 -> s2 < 65521 ->
        0 <= ns1 /\ ns1 < 65521 /\ 0 <= ns2 /\ ns2 < 65521)) := by
  have := alien_u8Len_nonneg buf
  refine And.intro (fun h => ?_) (And.intro (fun h0 h1 => ?_) (fun hi hr => ?_))
  . simp only [gzip_checked_zlib_adler32_typed, h, Bool.not_false, reduceDIte]
  . simp only [gzip_checked_zlib_adler32_typed]
    rw [dite_eq_right (by simp only [gzip_checked_check_span_typed, Bool.and_eq_true, Bool.or_eq_true,
        Bool.not_eq_true', Bool.and_eq_false_iff, Bool.or_eq_false_iff, decide_eq_true_eq, decide_eq_false_iff_not,
        Decidable.not_not, Bool.true_and, Bool.false_and, Bool.false_eq_true, Bool.true_eq_false, Bool.not_true,
        Bool.not_false, Bool.and_true, Bool.and_false, true_and, false_and, or_false, eq_self_iff_true]; omega),
      gzip_checked_adler32_loop_typed, dite_eq_left (by omega)]; omega
  . dsimp only; constructor
    . rw [gzip_checked_adler32_loop_typed.eq_1 buf i]
      simp only [dite_eq_right (show Not (i >= end_) by omega), dite_eq_right (show Not (rem <= 0) by omega)]
      split <;> split <;> rfl
    . have := get_u8_bounds buf i; intros; split <;> split <;> omega
#print axioms zlib_adler32_step_and_empty_universal

/-- Universal Theorem 15: `gzip-valid?` / `zlib-valid?` hold iff the return code is positive. -/
theorem gzip_and_zlib_valid_iff_positive_rc_universal
    (buf : List Int) (pos end_ flags me ms mi mr : Int) :
    (gzip_checked_gzip_valid_p_typed buf pos end_ flags me ms mi mr = true <->
      gzip_checked_gzip_validate_single_typed buf pos end_ flags me ms mi mr > 0) /\
    (gzip_checked_zlib_valid_p_typed buf pos end_ flags = true <->
      gzip_checked_zlib_validate_typed buf pos end_ flags > 0) /\
    (gzip_checked_gzip_validate_single_typed buf pos end_ flags me ms mi mr =
      gzip_checked_gzip_meta_rc_typed
        (gzip_checked_gzip_validate_single_into_typed buf pos end_ flags me ms mi mr
          gzip_checked_gzip_meta_new_typed)) /\
    (gzip_checked_zlib_validate_typed buf pos end_ flags =
      gzip_checked_gzip_meta_rc_typed
        (gzip_checked_zlib_validate_into_typed buf pos end_ flags
          gzip_checked_gzip_meta_new_typed)) := by
  refine And.intro ?_ (And.intro ?_ (And.intro rfl rfl)) <;>
    simp only [gzip_checked_gzip_valid_p_typed, gzip_checked_zlib_valid_p_typed, decide_eq_true_eq]
#print axioms gzip_and_zlib_valid_iff_positive_rc_universal

/-- Universal Theorem 16: exact closed-form `gzip-encode-stored-size` and `gzip-encode-stored-check`
    contract (`-1` on invalid lengths/bounds/capacity, `-6` on a control byte in `fname`). -/
theorem gzip_encode_stored_size_and_check_bounds_universal
    (src_len fname_off fname_len dst_len wp : Int) (fname : List Int) (with_hcrc : Bool) :
    (gzip_checked_gzip_encode_stored_size_typed src_len fname_len with_hcrc =
      if src_len < 0 \/ src_len > 65535 \/ fname_len < 0 \/ fname_len > 65535 then -1
      else 23 + src_len + (if fname_len > 0 then fname_len + 1 else 0) + (if with_hcrc then 2 else 0)) /\
    ((src_len < 0 \/ src_len > 65535 \/ fname_len < 0 \/ fname_len > 65535 \/
      dst_len < 0 \/ wp < 0 \/ wp > dst_len \/
      dst_len - wp < gzip_checked_gzip_encode_stored_size_typed src_len fname_len with_hcrc \/
      gzip_checked_check_span_typed (aU8VecLenTyped fname) fname_off fname_len = false) ->
      gzip_checked_gzip_encode_stored_check_typed src_len fname fname_off fname_len with_hcrc dst_len wp = -1) /\
    (0 <= src_len -> src_len <= 65535 -> forall (hf0 : 0 < fname_len), fname_len <= 65535 ->
     0 <= dst_len -> 0 <= wp -> wp <= dst_len ->
     gzip_checked_gzip_encode_stored_size_typed src_len fname_len with_hcrc <= dst_len - wp ->
     gzip_checked_check_span_typed (aU8VecLenTyped fname) fname_off fname_len = true ->
     gzip_checked_fname_bytes_ok_p_typed fname fname_off 0 fname_len fname_len (by omega) = false ->
      gzip_checked_gzip_encode_stored_check_typed src_len fname fname_off fname_len with_hcrc dst_len wp = -6) := by
  unfold gzip_checked_gzip_encode_stored_check_typed gzip_checked_gzip_encode_stored_size_typed
    gzip_checked_check_span_typed
  dsimp only; grind
#print axioms gzip_encode_stored_size_and_check_bounds_universal

/-- Universal Theorem 17: `gzip-encode-stored-into` leaves `dst` untouched (`= dst`) on any invalid
    `src` span, length, capacity, `wp`, `fname` span, or `fname` control byte. -/
theorem gzip_encode_stored_into_error_leaves_dst_untouched_universal
    (src fname dst : List Int) (src_off src_len fname_off fname_len wp : Int) (with_hcrc : Bool) :
    (gzip_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = false \/
     gzip_checked_gzip_encode_stored_check_typed src_len fname fname_off fname_len
       with_hcrc (aU8VecLenTyped dst) wp < 0) ->
    gzip_checked_gzip_encode_stored_into_typed src src_off src_len fname fname_off fname_len
      with_hcrc dst wp = dst := by
  unfold gzip_checked_gzip_encode_stored_into_typed; grind
#print axioms gzip_encode_stored_into_error_leaves_dst_untouched_universal

/-- Universal Theorem 18: exact `zlib-encode-stored-size` / `zlib-encode-stored-check` formulas and
    `zlib-encode-stored-into` leaving `dst` untouched on any invalid argument or undersized `dst`. -/
theorem zlib_encode_stored_size_check_and_error_untouched_universal
    (src dst : List Int) (src_off src_len dst_len wp : Int) :
    (gzip_checked_zlib_encode_stored_size_typed src_len =
      if src_len < 0 \/ src_len > 65535 then -1 else 11 + src_len) /\
    (gzip_checked_zlib_encode_stored_check_typed src_len dst_len wp =
      if src_len < 0 \/ src_len > 65535 \/ dst_len < 0 \/ wp < 0 \/ wp > dst_len \/
         dst_len - wp < 11 + src_len
      then -1 else 11 + src_len) /\
    ((gzip_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = false \/
      src_len < 0 \/ src_len > 65535 \/ wp < 0 \/ wp > aU8VecLenTyped dst \/
      aU8VecLenTyped dst - wp < 11 + src_len) ->
      gzip_checked_zlib_encode_stored_into_typed src src_off src_len dst wp = dst) := by
  have := alien_u8Len_nonneg dst
  and_intros <;> try intros
  all_goals simp only [gzip_checked_zlib_encode_stored_into_typed, gzip_checked_zlib_encode_stored_check_typed,
    gzip_checked_zlib_encode_stored_size_typed, gzip_checked_check_span_typed] at *
  rotate_left 2
  . grind
  all_goals repeat' (first | omega | with_reducible rfl | (simp only [Bool.and_eq_true, Bool.or_eq_true,
      Bool.not_eq_true', Bool.and_eq_false_iff, Bool.or_eq_false_iff, decide_eq_true_eq, decide_eq_false_iff_not,
      Decidable.not_not, Bool.true_and, Bool.false_and, Bool.false_eq_true, Bool.true_eq_false, Bool.not_true,
      Bool.not_false, Bool.and_true, Bool.and_false, true_and, false_and, or_false,
      eq_self_iff_true] at * <;> omega) | split)
#print axioms zlib_encode_stored_size_check_and_error_untouched_universal

/-- Universal Theorem 19: `parse-gzip-header-core` propagates `-5..-8` from the optional-field parsers
    and populates all 10 slots exactly when all four scanners succeed. -/
theorem gzip_header_optional_propagation_and_slots_universal
    (buf mt : List Int) (pos end_ flags me ms : Int)
    (hid1 : gzip_checked_get_u8_typed buf pos = 31)
    (hid2 : gzip_checked_get_u8_typed buf (pos + 1) = 139)
    (hcm : gzip_checked_get_u8_typed buf (pos + 2) = 8)
    (hflg : aFxAndInt (gzip_checked_get_u8_typed buf (pos + 3)) 224 = 0)
    (hxfl : gzip_checked_flag_set_p_typed flags 2 = false \/
            gzip_checked_get_u8_typed buf (pos + 8) = 0 \/
            gzip_checked_get_u8_typed buf (pos + 8) = 2 \/
            gzip_checked_get_u8_typed buf (pos + 8) = 4) :
    let flg := gzip_checked_get_u8_typed buf (pos + 3)
    let mtime := gzip_checked_get_le32_typed buf (pos + 4)
    let xfl := gzip_checked_get_u8_typed buf (pos + 8)
    let os := gzip_checked_get_u8_typed buf (pos + 9)
    let p1 := gzip_checked_parse_fextra_typed buf (pos + 10) end_ flg flags me
    let p2 := gzip_checked_parse_fname_typed buf p1 end_ flg flags ms
    let fname_len := if aFxAndInt flg 8 = 0 then 0 else (p2 - p1) - 1
    let p3 := gzip_checked_parse_fcomment_typed buf p2 end_ flg ms
    let p4 := gzip_checked_parse_fhcrc_typed buf pos p3 end_ flg
    (p1 < 0 -> gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt =
        gzip_checked_meta_fail_typed mt p1) /\
    (0 <= p1 -> p2 < 0 -> gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt =
        gzip_checked_meta_fail_typed mt p2) /\
    (0 <= p1 -> 0 <= p2 -> p3 < 0 -> gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt =
        gzip_checked_meta_fail_typed mt p3) /\
    (0 <= p1 -> 0 <= p2 -> 0 <= p3 -> p4 < 0 ->
        gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt =
        gzip_checked_meta_fail_typed mt p4) /\
    (0 <= p1 -> 0 <= p2 -> 0 <= p3 -> 0 <= p4 ->
        gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt =
        gzip_checked_meta_write_typed mt p4 flg mtime xfl os p4 0 0 0 fname_len) := by
  unfold gzip_checked_parse_gzip_header_core_typed; dsimp only; grind
#print axioms gzip_header_optional_propagation_and_slots_universal

/-- Universal Theorem 20: `gzip-validate-single-into` propagates header errors, rejects short/malformed
    DEFLATE (`-9`), bad trailers (`-8`) and bombs (`-10`), and writes the exact member slots on success. -/
theorem gzip_validate_single_success_and_error_propagation_universal
    (buf mt : List Int) (pos end_ flags me ms mi mr : Int)
    (hmt : 10 <= aI64VecLenTyped mt)
    (hp : 0 <= pos) (hpe : pos <= end_) (he : end_ <= aU8VecLenTyped buf)
    (hf0 : 0 <= flags) (hf1 : flags <= 31)
    (hme : 0 <= me) (hms : 0 <= ms) (hmi : 0 <= mi) (hmr : 0 <= mr)
    (hge18 : end_ - pos >= 18) :
    let m1 := gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt
    let hdr_end := gzip_checked_gzip_meta_rc_typed m1
    let avail := (end_ - 8) - hdr_end
    let res := gzip_checked_check_deflate_framing_typed buf hdr_end avail flags
    let dlen := if res > 0 then res else avail
    let crc := gzip_checked_get_le32_typed buf (hdr_end + dlen)
    let isize := gzip_checked_get_le32_typed buf (hdr_end + dlen + 4)
    (hdr_end < 0 ->
      gzip_checked_gzip_validate_single_into_typed buf pos end_ flags me ms mi mr mt = m1) /\
    (0 <= hdr_end -> avail < 2 ->
      gzip_checked_gzip_validate_single_into_typed buf pos end_ flags me ms mi mr mt =
        gzip_checked_meta_fail_typed m1 (-9)) /\
    (0 <= hdr_end -> 2 <= avail -> res < 0 ->
      gzip_checked_gzip_validate_single_into_typed buf pos end_ flags me ms mi mr mt =
        gzip_checked_meta_fail_typed m1 res) /\
    (0 <= hdr_end -> 2 <= avail -> res > 0 ->
      gzip_checked_verify_stored_gzip_trailer_typed buf hdr_end dlen crc isize = false ->
      gzip_checked_gzip_validate_single_into_typed buf pos end_ flags me ms mi mr mt =
        gzip_checked_meta_fail_typed m1 (-8)) /\
    (0 <= hdr_end -> 2 <= avail -> 0 <= res ->
      (res = 0 \/ gzip_checked_verify_stored_gzip_trailer_typed buf hdr_end dlen crc isize = true) ->
      (isize > mi \/ gzip_checked_ratio_exceeded_p_typed isize dlen mr = true) ->
      gzip_checked_gzip_validate_single_into_typed buf pos end_ flags me ms mi mr mt =
        gzip_checked_meta_fail_typed m1 (-10)) /\
    (0 <= hdr_end -> 2 <= avail -> 0 <= res ->
      (res = 0 \/ gzip_checked_verify_stored_gzip_trailer_typed buf hdr_end dlen crc isize = true) ->
      isize <= mi ->
      gzip_checked_ratio_exceeded_p_typed isize dlen mr = false ->
      gzip_checked_gzip_validate_single_into_typed buf pos end_ flags me ms mi mr mt =
        gzip_checked_put_i64_typed
          (gzip_checked_put_i64_typed
            (gzip_checked_put_i64_typed
              (gzip_checked_put_i64_typed m1 0 (hdr_end + dlen + 8)) 6 dlen)
            7 crc)
          8 isize) := by
  have := alien_u8Len_nonneg buf
  unfold gzip_checked_gzip_validate_single_into_typed gzip_checked_check_bounds_typed
    gzip_checked_gzip_flags_valid_p_typed
  dsimp only; grind
#print axioms gzip_validate_single_success_and_error_propagation_universal

/-! ## Section 3: Concrete End-to-End Witness Theorems (Theorems 21..24) -/

-- Witness 1: Valid RFC 1952 Gzip member with ALL optional fields (FEXTRA subfield TLV +
-- FNAME "a.txt" + FCOMMENT "ok" + exact 16-bit FHCRC = 0x3464) + stored DEFLATE "hi" + trailer.
private theorem witness_gzip_full_bytes_exists :
    exists b : List Int, b =
      [31, 139, 8, 30, 0, 0, 0, 0, 0, 255, 6, 0, 65, 66, 2, 0, 11, 22, 97, 46, 116, 120, 116, 0,
       111, 107, 0, 100, 52, 1, 2, 0, 253, 255, 104, 105, 172, 42, 147, 216, 2, 0, 0, 0] := Exists.intro _ rfl

private noncomputable def witness_gzip_full_bytes : List Int :=
  Classical.choose witness_gzip_full_bytes_exists

/-- Concrete Witness Theorem 21: a Gzip member with ALL optional fields under `flags = 14` validates
    (`rc = 44`, exact 10 metadata slots), and corrupting 1 bit of `FHCRC` rejects with `-8`. -/
theorem witness_gzip_all_optional_fields_valid :
    let buf := witness_gzip_full_bytes
    let mt := gzip_checked_gzip_validate_single_into_typed buf 0 44 14 64 64 1024 100
                gzip_checked_gzip_meta_new_typed
    let bad_hcrc := buf.set 27 101
    gzip_checked_gzip_meta_rc_typed mt = 44 /\
    mt = [44, 30, 0, 0, 255, 29, 7, 3633523372, 2, 5] /\
    gzip_checked_gzip_valid_p_typed buf 0 44 14 64 64 1024 100 = true /\
    gzip_checked_gzip_validate_single_typed bad_hcrc 0 44 14 64 64 1024 100 = -8 := by
  rw [show witness_gzip_full_bytes = _ from Classical.choose_spec witness_gzip_full_bytes_exists]
  decide +kernel
#print axioms witness_gzip_all_optional_fields_valid

-- Witness 2: Canonical `gzip-encode-stored-into` -> `gzip-validate-single-into` round-trip
-- for payload "hi" + FNAME "a" + FHCRC into 0xAA-filled 32-byte dst at wp = 0.
private theorem witness_gzip_rt_inputs_exists :
    exists p : Prod (List Int) (Prod (List Int) (List Int)),
      p = ([104, 105], [97], List.replicate 32 170) := Exists.intro _ rfl

private noncomputable def witness_gzip_rt_inputs : Prod (List Int) (Prod (List Int) (List Int)) :=
  Classical.choose witness_gzip_rt_inputs_exists

/-- Concrete Witness Theorem 22: canonical `gzip-encode-stored-into` (`"hi"`, `FNAME = "a"`, FHCRC)
    round-trips through `gzip-validate-single-into` (`sz = rc = 29`, exact slots, `"hello"` CRC-32). -/
theorem witness_gzip_encode_stored_roundtrip :
    let (src, fname, dst) := witness_gzip_rt_inputs
    let sz := gzip_checked_gzip_encode_stored_size_typed 2 1 true
    let enc := gzip_checked_gzip_encode_stored_into_typed src 0 2 fname 0 1 true dst 0
    let mt := gzip_checked_gzip_validate_single_into_typed enc 0 sz 14 64 64 1024 100
                gzip_checked_gzip_meta_new_typed
    sz = 29 /\
    gzip_checked_gzip_meta_rc_typed mt = 29 /\
    mt = [29, 10, 0, 0, 255, 14, 7, 3633523372, 2, 1] /\
    gzip_checked_gzip_valid_p_typed enc 0 sz 14 64 64 1024 100 = true /\
    gzip_checked_gzip_crc32_typed [104, 101, 108, 108, 111] 0 5 = 907060870 := by
  rw [show witness_gzip_rt_inputs = _ from Classical.choose_spec witness_gzip_rt_inputs_exists]
  decide +kernel
#print axioms witness_gzip_encode_stored_roundtrip

-- Witness 3: Canonical `zlib-encode-stored-into` -> `zlib-validate-into` round-trip
-- for payload "hello" into 0xAA-filled 16-byte dst.
private theorem witness_zlib_rt_inputs_exists :
    exists p : Prod (List Int) (List Int),
      p = ([104, 101, 108, 108, 111], List.replicate 16 170) := Exists.intro _ rfl

private noncomputable def witness_zlib_rt_inputs : Prod (List Int) (List Int) :=
  Classical.choose witness_zlib_rt_inputs_exists

/-- Concrete Witness Theorem 23: canonical `zlib-encode-stored-into` (`"hello"`) round-trips through
    `zlib-validate-into` (`sz = rc = 16`, FCHECK ok, `CM = 8`, `CINFO = 7`, Adler-32 `103547413`). -/
theorem witness_zlib_encode_stored_roundtrip :
    let (src, dst) := witness_zlib_rt_inputs
    let sz := gzip_checked_zlib_encode_stored_size_typed 5
    let enc := gzip_checked_zlib_encode_stored_into_typed src 0 5 dst 0
    let mt := gzip_checked_zlib_validate_into_typed enc 0 sz 0 gzip_checked_gzip_meta_new_typed
    sz = 16 /\
    Int.fmod (gzip_checked_get_u8_typed enc 0 * 256 + gzip_checked_get_u8_typed enc 1) 31 = 0 /\
    gzip_checked_gzip_meta_rc_typed mt = 16 /\
    mt = [16, 8, 7, 0, 0, 2, 10, 103547413, 0, 0] /\
    gzip_checked_zlib_valid_p_typed enc 0 sz 0 = true := by
  rw [show witness_zlib_rt_inputs = _ from Classical.choose_spec witness_zlib_rt_inputs_exists]
  decide +kernel
#print axioms witness_zlib_encode_stored_roundtrip

-- Witness 4: Valid Zlib container with FDICT = 1 (CMF = 0x78, FLG = 0x20, DICTID = 0x12345678,
-- stored DEFLATE "hi", Adler-32 = 0x013B00D2).
private theorem witness_zlib_fdict_bytes_exists :
    exists b : List Int, b = [120, 32, 18, 52, 86, 120, 1, 2, 0, 253, 255, 104, 105, 1, 59, 0, 210] :=
  Exists.intro _ rfl

private noncomputable def witness_zlib_fdict_bytes : List Int :=
  Classical.choose witness_zlib_fdict_bytes_exists

/-- Concrete Witness Theorem 24: a Zlib container with `FDICT = 1` is rejected with `-11` when
    `flags = 0` and accepted under `FLAG-ALLOW-FDICT` (`flags = 16`) with exact slots (`rc = 17`). -/
theorem witness_zlib_fdict_allow_and_reject :
    let buf := witness_zlib_fdict_bytes
    let mt_ok := gzip_checked_zlib_validate_into_typed buf 0 17 16 gzip_checked_gzip_meta_new_typed
    gzip_checked_zlib_validate_typed buf 0 17 0 = -11 /\
    gzip_checked_zlib_valid_p_typed buf 0 17 0 = false /\
    gzip_checked_gzip_meta_rc_typed mt_ok = 17 /\
    mt_ok = [17, 8, 7, 0, 1, 6, 7, 20644050, 305419896, 0] /\
    gzip_checked_zlib_valid_p_typed buf 0 17 16 = true := by
  rw [show witness_zlib_fdict_bytes = _ from Classical.choose_spec witness_zlib_fdict_bytes_exists]
  decide +kernel
#print axioms witness_zlib_fdict_allow_and_reject

end GzipCheckedProof
