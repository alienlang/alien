-- @alien-proof: proof-of-extracted
-- Mechanically checked Lean 4.36.0 (Init-only, 0 sorry) formal proofs for the clean-room
-- heuristic-vs-checked-emitter verification split (`lib/codec_emit.aln` -> `CodecEmitExtracted.lean`).
-- Attribution: clean-room architectural pattern inspired by `anthropics/rattle`.
import AlienPrelude
import AlienTypedPrelude
import AlienSimp
import CodecEmitExtracted

namespace CodecEmitProof

open AlienPrelude AlienTypedPrelude AlienSimp CodecEmitExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false
def BytesInRange (src : List Int) : Prop := forall b, List.Mem b src -> 0 <= b /\ b <= 255
private theorem getElem_br {src : List Int} (hb : BytesInRange src) {i : Nat} (hi : i < src.length) :
    0 <= src[i] /\ src[i] <= 255 := hb src[i] (List.getElem_mem hi)
private theorem u8Len_n (xs : List Int) : aU8VecLenTyped xs = (xs.length : Int) := Int.ofNat_eq_natCast _
private theorem i32Len_n (xs : List Int) : aI32VecLenTyped xs = (xs.length : Int) := Int.ofNat_eq_natCast _
private theorem u8Ref_eq {src : List Int} (hb : BytesInRange src) {i : Nat} (hi : i < src.length) :
    aU8VecRefTyped src (i : Int) = src[i] := by
  unfold aU8VecRefTyped
  simp only [show Not ((i : Int) < 0)
    by omega, ite_false, Int.toNat_natCast, List.getElem?_eq_getElem hi, Option.getD_some]
  exact alien_u8Wrap_of_range (getElem_br hb hi).1 (getElem_br hb hi).2
private theorem u8Set_eq (xs : List Int) {i : Nat} {v : Int} (h0 : 0 <= v) (h1 : v <= 255) :
    aU8VecSetTyped xs (i : Int) v = xs.set i v := by
  unfold aU8VecSetTyped
  simp only [show Not ((i : Int) < 0) by omega, ite_false, Int.toNat_natCast, alien_u8Wrap_of_range h0 h1]
private theorem set_append_mid (pre suf : List Int) (x y : Int) (mid : List Int) :
    (pre ++ x :: mid ++ suf).set pre.length y = pre ++ y :: mid ++ suf := by
  induction pre with
  | nil => simp
  | cons h t ih =>
    simp only [List.cons_append, List.length_cons, List.set_cons_succ]; exact congrArg (fun z => h :: z) ih
private theorem u8Set_mid_ite (pre suf : List Int) (x v : Int) (mid : List Int) (h0 : 0 <= v) (h1 : v <= 255) :
    (if _h : ((((decide ((pre.length : Int) >= 0)) &&
               (decide ((pre.length : Int) < aU8VecLenTyped (pre ++ x :: mid ++ suf)))) &&
              (decide (v >= 0))) && (decide (v <= 255))) = true
     then aU8VecSetTyped (pre ++ x :: mid ++ suf) (pre.length : Int) v else pre ++ x :: mid ++ suf) =
    (pre ++ [v]) ++ mid ++ suf := by
  have hc : ((((decide ((pre.length : Int) >= 0)) &&
      (decide ((pre.length : Int) < aU8VecLenTyped (pre ++ x :: mid ++ suf)))) &&
      (decide (v >= 0))) && (decide (v <= 255))) = true := by
    simp only [u8Len_n, Bool.and_eq_true, decide_eq_true_eq, List.length_append, List.length_cons]; omega
  simp only [hc, dite_true]; rw [u8Set_eq _ h0 h1, set_append_mid]; simp [List.append_assoc]
private theorem take_succ_eq {xs : List Int} {k : Nat} (hk : k < xs.length) : xs.take (k + 1) = xs.take k ++
  [xs[k]] := by
  rw [List.take_add_one, List.getElem?_eq_getElem hk, Option.toList_some]
private theorem take_drop_take {xs : List Int} {p len : Nat} (_h : p + len <= xs.length) :
    xs.take p ++ (xs.drop p).take len = xs.take (p + len) := by
  have h1 := (List.take_append_drop p (xs.take (p + len))).symm
  rw [h1, List.take_take, Nat.min_eq_left (by omega), List.drop_take, show p + len - p = len by omega]
private theorem split_len (xs : List Int) (n : Nat) (h : n <= xs.length) :
    Exists (fun a => Exists (fun b => xs = a ++ b /\ a.length = n /\ b.length = xs.length - n)) :=
  Exists.intro (xs.take n) (Exists.intro (xs.drop n)
    (And.intro (List.take_append_drop n xs).symm (And.intro (List.length_take_of_le h) List.length_drop)))
private theorem i32_idx3_ok {plan : List Int} {idx n_toks : Nat}
    (hp : (n_toks : Int) * 3 = (plan.length : Int)) (hi : idx < n_toks) :
    ((((((decide ((idx : Int) * 3 >= 0)) && (decide ((idx : Int) * 3 < aI32VecLenTyped plan))) &&
        (decide ((idx : Int) * 3 + 1 >= 0))) && (decide ((idx : Int) * 3 + 1 < aI32VecLenTyped plan))) &&
       (decide ((idx : Int) * 3 + 2 >= 0))) && (decide ((idx : Int) * 3 + 2 < aI32VecLenTyped plan))) = true := by
  simp only [i32Len_n, Bool.and_eq_true, decide_eq_true_eq]; omega
theorem extracted_check_lit_span_iff (n pos lit_len : Int) :
    codec_emit_check_lit_span_typed n pos lit_len = true <->
      (0 <= n /\ 0 <= pos /\ pos <= n /\ 0 <= lit_len /\ lit_len <= n - pos) := by
  simp only [codec_emit_check_lit_span_typed, Bool.and_eq_true, decide_eq_true_eq]; omega
theorem extracted_check_match_meta_iff (n pos dist ml max_win min_match max_match : Int) :
    codec_emit_check_match_meta_typed n pos dist ml max_win min_match max_match = true <->
      (0 <= n /\ 0 <= pos /\ pos <= n /\ 1 <= dist /\ dist <= pos /\ dist <= max_win /\
       min_match <= ml /\ ml <= max_match /\ ml <= n - pos) := by
  simp only [codec_emit_check_match_meta_typed, Bool.and_eq_true, decide_eq_true_eq]; omega
def copyMatchBytewise (out : List Int) (dist : Nat) : Nat -> List Int
  | 0 => out
  | rem + 1 => let b := out[out.length - dist]?.getD 0; copyMatchBytewise (out ++ [b]) dist rem
private theorem bytes_match_implies_eq (src : List Int) (hb : BytesInRange src) :
    forall (rem pos dist : Nat) (_hd : 1 <= dist) (_hdp : dist <= pos) (_hbd : pos + rem <= src.length),
      codec_emit_bytes_match_at_p_typed src (pos : Int) (dist : Int) (rem : Int) = true ->
      forall (k : Nat) (_hk : k < rem), src[pos + k]'(by omega) = src[pos + k - dist]'(by omega) := by
  intro rem; induction rem with
  | zero => intro _ _ _ _ _ _ k hk; omega
  | succ r ih =>
    intro pos dist hd hdp hbd hbm k hk; unfold codec_emit_bytes_match_at_p_typed at hbm
    have hprev : (pos : Int) - (dist : Int) = ((pos - dist : Nat) : Int) := by omega
    have hc : ((((decide ((pos : Int) >= 0)) && (decide ((pos : Int) < aU8VecLenTyped src))) &&
      (decide ((pos : Int) - (dist : Int) >= 0))) && (decide ((pos : Int) - (dist : Int) < aU8VecLenTyped src))) =
        true := by
      simp only [u8Len_n, Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [show Not (((r + 1 : Nat) : Int) <= 0) by omega, dite_false, hc, dite_true] at hbm
    rw [hprev, u8Ref_eq hb (by omega), u8Ref_eq hb (by omega)] at hbm
    split at hbm
    . rename_i heq; cases k with
      | zero => simpa using heq
      | succ k' =>
        have hbm' : codec_emit_bytes_match_at_p_typed src ((pos + 1 : Nat) : Int) (dist : Int) (r : Int) = true := by
          simpa only [show (pos : Int) + 1 = ((pos + 1 : Nat) : Int) by omega,
            show ((r + 1 : Nat) : Int) - 1 = (r : Int) by omega] using hbm
        simpa [show pos + 1 + k' = pos + (k' + 1) by omega, show pos + 1 + k' - dist = pos + (k' + 1) - dist by omega]
          using ih (pos + 1) dist hd (by omega) (by omega) hbm' k' (by omega)
    . cases hbm
private theorem copyMatch_exact (src : List Int) (dist : Nat) :
    forall (rem pos : Nat) (_hd : 1 <= dist) (_hdp : dist <= pos) (_hbd : pos + rem <= src.length),
      (forall (k : Nat) (_hk : k < rem), src[pos + k]'(by omega) = src[pos + k - dist]'(by omega)) ->
      copyMatchBytewise (src.take pos) dist rem = src.take (pos + rem) := by
  intro rem; induction rem with
  | zero => intro pos _ _ _ _; simp [copyMatchBytewise]
  | succ r ih =>
    intro pos hd hdp hbd hper; unfold copyMatchBytewise
    have hlen : (src.take pos).length = pos := List.length_take_of_le (by omega)
    have hget : (src.take pos)[(src.take pos).length - dist]?.getD 0 = src[pos - dist]'(by omega) := by
      rw [hlen, List.getElem?_eq_getElem (by omega), Option.getD_some, List.getElem_take]
    have h0 := hper 0 (by omega); simp only [Nat.add_zero] at h0; dsimp only; rw [hget, <- h0, <- take_succ_eq
      (by omega)]
    simpa [show pos + 1 + r = pos + (r + 1) by omega] using ih (pos + 1) hd (by omega) (by omega) (fun k hk => by
      simpa [show pos + 1 + k = pos + (k + 1) by omega, show pos + 1 + k - dist = pos + (k + 1) - dist by omega]
        using hper (k + 1) (by omega))
theorem extracted_bytes_match_periodic_exact (src : List Int) (hb : BytesInRange src)
    (pos dist rem : Nat) (hd : 1 <= dist) (hdp : dist <= pos) (hbound : pos + rem <= src.length)
    (hbm : codec_emit_bytes_match_at_p_typed src (pos : Int) (dist : Int) (rem : Int) = true) :
    copyMatchBytewise (src.take pos) dist rem = src.take (pos + rem) :=
  copyMatch_exact src dist rem pos hd hdp hbound (bytes_match_implies_eq src hb rem pos dist hd hdp hbound hbm)
