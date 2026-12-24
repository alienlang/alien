-- @alien-proof: extracted
/-
  X509CheckedProof: Mechanically checked Lean 4.36.0 (Init-only, no skipped proofs)
  formal proofs for `lib/x509_checked.aln` (RFC 5280 X.509 v3 DER Certificate Structural,
  Critical-Extension & Anti-CVE Validator + Canonical Checked DER Encoders), extracted
  mechanically into `X509CheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import AlienTypedPrelude
import X509CheckedExtracted

namespace X509CheckedProof
open AlienPrelude AlienTypedPrelude X509CheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 0: Bundled Guard-Discharging Simp Sets (Bool/decide normalization + omega side conditions) -/

private theorem lD.{u} : (forall {c : Prop} {h : Decidable c} (hc : c) {a : Sort u} {t : c -> a} {e : Not c -> a},
    dite c t e = t hc) /\ (forall {c : Prop} {h : Decidable c} (hc : Not c) {a : Sort u} {t : c -> a} {e : Not c ->
    a}, dite c t e = e hc) /\ (forall {c : Prop} {h : Decidable c} (hc : c) {a : Sort u} {t e : a}, ite c t e = t) /\
    (forall {c : Prop} {h : Decidable c} (hc : Not c) {a : Sort u} {t e : a}, ite c t e = e) /\ (forall {P : Prop}
    [Decidable P] {a : Sort u} {x y : a}, (if _h : P then x else y) = if P then x else y) /\ (forall {P : Prop}
    [Decidable P] {a : Sort u} {x : a}, (if P then x else x) = x) :=
  And.intro (fun hc => dite_eq_left hc) (And.intro (fun hc => dite_eq_right hc) (And.intro (fun hc => ite_eq_left hc)
    (And.intro (fun hc => ite_eq_right hc) (And.intro (fun {_} {_} {_} {_} {_} => dite_eq_ite) (fun {_} {_} {_} {_} =>
    ite_self _)))))

private theorem lB : (forall a b : Bool, ((a || b) = true) = (a = true \/ b = true)) /\ (forall a b : Bool, ((a && b)
    = true) = (a = true /\ b = true)) /\ (forall b : Bool, ((!b) = true) = (b = false)) /\ (forall {p : Prop}
    [Decidable p], (decide p = true) = p) /\ (forall {p : Prop} [Decidable p], (decide p = false) = Not p) /\ (forall
    {p : Prop} [Decidable p], p -> decide p = true) /\ (forall {p : Prop} [Decidable p], Not p -> decide p = false) /\
    ((false = true) = False) /\ ((true = false) = False) /\ (forall h : Decidable True, @decide True h = true) /\
    (forall h : Decidable False, @decide False h = false) /\ ((!true) = false) /\ ((!false) = true) /\ (forall b :
    Bool, (b && true) = b) /\ (forall b : Bool, (true && b) = b) /\ (forall b : Bool, (b && false) = false) /\ (forall
    b : Bool, (false && b) = false) /\ (forall b : Bool, (b || true) = true) /\ (forall b : Bool, (true || b) = true)
    /\ (forall b : Bool, (b || false) = b) /\ (forall b : Bool, (false || b) = b) /\ (forall p : Prop, (p /\ True) =
    p) /\ (forall p : Prop, (True /\ p) = p) /\ (forall p : Prop, (p /\ False) = False) /\ (forall p : Prop, (False /\
    p) = False) /\ (forall p : Prop, (p \/ True) = True) /\ (forall p : Prop, (True \/ p) = True) /\ (forall p : Prop,
    (p \/ False) = p) /\ (forall p : Prop, (False \/ p) = p) /\ ((Not True) = False) /\ ((Not False) = True) /\
    (forall a : Int, (a + 0) = a) /\ (forall a : Int, (a <= a) = True) /\ (forall a : Int, (a < a) = False) :=
  And.intro (Bool.or_eq_true) (And.intro (Bool.and_eq_true) (And.intro (Bool.not_eq_true') (And.intro (fun {_} {_} =>
    decide_eq_true_eq) (And.intro (fun {_} {_} => propext decide_eq_false_iff_not) (And.intro (fun {_} {_} h =>
    decide_eq_true h) (And.intro (fun {_} {_} h => decide_eq_false h) (And.intro (Bool.false_eq_true) (And.intro
    (Bool.true_eq_false) (And.intro (decide_true) (And.intro (decide_false) (And.intro (Bool.not_true) (And.intro
    (Bool.not_false) (And.intro (Bool.and_true) (And.intro (Bool.true_and) (And.intro (Bool.and_false) (And.intro
    (Bool.false_and) (And.intro (Bool.or_true) (And.intro (Bool.true_or) (And.intro (Bool.or_false) (And.intro
    (Bool.false_or) (And.intro (and_true) (And.intro (true_and) (And.intro (and_false) (And.intro (false_and)
    (And.intro (or_true) (And.intro (true_or) (And.intro (or_false) (And.intro (false_or) (And.intro
    (not_true_eq_false) (And.intro (not_false_eq_true) (And.intro (Int.add_zero) (And.intro (fun a => eq_true
    (Int.le_refl a)) (fun a => eq_false (Int.lt_irrefl a))))))))))))))))))))))))))))))))))

private theorem lG : (forall a b : Bool, ((a || b) = true) = (a = true \/ b = true)) /\ (forall a b : Bool, ((a && b)
    = true) = (a = true /\ b = true)) /\ (forall b : Bool, ((!b) = true) = (b = false)) /\ (forall b : Bool, ((!b) =
    false) = (b = true)) /\ (forall a b : Bool, ((a || b) = false) = (a = false /\ b = false)) /\ (forall a b : Bool,
    ((a && b) = false) = (a = false \/ b = false)) /\ (forall {p : Prop} [Decidable p], (decide p = true) = p) /\
    (forall {p : Prop} [Decidable p], (decide p = false) = Not p) /\ ((false = true) = False) /\ ((true = false) =
    False) /\ (forall a b : Prop, (Not (a \/ b)) = (Not a /\ Not b)) /\ (forall {a b : Int}, (a >= b) = (b <= a)) /\
    (forall {a b : Int}, (a > b) = (b < a)) /\ ((Not True) = False) /\ ((Not False) = True) /\ (forall p : Prop, (p /\
    True) = p) /\ (forall p : Prop, (True /\ p) = p) /\ (forall p : Prop, (p \/ False) = p) /\ (forall p : Prop,
    (False \/ p) = p) /\ (forall p : Prop, (p \/ True) = True) /\ (forall p : Prop, (True \/ p) = True) :=
  And.intro (Bool.or_eq_true) (And.intro (Bool.and_eq_true) (And.intro (Bool.not_eq_true') (And.intro
    (Bool.not_eq_false') (And.intro (fun a b => propext Bool.or_eq_false_iff) (And.intro (fun a b => propext
    Bool.and_eq_false_iff) (And.intro (fun {_} {_} => decide_eq_true_eq) (And.intro (fun {_} {_} => propext
    decide_eq_false_iff_not) (And.intro (Bool.false_eq_true) (And.intro (Bool.true_eq_false) (And.intro (fun a b =>
    propext not_or) (And.intro (fun {_} {_} => rfl) (And.intro (fun {_} {_} => rfl) (And.intro (not_true_eq_false)
    (And.intro (not_false_eq_true) (And.intro (and_true) (And.intro (true_and) (And.intro (or_false) (And.intro
    (false_or) (And.intro (or_true) (true_or))))))))))))))))))))


/-! ## Section 1: Shared Buffer, Meta & Span Lemmas -/

private theorem put_i64_len (m : List Int) (i v : Int) :
    aI64VecLenTyped (x509_checked_put_i64_typed m i v) = aI64VecLenTyped m := by
  unfold x509_checked_put_i64_typed; split <;> simp only [alien_i64Len_set]

private theorem put_i64_ref_same (m : List Int) (i v : Int) (h0 : 0 <= i) (h1 : i < aI64VecLenTyped m) :
    aI64VecRefTyped (x509_checked_put_i64_typed m i v) i = v := by
  unfold x509_checked_put_i64_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  exact alien_i64Ref_set_same m i v h0 h1

private theorem put_i64_ref_ne (m : List Int) (i j v : Int) (hj : 0 <= j) (hne : Ne j i) :
    aI64VecRefTyped (x509_checked_put_i64_typed m i v) j = aI64VecRefTyped m j := by
  unfold x509_checked_put_i64_typed; split
  . rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact alien_i64Ref_set_ne m i j v (by omega) hj hne
  . rfl

private theorem meta_write_lo_len (m : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 : Int) :
    aI64VecLenTyped (x509_checked_meta_write_lo_typed m s0 s1 s2 s3 s4 s5 s6 s7) = aI64VecLenTyped m := by
  unfold x509_checked_meta_write_lo_typed; split <;> simp only [put_i64_len]

private theorem meta_write_hi_len (m : List Int) (s8 s9 s10 s11 s12 s13 s14 s15 : Int) :
    aI64VecLenTyped (x509_checked_meta_write_hi_typed m s8 s9 s10 s11 s12 s13 s14 s15) = aI64VecLenTyped m := by
  unfold x509_checked_meta_write_hi_typed; split <;> simp only [put_i64_len]

private theorem meta_write_len (m : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 s12 s13 s14 s15 : Int) :
    (x509_checked_meta_write_hi_typed (x509_checked_meta_write_lo_typed m s0 s1 s2 s3 s4 s5 s6 s7)
      s8 s9 s10 s11 s12 s13 s14 s15).length = m.length :=
  Int.ofNat.inj ((meta_write_hi_len _ _ _ _ _ _ _ _ _).trans (meta_write_lo_len _ _ _ _ _ _ _ _ _))

private theorem meta_fail_len (m : List Int) (err : Int) :
    aI64VecLenTyped (x509_checked_meta_fail_typed m err) = aI64VecLenTyped m := by
  unfold x509_checked_meta_fail_typed; rw [meta_write_hi_len, meta_write_lo_len]

private theorem len16 {m : List Int} (h : m.length = 16) : aI64VecLenTyped m = 16 := by
  unfold aI64VecLenTyped; rw [h]; rfl

private theorem list_eq_of_len16_ref (l1 l2 : List Int) (hx : l1.length = 16) (hy : l2.length = 16)
    (href : forall i : Int, 0 <= i -> i < 16 -> aI64VecRefTyped l1 i = aI64VecRefTyped l2 i) : l1 = l2 := by
  refine List.ext_getElem (by omega) (fun n hn1 hn2 => ?_)
  have h := href (n : Int) (by omega) (by omega)
  simp only [aI64VecRefTyped, show Not (((n : Nat) : Int) < 0) by omega, reduceIte, Int.toNat_natCast,
             List.getElem?_eq_getElem hn1, List.getElem?_eq_getElem hn2, Option.getD_some] at h
  exact h

private theorem meta_write_hi_lo_ref (m : List Int) (hm : 16 <= aI64VecLenTyped m)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 s12 s13 s14 s15 : Int) (i : Int) (hi0 : 0 <= i) (hi1 : i < 16) :
    aI64VecRefTyped (x509_checked_meta_write_hi_typed (x509_checked_meta_write_lo_typed m s0 s1 s2 s3 s4 s5 s6 s7)
        s8 s9 s10 s11 s12 s13 s14 s15) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else if i = 9 then s9 else if i = 10 then s10 else if i = 11 then s11
    else if i = 12 then s12 else if i = 13 then s13 else if i = 14 then s14 else s15 := by
  have hlo := meta_write_lo_len m s0 s1 s2 s3 s4 s5 s6 s7
  unfold x509_checked_meta_write_hi_typed; rw [hlo]; unfold x509_checked_meta_write_lo_typed
  simp only [show Not (aI64VecLenTyped m < 16) by omega, reduceDIte]
  have : i = 0 \/ i = 1 \/ i = 2 \/ i = 3 \/ i = 4 \/ i = 5 \/ i = 6 \/ i = 7 \/ i = 8 \/ i = 9 \/ i = 10 \/
    i = 11 \/ i = 12 \/ i = 13 \/ i = 14 \/ i = 15 := by omega
  rcases this with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
  simp (disch := first | omega | (simp only [put_i64_len]; omega)) only [put_i64_ref_ne, put_i64_ref_same,
    ite_eq_left, ite_eq_right, reduceIte]

private theorem meta_write_indep16 (m1 m2 : List Int) (h1 : m1.length = 16) (h2 : m2.length = 16)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 s12 s13 s14 s15 : Int) :
    x509_checked_meta_write_hi_typed (x509_checked_meta_write_lo_typed m1 s0 s1 s2 s3 s4 s5 s6 s7)
      s8 s9 s10 s11 s12 s13 s14 s15 =
    x509_checked_meta_write_hi_typed (x509_checked_meta_write_lo_typed m2 s0 s1 s2 s3 s4 s5 s6 s7)
      s8 s9 s10 s11 s12 s13 s14 s15 /\
    (x509_checked_meta_write_hi_typed (x509_checked_meta_write_lo_typed m1 s0 s1 s2 s3 s4 s5 s6 s7)
      s8 s9 s10 s11 s12 s13 s14 s15).length = 16 := by
  refine And.intro (list_eq_of_len16_ref _ _ (by rw [meta_write_len, h1]) (by rw [meta_write_len, h2])
    (fun i hi0 hi1 => ?_)) (by rw [meta_write_len, h1])
  rw [meta_write_hi_lo_ref m1 (by rw [len16 h1]; omega) _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ i hi0 hi1,
    meta_write_hi_lo_ref m2 (by rw [len16 h2]; omega) _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ i hi0 hi1]

private theorem meta_fail_indep16 (m1 m2 : List Int) (h1 : m1.length = 16) (h2 : m2.length = 16) (err : Int) :
    x509_checked_meta_fail_typed m1 err = x509_checked_meta_fail_typed m2 err /\
    (x509_checked_meta_fail_typed m1 err).length = 16 :=
  meta_write_indep16 m1 m2 h1 h2 err _ _ _ _ _ _ _ _ _ _ _ _ _ _ _

private theorem meta_fail_rc (m : List Int) (hm : 16 <= aI64VecLenTyped m) (err : Int) :
    x509_checked_x509_meta_rc_typed (x509_checked_meta_fail_typed m err) = err := by
  have := meta_fail_len m err
  unfold x509_checked_x509_meta_rc_typed x509_checked_get_i64_typed
  simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  exact meta_write_hi_lo_ref m hm err _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ 0 (by omega) (by omega)

/-! ## Section 2: Universal Meta, Flags & DER Length Non-Malleability Theorems -/

/-- UNIVERSAL: `x509-meta-new` allocates an exact 16-slot vector initialized to `-1` in every slot. -/
theorem x509_meta_new_exact :
    aI64VecLenTyped x509_checked_x509_meta_new_typed = 16 /\
    forall i : Int, 0 <= i -> i < 16 -> aI64VecRefTyped x509_checked_x509_meta_new_typed i = -1 := by
  unfold x509_checked_x509_meta_new_typed
  exact And.intro (alien_i64Len_make 16 (-1) (by omega)) (fun i hi0 hi1 => alien_i64Ref_make 16 (-1) i hi0 hi1)

private theorem meta_new_len : aI64VecLenTyped x509_checked_x509_meta_new_typed = 16 := x509_meta_new_exact.1

/-- UNIVERSAL: `meta-fail` preserves length, writes `err` to slot 0, and clears EVERY stale span slot `1..15`. -/
theorem x509_meta_fail_clears_all_spans (mt : List Int) (hm : 16 <= aI64VecLenTyped mt) (err : Int) :
    aI64VecLenTyped (x509_checked_meta_fail_typed mt err) = aI64VecLenTyped mt /\
    x509_checked_x509_meta_rc_typed (x509_checked_meta_fail_typed mt err) = err /\
    forall i : Int, 1 <= i -> i < 16 -> aI64VecRefTyped (x509_checked_meta_fail_typed mt err) i = -1 := by
  refine And.intro (meta_fail_len mt err) (And.intro (meta_fail_rc mt hm err) (fun i hi1 hi16 => ?_))
  unfold x509_checked_meta_fail_typed
  rw [meta_write_hi_lo_ref mt hm _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ i (by omega) hi16]
  simp only [show Not (i = 0) by omega, reduceIte, ite_self]

/-- UNIVERSAL: `x509-flags-valid?` accepts strictly `0..7`, and `flag-set?` decodes exact bits `1, 2, 4`. -/
theorem x509_flags_bounds_exact :
    (forall f : Int, x509_checked_x509_flags_valid_p_typed f = true <-> 0 <= f /\ f <= 7) /\
    (forall f : Int, x509_checked_flag_set_p_typed f 1 = decide (Int.fmod f 2 = 1)) /\
    (forall f : Int, x509_checked_flag_set_p_typed f 2 = decide (Int.fmod (Int.fdiv f 2) 2 = 1)) /\
    (forall f : Int, x509_checked_flag_set_p_typed f 4 = decide (Int.fmod (Int.fdiv f 4) 2 = 1)) /\
    (forall f b : Int, Ne b 1 -> Ne b 2 -> Ne b 4 -> x509_checked_flag_set_p_typed f b = false) := by
  repeat' apply And.intro
  all_goals
    intros; simp only [x509_checked_x509_flags_valid_p_typed, x509_checked_flag_set_p_typed]
    (try simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]); (try simp only [lG]); try omega

/-- UNIVERSAL: ITU-T X.690 DER definite-length non-malleability for ALL buffers and offsets: rejects indefinite
    `0x80`, reserved `0xFF`, `> 4` length octets, leading `0x00`, `k = 4` with `f0 >= 128`, non-minimal `0x81`. -/
theorem x509_der_read_len_nonmalleable_universal (buf : List Int) (lpos end_ : Int)
    (hb : 0 <= lpos /\ lpos < end_ /\ end_ <= aU8VecLenTyped buf) :
    (x509_checked_get_u8_typed buf lpos = 128 -> x509_checked_x509_der_read_len_typed buf lpos end_ = -3) /\
    (x509_checked_get_u8_typed buf lpos = 255 -> x509_checked_x509_der_read_len_typed buf lpos end_ = -3) /\
    (133 <= x509_checked_get_u8_typed buf lpos -> x509_checked_get_u8_typed buf lpos <= 254 ->
      x509_checked_x509_der_read_len_typed buf lpos end_ = -3) /\
    (129 <= x509_checked_get_u8_typed buf lpos -> x509_checked_get_u8_typed buf lpos <= 132 ->
      x509_checked_get_u8_typed buf lpos - 128 <= end_ - (lpos + 1) ->
      x509_checked_get_u8_typed buf (lpos + 1) = 0 ->
      x509_checked_x509_der_read_len_typed buf lpos end_ = -3) /\
    (x509_checked_get_u8_typed buf lpos = 132 -> 4 <= end_ - (lpos + 1) ->
      128 <= x509_checked_get_u8_typed buf (lpos + 1) ->
      x509_checked_x509_der_read_len_typed buf lpos end_ = -3) /\
    (x509_checked_get_u8_typed buf lpos = 129 -> 1 <= end_ - (lpos + 1) ->
      1 <= x509_checked_get_u8_typed buf (lpos + 1) -> x509_checked_get_u8_typed buf (lpos + 1) < 128 ->
      x509_checked_x509_der_read_len_typed buf lpos end_ = -3) := by
  repeat' apply And.intro
  all_goals
    intros; unfold x509_checked_x509_der_read_len_typed x509_checked_der_len_val_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]

/-- UNIVERSAL: Undersized `meta` (`< 16` slots) is left unchanged by `x509-validate-into` (rc `-1`). -/
theorem x509_validate_into_undersized_meta_universal (buf : List Int)
    (pos n flags max_cert max_exts : Int) (mt : List Int) (hsmall : aI64VecLenTyped mt < 16) :
    x509_checked_x509_validate_into_typed buf pos n flags max_cert max_exts mt = mt /\
    x509_checked_x509_meta_rc_typed
      (x509_checked_x509_validate_into_typed buf pos n flags max_cert max_exts mt) = -1 := by
  unfold x509_checked_x509_validate_into_typed x509_checked_x509_meta_rc_typed; simp only [hsmall, reduceDIte, true_and]

private theorem fail_norm {m : List Int} (h : m.length = 16) (e : Int) :
    x509_checked_meta_fail_typed m e = x509_checked_meta_fail_typed x509_checked_x509_meta_new_typed e :=
  (meta_fail_indep16 m _ h (by decide) e).1

private theorem fail_len {m : List Int} (h : m.length = 16) (e : Int) :
    (x509_checked_meta_fail_typed m e).length = 16 :=
  (meta_fail_indep16 m m h h e).2

private theorem write_norm {m : List Int} (h : m.length = 16)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 s12 s13 s14 s15 : Int) :
    x509_checked_meta_write_hi_typed (x509_checked_meta_write_lo_typed m s0 s1 s2 s3 s4 s5 s6 s7)
      s8 s9 s10 s11 s12 s13 s14 s15 =
    x509_checked_meta_write_hi_typed (x509_checked_meta_write_lo_typed x509_checked_x509_meta_new_typed
      s0 s1 s2 s3 s4 s5 s6 s7) s8 s9 s10 s11 s12 s13 s14 s15 :=
  (meta_write_indep16 m _ h (by decide) _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _).1

private theorem write_len {m : List Int} (h : m.length = 16)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 s12 s13 s14 s15 : Int) :
    (x509_checked_meta_write_hi_typed (x509_checked_meta_write_lo_typed m s0 s1 s2 s3 s4 s5 s6 s7)
      s8 s9 s10 s11 s12 s13 s14 s15).length = 16 := by rw [meta_write_len, h]

private theorem tail_into_norm (buf : List Int) (a b c d e f g h' i j : Int) {mt : List Int} (h : mt.length = 16) :
    x509_checked_validate_tbs_tail_into_typed buf a b c d e f g h' i j mt =
      x509_checked_validate_tbs_tail_into_typed buf a b c d e f g h' i j x509_checked_x509_meta_new_typed /\
    (x509_checked_validate_tbs_tail_into_typed buf a b c d e f g h' i j mt).length = 16 := by
  unfold x509_checked_validate_tbs_tail_into_typed; refine And.intro ?_ ?_
  . simp only [fail_norm h, write_norm h]
  . simp only [apply_dite List.length, apply_ite List.length, fail_len h, write_len h, dite_eq_ite, ite_self]

private theorem tbs_into_norm (buf : List Int) (a b c d e f : Int) {mt : List Int} (h : mt.length = 16) :
    x509_checked_validate_tbs_into_typed buf a b c d e f mt =
      x509_checked_validate_tbs_into_typed buf a b c d e f x509_checked_x509_meta_new_typed /\
    (x509_checked_validate_tbs_into_typed buf a b c d e f mt).length = 16 := by
  unfold x509_checked_validate_tbs_into_typed; refine And.intro ?_ ?_
  . simp only [fail_norm h, (tail_into_norm _ _ _ _ _ _ _ _ _ _ _ h).1]
  . simp only [apply_dite List.length, apply_ite List.length, fail_len h, (tail_into_norm _ _ _ _ _ _ _ _ _ _ _ h).2,
      dite_eq_ite, ite_self]

/-- UNIVERSAL: Reused-metadata overwrite independence: `x509-validate-into` on ANY dirty reused 16-slot `meta`
    produces the EXACT same 16-slot output as on a fresh `x509-meta-new` buffer, and preserves `length = 16`. -/
theorem x509_validate_into_reused_overwrite_universal (buf : List Int)
    (pos n flags max_cert max_exts : Int)
    (mt1 mt2 : List Int) (h1 : mt1.length = 16) (h2 : mt2.length = 16) :
    x509_checked_x509_validate_into_typed buf pos n flags max_cert max_exts mt1 =
    x509_checked_x509_validate_into_typed buf pos n flags max_cert max_exts mt2 /\
    (x509_checked_x509_validate_into_typed buf pos n flags max_cert max_exts mt1).length = 16 := by
  unfold x509_checked_x509_validate_into_typed
  simp only [len16 h1, len16 h2, show Not ((16 : Int) < 16) by omega, reduceDIte]; refine And.intro ?_ ?_
  . simp only [fail_norm h1, fail_norm h2, (tbs_into_norm _ _ _ _ _ _ _ h1).1, (tbs_into_norm _ _ _ _ _ _ _ h2).1]
  . simp only [apply_dite List.length, apply_ite List.length, fail_len h1, (tbs_into_norm _ _ _ _ _ _ _ h1).2,
      dite_eq_ite, ite_self]

/-! ## Section 3: Universal Anti-CVE Security Theorems -/

private theorem der_len_val_short (buf : List Int) (lpos : Int) (h : x509_checked_get_u8_typed buf lpos < 128) :
    x509_checked_der_len_val_typed buf lpos = x509_checked_get_u8_typed buf lpos := by
  unfold x509_checked_der_len_val_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]

private theorem der_read_len_short (buf : List Int) (lpos end_ : Int)
    (h0 : 0 <= lpos) (h1 : lpos < end_) (h2 : end_ <= aU8VecLenTyped buf)
    (hb : x509_checked_get_u8_typed buf lpos < 128)
    (hfit : x509_checked_get_u8_typed buf lpos <= end_ - (lpos + 1)) :
    x509_checked_x509_der_read_len_typed buf lpos end_ = lpos + 1 := by
  unfold x509_checked_x509_der_read_len_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]

private theorem der_read_tlv_short (buf : List Int) (pos end_ tag tag_err : Int)
    (h0 : 0 <= pos) (h1 : pos + 1 < end_) (h2 : end_ <= aU8VecLenTyped buf)
    (ht : x509_checked_get_u8_typed buf pos = tag)
    (hb : x509_checked_get_u8_typed buf (pos + 1) < 128)
    (hfit : x509_checked_get_u8_typed buf (pos + 1) <= end_ - (pos + 2)) :
    x509_checked_x509_der_read_tlv_typed buf pos end_ tag tag_err = pos + 2 := by
  have := der_read_len_short buf (pos + 1) end_ (by omega) (by omega) h2 hb (by omega)
  unfold x509_checked_x509_der_read_tlv_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]; omega

/-- UNIVERSAL: Strict RFC 5280 Version enforcement (`-6`): explicit `[0] INTEGER` with `v` outside `{1, 2}` is
    ALWAYS rejected; implicit v1 and explicit v2 under `FLAG-REQUIRE-V3` (`flags % 2 = 1`) are ALWAYS rejected. -/
theorem x509_version_explicit_v1_and_reqv3_universal (buf : List Int) (pos end_ flags : Int)
    (hb : 0 <= pos /\ pos + 5 <= end_ /\ end_ <= aU8VecLenTyped buf) :
    (x509_checked_get_u8_typed buf pos = 160 ->
      x509_checked_get_u8_typed buf (pos + 1) = 3 ->
      x509_checked_get_u8_typed buf (pos + 2) = 2 ->
      x509_checked_get_u8_typed buf (pos + 3) = 1 ->
      Ne (x509_checked_get_u8_typed buf (pos + 4)) 1 ->
      Ne (x509_checked_get_u8_typed buf (pos + 4)) 2 ->
      x509_checked_parse_version_typed buf pos end_ flags = -6) /\
    (Ne (x509_checked_get_u8_typed buf pos) 160 ->
      Int.fmod flags 2 = 1 ->
      x509_checked_parse_version_typed buf pos end_ flags = -6) /\
    (x509_checked_get_u8_typed buf pos = 160 ->
      x509_checked_get_u8_typed buf (pos + 1) = 3 ->
      x509_checked_get_u8_typed buf (pos + 2) = 2 ->
      x509_checked_get_u8_typed buf (pos + 3) = 1 ->
      x509_checked_get_u8_typed buf (pos + 4) = 1 ->
      Int.fmod flags 2 = 1 ->
      x509_checked_parse_version_typed buf pos end_ flags = -6) := by
  have hv : forall v : Int, x509_checked_get_u8_typed buf (pos + 1) = 3 ->
      x509_checked_get_u8_typed buf (pos + 2) = 2 ->
      x509_checked_get_u8_typed buf (pos + 3) = 1 -> x509_checked_get_u8_typed buf (pos + 4) = v ->
      x509_checked_parse_version_typed buf pos end_ flags = if x509_checked_get_u8_typed buf pos = 160 then
        (if (!decide (v = 1) && !decide (v = 2)) then -6
        else if (x509_checked_flag_set_p_typed flags 1 && !decide (v = 2))
        then -6 else v) else if x509_checked_flag_set_p_typed flags 1 then -6 else 0 := by
    intro v h1 h2 h3 h4
    have : x509_checked_x509_der_read_len_typed buf (pos + 1) end_ = pos + 2 := by
      rw [der_read_len_short buf (pos + 1) end_ (by omega) (by omega) hb.2.2 (by omega) (by omega)]; omega
    have : x509_checked_x509_der_read_tlv_typed buf (pos + 2) (pos + 2 + 3) 2 (-6) = pos + 4 := by
      rw [der_read_tlv_short buf (pos + 2) (pos + 2 + 3) 2 (-6) (by omega) (by omega) (by omega) h2
        (by rw [show pos + 2 + 1 = pos + 3 by omega]; omega) (by rw [show pos + 2 + 1 = pos + 3 by omega]; omega)]
      omega
    have := der_len_val_short buf (pos + 1) (by omega)
    have : x509_checked_der_len_val_typed buf (pos + 2 + 1) = 1 := by
      rw [show pos + 2 + 1 = pos + 3 by omega, der_len_val_short buf (pos + 3) (by omega), h3]
    unfold x509_checked_parse_version_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  refine And.intro (fun _ h1 h2 h3 _ _ => ?_) (And.intro (fun _ _ => ?_) (fun _ h1 h2 h3 _ _ => ?_))
  . rw [hv _ h1 h2 h3 rfl]; unfold x509_checked_flag_set_p_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . unfold x509_checked_parse_version_typed x509_checked_flag_set_p_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . rw [hv _ h1 h2 h3 rfl]; unfold x509_checked_flag_set_p_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]

private theorem slice_eq_loop_iff (buf : List Int) (a b rem : Int) (h : rem >= 0) :
    x509_checked_slice_eq_loop_typed buf a b rem h = true <->
      forall j : Int, 0 <= j -> j < rem ->
        x509_checked_get_u8_typed buf (a + j) = x509_checked_get_u8_typed buf (b + j) := by
  generalize hk : rem.toNat = k; induction k generalizing a b rem <;> rw [x509_checked_slice_eq_loop_typed]
  . simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]; exact iff_of_true trivial (fun j _ _ => by omega)
  . rename_i m ih; by_cases h0 : x509_checked_get_u8_typed buf a = x509_checked_get_u8_typed buf b
    . simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
      refine Iff.intro (fun hall j hj0 hj1 => ?_) (fun hall j hj0 hj1 => ?_)
      . by_cases hz : j = 0
        . subst hz; simpa only [Int.add_zero] using h0
        . have := hall (j - 1) (by omega) (by omega)
          rwa [show a + 1 + (j - 1) = a + j by omega, show b + 1 + (j - 1) = b + j by omega] at this
      . have := hall (j + 1) (by omega) (by omega)
        rwa [show a + (j + 1) = a + 1 + j by omega, show b + (j + 1) = b + 1 + j by omega] at this
    . simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]; simp only [false_iff]
      exact fun hall => h0 (by simpa only [Int.add_zero] using hall 0 (by omega) (by omega))

/-- UNIVERSAL: Algorithm-Substitution Impossibility (`-7`): `slice-eq?` is exact bytewise span equality, and a
    `tbsCertificate.signature` differing from the outer `signatureAlgorithm` ALWAYS fails closed with `-7`. -/
theorem x509_alg_substitution_impossibility_universal (buf : List Int)
    (tvp tbs_end osig_end cert_end flags max_exts : Int) (mt : List Int)
    (hm : 16 <= aI64VecLenTyped mt)
    (hver : 0 <= x509_checked_parse_version_typed buf tvp tbs_end flags)
    (hser : 0 <= x509_checked_validate_serial_typed buf
                  (x509_checked_version_next_typed buf tvp (x509_checked_parse_version_typed buf tvp tbs_end flags))
                  tbs_end flags)
    (htsig : 0 <= x509_checked_validate_alg_id_typed buf
                   (x509_checked_validate_serial_typed buf
                      (x509_checked_version_next_typed buf tvp (x509_checked_parse_version_typed buf tvp tbs_end flags))
                      tbs_end flags +
                    x509_checked_der_len_val_typed buf
                      (x509_checked_version_next_typed buf tvp
                        (x509_checked_parse_version_typed buf tvp tbs_end flags) + 1))
                   tbs_end)
    (hmis : x509_checked_slice_eq_p_typed buf
              (x509_checked_validate_serial_typed buf
                 (x509_checked_version_next_typed buf tvp (x509_checked_parse_version_typed buf tvp tbs_end flags))
                 tbs_end flags +
               x509_checked_der_len_val_typed buf
                 (x509_checked_version_next_typed buf tvp (x509_checked_parse_version_typed buf tvp tbs_end flags) + 1))
              (x509_checked_validate_alg_id_typed buf
                 (x509_checked_validate_serial_typed buf
                    (x509_checked_version_next_typed buf tvp (x509_checked_parse_version_typed buf tvp tbs_end flags))
                    tbs_end flags +
                  x509_checked_der_len_val_typed buf
                    (x509_checked_version_next_typed buf tvp
                      (x509_checked_parse_version_typed buf tvp tbs_end flags) + 1))
                 tbs_end)
              tbs_end osig_end = false) :
    x509_checked_x509_meta_rc_typed
      (x509_checked_validate_tbs_into_typed buf tvp tbs_end osig_end cert_end flags max_exts mt) = -7 /\
    (forall a ae b be : Int,
      x509_checked_slice_eq_p_typed buf a ae b be = true <->
        0 <= a /\ a <= ae /\ ae <= aU8VecLenTyped buf /\
        0 <= b /\ b <= be /\ be <= aU8VecLenTyped buf /\
        ae - a = be - b /\
        forall j : Int, 0 <= j -> j < ae - a ->
          x509_checked_get_u8_typed buf (a + j) = x509_checked_get_u8_typed buf (b + j)) := by
  refine And.intro ?_ (fun a ae b be => ?_)
  . unfold x509_checked_validate_tbs_into_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    rw [meta_fail_rc mt hm]
  . unfold x509_checked_slice_eq_p_typed; dsimp only; split
    . simp only [Bool.false_eq_true, false_iff]; omega
    . split
      . rename_i hbad; simp only [Bool.false_eq_true, false_iff]; simp only [lG] at *; omega
      . rename_i hok; simp only [lG] at *; rw [slice_eq_loop_iff]
        exact Iff.intro (fun hall => And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro
          (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) hall)))))))
          (fun h => h.2.2.2.2.2.2.2)

/-- UNIVERSAL: Version-Gated Optional Fields Rejection (`-8`): in v1
    `issuerUniqueID`/`subjectUniqueID`/`extensions`, in v2 `extensions`, and in v3 empty extensions are rejected. -/
theorem x509_v1_v2_version_gated_fields_universal (buf : List Int) (p tbs_end max_exts : Int)
    (hp : 0 <= p /\ p < tbs_end /\ tbs_end <= aU8VecLenTyped buf) :
    (x509_checked_get_u8_typed buf p = 129 ->
      x509_checked_validate_tbs_opt_typed buf p tbs_end 0 max_exts = -8) /\
    (x509_checked_get_u8_typed buf p = 130 ->
      x509_checked_validate_tbs_opt_typed buf p tbs_end 0 max_exts = -8) /\
    (x509_checked_get_u8_typed buf p = 163 ->
      x509_checked_validate_tbs_opt_typed buf p tbs_end 0 max_exts = -8) /\
    (x509_checked_get_u8_typed buf p = 163 ->
      x509_checked_validate_tbs_opt_typed buf p tbs_end 1 max_exts = -8) /\
    (p + 4 = tbs_end ->
      x509_checked_get_u8_typed buf p = 163 ->
      x509_checked_get_u8_typed buf (p + 1) = 2 ->
      x509_checked_get_u8_typed buf (p + 2) = 48 ->
      x509_checked_get_u8_typed buf (p + 3) = 0 ->
      x509_checked_validate_tbs_opt_typed buf p tbs_end 2 max_exts = -8) := by
  have := hp.2.1; have : Ne p tbs_end := by omega
  have : Not (p < 0) := by omega
  refine And.intro (fun h => ?_) (And.intro (fun h => ?_) (And.intro (fun h => ?_) (And.intro (fun h => ?_)
    (fun hlen h0 h1 h2 h3 => ?_)))) <;> unfold x509_checked_validate_tbs_opt_typed x509_checked_skip_unique_id_typed
  any_goals (simp only [lB, reduceIte, reduceDIte, Int.reduceEq, Int.reduceLT, *]; done)
  have : x509_checked_x509_der_read_len_typed buf (p + 1) tbs_end = p + 2 := by
    rw [der_read_len_short buf (p + 1) tbs_end (by omega) (by omega) hp.2.2 (by omega) (by omega)]; omega
  have := der_len_val_short buf (p + 1) (by omega)
  have : x509_checked_x509_der_read_tlv_typed buf (p + 2) tbs_end 48 (-8) = p + 4 := by
    rw [der_read_tlv_short buf (p + 2) tbs_end 48 (-8) (by omega) (by omega) hp.2.2 h2
      (by rw [show p + 2 + 1 = p + 3 by omega]; omega) (by rw [show p + 2 + 1 = p + 3 by omega]; omega)]; omega
  have : x509_checked_der_len_val_typed buf (p + 2 + 1) = 0 := by
    rw [show p + 2 + 1 = p + 3 by omega, der_len_val_short buf (p + 3) (by omega), h3]
  have : p + 2 + 2 = tbs_end := by omega
  have : p + 4 + 0 = tbs_end := by omega
  have : Not (p + 2 < 0) := by omega
  have : Not (p + 4 < 0) := by omega
  simp only [lB, reduceIte, reduceDIte, *]; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]

/-- UNIVERSAL: Strict RFC 5280 Sec. 4.1.2.2 `serialNumber` rules (`-9`): rejects negative, `0` unless
    `FLAG-ALLOW-ZERO-SERIAL`, non-minimal leading `0x00`, and DER INTEGER content beyond 20 octets. -/
theorem x509_serial_strict_universal (buf : List Int) (pos n flags : Int)
    (hsp : x509_checked_check_span_typed (aU8VecLenTyped buf) pos n = true) :
    (1 <= n -> 128 <= x509_checked_get_u8_typed buf pos ->
      x509_checked_x509_serial_content_ok_p_typed buf pos n flags = false) /\
    (n = 1 -> x509_checked_get_u8_typed buf pos = 0 ->
      x509_checked_x509_serial_content_ok_p_typed buf pos n flags =
        decide (Int.fmod (Int.fdiv flags 2) 2 = 1)) /\
    (2 <= n -> n <= 20 -> x509_checked_get_u8_typed buf pos = 0 -> x509_checked_get_u8_typed buf (pos + 1) < 128 ->
      x509_checked_x509_serial_content_ok_p_typed buf pos n flags = false) /\
    (21 <= n -> x509_checked_x509_serial_content_ok_p_typed buf pos n flags = false) := by
  repeat' apply And.intro
  all_goals (intros; try subst_vars)
  all_goals
    unfold x509_checked_x509_serial_content_ok_p_typed x509_checked_flag_set_p_typed
    (try simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]); (try simp only [lG]); try omega

/-- UNIVERSAL: RFC 5280 Sec. 4.1.2.5 Gregorian leap-year calendar exactness, pre-2050 `GeneralizedTime` rejection
    (`-10`), and inverted `notBefore > notAfter` impossibility (`-10`). -/
theorem x509_validity_inverted_and_calendar_universal :
    (forall year : Int,
      x509_checked_x509_days_in_month_typed year 2 =
        if (Int.fmod year 4 = 0 /\ Ne (Int.fmod year 100) 0) \/ Int.fmod year 400 = 0 then 29 else 28) /\
    (forall year m : Int, (m < 1 \/ m > 12) -> x509_checked_x509_days_in_month_typed year m = 0) /\
    (forall (buf : List Int) (pos : Int),
      let cc := x509_checked_parse_2d_typed buf pos
      let yy := x509_checked_parse_2d_typed buf (pos + 2)
      cc * 100 + yy < 2050 ->
      x509_checked_x509_parse_time_gen_typed buf pos 15 = -10) /\
    (forall nb_ts na_ts : Int, nb_ts > na_ts -> x509_checked_x509_encode_validity_size_typed nb_ts na_ts = -10) /\
    (forall (buf : List Int) (cert_end ver ser_vp ser_end tsig_end iss_end val_vp val_end tbs_end max_exts : Int)
       (mt : List Int),
      16 <= aI64VecLenTyped mt ->
      0 <= x509_checked_parse_time_tlv_typed buf val_vp val_end ->
      0 <= x509_checked_parse_time_tlv_typed buf (x509_checked_time_tlv_next_typed buf val_vp) val_end ->
      x509_checked_parse_time_tlv_typed buf val_vp val_end >
        x509_checked_parse_time_tlv_typed buf (x509_checked_time_tlv_next_typed buf val_vp) val_end ->
      x509_checked_x509_meta_rc_typed
        (x509_checked_validate_tbs_tail_into_typed buf cert_end ver ser_vp ser_end tsig_end iss_end
          val_vp val_end tbs_end max_exts mt) = -10) := by
  have := meta_fail_rc
  refine And.intro (fun _ => ?_) (And.intro (fun _ _ _ => ?_) (And.intro (fun _ _ => ?_) (And.intro (fun _ _ _ => ?_)
    (fun _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ => ?_))))
  . unfold x509_checked_x509_days_in_month_typed; (try simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *])
    (try simp only [lG]); try omega
  . unfold x509_checked_x509_days_in_month_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . dsimp only; intro; unfold x509_checked_x509_parse_time_gen_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . unfold x509_checked_x509_encode_validity_size_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . unfold x509_checked_validate_tbs_tail_into_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]

/-- UNIVERSAL: Strict `BasicConstraints` (`2.5.29.19`) rules (`-12`): `pathLenConstraint` without `cA = TRUE`,
    non-`0xFF` BOOLEAN, `pathLen` outside `0..64`, and the matching encoder size rules ALWAYS return `-12`. -/
theorem x509_basic_constraints_rules_universal (buf : List Int) (pos end_ : Int) :
    (forall (vp : Int),
      x509_checked_x509_der_read_tlv_typed buf pos end_ 48 (-12) = vp -> 0 <= vp ->
      vp + x509_checked_der_len_val_typed buf (pos + 1) = end_ -> Ne vp end_ ->
      Ne (x509_checked_get_u8_typed buf vp) 1 ->
      x509_checked_x509_validate_basic_constraints_typed buf pos end_ = -12) /\
    (forall (vp bvp : Int),
      x509_checked_x509_der_read_tlv_typed buf pos end_ 48 (-12) = vp -> 0 <= vp ->
      vp + x509_checked_der_len_val_typed buf (pos + 1) = end_ -> Ne vp end_ ->
      x509_checked_get_u8_typed buf vp = 1 ->
      x509_checked_x509_der_read_len_typed buf (vp + 1) end_ = bvp -> 0 <= bvp ->
      Ne (x509_checked_get_u8_typed buf bvp) 255 ->
      x509_checked_x509_validate_basic_constraints_typed buf pos end_ = -12) /\
    (forall (vp bvp ivp : Int),
      x509_checked_x509_der_read_tlv_typed buf pos end_ 48 (-12) = vp -> 0 <= vp ->
      vp + x509_checked_der_len_val_typed buf (pos + 1) = end_ -> Ne vp end_ ->
      x509_checked_get_u8_typed buf vp = 1 ->
      x509_checked_x509_der_read_len_typed buf (vp + 1) end_ = bvp -> 0 <= bvp ->
      x509_checked_der_len_val_typed buf (vp + 1) = 1 ->
      x509_checked_get_u8_typed buf bvp = 255 ->
      Ne (bvp + 1) end_ ->
      x509_checked_x509_der_read_tlv_typed buf (bvp + 1) end_ 2 (-12) = ivp -> 0 <= ivp ->
      x509_checked_der_len_val_typed buf (bvp + 1 + 1) = 1 ->
      ivp + 1 = end_ ->
      (x509_checked_get_u8_typed buf ivp < 0 \/ x509_checked_get_u8_typed buf ivp > 64) ->
      x509_checked_x509_validate_basic_constraints_typed buf pos end_ = -12) /\
    (forall pl : Int, Ne pl (-1) -> x509_checked_x509_encode_basic_constraints_size_typed false pl = -12) /\
    (forall pl : Int, (pl < -1 \/ pl > 64) -> x509_checked_x509_encode_basic_constraints_size_typed true pl = -12) := by
  repeat' apply And.intro
  all_goals
    intros; simp only [x509_checked_x509_validate_basic_constraints_typed,
      x509_checked_x509_encode_basic_constraints_size_typed]
    (try simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]); (try simp only [lG]); try omega

/-- UNIVERSAL: RFC 5280 CA & `KeyUsage` coherence + X.690 NamedBitList canonicality (`-13`):
    `keyCertSign` without `cA` or critical `BasicConstraints`, `pathLen` without
    `keyCertSign`, non-canonical/undefined KU bits, and bad KU encoder input ALWAYS fail. -/
theorem x509_key_cert_sign_without_ca_universal :
    (forall (ca_state ext_cnt ku_bits : Int) (sc bc : Bool),
      ca_state < 0 ->
      Int.fmod (Int.fdiv ku_bits 1024) 2 = 1 ->
      x509_checked_pack_ext_summary_typed ca_state ext_cnt ku_bits sc bc = -13) /\
    (forall (ca_state ext_cnt ku_bits : Int) (sc : Bool),
      Int.fmod (Int.fdiv ku_bits 1024) 2 = 1 ->
      x509_checked_pack_ext_summary_typed ca_state ext_cnt ku_bits sc false = -13) /\
    (forall (ca_state ext_cnt ku_bits : Int) (sc bc : Bool),
      0 <= ca_state -> ca_state <= 64 ->
      Ne (Int.fmod (Int.fdiv ku_bits 1024) 2) 1 ->
      x509_checked_pack_ext_summary_typed ca_state ext_cnt ku_bits sc bc = -13) /\
    (forall (buf : List Int) (pos end_ vp : Int),
      x509_checked_x509_der_read_tlv_typed buf pos end_ 3 (-13) = vp -> 0 <= vp ->
      x509_checked_der_len_val_typed buf (pos + 1) = 2 ->
      vp + 2 = end_ ->
      (x509_checked_get_u8_typed buf (vp + 1) <= 0 \/
       Ne (x509_checked_get_u8_typed buf vp)
         (x509_checked_ctz_byte_typed (x509_checked_get_u8_typed buf (vp + 1)))) ->
      x509_checked_x509_validate_key_usage_typed buf pos end_ = -13) /\
    (forall (buf : List Int) (pos end_ vp : Int),
      x509_checked_x509_der_read_tlv_typed buf pos end_ 3 (-13) = vp -> 0 <= vp ->
      x509_checked_der_len_val_typed buf (pos + 1) = 3 ->
      vp + 3 = end_ ->
      (Ne (x509_checked_get_u8_typed buf (vp + 2)) 128 \/
       Ne (x509_checked_get_u8_typed buf vp) 7) ->
      x509_checked_x509_validate_key_usage_typed buf pos end_ = -13) /\
    (forall ku : Int, (ku < 128 \/ ku > 65408 \/ Ne (Int.fmod ku 128) 0) ->
      x509_checked_x509_encode_key_usage_size_typed ku = -13) /\
    (forall (buf : List Int) (ovp ovl vvp ve ca ku : Int) (sc : Bool),
      x509_checked_oid_is_2_5_29_p_typed buf ovp ovl 19 = true ->
      0 <= x509_checked_x509_validate_basic_constraints_typed buf vvp ve ->
      x509_checked_validate_one_ext_payload_typed
        buf ovp ovl vvp ve false ca ku sc false =
        x509_checked_pack_ext_step_typed
          (x509_checked_x509_validate_basic_constraints_typed buf vvp ve)
          ku sc false) /\
    (forall (buf : List Int) (p end_ es ec me ca ku pr : Int) (sc bc : Bool)
      (rem : Int) (hrem : rem >= 0),
      Ne p end_ -> 0 < rem -> ec < me ->
      x509_checked_validate_ext_step_typed buf p end_ es ec ca ku sc bc = pr ->
      0 <= pr -> pr < 16777216 ->
      x509_checked_ext_next_pos_typed buf p end_ = end_ ->
      Int.fmod (Int.fdiv
        (Int.fmod (Int.fmod (Int.fmod pr 16777216) 8388608) 65536) 1024) 2 = 1 ->
      x509_checked_validate_exts_loop_typed
        buf p end_ es ec me ca ku sc bc rem hrem = -13) /\
    (x509_checked_validate_exts_loop_typed
       [48, 12, 6, 3, 85, 29, 19, 4, 5, 48, 3, 1, 1, 255,
        48, 14, 6, 3, 85, 29, 15, 1, 1, 255, 4, 4, 3, 2, 2, 4]
       0 30 0 0 8 (-1) 0 false false 9 (by omega) = -13 /\
     x509_checked_validate_exts_loop_typed
       [48, 14, 6, 3, 85, 29, 15, 1, 1, 255, 4, 4, 3, 2, 2, 4,
        48, 12, 6, 3, 85, 29, 19, 4, 5, 48, 3, 1, 1, 255]
       0 30 0 0 8 (-1) 0 false false 9 (by omega) = -13) /\
    -- Only BC may change the CA/pathLen code or its criticality bit. KeyUsage
    -- may replace KU, SAN may set its own bit, and other successes carry both.
    (forall (buf : List Int) (op ol vp ve ca ku : Int) (crit sc bc : Bool),
      x509_checked_oid_is_2_5_29_p_typed buf op ol 19 = false ->
      let step := x509_checked_validate_one_ext_payload_typed buf op ol vp ve crit ca ku sc bc
      0 <= step -> step =
        let pack := x509_checked_pack_ext_step_typed (x509_checked_ca_state_code_typed ca)
        if x509_checked_oid_is_2_5_29_p_typed buf op ol 15 then
          pack (x509_checked_x509_validate_key_usage_typed buf vp ve) sc bc
        else if x509_checked_oid_is_2_5_29_p_typed buf op ol 17 then
          pack ku (sc || crit) bc
        else pack ku sc bc) /\
    -- One unknown extension and no BC: the seed is non-CA, with count 1 and KU 0.
    x509_checked_validate_tbs_opt_typed
      [163, 14, 48, 12, 48, 10, 6, 3, 85, 29, 99, 4, 3, 159, 31, 0] 0 16 2 32 = 65536 := by
  have : x509_checked_ctz_byte_typed 128 = 7 := by decide
  refine And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_
    (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ ?_)))))))))
  . intros; unfold x509_checked_pack_ext_summary_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . intros; unfold x509_checked_pack_ext_summary_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . intros; unfold x509_checked_pack_ext_summary_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . intros; unfold x509_checked_x509_validate_key_usage_typed
    (try simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *])
    (try simp only [lG]); try omega
    repeat' (first | rfl | omega | ((try simp only [lG] at *); first | done | omega) |
      (simp only [*] at *; simp only [lG] at *; omega) | split)
  . intros; unfold x509_checked_x509_validate_key_usage_typed
    (try simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *])
    (try simp only [lG]); try omega
    repeat' (first | rfl | omega | ((try simp only [lG] at *); first | done | omega) |
      (simp only [*] at *; simp only [lG] at *; omega) | split)
  . intros; unfold x509_checked_x509_encode_key_usage_size_typed
    (try simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *])
    (try simp only [lG]); try omega
    repeat' (first | rfl | omega | ((try simp only [lG] at *); first | done | omega) |
      (simp only [*] at *; simp only [lG] at *; omega) | split)
  . intros; unfold x509_checked_validate_one_ext_payload_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . intro buf p end_ es ec me ca ku pr sc bc rem hrem hne hpos hlt hpr hpr0 hprhi hnxt hkcs
    have hdiv0 : Int.fdiv pr 16777216 = 0 := by rw [Int.fdiv_eq_ediv]; omega
    rw [x509_checked_validate_exts_loop_typed]
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    rw [x509_checked_validate_exts_loop_typed]
    unfold x509_checked_pack_ext_summary_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . decide +kernel
  . intro buf op ol vp ve ca ku crit sc bc hbc
    simp only [x509_checked_validate_one_ext_payload_typed, hbc, Bool.false_eq_true, reduceDIte]
    repeat' first | exact fun _ => rfl | (intro h; omega) | split
  . decide +kernel

/-- UNIVERSAL: Fail-closed critical-extension gate (`-14`), `ExtKeyUsage` (`-12`) &
    RFC 5280 Sec. 4.1 non-critical unknown extension DER framing (`der-read-ext-tag`,
    `validate-ext-der-tlv`, short and bounded 1..4-octet canonical high-tag forms). -/
theorem x509_unknown_critical_ext_universal :
    (forall (buf : List Int) (pos n : Int),
      x509_checked_x509_known_crit_oid_p_typed buf pos n = true <->
        n = 3 /\ x509_checked_check_span_typed (aU8VecLenTyped buf) pos 3 = true /\
        x509_checked_get_u8_typed buf pos = 85 /\
        x509_checked_get_u8_typed buf (pos + 1) = 29 /\
        (x509_checked_get_u8_typed buf (pos + 2) = 15 \/
         x509_checked_get_u8_typed buf (pos + 2) = 17 \/
         x509_checked_get_u8_typed buf (pos + 2) = 19 \/
         x509_checked_get_u8_typed buf (pos + 2) = 37)) /\
    (forall (buf : List Int) (ovp ovl vvp ve ca_state ku_bits : Int) (sc bc : Bool),
      x509_checked_x509_known_crit_oid_p_typed buf ovp ovl = false ->
      x509_checked_validate_one_ext_payload_typed
        buf ovp ovl vvp ve true ca_state ku_bits sc bc = -14) /\
    (forall (buf : List Int) (pos end_ vp : Int),
      x509_checked_x509_der_read_tlv_typed buf pos end_ 48 (-12) = vp -> 0 <= vp ->
      vp + x509_checked_der_len_val_typed buf (pos + 1) = end_ -> vp >= end_ ->
      x509_checked_x509_validate_eku_typed buf pos end_ = -12) /\
    (forall (buf : List Int) (pos end_ : Int),
      (pos < 0 \/ pos >= end_ \/ end_ > aU8VecLenTyped buf) ->
      x509_checked_validate_ext_der_tlv_typed buf pos end_ = -12) /\
    (forall (buf : List Int) (pos end_ lpos : Int),
      0 <= pos -> pos < end_ -> end_ <= aU8VecLenTyped buf ->
      x509_checked_der_read_ext_tag_typed buf pos end_ = lpos -> lpos < 0 ->
      x509_checked_validate_ext_der_tlv_typed buf pos end_ = lpos) /\
    (forall (buf : List Int) (pos end_ : Int),
      Ne (Int.fmod (x509_checked_get_u8_typed buf pos) 32) 31 ->
      x509_checked_der_tag_valid_p_typed (x509_checked_get_u8_typed buf pos) = false ->
      x509_checked_der_read_ext_tag_typed buf pos end_ = -12) /\
    (forall (buf : List Int) (pos end_ : Int),
      Int.fmod (x509_checked_get_u8_typed buf pos) 32 = 31 ->
      (x509_checked_get_u8_typed buf pos = 63 \/
       (pos + 1 < end_ /\
        (x509_checked_get_u8_typed buf (pos + 1) < 31 \/
         x509_checked_get_u8_typed buf (pos + 1) = 128)) \/
       (pos + 4 < end_ /\
        129 <= x509_checked_get_u8_typed buf (pos + 1) /\
        128 <= x509_checked_get_u8_typed buf (pos + 2) /\
        128 <= x509_checked_get_u8_typed buf (pos + 3) /\
        128 <= x509_checked_get_u8_typed buf (pos + 4))) ->
      x509_checked_der_read_ext_tag_typed buf pos end_ = -12) /\
    (forall (buf : List Int) (pos end_ : Int),
      Int.fmod (x509_checked_get_u8_typed buf pos) 32 = 31 ->
      Ne (x509_checked_get_u8_typed buf pos) 63 ->
      pos + 1 < end_ ->
      31 <= x509_checked_get_u8_typed buf (pos + 1) ->
      x509_checked_get_u8_typed buf (pos + 1) < 128 ->
      x509_checked_der_read_ext_tag_typed buf pos end_ = pos + 2) /\
    (forall (buf : List Int) (pos end_ lpos ivp : Int),
      0 <= pos -> pos < end_ -> end_ <= aU8VecLenTyped buf ->
      x509_checked_der_read_ext_tag_typed buf pos end_ = lpos -> 0 <= lpos ->
      x509_checked_x509_der_read_len_typed buf lpos end_ = ivp -> ivp < 0 ->
      x509_checked_validate_ext_der_tlv_typed buf pos end_ = ivp) /\
    (forall (buf : List Int) (pos end_ lpos ivp : Int),
      0 <= pos -> pos < end_ -> end_ <= aU8VecLenTyped buf ->
      x509_checked_der_read_ext_tag_typed buf pos end_ = lpos -> 0 <= lpos ->
      x509_checked_x509_der_read_len_typed buf lpos end_ = ivp -> 0 <= ivp ->
      (Ne (ivp + x509_checked_der_len_val_typed buf lpos) end_ \/
       (x509_checked_der_constructed_tag_p_typed
          (x509_checked_get_u8_typed buf pos) = false /\
        x509_checked_der_prim_val_ok_p_typed buf (x509_checked_get_u8_typed buf pos)
          ivp (x509_checked_der_len_val_typed buf lpos) = false)) ->
      x509_checked_validate_ext_der_tlv_typed buf pos end_ = -12) /\
    (forall (buf : List Int) (pos end_ lpos ivp : Int),
      0 <= pos -> pos < end_ -> end_ <= aU8VecLenTyped buf ->
      x509_checked_der_read_ext_tag_typed buf pos end_ = lpos -> 0 <= lpos ->
      x509_checked_x509_der_read_len_typed buf lpos end_ = ivp -> 0 <= ivp ->
      ivp + x509_checked_der_len_val_typed buf lpos = end_ ->
      x509_checked_der_constructed_tag_p_typed
        (x509_checked_get_u8_typed buf pos) = true ->
      x509_checked_validate_ext_der_tlv_typed buf pos end_ = 0) /\
    (forall (buf : List Int) (ovp ovl vvp ve ca_state ku_bits : Int) (sc bc : Bool),
      x509_checked_oid_is_2_5_29_p_typed buf ovp ovl 19 = false ->
      x509_checked_oid_is_2_5_29_p_typed buf ovp ovl 15 = false ->
      x509_checked_oid_is_2_5_29_p_typed buf ovp ovl 17 = false ->
      x509_checked_oid_is_2_5_29_p_typed buf ovp ovl 37 = false ->
      x509_checked_validate_ext_der_tlv_typed buf vvp ve < 0 ->
      x509_checked_validate_one_ext_payload_typed
        buf ovp ovl vvp ve false ca_state ku_bits sc bc =
        x509_checked_validate_ext_der_tlv_typed buf vvp ve) /\
    (x509_checked_validate_ext_der_tlv_typed [159, 31, 1, 170] 0 4 = 0 /\
     x509_checked_validate_ext_der_tlv_typed [191, 31, 2, 5, 0] 0 5 = 0 /\
     x509_checked_validate_ext_der_tlv_typed [31, 31, 1, 170] 0 4 = 0 /\
     x509_checked_validate_ext_der_tlv_typed [159, 129, 0, 1, 170] 0 5 = 0 /\
     x509_checked_validate_ext_der_tlv_typed [159, 129, 128, 0, 1, 170] 0 6 = 0 /\
     x509_checked_validate_ext_der_tlv_typed [127, 129, 128, 128, 0, 0] 0 6 = 0 /\
     x509_checked_validate_ext_der_tlv_typed [223, 127, 0] 0 3 = 0 /\
     x509_checked_validate_ext_der_tlv_typed [159, 129, 127, 0] 0 4 = 0 /\
     x509_checked_validate_ext_der_tlv_typed [159, 129, 128, 127, 0] 0 5 = 0 /\
     x509_checked_validate_ext_der_tlv_typed [159, 255, 255, 255, 127, 0] 0 6 = 0 /\
     x509_checked_validate_ext_der_tlv_typed [159, 30] 0 2 = -12 /\
     x509_checked_validate_ext_der_tlv_typed [159, 129, 128, 128, 128] 0 5 = -12 /\
     x509_checked_validate_ext_der_tlv_typed [159, 129, 127] 0 3 = -2 /\
     x509_checked_validate_ext_der_tlv_typed [159, 129, 128, 127] 0 4 = -2 /\
     x509_checked_validate_ext_der_tlv_typed [159, 255, 255, 255, 127] 0 5 = -2 /\
     x509_checked_validate_ext_der_tlv_typed [159] 0 1 = -2 /\
     x509_checked_validate_ext_der_tlv_typed [159, 129] 0 2 = -2 /\
     x509_checked_validate_ext_der_tlv_typed [159, 129, 128] 0 3 = -2 /\
     x509_checked_validate_ext_der_tlv_typed [159, 129, 128, 128] 0 4 = -2 /\
     x509_checked_validate_ext_der_tlv_typed [159, 31] 0 2 = -2 /\
     x509_checked_validate_ext_der_tlv_typed [63, 31, 0] 0 3 = -12 /\
     x509_checked_validate_ext_der_tlv_typed [159, 30, 0] 0 3 = -12 /\
     x509_checked_validate_ext_der_tlv_typed [159, 128, 31, 0] 0 4 = -12 /\
     x509_checked_validate_ext_der_tlv_typed [159, 129, 128, 128, 128, 0] 0 6 = -12 /\
     x509_checked_validate_ext_der_tlv_typed [159, 129, 128, 128, 128, 0, 0] 0 7 = -12 /\
     x509_checked_validate_ext_der_tlv_typed [159, 31, 128, 0, 0] 0 5 = -3 /\
     x509_checked_validate_ext_der_tlv_typed [159, 31, 1, 170, 0] 0 5 = -12) := by
  refine And.intro (fun buf pos n => ?_)
    (And.intro (fun _ _ _ _ _ _ _ _ _ _ => ?_)
    (And.intro (fun _ _ _ _ _ _ _ _ => ?_)
    (And.intro (fun buf pos end_ hbad => ?_)
    (And.intro (fun _ _ _ _ _ _ _ _ _ => ?_)
    (And.intro (fun _ _ _ _ _ => ?_)
    (And.intro (fun buf pos end_ h31 hbad => ?_)
    (And.intro ?_
    (And.intro (fun _ _ _ _ _ _ _ _ _ _ _ _ => ?_)
    (And.intro (fun buf pos end_ lpos ivp _ _ _ _ _ _ _ hbad => ?_)
    (And.intro (fun _ _ _ _ _ _ _ _ _ _ _ _ _ _ => ?_)
    (And.intro (fun _ _ _ _ _ _ _ _ _ _ _ _ _ _ => ?_) ?_)))))))))))
  . unfold x509_checked_x509_known_crit_oid_p_typed
    by_cases n = 3 <;>
      by_cases x509_checked_check_span_typed (aU8VecLenTyped buf) pos 3 = true <;>
      by_cases x509_checked_get_u8_typed buf pos = 85 <;>
      by_cases x509_checked_get_u8_typed buf (pos + 1) = 29 <;>
      (try simp only [lG] at *) <;> simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    generalize x509_checked_get_u8_typed buf (pos + 2) = x
    by_cases x = 15 <;> by_cases x = 17 <;> by_cases x = 19 <;> by_cases x = 37 <;>
      first | omega | simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . unfold x509_checked_validate_one_ext_payload_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . unfold x509_checked_x509_validate_eku_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . unfold x509_checked_validate_ext_der_tlv_typed
    rcases hbad with h | h | h <;>
      simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . unfold x509_checked_validate_ext_der_tlv_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . unfold x509_checked_der_read_ext_tag_typed
    dsimp only
    simp only [decide_false, Bool.not_false, Bool.false_eq_true, reduceDIte, *]
  . unfold x509_checked_der_read_ext_tag_typed
    dsimp only
    simp only [h31, decide_true, Bool.not_true, Bool.false_eq_true, reduceDIte]
    rcases hbad with h63 | h1p | h4p
    . simp only [h63, reduceDIte]
    . have hlt1 := h1p.1; have h1 := h1p.2
      by_cases h63 : x509_checked_get_u8_typed buf pos = 63
      . simp only [h63, reduceDIte]
      . simp only [h63, show Not (pos + 1 >= end_) by omega, reduceDIte]
        rcases h1 with h1 | h1
        . simp only [h1, decide_true, Bool.true_or, reduceDIte]
        . simp only [h1, decide_true, Bool.or_true, reduceDIte]
    . have hlt4 := h4p.1; have h1 := h4p.2.1; have h2 := h4p.2.2.1
      have h3 := h4p.2.2.2.1; have h4 := h4p.2.2.2.2
      by_cases h63 : x509_checked_get_u8_typed buf pos = 63
      . simp only [h63, reduceDIte]
      . simp only [h63, show Not (pos + 1 >= end_) by omega,
          show Not (x509_checked_get_u8_typed buf (pos + 1) < 31) by omega,
          show Not (x509_checked_get_u8_typed buf (pos + 1) = 128) by omega,
          show Not (x509_checked_get_u8_typed buf (pos + 1) < 128) by omega,
          show Not (pos + 2 >= end_) by omega,
          show Not (x509_checked_get_u8_typed buf (pos + 2) < 128) by omega,
          show Not (pos + 3 >= end_) by omega,
          show Not (x509_checked_get_u8_typed buf (pos + 3) < 128) by omega,
          show Not (pos + 4 >= end_) by omega,
          show Not (x509_checked_get_u8_typed buf (pos + 4) < 128) by omega,
          decide_false, Bool.or_self, Bool.false_eq_true, reduceDIte]
  . intro buf pos end_ h31 h63 hlt1 hlo hhi
    unfold x509_checked_der_read_ext_tag_typed
    dsimp only
    simp only [h31, h63, show Not (pos + 1 >= end_) by omega,
      show Not (x509_checked_get_u8_typed buf (pos + 1) < 31) by omega,
      show Not (x509_checked_get_u8_typed buf (pos + 1) = 128) by omega,
      hhi, decide_true, decide_false, Bool.not_true, Bool.or_self,
      Bool.false_eq_true, reduceDIte]
  . unfold x509_checked_validate_ext_der_tlv_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . unfold x509_checked_validate_ext_der_tlv_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    rcases hbad with h | h
    . simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    . have hnc := h.1; have hpf := h.2
      split <;> simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . unfold x509_checked_validate_ext_der_tlv_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . unfold x509_checked_validate_one_ext_payload_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . decide +kernel

private theorem san_dns_ok_bad (buf : List Int) (i end_ idx rem : Int) (h : rem >= 0) (hi : i <= idx) (he : idx < end_)
    (hlt : idx - i < rem) (hb : x509_checked_san_dns_char_p_typed (x509_checked_get_u8_typed buf idx) = false) :
    x509_checked_san_dns_ok_loop_typed buf i end_ rem h = false := by
  generalize hk : rem.toNat = k; induction k generalizing i rem <;> rw [x509_checked_san_dns_ok_loop_typed]
  . omega
  . by_cases heq : i = idx
    . subst heq; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    . simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]

private theorem str_bytes_bad (buf : List Int) (tag i end_ idx rem : Int) (h : rem >= 0) (hi : i <= idx)
    (he : idx < end_) (hlt : idx - i < rem)
    (hb : x509_checked_str_byte_ok_p_typed tag (x509_checked_get_u8_typed buf idx) = false) :
    x509_checked_str_bytes_ok_loop_typed buf tag i end_ rem h = false := by
  generalize hk : rem.toNat = k; induction k generalizing i rem <;> rw [x509_checked_str_bytes_ok_loop_typed]
  . omega
  . by_cases heq : i = idx
    . subst heq; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    . simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]

/-- UNIVERSAL: Anti-CVE-2009-2408 `SubjectAltName` exact `GeneralName` tag whitelist, `rfc822`/`dNS`/`URI` NUL/CTL
    impossibility, `iPAddress` `{4, 16}`, and deep constructed `0xA0`/`0xA3`/`0xA4`/`0xA5` validation (`-15`). -/
theorem x509_san_nul_cve_2009_2408_and_ip_universal :
    (forall tag : Int,
      x509_checked_san_tag_valid_p_typed tag = true <->
        tag = 129 \/ tag = 130 \/ tag = 134 \/ tag = 135 \/ tag = 136 \/
        tag = 160 \/ tag = 163 \/ tag = 164 \/ tag = 165) /\
    (forall (buf : List Int) (p end_ rem : Int) (hrem : rem >= 0),
      Ne p end_ -> 0 < rem ->
      (x509_checked_get_u8_typed buf p = 162 \/ x509_checked_get_u8_typed buf p = 167 \/
       x509_checked_san_tag_valid_p_typed (x509_checked_get_u8_typed buf p) = false) ->
      x509_checked_san_loop_typed buf p end_ rem hrem = -15) /\
    (forall (buf : List Int) (i end_ idx : Int) (hi : i <= idx) (hend : idx < end_),
      (x509_checked_get_u8_typed buf idx = 0 \/ x509_checked_get_u8_typed buf idx < 33 \/
        x509_checked_get_u8_typed buf idx > 126) ->
      x509_checked_san_dns_ok_loop_typed buf i end_ (end_ - i) (by omega) = false) /\
    (forall (buf : List Int) (p end_ rem gvp : Int) (hrem : rem >= 0),
      Ne p end_ -> 0 < rem ->
      (x509_checked_get_u8_typed buf p = 129 \/ x509_checked_get_u8_typed buf p = 130 \/
        x509_checked_get_u8_typed buf p = 134) ->
      x509_checked_x509_der_read_len_typed buf (p + 1) end_ = gvp -> 0 <= gvp ->
      (x509_checked_der_len_val_typed buf (p + 1) <= 0 \/
       exists idx : Int, gvp <= idx /\ idx < gvp + x509_checked_der_len_val_typed buf (p + 1) /\
         (x509_checked_get_u8_typed buf idx = 0 \/ x509_checked_get_u8_typed buf idx < 33 \/
          x509_checked_get_u8_typed buf idx > 126)) ->
      x509_checked_san_loop_typed buf p end_ rem hrem = -15) /\
    (forall (buf : List Int) (p end_ rem gvp : Int) (hrem : rem >= 0),
      Ne p end_ -> 0 < rem ->
      x509_checked_get_u8_typed buf p = 135 ->
      x509_checked_x509_der_read_len_typed buf (p + 1) end_ = gvp -> 0 <= gvp ->
      Ne (x509_checked_der_len_val_typed buf (p + 1)) 4 ->
      Ne (x509_checked_der_len_val_typed buf (p + 1)) 16 ->
      x509_checked_san_loop_typed buf p end_ rem hrem = -15) /\
    (forall (dns : List Int) (pos n dst_len dst_off idx : Int),
      x509_checked_check_span_typed (aU8VecLenTyped dns) pos n = true ->
      0 <= dst_len -> 0 <= dst_off -> dst_off <= dst_len ->
      pos <= idx -> idx < pos + n ->
      x509_checked_get_u8_typed dns idx = 0 ->
      x509_checked_x509_encode_san_dns_check_typed dns pos n dst_len dst_off = -15) /\
    (forall (buf : List Int) (gvp gvl ge : Int),
      Ne (x509_checked_validate_name_typed buf gvp ge false) ge ->
      x509_checked_validate_san_entry_typed buf 164 gvp gvl ge = -15) /\
    (forall (buf : List Int) (pos end_ ovp : Int),
      x509_checked_x509_der_read_tlv_typed buf pos end_ 6 (-15) = ovp -> 0 <= ovp ->
      ovp + x509_checked_der_len_val_typed buf (pos + 1) = end_ ->
      x509_checked_validate_san_othername_typed buf pos end_ = -15) /\
    (forall (buf : List Int) (gvp gvl ge : Int),
      x509_checked_validate_san_entry_typed buf 165 gvp gvl ge =
        x509_checked_validate_san_ediparty_typed buf gvp ge) /\
    (forall (buf : List Int) (pos end_ : Int),
      pos = end_ ->
      x509_checked_validate_san_ediparty_typed buf pos end_ = -15) /\
    (forall (buf : List Int) (p cur d e1 e2 e3 e4 err rem vp : Int) (hrem : rem >= 0),
      Ne p cur -> 0 < rem ->
      x509_checked_der_tag_valid_p_typed (x509_checked_get_u8_typed buf p) = true ->
      x509_checked_x509_der_read_len_typed buf (p + 1) cur = vp -> 0 <= vp ->
      x509_checked_der_constructed_tag_p_typed (x509_checked_get_u8_typed buf p) = true ->
      4 <= d ->
      x509_checked_der_canon_tlvs_loop_typed buf p cur d e1 e2 e3 e4 err rem hrem = err) /\
    (forall (buf : List Int) (p cur d e1 e2 e3 e4 err rem vp : Int) (hrem : rem >= 0),
      Ne p cur -> (hpos : 0 < rem) ->
      x509_checked_der_tag_valid_p_typed (x509_checked_get_u8_typed buf p) = true ->
      x509_checked_x509_der_read_len_typed buf (p + 1) cur = vp -> 0 <= vp ->
      x509_checked_der_constructed_tag_p_typed (x509_checked_get_u8_typed buf p) = true ->
      d < 4 -> 0 < x509_checked_der_len_val_typed buf (p + 1) ->
      x509_checked_der_canon_tlvs_loop_typed buf p cur d e1 e2 e3 e4 err rem hrem =
        x509_checked_der_canon_tlvs_loop_typed buf vp (vp + x509_checked_der_len_val_typed buf (p + 1))
          (d + 1) cur e1 e2 e3 err (rem - 1) (by omega)) /\
    (forall (buf : List Int) (vp : Int),
      Ne (x509_checked_get_u8_typed buf vp) 0 ->
      Ne (x509_checked_get_u8_typed buf vp) 255 ->
      x509_checked_der_prim_val_ok_p_typed buf 1 vp 1 = false) /\
    (forall (buf : List Int) (vp vl idx : Int),
      0 <= vl -> vp <= idx -> idx < vp + vl ->
      (x509_checked_get_u8_typed buf idx = 64 \/ x509_checked_get_u8_typed buf idx < 32) ->
      x509_checked_der_prim_val_ok_p_typed buf 19 vp vl = false) /\
    (x509_checked_x509_validate_san_typed [48, 4, 164, 2, 5, 0] 0 6 = -15 /\
     x509_checked_x509_validate_san_typed [48, 6, 164, 4, 48, 2, 49, 128] 0 8 = -15 /\
     x509_checked_x509_validate_san_typed [48, 4, 160, 2, 5, 0] 0 6 = -15 /\
     x509_checked_x509_validate_san_typed [48, 6, 160, 4, 48, 2, 0, 0] 0 8 = -15 /\
     x509_checked_x509_validate_san_typed [48, 7, 160, 5, 6, 3, 85, 4, 3] 0 9 = -15 /\
     x509_checked_x509_validate_san_typed [48, 10, 160, 8, 6, 1, 42, 160, 3, 1, 1, 1] 0 12 = -15 /\
     x509_checked_x509_validate_san_typed [48, 5, 165, 3, 1, 1, 0] 0 7 = -15 /\
     x509_checked_x509_validate_san_typed [48, 7, 165, 5, 161, 3, 19, 1, 64] 0 9 = -15 /\
     x509_checked_x509_validate_san_typed [48, 8, 165, 6, 160, 4, 12, 2, 111, 107] 0 10 = -15 /\
     x509_checked_x509_validate_san_typed [48, 8, 163, 6, 48, 4, 48, 2, 0, 0] 0 10 = -15 /\
     x509_checked_x509_validate_san_typed [48, 8, 163, 6, 48, 4, 48, 128, 0, 0] 0 10 = -3 /\
     x509_checked_x509_validate_san_typed [48, 12, 163, 10, 48, 8, 48, 6, 48, 4, 48, 2, 48, 0] 0 14 = -15 /\
     x509_checked_x509_validate_san_typed [48, 7, 165, 5, 161, 3, 20, 1, 255] 0 9 = -15 /\
     x509_checked_x509_validate_san_typed [48, 7, 165, 5, 161, 3, 20, 1, 161] 0 9 = 0 /\
     x509_checked_x509_validate_san_typed [48, 8, 165, 6, 161, 4, 30, 2, 216, 0] 0 10 = -15 /\
     x509_checked_x509_validate_san_typed [48, 8, 165, 6, 161, 4, 30, 2, 0, 233] 0 10 = 0 /\
     x509_checked_x509_validate_san_typed [48, 10, 165, 8, 161, 6, 28, 4, 0, 17, 0, 0] 0 12 = -15 /\
     x509_checked_x509_validate_san_typed [48, 10, 165, 8, 161, 6, 28, 4, 0, 0, 216, 0] 0 12 = -15 /\
     x509_checked_x509_validate_san_typed [48, 10, 165, 8, 161, 6, 28, 4, 0, 1, 246, 0] 0 12 = 0 /\
     x509_checked_x509_validate_san_typed [48, 9, 160, 7, 6, 1, 42, 160, 2, 15, 0] 0 11 = -15 /\
     x509_checked_x509_validate_san_typed [48, 9, 160, 7, 6, 1, 42, 160, 2, 10, 0] 0 11 = -15 /\
     x509_checked_x509_validate_san_typed [48, 10, 160, 8, 6, 1, 42, 160, 3, 10, 1, 0] 0 12 = 0 /\
     x509_checked_x509_validate_san_typed [48, 10, 160, 8, 6, 1, 42, 160, 3, 18, 1, 65] 0 12 = -15 /\
     x509_checked_x509_validate_san_typed [48, 11, 160, 9, 6, 1, 42, 160, 4, 18, 2, 49, 32] 0 13 = 0 /\
     x509_checked_x509_validate_san_typed [48, 7, 165, 5, 161, 3, 20, 1, 193] 0 9 = -15 /\
     x509_checked_x509_validate_san_typed [48, 7, 165, 5, 161, 3, 20, 1, 35] 0 9 = -15 /\
     x509_checked_x509_validate_san_typed [48, 8, 165, 6, 161, 4, 20, 2, 193, 97] 0 10 = 0 /\
     x509_checked_x509_validate_san_typed [48, 11, 160, 9, 6, 1, 42, 160, 4, 13, 2, 128, 1] 0 13 = -15 /\
     x509_checked_x509_validate_san_typed [48, 11, 160, 9, 6, 1, 42, 160, 4, 13, 2, 1, 2] 0 13 = 0 /\
     x509_checked_x509_validate_san_typed
       [48, 24, 160, 22, 6, 1, 42, 160, 17, 24, 15, 50, 48, 50, 52, 48, 50, 50, 57, 48, 48, 48, 48, 48, 48, 90]
       0 26 = 0) := by
  have dns_char_bad : forall x : Int, (x = 0 \/ x < 33 \/ x > 126) -> x509_checked_san_dns_char_p_typed x = false := by
    intro x h; unfold x509_checked_san_dns_char_p_typed; simp only [lG]; omega
  refine And.intro (fun tag => ?_) (And.intro (fun buf p end_ rem hrem hne hpos hbadt => ?_)
    (And.intro (fun buf i end_ idx hi hend hbad => ?_)
    (And.intro (fun buf p end_ rem gvp hrem hne hpos ht hgvp hgvp0 hc => ?_)
    (And.intro (fun buf p end_ rem gvp hrem hne hpos ht hgvp hgvp0 h4 h16 => ?_)
    (And.intro (fun dns pos n dl doff idx hsp hdl hdo hle hi hend hnul => ?_) (And.intro (fun buf gvp gvl ge hne => ?_)
    (And.intro (fun buf pos end_ ovp hovp hovp0 hoe => ?_) (And.intro (fun buf gvp gvl ge => ?_)
    (And.intro (fun buf pos end_ heq => ?_)
    (And.intro (fun buf p cur d e1 e2 e3 e4 err rem vp hrem hne hpos htv hvp hvp0
      hcon hd => ?_) (And.intro (fun buf p cur d e1 e2 e3 e4 err rem vp hrem hne hpos htv hvp hvp0 hcon hd hvl => ?_)
    (And.intro (fun buf vp hb0 hb255 => ?_) (And.intro (fun buf vp vl idx hvl hi hend hbad => ?_) ?_)))))))))))))
  . unfold x509_checked_san_tag_valid_p_typed; simp only [lG]; omega
  . have : x509_checked_san_tag_valid_p_typed (x509_checked_get_u8_typed buf p) = false := by
      rcases hbadt with h | h | h <;> first | (rw [h]; decide) | exact h
    rw [x509_checked_san_loop_typed]; unfold x509_checked_san_step_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . exact san_dns_ok_bad buf i end_ idx (end_ - i) _ hi hend (by omega) (dns_char_bad _ hbad)
  . have : x509_checked_san_str_tag_p_typed (x509_checked_get_u8_typed buf p) = true := by
      rcases ht with h | h | h <;> (rw [h]; decide)
    have : x509_checked_san_tag_valid_p_typed (x509_checked_get_u8_typed buf p) = true := by
      rcases ht with h | h | h <;> (rw [h]; decide)
    rw [x509_checked_san_loop_typed]; unfold x509_checked_san_step_typed x509_checked_validate_san_entry_typed
      x509_checked_san_dns_len_ok_p_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    rcases hc with h | h
    . simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    . cases h with | intro idx h =>
      have := fun h' => san_dns_ok_bad buf gvp _ idx (x509_checked_der_len_val_typed buf (p + 1)) h' h.1 h.2.1
        (by omega) (dns_char_bad _ h.2.2)
      simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . have : x509_checked_san_tag_valid_p_typed 135 = true := by decide
    have : x509_checked_san_str_tag_p_typed 135 = false := by decide
    rw [x509_checked_san_loop_typed]; unfold x509_checked_san_step_typed x509_checked_validate_san_entry_typed
      x509_checked_san_ip_len_ok_p_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . have := fun h' => san_dns_ok_bad dns pos (pos + n) idx n h' hi hend (by omega) (dns_char_bad _ (Or.inl hnul))
    unfold x509_checked_x509_encode_san_dns_check_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . have : x509_checked_san_str_tag_p_typed 164 = false := by decide
    unfold x509_checked_validate_san_entry_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . unfold x509_checked_validate_san_othername_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . have : x509_checked_san_str_tag_p_typed 165 = false := by decide
    unfold x509_checked_validate_san_entry_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . subst heq; unfold x509_checked_validate_san_ediparty_typed
    (try simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]); (try simp only [lG]); try omega
  . rw [x509_checked_der_canon_tlvs_loop_typed]; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . rw [x509_checked_der_canon_tlvs_loop_typed]; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . unfold x509_checked_der_prim_val_ok_p_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . have : x509_checked_str_byte_ok_p_typed 19 (x509_checked_get_u8_typed buf idx) = false := by
      unfold x509_checked_str_byte_ok_p_typed x509_checked_printable_char_p_typed
      (try simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]); (try simp only [lG]); try omega
    have := fun h' => str_bytes_bad buf 19 vp (vp + vl) idx vl h' hi hend (by omega) this
    have : x509_checked_der_oid_tag_p_typed 19 = false := by decide
    have : x509_checked_der_str_tag_p_typed 19 = true := by decide
    unfold x509_checked_der_prim_val_ok_p_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . decide +kernel

private theorem utf8_step_cannot_cover_bad (buf : List Int) (i end_ idx : Int) (hi : i <= idx) (hend : idx < end_)
    (hbad : x509_checked_get_u8_typed buf idx = 0 \/ x509_checked_get_u8_typed buf idx = 192 \/
      x509_checked_get_u8_typed buf idx = 193) :
    x509_checked_utf8_step_len_typed buf i end_ <= 0 \/
      (1 <= x509_checked_utf8_step_len_typed buf i end_ /\ i + x509_checked_utf8_step_len_typed buf i end_ <= idx) := by
  generalize hs : x509_checked_utf8_step_len_typed buf i end_ = s
  unfold x509_checked_utf8_step_len_typed x509_checked_utf8_cont_p_typed at hs; dsimp only at hs
  by_cases heq : i = idx
  . subst heq
    have hn : forall b : Int, (b = 0 \/ b = 192 \/ b = 193) -> ((decide (b >= 1) && decide (b <= 127)) = false) /\
        ((decide (b >= 194) && decide (b <= 223)) = false) /\ ((decide (b >= 224) && decide (b <= 239)) = false) /\
        ((decide (b >= 240) && decide (b <= 244)) = false) := by
      intro b hb; rcases hb with rfl | rfl | rfl <;> decide
    have hn := hn _ hbad
    simp only [hn.1, hn.2.1, hn.2.2.1, hn.2.2.2, Bool.false_eq_true, reduceDIte] at hs; omega
  . repeat (first
      | (exfalso; exact Bool.false_ne_true (by assumption))
      | split at hs
      | (left; omega)
      | (right; simp only [Bool.and_eq_true, decide_eq_true_eq] at *
         by_cases h1 : i + 1 = idx; (rw [<- h1] at hbad; omega)
         by_cases h2 : i + 2 = idx; (rw [<- h2] at hbad; omega)
         by_cases h3 : i + 3 = idx; (rw [<- h3] at hbad; omega)
         omega))

private theorem utf8_no_nul_bad (buf : List Int) (i end_ idx rem : Int) (h : rem >= 0) (hi : i <= idx)
    (he : idx < end_) (hlt : idx - i < rem)
    (hbad : x509_checked_get_u8_typed buf idx = 0 \/ x509_checked_get_u8_typed buf idx = 192 \/
      x509_checked_get_u8_typed buf idx = 193) :
    x509_checked_utf8_no_nul_loop_typed buf i end_ rem h = false := by
  generalize hk : rem.toNat = k; induction k generalizing i rem <;> rw [x509_checked_utf8_no_nul_loop_typed]
  . omega
  . have := utf8_step_cannot_cover_bad buf i end_ idx hi he hbad
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]

private theorem t61_nul (buf : List Int) (i end_ idx rem : Int) (h : rem >= 0) (hi : i <= idx) (he : idx < end_)
    (hlt : idx - i < rem) (h0 : x509_checked_get_u8_typed buf idx = 0) :
    x509_checked_t61_seq_ok_loop_typed buf i end_ rem h = false := by
  have : x509_checked_t61_byte_ok_p_typed 0 = false := by decide
  generalize hk : rem.toNat = k; induction k generalizing i rem <;> rw [x509_checked_t61_seq_ok_loop_typed]
  . omega
  . by_cases heq : i = idx
    . subst heq; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    . by_cases heq1 : idx = i + 1
      . subst heq1; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
      . simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]

private theorem tag_constr_bad (tag : Int) (h1 : 32 <= tag) (h2 : tag < 64) (h3 : Ne tag 48) (h4 : Ne tag 49) :
    x509_checked_der_tag_valid_p_typed tag = false := by
  unfold x509_checked_der_tag_valid_p_typed; (try simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *])
  (try simp only [lG]); try omega

/-- UNIVERSAL: Strict O(n) DER `Name` + RFC 5280 + Anti-CVE-2009-2408 subject CN NUL, constructed universal
    primitive rejection, overlong UTF-8 NUL impossibility, and canonical DER `SET OF` order (`-5`). -/
theorem x509_name_and_alg_id_strict_universal :
    (forall (buf : List Int) (pos end_ vp : Int),
      x509_checked_x509_der_read_tlv_typed buf pos end_ 48 (-5) = vp -> 0 <= vp ->
      x509_checked_der_len_val_typed buf (pos + 1) = 0 ->
      x509_checked_validate_name_typed buf pos end_ false = -5) /\
    (forall (buf : List Int) (ce ver sv se te ie vv ve tbe me : Int) (mt : List Int),
      16 <= aI64VecLenTyped mt ->
      0 <= x509_checked_parse_time_tlv_typed buf vv ve ->
      0 <= x509_checked_parse_time_tlv_typed buf (x509_checked_time_tlv_next_typed buf vv) ve ->
      x509_checked_time_tlv_next_typed buf (x509_checked_time_tlv_next_typed buf vv) = ve ->
      x509_checked_parse_time_tlv_typed buf vv ve <=
        x509_checked_parse_time_tlv_typed buf (x509_checked_time_tlv_next_typed buf vv) ve ->
      0 <= x509_checked_validate_name_typed buf ve tbe true ->
      0 <= x509_checked_validate_spki_typed buf (x509_checked_validate_name_typed buf ve tbe true) tbe ->
      0 <= x509_checked_validate_tbs_opt_typed buf
            (x509_checked_validate_spki_typed buf (x509_checked_validate_name_typed buf ve tbe true) tbe)
            tbe ver me ->
      x509_checked_der_len_val_typed buf (ve + 1) = 0 ->
      Ne (Int.fdiv (x509_checked_validate_tbs_opt_typed buf
            (x509_checked_validate_spki_typed buf (x509_checked_validate_name_typed buf ve tbe true) tbe)
            tbe ver me) 536870912) 1 ->
      x509_checked_x509_meta_rc_typed
        (x509_checked_validate_tbs_tail_into_typed buf ce ver sv se te ie vv ve tbe me mt) = -5) /\
    (forall (buf : List Int) (tag vp vl idx : Int),
      (tag = 7 \/ tag = 12 \/ tag = 19 \/ tag = 20 \/ tag = 21 \/
       tag = 22 \/ tag = 25 \/ tag = 26 \/ tag = 27) ->
      0 <= vl -> vp <= idx -> idx < vp + vl ->
      x509_checked_get_u8_typed buf idx = 0 ->
      x509_checked_name_val_ok_p_typed buf tag vp vl = false) /\
    (forall (buf : List Int) (vp vl idx : Int),
      0 <= vl -> vp <= idx -> idx < vp + vl ->
      (x509_checked_get_u8_typed buf idx = 192 \/ x509_checked_get_u8_typed buf idx = 193) ->
      x509_checked_name_val_ok_p_typed buf 12 vp vl = false) /\
    (forall tag : Int,
      ((32 <= tag /\ tag < 64 /\ Ne tag 48 /\ Ne tag 49) \/
       tag = 8 \/ tag = 11 \/ tag = 15 \/ tag = 16 \/ tag = 17 \/ tag = 29) ->
      x509_checked_der_tag_valid_p_typed tag = false) /\
    (forall (buf : List Int) (vp vl : Int),
      (Ne vl 13 \/ Ne (x509_checked_get_u8_typed buf (vp + 12)) 90) ->
      x509_checked_der_prim_val_ok_p_typed buf 23 vp vl = false) /\
    (forall (buf : List Int) (vp vl : Int),
      (vl < 15 \/ Ne (x509_checked_get_u8_typed buf (vp + vl - 1)) 90 \/
       vl = 16 \/
       (vl >= 17 /\ (Ne (x509_checked_get_u8_typed buf (vp + 14)) 46 \/
                     x509_checked_get_u8_typed buf (vp + vl - 2) = 48 \/
                     exists idx : Int, vp + 15 <= idx /\ idx < vp + vl - 1 /\
                       x509_checked_ascii_digit_p_typed
                         (x509_checked_get_u8_typed buf idx) = false))) ->
      x509_checked_der_prim_val_ok_p_typed buf 24 vp vl = false) /\
    (forall (buf : List Int) (tag vp vl : Int),
      (tag = 2 \/ tag = 10) ->
      (vl = 0 \/
       (2 <= vl /\
        ((x509_checked_get_u8_typed buf vp = 0 /\ x509_checked_get_u8_typed buf (vp + 1) < 128) \/
         (x509_checked_get_u8_typed buf vp = 255 /\ x509_checked_get_u8_typed buf (vp + 1) >= 128)))) ->
      x509_checked_der_prim_val_ok_p_typed buf tag vp vl = false) /\
    (forall (buf : List Int) (vp : Int),
      ((x509_checked_get_u8_typed buf vp = 0 /\ x509_checked_get_u8_typed buf (vp + 1) = 0) \/
       (216 <= x509_checked_get_u8_typed buf vp /\ x509_checked_get_u8_typed buf vp <= 223)) ->
      x509_checked_der_prim_val_ok_p_typed buf 30 vp 2 = false) /\
    (forall (buf : List Int) (vp : Int),
      (Ne (x509_checked_get_u8_typed buf vp) 0 \/
       x509_checked_get_u8_typed buf (vp + 1) > 16 \/
       (x509_checked_get_u8_typed buf (vp + 1) = 0 /\
        x509_checked_get_u8_typed buf (vp + 2) = 0 /\
        x509_checked_get_u8_typed buf (vp + 3) = 0) \/
       (x509_checked_get_u8_typed buf (vp + 1) = 0 /\
        216 <= x509_checked_get_u8_typed buf (vp + 2) /\
        x509_checked_get_u8_typed buf (vp + 2) <= 223)) ->
      x509_checked_der_prim_val_ok_p_typed buf 28 vp 4 = false) /\
    (forall (buf : List Int) (pos end_ vp ovp : Int),
      x509_checked_x509_der_read_tlv_typed buf pos end_ 48 (-5) = vp -> 0 <= vp ->
      let ae := vp + x509_checked_der_len_val_typed buf (pos + 1)
      x509_checked_x509_der_read_tlv_typed buf vp ae 6 (-5) = ovp -> 0 <= ovp ->
      let oe := ovp + x509_checked_der_len_val_typed buf (vp + 1)
      x509_checked_der_oid_valid_p_typed buf ovp oe = true -> Ne oe ae ->
      (x509_checked_get_u8_typed buf oe = 0 \/ x509_checked_get_u8_typed buf oe = 32 \/
       x509_checked_get_u8_typed buf oe = 37 \/ x509_checked_get_u8_typed buf oe = 44 \/
       (32 <= x509_checked_get_u8_typed buf oe /\ x509_checked_get_u8_typed buf oe < 64 /\
        Ne (x509_checked_get_u8_typed buf oe) 48 /\ Ne (x509_checked_get_u8_typed buf oe) 49) \/
       Int.fmod (x509_checked_get_u8_typed buf oe) 32 = 31) ->
      x509_checked_validate_alg_id_typed buf pos end_ = -5) /\
    (forall (buf : List Int) (pos end_ vp ovp pvp : Int),
      x509_checked_x509_der_read_tlv_typed buf pos end_ 48 (-5) = vp -> 0 <= vp ->
      let ae := vp + x509_checked_der_len_val_typed buf (pos + 1)
      x509_checked_x509_der_read_tlv_typed buf vp ae 6 (-5) = ovp -> 0 <= ovp ->
      let oe := ovp + x509_checked_der_len_val_typed buf (vp + 1)
      x509_checked_der_oid_valid_p_typed buf ovp oe = true -> Ne oe ae ->
      x509_checked_get_u8_typed buf oe = 5 ->
      x509_checked_x509_der_read_len_typed buf (oe + 1) ae = pvp -> 0 <= pvp ->
      Ne (x509_checked_der_len_val_typed buf (oe + 1)) 0 ->
      x509_checked_validate_alg_id_typed buf pos end_ = -5) /\
    (forall (buf : List Int) (p end_ avp ovp : Int),
      x509_checked_x509_der_read_tlv_typed buf p end_ 48 (-5) = avp -> 0 <= avp ->
      let ae := avp + x509_checked_der_len_val_typed buf (p + 1)
      x509_checked_x509_der_read_tlv_typed buf avp ae 6 (-5) = ovp -> 0 <= ovp ->
      let oe := ovp + x509_checked_der_len_val_typed buf (avp + 1)
      x509_checked_der_oid_valid_p_typed buf ovp oe = true -> oe < ae ->
      32 <= x509_checked_get_u8_typed buf oe -> x509_checked_get_u8_typed buf oe < 64 ->
      Ne (x509_checked_get_u8_typed buf oe) 48 -> Ne (x509_checked_get_u8_typed buf oe) 49 ->
      x509_checked_validate_atv_typed buf p end_ = -5) /\
    (forall (buf : List Int) (p end_ avp ovp vvp : Int),
      x509_checked_x509_der_read_tlv_typed buf p end_ 48 (-5) = avp -> 0 <= avp ->
      let ae := avp + x509_checked_der_len_val_typed buf (p + 1)
      x509_checked_x509_der_read_tlv_typed buf avp ae 6 (-5) = ovp -> 0 <= ovp ->
      let oe := ovp + x509_checked_der_len_val_typed buf (avp + 1)
      x509_checked_der_oid_valid_p_typed buf ovp oe = true -> oe < ae ->
      x509_checked_der_tag_valid_p_typed (x509_checked_get_u8_typed buf oe) = true ->
      x509_checked_x509_der_read_len_typed buf (oe + 1) ae = vvp -> 0 <= vvp ->
      let vvl := x509_checked_der_len_val_typed buf (oe + 1)
      vvp + vvl = ae ->
      x509_checked_der_constructed_tag_p_typed (x509_checked_get_u8_typed buf oe) = true ->
      0 < vvl ->
      x509_checked_x509_der_validate_seq_tlvs_typed buf vvp ae (-5) < 0 ->
      x509_checked_validate_atv_typed buf p end_ =
        x509_checked_x509_der_validate_seq_tlvs_typed buf vvp ae (-5)) /\
    (forall (buf : List Int) (p end_ ps pe rem ne : Int) (hrem : rem >= 0),
      Ne p end_ -> 0 < rem ->
      x509_checked_validate_atv_typed buf p end_ = ne -> 0 <= ne ->
      0 <= ps -> x509_checked_der_slice_lt_p_typed buf p ne ps pe = true ->
      x509_checked_validate_rdn_loop_typed buf p end_ ps pe rem hrem = -5) /\
    (x509_checked_validate_atv_typed [48, 9, 6, 3, 85, 4, 3, 44, 2, 111, 107] 0 11 = -5 /\
     x509_checked_validate_atv_typed [48, 9, 6, 3, 85, 4, 3, 12, 2, 192, 128] 0 11 = -5 /\
     x509_checked_validate_atv_typed [48, 11, 6, 3, 85, 4, 3, 48, 4, 48, 128, 0, 0] 0 13 = -3 /\
     x509_checked_validate_rdn_step_typed
       [49, 20, 48, 8, 6, 3, 85, 4, 3, 19, 1, 66, 48, 8, 6, 3, 85, 4, 3, 19, 1, 65] 0 22 = -5 /\
     x509_checked_validate_rdn_step_typed
       [49, 20, 48, 8, 6, 3, 85, 4, 3, 19, 1, 65, 48, 8, 6, 3, 85, 4, 3, 19, 1, 65]
       0 22 = 22 /\
     x509_checked_der_prim_val_ok_p_typed
       [50, 48, 50, 53, 48, 50, 50, 57, 48, 48, 48, 48, 48, 48, 90] 24 0 15 = false /\
     x509_checked_der_prim_val_ok_p_typed
       [50, 48, 50, 52, 48, 50, 50, 57, 48, 48, 48, 48, 48, 48, 46, 49, 50, 53, 90]
       24 0 19 = true) := by
  have := meta_fail_rc
  have : x509_checked_der_oid_tag_p_typed 7 = false /\
    x509_checked_der_oid_tag_p_typed 12 = false /\
    x509_checked_der_oid_tag_p_typed 19 = false /\
    x509_checked_der_oid_tag_p_typed 20 = false /\
    x509_checked_der_oid_tag_p_typed 21 = false /\
    x509_checked_der_oid_tag_p_typed 22 = false /\
    x509_checked_der_oid_tag_p_typed 23 = false /\
    x509_checked_der_oid_tag_p_typed 24 = false /\
    x509_checked_der_oid_tag_p_typed 25 = false /\
    x509_checked_der_oid_tag_p_typed 26 = false /\
    x509_checked_der_oid_tag_p_typed 27 = false /\
    x509_checked_der_oid_tag_p_typed 28 = false /\
    x509_checked_der_oid_tag_p_typed 30 = false /\
    x509_checked_der_str_tag_p_typed 7 = true /\
    x509_checked_der_str_tag_p_typed 19 = true /\
    x509_checked_der_str_tag_p_typed 21 = true /\
    x509_checked_der_str_tag_p_typed 22 = true /\
    x509_checked_der_str_tag_p_typed 23 = false /\
    x509_checked_der_str_tag_p_typed 24 = false /\
    x509_checked_der_str_tag_p_typed 25 = true /\
    x509_checked_der_str_tag_p_typed 26 = true /\
    x509_checked_der_str_tag_p_typed 27 = true /\
    x509_checked_der_str_tag_p_typed 28 = false /\
    x509_checked_der_str_tag_p_typed 30 = false /\
    x509_checked_der_tag_valid_p_typed 5 = true /\
    x509_checked_der_constructed_tag_p_typed 5 = false := by decide
  refine And.intro (fun buf pos end_ vp hvp hvp0 hlv => ?_)
    (And.intro (fun buf ce ver sv se te ie vv ve tbe me mt hm
      hnb hna hend hord hsub hspki hopt hesub hnosc => ?_)
    (And.intro (fun buf tag vp vl idx htag hvl hi hend h0 => ?_)
    (And.intro (fun buf vp vl idx hvl hi hend hc0 => ?_)
    (And.intro (fun tag ht => ?_)
    (And.intro (fun buf vp vl hutc => ?_)
    (And.intro (fun buf vp vl hgen => ?_)
    (And.intro (fun buf tag vp vl htag hbad => ?_)
    (And.intro (fun buf vp hbmp => ?_)
    (And.intro (fun buf vp huniv => ?_)
    (And.intro (fun buf pos end_ vp ovp hvp hvp0 hovp hovp0 hoid hne hbadt => ?_)
    (And.intro (fun buf pos end_ vp ovp pvp hvp hvp0 hovp hovp0 hoid hne ht5 hpvp hpvp0
      hnz => ?_)
    (And.intro (fun buf p end_ avp ovp havp havp0 hovp hovp0 hoid hlt hlo hhi h48 h49 => ?_)
    (And.intro (fun buf p end_ avp ovp vvp havp havp0 hovp hovp0 hoid hlt htv hvvp hvvp0 hlen
      hcon hvvl hbad => ?_)
    (And.intro (fun buf p end_ ps pe rem ne hrem hne hpos hatv hne0 hps0 hltt => ?_)
      ?_))))))))))))))
  . unfold x509_checked_validate_name_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . unfold x509_checked_validate_tbs_tail_into_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . have := fun h' => utf8_no_nul_bad buf vp (vp + vl) idx vl h' hi hend (by omega) (Or.inl h0)
    have := fun h' => t61_nul buf vp (vp + vl) idx vl h' hi hend (by omega) h0
    unfold x509_checked_name_val_ok_p_typed x509_checked_der_prim_val_ok_p_typed
    rcases htag with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
    . have := fun h' => str_bytes_bad buf 7 vp (vp + vl) idx vl h' hi hend (by omega)
        (by rw [h0]; decide)
      simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    . simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    . have := fun h' => str_bytes_bad buf 19 vp (vp + vl) idx vl h' hi hend (by omega)
        (by rw [h0]; decide)
      simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    . simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    . have := fun h' => str_bytes_bad buf 21 vp (vp + vl) idx vl h' hi hend (by omega)
        (by rw [h0]; decide)
      simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    . have := fun h' => str_bytes_bad buf 22 vp (vp + vl) idx vl h' hi hend (by omega)
        (by rw [h0]; decide)
      simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    . have := fun h' => str_bytes_bad buf 25 vp (vp + vl) idx vl h' hi hend (by omega)
        (by rw [h0]; decide)
      simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    . have := fun h' => str_bytes_bad buf 26 vp (vp + vl) idx vl h' hi hend (by omega)
        (by rw [h0]; decide)
      simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    . have := fun h' => str_bytes_bad buf 27 vp (vp + vl) idx vl h' hi hend (by omega)
        (by rw [h0]; decide)
      simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . have := fun h' => utf8_no_nul_bad buf vp (vp + vl) idx vl h' hi hend (by omega) (Or.inr hc0)
    unfold x509_checked_name_val_ok_p_typed x509_checked_der_prim_val_ok_p_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . rcases ht with h | rfl | rfl | rfl | rfl | rfl | rfl
    . exact tag_constr_bad tag h.1 h.2.1 h.2.2.1 h.2.2.2
    all_goals decide
  . unfold x509_checked_der_prim_val_ok_p_typed
    by_cases hneg : vl < 0
    . simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    . simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
      unfold x509_checked_x509_parse_time_utc_typed
      rcases hutc with hne | hnz
      . simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]; omega
      . by_cases h13 : vl = 13 <;>
          by_cases hsp : x509_checked_check_span_typed (aU8VecLenTyped buf) vp 13 = true <;>
          (simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]; omega)
  . unfold x509_checked_der_prim_val_ok_p_typed
    by_cases hneg : vl < 0
    . simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    . simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
      unfold x509_checked_der_gentime_valid_p_typed
      rcases hgen with hlt15 | hnz | rfl | hge
      . simp only [hlt15, reduceDIte]
      . by_cases h1 : vl < 15
        . simp only [h1, reduceDIte]
        . by_cases h2 :
              x509_checked_check_span_typed (aU8VecLenTyped buf) vp vl = true
          . simp only [h1, h2, hnz, Bool.not_true, Bool.not_false,
              decide_false, Bool.false_eq_true, reduceDIte]
          . simp only [h1, h2, Bool.not_false, Bool.false_eq_true, reduceDIte]
      . simp only [show Not ((16 : Int) < 15) by omega,
          show Not ((16 : Int) = 15) by omega, show (16 : Int) < 17 by omega,
          reduceDIte, dite_eq_ite, reduceIte, ite_self]
      . have hge17 := hge.1
        simp only [show Not (vl < 15) by omega, show Not (vl = 15) by omega,
          show Not (vl < 17) by omega, reduceDIte]
        rcases hge.2 with hndot | hz0 | hex
        . simp only [hndot, decide_false, Bool.not_false,
            reduceDIte, dite_eq_ite, reduceIte, ite_self]
        . by_cases hdot : x509_checked_get_u8_typed buf (vp + 14) = 46
          . simp only [hdot, hz0, decide_true, Bool.not_true, Bool.false_eq_true,
              reduceDIte, dite_eq_ite, reduceIte, ite_self]
          . simp only [hdot, decide_false, Bool.not_false,
              reduceDIte, dite_eq_ite, reduceIte, ite_self]
        . cases hex with | intro idx h =>
          have hbd : x509_checked_str_byte_ok_p_typed 24
              (x509_checked_get_u8_typed buf idx) = false := by
            unfold x509_checked_str_byte_ok_p_typed
            have := h.2.2
            simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
          have hloop : x509_checked_str_bytes_ok_loop_typed buf 24
              (vp + 15) (vp + vl - 1) (vl - 16) (by omega) = false :=
            str_bytes_bad buf 24 (vp + 15) (vp + vl - 1) idx (vl - 16)
              (by omega) h.1 h.2.1 (by omega) hbd
          simp only [hloop, dite_eq_ite, reduceIte, ite_self]
  . rcases htag with rfl | rfl <;> unfold x509_checked_der_prim_val_ok_p_typed x509_checked_der_int_valid_p_typed <;>
      (try simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]) <;>
      repeat' (first | rfl | omega | ((try simp only [lG] at *); first | done | omega) | split)
  . unfold x509_checked_der_prim_val_ok_p_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte,
      Int.reduceFMod, Int.reduceFDiv, *]; rw [x509_checked_wide_scalars_ok_loop_typed]
    unfold x509_checked_wide_scalar_ok_p_typed; try simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    repeat' (first | rfl | omega | ((try simp only [lG] at *); first | done | omega) | split)
  . unfold x509_checked_der_prim_val_ok_p_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte,
      Int.reduceFMod, Int.reduceFDiv, *]; rw [x509_checked_wide_scalars_ok_loop_typed]
    unfold x509_checked_wide_scalar_ok_p_typed; try simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    repeat' (first | rfl | omega | ((try simp only [lG] at *); first | done | omega) | split)
  . have : x509_checked_der_tag_valid_p_typed (x509_checked_get_u8_typed buf
        (ovp + x509_checked_der_len_val_typed buf (vp + 1))) = false := by
      rcases hbadt with h | h | h | h | h | h <;> unfold x509_checked_der_tag_valid_p_typed <;>
        simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    unfold x509_checked_validate_alg_id_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . unfold x509_checked_validate_alg_id_typed x509_checked_der_prim_val_ok_p_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . have := tag_constr_bad _ hlo hhi h48 h49; unfold x509_checked_validate_atv_typed
    simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . unfold x509_checked_validate_atv_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . rw [x509_checked_validate_rdn_loop_typed]; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . decide +kernel

/-! ## Section 4: Universal 61-Bit Fixnum Range Safety, Cap Monotonicity & Wrapper Propagation -/

/-- UNIVERSAL: Every size helper is strictly 61-bit signed-fixnum safe (`<= 2^60 - 1`) for ALL `Int` inputs. -/
theorem x509_61bit_range_safety_universal :
    (forall a b : Int,
      x509_checked_add_bounded_typed a b = -1 \/
      (0 <= x509_checked_add_bounded_typed a b /\ x509_checked_add_bounded_typed a b <= 1152921504606846975)) /\
    (forall n : Int,
      x509_checked_x509_der_len_size_typed n = -1 \/
      (1 <= x509_checked_x509_der_len_size_typed n /\ x509_checked_x509_der_len_size_typed n <= 5)) /\
    (forall n : Int,
      x509_checked_x509_der_tlv_total_size_typed n = -1 \/
      (2 <= x509_checked_x509_der_tlv_total_size_typed n /\
       x509_checked_x509_der_tlv_total_size_typed n <= 2147483653)) /\
    (forall nb na : Int,
      x509_checked_x509_encode_validity_size_typed nb na = -10 \/
      x509_checked_x509_encode_validity_size_typed nb na = 32 \/
      x509_checked_x509_encode_validity_size_typed nb na = 34 \/
      x509_checked_x509_encode_validity_size_typed nb na = 36) /\
    (forall (ca : Bool) (pl : Int),
      x509_checked_x509_encode_basic_constraints_size_typed ca pl = -12 \/
      x509_checked_x509_encode_basic_constraints_size_typed ca pl = 2 \/
      x509_checked_x509_encode_basic_constraints_size_typed ca pl = 5 \/
      x509_checked_x509_encode_basic_constraints_size_typed ca pl = 8) /\
    (forall ku : Int,
      x509_checked_x509_encode_key_usage_size_typed ku = -13 \/
      x509_checked_x509_encode_key_usage_size_typed ku = 4 \/
      x509_checked_x509_encode_key_usage_size_typed ku = 5) /\
    (forall dl : Int,
      x509_checked_x509_encode_san_dns_size_typed dl = -15 \/
      x509_checked_x509_encode_san_dns_size_typed dl = -1 \/
      (4 <= x509_checked_x509_encode_san_dns_size_typed dl /\
       x509_checked_x509_encode_san_dns_size_typed dl <= 2147483653)) := by
  have ha : forall a b : Int, x509_checked_add_bounded_typed a b =
      if 0 <= a /\ 0 <= b /\ a <= 1152921504606846975 - b then a + b else -1 := by
    intro a b; unfold x509_checked_add_bounded_typed x509_checked_max_fixnum_typed
    repeat' (first | rfl | omega | ((try simp only [lG] at *); first | done | omega) | split)
  have ht : forall n : Int, x509_checked_x509_der_tlv_total_size_typed n = -1 \/
      (n + 2 <= x509_checked_x509_der_tlv_total_size_typed n /\
       x509_checked_x509_der_tlv_total_size_typed n <= 2147483653
       /\ 0 <= n) := by
    intro n; unfold x509_checked_x509_der_tlv_total_size_typed x509_checked_x509_der_len_size_typed; simp only [ha]
    repeat' (first | rfl | omega | ((try simp only [lG] at *); first | done | omega) | split)
  refine And.intro (fun a b => ?_) (And.intro (fun n => ?_) (And.intro (fun n => ?_) (And.intro (fun nb na => ?_)
    (And.intro (fun ca pl => ?_) (And.intro (fun ku => ?_) (fun dl => ?_))))))
  . rw [ha]; repeat' (first | rfl | omega | ((try simp only [lG] at *); first | done | omega) | split)
  . unfold x509_checked_x509_der_len_size_typed
    repeat' (first | rfl | omega | ((try simp only [lG] at *); first | done | omega) | split)
  . rcases ht n with h | h
    . exact Or.inl h
    . exact Or.inr (And.intro (by omega) h.2.1)
  . unfold x509_checked_x509_encode_validity_size_typed x509_checked_time_tlv_size_for_ts_typed; simp only [ha]
    repeat' (first | rfl | omega | ((try simp only [lG] at *); first | done | omega) | split)
  . unfold x509_checked_x509_encode_basic_constraints_size_typed
    repeat' (first | rfl | omega | ((try simp only [lG] at *); first | done | omega) | split)
  . unfold x509_checked_x509_encode_key_usage_size_typed
    repeat' (first | rfl | omega | ((try simp only [lG] at *); first | done | omega) | split)
  . have := ht dl; have := ht (x509_checked_x509_der_tlv_total_size_typed dl)
    unfold x509_checked_x509_encode_san_dns_size_typed; dsimp only
    repeat' (first | rfl | omega | ((try simp only [lG] at *); first | done | omega) | split)

/-- UNIVERSAL: `max-cert` cap monotonicity: success (`rc > 0`) under `cap1 <= cap2` gives the EXACT same `next_pos`. -/
theorem x509_cap_monotonicity_universal (buf : List Int) (pos n flags cap1 cap2 max_exts : Int)
    (hle : cap1 <= cap2)
    (hok : x509_checked_x509_validate_typed buf pos n flags cap1 max_exts > 0) :
    x509_checked_x509_validate_typed buf pos n flags cap2 max_exts =
      x509_checked_x509_validate_typed buf pos n flags cap1 max_exts := by
  unfold x509_checked_x509_validate_typed at hok |-
  by_cases hcs : x509_checked_check_span_typed (aU8VecLenTyped buf) pos n = false
  . simp only [hcs, Bool.not_false, reduceDIte] at hok; omega
  have hcsT : x509_checked_check_span_typed (aU8VecLenTyped buf) pos n = true := by
    cases h : x509_checked_check_span_typed (aU8VecLenTyped buf) pos n
    . exact absurd h hcs
    . rfl
  by_cases hfl : x509_checked_x509_flags_valid_p_typed flags = false
  . simp only [hcsT, hfl, Bool.not_true, Bool.not_false, Bool.false_eq_true, reduceDIte] at hok; omega
  have hflT : x509_checked_x509_flags_valid_p_typed flags = true := by
    cases h : x509_checked_x509_flags_valid_p_typed flags
    . exact absurd h hfl
    . rfl
  by_cases hc1 : cap1 < 1
  . simp only [hcsT, hflT, hc1, Bool.not_true, Bool.false_eq_true, reduceDIte] at hok; omega
  by_cases hme1 : max_exts < 0
  . simp only [hcsT, hflT, hc1, hme1, Bool.not_true, Bool.false_eq_true, reduceDIte] at hok; omega
  by_cases hme2 : max_exts > 32
  . simp only [hcsT, hflT, hc1, hme1, hme2, Bool.not_true, Bool.false_eq_true, decide_true, reduceDIte] at hok; omega
  by_cases hn0 : n = 0
  . rw [hcsT, hflT] at hok
    simp only [hc1, hme1, hme2, hn0, Bool.not_true, Bool.false_eq_true, decide_false, reduceDIte] at hok; omega
  have hcap1_n : ((!x509_checked_flag_set_p_typed flags 4) && decide (n > cap1)) = false := by
    cases h : ((!x509_checked_flag_set_p_typed flags 4) && decide (n > cap1))
    . rfl
    . simp only [hcsT, hflT, hc1, hme1, hme2, hn0, h, Bool.not_true, Bool.false_eq_true, decide_false,
        reduceDIte] at hok
      omega
  have hcap2_n : ((!x509_checked_flag_set_p_typed flags 4) && decide (n > cap2)) = false := by
    cases hf4 : x509_checked_flag_set_p_typed flags 4
    . simp only [hf4, Bool.not_false, Bool.true_and, decide_eq_false_iff_not] at hcap1_n |-; omega
    . simp only [Bool.not_true, Bool.false_and]
  have hc2 : Not (cap2 < 1) := by omega
  simp only [hcsT, hflT, hc1, hc2, hme1, hme2, hn0, hcap1_n, hcap2_n,
             Bool.not_true, Bool.false_eq_true, decide_false, reduceDIte] at hok |-
  unfold x509_checked_x509_validate_into_typed at hok |-
  simp only [meta_new_len, show Not ((16 : Int) < 16) by omega, hcsT, hflT, hc1, hc2, hme1, hme2,
             hn0, hcap1_n, hcap2_n, Bool.not_true, Bool.false_eq_true, decide_false, reduceDIte] at hok |-
  split at hok
  . rename_i hcvp; simp only [hcvp, reduceDIte]
  . rename_i hcvp; simp only [hcvp, reduceDIte]
    by_cases hlen1 : x509_checked_x509_der_read_tlv_typed buf pos (pos + n) 48 (-4) +
                     x509_checked_der_len_val_typed buf (pos + 1) - pos > cap1
    . simp only [hlen1, reduceDIte] at hok
      rw [meta_fail_rc _ (by rw [meta_new_len]; omega)] at hok; omega
    . simp only [hlen1, show Not (x509_checked_x509_der_read_tlv_typed buf pos (pos + n) 48 (-4) +
                                x509_checked_der_len_val_typed buf (pos + 1) - pos > cap2) by omega,
                 reduceDIte]


/-- UNIVERSAL: Convenience wrapper propagation (`x509-validate`, `x509-valid?`, `x509-validate-checked`). -/
theorem x509_wrapper_propagation_universal (buf : List Int) (pos n flags max_cert max_exts : Int) :
    x509_checked_x509_validate_typed buf pos n flags max_cert max_exts =
      x509_checked_x509_meta_rc_typed
        (x509_checked_x509_validate_into_typed buf pos n flags max_cert max_exts
          x509_checked_x509_meta_new_typed) /\
    (x509_checked_x509_valid_p_typed buf pos n flags max_cert max_exts = true <->
      x509_checked_x509_validate_typed buf pos n flags max_cert max_exts > 0) /\
    (x509_checked_x509_validate_checked_typed buf pos n flags max_cert max_exts =
      let r := x509_checked_x509_validate_typed buf pos n flags max_cert max_exts
      if r > 0 then ResultResult.result_ok r else ResultResult.result_err (x509_checked_x509_err_msg_typed r)) := by
  refine And.intro ?_ (And.intro ?_ ?_)
  . unfold x509_checked_x509_validate_typed
    by_cases h1 : (if _h : (!x509_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
                   else if _h : (!x509_checked_x509_flags_valid_p_typed flags) = true then true
                   else if _h : max_cert < 1 then true
                   else if _h : max_exts < 0 then true else decide (max_exts > 32)) = true
    . conv => rhs; unfold x509_checked_x509_validate_into_typed
      simp only [meta_new_len, show Not ((16 : Int) < 16) by omega, h1, reduceDIte]
      rw [meta_fail_rc _ (by rw [meta_new_len]; omega)]
    . by_cases h2 : n = 0
      . conv => rhs; unfold x509_checked_x509_validate_into_typed
        simp only [meta_new_len, show Not ((16 : Int) < 16) by omega, h1, Bool.false_eq_true, reduceDIte]
        simp only [h2, reduceDIte]
        rw [meta_fail_rc _ (by rw [meta_new_len]; omega)]
      . by_cases h3 : ((!x509_checked_flag_set_p_typed flags 4) && decide (n > max_cert)) = true
        . conv => rhs; unfold x509_checked_x509_validate_into_typed
          simp only [meta_new_len, show Not ((16 : Int) < 16) by omega, h1, h2, h3, Bool.false_eq_true, reduceDIte]
          rw [meta_fail_rc _ (by rw [meta_new_len]; omega)]
        . simp only [h1, h2, h3, Bool.false_eq_true, reduceDIte]
  . unfold x509_checked_x509_valid_p_typed; simp only [decide_eq_true_eq]
  . unfold x509_checked_x509_validate_checked_typed
    by_cases hr : x509_checked_x509_validate_typed buf pos n flags max_cert max_exts > 0
    . simp only [hr, reduceDIte, reduceIte]
    . simp only [hr, reduceDIte, reduceIte]


/-! ## Section 5: Concrete End-to-End Witnesses (All 15 Error Codes, Valid Certs & Encoder Roundtrips) -/

private def dTlv (tag : Int) (body : List Int) : List Int :=
  let n : Int := body.length
  if n < 128 then tag :: n :: body
  else if n < 256 then tag :: 129 :: n :: body
  else tag :: 130 :: (Int.fdiv n 256) :: (Int.fmod n 256) :: body

private def wAlg256 : List Int := dTlv 48 (dTlv 6 [42, 134, 72, 134, 247, 13, 1, 1, 11] ++ [5, 0])
private def wAlg384 : List Int := dTlv 48 (dTlv 6 [42, 134, 72, 134, 247, 13, 1, 1, 12] ++ [5, 0])
private def wName : List Int := dTlv 48 (dTlv 49 (dTlv 48 (dTlv 6 [85, 4, 3] ++ dTlv 19 [67, 65])))
private def wUtc24 : List Int := dTlv 23 [50, 52, 48, 50, 50, 57, 48, 48, 48, 48, 48, 48, 90]
private def wUtc25 : List Int := dTlv 23 [50, 53, 48, 49, 48, 49, 48, 48, 48, 48, 48, 48, 90]
private def wUtc26 : List Int := dTlv 23 [50, 54, 48, 49, 48, 49, 48, 48, 48, 48, 48, 48, 90]
private def wGen50 : List Int := dTlv 24 [50, 48, 53, 48, 48, 49, 48, 49, 48, 48, 48, 48, 48, 48, 90]
private def wGen49 : List Int := dTlv 24 [50, 48, 52, 57, 49, 50, 51, 49, 50, 51, 53, 57, 53, 57, 90]
private def wValOk : List Int := dTlv 48 (wUtc24 ++ wGen50)
private def wSpki : List Int := dTlv 48 (wAlg256 ++ dTlv 3 [0, 1, 2, 3])
private def wSig : List Int := dTlv 3 [0, 170, 187]
private def wV3 : List Int := dTlv 160 [2, 1, 2]
private def wV2 : List Int := dTlv 160 [2, 1, 1]
private def wExt (oid crit val : List Int) : List Int := dTlv 48 (dTlv 6 oid ++ crit ++ dTlv 4 val)
private def wBcCa (pl : List Int) : List Int := wExt [85, 29, 19] [1, 1, 255] (dTlv 48 ([1, 1, 255] ++ pl))
private def wBcLeaf : List Int := wExt [85, 29, 19] [1, 1, 255] [48, 0]
private def wKu (bs : List Int) : List Int := wExt [85, 29, 15] [1, 1, 255] (dTlv 3 bs)
private def wSan (gns : List Int) : List Int := wExt [85, 29, 17] [] (dTlv 48 gns)
private def wExts (es : List Int) : List Int := dTlv 163 (dTlv 48 es)
private def wCertNames (ver ser tsig iss val sub opt osig sigv : List Int) : List Int :=
  dTlv 48 (dTlv 48 (ver ++ ser ++ tsig ++ iss ++ val ++ sub ++ wSpki ++ opt) ++ osig ++ sigv)
private def wCert (ver ser tsig val opt osig sigv : List Int) : List Int :=
  wCertNames ver ser tsig wName val wName opt osig sigv

set_option maxRecDepth 4096 in
/-- CONCRETE WITNESSES: End-to-end DER certificate witnesses pinning all 15 error codes (`-1..-15`) plus audit guards
    (constructed SAN `0xA2`/`0xA7`/`0xA0` `-15` and `0xA3` `-3`, critical NameConstraints `-14`, empty EKU `-12`,
    duplicate BasicConstraints OID `-11`, non-canonical KeyUsage `-13`). -/
theorem x509_all_15_error_codes_pinned :
    let v1 := wCert [] [2, 1, 1] wAlg256 wValOk [] wAlg256 wSig
    let cBadSig := wCert [] [2, 1, 1] wAlg256 wValOk [] wAlg256 (dTlv 3 [1, 170])
    let cExpV1 := wCert (dTlv 160 [2, 1, 0]) [2, 1, 1] wAlg256 wValOk [] wAlg256 wSig
    let cAlgSub := wCert wV3 [2, 1, 1] wAlg256 wValOk [] wAlg384 wSig
    let cV1Uid := wCert [] [2, 1, 1] wAlg256 wValOk (dTlv 129 [0, 1]) wAlg256 wSig
    let cV2Ext := wCert wV2 [2, 1, 1] wAlg256 wValOk (wExts wBcLeaf) wAlg256 wSig
    let cSer0 := wCert [] [2, 1, 0] wAlg256 wValOk [] wAlg256 wSig
    let cInvVal := wCert [] [2, 1, 1] wAlg256 (dTlv 48 (wUtc26 ++ wUtc25)) [] wAlg256 wSig
    let cDupBc := wCert wV3 [2, 1, 1] wAlg256 wValOk (wExts (wBcLeaf ++ wBcCa [])) wAlg256 wSig
    let cCritF := wCert wV3 [2, 1, 1] wAlg256 wValOk (wExts (wExt [85, 29, 19] [1, 1, 0] [48, 0])) wAlg256 wSig
    let cKuNoCa := wCert wV3 [2, 1, 1] wAlg256 wValOk (wExts (wBcLeaf ++ wKu [2, 4])) wAlg256 wSig
    let cUnkCrit := wCert wV3 [2, 1, 1] wAlg256 wValOk (wExts (wExt [85, 29, 30] [1, 1, 255] [48, 0])) wAlg256 wSig
    let cSanNul := wCert wV3 [2, 1, 1] wAlg256 wValOk (wExts (wSan (dTlv 130 [97, 0, 98]))) wAlg256 wSig
    let badCn := dTlv 48 (dTlv 49 (dTlv 48 (dTlv 6 [85, 4, 3] ++ dTlv 19 [65, 0, 66])))
    let cn2c := dTlv 48 (dTlv 49 (dTlv 48 (dTlv 6 [85, 4, 3] ++ dTlv 44 [101])))
    let cCn2c := wCertNames [] [2, 1, 1] wAlg256 wName wValOk cn2c [] wAlg256 wSig
    let algN1 := dTlv 48 (dTlv 6 [85, 4, 3] ++ [5, 1, 0])
    let algT0 := dTlv 48 (dTlv 6 [85, 4, 3] ++ [0, 0])
    let alg25 := dTlv 48 (dTlv 6 [85, 4, 3] ++ [37, 0])
    x509_checked_x509_validate_typed v1 0 v1.length 8 4096 32 = -1 /\
    x509_checked_x509_validate_typed v1 0 v1.length 0 4096 33 = -1 /\
    x509_checked_x509_validate_typed ([] : List Int) 0 0 0 4096 32 = -2 /\
    x509_checked_x509_validate_typed v1 0 (v1.length - 1) 0 4096 32 = -2 /\
    x509_checked_x509_validate_typed [48, 128, 0, 0] 0 4 0 4096 32 = -3 /\
    x509_checked_x509_validate_typed v1 0 v1.length 0 10 32 = -3 /\
    x509_checked_x509_validate_typed [49, 0] 0 2 0 4096 32 = -4 /\
    x509_checked_x509_validate_typed (v1 ++ [99]) 0 (v1.length + 1) 0 4096 32 = -4 /\
    x509_checked_x509_validate_typed cBadSig 0 cBadSig.length 0 4096 32 = -5 /\
    x509_checked_x509_validate_typed cCn2c 0 cCn2c.length 0 4096 32 = -5 /\
    x509_checked_validate_name_typed [48, 0] 0 2 false = -5 /\
    x509_checked_validate_name_typed badCn 0 badCn.length true = -5 /\
    x509_checked_validate_alg_id_typed algN1 0 algN1.length = -5 /\
    x509_checked_validate_alg_id_typed algT0 0 algT0.length = -5 /\
    x509_checked_validate_alg_id_typed alg25 0 alg25.length = -5 /\
    x509_checked_x509_validate_typed cExpV1 0 cExpV1.length 0 4096 32 = -6 /\
    x509_checked_x509_validate_typed v1 0 v1.length 1 4096 32 = -6 /\
    x509_checked_x509_validate_typed cAlgSub 0 cAlgSub.length 0 4096 32 = -7 /\
    x509_checked_x509_validate_typed cV1Uid 0 cV1Uid.length 0 4096 32 = -8 /\
    x509_checked_x509_validate_typed cV2Ext 0 cV2Ext.length 0 4096 32 = -8 /\
    x509_checked_x509_validate_typed cSer0 0 cSer0.length 0 4096 32 = -9 /\
    x509_checked_x509_validate_typed cInvVal 0 cInvVal.length 0 4096 32 = -10 /\
    x509_checked_x509_validate_typed cDupBc 0 cDupBc.length 0 4096 32 = -11 /\
    x509_checked_x509_validate_typed cCritF 0 cCritF.length 0 4096 32 = -12 /\
    x509_checked_x509_validate_eku_typed [48, 0] 0 2 = -12 /\
    x509_checked_x509_validate_typed cKuNoCa 0 cKuNoCa.length 0 4096 32 = -13 /\
    x509_checked_x509_validate_key_usage_typed [3, 2, 0, 128] 0 4 = -13 /\
    x509_checked_x509_validate_key_usage_typed [3, 3, 0, 0, 1] 0 5 = -13 /\
    x509_checked_x509_validate_typed cUnkCrit 0 cUnkCrit.length 0 4096 32 = -14 /\
    x509_checked_x509_validate_typed cSanNul 0 cSanNul.length 0 4096 32 = -15 /\
    x509_checked_x509_validate_san_typed (dTlv 48 (dTlv 162 [97, 46, 99])) 0 7 = -15 /\
    x509_checked_x509_validate_san_typed (dTlv 48 (dTlv 167 [1, 2, 3, 4])) 0 8 = -15 /\
    x509_checked_x509_validate_san_typed (dTlv 48 (dTlv 160 [48, 128, 0, 0])) 0 8 = -15 /\
    x509_checked_x509_validate_san_typed (dTlv 48 (dTlv 163 [48, 128, 0, 0])) 0 8 = -3 := by
  decide +kernel

set_option maxRecDepth 4096 in
/-- CONCRETE WITNESSES: End-to-end valid X.509 v3 CA (all 16 metadata slots `0..15`), v3 leaf (BasicConstraints,
    KeyUsage, SAN DNS/IP/rfc822/URI/OID/otherName/directoryName/ediPartyName, EKU), and v1 certificate witnesses. -/
theorem x509_end_to_end_valid_certs_witnesses :
    let cCa := wCert wV3 [2, 1, 42] wAlg256 wValOk (wExts (wBcCa [2, 1, 2] ++ wKu [1, 6])) wAlg256 wSig
    let cLeaf := wCert wV3 [2, 2, 0, 128] wAlg256 wValOk
                   (wExts (wBcLeaf ++ wKu [5, 160] ++
                     wSan (dTlv 130 [103, 46, 99, 111, 109] ++
                           dTlv 135 [192, 0, 2, 1] ++
                           dTlv 135 [32, 1, 13, 184, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1] ++
                           dTlv 129 [97, 64, 98] ++ dTlv 134 [104, 116, 116, 112, 58, 47, 47, 97] ++
                           dTlv 136 [85, 4, 3] ++
                           dTlv 160 (dTlv 6 [85, 4, 3] ++ dTlv 160 (dTlv 12 [111, 107])) ++
                           dTlv 164 wName ++
                           dTlv 165 (dTlv 161 (dTlv 12 [111, 107]))) ++
                     wExt [85, 29, 37] [1, 1, 255] (dTlv 48 (dTlv 6 [43, 6, 1, 5, 5, 7, 3, 1]))))
                   wAlg256 wSig
    let cEmpSubOk := wCertNames wV3 [2, 1, 3] wAlg256 wName wValOk [48, 0]
                       (wExts (wExt [85, 29, 17] [1, 1, 255] (dTlv 48 (dTlv 130 [97, 46, 105, 111])))) wAlg256 wSig
    let cV1 := wCert [] [2, 1, 7] wAlg256 wValOk [] wAlg256 wSig
    let cV2 := wCert wV2 [2, 1, 9] wAlg256 wValOk (dTlv 129 [0, 17] ++ dTlv 130 [0, 34]) wAlg256 wSig
    let cSer0 := wCert [] [2, 1, 0] wAlg256 wValOk [] wAlg256 wSig
    let cUnkNc := wCert wV3 [2, 1, 1] wAlg256 wValOk (wExts (wExt [85, 29, 30] [] [48, 0])) wAlg256 wSig
    let mCa := x509_checked_x509_validate_into_typed cCa 0 cCa.length 1 4096 32 x509_checked_x509_meta_new_typed
    aI64VecRefTyped mCa 0 = 176 /\
    aI64VecRefTyped mCa 0 = cCa.length /\
    aI64VecRefTyped mCa 1 = 2 /\
    aI64VecRefTyped mCa 2 = 13 /\
    aI64VecRefTyped mCa 3 = 14 /\
    aI64VecRefTyped mCa 4 = 14 /\
    aI64VecRefTyped mCa 5 = 29 /\
    aI64VecRefTyped mCa 6 = 20240229000000 /\
    aI64VecRefTyped mCa 7 = 20500101000000 /\
    aI64VecRefTyped mCa 8 = 29 /\
    aI64VecRefTyped mCa 9 = 44 /\
    aI64VecRefTyped mCa 10 = 78 /\
    aI64VecRefTyped mCa 11 = 93 /\
    aI64VecRefTyped mCa 12 = 93 /\
    aI64VecRefTyped mCa 13 = 116 /\
    aI64VecRefTyped mCa 14 = 2 /\
    aI64VecRefTyped mCa 15 = 2 * 65536 + 1536 /\
    x509_checked_x509_validate_typed cLeaf 0 cLeaf.length 1 4096 32 = cLeaf.length /\
    x509_checked_x509_validate_typed cEmpSubOk 0 cEmpSubOk.length 1 4096 32 = cEmpSubOk.length /\
    x509_checked_x509_validate_typed cV1 0 cV1.length 0 4096 32 = cV1.length /\
    x509_checked_x509_validate_typed cV2 0 cV2.length 0 4096 32 = cV2.length /\
    x509_checked_x509_validate_typed cSer0 0 cSer0.length 2 4096 32 = cSer0.length /\
    x509_checked_x509_validate_typed cUnkNc 0 cUnkNc.length 1 4096 32 = cUnkNc.length /\
    x509_checked_x509_validate_typed (cV1 ++ [77, 88]) 0 (cV1.length + 2) 4 4096 32 = cV1.length := by
  decide +kernel

set_option maxRecDepth 4096 in
/-- CONCRETE WITNESSES: Canonical checked DER encoder roundtrip recovery (`Validity`, `BasicConstraints`,
    `KeyUsage`, `SAN dNSName`), untouched `dst` on error, and 61-bit boundary witnesses. -/
theorem x509_encoders_roundtrip_and_untouched_witnesses :
    let vb := x509_checked_x509_encode_validity_into_typed 20240229000000 20500101000000 (aU8VecMakeTyped 34 0) 0
    let bc0 := x509_checked_x509_encode_basic_constraints_into_typed false (-1) (aU8VecMakeTyped 2 0) 0
    let bc1 := x509_checked_x509_encode_basic_constraints_into_typed true (-1) (aU8VecMakeTyped 5 0) 0
    let bc2 := x509_checked_x509_encode_basic_constraints_into_typed true 3 (aU8VecMakeTyped 8 0) 0
    let ku1 := x509_checked_x509_encode_key_usage_into_typed 1536 (aU8VecMakeTyped 4 0) 0
    let ku2 := x509_checked_x509_encode_key_usage_into_typed (128 * 256 + 128) (aU8VecMakeTyped 5 0) 0
    let dns : List Int := [97, 112, 105, 46, 101, 120, 46, 99, 111, 109]
    let san := x509_checked_x509_encode_san_dns_into_typed dns 0 10 (aU8VecMakeTyped 14 0) 0
    x509_checked_parse_time_tlv_typed vb 2 34 = 20240229000000 /\
    x509_checked_parse_time_tlv_typed vb 17 34 = 20500101000000 /\
    x509_checked_x509_parse_time_utc_typed vb 4 13 = 20240229000000 /\
    x509_checked_x509_parse_time_gen_typed vb 19 15 = 20500101000000 /\
    x509_checked_x509_validate_basic_constraints_typed bc0 0 2 = 0 /\
    x509_checked_x509_validate_basic_constraints_typed bc1 0 5 = 100 /\
    x509_checked_x509_validate_basic_constraints_typed bc2 0 8 = 4 /\
    ku1 = [3, 2, 1, 6] /\
    x509_checked_x509_validate_key_usage_typed ku1 0 4 = 1536 /\
    x509_checked_x509_validate_key_usage_typed ku2 0 5 = 128 * 256 + 128 /\
    x509_checked_x509_validate_san_typed san 0 14 = 0 /\
    x509_checked_x509_encode_validity_into_typed 20260101000000 20250101000000 [9, 9, 9, 9] 0 = [9, 9, 9, 9] /\
    x509_checked_x509_encode_basic_constraints_into_typed false 0 [9, 9] 0 = [9, 9] /\
    x509_checked_x509_encode_key_usage_into_typed 0 [9, 9, 9, 9] 0 = [9, 9, 9, 9] /\
    x509_checked_x509_encode_san_dns_into_typed [97, 0, 98] 0 3 [9, 9, 9, 9] 0 = [9, 9, 9, 9] /\
    x509_checked_add_bounded_typed 1152921504606846974 1 = 1152921504606846975 /\
    x509_checked_add_bounded_typed 1152921504606846975 1 = -1 /\
    x509_checked_x509_der_tlv_total_size_typed 2147483647 = 2147483653 /\
    x509_checked_x509_der_tlv_total_size_typed 2147483648 = -1 /\
    x509_checked_x509_encode_san_dns_size_typed 0 = -15 /\
    x509_checked_x509_encode_san_dns_size_typed 2147483648 = -1 := by
  decide +kernel


/-- Concrete refutation witnesses for the extension parser. Keep the expected results
    independent of the extracted packing, tag and calendar helpers. Each group reduces
    separately in the kernel, without raising the elaborator or kernel limits. -/
theorem x509_extension_mutation_witnesses :
    -- Primitive dispatch: distinguish text, binary, and always-constructed tags.
    (let tlv := x509_checked_validate_ext_der_tlv_typed
     tlv [8,0] 0 2 = -12 /\ tlv [11,0] 0 2 = -12 /\ tlv [29,0] 0 2 = -12 /\
     tlv [4,1,0] 0 3 = 0 /\ tlv [7,2,97,98] 0 4 = 0 /\
     tlv [7,2,97,0] 0 4 = -12 /\ tlv [18,1,65] 0 3 = -12 /\
     tlv [19,1,64] 0 3 = -12 /\ tlv [21,1,0] 0 3 = -12 /\
     tlv [22,1,128] 0 3 = -12 /\ tlv [25,1,0] 0 3 = -12 /\
     tlv [26,1,127] 0 3 = -12 /\ tlv [27,1,0] 0 3 = -12 /\
     tlv [21,1,255] 0 3 = 0 /\ tlv [25,1,255] 0 3 = 0 /\
     tlv [27,1,255] 0 3 = 0 /\ tlv [23,0] 0 2 = -12 /\
     tlv [23,13,50,52,48,50,50,57,48,48,48,48,48,48,90] 0 15 = 0) /\
    -- GeneralizedTime at a nonzero offset. Exercise all seven two-digit fields,
    -- the century exception and a fraction longer than either year component.
    (let gen := fun (v : List Int) =>
       x509_checked_der_prim_val_ok_p_typed (99 :: v) 24 1 v.length
     let leap : List Int := [50,48,48,48,48,50,50,57]
     let clock : List Int := [50,51,53,56,53,55]
     let stamp := leap ++ clock
     gen (stamp ++ [90]) = true /\ gen (stamp ++ [122]) = false /\
     gen (stamp ++ [46,90]) = false /\ gen (stamp ++ [46,49,90]) = true /\
     gen (stamp ++ [44,49,90]) = false /\ gen (stamp ++ [46,49,48,90]) = false /\
     gen (stamp ++ [46,49,47,53,90]) = false /\ gen (stamp ++ [46,49,58,53,90]) = false /\
     gen (stamp ++ [46,48,57,90]) = true /\
     gen (stamp ++ [46] ++ List.replicate 24 49 ++ [90]) = true /\
     gen (leap ++ [50,52,48,48,48,48,90]) = false /\
     gen (leap ++ [48,48,54,48,48,48,90]) = false /\
     gen (leap ++ [48,48,48,48,54,48,90]) = false /\
     gen ([49,57,48,48,48,50,50,57] ++ clock ++ [90]) = false /\
     gen ([49,57,57,54,48,50,50,57] ++ clock ++ [90]) = true /\
     gen ([48,48,48,48,48,49,48,49] ++ clock ++ [90]) = true /\
     gen ([65,48,50,52,48,49,48,49] ++ clock ++ [90]) = false /\
     gen ([50,48,65,52,48,49,48,49] ++ clock ++ [90]) = false /\
     gen ([50,48,50,52,49,51,48,49] ++ clock ++ [90]) = false /\
     gen ([50,48,50,52,48,49,51,50] ++ clock ++ [90]) = false) /\
    -- Stop at the supplied end, not the backing array length. Inspect identifier
    -- offsets directly so a later length error cannot mask a bad continuation.
    (let tag := x509_checked_der_read_ext_tag_typed
     let tlv := x509_checked_validate_ext_der_tlv_typed
     let v : List Int := [99,159,129,128,128,127,0]
     tag v 1 2 = -2 /\ tag v 1 3 = -2 /\ tag v 1 4 = -2 /\ tag v 1 5 = -2 /\
     tag v 1 6 = 6 /\ tag [99,159,127] 1 3 = 3 /\ tag [99,159,129,127] 1 4 = 4 /\
     tag [99,159,129,128,127] 1 5 = 5 /\ tag [99,159,129,128,128,128] 1 6 = -12 /\
     tlv v 1 7 = 0 /\ tlv [5,0] 1 1 = -12 /\ tlv [5,0] 0 3 = -12 /\
     tlv [99,1,1,0] 1 4 = 0 /\ tlv [99,1,1,1] 1 4 = -12 /\
     tlv [48,0,5,0] 0 4 = -12 /\ tlv [4,129,1,0] 0 4 = -3 /\ tlv [4,2,0] 0 3 = -2) /\
    -- Independent bits: BC critical = 2^24, SAN critical = 2^23, pathLen 2 = 3 * 2^16.
    (let step := fun (oid : Int) (v : List Int) =>
       x509_checked_validate_one_ext_payload_typed ([85,29,oid] ++ v) 0 3 3 (3 + v.length)
     let san := step 17 [48,3,130,1,97]
     let eku := step 37 [48,3,6,1,42]
     let unk := step 99 [159,31,0]
     let ku := step 15 [3,2,2,4]
     step 19 [48,0] false (-1) 32768 true false = 8421376 /\
     step 19 [48,3,1,1,255] true (-1) 1024 false false = 23331840 /\
     san true 2 1024 false false = 8586240 /\ san false 2 1024 false true = 16974848 /\
     san false 2 1024 true true = 25363456 /\ eku true 2 1024 false false = 197632 /\
     eku false 2 1024 true false = 8586240 /\ eku false 2 1024 false true = 16974848 /\
     unk false 2 1024 true false = 8586240 /\ unk false 2 1024 false true = 16974848 /\
     ku true 2 0 true false = 8586240 /\ ku true 2 0 false true = 16974848 /\
     step 15 [3,2,8,0] true (-1) 0 false false = -13 /\
     step 37 [48,0] false (-1) 0 false false = -12 /\
     step 99 [5,1,0] false (-1) 0 false false = -12) /\
    -- Full transitions through the extracted v3 entry point, including duplicate,
    -- budget and terminal checks. The summary stores SAN critical at bit 29.
    (let opts := fun (v : List Int) (cap : Int) =>
       let n := Int.ofNat v.length
       x509_checked_validate_tbs_opt_typed ([163,2 + n,48,n] ++ v) 0 (4 + n) 2 cap
     let bc : List Int := [48,18,6,3,85,29,19,1,1,255,4,8,48,6,1,1,255,2,1,2]
     let nc : List Int := [48,12,6,3,85,29,19,4,5,48,3,1,1,255]
     let ku : List Int := [48,14,6,3,85,29,15,1,1,255,4,4,3,2,2,4]
     let san : List Int := [48,15,6,3,85,29,17,1,1,255,4,5,48,3,130,1,97]
     let eku : List Int := [48,12,6,3,85,29,37,4,5,48,3,6,1,42]
     let unk : List Int := [48,10,6,3,85,29,99,4,3,159,31,0]
     opts unk 1 = 65536 /\ opts (unk ++ eku) 1 = -8 /\ opts (unk ++ eku) 2 = 131072 /\
     opts (unk ++ eku ++ eku) 3 = -11 /\ opts (nc ++ san ++ ku) 3 = -13 /\
     opts (nc ++ ku ++ san ++ unk) 4 = -13 /\ opts (nc ++ san ++ unk ++ ku) 4 = -13 /\
     opts (bc ++ ku ++ san) 3 = 549651456 /\ opts (san ++ ku ++ bc) 3 = 549651456 /\
     opts (bc ++ eku ++ ku) 3 = 12780544 /\ opts (ku ++ unk ++ bc) 3 = 12780544 /\
     opts (bc ++ ku ++ unk) 3 = 12780544 /\ opts (bc ++ ku ++ eku) 3 = 12780544 /\
     opts (san ++ eku ++ unk) 3 = 537067520 /\ opts (bc ++ san) 2 = -13) := by
  refine And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ ?_)))
  all_goals decide +kernel

/-! ## Section 6: Complete Axiom Audit (100% of Public Theorems) -/

#print axioms x509_meta_new_exact
#print axioms x509_meta_fail_clears_all_spans
#print axioms x509_flags_bounds_exact
#print axioms x509_der_read_len_nonmalleable_universal
#print axioms x509_validate_into_undersized_meta_universal
#print axioms x509_validate_into_reused_overwrite_universal
#print axioms x509_version_explicit_v1_and_reqv3_universal
#print axioms x509_alg_substitution_impossibility_universal
#print axioms x509_v1_v2_version_gated_fields_universal
#print axioms x509_serial_strict_universal
#print axioms x509_validity_inverted_and_calendar_universal
#print axioms x509_basic_constraints_rules_universal
#print axioms x509_key_cert_sign_without_ca_universal
#print axioms x509_unknown_critical_ext_universal
#print axioms x509_san_nul_cve_2009_2408_and_ip_universal
#print axioms x509_name_and_alg_id_strict_universal
#print axioms x509_61bit_range_safety_universal
#print axioms x509_cap_monotonicity_universal
#print axioms x509_wrapper_propagation_universal
#print axioms x509_all_15_error_codes_pinned
#print axioms x509_end_to_end_valid_certs_witnesses
#print axioms x509_encoders_roundtrip_and_untouched_witnesses
#print axioms x509_extension_mutation_witnesses

end X509CheckedProof
