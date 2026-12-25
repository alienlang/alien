-- @alien-proof: extracted
/-
  PemCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/pem_checked.aln` (RFC 7468 Strict PEM Validator, Non-Malleable
  Standard Base64 Decoder & Canonical 64-Col Encoder), extracted mechanically into
  `PemCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import AlienTypedPrelude
import PemCheckedExtracted

namespace PemCheckedProof
open AlienPrelude AlienTypedPrelude PemCheckedExtracted
section Universal
variable [AValModel]
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Universal Base64, Flags, Undersized-Meta & Overwrite Independence -/

private theorem dpos {c : Prop} [Decidable c] {A : Sort _} {t : c -> A} {e : Not c -> A} (h : c) :
    dite c t e = t h := by simp only [h, dite_true]

private theorem dneg {c : Prop} [Decidable c] {A : Sort _} {t : c -> A} {e : Not c -> A} (h : Not c) :
    dite c t e = e h := by simp only [h, dite_false]

private theorem ite_true_or (a : Prop) [Decidable a] (b : Bool) : ((if a then true else b) = true) <-> (a \/ b =
    true) := by
  by_cases h : a <;> simp only [h, reduceIte, true_or, false_or]

/-- Universal metadata constructor invariant: `pem-meta-new` allocates 10 slots all set to `-1`,
    with `pem-meta-rc = -1`. -/
theorem pem_meta_new_exact :
    aI64VecLenTyped pem_checked_pem_meta_new_typed = 10 /\
    (forall i : Int, 0 <= i -> i < 10 -> aI64VecRefTyped pem_checked_pem_meta_new_typed i = -1) /\
    pem_checked_pem_meta_rc_typed pem_checked_pem_meta_new_typed = -1 :=
  And.intro (alien_i64Len_make 10 (-1) (by decide))
    (And.intro (fun i hi0 hi1 => alien_i64Ref_make 10 (-1) i hi0 hi1) (by decide))

/-- Universal Standard Base64 (RFC 4648 Section 4) bijection between `[0..63]` and the 64-byte ASCII
    alphabet (`A-Z`, `a-z`, `0-9`, `+`, `/`), plus universal `-1` rejection of every non-alphabet
    byte and `0` fallback for out-of-range values. -/
theorem pem_b64_std_bijection_universal :
    (forall v : Int, 0 <= v -> v <= 63 ->
      pem_checked_b64_std_val_typed (pem_checked_b64_std_char_typed v) = v) /\
    (forall b : Int, pem_checked_b64_std_val_typed b >= 0 ->
      pem_checked_b64_std_val_typed b <= 63 /\
      pem_checked_b64_std_char_typed (pem_checked_b64_std_val_typed b) = b) /\
    (forall b : Int, Not (65 <= b /\ b <= 90) -> Not (97 <= b /\ b <= 122) -> Not (48 <= b /\ b <= 57) ->
      Ne b 43 -> Ne b 47 -> pem_checked_b64_std_val_typed b = -1) /\
    (forall v : Int, (v < 0 \/ v > 63) -> pem_checked_b64_std_char_typed v = 0) := by
  refine And.intro (fun v h0 h1 => ?_) (And.intro (fun b hb => ?_) (And.intro (fun b h1 h2 h3 h4 h5 => ?_)
    (fun v hv => ?_)))
  . have : v <= 25 \/ (26 <= v /\ v <= 51) \/ (52 <= v /\ v <= 61) \/ v = 62 \/ v = 63 := by omega
    rcases this with h | h | h | h | h <;> simp (disch := omega) only [pem_checked_b64_std_char_typed,
      pem_checked_b64_std_val_typed, dpos, dneg, Bool.and_eq_true, decide_eq_true_eq, dite_true, dite_false] <;> omega
  . have : (65 <= b /\ b <= 90) \/ (97 <= b /\ b <= 122) \/ (48 <= b /\ b <= 57) \/ b = 43 \/ b = 47 \/
      (Not (65 <= b /\ b <= 90) /\ Not (97 <= b /\ b <= 122) /\ Not (48 <= b /\ b <= 57) /\ Ne b 43 /\ Ne b 47) := by
      omega
    rcases this with h | h | h | h | h | h <;> simp (disch := omega) only [pem_checked_b64_std_char_typed,
      pem_checked_b64_std_val_typed, dpos, dneg, Bool.and_eq_true, decide_eq_true_eq, dite_true, dite_false] at hb |-
          <;> omega
  all_goals simp (disch := omega) only [pem_checked_b64_std_char_typed, pem_checked_b64_std_val_typed, dpos, dneg,
    Bool.and_eq_true, decide_eq_true_eq]

/-- Universal non-malleable Base64 trailing-bit impossibility (RFC 4648 Section 3.5 / RFC 7468):
    - Every 1-pad quantum (`qpos = 3, pad = 0`) whose previous sextet `c2` lies in `[0, 63]` with
      `(c2 &&& 3) != 0` (`Int.fmod c2 4 != 0`) is rejected: `b64-pad-bits-ok? = false` and
      `b64-step-pad = -10`; the `b64-line-step = -10` claim additionally requires the current
      byte `buf[i]` to be `=` (`61`).
    - Every 2-pad quantum (`qpos = 2, pad = 0`) whose previous sextet `c1` lies in `[0, 63]` with
      `(c1 &&& 15) != 0` (`Int.fmod c1 16 != 0`) is rejected: `b64-pad-bits-ok? = false` and
      `b64-step-pad = -10`; the `b64-line-step = -10` claim again requires `buf[i]` to be `=`.
    - Zero trailing bits with a sextet in `[0, 63]` are accepted (`12` for 1-pad, `7` for 2-pad).
    - `b64-pad-bits-ok?` rejects every previous sextet outside `[0, 63]`. -/
theorem pem_b64_trailing_bits_impossibility_universal :
    (forall c2 : Int, 0 <= c2 -> c2 <= 63 -> Ne (Int.fmod c2 4) 0 ->
      pem_checked_b64_pad_bits_ok_p_typed 1 c2 = false /\
      pem_checked_b64_step_pad_typed 3 0 c2 = -10 /\
      forall (buf : List Int) (i end_ cap flags : Int),
        pem_checked_get_u8_typed buf i = 61 ->
        pem_checked_b64_line_step_typed buf i end_ cap flags (3 + c2 * 16) = -10) /\
    (forall c1 : Int, 0 <= c1 -> c1 <= 63 -> Ne (Int.fmod c1 16) 0 ->
      pem_checked_b64_pad_bits_ok_p_typed 2 c1 = false /\
      pem_checked_b64_step_pad_typed 2 0 c1 = -10 /\
      forall (buf : List Int) (i end_ cap flags : Int),
        pem_checked_get_u8_typed buf i = 61 ->
        pem_checked_b64_line_step_typed buf i end_ cap flags (2 + c1 * 16) = -10) /\
    (forall c2 : Int, 0 <= c2 -> c2 <= 63 -> Int.fmod c2 4 = 0 ->
      pem_checked_b64_pad_bits_ok_p_typed 1 c2 = true /\
      pem_checked_b64_step_pad_typed 3 0 c2 = 12) /\
    (forall c1 : Int, 0 <= c1 -> c1 <= 63 -> Int.fmod c1 16 = 0 ->
      pem_checked_b64_pad_bits_ok_p_typed 2 c1 = true /\
      pem_checked_b64_step_pad_typed 2 0 c1 = 7) /\
    (forall pad prev : Int, (prev < 0 \/ prev > 63) ->
      pem_checked_b64_pad_bits_ok_p_typed pad prev = false) := by
  refine And.intro (fun c h0 h63 hmod => ?_) (And.intro (fun c h0 h63 hmod => ?_) (And.intro
    (fun c h0 h63 hmod => ?_) (And.intro (fun c h0 h63 hmod => ?_) (fun pad prev hout => ?_)))) <;>
  (try simp only [alien_fmod_pos_eq _ 4 (by decide), alien_fmod_pos_eq _ 16 (by decide)] at hmod) <;>
  simp (disch := omega) only [pem_checked_b64_pad_bits_ok_p_typed, pem_checked_b64_step_pad_typed, dpos, dneg,
    alien_fmod_pos_eq _ 4 (by decide), alien_fmod_pos_eq _ 16 (by decide), Bool.or_eq_true, Bool.and_eq_true,
    decide_eq_true_eq, decide_eq_false_iff_not, Int.reduceEq, and_self, and_false, dite_true, dite_false,
    true_and, and_true, not_false_eq_true] <;>
  (try omega) <;> refine And.intro (by omega) (fun buf i end_ cap flags hb => ?_) <;>
  simp (disch := omega) only [pem_checked_b64_line_step_typed, hb, show pem_checked_b64_std_val_typed 61 = -1 by decide,
    alien_fmod_pos_eq _ 4 (by decide), alien_fmod_pos_eq _ 16 (by decide), alien_fdiv_pos_eq _ 4 (by decide),
    alien_fdiv_pos_eq _ 16 (by decide),
    show (3 + c * 16) % 4 = 3 by omega, show (2 + c * 16) % 4 = 2 by omega, show (3 + c * 16) / 4 % 4 = 0 by omega,
    show (2 + c * 16) / 4 % 4 = 0 by omega, show (3 + c * 16) / 16 = c by omega, show (2 + c * 16) / 16 = c by omega,
    dpos, dneg, Int.reduceEq, pem_checked_b64_step_pad_typed, pem_checked_b64_pad_bits_ok_p_typed, decide_eq_true_eq,
    Bool.and_eq_true, Bool.or_eq_true, dite_true, dite_false, true_and, and_true]

/-! ### AVal-Level Meta & Body-Scan Helpers (Mechanical `AVal` Extraction) -/

private theorem aTruth_aBool_true : aTruth (aBool true) = true := rfl
private theorem aTruth_aBool_false : aTruth (aBool false) = false := rfl
private theorem aGuardTy_true (x v : AVal) : aGuardTy true x v = v := rfl
private theorem aIsU8Vec_u8vec (xs : List Int) : aIsU8Vec (AVal.u8vec xs) = true := rfl
private theorem aIsI64Vec_i64vec (xs : List Int) : aIsI64Vec (AVal.i64vec xs) = true := rfl

private theorem put_i64_av_eq (mt : List Int) (i v : Int) (hi : aIn61 (AVal.int i) = true)
    (hv : aIn61 (AVal.int v) = true) (h0 : 0 <= i) (h1 : i < (mt.length : Int)) :
    pem_checked_put_i64 (AVal.i64vec mt) (AVal.int i) (AVal.int v) = AVal.i64vec (mt.set i.toNat v) := by
  simp only [pem_checked_put_i64, aIsI64Vec, hi, hv, aGuardTy, aGuard, aI64VecLen, aGe, aLt, aI64VecSet,
    show decide (i >= 0) = true by simp; omega, show decide (i < (mt.length : Int)) = true by simp; omega,
    aTruth_aBool_true, reduceIte, show Not (i < 0) by omega, show Not (i >= Int.ofNat mt.length) by
    rw [Int.ofNat_eq_natCast]; omega, decide_false, Bool.or_self, Bool.false_eq_true]

private theorem meta_write_av_eq (mt : List Int) (hm : 10 <= mt.length)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int)
    (h0 : aIn61 (AVal.int s0) = true) (h1 : aIn61 (AVal.int s1) = true)
    (h2 : aIn61 (AVal.int s2) = true) (h3 : aIn61 (AVal.int s3) = true)
    (h4 : aIn61 (AVal.int s4) = true) (h5 : aIn61 (AVal.int s5) = true)
    (h6 : aIn61 (AVal.int s6) = true) (h7 : aIn61 (AVal.int s7) = true)
    (h8 : aIn61 (AVal.int s8) = true) (h9 : aIn61 (AVal.int s9) = true) :
    exists mt', pem_checked_meta_write (AVal.i64vec mt) (AVal.int s0) (AVal.int s1) (AVal.int s2)
        (AVal.int s3) (AVal.int s4) (AVal.int s5) (AVal.int s6) (AVal.int s7) (AVal.int s8) (AVal.int s9) =
      AVal.i64vec mt' /\ mt'.length = mt.length /\
      (forall i : Int, 0 <= i -> i < 10 ->
        aI64VecRef (AVal.i64vec mt') (AVal.int i) =
        AVal.int (if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
                  else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
                  else if i = 8 then s8 else s9)) := by
  simp only [pem_checked_meta_write, aIsI64Vec, h0, h1, h2, h3, h4, h5, h6, h7, h8, h9, aGuardTy, aGuard,
    aI64VecLen, aLt, show Not ((mt.length : Int) < 10) by omega, decide_false, aTruth_aBool_false, reduceIte]
  simp (disch := first | assumption | decide | omega | (simp only [List.length_set]; omega)) only [put_i64_av_eq]
  refine Exists.intro _ (And.intro rfl (And.intro (by simp only [List.length_set]) (fun i hi0 hi1 => ?_)))
  simp only [aI64VecRef, show Not (i < 0) by omega, reduceIte]
  have : i = 9 \/ i = 8 \/ i = 7 \/ i = 6 \/ i = 5 \/ i = 4 \/ i = 3 \/ i = 2 \/ i = 1 \/ i = 0 := by omega
  rcases this with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
    simp (disch := first | omega | (simp only [List.length_set]; omega)) only [List.getElem?_set_ne,
      List.getElem?_set_self] <;> rfl

private theorem in61_int {v : AVal} (h : aIn61 v = true) : v = AVal.int (aUnboxInt v) := by
  cases v <;> simp_all [aIn61]

private def metaEq (v1 v2 : AVal) : Prop :=
  v1 = v2 \/
  (aIsI64Vec v1 = true /\ aIsI64Vec v2 = true /\
   (forall i : Int, 0 <= i -> i < 10 -> aI64VecRef v1 (AVal.int i) = aI64VecRef v2 (AVal.int i)) /\
   pem_checked_pem_meta_rc v1 = pem_checked_pem_meta_rc v2)

private theorem metaEq_elim {v1 v2 : AVal} (h : metaEq v1 v2) :
    (forall i : Int, 0 <= i -> i < 10 -> aI64VecRef v1 (AVal.int i) = aI64VecRef v2 (AVal.int i)) /\
    pem_checked_pem_meta_rc v1 = pem_checked_pem_meta_rc v2 := by
  rcases h with rfl | h
  . exact And.intro (fun _ _ _ => rfl) rfl
  . exact h.2.2

private theorem metaEq_guard (b : Bool) (v1 v2 : AVal) (h : b = true -> metaEq v1 v2) :
    metaEq (aGuard b v1) (aGuard b v2) := by
  cases b
  . exact Or.inl rfl
  . exact h rfl

private theorem metaEq_ite (c : Prop) [Decidable c] (t1 t2 e1 e2 : AVal)
    (ht : c -> metaEq t1 t2) (he : Not c -> metaEq e1 e2) :
    metaEq (if c then t1 else e1) (if c then t2 else e2) := by
  by_cases hc : c
  . simp only [hc, reduceIte]; exact ht hc
  . simp only [hc, reduceIte]; exact he hc

private theorem metaEq_guardTy {v1 v2 : AVal} (h : metaEq v1 v2) :
    metaEq (aGuardTy (aIsI64Vec v1) v1 v1) (aGuardTy (aIsI64Vec v2) v2 v2) := by
  rcases h with rfl | h
  . exact Or.inl rfl
  . simp only [aGuardTy, h.1, h.2.1, reduceIte]; exact Or.inr h

private theorem meta_rc_of (m : List Int) (hm : 10 <= m.length) (v : Int) (hv : aIn61 (AVal.int v) = true)
    (h0 : aI64VecRef (AVal.i64vec m) (AVal.int 0) = AVal.int v) :
    pem_checked_pem_meta_rc (AVal.i64vec m) = AVal.int v := by
  simp only [pem_checked_pem_meta_rc, pem_checked_get_i64, aIsI64Vec, aGuardTy, aGuard, aI64VecLen, aLt, aGe,
    show Not ((m.length : Int) < 10) by omega, show ((0 : Int) < (m.length : Int)) by omega,
    show ((0 : Int) >= 0) by omega, show aIn61 (AVal.int 0) = true by decide, decide_true, decide_false,
    aTruth_aBool_true, aTruth_aBool_false, h0, aRet61, hv, Bool.false_eq_true, reduceIte]

private theorem meta_write_av_indep (mt1 mt2 : List Int) (hm1 : 10 <= mt1.length) (hm2 : 10 <= mt2.length)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : AVal) :
    metaEq (pem_checked_meta_write (AVal.i64vec mt1) s0 s1 s2 s3 s4 s5 s6 s7 s8 s9)
           (pem_checked_meta_write (AVal.i64vec mt2) s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) := by
  unfold pem_checked_meta_write
  simp only [aIsI64Vec_i64vec, aGuardTy_true]
  refine metaEq_guard _ _ _ (fun h0 => metaEq_guard _ _ _ (fun h1 => metaEq_guard _ _ _ (fun h2 => metaEq_guard _ _ _
    (fun h3 => metaEq_guard _ _ _ (fun h4 => metaEq_guard _ _ _ (fun h5 => metaEq_guard _ _ _ (fun h6 =>
    metaEq_guard _ _ _ (fun h7 => metaEq_guard _ _ _ (fun h8 => metaEq_guard _ _ _ (fun h9 => ?_))))))))))
  rw [in61_int h0, in61_int h1, in61_int h2, in61_int h3, in61_int h4, in61_int h5, in61_int h6, in61_int h7,
    in61_int h8, in61_int h9] at *
  match meta_write_av_eq mt1 hm1 _ _ _ _ _ _ _ _ _ _ h0 h1 h2 h3 h4 h5 h6 h7 h8 h9,
    meta_write_av_eq mt2 hm2 _ _ _ _ _ _ _ _ _ _ h0 h1 h2 h3 h4 h5 h6 h7 h8 h9 with
  | .intro m1 r1, .intro m2 r2 =>
    simp only [pem_checked_meta_write, aIsI64Vec_i64vec, aGuardTy_true, aGuard, h0, h1, h2, h3, h4, h5, h6, h7, h8,
      h9, reduceIte] at r1 r2
    rw [r1.1, r2.1]
    refine Or.inr (And.intro rfl (And.intro rfl (And.intro (fun i hi0 hi1 => by rw [r1.2.2 i hi0 hi1,
      r2.2.2 i hi0 hi1]) ?_)))
    rw [meta_rc_of m1 (by omega) _ h0 (by simpa using r1.2.2 0 (by omega) (by omega)),
      meta_rc_of m2 (by omega) _ h0 (by simpa using r2.2.2 0 (by omega) (by omega))]

private theorem meta_fail_av_indep (mt1 mt2 : List Int) (hm1 : 10 <= mt1.length) (hm2 : 10 <= mt2.length)
    (err : AVal) :
    metaEq (pem_checked_meta_fail (AVal.i64vec mt1) err) (pem_checked_meta_fail (AVal.i64vec mt2) err) := by
  unfold pem_checked_meta_fail
  simp only [aIsI64Vec_i64vec, aGuardTy_true]
  exact metaEq_guard _ _ _ (fun _ => metaEq_guardTy (meta_write_av_indep mt1 mt2 hm1 hm2 err (AVal.int (-1))
    (AVal.int (-1)) (AVal.int (-1)) (AVal.int (-1)) (AVal.int (-1)) (AVal.int (-1)) (AVal.int (-1)) (AVal.int (-1))
    (AVal.int (-1))))

