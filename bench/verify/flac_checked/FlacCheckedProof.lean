-- @alien-proof: extracted
/-
  FlacCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, zero custom axioms,
  pure typed extraction) formal proofs for `lib/flac_checked.aln` (RFC 9639 FLAC
  Lossless Audio Framing, Metadata Block Chain & CRC-8 Frame-Sync Checked Codec +
  Canonical Silent Encoder), extracted mechanically into `FlacCheckedExtracted.lean`
  (52/52 typed roots).
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import AlienTypedPrelude
import FlacCheckedExtracted

namespace FlacCheckedProof
open AlienPrelude AlienTypedPrelude FlacCheckedExtracted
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
    aI64VecLenTyped (flac_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold flac_checked_put_i64_typed; split <;> simp only [alien_i64Len_set]

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 <= i) (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (flac_checked_put_i64_typed mt i v) i = v := by
  unfold flac_checked_put_i64_typed; split
  . exact alien_i64Ref_set_same mt i v h0 h1
  . simp only [lB] at *; omega

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 <= j) (hne : Ne j i) :
    aI64VecRefTyped (flac_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold flac_checked_put_i64_typed; split
  . simp only [lB] at *; exact alien_i64Ref_set_ne mt i j v (by omega) hj hne
  . rfl

private theorem clear_short_meta_len (mt : List Int) (i n rem : Int) (hrem : rem >= 0) :
    aI64VecLenTyped (flac_checked_clear_short_meta_typed mt i n rem hrem) = aI64VecLenTyped mt := by
  fun_induction flac_checked_clear_short_meta_typed mt i n rem hrem <;> simp only [put_i64_len, *]

private theorem clear_short_meta_ref_lt (mt : List Int) (i n rem : Int) (hrem : rem >= 0) (j : Int)
    (hj0 : 0 <= j) (hjlt : j < i) :
    aI64VecRefTyped (flac_checked_clear_short_meta_typed mt i n rem hrem) j = aI64VecRefTyped mt j := by
  fun_induction flac_checked_clear_short_meta_typed mt i n rem hrem <;> try rfl
  rename_i ih; rw [ih (by omega), put_i64_ref_ne _ _ _ _ hj0 (by omega)]

private theorem clear_short_meta_ref_range (mt : List Int) (i n rem : Int) (hrem : rem >= 0) (j : Int)
    (hi0 : 0 <= i) (hle : n <= aI64VecLenTyped mt) (hrem_ge : n - i <= rem) (hj0 : i <= j) (hj1 : j < n) :
    aI64VecRefTyped (flac_checked_clear_short_meta_typed mt i n rem hrem) j = -1 := by
  fun_induction flac_checked_clear_short_meta_typed mt i n rem hrem generalizing j <;> try omega
  rename_i mt1 i1 rem1 hrem1 hlt hpos ih; by_cases hjeq : j = i1
  . rw [hjeq, clear_short_meta_ref_lt _ (i1 + 1) n (rem1 - 1) (by omega) i1 (by omega) (by omega)]
    exact put_i64_ref_same mt1 i1 (-1) hi0 (by omega)
  . have := put_i64_len mt1 i1 (-1); exact ih j (by omega) (by omega) (by omega) (by omega) hj1

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (flac_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = aI64VecLenTyped mt := by
  have hnn := alien_i64Len_nonneg mt; unfold flac_checked_meta_write_typed; dsimp only; split
  . exact clear_short_meta_len mt 0 (aI64VecLenTyped mt) (aI64VecLenTyped mt) (by omega)
  . simp only [put_i64_len]

private theorem meta_write_short_ref (mt : List Int) (hlt : aI64VecLenTyped mt < 10)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 j : Int) (hj0 : 0 <= j) (hj1 : j < aI64VecLenTyped mt) :
    aI64VecRefTyped (flac_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j = -1 := by
  have hnn := alien_i64Len_nonneg mt; unfold flac_checked_meta_write_typed; dsimp only; rw [dite_eq_left hlt]
  exact clear_short_meta_ref_range mt 0 _ _ (by omega) j (by omega) (by omega) (by omega) hj0 hj1

private theorem meta_write_ref (mt : List Int) (hm : 10 <= aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 <= i) (hi1 : i < 10) :
    aI64VecRefTyped (flac_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold flac_checked_meta_write_typed; dsimp only; rw [dite_eq_right (show Not (aI64VecLenTyped mt < 10) by omega)]
  have hc : i = 9 \/ i = 8 \/ i = 7 \/ i = 6 \/ i = 5 \/ i = 4 \/ i = 3 \/ i = 2 \/ i = 1 \/ i = 0 := by omega
  rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
  (repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])) <;>
  (rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]; rfl)

private theorem meta_write_rc (mt : List Int) (hm : 10 <= aI64VecLenTyped mt) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    flac_checked_flac_meta_rc_typed (flac_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = s0 := by
  unfold flac_checked_flac_meta_rc_typed flac_checked_get_i64_typed
  simp only [meta_write_len, show Not (aI64VecLenTyped mt < 10) by omega, reduceDIte,
    show (decide ((0 : Int) >= 0) && decide ((0 : Int) < aI64VecLenTyped mt)) = true by simp only [lB]; omega]
  exact meta_write_ref mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 0 (by omega) (by omega)

private theorem put_u8_len (xs : List Int) (i v : Int) :
    aU8VecLenTyped (flac_checked_put_u8_typed xs i v) = aU8VecLenTyped xs := by
  unfold flac_checked_put_u8_typed; split <;> simp only [alien_u8Len_set]

private theorem clear_short_meta_ref_in (mt : List Int) (i n rem j : Int) (hrem : rem >= 0) (hi0 : 0 <= i)
    (hle : i <= j) (hj1 : j < n) (hn : n <= aI64VecLenTyped mt) (hrm : n - i <= rem) :
    aI64VecRefTyped (flac_checked_clear_short_meta_typed mt i n rem hrem) j = -1 := by
  exact clear_short_meta_ref_range mt i n rem hrem j hi0 hn hrm hle hj1

private theorem meta_fail_len (mt : List Int) (e : Int) :
    aI64VecLenTyped (flac_checked_meta_fail_typed mt e) = aI64VecLenTyped mt := by
  have hnn := alien_i64Len_nonneg mt; unfold flac_checked_meta_fail_typed; dsimp only; split
  . exact clear_short_meta_len mt 0 (aI64VecLenTyped mt) (aI64VecLenTyped mt) (by omega)
  . exact meta_write_len mt e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)

private theorem meta_fail_rc (mt : List Int) (e : Int) (hm : 10 <= aI64VecLenTyped mt) :
    flac_checked_flac_meta_rc_typed (flac_checked_meta_fail_typed mt e) = e := by
  unfold flac_checked_meta_fail_typed; dsimp only; rw [dite_eq_right (show Not (aI64VecLenTyped mt < 10) by omega)]
  exact meta_write_rc mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)

private theorem meta_fail_ref_hi (mt : List Int) (e j : Int) (hm : 10 <= aI64VecLenTyped mt) (hj1 : 1 <= j)
    (hj10 : j < 10) : aI64VecRefTyped (flac_checked_meta_fail_typed mt e) j = -1 := by
  unfold flac_checked_meta_fail_typed; dsimp only; rw [dite_eq_right (show Not (aI64VecLenTyped mt < 10) by omega),
    meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) j (by omega) hj10]
  simp only [show Ne j 0 by omega, reduceIte, ite_self]

private theorem u8Len_nonneg (xs : List Int) : 0 <= aU8VecLenTyped xs := alien_u8Len_nonneg xs

private theorem i64Len_nonneg (xs : List Int) : 0 <= aI64VecLenTyped xs := alien_i64Len_nonneg xs

private theorem put_be16_len (xs : List Int) (p v : Int) :
    aU8VecLenTyped (flac_checked_put_be16_typed xs p v) = aU8VecLenTyped xs := by
  unfold flac_checked_put_be16_typed; simp only [put_u8_len]

private theorem put_be24_len (xs : List Int) (p v : Int) :
    aU8VecLenTyped (flac_checked_put_be24_typed xs p v) = aU8VecLenTyped xs := by
  unfold flac_checked_put_be24_typed; simp only [put_u8_len, put_be16_len]

private theorem put_be32_len (xs : List Int) (p v : Int) :
    aU8VecLenTyped (flac_checked_put_be32_typed xs p v) = aU8VecLenTyped xs := by
  unfold flac_checked_put_be32_typed; simp only [put_be16_len]

private theorem zero_u8_loop_len (dst : List Int) (p n rem : Int) (hrem : rem >= 0) :
    aU8VecLenTyped (flac_checked_zero_u8_loop_typed dst p n rem hrem) = aU8VecLenTyped dst := by
  fun_induction flac_checked_zero_u8_loop_typed dst p n rem hrem <;> simp only [put_u8_len, *]

private theorem write_streaminfo_len (dst : List Int) (wp rate ch bps bs fs : Int) :
    aU8VecLenTyped (flac_checked_write_streaminfo_typed dst wp rate ch bps bs fs) = aU8VecLenTyped dst := by
  unfold flac_checked_write_streaminfo_typed; dsimp only; simp only [zero_u8_loop_len, put_be32_len, put_be24_len,
    put_be16_len, put_u8_len]

private theorem get_u8_bounds (buf : List Int) (i : Int) :
    0 <= flac_checked_get_u8_typed buf i /\ flac_checked_get_u8_typed buf i <= 255 := by
  unfold flac_checked_get_u8_typed; split
  . exact alien_u8Ref_bounds buf i
  . omega

private theorem get_be16_bounds (buf : List Int) (p : Int) :
    0 <= flac_checked_get_be16_typed buf p /\ flac_checked_get_be16_typed buf p <= 65535 := by
  have h0 := get_u8_bounds buf p; have h1 := get_u8_bounds buf (p + 1); unfold flac_checked_get_be16_typed; omega

private theorem get_be24_bounds (buf : List Int) (p : Int) :
    0 <= flac_checked_get_be24_typed buf p /\ flac_checked_get_be24_typed buf p <= 16777215 := by
  have h0 := get_u8_bounds buf p; have h1 := get_u8_bounds buf (p + 1); have h2 := get_u8_bounds buf (p + 2)
  unfold flac_checked_get_be24_typed; omega

private theorem get_be32_bounds (buf : List Int) (p : Int) :
    0 <= flac_checked_get_be32_typed buf p /\ flac_checked_get_be32_typed buf p <= 4294967295 := by
  have h0 := get_u8_bounds buf p; have h1 := get_u8_bounds buf (p + 1); have h2 := get_u8_bounds buf (p + 2)
  have h3 := get_u8_bounds buf (p + 3); unfold flac_checked_get_be32_typed; omega

private theorem get_le32_bounds (buf : List Int) (p : Int) :
    0 <= flac_checked_get_le32_typed buf p /\ flac_checked_get_le32_typed buf p <= 4294967295 := by
  have h0 := get_u8_bounds buf p; have h1 := get_u8_bounds buf (p + 1); have h2 := get_u8_bounds buf (p + 2)
  have h3 := get_u8_bounds buf (p + 3); unfold flac_checked_get_le32_typed; omega

/-! ## Section 2: Universal Structural & Anti-CVE Theorems (Theorems 1..19) -/

/-- Universal Theorem 1: exact specification of `flac-flags-valid?` (`0 <= flags <= 31`,
    bits 1 and 2 mutually exclusive), overflow-free `check-bounds`/`check-span`,
    and total `get-u8`/`get-be16`/`get-be24`/`get-be32`/`get-le32` range bounds. -/
theorem flac_flags_and_bounds_exact_universal (buf : List Int) (flags n pos end_ k i p : Int) :
    (flac_checked_flac_flags_valid_p_typed flags = true <-> 0 <= flags /\ flags <= 31 /\
      Not (flac_checked_flag_set_p_typed flags 1 = true /\ flac_checked_flag_set_p_typed flags 2 = true)) /\
    (flac_checked_check_bounds_typed n pos end_ = true <-> 0 <= n /\ 0 <= pos /\ pos <= end_ /\ end_ <= n) /\
    (flac_checked_check_span_typed n pos k = true <-> 0 <= n /\ 0 <= pos /\ pos <= n /\ 0 <= k /\ k <= n - pos) /\
    (0 <= flac_checked_get_u8_typed buf i /\ flac_checked_get_u8_typed buf i <= 255) /\
    (0 <= flac_checked_get_be16_typed buf p /\ flac_checked_get_be16_typed buf p <= 65535) /\
    (0 <= flac_checked_get_be24_typed buf p /\ flac_checked_get_be24_typed buf p <= 16777215) /\
    (0 <= flac_checked_get_be32_typed buf p /\ flac_checked_get_be32_typed buf p <= 4294967295) /\
    (0 <= flac_checked_get_le32_typed buf p /\ flac_checked_get_le32_typed buf p <= 4294967295) := by
  refine (.intro ?_ (.intro ?_ (.intro ?_ (.intro (get_u8_bounds buf i) (.intro (get_be16_bounds buf p) (.intro
      (get_be24_bounds buf p) (.intro (get_be32_bounds buf p) (get_le32_bounds buf p))))))))
  . unfold flac_checked_flac_flags_valid_p_typed; by_cases h0 : flags >= 0
    . by_cases h1 : flags <= 31
      . simp only [h0, h1, reduceDIte]; cases hf1 : flac_checked_flag_set_p_typed flags 1 <;>
        cases hf2 : flac_checked_flag_set_p_typed flags 2 <;> simp [h0, h1]
      . simp only [h0, h1, reduceDIte, Bool.false_eq_true, false_iff]; intro h; have := h.1; have := h.2.1; omega
    . simp only [h0, reduceDIte, Bool.false_eq_true, false_iff]; intro h; have := h.1; have := h.2.1; omega
  . unfold flac_checked_check_bounds_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega
  . unfold flac_checked_check_span_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega

/-- Universal Theorem 2: `flac-meta-new` length 10, `flac-meta-rc` threshold 10 (`< 10 -> -1`),
    undersized `0..9`-slot `clear-short-meta` clearing every available slot to `-1`, and
    10-slot stale-reuse clearing on error (`meta-fail` clears slots `1..9` to `-1` and
    `meta-write` overwrites all 10 slots independently of stale contents). -/
