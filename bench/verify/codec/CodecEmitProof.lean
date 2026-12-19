/-
  CodecEmitProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 sorryAx)
  formal proofs for the clean-room heuristic-vs-checked-emitter verification split
  (`lib/codec_emit.aln`, extracted directly into `CodecEmitExtracted.lean`).

  Attribution: Clean-room architectural pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).

  Verified theorems (all bridged directly to the 22 extracted `_typed` production roots
  plus the 61-bit `AVal` wraparound bridge):
  1. `extracted_check_lit_span_iff` & `extracted_check_match_meta_iff`.
  2. `extracted_bytes_match_periodic_exact`: strong induction proving canonical bytewise
     periodic match copying (`copyMatchBytewise`) reproduces `src[0..pos + rem)` bit-for-bit,
     including overlapping RLE matches (`1 <= dist < rem`).
  3. `extracted_check_seq_token_preserves_prefix`.
  4. `extracted_lz4_size_exact_and_bounded`: proves `1 <= sz <= src.length + src.length / 255 + 2 <= 67107129 < 67108864`
     and exact in-bounds slice equivalence for `lz4-write-ext`, `lz4-write-lits`, `lz4-write-seq`,
     and `lz4-write-plan-loop`.
  5. `lz4_wire_roundtrip_exact` (Master Wire Theorem): proves directly on
     `codec_emit_checked_emit_lz4_u8_typed` that for EVERY `src` with `src.length <= 66844990`
     and bytes in `0..255`, and EVERY arbitrary unproved `plan` and `n_toks`,
     `lz4WireDecode (codec_emit_checked_emit_lz4_u8_typed src plan n_toks) = some src`.
  6. `extracted_lz4_write_ext_255_nonzero`: proves `[42, 42] -> [255, 0]` on nonzero buffer.
  7. `aval_check_lit_span_no_wrap`: proves 61-bit `AVal` model rejects `pos = 10, lit_len = 2^60 - 1`.
  8. `extracted_zstd_resolve_dist_rfc8878`, `extracted_zstd_resolve_dist_nonpos_zero`, &
     `extracted_zstd_atomic_step_rfc8878`: independent RFC 8878 Section 3.1.1.5 distance &
     repeat-offset transition, `blk-cap = min(win, 131072)`, trailing-literal reservation
     invariant `0 <= rem_lits' <= rem_blk' <= blk_cap`, and atomic unchanged history
     `(ZstdSeqStep -1 r1 r2 r3)` on every rejection.
  9. `extracted_bad_tokens_rejected`: concrete rejection witnesses covering every bad-token class
     and semantic mutation witness (`M1..M15`).
-/

import AlienPrelude
import CodecEmitExtracted

namespace CodecEmitProof

open AlienPrelude
open CodecEmitExtracted

set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Basic Byte & List Slice Helpers -/

def BytesInRange (src : List Int) : Prop :=
  ∀ b ∈ src, 0 ≤ b ∧ b ≤ 255

private theorem u8Wrap_of_range (b : Int) (h0 : 0 ≤ b) (h1 : b ≤ 255) :
    aU8Wrap b = b := by
  unfold aU8Wrap
  have : b % 256 = b := Int.emod_eq_of_lt h0 (by omega)
  omega

private theorem getElem_bytes_range {src : List Int} (hb : BytesInRange src)
    {i : Nat} (hi : i < src.length) : 0 ≤ src[i] ∧ src[i] ≤ 255 :=
  hb src[i] (List.getElem_mem hi)

private theorem u8Len_nat (xs : List Int) : aU8VecLenTyped xs = (xs.length : Int) := Int.ofNat_eq_natCast _
private theorem i32Len_nat (xs : List Int) : aI32VecLenTyped xs = (xs.length : Int) := Int.ofNat_eq_natCast _

private theorem u8RefTyped_eq {src : List Int} (hb : BytesInRange src)
    {i : Nat} (hi : i < src.length) :
    aU8VecRefTyped src (i : Int) = src[i] := by
  unfold aU8VecRefTyped
  have h1 : ¬ ((i : Int) < 0) := by omega
  simp only [h1, ↓reduceIte, Int.toNat_natCast, List.getElem?_eq_getElem hi, Option.getD_some]
  exact u8Wrap_of_range src[i] (getElem_bytes_range hb hi).1 (getElem_bytes_range hb hi).2

private theorem u8SetTyped_eq (xs : List Int) {i : Nat} {v : Int}
    (hv0 : 0 ≤ v) (hv1 : v ≤ 255) :
    aU8VecSetTyped xs (i : Int) v = xs.set i v := by
  unfold aU8VecSetTyped
  have h1 : ¬ ((i : Int) < 0) := by omega
  simp only [h1, ↓reduceIte, Int.toNat_natCast]
  rw [u8Wrap_of_range v hv0 hv1]

private theorem list_set_append_mid (pre suf : List Int) (x y : Int) (mid : List Int) :
    (pre ++ x :: mid ++ suf).set pre.length y = pre ++ y :: mid ++ suf := by
  induction pre with
  | nil => simp
  | cons h t ih =>
    simp only [List.cons_append, List.length_cons, List.set_cons_succ]
    exact congrArg (h :: ·) ih

private theorem list_take_succ_eq {xs : List Int} {k : Nat} (hk : k < xs.length) :
    xs.take (k + 1) = xs.take k ++ [xs[k]] := by
  rw [List.take_add_one, List.getElem?_eq_getElem hk, Option.toList_some]

private theorem take_append_drop_take {xs : List Int} {p len : Nat} (_h : p + len ≤ xs.length) :
    xs.take p ++ (xs.drop p).take len = xs.take (p + len) := by
  have h1 : xs.take (p + len) = (xs.take (p + len)).take p ++ (xs.take (p + len)).drop p :=
    (List.take_append_drop p (xs.take (p + len))).symm
  rw [h1, List.take_take, Nat.min_eq_left (by omega), List.drop_take]
  have hsub : p + len - p = len := by omega
  rw [hsub]

private theorem split_list_len (xs : List Int) (n : Nat) (h : n ≤ xs.length) :
    ∃ a b, xs = a ++ b ∧ a.length = n ∧ b.length = xs.length - n :=
  ⟨xs.take n, xs.drop n, (List.take_append_drop n xs).symm,
   List.length_take_of_le h, List.length_drop⟩

/-! ## Section 2: Core Bounds & Periodic Match-Copy Theorems -/

theorem extracted_check_lit_span_iff (n pos lit_len : Int) :
    codec_emit_check_lit_span_typed n pos lit_len = true ↔
      (0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ lit_len ∧ lit_len ≤ n - pos) := by
  simp only [codec_emit_check_lit_span_typed, Bool.and_eq_true, decide_eq_true_eq]
  omega

theorem extracted_check_match_meta_iff (n pos dist ml max_win min_match max_match : Int) :
    codec_emit_check_match_meta_typed n pos dist ml max_win min_match max_match = true ↔
      (0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 1 ≤ dist ∧ dist ≤ pos ∧ dist ≤ max_win ∧
       min_match ≤ ml ∧ ml ≤ max_match ∧ ml ≤ n - pos) := by
  simp only [codec_emit_check_match_meta_typed, Bool.and_eq_true, decide_eq_true_eq]
  omega

/-- Canonical bytewise periodic match copy (matching `lib/lz4.aln` and RFC 8878 overlapping RLE). -/
def copyMatchBytewise (out : List Int) (dist : Nat) : Nat → List Int
  | 0 => out
  | rem + 1 =>
    let b := out[out.length - dist]?.getD 0
    copyMatchBytewise (out ++ [b]) dist rem