private theorem meta_fail_av (mt : List Int) (hm : 10 <= mt.length) (err : Int) (herr : aIn61 (AVal.int err) = true) :
    aIsI64Vec (pem_checked_meta_fail (AVal.i64vec mt) (AVal.int err)) = true /\
    pem_checked_pem_meta_rc (pem_checked_meta_fail (AVal.i64vec mt) (AVal.int err)) = AVal.int err := by
  have hn : aIn61 (AVal.int (-1)) = true := by decide
  match meta_write_av_eq mt hm err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) herr hn hn hn hn hn hn hn hn hn with
  | .intro m r =>
    simp only [pem_checked_meta_fail, aIsI64Vec, herr, aGuardTy, aGuard, r.1, reduceIte]
    exact And.intro trivial (meta_rc_of m (by omega) err herr (by simpa using r.2.2 0 (by omega) (by omega)))

private theorem scan_body_into_av_indep (fuel : Nat) :
    forall (buf : List Int) (cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev rem : AVal)
      (mt1 mt2 : List Int) (_hm1 : 10 <= mt1.length) (_hm2 : 10 <= mt2.length),
    metaEq (pem_checked_scan_body_into fuel (AVal.u8vec buf) cur end_ cap flags max_der bs lid ls le_ body_s st cnt
      lines prev (AVal.i64vec mt1) rem)
           (pem_checked_scan_body_into fuel (AVal.u8vec buf) cur end_ cap flags max_der bs lid ls le_ body_s st cnt
      lines prev (AVal.i64vec mt2) rem) := by
  induction fuel with
  | zero => intros; unfold pem_checked_scan_body_into; exact Or.inl rfl
  | succ f ih =>
    intro buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev rem mt1 mt2 hm1 hm2
    unfold pem_checked_scan_body_into
    simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, aGuardTy_true]
    repeat (apply metaEq_guard; intro _)
    apply metaEq_guardTy
    have hw := meta_write_av_indep mt1 mt2 hm1 hm2
    have hf := meta_fail_av_indep mt1 mt2 hm1 hm2
    have hi := fun cur cap st cnt lines prev rem => ih buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt
      lines prev rem mt1 mt2 hm1 hm2
    repeat (first | exact hf _ | exact hw _ _ _ _ _ _ _ _ _ _ | exact hi _ _ _ _ _ _ _ | (apply metaEq_ite <;> intro _))

private theorem meta_new_av_eq : pem_checked_pem_meta_new = AVal.i64vec (List.replicate 10 (-1)) := by
  simp only [pem_checked_pem_meta_new, aI64VecMake, aIsI64Vec, aGuardTy, show Not ((10 : Int) < 0) by omega,
    reduceIte]; rfl

/-- Universal `flags` range validation: `pem-flags-valid?` holds iff `0 <= flags <= 15`. Moreover,
    under the six `aIn61` 61-bit fixnum guards on `pos`, `end_`, `flags`, `mask`, `max_pem`, and
    `max_der`, any out-of-range `flags` (`< 0` or `> 15`) universally yields return code `-1`:
    for `pem-validate-into` the claim concerns its metadata return code (`pem-meta-rc`) on any
    metadata buffer with at least 10 slots, and for `pem-validate` it concerns the returned value. -/
theorem pem_flags_bounds_universal :
    (forall flags : Int, pem_checked_pem_flags_valid_p_typed flags = true <-> (0 <= flags /\ flags <= 15)) /\
    (forall (fuel : Nat) (buf : List Int) (pos end_ flags mask max_pem max_der : Int) (mt : List Int),
      aIn61 (AVal.int pos) = true -> aIn61 (AVal.int end_) = true ->
      aIn61 (AVal.int flags) = true -> aIn61 (AVal.int mask) = true ->
      aIn61 (AVal.int max_pem) = true -> aIn61 (AVal.int max_der) = true ->
      (flags < 0 \/ flags > 15) -> 10 <= mt.length ->
      pem_checked_pem_meta_rc
        (pem_checked_pem_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
          (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) (AVal.i64vec mt)) =
            AVal.int (-1)) /\
    (forall (fuel : Nat) (buf : List Int) (pos end_ flags mask max_pem max_der : Int),
      aIn61 (AVal.int pos) = true -> aIn61 (AVal.int end_) = true ->
      aIn61 (AVal.int flags) = true -> aIn61 (AVal.int mask) = true ->
      aIn61 (AVal.int max_pem) = true -> aIn61 (AVal.int max_der) = true ->
      (flags < 0 \/ flags > 15) ->
      pem_checked_pem_validate fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) = AVal.int (-1)) := by
  have flags_inv : forall flags : Int, aIn61 (AVal.int flags) = true -> (flags < 0 \/ flags > 15) ->
      pem_checked_pem_flags_valid_p (AVal.int flags) = AVal.nil := by
    intro flags hfl hbad
    simp only [pem_checked_pem_flags_valid_p, hfl, aGuard, aGe, aLe, aBool, aTruth, reduceIte]
    by_cases h0 : flags >= 0
    . simp only [h0, decide_true, reduceIte, show Not (flags <= 15) by omega, decide_false]; rfl
    . simp only [h0, decide_false, reduceIte, Bool.false_eq_true]
  refine And.intro (fun flags => ?_) (And.intro (fun fuel buf pos end_ flags mask max_pem max_der mt hpos hend hfl hmk
    hmp hmd hbad hmt => ?_) (fun fuel buf pos end_ flags mask max_pem max_der hpos hend hfl hmk hmp hmd hbad => ?_))
  . simp only [pem_checked_pem_flags_valid_p_typed, Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]
  . have fbb : pem_checked_pem_find_begin fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_) (AVal.int flags)
        (AVal.int max_pem) (AVal.int max_der) = AVal.int (-1) := by
      simp only [pem_checked_pem_find_begin, aIsU8Vec_u8vec, hpos, hend, hfl, hmp, hmd, aGuardTy_true, aGuard,
        reduceIte, flags_inv flags hfl hbad]
      generalize aNot (pem_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos) (AVal.int end_)) = x
      by_cases h : aTruth x = true <;> simp only [h, reduceIte, Bool.false_eq_true] <;> rfl
    have hf := meta_fail_av mt hmt (-1) (by decide)
    simp only [pem_checked_pem_validate_into, aIsU8Vec_u8vec, aIsI64Vec_i64vec, hpos, hend, hfl, hmk, hmp, hmd,
      aGuardTy_true, aGuard, aI64VecLen, aLt, show Not ((mt.length : Int) < 10) by omega, decide_false, decide_true,
      aTruth_aBool_false, aTruth_aBool_true, Bool.false_eq_true, reduceIte, fbb, show ((-1 : Int) <
          0) by omega, hf.1, hf.2]
  . simp only [pem_checked_pem_validate, aIsU8Vec_u8vec, hpos, hend, hfl, hmk, hmp, hmd, aGuardTy_true, aGuard,
      reduceIte, flags_inv flags hfl hbad]
    generalize aNot (pem_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos) (AVal.int end_)) = x
    by_cases h : aTruth x = true <;> simp only [h, reduceIte, Bool.false_eq_true] <;> rfl

/-- Universal undersized-meta fail-closed guarantee: if `mt.length < 10`, `pem-validate-into`
    leaves `mt` untouched and `pem-meta-rc` returns `-1`. -/
theorem pem_validate_into_undersized_meta_universal
    (fuel : Nat) (buf : List Int) (pos end_ flags mask max_pem max_der : Int) (mt : List Int)
    (hpos : aIn61 (AVal.int pos) = true) (hend : aIn61 (AVal.int end_) = true)
    (hfl : aIn61 (AVal.int flags) = true) (hmk : aIn61 (AVal.int mask) = true)
    (hmp : aIn61 (AVal.int max_pem) = true) (hmd : aIn61 (AVal.int max_der) = true)
    (hsmall : mt.length < 10) :
    pem_checked_pem_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
      (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) (AVal.i64vec mt) =
      AVal.i64vec mt /\
    pem_checked_pem_meta_rc
      (pem_checked_pem_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) (AVal.i64vec mt)) =
      AVal.int (-1) := by
  have heq : pem_checked_pem_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
      (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) (AVal.i64vec mt) = AVal.i64vec mt := by
    simp only [pem_checked_pem_validate_into, aIsU8Vec, aIsI64Vec, hpos, hend, hfl, hmk, hmp, hmd, aGuardTy, aGuard,
      aI64VecLen, aLt, show (mt.length : Int) < 10 by omega, decide_true, aTruth_aBool_true, reduceIte]
  refine And.intro heq ?_
  simp only [heq, pem_checked_pem_meta_rc, aIsI64Vec, aGuardTy, aI64VecLen, aLt, show (mt.length : Int) < 10 by omega,
    decide_true, aTruth_aBool_true, aRet61, show aIn61 (AVal.int (-1)) = true by decide, reduceIte]

private theorem validate_into_av_indep (fuel : Nat)
    (buf : List Int) (pos end_ flags mask max_pem max_der : AVal) (mt1 mt2 : List Int)
    (hm1 : 10 <= mt1.length) (hm2 : 10 <= mt2.length) :
    metaEq (pem_checked_pem_validate_into fuel (AVal.u8vec buf) pos end_ flags mask max_pem max_der
      (AVal.i64vec mt1)) (pem_checked_pem_validate_into fuel (AVal.u8vec buf) pos end_ flags mask max_pem max_der
      (AVal.i64vec mt2)) := by
  simp only [pem_checked_pem_validate_into, pem_checked_scan_body_meta, pem_checked_scan_body_into_run,
    aIsU8Vec_u8vec, aIsI64Vec_i64vec, aGuardTy_true, aI64VecLen, aLt, show Not ((mt1.length : Int) < 10) by omega,
    show Not ((mt2.length : Int) < 10) by omega, decide_false, aTruth_aBool_false, Bool.false_eq_true, reduceIte]
  have hf := meta_fail_av_indep mt1 mt2 hm1 hm2
  repeat (first | exact hf _ | exact scan_body_into_av_indep fuel buf _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ mt1 mt2 hm1 hm2 |
    (apply metaEq_guard; intro _) | apply metaEq_guardTy | (apply metaEq_ite <;> intro _))

/-- Universal reused-meta overwrite independence: for any two metadata buffers `mt1, mt2` of
    length `>= 10`, reading any slot `i` in `[0..9]` of the `pem-validate-into` result gives equal
    values for `mt1` and `mt2`, regardless of any stale prior contents. The conclusion is an
    equality of slot reads on the two results, not a trace of which slots were written. -/
theorem pem_validate_into_reused_overwrite_universal
    (fuel : Nat) (buf : List Int) (pos end_ flags mask max_pem max_der : AVal) (mt1 mt2 : List Int)
    (hm1 : 10 <= mt1.length) (hm2 : 10 <= mt2.length) :
    forall i : Int, 0 <= i -> i < 10 ->
      aI64VecRef (pem_checked_pem_validate_into fuel (AVal.u8vec buf) pos end_ flags mask max_pem max_der
        (AVal.i64vec mt1)) (AVal.int i) =
      aI64VecRef (pem_checked_pem_validate_into fuel (AVal.u8vec buf) pos end_ flags mask max_pem max_der
        (AVal.i64vec mt2)) (AVal.int i) := by
  -- proved against `pem-validate-into` here, not through `validate_into_av_indep`, so a change to the
  -- function fails this theorem itself
  refine (metaEq_elim ?_).1
  simp only [pem_checked_pem_validate_into, pem_checked_scan_body_meta, pem_checked_scan_body_into_run,
    aIsU8Vec_u8vec, aIsI64Vec_i64vec, aGuardTy_true, aI64VecLen, aLt, show Not ((mt1.length : Int) < 10) by omega,
    show Not ((mt2.length : Int) < 10) by omega, decide_false, aTruth_aBool_false, Bool.false_eq_true, reduceIte]
  have hf := meta_fail_av_indep mt1 mt2 hm1 hm2
  repeat (first | exact hf _ | exact scan_body_into_av_indep fuel buf _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ mt1 mt2 hm1 hm2 |
    (apply metaEq_guard; intro _) | apply metaEq_guardTy | (apply metaEq_ite <;> intro _))

private theorem rc_of_fb (fuel : Nat) (buf : List Int) (pos end_ flags mask max_pem max_der e : Int)
    (hpos : aIn61 (AVal.int pos) = true) (hend : aIn61 (AVal.int end_) = true)
    (hfl : aIn61 (AVal.int flags) = true) (hmk : aIn61 (AVal.int mask) = true)
    (hmp : aIn61 (AVal.int max_pem) = true) (hmd : aIn61 (AVal.int max_der) = true)
    (he : aIn61 (AVal.int e) = true) (hneg : e < 0)
    (hfb : pem_checked_pem_find_begin fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_) (AVal.int flags)
      (AVal.int max_pem) (AVal.int max_der) = AVal.int e) :
    pem_checked_pem_meta_rc (pem_checked_pem_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
      (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) pem_checked_pem_meta_new) =
        AVal.int e := by
  have hf := meta_fail_av (List.replicate 10 (-1)) (by simp) e he
  simp only [pem_checked_pem_validate_into, meta_new_av_eq, aIsU8Vec_u8vec, aIsI64Vec_i64vec, hpos, hend, hfl, hmk,
    hmp, hmd, aGuardTy_true, aGuard, aI64VecLen, show aTruth (aLt (AVal.int (List.replicate 10 (-1 : Int)).length)
    (AVal.int 10)) = false by decide, Bool.false_eq_true, reduceIte, hfb]
  simp only [aLt, hneg, decide_true, aTruth_aBool_true, aBool, reduceIte, hf.1, hf.2, aGuardTy_true, aTruth, aTrue]

/-- Universal wrapper propagation: under the six `aIn61` 61-bit fixnum guards on `pos`, `end_`,
    `flags`, `mask`, `max_pem`, and `max_der`, `pem-validate` equals
    `aRet61 (pem-meta-rc (pem-validate-into ...))` for any `mt` of length `>= 10`, `pem-valid?`
    equals `aGt (pem-validate ...) 0`, and `pem-validate-checked` wraps positive `r` in
    `result/ok r` and non-positive `r` in `result/err (pem-err-msg r)`. -/
theorem pem_wrapper_propagation_universal
    (fuel : Nat) (buf : List Int) (pos end_ flags mask max_pem max_der : Int)
    (hpos : aIn61 (AVal.int pos) = true) (hend : aIn61 (AVal.int end_) = true)
    (hfl : aIn61 (AVal.int flags) = true) (hmk : aIn61 (AVal.int mask) = true)
    (hmp : aIn61 (AVal.int max_pem) = true) (hmd : aIn61 (AVal.int max_der) = true) :
    (forall mt : List Int, 10 <= mt.length ->
      pem_checked_pem_validate fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) =
      aRet61 (pem_checked_pem_meta_rc
        (pem_checked_pem_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
          (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) (AVal.i64vec mt)))) /\
    pem_checked_pem_valid_p fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
      (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) =
      aGt (pem_checked_pem_validate fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
            (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der)) (AVal.int 0) /\
    (let r := pem_checked_pem_validate fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
                (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der)
     (aTruth (aGt r (AVal.int 0)) = true ->
       pem_checked_pem_validate_checked fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
         (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) =
       AVal.vec [AVal.err "__data_13:result/result:result/ok", r]) /\
     (aTruth (aGt r (AVal.int 0)) = false ->
       pem_checked_pem_validate_checked fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
         (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) =
       AVal.vec [AVal.err "__data_13:result/result:result/err", pem_checked_pem_err_msg r])) := by
  refine And.intro (fun mt hmt => ?_) (And.intro (by simp only [pem_checked_pem_valid_p, aIsU8Vec, hpos, hend, hfl,
    hmk, hmp, hmd, aGuardTy, aGuard, reduceIte]) (And.intro (fun hgt => ?_) (fun hng => ?_)))
  . rw [<- (metaEq_elim (validate_into_av_indep fuel buf _ _ _ _ _ _ (List.replicate 10 (-1)) mt (by simp)
      hmt)).2, <- meta_new_av_eq]
    have hrc := fun e => rc_of_fb fuel buf pos end_ flags mask max_pem max_der e hpos hend hfl hmk hmp hmd
    simp only [pem_checked_pem_validate, aIsU8Vec_u8vec, hpos, hend, hfl, hmk, hmp, hmd, aGuardTy_true, aGuard,
      reduceIte]
    by_cases h1 : aTruth (let o := aNot (pem_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos)
      (AVal.int end_)); if aTruth o then o else let o := aNot (pem_checked_pem_flags_valid_p (AVal.int flags));
      if aTruth o then o else let o := aLt (AVal.int max_pem) (AVal.int 0); if aTruth o then o
      else aLt (AVal.int max_der) (AVal.int 0)) = true
    . rw [h1, hrc (-1) (by decide) (by decide)
        (by simp only [pem_checked_pem_find_begin, aIsU8Vec_u8vec, hpos, hend, hfl,
        hmp, hmd, aGuardTy_true, aGuard, h1, reduceIte]; rfl)]; rfl
    . by_cases h2 : aTruth (if aTruth (aNot (pem_checked_flag_set_p (AVal.int flags) (AVal.int 2)))
        then aGt (aSub (AVal.int end_) (AVal.int pos)) (AVal.int max_pem) else AVal.nil) = true
      . rw [h2, hrc (-13) (by decide) (by decide) (by simp only [pem_checked_pem_find_begin, aIsU8Vec_u8vec, hpos, hend,
          hfl, hmp, hmd, aGuardTy_true, aGuard, h1, h2, reduceIte, Bool.false_eq_true]; rfl)]
        simp only [h1, h2, Bool.false_eq_true, reduceIte]
      . simp only [h1, h2, Bool.false_eq_true, reduceIte]
  . simp only [pem_checked_pem_validate_checked, aIsU8Vec, hpos, hend, hfl, hmk, hmp, hmd, aGuardTy, aGuard, hgt,
      reduceIte, show forall v, aIsDataTag "__data_13:result/result:result/ok"
        (AVal.vec [AVal.err "__data_13:result/result:result/ok", v]) = true from fun _ => rfl, Bool.true_or]
  . simp only [pem_checked_pem_validate_checked, aIsU8Vec, hpos, hend, hfl, hmk, hmp, hmd, aGuardTy, aGuard, hng,
      Bool.false_eq_true, reduceIte, show forall v, aIsDataTag "__data_13:result/result:result/err"
        (AVal.vec [AVal.err "__data_13:result/result:result/err", v]) = true from fun _ => rfl, Bool.or_true]

/-! ## Section 2: Universal Label, Cap, 61-Bit Fixnum Safety & Error-Unchanged `dst` -/

/-- Universal BEGIN/END label-mismatch impossibility (`-7`):
    Whenever an END boundary line is syntactically well-formed (`>= 15` bytes, `-----END ` prefix,
    `-----` suffix, valid RFC 7468 label) and `pem-bytes-eq?` returns `false` (in particular,
    whenever the BEGIN and END label lengths differ), `validate-end-line` universally returns `-7`. -/