theorem flac_meta_undersized_and_reuse_hygiene_universal (mt : List Int) (err s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped flac_checked_flac_meta_new_typed = 10 /\
    flac_checked_flac_meta_rc_typed flac_checked_flac_meta_new_typed = -1 /\ (aI64VecLenTyped mt < 10 ->
      flac_checked_flac_meta_rc_typed mt = -1 /\
      aI64VecLenTyped (flac_checked_meta_fail_typed mt err) = aI64VecLenTyped mt /\
      flac_checked_flac_meta_rc_typed (flac_checked_meta_fail_typed mt err) = -1 /\
      (forall j : Int, 0 <= j -> j < aI64VecLenTyped mt ->
        aI64VecRefTyped (flac_checked_meta_fail_typed mt err) j = -1) /\
      (forall j : Int, 0 <= j -> j < aI64VecLenTyped mt ->
        aI64VecRefTyped (flac_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j = -1)) /\
    aI64VecLenTyped (flac_checked_meta_fail_typed mt err) = aI64VecLenTyped mt /\ (10 <= aI64VecLenTyped mt ->
      flac_checked_flac_meta_rc_typed (flac_checked_meta_fail_typed mt err) = err /\
      aI64VecRefTyped (flac_checked_meta_fail_typed mt err) 0 = err /\
      (forall j : Int, 1 <= j -> j < 10 -> aI64VecRefTyped (flac_checked_meta_fail_typed mt err) j = -1) /\
      (forall mt2 : List Int, 10 <= aI64VecLenTyped mt2 -> forall j : Int, 0 <= j -> j < 10 ->
        aI64VecRefTyped (flac_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j =
        aI64VecRefTyped (flac_checked_meta_write_typed mt2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j)) := by
  have hnn := i64Len_nonneg mt
  refine (.intro (by decide) (.intro (by decide) (.intro ?_ (.intro (meta_fail_len mt err) ?_))))
  . intro hlt
    refine (.intro ?_ (.intro (meta_fail_len mt err) (.intro ?_ (.intro ?_ ?_))))
    . unfold flac_checked_flac_meta_rc_typed; simp only [hlt, reduceDIte]
    . unfold flac_checked_flac_meta_rc_typed; rw [meta_fail_len]; simp only [hlt, reduceDIte]
    . intro j hj0 hj1
      unfold flac_checked_meta_fail_typed; dsimp only; simp only [hlt, reduceDIte]
      exact clear_short_meta_ref_in mt 0 (aI64VecLenTyped mt) (aI64VecLenTyped mt) j hnn
        (by omega) hj0 hj1 (by omega) (by omega)
    . intro j hj0 hj1
      unfold flac_checked_meta_write_typed; dsimp only; simp only [hlt, reduceDIte]
      exact clear_short_meta_ref_in mt 0 (aI64VecLenTyped mt) (aI64VecLenTyped mt) j hnn
        (by omega) hj0 hj1 (by omega) (by omega)
  . intro hge
    have h0 : aI64VecRefTyped (flac_checked_meta_fail_typed mt err) 0 = err := by
      unfold flac_checked_meta_fail_typed; dsimp only
      simp only [show Not (aI64VecLenTyped mt < 10) by omega, reduceDIte]
      rw [meta_write_ref mt hge _ _ _ _ _ _ _ _ _ _ 0 (by omega) (by omega)]; rfl
    refine (.intro (meta_fail_rc mt err hge) (.intro h0 (.intro (fun j hj1 hj10
        => meta_fail_ref_hi mt err j hge hj1 hj10) (fun mt2 hge2 j hj0 hj10 => by
        rw [meta_write_ref mt hge s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 j hj0 hj10,
            meta_write_ref mt2 hge2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 j hj0 hj10]))))

/-- Universal Theorem 3: exact `"fLaC"` magic check (`66 4C 61 43` = `102, 76, 97, 67`) and
    `< 42 B` truncation or bad magic failing closed with `-2` in `flac-parse-streaminfo-into`. -/
theorem flac_magic_and_truncation_universal (buf mt : List Int) (pos end_ max_rate max_ch max_bs max_samples : Int)
    (hmt : 10 <= aI64VecLenTyped mt) : (flac_checked_flac_has_magic_p_typed buf pos end_ = true <->
      flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true /\ end_ - pos >= 4 /\
      flac_checked_get_u8_typed buf pos = 102 /\ flac_checked_get_u8_typed buf (pos + 1) = 76 /\
      flac_checked_get_u8_typed buf (pos + 2) = 97 /\ flac_checked_get_u8_typed buf (pos + 3) = 67) /\
    (flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true ->
     flac_checked_streaminfo_caps_ok_p_typed max_rate max_ch max_bs max_samples = true ->
     (end_ - pos < 42 \/ flac_checked_flac_has_magic_p_typed buf pos end_ = false) ->
      flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rate max_ch max_bs max_samples mt =
        flac_checked_meta_fail_typed mt (-2)) := by
  constructor
  . unfold flac_checked_flac_has_magic_p_typed
    constructor
    . intro h
      split at h
      . split at h
        . split at h
          . split at h
            . split at h
              . simp only [decide_eq_true_eq] at h; exact (.intro (by assumption) (.intro (by assumption) (.intro
                    (by assumption) (.intro (by assumption) (.intro (by assumption) h)))))
              . cases h
            . cases h
          . cases h
        . cases h
      . cases h
    . intro h; simp only [h.1, h.2.1, h.2.2.1, h.2.2.2.1, h.2.2.2.2.1, h.2.2.2.2.2, decide_true, reduceDIte]
  . intro hcb hcaps hbad
    unfold flac_checked_flac_parse_streaminfo_into_typed
    simp only [show Not (aI64VecLenTyped mt < 10) by omega, hcb, hcaps,
               Bool.not_true, Bool.false_eq_true, reduceDIte]
    rcases hbad with hlt | hnomagic
    . simp only [hlt, reduceDIte]
    . by_cases hlt : end_ - pos < 42
      . simp only [hlt, reduceDIte]
      . simp only [hlt, hnomagic, Bool.not_false, reduceDIte]

/-- Universal Theorem 4: mandatory first `STREAMINFO` (type `0`, length `== 34`) in
    `flac-parse-streaminfo-into` and duplicate `STREAMINFO` (`ty = 0`) rejection in
    `check-meta-block` / `walk-meta-blocks` all fail closed with `-3`. -/
theorem flac_streaminfo_mandatory_and_duplicate_universal
    (buf mt : List Int) (pos end_ max_rate max_ch max_bs max_samples : Int) (hmt : 10 <= aI64VecLenTyped mt) :
    (flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true ->
     flac_checked_streaminfo_caps_ok_p_typed max_rate max_ch max_bs max_samples = true -> end_ - pos >= 42 ->
     flac_checked_flac_has_magic_p_typed buf pos end_ = true ->
     (Ne (aFxAndInt (flac_checked_get_u8_typed buf (pos + 4)) 127) 0 \/
      Ne (flac_checked_get_be24_typed buf (pos + 5)) 34) ->
      flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rate max_ch max_bs max_samples mt =
        flac_checked_meta_fail_typed mt (-3)) /\ (forall (body blen seen flags max_c max_p : Int),
      flac_checked_check_meta_block_typed buf 0 body blen seen flags max_c max_p = -3) := by
  constructor
  . intro hcb hcaps hlen hmag hbad
    unfold flac_checked_flac_parse_streaminfo_into_typed
    have hcond : ((!(decide (aFxAndInt (flac_checked_get_u8_typed buf (pos + 4)) 127 = 0))) ||
                  (!(decide (flac_checked_get_be24_typed buf (pos + 5) = 34)))) = true := by
      simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; exact hbad
    simp only [show Not (aI64VecLenTyped mt < 10) by omega, hcb, hcaps,
               show Not (end_ - pos < 42) by omega, hmag,
               Bool.not_true, Bool.false_eq_true, hcond, reduceDIte]
  . intro body blen seen flags max_c max_p
    unfold flac_checked_check_meta_block_typed; simp

/-- Universal Theorem 5: exact `STREAMINFO` field bounds (`-4` on any out-of-range block size,
    frame size ordering, sample rate, channel count, bits per sample, or total samples;
    else exact 10-slot `meta-write` with `rc = pos + 42`). -/
theorem flac_streaminfo_bounds_universal (buf mt : List Int) (pos end_ max_rate max_ch max_bs max_samples : Int)
    (hmt : 10 <= aI64VecLenTyped mt) (hcb : flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true)
    (hcaps : flac_checked_streaminfo_caps_ok_p_typed max_rate max_ch max_bs max_samples = true)
    (hlen : end_ - pos >= 42) (hmag : flac_checked_flac_has_magic_p_typed buf pos end_ = true)
    (hty : aFxAndInt (flac_checked_get_u8_typed buf (pos + 4)) 127 = 0)
    (hblen : flac_checked_get_be24_typed buf (pos + 5) = 34) :
    let si := pos + 8
    let minb := flac_checked_get_be16_typed buf si
    let maxb := flac_checked_get_be16_typed buf (si + 2)
    let minf := flac_checked_get_be24_typed buf (si + 4)
    let maxf := flac_checked_get_be24_typed buf (si + 7)
    let w := flac_checked_get_be32_typed buf (si + 10)
    let rate := aFxShrInt w 12
    let ch := aFxAndInt (aFxShrInt w 9) 7 + 1
    let bps := aFxAndInt (aFxShrInt w 4) 31 + 1
    let total := aFxAndInt w 15 * 4294967296 + flac_checked_get_be32_typed buf (si + 14)
    flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rate max_ch max_bs max_samples mt =
      if (minb < 16 \/ maxb < minb \/ maxb > max_bs \/ (maxf > 0 /\ minf > maxf) \/
          rate = 0 \/ rate > max_rate \/ ch < 1 \/ ch > max_ch \/ bps < 4 \/ bps > 32 \/ total > max_samples)
      then flac_checked_meta_fail_typed mt (-4)
      else flac_checked_meta_write_typed mt (pos + 42) rate ch bps total minb maxb 1 (pos + 42) 1 := by
  dsimp only
  unfold flac_checked_flac_parse_streaminfo_into_typed
  simp only [show Not (aI64VecLenTyped mt < 10) by omega, hcb, hcaps,
             show Not (end_ - pos < 42) by omega, hmag, hty, hblen,
             decide_true, Bool.not_true, Bool.or_self, Bool.false_eq_true, reduceDIte]
  repeat' split
  all_goals first | with_reducible rfl | ((try simp only [lB] at *) <;> omega)

/-- Universal Theorem 6: metadata block framing & DoS protection: forbidden type `127` (`-5`),
    non-zero `PADDING` byte (`-5`), reserved types `> 6` without `FLAG-ALLOW-RESERVED-BLOCKS`
    (`bit 16`) (`-5`, or `0` with `bit 16`), truncated block header/payload or missing
    `LAST_METADATA_BLOCK` (`-5`), `max-meta-blocks` DoS cap (`-6`), and bitwise-OR (`fxor`)
    `flags_seen` preservation across repeated `PADDING` blocks (`seen = 3`, NOT XOR `1`). -/
theorem flac_meta_block_framing_and_dos_universal
    (buf mt : List Int) (ty body blen cur end_ flags max_blocks max_c max_p count seen rem : Int) (hrem : rem >= 0) :
    flac_checked_check_meta_block_typed buf 127 body blen seen flags max_c max_p = -5 /\
    (blen > 0 -> Ne (flac_checked_get_u8_typed buf body) 0 ->
      flac_checked_check_meta_block_typed buf 1 body blen seen flags max_c max_p = -5) /\ (ty > 6 -> Ne ty 127 ->
      flac_checked_check_meta_block_typed buf ty body blen seen flags max_c max_p =
        if flac_checked_flag_set_p_typed flags 16 = true then 0 else -5) /\ ((rem <= 0 \/ end_ - cur < 4) ->
      flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blocks max_c max_p count seen mt rem hrem =
        flac_checked_meta_fail_typed mt (-5)) /\ (rem > 0 -> end_ - cur >= 4 -> count >= max_blocks ->
      flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blocks max_c max_p count seen mt rem hrem =
        flac_checked_meta_fail_typed mt (-6)) /\ (rem > 0 -> end_ - cur >= 4 -> count < max_blocks ->
     flac_checked_get_be24_typed buf (cur + 1) > end_ - (cur + 4) ->
      flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blocks max_c max_p count seen mt rem hrem =
        flac_checked_meta_fail_typed mt (-5)) /\ (rem > 0 -> end_ - cur >= 4 -> count < max_blocks ->
     flac_checked_get_u8_typed buf cur = 129 -> flac_checked_get_be24_typed buf (cur + 1) = 0 ->
      flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blocks max_c max_p count 3 mt rem hrem =
        flac_checked_put_i64_typed (flac_checked_put_i64_typed (flac_checked_put_i64_typed
          (flac_checked_put_i64_typed mt 0 (cur + 4)) 7 (count + 1)) 8 (cur + 4)) 9 3) := by
  refine (.intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ ?_))))))
  . unfold flac_checked_check_meta_block_typed; simp
  . intro hbp hnz
    unfold flac_checked_check_meta_block_typed
    simp only [show Not ((1 : Int) = 0) by omega, show Not (blen < 0) by omega, reduceDIte]
    rw [flac_checked_all_zero_loop_typed.eq_def]
    simp only [show Not (blen <= 0) by omega, hnz, decide_false, Bool.not_false, Bool.false_eq_true, reduceDIte]
  . intro hgt hne127; unfold flac_checked_check_meta_block_typed; (try dsimp only); repeat' split
    all_goals first | with_reducible rfl | ((try simp only [lB] at *) <;> omega)
  . intro hbad; unfold flac_checked_walk_meta_blocks_typed; (try dsimp only); repeat' split
    all_goals first | with_reducible rfl | ((try simp only [lB] at *) <;> omega)
  . intro hremp h4 hcap; unfold flac_checked_walk_meta_blocks_typed; (try dsimp only); repeat' split
    all_goals first | with_reducible rfl | ((try simp only [lB] at *) <;> omega)
  . intro hremp h4 hcap htrunc; unfold flac_checked_walk_meta_blocks_typed; (try dsimp only); repeat' split
    all_goals first | with_reducible rfl | ((try simp only [lB] at *) <;> omega)
  . intro hremp h4 hcap hh hblen
    rw [flac_checked_walk_meta_blocks_typed.eq_def]
    have hpad0 : flac_checked_check_meta_block_typed buf 1 (cur + 4) 0 3 flags max_c max_p = 0 := by
      unfold flac_checked_check_meta_block_typed
      simp only [show Not ((1 : Int) = 0) by omega, show Not ((0 : Int) < 0) by omega, reduceDIte]
      rw [flac_checked_all_zero_loop_typed.eq_def]; simp
    simp only [show Not (rem <= 0) by omega, show Not (end_ - cur < 4) by omega,
               show Not (count >= max_blocks) by omega, hh, hblen, show aFxAndInt 129 127 = 1 by decide,
               show Not ((0 : Int) > end_ - (cur + 4)) by omega, hpad0, show Not ((0 : Int) < 0) by omega,
               show cur + 4 + 0 = cur + 4 by omega, show aFxOrInt 3 (flac_checked_block_seen_bit_typed 1) = 3 by decide,
               show decide ((129 : Int) >= 128) = true by decide, reduceDIte]

/-- Universal Theorem 7: `SEEKTABLE` validation (`-7`): duplicate `SEEKTABLE` (bit 8 in `seen`),
    negative or non-mod-18 length, zero `frame_samples`, non-placeholder after placeholder, or
    non-strictly-monotonic 64-bit sample numbers all fail closed with `-7`. -/
theorem flac_seektable_validation_universal
    (buf : List Int) (body blen cur blk_end prev_cur seen_ph rem : Int) (hrem : rem >= 0) :
    (forall (seen flags max_c max_p : Int), flac_checked_flag_set_p_typed seen 8 = true ->
      flac_checked_check_meta_block_typed buf 3 body blen seen flags max_c max_p = -7) /\
    ((blen < 0 \/ Ne (Int.fmod blen 18) 0) -> flac_checked_check_seektable_typed buf body blen = -7) /\
    (Ne cur blk_end -> (rem <= 0 \/ blk_end - cur < 18) ->
      flac_checked_check_seektable_loop_typed buf cur blk_end prev_cur seen_ph rem hrem = -7) /\
    (Ne cur blk_end -> rem > 0 -> blk_end - cur >= 18 -> flac_checked_all_ff_loop_typed buf cur 8 = false ->
     (flac_checked_get_be16_typed buf (cur + 16) = 0 \/ Ne seen_ph 0 \/
      (prev_cur >= 0 /\ flac_checked_be_gt_loop_typed buf cur prev_cur 8 = false)) ->
      flac_checked_check_seektable_loop_typed buf cur blk_end prev_cur seen_ph rem hrem = -7) := by
  refine (.intro ?_ (.intro ?_ (.intro ?_ ?_)))
  . intro seen flags max_c max_p hdup; unfold flac_checked_check_meta_block_typed; (try dsimp only); repeat' split
    all_goals first | with_reducible rfl | ((try simp only [lB] at *) <;> omega)
  . intro hbad; unfold flac_checked_check_seektable_typed; (try dsimp only); repeat' split
    all_goals first | with_reducible rfl | ((try simp only [lB] at *) <;> omega)
  . intro hne hbad; unfold flac_checked_check_seektable_loop_typed; (try dsimp only); repeat' split
    all_goals first | with_reducible rfl | ((try simp only [lB] at *) <;> omega)
  . intro hne hremp h18 hnotph hbad
    unfold flac_checked_check_seektable_loop_typed
    simp only [hne, show Not (rem <= 0) by omega, show Not (blk_end - cur < 18) by omega,
               hnotph, Bool.not_false, reduceDIte]
    rcases hbad with hz | hph | hpn
    . simp only [hz, reduceDIte]
    . by_cases hz : flac_checked_get_be16_typed buf (cur + 16) = 0
      . simp only [hz, reduceDIte]
      . simp only [hz, hph, decide_false, Bool.not_false, reduceDIte]
    . by_cases hz : flac_checked_get_be16_typed buf (cur + 16) = 0
      . simp only [hz, reduceDIte]
      . by_cases hph : seen_ph = 0
        . simp only [hz, hph, decide_true, Bool.not_true, Bool.false_eq_true,
                     hpn.1, hpn.2, Bool.not_false, reduceDIte]
        . simp only [hz, hph, decide_false, Bool.not_false, reduceDIte]