private theorem bytes_match_at_implies_eq (src : List Int) (hb : BytesInRange src) :
    ∀ (rem : Nat) (pos dist : Nat) (_hd : 1 ≤ dist) (_hdp : dist ≤ pos) (_hbound : pos + rem ≤ src.length),
      codec_emit_bytes_match_at_p_typed src (pos : Int) (dist : Int) (rem : Int) = true →
      ∀ (k : Nat) (_hk : k < rem), src[pos + k]'(by omega) = src[pos + k - dist]'(by omega) := by
  intro rem
  induction rem with
  | zero => intro _ _ _ _ _ _ k hk; omega
  | succ r ih =>
    intro pos dist hd hdp hbound hbm k hk
    unfold codec_emit_bytes_match_at_p_typed at hbm
    have hle : ¬ (((r + 1 : Nat) : Int) ≤ 0) := by omega
    have hprev : (pos : Int) - (dist : Int) = ((pos - dist : Nat) : Int) := by omega
    have hp_lt : pos < src.length := by omega
    have hpd_lt : pos - dist < src.length := by omega
    have hcond : ((((decide ((pos : Int) ≥ 0)) && (decide ((pos : Int) < aU8VecLenTyped src))) &&
                   (decide ((pos : Int) - (dist : Int) ≥ 0))) &&
                  (decide ((pos : Int) - (dist : Int) < aU8VecLenTyped src))) = true := by
      rw [hprev]
      simp only [aU8VecLenTyped, Bool.and_eq_true]
      exact ⟨⟨⟨decide_eq_true (by omega), decide_eq_true (Int.ofNat_lt.mpr hp_lt)⟩,
              decide_eq_true (by omega)⟩, decide_eq_true (Int.ofNat_lt.mpr hpd_lt)⟩
    simp only [hle, ↓reduceDIte, hcond] at hbm
    rw [hprev, u8RefTyped_eq hb hp_lt, u8RefTyped_eq hb hpd_lt] at hbm
    split at hbm
    · rename_i heq
      cases k with
      | zero => simpa using heq
      | succ k' =>
        have hbm' : codec_emit_bytes_match_at_p_typed src ((pos + 1 : Nat) : Int) (dist : Int) (r : Int) = true := by
          have e1 : (pos : Int) + 1 = ((pos + 1 : Nat) : Int) := by omega
          have e2 : ((r + 1 : Nat) : Int) - 1 = (r : Int) := by omega
          simpa only [e1, e2] using hbm
        have hrec := ih (pos + 1) dist hd (by omega) (by omega) hbm' k' (by omega)
        have ha : pos + 1 + k' = pos + (k' + 1) := by omega
        have hb' : pos + 1 + k' - dist = pos + (k' + 1) - dist := by omega
        simpa [ha, hb'] using hrec
    · cases hbm

private theorem copyMatchBytewise_exact (src : List Int) (dist : Nat) :
    ∀ (rem : Nat) (pos : Nat) (_hd : 1 ≤ dist) (_hdp : dist ≤ pos) (_hbound : pos + rem ≤ src.length),
      (∀ (k : Nat) (_hk : k < rem), src[pos + k]'(by omega) = src[pos + k - dist]'(by omega)) →
      copyMatchBytewise (src.take pos) dist rem = src.take (pos + rem) := by
  intro rem
  induction rem with
  | zero => intro pos _ _ _ _; simp [copyMatchBytewise]
  | succ r ih =>
    intro pos hd hdp hbound hper
    unfold copyMatchBytewise
    have hlen : (src.take pos).length = pos := List.length_take_of_le (by omega)
    have hpd_len : pos - dist < (src.take pos).length := by omega
    have hget : (src.take pos)[(src.take pos).length - dist]?.getD 0 = src[pos - dist]'(by omega) := by
      rw [hlen, List.getElem?_eq_getElem hpd_len, Option.getD_some, List.getElem_take]
    rw [hget]
    have h0 := hper 0 (by omega)
    simp only [Nat.add_zero] at h0
    dsimp only
    rw [← h0, ← list_take_succ_eq (by omega)]
    have hrec := ih (pos + 1) hd (by omega) (by omega) (by
      intro k hk
      have h1 := hper (k + 1) (by omega)
      have ha : pos + 1 + k = pos + (k + 1) := by omega
      have hb' : pos + 1 + k - dist = pos + (k + 1) - dist := by omega
      simpa [ha, hb'] using h1)
    have hadd : pos + 1 + r = pos + (r + 1) := by omega
    simpa [hadd] using hrec

theorem extracted_bytes_match_periodic_exact (src : List Int) (hb : BytesInRange src)
    (pos dist rem : Nat) (hd : 1 ≤ dist) (hdp : dist ≤ pos) (hbound : pos + rem ≤ src.length)
    (hbm : codec_emit_bytes_match_at_p_typed src (pos : Int) (dist : Int) (rem : Int) = true) :
    copyMatchBytewise (src.take pos) dist rem = src.take (pos + rem) :=
  copyMatchBytewise_exact src dist rem pos hd hdp hbound
    (bytes_match_at_implies_eq src hb rem pos dist hd hdp hbound hbm)

theorem extracted_check_seq_token_preserves_prefix (src : List Int) (hb : BytesInRange src)
    (pos ll dist ml max_win min_match max_match : Int)
    (hres : codec_emit_check_seq_token_typed src pos ll dist ml max_win min_match max_match ≥ 0) :
    0 ≤ pos ∧ 0 ≤ ll ∧ 0 ≤ ml ∧ pos + ll + ml ≤ src.length ∧
    codec_emit_check_seq_token_typed src pos ll dist ml max_win min_match max_match = pos + ll + ml ∧
    (ml = 0 → dist = 0) ∧
    (ml > 0 → 1 ≤ dist ∧ dist ≤ pos + ll ∧ dist ≤ max_win ∧ min_match ≤ ml ∧ ml ≤ max_match ∧
      copyMatchBytewise (src.take (pos + ll).toNat) dist.toNat ml.toNat =
        src.take (pos + ll + ml).toNat) := by
  unfold codec_emit_check_seq_token_typed aU8VecLenTyped at hres ⊢
  rw [Int.ofNat_eq_natCast] at hres ⊢
  dsimp only at hres ⊢
  by_cases hlit : codec_emit_check_lit_span_typed (src.length : Int) pos ll = true
  · have hlit_f : (!codec_emit_check_lit_span_typed (src.length : Int) pos ll) = false := by
      rw [hlit]; rfl
    simp only [hlit_f, Bool.false_eq_true, ↓reduceDIte] at hres
    have ⟨_, hp0, _, hll0, hll_hi⟩ := (extracted_check_lit_span_iff _ _ _).mp hlit
    by_cases hml0 : ml = 0
    · simp only [hml0, ↓reduceDIte] at hres
      by_cases hd0 : dist = 0
      · refine ⟨hp0, hll0, by omega, by omega, ?_, fun _ => hd0, fun h => by omega⟩
        simp only [hlit_f, Bool.false_eq_true, hml0, hd0, ↓reduceDIte]; omega
      · simp only [hd0, ↓reduceDIte] at hres; omega
    · simp only [hml0, ↓reduceDIte] at hres
      by_cases hmeta : codec_emit_check_match_meta_typed (src.length : Int) (pos + ll) dist ml max_win min_match max_match = true
      · simp only [hmeta, ↓reduceDIte] at hres
        have ⟨_, _, _, hd1, hdp, hdw, hmin, hmax, hml_hi⟩ :=
          (extracted_check_match_meta_iff _ _ _ _ _ _ _).mp hmeta
        by_cases hml_ge0 : ml ≥ 0
        · simp only [hml_ge0, ↓reduceDIte] at hres
          by_cases hbm : codec_emit_bytes_match_at_p_typed src (pos + ll) dist ml = true
          · refine ⟨hp0, hll0, by omega, by omega, ?_, fun h => by omega, ?_⟩
            · simp only [hlit_f, Bool.false_eq_true, hml0, hmeta, hml_ge0, hbm, ↓reduceDIte]
            · intro _
              refine ⟨hd1, hdp, hdw, hmin, hmax, ?_⟩
              have hbm' : codec_emit_bytes_match_at_p_typed src ((pos + ll).toNat : Int)
                  (dist.toNat : Int) (ml.toNat : Int) = true := by
                have e1 : ((pos + ll).toNat : Int) = pos + ll := by omega
                have e2 : (dist.toNat : Int) = dist := by omega
                have e3 : (ml.toNat : Int) = ml := by omega
                simpa only [e1, e2, e3] using hbm
              have hcopy := extracted_bytes_match_periodic_exact src hb
                (pos + ll).toNat dist.toNat ml.toNat (by omega) (by omega) (by omega) hbm'
              have e4 : (pos + ll).toNat + ml.toNat = (pos + ll + ml).toNat := by omega
              simpa [e4] using hcopy
          · have hbm_f : codec_emit_bytes_match_at_p_typed src (pos + ll) dist ml = false :=
              Bool.eq_false_iff.mpr hbm
            simp only [hbm_f, Bool.false_eq_true, ↓reduceDIte] at hres; omega
        · simp only [hml_ge0, Bool.false_eq_true, ↓reduceDIte] at hres; omega
      · simp only [hmeta, Bool.false_eq_true, ↓reduceDIte] at hres; omega
  · have hlit_t : (!codec_emit_check_lit_span_typed (src.length : Int) pos ll) = true := by
      cases h : codec_emit_check_lit_span_typed (src.length : Int) pos ll <;> simp_all
    simp only [hlit_t, ↓reduceDIte] at hres; omega

/-! ## Section 3: Exact LZ4 Wire Encoder Model & In-Bounds Slice Equivalence -/

def lz4ExtList (rem : Nat) : List Int :=
  if rem < 255 then [(rem : Int)] else 255 :: lz4ExtList (rem - 255)
termination_by rem

private theorem lz4ExtList_ext_bytes_pos (rem : Nat) :
    codec_emit_lz4_ext_bytes_typed (rem : Int) ≥ 1 := by
  unfold codec_emit_lz4_ext_bytes_typed
  have h1 : ¬ ((rem : Int) < 0) := by omega
  simp only [h1, ↓reduceDIte, Int.fdiv_eq_ediv]; omega

private theorem lz4ExtList_len (rem : Nat) :
    (lz4ExtList rem).length = (codec_emit_lz4_ext_bytes_typed (rem : Int)).toNat := by
  induction rem using Nat.strongRecOn with
  | ind r ih =>
    unfold lz4ExtList codec_emit_lz4_ext_bytes_typed
    have hge : ¬ ((r : Int) < 0) := by omega
    simp only [hge, ↓reduceDIte]
    split
    · rename_i hlt
      have : Int.fdiv (r : Int) 255 = 0 := by rw [Int.fdiv_eq_ediv]; omega
      simp [this]
    · rename_i hge255
      have ih' := ih (r - 255) (by omega)
      simp only [List.length_cons, ih']
      unfold codec_emit_lz4_ext_bytes_typed
      have hge' : ¬ (((r - 255 : Nat) : Int) < 0) := by omega
      simp only [hge', ↓reduceDIte]
      have hdiv : Int.fdiv (r : Int) 255 = Int.fdiv ((r - 255 : Nat) : Int) 255 + 1 := by
        rw [Int.fdiv_eq_ediv, Int.fdiv_eq_ediv]; omega
      have hnn : 0 ≤ Int.fdiv ((r - 255 : Nat) : Int) 255 := by rw [Int.fdiv_eq_ediv]; omega
      omega

private theorem write_ext_slice (rem : Nat) :
    ∀ (pre mid suf : List Int),
      mid.length = (lz4ExtList rem).length →
      codec_emit_lz4_write_ext_typed (pre ++ mid ++ suf) (pre.length : Int) (rem : Int) =
        pre ++ lz4ExtList rem ++ suf := by
  induction rem using Nat.strongRecOn with
  | ind r ih =>
    intro pre mid suf hlen
    unfold codec_emit_lz4_write_ext_typed
    rw [lz4ExtList] at hlen ⊢
    by_cases hlt : r < 255
    · have hlt' : (r : Int) < 255 := by omega
      simp only [hlt, ↓reduceIte, hlt', ↓reduceDIte] at hlen ⊢
      cases mid with
      | nil => simp at hlen
      | cons x rest =>
        simp only [List.length_cons, List.length_nil] at hlen
        have hrest : rest = [] := List.eq_nil_of_length_eq_zero (by omega)
        subst hrest
        have hcond : (decide ((pre.length : Int) ≥ 0) &&
                      decide ((pre.length : Int) < aU8VecLenTyped (pre ++ [x] ++ suf))) = true := by
          simp only [aU8VecLenTyped, Bool.and_eq_true]
          exact ⟨decide_eq_true (by omega), decide_eq_true (Int.ofNat_lt.mpr (by simp))⟩
        simp only [hcond, ↓reduceDIte]
        rw [u8SetTyped_eq _ (by omega) (by omega)]
        rw [list_set_append_mid]
    · have hlt' : ¬ ((r : Int) < 255) := by omega
      simp only [hlt, ↓reduceIte, hlt', ↓reduceDIte] at hlen ⊢
      cases mid with
      | nil => simp at hlen
      | cons x rest =>
        simp only [List.length_cons] at hlen
        have hcond : (decide ((pre.length : Int) ≥ 0) &&
                      decide ((pre.length : Int) < aU8VecLenTyped (pre ++ x :: rest ++ suf))) = true := by
          simp only [aU8VecLenTyped, Bool.and_eq_true]
          exact ⟨decide_eq_true (by omega), decide_eq_true (Int.ofNat_lt.mpr (by simp))⟩
        simp only [hcond, ↓reduceDIte]
        rw [u8SetTyped_eq _ (by omega) (by omega), list_set_append_mid]
        have hre : pre ++ 255 :: rest ++ suf = (pre ++ [255]) ++ rest ++ suf := by simp [List.append_assoc]
        rw [hre]
        have hp1 : (pre.length : Int) + 1 = ((pre ++ [255]).length : Int) := by simp
        have hr1 : (r : Int) - 255 = ((r - 255 : Nat) : Int) := by omega
        have hrec := ih (r - 255) (by omega) (pre ++ [255]) rest suf (by omega)
        have hrec' : codec_emit_lz4_write_ext_typed ((pre ++ [255]) ++ rest ++ suf) ((pre.length : Int) + 1) ((r : Int) - 255) =
                     (pre ++ [255]) ++ lz4ExtList (r - 255) ++ suf := by
          simpa only [hp1, hr1] using hrec
        rw [hrec']
        simp [List.append_assoc]

private theorem write_lits_slice (src : List Int) (hb : BytesInRange src) :
    ∀ (rem pos : Nat) (pre mid suf : List Int),
      pos + rem ≤ src.length → mid.length = rem →
      codec_emit_lz4_write_lits_typed (pre ++ mid ++ suf) (pre.length : Int) src (pos : Int) (rem : Int) =
        pre ++ (src.drop pos).take rem ++ suf := by
  intro rem
  induction rem with
  | zero =>
    intro pos pre mid suf _ hlen
    have hm : mid = [] := List.eq_nil_of_length_eq_zero hlen
    subst hm
    unfold codec_emit_lz4_write_lits_typed
    simp
  | succ r ih =>
    intro pos pre mid suf hbound hlen
    cases mid with
    | nil => simp at hlen
    | cons x rest =>
      unfold codec_emit_lz4_write_lits_typed
      have hle : ¬ (((r + 1 : Nat) : Int) ≤ 0) := by omega
      have hcond : ((((decide ((pos : Int) ≥ 0)) && (decide ((pos : Int) < aU8VecLenTyped src))) &&
                     (decide ((pre.length : Int) ≥ 0))) &&
                    (decide ((pre.length : Int) < aU8VecLenTyped (pre ++ x :: rest ++ suf)))) = true := by
        simp only [u8Len_nat, Bool.and_eq_true, decide_eq_true_eq, List.length_append, List.length_cons]; omega
      simp only [hle, ↓reduceDIte, hcond]
      rw [u8RefTyped_eq hb (by omega)]
      have hbr := getElem_bytes_range hb (i := pos) (by omega)
      have hbr_b : (decide (src[pos] ≥ 0) && decide (src[pos] ≤ 255)) = true := by
        simp only [Bool.and_eq_true]
        exact ⟨decide_eq_true hbr.1, decide_eq_true hbr.2⟩
      simp only [hbr_b, ↓reduceDIte]
      rw [u8SetTyped_eq _ hbr.1 hbr.2, list_set_append_mid]
      have hre : pre ++ src[pos] :: rest ++ suf = (pre ++ [src[pos]]) ++ rest ++ suf := by simp [List.append_assoc]
      rw [hre]
      have hp1 : (pre.length : Int) + 1 = ((pre ++ [src[pos]]).length : Int) := by simp
      have hpos1 : (pos : Int) + 1 = ((pos + 1 : Nat) : Int) := by omega
      have hr1 : ((r + 1 : Nat) : Int) - 1 = (r : Int) := by omega
      have hrec := ih (pos + 1) (pre ++ [src[pos]]) rest suf (by omega) (by simp only [List.length_cons] at hlen; omega)
      have hrec' : codec_emit_lz4_write_lits_typed ((pre ++ [src[pos]]) ++ rest ++ suf)
                     ((pre.length : Int) + 1) src ((pos : Int) + 1) (((r + 1 : Nat) : Int) - 1) =
                   (pre ++ [src[pos]]) ++ (src.drop (pos + 1)).take r ++ suf := by
        simpa only [hp1, hpos1, hr1] using hrec
      rw [hrec']
      have hdrop : (src.drop pos).take (r + 1) = src[pos] :: (src.drop (pos + 1)).take r := by
        rw [List.drop_eq_getElem_cons (by omega), List.take_succ_cons]
      rw [hdrop]; simp [List.append_assoc]

/-- Pure byte-list encoding of one LZ4 sequence `(ll, dist, ml)`. -/
def lz4SeqBytes (src : List Int) (pos ll dist ml : Nat) : List Int :=
  let ll_nib := if ll < 15 then ll else 15
  let ml_adj := if ml = 0 then 0 else ml - 4
  let ml_nib := if ml = 0 then 0 else if ml_adj < 15 then ml_adj else 15
  let tok : Int := ((ll_nib * 16 + ml_nib : Nat) : Int)
  let ll_ext := if ll ≥ 15 then lz4ExtList (ll - 15) else []
  let lits := (src.drop pos).take ll
  let mtail :=
    if ml = 0 then []
    else
      let lo : Int := ((dist % 256 : Nat) : Int)
      let hi : Int := ((dist / 256 : Nat) : Int)
      let ml_ext := if ml_adj ≥ 15 then lz4ExtList (ml_adj - 15) else []
      lo :: hi :: ml_ext
  tok :: (ll_ext ++ lits ++ mtail)

private theorem lz4SeqBytes_len (src : List Int) (pos ll dist ml : Nat)
    (hbound : pos + ll ≤ src.length) (hml : ml = 0 ∨ ml ≥ 4) :
    (lz4SeqBytes src pos ll dist ml).length =
      (codec_emit_lz4_seq_size_typed (ll : Int) (ml : Int)).toNat := by
  unfold lz4SeqBytes codec_emit_lz4_seq_size_typed
  have hlits : ((src.drop pos).take ll).length = ll := by
    rw [List.length_take, List.length_drop]; omega
  by_cases hll15 : ll ≥ 15 <;> by_cases hml0 : ml = 0
  · subst hml0
    have h1 : (ll : Int) ≥ 15 := by omega
    have h2 : (ll : Int) - 15 = ((ll - 15 : Nat) : Int) := by omega
    simp only [hll15, ↓reduceIte, ↓reduceDIte, Int.natCast_zero, h1, h2, List.length_cons, List.length_append, List.length_nil, hlits, lz4ExtList_len]
    have hp := lz4ExtList_ext_bytes_pos (ll - 15); omega
  · have hml4 : ml ≥ 4 := by omega
    have h1 : (ll : Int) ≥ 15 := by omega
    have h2 : (ll : Int) - 15 = ((ll - 15 : Nat) : Int) := by omega
    have h3 : ¬ ((ml : Int) = 0) := by omega
    have h4 : (ml : Int) - 4 = ((ml - 4 : Nat) : Int) := by omega
    by_cases hm15 : ml - 4 ≥ 15
    · have h5 : ((ml - 4 : Nat) : Int) ≥ 15 := by omega
      have h6 : ((ml - 4 : Nat) : Int) - 15 = ((ml - 4 - 15 : Nat) : Int) := by omega
      simp only [hll15, hml0, hm15, ↓reduceIte, ↓reduceDIte, h1, h2, h3, h4, h5, h6,
                 List.length_cons, List.length_append, hlits, lz4ExtList_len]
      have hp1 := lz4ExtList_ext_bytes_pos (ll - 15)
      have hp2 := lz4ExtList_ext_bytes_pos (ml - 4 - 15); omega
    · have h5 : ¬ (((ml - 4 : Nat) : Int) ≥ 15) := by omega
      simp only [hll15, hml0, hm15, ↓reduceIte, ↓reduceDIte, h1, h2, h3, h4, h5,
                 List.length_cons, List.length_append, List.length_nil, hlits, lz4ExtList_len]
      have hp1 := lz4ExtList_ext_bytes_pos (ll - 15); omega
  · subst hml0
    have h1 : ¬ ((ll : Int) ≥ 15) := by omega
    simp only [hll15, ↓reduceIte, ↓reduceDIte, Int.natCast_zero, h1, List.length_cons, List.length_append, List.length_nil, hlits]; omega
  · have hml4 : ml ≥ 4 := by omega
    have h1 : ¬ ((ll : Int) ≥ 15) := by omega
    have h3 : ¬ ((ml : Int) = 0) := by omega
    have h4 : (ml : Int) - 4 = ((ml - 4 : Nat) : Int) := by omega
    by_cases hm15 : ml - 4 ≥ 15
    · have h5 : ((ml - 4 : Nat) : Int) ≥ 15 := by omega
      have h6 : ((ml - 4 : Nat) : Int) - 15 = ((ml - 4 - 15 : Nat) : Int) := by omega
      simp only [hll15, hml0, hm15, ↓reduceIte, ↓reduceDIte, h1, h3, h4, h5, h6,
                 List.length_cons, List.length_append, List.length_nil, hlits, lz4ExtList_len]
      have hp2 := lz4ExtList_ext_bytes_pos (ml - 4 - 15); omega
    · have h5 : ¬ (((ml - 4 : Nat) : Int) ≥ 15) := by omega
      simp only [hll15, hml0, hm15, ↓reduceIte, ↓reduceDIte, h1, h3, h4, h5,
                 List.length_cons, List.length_append, List.length_nil, hlits]; omega

private theorem write_seq_slice (src : List Int) (hb : BytesInRange src)
    (pos ll dist ml : Nat) (hbound : pos + ll ≤ src.length)
    (hml : ml = 0 ∨ (ml ≥ 4 ∧ 1 ≤ dist ∧ dist ≤ 65535))
    (pre mid suf : List Int) (hlen : mid.length = (lz4SeqBytes src pos ll dist ml).length) :
    codec_emit_lz4_write_seq_typed (pre ++ mid ++ suf) (pre.length : Int)
      src (pos : Int) (ll : Int) (dist : Int) (ml : Int) =
      pre ++ lz4SeqBytes src pos ll dist ml ++ suf := by
  unfold codec_emit_lz4_write_seq_typed
  unfold lz4SeqBytes at hlen ⊢
  simp only [dite_eq_ite] at ⊢
  dsimp only at hlen ⊢
  cases mid with
  | nil => simp at hlen
  | cons tok0 mid1 =>
    simp only [List.length_cons] at hlen
    have hll_nib : (if (ll : Int) < 15 then (ll : Int) else 15) =
                   ((if ll < 15 then ll else 15 : Nat) : Int) := by split <;> split <;> omega
    have hml_adj : (if (ml : Int) = 0 then (0 : Int) else (ml : Int) - 4) =
                   ((if ml = 0 then 0 else ml - 4 : Nat) : Int) := by
      rcases hml with rfl | ⟨h4, _, _⟩
      · simp
      · have hne : ml ≠ 0 := by omega
        have hne' : (ml : Int) ≠ 0 := by omega
        simp [hne, hne']; omega
    have hml_nib : (if (ml : Int) = 0 then (0 : Int) else
                    if (if (ml : Int) = 0 then 0 else (ml : Int) - 4) < 15
                    then (if (ml : Int) = 0 then 0 else (ml : Int) - 4) else 15) =
                   ((if ml = 0 then 0 else if (if ml = 0 then 0 else ml - 4) < 15
                     then (if ml = 0 then 0 else ml - 4) else 15 : Nat) : Int) := by
      rw [hml_adj]
      rcases hml with rfl | ⟨h4, _, _⟩
      · simp
      · have hne : ml ≠ 0 := by omega
        have hne' : (ml : Int) ≠ 0 := by omega
        simp only [hne, hne', ↓reduceIte]
        split <;> split <;> omega
    let ll_nib_n := if ll < 15 then ll else 15
    let ml_adj_n := if ml = 0 then 0 else ml - 4
    let ml_nib_n := if ml = 0 then 0 else if ml_adj_n < 15 then ml_adj_n else 15
    let tok_i : Int := ((ll_nib_n * 16 + ml_nib_n : Nat) : Int)
    have htok_eq : (if (ll : Int) < 15 then (ll : Int) else 15) * 16 +
                   (if (ml : Int) = 0 then (0 : Int) else
                    if (if (ml : Int) = 0 then 0 else (ml : Int) - 4) < 15
                    then (if (ml : Int) = 0 then 0 else (ml : Int) - 4) else 15) = tok_i := by
      rw [hll_nib, hml_nib]; show (ll_nib_n : Int) * 16 + (ml_nib_n : Int) = _; omega
    have htok_rng : 0 ≤ tok_i ∧ tok_i ≤ 255 := by
      have : ll_nib_n ≤ 15 := by dsimp [ll_nib_n]; split <;> omega
      have : ml_nib_n ≤ 15 := by dsimp [ml_nib_n]; split <;> (try split) <;> omega
      omega
    rw [htok_eq]
    have hcond_tok : ((((decide ((pre.length : Int) ≥ 0)) &&
                        (decide ((pre.length : Int) < aU8VecLenTyped (pre ++ tok0 :: mid1 ++ suf)))) &&
                       (decide (tok_i ≥ 0))) && (decide (tok_i ≤ 255))) = true := by
      simp only [u8Len_nat, Bool.and_eq_true, decide_eq_true_eq, List.length_append, List.length_cons]; omega
    simp only [hcond_tok, ↓reduceDIte]
    rw [u8SetTyped_eq _ htok_rng.1 htok_rng.2, list_set_append_mid]
    have hre1 : pre ++ tok_i :: mid1 ++ suf = (pre ++ [tok_i]) ++ mid1 ++ suf := by simp [List.append_assoc]
    rw [hre1]
    let pre1 := pre ++ [tok_i]
    have hwp1 : (pre.length : Int) + 1 = (pre1.length : Int) := by simp [pre1]
    rw [hwp1]
    let lext := if ll ≥ 15 then lz4ExtList (ll - 15) else []
    let lits := (src.drop pos).take ll
    let mtail := if ml = 0 then [] else
                   ((dist % 256 : Nat) : Int) :: ((dist / 256 : Nat) : Int) ::
                     (if ml_adj_n ≥ 15 then lz4ExtList (ml_adj_n - 15) else [])
    have hmid1_len : mid1.length = lext.length + lits.length + mtail.length := by
      dsimp only [lext, lits, mtail, ml_adj_n]
      simp only [List.length_append] at hlen; omega
    obtain ⟨m_lext, r1, hsp1, hle_len, hr1_len⟩ := split_list_len mid1 lext.length (by omega)
    obtain ⟨m_lits, m_tail, hsp2, hli_len, hmt_len⟩ := split_list_len r1 lits.length (by omega)
    have hmid1_eq : mid1 = m_lext ++ (m_lits ++ m_tail) := by rw [hsp1, hsp2]
    rw [hmid1_eq]
    -- Step 2: literal length extension + Step 3: literals
    by_cases hll15 : ll ≥ 15
    · have h1 : (ll : Int) ≥ 15 := by omega
      have h2 : (ll : Int) - 15 = ((ll - 15 : Nat) : Int) := by omega
      simp only [h1, ↓reduceDIte, ↓reduceIte]
      have heq_re : pre1 ++ (m_lext ++ (m_lits ++ m_tail)) ++ suf =
                    pre1 ++ m_lext ++ (m_lits ++ m_tail ++ suf) := by simp [List.append_assoc]
      rw [heq_re]
      have hw_ext := write_ext_slice (ll - 15) pre1 m_lext (m_lits ++ m_tail ++ suf)
        (by dsimp only [lext] at hle_len; simp only [hll15, ↓reduceIte] at hle_len; exact hle_len)
      have hw_ext' : codec_emit_lz4_write_ext_typed (pre1 ++ m_lext ++ (m_lits ++ m_tail ++ suf))
                       (pre1.length : Int) ((ll : Int) - 15) (by omega) =
                     pre1 ++ lz4ExtList (ll - 15) ++ (m_lits ++ m_tail ++ suf) := by
        simpa only [h2] using hw_ext
      rw [hw_ext']
      have hwp2 : (pre1.length : Int) + codec_emit_lz4_ext_bytes_typed ((ll : Int) - 15) =
                  ((pre1 ++ lext).length : Int) := by
        dsimp only [lext]
        simp only [hll15, ↓reduceIte, h2, List.length_append, lz4ExtList_len]
        have hp := lz4ExtList_ext_bytes_pos (ll - 15); omega
      have hre2 : pre1 ++ lz4ExtList (ll - 15) ++ (m_lits ++ m_tail ++ suf) =
                  (pre1 ++ lext) ++ m_lits ++ (m_tail ++ suf) := by
        simp [lext, hll15, List.append_assoc]
      rw [hre2, hwp2]
      let pre2 := pre1 ++ lext
      have hll_ge0 : (ll : Int) ≥ 0 := by omega
      simp only [hll_ge0, ↓reduceDIte]
      have hli_len' : m_lits.length = ll := by
        rw [hli_len]; simp only [lits, List.length_take, List.length_drop]; omega
      rw [write_lits_slice src hb ll pos pre2 m_lits (m_tail ++ suf) hbound hli_len']
      have hwp3 : (pre2.length : Int) + (ll : Int) = ((pre2 ++ lits).length : Int) := by
        have : lits.length = ll := by simp only [lits, List.length_take, List.length_drop]; omega
        simp [this]
      have hre3 : pre2 ++ (src.drop pos).take ll ++ (m_tail ++ suf) = (pre2 ++ lits) ++ m_tail ++ suf := by
        simp [lits, List.append_assoc]
      rw [hre3, hwp3]
      let pre3 := pre2 ++ lits
      have hm_len : m_tail.length = mtail.length := by omega
      rcases hml with rfl | ⟨hml4, hd1, hd_hi⟩
      · have hm0 : m_tail = [] := by dsimp only [mtail] at hm_len; simp at hm_len; exact hm_len
        simp [pre3, pre2, pre1, tok_i, ll_nib_n, ml_nib_n, ml_adj_n, lext, lits, mtail, hm0, hll15, Int.natCast_zero, List.append_assoc]
      · have hml_ne : ¬ ((ml : Int) = 0) := by omega
        have hml_ne_n : ml ≠ 0 := by omega
        simp only [hml_ne, ↓reduceIte]
        have hmt_len' : m_tail.length = 2 + (if ml_adj_n ≥ 15 then (lz4ExtList (ml_adj_n - 15)).length else 0) := by
          dsimp only [mtail] at hm_len
          simp only [hml_ne_n, ↓reduceIte, List.length_cons] at hm_len
          by_cases hm : ml_adj_n ≥ 15 <;> simp [hm] at hm_len ⊢ <;> omega
        cases m_tail with
        | nil => simp only [List.length_nil] at hmt_len'; omega
        | cons lo0 r2 =>
          cases r2 with
          | nil => simp only [List.length_cons, List.length_nil] at hmt_len'; omega
          | cons hi0 m_mext =>
            have hlo_eq : Int.fmod (dist : Int) 256 = ((dist % 256 : Nat) : Int) := by rw [Int.fmod_eq_emod]; omega
            have hhi_eq : Int.fdiv (dist : Int) 256 = ((dist / 256 : Nat) : Int) := by rw [Int.fdiv_eq_ediv]; omega
            have hlo_rng : 0 ≤ ((dist % 256 : Nat) : Int) ∧ ((dist % 256 : Nat) : Int) ≤ 255 := by omega
            have hhi_rng : 0 ≤ ((dist / 256 : Nat) : Int) ∧ ((dist / 256 : Nat) : Int) ≤ 255 := by omega
            rw [hlo_eq, hhi_eq]
            have hcond_lo : ((((decide ((pre3.length : Int) ≥ 0)) &&
                               (decide ((pre3.length : Int) < aU8VecLenTyped (pre3 ++ lo0 :: hi0 :: m_mext ++ suf)))) &&
                              (decide (((dist % 256 : Nat) : Int) ≥ 0))) && (decide (((dist % 256 : Nat) : Int) ≤ 255))) = true := by
              simp only [aU8VecLenTyped, Bool.and_eq_true]
              exact ⟨⟨⟨decide_eq_true (by omega), decide_eq_true (Int.ofNat_lt.mpr (by simp))⟩,
                      decide_eq_true hlo_rng.1⟩, decide_eq_true hlo_rng.2⟩
            rw [show ((((decide (((pre2 ++ lits).length : Int) ≥ 0)) &&
                       (decide (((pre2 ++ lits).length : Int) < aU8VecLenTyped ((pre2 ++ lits) ++ lo0 :: hi0 :: m_mext ++ suf)))) &&
                      (decide (((dist % 256 : Nat) : Int) ≥ 0))) && (decide (((dist % 256 : Nat) : Int) ≤ 255))) = true from hcond_lo]
            simp only [↓reduceIte]
            rw [u8SetTyped_eq _ hlo_rng.1 hlo_rng.2, list_set_append_mid]
            have hre4 : pre3 ++ ((dist % 256 : Nat) : Int) :: hi0 :: m_mext ++ suf =
                        (pre3 ++ [((dist % 256 : Nat) : Int)]) ++ hi0 :: m_mext ++ suf := by simp [List.append_assoc]
            rw [hre4]
            let pre4 := pre3 ++ [((dist % 256 : Nat) : Int)]
            have hwp4 : (pre3.length : Int) + 1 = (pre4.length : Int) := by simp [pre4]
            rw [hwp4]
            have hcond_hi : ((((decide ((pre4.length : Int) ≥ 0)) &&
                               (decide ((pre4.length : Int) < aU8VecLenTyped (pre4 ++ hi0 :: m_mext ++ suf)))) &&
                              (decide (((dist / 256 : Nat) : Int) ≥ 0))) && (decide (((dist / 256 : Nat) : Int) ≤ 255))) = true := by
              simp only [aU8VecLenTyped, Bool.and_eq_true]
              exact ⟨⟨⟨decide_eq_true (by omega), decide_eq_true (Int.ofNat_lt.mpr (by simp))⟩,
                      decide_eq_true hhi_rng.1⟩, decide_eq_true hhi_rng.2⟩
            rw [show ((((decide (((pre3 ++ [((dist % 256 : Nat) : Int)]).length : Int) ≥ 0)) &&
                       (decide (((pre3 ++ [((dist % 256 : Nat) : Int)]).length : Int) < aU8VecLenTyped ((pre3 ++ [((dist % 256 : Nat) : Int)]) ++ hi0 :: m_mext ++ suf)))) &&
                      (decide (((dist / 256 : Nat) : Int) ≥ 0))) && (decide (((dist / 256 : Nat) : Int) ≤ 255))) = true from hcond_hi]
            simp only [↓reduceIte]
            rw [u8SetTyped_eq _ hhi_rng.1 hhi_rng.2, list_set_append_mid]
            have hre5 : pre4 ++ ((dist / 256 : Nat) : Int) :: m_mext ++ suf =
                        (pre4 ++ [((dist / 256 : Nat) : Int)]) ++ m_mext ++ suf := by simp [List.append_assoc]
            rw [hre5]
            let pre5 := pre4 ++ [((dist / 256 : Nat) : Int)]
            have hwp5 : (pre4.length : Int) + 1 = (pre5.length : Int) := by simp [pre5]
            rw [hwp5]
            by_cases hm15 : ml_adj_n ≥ 15
            · have h1m : (ml : Int) - 4 ≥ 15 := by omega
              have h2m : (ml : Int) - 4 - 15 = ((ml_adj_n - 15 : Nat) : Int) := by omega
              have hm15' : ml - 4 ≥ 15 := by dsimp only [ml_adj_n] at hm15; simp only [hml_ne_n, ↓reduceIte] at hm15; exact hm15
              simp only [h1m, ↓reduceDIte]
              have hmlen : m_mext.length = (lz4ExtList (ml_adj_n - 15)).length := by
                simp only [hm15, ↓reduceIte, List.length_cons] at hmt_len'; omega
              have hwm := write_ext_slice (ml_adj_n - 15) pre5 m_mext suf hmlen
              have hwm' : codec_emit_lz4_write_ext_typed (pre5 ++ m_mext ++ suf)
                            (pre5.length : Int) ((ml : Int) - 4 - 15) (by omega) =
                          pre5 ++ lz4ExtList (ml_adj_n - 15) ++ suf := by
                simpa only [h2m] using hwm
              rw [hwm']
              simp [pre5, pre4, pre3, pre2, pre1, tok_i, ll_nib_n, ml_nib_n, ml_adj_n, lext, lits, mtail, hll15, hml_ne_n, hm15, hm15', List.append_assoc]
            · have h1m : ¬ ((ml : Int) - 4 ≥ 15) := by omega
              have hm15' : ¬ (ml - 4 ≥ 15) := by dsimp only [ml_adj_n] at hm15; simp only [hml_ne_n, ↓reduceIte] at hm15; exact hm15
              have hm0 : m_mext = [] := List.eq_nil_of_length_eq_zero (by simp only [hm15, ↓reduceIte, List.length_cons] at hmt_len'; omega)
              simp [h1m, hm0, pre5, pre4, pre3, pre2, pre1, tok_i, ll_nib_n, ml_nib_n, ml_adj_n, lext, lits, mtail, hll15, hml_ne_n, hm15, hm15', List.append_assoc]
    · have h1 : ¬ ((ll : Int) ≥ 15) := by omega
      have hle0 : m_lext = [] := List.eq_nil_of_length_eq_zero (by dsimp only [lext] at hle_len; simp only [hll15, ↓reduceIte, List.length_nil] at hle_len; exact hle_len)
      simp only [h1, ↓reduceDIte, ↓reduceIte, Int.add_zero, hle0, List.nil_append]
      have hre2 : pre1 ++ (m_lits ++ m_tail) ++ suf = pre1 ++ m_lits ++ (m_tail ++ suf) := by simp [List.append_assoc]
      rw [hre2]
      have hll_ge0 : (ll : Int) ≥ 0 := by omega
      simp only [hll_ge0, ↓reduceDIte]
      have hli_len' : m_lits.length = ll := by
        rw [hli_len]; simp only [lits, List.length_take, List.length_drop]; omega
      rw [write_lits_slice src hb ll pos pre1 m_lits (m_tail ++ suf) hbound hli_len']
      have hwp3 : (pre1.length : Int) + (ll : Int) = ((pre1 ++ lits).length : Int) := by
        have : lits.length = ll := by simp only [lits, List.length_take, List.length_drop]; omega
        simp [this]
      have hre3 : pre1 ++ (src.drop pos).take ll ++ (m_tail ++ suf) = (pre1 ++ lits) ++ m_tail ++ suf := by
        simp [lits, List.append_assoc]
      rw [hre3, hwp3]
      let pre3 := pre1 ++ lits
      have hm_len : m_tail.length = mtail.length := by omega
      rcases hml with rfl | ⟨hml4, hd1, hd_hi⟩
      · have hm0 : m_tail = [] := by dsimp only [mtail] at hm_len; simp at hm_len; exact hm_len
        simp [pre3, pre1, tok_i, ll_nib_n, ml_nib_n, ml_adj_n, lext, lits, mtail, hm0, hll15, Int.natCast_zero, List.append_assoc]
      · have hml_ne : ¬ ((ml : Int) = 0) := by omega
        have hml_ne_n : ml ≠ 0 := by omega
        simp only [hml_ne, ↓reduceIte]
        have hmt_len' : m_tail.length = 2 + (if ml_adj_n ≥ 15 then (lz4ExtList (ml_adj_n - 15)).length else 0) := by
          dsimp only [mtail] at hm_len
          simp only [hml_ne_n, ↓reduceIte, List.length_cons] at hm_len
          by_cases hm : ml_adj_n ≥ 15 <;> simp [hm] at hm_len ⊢ <;> omega
        cases m_tail with
        | nil => simp only [List.length_nil] at hmt_len'; omega
        | cons lo0 r2 =>
          cases r2 with
          | nil => simp only [List.length_cons, List.length_nil] at hmt_len'; omega
          | cons hi0 m_mext =>
            have hlo_eq : Int.fmod (dist : Int) 256 = ((dist % 256 : Nat) : Int) := by rw [Int.fmod_eq_emod]; omega
            have hhi_eq : Int.fdiv (dist : Int) 256 = ((dist / 256 : Nat) : Int) := by rw [Int.fdiv_eq_ediv]; omega
            have hlo_rng : 0 ≤ ((dist % 256 : Nat) : Int) ∧ ((dist % 256 : Nat) : Int) ≤ 255 := by omega
            have hhi_rng : 0 ≤ ((dist / 256 : Nat) : Int) ∧ ((dist / 256 : Nat) : Int) ≤ 255 := by omega
            rw [hlo_eq, hhi_eq]
            have hcond_lo : ((((decide ((pre3.length : Int) ≥ 0)) &&
                               (decide ((pre3.length : Int) < aU8VecLenTyped (pre3 ++ lo0 :: hi0 :: m_mext ++ suf)))) &&
                              (decide (((dist % 256 : Nat) : Int) ≥ 0))) && (decide (((dist % 256 : Nat) : Int) ≤ 255))) = true := by
              simp only [aU8VecLenTyped, Bool.and_eq_true]
              exact ⟨⟨⟨decide_eq_true (by omega), decide_eq_true (Int.ofNat_lt.mpr (by simp))⟩,
                      decide_eq_true hlo_rng.1⟩, decide_eq_true hlo_rng.2⟩
            rw [show ((((decide (((pre1 ++ lits).length : Int) ≥ 0)) &&
                       (decide (((pre1 ++ lits).length : Int) < aU8VecLenTyped ((pre1 ++ lits) ++ lo0 :: hi0 :: m_mext ++ suf)))) &&
                      (decide (((dist % 256 : Nat) : Int) ≥ 0))) && (decide (((dist % 256 : Nat) : Int) ≤ 255))) = true from hcond_lo]
            simp only [↓reduceIte]
            rw [u8SetTyped_eq _ hlo_rng.1 hlo_rng.2, list_set_append_mid]
            have hre4 : pre3 ++ ((dist % 256 : Nat) : Int) :: hi0 :: m_mext ++ suf =
                        (pre3 ++ [((dist % 256 : Nat) : Int)]) ++ hi0 :: m_mext ++ suf := by simp [List.append_assoc]
            rw [hre4]
            let pre4 := pre3 ++ [((dist % 256 : Nat) : Int)]
            have hwp4 : (pre3.length : Int) + 1 = (pre4.length : Int) := by simp [pre4]
            rw [hwp4]
            have hcond_hi : ((((decide ((pre4.length : Int) ≥ 0)) &&
                               (decide ((pre4.length : Int) < aU8VecLenTyped (pre4 ++ hi0 :: m_mext ++ suf)))) &&
                              (decide (((dist / 256 : Nat) : Int) ≥ 0))) && (decide (((dist / 256 : Nat) : Int) ≤ 255))) = true := by
              simp only [aU8VecLenTyped, Bool.and_eq_true]
              exact ⟨⟨⟨decide_eq_true (by omega), decide_eq_true (Int.ofNat_lt.mpr (by simp))⟩,
                      decide_eq_true hhi_rng.1⟩, decide_eq_true hhi_rng.2⟩
            rw [show ((((decide (((pre3 ++ [((dist % 256 : Nat) : Int)]).length : Int) ≥ 0)) &&
                       (decide (((pre3 ++ [((dist % 256 : Nat) : Int)]).length : Int) < aU8VecLenTyped ((pre3 ++ [((dist % 256 : Nat) : Int)]) ++ hi0 :: m_mext ++ suf)))) &&
                      (decide (((dist / 256 : Nat) : Int) ≥ 0))) && (decide (((dist / 256 : Nat) : Int) ≤ 255))) = true from hcond_hi]
            simp only [↓reduceIte]
            rw [u8SetTyped_eq _ hhi_rng.1 hhi_rng.2, list_set_append_mid]
            have hre5 : pre4 ++ ((dist / 256 : Nat) : Int) :: m_mext ++ suf =
                        (pre4 ++ [((dist / 256 : Nat) : Int)]) ++ m_mext ++ suf := by simp [List.append_assoc]
            rw [hre5]
            let pre5 := pre4 ++ [((dist / 256 : Nat) : Int)]
            have hwp5 : (pre4.length : Int) + 1 = (pre5.length : Int) := by simp [pre5]
            rw [hwp5]
            by_cases hm15 : ml_adj_n ≥ 15
            · have h1m : (ml : Int) - 4 ≥ 15 := by omega
              have h2m : (ml : Int) - 4 - 15 = ((ml_adj_n - 15 : Nat) : Int) := by omega
              have hm15' : ml - 4 ≥ 15 := by dsimp only [ml_adj_n] at hm15; simp only [hml_ne_n, ↓reduceIte] at hm15; exact hm15
              simp only [h1m, ↓reduceDIte]
              have hmlen : m_mext.length = (lz4ExtList (ml_adj_n - 15)).length := by
                simp only [hm15, ↓reduceIte, List.length_cons] at hmt_len'; omega
              have hwm := write_ext_slice (ml_adj_n - 15) pre5 m_mext suf hmlen
              have hwm' : codec_emit_lz4_write_ext_typed (pre5 ++ m_mext ++ suf)
                            (pre5.length : Int) ((ml : Int) - 4 - 15) (by omega) =
                          pre5 ++ lz4ExtList (ml_adj_n - 15) ++ suf := by
                simpa only [h2m] using hwm
              rw [hwm']
              simp [pre5, pre4, pre3, pre1, tok_i, ll_nib_n, ml_nib_n, ml_adj_n, lext, lits, mtail, hll15, hml_ne_n, hm15, hm15', List.append_assoc]
            · have h1m : ¬ ((ml : Int) - 4 ≥ 15) := by omega
              have hm15' : ¬ (ml - 4 ≥ 15) := by dsimp only [ml_adj_n] at hm15; simp only [hml_ne_n, ↓reduceIte] at hm15; exact hm15
              have hm0 : m_mext = [] := List.eq_nil_of_length_eq_zero (by simp only [hm15, ↓reduceIte, List.length_cons] at hmt_len'; omega)
              simp [h1m, hm0, pre5, pre4, pre3, pre1, tok_i, ll_nib_n, ml_nib_n, ml_adj_n, lext, lits, mtail, hll15, hml_ne_n, hm15, hm15', List.append_assoc]

/-! ## Section 4: Pure Byte-Level LZ4 Wire Decoder & Master Wire Theorem -/

/-- Read a 255-continuation LZ4 length extension starting at `wire`, returning `(added, rest)`. -/
def lz4ReadExt : List Int → Option (Nat × List Int)
  | [] => none
  | b :: rest =>
    if 0 ≤ b ∧ b ≤ 255 then
      if b < 255 then some (b.toNat, rest)
      else match lz4ReadExt rest with
        | none => none
        | some (acc, tail) => some (255 + acc, tail)
    else none

private theorem lz4ReadExt_exact (rem : Nat) (suf : List Int) :
    lz4ReadExt (lz4ExtList rem ++ suf) = some (rem, suf) := by
  induction rem using Nat.strongRecOn with
  | ind r ih =>
    rw [lz4ExtList]
    by_cases hlt : r < 255
    · simp only [hlt, ↓reduceIte, List.cons_append, List.nil_append]
      unfold lz4ReadExt
      have h1 : 0 ≤ (r : Int) ∧ (r : Int) ≤ 255 := by omega
      have h2 : (r : Int) < 255 := by omega
      simp only [h1, and_self, ↓reduceIte, h2, Int.toNat_natCast]
    · simp only [hlt, ↓reduceIte, List.cons_append]
      unfold lz4ReadExt
      have h1 : (0 : Int) ≤ 255 ∧ (255 : Int) ≤ 255 := by omega
      have h2 : ¬ ((255 : Int) < 255) := by omega
      simp only [h1, and_self, ↓reduceIte, h2, ih (r - 255) (by omega)]
      have heq : 255 + (r - 255) = r := by omega
      rw [heq]

private theorem lz4ReadExt_lt {a c : List Int} {b : Nat}
    (h : lz4ReadExt a = some (b, c)) : c.length < a.length := by
  induction a generalizing b c with
  | nil => cases h
  | cons x xs ih =>
    unfold lz4ReadExt at h
    split at h
    · split at h
      · injection h with h'; cases h'; simp
      · split at h
        · cases h
        · rename_i _ _ _ hrec
          injection h with h'; cases h'
          have := ih hrec; simp only [List.length_cons]; omega
    · cases h

/-- Pure byte-level LZ4 block wire decoder matching `lib/lz4.aln`: checks token nibbles,
    255-continuation length extensions, LE16 offset `lo + 256*hi`, `1 <= dist <= out.length`,
    periodic bytewise match copy, and final-sequence rules (`>= 5` trailing lits & `>= 12` bytes
    from last match start). -/
def lz4DecodeLoop (wire out : List Int) (lastMatchStart : Option Nat) : Option (List Int) :=
  match wire with
  | [] => none
  | tok :: r0 =>
    if ¬ (0 ≤ tok ∧ tok ≤ 255) then none
    else
      let ll0 := tok.toNat / 16
      let ml0 := tok.toNat % 16
      let llRes : Option (Nat × List Int) :=
        if ll0 < 15 then some (ll0, r0)
        else match lz4ReadExt r0 with
          | none => none
          | some (e, r1) => some (15 + e, r1)
      match hll : llRes with
      | none => none
      | some (ll, r1) =>
        if r1.length < ll then none
        else
          let out1 := out ++ r1.take ll
          let r2 := r1.drop ll
          match hr2 : r2 with
          | [] =>
            if ml0 ≠ 0 then none
            else match lastMatchStart with
              | none => some out1
              | some ms => if ll ≥ 5 ∧ out1.length - ms ≥ 12 then some out1 else none
          | lo :: hi :: r3 =>
            if ¬ (0 ≤ lo ∧ lo ≤ 255 ∧ 0 ≤ hi ∧ hi ≤ 255) then none
            else
              let dist := lo.toNat + 256 * hi.toNat
              if dist = 0 ∨ dist > out1.length then none
              else
                let mlRes : Option (Nat × List Int) :=
                  if ml0 < 15 then some (ml0 + 4, r3)
                  else match lz4ReadExt r3 with
                    | none => none
                    | some (e, r4) => some (19 + e, r4)
                match hml : mlRes with
                | none => none
                | some (ml, r4) =>
                  let out2 := copyMatchBytewise out1 dist ml
                  lz4DecodeLoop r4 out2 (some out1.length)
          | [_] => none
termination_by wire.length
decreasing_by
  all_goals simp_wf
  have hll_le : r1.length ≤ r0.length := by
    dsimp only [llRes] at hll
    split at hll
    · injection hll with he; cases he; omega
    · split at hll
      · cases hll
      · rename_i _ _ hr; injection hll with he; cases he
        have := lz4ReadExt_lt hr; omega
  have hr2_le : r2.length ≤ r1.length := by simp [r2]
  have hr3_lt : r3.length < r2.length := by rw [hr2]; simp only [List.length_cons]; omega
  have hr4_le : r4.length ≤ r3.length := by
    dsimp only [mlRes] at hml
    split at hml
    · injection hml with he; cases he; omega
    · split at hml
      · cases hml
      · rename_i _ _ hr; injection hml with he; cases he
        have := lz4ReadExt_lt hr; omega
  omega

/-- Top-level pure byte-level LZ4 block wire decoder. -/
def lz4WireDecode (wire : List Int) : Option (List Int) :=
  lz4DecodeLoop wire [] none

private theorem lz4DecodeLoop_lit_step (src out : List Int) (pos ll : Nat) (lms : Option Nat)
    (hbound : pos + ll ≤ src.length)
    (hlms : match lms with | none => True | some ms => ll ≥ 5 ∧ (out ++ (src.drop pos).take ll).length - ms ≥ 12) :
    lz4DecodeLoop (lz4SeqBytes src pos ll 0 0) out lms = some (out ++ (src.drop pos).take ll) := by
  have hseq : lz4SeqBytes src pos ll 0 0 =
              (((if ll < 15 then ll else 15) * 16 : Nat) : Int) ::
              ((if ll ≥ 15 then lz4ExtList (ll - 15) else []) ++ (src.drop pos).take ll) := by
    unfold lz4SeqBytes; simp
  rw [hseq]
  unfold lz4DecodeLoop
  have htok_rng : 0 ≤ (((if ll < 15 then ll else 15) * 16 : Nat) : Int) ∧
                  (((if ll < 15 then ll else 15) * 16 : Nat) : Int) ≤ 255 := by split <;> omega
  simp only [htok_rng, and_self, not_true_eq_false, ↓reduceIte, Int.toNat_natCast]
  have hdiv : ((if ll < 15 then ll else 15) * 16) / 16 = if ll < 15 then ll else 15 := by omega
  have hmod : ((if ll < 15 then ll else 15) * 16) % 16 = 0 := by omega
  have hll_read : (if ((if ll < 15 then ll else 15) * 16) / 16 < 15 then
                     some (((if ll < 15 then ll else 15) * 16) / 16,
                           (if ll ≥ 15 then lz4ExtList (ll - 15) else []) ++ (src.drop pos).take ll)
                   else match lz4ReadExt ((if ll ≥ 15 then lz4ExtList (ll - 15) else []) ++ (src.drop pos).take ll) with
                     | none => none
                     | some (e, r1) => some (15 + e, r1)) = some (ll, (src.drop pos).take ll) := by
    rw [hdiv]
    by_cases h15 : ll < 15
    · have hn : ¬ (ll ≥ 15) := by omega
      simp [h15, hn]
    · have hg : ll ≥ 15 := by omega
      simp only [h15, hg, ↓reduceIte, Nat.lt_irrefl, lz4ReadExt_exact]
      have hadd : 15 + (ll - 15) = ll := by omega
      rw [hadd]
  split
  · rename_i hnone; rw [hll_read] at hnone; cases hnone
  · rename_i ll' r1' hsome
    rw [hll_read] at hsome; injection hsome with hp; injection hp with hll_e hr1_e
    subst hll_e hr1_e
    have hlits_len : ((src.drop pos).take ll).length = ll := by
      rw [List.length_take, List.length_drop]; omega
    have hnlt : ¬ (((src.drop pos).take ll).length < ll) := by omega
    have htk : ((src.drop pos).take ll).take ll = (src.drop pos).take ll :=
      List.take_of_length_le (by omega)
    have hdr : ((src.drop pos).take ll).drop ll = [] := by
      rw [List.drop_eq_nil_iff]; omega
    simp only [hnlt, ↓reduceIte, htk]
    split
    · rw [hmod]; simp only [ne_eq, not_true_eq_false, ↓reduceIte]
      cases lms with
      | none => rfl
      | some ms => dsimp only at hlms; simp only [hlms.1, hlms.2, and_self, ↓reduceIte]
    · rename_i _ _ _ hcons; rw [hdr] at hcons; cases hcons
    · rename_i _ hsing; rw [hdr] at hsing; cases hsing

private theorem lz4DecodeLoop_match_step (src out rest : List Int) (pos ll dist ml : Nat) (lms : Option Nat)
    (hbound : pos + ll ≤ src.length) (hml4 : ml ≥ 4)
    (hd1 : 1 ≤ dist) (hd_hi : dist ≤ 65535) (hd_out : dist ≤ (out ++ (src.drop pos).take ll).length) :
    lz4DecodeLoop (lz4SeqBytes src pos ll dist ml ++ rest) out lms =
      lz4DecodeLoop rest (copyMatchBytewise (out ++ (src.drop pos).take ll) dist ml)
        (some (out ++ (src.drop pos).take ll).length) := by
  have hml_ne : ml ≠ 0 := by omega
  let lo_i : Int := ((dist % 256 : Nat) : Int)
  let hi_i : Int := ((dist / 256 : Nat) : Int)
  let ml_ext := if ml - 4 ≥ 15 then lz4ExtList (ml - 4 - 15) else []
  let tail := lo_i :: hi_i :: ml_ext ++ rest
  have hseq : lz4SeqBytes src pos ll dist ml ++ rest =
              (((if ll < 15 then ll else 15) * 16 + (if ml - 4 < 15 then ml - 4 else 15) : Nat) : Int) ::
              ((if ll ≥ 15 then lz4ExtList (ll - 15) else []) ++ ((src.drop pos).take ll ++ tail)) := by
    unfold lz4SeqBytes; simp [hml_ne, tail, lo_i, hi_i, ml_ext, List.append_assoc]
  rw [hseq]
  conv => lhs; unfold lz4DecodeLoop
  have htok_rng : 0 ≤ (((if ll < 15 then ll else 15) * 16 + (if ml - 4 < 15 then ml - 4 else 15) : Nat) : Int) ∧
                  (((if ll < 15 then ll else 15) * 16 + (if ml - 4 < 15 then ml - 4 else 15) : Nat) : Int) ≤ 255 := by
    split <;> split <;> omega
  simp only [htok_rng, and_self, not_true_eq_false, ↓reduceIte, Int.toNat_natCast]
  have hdiv : ((if ll < 15 then ll else 15) * 16 + (if ml - 4 < 15 then ml - 4 else 15)) / 16 =
              if ll < 15 then ll else 15 := by split <;> split <;> omega
  have hmod : ((if ll < 15 then ll else 15) * 16 + (if ml - 4 < 15 then ml - 4 else 15)) % 16 =
              if ml - 4 < 15 then ml - 4 else 15 := by split <;> split <;> omega
  have hll_read : (if ((if ll < 15 then ll else 15) * 16 + (if ml - 4 < 15 then ml - 4 else 15)) / 16 < 15 then
                     some (((if ll < 15 then ll else 15) * 16 + (if ml - 4 < 15 then ml - 4 else 15)) / 16,
                           (if ll ≥ 15 then lz4ExtList (ll - 15) else []) ++ ((src.drop pos).take ll ++ tail))
                   else match lz4ReadExt ((if ll ≥ 15 then lz4ExtList (ll - 15) else []) ++ ((src.drop pos).take ll ++ tail)) with
                     | none => none
                     | some (e, r1) => some (15 + e, r1)) = some (ll, (src.drop pos).take ll ++ tail) := by
    rw [hdiv]
    by_cases h15 : ll < 15
    · have hn : ¬ (ll ≥ 15) := by omega
      simp [h15, hn]
    · have hg : ll ≥ 15 := by omega
      simp only [h15, hg, ↓reduceIte, Nat.lt_irrefl, lz4ReadExt_exact]
      have hadd : 15 + (ll - 15) = ll := by omega
      rw [hadd]
  split
  · rename_i hnone; rw [hll_read] at hnone; cases hnone
  · rename_i ll' r1' hsome
    rw [hll_read] at hsome; injection hsome with hp; injection hp with hll_e hr1_e
    subst hll_e hr1_e
    have hlits_len : ((src.drop pos).take ll).length = ll := by
      rw [List.length_take, List.length_drop]; omega
    have hnlt : ¬ (((src.drop pos).take ll ++ tail).length < ll) := by simp [hlits_len]
    have htk : ((src.drop pos).take ll ++ tail).take ll = (src.drop pos).take ll := by
      rw [List.take_append_of_le_length (by omega), List.take_of_length_le (by omega)]
    have hdr : ((src.drop pos).take ll ++ tail).drop ll = lo_i :: hi_i :: (ml_ext ++ rest) := by
      rw [List.drop_append_of_le_length (by omega), List.drop_eq_nil_of_le (by omega), List.nil_append]; rfl
    simp only [hnlt, ↓reduceIte, htk]
    split
    · rename_i hnil; rw [hdr] at hnil; cases hnil
    · rename_i lo' hi' r3' hcons
      rw [hdr] at hcons; injection hcons with hlo_e hr2'; injection hr2' with hhi_e hr3_e
      subst hlo_e hhi_e hr3_e
      have hlohi : 0 ≤ lo_i ∧ lo_i ≤ 255 ∧ 0 ≤ hi_i ∧ hi_i ≤ 255 := by dsimp [lo_i, hi_i]; omega
      have hdist_rec : lo_i.toNat + 256 * hi_i.toNat = dist := by
        dsimp [lo_i, hi_i]; omega
      have hdist_ok : ¬ (dist = 0 ∨ dist > (out ++ (src.drop pos).take ll).length) := by omega
      have hnot_lohi : ¬ ¬ (0 ≤ lo_i ∧ lo_i ≤ 255 ∧ 0 ≤ hi_i ∧ hi_i ≤ 255) := fun h => h hlohi
      simp only [hnot_lohi, ↓reduceIte, hdist_rec, hdist_ok]
      have hml_read : (if ((if ll < 15 then ll else 15) * 16 + (if ml - 4 < 15 then ml - 4 else 15)) % 16 < 15 then
                         some (((if ll < 15 then ll else 15) * 16 + (if ml - 4 < 15 then ml - 4 else 15)) % 16 + 4, ml_ext ++ rest)
                       else match lz4ReadExt (ml_ext ++ rest) with
                         | none => none
                         | some (e, r4) => some (19 + e, r4)) = some (ml, rest) := by
        rw [hmod]
        by_cases hm15 : ml - 4 < 15
        · have hnm : ¬ (ml - 4 ≥ 15) := by omega
          simp only [hm15, ↓reduceIte, ml_ext, hnm, List.nil_append]
          have hadd : ml - 4 + 4 = ml := by omega
          rw [hadd]
        · have hgm : ml - 4 ≥ 15 := by omega
          simp only [hm15, Nat.lt_irrefl, ↓reduceIte, ml_ext, hgm, lz4ReadExt_exact]
          have hadd : 19 + (ml - 4 - 15) = ml := by omega
          rw [hadd]
      split
      · rename_i hmn; rw [hml_read] at hmn; cases hmn
      · rename_i ml' r4' hms
        rw [hml_read] at hms; injection hms with hmp; injection hmp with hml_e hr4_e
        subst hml_e hr4_e; rfl
    · rename_i _ hsing; rw [hdr] at hsing; cases hsing

private theorem lz4_lit_only_size_bounds (n : Nat) (hn : n ≤ 66844990) :
    1 ≤ codec_emit_lz4_seq_size_typed (n : Int) 0 ∧
    codec_emit_lz4_seq_size_typed (n : Int) 0 ≤ (n : Int) + (n : Int) / 255 + 2 ∧
    codec_emit_lz4_seq_size_typed (n : Int) 0 ≤ 67107129 := by
  unfold codec_emit_lz4_seq_size_typed codec_emit_lz4_ext_bytes_typed
  dsimp only
  simp only [↓reduceDIte]
  by_cases h15 : (n : Int) ≥ 15
  · have hnn : ¬ ((n : Int) - 15 < 0) := by omega
    simp only [h15, hnn, ↓reduceDIte, Int.fdiv_eq_ediv]; omega
  · simp only [h15, ↓reduceDIte]; omega

private theorem lz4_lit_only_roundtrip (src : List Int) (hb : BytesInRange src) (hn : src.length ≤ 66844990) :
    lz4WireDecode (codec_emit_lz4_emit_lit_only_u8_typed src) = some src := by
  unfold codec_emit_lz4_emit_lit_only_u8_typed
  have ⟨hs1, _, hs_hi⟩ := lz4_lit_only_size_bounds src.length hn
  have hcond : (((decide (aU8VecLenTyped src ≤ 66844990)) &&
                 (decide (codec_emit_lz4_seq_size_typed (aU8VecLenTyped src) 0 ≥ 1))) &&
                (decide (codec_emit_lz4_seq_size_typed (aU8VecLenTyped src) 0 ≤ 67108864))) = true := by
    simp only [u8Len_nat, Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hcond, ↓reduceDIte]
  let sz := codec_emit_lz4_seq_size_typed (aU8VecLenTyped src) 0
  have hsz_eq : sz = codec_emit_lz4_seq_size_typed (src.length : Int) 0 := by dsimp only [sz]; rw [u8Len_nat]
  have hbuf : aU8VecMakeTyped sz 0 = [] ++ aU8VecMakeTyped sz 0 ++ [] := by simp
  have hbuflen : (aU8VecMakeTyped sz 0).length = (lz4SeqBytes src 0 src.length 0 0).length := by
    unfold aU8VecMakeTyped
    have hge : ¬ (codec_emit_lz4_seq_size_typed (src.length : Int) 0 < 0) := by omega
    rw [hsz_eq]
    simp only [hge, ↓reduceIte, List.length_replicate, lz4SeqBytes_len src 0 src.length 0 0 (by omega) (Or.inl rfl), Int.natCast_zero]
  have hw := write_seq_slice src hb 0 src.length 0 0 (by omega) (Or.inl rfl) [] (aU8VecMakeTyped sz 0) [] hbuflen
  simp only [List.length_nil, Int.natCast_zero, List.nil_append, List.append_nil] at hw
  rw [u8Len_nat]
  have hw' : codec_emit_lz4_write_seq_typed (aU8VecMakeTyped sz 0) 0 src 0 (src.length : Int) 0 0 =
             lz4SeqBytes src 0 src.length 0 0 := by
    simpa only [Int.natCast_zero] using hw
  rw [hsz_eq] at hw'
  rw [hw']
  unfold lz4WireDecode
  have hdec := lz4DecodeLoop_lit_step src [] 0 src.length none (by omega) trivial
  simpa using hdec

/-- Pure byte-list encoding of `plan[idx..n_toks)` matching `lz4-write-plan-loop`. -/
def lz4PlanBytes (src plan : List Int) (idx n_toks pos : Nat) : List Int :=
  if idx ≥ n_toks then []
  else
    let ll := (aI32VecRefTyped plan ((idx * 3 : Nat) : Int)).toNat
    let dist := (aI32VecRefTyped plan ((idx * 3 + 1 : Nat) : Int)).toNat
    let ml := (aI32VecRefTyped plan ((idx * 3 + 2 : Nat) : Int)).toNat
    lz4SeqBytes src pos ll dist ml ++ lz4PlanBytes src plan (idx + 1) n_toks (pos + ll + ml)
termination_by n_toks - idx

private theorem lz4_plan_size_acc_shift (plan : List Int) (n_toks : Nat) :
    ∀ (rem idx : Nat) (acc : Int) (_hsum : idx + rem = n_toks),
      codec_emit_lz4_plan_size_loop_typed plan (idx : Int) (n_toks : Int) acc (by omega) =
        acc + codec_emit_lz4_plan_size_loop_typed plan (idx : Int) (n_toks : Int) 0 (by omega) := by
  intro rem
  induction rem with
  | zero =>
    intro idx acc hsum
    unfold codec_emit_lz4_plan_size_loop_typed
    have hge : (idx : Int) ≥ (n_toks : Int) := by omega
    simp [hge]
  | succ r ih =>
    intro idx acc hsum
    unfold codec_emit_lz4_plan_size_loop_typed
    have hlt : ¬ ((idx : Int) ≥ (n_toks : Int)) := by omega
    simp only [hlt, ↓reduceDIte]
    split
    · have h1 : (idx : Int) + 1 = ((idx + 1 : Nat) : Int) := by omega
      have ih1 := ih (idx + 1) (acc + codec_emit_lz4_seq_size_typed (aI32VecRefTyped plan ((idx : Int) * 3))
                    (aI32VecRefTyped plan ((idx : Int) * 3 + 2))) (by omega)
      have ih2 := ih (idx + 1) (0 + codec_emit_lz4_seq_size_typed (aI32VecRefTyped plan ((idx : Int) * 3))
                    (aI32VecRefTyped plan ((idx : Int) * 3 + 2))) (by omega)
      have ih1' : codec_emit_lz4_plan_size_loop_typed plan ((idx : Int) + 1) (n_toks : Int)
                    (acc + codec_emit_lz4_seq_size_typed (aI32VecRefTyped plan ((idx : Int) * 3))
                      (aI32VecRefTyped plan ((idx : Int) * 3 + 2))) (by omega) =
                  acc + codec_emit_lz4_seq_size_typed (aI32VecRefTyped plan ((idx : Int) * 3))
                      (aI32VecRefTyped plan ((idx : Int) * 3 + 2)) +
                  codec_emit_lz4_plan_size_loop_typed plan ((idx + 1 : Nat) : Int) (n_toks : Int) 0 (by omega) := by
        simpa only [h1] using ih1
      have ih2' : codec_emit_lz4_plan_size_loop_typed plan ((idx : Int) + 1) (n_toks : Int)
                    (0 + codec_emit_lz4_seq_size_typed (aI32VecRefTyped plan ((idx : Int) * 3))
                      (aI32VecRefTyped plan ((idx : Int) * 3 + 2))) (by omega) =
                  0 + codec_emit_lz4_seq_size_typed (aI32VecRefTyped plan ((idx : Int) * 3))
                      (aI32VecRefTyped plan ((idx : Int) * 3 + 2)) +
                  codec_emit_lz4_plan_size_loop_typed plan ((idx + 1 : Nat) : Int) (n_toks : Int) 0 (by omega) := by
        simpa only [h1] using ih2
      rw [ih1', ih2']; omega
    · omega

private theorem lz4_seq_size_ge1 (ll ml : Nat) (hml : ml = 0 ∨ ml ≥ 4) :
    1 ≤ codec_emit_lz4_seq_size_typed (ll : Int) (ml : Int) := by
  unfold codec_emit_lz4_seq_size_typed
  have hle : ∀ x : Nat, 0 ≤ codec_emit_lz4_ext_bytes_typed (x : Int) := fun x => by
    have := lz4ExtList_ext_bytes_pos x; omega
  have hll_e : 0 ≤ (if _h : (ll : Int) ≥ 15 then codec_emit_lz4_ext_bytes_typed ((ll : Int) - 15) else 0) := by
    by_cases h : (ll : Int) ≥ 15
    · simp only [h, ↓reduceDIte]
      have e : (ll : Int) - 15 = ((ll - 15 : Nat) : Int) := by omega
      rw [e]; exact hle (ll - 15)
    · simp only [h, ↓reduceDIte]; omega
  rcases hml with rfl | h4
  · simp only [Int.natCast_zero, ↓reduceDIte]; omega
  · have hne : ¬ ((ml : Int) = 0) := by omega
    simp only [hne, ↓reduceDIte]
    have hml_e : 0 ≤ (if _h : (ml : Int) - 4 ≥ 15 then codec_emit_lz4_ext_bytes_typed ((ml : Int) - 4 - 15) else 0) := by
      by_cases h : (ml : Int) - 4 ≥ 15
      · simp only [h, ↓reduceDIte]
        have e : (ml : Int) - 4 - 15 = ((ml - 19 : Nat) : Int) := by omega
        rw [e]; exact hle (ml - 19)
      · simp only [h, ↓reduceDIte]; omega
    omega

private theorem lz4_seq_size_linear_bound (ll ml : Int) (hll : 0 ≤ ll) (hml : ml = 0 ∨ 4 ≤ ml) :
    255 * codec_emit_lz4_seq_size_typed ll ml ≤ 256 * (ll + ml) + (if ml = 0 then 510 else 0) := by
  unfold codec_emit_lz4_seq_size_typed codec_emit_lz4_ext_bytes_typed
  dsimp only
  rcases hml with rfl | hml4
  · simp only [↓reduceDIte, ↓reduceIte]
    by_cases h15 : ll ≥ 15
    · have hnn : ¬ (ll - 15 < 0) := by omega
      simp only [h15, hnn, ↓reduceDIte, Int.fdiv_eq_ediv]; omega
    · simp only [h15, ↓reduceDIte]; omega
  · have hne : ¬ (ml = 0) := by omega
    simp only [hne, ↓reduceDIte, ↓reduceIte]
    by_cases h15 : ll ≥ 15 <;> by_cases hm15 : ml - 4 ≥ 15
    · have h1 : ¬ (ll - 15 < 0) := by omega
      have h2 : ¬ (ml - 4 - 15 < 0) := by omega
      simp only [h15, hm15, h1, h2, ↓reduceDIte, Int.fdiv_eq_ediv]; omega
    · have h1 : ¬ (ll - 15 < 0) := by omega
      simp only [h15, hm15, h1, ↓reduceDIte, Int.fdiv_eq_ediv]; omega
    · have h2 : ¬ (ml - 4 - 15 < 0) := by omega
      simp only [h15, hm15, h2, ↓reduceDIte, Int.fdiv_eq_ediv]; omega
    · simp only [h15, hm15, ↓reduceDIte]; omega

private theorem lz4_plan_write_and_decode (src plan : List Int) (hb : BytesInRange src) (n_toks : Nat)
    (hplen : (n_toks : Int) * 3 = (plan.length : Int)) :
    ∀ (rem idx pos : Nat) (_hsum : idx + rem = n_toks) (_hpos : pos ≤ src.length),
      codec_emit_validate_plan_loop_typed src (src.length : Int) plan (idx : Int)
        (n_toks : Int) (pos : Int) 65535 4 66844990 true (by omega) = (src.length : Int) →
      (rem > 0 →
        1 ≤ codec_emit_lz4_plan_size_loop_typed plan (idx : Int) (n_toks : Int) 0 (by omega) ∧
        255 * codec_emit_lz4_plan_size_loop_typed plan (idx : Int) (n_toks : Int) 0 (by omega) ≤
          256 * ((src.length - pos : Nat) : Int) + 510 ∧
        codec_emit_lz4_plan_size_loop_typed plan (idx : Int) (n_toks : Int) 0 (by omega) =
          ((lz4PlanBytes src plan idx n_toks pos).length : Int) ∧
        (∀ (pre mid suf : List Int),
          mid.length = (codec_emit_lz4_plan_size_loop_typed plan (idx : Int) (n_toks : Int) 0 (by omega)).toNat →
          codec_emit_lz4_write_plan_loop_typed (pre ++ mid ++ suf) (pre.length : Int) src plan
            (idx : Int) (n_toks : Int) (pos : Int) (by omega) =
            pre ++ lz4PlanBytes src plan idx n_toks pos ++ suf) ∧
        (∀ (lms : Option Nat),
          (rem = 1 → match lms with
            | none => True
            | some ms => (aI32VecRefTyped plan ((idx * 3 : Nat) : Int)).toNat ≥ 5 ∧ src.length - ms ≥ 12) →
          (rem ≥ 2 →
            let lll := (aI32VecRefTyped plan (((n_toks - 1) * 3 : Nat) : Int)).toNat
            let pml := (aI32VecRefTyped plan (((n_toks - 2) * 3 + 2 : Nat) : Int)).toNat
            lll ≥ 5 ∧ pml ≥ 4 ∧ lll + pml ≥ 12) →
          lz4DecodeLoop (lz4PlanBytes src plan idx n_toks pos) (src.take pos) lms = some src)) := by
  intro rem
  induction rem with
  | zero => intro _ _ _ _ _ h; omega
  | succ r ih =>
    intro idx pos hsum hpos hval _
    unfold codec_emit_validate_plan_loop_typed at hval
    have hge_f : ¬ ((idx : Int) ≥ (n_toks : Int)) := by omega
    have hk_ok : ((((((decide ((idx : Int) * 3 ≥ 0)) &&
                      (decide ((idx : Int) * 3 < aI32VecLenTyped plan))) &&
                     (decide ((idx : Int) * 3 + 1 ≥ 0))) &&
                    (decide ((idx : Int) * 3 + 1 < aI32VecLenTyped plan))) &&
                   (decide ((idx : Int) * 3 + 2 ≥ 0))) &&
                  (decide ((idx : Int) * 3 + 2 < aI32VecLenTyped plan))) = true := by
      simp only [i32Len_nat, Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [hge_f, ↓reduceDIte, hk_ok] at hval
    let ll_i := aI32VecRefTyped plan ((idx : Int) * 3)
    let dist_i := aI32VecRefTyped plan ((idx : Int) * 3 + 1)
    let ml_i := aI32VecRefTyped plan ((idx : Int) * 3 + 2)
    split at hval
    · omega
    · rename_i hrules_f
      split at hval
      · omega
      · rename_i hnpos_ge0
        have htok := extracted_check_seq_token_preserves_prefix src hb (pos : Int)
          ll_i dist_i ml_i 65535 4 66844990 (by dsimp only [ll_i, dist_i, ml_i] at hnpos_ge0 ⊢; omega)
        obtain ⟨_, hll0, hml0, hpos_hi, hnpos_eq, hml0_d, hml_pos⟩ := htok
        let ll := ll_i.toNat
        let dist := dist_i.toNat
        let ml := ml_i.toNat
        have hll_e : (ll : Int) = ll_i := by omega
        have hml_e : (ml : Int) = ml_i := by omega
        have hpos_next : (pos : Int) + ll_i + ml_i = ((pos + ll + ml : Nat) : Int) := by omega
        have hidx1 : (idx : Int) + 1 = ((idx + 1 : Nat) : Int) := by omega
        have ek0 : ((idx * 3 : Nat) : Int) = (idx : Int) * 3 := by omega
        have ek1 : ((idx * 3 + 1 : Nat) : Int) = (idx : Int) * 3 + 1 := by omega
        have ek2 : ((idx * 3 + 2 : Nat) : Int) = (idx : Int) * 3 + 2 := by omega
        have hval : codec_emit_validate_plan_loop_typed src (src.length : Int) plan ((idx + 1 : Nat) : Int)
                      (n_toks : Int) ((pos + ll + ml : Nat) : Int) 65535 4 66844990 true (by omega) = (src.length : Int) := by
          dsimp only [ll_i, dist_i, ml_i] at hnpos_eq hpos_next
          rw [hnpos_eq, hpos_next] at hval
          simpa only [hidx1] using hval
        have hk02 : ((((decide ((idx : Int) * 3 ≥ 0)) &&
                       (decide ((idx : Int) * 3 < aI32VecLenTyped plan))) &&
                      (decide ((idx : Int) * 3 + 2 ≥ 0))) &&
                     (decide ((idx : Int) * 3 + 2 < aI32VecLenTyped plan))) = true := by
          simp only [i32Len_nat, Bool.and_eq_true, decide_eq_true_eq]; omega
        cases r with
        | zero =>
          have his_last : decide ((idx : Int) + 1 = (n_toks : Int)) = true := by
            simp only [decide_eq_true_eq]; omega
          have hml_z : ml_i = 0 := Classical.byContradiction fun hne => by
            have : (((((!decide ((idx : Int) + 1 = (n_toks : Int))) && decide (ll_i = 0)) && decide (ml_i = 0)) ||
                     ((true && !decide ((idx : Int) + 1 = (n_toks : Int))) && decide (ml_i = 0))) ||
                    ((true && decide ((idx : Int) + 1 = (n_toks : Int))) &&
                     (!decide (ml_i = 0) || !decide (dist_i = 0)))) = true := by
              simp [his_last, hne]
            exact hrules_f this
          have hd_z : dist_i = 0 := hml0_d hml_z
          have hml_n0 : ml = 0 := by omega
          have hd_n0 : dist = 0 := by omega
          unfold codec_emit_validate_plan_loop_typed at hval
          have hge_t : ((idx + 1 : Nat) : Int) ≥ (n_toks : Int) := by omega
          simp only [hge_t, ↓reduceDIte] at hval
          have hpos_end : pos + ll = src.length := by split at hval <;> omega
          have hsz_eq : codec_emit_lz4_plan_size_loop_typed plan (idx : Int) (n_toks : Int) 0 (by omega) =
                        codec_emit_lz4_seq_size_typed (ll : Int) 0 := by
            unfold codec_emit_lz4_plan_size_loop_typed
            simp only [hge_f, ↓reduceDIte, hk02]
            have hnext : codec_emit_lz4_plan_size_loop_typed plan ((idx : Int) + 1) (n_toks : Int)
                           (0 + codec_emit_lz4_seq_size_typed (aI32VecRefTyped plan ((idx : Int) * 3))
                             (aI32VecRefTyped plan ((idx : Int) * 3 + 2))) (by omega) =
                         0 + codec_emit_lz4_seq_size_typed (aI32VecRefTyped plan ((idx : Int) * 3))
                             (aI32VecRefTyped plan ((idx : Int) * 3 + 2)) := by
              unfold codec_emit_lz4_plan_size_loop_typed
              have hge_t' : (idx : Int) + 1 ≥ (n_toks : Int) := by omega
              simp only [hge_t', ↓reduceDIte]
            rw [hnext, Int.zero_add]
            change codec_emit_lz4_seq_size_typed ll_i ml_i = _
            rw [← hll_e, hml_z]
          have hsz1 : 1 ≤ codec_emit_lz4_seq_size_typed (ll : Int) 0 := by
            simpa only [Int.natCast_zero] using lz4_seq_size_ge1 ll 0 (Or.inl rfl)
          have hplan_eq : lz4PlanBytes src plan idx n_toks pos = lz4SeqBytes src pos ll 0 0 := by
            rw [lz4PlanBytes]
            have hn : ¬ (idx ≥ n_toks) := by omega
            have ht : idx + 1 ≥ n_toks := by omega
            simp only [hn, ↓reduceIte, ek0, ek1, ek2]
            rw [lz4PlanBytes]
            simp only [ht, ↓reduceIte, List.append_nil]
            show lz4SeqBytes src pos ll dist ml = _
            rw [hd_n0, hml_n0]
          have hlin0 := lz4_seq_size_linear_bound (ll : Int) 0 (by omega) (Or.inl rfl)
          simp only [↓reduceIte, Int.add_zero] at hlin0
          have hpb_len0 : ((lz4PlanBytes src plan idx n_toks pos).length : Int) = codec_emit_lz4_seq_size_typed (ll : Int) 0 := by
            rw [hplan_eq, lz4SeqBytes_len src pos ll 0 0 (by omega) (Or.inl rfl), Int.natCast_zero]; omega
          refine ⟨by rw [hsz_eq]; exact hsz1, by rw [hsz_eq]; omega, by rw [hsz_eq, hpb_len0], ?_, ?_⟩
          · intro pre mid suf hmid
            rw [hsz_eq] at hmid
            unfold codec_emit_lz4_write_plan_loop_typed
            simp only [hge_f, ↓reduceDIte, hk_ok]
            have hseq_len : mid.length = (lz4SeqBytes src pos ll 0 0).length := by
              rw [hmid, lz4SeqBytes_len src pos ll 0 0 (by omega) (Or.inl rfl), Int.natCast_zero]
            have hw := write_seq_slice src hb pos ll 0 0 (by omega) (Or.inl rfl) pre mid suf hseq_len
            have hw' : codec_emit_lz4_write_seq_typed (pre ++ mid ++ suf) (pre.length : Int) src
                (pos : Int) ll_i dist_i ml_i = pre ++ lz4SeqBytes src pos ll 0 0 ++ suf := by
              rw [← hll_e, hd_z, hml_z]; simpa only [Int.natCast_zero] using hw
            change codec_emit_lz4_write_plan_loop_typed
                     (codec_emit_lz4_write_seq_typed (pre ++ mid ++ suf) (pre.length : Int) src (pos : Int) ll_i dist_i ml_i)
                     ((pre.length : Int) + codec_emit_lz4_seq_size_typed ll_i ml_i)
                     src plan ((idx : Int) + 1) (n_toks : Int) ((pos : Int) + ll_i + ml_i) _ = _
            rw [hw']
            unfold codec_emit_lz4_write_plan_loop_typed
            have hge_t' : (idx : Int) + 1 ≥ (n_toks : Int) := by omega
            simp only [hge_t', ↓reduceDIte, hplan_eq]
          · intro lms hlms _
            rw [hplan_eq]
            have hout1 : src.take pos ++ (src.drop pos).take ll = src := by
              rw [take_append_drop_take (by omega), hpos_end, List.take_length]
            cases lms with
            | none => rw [lz4DecodeLoop_lit_step src (src.take pos) pos ll none (by omega) trivial, hout1]
            | some ms =>
              have hfin := hlms rfl
              simp only [ek0] at hfin
              have hstep := lz4DecodeLoop_lit_step src (src.take pos) pos ll (some ms) (by omega)
                (by rw [hout1]; exact hfin)
              rw [hstep, hout1]
        | succ r' =>
          -- Non-terminal token: idx + 1 < n_toks -> ml >= 4, 1 <= dist <= min(pos + ll, 65535)
          have his_not_last : decide ((idx : Int) + 1 = (n_toks : Int)) = false := by
            simp only [decide_eq_false_iff_not]; omega
          have hml_nz : ml_i ≠ 0 := by
            intro h0
            have : (((((!decide ((idx : Int) + 1 = (n_toks : Int))) && decide (ll_i = 0)) && decide (ml_i = 0)) ||
                     ((true && !decide ((idx : Int) + 1 = (n_toks : Int))) && decide (ml_i = 0))) ||
                    ((true && decide ((idx : Int) + 1 = (n_toks : Int))) &&
                     (!decide (ml_i = 0) || !decide (dist_i = 0)))) = true := by
              simp [his_not_last, h0]
            exact hrules_f this
          have ⟨hd1, hdp, hdw, hml4, _, hcopy⟩ := hml_pos (by omega)
          have hd_e : (dist : Int) = dist_i := by omega
          have hrec := ih (idx + 1) (pos + ll + ml) (by omega) (by omega) hval (by omega)
          obtain ⟨hrec_sz1, hrec_lin, hrec_len, hrec_wr, hrec_dec⟩ := hrec
          have hseq_sz1 : 1 ≤ codec_emit_lz4_seq_size_typed (ll : Int) (ml : Int) :=
            lz4_seq_size_ge1 ll ml (Or.inr (by omega))
          have hsz_step : codec_emit_lz4_plan_size_loop_typed plan (idx : Int) (n_toks : Int) 0 (by omega) =
                          codec_emit_lz4_seq_size_typed (ll : Int) (ml : Int) +
                          codec_emit_lz4_plan_size_loop_typed plan ((idx + 1 : Nat) : Int) (n_toks : Int) 0 (by omega) := by
            conv => lhs; unfold codec_emit_lz4_plan_size_loop_typed
            simp only [hge_f, ↓reduceDIte, hk02, Int.zero_add]
            have hshift := lz4_plan_size_acc_shift plan n_toks (r' + 1) (idx + 1)
                             (codec_emit_lz4_seq_size_typed (ll : Int) (ml : Int)) (by omega)
            have hll_m : codec_emit_lz4_seq_size_typed (aI32VecRefTyped plan ((idx : Int) * 3))
                           (aI32VecRefTyped plan ((idx : Int) * 3 + 2)) =
                         codec_emit_lz4_seq_size_typed (ll : Int) (ml : Int) := by
              change codec_emit_lz4_seq_size_typed ll_i ml_i = _; rw [← hll_e, ← hml_e]
            rw [hll_m]
            have hshift' : codec_emit_lz4_plan_size_loop_typed plan ((idx : Int) + 1) (n_toks : Int)
                             (codec_emit_lz4_seq_size_typed (ll : Int) (ml : Int)) (by omega) =
                           codec_emit_lz4_seq_size_typed (ll : Int) (ml : Int) +
                           codec_emit_lz4_plan_size_loop_typed plan ((idx + 1 : Nat) : Int) (n_toks : Int) 0 (by omega) := by
              have h1' : codec_emit_lz4_plan_size_loop_typed plan ((idx : Int) + 1) (n_toks : Int)
                           (codec_emit_lz4_seq_size_typed (ll : Int) (ml : Int)) (by omega) =
                         codec_emit_lz4_plan_size_loop_typed plan ((idx + 1 : Nat) : Int) (n_toks : Int)
                           (codec_emit_lz4_seq_size_typed (ll : Int) (ml : Int)) (by omega) := by
                simp only [hidx1]
              rw [h1']; exact hshift
            exact hshift'
          have hplan_step : lz4PlanBytes src plan idx n_toks pos =
                            lz4SeqBytes src pos ll dist ml ++ lz4PlanBytes src plan (idx + 1) n_toks (pos + ll + ml) := by
            rw [lz4PlanBytes]
            have hn : ¬ (idx ≥ n_toks) := by omega
            simp only [hn, ↓reduceIte, ek0, ek1, ek2]; rfl
          have hlin1 := lz4_seq_size_linear_bound (ll : Int) (ml : Int) (by omega) (Or.inr (by omega))
          have hne_ml : ¬ ((ml : Int) = 0) := by omega
          simp only [hne_ml, ↓reduceIte, Int.add_zero] at hlin1
          have hpb_len1 : ((lz4PlanBytes src plan idx n_toks pos).length : Int) =
                          codec_emit_lz4_seq_size_typed (ll : Int) (ml : Int) +
                          codec_emit_lz4_plan_size_loop_typed plan ((idx + 1 : Nat) : Int) (n_toks : Int) 0 (by omega) := by
            rw [hplan_step, List.length_append, Int.natCast_add, hrec_len,
                lz4SeqBytes_len src pos ll dist ml (by omega) (Or.inr (by omega))]
            omega
          refine ⟨by rw [hsz_step]; omega, by rw [hsz_step]; omega, by rw [hsz_step, hpb_len1], ?_, ?_⟩
          · intro pre mid suf hmid
            rw [hsz_step] at hmid
            let s1 := codec_emit_lz4_seq_size_typed (ll : Int) (ml : Int)
            let s2 := codec_emit_lz4_plan_size_loop_typed plan ((idx + 1 : Nat) : Int) (n_toks : Int) 0 (by omega)
            have hmid_eq : mid.length = s1.toNat + s2.toNat := by omega
            obtain ⟨m1, m2, hsp, hm1, hm2⟩ := split_list_len mid s1.toNat (by omega)
            have hm2' : m2.length = s2.toNat := by omega
            rw [hsp]
            unfold codec_emit_lz4_write_plan_loop_typed
            simp only [hge_f, ↓reduceDIte, hk_ok]
            have hre_in : pre ++ (m1 ++ m2) ++ suf = pre ++ m1 ++ (m2 ++ suf) := by simp [List.append_assoc]
            rw [hre_in]
            have hm1_seq : m1.length = (lz4SeqBytes src pos ll dist ml).length := by
              rw [hm1, lz4SeqBytes_len src pos ll dist ml (by omega) (Or.inr (by omega))]
            have hw1 := write_seq_slice src hb pos ll dist ml (by omega)
              (Or.inr ⟨by omega, by omega, by omega⟩) pre m1 (m2 ++ suf) hm1_seq
            have hw1' : codec_emit_lz4_write_seq_typed (pre ++ m1 ++ (m2 ++ suf)) (pre.length : Int) src
                          (pos : Int) ll_i dist_i ml_i = pre ++ lz4SeqBytes src pos ll dist ml ++ (m2 ++ suf) := by
              rw [← hll_e, ← hd_e, ← hml_e]; exact hw1
            have hsz_e : codec_emit_lz4_seq_size_typed ll_i ml_i = s1 := by rw [← hll_e, ← hml_e]
            change codec_emit_lz4_write_plan_loop_typed
                     (codec_emit_lz4_write_seq_typed (pre ++ m1 ++ (m2 ++ suf)) (pre.length : Int) src (pos : Int) ll_i dist_i ml_i)
                     ((pre.length : Int) + codec_emit_lz4_seq_size_typed ll_i ml_i)
                     src plan ((idx : Int) + 1) (n_toks : Int) ((pos : Int) + ll_i + ml_i) _ = _
            rw [hw1', hsz_e]
            have hre_mid : pre ++ lz4SeqBytes src pos ll dist ml ++ (m2 ++ suf) =
                           (pre ++ lz4SeqBytes src pos ll dist ml) ++ m2 ++ suf := by simp [List.append_assoc]
            rw [hre_mid]
            have hwp_n : (pre.length : Int) + s1 = ((pre ++ lz4SeqBytes src pos ll dist ml).length : Int) := by
              simp only [List.length_append, lz4SeqBytes_len src pos ll dist ml (by omega) (Or.inr (by omega))]; omega
            have hpos_n : (pos : Int) + ll_i + ml_i = ((pos + ll + ml : Nat) : Int) := by omega
            have hrec_wr' := hrec_wr (pre ++ lz4SeqBytes src pos ll dist ml) m2 suf hm2'
            have hrec_wr'' : codec_emit_lz4_write_plan_loop_typed
                               ((pre ++ lz4SeqBytes src pos ll dist ml) ++ m2 ++ suf)
                               ((pre.length : Int) + s1) src plan ((idx : Int) + 1) (n_toks : Int)
                               ((pos : Int) + ll_i + ml_i) (by omega) =
                             (pre ++ lz4SeqBytes src pos ll dist ml) ++
                               lz4PlanBytes src plan (idx + 1) n_toks (pos + ll + ml) ++ suf := by
              simpa only [hwp_n, hidx1, hpos_n] using hrec_wr'
            rw [hrec_wr'', hplan_step]
            simp [List.append_assoc]
          · intro lms _ hfinal
            rw [hplan_step]
            have hout1 : src.take pos ++ (src.drop pos).take ll = src.take (pos + ll) :=
              take_append_drop_take (by omega)
            have hout1_len : (src.take (pos + ll)).length = pos + ll := List.length_take_of_le (by omega)
            have hstep := lz4DecodeLoop_match_step src (src.take pos)
              (lz4PlanBytes src plan (idx + 1) n_toks (pos + ll + ml)) pos ll dist ml lms
              (by omega) (by omega) (by omega) (by omega) (by rw [hout1, hout1_len]; omega)
            rw [hstep, hout1, hout1_len]
            have hcopy' : copyMatchBytewise (src.take (pos + ll)) dist ml = src.take (pos + ll + ml) := by
              have e1 : ((pos : Int) + ll_i).toNat = pos + ll := by omega
              have e2 : dist_i.toNat = dist := rfl
              have e3 : ml_i.toNat = ml := rfl
              have e4 : ((pos : Int) + ll_i + ml_i).toNat = pos + ll + ml := by omega
              simpa [e1, e2, e3, e4] using hcopy
            rw [hcopy']
            apply hrec_dec (some (pos + ll))
            · intro hr1
              have hr0 : r' = 0 := by omega
              subst hr0
              have hfin := hfinal (by omega)
              have hidx_prev : idx = n_toks - 2 := by omega
              have hidx_last : idx + 1 = n_toks - 1 := by omega
              have hpml_eq : (aI32VecRefTyped plan (((n_toks - 2) * 3 + 2 : Nat) : Int)).toNat = ml := by
                rw [← hidx_prev, ek2]
              have hlll_eq : (aI32VecRefTyped plan (((idx + 1) * 3 : Nat) : Int)).toNat =
                             (aI32VecRefTyped plan (((n_toks - 1) * 3 : Nat) : Int)).toNat := by
                rw [hidx_last]
              unfold codec_emit_validate_plan_loop_typed at hval
              have hge_f2 : ¬ (((idx + 1 : Nat) : Int) ≥ (n_toks : Int)) := by omega
              have hk_ok2 : ((((((decide (((idx + 1 : Nat) : Int) * 3 ≥ 0)) &&
                                 (decide (((idx + 1 : Nat) : Int) * 3 < aI32VecLenTyped plan))) &&
                                (decide (((idx + 1 : Nat) : Int) * 3 + 1 ≥ 0))) &&
                               (decide (((idx + 1 : Nat) : Int) * 3 + 1 < aI32VecLenTyped plan))) &&
                              (decide (((idx + 1 : Nat) : Int) * 3 + 2 ≥ 0))) &&
                             (decide (((idx + 1 : Nat) : Int) * 3 + 2 < aI32VecLenTyped plan))) = true := by
                simp only [i32Len_nat, Bool.and_eq_true, decide_eq_true_eq]
                exact ⟨⟨⟨⟨⟨by omega, by omega⟩, by omega⟩, by omega⟩, by omega⟩, by omega⟩
              simp only [hge_f2, ↓reduceDIte, hk_ok2] at hval
              split at hval
              · omega
              · rename_i hr2_f
                split at hval
                · omega
                · rename_i hnp2
                  have htok2 := extracted_check_seq_token_preserves_prefix src hb ((pos + ll + ml : Nat) : Int)
                    (aI32VecRefTyped plan (((idx + 1 : Nat) : Int) * 3))
                    (aI32VecRefTyped plan (((idx + 1 : Nat) : Int) * 3 + 1))
                    (aI32VecRefTyped plan (((idx + 1 : Nat) : Int) * 3 + 2))
                    65535 4 66844990 (by omega)
                  have hml2_0 : aI32VecRefTyped plan (((idx + 1 : Nat) : Int) * 3 + 2) = 0 :=
                    Classical.byContradiction fun hne => by
                    have hisl : decide (((idx + 1 : Nat) : Int) + 1 = (n_toks : Int)) = true := by
                      simp only [decide_eq_true_eq]; omega
                    have hne_f : decide (aI32VecRefTyped plan (((idx + 1 : Nat) : Int) * 3 + 2) = 0) = false :=
                      decide_eq_false hne
                    have : (((((!decide (((idx + 1 : Nat) : Int) + 1 = (n_toks : Int))) &&
                               decide (aI32VecRefTyped plan (((idx + 1 : Nat) : Int) * 3) = 0)) &&
                              decide (aI32VecRefTyped plan (((idx + 1 : Nat) : Int) * 3 + 2) = 0)) ||
                             ((true && !decide (((idx + 1 : Nat) : Int) + 1 = (n_toks : Int))) &&
                              decide (aI32VecRefTyped plan (((idx + 1 : Nat) : Int) * 3 + 2) = 0))) ||
                            ((true && decide (((idx + 1 : Nat) : Int) + 1 = (n_toks : Int))) &&
                             (!decide (aI32VecRefTyped plan (((idx + 1 : Nat) : Int) * 3 + 2) = 0) ||
                              !decide (aI32VecRefTyped plan (((idx + 1 : Nat) : Int) * 3 + 1) = 0)))) = true := by
                      simp only [hisl, hne_f, Bool.not_false, Bool.true_or, Bool.and_true, Bool.or_true]
                    exact hr2_f this
                  rw [htok2.2.2.2.2.1, hml2_0] at hval
                  unfold codec_emit_validate_plan_loop_typed at hval
                  have hge_t2 : ((idx + 1 : Nat) : Int) + 1 ≥ (n_toks : Int) := by omega
                  simp only [hge_t2, ↓reduceDIte] at hval
                  have hsum_end : pos + ll + ml + (aI32VecRefTyped plan (((idx + 1 : Nat) : Int) * 3)).toNat = src.length := by
                    have hll2_nn := htok2.2.1
                    split at hval <;> omega
                  have ek02 : (((idx + 1) * 3 : Nat) : Int) = ((idx + 1 : Nat) : Int) * 3 := by omega
                  rw [← ek02] at hsum_end
                  refine ⟨by rw [hlll_eq]; exact hfin.1, ?_⟩
                  omega
            · intro hge2
              exact hfinal (by omega)

/-- Master Wire Theorem: for EVERY `src` within the 66,844,990-byte LZ4 block cap whose bytes
    lie in `0..255`, and EVERY arbitrary unproved `plan` and `n_toks`, the extracted checked
    emitter `codec_emit_checked_emit_lz4_u8_typed` produces a valid LZ4 block wire stream that
    `lz4WireDecode` decodes back to `some src` bit-for-bit. -/
theorem lz4_wire_roundtrip_exact (src plan : List Int) (n_toks : Int)
    (hb : BytesInRange src) (hn : src.length ≤ 66844990) :
    lz4WireDecode (codec_emit_checked_emit_lz4_u8_typed src plan n_toks) = some src := by
  unfold codec_emit_checked_emit_lz4_u8_typed
  have hnot_gt : ¬ (aU8VecLenTyped src > 66844990) := by simp only [u8Len_nat]; omega
  simp only [hnot_gt, ↓reduceDIte]
  by_cases hnt1 : n_toks ≥ 1
  · simp only [hnt1, ↓reduceDIte]
    by_cases hok : codec_emit_lz4_plan_valid_p_typed src plan n_toks = true
    · simp only [hok, ↓reduceDIte]
      by_cases hsz_ok : (decide (codec_emit_lz4_plan_size_loop_typed plan 0 n_toks 0 ≥ 1) &&
                         decide (codec_emit_lz4_plan_size_loop_typed plan 0 n_toks 0 ≤ 67108864)) = true
      · simp only [hsz_ok, ↓reduceDIte]
        have hnt_n : (n_toks.toNat : Int) = n_toks := by omega
        -- Unpack lz4-plan-valid?
        unfold codec_emit_lz4_plan_valid_p_typed at hok
        dsimp only [aU8VecLenTyped, aI32VecLenTyped] at hok
        have hok_c : (if _h : (!((((decide ((src.length : Int) ≤ 66844990)) && (decide (n_toks ≥ 1))) &&
                                  (decide (n_toks ≤ Int.fdiv (plan.length : Int) 3))) &&
                                 (decide (n_toks * 3 = (plan.length : Int))))) = true then false
                      else
                        if _h : (!((((((decide ((n_toks - 1) * 3 ≥ 0)) && (decide ((n_toks - 1) * 3 < (plan.length : Int)))) &&
                                       (decide ((n_toks - 1) * 3 + 1 ≥ 0))) && (decide ((n_toks - 1) * 3 + 1 < (plan.length : Int)))) &&
                                      (decide ((n_toks - 1) * 3 + 2 ≥ 0))) && (decide ((n_toks - 1) * 3 + 2 < (plan.length : Int))))) = true then false
                        else
                          if _h : (!((decide (aI32VecRefTyped plan ((n_toks - 1) * 3 + 1) = 0)) &&
                                     (decide (aI32VecRefTyped plan ((n_toks - 1) * 3 + 2) = 0)))) = true then false
                          else
                            if _h : n_toks = 1 then
                              if _h : aI32VecRefTyped plan ((n_toks - 1) * 3) = (src.length : Int) then
                                decide (codec_emit_validate_plan_loop_typed src (src.length : Int) plan 0 n_toks 0 65535 4 66844990 true (by omega) = (src.length : Int))
                              else false
                            else
                              if _h : (!((decide ((n_toks - 2) * 3 + 2 ≥ 0)) && (decide ((n_toks - 2) * 3 + 2 < (plan.length : Int))))) = true then false
                              else
                                if _h : aI32VecRefTyped plan ((n_toks - 1) * 3) ≥ 5 then
                                  if _h : aI32VecRefTyped plan ((n_toks - 2) * 3 + 2) ≥ 4 then
                                    if _h : aI32VecRefTyped plan ((n_toks - 2) * 3 + 2) ≤ (src.length : Int) - aI32VecRefTyped plan ((n_toks - 1) * 3) then
                                      if _h : aI32VecRefTyped plan ((n_toks - 1) * 3) + aI32VecRefTyped plan ((n_toks - 2) * 3 + 2) ≥ 12 then
                                        decide (codec_emit_validate_plan_loop_typed src (src.length : Int) plan 0 n_toks 0 65535 4 66844990 true (by omega) = (src.length : Int))
                                      else false
                                    else false
                                  else false
                                else false) = true := hok
        by_cases hbase : ((((decide ((src.length : Int) ≤ 66844990)) && (decide (n_toks ≥ 1))) &&
                           (decide (n_toks ≤ Int.fdiv (plan.length : Int) 3))) &&
                          (decide (n_toks * 3 = (plan.length : Int)))) = true
        · have hbase_f : (!((((decide ((src.length : Int) ≤ 66844990)) && (decide (n_toks ≥ 1))) &&
                              (decide (n_toks ≤ Int.fdiv (plan.length : Int) 3))) &&
                             (decide (n_toks * 3 = (plan.length : Int))))) = false := by rw [hbase]; rfl
          simp only [hbase_f, Bool.false_eq_true, ↓reduceDIte] at hok_c
          simp only [Bool.and_eq_true, decide_eq_true_eq] at hbase
          have hplen : (n_toks.toNat : Int) * 3 = (plan.length : Int) := by omega
          have hk_ok : ((((((decide ((n_toks - 1) * 3 ≥ 0)) && (decide ((n_toks - 1) * 3 < (plan.length : Int)))) &&
                           (decide ((n_toks - 1) * 3 + 1 ≥ 0))) && (decide ((n_toks - 1) * 3 + 1 < (plan.length : Int)))) &&
                          (decide ((n_toks - 1) * 3 + 2 ≥ 0))) && (decide ((n_toks - 1) * 3 + 2 < (plan.length : Int)))) = true := by
            simp only [Bool.and_eq_true, decide_eq_true_eq]
            exact ⟨⟨⟨⟨⟨by omega, by omega⟩, by omega⟩, by omega⟩, by omega⟩, by omega⟩
          have hk_f : (!((((((decide ((n_toks - 1) * 3 ≥ 0)) && (decide ((n_toks - 1) * 3 < (plan.length : Int)))) &&
                            (decide ((n_toks - 1) * 3 + 1 ≥ 0))) && (decide ((n_toks - 1) * 3 + 1 < (plan.length : Int)))) &&
                           (decide ((n_toks - 1) * 3 + 2 ≥ 0))) && (decide ((n_toks - 1) * 3 + 2 < (plan.length : Int))))) = false := by
            rw [hk_ok]; rfl
          simp only [hk_f, Bool.false_eq_true, ↓reduceDIte] at hok_c
          by_cases hlast_dm : (decide (aI32VecRefTyped plan ((n_toks - 1) * 3 + 1) = 0) &&
                               decide (aI32VecRefTyped plan ((n_toks - 1) * 3 + 2) = 0)) = true
          · have hlast_f : (!(decide (aI32VecRefTyped plan ((n_toks - 1) * 3 + 1) = 0) &&
                              decide (aI32VecRefTyped plan ((n_toks - 1) * 3 + 2) = 0))) = false := by rw [hlast_dm]; rfl
            simp only [hlast_f, Bool.false_eq_true, ↓reduceDIte] at hok_c
            have ⟨hval, hfin_prop⟩ :
                codec_emit_validate_plan_loop_typed src (src.length : Int) plan 0 (n_toks.toNat : Int)
                  0 65535 4 66844990 true (by omega) = (src.length : Int) ∧
                (n_toks.toNat ≥ 2 →
                  let lll := (aI32VecRefTyped plan (((n_toks.toNat - 1) * 3 : Nat) : Int)).toNat
                  let pml := (aI32VecRefTyped plan (((n_toks.toNat - 2) * 3 + 2 : Nat) : Int)).toNat
                  lll ≥ 5 ∧ pml ≥ 4 ∧ lll + pml ≥ 12) := by
              by_cases hnt_eq1 : n_toks = 1
              · simp only [hnt_eq1, ↓reduceDIte] at hok_c
                by_cases hll_n : aI32VecRefTyped plan ((1 - 1) * 3) = (src.length : Int)
                · simp only [hll_n, ↓reduceDIte, decide_eq_true_eq] at hok_c
                  have he1 : (n_toks.toNat : Int) = 1 := by omega
                  exact ⟨by simpa only [he1] using hok_c, fun h => by omega⟩
                · simp only [hll_n, ↓reduceDIte] at hok_c; cases hok_c
              · simp only [hnt_eq1, ↓reduceDIte] at hok_c
                have hpk_ok : (decide ((n_toks - 2) * 3 + 2 ≥ 0) &&
                               decide ((n_toks - 2) * 3 + 2 < (plan.length : Int))) = true := by
                  simp only [Bool.and_eq_true, decide_eq_true_eq]; exact ⟨by omega, by omega⟩
                have hpk_f : (!(decide ((n_toks - 2) * 3 + 2 ≥ 0) &&
                                decide ((n_toks - 2) * 3 + 2 < (plan.length : Int)))) = false := by rw [hpk_ok]; rfl
                simp only [hpk_f, Bool.false_eq_true, ↓reduceDIte] at hok_c
                by_cases hlll5 : aI32VecRefTyped plan ((n_toks - 1) * 3) ≥ 5
                · simp only [hlll5, ↓reduceDIte] at hok_c
                  by_cases hpml4 : aI32VecRefTyped plan ((n_toks - 2) * 3 + 2) ≥ 4
                  · simp only [hpml4, ↓reduceDIte] at hok_c
                    by_cases hpml_hi : aI32VecRefTyped plan ((n_toks - 2) * 3 + 2) ≤ (src.length : Int) - aI32VecRefTyped plan ((n_toks - 1) * 3)
                    · simp only [hpml_hi, ↓reduceDIte] at hok_c
                      by_cases h12 : aI32VecRefTyped plan ((n_toks - 1) * 3) + aI32VecRefTyped plan ((n_toks - 2) * 3 + 2) ≥ 12
                      · simp only [h12, ↓reduceDIte, decide_eq_true_eq] at hok_c
                        refine ⟨by simpa only [hnt_n] using hok_c, fun _ => ?_⟩
                        have ek1 : (((n_toks.toNat - 1) * 3 : Nat) : Int) = (n_toks - 1) * 3 := by omega
                        have ek2 : (((n_toks.toNat - 2) * 3 + 2 : Nat) : Int) = (n_toks - 2) * 3 + 2 := by omega
                        rw [ek1, ek2]; omega
                      · simp only [h12, ↓reduceDIte] at hok_c; cases hok_c
                    · simp only [hpml_hi, ↓reduceDIte] at hok_c; cases hok_c
                  · simp only [hpml4, ↓reduceDIte] at hok_c; cases hok_c
                · simp only [hlll5, ↓reduceDIte] at hok_c; cases hok_c
            have hmain := lz4_plan_write_and_decode src plan hb n_toks.toNat hplen
              n_toks.toNat 0 0 (by omega) (by omega) hval (by omega)
            obtain ⟨_, _, _, hwr, hdec⟩ := hmain
            let sz := codec_emit_lz4_plan_size_loop_typed plan 0 n_toks 0
            have hsz_nn : 1 ≤ sz := by
              simp only [Bool.and_eq_true, decide_eq_true_eq] at hsz_ok; exact hsz_ok.1
            have hbuf : aU8VecMakeTyped sz 0 = [] ++ aU8VecMakeTyped sz 0 ++ [] := by simp
            have hbuflen : (aU8VecMakeTyped sz 0).length =
                           (codec_emit_lz4_plan_size_loop_typed plan 0 (n_toks.toNat : Int) 0 (by omega)).toNat := by
              unfold aU8VecMakeTyped
              have hge : ¬ (sz < 0) := by omega
              simp only [hge, ↓reduceIte, List.length_replicate]
              dsimp only [sz]
              have heq : codec_emit_lz4_plan_size_loop_typed plan 0 n_toks 0 =
                         codec_emit_lz4_plan_size_loop_typed plan 0 (n_toks.toNat : Int) 0 (by omega) := by
                simp only [hnt_n]
              rw [heq]
            have hw := hwr [] (aU8VecMakeTyped sz 0) [] hbuflen
            simp only [List.length_nil, Int.natCast_zero, List.nil_append, List.append_nil] at hw
            have hw' : codec_emit_lz4_write_plan_loop_typed (aU8VecMakeTyped sz 0) 0 src plan 0 n_toks 0 =
                       lz4PlanBytes src plan 0 n_toks.toNat 0 := by
              simpa only [hnt_n, Int.natCast_zero] using hw
            rw [hw']
            unfold lz4WireDecode
            have hdec' := hdec none (fun _ => trivial) hfin_prop
            rw [List.take_zero] at hdec'
            exact hdec'
          · have hlast_t : (!(decide (aI32VecRefTyped plan ((n_toks - 1) * 3 + 1) = 0) &&
                              decide (aI32VecRefTyped plan ((n_toks - 1) * 3 + 2) = 0))) = true := by
              rw [Bool.eq_false_iff.mpr hlast_dm]; rfl
            simp only [hlast_t, ↓reduceDIte] at hok_c; cases hok_c
        · have hbase_t : (!((((decide ((src.length : Int) ≤ 66844990)) && (decide (n_toks ≥ 1))) &&
                              (decide (n_toks ≤ Int.fdiv (plan.length : Int) 3))) &&
                             (decide (n_toks * 3 = (plan.length : Int))))) = true := by
            rw [Bool.eq_false_iff.mpr hbase]; rfl
          simp only [hbase_t, ↓reduceDIte] at hok_c; cases hok_c
      · simp only [hsz_ok, ↓reduceDIte]; exact lz4_lit_only_roundtrip src hb hn
    · simp only [hok, ↓reduceDIte]; exact lz4_lit_only_roundtrip src hb hn
  · simp only [hnt1, ↓reduceDIte, Bool.false_eq_true]; exact lz4_lit_only_roundtrip src hb hn

/-- Direct `_typed` nonzero-buffer writer theorem verifying terminating `0` byte overwrite at `rem = 255`. -/
theorem extracted_lz4_write_ext_255_nonzero :
    codec_emit_lz4_write_ext_typed [42, 42] 0 255 = [255, 0] := by
  unfold codec_emit_lz4_write_ext_typed
  simp only [aU8VecLenTyped, aU8VecSetTyped, aU8Wrap]
  unfold codec_emit_lz4_write_ext_typed
  simp [aU8VecLenTyped, aU8VecSetTyped, aU8Wrap]

/-- Proves directly on `codec_emit_lz4_plan_size_loop_typed` that for EVERY valid multi-token
    LZ4 plan (`lz4-plan-valid? = true`) over `src` (`src.length <= 66,844,990`), the exact
    preallocated buffer size `sz` equals `(lz4PlanBytes src plan 0 n_toks 0).length` and satisfies
    `1 <= sz <= src.length + src.length / 255 + 2 <= 67,107,129 < 67,108,864`. -/
theorem extracted_lz4_size_exact_and_bounded (src plan : List Int) (n_toks : Int)
    (hb : BytesInRange src) (hnt1 : n_toks ≥ 1)
    (hvalid : codec_emit_lz4_plan_valid_p_typed src plan n_toks = true) :
    let sz := codec_emit_lz4_plan_size_loop_typed plan 0 n_toks 0 (by omega)
    1 ≤ sz ∧
    sz = ((lz4PlanBytes src plan 0 n_toks.toNat 0).length : Int) ∧
    sz ≤ (src.length : Int) + (src.length : Int) / 255 + 2 ∧
    sz ≤ 67107129 ∧
    sz < 67108864 := by
  unfold codec_emit_lz4_plan_valid_p_typed at hvalid
  dsimp only [aU8VecLenTyped, aI32VecLenTyped] at hvalid
  have hok_c : (if _h : (!((((decide ((src.length : Int) ≤ 66844990)) && (decide (n_toks ≥ 1))) &&
                            (decide (n_toks ≤ Int.fdiv (plan.length : Int) 3))) &&
                           (decide (n_toks * 3 = (plan.length : Int))))) = true then false
                else
                  if _h : (!((((((decide ((n_toks - 1) * 3 ≥ 0)) && (decide ((n_toks - 1) * 3 < (plan.length : Int)))) &&
                                 (decide ((n_toks - 1) * 3 + 1 ≥ 0))) && (decide ((n_toks - 1) * 3 + 1 < (plan.length : Int)))) &&
                                (decide ((n_toks - 1) * 3 + 2 ≥ 0))) && (decide ((n_toks - 1) * 3 + 2 < (plan.length : Int))))) = true then false
                  else
                    if _h : (!((decide (aI32VecRefTyped plan ((n_toks - 1) * 3 + 1) = 0)) &&
                               (decide (aI32VecRefTyped plan ((n_toks - 1) * 3 + 2) = 0)))) = true then false
                    else
                      if _h : n_toks = 1 then
                        if _h : aI32VecRefTyped plan ((n_toks - 1) * 3) = (src.length : Int) then
                          decide (codec_emit_validate_plan_loop_typed src (src.length : Int) plan 0 n_toks 0 65535 4 66844990 true (by omega) = (src.length : Int))
                        else false
                      else
                        if _h : (!((decide ((n_toks - 2) * 3 + 2 ≥ 0)) && (decide ((n_toks - 2) * 3 + 2 < (plan.length : Int))))) = true then false
                        else
                          if _h : aI32VecRefTyped plan ((n_toks - 1) * 3) ≥ 5 then
                            if _h : aI32VecRefTyped plan ((n_toks - 2) * 3 + 2) ≥ 4 then
                              if _h : aI32VecRefTyped plan ((n_toks - 2) * 3 + 2) ≤ (src.length : Int) - aI32VecRefTyped plan ((n_toks - 1) * 3) then
                                if _h : aI32VecRefTyped plan ((n_toks - 1) * 3) + aI32VecRefTyped plan ((n_toks - 2) * 3 + 2) ≥ 12 then
                                  decide (codec_emit_validate_plan_loop_typed src (src.length : Int) plan 0 n_toks 0 65535 4 66844990 true (by omega) = (src.length : Int))
                                else false
                              else false
                            else false
                          else false) = true := hvalid
  by_cases hbase : ((((decide ((src.length : Int) ≤ 66844990)) && (decide (n_toks ≥ 1))) &&
                     (decide (n_toks ≤ Int.fdiv (plan.length : Int) 3))) &&
                    (decide (n_toks * 3 = (plan.length : Int)))) = true
  · have hbt : (!((((decide ((src.length : Int) ≤ 66844990)) && (decide (n_toks ≥ 1))) &&
                    (decide (n_toks ≤ Int.fdiv (plan.length : Int) 3))) &&
                   (decide (n_toks * 3 = (plan.length : Int))))) = false := by rw [hbase]; rfl
    simp only [hbt, Bool.false_eq_true, ↓reduceDIte] at hok_c
    simp only [Bool.and_eq_true, decide_eq_true_eq] at hbase
    obtain ⟨⟨⟨hn, _⟩, _⟩, hplen⟩ := hbase
    have hnt_n : (n_toks.toNat : Int) = n_toks := by omega
    have hplen' : (n_toks.toNat : Int) * 3 = (plan.length : Int) := by rw [hnt_n]; exact hplen
    have hk_ok : ((((((decide ((n_toks - 1) * 3 ≥ 0)) && (decide ((n_toks - 1) * 3 < (plan.length : Int)))) &&
                     (decide ((n_toks - 1) * 3 + 1 ≥ 0))) && (decide ((n_toks - 1) * 3 + 1 < (plan.length : Int)))) &&
                    (decide ((n_toks - 1) * 3 + 2 ≥ 0))) && (decide ((n_toks - 1) * 3 + 2 < (plan.length : Int)))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; exact ⟨⟨⟨⟨⟨by omega, by omega⟩, by omega⟩, by omega⟩, by omega⟩, by omega⟩
    have hk_f : (!((((((decide ((n_toks - 1) * 3 ≥ 0)) && (decide ((n_toks - 1) * 3 < (plan.length : Int)))) &&
                      (decide ((n_toks - 1) * 3 + 1 ≥ 0))) && (decide ((n_toks - 1) * 3 + 1 < (plan.length : Int)))) &&
                     (decide ((n_toks - 1) * 3 + 2 ≥ 0))) && (decide ((n_toks - 1) * 3 + 2 < (plan.length : Int))))) = false := by
      rw [hk_ok]; rfl
    simp only [hk_f, Bool.false_eq_true, ↓reduceDIte] at hok_c
    by_cases hlast : (decide (aI32VecRefTyped plan ((n_toks - 1) * 3 + 1) = 0) &&
                      decide (aI32VecRefTyped plan ((n_toks - 1) * 3 + 2) = 0)) = true
    · have hlf : (!(decide (aI32VecRefTyped plan ((n_toks - 1) * 3 + 1) = 0) &&
                    decide (aI32VecRefTyped plan ((n_toks - 1) * 3 + 2) = 0))) = false := by rw [hlast]; rfl
      simp only [hlf, Bool.false_eq_true, ↓reduceDIte] at hok_c
      have hval : codec_emit_validate_plan_loop_typed src (src.length : Int) plan 0 (n_toks.toNat : Int) 0
                    65535 4 66844990 true (by omega) = (src.length : Int) := by
        by_cases h1 : n_toks = 1
        · simp only [h1, ↓reduceDIte] at hok_c
          by_cases hll : aI32VecRefTyped plan ((1 - 1) * 3) = (src.length : Int)
          · simp only [hll, ↓reduceDIte, decide_eq_true_eq] at hok_c
            have h1n : (n_toks.toNat : Int) = 1 := by omega
            simpa only [h1n] using hok_c
          · simp only [hll, ↓reduceDIte] at hok_c; cases hok_c
        · simp only [h1, ↓reduceDIte] at hok_c
          have hpk : (decide ((n_toks - 2) * 3 + 2 ≥ 0) && decide ((n_toks - 2) * 3 + 2 < (plan.length : Int))) = true := by
            simp only [Bool.and_eq_true, decide_eq_true_eq]; exact ⟨by omega, by omega⟩
          have hpkf : (!(decide ((n_toks - 2) * 3 + 2 ≥ 0) && decide ((n_toks - 2) * 3 + 2 < (plan.length : Int)))) = false := by
            rw [hpk]; rfl
          simp only [hpkf, Bool.false_eq_true, ↓reduceDIte] at hok_c
          by_cases c1 : aI32VecRefTyped plan ((n_toks - 1) * 3) ≥ 5
          · simp only [c1, ↓reduceDIte] at hok_c
            by_cases c2 : aI32VecRefTyped plan ((n_toks - 2) * 3 + 2) ≥ 4
            · simp only [c2, ↓reduceDIte] at hok_c
              by_cases c3 : aI32VecRefTyped plan ((n_toks - 2) * 3 + 2) ≤ (src.length : Int) - aI32VecRefTyped plan ((n_toks - 1) * 3)
              · simp only [c3, ↓reduceDIte] at hok_c
                by_cases c4 : aI32VecRefTyped plan ((n_toks - 1) * 3) + aI32VecRefTyped plan ((n_toks - 2) * 3 + 2) ≥ 12
                · simp only [c4, ↓reduceDIte, decide_eq_true_eq] at hok_c
                  simpa only [hnt_n] using hok_c
                · simp only [c4, ↓reduceDIte] at hok_c; cases hok_c
              · simp only [c3, ↓reduceDIte] at hok_c; cases hok_c
            · simp only [c2, ↓reduceDIte] at hok_c; cases hok_c
          · simp only [c1, ↓reduceDIte] at hok_c; cases hok_c
      have hmain := lz4_plan_write_and_decode src plan hb n_toks.toNat hplen'
        n_toks.toNat 0 0 (by omega) (by omega) hval (by omega)
      obtain ⟨hsz1, hlin, hlen, _, _⟩ := hmain
      have hsz_eq : codec_emit_lz4_plan_size_loop_typed plan 0 n_toks 0 (by omega) =
                    codec_emit_lz4_plan_size_loop_typed plan 0 (n_toks.toNat : Int) 0 (by omega) := by
        simp only [hnt_n]
      dsimp only
      rw [hsz_eq]
      simp only [Nat.sub_zero] at hlin
      simp only [Int.natCast_zero] at hsz1 hlin hlen
      rw [hlen] at hsz1 hlin ⊢
      refine ⟨hsz1, rfl, by omega, by omega, by omega⟩
    · have hlt : (!(decide (aI32VecRefTyped plan ((n_toks - 1) * 3 + 1) = 0) &&
                    decide (aI32VecRefTyped plan ((n_toks - 1) * 3 + 2) = 0))) = true := by
        rw [Bool.eq_false_iff.mpr hlast]; rfl
      simp only [hlt, ↓reduceDIte] at hok_c; cases hok_c
  · have hbt : (!((((decide ((src.length : Int) ≤ 66844990)) && (decide (n_toks ≥ 1))) &&
                    (decide (n_toks ≤ Int.fdiv (plan.length : Int) 3))) &&
                   (decide (n_toks * 3 = (plan.length : Int))))) = true := by
      rw [Bool.eq_false_iff.mpr hbase]; rfl
    simp only [hbt, ↓reduceDIte] at hok_c; cases hok_c

/-! ## Section 5: 61-bit `AVal` Wraparound Rejection Bridge (Kills Mutant `M4`) -/

private theorem wrap_eq_self (x : Int) (hlo : -(2 ^ 60 : Int) ≤ x) (hhi : x < 2 ^ 60) :
    aFxWrap x = x := by
  show (if x % 2305843009213693952 ≥ 1152921504606846976 then
          x % 2305843009213693952 - 2305843009213693952
        else x % 2305843009213693952) = x
  split <;> omega

/-- Proves the 61-bit `AVal` model of `check-lit-span` rejects `pos = 10, lit_len = 2^60 - 1`
    under `aFxWrap` semantics without wraparound acceptance (dual-oracle witness for `M4`). -/
theorem aval_check_lit_span_no_wrap [AValModel] :
    codec_emit_check_lit_span (AVal.int 100) (AVal.int 10) (AVal.int (2 ^ 60 - 1)) = AVal.nil := by
  unfold codec_emit_check_lit_span
  have h1 : aSub (AVal.int 100) (AVal.int 10) = AVal.int 90 := by
    simp [aSub, aFxSubInt, wrap_eq_self]
  simp [aGe, aLe, aBool, aTruth, aGuard, aRet61, aIn61, h1]

/-! ## Section 6: Zstd RFC 8878 Atomic Repeat-Offset & Block-Budget Theorems -/

/-- Independent RFC 8878 Section 3.1.1.5 match distance specification (never references extracted code). -/
def rfc8878Dist (ll off_val r1 r2 r3 : Int) : Int :=
  if off_val ≤ 0 then 0
  else if off_val > 3 then off_val - 3
  else if ll = 0 then
    if off_val = 1 then r2
    else if off_val = 2 then r3
    else r1 - 1
  else
    if off_val = 1 then r1
    else if off_val = 2 then r2
    else r3

/-- Non-circular bridge proving extracted `zstd-resolve-dist` matches independent RFC 8878 §3.1.1.5 spec for all inputs. -/
theorem extracted_zstd_resolve_dist_rfc8878 (ll off_val r1 r2 r3 : Int) :
    codec_emit_zstd_resolve_dist_typed ll off_val r1 r2 r3 = rfc8878Dist ll off_val r1 r2 r3 := by
  unfold codec_emit_zstd_resolve_dist_typed rfc8878Dist
  by_cases h0 : off_val ≤ 0
  · simp [h0]
  · simp only [h0, ↓reduceDIte, ↓reduceIte]
    by_cases h3 : off_val > 3
    · simp [h3]
    · simp only [h3, ↓reduceDIte, ↓reduceIte]
      by_cases hl : ll = 0
      · simp only [hl, ↓reduceDIte, ↓reduceIte]
        by_cases h1 : off_val = 1 <;> by_cases h2 : off_val = 2 <;> simp [h1, h2]
      · simp only [hl, ↓reduceDIte, ↓reduceIte]
        by_cases h1 : off_val = 1 <;> by_cases h2 : off_val = 2 <;> simp [h1, h2]

theorem extracted_zstd_resolve_dist_nonpos_zero (ll off_val r1 r2 r3 : Int) (h : off_val ≤ 0) :
    codec_emit_zstd_resolve_dist_typed ll off_val r1 r2 r3 = 0 := by
  simp [codec_emit_zstd_resolve_dist_typed, h]

/-- Master Zstd RFC 8878 atomic transition theorem directly on `codec_emit_zstd_check_and_step_repeat_typed`:
    1. On acceptance (`res.pos >= 0`): enforces `blk_cap = min(win, 131072)`, exact independent
       RFC 8878 Section 3.1.1.5 distance (`rfc8878Dist`) & `(r1', r2', r3')` updates across all
       `ll > 0` and `ll == 0` cases, strictly positive repeat offsets `r1', r2', r3' >= 1`, exact
       block-budget invariant `0 <= rem_lits - ll <= rem_blk - ll - ml <= blk_cap`, and bit-exact
       `copyMatchBytewise` prefix reproduction.
    2. On any rejection (`res.pos < 0`): atomically returns `(ZstdSeqStep -1 r1 r2 r3)` with
       repeat-offset history strictly unchanged! -/
theorem extracted_zstd_atomic_step_rfc8878 (src : List Int) (hb : BytesInRange src)
    (pos ll off_val ml r1 r2 r3 win rem_blk rem_lits : Int) :
    let res := codec_emit_zstd_check_and_step_repeat_typed src pos ll off_val ml r1 r2 r3 win rem_blk rem_lits
    let blk_cap := if win < 131072 then win else 131072
    match res with
    | CodecEmitZstdseqstep.codec_emit_zstdseqstep npos nr1 nr2 nr3 =>
      (npos < 0 → npos = -1 ∧ nr1 = r1 ∧ nr2 = r2 ∧ nr3 = r3) ∧
      (npos ≥ 0 →
        1 ≤ win ∧ win ≤ 1073741824 ∧
        1 ≤ rem_blk ∧ rem_blk ≤ blk_cap ∧
        0 ≤ rem_lits ∧ rem_lits ≤ rem_blk ∧
        0 ≤ ll ∧ ll ≤ rem_lits ∧
        3 ≤ ml ∧ ml ≤ rem_blk - rem_lits ∧
        0 ≤ rem_lits - ll ∧ rem_lits - ll ≤ rem_blk - ll - ml ∧ rem_blk - ll - ml ≤ blk_cap ∧
        1 ≤ nr1 ∧ 1 ≤ nr2 ∧ 1 ≤ nr3 ∧
        npos = pos + ll + ml ∧
        nr1 = rfc8878Dist ll off_val r1 r2 r3 ∧
        nr2 = (if off_val = 1 ∧ ll > 0 then r2 else r1) ∧
        nr3 = (if (off_val = 1 ∧ ll > 0) ∨ (off_val = 2 ∧ ll > 0) ∨ (off_val = 1 ∧ ll = 0) then r3 else r2) ∧
        copyMatchBytewise (src.take (pos + ll).toNat) nr1.toNat ml.toNat =
          src.take (pos + ll + ml).toNat) := by
  dsimp only
  let blk_cap := if win < 131072 then win else 131072
  have hbc : (if _h : win < 131072 then win else 131072) = blk_cap := by
    dsimp only [blk_cap]; simp only [dite_eq_ite]
  have hrej : ∀ h : codec_emit_zstd_check_and_step_repeat_typed src pos ll off_val ml r1 r2 r3 win rem_blk rem_lits =
                    CodecEmitZstdseqstep.codec_emit_zstdseqstep (-1) r1 r2 r3,
      match codec_emit_zstd_check_and_step_repeat_typed src pos ll off_val ml r1 r2 r3 win rem_blk rem_lits with
      | CodecEmitZstdseqstep.codec_emit_zstdseqstep npos nr1 nr2 nr3 =>
        (npos < 0 → npos = -1 ∧ nr1 = r1 ∧ nr2 = r2 ∧ nr3 = r3) ∧
        (npos ≥ 0 →
          1 ≤ win ∧ win ≤ 1073741824 ∧
          1 ≤ rem_blk ∧ rem_blk ≤ blk_cap ∧
          0 ≤ rem_lits ∧ rem_lits ≤ rem_blk ∧
          0 ≤ ll ∧ ll ≤ rem_lits ∧
          3 ≤ ml ∧ ml ≤ rem_blk - rem_lits ∧
          0 ≤ rem_lits - ll ∧ rem_lits - ll ≤ rem_blk - ll - ml ∧ rem_blk - ll - ml ≤ blk_cap ∧
          1 ≤ nr1 ∧ 1 ≤ nr2 ∧ 1 ≤ nr3 ∧
          npos = pos + ll + ml ∧
          nr1 = rfc8878Dist ll off_val r1 r2 r3 ∧
          nr2 = (if off_val = 1 ∧ ll > 0 then r2 else r1) ∧
          nr3 = (if (off_val = 1 ∧ ll > 0) ∨ (off_val = 2 ∧ ll > 0) ∨ (off_val = 1 ∧ ll = 0) then r3 else r2) ∧
          copyMatchBytewise (src.take (pos + ll).toNat) nr1.toNat ml.toNat =
            src.take (pos + ll + ml).toNat) := by
    intro h; rw [h]; exact ⟨fun _ => ⟨rfl, rfl, rfl, rfl⟩, fun h0 => by omega⟩
  by_cases hpre : (1 ≤ win ∧ win ≤ 1073741824 ∧ 1 ≤ rem_blk ∧ rem_blk ≤ blk_cap ∧
                   0 ≤ rem_lits ∧ rem_lits ≤ rem_blk ∧ 1 ≤ r1 ∧ 1 ≤ r2 ∧ 1 ≤ r3 ∧
                   1 ≤ off_val ∧ off_val ≤ 1073741827 ∧
                   codec_emit_check_lit_span_typed (src.length : Int) pos ll = true ∧
                   ll ≤ rem_lits)
  · obtain ⟨hwin1, hwinhi, hrb1, hrbcap, hrl0, hrlrb, hr1, hr2, hr3, hov1, hovhi, hlit, hll_rl⟩ := hpre
    have ⟨_, hp0, _, hll0, _⟩ := (extracted_check_lit_span_iff _ _ _).mp hlit
    by_cases hbody : (∃ (hml0 : ml ≥ 0),
                      codec_emit_check_match_meta_typed (src.length : Int) (pos + ll)
                        (codec_emit_zstd_resolve_dist_typed ll off_val r1 r2 r3) ml win 3 blk_cap = true ∧
                      ml ≤ rem_blk - rem_lits ∧
                      codec_emit_bytes_match_at_p_typed src (pos + ll)
                        (codec_emit_zstd_resolve_dist_typed ll off_val r1 r2 r3) ml hml0 = true)
    · obtain ⟨hml0, hmeta, hml_res, hbm⟩ := hbody
      have ⟨_, _, _, hd1, hdp, hdw, hml3, _, hml_hi⟩ :=
        (extracted_check_match_meta_iff _ _ _ _ _ _ _).mp hmeta
      have hres : codec_emit_zstd_check_and_step_repeat_typed src pos ll off_val ml r1 r2 r3 win rem_blk rem_lits =
                  CodecEmitZstdseqstep.codec_emit_zstdseqstep (pos + ll + ml)
                    (codec_emit_zstd_next_r1_typed ll off_val r1 r2 r3)
                    (codec_emit_zstd_next_r2_typed ll off_val r1 r2)
                    (codec_emit_zstd_next_r3_typed ll off_val r2 r3) := by
        unfold codec_emit_zstd_check_and_step_repeat_typed aU8VecLenTyped
        rw [Int.ofNat_eq_natCast]
        dsimp only
        rw [hbc]
        have h1 : win ≥ 1 := by omega
        have h2 : win ≤ 1073741824 := by omega
        have h3 : rem_blk ≥ 1 := by omega
        have h4 : rem_blk ≤ blk_cap := by omega
        have h5 : rem_lits ≥ 0 := by omega
        have h6 : rem_lits ≤ rem_blk := by omega
        have h7 : r1 ≥ 1 := by omega
        have h8 : r2 ≥ 1 := by omega
        have h9 : r3 ≥ 1 := by omega
        have h10 : off_val ≥ 1 := by omega
        have h11 : off_val ≤ 1073741827 := by omega
        have h12 : decide (ll ≤ rem_lits) = true := decide_eq_true hll_rl
        simp only [h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11, hlit, h12, Bool.not_true,
                   Bool.false_eq_true, hmeta, hml_res, hml0, hbm, ↓reduceDIte]
      rw [hres]
      dsimp only
      refine ⟨fun h => absurd h (by omega), fun _ => ?_⟩
      have hnr1 : codec_emit_zstd_next_r1_typed ll off_val r1 r2 r3 =
                  codec_emit_zstd_resolve_dist_typed ll off_val r1 r2 r3 := rfl
      have hnr1_spec : codec_emit_zstd_next_r1_typed ll off_val r1 r2 r3 =
                       rfc8878Dist ll off_val r1 r2 r3 := by
        rw [hnr1]; exact extracted_zstd_resolve_dist_rfc8878 ll off_val r1 r2 r3
      have hnr2 : codec_emit_zstd_next_r2_typed ll off_val r1 r2 =
                  (if off_val = 1 ∧ ll > 0 then r2 else r1) := by
        unfold codec_emit_zstd_next_r2_typed
        by_cases h1 : off_val = 1 <;> by_cases h2 : ll > 0 <;> simp [h1, h2]
      have hnr3 : codec_emit_zstd_next_r3_typed ll off_val r2 r3 =
                  (if (off_val = 1 ∧ ll > 0) ∨ (off_val = 2 ∧ ll > 0) ∨ (off_val = 1 ∧ ll = 0) then r3 else r2) := by
        unfold codec_emit_zstd_next_r3_typed
        by_cases h1 : off_val = 1 <;> by_cases h2 : off_val = 2 <;> by_cases h3 : ll > 0 <;> by_cases h4 : ll = 0 <;> simp [h1, h2, h3, h4]
      have hcopy : copyMatchBytewise (src.take (pos + ll).toNat)
                     (codec_emit_zstd_resolve_dist_typed ll off_val r1 r2 r3).toNat ml.toNat =
                   src.take (pos + ll + ml).toNat := by
        have hbm' : codec_emit_bytes_match_at_p_typed src ((pos + ll).toNat : Int)
            ((codec_emit_zstd_resolve_dist_typed ll off_val r1 r2 r3).toNat : Int) (ml.toNat : Int) = true := by
          have e1 : ((pos + ll).toNat : Int) = pos + ll := by omega
          have e2 : ((codec_emit_zstd_resolve_dist_typed ll off_val r1 r2 r3).toNat : Int) =
                    codec_emit_zstd_resolve_dist_typed ll off_val r1 r2 r3 := by omega
          have e3 : (ml.toNat : Int) = ml := by omega
          simpa only [e1, e2, e3] using hbm
        have hc := extracted_bytes_match_periodic_exact src hb (pos + ll).toNat
          (codec_emit_zstd_resolve_dist_typed ll off_val r1 r2 r3).toNat ml.toNat
          (by omega) (by omega) (by omega) hbm'
        have e4 : (pos + ll).toNat + ml.toNat = (pos + ll + ml).toNat := by omega
        simpa [e4] using hc
      refine ⟨hwin1, hwinhi, hrb1, hrbcap, hrl0, hrlrb, hll0, hll_rl, hml3, hml_res,
              by omega, by omega, by omega, by rw [hnr1]; exact hd1,
              by rw [hnr2]; split <;> omega, by rw [hnr3]; split <;> omega,
              rfl, hnr1_spec, hnr2, hnr3, ?_⟩
      simpa [hnr1] using hcopy
    · apply hrej
      unfold codec_emit_zstd_check_and_step_repeat_typed aU8VecLenTyped
      rw [Int.ofNat_eq_natCast]; dsimp only; rw [hbc]
      have h1 : win ≥ 1 := by omega
      have h2 : win ≤ 1073741824 := by omega
      have h3 : rem_blk ≥ 1 := by omega
      have h4 : rem_blk ≤ blk_cap := by omega
      have h5 : rem_lits ≥ 0 := by omega
      have h6 : rem_lits ≤ rem_blk := by omega
      have h7 : r1 ≥ 1 := by omega
      have h8 : r2 ≥ 1 := by omega
      have h9 : r3 ≥ 1 := by omega
      have h10 : off_val ≥ 1 := by omega
      have h11 : off_val ≤ 1073741827 := by omega
      have h12 : decide (ll ≤ rem_lits) = true := decide_eq_true hll_rl
      simp only [h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11, hlit, h12, Bool.not_true,
                 Bool.false_eq_true, ↓reduceDIte]
      by_cases hm : codec_emit_check_match_meta_typed (src.length : Int) (pos + ll)
                      (codec_emit_zstd_resolve_dist_typed ll off_val r1 r2 r3) ml win 3 blk_cap = true
      · simp only [hm, ↓reduceDIte]
        by_cases hmr : ml ≤ rem_blk - rem_lits
        · simp only [hmr, ↓reduceDIte]
          by_cases hm0 : ml ≥ 0
          · simp only [hm0, ↓reduceDIte]
            have hbmf : codec_emit_bytes_match_at_p_typed src (pos + ll)
                          (codec_emit_zstd_resolve_dist_typed ll off_val r1 r2 r3) ml hm0 = false := by
              cases hb0 : codec_emit_bytes_match_at_p_typed src (pos + ll)
                            (codec_emit_zstd_resolve_dist_typed ll off_val r1 r2 r3) ml hm0
              · rfl
              · exfalso; exact hbody ⟨hm0, hm, hmr, hb0⟩
            simp only [hbmf, Bool.false_eq_true, ↓reduceDIte]
          · simp only [hm0, ↓reduceDIte, Bool.false_eq_true]
        · simp only [hmr, ↓reduceDIte, Bool.false_eq_true]
      · simp only [hm, ↓reduceDIte, Bool.false_eq_true]
  · apply hrej
    unfold codec_emit_zstd_check_and_step_repeat_typed aU8VecLenTyped
    rw [Int.ofNat_eq_natCast]; dsimp only; rw [hbc]
    have hpre_f : (if _h : win ≥ 1 then if _h : win ≤ 1073741824 then if _h : rem_blk ≥ 1 then
                   if _h : rem_blk ≤ blk_cap then if _h : rem_lits ≥ 0 then if _h : rem_lits ≤ rem_blk then
                   if _h : r1 ≥ 1 then if _h : r2 ≥ 1 then if _h : r3 ≥ 1 then
                   if _h : off_val ≥ 1 then if _h : off_val ≤ 1073741827 then
                   if _h : codec_emit_check_lit_span_typed (src.length : Int) pos ll = true then
                     decide (ll ≤ rem_lits)
                   else false else false else false else false else false else false
                   else false else false else false else false else false else false) = false := by
      by_cases h1 : win ≥ 1
      · simp only [h1, ↓reduceDIte]
        by_cases h2 : win ≤ 1073741824
        · simp only [h2, ↓reduceDIte]
          by_cases h3 : rem_blk ≥ 1
          · simp only [h3, ↓reduceDIte]
            by_cases h4 : rem_blk ≤ blk_cap
            · simp only [h4, ↓reduceDIte]
              by_cases h5 : rem_lits ≥ 0
              · simp only [h5, ↓reduceDIte]
                by_cases h6 : rem_lits ≤ rem_blk
                · simp only [h6, ↓reduceDIte]
                  by_cases h7 : r1 ≥ 1
                  · simp only [h7, ↓reduceDIte]
                    by_cases h8 : r2 ≥ 1
                    · simp only [h8, ↓reduceDIte]
                      by_cases h9 : r3 ≥ 1
                      · simp only [h9, ↓reduceDIte]
                        by_cases h10 : off_val ≥ 1
                        · simp only [h10, ↓reduceDIte]
                          by_cases h11 : off_val ≤ 1073741827
                          · simp only [h11, ↓reduceDIte]
                            by_cases h12 : codec_emit_check_lit_span_typed (src.length : Int) pos ll = true
                            · simp only [h12, ↓reduceDIte]
                              exact decide_eq_false (fun h13 => hpre ⟨by omega, by omega, by omega, by omega, by omega, by omega,
                                                                      by omega, by omega, by omega, by omega, by omega, h12, h13⟩)
                            · simp only [h12, Bool.false_eq_true, ↓reduceDIte]
                          · simp only [h11, ↓reduceDIte]
                        · simp only [h10, ↓reduceDIte]
                      · simp only [h9, ↓reduceDIte]
                    · simp only [h8, ↓reduceDIte]
                  · simp only [h7, ↓reduceDIte]
                · simp only [h6, ↓reduceDIte]
              · simp only [h5, ↓reduceDIte]
            · simp only [h4, ↓reduceDIte]
          · simp only [h3, ↓reduceDIte]
        · simp only [h2, ↓reduceDIte]
      · simp only [h1, ↓reduceDIte]
    rw [hpre_f]; rfl

/-! ## Section 7: Concrete Bad-Token Rejection & Mutation Witnesses (`M1..M14`) -/

/-- Direct concrete rejection witnesses covering every invalid token class and every semantic mutant `M1..M14`. -/
theorem extracted_bad_tokens_rejected :
    -- M1: dist = 0 with ml > 0 rejected (while dist = 0, ml = 0 stays valid)
    codec_emit_check_match_meta_typed 16 8 0 4 65535 4 16 = false ∧
    codec_emit_check_seq_token_typed [65, 65, 65, 65] 0 4 0 0 65535 4 16 = 4 ∧
    -- M2: dist > pos rejected
    codec_emit_check_match_meta_typed 16 4 5 4 65535 4 16 = false ∧
    -- M3: dist > max-win rejected
    codec_emit_check_match_meta_typed 100 50 40 4 32 4 100 = false ∧
    -- M5: ignored trailing plan slots rejected
    codec_emit_checked_plan_valid_p_typed [65, 65, 65, 65] [4, 0, 0, 99] 1 65535 4 16 16 = false ∧
    -- M6: single-byte mismatch on final byte of overlapping RLE match rejected
    codec_emit_bytes_match_at_p_typed [65, 65, 65, 66] 1 1 3 = false ∧
    -- M7: non-final (0, 0, 0) no-op token rejected in generic checked-plan-valid?
    codec_emit_checked_plan_valid_p_typed [65, 65, 65, 65] [0, 0, 0, 4, 0, 0] 2 65535 4 16 16 = false ∧
    -- M8: LZ4 < 5 trailing literals rejected
    codec_emit_lz4_plan_valid_p_typed (List.replicate 16 65) [4, 4, 8, 4, 0, 0] 2 = false ∧
    -- M9: LZ4 < 12 bytes from last match start rejected
    codec_emit_lz4_plan_valid_p_typed (List.replicate 15 65) [4, 4, 5, 6, 0, 0] 2 = false ∧
    -- M10: LE16 offset encoding byte order `(lo, hi)` verified on dist = 258 = 2 + 256*1
    lz4WireDecode (codec_emit_checked_emit_lz4_u8_typed (List.replicate 280 65) [260, 258, 10, 10, 0, 0] 2)
      = some (List.replicate 280 65) ∧
    -- M11: rem = 255 wire round-trip (270 literals -> [240, 255, 0, ...])
    lz4WireDecode (codec_emit_checked_emit_lz4_u8_typed (List.replicate 270 65) [270, 0, 0] 1)
      = some (List.replicate 270 65) ∧
    -- M12: Zstd blk-cap = min(win, 131072) rejects rem_blk = 1025 when win = 1024
    codec_emit_zstd_check_and_step_repeat_typed [65, 65, 65, 65] 0 1 4 3 1 4 8 1024 1025 1
      = CodecEmitZstdseqstep.codec_emit_zstdseqstep (-1) 1 4 8 ∧
    -- M13: Zstd off-val <= 0 returns 0
    codec_emit_zstd_resolve_dist_typed 1 0 1 4 8 = 0 ∧
    -- M14: Zstd trailing-literal reservation rejects ml = 1024 when rem_blk = 1024, rem_lits = 1
    codec_emit_zstd_check_and_step_repeat_typed (List.replicate 1025 65) 0 1 4 1024 1 4 8 1024 1024 1
      = CodecEmitZstdseqstep.codec_emit_zstdseqstep (-1) 1 4 8 ∧
    -- M15: RFC 8878 ll == 0, off_val == 1 resolves to r2 (not r1)
    codec_emit_zstd_resolve_dist_typed 0 1 1 4 8 = 4 ∧
    -- RFC 8878 ll == 0, off_val == 3, r1 == 1 yields dist = 0 -> rejected atomically
    codec_emit_zstd_check_and_step_repeat_typed [65, 65, 65, 65] 1 0 3 3 1 4 8 1024 1024 0
      = CodecEmitZstdseqstep.codec_emit_zstdseqstep (-1) 1 4 8 := by
  refine ⟨by rfl, by rfl, by rfl, by rfl, by rfl, ?_, ?_, by rfl, by rfl, ?_, ?_, ?_, by rfl, ?_, by rfl, ?_⟩
  · -- M6: killed directly via `bytes_match_at_implies_eq` (src[3] = 66 != src[2] = 65)
    cases h : codec_emit_bytes_match_at_p_typed [65, 65, 65, 66] 1 1 3
    · rfl
    · have h2 := bytes_match_at_implies_eq [65, 65, 65, 66]
        (by intro b hb; simp at hb; rcases hb with rfl | rfl <;> omega)
        3 1 1 (by omega) (by omega) (by simp) h 2 (by omega)
      simp at h2
  · -- M7: 1-step unfold of checked-plan-valid? -> validate-plan-loop
    unfold codec_emit_checked_plan_valid_p_typed codec_emit_validate_plan_loop_typed
    simp only [aU8VecLenTyped, aI32VecLenTyped, aI32VecRefTyped, aI32Wrap, codec_emit_valid_bounds_p_typed]
    decide
  · exact lz4_wire_roundtrip_exact (List.replicate 280 65) [260, 258, 10, 10, 0, 0] 2
      (by intro b hb; rw [List.mem_replicate] at hb; obtain ⟨_, rfl⟩ := hb; omega)
      (by simp only [List.length_replicate]; omega)
  · exact lz4_wire_roundtrip_exact (List.replicate 270 65) [270, 0, 0] 1
      (by intro b hb; rw [List.mem_replicate] at hb; obtain ⟨_, rfl⟩ := hb; omega)
      (by simp only [List.length_replicate]; omega)
  · unfold codec_emit_zstd_check_and_step_repeat_typed
    simp only [aU8VecLenTyped, codec_emit_check_lit_span_typed, codec_emit_zstd_resolve_dist_typed,
               codec_emit_check_match_meta_typed]
    rfl
  · unfold codec_emit_zstd_check_and_step_repeat_typed
    have hlen1025 : aU8VecLenTyped (List.replicate 1025 65) = 1025 := by
      simp only [aU8VecLenTyped, List.length_replicate]; rfl
    rw [hlen1025]
    simp only [codec_emit_check_lit_span_typed, codec_emit_zstd_resolve_dist_typed,
               codec_emit_check_match_meta_typed]
    rfl
  · unfold codec_emit_zstd_check_and_step_repeat_typed
    simp only [aU8VecLenTyped, codec_emit_check_lit_span_typed, codec_emit_zstd_resolve_dist_typed,
               codec_emit_check_match_meta_typed]
    rfl

#print axioms extracted_check_lit_span_iff
#print axioms extracted_check_match_meta_iff
#print axioms extracted_bytes_match_periodic_exact
#print axioms extracted_check_seq_token_preserves_prefix
#print axioms lz4_wire_roundtrip_exact
#print axioms extracted_lz4_size_exact_and_bounded
#print axioms extracted_lz4_write_ext_255_nonzero
#print axioms aval_check_lit_span_no_wrap
#print axioms extracted_zstd_resolve_dist_rfc8878
#print axioms extracted_zstd_resolve_dist_nonpos_zero
#print axioms extracted_zstd_atomic_step_rfc8878
#print axioms extracted_bad_tokens_rejected

end CodecEmitProof