theorem pem_label_mismatch_impossibility_universal
    (buf : List Int) (cur le end_ ls label_end st b64_cnt flags max_der : Int)
    (hlen : le - cur >= 15)
    (hpre : pem_checked_has_end_prefix_p_typed buf cur le = true)
    (hsuf : pem_checked_has_5_hyphens_p_typed buf (le - 5) le = true)
    (hlv : pem_checked_pem_label_valid_p_typed buf (cur + 9) (le - 5) = true) :
    (pem_checked_pem_bytes_eq_p_typed buf ls label_end (cur + 9) (le - 5) = false ->
      pem_checked_validate_end_line_typed buf cur le end_ ls label_end st b64_cnt flags max_der = -7) /\
    (Ne (label_end - ls) ((le - 5) - (cur + 9)) ->
      pem_checked_validate_end_line_typed buf cur le end_ ls label_end st b64_cnt flags max_der = -7) := by
  have h1 : forall hneq : pem_checked_pem_bytes_eq_p_typed buf ls label_end (cur + 9) (le - 5) = false,
      pem_checked_validate_end_line_typed buf cur le end_ ls label_end st b64_cnt flags max_der = -7 := fun hneq => by
    simp only [pem_checked_validate_end_line_typed, show Not (le - cur < 15) by omega, hpre, hsuf, hlv, hneq,
      Bool.not_true, Bool.not_false, Bool.false_eq_true, dite_true, dite_false]
  refine And.intro h1 (fun hne => h1 ?_)
  simp only [pem_checked_pem_bytes_eq_p_typed, show (((((((decide (ls < 0) || decide (cur + 9 < 0)) ||
    decide (ls > label_end)) || decide (cur + 9 > le - 5)) || decide (label_end > aU8VecLenTyped buf)) ||
    decide (le - 5 > aU8VecLenTyped buf)) || !decide (label_end - ls = le - 5 - (cur + 9)))) = true by
    simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; exact Or.inr hne, dite_true]

private theorem ite_aval_in_1_9 {c : Prop} [Decidable c] {a b : AVal}
    (ha : exists lid : Int, a = AVal.int lid /\ 1 <= lid /\ lid <= 9)
    (hb : exists lid : Int, b = AVal.int lid /\ 1 <= lid /\ lid <= 9) :
    exists lid : Int, (if c then a else b) = AVal.int lid /\ 1 <= lid /\ lid <= 9 := by
  by_cases hc : c <;> simp only [hc, reduceIte] <;> assumption

private theorem ret61_of {x : AVal} (h : exists lid : Int, x = AVal.int lid /\ 1 <= lid /\ lid <= 9) :
    exists lid : Int, aRet61 x = AVal.int lid /\ 1 <= lid /\ lid <= 9 := by
  match h with
  | .intro lid h => exact Exists.intro lid (And.intro (by simp only [h.1, aRet61, show aIn61 (AVal.int lid) = true
      by simp only [aIn61, decide_eq_true_eq]; omega, reduceIte]) h.2)

/-- Universal RFC 7468 label classifier (`1..9` / `-5`) and allowlist-mask rejection (`-8`):
    - Invalid labels always classify to `-5`; valid labels always classify into `[1..9]`.
    - `pem-label-mask` maps `1..9` to single-bit powers `1, 2, 4, 8, 16, 32, 64, 128, 256` and
      all other IDs to `0`.
    - Negative masks and out-of-range IDs are always rejected; `mask = 0` rejects every ID;
      `mask = 511` (`MASK-ALL`) accepts every ID in `[1..9]`; each singleton mask `pem-label-mask lid`
      accepts `lid` and rejects every other ID.
    - In `pem-validate-into` / `pem-validate`, when a valid BEGIN label's ID is disallowed by
      `mask` (and earlier bounds/flags/cap/header checks pass), the validator returns `-8`. -/
theorem pem_label_allowlist_and_classifier_universal :
    (forall (fuel : Nat) (buf : List Int) (ls le : Int),
      aIn61 (AVal.int ls) = true -> aIn61 (AVal.int le) = true ->
      aTruth (pem_checked_pem_label_valid_p fuel (AVal.u8vec buf) (AVal.int ls) (AVal.int le)) = false ->
      pem_checked_pem_classify_label fuel (AVal.u8vec buf) (AVal.int ls) (AVal.int le) = AVal.int (-5)) /\
    (forall (fuel : Nat) (buf : List Int) (ls le : Int),
      aIn61 (AVal.int ls) = true -> aIn61 (AVal.int le) = true ->
      aTruth (pem_checked_pem_label_valid_p fuel (AVal.u8vec buf) (AVal.int ls) (AVal.int le)) = true ->
      exists lid : Int,
        pem_checked_pem_classify_label fuel (AVal.u8vec buf) (AVal.int ls) (AVal.int le) = AVal.int lid /\
        1 <= lid /\ lid <= 9) /\
    (forall (mask lid : Int), (mask < 0 \/ lid < 1 \/ lid > 9) ->
      pem_checked_pem_label_allowed_p_typed mask lid = false) /\
    (forall lid : Int, pem_checked_pem_label_allowed_p_typed 0 lid = false) /\
    (forall lid : Int, 1 <= lid -> lid <= 9 ->
      pem_checked_pem_label_allowed_p_typed 511 lid = true /\
      pem_checked_pem_label_allowed_p_typed (pem_checked_pem_label_mask_typed lid) lid = true /\
      forall lid2 : Int, Ne lid2 lid ->
        pem_checked_pem_label_allowed_p_typed (pem_checked_pem_label_mask_typed lid) lid2 = false) /\
    (forall (buf : List Int) (pos end_ : Int),
      (pem_checked_get_u8_typed buf pos = 32 \/ pem_checked_get_u8_typed buf pos = 45) ->
      pem_checked_pem_label_valid_p_typed buf pos end_ = false) := by
  have hout : forall (mask lid : Int), (mask < 0 \/ lid < 1 \/ lid > 9) ->
      pem_checked_pem_label_allowed_p_typed mask lid = false := fun mask lid hbad => by
    by_cases hm : mask < 0
    . simp only [pem_checked_pem_label_allowed_p_typed, hm, decide_true, Bool.true_or, dite_true]
    . simp (disch := omega) only [pem_checked_pem_label_allowed_p_typed, pem_checked_pem_label_mask_typed, dpos, dneg,
        Bool.or_eq_true, decide_eq_true_eq, Int.le_refl, or_true, dite_true]
  have hin : forall lid : Int, 1 <= lid -> lid <= 9 -> lid = 1 \/ lid = 2 \/ lid = 3 \/ lid = 4 \/ lid = 5 \/
      lid = 6 \/ lid = 7 \/ lid = 8 \/ lid = 9 := fun lid h1 h9 => by omega
  refine And.intro (fun fuel buf ls le hls hle hinv => ?_) (And.intro (fun fuel buf ls le hls hle hval => ?_)
    (And.intro hout (And.intro (fun lid => ?_) (And.intro (fun lid h1 h9 => ?_) (fun buf pos end_ hsep => ?_)))))
  . have hnot : aTruth (aNot (pem_checked_pem_label_valid_p fuel (AVal.u8vec buf) (AVal.int ls) (AVal.int le))) =
        true := by simp only [aNot, hinv, aBool, Bool.not_false, reduceIte]; rfl
    simp only [pem_checked_pem_classify_label, aIsU8Vec_u8vec, hls, hle, aGuardTy_true, aGuard, hnot, reduceIte,
      aRet61]; rfl
  . have hnot : aTruth (aNot (pem_checked_pem_label_valid_p fuel (AVal.u8vec buf) (AVal.int ls) (AVal.int le))) =
        false := by simp only [aNot, hval, aBool, Bool.not_true, Bool.false_eq_true, reduceIte]; rfl
    simp only [pem_checked_pem_classify_label, aIsU8Vec_u8vec, hls, hle, aGuardTy_true, aGuard, hnot, reduceIte,
      Bool.false_eq_true]
    apply ret61_of
    repeat (first | exact Exists.intro _ (And.intro rfl (And.intro (by omega) (by omega))) | apply ite_aval_in_1_9)
  . by_cases h : 1 <= lid /\ lid <= 9
    . rcases hin lid h.1 h.2 with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
    . exact hout 0 lid (by omega)
  . refine And.intro ?_ (And.intro ?_ (fun lid2 hne => ?_))
    . rcases hin lid h1 h9 with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
    . rcases hin lid h1 h9 with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
    . by_cases h : 1 <= lid2 /\ lid2 <= 9
      . rcases hin lid h1 h9 with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
        rcases hin lid2 h.1 h.2 with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
        first | (exact absurd rfl hne) | decide
      . exact hout _ lid2 (by omega)
  . simp only [pem_checked_pem_label_valid_p_typed, dite_eq_ite, ite_true_or, decide_eq_true_eq]
    simp (disch := omega) only [dpos]
/-- Universal label-allowlist rejection (`-8`) in `pem-validate`: whenever all prefix checks
    succeed and `pem-label-allowed? mask lid = false`, `pem-validate` universally returns `-8`. -/
theorem pem_validate_label_disallowed_universal
    (fuel : Nat) (buf : List Int) (pos end_ flags mask max_pem max_der : Int)
    (hpos : aIn61 (AVal.int pos) = true) (hend : aIn61 (AVal.int end_) = true)
    (hfl : aIn61 (AVal.int flags) = true) (hmk : aIn61 (AVal.int mask) = true)
    (hmp : aIn61 (AVal.int max_pem) = true) (hmd : aIn61 (AVal.int max_der) = true)
    (hbad : aTruth (let __xal_or := aNot (pem_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos)
        (AVal.int end_));
                    if aTruth __xal_or then __xal_or else
                    let __xal_or := aNot (pem_checked_pem_flags_valid_p (AVal.int flags));
                    if aTruth __xal_or then __xal_or else
                    let __xal_or := aLt (AVal.int max_pem) (AVal.int 0);
                    if aTruth __xal_or then __xal_or else aLt (AVal.int max_der) (AVal.int 0)) = false)
    (hpost : aTruth (if aTruth (aNot (pem_checked_flag_set_p (AVal.int flags) (AVal.int 2)))
                     then aGt (aSub (AVal.int end_) (AVal.int pos)) (AVal.int max_pem) else AVal.nil) = false)
    (hne : aTruth (aNumEq (AVal.int pos) (AVal.int end_)) = false)
    (hcap_ne : let cap := if aTruth (aGt (aSub (AVal.int end_) (AVal.int pos)) (AVal.int max_pem))
                          then aAdd (AVal.int pos) (AVal.int max_pem) else AVal.int end_
               aTruth (aNumEq (AVal.int pos) cap) = false)
    (hbs : let cap := if aTruth (aGt (aSub (AVal.int end_) (AVal.int pos)) (AVal.int max_pem))
                      then aAdd (AVal.int pos) (AVal.int max_pem) else AVal.int end_
           let bs := if aTruth (pem_checked_flag_set_p (AVal.int flags) (AVal.int 1))
                     then pem_checked_find_begin fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_) cap (AVal.int
                         flags)
                     else AVal.int pos
           aTruth (aLt bs (AVal.int 0)) = false)
    (hble : let cap := if aTruth (aGt (aSub (AVal.int end_) (AVal.int pos)) (AVal.int max_pem))
                       then aAdd (AVal.int pos) (AVal.int max_pem) else AVal.int end_
            let bs := if aTruth (pem_checked_flag_set_p (AVal.int flags) (AVal.int 1))
                      then pem_checked_find_begin fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_) cap (AVal.int
                          flags)
                      else AVal.int pos
            let ble := pem_checked_scan_line_end fuel (AVal.u8vec buf) bs (AVal.int end_) cap (AVal.int flags)
            aTruth (aLt ble (AVal.int 0)) = false /\
            aTruth (aNot (pem_checked_has_begin_prefix_p (AVal.u8vec buf) bs ble)) = false /\
            aTruth (let __xal_or := aLt (aSub ble bs) (AVal.int 17);
                    if aTruth __xal_or then __xal_or else aNot (pem_checked_has_5_hyphens_p (AVal.u8vec buf) (aSub ble
                        (AVal.int 5)) ble)) = false /\
            let lid := pem_checked_pem_classify_label fuel (AVal.u8vec buf) (aAdd bs (AVal.int 11)) (aSub ble
                (AVal.int 5))
            aTruth (aLt lid (AVal.int 0)) = false /\
            aTruth (aNot (pem_checked_pem_label_allowed_p (AVal.int mask) lid)) = true) :
    pem_checked_pem_validate fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
      (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) = AVal.int (-8) := by
  unfold pem_checked_pem_validate pem_checked_pem_validate_into
  rw [meta_new_av_eq]
  have hble0 := hble.1; have hpre := hble.2.1; have hsuf := hble.2.2.1; have hlid0 := hble.2.2.2.1
  have hdis := hble.2.2.2.2
  have hcap_ne' := hcap_ne; dsimp only at hcap_ne' hbs hble0 hpre hsuf hlid0 hdis
  simp only [pem_checked_pem_validate, pem_checked_pem_validate_into, meta_new_av_eq, aIsU8Vec_u8vec,
    aIsI64Vec_i64vec, hpos, hend, hfl, hmk, hmp, hmd, aGuardTy_true, aGuard, aI64VecLen, show aTruth (aLt (AVal.int
    (List.replicate 10 (-1 : Int)).length) (AVal.int 10)) = false by decide, Bool.false_eq_true, reduceIte]
  rw [hbad, hpost]
  simp only [Bool.false_eq_true, reduceIte, pem_checked_pem_find_begin, aIsU8Vec_u8vec, hpos, hend, hfl, hmp, hmd,
    aGuardTy_true, aGuard, hbad, hpost, hne, hcap_ne', reduceIte]
  generalize hB : (if aTruth (pem_checked_flag_set_p (AVal.int flags) (AVal.int 1)) = true then _ else _) = B at *
  generalize hC : (if aTruth (aGt (aSub (AVal.int end_) (AVal.int pos)) (AVal.int max_pem)) = true then _ else
      _) = C at *
  have hB : aIn61 B = true := by
    cases hb : aIn61 B
    . exfalso; cases fuel <;> (unfold pem_checked_scan_line_end at hble0; simp_all [aLt, aTruth])
    . rfl
  have hC : aIn61 C = true := by
    cases hc : aIn61 C
    . exfalso; cases fuel <;> (unfold pem_checked_scan_line_end at hble0; simp_all [aLt, aTruth])
    . rfl
  have hvbl : pem_checked_validate_begin_line fuel (AVal.u8vec buf) B (AVal.int end_) C (AVal.int flags)
      (AVal.int mask) = AVal.int (-8) := by
    simp only [pem_checked_validate_begin_line, aIsU8Vec_u8vec, hB, hend, hC, hfl, hmk, aGuardTy_true, aGuard, hble0,
      hpre, hsuf, hlid0, hdis, Bool.false_eq_true, reduceIte]; rfl
  have hf := meta_fail_av (List.replicate 10 (-1)) (by simp) (-8) (by decide)
  simp only [aRet61, hB, reduceIte, hbs, Bool.false_eq_true, hvbl]
  simp only [aLt, show ((-8 : Int) < 0) by omega, decide_true, aTruth_aBool_true, reduceIte, hf.1, hf.2, aGuardTy_true,
    show aIn61 (AVal.int (-8)) = true by decide]

/-- Universal 61-bit fixnum range safety (`max-fixnum = 1152921504606846975`) on `add-bounded`,
    `b64-decoded-len`, and `pem-encode-size`:
    - None of the three functions can ever overflow `max-fixnum`.
    - `add-bounded` returns `-1` iff `a < 0 \/ b < 0 \/ a + b > max-fixnum`.
    - `b64-decoded-len` returns `-1` on invalid lengths/pads and at/above the `max-fixnum` boundary.
    - `pem-encode-size` returns `-1` on invalid label/DER lengths and explicitly returns `-1` at
      `der_len = max-fixnum` (`1152921504606846975`), never overflowing. -/
theorem pem_61bit_fixnum_range_safety_universal :
    pem_checked_max_fixnum_typed = 1152921504606846975 /\
    (forall a b : Int,
      pem_checked_add_bounded_typed a b <= pem_checked_max_fixnum_typed /\
      ((a < 0 \/ b < 0 \/ a + b > pem_checked_max_fixnum_typed) ->
        pem_checked_add_bounded_typed a b = -1) /\
      (0 <= a -> 0 <= b -> a + b <= pem_checked_max_fixnum_typed ->
        pem_checked_add_bounded_typed a b = a + b)) /\
    (forall b64_len pad : Int,
      pem_checked_b64_decoded_len_typed b64_len pad <= pem_checked_max_fixnum_typed /\
      ((b64_len < 4 \/ b64_len > pem_checked_max_fixnum_typed \/
        Ne (Int.fmod b64_len 4) 0 \/ pad < 0 \/ pad > 2) ->
        pem_checked_b64_decoded_len_typed b64_len pad = -1)) /\
    (forall pad : Int,
      pem_checked_b64_decoded_len_typed pem_checked_max_fixnum_typed pad = -1 /\
      pem_checked_b64_decoded_len_typed (pem_checked_max_fixnum_typed + 1) pad = -1) /\
    (forall label_len der_len : Int,
      pem_checked_pem_encode_size_typed label_len der_len <= pem_checked_max_fixnum_typed /\
      ((label_len < 1 \/ label_len > 64 \/ der_len < 1 \/ der_len > pem_checked_max_fixnum_typed) ->
        pem_checked_pem_encode_size_typed label_len der_len = -1)) /\
    (forall label_len : Int,
      pem_checked_pem_encode_size_typed label_len pem_checked_max_fixnum_typed = -1) := by
  have hadd : forall a b : Int, pem_checked_add_bounded_typed a b <= pem_checked_max_fixnum_typed /\
      ((a < 0 \/ b < 0 \/ a + b > pem_checked_max_fixnum_typed) -> pem_checked_add_bounded_typed a b = -1) /\
      (0 <= a -> 0 <= b -> a + b <= pem_checked_max_fixnum_typed -> pem_checked_add_bounded_typed a b = a + b) := by
    intro a b
    unfold pem_checked_add_bounded_typed pem_checked_max_fixnum_typed
    by_cases ha : a < 0
    . simp only [ha, dite_true,
        dite_false]; exact And.intro (by omega) (And.intro (fun _ => trivial) (fun h _ _ => by omega))
    . by_cases hb : b < 0
      . simp only [ha, hb, dite_true,
          dite_false]; exact And.intro (by omega) (And.intro (fun _ => trivial) (fun _ h _ => by omega))
      . by_cases hov : a > 1152921504606846975 - b
        . simp only [ha, hb, show decide (a > 1152921504606846975 - b) = true by
                       simp only [decide_eq_true_eq]; omega, dite_true, dite_false]
          exact And.intro (by omega) (And.intro (fun _ => trivial) (fun _ _ h => by omega))
        . simp only [ha, hb, show decide (a > 1152921504606846975 - b) = false by
                       simp only [decide_eq_false_iff_not]; omega, Bool.false_eq_true, dite_true, dite_false]
          exact And.intro (by omega) (And.intro (fun h => by rcases h with h | h | h <;> first | contradiction | omega)
            (fun _ _ _ => trivial))
  have hb64 : forall b64_len pad : Int, pem_checked_b64_decoded_len_typed b64_len pad <= pem_checked_max_fixnum_typed /\
      ((b64_len < 4 \/ b64_len > pem_checked_max_fixnum_typed \/ Ne (Int.fmod b64_len 4) 0 \/ pad < 0 \/ pad > 2) ->
        pem_checked_b64_decoded_len_typed b64_len pad = -1) := by
    intro b64_len pad
    simp only [pem_checked_b64_decoded_len_typed, pem_checked_max_fixnum_typed, dite_eq_ite, ite_true_or,
      decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not]
    split
    . omega
    . rename_i h; simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod] at h |-; omega
  refine And.intro rfl (And.intro hadd (And.intro hb64 (And.intro (fun pad => And.intro ((hb64 _ pad).2 (Or.inr
      (Or.inr (Or.inl (by decide)))))
    ((hb64 _ pad).2 (by unfold pem_checked_max_fixnum_typed; omega))) (And.intro (fun label_len der_len => ?_)
    (fun label_len => ?_)))))
  . unfold pem_checked_pem_encode_size_typed
    by_cases h1 : label_len < 1 <;> by_cases h2 : label_len > 64 <;> by_cases h3 : der_len < 1 <;>
      by_cases h4 : der_len > pem_checked_max_fixnum_typed <;> simp only [h1, h2, h3, h4, decide_true, decide_false,
        Bool.false_eq_true, dite_true, dite_false] <;>
      (try (refine And.intro ?_ (fun _ => trivial); unfold pem_checked_max_fixnum_typed; omega))
    constructor
    case right => intro h; simp only [false_or, or_false] at h
    generalize (if _h : Int.fmod der_len 3 = 0 then Int.fdiv der_len 3 else Int.fdiv der_len 3 + 1) = groups
    by_cases hg : groups > Int.fdiv pem_checked_max_fixnum_typed 4
    . simp only [hg, dite_true]; unfold pem_checked_max_fixnum_typed; omega
    . simp only [hg, dite_false]; exact (hadd _ _).1
  . unfold pem_checked_pem_encode_size_typed pem_checked_max_fixnum_typed
    by_cases h1 : label_len < 1 <;> by_cases h2 : label_len > 64 <;> simp only [h1, h2, dite_true, dite_false,
      show Not ((1152921504606846975 : Int) < 1) by omega, show decide ((1152921504606846975 : Int) >
      1152921504606846975) = false by decide, Bool.false_eq_true, show (if _h : Int.fmod 1152921504606846975 3 = 0 then
      Int.fdiv 1152921504606846975 3 else Int.fdiv 1152921504606846975 3 + 1) > Int.fdiv 1152921504606846975 4 by
      decide]