/-- Universal Theorem 8: `VORBIS_COMMENT` validation (`-8`): duplicate `VORBIS_COMMENT` (bit 16
    in `seen`), `FLAG-FORBID-VORBIS` (`bit 4`), `< 8 B`, truncated vendor string, `< 4 B` before
    comment count, `count > max-comments`, `count > (blk_end - p2) / 4`, truncated comment entries,
    or trailing garbage bytes (`count = 0 /\ cur != blk_end`) all fail closed with `-8`. -/
theorem flac_vorbis_comment_validation_universal
    (buf : List Int) (body blen flags max_comments cur blk_end count rem : Int) (hrem : rem >= 0) :
    let blk_end0 := body + blen
    let vlen := flac_checked_get_le32_typed buf body
    let p1 := body + 4
    let q := p1 + vlen
    let p2 := q + 4
    (forall (seen max_p : Int), flac_checked_flag_set_p_typed seen 16 = true ->
      flac_checked_check_meta_block_typed buf 4 body blen seen flags max_comments max_p = -8) /\
    ((flac_checked_flag_set_p_typed flags 4 = true \/ blen < 8 \/ vlen > blk_end0 - p1 \/ blk_end0 - q < 4) ->
      flac_checked_check_vorbis_typed buf body blen flags max_comments = -8) /\
    (flac_checked_flag_set_p_typed flags 4 = false -> blen >= 8 -> vlen <= blk_end0 - p1 -> blk_end0 - q >= 4 ->
     let cnt := flac_checked_get_le32_typed buf q
     (cnt > max_comments \/ cnt > Int.fdiv (blk_end0 - p2) 4) ->
      flac_checked_check_vorbis_typed buf body blen flags max_comments = -8) /\ (Ne cur blk_end ->
      flac_checked_check_vorbis_entries_typed buf cur blk_end 0 rem hrem = -8) /\ (Ne count 0 ->
     (rem <= 0 \/ blk_end - cur < 4 \/ flac_checked_get_le32_typed buf cur > blk_end - (cur + 4)) ->
      flac_checked_check_vorbis_entries_typed buf cur blk_end count rem hrem = -8) := by
  dsimp only
  refine (.intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ ?_))))
  . intro seen max_p hdup; unfold flac_checked_check_meta_block_typed; (try dsimp only); repeat' split
    all_goals first | with_reducible rfl | ((try simp only [lB] at *) <;> omega)
  . intro hbad
    unfold flac_checked_check_vorbis_typed
    have hc : ((((flac_checked_flag_set_p_typed flags 4 || decide (blen < 8)) ||
                 decide (flac_checked_get_le32_typed buf body > body + blen - (body + 4))) ||
                decide (body + blen - (body + 4 + flac_checked_get_le32_typed buf body) < 4))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases hbad with h | h | h | h <;> simp only [h, true_or, or_true]
    simp only [hc, reduceDIte]
  . intro hnf h8 hv hq hbad; unfold flac_checked_check_vorbis_typed; (try dsimp only); repeat' split
    all_goals first | with_reducible rfl | ((try simp only [lB] at *) <;> omega)
  . intro hne; unfold flac_checked_check_vorbis_entries_typed; (try dsimp only); repeat' split
    all_goals first | with_reducible rfl | ((try simp only [lB] at *) <;> omega)
  . intro hne hbad; unfold flac_checked_check_vorbis_entries_typed; (try dsimp only); repeat' split
    all_goals first | with_reducible rfl | ((try simp only [lB] at *) <;> omega)

/-- Universal Theorem 9: `PICTURE` TLV validation (`-9`): `FLAG-FORBID-PICTURE` (`bit 8`),
    `< 32 B`, `picture_type > 20`, truncated or trailing-byte MIME/description/dimension/data TLV,
    or `data_len > max-picture-bytes` all fail closed with `-9`; otherwise returns `0`. -/
theorem flac_picture_validation_universal (buf : List Int) (body blen flags max_pic : Int) :
    let blk_end := body + blen
    let ptype := flac_checked_get_be32_typed buf body
    let mlen := flac_checked_get_be32_typed buf (body + 4)
    let p1 := body + 8
    let p2 := p1 + mlen
    let dlen := flac_checked_get_be32_typed buf p2
    let p3 := p2 + 4
    let p4 := p3 + dlen
    let datalen := flac_checked_get_be32_typed buf (p4 + 16)
    flac_checked_check_picture_typed buf body blen flags max_pic =
      if (flac_checked_flag_set_p_typed flags 8 = true \/ blen < 32 \/ ptype > 20 \/
          mlen > blk_end - p1 \/ blk_end - p2 < 4 \/ dlen > blk_end - p3 \/ blk_end - p4 < 20 \/
          datalen > max_pic \/ Ne datalen (blk_end - (p4 + 20))) then -9 else 0 := by
  dsimp only; unfold flac_checked_check_picture_typed; dsimp only
  cases flac_checked_flag_set_p_typed flags 8 <;> simp only [Bool.true_or, Bool.false_or, true_or,
      reduceIte, reduceDIte]
  repeat' split
  all_goals first | with_reducible rfl | ((try simp only [lB, false_or] at *) <;> omega)

/-- Universal Theorem 10: `APPLICATION` (`< 4 B`), `CUESHEET` (`< 396 B`, `num_tracks < 1`, or
    truncated tracks/index points), and `FLAG-METADATA-ONLY` (`bit 2`) with unexpected audio
    bytes (`audio_off < end`) all fail closed with `-11`. -/
theorem flac_cuesheet_application_and_metadata_only_universal
    (buf : List Int) (body blen seen flags max_c max_p cur blk_end tracks rem : Int) (hrem : rem >= 0) :
    (flac_checked_check_meta_block_typed buf 2 body blen seen flags max_c max_p = if blen < 4 then -11 else 0) /\
    ((blen < 396 \/ flac_checked_get_u8_typed buf (body + 395) < 1) ->
      flac_checked_check_cuesheet_typed buf body blen = -11) /\ (Ne tracks 0 -> (rem <= 0 \/ blk_end - cur < 36 \/
      flac_checked_get_u8_typed buf (cur + 35) * 12 > blk_end - (cur + 36)) ->
      flac_checked_check_cuesheet_tracks_typed buf cur blk_end tracks rem hrem = -11) := by
  refine (.intro ?_ (.intro ?_ ?_))
  . unfold flac_checked_check_meta_block_typed
    simp only [show Not ((2 : Int) = 0) by omega, show Not ((2 : Int) = 1) by omega, reduceDIte]
    by_cases h : blen < 4 <;> simp [h]
  . intro hbad; unfold flac_checked_check_cuesheet_typed; (try dsimp only); repeat' split
    all_goals first | with_reducible rfl | ((try simp only [lB] at *) <;> omega)
  . intro hne hbad; unfold flac_checked_check_cuesheet_tracks_typed; (try dsimp only); repeat' split
    all_goals first | with_reducible rfl | ((try simp only [lB] at *) <;> omega)

/-- Universal Theorem 11: first audio frame structural guards: non-zero first frame/sample number
    (`b4 != 0`, rejecting non-zero 1-byte, continuation, overlong, and multi-byte coded numbers),
    and explicit zero extended sample rates (`rt_code = 12` with `u8 = 0`, `rt_code = 13/14` with
    `be16 = 0`) all fail closed with `-10`. -/
theorem flac_utf8_coded_num_validation_universal (buf : List Int) (p end_ si_ch si_max_bs : Int) :
    let b2 := flac_checked_get_u8_typed buf (p + 2)
    let b4 := flac_checked_get_u8_typed buf (p + 4)
    let bs_code := aFxShrInt b2 4
    let rt_code := aFxAndInt b2 15
    let nb := if bs_code = 6 then 1 else if bs_code = 7 then 2 else 0
    (Ne b4 0 -> flac_checked_check_first_frame_hdr_typed buf p end_ si_ch si_max_bs = -10) /\
    (rt_code = 12 -> flac_checked_get_u8_typed buf (p + 5 + nb) = 0 ->
      flac_checked_check_first_frame_hdr_typed buf p end_ si_ch si_max_bs = -10) /\
    ((rt_code = 13 \/ rt_code = 14) -> flac_checked_get_be16_typed buf (p + 5 + nb) = 0 ->
      flac_checked_check_first_frame_hdr_typed buf p end_ si_ch si_max_bs = -10) := by
  dsimp only
  refine (.intro ?_ (.intro ?_ ?_))
  . intro hnz
    unfold flac_checked_check_first_frame_hdr_typed
    by_cases h6 : end_ - p < 6
    . simp only [h6, reduceDIte]
    . have hc : (((((((((!(decide (flac_checked_get_u8_typed buf p = 255)) ||
                       !(decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 1)) 254 = 248))) ||
                      decide (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 0)) ||
                     decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 15)) ||
                    decide (aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 >= 11)) ||
                   decide (aFxAndInt (aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 1) 7 = 3)) ||
                 !(decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 3)) 1 = 0))) ||
                !(decide ((if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 >= 8 then 2
                           else aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 + 1) = si_ch))) ||
               !(decide (flac_checked_get_u8_typed buf (p + 4) = 0)))) = true := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; right; exact hnz
      simp only [h6, hc, reduceDIte]
  . intro hrt hz
    unfold flac_checked_check_first_frame_hdr_typed
    by_cases h6 : end_ - p < 6; . simp only [h6, reduceDIte]
    simp only [h6, reduceDIte]
    by_cases hc : (((((((((!(decide (flac_checked_get_u8_typed buf p = 255)) ||
                       !(decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 1)) 254 = 248))) ||
                      decide (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 0)) ||
                     decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 15)) ||
                    decide (aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 >= 11)) ||
                   decide (aFxAndInt (aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 1) 7 = 3)) ||
                 !(decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 3)) 1 = 0))) ||
                !(decide ((if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 >= 8 then 2
                           else aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 + 1) = si_ch))) ||
               !(decide (flac_checked_get_u8_typed buf (p + 4) = 0)))) = true
    . simp only [hc, reduceDIte]
    . simp only [hc, Bool.false_eq_true, reduceDIte]
      have hnb_eq : (if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then (1 : Int)
                     else if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) =
                    (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                     else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) := by
        simp only [dite_eq_ite]
      simp only [hnb_eq, hrt, hz, decide_true, reduceDIte]
      by_cases he : p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                              else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) + 1 >= end_
      . simp only [he, reduceDIte]
      . simp only [he, reduceDIte]
        by_cases hlt : p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                                else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) + 1 < p
        . simp only [hlt, reduceDIte]
        . simp only [hlt, reduceDIte]
          by_cases hbs : flac_checked_frame_block_size_typed buf (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4)
              (p + 5) > si_max_bs
          . simp only [hbs, reduceDIte]
          . simp only [hbs, reduceDIte]
  . intro hrt hz
    unfold flac_checked_check_first_frame_hdr_typed
    by_cases h6 : end_ - p < 6; . simp only [h6, reduceDIte]
    simp only [h6, reduceDIte]
    by_cases hc : (((((((((!(decide (flac_checked_get_u8_typed buf p = 255)) ||
                       !(decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 1)) 254 = 248))) ||
                      decide (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 0)) ||
                     decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 15)) ||
                    decide (aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 >= 11)) ||
                   decide (aFxAndInt (aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 1) 7 = 3)) ||
                 !(decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 3)) 1 = 0))) ||
                !(decide ((if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 >= 8 then 2
                           else aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 + 1) = si_ch))) ||
               !(decide (flac_checked_get_u8_typed buf (p + 4) = 0)))) = true
    . simp only [hc, reduceDIte]
    . simp only [hc, Bool.false_eq_true, reduceDIte]
      have hnb_eq : (if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then (1 : Int)
                     else if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) =
                    (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                     else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) := by
        simp only [dite_eq_ite]
      have hrt_ne12 : Ne (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15) 12 := by rcases hrt with h | h <;> omega
      have hrt_b : (decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13) ||
                    decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14)) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hrt
      simp only [hnb_eq, hrt_ne12, hrt_b, hz, decide_true, Bool.false_eq_true, reduceDIte]
      by_cases he : p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                              else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) + 2 >= end_
      . simp only [he, reduceDIte]
      . simp only [he, reduceDIte]
        by_cases hlt : p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                                else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) + 2 < p
        . simp only [hlt, reduceDIte]
        . simp only [hlt, reduceDIte]
          by_cases hbs : flac_checked_frame_block_size_typed buf (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4)
              (p + 5) > si_max_bs
          . simp only [hbs, reduceDIte]
          . simp only [hbs, reduceDIte]

private theorem frame_crcp_ge (p bs_code rt_code : Int) :
    (p + 5 + (if bs_code = 6 then (1 : Int) else if bs_code = 7 then 2 else 0) +
      (if rt_code = 12 then (1 : Int) else if rt_code = 13 \/ rt_code = 14 then 2 else 0)) - p >= 0 := by
  have hnb0 : 0 <= (if bs_code = 6 then (1 : Int) else if bs_code = 7 then 2 else 0) := by
    by_cases h6 : bs_code = 6
    . simp [h6]
    . by_cases h7 : bs_code = 7 <;> simp [h6, h7]
  have hnr0 : 0 <= (if rt_code = 12 then (1 : Int) else if rt_code = 13 \/ rt_code = 14 then 2 else 0) := by
    by_cases h12 : rt_code = 12
    . simp [h12]
    . by_cases h134 : rt_code = 13 \/ rt_code = 14 <;> simp [h12, h134]
  omega

/-- Universal Theorem 12: first audio frame header sync, 32-bit PCM (`bp_code = 7` accepted per
    RFC 9639 Table 17, only `bp_code = 3` rejected), `frame_bs <= si_max_bs`, and exact CRC-8
    validation (`-10`): when valid and CRC-8 matches, returns exact `crcp + 1`. -/
