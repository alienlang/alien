-- @alien-proof: extracted
/-
  Lz4CheckedProof: Mechanically checked Lean 4.36.0 (Init-only, zero custom axioms,
  pure typed extraction) formal proofs for `lib/lz4_checked.aln` (Official LZ4 Frame
  v1.6.4 + Skippable Frames + xxHash32 Header/Block/Content Checksum + Exact Compressed
  LZ4 Block Sequence Bounds Anti-CVE Validator and Canonical Uncompressed Frame Encoder),
  extracted mechanically into `Lz4CheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import AlienTypedPrelude
import Lz4CheckedExtracted

namespace Lz4CheckedProof
open AlienPrelude AlienTypedPrelude Lz4CheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Private Vector, Arithmetic & Bitwise Helpers (Pure Typed Extraction) -/

private theorem lB : (forall a b : Bool, ((a && b) = true) = (a = true /\ b = true)) /\ (forall a b : Bool,
    ((a || b) = true) = (a = true \/ b = true)) /\ (forall b : Bool, ((!b) = true) = (b = false)) /\ (forall b : Bool,
    ((!b) = false) = (b = true)) /\ (forall a b : Bool, ((a && b) = false) = (a = false \/ b = false)) /\ (forall a b :
    Bool, ((a || b) = false) = (a = false /\ b = false)) /\ (forall {p : Prop} [Decidable p], (decide p = true) = p) /\
    (forall {p : Prop} [Decidable p], (decide p = false) = Not p) /\ ((false = true) = False) /\ ((true = false) =
    False) /\ ((!true) = false) /\ ((!false) = true) /\ (forall a b : Prop, (Not (a \/ b)) = (Not a /\ Not b)) /\
    ((Not True) = False) /\ (forall {p : Prop} [Decidable p], (Not (Not p)) = p) :=
  And.intro Bool.and_eq_true (And.intro Bool.or_eq_true (And.intro Bool.not_eq_true' (And.intro Bool.not_eq_false'
    (And.intro (fun a b => propext Bool.and_eq_false_iff) (And.intro (fun a b => propext Bool.or_eq_false_iff)
    (And.intro (fun {_} {_} => decide_eq_true_eq) (And.intro (fun {_} {_} => propext decide_eq_false_iff_not)
    (And.intro Bool.false_eq_true (And.intro Bool.true_eq_false (And.intro Bool.not_true (And.intro Bool.not_false
    (And.intro (fun a b => propext not_or) (And.intro not_true_eq_false (fun {_} {_}
        => propext Decidable.not_not))))))))))))))

private theorem put_i64_len (mt : List Int) (i v : Int) :
    aI64VecLenTyped (lz4_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold lz4_checked_put_i64_typed; split <;> simp only [alien_i64Len_set]

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 <= i) (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (lz4_checked_put_i64_typed mt i v) i = v := by
  unfold lz4_checked_put_i64_typed; split
  . exact alien_i64Ref_set_same mt i v h0 h1
  . simp only [lB] at *; omega

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 <= j) (hne : Ne j i) :
    aI64VecRefTyped (lz4_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold lz4_checked_put_i64_typed; split
  . simp only [lB] at *; exact alien_i64Ref_set_ne mt i j v (by omega) hj hne
  . rfl

private theorem clear_short_meta_len (mt : List Int) (i n rem : Int) (hrem : rem >= 0) :
    aI64VecLenTyped (lz4_checked_clear_short_meta_typed mt i n rem hrem) = aI64VecLenTyped mt := by
  fun_induction lz4_checked_clear_short_meta_typed mt i n rem hrem <;> simp only [put_i64_len, *]

private theorem clear_short_meta_ref_lt (mt : List Int) (i n rem : Int) (hrem : rem >= 0) (j : Int)
    (hj0 : 0 <= j) (hjlt : j < i) :
    aI64VecRefTyped (lz4_checked_clear_short_meta_typed mt i n rem hrem) j = aI64VecRefTyped mt j := by
  fun_induction lz4_checked_clear_short_meta_typed mt i n rem hrem <;> try rfl
  rename_i ih; rw [ih (by omega), put_i64_ref_ne _ _ _ _ hj0 (by omega)]

private theorem clear_short_meta_ref_range (mt : List Int) (i n rem : Int) (hrem : rem >= 0) (j : Int)
    (hi0 : 0 <= i) (hle : n <= aI64VecLenTyped mt) (hrem_ge : n - i <= rem) (hj0 : i <= j) (hj1 : j < n) :
    aI64VecRefTyped (lz4_checked_clear_short_meta_typed mt i n rem hrem) j = -1 := by
  fun_induction lz4_checked_clear_short_meta_typed mt i n rem hrem generalizing j <;> try omega
  rename_i mt1 i1 rem1 hrem1 hlt hpos ih; by_cases hjeq : j = i1
  . rw [hjeq, clear_short_meta_ref_lt _ (i1 + 1) n (rem1 - 1) (by omega) i1 (by omega) (by omega)]
    exact put_i64_ref_same mt1 i1 (-1) hi0 (by omega)
  . have := put_i64_len mt1 i1 (-1); exact ih j (by omega) (by omega) (by omega) (by omega) hj1

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (lz4_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = aI64VecLenTyped mt := by
  have hnn := alien_i64Len_nonneg mt; unfold lz4_checked_meta_write_typed; dsimp only; split
  . exact clear_short_meta_len mt 0 (aI64VecLenTyped mt) (aI64VecLenTyped mt) (by omega)
  . simp only [put_i64_len]

private theorem meta_write_short_ref (mt : List Int) (hlt : aI64VecLenTyped mt < 10)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 j : Int) (hj0 : 0 <= j) (hj1 : j < aI64VecLenTyped mt) :
    aI64VecRefTyped (lz4_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j = -1 := by
  have hnn := alien_i64Len_nonneg mt; unfold lz4_checked_meta_write_typed; dsimp only; rw [dite_eq_left hlt]
  exact clear_short_meta_ref_range mt 0 _ _ (by omega) j (by omega) (by omega) (by omega) hj0 hj1

private theorem meta_write_ref (mt : List Int) (hm : 10 <= aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 <= i) (hi1 : i < 10) :
    aI64VecRefTyped (lz4_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold lz4_checked_meta_write_typed; dsimp only; rw [dite_eq_right (show Not (aI64VecLenTyped mt < 10) by omega)]
  have hc : i = 9 \/ i = 8 \/ i = 7 \/ i = 6 \/ i = 5 \/ i = 4 \/ i = 3 \/ i = 2 \/ i = 1 \/ i = 0 := by omega
  rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
  (repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])) <;>
  (rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]; rfl)

private theorem meta_write_rc (mt : List Int) (hm : 10 <= aI64VecLenTyped mt) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    lz4_checked_lz4_meta_rc_typed (lz4_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = s0 := by
  unfold lz4_checked_lz4_meta_rc_typed lz4_checked_get_i64_typed
  simp only [meta_write_len, show Not (aI64VecLenTyped mt < 10) by omega, reduceDIte,
    show (decide ((0 : Int) >= 0) && decide ((0 : Int) < aI64VecLenTyped mt)) = true by simp only [lB]; omega]
  exact meta_write_ref mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 0 (by omega) (by omega)

private theorem meta_fail_rc_typed (mt : List Int) (e : Int) (hm : 10 <= aI64VecLenTyped mt) :
    lz4_checked_lz4_meta_rc_typed (lz4_checked_meta_fail_typed mt e) =
        e := by exact meta_write_rc mt hm _ _ _ _ _ _ _ _ _ _

private theorem put_u8_len (xs : List Int) (i v : Int) :
    aU8VecLenTyped (lz4_checked_put_u8_typed xs i v) = aU8VecLenTyped xs := by
  unfold lz4_checked_put_u8_typed; split <;> simp only [alien_u8Len_set]

private theorem put_le32_len (xs : List Int) (p v : Int) :
    aU8VecLenTyped (lz4_checked_put_le32_typed xs p v) = aU8VecLenTyped xs := by
  unfold lz4_checked_put_le32_typed; simp only [put_u8_len]

private theorem copy_u8_loop_len (dst : List Int) (doff : Int) (src : List Int) (soff i n rem : Int) (hrem : rem >= 0) :
    aU8VecLenTyped (lz4_checked_copy_u8_loop_typed dst doff src soff i n rem hrem) = aU8VecLenTyped dst := by
  fun_induction lz4_checked_copy_u8_loop_typed dst doff src soff i n rem hrem <;> simp only [put_u8_len, *]

private theorem write_uncomp_blocks_len (dst : List Int) (dp : Int) (src : List Int) (soff left rem : Int)
    (hrem : rem >= 0) :
    aU8VecLenTyped (lz4_checked_write_uncomp_blocks_typed dst dp src soff left rem hrem) = aU8VecLenTyped dst := by
  fun_induction lz4_checked_write_uncomp_blocks_typed dst dp src soff left rem hrem <;> try rfl
  rename_i ih; rw [ih, copy_u8_loop_len, put_le32_len]

private theorem get_u8_bounds (buf : List Int) (i : Int) :
    0 <= lz4_checked_get_u8_typed buf i /\ lz4_checked_get_u8_typed buf i <= 255 := by
  unfold lz4_checked_get_u8_typed; split
  . exact alien_u8Ref_bounds buf i
  . omega

private theorem get_le16_bounds (buf : List Int) (p : Int) :
    0 <= lz4_checked_get_le16_typed buf p /\ lz4_checked_get_le16_typed buf p <= 65535 := by
  have h0 := get_u8_bounds buf p; have h1 := get_u8_bounds buf (p + 1); unfold lz4_checked_get_le16_typed; omega

private theorem get_le32_bounds (buf : List Int) (p : Int) :
    0 <= lz4_checked_get_le32_typed buf p /\ lz4_checked_get_le32_typed buf p <= 4294967295 := by
  have h0 := get_u8_bounds buf p; have h1 := get_u8_bounds buf (p + 1); have h2 := get_u8_bounds buf (p + 2)
  have h3 := get_u8_bounds buf (p + 3); unfold lz4_checked_get_le32_typed; omega

private theorem aFxAndInt_255_bounds (v : Int) : 0 <= aFxAndInt v 255 /\ aFxAndInt v 255 <= 255 :=
  alien_fxAndInt_mask_bounds v 255 (by decide)

private theorem aFxAndInt_u32_bounds (v : Int) : 0 <= aFxAndInt v 4294967295 /\ aFxAndInt v 4294967295 <= 4294967295 :=
  alien_fxAndInt_mask_bounds v 4294967295 (by decide)

private theorem mul32_bounds (a b : Int) :
    0 <= lz4_checked_mul32_typed a b /\ lz4_checked_mul32_typed a b <= 4294967295 := by
  unfold lz4_checked_mul32_typed; exact aFxAndInt_u32_bounds _

private theorem fxWrap_u32 (x : Int) (h0 : 0 <= x) (h1 : x <= 4294967295) : aFxWrap x = x :=
  (alien_fx61_facts (by omega) (by omega)).1

private theorem aFxShrInt_u32_16_bounds (v : Int) (hv0 : 0 <= v) (hv1 : v <= 4294967295) :
    0 <= aFxShrInt v 16 /\ aFxShrInt v 16 <= 4294967295 := by
  unfold aFxShrInt; rw [show (Int.emod (aFxWrap 16) 64).toNat = 16 by decide, fxWrap_u32 v hv0 hv1]; dsimp only
  rw [show ((2 : Int) ^ (16 : Nat)) = 65536 by decide, Int.fdiv_eq_ediv_of_nonneg v (by omega),
    fxWrap_u32 _ (by omega) (by omega)]; omega

private theorem aFxXorInt_u32_bounds (a b : Int) (ha0 : 0 <= a) (ha1 : a <= 4294967295) (hb0 : 0 <= b)
    (hb1 : b <= 4294967295) : 0 <= aFxXorInt a b /\ aFxXorInt a b <= 4294967295 := by
  have hlt : a.toNat ^^^ b.toNat < 2 ^ 32 := Nat.xor_lt_two_pow (n := 32) (by omega) (by omega)
  have hx : 0 <= Int.ofNat (a.toNat ^^^ b.toNat) /\ Int.ofNat (a.toNat ^^^ b.toNat) <= 4294967295 := by
    simp only [Int.ofNat_eq_natCast]; omega
  unfold aFxXorInt; rw [show Int.emod a aFxModVal = a from Int.emod_eq_of_lt ha0 (by unfold aFxModVal; omega),
    show Int.emod b aFxModVal = b from Int.emod_eq_of_lt hb0 (by unfold aFxModVal; omega), fxWrap_u32 _ hx.1 hx.2]
  exact hx

private theorem xxh_avalanche_bounds (h : Int) :
    0 <= lz4_checked_xxh_avalanche_typed h /\ lz4_checked_xxh_avalanche_typed h <= 4294967295 := by
  unfold lz4_checked_xxh_avalanche_typed; dsimp only
  have hh2 := mul32_bounds (aFxXorInt (lz4_checked_mul32_typed (aFxXorInt (aFxAndInt h 4294967295)
    (aFxShrInt (aFxAndInt h 4294967295) 15)) 2246822519) (aFxShrInt (lz4_checked_mul32_typed (aFxXorInt (aFxAndInt
    h 4294967295) (aFxShrInt (aFxAndInt h 4294967295) 15)) 2246822519) 13)) 3266489917
  have hshr := aFxShrInt_u32_16_bounds _ hh2.1 hh2.2; exact aFxXorInt_u32_bounds _ _ hh2.1 hh2.2 hshr.1 hshr.2

private theorem xxh_tail_loop_bounds (buf : List Int) (i end_ h rem : Int) (hrem : rem >= 0) :
    0 <= lz4_checked_xxh_tail_loop_typed buf i end_ h rem hrem /\
    lz4_checked_xxh_tail_loop_typed buf i end_ h rem hrem <= 4294967295 := by
  fun_induction lz4_checked_xxh_tail_loop_typed buf i end_ h rem hrem <;>
      first | assumption | exact xxh_avalanche_bounds _

private theorem xxh_stripes_finish_bounds (buf : List Int) (i end_ clen v1 v2 v3 v4 : Int) :
    0 <= lz4_checked_xxh_stripes_finish_typed buf i end_ clen v1 v2 v3 v4 /\
    lz4_checked_xxh_stripes_finish_typed buf i end_ clen v1 v2 v3 v4 <= 4294967295 := by
  unfold lz4_checked_xxh_stripes_finish_typed; dsimp only; split
  . exact xxh_avalanche_bounds _
  . exact xxh_tail_loop_bounds _ _ _ _ _ (by omega)

private theorem xxh_stripes_loop_bounds (buf : List Int) (i end_ clen v1 v2 v3 v4 rem : Int) (hrem : rem >= 0) :
    0 <= lz4_checked_xxh_stripes_loop_typed buf i end_ clen v1 v2 v3 v4 rem hrem /\
    lz4_checked_xxh_stripes_loop_typed buf i end_ clen v1 v2 v3 v4 rem hrem <= 4294967295 := by
  fun_induction lz4_checked_xxh_stripes_loop_typed buf i end_ clen v1 v2 v3 v4 rem hrem <;>
    first | assumption | exact xxh_stripes_finish_bounds _ _ _ _ _ _ _ _

private theorem xxh_uncomp_chain_bounds (buf : List Int) (cur blk_p blk_end end_ : Int) (has_bck : Bool)
    (total_len v1 v2 v3 v4 w0 w1 w2 w3 blen rem : Int) (hrem : rem >= 0) :
    0 <= lz4_checked_xxh_uncomp_chain_typed buf cur blk_p blk_end end_ has_bck total_len v1 v2 v3 v4 w0 w1 w2 w3
      blen rem hrem /\ lz4_checked_xxh_uncomp_chain_typed buf cur blk_p blk_end end_ has_bck total_len v1 v2 v3 v4
      w0 w1 w2 w3 blen rem hrem <= 4294967295 := by
  fun_induction lz4_checked_xxh_uncomp_chain_typed buf cur blk_p blk_end end_ has_bck total_len v1 v2 v3 v4 w0 w1
    w2 w3 blen rem hrem <;> first | assumption | (simp only [lz4_checked_xxh_uncomp_finish_typed,
    lz4_checked_xxh_tail_words_typed, lz4_checked_xxh_tail_rem_typed]; exact xxh_avalanche_bounds _)

/-! ## Section 2: Universal Structural, Checksum & Anti-CVE Theorems (Theorems 1..19) -/

/-- Universal Theorem 1: exact specification of `lz4-flags-valid?` (`0 <= flags <= 7`),
    `flag-set?` for bits `{1, 2, 4}`, overflow-free `check-bounds`/`check-span`,
    and total byte/LE16/LE32 load bounds. -/
theorem lz4_flags_and_bounds_exact_universal (buf : List Int) (flags bit n pos end_ k i p : Int) :
    (lz4_checked_lz4_flags_valid_p_typed flags = true <-> 0 <= flags /\ flags <= 7) /\
    (lz4_checked_flag_set_p_typed flags 1 = true <-> Int.fmod flags 2 = 1) /\
    (lz4_checked_flag_set_p_typed flags 2 = true <-> Int.fmod (Int.fdiv flags 2) 2 = 1) /\
    (lz4_checked_flag_set_p_typed flags 4 = true <-> Int.fmod (Int.fdiv flags 4) 2 = 1) /\
    (Ne bit 1 -> Ne bit 2 -> Ne bit 4 -> lz4_checked_flag_set_p_typed flags bit = false) /\
    (lz4_checked_check_bounds_typed n pos end_ = true <-> 0 <= n /\ 0 <= pos /\ pos <= end_ /\ end_ <= n) /\
    (lz4_checked_check_span_typed n pos k = true <-> 0 <= n /\ 0 <= pos /\ pos <= n /\ 0 <= k /\ k <= n - pos) /\
    (0 <= lz4_checked_get_u8_typed buf i /\ lz4_checked_get_u8_typed buf i <= 255) /\
    (0 <= lz4_checked_get_le16_typed buf p /\ lz4_checked_get_le16_typed buf p <= 65535) /\
    (0 <= lz4_checked_get_le32_typed buf p /\ lz4_checked_get_le32_typed buf p <= 4294967295) := by
  have hb0 := get_u8_bounds buf i; have hb1 := get_le16_bounds buf p; have hb2 := get_le32_bounds buf p; and_intros
  . simp only [lz4_checked_lz4_flags_valid_p_typed, lB]
  . simp [lz4_checked_flag_set_p_typed]
  . simp [lz4_checked_flag_set_p_typed]
  . simp [lz4_checked_flag_set_p_typed]
  . intro h1 h2 h4; simp only [lz4_checked_flag_set_p_typed, h1, h2, h4, reduceDIte]
  . simp only [lz4_checked_check_bounds_typed, lB]; constructor <;> intro h <;> omega
  . simp only [lz4_checked_check_span_typed, lB]; constructor <;> intro h <;> omega
  all_goals omega

/-- Universal Theorem 2: `lz4-meta-new` length 10, `lz4-meta-rc` threshold 10, undersized
    `0..9`-slot `clear-short-meta` clearing every available slot `0..len(meta)-1` to `-1`,
    and 10-slot stale-reuse clearing on error (`meta-fail` sets `meta[0] = err` and clears
    all slots `1..9` to `-1`; `meta-write` overwrites all 10 slots independently of stale contents). -/
theorem lz4_meta_undersized_and_reuse_hygiene_universal (mt : List Int) (err s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped lz4_checked_lz4_meta_new_typed = 10 /\
    lz4_checked_lz4_meta_rc_typed lz4_checked_lz4_meta_new_typed = -1 /\ (aI64VecLenTyped mt < 10 ->
      lz4_checked_lz4_meta_rc_typed mt = -1 /\
      aI64VecLenTyped (lz4_checked_meta_fail_typed mt err) = aI64VecLenTyped mt /\
      lz4_checked_lz4_meta_rc_typed (lz4_checked_meta_fail_typed mt err) = -1 /\
      (forall j : Int, 0 <= j -> j < aI64VecLenTyped mt ->
        aI64VecRefTyped (lz4_checked_meta_fail_typed mt err) j = -1) /\
      (forall j : Int, 0 <= j -> j < aI64VecLenTyped mt ->
        aI64VecRefTyped (lz4_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j = -1)) /\
    (forall (buf : List Int) (pos end_ flags max_out max_blks : Int), aI64VecLenTyped mt < 10 ->
      lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out max_blks mt =
        lz4_checked_meta_fail_typed mt (-1)) /\
    aI64VecLenTyped (lz4_checked_meta_fail_typed mt err) = aI64VecLenTyped mt /\ (10 <= aI64VecLenTyped mt ->
      lz4_checked_lz4_meta_rc_typed (lz4_checked_meta_fail_typed mt err) = err /\
      aI64VecRefTyped (lz4_checked_meta_fail_typed mt err) 0 = err /\
      (forall j : Int, 1 <= j -> j < 10 -> aI64VecRefTyped (lz4_checked_meta_fail_typed mt err) j = -1) /\
      (forall mt2 : List Int, 10 <= aI64VecLenTyped mt2 -> forall j : Int, 0 <= j -> j < 10 ->
        aI64VecRefTyped (lz4_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j =
        aI64VecRefTyped (lz4_checked_meta_write_typed mt2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j)) := by
  have hflen : aI64VecLenTyped (lz4_checked_meta_fail_typed mt err) = aI64VecLenTyped mt := by
    unfold lz4_checked_meta_fail_typed; exact meta_write_len mt _ _ _ _ _ _ _ _ _ _
  and_intros
  . decide
  . decide
  . intro hlt; and_intros
    . unfold lz4_checked_lz4_meta_rc_typed; simp only [hlt, reduceDIte]
    . exact hflen
    . unfold lz4_checked_lz4_meta_rc_typed; rw [hflen]; simp only [hlt, reduceDIte]
    . exact fun j hj0 hj1 => meta_write_short_ref mt hlt _ _ _ _ _ _ _ _ _ _ j hj0 hj1
    . exact fun j hj0 hj1 => meta_write_short_ref mt hlt _ _ _ _ _ _ _ _ _ _ j hj0 hj1
  . intro buf pos end_ flags max_out max_blks hlt
    unfold lz4_checked_lz4_validate_frame_into_typed; simp only [hlt, reduceDIte]
  . exact hflen
  . intro hge
    have href : forall j : Int, 0 <= j -> j < 10 ->
        aI64VecRefTyped (lz4_checked_meta_fail_typed mt err) j = if j = 0 then err else -1 := by
      intro j hj0 hj1; unfold lz4_checked_meta_fail_typed; rw [meta_write_ref mt hge _ _ _ _ _ _ _ _ _ _ j hj0 hj1]
      by_cases hj : j = 0 <;> simp only [hj, reduceIte, ite_self]
    and_intros
    . exact meta_fail_rc_typed mt err hge
    . simpa using href 0 (by omega) (by omega)
    . intro j hj1 hj10; have hj := href j (by omega) hj10; simp only [show Not (j = 0) by omega, reduceIte] at hj
      exact hj
    . intro mt2 hge2 j hj0 hj10
      rw [meta_write_ref mt hge _ _ _ _ _ _ _ _ _ _ j hj0 hj10, meta_write_ref mt2 hge2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]

/-- Universal Theorem 3: invalid args/bounds/flags/caps fail closed with `-1`; missing/unknown
    magic or `< 4 B` / `< 7 B` standard-frame header truncation fails closed with `-2`;
    standard magic `0x184D2204` (`407708164`) and skippable magic `0x184D2A50..0x184D2A5F`
    dispatch cleanly to `validate-std-frame` and `validate-skip-frame`. -/
theorem lz4_validate_bad_args_and_magic_universal (buf mt : List Int) (pos end_ flags max_out max_blks : Int)
    (hmt : 10 <= aI64VecLenTyped mt) : ((pos < 0 \/ end_ < pos \/ end_ > aU8VecLenTyped buf \/ flags < 0 \/ flags > 7 \/
      max_out < 0 \/ max_blks < 0) -> lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out max_blks mt =
        lz4_checked_meta_fail_typed mt (-1)) /\
    (0 <= pos -> pos <= end_ -> end_ <= aU8VecLenTyped buf -> 0 <= flags -> flags <= 7 ->
     0 <= max_out -> 0 <= max_blks -> (end_ - pos < 4 \/ (Ne (lz4_checked_get_le32_typed buf pos) 407708164 /\
       Ne (aFxAndInt (lz4_checked_get_le32_typed buf pos) 4294967280) 407710288) \/
      (lz4_checked_get_le32_typed buf pos = 407708164 /\ end_ - pos < 7)) ->
      lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out max_blks mt =
        lz4_checked_meta_fail_typed mt (-2)) /\
    (0 <= pos -> pos <= end_ -> end_ <= aU8VecLenTyped buf -> 0 <= flags -> flags <= 7 ->
     0 <= max_out -> 0 <= max_blks -> end_ - pos >= 4 -> lz4_checked_get_le32_typed buf pos = 407708164 ->
      lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out max_blks mt =
        lz4_checked_validate_std_frame_typed buf pos end_ flags max_out max_blks mt) /\
    (0 <= pos -> pos <= end_ -> end_ <= aU8VecLenTyped buf -> 0 <= flags -> flags <= 7 ->
     0 <= max_out -> 0 <= max_blks -> end_ - pos >= 4 -> Ne (lz4_checked_get_le32_typed buf pos) 407708164 ->
     aFxAndInt (lz4_checked_get_le32_typed buf pos) 4294967280 = 407710288 ->
      lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out max_blks mt =
        lz4_checked_validate_skip_frame_typed buf pos end_ flags mt) := by
  have hlen_nn := alien_u8Len_nonneg buf
  have hg : 0 <= pos -> pos <= end_ -> end_ <= aU8VecLenTyped buf -> 0 <= flags -> flags <= 7 ->
      lz4_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true /\
      lz4_checked_lz4_flags_valid_p_typed flags = true := by
    intros; simp only [lz4_checked_check_bounds_typed, lz4_checked_lz4_flags_valid_p_typed, lB]; omega
  and_intros
  . intro hbad; unfold lz4_checked_lz4_validate_frame_into_typed; rw [dite_eq_right (by omega), dite_eq_left]
    repeat' split
    all_goals first | rfl | (simp only [lz4_checked_check_bounds_typed, lz4_checked_lz4_flags_valid_p_typed, lB, not_or,
      Decidable.not_not] at *; omega)
  . intro hp hpe he hf0 hf1 hmo hmb hbad; have h := hg hp hpe he hf0 hf1
    unfold lz4_checked_lz4_validate_frame_into_typed
    simp only [show Not (aI64VecLenTyped mt < 10) by omega, h.1, h.2, Bool.not_true, Bool.false_eq_true,
      show Not (max_out < 0) by omega, show Not (max_blks < 0) by omega, decide_false, reduceDIte]
    rcases hbad with hlt4 | hne | heq
    . rw [dite_eq_left hlt4]
    . by_cases h4 : end_ - pos < 4
      . rw [dite_eq_left h4]
      . rw [dite_eq_right h4, dite_eq_right hne.1, dite_eq_right hne.2]
    . by_cases h4 : end_ - pos < 4
      . rw [dite_eq_left h4]
      . rw [dite_eq_right h4, dite_eq_left heq.1]; unfold lz4_checked_validate_std_frame_typed; rw [dite_eq_left heq.2]
  . intro hp hpe he hf0 hf1 hmo hmb hge4 hmag; have h := hg hp hpe he hf0 hf1
    unfold lz4_checked_lz4_validate_frame_into_typed
    simp only [show Not (aI64VecLenTyped mt < 10) by omega, h.1, h.2, Bool.not_true, Bool.false_eq_true,
      show Not (max_out < 0) by omega, show Not (max_blks < 0) by omega, decide_false,
      show Not (end_ - pos < 4) by omega, hmag, reduceDIte]
  . intro hp hpe he hf0 hf1 hmo hmb hge4 hne hskip; have h := hg hp hpe he hf0 hf1
    unfold lz4_checked_lz4_validate_frame_into_typed
    simp only [show Not (aI64VecLenTyped mt < 10) by omega, h.1, h.2, Bool.not_true, Bool.false_eq_true,
      show Not (max_out < 0) by omega, show Not (max_blks < 0) by omega, decide_false,
      show Not (end_ - pos < 4) by omega, hne, hskip, reduceDIte]

/-- Universal Theorem 4: exact `BD` (`bd-max-bytes`) specification and `-3` rejection on invalid
    `FLG` (version `!= 1` or reserved bit 1) or invalid `BD` (reserved bits or `block_max_id`
    outside `{4, 5, 6, 7}`). -/
theorem lz4_flg_bd_header_rules_universal (buf mt : List Int) (pos end_ flags max_out max_blks bd : Int) :
    (Ne (aFxAndInt bd 143) 0 -> lz4_checked_bd_max_bytes_typed bd = 0) /\ (aFxAndInt bd 143 = 0 ->
      let bid := aFxAndInt (aFxShrInt bd 4) 7
      (bid = 4 -> lz4_checked_bd_max_bytes_typed bd = 65536) /\
      (bid = 5 -> lz4_checked_bd_max_bytes_typed bd = 262144) /\
      (bid = 6 -> lz4_checked_bd_max_bytes_typed bd = 1048576) /\
      (bid = 7 -> lz4_checked_bd_max_bytes_typed bd = 4194304) /\
      (Ne bid 4 -> Ne bid 5 -> Ne bid 6 -> Ne bid 7 -> lz4_checked_bd_max_bytes_typed bd = 0)) /\ (end_ - pos >= 7 ->
     (Ne (aFxAndInt (lz4_checked_get_u8_typed buf (pos + 4)) 194) 64 \/
      lz4_checked_bd_max_bytes_typed (lz4_checked_get_u8_typed buf (pos + 5)) = 0) ->
      lz4_checked_validate_std_frame_typed buf pos end_ flags max_out max_blks mt =
        lz4_checked_meta_fail_typed mt (-3)) := by
  and_intros
  . intro hres; unfold lz4_checked_bd_max_bytes_typed; simp only [hres, decide_false, Bool.not_false, reduceDIte]
  . intro hres; dsimp only; unfold lz4_checked_bd_max_bytes_typed
    simp only [hres, decide_true, Bool.not_true, Bool.false_eq_true, reduceDIte]
    and_intros <;> intros <;> simp only [*, reduceDIte, Int.reduceEq]
  . intro hge7 hbad; unfold lz4_checked_validate_std_frame_typed
    rw [dite_eq_right (by omega), dite_eq_left (by simp only [lB]; exact hbad)]

/-- Universal Theorem 5: optional `Content_Size` (truncation, 61-bit overflow `hi >= 2^28`,
    or `> max-output-bytes`), `DictID` (`FLAG-FORBID-DICT`), and `HC` truncation all fail
    closed with `-4`. -/
theorem lz4_header_csize_dict_hc_truncation_universal (buf mt : List Int) (pos end_ flags max_out max_blks : Int)
    (hge7 : end_ - pos >= 7) (hflg : aFxAndInt (lz4_checked_get_u8_typed buf (pos + 4)) 194 = 64)
    (hbd : Ne (lz4_checked_bd_max_bytes_typed (lz4_checked_get_u8_typed buf (pos + 5))) 0) :
    let flg := lz4_checked_get_u8_typed buf (pos + 4)
    let has_csize : Int := if _h : aFxAndInt flg 8 = 0 then 0 else 1
    let has_dict : Int := if _h : aFxAndInt flg 1 = 0 then 0 else 1
    let q := pos + 6
    let hc_pos := (q + (if _h : has_csize = 1 then 8 else 0)) + (if _h : has_dict = 1 then 4 else 0)
    let csize : Int := if _h : has_csize = 1 then
      lz4_checked_get_le32_typed buf q + lz4_checked_get_le32_typed buf (q + 4) * 4294967296 else -1
    (hc_pos >= end_ \/ (has_dict = 1 /\ lz4_checked_flag_set_p_typed flags 2 = true) \/
     (has_csize = 1 /\ lz4_checked_get_le32_typed buf (q + 4) >= 268435456) \/ (has_csize = 1 /\ csize > max_out)) ->
    lz4_checked_validate_std_frame_typed buf pos end_ flags max_out max_blks mt =
      lz4_checked_meta_fail_typed mt (-4) := by
  intro flg has_csize has_dict q hc_pos csize hbad
  unfold lz4_checked_validate_std_frame_typed; rw [dite_eq_right (by omega)]; dsimp only
  rw [dite_eq_right (by simp only [lB, not_or]; exact And.intro hflg hbd)]
  by_cases hhc : hc_pos >= end_
  . rw [dite_eq_left hhc]
  rw [dite_eq_right hhc]
  by_cases hd : (if _h : has_dict = 1 then lz4_checked_flag_set_p_typed flags 2 else false) = true
  . rw [dite_eq_left hd]
  rw [dite_eq_right hd]
  by_cases ho : (if _h : has_csize = 1 then decide (lz4_checked_get_le32_typed buf (q + 4) >= 268435456)
      else false) = true
  . rw [dite_eq_left ho]
  rw [dite_eq_right ho, dite_eq_left]
  rcases hbad with h | h | h | h
  . omega
  . exact absurd (by rw [dite_eq_left h.1]; exact h.2) hd
  . exact absurd (by rw [dite_eq_left h.1, decide_eq_true_eq]; exact h.2) ho
  . simp only [lB]; exact h

/-- Universal Theorem 6: algebraic `xxHash32` u32 range bounds (`0 <= v < 2^32`) across all
    32-bit primitives, `lz4-xxh32` (`-1` iff invalid span, else `0 <= v <= 4294967295`),
    multi-block uncompressed streamer `xxh-uncomp-chain`, and `xxh32-uncomp-hdr` (`0..255`). -/
theorem lz4_xxh32_range_bounds_universal (buf : List Int) (a b x r pos clen src_len cur blk_p blk_end end_ : Int)
    (has_bck : Bool) (total_len v1 v2 v3 v4 w0 w1 w2 w3 blen rem : Int) (hrem : rem >= 0) :
    (0 <= lz4_checked_add32_typed a b /\ lz4_checked_add32_typed a b <= 4294967295) /\
    (0 <= lz4_checked_mul32_typed a b /\ lz4_checked_mul32_typed a b <= 4294967295) /\
    (0 <= lz4_checked_rotl32_typed x r /\ lz4_checked_rotl32_typed x r <= 4294967295) /\
    (0 <= lz4_checked_xxh_avalanche_typed x /\ lz4_checked_xxh_avalanche_typed x <= 4294967295) /\
    (lz4_checked_check_span_typed (aU8VecLenTyped buf) pos clen = false ->
      lz4_checked_lz4_xxh32_typed buf pos clen = -1) /\
    (lz4_checked_check_span_typed (aU8VecLenTyped buf) pos clen = true ->
      0 <= lz4_checked_lz4_xxh32_typed buf pos clen /\ lz4_checked_lz4_xxh32_typed buf pos clen <= 4294967295) /\
    (0 <= lz4_checked_xxh_uncomp_chain_typed buf cur blk_p blk_end end_ has_bck total_len
           v1 v2 v3 v4 w0 w1 w2 w3 blen rem hrem /\
     lz4_checked_xxh_uncomp_chain_typed buf cur blk_p blk_end end_ has_bck total_len
           v1 v2 v3 v4 w0 w1 w2 w3 blen rem hrem <= 4294967295) /\ (0 <= lz4_checked_xxh32_uncomp_hdr_typed src_len /\
     lz4_checked_xxh32_uncomp_hdr_typed src_len <= 255) := by
  have hspan : lz4_checked_check_span_typed (aU8VecLenTyped buf) pos clen = true -> 0 <= clen := by
    intro h; simp only [lz4_checked_check_span_typed, lB] at h; omega
  have hr : 0 <= lz4_checked_rotl32_typed x r /\ lz4_checked_rotl32_typed x r <= 4294967295 := by
    unfold lz4_checked_rotl32_typed; dsimp only; repeat (first | with_reducible exact aFxAndInt_u32_bounds _ | split)
  have ha := aFxAndInt_u32_bounds (aFxAddInt a b); have hm := mul32_bounds a b; have hx := xxh_avalanche_bounds x
  have hc := xxh_uncomp_chain_bounds buf cur blk_p blk_end end_ has_bck total_len v1 v2 v3 v4 w0 w1 w2 w3 blen rem hrem
  have hh : 0 <= lz4_checked_xxh32_uncomp_hdr_typed src_len /\ lz4_checked_xxh32_uncomp_hdr_typed src_len <= 255 := by
    unfold lz4_checked_xxh32_uncomp_hdr_typed; dsimp only; exact aFxAndInt_255_bounds _
  refine And.intro ha (And.intro hm (And.intro hr (And.intro hx (And.intro ?_ (And.intro ?_ (And.intro hc hh))))))
  . intro hfalse; unfold lz4_checked_lz4_xxh32_typed; simp only [hfalse, Bool.not_false, reduceDIte]
  . intro htrue; have := hspan htrue; unfold lz4_checked_lz4_xxh32_typed
    simp only [htrue, Bool.not_true, Bool.false_eq_true, reduceDIte]; split
    . exact xxh_tail_loop_bounds _ _ _ _ _ (by omega)
    . exact xxh_stripes_loop_bounds _ _ _ _ _ _ _ _ _ (by omega)

/-- Universal Theorem 7: `xxHash32` Header Checksum (`HC`) mismatch fails closed with `-5`,
    and a valid `HC` dispatches cleanly to `scan-blocks-into` at `first_blk = hc_pos + 1`. -/
theorem lz4_header_checksum_hc_mismatch_universal (buf mt : List Int) (pos end_ flags max_out max_blks : Int)
    (hge7 : end_ - pos >= 7) (hflg : aFxAndInt (lz4_checked_get_u8_typed buf (pos + 4)) 194 = 64)
    (hbd : Ne (lz4_checked_bd_max_bytes_typed (lz4_checked_get_u8_typed buf (pos + 5))) 0) :
    let flg := lz4_checked_get_u8_typed buf (pos + 4)
    let bmax := lz4_checked_bd_max_bytes_typed (lz4_checked_get_u8_typed buf (pos + 5))
    let has_csize : Int := if _h : aFxAndInt flg 8 = 0 then 0 else 1
    let has_ccksum : Int := if _h : aFxAndInt flg 4 = 0 then 0 else 1
    let has_dict : Int := if _h : aFxAndInt flg 1 = 0 then 0 else 1
    let q := pos + 6
    let hc_pos := (q + (if _h : has_csize = 1 then 8 else 0)) + (if _h : has_dict = 1 then 4 else 0)
    let csize : Int := if _h : has_csize = 1 then
      lz4_checked_get_le32_typed buf q + lz4_checked_get_le32_typed buf (q + 4) * 4294967296 else -1
    let expected_hc := aFxAndInt (aFxShrInt (lz4_checked_lz4_xxh32_typed buf (pos + 4) (hc_pos - (pos + 4))) 8) 255
    (hc_pos < end_ -> (has_dict = 1 -> lz4_checked_flag_set_p_typed flags 2 = false) ->
     (has_csize = 1 -> lz4_checked_get_le32_typed buf (q + 4) < 268435456) -> (has_csize = 1 -> csize <= max_out) ->
     Ne expected_hc (lz4_checked_get_u8_typed buf hc_pos) ->
      lz4_checked_validate_std_frame_typed buf pos end_ flags max_out max_blks mt =
        lz4_checked_meta_fail_typed mt (-5)) /\ (forall hhc : hc_pos < end_,
     (has_dict = 1 -> lz4_checked_flag_set_p_typed flags 2 = false) ->
     (has_csize = 1 -> lz4_checked_get_le32_typed buf (q + 4) < 268435456) -> (has_csize = 1 -> csize <= max_out) ->
     expected_hc = lz4_checked_get_u8_typed buf hc_pos ->
      lz4_checked_validate_std_frame_typed buf pos end_ flags max_out max_blks mt =
        lz4_checked_scan_blocks_into_typed buf (hc_pos + 1) (hc_pos + 1) end_ flags flg bmax
          has_csize csize has_ccksum has_dict max_out max_blks 0 0 true mt (end_ - hc_pos) (by omega)) := by
  intro flg bmax has_csize has_ccksum has_dict q hc_pos csize expected_hc
  have hstep : forall (hhc : hc_pos < end_) (hnd : has_dict = 1 -> lz4_checked_flag_set_p_typed flags 2 = false)
      (hno : has_csize = 1 -> lz4_checked_get_le32_typed buf (q + 4) < 268435456)
      (hcs : has_csize = 1 -> csize <= max_out),
      lz4_checked_validate_std_frame_typed buf pos end_ flags max_out max_blks mt =
        if Ne expected_hc (lz4_checked_get_u8_typed buf hc_pos) then lz4_checked_meta_fail_typed mt (-5)
        else lz4_checked_scan_blocks_into_typed buf (hc_pos + 1) (hc_pos + 1) end_ flags flg bmax
            has_csize csize has_ccksum has_dict max_out max_blks 0 0 true mt (end_ - hc_pos) (by omega) := by
    intro hhc hnd hno hcs; unfold lz4_checked_validate_std_frame_typed; rw [dite_eq_right (by omega)]; dsimp only
    have hd : Not ((if _h : has_dict = 1 then lz4_checked_flag_set_p_typed flags 2 else false) = true) := by
      by_cases hd : has_dict = 1
      . rw [dite_eq_left hd, hnd hd]; decide
      . rw [dite_eq_right hd]; decide
    have ho : Not ((if _h : has_csize = 1 then decide (lz4_checked_get_le32_typed buf (q + 4) >= 268435456)
        else false) = true) := by
      by_cases hc : has_csize = 1
      . rw [dite_eq_left hc]; simp only [decide_eq_true_eq]; have := hno hc; omega
      . rw [dite_eq_right hc]; decide
    rw [dite_eq_right (by simp only [lB, not_or]; exact And.intro hflg hbd),
      dite_eq_right (show Not (hc_pos >= end_) by omega), dite_eq_right hd, dite_eq_right ho,
      dite_eq_right (show Not ((decide (has_csize = 1) && decide (csize > max_out)) = true) by
        simp only [lB]; intro h; have := hcs h.1; omega)]
    by_cases heq : expected_hc = lz4_checked_get_u8_typed buf hc_pos
    . rw [dite_eq_right (by simp only [lB]; exact heq)]; simp only [heq, ne_eq, not_true_eq_false, reduceIte]; rfl
    . rw [dite_eq_left (by simp only [lB]; exact heq)]; simp only [heq, ne_eq, not_false_eq_true, reduceIte]
  and_intros
  . intro hhc hnd hno hcs hne; rw [hstep hhc hnd hno hcs, ite_eq_left hne]
  . intro hhc hnd hno hcs heq; rw [hstep hhc hnd hno hcs, ite_eq_right (fun h => h heq)]

/-- Universal Theorem 8: block framing failures (`-6`): truncated 4-byte block size / missing
    `EndMark` (`end - cur < 4` or `rem <= 0`), `block_size > BlockMaxSize`, truncated payload
    or optional 4-byte `Block_Checksum`, `Block_Checksum` mismatch, and truncated 4-byte
    `Content_Checksum` in `finish-frame-into`. -/
theorem lz4_block_framing_truncation_and_checksum_universal
    (buf mt : List Int) (first_blk cur bp end_ flags flg bmax has_csize csize has_ccksum has_dict
      max_out max_blks bcount total_dec word rem : Int) (all_uncomp : Bool) (hrem : rem >= 0) :
    ((end_ - cur < 4 \/ rem <= 0) ->
      lz4_checked_scan_blocks_into_typed buf first_blk cur end_ flags flg bmax has_csize csize
        has_ccksum has_dict max_out max_blks bcount total_dec all_uncomp mt rem hrem =
        lz4_checked_meta_fail_typed mt (-6)) /\ (let bsz := aFxAndInt word 2147483647
     let has_bck := !(decide (aFxAndInt flg 16 = 0))
     let bck_sz : Int := if _h : has_bck = true then 4 else 0
     bcount < max_blks -> (bsz > bmax \/ end_ - bp < bsz + bck_sz \/
      (has_bck = true /\ Ne (lz4_checked_lz4_xxh32_typed buf bp bsz) (lz4_checked_get_le32_typed buf (bp + bsz)))) ->
      lz4_checked_check_one_block_typed buf bp end_ word flg bmax max_out max_blks bcount total_dec = -6) /\
    (((has_ccksum = 1 /\ end_ - bp < 4) \/ bp < first_blk) ->
      lz4_checked_finish_frame_into_typed buf first_blk bp end_ flags flg bmax has_csize csize
        has_ccksum has_dict bcount total_dec all_uncomp mt = lz4_checked_meta_fail_typed mt (-6)) := by
  and_intros
  . intro hbad; unfold lz4_checked_scan_blocks_into_typed
    by_cases h1 : end_ - cur < 4
    . rw [dite_eq_left h1]
    . rw [dite_eq_right h1, dite_eq_left (by omega)]
  . intro bsz has_bck bck_sz hcap hbad; unfold lz4_checked_check_one_block_typed; dsimp only
    rw [dite_eq_right (by omega)]
    by_cases h1 : bsz > bmax
    . rw [dite_eq_left h1]
    rw [dite_eq_right h1]
    by_cases h2 : end_ - bp < bsz + bck_sz
    . rw [dite_eq_left h2]
    rw [dite_eq_right h2, dite_eq_left]
    rcases hbad with h | h | h
    . omega
    . omega
    . rw [dite_eq_left h.1]; simp only [lB]; exact h.2
  . intro hbad; unfold lz4_checked_finish_frame_into_typed; dsimp only
    by_cases h1 : end_ - bp < (if _h : has_ccksum = 1 then 4 else 0)
    . rw [dite_eq_left h1]
    . rw [dite_eq_right h1, dite_eq_left]; rcases hbad with h | h
      . rw [dite_eq_left h.1] at h1; omega
      . exact h

/-- Universal Theorem 9: compressed LZ4 block length-extension scanner (`scan-ext-len`) and
    `parse-len`: truncated extension bytes (`-7`), `> max_blk` (`-7`), `> max_out - prior` (`-8`),
    and exact packed `(consumed << 24) | total_len` on terminating byte `< 255`. -/
theorem lz4_comp_block_scan_ext_and_parse_len_universal
    (buf : List Int) (p blk_end consumed acc nib base max_blk prior max_out rem : Int) (hrem : rem >= 0) :
    ((p >= blk_end \/ rem <= 0) ->
      lz4_checked_scan_ext_len_typed buf p blk_end consumed acc max_blk prior max_out rem hrem = -7) /\
    (p < blk_end -> rem > 0 -> acc + lz4_checked_get_u8_typed buf p > max_blk ->
      lz4_checked_scan_ext_len_typed buf p blk_end consumed acc max_blk prior max_out rem hrem = -7) /\
    (p < blk_end -> rem > 0 -> acc + lz4_checked_get_u8_typed buf p <= max_blk ->
     acc + lz4_checked_get_u8_typed buf p > max_out - prior ->
      lz4_checked_scan_ext_len_typed buf p blk_end consumed acc max_blk prior max_out rem hrem = -8) /\
    (p < blk_end -> rem > 0 -> acc + lz4_checked_get_u8_typed buf p <= max_blk ->
     acc + lz4_checked_get_u8_typed buf p <= max_out - prior -> lz4_checked_get_u8_typed buf p < 255 ->
      lz4_checked_scan_ext_len_typed buf p blk_end consumed acc max_blk prior max_out rem hrem =
        (consumed + 1) * 16777216 + (acc + lz4_checked_get_u8_typed buf p)) /\ (base > max_blk ->
      lz4_checked_parse_len_typed buf p blk_end nib base max_blk prior max_out = -7) /\
    (base <= max_blk -> base > max_out - prior ->
      lz4_checked_parse_len_typed buf p blk_end nib base max_blk prior max_out = -8) /\
    (base <= max_blk -> base <= max_out - prior -> nib < 15 ->
      lz4_checked_parse_len_typed buf p blk_end nib base max_blk prior max_out = base) /\
    (base <= max_blk -> base <= max_out - prior -> nib >= 15 -> p >= blk_end ->
      lz4_checked_parse_len_typed buf p blk_end nib base max_blk prior max_out = -7) := by
  and_intros
  . intro hbad; unfold lz4_checked_scan_ext_len_typed
    by_cases h1 : p >= blk_end
    . rw [dite_eq_left h1]
    . rw [dite_eq_right h1, dite_eq_left (by omega)]
  . intro hlt hpos hgt; unfold lz4_checked_scan_ext_len_typed; dsimp only
    rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_left hgt]
  . intro hlt hpos hle hgt; unfold lz4_checked_scan_ext_len_typed; dsimp only
    rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_left hgt]
  . intro hlt hpos hle1 hle2 hlt255; unfold lz4_checked_scan_ext_len_typed; dsimp only
    rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by omega),
      dite_eq_left hlt255]
  . intro hgt; unfold lz4_checked_parse_len_typed; rw [dite_eq_left hgt]
  . intro hle hgt; unfold lz4_checked_parse_len_typed; rw [dite_eq_right (by omega), dite_eq_left hgt]
  . intro hle1 hle2 hnib; unfold lz4_checked_parse_len_typed
    rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_left hnib]
  . intro hle1 hle2 hnib hge; unfold lz4_checked_parse_len_typed
    rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_left hge]

/-- Universal Theorem 10: compressed LZ4 block literal parser (`parse-lit`): propagates
    negative `parse-len` (`-7`/`-8`), rejects truncated literal bytes (`lit_len > blk_end - p_lit`)
    with `-7`, and otherwise packs exact `(consumed << 24) | lit_len`. -/
theorem lz4_comp_block_parse_lit_universal (buf : List Int) (p blk_end out_pos prior_total block_max max_out : Int) :
    let lit_nib := aFxShrInt (lz4_checked_get_u8_typed buf p) 4
    let lp := lz4_checked_parse_len_typed buf (p + 1) blk_end lit_nib lit_nib
                (block_max - out_pos) (prior_total + out_pos) max_out
    let lit_len := lz4_checked_pack_val_typed lp
    let p_lit := (p + 1) + lz4_checked_pack_cons_typed lp
    (lp < 0 -> lz4_checked_parse_lit_typed buf p blk_end out_pos prior_total block_max max_out = lp) /\
    (0 <= lp -> lit_len > blk_end - p_lit ->
      lz4_checked_parse_lit_typed buf p blk_end out_pos prior_total block_max max_out = -7) /\
    (0 <= lp -> lit_len <= blk_end - p_lit ->
      lz4_checked_parse_lit_typed buf p blk_end out_pos prior_total block_max max_out =
        ((p_lit + lit_len) - p) * 16777216 + lit_len) := by
  intro lit_nib lp lit_len p_lit
  and_intros <;> intros <;> unfold lz4_checked_parse_lit_typed <;> dsimp only
  . rw [dite_eq_left (by assumption)]
  . rw [dite_eq_right (show Not (lp < 0) by omega), dite_eq_left (by assumption)]
  . rw [dite_eq_right (show Not (lp < 0) by omega), dite_eq_right (show Not (lit_len > blk_end - p_lit) by omega)]

/-- Universal Theorem 11: compressed LZ4 block match parser (`parse-match`): rejects truncated
    2-byte offset (`-7`), `offset = 0` (`-7`), window escape `offset > win_avail` (`-7`, for both
    independent `new_out` and linked `prior_total + new_out`), propagates negative match-length
    extension (`-7`/`-8`), and rejects a match ending at/past `blk_end` (`-7`). -/
theorem lz4_comp_block_parse_match_universal
    (buf : List Int) (p r blk_end new_out prior_total block_max max_out : Int) (indep : Bool) :
    let offset := lz4_checked_get_le16_typed buf r
    let win_avail := if _h : indep = true then new_out else prior_total + new_out
    let m_nib := aFxAndInt (lz4_checked_get_u8_typed buf p) 15
    let m_pack := lz4_checked_parse_len_typed buf (r + 2) blk_end m_nib (aFxAddInt m_nib 4)
                    (block_max - new_out) (prior_total + new_out) max_out
    let cons := 2 + lz4_checked_pack_cons_typed m_pack
    ((blk_end - r < 2 \/ offset = 0 \/ offset > win_avail) ->
      lz4_checked_parse_match_typed buf p r blk_end new_out prior_total block_max max_out indep = -7) /\
    (blk_end - r >= 2 -> Ne offset 0 -> offset <= win_avail -> m_pack < 0 ->
      lz4_checked_parse_match_typed buf p r blk_end new_out prior_total block_max max_out indep = m_pack) /\
    (blk_end - r >= 2 -> Ne offset 0 -> offset <= win_avail -> 0 <= m_pack -> r + cons >= blk_end ->
      lz4_checked_parse_match_typed buf p r blk_end new_out prior_total block_max max_out indep = -7) /\
    (blk_end - r >= 2 -> Ne offset 0 -> offset <= win_avail -> 0 <= m_pack -> r + cons < blk_end ->
      lz4_checked_parse_match_typed buf p r blk_end new_out prior_total block_max max_out indep =
        cons * 16777216 + lz4_checked_pack_val_typed m_pack) := by
  dsimp only; and_intros
  . intro hbad; unfold lz4_checked_parse_match_typed; dsimp only
    by_cases hlt2 : blk_end - r < 2
    . rw [dite_eq_left hlt2]
    . rw [dite_eq_right hlt2, dite_eq_left (by simp only [lB]; omega)]
  . intro hge2 hnz hle hneg; unfold lz4_checked_parse_match_typed; dsimp only
    rw [dite_eq_right (by omega), dite_eq_right (by simp only [lB]; omega), dite_eq_left hneg]
  . intro hge2 hnz hle hnn hge_end; unfold lz4_checked_parse_match_typed; dsimp only
    rw [dite_eq_right (by omega), dite_eq_right (by simp only [lB]; omega), dite_eq_right (by omega),
      dite_eq_left hge_end]
  . intro hge2 hnz hle hnn hlt_end; unfold lz4_checked_parse_match_typed; dsimp only
    rw [dite_eq_right (by omega), dite_eq_right (by simp only [lB]; omega), dite_eq_right (by omega),
      dite_eq_right (by omega)]

/-- Universal Theorem 12: compressed LZ4 block end-of-block last-5 / last-12 rules
    (`check-final-lit`), `validate-comp-block` step/error propagation, and empty compressed
    block (`bsz <= 0`) rejection (`-7`). -/
theorem lz4_comp_block_end_rules_and_step_universal
    (buf : List Int) (p blk_end out_pos prior_total block_max max_out last_match lit_len new_out
      bp end_ word flg bmax max_blks bcount total_dec rem : Int) (indep : Bool) (hrem : rem >= 0) :
    (last_match >= 0 -> (lit_len < 5 \/ new_out - last_match < 12) ->
      lz4_checked_check_final_lit_typed last_match lit_len new_out = -7) /\
    ((last_match < 0 \/ (lit_len >= 5 /\ new_out - last_match >= 12)) ->
      lz4_checked_check_final_lit_typed last_match lit_len new_out = new_out) /\ ((p >= blk_end \/ rem <= 0) ->
      lz4_checked_validate_comp_block_typed buf p blk_end out_pos prior_total block_max max_out
        indep last_match rem hrem = -7) /\ (p < blk_end -> rem > 0 ->
      let lp := lz4_checked_parse_lit_typed buf p blk_end out_pos prior_total block_max max_out
      (lp < 0 -> lz4_checked_validate_comp_block_typed buf p blk_end out_pos prior_total block_max max_out
          indep last_match rem hrem = lp) /\ (0 <= lp -> p + lz4_checked_pack_cons_typed lp = blk_end ->
        lz4_checked_validate_comp_block_typed buf p blk_end out_pos prior_total block_max max_out
          indep last_match rem hrem = lz4_checked_check_final_lit_typed last_match (lz4_checked_pack_val_typed lp)
            (out_pos + lz4_checked_pack_val_typed lp))) /\ (let bsz := aFxAndInt word 2147483647
     let has_bck := !(decide (aFxAndInt flg 16 = 0))
     let bck_sz : Int := if _h : has_bck = true then 4 else 0
     bcount < max_blks -> bsz <= bmax -> end_ - bp >= bsz + bck_sz ->
     (has_bck = true -> lz4_checked_lz4_xxh32_typed buf bp bsz = lz4_checked_get_le32_typed buf (bp + bsz)) ->
     word < 2147483648 -> bsz <= 0 ->
      lz4_checked_check_one_block_typed buf bp end_ word flg bmax max_out max_blks bcount total_dec = -7) := by
  and_intros
  . intro hlm hbad; unfold lz4_checked_check_final_lit_typed; rw [dite_eq_left (by simp only [lB]; omega)]
  . intro hok; unfold lz4_checked_check_final_lit_typed; rw [dite_eq_right (by simp only [lB]; omega)]
  . intro hbad; unfold lz4_checked_validate_comp_block_typed
    by_cases h1 : p >= blk_end
    . rw [dite_eq_left h1]
    . rw [dite_eq_right h1, dite_eq_left (by omega)]
  . intro hlt hpos; dsimp only; and_intros
    . intro hneg; unfold lz4_checked_validate_comp_block_typed; dsimp only
      rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_left hneg]
    . intro hnn heq; unfold lz4_checked_validate_comp_block_typed; dsimp only
      rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_left heq]
  . dsimp only; intro hcap hle1 hge1 hck hcomp hbsz0; unfold lz4_checked_check_one_block_typed; dsimp only
    rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by omega),
      dite_eq_right (by split; (rename_i hb; rw [hck hb]; simp); simp), dite_eq_right (by simp only [lB]; omega),
      dite_eq_left hbsz0]

/-- Universal Theorem 13: anti-bomb caps (`-8`): `bcount >= max-blocks`, uncompressed block
    rejection boundary (`bsz > max-output - total_dec -> -8`) AND exact acceptance boundary
    (`bsz <= max-output - total_dec -> bsz`, so `bsz == max-output` is accepted, NOT `-8`),
    `Content_Size` mismatch at `EndMark`, and negative block error propagation in
    `scan-blocks-into`. -/
theorem lz4_bomb_caps_and_csize_mismatch_universal
    (buf mt : List Int) (first_blk cur bp end_ flags flg bmax has_csize csize has_ccksum has_dict
      max_out max_blks bcount total_dec word rem : Int) (all_uncomp : Bool) (hrem : rem >= 0) : (bcount >= max_blks ->
      lz4_checked_check_one_block_typed buf bp end_ word flg bmax max_out max_blks bcount total_dec = -8) /\
    (let bsz := aFxAndInt word 2147483647
     let has_bck := !(decide (aFxAndInt flg 16 = 0))
     let bck_sz : Int := if _h : has_bck = true then 4 else 0
     bcount < max_blks -> bsz <= bmax -> end_ - bp >= bsz + bck_sz ->
     (has_bck = true -> lz4_checked_lz4_xxh32_typed buf bp bsz = lz4_checked_get_le32_typed buf (bp + bsz)) ->
     word >= 2147483648 -> bsz > max_out - total_dec ->
      lz4_checked_check_one_block_typed buf bp end_ word flg bmax max_out max_blks bcount total_dec = -8) /\
    (let bsz := aFxAndInt word 2147483647
     let has_bck := !(decide (aFxAndInt flg 16 = 0))
     let bck_sz : Int := if _h : has_bck = true then 4 else 0
     bcount < max_blks -> bsz <= bmax -> end_ - bp >= bsz + bck_sz ->
     (has_bck = true -> lz4_checked_lz4_xxh32_typed buf bp bsz = lz4_checked_get_le32_typed buf (bp + bsz)) ->
     word >= 2147483648 -> bsz <= max_out - total_dec ->
      lz4_checked_check_one_block_typed buf bp end_ word flg bmax max_out max_blks bcount total_dec = bsz) /\
    (end_ - bp >= (if _h : has_ccksum = 1 then 4 else 0) -> bp >= first_blk -> has_csize = 1 -> Ne total_dec csize ->
      lz4_checked_finish_frame_into_typed buf first_blk bp end_ flags flg bmax has_csize csize
        has_ccksum has_dict bcount total_dec all_uncomp mt = lz4_checked_meta_fail_typed mt (-8)) /\
    (end_ - cur >= 4 -> rem > 0 -> Ne (lz4_checked_get_le32_typed buf cur) 0 ->
     lz4_checked_check_one_block_typed buf (cur + 4) end_ (lz4_checked_get_le32_typed buf cur)
       flg bmax max_out max_blks bcount total_dec < 0 ->
      lz4_checked_scan_blocks_into_typed buf first_blk cur end_ flags flg bmax has_csize csize
        has_ccksum has_dict max_out max_blks bcount total_dec all_uncomp mt rem hrem = lz4_checked_meta_fail_typed mt
          (lz4_checked_check_one_block_typed buf (cur + 4) end_ (lz4_checked_get_le32_typed buf cur)
            flg bmax max_out max_blks bcount total_dec)) := by
  have hck_f : forall (hck : (!(decide (aFxAndInt flg 16 = 0))) = true -> lz4_checked_lz4_xxh32_typed buf bp
      (aFxAndInt word 2147483647) = lz4_checked_get_le32_typed buf (bp + aFxAndInt word 2147483647)),
      Not ((if _h : (!(decide (aFxAndInt flg 16 = 0))) = true then !(decide (lz4_checked_lz4_xxh32_typed buf bp
        (aFxAndInt word 2147483647) = lz4_checked_get_le32_typed buf (bp + aFxAndInt word 2147483647))) else false)
        = true) := by
    intro hck; split
    . rename_i hb; rw [hck hb]; simp
    . simp
  and_intros
  . intro hcap; unfold lz4_checked_check_one_block_typed; dsimp only; rw [dite_eq_left hcap]
  . dsimp only; intro hcap hle1 hge1 hck huncomp hgt; unfold lz4_checked_check_one_block_typed; dsimp only
    rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (hck_f hck),
      dite_eq_left (by simp only [lB]; omega), dite_eq_left hgt]
  . dsimp only; intro hcap hle1 hge1 hck huncomp hle_out; unfold lz4_checked_check_one_block_typed; dsimp only
    rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (hck_f hck),
      dite_eq_left (by simp only [lB]; omega), dite_eq_right (by omega)]
  . intro hge_ck hge_fb hcs hne; unfold lz4_checked_finish_frame_into_typed; dsimp only
    rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_left (by simp only [lB]; exact And.intro hcs hne)]
  . intro hge4 hpos hnz hneg; unfold lz4_checked_scan_blocks_into_typed; dsimp only
    rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right hnz, dite_eq_left hneg]

/-- Universal Theorem 14: skippable frame rules (`validate-skip-frame`): `FLAG-FORBID-SKIPPABLE`
    (`-9`), `< 8 B` truncation (`-9`), oversized payload (`-9`), trailing bytes without
    `FLAG-ALLOW-TRAILING` (`-11`), and clean acceptance with exact 10-slot metadata. -/
theorem lz4_skippable_frame_rules_universal (buf mt : List Int) (pos end_ flags : Int) :
    let ssz := lz4_checked_get_le32_typed buf (pos + 4)
    let next_pos := (pos + 8) + ssz
    ((lz4_checked_flag_set_p_typed flags 4 = true \/ end_ - pos < 8 \/ ssz > end_ - (pos + 8)) ->
      lz4_checked_validate_skip_frame_typed buf pos end_ flags mt = lz4_checked_meta_fail_typed mt (-9)) /\
    (lz4_checked_flag_set_p_typed flags 4 = false -> end_ - pos >= 8 -> ssz <= end_ - (pos + 8) ->
     next_pos < end_ -> lz4_checked_flag_set_p_typed flags 1 = false ->
      lz4_checked_validate_skip_frame_typed buf pos end_ flags mt = lz4_checked_meta_fail_typed mt (-11)) /\
    (lz4_checked_flag_set_p_typed flags 4 = false -> end_ - pos >= 8 -> ssz <= end_ - (pos + 8) ->
     (next_pos >= end_ \/ lz4_checked_flag_set_p_typed flags 1 = true) ->
      lz4_checked_validate_skip_frame_typed buf pos end_ flags mt =
        lz4_checked_meta_write_typed mt next_pos 0 0 0 0 (-1) 0 0 next_pos 0) := by
  dsimp only; and_intros
  . intro hbad; unfold lz4_checked_validate_skip_frame_typed; dsimp only
    by_cases hf : lz4_checked_flag_set_p_typed flags 4 = true
    . rw [dite_eq_left hf]
    rw [dite_eq_right hf]
    by_cases hlt8 : end_ - pos < 8
    . rw [dite_eq_left hlt8]
    rw [dite_eq_right hlt8, dite_eq_left]; rcases hbad with h | h | h
    . exact absurd h hf
    . omega
    . exact h
  . intro hnf4 hge8 hle hlt hnf1; unfold lz4_checked_validate_skip_frame_typed; dsimp only
    rw [dite_eq_right (by rw [hnf4]; decide), dite_eq_right (by omega), dite_eq_right (by omega),
      dite_eq_left (by rw [dite_eq_left hlt, hnf1]; rfl)]
  . intro hnf4 hge8 hle hok; unfold lz4_checked_validate_skip_frame_typed; dsimp only
    rw [dite_eq_right (by rw [hnf4]; decide), dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right]
    rcases hok with h | h
    . rw [dite_eq_right (by omega)]; decide
    . split <;> simp only [h, lB, not_false_eq_true]

/-- Universal Theorem 15: uncompressed `Content_Checksum` mismatch (`-10`), trailing bytes
    without `FLAG-ALLOW-TRAILING` (`-11`), and clean `meta-write` finalization in
    `finish-frame-into`. -/
theorem lz4_content_checksum_and_trailing_universal
    (buf mt : List Int) (first_blk bp end_ flags flg bmax has_csize csize has_ccksum has_dict
      bcount total_dec : Int) (all_uncomp : Bool) :
    let need_ck : Int := if _h : has_ccksum = 1 then 4 else 0
    (end_ - bp >= need_ck -> forall hge_fb : bp >= first_blk, (has_csize = 1 -> total_dec = csize) ->
     has_ccksum = 1 -> all_uncomp = true -> Ne (lz4_checked_get_le32_typed buf bp)
       (lz4_checked_xxh_uncomp_chain_typed buf first_blk 0 0 bp (!(decide (aFxAndInt flg 16 = 0)))
         total_dec 606290984 2246822519 0 1640531535 0 0 0 0 0 (bp - first_blk + 1) (by omega)) ->
      lz4_checked_finish_frame_into_typed buf first_blk bp end_ flags flg bmax has_csize csize
        has_ccksum has_dict bcount total_dec all_uncomp mt = lz4_checked_meta_fail_typed mt (-10)) /\
    (end_ - bp >= need_ck -> forall hge_fb : bp >= first_blk, (has_csize = 1 -> total_dec = csize) ->
     (has_ccksum = 1 -> all_uncomp = true -> lz4_checked_get_le32_typed buf bp =
         lz4_checked_xxh_uncomp_chain_typed buf first_blk 0 0 bp (!(decide (aFxAndInt flg 16 = 0)))
           total_dec 606290984 2246822519 0 1640531535 0 0 0 0 0 (bp - first_blk + 1) (by omega)) ->
     bp + need_ck < end_ -> lz4_checked_flag_set_p_typed flags 1 = false ->
      lz4_checked_finish_frame_into_typed buf first_blk bp end_ flags flg bmax has_csize csize
        has_ccksum has_dict bcount total_dec all_uncomp mt = lz4_checked_meta_fail_typed mt (-11)) /\
    (end_ - bp >= need_ck -> forall hge_fb : bp >= first_blk, (has_csize = 1 -> total_dec = csize) ->
     (has_ccksum = 1 -> all_uncomp = true -> lz4_checked_get_le32_typed buf bp =
         lz4_checked_xxh_uncomp_chain_typed buf first_blk 0 0 bp (!(decide (aFxAndInt flg 16 = 0)))
           total_dec 606290984 2246822519 0 1640531535 0 0 0 0 0 (bp - first_blk + 1) (by omega)) ->
     (bp + need_ck >= end_ \/ lz4_checked_flag_set_p_typed flags 1 = true) ->
      lz4_checked_finish_frame_into_typed buf first_blk bp end_ flags flg bmax has_csize csize
        has_ccksum has_dict bcount total_dec all_uncomp mt =
        lz4_checked_meta_write_typed mt (bp + need_ck) bmax bcount total_dec has_csize
          (if _h : has_csize = 1 then csize else -1) has_ccksum has_dict (bp + need_ck) flg) := by
  dsimp only
  have hcs_f : (has_csize = 1 -> total_dec = csize) ->
      Not (((decide (has_csize = 1)) && (!(decide (total_dec = csize)))) = true) := by
    intro hcs; simp only [lB]; intro h; exact h.2 (hcs h.1)
  and_intros
  . intro hge_ck hge_fb hcs hck huncomp hne; unfold lz4_checked_finish_frame_into_typed; dsimp only
    rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (hcs_f hcs),
      dite_eq_left (by rw [dite_eq_left hck, dite_eq_left huncomp]; simp only [lB]; exact hne)]
  . intro hge_ck hge_fb hcs hck_ok hlt hnf1; unfold lz4_checked_finish_frame_into_typed; dsimp only
    rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (hcs_f hcs),
      dite_eq_right (by split; (split; (rename_i h1 h2; rw [hck_ok h1 h2]; simp); simp); simp),
      dite_eq_left (by rw [dite_eq_left hlt, hnf1]; rfl)]
  . intro hge_ck hge_fb hcs hck_ok htrail; unfold lz4_checked_finish_frame_into_typed; dsimp only
    rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (hcs_f hcs),
      dite_eq_right (by split; (split; (rename_i h1 h2; rw [hck_ok h1 h2]; simp); simp); simp), dite_eq_right]
    rcases htrail with h | h
    . rw [dite_eq_right (by omega)]; decide
    . repeat' split
      all_goals simp only [h, lB, not_false_eq_true]

/-! ### Private Structural Hygiene & Meta-Independence Lemmas for Theorems 16 & 17 -/

private def FormOk (mt r : List Int) : Prop :=
  (exists e, e < 0 /\ r = lz4_checked_meta_fail_typed mt e) \/ (exists s0 s1 s2 s3 s4 s5 s6 s7 s8 s9, s0 > 0 /\
    r = lz4_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9)

private theorem form_fail (mt : List Int) (e : Int) (h : e < 0) : FormOk mt (lz4_checked_meta_fail_typed mt e) := by
  exact Or.inl (Exists.intro e (And.intro h rfl))

private theorem form_write (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) (h : s0 > 0) :
    FormOk mt (lz4_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) := by
  exact Or.inr (Exists.intro s0 (Exists.intro s1 (Exists.intro s2 (Exists.intro s3 (Exists.intro s4 (Exists.intro s5
    (Exists.intro s6 (Exists.intro s7 (Exists.intro s8 (Exists.intro s9 (And.intro h rfl)))))))))))

private theorem dite_pred {A : Type} {P : A -> Prop} {c : Prop} [Decidable c] {a : c -> A} {b : Not c -> A}
    (ha : forall h, P (a h)) (hb : forall h, P (b h)) : P (if h : c then a h else b h) := by
  by_cases hc : c
  . rw [dite_eq_left hc]; exact ha hc
  . rw [dite_eq_right hc]; exact hb hc

private theorem dite_pred2 {A : Type} {P : A -> A -> Prop} {c : Prop} [Decidable c] {a1 a2 : c -> A}
    {b1 b2 : Not c -> A} (ha : forall h, P (a1 h) (a2 h)) (hb : forall h, P (b1 h) (b2 h)) :
    P (if h : c then a1 h else b1 h) (if h : c then a2 h else b2 h) := by
  by_cases hc : c
  . rw [dite_eq_left hc, dite_eq_left hc]; exact ha hc
  . rw [dite_eq_right hc, dite_eq_right hc]; exact hb hc

private theorem finish_frame_form (buf mt : List Int) (first_blk bp end_ flags flg bmax has_csize csize has_ccksum
    has_dict bcount total_dec : Int) (all_uncomp : Bool) (hbp : bp > 0) :
    FormOk mt (lz4_checked_finish_frame_into_typed buf first_blk bp end_ flags flg bmax has_csize csize has_ccksum
      has_dict bcount total_dec all_uncomp mt) := by
  unfold lz4_checked_finish_frame_into_typed; dsimp only
  repeat' (first | with_reducible exact form_fail mt _ (by omega) |
    with_reducible refine dite_pred (P := FormOk mt) (fun h => ?_) (fun h => ?_))
  exact form_write mt _ _ _ _ _ _ _ _ _ _ (by split <;> omega)

private theorem scan_blocks_form (buf : List Int) (first_blk cur end_ flags flg bmax has_csize csize has_ccksum
    has_dict max_out max_blks bcount total_dec : Int) (all_uncomp : Bool) (mt : List Int) (rem : Int)
    (hrem : rem >= 0) (hcur : cur >= 0) :
    FormOk mt (lz4_checked_scan_blocks_into_typed buf first_blk cur end_ flags flg bmax has_csize csize has_ccksum
      has_dict max_out max_blks bcount total_dec all_uncomp mt rem hrem) := by
  fun_induction lz4_checked_scan_blocks_into_typed buf first_blk cur end_ flags flg bmax has_csize csize has_ccksum
    has_dict max_out max_blks bcount total_dec all_uncomp mt rem hrem
  . exact form_fail mt _ (by omega)
  . exact form_fail mt _ (by omega)
  . exact finish_frame_form _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ (by omega)
  . rename_i hneg; exact form_fail mt _ hneg
  . rename_i word1 _ _ _ _ _ _ _ _ ih
    have hbsz_nn : 0 <= aFxAndInt word1 2147483647 := (alien_fxAndInt_mask_bounds word1 2147483647 (by decide)).1
    have hbck_nn : 0 <= (if _h : aFxAndInt flg 16 = 0 then (0 : Int) else 4) := by split <;> omega
    exact ih (by omega)

private theorem validate_frame_into_form (buf mt : List Int) (pos end_ flags max_out max_blks : Int) :
    FormOk mt (lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out max_blks mt) := by
  unfold lz4_checked_lz4_validate_frame_into_typed; dsimp only
  refine dite_pred (P := FormOk mt) (fun h => form_fail mt _ (by omega)) (fun h => ?_)
  refine dite_pred (P := FormOk mt) (fun h => form_fail mt _ (by omega)) (fun hbad => ?_)
  have hp : 0 <= pos := by
    by_cases hcb : lz4_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true
    . simp only [lz4_checked_check_bounds_typed, lB] at hcb; omega
    . exact absurd (by rw [dite_eq_left (by simp only [lB]; exact Bool.eq_false_iff.mpr hcb)]) hbad
  have := get_le32_bounds buf (pos + 4)
  unfold lz4_checked_validate_std_frame_typed lz4_checked_validate_skip_frame_typed; dsimp only
  repeat' (first | with_reducible exact form_fail mt _ (by omega) |
    with_reducible refine dite_pred (P := FormOk mt) (fun h => ?_) (fun h => ?_))
  . exact scan_blocks_form _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ (by repeat' (first | omega | split))
  . exact form_write mt _ _ _ _ _ _ _ _ _ _ (by omega)

private theorem finish_frame_rc_indep (buf : List Int) (first_blk bp end_ flags flg bmax has_csize csize has_ccksum
    has_dict bcount total_dec : Int) (all_uncomp : Bool) (mt1 mt2 : List Int) (hm1 : 10 <= aI64VecLenTyped mt1)
    (hm2 : 10 <= aI64VecLenTyped mt2) :
    lz4_checked_lz4_meta_rc_typed (lz4_checked_finish_frame_into_typed buf first_blk bp end_ flags flg bmax has_csize
      csize has_ccksum has_dict bcount total_dec all_uncomp mt1) =
    lz4_checked_lz4_meta_rc_typed (lz4_checked_finish_frame_into_typed buf first_blk bp end_ flags flg bmax has_csize
      csize has_ccksum has_dict bcount total_dec all_uncomp mt2) := by
  unfold lz4_checked_finish_frame_into_typed; dsimp only
  repeat' (first
    | with_reducible rw [meta_fail_rc_typed _ _ hm1, meta_fail_rc_typed _ _ hm2]
    | with_reducible rw [meta_write_rc _ hm1, meta_write_rc _ hm2]
    | with_reducible refine dite_pred2 (P := fun r1 r2 => lz4_checked_lz4_meta_rc_typed r1 =
        lz4_checked_lz4_meta_rc_typed r2) (fun h => ?_) (fun h => ?_))

private theorem scan_blocks_rc_indep (buf : List Int) (first_blk cur end_ flags flg bmax has_csize csize has_ccksum
    has_dict max_out max_blks bcount total_dec : Int) (all_uncomp : Bool) (mt1 mt2 : List Int) (rem : Int)
    (hrem : rem >= 0) (hm1 : 10 <= aI64VecLenTyped mt1) (hm2 : 10 <= aI64VecLenTyped mt2) :
    lz4_checked_lz4_meta_rc_typed (lz4_checked_scan_blocks_into_typed buf first_blk cur end_ flags flg bmax has_csize
      csize has_ccksum has_dict max_out max_blks bcount total_dec all_uncomp mt1 rem hrem) =
    lz4_checked_lz4_meta_rc_typed (lz4_checked_scan_blocks_into_typed buf first_blk cur end_ flags flg bmax has_csize
      csize has_ccksum has_dict max_out max_blks bcount total_dec all_uncomp mt2 rem hrem) := by
  fun_induction lz4_checked_scan_blocks_into_typed buf first_blk cur end_ flags flg bmax has_csize csize has_ccksum
    has_dict max_out max_blks bcount total_dec all_uncomp mt1 rem hrem
  . rename_i hlt; unfold lz4_checked_scan_blocks_into_typed
    rw [dite_eq_left hlt, meta_fail_rc_typed _ _ hm1, meta_fail_rc_typed _ _ hm2]
  . rename_i hge hrem0; unfold lz4_checked_scan_blocks_into_typed
    rw [dite_eq_right hge, dite_eq_left hrem0, meta_fail_rc_typed _ _ hm1, meta_fail_rc_typed _ _ hm2]
  . rename_i hge hpos _ _ _ _ hzero; unfold lz4_checked_scan_blocks_into_typed; dsimp only
    rw [dite_eq_right hge, dite_eq_right hpos, dite_eq_left hzero]
    exact finish_frame_rc_indep _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ hm1 hm2
  . rename_i hge hpos _ _ _ _ hnz _ hneg; unfold lz4_checked_scan_blocks_into_typed; dsimp only
    rw [dite_eq_right hge, dite_eq_right hpos, dite_eq_right hnz, dite_eq_left hneg, meta_fail_rc_typed _ _ hm1,
      meta_fail_rc_typed _ _ hm2]
  . rename_i hge hpos _ _ _ _ hnz _ hnn _ _ _ _ ih; conv => rhs; arg 1; unfold lz4_checked_scan_blocks_into_typed
    dsimp only; rw [dite_eq_right hge, dite_eq_right hpos, dite_eq_right hnz, dite_eq_right hnn]; exact ih

/-- Universal Theorem 16: `lz4-validate-frame-into` preserves `len(meta)` unconditionally,
    clears all available slots to `-1` when `len(meta) < 10`, and on any error (`rc <= 0`)
    with `len(meta) >= 10` clears all stale slots `1..9` to `-1`. -/
theorem lz4_validate_into_error_hygiene_universal (buf mt : List Int) (pos end_ flags max_out max_blks : Int) :
    let res := lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out max_blks mt
    aI64VecLenTyped res = aI64VecLenTyped mt /\ (aI64VecLenTyped mt < 10 -> lz4_checked_lz4_meta_rc_typed res = -1 /\
      forall j : Int, 0 <= j -> j < aI64VecLenTyped mt -> aI64VecRefTyped res j = -1) /\
    (10 <= aI64VecLenTyped mt -> lz4_checked_lz4_meta_rc_typed res <= 0 -> lz4_checked_lz4_meta_rc_typed res < 0 /\
      aI64VecRefTyped res 0 = lz4_checked_lz4_meta_rc_typed res /\
      forall j : Int, 1 <= j -> j < 10 -> aI64VecRefTyped res j = -1) := by
  dsimp only
  rcases validate_frame_into_form buf mt pos end_ flags max_out max_blks with h | h
  . refine h.elim fun e h => ?_
    have hlen : aI64VecLenTyped (lz4_checked_meta_fail_typed mt e) = aI64VecLenTyped mt := by
      unfold lz4_checked_meta_fail_typed; exact meta_write_len mt _ _ _ _ _ _ _ _ _ _
    rw [h.2]; and_intros
    . exact hlen
    . intro hlt; and_intros
      . unfold lz4_checked_lz4_meta_rc_typed; rw [hlen, dite_eq_left hlt]
      . intro j hj0 hj1; unfold lz4_checked_meta_fail_typed; exact meta_write_short_ref mt hlt _ _ _ _ _ _
            _ _ _ _ j hj0 hj1
    . intro hge _; rw [meta_fail_rc_typed mt e hge]; and_intros
      . exact h.1
      . unfold lz4_checked_meta_fail_typed; rw [meta_write_ref mt hge _ _ _ _ _ _ _ _ _ _ 0 (by omega) (by omega)]; rfl
      . intro j hj1 hj10; unfold lz4_checked_meta_fail_typed
        rw [meta_write_ref mt hge _ _ _ _ _ _ _ _ _ _ j (by omega) hj10]
        simp only [show Not (j = 0) by omega, reduceIte, ite_self]
  . refine h.elim fun s0 h => h.elim fun s1 h => h.elim fun s2 h => h.elim fun s3 h => h.elim fun s4 h =>
      h.elim fun s5 h => h.elim fun s6 h => h.elim fun s7 h => h.elim fun s8 h => h.elim fun s9 h => ?_
    rw [h.2]; and_intros
    . exact meta_write_len mt _ _ _ _ _ _ _ _ _ _
    . intro hlt; and_intros
      . unfold lz4_checked_lz4_meta_rc_typed; rw [meta_write_len, dite_eq_left hlt]
      . intro j hj0 hj1; exact meta_write_short_ref mt hlt _ _ _ _ _ _ _ _ _ _ j hj0 hj1
    . intro hge hle0; rw [meta_write_rc mt hge] at hle0; omega

/-- Universal Theorem 17: `lz4-valid?` returns `true` iff `lz4-validate-frame > 0`, and for any
    reusable `meta` (`len >= 10`), `lz4-meta-rc (lz4-validate-frame-into ... meta)` equals
    `lz4-validate-frame` independently of stale `meta` contents. -/
theorem lz4_valid_iff_rc_pos_universal (buf mt : List Int) (pos end_ flags max_out max_blks : Int)
    (hmt : 10 <= aI64VecLenTyped mt) : (lz4_checked_lz4_meta_rc_typed
      (lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out max_blks mt) =
     lz4_checked_lz4_validate_frame_typed buf pos end_ flags max_out max_blks) /\
    (lz4_checked_lz4_valid_p_typed buf pos end_ flags max_out max_blks = true <->
     lz4_checked_lz4_validate_frame_typed buf pos end_ flags max_out max_blks > 0) /\
    (lz4_checked_lz4_valid_p_typed buf pos end_ flags max_out max_blks = true <-> lz4_checked_lz4_meta_rc_typed
       (lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out max_blks mt) > 0) := by
  have hnew_len : 10 <= aI64VecLenTyped lz4_checked_lz4_meta_new_typed := by decide
  have hind : lz4_checked_lz4_meta_rc_typed (lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out
      max_blks mt) = lz4_checked_lz4_validate_frame_typed buf pos end_ flags max_out max_blks := by
    unfold lz4_checked_lz4_validate_frame_typed lz4_checked_lz4_validate_frame_into_typed
    rw [dite_eq_right (show Not (aI64VecLenTyped mt < 10) by omega),
      dite_eq_right (show Not (aI64VecLenTyped lz4_checked_lz4_meta_new_typed < 10) by omega)]
    unfold lz4_checked_validate_std_frame_typed lz4_checked_validate_skip_frame_typed; dsimp only
    repeat' (first
      | with_reducible rw [meta_fail_rc_typed _ _ hmt, meta_fail_rc_typed _ _ hnew_len]
      | with_reducible rw [meta_write_rc _ hmt, meta_write_rc _ hnew_len]
      | with_reducible exact scan_blocks_rc_indep _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ hmt hnew_len
      | with_reducible refine dite_pred2 (P := fun r1 r2 => lz4_checked_lz4_meta_rc_typed r1 =
          lz4_checked_lz4_meta_rc_typed r2) (fun h => ?_) (fun h => ?_))
  have hiff : lz4_checked_lz4_valid_p_typed buf pos end_ flags max_out max_blks = true <->
      lz4_checked_lz4_validate_frame_typed buf pos end_ flags max_out max_blks > 0 := by
    unfold lz4_checked_lz4_valid_p_typed; simp only [decide_eq_true_eq]
  exact And.intro hind (And.intro hiff (by rw [hind]; exact hiff))

/-- Universal Theorem 18: exact specification of `lz4-encode-uncomp-size` and
    `lz4-encode-uncomp-check` (`-1` on invalid args/bounds, `-12` on undersized `dst`,
    exact encoded byte size `>= 23` otherwise). -/
theorem lz4_encode_uncomp_size_and_check_universal (src_len dst_len wp : Int) :
    ((src_len < 0 \/ src_len > 67108864) -> lz4_checked_lz4_encode_uncomp_size_typed src_len = -1) /\
    (lz4_checked_lz4_encode_uncomp_size_typed 0 = 23) /\ (1 <= src_len -> src_len <= 67108864 ->
      lz4_checked_lz4_encode_uncomp_size_typed src_len = 23 + src_len + (Int.fdiv (src_len - 1) 65536 + 1) * 4) /\
    ((src_len < 0 \/ src_len > 67108864 \/ dst_len < 0 \/ wp < 0 \/ wp > dst_len) ->
      lz4_checked_lz4_encode_uncomp_check_typed src_len dst_len wp = -1) /\
    (0 <= src_len -> src_len <= 67108864 -> 0 <= dst_len -> 0 <= wp -> wp <= dst_len ->
     dst_len - wp < lz4_checked_lz4_encode_uncomp_size_typed src_len ->
      lz4_checked_lz4_encode_uncomp_check_typed src_len dst_len wp = -12) /\
    (0 <= src_len -> src_len <= 67108864 -> 0 <= dst_len -> 0 <= wp -> wp <= dst_len ->
     dst_len - wp >= lz4_checked_lz4_encode_uncomp_size_typed src_len ->
      lz4_checked_lz4_encode_uncomp_check_typed src_len dst_len wp =
        lz4_checked_lz4_encode_uncomp_size_typed src_len) := by
  have hsz_pos : forall n : Int, 0 <= n -> n <= 67108864 -> 23 <= lz4_checked_lz4_encode_uncomp_size_typed n := by
    intro n h0 h1; unfold lz4_checked_lz4_encode_uncomp_size_typed lz4_checked_div_pos_typed; dsimp only
    rw [dite_eq_right (by simp only [lB]; omega)]; split
    . omega
    . rw [dite_eq_right (by omega), Int.fdiv_eq_ediv_of_nonneg (n - 1) (by omega)]; omega
  have hneg : src_len < 0 \/ src_len > 67108864 -> lz4_checked_lz4_encode_uncomp_size_typed src_len = -1 := by
    intro hbad; unfold lz4_checked_lz4_encode_uncomp_size_typed; rw [dite_eq_left (by simp only [lB]; exact hbad)]
  and_intros
  . exact hneg
  . decide
  . intro h1 h2; unfold lz4_checked_lz4_encode_uncomp_size_typed lz4_checked_div_pos_typed; dsimp only
    rw [dite_eq_right (by simp only [lB]; omega), dite_eq_right (by omega), dite_eq_right (by omega)]
  . intro hbad; unfold lz4_checked_lz4_encode_uncomp_check_typed; dsimp only; rw [dite_eq_left]; simp only [lB]
    by_cases hb : src_len < 0 \/ src_len > 67108864
    . have := hneg hb; omega
    . omega
  . intro hs0 hs1 hd0 hw0 hwd hlt; have := hsz_pos src_len hs0 hs1
    unfold lz4_checked_lz4_encode_uncomp_check_typed; dsimp only
    rw [dite_eq_right (by simp only [lB]; omega), dite_eq_left hlt]
  . intro hs0 hs1 hd0 hw0 hwd hge; have := hsz_pos src_len hs0 hs1
    unfold lz4_checked_lz4_encode_uncomp_check_typed; dsimp only
    rw [dite_eq_right (by simp only [lB]; omega), dite_eq_right (by omega)]

private theorem fxand_mod (x c : Int) (k : Nat) (hx0 : 0 <= x) (hx1 : x <= 4294967295)
    (hc : (Int.emod c aFxModVal).toNat = 2 ^ k - 1) : aFxAndInt x c = x % 2 ^ k := by
  have hlt : x.toNat % 2 ^ k <= x.toNat := Nat.mod_le _ _
  unfold aFxAndInt; rw [show Int.emod x aFxModVal = x from Int.emod_eq_of_lt hx0 (by unfold aFxModVal; omega), hc,
    Nat.and_two_pow_sub_one_eq_mod, fxWrap_u32 _ (by simp only [Int.ofNat_eq_natCast]; omega)
    (by simp only [Int.ofNat_eq_natCast]; omega)]
  simp only [Int.ofNat_eq_natCast, Int.natCast_emod, Int.natCast_pow, Int.toNat_of_nonneg hx0]; rfl

private theorem fxshr_div (v k : Int) (n : Nat) (hv0 : 0 <= v) (hv1 : v <= 4294967295)
    (hk : (Int.emod (aFxWrap k) 64).toNat = n) : aFxShrInt v k = v / 2 ^ n := by
  have hp : (0 : Int) < 2 ^ n := Int.pow_pos (by omega); have h1 : 0 <= v / 2 ^ n := Int.ediv_nonneg hv0 (by omega)
  have h2 : v / 2 ^ n <= v := Int.ediv_le_self _ hv0
  unfold aFxShrInt; dsimp only; rw [hk, fxWrap_u32 v hv0 hv1, Int.fdiv_eq_ediv_of_nonneg v (by omega)]
  exact fxWrap_u32 _ (by omega) (by omega)

private theorem get_u8_put_u8_same (xs : List Int) (i v : Int) (hi0 : 0 <= i) (hi1 : i < aU8VecLenTyped xs)
    (hv0 : 0 <= v) (hv1 : v <= 255) : lz4_checked_get_u8_typed (lz4_checked_put_u8_typed xs i v) i = v := by
  unfold lz4_checked_put_u8_typed; rw [dite_eq_left (by simp only [lB]; omega)]; unfold lz4_checked_get_u8_typed
  rw [alien_u8Len_set, dite_eq_left (by simp only [lB]; omega)]; exact alien_u8Ref_set_same xs i v hi0 hi1 hv0 hv1

private theorem get_u8_put_u8_ne (xs : List Int) (i j v : Int) (hne : Ne j i) :
    lz4_checked_get_u8_typed (lz4_checked_put_u8_typed xs i v) j = lz4_checked_get_u8_typed xs j := by
  unfold lz4_checked_put_u8_typed; split
  . rename_i h; simp only [lB] at h; unfold lz4_checked_get_u8_typed; rw [alien_u8Len_set]; split
    . rename_i hj; simp only [lB] at hj; exact alien_u8Ref_set_ne xs i j v (by omega) (by omega) hne
    . rfl
  . rfl

private theorem get_u8_put_le32_disjoint (xs : List Int) (p j v : Int) (hdisj : j < p \/ p + 4 <= j) :
    lz4_checked_get_u8_typed (lz4_checked_put_le32_typed xs p v) j = lz4_checked_get_u8_typed xs j := by
  unfold lz4_checked_put_le32_typed; repeat rw [get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem get_le32_put_le32_same (xs : List Int) (p v : Int) (hp0 : 0 <= p) (hp1 : p + 4 <= aU8VecLenTyped xs)
    (hv0 : 0 <= v) (hv1 : v <= 4294967295) : lz4_checked_get_le32_typed (lz4_checked_put_le32_typed xs p v) p = v := by
  have hb0 := aFxAndInt_255_bounds v; have hb1 := aFxAndInt_255_bounds (aFxShrInt v 8)
  have hb2 := aFxAndInt_255_bounds (aFxShrInt v 16); have hb3 := aFxAndInt_255_bounds (aFxShrInt v 24)
  unfold lz4_checked_get_le32_typed lz4_checked_put_le32_typed
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
    get_u8_put_u8_same _ _ _ (by omega) (by omega) hb0.1 hb0.2, get_u8_put_u8_ne _ _ _ _ (by omega),
    get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len]; omega) hb1.1 hb1.2,
    get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len]; omega)
    hb2.1 hb2.2, get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len, put_u8_len]; omega) hb3.1 hb3.2,
    fxand_mod v 255 8 hv0 hv1 (by decide), fxshr_div v 8 8 hv0 hv1 (by decide), fxshr_div v 16 16 hv0 hv1 (by decide),
    fxshr_div v 24 24 hv0 hv1 (by decide), fxand_mod _ 255 8 (by omega) (by omega) (by decide),
    fxand_mod _ 255 8 (by omega) (by omega) (by decide), fxand_mod _ 255 8 (by omega) (by omega) (by decide)]; omega

private theorem get_le32_put_le32_disjoint (xs : List Int) (p q v : Int) (h : q + 4 <= p \/ p + 4 <= q) :
    lz4_checked_get_le32_typed (lz4_checked_put_le32_typed xs p v) q = lz4_checked_get_le32_typed xs q := by
  unfold lz4_checked_get_le32_typed; repeat rw [get_u8_put_le32_disjoint _ _ _ _ (by omega)]

private theorem get_u8_copy_u8_loop_lt (dst : List Int) (doff : Int) (src : List Int) (soff i n rem j : Int)
    (hrem : rem >= 0) (hj : j < doff + i) :
    lz4_checked_get_u8_typed (lz4_checked_copy_u8_loop_typed dst doff src soff i n rem hrem) j =
      lz4_checked_get_u8_typed dst j := by
  fun_induction lz4_checked_copy_u8_loop_typed dst doff src soff i n rem hrem <;> try rfl
  rename_i ih; rw [ih (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem get_u8_write_uncomp_blocks_lt (dst : List Int) (dp : Int) (src : List Int) (soff left rem j : Int)
    (hrem : rem >= 0) (hj : j < dp) :
    lz4_checked_get_u8_typed (lz4_checked_write_uncomp_blocks_typed dst dp src soff left rem hrem) j =
      lz4_checked_get_u8_typed dst j := by
  fun_induction lz4_checked_write_uncomp_blocks_typed dst dp src soff left rem hrem <;> try rfl
  rename_i chunk _ _ ih; have hcp : chunk > 0 := by dsimp only [chunk]; split <;> omega
  rw [ih (by omega), get_u8_copy_u8_loop_lt _ _ _ _ _ _ _ _ _ (by omega), get_u8_put_le32_disjoint _ _ _ _ (by omega)]

private theorem get_le32_copy_u8_loop_lt (dst : List Int) (doff : Int) (src : List Int) (soff i n rem q : Int)
    (hrem : rem >= 0) (hq : q + 4 <= doff + i) :
    lz4_checked_get_le32_typed (lz4_checked_copy_u8_loop_typed dst doff src soff i n rem hrem) q =
      lz4_checked_get_le32_typed dst q := by
  unfold lz4_checked_get_le32_typed; repeat rw [get_u8_copy_u8_loop_lt _ _ _ _ _ _ _ _ hrem (by omega)]

private theorem get_le32_write_uncomp_blocks_lt (dst : List Int) (dp : Int) (src : List Int) (soff left rem q : Int)
    (hrem : rem >= 0) (hq : q + 4 <= dp) :
    lz4_checked_get_le32_typed (lz4_checked_write_uncomp_blocks_typed dst dp src soff left rem hrem) q =
      lz4_checked_get_le32_typed dst q := by
  unfold lz4_checked_get_le32_typed; repeat rw [get_u8_write_uncomp_blocks_lt _ _ _ _ _ _ _ hrem (by omega)]

/-- Universal Theorem 19: `lz4-encode-uncomp-into` leaves `dst` completely untouched (`= dst`)
    on any invalid `src` span or `-1`/`-12` check failure, unconditionally preserves
    `aU8VecLenTyped dst`, and on any valid non-empty input (`1 <= src_len <= 67108864`) emits
    exact 64-bit little-endian `Content_Size`, exact `HC`, exact first uncompressed block header
    word (`0x80000000 | min(src_len, 65536)`), and exact `xxh32-uncomp-hdr` for `>= 16 MiB`. -/
theorem lz4_encode_uncomp_into_error_untouched_universal (src dst : List Int) (src_off src_len wp : Int) :
    ((lz4_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = false \/
      lz4_checked_lz4_encode_uncomp_check_typed src_len (aU8VecLenTyped dst) wp < 0) ->
      lz4_checked_lz4_encode_uncomp_into_typed src src_off src_len dst wp = dst) /\
    aU8VecLenTyped (lz4_checked_lz4_encode_uncomp_into_typed src src_off src_len dst wp) = aU8VecLenTyped dst /\
    (lz4_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = true ->
     1 <= src_len -> src_len <= 67108864 -> 0 <= wp ->
     wp + lz4_checked_lz4_encode_uncomp_size_typed src_len <= aU8VecLenTyped dst ->
      let out := lz4_checked_lz4_encode_uncomp_into_typed src src_off src_len dst wp
      lz4_checked_get_le32_typed out (wp + 6) = src_len /\ lz4_checked_get_le32_typed out (wp + 10) = 0 /\
      lz4_checked_get_u8_typed out (wp + 14) = lz4_checked_xxh32_uncomp_hdr_typed src_len /\
      lz4_checked_get_le32_typed out (wp + 15) = 2147483648 + (if src_len > 65536 then 65536 else src_len)) /\
    (0 <= src_len -> src_len <= 67108864 -> lz4_checked_xxh32_uncomp_hdr_typed src_len =
        aFxAndInt (aFxShrInt (lz4_checked_xxh_avalanche_typed (lz4_checked_xxh_step1_typed (lz4_checked_xxh_step1_typed
            (lz4_checked_xxh_step4_typed (lz4_checked_xxh_step4_typed 374761403 (16492 + (src_len % 65536) * 65536))
              (src_len / 65536)) 0) 0)) 8) 255) := by
  have hbadc : forall (hbad : (if _h : (!lz4_checked_check_span_typed (aU8VecLenTyped src) src_off src_len) = true
      then true else decide (lz4_checked_lz4_encode_uncomp_check_typed src_len (aU8VecLenTyped dst) wp < 0)) = true),
      lz4_checked_lz4_encode_uncomp_into_typed src src_off src_len dst wp = dst := by
    intro hbad; unfold lz4_checked_lz4_encode_uncomp_into_typed; rw [dite_eq_left hbad]
  and_intros
  . intro hbad; apply hbadc; rcases hbad with h | h
    . rw [dite_eq_left (by simp only [h, Bool.not_false])]
    . split
      . rfl
      . simp only [lB]; exact h
  . by_cases hbad : (if _h : (!lz4_checked_check_span_typed (aU8VecLenTyped src) src_off src_len) = true then true
        else decide (lz4_checked_lz4_encode_uncomp_check_typed src_len (aU8VecLenTyped dst) wp < 0)) = true
    . rw [hbadc hbad]
    . unfold lz4_checked_lz4_encode_uncomp_into_typed; dsimp only; rw [dite_eq_right hbad]
      simp only [put_le32_len, put_u8_len, write_uncomp_blocks_len]
  . intro hsp hlo hhi hwp hdst_cap
    have hsz := lz4_encode_uncomp_size_and_check_universal src_len (aU8VecLenTyped dst) wp
    have hfdiv_nn : 0 <= Int.fdiv (src_len - 1)
        65536 := by rw [Int.fdiv_eq_ediv_of_nonneg (src_len - 1) (by omega)]; omega
    have hsz_eq := hsz.2.2.1 hlo hhi; have hdlen_nn := alien_u8Len_nonneg dst
    have hchk := hsz.2.2.2.2.2 (by omega) hhi hdlen_nn hwp (by omega) (by omega)
    have hhc_b : 0 <= lz4_checked_xxh32_uncomp_hdr_typed src_len /\ lz4_checked_xxh32_uncomp_hdr_typed
        src_len <= 255 := by
      unfold lz4_checked_xxh32_uncomp_hdr_typed; exact aFxAndInt_255_bounds _
    dsimp only; unfold lz4_checked_lz4_encode_uncomp_into_typed; dsimp only
    rw [dite_eq_right
        (by rw [hsp]; simp only [Bool.not_true, Bool.false_eq_true, reduceDIte, decide_eq_true_eq]; omega)]
    let d1 := lz4_checked_put_u8_typed (lz4_checked_put_u8_typed (lz4_checked_put_le32_typed dst wp 407708164) (wp + 4)
      108) (wp + 5) 64
    let d2 := lz4_checked_put_le32_typed (lz4_checked_put_le32_typed d1 (wp + 6) src_len) (wp + 10) 0
    let d3 := lz4_checked_put_u8_typed d2 (wp + 14) (lz4_checked_xxh32_uncomp_hdr_typed src_len)
    have hd1_len : aU8VecLenTyped d1 = aU8VecLenTyped dst := by simp only [d1, put_u8_len, put_le32_len]
    have hd2_len : aU8VecLenTyped d2 = aU8VecLenTyped dst := by simp only [d2, put_le32_len, hd1_len]
    have hd3_len : aU8VecLenTyped d3 = aU8VecLenTyped dst := by simp only [d3, put_u8_len, hd2_len]
    have hd3 : forall q, q + 4 <= wp + 14 -> lz4_checked_get_le32_typed d3 q = lz4_checked_get_le32_typed d2 q := by
      intro q hq; unfold lz4_checked_get_le32_typed; repeat rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
    and_intros
    . rw [get_le32_put_le32_disjoint _ _ _ _ (by omega), get_le32_put_le32_disjoint _ _ _ _ (by omega),
        get_le32_write_uncomp_blocks_lt _ _ _ _ _ _ _ _ (by omega)]
      change lz4_checked_get_le32_typed d3 (wp + 6) = src_len
      rw [hd3 _ (by omega), get_le32_put_le32_disjoint _ _ _ _ (by omega),
        get_le32_put_le32_same _ _ _ (by omega) (by rw [hd1_len]; omega) (by omega) (by omega)]
    . rw [get_le32_put_le32_disjoint _ _ _ _ (by omega), get_le32_put_le32_disjoint _ _ _ _ (by omega),
        get_le32_write_uncomp_blocks_lt _ _ _ _ _ _ _ _ (by omega)]; change lz4_checked_get_le32_typed d3 (wp + 10) = 0
      rw [hd3 _ (by omega), get_le32_put_le32_same _ _ _ (by omega) (by rw [put_le32_len, hd1_len]; omega) (by omega)
        (by omega)]
    . rw [get_u8_put_le32_disjoint _ _ _ _ (by omega), get_u8_put_le32_disjoint _ _ _ _ (by omega),
        get_u8_write_uncomp_blocks_lt _ _ _ _ _ _ _ _ (by omega)]
      change lz4_checked_get_u8_typed d3 (wp + 14) = lz4_checked_xxh32_uncomp_hdr_typed src_len
      rw [get_u8_put_u8_same _ _ _ (by omega) (by rw [hd2_len]; omega) hhc_b.1 hhc_b.2]
    . rw [get_le32_put_le32_disjoint _ _ _ _ (by omega), get_le32_put_le32_disjoint _ _ _ _ (by omega)]
      unfold lz4_checked_write_uncomp_blocks_typed; dsimp only
      have hnb : 0 < lz4_checked_div_pos_typed (src_len - 1) 65536 + 1 := by
        unfold lz4_checked_div_pos_typed; rw [dite_eq_right (by omega), Int.fdiv_eq_ediv_of_nonneg _ (by omega)]; omega
      rw [dite_eq_right (show Not (src_len <= 0) by omega), dite_eq_right (by rw [dite_eq_right (by omega)]; omega)]
      have hc0 : 0 < (if _h : src_len > 65536 then (65536 : Int) else src_len) := by split <;> omega
      have hc1 : (if _h : src_len > 65536 then (65536 : Int) else src_len) <= 65536 := by split <;> omega
      rw [get_le32_write_uncomp_blocks_lt _ _ _ _ _ _ _ _ (by omega), get_le32_copy_u8_loop_lt _ _ _ _ _ _
          _ _ _ (by omega),
        get_le32_put_le32_same _ _ _ (by omega) (by rw [hd3_len]; omega) (by omega) (by omega)]; split <;> rfl
  . intro hs0 hs1; unfold lz4_checked_xxh32_uncomp_hdr_typed; dsimp only
    rw [fxand_mod src_len 65535 16 hs0 (by omega) (by decide), fxshr_div src_len 16 16 hs0 (by omega) (by decide),
      fxand_mod _ 65535 16 (by omega) (by omega) (by decide), Int.emod_eq_of_lt (a := src_len / 2 ^ 16) (by omega)
      (by omega)]; simp only [Int.reducePow]

/-! ## Section 3: Concrete End-to-End Witness Buffers & Theorems (Theorems 20..23) -/

private theorem sparseBuf_exists (n : Nat) (f : Nat -> Int) :
    exists l : List Int, l.length = n /\ forall j : Nat, j < n -> l[j]? = some (f j) := by
  exact Exists.intro (List.ofFn (fun i : Fin n => f i.1))
    (And.intro List.length_ofFn (fun j hj => by rw [List.getElem?_ofFn]; simp only [hj, reduceDIte]))

private noncomputable def sparseBuf (n : Nat) (f : Nat -> Int) : List Int :=
  Classical.choose (sparseBuf_exists n f)

private theorem sparseBuf_eq (n : Nat) (f : Nat -> Int) : sparseBuf n f = List.ofFn (fun i : Fin n => f i.1) := by
  have h := Classical.choose_spec (sparseBuf_exists n f); apply List.ext_getElem?; intro j
  rw [show sparseBuf n f = Classical.choose (sparseBuf_exists n f) from rfl]; by_cases hj : j < n
  . rw [h.2 j hj, List.getElem?_ofFn]; simp [hj]
  . rw [List.getElem?_eq_none (by omega), List.getElem?_eq_none (by simp; omega)]

private theorem dirtyMeta_exists : exists l : List Int, l.length = 10 /\ forall j : Nat, j < 10 -> l[j]? = some 170 :=
  sparseBuf_exists 10 (fun _ => 170)
private noncomputable def dirtyMeta : List Int :=
  Classical.choose dirtyMeta_exists

private theorem dirtyMeta_eq : dirtyMeta = List.ofFn (fun _ : Fin 10 => (170 : Int)) := by
  exact sparseBuf_eq 10 (fun _ => 170)

private noncomputable def witnessEmptyBuf : List Int :=
  sparseBuf 0 (fun _ => 0)

/-- Witness Theorem 20: official known `xxHash32("", 0) == 0x02CC5D05` (`46947589`) vector match. -/
theorem witness_xxh32_empty_vector : lz4_checked_lz4_xxh32_typed witnessEmptyBuf 0 0 = 46947589 := by
  rw [witnessEmptyBuf, sparseBuf_eq]; decide +kernel

private noncomputable def witnessSrc4 : List Int :=
  sparseBuf 4 (fun i => match i with | 0 => 65 | 1 => 66 | 2 => 67 | _ => 68)
private noncomputable def witnessDst31 : List Int :=
  sparseBuf 31 (fun _ => 170)

/-- Witness Theorem 21: canonical `lz4-encode-uncomp-into` on 4-byte `"ABCD"` payload into
    `0xAA`-dirtied 31-byte `dst` round-trips through `lz4-validate-frame-into` over `0xAA`-dirtied
    `meta` with `rc = 31 > 0`, exact 10-slot metadata `[31, 65536, 1, 4, 1, 4, 1, 0, 31, 108]`,
    verified `HC = 25`, verified `Content_Checksum = 2861960358`, and `lz4-valid? = true`. -/
theorem witness_encode_uncomp_roundtrip :
    let enc := lz4_checked_lz4_encode_uncomp_into_typed witnessSrc4 0 4 witnessDst31 0
    let res := lz4_checked_lz4_validate_frame_into_typed enc 0 31 0 1024 16 dirtyMeta
    lz4_checked_lz4_encode_uncomp_check_typed 4 (aU8VecLenTyped witnessDst31) 0 = 31 /\ aU8VecLenTyped enc = 31 /\
    lz4_checked_lz4_meta_rc_typed res = 31 /\ aI64VecRefTyped res 0 = 31 /\ aI64VecRefTyped res 1 = 65536 /\
    aI64VecRefTyped res 2 = 1 /\ aI64VecRefTyped res 3 = 4 /\ aI64VecRefTyped res 4 = 1 /\ aI64VecRefTyped res 5 = 4 /\
    aI64VecRefTyped res 6 = 1 /\ aI64VecRefTyped res 7 = 0 /\ aI64VecRefTyped res 8 = 31 /\
    aI64VecRefTyped res 9 = 108 /\ lz4_checked_lz4_valid_p_typed enc 0 31 0 1024 16 = true := by
  rw [witnessSrc4, witnessDst31, sparseBuf_eq, sparseBuf_eq, dirtyMeta_eq]; decide +kernel

private def compFrameByte (i : Nat) : Int :=
  match i with
  | 0 => 4   | 1 => 34  | 2 => 77  | 3 => 24   -- magic 0x184D2204
  | 4 => 96  | 5 => 64  | 6 => 130             -- FLG=0x60 (B.Indep), BD=0x40 (64 KiB), HC=0x82
  | 7 => 13  | 8 => 0   | 9 => 0   | 10 => 0   -- compressed block size = 13 (bit 31 = 0)
  | 11 => 67                                   -- seq 1 token 0x43 (4 lits, match len 3+4=7)
  | 12 => 65 | 13 => 66 | 14 => 67 | 15 => 68  -- 4 literals "ABCD"
  | 16 => 4  | 17 => 0                         -- offset = 4 (LE16)
  | 18 => 80                                   -- seq 2 (final) token 0x50 (5 lits, last-5 & last-12 ok)
  | 19 => 49 | 20 => 50 | 21 => 51 | 22 => 52 | 23 => 53 -- 5 final literals "12345"
  | _ => 0                                     -- [24..28) EndMark = 0
private noncomputable def witnessCompFrameBuf : List Int :=
  sparseBuf 28 compFrameByte

/-- Witness Theorem 22: valid compressed LZ4 Frame v1.6.4 (28 B) with verified `HC = 130` and
    a 13-byte compressed block containing 4 literals + back-reference match (offset 4, len 7) +
    5 final literals (satisfying last-5 and last-12 rules) is accepted with `rc = 28`, exact
    `total_decoded_bytes = 16`, 10-slot metadata `[28, 65536, 1, 16, 0, -1, 0, 0, 28, 96]`,
    and `lz4-valid? = true`. -/
theorem witness_comp_block_literal_and_match_accepted :
    let res := lz4_checked_lz4_validate_frame_into_typed witnessCompFrameBuf 0 28 0 1024 16 dirtyMeta
    lz4_checked_lz4_meta_rc_typed res = 28 /\ aI64VecRefTyped res 0 = 28 /\ aI64VecRefTyped res 1 = 65536 /\
    aI64VecRefTyped res 2 = 1 /\ aI64VecRefTyped res 3 = 16 /\ aI64VecRefTyped res 4 = 0 /\
    aI64VecRefTyped res 5 = -1 /\ aI64VecRefTyped res 6 = 0 /\ aI64VecRefTyped res 7 = 0 /\
    aI64VecRefTyped res 8 = 28 /\ aI64VecRefTyped res 9 = 96 /\
    lz4_checked_lz4_valid_p_typed witnessCompFrameBuf 0 28 0 1024 16 = true := by
  rw [witnessCompFrameBuf, sparseBuf_eq, dirtyMeta_eq]; decide +kernel

private def skipFrameByte (i : Nat) : Int :=
  match i with
  | 0 => 80 | 1 => 42 | 2 => 77 | 3 => 24   -- skippable magic 0x184D2A50
  | 4 => 4  | 5 => 0  | 6 => 0  | 7 => 0    -- payload size = 4
  | 8 => 1  | 9 => 2  | 10 => 3 | 11 => 4   -- 4-byte skippable payload
  | _ => 0
private noncomputable def witnessSkipFrameBuf : List Int :=
  sparseBuf 12 skipFrameByte

/-- Witness Theorem 23: valid skippable frame (`0x184D2A50`, 4-byte payload, 12 B total) is
    accepted under `flags = 0` with `rc = 12`, exact 10-slot metadata
    `[12, 0, 0, 0, 0, -1, 0, 0, 12, 0]`, and `lz4-valid? = true`, AND rejected with `rc = -9`
    under `FLAG-FORBID-SKIPPABLE` (`flags = 4`). -/
theorem witness_skippable_frame_accepted_and_forbid :
    let res := lz4_checked_lz4_validate_frame_into_typed witnessSkipFrameBuf 0 12 0 1024 16 dirtyMeta
    let res_forbid := lz4_checked_lz4_validate_frame_into_typed witnessSkipFrameBuf 0 12 4 1024 16 dirtyMeta
    lz4_checked_lz4_meta_rc_typed res = 12 /\ aI64VecRefTyped res 0 = 12 /\ aI64VecRefTyped res 1 = 0 /\
    aI64VecRefTyped res 2 = 0 /\ aI64VecRefTyped res 3 = 0 /\ aI64VecRefTyped res 4 = 0 /\ aI64VecRefTyped res 5 = -1 /\
    aI64VecRefTyped res 6 = 0 /\ aI64VecRefTyped res 7 = 0 /\ aI64VecRefTyped res 8 = 12 /\ aI64VecRefTyped res 9 = 0 /\
    lz4_checked_lz4_valid_p_typed witnessSkipFrameBuf 0 12 0 1024 16 = true /\
    lz4_checked_lz4_meta_rc_typed res_forbid = -9 := by
  rw [witnessSkipFrameBuf, sparseBuf_eq, dirtyMeta_eq]; decide +kernel

end Lz4CheckedProof

#print axioms Lz4CheckedProof.lz4_flags_and_bounds_exact_universal
#print axioms Lz4CheckedProof.lz4_meta_undersized_and_reuse_hygiene_universal
#print axioms Lz4CheckedProof.lz4_validate_bad_args_and_magic_universal
#print axioms Lz4CheckedProof.lz4_flg_bd_header_rules_universal
#print axioms Lz4CheckedProof.lz4_header_csize_dict_hc_truncation_universal
#print axioms Lz4CheckedProof.lz4_xxh32_range_bounds_universal
#print axioms Lz4CheckedProof.lz4_header_checksum_hc_mismatch_universal
#print axioms Lz4CheckedProof.lz4_block_framing_truncation_and_checksum_universal
#print axioms Lz4CheckedProof.lz4_comp_block_scan_ext_and_parse_len_universal
#print axioms Lz4CheckedProof.lz4_comp_block_parse_lit_universal
#print axioms Lz4CheckedProof.lz4_comp_block_parse_match_universal
#print axioms Lz4CheckedProof.lz4_comp_block_end_rules_and_step_universal
#print axioms Lz4CheckedProof.lz4_bomb_caps_and_csize_mismatch_universal
#print axioms Lz4CheckedProof.lz4_skippable_frame_rules_universal
#print axioms Lz4CheckedProof.lz4_content_checksum_and_trailing_universal
#print axioms Lz4CheckedProof.lz4_validate_into_error_hygiene_universal
#print axioms Lz4CheckedProof.lz4_valid_iff_rc_pos_universal
#print axioms Lz4CheckedProof.lz4_encode_uncomp_size_and_check_universal
#print axioms Lz4CheckedProof.lz4_encode_uncomp_into_error_untouched_universal
#print axioms Lz4CheckedProof.witness_xxh32_empty_vector
#print axioms Lz4CheckedProof.witness_encode_uncomp_roundtrip
#print axioms Lz4CheckedProof.witness_comp_block_literal_and_match_accepted
#print axioms Lz4CheckedProof.witness_skippable_frame_accepted_and_forbid