/-- Universal resource-cap monotonicity (`-13`):
    - Under the six `aIn61` 61-bit fixnum guards, an in-bounds `pos`/`end_` span, valid `flags`,
      and nonnegative `max_pem`/`max_der`: whenever `FLAG-ALLOW-POST-TEXT` (`bit 2`) is clear and
      `end_ - pos > max_pem`, `pem-validate` universally returns `-13`.
    - Under the analogous guards with `max_pem = 0`, whenever `pos < end_`, `pem-validate`
      universally returns `-13`.
    - In `validate-end-line`, tightening `max_der1 <= max_der2` preserves `-13` cap rejection
      monotonically (a `-13` under `max_der2` is also `-13` under `max_der1`).
    - In `scan-body-into` called with fuel `fuel + 2` (fixnum-guarded arguments, `rem > 0`, at least
      10 metadata slots, and `cur < cap < end_`), any `-----` boundary split across `cap`
      (`has-5-hyphens?` false within `cap` and true within `end_`) yields `pem-meta-rc = -13`. -/
theorem pem_cap_monotonicity_universal :
    (forall (fuel : Nat) (buf : List Int) (pos end_ flags mask max_pem max_der : Int),
      aIn61 (AVal.int pos) = true -> aIn61 (AVal.int end_) = true ->
      aIn61 (AVal.int flags) = true -> aIn61 (AVal.int mask) = true ->
      aIn61 (AVal.int max_pem) = true -> aIn61 (AVal.int max_der) = true ->
      aTruth (pem_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos) (AVal.int end_)) = true ->
      aTruth (pem_checked_pem_flags_valid_p (AVal.int flags)) = true ->
      0 <= max_pem -> 0 <= max_der ->
      pem_checked_flag_set_p (AVal.int flags) (AVal.int 2) = AVal.nil ->
      end_ - pos > max_pem ->
      pem_checked_pem_validate fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) = AVal.int (-13)) /\
    (forall (fuel : Nat) (buf : List Int) (pos end_ flags mask max_der : Int),
      aIn61 (AVal.int pos) = true -> aIn61 (AVal.int end_) = true ->
      aIn61 (AVal.int flags) = true -> aIn61 (AVal.int mask) = true ->
      aIn61 (AVal.int max_der) = true ->
      aTruth (pem_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos) (AVal.int end_)) = true ->
      aTruth (pem_checked_pem_flags_valid_p (AVal.int flags)) = true ->
      0 <= max_der -> pos < end_ ->
      pem_checked_pem_validate fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int mask) (AVal.int 0) (AVal.int max_der) = AVal.int (-13)) /\
    (forall (buf : List Int) (cur le end_ ls label_end st b64_cnt flags max_der1 max_der2 : Int),
      max_der1 <= max_der2 ->
      pem_checked_validate_end_line_typed buf cur le end_ ls label_end st b64_cnt flags max_der2 = -13 ->
      pem_checked_validate_end_line_typed buf cur le end_ ls label_end st b64_cnt flags max_der1 = -13) /\
    (forall (fuel : Nat) (buf : List Int) (cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev rem : Int)
      (mt : List Int),
      aIn61 (AVal.int cur) = true -> aIn61 (AVal.int end_) = true -> aIn61 (AVal.int cap) = true ->
      aIn61 (AVal.int flags) = true -> aIn61 (AVal.int max_der) = true -> aIn61 (AVal.int bs) = true ->
      aIn61 (AVal.int lid) = true -> aIn61 (AVal.int ls) = true -> aIn61 (AVal.int le_) = true ->
      aIn61 (AVal.int body_s) = true -> aIn61 (AVal.int st) = true -> aIn61 (AVal.int cnt) = true ->
      aIn61 (AVal.int lines) = true -> aIn61 (AVal.int prev) = true -> aIn61 (AVal.int rem) = true ->
      10 <= mt.length -> cur < cap -> cap < end_ -> rem > 0 ->
      pem_checked_has_5_hyphens_p (AVal.u8vec buf) (AVal.int cur) (AVal.int cap) = AVal.nil ->
      aTruth (pem_checked_has_5_hyphens_p (AVal.u8vec buf) (AVal.int cur) (AVal.int end_)) = true ->
      pem_checked_pem_meta_rc
        (pem_checked_scan_body_into (fuel + 2) (AVal.u8vec buf) (AVal.int cur) (AVal.int end_)
          (AVal.int cap) (AVal.int flags) (AVal.int max_der) (AVal.int bs) (AVal.int lid)
          (AVal.int ls) (AVal.int le_) (AVal.int body_s) (AVal.int st) (AVal.int cnt)
          (AVal.int lines) (AVal.int prev) (AVal.i64vec mt) (AVal.int rem)) = AVal.int (-13)) := by
  have hnn : forall v : AVal, aTruth v = true -> aTruth (aNot v) = false := fun v h => by
    simp only [aNot, h, aBool, Bool.not_true, Bool.false_eq_true, reduceIte]; rfl
  refine And.intro ?_ (And.intro ?_ (And.intro ?_ ?_))
  . intro fuel buf pos end_ flags mask max_pem max_der hpos hend hfl hmk hmp hmd hcb hfv hmp0 hmd0 hnf2 hgt
    simp only [pem_checked_pem_validate, aIsU8Vec_u8vec, hpos, hend, hfl, hmk, hmp, hmd, aGuardTy_true, aGuard,
      reduceIte]
    rw [hnn _ hcb, hnn _ hfv, hnf2]
    simp only [aNot, aSub, aLt, aGt, show Not (max_pem < 0) by omega, show Not (max_der < 0) by omega,
      show end_ - pos > max_pem by omega, decide_true, decide_false, aTruth_aBool_true, aTruth_aBool_false,
      show aTruth (AVal.sym "t") = true from rfl, Bool.false_eq_true, reduceIte, aBool, aTruth]; rfl
  . intro fuel buf pos end_ flags mask max_der hpos hend hfl hmk hmd hcb hfv hmd0 hlt
    have h0 : aIn61 (AVal.int 0) = true := by decide
    simp only [pem_checked_pem_validate, aIsU8Vec_u8vec, hpos, hend, hfl, hmk, h0, hmd, aGuardTy_true, aGuard,
      reduceIte]
    rw [hnn _ hcb, hnn _ hfv]
    simp only [aSub, aLt, aGt, show Not ((0 : Int) < 0) by omega, show Not (max_der < 0) by omega,
      show end_ - pos > 0 by omega, decide_true, decide_false, aTruth_aBool_true, aTruth_aBool_false,
      Bool.false_eq_true, reduceIte]
    by_cases hf2 : aTruth (aNot (pem_checked_flag_set_p (AVal.int flags) (AVal.int 2))) = true
    . simp only [hf2, aTruth_aBool_true, reduceIte]; rfl
    . simp only [hf2, Bool.false_eq_true, show aTruth AVal.nil = false from rfl, reduceIte]
      rw [rc_of_fb fuel buf pos end_ flags mask 0 max_der (-13) hpos hend hfl hmk h0 hmd (by decide) (by decide)]
      . rfl
      . simp only [pem_checked_pem_find_begin, aIsU8Vec_u8vec, hpos, hend, hfl, h0, hmd, aGuardTy_true, aGuard,
          reduceIte]
        rw [hnn _ hcb, hnn _ hfv]
        simp only [hf2, aSub, aAdd, aLt, aGt, aNumEq, Int.add_zero, show Not ((0 : Int) < 0) by omega,
          show Not (max_der < 0) by omega, show Not (pos = end_) by omega, show end_ - pos > 0 by omega,
          decide_true, decide_false, aTruth_aBool_true, aTruth_aBool_false, show aTruth AVal.nil = false from rfl,
          Bool.false_eq_true, reduceIte]; rfl
  . intro buf cur le end_ ls label_end st b64_cnt flags max_der1 max_der2 hle h13
    unfold pem_checked_validate_end_line_typed at h13 |-
    by_cases c1 : (if _h : le - cur < 15 then true else if _h : (!pem_checked_has_end_prefix_p_typed buf cur le) =
        true then true else if _h : (!pem_checked_has_5_hyphens_p_typed buf (le - 5)
            le) = true then true else !pem_checked_pem_label_valid_p_typed buf (cur + 9) (le - 5)) = true
    . simp only [c1, dite_true, dite_false] at h13; omega
    . simp only [c1, Bool.false_eq_true, dite_true, dite_false] at h13 |-
      by_cases c2 : (!pem_checked_pem_bytes_eq_p_typed buf ls label_end (cur + 9) (le - 5)) = true
      . simp only [c2, dite_true, dite_false] at h13; omega
      . simp only [c2, Bool.false_eq_true, dite_true, dite_false] at h13 |-
        by_cases c3 : (decide (b64_cnt <= 0) || !decide (Int.fmod st 4 = 0)) = true
        . simp only [c3, dite_true, dite_false] at h13; omega
        . simp only [c3, Bool.false_eq_true, dite_true, dite_false] at h13 |-
          generalize pem_checked_b64_decoded_len_typed b64_cnt
            (if _h : Int.fmod (Int.fdiv st 4) 4 = 0 then 0
             else if _h : Int.fmod (Int.fdiv st 4) 4 = 3 then 1
             else if _h : Int.fmod (Int.fdiv st 4) 4 = 2 then 2 else -1) = dlen at h13 |-
          by_cases c4 : dlen < 1
          . simp only [c4, dite_true, dite_false] at h13; omega
          . simp only [c4, dite_true, dite_false] at h13 |-
            by_cases c5 : dlen > max_der2
            . simp only [show dlen > max_der1 by omega, dite_true, dite_false]
            . simp only [c5, dite_true, dite_false] at h13
              by_cases c6 : ((!pem_checked_flag_set_p_typed flags 2) && decide (pem_checked_line_next_typed buf le
                  end_ < end_)) = true
              . simp only [c6, dite_true, dite_false] at h13; omega
              . simp only [c6, Bool.false_eq_true, dite_true, dite_false] at h13; omega
  . intro fuel buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev rem mt
      hcur hend hcap hfl hmd hbs hlid hls hle hbod hst hcnt hlin hprv hrem hmt hlt hce hpos h5c h5e
    have hstep : pem_checked_scan_body_step (fuel + 1) (AVal.u8vec buf) (AVal.int cur) (AVal.int end_)
        (AVal.int cap) (AVal.int flags) (AVal.int st) (AVal.int prev) = AVal.int (-13) := by
      simp only [pem_checked_scan_body_step, aIsU8Vec_u8vec, hcur, hend, hcap, hfl, hst, hprv, aGuardTy_true, aGuard,
        aLt, hce, h5e, decide_true, aTruth_aBool_true, aRet61, show aIn61 (AVal.int (-13)) = true by decide,
        reduceIte]
    have hf := meta_fail_av mt hmt (-13) (by decide)
    simp only [pem_checked_scan_body_into, aIsU8Vec_u8vec, aIsI64Vec_i64vec, hcur, hend, hcap, hfl, hmd, hbs, hlid, hls,
      hle, hbod, hst, hcnt, hlin, hprv, hrem, aGuardTy_true, aGuard, aGe, aLe, aLt, show Not (cur >= cap) by omega,
      show Not (rem <= 0) by omega, h5c, hstep, show ((-13 : Int) < 0) by omega, decide_true, decide_false,
      aTruth_aBool_true, aTruth_aBool_false, Bool.false_eq_true, show aTruth AVal.nil = false from rfl, reduceIte,
      hf.1, hf.2]

/-- Universal error-unchanged destination safety on `pem-encode-into`: under the `aIn61` 61-bit
    fixnum guards on `der_pos`, `der_len`, and `dst_off`, whenever `pem-encode-check` returns `< 0`
    (invalid label, bad span, empty DER, overflow, or insufficient `dst` space),
    `pem-encode-into` returns `dst` completely unchanged. -/
theorem pem_encode_into_error_unchanged_universal
    (fuel : Nat) (label der : List Int) (der_pos der_len : Int) (dst : List Int) (dst_off : Int)
    (hdp : aIn61 (AVal.int der_pos) = true) (hdl : aIn61 (AVal.int der_len) = true)
    (hdo : aIn61 (AVal.int dst_off) = true)
    (herr : aTruth (aLt (pem_checked_pem_encode_check fuel (AVal.u8vec label) (AVal.u8vec der)
                          (AVal.int der_pos) (AVal.int der_len) (aU8VecLen (AVal.u8vec dst))
                          (AVal.int dst_off)) (AVal.int 0)) = true) :
    pem_checked_pem_encode_into fuel (AVal.u8vec label) (AVal.u8vec der)
      (AVal.int der_pos) (AVal.int der_len) (AVal.u8vec dst) (AVal.int dst_off) = AVal.u8vec dst := by
  unfold pem_checked_pem_encode_into
  simp only [aIsU8Vec, hdp, hdl, hdo, aGuardTy, aGuard, herr, reduceIte]

private theorem aGuard_eq_i64vec {b : Bool} {v : AVal} {xs : List Int}
    (h : aGuard b v = AVal.i64vec xs) : b = true /\ v = AVal.i64vec xs := by
  cases b
  . simp only [aGuard, Bool.false_eq_true, reduceIte] at h; cases h
  . simp only [aGuard, reduceIte] at h; exact And.intro rfl h

private theorem aGuardTy_i64vec_eq {v : AVal} {xs : List Int}
    (hno_forge : forall w, aIsI64Vec (aUnmodelled "type" w) = false)
    (h : aGuardTy (aIsI64Vec v) v v = AVal.i64vec xs) : v = AVal.i64vec xs := by
  cases hb : aIsI64Vec v
  . simp only [aGuardTy, hb, Bool.false_eq_true, reduceIte] at h
    have hf := hno_forge (AVal.pair v v)
    rw [h] at hf; simp [aIsI64Vec] at hf
  . simp only [aGuardTy, hb, reduceIte] at h; exact h

private theorem line_next_av_nonneg (buf : List Int) (le end_ : Int) (hle : 0 <= le) (hend : 0 <= end_)
    (hle61 : aIn61 (AVal.int le) = true) (hend61 : aIn61 (AVal.int end_) = true) :
    forall n : Int, pem_checked_line_next (AVal.u8vec buf) (AVal.int le) (AVal.int end_) = AVal.int n -> 0 <= n := by
  intro n heq
  unfold pem_checked_line_next at heq
  simp only [aIsU8Vec_u8vec, hle61, hend61, aGuardTy_true, aGuard, reduceIte] at heq
  have hveq : forall x : AVal, aRet61 x = AVal.int n -> x = AVal.int n := by
    intro x hx; unfold aRet61 at hx
    by_cases h : aIn61 x = true
    . simp only [h, reduceIte] at hx; exact hx
    . simp only [h, Bool.false_eq_true, reduceIte] at hx; cases hx
  have hv := hveq _ heq
  by_cases c1 : aTruth (aGe (AVal.int le) (AVal.int end_)) = true
  . simp only [c1, reduceIte] at hv; cases hv; exact hend
  . simp only [c1, Bool.false_eq_true, reduceIte] at hv
    by_cases c2 : aTruth (aNumEq (pem_checked_get_u8 (AVal.u8vec buf) (AVal.int le)) (AVal.int 10)) = true
    . simp only [c2, reduceIte, aAdd] at hv; cases hv; omega
    . simp only [c2, Bool.false_eq_true, reduceIte] at hv
      by_cases c3 : aTruth (aNumEq (pem_checked_get_u8 (AVal.u8vec buf) (AVal.int le)) (AVal.int 13)) = true
      . simp only [c3, reduceIte, aAdd] at hv; cases hv; omega
      . simp only [c3, Bool.false_eq_true, reduceIte] at hv; cases hv; exact hle