theorem flac_first_frame_hdr_sync_and_crc8_universal (buf : List Int) (p end_ si_ch si_max_bs : Int) :
    let b0 := flac_checked_get_u8_typed buf p
    let b1 := flac_checked_get_u8_typed buf (p + 1)
    let b2 := flac_checked_get_u8_typed buf (p + 2)
    let b3 := flac_checked_get_u8_typed buf (p + 3)
    let b4 := flac_checked_get_u8_typed buf (p + 4)
    let bs_code := aFxShrInt b2 4
    let rt_code := aFxAndInt b2 15
    let ch_code := aFxShrInt b3 4
    let bp_code := aFxAndInt (aFxShrInt b3 1) 7
    let res_bit := aFxAndInt b3 1
    let nch := if ch_code >= 8 then 2 else ch_code + 1
    (end_ - p < 6 -> flac_checked_check_first_frame_hdr_typed buf p end_ si_ch si_max_bs = -10) /\ (end_ - p >= 6 ->
     (Ne b0 255 \/ Ne (aFxAndInt b1 254) 248 \/ bs_code = 0 \/ rt_code = 15 \/
      ch_code >= 11 \/ bp_code = 3 \/ Ne res_bit 0 \/ Ne nch si_ch \/ Ne b4 0) ->
      flac_checked_check_first_frame_hdr_typed buf p end_ si_ch si_max_bs = -10) /\ (end_ - p >= 6 ->
     b0 = 255 -> aFxAndInt b1 254 = 248 -> Ne bs_code 0 -> Ne rt_code 15 ->
     ch_code < 11 -> Ne bp_code 3 -> res_bit = 0 -> nch = si_ch -> b4 = 0 ->
     let q0 : Int := p + 5
     let nb : Int := if bs_code = 6 then 1 else if bs_code = 7 then 2 else 0
     let nr : Int := if rt_code = 12 then 1 else if rt_code = 13 \/ rt_code = 14 then 2 else 0
     let crcp : Int := q0 + nb + nr
     flac_checked_check_first_frame_hdr_typed buf p end_ si_ch si_max_bs = if crcp >= end_ \/
           flac_checked_frame_block_size_typed buf bs_code q0 > si_max_bs \/
           (rt_code = 12 /\ flac_checked_get_u8_typed buf (q0 + nb) = 0) \/
           ((rt_code = 13 \/ rt_code = 14) /\ flac_checked_get_be16_typed buf (q0 + nb) = 0) \/
           Ne (flac_checked_crc8_loop_typed buf p crcp 0 (crcp - p) (frame_crcp_ge p bs_code rt_code))
               (flac_checked_get_u8_typed buf crcp)
        then -10 else crcp + 1) := by
  dsimp only
  refine (.intro ?_ (.intro ?_ ?_))
  . intro hlt
    unfold flac_checked_check_first_frame_hdr_typed; simp only [hlt, reduceDIte]
  . intro h6 hbad
    unfold flac_checked_check_first_frame_hdr_typed
    have hc : (((((((((!(decide (flac_checked_get_u8_typed buf p = 255)) ||
                       !(decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 1)) 254 = 248))) ||
                      decide (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 0)) ||
                     decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 15)) ||
                    decide (aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 >= 11)) ||
                   decide (aFxAndInt (aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 1) 7 = 3)) ||
                 !(decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 3)) 1 = 0))) ||
                !(decide ((if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 >= 8 then 2
                           else aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 + 1) = si_ch))) ||
               !(decide (flac_checked_get_u8_typed buf (p + 4) = 0)))) = true := by
      simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not, dite_eq_ite]
      rcases hbad with h | h | h | h | h | h | h | h | h <;> simp only [h, not_false_eq_true, true_or, or_true]
    simp only [show Not (end_ - p < 6) by omega, hc, reduceDIte]
  . intro h6 hb0 hb1 hbs hrt hch hbp3 hres hnch hb4
    unfold flac_checked_check_first_frame_hdr_typed
    have hc : (((((((((!(decide (flac_checked_get_u8_typed buf p = 255)) ||
                       !(decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 1)) 254 = 248))) ||
                      decide (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 0)) ||
                     decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 15)) ||
                    decide (aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 >= 11)) ||
                   decide (aFxAndInt (aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 1) 7 = 3)) ||
                 !(decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 3)) 1 = 0))) ||
                !(decide ((if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 >= 8 then 2
                           else aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 + 1) = si_ch))) ||
               !(decide (flac_checked_get_u8_typed buf (p + 4) = 0)))) = false := by
      simp only [Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not, decide_eq_true_eq, dite_eq_ite]
      exact (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro hb0 hb1) hbs) hrt) (by omega)) hbp3)
          hres) hnch) hb4)
    have hnb_eq : (if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then (1 : Int)
                   else if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) =
                  (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                   else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) := by
      simp only [dite_eq_ite]
    have hnr_eq : (if _h : aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 12 then (1 : Int)
                   else if _h : (decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13) ||
                                 decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 =
                                     14)) = true then 2 else 0) =
                  (if aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 12 then 1
                   else if aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13 \/
                           aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14 then 2 else 0) := by
      simp only [dite_eq_ite, Bool.or_eq_true, decide_eq_true_eq]
    have hcrcp_ge : (p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then (1 : Int)
                               else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) +
                              (if aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 12 then (1 : Int)
                               else if aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13 \/
                                       aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14 then 2
                                           else 0)) - p >= 0 :=
      frame_crcp_ge p (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4) (aFxAndInt (flac_checked_get_u8_typed
          buf (p + 2)) 15)
    simp only [show Not (end_ - p < 6) by omega, hc, Bool.false_eq_true, hnb_eq, hnr_eq, reduceDIte]
    let crcp : Int :=
      p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then (1 : Int)
               else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) +
              (if aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 12 then (1 : Int)
               else if aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13 \/
                       aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14 then 2 else 0)
    change (if _h : crcp >= end_ then -10 else
            if _h : crcp < p then -10 else
            if _h : flac_checked_frame_block_size_typed buf (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4) (p +
                5) > si_max_bs then -10 else
            if _h : (if _h : aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 12 then
                       decide (flac_checked_get_u8_typed buf (p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p +
                           2)) 4 = 6 then 1
                         else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else
                             0)) = 0) else false) = true then -10 else
            if _h : (if _h : (decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13) ||
                              decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14)) = true then
                       decide (flac_checked_get_be16_typed buf (p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p
                           + 2)) 4 = 6 then 1
                         else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else
                             0)) = 0) else false) = true then -10 else
            if _h : (!decide (flac_checked_crc8_loop_typed buf p crcp 0 (crcp - p) hcrcp_ge = flac_checked_get_u8_typed
                buf crcp)) = true then -10
            else crcp + 1) =
           (if crcp >= end_ \/
               flac_checked_frame_block_size_typed buf (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4) (p +
                   5) > si_max_bs \/
               (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 12 /\
                flac_checked_get_u8_typed buf (p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p +
                    2)) 4 = 6 then 1
                  else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0)) = 0) \/
               ((aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13 \/
                 aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14) /\
                flac_checked_get_be16_typed buf (p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p +
                    2)) 4 = 6 then 1
                  else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0)) = 0) \/
               Ne (flac_checked_crc8_loop_typed buf p crcp 0 (crcp - p) hcrcp_ge) (flac_checked_get_u8_typed buf crcp)
            then -10 else crcp + 1)
    by_cases hend : crcp >= end_
    . simp only [hend, reduceDIte, true_or, reduceIte]
    . simp only [hend, show Not (crcp < p) by omega, reduceDIte, false_or]
      by_cases hbs_gt : flac_checked_frame_block_size_typed buf (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4) (p
          + 5) > si_max_bs
      . simp only [hbs_gt, reduceDIte, true_or, reduceIte]
      . simp only [hbs_gt, reduceDIte, false_or]
        by_cases h12 : aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 12 /\
                       flac_checked_get_u8_typed buf (p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p +
                           2)) 4 = 6 then 1
                         else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0)) = 0
        . simp only [h12.1, h12.2, decide_true, reduceDIte, and_self, true_or, reduceIte]
        . have h12b : (if _h : aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 12 then
                         decide (flac_checked_get_u8_typed buf (p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p
                             + 2)) 4 = 6 then 1
                           else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else
                               0)) = 0) else false) = false := by
            by_cases ha : aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 12
            . simp only [ha, reduceDIte, decide_eq_false_iff_not]; intro hb; exact h12 (.intro ha hb)
            . simp only [ha, reduceDIte]
          simp only [h12b, h12, Bool.false_eq_true, reduceDIte, false_or]
          by_cases h134 : (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13 \/
                           aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14) /\
                          flac_checked_get_be16_typed buf (p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p +
                              2)) 4 = 6 then 1
                            else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0)) = 0
          . have h134_or : (decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13) ||
                            decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14)) = true := by
              simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h134.1
            simp only [h134_or, h134.2, decide_true, reduceDIte, h134.1, and_self, true_or, reduceIte]
          . have h134b : (if _h : (decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13) ||
                                   decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14)) = true then
                            decide (flac_checked_get_be16_typed buf (p + 5 + (if aFxShrInt (flac_checked_get_u8_typed
                                buf (p + 2)) 4 = 6 then 1
                              else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else
                                  0)) = 0) else false) = false := by
              by_cases ha : (decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13) ||
                             decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14)) = true
              . simp only [ha, reduceDIte, decide_eq_false_iff_not]
                intro hb; simp only [Bool.or_eq_true, decide_eq_true_eq] at ha; exact h134 (.intro ha hb)
              . simp only [ha, Bool.false_eq_true, reduceDIte]
            simp only [h134b, h134, Bool.false_eq_true, reduceDIte, false_or]
            by_cases hcrc : flac_checked_crc8_loop_typed buf p crcp 0 (crcp - p) (by omega) =
                            flac_checked_get_u8_typed buf crcp
            . simp only [hcrc, decide_true, Bool.not_true, Bool.false_eq_true, reduceDIte, ne_eq,
                  not_true_eq_false, reduceIte]
            . simp only [hcrc, decide_false, Bool.not_false, reduceDIte, ne_eq, not_false_eq_true, reduceIte]

private theorem aFxAndInt_lt_bound (v : Int) (m k : Nat) (hm : m < 2 ^ k) (hk : 2 ^ k < 1152921504606846976) :
    0 <= aFxAndInt v (m : Int) /\ aFxAndInt v (m : Int) < ((2 ^ k : Nat) : Int) := by
  unfold aFxAndInt aFxWrap aFxModVal aFxHalf
  have hm_mod : Int.emod (m : Int) 2305843009213693952 = (m : Int) :=
    Int.emod_eq_of_lt (Int.natCast_nonneg m) (by omega)
  have hle : (Int.emod v 2305843009213693952).toNat &&& (Int.emod (m : Int) 2305843009213693952).toNat < 2 ^ k := by
    rw [hm_mod, Int.toNat_natCast]; exact Nat.lt_of_le_of_lt Nat.and_le_right hm
  rw [Int.ofNat_eq_natCast]
  have hmod : Int.emod (((Int.emod v 2305843009213693952).toNat &&&
      (Int.emod (m : Int) 2305843009213693952).toNat : Nat) : Int) 2305843009213693952 =
      (((Int.emod v 2305843009213693952).toNat &&& (Int.emod (m : Int) 2305843009213693952).toNat : Nat) : Int) :=
    Int.emod_eq_of_lt (Int.natCast_nonneg _) (by omega); dsimp only; rw [hmod]; split <;> omega

private theorem aFxXorInt_lt_bound (a b : Int) (k : Nat) (ha : 0 <= a /\ a < ((2 ^ k : Nat) : Int))
    (hb : 0 <= b /\ b < ((2 ^ k : Nat) : Int)) (hk : 2 ^ k < 1152921504606846976) :
    0 <= aFxXorInt a b /\ aFxXorInt a b < ((2 ^ k : Nat) : Int) := by
  unfold aFxXorInt aFxWrap aFxModVal aFxHalf; have ha0 := ha.1; have ha1 := ha.2; have hb0 := hb.1; have hb1 := hb.2
  have ham : Int.emod a 2305843009213693952 = a := Int.emod_eq_of_lt ha0 (by omega)
  have hbm : Int.emod b 2305843009213693952 = b := Int.emod_eq_of_lt hb0 (by omega)
  have hxor : (Int.emod a 2305843009213693952).toNat ^^^ (Int.emod b 2305843009213693952).toNat < 2 ^ k := by
    rw [ham, hbm]; exact Nat.xor_lt_two_pow (by omega) (by omega)
  rw [Int.ofNat_eq_natCast]
  have hmod : Int.emod (((Int.emod a 2305843009213693952).toNat ^^^
      (Int.emod b 2305843009213693952).toNat : Nat) : Int) 2305843009213693952 =
      (((Int.emod a 2305843009213693952).toNat ^^^ (Int.emod b 2305843009213693952).toNat : Nat) : Int) :=
    Int.emod_eq_of_lt (Int.natCast_nonneg _) (by omega); dsimp only; rw [hmod]; split <;> omega

private theorem aFxAndInt_lt_256 (v m : Int) (hm0 : 0 <= m) (hm1 : m < 256) :
    0 <= aFxAndInt v m /\ aFxAndInt v m < ((2 ^ 8 : Nat) : Int) := by
  have h := aFxAndInt_lt_bound v m.toNat 8 (by omega) (by omega); rwa [Int.toNat_of_nonneg hm0] at h

private theorem aFxAndInt_lt_65536 (v m : Int) (hm0 : 0 <= m) (hm1 : m < 65536) :
    0 <= aFxAndInt v m /\ aFxAndInt v m < ((2 ^ 16 : Nat) : Int) := by
  have h := aFxAndInt_lt_bound v m.toNat 16 (by omega) (by omega); rwa [Int.toNat_of_nonneg hm0] at h

private theorem aFxXorInt_lt_256 (a b : Int)
    (ha : 0 <= a /\ a < ((2 ^ 8 : Nat) : Int)) (hb : 0 <= b /\ b < ((2 ^ 8 : Nat) : Int)) :
    0 <= aFxXorInt a b /\ aFxXorInt a b < ((2 ^ 8 : Nat) : Int) :=
  aFxXorInt_lt_bound a b 8 ha hb (by omega)

private theorem aFxXorInt_lt_65536 (a b : Int)
    (ha : 0 <= a /\ a < ((2 ^ 16 : Nat) : Int)) (hb : 0 <= b /\ b < ((2 ^ 16 : Nat) : Int)) :
    0 <= aFxXorInt a b /\ aFxXorInt a b < ((2 ^ 16 : Nat) : Int) :=
  aFxXorInt_lt_bound a b 16 ha hb (by omega)

private theorem crc8_step_range (c b : Int) :
    0 <= flac_checked_crc8_step_byte_typed c b /\ flac_checked_crc8_step_byte_typed c b <= 255 := by
  have hlt : 0 <= flac_checked_crc8_step_byte_typed c b /\
             flac_checked_crc8_step_byte_typed c b < ((2 ^ 8 : Nat) : Int) := by
    unfold flac_checked_crc8_step_byte_typed; dsimp only
    repeat (first | apply aFxXorInt_lt_256
                  | exact aFxAndInt_lt_256 _ _ (by omega) (by omega))
  exact (.intro hlt.1 (by omega))

private theorem crc8_loop_range (buf : List Int) (i end_ c rem : Int) (hrem : rem >= 0)
    (hc0 : 0 <= c) (hc1 : c <= 255) : 0 <= flac_checked_crc8_loop_typed buf i end_ c rem hrem /\
    flac_checked_crc8_loop_typed buf i end_ c rem hrem <= 255 := by
  fun_induction flac_checked_crc8_loop_typed buf i end_ c rem hrem
  . exact (.intro hc0 hc1)
  . exact (.intro hc0 hc1)
  . rename_i ih; exact ih (crc8_step_range _ _).1 (crc8_step_range _ _).2

private theorem crc16_step_range (c b : Int) :
    0 <= flac_checked_crc16_step_byte_typed c b /\ flac_checked_crc16_step_byte_typed c b <= 65535 := by
  have hlt : 0 <= flac_checked_crc16_step_byte_typed c b /\
             flac_checked_crc16_step_byte_typed c b < ((2 ^ 16 : Nat) : Int) := by
    unfold flac_checked_crc16_step_byte_typed; dsimp only
    repeat (first | apply aFxXorInt_lt_65536
                  | exact aFxAndInt_lt_65536 _ _ (by omega) (by omega))
  exact (.intro hlt.1 (by omega))

private theorem crc16_loop_range (buf : List Int) (i end_ c rem : Int) (hrem : rem >= 0)
    (hc0 : 0 <= c) (hc1 : c <= 65535) : 0 <= flac_checked_crc16_loop_typed buf i end_ c rem hrem /\
    flac_checked_crc16_loop_typed buf i end_ c rem hrem <= 65535 := by
  fun_induction flac_checked_crc16_loop_typed buf i end_ c rem hrem
  . exact (.intro hc0 hc1)
  . exact (.intro hc0 hc1)
  . rename_i ih; exact ih (crc16_step_range _ _).1 (crc16_step_range _ _).2

/-- Universal Theorem 13: algebraic CRC-8 (`poly 0x07`) step & loop byte-range theorem:
    `crc8-step-byte` is always in `0..255`, `crc8-loop` preserves `0..255`, `flac-crc8` returns
    `-1` on invalid span and `0..255` on valid span (and `0` on empty valid span). -/
