-- @alien-proof: extracted
/-
  EbmlCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, zero custom axioms,
  pure typed extraction) formal proofs for `lib/ebml_checked.aln` (EBML v1 RFC 8794
  and Matroska/WebM container anti-CVE validator and canonical single-track encoder),
  extracted mechanically into `EbmlCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import EbmlCheckedExtracted

namespace EbmlCheckedProof
open AlienPrelude EbmlCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Framing policy and state transport -/
/-- The uint decoder's overflow sentinel is a size-policy failure only for
    a full eight-byte TrackNumber. Zero and invalid widths stay malformed. -/
theorem ebml_track_number_policy_universal (buf : List Int) (p n : Int) :
    (16 ≤ ebml_checked_get_u8_typed buf p →
      ebml_checked_te_child_error_typed 215 0 (ebml_checked_read_ebml_uint_typed buf p 8) 8 false = -9) ∧
    (8 < n → ebml_checked_te_child_error_typed 215 0 (ebml_checked_read_ebml_uint_typed buf p n) n false = -7) ∧
    ebml_checked_te_child_error_typed 215 0 0 8 false = -7 ∧
    ebml_checked_te_child_error_typed 215 0 0 0 false = -7 ∧
    ebml_checked_te_child_error_typed 215 0 (-1) 8 false = -9 ∧
    ebml_checked_te_child_error_typed 131 0 (-1) 8 false = -7 := by
  refine ⟨?_, ?_, by decide, by decide, by decide, by decide⟩
  · intro h
    have hov : ebml_checked_read_ebml_uint_typed buf p 8 = -1 := by
      simp only [ebml_checked_read_ebml_uint_typed, h, decide_true, Int.reduceLT, Int.reduceEq,
        decide_false, Bool.false_or, Bool.true_and, Bool.false_eq_true, ↓reduceDIte]
      <;> decide
    rw [hov]; decide
  · intro hn
    have hov : ebml_checked_read_ebml_uint_typed buf p n = -1 := by
      simp only [ebml_checked_read_ebml_uint_typed, hn, decide_true, Bool.or_true, ↓reduceDIte]
    rw [hov]
    simp only [ebml_checked_te_child_error_typed, ebml_checked_te_child_bad_p_typed,
      show n ≠ 8 by omega, show n ≠ 0 by omega, decide_false, Bool.and_false, Bool.false_and,
      Int.reduceEq, Bool.false_eq_true, Int.reduceLE, decide_true, Bool.or_true, ↓reduceDIte]
    <;> decide

/-- Every successful TrackEntry step forwards all six independent mask slots. -/
theorem ebml_tracks_resume_universal (b m out : List Int)
    (c e w me mt md d0 d1 d2 l0 l1 l2 r ir sr dp sz : Int)
    (hc : c < e) (hr : 0 < r) (hd : 3 ≤ md) (he : ebml_checked_get_i64_typed m 9 < me)
    (hi : ebml_checked_ebml_read_vint_id_at_typed b c e = ir) (hi0 : 0 ≤ ir)
    (hid : ebml_checked_div_pos_typed ir 8 = 174)
    (hs : ebml_checked_read_size_packed_typed b (c + aFxAndInt ir 7) e w = sr) (hs0 : 0 ≤ sr)
    (hp : c + aFxAndInt ir 7 + aFxAndInt sr 15 = dp) (hn : ebml_checked_div_pos_typed sr 16 = sz)
    (hf : sz ≤ e - dp)
    (ho : ebml_checked_step_tracks_child_typed b 174 dp (dp + sz) w me mt md d0 d1 d2 l0 l1 l2
      (ebml_checked_inc_i64_typed m 9) sz = out) (hok : 0 ≤ ebml_checked_get_i64_typed out 0) :
    ebml_checked_scan_tracks_loop_typed b c e w me mt md d0 d1 d2 l0 l1 l2 m r (by omega) =
    ebml_checked_scan_tracks_loop_typed b (dp + sz) e w me mt md
      (ebml_checked_get_i64_typed out 1) (ebml_checked_get_i64_typed out 2) (ebml_checked_get_i64_typed out 3)
      (ebml_checked_get_i64_typed out 4) (ebml_checked_get_i64_typed out 5) (ebml_checked_get_i64_typed out 7)
      out (r - 1) (by omega) := by
  rw [ebml_checked_scan_tracks_loop_typed]
  simp only [Int.not_le.mpr hc, Int.not_le.mpr hr, Int.not_lt.mpr hd, Int.not_le.mpr he, hi, Int.not_lt.mpr hi0, hid,
    hs, Int.not_lt.mpr hs0, show ¬ sr < -100 by omega, hp, hn, Int.not_lt.mpr hf, ho, Int.not_lt.mpr hok,
    ebml_checked_late_crc_p_typed, Int.reduceEq, decide_false, Bool.false_and, Bool.false_eq_true, ↓reduceDIte]

/-- The Segment continuation uses the six post-Tracks masks, then restores
    DocType, versions and Cluster count without overwriting any transported bit. -/
theorem ebml_segment_masks_universal (b m out : List Int)
    (c start e stop flags w me mt md mb d0 d1 d2 l0 l1 l2 seen r ir sr dp sz : Int) (unk : Bool)
    (hc : c < e) (hr : 0 < r) (hd : 2 ≤ md) (he : ebml_checked_get_i64_typed m 9 < me)
    (hi : ebml_checked_ebml_read_vint_id_at_typed b c e = ir) (hi0 : 0 ≤ ir)
    (hid : ebml_checked_div_pos_typed ir 8 = 374648427) (ht : ebml_checked_flag_set_p_typed seen 2 = false)
    (hs : ebml_checked_read_size_packed_typed b (c + aFxAndInt ir 7) e w = sr) (hs0 : 0 ≤ sr)
    (hp : c + aFxAndInt ir 7 + aFxAndInt sr 15 = dp) (hn : ebml_checked_div_pos_typed sr 16 = sz)
    (hf : sz ≤ e - dp)
    (ho : ebml_checked_step_segment_child_typed b 374648427 dp (dp + sz) sz false w me mt md mb false
      d0 d1 d2 l0 l1 l2 (ebml_checked_inc_i64_typed m 9) = out) (hok : 0 ≤ ebml_checked_get_i64_typed out 0) :
    ebml_checked_scan_segment_loop_typed b c start e stop flags w me mt md mb d0 d1 d2 l0 l1 l2 seen unk m r (by omega) =
    ebml_checked_scan_segment_loop_typed b (dp + sz) start e stop flags w me mt md mb
      (ebml_checked_get_i64_typed out 1) (ebml_checked_get_i64_typed out 2) (ebml_checked_get_i64_typed out 3)
      (ebml_checked_get_i64_typed out 4) (ebml_checked_get_i64_typed out 5) (ebml_checked_get_i64_typed out 7)
      (aFxOrInt seen 2) unk
      (ebml_checked_put_i64_typed (ebml_checked_put_i64_typed (ebml_checked_put_i64_typed
        (ebml_checked_put_i64_typed out 1 (ebml_checked_get_i64_typed m 1)) 2 (ebml_checked_get_i64_typed m 2))
        3 (ebml_checked_get_i64_typed m 3)) 7 (ebml_checked_get_i64_typed m 7)) (r - 1) (by omega) := by
  rw [ebml_checked_scan_segment_loop_typed]
  cases unk <;> simp only [Int.not_le.mpr hc, Int.not_le.mpr hr, Int.not_lt.mpr hd, Int.not_le.mpr he, hi, Int.not_lt.mpr hi0,
    hid, ht, show ebml_checked_top_level_id_p_typed 374648427 = false by decide, hs, show sr ≠ -4 by omega,
    show ¬ sr < -100 by omega, hp, hn, Int.not_lt.mpr hf, ho, Int.not_lt.mpr hok, show aFxOrInt 0 2 = 2 by decide,
    Int.reduceEq, decide_false, Bool.false_and, Bool.true_and, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]

/-- After a valid SimpleBlock, preserve all six independent masks for the next block. -/
private theorem simple_block_resume (b m : List Int)
    (c e w me md mb d0 d1 d2 l0 l1 l2 r ir sr dp sz : Int) (unk ts tracks : Bool)
    (hc : c < e) (hr : 0 < r) (hd : 3 ≤ md) (he : ebml_checked_get_i64_typed m 9 < me)
    (hi : ebml_checked_ebml_read_vint_id_at_typed b c e = ir) (hi0 : 0 ≤ ir)
    (hid : ebml_checked_div_pos_typed ir 8 = 163)
    (hs : ebml_checked_read_size_packed_typed b (c + aFxAndInt ir 7) e w = sr) (hs0 : 0 ≤ sr)
    (hp : c + aFxAndInt ir 7 + aFxAndInt sr 15 = dp) (hn : ebml_checked_div_pos_typed sr 16 = sz)
    (hf : sz ≤ e - dp)
    (hok : 0 ≤ ebml_checked_validate_block_payload_typed b dp (dp + sz) mb true tracks d0 d1 d2 l0 l1 l2) :
    ebml_checked_scan_cluster_loop_typed b c e w me md mb unk ts tracks d0 d1 d2 l0 l1 l2 m r (by omega) =
    ebml_checked_scan_cluster_loop_typed b (dp + sz) e w me md mb unk ts tracks d0 d1 d2 l0 l1 l2
      (ebml_checked_inc_i64_typed (ebml_checked_inc_i64_typed m 9) 8) (r - 1) (by omega) := by
  rw [ebml_checked_scan_cluster_loop_typed]
  cases unk <;> simp only [Int.not_le.mpr hc, Int.not_le.mpr hr, Int.not_lt.mpr hd, Int.not_le.mpr he,
    hi, Int.not_lt.mpr hi0, hid, show ebml_checked_seg_level_id_p_typed 163 = false by decide,
    show ebml_checked_top_level_id_p_typed 163 = false by decide, hs, Int.not_lt.mpr hs0,
    show ¬ sr < -100 by omega, hp, hn, Int.not_lt.mpr hf, Int.not_lt.mpr hok,
    decide_false, Bool.false_eq_true, ↓reduceDIte]

/-- A Void in any opaque-child branch changes only cursor, fuel and element count. -/
theorem ebml_opaque_resume_universal (b m : List Int)
    (c e w me md mb d0 d1 d2 l0 l1 l2 cnt r ir sr dp sz : Int) (unk ts tracks : Bool)
    (hc : c < e) (hr : 0 < r) (he : ebml_checked_get_i64_typed m 9 < me)
    (hi : ebml_checked_ebml_read_vint_id_at_typed b c e = ir) (hi0 : 0 ≤ ir)
    (hid : ebml_checked_div_pos_typed ir 8 = 236)
    (hs : ebml_checked_read_size_packed_typed b (c + aFxAndInt ir 7) e w = sr) (hs0 : 0 ≤ sr)
    (hp : c + aFxAndInt ir 7 + aFxAndInt sr 15 = dp) (hn : ebml_checked_div_pos_typed sr 16 = sz)
    (hf : sz ≤ e - dp) :
    (4 ≤ md → ebml_checked_scan_blockgroup_loop_typed b c e w me md mb tracks d0 d1 d2 l0 l1 l2 cnt m r (by omega) =
      ebml_checked_scan_blockgroup_loop_typed b (dp + sz) e w me md mb tracks d0 d1 d2 l0 l1 l2 cnt
        (ebml_checked_inc_i64_typed m 9) (r - 1) (by omega)) ∧
    (3 ≤ md → ebml_checked_scan_cluster_loop_typed b c e w me md mb unk ts tracks d0 d1 d2 l0 l1 l2 m r (by omega) =
      ebml_checked_scan_cluster_loop_typed b (dp + sz) e w me md mb unk ts tracks d0 d1 d2 l0 l1 l2
        (ebml_checked_inc_i64_typed m 9) (r - 1) (by omega)) ∧
    (2 ≤ md → 0 ≤ sz → ∀ start stop flags mt seen : Int,
      0 ≤ ebml_checked_get_i64_typed (ebml_checked_inc_i64_typed m 9) 0 →
      ebml_checked_scan_segment_loop_typed b c start e stop flags w me mt md mb d0 d1 d2 l0 l1 l2 seen unk m r (by omega) =
      ebml_checked_scan_segment_loop_typed b (dp + sz) start e stop flags w me mt md mb d0 d1 d2 l0 l1 l2
        (aFxOrInt seen 0) unk (ebml_checked_inc_i64_typed m 9) (r - 1) (by omega)) := by
  refine ⟨?_, ?_, ?_⟩ <;> intro hd
  · rw [ebml_checked_scan_blockgroup_loop_typed]
    simp only [Int.not_le.mpr hc, Int.not_le.mpr hr, Int.not_lt.mpr hd, Int.not_le.mpr he, hi, Int.not_lt.mpr hi0, hid,
      hs, Int.not_lt.mpr hs0, show ¬ sr < -100 by omega, hp, hn, Int.not_lt.mpr hf, ebml_checked_late_crc_p_typed,
      Int.reduceEq, decide_false, Bool.false_or, Bool.false_and, Bool.false_eq_true, ↓reduceDIte]
  · rw [ebml_checked_scan_cluster_loop_typed]
    cases unk <;> simp only [Int.not_le.mpr hc, Int.not_le.mpr hr, Int.not_lt.mpr hd, Int.not_le.mpr he, hi, Int.not_lt.mpr hi0,
      hid, show ebml_checked_seg_level_id_p_typed 236 = false by decide,
      show ebml_checked_top_level_id_p_typed 236 = false by decide, hs, Int.not_lt.mpr hs0, show ¬ sr < -100 by omega,
      hp, hn, Int.not_lt.mpr hf, ebml_checked_late_crc_p_typed, Int.reduceEq, decide_false, Bool.false_and,
      Bool.false_eq_true, ↓reduceDIte]

  · intro hsz start stop flags mt seen hok
    rw [ebml_checked_scan_segment_loop_typed]
    cases unk <;> simp only [Int.not_le.mpr hc, Int.not_le.mpr hr, Int.not_lt.mpr hd, Int.not_le.mpr he,
      hi, Int.not_lt.mpr hi0, hid, show ebml_checked_top_level_id_p_typed 236 = false by decide,
      hs, show sr ≠ -4 by omega, show ¬ sr < -100 by omega, hp, hn, Int.not_lt.mpr hf,
      ebml_checked_step_segment_child_typed, Int.not_lt.mpr hsz, Int.not_lt.mpr hok,
      show aFxOrInt 0 0 = 0 by decide, Int.reduceEq, Int.reduceLT, decide_false, decide_true,
      Bool.not_false, Bool.not_true, Bool.true_and, Bool.and_false, Bool.false_and, Bool.false_eq_true, ↓reduceDIte]

/-- The fuel starts at the parent byte length and falls by one per child. Since a child
    occupies at least two bytes, equality holds only at the first child. -/
private theorem late_crc_iff (id c e r : Int) :
    ebml_checked_late_crc_p_typed id c e r = true ↔ id = 191 ∧ e - c ≠ r := by
  simp only [ebml_checked_late_crc_p_typed, Bool.and_eq_true, Bool.not_eq_true',
    decide_eq_true_eq, decide_eq_false_iff_not]

/-- A well-sized CRC is still illegal after any child, including another CRC.
    The inner masters use remaining fuel; Segment instead compares the data offset. -/
private theorem late_crc_rejected (b m : List Int)
    (c e w me mt md mb d0 d1 d2 l0 l1 l2 seen tn off cnt r ir sr dp : Int) (unk ts tracks : Bool)
    (hc : c < e) (hr : 0 < r) (he : ebml_checked_get_i64_typed m 9 < me)
    (hi : ebml_checked_ebml_read_vint_id_at_typed b c e = ir) (hi0 : 0 ≤ ir)
    (hid : ebml_checked_div_pos_typed ir 8 = 191)
    (hs : ebml_checked_read_size_packed_typed b (c + aFxAndInt ir 7) e w = sr) (hs0 : 0 ≤ sr)
    (hp : c + aFxAndInt ir 7 + aFxAndInt sr 15 = dp) (hn : ebml_checked_div_pos_typed sr 16 = 4)
    (hf : 4 ≤ e - dp) :
    let m1 := ebml_checked_inc_i64_typed m 9
    let m2 := ebml_checked_put_tracks_masks_typed m1 d0 d1 d2 l0 l1 l2
    (e - c ≠ r →
      (3 ≤ md → ebml_checked_scan_info_loop_typed b c e w me md ts m r (by omega) = ebml_checked_meta_fail_typed m (-7)) ∧
      (4 ≤ md → ebml_checked_scan_track_entry_loop_typed b c e w me md seen tn off m r (by omega) = ebml_checked_meta_fail_typed m1 (-7)) ∧
      (3 ≤ md → 0 ≤ ebml_checked_get_i64_typed m2 0 →
        ebml_checked_scan_tracks_loop_typed b c e w me mt md d0 d1 d2 l0 l1 l2 m r (by omega) = ebml_checked_meta_fail_typed m2 (-7)) ∧
      (4 ≤ md → ebml_checked_scan_blockgroup_loop_typed b c e w me md mb tracks d0 d1 d2 l0 l1 l2 cnt m r (by omega) =
        ebml_checked_meta_fail_typed m1 (-11)) ∧
      (3 ≤ md → ebml_checked_scan_cluster_loop_typed b c e w me md mb unk ts tracks d0 d1 d2 l0 l1 l2 m r (by omega) =
        ebml_checked_meta_fail_typed m1 (-11))) ∧
    (2 ≤ md → 0 ≤ ebml_checked_get_i64_typed m1 0 → ∀ start stop flags : Int, c ≠ start →
      ebml_checked_scan_segment_loop_typed b c start e stop flags w me mt md mb d0 d1 d2 l0 l1 l2 seen unk m r (by omega) =
        ebml_checked_meta_fail_typed m1 (-7)) := by
  dsimp only
  constructor
  · intro hlate
    have hcrc := (late_crc_iff 191 c e r).mpr ⟨rfl, hlate⟩
    refine ⟨?_, ?_, ?_, ?_, ?_⟩ <;> intro hd
    all_goals first
      | rw [ebml_checked_scan_info_loop_typed]
      | rw [ebml_checked_scan_track_entry_loop_typed]
      | intro hok; rw [ebml_checked_scan_tracks_loop_typed]
      | rw [ebml_checked_scan_blockgroup_loop_typed]
      | rw [ebml_checked_scan_cluster_loop_typed]
    all_goals simp only [Int.not_le.mpr hc, Int.not_le.mpr hr, Int.not_lt.mpr hd, Int.not_le.mpr he,
      hi, Int.not_lt.mpr hi0, hid, hs, Int.not_lt.mpr hs0, show ¬ sr < -100 by omega, hp, hn,
      Int.not_lt.mpr hf, hcrc, ebml_checked_info_child_bad_p_typed, ebml_checked_te_child_error_typed,
      ebml_checked_step_tracks_child_typed, Int.reduceEq, Int.reduceLT, decide_false, decide_true,
      Bool.false_or, Bool.not_true, Bool.false_and, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]
    · rw [dite_eq_right (Int.not_lt.mpr (by assumption))]
    · cases unk <;> simp only [show ebml_checked_seg_level_id_p_typed 191 = false by decide,
        show ebml_checked_top_level_id_p_typed 191 = false by decide, Bool.false_eq_true, ↓reduceDIte]
  · intro hd hok start stop flags hlate
    rw [ebml_checked_scan_segment_loop_typed]
    cases unk <;> simp only [Int.not_le.mpr hc, Int.not_le.mpr hr, Int.not_lt.mpr hd, Int.not_le.mpr he,
      hi, Int.not_lt.mpr hi0, hid, show ebml_checked_top_level_id_p_typed 191 = false by decide,
      hs, show sr ≠ -4 by omega, show ¬ sr < -100 by omega, hp, hn, Int.not_lt.mpr hf,
      ebml_checked_step_segment_child_typed, Int.not_lt.mpr hok, hlate, Int.reduceEq, Int.reduceLT,
      decide_false, decide_true, Bool.not_false, Bool.not_true, Bool.true_and, Bool.and_false,
      Bool.false_and, Bool.false_eq_true, ↓reduceDIte]

/-- An unknown Cluster reports its own stopping offset, not the enclosing Segment end. -/
theorem ebml_unknown_cluster_resume_universal (b m out : List Int)
    (p e w me mt md mb d0 d1 d2 l0 l1 l2 : Int) (tracks : Bool) (hp : p ≤ e)
    (ho : ebml_checked_scan_cluster_loop_typed b p e w me md mb true false tracks d0 d1 d2 l0 l1 l2 m
      (e - p) (by omega) = out) (hok : 0 ≤ ebml_checked_get_i64_typed out 0) :
    ebml_checked_step_segment_child_typed b 524531317 p e (-1) true w me mt md mb tracks d0 d1 d2 l0 l1 l2 m =
      ebml_checked_put_i64_typed (ebml_checked_inc_i64_typed out 7) 4 (ebml_checked_get_i64_typed out 5) := by
  unfold ebml_checked_step_segment_child_typed
  rw [dite_eq_left rfl, dite_eq_right (Int.not_lt.mpr hp), ho, dite_eq_right (Int.not_lt.mpr hok), dite_eq_left rfl]

/-- Once the header succeeds and the framing guards hold, preserve the exact
    ID error; a malformed Segment size has its own distinct -4 result. -/
theorem ebml_segment_errors_universal (b m h : List Int) (n me mt md mb hs dp ir : Int)
    (hm : 10 ≤ aI64VecLenTyped m) (hb : ebml_checked_check_bounds_typed (aU8VecLenTyped b) 0 n = true)
    (he : 0 < me) (ht : 0 < mt) (hd : 0 < md) (hx : 0 < mb)
    (hmagic : ebml_checked_ebml_has_magic_p_typed b 0 n = true) (hl : 4 < n)
    (hsr : 0 ≤ ebml_checked_read_size_packed_typed b 4 n 8)
    (hp : 4 + aFxAndInt (ebml_checked_read_size_packed_typed b 4 n 8) 15 = dp)
    (hz : ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed b 4 n 8) 16 = hs)
    (hz0 : 0 ≤ hs) (hf : dp + hs < n)
    (hh : ebml_checked_scan_ebml_header_loop_typed b dp (dp + hs) me md 0 0 1 1 1 8 1 m hs hz0 = h)
    (hok : 0 ≤ ebml_checked_get_i64_typed h 0)
    (hi : ebml_checked_ebml_read_vint_id_at_typed b (dp + hs) n = ir) :
    let out := ebml_checked_ebml_validate_into_typed b 0 n 0 me mt md mb m
    (ir < 0 → out = ebml_checked_meta_fail_typed h ir) ∧
    (0 ≤ ir → ebml_checked_div_pos_typed ir 8 = 408125543 → ebml_checked_get_i64_typed h 9 < me →
      ebml_checked_read_size_packed_typed b (dp + hs + aFxAndInt ir 7) n (ebml_checked_get_i64_typed h 4) = -4 →
      out = ebml_checked_meta_fail_typed h (-4)) := by
  dsimp only
  unfold ebml_checked_ebml_validate_into_typed
  simp only [Int.not_lt.mpr hm, hb, show ebml_checked_ebml_flags_valid_p_typed 0 = true by decide,
    Int.not_le.mpr he, Int.not_le.mpr ht, Int.not_le.mpr hd, Int.not_le.mpr hx, hmagic, Int.zero_add, Int.not_le.mpr hl,
    show ¬ ebml_checked_read_size_packed_typed b 4 n 8 < -100 by omega, Int.not_lt.mpr hsr, hp, hz,
    show ¬ hs > n - dp by omega, hh, Int.not_lt.mpr hok, show ebml_checked_flag_set_p_typed 0 1 = false by decide,
    show ebml_checked_flag_set_p_typed 0 2 = false by decide, Int.not_le.mpr hf, hi, decide_false, Bool.not_true,
    Bool.false_or, Bool.false_and, Bool.false_eq_true, ↓reduceDIte]
  constructor
  · intro hneg; rw [dite_eq_left hneg]
  · intro hi0 hid hec hsize
    simp only [Int.not_lt.mpr hi0, hid, Int.not_le.mpr hec, hsize, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]

/-! ## Section 1: Private Vector, Arithmetic, Bitwise, and Witness Buffer Helpers -/

private theorem ite_bool_or (a b : Bool) : (if _h : a = true then true else b) = (a || b) := by
  cases a <;> rfl

private theorem dite_true_eq_true (P : Prop) [Decidable P] (b : Bool) :
    (if _h : P then true else b) = true ↔ P ∨ b = true := by
  by_cases h : P <;> simp [h]

private theorem i64Len_nonneg (xs : List Int) : 0 ≤ aI64VecLenTyped xs := by
  unfold aI64VecLenTyped
  exact Int.natCast_nonneg _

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
    aI64VecLenTyped (ebml_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold ebml_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (ebml_checked_put_i64_typed mt i v) i = v := by
  unfold ebml_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (ebml_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold ebml_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem get_i64_in_bounds (mt : List Int) (i : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    ebml_checked_get_i64_typed mt i = aI64VecRefTyped mt i := by
  unfold ebml_checked_get_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem inc_i64_len (mt : List Int) (i : Int) :
    aI64VecLenTyped (ebml_checked_inc_i64_typed mt i) = aI64VecLenTyped mt := by
  unfold ebml_checked_inc_i64_typed; exact put_i64_len mt i _

private theorem inc_i64_ref_same (mt : List Int) (i : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (ebml_checked_inc_i64_typed mt i) i = aI64VecRefTyped mt i + 1 := by
  unfold ebml_checked_inc_i64_typed
  rw [put_i64_ref_same mt i _ h0 h1, get_i64_in_bounds mt i h0 h1]

private theorem inc_i64_ref_ne (mt : List Int) (i j : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (ebml_checked_inc_i64_typed mt i) j = aI64VecRefTyped mt j := by
  unfold ebml_checked_inc_i64_typed; exact put_i64_ref_ne mt i j _ hj hne

private theorem meta_rc_in_bounds (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    ebml_checked_ebml_meta_rc_typed mt = aI64VecRefTyped mt 0 := by
  unfold ebml_checked_ebml_meta_rc_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  exact get_i64_in_bounds mt 0 (by omega) (by omega)

private theorem clear_short_meta_loop_len (mt : List Int) (i rem : Int) (hrem : rem ≥ 0) :
    aI64VecLenTyped (ebml_checked_clear_short_meta_loop_typed mt i rem hrem) = aI64VecLenTyped mt := by
  fun_induction ebml_checked_clear_short_meta_loop_typed mt i rem hrem
  · rfl
  · rfl
  · rename_i ih
    rw [ih, put_i64_len]

private theorem clear_short_meta_loop_ref (mt : List Int) (i rem : Int) (hrem : rem ≥ 0) (j : Int)
    (hi0 : 0 ≤ i) (hj0 : i ≤ j) (hj1 : j < i + rem) (hjn : j < aI64VecLenTyped mt) :
    aI64VecRefTyped (ebml_checked_clear_short_meta_loop_typed mt i rem hrem) j = -1 := by
  fun_induction ebml_checked_clear_short_meta_loop_typed mt i rem hrem generalizing j
  · omega
  · omega
  · rename_i mt1 i1 rem1 hrem1 _ _ ih
    by_cases hjeq : j = i1
    · subst hjeq
      have hne_loop : ∀ (m : List Int) (i2 r2 : Int) (hr2 : r2 ≥ 0) (k : Int),
          0 ≤ k → k < i2 →
          aI64VecRefTyped (ebml_checked_clear_short_meta_loop_typed m i2 r2 hr2) k =
            aI64VecRefTyped m k := by
        intro m i2 r2 hr2
        fun_induction ebml_checked_clear_short_meta_loop_typed m i2 r2 hr2
        · intro k _ _; rfl
        · intro k _ _; rfl
        · rename_i m3 i3 r3 hr3 _ _ ih3
          intro k hk0 hklt
          rw [ih3 k hk0 (by omega), put_i64_ref_ne _ _ _ _ hk0 (by omega)]
      rw [hne_loop _ _ _ _ j (by omega) (by omega)]
      exact put_i64_ref_same mt1 j (-1) (by omega) (by omega)
    · exact ih j (by omega) (by omega) (by omega) (by rw [put_i64_len]; omega)

private theorem clear_short_meta_len (mt : List Int) :
    aI64VecLenTyped (ebml_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt := by
  unfold ebml_checked_clear_short_meta_typed; dsimp only; split
  · rfl
  · exact clear_short_meta_loop_len mt 0 (aI64VecLenTyped mt) (by omega)

private theorem clear_short_meta_ref (mt : List Int) (j : Int)
    (hj0 : 0 ≤ j) (hj1 : j < aI64VecLenTyped mt) :
    aI64VecRefTyped (ebml_checked_clear_short_meta_typed mt) j = -1 := by
  unfold ebml_checked_clear_short_meta_typed; dsimp only
  simp only [show ¬ (aI64VecLenTyped mt ≤ 0) by omega, ↓reduceDIte]
  exact clear_short_meta_loop_ref mt 0 (aI64VecLenTyped mt) (by omega) j (by omega) hj0 (by omega) hj1

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (ebml_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold ebml_checked_meta_write_typed; split
  · exact clear_short_meta_len mt
  · repeat rw [put_i64_len]

private theorem meta_fail_len (mt : List Int) (e : Int) :
    aI64VecLenTyped (ebml_checked_meta_fail_typed mt e) = aI64VecLenTyped mt := by
  unfold ebml_checked_meta_fail_typed
  exact meta_write_len mt e _ _ _ _ _ _ _ _ _

private theorem meta_write_ref (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (ebml_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold ebml_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem meta_write_rc (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    ebml_checked_ebml_meta_rc_typed
      (ebml_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = s0 := by
  rw [meta_rc_in_bounds _ (by rw [meta_write_len]; omega)]
  exact meta_write_ref mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 0 (by omega) (by omega)

private theorem meta_fail_rc (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    ebml_checked_ebml_meta_rc_typed (ebml_checked_meta_fail_typed mt e) = e := by
  unfold ebml_checked_meta_fail_typed
  exact meta_write_rc mt hm e _ _ _ _ _ _ _ _ _

private theorem u8Len_nonneg (xs : List Int) : 0 ≤ aU8VecLenTyped xs := by
  unfold aU8VecLenTyped
  exact Int.natCast_nonneg _

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem put_u8_len (xs : List Int) (i v : Int) :
    aU8VecLenTyped (ebml_checked_put_u8_typed xs i v) = aU8VecLenTyped xs := by
  unfold ebml_checked_put_u8_typed; split
  · exact u8Len_set xs i v
  · rfl

private theorem get_u8_bounds (xs : List Int) (i : Int) :
    0 ≤ ebml_checked_get_u8_typed xs i ∧ ebml_checked_get_u8_typed xs i < 256 := by
  unfold ebml_checked_get_u8_typed; split
  · unfold aU8VecRefTyped aU8Wrap; dsimp only; split
    · omega
    · exact ⟨Int.emod_nonneg _ (by decide), Int.emod_lt_of_pos _ (by decide)⟩
  · omega

private theorem get_u8_put_u8_same (xs : List Int) (i v : Int)
    (hi0 : 0 ≤ i) (hi1 : i < aU8VecLenTyped xs) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) :
    ebml_checked_get_u8_typed (ebml_checked_put_u8_typed xs i v) i = v := by
  unfold ebml_checked_get_u8_typed ebml_checked_put_u8_typed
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
    ebml_checked_get_u8_typed (ebml_checked_put_u8_typed xs i v) j = ebml_checked_get_u8_typed xs j := by
  unfold ebml_checked_put_u8_typed
  split
  · rename_i h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    unfold ebml_checked_get_u8_typed
    rw [u8Len_set]
    split
    · rename_i hj
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hj
      unfold aU8VecRefTyped aU8VecSetTyped
      simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
                 List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]
    · rfl
  · rfl

private theorem fxWrap_of_nonneg (x : Int) (h0 : 0 ≤ x) (h1 : x < aFxHalf) :
    aFxWrap x = x := by
  unfold aFxWrap
  have hlt : x < aFxModVal := by unfold aFxModVal aFxHalf at *; omega
  have hmod : x.emod aFxModVal = x := Int.emod_eq_of_lt h0 hlt
  simp only [hmod, show ¬ (x ≥ aFxHalf) by omega, ↓reduceIte]

private theorem fxAnd_255_bounds (a : Int) :
    0 ≤ aFxAndInt a 255 ∧ aFxAndInt a 255 < 256 := by
  unfold aFxAndInt
  have h255 : (Int.emod (255 : Int) aFxModVal).toNat = 255 := by decide
  have hlt : ((Int.emod a aFxModVal).toNat &&& (Int.emod 255 aFxModVal).toNat) < 256 := by
    rw [h255]
    exact Nat.and_lt_two_pow _ (n := 8) (by decide)
  rw [Int.ofNat_eq_natCast, fxWrap_of_nonneg _ (by omega) (by unfold aFxHalf; omega)]
  omega

private theorem fxAnd_byte_mask_bounds (b m : Int) (hb0 : 0 ≤ b) (hb1 : b < 256)
    (hm0 : 0 ≤ m) (hm1 : m < 256) :
    0 ≤ aFxAndInt b m ∧ aFxAndInt b m ≤ m := by
  unfold aFxAndInt
  have hmod_b : Int.emod b aFxModVal = b := Int.emod_eq_of_lt hb0 (by unfold aFxModVal; omega)
  have hmod_m : Int.emod m aFxModVal = m := Int.emod_eq_of_lt hm0 (by unfold aFxModVal; omega)
  rw [hmod_b, hmod_m]
  have hle : (b.toNat &&& m.toNat) ≤ m.toNat := Nat.and_le_right
  rw [Int.ofNat_eq_natCast, fxWrap_of_nonneg _ (by omega) (by unfold aFxHalf; omega)]
  omega

private theorem fxAnd_7_bounds (x : Int) : 0 ≤ aFxAndInt x 7 ∧ aFxAndInt x 7 ≤ 7 := by
  unfold aFxAndInt
  have h7 : (Int.emod (7 : Int) aFxModVal).toNat = 7 := by decide
  have hle : ((Int.emod x aFxModVal).toNat &&& (Int.emod 7 aFxModVal).toNat) ≤ 7 := by
    rw [h7]; exact Nat.and_le_right
  rw [Int.ofNat_eq_natCast, fxWrap_of_nonneg _ (by omega) (by unfold aFxHalf; omega)]
  omega

private theorem fxAnd_15_bounds (x : Int) : 0 ≤ aFxAndInt x 15 ∧ aFxAndInt x 15 ≤ 15 := by
  unfold aFxAndInt
  have h15 : (Int.emod (15 : Int) aFxModVal).toNat = 15 := by decide
  have hle : ((Int.emod x aFxModVal).toNat &&& (Int.emod 15 aFxModVal).toNat) ≤ 15 := by
    rw [h15]; exact Nat.and_le_right
  rw [Int.ofNat_eq_natCast, fxWrap_of_nonneg _ (by omega) (by unfold aFxHalf; omega)]
  omega

private theorem fxAnd_mul8_add_w (raw w : Int) (hr0 : 0 ≤ raw) (hr1 : raw < 2 ^ 32)
    (hw1 : 1 ≤ w) (hw4 : w ≤ 4) :
    aFxAndInt (raw * 8 + w) 7 = w := by
  unfold aFxAndInt
  have hmod1 : Int.emod (raw * 8 + w) aFxModVal = raw * 8 + w :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  have hmod7 : (Int.emod (7 : Int) aFxModVal).toNat = 7 := by decide
  rw [hmod1, hmod7]
  have hnat : (raw * 8 + w).toNat = raw.toNat * 8 + w.toNat := by omega
  rw [hnat]
  have h7eq : (7 : Nat) = 2 ^ 3 - 1 := rfl
  rw [h7eq, Nat.and_two_pow_sub_one_eq_mod]
  have hmod_nat : (raw.toNat * 8 + w.toNat) % 2 ^ 3 = w.toNat := by omega
  rw [hmod_nat, Int.ofNat_eq_natCast, fxWrap_of_nonneg _ (by omega) (by unfold aFxHalf; omega)]
  omega

private theorem read_be_nonneg (buf : List Int) (p n acc : Int) (ha : 0 ≤ acc) :
    0 ≤ ebml_checked_read_be_typed buf p n acc := by
  have hb0 := get_u8_bounds buf p
  have hb1 := get_u8_bounds buf (p + 1)
  have hb2 := get_u8_bounds buf (p + 2)
  have hb3 := get_u8_bounds buf (p + 3)
  have hb4 := get_u8_bounds buf (p + 4)
  have hb5 := get_u8_bounds buf (p + 5)
  have hb6 := get_u8_bounds buf (p + 6)
  have hb7 := get_u8_bounds buf (p + 7)
  have hp5 : p + 4 + 1 = p + 5 := by omega
  have hp6 : p + 4 + 2 = p + 6 := by omega
  have hp7 : p + 4 + 3 = p + 7 := by omega
  unfold ebml_checked_read_be_typed ebml_checked_read_be4_typed
  rw [hp5, hp6, hp7]
  repeat (first | omega | split)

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
    ebml_checked_get_u8_typed (sparseBuf n f) j = f j.toNat := by
  unfold ebml_checked_get_u8_typed sparseBuf aU8VecLenTyped aU8VecRefTyped aU8Wrap
  have hspec := Classical.choose_spec (sparseBuf_exists n f)
  have hcond : ((decide (j ≥ 0)) && (decide (j < Int.ofNat (Classical.choose (sparseBuf_exists n f)).length))) = true := by
    rw [hspec.1]
    simp only [Bool.and_eq_true, decide_eq_true_eq, Int.ofNat_eq_natCast]; omega
  simp only [hcond, ↓reduceDIte, show ¬ (j < 0) by omega, ↓reduceIte]
  rw [hspec.2 j.toNat (by omega)]
  simp only [Option.getD_some]
  omega

/-! ## Section 2: Core Bounds, Flags, Metadata, VINT Tables, BE/Uint, Magic (Theorems 1-5) -/

/-- 1. Universal bounds/span checks, safe byte accessors, and total positive division/modulo. -/
theorem ebml_bounds_span_and_arith_universal
    (n pos end_v k num den : Int) (buf : List Int) (i j v : Int) :
    (ebml_checked_check_bounds_typed n pos end_v = true ↔
      0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ end_v ∧ end_v ≤ n) ∧
    (ebml_checked_check_span_typed n pos k = true ↔
      0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ k ∧ k ≤ n - pos) ∧
    (0 ≤ ebml_checked_get_u8_typed buf i ∧ ebml_checked_get_u8_typed buf i < 256) ∧
    (aU8VecLenTyped (ebml_checked_put_u8_typed buf i v) = aU8VecLenTyped buf) ∧
    (0 ≤ i → i < aU8VecLenTyped buf → 0 ≤ v → v ≤ 255 →
      ebml_checked_get_u8_typed (ebml_checked_put_u8_typed buf i v) i = v) ∧
    (j ≠ i → ebml_checked_get_u8_typed (ebml_checked_put_u8_typed buf i v) j =
      ebml_checked_get_u8_typed buf j) ∧
    (den ≤ 0 → ebml_checked_div_pos_typed num den = 0 ∧ ebml_checked_mod_pos_typed num den = 0) ∧
    (0 < den → ebml_checked_div_pos_typed num den = Int.fdiv num den ∧
      ebml_checked_mod_pos_typed num den = Int.fmod num den) := by
  refine ⟨?_, ?_, get_u8_bounds buf i, put_u8_len buf i v,
          fun h0 h1 hv0 hv1 => get_u8_put_u8_same buf i v h0 h1 hv0 hv1,
          fun hne => get_u8_put_u8_ne buf i j v hne, ?_, ?_⟩
  · unfold ebml_checked_check_bounds_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  · unfold ebml_checked_check_span_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  · intro hd; unfold ebml_checked_div_pos_typed ebml_checked_mod_pos_typed
    simp only [hd, ↓reduceDIte, and_self]
  · intro hd; unfold ebml_checked_div_pos_typed ebml_checked_mod_pos_typed
    simp only [show ¬ (den ≤ 0) by omega, ↓reduceDIte, and_self]

/-- 2. Universal policy flags (`0..31`), bit decoding, and 10-slot metadata hygiene
    (`ebml-meta-new`, `ebml-meta-rc`, `clear-short-meta`, `meta-write`, `meta-fail`, `inc-i64`). -/
theorem ebml_flags_and_meta_hygiene_universal
    (flags : Int) (mt : List Int) (e s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    (ebml_checked_ebml_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 31) ∧
    (0 ≤ flags → flags ≤ 31 →
      (ebml_checked_flag_set_p_typed flags 1 = true ↔ flags % 2 = 1) ∧
      (ebml_checked_flag_set_p_typed flags 2 = true ↔ (flags / 2) % 2 = 1) ∧
      (ebml_checked_flag_set_p_typed flags 4 = true ↔ (flags / 4) % 2 = 1) ∧
      (ebml_checked_flag_set_p_typed flags 8 = true ↔ (flags / 8) % 2 = 1) ∧
      (ebml_checked_flag_set_p_typed flags 16 = true ↔ (flags / 16) % 2 = 1)) ∧
    (aI64VecLenTyped ebml_checked_ebml_meta_new_typed = 10 ∧
      ebml_checked_ebml_meta_rc_typed ebml_checked_ebml_meta_new_typed = -1) ∧
    (aI64VecLenTyped mt < 10 →
      ebml_checked_ebml_meta_rc_typed mt = -1 ∧
      aI64VecLenTyped (ebml_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt ∧
      ∀ j : Int, 0 ≤ j → j < aI64VecLenTyped mt →
        aI64VecRefTyped (ebml_checked_clear_short_meta_typed mt) j = -1) ∧
    (10 ≤ aI64VecLenTyped mt →
      aI64VecLenTyped (ebml_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
        aI64VecLenTyped mt ∧
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = s0 ∧
      ebml_checked_ebml_meta_rc_typed (ebml_checked_meta_fail_typed mt e) = e ∧
      (∀ j : Int, 1 ≤ j → j < 10 →
        aI64VecRefTyped (ebml_checked_meta_fail_typed mt e) j = -1) ∧
      aI64VecRefTyped (ebml_checked_inc_i64_typed mt 9) 9 = aI64VecRefTyped mt 9 + 1) := by
  refine ⟨?_, ?_, by decide, ?_, ?_⟩
  · unfold ebml_checked_ebml_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
  · intro hf0 hf31
    have hcases : flags = 0 ∨ flags = 1 ∨ flags = 2 ∨ flags = 3 ∨ flags = 4 ∨ flags = 5 ∨
        flags = 6 ∨ flags = 7 ∨ flags = 8 ∨ flags = 9 ∨ flags = 10 ∨ flags = 11 ∨ flags = 12 ∨
        flags = 13 ∨ flags = 14 ∨ flags = 15 ∨ flags = 16 ∨ flags = 17 ∨ flags = 18 ∨ flags = 19 ∨
        flags = 20 ∨ flags = 21 ∨ flags = 22 ∨ flags = 23 ∨ flags = 24 ∨ flags = 25 ∨ flags = 26 ∨
        flags = 27 ∨ flags = 28 ∨ flags = 29 ∨ flags = 30 ∨ flags = 31 := by omega
    rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
      rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
      rfl | rfl | rfl | rfl | rfl <;> exact ⟨by decide, by decide, by decide, by decide, by decide⟩
  · intro hlt
    refine ⟨?_, clear_short_meta_len mt, fun j hj0 hj1 => clear_short_meta_ref mt j hj0 hj1⟩
    unfold ebml_checked_ebml_meta_rc_typed
    simp only [hlt, ↓reduceDIte]
  · intro hm
    refine ⟨meta_write_len mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9,
            meta_write_rc mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9,
            meta_fail_rc mt e hm,
            ?_,
            inc_i64_ref_same mt 9 (by omega) (by omega)⟩
    intro j hj1 hj10
    unfold ebml_checked_meta_fail_typed
    rw [meta_write_ref mt hm e _ _ _ _ _ _ _ _ _ j (by omega) hj10]
    have hcases : j = 9 ∨ j = 8 ∨ j = 7 ∨ j = 6 ∨ j = 5 ∨ j = 4 ∨ j = 3 ∨ j = 2 ∨ j = 1 := by omega
    rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> rfl

/-- 3. Universal RFC 8794 VINT width (`ebml-vint-width`) and complete 1..8 lookup tables
    (`vint-all1`, `vint-id-min` allowing RFC 9559 s4.2 `0x80`, `vint-data-mask`,
    `vint-marker`, `vint-signed-bias`). -/
theorem ebml_vint_tables_and_width_universal (b0 w : Int) :
    ((b0 ≤ 0 ∨ b0 > 255) → ebml_checked_ebml_vint_width_typed b0 = 0) ∧
    (128 ≤ b0 → b0 ≤ 255 → ebml_checked_ebml_vint_width_typed b0 = 1) ∧
    (64 ≤ b0 → b0 < 128 → ebml_checked_ebml_vint_width_typed b0 = 2) ∧
    (32 ≤ b0 → b0 < 64 → ebml_checked_ebml_vint_width_typed b0 = 3) ∧
    (16 ≤ b0 → b0 < 32 → ebml_checked_ebml_vint_width_typed b0 = 4) ∧
    (8 ≤ b0 → b0 < 16 → ebml_checked_ebml_vint_width_typed b0 = 5) ∧
    (4 ≤ b0 → b0 < 8 → ebml_checked_ebml_vint_width_typed b0 = 6) ∧
    (2 ≤ b0 → b0 < 4 → ebml_checked_ebml_vint_width_typed b0 = 7) ∧
    (b0 = 1 → ebml_checked_ebml_vint_width_typed b0 = 8) ∧
    (0 ≤ ebml_checked_ebml_vint_width_typed b0 ∧ ebml_checked_ebml_vint_width_typed b0 ≤ 8) ∧
    (ebml_checked_vint_all1_typed 1 = 127 ∧ ebml_checked_vint_all1_typed 2 = 16383 ∧
     ebml_checked_vint_all1_typed 3 = 2097151 ∧ ebml_checked_vint_all1_typed 4 = 268435455 ∧
     ebml_checked_vint_all1_typed 5 = 34359738367 ∧ ebml_checked_vint_all1_typed 6 = 4398046511103 ∧
     ebml_checked_vint_all1_typed 7 = 562949953421311 ∧ ebml_checked_vint_all1_typed 8 = 72057594037927935) ∧
    (ebml_checked_vint_id_min_typed 1 = 0 ∧ ebml_checked_vint_id_min_typed 2 = 127 ∧
     ebml_checked_vint_id_min_typed 3 = 16383 ∧ ebml_checked_vint_id_min_typed 4 = 2097151) ∧
    (ebml_checked_vint_data_mask_typed 1 = 127 ∧ ebml_checked_vint_data_mask_typed 2 = 63 ∧
     ebml_checked_vint_data_mask_typed 3 = 31 ∧ ebml_checked_vint_data_mask_typed 4 = 15 ∧
     ebml_checked_vint_data_mask_typed 5 = 7 ∧ ebml_checked_vint_data_mask_typed 6 = 3 ∧
     ebml_checked_vint_data_mask_typed 7 = 1 ∧ ebml_checked_vint_data_mask_typed 8 = 0) ∧
    (ebml_checked_vint_marker_typed 1 = 128 ∧ ebml_checked_vint_marker_typed 2 = 64 ∧
     ebml_checked_vint_marker_typed 3 = 32 ∧ ebml_checked_vint_marker_typed 4 = 16 ∧
     ebml_checked_vint_marker_typed 5 = 8 ∧ ebml_checked_vint_marker_typed 6 = 4 ∧
     ebml_checked_vint_marker_typed 7 = 2 ∧ ebml_checked_vint_marker_typed 8 = 1) ∧
    (ebml_checked_vint_signed_bias_typed 1 = 63 ∧ ebml_checked_vint_signed_bias_typed 2 = 8191 ∧
     ebml_checked_vint_signed_bias_typed 3 = 1048575 ∧ ebml_checked_vint_signed_bias_typed 4 = 134217727 ∧
     ebml_checked_vint_signed_bias_typed 5 = 17179869183 ∧ ebml_checked_vint_signed_bias_typed 6 = 2199023255551 ∧
     ebml_checked_vint_signed_bias_typed 7 = 281474976710655 ∧ ebml_checked_vint_signed_bias_typed 8 = 36028797018963967) ∧
    ((w < 1 ∨ w > 8) → ebml_checked_vint_all1_typed w = 0 ∧
      ebml_checked_vint_signed_bias_typed w = 0) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_,
          by decide, by decide, by decide, by decide, by decide, ?_⟩
  · intro h; unfold ebml_checked_ebml_vint_width_typed
    have hc : ((decide (b0 ≤ 0)) || (decide (b0 > 255))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte]
  · intro h1 h2; unfold ebml_checked_ebml_vint_width_typed
    simp only [show ((decide (b0 ≤ 0)) || (decide (b0 > 255))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, show b0 ≥ 128 by omega, ↓reduceDIte]
  · intro h1 h2; unfold ebml_checked_ebml_vint_width_typed
    simp only [show ((decide (b0 ≤ 0)) || (decide (b0 > 255))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, show ¬ (b0 ≥ 128) by omega, show b0 ≥ 64 by omega, ↓reduceDIte]
  · intro h1 h2; unfold ebml_checked_ebml_vint_width_typed
    simp only [show ((decide (b0 ≤ 0)) || (decide (b0 > 255))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, show ¬ (b0 ≥ 128) by omega, show ¬ (b0 ≥ 64) by omega,
               show b0 ≥ 32 by omega, ↓reduceDIte]
  · intro h1 h2; unfold ebml_checked_ebml_vint_width_typed
    simp only [show ((decide (b0 ≤ 0)) || (decide (b0 > 255))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, show ¬ (b0 ≥ 128) by omega, show ¬ (b0 ≥ 64) by omega,
               show ¬ (b0 ≥ 32) by omega, show b0 ≥ 16 by omega, ↓reduceDIte]
  · intro h1 h2; unfold ebml_checked_ebml_vint_width_typed
    simp only [show ((decide (b0 ≤ 0)) || (decide (b0 > 255))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, show ¬ (b0 ≥ 128) by omega, show ¬ (b0 ≥ 64) by omega,
               show ¬ (b0 ≥ 32) by omega, show ¬ (b0 ≥ 16) by omega, show b0 ≥ 8 by omega, ↓reduceDIte]
  · intro h1 h2; unfold ebml_checked_ebml_vint_width_typed
    simp only [show ((decide (b0 ≤ 0)) || (decide (b0 > 255))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, show ¬ (b0 ≥ 128) by omega, show ¬ (b0 ≥ 64) by omega,
               show ¬ (b0 ≥ 32) by omega, show ¬ (b0 ≥ 16) by omega, show ¬ (b0 ≥ 8) by omega,
               show b0 ≥ 4 by omega, ↓reduceDIte]
  · intro h1 h2; unfold ebml_checked_ebml_vint_width_typed
    simp only [show ((decide (b0 ≤ 0)) || (decide (b0 > 255))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, show ¬ (b0 ≥ 128) by omega, show ¬ (b0 ≥ 64) by omega,
               show ¬ (b0 ≥ 32) by omega, show ¬ (b0 ≥ 16) by omega, show ¬ (b0 ≥ 8) by omega,
               show ¬ (b0 ≥ 4) by omega, show b0 ≥ 2 by omega, ↓reduceDIte]
  · intro h; subst h; decide
  · unfold ebml_checked_ebml_vint_width_typed; repeat (first | omega | split)
  · intro hw; unfold ebml_checked_vint_all1_typed ebml_checked_vint_signed_bias_typed
    simp only [show ¬ (w = 1) by omega, show ¬ (w = 2) by omega, show ¬ (w = 3) by omega,
               show ¬ (w = 4) by omega, show ¬ (w = 5) by omega, show ¬ (w = 6) by omega,
               show ¬ (w = 7) by omega, show ¬ (w = 8) by omega, ↓reduceDIte, and_self]

/-- 4. Universal big-endian integer readers (`read-be4`, `read-be`), EBML unsigned integer
    readers (`read-ebml-uint`, `read-ebml-uint-def`), and full 1..8-byte nonzero-byte check
    (`bytes-any-nonzero?`) accepting all valid 64-bit TrackUIDs (`1..2^64-1`). -/
theorem ebml_read_be_and_uint_universal (buf : List Int) (p acc slen def_val : Int) :
    (ebml_checked_read_be4_typed buf p acc =
      (((acc * 256 + ebml_checked_get_u8_typed buf p) * 256 +
        ebml_checked_get_u8_typed buf (p + 1)) * 256 +
        ebml_checked_get_u8_typed buf (p + 2)) * 256 +
        ebml_checked_get_u8_typed buf (p + 3)) ∧
    (ebml_checked_read_be_typed buf p 0 acc = acc) ∧
    (ebml_checked_read_be_typed buf p 1 acc = acc * 256 + ebml_checked_get_u8_typed buf p) ∧
    (ebml_checked_read_be_typed buf p 2 acc =
      (acc * 256 + ebml_checked_get_u8_typed buf p) * 256 + ebml_checked_get_u8_typed buf (p + 1)) ∧
    (ebml_checked_read_be_typed buf p 3 acc =
      ((acc * 256 + ebml_checked_get_u8_typed buf p) * 256 + ebml_checked_get_u8_typed buf (p + 1)) * 256 +
        ebml_checked_get_u8_typed buf (p + 2)) ∧
    (ebml_checked_read_be_typed buf p 4 acc = ebml_checked_read_be4_typed buf p acc) ∧
    (ebml_checked_read_be_typed buf p 5 acc =
      ebml_checked_read_be4_typed buf p acc * 256 + ebml_checked_get_u8_typed buf (p + 4)) ∧
    (ebml_checked_read_be_typed buf p 6 acc =
      (ebml_checked_read_be4_typed buf p acc * 256 + ebml_checked_get_u8_typed buf (p + 4)) * 256 +
        ebml_checked_get_u8_typed buf (p + 5)) ∧
    (ebml_checked_read_be_typed buf p 7 acc =
      ((ebml_checked_read_be4_typed buf p acc * 256 + ebml_checked_get_u8_typed buf (p + 4)) * 256 +
        ebml_checked_get_u8_typed buf (p + 5)) * 256 + ebml_checked_get_u8_typed buf (p + 6)) ∧
    (ebml_checked_read_be_typed buf p 8 acc =
      ebml_checked_read_be4_typed buf (p + 4) (ebml_checked_read_be4_typed buf p acc)) ∧
    ((slen < 0 ∨ slen > 8) → ebml_checked_read_ebml_uint_typed buf p slen = -1) ∧
    (ebml_checked_read_ebml_uint_typed buf p 0 = 0) ∧
    (slen = 8 → ebml_checked_get_u8_typed buf p ≥ 16 →
      ebml_checked_read_ebml_uint_typed buf p slen = -1) ∧
    (0 ≤ slen → slen ≤ 7 → 0 ≤ ebml_checked_read_ebml_uint_typed buf p slen) ∧
    (ebml_checked_read_ebml_uint_def_typed buf p 0 def_val = def_val) ∧
    (slen ≠ 0 → ebml_checked_read_ebml_uint_def_typed buf p slen def_val =
      ebml_checked_read_ebml_uint_typed buf p slen) ∧
    ((slen ≤ 0 ∨ slen > 8) → ebml_checked_bytes_any_nonzero_p_typed buf p slen = false) ∧
    (1 ≤ slen → slen ≤ 8 →
      (ebml_checked_bytes_any_nonzero_p_typed buf p slen = true ↔
        ∃ k : Int, 0 ≤ k ∧ k < slen ∧ ebml_checked_get_u8_typed buf (p + k) ≠ 0)) := by
  refine ⟨rfl, by unfold ebml_checked_read_be_typed; rfl,
          by unfold ebml_checked_read_be_typed; simp only [Int.reduceEq, ↓reduceDIte],
          by unfold ebml_checked_read_be_typed; simp only [Int.reduceEq, ↓reduceDIte],
          by unfold ebml_checked_read_be_typed; simp only [Int.reduceEq, ↓reduceDIte],
          by unfold ebml_checked_read_be_typed; simp only [Int.reduceEq, ↓reduceDIte],
          by unfold ebml_checked_read_be_typed; simp only [Int.reduceEq, ↓reduceDIte],
          by unfold ebml_checked_read_be_typed; simp only [Int.reduceEq, ↓reduceDIte],
          by unfold ebml_checked_read_be_typed; simp only [Int.reduceEq, ↓reduceDIte],
          by unfold ebml_checked_read_be_typed; simp only [Int.reduceEq, ↓reduceDIte],
          ?_, by unfold ebml_checked_read_ebml_uint_typed; rfl, ?_, ?_,
          by unfold ebml_checked_read_ebml_uint_def_typed; rfl,
          fun hne => by unfold ebml_checked_read_ebml_uint_def_typed; simp only [hne, ↓reduceDIte],
          ?_, ?_⟩
  · intro hs; unfold ebml_checked_read_ebml_uint_typed
    have hc : ((decide (slen < 0)) || (decide (slen > 8))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte]
  · intro hs hb; subst hs; unfold ebml_checked_read_ebml_uint_typed
    have hc : (decide (ebml_checked_get_u8_typed buf p ≥ 16)) = true := by
      simp only [decide_eq_true_eq]; omega
    simp only [show ((decide ((8 : Int) < 0)) || (decide ((8 : Int) > 8))) = false by decide,
               Bool.false_eq_true, show ¬ ((8 : Int) = 0) by omega, hc, ↓reduceDIte]
  · intro h0 h7
    have hb0 := get_u8_bounds buf p
    have hb1 := get_u8_bounds buf (p + 1)
    have hb2 := get_u8_bounds buf (p + 2)
    have hb3 := get_u8_bounds buf (p + 3)
    have hb4 := get_u8_bounds buf (p + 4)
    have hb5 := get_u8_bounds buf (p + 5)
    have hb6 := get_u8_bounds buf (p + 6)
    have hcases : slen = 0 ∨ slen = 1 ∨ slen = 2 ∨ slen = 3 ∨ slen = 4 ∨ slen = 5 ∨ slen = 6 ∨ slen = 7 := by omega
    rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
    all_goals
      unfold ebml_checked_read_ebml_uint_typed ebml_checked_read_be_typed ebml_checked_read_be4_typed
      simp only [Int.reduceEq, Int.reduceLT, decide_false, Bool.or_self, Bool.false_eq_true,
                 show decide ((0 : Int) > 8) = false by decide,
                 show decide ((1 : Int) > 8) = false by decide,
                 show decide ((2 : Int) > 8) = false by decide,
                 show decide ((3 : Int) > 8) = false by decide,
                 show decide ((4 : Int) > 8) = false by decide,
                 show decide ((5 : Int) > 8) = false by decide,
                 show decide ((6 : Int) > 8) = false by decide,
                 show decide ((7 : Int) > 8) = false by decide,
                 ↓reduceDIte]
      omega
  · intro hs; unfold ebml_checked_bytes_any_nonzero_p_typed
    simp only [show ¬ (slen = 1) by omega, show ¬ (slen = 2) by omega, show ¬ (slen = 3) by omega,
               show ¬ (slen = 4) by omega, show ¬ (slen = 5) by omega, show ¬ (slen = 6) by omega,
               show ¬ (slen = 7) by omega, show ¬ (slen = 8) by omega, ↓reduceDIte]
  · intro h1 h8
    have hb0 := get_u8_bounds buf p
    have hb1 := get_u8_bounds buf (p + 1)
    have hb2 := get_u8_bounds buf (p + 2)
    have hb3 := get_u8_bounds buf (p + 3)
    have hb4 := get_u8_bounds buf (p + 4)
    have hb5 := get_u8_bounds buf (p + 5)
    have hb6 := get_u8_bounds buf (p + 6)
    have hb7 := get_u8_bounds buf (p + 7)
    have hbe4_0 : ebml_checked_read_be4_typed buf p 0 = 0 ↔
        ebml_checked_get_u8_typed buf p = 0 ∧ ebml_checked_get_u8_typed buf (p + 1) = 0 ∧
        ebml_checked_get_u8_typed buf (p + 2) = 0 ∧ ebml_checked_get_u8_typed buf (p + 3) = 0 := by
      unfold ebml_checked_read_be4_typed; omega
    have hbe4_4 : ebml_checked_read_be4_typed buf (p + 4) 0 = 0 ↔
        ebml_checked_get_u8_typed buf (p + 4) = 0 ∧ ebml_checked_get_u8_typed buf (p + 5) = 0 ∧
        ebml_checked_get_u8_typed buf (p + 6) = 0 ∧ ebml_checked_get_u8_typed buf (p + 7) = 0 := by
      unfold ebml_checked_read_be4_typed
      have hp5 : p + 4 + 1 = p + 5 := by omega
      have hp6 : p + 4 + 2 = p + 6 := by omega
      have hp7 : p + 4 + 3 = p + 7 := by omega
      rw [hp5, hp6, hp7]; omega
    have hcases : slen = 1 ∨ slen = 2 ∨ slen = 3 ∨ slen = 4 ∨ slen = 5 ∨ slen = 6 ∨ slen = 7 ∨ slen = 8 := by omega
    rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
    · unfold ebml_checked_bytes_any_nonzero_p_typed
      simp only [Int.reduceEq, Bool.not_eq_true', decide_eq_false_iff_not, ↓reduceDIte]
      constructor
      · intro h; exact ⟨0, by omega, by omega, by rwa [Int.add_zero]⟩
      · rintro ⟨k, hk0, hk1, hne⟩; have : k = 0 := by omega
        subst this; rwa [Int.add_zero] at hne
    · unfold ebml_checked_bytes_any_nonzero_p_typed
      simp only [Int.reduceEq, ↓reduceDIte, dite_true_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]
      constructor
      · rintro (h | h)
        · exact ⟨0, by omega, by omega, by rwa [Int.add_zero]⟩
        · exact ⟨1, by omega, by omega, h⟩
      · rintro ⟨k, hk0, hk2, hne⟩; have : k = 0 ∨ k = 1 := by omega
        rcases this with rfl | rfl
        · left; rwa [Int.add_zero] at hne
        · right; exact hne
    · unfold ebml_checked_bytes_any_nonzero_p_typed
      simp only [Int.reduceEq, ↓reduceDIte, dite_true_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]
      constructor
      · rintro (h | h | h)
        · exact ⟨0, by omega, by omega, by rwa [Int.add_zero]⟩
        · exact ⟨1, by omega, by omega, h⟩
        · exact ⟨2, by omega, by omega, h⟩
      · rintro ⟨k, hk0, hk3, hne⟩; have : k = 0 ∨ k = 1 ∨ k = 2 := by omega
        rcases this with rfl | rfl | rfl
        · left; rwa [Int.add_zero] at hne
        · right; left; exact hne
        · right; right; exact hne
    · unfold ebml_checked_bytes_any_nonzero_p_typed
      simp only [Int.reduceEq, Bool.not_eq_true', decide_eq_false_iff_not, ↓reduceDIte]
      constructor
      · intro h
        by_cases c0 : ebml_checked_get_u8_typed buf p ≠ 0
        · exact ⟨0, by omega, by omega, by rwa [Int.add_zero]⟩
        · by_cases c1 : ebml_checked_get_u8_typed buf (p + 1) ≠ 0
          · exact ⟨1, by omega, by omega, c1⟩
          · by_cases c2 : ebml_checked_get_u8_typed buf (p + 2) ≠ 0
            · exact ⟨2, by omega, by omega, c2⟩
            · by_cases c3 : ebml_checked_get_u8_typed buf (p + 3) ≠ 0
              · exact ⟨3, by omega, by omega, c3⟩
              · exfalso; exact h (hbe4_0.mpr ⟨by omega, by omega, by omega, by omega⟩)
      · rintro ⟨k, hk0, hk4, hne⟩ h0
        have ha := hbe4_0.mp h0
        have : k = 0 ∨ k = 1 ∨ k = 2 ∨ k = 3 := by omega
        rcases this with rfl | rfl | rfl | rfl
        · rw [Int.add_zero] at hne; exact hne ha.1
        · exact hne ha.2.1
        · exact hne ha.2.2.1
        · exact hne ha.2.2.2
    · unfold ebml_checked_bytes_any_nonzero_p_typed
      simp only [Int.reduceEq, ↓reduceDIte, dite_true_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]
      constructor
      · rintro (h | h)
        · by_cases c0 : ebml_checked_get_u8_typed buf p ≠ 0
          · exact ⟨0, by omega, by omega, by rwa [Int.add_zero]⟩
          · by_cases c1 : ebml_checked_get_u8_typed buf (p + 1) ≠ 0
            · exact ⟨1, by omega, by omega, c1⟩
            · by_cases c2 : ebml_checked_get_u8_typed buf (p + 2) ≠ 0
              · exact ⟨2, by omega, by omega, c2⟩
              · by_cases c3 : ebml_checked_get_u8_typed buf (p + 3) ≠ 0
                · exact ⟨3, by omega, by omega, c3⟩
                · exfalso; exact h (hbe4_0.mpr ⟨by omega, by omega, by omega, by omega⟩)
        · exact ⟨4, by omega, by omega, h⟩
      · rintro ⟨k, hk0, hk5, hne⟩
        have : k = 0 ∨ k = 1 ∨ k = 2 ∨ k = 3 ∨ k = 4 := by omega
        rcases this with rfl | rfl | rfl | rfl | rfl
        · left; intro h0; rw [Int.add_zero] at hne; exact hne (hbe4_0.mp h0).1
        · left; intro h0; exact hne (hbe4_0.mp h0).2.1
        · left; intro h0; exact hne (hbe4_0.mp h0).2.2.1
        · left; intro h0; exact hne (hbe4_0.mp h0).2.2.2
        · right; exact hne
    · unfold ebml_checked_bytes_any_nonzero_p_typed
      simp only [Int.reduceEq, ↓reduceDIte, dite_true_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]
      constructor
      · rintro (h | h | h)
        · by_cases c0 : ebml_checked_get_u8_typed buf p ≠ 0
          · exact ⟨0, by omega, by omega, by rwa [Int.add_zero]⟩
          · by_cases c1 : ebml_checked_get_u8_typed buf (p + 1) ≠ 0
            · exact ⟨1, by omega, by omega, c1⟩
            · by_cases c2 : ebml_checked_get_u8_typed buf (p + 2) ≠ 0
              · exact ⟨2, by omega, by omega, c2⟩
              · by_cases c3 : ebml_checked_get_u8_typed buf (p + 3) ≠ 0
                · exact ⟨3, by omega, by omega, c3⟩
                · exfalso; exact h (hbe4_0.mpr ⟨by omega, by omega, by omega, by omega⟩)
        · exact ⟨4, by omega, by omega, h⟩
        · exact ⟨5, by omega, by omega, h⟩
      · rintro ⟨k, hk0, hk6, hne⟩
        have : k = 0 ∨ k = 1 ∨ k = 2 ∨ k = 3 ∨ k = 4 ∨ k = 5 := by omega
        rcases this with rfl | rfl | rfl | rfl | rfl | rfl
        · left; intro h0; rw [Int.add_zero] at hne; exact hne (hbe4_0.mp h0).1
        · left; intro h0; exact hne (hbe4_0.mp h0).2.1
        · left; intro h0; exact hne (hbe4_0.mp h0).2.2.1
        · left; intro h0; exact hne (hbe4_0.mp h0).2.2.2
        · right; left; exact hne
        · right; right; exact hne
    · unfold ebml_checked_bytes_any_nonzero_p_typed
      simp only [Int.reduceEq, ↓reduceDIte, dite_true_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]
      constructor
      · rintro (h | h | h | h)
        · by_cases c0 : ebml_checked_get_u8_typed buf p ≠ 0
          · exact ⟨0, by omega, by omega, by rwa [Int.add_zero]⟩
          · by_cases c1 : ebml_checked_get_u8_typed buf (p + 1) ≠ 0
            · exact ⟨1, by omega, by omega, c1⟩
            · by_cases c2 : ebml_checked_get_u8_typed buf (p + 2) ≠ 0
              · exact ⟨2, by omega, by omega, c2⟩
              · by_cases c3 : ebml_checked_get_u8_typed buf (p + 3) ≠ 0
                · exact ⟨3, by omega, by omega, c3⟩
                · exfalso; exact h (hbe4_0.mpr ⟨by omega, by omega, by omega, by omega⟩)
        · exact ⟨4, by omega, by omega, h⟩
        · exact ⟨5, by omega, by omega, h⟩
        · exact ⟨6, by omega, by omega, h⟩
      · rintro ⟨k, hk0, hk7, hne⟩
        have : k = 0 ∨ k = 1 ∨ k = 2 ∨ k = 3 ∨ k = 4 ∨ k = 5 ∨ k = 6 := by omega
        rcases this with rfl | rfl | rfl | rfl | rfl | rfl | rfl
        · left; intro h0; rw [Int.add_zero] at hne; exact hne (hbe4_0.mp h0).1
        · left; intro h0; exact hne (hbe4_0.mp h0).2.1
        · left; intro h0; exact hne (hbe4_0.mp h0).2.2.1
        · left; intro h0; exact hne (hbe4_0.mp h0).2.2.2
        · right; left; exact hne
        · right; right; left; exact hne
        · right; right; right; exact hne
    · unfold ebml_checked_bytes_any_nonzero_p_typed
      simp only [Int.reduceEq, ↓reduceDIte, dite_true_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]
      constructor
      · rintro (h | h)
        · by_cases c0 : ebml_checked_get_u8_typed buf p ≠ 0
          · exact ⟨0, by omega, by omega, by rwa [Int.add_zero]⟩
          · by_cases c1 : ebml_checked_get_u8_typed buf (p + 1) ≠ 0
            · exact ⟨1, by omega, by omega, c1⟩
            · by_cases c2 : ebml_checked_get_u8_typed buf (p + 2) ≠ 0
              · exact ⟨2, by omega, by omega, c2⟩
              · by_cases c3 : ebml_checked_get_u8_typed buf (p + 3) ≠ 0
                · exact ⟨3, by omega, by omega, c3⟩
                · exfalso; exact h (hbe4_0.mpr ⟨by omega, by omega, by omega, by omega⟩)
        · by_cases c4 : ebml_checked_get_u8_typed buf (p + 4) ≠ 0
          · exact ⟨4, by omega, by omega, c4⟩
          · by_cases c5 : ebml_checked_get_u8_typed buf (p + 5) ≠ 0
            · exact ⟨5, by omega, by omega, c5⟩
            · by_cases c6 : ebml_checked_get_u8_typed buf (p + 6) ≠ 0
              · exact ⟨6, by omega, by omega, c6⟩
              · by_cases c7 : ebml_checked_get_u8_typed buf (p + 7) ≠ 0
                · exact ⟨7, by omega, by omega, c7⟩
                · exfalso; exact h (hbe4_4.mpr ⟨by omega, by omega, by omega, by omega⟩)
      · rintro ⟨k, hk0, hk8, hne⟩
        have : k = 0 ∨ k = 1 ∨ k = 2 ∨ k = 3 ∨ k = 4 ∨ k = 5 ∨ k = 6 ∨ k = 7 := by omega
        rcases this with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
        · left; intro h0; rw [Int.add_zero] at hne; exact hne (hbe4_0.mp h0).1
        · left; intro h0; exact hne (hbe4_0.mp h0).2.1
        · left; intro h0; exact hne (hbe4_0.mp h0).2.2.1
        · left; intro h0; exact hne (hbe4_0.mp h0).2.2.2
        · right; intro h0; exact hne (hbe4_4.mp h0).1
        · right; intro h0; exact hne (hbe4_4.mp h0).2.1
        · right; intro h0; exact hne (hbe4_4.mp h0).2.2.1
        · right; intro h0; exact hne (hbe4_4.mp h0).2.2.2

/-- 5. Universal EBML Header magic (`0x1A 0x45 0xDF 0xA3`) predicate characterization. -/
theorem ebml_has_magic_iff_universal (buf : List Int) (pos end_v : Int) :
    ebml_checked_ebml_has_magic_p_typed buf pos end_v = true ↔
      0 ≤ pos ∧ pos + 4 ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf ∧
      ebml_checked_get_u8_typed buf pos = 26 ∧
      ebml_checked_get_u8_typed buf (pos + 1) = 69 ∧
      ebml_checked_get_u8_typed buf (pos + 2) = 223 ∧
      ebml_checked_get_u8_typed buf (pos + 3) = 163 := by
  have hlen := u8Len_nonneg buf
  unfold ebml_checked_ebml_has_magic_p_typed ebml_checked_check_bounds_typed
  constructor
  · intro h
    repeat (first | (split at h <;> try contradiction))
    simp only [Bool.and_eq_true, decide_eq_true_eq] at *
    omega
  · rintro ⟨h1, h2, h3, h4, h5, h6, h7⟩
    have hcb : ((((decide (aU8VecLenTyped buf ≥ 0)) && (decide (pos ≥ 0))) &&
                 (decide (pos ≤ end_v))) && (decide (end_v ≤ aU8VecLenTyped buf))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [hcb, show end_v - pos ≥ 4 by omega, h4, h5, h6, h7, ↓reduceDIte, decide_true]

/-! ## Section 3: RFC 8794 VINT ID & Size Decoders, DocType, and EBML Header Scanner (Theorems 6-10) -/

/-- 6. Universal RFC 8794 s5 VINT Element ID decoder (`ebml-read-vint-id-at`):
    out-of-bounds/empty/truncated -> `-2`, leading `0x00` or width `> 4` -> `-3`,
    non-shortest/all-zero/all-one reserved data bits -> `-3`, and valid IDs return `raw * 8 + w > 0`. -/
theorem ebml_read_vint_id_at_universal (buf : List Int) (pos end_v : Int) :
    ((ebml_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = false ∨ pos ≥ end_v) →
      ebml_checked_ebml_read_vint_id_at_typed buf pos end_v = -2) ∧
    (ebml_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true → pos < end_v →
      let b0 := ebml_checked_get_u8_typed buf pos
      let w := ebml_checked_ebml_vint_width_typed b0
      ((w ≤ 0 ∨ w > 4) → ebml_checked_ebml_read_vint_id_at_typed buf pos end_v = -3) ∧
      (1 ≤ w → w ≤ 4 → end_v - pos < w →
        ebml_checked_ebml_read_vint_id_at_typed buf pos end_v = -2) ∧
      (1 ≤ w → w ≤ 4 → w ≤ end_v - pos →
        let data := ebml_checked_read_be_typed buf (pos + 1) (w - 1)
                      (aFxAndInt b0 (ebml_checked_vint_data_mask_typed w))
        let raw := ebml_checked_read_be_typed buf (pos + 1) (w - 1) b0
        ((data < ebml_checked_vint_id_min_typed w ∨ data ≥ ebml_checked_vint_all1_typed w) →
          ebml_checked_ebml_read_vint_id_at_typed buf pos end_v = -3) ∧
        (ebml_checked_vint_id_min_typed w ≤ data → data < ebml_checked_vint_all1_typed w →
          ebml_checked_ebml_read_vint_id_at_typed buf pos end_v = raw * 8 + w))) ∧
    (let r := ebml_checked_ebml_read_vint_id_at_typed buf pos end_v
     r = -2 ∨ r = -3 ∨ (0 < r ∧ 1 ≤ aFxAndInt r 7 ∧ aFxAndInt r 7 ≤ 4)) := by
  refine ⟨?_, ?_, ?_⟩
  · intro h
    unfold ebml_checked_ebml_read_vint_id_at_typed
    have hc : ((!(ebml_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v)) ||
               (decide (pos ≥ end_v))) = true := by
      rcases h with h1 | h2
      · rw [h1]; rfl
      · simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inr h2
    simp only [hc, ↓reduceDIte]
  · intro hcb hlt
    have hc0 : ((!(ebml_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v)) ||
                (decide (pos ≥ end_v))) = false := by
      simp only [hcb, Bool.not_true, Bool.false_or, decide_eq_false_iff_not]; omega
    refine ⟨?_, ?_, ?_⟩
    · intro hw
      unfold ebml_checked_ebml_read_vint_id_at_typed
      have hwc : ((decide (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) ≤ 0)) ||
                  (decide (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) > 4))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [hc0, Bool.false_eq_true, hwc, ↓reduceDIte]
    · intro hw1 hw4 htr
      unfold ebml_checked_ebml_read_vint_id_at_typed
      have hwc : ((decide (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) ≤ 0)) ||
                  (decide (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) > 4))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hc0, Bool.false_eq_true, hwc, htr, ↓reduceDIte]
    · intro hw1 hw4 hlen
      have hwc : ((decide (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) ≤ 0)) ||
                  (decide (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) > 4))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      constructor
      · intro hbad
        unfold ebml_checked_ebml_read_vint_id_at_typed
        dsimp only
        simp only [hc0, Bool.false_eq_true, hwc, show ¬ (end_v - pos < ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos)) by omega, ↓reduceDIte]
        rcases hbad with hlo | hhi
        · simp only [hlo, ↓reduceDIte]
        · split
          · rfl
          · have hd : decide (ebml_checked_read_be_typed buf (pos + 1)
                (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) - 1)
                (aFxAndInt (ebml_checked_get_u8_typed buf pos)
                  (ebml_checked_vint_data_mask_typed (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos)))) ≥
                ebml_checked_vint_all1_typed (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos))) = true := by
              simp only [decide_eq_true_eq]; exact hhi
            simp only [hd, ↓reduceDIte]
      · intro hlo hhi
        unfold ebml_checked_ebml_read_vint_id_at_typed
        dsimp only
        simp only [hc0, Bool.false_eq_true, hwc, show ¬ (end_v - pos < ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos)) by omega, ↓reduceDIte]
        have h1 : ¬ (ebml_checked_read_be_typed buf (pos + 1)
            (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) - 1)
            (aFxAndInt (ebml_checked_get_u8_typed buf pos)
              (ebml_checked_vint_data_mask_typed (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos)))) <
            ebml_checked_vint_id_min_typed (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos))) := by omega
        have h2 : decide (ebml_checked_read_be_typed buf (pos + 1)
            (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) - 1)
            (aFxAndInt (ebml_checked_get_u8_typed buf pos)
              (ebml_checked_vint_data_mask_typed (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos)))) ≥
            ebml_checked_vint_all1_typed (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos))) = false := by
          simp only [decide_eq_false_iff_not]; omega
        simp only [h1, h2, Bool.false_eq_true, ↓reduceDIte]
  · dsimp only
    unfold ebml_checked_ebml_read_vint_id_at_typed
    split
    · exact Or.inl rfl
    · dsimp only; split
      · exact Or.inr (Or.inl rfl)
      · split
        · exact Or.inl rfl
        · split
          · exact Or.inr (Or.inl rfl)
          · rename_i _ hnw _ _
            simp only [Bool.or_eq_true, decide_eq_true_eq] at hnw
            split
            · exact Or.inr (Or.inl rfl)
            · have hb0 := get_u8_bounds buf pos
              have hb1 := get_u8_bounds buf (pos + 1)
              have hb2 := get_u8_bounds buf (pos + 2)
              have hb3 := get_u8_bounds buf (pos + 3)
              have hw_cases : ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) = 1 ∨
                  ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) = 2 ∨
                  ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) = 3 ∨
                  ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) = 4 := by omega
              have hb0_pos : 1 ≤ ebml_checked_get_u8_typed buf pos := by
                by_cases h0 : ebml_checked_get_u8_typed buf pos ≤ 0
                · have := (ebml_vint_tables_and_width_universal (ebml_checked_get_u8_typed buf pos) 0).1 (Or.inl h0)
                  omega
                · omega
              have hraw_pos : 0 < ebml_checked_read_be_typed buf (pos + 1)
                  (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) - 1)
                  (ebml_checked_get_u8_typed buf pos) ∧
                  ebml_checked_read_be_typed buf (pos + 1)
                  (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) - 1)
                  (ebml_checked_get_u8_typed buf pos) < 2 ^ 32 := by
                rcases hw_cases with hw | hw | hw | hw
                all_goals
                  rw [hw]; unfold ebml_checked_read_be_typed
                  simp only [Int.reduceSub, Int.reduceEq, ↓reduceDIte]
                  have hp2 : pos + 1 + 1 = pos + 2 := by omega
                  have hp3 : pos + 1 + 2 = pos + 3 := by omega
                  try rw [hp2]
                  try rw [hp3]
                  omega
              have hr_pos : 0 < ebml_checked_read_be_typed buf (pos + 1)
                  (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) - 1)
                  (ebml_checked_get_u8_typed buf pos) * 8 +
                  ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) := by omega
              have hr_and : aFxAndInt (ebml_checked_read_be_typed buf (pos + 1)
                  (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) - 1)
                  (ebml_checked_get_u8_typed buf pos) * 8 +
                  ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos)) 7 =
                  ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) :=
                fxAnd_mul8_add_w _ _ (by omega) hraw_pos.2 (by omega) (by omega)
              exact Or.inr (Or.inr ⟨hr_pos, by omega, by omega⟩)

/-- 7. Universal RFC 8794 s6 VINT Data Size decoder (`read-size-packed`, `ebml-read-vint-size-at`):
    bad bounds/max-size-len/width/truncation -> `-4`, all-ones unknown-size -> `-100 - w` (packed)
    and `-100` (unpacked), and bounded values return `val * 16 + w` (packed) and `val ≥ 0` (unpacked). -/
theorem ebml_read_vint_size_at_universal (buf : List Int) (pos end_v msl : Int) :
    ((ebml_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = false ∨
      pos ≥ end_v ∨ msl < 1 ∨ msl > 8) →
      ebml_checked_read_size_packed_typed buf pos end_v msl = -4 ∧
      ebml_checked_ebml_read_vint_size_at_typed buf pos end_v msl = -4) ∧
    (ebml_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true →
      pos < end_v → 1 ≤ msl → msl ≤ 8 →
      let b0 := ebml_checked_get_u8_typed buf pos
      let w := ebml_checked_ebml_vint_width_typed b0
      ((w ≤ 0 ∨ w > msl ∨ end_v - pos < w) →
        ebml_checked_read_size_packed_typed buf pos end_v msl = -4 ∧
        ebml_checked_ebml_read_vint_size_at_typed buf pos end_v msl = -4) ∧
      (1 ≤ w → w ≤ msl → w ≤ end_v - pos →
        let val := ebml_checked_read_be_typed buf (pos + 1) (w - 1)
                     (aFxAndInt b0 (ebml_checked_vint_data_mask_typed w))
        (val = ebml_checked_vint_all1_typed w →
          ebml_checked_read_size_packed_typed buf pos end_v msl = -100 - w ∧
          ebml_checked_ebml_read_vint_size_at_typed buf pos end_v msl = -100) ∧
        (val ≠ ebml_checked_vint_all1_typed w →
          ebml_checked_read_size_packed_typed buf pos end_v msl = val * 16 + w ∧
          ebml_checked_ebml_read_vint_size_at_typed buf pos end_v msl = val))) := by
  refine ⟨?_, ?_⟩
  · intro h
    have hp : ebml_checked_read_size_packed_typed buf pos end_v msl = -4 := by
      unfold ebml_checked_read_size_packed_typed
      have hc : ((((!(ebml_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v)) ||
                   (decide (pos ≥ end_v))) || (decide (msl < 1))) || (decide (msl > 8))) = true := by
        rcases h with h1 | h2 | h3 | h4
        · rw [h1]; rfl
        · simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inl (Or.inl (Or.inr h2))
        · simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inl (Or.inr h3)
        · simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inr h4
      simp only [hc, ↓reduceDIte]
    refine ⟨hp, ?_⟩
    unfold ebml_checked_ebml_read_vint_size_at_typed; rw [hp]; rfl
  · intro hcb hlt hm1 hm8
    have hc0 : ((((!(ebml_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v)) ||
                  (decide (pos ≥ end_v))) || (decide (msl < 1))) || (decide (msl > 8))) = false := by
      simp only [hcb, Bool.not_true, Bool.false_or, Bool.or_eq_false_iff, decide_eq_false_iff_not]
      omega
    refine ⟨?_, ?_⟩
    · intro hbad
      have hp : ebml_checked_read_size_packed_typed buf pos end_v msl = -4 := by
        unfold ebml_checked_read_size_packed_typed
        have hwc : (((decide (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) ≤ 0)) ||
                     (decide (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) > msl))) ||
                    (decide (end_v - pos < ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos)))) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
        simp only [hc0, Bool.false_eq_true, hwc, ↓reduceDIte]
      exact ⟨hp, by unfold ebml_checked_ebml_read_vint_size_at_typed; rw [hp]; rfl⟩
    · intro hw1 hwm hlen
      have hwc : (((decide (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) ≤ 0)) ||
                   (decide (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) > msl))) ||
                  (decide (end_v - pos < ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos)))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      constructor
      · intro hall1
        have hp : ebml_checked_read_size_packed_typed buf pos end_v msl =
            -100 - ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) := by
          unfold ebml_checked_read_size_packed_typed
          simp only [hc0, Bool.false_eq_true, hwc, hall1, ↓reduceDIte]
        refine ⟨hp, ?_⟩
        unfold ebml_checked_ebml_read_vint_size_at_typed; rw [hp]
        simp only [show ¬ (-100 - ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) = -4) by omega,
                   show -100 - ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) < -100 by omega,
                   ↓reduceDIte]
      · intro hne
        have hp : ebml_checked_read_size_packed_typed buf pos end_v msl =
            ebml_checked_read_be_typed buf (pos + 1)
              (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) - 1)
              (aFxAndInt (ebml_checked_get_u8_typed buf pos)
                (ebml_checked_vint_data_mask_typed (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos)))) * 16 +
            ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) := by
          unfold ebml_checked_read_size_packed_typed
          simp only [hc0, Bool.false_eq_true, hwc, hne, ↓reduceDIte]
        have hdm : 0 ≤ ebml_checked_vint_data_mask_typed (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos)) ∧
            ebml_checked_vint_data_mask_typed (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos)) < 256 := by
          unfold ebml_checked_vint_data_mask_typed; repeat (first | omega | split)
        have hb0 := get_u8_bounds buf pos
        have ha := fxAnd_byte_mask_bounds (ebml_checked_get_u8_typed buf pos) _ hb0.1 hb0.2 hdm.1 hdm.2
        have hval_nn : 0 ≤ ebml_checked_read_be_typed buf (pos + 1)
              (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos) - 1)
              (aFxAndInt (ebml_checked_get_u8_typed buf pos)
                (ebml_checked_vint_data_mask_typed (ebml_checked_ebml_vint_width_typed (ebml_checked_get_u8_typed buf pos)))) :=
          read_be_nonneg buf (pos + 1) _ _ ha.1
        refine ⟨hp, ?_⟩
        unfold ebml_checked_ebml_read_vint_size_at_typed
        have hpos_r : 0 < ebml_checked_read_size_packed_typed buf pos end_v msl := by omega
        simp only [show ¬ (ebml_checked_read_size_packed_typed buf pos end_v msl = -4) by omega,
                   show ¬ (ebml_checked_read_size_packed_typed buf pos end_v msl < -100) by omega,
                   ↓reduceDIte]
        rw [hp]
        unfold ebml_checked_div_pos_typed
        simp only [show ¬ ((16 : Int) ≤ 0) by omega, ↓reduceDIte]
        rw [Int.fdiv_eq_ediv]; omega

/-- 8. Universal RFC 8794 s7.4 NUL-terminated printable ASCII string scanner (`ascii-str-len-loop`)
    and `DocType` classification (`classify-doctype`: `1` = `"webm"`, `2` = `"matroska"`,
    `3` = other printable, `-6` = empty/NUL-only/non-printable before first NUL). -/
theorem ebml_doctype_and_ascii_printable_universal (buf : List Int) (pos slen : Int) :
    (∀ i n rem : Int, (hrem : rem ≥ 0) → 0 ≤ i → i ≤ n → n - i ≤ rem →
      let r := ebml_checked_ascii_str_len_loop_typed buf pos i n rem hrem
      (r = -1 ∨ (i ≤ r ∧ r ≤ n ∧
        (∀ k : Int, i ≤ k → k < r →
          32 ≤ ebml_checked_get_u8_typed buf (pos + k) ∧
          ebml_checked_get_u8_typed buf (pos + k) ≤ 126) ∧
        (r < n → ebml_checked_get_u8_typed buf (pos + r) = 0)))) ∧
    (∀ i n rem : Int, (hrem : rem ≥ 0) → 0 ≤ i → i ≤ n → n - i ≤ rem →
      (∀ k : Int, i ≤ k → k < n →
        32 ≤ ebml_checked_get_u8_typed buf (pos + k) ∧
        ebml_checked_get_u8_typed buf (pos + k) ≤ 126) →
      ebml_checked_ascii_str_len_loop_typed buf pos i n rem hrem = n) ∧
    (∀ i n rem m : Int, (hrem : rem ≥ 0) → 0 ≤ i → i ≤ m → m < n → n - i ≤ rem →
      (∀ k : Int, i ≤ k → k < m →
        32 ≤ ebml_checked_get_u8_typed buf (pos + k) ∧
        ebml_checked_get_u8_typed buf (pos + k) ≤ 126) →
      ebml_checked_get_u8_typed buf (pos + m) = 0 →
      ebml_checked_ascii_str_len_loop_typed buf pos i n rem hrem = m) ∧
    (slen ≤ 0 → ebml_checked_classify_doctype_typed buf pos slen = -6) ∧
    (∀ hpos : 0 < slen, ebml_checked_ascii_str_len_loop_typed buf pos 0 slen slen (by omega) ≤ 0 →
      ebml_checked_classify_doctype_typed buf pos slen = -6) ∧
    ((slen = 4 ∨ (4 < slen ∧ ebml_checked_get_u8_typed buf (pos + 4) = 0)) →
      ebml_checked_get_u8_typed buf pos = 119 →
      ebml_checked_get_u8_typed buf (pos + 1) = 101 →
      ebml_checked_get_u8_typed buf (pos + 2) = 98 →
      ebml_checked_get_u8_typed buf (pos + 3) = 109 →
      ebml_checked_classify_doctype_typed buf pos slen = 1) ∧
    ((slen = 8 ∨ (8 < slen ∧ ebml_checked_get_u8_typed buf (pos + 8) = 0)) →
      ebml_checked_get_u8_typed buf pos = 109 → ebml_checked_get_u8_typed buf (pos + 1) = 97 →
      ebml_checked_get_u8_typed buf (pos + 2) = 116 → ebml_checked_get_u8_typed buf (pos + 3) = 114 →
      ebml_checked_get_u8_typed buf (pos + 4) = 111 → ebml_checked_get_u8_typed buf (pos + 5) = 115 →
      ebml_checked_get_u8_typed buf (pos + 6) = 107 → ebml_checked_get_u8_typed buf (pos + 7) = 97 →
      ebml_checked_classify_doctype_typed buf pos slen = 2) := by
  have hsound : ∀ i n rem : Int, (hrem : rem ≥ 0) → 0 ≤ i → i ≤ n → n - i ≤ rem →
      let r := ebml_checked_ascii_str_len_loop_typed buf pos i n rem hrem
      (r = -1 ∨ (i ≤ r ∧ r ≤ n ∧
        (∀ k : Int, i ≤ k → k < r →
          32 ≤ ebml_checked_get_u8_typed buf (pos + k) ∧
          ebml_checked_get_u8_typed buf (pos + k) ≤ 126) ∧
        (r < n → ebml_checked_get_u8_typed buf (pos + r) = 0))) := by
    intro i n rem hrem
    fun_induction ebml_checked_ascii_str_len_loop_typed buf pos i n rem hrem
    · intro hi0 hin hle; dsimp only
      exact Or.inr ⟨by omega, by omega, fun k hk1 hk2 => by omega, fun hlt => by omega⟩
    · intro _ _ _; exact Or.inl rfl
    · intro hi0 hin hle; dsimp only
      exact Or.inr ⟨by omega, by omega, fun k hk1 hk2 => by omega, fun hlt => by omega⟩
    · rename_i i1 rem1 hrem1 _ _ h0
      intro hi0 hin hle; dsimp only
      exact Or.inr ⟨by omega, by omega, fun k hk1 hk2 => by omega, fun _ => h0⟩
    · intro _ _ _; exact Or.inl rfl
    · rename_i i1 rem1 hrem1 _ _ c1 hnz hok ih
      intro hi0 hin hle; dsimp only at ih ⊢
      simp only [Bool.or_eq_true, decide_eq_true_eq] at hok
      rcases ih (by omega) (by omega) (by omega) with hneg | ⟨hr1, hr2, hall, hterm⟩
      · exact Or.inl hneg
      · right; refine ⟨by omega, hr2, ?_, hterm⟩
        intro k hk1 hk2
        by_cases hkeq : k = i1
        · subst hkeq; omega
        · exact hall k (by omega) hk2
  have hfull : ∀ i n rem : Int, (hrem : rem ≥ 0) → 0 ≤ i → i ≤ n → n - i ≤ rem →
      (∀ k : Int, i ≤ k → k < n →
        32 ≤ ebml_checked_get_u8_typed buf (pos + k) ∧
        ebml_checked_get_u8_typed buf (pos + k) ≤ 126) →
      ebml_checked_ascii_str_len_loop_typed buf pos i n rem hrem = n := by
    intro i n rem hrem
    fun_induction ebml_checked_ascii_str_len_loop_typed buf pos i n rem hrem
    · intro hi0 hin hle _; omega
    · intro hi0 hin hle _; omega
    · intro hi0 hin _ _; omega
    · rename_i i1 rem1 hrem1 _ _ c1 h0
      intro hi0 hin _ hall; have hc := hall i1 (by omega) (by omega); omega
    · rename_i i1 rem1 hrem1 _ _ c1 _ hbad
      intro hi0 hin _ hall; have hc := hall i1 (by omega) (by omega)
      simp only [Bool.or_eq_true, decide_eq_true_eq] at hbad; omega
    · rename_i i1 rem1 hrem1 _ _ c1 _ _ ih
      intro hi0 hin hle hall
      exact ih (by omega) (by omega) (by omega) (fun k hk1 hk2 => hall k (by omega) hk2)
  have hnul : ∀ i n rem m : Int, (hrem : rem ≥ 0) → 0 ≤ i → i ≤ m → m < n → n - i ≤ rem →
      (∀ k : Int, i ≤ k → k < m →
        32 ≤ ebml_checked_get_u8_typed buf (pos + k) ∧
        ebml_checked_get_u8_typed buf (pos + k) ≤ 126) →
      ebml_checked_get_u8_typed buf (pos + m) = 0 →
      ebml_checked_ascii_str_len_loop_typed buf pos i n rem hrem = m := by
    intro i n rem m hrem
    fun_induction ebml_checked_ascii_str_len_loop_typed buf pos i n rem hrem
    · intro hi0 him hmn hle _ _; omega
    · intro hi0 him hmn hle _ _; omega
    · intro hi0 him hmn _ _ _; omega
    · rename_i i1 rem1 hrem1 _ _ c1 h0
      intro hi0 him hmn _ hall _
      by_cases heq : i1 = m
      · exact heq
      · have hc := hall i1 (by omega) (by omega); omega
    · rename_i i1 rem1 hrem1 _ _ c1 hnz hbad
      intro hi0 him hmn _ hall hm0
      by_cases heq : i1 = m
      · subst heq; exact False.elim (hnz hm0)
      · have hc := hall i1 (by omega) (by omega)
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hbad; omega
    · rename_i i1 rem1 hrem1 _ _ c1 hnz _ ih
      intro hi0 him hmn hle hall hm0
      by_cases heq : i1 = m
      · subst heq; exact False.elim (hnz hm0)
      · exact ih (by omega) (by omega) hmn (by omega) (fun k hk1 hk2 => hall k (by omega) hk2) hm0
  refine ⟨hsound, hfull, hnul, ?_, ?_, ?_, ?_⟩
  · intro hs; unfold ebml_checked_classify_doctype_typed; simp only [hs, ↓reduceDIte]
  · intro hs hle; unfold ebml_checked_classify_doctype_typed
    simp only [show ¬ (slen ≤ 0) by omega, hle, ↓reduceDIte]
  · intro hs hb0 hb1 hb2 hb3
    have hall4 : ∀ k : Int, 0 ≤ k → k < 4 →
        32 ≤ ebml_checked_get_u8_typed buf (pos + k) ∧ ebml_checked_get_u8_typed buf (pos + k) ≤ 126 := by
      intro k hk0 hk4
      have hk : k = 0 ∨ k = 1 ∨ k = 2 ∨ k = 3 := by omega
      rcases hk with rfl | rfl | rfl | rfl
      · rw [Int.add_zero, hb0]; omega
      · rw [hb1]; omega
      · rw [hb2]; omega
      · rw [hb3]; omega
    have hllen : ebml_checked_ascii_str_len_loop_typed buf pos 0 slen slen (by omega) = 4 := by
      rcases hs with rfl | ⟨hgt, h0⟩
      · exact hfull 0 4 4 (by omega) (by omega) (by omega) (by omega) hall4
      · exact hnul 0 slen slen 4 (by omega) (by omega) (by omega) hgt (by omega) hall4 h0
    have hbe : ebml_checked_read_be_typed buf pos 4 0 = 2003133037 := by
      unfold ebml_checked_read_be_typed ebml_checked_read_be4_typed
      simp only [Int.reduceEq, hb0, hb1, hb2, hb3, ↓reduceDIte]; rfl
    have hspos : ¬ (slen ≤ 0) := by rcases hs with rfl | ⟨hgt, _⟩ <;> omega
    have h4 : (4 : Int) ≤ slen := by rcases hs with rfl | ⟨hgt, _⟩ <;> omega
    unfold ebml_checked_classify_doctype_typed
    simp only [hspos, hllen, show ¬ ((4 : Int) ≤ 0) by omega, hbe, decide_true, ↓reduceDIte]
  · intro hs hb0 hb1 hb2 hb3 hb4 hb5 hb6 hb7
    have hall8 : ∀ k : Int, 0 ≤ k → k < 8 →
        32 ≤ ebml_checked_get_u8_typed buf (pos + k) ∧ ebml_checked_get_u8_typed buf (pos + k) ≤ 126 := by
      intro k hk0 hk8
      have hk : k = 0 ∨ k = 1 ∨ k = 2 ∨ k = 3 ∨ k = 4 ∨ k = 5 ∨ k = 6 ∨ k = 7 := by omega
      rcases hk with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
      · rw [Int.add_zero, hb0]; omega
      · rw [hb1]; omega
      · rw [hb2]; omega
      · rw [hb3]; omega
      · rw [hb4]; omega
      · rw [hb5]; omega
      · rw [hb6]; omega
      · rw [hb7]; omega
    have hllen : ebml_checked_ascii_str_len_loop_typed buf pos 0 slen slen (by omega) = 8 := by
      rcases hs with rfl | ⟨hgt, h0⟩
      · exact hfull 0 8 8 (by omega) (by omega) (by omega) (by omega) hall8
      · exact hnul 0 slen slen 8 (by omega) (by omega) (by omega) hgt (by omega) hall8 h0
    have hbe1 : ebml_checked_read_be_typed buf pos 4 0 = 1835103346 := by
      unfold ebml_checked_read_be_typed ebml_checked_read_be4_typed
      simp only [show ¬ ((4 : Int) = 0) by omega, show ¬ ((4 : Int) = 1) by omega,
                 show ¬ ((4 : Int) = 2) by omega, show ¬ ((4 : Int) = 3) by omega,
                 hb0, hb1, hb2, hb3, ↓reduceDIte]; rfl
    have hbe2 : ebml_checked_read_be_typed buf (pos + 4) 4 0 = 1869835105 := by
      unfold ebml_checked_read_be_typed ebml_checked_read_be4_typed
      have hp5 : pos + 4 + 1 = pos + 5 := by omega
      have hp6 : pos + 4 + 2 = pos + 6 := by omega
      have hp7 : pos + 4 + 3 = pos + 7 := by omega
      simp only [show ¬ ((4 : Int) = 0) by omega, show ¬ ((4 : Int) = 1) by omega,
                 show ¬ ((4 : Int) = 2) by omega, show ¬ ((4 : Int) = 3) by omega,
                 hp5, hp6, hp7, hb4, hb5, hb6, hb7, ↓reduceDIte]; rfl
    have hspos : ¬ (slen ≤ 0) := by rcases hs with rfl | ⟨hgt, _⟩ <;> omega
    unfold ebml_checked_classify_doctype_typed
    simp only [hspos, hllen, show ¬ ((8 : Int) ≤ 0) by omega, show ¬ ((8 : Int) = 4) by omega,
               hbe1, hbe2, decide_true, Bool.false_eq_true, ↓reduceDIte]

/-- 9. Universal EBML Header child bitmask (`hdr-child-bit`), zero-length uint defaults
    (`hdr-child-default`, RFC 8794 s11.2), and field validation (`hdr-child-bad?`). -/
theorem ebml_header_child_predicates_universal (v dk sz ec : Int) :
    (ebml_checked_hdr_child_bit_typed 17030 = 1 ∧ ebml_checked_hdr_child_bit_typed 17143 = 2 ∧
     ebml_checked_hdr_child_bit_typed 17138 = 4 ∧ ebml_checked_hdr_child_bit_typed 17139 = 8 ∧
     ebml_checked_hdr_child_bit_typed 17026 = 16 ∧ ebml_checked_hdr_child_bit_typed 17031 = 32 ∧
     ebml_checked_hdr_child_bit_typed 17029 = 64 ∧ ebml_checked_hdr_child_bit_typed 191 = 0) ∧
    (ebml_checked_hdr_child_default_typed 17030 = 1 ∧ ebml_checked_hdr_child_default_typed 17143 = 1 ∧
     ebml_checked_hdr_child_default_typed 17138 = 4 ∧ ebml_checked_hdr_child_default_typed 17139 = 8 ∧
     ebml_checked_hdr_child_default_typed 17031 = 1 ∧ ebml_checked_hdr_child_default_typed 17029 = 1) ∧
    (ebml_checked_hdr_child_bad_p_typed 17030 v dk sz ec = true ↔ v ≠ 1) ∧
    (ebml_checked_hdr_child_bad_p_typed 17143 v dk sz ec = true ↔ v ≠ 1) ∧
    (ebml_checked_hdr_child_bad_p_typed 17138 v dk sz ec = true ↔ v ≠ 4) ∧
    (ebml_checked_hdr_child_bad_p_typed 17139 v dk sz ec = true ↔ v < 1 ∨ v > 8) ∧
    (ebml_checked_hdr_child_bad_p_typed 17026 v dk sz ec = true ↔ dk < 0) ∧
    (ebml_checked_hdr_child_bad_p_typed 17031 v dk sz ec = true ↔ v ≤ 0) ∧
    (ebml_checked_hdr_child_bad_p_typed 17029 v dk sz ec = true ↔ v ≤ 0) ∧
    (ebml_checked_hdr_child_bad_p_typed 191 v dk sz ec = true ↔ sz ≠ 4 ∨ ec ≠ 1) := by
  refine ⟨by decide, by decide, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  all_goals
    unfold ebml_checked_hdr_child_bad_p_typed
    simp only [Int.reduceEq, Bool.not_eq_true', Bool.or_eq_true, decide_eq_false_iff_not,
               decide_eq_true_eq, ↓reduceDIte]

/-- 10. Universal EBML Header scanner (`scan-ebml-header-loop`) terminal, step & guard invariants:
    missing `DocType`, invalid `DocTypeReadVersion > DocTypeVersion`, depth/element cap `-9`,
    unknown-size child `-5`, child overrun `-6`, and valid completion populating slots `0..5, 9`. -/
theorem ebml_scan_header_loop_universal
    (buf mt : List Int) (cur hend max_e max_d seen dk erv dtv dtrv msl ec rem : Int)
    (hrem : rem ≥ 0) (hm : 10 ≤ aI64VecLenTyped mt) :
    (cur ≥ hend →
      ((ebml_checked_flag_set_p_typed seen 16 = false ∨ dtv ≤ 0 ∨ dtrv ≤ 0 ∨ dtrv > dtv) →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_ebml_header_loop_typed buf cur hend max_e max_d seen dk erv dtv dtrv msl ec mt rem hrem) = -6) ∧
      (ebml_checked_flag_set_p_typed seen 16 = true → 0 < dtv → 0 < dtrv → dtrv ≤ dtv →
        let out := ebml_checked_scan_ebml_header_loop_typed buf cur hend max_e max_d seen dk erv dtv dtrv msl ec mt rem hrem
        ebml_checked_ebml_meta_rc_typed out = 0 ∧
        aI64VecRefTyped out 1 = dk ∧ aI64VecRefTyped out 2 = erv ∧
        aI64VecRefTyped out 3 = dtrv ∧ aI64VecRefTyped out 4 = msl ∧
        aI64VecRefTyped out 5 = hend ∧ aI64VecRefTyped out 9 = ec)) ∧
    (cur < hend → rem ≤ 0 →
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_scan_ebml_header_loop_typed buf cur hend max_e max_d seen dk erv dtv dtrv msl ec mt rem hrem) = -6) ∧
    (cur < hend → 0 < rem → (max_d < 2 ∨ ec ≥ max_e) →
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_scan_ebml_header_loop_typed buf cur hend max_e max_d seen dk erv dtv dtrv msl ec mt rem hrem) = -9) ∧
    (cur < hend → 0 < rem → 2 ≤ max_d → ec < max_e →
      let idr := ebml_checked_ebml_read_vint_id_at_typed buf cur hend
      let sp := cur + aFxAndInt idr 7
      let szr := ebml_checked_read_size_packed_typed buf sp hend 8
      0 ≤ idr →
      (szr < -100 →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_ebml_header_loop_typed buf cur hend max_e max_d seen dk erv dtv dtrv msl ec mt rem hrem) = -5) ∧
      (0 ≤ szr → ebml_checked_div_pos_typed szr 16 > hend - (sp + aFxAndInt szr 15) →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_ebml_header_loop_typed buf cur hend max_e max_d seen dk erv dtv dtrv msl ec mt rem hrem) = -6)) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hge
    constructor
    · intro hbad
      rw [ebml_checked_scan_ebml_header_loop_typed]
      have hc : ((((!(ebml_checked_flag_set_p_typed seen 16)) || (decide (dtv ≤ 0))) ||
                  (decide (dtrv ≤ 0))) || (decide (dtrv > dtv))) = true := by
        rcases hbad with h1 | h2 | h3 | h4
        · rw [h1]; rfl
        · simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inl (Or.inl (Or.inr h2))
        · simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inl (Or.inr h3)
        · simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inr h4
      simp only [hge, hc, ↓reduceDIte]
      exact meta_fail_rc mt (-6) hm
    · intro hseen hdtv hdtrv hle
      rw [ebml_checked_scan_ebml_header_loop_typed]
      have hc : ((((!(ebml_checked_flag_set_p_typed seen 16)) || (decide (dtv ≤ 0))) ||
                  (decide (dtrv ≤ 0))) || (decide (dtrv > dtv))) = false := by
        simp only [hseen, Bool.not_true, Bool.false_or, Bool.or_eq_false_iff, decide_eq_false_iff_not]
        omega
      simp only [hge, hc, Bool.false_eq_true, ↓reduceDIte]
      refine ⟨meta_write_rc mt hm 0 dk erv dtrv msl hend 0 0 0 ec, ?_, ?_, ?_, ?_, ?_, ?_⟩
      · exact meta_write_ref mt hm 0 dk erv dtrv msl hend 0 0 0 ec 1 (by omega) (by omega)
      · exact meta_write_ref mt hm 0 dk erv dtrv msl hend 0 0 0 ec 2 (by omega) (by omega)
      · exact meta_write_ref mt hm 0 dk erv dtrv msl hend 0 0 0 ec 3 (by omega) (by omega)
      · exact meta_write_ref mt hm 0 dk erv dtrv msl hend 0 0 0 ec 4 (by omega) (by omega)
      · exact meta_write_ref mt hm 0 dk erv dtrv msl hend 0 0 0 ec 5 (by omega) (by omega)
      · exact meta_write_ref mt hm 0 dk erv dtrv msl hend 0 0 0 ec 9 (by omega) (by omega)
  · intro hlt hr
    rw [ebml_checked_scan_ebml_header_loop_typed]
    simp only [show ¬ (cur ≥ hend) by omega, hr, ↓reduceDIte]
    exact meta_fail_rc mt (-6) hm
  · intro hlt hr hcap
    rw [ebml_checked_scan_ebml_header_loop_typed]
    have hc : ((decide (max_d < 2)) || (decide (ec ≥ max_e))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [show ¬ (cur ≥ hend) by omega, show ¬ (rem ≤ 0) by omega, hc, ↓reduceDIte]
    exact meta_fail_rc mt (-9) hm
  · dsimp only; intro hlt hr hd hec hidr
    have hc : ((decide (max_d < 2)) || (decide (ec ≥ max_e))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    constructor
    · intro hunk
      rw [ebml_checked_scan_ebml_header_loop_typed]
      simp only [show ¬ (cur ≥ hend) by omega, show ¬ (rem ≤ 0) by omega, hc, Bool.false_eq_true,
                 show ¬ (ebml_checked_ebml_read_vint_id_at_typed buf cur hend < 0) by omega,
                 hunk, ↓reduceDIte]
      rw [meta_fail_rc mt (-5) hm]
    · intro hsz0 hovr
      rw [ebml_checked_scan_ebml_header_loop_typed]
      simp only [show ¬ (cur ≥ hend) by omega, show ¬ (rem ≤ 0) by omega, hc, Bool.false_eq_true,
                 show ¬ (ebml_checked_ebml_read_vint_id_at_typed buf cur hend < 0) by omega,
                 show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7) hend 8 < -100) by omega,
                 show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7) hend 8 < 0) by omega,
                 hovr, ↓reduceDIte]
      rw [meta_fail_rc mt (-6) hm]

/-! ## Section 4: SimpleBlock / Block Framing & Lacing Modes 0/1/2/3 (Theorems 11-13) -/

/-- 11. Universal Xiph lacing scanner (`scan-xiph-lacing`):
    terminal bound check (`sum ≤ bend - cur ↔ 0`, else `-8`), fuel/EOF rejection (`-8`),
    byte overflow rejection (`-8`), exact `255`-continuation inductive step (adds `255` and keeps
    `left` unchanged until `< 255`), and return value strictly in `{0, -8}`. -/
theorem ebml_xiph_lacing_universal (buf : List Int) (cur bend left sum rem : Int) (hrem : rem ≥ 0) :
    (left ≤ 0 →
      (sum ≤ bend - cur → ebml_checked_scan_xiph_lacing_typed buf cur bend left sum rem hrem = 0) ∧
      (sum > bend - cur → ebml_checked_scan_xiph_lacing_typed buf cur bend left sum rem hrem = -8)) ∧
    (0 < left → (rem ≤ 0 ∨ cur ≥ bend) →
      ebml_checked_scan_xiph_lacing_typed buf cur bend left sum rem hrem = -8) ∧
    (0 < left → 0 < rem → cur < bend →
      ebml_checked_get_u8_typed buf cur > (bend - (cur + 1)) - sum →
      ebml_checked_scan_xiph_lacing_typed buf cur bend left sum rem hrem = -8) ∧
    (0 < left → ∀ (hr : 0 < rem), cur < bend →
      let b := ebml_checked_get_u8_typed buf cur
      b ≤ (bend - (cur + 1)) - sum →
      (b = 255 →
        ebml_checked_scan_xiph_lacing_typed buf cur bend left sum rem hrem =
          ebml_checked_scan_xiph_lacing_typed buf (cur + 1) bend left (sum + 255) (rem - 1) (by omega)) ∧
      (b ≠ 255 →
        ebml_checked_scan_xiph_lacing_typed buf cur bend left sum rem hrem =
          ebml_checked_scan_xiph_lacing_typed buf (cur + 1) bend (left - 1) (sum + b) (rem - 1) (by omega))) ∧
    (ebml_checked_scan_xiph_lacing_typed buf cur bend left sum rem hrem = 0 ∨
      ebml_checked_scan_xiph_lacing_typed buf cur bend left sum rem hrem = -8) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hl; constructor
    · intro hs; rw [ebml_checked_scan_xiph_lacing_typed]; simp only [hl, hs, ↓reduceDIte]
    · intro hs; rw [ebml_checked_scan_xiph_lacing_typed]
      simp only [hl, show ¬ (sum ≤ bend - cur) by omega, ↓reduceDIte]
  · intro hl hor; rw [ebml_checked_scan_xiph_lacing_typed]
    rcases hor with hr | hc
    · simp only [show ¬ (left ≤ 0) by omega, hr, ↓reduceDIte]
    · split
      · omega
      · split
        · rfl
        · simp only [hc, ↓reduceDIte]
  · intro hl hr hc hovf; rw [ebml_checked_scan_xiph_lacing_typed]
    simp only [show ¬ (left ≤ 0) by omega, show ¬ (rem ≤ 0) by omega, show ¬ (cur ≥ bend) by omega,
               hovf, ↓reduceDIte]
  · dsimp only; intro hl hr hc hfit
    have hnf : ¬ (ebml_checked_get_u8_typed buf cur > (bend - (cur + 1)) - sum) := by omega
    constructor
    · intro hb; rw [ebml_checked_scan_xiph_lacing_typed]
      simp only [show ¬ (left ≤ 0) by omega, show ¬ (rem ≤ 0) by omega, show ¬ (cur ≥ bend) by omega,
                 hb, show ¬ ((255 : Int) > (bend - (cur + 1)) - sum) by omega, ↓reduceDIte]
    · intro hne; rw [ebml_checked_scan_xiph_lacing_typed]
      simp only [show ¬ (left ≤ 0) by omega, show ¬ (rem ≤ 0) by omega, show ¬ (cur ≥ bend) by omega,
                 hnf, hne, ↓reduceDIte]
  · fun_induction ebml_checked_scan_xiph_lacing_typed buf cur bend left sum rem hrem
    · exact Or.inl rfl
    · exact Or.inr rfl
    · exact Or.inr rfl
    · exact Or.inr rfl
    · exact Or.inr rfl
    · rename_i ih; exact ih

/-- 12. Universal EBML lacing (`read-vint-raw-packed`, `ebml-lacing-step`, `scan-ebml-lacing`):
    raw VINT decoding for BOTH first frame size and subsequent signed deltas (RFC 9559 s10.3.3:
    all-ones `0xFF` decodes as `val=127` / `2033`, NOT unknown-size), bad VINT -> `-8`,
    negative signed-delta frame size -> `-8`, overflow-safe per-step cumulative
    guard `fsize > (bend - nxt) - sum -> -8`, inductive step, terminal bound check, and return in `{0, -8}`. -/
theorem ebml_ebml_lacing_universal (buf : List Int) (cur bend left prev sum rem : Int)
    (first : Bool) (hrem : rem ≥ 0) :
    (ebml_checked_check_bounds_typed (aU8VecLenTyped buf) cur bend = true → cur < bend →
      ebml_checked_get_u8_typed buf cur = 255 →
      ebml_checked_read_vint_raw_packed_typed buf cur bend = 2033) ∧
    (let szr := ebml_checked_read_vint_raw_packed_typed buf cur bend
     (szr < 0 → ebml_checked_ebml_lacing_step_typed buf cur bend prev first = -8) ∧
     (0 ≤ szr →
       let val := ebml_checked_div_pos_typed szr 16
       let w := aFxAndInt szr 15
       let fsize := if first then val else prev + (val - ebml_checked_vint_signed_bias_typed w)
       ((fsize < 0 ∨ fsize > 72057594037927935) →
         ebml_checked_ebml_lacing_step_typed buf cur bend prev first = -8) ∧
       (0 ≤ fsize → fsize ≤ 72057594037927935 →
         ebml_checked_ebml_lacing_step_typed buf cur bend prev first = fsize * 16 + w))) ∧
    (left ≤ 0 →
      (sum ≤ bend - cur →
        ebml_checked_scan_ebml_lacing_typed buf cur bend left prev sum first rem hrem = 0) ∧
      (sum > bend - cur →
        ebml_checked_scan_ebml_lacing_typed buf cur bend left prev sum first rem hrem = -8)) ∧
    (0 < left → (rem ≤ 0 ∨ cur ≥ bend) →
      ebml_checked_scan_ebml_lacing_typed buf cur bend left prev sum first rem hrem = -8) ∧
    (0 < left → ∀ (hr : 0 < rem), cur < bend →
      let st := ebml_checked_ebml_lacing_step_typed buf cur bend prev first
      let fsize := ebml_checked_div_pos_typed st 16
      let nxt := cur + aFxAndInt st 15
      0 ≤ st →
      (fsize > (bend - nxt) - sum →
        ebml_checked_scan_ebml_lacing_typed buf cur bend left prev sum first rem hrem = -8) ∧
      (fsize ≤ (bend - nxt) - sum →
        ebml_checked_scan_ebml_lacing_typed buf cur bend left prev sum first rem hrem =
          ebml_checked_scan_ebml_lacing_typed buf nxt bend (left - 1) fsize (sum + fsize) false (rem - 1) (by omega))) ∧
    (ebml_checked_scan_ebml_lacing_typed buf cur bend left prev sum first rem hrem = 0 ∨
      ebml_checked_scan_ebml_lacing_typed buf cur bend left prev sum first rem hrem = -8) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hb hlt h255; unfold ebml_checked_read_vint_raw_packed_typed
    have hnot : ((!(ebml_checked_check_bounds_typed (aU8VecLenTyped buf) cur bend)) || (decide (cur ≥ bend))) = false := by
      rw [hb]; simp only [Bool.not_true, Bool.false_or, decide_eq_false_iff_not]; omega
    simp only [hnot, Bool.false_eq_true, h255, ↓reduceDIte]
    have hw : ebml_checked_ebml_vint_width_typed 255 = 1 := by decide
    have hm : aFxAndInt 255 (ebml_checked_vint_data_mask_typed 1) = 127 := by decide
    simp only [hw, show ((decide ((1 : Int) ≤ 0)) || (decide (bend - cur < 1))) = false by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceDIte]
    rw [show (1 - 1 : Int) = 0 from rfl, hm]
    unfold ebml_checked_read_be_typed; simp only [Int.reduceEq, ↓reduceDIte]; rfl
  · constructor
    · intro hneg; unfold ebml_checked_ebml_lacing_step_typed
      simp only [hneg, ↓reduceDIte]
    · intro hnn
      constructor
      · intro hf; unfold ebml_checked_ebml_lacing_step_typed
        simp only [show ¬ (ebml_checked_read_vint_raw_packed_typed buf cur bend < 0) by omega, ↓reduceDIte]
        cases first
        · simp only [Bool.false_eq_true, ↓reduceIte, ↓reduceDIte] at hf ⊢
          split
          · rfl
          · rename_i hnot; exfalso; simp only [Bool.or_eq_true, decide_eq_true_eq] at hnot; exact hnot hf
        · simp only [↓reduceIte, ↓reduceDIte] at hf ⊢
          split
          · rfl
          · rename_i hnot; exfalso; simp only [Bool.or_eq_true, decide_eq_true_eq] at hnot; exact hnot hf
      · intro hf0 hfmax; unfold ebml_checked_ebml_lacing_step_typed
        simp only [show ¬ (ebml_checked_read_vint_raw_packed_typed buf cur bend < 0) by omega, ↓reduceDIte]
        cases first
        · simp only [Bool.false_eq_true, ↓reduceIte, ↓reduceDIte] at hf0 hfmax ⊢
          split
          · rename_i hbad; exfalso; simp only [Bool.or_eq_true, decide_eq_true_eq] at hbad; omega
          · rfl
        · simp only [↓reduceIte, ↓reduceDIte] at hf0 hfmax ⊢
          split
          · rename_i hbad; exfalso; simp only [Bool.or_eq_true, decide_eq_true_eq] at hbad; omega
          · rfl
  · intro hl; constructor
    · intro hs; rw [ebml_checked_scan_ebml_lacing_typed]; simp only [hl, hs, ↓reduceDIte]
    · intro hs; rw [ebml_checked_scan_ebml_lacing_typed]
      simp only [hl, show ¬ (sum ≤ bend - cur) by omega, ↓reduceDIte]
  · intro hl hor; rw [ebml_checked_scan_ebml_lacing_typed]
    rcases hor with hr | hc
    · simp only [show ¬ (left ≤ 0) by omega, hr, ↓reduceDIte]
    · split
      · omega
      · split
        · rfl
        · simp only [hc, ↓reduceDIte]
  · dsimp only; intro hl hr hc hst
    have hst' : ¬ (ebml_checked_ebml_lacing_step_typed buf cur bend prev first < 0) := by omega
    constructor
    · intro hovf; rw [ebml_checked_scan_ebml_lacing_typed]
      simp only [show ¬ (left ≤ 0) by omega, show ¬ (rem ≤ 0) by omega, show ¬ (cur ≥ bend) by omega,
                 hst', hovf, ↓reduceDIte]
    · intro hfit; rw [ebml_checked_scan_ebml_lacing_typed]
      simp only [show ¬ (left ≤ 0) by omega, show ¬ (rem ≤ 0) by omega, show ¬ (cur ≥ bend) by omega,
                 hst', show ¬ (ebml_checked_div_pos_typed (ebml_checked_ebml_lacing_step_typed buf cur bend prev first) 16 >
                               (bend - (cur + aFxAndInt (ebml_checked_ebml_lacing_step_typed buf cur bend prev first) 15)) - sum) by omega,
                 ↓reduceDIte]
  · fun_induction ebml_checked_scan_ebml_lacing_typed buf cur bend left prev sum first rem hrem
    · exact Or.inl rfl
    · exact Or.inr rfl
    · exact Or.inr rfl
    · exact Or.inr rfl
    · exact Or.inr rfl
    · exact Or.inr rfl
    · rename_i ih; exact ih

/-- 13. Universal SimpleBlock (`is_simple = true`) & Block (`is_simple = false`) framing, raw VINT
    TrackNumber (`0xFF` = 127 valid), O(1) three-50-bit-mask track-reference & `FlagLacing` policy
    (`block-track-ok?` covering tracks `1..150`, fail-closed `false` outside `1..150`), explicit `-9`
    on `TrackNumber > 150`, reserved flag bits (`112` vs `241`), single-frame lacing rejection, and
    lacing modes (`0/1/2/3`). -/
theorem ebml_validate_block_payload_universal (buf : List Int)
    (bstart bend max_bb d0 d1 d2 l0 l1 l2 tn_arg lace_arg : Int) (is_simple tracks_seen : Bool) :
    (ebml_checked_block_track_ok_p_typed false d0 d1 d2 l0 l1 l2 tn_arg lace_arg = true) ∧
    ((tn_arg ≤ 0 ∨ tn_arg > 150) →
      ebml_checked_block_track_ok_p_typed true d0 d1 d2 l0 l1 l2 tn_arg lace_arg = false) ∧
    (1 ≤ tn_arg → tn_arg ≤ 50 →
      (ebml_checked_block_track_ok_p_typed true d0 d1 d2 l0 l1 l2 tn_arg lace_arg = true ↔
        aFxAndInt d0 (aFxShlInt 1 (aFxSubInt tn_arg 1)) ≠ 0 ∧
        (lace_arg = 0 ∨ aFxAndInt l0 (aFxShlInt 1 (aFxSubInt tn_arg 1)) = 0))) ∧
    (51 ≤ tn_arg → tn_arg ≤ 100 →
      (ebml_checked_block_track_ok_p_typed true d0 d1 d2 l0 l1 l2 tn_arg lace_arg = true ↔
        aFxAndInt d1 (aFxShlInt 1 (aFxSubInt tn_arg 51)) ≠ 0 ∧
        (lace_arg = 0 ∨ aFxAndInt l1 (aFxShlInt 1 (aFxSubInt tn_arg 51)) = 0))) ∧
    (101 ≤ tn_arg → tn_arg ≤ 150 →
      (ebml_checked_block_track_ok_p_typed true d0 d1 d2 l0 l1 l2 tn_arg lace_arg = true ↔
        aFxAndInt d2 (aFxShlInt 1 (aFxSubInt tn_arg 101)) ≠ 0 ∧
        (lace_arg = 0 ∨ aFxAndInt l2 (aFxShlInt 1 (aFxSubInt tn_arg 101)) = 0))) ∧
    ((bend - bstart < 4 ∨ bend - bstart > max_bb) →
      ebml_checked_validate_block_payload_typed buf bstart bend max_bb is_simple tracks_seen d0 d1 d2 l0 l1 l2 = -8) ∧
    (4 ≤ bend - bstart → bend - bstart ≤ max_bb →
      ebml_checked_read_vint_raw_packed_typed buf bstart bend < 0 →
      ebml_checked_validate_block_payload_typed buf bstart bend max_bb is_simple tracks_seen d0 d1 d2 l0 l1 l2 = -8) ∧
    (4 ≤ bend - bstart → bend - bstart ≤ max_bb →
      let tnr := ebml_checked_read_vint_raw_packed_typed buf bstart bend
      let tn := ebml_checked_div_pos_typed tnr 16
      let tw := aFxAndInt tnr 15
      let he := bstart + tw + 3
      let flg := ebml_checked_get_u8_typed buf (bstart + tw + 2)
      let res_mask := if is_simple then 112 else 241
      let lace := aFxAndInt (aFxShrInt flg 1) 3
      0 ≤ tnr →
      (tn ≤ 0 →
        ebml_checked_validate_block_payload_typed buf bstart bend max_bb is_simple tracks_seen d0 d1 d2 l0 l1 l2 = -8) ∧
      (0 < tn → he > bend →
        ebml_checked_validate_block_payload_typed buf bstart bend max_bb is_simple tracks_seen d0 d1 d2 l0 l1 l2 = -8) ∧
      (0 < tn → he ≤ bend → tn > 150 →
        ebml_checked_validate_block_payload_typed buf bstart bend max_bb is_simple tracks_seen d0 d1 d2 l0 l1 l2 = -9) ∧
      (0 < tn → tn ≤ 150 → he ≤ bend → aFxAndInt flg res_mask ≠ 0 →
        ebml_checked_validate_block_payload_typed buf bstart bend max_bb is_simple tracks_seen d0 d1 d2 l0 l1 l2 = -8) ∧
      (0 < tn → tn ≤ 150 → he ≤ bend → aFxAndInt flg res_mask = 0 →
        ebml_checked_block_track_ok_p_typed tracks_seen d0 d1 d2 l0 l1 l2 tn lace = false →
        ebml_checked_validate_block_payload_typed buf bstart bend max_bb is_simple tracks_seen d0 d1 d2 l0 l1 l2 = -8) ∧
      (0 < tn → tn ≤ 150 → he ≤ bend → aFxAndInt flg res_mask = 0 →
        ebml_checked_block_track_ok_p_typed tracks_seen d0 d1 d2 l0 l1 l2 tn lace = true → lace = 0 →
        ebml_checked_validate_block_payload_typed buf bstart bend max_bb is_simple tracks_seen d0 d1 d2 l0 l1 l2 = 0) ∧
      (0 < tn → tn ≤ 150 → he < bend → aFxAndInt flg res_mask = 0 →
        ebml_checked_block_track_ok_p_typed tracks_seen d0 d1 d2 l0 l1 l2 tn lace = true →
        lace ≠ 0 → ebml_checked_get_u8_typed buf he = 0 →
        ebml_checked_validate_block_payload_typed buf bstart bend max_bb is_simple tracks_seen d0 d1 d2 l0 l1 l2 = -8) ∧
      (0 < tn → tn ≤ 150 → he < bend → aFxAndInt flg res_mask = 0 →
        ebml_checked_block_track_ok_p_typed tracks_seen d0 d1 d2 l0 l1 l2 tn lace = true →
        ebml_checked_get_u8_typed buf he ≠ 0 → lace = 2 →
        (ebml_checked_mod_pos_typed (bend - (he + 1)) (ebml_checked_get_u8_typed buf he + 1) = 0 ↔
          ebml_checked_validate_block_payload_typed buf bstart bend max_bb is_simple tracks_seen d0 d1 d2 l0 l1 l2 = 0))) ∧
    (ebml_checked_validate_block_payload_typed buf bstart bend max_bb is_simple tracks_seen d0 d1 d2 l0 l1 l2 = 0 ∨
      ebml_checked_validate_block_payload_typed buf bstart bend max_bb is_simple tracks_seen d0 d1 d2 l0 l1 l2 = -8 ∨
      ebml_checked_validate_block_payload_typed buf bstart bend max_bb is_simple tracks_seen d0 d1 d2 l0 l1 l2 = -9) := by
  refine ⟨by unfold ebml_checked_block_track_ok_p_typed; rfl, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hoob; unfold ebml_checked_block_track_ok_p_typed
    have hc : ((decide (tn_arg ≤ 0)) || (decide (tn_arg > 150))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hoob
    simp only [Bool.not_true, Bool.false_eq_true, hc, ↓reduceDIte]
  · intro h1 h50; unfold ebml_checked_block_track_ok_p_typed
    have hc : ((decide (tn_arg ≤ 0)) || (decide (tn_arg > 150))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [Bool.not_true, Bool.false_eq_true, hc, h50, ↓reduceDIte, Bool.and_eq_true,
               Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]
  · intro h51 h100; unfold ebml_checked_block_track_ok_p_typed
    have hc : ((decide (tn_arg ≤ 0)) || (decide (tn_arg > 150))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [Bool.not_true, Bool.false_eq_true, hc, show ¬ (tn_arg ≤ 50) by omega, h100,
               ↓reduceDIte, Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true',
               decide_eq_false_iff_not, decide_eq_true_eq]
  · intro h101 h150; unfold ebml_checked_block_track_ok_p_typed
    have hc : ((decide (tn_arg ≤ 0)) || (decide (tn_arg > 150))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [Bool.not_true, Bool.false_eq_true, hc, show ¬ (tn_arg ≤ 50) by omega,
               show ¬ (tn_arg ≤ 100) by omega, ↓reduceDIte, Bool.and_eq_true, Bool.or_eq_true,
               Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]
  · intro h; unfold ebml_checked_validate_block_payload_typed
    have hc : ((decide (bend - bstart < 4)) || (decide (bend - bstart > max_bb))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_left hc]
  · intro h4 hmax htnr; unfold ebml_checked_validate_block_payload_typed
    have hc : ((decide (bend - bstart < 4)) || (decide (bend - bstart > max_bb))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    rw [dite_eq_right (by rw [hc]; decide), dite_eq_left htnr]
  · dsimp only; intro h4 hmax htnr
    have hc : ((decide (bend - bstart < 4)) || (decide (bend - bstart > max_bb))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hcf : ¬ (((decide (bend - bstart < 4)) || (decide (bend - bstart > max_bb))) = true) := by
      rw [hc]; decide
    have htnr_nn : ¬ (ebml_checked_read_vint_raw_packed_typed buf bstart bend < 0) := by omega
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    · intro htn0; unfold ebml_checked_validate_block_payload_typed
      rw [dite_eq_right hcf, dite_eq_right htnr_nn, dite_eq_left htn0]
    · intro htnp hgt; unfold ebml_checked_validate_block_payload_typed
      rw [dite_eq_right hcf, dite_eq_right htnr_nn,
          dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 16 ≤ 0) by omega),
          dite_eq_left hgt]
    · intro htnp hle hgt150; unfold ebml_checked_validate_block_payload_typed
      rw [dite_eq_right hcf, dite_eq_right htnr_nn,
          dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 16 ≤ 0) by omega),
          dite_eq_right (show ¬ (bstart + aFxAndInt (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 15 + 3 > bend) by omega),
          dite_eq_left hgt150]
    · intro htnp hle150 hle hres; unfold ebml_checked_validate_block_payload_typed
      rw [dite_eq_right hcf, dite_eq_right htnr_nn,
          dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 16 ≤ 0) by omega),
          dite_eq_right (show ¬ (bstart + aFxAndInt (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 15 + 3 > bend) by omega),
          dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 16 > 150) by omega)]
      have hrb : (!(decide (aFxAndInt (ebml_checked_get_u8_typed buf (bstart + aFxAndInt (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 15 + 2))
                  (if _h : is_simple = true then 112 else 241) = 0))) = true := by
        cases is_simple <;> simp only [Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, Bool.not_eq_true',
                                        decide_eq_false_iff_not] at hres ⊢ <;> exact hres
      rw [dite_eq_left hrb]
    · intro htnp hle150 hle hres htok; unfold ebml_checked_validate_block_payload_typed; dsimp only
      rw [dite_eq_right hcf, dite_eq_right htnr_nn,
          dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 16 ≤ 0) by omega),
          dite_eq_right (show ¬ (bstart + aFxAndInt (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 15 + 3 > bend) by omega),
          dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 16 > 150) by omega)]
      have hrb : (!(decide (aFxAndInt (ebml_checked_get_u8_typed buf (bstart + aFxAndInt (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 15 + 2))
                  (if _h : is_simple = true then 112 else 241) = 0))) = false := by
        cases is_simple <;> simp only [Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, Bool.not_eq_false',
                                        decide_eq_true_eq] at hres ⊢ <;> exact hres
      rw [dite_eq_right (by rw [hrb]; decide), dite_eq_left (by rw [htok]; rfl)]
    · intro htnp hle150 hle hres htok hl0; unfold ebml_checked_validate_block_payload_typed; dsimp only
      rw [dite_eq_right hcf, dite_eq_right htnr_nn,
          dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 16 ≤ 0) by omega),
          dite_eq_right (show ¬ (bstart + aFxAndInt (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 15 + 3 > bend) by omega),
          dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 16 > 150) by omega)]
      have hrb : (!(decide (aFxAndInt (ebml_checked_get_u8_typed buf (bstart + aFxAndInt (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 15 + 2))
                  (if _h : is_simple = true then 112 else 241) = 0))) = false := by
        cases is_simple <;> simp only [Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, Bool.not_eq_false',
                                        decide_eq_true_eq] at hres ⊢ <;> exact hres
      rw [dite_eq_right (by rw [hrb]; decide), dite_eq_right (by rw [htok]; decide), dite_eq_left hl0]
    · intro htnp hle150 hlt hres htok hlne hzero; unfold ebml_checked_validate_block_payload_typed; dsimp only
      rw [dite_eq_right hcf, dite_eq_right htnr_nn,
          dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 16 ≤ 0) by omega),
          dite_eq_right (show ¬ (bstart + aFxAndInt (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 15 + 3 > bend) by omega),
          dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 16 > 150) by omega)]
      have hrb : (!(decide (aFxAndInt (ebml_checked_get_u8_typed buf (bstart + aFxAndInt (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 15 + 2))
                  (if _h : is_simple = true then 112 else 241) = 0))) = false := by
        cases is_simple <;> simp only [Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, Bool.not_eq_false',
                                        decide_eq_true_eq] at hres ⊢ <;> exact hres
      rw [dite_eq_right (by rw [hrb]; decide), dite_eq_right (by rw [htok]; decide),
          dite_eq_right hlne,
          dite_eq_right (show ¬ (bstart + aFxAndInt (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 15 + 3 ≥ bend) by omega),
          dite_eq_left hzero]
    · intro htnp hle150 hlt hres htok hnz hl2; unfold ebml_checked_validate_block_payload_typed; dsimp only
      rw [dite_eq_right hcf, dite_eq_right htnr_nn,
          dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 16 ≤ 0) by omega),
          dite_eq_right (show ¬ (bstart + aFxAndInt (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 15 + 3 > bend) by omega),
          dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 16 > 150) by omega)]
      have hrb : (!(decide (aFxAndInt (ebml_checked_get_u8_typed buf (bstart + aFxAndInt (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 15 + 2))
                  (if _h : is_simple = true then 112 else 241) = 0))) = false := by
        cases is_simple <;> simp only [Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, Bool.not_eq_false',
                                        decide_eq_true_eq] at hres ⊢ <;> exact hres
      rw [dite_eq_right (by rw [hrb]; decide), dite_eq_right (by rw [htok]; decide),
          dite_eq_right (by rw [hl2]; omega),
          dite_eq_right (show ¬ (bstart + aFxAndInt (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 15 + 3 ≥ bend) by omega),
          dite_eq_right hnz, dite_eq_right (by rw [hl2]; omega), dite_eq_left hl2]
      split
      · rename_i hm; constructor
        · intro _; rfl
        · intro _; exact hm
      · rename_i hm; constructor
        · intro h0; exact absurd h0 hm
        · intro h; omega
  · by_cases hlen : bend - bstart < 4 ∨ bend - bstart > max_bb
    · right; left; unfold ebml_checked_validate_block_payload_typed
      have hc : ((decide (bend - bstart < 4)) || (decide (bend - bstart > max_bb))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hlen
      rw [dite_eq_left hc]
    · have hc : ((decide (bend - bstart < 4)) || (decide (bend - bstart > max_bb))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      have hcf : ¬ (((decide (bend - bstart < 4)) || (decide (bend - bstart > max_bb))) = true) := by
        rw [hc]; decide
      by_cases htnr : ebml_checked_read_vint_raw_packed_typed buf bstart bend < 0
      · right; left; unfold ebml_checked_validate_block_payload_typed
        rw [dite_eq_right hcf, dite_eq_left htnr]
      · by_cases htn0 : ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 16 ≤ 0
        · right; left; unfold ebml_checked_validate_block_payload_typed
          rw [dite_eq_right hcf, dite_eq_right htnr, dite_eq_left htn0]
        · by_cases hhe : bstart + aFxAndInt (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 15 + 3 > bend
          · right; left; unfold ebml_checked_validate_block_payload_typed
            rw [dite_eq_right hcf, dite_eq_right htnr, dite_eq_right htn0, dite_eq_left hhe]
          · by_cases hgt150 : ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed buf bstart bend) 16 > 150
            · right; right; unfold ebml_checked_validate_block_payload_typed
              rw [dite_eq_right hcf, dite_eq_right htnr, dite_eq_right htn0, dite_eq_right hhe, dite_eq_left hgt150]
            · unfold ebml_checked_validate_block_payload_typed
              rw [dite_eq_right hcf, dite_eq_right htnr, dite_eq_right htn0, dite_eq_right hhe, dite_eq_right hgt150]
              cases is_simple <;> simp only [Bool.false_eq_true, ↓reduceDIte]
              all_goals
                split
                · exact Or.inr (Or.inl rfl)
                · split
                  · exact Or.inr (Or.inl rfl)
                  · split
                    · exact Or.inl rfl
                    · split
                      · exact Or.inr (Or.inl rfl)
                      · split
                        · exact Or.inr (Or.inl rfl)
                        · split
                          · rcases (ebml_xiph_lacing_universal _ _ _ _ _ _ _).2.2.2.2 with h | h
                            · exact Or.inl h
                            · exact Or.inr (Or.inl h)
                          · split
                            · split
                              · exact Or.inl rfl
                              · exact Or.inr (Or.inl rfl)
                            · rcases (ebml_ebml_lacing_universal _ _ _ _ _ _ _ _ _).2.2.2.2.2 with h | h
                              · exact Or.inl h
                              · exact Or.inr (Or.inl h)

/-! ## Section 5: Non-Mutual Container Scanners & Top-Level Validator (Theorems 14-20) -/

/-- 14. Universal `Info` child predicate (`info-child-bad?`) and scanner (`scan-info-loop`):
    full 64-bit nonzero `TimestampScale` (1..8B up to `2^64-1`, with 0B default 1000000),
    `Duration` float width in `{0, 4, 8}`, `CRC32 == 4`, terminal identity, fuel `-11`,
    depth/element limit `-9`, unknown-size child `-5`, child overrun `-11`, and duplicate `TimestampScale` `-7`. -/
theorem ebml_info_scanner_universal
    (buf mt : List Int) (dp sz cur iend msl max_e max_d rem : Int)
    (seen_ts : Bool) (hrem : rem ≥ 0) (hm : 10 ≤ aI64VecLenTyped mt) :
    (ebml_checked_info_child_bad_p_typed buf 2807729 dp sz = true ↔
      sz ≠ 0 ∧ ebml_checked_bytes_any_nonzero_p_typed buf dp sz = false) ∧
    (ebml_checked_info_child_bad_p_typed buf 17545 dp sz = true ↔ sz ≠ 0 ∧ sz ≠ 4 ∧ sz ≠ 8) ∧
    (ebml_checked_info_child_bad_p_typed buf 191 dp sz = true ↔ sz ≠ 4) ∧
    (cur ≥ iend →
      ebml_checked_scan_info_loop_typed buf cur iend msl max_e max_d seen_ts mt rem hrem = mt) ∧
    (cur < iend → rem ≤ 0 →
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_scan_info_loop_typed buf cur iend msl max_e max_d seen_ts mt rem hrem) = -11) ∧
    (cur < iend → 0 < rem → (max_d < 3 ∨ ebml_checked_get_i64_typed mt 9 ≥ max_e) →
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_scan_info_loop_typed buf cur iend msl max_e max_d seen_ts mt rem hrem) = -9) ∧
    (cur < iend → 0 < rem → 3 ≤ max_d → ebml_checked_get_i64_typed mt 9 < max_e →
      let idr := ebml_checked_ebml_read_vint_id_at_typed buf cur iend
      let id := ebml_checked_div_pos_typed idr 8
      let sp := cur + aFxAndInt idr 7
      let szr := ebml_checked_read_size_packed_typed buf sp iend msl
      let dp1 := sp + aFxAndInt szr 15
      let sz1 := ebml_checked_div_pos_typed szr 16
      0 ≤ idr →
      (szr < -100 →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_info_loop_typed buf cur iend msl max_e max_d seen_ts mt rem hrem) = -5) ∧
      (0 ≤ szr → sz1 > iend - dp1 →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_info_loop_typed buf cur iend msl max_e max_d seen_ts mt rem hrem) = -11) ∧
      (0 ≤ szr → sz1 ≤ iend - dp1 → id = 2807729 → seen_ts = true →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_info_loop_typed buf cur iend msl max_e max_d seen_ts mt rem hrem) = -7)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold ebml_checked_info_child_bad_p_typed
    simp only [Int.reduceEq, ↓reduceDIte]
    by_cases h0 : sz = 0
    · simp only [h0, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      exact ⟨fun h => by contradiction, fun h => False.elim (h.1 rfl)⟩
    · simp only [h0, decide_false, Bool.not_false, ↓reduceDIte, Bool.not_eq_true']
      exact ⟨fun h => ⟨h0, h⟩, fun h => h.2⟩
  · unfold ebml_checked_info_child_bad_p_typed
    simp only [Int.reduceEq, ↓reduceDIte]
    by_cases h0 : sz = 0
    · simp only [h0, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      constructor
      · intro h; contradiction
      · intro h; exact False.elim (h.1 rfl)
    · by_cases h4 : sz = 4
      · simp only [h4, Int.reduceEq, decide_false, Bool.not_false, decide_true, Bool.not_true,
                   Bool.false_eq_true, ↓reduceDIte]
        constructor
        · intro h; contradiction
        · intro h; exact False.elim (h.2.1 rfl)
      · simp only [show ¬ (sz = 0) from h0, show ¬ (sz = 4) from h4, decide_false, Bool.not_false,
                   Bool.true_and, Bool.not_eq_true', decide_eq_false_iff_not, ↓reduceDIte]
        constructor
        · intro h8; exact ⟨h0, h4, h8⟩
        · intro h; exact h.2.2
  · unfold ebml_checked_info_child_bad_p_typed
    simp only [Int.reduceEq, Bool.not_eq_true', decide_eq_false_iff_not, ↓reduceDIte]
  · intro hge; rw [ebml_checked_scan_info_loop_typed]; simp only [hge, ↓reduceDIte]
  · intro hlt hr; rw [ebml_checked_scan_info_loop_typed]
    simp only [show ¬ (cur ≥ iend) by omega, hr, ↓reduceDIte]
    exact meta_fail_rc mt (-11) hm
  · intro hlt hr hcap; rw [ebml_checked_scan_info_loop_typed]
    have hc : (if _h : max_d < 3 then true else decide (ebml_checked_get_i64_typed mt 9 ≥ max_e)) = true := by
      rcases hcap with h1 | h2
      · simp only [h1, ↓reduceDIte]
      · split
        · rfl
        · simp only [decide_eq_true_eq]; exact h2
    simp only [show ¬ (cur ≥ iend) by omega, show ¬ (rem ≤ 0) by omega, hc, ↓reduceDIte]
    exact meta_fail_rc mt (-9) hm
  · dsimp only; intro hlt hr hd hec hidr
    have hc : (if _h : max_d < 3 then true else decide (ebml_checked_get_i64_typed mt 9 ≥ max_e)) = false := by
      simp only [show ¬ (max_d < 3) by omega, decide_eq_false_iff_not, ↓reduceDIte]; omega
    have h1 : ¬ (ebml_checked_ebml_read_vint_id_at_typed buf cur iend < 0) := by omega
    refine ⟨?_, ?_, ?_⟩
    · intro hunk; rw [ebml_checked_scan_info_loop_typed]
      simp only [show ¬ (cur ≥ iend) by omega, show ¬ (rem ≤ 0) by omega, hc, Bool.false_eq_true,
                 h1, hunk, ↓reduceDIte]
      exact meta_fail_rc mt (-5) hm
    · intro hsz0 hovr; rw [ebml_checked_scan_info_loop_typed]
      simp only [show ¬ (cur ≥ iend) by omega, show ¬ (rem ≤ 0) by omega, hc, Bool.false_eq_true,
                 h1, show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur iend) 7) iend msl < -100) by omega,
                 show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur iend) 7) iend msl < 0) by omega,
                 hovr, ↓reduceDIte]
      rw [meta_fail_rc mt (-11) hm]
    · intro hsz0 hfit hid hseen; rw [ebml_checked_scan_info_loop_typed]
      simp only [show ¬ (cur ≥ iend) by omega, show ¬ (rem ≤ 0) by omega, hc, Bool.false_eq_true,
                 h1, show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur iend) 7) iend msl < -100) by omega,
                 show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur iend) 7) iend msl < 0) by omega,
                 show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur iend) 7) iend msl) 16 >
                         iend - (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur iend) 7 +
                         aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur iend) 7) iend msl) 15)) by omega,
                 hid, hseen, decide_true, Bool.true_and, Bool.true_or, ↓reduceDIte]
      rw [meta_fail_rc mt (-7) hm]

/-- 15. Universal `TrackEntry` child predicates (`te-child-bit`, `te-child-bad?`) and scanner
    (`scan-track-entry-loop`): unique `TrackNumber > 0`, unique `TrackType ∈ 1..254`, unique
    non-empty NUL-trimmed `CodecID`, required unique nonzero 1..8-byte `TrackUID` (full 64-bit
    `1..2^64-1`), unique `FlagLacing ∈ 0..1`, unique nonzero 64-bit `DefaultDuration`,
    `TrackTimestampScale ∈ {0,4,8}`, `CRC32 == 4`, unknown-size child `-5`, child overrun `-11`,
    and terminal write of `lacing_off` & `tn`. -/
theorem ebml_track_entry_scanner_universal
    (buf mt : List Int) (seen v sz cur tend msl max_e max_d tn loff rem : Int)
    (hrem : rem ≥ 0) (hm : 10 ≤ aI64VecLenTyped mt) :
    (ebml_checked_te_child_bit_typed 215 = 1 ∧ ebml_checked_te_child_bit_typed 131 = 2 ∧
     ebml_checked_te_child_bit_typed 134 = 4 ∧ ebml_checked_te_child_bit_typed 29637 = 8 ∧
     ebml_checked_te_child_bit_typed 156 = 16 ∧ ebml_checked_te_child_bit_typed 2352003 = 32 ∧
     ebml_checked_te_child_bit_typed 191 = 0) ∧
    (ebml_checked_te_child_bad_p_typed 215 seen v sz = true ↔
      ebml_checked_flag_set_p_typed seen 1 = true ∨ sz = 0 ∨ v ≤ 0) ∧
    (ebml_checked_te_child_bad_p_typed 131 seen v sz = true ↔
      ebml_checked_flag_set_p_typed seen 2 = true ∨ sz = 0 ∨ v < 1 ∨ v > 254) ∧
    (ebml_checked_te_child_bad_p_typed 134 seen v sz = true ↔
      ebml_checked_flag_set_p_typed seen 4 = true ∨ v ≤ 0) ∧
    (ebml_checked_te_child_bad_p_typed 29637 seen v sz = true ↔
      ebml_checked_flag_set_p_typed seen 8 = true ∨ v = 0) ∧
    (ebml_checked_te_child_bad_p_typed 156 seen v sz = true ↔
      ebml_checked_flag_set_p_typed seen 16 = true ∨ v < 0 ∨ v > 1) ∧
    (ebml_checked_te_child_bad_p_typed 2352003 seen v sz = true ↔
      ebml_checked_flag_set_p_typed seen 32 = true ∨ v = 0) ∧
    (ebml_checked_te_child_bad_p_typed 2306383 seen v sz = true ↔ sz ≠ 0 ∧ sz ≠ 4 ∧ sz ≠ 8) ∧
    (ebml_checked_te_child_bad_p_typed 191 seen v sz = true ↔ sz ≠ 4) ∧
    (cur ≥ tend →
      ((tn ≤ 0 ∨ ebml_checked_flag_set_p_typed seen 2 = false ∨
        ebml_checked_flag_set_p_typed seen 4 = false ∨
        ebml_checked_flag_set_p_typed seen 8 = false) →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_track_entry_loop_typed buf cur tend msl max_e max_d seen tn loff mt rem hrem) = -7) ∧
      (0 < tn → ebml_checked_flag_set_p_typed seen 2 = true →
        ebml_checked_flag_set_p_typed seen 4 = true →
        ebml_checked_flag_set_p_typed seen 8 = true →
        let out := ebml_checked_scan_track_entry_loop_typed buf cur tend msl max_e max_d seen tn loff mt rem hrem
        aI64VecRefTyped out 4 = loff ∧ aI64VecRefTyped out 5 = tn)) ∧
    (cur < tend → 0 < rem → (max_d < 4 ∨ ebml_checked_get_i64_typed mt 9 ≥ max_e) →
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_scan_track_entry_loop_typed buf cur tend msl max_e max_d seen tn loff mt rem hrem) = -9) ∧
    (cur < tend → 0 < rem → 4 ≤ max_d → ebml_checked_get_i64_typed mt 9 < max_e →
      let idr := ebml_checked_ebml_read_vint_id_at_typed buf cur tend
      let sp := cur + aFxAndInt idr 7
      let szr := ebml_checked_read_size_packed_typed buf sp tend msl
      0 ≤ idr →
      (szr < -100 →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_track_entry_loop_typed buf cur tend msl max_e max_d seen tn loff mt rem hrem) = -5) ∧
      (0 ≤ szr → ebml_checked_div_pos_typed szr 16 > tend - (sp + aFxAndInt szr 15) →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_track_entry_loop_typed buf cur tend msl max_e max_d seen tn loff mt rem hrem) = -11)) := by
  refine ⟨by decide, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold ebml_checked_te_child_bad_p_typed
    simp only [Int.reduceEq, Bool.or_eq_true, decide_eq_true_eq, ↓reduceDIte]
    constructor
    · rintro ((h1 | h2) | h3)
      · exact Or.inl h1
      · exact Or.inr (Or.inl h2)
      · exact Or.inr (Or.inr h3)
    · rintro (h1 | h2 | h3)
      · exact Or.inl (Or.inl h1)
      · exact Or.inl (Or.inr h2)
      · exact Or.inr h3
  · unfold ebml_checked_te_child_bad_p_typed
    simp only [Int.reduceEq, Bool.or_eq_true, decide_eq_true_eq, ↓reduceDIte]
    constructor
    · rintro (((h1 | h2) | h3) | h4)
      · exact Or.inl h1
      · exact Or.inr (Or.inl h2)
      · exact Or.inr (Or.inr (Or.inl h3))
      · exact Or.inr (Or.inr (Or.inr h4))
    · rintro (h1 | h2 | h3 | h4)
      · exact Or.inl (Or.inl (Or.inl h1))
      · exact Or.inl (Or.inl (Or.inr h2))
      · exact Or.inl (Or.inr h3)
      · exact Or.inr h4
  · unfold ebml_checked_te_child_bad_p_typed
    simp only [Int.reduceEq, Bool.or_eq_true, decide_eq_true_eq, ↓reduceDIte]
  · unfold ebml_checked_te_child_bad_p_typed
    simp only [Int.reduceEq, Bool.or_eq_true, decide_eq_true_eq, ↓reduceDIte]
  · unfold ebml_checked_te_child_bad_p_typed
    simp only [Int.reduceEq, Bool.or_eq_true, decide_eq_true_eq, ↓reduceDIte]
    constructor
    · rintro ((h1 | h2) | h3)
      · exact Or.inl h1
      · exact Or.inr (Or.inl h2)
      · exact Or.inr (Or.inr h3)
    · rintro (h1 | h2 | h3)
      · exact Or.inl (Or.inl h1)
      · exact Or.inl (Or.inr h2)
      · exact Or.inr h3
  · unfold ebml_checked_te_child_bad_p_typed
    simp only [Int.reduceEq, Bool.or_eq_true, decide_eq_true_eq, ↓reduceDIte]
  · unfold ebml_checked_te_child_bad_p_typed
    simp only [Int.reduceEq, ↓reduceDIte]
    by_cases h0 : sz = 0
    · simp only [h0, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      constructor
      · intro h; contradiction
      · intro h; exact False.elim (h.1 rfl)
    · by_cases h4 : sz = 4
      · simp only [h4, Int.reduceEq, decide_false, Bool.not_false, decide_true, Bool.not_true,
                   Bool.false_eq_true, ↓reduceDIte]
        constructor
        · intro h; contradiction
        · intro h; exact False.elim (h.2.1 rfl)
      · simp only [show ¬ (sz = 0) from h0, show ¬ (sz = 4) from h4, decide_false, Bool.not_false,
                   Bool.true_and, Bool.not_eq_true', decide_eq_false_iff_not, ↓reduceDIte]
        constructor
        · intro h8; exact ⟨h0, h4, h8⟩
        · intro h; exact h.2.2
  · unfold ebml_checked_te_child_bad_p_typed
    simp only [Int.reduceEq, Bool.not_eq_true', decide_eq_false_iff_not, ↓reduceDIte]
  · intro hge; constructor
    · intro hbad; rw [ebml_checked_scan_track_entry_loop_typed]
      rw [dite_eq_left hge]
      have hc : (if _h : tn ≤ 0 then true
                 else if _h : (!(ebml_checked_flag_set_p_typed seen 2)) = true then true
                 else if _h : (!(ebml_checked_flag_set_p_typed seen 4)) = true then true
                 else !(ebml_checked_flag_set_p_typed seen 8)) = true := by
        rcases hbad with h1 | h2 | h3 | h4
        · rw [dite_eq_left h1]
        · split
          · rfl
          · rw [h2]; rfl
        · split
          · rfl
          · split
            · rfl
            · rw [h3]; rfl
        · split
          · rfl
          · split
            · rfl
            · split
              · rfl
              · rw [h4]; rfl
      rw [dite_eq_left hc]; exact meta_fail_rc mt (-7) hm
    · intro htn hs2 hs4 hs8; rw [ebml_checked_scan_track_entry_loop_typed]
      rw [dite_eq_left hge]
      have hc : (if _h : tn ≤ 0 then true
                 else if _h : (!(ebml_checked_flag_set_p_typed seen 2)) = true then true
                 else if _h : (!(ebml_checked_flag_set_p_typed seen 4)) = true then true
                 else !(ebml_checked_flag_set_p_typed seen 8)) = false := by
        rw [dite_eq_right (show ¬ (tn ≤ 0) by omega), hs2, hs4, hs8]; rfl
      rw [dite_eq_right (by rw [hc]; decide)]
      exact ⟨by rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)]
                exact put_i64_ref_same mt 4 loff (by omega) (by omega),
             put_i64_ref_same _ 5 tn (by omega) (by rw [put_i64_len]; omega)⟩
  · intro hlt hr hcap; rw [ebml_checked_scan_track_entry_loop_typed]
    have hc : (if _h : max_d < 4 then true else decide (ebml_checked_get_i64_typed mt 9 ≥ max_e)) = true := by
      rcases hcap with h1 | h2
      · simp only [h1, ↓reduceDIte]
      · split
        · rfl
        · simp only [decide_eq_true_eq]; exact h2
    rw [dite_eq_right (show ¬ (cur ≥ tend) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega), dite_eq_left hc]
    exact meta_fail_rc mt (-9) hm
  · dsimp only; intro hlt hr hd hec hidr
    have hc : (if _h : max_d < 4 then true else decide (ebml_checked_get_i64_typed mt 9 ≥ max_e)) = false := by
      simp only [show ¬ (max_d < 4) by omega, decide_eq_false_iff_not, ↓reduceDIte]; omega
    have h1 : ¬ (ebml_checked_ebml_read_vint_id_at_typed buf cur tend < 0) := by omega
    constructor
    · intro hunk; rw [ebml_checked_scan_track_entry_loop_typed]
      rw [dite_eq_right (show ¬ (cur ≥ tend) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right (by rw [hc]; decide), dite_eq_right h1, dite_eq_left hunk]
      exact meta_fail_rc mt (-5) hm
    · intro hsz0 hovr; rw [ebml_checked_scan_track_entry_loop_typed]
      rw [dite_eq_right (show ¬ (cur ≥ tend) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right (by rw [hc]; decide), dite_eq_right h1,
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7) tend msl < -100) by omega),
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7) tend msl < 0) by omega),
          dite_eq_left hovr]
      exact meta_fail_rc mt (-11) hm

private theorem put_tracks_masks_refs (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (d0 d1 d2 l0 l1 l2 : Int) :
    let out := ebml_checked_put_tracks_masks_typed mt d0 d1 d2 l0 l1 l2
    aI64VecLenTyped out = aI64VecLenTyped mt ∧
    aI64VecRefTyped out 1 = d0 ∧ aI64VecRefTyped out 2 = d1 ∧ aI64VecRefTyped out 3 = d2 ∧
    aI64VecRefTyped out 4 = l0 ∧ aI64VecRefTyped out 5 = l1 ∧ aI64VecRefTyped out 7 = l2 := by
  dsimp only; unfold ebml_checked_put_tracks_masks_typed
  have h1 := put_i64_len mt 1 d0
  have h2 := put_i64_len (ebml_checked_put_i64_typed mt 1 d0) 2 d1
  have h3 := put_i64_len (ebml_checked_put_i64_typed (ebml_checked_put_i64_typed mt 1 d0) 2 d1) 3 d2
  have h4 := put_i64_len (ebml_checked_put_i64_typed (ebml_checked_put_i64_typed (ebml_checked_put_i64_typed mt 1 d0) 2 d1) 3 d2) 4 l0
  have h5 := put_i64_len (ebml_checked_put_i64_typed (ebml_checked_put_i64_typed (ebml_checked_put_i64_typed (ebml_checked_put_i64_typed mt 1 d0) 2 d1) 3 d2) 4 l0) 5 l1
  have h6 := put_i64_len (ebml_checked_put_i64_typed (ebml_checked_put_i64_typed (ebml_checked_put_i64_typed (ebml_checked_put_i64_typed (ebml_checked_put_i64_typed mt 1 d0) 2 d1) 3 d2) 4 l0) 5 l1) 7 l2
  refine ⟨by omega, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega),
        put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega),
        put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_same _ _ _ (by omega) (by omega)]
  · rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega),
        put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega),
        put_i64_ref_same _ _ _ (by omega) (by omega)]
  · rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega),
        put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_same _ _ _ (by omega) (by omega)]
  · rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega),
        put_i64_ref_same _ _ _ (by omega) (by omega)]
  · rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_same _ _ _ (by omega) (by omega)]
  · exact put_i64_ref_same _ _ _ (by omega) (by omega)

private theorem put_tracks_masks_ref1 (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (d0 d1 d2 l0 l1 l2 : Int) :
    aI64VecRefTyped (ebml_checked_put_tracks_masks_typed mt d0 d1 d2 l0 l1 l2) 1 = d0 :=
  (put_tracks_masks_refs mt hm d0 d1 d2 l0 l1 l2).2.1

private theorem put_tracks_masks_ref2 (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (d0 d1 d2 l0 l1 l2 : Int) :
    aI64VecRefTyped (ebml_checked_put_tracks_masks_typed mt d0 d1 d2 l0 l1 l2) 2 = d1 :=
  (put_tracks_masks_refs mt hm d0 d1 d2 l0 l1 l2).2.2.1

private theorem put_tracks_masks_ref3 (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (d0 d1 d2 l0 l1 l2 : Int) :
    aI64VecRefTyped (ebml_checked_put_tracks_masks_typed mt d0 d1 d2 l0 l1 l2) 3 = d2 :=
  (put_tracks_masks_refs mt hm d0 d1 d2 l0 l1 l2).2.2.2.1

private theorem put_tracks_masks_ref4 (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (d0 d1 d2 l0 l1 l2 : Int) :
    aI64VecRefTyped (ebml_checked_put_tracks_masks_typed mt d0 d1 d2 l0 l1 l2) 4 = l0 :=
  (put_tracks_masks_refs mt hm d0 d1 d2 l0 l1 l2).2.2.2.2.1

private theorem put_tracks_masks_ref5 (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (d0 d1 d2 l0 l1 l2 : Int) :
    aI64VecRefTyped (ebml_checked_put_tracks_masks_typed mt d0 d1 d2 l0 l1 l2) 5 = l1 :=
  (put_tracks_masks_refs mt hm d0 d1 d2 l0 l1 l2).2.2.2.2.2.1

private theorem put_tracks_masks_ref7 (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (d0 d1 d2 l0 l1 l2 : Int) :
    aI64VecRefTyped (ebml_checked_put_tracks_masks_typed mt d0 d1 d2 l0 l1 l2) 7 = l2 :=
  (put_tracks_masks_refs mt hm d0 d1 d2 l0 l1 l2).2.2.2.2.2.2

/-- 16. Universal `Tracks` child dispatch (`step-tracks-child`) and scanner (`scan-tracks-loop`):
    `max-tracks` cap (`-9`), negative size (`-4`), bad `CRC32` (`-7`), fail-closed `TrackNumber > 150`
    (`-9`), exact duplicate `TrackNumber` (`-7`) & bitwise-OR `decl-mask`/`lacing-off-mask` accumulation
    across all three 50-bit bands (`1..50`, `51..100`, `101..150`), terminal 6-mask write into slots
    `1..5, 7`, depth/element cap (`-9`), unknown-size child (`-5`), and child overrun (`-11`). -/
theorem ebml_tracks_scanner_universal
    (buf mt : List Int) (id dp nxt cur tend msl max_e max_t max_d d0 d1 d2 l0 l1 l2 sz rem : Int)
    (hrem : rem ≥ 0) (hm : 10 ≤ aI64VecLenTyped mt) :
    (id = 174 → sz < 0 →
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_step_tracks_child_typed buf id dp nxt msl max_e max_t max_d d0 d1 d2 l0 l1 l2 mt sz) = -4) ∧
    (id = 174 → 0 ≤ sz → ebml_checked_get_i64_typed mt 6 ≥ max_t →
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_step_tracks_child_typed buf id dp nxt msl max_e max_t max_d d0 d1 d2 l0 l1 l2 mt sz) = -9) ∧
    (id = 174 → 0 ≤ sz → ebml_checked_get_i64_typed mt 6 < max_t →
      ∀ (hsz : 0 ≤ sz),
      let m2 := ebml_checked_scan_track_entry_loop_typed buf dp nxt msl max_e max_d 0 0 0 mt sz (by omega)
      let tn := ebml_checked_get_i64_typed m2 5
      let loff := ebml_checked_get_i64_typed m2 4
      10 ≤ aI64VecLenTyped m2 → 0 ≤ ebml_checked_get_i64_typed m2 0 →
      (tn > 150 →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_step_tracks_child_typed buf id dp nxt msl max_e max_t max_d d0 d1 d2 l0 l1 l2 mt sz) = -9) ∧
      (1 ≤ tn → tn ≤ 50 →
        let bit := aFxShlInt 1 (aFxSubInt tn 1)
        (aFxAndInt d0 bit ≠ 0 →
          ebml_checked_ebml_meta_rc_typed
            (ebml_checked_step_tracks_child_typed buf id dp nxt msl max_e max_t max_d d0 d1 d2 l0 l1 l2 mt sz) = -7) ∧
        (aFxAndInt d0 bit = 0 →
          let out := ebml_checked_step_tracks_child_typed buf id dp nxt msl max_e max_t max_d d0 d1 d2 l0 l1 l2 mt sz
          aI64VecRefTyped out 1 = aFxOrInt d0 bit ∧
          aI64VecRefTyped out 4 = (if loff = 1 then aFxOrInt l0 bit else l0))) ∧
      (51 ≤ tn → tn ≤ 100 →
        let bit := aFxShlInt 1 (aFxSubInt tn 51)
        (aFxAndInt d1 bit ≠ 0 →
          ebml_checked_ebml_meta_rc_typed
            (ebml_checked_step_tracks_child_typed buf id dp nxt msl max_e max_t max_d d0 d1 d2 l0 l1 l2 mt sz) = -7) ∧
        (aFxAndInt d1 bit = 0 →
          let out := ebml_checked_step_tracks_child_typed buf id dp nxt msl max_e max_t max_d d0 d1 d2 l0 l1 l2 mt sz
          aI64VecRefTyped out 2 = aFxOrInt d1 bit ∧
          aI64VecRefTyped out 5 = (if loff = 1 then aFxOrInt l1 bit else l1))) ∧
      (101 ≤ tn → tn ≤ 150 →
        let bit := aFxShlInt 1 (aFxSubInt tn 101)
        (aFxAndInt d2 bit ≠ 0 →
          ebml_checked_ebml_meta_rc_typed
            (ebml_checked_step_tracks_child_typed buf id dp nxt msl max_e max_t max_d d0 d1 d2 l0 l1 l2 mt sz) = -7) ∧
        (aFxAndInt d2 bit = 0 →
          let out := ebml_checked_step_tracks_child_typed buf id dp nxt msl max_e max_t max_d d0 d1 d2 l0 l1 l2 mt sz
          aI64VecRefTyped out 3 = aFxOrInt d2 bit ∧
          aI64VecRefTyped out 7 = (if loff = 1 then aFxOrInt l2 bit else l2)))) ∧
    (id = 191 → sz ≠ 4 →
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_step_tracks_child_typed buf id dp nxt msl max_e max_t max_d d0 d1 d2 l0 l1 l2 mt sz) = -7) ∧
    (id ≠ 174 → id ≠ 191 →
      let out := ebml_checked_step_tracks_child_typed buf id dp nxt msl max_e max_t max_d d0 d1 d2 l0 l1 l2 mt sz
      aI64VecRefTyped out 1 = d0 ∧ aI64VecRefTyped out 2 = d1 ∧ aI64VecRefTyped out 3 = d2 ∧
      aI64VecRefTyped out 4 = l0 ∧ aI64VecRefTyped out 5 = l1 ∧ aI64VecRefTyped out 7 = l2) ∧
    (cur ≥ tend →
      let out := ebml_checked_scan_tracks_loop_typed buf cur tend msl max_e max_t max_d d0 d1 d2 l0 l1 l2 mt rem hrem
      aI64VecRefTyped out 1 = d0 ∧ aI64VecRefTyped out 2 = d1 ∧ aI64VecRefTyped out 3 = d2 ∧
      aI64VecRefTyped out 4 = l0 ∧ aI64VecRefTyped out 5 = l1 ∧ aI64VecRefTyped out 7 = l2) ∧
    (cur < tend → 0 < rem → (max_d < 3 ∨ ebml_checked_get_i64_typed mt 9 ≥ max_e) →
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_scan_tracks_loop_typed buf cur tend msl max_e max_t max_d d0 d1 d2 l0 l1 l2 mt rem hrem) = -9) ∧
    (cur < tend → 0 < rem → 3 ≤ max_d → ebml_checked_get_i64_typed mt 9 < max_e →
      let idr := ebml_checked_ebml_read_vint_id_at_typed buf cur tend
      let sp := cur + aFxAndInt idr 7
      let szr := ebml_checked_read_size_packed_typed buf sp tend msl
      0 ≤ idr →
      (szr < -100 →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_tracks_loop_typed buf cur tend msl max_e max_t max_d d0 d1 d2 l0 l1 l2 mt rem hrem) = -5) ∧
      (0 ≤ szr → ebml_checked_div_pos_typed szr 16 > tend - (sp + aFxAndInt szr 15) →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_tracks_loop_typed buf cur tend msl max_e max_t max_d d0 d1 d2 l0 l1 l2 mt rem hrem) = -11)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hid hsz; subst hid; unfold ebml_checked_step_tracks_child_typed
    rw [dite_eq_left rfl]
    have hc : ((decide (ebml_checked_get_i64_typed mt 6 ≥ max_t)) || (decide (sz < 0))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inr hsz
    rw [dite_eq_left hc, dite_eq_left hsz]; exact meta_fail_rc mt (-4) hm
  · intro hid hsz hcap; subst hid; unfold ebml_checked_step_tracks_child_typed
    rw [dite_eq_left rfl]
    have hc : ((decide (ebml_checked_get_i64_typed mt 6 ≥ max_t)) || (decide (sz < 0))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inl hcap
    rw [dite_eq_left hc, dite_eq_right (show ¬ (sz < 0) by omega)]; exact meta_fail_rc mt (-9) hm
  · dsimp only; intro hid hsz hlt hsz' hm2len hm2ok; subst hid
    have hcf : ¬ (((decide (ebml_checked_get_i64_typed mt 6 ≥ max_t)) || (decide (sz < 0))) = true) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    have hm2nn : ¬ (ebml_checked_get_i64_typed
        (ebml_checked_scan_track_entry_loop_typed buf dp nxt msl max_e max_d 0 0 0 mt sz hsz') 0 < 0) := by omega
    let m2 := ebml_checked_scan_track_entry_loop_typed buf dp nxt msl max_e max_d 0 0 0 mt sz hsz'
    have hm2i6 : 10 ≤ aI64VecLenTyped (ebml_checked_inc_i64_typed m2 6) := by
      rw [inc_i64_len]; exact hm2len
    refine ⟨?_, ?_, ?_, ?_⟩
    · intro hgt; unfold ebml_checked_step_tracks_child_typed
      rw [dite_eq_left rfl, dite_eq_right hcf, dite_eq_right hm2nn, dite_eq_left hgt]
      exact meta_fail_rc _ (-9) hm2len
    · intro h1 h50; constructor
      · intro hdup; unfold ebml_checked_step_tracks_child_typed
        rw [dite_eq_left rfl, dite_eq_right hcf, dite_eq_right hm2nn,
            dite_eq_right (show ¬ (ebml_checked_get_i64_typed m2 5 > 150) by dsimp only [m2]; omega),
            dite_eq_left h50,
            dite_eq_left (show (!(decide (aFxAndInt d0 (aFxShlInt 1 (aFxSubInt (ebml_checked_get_i64_typed m2 5) 1)) = 0))) = true by
              simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hdup)]
        exact meta_fail_rc _ (-7) hm2len
      · intro hfree; unfold ebml_checked_step_tracks_child_typed
        rw [dite_eq_left rfl, dite_eq_right hcf, dite_eq_right hm2nn,
            dite_eq_right (show ¬ (ebml_checked_get_i64_typed m2 5 > 150) by dsimp only [m2]; omega),
            dite_eq_left h50,
            dite_eq_right (show ¬ ((!(decide (aFxAndInt d0 (aFxShlInt 1 (aFxSubInt (ebml_checked_get_i64_typed m2 5) 1)) = 0))) = true) by
              simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact fun h => h hfree)]
        constructor
        · rw [put_tracks_masks_ref1 _ hm2i6]
        · rw [put_tracks_masks_ref4 _ hm2i6]
          by_cases hlf : ebml_checked_get_i64_typed m2 4 = 1 <;> (dsimp only [m2] at hlf ⊢; simp only [hlf, ↓reduceDIte, ↓reduceIte])
    · intro h51 h100; constructor
      · intro hdup; unfold ebml_checked_step_tracks_child_typed
        rw [dite_eq_left rfl, dite_eq_right hcf, dite_eq_right hm2nn,
            dite_eq_right (show ¬ (ebml_checked_get_i64_typed m2 5 > 150) by dsimp only [m2]; omega),
            dite_eq_right (show ¬ (ebml_checked_get_i64_typed m2 5 ≤ 50) by dsimp only [m2]; omega),
            dite_eq_left h100,
            dite_eq_left (show (!(decide (aFxAndInt d1 (aFxShlInt 1 (aFxSubInt (ebml_checked_get_i64_typed m2 5) 51)) = 0))) = true by
              simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hdup)]
        exact meta_fail_rc _ (-7) hm2len
      · intro hfree; unfold ebml_checked_step_tracks_child_typed
        rw [dite_eq_left rfl, dite_eq_right hcf, dite_eq_right hm2nn,
            dite_eq_right (show ¬ (ebml_checked_get_i64_typed m2 5 > 150) by dsimp only [m2]; omega),
            dite_eq_right (show ¬ (ebml_checked_get_i64_typed m2 5 ≤ 50) by dsimp only [m2]; omega),
            dite_eq_left h100,
            dite_eq_right (show ¬ ((!(decide (aFxAndInt d1 (aFxShlInt 1 (aFxSubInt (ebml_checked_get_i64_typed m2 5) 51)) = 0))) = true) by
              simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact fun h => h hfree)]
        constructor
        · rw [put_tracks_masks_ref2 _ hm2i6]
        · rw [put_tracks_masks_ref5 _ hm2i6]
          by_cases hlf : ebml_checked_get_i64_typed m2 4 = 1 <;> (dsimp only [m2] at hlf ⊢; simp only [hlf, ↓reduceDIte, ↓reduceIte])
    · intro h101 h150; constructor
      · intro hdup; unfold ebml_checked_step_tracks_child_typed
        rw [dite_eq_left rfl, dite_eq_right hcf, dite_eq_right hm2nn,
            dite_eq_right (show ¬ (ebml_checked_get_i64_typed m2 5 > 150) by dsimp only [m2]; omega),
            dite_eq_right (show ¬ (ebml_checked_get_i64_typed m2 5 ≤ 50) by dsimp only [m2]; omega),
            dite_eq_right (show ¬ (ebml_checked_get_i64_typed m2 5 ≤ 100) by dsimp only [m2]; omega),
            dite_eq_left (show (!(decide (aFxAndInt d2 (aFxShlInt 1 (aFxSubInt (ebml_checked_get_i64_typed m2 5) 101)) = 0))) = true by
              simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hdup)]
        exact meta_fail_rc _ (-7) hm2len
      · intro hfree; unfold ebml_checked_step_tracks_child_typed
        rw [dite_eq_left rfl, dite_eq_right hcf, dite_eq_right hm2nn,
            dite_eq_right (show ¬ (ebml_checked_get_i64_typed m2 5 > 150) by dsimp only [m2]; omega),
            dite_eq_right (show ¬ (ebml_checked_get_i64_typed m2 5 ≤ 50) by dsimp only [m2]; omega),
            dite_eq_right (show ¬ (ebml_checked_get_i64_typed m2 5 ≤ 100) by dsimp only [m2]; omega),
            dite_eq_right (show ¬ ((!(decide (aFxAndInt d2 (aFxShlInt 1 (aFxSubInt (ebml_checked_get_i64_typed m2 5) 101)) = 0))) = true) by
              simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact fun h => h hfree)]
        constructor
        · rw [put_tracks_masks_ref3 _ hm2i6]
        · rw [put_tracks_masks_ref7 _ hm2i6]
          by_cases hlf : ebml_checked_get_i64_typed m2 4 = 1 <;> (dsimp only [m2] at hlf ⊢; simp only [hlf, ↓reduceDIte, ↓reduceIte])
  · intro hid hne; subst hid; unfold ebml_checked_step_tracks_child_typed
    rw [dite_eq_right (show ¬ ((191 : Int) = 174) by omega)]
    rw [dite_eq_left (show ((decide ((191 : Int) = 191)) && (!(decide (sz = 4)))) = true by
      simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]; exact ⟨trivial, hne⟩)]
    exact meta_fail_rc mt (-7) hm
  · intro h1 h2; unfold ebml_checked_step_tracks_child_typed
    rw [dite_eq_right h1,
        dite_eq_right (show ¬ (((decide (id = 191)) && (!(decide (sz = 4)))) = true) by
          simp only [Bool.and_eq_true, decide_eq_true_eq]; exact fun h => h2 h.1)]
    exact (put_tracks_masks_refs mt hm d0 d1 d2 l0 l1 l2).2
  · intro hge; rw [ebml_checked_scan_tracks_loop_typed, dite_eq_left hge]
    exact (put_tracks_masks_refs mt hm d0 d1 d2 l0 l1 l2).2
  · intro hlt hr hcap; rw [ebml_checked_scan_tracks_loop_typed]
    have hc : (if _h : max_d < 3 then true else decide (ebml_checked_get_i64_typed mt 9 ≥ max_e)) = true := by
      rcases hcap with h1 | h2
      · simp only [h1, ↓reduceDIte]
      · split
        · rfl
        · simp only [decide_eq_true_eq]; exact h2
    rw [dite_eq_right (show ¬ (cur ≥ tend) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega), dite_eq_left hc]
    exact meta_fail_rc mt (-9) hm
  · dsimp only; intro hlt hr hd hec hidr
    have hc : (if _h : max_d < 3 then true else decide (ebml_checked_get_i64_typed mt 9 ≥ max_e)) = false := by
      simp only [show ¬ (max_d < 3) by omega, decide_eq_false_iff_not, ↓reduceDIte]; omega
    have h1 : ¬ (ebml_checked_ebml_read_vint_id_at_typed buf cur tend < 0) := by omega
    constructor
    · intro hunk; rw [ebml_checked_scan_tracks_loop_typed]
      rw [dite_eq_right (show ¬ (cur ≥ tend) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right (by rw [hc]; decide), dite_eq_right h1, dite_eq_left hunk]
      exact meta_fail_rc mt (-5) hm
    · intro hsz0 hovr; rw [ebml_checked_scan_tracks_loop_typed]
      rw [dite_eq_right (show ¬ (cur ≥ tend) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right (by rw [hc]; decide), dite_eq_right h1,
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7) tend msl < -100) by omega),
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7) tend msl < 0) by omega),
          dite_eq_left hovr]
      exact meta_fail_rc mt (-11) hm

/-- 17. Universal `BlockGroup` scanner (`scan-blockgroup-loop`):
    exact `Block` (`0xA1`) cardinality (`block_cnt = 1` required, else `-8`), duplicate `Block` -> `-8`,
    `Block` dispatch wiring to `validate-block-payload(..., false, tracks_seen, d0..d2, l0..l2)`,
    `BlockDuration` (`155`) & `ReferenceBlock` (`251`) `> 8 B` rejection (`-11`),
    fuel exhaustion (`-11`), depth/element limit (`-9`), unknown-size child (`-5`), and child overrun (`-11`). -/
theorem ebml_blockgroup_scanner_universal
    (buf mt : List Int) (cur bg_end msl max_e max_d max_bb d0 d1 d2 l0 l1 l2 block_cnt rem : Int)
    (tseen : Bool) (hrem : rem ≥ 0) (hm : 10 ≤ aI64VecLenTyped mt) :
    (cur ≥ bg_end →
      (block_cnt = 1 →
        ebml_checked_scan_blockgroup_loop_typed buf cur bg_end msl max_e max_d max_bb tseen d0 d1 d2 l0 l1 l2 block_cnt mt rem hrem = mt) ∧
      (block_cnt ≠ 1 →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_blockgroup_loop_typed buf cur bg_end msl max_e max_d max_bb tseen d0 d1 d2 l0 l1 l2 block_cnt mt rem hrem) = -8)) ∧
    (cur < bg_end → rem ≤ 0 →
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_scan_blockgroup_loop_typed buf cur bg_end msl max_e max_d max_bb tseen d0 d1 d2 l0 l1 l2 block_cnt mt rem hrem) = -11) ∧
    (cur < bg_end → 0 < rem → (max_d < 4 ∨ ebml_checked_get_i64_typed mt 9 ≥ max_e) →
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_scan_blockgroup_loop_typed buf cur bg_end msl max_e max_d max_bb tseen d0 d1 d2 l0 l1 l2 block_cnt mt rem hrem) = -9) ∧
    (cur < bg_end → 0 < rem → 4 ≤ max_d → ebml_checked_get_i64_typed mt 9 < max_e →
      let idr := ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end
      let id := ebml_checked_div_pos_typed idr 8
      let sp := cur + aFxAndInt idr 7
      let szr := ebml_checked_read_size_packed_typed buf sp bg_end msl
      let dp := sp + aFxAndInt szr 15
      let sz := ebml_checked_div_pos_typed szr 16
      0 ≤ idr →
      (szr < -100 →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_blockgroup_loop_typed buf cur bg_end msl max_e max_d max_bb tseen d0 d1 d2 l0 l1 l2 block_cnt mt rem hrem) = -5) ∧
      (0 ≤ szr → sz > bg_end - dp →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_blockgroup_loop_typed buf cur bg_end msl max_e max_d max_bb tseen d0 d1 d2 l0 l1 l2 block_cnt mt rem hrem) = -11) ∧
      (0 ≤ szr → sz ≤ bg_end - dp → id = 161 → block_cnt ≥ 1 →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_blockgroup_loop_typed buf cur bg_end msl max_e max_d max_bb tseen d0 d1 d2 l0 l1 l2 block_cnt mt rem hrem) = -8) ∧
      (0 ≤ szr → sz ≤ bg_end - dp → id = 161 → block_cnt < 1 →
        ebml_checked_validate_block_payload_typed buf dp (dp + sz) max_bb false tseen d0 d1 d2 l0 l1 l2 < 0 →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_blockgroup_loop_typed buf cur bg_end msl max_e max_d max_bb tseen d0 d1 d2 l0 l1 l2 block_cnt mt rem hrem) =
          ebml_checked_validate_block_payload_typed buf dp (dp + sz) max_bb false tseen d0 d1 d2 l0 l1 l2) ∧
      (0 ≤ szr → sz ≤ bg_end - dp → (id = 155 ∨ id = 251) → sz > 8 →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_blockgroup_loop_typed buf cur bg_end msl max_e max_d max_bb tseen d0 d1 d2 l0 l1 l2 block_cnt mt rem hrem) = -11)) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hge; constructor
    · intro h1; rw [ebml_checked_scan_blockgroup_loop_typed, dite_eq_left hge, dite_eq_left h1]
    · intro hne; rw [ebml_checked_scan_blockgroup_loop_typed, dite_eq_left hge, dite_eq_right hne]
      exact meta_fail_rc mt (-8) hm
  · intro hlt hr; rw [ebml_checked_scan_blockgroup_loop_typed]
    rw [dite_eq_right (show ¬ (cur ≥ bg_end) by omega), dite_eq_left hr]
    exact meta_fail_rc mt (-11) hm
  · intro hlt hr hcap; rw [ebml_checked_scan_blockgroup_loop_typed]
    have hc : (if _h : max_d < 4 then true else decide (ebml_checked_get_i64_typed mt 9 ≥ max_e)) = true := by
      rcases hcap with h1 | h2
      · simp only [h1, ↓reduceDIte]
      · split
        · rfl
        · simp only [decide_eq_true_eq]; exact h2
    rw [dite_eq_right (show ¬ (cur ≥ bg_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega), dite_eq_left hc]
    exact meta_fail_rc mt (-9) hm
  · dsimp only; intro hlt hr hd hec hidr
    have hc : (if _h : max_d < 4 then true else decide (ebml_checked_get_i64_typed mt 9 ≥ max_e)) = false := by
      simp only [show ¬ (max_d < 4) by omega, decide_eq_false_iff_not, ↓reduceDIte]; omega
    have hcf : ¬ ((if _h : max_d < 4 then true else decide (ebml_checked_get_i64_typed mt 9 ≥ max_e)) = true) := by
      rw [hc]; decide
    have hm1 : 10 ≤ aI64VecLenTyped (ebml_checked_inc_i64_typed mt 9) := by rw [inc_i64_len]; exact hm
    have h1 : ¬ (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end < 0) := by omega
    refine ⟨?_, ?_, ?_, ?_, ?_⟩
    · intro hunk; rw [ebml_checked_scan_blockgroup_loop_typed]
      rw [dite_eq_right (show ¬ (cur ≥ bg_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right hcf, dite_eq_right h1, dite_eq_left hunk]
      exact meta_fail_rc mt (-5) hm
    · intro hsz0 hovr; rw [ebml_checked_scan_blockgroup_loop_typed]
      rw [dite_eq_right (show ¬ (cur ≥ bg_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right hcf, dite_eq_right h1,
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 7) bg_end msl < -100) by omega),
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 7) bg_end msl < 0) by omega),
          dite_eq_left hovr]
      exact meta_fail_rc mt (-11) hm
    · intro hsz0 hfit hid hdup; rw [ebml_checked_scan_blockgroup_loop_typed]
      rw [dite_eq_right (show ¬ (cur ≥ bg_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right hcf, dite_eq_right h1,
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 7) bg_end msl < -100) by omega),
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 7) bg_end msl < 0) by omega),
          dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 7) bg_end msl) 16 >
                                 bg_end - (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 7 +
                                 aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 7) bg_end msl) 15)) by omega),
          dite_eq_left hid, dite_eq_left hdup]
      exact meta_fail_rc _ (-8) hm1
    · intro hsz0 hfit hid hlt1 hbr; rw [ebml_checked_scan_blockgroup_loop_typed]
      rw [dite_eq_right (show ¬ (cur ≥ bg_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right hcf, dite_eq_right h1,
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 7) bg_end msl < -100) by omega),
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 7) bg_end msl < 0) by omega),
          dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 7) bg_end msl) 16 >
                                 bg_end - (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 7 +
                                 aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 7) bg_end msl) 15)) by omega),
          dite_eq_left hid, dite_eq_right (show ¬ (block_cnt ≥ 1) by omega), dite_eq_left hbr]
      exact meta_fail_rc _ _ hm1
    · intro hsz0 hfit hid hgt8; rw [ebml_checked_scan_blockgroup_loop_typed]
      have hne161 : ¬ (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 8 = 161) := by
        rcases hid with h | h <;> omega
      have hcond : (((decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 8 = 155)) ||
                     (decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 8 = 251))) &&
                    (decide (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 7) bg_end msl) 16 > 8))) = true := by
        simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]; exact ⟨hid, hgt8⟩
      rw [dite_eq_right (show ¬ (cur ≥ bg_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right hcf, dite_eq_right h1,
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 7) bg_end msl < -100) by omega),
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 7) bg_end msl < 0) by omega),
          dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 7) bg_end msl) 16 >
                                 bg_end - (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 7 +
                                 aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur bg_end) 7) bg_end msl) 15)) by omega),
          dite_eq_right hne161, dite_eq_left hcond]
      exact meta_fail_rc _ (-11) hm1

/-- 18. Universal top-level (`top-level-id?`) & Segment-level (`seg-level-id?`) predicates and
    `Cluster` scanner (`scan-cluster-loop`): unknown-sized Cluster stops cleanly at Segment-level
    or top-level IDs (RFC 8794 s6.2), required single `Timestamp` (`0xE7`) per Cluster (`-11` when
    missing, duplicate, or `> 8 B`), `CRC32` (`0xBF`) `≠ 4` (`-11`), depth `< 3` & `max-elements`
    (`-9`), fuel exhaustion (`-11`), unknown-size child (`-5`), child overrun (`-11`), `SimpleBlock`
    (`0xA3`) dispatch, and `BlockGroup` (`0xA0`) error propagation AND recursive continuation. -/
theorem ebml_cluster_scanner_universal
    (buf mt : List Int) (id cur cl_end msl max_e max_d max_bb d0 d1 d2 l0 l1 l2 rem : Int)
    (unk seen_ts tseen : Bool) (hrem : rem ≥ 0) (hm : 10 ≤ aI64VecLenTyped mt) :
    (ebml_checked_top_level_id_p_typed id = true ↔ id = 440786851 ∨ id = 408125543) ∧
    (ebml_checked_seg_level_id_p_typed id = true ↔
      id = 524531317 ∨ id = 357149030 ∨ id = 374648427 ∨ id = 475249515 ∨
      id = 290298740 ∨ id = 272869232 ∨ id = 307544935 ∨ id = 423732329) ∧
    (cur ≥ cl_end →
      (seen_ts = true →
        aI64VecRefTyped
          (ebml_checked_scan_cluster_loop_typed buf cur cl_end msl max_e max_d max_bb unk seen_ts tseen d0 d1 d2 l0 l1 l2 mt rem hrem) 5 = cur) ∧
      (seen_ts = false →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_cluster_loop_typed buf cur cl_end msl max_e max_d max_bb unk seen_ts tseen d0 d1 d2 l0 l1 l2 mt rem hrem) = -11)) ∧
    (cur < cl_end → rem ≤ 0 →
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_scan_cluster_loop_typed buf cur cl_end msl max_e max_d max_bb unk seen_ts tseen d0 d1 d2 l0 l1 l2 mt rem hrem) = -11) ∧
    (cur < cl_end → 0 < rem → unk = true →
      let idr := ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end
      let id1 := ebml_checked_div_pos_typed idr 8
      0 ≤ idr → (ebml_checked_seg_level_id_p_typed id1 = true ∨ ebml_checked_top_level_id_p_typed id1 = true) →
      (seen_ts = true →
        aI64VecRefTyped
          (ebml_checked_scan_cluster_loop_typed buf cur cl_end msl max_e max_d max_bb unk seen_ts tseen d0 d1 d2 l0 l1 l2 mt rem hrem) 5 = cur) ∧
      (seen_ts = false →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_cluster_loop_typed buf cur cl_end msl max_e max_d max_bb unk seen_ts tseen d0 d1 d2 l0 l1 l2 mt rem hrem) = -11)) ∧
    (cur < cl_end → 0 < rem →
      let idr := ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end
      let id1 := ebml_checked_div_pos_typed idr 8
      0 ≤ idr →
      (unk = false ∨ (ebml_checked_seg_level_id_p_typed id1 = false ∧ ebml_checked_top_level_id_p_typed id1 = false)) →
      (max_d < 3 ∨ ebml_checked_get_i64_typed mt 9 ≥ max_e) →
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_scan_cluster_loop_typed buf cur cl_end msl max_e max_d max_bb unk seen_ts tseen d0 d1 d2 l0 l1 l2 mt rem hrem) = -9) ∧
    (cur < cl_end → ∀ (hrem_pos : 0 < rem), 3 ≤ max_d → ebml_checked_get_i64_typed mt 9 < max_e →
      let idr := ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end
      let id1 := ebml_checked_div_pos_typed idr 8
      let sp := cur + aFxAndInt idr 7
      let szr := ebml_checked_read_size_packed_typed buf sp cl_end msl
      let dp := sp + aFxAndInt szr 15
      let sz := ebml_checked_div_pos_typed szr 16
      0 ≤ idr →
      (unk = false ∨ (ebml_checked_seg_level_id_p_typed id1 = false ∧ ebml_checked_top_level_id_p_typed id1 = false)) →
      (szr < -100 →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_cluster_loop_typed buf cur cl_end msl max_e max_d max_bb unk seen_ts tseen d0 d1 d2 l0 l1 l2 mt rem hrem) = -5) ∧
      (0 ≤ szr → sz > cl_end - dp →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_cluster_loop_typed buf cur cl_end msl max_e max_d max_bb unk seen_ts tseen d0 d1 d2 l0 l1 l2 mt rem hrem) = -11) ∧
      (0 ≤ szr → sz ≤ cl_end - dp → id1 = 163 →
        ebml_checked_validate_block_payload_typed buf dp (dp + sz) max_bb true tseen d0 d1 d2 l0 l1 l2 < 0 →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_cluster_loop_typed buf cur cl_end msl max_e max_d max_bb unk seen_ts tseen d0 d1 d2 l0 l1 l2 mt rem hrem) =
          ebml_checked_validate_block_payload_typed buf dp (dp + sz) max_bb true tseen d0 d1 d2 l0 l1 l2) ∧
      (0 ≤ szr → sz ≤ cl_end - dp → id1 = 160 → ∀ (hsz_nn : 0 ≤ sz),
        let m2 := ebml_checked_scan_blockgroup_loop_typed buf dp (dp + sz) msl max_e max_d max_bb tseen d0 d1 d2 l0 l1 l2 0
                    (ebml_checked_inc_i64_typed mt 9) sz (by omega)
        (ebml_checked_get_i64_typed m2 0 < 0 →
          ebml_checked_scan_cluster_loop_typed buf cur cl_end msl max_e max_d max_bb unk seen_ts tseen d0 d1 d2 l0 l1 l2 mt rem hrem = m2) ∧
        (0 ≤ ebml_checked_get_i64_typed m2 0 →
          ebml_checked_scan_cluster_loop_typed buf cur cl_end msl max_e max_d max_bb unk seen_ts tseen d0 d1 d2 l0 l1 l2 mt rem hrem =
          ebml_checked_scan_cluster_loop_typed buf (dp + sz) cl_end msl max_e max_d max_bb unk seen_ts tseen d0 d1 d2 l0 l1 l2 m2 (rem - 1) (by omega))) ∧
      (0 ≤ szr → sz ≤ cl_end - dp → id1 = 231 → (seen_ts = true ∨ sz > 8) →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_cluster_loop_typed buf cur cl_end msl max_e max_d max_bb unk seen_ts tseen d0 d1 d2 l0 l1 l2 mt rem hrem) = -11) ∧
      (0 ≤ szr → sz ≤ cl_end - dp → id1 = 191 → sz ≠ 4 →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_cluster_loop_typed buf cur cl_end msl max_e max_d max_bb unk seen_ts tseen d0 d1 d2 l0 l1 l2 mt rem hrem) = -11)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold ebml_checked_top_level_id_p_typed
    simp only [Bool.or_eq_true, decide_eq_true_eq]
  · unfold ebml_checked_seg_level_id_p_typed
    simp only [Bool.or_eq_true, decide_eq_true_eq]
    constructor
    · intro h; rcases h with (((((((h | h) | h) | h) | h) | h) | h) | h) <;> simp [h]
    · intro h; rcases h with h | h | h | h | h | h | h | h <;> simp [h]
  · intro hge; constructor
    · intro hts; rw [ebml_checked_scan_cluster_loop_typed, dite_eq_left hge, dite_eq_left hts]
      exact put_i64_ref_same mt 5 cur (by omega) (by omega)
    · intro hts; rw [ebml_checked_scan_cluster_loop_typed, dite_eq_left hge,
                     dite_eq_right (by rw [hts]; decide)]
      exact meta_fail_rc mt (-11) hm
  · intro hlt hr; rw [ebml_checked_scan_cluster_loop_typed,
                      dite_eq_right (show ¬ (cur ≥ cl_end) by omega), dite_eq_left hr]
    exact meta_fail_rc mt (-11) hm
  · dsimp only; intro hlt hr hunk hidr hstop
    have hst : (if _h : unk = true then
                  (if _h : ebml_checked_seg_level_id_p_typed (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 8) = true then true
                   else ebml_checked_top_level_id_p_typed (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 8))
                else false) = true := by
      rw [dite_eq_left hunk, ite_bool_or, Bool.or_eq_true]; exact hstop
    constructor
    · intro hts; rw [ebml_checked_scan_cluster_loop_typed]
      rw [dite_eq_right (show ¬ (cur ≥ cl_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right (show ¬ (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end < 0) by omega),
          dite_eq_left hst, dite_eq_left hts]
      exact put_i64_ref_same mt 5 cur (by omega) (by omega)
    · intro hts; rw [ebml_checked_scan_cluster_loop_typed]
      rw [dite_eq_right (show ¬ (cur ≥ cl_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right (show ¬ (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end < 0) by omega),
          dite_eq_left hst, dite_eq_right (by rw [hts]; decide)]
      exact meta_fail_rc mt (-11) hm
  · dsimp only; intro hlt hr hidr hnotterm hcap
    have htf : (if _h : unk = true then
                  (if _h : ebml_checked_seg_level_id_p_typed (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 8) = true then true
                   else ebml_checked_top_level_id_p_typed (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 8))
                else false) = false := by
      rcases hnotterm with hu | ⟨hs, ht⟩
      · simp only [hu, Bool.false_eq_true, ↓reduceDIte]
      · split
        · rw [ite_bool_or, hs, ht]; rfl
        · rfl
    have hc : (if _h : max_d < 3 then true else decide (ebml_checked_get_i64_typed mt 9 ≥ max_e)) = true := by
      rcases hcap with h1 | h2
      · simp only [h1, ↓reduceDIte]
      · split
        · rfl
        · simp only [decide_eq_true_eq]; exact h2
    rw [ebml_checked_scan_cluster_loop_typed]
    rw [dite_eq_right (show ¬ (cur ≥ cl_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
        dite_eq_right (show ¬ (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end < 0) by omega),
        dite_eq_right (by rw [htf]; decide), dite_eq_left hc]
    exact meta_fail_rc mt (-9) hm
  · dsimp only; intro hlt hr hd hec hidr hnotterm
    have htf : ¬ ((if _h : unk = true then
                     (if _h : ebml_checked_seg_level_id_p_typed (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 8) = true then true
                      else ebml_checked_top_level_id_p_typed (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 8))
                   else false) = true) := by
      rcases hnotterm with hu | ⟨hs, ht⟩
      · rw [dite_eq_right (by rw [hu]; decide)]; decide
      · by_cases hu : unk = true
        · rw [dite_eq_left hu, ite_bool_or, hs, ht]; decide
        · rw [dite_eq_right hu]; decide
    have hcf : ¬ ((if _h : max_d < 3 then true else decide (ebml_checked_get_i64_typed mt 9 ≥ max_e)) = true) := by
      rw [dite_eq_right (show ¬ (max_d < 3) by omega)]; simp only [decide_eq_true_eq]; omega
    have hm1 : 10 ≤ aI64VecLenTyped (ebml_checked_inc_i64_typed mt 9) := by rw [inc_i64_len]; exact hm
    have h1 : ¬ (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end < 0) := by omega
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
    · intro hunk; rw [ebml_checked_scan_cluster_loop_typed]
      rw [dite_eq_right (show ¬ (cur ≥ cl_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right h1, dite_eq_right htf, dite_eq_right hcf, dite_eq_left hunk]
      exact meta_fail_rc mt (-5) hm
    · intro hsz0 hovr; rw [ebml_checked_scan_cluster_loop_typed]
      rw [dite_eq_right (show ¬ (cur ≥ cl_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right h1, dite_eq_right htf, dite_eq_right hcf,
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl < -100) by omega),
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl < 0) by omega),
          dite_eq_left hovr]
      exact meta_fail_rc mt (-11) hm
    · intro hsz0 hfit hid1 hbr; rw [ebml_checked_scan_cluster_loop_typed]
      rw [dite_eq_right (show ¬ (cur ≥ cl_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right h1, dite_eq_right htf, dite_eq_right hcf,
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl < -100) by omega),
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl < 0) by omega),
          dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl) 16 >
                                 cl_end - (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7 +
                                 aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl) 15)) by omega),
          dite_eq_left hid1, dite_eq_left hbr]
      exact meta_fail_rc _ _ hm1
    · intro hsz0 hfit hid1 hsz_nn
      have hne163 : ¬ (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 8 = 163) := by omega
      constructor
      · intro hm2neg; rw [ebml_checked_scan_cluster_loop_typed]
        rw [dite_eq_right (show ¬ (cur ≥ cl_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
            dite_eq_right h1, dite_eq_right htf, dite_eq_right hcf,
            dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl < -100) by omega),
            dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl < 0) by omega),
            dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl) 16 >
                                   cl_end - (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7 +
                                   aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl) 15)) by omega),
            dite_eq_right hne163, dite_eq_left hid1, dite_eq_left hm2neg]
      · intro hm2ok; rw [ebml_checked_scan_cluster_loop_typed]
        rw [dite_eq_right (show ¬ (cur ≥ cl_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
            dite_eq_right h1, dite_eq_right htf, dite_eq_right hcf,
            dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl < -100) by omega),
            dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl < 0) by omega),
            dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl) 16 >
                                   cl_end - (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7 +
                                   aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl) 15)) by omega),
            dite_eq_right hne163, dite_eq_left hid1,
            dite_eq_right (Int.not_lt.mpr hm2ok)]
    · intro hsz0 hfit hid1 hbadts; rw [ebml_checked_scan_cluster_loop_typed]
      have hne163 : ¬ (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 8 = 163) := by omega
      have hne160 : ¬ (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 8 = 160) := by omega
      have htsb : (seen_ts || decide (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl) 16 > 8)) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbadts
      rw [dite_eq_right (show ¬ (cur ≥ cl_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right h1, dite_eq_right htf, dite_eq_right hcf,
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl < -100) by omega),
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl < 0) by omega),
          dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl) 16 >
                                 cl_end - (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7 +
                                 aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl) 15)) by omega),
          dite_eq_right hne163, dite_eq_right hne160, dite_eq_left hid1, dite_eq_left htsb]
      rw [meta_fail_rc _ _ hm1]
    · intro hsz0 hfit hid1 hne4; rw [ebml_checked_scan_cluster_loop_typed]
      have hne163 : ¬ (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 8 = 163) := by omega
      have hne160 : ¬ (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 8 = 160) := by omega
      have hne231 : ¬ (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 8 = 231) := by omega
      have hcrc : ((decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 8 = 191)) &&
                   (!(decide (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl) 16 = 4)))) = true := by
        simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]; exact ⟨hid1, hne4⟩
      rw [dite_eq_right (show ¬ (cur ≥ cl_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right h1, dite_eq_right htf, dite_eq_right hcf,
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl < -100) by omega),
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl < 0) by omega),
          dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl) 16 >
                                 cl_end - (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7 +
                                 aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur cl_end) 7) cl_end msl) 15)) by omega),
          dite_eq_right hne163, dite_eq_right hne160, dite_eq_right hne231, dite_eq_left hcrc]
      exact meta_fail_rc _ (-11) hm1

/-- 19. Universal `Segment` child dispatch (`step-segment-child`), finalizer (`finish-segment`),
    and scanner (`scan-segment-loop`): flag `8` (`REQUIRE-INFO-AND-TRACKS`: requires BOTH `Info`
    bit `1` in `seen_seg` AND `track_count > 0`, else `-9`), flag `16` (`FORBID-TRAILING`, `-10`),
    RFC 8794 s6.2 unknown-sized Segment boundary termination on top-level `EBML`/`Segment` IDs,
    depth/element cap (`-9`), bad child bounds (`-4`, `-7`), unknown-size non-Cluster child (`-5`),
    duplicate `Info`/`Tracks` (`-7`), and child overrun (`-11`). -/
theorem ebml_segment_scanner_universal
    (buf mt : List Int) (id dp nxt sz cur sdata seg_end total_end flags msl max_e max_t max_d max_bb
     d0 d1 d2 l0 l1 l2 seen_seg rem : Int)
    (unk tseen seg_unk : Bool) (hrem : rem ≥ 0) (hm : 10 ≤ aI64VecLenTyped mt) :
    (id = 374648427 → 0 ≤ sz → 0 < ebml_checked_get_i64_typed mt 7 →
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_step_segment_child_typed buf id dp nxt sz unk msl max_e max_t max_d max_bb tseen d0 d1 d2 l0 l1 l2 mt) = -7) ∧
    (0 ≤ sz → id < 268435456 → id ≠ 191 → id ≠ 236 →
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_step_segment_child_typed buf id dp nxt sz unk msl max_e max_t max_d max_bb tseen d0 d1 d2 l0 l1 l2 mt) = -7) ∧
    (0 ≤ sz → (id = 236 ∨ (268435456 ≤ id ∧ id ≠ 524531317 ∧ id ≠ 357149030 ∧ id ≠ 374648427)) →
      ebml_checked_step_segment_child_typed buf id dp nxt sz unk msl max_e max_t max_d max_bb tseen d0 d1 d2 l0 l1 l2 mt = mt) ∧
    (id = 524531317 → nxt < dp →
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_step_segment_child_typed buf id dp nxt sz unk msl max_e max_t max_d max_bb tseen d0 d1 d2 l0 l1 l2 mt) = -4) ∧
    (id ≠ 524531317 → sz < 0 →
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_step_segment_child_typed buf id dp nxt sz unk msl max_e max_t max_d max_bb tseen d0 d1 d2 l0 l1 l2 mt) = -4) ∧
    (id = 191 → 0 ≤ sz → sz ≠ 4 →
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_step_segment_child_typed buf id dp nxt sz unk msl max_e max_t max_d max_bb tseen d0 d1 d2 l0 l1 l2 mt) = -7) ∧
    (cur ≥ seg_end →
      (ebml_checked_flag_set_p_typed flags 8 = true →
        (ebml_checked_flag_set_p_typed seen_seg 1 = false ∨ ebml_checked_get_i64_typed mt 6 = 0) →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_segment_loop_typed buf cur sdata seg_end total_end flags msl max_e max_t max_d max_bb d0 d1 d2 l0 l1 l2 seen_seg seg_unk mt rem hrem) = -9) ∧
      ((ebml_checked_flag_set_p_typed flags 8 = false ∨
        (ebml_checked_flag_set_p_typed seen_seg 1 = true ∧ ebml_checked_get_i64_typed mt 6 ≠ 0)) →
        ebml_checked_flag_set_p_typed flags 16 = true → seg_end < total_end →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_segment_loop_typed buf cur sdata seg_end total_end flags msl max_e max_t max_d max_bb d0 d1 d2 l0 l1 l2 seen_seg seg_unk mt rem hrem) = -10) ∧
      ((ebml_checked_flag_set_p_typed flags 8 = false ∨
        (ebml_checked_flag_set_p_typed seen_seg 1 = true ∧ ebml_checked_get_i64_typed mt 6 ≠ 0)) →
        (ebml_checked_flag_set_p_typed flags 16 = false ∨ total_end ≤ seg_end) →
        let out := ebml_checked_scan_segment_loop_typed buf cur sdata seg_end total_end flags msl max_e max_t max_d max_bb d0 d1 d2 l0 l1 l2 seen_seg seg_unk mt rem hrem
        ebml_checked_ebml_meta_rc_typed out = 0 ∧
        aI64VecRefTyped out 4 = sdata ∧ aI64VecRefTyped out 5 = seg_end)) ∧
    (cur < seg_end → 0 < rem → seg_unk = true →
      let idr := ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end
      let id1 := ebml_checked_div_pos_typed idr 8
      0 ≤ idr → ebml_checked_top_level_id_p_typed id1 = true →
      ((ebml_checked_flag_set_p_typed flags 8 = false ∨
        (ebml_checked_flag_set_p_typed seen_seg 1 = true ∧ ebml_checked_get_i64_typed mt 6 ≠ 0)) →
        ebml_checked_flag_set_p_typed flags 16 = true → cur < total_end →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_segment_loop_typed buf cur sdata seg_end total_end flags msl max_e max_t max_d max_bb d0 d1 d2 l0 l1 l2 seen_seg seg_unk mt rem hrem) = -10) ∧
      ((ebml_checked_flag_set_p_typed flags 8 = false ∨
        (ebml_checked_flag_set_p_typed seen_seg 1 = true ∧ ebml_checked_get_i64_typed mt 6 ≠ 0)) →
        ebml_checked_flag_set_p_typed flags 16 = false →
        let out := ebml_checked_scan_segment_loop_typed buf cur sdata seg_end total_end flags msl max_e max_t max_d max_bb d0 d1 d2 l0 l1 l2 seen_seg seg_unk mt rem hrem
        ebml_checked_ebml_meta_rc_typed out = 0 ∧ aI64VecRefTyped out 5 = cur)) ∧
    (cur < seg_end → 0 < rem →
      let idr := ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end
      let id1 := ebml_checked_div_pos_typed idr 8
      0 ≤ idr → (seg_unk = false ∨ ebml_checked_top_level_id_p_typed id1 = false) →
      (max_d < 2 ∨ ebml_checked_get_i64_typed mt 9 ≥ max_e) →
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_scan_segment_loop_typed buf cur sdata seg_end total_end flags msl max_e max_t max_d max_bb d0 d1 d2 l0 l1 l2 seen_seg seg_unk mt rem hrem) = -9) ∧
    (cur < seg_end → 0 < rem → 2 ≤ max_d → ebml_checked_get_i64_typed mt 9 < max_e →
      let idr := ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end
      let id1 := ebml_checked_div_pos_typed idr 8
      let sp := cur + aFxAndInt idr 7
      let szr := ebml_checked_read_size_packed_typed buf sp seg_end msl
      let dp1 := sp + aFxAndInt szr 15
      let sz1 := ebml_checked_div_pos_typed szr 16
      0 ≤ idr → (seg_unk = false ∨ ebml_checked_top_level_id_p_typed id1 = false) →
      (szr < -100 → (id1 ≠ 524531317 ∨ ebml_checked_flag_set_p_typed flags 4 = true) →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_segment_loop_typed buf cur sdata seg_end total_end flags msl max_e max_t max_d max_bb d0 d1 d2 l0 l1 l2 seen_seg seg_unk mt rem hrem) = -5) ∧
      (0 ≤ szr → ((id1 = 357149030 ∧ ebml_checked_flag_set_p_typed seen_seg 1 = true) ∨
                  (id1 = 374648427 ∧ ebml_checked_flag_set_p_typed seen_seg 2 = true)) →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_segment_loop_typed buf cur sdata seg_end total_end flags msl max_e max_t max_d max_bb d0 d1 d2 l0 l1 l2 seen_seg seg_unk mt rem hrem) = -7) ∧
      (0 ≤ szr → ¬ (id1 = 357149030 ∧ ebml_checked_flag_set_p_typed seen_seg 1 = true) →
        ¬ (id1 = 374648427 ∧ ebml_checked_flag_set_p_typed seen_seg 2 = true) →
        sz1 > seg_end - dp1 →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_scan_segment_loop_typed buf cur sdata seg_end total_end flags msl max_e max_t max_d max_bb d0 d1 d2 l0 l1 l2 seen_seg seg_unk mt rem hrem) = -11)) := by
  have hfin9 : ∀ eo : Int, ebml_checked_flag_set_p_typed flags 8 = true →
      (ebml_checked_flag_set_p_typed seen_seg 1 = false ∨ ebml_checked_get_i64_typed mt 6 = 0) →
      ebml_checked_ebml_meta_rc_typed (ebml_checked_finish_segment_typed mt flags seen_seg sdata eo total_end) = -9 := by
    intro eo hf8 hmiss; unfold ebml_checked_finish_segment_typed
    have hc : (if _h : ebml_checked_flag_set_p_typed flags 8 = true then
                 if _h : (!(ebml_checked_flag_set_p_typed seen_seg 1)) = true then true
                 else decide (ebml_checked_get_i64_typed mt 6 = 0)
               else false) = true := by
      rw [dite_eq_left hf8]
      rcases hmiss with h1 | h2
      · rw [h1]; rfl
      · split
        · rfl
        · simp only [decide_eq_true_eq]; exact h2
    rw [dite_eq_left hc]; exact meta_fail_rc mt (-9) hm
  have hfin10 : ∀ eo : Int,
      (ebml_checked_flag_set_p_typed flags 8 = false ∨
       (ebml_checked_flag_set_p_typed seen_seg 1 = true ∧ ebml_checked_get_i64_typed mt 6 ≠ 0)) →
      ebml_checked_flag_set_p_typed flags 16 = true → eo < total_end →
      ebml_checked_ebml_meta_rc_typed (ebml_checked_finish_segment_typed mt flags seen_seg sdata eo total_end) = -10 := by
    intro eo hok8 hf16 htr; unfold ebml_checked_finish_segment_typed
    have h8f : ¬ ((if _h : ebml_checked_flag_set_p_typed flags 8 = true then
                     if _h : (!(ebml_checked_flag_set_p_typed seen_seg 1)) = true then true
                     else decide (ebml_checked_get_i64_typed mt 6 = 0)
                   else false) = true) := by
      rcases hok8 with h1 | ⟨hi, ht⟩
      · rw [dite_eq_right (by rw [h1]; decide)]; decide
      · by_cases h8 : ebml_checked_flag_set_p_typed flags 8 = true
        · rw [dite_eq_left h8, hi, dite_eq_right (by decide)]; simp only [decide_eq_true_eq]; exact ht
        · rw [dite_eq_right h8]; decide
    have h16t : ((ebml_checked_flag_set_p_typed flags 16) && (decide (eo < total_end))) = true := by
      rw [hf16]; simp only [Bool.true_and, decide_eq_true_eq]; exact htr
    rw [dite_eq_right h8f, dite_eq_left h16t]; exact meta_fail_rc mt (-10) hm
  have hfin0 : ∀ eo : Int,
      (ebml_checked_flag_set_p_typed flags 8 = false ∨
       (ebml_checked_flag_set_p_typed seen_seg 1 = true ∧ ebml_checked_get_i64_typed mt 6 ≠ 0)) →
      (ebml_checked_flag_set_p_typed flags 16 = false ∨ total_end ≤ eo) →
      let out := ebml_checked_finish_segment_typed mt flags seen_seg sdata eo total_end
      ebml_checked_ebml_meta_rc_typed out = 0 ∧ aI64VecRefTyped out 4 = sdata ∧ aI64VecRefTyped out 5 = eo := by
    intro eo hok8 hok16; dsimp only; unfold ebml_checked_finish_segment_typed
    have h8f : ¬ ((if _h : ebml_checked_flag_set_p_typed flags 8 = true then
                     if _h : (!(ebml_checked_flag_set_p_typed seen_seg 1)) = true then true
                     else decide (ebml_checked_get_i64_typed mt 6 = 0)
                   else false) = true) := by
      rcases hok8 with h1 | ⟨hi, ht⟩
      · rw [dite_eq_right (by rw [h1]; decide)]; decide
      · by_cases h8 : ebml_checked_flag_set_p_typed flags 8 = true
        · rw [dite_eq_left h8, hi, dite_eq_right (by decide)]; simp only [decide_eq_true_eq]; exact ht
        · rw [dite_eq_right h8]; decide
    have h16f : ¬ (((ebml_checked_flag_set_p_typed flags 16) && (decide (eo < total_end))) = true) := by
      rcases hok16 with h1 | h2
      · rw [h1]; simp
      · simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_right h8f, dite_eq_right h16f]
    refine ⟨?_, ?_, ?_⟩
    · rw [meta_rc_in_bounds _ (by rw [put_i64_len, put_i64_len, put_i64_len]; omega)]
      rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same mt 0 0 (by omega) (by omega)]
    · rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ 4 sdata (by omega) (by rw [put_i64_len]; omega)]
    · exact put_i64_ref_same _ 5 eo (by omega) (by rw [put_i64_len, put_i64_len]; omega)
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hid hsz hseen; subst id
    simp only [ebml_checked_step_segment_child_typed, Int.reduceEq, Int.not_lt.mpr hsz, hseen,
      ↓reduceDIte, meta_fail_rc mt (-7) hm]
  · intro hsz hshort hcrc hvoid
    simp only [ebml_checked_step_segment_child_typed, Int.not_lt.mpr hsz,
      show id ≠ 524531317 by omega, show id ≠ 357149030 by omega, show id ≠ 374648427 by omega,
      hshort, hcrc, hvoid, decide_false, decide_true, Bool.false_and, Bool.not_false,
      Bool.true_and, Bool.false_eq_true, ↓reduceDIte, meta_fail_rc mt (-7) hm]
  · intro hsz hid
    have hw : id = 236 ∨ ¬ id < 268435456 := by omega
    unfold ebml_checked_step_segment_child_typed
    rw [dite_eq_right (show id ≠ 524531317 by omega), dite_eq_right (Int.not_lt.mpr hsz),
      dite_eq_right (show id ≠ 357149030 by omega), dite_eq_right (show id ≠ 374648427 by omega)]
    have hcrc : id ≠ 191 := by omega
    rcases hw with hv | hv <;> simp only [hcrc, hv, Int.reduceEq, decide_false, decide_true, Bool.false_and,
      Bool.not_true, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]
  · intro hid hlt; subst hid; unfold ebml_checked_step_segment_child_typed
    rw [dite_eq_left rfl, dite_eq_left hlt]; exact meta_fail_rc mt (-4) hm
  · intro hne hsz; unfold ebml_checked_step_segment_child_typed
    rw [dite_eq_right hne, dite_eq_left hsz]; exact meta_fail_rc mt (-4) hm
  · intro hid hsz hne; subst hid; unfold ebml_checked_step_segment_child_typed
    rw [dite_eq_right (show ¬ ((191 : Int) = 524531317) by omega),
        dite_eq_right (show ¬ (sz < 0) by omega),
        dite_eq_right (show ¬ ((191 : Int) = 357149030) by omega),
        dite_eq_right (show ¬ ((191 : Int) = 374648427) by omega),
        dite_eq_left (show ((decide ((191 : Int) = 191)) && (!(decide (sz = 4)))) = true by
          simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]; exact ⟨trivial, hne⟩)]
    exact meta_fail_rc mt (-7) hm
  · intro hge
    refine ⟨?_, ?_, ?_⟩
    · intro hf8 hmiss; rw [ebml_checked_scan_segment_loop_typed, dite_eq_left hge]
      exact hfin9 seg_end hf8 hmiss
    · intro hok8 hf16 htr; rw [ebml_checked_scan_segment_loop_typed, dite_eq_left hge]
      exact hfin10 seg_end hok8 hf16 htr
    · intro hok8 hok16; rw [ebml_checked_scan_segment_loop_typed, dite_eq_left hge]
      exact hfin0 seg_end hok8 hok16
  · dsimp only; intro hlt hr hsu hidr htop
    have hstep : ebml_checked_scan_segment_loop_typed buf cur sdata seg_end total_end flags msl
                   max_e max_t max_d max_bb d0 d1 d2 l0 l1 l2 seen_seg seg_unk mt rem hrem =
                 ebml_checked_finish_segment_typed mt flags seen_seg sdata cur total_end := by
      rw [ebml_checked_scan_segment_loop_typed]
      have hst : (if _h : seg_unk = true then
                    ebml_checked_top_level_id_p_typed (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 8)
                  else false) = true := by rw [dite_eq_left hsu]; exact htop
      rw [dite_eq_right (show ¬ (cur ≥ seg_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right (show ¬ (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end < 0) by omega),
          dite_eq_left hst]
    refine ⟨?_, ?_⟩
    · intro hok8 hf16 htr; rw [hstep]; exact hfin10 cur hok8 hf16 htr
    · intro hok8 hf16; rw [hstep]
      have hf := hfin0 cur hok8 (Or.inl hf16)
      exact ⟨hf.1, hf.2.2⟩
  · dsimp only; intro hlt hr hidr hnt hcap
    have htf : ¬ ((if _h : seg_unk = true then
                     ebml_checked_top_level_id_p_typed (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 8)
                   else false) = true) := by
      rcases hnt with hu | ht
      · rw [dite_eq_right (by rw [hu]; decide)]; decide
      · by_cases hu : seg_unk = true
        · rw [dite_eq_left hu, ht]; decide
        · rw [dite_eq_right hu]; decide
    have hc : (if _h : max_d < 2 then true else decide (ebml_checked_get_i64_typed mt 9 ≥ max_e)) = true := by
      rcases hcap with h1 | h2
      · simp only [h1, ↓reduceDIte]
      · split
        · rfl
        · simp only [decide_eq_true_eq]; exact h2
    rw [ebml_checked_scan_segment_loop_typed]
    rw [dite_eq_right (show ¬ (cur ≥ seg_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
        dite_eq_right (show ¬ (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end < 0) by omega),
        dite_eq_right htf, dite_eq_left hc]
    exact meta_fail_rc mt (-9) hm
  · dsimp only; intro hlt hr hd hec hidr hnt
    have htf : ¬ ((if _h : seg_unk = true then
                     ebml_checked_top_level_id_p_typed (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 8)
                   else false) = true) := by
      rcases hnt with hu | ht
      · rw [dite_eq_right (by rw [hu]; decide)]; decide
      · by_cases hu : seg_unk = true
        · rw [dite_eq_left hu, ht]; decide
        · rw [dite_eq_right hu]; decide
    have hcf : ¬ ((if _h : max_d < 2 then true else decide (ebml_checked_get_i64_typed mt 9 ≥ max_e)) = true) := by
      rw [dite_eq_right (show ¬ (max_d < 2) by omega)]; simp only [decide_eq_true_eq]; omega
    have h1 : ¬ (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end < 0) := by omega
    refine ⟨?_, ?_, ?_⟩
    · intro hunk hforb; rw [ebml_checked_scan_segment_loop_typed]
      have h2 : ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 7) seg_end msl = -4) := by omega
      have hbadu : (if _h : ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 7) seg_end msl < -100 then
                      (if _h : (!(decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 8 = 524531317))) = true then true else
                       ebml_checked_flag_set_p_typed flags 4)
                    else false) = true := by
        rw [dite_eq_left hunk]
        rcases hforb with hne | hf4
        · rw [dite_eq_left (by simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hne)]
        · split
          · rfl
          · exact hf4
      rw [dite_eq_right (show ¬ (cur ≥ seg_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right h1, dite_eq_right htf, dite_eq_right hcf, dite_eq_right h2, dite_eq_left hbadu]
      exact meta_fail_rc mt (-5) hm
    · intro hsz0 hdup; rw [ebml_checked_scan_segment_loop_typed]
      have h2 : ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 7) seg_end msl = -4) := by omega
      have h3 : ¬ ((if _h : ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 7) seg_end msl < -100 then
                      (if _h : (!(decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 8 = 524531317))) = true then true else
                       ebml_checked_flag_set_p_typed flags 4)
                    else false) = true) := by
        rw [dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 7) seg_end msl < -100) by omega)]; decide
      have hdt : (if _h : (if _h : ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 8 = 357149030 then
                            ebml_checked_flag_set_p_typed seen_seg 1 else false) = true then true else
                  (if _h : ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 8 = 374648427 then
                     ebml_checked_flag_set_p_typed seen_seg 2 else false)) = true := by
        rcases hdup with ⟨ha, hb⟩ | ⟨ha, hb⟩
        · rw [dite_eq_left (by rw [dite_eq_left ha]; exact hb)]
        · rw [dite_eq_right (by rw [dite_eq_right (by omega)]; decide), dite_eq_left ha]; exact hb
      rw [dite_eq_right (show ¬ (cur ≥ seg_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right h1, dite_eq_right htf, dite_eq_right hcf, dite_eq_right h2, dite_eq_right h3,
          dite_eq_left hdt]
      exact meta_fail_rc mt (-7) hm
    · intro hsz0 hnd1 hnd2 hovr; rw [ebml_checked_scan_segment_loop_typed]
      have h2 : ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 7) seg_end msl = -4) := by omega
      have h3 : ¬ ((if _h : ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 7) seg_end msl < -100 then
                      (if _h : (!(decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 8 = 524531317))) = true then true else
                       ebml_checked_flag_set_p_typed flags 4)
                    else false) = true) := by
        rw [dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 7) seg_end msl < -100) by omega)]; decide
      have h4 : decide (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 7) seg_end msl < -100) = false := by
        simp only [decide_eq_false_iff_not]; omega
      have hdf : ¬ ((if _h : (if _h : ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 8 = 357149030 then
                                ebml_checked_flag_set_p_typed seen_seg 1 else false) = true then true else
                     (if _h : ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 8 = 374648427 then
                        ebml_checked_flag_set_p_typed seen_seg 2 else false)) = true) := by
        have h1f : (if _h : ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 8 = 357149030 then
                     ebml_checked_flag_set_p_typed seen_seg 1 else false) = false := by
          split
          · rename_i ha; cases hb : ebml_checked_flag_set_p_typed seen_seg 1
            · rfl
            · exact False.elim (hnd1 ⟨ha, hb⟩)
          · rfl
        have h2f : (if _h : ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 8 = 374648427 then
                     ebml_checked_flag_set_p_typed seen_seg 2 else false) = false := by
          split
          · rename_i ha; cases hb : ebml_checked_flag_set_p_typed seen_seg 2
            · rfl
            · exact False.elim (hnd2 ⟨ha, hb⟩)
          · rfl
        rw [h1f, h2f]; decide
      rw [dite_eq_right (show ¬ (cur ≥ seg_end) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right h1, dite_eq_right htf, dite_eq_right hcf, dite_eq_right h2, dite_eq_right h3,
          dite_eq_right hdf]
      have hovr' : ((!(decide (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 7) seg_end msl < -100))) &&
                    (decide ((if _h : decide (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 7) seg_end msl < -100) = true then -1
                              else ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 7) seg_end msl) 16) >
                             seg_end - (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 7 +
                               (if _h : decide (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 7) seg_end msl < -100) = true then
                                  -100 - ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 7) seg_end msl
                                else aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur seg_end) 7) seg_end msl) 15))))) = true := by
        rw [h4]; simp only [Bool.not_false, Bool.true_and, Bool.false_eq_true, ↓reduceDIte, decide_eq_true_eq]
        exact hovr
      rw [dite_eq_left hovr']
      exact meta_fail_rc mt (-11) hm

/-- 20. Universal top-level `ebml-validate-into` guards:
    short `meta` cleared to `-1`, bad bounds/flags/caps -> `-1`, missing/truncated magic -> `-2`,
    unknown-size EBML Header -> `-5`, bad/OOB Header size -> `-4`, and wrapper equivalence. -/
theorem ebml_validate_into_guards_and_policy_universal
    (buf mt : List Int) (pos end_v flags max_e max_t max_d max_bb : Int) :
    (aI64VecLenTyped mt < 10 →
      ebml_checked_ebml_validate_into_typed buf pos end_v flags max_e max_t max_d max_bb mt =
        ebml_checked_clear_short_meta_typed mt) ∧
    (10 ≤ aI64VecLenTyped mt →
      ((ebml_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = false ∨
        ebml_checked_ebml_flags_valid_p_typed flags = false ∨
        max_e ≤ 0 ∨ max_t ≤ 0 ∨ max_d ≤ 0 ∨ max_bb ≤ 0) →
        ebml_checked_ebml_meta_rc_typed
          (ebml_checked_ebml_validate_into_typed buf pos end_v flags max_e max_t max_d max_bb mt) = -1) ∧
      (ebml_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true →
        ebml_checked_ebml_flags_valid_p_typed flags = true →
        0 < max_e → 0 < max_t → 0 < max_d → 0 < max_bb →
        ((ebml_checked_ebml_has_magic_p_typed buf pos end_v = false ∨ pos + 4 ≥ end_v) →
          ebml_checked_ebml_meta_rc_typed
            (ebml_checked_ebml_validate_into_typed buf pos end_v flags max_e max_t max_d max_bb mt) = -2) ∧
        (ebml_checked_ebml_has_magic_p_typed buf pos end_v = true → pos + 4 < end_v →
          (ebml_checked_read_size_packed_typed buf (pos + 4) end_v 8 < -100 →
            ebml_checked_ebml_meta_rc_typed
              (ebml_checked_ebml_validate_into_typed buf pos end_v flags max_e max_t max_d max_bb mt) = -5) ∧
          (ebml_checked_read_size_packed_typed buf (pos + 4) end_v 8 = -4 →
            ebml_checked_ebml_meta_rc_typed
              (ebml_checked_ebml_validate_into_typed buf pos end_v flags max_e max_t max_d max_bb mt) = -4)))) ∧
    (ebml_checked_ebml_valid_p_typed buf pos end_v flags max_e max_t max_d max_bb = true ↔
      ebml_checked_ebml_validate_typed buf pos end_v flags max_e max_t max_d max_bb = 0) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hlt; unfold ebml_checked_ebml_validate_into_typed; simp only [hlt, ↓reduceDIte]
  · intro hm
    refine ⟨?_, ?_⟩
    · intro hbad; unfold ebml_checked_ebml_validate_into_typed
      rw [dite_eq_right (show ¬ (aI64VecLenTyped mt < 10) by omega)]
      have hc : (if _h : (!(ebml_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v)) = true then true
                 else if _h : (!(ebml_checked_ebml_flags_valid_p_typed flags)) = true then true
                 else if _h : max_e ≤ 0 then true
                 else if _h : max_t ≤ 0 then true
                 else if _h : max_d ≤ 0 then true
                 else decide (max_bb ≤ 0)) = true := by
        rcases hbad with h1 | h2 | h3 | h4 | h5 | h6
        · rw [h1]; rfl
        · split; · rfl
          rw [h2]; rfl
        · split; · rfl
          split; · rfl
          simp only [h3, ↓reduceDIte]
        · split; · rfl
          split; · rfl
          split; · rfl
          simp only [h4, ↓reduceDIte]
        · split; · rfl
          split; · rfl
          split; · rfl
          split; · rfl
          simp only [h5, ↓reduceDIte]
        · split; · rfl
          split; · rfl
          split; · rfl
          split; · rfl
          split; · rfl
          simp only [decide_eq_true_eq]; exact h6
      rw [dite_eq_left hc]
      exact meta_fail_rc mt (-1) hm
    · intro hcb hfl hme hmt hmd hmbb
      have hc1 : (if _h : (!(ebml_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v)) = true then true
                  else if _h : (!(ebml_checked_ebml_flags_valid_p_typed flags)) = true then true
                  else if _h : max_e ≤ 0 then true
                  else if _h : max_t ≤ 0 then true
                  else if _h : max_d ≤ 0 then true
                  else decide (max_bb ≤ 0)) = false := by
        rw [hcb, hfl]
        simp only [Bool.not_true, Bool.false_eq_true, show ¬ (max_e ≤ 0) by omega,
                   show ¬ (max_t ≤ 0) by omega, show ¬ (max_d ≤ 0) by omega, ↓reduceDIte]
        simp only [decide_eq_false_iff_not]; omega
      constructor
      · intro hmag; unfold ebml_checked_ebml_validate_into_typed
        have hc2 : ((!(ebml_checked_ebml_has_magic_p_typed buf pos end_v)) ||
                    (decide (pos + 4 ≥ end_v))) = true := by
          rcases hmag with h1 | h2
          · rw [h1]; rfl
          · simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inr h2
        rw [dite_eq_right (show ¬ (aI64VecLenTyped mt < 10) by omega),
            dite_eq_right (by rw [hc1]; decide), dite_eq_left hc2]
        exact meta_fail_rc mt (-2) hm
      · intro hmag hlt4
        have hc2 : ((!(ebml_checked_ebml_has_magic_p_typed buf pos end_v)) ||
                    (decide (pos + 4 ≥ end_v))) = false := by
          rw [hmag]; simp only [Bool.not_true, Bool.false_or, decide_eq_false_iff_not]; omega
        constructor
        · intro hunk; unfold ebml_checked_ebml_validate_into_typed
          rw [dite_eq_right (show ¬ (aI64VecLenTyped mt < 10) by omega),
              dite_eq_right (by rw [hc1]; decide), dite_eq_right (by rw [hc2]; decide),
              dite_eq_left hunk]
          rw [meta_fail_rc _ _ hm]
        · intro hbad; unfold ebml_checked_ebml_validate_into_typed
          rw [dite_eq_right (show ¬ (aI64VecLenTyped mt < 10) by omega),
              dite_eq_right (by rw [hc1]; decide), dite_eq_right (by rw [hc2]; decide),
              dite_eq_right (by rw [hbad]; omega), dite_eq_left (by rw [hbad]; omega)]
          rw [meta_fail_rc _ _ hm]
  · unfold ebml_checked_ebml_valid_p_typed
    simp only [decide_eq_true_eq]

/-! ## Section 6: Canonical Encoder & Diagnostics Universal Theorems (Theorems 21-24) -/

private theorem put_be16_len (dst : List Int) (wp v : Int) :
    aU8VecLenTyped (ebml_checked_put_be16_typed dst wp v) = aU8VecLenTyped dst := by
  unfold ebml_checked_put_be16_typed; rw [put_u8_len, put_u8_len]

private theorem put_be16_outside (dst : List Int) (wp v j : Int) (hout : j < wp ∨ wp + 2 ≤ j) :
    ebml_checked_get_u8_typed (ebml_checked_put_be16_typed dst wp v) j =
      ebml_checked_get_u8_typed dst j := by
  unfold ebml_checked_put_be16_typed
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem put_be32_len (dst : List Int) (wp v : Int) :
    aU8VecLenTyped (ebml_checked_put_be32_typed dst wp v) = aU8VecLenTyped dst := by
  unfold ebml_checked_put_be32_typed; rw [put_u8_len, put_u8_len, put_u8_len, put_u8_len]

private theorem put_be32_outside (dst : List Int) (wp v j : Int) (hout : j < wp ∨ wp + 4 ≤ j) :
    ebml_checked_get_u8_typed (ebml_checked_put_be32_typed dst wp v) j =
      ebml_checked_get_u8_typed dst j := by
  unfold ebml_checked_put_be32_typed
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem write_be_loop_len (dst : List Int) (wp val i rem : Int) (hrem : rem ≥ 0) :
    aU8VecLenTyped (ebml_checked_write_be_loop_typed dst wp val i rem hrem) = aU8VecLenTyped dst := by
  fun_induction ebml_checked_write_be_loop_typed dst wp val i rem hrem
  · rfl
  · rfl
  · rename_i ih; rw [ih, put_u8_len]

private theorem write_be_loop_outside (dst : List Int) (wp val i rem j : Int) (hrem : rem ≥ 0)
    (hout : j < wp ∨ wp + i + 1 ≤ j) :
    ebml_checked_get_u8_typed (ebml_checked_write_be_loop_typed dst wp val i rem hrem) j =
      ebml_checked_get_u8_typed dst j := by
  fun_induction ebml_checked_write_be_loop_typed dst wp val i rem hrem
  · rfl
  · rfl
  · rename_i ih
    rw [ih (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem write_vint_size_len_eq (dst : List Int) (wp val : Int) :
    aU8VecLenTyped (ebml_checked_ebml_write_vint_size_typed dst wp val) = aU8VecLenTyped dst := by
  unfold ebml_checked_ebml_write_vint_size_typed; dsimp only; split
  · rfl
  · split
    · rfl
    · rw [put_u8_len, write_be_loop_len]

private theorem write_vint_size_outside (dst : List Int) (wp val j : Int)
    (hout : j < wp ∨ wp + ebml_checked_ebml_vint_size_len_typed val ≤ j) :
    ebml_checked_get_u8_typed (ebml_checked_ebml_write_vint_size_typed dst wp val) j =
      ebml_checked_get_u8_typed dst j := by
  unfold ebml_checked_ebml_write_vint_size_typed; dsimp only; split
  · rfl
  · rename_i hnot
    split
    · rfl
    · rw [get_u8_put_u8_ne _ _ _ _ (by omega), write_be_loop_outside _ _ _ _ _ _ _ (by omega)]

private theorem copy_u8_loop_len (dst : List Int) (doff : Int) (src : List Int) (soff i n rem : Int)
    (hrem : rem ≥ 0) :
    aU8VecLenTyped (ebml_checked_copy_u8_loop_typed dst doff src soff i n rem hrem) =
      aU8VecLenTyped dst := by
  fun_induction ebml_checked_copy_u8_loop_typed dst doff src soff i n rem hrem
  · rfl
  · rfl
  · rename_i ih; rw [ih, put_u8_len]

private theorem copy_u8_loop_outside (dst : List Int) (doff : Int) (src : List Int)
    (soff i n rem j : Int) (hrem : rem ≥ 0) (hout : j < doff + i ∨ doff + n ≤ j) :
    ebml_checked_get_u8_typed (ebml_checked_copy_u8_loop_typed dst doff src soff i n rem hrem) j =
      ebml_checked_get_u8_typed dst j := by
  fun_induction ebml_checked_copy_u8_loop_typed dst doff src soff i n rem hrem
  · rfl
  · rfl
  · rename_i ih
    rw [ih (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem copy_u8_loop_inside (dst : List Int) (doff : Int) (src : List Int)
    (soff i n rem k : Int) (hrem : rem ≥ 0)
    (h0 : 0 ≤ doff) (hhi : doff + n ≤ aU8VecLenTyped dst)
    (hi : 0 ≤ i) (hk1 : i ≤ k) (hk2 : k < n) (hrem_ge : n - i ≤ rem) :
    ebml_checked_get_u8_typed (ebml_checked_copy_u8_loop_typed dst doff src soff i n rem hrem) (doff + k) =
      ebml_checked_get_u8_typed src (soff + k) := by
  fun_induction ebml_checked_copy_u8_loop_typed dst doff src soff i n rem hrem generalizing k
  · omega
  · omega
  · rename_i d1 i1 rem1 _ _ _ ih
    by_cases hkeq : k = i1
    · subst hkeq
      rw [copy_u8_loop_outside _ _ _ _ _ _ _ _ _ (Or.inl (by omega))]
      have hb := get_u8_bounds src (soff + k)
      exact get_u8_put_u8_same d1 (doff + k) _ (by omega) (by omega) hb.1 (by omega)
    · exact ih k (by rw [put_u8_len]; omega) (by omega) (by omega) hk2 (by omega)

private theorem write_ebml_header_len (dst : List Int) (wp dk : Int) :
    aU8VecLenTyped (ebml_checked_write_ebml_header_typed dst wp dk) = aU8VecLenTyped dst := by
  unfold ebml_checked_write_ebml_header_typed; dsimp only
  rw [put_be32_len, put_be32_len]
  split
  · rw [put_be32_len, put_u8_len, put_be16_len, put_be32_len, put_be32_len, put_be32_len,
        put_be32_len, write_vint_size_len_eq, put_be32_len]
  · rw [put_be32_len, put_be32_len, put_u8_len, put_be16_len, put_be32_len, put_be32_len,
        put_be32_len, put_be32_len, write_vint_size_len_eq, put_be32_len]

private theorem write_ebml_header_outside (dst : List Int) (wp dk j : Int)
    (hout : j < wp ∨ wp + (if dk = 1 then 36 else 40) ≤ j) :
    ebml_checked_get_u8_typed (ebml_checked_write_ebml_header_typed dst wp dk) j =
      ebml_checked_get_u8_typed dst j := by
  unfold ebml_checked_write_ebml_header_typed; dsimp only
  by_cases h1 : dk = 1
  · simp only [h1, ↓reduceIte, ↓reduceDIte] at hout ⊢
    rw [put_be32_outside _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        put_be16_outside _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega),
        write_vint_size_outside _ _ _ _ (by
          have : ebml_checked_ebml_vint_size_len_typed 31 = 1 := by decide
          omega),
        put_be32_outside _ _ _ _ (by omega)]
  · simp only [h1, ↓reduceIte, ↓reduceDIte] at hout ⊢
    rw [put_be32_outside _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega),
        put_be16_outside _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega),
        write_vint_size_outside _ _ _ _ (by
          have : ebml_checked_ebml_vint_size_len_typed 35 = 1 := by decide
          omega),
        put_be32_outside _ _ _ _ (by omega)]

private theorem write_info_tracks_len (dst : List Int) (wp ck : Int) :
    aU8VecLenTyped (ebml_checked_write_info_tracks_typed dst wp ck) = aU8VecLenTyped dst := by
  unfold ebml_checked_write_info_tracks_typed; dsimp only; split
  · rw [put_be32_len, put_be32_len, put_u8_len, put_be32_len, put_u8_len, put_u8_len, put_u8_len,
        put_u8_len, put_u8_len, put_be32_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len,
        put_u8_len, put_u8_len, put_be32_len, put_be32_len, put_be32_len, put_be32_len,
        put_be32_len, put_u8_len, put_u8_len, put_u8_len, put_be32_len, put_u8_len, put_be32_len]
  · rw [put_be16_len, put_be32_len, put_be32_len, put_be32_len, put_be32_len,
        put_be32_len, put_be32_len, put_be32_len, put_be32_len,
        put_be32_len, put_be32_len, put_be32_len, put_be32_len,
        put_be16_len, put_be32_len, put_u8_len, put_u8_len,
        put_u8_len, put_u8_len, put_u8_len, put_be32_len, put_u8_len, put_u8_len, put_u8_len,
        put_u8_len, put_u8_len, put_u8_len, put_be32_len, put_be32_len, put_be32_len,
        put_be32_len, put_be32_len, put_u8_len, put_u8_len, put_u8_len, put_be32_len,
        put_u8_len, put_be32_len]

private theorem write_info_tracks_outside (dst : List Int) (wp ck j : Int)
    (hout : j < wp ∨ wp + (28 + if ck = 1 then 32 else 75) ≤ j) :
    ebml_checked_get_u8_typed (ebml_checked_write_info_tracks_typed dst wp ck) j =
      ebml_checked_get_u8_typed dst j := by
  unfold ebml_checked_write_info_tracks_typed; dsimp only
  by_cases h1 : ck = 1
  · simp only [h1, ↓reduceIte, ↓reduceDIte] at hout ⊢
    rw [put_be32_outside _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega)]
  · simp only [h1, ↓reduceIte, ↓reduceDIte] at hout ⊢
    rw [put_be16_outside _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        put_be16_outside _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega), put_be32_outside _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        put_be32_outside _ _ _ _ (by omega)]

/-- 21. Universal VINT size encoder (`ebml-vint-size-len`, `write-be-loop`, `ebml-write-vint-size`)
    and big-endian writers (`put-be32`, `put-be16`): exact byte widths for ALL `1..8`, negative/overflow `-1`,
    atomic preflight leaving `dst` 100% untouched on invalid value or out-of-bounds span,
    length preservation, and out-of-window byte preservation. -/
theorem ebml_vint_size_len_and_write_vint_universal (dst : List Int) (wp val v j : Int) :
    ((val < 0 ∨ val > 72057594037927934) → ebml_checked_ebml_vint_size_len_typed val = -1) ∧
    (0 ≤ val → val ≤ 126 → ebml_checked_ebml_vint_size_len_typed val = 1) ∧
    (127 ≤ val → val ≤ 16382 → ebml_checked_ebml_vint_size_len_typed val = 2) ∧
    (16383 ≤ val → val ≤ 2097150 → ebml_checked_ebml_vint_size_len_typed val = 3) ∧
    (2097151 ≤ val → val ≤ 268435454 → ebml_checked_ebml_vint_size_len_typed val = 4) ∧
    (268435455 ≤ val → val ≤ 34359738366 → ebml_checked_ebml_vint_size_len_typed val = 5) ∧
    (34359738367 ≤ val → val ≤ 4398046511102 → ebml_checked_ebml_vint_size_len_typed val = 6) ∧
    (4398046511103 ≤ val → val ≤ 562949953421310 → ebml_checked_ebml_vint_size_len_typed val = 7) ∧
    (562949953421311 ≤ val → val ≤ 72057594037927934 → ebml_checked_ebml_vint_size_len_typed val = 8) ∧
    (0 ≤ val → val ≤ 72057594037927934 →
      1 ≤ ebml_checked_ebml_vint_size_len_typed val ∧ ebml_checked_ebml_vint_size_len_typed val ≤ 8) ∧
    ((ebml_checked_ebml_vint_size_len_typed val ≤ 0 ∨
      ebml_checked_check_span_typed (aU8VecLenTyped dst) wp (ebml_checked_ebml_vint_size_len_typed val) = false) →
      ebml_checked_ebml_write_vint_size_typed dst wp val = dst) ∧
    (aU8VecLenTyped (ebml_checked_ebml_write_vint_size_typed dst wp val) = aU8VecLenTyped dst) ∧
    ((j < wp ∨ wp + ebml_checked_ebml_vint_size_len_typed val ≤ j) →
      ebml_checked_get_u8_typed (ebml_checked_ebml_write_vint_size_typed dst wp val) j =
        ebml_checked_get_u8_typed dst j) ∧
    (aU8VecLenTyped (ebml_checked_put_be32_typed dst wp v) = aU8VecLenTyped dst ∧
     aU8VecLenTyped (ebml_checked_put_be16_typed dst wp v) = aU8VecLenTyped dst) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, write_vint_size_len_eq dst wp val,
          fun h => write_vint_size_outside dst wp val j h,
          ⟨put_be32_len dst wp v, put_be16_len dst wp v⟩⟩
  · intro h; unfold ebml_checked_ebml_vint_size_len_typed
    rcases h with h1 | h2
    · simp only [h1, ↓reduceDIte]
    · simp only [show ¬ (val < 0) by omega, show ¬ (val ≤ 126) by omega, show ¬ (val ≤ 16382) by omega,
                 show ¬ (val ≤ 2097150) by omega, show ¬ (val ≤ 268435454) by omega,
                 show ¬ (val ≤ 34359738366) by omega, show ¬ (val ≤ 4398046511102) by omega,
                 show ¬ (val ≤ 562949953421310) by omega, show ¬ (val ≤ 72057594037927934) by omega,
                 ↓reduceDIte]
  · intro h0 h1; unfold ebml_checked_ebml_vint_size_len_typed
    simp only [show ¬ (val < 0) by omega, h1, ↓reduceDIte]
  · intro h0 h1; unfold ebml_checked_ebml_vint_size_len_typed
    simp only [show ¬ (val < 0) by omega, show ¬ (val ≤ 126) by omega, h1, ↓reduceDIte]
  · intro h0 h1; unfold ebml_checked_ebml_vint_size_len_typed
    simp only [show ¬ (val < 0) by omega, show ¬ (val ≤ 126) by omega,
               show ¬ (val ≤ 16382) by omega, h1, ↓reduceDIte]
  · intro h0 h1; unfold ebml_checked_ebml_vint_size_len_typed
    simp only [show ¬ (val < 0) by omega, show ¬ (val ≤ 126) by omega,
               show ¬ (val ≤ 16382) by omega, show ¬ (val ≤ 2097150) by omega, h1, ↓reduceDIte]
  · intro h0 h1; unfold ebml_checked_ebml_vint_size_len_typed
    simp only [show ¬ (val < 0) by omega, show ¬ (val ≤ 126) by omega,
               show ¬ (val ≤ 16382) by omega, show ¬ (val ≤ 2097150) by omega,
               show ¬ (val ≤ 268435454) by omega, h1, ↓reduceDIte]
  · intro h0 h1; unfold ebml_checked_ebml_vint_size_len_typed
    simp only [show ¬ (val < 0) by omega, show ¬ (val ≤ 126) by omega,
               show ¬ (val ≤ 16382) by omega, show ¬ (val ≤ 2097150) by omega,
               show ¬ (val ≤ 268435454) by omega, show ¬ (val ≤ 34359738366) by omega, h1, ↓reduceDIte]
  · intro h0 h1; unfold ebml_checked_ebml_vint_size_len_typed
    simp only [show ¬ (val < 0) by omega, show ¬ (val ≤ 126) by omega,
               show ¬ (val ≤ 16382) by omega, show ¬ (val ≤ 2097150) by omega,
               show ¬ (val ≤ 268435454) by omega, show ¬ (val ≤ 34359738366) by omega,
               show ¬ (val ≤ 4398046511102) by omega, h1, ↓reduceDIte]
  · intro h0 h1; unfold ebml_checked_ebml_vint_size_len_typed
    simp only [show ¬ (val < 0) by omega, show ¬ (val ≤ 126) by omega,
               show ¬ (val ≤ 16382) by omega, show ¬ (val ≤ 2097150) by omega,
               show ¬ (val ≤ 268435454) by omega, show ¬ (val ≤ 34359738366) by omega,
               show ¬ (val ≤ 4398046511102) by omega, show ¬ (val ≤ 562949953421310) by omega,
               h1, ↓reduceDIte]
  · intro h0 h1; unfold ebml_checked_ebml_vint_size_len_typed
    repeat (first | omega | split)
  · intro hbad; unfold ebml_checked_ebml_write_vint_size_typed; dsimp only
    rcases hbad with h1 | h2
    · simp only [h1, ↓reduceDIte]
    · split
      · rfl
      · simp only [h2, Bool.not_false, ↓reduceDIte]

/-- 22. Universal encoder size/check (`ebml-encode-webm-single-block-size`,
    `ebml-encode-webm-single-block-check`) and error-untouched `dst` invariant
    (`ebml-encode-webm-single-block-into` returns `dst` identically on `-1` or `-12`). A frame that fits, an exact fit
    included, reports its size. -/
theorem ebml_encode_webm_single_block_size_check_and_untouched_universal
    (dst pay : List Int) (wp dk ck pay_off pay_len : Int) :
    (((dk ≠ 1 ∧ dk ≠ 2) ∨ (ck ≠ 1 ∧ ck ≠ 2) ∨ pay_len < 0 ∨ pay_len > 67108864) →
      ebml_checked_ebml_encode_webm_single_block_size_typed dk ck pay_len = -1) ∧
    ((dk = 1 ∨ dk = 2) → (ck = 1 ∨ ck = 2) → 0 ≤ pay_len → pay_len ≤ 67108864 →
      0 < ebml_checked_ebml_encode_webm_single_block_size_typed dk ck pay_len) ∧
    (ebml_checked_ebml_encode_webm_single_block_check_typed
        (aU8VecLenTyped dst) wp dk ck (aU8VecLenTyped pay) pay_off pay_len < 0 →
      ebml_checked_ebml_encode_webm_single_block_into_typed dst wp dk ck pay pay_off pay_len = dst) ∧
    (0 ≤ ebml_checked_ebml_encode_webm_single_block_size_typed dk ck pay_len →
      0 ≤ aU8VecLenTyped dst → 0 ≤ wp → wp ≤ aU8VecLenTyped dst →
      ebml_checked_check_span_typed (aU8VecLenTyped pay) pay_off pay_len = true →
      ebml_checked_ebml_encode_webm_single_block_size_typed dk ck pay_len > aU8VecLenTyped dst - wp →
      ebml_checked_ebml_encode_webm_single_block_check_typed
        (aU8VecLenTyped dst) wp dk ck (aU8VecLenTyped pay) pay_off pay_len = -12 ∧
      ebml_checked_ebml_encode_webm_single_block_into_typed dst wp dk ck pay pay_off pay_len = dst) ∧
    (0 ≤ ebml_checked_ebml_encode_webm_single_block_size_typed dk ck pay_len →
      0 ≤ aU8VecLenTyped dst → 0 ≤ wp → wp ≤ aU8VecLenTyped dst →
      ebml_checked_check_span_typed (aU8VecLenTyped pay) pay_off pay_len = true →
      ebml_checked_ebml_encode_webm_single_block_size_typed dk ck pay_len ≤ aU8VecLenTyped dst - wp →
      ebml_checked_ebml_encode_webm_single_block_check_typed
        (aU8VecLenTyped dst) wp dk ck (aU8VecLenTyped pay) pay_off pay_len =
        ebml_checked_ebml_encode_webm_single_block_size_typed dk ck pay_len) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hbad; unfold ebml_checked_ebml_encode_webm_single_block_size_typed
    split
    · rfl
    · rename_i hnot; exfalso
      rcases hbad with ⟨h1, h2⟩ | ⟨h1, h2⟩ | h3 | h4
      · exact hnot (by simp only [Bool.or_eq_true, Bool.and_eq_true, Bool.not_eq_true',
                                  decide_eq_false_iff_not]; exact Or.inl (Or.inl (Or.inl ⟨h1, h2⟩)))
      · exact hnot (by simp only [Bool.or_eq_true, Bool.and_eq_true, Bool.not_eq_true',
                                  decide_eq_false_iff_not]; exact Or.inl (Or.inl (Or.inr ⟨h1, h2⟩)))
      · exact hnot (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inl (Or.inr h3))
      · exact hnot (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inr h4)
  · intro hdk hck h0 hmax
    unfold ebml_checked_ebml_encode_webm_single_block_size_typed
    have hnot : (((((!(decide (dk = 1))) && (!(decide (dk = 2)))) ||
                  ((!(decide (ck = 1))) && (!(decide (ck = 2))))) ||
                 (decide (pay_len < 0))) || (decide (pay_len > 67108864))) = false := by
      simp only [Bool.or_eq_false_iff, Bool.and_eq_false_iff, Bool.not_eq_false',
                 decide_eq_true_eq, decide_eq_false_iff_not]
      exact ⟨⟨⟨hdk, hck⟩, by omega⟩, by omega⟩
    simp only [hnot, Bool.false_eq_true, ↓reduceDIte]
    have h1 : 1 ≤ ebml_checked_ebml_vint_size_len_typed (4 + pay_len) :=
      ((ebml_vint_size_len_and_write_vint_universal dst wp (4 + pay_len) 0 0).2.2.2.2.2.2.2.2.2.1 (by omega) (by omega)).1
    have h1u : ebml_checked_ebml_vint_size_len_typed (4 + pay_len) ≤ 8 :=
      ((ebml_vint_size_len_and_write_vint_universal dst wp (4 + pay_len) 0 0).2.2.2.2.2.2.2.2.2.1 (by omega) (by omega)).2
    have h2 : 1 ≤ ebml_checked_ebml_vint_size_len_typed (4 + ebml_checked_ebml_vint_size_len_typed (4 + pay_len) + (4 + pay_len)) :=
      ((ebml_vint_size_len_and_write_vint_universal dst wp _ 0 0).2.2.2.2.2.2.2.2.2.1 (by omega) (by omega)).1
    have h2u : ebml_checked_ebml_vint_size_len_typed (4 + ebml_checked_ebml_vint_size_len_typed (4 + pay_len) + (4 + pay_len)) ≤ 8 :=
      ((ebml_vint_size_len_and_write_vint_universal dst wp _ 0 0).2.2.2.2.2.2.2.2.2.1 (by omega) (by omega)).2
    have h3_32 : 1 ≤ ebml_checked_ebml_vint_size_len_typed
        (32 + 32 + ebml_checked_ebml_vint_size_len_typed (4 + ebml_checked_ebml_vint_size_len_typed (4 + pay_len) + (4 + pay_len)) +
         (4 + ebml_checked_ebml_vint_size_len_typed (4 + pay_len) + (4 + pay_len))) :=
      ((ebml_vint_size_len_and_write_vint_universal dst wp _ 0 0).2.2.2.2.2.2.2.2.2.1 (by omega) (by omega)).1
    have h3_75 : 1 ≤ ebml_checked_ebml_vint_size_len_typed
        (32 + 75 + ebml_checked_ebml_vint_size_len_typed (4 + ebml_checked_ebml_vint_size_len_typed (4 + pay_len) + (4 + pay_len)) +
         (4 + ebml_checked_ebml_vint_size_len_typed (4 + pay_len) + (4 + pay_len))) :=
      ((ebml_vint_size_len_and_write_vint_universal dst wp _ 0 0).2.2.2.2.2.2.2.2.2.1 (by omega) (by omega)).1
    rcases hdk with rfl | rfl <;> rcases hck with rfl | rfl <;>
      (simp only [Int.reduceEq, ↓reduceDIte]; omega)
  · intro hneg; unfold ebml_checked_ebml_encode_webm_single_block_into_typed
    simp only [hneg, ↓reduceDIte]
  · intro hneed hdl hwp0 hwp1 hsp hsmall
    have hchk : ebml_checked_ebml_encode_webm_single_block_check_typed
        (aU8VecLenTyped dst) wp dk ck (aU8VecLenTyped pay) pay_off pay_len = -12 := by
      unfold ebml_checked_ebml_encode_webm_single_block_check_typed
      dsimp only
      simp only [show ¬ (ebml_checked_ebml_encode_webm_single_block_size_typed dk ck pay_len < 0) by omega,
                 show ¬ (aU8VecLenTyped dst < 0) by omega, show ¬ (wp < 0) by omega,
                 show ¬ (wp > aU8VecLenTyped dst) by omega, hsp, Bool.not_true, Bool.false_eq_true,
                 hsmall, ↓reduceDIte]
    refine ⟨hchk, ?_⟩
    unfold ebml_checked_ebml_encode_webm_single_block_into_typed
    simp only [hchk, show (-12 : Int) < 0 by omega, ↓reduceDIte]
  · intro hneed hdl hwp0 hwp1 hsp hfit
    unfold ebml_checked_ebml_encode_webm_single_block_check_typed
    dsimp only
    simp only [show ¬ (ebml_checked_ebml_encode_webm_single_block_size_typed dk ck pay_len < 0) by omega,
               show ¬ (aU8VecLenTyped dst < 0) by omega, show ¬ (wp < 0) by omega,
               show ¬ (wp > aU8VecLenTyped dst) by omega, hsp, Bool.not_true, Bool.false_eq_true,
               show ¬ (ebml_checked_ebml_encode_webm_single_block_size_typed dk ck pay_len >
                 aU8VecLenTyped dst - wp) by omega, ↓reduceDIte]

private theorem copy_u8_loop_inside_eq (dst src : List Int) (doff soff idx n rem j p : Int)
    (hrem : rem ≥ 0) (hd0 : 0 ≤ doff) (hdn : doff + n ≤ aU8VecLenTyped dst)
    (hi0 : 0 ≤ idx) (hj : idx ≤ j) (hjn : j < n) (hrm : n - idx ≤ rem) (heq : p = doff + j) :
    ebml_checked_get_u8_typed (ebml_checked_copy_u8_loop_typed dst doff src soff idx n rem hrem) p =
      ebml_checked_get_u8_typed src (soff + j) := by
  rw [heq]; exact copy_u8_loop_inside dst doff src soff idx n rem j hrem hd0 hdn hi0 hj hjn hrm

/-- 23. Universal canonical WebM/Matroska single-block encoder (`ebml-encode-webm-single-block-into`)
    framing, canary preservation at arbitrary non-zero `wp`, AND exact byte-for-byte payload identity
    `out[wp + (need - pay_len) + i] = pay[pay_off + i]` at arbitrary non-zero `pay_off` and `wp`! -/
theorem ebml_encode_webm_single_block_payload_and_canary_universal
    (dst pay : List Int) (wp dk ck pay_off pay_len : Int)
    (hdk : dk = 1 ∨ dk = 2) (hck : ck = 1 ∨ ck = 2)
    (hp0 : 0 ≤ pay_len) (hpmax : pay_len ≤ 67108864)
    (hwp0 : 0 ≤ wp)
    (hspan : ebml_checked_check_span_typed (aU8VecLenTyped pay) pay_off pay_len = true)
    (hfit : ebml_checked_ebml_encode_webm_single_block_size_typed dk ck pay_len ≤ aU8VecLenTyped dst - wp) :
    let need := ebml_checked_ebml_encode_webm_single_block_size_typed dk ck pay_len
    let out := ebml_checked_ebml_encode_webm_single_block_into_typed dst wp dk ck pay pay_off pay_len
    aU8VecLenTyped out = aU8VecLenTyped dst ∧
    (∀ j : Int, (j < wp ∨ wp + need ≤ j) →
      ebml_checked_get_u8_typed out j = ebml_checked_get_u8_typed dst j) ∧
    (∀ i : Int, 0 ≤ i → i < pay_len →
      ebml_checked_get_u8_typed out (wp + (need - pay_len) + i) =
        ebml_checked_get_u8_typed pay (pay_off + i)) := by
  have hdl := u8Len_nonneg dst
  have hneed_pos : 0 < ebml_checked_ebml_encode_webm_single_block_size_typed dk ck pay_len :=
    (ebml_encode_webm_single_block_size_check_and_untouched_universal dst pay wp dk ck pay_off pay_len).2.1
      hdk hck hp0 hpmax
  have hchk_eq : ebml_checked_ebml_encode_webm_single_block_check_typed
      (aU8VecLenTyped dst) wp dk ck (aU8VecLenTyped pay) pay_off pay_len =
      ebml_checked_ebml_encode_webm_single_block_size_typed dk ck pay_len := by
    unfold ebml_checked_ebml_encode_webm_single_block_check_typed; dsimp only
    rw [hspan]
    simp only [show ¬ (ebml_checked_ebml_encode_webm_single_block_size_typed dk ck pay_len < 0) by omega,
               show ¬ (aU8VecLenTyped dst < 0) by omega, show ¬ (wp < 0) by omega,
               show ¬ (wp > aU8VecLenTyped dst) by omega, Bool.not_true, Bool.false_eq_true,
               show ¬ (ebml_checked_ebml_encode_webm_single_block_size_typed dk ck pay_len > aU8VecLenTyped dst - wp) by omega,
               ↓reduceDIte]
  have hchk_nn : ¬ (ebml_checked_ebml_encode_webm_single_block_check_typed
      (aU8VecLenTyped dst) wp dk ck (aU8VecLenTyped pay) pay_off pay_len < 0) := by
    rw [hchk_eq]; omega
  have hsb_w : 1 ≤ ebml_checked_ebml_vint_size_len_typed (4 + pay_len) ∧
      ebml_checked_ebml_vint_size_len_typed (4 + pay_len) ≤ 8 :=
    (ebml_vint_size_len_and_write_vint_universal dst wp (4 + pay_len) 0 0).2.2.2.2.2.2.2.2.2.1 (by omega) (by omega)
  have hcl_w : 1 ≤ ebml_checked_ebml_vint_size_len_typed
        (4 + ebml_checked_ebml_vint_size_len_typed (4 + pay_len) + (4 + pay_len)) ∧
      ebml_checked_ebml_vint_size_len_typed
        (4 + ebml_checked_ebml_vint_size_len_typed (4 + pay_len) + (4 + pay_len)) ≤ 8 :=
    (ebml_vint_size_len_and_write_vint_universal dst wp _ 0 0).2.2.2.2.2.2.2.2.2.1 (by omega) (by omega)
  have hseg_w : ∀ t : Int, (t = 32 ∨ t = 75) →
      1 ≤ ebml_checked_ebml_vint_size_len_typed
        (32 + t + ebml_checked_ebml_vint_size_len_typed (4 + ebml_checked_ebml_vint_size_len_typed (4 + pay_len) + (4 + pay_len)) +
         (4 + ebml_checked_ebml_vint_size_len_typed (4 + pay_len) + (4 + pay_len))) ∧
      ebml_checked_ebml_vint_size_len_typed
        (32 + t + ebml_checked_ebml_vint_size_len_typed (4 + ebml_checked_ebml_vint_size_len_typed (4 + pay_len) + (4 + pay_len)) +
         (4 + ebml_checked_ebml_vint_size_len_typed (4 + pay_len) + (4 + pay_len))) ≤ 8 := fun t ht =>
    (ebml_vint_size_len_and_write_vint_universal dst wp _ 0 0).2.2.2.2.2.2.2.2.2.1 (by omega) (by omega)
  have hseg_w32 := hseg_w 32 (Or.inl rfl)
  have hseg_w75 := hseg_w 75 (Or.inr rfl)
  rcases hdk with rfl | rfl <;> rcases hck with rfl | rfl
  all_goals
    dsimp only
    refine ⟨?_, ?_, ?_⟩
    · unfold ebml_checked_ebml_encode_webm_single_block_into_typed
      simp only [hchk_nn, ↓reduceDIte]
      rw [copy_u8_loop_len, put_be32_len, write_vint_size_len_eq, put_u8_len, put_u8_len,
          put_u8_len, put_u8_len, write_vint_size_len_eq, put_be32_len, write_info_tracks_len,
          write_vint_size_len_eq, put_be32_len, write_ebml_header_len]
    · intro j hout
      unfold ebml_checked_ebml_encode_webm_single_block_into_typed
      simp only [hchk_nn, Int.reduceEq, ↓reduceDIte]
      unfold ebml_checked_ebml_encode_webm_single_block_size_typed at hout
      simp only [Int.reduceEq, decide_true, decide_false, Bool.not_true, Bool.not_false,
                 Bool.false_and, Bool.and_false, Bool.or_false, Bool.false_or,
                 show decide (pay_len < 0) = false by simp only [decide_eq_false_iff_not]; omega,
                 show decide (pay_len > 67108864) = false by simp only [decide_eq_false_iff_not]; omega,
                 Bool.false_eq_true, ↓reduceDIte] at hout
      rw [copy_u8_loop_outside _ _ _ _ _ _ _ _ _ (by omega),
          put_be32_outside _ _ _ _ (by omega),
          write_vint_size_outside _ _ _ _ (by omega),
          get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
          get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
          write_vint_size_outside _ _ _ _ (by omega),
          put_be32_outside _ _ _ _ (by omega),
          write_info_tracks_outside _ _ _ _ (by simp only [Int.reduceEq, ↓reduceIte]; omega),
          write_vint_size_outside _ _ _ _ (by omega),
          put_be32_outside _ _ _ _ (by omega),
          write_ebml_header_outside _ _ _ _ (by simp only [Int.reduceEq, ↓reduceIte]; omega)]
    · intro i hi0 hilt
      unfold ebml_checked_ebml_encode_webm_single_block_into_typed
      simp only [hchk_nn, Int.reduceEq, ↓reduceDIte]
      unfold ebml_checked_ebml_encode_webm_single_block_size_typed at hfit ⊢
      simp only [Int.reduceEq, decide_true, decide_false, Bool.not_true, Bool.not_false,
                 Bool.false_and, Bool.and_false, Bool.or_false, Bool.false_or,
                 show decide (pay_len < 0) = false by simp only [decide_eq_false_iff_not]; omega,
                 show decide (pay_len > 67108864) = false by simp only [decide_eq_false_iff_not]; omega,
                 Bool.false_eq_true, ↓reduceDIte] at hfit ⊢
      rw [copy_u8_loop_inside_eq _ _ _ _ _ _ _ i _ _
            (by omega)
            (by rw [put_be32_len, write_vint_size_len_eq, put_u8_len, put_u8_len, put_u8_len, put_u8_len,
                    write_vint_size_len_eq, put_be32_len, write_info_tracks_len, write_vint_size_len_eq,
                    put_be32_len, write_ebml_header_len]; omega)
            (by omega) hi0 hilt
            (by simp only [show ¬ (pay_len < 0) by omega, ↓reduceDIte]; omega)
            (by omega)]

/-- 24. Universal diagnostic strings (`ebml-err-msg` for all 13 codes `0, -1..-12` + fallback)
    and top-level convenience wrappers (`ebml-validate`, `ebml-valid?`). -/
theorem ebml_err_msg_and_wrappers_universal
    (rc : Int) (buf : List Int) (pos end_v flags max_e max_t max_d max_bb : Int) :
    (ebml_checked_ebml_err_msg_typed 0 ≠ ebml_checked_ebml_err_msg_typed (-1) ∧
     ebml_checked_ebml_err_msg_typed (-1) ≠ ebml_checked_ebml_err_msg_typed (-2) ∧
     ebml_checked_ebml_err_msg_typed (-2) ≠ ebml_checked_ebml_err_msg_typed (-3) ∧
     ebml_checked_ebml_err_msg_typed (-3) ≠ ebml_checked_ebml_err_msg_typed (-4) ∧
     ebml_checked_ebml_err_msg_typed (-4) ≠ ebml_checked_ebml_err_msg_typed (-5) ∧
     ebml_checked_ebml_err_msg_typed (-5) ≠ ebml_checked_ebml_err_msg_typed (-6) ∧
     ebml_checked_ebml_err_msg_typed (-6) ≠ ebml_checked_ebml_err_msg_typed (-7) ∧
     ebml_checked_ebml_err_msg_typed (-7) ≠ ebml_checked_ebml_err_msg_typed (-8) ∧
     ebml_checked_ebml_err_msg_typed (-8) ≠ ebml_checked_ebml_err_msg_typed (-9) ∧
     ebml_checked_ebml_err_msg_typed (-9) ≠ ebml_checked_ebml_err_msg_typed (-10) ∧
     ebml_checked_ebml_err_msg_typed (-10) ≠ ebml_checked_ebml_err_msg_typed (-11) ∧
     ebml_checked_ebml_err_msg_typed (-11) ≠ ebml_checked_ebml_err_msg_typed (-12) ∧
     ebml_checked_ebml_err_msg_typed (-12) ≠ ebml_checked_ebml_err_msg_typed (-99)) ∧
    ((rc > 0 ∨ rc < -12) → ebml_checked_ebml_err_msg_typed rc = ebml_checked_ebml_err_msg_typed (-99)) ∧
    (ebml_checked_ebml_validate_typed buf pos end_v flags max_e max_t max_d max_bb =
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_ebml_validate_into_typed buf pos end_v flags max_e max_t max_d max_bb
          ebml_checked_ebml_meta_new_typed)) ∧
    (ebml_checked_ebml_valid_p_typed buf pos end_v flags max_e max_t max_d max_bb =
      decide (ebml_checked_ebml_validate_typed buf pos end_v flags max_e max_t max_d max_bb = 0)) := by
  refine ⟨by decide, ?_, rfl, rfl⟩
  intro h; unfold ebml_checked_ebml_err_msg_typed
  simp only [show ¬ (rc = 0) by omega, show ¬ (rc = -1) by omega, show ¬ (rc = -2) by omega,
             show ¬ (rc = -3) by omega, show ¬ (rc = -4) by omega, show ¬ (rc = -5) by omega,
             show ¬ (rc = -6) by omega, show ¬ (rc = -7) by omega, show ¬ (rc = -8) by omega,
             show ¬ (rc = -9) by omega, show ¬ (rc = -10) by omega, show ¬ (rc = -11) by omega,
             show ¬ (rc = -12) by omega, Int.reduceEq, ↓reduceDIte]

/-! ## Section 7: Concrete End-to-End Witnesses (Theorems 25-27) -/

private def witnessDst176CanaryBuf : List Int :=
  List.replicate 176 170

private def witnessPay5Buf : List Int :=
  [10, 65, 66, 67, 20]

private def witnessWebmHdrOnlyBuf : List Int :=
  [26, 69, 223, 163, 135, 66, 130, 132, 119, 101, 98, 109]

private def witnessMkvHdrOnlyBuf : List Int :=
  [26, 69, 223, 163, 139, 66, 130, 136, 109, 97, 116, 114, 111, 115, 107, 97]

private def witnessWebmTrailBuf : List Int :=
  [26, 69, 223, 163, 135, 66, 130, 132, 119, 101, 98, 109, 24, 83, 128, 103, 128, 0]

private theorem header_webm_step (b : List Int)
    (hid : ebml_checked_ebml_read_vint_id_at_typed b 5 12 = 136210)
    (hsz : ebml_checked_read_size_packed_typed b 7 12 8 = 65)
    (hdt : ebml_checked_classify_doctype_typed b 8 4 = 1) :
    ebml_checked_scan_ebml_header_loop_typed b 5 12 64 8 0 0 1 1 1 8 1
      ebml_checked_ebml_meta_new_typed 7 (by omega) =
    ebml_checked_meta_write_typed ebml_checked_ebml_meta_new_typed 0 1 1 1 8 12 0 0 0 2 := by
  rw [ebml_checked_scan_ebml_header_loop_typed]
  rw [dite_eq_right (show ¬ ((5 : Int) ≥ 12) by omega),
      dite_eq_right (show ¬ ((7 : Int) ≤ 0) by omega),
      dite_eq_right (show ¬ (((decide ((8 : Int) < 2)) || (decide ((1 : Int) ≥ 64))) = true) by decide),
      hid, dite_eq_right (show ¬ ((136210 : Int) < 0) by omega)]
  have h1 : ebml_checked_div_pos_typed 136210 8 = 17026 := by decide
  have h2 : (5 + aFxAndInt 136210 7 : Int) = 7 := by decide
  rw [h1, h2]; dsimp only
  rw [hsz, dite_eq_right (show ¬ ((65 : Int) < -100) by omega),
      dite_eq_right (show ¬ ((65 : Int) < 0) by omega)]
  have h3 : (7 + aFxAndInt 65 15 : Int) = 8 := by decide
  have h4 : ebml_checked_div_pos_typed 65 16 = 4 := by decide
  rw [h3, h4]
  rw [dite_eq_right (show ¬ ((4 : Int) > 12 - 8) by omega)]
  have h5 : (if _h : (17026 : Int) = 17026 then ebml_checked_classify_doctype_typed b 8 4 else 0) = 1 := by
    rw [dite_eq_left rfl]; exact hdt
  have h6 : (if _h : ((((((decide ((17026 : Int) = 17030)) || (decide ((17026 : Int) = 17143))) ||
                          (decide ((17026 : Int) = 17138))) || (decide ((17026 : Int) = 17139))) ||
                        (decide ((17026 : Int) = 17031))) || (decide ((17026 : Int) = 17029))) = true then
               ebml_checked_read_ebml_uint_def_typed b 8 4 (ebml_checked_hdr_child_default_typed 17026) else 0) = 0 := by
    rw [dite_eq_right (by decide)]
  rw [h5, h6]
  have h7 : ebml_checked_hdr_child_bit_typed 17026 = 16 := by decide
  rw [h7]
  rw [dite_eq_right (show ¬ ((if _h : (if _h : (16 : Int) > 0 then ebml_checked_flag_set_p_typed 0 16 else false) = true then true
                              else ebml_checked_hdr_child_bad_p_typed 17026 0 1 4 1) = true) by decide)]
  rw [ebml_checked_scan_ebml_header_loop_typed]
  rw [dite_eq_left (show (8 + 4 : Int) ≥ 12 by omega)]
  rw [dite_eq_right (show ¬ (((((!(ebml_checked_flag_set_p_typed (aFxOrInt 0 16) 16)) ||
                                (decide ((if _h : (17026 : Int) = 17031 then (0 : Int) else 1) ≤ 0))) ||
                               (decide ((if _h : (17026 : Int) = 17029 then (0 : Int) else 1) ≤ 0))) ||
                              (decide ((if _h : (17026 : Int) = 17029 then (0 : Int) else 1) >
                                       (if _h : (17026 : Int) = 17031 then (0 : Int) else 1)))) = true) by decide)]
  decide

private theorem header_mkv_step (b : List Int)
    (hid : ebml_checked_ebml_read_vint_id_at_typed b 5 16 = 136210)
    (hsz : ebml_checked_read_size_packed_typed b 7 16 8 = 129)
    (hdt : ebml_checked_classify_doctype_typed b 8 8 = 2) :
    ebml_checked_scan_ebml_header_loop_typed b 5 16 64 8 0 0 1 1 1 8 1
      ebml_checked_ebml_meta_new_typed 11 (by omega) =
    ebml_checked_meta_write_typed ebml_checked_ebml_meta_new_typed 0 2 1 1 8 16 0 0 0 2 := by
  rw [ebml_checked_scan_ebml_header_loop_typed]
  rw [dite_eq_right (show ¬ ((5 : Int) ≥ 16) by omega),
      dite_eq_right (show ¬ ((11 : Int) ≤ 0) by omega),
      dite_eq_right (show ¬ (((decide ((8 : Int) < 2)) || (decide ((1 : Int) ≥ 64))) = true) by decide),
      hid, dite_eq_right (show ¬ ((136210 : Int) < 0) by omega)]
  have h1 : ebml_checked_div_pos_typed 136210 8 = 17026 := by decide
  have h2 : (5 + aFxAndInt 136210 7 : Int) = 7 := by decide
  rw [h1, h2]; dsimp only
  rw [hsz, dite_eq_right (show ¬ ((129 : Int) < -100) by omega),
      dite_eq_right (show ¬ ((129 : Int) < 0) by omega)]
  have h3 : (7 + aFxAndInt 129 15 : Int) = 8 := by decide
  have h4 : ebml_checked_div_pos_typed 129 16 = 8 := by decide
  rw [h3, h4]
  rw [dite_eq_right (show ¬ ((8 : Int) > 16 - 8) by omega)]
  have h5 : (if _h : (17026 : Int) = 17026 then ebml_checked_classify_doctype_typed b 8 8 else 0) = 2 := by
    rw [dite_eq_left rfl]; exact hdt
  have h6 : (if _h : ((((((decide ((17026 : Int) = 17030)) || (decide ((17026 : Int) = 17143))) ||
                          (decide ((17026 : Int) = 17138))) || (decide ((17026 : Int) = 17139))) ||
                        (decide ((17026 : Int) = 17031))) || (decide ((17026 : Int) = 17029))) = true then
               ebml_checked_read_ebml_uint_def_typed b 8 8 (ebml_checked_hdr_child_default_typed 17026) else 0) = 0 := by
    rw [dite_eq_right (by decide)]
  rw [h5, h6]
  have h7 : ebml_checked_hdr_child_bit_typed 17026 = 16 := by decide
  rw [h7]
  rw [dite_eq_right (show ¬ ((if _h : (if _h : (16 : Int) > 0 then ebml_checked_flag_set_p_typed 0 16 else false) = true then true
                              else ebml_checked_hdr_child_bad_p_typed 17026 0 2 8 1) = true) by decide)]
  rw [ebml_checked_scan_ebml_header_loop_typed]
  rw [dite_eq_left (show (8 + 8 : Int) ≥ 16 by omega)]
  rw [dite_eq_right (show ¬ (((((!(ebml_checked_flag_set_p_typed (aFxOrInt 0 16) 16)) ||
                                (decide ((if _h : (17026 : Int) = 17031 then (0 : Int) else 1) ≤ 0))) ||
                               (decide ((if _h : (17026 : Int) = 17029 then (0 : Int) else 1) ≤ 0))) ||
                              (decide ((if _h : (17026 : Int) = 17029 then (0 : Int) else 1) >
                                       (if _h : (17026 : Int) = 17031 then (0 : Int) else 1)))) = true) by decide)]
  decide

private theorem write_be_loop_1 (dst : List Int) (wp val : Int) :
    ebml_checked_write_be_loop_typed dst wp val 0 1 (by omega) =
      ebml_checked_put_u8_typed dst wp (aFxAndInt val 255) := by
  rw [ebml_checked_write_be_loop_typed]
  simp only [show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte]
  rw [ebml_checked_write_be_loop_typed]
  simp only [show (1 - 1 : Int) ≤ 0 by omega, Int.add_zero, ↓reduceDIte]

private theorem copy_u8_loop_3 (dst src : List Int) (doff soff : Int) :
    ebml_checked_copy_u8_loop_typed dst doff src soff 0 3 3 (by omega) =
      ebml_checked_put_u8_typed
        (ebml_checked_put_u8_typed
          (ebml_checked_put_u8_typed dst doff (ebml_checked_get_u8_typed src soff))
          (doff + 1) (ebml_checked_get_u8_typed src (soff + 1)))
        (doff + 2) (ebml_checked_get_u8_typed src (soff + 2)) := by
  rw [ebml_checked_copy_u8_loop_typed]
  simp only [show ¬ ((3 : Int) ≤ 0) by omega, show ¬ ((0 : Int) ≥ 3) by omega, ↓reduceDIte]
  rw [ebml_checked_copy_u8_loop_typed]
  simp only [show ¬ ((3 - 1 : Int) ≤ 0) by omega, show ¬ ((0 + 1 : Int) ≥ 3) by omega, ↓reduceDIte]
  rw [ebml_checked_copy_u8_loop_typed]
  simp only [show ¬ ((3 - 1 - 1 : Int) ≤ 0) by omega, show ¬ ((0 + 1 + 1 : Int) ≥ 3) by omega, ↓reduceDIte]
  rw [ebml_checked_copy_u8_loop_typed]
  simp only [show (3 - 1 - 1 - 1 : Int) ≤ 0 by omega, Int.add_zero, ↓reduceDIte]
  rfl

private def witnessOutW : List Int :=
  [170, 170, 26, 69, 223, 163, 159, 66, 134, 129, 1, 66, 247, 129, 1, 66, 242, 129, 4, 66, 243, 129, 8,
   66, 130, 132, 119, 101, 98, 109, 66, 135, 129, 4, 66, 133, 129, 2, 24, 83, 128, 103, 205,
   21, 73, 169, 102, 151, 42, 215, 177, 131, 15, 66, 64, 77, 128, 133, 97, 108, 105, 101, 110,
   87, 65, 133, 97, 108, 105, 101, 110, 22, 84, 174, 107, 155, 174, 153, 215, 129, 1, 115, 197, 129, 1,
   131, 129, 1, 134, 133, 86, 95, 86, 80, 57, 224, 134, 176, 129, 32, 186, 129, 24,
   31, 67, 182, 117, 140, 231, 129, 0, 163, 135, 129, 0, 0, 128, 65, 66, 67] ++
  List.replicate 56 170

private def witnessOutM : List Int :=
  [170, 170, 26, 69, 223, 163, 163, 66, 134, 129, 1, 66, 247, 129, 1, 66, 242, 129, 4, 66, 243, 129, 8,
   66, 130, 136, 109, 97, 116, 114, 111, 115, 107, 97, 66, 135, 129, 4, 66, 133, 129, 2, 24, 83, 128, 103, 248,
   21, 73, 169, 102, 151, 42, 215, 177, 131, 15, 66, 64, 77, 128, 133, 97, 108, 105, 101, 110,
   87, 65, 133, 97, 108, 105, 101, 110, 22, 84, 174, 107, 198, 174, 196, 215, 129, 1, 115, 197, 129, 1,
   131, 129, 2, 134, 134, 65, 95, 79, 80, 85, 83, 86, 170, 131, 99, 46, 160, 86, 187, 132, 4, 196, 180, 0,
   225, 141, 159, 129, 2, 181, 136, 64, 231, 112, 0, 0, 0, 0, 0,
   99, 162, 147, 79, 112, 117, 115, 72, 101, 97, 100, 1, 2, 56, 1, 128, 187, 0, 0, 0, 0, 0,
   31, 67, 182, 117, 140, 231, 129, 0, 163, 135, 129, 0, 0, 128, 65, 66, 67] ++
  List.replicate 9 170

private theorem write_vint_size_1 (dst : List Int) (wp val : Int)
    (h0 : 0 ≤ val) (h1 : val ≤ 126)
    (hsp : ebml_checked_check_span_typed (aU8VecLenTyped dst) wp 1 = true) :
    ebml_checked_ebml_write_vint_size_typed dst wp val =
      ebml_checked_put_u8_typed (ebml_checked_put_u8_typed dst wp (aFxAndInt val 255)) wp
        (aFxOrInt (ebml_checked_get_u8_typed (ebml_checked_put_u8_typed dst wp (aFxAndInt val 255)) wp) 128) := by
  have hw : ebml_checked_ebml_vint_size_len_typed val = 1 :=
    (ebml_vint_size_len_and_write_vint_universal dst wp val 0 0).2.1 h0 h1
  unfold ebml_checked_ebml_write_vint_size_typed; dsimp only
  simp only [hw, show ¬ ((1 : Int) ≤ 0) by omega, hsp, Bool.not_true, Bool.false_eq_true,
             show (1 - 1 : Int) = 0 from rfl, write_be_loop_1,
             show ebml_checked_vint_marker_typed 1 = 128 by decide, ↓reduceDIte]

set_option maxRecDepth 4096 in
private theorem witness_enc_outW :
    ebml_checked_ebml_encode_webm_single_block_into_typed
      witnessDst176CanaryBuf 2 1 1 witnessPay5Buf 1 3 = witnessOutW := by
  unfold ebml_checked_ebml_encode_webm_single_block_into_typed
         ebml_checked_write_ebml_header_typed
  simp only [show ¬ (ebml_checked_ebml_encode_webm_single_block_check_typed
                     (aU8VecLenTyped witnessDst176CanaryBuf) 2 1 1 (aU8VecLenTyped witnessPay5Buf) 1 3 < 0) by decide,
             show ebml_checked_ebml_vint_size_len_typed (4 + 3) = 1 by decide,
             show ebml_checked_ebml_vint_size_len_typed (4 + 1 + (4 + 3)) = 1 by decide,
             Int.reduceEq, show ¬ ((3 : Int) < 0) by omega, ↓reduceDIte]
  rw [write_vint_size_1 _ _ 31 (by omega) (by omega) (by rw [put_be32_len]; decide),
      write_vint_size_1 _ _ (32 + 32 + 1 + (4 + 1 + (4 + 3))) (by omega) (by omega)
        (by rw [put_be32_len, put_be32_len, put_be32_len, put_be32_len, put_u8_len, put_be16_len,
                put_be32_len, put_be32_len, put_be32_len, put_be32_len, put_u8_len, put_u8_len,
                put_be32_len]; decide),
      write_vint_size_1 _ _ (4 + 1 + (4 + 3)) (by omega) (by omega)
        (by rw [put_be32_len, write_info_tracks_len, put_u8_len, put_u8_len, put_be32_len,
                put_be32_len, put_be32_len, put_be32_len, put_u8_len, put_be16_len,
                put_be32_len, put_be32_len, put_be32_len, put_be32_len, put_u8_len, put_u8_len,
                put_be32_len]; decide),
      write_vint_size_1 _ _ (4 + 3) (by omega) (by omega)
        (by rw [put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len,
                put_be32_len, write_info_tracks_len, put_u8_len, put_u8_len, put_be32_len,
                put_be32_len, put_be32_len, put_be32_len, put_u8_len, put_be16_len,
                put_be32_len, put_be32_len, put_be32_len, put_be32_len, put_u8_len, put_u8_len,
                put_be32_len]; decide),
      copy_u8_loop_3]
  decide

set_option maxRecDepth 8192 in
private theorem witness_enc_outM :
    ebml_checked_ebml_encode_webm_single_block_into_typed
      witnessDst176CanaryBuf 2 2 2 witnessPay5Buf 1 3 = witnessOutM := by
  unfold ebml_checked_ebml_encode_webm_single_block_into_typed
         ebml_checked_write_ebml_header_typed
  simp only [show ¬ (ebml_checked_ebml_encode_webm_single_block_check_typed
                     (aU8VecLenTyped witnessDst176CanaryBuf) 2 2 2 (aU8VecLenTyped witnessPay5Buf) 1 3 < 0) by decide,
             show ebml_checked_ebml_vint_size_len_typed (4 + 3) = 1 by decide,
             show ebml_checked_ebml_vint_size_len_typed (4 + 1 + (4 + 3)) = 1 by decide,
             Int.reduceEq, show ¬ ((3 : Int) < 0) by omega, ↓reduceDIte]
  rw [write_vint_size_1 _ _ 35 (by omega) (by omega) (by rw [put_be32_len]; decide),
      write_vint_size_1 _ _ (32 + 75 + 1 + (4 + 1 + (4 + 3))) (by omega) (by omega)
        (by rw [put_be32_len, put_be32_len, put_be32_len, put_be32_len, put_be32_len, put_u8_len,
                put_be16_len, put_be32_len, put_be32_len, put_be32_len, put_be32_len, put_u8_len,
                put_u8_len, put_be32_len]; decide),
      write_vint_size_1 _ _ (4 + 1 + (4 + 3)) (by omega) (by omega)
        (by rw [put_be32_len, write_info_tracks_len, put_u8_len, put_u8_len, put_be32_len,
                put_be32_len, put_be32_len, put_be32_len, put_be32_len, put_u8_len, put_be16_len,
                put_be32_len, put_be32_len, put_be32_len, put_be32_len, put_u8_len, put_u8_len,
                put_be32_len]; decide),
      write_vint_size_1 _ _ (4 + 3) (by omega) (by omega)
        (by rw [put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len,
                put_be32_len, write_info_tracks_len, put_u8_len, put_u8_len, put_be32_len,
                put_be32_len, put_be32_len, put_be32_len, put_be32_len, put_u8_len, put_be16_len,
                put_be32_len, put_be32_len, put_be32_len, put_be32_len, put_u8_len, put_u8_len,
                put_be32_len]; decide),
      copy_u8_loop_3]
  decide

private theorem hdr_step_ok (buf mt res : List Int)
    (cur cur1 hend max_e max_d seen seen1 dk dk1 erv erv1 dtv dtv1 dtrv dtrv1 msl msl1 ec ec1 rem rem1 : Int)
    (hrem : rem ≥ 0) (hrem1 : rem1 ≥ 0)
    (hdt : ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17026 →
      ebml_checked_classify_doctype_typed buf
        (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7 +
         aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7) hend 8) 15)
        (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7) hend 8) 16) = dk1)
    (hstep :
      cur < hend ∧ 0 < rem ∧ 2 ≤ max_d ∧ ec < max_e ∧
      let idr := ebml_checked_ebml_read_vint_id_at_typed buf cur hend
      let id := ebml_checked_div_pos_typed idr 8
      let sp := cur + aFxAndInt idr 7
      let szr := ebml_checked_read_size_packed_typed buf sp hend 8
      let dp := sp + aFxAndInt szr 15
      let sz := ebml_checked_div_pos_typed szr 16
      let v := if id = 17030 ∨ id = 17143 ∨ id = 17138 ∨ id = 17139 ∨ id = 17031 ∨ id = 17029 then
                 ebml_checked_read_ebml_uint_def_typed buf dp sz (ebml_checked_hdr_child_default_typed id) else 0
      let dk' := if id = 17026 then dk1 else dk
      let bit := ebml_checked_hdr_child_bit_typed id
      0 ≤ idr ∧ 0 ≤ szr ∧ sz ≤ hend - dp ∧
      (bit ≤ 0 ∨ ebml_checked_flag_set_p_typed seen bit = false) ∧
      ebml_checked_hdr_child_bad_p_typed id v dk' sz ec = false ∧
      dp + sz = cur1 ∧ aFxOrInt seen bit = seen1 ∧ dk' = dk1 ∧
      (if _h : id = 17143 then v else erv) = erv1 ∧ (if _h : id = 17031 then v else dtv) = dtv1 ∧
      (if _h : id = 17029 then v else dtrv) = dtrv1 ∧ (if _h : id = 17139 then v else msl) = msl1 ∧
      ec + 1 = ec1 ∧ rem - 1 = rem1)
    (hnext : ebml_checked_scan_ebml_header_loop_typed buf cur1 hend max_e max_d seen1 dk1 erv1 dtv1 dtrv1 msl1 ec1 mt rem1 hrem1 = res) :
    ebml_checked_scan_ebml_header_loop_typed buf cur hend max_e max_d seen dk erv dtv dtrv msl ec mt rem hrem = res := by
  rcases hstep with ⟨h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11, h12, h13, h14, h15, h16, h17, h18⟩
  rw [ebml_checked_scan_ebml_header_loop_typed]
  have hc : ((decide (max_d < 2)) || (decide (ec ≥ max_e))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [show ¬ (cur ≥ hend) by omega, show ¬ (rem ≤ 0) by omega, hc, Bool.false_eq_true,
             show ¬ (ebml_checked_ebml_read_vint_id_at_typed buf cur hend < 0) by omega,
             show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7) hend 8 < -100) by omega,
             show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7) hend 8 < 0) by omega,
             show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7) hend 8) 16 >
                     hend - (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7 +
                     aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7) hend 8) 15)) by omega,
             ↓reduceDIte]
  have hdk_eq : (if _h : ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17026 then
                   ebml_checked_classify_doctype_typed buf
                     (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7 +
                      aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7) hend 8) 15)
                     (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7) hend 8) 16)
                 else dk) = dk1 := by
    split
    · rename_i heq; exact hdt heq
    · rename_i hne; simp only [hne, ↓reduceIte] at h12; exact h12
  have hv_eq : (if _h : ((((((decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17030)) ||
                              (decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17143))) ||
                             (decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17138))) ||
                            (decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17139))) ||
                           (decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17031))) ||
                          (decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17029))) = true then
                  ebml_checked_read_ebml_uint_def_typed buf
                    (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7 +
                     aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7) hend 8) 15)
                    (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7) hend 8) 16)
                    (ebml_checked_hdr_child_default_typed (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8))
                else 0) =
               (if ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17030 ∨
                   ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17143 ∨
                   ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17138 ∨
                   ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17139 ∨
                   ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17031 ∨
                   ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17029 then
                  ebml_checked_read_ebml_uint_def_typed buf
                    (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7 +
                     aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7) hend 8) 15)
                    (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7) hend 8) 16)
                    (ebml_checked_hdr_child_default_typed (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8))
                else 0) := by
    have hiff : ((((((decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17030)) ||
                     (decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17143))) ||
                    (decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17138))) ||
                   (decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17139))) ||
                  (decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17031))) ||
                 (decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17029))) = true ↔
                (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17030 ∨
                 ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17143 ∨
                 ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17138 ∨
                 ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17139 ∨
                 ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17031 ∨
                 ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17029) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      constructor
      · intro h; rcases h with (((((h | h) | h) | h) | h) | h) <;> simp only [h, true_or, or_true]
      · intro h; rcases h with h | h | h | h | h | h <;> simp only [h, true_or, or_true]
    split <;> split
    · rfl
    · rename_i ha hb; exact False.elim (hb (hiff.mp ha))
    · rename_i ha hb; exact False.elim (ha (hiff.mpr hb))
    · rfl
  rw [hdk_eq, hv_eq]
  have hbadf : ((if _h : (if _h : ebml_checked_hdr_child_bit_typed (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8) > 0 then
                            ebml_checked_flag_set_p_typed seen (ebml_checked_hdr_child_bit_typed (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8))
                          else false) = true then true else
                 ebml_checked_hdr_child_bad_p_typed (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8)
                   (if ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17030 ∨
                       ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17143 ∨
                       ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17138 ∨
                       ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17139 ∨
                       ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17031 ∨
                       ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8 = 17029 then
                      ebml_checked_read_ebml_uint_def_typed buf
                        (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7 +
                         aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7) hend 8) 15)
                        (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7) hend 8) 16)
                        (ebml_checked_hdr_child_default_typed (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8))
                    else 0)
                   dk1
                   (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 7) hend 8) 16) ec)) = false := by
    have hs1 : (if _h : ebml_checked_hdr_child_bit_typed (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8) > 0 then
                  ebml_checked_flag_set_p_typed seen (ebml_checked_hdr_child_bit_typed (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8))
                else false) = false := by
      rcases h8 with hle | hf
      · simp only [show ¬ (ebml_checked_hdr_child_bit_typed (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur hend) 8) > 0) by omega, ↓reduceDIte]
      · split
        · exact hf
        · rfl
    rw [hs1]; simp only [Bool.false_eq_true, ↓reduceDIte]; rw [← h12]; exact h9
  rw [hbadf]; simp only [Bool.false_eq_true, ↓reduceDIte]
  rw [h10, h11, h13, h14, h15, h16, h17]; simp only [h18]; exact hnext

private theorem info_step_ok (buf mt mt1 res : List Int) (cur cur1 iend msl max_e max_d rem rem1 : Int)
    (seen seen1 : Bool) (hrem : rem ≥ 0) (hrem1 : rem1 ≥ 0)
    (hstep :
      cur < iend ∧ 0 < rem ∧ 3 ≤ max_d ∧ ebml_checked_get_i64_typed mt 9 < max_e ∧
      let idr := ebml_checked_ebml_read_vint_id_at_typed buf cur iend
      let id := ebml_checked_div_pos_typed idr 8
      let sp := cur + aFxAndInt idr 7
      let szr := ebml_checked_read_size_packed_typed buf sp iend msl
      let dp := sp + aFxAndInt szr 15
      let sz := ebml_checked_div_pos_typed szr 16
      0 ≤ idr ∧ 0 ≤ szr ∧ sz ≤ iend - dp ∧
      (id ≠ 2807729 ∨ seen = false) ∧ ebml_checked_info_child_bad_p_typed buf id dp sz = false ∧
      ebml_checked_late_crc_p_typed id cur iend rem = false ∧
      dp + sz = cur1 ∧ (seen || decide (id = 2807729)) = seen1 ∧
      ebml_checked_inc_i64_typed mt 9 = mt1 ∧ rem - 1 = rem1)
    (hnext : ebml_checked_scan_info_loop_typed buf cur1 iend msl max_e max_d seen1 mt1 rem1 hrem1 = res) :
    ebml_checked_scan_info_loop_typed buf cur iend msl max_e max_d seen mt rem hrem = res := by
  rcases hstep with ⟨h1, h2, h3, h4, h5, h6, h7, h8, h9, hcrc, h10, h11, h12, h13⟩
  rw [ebml_checked_scan_info_loop_typed]
  have hc : (if _h : max_d < 3 then true else decide (ebml_checked_get_i64_typed mt 9 ≥ max_e)) = false := by
    simp only [show ¬ (max_d < 3) by omega, decide_eq_false_iff_not, ↓reduceDIte]; omega
  simp only [show ¬ (cur ≥ iend) by omega, show ¬ (rem ≤ 0) by omega, hc, Bool.false_eq_true,
             show ¬ (ebml_checked_ebml_read_vint_id_at_typed buf cur iend < 0) by omega,
             show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur iend) 7) iend msl < -100) by omega,
             show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur iend) 7) iend msl < 0) by omega,
             show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur iend) 7) iend msl) 16 >
                     iend - (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur iend) 7 +
                     aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur iend) 7) iend msl) 15)) by omega,
             ↓reduceDIte]
  have hb : (if _h : ((decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur iend) 8 = 2807729)) && seen) = true then true else
              ebml_checked_info_child_bad_p_typed buf (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur iend) 8)
                (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur iend) 7 +
                 aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur iend) 7) iend msl) 15)
                (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur iend) 7) iend msl) 16)) = false := by
    have hd : ((decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur iend) 8 = 2807729)) && seen) = false := by
      rcases h8 with hne | hs
      · simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; exact Or.inl hne
      · rw [hs]; exact Bool.and_false _
    simp only [hd, Bool.false_eq_true, ↓reduceDIte]; exact h9
  rw [hb, hcrc]; simp only [Bool.false_eq_true, ↓reduceDIte]
  simp only [h10, h11, h12, h13]; exact hnext

private theorem te_step_ok (buf mt mt1 res : List Int)
    (cur cur1 tend msl max_e max_d seen seen1 tn tn1 loff loff1 vval rem rem1 : Int)
    (hrem : rem ≥ 0) (hrem1 : rem1 ≥ 0)
    (hcid : ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 134 →
      (let sp := cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7
       let szr := ebml_checked_read_size_packed_typed buf sp tend msl
       let dp := sp + aFxAndInt szr 15
       let sz := ebml_checked_div_pos_typed szr 16
       (if _h : sz ≤ 0 then -1 else ebml_checked_ascii_str_len_loop_typed buf dp 0 sz sz (by omega)) = vval))
    (hstep :
      cur < tend ∧ 0 < rem ∧ 4 ≤ max_d ∧ ebml_checked_get_i64_typed mt 9 < max_e ∧
      let idr := ebml_checked_ebml_read_vint_id_at_typed buf cur tend
      let id := ebml_checked_div_pos_typed idr 8
      let sp := cur + aFxAndInt idr 7
      let szr := ebml_checked_read_size_packed_typed buf sp tend msl
      let dp := sp + aFxAndInt szr 15
      let sz := ebml_checked_div_pos_typed szr 16
      let v := if id = 29637 ∨ id = 2352003 then (if ebml_checked_bytes_any_nonzero_p_typed buf dp sz then 1 else 0)
               else if id = 134 then vval
               else if id = 156 then ebml_checked_read_ebml_uint_def_typed buf dp sz 1
               else if id = 215 ∨ id = 131 then ebml_checked_read_ebml_uint_typed buf dp sz
               else 0
      0 ≤ idr ∧ 0 ≤ szr ∧ sz ≤ tend - dp ∧
      v = vval ∧
      ebml_checked_te_child_error_typed id seen vval sz (ebml_checked_late_crc_p_typed id cur tend rem) = 0 ∧
      dp + sz = cur1 ∧ aFxOrInt seen (ebml_checked_te_child_bit_typed id) = seen1 ∧
      (if _h : id = 215 then vval else tn) = tn1 ∧
      (if _h : id = 156 then (if _h : vval = 0 then 1 else 0) else loff) = loff1 ∧
      ebml_checked_inc_i64_typed mt 9 = mt1 ∧ rem - 1 = rem1)
    (hnext : ebml_checked_scan_track_entry_loop_typed buf cur1 tend msl max_e max_d seen1 tn1 loff1 mt1 rem1 hrem1 = res) :
    ebml_checked_scan_track_entry_loop_typed buf cur tend msl max_e max_d seen tn loff mt rem hrem = res := by
  rcases hstep with ⟨h1, h2, h3, h4, h5, h6, h7, hvval, h8, h9, h10, h11, h12, h13, h14⟩
  rw [ebml_checked_scan_track_entry_loop_typed]
  have hc : (if _h : max_d < 4 then true else decide (ebml_checked_get_i64_typed mt 9 ≥ max_e)) = false := by
    simp only [show ¬ (max_d < 4) by omega, decide_eq_false_iff_not, ↓reduceDIte]; omega
  rw [dite_eq_right (show ¬ (cur ≥ tend) by omega), dite_eq_right (show ¬ (rem ≤ 0) by omega),
      dite_eq_right (by rw [hc]; decide),
      dite_eq_right (show ¬ (ebml_checked_ebml_read_vint_id_at_typed buf cur tend < 0) by omega),
      dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7) tend msl < -100) by omega),
      dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7) tend msl < 0) by omega),
      dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7) tend msl) 16 >
                             tend - (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7 +
                             aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7) tend msl) 15)) by omega)]
  have hv_eq : (if _h : ((decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 29637)) ||
                         (decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 2352003))) = true then
                  (if _h : ebml_checked_bytes_any_nonzero_p_typed buf
                    (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7 +
                     aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7) tend msl) 15)
                    (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7) tend msl) 16) = true then 1 else 0)
                else if _h : ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 134 then
                  (if _h : ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7) tend msl) 16 ≤ 0 then -1
                   else ebml_checked_ascii_str_len_loop_typed buf
                          (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7 +
                           aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7) tend msl) 15)
                          0
                          (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7) tend msl) 16)
                          (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7) tend msl) 16)
                          (by omega))
                else if _h : ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 156 then
                  ebml_checked_read_ebml_uint_def_typed buf
                    (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7 +
                     aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7) tend msl) 15)
                    (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7) tend msl) 16) 1
                else if _h : ((decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 215)) ||
                              (decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 131))) = true then
                  ebml_checked_read_ebml_uint_typed buf
                    (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7 +
                     aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7) tend msl) 15)
                    (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7) tend msl) 16)
                else 0) = vval := by
    by_cases h29 : ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 29637 ∨
                   ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 2352003
    · have hb29 : ((decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 29637)) ||
                   (decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 2352003))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h29
      simp only [h29, hb29, ↓reduceDIte, ↓reduceIte] at hvval ⊢
      cases hb : ebml_checked_bytes_any_nonzero_p_typed buf
        (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7 +
         aFxAndInt (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7) tend msl) 15)
        (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (cur + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 7) tend msl) 16) <;>
        simp only [hb, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte] at hvval ⊢ <;> exact hvval
    · have hb29f : ¬ (((decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 29637)) ||
                       (decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 2352003))) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h29
      rw [dite_eq_right hb29f]
      simp only [h29, ↓reduceIte] at hvval
      by_cases h134 : ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 134
      · rw [dite_eq_left h134]; exact hcid h134
      · rw [dite_eq_right h134]; simp only [h134, ↓reduceIte] at hvval
        by_cases h156 : ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 156
        · rw [dite_eq_left h156]; simp only [h156, ↓reduceIte] at hvval; exact hvval
        · rw [dite_eq_right h156]; simp only [h156, ↓reduceIte] at hvval
          have hiff : ((decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 215)) ||
                       (decide (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 131))) = true ↔
                      (ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 215 ∨
                       ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 131) := by
            simp only [Bool.or_eq_true, decide_eq_true_eq]
          split
          · rename_i ha; simp only [hiff.mp ha, ↓reduceIte] at hvval; exact hvval
          · rename_i ha; simp only [show ¬(ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 215 ∨
              ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf cur tend) 8 = 131) from
              fun hb => ha (hiff.mpr hb), ↓reduceIte] at hvval; exact hvval
  rw [hv_eq, dite_eq_right (by rw [h8]; decide)]
  rw [h9, h10, h11, h12, h13]; simp only [h14]; exact hnext

set_option maxRecDepth 4096 in
private theorem witness_val_outW :
    ebml_checked_ebml_validate_into_typed witnessOutW 2 120 31 64 4 8 1024 ebml_checked_ebml_meta_new_typed =
      [0, 1, 1, 2, 43, 120, 1, 1, 1, 23] := by
  have hdt : ebml_checked_classify_doctype_typed witnessOutW 26 4 = 1 :=
    (ebml_doctype_and_ascii_printable_universal witnessOutW 26 4).2.2.2.2.2.1
      (Or.inl rfl) (by decide) (by decide) (by decide) (by decide)
  have hhdr : ebml_checked_scan_ebml_header_loop_typed witnessOutW 7 38 64 8 0 0 1 1 1 8 1
                ebml_checked_ebml_meta_new_typed 31 (by omega) =
              [0, 1, 1, 2, 8, 38, 0, 0, 0, 8] := by
    apply hdr_step_ok _ _ _ _ 11 _ _ _ _ 1 _ 0 _ 1 _ 1 _ 1 _ 8 _ 2 _ 30 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    apply hdr_step_ok _ _ _ _ 15 _ _ _ _ 3 _ 0 _ 1 _ 1 _ 1 _ 8 _ 3 _ 29 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    apply hdr_step_ok _ _ _ _ 19 _ _ _ _ 7 _ 0 _ 1 _ 1 _ 1 _ 8 _ 4 _ 28 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    apply hdr_step_ok _ _ _ _ 23 _ _ _ _ 15 _ 0 _ 1 _ 1 _ 1 _ 8 _ 5 _ 27 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    apply hdr_step_ok _ _ _ _ 30 _ _ _ _ 31 _ 1 _ 1 _ 1 _ 1 _ 8 _ 6 _ 26 _ (by omega)
      (fun _ => by
        rw [show (23 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed witnessOutW 23 38) 7 +
                  aFxAndInt (ebml_checked_read_size_packed_typed witnessOutW (23 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed witnessOutW 23 38) 7) 38 8) 15 : Int) = 26 by decide,
            show ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed witnessOutW (23 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed witnessOutW 23 38) 7) 38 8) 16 = 4 by decide]
        exact hdt) (by decide)
    apply hdr_step_ok _ _ _ _ 34 _ _ _ _ 63 _ 1 _ 1 _ 4 _ 1 _ 8 _ 7 _ 25 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    apply hdr_step_ok _ _ _ _ 38 _ _ _ _ 127 _ 1 _ 1 _ 4 _ 2 _ 8 _ 8 _ 24 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    rw [ebml_checked_scan_ebml_header_loop_typed]; decide
  have hinfo : ebml_checked_scan_info_loop_typed witnessOutW 48 71 8 64 8 false
                 [0, 1, 1, 2, 8, 38, 0, 0, 0, 10] 23 (by omega) =
               [0, 1, 1, 2, 8, 38, 0, 0, 0, 13] := by
    apply info_step_ok _ _ [0, 1, 1, 2, 8, 38, 0, 0, 0, 11] _ _ 55 _ _ _ _ _ 22 _ true _ (by omega) (by decide)
    apply info_step_ok _ _ [0, 1, 1, 2, 8, 38, 0, 0, 0, 12] _ _ 63 _ _ _ _ _ 21 _ true _ (by omega) (by decide)
    apply info_step_ok _ _ [0, 1, 1, 2, 8, 38, 0, 0, 0, 13] _ _ 71 _ _ _ _ _ 20 _ true _ (by omega) (by decide)
    rw [ebml_checked_scan_info_loop_typed]; decide
  have hcidW : ebml_checked_ascii_str_len_loop_typed witnessOutW 90 0 5 5 (by omega) = 5 :=
    (ebml_doctype_and_ascii_printable_universal witnessOutW 90 5).2.1 0 5 5 (by omega) (by omega) (by omega) (by omega)
      (fun k hk0 hk5 => by
        have hk : k = 0 ∨ k = 1 ∨ k = 2 ∨ k = 3 ∨ k = 4 := by omega
        rcases hk with rfl | rfl | rfl | rfl | rfl <;> decide)
  have hte : ebml_checked_scan_track_entry_loop_typed witnessOutW 78 103 8 64 8 0 0 0
               [0, 1, 1, 2, 8, 38, 0, 0, 0, 15] 25 (by omega) =
             [0, 1, 1, 2, 0, 1, 0, 0, 0, 20] := by
    apply te_step_ok _ _ [0, 1, 1, 2, 8, 38, 0, 0, 0, 16] _ _ 81 _ _ _ _ _ 1 _ 1 _ 0 1 _ 24 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    apply te_step_ok _ _ [0, 1, 1, 2, 8, 38, 0, 0, 0, 17] _ _ 85 _ _ _ _ _ 9 _ 1 _ 0 1 _ 23 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    apply te_step_ok _ _ [0, 1, 1, 2, 8, 38, 0, 0, 0, 18] _ _ 88 _ _ _ _ _ 11 _ 1 _ 0 1 _ 22 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    apply te_step_ok _ _ [0, 1, 1, 2, 8, 38, 0, 0, 0, 19] _ _ 95 _ _ _ _ _ 15 _ 1 _ 0 5 _ 21 _ (by omega)
      (fun _ => by
        dsimp only
        simp only [show (88 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed witnessOutW 88 103) 7 +
                         aFxAndInt (ebml_checked_read_size_packed_typed witnessOutW (88 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed witnessOutW 88 103) 7) 103 8) 15 : Int) = 90 by decide,
                   show ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed witnessOutW (88 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed witnessOutW 88 103) 7) 103 8) 16 = 5 by decide,
                   show ¬ ((5 : Int) ≤ 0) by omega, ↓reduceDIte]
        exact hcidW) (by decide)
    apply te_step_ok _ _ [0, 1, 1, 2, 8, 38, 0, 0, 0, 20] _ _ 103 _ _ _ _ _ 15 _ 1 _ 0 0 _ 20 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    rw [ebml_checked_scan_track_entry_loop_typed]; decide
  have htrks : ebml_checked_scan_tracks_loop_typed witnessOutW 76 103 8 64 4 8 0 0 0 0 0 0
                 [0, 1, 1, 2, 8, 38, 0, 0, 0, 14] 27 (by omega) =
               [0, 1, 0, 0, 0, 0, 1, 0, 0, 20] := by
    have tk1 : ebml_checked_scan_tracks_loop_typed witnessOutW 103 103 8 64 4 8 1 0 0 0 0 0
                 [0, 1, 0, 0, 0, 0, 1, 0, 0, 20] 26 (by omega) = [0, 1, 0, 0, 0, 0, 1, 0, 0, 20] := by
      rw [ebml_checked_scan_tracks_loop_typed]; decide
    rw [ebml_checked_scan_tracks_loop_typed]
    simp only [show ¬ ((76 : Int) ≥ 103) by omega, show ¬ ((27 : Int) ≤ 0) by omega,
               show (if _h : (8 : Int) < 3 then true else decide (ebml_checked_get_i64_typed [0, 1, 1, 2, 8, 38, 0, 0, 0, 14] 9 ≥ 64)) = false by decide,
               show ebml_checked_ebml_read_vint_id_at_typed witnessOutW 76 103 = 1393 by decide,
               show ebml_checked_div_pos_typed 1393 8 = 174 by decide,
               show (76 + aFxAndInt 1393 7 : Int) = 77 by decide,
               show ebml_checked_read_size_packed_typed witnessOutW 77 103 8 = 401 by decide,
               show (77 + aFxAndInt 401 15 : Int) = 78 by decide,
               show ebml_checked_div_pos_typed 401 16 = 25 by decide,
               show ebml_checked_inc_i64_typed [0, 1, 1, 2, 8, 38, 0, 0, 0, 14] 9 = [0, 1, 1, 2, 8, 38, 0, 0, 0, 15] by decide,
               show ¬ ((1393 : Int) < 0) by omega, show ¬ ((401 : Int) < -100) by omega, show ¬ ((401 : Int) < 0) by omega,
               show ¬ ((25 : Int) > 103 - 78) by omega, show (78 + 25 : Int) = 103 from rfl,
               Bool.false_eq_true, ↓reduceDIte]
    unfold ebml_checked_step_tracks_child_typed
    simp only [show ((decide (ebml_checked_get_i64_typed [0, 1, 1, 2, 8, 38, 0, 0, 0, 15] 6 ≥ 4)) || (decide ((25 : Int) < 0))) = false by decide,
               Bool.false_eq_true, hte,
               show ¬ (ebml_checked_get_i64_typed [0, 1, 1, 2, 0, 1, 0, 0, 0, 20] 0 < 0) by decide,
               show ebml_checked_get_i64_typed [0, 1, 1, 2, 0, 1, 0, 0, 0, 20] 5 = 1 by decide,
               show ebml_checked_get_i64_typed [0, 1, 1, 2, 0, 1, 0, 0, 0, 20] 4 = 0 by decide,
               show ¬ ((1 : Int) > 150) by omega, show (1 : Int) ≤ 50 by omega,
               show aFxShlInt 1 (aFxSubInt 1 1) = 1 by decide,
               show aFxAndInt 0 1 = 0 by decide,
               show ebml_checked_put_tracks_masks_typed (ebml_checked_inc_i64_typed [0, 1, 1, 2, 0, 1, 0, 0, 0, 20] 6) (aFxOrInt 0 1) 0 0 0 0 0 =
                    [0, 1, 0, 0, 0, 0, 1, 0, 0, 20] by decide,
               show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 20] 1 = 1 by decide,
               show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 20] 2 = 0 by decide,
               show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 20] 3 = 0 by decide,
               show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 20] 4 = 0 by decide,
               show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 20] 5 = 0 by decide,
               show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 20] 7 = 0 by decide,
               show ¬ (ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 20] 0 < 0) by decide,
               show ebml_checked_late_crc_p_typed 174 76 103 27 = false by decide,
               show (27 - 1 : Int) = 26 from rfl, Int.reduceEq, decide_true, Bool.not_true, ↓reduceDIte]
    exact tk1
  have hcl : ebml_checked_scan_cluster_loop_typed witnessOutW 108 120 8 64 8 1024 false false true 1 0 0 0 0 0
               [0, 1, 1, 2, 0, 0, 1, 0, 0, 21] 12 (by omega) =
             [0, 1, 1, 2, 0, 120, 1, 0, 1, 23] := by
    have c1 : ebml_checked_scan_cluster_loop_typed witnessOutW 111 120 8 64 8 1024 false true true 1 0 0 0 0 0
                [0, 1, 1, 2, 0, 0, 1, 0, 0, 22] 11 (by omega) = [0, 1, 1, 2, 0, 120, 1, 0, 1, 23] := by
      have c2 : ebml_checked_scan_cluster_loop_typed witnessOutW 120 120 8 64 8 1024 false true true 1 0 0 0 0 0
                  [0, 1, 1, 2, 0, 0, 1, 0, 1, 23] 10 (by omega) = [0, 1, 1, 2, 0, 120, 1, 0, 1, 23] := by
        rw [ebml_checked_scan_cluster_loop_typed]; decide
      rw [ebml_checked_scan_cluster_loop_typed]
      simp only [show ¬ ((111 : Int) ≥ 120) by omega, show ¬ ((11 : Int) ≤ 0) by omega,
                 show ebml_checked_ebml_read_vint_id_at_typed witnessOutW 111 120 = 1305 by decide,
                 show ebml_checked_div_pos_typed 1305 8 = 163 by decide,
                 show (111 + aFxAndInt 1305 7 : Int) = 112 by decide,
                 show (if _h : (8 : Int) < 3 then true else decide (ebml_checked_get_i64_typed [0, 1, 1, 2, 0, 0, 1, 0, 0, 22] 9 ≥ 64)) = false by decide,
                 show ebml_checked_read_size_packed_typed witnessOutW 112 120 8 = 113 by decide,
                 show (112 + aFxAndInt 113 15 : Int) = 113 by decide,
                 show ebml_checked_div_pos_typed 113 16 = 7 by decide,
                 show (113 + 7 : Int) = 120 from rfl,
                 show ebml_checked_inc_i64_typed [0, 1, 1, 2, 0, 0, 1, 0, 0, 22] 9 = [0, 1, 1, 2, 0, 0, 1, 0, 0, 23] by decide,
                 show ebml_checked_validate_block_payload_typed witnessOutW 113 120 1024 true true 1 0 0 0 0 0 = 0 by decide,
                 show ebml_checked_inc_i64_typed [0, 1, 1, 2, 0, 0, 1, 0, 0, 23] 8 = [0, 1, 1, 2, 0, 0, 1, 0, 1, 23] by decide,
                 show ¬ ((1305 : Int) < 0) by omega, show ¬ ((113 : Int) < -100) by omega, show ¬ ((113 : Int) < 0) by omega,
                 show ¬ ((7 : Int) > 120 - 113) by omega, show ¬ ((0 : Int) < 0) by omega,
                 show (11 - 1 : Int) = 10 from rfl, Bool.false_eq_true, ↓reduceDIte]
      exact c2
    rw [ebml_checked_scan_cluster_loop_typed]
    simp only [show ¬ ((108 : Int) ≥ 120) by omega, show ¬ ((12 : Int) ≤ 0) by omega,
               show ebml_checked_ebml_read_vint_id_at_typed witnessOutW 108 120 = 1849 by decide,
               show ebml_checked_div_pos_typed 1849 8 = 231 by decide,
               show (108 + aFxAndInt 1849 7 : Int) = 109 by decide,
               show (if _h : (8 : Int) < 3 then true else decide (ebml_checked_get_i64_typed [0, 1, 1, 2, 0, 0, 1, 0, 0, 21] 9 ≥ 64)) = false by decide,
               show ebml_checked_read_size_packed_typed witnessOutW 109 120 8 = 17 by decide,
               show (109 + aFxAndInt 17 15 : Int) = 110 by decide,
               show ebml_checked_div_pos_typed 17 16 = 1 by decide,
               show (110 + 1 : Int) = 111 from rfl,
               show ebml_checked_inc_i64_typed [0, 1, 1, 2, 0, 0, 1, 0, 0, 21] 9 = [0, 1, 1, 2, 0, 0, 1, 0, 0, 22] by decide,
               show ¬ ((1849 : Int) < 0) by omega, show ¬ ((17 : Int) < -100) by omega, show ¬ ((17 : Int) < 0) by omega,
               show ¬ ((1 : Int) > 120 - 110) by omega, show ¬ ((1 : Int) > 8) by omega, show (12 - 1 : Int) = 11 from rfl,
               Int.reduceEq, decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
    exact c1
  have hseg : ebml_checked_scan_segment_loop_typed witnessOutW 43 43 120 120 31 8 64 4 8 1024 0 0 0 0 0 0 0 false
                [0, 1, 1, 2, 8, 38, 0, 0, 0, 9] 77 (by omega) =
              [0, 1, 1, 2, 43, 120, 1, 1, 1, 23] := by
    have g1 : ebml_checked_scan_segment_loop_typed witnessOutW 71 43 120 120 31 8 64 4 8 1024 0 0 0 0 0 0 1 false
                [0, 1, 1, 2, 8, 38, 0, 0, 0, 13] 76 (by omega) = [0, 1, 1, 2, 43, 120, 1, 1, 1, 23] := by
      have g2 : ebml_checked_scan_segment_loop_typed witnessOutW 103 43 120 120 31 8 64 4 8 1024 1 0 0 0 0 0 3 false
                  [0, 1, 1, 2, 0, 0, 1, 0, 0, 20] 75 (by omega) = [0, 1, 1, 2, 43, 120, 1, 1, 1, 23] := by
        have g3 : ebml_checked_scan_segment_loop_typed witnessOutW 120 43 120 120 31 8 64 4 8 1024 1 0 0 0 0 0 3 false
                    [0, 1, 1, 2, 120, 120, 1, 1, 1, 23] 74 (by omega) = [0, 1, 1, 2, 43, 120, 1, 1, 1, 23] := by
          rw [ebml_checked_scan_segment_loop_typed]; decide
        rw [ebml_checked_scan_segment_loop_typed]
        simp only [show ¬ ((103 : Int) ≥ 120) by omega, show ¬ ((75 : Int) ≤ 0) by omega,
                   show (if _h : (8 : Int) < 2 then true else decide (ebml_checked_get_i64_typed [0, 1, 1, 2, 0, 0, 1, 0, 0, 20] 9 ≥ 64)) = false by decide,
                   show ebml_checked_ebml_read_vint_id_at_typed witnessOutW 103 120 = 4196250540 by decide,
                   show ebml_checked_div_pos_typed 4196250540 8 = 524531317 by decide,
                   show (103 + aFxAndInt 4196250540 7 : Int) = 107 by decide,
                   show ebml_checked_read_size_packed_typed witnessOutW 107 120 8 = 193 by decide,
                   show (107 + aFxAndInt 193 15 : Int) = 108 by decide,
                   show ebml_checked_div_pos_typed 193 16 = 12 by decide,
                   show (108 + 12 : Int) = 120 from rfl,
                   show ebml_checked_inc_i64_typed [0, 1, 1, 2, 0, 0, 1, 0, 0, 20] 9 = [0, 1, 1, 2, 0, 0, 1, 0, 0, 21] by decide,
                   show ebml_checked_flag_set_p_typed 3 2 = true by decide,
                   show ¬ ((4196250540 : Int) < 0) by omega, show ¬ ((193 : Int) = -4) by omega,
                   show ¬ ((193 : Int) < -100) by omega, show decide ((193 : Int) < -100) = false by decide,
                   show ¬ ((12 : Int) > 120 - 108) by omega, show aFxOrInt 0 0 = 0 by decide, show aFxOrInt 3 0 = 3 by decide,
                   Int.reduceEq, decide_false, Bool.not_false, Bool.true_and, Bool.false_eq_true, ↓reduceDIte]
        unfold ebml_checked_step_segment_child_typed
        simp only [show ¬ ((120 : Int) < 108) by omega, show (120 - 108 : Int) = 12 from rfl, hcl,
                   show ¬ (ebml_checked_get_i64_typed [0, 1, 1, 2, 0, 120, 1, 0, 1, 23] 0 < 0) by decide,
                   show ebml_checked_put_i64_typed (ebml_checked_inc_i64_typed [0, 1, 1, 2, 0, 120, 1, 0, 1, 23] 7) 4 120 =
                        [0, 1, 1, 2, 120, 120, 1, 1, 1, 23] by decide,
                   show ebml_checked_get_i64_typed [0, 1, 1, 2, 120, 120, 1, 1, 1, 23] 0 = 0 by decide,
                   show ebml_checked_get_i64_typed [0, 1, 1, 2, 120, 120, 1, 1, 1, 23] 4 = 120 by decide,
                   show ¬ ((0 : Int) < 0) by omega, show (75 - 1 : Int) = 74 from rfl,
                   Int.reduceEq, Bool.false_eq_true, ↓reduceDIte]
        exact g3
      rw [ebml_checked_scan_segment_loop_typed]
      simp only [show ¬ ((71 : Int) ≥ 120) by omega, show ¬ ((76 : Int) ≤ 0) by omega,
                 show (if _h : (8 : Int) < 2 then true else decide (ebml_checked_get_i64_typed [0, 1, 1, 2, 8, 38, 0, 0, 0, 13] 9 ≥ 64)) = false by decide,
                 show ebml_checked_ebml_read_vint_id_at_typed witnessOutW 71 120 = 2997187420 by decide,
                 show ebml_checked_div_pos_typed 2997187420 8 = 374648427 by decide,
                 show (71 + aFxAndInt 2997187420 7 : Int) = 75 by decide,
                 show ebml_checked_read_size_packed_typed witnessOutW 75 120 8 = 433 by decide,
                 show (75 + aFxAndInt 433 15 : Int) = 76 by decide,
                 show ebml_checked_div_pos_typed 433 16 = 27 by decide,
                 show (76 + 27 : Int) = 103 from rfl,
                 show ebml_checked_inc_i64_typed [0, 1, 1, 2, 8, 38, 0, 0, 0, 13] 9 = [0, 1, 1, 2, 8, 38, 0, 0, 0, 14] by decide,
                 show ebml_checked_flag_set_p_typed 1 2 = false by decide,
                 show ¬ ((2997187420 : Int) < 0) by omega, show ¬ ((433 : Int) = -4) by omega,
                 show ¬ ((433 : Int) < -100) by omega, show decide ((433 : Int) < -100) = false by decide,
                 show ¬ ((27 : Int) > 120 - 76) by omega, show aFxOrInt 0 2 = 2 by decide, show aFxOrInt 1 2 = 3 by decide,
                 Int.reduceEq, decide_false, Bool.not_false, Bool.true_and, Bool.false_eq_true, ↓reduceDIte]
      unfold ebml_checked_step_segment_child_typed
      simp only [show ¬ ((27 : Int) < 0) by omega, htrks,
                 show ¬ (ebml_checked_get_i64_typed [0, 1, 1, 2, 8, 38, 0, 0, 0, 14] 7 > 0) by decide,
                 show ebml_checked_get_i64_typed [0, 1, 1, 2, 8, 38, 0, 0, 0, 13] 1 = 1 by decide,
                 show ebml_checked_get_i64_typed [0, 1, 1, 2, 8, 38, 0, 0, 0, 13] 2 = 1 by decide,
                 show ebml_checked_get_i64_typed [0, 1, 1, 2, 8, 38, 0, 0, 0, 13] 3 = 2 by decide,
                 show ebml_checked_get_i64_typed [0, 1, 1, 2, 8, 38, 0, 0, 0, 13] 7 = 0 by decide,
                 show ¬ (ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 20] 0 < 0) by decide,
                 show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 20] 1 = 1 by decide,
                 show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 20] 2 = 0 by decide,
                 show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 20] 3 = 0 by decide,
                 show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 20] 4 = 0 by decide,
                 show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 20] 5 = 0 by decide,
                 show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 20] 7 = 0 by decide,
                 show ebml_checked_put_i64_typed (ebml_checked_put_i64_typed (ebml_checked_put_i64_typed (ebml_checked_put_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 20] 1 1) 2 1) 3 2) 7 0 =
                      [0, 1, 1, 2, 0, 0, 1, 0, 0, 20] by decide,
                 show (76 - 1 : Int) = 75 from rfl, Int.reduceEq, Bool.false_eq_true, ↓reduceDIte]
      exact g2
    rw [ebml_checked_scan_segment_loop_typed]
    simp only [show ¬ ((43 : Int) ≥ 120) by omega, show ¬ ((77 : Int) ≤ 0) by omega,
               show (if _h : (8 : Int) < 2 then true else decide (ebml_checked_get_i64_typed [0, 1, 1, 2, 8, 38, 0, 0, 0, 9] 9 ≥ 64)) = false by decide,
               show ebml_checked_ebml_read_vint_id_at_typed witnessOutW 43 120 = 2857192244 by decide,
               show ebml_checked_div_pos_typed 2857192244 8 = 357149030 by decide,
               show (43 + aFxAndInt 2857192244 7 : Int) = 47 by decide,
               show ebml_checked_read_size_packed_typed witnessOutW 47 120 8 = 369 by decide,
               show (47 + aFxAndInt 369 15 : Int) = 48 by decide,
               show ebml_checked_div_pos_typed 369 16 = 23 by decide,
               show (48 + 23 : Int) = 71 from rfl,
               show ebml_checked_inc_i64_typed [0, 1, 1, 2, 8, 38, 0, 0, 0, 9] 9 = [0, 1, 1, 2, 8, 38, 0, 0, 0, 10] by decide,
               show ebml_checked_flag_set_p_typed 0 1 = false by decide,
               show ebml_checked_flag_set_p_typed 0 2 = false by decide,
               show ¬ ((2857192244 : Int) < 0) by omega, show ¬ ((369 : Int) = -4) by omega,
               show ¬ ((369 : Int) < -100) by omega, show decide ((369 : Int) < -100) = false by decide,
               show ¬ ((23 : Int) > 120 - 48) by omega, show aFxOrInt 1 0 = 1 by decide, show aFxOrInt 0 1 = 1 by decide,
               Int.reduceEq, decide_false, Bool.not_false, Bool.true_and, Bool.false_eq_true, ↓reduceDIte]
    unfold ebml_checked_step_segment_child_typed
    simp only [show ¬ ((23 : Int) < 0) by omega, hinfo,
               show ¬ (ebml_checked_get_i64_typed [0, 1, 1, 2, 8, 38, 0, 0, 0, 13] 0 < 0) by decide,
               show (77 - 1 : Int) = 76 from rfl, Int.reduceEq, Bool.false_eq_true, ↓reduceDIte]
    exact g1
  unfold ebml_checked_ebml_validate_into_typed
  simp only [show ¬ (aI64VecLenTyped ebml_checked_ebml_meta_new_typed < 10) by decide,
             show ebml_checked_check_bounds_typed (aU8VecLenTyped witnessOutW) 2 120 = true by decide,
             show ebml_checked_ebml_flags_valid_p_typed 31 = true by decide,
             show ebml_checked_ebml_has_magic_p_typed witnessOutW 2 120 = true by decide,
             show ebml_checked_read_size_packed_typed witnessOutW (2 + 4) 120 8 = 497 by decide,
             show (2 + 4 + aFxAndInt 497 15 : Int) = 7 by decide,
             show ebml_checked_div_pos_typed 497 16 = 31 by decide,
             show (7 + 31 : Int) = 38 from rfl, hhdr,
             show ebml_checked_get_i64_typed [0, 1, 1, 2, 8, 38, 0, 0, 0, 8] 0 = 0 by decide,
             show ebml_checked_get_i64_typed [0, 1, 1, 2, 8, 38, 0, 0, 0, 8] 1 = 1 by decide,
             show ebml_checked_get_i64_typed [0, 1, 1, 2, 8, 38, 0, 0, 0, 8] 4 = 8 by decide,
             show ebml_checked_get_i64_typed [0, 1, 1, 2, 8, 38, 0, 0, 0, 8] 9 = 8 by decide,
             show ebml_checked_ebml_read_vint_id_at_typed witnessOutW 38 120 = 3265004348 by decide,
             show ebml_checked_div_pos_typed 3265004348 8 = 408125543 by decide,
             show (38 + aFxAndInt 3265004348 7 : Int) = 42 by decide,
             show ebml_checked_read_size_packed_typed witnessOutW 42 120 8 = 1233 by decide,
             show (42 + aFxAndInt 1233 15 : Int) = 43 by decide,
             show ebml_checked_div_pos_typed 1233 16 = 77 by decide,
             show (43 + 77 : Int) = 120 from rfl, show (120 - 43 : Int) = 77 from rfl,
             show ebml_checked_inc_i64_typed [0, 1, 1, 2, 8, 38, 0, 0, 0, 8] 9 = [0, 1, 1, 2, 8, 38, 0, 0, 0, 9] by decide,
             show ¬ ((64 : Int) ≤ 0) by omega, show ¬ ((4 : Int) ≤ 0) by omega,
             show ¬ ((8 : Int) ≤ 0) by omega, show decide ((1024 : Int) ≤ 0) = false by decide,
             show decide ((2 + 4 : Int) ≥ 120) = false by decide,
             show ¬ ((497 : Int) < -100) by omega, show ¬ ((497 : Int) < 0) by omega,
             show ¬ ((31 : Int) > 120 - 7) by omega, show ¬ ((0 : Int) < 0) by omega,
             show ¬ ((38 : Int) ≥ 120) by omega, show ¬ ((3265004348 : Int) < 0) by omega,
             show ¬ ((8 : Int) ≥ 64) by omega, show ¬ ((1233 : Int) = -4) by omega,
             show ¬ ((1233 : Int) < -100) by omega, show decide ((1233 : Int) < -100) = false by decide,
             show decide ((77 : Int) > 120 - 43) = false by decide, show ¬ ((120 : Int) < 43) by omega,
             Int.reduceEq, Bool.not_true, Bool.not_false, Bool.or_false, Bool.false_or,
             Bool.and_false, Bool.false_and, Bool.true_and, Bool.and_true, Bool.false_eq_true,
             decide_true, ↓reduceDIte]
  exact hseg

set_option maxRecDepth 4096 in
private theorem witness_val_outM :
    ebml_checked_ebml_validate_into_typed witnessOutM 2 167 30 64 4 8 1024 ebml_checked_ebml_meta_new_typed =
      [0, 2, 1, 2, 47, 167, 1, 1, 1, 26] := by
  have hdt : ebml_checked_classify_doctype_typed witnessOutM 26 8 = 2 :=
    (ebml_doctype_and_ascii_printable_universal witnessOutM 26 8).2.2.2.2.2.2 (Or.inl rfl)
      (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
  have hhdr : ebml_checked_scan_ebml_header_loop_typed witnessOutM 7 42 64 8 0 0 1 1 1 8 1
                ebml_checked_ebml_meta_new_typed 35 (by omega) =
              [0, 2, 1, 2, 8, 42, 0, 0, 0, 8] := by
    apply hdr_step_ok _ _ _ _ 11 _ _ _ _ 1 _ 0 _ 1 _ 1 _ 1 _ 8 _ 2 _ 34 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    apply hdr_step_ok _ _ _ _ 15 _ _ _ _ 3 _ 0 _ 1 _ 1 _ 1 _ 8 _ 3 _ 33 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    apply hdr_step_ok _ _ _ _ 19 _ _ _ _ 7 _ 0 _ 1 _ 1 _ 1 _ 8 _ 4 _ 32 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    apply hdr_step_ok _ _ _ _ 23 _ _ _ _ 15 _ 0 _ 1 _ 1 _ 1 _ 8 _ 5 _ 31 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    apply hdr_step_ok _ _ _ _ 34 _ _ _ _ 31 _ 2 _ 1 _ 1 _ 1 _ 8 _ 6 _ 30 _ (by omega)
      (fun _ => by
        rw [show (23 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed witnessOutM 23 42) 7 +
                  aFxAndInt (ebml_checked_read_size_packed_typed witnessOutM (23 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed witnessOutM 23 42) 7) 42 8) 15 : Int) = 26 by decide,
            show ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed witnessOutM (23 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed witnessOutM 23 42) 7) 42 8) 16 = 8 by decide]
        exact hdt) (by decide)
    apply hdr_step_ok _ _ _ _ 38 _ _ _ _ 63 _ 2 _ 1 _ 4 _ 1 _ 8 _ 7 _ 29 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    apply hdr_step_ok _ _ _ _ 42 _ _ _ _ 127 _ 2 _ 1 _ 4 _ 2 _ 8 _ 8 _ 28 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    rw [ebml_checked_scan_ebml_header_loop_typed]; decide
  have hinfo : ebml_checked_scan_info_loop_typed witnessOutM 52 75 8 64 8 false
                 [0, 2, 1, 2, 8, 42, 0, 0, 0, 10] 23 (by omega) =
               [0, 2, 1, 2, 8, 42, 0, 0, 0, 13] := by
    apply info_step_ok _ _ [0, 2, 1, 2, 8, 42, 0, 0, 0, 11] _ _ 59 _ _ _ _ _ 22 _ true _ (by omega) (by decide)
    apply info_step_ok _ _ [0, 2, 1, 2, 8, 42, 0, 0, 0, 12] _ _ 67 _ _ _ _ _ 21 _ true _ (by omega) (by decide)
    apply info_step_ok _ _ [0, 2, 1, 2, 8, 42, 0, 0, 0, 13] _ _ 75 _ _ _ _ _ 20 _ true _ (by omega) (by decide)
    rw [ebml_checked_scan_info_loop_typed]; decide
  have hcidM : ebml_checked_ascii_str_len_loop_typed witnessOutM 94 0 6 6 (by omega) = 6 :=
    (ebml_doctype_and_ascii_printable_universal witnessOutM 94 6).2.1 0 6 6 (by omega) (by omega) (by omega) (by omega)
      (fun k hk0 hk6 => by
        have hk : k = 0 ∨ k = 1 ∨ k = 2 ∨ k = 3 ∨ k = 4 ∨ k = 5 := by omega
        rcases hk with rfl | rfl | rfl | rfl | rfl | rfl <;> decide)
  have hte : ebml_checked_scan_track_entry_loop_typed witnessOutM 82 150 8 64 8 0 0 0
               [0, 2, 1, 2, 8, 42, 0, 0, 0, 15] 68 (by omega) =
             [0, 2, 1, 2, 0, 1, 0, 0, 0, 23] := by
    apply te_step_ok _ _ [0, 2, 1, 2, 8, 42, 0, 0, 0, 16] _ _ 85 _ _ _ _ _ 1 _ 1 _ 0 1 _ 67 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    apply te_step_ok _ _ [0, 2, 1, 2, 8, 42, 0, 0, 0, 17] _ _ 89 _ _ _ _ _ 9 _ 1 _ 0 1 _ 66 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    apply te_step_ok _ _ [0, 2, 1, 2, 8, 42, 0, 0, 0, 18] _ _ 92 _ _ _ _ _ 11 _ 1 _ 0 2 _ 65 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    apply te_step_ok _ _ [0, 2, 1, 2, 8, 42, 0, 0, 0, 19] _ _ 100 _ _ _ _ _ 15 _ 1 _ 0 6 _ 64 _ (by omega)
      (fun _ => by
        dsimp only
        simp only [show (92 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed witnessOutM 92 150) 7 +
                         aFxAndInt (ebml_checked_read_size_packed_typed witnessOutM (92 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed witnessOutM 92 150) 7) 150 8) 15 : Int) = 94 by decide,
                   show ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed witnessOutM (92 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed witnessOutM 92 150) 7) 150 8) 16 = 6 by decide,
                   show ¬ ((6 : Int) ≤ 0) by omega, ↓reduceDIte]
        exact hcidM) (by decide)
    apply te_step_ok _ _ [0, 2, 1, 2, 8, 42, 0, 0, 0, 20] _ _ 106 _ _ _ _ _ 15 _ 1 _ 0 0 _ 63 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    apply te_step_ok _ _ [0, 2, 1, 2, 8, 42, 0, 0, 0, 21] _ _ 113 _ _ _ _ _ 15 _ 1 _ 0 0 _ 62 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    apply te_step_ok _ _ [0, 2, 1, 2, 8, 42, 0, 0, 0, 22] _ _ 128 _ _ _ _ _ 15 _ 1 _ 0 0 _ 61 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    apply te_step_ok _ _ [0, 2, 1, 2, 8, 42, 0, 0, 0, 23] _ _ 150 _ _ _ _ _ 15 _ 1 _ 0 0 _ 60 _ (by omega) (fun h => absurd h (by decide)) (by decide)
    rw [ebml_checked_scan_track_entry_loop_typed]; decide
  have htrks : ebml_checked_scan_tracks_loop_typed witnessOutM 80 150 8 64 4 8 0 0 0 0 0 0
                 [0, 2, 1, 2, 8, 42, 0, 0, 0, 14] 70 (by omega) =
               [0, 1, 0, 0, 0, 0, 1, 0, 0, 23] := by
    have tk1 : ebml_checked_scan_tracks_loop_typed witnessOutM 150 150 8 64 4 8 1 0 0 0 0 0
                 [0, 1, 0, 0, 0, 0, 1, 0, 0, 23] 69 (by omega) = [0, 1, 0, 0, 0, 0, 1, 0, 0, 23] := by
      rw [ebml_checked_scan_tracks_loop_typed]; decide
    rw [ebml_checked_scan_tracks_loop_typed]
    simp only [show ¬ ((80 : Int) ≥ 150) by omega, show ¬ ((70 : Int) ≤ 0) by omega,
               show (if _h : (8 : Int) < 3 then true else decide (ebml_checked_get_i64_typed [0, 2, 1, 2, 8, 42, 0, 0, 0, 14] 9 ≥ 64)) = false by decide,
               show ebml_checked_ebml_read_vint_id_at_typed witnessOutM 80 150 = 1393 by decide,
               show ebml_checked_div_pos_typed 1393 8 = 174 by decide,
               show (80 + aFxAndInt 1393 7 : Int) = 81 by decide,
               show ebml_checked_read_size_packed_typed witnessOutM 81 150 8 = 1089 by decide,
               show (81 + aFxAndInt 1089 15 : Int) = 82 by decide,
               show ebml_checked_div_pos_typed 1089 16 = 68 by decide,
               show ebml_checked_inc_i64_typed [0, 2, 1, 2, 8, 42, 0, 0, 0, 14] 9 = [0, 2, 1, 2, 8, 42, 0, 0, 0, 15] by decide,
               show ¬ ((1393 : Int) < 0) by omega, show ¬ ((1089 : Int) < -100) by omega, show ¬ ((1089 : Int) < 0) by omega,
               show ¬ ((68 : Int) > 150 - 82) by omega, show (82 + 68 : Int) = 150 from rfl,
               Bool.false_eq_true, ↓reduceDIte]
    unfold ebml_checked_step_tracks_child_typed
    simp only [show ((decide (ebml_checked_get_i64_typed [0, 2, 1, 2, 8, 42, 0, 0, 0, 15] 6 ≥ 4)) || (decide ((68 : Int) < 0))) = false by decide,
               Bool.false_eq_true, hte,
               show ¬ (ebml_checked_get_i64_typed [0, 2, 1, 2, 0, 1, 0, 0, 0, 23] 0 < 0) by decide,
               show ebml_checked_get_i64_typed [0, 2, 1, 2, 0, 1, 0, 0, 0, 23] 5 = 1 by decide,
               show ebml_checked_get_i64_typed [0, 2, 1, 2, 0, 1, 0, 0, 0, 23] 4 = 0 by decide,
               show ¬ ((1 : Int) > 150) by omega, show (1 : Int) ≤ 50 by omega,
               show aFxShlInt 1 (aFxSubInt 1 1) = 1 by decide,
               show aFxAndInt 0 1 = 0 by decide,
               show ebml_checked_put_tracks_masks_typed (ebml_checked_inc_i64_typed [0, 2, 1, 2, 0, 1, 0, 0, 0, 23] 6) (aFxOrInt 0 1) 0 0 0 0 0 =
                    [0, 1, 0, 0, 0, 0, 1, 0, 0, 23] by decide,
               show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 23] 1 = 1 by decide,
               show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 23] 2 = 0 by decide,
               show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 23] 3 = 0 by decide,
               show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 23] 4 = 0 by decide,
               show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 23] 5 = 0 by decide,
               show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 23] 7 = 0 by decide,
               show ¬ (ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 23] 0 < 0) by decide,
               show ebml_checked_late_crc_p_typed 174 80 150 70 = false by decide,
               show (70 - 1 : Int) = 69 from rfl, Int.reduceEq, decide_true, Bool.not_true, ↓reduceDIte]
    exact tk1
  have hcl : ebml_checked_scan_cluster_loop_typed witnessOutM 155 167 8 64 8 1024 false false true 1 0 0 0 0 0
               [0, 2, 1, 2, 0, 0, 1, 0, 0, 24] 12 (by omega) =
             [0, 2, 1, 2, 0, 167, 1, 0, 1, 26] := by
    have c1 : ebml_checked_scan_cluster_loop_typed witnessOutM 158 167 8 64 8 1024 false true true 1 0 0 0 0 0
                [0, 2, 1, 2, 0, 0, 1, 0, 0, 25] 11 (by omega) = [0, 2, 1, 2, 0, 167, 1, 0, 1, 26] := by
      have c2 : ebml_checked_scan_cluster_loop_typed witnessOutM 167 167 8 64 8 1024 false true true 1 0 0 0 0 0
                  [0, 2, 1, 2, 0, 0, 1, 0, 1, 26] 10 (by omega) = [0, 2, 1, 2, 0, 167, 1, 0, 1, 26] := by
        rw [ebml_checked_scan_cluster_loop_typed]; decide
      rw [ebml_checked_scan_cluster_loop_typed]
      simp only [show ¬ ((158 : Int) ≥ 167) by omega, show ¬ ((11 : Int) ≤ 0) by omega,
                 show ebml_checked_ebml_read_vint_id_at_typed witnessOutM 158 167 = 1305 by decide,
                 show ebml_checked_div_pos_typed 1305 8 = 163 by decide,
                 show (158 + aFxAndInt 1305 7 : Int) = 159 by decide,
                 show (if _h : (8 : Int) < 3 then true else decide (ebml_checked_get_i64_typed [0, 2, 1, 2, 0, 0, 1, 0, 0, 25] 9 ≥ 64)) = false by decide,
                 show ebml_checked_read_size_packed_typed witnessOutM 159 167 8 = 113 by decide,
                 show (159 + aFxAndInt 113 15 : Int) = 160 by decide,
                 show ebml_checked_div_pos_typed 113 16 = 7 by decide,
                 show (160 + 7 : Int) = 167 from rfl,
                 show ebml_checked_inc_i64_typed [0, 2, 1, 2, 0, 0, 1, 0, 0, 25] 9 = [0, 2, 1, 2, 0, 0, 1, 0, 0, 26] by decide,
                 show ebml_checked_validate_block_payload_typed witnessOutM 160 167 1024 true true 1 0 0 0 0 0 = 0 by decide,
                 show ebml_checked_inc_i64_typed [0, 2, 1, 2, 0, 0, 1, 0, 0, 26] 8 = [0, 2, 1, 2, 0, 0, 1, 0, 1, 26] by decide,
                 show ¬ ((1305 : Int) < 0) by omega, show ¬ ((113 : Int) < -100) by omega, show ¬ ((113 : Int) < 0) by omega,
                 show ¬ ((7 : Int) > 167 - 160) by omega, show ¬ ((0 : Int) < 0) by omega,
                 show (11 - 1 : Int) = 10 from rfl, Bool.false_eq_true, ↓reduceDIte]
      exact c2
    rw [ebml_checked_scan_cluster_loop_typed]
    simp only [show ¬ ((155 : Int) ≥ 167) by omega, show ¬ ((12 : Int) ≤ 0) by omega,
               show ebml_checked_ebml_read_vint_id_at_typed witnessOutM 155 167 = 1849 by decide,
               show ebml_checked_div_pos_typed 1849 8 = 231 by decide,
               show (155 + aFxAndInt 1849 7 : Int) = 156 by decide,
               show (if _h : (8 : Int) < 3 then true else decide (ebml_checked_get_i64_typed [0, 2, 1, 2, 0, 0, 1, 0, 0, 24] 9 ≥ 64)) = false by decide,
               show ebml_checked_read_size_packed_typed witnessOutM 156 167 8 = 17 by decide,
               show (156 + aFxAndInt 17 15 : Int) = 157 by decide,
               show ebml_checked_div_pos_typed 17 16 = 1 by decide,
               show (157 + 1 : Int) = 158 from rfl,
               show ebml_checked_inc_i64_typed [0, 2, 1, 2, 0, 0, 1, 0, 0, 24] 9 = [0, 2, 1, 2, 0, 0, 1, 0, 0, 25] by decide,
               show ¬ ((1849 : Int) < 0) by omega, show ¬ ((17 : Int) < -100) by omega, show ¬ ((17 : Int) < 0) by omega,
               show ¬ ((1 : Int) > 167 - 157) by omega, show ¬ ((1 : Int) > 8) by omega, show (12 - 1 : Int) = 11 from rfl,
               Int.reduceEq, decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
    exact c1
  have hseg : ebml_checked_scan_segment_loop_typed witnessOutM 47 47 167 167 30 8 64 4 8 1024 0 0 0 0 0 0 0 false
                [0, 2, 1, 2, 8, 42, 0, 0, 0, 9] 120 (by omega) =
              [0, 2, 1, 2, 47, 167, 1, 1, 1, 26] := by
    have g1 : ebml_checked_scan_segment_loop_typed witnessOutM 75 47 167 167 30 8 64 4 8 1024 0 0 0 0 0 0 1 false
                [0, 2, 1, 2, 8, 42, 0, 0, 0, 13] 119 (by omega) = [0, 2, 1, 2, 47, 167, 1, 1, 1, 26] := by
      have g2 : ebml_checked_scan_segment_loop_typed witnessOutM 150 47 167 167 30 8 64 4 8 1024 1 0 0 0 0 0 3 false
                  [0, 2, 1, 2, 0, 0, 1, 0, 0, 23] 118 (by omega) = [0, 2, 1, 2, 47, 167, 1, 1, 1, 26] := by
        have g3 : ebml_checked_scan_segment_loop_typed witnessOutM 167 47 167 167 30 8 64 4 8 1024 1 0 0 0 0 0 3 false
                    [0, 2, 1, 2, 167, 167, 1, 1, 1, 26] 117 (by omega) = [0, 2, 1, 2, 47, 167, 1, 1, 1, 26] := by
          rw [ebml_checked_scan_segment_loop_typed]; decide
        rw [ebml_checked_scan_segment_loop_typed]
        simp only [show ¬ ((150 : Int) ≥ 167) by omega, show ¬ ((118 : Int) ≤ 0) by omega,
                   show (if _h : (8 : Int) < 2 then true else decide (ebml_checked_get_i64_typed [0, 2, 1, 2, 0, 0, 1, 0, 0, 23] 9 ≥ 64)) = false by decide,
                   show ebml_checked_ebml_read_vint_id_at_typed witnessOutM 150 167 = 4196250540 by decide,
                   show ebml_checked_div_pos_typed 4196250540 8 = 524531317 by decide,
                   show (150 + aFxAndInt 4196250540 7 : Int) = 154 by decide,
                   show ebml_checked_read_size_packed_typed witnessOutM 154 167 8 = 193 by decide,
                   show (154 + aFxAndInt 193 15 : Int) = 155 by decide,
                   show ebml_checked_div_pos_typed 193 16 = 12 by decide,
                   show (155 + 12 : Int) = 167 from rfl,
                   show ebml_checked_inc_i64_typed [0, 2, 1, 2, 0, 0, 1, 0, 0, 23] 9 = [0, 2, 1, 2, 0, 0, 1, 0, 0, 24] by decide,
                   show ebml_checked_flag_set_p_typed 3 2 = true by decide,
                   show ¬ ((4196250540 : Int) < 0) by omega, show ¬ ((193 : Int) = -4) by omega,
                   show ¬ ((193 : Int) < -100) by omega, show decide ((193 : Int) < -100) = false by decide,
                   show ¬ ((12 : Int) > 167 - 155) by omega, show aFxOrInt 0 0 = 0 by decide, show aFxOrInt 3 0 = 3 by decide,
                   Int.reduceEq, decide_false, Bool.not_false, Bool.true_and, Bool.false_eq_true, ↓reduceDIte]
        unfold ebml_checked_step_segment_child_typed
        simp only [show ¬ ((167 : Int) < 155) by omega, show (167 - 155 : Int) = 12 from rfl, hcl,
                   show ¬ (ebml_checked_get_i64_typed [0, 2, 1, 2, 0, 167, 1, 0, 1, 26] 0 < 0) by decide,
                   show ebml_checked_put_i64_typed (ebml_checked_inc_i64_typed [0, 2, 1, 2, 0, 167, 1, 0, 1, 26] 7) 4 167 =
                        [0, 2, 1, 2, 167, 167, 1, 1, 1, 26] by decide,
                   show ebml_checked_get_i64_typed [0, 2, 1, 2, 167, 167, 1, 1, 1, 26] 0 = 0 by decide,
                   show ebml_checked_get_i64_typed [0, 2, 1, 2, 167, 167, 1, 1, 1, 26] 4 = 167 by decide,
                   show ¬ ((0 : Int) < 0) by omega, show (118 - 1 : Int) = 117 from rfl,
                   Int.reduceEq, Bool.false_eq_true, ↓reduceDIte]
        exact g3
      rw [ebml_checked_scan_segment_loop_typed]
      simp only [show ¬ ((75 : Int) ≥ 167) by omega, show ¬ ((119 : Int) ≤ 0) by omega,
                 show (if _h : (8 : Int) < 2 then true else decide (ebml_checked_get_i64_typed [0, 2, 1, 2, 8, 42, 0, 0, 0, 13] 9 ≥ 64)) = false by decide,
                 show ebml_checked_ebml_read_vint_id_at_typed witnessOutM 75 167 = 2997187420 by decide,
                 show ebml_checked_div_pos_typed 2997187420 8 = 374648427 by decide,
                 show (75 + aFxAndInt 2997187420 7 : Int) = 79 by decide,
                 show ebml_checked_read_size_packed_typed witnessOutM 79 167 8 = 1121 by decide,
                 show (79 + aFxAndInt 1121 15 : Int) = 80 by decide,
                 show ebml_checked_div_pos_typed 1121 16 = 70 by decide,
                 show (80 + 70 : Int) = 150 from rfl,
                 show ebml_checked_inc_i64_typed [0, 2, 1, 2, 8, 42, 0, 0, 0, 13] 9 = [0, 2, 1, 2, 8, 42, 0, 0, 0, 14] by decide,
                 show ebml_checked_flag_set_p_typed 1 2 = false by decide,
                 show ¬ ((2997187420 : Int) < 0) by omega, show ¬ ((1121 : Int) = -4) by omega,
                 show ¬ ((1121 : Int) < -100) by omega, show decide ((1121 : Int) < -100) = false by decide,
                 show ¬ ((70 : Int) > 167 - 80) by omega, show aFxOrInt 0 2 = 2 by decide, show aFxOrInt 1 2 = 3 by decide,
                 Int.reduceEq, decide_false, Bool.not_false, Bool.true_and, Bool.false_eq_true, ↓reduceDIte]
      unfold ebml_checked_step_segment_child_typed
      simp only [show ¬ ((70 : Int) < 0) by omega, htrks,
                 show ¬ (ebml_checked_get_i64_typed [0, 2, 1, 2, 8, 42, 0, 0, 0, 14] 7 > 0) by decide,
                 show ebml_checked_get_i64_typed [0, 2, 1, 2, 8, 42, 0, 0, 0, 13] 1 = 2 by decide,
                 show ebml_checked_get_i64_typed [0, 2, 1, 2, 8, 42, 0, 0, 0, 13] 2 = 1 by decide,
                 show ebml_checked_get_i64_typed [0, 2, 1, 2, 8, 42, 0, 0, 0, 13] 3 = 2 by decide,
                 show ebml_checked_get_i64_typed [0, 2, 1, 2, 8, 42, 0, 0, 0, 13] 7 = 0 by decide,
                 show ¬ (ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 23] 0 < 0) by decide,
                 show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 23] 1 = 1 by decide,
                 show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 23] 2 = 0 by decide,
                 show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 23] 3 = 0 by decide,
                 show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 23] 4 = 0 by decide,
                 show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 23] 5 = 0 by decide,
                 show ebml_checked_get_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 23] 7 = 0 by decide,
                 show ebml_checked_put_i64_typed (ebml_checked_put_i64_typed (ebml_checked_put_i64_typed (ebml_checked_put_i64_typed [0, 1, 0, 0, 0, 0, 1, 0, 0, 23] 1 2) 2 1) 3 2) 7 0 =
                      [0, 2, 1, 2, 0, 0, 1, 0, 0, 23] by decide,
                 show (119 - 1 : Int) = 118 from rfl, Int.reduceEq, Bool.false_eq_true, ↓reduceDIte]
      exact g2
    rw [ebml_checked_scan_segment_loop_typed]
    simp only [show ¬ ((47 : Int) ≥ 167) by omega, show ¬ ((120 : Int) ≤ 0) by omega,
               show (if _h : (8 : Int) < 2 then true else decide (ebml_checked_get_i64_typed [0, 2, 1, 2, 8, 42, 0, 0, 0, 9] 9 ≥ 64)) = false by decide,
               show ebml_checked_ebml_read_vint_id_at_typed witnessOutM 47 167 = 2857192244 by decide,
               show ebml_checked_div_pos_typed 2857192244 8 = 357149030 by decide,
               show (47 + aFxAndInt 2857192244 7 : Int) = 51 by decide,
               show ebml_checked_read_size_packed_typed witnessOutM 51 167 8 = 369 by decide,
               show (51 + aFxAndInt 369 15 : Int) = 52 by decide,
               show ebml_checked_div_pos_typed 369 16 = 23 by decide,
               show (52 + 23 : Int) = 75 from rfl,
               show ebml_checked_inc_i64_typed [0, 2, 1, 2, 8, 42, 0, 0, 0, 9] 9 = [0, 2, 1, 2, 8, 42, 0, 0, 0, 10] by decide,
               show ebml_checked_flag_set_p_typed 0 1 = false by decide,
               show ebml_checked_flag_set_p_typed 0 2 = false by decide,
               show ¬ ((2857192244 : Int) < 0) by omega, show ¬ ((369 : Int) = -4) by omega,
               show ¬ ((369 : Int) < -100) by omega, show decide ((369 : Int) < -100) = false by decide,
               show ¬ ((23 : Int) > 167 - 52) by omega, show aFxOrInt 1 0 = 1 by decide, show aFxOrInt 0 1 = 1 by decide,
               Int.reduceEq, decide_false, Bool.not_false, Bool.true_and, Bool.false_eq_true, ↓reduceDIte]
    unfold ebml_checked_step_segment_child_typed
    simp only [show ¬ ((23 : Int) < 0) by omega, hinfo,
               show ¬ (ebml_checked_get_i64_typed [0, 2, 1, 2, 8, 42, 0, 0, 0, 13] 0 < 0) by decide,
               show (120 - 1 : Int) = 119 from rfl, Int.reduceEq, Bool.false_eq_true, ↓reduceDIte]
    exact g1
  unfold ebml_checked_ebml_validate_into_typed
  simp only [show ¬ (aI64VecLenTyped ebml_checked_ebml_meta_new_typed < 10) by decide,
             show ebml_checked_check_bounds_typed (aU8VecLenTyped witnessOutM) 2 167 = true by decide,
             show ebml_checked_ebml_flags_valid_p_typed 30 = true by decide,
             show ebml_checked_ebml_has_magic_p_typed witnessOutM 2 167 = true by decide,
             show ebml_checked_read_size_packed_typed witnessOutM (2 + 4) 167 8 = 561 by decide,
             show (2 + 4 + aFxAndInt 561 15 : Int) = 7 by decide,
             show ebml_checked_div_pos_typed 561 16 = 35 by decide,
             show (7 + 35 : Int) = 42 from rfl, hhdr,
             show ebml_checked_get_i64_typed [0, 2, 1, 2, 8, 42, 0, 0, 0, 8] 0 = 0 by decide,
             show ebml_checked_get_i64_typed [0, 2, 1, 2, 8, 42, 0, 0, 0, 8] 1 = 2 by decide,
             show ebml_checked_get_i64_typed [0, 2, 1, 2, 8, 42, 0, 0, 0, 8] 4 = 8 by decide,
             show ebml_checked_get_i64_typed [0, 2, 1, 2, 8, 42, 0, 0, 0, 8] 9 = 8 by decide,
             show ebml_checked_flag_set_p_typed 30 1 = false by decide,
             show ebml_checked_ebml_read_vint_id_at_typed witnessOutM 42 167 = 3265004348 by decide,
             show ebml_checked_div_pos_typed 3265004348 8 = 408125543 by decide,
             show (42 + aFxAndInt 3265004348 7 : Int) = 46 by decide,
             show ebml_checked_read_size_packed_typed witnessOutM 46 167 8 = 1921 by decide,
             show (46 + aFxAndInt 1921 15 : Int) = 47 by decide,
             show ebml_checked_div_pos_typed 1921 16 = 120 by decide,
             show (47 + 120 : Int) = 167 from rfl, show (167 - 47 : Int) = 120 from rfl,
             show ebml_checked_inc_i64_typed [0, 2, 1, 2, 8, 42, 0, 0, 0, 8] 9 = [0, 2, 1, 2, 8, 42, 0, 0, 0, 9] by decide,
             show ¬ ((64 : Int) ≤ 0) by omega, show ¬ ((4 : Int) ≤ 0) by omega,
             show ¬ ((8 : Int) ≤ 0) by omega, show decide ((1024 : Int) ≤ 0) = false by decide,
             show decide ((2 + 4 : Int) ≥ 167) = false by decide,
             show ¬ ((561 : Int) < -100) by omega, show ¬ ((561 : Int) < 0) by omega,
             show ¬ ((35 : Int) > 167 - 7) by omega, show ¬ ((0 : Int) < 0) by omega,
             show ¬ ((42 : Int) ≥ 167) by omega, show ¬ ((3265004348 : Int) < 0) by omega,
             show ¬ ((8 : Int) ≥ 64) by omega, show ¬ ((1921 : Int) = -4) by omega,
             show ¬ ((1921 : Int) < -100) by omega, show decide ((1921 : Int) < -100) = false by decide,
             show decide ((120 : Int) > 167 - 47) = false by decide, show ¬ ((167 : Int) < 47) by omega,
             Int.reduceEq, Bool.not_true, Bool.not_false, Bool.or_false, Bool.false_or,
             Bool.and_false, Bool.false_and, Bool.true_and, Bool.and_true, Bool.false_eq_true,
             decide_true, ↓reduceDIte]
  exact hseg

set_option maxRecDepth 4096 in
/-- 25. Concrete end-to-end REAL encoder-output roundtrip witness:
    encodes BOTH WebM/VP9 (`dk=1, ck=1`, 118 B with `MuxingApp`/`WritingApp` + 32x24 `Video` `0xE0`)
    and Matroska/Opus (`dk=2, ck=2`, 165 B with `MuxingApp`/`WritingApp`, `CodecDelay=6500000`,
    `SeekPreRoll=80000000`, `Audio` 48 kHz stereo `0xE1`, and 19-byte `OpusHead` `CodecPrivate`
    with 312 pre-skip samples) at non-zero `wp = 2` and non-zero `pay_off = 1` (`pay_len = 3`,
    bytes `65, 66, 67`) into a 176-byte `0xAA` (`170`) canary buffer, proving exact sizes, untouched
    `0xAA` prefix/suffix canaries, exact byte-for-byte payload identity, AND calling `ebml-validate-into`
    DIRECTLY on the exact output vectors `outW` (`[2, 120)`, `flags = 31`) and `outM` (`[2, 167)`,
    `flags = 30`), verifying `rc = 0`, `doc_type_kind`, `track_count = 1`, `cluster_count = 1`, `block_count = 1`. -/
theorem witness_ebml_encode_roundtrip_webm_and_matroska :
    let outW := ebml_checked_ebml_encode_webm_single_block_into_typed
                  witnessDst176CanaryBuf 2 1 1 witnessPay5Buf 1 3
    let outM := ebml_checked_ebml_encode_webm_single_block_into_typed
                  witnessDst176CanaryBuf 2 2 2 witnessPay5Buf 1 3
    let mW := ebml_checked_ebml_validate_into_typed outW 2 120 31 64 4 8 1024 ebml_checked_ebml_meta_new_typed
    let mM := ebml_checked_ebml_validate_into_typed outM 2 167 30 64 4 8 1024 ebml_checked_ebml_meta_new_typed
    ebml_checked_ebml_encode_webm_single_block_size_typed 1 1 3 = 118 ∧
    ebml_checked_ebml_encode_webm_single_block_size_typed 2 2 3 = 165 ∧
    ebml_checked_get_u8_typed outW 0 = 170 ∧
    ebml_checked_get_u8_typed outW 1 = 170 ∧
    ebml_checked_get_u8_typed outW 120 = 170 ∧
    ebml_checked_get_u8_typed outW 175 = 170 ∧
    ebml_checked_get_u8_typed outW 117 = 65 ∧
    ebml_checked_get_u8_typed outW 118 = 66 ∧
    ebml_checked_get_u8_typed outW 119 = 67 ∧
    ebml_checked_get_u8_typed outM 0 = 170 ∧
    ebml_checked_get_u8_typed outM 167 = 170 ∧
    ebml_checked_get_u8_typed outM 164 = 65 ∧
    ebml_checked_get_u8_typed outM 165 = 66 ∧
    ebml_checked_get_u8_typed outM 166 = 67 ∧
    ebml_checked_ebml_meta_rc_typed mW = 0 ∧
    aI64VecRefTyped mW 1 = 1 ∧ aI64VecRefTyped mW 6 = 1 ∧
    aI64VecRefTyped mW 7 = 1 ∧ aI64VecRefTyped mW 8 = 1 ∧
    ebml_checked_ebml_meta_rc_typed mM = 0 ∧
    aI64VecRefTyped mM 1 = 2 ∧ aI64VecRefTyped mM 6 = 1 ∧
    aI64VecRefTyped mM 7 = 1 ∧ aI64VecRefTyped mM 8 = 1 := by
  dsimp only
  rw [witness_enc_outW, witness_enc_outM, witness_val_outW, witness_val_outM]
  decide

/-- 26. Concrete end-to-end SimpleBlock & Block lacing modes + track-ref/FlagLacing + real BlockGroup witness:
    exercises no-lacing (`0`), raw VINT `TrackNumber = 127` (`0xFF`), undeclared track-ref `-8`,
    `FlagLacing = 0` laced rejection `-8`, Xiph lacing (`1`), fixed lacing (`2`), EBML lacing (`3`,
    including all-ones `0xFF` first size and `0xFF` signed delta), single-frame lacing `-8`,
    SimpleBlock vs Block reserved flags, AND a real `BlockGroup` (`0xA0`) inside `scan-cluster-loop`. -/
theorem witness_ebml_lacing_modes_and_blockgroup :
    ebml_checked_validate_block_payload_typed [129, 0, 0, 128, 1, 2] 0 6 1024 true false 0 0 0 0 0 0 = 0 ∧
    ebml_checked_validate_block_payload_typed [255, 0, 0, 128, 1, 2] 0 6 1024 true false 0 0 0 0 0 0 = 0 ∧
    ebml_checked_validate_block_payload_typed [130, 0, 0, 128, 1, 2] 0 6 1024 true true 1 0 0 0 0 0 = -8 ∧
    ebml_checked_validate_block_payload_typed [129, 0, 0, 4, 1, 10, 11, 12, 13] 0 9 1024 true true 1 0 0 1 0 0 = -8 ∧
    ebml_checked_validate_block_payload_typed [129, 0, 0, 128, 1, 2] 0 6 1024 false false 0 0 0 0 0 0 = -8 ∧
    ebml_checked_validate_block_payload_typed [129, 0, 0, 16, 1, 2] 0 6 1024 true false 0 0 0 0 0 0 = -8 ∧
    ebml_checked_validate_block_payload_typed [129, 0, 0, 4, 0, 1, 2] 0 7 1024 true false 0 0 0 0 0 0 = -8 ∧
    ebml_checked_validate_block_payload_typed [129, 0, 0, 2, 1, 2, 10, 11, 12, 13] 0 10 1024 true false 0 0 0 0 0 0 = 0 ∧
    ebml_checked_validate_block_payload_typed [129, 0, 0, 2, 1, 99, 10, 11] 0 8 1024 true false 0 0 0 0 0 0 = -8 ∧
    ebml_checked_validate_block_payload_typed [129, 0, 0, 4, 1, 10, 11, 12, 13] 0 9 1024 true false 0 0 0 0 0 0 = 0 ∧
    ebml_checked_validate_block_payload_typed [129, 0, 0, 4, 1, 10, 11, 12] 0 8 1024 true false 0 0 0 0 0 0 = -8 ∧
    ebml_checked_validate_block_payload_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3] 0 10 1024 true false 0 0 0 0 0 0 = 0 ∧
    ebml_checked_validate_block_payload_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3] 0 10 1024 true false 0 0 0 0 0 0 = -8 ∧
    ebml_checked_validate_block_payload_typed
      ([129, 0, 0, 6, 2, 129, 255] ++ List.replicate 66 7) 0 73 1024 true false 0 0 0 0 0 0 = 0 ∧
    (let bgOk := [160, 139, 161, 137, 129, 0, 0, 4, 1, 10, 11, 12, 13]
     let mOk := ebml_checked_scan_cluster_loop_typed bgOk 0 13 8 64 8 1024 false true false 0 0 0 0 0 0
                  (ebml_checked_meta_write_typed ebml_checked_ebml_meta_new_typed 0 1 1 1 8 0 0 0 0 0) 13 (by omega)
     ebml_checked_ebml_meta_rc_typed mOk = 0 ∧ aI64VecRefTyped mOk 8 = 1) ∧
    (let bgBad := [160, 138, 161, 136, 129, 0, 0, 4, 1, 10, 11, 12]
     ebml_checked_ebml_meta_rc_typed
       (ebml_checked_scan_cluster_loop_typed bgBad 0 12 8 64 8 1024 false true false 0 0 0 0 0 0
         (ebml_checked_meta_write_typed ebml_checked_ebml_meta_new_typed 0 1 1 1 8 0 0 0 0 0) 12 (by omega)) = -8) ∧
    (let bgEmpty := [160, 128]
     ebml_checked_ebml_meta_rc_typed
       (ebml_checked_scan_cluster_loop_typed bgEmpty 0 2 8 64 8 1024 false true false 0 0 0 0 0 0
         (ebml_checked_meta_write_typed ebml_checked_ebml_meta_new_typed 0 1 1 1 8 0 0 0 0 0) 2 (by omega)) = -8) := by
  refine ⟨by decide, by decide, by decide, by decide, by decide, by decide, by decide,
          ?_, ?_, by decide, by decide, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · have h1 : ebml_checked_scan_xiph_lacing_typed [129, 0, 0, 2, 1, 2, 10, 11, 12, 13] 5 10 1 0 5 (by omega) = 0 := by
      have h2 : ebml_checked_scan_xiph_lacing_typed [129, 0, 0, 2, 1, 2, 10, 11, 12, 13] 6 10 0 2 4 (by omega) = 0 := by
        rw [ebml_checked_scan_xiph_lacing_typed]; decide
      rw [ebml_checked_scan_xiph_lacing_typed]
      simp only [show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((5 : Int) ≤ 0) by omega, show ¬ ((5 : Int) ≥ 10) by omega,
                 show ebml_checked_get_u8_typed [129, 0, 0, 2, 1, 2, 10, 11, 12, 13] 5 = 2 by decide,
                 show ¬ ((2 : Int) > (10 - (5 + 1)) - 0) by omega, show (5 + 1 : Int) = 6 from rfl,
                 show (1 - 1 : Int) = 0 from rfl, show (0 + 2 : Int) = 2 from rfl, show (5 - 1 : Int) = 4 from rfl,
                 Int.reduceEq, ↓reduceDIte]
      exact h2
    unfold ebml_checked_validate_block_payload_typed
    rw [dite_eq_right (show ¬ (((decide ((10 - 0 : Int) < 4)) || (decide ((10 - 0 : Int) > 1024))) = true) by decide),
        dite_eq_right (show ¬ (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 2, 10, 11, 12, 13] 0 10 < 0) by decide),
        dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 2, 10, 11, 12, 13] 0 10) 16 ≤ 0) by decide),
        dite_eq_right (show ¬ (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 2, 10, 11, 12, 13] 0 10) 15 + 3 > 10) by decide),
        dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 2, 10, 11, 12, 13] 0 10) 16 > 150) by decide),
        dite_eq_right (show ¬ ((!(decide (aFxAndInt (ebml_checked_get_u8_typed [129, 0, 0, 2, 1, 2, 10, 11, 12, 13]
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 2, 10, 11, 12, 13] 0 10) 15 + 2))
                                (if _h : true = true then 112 else 241) = 0))) = true) by decide),
        dite_eq_right (show ¬ ((!(ebml_checked_block_track_ok_p_typed false 0 0 0 0 0 0
                                (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 2, 10, 11, 12, 13] 0 10) 16)
                                (aFxAndInt (aFxShrInt (ebml_checked_get_u8_typed [129, 0, 0, 2, 1, 2, 10, 11, 12, 13]
                                  (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 2, 10, 11, 12, 13] 0 10) 15 + 2)) 1) 3))) = true) by decide),
        dite_eq_right (show ¬ (aFxAndInt (aFxShrInt (ebml_checked_get_u8_typed [129, 0, 0, 2, 1, 2, 10, 11, 12, 13]
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 2, 10, 11, 12, 13] 0 10) 15 + 2)) 1) 3 = 0) by decide),
        dite_eq_right (show ¬ (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 2, 10, 11, 12, 13] 0 10) 15 + 3 ≥ 10) by decide),
        dite_eq_right (show ¬ (ebml_checked_get_u8_typed [129, 0, 0, 2, 1, 2, 10, 11, 12, 13]
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 2, 10, 11, 12, 13] 0 10) 15 + 3) = 0) by decide),
        dite_eq_left (show aFxAndInt (aFxShrInt (ebml_checked_get_u8_typed [129, 0, 0, 2, 1, 2, 10, 11, 12, 13]
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 2, 10, 11, 12, 13] 0 10) 15 + 2)) 1) 3 = 1 by decide)]
    exact h1
  · have h1 : ebml_checked_scan_xiph_lacing_typed [129, 0, 0, 2, 1, 99, 10, 11] 5 8 1 0 3 (by omega) = -8 := by
      rw [ebml_checked_scan_xiph_lacing_typed]; decide
    unfold ebml_checked_validate_block_payload_typed
    rw [dite_eq_right (show ¬ (((decide ((8 - 0 : Int) < 4)) || (decide ((8 - 0 : Int) > 1024))) = true) by decide),
        dite_eq_right (show ¬ (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 99, 10, 11] 0 8 < 0) by decide),
        dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 99, 10, 11] 0 8) 16 ≤ 0) by decide),
        dite_eq_right (show ¬ (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 99, 10, 11] 0 8) 15 + 3 > 8) by decide),
        dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 99, 10, 11] 0 8) 16 > 150) by decide),
        dite_eq_right (show ¬ ((!(decide (aFxAndInt (ebml_checked_get_u8_typed [129, 0, 0, 2, 1, 99, 10, 11]
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 99, 10, 11] 0 8) 15 + 2))
                                (if _h : true = true then 112 else 241) = 0))) = true) by decide),
        dite_eq_right (show ¬ ((!(ebml_checked_block_track_ok_p_typed false 0 0 0 0 0 0
                                (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 99, 10, 11] 0 8) 16)
                                (aFxAndInt (aFxShrInt (ebml_checked_get_u8_typed [129, 0, 0, 2, 1, 99, 10, 11]
                                  (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 99, 10, 11] 0 8) 15 + 2)) 1) 3))) = true) by decide),
        dite_eq_right (show ¬ (aFxAndInt (aFxShrInt (ebml_checked_get_u8_typed [129, 0, 0, 2, 1, 99, 10, 11]
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 99, 10, 11] 0 8) 15 + 2)) 1) 3 = 0) by decide),
        dite_eq_right (show ¬ (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 99, 10, 11] 0 8) 15 + 3 ≥ 8) by decide),
        dite_eq_right (show ¬ (ebml_checked_get_u8_typed [129, 0, 0, 2, 1, 99, 10, 11]
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 99, 10, 11] 0 8) 15 + 3) = 0) by decide),
        dite_eq_left (show aFxAndInt (aFxShrInt (ebml_checked_get_u8_typed [129, 0, 0, 2, 1, 99, 10, 11]
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 2, 1, 99, 10, 11] 0 8) 15 + 2)) 1) 3 = 1 by decide)]
    exact h1
  · have h1 : ebml_checked_scan_ebml_lacing_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3] 5 10 2 0 0 true 5 (by omega) = 0 := by
      have h2 : ebml_checked_scan_ebml_lacing_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3] 6 10 1 2 2 false 4 (by omega) = 0 := by
        have h3 : ebml_checked_scan_ebml_lacing_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3] 7 10 0 1 3 false 3 (by omega) = 0 := by
          rw [ebml_checked_scan_ebml_lacing_typed]; decide
        rw [ebml_checked_scan_ebml_lacing_typed]
        simp only [show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((4 : Int) ≤ 0) by omega, show ¬ ((6 : Int) ≥ 10) by omega,
                   show ebml_checked_ebml_lacing_step_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3] 6 10 2 false = 17 by decide,
                   show ebml_checked_div_pos_typed 17 16 = 1 by decide, show (6 + aFxAndInt 17 15 : Int) = 7 by decide,
                   show ¬ ((17 : Int) < 0) by omega, show ¬ ((1 : Int) > (10 - 7) - 2) by omega,
                   show (1 - 1 : Int) = 0 from rfl, show (2 + 1 : Int) = 3 from rfl, show (4 - 1 : Int) = 3 from rfl,
                   ↓reduceDIte]
        exact h3
      rw [ebml_checked_scan_ebml_lacing_typed]
      simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((5 : Int) ≤ 0) by omega, show ¬ ((5 : Int) ≥ 10) by omega,
                 show ebml_checked_ebml_lacing_step_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3] 5 10 0 true = 33 by decide,
                 show ebml_checked_div_pos_typed 33 16 = 2 by decide, show (5 + aFxAndInt 33 15 : Int) = 6 by decide,
                 show ¬ ((33 : Int) < 0) by omega, show ¬ ((2 : Int) > (10 - 6) - 0) by omega,
                 show (2 - 1 : Int) = 1 from rfl, show (0 + 2 : Int) = 2 from rfl, show (5 - 1 : Int) = 4 from rfl,
                 ↓reduceDIte]
      exact h2
    unfold ebml_checked_validate_block_payload_typed
    rw [dite_eq_right (show ¬ (((decide ((10 - 0 : Int) < 4)) || (decide ((10 - 0 : Int) > 1024))) = true) by decide),
        dite_eq_right (show ¬ (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3] 0 10 < 0) by decide),
        dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3] 0 10) 16 ≤ 0) by decide),
        dite_eq_right (show ¬ (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3] 0 10) 15 + 3 > 10) by decide),
        dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3] 0 10) 16 > 150) by decide),
        dite_eq_right (show ¬ ((!(decide (aFxAndInt (ebml_checked_get_u8_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3]
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3] 0 10) 15 + 2))
                                (if _h : true = true then 112 else 241) = 0))) = true) by decide),
        dite_eq_right (show ¬ ((!(ebml_checked_block_track_ok_p_typed false 0 0 0 0 0 0
                                (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3] 0 10) 16)
                                (aFxAndInt (aFxShrInt (ebml_checked_get_u8_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3]
                                  (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3] 0 10) 15 + 2)) 1) 3))) = true) by decide),
        dite_eq_right (show ¬ (aFxAndInt (aFxShrInt (ebml_checked_get_u8_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3]
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3] 0 10) 15 + 2)) 1) 3 = 0) by decide),
        dite_eq_right (show ¬ (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3] 0 10) 15 + 3 ≥ 10) by decide),
        dite_eq_right (show ¬ (ebml_checked_get_u8_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3]
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3] 0 10) 15 + 3) = 0) by decide),
        dite_eq_right (show ¬ (aFxAndInt (aFxShrInt (ebml_checked_get_u8_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3]
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3] 0 10) 15 + 2)) 1) 3 = 1) by decide),
        dite_eq_right (show ¬ (aFxAndInt (aFxShrInt (ebml_checked_get_u8_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3]
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 130, 190, 1, 2, 3] 0 10) 15 + 2)) 1) 3 = 2) by decide)]
    exact h1
  · have h1 : ebml_checked_scan_ebml_lacing_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3] 5 10 2 0 0 true 5 (by omega) = -8 := by
      have h2 : ebml_checked_scan_ebml_lacing_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3] 6 10 1 1 1 false 4 (by omega) = -8 := by
        rw [ebml_checked_scan_ebml_lacing_typed]; decide
      rw [ebml_checked_scan_ebml_lacing_typed]
      simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((5 : Int) ≤ 0) by omega, show ¬ ((5 : Int) ≥ 10) by omega,
                 show ebml_checked_ebml_lacing_step_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3] 5 10 0 true = 17 by decide,
                 show ebml_checked_div_pos_typed 17 16 = 1 by decide, show (5 + aFxAndInt 17 15 : Int) = 6 by decide,
                 show ¬ ((17 : Int) < 0) by omega, show ¬ ((1 : Int) > (10 - 6) - 0) by omega,
                 show (2 - 1 : Int) = 1 from rfl, show (0 + 1 : Int) = 1 from rfl, show (5 - 1 : Int) = 4 from rfl,
                 ↓reduceDIte]
      exact h2
    unfold ebml_checked_validate_block_payload_typed
    rw [dite_eq_right (show ¬ (((decide ((10 - 0 : Int) < 4)) || (decide ((10 - 0 : Int) > 1024))) = true) by decide),
        dite_eq_right (show ¬ (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3] 0 10 < 0) by decide),
        dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3] 0 10) 16 ≤ 0) by decide),
        dite_eq_right (show ¬ (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3] 0 10) 15 + 3 > 10) by decide),
        dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3] 0 10) 16 > 150) by decide),
        dite_eq_right (show ¬ ((!(decide (aFxAndInt (ebml_checked_get_u8_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3]
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3] 0 10) 15 + 2))
                                (if _h : true = true then 112 else 241) = 0))) = true) by decide),
        dite_eq_right (show ¬ ((!(ebml_checked_block_track_ok_p_typed false 0 0 0 0 0 0
                                (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3] 0 10) 16)
                                (aFxAndInt (aFxShrInt (ebml_checked_get_u8_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3]
                                  (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3] 0 10) 15 + 2)) 1) 3))) = true) by decide),
        dite_eq_right (show ¬ (aFxAndInt (aFxShrInt (ebml_checked_get_u8_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3]
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3] 0 10) 15 + 2)) 1) 3 = 0) by decide),
        dite_eq_right (show ¬ (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3] 0 10) 15 + 3 ≥ 10) by decide),
        dite_eq_right (show ¬ (ebml_checked_get_u8_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3]
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3] 0 10) 15 + 3) = 0) by decide),
        dite_eq_right (show ¬ (aFxAndInt (aFxShrInt (ebml_checked_get_u8_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3]
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3] 0 10) 15 + 2)) 1) 3 = 1) by decide),
        dite_eq_right (show ¬ (aFxAndInt (aFxShrInt (ebml_checked_get_u8_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3]
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed [129, 0, 0, 6, 2, 129, 128, 1, 2, 3] 0 10) 15 + 2)) 1) 3 = 2) by decide)]
    exact h1
  · let bAll1 : List Int := [129, 0, 0, 6, 2, 129, 255] ++ List.replicate 66 7
    have h1 : ebml_checked_scan_ebml_lacing_typed bAll1 5 73 2 0 0 true 68 (by omega) = 0 := by
      have h2 : ebml_checked_scan_ebml_lacing_typed bAll1 6 73 1 1 1 false 67 (by omega) = 0 := by
        have h3 : ebml_checked_scan_ebml_lacing_typed bAll1 7 73 0 65 66 false 66 (by omega) = 0 := by
          rw [ebml_checked_scan_ebml_lacing_typed]; decide
        rw [ebml_checked_scan_ebml_lacing_typed]
        simp only [show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((67 : Int) ≤ 0) by omega, show ¬ ((6 : Int) ≥ 73) by omega,
                   show ebml_checked_ebml_lacing_step_typed bAll1 6 73 1 false = 1041 by decide,
                   show ebml_checked_div_pos_typed 1041 16 = 65 by decide, show (6 + aFxAndInt 1041 15 : Int) = 7 by decide,
                   show ¬ ((1041 : Int) < 0) by omega, show ¬ ((65 : Int) > (73 - 7) - 1) by omega,
                   show (1 - 1 : Int) = 0 from rfl, show (1 + 65 : Int) = 66 from rfl, show (67 - 1 : Int) = 66 from rfl,
                   ↓reduceDIte]
        exact h3
      rw [ebml_checked_scan_ebml_lacing_typed]
      simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((68 : Int) ≤ 0) by omega, show ¬ ((5 : Int) ≥ 73) by omega,
                 show ebml_checked_ebml_lacing_step_typed bAll1 5 73 0 true = 17 by decide,
                 show ebml_checked_div_pos_typed 17 16 = 1 by decide, show (5 + aFxAndInt 17 15 : Int) = 6 by decide,
                 show ¬ ((17 : Int) < 0) by omega, show ¬ ((1 : Int) > (73 - 6) - 0) by omega,
                 show (2 - 1 : Int) = 1 from rfl, show (0 + 1 : Int) = 1 from rfl, show (68 - 1 : Int) = 67 from rfl,
                 ↓reduceDIte]
      exact h2
    change ebml_checked_validate_block_payload_typed bAll1 0 73 1024 true false 0 0 0 0 0 0 = 0
    unfold ebml_checked_validate_block_payload_typed
    rw [dite_eq_right (show ¬ (((decide ((73 - 0 : Int) < 4)) || (decide ((73 - 0 : Int) > 1024))) = true) by decide),
        dite_eq_right (show ¬ (ebml_checked_read_vint_raw_packed_typed bAll1 0 73 < 0) by decide),
        dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed bAll1 0 73) 16 ≤ 0) by decide),
        dite_eq_right (show ¬ (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed bAll1 0 73) 15 + 3 > 73) by decide),
        dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed bAll1 0 73) 16 > 150) by decide),
        dite_eq_right (show ¬ ((!(decide (aFxAndInt (ebml_checked_get_u8_typed bAll1
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed bAll1 0 73) 15 + 2))
                                (if _h : true = true then 112 else 241) = 0))) = true) by decide),
        dite_eq_right (show ¬ ((!(ebml_checked_block_track_ok_p_typed false 0 0 0 0 0 0
                                (ebml_checked_div_pos_typed (ebml_checked_read_vint_raw_packed_typed bAll1 0 73) 16)
                                (aFxAndInt (aFxShrInt (ebml_checked_get_u8_typed bAll1
                                  (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed bAll1 0 73) 15 + 2)) 1) 3))) = true) by decide),
        dite_eq_right (show ¬ (aFxAndInt (aFxShrInt (ebml_checked_get_u8_typed bAll1
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed bAll1 0 73) 15 + 2)) 1) 3 = 0) by decide),
        dite_eq_right (show ¬ (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed bAll1 0 73) 15 + 3 ≥ 73) by decide),
        dite_eq_right (show ¬ (ebml_checked_get_u8_typed bAll1
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed bAll1 0 73) 15 + 3) = 0) by decide),
        dite_eq_right (show ¬ (aFxAndInt (aFxShrInt (ebml_checked_get_u8_typed bAll1
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed bAll1 0 73) 15 + 2)) 1) 3 = 1) by decide),
        dite_eq_right (show ¬ (aFxAndInt (aFxShrInt (ebml_checked_get_u8_typed bAll1
                                (0 + aFxAndInt (ebml_checked_read_vint_raw_packed_typed bAll1 0 73) 15 + 2)) 1) 3 = 2) by decide)]
    simp only [show ebml_checked_read_vint_raw_packed_typed bAll1 0 73 = 17 by decide,
               show aFxAndInt 17 15 = 1 by decide,
               show ebml_checked_get_u8_typed bAll1 (0 + 1 + 3) = 2 by decide]
    exact h1
  · dsimp only
    let bgOk : List Int := [160, 139, 161, 137, 129, 0, 0, 4, 1, 10, 11, 12, 13]
    have hmw : ebml_checked_meta_write_typed ebml_checked_ebml_meta_new_typed 0 1 1 1 8 0 0 0 0 0 =
        [0, 1, 1, 1, 8, 0, 0, 0, 0, 0] := by decide
    have hbg : ebml_checked_scan_blockgroup_loop_typed bgOk 2 13 8 64 8 1024 false 0 0 0 0 0 0 0
                 [0, 1, 1, 1, 8, 0, 0, 0, 0, 1] 11 (by omega) =
               [0, 1, 1, 1, 8, 0, 0, 0, 1, 2] := by
      have hbg1 : ebml_checked_scan_blockgroup_loop_typed bgOk 13 13 8 64 8 1024 false 0 0 0 0 0 0 1
                    [0, 1, 1, 1, 8, 0, 0, 0, 1, 2] 10 (by omega) =
                  [0, 1, 1, 1, 8, 0, 0, 0, 1, 2] := by
        rw [ebml_checked_scan_blockgroup_loop_typed]; decide
      rw [ebml_checked_scan_blockgroup_loop_typed]
      rw [dite_eq_right (show ¬ ((2 : Int) ≥ 13) by omega), dite_eq_right (show ¬ ((11 : Int) ≤ 0) by omega),
          dite_eq_right (by decide),
          dite_eq_right (show ¬ (ebml_checked_ebml_read_vint_id_at_typed bgOk 2 13 < 0) by decide),
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed bgOk (2 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed bgOk 2 13) 7) 13 8 < -100) by decide),
          dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed bgOk (2 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed bgOk 2 13) 7) 13 8 < 0) by decide),
          dite_eq_right (by decide),
          dite_eq_left (show ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed bgOk 2 13) 8 = 161 by decide),
          dite_eq_right (show ¬ ((0 : Int) ≥ 1) by omega),
          dite_eq_right (by decide)]
      have h1 : 2 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed bgOk 2 13) 7 +
                aFxAndInt (ebml_checked_read_size_packed_typed bgOk (2 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed bgOk 2 13) 7) 13 8) 15 +
                ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed bgOk (2 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed bgOk 2 13) 7) 13 8) 16 = 13 := by decide
      have h2 : ebml_checked_inc_i64_typed (ebml_checked_inc_i64_typed [0, 1, 1, 1, 8, 0, 0, 0, 0, 1] 9) 8 =
                [0, 1, 1, 1, 8, 0, 0, 0, 1, 2] := by decide
      rw [h1, h2]; exact hbg1
    have hcl1 : ebml_checked_scan_cluster_loop_typed bgOk 13 13 8 64 8 1024 false true false 0 0 0 0 0 0
                  [0, 1, 1, 1, 8, 0, 0, 0, 1, 2] 12 (by omega) =
                [0, 1, 1, 1, 8, 13, 0, 0, 1, 2] := by
      rw [ebml_checked_scan_cluster_loop_typed]; decide
    have hdp : 0 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed bgOk 0 13) 7 +
               aFxAndInt (ebml_checked_read_size_packed_typed bgOk (0 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed bgOk 0 13) 7) 13 8) 15 = 2 := by decide
    have hsz : ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed bgOk (0 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed bgOk 0 13) 7) 13 8) 16 = 11 := by decide
    have hm1 : ebml_checked_inc_i64_typed [0, 1, 1, 1, 8, 0, 0, 0, 0, 0] 9 = [0, 1, 1, 1, 8, 0, 0, 0, 0, 1] := by decide
    have hstep := (((ebml_cluster_scanner_universal bgOk [0, 1, 1, 1, 8, 0, 0, 0, 0, 0] 0 0 13 8 64 8 1024 0 0 0 0 0 0 13 false true false (by omega) (by decide)).2.2.2.2.2.2
      (by omega) (by omega) (by omega) (by decide) (by decide) (Or.inl rfl)).2.2.2.1 (by decide) (by decide) (by decide) (by decide)).2
    have hmOk : ebml_checked_scan_cluster_loop_typed bgOk 0 13 8 64 8 1024 false true false 0 0 0 0 0 0
                  (ebml_checked_meta_write_typed ebml_checked_ebml_meta_new_typed 0 1 1 1 8 0 0 0 0 0) 13 (by omega) =
                [0, 1, 1, 1, 8, 13, 0, 0, 1, 2] := by
      rw [hmw]
      have hstep' := hstep (by simp only [hdp, hsz, hm1, show (2 + 11 : Int) = 13 from rfl, hbg]; decide)
      rw [hstep']; simp only [hdp, hsz, hm1, show (2 + 11 : Int) = 13 from rfl, hbg]; exact hcl1
    rw [hmOk]; decide
  · dsimp only
    let bgBad : List Int := [160, 138, 161, 136, 129, 0, 0, 4, 1, 10, 11, 12]
    have hmw : ebml_checked_meta_write_typed ebml_checked_ebml_meta_new_typed 0 1 1 1 8 0 0 0 0 0 =
        [0, 1, 1, 1, 8, 0, 0, 0, 0, 0] := by decide
    have hbg : ebml_checked_scan_blockgroup_loop_typed bgBad 2 12 8 64 8 1024 false 0 0 0 0 0 0 0
                 [0, 1, 1, 1, 8, 0, 0, 0, 0, 1] 10 (by omega) =
               [-8, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
      rw [ebml_checked_scan_blockgroup_loop_typed]; decide
    have hdp : 0 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed bgBad 0 12) 7 +
               aFxAndInt (ebml_checked_read_size_packed_typed bgBad (0 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed bgBad 0 12) 7) 12 8) 15 = 2 := by decide
    have hsz : ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed bgBad (0 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed bgBad 0 12) 7) 12 8) 16 = 10 := by decide
    have hm1 : ebml_checked_inc_i64_typed [0, 1, 1, 1, 8, 0, 0, 0, 0, 0] 9 = [0, 1, 1, 1, 8, 0, 0, 0, 0, 1] := by decide
    have hstep := (((ebml_cluster_scanner_universal bgBad [0, 1, 1, 1, 8, 0, 0, 0, 0, 0] 0 0 12 8 64 8 1024 0 0 0 0 0 0 12 false true false (by omega) (by decide)).2.2.2.2.2.2
      (by omega) (by omega) (by omega) (by decide) (by decide) (Or.inl rfl)).2.2.2.1 (by decide) (by decide) (by decide) (by decide)).1
    rw [hmw, hstep (by simp only [hdp, hsz, hm1, show (2 + 10 : Int) = 12 from rfl, hbg]; decide)]
    simp only [hdp, hsz, hm1, show (2 + 10 : Int) = 12 from rfl, hbg]; decide
  · dsimp only
    let bgEmpty : List Int := [160, 128]
    have hmw : ebml_checked_meta_write_typed ebml_checked_ebml_meta_new_typed 0 1 1 1 8 0 0 0 0 0 =
        [0, 1, 1, 1, 8, 0, 0, 0, 0, 0] := by decide
    have hbg : ebml_checked_scan_blockgroup_loop_typed bgEmpty 2 2 8 64 8 1024 false 0 0 0 0 0 0 0
                 [0, 1, 1, 1, 8, 0, 0, 0, 0, 1] 0 (by omega) =
               [-8, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
      rw [ebml_checked_scan_blockgroup_loop_typed]; decide
    have hdp : 0 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed bgEmpty 0 2) 7 +
               aFxAndInt (ebml_checked_read_size_packed_typed bgEmpty (0 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed bgEmpty 0 2) 7) 2 8) 15 = 2 := by decide
    have hsz : ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed bgEmpty (0 + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed bgEmpty 0 2) 7) 2 8) 16 = 0 := by decide
    have hm1 : ebml_checked_inc_i64_typed [0, 1, 1, 1, 8, 0, 0, 0, 0, 0] 9 = [0, 1, 1, 1, 8, 0, 0, 0, 0, 1] := by decide
    have hstep := (((ebml_cluster_scanner_universal bgEmpty [0, 1, 1, 1, 8, 0, 0, 0, 0, 0] 0 0 2 8 64 8 1024 0 0 0 0 0 0 2 false true false (by omega) (by decide)).2.2.2.2.2.2
      (by omega) (by omega) (by omega) (by decide) (by decide) (Or.inl rfl)).2.2.2.1 (by decide) (by decide) (by decide) (by decide)).1
    rw [hmw, hstep (by simp only [hdp, hsz, hm1, show (2 + 0 : Int) = 2 from rfl, hbg]; decide)]
    simp only [hdp, hsz, hm1, show (2 + 0 : Int) = 2 from rfl, hbg]; decide

private theorem validate_into_to_seg_finish (buf m1 : List Int)
    (end_v flags max_e max_t max_d max_bb hdata hs sp sdata send : Int)
    (hcb : ebml_checked_check_bounds_typed (aU8VecLenTyped buf) 0 end_v = true)
    (hfl : ebml_checked_ebml_flags_valid_p_typed flags = true)
    (hme : 0 < max_e) (hmt : 0 < max_t) (hmd : 0 < max_d) (hmbb : 0 < max_bb)
    (hmag : ebml_checked_ebml_has_magic_p_typed buf 0 end_v = true) (h4 : 4 < end_v)
    (hhsr0 : 0 ≤ ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8)
    (hhd : 0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8) 15 = hdata)
    (hhs : ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8) 16 = hs)
    (hhs0 : 0 ≤ hs) (hfit : hs ≤ end_v - hdata)
    (hm1 : ∀ hp, ebml_checked_scan_ebml_header_loop_typed buf hdata (hdata + hs) max_e max_d 0 0 1 1 1 8 1
                   ebml_checked_ebml_meta_new_typed hs hp = m1)
    (hm1ok : 0 ≤ ebml_checked_get_i64_typed m1 0)
    (hdk1 : ebml_checked_flag_set_p_typed flags 1 = false ∨ ebml_checked_get_i64_typed m1 1 = 1)
    (hdk2 : ebml_checked_flag_set_p_typed flags 2 = false ∨ ebml_checked_get_i64_typed m1 1 = 1 ∨ ebml_checked_get_i64_typed m1 1 = 2)
    (hhend : hdata + hs < end_v)
    (hsidr : 0 ≤ ebml_checked_ebml_read_vint_id_at_typed buf (hdata + hs) end_v)
    (hsid : ebml_checked_div_pos_typed (ebml_checked_ebml_read_vint_id_at_typed buf (hdata + hs) end_v) 8 = 408125543)
    (hsp : hdata + hs + aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf (hdata + hs) end_v) 7 = sp)
    (hec : ebml_checked_get_i64_typed m1 9 < max_e)
    (hssr0 : 0 ≤ ebml_checked_read_size_packed_typed buf sp end_v (ebml_checked_get_i64_typed m1 4))
    (hsdata : sp + aFxAndInt (ebml_checked_read_size_packed_typed buf sp end_v (ebml_checked_get_i64_typed m1 4)) 15 = sdata)
    (hsend : sdata + ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf sp end_v (ebml_checked_get_i64_typed m1 4)) 16 = send)
    (hsfit : ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf sp end_v (ebml_checked_get_i64_typed m1 4)) 16 ≤ end_v - sdata)
    (hsge : sdata ≤ send) :
    ebml_checked_ebml_validate_typed buf 0 end_v flags max_e max_t max_d max_bb =
      ebml_checked_ebml_meta_rc_typed
        (ebml_checked_scan_segment_loop_typed buf sdata sdata send end_v flags
          (ebml_checked_get_i64_typed m1 4) max_e max_t max_d max_bb 0 0 0 0 0 0 0 false
          (ebml_checked_inc_i64_typed m1 9) (send - sdata) (by omega)) := by
  unfold ebml_checked_ebml_validate_typed ebml_checked_ebml_validate_into_typed
  have hc1 : ¬ ((if _h : (!(ebml_checked_check_bounds_typed (aU8VecLenTyped buf) 0 end_v)) = true then true
                 else if _h : (!(ebml_checked_ebml_flags_valid_p_typed flags)) = true then true
                 else if _h : max_e ≤ 0 then true else if _h : max_t ≤ 0 then true
                 else if _h : max_d ≤ 0 then true else decide (max_bb ≤ 0)) = true) := by
    rw [hcb, hfl]
    simp only [Bool.not_true, Bool.false_eq_true, show ¬ (max_e ≤ 0) by omega,
               show ¬ (max_t ≤ 0) by omega, show ¬ (max_d ≤ 0) by omega, ↓reduceDIte, decide_eq_true_eq]
    omega
  have hc2 : ¬ (((!(ebml_checked_ebml_has_magic_p_typed buf 0 end_v)) || (decide ((0 + 4 : Int) ≥ end_v))) = true) := by
    rw [hmag]; simp only [Bool.not_true, Bool.false_or, decide_eq_true_eq]; omega
  rw [dite_eq_right (show ¬ (aI64VecLenTyped ebml_checked_ebml_meta_new_typed < 10) by decide),
      dite_eq_right hc1, dite_eq_right hc2,
      dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8 < -100) by omega),
      dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8 < 0) by omega),
      dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8) 16 >
                             end_v - (0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8) 15)) by rw [hhd, hhs]; omega)]
  dsimp only
  have hm1' : ∀ hp, ebml_checked_scan_ebml_header_loop_typed buf
      (0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8) 15)
      (0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8) 15 +
       ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8) 16)
      max_e max_d 0 0 1 1 1 8 1 ebml_checked_ebml_meta_new_typed
      (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8) 16) hp = m1 := fun _ => by
    simp only [hhd, hhs]; exact hm1 hhs0
  have hdk1f : ¬ (((ebml_checked_flag_set_p_typed flags 1) && (!(decide (ebml_checked_get_i64_typed m1 1 = 1)))) = true) := by
    rcases hdk1 with h | h
    · rw [h]; simp
    · rw [h]; simp
  have hdk2f : ¬ ((((ebml_checked_flag_set_p_typed flags 2) && (!(decide (ebml_checked_get_i64_typed m1 1 = 1)))) &&
                   (!(decide (ebml_checked_get_i64_typed m1 1 = 2)))) = true) := by
    rcases hdk2 with h | h | h
    · rw [h]; simp
    · rw [h]; simp
    · rw [h]; simp
  rw [dite_eq_right (by rw [hm1']; omega),
      dite_eq_right (by rw [hm1']; exact hdk1f),
      dite_eq_right (by rw [hm1']; exact hdk2f),
      dite_eq_right (by rw [hhd, hhs]; omega),
      dite_eq_right (by rw [hhd, hhs]; omega),
      dite_eq_right (by rw [hhd, hhs, hsid]; decide),
      dite_eq_right (by rw [hm1']; omega)]
  have hssr_eq : ebml_checked_read_size_packed_typed buf
      (0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8) 15 +
       ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8) 16 +
       aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf
         (0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8) 15 +
          ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8) 16) end_v) 7)
      end_v
      (ebml_checked_get_i64_typed (ebml_checked_scan_ebml_header_loop_typed buf
        (0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8) 15)
        (0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8) 15 +
         ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8) 16)
        max_e max_d 0 0 1 1 1 8 1 ebml_checked_ebml_meta_new_typed
        (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8) 16)
        (by rw [hhs]; exact hhs0)) 4) =
      ebml_checked_read_size_packed_typed buf sp end_v (ebml_checked_get_i64_typed m1 4) := by
    rw [hm1', hhd, hhs, hsp]
  have hsunk_f : decide (ebml_checked_read_size_packed_typed buf sp end_v (ebml_checked_get_i64_typed m1 4) < -100) = false := by
    simp only [decide_eq_false_iff_not]; omega
  rw [dite_eq_right (by rw [hssr_eq]; omega),
      dite_eq_right (by rw [hssr_eq, dite_eq_right (by omega)]; decide),
      dite_eq_right (by rw [hssr_eq, hsunk_f]; simp only [Bool.not_false, Bool.true_and, Bool.false_eq_true, ↓reduceDIte, decide_eq_true_eq]; rw [hhd, hhs, hsp, hsdata]; omega),
      dite_eq_right (by rw [hssr_eq, hsunk_f]; simp only [Bool.false_eq_true, ↓reduceDIte]; rw [hhd, hhs, hsp, hsdata, hsend]; omega)]
  have hsp' : 0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8) 15 +
              ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8) 16 +
              aFxAndInt (ebml_checked_ebml_read_vint_id_at_typed buf
                (0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8) 15 +
                 ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed buf (0 + 4) end_v 8) 16) end_v) 7 = sp := by
    rw [hhd, hhs, hsp]
  simp only [hssr_eq, hsunk_f, hm1', hsp', Bool.false_eq_true, ↓reduceDIte, hsdata, hsend]

/-- 27. Concrete anti-CVE rejection witness covering ALL 12 error codes (`-1` through `-12`),
    plus RFC 9559 s4.2 legal 1-byte Element ID `0x80` (`1025`) and full 64-bit `TrackUID` acceptance. -/
theorem witness_ebml_anti_cve_error_codes :
    ebml_checked_ebml_read_vint_id_at_typed [128] 0 1 = 1025 ∧
    ebml_checked_bytes_any_nonzero_p_typed [175, 166, 212, 249, 190, 9, 239, 246] 0 8 = true ∧
    ebml_checked_bytes_any_nonzero_p_typed [0, 0, 0, 0, 0, 0, 0, 0] 0 8 = false ∧
    ebml_checked_ebml_validate_typed [26, 69, 223, 163, 128] 0 5 32 64 4 8 1024 = -1 ∧
    ebml_checked_ebml_validate_typed [0, 0, 0, 0, 0] 0 5 0 64 4 8 1024 = -2 ∧
    ebml_checked_ebml_read_vint_id_at_typed [0] 0 1 = -3 ∧
    ebml_checked_ebml_read_vint_id_at_typed [64, 0] 0 2 = -3 ∧
    ebml_checked_ebml_read_vint_id_at_typed [255] 0 1 = -3 ∧
    ebml_checked_ebml_read_vint_size_at_typed [0] 0 1 8 = -4 ∧
    ebml_checked_ebml_validate_typed [26, 69, 223, 163, 255] 0 5 0 64 4 8 1024 = -5 ∧
    ebml_checked_ebml_validate_typed [26, 69, 223, 163, 128] 0 5 0 64 4 8 1024 = -6 ∧
    ebml_checked_ebml_validate_typed witnessWebmHdrOnlyBuf 0 12 0 64 4 8 1024 = -7 ∧
    ebml_checked_ebml_validate_typed witnessMkvHdrOnlyBuf 0 16 1 64 4 8 1024 = -8 ∧
    ebml_checked_ebml_validate_typed witnessWebmHdrOnlyBuf 0 12 0 1 4 8 1024 = -9 ∧
    ebml_checked_ebml_validate_typed witnessWebmTrailBuf 0 18 16 64 4 8 1024 = -10 ∧
    ebml_checked_ebml_meta_rc_typed
      (ebml_checked_scan_cluster_loop_typed [231, 137, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 11 8 64 8 1024 false false false 0 0 0 0 0 0
        ebml_checked_ebml_meta_new_typed 11 (by omega)) = -11 ∧
    ebml_checked_ebml_encode_webm_single_block_check_typed 10 0 1 1 3 0 3 = -12 := by
  refine ⟨by decide, by decide, by decide, by decide, by decide, by decide, by decide, by decide,
          by decide, by decide, ?_, ?_, ?_, ?_, ?_, ?_, by decide⟩
  · -- -6 empty EBML Header missing DocType
    have hhd : 0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed [26, 69, 223, 163, 128] (0 + 4) 5 8) 15 = 5 := by decide
    have hhs : ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed [26, 69, 223, 163, 128] (0 + 4) 5 8) 16 = 0 := by decide
    unfold ebml_checked_ebml_validate_typed ebml_checked_ebml_validate_into_typed
    rw [dite_eq_right (show ¬ (aI64VecLenTyped ebml_checked_ebml_meta_new_typed < 10) by decide),
        dite_eq_right (show ¬ ((if _h : (!(ebml_checked_check_bounds_typed (aU8VecLenTyped [26, 69, 223, 163, 128]) 0 5)) = true then true
                                else if _h : (!(ebml_checked_ebml_flags_valid_p_typed 0)) = true then true
                                else if _h : (64 : Int) ≤ 0 then true else if _h : (4 : Int) ≤ 0 then true
                                else if _h : (8 : Int) ≤ 0 then true else decide ((1024 : Int) ≤ 0)) = true) by decide),
        dite_eq_right (show ¬ (((!(ebml_checked_ebml_has_magic_p_typed [26, 69, 223, 163, 128] 0 5)) || (decide ((0 + 4 : Int) ≥ 5))) = true) by decide),
        dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed [26, 69, 223, 163, 128] (0 + 4) 5 8 < -100) by decide),
        dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed [26, 69, 223, 163, 128] (0 + 4) 5 8 < 0) by decide),
        dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed [26, 69, 223, 163, 128] (0 + 4) 5 8) 16 >
                               5 - (0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed [26, 69, 223, 163, 128] (0 + 4) 5 8) 15)) by decide)]
    have hfail := ((ebml_scan_header_loop_universal [26, 69, 223, 163, 128] ebml_checked_ebml_meta_new_typed
      5 (5 + 0) 64 8 0 0 1 1 1 8 1 0 (by omega) (by decide)).1 (by omega)).1 (Or.inl (by decide))
    have hlt : ebml_checked_get_i64_typed
        (ebml_checked_scan_ebml_header_loop_typed [26, 69, 223, 163, 128]
          (0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed [26, 69, 223, 163, 128] (0 + 4) 5 8) 15)
          (0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed [26, 69, 223, 163, 128] (0 + 4) 5 8) 15 +
           ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed [26, 69, 223, 163, 128] (0 + 4) 5 8) 16)
          64 8 0 0 1 1 1 8 1 ebml_checked_ebml_meta_new_typed
          (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed [26, 69, 223, 163, 128] (0 + 4) 5 8) 16)
          (by decide)) 0 < 0 := by
      simp only [hhd, hhs]; rw [ebml_checked_scan_ebml_header_loop_typed]; decide
    rw [dite_eq_left hlt]; simp only [hhd, hhs]; exact hfail
  · -- -7 missing Segment after valid EBML Header
    have hdt : ebml_checked_classify_doctype_typed witnessWebmHdrOnlyBuf 8 4 = 1 :=
      (ebml_doctype_and_ascii_printable_universal witnessWebmHdrOnlyBuf 8 4).2.2.2.2.2.1
        (Or.inl rfl) (by decide) (by decide) (by decide) (by decide)
    have hhdr := header_webm_step witnessWebmHdrOnlyBuf (by decide) (by decide) hdt
    have hhd : 0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed witnessWebmHdrOnlyBuf (0 + 4) 12 8) 15 = 5 := by decide
    have hhs : ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed witnessWebmHdrOnlyBuf (0 + 4) 12 8) 16 = 7 := by decide
    have hm1eq : ebml_checked_scan_ebml_header_loop_typed witnessWebmHdrOnlyBuf
          (0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed witnessWebmHdrOnlyBuf (0 + 4) 12 8) 15)
          (0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed witnessWebmHdrOnlyBuf (0 + 4) 12 8) 15 +
           ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed witnessWebmHdrOnlyBuf (0 + 4) 12 8) 16)
          64 8 0 0 1 1 1 8 1 ebml_checked_ebml_meta_new_typed
          (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed witnessWebmHdrOnlyBuf (0 + 4) 12 8) 16)
          (by decide) =
        ebml_checked_meta_write_typed ebml_checked_ebml_meta_new_typed 0 1 1 1 8 12 0 0 0 2 := by
      simp only [hhd, hhs]; exact hhdr
    unfold ebml_checked_ebml_validate_typed ebml_checked_ebml_validate_into_typed
    rw [dite_eq_right (show ¬ (aI64VecLenTyped ebml_checked_ebml_meta_new_typed < 10) by decide),
        dite_eq_right (show ¬ ((if _h : (!(ebml_checked_check_bounds_typed (aU8VecLenTyped witnessWebmHdrOnlyBuf) 0 12)) = true then true
                                else if _h : (!(ebml_checked_ebml_flags_valid_p_typed 0)) = true then true
                                else if _h : (64 : Int) ≤ 0 then true else if _h : (4 : Int) ≤ 0 then true
                                else if _h : (8 : Int) ≤ 0 then true else decide ((1024 : Int) ≤ 0)) = true) by decide),
        dite_eq_right (show ¬ (((!(ebml_checked_ebml_has_magic_p_typed witnessWebmHdrOnlyBuf 0 12)) || (decide ((0 + 4 : Int) ≥ 12))) = true) by decide),
        dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed witnessWebmHdrOnlyBuf (0 + 4) 12 8 < -100) by decide),
        dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed witnessWebmHdrOnlyBuf (0 + 4) 12 8 < 0) by decide),
        dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed witnessWebmHdrOnlyBuf (0 + 4) 12 8) 16 >
                               12 - (0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed witnessWebmHdrOnlyBuf (0 + 4) 12 8) 15)) by decide)]
    dsimp only; rw [hm1eq]
    rw [dite_eq_right (show ¬ (ebml_checked_get_i64_typed (ebml_checked_meta_write_typed ebml_checked_ebml_meta_new_typed 0 1 1 1 8 12 0 0 0 2) 0 < 0) by decide),
        dite_eq_right (show ¬ (((ebml_checked_flag_set_p_typed 0 1) && (!(decide (ebml_checked_get_i64_typed (ebml_checked_meta_write_typed ebml_checked_ebml_meta_new_typed 0 1 1 1 8 12 0 0 0 2) 1 = 1)))) = true) by decide),
        dite_eq_right (show ¬ ((((ebml_checked_flag_set_p_typed 0 2) && (!(decide (ebml_checked_get_i64_typed (ebml_checked_meta_write_typed ebml_checked_ebml_meta_new_typed 0 1 1 1 8 12 0 0 0 2) 1 = 1)))) &&
                                (!(decide (ebml_checked_get_i64_typed (ebml_checked_meta_write_typed ebml_checked_ebml_meta_new_typed 0 1 1 1 8 12 0 0 0 2) 1 = 2)))) = true) by decide),
        dite_eq_left (by rw [hhd, hhs]; omega)]
    exact meta_fail_rc _ (-7) (by decide)
  · -- -8 WebM DocType policy violation (`flags = 1` on Matroska)
    have hdt : ebml_checked_classify_doctype_typed witnessMkvHdrOnlyBuf 8 8 = 2 :=
      (ebml_doctype_and_ascii_printable_universal witnessMkvHdrOnlyBuf 8 8).2.2.2.2.2.2 (Or.inl rfl)
        (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
    have hhdr := header_mkv_step witnessMkvHdrOnlyBuf (by decide) (by decide) hdt
    have hhd : 0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed witnessMkvHdrOnlyBuf (0 + 4) 16 8) 15 = 5 := by decide
    have hhs : ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed witnessMkvHdrOnlyBuf (0 + 4) 16 8) 16 = 11 := by decide
    have hm1eq : ebml_checked_scan_ebml_header_loop_typed witnessMkvHdrOnlyBuf
          (0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed witnessMkvHdrOnlyBuf (0 + 4) 16 8) 15)
          (0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed witnessMkvHdrOnlyBuf (0 + 4) 16 8) 15 +
           ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed witnessMkvHdrOnlyBuf (0 + 4) 16 8) 16)
          64 8 0 0 1 1 1 8 1 ebml_checked_ebml_meta_new_typed
          (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed witnessMkvHdrOnlyBuf (0 + 4) 16 8) 16)
          (by decide) =
        ebml_checked_meta_write_typed ebml_checked_ebml_meta_new_typed 0 2 1 1 8 16 0 0 0 2 := by
      simp only [hhd, hhs]; exact hhdr
    unfold ebml_checked_ebml_validate_typed ebml_checked_ebml_validate_into_typed
    rw [dite_eq_right (show ¬ (aI64VecLenTyped ebml_checked_ebml_meta_new_typed < 10) by decide),
        dite_eq_right (show ¬ ((if _h : (!(ebml_checked_check_bounds_typed (aU8VecLenTyped witnessMkvHdrOnlyBuf) 0 16)) = true then true
                                else if _h : (!(ebml_checked_ebml_flags_valid_p_typed 1)) = true then true
                                else if _h : (64 : Int) ≤ 0 then true else if _h : (4 : Int) ≤ 0 then true
                                else if _h : (8 : Int) ≤ 0 then true else decide ((1024 : Int) ≤ 0)) = true) by decide),
        dite_eq_right (show ¬ (((!(ebml_checked_ebml_has_magic_p_typed witnessMkvHdrOnlyBuf 0 16)) || (decide ((0 + 4 : Int) ≥ 16))) = true) by decide),
        dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed witnessMkvHdrOnlyBuf (0 + 4) 16 8 < -100) by decide),
        dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed witnessMkvHdrOnlyBuf (0 + 4) 16 8 < 0) by decide),
        dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed witnessMkvHdrOnlyBuf (0 + 4) 16 8) 16 >
                               16 - (0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed witnessMkvHdrOnlyBuf (0 + 4) 16 8) 15)) by decide)]
    dsimp only; rw [hm1eq]
    rw [dite_eq_right (show ¬ (ebml_checked_get_i64_typed (ebml_checked_meta_write_typed ebml_checked_ebml_meta_new_typed 0 2 1 1 8 16 0 0 0 2) 0 < 0) by decide),
        dite_eq_left (show ((ebml_checked_flag_set_p_typed 1 1) && (!(decide (ebml_checked_get_i64_typed (ebml_checked_meta_write_typed ebml_checked_ebml_meta_new_typed 0 2 1 1 8 16 0 0 0 2) 1 = 1)))) = true by decide)]
    exact meta_fail_rc _ (-8) (by decide)
  · -- -9 max-elements exceeded (`max-elements = 1`)
    have hhd : 0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed witnessWebmHdrOnlyBuf (0 + 4) 12 8) 15 = 5 := by decide
    have hhs : ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed witnessWebmHdrOnlyBuf (0 + 4) 12 8) 16 = 7 := by decide
    unfold ebml_checked_ebml_validate_typed ebml_checked_ebml_validate_into_typed
    rw [dite_eq_right (show ¬ (aI64VecLenTyped ebml_checked_ebml_meta_new_typed < 10) by decide),
        dite_eq_right (show ¬ ((if _h : (!(ebml_checked_check_bounds_typed (aU8VecLenTyped witnessWebmHdrOnlyBuf) 0 12)) = true then true
                                else if _h : (!(ebml_checked_ebml_flags_valid_p_typed 0)) = true then true
                                else if _h : (1 : Int) ≤ 0 then true else if _h : (4 : Int) ≤ 0 then true
                                else if _h : (8 : Int) ≤ 0 then true else decide ((1024 : Int) ≤ 0)) = true) by decide),
        dite_eq_right (show ¬ (((!(ebml_checked_ebml_has_magic_p_typed witnessWebmHdrOnlyBuf 0 12)) || (decide ((0 + 4 : Int) ≥ 12))) = true) by decide),
        dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed witnessWebmHdrOnlyBuf (0 + 4) 12 8 < -100) by decide),
        dite_eq_right (show ¬ (ebml_checked_read_size_packed_typed witnessWebmHdrOnlyBuf (0 + 4) 12 8 < 0) by decide),
        dite_eq_right (show ¬ (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed witnessWebmHdrOnlyBuf (0 + 4) 12 8) 16 >
                               12 - (0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed witnessWebmHdrOnlyBuf (0 + 4) 12 8) 15)) by decide)]
    have hfail := (ebml_scan_header_loop_universal witnessWebmHdrOnlyBuf ebml_checked_ebml_meta_new_typed
      5 (5 + 7) 1 8 0 0 1 1 1 8 1 7 (by omega) (by decide)).2.2.1 (by omega) (by omega) (Or.inr (by omega))
    have hlt : ebml_checked_get_i64_typed
        (ebml_checked_scan_ebml_header_loop_typed witnessWebmHdrOnlyBuf
          (0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed witnessWebmHdrOnlyBuf (0 + 4) 12 8) 15)
          (0 + 4 + aFxAndInt (ebml_checked_read_size_packed_typed witnessWebmHdrOnlyBuf (0 + 4) 12 8) 15 +
           ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed witnessWebmHdrOnlyBuf (0 + 4) 12 8) 16)
          1 8 0 0 1 1 1 8 1 ebml_checked_ebml_meta_new_typed
          (ebml_checked_div_pos_typed (ebml_checked_read_size_packed_typed witnessWebmHdrOnlyBuf (0 + 4) 12 8) 16)
          (by decide)) 0 < 0 := by
      simp only [hhd, hhs]; rw [ebml_checked_scan_ebml_header_loop_typed]; decide
    rw [dite_eq_left hlt]; simp only [hhd, hhs]; exact hfail
  · -- -10 trailing byte under FLAG-FORBID-TRAILING (`flags = 16`)
    have hdt : ebml_checked_classify_doctype_typed witnessWebmTrailBuf 8 4 = 1 :=
      (ebml_doctype_and_ascii_printable_universal witnessWebmTrailBuf 8 4).2.2.2.2.2.1
        (Or.inl rfl) (by decide) (by decide) (by decide) (by decide)
    have hhdr := header_webm_step witnessWebmTrailBuf (by decide) (by decide) hdt
    have hto := validate_into_to_seg_finish witnessWebmTrailBuf [0, 1, 1, 1, 8, 12, 0, 0, 0, 2]
      18 16 64 4 8 1024 5 7 16 17 17
      (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)
      (by decide) (by omega) (by decide) (by decide) (by decide) (by omega) (by omega)
      (fun _ => by rw [show (5 + 7 : Int) = 12 from rfl, hhdr]; decide) (by decide) (Or.inl (by decide)) (Or.inl (by decide))
      (by omega) (by decide) (by decide) (by decide) (by decide) (by decide)
      (by decide) (by decide) (by decide) (by omega)
    rw [hto]
    exact (((ebml_segment_scanner_universal witnessWebmTrailBuf _ 0 0 0 0 17 17 17 18 16 8 64 4 8 1024 0 0 0 0 0 0 0 (17 - 17) false false false (by omega) (by decide)).2.2.2.2.2.2.1 (by omega)).2.1 (Or.inl (by decide)) (by decide) (by omega))
  · -- -11 malformed Cluster child framing (`Timestamp` > 8 bytes)
    rw [ebml_checked_scan_cluster_loop_typed]; decide

end EbmlCheckedProof

#print axioms EbmlCheckedProof.ebml_bounds_span_and_arith_universal
#print axioms EbmlCheckedProof.ebml_flags_and_meta_hygiene_universal
#print axioms EbmlCheckedProof.ebml_vint_tables_and_width_universal
#print axioms EbmlCheckedProof.ebml_read_be_and_uint_universal
#print axioms EbmlCheckedProof.ebml_has_magic_iff_universal
#print axioms EbmlCheckedProof.ebml_read_vint_id_at_universal
#print axioms EbmlCheckedProof.ebml_read_vint_size_at_universal
#print axioms EbmlCheckedProof.ebml_doctype_and_ascii_printable_universal
#print axioms EbmlCheckedProof.ebml_header_child_predicates_universal
#print axioms EbmlCheckedProof.ebml_scan_header_loop_universal
#print axioms EbmlCheckedProof.ebml_xiph_lacing_universal
#print axioms EbmlCheckedProof.ebml_ebml_lacing_universal
#print axioms EbmlCheckedProof.ebml_validate_block_payload_universal
#print axioms EbmlCheckedProof.ebml_info_scanner_universal
#print axioms EbmlCheckedProof.ebml_track_entry_scanner_universal
#print axioms EbmlCheckedProof.ebml_tracks_scanner_universal
#print axioms EbmlCheckedProof.ebml_blockgroup_scanner_universal
#print axioms EbmlCheckedProof.ebml_cluster_scanner_universal
#print axioms EbmlCheckedProof.ebml_segment_scanner_universal
#print axioms EbmlCheckedProof.ebml_validate_into_guards_and_policy_universal
#print axioms EbmlCheckedProof.ebml_vint_size_len_and_write_vint_universal
#print axioms EbmlCheckedProof.ebml_encode_webm_single_block_size_check_and_untouched_universal
#print axioms EbmlCheckedProof.ebml_encode_webm_single_block_payload_and_canary_universal
#print axioms EbmlCheckedProof.ebml_err_msg_and_wrappers_universal
#print axioms EbmlCheckedProof.witness_ebml_encode_roundtrip_webm_and_matroska
#print axioms EbmlCheckedProof.witness_ebml_lacing_modes_and_blockgroup
#print axioms EbmlCheckedProof.witness_ebml_anti_cve_error_codes
#print axioms EbmlCheckedProof.ebml_track_number_policy_universal
#print axioms EbmlCheckedProof.ebml_tracks_resume_universal
#print axioms EbmlCheckedProof.ebml_segment_masks_universal
#print axioms EbmlCheckedProof.ebml_opaque_resume_universal
#print axioms EbmlCheckedProof.ebml_unknown_cluster_resume_universal
#print axioms EbmlCheckedProof.ebml_segment_errors_universal