private theorem scan_body_decode_err_neg_av (fuel : Nat) :
    forall (buf : List Int) (cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev : AVal)
      (tail_l dst_avail rem : Int) (mt : List Int) (m_out : List Int),
      10 <= mt.length ->
      aIn61 (AVal.int dst_avail) = true ->
      (forall e : Int, end_ = AVal.int e -> 0 <= e) ->
      0 <= tail_l -> (0 <= rem -> tail_l + rem < aFxHalf) -> (rem < 0 -> tail_l < aFxHalf) ->
      (forall w, aIsI64Vec (aUnmodelled "type" w) = false) ->
      pem_checked_scan_body_into fuel (AVal.u8vec
          buf) cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev (AVal.i64vec mt) (AVal.int
              rem) = AVal.i64vec m_out ->
      (aTruth (aLt (pem_checked_pem_meta_rc (AVal.i64vec m_out)) (AVal.int 0)) = true \/
       aTruth (aLt (pem_checked_get_i64 (AVal.i64vec m_out) (AVal.int 6)) (AVal.int 1)) = true \/
       aTruth (aGt (pem_checked_get_i64 (AVal.i64vec m_out) (AVal.int 6)) (AVal.int dst_avail)) = true) ->
      pem_checked_scan_body_decode fuel (AVal.u8vec buf) cur end_ cap flags max_der ls le_ (AVal.int
          tail_l) st cnt prev (AVal.int dst_avail) (AVal.int rem) = AVal.int (-1) := by
  induction fuel with
  | zero =>
    intro _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ heq _
    unfold pem_checked_scan_body_into at heq; cases heq
  | succ f ih =>
    intro buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev tail_l dst_avail rem mt m_out
      hmt hda61 hend_nn htl0 htl_pos htl_neg hno_forge heq herr
    have htl61 : aIn61 (AVal.int tail_l) = true := by
      simp only [aIn61, decide_eq_true_eq]
      by_cases hr : 0 <= rem
      . have := htl_pos hr; simp only [aFxHalf] at this; omega
      . have := htl_neg (by omega); simp only [aFxHalf] at this; omega
    unfold pem_checked_scan_body_into at heq
    simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, aGuardTy_true] at heq
    have hcur61 := (aGuard_eq_i64vec heq).1; replace heq := (aGuard_eq_i64vec heq).2
    have hend61 := (aGuard_eq_i64vec heq).1; replace heq := (aGuard_eq_i64vec heq).2
    have hcap61 := (aGuard_eq_i64vec heq).1; replace heq := (aGuard_eq_i64vec heq).2
    have hfl61 := (aGuard_eq_i64vec heq).1; replace heq := (aGuard_eq_i64vec heq).2
    have hmd61 := (aGuard_eq_i64vec heq).1; replace heq := (aGuard_eq_i64vec heq).2
    have hbs61 := (aGuard_eq_i64vec heq).1; replace heq := (aGuard_eq_i64vec heq).2
    have hlid61 := (aGuard_eq_i64vec heq).1; replace heq := (aGuard_eq_i64vec heq).2
    have hls61 := (aGuard_eq_i64vec heq).1; replace heq := (aGuard_eq_i64vec heq).2
    have hle61 := (aGuard_eq_i64vec heq).1; replace heq := (aGuard_eq_i64vec heq).2
    have hbod61 := (aGuard_eq_i64vec heq).1; replace heq := (aGuard_eq_i64vec heq).2
    have hst61 := (aGuard_eq_i64vec heq).1; replace heq := (aGuard_eq_i64vec heq).2
    have hcnt61 := (aGuard_eq_i64vec heq).1; replace heq := (aGuard_eq_i64vec heq).2
    have hlin61 := (aGuard_eq_i64vec heq).1; replace heq := (aGuard_eq_i64vec heq).2
    have hprv61 := (aGuard_eq_i64vec heq).1; replace heq := (aGuard_eq_i64vec heq).2
    have hrem61 := (aGuard_eq_i64vec heq).1; replace heq := (aGuard_eq_i64vec heq).2
    have heq := aGuardTy_i64vec_eq hno_forge heq
    unfold pem_checked_scan_body_decode
    simp only [aIsU8Vec_u8vec, hcur61, hend61, hcap61, hfl61, hmd61, hls61, hle61,
               htl61, hst61, hcnt61, hprv61, hda61, hrem61, aGuardTy_true, aGuard, reduceIte]
    by_cases c1 : aTruth (aGe cur cap) = true
    . simp only [c1, reduceIte]; rfl
    . simp only [c1, Bool.false_eq_true, reduceIte] at heq |-
      by_cases c2 : aTruth (aLe (AVal.int rem) (AVal.int 0)) = true
      . simp only [c2, reduceIte]; rfl
      . simp only [c2, Bool.false_eq_true, reduceIte] at heq |-
        have hrem_pos : 0 < rem := by
          by_cases hr : rem <= 0
          . simp only [aLe, hr, decide_true, aTruth_aBool_true] at c2; exact absurd trivial c2
          . omega
        by_cases c3 : aTruth (pem_checked_has_5_hyphens_p (AVal.u8vec buf) cur cap) = true
        . simp only [c3, reduceIte] at heq |-
          generalize hle_eq : pem_checked_scan_line_end f (AVal.u8vec buf) cur end_ cap flags = le at heq |-
          by_cases c4 : aTruth (aLt le (AVal.int 0)) = true
          . simp only [c4, reduceIte]; rfl
          . simp only [c4, Bool.false_eq_true, reduceIte] at heq |-
            generalize hd_eq : pem_checked_validate_end_line f (AVal.u8vec
                buf) cur le end_ ls le_ st cnt flags max_der = dlen at heq |-
            by_cases c5 : aTruth (aLt dlen (AVal.int 0)) = true
            . cases dlen with
              | int d =>
                have hdlt0 : d < 0 := by
                  by_cases h : d < 0
                  . exact h
                  . simp only [aLt, h, decide_false, aTruth_aBool_false] at c5; cases c5
                simp only [aLt, show d < 1 by omega, decide_true, aTruth_aBool_true, reduceIte]; rfl
              | _ =>
                simp only [aLt, show aTruth (AVal.err "type") = true by rfl, reduceIte]; rfl
            . simp only [c5, Bool.false_eq_true, reduceIte] at heq
              cases dlen with
              | int d =>
                by_cases hbad : aTruth (let __xal_or := aLt (AVal.int d) (AVal.int 1); if aTruth __xal_or then
                    __xal_or else aGt (AVal.int d) (AVal.int dst_avail)) = true
                . simp only [hbad, reduceIte]; rfl
                . exfalso
                  have hd1 : 1 <= d /\ d <= dst_avail := by
                    by_cases hlt1 : d < 1
                    . simp only [aLt, hlt1, decide_true, aTruth_aBool_true,
                        reduceIte] at hbad; exact absurd trivial hbad
                    . simp only [aLt, hlt1, decide_false, aTruth_aBool_false, Bool.false_eq_true, reduceIte] at hbad
                      by_cases hgt : d > dst_avail
                      . simp only [aGt, hgt, decide_true, aTruth_aBool_true,
                          reduceIte] at hbad; exact absurd trivial hbad
                      . omega
                  have hle_nn : exists le_n : Int, le = AVal.int le_n /\ 0 <= le_n := by
                    cases le with
                    | int le_n =>
                      have : Not (le_n < 0) := by
                        intro hlt; simp only [aLt, hlt, decide_true, aTruth_aBool_true] at c4; exact c4 trivial
                      exact Exists.intro le_n (And.intro rfl (by omega))
                    | _ => simp only [aLt, show aTruth (AVal.err "type") = true by rfl] at c4; exact absurd trivial c4
                  match hle_nn with
                  | .intro le_n hle_n =>
                  have hle_n0 := hle_n.2; have hle_e := hle_n.1; subst hle_e
                  cases end_ with
                  | int end_n =>
                    have hend_n0 : 0 <= end_n := hend_nn end_n rfl
                    have heq_orig := heq
                    unfold pem_checked_meta_write at heq
                    simp only [aIsI64Vec_i64vec, aGuardTy_true] at heq
                    have hele61 := (aGuard_eq_i64vec heq).1; replace heq := (aGuard_eq_i64vec heq).2
                    replace heq := (aGuard_eq_i64vec heq).2; replace heq := (aGuard_eq_i64vec heq).2
                    replace heq := (aGuard_eq_i64vec heq).2; replace heq := (aGuard_eq_i64vec heq).2
                    replace heq := (aGuard_eq_i64vec heq).2
                    have hd61 := (aGuard_eq_i64vec heq).1; replace heq := (aGuard_eq_i64vec heq).2
                    replace heq := (aGuard_eq_i64vec heq).2; replace heq := (aGuard_eq_i64vec heq).2
                    cases hele_v : pem_checked_line_next (AVal.u8vec buf) (AVal.int le_n) (AVal.int end_n) with
                    | int ele_n =>
                      rw [hele_v] at hele61
                      have hle_n61 : aIn61 (AVal.int le_n) = true := by
                        unfold pem_checked_line_next at hele_v
                        simp only [aIsU8Vec_u8vec, aGuardTy_true] at hele_v
                        cases hb : aIn61 (AVal.int le_n)
                        . simp only [hb, aGuard, Bool.false_eq_true, reduceIte] at hele_v; cases hele_v
                        . rfl
                      have hele_n0 : 0 <= ele_n :=
                        line_next_av_nonneg buf le_n end_n hle_n0 hend_n0 hle_n61 hend61 ele_n hele_v
                      cases lid with | int lid_n => ?_ | _ => simp [aIn61] at hlid61
                      cases ls with | int ls_n => ?_ | _ => simp [aIn61] at hls61
                      cases le_ with | int le__n => ?_ | _ => simp [aIn61] at hle61
                      cases body_s with | int bod_n => ?_ | _ => simp [aIn61] at hbod61
                      cases cur with | int cur_n => ?_ | _ => simp [aIn61] at hcur61
                      cases lines with | int lin_n => ?_ | _ => simp [aIn61] at hlin61
                      cases bs with | int bs_n => ?_ | _ => simp [aIn61] at hbs61
                      match meta_write_av_eq mt hmt ele_n lid_n ls_n le__n bod_n cur_n d lin_n bs_n ele_n hele61
                        hlid61 hls61 hle61 hbod61 hcur61 hd61 hlin61 hbs61 hele61 with
                      | .intro mw hmw =>
                      have hmw_eq := hmw.1; have hmw_ref := hmw.2.2
                      rw [hele_v] at heq_orig
                      rw [hmw_eq] at heq_orig; cases heq_orig
                      have hrc_eq : pem_checked_pem_meta_rc (AVal.i64vec m_out) = AVal.int ele_n := by
                        unfold pem_checked_pem_meta_rc pem_checked_get_i64
                        have href0 : aI64VecRef (AVal.i64vec m_out) (AVal.int 0) = AVal.int ele_n := by
                          simpa using hmw_ref 0 (by omega) (by omega)
                        simp only [aIsI64Vec_i64vec, aGuardTy_true, aGuard, aI64VecLen, aLt, aGe,
                                   show Not ((m_out.length : Int) < 10) by omega,
                                   show ((0 : Int) < (m_out.length : Int)) by omega,
                                   show ((0 : Int) >= 0) by omega,
                                   show aIn61 (AVal.int 0) = true by decide,
                                   decide_true, decide_false, aTruth_aBool_true, aTruth_aBool_false,
                                   href0, aRet61, hele61, Bool.false_eq_true, reduceIte]
                      have hs6_eq : pem_checked_get_i64 (AVal.i64vec m_out) (AVal.int 6) = AVal.int d := by
                        unfold pem_checked_get_i64
                        have href6 : aI64VecRef (AVal.i64vec m_out) (AVal.int 6) = AVal.int d := by
                          simpa using hmw_ref 6 (by omega) (by omega)
                        simp only [aIsI64Vec_i64vec, aGuardTy_true, aGuard, aI64VecLen, aLt, aGe,
                                   show ((6 : Int) < (m_out.length : Int)) by omega,
                                   show ((6 : Int) >= 0) by omega,
                                   show aIn61 (AVal.int 6) = true by decide,
                                   decide_true, aTruth_aBool_true, href6, aRet61, hd61, reduceIte]
                      rw [hrc_eq, hs6_eq] at herr
                      rcases herr with hneg | hlt1 | hbig
                      . simp only [aLt, show Not (ele_n < 0) by omega, decide_false,
                          aTruth_aBool_false] at hneg; cases hneg
                      . simp only [aLt, show Not (d < 1) by omega, decide_false, aTruth_aBool_false] at hlt1; cases hlt1
                      . simp only [aGt, show Not (d > dst_avail) by omega, decide_false,
                          aTruth_aBool_false] at hbig; cases hbig
                    | _ => rw [hele_v] at hele61; simp [aIn61] at hele61
                  | _ => simp [aIn61] at hend61
              | _ =>
                simp only [aLt, show aTruth (AVal.err "type") = true by rfl, reduceIte]; rfl
        . simp only [c3, Bool.false_eq_true, reduceIte] at heq |-
          generalize hpk_eq : pem_checked_scan_body_step f (AVal.u8vec buf) cur end_ cap flags st prev = pk at heq |-
          by_cases c4 : aTruth (aLt pk (AVal.int 0)) = true
          . simp only [c4, reduceIte]; rfl
          . simp only [c4, Bool.false_eq_true, reduceIte] at heq |-
            by_cases c5 : aTruth (aGt (aSub (aMul (AVal.int 3) (aDiv (aAdd cnt (aSub (aDiv pk (AVal.int 1024)) cur))
                (AVal.int 4))) (AVal.int 2)) max_der) = true
            . simp only [c5, reduceIte]; rfl
            . simp only [c5, Bool.false_eq_true, reduceIte] at heq |-
              have hih := ih buf (pem_checked_line_next (AVal.u8vec buf) (aDiv pk (AVal.int 1024)) end_)
                end_ cap flags max_der bs lid ls le_ body_s
                (aMod pk (AVal.int 1024)) (aAdd cnt (aSub (aDiv pk (AVal.int 1024)) cur))
                (aAdd lines (AVal.int 1)) (aSub (aDiv pk (AVal.int 1024)) cur)
                (tail_l + 1) dst_avail (rem - 1) mt m_out
                hmt hda61 hend_nn (by omega)
                (fun _ => by have := htl_pos (by omega); omega)
                (fun _ => by omega) hno_forge heq herr
              have hadd_tl : aAdd (AVal.int tail_l) (AVal.int 1) = AVal.int (tail_l + 1) := rfl
              have hsub_rm : aSub (AVal.int rem) (AVal.int 1) = AVal.int (rem - 1) := rfl
              rw [hadd_tl, hsub_rm, hih]; rfl

/-- Universal error-unchanged destination safety on `pem-decode-into` and exact capacity guard
    on `pem-decode-check`:
    - Under the `aIn61` 61-bit fixnum guards (on `pos`, `end_`, `flags`, `mask`, `max_pem`,
      `max_der`, `dst_off`, and both buffer lengths), the model non-forging assumption
      (`aIsI64Vec (aUnmodelled "type" w) = false` for every `w`), and a `pem-validate-into` run on
      fresh metadata whose result is an `i64vec` (`AVal.i64vec m_out`): whenever `pem-decode-check`
      returns `< 0` (covering ALL 13 error codes `-1..-13`, bad bounds/flags/caps, non-zero
      trailing pad bits `-10` including after 64-col lines, and insufficient `dst` capacity `-1`),
      `pem-decode-into` returns `dst` completely unchanged.
    - Under the `aIn61` guards on its integer arguments and an in-bounds destination offset
      (`0 <= dst_off <= dst_len`): whenever validation succeeds (`pem-meta-rc` is not `< 0`) and
      the decoded length in metadata slot `6` exceeds `dst_len - dst_off`, `pem-decode-check`
      universally returns `-1`. -/