theorem flac_crc8_step_and_range_universal (buf : List Int) (c b pos clen : Int) :
    (0 <= flac_checked_crc8_step_byte_typed c b /\ flac_checked_crc8_step_byte_typed c b <= 255) /\
    (flac_checked_check_span_typed (aU8VecLenTyped buf) pos clen = false ->
      flac_checked_flac_crc8_typed buf pos clen = -1) /\
    (flac_checked_check_span_typed (aU8VecLenTyped buf) pos clen = true ->
      0 <= flac_checked_flac_crc8_typed buf pos clen /\ flac_checked_flac_crc8_typed buf pos clen <= 255) /\
    (0 <= pos -> pos <= aU8VecLenTyped buf -> flac_checked_flac_crc8_typed buf pos 0 = 0) := by
  have hnn := u8Len_nonneg buf; refine (.intro (crc8_step_range c b) (.intro ?_ (.intro ?_ ?_)))
  . intro hbad; unfold flac_checked_flac_crc8_typed; by_cases hneg : clen < 0
    . simp only [hneg, reduceDIte]
    . simp only [hneg, hbad, Bool.not_false, reduceDIte]
  . intro hok
    have hcl0 : 0 <= clen := by
      unfold flac_checked_check_span_typed at hok; simp only [Bool.and_eq_true, decide_eq_true_eq] at hok; omega
    unfold flac_checked_flac_crc8_typed
    simp only [show Not (clen < 0) by omega, hok, Bool.not_true, Bool.false_eq_true, reduceDIte]
    exact crc8_loop_range buf pos (pos + clen) 0 clen hcl0 (by omega) (by omega)
  . intro hp0 hp1
    have hsp : flac_checked_check_span_typed (aU8VecLenTyped buf) pos 0 = true := by
      unfold flac_checked_check_span_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    unfold flac_checked_flac_crc8_typed
    simp only [show Not ((0 : Int) < 0) by omega, hsp, Bool.not_true, Bool.false_eq_true, reduceDIte]
    unfold flac_checked_crc8_loop_typed; simp

/-- Universal Theorem 14: algebraic CRC-16 (`poly 0x8005`) step & loop range theorem:
    `crc16-step-byte` is always in `0..65535`, `crc16-loop` preserves `0..65535`, `flac-crc16`
    returns `-1` on invalid span and `0..65535` on valid span (and `0` on empty valid span). -/
theorem flac_crc16_step_and_range_universal (buf : List Int) (c b pos clen : Int) :
    (0 <= flac_checked_crc16_step_byte_typed c b /\ flac_checked_crc16_step_byte_typed c b <= 65535) /\
    (flac_checked_check_span_typed (aU8VecLenTyped buf) pos clen = false ->
      flac_checked_flac_crc16_typed buf pos clen = -1) /\
    (flac_checked_check_span_typed (aU8VecLenTyped buf) pos clen = true ->
      0 <= flac_checked_flac_crc16_typed buf pos clen /\ flac_checked_flac_crc16_typed buf pos clen <= 65535) /\
    (0 <= pos -> pos <= aU8VecLenTyped buf -> flac_checked_flac_crc16_typed buf pos 0 = 0) := by
  have hnn := u8Len_nonneg buf; refine (.intro (crc16_step_range c b) (.intro ?_ (.intro ?_ ?_)))
  . intro hbad; unfold flac_checked_flac_crc16_typed; by_cases hneg : clen < 0
    . simp only [hneg, reduceDIte]
    . simp only [hneg, hbad, Bool.not_false, reduceDIte]
  . intro hok
    have hcl0 : 0 <= clen := by
      unfold flac_checked_check_span_typed at hok; simp only [Bool.and_eq_true, decide_eq_true_eq] at hok; omega
    unfold flac_checked_flac_crc16_typed
    simp only [show Not (clen < 0) by omega, hok, Bool.not_true, Bool.false_eq_true, reduceDIte]
    exact crc16_loop_range buf pos (pos + clen) 0 clen hcl0 (by omega) (by omega)
  . intro hp0 hp1
    have hsp : flac_checked_check_span_typed (aU8VecLenTyped buf) pos 0 = true := by
      unfold flac_checked_check_span_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    unfold flac_checked_flac_crc16_typed
    simp only [show Not ((0 : Int) < 0) by omega, hsp, Bool.not_true, Bool.false_eq_true, reduceDIte]
    unfold flac_checked_crc16_loop_typed; simp

/-- Universal Theorem 15: `flac-validate-into` invalid args/bounds/flags/caps fail closed with
    `-1`, and valid metadata-chain completion enforces `FLAG-METADATA-ONLY` (`bit 2` + trailing
    audio -> `-11`) and `FLAG-REQUIRE-FRAME` (`bit 1` + no frame -> `-10`). -/
theorem flac_validate_into_bad_args_and_flags_universal
    (buf mt : List Int) (pos end_ flags max_blk max_rt max_ch max_bs max_smp max_c max_p : Int) :
    ((aI64VecLenTyped mt < 10 \/ flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = false \/
      flac_checked_flac_flags_valid_p_typed flags = false \/ max_blk < 1 \/ max_c < 0 \/ max_p < 0 \/
      flac_checked_streaminfo_caps_ok_p_typed max_rt max_ch max_bs max_smp = false) ->
      flac_checked_flac_validate_into_typed buf pos end_ flags max_blk max_rt max_ch max_bs
        max_smp max_c max_p mt = flac_checked_meta_fail_typed mt (-1)) := by
  intro hbad
  unfold flac_checked_flac_validate_into_typed
  have hcond : (if _h : aI64VecLenTyped mt < 10 then true
    else if _h : (!flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
    else if _h : (!flac_checked_flac_flags_valid_p_typed flags) = true then true
    else if _h : max_blk < 1 then true
    else if _h : max_c < 0 then true
    else if _h : max_p < 0 then true
    else !flac_checked_streaminfo_caps_ok_p_typed max_rt max_ch max_bs max_smp) = true := by
    by_cases h0 : aI64VecLenTyped mt < 10
    . simp only [h0, reduceDIte]
    . simp only [h0, Bool.false_eq_true, reduceDIte]
      by_cases h1 : (!flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true
      . simp only [h1, reduceDIte]
      . simp only [h1, Bool.false_eq_true, reduceDIte]
        by_cases h2 : (!flac_checked_flac_flags_valid_p_typed flags) = true
        . simp only [h2, reduceDIte]
        . simp only [h2, Bool.false_eq_true, reduceDIte]; by_cases h3 : max_blk < 1
          . simp only [h3, reduceDIte]
          . simp only [h3, Bool.false_eq_true, reduceDIte]; by_cases h4 : max_c < 0
            . simp only [h4, reduceDIte]
            . simp only [h4, Bool.false_eq_true, reduceDIte]; by_cases h5 : max_p < 0
              . simp only [h5, reduceDIte]
              . simp only [h5, Bool.false_eq_true, reduceDIte]; rcases hbad with h | h | h | h | h | h | h
                . exact absurd h h0
                . exfalso; apply h1; simp only [h, Bool.not_false]
                . exfalso; apply h2; simp only [h, Bool.not_false]
                . exact absurd h h3
                . exact absurd h h4
                . exact absurd h h5
                . simp only [h, Bool.not_false]
  simp only [hcond, reduceDIte]

private theorem fail_eq (mt mt2 : List Int) (e : Int) (hmt : 10 <= aI64VecLenTyped mt)
    (hmt2 : 10 <= aI64VecLenTyped mt2) (j : Int) (hj0 : 0 <= j) (hj10 : j < 10) :
    aI64VecRefTyped (flac_checked_meta_fail_typed mt e) j = aI64VecRefTyped (flac_checked_meta_fail_typed mt2 e) j := by
  unfold flac_checked_meta_fail_typed; dsimp only
  rw [dite_eq_right (show Not (aI64VecLenTyped mt < 10) by omega), dite_eq_right (show Not (aI64VecLenTyped mt2 < 10)
    by omega), meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
    meta_write_ref mt2 hmt2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]

private theorem get_i64_ref (m : List Int) (i : Int) (h0 : 0 <= i) (h1 : i < aI64VecLenTyped m) :
    flac_checked_get_i64_typed m i = aI64VecRefTyped m i := by
  unfold flac_checked_get_i64_typed; rw [dite_eq_left (by simp only [lB]; omega)]

private theorem rc_ref0 (m : List Int) (h : 10 <= aI64VecLenTyped m) :
    flac_checked_flac_meta_rc_typed m = aI64VecRefTyped m 0 := by
  unfold flac_checked_flac_meta_rc_typed; rw [dite_eq_right (by omega)]; exact get_i64_ref m 0 (by omega) (by omega)

private theorem parse_streaminfo_cases (buf mt : List Int) (pos end_ max_rt max_ch max_bs max_smp : Int) :
    (exists e : Int, e < 0 /\
      flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt =
        flac_checked_meta_fail_typed mt e) \/ (0 <= pos /\
      let si := pos + 8
      let w := flac_checked_get_be32_typed buf (si + 10)
      flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt =
        flac_checked_meta_write_typed mt (pos + 42)
          (aFxShrInt w 12) (aFxAndInt (aFxShrInt w 9) 7 + 1) (aFxAndInt (aFxShrInt w 4) 31 + 1)
          (aFxAndInt w 15 * 4294967296 + flac_checked_get_be32_typed buf (si + 14))
          (flac_checked_get_be16_typed buf si) (flac_checked_get_be16_typed buf (si + 2)) 1 (pos + 42) 1) := by
  unfold flac_checked_flac_parse_streaminfo_into_typed
  by_cases h1 : (if _h : aI64VecLenTyped mt < 10 then true
    else if _h : (!flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
    else !flac_checked_streaminfo_caps_ok_p_typed max_rt max_ch max_bs max_smp) = true
  . left; exact (.intro (-1) (.intro (by omega) (by simp only [h1, reduceDIte])))
  . have hpos_nn : 0 <= pos := by
      have hcb : flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
        cases hc : flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_
        . exfalso; apply h1; by_cases hlt : aI64VecLenTyped mt < 10
          . simp only [hlt, reduceDIte]
          . simp only [hlt, hc, Bool.not_false, reduceDIte]
        . rfl
      unfold flac_checked_check_bounds_typed at hcb; simp only [Bool.and_eq_true, decide_eq_true_eq] at hcb; omega
    by_cases h2 : (if _h : end_ - pos < 42 then true else !flac_checked_flac_has_magic_p_typed buf pos end_) = true
    . left; exact (.intro (-2) (.intro (by omega) (by simp only [h1, h2, Bool.false_eq_true, reduceDIte])))
    . by_cases h3 : ((!decide (aFxAndInt (flac_checked_get_u8_typed buf (pos + 4)) 127 = 0)) ||
                     (!decide (flac_checked_get_be24_typed buf (pos + 5) = 34))) = true
      . left; exact (.intro (-3) (.intro (by omega) (by simp only [h1, h2, h3, Bool.false_eq_true, reduceDIte])))
      . by_cases h4 : ((((((((((decide (flac_checked_get_be16_typed buf (pos + 8) < 16) ||
            decide (flac_checked_get_be16_typed buf (pos + 8 + 2) < flac_checked_get_be16_typed buf (pos + 8))) ||
            decide (flac_checked_get_be16_typed buf (pos + 8 + 2) > max_bs)) ||
            (decide (flac_checked_get_be24_typed buf (pos + 8 + 7) > 0) &&
             decide (flac_checked_get_be24_typed buf (pos + 8 + 4) > flac_checked_get_be24_typed buf (pos + 8 + 7)))) ||
            decide (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 12 = 0)) ||
            decide (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 12 > max_rt)) ||
            decide (aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 9) 7 + 1 < 1)) ||
            decide (aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 9) 7 + 1 > max_ch)) ||
            decide (aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 4) 31 + 1 < 4)) ||
            decide (aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 4) 31 + 1 > 32)) ||
            decide (aFxAndInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 15 * 4294967296 +
              flac_checked_get_be32_typed buf (pos + 8 + 14) > max_smp)) = true
        . left; exact (.intro (-4) (.intro (by omega) (by simp only [h1, h2, h3, h4, Bool.false_eq_true, reduceDIte])))
        . right; exact (.intro hpos_nn (by simp only [h1, h2, h3, h4, Bool.false_eq_true, reduceDIte]))

private theorem parse_streaminfo_len (buf mt : List Int) (pos end_ max_rt max_ch max_bs max_smp : Int) :
    aI64VecLenTyped (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt) =
      aI64VecLenTyped mt := by
  rcases parse_streaminfo_cases buf mt pos end_ max_rt max_ch max_bs max_smp with h | h
  . exact h.elim fun e h => by rw [h.2]; exact meta_fail_len mt e
  . rw [h.2]; exact meta_write_len mt _ _ _ _ _ _ _ _ _ _

private theorem walk_meta_blocks_len
    (buf mt : List Int) (cur end_ flags max_blk max_c max_p count seen rem : Int) (hrem : rem >= 0) :
    aI64VecLenTyped (flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blk max_c max_p count
        seen mt rem hrem) =
      aI64VecLenTyped mt := by
  fun_induction flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blk max_c max_p count seen mt rem hrem
  . exact meta_fail_len _ _
  . exact meta_fail_len _ _
  . exact meta_fail_len _ _
  . exact meta_fail_len _ _
  . exact meta_fail_len _ _
  . repeat rw [put_i64_len]
  . rename_i ih; exact ih

private theorem parse_streaminfo_hygiene
    (buf mt : List Int) (pos end_ max_rt max_ch max_bs max_smp : Int) (hmt : 10 <= aI64VecLenTyped mt) :
    let res := flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt
    (flac_checked_flac_meta_rc_typed res < 0 -> forall j : Int, 1 <= j -> j < 10 -> aI64VecRefTyped res j = -1) /\
    (0 <= flac_checked_flac_meta_rc_typed res -> 0 < flac_checked_flac_meta_rc_typed res /\
      aI64VecRefTyped res 8 = pos + 42 /\ 0 <= pos) := by
  dsimp only
  rcases parse_streaminfo_cases buf mt pos end_ max_rt max_ch max_bs max_smp with h | h
  . refine h.elim fun e h => ?_; have he := h.1; have heq := h.2; rw [heq]
    exact (.intro (fun _ j hj1 hj10 => meta_fail_ref_hi mt e j hmt hj1 hj10) (fun hge
        => by rw [meta_fail_rc mt e hmt] at hge; omega))
  . have hpos := h.1; have heq := h.2; rw [heq]
    constructor
    . intro hlt; rw [meta_write_rc mt hmt] at hlt; omega
    . intro _
      refine (.intro (by rw [meta_write_rc mt hmt]; omega) (.intro ?_ hpos))
      rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ 8 (by omega) (by omega)]; rfl

