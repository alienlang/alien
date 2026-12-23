-- @alien-proof: extracted
/-
  GifCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, zero gaps, zero custom axioms)
  formal proofs for `lib/gif_checked.aln` (GIF87a/GIF89a Anti-CVE Checked Validator and
  Canonical 2-Color Uncompressed-LZW Encoders), extracted mechanically into
  `GifCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import AlienTypedPrelude
import GifCheckedExtracted

namespace GifCheckedProof
open AlienPrelude AlienTypedPrelude GifCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Private Vector, Arithmetic & Metadata Helpers -/

private theorem put_i64_len (mt : List Int) (i v : Int) :
    aI64VecLenTyped (gif_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold gif_checked_put_i64_typed; split <;> simp only [alien_i64Len_set]

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 <= i) (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (gif_checked_put_i64_typed mt i v) i = v := by
  unfold gif_checked_put_i64_typed
  rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
  exact alien_i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 <= j) (hne : Ne j i) :
    aI64VecRefTyped (gif_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold gif_checked_put_i64_typed; split
  . rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact alien_i64Ref_set_ne mt i j v (by omega) hj hne
  . rfl

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (gif_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = aI64VecLenTyped mt := by
  unfold gif_checked_meta_write_typed; split <;> simp only [put_i64_len]

private theorem meta_write_ref (mt : List Int) (hm : 10 <= aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 <= i) (hi1 : i < 10) :
    aI64VecRefTyped (gif_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold gif_checked_meta_write_typed
  rw [dite_eq_right (by omega)]
  have hc : i = 9 \/ i = 8 \/ i = 7 \/ i = 6 \/ i = 5 \/ i = 4 \/ i = 3 \/ i = 2 \/ i = 1 \/ i = 0 := by omega
  rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
  . repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]; rfl

private theorem meta_fail_rc_typed (mt : List Int) (e : Int) (hm : 10 <= aI64VecLenTyped mt) :
    gif_checked_gif_meta_rc_typed (gif_checked_meta_fail_typed mt e) = e := by
  unfold gif_checked_gif_meta_rc_typed gif_checked_get_i64_typed gif_checked_meta_fail_typed
  rw [meta_write_len, dite_eq_right (by omega),
    dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
  exact meta_write_ref mt hm _ _ _ _ _ _ _ _ _ _ 0 (by omega) (by omega)

private theorem clear_short_meta_loop_spec (mt : List Int) (i rem : Int) (hrem : rem >= 0) :
    aI64VecLenTyped (gif_checked_clear_short_meta_loop_typed mt i rem hrem) = aI64VecLenTyped mt /\
    forall j : Int, 0 <= j -> j < aI64VecLenTyped mt ->
      aI64VecRefTyped (gif_checked_clear_short_meta_loop_typed mt i rem hrem) j =
      if i <= j /\ j < i + rem then -1 else aI64VecRefTyped mt j := by
  fun_induction gif_checked_clear_short_meta_loop_typed mt i rem hrem with
  | case1 => exact And.intro rfl (fun j _ _ => by rw [ite_eq_right (by omega)])
  | case2 => exact And.intro rfl (fun j _ _ => by rw [ite_eq_right (by omega)])
  | case3 mt' i' rem' _ hgt hlt ih =>
    refine And.intro (by rw [ih.1, put_i64_len]) (fun j hj0 hjlt => ?_)
    rw [ih.2 j hj0 (by rw [put_i64_len]; exact hjlt)]
    by_cases hji : j = i'
    . subst hji; rw [ite_eq_right (by omega), ite_eq_left (by omega)]; exact put_i64_ref_same mt' j (-1) hj0 hjlt
    . rw [put_i64_ref_ne mt' i' j (-1) hj0 hji]; split <;> split <;> (first | rfl | omega)

private theorem clear_short_meta_spec (mt : List Int) :
    aI64VecLenTyped (gif_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt /\
    forall j : Int, 0 <= j -> j < aI64VecLenTyped mt ->
      aI64VecRefTyped (gif_checked_clear_short_meta_typed mt) j = -1 := by
  unfold gif_checked_clear_short_meta_typed; dsimp only; split
  . exact And.intro rfl (fun j _ _ => by omega)
  . have h := clear_short_meta_loop_spec mt 0 (aI64VecLenTyped mt) (by omega)
    exact And.intro h.1 (fun j hj0 hj1 => by rw [h.2 j hj0 hj1, ite_eq_left (by omega)])

private theorem get_u8_bounds (buf : List Int) (i : Int) :
    0 <= gif_checked_get_u8_typed buf i /\ gif_checked_get_u8_typed buf i <= 255 := by
  unfold gif_checked_get_u8_typed; split
  . exact alien_u8Ref_bounds buf i
  . omega

private theorem get_le16_bounds (buf : List Int) (p : Int) :
    0 <= gif_checked_get_le16_typed buf p /\ gif_checked_get_le16_typed buf p <= 65535 := by
  have := get_u8_bounds buf p; have := get_u8_bounds buf (p + 1)
  unfold gif_checked_get_le16_typed; omega

/-! ## Section 2: Universal Structural & Anti-CVE Theorems (Theorems 1..20) -/

/-- Universal Theorem 1: exact specification of `gif-flags-valid?` (`0 <= flags <= 31`),
    `flag-set?` for all five policy bits `{1, 2, 4, 8, 16}` and unknown bits, and
    `gif-color-table-entries` (`0` when present bit 128 is unset, else `2..256`). -/
theorem gif_flags_and_color_table_entries_universal (flags bit packed : Int) :
    (gif_checked_gif_flags_valid_p_typed flags = true <-> 0 <= flags /\ flags <= 31) /\
    (Ne bit 1 -> Ne bit 2 -> Ne bit 4 -> Ne bit 8 -> Ne bit 16 ->
      gif_checked_flag_set_p_typed flags bit = false) /\
    (aFxAndInt packed 128 = 0 -> gif_checked_gif_color_table_entries_typed packed = 0) /\
    (Ne (aFxAndInt packed 128) 0 ->
      let e := gif_checked_gif_color_table_entries_typed packed
      e = 2 \/ e = 4 \/ e = 8 \/ e = 16 \/ e = 32 \/ e = 64 \/ e = 128 \/ e = 256) /\
    (0 <= gif_checked_gif_color_table_entries_typed packed /\
      gif_checked_gif_color_table_entries_typed packed <= 256) := by
  have hct : forall packed : Int, Ne (aFxAndInt packed 128) 0 ->
      let e := gif_checked_gif_color_table_entries_typed packed
      e = 2 \/ e = 4 \/ e = 8 \/ e = 16 \/ e = 32 \/ e = 64 \/ e = 128 \/ e = 256 := by
    intro packed hne; simp only [gif_checked_gif_color_table_entries_typed, hne, reduceDIte]
    repeat (first | (split <;> first | omega | simp))
  refine And.intro (by simp only [gif_checked_gif_flags_valid_p_typed, Bool.and_eq_true, decide_eq_true_eq])
    (And.intro (fun h1 h2 h4 h8 h16 => by simp only [gif_checked_flag_set_p_typed, h1, h2, h4, h8, h16, reduceDIte])
    (And.intro (fun h0 => by simp only [gif_checked_gif_color_table_entries_typed, h0, reduceDIte])
    (And.intro (hct packed) ?_)))
  by_cases h : aFxAndInt packed 128 = 0
  . simp only [gif_checked_gif_color_table_entries_typed, h, reduceDIte]; omega
  . have := hct packed h; dsimp only at this; omega
#print axioms gif_flags_and_color_table_entries_universal

/-- Universal Theorem 2: exact characterizations of `check-bounds`, total `get-u8` (`0..255`),
    total `get-le16` (`0..65535`), and overflow-free `div-pos` multiplication guard
    (`h <= div-pos cap w <-> w * h <= cap` for `w > 0, cap >= 0`). -/
theorem gif_bounds_u8_le16_div_pos_universal (buf : List Int) (n pos end_ i p w h cap : Int) :
    (gif_checked_check_bounds_typed n pos end_ = true <->
      0 <= n /\ 0 <= pos /\ pos <= end_ /\ end_ <= n) /\
    (0 <= gif_checked_get_u8_typed buf i /\ gif_checked_get_u8_typed buf i <= 255) /\
    (0 <= gif_checked_get_le16_typed buf p /\ gif_checked_get_le16_typed buf p <= 65535) /\
    (w <= 0 -> gif_checked_div_pos_typed cap w = 0) /\
    (0 < w -> 0 <= cap ->
      (h <= gif_checked_div_pos_typed cap w <-> w * h <= cap) /\
      (h > gif_checked_div_pos_typed cap w <-> w * h > cap)) := by
  refine And.intro (by simp only [gif_checked_check_bounds_typed, Bool.and_eq_true, decide_eq_true_eq]; omega)
    (And.intro (get_u8_bounds buf i) (And.intro (get_le16_bounds buf p) (And.intro (fun hw0 => by
      simp only [gif_checked_div_pos_typed, hw0, reduceDIte]) (fun hw hcap => ?_))))
  have hdp : gif_checked_div_pos_typed cap w = cap / w := by
    simp only [gif_checked_div_pos_typed, show Not (w <= 0) by omega, reduceDIte, alien_fdiv_pos_eq cap w (by omega)]
  rw [hdp]
  have hiff : h <= cap / w <-> w * h <= cap := by
    rw [Int.le_ediv_iff_mul_le hw, Int.mul_comm]
  exact And.intro hiff (by constructor <;> intro hh <;> (have := hiff.mp; have := hiff.mpr; omega))
#print axioms gif_bounds_u8_le16_div_pos_universal

/-- Universal Theorem 3: undersized `meta` (`len < 10`) safety and full clearing across
    `gif-meta-rc`, `gif-parse-lsd-into`, and `gif-validate-into`, plus reuse overwrite and
    error-clearing hygiene (`gif-meta-new` len == 10; `meta-fail` sets `meta[0] = err` and clears
    `meta[1..9]` to `-1`; undersized `< 10` meta clears every slot `0..len(meta)` to `-1`). -/
theorem gif_meta_undersized_and_reuse_hygiene_universal
    (mt : List Int) (err s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped gif_checked_gif_meta_new_typed = 10 /\
    (aI64VecLenTyped mt < 10 ->
      gif_checked_gif_meta_rc_typed mt = -1 /\
      gif_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 = mt /\
      gif_checked_meta_fail_typed mt err = mt /\
      aI64VecLenTyped (gif_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt /\
      gif_checked_gif_meta_rc_typed (gif_checked_clear_short_meta_typed mt) = -1 /\
      (forall j : Int, 0 <= j -> j < aI64VecLenTyped mt ->
        aI64VecRefTyped (gif_checked_clear_short_meta_typed mt) j = -1)) /\
    (forall (buf : List Int) (pos end_ flags md mp : Int),
      aI64VecLenTyped mt < 10 ->
      gif_checked_gif_parse_lsd_into_typed buf pos end_ flags md mp mt =
        gif_checked_clear_short_meta_typed mt) /\
    (forall (buf : List Int) (pos end_ flags md mp mf mtp ml msb : Int),
      aI64VecLenTyped mt < 10 ->
      gif_checked_gif_validate_into_typed buf pos end_ flags md mp mf mtp ml msb mt =
        gif_checked_clear_short_meta_typed mt) /\
    aI64VecLenTyped (gif_checked_meta_fail_typed mt err) = aI64VecLenTyped mt /\
    (10 <= aI64VecLenTyped mt ->
      gif_checked_gif_meta_rc_typed (gif_checked_meta_fail_typed mt err) = err /\
      aI64VecRefTyped (gif_checked_meta_fail_typed mt err) 0 = err /\
      (forall j : Int, 1 <= j -> j < 10 ->
        aI64VecRefTyped (gif_checked_meta_fail_typed mt err) j = -1) /\
      (forall mt2 : List Int, 10 <= aI64VecLenTyped mt2 -> forall j : Int, 0 <= j -> j < 10 ->
        aI64VecRefTyped (gif_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j =
        aI64VecRefTyped (gif_checked_meta_write_typed mt2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j)) := by
  have hflen : aI64VecLenTyped (gif_checked_meta_fail_typed mt err) = aI64VecLenTyped mt :=
    meta_write_len mt _ _ _ _ _ _ _ _ _ _
  have hcs := clear_short_meta_spec mt
  refine And.intro (by decide) (And.intro (fun hlt => ?_) (And.intro (fun buf pos end_ flags md mp hlt => by
    unfold gif_checked_gif_parse_lsd_into_typed; simp only [hlt, reduceDIte]) (And.intro
    (fun buf pos end_ flags md mp mf mtp ml msb hlt => by
      unfold gif_checked_gif_validate_into_typed; simp only [hlt, reduceDIte]) (And.intro hflen (fun hm => ?_)))))
  . refine And.intro (by simp only [gif_checked_gif_meta_rc_typed, hlt, reduceDIte]) (And.intro
      (by simp only [gif_checked_meta_write_typed, hlt, reduceDIte]) (And.intro (by simp only
      [gif_checked_meta_fail_typed, gif_checked_meta_write_typed, hlt, reduceDIte]) (And.intro hcs.1
      (And.intro ?_ hcs.2))))
    unfold gif_checked_gif_meta_rc_typed; rw [hcs.1]; simp only [hlt, reduceDIte]
  . have href : forall j : Int, 0 <= j -> j < 10 ->
        aI64VecRefTyped (gif_checked_meta_fail_typed mt err) j = if j = 0 then err else -1 := by
      intro j hj0 hj1; unfold gif_checked_meta_fail_typed
      rw [meta_write_ref mt hm _ _ _ _ _ _ _ _ _ _ j hj0 hj1]; repeat (first | rfl | split)
    refine And.intro (meta_fail_rc_typed mt err hm) (And.intro (by simpa using href 0 (by omega) (by omega))
      (And.intro (fun j hj1 hj10 => by simpa [show Not (j = 0) by omega] using href j (by omega) hj10) ?_))
    intro mt2 hm2 j hj0 hj10
    rw [meta_write_ref mt hm _ _ _ _ _ _ _ _ _ _ j hj0 hj10, meta_write_ref mt2 hm2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
#print axioms gif_meta_undersized_and_reuse_hygiene_universal

/-- Universal Theorem 4: invalid bounds, out-of-range flags, or any negative cap argument
    is universally rejected with exact error `-1` and cleared `meta` by both
    `gif-parse-lsd-into` and `gif-validate-into`. -/
theorem gif_validate_and_lsd_invalid_args_universal
    (buf : List Int) (pos end_ flags md mp mf mtp ml msb : Int) (mt : List Int)
    (hm : 10 <= aI64VecLenTyped mt) :
    ((gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = false \/
      gif_checked_gif_flags_valid_p_typed flags = false \/ md < 0 \/ mp < 0) ->
      gif_checked_gif_parse_lsd_into_typed buf pos end_ flags md mp mt =
        gif_checked_meta_fail_typed mt (-1) /\
      gif_checked_gif_meta_rc_typed
        (gif_checked_gif_parse_lsd_into_typed buf pos end_ flags md mp mt) = -1) /\
    ((gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = false \/
      gif_checked_gif_flags_valid_p_typed flags = false \/
      md < 0 \/ mp < 0 \/ mf < 0 \/ mtp < 0 \/ ml < 0 \/ msb < 0) ->
      gif_checked_gif_validate_into_typed buf pos end_ flags md mp mf mtp ml msb mt =
        gif_checked_meta_fail_typed mt (-1) /\
      gif_checked_gif_meta_rc_typed
        (gif_checked_gif_validate_into_typed buf pos end_ flags md mp mf mtp ml msb mt) = -1) := by
  have hrc := meta_fail_rc_typed mt (-1) hm
  refine And.intro (fun hbad => ?_) (fun hbad => ?_)
  . have hres : gif_checked_gif_parse_lsd_into_typed buf pos end_ flags md mp mt =
        gif_checked_meta_fail_typed mt (-1) := by
      unfold gif_checked_gif_parse_lsd_into_typed; rw [dite_eq_right (by omega), dite_eq_left (by grind)]
    exact And.intro hres (by rw [hres]; exact hrc)
  . have hres : gif_checked_gif_validate_into_typed buf pos end_ flags md mp mf mtp ml msb mt =
        gif_checked_meta_fail_typed mt (-1) := by
      unfold gif_checked_gif_validate_into_typed; rw [dite_eq_right (by omega), dite_eq_left (by grind)]
    exact And.intro hres (by rw [hres]; exact hrc)
#print axioms gif_validate_and_lsd_invalid_args_universal

/-- Universal Theorem 5: exact `"GIF87a"` / `"GIF89a"` 6-byte magic + 13-byte header length
    specification for `gif-version` and `gif-has-magic?`, plus universal `-2` rejection in
    `parse-lsd-core` whenever header is `< 13` bytes or magic mismatches. -/
theorem gif_version_and_magic_header_universal
    (buf : List Int) (pos end_ md mp : Int) (mt : List Int) :
    (gif_checked_gif_version_typed buf pos end_ = 87 <->
      gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true /\
      13 <= end_ - pos /\
      gif_checked_get_u8_typed buf pos = 71 /\
      gif_checked_get_u8_typed buf (pos + 1) = 73 /\
      gif_checked_get_u8_typed buf (pos + 2) = 70 /\
      gif_checked_get_u8_typed buf (pos + 3) = 56 /\
      gif_checked_get_u8_typed buf (pos + 4) = 55 /\
      gif_checked_get_u8_typed buf (pos + 5) = 97) /\
    (gif_checked_gif_version_typed buf pos end_ = 89 <->
      gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true /\
      13 <= end_ - pos /\
      gif_checked_get_u8_typed buf pos = 71 /\
      gif_checked_get_u8_typed buf (pos + 1) = 73 /\
      gif_checked_get_u8_typed buf (pos + 2) = 70 /\
      gif_checked_get_u8_typed buf (pos + 3) = 56 /\
      gif_checked_get_u8_typed buf (pos + 4) = 57 /\
      gif_checked_get_u8_typed buf (pos + 5) = 97) /\
    (gif_checked_gif_version_typed buf pos end_ = 87 \/
      gif_checked_gif_version_typed buf pos end_ = 89 \/
      gif_checked_gif_version_typed buf pos end_ = -2) /\
    (gif_checked_gif_has_magic_p_typed buf pos end_ = true <->
      gif_checked_gif_version_typed buf pos end_ = 87 \/
      gif_checked_gif_version_typed buf pos end_ = 89) /\
    (gif_checked_gif_version_typed buf pos end_ = -2 ->
      gif_checked_parse_lsd_core_typed buf pos end_ md mp mt =
        gif_checked_meta_fail_typed mt (-2)) := by
  have htr : gif_checked_gif_version_typed buf pos end_ = 87 \/ gif_checked_gif_version_typed buf pos end_ = 89 \/
      gif_checked_gif_version_typed buf pos end_ = -2 := by
    unfold gif_checked_gif_version_typed; grind
  refine And.intro ?_ (And.intro ?_ (And.intro htr (And.intro ?_ (fun hv => ?_))))
  . unfold gif_checked_gif_version_typed; grind
  . unfold gif_checked_gif_version_typed; grind
  . simp only [gif_checked_gif_has_magic_p_typed, decide_eq_true_eq]; omega
  . unfold gif_checked_parse_lsd_core_typed; dsimp only; rw [hv]; rfl
#print axioms gif_version_and_magic_header_universal

/-- Universal Theorem 6: Logical Screen Descriptor validation in `parse-lsd-core`:
    - `screen_w == 0 \/ screen_h == 0 \/ screen_w > max-dim \/ screen_h > max-dim` -> `-3`,
    - `screen_h > div-pos max-pixels screen_w` (canvas pixel bomb) -> `-9`,
    - `gct-entries > 0 /\ bg-idx >= gct-entries` -> `-3`,
    - valid LSD + GCT fit writes exact 10-slot metadata with `after-gct = pos + 13 + 3 * gct-entries`. -/
theorem gif_lsd_dims_bg_and_canvas_bomb_universal
    (buf : List Int) (pos end_ md mp : Int) (mt : List Int)
    (hver : 0 <= gif_checked_gif_version_typed buf pos end_) :
    let ver := gif_checked_gif_version_typed buf pos end_
    let sw := gif_checked_get_le16_typed buf (pos + 6)
    let sh := gif_checked_get_le16_typed buf (pos + 8)
    let packed := gif_checked_get_u8_typed buf (pos + 10)
    let bg := gif_checked_get_u8_typed buf (pos + 11)
    let gct := gif_checked_gif_color_table_entries_typed packed
    ((sw = 0 \/ sh = 0 \/ sw > md \/ sh > md) ->
      gif_checked_parse_lsd_core_typed buf pos end_ md mp mt =
        gif_checked_meta_fail_typed mt (-3)) /\
    (Not (sw = 0 \/ sh = 0 \/ sw > md \/ sh > md) ->
      sh > gif_checked_div_pos_typed mp sw ->
      gif_checked_parse_lsd_core_typed buf pos end_ md mp mt =
        gif_checked_meta_fail_typed mt (-9)) /\
    (Not (sw = 0 \/ sh = 0 \/ sw > md \/ sh > md) ->
      Not (sh > gif_checked_div_pos_typed mp sw) ->
      gct > 0 -> bg >= gct ->
      gif_checked_parse_lsd_core_typed buf pos end_ md mp mt =
        gif_checked_meta_fail_typed mt (-3)) /\
    (Not (sw = 0 \/ sh = 0 \/ sw > md \/ sh > md) ->
      Not (sh > gif_checked_div_pos_typed mp sw) ->
      Not (gct > 0 /\ bg >= gct) ->
      3 * gct <= end_ - (pos + 13) ->
      gif_checked_parse_lsd_core_typed buf pos end_ md mp mt =
        gif_checked_meta_write_typed mt ((pos + 13) + 3 * gct) ver sw sh 0 0 gct 0
          (if gct > 0 then 1 else 0) ((pos + 13) + 3 * gct)) := by
  unfold gif_checked_parse_lsd_core_typed; dsimp only; grind
#print axioms gif_lsd_dims_bg_and_canvas_bomb_universal

/-- Universal Theorem 7: truncated Global Color Table in `parse-lsd-core` and truncated
    Local Color Table in `handle-image-block` are both universally rejected with exact `-4`. -/
theorem gif_gct_and_lct_truncation_universal
    (buf : List Int) (pos cur end_ flags md mp sw sh gct mf mtp ml msb frames tpx tlzw sb fseen : Int)
    (mt : List Int) :
    (0 <= gif_checked_gif_version_typed buf pos end_ ->
      let sw0 := gif_checked_get_le16_typed buf (pos + 6)
      let sh0 := gif_checked_get_le16_typed buf (pos + 8)
      let gct0 := gif_checked_gif_color_table_entries_typed (gif_checked_get_u8_typed buf (pos + 10))
      let bg0 := gif_checked_get_u8_typed buf (pos + 11)
      Not (sw0 = 0 \/ sh0 = 0 \/ sw0 > md \/ sh0 > md) ->
      Not (sh0 > gif_checked_div_pos_typed mp sw0) ->
      Not (gct0 > 0 /\ bg0 >= gct0) ->
      end_ - (pos + 13) < 3 * gct0 ->
      gif_checked_parse_lsd_core_typed buf pos end_ md mp mt =
        gif_checked_meta_fail_typed mt (-4)) /\
    (10 <= end_ - cur ->
      let left := gif_checked_get_le16_typed buf (cur + 1)
      let top := gif_checked_get_le16_typed buf (cur + 3)
      let w := gif_checked_get_le16_typed buf (cur + 5)
      let h := gif_checked_get_le16_typed buf (cur + 7)
      let ip := gif_checked_get_u8_typed buf (cur + 9)
      let lct := gif_checked_gif_color_table_entries_typed ip
      let interlace := if aFxAndInt ip 64 = 0 then 0 else 1
      let eff := if (gif_checked_flag_set_p_typed flags 2 && decide (mf > 1)) then 1 else mf
      Not (w = 0 \/ h = 0 \/ left + w > sw \/ top + h > sh) ->
      Not (interlace = 1 /\ gif_checked_flag_set_p_typed flags 4 = true) ->
      Not (gct = 0 /\ lct = 0) ->
      frames < eff ->
      Not (h > gif_checked_div_pos_typed (mtp - tpx) w) ->
      end_ - (cur + 10) < 3 * lct ->
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-4)) := by
  unfold gif_checked_parse_lsd_core_typed gif_checked_handle_image_block_typed; dsimp only; grind
#print axioms gif_gct_and_lct_truncation_universal

/-- Universal Theorem 8: unknown block introducer (`not in {0x3B, 0x2C, 0x21}`) returns `-5`;
    EOF / missing trailer, truncated Image Descriptor (`< 10` B), and `scan-lzw-start` past `end`
    all return `-6`. -/
theorem gif_unknown_introducer_and_eof_truncation_universal
    (buf : List Int) (cur p0 end_ flags ver sw sh gct mf mtp ml msb frames tpx tlzw sb gce fseen rem : Int)
    (mt : List Int) (hrem : rem >= 0) :
    ((cur >= end_ \/ rem <= 0) ->
      gif_checked_scan_blocks_loop_typed buf cur end_ flags ver sw sh gct mf mtp ml msb
        frames tpx tlzw sb gce fseen mt rem hrem = gif_checked_meta_fail_typed mt (-6)) /\
    (cur < end_ -> rem > 0 ->
      Ne (gif_checked_get_u8_typed buf cur) 59 ->
      Ne (gif_checked_get_u8_typed buf cur) 44 ->
      Ne (gif_checked_get_u8_typed buf cur) 33 ->
      gif_checked_scan_blocks_loop_typed buf cur end_ flags ver sw sh gct mf mtp ml msb
        frames tpx tlzw sb gce fseen mt rem hrem = gif_checked_meta_fail_typed mt (-5)) /\
    (end_ - cur < 10 ->
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-6)) /\
    (p0 > end_ ->
      gif_checked_scan_lzw_start_typed buf p0 end_ ml msb sb tlzw mt =
        gif_checked_meta_fail_typed mt (-6)) := by
  refine And.intro (fun heof => ?_) (And.intro (fun hlt hrp h59 h44 h33 => ?_) (And.intro (fun h10 => by
    unfold gif_checked_handle_image_block_typed; rw [dite_eq_left h10]) (fun hp0 => by
    unfold gif_checked_scan_lzw_start_typed; rw [dite_eq_left hp0])))
  . rw [gif_checked_scan_blocks_loop_typed]; rcases heof with h | h
    . rw [dite_eq_left h]
    . split; rfl; simp only [h, reduceDIte]
  . rw [gif_checked_scan_blocks_loop_typed]; simp only [show Not (cur >= end_) by omega,
      show Not (rem <= 0) by omega, h59, h44, h33, reduceDIte]
#print axioms gif_unknown_introducer_and_eof_truncation_universal

/-- Universal Theorem 9: Image Descriptor semantic rejections (`-7`) in `handle-image-block`:
    - `w == 0 \/ h == 0 \/ left + w > screen_w \/ top + h > screen_h` (zero dim or canvas escape),
    - `interlace == 1 /\ FLAG-FORBID-INTERLACE` (bit 4),
    - `gct == 0 /\ lct == 0` (no active color table). -/
theorem gif_image_descriptor_rect_interlace_and_ct_universal
    (buf : List Int) (cur end_ flags sw sh gct mf mtp ml msb frames tpx tlzw sb fseen : Int)
    (mt : List Int) (h10 : 10 <= end_ - cur) :
    let left := gif_checked_get_le16_typed buf (cur + 1)
    let top := gif_checked_get_le16_typed buf (cur + 3)
    let w := gif_checked_get_le16_typed buf (cur + 5)
    let h := gif_checked_get_le16_typed buf (cur + 7)
    let ip := gif_checked_get_u8_typed buf (cur + 9)
    let lct := gif_checked_gif_color_table_entries_typed ip
    let interlace := if aFxAndInt ip 64 = 0 then 0 else 1
    ((w = 0 \/ h = 0 \/ left + w > sw \/ top + h > sh) ->
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-7)) /\
    (Not (w = 0 \/ h = 0 \/ left + w > sw \/ top + h > sh) ->
      interlace = 1 -> gif_checked_flag_set_p_typed flags 4 = true ->
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-7)) /\
    (Not (w = 0 \/ h = 0 \/ left + w > sw \/ top + h > sh) ->
      Not (interlace = 1 /\ gif_checked_flag_set_p_typed flags 4 = true) ->
      gct = 0 -> lct = 0 ->
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-7)) := by
  unfold gif_checked_handle_image_block_typed; dsimp only; grind
#print axioms gif_image_descriptor_rect_interlace_and_ct_universal

/-- Universal Theorem 10: Trailer (`0x3B`) handling in `scan-blocks-loop`:
    - `gce == 1` (dangling pending GCE before trailer) -> `-10`,
    - `gce != 1` and `frames < 1` (zero-frame GIF) -> `-7`,
    - `gce != 1`, `frames >= 1`, trailing bytes (`cur + 1 < end`), and `FLAG-ALLOW-TRAILING` unset -> `-12`,
    - otherwise writes exact 10-slot metadata with `rc = consumed_end = cur + 1`. -/
theorem gif_zero_frame_and_trailing_bytes_universal
    (buf : List Int) (cur end_ flags ver sw sh gct mf mtp ml msb frames tpx tlzw sb gce fseen rem : Int)
    (mt : List Int) (hrem : rem >= 0)
    (hlt : cur < end_) (hrp : rem > 0) (htr : gif_checked_get_u8_typed buf cur = 59) :
    (gce = 1 ->
      gif_checked_scan_blocks_loop_typed buf cur end_ flags ver sw sh gct mf mtp ml msb
        frames tpx tlzw sb gce fseen mt rem hrem = gif_checked_meta_fail_typed mt (-10)) /\
    (Ne gce 1 -> frames < 1 ->
      gif_checked_scan_blocks_loop_typed buf cur end_ flags ver sw sh gct mf mtp ml msb
        frames tpx tlzw sb gce fseen mt rem hrem = gif_checked_meta_fail_typed mt (-7)) /\
    (Ne gce 1 -> 1 <= frames -> gif_checked_flag_set_p_typed flags 1 = false -> cur + 1 < end_ ->
      gif_checked_scan_blocks_loop_typed buf cur end_ flags ver sw sh gct mf mtp ml msb
        frames tpx tlzw sb gce fseen mt rem hrem = gif_checked_meta_fail_typed mt (-12)) /\
    (Ne gce 1 -> 1 <= frames -> (gif_checked_flag_set_p_typed flags 1 = true \/ end_ <= cur + 1) ->
      gif_checked_scan_blocks_loop_typed buf cur end_ flags ver sw sh gct mf mtp ml msb
        frames tpx tlzw sb gce fseen mt rem hrem =
      gif_checked_meta_write_typed mt (cur + 1) ver sw sh frames tpx gct tlzw fseen (cur + 1)) := by
  rw [gif_checked_scan_blocks_loop_typed]; dsimp only; grind
#print axioms gif_zero_frame_and_trailing_bytes_universal

/-- Universal Theorem 11: LZW `min_code_size` framing hardening (`< 2 \/ > 8` -> `-8`) and
    missing LZW byte (`lzw_start >= end` -> `-6`) in `handle-image-block` (LZW framing/cap
    validation; LZW decompression and decoded palette-index bounds remain the downstream
    decoder's responsibility in `lib/gif.aln`). -/
theorem gif_lzw_min_code_size_hardening_universal
    (buf : List Int) (cur end_ flags sw sh gct mf mtp ml msb frames tpx tlzw sb fseen : Int)
    (mt : List Int) (h10 : 10 <= end_ - cur) :
    let left := gif_checked_get_le16_typed buf (cur + 1)
    let top := gif_checked_get_le16_typed buf (cur + 3)
    let w := gif_checked_get_le16_typed buf (cur + 5)
    let h := gif_checked_get_le16_typed buf (cur + 7)
    let ip := gif_checked_get_u8_typed buf (cur + 9)
    let lct := gif_checked_gif_color_table_entries_typed ip
    let interlace := if aFxAndInt ip 64 = 0 then 0 else 1
    let eff := if (gif_checked_flag_set_p_typed flags 2 && decide (mf > 1)) then 1 else mf
    let lzw_start := (cur + 10) + 3 * lct
    let mcs := gif_checked_get_u8_typed buf lzw_start
    Not (w = 0 \/ h = 0 \/ left + w > sw \/ top + h > sh) ->
    Not (interlace = 1 /\ gif_checked_flag_set_p_typed flags 4 = true) ->
    Not (gct = 0 /\ lct = 0) ->
    frames < eff ->
    Not (h > gif_checked_div_pos_typed (mtp - tpx) w) ->
    3 * lct <= end_ - (cur + 10) ->
    (lzw_start >= end_ ->
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-6)) /\
    (lzw_start < end_ -> (mcs < 2 \/ mcs > 8) ->
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-8)) := by
  unfold gif_checked_handle_image_block_typed; dsimp only; grind
#print axioms gif_lzw_min_code_size_hardening_universal

/-- Universal Theorem 12: LZW sub-block scanner (`scan-lzw-subblocks`) invariants:
    - EOF / exhausted fuel -> `-6`,
    - empty LZW sub-block stream (`sb_len == 0 /\ frame_lzw < 1`) -> `-8`,
    - clean terminator (`sb_len == 0 /\ frame_lzw >= 1`) -> advances to `p + 1`, records `total_lzw` & `sb_count`,
    - sub-block storm (`sb_count >= max_sb`) -> `-11`,
    - truncated sub-block (`sb_len > end - p - 1`) -> `-6`,
    - LZW byte cap (`sb_len > max_lzw - total_lzw`) -> `-8`. -/
theorem gif_lzw_subblocks_empty_trunc_cap_storm_universal
    (buf : List Int) (p end_ ml msb sb flzw tlzw rem : Int) (mt : List Int) (hrem : rem >= 0) :
    let sl := gif_checked_get_u8_typed buf p
    ((p >= end_ \/ rem <= 0) ->
      gif_checked_scan_lzw_subblocks_typed buf p end_ ml msb sb flzw tlzw mt rem hrem =
        gif_checked_meta_fail_typed mt (-6)) /\
    (p < end_ -> rem > 0 -> sl = 0 -> flzw < 1 ->
      gif_checked_scan_lzw_subblocks_typed buf p end_ ml msb sb flzw tlzw mt rem hrem =
        gif_checked_meta_fail_typed mt (-8)) /\
    (p < end_ -> rem > 0 -> sl = 0 -> 1 <= flzw ->
      gif_checked_scan_lzw_subblocks_typed buf p end_ ml msb sb flzw tlzw mt rem hrem =
        gif_checked_put_i64_typed
          (gif_checked_put_i64_typed (gif_checked_put_i64_typed mt 0 (p + 1)) 7 tlzw) 9 sb) /\
    (p < end_ -> rem > 0 -> Ne sl 0 -> sb >= msb ->
      gif_checked_scan_lzw_subblocks_typed buf p end_ ml msb sb flzw tlzw mt rem hrem =
        gif_checked_meta_fail_typed mt (-11)) /\
    (p < end_ -> rem > 0 -> Ne sl 0 -> sb < msb -> sl > (end_ - p) - 1 ->
      gif_checked_scan_lzw_subblocks_typed buf p end_ ml msb sb flzw tlzw mt rem hrem =
        gif_checked_meta_fail_typed mt (-6)) /\
    (p < end_ -> rem > 0 -> Ne sl 0 -> sb < msb -> sl <= (end_ - p) - 1 -> sl > ml - tlzw ->
      gif_checked_scan_lzw_subblocks_typed buf p end_ ml msb sb flzw tlzw mt rem hrem =
        gif_checked_meta_fail_typed mt (-8)) := by
  rw [gif_checked_scan_lzw_subblocks_typed]; dsimp only; grind
#print axioms gif_lzw_subblocks_empty_trunc_cap_storm_universal

/-- Universal Theorem 13: Frame count cap (`max-frames` and `FLAG-FORBID-ANIMATION` bit 2) and
    61-bit overflow-safe cumulative decoded pixel cap (`total_px + w * h > max_total_px` via
    `div-pos`) both reject with exact `-9` in `handle-image-block`. -/
theorem gif_frame_count_and_total_pixels_bomb_universal
    (buf : List Int) (cur end_ flags sw sh gct mf mtp ml msb frames tpx tlzw sb fseen : Int)
    (mt : List Int) (h10 : 10 <= end_ - cur) :
    let left := gif_checked_get_le16_typed buf (cur + 1)
    let top := gif_checked_get_le16_typed buf (cur + 3)
    let w := gif_checked_get_le16_typed buf (cur + 5)
    let h := gif_checked_get_le16_typed buf (cur + 7)
    let ip := gif_checked_get_u8_typed buf (cur + 9)
    let lct := gif_checked_gif_color_table_entries_typed ip
    let interlace := if aFxAndInt ip 64 = 0 then 0 else 1
    let eff := if (gif_checked_flag_set_p_typed flags 2 && decide (mf > 1)) then 1 else mf
    Not (w = 0 \/ h = 0 \/ left + w > sw \/ top + h > sh) ->
    Not (interlace = 1 /\ gif_checked_flag_set_p_typed flags 4 = true) ->
    Not (gct = 0 /\ lct = 0) ->
    (frames >= eff ->
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-9)) /\
    (frames < eff ->
      h > gif_checked_div_pos_typed (mtp - tpx) w ->
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-9)) /\
    (frames < eff -> 0 < w -> tpx <= mtp -> tpx + w * h > mtp ->
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-9)) := by
  dsimp only; intro hrect hint hct
  have hb := (gif_bounds_u8_le16_div_pos_universal buf 0 0 0 0 0 (gif_checked_get_le16_typed buf (cur + 5))
    (gif_checked_get_le16_typed buf (cur + 7)) (mtp - tpx)).2.2.2.2
  have p2 : frames < (if (gif_checked_flag_set_p_typed flags 2 && decide (mf > 1)) = true then 1 else mf) ->
      gif_checked_get_le16_typed buf (cur + 7) > gif_checked_div_pos_typed (mtp - tpx)
        (gif_checked_get_le16_typed buf (cur + 5)) ->
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-9) := by
    unfold gif_checked_handle_image_block_typed; dsimp only; simp only [dite_eq_ite]; grind
  refine And.intro (fun hge => ?_) (And.intro p2 (fun hf hw ht hgt => p2 hf ((hb hw (by omega)).2.mpr (by omega))))
  unfold gif_checked_handle_image_block_typed; dsimp only; simp only [dite_eq_ite]; grind
#print axioms gif_frame_count_and_total_pixels_bomb_universal

/-- Universal Theorem 14: Extension policy (`FLAG-FORBID-EXT` bit 8, `FLAG-STRICT-GIF87A` bit 16
    on GIF87a), truncated extension header (`< 2` B -> `-6`), and unknown extension label
    (`not in {249, 255, 1, 254}` -> `-10`) in `handle-ext-block`. -/
theorem gif_ext_policy_and_unknown_label_universal
    (buf : List Int) (cur end_ flags ver msb sb gce fseen : Int) (mt : List Int) :
    ((gif_checked_flag_set_p_typed flags 8 = true \/
      (gif_checked_flag_set_p_typed flags 16 = true /\ ver = 87)) ->
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-10)) /\
    (gif_checked_flag_set_p_typed flags 8 = false ->
      Not (gif_checked_flag_set_p_typed flags 16 = true /\ ver = 87) ->
      end_ - cur < 2 ->
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-6)) /\
    (gif_checked_flag_set_p_typed flags 8 = false ->
      Not (gif_checked_flag_set_p_typed flags 16 = true /\ ver = 87) ->
      2 <= end_ - cur ->
      let lbl := gif_checked_get_u8_typed buf (cur + 1)
      Ne lbl 249 -> Ne lbl 255 -> Ne lbl 1 -> Ne lbl 254 ->
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-10)) := by
  have hn : forall (h8 : gif_checked_flag_set_p_typed flags 8 = false)
      (h16 : Not (gif_checked_flag_set_p_typed flags 16 = true /\ ver = 87)),
      Not ((if _h : gif_checked_flag_set_p_typed flags 8 = true then true
        else (gif_checked_flag_set_p_typed flags 16 && decide (ver = 87))) = true) := by
    intro h8 h16; simp only [h8, Bool.false_eq_true, reduceDIte, Bool.and_eq_true, decide_eq_true_eq]; exact h16
  unfold gif_checked_handle_ext_block_typed
  refine And.intro (fun h => ?_) (And.intro (fun h8 h16 h2 => ?_) (fun h8 h16 h2 => ?_))
  . rw [dite_eq_left (by rcases h with h | h <;> simp [h])]
  . rw [dite_eq_right (hn h8 h16), dite_eq_left h2]
  . dsimp only; intro h249 h255 h1 h254
    rw [dite_eq_right (hn h8 h16), dite_eq_right (by omega)]; simp only [h249, h255, h1, h254, reduceDIte]
#print axioms gif_ext_policy_and_unknown_label_universal

/-- Universal Theorem 15: Graphic Control Extension (`0x21 0xF9`) structure and duplicate-GCE
    rejection in `handle-ext-block`:
    - duplicate GCE (`gce_pending == 1`) -> `-10`,
    - size byte `!= 4` -> `-10`, missing `0x00` terminator at `cur + 7` -> `-10`,
    - truncation (`< 3` or `< 8`) -> `-6`,
    - valid GCE -> advances to `cur + 8`, sets `gce_pending = 1`, records `fseen` bits `8 | 32`. -/
theorem gif_ext_gce_structure_and_dup_universal
    (buf : List Int) (cur end_ flags ver msb sb gce fseen : Int) (mt : List Int)
    (hf8 : gif_checked_flag_set_p_typed flags 8 = false)
    (h87 : Not (gif_checked_flag_set_p_typed flags 16 = true /\ ver = 87))
    (hge2 : 2 <= end_ - cur)
    (hlbl : gif_checked_get_u8_typed buf (cur + 1) = 249) :
    (gce = 1 ->
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-10)) /\
    (Ne gce 1 -> end_ - cur < 3 ->
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-6)) /\
    (Ne gce 1 -> 3 <= end_ - cur -> Ne (gif_checked_get_u8_typed buf (cur + 2)) 4 ->
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-10)) /\
    (Ne gce 1 -> 3 <= end_ - cur -> gif_checked_get_u8_typed buf (cur + 2) = 4 -> end_ - cur < 8 ->
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-6)) /\
    (Ne gce 1 -> 8 <= end_ - cur -> gif_checked_get_u8_typed buf (cur + 2) = 4 ->
      Ne (gif_checked_get_u8_typed buf (cur + 7)) 0 ->
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-10)) /\
    (Ne gce 1 -> 8 <= end_ - cur -> gif_checked_get_u8_typed buf (cur + 2) = 4 ->
      gif_checked_get_u8_typed buf (cur + 7) = 0 -> sb >= msb ->
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-11)) /\
    (Ne gce 1 -> 8 <= end_ - cur -> gif_checked_get_u8_typed buf (cur + 2) = 4 ->
      gif_checked_get_u8_typed buf (cur + 7) = 0 -> sb < msb ->
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_put_i64_typed
          (gif_checked_put_i64_typed
            (gif_checked_put_i64_typed
              (gif_checked_put_i64_typed mt 0 (cur + 8)) 4 1) 8 (aFxOrInt (aFxOrInt fseen 8) 32))
          9 (sb + 1)) := by
  have hn : Not ((if _h : gif_checked_flag_set_p_typed flags 8 = true then true
      else (gif_checked_flag_set_p_typed flags 16 && decide (ver = 87))) = true) := by
    simp only [hf8, Bool.false_eq_true, reduceDIte, Bool.and_eq_true, decide_eq_true_eq]; exact h87
  unfold gif_checked_handle_ext_block_typed; rw [dite_eq_right hn, dite_eq_right (by omega)]
  dsimp only; rw [dite_eq_left hlbl]; simp only [dite_eq_ite]; grind
#print axioms gif_ext_gce_structure_and_dup_universal

/-- Universal Theorem 16: Application (`0xFF`, size `!= 11` -> `-10`, `< 14` -> `-6`) and
    Plain Text (`0x01`, size `!= 12` -> `-10`, `< 15` -> `-6`) header checks in `handle-ext-block`,
    plus `scan-ext-subblocks` storm cap (`sb_count >= max_sb` -> `-11`) and truncation (`-6`). -/
theorem gif_ext_app_plaintext_and_subblock_storm_universal
    (buf : List Int) (cur p end_ flags ver msb sb gce fseen rem : Int) (mt : List Int)
    (hrem : rem >= 0)
    (hf8 : gif_checked_flag_set_p_typed flags 8 = false)
    (h87 : Not (gif_checked_flag_set_p_typed flags 16 = true /\ ver = 87)) :
    (3 <= end_ - cur -> gif_checked_get_u8_typed buf (cur + 1) = 255 ->
      Ne (gif_checked_get_u8_typed buf (cur + 2)) 11 ->
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-10)) /\
    (3 <= end_ - cur -> gif_checked_get_u8_typed buf (cur + 1) = 255 ->
      gif_checked_get_u8_typed buf (cur + 2) = 11 -> end_ - cur < 14 ->
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-6)) /\
    (3 <= end_ - cur -> gif_checked_get_u8_typed buf (cur + 1) = 1 ->
      Ne (gif_checked_get_u8_typed buf (cur + 2)) 12 ->
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-10)) /\
    (3 <= end_ - cur -> gif_checked_get_u8_typed buf (cur + 1) = 1 ->
      gif_checked_get_u8_typed buf (cur + 2) = 12 -> end_ - cur < 15 ->
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-6)) /\
    ((p >= end_ \/ rem <= 0) ->
      gif_checked_scan_ext_subblocks_typed buf p end_ msb sb mt rem hrem =
        gif_checked_meta_fail_typed mt (-6)) /\
    (p < end_ -> rem > 0 -> gif_checked_get_u8_typed buf p = 0 ->
      gif_checked_scan_ext_subblocks_typed buf p end_ msb sb mt rem hrem =
        gif_checked_put_i64_typed (gif_checked_put_i64_typed mt 0 (p + 1)) 9 sb) /\
    (p < end_ -> rem > 0 -> Ne (gif_checked_get_u8_typed buf p) 0 -> sb >= msb ->
      gif_checked_scan_ext_subblocks_typed buf p end_ msb sb mt rem hrem =
        gif_checked_meta_fail_typed mt (-11)) /\
    (p < end_ -> rem > 0 -> Ne (gif_checked_get_u8_typed buf p) 0 -> sb < msb ->
      gif_checked_get_u8_typed buf p > (end_ - p) - 1 ->
      gif_checked_scan_ext_subblocks_typed buf p end_ msb sb mt rem hrem =
        gif_checked_meta_fail_typed mt (-6)) := by
  have hn : Not ((if _h : gif_checked_flag_set_p_typed flags 8 = true then true
      else (gif_checked_flag_set_p_typed flags 16 && decide (ver = 87))) = true) := by
    simp only [hf8, Bool.false_eq_true, reduceDIte, Bool.and_eq_true, decide_eq_true_eq]; exact h87
  refine And.intro (fun h3 hl hs => ?_) (And.intro (fun h3 hl hs h14 => ?_) (And.intro (fun h3 hl hs => ?_)
    (And.intro (fun h3 hl hs h15 => ?_) ?_)))
  . unfold gif_checked_handle_ext_block_typed; rw [dite_eq_right hn, dite_eq_right (by omega)]; dsimp only; rw [hl]
    simp only [show Not ((255 : Int) = 249) by decide, show Not (end_ - cur < 3) by omega, hs, decide_false,
      Bool.not_false, reduceDIte]
  . unfold gif_checked_handle_ext_block_typed; rw [dite_eq_right hn, dite_eq_right (by omega)]; dsimp only; rw [hl]
    simp only [show Not ((255 : Int) = 249) by decide, show Not (end_ - cur < 3) by omega, hs, decide_true,
      Bool.not_true, Bool.false_eq_true, h14, reduceDIte]
  . unfold gif_checked_handle_ext_block_typed; rw [dite_eq_right hn, dite_eq_right (by omega)]; dsimp only; rw [hl]
    simp only [show Not ((1 : Int) = 249) by decide, show Not ((1 : Int) = 255) by decide,
      show Not (end_ - cur < 3) by omega, hs, decide_false, Bool.not_false, reduceDIte]
  . unfold gif_checked_handle_ext_block_typed; rw [dite_eq_right hn, dite_eq_right (by omega)]; dsimp only; rw [hl]
    simp only [show Not ((1 : Int) = 249) by decide, show Not ((1 : Int) = 255) by decide,
      show Not (end_ - cur < 3) by omega, hs, decide_true, Bool.not_true, Bool.false_eq_true, h15, reduceDIte]
  . rw [gif_checked_scan_ext_subblocks_typed]; dsimp only; simp only [dite_eq_ite]; grind
#print axioms gif_ext_app_plaintext_and_subblock_storm_universal

/-- Universal Theorem 17: wrapper equivalence linking `gif-valid?`, `gif-validate`, and
    `gif-validate-into`: `gif-valid?` is `true` iff `gif-validate > 0` (i.e., `consumed_end > 0`
    from `gif-meta-rc (gif-validate-into ... gif-meta-new)`), and `false` on every negative error. -/
theorem gif_valid_iff_validate_pos_universal
    (buf : List Int) (pos end_ flags md mp mf mtp ml msb : Int) :
    gif_checked_gif_validate_typed buf pos end_ flags md mp mf mtp ml msb =
      gif_checked_gif_meta_rc_typed
        (gif_checked_gif_validate_into_typed buf pos end_ flags md mp mf mtp ml msb
          gif_checked_gif_meta_new_typed) /\
    (gif_checked_gif_valid_p_typed buf pos end_ flags md mp mf mtp ml msb = true <->
      gif_checked_gif_validate_typed buf pos end_ flags md mp mf mtp ml msb > 0) /\
    (gif_checked_gif_valid_p_typed buf pos end_ flags md mp mf mtp ml msb = false <->
      gif_checked_gif_validate_typed buf pos end_ flags md mp mf mtp ml msb <= 0) := by
  refine And.intro rfl (And.intro ?_ ?_) <;>
    simp only [gif_checked_gif_valid_p_typed, decide_eq_true_eq, decide_eq_false_iff_not] <;> omega
#print axioms gif_valid_iff_validate_pos_universal

/-- Universal Theorem 18: `gif-encode-1x1-size = 35`, exact `-1`/`-13`/`35` specification of
    `gif-encode-1x1-check`, and universal guarantee that `gif-encode-1x1-into` leaves `dst`
    completely untouched on any invalid RGB/bounds (`-1`) or undersized buffer (`-13`). -/
theorem gif_encode_1x1_bounds_and_untouched_universal
    (r g b dst_len wp : Int) (dst : List Int) :
    gif_checked_gif_encode_1x1_size_typed = 35 /\
    ((r < 0 \/ r > 255 \/ g < 0 \/ g > 255 \/ b < 0 \/ b > 255 \/
      dst_len < 0 \/ wp < 0 \/ wp > dst_len) ->
      gif_checked_gif_encode_1x1_check_typed r g b dst_len wp = -1) /\
    (0 <= r -> r <= 255 -> 0 <= g -> g <= 255 -> 0 <= b -> b <= 255 ->
      0 <= dst_len -> 0 <= wp -> wp <= dst_len -> dst_len - wp < 35 ->
      gif_checked_gif_encode_1x1_check_typed r g b dst_len wp = -13) /\
    (0 <= r -> r <= 255 -> 0 <= g -> g <= 255 -> 0 <= b -> b <= 255 ->
      0 <= dst_len -> 0 <= wp -> wp <= dst_len -> 35 <= dst_len - wp ->
      gif_checked_gif_encode_1x1_check_typed r g b dst_len wp = 35) /\
    (gif_checked_gif_encode_1x1_check_typed r g b (aU8VecLenTyped dst) wp < 0 ->
      gif_checked_gif_encode_1x1_into_typed r g b dst wp = dst) /\
    (aU8VecLenTyped dst - wp < 35 ->
      gif_checked_gif_encode_1x1_into_typed r g b dst wp = dst) := by
  have := alien_u8Len_nonneg dst
  have hck : forall l : Int, l - wp < 35 -> gif_checked_gif_encode_1x1_check_typed r g b l wp < 0 := by
    intro l hl; unfold gif_checked_gif_encode_1x1_check_typed; simp only [dite_eq_ite, Bool.ite_true_left]
    split <;> (try split) <;> omega
  unfold gif_checked_gif_encode_1x1_into_typed
  refine And.intro (by decide) (And.intro (fun h => ?_) (And.intro (fun h0 h1 h2 h3 h4 h5 h6 h7 h8 h9 => ?_)
    (And.intro (fun h0 h1 h2 h3 h4 h5 h6 h7 h8 h9 => ?_) (And.intro (fun h => ?_) (fun h => ?_)))))
  . unfold gif_checked_gif_encode_1x1_check_typed; rw [dite_eq_left (by simp only [gif_checked_u8_ok_p_typed]; grind)]
  . unfold gif_checked_gif_encode_1x1_check_typed
    rw [dite_eq_right (by simp only [gif_checked_u8_ok_p_typed]; grind), dite_eq_left h9]
  . unfold gif_checked_gif_encode_1x1_check_typed
    rw [dite_eq_right (by simp only [gif_checked_u8_ok_p_typed]; grind), dite_eq_right (by omega)]
  . rw [dite_eq_left h]
  . rw [dite_eq_left (hck _ h)]
#print axioms gif_encode_1x1_bounds_and_untouched_universal

/-- Universal Theorem 19: `gif-encode-rect-size` invalid-dim rejection (`-1`) and positive-size
    formula, exact `-1`/`-13`/`sz` specification of `gif-encode-rect-check`, and universal
    guarantee that `gif-encode-rect-into` leaves `dst` completely untouched on any error. -/
theorem gif_encode_rect_size_check_and_untouched_universal
    (w h r0 g0 b0 r1 g1 b1 plen dst_len wp : Int) (pixels dst : List Int) :
    ((w < 1 \/ w > 65535 \/ h < 1 \/ h > 65535) ->
      gif_checked_gif_encode_rect_size_typed w h = -1) /\
    (1 <= w -> w <= 65535 -> 1 <= h -> h <= 65535 ->
      gif_checked_gif_encode_rect_size_typed w h >= 32) /\
    ((gif_checked_gif_encode_rect_size_typed w h < 0 \/
      gif_checked_u8_ok_p_typed r0 = false \/ gif_checked_u8_ok_p_typed g0 = false \/
      gif_checked_u8_ok_p_typed b0 = false \/ gif_checked_u8_ok_p_typed r1 = false \/
      gif_checked_u8_ok_p_typed g1 = false \/ gif_checked_u8_ok_p_typed b1 = false \/
      plen < w * h \/ dst_len < 0 \/ wp < 0 \/ wp > dst_len) ->
      gif_checked_gif_encode_rect_check_typed w h r0 g0 b0 r1 g1 b1 plen dst_len wp = -1) /\
    (0 <= gif_checked_gif_encode_rect_size_typed w h ->
      gif_checked_u8_ok_p_typed r0 = true -> gif_checked_u8_ok_p_typed g0 = true ->
      gif_checked_u8_ok_p_typed b0 = true -> gif_checked_u8_ok_p_typed r1 = true ->
      gif_checked_u8_ok_p_typed g1 = true -> gif_checked_u8_ok_p_typed b1 = true ->
      w * h <= plen -> 0 <= dst_len -> 0 <= wp -> wp <= dst_len ->
      dst_len - wp < gif_checked_gif_encode_rect_size_typed w h ->
      gif_checked_gif_encode_rect_check_typed w h r0 g0 b0 r1 g1 b1 plen dst_len wp = -13) /\
    (0 <= gif_checked_gif_encode_rect_size_typed w h ->
      gif_checked_u8_ok_p_typed r0 = true -> gif_checked_u8_ok_p_typed g0 = true ->
      gif_checked_u8_ok_p_typed b0 = true -> gif_checked_u8_ok_p_typed r1 = true ->
      gif_checked_u8_ok_p_typed g1 = true -> gif_checked_u8_ok_p_typed b1 = true ->
      w * h <= plen -> 0 <= dst_len -> 0 <= wp -> wp <= dst_len ->
      gif_checked_gif_encode_rect_size_typed w h <= dst_len - wp ->
      gif_checked_gif_encode_rect_check_typed w h r0 g0 b0 r1 g1 b1 plen dst_len wp =
        gif_checked_gif_encode_rect_size_typed w h) /\
    (gif_checked_gif_encode_rect_check_typed w h r0 g0 b0 r1 g1 b1
        (aU8VecLenTyped pixels) (aU8VecLenTyped dst) wp < 0 ->
      gif_checked_gif_encode_rect_into_typed w h r0 g0 b0 r1 g1 b1 pixels dst wp = dst) := by
  unfold gif_checked_gif_encode_rect_into_typed gif_checked_gif_encode_rect_check_typed
  refine And.intro (fun h => ?_) (And.intro (fun h1 h2 h3 h4 => ?_) (And.intro (fun h => ?_) (And.intro
    (fun h0 hr0 hg0 hb0 hr1 hg1 hb1 hp hd hw hwd hlt => ?_) (And.intro (fun h0 hr0 hg0 hb0 hr1 hg1 hb1 hp hd hw hwd
    hge => ?_) (fun h => ?_)))))
  . unfold gif_checked_gif_encode_rect_size_typed
    rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
  . unfold gif_checked_gif_encode_rect_size_typed gif_checked_rect_lzw_bytes_typed
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]; dsimp only
    simp only [alien_fdiv_pos_eq _ 255 (by omega), alien_fdiv_pos_eq _ 8 (by omega), alien_fdiv_pos_eq _ 2 (by omega)]
    have : 0 <= w * h := Int.mul_nonneg (by omega) (by omega)
    omega
  . simp only [dite_eq_ite, Bool.ite_true_left]
    rw [ite_eq_left (by simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq]; grind)]
  . simp only [dite_eq_ite, Bool.ite_true_left]
    rw [ite_eq_right (by simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq]; grind), ite_eq_left hlt]
  . simp only [dite_eq_ite, Bool.ite_true_left]
    rw [ite_eq_right (by simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq]; grind),
      ite_eq_right (by omega)]
  . rw [dite_eq_left h]
#print axioms gif_encode_rect_size_check_and_untouched_universal

/-- Universal Theorem 20: Immediate fail-closed error propagation in `scan-blocks-loop` and
    `gif-validate-into`: whenever `handle-image-block`, `handle-ext-block`, or `parse-lsd-core`
    returns a negative `gif-meta-rc`, the outer validator returns that exact failure `meta`
    immediately without further block scanning. -/
theorem gif_scan_blocks_error_propagation_universal
    (buf : List Int) (pos cur end_ flags ver sw sh gct md mp mf mtp ml msb frames tpx tlzw sb gce fseen rem : Int)
    (mt : List Int) (hrem : rem >= 0) :
    (cur < end_ -> rem > 0 -> gif_checked_get_u8_typed buf cur = 44 ->
      let m1 := gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
                  frames tpx tlzw sb fseen mt
      gif_checked_gif_meta_rc_typed m1 < 0 ->
      gif_checked_scan_blocks_loop_typed buf cur end_ flags ver sw sh gct mf mtp ml msb
        frames tpx tlzw sb gce fseen mt rem hrem = m1) /\
    (cur < end_ -> rem > 0 -> gif_checked_get_u8_typed buf cur = 33 ->
      let m1 := gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt
      gif_checked_gif_meta_rc_typed m1 < 0 ->
      gif_checked_scan_blocks_loop_typed buf cur end_ flags ver sw sh gct mf mtp ml msb
        frames tpx tlzw sb gce fseen mt rem hrem = m1) /\
    (10 <= aI64VecLenTyped mt ->
      gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true ->
      gif_checked_gif_flags_valid_p_typed flags = true ->
      0 <= md -> 0 <= mp -> 0 <= mf -> 0 <= mtp -> 0 <= ml -> 0 <= msb ->
      let m0 := gif_checked_parse_lsd_core_typed buf pos end_ md mp mt
      gif_checked_gif_meta_rc_typed m0 < 0 ->
      gif_checked_gif_validate_into_typed buf pos end_ flags md mp mf mtp ml msb mt = m0) := by
  refine And.intro (fun hlt hrp h44 => ?_) (And.intro (fun hlt hrp h33 => ?_) (fun hm hb hf hmd hmp hmf hmtp hml hmsb =>
    ?_)) <;> dsimp only
  . intro hneg; rw [gif_checked_scan_blocks_loop_typed]
    simp only [show Not (cur >= end_) by omega, show Not (rem <= 0) by omega, h44, reduceDIte, hneg,
      show Not ((44 : Int) = 59) by decide]
  . intro hneg; rw [gif_checked_scan_blocks_loop_typed]
    simp only [show Not (cur >= end_) by omega, show Not (rem <= 0) by omega, h33, reduceDIte, hneg,
      show Not ((33 : Int) = 59) by decide, show Not ((33 : Int) = 44) by decide]
  . intro hneg; unfold gif_checked_gif_validate_into_typed
    rw [dite_eq_right (by omega), dite_eq_right (by simp only [hb, hf, Bool.not_true, Bool.false_eq_true, reduceDIte,
      show Not (md < 0) by omega, show Not (mp < 0) by omega, show Not (mf < 0) by omega,
      show Not (mtp < 0) by omega, show Not (ml < 0) by omega, decide_eq_true_eq]; omega)]
    dsimp only; rw [dite_eq_left hneg]
#print axioms gif_scan_blocks_error_propagation_universal

/-! ## Section 3: Concrete End-to-End Witness Theorems (Theorems 21..23) -/

/-- Concrete Witness Theorem 21: Canonical `gif-encode-1x1-into` over a `0xAA`-filled (`170`)
    35-byte buffer produces the exact 35-byte GIF89a wire stream, preserves `0xAA` prefix canary
    bytes at `wp = 5`, and round-trips through `gif-validate-into` with exact 10-slot metadata
    `[35, 89, 1, 1, 1, 1, 2, 2, 1, 35]` (`rc = 35 > 0`, `gif-valid? = true`). -/
theorem witness_gif_encode_1x1_roundtrip :
    let enc := gif_checked_gif_encode_1x1_into_typed 255 128 64 (List.replicate 35 170) 0
    let enc_off := gif_checked_gif_encode_1x1_into_typed 255 128 64 (List.replicate 40 170) 5
    let mt := gif_checked_gif_validate_into_typed enc 0 35 0 64 4096 16 4096 1024 64
                gif_checked_gif_meta_new_typed
    enc.length = 35 /\
    gif_checked_get_u8_typed enc_off 0 = 170 /\
    gif_checked_get_u8_typed enc_off 4 = 170 /\
    gif_checked_gif_has_magic_p_typed enc_off 5 40 = true /\
    mt = [35, 89, 1, 1, 1, 1, 2, 2, 1, 35] /\
    gif_checked_gif_valid_p_typed enc 0 35 0 64 4096 16 4096 1024 64 = true := by
  have henc : gif_checked_gif_encode_1x1_into_typed 255 128 64 (List.replicate 35 170) 0 =
      [71, 73, 70, 56, 57, 97, 1, 0, 1, 0, 128, 0, 0, 255, 128, 64, 0, 0, 0,
       44, 0, 0, 0, 0, 1, 0, 1, 0, 0, 2, 2, 68, 1, 0, 59] := by decide +kernel
  dsimp only; rw [henc]; decide +kernel
#print axioms witness_gif_encode_1x1_roundtrip

/-- Concrete Witness Theorem 22: Canonical `gif-encode-rect-into` for a `2x2` 2-color image
    produces exact size `36`, writes all 36 bytes over a `0xAA`-filled buffer, and round-trips
    through `gif-validate-into` with exact 10-slot metadata
    `[36, 89, 2, 2, 1, 4, 2, 3, 1, 36]` (`rc = 36 > 0`, `gif-valid? = true`). -/
theorem witness_gif_encode_rect_roundtrip :
    let enc := gif_checked_gif_encode_rect_into_typed 2 2 255 0 0 0 0 255
                 [0, 1, 1, 0] (List.replicate 36 170) 0
    let mt := gif_checked_gif_validate_into_typed enc 0 36 0 64 4096 16 4096 1024 64
                gif_checked_gif_meta_new_typed
    gif_checked_gif_encode_rect_size_typed 2 2 = 36 /\
    enc.length = 36 /\
    mt = [36, 89, 2, 2, 1, 4, 2, 3, 1, 36] /\
    gif_checked_gif_valid_p_typed enc 0 36 0 64 4096 16 4096 1024 64 = true := by
  have henc : gif_checked_gif_encode_rect_into_typed 2 2 255 0 0 0 0 255 [0, 1, 1, 0] (List.replicate 36 170) 0 =
      [71, 73, 70, 56, 57, 97, 2, 0, 2, 0, 128, 0, 0, 255, 0, 0, 0, 0, 255,
       44, 0, 0, 0, 0, 2, 0, 2, 0, 0, 2, 3, 68, 24, 20, 0, 59] := by decide +kernel
  dsimp only; rw [henc]; decide +kernel
#print axioms witness_gif_encode_rect_roundtrip

private def gif89aExtWitnessBytes : List Int :=
  -- 6B magic ("GIF89a") + 7B LSD (1x1, 2-color GCT) + 6B GCT = 19B
  [71, 73, 70, 56, 57, 97,
   1, 0, 1, 0, 128, 0, 0,
   255, 0, 0, 0, 255, 0,
   -- 8B GCE (0x21 0xF9 0x04 packed delay_lo delay_hi transp 0x00)
   33, 249, 4, 0, 10, 0, 0, 0,
   -- 6B Comment Extension (0x21 0xFE 0x02 'O' 'K' 0x00)
   33, 254, 2, 79, 75, 0,
   -- 19B Application Extension (0x21 0xFF 0x0B "NETSCAPE2.0" 0x03 0x01 0x00 0x00 0x00)
   33, 255, 11, 78, 69, 84, 83, 67, 65, 80, 69, 50, 46, 48, 3, 1, 0, 0, 0,
   -- 10B Image Descriptor (1x1) + 5B LZW + 1B Trailer (0x3B) = 16B; total = 68B
   44, 0, 0, 0, 0, 1, 0, 1, 0, 0,
   2, 2, 68, 1, 0, 59]

private theorem witness_gif89a_ext_buf_exists :
    exists buf : List Int, buf = gif89aExtWitnessBytes /\ buf.length = 68 :=
  Exists.intro gif89aExtWitnessBytes (And.intro rfl (by decide))

private noncomputable def witness_gif89a_ext_buf : List Int :=
  Classical.choose witness_gif89a_ext_buf_exists

/-- Concrete Witness Theorem 23: Valid 68-byte GIF89a containing Graphic Control Extension
    (`0x21 0xF9`), Comment Extension (`0x21 0xFE`), Application Extension (`0x21 0xFF`,
    `"NETSCAPE2.0"`), 1x1 Image Descriptor, and `0x3B` trailer validates cleanly with exact
    10-slot metadata `[68, 89, 1, 1, 1, 1, 2, 2, 233, 68]` (`rc = 68 > 0`, `gif-valid? = true`). -/
theorem witness_gif89a_with_gce_comment_app_ext_valid :
    let buf := witness_gif89a_ext_buf
    let mt := gif_checked_gif_validate_into_typed buf 0 68 0 64 4096 16 4096 1024 64
                gif_checked_gif_meta_new_typed
    buf.length = 68 /\
    mt = [68, 89, 1, 1, 1, 1, 2, 2, 233, 68] /\
    gif_checked_gif_valid_p_typed buf 0 68 0 64 4096 16 4096 1024 64 = true := by
  rw [show witness_gif89a_ext_buf = gif89aExtWitnessBytes from
    (Classical.choose_spec witness_gif89a_ext_buf_exists).1]
  decide +kernel
#print axioms witness_gif89a_with_gce_comment_app_ext_valid

end GifCheckedProof