theorem pem_decode_into_error_unchanged_universal :
    (forall (fuel : Nat) (buf : List Int) (pos end_ flags mask max_pem max_der : Int)
       (dst : List Int) (dst_off : Int) (m_out : List Int),
      aIn61 (AVal.int pos) = true -> aIn61 (AVal.int end_) = true ->
      aIn61 (AVal.int flags) = true -> aIn61 (AVal.int mask) = true ->
      aIn61 (AVal.int max_pem) = true -> aIn61 (AVal.int max_der) = true ->
      aIn61 (AVal.int dst_off) = true ->
      aIn61 (aU8VecLen (AVal.u8vec buf)) = true ->
      aIn61 (aU8VecLen (AVal.u8vec dst)) = true ->
      (forall w, aIsI64Vec (aUnmodelled "type" w) = false) ->
      pem_checked_pem_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der)
        pem_checked_pem_meta_new = AVal.i64vec m_out ->
      aTruth (aLt (pem_checked_pem_decode_check fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
                    (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der)
                    (aU8VecLen (AVal.u8vec dst)) (AVal.int dst_off)) (AVal.int 0)) = true ->
      pem_checked_pem_decode_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der)
        (AVal.u8vec dst) (AVal.int dst_off) = AVal.u8vec dst) /\
    (forall (fuel : Nat) (buf : List Int) (pos end_ flags mask max_pem max_der dst_len dst_off : Int),
      aIn61 (AVal.int pos) = true -> aIn61 (AVal.int end_) = true ->
      aIn61 (AVal.int flags) = true -> aIn61 (AVal.int mask) = true ->
      aIn61 (AVal.int max_pem) = true -> aIn61 (AVal.int max_der) = true ->
      aIn61 (AVal.int dst_len) = true -> aIn61 (AVal.int dst_off) = true ->
      0 <= dst_off -> dst_off <= dst_len ->
      let m := pem_checked_pem_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
                 (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) pem_checked_pem_meta_new
      aTruth (aLt (pem_checked_pem_meta_rc m) (AVal.int 0)) = false ->
      aTruth (aGt (pem_checked_get_i64 m (AVal.int 6)) (AVal.int (dst_len - dst_off))) = true ->
      pem_checked_pem_decode_check fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der)
        (AVal.int dst_len) (AVal.int dst_off) = AVal.int (-1)) := by
  refine And.intro ?_ ?_
  . intro fuel buf pos end_ flags mask max_pem max_der dst dst_off m_out
      hpos hend hfl hmk hmp hmd hdo hbl hdl hno_forge hm_eq herr
    unfold pem_checked_pem_decode_into
    simp only [aIsU8Vec_u8vec, hpos, hend, hfl, hmk, hmp, hmd, hdo, aGuardTy_true, aGuard, reduceIte]
    by_cases hd_bad : dst_off < 0 \/ dst_off > (dst.length : Int)
    . rcases hd_bad with hlt | hgt
      . have hdo_lt : aTruth (aLt (AVal.int dst_off) (AVal.int 0)) = true := by
          simp only [aLt, hlt, decide_true, aTruth_aBool_true]
        simp only [hdo_lt, reduceIte, aIsU8Vec_u8vec, aGuardTy_true]
      . have hdo_gt : aTruth (aGt (AVal.int dst_off) (aU8VecLen (AVal.u8vec dst))) = true := by
          simp only [aGt, aU8VecLen, hgt, decide_true, aTruth_aBool_true]
        by_cases c1 : aTruth (aLt (AVal.int dst_off) (AVal.int 0)) = true
        . simp only [c1, reduceIte, aIsU8Vec_u8vec, aGuardTy_true]
        . simp only [c1, hdo_gt, Bool.false_eq_true, reduceIte, aIsU8Vec_u8vec, aGuardTy_true]
    . have hdo_ok : 0 <= dst_off /\ dst_off <= (dst.length : Int) := by omega
      have hfail_or_big :
          aTruth (aLt (pem_checked_pem_meta_rc (AVal.i64vec m_out)) (AVal.int 0)) = true \/
          aTruth (aLt (pem_checked_get_i64 (AVal.i64vec m_out) (AVal.int 6)) (AVal.int 1)) = true \/
          aTruth (aGt (pem_checked_get_i64 (AVal.i64vec m_out) (AVal.int 6)) (AVal.int ((dst.length : Int) -
              dst_off))) = true := by
        unfold pem_checked_pem_decode_check at herr
        have h1 : aTruth (aLt (aU8VecLen (AVal.u8vec dst)) (AVal.int 0)) = false := by
          simp only [aU8VecLen, aLt, show Not ((dst.length : Int) < 0) by omega, decide_false, aTruth_aBool_false]
        have h2 : aTruth (aLt (AVal.int dst_off) (AVal.int 0)) = false := by
          simp only [aLt, show Not (dst_off < 0) by omega, decide_false, aTruth_aBool_false]
        have h3 : aTruth (aGt (AVal.int dst_off) (aU8VecLen (AVal.u8vec dst))) = false := by
          simp only [aU8VecLen, aGt, show Not (dst_off > (dst.length : Int)) by omega, decide_false, aTruth_aBool_false]
        simp only [aIsU8Vec_u8vec, hpos, hend, hfl, hmk, hmp, hmd, hdl, hdo, aGuardTy_true, aGuard,
                   h1, h2, h3, Bool.false_eq_true, reduceIte, hm_eq] at herr
        by_cases hrc : aTruth (aLt (pem_checked_pem_meta_rc (AVal.i64vec m_out)) (AVal.int 0)) = true
        . exact Or.inl hrc
        . simp only [hrc, Bool.false_eq_true, reduceIte] at herr
          have hsub_dst : aSub (aU8VecLen (AVal.u8vec dst)) (AVal.int dst_off) = AVal.int ((dst.length : Int) -
              dst_off) := rfl
          rw [hsub_dst] at herr
          by_cases hbig : aTruth (aGt (pem_checked_get_i64 (AVal.i64vec m_out) (AVal.int 6)) (AVal.int ((dst.length :
              Int) - dst_off))) = true
          . exact Or.inr (Or.inr hbig)
          . simp only [hbig, Bool.false_eq_true, reduceIte] at herr
            refine Or.inr (Or.inl ?_)
            cases hd6 : pem_checked_get_i64 (AVal.i64vec m_out) (AVal.int 6)
            all_goals (rw [hd6] at herr)
            . simp only [aLt, show aTruth (AVal.err "type") = true by rfl]
            . rename_i d6
              have hret_d6 : aIn61 (AVal.int d6) = true := by
                have hd6_in : aIn61 (pem_checked_get_i64 (AVal.i64vec m_out) (AVal.int 6)) = true \/
                    pem_checked_get_i64 (AVal.i64vec m_out) (AVal.int 6) = AVal.err "i64-range" := by
                  unfold pem_checked_get_i64
                  simp only [aIsI64Vec_i64vec, show aIn61 (AVal.int 6) = true by decide, aGuardTy_true, aGuard,
                      reduceIte]
                  unfold aRet61
                  by_cases hi : aIn61 (if aTruth (if aTruth (aGe (AVal.int 6) (AVal.int 0)) then aLt (AVal.int 6)
                      (aI64VecLen (AVal.i64vec m_out)) else AVal.nil) = true then aI64VecRef (AVal.i64vec
                          m_out) (AVal.int 6) else AVal.int (-1)) = true
                  . simp only [hi, reduceIte]; exact Or.inl trivial
                  . simp only [hi, Bool.false_eq_true, reduceIte]; exact Or.inr trivial
                rw [hd6] at hd6_in
                rcases hd6_in with h1 | h2
                . exact h1
                . cases h2
              simp only [aRet61, hret_d6, reduceIte] at herr
              by_cases hneg6 : d6 < 0
              . simp only [aLt, show d6 < 1 by omega, decide_true, aTruth_aBool_true]
              . simp only [aLt, hneg6, decide_false, aTruth_aBool_false] at herr; cases herr
            all_goals simp only [aLt, show aTruth (AVal.err "type") = true by rfl]
      have hd_lt : aTruth (aLt (AVal.int dst_off) (AVal.int 0)) = false := by
        simp only [aLt, show Not (dst_off < 0) by omega, decide_false, aTruth_aBool_false]
      have hd_gt : aTruth (aGt (AVal.int dst_off) (aU8VecLen (AVal.u8vec dst))) = false := by
        simp only [aGt, aU8VecLen, show Not (dst_off > (dst.length : Int)) by omega, decide_false, aTruth_aBool_false]
      simp only [hd_lt, hd_gt, Bool.false_eq_true, reduceIte]
      unfold pem_checked_pem_validate_into at hm_eq
      rw [meta_new_av_eq] at hm_eq
      simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, hpos, hend, hfl, hmk, hmp, hmd, aGuardTy_true, aGuard,
                 aI64VecLen, show aTruth (aLt (AVal.int (List.replicate 10 (-1 : Int)).length) (AVal.int
                     10)) = false by decide,
                 Bool.false_eq_true, reduceIte] at hm_eq
      have hm_eq := aGuardTy_i64vec_eq hno_forge hm_eq
      generalize hbs_eq : pem_checked_pem_find_begin fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_) (AVal.int
          flags) (AVal.int max_pem) (AVal.int max_der) = bs at hm_eq |-
      by_cases c1 : aTruth (aLt bs (AVal.int 0)) = true
      . simp only [c1, reduceIte, aIsU8Vec_u8vec, aGuardTy_true]
      . simp only [c1, Bool.false_eq_true, reduceIte] at hm_eq |-
        have hend0 : 0 <= end_ := by
          unfold pem_checked_pem_find_begin at hbs_eq
          simp only [aIsU8Vec_u8vec, hpos, hend, hfl, hmp, hmd, aGuardTy_true, aGuard, reduceIte] at hbs_eq
          by_cases hcb : aTruth (aNot (pem_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos) (AVal.int
              end_))) = true
          . simp only [hcb, reduceIte] at hbs_eq
            rw [<- hbs_eq] at c1; simp [aRet61, aIn61, aLt, aTruth_aBool_true] at c1
          . unfold pem_checked_check_bounds at hcb
            simp only [hbl, hpos, hend, aGuard, aGe, aLe, reduceIte] at hcb
            by_cases h1 : (buf.length : Int) >= 0
            . by_cases h2 : pos >= 0
              . by_cases h3 : pos <= end_
                . omega
                . simp only [h1, h2, h3, decide_true, decide_false, aTruth_aBool_true, aTruth_aBool_false,
                    Bool.false_eq_true, reduceIte, aNot, aTruth] at hcb; exact absurd rfl hcb
              . simp only [h1, h2, decide_true, decide_false, aTruth_aBool_true, aTruth_aBool_false,
                  Bool.false_eq_true, reduceIte, aNot, aTruth] at hcb; exact absurd rfl hcb
            . omega
        generalize hcap_eq : (if aTruth (aGt (aSub (AVal.int end_) (AVal.int pos)) (AVal.int max_pem)) then aAdd
            (AVal.int pos) (AVal.int max_pem) else AVal.int end_) = cap at hm_eq |-
        generalize hble_eq : pem_checked_validate_begin_line fuel (AVal.u8vec buf) bs (AVal.int end_) cap (AVal.int
            flags) (AVal.int mask) = ble at hm_eq |-
        by_cases c2 : aTruth (aLt ble (AVal.int 0)) = true
        . simp only [c2, reduceIte, aIsU8Vec_u8vec, aGuardTy_true]
        . simp only [c2, Bool.false_eq_true, reduceIte] at hm_eq |-
          unfold pem_checked_scan_body_meta at hm_eq
          simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, aGuardTy_true] at hm_eq
          have hbod61 := (aGuard_eq_i64vec hm_eq).1; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
          have hend61' := (aGuard_eq_i64vec hm_eq).1; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
          have hcap61 := (aGuard_eq_i64vec hm_eq).1; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
          have hfl61' := (aGuard_eq_i64vec hm_eq).1; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
          have hmd61' := (aGuard_eq_i64vec hm_eq).1; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
          have hbs61 := (aGuard_eq_i64vec hm_eq).1; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
          have hlid61 := (aGuard_eq_i64vec hm_eq).1; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
          have hls61 := (aGuard_eq_i64vec hm_eq).1; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
          have hle61 := (aGuard_eq_i64vec hm_eq).1; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
          have hm_eq := aGuardTy_i64vec_eq hno_forge hm_eq
          unfold pem_checked_scan_body_decode_start
          simp only [aIsU8Vec_u8vec, hbod61, hend61', hcap61, hfl61', hmd61', hls61, hle61, hdo, aGuardTy_true,
              aGuard, reduceIte]
          by_cases c3 : aTruth (aGt (pem_checked_line_next (AVal.u8vec buf) ble (AVal.int end_)) cap) = true
          . simp only [c3, reduceIte, aIsU8Vec_u8vec, aGuardTy_true]
          . simp only [c3, hd_lt, hd_gt, Bool.false_eq_true, reduceIte] at hm_eq |-
            generalize hfend_eq : pem_checked_skip_full64 fuel (AVal.u8vec
                buf) pem_checked_b64_lut_str (pem_checked_line_next (AVal.u8vec buf) ble (AVal.int
                    end_)) cap (AVal.int max_der) = fend at hm_eq |-
            unfold pem_checked_scan_body_into_run at hm_eq
            simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, aGuardTy_true] at hm_eq
            have hfend61 := (aGuard_eq_i64vec hm_eq).1; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
            replace hm_eq := (aGuard_eq_i64vec hm_eq).2; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
            replace hm_eq := (aGuard_eq_i64vec hm_eq).2; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
            replace hm_eq := (aGuard_eq_i64vec hm_eq).2; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
            replace hm_eq := (aGuard_eq_i64vec hm_eq).2; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
            replace hm_eq := (aGuard_eq_i64vec hm_eq).2
            have hst61 := (aGuard_eq_i64vec hm_eq).1; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
            have hcnt61 := (aGuard_eq_i64vec hm_eq).1; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
            replace hm_eq := (aGuard_eq_i64vec hm_eq).2
            have hprv61 := (aGuard_eq_i64vec hm_eq).1; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
            have hm_eq := aGuardTy_i64vec_eq hno_forge hm_eq
            have hda61 : aIn61 (AVal.int ((dst.length : Int) - dst_off)) = true := by
              simp only [aU8VecLen, aIn61, decide_eq_true_eq] at hdl hdo |-; omega
            have hsub_da : aSub (aU8VecLen (AVal.u8vec dst)) (AVal.int dst_off) = AVal.int ((dst.length : Int) -
                dst_off) := rfl
            unfold pem_checked_scan_body_decode_run
            rw [hsub_da]
            simp only [aIsU8Vec_u8vec, hfend61, hend61', hcap61, hfl61', hmd61', hls61, hle61, hst61, hcnt61, hprv61,
                hda61, aGuardTy_true, aGuard, reduceIte]
            by_cases c4 : aTruth (aGt fend cap) = true
            . simp only [c4, aRet61, show aIn61 (AVal.int (-1)) = true by decide, aLt, show ((-1 : Int) < 0) by omega,
                decide_true, aTruth_aBool_true, reduceIte, aIsU8Vec_u8vec, aGuardTy_true]
            . simp only [c4, Bool.false_eq_true, reduceIte] at hm_eq |-
              have hrem_int : exists r0 : Int, aAdd (aSub cap fend) (AVal.int 1) = AVal.int r0 /\ aIn61 (AVal.int
                  r0) = true := by
                cases fuel with
                | zero => unfold pem_checked_scan_body_into at hm_eq; cases hm_eq
                | succ f' =>
                  unfold pem_checked_scan_body_into at hm_eq
                  simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, aGuardTy_true] at hm_eq
                  replace hm_eq := (aGuard_eq_i64vec hm_eq).2; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
                  replace hm_eq := (aGuard_eq_i64vec hm_eq).2; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
                  replace hm_eq := (aGuard_eq_i64vec hm_eq).2; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
                  replace hm_eq := (aGuard_eq_i64vec hm_eq).2; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
                  replace hm_eq := (aGuard_eq_i64vec hm_eq).2; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
                  replace hm_eq := (aGuard_eq_i64vec hm_eq).2; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
                  replace hm_eq := (aGuard_eq_i64vec hm_eq).2; replace hm_eq := (aGuard_eq_i64vec hm_eq).2
                  have hr61 := (aGuard_eq_i64vec hm_eq).1
                  cases hr : aAdd (aSub cap fend) (AVal.int 1) with
                  | int r0 => rw [hr] at hr61; exact Exists.intro r0 (And.intro rfl hr61)
                  | _ => rw [hr] at hr61; simp [aIn61] at hr61
              match hrem_int with
              | .intro r0 hr0 =>
              have hr0_eq := hr0.1; have hr0_61 := hr0.2
              have hr0_lt : r0 < aFxHalf := by simp only [aIn61,
                  decide_eq_true_eq] at hr0_61; simp only [aFxHalf]; omega
              rw [hr0_eq] at hm_eq |-
              have hdec := scan_body_decode_err_neg_av fuel buf fend (AVal.int end_) cap
                (AVal.int flags) (AVal.int max_der) bs (pem_checked_pem_classify_label fuel (AVal.u8vec buf) (aAdd bs
                    (AVal.int 11)) (aSub ble (AVal.int 5)))
                (aAdd bs (AVal.int 11)) (aSub ble (AVal.int 5))
                (pem_checked_line_next (AVal.u8vec buf) ble (AVal.int end_))
                (if aTruth (aFxGt (aFxDiv (aFxSub fend (pem_checked_line_next (AVal.u8vec buf) ble (AVal.int end_)))
                    (AVal.int 65)) (AVal.int 0)) then aFxShl (aCharCodeAt pem_checked_b64_lut_str (pem_checked_get_u8
                        (AVal.u8vec buf) (aFxSub fend (AVal.int 2)))) (AVal.int 4) else AVal.int 0)
                (aFxShl (aFxDiv (aFxSub fend (pem_checked_line_next (AVal.u8vec buf) ble (AVal.int end_))) (AVal.int
                    65)) (AVal.int 6))
                (aFxDiv (aFxSub fend (pem_checked_line_next (AVal.u8vec buf) ble (AVal.int end_))) (AVal.int 65))
                (if aTruth (aFxGt (aFxDiv (aFxSub fend (pem_checked_line_next (AVal.u8vec buf) ble (AVal.int end_)))
                    (AVal.int 65)) (AVal.int 0)) then AVal.int 64 else AVal.int (-1))
                0 ((dst.length : Int) - dst_off) r0 (List.replicate 10 (-1)) m_out
                (by simp) hda61
                (fun e he => by cases he; exact hend0) (by omega)
                (fun _ => by omega) (fun _ => by simp [aFxHalf]) hno_forge hm_eq hfail_or_big
              rw [hdec]
              simp only [aRet61, show aIn61 (AVal.int (-1)) = true by decide, aLt, show ((-1 : Int) < 0) by omega,
                  decide_true, aTruth_aBool_true, reduceIte, aIsU8Vec_u8vec, aGuardTy_true]
  . intro fuel buf pos end_ flags mask max_pem max_der dst_len dst_off
      hpos hend hfl hmk hmp hmd hdl hdo hdo0 hdle
    dsimp only
    intro hrc hbig
    unfold pem_checked_pem_decode_check
    have h1 : aTruth (aLt (AVal.int dst_len) (AVal.int 0)) = false := by
      simp only [aLt, show Not (dst_len < 0) by omega, decide_false, aTruth_aBool_false]
    have h2 : aTruth (aLt (AVal.int dst_off) (AVal.int 0)) = false := by
      simp only [aLt, show Not (dst_off < 0) by omega, decide_false, aTruth_aBool_false]
    have h3 : aTruth (aGt (AVal.int dst_off) (AVal.int dst_len)) = false := by
      simp only [aGt, show Not (dst_off > dst_len) by omega, decide_false, aTruth_aBool_false]
    simp only [aIsU8Vec_u8vec, hpos, hend, hfl, hmk, hmp, hmd, hdl, hdo, aGuardTy_true, aGuard,
               aSub, h1, h2, h3, hrc, hbig, Bool.false_eq_true, reduceIte]
    rfl


/-! ## Section 2B: Universal Termination & Fuel-Independence Proofs for All 6 Fast-Path Loops -/

private theorem isFix_of_bounds (x : Int) (hlo : -1152921504606846976 <= x) (hhi : x <= 1152921504606846975) :
    aIsFix x = true := by
  simp only [aIsFix, aFxHalf, Bool.and_eq_true, decide_eq_true_eq]; omega

private theorem in61_of_isFix (x : Int) (hx : aIsFix x = true) : aIn61 (AVal.int x) = true := by
  simp only [aIsFix, aFxHalf, Bool.and_eq_true, decide_eq_true_eq] at hx
  simp only [aIn61, decide_eq_true_eq]; omega

private theorem fxAdd_in61 (a b : Int) (ha : aIsFix a = true) (hb : aIsFix b = true)
    (hlo : -1152921504606846976 <= a + b) (hhi : a + b <= 1152921504606846975) :
    aFxAdd (AVal.int a) (AVal.int b) = AVal.int (a + b) := by
  have ha' : -aFxHalf <= a /\ a < aFxHalf := by
    simp only [aIsFix, aFxHalf, Bool.and_eq_true, decide_eq_true_eq] at ha; omega
  have hb' : -aFxHalf <= b /\ b < aFxHalf := by
    simp only [aIsFix, aFxHalf, Bool.and_eq_true, decide_eq_true_eq] at hb; omega
  simp only [aFxAdd, ha, hb, Bool.and_self, reduceIte, aFxAddInt]
  rw [aFxWrap_of_bounds ha'.1 ha'.2, aFxWrap_of_bounds hb'.1 hb'.2,
      aFxWrap_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega)]