private theorem walk_meta_blocks_hygiene
    (buf mt : List Int) (cur end_ flags max_blk max_c max_p count seen rem : Int) (hrem : rem >= 0)
    (hmt : 10 <= aI64VecLenTyped mt) (hcur : 0 < cur) :
    let res := flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blk max_c max_p count seen mt rem hrem
    (flac_checked_flac_meta_rc_typed res < 0 -> forall j : Int, 1 <= j -> j < 10 -> aI64VecRefTyped res j = -1) /\
    (0 <= flac_checked_flac_meta_rc_typed res ->
      0 < flac_checked_flac_meta_rc_typed res /\ 0 < aI64VecRefTyped res 8) := by
  dsimp only
  fun_induction flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blk max_c max_p count seen mt rem hrem
  . exact (.intro (fun _ j hj1 hj10 => meta_fail_ref_hi _ (-5) j hmt hj1 hj10) (fun hge
        => by rw [meta_fail_rc _ (-5) hmt] at hge; omega))
  . exact (.intro (fun _ j hj1 hj10 => meta_fail_ref_hi _ (-5) j hmt hj1 hj10) (fun hge
        => by rw [meta_fail_rc _ (-5) hmt] at hge; omega))
  . exact (.intro (fun _ j hj1 hj10 => meta_fail_ref_hi _ (-6) j hmt hj1 hj10) (fun hge
        => by rw [meta_fail_rc _ (-6) hmt] at hge; omega))
  . exact (.intro (fun _ j hj1 hj10 => meta_fail_ref_hi _ (-5) j hmt hj1 hj10) (fun hge
        => by rw [meta_fail_rc _ (-5) hmt] at hge; omega))
  . exact (.intro (fun _ j hj1 hj10 => meta_fail_ref_hi _ _ j hmt hj1 hj10) (fun hge
        => by rw [meta_fail_rc _ _ hmt] at hge; omega))
  . have hrc_eq : forall (v0 v7 v8 v9 : Int),
        flac_checked_flac_meta_rc_typed
          (flac_checked_put_i64_typed (flac_checked_put_i64_typed (flac_checked_put_i64_typed
            (flac_checked_put_i64_typed mt 0 v0) 7 v7) 8 v8) 9 v9) = v0 := by
      intro v0 v7 v8 v9; rw [rc_ref0 _ (by simp only [put_i64_len]; omega)]
      rw [put_i64_ref_ne _ 9 0 _ (by omega) (by omega),
          put_i64_ref_ne _ 8 0 _ (by omega) (by omega),
          put_i64_ref_ne _ 7 0 _ (by omega) (by omega)]
      exact put_i64_ref_same mt 0 v0 (by omega) (by omega)
    have h8_eq : forall (v0 v7 v8 v9 : Int),
        aI64VecRefTyped
          (flac_checked_put_i64_typed (flac_checked_put_i64_typed (flac_checked_put_i64_typed
            (flac_checked_put_i64_typed mt 0 v0) 7 v7) 8 v8) 9 v9) 8 = v8 := by
      intro v0 v7 v8 v9
      rw [put_i64_ref_ne _ 9 8 _ (by omega) (by omega)]
      exact put_i64_ref_same _ 8 v8 (by omega) (by rw [put_i64_len, put_i64_len]; omega)
    have hpos : forall (c : Int), 0 < c -> 0 < (c + 4) + flac_checked_get_be24_typed buf (c + 1) := by
      intro c hc; have := (get_be24_bounds buf (c + 1)).1; omega
    constructor
    . intro hlt; rw [hrc_eq] at hlt; have := hpos _ hcur; omega
    . intro _; rw [hrc_eq, h8_eq]; have := hpos _ hcur; exact (.intro this this)
  . rename_i ih
    have hpos : forall (c : Int), 0 < c -> 0 < (c + 4) + flac_checked_get_be24_typed buf (c + 1) := by
      intro c hc; have := (get_be24_bounds buf (c + 1)).1; omega
    exact ih (hpos _ hcur)

private theorem dite_neg10_or_pos (P : Prop) [Decidable P] (f : Not P -> Int)
    (hf : forall h : Not P, f h < 0 \/ 0 < f h) :
    (if _h : P then (-10 : Int) else f _h) < 0 \/ 0 < (if _h : P then (-10 : Int) else f _h) := by
  by_cases h : P
  . simp only [h, reduceDIte]; left; omega
  . simp only [h, reduceDIte]; exact hf h

private theorem check_first_frame_hdr_pos_or_neg (buf : List Int) (p end_ si_ch si_max_bs : Int) (hp : 0 < p) :
    flac_checked_check_first_frame_hdr_typed buf p end_ si_ch si_max_bs < 0 \/
    0 < flac_checked_check_first_frame_hdr_typed buf p end_ si_ch si_max_bs := by
  unfold flac_checked_check_first_frame_hdr_typed; refine dite_neg10_or_pos _ _ (fun _ => ?_)
  refine dite_neg10_or_pos _ _ (fun _ => ?_); refine dite_neg10_or_pos _ _ (fun _ => ?_)
  refine dite_neg10_or_pos _ _ (fun hge => ?_); refine dite_neg10_or_pos _ _ (fun _ => ?_)
  refine dite_neg10_or_pos _ _ (fun _ => ?_); refine dite_neg10_or_pos _ _ (fun _ => ?_)
  refine dite_neg10_or_pos _ _ (fun _ => ?_); right; omega

private theorem dite_pred {A : Type} {P : A -> Prop} {c : Prop} [Decidable c]
    {a : c -> A} {b : Not c -> A} (ha : forall h, P (a h)) (hb : forall h, P (b h)) :
    P (if h : c then a h else b h) := by
  by_cases hc : c; next => simp only [hc, dite_true]; exact ha hc
  next => simp only [hc, dite_false]; exact hb hc

/-- Universal Theorem 16: `flac-validate-into` preserves `meta` length unconditionally, and for
    any `>= 10`-slot `meta`, whenever `rc < 0`, EVERY slot `1..9` is cleared to `-1` (zero stale
    metadata leak on any error path), and whenever `rc >= 0`, `rc > 0` strictly. -/
theorem flac_validate_into_error_hygiene_universal
    (buf mt : List Int) (pos end_ flags max_blk max_rt max_ch max_bs max_smp max_c max_p : Int) :
    let res := flac_checked_flac_validate_into_typed buf pos end_ flags max_blk max_rt max_ch
      max_bs max_smp max_c max_p mt
    aI64VecLenTyped res = aI64VecLenTyped mt /\ (10 <= aI64VecLenTyped mt -> (flac_checked_flac_meta_rc_typed res < 0 ->
        forall j : Int, 1 <= j -> j < 10 -> aI64VecRefTyped res j = -1) /\
      (0 <= flac_checked_flac_meta_rc_typed res -> 0 < flac_checked_flac_meta_rc_typed res)) := by
  dsimp only
  unfold flac_checked_flac_validate_into_typed
  refine dite_pred (P := fun res =>
    aI64VecLenTyped res = aI64VecLenTyped mt /\
    (10 <= aI64VecLenTyped mt ->
      (flac_checked_flac_meta_rc_typed res < 0 ->
        forall j : Int, 1 <= j -> j < 10 -> aI64VecRefTyped res j = -1) /\
      (0 <= flac_checked_flac_meta_rc_typed res -> 0 < flac_checked_flac_meta_rc_typed res))) ?_ ?_
  next =>
    intro _hbad
    exact And.intro (meta_fail_len mt (-1)) (fun hmt =>
      And.intro (fun _ j hj1 hj10 => meta_fail_ref_hi mt (-1) j hmt hj1 hj10)
        (fun hge => by rw [meta_fail_rc mt (-1) hmt] at hge; omega))
  next =>
    intro hbad
    have hl0 := parse_streaminfo_len buf mt pos end_ max_rt max_ch max_bs max_smp
    by_cases hrc0 : flac_checked_flac_meta_rc_typed
        (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt) < 0
    . simp only [hrc0, reduceDIte]
      exact (.intro hl0 (fun hmt =>
        (.intro (fun _ => (parse_streaminfo_hygiene buf mt pos end_ max_rt max_ch max_bs max_smp hmt).1 hrc0) (fun
            hge => by omega))))
    . simp only [hrc0, reduceDIte]
      have hmb_nn : Not (max_blk < 1) := by
        intro hlt; apply hbad
        by_cases h0 : aI64VecLenTyped mt < 10; . simp only [h0, reduceDIte]
        simp only [h0, Bool.false_eq_true, reduceDIte]
        by_cases h1 : (!flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) =
            true; . simp only [h1, reduceDIte]
        simp only [h1, Bool.false_eq_true, reduceDIte]
        by_cases h2 : (!flac_checked_flac_flags_valid_p_typed flags) = true; . simp only [h2, reduceDIte]
        simp only [h2, hlt, Bool.false_eq_true, reduceDIte]
      have hmrem_nn : 0 <= (if _h : end_ <= pos then (1 : Int) else Int.fdiv (end_ - pos) 4 + 1) := by
        split
        . omega
        . have := Int.fdiv_nonneg (show 0 <= end_ - pos by omega) (show (0 : Int) <= 4 by omega); omega
      have hm1_props : forall m1, m1 = (if _h : decide (flac_checked_get_u8_typed buf (pos + 4) >= 128) = true
          then flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt
          else flac_checked_walk_meta_blocks_typed buf (pos + 42) end_ flags max_blk max_c max_p 1 1
            (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt)
            (if _h : end_ <= pos then 1 else Int.fdiv (end_ - pos) 4 + 1) hmrem_nn) ->
          aI64VecLenTyped m1 = aI64VecLenTyped mt /\
          (10 <= aI64VecLenTyped mt ->
            (flac_checked_flac_meta_rc_typed m1 < 0 ->
              forall j : Int, 1 <= j -> j < 10 -> aI64VecRefTyped m1 j = -1) /\
            (0 <= flac_checked_flac_meta_rc_typed m1 ->
              0 < flac_checked_flac_meta_rc_typed m1 /\ 0 < aI64VecRefTyped m1 8)) := by
        intro m1 hm1; subst hm1
        by_cases hsl : decide (flac_checked_get_u8_typed buf (pos + 4) >= 128) = true
        . simp only [hsl, reduceDIte]
          exact (.intro hl0 (fun hmt =>
            have h0 := parse_streaminfo_hygiene buf mt pos end_ max_rt max_ch max_bs max_smp hmt
            have hok0 := h0.2 (by omega)
            (.intro h0.1 (fun _ => (.intro hok0.1 (by rw [hok0.2.1]; omega))))))
        . simp only [hsl, Bool.false_eq_true, reduceDIte]
          refine (.intro (by rw [walk_meta_blocks_len]; exact hl0) (fun hmt => ?_))
          have h0 := parse_streaminfo_hygiene buf mt pos end_ max_rt max_ch max_bs max_smp hmt
          have hok0 := h0.2 (by omega)
          exact walk_meta_blocks_hygiene buf _ (pos + 42) end_ flags max_blk max_c max_p 1 1
            _ hmrem_nn (by rw [hl0]; exact hmt) (by omega)
      generalize hm1_eq : (if _h : decide (flac_checked_get_u8_typed buf (pos + 4) >= 128) = true
          then flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt
          else flac_checked_walk_meta_blocks_typed buf (pos + 42) end_ flags max_blk max_c max_p 1 1
            (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt)
            (if _h : end_ <= pos then 1 else Int.fdiv (end_ - pos) 4 + 1) hmrem_nn) = m1
      have hm1 := hm1_props m1 hm1_eq.symm
      by_cases hrc1 : flac_checked_flac_meta_rc_typed m1 < 0
      . simp only [hrc1, reduceDIte]
        exact (.intro hm1.1 (fun hmt => (.intro (fun _ => (hm1.2 hmt).1 hrc1) (fun hge => by omega))))
      . simp only [hrc1, reduceDIte]
        by_cases hf2 : (flac_checked_flag_set_p_typed flags 2 && decide (flac_checked_get_i64_typed m1 8 < end_)) = true
        . simp only [hf2, reduceDIte]
          exact (.intro (by rw [meta_fail_len]; exact hm1.1) (fun hmt =>
            (.intro (fun _ j hj1 hj10 => meta_fail_ref_hi m1 (-11) j (by rw [hm1.1]; exact hmt) hj1 hj10) (fun hge
                => by rw [meta_fail_rc m1 (-11) (by rw [hm1.1]; exact hmt)] at hge; omega))))
        . simp only [hf2, Bool.false_eq_true, reduceDIte]
          by_cases hf1 : (flac_checked_flag_set_p_typed flags 1 && decide (flac_checked_get_i64_typed m1
              8 = end_)) = true
          . simp only [hf1, reduceDIte]
            exact (.intro (by rw [meta_fail_len]; exact hm1.1) (fun hmt =>
              (.intro (fun _ j hj1 hj10 => meta_fail_ref_hi m1 (-10) j (by rw [hm1.1]; exact hmt) hj1 hj10) (fun hge
                  => by rw [meta_fail_rc m1 (-10) (by rw [hm1.1]; exact hmt)] at hge; omega))))
          . simp only [hf1, Bool.false_eq_true, reduceDIte]
            by_cases heq : flac_checked_get_i64_typed m1 8 = end_
            . simp only [heq, reduceDIte]
              exact (.intro hm1.1 (fun hmt => (.intro (fun hlt => by omega) (fun _ => ((hm1.2 hmt).2 (by omega)).1))))
            . simp only [heq, reduceDIte]
              by_cases hfn : flac_checked_check_first_frame_hdr_typed buf (flac_checked_get_i64_typed m1 8) end_
                  (flac_checked_get_i64_typed m1 2) (flac_checked_get_i64_typed m1 6) < 0
              . simp only [hfn, reduceDIte]
                exact (.intro (by rw [meta_fail_len]; exact hm1.1) (fun hmt =>
                  (.intro (fun _ j hj1 hj10 => meta_fail_ref_hi m1 _ j (by rw [hm1.1]; exact hmt) hj1 hj10) (fun hge
                      => by rw [meta_fail_rc m1 _ (by rw [hm1.1]; exact hmt)] at hge; omega))))
              . simp only [hfn, reduceDIte]
                refine (.intro (by rw [put_i64_len, put_i64_len]; exact hm1.1) (fun hmt => ?_))
                have hm1_len : 10 <= aI64VecLenTyped m1 := by rw [hm1.1]; exact hmt
                have haoff_pos : 0 < flac_checked_get_i64_typed m1 8 := by
                  rw [get_i64_ref m1 8 (by omega) (by omega)]; exact ((hm1.2 hmt).2 (by omega)).2
                have hfpos : 0 < flac_checked_check_first_frame_hdr_typed buf (flac_checked_get_i64_typed m1 8) end_
                    (flac_checked_get_i64_typed m1 2) (flac_checked_get_i64_typed m1 6) := by
                  rcases check_first_frame_hdr_pos_or_neg buf _ end_ _ _ haoff_pos with hlt | hpos
                  . exact absurd hlt hfn
                  . exact hpos
                have hrc_eq : flac_checked_flac_meta_rc_typed
                    (flac_checked_put_i64_typed (flac_checked_put_i64_typed m1 0
                      (flac_checked_check_first_frame_hdr_typed buf (flac_checked_get_i64_typed m1 8) end_
                          (flac_checked_get_i64_typed m1 2) (flac_checked_get_i64_typed m1 6)))
                      9 (aFxOrInt (flac_checked_get_i64_typed m1 9) 256)) =
                    flac_checked_check_first_frame_hdr_typed buf (flac_checked_get_i64_typed m1 8) end_
                        (flac_checked_get_i64_typed m1 2) (flac_checked_get_i64_typed m1 6) := by
                  rw [rc_ref0 _ (by simp only [put_i64_len]; omega)]
                  rw [put_i64_ref_ne _ 9 0 _ (by omega) (by omega)]
                  exact put_i64_ref_same m1 0 _ (by omega) (by omega)
                rw [hrc_eq]
                exact (.intro (fun hlt => by omega) (fun _ => hfpos))