theorem extracted_check_seq_token_preserves_prefix (src : List Int) (hb : BytesInRange src)
    (pos ll dist ml max_win min_match max_match : Int)
    (hres : codec_emit_check_seq_token_typed src pos ll dist ml max_win min_match max_match >= 0) :
    0 <= pos /\ 0 <= ll /\ 0 <= ml /\ pos + ll + ml <= src.length /\
    codec_emit_check_seq_token_typed src pos ll dist ml max_win min_match max_match = pos + ll + ml /\
    (ml = 0 -> dist = 0) /\
    (ml > 0 -> 1 <= dist /\ dist <= pos + ll /\ dist <= max_win /\ min_match <= ml /\ ml <= max_match /\
      copyMatchBytewise (src.take (pos + ll).toNat) dist.toNat ml.toNat = src.take (pos + ll + ml).toNat) := by
  unfold codec_emit_check_seq_token_typed at hres; unfold codec_emit_check_seq_token_typed
  rw [u8Len_n] at hres; rw [u8Len_n]; dsimp only at hres; dsimp only
  split at hres; omega; rename_i hnl
  have hlit : codec_emit_check_lit_span_typed (src.length : Int) pos ll = true := by
    cases h : codec_emit_check_lit_span_typed (src.length : Int) pos ll <;> simp_all
  have hls := (extracted_check_lit_span_iff _ _ _).mp hlit
  split at hres
  . rename_i hml0; split at hres
    . rename_i hd0
      exact And.intro hls.2.1 (And.intro hls.2.2.2.1 (And.intro (by omega) (And.intro (by omega)
        (And.intro (by simp only [hnl, hml0, hd0, dite_true, dite_false, Bool.false_eq_true]; omega)
          (And.intro (fun _ => hd0) (fun h => by omega))))))
    . omega
  . rename_i hmln; split at hres
    . rename_i hmeta; split at hres
      . rename_i hml0; split at hres
        . rename_i hbm; have hm := (extracted_check_match_meta_iff _ _ _ _ _ _ _).mp hmeta
          refine And.intro hls.2.1 (And.intro hls.2.2.2.1 (And.intro hml0 (And.intro (by omega)
            (And.intro (by simp only [hnl, hmln, hmeta, hml0, hbm, dite_true, dite_false, Bool.false_eq_true])
              (And.intro (fun h => absurd h hmln) (fun _ =>
                And.intro hm.2.2.2.1 (And.intro hm.2.2.2.2.1 (And.intro hm.2.2.2.2.2.1
                  (And.intro hm.2.2.2.2.2.2.1 (And.intro hm.2.2.2.2.2.2.2.1 ?_))))))))))
          have hbm' : codec_emit_bytes_match_at_p_typed src ((pos + ll).toNat : Int) (dist.toNat : Int)
            (ml.toNat : Int) = true := by
            simpa only [show ((pos + ll).toNat : Int) = pos + ll by omega,
              show (dist.toNat : Int) = dist by omega, show (ml.toNat : Int) = ml by omega] using hbm
          simpa [show (pos + ll).toNat + ml.toNat = (pos + ll + ml).toNat by omega] using
            extracted_bytes_match_periodic_exact src hb (pos + ll).toNat dist.toNat ml.toNat (by omega) (by omega)
              (by omega) hbm'
        . omega
      . simp only [Bool.false_eq_true, dite_false] at hres; omega
    . simp only [Bool.false_eq_true, dite_false] at hres; omega
def lz4ExtList (rem : Nat) : List Int :=
  if rem < 255 then [(rem : Int)] else 255 :: lz4ExtList (rem - 255)
termination_by rem
private theorem lz4Ext_pos (rem : Nat) : codec_emit_lz4_ext_bytes_typed (rem : Int) >= 1 := by
  unfold codec_emit_lz4_ext_bytes_typed
  simp only [show Not ((rem : Int) < 0) by omega, dite_false, alien_fdiv_pos_eq _ 255 (by omega)]; omega
private theorem lz4Ext_len (rem : Nat) : (lz4ExtList rem).length = (codec_emit_lz4_ext_bytes_typed
  (rem : Int)).toNat := by
  induction rem using Nat.strongRecOn with
  | ind r ih =>
    unfold lz4ExtList codec_emit_lz4_ext_bytes_typed
    simp only [show Not ((r : Int) < 0) by omega, dite_false, alien_fdiv_pos_eq _ 255 (by omega)]
    split
    . simp [show (r : Int) / 255 = 0 by omega]
    . simp only [List.length_cons, ih (r - 255) (by omega)]; unfold codec_emit_lz4_ext_bytes_typed
      simp only [show Not (((r - 255 : Nat) : Int) < 0) by omega, dite_false, alien_fdiv_pos_eq _ 255 (by omega)]; omega