private theorem isFix_fxWrap (n : Int) : aIsFix (aFxWrap n) = true := by
  have h1 : 0 <= Int.emod n 2305843009213693952 :=
    Int.emod_nonneg n (show Not ((2305843009213693952 : Int) = 0) by omega)
  have h2 : Int.emod n 2305843009213693952 < 2305843009213693952 :=
    Int.emod_lt_of_pos n (show (0 : Int) < 2305843009213693952 by omega)
  simp only [aFxWrap, aIsFix, aFxHalf, aFxModVal, Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

private theorem fxAdd_isFix (a b : Int) (ha : aIsFix a = true) (hb : aIsFix b = true) :
    exists c : Int, aFxAdd (AVal.int a) (AVal.int b) = AVal.int c /\ aIsFix c = true := by
  refine Exists.intro (aFxAddInt a b) (And.intro ?_ (isFix_fxWrap (aFxWrap a + aFxWrap b)))
  simp only [aFxAdd, ha, hb, Bool.and_self, reduceIte]


/-- Universal termination & fuel-independence for `match-str-loop`: for a fixnum pattern offset
    `p` (`aIsFix p`) and every `0 <= i`, `0 <= rem` with `i + rem <= max_fixnum`, the results at
    any two sufficiently large fuel budgets `f1, f2 >= rem + 1` are equal. -/
theorem pem_match_str_loop_terminates_universal (buf : List Int) (p : Int) (s : List UInt8)
    (hp : aIsFix p = true) :
    forall (k : Nat) (i rem : Int),
      0 <= i -> 0 <= rem -> i + rem <= 1152921504606846975 -> rem.toNat <= k ->
      forall (f1 f2 : Nat), rem.toNat + 1 <= f1 -> rem.toNat + 1 <= f2 ->
      pem_checked_match_str_loop f1 (AVal.u8vec buf) (AVal.int p) (AVal.str s) (AVal.int i) (AVal.int rem) =
      pem_checked_match_str_loop f2 (AVal.u8vec buf) (AVal.int p) (AVal.str s) (AVal.int i) (AVal.int rem) := by
  intro k
  induction k with
  | zero =>
    intro i rem hi hrem hsum hle f1 f2 hf1 hf2
    rcases f1 with _ | f1 <;> rcases f2 with _ | f2 <;> (try omega)
    simp only [pem_checked_match_str_loop, aIsU8Vec, aIsStr, in61_of_isFix p hp, in61_of_isFix i (isFix_of_bounds i
      (by omega) (by omega)), in61_of_isFix rem (isFix_of_bounds rem (by omega) (by omega)), aGuardTy, aGuard, aLe,
      show rem <= 0 by omega, decide_true, aTruth_aBool_true, reduceIte]
  | succ k ih =>
    intro i rem hi hrem hsum hle f1 f2 hf1 hf2
    rcases f1 with _ | f1 <;> rcases f2 with _ | f2 <;> (try omega)
    simp only [pem_checked_match_str_loop, aIsU8Vec, aIsStr, in61_of_isFix p hp, in61_of_isFix i (isFix_of_bounds i
      (by omega) (by omega)), in61_of_isFix rem (isFix_of_bounds rem (by omega) (by omega)), aGuardTy, aGuard, aLe]
    by_cases h0 : rem <= 0
    . simp only [h0, decide_true, aTruth_aBool_true, reduceIte]
    . simp only [h0, decide_false, aTruth_aBool_false, Bool.false_eq_true, reduceIte]
      split
      . rfl
      . exact ih (i + 1) (rem - 1) (by omega) (by omega) (by omega) (by omega) f1 f2 (by omega) (by omega)

/-- Universal termination & fuel-independence for `val-line64-ok?`: for every
    `0 <= end64 <= max_fixnum - 16` and `0 <= i <= end64 + 16`, the results at any two
    sufficiently large fuel budgets `f1, f2 >= (end64 - i).toNat + 1` are equal. -/
theorem pem_val_line64_ok_terminates_universal (buf : List Int) (tbl : List UInt8) (end64 : Int)
    (hend0 : 0 <= end64) (hend : end64 <= 1152921504606846975 - 16) :
    forall (k : Nat) (i : Int),
      0 <= i -> i <= end64 + 16 -> (end64 - i).toNat <= k ->
      forall (f1 f2 : Nat), (end64 - i).toNat + 1 <= f1 -> (end64 - i).toNat + 1 <= f2 ->
      pem_checked_val_line64_ok_p f1 (AVal.u8vec buf) (AVal.str tbl) (AVal.int i) (AVal.int end64) =
      pem_checked_val_line64_ok_p f2 (AVal.u8vec buf) (AVal.str tbl) (AVal.int i) (AVal.int end64) := by
  intro k
  induction k with
  | zero =>
    intro i hi hile hle f1 f2 hf1 hf2
    rcases f1 with _ | f1 <;> rcases f2 with _ | f2 <;> (try omega)
    have hi_f := isFix_of_bounds i (by omega) (by omega); have he_f := isFix_of_bounds end64 (by omega) (by omega)
    simp only [pem_checked_val_line64_ok_p, aIsU8Vec, aIsStr, in61_of_isFix i hi_f, in61_of_isFix end64 he_f,
      aGuardTy, aGuard, aFxGe, hi_f, he_f, Bool.and_self, reduceIte, show i >= end64 by omega, decide_true,
      aTruth_aBool_true]
  | succ k ih =>
    intro i hi hile hle f1 f2 hf1 hf2
    rcases f1 with _ | f1 <;> rcases f2 with _ | f2 <;> (try omega)
    have hi_f := isFix_of_bounds i (by omega) (by omega); have he_f := isFix_of_bounds end64 (by omega) (by omega)
    simp only [pem_checked_val_line64_ok_p, aIsU8Vec, aIsStr, in61_of_isFix i hi_f, in61_of_isFix end64 he_f,
      aGuardTy, aGuard, aFxGe, hi_f, he_f, Bool.and_self, reduceIte]
    by_cases hge : i >= end64
    . simp only [hge, decide_true, aTruth_aBool_true, reduceIte]
    . simp only [hge, decide_false, aTruth_aBool_false, Bool.false_eq_true, reduceIte]
      split
      . rw [fxAdd_in61 i 16 hi_f (isFix_of_bounds 16 (by omega) (by omega)) (by omega) (by omega)]
        exact ih (i + 16) (by omega) (by omega) (by omega) f1 f2 (by omega) (by omega)
      . rfl

/-- Universal termination & fuel-independence for `val-lines64-loop`: for every
    `0 <= cur <= lim <= max_fixnum - 65`, the results at any two sufficiently large fuel budgets
    `f1, f2 >= (lim - cur) + 65` are equal (covering the nested `val-line64-ok?` call). -/
theorem pem_val_lines64_loop_terminates_universal (buf : List Int) (tbl : List UInt8) (lim : Int)
    (hlim0 : 0 <= lim) (hlim : lim <= 1152921504606846975 - 65) :
    forall (k : Nat) (cur : Int),
      0 <= cur -> cur <= lim -> (lim - cur).toNat <= k ->
      forall (f1 f2 : Nat), (lim - cur).toNat + 65 <= f1 -> (lim - cur).toNat + 65 <= f2 ->
      pem_checked_val_lines64_loop f1 (AVal.u8vec buf) (AVal.str tbl) (AVal.int cur) (AVal.int lim) =
      pem_checked_val_lines64_loop f2 (AVal.u8vec buf) (AVal.str tbl) (AVal.int cur) (AVal.int lim) := by
  intro k
  induction k with
  | zero =>
    intro cur hc hcle hle f1 f2 hf1 hf2
    rcases f1 with _ | f1 <;> rcases f2 with _ | f2 <;> (try omega)
    have hc_f := isFix_of_bounds cur (by omega) (by omega); have hl_f := isFix_of_bounds lim (by omega) (by omega)
    simp only [pem_checked_val_lines64_loop, aIsU8Vec, aIsStr, in61_of_isFix cur hc_f, in61_of_isFix lim hl_f, aGuardTy,
      aGuard, fxAdd_in61 cur 65 hc_f (isFix_of_bounds 65 (by omega) (by omega)) (by omega) (by omega), aFxGt,
      isFix_of_bounds (cur + 65) (by omega) (by omega), hl_f, Bool.and_self, reduceIte, show cur + 65 > lim by omega,
      decide_true, aTruth_aBool_true]
  | succ k ih =>
    intro cur hc hcle hle f1 f2 hf1 hf2
    rcases f1 with _ | f1 <;> rcases f2 with _ | f2 <;> (try omega)
    have hc_f := isFix_of_bounds cur (by omega) (by omega); have hl_f := isFix_of_bounds lim (by omega) (by omega)
    simp only [pem_checked_val_lines64_loop, aIsU8Vec, aIsStr, in61_of_isFix cur hc_f, in61_of_isFix lim hl_f, aGuardTy,
      aGuard, fxAdd_in61 cur 65 hc_f (isFix_of_bounds 65 (by omega) (by omega)) (by omega) (by omega), aFxGt,
      isFix_of_bounds (cur + 65) (by omega) (by omega), hl_f, Bool.and_self, reduceIte]
    by_cases hgt : cur + 65 > lim
    . simp only [hgt, decide_true, aTruth_aBool_true, reduceIte]
    . simp only [hgt, decide_false, aTruth_aBool_false, Bool.false_eq_true, reduceIte,
        fxAdd_in61 cur 64 hc_f (isFix_of_bounds 64 (by omega) (by omega)) (by omega) (by omega),
        pem_val_line64_ok_terminates_universal buf tbl (cur + 64) (by omega) (by omega) 64 cur hc (by omega) (by omega)
          f1 f2 (by omega) (by omega)]
      split
      . split
        . rw [ih (cur + 65) (by omega) (by omega) (by omega) f1 f2 (by omega) (by omega)]
        . rfl
      . rfl

/-- Universal termination & fuel-independence for `dec4-flat`: for every
    `0 <= lim <= max_fixnum - 5` and `0 <= i <= lim + 1`, with fixnum output position `dp` and
    column counter `col` (`aIsFix`), the results at any two sufficiently large fuel budgets
    `f1, f2 >= (lim - i).toNat + 1` are equal. -/
theorem pem_dec4_flat_terminates_universal (buf : List Int) (tbl : List UInt8) (lim : Int)
    (hlim0 : 0 <= lim) (hlim : lim <= 1152921504606846975 - 5) :
    forall (k : Nat) (i : Int) (dst : AVal) (dp col : Int),
      0 <= i -> i <= lim + 1 -> (lim - i).toNat <= k -> aIsFix dp = true -> aIsFix col = true ->
      forall (f1 f2 : Nat), (lim - i).toNat + 1 <= f1 -> (lim - i).toNat + 1 <= f2 ->
      pem_checked_dec4_flat f1 (AVal.u8vec buf) (AVal.str tbl) (AVal.int i) (AVal.int lim) dst (AVal.int dp)
        (AVal.int col) =
      pem_checked_dec4_flat f2 (AVal.u8vec buf) (AVal.str tbl) (AVal.int i) (AVal.int lim) dst (AVal.int dp)
        (AVal.int col) := by
  intro k
  induction k with
  | zero =>
    intro i dst dp col hi hile hle hdp hcol f1 f2 hf1 hf2
    rcases f1 with _ | f1 <;> rcases f2 with _ | f2 <;> (try omega)
    have hi_f := isFix_of_bounds i (by omega) (by omega)
    simp only [pem_checked_dec4_flat, fxAdd_in61 i 4 hi_f (isFix_of_bounds 4 (by omega) (by omega)) (by omega)
      (by omega), aFxGt, isFix_of_bounds (i + 4) (by omega) (by omega), isFix_of_bounds lim (by omega) (by omega),
      Bool.and_self, reduceIte, show i + 4 > lim by omega, decide_true, aTruth_aBool_true]
  | succ k ih =>
    intro i dst dp col hi hile hle hdp hcol f1 f2 hf1 hf2
    rcases f1 with _ | f1 <;> rcases f2 with _ | f2 <;> (try omega)
    have hi_f := isFix_of_bounds i (by omega) (by omega); have hi4_f := isFix_of_bounds (i + 4) (by omega) (by omega)
    have h4_f := isFix_of_bounds 4 (by omega) (by omega)
    simp only [pem_checked_dec4_flat, fxAdd_in61 i 4 hi_f h4_f (by omega) (by omega), aFxGt, hi4_f,
      isFix_of_bounds lim (by omega) (by omega), Bool.and_self, reduceIte]
    by_cases hgt : i + 4 > lim
    . simp only [hgt, decide_true, aTruth_aBool_true, reduceIte]
    . simp only [hgt, decide_false, aTruth_aBool_false, Bool.false_eq_true, reduceIte]
      match fxAdd_isFix dp 3 hdp (isFix_of_bounds 3 (by omega) (by omega)) with
      | .intro dp' hdp' =>
      rw [hdp'.1]
      split
      . rw [fxAdd_in61 (i + 4) 1 hi4_f (isFix_of_bounds 1 (by omega) (by omega)) (by omega) (by omega)]
        rw [ih (i + 4 + 1) _ dp' 0 (by omega) (by omega) (by omega) hdp'.2 (isFix_of_bounds 0 (by omega) (by omega))
          f1 f2 (by omega) (by omega)]
      . split
        . match fxAdd_isFix col 4 hcol h4_f with
          | .intro col' hcol' =>
          rw [hcol'.1]
          rw [ih (i + 4) _ dp' col' (by omega) (by omega) (by omega) hdp'.2 hcol'.2 f1 f2 (by omega) (by omega)]
        . rw [ih (i + 4) _ dp' (-1) (by omega) (by omega) (by omega) hdp'.2
            (isFix_of_bounds (-1) (by omega) (by omega)) f1 f2 (by omega) (by omega)]

/-- Universal termination & fuel-independence for `copy-str-loop`: for every
    `0 <= i <= n <= max_fixnum - 1` with a fixnum write position `wp` (`aIsFix`), the results at
    any two sufficiently large fuel budgets `f1, f2 >= (n - i) + 1` are equal. -/
theorem pem_copy_str_loop_terminates_universal (s : List UInt8) (n : Int)
    (hn0 : 0 <= n) (hn : n <= 1152921504606846975 - 1) :
    forall (k : Nat) (i : Int) (dst : AVal) (wp : Int),
      0 <= i -> i <= n -> (n - i).toNat <= k -> aIsFix wp = true ->
      forall (f1 f2 : Nat), (n - i).toNat + 1 <= f1 -> (n - i).toNat + 1 <= f2 ->
      pem_checked_copy_str_loop f1 (AVal.str s) (AVal.int i) (AVal.int n) dst (AVal.int wp) =
      pem_checked_copy_str_loop f2 (AVal.str s) (AVal.int i) (AVal.int n) dst (AVal.int wp) := by
  intro k
  induction k with
  | zero =>
    intro i dst wp hi hile hle hwp f1 f2 hf1 hf2
    rcases f1 with _ | f1 <;> rcases f2 with _ | f2 <;> (try omega)
    simp only [pem_checked_copy_str_loop, aFxGe, isFix_of_bounds i (by omega) (by omega), isFix_of_bounds n (by omega)
      (by omega), Bool.and_self, reduceIte, show i >= n by omega, decide_true, aTruth_aBool_true]
  | succ k ih =>
    intro i dst wp hi hile hle hwp f1 f2 hf1 hf2
    rcases f1 with _ | f1 <;> rcases f2 with _ | f2 <;> (try omega)
    have hi_f := isFix_of_bounds i (by omega) (by omega); have h1_f := isFix_of_bounds 1 (by omega) (by omega)
    simp only [pem_checked_copy_str_loop, aFxGe, hi_f, isFix_of_bounds n (by omega) (by omega), Bool.and_self,
      reduceIte]
    by_cases hge : i >= n
    . simp only [hge, decide_true, aTruth_aBool_true, reduceIte]
    . simp only [hge, decide_false, aTruth_aBool_false, Bool.false_eq_true, reduceIte,
        fxAdd_in61 i 1 hi_f h1_f (by omega) (by omega)]
      match fxAdd_isFix wp 1 hwp h1_f with
      | .intro wp' hwp' =>
      rw [hwp'.1, ih (i + 1) _ wp' (by omega) (by omega) (by omega) hwp'.2 f1 f2 (by omega) (by omega)]

/-- Universal termination & fuel-independence for `enc3-flat`: for every
    `0 <= sp <= fse <= max_fixnum - 3`, with fixnum output position `dp` and column counter `col`
    (`aIsFix`), the results at any two sufficiently large fuel budgets `f1, f2 >= (fse - sp) + 1`
    are equal. -/
theorem pem_enc3_flat_terminates_universal (der : List Int) (alpha : List UInt8) (fse : Int)
    (hfse0 : 0 <= fse) (hfse : fse <= 1152921504606846975 - 3) :
    forall (k : Nat) (sp : Int) (dst : AVal) (dp col : Int),
      0 <= sp -> sp <= fse -> (fse - sp).toNat <= k -> aIsFix dp = true -> aIsFix col = true ->
      forall (f1 f2 : Nat), (fse - sp).toNat + 1 <= f1 -> (fse - sp).toNat + 1 <= f2 ->
      pem_checked_enc3_flat f1 (AVal.u8vec der) (AVal.str alpha) (AVal.int sp) (AVal.int fse) dst (AVal.int dp)
        (AVal.int col) =
      pem_checked_enc3_flat f2 (AVal.u8vec der) (AVal.str alpha) (AVal.int sp) (AVal.int fse) dst (AVal.int dp)
        (AVal.int col) := by
  intro k
  induction k with
  | zero =>
    intro sp dst dp col hsp hsple hle hdp hcol f1 f2 hf1 hf2
    rcases f1 with _ | f1 <;> rcases f2 with _ | f2 <;> (try omega)
    simp only [pem_checked_enc3_flat, fxAdd_in61 sp 3 (isFix_of_bounds sp (by omega) (by omega))
      (isFix_of_bounds 3 (by omega) (by omega)) (by omega) (by omega), aFxGt, isFix_of_bounds (sp + 3) (by omega)
      (by omega), isFix_of_bounds fse (by omega) (by omega), Bool.and_self, reduceIte, show sp + 3 > fse by omega,
      decide_true, aTruth_aBool_true]
  | succ k ih =>
    intro sp dst dp col hsp hsple hle hdp hcol f1 f2 hf1 hf2
    rcases f1 with _ | f1 <;> rcases f2 with _ | f2 <;> (try omega)
    have h4_f := isFix_of_bounds 4 (by omega) (by omega)
    simp only [pem_checked_enc3_flat, fxAdd_in61 sp 3 (isFix_of_bounds sp (by omega) (by omega))
      (isFix_of_bounds 3 (by omega) (by omega)) (by omega) (by omega), aFxGt, isFix_of_bounds (sp + 3) (by omega)
      (by omega), isFix_of_bounds fse (by omega) (by omega), Bool.and_self, reduceIte]
    by_cases hgt : sp + 3 > fse
    . simp only [hgt, decide_true, aTruth_aBool_true, reduceIte]
    . simp only [hgt, decide_false, aTruth_aBool_false, Bool.false_eq_true, reduceIte]
      split
      . match fxAdd_isFix dp 5 hdp (isFix_of_bounds 5 (by omega) (by omega)) with
        | .intro dp5 h5 =>
        rw [h5.1]
        rw [ih (sp + 3) _ dp5 0 (by omega) (by omega) (by omega) h5.2 (isFix_of_bounds 0 (by omega) (by omega)) f1 f2
          (by omega) (by omega)]
      . match fxAdd_isFix dp 4 hdp h4_f, fxAdd_isFix col 4 hcol h4_f with
        | .intro dp4 hd4, .intro col4 hc4 =>
        rw [hd4.1, hc4.1]
        rw [ih (sp + 3) _ dp4 col4 (by omega) (by omega) (by omega) hd4.2 hc4.2 f1 f2 (by omega) (by omega)]

/-! ## Section 3: Concrete End-to-End Witnesses (Including 64-Col SWAR+LUT Fast Paths) -/

end Universal

section Witnesses

private def withModel (f : [AValModel] -> AVal) : AVal :=
  @f (AValModel.mk (fun _ _ => AVal.nil) (fun _ => false) (fun _ _ => false))

private def strBytes (s : String) : List Int :=
  s.toList.map (fun c => Int.ofNat c.toNat)

private def strU8 (s : String) : AVal := AVal.u8vec (strBytes s)

private def vLen (s : String) : AVal := AVal.int (strBytes s).length

/-- Concrete end-to-end witnesses pinning ALL 13 PEM error codes (`-1..-13`) on `pem-validate`:
    `-1` bad flags, `-2` empty EOF, `-3` disallowed pre-text, `-4` bare CR / NUL / CRLF under
    `FLAG-REQUIRE-LF-ONLY`, `-5` malformed BEGIN label, `-6` malformed END boundary,
    `-7` BEGIN/END label mismatch, `-8` label disallowed by mask, `-9` invalid Base64 syntax,
    `-10` non-zero trailing pad bits (`1-pad` and `2-pad`), `-11` non-canonical line length under
    `FLAG-REQUIRE-CANONICAL-64`, `-12` disallowed post-text, `-13` `max-pem` and `max-der` caps. -/
theorem pem_all_13_error_codes_pinned_witnesses :
    let okPem := "-----BEGIN A-----\nAQID\n-----END A-----\n"
    let certPem := "-----BEGIN CERTIFICATE-----\nAQID\n-----END CERTIFICATE-----\n"
    let prePem := "x\n-----BEGIN A-----\nAQID\n-----END A-----\n"
    let crPem := "-----BEGIN A-----\rAQID\n-----END A-----\n"
    let crlfPem := "-----BEGIN A-----\r\nAQID\r\n-----END A-----\r\n"
    let badBegin := "-----BEGIN a-----\nAQID\n-----END a-----\n"
    let badLeadHyph := "-----BEGIN -A-----\nAQID\n-----END -A-----\n"
    let badDblHyph := "-----BEGIN A--B-----\nAQID\n-----END A--B-----\n"
    let badEnd := "-----BEGIN A-----\nAQID\n-----END A----\n"
    let mismatch := "-----BEGIN A-----\nAQID\n-----END B-----\n"
    let badB64 := "-----BEGIN A-----\nAQ!D\n-----END A-----\n"
    let badPad2 := "-----BEGIN A-----\nAR==\n-----END A-----\n"
    let badPad1 := "-----BEGIN A-----\nAAB=\n-----END A-----\n"
    let nonCan64 := "-----BEGIN A-----\nAQID\nBA==\n-----END A-----\n"
    let postPem := "-----BEGIN A-----\nAQID\n-----END A-----\nx\n"
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 okPem) (AVal.int 0) (vLen okPem) (AVal.int 16)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-1) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 okPem) (AVal.int 0) (AVal.int 0) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-2) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 prePem) (AVal.int 0) (vLen prePem) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-3) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 crPem) (AVal.int 0) (vLen crPem) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-4) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 crlfPem) (AVal.int 0) (vLen crlfPem) (AVal.int 4)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-4) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 badBegin) (AVal.int 0) (vLen badBegin)
      (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-5) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 badLeadHyph) (AVal.int 0) (vLen badLeadHyph)
      (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-5) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 badDblHyph) (AVal.int 0) (vLen badDblHyph)
      (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-5) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 badEnd) (AVal.int 0) (vLen badEnd) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-6) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 mismatch) (AVal.int 0) (vLen mismatch)
      (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-7) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 certPem) (AVal.int 0) (vLen certPem) (AVal.int 0)
      (AVal.int 2) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-8) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 badB64) (AVal.int 0) (vLen badB64) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-9) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 badPad2) (AVal.int 0) (vLen badPad2) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-10) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 badPad1) (AVal.int 0) (vLen badPad1) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-10) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 nonCan64) (AVal.int 0) (vLen nonCan64)
      (AVal.int 8) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-11) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 postPem) (AVal.int 0) (vLen postPem) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-12) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 okPem) (AVal.int 0) (vLen okPem) (AVal.int 0)
      (AVal.int 511) (AVal.int 10) (AVal.int 4096)) = AVal.int (-13) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 okPem) (AVal.int 0) (vLen okPem) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 2)) = AVal.int (-13) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 certPem) (AVal.int 0) (vLen certPem) (AVal.int 2)
      (AVal.int 511) (AVal.int 35) (AVal.int 1000)) = AVal.int (-13) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 certPem) (AVal.int 0) (vLen certPem) (AVal.int 2)
      (AVal.int 511) (AVal.int 36) (AVal.int 1000)) = AVal.int (-13) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 certPem) (AVal.int 0) (vLen certPem) (AVal.int 2)
      (AVal.int 511) (AVal.int 38) (AVal.int 1000)) = AVal.int (-13) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 okPem) (AVal.int 0) (vLen okPem) (AVal.int 2)
      (AVal.int 511) (AVal.int 0) (AVal.int 4096)) = AVal.int (-13) := by
  decide +kernel