private theorem parse_streaminfo_slots_indep (buf mt1 mt2 : List Int) (pos end_ max_rt max_ch max_bs max_smp : Int)
    (hm1 : 10 <= aI64VecLenTyped mt1) (hm2 : 10 <= aI64VecLenTyped mt2) : forall j : Int, 0 <= j -> j < 10 ->
      aI64VecRefTyped (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt1) j =
      aI64VecRefTyped (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs
          max_smp mt2) j := by
  intro j hj0 hj10
  have h1 : Not (aI64VecLenTyped mt1 < 10) := by omega
  have h2 : Not (aI64VecLenTyped mt2 < 10) := by omega
  unfold flac_checked_flac_parse_streaminfo_into_typed
  simp only [h1, h2, reduceDIte]
  by_cases ha : (if _h : (!flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
    else !flac_checked_streaminfo_caps_ok_p_typed max_rt max_ch max_bs max_smp) = true
  . simp only [ha, reduceDIte]; exact fail_eq _ _ _ hm1 hm2 j hj0 hj10
  . simp only [ha, Bool.false_eq_true, reduceDIte]
    by_cases hb : (if _h : end_ - pos < 42 then true else !flac_checked_flac_has_magic_p_typed buf pos end_) = true
    . simp only [hb, reduceDIte]; exact fail_eq _ _ _ hm1 hm2 j hj0 hj10
    . simp only [hb, Bool.false_eq_true, reduceDIte]
      by_cases hc : ((!decide (aFxAndInt (flac_checked_get_u8_typed buf (pos + 4)) 127 = 0)) ||
                     (!decide (flac_checked_get_be24_typed buf (pos + 5) = 34))) = true
      . simp only [hc, reduceDIte]; exact fail_eq _ _ _ hm1 hm2 j hj0 hj10
      . simp only [hc, Bool.false_eq_true, reduceDIte]
        by_cases hd : ((((((((((decide (flac_checked_get_be16_typed buf (pos + 8) < 16) ||
            decide (flac_checked_get_be16_typed buf (pos + 8 + 2) < flac_checked_get_be16_typed buf (pos + 8))) ||
            decide (flac_checked_get_be16_typed buf (pos + 8 + 2) > max_bs)) ||
            (decide (flac_checked_get_be24_typed buf (pos + 8 + 7) > 0) &&
             decide (flac_checked_get_be24_typed buf (pos + 8 + 4) > flac_checked_get_be24_typed buf (pos + 8 + 7)))) ||
            decide (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 12 = 0)) ||
            decide (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 12 > max_rt)) ||
            decide (aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 9) 7 + 1 < 1)) ||
            decide (aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 9) 7 + 1 > max_ch)) ||
            decide (aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 4) 31 + 1 < 4)) ||
            decide (aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 4) 31 + 1 > 32)) ||
            decide (aFxAndInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 15 * 4294967296 +
              flac_checked_get_be32_typed buf (pos + 8 + 14) > max_smp)) = true
        . simp only [hd, reduceDIte]; exact fail_eq _ _ _ hm1 hm2 j hj0 hj10
        . simp only [hd, Bool.false_eq_true, reduceDIte]
          rw [meta_write_ref mt1 hm1 _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
              meta_write_ref mt2 hm2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]

private theorem walk_meta_blocks_slots_indep
    (buf mt1 mt2 : List Int) (cur end_ flags max_blk max_c max_p count seen rem : Int) (hrem : rem >= 0)
    (hm1 : 10 <= aI64VecLenTyped mt1) (hm2 : 10 <= aI64VecLenTyped mt2)
    (heq : forall j : Int, 0 <= j -> j < 10 -> aI64VecRefTyped mt1 j = aI64VecRefTyped mt2 j) :
    forall j : Int, 0 <= j -> j < 10 ->
      aI64VecRefTyped (flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blk max_c max_p count seen
          mt1 rem hrem) j =
      aI64VecRefTyped (flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blk max_c max_p count seen mt2
          rem hrem) j := by
  fun_induction flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blk max_c max_p count seen mt1 rem hrem
  . intro j hj0 hj10; unfold flac_checked_walk_meta_blocks_typed; simp +zetaDelta only [*, reduceDIte]
    exact fail_eq _ _ _ hm1 hm2 j hj0 hj10
  . intro j hj0 hj10; unfold flac_checked_walk_meta_blocks_typed; simp +zetaDelta only [*, reduceDIte]
    exact fail_eq _ _ _ hm1 hm2 j hj0 hj10
  . intro j hj0 hj10; unfold flac_checked_walk_meta_blocks_typed; simp +zetaDelta only [*, reduceDIte]
    exact fail_eq _ _ _ hm1 hm2 j hj0 hj10
  . intro j hj0 hj10; unfold flac_checked_walk_meta_blocks_typed; simp +zetaDelta only [*, reduceDIte]
    exact fail_eq _ _ _ hm1 hm2 j hj0 hj10
  . intro j hj0 hj10; unfold flac_checked_walk_meta_blocks_typed; simp +zetaDelta only [*, reduceDIte]
    exact fail_eq _ _ _ hm1 hm2 j hj0 hj10
  . intro j hj0 hj10
    unfold flac_checked_walk_meta_blocks_typed; simp +zetaDelta only [*, reduceDIte]
    by_cases hj9 : j = 9
    . subst hj9
      rw [put_i64_ref_same _ 9 _ (by omega) (by rw [put_i64_len, put_i64_len, put_i64_len]; omega),
          put_i64_ref_same _ 9 _ (by omega) (by rw [put_i64_len, put_i64_len, put_i64_len]; omega)]
    . rw [put_i64_ref_ne _ 9 j _ hj0 hj9, put_i64_ref_ne _ 9 j _ hj0 hj9]
      by_cases hj8 : j = 8
      . subst hj8
        rw [put_i64_ref_same _ 8 _ (by omega) (by rw [put_i64_len, put_i64_len]; omega),
            put_i64_ref_same _ 8 _ (by omega) (by rw [put_i64_len, put_i64_len]; omega)]
      . rw [put_i64_ref_ne _ 8 j _ hj0 hj8, put_i64_ref_ne _ 8 j _ hj0 hj8]
        by_cases hj7 : j = 7
        . subst hj7
          rw [put_i64_ref_same _ 7 _ (by omega) (by rw [put_i64_len]; omega),
              put_i64_ref_same _ 7 _ (by omega) (by rw [put_i64_len]; omega)]
        . rw [put_i64_ref_ne _ 7 j _ hj0 hj7, put_i64_ref_ne _ 7 j _ hj0 hj7]
          by_cases hj0' : j = 0
          . subst hj0'
            rw [put_i64_ref_same _ 0 _ (by omega) (by omega),
                put_i64_ref_same _ 0 _ (by omega) (by omega)]
          . rw [put_i64_ref_ne _ 0 j _ hj0 hj0', put_i64_ref_ne _ 0 j _ hj0 hj0']
            exact heq j hj0 hj10
  next ih =>
    intro j hj0 hj10
    rw [ih j hj0 hj10]
    clear ih
    conv => rhs; rw [flac_checked_walk_meta_blocks_typed.eq_def]
    simp +zetaDelta only [*, Bool.false_eq_true, dite_true, dite_false]

/-- Universal Theorem 17: `flac-validate-into` `rc` is independent of initial stale contents
    of any `>= 10`-slot `meta`, and `flac-valid? = true <-> flac-validate > 0 <->
    flac-meta-rc (flac-validate-into ... meta) > 0` (and `<-> >= 0`). -/