private theorem write_ext_slice (rem : Nat) :
    forall (pre mid suf : List Int), mid.length = (lz4ExtList rem).length ->
      codec_emit_lz4_write_ext_typed (pre ++ mid ++ suf) (pre.length : Int) (rem : Int) = pre ++ lz4ExtList rem ++
        suf := by
  induction rem using Nat.strongRecOn with
  | ind r ih =>
    intro pre mid suf hlen; unfold codec_emit_lz4_write_ext_typed; rw [lz4ExtList] at hlen; rw [lz4ExtList]
    by_cases hlt : r < 255
    . simp only [hlt, ite_true, show (r : Int) < 255 by omega, dite_true] at hlen
      simp only [hlt, ite_true, show (r : Int) < 255 by omega, dite_true]
      cases mid with
      | nil => simp at hlen
      | cons x rest =>
        simp only [List.length_cons, List.length_nil] at hlen
        rw [List.eq_nil_of_length_eq_zero (by omega : rest.length = 0)]
        have hc : (decide ((pre.length : Int) >= 0) && decide ((pre.length : Int) < aU8VecLenTyped (pre ++ [x] ++
          suf))) = true := by
          simp only [u8Len_n, Bool.and_eq_true, decide_eq_true_eq, List.length_append, List.length_cons]; omega
        simp only [hc, dite_true]; rw [u8Set_eq _ (by omega) (by omega), set_append_mid]
    . simp only [hlt, ite_false, show Not ((r : Int) < 255) by omega, dite_false] at hlen
      simp only [hlt, ite_false, show Not ((r : Int) < 255) by omega, dite_false]
      cases mid with
      | nil => simp at hlen
      | cons x rest =>
        simp only [List.length_cons] at hlen
        have hc : (decide ((pre.length : Int) >= 0) &&
            decide ((pre.length : Int) < aU8VecLenTyped (pre ++ x :: rest ++ suf))) = true := by
          simp only [u8Len_n, Bool.and_eq_true, decide_eq_true_eq, List.length_append, List.length_cons]; omega
        simp only [hc, dite_true]; rw [u8Set_eq _ (by omega) (by omega), set_append_mid]
        rw [show pre ++ 255 :: rest ++ suf = (pre ++ [255]) ++ rest ++ suf by simp [List.append_assoc]]
        have hrec' : codec_emit_lz4_write_ext_typed ((pre ++ [255]) ++ rest ++ suf) ((pre.length : Int) + 1)
          ((r : Int) - 255) =
            (pre ++ [255]) ++ lz4ExtList (r - 255) ++ suf := by
          simpa only [show (pre.length : Int) + 1 = ((pre ++ [255]).length : Int) by simp,
            show (r : Int) - 255 = ((r - 255 : Nat) : Int) by omega] using ih (r - 255) (by omega) (pre ++
              [255]) rest suf (by omega)
        rw [hrec']; simp [List.append_assoc]
private theorem write_lits_slice (src : List Int) (hb : BytesInRange src) :
    forall (rem pos : Nat) (pre mid suf : List Int), pos + rem <= src.length -> mid.length = rem ->
      codec_emit_lz4_write_lits_typed (pre ++ mid ++ suf) (pre.length : Int) src (pos : Int) (rem : Int) =
        pre ++ (src.drop pos).take rem ++ suf := by
  intro rem; induction rem with
  | zero =>
    intro pos pre mid suf _ hlen; rw [List.eq_nil_of_length_eq_zero hlen]; unfold codec_emit_lz4_write_lits_typed; simp
  | succ r ih =>
    intro pos pre mid suf hbd hlen; cases mid with
    | nil => simp at hlen
    | cons x rest =>
      unfold codec_emit_lz4_write_lits_typed
      have hc : ((((decide ((pos : Int) >= 0)) && (decide ((pos : Int) < aU8VecLenTyped src))) &&
        (decide ((pre.length : Int) >= 0))) && (decide ((pre.length : Int) < aU8VecLenTyped (pre ++ x :: rest ++
          suf)))) = true := by
        simp only [u8Len_n, Bool.and_eq_true, decide_eq_true_eq, List.length_append, List.length_cons]; omega
      have hbr := getElem_br hb (i := pos) (by omega)
      simp only [show Not (((r + 1 : Nat) : Int) <= 0) by omega, dite_false, hc, dite_true]
      rw [u8Ref_eq hb (by omega)]
      simp only [show (decide (src[pos] >= 0) && decide (src[pos] <= 255)) = true by
        simp [Bool.and_eq_true, hbr.1, hbr.2], dite_true]
      rw [u8Set_eq _ hbr.1 hbr.2, set_append_mid,
        show pre ++ src[pos] :: rest ++ suf = (pre ++ [src[pos]]) ++ rest ++ suf by simp [List.append_assoc]]
      have hrec' : codec_emit_lz4_write_lits_typed ((pre ++ [src[pos]]) ++ rest ++ suf) ((pre.length : Int) + 1) src
          ((pos : Int) + 1) (((r + 1 : Nat) : Int) - 1) = (pre ++ [src[pos]]) ++ (src.drop (pos + 1)).take r ++
            suf := by
        simpa only [show (pre.length : Int) + 1 = ((pre ++ [src[pos]]).length : Int) by simp,
          show (pos : Int) + 1 = ((pos + 1 : Nat) : Int) by omega,
          show ((r + 1 : Nat) : Int) - 1 = (r : Int) by omega]
          using ih (pos + 1) (pre ++ [src[pos]]) rest suf (by omega) (by simp only [List.length_cons] at hlen; omega)
      have hdrop : (src.drop pos).take (r + 1) = src[pos] :: (src.drop (pos + 1)).take r := by
        rw [List.drop_eq_getElem_cons (by omega), List.take_succ_cons]
      rw [hrec', hdrop]; simp [List.append_assoc]
def lz4SeqBytes (src : List Int) (pos ll dist ml : Nat) : List Int :=
  let ll_nib := if ll < 15 then ll else 15; let ml_adj := if ml = 0 then 0 else ml - 4
  let ml_nib := if ml = 0 then 0 else if ml_adj < 15 then ml_adj else 15
  let tok : Int := ((ll_nib * 16 + ml_nib : Nat) : Int)
  let ll_ext := if ll >= 15 then lz4ExtList (ll - 15) else []
  let lits := (src.drop pos).take ll
  let mtail := if ml = 0 then [] else
    ((dist % 256 : Nat) : Int) :: ((dist / 256 : Nat) : Int) :: (if ml_adj >= 15 then lz4ExtList (ml_adj - 15) else [])
  tok :: (ll_ext ++ lits ++ mtail)
private theorem lz4SeqBytes_len (src : List Int) (pos ll dist ml : Nat)
    (hbound : pos + ll <= src.length) (hml : ml = 0 \/ ml >= 4) :
    (lz4SeqBytes src pos ll dist ml).length = (codec_emit_lz4_seq_size_typed (ll : Int) (ml : Int)).toNat := by
  unfold lz4SeqBytes codec_emit_lz4_seq_size_typed
  have hlits : ((src.drop pos).take ll).length = ll := by rw [List.length_take, List.length_drop]; omega
  have hext : forall x : Nat, (if x >= 15 then lz4ExtList (x - 15) else []).length =
      (if _h : (x : Int) >= 15 then codec_emit_lz4_ext_bytes_typed ((x : Int) - 15) else 0).toNat /\
      0 <= (if _h : (x : Int) >= 15 then codec_emit_lz4_ext_bytes_typed ((x : Int) - 15) else 0) := fun x => by
    by_cases h : x >= 15
    . simp only [h, ite_true, show (x : Int) >= 15 by omega, dite_true,
        show (x : Int) - 15 = ((x - 15 : Nat) : Int) by omega, lz4Ext_len]
      have := lz4Ext_pos (x - 15); exact And.intro trivial (by omega)
    . simp [h, show Not ((x : Int) >= 15) by omega]
  have h1 := hext ll
  rcases hml with rfl | h4
  . simp only [ite_true, dite_true, Int.natCast_zero, List.length_cons, List.length_append, List.length_nil, hlits,
    h1.1]; omega
  . have h2 := hext (ml - 4)
    simp only [show Not (ml = 0) by omega, show Not ((ml : Int) = 0) by omega, ite_false, dite_false,
      show (ml : Int) - 4 = ((ml - 4 : Nat) : Int) by omega, List.length_cons, List.length_append, hlits, h1.1, h2.1];
        omega
private theorem write_seq_slice (src : List Int) (hb : BytesInRange src)
    (pos ll dist ml : Nat) (hbound : pos + ll <= src.length)
    (hml : ml = 0 \/ (ml >= 4 /\ 1 <= dist /\ dist <= 65535))
    (pre mid suf : List Int) (hlen : mid.length = (lz4SeqBytes src pos ll dist ml).length) :
    codec_emit_lz4_write_seq_typed (pre ++ mid ++ suf) (pre.length : Int)
      src (pos : Int) (ll : Int) (dist : Int) (ml : Int) = pre ++ lz4SeqBytes src pos ll dist ml ++ suf := by
  unfold codec_emit_lz4_write_seq_typed; unfold lz4SeqBytes at hlen; unfold lz4SeqBytes; dsimp only at hlen; dsimp only
  cases mid with
  | nil => simp at hlen
  | cons tok0 mid1 =>
    simp only [List.length_cons] at hlen
    let ll_nib_n := if ll < 15 then ll else 15; let ml_adj_n := if ml = 0 then 0 else ml - 4
    let ml_nib_n := if ml = 0 then 0 else if ml_adj_n < 15 then ml_adj_n else 15
    let tok_i : Int := ((ll_nib_n * 16 + ml_nib_n : Nat) : Int)
    have htok_eq : (if _h : (ll : Int) < 15 then (ll : Int) else 15) * 16 +
        (if _h : (ml : Int) = 0 then (0 : Int) else
          if _h : (if _h : (ml : Int) = 0 then 0 else (ml : Int) - 4) < 15
          then (if _h : (ml : Int) = 0 then 0 else (ml : Int) - 4) else 15) = tok_i := by
      dsimp only [tok_i, ll_nib_n, ml_nib_n, ml_adj_n]; cases hml with
      | inl h0 => subst h0; by_cases h15 : ll < 15 <;> simp [h15, show (ll : Int) < 15 <-> ll < 15 by omega]
      | inr h4 => by_cases h15 : ll < 15 <;> by_cases hm : ml - 4 < 15 <;>
          simp [h15, hm, show Not (ml = 0) by omega, show Not ((ml : Int) = 0) by omega,
            show (ll : Int) < 15 <-> ll < 15 by omega, show (ml : Int) - 4 < 15 <-> ml - 4 < 15 by omega] <;> omega
    have htok_rng : 0 <= tok_i /\ tok_i <= 255 := by
      have : ll_nib_n <= 15 := by dsimp [ll_nib_n]; split <;> omega
      have : ml_nib_n <= 15 := by dsimp [ml_nib_n]; split <;> (try split) <;> omega
      omega
    rw [htok_eq, u8Set_mid_ite pre suf tok0 tok_i mid1 htok_rng.1 htok_rng.2]
    let pre1 := pre ++ [tok_i]; rw [show (pre.length : Int) + 1 = (pre1.length : Int) by simp [pre1]]
    let lext := if ll >= 15 then lz4ExtList (ll - 15) else []; let lits := (src.drop pos).take ll
    let mtail := if ml = 0 then [] else ((dist % 256 : Nat) : Int) :: ((dist / 256 : Nat) : Int) ::
      (if ml_adj_n >= 15 then lz4ExtList (ml_adj_n - 15) else [])
    have hmid1_len : mid1.length = lext.length + lits.length + mtail.length := by
      dsimp only [lext, lits, mtail, ml_adj_n]; simp only [List.length_append] at hlen; omega
    cases split_len mid1 lext.length (by omega) with | intro m_lext hsp1 =>
    cases hsp1 with | intro r1 hsp1 =>
    cases split_len r1 lits.length (by omega) with | intro m_lits hsp2 =>
    cases hsp2 with | intro m_tail hsp2 =>
    rw [hsp1.1, hsp2.1]
    have hstep_lext : (if _h : (ll : Int) >= 15 then
        codec_emit_lz4_write_ext_typed (pre1 ++ (m_lext ++ (m_lits ++ m_tail)) ++ suf) (pre1.length : Int)
          ((ll : Int) - 15) (by omega)
        else pre1 ++ (m_lext ++ (m_lits ++ m_tail)) ++ suf) = (pre1 ++ lext) ++ m_lits ++ (m_tail ++ suf) := by
      by_cases h15 : ll >= 15
      . simp only [show (ll : Int) >= 15 by omega, dite_true,
          show pre1 ++ (m_lext ++ (m_lits ++ m_tail)) ++ suf = pre1 ++ m_lext ++ (m_lits ++ m_tail ++ suf)
            by simp [List.append_assoc]]
        have hw' : codec_emit_lz4_write_ext_typed (pre1 ++ m_lext ++ (m_lits ++ m_tail ++ suf)) (pre1.length : Int)
            ((ll : Int) - 15) (by omega) = pre1 ++ lz4ExtList (ll - 15) ++ (m_lits ++ m_tail ++ suf) := by
          simpa only [show (ll : Int) - 15 = ((ll - 15 : Nat) : Int) by omega]
            using write_ext_slice (ll - 15) pre1 m_lext (m_lits ++ m_tail ++ suf)
              (by have h := hsp1.2.1; dsimp [lext] at h; simp [h15] at h; exact h)
        rw [hw']; simp [lext, h15, List.append_assoc]
      . have hm0 : m_lext = [] := by have h := hsp1.2.1; dsimp [lext] at h; simp [h15] at h; exact h
        simp [show Not ((ll : Int) >= 15) by omega, lext, h15, hm0, List.append_assoc]
    have hwp2 : (pre1.length : Int) + (if _h : (ll : Int) >= 15 then codec_emit_lz4_ext_bytes_typed
      ((ll : Int) - 15) else 0) =
        ((pre1 ++ lext).length : Int) := by
      by_cases h15 : ll >= 15
      . simp only [show (ll : Int) >= 15 by omega, dite_true, lext, h15, ite_true, List.length_append,
          show (ll : Int) - 15 = ((ll - 15 : Nat) : Int) by omega, lz4Ext_len]; have := lz4Ext_pos (ll - 15); omega
      . simp [show Not ((ll : Int) >= 15) by omega, lext, h15]
    rw [hstep_lext, hwp2]; let pre2 := pre1 ++ lext
    have hli_len : m_lits.length = ll := by rw [hsp2.2.1]; simp only [lits, List.length_take, List.length_drop]; omega
    simp only [show (ll : Int) >= 0 by omega, dite_true]
    rw [write_lits_slice src hb ll pos pre2 m_lits (m_tail ++ suf) hbound hli_len,
      show pre2 ++ (src.drop pos).take ll ++ (m_tail ++ suf) = (pre2 ++ lits) ++ m_tail ++ suf
        by simp [lits, List.append_assoc],
      show (pre2.length : Int) + (ll : Int) = ((pre2 ++ lits).length : Int) by
        have : lits.length = ll := by simp only [lits, List.length_take, List.length_drop]; omega
        simp [this]]
    let pre3 := pre2 ++ lits; have hm_len : m_tail.length = mtail.length := by omega
    cases hml with
    | inl h0 =>
      subst h0; have hm0 : m_tail = [] := by dsimp [mtail] at hm_len; simp at hm_len; exact hm_len
      simp [pre3, pre2, pre1, tok_i, ll_nib_n, ml_nib_n, ml_adj_n, lext, lits, hm0, List.append_assoc]
    | inr hml4 =>
      have hd1 := hml4.2.1; have hd_hi := hml4.2.2; have hml4' := hml4.1
      have hml_ne_n : Not (ml = 0) := by omega
      simp only [show Not ((ml : Int) = 0) by omega, dite_false]
      have hmt_l : m_tail.length = 2 + (if ml_adj_n >= 15 then (lz4ExtList (ml_adj_n - 15)).length else 0) := by
        dsimp [mtail] at hm_len; simp only [hml_ne_n, ite_false, List.length_cons] at hm_len
        by_cases hm : ml_adj_n >= 15 <;> simp [hm] at hm_len <;> simp [hm] <;> omega
      cases m_tail with
      | nil => simp at hmt_l; omega
      | cons lo0 r2 => cases r2 with
        | nil => simp at hmt_l; omega
        | cons hi0 m_mext =>
          rw [alien_fmod_pos_eq (dist : Int) 256 (by omega), alien_fdiv_pos_eq (dist : Int) 256 (by omega),
            show (dist : Int) % 256 = ((dist % 256 : Nat) : Int) by omega,
            show (dist : Int) / 256 = ((dist / 256 : Nat) : Int) by omega,
            u8Set_mid_ite pre3 suf lo0 ((dist % 256 : Nat) : Int) (hi0 :: m_mext) (by omega) (by omega)]
          let pre4 := pre3 ++ [((dist % 256 : Nat) : Int)]
          rw [show (pre3.length : Int) + 1 = (pre4.length : Int) by simp [pre4],
            u8Set_mid_ite pre4 suf hi0 ((dist / 256 : Nat) : Int) m_mext (by omega) (by omega)]
          let pre5 := pre4 ++ [((dist / 256 : Nat) : Int)]
          rw [show (pre4.length : Int) + 1 = (pre5.length : Int) by simp [pre5]]
          have hmadj : ml_adj_n = ml - 4 := by dsimp [ml_adj_n]; simp [hml_ne_n]
          by_cases hm15 : ml_adj_n >= 15
          . have hm15' : ml - 4 >= 15 := by omega
            simp only [show (ml : Int) - 4 >= 15 by omega, dite_true]
            have hwm' : codec_emit_lz4_write_ext_typed (pre5 ++ m_mext ++ suf) (pre5.length : Int)
              ((ml : Int) - 4 - 15) (by omega) =
                pre5 ++ lz4ExtList (ml_adj_n - 15) ++ suf := by
              simpa only [show (ml : Int) - 4 - 15 = ((ml_adj_n - 15 : Nat) : Int) by omega]
                using write_ext_slice (ml_adj_n - 15) pre5 m_mext suf
                  (by simp only [hm15, ite_true, List.length_cons] at hmt_l; omega)
            rw [hwm']; simp [pre5, pre4, pre3, pre2, pre1, tok_i, ll_nib_n, ml_nib_n, ml_adj_n, lext, lits,
              hml_ne_n, hm15, hm15', List.append_assoc]
          . have hm15' : Not (ml - 4 >= 15) := by omega
            have hm0 : m_mext = [] := List.eq_nil_of_length_eq_zero
              (by simp only [hm15, ite_false, List.length_cons] at hmt_l; omega)
            simp [show Not ((ml : Int) - 4 >= 15) by omega, hm0, pre5, pre4, pre3, pre2, pre1, tok_i,
              ll_nib_n, ml_nib_n, ml_adj_n, lext, lits, hml_ne_n, hm15, hm15', List.append_assoc]
def lz4ReadExt : List Int -> Option (Prod Nat (List Int))
  | [] => none
  | b :: rest =>
    if 0 <= b /\ b <= 255 then
      if b < 255 then some (b.toNat, rest)
      else match lz4ReadExt rest with | none => none | some (acc, tail) => some (255 + acc, tail)
    else none
private theorem lz4ReadExt_exact (rem : Nat) (suf : List Int) : lz4ReadExt (lz4ExtList rem ++ suf) = some
  (rem, suf) := by
  induction rem using Nat.strongRecOn with
  | ind r ih =>
    rw [lz4ExtList]; by_cases hlt : r < 255
    . simp only [hlt, ite_true, List.cons_append, List.nil_append]; unfold lz4ReadExt
      simp only [show 0 <= (r : Int) /\ (r : Int) <= 255 by omega, show (r : Int) < 255
        by omega, and_self, ite_true, Int.toNat_natCast]
    . simp only [hlt, ite_false, List.cons_append]; unfold lz4ReadExt
      simp only [show (0 : Int) <= 255 /\ (255 : Int) <= 255 by omega, show Not ((255 : Int) < 255) by omega,
        and_self, ite_true, ite_false, ih (r - 255) (by omega), show 255 + (r - 255) = r by omega]
private theorem lz4ReadExt_lt {a c : List Int} {b : Nat} (h : lz4ReadExt a = some (b, c)) : c.length < a.length := by
  induction a generalizing b c with
  | nil => cases h
  | cons x xs ih =>
    unfold lz4ReadExt at h; split at h
    . split at h
      . injection h with h'; cases h'; simp
      . split at h; cases h; rename_i _ _ _ hr; injection h with h'; cases h'; have := ih hr;
        simp only [List.length_cons]; omega
    . cases h
def lz4DecodeLoop (wire out : List Int) (lastMatchStart : Option Nat) : Option (List Int) :=
  match wire with
  | [] => none
  | tok :: r0 =>
    if Not (0 <= tok /\ tok <= 255) then none
    else
      let ll0 := tok.toNat / 16; let ml0 := tok.toNat % 16
      let llRes : Option (Prod Nat (List Int)) :=
        if ll0 < 15 then some (ll0, r0)
        else match lz4ReadExt r0 with | none => none | some (e, r1) => some (15 + e, r1)
      match hll : llRes with
      | none => none
      | some (ll, r1) =>
        if r1.length < ll then none
        else
          let out1 := out ++ r1.take ll; let r2 := r1.drop ll
          match hr2 : r2 with
          | [] =>
            if Ne ml0 0 then none
            else match lastMatchStart with
              | none => some out1
              | some ms => if ll >= 5 /\ out1.length - ms >= 12 then some out1 else none
          | lo :: hi :: r3 =>
            if Not (0 <= lo /\ lo <= 255 /\ 0 <= hi /\ hi <= 255) then none
            else
              let dist := lo.toNat + 256 * hi.toNat
              if dist = 0 \/ dist > out1.length then none
              else
                let mlRes : Option (Prod Nat (List Int)) :=
                  if ml0 < 15 then some (ml0 + 4, r3)
                  else match lz4ReadExt r3 with | none => none | some (e, r4) => some (19 + e, r4)
                match hml : mlRes with
                | none => none
                | some (ml, r4) => lz4DecodeLoop r4 (copyMatchBytewise out1 dist ml) (some out1.length)
          | [_] => none
termination_by wire.length
decreasing_by
  all_goals simp_wf
  have hll_le : r1.length <= r0.length := by
    dsimp only [llRes] at hll; split at hll
    . injection hll with he; cases he; omega
    . split at hll; cases hll; rename_i _ _ hr; injection hll with he; cases he; have := lz4ReadExt_lt hr; omega
  have hr2_le : r2.length <= r1.length := by simp [r2]
  have hr3_lt : r3.length < r2.length := by rw [hr2]; simp only [List.length_cons]; omega
  have hr4_le : r4.length <= r3.length := by
    dsimp only [mlRes] at hml; split at hml
    . injection hml with he; cases he; omega
    . split at hml; cases hml; rename_i _ _ hr; injection hml with he; cases he; have := lz4ReadExt_lt hr; omega
  omega
def lz4WireDecode (wire : List Int) : Option (List Int) := lz4DecodeLoop wire [] none
private theorem ll_read_exact (ll : Nat) (tail : List Int) :
    (if (if ll < 15 then ll else 15) < 15 then
      some (if ll < 15 then ll else 15, (if ll >= 15 then lz4ExtList (ll - 15) else []) ++ tail)
     else match lz4ReadExt ((if ll >= 15 then lz4ExtList (ll - 15) else []) ++ tail) with
       | none => none | some (e, r1) => some (15 + e, r1)) = some (ll, tail) := by
  by_cases h15 : ll < 15
  . simp [h15, show Not (ll >= 15) by omega]
  . simp only [h15, ite_false, show ll >= 15 by omega, ite_true, Nat.lt_irrefl, lz4ReadExt_exact, show 15 +
    (ll - 15) = ll by omega]
private theorem lz4DecodeLoop_lit_step (src out : List Int) (pos ll : Nat) (lms : Option Nat)
    (hbound : pos + ll <= src.length)
    (hlms : match lms with | none => True | some ms => ll >= 5 /\ (out ++ (src.drop pos).take ll).length - ms >= 12) :
    lz4DecodeLoop (lz4SeqBytes src pos ll 0 0) out lms = some (out ++ (src.drop pos).take ll) := by
  rw [show lz4SeqBytes src pos ll 0 0 = (((if ll < 15 then ll else 15) * 16 : Nat) : Int) ::
    ((if ll >= 15 then lz4ExtList (ll - 15) else []) ++ (src.drop pos).take ll) by unfold lz4SeqBytes; simp]
  unfold lz4DecodeLoop
  have htr : 0 <= (((if ll < 15 then ll else 15) * 16 : Nat) : Int) /\
      (((if ll < 15 then ll else 15) * 16 : Nat) : Int) <= 255 := by split <;> omega
  have hdiv : ((if ll < 15 then ll else 15) * 16) / 16 = if ll < 15 then ll else 15 := by omega
  have hmod : ((if ll < 15 then ll else 15) * 16) % 16 = 0 := by omega
  simp only [htr, and_self, not_true_eq_false, ite_false, Int.toNat_natCast]; split
  . rename_i h; simp only [hdiv, ll_read_exact] at h; cases h
  . rename_i ll' r1' h; simp only [hdiv, ll_read_exact] at h; injection h with hp; injection hp with h1 h2; subst h1 h2
    have hl : ((src.drop pos).take ll).length = ll := by rw [List.length_take, List.length_drop]; omega
    have hdr : ((src.drop pos).take ll).drop ll = [] := by rw [List.drop_eq_nil_iff]; omega
    simp only [show Not (((src.drop pos).take ll).length < ll) by omega, ite_false,
      List.take_of_length_le (by omega : ((src.drop pos).take ll).length <= ll)]; split
    . rw [hmod]; simp only [ne_eq, not_true_eq_false, ite_false]
      cases lms with | none => rfl | some ms => dsimp only at hlms; simp only [hlms.1, hlms.2, and_self, ite_true]
    . rename_i _ _ _ h; rw [hdr] at h; cases h
    . rename_i _ h; rw [hdr] at h; cases h
private theorem lz4DecodeLoop_match_step (src out rest : List Int) (pos ll dist ml : Nat) (lms : Option Nat)
    (hbound : pos + ll <= src.length) (hml4 : ml >= 4)
    (hd1 : 1 <= dist) (hd_hi : dist <= 65535) (hd_out : dist <= (out ++ (src.drop pos).take ll).length) :
    lz4DecodeLoop (lz4SeqBytes src pos ll dist ml ++ rest) out lms =
      lz4DecodeLoop rest (copyMatchBytewise (out ++ (src.drop pos).take ll) dist ml)
        (some (out ++ (src.drop pos).take ll).length) := by
  let lo_i : Int := ((dist % 256 : Nat) : Int); let hi_i : Int := ((dist / 256 : Nat) : Int)
  let ml_ext := if ml - 4 >= 15 then lz4ExtList (ml - 4 - 15) else []; let tail := lo_i :: hi_i :: ml_ext ++ rest
  rw [show lz4SeqBytes src pos ll dist ml ++ rest =
    (((if ll < 15 then ll else 15) * 16 + (if ml - 4 < 15 then ml - 4 else 15) : Nat) : Int) ::
    ((if ll >= 15 then lz4ExtList (ll - 15) else []) ++ ((src.drop pos).take ll ++ tail)) by
    unfold lz4SeqBytes; simp [show Not (ml = 0) by omega, tail, lo_i, hi_i, ml_ext, List.append_assoc]]
  conv => lhs; unfold lz4DecodeLoop
  have htr : 0 <= (((if ll < 15 then ll else 15) * 16 + (if ml - 4 < 15 then ml - 4 else 15) : Nat) : Int) /\
      (((if ll < 15 then ll else 15) * 16 + (if ml - 4 < 15 then ml - 4 else 15) : Nat) : Int) <= 255 :=
        by split <;> split <;> omega
  have hdiv : ((if ll < 15 then ll else 15) * 16 + (if ml - 4 < 15 then ml - 4 else 15)) / 16 =
      if ll < 15 then ll else 15 := by split <;> split <;> omega
  have hmod : ((if ll < 15 then ll else 15) * 16 + (if ml - 4 < 15 then ml - 4 else 15)) % 16 =
      if ml - 4 < 15 then ml - 4 else 15 := by split <;> split <;> omega
  have hml_read : (if (if ml - 4 < 15 then ml - 4 else 15) < 15 then some ((if ml - 4 < 15 then ml - 4 else 15) +
    4, ml_ext ++ rest)
     else match lz4ReadExt (ml_ext ++ rest) with | none => none | some (e, r4) => some (19 + e, r4)) = some
       (ml, rest) := by
    by_cases hm15 : ml - 4 < 15
    . simp [hm15, ml_ext, show Not (ml - 4 >= 15) by omega, show ml - 4 + 4 = ml by omega]
    . simp [hm15, ml_ext, show ml - 4 >= 15 by omega, lz4ReadExt_exact, show 19 + (ml - 4 - 15) = ml by omega]
  simp only [htr, and_self, not_true_eq_false, ite_false, Int.toNat_natCast]; split
  . rename_i h; simp only [hdiv, ll_read_exact] at h; cases h
  . rename_i ll' r1' h; simp only [hdiv, ll_read_exact] at h; injection h with hp; injection hp with h1 h2; subst h1 h2
    have hl : ((src.drop pos).take ll).length = ll := by rw [List.length_take, List.length_drop]; omega
    have hdr : ((src.drop pos).take ll ++ tail).drop ll = lo_i :: hi_i :: (ml_ext ++ rest) := by
      rw [List.drop_append_of_le_length (by omega), List.drop_eq_nil_of_le (by omega), List.nil_append]; rfl
    simp only [show Not (((src.drop pos).take ll ++ tail).length < ll) by simp [hl], ite_false,
      show ((src.drop pos).take ll ++ tail).take ll = (src.drop pos).take ll by
        rw [List.take_append_of_le_length (by omega), List.take_of_length_le (by omega)]]; split
    . rename_i h; rw [hdr] at h; cases h
    . rename_i lo' hi' r3' h; rw [hdr] at h; injection h with hlo h'; injection h' with hhi hr3; subst hlo hhi hr3
      simp only [show Not (Not (0 <= lo_i /\ lo_i <= 255 /\ 0 <= hi_i /\ hi_i <= 255)) by dsimp [lo_i, hi_i]; omega,
        ite_false, show lo_i.toNat + 256 * hi_i.toNat = dist by dsimp [lo_i, hi_i]; omega,
        show Not (dist = 0 \/ dist > (out ++ (src.drop pos).take ll).length) by omega]; split
      . rename_i h; simp only [hmod, hml_read] at h; cases h
      . rename_i ml' r4' h; simp only [hmod, hml_read] at h; injection h with hp; injection hp with hm1 hr4;
        subst hm1 hr4; rfl
    . rename_i _ h; rw [hdr] at h; cases h
private theorem lz4_lit_only_roundtrip (src : List Int) (hb : BytesInRange src) (hn : src.length <= 66844990) :
    lz4WireDecode (codec_emit_lz4_emit_lit_only_u8_typed src) = some src := by
  unfold codec_emit_lz4_emit_lit_only_u8_typed
  have hsb : 1 <= codec_emit_lz4_seq_size_typed (src.length : Int) 0 /\
      codec_emit_lz4_seq_size_typed (src.length : Int) 0 <= 67107129 := by
    unfold codec_emit_lz4_seq_size_typed codec_emit_lz4_ext_bytes_typed; dsimp only
    by_cases h15 : (src.length : Int) >= 15
    . simp only [dite_true, h15, show Not ((src.length : Int) - 15 < 0) by omega, dite_false,
        alien_fdiv_pos_eq _ 255 (by omega)]; omega
    . simp only [dite_true, h15, dite_false]; omega
  have hc : (((decide (aU8VecLenTyped src <= 66844990)) && (decide (codec_emit_lz4_seq_size_typed
    (aU8VecLenTyped src) 0 >= 1))) &&
             (decide (codec_emit_lz4_seq_size_typed (aU8VecLenTyped src) 0 <= 67108864))) = true := by
    simp only [u8Len_n, Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hc, dite_true]; rw [u8Len_n]; let sz := codec_emit_lz4_seq_size_typed (src.length : Int) 0
  have hbl : (aU8VecMakeTyped sz 0).length = (lz4SeqBytes src 0 src.length 0 0).length := by
    unfold aU8VecMakeTyped; simp only [show Not (sz < 0) by omega, ite_false, List.length_replicate,
      lz4SeqBytes_len src 0 src.length 0 0 (by omega) (Or.inl rfl), Int.natCast_zero]; rfl
  have hw := write_seq_slice src hb 0 src.length 0 0 (by omega) (Or.inl rfl) [] (aU8VecMakeTyped sz 0) [] hbl
  simp only [List.length_nil, Int.natCast_zero, List.nil_append, List.append_nil] at hw
  rw [hw]; unfold lz4WireDecode; simpa using lz4DecodeLoop_lit_step src [] 0 src.length none (by omega) trivial
def lz4PlanBytes (src plan : List Int) (idx n_toks pos : Nat) : List Int :=
  if idx >= n_toks then []
  else
    let ll := (aI32VecRefTyped plan ((idx * 3 : Nat) : Int)).toNat
    let dist := (aI32VecRefTyped plan ((idx * 3 + 1 : Nat) : Int)).toNat
    let ml := (aI32VecRefTyped plan ((idx * 3 + 2 : Nat) : Int)).toNat
    lz4SeqBytes src pos ll dist ml ++ lz4PlanBytes src plan (idx + 1) n_toks (pos + ll + ml)
termination_by n_toks - idx
private theorem lz4_plan_size_acc_shift (plan : List Int) (n_toks : Nat) :
    forall (rem idx : Nat) (acc : Int) (_hsum : idx + rem = n_toks),
      codec_emit_lz4_plan_size_loop_typed plan (idx : Int) (n_toks : Int) acc (by omega) =
        acc + codec_emit_lz4_plan_size_loop_typed plan (idx : Int) (n_toks : Int) 0 (by omega) := by
  intro rem; induction rem with
  | zero => intro idx acc hsum; unfold codec_emit_lz4_plan_size_loop_typed; simp [show (idx : Int) >=
    (n_toks : Int) by omega]
  | succ r ih =>
    intro idx acc hsum; unfold codec_emit_lz4_plan_size_loop_typed
    simp only [show Not ((idx : Int) >= (n_toks : Int)) by omega, dite_false]; split
    . let s := codec_emit_lz4_seq_size_typed (aI32VecRefTyped plan ((idx : Int) * 3)) (aI32VecRefTyped plan
      ((idx : Int) * 3 + 2))
      have h1 : (idx : Int) + 1 = ((idx + 1 : Nat) : Int) := by omega
      have ih1 : codec_emit_lz4_plan_size_loop_typed plan ((idx : Int) + 1) (n_toks : Int) (acc + s) (by omega) =
          acc + s + codec_emit_lz4_plan_size_loop_typed plan ((idx + 1 : Nat) : Int) (n_toks : Int) 0 (by omega) := by
        simpa only [h1] using ih (idx + 1) (acc + s) (by omega)
      have ih2 : codec_emit_lz4_plan_size_loop_typed plan ((idx : Int) + 1) (n_toks : Int) (0 + s) (by omega) =
          0 + s + codec_emit_lz4_plan_size_loop_typed plan ((idx + 1 : Nat) : Int) (n_toks : Int) 0 (by omega) := by
        simpa only [h1] using ih (idx + 1) (0 + s) (by omega)
      rw [ih1, ih2]; omega
    . omega
private theorem lz4_seq_size_bounds (ll ml : Int) (hll : 0 <= ll) (hml : ml = 0 \/ 4 <= ml) :
    1 <= codec_emit_lz4_seq_size_typed ll ml /\
    255 * codec_emit_lz4_seq_size_typed ll ml <= 256 * (ll + ml) + (if ml = 0 then 510 else 0) := by
  unfold codec_emit_lz4_seq_size_typed codec_emit_lz4_ext_bytes_typed; dsimp only
  rcases hml with rfl | hml4
  . by_cases h15 : ll >= 15
    . simp only [dite_true, ite_true, h15, show Not (ll - 15 < 0) by omega, dite_false, alien_fdiv_pos_eq _ 255
      (by omega)]; omega
    . simp only [dite_true, ite_true, h15, dite_false]; omega
  . have hne : Not (ml = 0) := by omega
    by_cases h15 : ll >= 15 <;> by_cases hm15 : ml - 4 >= 15
    . simp only [hne, ite_false, dite_false, h15, hm15, dite_true, show Not (ll - 15 < 0) by omega,
        show Not (ml - 4 - 15 < 0) by omega, alien_fdiv_pos_eq _ 255 (by omega)]; omega
    . simp only [hne, ite_false, dite_false, h15, hm15, dite_true, show Not (ll - 15 < 0) by omega,
        alien_fdiv_pos_eq _ 255 (by omega)]; omega
    . simp only [hne, ite_false, dite_false, h15, hm15, dite_true, show Not (ml - 4 - 15 < 0) by omega,
        alien_fdiv_pos_eq _ 255 (by omega)]; omega
    . simp only [hne, ite_false, dite_false, h15, hm15]; omega
private theorem lz4_plan_valid_unpack (src plan : List Int) (n_toks : Int)
    (hok : codec_emit_lz4_plan_valid_p_typed src plan n_toks = true) :
    src.length <= 66844990 /\ 1 <= n_toks /\ (n_toks.toNat : Int) * 3 = (plan.length : Int) /\
    codec_emit_validate_plan_loop_typed src (src.length : Int) plan 0 (n_toks.toNat : Int) 0 65535 4 66844990 true
      (by omega) =
      (src.length : Int) /\
    (n_toks.toNat >= 2 ->
      let lll := (aI32VecRefTyped plan (((n_toks.toNat - 1) * 3 : Nat) : Int)).toNat
      let pml := (aI32VecRefTyped plan (((n_toks.toNat - 2) * 3 + 2 : Nat) : Int)).toNat
      lll >= 5 /\ pml >= 4 /\ lll + pml >= 12) := by
  unfold codec_emit_lz4_plan_valid_p_typed at hok; dsimp only [aU8VecLenTyped, aI32VecLenTyped] at hok
  split at hok; cases hok; rename_i hb
  have hbase : src.length <= 66844990 /\ 1 <= n_toks /\ n_toks * 3 = (plan.length : Int) := by
    cases h1 : ((((decide ((src.length : Int) <= 66844990)) && (decide (n_toks >= 1))) &&
      (decide (n_toks <= Int.fdiv (plan.length : Int) 3))) && (decide (n_toks * 3 = (plan.length : Int))))
    . exact absurd (by simp [h1]) hb
    . simp only [Bool.and_eq_true, decide_eq_true_eq] at h1; omega
  have hnt_n : (n_toks.toNat : Int) = n_toks := by omega
  split at hok; cases hok; split at hok; cases hok; split at hok
  . rename_i h1; split at hok
    . simp only [decide_eq_true_eq] at hok
      exact And.intro hbase.1 (And.intro hbase.2.1 (And.intro (by omega)
        (And.intro (by simpa only [hnt_n, Int.ofNat_eq_natCast] using hok) (fun h => by omega))))
    . cases hok
  . split at hok; cases hok; split at hok
    . rename_i hlll; split at hok
      . rename_i hpml; split at hok
        . split at hok
          . rename_i h12; simp only [decide_eq_true_eq] at hok
            refine And.intro hbase.1 (And.intro hbase.2.1 (And.intro (by omega)
              (And.intro (by simpa only [hnt_n, Int.ofNat_eq_natCast] using hok) (fun _ => ?_))))
            rw [show (((n_toks.toNat - 1) * 3 : Nat) : Int) = (n_toks - 1) * 3 by omega,
              show (((n_toks.toNat - 2) * 3 + 2 : Nat) : Int) = (n_toks - 2) * 3 + 2 by omega]; omega
          . cases hok
        . cases hok
      . cases hok
    . cases hok
private theorem lz4_plan_write_and_decode (src plan : List Int) (hb : BytesInRange src) (n_toks : Nat)
    (hplen : (n_toks : Int) * 3 = (plan.length : Int)) :
    forall (rem idx pos : Nat) (_hsum : idx + rem = n_toks) (_hpos : pos <= src.length),
      codec_emit_validate_plan_loop_typed src (src.length : Int) plan (idx : Int)
        (n_toks : Int) (pos : Int) 65535 4 66844990 true (by omega) = (src.length : Int) ->
      (rem > 0 ->
        1 <= codec_emit_lz4_plan_size_loop_typed plan (idx : Int) (n_toks : Int) 0 (by omega) /\
        255 * codec_emit_lz4_plan_size_loop_typed plan (idx : Int) (n_toks : Int) 0 (by omega) <=
          256 * ((src.length - pos : Nat) : Int) + 510 /\
        codec_emit_lz4_plan_size_loop_typed plan (idx : Int) (n_toks : Int) 0 (by omega) =
          ((lz4PlanBytes src plan idx n_toks pos).length : Int) /\
        (forall (pre mid suf : List Int),
          mid.length = (codec_emit_lz4_plan_size_loop_typed plan (idx : Int) (n_toks : Int) 0 (by omega)).toNat ->
          codec_emit_lz4_write_plan_loop_typed (pre ++ mid ++ suf) (pre.length : Int) src plan
            (idx : Int) (n_toks : Int) (pos : Int) (by omega) = pre ++ lz4PlanBytes src plan idx n_toks pos ++ suf) /\
        (forall (lms : Option Nat),
          (rem = 1 -> match lms with
            | none => True
            | some ms => (aI32VecRefTyped plan ((idx * 3 : Nat) : Int)).toNat >= 5 /\ src.length - ms >= 12) ->
          (rem >= 2 ->
            let lll := (aI32VecRefTyped plan (((n_toks - 1) * 3 : Nat) : Int)).toNat
            let pml := (aI32VecRefTyped plan (((n_toks - 2) * 3 + 2 : Nat) : Int)).toNat
            lll >= 5 /\ pml >= 4 /\ lll + pml >= 12) ->
          lz4DecodeLoop (lz4PlanBytes src plan idx n_toks pos) (src.take pos) lms = some src)) := by
  intro rem; induction rem with
  | zero => intro _ _ _ _ _ _; omega
  | succ r ih =>
    intro idx pos hsum hpos hval _; unfold codec_emit_validate_plan_loop_typed at hval
    have hge_f : Not ((idx : Int) >= (n_toks : Int)) := by omega
    have hk_ok := i32_idx3_ok hplen (by omega : idx < n_toks)
    simp only [hge_f, dite_false, hk_ok, dite_true] at hval
    let ll_i := aI32VecRefTyped plan ((idx : Int) * 3); let dist_i := aI32VecRefTyped plan ((idx : Int) * 3 + 1)
    let ml_i := aI32VecRefTyped plan ((idx : Int) * 3 + 2)
    split at hval; omega; rename_i hrf; split at hval; omega; rename_i hnp
    have htok := extracted_check_seq_token_preserves_prefix src hb (pos : Int) ll_i dist_i ml_i 65535 4 66844990
      (by dsimp only [ll_i, dist_i, ml_i]; omega)
    have hll0 := htok.2.1; have hml0 := htok.2.2.1; have hpos_hi := htok.2.2.2.1
    have hnpos_eq := htok.2.2.2.2.1; have hml0_d := htok.2.2.2.2.2.1; have hml_pos := htok.2.2.2.2.2.2
    let ll := ll_i.toNat; let dist := dist_i.toNat; let ml := ml_i.toNat
    have hll_e : (ll : Int) = ll_i := by omega
    have hml_e : (ml : Int) = ml_i := by omega
    have hidx1 : (idx : Int) + 1 = ((idx + 1 : Nat) : Int) := by omega
    have ek0 : ((idx * 3 : Nat) : Int) = (idx : Int) * 3 := by omega
    have ek1 : ((idx * 3 + 1 : Nat) : Int) = (idx : Int) * 3 + 1 := by omega
    have ek2 : ((idx * 3 + 2 : Nat) : Int) = (idx : Int) * 3 + 2 := by omega
    have hval' : codec_emit_validate_plan_loop_typed src (src.length : Int) plan ((idx + 1 : Nat) : Int)
        (n_toks : Int) ((pos + ll + ml : Nat) : Int) 65535 4 66844990 true (by omega) = (src.length : Int) := by
      dsimp only [ll_i, dist_i, ml_i] at hnpos_eq
      rw [hnpos_eq, show (pos : Int) + ll_i + ml_i = ((pos + ll + ml : Nat) : Int) by omega] at hval
      simpa only [hidx1] using hval
    have hk02 : ((((decide ((idx : Int) * 3 >= 0)) && (decide ((idx : Int) * 3 < aI32VecLenTyped plan))) &&
      (decide ((idx : Int) * 3 + 2 >= 0))) && (decide ((idx : Int) * 3 + 2 < aI32VecLenTyped plan))) = true := by
      simp only [i32Len_n, Bool.and_eq_true, decide_eq_true_eq]; omega
    cases r with
    | zero =>
      have hml_z : ml_i = 0 := Classical.byContradiction fun hne => hrf (by
        have h1 : decide ((idx : Int) + 1 = (n_toks : Int)) = true := decide_eq_true (by omega)
        have h2 : decide (aI32VecRefTyped plan ((idx : Int) * 3 + 2) = 0) = false := decide_eq_false hne
        simp only [h1, h2, Bool.not_false, Bool.true_or, Bool.and_true, Bool.or_true])
      have hd_z : dist_i = 0 := hml0_d hml_z; have hml_n0 : ml = 0 := by omega
      have hd_n0 : dist = 0 := by omega
      unfold codec_emit_validate_plan_loop_typed at hval'
      simp only [show ((idx + 1 : Nat) : Int) >= (n_toks : Int) by omega, dite_true] at hval'
      have hpos_end : pos + ll = src.length := by split at hval' <;> omega
      have hsz_eq : codec_emit_lz4_plan_size_loop_typed plan (idx : Int) (n_toks : Int) 0 (by omega) =
          codec_emit_lz4_seq_size_typed (ll : Int) 0 := by
        unfold codec_emit_lz4_plan_size_loop_typed; simp only [hge_f, dite_false, hk02, dite_true]
        unfold codec_emit_lz4_plan_size_loop_typed
        simp only [show (idx : Int) + 1 >= (n_toks : Int) by omega, dite_true, Int.zero_add]
        change codec_emit_lz4_seq_size_typed ll_i ml_i = _; rw [<- hll_e, hml_z]
      have hplan_eq : lz4PlanBytes src plan idx n_toks pos = lz4SeqBytes src pos ll 0 0 := by
        rw [lz4PlanBytes]; simp only [show Not (idx >= n_toks) by omega, ite_false, ek0, ek1, ek2]
        rw [lz4PlanBytes]; simp only [show idx + 1 >= n_toks by omega, ite_true, List.append_nil]
        show lz4SeqBytes src pos ll dist ml = _; rw [hd_n0, hml_n0]
      have hsb := lz4_seq_size_bounds (ll : Int) 0 (by omega) (Or.inl rfl); simp only [ite_true, Int.add_zero] at hsb
      have hpbl : ((lz4PlanBytes src plan idx n_toks pos).length : Int) = codec_emit_lz4_seq_size_typed
        (ll : Int) 0 := by
        rw [hplan_eq, lz4SeqBytes_len src pos ll 0 0 (by omega) (Or.inl rfl), Int.natCast_zero]; omega
      refine And.intro (by rw [hsz_eq]; exact hsb.1) (And.intro (by rw [hsz_eq]; omega)
        (And.intro (by rw [hsz_eq, hpbl]) (And.intro (fun pre mid suf hmid => ?_) (fun lms hlms _ => ?_))))
      . rw [hsz_eq] at hmid; unfold codec_emit_lz4_write_plan_loop_typed;
        simp only [hge_f, dite_false, hk_ok, dite_true]
        have hw' : codec_emit_lz4_write_seq_typed (pre ++ mid ++ suf) (pre.length : Int) src
          (pos : Int) ll_i dist_i ml_i =
            pre ++ lz4SeqBytes src pos ll 0 0 ++ suf := by
          rw [<- hll_e, hd_z, hml_z]; simpa only [Int.natCast_zero] using write_seq_slice src hb pos ll 0 0 (by omega)
            (Or.inl rfl) pre mid suf (by rw [hmid, lz4SeqBytes_len src pos ll 0 0 (by omega)
              (Or.inl rfl), Int.natCast_zero])
        change codec_emit_lz4_write_plan_loop_typed
          (codec_emit_lz4_write_seq_typed (pre ++ mid ++ suf) (pre.length : Int) src (pos : Int) ll_i dist_i ml_i)
          ((pre.length : Int) + codec_emit_lz4_seq_size_typed ll_i ml_i) src plan ((idx : Int) + 1) (n_toks : Int)
          ((pos : Int) + ll_i + ml_i) _ = _
        rw [hw']; unfold codec_emit_lz4_write_plan_loop_typed
        simp only [show (idx : Int) + 1 >= (n_toks : Int) by omega, dite_true, hplan_eq]
      . rw [hplan_eq]; have ho : src.take pos ++ (src.drop pos).take ll = src := by rw [take_drop_take
        (by omega), hpos_end, List.take_length]
        cases lms with
        | none => rw [lz4DecodeLoop_lit_step src (src.take pos) pos ll none (by omega) trivial, ho]
        | some ms =>
          have hf := hlms rfl; simp only [ek0] at hf
          rw [lz4DecodeLoop_lit_step src (src.take pos) pos ll (some ms) (by omega) (by rw [ho]; exact hf), ho]
    | succ r' =>
      have hml_nz : Ne ml_i 0 := fun h0 => hrf (by
        have h1 : decide ((idx : Int) + 1 = (n_toks : Int)) = false := decide_eq_false (by omega)
        have h2 : decide (aI32VecRefTyped plan ((idx : Int) * 3 + 2) = 0) = true := decide_eq_true h0
        simp only [h1, h2, Bool.not_false, Bool.and_true, Bool.or_true, Bool.true_or])
      have hmp := hml_pos (by omega)
      have hd1 := hmp.1; have hdp := hmp.2.1; have hdw := hmp.2.2.1; have hml4 := hmp.2.2.2.1; have hcopy :=
        hmp.2.2.2.2.2
      have hd_e : (dist : Int) = dist_i := by omega
      have hrec := ih (idx + 1) (pos + ll + ml) (by omega) (by omega) hval' (by omega)
      have hsz_step : codec_emit_lz4_plan_size_loop_typed plan (idx : Int) (n_toks : Int) 0 (by omega) =
          codec_emit_lz4_seq_size_typed (ll : Int) (ml : Int) +
          codec_emit_lz4_plan_size_loop_typed plan ((idx + 1 : Nat) : Int) (n_toks : Int) 0 (by omega) := by
        conv => lhs; unfold codec_emit_lz4_plan_size_loop_typed
        simp only [hge_f, dite_false, hk02, dite_true, Int.zero_add]
        have hm : codec_emit_lz4_seq_size_typed (aI32VecRefTyped plan ((idx : Int) * 3))
            (aI32VecRefTyped plan ((idx : Int) * 3 + 2)) = codec_emit_lz4_seq_size_typed (ll : Int) (ml : Int) := by
          change codec_emit_lz4_seq_size_typed ll_i ml_i = _; rw [<- hll_e, <- hml_e]
        rw [hm]
        simpa only [hidx1] using lz4_plan_size_acc_shift plan n_toks (r' + 1) (idx + 1)
          (codec_emit_lz4_seq_size_typed (ll : Int) (ml : Int)) (by omega)
      have hplan_step : lz4PlanBytes src plan idx n_toks pos =
          lz4SeqBytes src pos ll dist ml ++ lz4PlanBytes src plan (idx + 1) n_toks (pos + ll + ml) := by
        rw [lz4PlanBytes]; simp only [show Not (idx >= n_toks) by omega, ite_false, ek0, ek1, ek2]; rfl
      have hsb := lz4_seq_size_bounds (ll : Int) (ml : Int) (by omega) (Or.inr (by omega))
      simp only [show Not ((ml : Int) = 0) by omega, ite_false, Int.add_zero] at hsb
      have hpbl : ((lz4PlanBytes src plan idx n_toks pos).length : Int) =
          codec_emit_lz4_seq_size_typed (ll : Int) (ml : Int) +
          codec_emit_lz4_plan_size_loop_typed plan ((idx + 1 : Nat) : Int) (n_toks : Int) 0 (by omega) := by
        rw [hplan_step, List.length_append, Int.natCast_add, hrec.2.2.1, lz4SeqBytes_len src pos ll dist ml
          (by omega) (Or.inr (by omega))]; omega
      refine And.intro (by rw [hsz_step]; omega) (And.intro (by rw [hsz_step]; omega)
        (And.intro (by rw [hsz_step, hpbl]) (And.intro (fun pre mid suf hmid => ?_) (fun lms _ hfinal => ?_))))
      . rw [hsz_step] at hmid
        let s1 := codec_emit_lz4_seq_size_typed (ll : Int) (ml : Int)
        cases split_len mid s1.toNat (by omega) with | intro m1 hsp => cases hsp with | intro m2 hsp =>
        rw [hsp.1]; unfold codec_emit_lz4_write_plan_loop_typed
        simp only [hge_f, dite_false, hk_ok, dite_true,
          show pre ++ (m1 ++ m2) ++ suf = pre ++ m1 ++ (m2 ++ suf) by simp [List.append_assoc]]
        have hw1' : codec_emit_lz4_write_seq_typed (pre ++ m1 ++ (m2 ++ suf)) (pre.length : Int) src
          (pos : Int) ll_i dist_i ml_i =
            pre ++ lz4SeqBytes src pos ll dist ml ++ (m2 ++ suf) := by
          rw [<- hll_e, <- hd_e, <- hml_e]
          exact write_seq_slice src hb pos ll dist ml (by omega) (Or.inr (And.intro (by omega) (And.intro (by omega)
            (by omega))))
            pre m1 (m2 ++ suf) (by rw [hsp.2.1, lz4SeqBytes_len src pos ll dist ml (by omega) (Or.inr (by omega))])
        have hs1e : codec_emit_lz4_seq_size_typed ll_i ml_i = s1 := by rw [<- hll_e, <- hml_e]
        change codec_emit_lz4_write_plan_loop_typed
          (codec_emit_lz4_write_seq_typed (pre ++ m1 ++ (m2 ++ suf)) (pre.length : Int) src
            (pos : Int) ll_i dist_i ml_i)
          ((pre.length : Int) + codec_emit_lz4_seq_size_typed ll_i ml_i) src plan ((idx : Int) + 1) (n_toks : Int)
          ((pos : Int) + ll_i + ml_i) _ = _
        rw [hw1', hs1e, show pre ++ lz4SeqBytes src pos ll dist ml ++ (m2 ++ suf) =
          (pre ++ lz4SeqBytes src pos ll dist ml) ++ m2 ++ suf by simp [List.append_assoc]]
        have hrec_wr' : codec_emit_lz4_write_plan_loop_typed ((pre ++ lz4SeqBytes src pos ll dist ml) ++ m2 ++ suf)
            ((pre.length : Int) + s1) src plan ((idx : Int) + 1) (n_toks : Int) ((pos : Int) + ll_i + ml_i) (by omega) =
            (pre ++ lz4SeqBytes src pos ll dist ml) ++ lz4PlanBytes src plan (idx + 1) n_toks (pos + ll + ml) ++
              suf := by
          simpa only [show (pre.length : Int) + s1 = ((pre ++ lz4SeqBytes src pos ll dist ml).length : Int) by
              simp only [List.length_append, lz4SeqBytes_len src pos ll dist ml (by omega) (Or.inr (by omega))]; omega,
            hidx1, show (pos : Int) + ll_i + ml_i = ((pos + ll + ml : Nat) : Int) by omega]
            using hrec.2.2.2.1 (pre ++ lz4SeqBytes src pos ll dist ml) m2 suf (by omega)
        rw [hrec_wr', hplan_step]; simp [List.append_assoc]
      . rw [hplan_step]
        have ho1 : src.take pos ++ (src.drop pos).take ll = src.take (pos + ll) := take_drop_take (by omega)
        have hol : (src.take (pos + ll)).length = pos + ll := List.length_take_of_le (by omega)
        rw [lz4DecodeLoop_match_step src (src.take pos) (lz4PlanBytes src plan (idx + 1) n_toks (pos + ll + ml))
          pos ll dist ml lms (by omega) (by omega) (by omega) (by omega) (by rw [ho1, hol]; omega), ho1, hol,
          show copyMatchBytewise (src.take (pos + ll)) dist ml = src.take (pos + ll + ml) by
            simpa [show ((pos : Int) + ll_i).toNat = pos + ll by omega,
              show ((pos : Int) + ll_i + ml_i).toNat = pos + ll + ml by omega] using hcopy]
        apply hrec.2.2.2.2 (some (pos + ll))
        . intro hr1
          have hr0 : r' = 0 := by omega
          subst hr0; have hfin := hfinal (by omega)
          have hpml_eq : (aI32VecRefTyped plan (((n_toks - 2) * 3 + 2 : Nat) : Int)).toNat = ml := by
            rw [show n_toks - 2 = idx by omega, ek2]
          unfold codec_emit_validate_plan_loop_typed at hval'
          have hk2 := i32_idx3_ok hplen (by omega : idx + 1 < n_toks)
          simp only [show Not (((idx + 1 : Nat) : Int) >= (n_toks : Int)) by omega, dite_false, hk2, dite_true] at hval'
          split at hval'; omega; rename_i hr2_f; split at hval'; omega; rename_i hnp2
          have htok2 := extracted_check_seq_token_preserves_prefix src hb ((pos + ll + ml : Nat) : Int)
            (aI32VecRefTyped plan (((idx + 1 : Nat) : Int) * 3)) (aI32VecRefTyped plan (((idx + 1 : Nat) : Int) * 3 +
              1))
            (aI32VecRefTyped plan (((idx + 1 : Nat) : Int) * 3 + 2)) 65535 4 66844990 (by omega)
          have hml2 : aI32VecRefTyped plan (((idx + 1 : Nat) : Int) * 3 + 2) = 0 :=
            Classical.byContradiction fun hne => hr2_f (by
              have h1 : decide (((idx + 1 : Nat) : Int) + 1 = (n_toks : Int)) = true := decide_eq_true (by omega)
              have h2 : decide (aI32VecRefTyped plan (((idx + 1 : Nat) : Int) * 3 + 2) = 0) = false :=
                decide_eq_false hne
              simp only [h1, h2, Bool.not_false, Bool.true_or, Bool.and_true, Bool.or_true])
          rw [htok2.2.2.2.2.1, hml2] at hval'; unfold codec_emit_validate_plan_loop_typed at hval'
          simp only [show ((idx + 1 : Nat) : Int) + 1 >= (n_toks : Int) by omega, dite_true] at hval'
          have hse : pos + ll + ml + (aI32VecRefTyped plan (((idx + 1) * 3 : Nat) : Int)).toNat = src.length := by
            rw [show (((idx + 1) * 3 : Nat) : Int) = ((idx + 1 : Nat) : Int) * 3 by omega]
            have := htok2.2.1; split at hval' <;> omega
          have hidx_last : idx + 1 = n_toks - 1 := by omega
          rw [hidx_last] at hse; rw [hidx_last]; omega
        . intro _; exact hfinal (by omega)
theorem lz4_wire_roundtrip_exact (src plan : List Int) (n_toks : Int)
    (hb : BytesInRange src) (hn : src.length <= 66844990) :
    lz4WireDecode (codec_emit_checked_emit_lz4_u8_typed src plan n_toks) = some src := by
  unfold codec_emit_checked_emit_lz4_u8_typed
  simp only [show Not (aU8VecLenTyped src > 66844990) by simp only [u8Len_n]; omega, dite_false]
  split
  . split
    . rename_i hnt1 hok; split
      . rename_i hsz_ok
        have hu := lz4_plan_valid_unpack src plan n_toks hok; have hnt_n : (n_toks.toNat : Int) = n_toks := by omega
        have hmain := lz4_plan_write_and_decode src plan hb n_toks.toNat hu.2.2.1 n_toks.toNat 0 0 (by omega)
          (by omega) hu.2.2.2.1 (by omega)
        let sz := codec_emit_lz4_plan_size_loop_typed plan 0 n_toks 0
        have hsz1 : 1 <= sz := (by simp only [Bool.and_eq_true, decide_eq_true_eq] at hsz_ok; exact hsz_ok.1)
        have hbl : (aU8VecMakeTyped sz 0).length = (codec_emit_lz4_plan_size_loop_typed plan 0 (n_toks.toNat : Int) 0
          (by omega)).toNat := by
          unfold aU8VecMakeTyped; simp only [show Not (sz < 0) by omega, ite_false, List.length_replicate, sz, hnt_n]
        have hw := hmain.2.2.2.1 [] (aU8VecMakeTyped sz 0) [] hbl
        simp only [List.length_nil, Int.natCast_zero, List.nil_append, List.append_nil] at hw
        rw [show codec_emit_lz4_write_plan_loop_typed (aU8VecMakeTyped sz 0) 0 src plan 0 n_toks 0 =
            lz4PlanBytes src plan 0 n_toks.toNat 0 by simpa only [hnt_n, Int.natCast_zero] using hw]
        unfold lz4WireDecode; have hd := hmain.2.2.2.2 none (fun _ => trivial) hu.2.2.2.2; rwa [List.take_zero] at hd
      . exact lz4_lit_only_roundtrip src hb hn
    . exact lz4_lit_only_roundtrip src hb hn
  . exact lz4_lit_only_roundtrip src hb hn
theorem extracted_lz4_write_ext_255_nonzero : codec_emit_lz4_write_ext_typed [42, 42] 0 255 = [255, 0] := by
  unfold codec_emit_lz4_write_ext_typed; simp only [aU8VecLenTyped, aU8VecSetTyped, aU8Wrap]
  unfold codec_emit_lz4_write_ext_typed; simp [aU8VecLenTyped, aU8VecSetTyped, aU8Wrap]
theorem extracted_lz4_size_exact_and_bounded (src plan : List Int) (n_toks : Int)
    (hb : BytesInRange src) (hnt1 : n_toks >= 1) (hvalid : codec_emit_lz4_plan_valid_p_typed src plan n_toks = true) :
    let sz := codec_emit_lz4_plan_size_loop_typed plan 0 n_toks 0 (by omega)
    1 <= sz /\ sz = ((lz4PlanBytes src plan 0 n_toks.toNat 0).length : Int) /\
    sz <= (src.length : Int) + (src.length : Int) / 255 + 2 /\ sz <= 67107129 /\ sz < 67108864 := by
  have hu := lz4_plan_valid_unpack src plan n_toks hvalid; have hnt_n : (n_toks.toNat : Int) = n_toks := by omega
  have hmain := lz4_plan_write_and_decode src plan hb n_toks.toNat hu.2.2.1 n_toks.toNat 0 0 (by omega)
    (by omega) hu.2.2.2.1 (by omega)
  dsimp only
  rw [show codec_emit_lz4_plan_size_loop_typed plan 0 n_toks 0 (by omega) =
      codec_emit_lz4_plan_size_loop_typed plan 0 (n_toks.toNat : Int) 0 (by omega) by simp only [hnt_n]]
  have h1 := hmain.1; have h2 := hmain.2.1; have h3 := hmain.2.2.1
  simp only [Nat.sub_zero, Int.natCast_zero] at h1 h2 h3; rw [h3] at h1 h2; rw [h3]
  exact And.intro h1 (And.intro rfl (And.intro (by omega) (And.intro (by omega) (by omega))))
theorem aval_check_lit_span_no_wrap [AValModel] :
    codec_emit_check_lit_span (AVal.int 100) (AVal.int 10) (AVal.int (2 ^ 60 - 1)) = AVal.nil := by
  unfold codec_emit_check_lit_span
  have h1 : aSub (AVal.int 100) (AVal.int 10) = AVal.int 90 := rfl
  simp [aGe, aLe, aBool, aTruth, aGuard, aRet61, aIn61, h1]
def rfc8878Dist (ll off_val r1 r2 r3 : Int) : Int :=
  if off_val <= 0 then 0 else if off_val > 3 then off_val - 3
  else if ll = 0 then if off_val = 1 then r2 else if off_val = 2 then r3 else r1 - 1
  else if off_val = 1 then r1 else if off_val = 2 then r2 else r3
theorem extracted_zstd_resolve_dist_rfc8878 (ll off_val r1 r2 r3 : Int) :
    codec_emit_zstd_resolve_dist_typed ll off_val r1 r2 r3 = rfc8878Dist ll off_val r1 r2 r3 := by
  unfold codec_emit_zstd_resolve_dist_typed rfc8878Dist
  by_cases h0 : off_val <= 0 <;> by_cases h3 : off_val > 3 <;> by_cases hl : ll = 0 <;>
    by_cases h1 : off_val = 1 <;> by_cases h2 : off_val = 2 <;> simp [h0, h3, hl, h1, h2]
theorem extracted_zstd_resolve_dist_nonpos_zero (ll off_val r1 r2 r3 : Int) (h : off_val <= 0) :
    codec_emit_zstd_resolve_dist_typed ll off_val r1 r2 r3 = 0 := by
  simp [codec_emit_zstd_resolve_dist_typed, h]
private theorem dite_b_elim {P : Prop} [Decidable P] {b : Bool} (h : (if _h : P then b else false) = true) :
    P /\ b = true := by
  by_cases hp : P
  . simp only [hp, dite_true] at h; exact And.intro hp h
  . simp only [hp, dite_false] at h; cases h
theorem extracted_zstd_atomic_step_rfc8878 (src : List Int) (hb : BytesInRange src)
    (pos ll off_val ml r1 r2 r3 win rem_blk rem_lits : Int) :
    let res := codec_emit_zstd_check_and_step_repeat_typed src pos ll off_val ml r1 r2 r3 win rem_blk rem_lits
    let blk_cap := if win < 131072 then win else 131072
    match res with
    | CodecEmitZstdseqstep.codec_emit_zstdseqstep npos nr1 nr2 nr3 =>
      (npos < 0 -> npos = -1 /\ nr1 = r1 /\ nr2 = r2 /\ nr3 = r3) /\
      (npos >= 0 ->
        1 <= win /\ win <= 1073741824 /\ 1 <= rem_blk /\ rem_blk <= blk_cap /\
        0 <= rem_lits /\ rem_lits <= rem_blk /\ 0 <= ll /\ ll <= rem_lits /\ 3 <= ml /\ ml <= rem_blk - rem_lits /\
        0 <= rem_lits - ll /\ rem_lits - ll <= rem_blk - ll - ml /\ rem_blk - ll - ml <= blk_cap /\
        1 <= nr1 /\ 1 <= nr2 /\ 1 <= nr3 /\ npos = pos + ll + ml /\ nr1 = rfc8878Dist ll off_val r1 r2 r3 /\
        nr2 = (if off_val = 1 /\ ll > 0 then r2 else r1) /\
        nr3 = (if (off_val = 1 /\ ll > 0) \/ (off_val = 2 /\ ll > 0) \/ (off_val = 1 /\ ll = 0) then r3 else r2) /\
        copyMatchBytewise (src.take (pos + ll).toNat) nr1.toNat ml.toNat = src.take (pos + ll + ml).toNat) := by
  dsimp only; unfold codec_emit_zstd_check_and_step_repeat_typed; rw [u8Len_n]; dsimp only
  let blk_cap := if win < 131072 then win else 131072
  rw [show (if _h : win < 131072 then win else 131072) = blk_cap by simp only [blk_cap, dite_eq_ite]]
  generalize hpt : (if _h : win >= 1 then if _h : win <= 1073741824 then if _h : rem_blk >= 1 then
    if _h : rem_blk <= blk_cap then if _h : rem_lits >= 0 then
    if _h : rem_lits <= rem_blk then if _h : r1 >= 1 then if _h : r2 >= 1 then if _h : r3 >= 1 then
    if _h : off_val >= 1 then if _h : off_val <= 1073741827 then
    if _h : codec_emit_check_lit_span_typed (src.length : Int) pos ll = true then decide (ll <= rem_lits)
    else false else false else false else false else false else false else false else false else false
    else false else false else false) = cond
  cases cond
  . simp only [Bool.not_false, dite_true]
    exact And.intro (fun _ => And.intro trivial (And.intro trivial (And.intro trivial trivial))) (fun h => by omega)
  . simp only [Bool.not_true, Bool.false_eq_true, dite_false]
    have p1 := dite_b_elim hpt; have p2 := dite_b_elim p1.2; have p3 := dite_b_elim p2.2; have p4 := dite_b_elim p3.2
    have p5 := dite_b_elim p4.2; have p6 := dite_b_elim p5.2; have p7 := dite_b_elim p6.2; have p8 := dite_b_elim p7.2
    have p9 := dite_b_elim p8.2; have p10 := dite_b_elim p9.2; have p11 := dite_b_elim p10.2; have p12 :=
      dite_b_elim p11.2
    have hll_rl : ll <= rem_lits := decide_eq_true_eq.mp p12.2
    have hls := (extracted_check_lit_span_iff _ _ _).mp p12.1
    split
    . rename_i hmeta; split
      . rename_i hmr; split
        . rename_i hml0; split
          . rename_i hbm; have hm := (extracted_check_match_meta_iff _ _ _ _ _ _ _).mp hmeta
            refine And.intro (fun h => absurd h (by omega)) (fun _ => ?_)
            have hnr1 : codec_emit_zstd_next_r1_typed ll off_val r1 r2 r3 =
              codec_emit_zstd_resolve_dist_typed ll off_val r1 r2 r3 := rfl
            have hnr2 : codec_emit_zstd_next_r2_typed ll off_val r1 r2 = (if off_val = 1 /\
              ll > 0 then r2 else r1) := by
              unfold codec_emit_zstd_next_r2_typed; by_cases h1 : off_val = 1 <;> by_cases h2 : ll > 0 <;> simp [h1, h2]
            have hnr3 : codec_emit_zstd_next_r3_typed ll off_val r2 r3 =
                (if (off_val = 1 /\ ll > 0) \/ (off_val = 2 /\ ll > 0) \/ (off_val = 1 /\ ll = 0) then r3 else r2) := by
              unfold codec_emit_zstd_next_r3_typed
              by_cases h1 : off_val = 1 <;> by_cases h2 : off_val = 2 <;> by_cases h3 : ll > 0 <;> by_cases h4 : ll =
                0 <;> simp [h1, h2, h3, h4]
            have hbm' : codec_emit_bytes_match_at_p_typed src ((pos + ll).toNat : Int)
                ((codec_emit_zstd_resolve_dist_typed ll off_val r1 r2 r3).toNat : Int) (ml.toNat : Int) = true := by
              simpa only [show ((pos + ll).toNat : Int) = pos + ll by omega,
                show ((codec_emit_zstd_resolve_dist_typed ll off_val r1 r2 r3).toNat : Int) =
                  codec_emit_zstd_resolve_dist_typed ll off_val r1 r2 r3 by omega, show (ml.toNat : Int) = ml
                    by omega] using hbm
            have hcopy := extracted_bytes_match_periodic_exact src hb (pos + ll).toNat
              (codec_emit_zstd_resolve_dist_typed ll off_val r1 r2 r3).toNat ml.toNat (by omega) (by omega)
                (by omega) hbm'
            refine And.intro p1.1 (And.intro p2.1 (And.intro p3.1 (And.intro p4.1 (And.intro p5.1 (And.intro p6.1
              (And.intro hls.2.2.2.1 (And.intro hll_rl (And.intro hm.2.2.2.2.2.2.1 (And.intro hmr
                (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro hm.2.2.2.1
                  (And.intro (by rw [hnr2]; split <;> omega) (And.intro (by rw [hnr3]; split <;> omega)
                    (And.intro rfl (And.intro (extracted_zstd_resolve_dist_rfc8878 ll off_val r1 r2 r3)
                      (And.intro hnr2 (And.intro hnr3 ?_)))))))))))))))))))
            simpa [hnr1, show (pos + ll).toNat + ml.toNat = (pos + ll + ml).toNat by omega] using hcopy
          . exact And.intro (fun _ => And.intro rfl (And.intro rfl (And.intro rfl rfl))) (fun h => by omega)
        . simp only [Bool.false_eq_true, dite_false]
          exact And.intro (fun _ => And.intro trivial (And.intro trivial (And.intro trivial trivial)))
            (fun h => by omega)
      . simp only [Bool.false_eq_true, dite_false]
        exact And.intro (fun _ => And.intro trivial (And.intro trivial (And.intro trivial trivial))) (fun h => by omega)
    . simp only [Bool.false_eq_true, dite_false]
      exact And.intro (fun _ => And.intro trivial (And.intro trivial (And.intro trivial trivial))) (fun h => by omega)
theorem extracted_bad_tokens_rejected :
    codec_emit_check_match_meta_typed 16 8 0 4 65535 4 16 = false /\
    codec_emit_check_seq_token_typed [65, 65, 65, 65] 0 4 0 0 65535 4 16 = 4 /\
    codec_emit_check_match_meta_typed 16 4 5 4 65535 4 16 = false /\
    codec_emit_check_match_meta_typed 100 50 40 4 32 4 100 = false /\
    codec_emit_checked_plan_valid_p_typed [65, 65, 65, 65] [4, 0, 0, 99] 1 65535 4 16 16 = false /\
    codec_emit_bytes_match_at_p_typed [65, 65, 65, 66] 1 1 3 = false /\
    codec_emit_checked_plan_valid_p_typed [65, 65, 65, 65] [0, 0, 0, 4, 0, 0] 2 65535 4 16 16 = false /\
    codec_emit_lz4_plan_valid_p_typed (List.replicate 16 65) [4, 4, 8, 4, 0, 0] 2 = false /\
    codec_emit_lz4_plan_valid_p_typed (List.replicate 15 65) [4, 4, 5, 6, 0, 0] 2 = false /\
    lz4WireDecode (codec_emit_checked_emit_lz4_u8_typed (List.replicate 280 65) [260, 258, 10, 10, 0, 0] 2) = some
      (List.replicate 280 65) /\
    lz4WireDecode (codec_emit_checked_emit_lz4_u8_typed (List.replicate 270 65) [270, 0, 0] 1) = some
      (List.replicate 270 65) /\
    codec_emit_zstd_check_and_step_repeat_typed [65, 65, 65, 65] 0 1 4 3 1 4 8 1024 1025 1 =
      CodecEmitZstdseqstep.codec_emit_zstdseqstep (-1) 1 4 8 /\
    codec_emit_zstd_resolve_dist_typed 1 0 1 4 8 = 0 /\
    codec_emit_zstd_check_and_step_repeat_typed (List.replicate 1025 65) 0 1 4 1024 1 4 8 1024 1024 1 =
      CodecEmitZstdseqstep.codec_emit_zstdseqstep (-1) 1 4 8 /\
    codec_emit_zstd_resolve_dist_typed 0 1 1 4 8 = 4 /\
    codec_emit_zstd_check_and_step_repeat_typed [65, 65, 65, 65] 1 0 3 3 1 4 8 1024 1024 0 =
      CodecEmitZstdseqstep.codec_emit_zstdseqstep (-1) 1 4 8 := by
  refine And.intro rfl (And.intro rfl (And.intro rfl (And.intro rfl (And.intro rfl (And.intro ?_ (And.intro ?_
    (And.intro rfl (And.intro rfl (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro rfl
      (And.intro ?_ (And.intro rfl ?_))))))))))))))
  . cases h : codec_emit_bytes_match_at_p_typed [65, 65, 65, 66] 1 1 3
    . rfl
    . have h2 := bytes_match_implies_eq [65, 65, 65, 66]
        (fun b hb => by cases hb with | head => omega | tail _ hb => cases hb with
          | head => omega | tail _ hb => cases hb with | head => omega | tail _ hb => cases hb with
          | head => omega | tail _ hb => cases hb) 3 1 1 (by omega) (by omega) (by simp) h 2 (by omega)
      simp at h2
  . unfold codec_emit_checked_plan_valid_p_typed codec_emit_validate_plan_loop_typed
    simp only [aU8VecLenTyped, aI32VecLenTyped, aI32VecRefTyped, aI32Wrap, codec_emit_valid_bounds_p_typed]; decide
  . exact lz4_wire_roundtrip_exact (List.replicate 280 65) [260, 258, 10, 10, 0, 0] 2
      (fun b hb => by have h := List.mem_replicate.mp hb; omega) (by simp only [List.length_replicate]; omega)
  . exact lz4_wire_roundtrip_exact (List.replicate 270 65) [270, 0, 0] 1
      (fun b hb => by have h := List.mem_replicate.mp hb; omega) (by simp only [List.length_replicate]; omega)
  all_goals unfold codec_emit_zstd_check_and_step_repeat_typed
  all_goals (try rw [show aU8VecLenTyped (List.replicate 1025 65) = 1025
    by simp only [aU8VecLenTyped, List.length_replicate]; rfl])
  all_goals (simp only [aU8VecLenTyped, codec_emit_check_lit_span_typed, codec_emit_zstd_resolve_dist_typed,
    codec_emit_check_match_meta_typed]; rfl)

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