/-- Concrete end-to-end witnesses pinning all 9 RFC 7468 label classifications (`1..9`),
    canonical 64-col LF & CRLF acceptance (exercising `val-lines64-loop`), `FLAG-ALLOW-PRE-TEXT` (`1`),
    `FLAG-ALLOW-POST-TEXT` (`2`) multi-PEM chain stepping, `FLAG-REQUIRE-LF-ONLY` (`4`), and
    `FLAG-REQUIRE-CANONICAL-64` (`8`). -/
theorem pem_rfc7468_labels_and_flags_witnesses :
    let l1 := strU8 "CERTIFICATE"
    let l2 := strU8 "PRIVATE KEY"
    let l3 := strU8 "PUBLIC KEY"
    let l4 := strU8 "CERTIFICATE REQUEST"
    let l5 := strU8 "X509 CRL"
    let l6 := strU8 "ENCRYPTED PRIVATE KEY"
    let l7 := strU8 "RSA PRIVATE KEY"
    let l8 := strU8 "EC PRIVATE KEY"
    let l9 := strU8 "CUSTOM LABEL"
    let lHyph := strU8 "A-B"
    let hyphPem := "-----BEGIN A-B-----\nAQID\n-----END A-B-----\n"
    let crlfPem := "-----BEGIN A-----\r\nAQID\r\n-----END A-----\r\n"
    let prePem := "x\n-----BEGIN A-----\nAQID\n-----END A-----\n"
    let chain := "-----BEGIN A-----\nAQ==\n-----END A-----\n-----BEGIN B-----\nAg==\n-----END B-----\n"
    let b64_64 := "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA\nAQ==\n"
    let can64 := "-----BEGIN A-----\n" ++ b64_64 ++ "-----END A-----\n"
    let nxt1 := withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 chain) (AVal.int 0) (vLen chain)
        (AVal.int 2) (AVal.int 511) (AVal.int 4096) (AVal.int 4096))
    withModel (fun [AValModel] => pem_checked_pem_classify_label 200 l1 (AVal.int 0)
      (vLen "CERTIFICATE")) = AVal.int 1 /\
    withModel (fun [AValModel] => pem_checked_pem_classify_label 200 l2 (AVal.int 0)
      (vLen "PRIVATE KEY")) = AVal.int 2 /\
    withModel (fun [AValModel] => pem_checked_pem_classify_label 200 l3 (AVal.int 0)
      (vLen "PUBLIC KEY")) = AVal.int 3 /\
    withModel (fun [AValModel] => pem_checked_pem_classify_label 200 l4 (AVal.int 0)
      (vLen "CERTIFICATE REQUEST")) = AVal.int 4 /\
    withModel (fun [AValModel] => pem_checked_pem_classify_label 200 l5 (AVal.int 0) (vLen "X509 CRL")) = AVal.int 5 /\
    withModel (fun [AValModel] => pem_checked_pem_classify_label 200 l6 (AVal.int 0)
      (vLen "ENCRYPTED PRIVATE KEY")) = AVal.int 6 /\
    withModel (fun [AValModel] => pem_checked_pem_classify_label 200 l7 (AVal.int 0)
      (vLen "RSA PRIVATE KEY")) = AVal.int 7 /\
    withModel (fun [AValModel] => pem_checked_pem_classify_label 200 l8 (AVal.int 0)
      (vLen "EC PRIVATE KEY")) = AVal.int 8 /\
    withModel (fun [AValModel] => pem_checked_pem_classify_label 200 l9 (AVal.int 0)
      (vLen "CUSTOM LABEL")) = AVal.int 9 /\
    withModel (fun [AValModel] => pem_checked_pem_classify_label 200 lHyph (AVal.int 0) (vLen "A-B")) = AVal.int 9 /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 hyphPem) (AVal.int 0) (vLen hyphPem) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = vLen hyphPem /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 crlfPem) (AVal.int 0) (vLen crlfPem) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = vLen crlfPem /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 prePem) (AVal.int 0) (vLen prePem) (AVal.int 1)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = vLen prePem /\
    nxt1 = AVal.int 39 /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 chain) nxt1 (vLen chain) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = vLen chain /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 can64) (AVal.int 0) (vLen can64) (AVal.int 12)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = vLen can64 := by
  decide +kernel

/-- Concrete end-to-end witnesses pinning exact `pem-decode-into` byte recovery for 1-byte (`==`),
    2-byte (`=`), 3-byte (unpadded), single-line CRLF, and CRLF-delimited multi-line PEM payloads,
    plus untouched destination on decode error. -/
theorem pem_decode_into_byte_recovery_witnesses :
    let p1 := "-----BEGIN A-----\nAQ==\n-----END A-----\n"
    let p2 := "-----BEGIN A-----\nAQI=\n-----END A-----\n"
    let p3 := "-----BEGIN A-----\nAQID\n-----END A-----\n"
    let p3crlf := "-----BEGIN A-----\r\nAQID\r\n-----END A-----\r\n"
    let p5 := "-----BEGIN A-----\r\nAQID\r\nBAU=\r\n-----END A-----\r\n"
    let bad := "-----BEGIN A-----\nAR==\n-----END A-----\n"
    withModel (fun [AValModel] => pem_checked_pem_decode_check 200 (strU8 p1) (AVal.int 0) (vLen p1) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.int 1) (AVal.int 0)) = AVal.int 1 /\
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 (strU8 p1) (AVal.int 0) (vLen p1) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec [0]) (AVal.int 0)) = AVal.u8vec [1] /\
    withModel (fun [AValModel] => pem_checked_pem_decode_check 200 (strU8 p2) (AVal.int 0) (vLen p2) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.int 2) (AVal.int 0)) = AVal.int 2 /\
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 (strU8 p2) (AVal.int 0) (vLen p2) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec [0, 0]) (AVal.int 0)) = AVal.u8vec [1, 2] /\
    withModel (fun [AValModel] => pem_checked_pem_decode_check 200 (strU8 p3) (AVal.int 0) (vLen p3) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.int 3) (AVal.int 0)) = AVal.int 3 /\
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 (strU8 p3) (AVal.int 0) (vLen p3) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec [0, 0, 0]) (AVal.int 0)) = AVal.u8vec [1, 2, 3] /\
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 (strU8 p3crlf) (AVal.int 0) (vLen p3crlf) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec [0, 0, 0]) (AVal.int 0)) = AVal.u8vec [1, 2, 3] /\
    withModel (fun [AValModel] => pem_checked_pem_decode_check 200 (strU8 p5) (AVal.int 0) (vLen p5) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.int 5) (AVal.int 0)) = AVal.int 5 /\
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 (strU8 p5) (AVal.int 0) (vLen p5) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec [0, 0, 0, 0, 0])
      (AVal.int 0)) = AVal.u8vec [1, 2, 3, 4, 5] /\
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 (strU8 bad) (AVal.int 0) (vLen bad) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec [9, 9, 9]) (AVal.int 0)) = AVal.u8vec [9, 9, 9] /\
    withModel (fun [AValModel] => pem_checked_pem_decode_check 200 (strU8 p1) (AVal.int 0) (vLen p1) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.int 1) (AVal.int (-1))) = AVal.int (-1) /\
    withModel (fun [AValModel] => pem_checked_pem_decode_check 200 (strU8 p1) (AVal.int 0) (vLen p1) (AVal.int 0)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.int 1) (AVal.int 2)) = AVal.int (-1) := by
  decide +kernel

/-- Concrete end-to-end roundtrip witnesses pinning `pem-encode-into -> pem-validate-into ->
    pem-decode-into` for 1-byte (`==`), 2-byte (`=`), 3-byte (unpadded), and 53-byte (48 + 5 B
    = 64-col line 1 + 8-char line 2, genuinely exercising ALL packed fast-path helpers:
    `enc3-flat`, `enc-u32-at`, `val-lines64-loop`, `val-u32-at`, `dec4-flat`, and `dec-u32-at`)
    DER payloads under `flags = 12`. -/
theorem pem_encode_validate_decode_roundtrip_witnesses :
    let lbl := strU8 "A"
    let d1 : List Int := [48]
    let d2 : List Int := [48, 0]
    let d3 : List Int := [48, 1, 255]
    let d53 : List Int := List.replicate 48 65 ++ [1, 2, 3, 4, 5]
    let n1 := pem_checked_pem_encode_size_typed 1 1
    let n2 := pem_checked_pem_encode_size_typed 1 2
    let n3 := pem_checked_pem_encode_size_typed 1 3
    let n53 := pem_checked_pem_encode_size_typed 1 53
    let e1 := withModel (fun [AValModel] => pem_checked_pem_encode_into 200 lbl (AVal.u8vec d1) (AVal.int 0)
        (AVal.int 1) (AVal.u8vec (List.replicate n1.toNat 0)) (AVal.int 0))
    let e2 := withModel (fun [AValModel] => pem_checked_pem_encode_into 200 lbl (AVal.u8vec d2) (AVal.int 0)
        (AVal.int 2) (AVal.u8vec (List.replicate n2.toNat 0)) (AVal.int 0))
    let e3 := withModel (fun [AValModel] => pem_checked_pem_encode_into 200 lbl (AVal.u8vec d3) (AVal.int 0)
        (AVal.int 3) (AVal.u8vec (List.replicate n3.toNat 0)) (AVal.int 0))
    let e53 := withModel (fun [AValModel] => pem_checked_pem_encode_into 200 lbl (AVal.u8vec d53) (AVal.int 0)
        (AVal.int 53) (AVal.u8vec (List.replicate n53.toNat 0)) (AVal.int 0))
    let m3 := withModel (fun [AValModel] => pem_checked_pem_validate_into 200 e3 (AVal.int 0) (AVal.int n3)
        (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096) pem_checked_pem_meta_new)
    withModel (fun [AValModel] => pem_checked_pem_validate 200 e1 (AVal.int 0) (AVal.int n1) (AVal.int 12)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int n1 /\
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 e1 (AVal.int 0) (AVal.int n1) (AVal.int 12)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec (List.replicate 1 0)) (AVal.int 0)) = AVal.u8vec d1 /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 e2 (AVal.int 0) (AVal.int n2) (AVal.int 12)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int n2 /\
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 e2 (AVal.int 0) (AVal.int n2) (AVal.int 12)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec (List.replicate 2 0)) (AVal.int 0)) = AVal.u8vec d2 /\
    withModel (fun [AValModel] => pem_checked_pem_meta_rc m3) = AVal.int n3 /\
    withModel (fun [AValModel] => pem_checked_get_i64 m3 (AVal.int 1)) = AVal.int 9 /\
    withModel (fun [AValModel] => pem_checked_get_i64 m3 (AVal.int 6)) = AVal.int 3 /\
    withModel (fun [AValModel] => pem_checked_get_i64 m3 (AVal.int 7)) = AVal.int 1 /\
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 e3 (AVal.int 0) (AVal.int n3) (AVal.int 12)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec (List.replicate 3 0)) (AVal.int 0)) = AVal.u8vec d3 /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 e53 (AVal.int 0) (AVal.int n53) (AVal.int 12)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int n53 /\
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 e53 (AVal.int 0) (AVal.int n53) (AVal.int 12)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec (List.replicate 53 0))
      (AVal.int 0)) = AVal.u8vec d53 := by
  decide +kernel

/-- Concrete end-to-end fast-path edge-case witnesses pinning:
    - `AAC=` (1-pad non-zero trailing bit after a 64-col line -> `-10`),
    - `AI==` (2-pad non-zero trailing bit after a 64-col line -> `-10`),
    - `skip-full64` respecting `max-der = 45` on full 64-col line followed by 68-col line (`-13`, not `-11`),
    - `val-lines64-loop` rejecting 69 `'A'`s (missing LF at offset 64 -> `-11`),
    - `val-line64-ok?` rejecting illegal `'!'` at offset 60 inside a 64-col line (`-9`),
    - `val-line64-ok?` rejecting TWO invalid `'@'` bytes inside the same 4B word (pos `0,1`, `-9`),
        demonstrating one concrete case where the `fxor` bitwise-OR accumulation does not cancel
        (a single witness, not a universal OR property),
    - `pem-decode-into` leaving `dst` untouched on fast-path `-10` after a 64-col line. -/
theorem pem_fast_path_edge_cases_witnesses :
    let line64 := "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA\n"
    let line68 := "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA\n"
    let line69 := "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA\n"
    let line64Bad := "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA!AAA\n"
    let line64Bad2 := "@@AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA\n"
    let pad1After64 := "-----BEGIN A-----\n" ++ line64 ++ "AAC=\n-----END A-----\n"
    let pad2After64 := "-----BEGIN A-----\n" ++ line64 ++ "AI==\n-----END A-----\n"
    let cap64Then68 := "-----BEGIN A-----\n" ++ line64 ++ line68 ++ "-----END A-----\n"
    let forged69 := "-----BEGIN A-----\n" ++ line69 ++ "-----END A-----\n"
    let badOff60 := "-----BEGIN A-----\n" ++ line64Bad ++ "-----END A-----\n"
    let bad2 := "-----BEGIN A-----\n" ++ line64Bad2 ++ "-----END A-----\n"
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 pad1After64) (AVal.int 0) (vLen pad1After64)
      (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-10) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 pad2After64) (AVal.int 0) (vLen pad2After64)
      (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-10) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 cap64Then68) (AVal.int 0) (vLen cap64Then68)
      (AVal.int 8) (AVal.int 511) (AVal.int 4096) (AVal.int 45)) = AVal.int (-13) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 forged69) (AVal.int 0) (vLen forged69)
      (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-11) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 badOff60) (AVal.int 0) (vLen badOff60)
      (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-9) /\
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 bad2) (AVal.int 0) (vLen bad2) (AVal.int 12)
      (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-9) /\
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 (strU8 pad1After64) (AVal.int 0) (vLen pad1After64)
      (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec [7, 7, 7])
      (AVal.int 0)) = AVal.u8vec [7, 7, 7] := by
  decide +kernel


end Witnesses


/-! ## Complete Axiom Audit (100% of Public Theorems) -/

#print axioms pem_meta_new_exact
#print axioms pem_b64_std_bijection_universal
#print axioms pem_b64_trailing_bits_impossibility_universal
#print axioms pem_flags_bounds_universal
#print axioms pem_validate_into_undersized_meta_universal
#print axioms pem_validate_into_reused_overwrite_universal
#print axioms pem_wrapper_propagation_universal
#print axioms pem_label_mismatch_impossibility_universal
#print axioms pem_label_allowlist_and_classifier_universal
#print axioms pem_validate_label_disallowed_universal
#print axioms pem_61bit_fixnum_range_safety_universal
#print axioms pem_cap_monotonicity_universal
#print axioms pem_encode_into_error_unchanged_universal
#print axioms pem_decode_into_error_unchanged_universal
#print axioms pem_match_str_loop_terminates_universal
#print axioms pem_val_line64_ok_terminates_universal
#print axioms pem_val_lines64_loop_terminates_universal
#print axioms pem_dec4_flat_terminates_universal
#print axioms pem_copy_str_loop_terminates_universal
#print axioms pem_enc3_flat_terminates_universal
#print axioms pem_all_13_error_codes_pinned_witnesses
#print axioms pem_rfc7468_labels_and_flags_witnesses
#print axioms pem_decode_into_byte_recovery_witnesses
#print axioms pem_encode_validate_decode_roundtrip_witnesses
#print axioms pem_fast_path_edge_cases_witnesses

end PemCheckedProof