theorem flac_valid_iff_rc_pos_universal
    (buf mt : List Int) (pos end_ flags max_blk max_rt max_ch max_bs max_smp max_c max_p : Int)
    (hmt : 10 <= aI64VecLenTyped mt) :
    flac_checked_flac_validate_typed buf pos end_ flags max_blk max_rt max_ch max_bs max_smp max_c max_p =
      flac_checked_flac_meta_rc_typed
        (flac_checked_flac_validate_into_typed buf pos end_ flags max_blk max_rt max_ch max_bs max_smp
            max_c max_p mt) /\
    (flac_checked_flac_valid_p_typed buf pos end_ flags max_blk max_rt max_ch max_bs max_smp max_c max_p = true <->
      0 < flac_checked_flac_meta_rc_typed
        (flac_checked_flac_validate_into_typed buf pos end_ flags max_blk max_rt max_ch max_bs max_smp max_c
            max_p mt)) := by
  have hnew_len : 10 <= aI64VecLenTyped flac_checked_flac_meta_new_typed := by decide
  have hrc_eq : flac_checked_flac_meta_rc_typed
      (flac_checked_flac_validate_into_typed buf pos end_ flags max_blk max_rt max_ch max_bs max_smp max_c max_p
          flac_checked_flac_meta_new_typed) =
      flac_checked_flac_meta_rc_typed
      (flac_checked_flac_validate_into_typed buf pos end_ flags max_blk max_rt max_ch max_bs max_smp
          max_c max_p mt) := by
    have h1 : Not (aI64VecLenTyped flac_checked_flac_meta_new_typed < 10) := by omega
    have h2 : Not (aI64VecLenTyped mt < 10) := by omega
    unfold flac_checked_flac_validate_into_typed
    simp only [h1, h2, reduceDIte]
    by_cases hbad : (if _h : (!flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
      else if _h : (!flac_checked_flac_flags_valid_p_typed flags) = true then true
      else if _h : max_blk < 1 then true
      else if _h : max_c < 0 then true
      else if _h : max_p < 0 then true
      else !flac_checked_streaminfo_caps_ok_p_typed max_rt max_ch max_bs max_smp) = true
    . simp only [hbad, reduceDIte]
      rw [meta_fail_rc _ (-1) hnew_len, meta_fail_rc mt (-1) hmt]
    . simp only [hbad, Bool.false_eq_true, reduceDIte]
      have hmb_nn : Not (max_blk < 1) := by
        intro hlt; apply hbad
        by_cases ha : (!flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) =
            true; . simp only [ha, reduceDIte]
        simp only [ha, Bool.false_eq_true, reduceDIte]
        by_cases hb : (!flac_checked_flac_flags_valid_p_typed flags) = true; . simp only [hb, reduceDIte]
        simp only [hb, hlt, Bool.false_eq_true, reduceDIte]
      have hl0a : 10 <= aI64VecLenTyped (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs
          max_smp flac_checked_flac_meta_new_typed) := by
        rw [parse_streaminfo_len]; exact hnew_len
      have hl0b : 10 <= aI64VecLenTyped (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs
          max_smp mt) := by
        rw [parse_streaminfo_len]; exact hmt
      have h0eq := parse_streaminfo_slots_indep buf flac_checked_flac_meta_new_typed mt pos end_ max_rt max_ch max_bs
          max_smp hnew_len hmt
      have hrc0_eq : flac_checked_flac_meta_rc_typed (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt
          max_ch max_bs max_smp flac_checked_flac_meta_new_typed) =
                     flac_checked_flac_meta_rc_typed (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt
                         max_ch max_bs max_smp mt) := by
        rw [rc_ref0 _ hl0a, rc_ref0 _ hl0b]; exact h0eq 0 (by omega) (by omega)
      rw [hrc0_eq]
      by_cases hrc0 : flac_checked_flac_meta_rc_typed (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt
          max_ch max_bs max_smp mt) < 0
      . simp only [hrc0, reduceDIte]; exact hrc0_eq
      . simp only [hrc0, reduceDIte]
        have hmrem_nn : 0 <= (if _h : end_ <= pos then (1 : Int) else Int.fdiv (end_ - pos) 4 + 1) := by
          split
          . omega
          . have := Int.fdiv_nonneg (show 0 <= end_ - pos by omega) (show (0 : Int) <= 4 by omega); omega
        have hm1_rel : forall m1a m1b,
            m1a = (if _h : decide (flac_checked_get_u8_typed buf (pos + 4) >= 128) = true
              then flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp
                  flac_checked_flac_meta_new_typed
              else flac_checked_walk_meta_blocks_typed buf (pos + 42) end_ flags max_blk max_c max_p 1 1
                (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp
                    flac_checked_flac_meta_new_typed)
                (if _h : end_ <= pos then 1 else Int.fdiv (end_ - pos) 4 + 1) hmrem_nn) ->
            m1b = (if _h : decide (flac_checked_get_u8_typed buf (pos + 4) >= 128) = true
              then flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt
              else flac_checked_walk_meta_blocks_typed buf (pos + 42) end_ flags max_blk max_c max_p 1 1
                (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt)
                (if _h : end_ <= pos then 1 else Int.fdiv (end_ - pos) 4 + 1) hmrem_nn) ->
            10 <= aI64VecLenTyped m1a /\ 10 <= aI64VecLenTyped m1b /\
            (forall j : Int, 0 <= j -> j < 10 -> aI64VecRefTyped m1a j = aI64VecRefTyped m1b j) := by
          intro m1a m1b ha hb; subst ha hb
          by_cases hsl : decide (flac_checked_get_u8_typed buf (pos + 4) >= 128) = true
          . simp only [hsl, reduceDIte]; exact (.intro hl0a (.intro hl0b h0eq))
          . simp only [hsl, Bool.false_eq_true, reduceDIte]
            exact (.intro (by rw [walk_meta_blocks_len]; exact hl0a) (.intro (by rw [walk_meta_blocks_len]; exact hl0b)
                (walk_meta_blocks_slots_indep buf _ _ (pos + 42) end_ flags max_blk max_c max_p 1 1
                     _ hmrem_nn hl0a hl0b h0eq)))
        generalize hm1a_eq : (if _h : decide (flac_checked_get_u8_typed buf (pos + 4) >= 128) = true
              then flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp
                  flac_checked_flac_meta_new_typed
              else flac_checked_walk_meta_blocks_typed buf (pos + 42) end_ flags max_blk max_c max_p 1 1
                (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp
                    flac_checked_flac_meta_new_typed)
                (if _h : end_ <= pos then 1 else Int.fdiv (end_ - pos) 4 + 1) hmrem_nn) = m1a
        generalize hm1b_eq : (if _h : decide (flac_checked_get_u8_typed buf (pos + 4) >= 128) = true
              then flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt
              else flac_checked_walk_meta_blocks_typed buf (pos + 42) end_ flags max_blk max_c max_p 1 1
                (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt)
                (if _h : end_ <= pos then 1 else Int.fdiv (end_ - pos) 4 + 1) hmrem_nn) = m1b
        have hm1r := hm1_rel m1a m1b hm1a_eq.symm hm1b_eq.symm; have hl1a := hm1r.1; have hl1b := hm1r.2.1
        have h1eq := hm1r.2.2
        have hrc1_eq : flac_checked_flac_meta_rc_typed m1a = flac_checked_flac_meta_rc_typed m1b := by
          rw [rc_ref0 _ hl1a, rc_ref0 _ hl1b]; exact h1eq 0 (by omega) (by omega)
        have hget_eq : forall idx : Int, 0 <= idx -> idx < 10 ->
            flac_checked_get_i64_typed m1a idx = flac_checked_get_i64_typed m1b idx := by
          intro idx hi0 hi10; rw [get_i64_ref _ _ hi0 (by omega), get_i64_ref _ _ hi0 (by omega)]; exact
              h1eq idx hi0 hi10
        rw [hrc1_eq, hget_eq 8 (by omega) (by omega), hget_eq 2 (by omega) (by omega), hget_eq 6 (by omega) (by omega),
            hget_eq 9 (by omega) (by omega)]
        by_cases hrc1 : flac_checked_flac_meta_rc_typed m1b < 0
        . simp only [hrc1, reduceDIte]; exact hrc1_eq
        . simp only [hrc1, reduceDIte]
          by_cases hf2 : (flac_checked_flag_set_p_typed flags 2 && decide (flac_checked_get_i64_typed m1b
              8 < end_)) = true
          . simp only [hf2, reduceDIte]; rw [meta_fail_rc m1a (-11) hl1a, meta_fail_rc m1b (-11) hl1b]
          . simp only [hf2, Bool.false_eq_true, reduceDIte]
            by_cases hf1 : (flac_checked_flag_set_p_typed flags 1 && decide (flac_checked_get_i64_typed m1b
                8 = end_)) = true
            . simp only [hf1, reduceDIte]; rw [meta_fail_rc m1a (-10) hl1a, meta_fail_rc m1b (-10) hl1b]
            . simp only [hf1, Bool.false_eq_true, reduceDIte]
              by_cases heq : flac_checked_get_i64_typed m1b 8 = end_
              . simp only [heq, reduceDIte]; exact hrc1_eq
              . simp only [heq, reduceDIte]
                by_cases hfn : flac_checked_check_first_frame_hdr_typed buf (flac_checked_get_i64_typed m1b 8) end_
                    (flac_checked_get_i64_typed m1b 2) (flac_checked_get_i64_typed m1b 6) < 0
                . simp only [hfn, reduceDIte]; rw [meta_fail_rc m1a _ hl1a, meta_fail_rc m1b _ hl1b]
                . simp only [hfn, reduceDIte]
                  rw [rc_ref0 _ (by simp only [put_i64_len]; omega), rc_ref0 _ (by simp only [put_i64_len]; omega),
                      put_i64_ref_ne _ 9 0 _ (by omega) (by omega), put_i64_ref_ne _ 9 0 _ (by omega) (by omega),
                      put_i64_ref_same m1a 0 _ (by omega) (by omega), put_i64_ref_same m1b 0 _ (by omega) (by omega)]
  refine (.intro hrc_eq ?_)
  unfold flac_checked_flac_valid_p_typed flac_checked_flac_validate_typed; dsimp only
  rw [hrc_eq]
  simp only [decide_eq_true_eq]
  have hhyg := (flac_validate_into_error_hygiene_universal buf mt pos end_ flags max_blk max_rt max_ch max_bs max_smp
      max_c max_p).2 hmt
  exact (.intro (fun hge => hhyg.2 hge) (fun hpos => by omega))

/-- Universal Theorem 18: exact `flac-encode-silent-size` formula (`-1` on invalid params,
    else `52 + ((channels * (8 + bits_per_sample) + 7) / 8) >= 54`) and exact
    `flac-encode-silent-check` rejection (`-1` on invalid params/bounds, `-12` on undersized
    `dst`, else exact size). -/
theorem flac_encode_silent_size_and_check_universal (rate ch bps bs dst_len wp : Int) :
    (flac_checked_flac_encode_silent_size_typed rate ch bps bs =
      if rate < 1 \/ rate > 1048575 \/ ch < 1 \/ ch > 8 \/ bps < 4 \/ bps > 32 \/ bs < 16 \/ bs > 65535 then -1
      else 52 + Int.fdiv (ch * (8 + bps) + 7) 8) /\
    (1 <= rate -> rate <= 1048575 -> 1 <= ch -> ch <= 8 -> 4 <= bps -> bps <= 32 -> 16 <= bs -> bs <= 65535 ->
      54 <= flac_checked_flac_encode_silent_size_typed rate ch bps bs) /\
    (let sz := flac_checked_flac_encode_silent_size_typed rate ch bps bs
     flac_checked_flac_encode_silent_check_typed rate ch bps bs dst_len wp =
       if sz < 0 \/ dst_len < 0 \/ wp < 0 \/ wp > dst_len then -1 else if dst_len - wp < sz then -12 else sz) := by
  refine (.intro ?_ (.intro ?_ ?_))
  . unfold flac_checked_flac_encode_silent_size_typed
    split <;> rename_i h
    . simp only [Bool.or_eq_true, decide_eq_true_eq] at h
      have hp : rate < 1 \/ rate > 1048575 \/ ch < 1 \/ ch > 8 \/ bps < 4 \/ bps > 32 \/ bs < 16 \/ bs > 65535 := by
        rcases h with (((((((h | h) | h) | h) | h) | h) | h) | h) <;> simp only [h, true_or, or_true]
      simp only [hp, reduceIte]
    . simp only [Bool.not_eq_true, Bool.or_eq_false_iff, decide_eq_false_iff_not] at h
      have hnp : Not (rate < 1 \/ rate > 1048575 \/ ch < 1 \/ ch > 8 \/ bps < 4 \/ bps > 32 \/ bs < 16 \/
          bs > 65535) := by
        omega
      simp only [hnp, reduceIte]
  . intro hr0 hr1 hc0 hc1 hb0 hb1 hbs0 hbs1
    unfold flac_checked_flac_encode_silent_size_typed
    have hok : (((((((decide (rate < 1) || decide (rate > 1048575)) || decide (ch < 1)) ||
                    decide (ch > 8)) || decide (bps < 4)) || decide (bps > 32)) ||
                  decide (bs < 16)) || decide (bs > 65535)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hok, Bool.false_eq_true, reduceDIte]
    have hmul : 12 <= ch * (8 + bps) := by
      have : 1 * 12 <= ch * (8 + bps) := Int.mul_le_mul hc0 (by omega) (by omega) (by omega); omega
    have hdiv : 2 <= Int.fdiv (ch * (8 + bps) + 7) 8 := by rw [Int.fdiv_eq_ediv]; omega
    omega
  . dsimp only; unfold flac_checked_flac_encode_silent_check_typed; dsimp only; split <;> rename_i h
    . simp only [Bool.or_eq_true, decide_eq_true_eq] at h
      have hp : flac_checked_flac_encode_silent_size_typed rate ch bps bs < 0 \/
                dst_len < 0 \/ wp < 0 \/ wp > dst_len := by
        rcases h with (((h | h) | h) | h) <;> simp only [h, true_or, or_true]
      simp only [hp, reduceIte]
    . simp only [Bool.not_eq_true, Bool.or_eq_false_iff, decide_eq_false_iff_not] at h
      have hnp : Not (flac_checked_flac_encode_silent_size_typed rate ch bps bs < 0 \/
                    dst_len < 0 \/ wp < 0 \/ wp > dst_len) := by omega
      simp only [hnp, reduceIte]; split <;> rename_i h2 <;> simp only [h2, reduceIte]

/-- Universal Theorem 19: `flac-encode-silent-into` leaves `dst` completely untouched on any
    `-1` or `-12` rejection from `flac-encode-silent-check`, and preserves `aU8VecLenTyped dst`
    unconditionally. -/
theorem flac_encode_silent_error_leaves_dst_untouched_universal (rate ch bps bs wp : Int) (dst : List Int) :
    (flac_checked_flac_encode_silent_check_typed rate ch bps bs (aU8VecLenTyped dst) wp < 0 ->
      flac_checked_flac_encode_silent_into_typed rate ch bps bs dst wp = dst) /\
    aU8VecLenTyped (flac_checked_flac_encode_silent_into_typed rate ch bps bs dst wp) = aU8VecLenTyped dst := by
  constructor
  . intro hneg; unfold flac_checked_flac_encode_silent_into_typed; (try dsimp only); repeat' split
    all_goals first | with_reducible rfl | ((try simp only [lB] at *) <;> omega)
  . unfold flac_checked_flac_encode_silent_into_typed; dsimp only; split
    . rfl
    . rw [put_be16_len, zero_u8_loop_len, put_u8_len, put_be16_len, put_u8_len,
          put_u8_len, put_u8_len, put_u8_len, put_u8_len, write_streaminfo_len]

/-! ## Section 3: Concrete End-to-End Witness Theorems (Theorems 20..23) -/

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

private noncomputable def witnessDst58 : List Int :=
  sparseBuf 58 (fun _ => 170)

/-- Witness Theorem 20: canonical `flac-encode-silent-into` (`44100 Hz`, `2 ch`, `16 bps`,
    `block_size = 4096` -> `58 B`) round-trips through `flac-validate-into` with
    `FLAG-REQUIRE-FRAME` (`flags = 1`) over a `0xAA`-dirtied `meta`, returning `rc = 50 > 0`,
    exact 10-slot metadata `[50, 44100, 2, 16, 4096, 4096, 4096, 1, 42, 257]`, and
    `flac-valid? = true`. -/
theorem witness_encode_silent_roundtrip :
    let enc := flac_checked_flac_encode_silent_into_typed 44100 2 16 4096 witnessDst58 0
    let res := flac_checked_flac_validate_into_typed enc 0 58 1 16 1048575 8 65535 1000000 16 1024 dirtyMeta
    flac_checked_flac_encode_silent_check_typed 44100 2 16 4096 58 0 = 58 /\ aU8VecLenTyped enc = 58 /\
    flac_checked_flac_meta_rc_typed res = 50 /\ aI64VecRefTyped res 0 = 50 /\ aI64VecRefTyped res 1 = 44100 /\
    aI64VecRefTyped res 2 = 2 /\ aI64VecRefTyped res 3 = 16 /\ aI64VecRefTyped res 4 = 4096 /\
    aI64VecRefTyped res 5 = 4096 /\ aI64VecRefTyped res 6 = 4096 /\ aI64VecRefTyped res 7 = 1 /\
    aI64VecRefTyped res 8 = 42 /\ aI64VecRefTyped res 9 = 257 /\
    flac_checked_flac_valid_p_typed enc 0 58 1 16 1048575 8 65535 1000000 16 1024 = true := by
  rw [witnessDst58, sparseBuf_eq, dirtyMeta_eq]; decide +kernel

private def fullChainByte (i : Nat) : Int :=
  match i with
  | 0 => 102 | 1 => 76 | 2 => 97 | 3 => 67         -- "fLaC"
  | 4 => 0   | 5 => 0  | 6 => 0  | 7 => 34         -- STREAMINFO (not last, len 34)
  | 8 => 16  | 9 => 0  | 10 => 16 | 11 => 0        -- minb=4096, maxb=4096
  | 18 => 10 | 19 => 196 | 20 => 66 | 21 => 240    -- w: 44100 Hz, 2 ch, 16 bps
  | 24 => 16 | 25 => 0                             -- total_samples = 4096
  | 42 => 3  | 43 => 0 | 44 => 0 | 45 => 18        -- SEEKTABLE (not last, len 18)
  | 62 => 16 | 63 => 0                             -- seekpoint 0: frame_samples = 4096
  | 64 => 4  | 65 => 0 | 66 => 0 | 67 => 13        -- VORBIS_COMMENT (not last, len 13)
  | 72 => 1                                        -- comment_list_length = 1 (LE32)
  | 76 => 1                                        -- comment[0] length = 1 (LE32)
  | 80 => 65                                       -- comment[0] = "A"
  | 81 => 134 | 82 => 0 | 83 => 0 | 84 => 32       -- LAST PICTURE (128+6=134, len 32)
  | 88 => 3                                        -- picture_type = 3 (front cover)
  | 117 => 255 | 118 => 248 | 119 => 144 | 120 => 16 | 121 => 0 | 122 => 116 -- frame hdr + CRC-8
  | _ => 0
private noncomputable def witnessFullChainBuf : List Int :=
  sparseBuf 123 fullChainByte

/-- Witness Theorem 21: valid FLAC stream with `STREAMINFO` + `SEEKTABLE` + `VORBIS_COMMENT` +
    `PICTURE` + valid CRC-8 audio frame header (123 B) is accepted by `flac-validate-into`
    with `rc = 123 > 0`, `meta_block_count = 4`, `audio_offset = 117`, `flags_seen = 345`
    (`STREAMINFO|SEEKTABLE|VORBIS|PICTURE|FRAME`), and `flac-valid? = true`. -/
theorem witness_full_metadata_chain_and_frame_accepted :
    let res := flac_checked_flac_validate_into_typed witnessFullChainBuf 0 123 1 16 1048575 8 65535 1000000
        16 1024 dirtyMeta
    flac_checked_flac_meta_rc_typed res = 123 /\ aI64VecRefTyped res 1 = 44100 /\ aI64VecRefTyped res 2 = 2 /\
    aI64VecRefTyped res 3 = 16 /\ aI64VecRefTyped res 7 = 4 /\ aI64VecRefTyped res 8 = 117 /\
    aI64VecRefTyped res 9 = 345 /\
    flac_checked_flac_valid_p_typed witnessFullChainBuf 0 123 1 16 1048575 8 65535 1000000 16 1024 = true := by
  rw [witnessFullChainBuf, sparseBuf_eq, dirtyMeta_eq]; decide +kernel

private def metaOnlyByte (i : Nat) : Int :=
  match i with
  | 0 => 102 | 1 => 76 | 2 => 97 | 3 => 67         -- "fLaC"
  | 4 => 0   | 5 => 0  | 6 => 0  | 7 => 34         -- STREAMINFO (not last, len 34)
  | 8 => 16  | 9 => 0  | 10 => 16 | 11 => 0        -- minb=4096, maxb=4096
  | 18 => 11 | 19 => 184 | 20 => 0 | 21 => 240     -- w: 48000 Hz, 1 ch, 16 bps
  | 42 => 129 | 43 => 0 | 44 => 0 | 45 => 4        -- LAST PADDING (128+1=129, len 4)
  | _ => 0
private noncomputable def witnessMetaOnlyBuf : List Int :=
  sparseBuf 50 metaOnlyByte

/-- Witness Theorem 22: valid `FLAG-METADATA-ONLY` (`flags = 2`) stream (`STREAMINFO` +
    `PADDING`, 50 B) is accepted with `rc = 50 > 0`, `meta_block_count = 2`, `audio_offset = 50`,
    `flags_seen = 3`, and `flac-valid? = true`, while `FLAG-REQUIRE-FRAME` (`flags = 1`) rejects
    it with `-10`. -/
theorem witness_metadata_only_stream_accepted :
    let res := flac_checked_flac_validate_into_typed witnessMetaOnlyBuf 0 50 2 16 1048575 8 65535 1000000
        16 1024 dirtyMeta
    let res_req := flac_checked_flac_validate_into_typed witnessMetaOnlyBuf 0 50 1 16 1048575 8 65535 1000000
        16 1024 dirtyMeta
    flac_checked_flac_meta_rc_typed res = 50 /\ aI64VecRefTyped res 1 = 48000 /\ aI64VecRefTyped res 2 = 1 /\
    aI64VecRefTyped res 3 = 16 /\ aI64VecRefTyped res 7 = 2 /\ aI64VecRefTyped res 8 = 50 /\
    aI64VecRefTyped res 9 = 3 /\
    flac_checked_flac_valid_p_typed witnessMetaOnlyBuf 0 50 2 16 1048575 8 65535 1000000 16 1024 = true /\
    flac_checked_flac_meta_rc_typed res_req = -10 := by
  rw [witnessMetaOnlyBuf, sparseBuf_eq, dirtyMeta_eq]; decide +kernel

private noncomputable def witnessCheckVec123456789 : List Int :=
  sparseBuf 9 (fun i => 49 + (i : Int))

/-- Witness Theorem 23: exact RFC 9639 CRC-8 (`poly 0x07`, init `0`) and CRC-16 (`poly 0x8005`,
    init `0`) check vector match on ASCII `"123456789"` (`0xF4 = 244` and `0xFEE8 = 65256`). -/
theorem witness_rfc9639_crc8_crc16_check_vectors : flac_checked_flac_crc8_typed witnessCheckVec123456789 0 9 = 244 /\
    flac_checked_flac_crc16_typed witnessCheckVec123456789 0 9 = 65256 := by
  rw [witnessCheckVec123456789, sparseBuf_eq]; decide +kernel

end FlacCheckedProof

#print axioms FlacCheckedProof.flac_flags_and_bounds_exact_universal
#print axioms FlacCheckedProof.flac_meta_undersized_and_reuse_hygiene_universal
#print axioms FlacCheckedProof.flac_magic_and_truncation_universal
#print axioms FlacCheckedProof.flac_streaminfo_mandatory_and_duplicate_universal
#print axioms FlacCheckedProof.flac_streaminfo_bounds_universal
#print axioms FlacCheckedProof.flac_meta_block_framing_and_dos_universal
#print axioms FlacCheckedProof.flac_seektable_validation_universal
#print axioms FlacCheckedProof.flac_vorbis_comment_validation_universal
#print axioms FlacCheckedProof.flac_picture_validation_universal
#print axioms FlacCheckedProof.flac_cuesheet_application_and_metadata_only_universal
#print axioms FlacCheckedProof.flac_utf8_coded_num_validation_universal
#print axioms FlacCheckedProof.flac_first_frame_hdr_sync_and_crc8_universal
#print axioms FlacCheckedProof.flac_crc8_step_and_range_universal
#print axioms FlacCheckedProof.flac_crc16_step_and_range_universal
#print axioms FlacCheckedProof.flac_validate_into_bad_args_and_flags_universal
#print axioms FlacCheckedProof.flac_validate_into_error_hygiene_universal
#print axioms FlacCheckedProof.flac_valid_iff_rc_pos_universal
#print axioms FlacCheckedProof.flac_encode_silent_size_and_check_universal
#print axioms FlacCheckedProof.flac_encode_silent_error_leaves_dst_untouched_universal
#print axioms FlacCheckedProof.witness_encode_silent_roundtrip
#print axioms FlacCheckedProof.witness_full_metadata_chain_and_frame_accepted
#print axioms FlacCheckedProof.witness_metadata_only_stream_accepted
#print axioms FlacCheckedProof.witness_rfc9639_crc8_crc16_check_vectors
