-- @alien-proof: extracted
/-
  UriCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/uri_checked.aln` (RFC 3986 Strict URI/URL, IPv4/IPv6 Host Literal,
  DNS LDH Hostname, Canonical Percent-Encoding, Anti-SSRF & Path-Traversal Validator +
  Canonical Checked Encoders), extracted mechanically into `UriCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import AlienTypedPrelude
import UriCheckedExtracted

namespace UriCheckedProof
open AlienPrelude AlienTypedPrelude UriCheckedExtracted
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


/-! ## Section 1: Shared Buffer, Meta, Flags & Scheme Bitmask Lemmas -/

private theorem put_i64_len (m : List Int) (i v : Int) :
    aI64VecLenTyped (uri_checked_put_i64_typed m i v) = aI64VecLenTyped m := by
  unfold uri_checked_put_i64_typed; split <;> simp only [alien_i64Len_set]

private theorem put_i64_ref_same (m : List Int) (i v : Int) (h0 : 0 <= i) (h1 : i < aI64VecLenTyped m) :
    aI64VecRefTyped (uri_checked_put_i64_typed m i v) i = v := by
  unfold uri_checked_put_i64_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte]
  exact alien_i64Ref_set_same m i v h0 h1

private theorem put_i64_ref_ne (m : List Int) (i j v : Int) (hj : 0 <= j) (hne : Ne j i) :
    aI64VecRefTyped (uri_checked_put_i64_typed m i v) j = aI64VecRefTyped m j := by
  unfold uri_checked_put_i64_typed; split
  . rename_i h; simp only [lG] at h; exact alien_i64Ref_set_ne m i j v (by omega) hj hne
  . rfl

private theorem get_u8_eq (xs : List Int) (i : Int) (h0 : 0 <= i) (h1 : i < aU8VecLenTyped xs) :
    uri_checked_get_u8_typed xs i = aU8VecRefTyped xs i := by
  unfold uri_checked_get_u8_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte]

private theorem check_span_iff (n pos k : Int) :
    uri_checked_check_span_typed n pos k = true <-> 0 <= n /\ 0 <= pos /\ pos <= n /\ 0 <= k /\ k <= n - pos := by
  unfold uri_checked_check_span_typed; simp only [lG]; omega

private theorem meta_write_len (m : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 : Int) :
    aI64VecLenTyped (uri_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11) = aI64VecLenTyped m := by
  unfold uri_checked_meta_write_typed; split <;> simp only [put_i64_len]

private theorem meta_fail_len (m : List Int) (err : Int) :
    aI64VecLenTyped (uri_checked_meta_fail_typed m
        err) = aI64VecLenTyped m := meta_write_len m err _ _ _ _ _ _ _ _ _ _ _

private theorem meta_write_slot0 (m : List Int) (hm : 12 <= aI64VecLenTyped m)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 : Int) :
    uri_checked_uri_meta_rc_typed (uri_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11) = s0 := by
  have := meta_write_len m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11
  unfold uri_checked_uri_meta_rc_typed uri_checked_get_i64_typed; simp (disch := omega) only [lD, lB, *]
  unfold uri_checked_meta_write_typed; simp (disch := omega) only [lD, lB, *]
  simp (disch := first | omega | (simp only [put_i64_len]; omega)) only [put_i64_ref_ne, put_i64_ref_same, reduceIte]

private theorem meta_fail_rc (m : List Int) (hm : 12 <= aI64VecLenTyped m) (err : Int) :
    uri_checked_uri_meta_rc_typed (uri_checked_meta_fail_typed m err) = err :=
  meta_write_slot0 m hm err _ _ _ _ _ _ _ _ _ _ _

private theorem meta_new_len : aI64VecLenTyped uri_checked_uri_meta_new_typed = 12 := alien_i64Len_make 12 (-1) (by
    omega)

private theorem dite_or_true {c : Prop} [Decidable c] : (if _h : c then true else true) = true := by
  split <;> rfl

private theorem cond_valid_false (b1 b2 : Bool) (c : Int) (h1 : b1 = true) (h2 : b2 = true) (hc : 1 <= c) :
    (if _h : (!b1) = true then true else if _h : (!b2) = true then true else decide (c < 1)) = false := by
  subst h1 h2; simp only [lB, reduceDIte]; omega

private theorem cond_invalid_true (b1 : Bool) (c : Int) :
    (if _h : (!b1) = true then true else if _h : (!false) = true then true else decide (c < 1)) = true := by
  cases b1 <;> rfl

/-- `uri-meta-new` allocates exactly 12 slots all initialized to `-1`. -/
theorem uri_meta_new_exact :
    aI64VecLenTyped uri_checked_uri_meta_new_typed = 12 /\
    forall i : Int, 0 <= i -> i < 12 -> aI64VecRefTyped uri_checked_uri_meta_new_typed i = -1 :=
  And.intro (alien_i64Len_make 12 (-1) (by omega)) (fun i h0 h1 => alien_i64Ref_make 12 (-1) i h0 h1)

/-- `meta-fail` preserves `meta` length `>= 12`, writes `err` to slot `0`, and clears ALL slots `1..11` to `-1`. -/
theorem uri_meta_fail_clears_all_spans (m : List Int) (hm : 12 <= aI64VecLenTyped m) (err : Int) :
    let out := uri_checked_meta_fail_typed m err
    aI64VecLenTyped out = aI64VecLenTyped m /\
    uri_checked_uri_meta_rc_typed out = err /\
    (forall k : Int, 1 <= k -> k <= 11 -> aI64VecRefTyped out k = -1) := by
  refine (And.intro (meta_fail_len m err) (And.intro (meta_fail_rc m hm err) (fun k hk0 hk1 => ?_)))
  unfold uri_checked_meta_fail_typed uri_checked_meta_write_typed
  simp (disch := omega) only [lD, lB, reduceIte, reduceDIte]
  rcases (show k = 1 \/ k = 2 \/ k = 3 \/ k = 4 \/ k = 5 \/ k = 6 \/ k = 7 \/ k = 8 \/ k = 9 \/ k = 10 \/ k = 11 by
      omega)
    with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
  simp (disch := first | omega | (simp only [put_i64_len]; omega)) only [put_i64_ref_ne, put_i64_ref_same]

/-- `uri-flags-valid?` holds iff `0 <= flags <= 31`, and ANY out-of-range `flags` (`< 0` or `> 31`) causes
    `uri-validate-into`, `uri-validate`, `uri-validate-pct`, and `uri-encode-origin-check` to return `-1`. -/
theorem uri_flags_bounds_exact (flags : Int) :
    (uri_checked_uri_flags_valid_p_typed flags = true <-> 0 <= flags /\ flags <= 31) /\
    ((flags < 0 \/ flags > 31) ->
      (forall buf pos n mask cap m, 12 <= aI64VecLenTyped m ->
        uri_checked_uri_meta_rc_typed
          (uri_checked_uri_validate_into_typed buf pos n flags mask cap m) = -1) /\
      (forall buf pos n mask cap,
        uri_checked_uri_validate_typed buf pos n flags mask cap = -1) /\
      (forall buf pos ed,
        uri_checked_uri_validate_pct_typed buf pos ed flags = -1) /\
      (forall sc ho pt pa hq qu hf fr mask dl doff,
        uri_checked_uri_encode_origin_check_typed sc ho pt pa hq qu hf fr flags mask dl doff = -1)) := by
  have hiff : uri_checked_uri_flags_valid_p_typed flags = true <-> 0 <= flags /\ flags <= 31 := by
    unfold uri_checked_uri_flags_valid_p_typed; simp only [lG]
  refine And.intro hiff (fun hout => ?_)
  have hfv : uri_checked_uri_flags_valid_p_typed flags = false := by
    cases h : uri_checked_uri_flags_valid_p_typed flags; rfl; have := hiff.mp h; omega
  refine And.intro (fun buf pos n mask cap m hm => ?_) (And.intro (fun buf pos n mask cap => ?_)
    (And.intro (fun buf pos ed => ?_) (fun sc ho pt pa hq qu hf fr mask dl doff => ?_)))
  . have := meta_fail_rc m hm (-1)
    unfold uri_checked_uri_validate_into_typed; simp -zeta only [show Not (aI64VecLenTyped m < 12) by omega, hfv,
      cond_invalid_true, reduceDIte, this]
  all_goals (first | unfold uri_checked_uri_validate_typed | unfold uri_checked_uri_validate_pct_typed |
    unfold uri_checked_uri_encode_origin_check_typed); simp -zeta only [hfv, cond_invalid_true, lB, dite_or_true,
    reduceDIte]

/-- Exact bitmask for every known scheme ID `1..6` and `0` outside `1..6`. -/
theorem uri_scheme_mask_exact :
    uri_checked_uri_scheme_mask_typed 1 = 1 /\
    uri_checked_uri_scheme_mask_typed 2 = 2 /\
    uri_checked_uri_scheme_mask_typed 3 = 4 /\
    uri_checked_uri_scheme_mask_typed 4 = 8 /\
    uri_checked_uri_scheme_mask_typed 5 = 16 /\
    uri_checked_uri_scheme_mask_typed 6 = 32 /\
    (forall sid : Int, (sid < 1 \/ sid > 6) -> uri_checked_uri_scheme_mask_typed sid = 0) := by
  refine And.intro (by decide) (And.intro (by decide) (And.intro (by decide) (And.intro (by decide) (And.intro
    (by decide) (And.intro (by decide) (fun sid h => ?_))))))
  unfold uri_checked_uri_scheme_mask_typed; repeat (first | rfl | (split <;> try omega))

/-- Exact allowlist semantics: `mask = -1` permits all `1..6`, `mask = 0` rejects all `1..6`, each `uri-scheme-mask
    sid` permits `sid` and rejects all other `sid'`, and out-of-range IDs are always `false`. -/
theorem uri_scheme_allowed_exact :
    (forall sid : Int, 1 <= sid -> sid <= 6 ->
      uri_checked_uri_scheme_allowed_p_typed (-1) sid = true /\
      uri_checked_uri_scheme_allowed_p_typed 0 sid = false /\
      uri_checked_uri_scheme_allowed_p_typed (uri_checked_uri_scheme_mask_typed sid) sid = true) /\
    (forall mask sid : Int, (sid < 1 \/ sid > 6) ->
      uri_checked_uri_scheme_allowed_p_typed mask sid = false) := by
  refine And.intro (fun sid h1 h6 => ?_) (fun mask sid h => ?_)
  . rcases (show sid = 1 \/ sid = 2 \/ sid = 3 \/ sid = 4 \/ sid = 5 \/ sid = 6 by
      omega) with rfl | rfl | rfl | rfl | rfl | rfl <;>
      decide
  . unfold uri_checked_uri_scheme_allowed_p_typed; repeat (first | rfl | (split <;> try omega))

/-! ## Section 2: RFC 3986 Character Classes, Illegal-Byte Impossibility & Percent-Encoding -/

/-- Exact RFC 3986 Section 2.3 `unreserved` specification (`ALPHA / DIGIT / "-" / "." / "_" / "~"`). -/
theorem uri_unreserved_exact (b : Int) :
    uri_checked_uri_unreserved_p_typed b = true <->
      (65 <= b /\ b <= 90) \/ (97 <= b /\ b <= 122) \/ (48 <= b /\ b <= 57) \/
      b = 45 \/ b = 46 \/ b = 95 \/ b = 126 := by
  unfold uri_checked_uri_unreserved_p_typed
  simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  constructor <;> intro h <;> omega

/-- Exact global illegal-byte specification: all CTLs (`0x00..0x1f`, `0x7f`), SP (`0x20`), non-ASCII (`>= 0x80`),
    and backslash `\` (`0x5c`). -/
theorem uri_illegal_byte_exact (b : Int) :
    uri_checked_uri_illegal_byte_p_typed b = true <-> b <= 32 \/ b >= 127 \/ b = 92 := by
  unfold uri_checked_uri_illegal_byte_p_typed
  simp only [Bool.or_eq_true, decide_eq_true_eq]
  constructor <;> intro h <;> omega

private theorem scan_illegal_bad (buf : List Int) (i ed j rem : Int) (h : rem >= 0) (hij : i <= j) (hje : j < ed)
    (hjk : j < i + rem) (hbad : uri_checked_uri_illegal_byte_p_typed (uri_checked_get_u8_typed buf j) = true) :
    uri_checked_scan_illegal_loop_typed buf i ed rem h = -3 := by
  generalize hk : rem.toNat = k; induction k generalizing i rem <;> rw [uri_checked_scan_illegal_loop_typed]
  . omega
  . by_cases hji : j = i
    . subst hji; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    . simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]

/-- Universal Backslash / CTL / SP / Non-ASCII Injection Impossibility: for every valid span, `flags`, `mask`,
    and `max-uri-len >= n`, any illegal byte (`< 0x21`, `>= 0x7F`, or `'\\'`) inside `[pos, pos+n)` returns `-3`. -/
theorem uri_backslash_ctl_impossibility (buf : List Int) (pos n flags mask max_len j : Int)
    (hspan : uri_checked_check_span_typed (aU8VecLenTyped buf) pos n = true)
    (hflags : uri_checked_uri_flags_valid_p_typed flags = true)
    (hcap1 : 1 <= max_len) (hcap2 : n <= max_len)
    (hj0 : pos <= j) (hj1 : j < pos + n)
    (hbad : uri_checked_uri_illegal_byte_p_typed (uri_checked_get_u8_typed buf j) = true) :
    uri_checked_uri_validate_typed buf pos n flags mask max_len = -3 /\
    (forall m : List Int, 12 <= aI64VecLenTyped m ->
      uri_checked_uri_meta_rc_typed
        (uri_checked_uri_validate_into_typed buf pos n flags mask max_len m) = -3) := by
  have hsp := (check_span_iff _ _ _).mp hspan
  have hn_pos : 1 <= n := by omega
  have hscan : uri_checked_scan_illegal_typed buf pos (pos + n) = -3 := by
    have := fun h => scan_illegal_bad buf pos (pos + n) j (pos + n - pos) h hj0 hj1 (by omega) hbad
    unfold uri_checked_scan_illegal_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  have hinv := cond_valid_false _ _ max_len hspan hflags hcap1
  have hinto : forall m : List Int, 12 <= aI64VecLenTyped m ->
      uri_checked_uri_meta_rc_typed
        (uri_checked_uri_validate_into_typed buf pos n flags mask max_len m) = -3 := by
    intro m hm; have := meta_fail_rc m hm (-3)
    unfold uri_checked_uri_validate_into_typed
    simp -zeta -zetaDelta only [show Not (aI64VecLenTyped m < 12) by omega, hinv, Bool.false_eq_true, show Not (n >
        max_len) by omega, show Not (n = 0) by omega, reduceDIte]
    dsimp only; simp -zeta -zetaDelta only [hscan, show (-3 : Int) < 0 by omega, reduceDIte, this]
  refine (And.intro ?_ hinto)
  unfold uri_checked_uri_validate_typed
  simp -zeta -zetaDelta only [hinv, Bool.false_eq_true, show Not (n > max_len) by omega, reduceDIte]
  exact hinto uri_checked_uri_meta_new_typed (by rw [meta_new_len]; omega)

/-- Concrete witnesses for `uri-validate-pct`: acceptance (`0`) of canonical uppercase `%20`/`%21`/`%3A` at
    `flags = 31`, lowercase `%2f` at `flags = 0`, and `%2F` at `flags = 4`; bounds/flags rejection (`-1`); malformed
    `%XX` (`-4`); non-canonical hex or unreserved escapes under `FLAG-CANONICAL-PCT = 4` (`-5`); and forbidden
    `%00`/`%2F`/`%2f`/`%5C`/`%5c` under `FLAG-NO-DOT-SEGMENTS = 8` (`-5`). -/
theorem uri_validate_pct_exact :
    uri_checked_uri_validate_pct_typed [37, 50, 48] 0 3 31 = 0 /\
    uri_checked_uri_validate_pct_typed [37, 50, 49] 0 3 31 = 0 /\
    uri_checked_uri_validate_pct_typed [37, 51, 65] 0 3 31 = 0 /\
    uri_checked_uri_validate_pct_typed [37, 50, 102] 0 3 0 = 0 /\
    uri_checked_uri_validate_pct_typed [37, 50, 70] 0 3 4 = 0 /\
    uri_checked_uri_validate_pct_typed [37, 50, 48] (-1) 3 0 = -1 /\
    uri_checked_uri_validate_pct_typed [37, 50, 48] 0 4 0 = -1 /\
    uri_checked_uri_validate_pct_typed [37, 50, 48] 0 3 32 = -1 /\
    uri_checked_uri_validate_pct_typed [65, 50, 48] 0 3 0 = -4 /\
    uri_checked_uri_validate_pct_typed [37, 50] 0 2 0 = -4 /\
    uri_checked_uri_validate_pct_typed [37, 90, 90] 0 3 0 = -4 /\
    uri_checked_uri_validate_pct_typed [37, 50, 71] 0 3 0 = -4 /\
    uri_checked_uri_validate_pct_typed [37, 50, 97] 0 3 4 = -5 /\
    uri_checked_uri_validate_pct_typed [37, 50, 102] 0 3 4 = -5 /\
    uri_checked_uri_validate_pct_typed [37, 97, 48] 0 3 4 = -5 /\
    uri_checked_uri_validate_pct_typed [37, 52, 49] 0 3 4 = -5 /\
    uri_checked_uri_validate_pct_typed [37, 55, 69] 0 3 4 = -5 /\
    uri_checked_uri_validate_pct_typed [37, 48, 48] 0 3 8 = -5 /\
    uri_checked_uri_validate_pct_typed [37, 50, 70] 0 3 8 = -5 /\
    uri_checked_uri_validate_pct_typed [37, 50, 102] 0 3 8 = -5 /\
    uri_checked_uri_validate_pct_typed [37, 53, 67] 0 3 8 = -5 /\
    uri_checked_uri_validate_pct_typed [37, 53, 99] 0 3 8 = -5 := by
  decide

/-! ## Section 3: Dangerous-Scheme Impossibility & Scheme Classification Soundness -/

/-- Exact scheme classification for all 6 canonical scheme classes, invalid syntax (`-2`), and all 5 hard-rejected
    dangerous schemes (`javascript`, `data`, `file`, `gopher`, `vbscript`, case-insensitively returning `-12`). -/
theorem uri_scheme_classify_exact :
    uri_checked_classify_scheme_typed [104, 116, 116, 112] 0 4 = 1 /\
    uri_checked_classify_scheme_typed [72, 84, 84, 80] 0 4 = 1 /\
    uri_checked_classify_scheme_typed [104, 116, 116, 112, 115] 0 5 = 2 /\
    uri_checked_classify_scheme_typed [72, 116, 84, 112, 83] 0 5 = 2 /\
    uri_checked_classify_scheme_typed [119, 115] 0 2 = 3 /\
    uri_checked_classify_scheme_typed [119, 115, 115] 0 3 = 4 /\
    uri_checked_classify_scheme_typed [102, 116, 112] 0 3 = 5 /\
    uri_checked_classify_scheme_typed [117, 114, 110] 0 3 = 6 /\
    uri_checked_classify_scheme_typed [99, 117, 115, 116, 111, 109, 43, 118, 49, 46, 48, 45, 120] 0 13 = 6 /\
    uri_checked_classify_scheme_typed [] 0 0 = -2 /\
    uri_checked_classify_scheme_typed [49, 104, 116, 116, 112] 0 5 = -2 /\
    uri_checked_classify_scheme_typed [104, 116, 95, 116, 112] 0 5 = -2 /\
    uri_checked_classify_scheme_typed [106, 97, 118, 97, 115, 99, 114, 105, 112, 116] 0 10 = -12 /\
    uri_checked_classify_scheme_typed [74, 97, 86, 97, 83, 99, 82, 105, 80, 116] 0 10 = -12 /\
    uri_checked_classify_scheme_typed [100, 97, 116, 97] 0 4 = -12 /\
    uri_checked_classify_scheme_typed [68, 65, 84, 65] 0 4 = -12 /\
    uri_checked_classify_scheme_typed [102, 105, 108, 101] 0 4 = -12 /\
    uri_checked_classify_scheme_typed [70, 105, 76, 101] 0 4 = -12 /\
    uri_checked_classify_scheme_typed [103, 111, 112, 104, 101, 114] 0 6 = -12 /\
    uri_checked_classify_scheme_typed [71, 79, 80, 72, 69, 82] 0 6 = -12 /\
    uri_checked_classify_scheme_typed [118, 98, 115, 99, 114, 105, 112, 116] 0 8 = -12 /\
    uri_checked_classify_scheme_typed [86, 98, 83, 99, 82, 105, 80, 116] 0 8 = -12 := by
  decide +kernel

private theorem dangerous_uri_returns_neg12 (buf : List Int) (colon : Int)
    (hn : 0 < aU8VecLenTyped buf)
    (hscan : uri_checked_scan_illegal_typed buf 0 (aU8VecLenTyped buf) = 0)
    (hcol : uri_checked_find_colon_typed buf 0 (aU8VecLenTyped buf) = colon)
    (hcol0 : 0 <= colon)
    (hcls : uri_checked_classify_scheme_typed buf 0 colon = -12) :
    forall (flags mask max_len : Int),
      0 <= flags -> flags <= 31 -> aU8VecLenTyped buf <= max_len ->
      uri_checked_uri_validate_typed buf 0 (aU8VecLenTyped buf) flags mask max_len = -12 := by
  intro flags mask max_len hf0 hf1 hcap
  have hspan : uri_checked_check_span_typed (aU8VecLenTyped buf) 0 (aU8VecLenTyped buf) = true := by
    rw [check_span_iff]; omega
  have hfv : uri_checked_uri_flags_valid_p_typed flags = true := (uri_flags_bounds_exact flags).1.mpr (And.intro hf0
      hf1)
  have hinv := cond_valid_false _ _ max_len hspan hfv (by omega)
  have hgt : Not (aU8VecLenTyped buf > max_len) := by omega
  have hne0 : Not (aU8VecLenTyped buf = 0) := by omega
  have hlt12 : Not (aI64VecLenTyped uri_checked_uri_meta_new_typed < 12) := by rw [meta_new_len]; omega
  unfold uri_checked_uri_validate_typed
  simp only [hinv, Bool.false_eq_true, hgt, reduceDIte]
  unfold uri_checked_uri_validate_into_typed
  simp only [hlt12, hinv, Bool.false_eq_true, hgt, hne0,
             show (0 : Int) + aU8VecLenTyped buf = aU8VecLenTyped buf by omega,
             hscan, show Not ((0 : Int) < 0) by omega, hcol, show Not (colon < 0) by omega,
             hcls, show (-12 : Int) < 0 by omega, reduceDIte]
  -- `rw`, not `exact`: a changed code then fails at once instead of timing out in unification
  rw [meta_fail_rc uri_checked_uri_meta_new_typed (by rw [meta_new_len]; omega) (-12)]

/-- Universal Dangerous-Scheme Impossibility: for any valid non-empty span (`n != 0`, `1 <= max-uri-len`,
    `n <= max-uri-len`), valid `flags`, all `allowed-scheme-mask`, a clean illegal-byte scan (`scan-illegal >= 0`),
    and `find-colon = colon >= 0`, whenever `classify-scheme` returns `-12`, `uri-validate` returns `-12` and
    `uri-validate-into` writes status `-12` to any metadata vector with `>= 12` slots. -/
theorem uri_dangerous_scheme_universal (buf : List Int) (pos n flags mask max_len colon : Int)
    (hspan : uri_checked_check_span_typed (aU8VecLenTyped buf) pos n = true)
    (hflags : uri_checked_uri_flags_valid_p_typed flags = true)
    (hcap1 : 1 <= max_len) (hcap2 : n <= max_len) (hn : Ne n 0)
    (hscan : 0 <= uri_checked_scan_illegal_typed buf pos (pos + n))
    (hcol : uri_checked_find_colon_typed buf pos (pos + n) = colon) (hcol0 : 0 <= colon)
    (hcls : uri_checked_classify_scheme_typed buf pos colon = -12) :
    uri_checked_uri_validate_typed buf pos n flags mask max_len = -12 /\
    (forall m : List Int, 12 <= aI64VecLenTyped m ->
      uri_checked_uri_meta_rc_typed
        (uri_checked_uri_validate_into_typed buf pos n flags mask max_len m) = -12) := by
  have hinv := cond_valid_false _ _ max_len hspan hflags hcap1
  have hgt : Not (n > max_len) := by omega
  have hinto : forall m : List Int, 12 <= aI64VecLenTyped m ->
      uri_checked_uri_meta_rc_typed
        (uri_checked_uri_validate_into_typed buf pos n flags mask max_len m) = -12 := by
    intro m hm; have := meta_fail_rc m hm (-12)
    unfold uri_checked_uri_validate_into_typed
    simp -zeta -zetaDelta only [show Not (aI64VecLenTyped m < 12) by omega, hinv, Bool.false_eq_true, hgt, hn,
        reduceDIte]
    dsimp only; simp -zeta -zetaDelta only [show Not (uri_checked_scan_illegal_typed buf pos (pos + n) < 0) by omega,
        hcol, show Not (colon < 0) by omega, hcls, show (-12 : Int) < 0 by omega, reduceDIte, this]
  refine (And.intro ?_ hinto)
  unfold uri_checked_uri_validate_typed
  simp -zeta -zetaDelta only [hinv, Bool.false_eq_true, hgt, reduceDIte]
  exact hinto uri_checked_uri_meta_new_typed (by rw [meta_new_len]; omega)

private theorem u8Len_eq_nat (xs : List Int) : aU8VecLenTyped xs = (xs.length : Int) := Int.ofNat_eq_natCast _

private theorem get_u8_append_left (pfx rest : List Int) (i : Int) (h0 : 0 <= i) (h1 : i < (pfx.length : Int)) :
    uri_checked_get_u8_typed (pfx ++ rest) i = uri_checked_get_u8_typed pfx i := by
  have hlt : i.toNat < pfx.length := by omega
  rw [get_u8_eq (pfx ++ rest) i h0 (by rw [u8Len_eq_nat, List.length_append]; omega),
    get_u8_eq pfx i h0 (by rw [u8Len_eq_nat]; omega)]
  simp only [aU8VecRefTyped, show Not (i < 0) by omega, reduceIte, List.getElem?_append_left hlt]

private theorem scan_stop_append_left (pfx rest : List Int) (i ed cls rem : Int) (h : rem >= 0) (hi : 0 <= i)
    (hed : ed <= (pfx.length : Int)) :
    uri_checked_scan_stop_loop_typed (pfx ++
        rest) i ed cls rem h = uri_checked_scan_stop_loop_typed pfx i ed cls rem h := by
  generalize hk : rem.toNat = k; induction k generalizing i rem <;>
    rw [uri_checked_scan_stop_loop_typed, uri_checked_scan_stop_loop_typed] <;>
    by_cases i >= ed <;> simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, get_u8_append_left, *]

private theorem scan_stop_hits_colon_append (pfx rest : List Int)
    (hstep : forall j : Nat,
        j < pfx.length -> uri_checked_uri_byte_in_class_p_typed 1 (uri_checked_get_u8_typed pfx j) = false)
    (i rem : Int) (h : rem >= 0) (hi : 0 <= i) (hil : i <= (pfx.length : Int))
    (heq : rem = ((pfx ++ 58 :: rest).length : Int) - i) :
    uri_checked_scan_stop_loop_typed (pfx ++ 58 :: rest) i ((pfx ++ 58 :: rest).length : Int) 1 rem h = (pfx.length :
        Int) := by
  have hlen : (pfx.length : Int) + 1 <= ((pfx ++ 58 :: rest).length : Int) := by
    simp only [List.length_append, List.length_cons]; omega
  have h58 : uri_checked_get_u8_typed (pfx ++ 58 :: rest) (pfx.length : Int) = 58 := by
    rw [get_u8_eq _ _ (by omega) (by rw [u8Len_eq_nat]; omega)]
    simp only [aU8VecRefTyped, show Not ((pfx.length : Int) < 0) by omega, reduceIte, Int.toNat_natCast,
      List.getElem?_append_right (Nat.le_refl pfx.length), Nat.sub_self, List.getElem?_cons_zero, Option.getD_some]
    decide
  have hc : uri_checked_uri_byte_in_class_p_typed 1 58 = true := by decide
  have hs : forall j : Int, 0 <= j -> j < (pfx.length : Int) ->
      uri_checked_uri_byte_in_class_p_typed 1 (uri_checked_get_u8_typed (pfx ++ 58 :: rest) j) = false := by
    intro j hj0 hj1; rw [get_u8_append_left _ _ j hj0 hj1, show j = (j.toNat : Int) by omega]; exact hstep _ (by omega)
  generalize hk : (pfx.length - i.toNat) = k; induction k generalizing i rem <;>
    rw [uri_checked_scan_stop_loop_typed]
  . rw [show i = (pfx.length : Int) by omega]; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]

private theorem i64Len_eq_nat (xs : List Int) : aI64VecLenTyped xs = (xs.length : Int) := Int.ofNat_eq_natCast _

private theorem dangerous_prefix_universal_core (pfx : List Int) (rest : List Int) (flags mask max_len : Int)
    (hf0 : 0 <= flags) (hf1 : flags <= 31) (hcap : ((pfx ++ 58 :: rest).length : Int) <= max_len)
    (hpfx_ne : 0 < pfx.length)
    (hscheme : forall j : Nat, j < pfx.length ->
      uri_checked_uri_byte_in_class_p_typed 1 (uri_checked_get_u8_typed pfx j) = false)
    (hcls_buf : uri_checked_classify_scheme_typed (pfx ++ 58 :: rest) 0 (pfx.length : Int) = -12) :
    let buf := pfx ++ 58 :: rest
    let n : Int := aU8VecLenTyped buf
    (0 <= uri_checked_scan_illegal_typed buf 0 n -> uri_checked_uri_validate_typed buf 0 n flags mask max_len = -12) /\
    (uri_checked_uri_validate_typed buf 0 n flags mask max_len < 0) := by
  dsimp only
  have hn := u8Len_eq_nat (pfx ++ 58 :: rest)
  have hlen : (pfx.length : Int) + 1 <= ((pfx ++ 58 :: rest).length : Int) := by
    simp only [List.length_append, List.length_cons]; omega
  have hspan : uri_checked_check_span_typed (aU8VecLenTyped (pfx ++ 58 :: rest)) 0
      (aU8VecLenTyped (pfx ++ 58 :: rest)) = true := by rw [check_span_iff]; omega
  have hfv : uri_checked_uri_flags_valid_p_typed flags = true := (uri_flags_bounds_exact flags).1.mpr (And.intro hf0
      hf1)
  have hinv := cond_valid_false _ _ max_len hspan hfv (by omega)
  have hcol : uri_checked_find_colon_typed (pfx ++ 58 :: rest) 0 (aU8VecLenTyped (pfx ++ 58 :: rest)) =
      (pfx.length : Int) := by
    have := scan_stop_hits_colon_append pfx rest hscheme 0 _ (by omega) (by omega) (by omega) rfl
    have h58 : uri_checked_get_u8_typed (pfx ++ 58 :: rest) (pfx.length : Int) = 58 := by
      rw [get_u8_eq _ _ (by omega) (by rw [u8Len_eq_nat]; omega)]
      simp only [aU8VecRefTyped, show Not ((pfx.length : Int) < 0) by omega, reduceIte, Int.toNat_natCast,
        List.getElem?_append_right (Nat.le_refl pfx.length), Nat.sub_self, List.getElem?_cons_zero, Option.getD_some]
      decide
    unfold uri_checked_find_colon_typed; simp only [hn]; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  have h12 := fun (hsc : 0 <= uri_checked_scan_illegal_typed (pfx ++ 58 :: rest) 0 (aU8VecLenTyped (pfx ++ 58 :: rest)))
    => (uri_dangerous_scheme_universal (pfx ++ 58 :: rest) 0 _ flags mask max_len (pfx.length : Int)
      hspan hfv (by omega) (by omega) (by omega) (by simpa only [Int.zero_add] using hsc)
      (by simpa only [Int.zero_add] using hcol) (by omega) hcls_buf).1
  refine And.intro h12 ?_
  by_cases hsc : uri_checked_scan_illegal_typed (pfx ++ 58 :: rest) 0 (aU8VecLenTyped (pfx ++ 58 :: rest)) < 0
  . have hval : uri_checked_uri_validate_into_typed (pfx ++ 58 :: rest) 0 (aU8VecLenTyped (pfx ++ 58 :: rest)) flags
        mask max_len uri_checked_uri_meta_new_typed =
          uri_checked_meta_fail_typed uri_checked_uri_meta_new_typed (-3) := by
      unfold uri_checked_uri_validate_into_typed
      simp only [meta_new_len, show Not ((12 : Int) < 12) by omega, hinv, Bool.false_eq_true, reduceDIte,
        show Not (aU8VecLenTyped (pfx ++ 58 :: rest) > max_len) by omega,
        show Not (aU8VecLenTyped (pfx ++ 58 :: rest) = 0) by omega, Int.zero_add, hsc]
    unfold uri_checked_uri_validate_typed
    simp only [hinv, Bool.false_eq_true, show Not (aU8VecLenTyped (pfx ++ 58 :: rest) > max_len) by omega, reduceDIte,
      hval, meta_fail_rc uri_checked_uri_meta_new_typed (by rw [meta_new_len]; omega) (-3)]; omega
  . rw [h12 (by omega)]; omega

/-- Universal Dangerous-Scheme Prefix Impossibility: for all trailing bytes `rest`, valid `flags` (`0 <= flags <= 31`),
    all `allowed-scheme-mask`, and `max-uri-len >= 11 + rest.length`,
    `javascript:`/`data:`/`file:`/`gopher:`/`vbscript:` return `-12` when `scan-illegal >= 0` and unconditionally
    return `< 0`. -/
theorem uri_dangerous_scheme_prefix_impossibility (rest : List Int) (flags mask max_len : Int)
    (hf0 : 0 <= flags) (hf1 : flags <= 31) (hcap : 11 + (rest.length : Int) <= max_len) :
    let js := [106, 97, 118, 97, 115, 99, 114, 105, 112, 116] ++ 58 :: rest
    let da := [100, 97, 116, 97] ++ 58 :: rest
    let fi := [102, 105, 108, 101] ++ 58 :: rest
    let go := [103, 111, 112, 104, 101, 114] ++ 58 :: rest
    let vb := [118, 98, 115, 99, 114, 105, 112, 116] ++ 58 :: rest
    (0 <= uri_checked_scan_illegal_typed js 0 (aU8VecLenTyped js) ->
      uri_checked_uri_validate_typed js 0 (aU8VecLenTyped js) flags mask max_len = -12) /\
    (0 <= uri_checked_scan_illegal_typed da 0 (aU8VecLenTyped da) ->
      uri_checked_uri_validate_typed da 0 (aU8VecLenTyped da) flags mask max_len = -12) /\
    (0 <= uri_checked_scan_illegal_typed fi 0 (aU8VecLenTyped fi) ->
      uri_checked_uri_validate_typed fi 0 (aU8VecLenTyped fi) flags mask max_len = -12) /\
    (0 <= uri_checked_scan_illegal_typed go 0 (aU8VecLenTyped go) ->
      uri_checked_uri_validate_typed go 0 (aU8VecLenTyped go) flags mask max_len = -12) /\
    (0 <= uri_checked_scan_illegal_typed vb 0 (aU8VecLenTyped vb) ->
      uri_checked_uri_validate_typed vb 0 (aU8VecLenTyped vb) flags mask max_len = -12) /\
    (uri_checked_uri_validate_typed js 0 (aU8VecLenTyped js) flags mask max_len < 0) /\
    (uri_checked_uri_validate_typed da 0 (aU8VecLenTyped da) flags mask max_len < 0) /\
    (uri_checked_uri_validate_typed fi 0 (aU8VecLenTyped fi) flags mask max_len < 0) /\
    (uri_checked_uri_validate_typed go 0 (aU8VecLenTyped go) flags mask max_len < 0) /\
    (uri_checked_uri_validate_typed vb 0 (aU8VecLenTyped vb) flags mask max_len < 0) := by
  dsimp only
  have hjs_cls : uri_checked_classify_scheme_typed ([106, 97, 118, 97, 115, 99, 114, 105, 112,
      116] ++ 58 :: rest) 0 10 = -12 := by
    have hs := (scan_stop_append_left [106, 97, 118, 97, 115, 99, 114, 105, 112,
        116] (58 :: rest) 1 10 1 9 (by decide) (by omega) (by decide)).trans
      (by decide +kernel : uri_checked_scan_stop_loop_typed [106, 97, 118, 97, 115, 99, 114, 105, 112,
          116] 1 10 1 9 (by decide) = 10)
    have hl : Not ((10 : Int) > aU8VecLenTyped ([106, 97, 118, 97, 115, 99, 114, 105, 112,
        116] ++ 58 :: rest)) := by simp [u8Len_eq_nat]; omega
    have hg := fun k (h0 : 0 <= k) (h1 : k < 10) => get_u8_append_left [106, 97, 118, 97, 115, 99, 114, 105, 112,
        116] (58 :: rest) k h0 h1
    have hc :
      uri_checked_ascii_alpha_p_typed (uri_checked_get_u8_typed [106, 97, 118, 97, 115, 99, 114, 105, 112,
          116] 0) = true /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [106, 97, 118, 97, 115, 99, 114, 105, 112,
          116] 0) = 106 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [106, 97, 118, 97, 115, 99, 114, 105, 112, 116] 1) = 97 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [106, 97, 118, 97, 115, 99, 114, 105, 112,
          116] 2) = 118 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [106, 97, 118, 97, 115, 99, 114, 105, 112, 116] 3) = 97 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [106, 97, 118, 97, 115, 99, 114, 105, 112,
          116] 4) = 115 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [106, 97, 118, 97, 115, 99, 114, 105, 112, 116] 5) = 99 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [106, 97, 118, 97, 115, 99, 114, 105, 112,
          116] 6) = 114 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [106, 97, 118, 97, 115, 99, 114, 105, 112,
          116] 7) = 105 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [106, 97, 118, 97, 115, 99, 114, 105, 112,
          116] 8) = 112 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [106, 97, 118, 97, 115, 99, 114, 105, 112,
          116] 9) = 116 := by decide
    unfold uri_checked_classify_scheme_typed
    simp only [Int.zero_add, Int.sub_zero, Int.reduceSub, Int.reduceLT, Int.reduceGT, Int.reduceLE, Int.reduceGE,
      Int.reduceEq, lB, reduceDIte, hc, hl, hs, hg 0 (by decide) (by decide), hg 1 (by decide) (by decide),
      hg 2 (by decide) (by decide), hg 3 (by decide) (by decide), hg 4 (by decide) (by decide),
      hg 5 (by decide) (by decide), hg 6 (by decide) (by decide), hg 7 (by decide) (by decide),
      hg 8 (by decide) (by decide), hg 9 (by decide) (by decide)]
  have hda_cls : uri_checked_classify_scheme_typed ([100, 97, 116, 97] ++ 58 :: rest) 0 4 = -12 := by
    have hs := (scan_stop_append_left [100, 97, 116, 97] (58 :: rest) 1 4 1 3 (by decide) (by omega) (by decide)).trans
      (by decide +kernel : uri_checked_scan_stop_loop_typed [100, 97, 116, 97] 1 4 1 3 (by decide) = 4)
    have hl : Not ((4 : Int) > aU8VecLenTyped ([100, 97, 116, 97] ++ 58 :: rest)) := by simp [u8Len_eq_nat]; omega
    have hg := fun k (h0 : 0 <= k) (h1 : k < 4) => get_u8_append_left [100, 97, 116, 97] (58 :: rest) k h0 h1
    have hc : uri_checked_ascii_alpha_p_typed (uri_checked_get_u8_typed [100, 97, 116, 97] 0) = true /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [100, 97, 116, 97] 0) = 100 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [100, 97, 116, 97] 1) = 97 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [100, 97, 116, 97] 2) = 116 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [100, 97, 116, 97] 3) = 97 := by decide
    unfold uri_checked_classify_scheme_typed
    simp only [Int.zero_add, Int.sub_zero, Int.reduceSub, Int.reduceLT, Int.reduceGT, Int.reduceLE, Int.reduceGE,
      Int.reduceEq, lB, reduceDIte, hc, hl, hs, hg 0 (by decide) (by decide), hg 1 (by decide) (by decide),
      hg 2 (by decide) (by decide), hg 3 (by decide) (by decide)]
  have hfi_cls : uri_checked_classify_scheme_typed ([102, 105, 108, 101] ++ 58 :: rest) 0 4 = -12 := by
    have hs := (scan_stop_append_left [102, 105, 108,
        101] (58 :: rest) 1 4 1 3 (by decide) (by omega) (by decide)).trans
      (by decide +kernel : uri_checked_scan_stop_loop_typed [102, 105, 108, 101] 1 4 1 3 (by decide) = 4)
    have hl : Not ((4 : Int) > aU8VecLenTyped ([102, 105, 108, 101] ++ 58 :: rest)) := by simp [u8Len_eq_nat]; omega
    have hg := fun k (h0 : 0 <= k) (h1 : k < 4) => get_u8_append_left [102, 105, 108, 101] (58 :: rest) k h0 h1
    have hc : uri_checked_ascii_alpha_p_typed (uri_checked_get_u8_typed [102, 105, 108, 101] 0) = true /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [102, 105, 108, 101] 0) = 102 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [102, 105, 108, 101] 1) = 105 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [102, 105, 108, 101] 2) = 108 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [102, 105, 108, 101] 3) = 101 := by decide
    unfold uri_checked_classify_scheme_typed
    simp only [Int.zero_add, Int.sub_zero, Int.reduceSub, Int.reduceLT, Int.reduceGT, Int.reduceLE, Int.reduceGE,
      Int.reduceEq, lB, reduceDIte, hc, hl, hs, hg 0 (by decide) (by decide), hg 1 (by decide) (by decide),
      hg 2 (by decide) (by decide), hg 3 (by decide) (by decide)]
  have hgo_cls : uri_checked_classify_scheme_typed ([103, 111, 112, 104, 101, 114] ++ 58 :: rest) 0 6 = -12 := by
    have hs := (scan_stop_append_left [103, 111, 112, 104, 101,
        114] (58 :: rest) 1 6 1 5 (by decide) (by omega) (by decide)).trans
      (by decide +kernel : uri_checked_scan_stop_loop_typed [103, 111, 112, 104, 101, 114] 1 6 1 5 (by decide) = 6)
    have hl : Not ((6 : Int) > aU8VecLenTyped ([103, 111, 112, 104, 101,
        114] ++ 58 :: rest)) := by simp [u8Len_eq_nat]; omega
    have hg := fun k (h0 : 0 <= k) (h1 : k < 6) => get_u8_append_left [103, 111, 112, 104, 101,
        114] (58 :: rest) k h0 h1
    have hc : uri_checked_ascii_alpha_p_typed (uri_checked_get_u8_typed [103, 111, 112, 104, 101, 114] 0) = true /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [103, 111, 112, 104, 101, 114] 0) = 103 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [103, 111, 112, 104, 101, 114] 1) = 111 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [103, 111, 112, 104, 101, 114] 2) = 112 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [103, 111, 112, 104, 101, 114] 3) = 104 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [103, 111, 112, 104, 101, 114] 4) = 101 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [103, 111, 112, 104, 101, 114] 5) = 114 := by decide
    unfold uri_checked_classify_scheme_typed
    simp only [Int.zero_add, Int.sub_zero, Int.reduceSub, Int.reduceLT, Int.reduceGT, Int.reduceLE, Int.reduceGE,
      Int.reduceEq, lB, reduceDIte, hc, hl, hs, hg 0 (by decide) (by decide), hg 1 (by decide) (by decide),
      hg 2 (by decide) (by decide), hg 3 (by decide) (by decide), hg 4 (by decide) (by decide),
      hg 5 (by decide) (by decide)]
  have hvb_cls : uri_checked_classify_scheme_typed ([118, 98, 115, 99, 114, 105, 112,
      116] ++ 58 :: rest) 0 8 = -12 := by
    have hs := (scan_stop_append_left [118, 98, 115, 99, 114, 105, 112,
        116] (58 :: rest) 1 8 1 7 (by decide) (by omega) (by decide)).trans
      (by decide +kernel : uri_checked_scan_stop_loop_typed [118, 98, 115, 99, 114, 105, 112,
          116] 1 8 1 7 (by decide) = 8)
    have hl : Not ((8 : Int) > aU8VecLenTyped ([118, 98, 115, 99, 114, 105, 112,
        116] ++ 58 :: rest)) := by simp [u8Len_eq_nat]; omega
    have hg := fun k (h0 : 0 <= k) (h1 : k < 8) => get_u8_append_left [118, 98, 115, 99, 114, 105, 112,
        116] (58 :: rest) k h0 h1
    have hc :
      uri_checked_ascii_alpha_p_typed (uri_checked_get_u8_typed [118, 98, 115, 99, 114, 105, 112, 116] 0) = true /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [118, 98, 115, 99, 114, 105, 112, 116] 0) = 118 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [118, 98, 115, 99, 114, 105, 112, 116] 1) = 98 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [118, 98, 115, 99, 114, 105, 112, 116] 2) = 115 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [118, 98, 115, 99, 114, 105, 112, 116] 3) = 99 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [118, 98, 115, 99, 114, 105, 112, 116] 4) = 114 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [118, 98, 115, 99, 114, 105, 112, 116] 5) = 105 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [118, 98, 115, 99, 114, 105, 112, 116] 6) = 112 /\
      uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [118, 98, 115, 99, 114, 105, 112,
          116] 7) = 116 := by decide
    unfold uri_checked_classify_scheme_typed
    simp only [Int.zero_add, Int.sub_zero, Int.reduceSub, Int.reduceLT, Int.reduceGT, Int.reduceLE, Int.reduceGE,
      Int.reduceEq, lB, reduceDIte, hc, hl, hs, hg 0 (by decide) (by decide), hg 1 (by decide) (by decide),
      hg 2 (by decide) (by decide), hg 3 (by decide) (by decide), hg 4 (by decide) (by decide),
      hg 5 (by decide) (by decide), hg 6 (by decide) (by decide), hg 7 (by decide) (by decide)]
  have hjs := dangerous_prefix_universal_core [106, 97, 118, 97, 115, 99, 114, 105, 112,
      116] rest flags mask max_len hf0 hf1
    (by simp; omega) (by decide) (by decide) hjs_cls
  have hda := dangerous_prefix_universal_core [100, 97, 116, 97] rest flags mask max_len hf0 hf1
    (by simp; omega) (by decide) (by decide) hda_cls
  have hfi := dangerous_prefix_universal_core [102, 105, 108, 101] rest flags mask max_len hf0 hf1
    (by simp; omega) (by decide) (by decide) hfi_cls
  have hgo := dangerous_prefix_universal_core [103, 111, 112, 104, 101, 114] rest flags mask max_len hf0 hf1
    (by simp; omega) (by decide) (by decide) hgo_cls
  have hvb := dangerous_prefix_universal_core [118, 98, 115, 99, 114, 105, 112, 116] rest flags mask max_len hf0 hf1
    (by simp; omega) (by decide) (by decide) hvb_cls
  exact And.intro hjs.1 (And.intro hda.1 (And.intro hfi.1 (And.intro hgo.1 (And.intro hvb.1 (And.intro hjs.2
    (And.intro hda.2 (And.intro hfi.2 (And.intro hgo.2 hvb.2))))))))

/-- Concrete mixed-case dangerous-scheme witnesses for all `mask`, valid `flags`, and `max-uri-len >= 64`,
    complementing `uri_dangerous_scheme_universal` and `uri_dangerous_scheme_prefix_impossibility`. -/
theorem uri_dangerous_scheme_impossibility (flags mask max_len : Int)
    (hf0 : 0 <= flags) (hf1 : flags <= 31) (hcap : 64 <= max_len) :
    uri_checked_uri_validate_typed [106, 97, 118, 97, 115, 99, 114, 105, 112, 116, 58, 97, 108, 101, 114, 116, 40, 49,
        41] 0 19 flags mask max_len = -12 /\
    uri_checked_uri_validate_typed [74, 97, 86, 97, 83, 99, 82, 105, 80, 116, 58, 97, 108, 101, 114, 116, 40, 49,
        41] 0 19 flags mask max_len = -12 /\
    uri_checked_uri_validate_typed [100, 97, 116, 97, 58, 116, 101, 120, 116, 47, 104, 116, 109, 108, 44, 104,
        105] 0 17 flags mask max_len = -12 /\
    uri_checked_uri_validate_typed [68, 65, 84, 65, 58, 116, 101, 120, 116, 47, 112, 108, 97, 105, 110, 44,
        120] 0 17 flags mask max_len = -12 /\
    uri_checked_uri_validate_typed [102, 105, 108, 101, 58, 47, 47, 47, 101, 116, 99, 47, 112, 97, 115, 115, 119,
        100] 0 18 flags mask max_len = -12 /\
    uri_checked_uri_validate_typed [70, 105, 76, 101, 58, 47, 47, 47, 101, 116, 99, 47, 112, 97, 115, 115, 119,
        100] 0 18 flags mask max_len = -12 /\
    uri_checked_uri_validate_typed [103, 111, 112, 104, 101, 114, 58, 47, 47, 49, 50, 55, 46, 48, 46, 48, 46, 49, 58,
        55, 48, 47] 0 22 flags mask max_len = -12 /\
    uri_checked_uri_validate_typed [71, 79, 80, 72, 69, 82, 58, 47, 47, 49, 50, 55, 46, 48, 46, 48, 46, 49, 58, 55, 48,
        47] 0 22 flags mask max_len = -12 /\
    uri_checked_uri_validate_typed [118, 98, 115, 99, 114, 105, 112, 116, 58, 109, 115, 103, 98, 111, 120, 40, 49,
        41] 0 18 flags mask max_len = -12 /\
    uri_checked_uri_validate_typed [86, 98, 83, 99, 82, 105, 80, 116, 58, 109, 115, 103, 98, 111, 120, 40, 49,
        41] 0 18 flags mask max_len = -12 := by
  have D := fun b c h1 h2 h3 h4 h5 h6 => dangerous_uri_returns_neg12 b c h1 h2 h3 h4 h5 flags mask max_len hf0 hf1 h6
  refine And.intro (D _ 10 ?_ ?_ ?_ ?_ ?_ ?_) (And.intro (D _ 10 ?_ ?_ ?_ ?_ ?_ ?_) (And.intro (D _ 4 ?_ ?_ ?_ ?_ ?_
    ?_) (And.intro (D _ 4 ?_ ?_ ?_ ?_ ?_ ?_) (And.intro (D _ 4 ?_ ?_ ?_ ?_ ?_ ?_) (And.intro (D _ 4 ?_ ?_ ?_ ?_ ?_
    ?_) (And.intro (D _ 6 ?_ ?_ ?_ ?_ ?_ ?_) (And.intro (D _ 6 ?_ ?_ ?_ ?_ ?_ ?_) (And.intro (D _ 8 ?_ ?_ ?_ ?_ ?_
    ?_) (D _ 8 ?_ ?_ ?_ ?_ ?_ ?_)))))))))
  all_goals first | decide | decide +kernel | omega | (simp; omega)

/-! ## Section 4: Strict IPv4, IPv6, DNS LDH Hostname & Port Soundness -/

/-- Strict IPv4 dotted-quad soundness: accepts canonical `0..255` 4-octet addresses and rejects octal/leading zeros
    (`01`, `00`), out-of-range octets (`256`), wrong octet counts, and non-digits. -/
theorem uri_ipv4_strict_sound :
    uri_checked_uri_ipv4_valid_p_typed [48, 46, 48, 46, 48, 46, 48] 0 7 = true /\
    uri_checked_uri_ipv4_valid_p_typed [49, 50, 55, 46, 48, 46, 48, 46, 49] 0 9 = true /\
    uri_checked_uri_ipv4_valid_p_typed [49, 57, 50, 46, 49, 54, 56, 46, 49, 46, 49] 0 11 = true /\
    uri_checked_uri_ipv4_valid_p_typed [50, 53, 53, 46, 50, 53, 53, 46, 50, 53, 53, 46, 50, 53, 53] 0 15 = true /\
    uri_checked_uri_ipv4_valid_p_typed [48, 49, 46, 50, 46, 51, 46, 52] 0 8 = false /\
    uri_checked_uri_ipv4_valid_p_typed [49, 50, 55, 46, 48, 46, 48, 46, 48, 49] 0 10 = false /\
    uri_checked_uri_ipv4_valid_p_typed [48, 48, 46, 48, 46, 48, 46, 48] 0 8 = false /\
    uri_checked_uri_ipv4_valid_p_typed [50, 53, 54, 46, 48, 46, 48, 46, 49] 0 9 = false /\
    uri_checked_uri_ipv4_valid_p_typed [49, 46, 50, 46, 51, 46, 57, 57, 57] 0 9 = false /\
    uri_checked_uri_ipv4_valid_p_typed [49, 50, 55, 46, 48, 46, 49] 0 7 = false /\
    uri_checked_uri_ipv4_valid_p_typed [49, 46, 50, 46, 51, 46, 52, 46, 53] 0 9 = false /\
    uri_checked_uri_ipv4_valid_p_typed [46, 49, 46, 50, 46, 51, 46, 52] 0 8 = false /\
    uri_checked_uri_ipv4_valid_p_typed [49, 46, 50, 46, 51, 46, 52, 46] 0 8 = false /\
    uri_checked_uri_ipv4_valid_p_typed [49, 46, 50, 46, 46, 52] 0 6 = false /\
    uri_checked_uri_ipv4_valid_p_typed [49, 50, 55, 46, 48, 46, 48, 46, 97] 0 9 = false /\
    uri_checked_uri_ipv4_valid_p_typed [49, 50, 55, 46, 48, 46, 48, 46, 49] (-1) 9 = false := by
  decide +kernel

/-- Strict RFC 3986 Section 3.2.2 IPv6 soundness: accepts full 8-group, single-`::`, and embedded-IPv4 forms;
    rejects double-`::`, triple-`:::`, wrong group counts, 5-hex groups, dangling colons, zone IDs, and bad IPv4. -/
theorem uri_ipv6_strict_sound :
    uri_checked_uri_ipv6_valid_p_typed [58, 58] 0 2 = true /\
    uri_checked_uri_ipv6_valid_p_typed [58, 58, 49] 0 3 = true /\
    uri_checked_uri_ipv6_valid_p_typed [102, 101, 56, 48, 58, 58] 0 6 = true /\
    uri_checked_uri_ipv6_valid_p_typed [50, 48, 48, 49, 58, 100, 98, 56, 58, 58, 49] 0 11 = true /\
    uri_checked_uri_ipv6_valid_p_typed [49, 58, 50, 58, 51, 58, 52, 58, 53, 58, 54, 58, 55, 58, 56] 0 15 = true /\
    uri_checked_uri_ipv6_valid_p_typed [58, 58, 102, 102, 102, 102, 58, 49, 57, 50, 46, 48, 46, 50, 46, 49, 50,
        56] 0 18 = true /\
    uri_checked_uri_ipv6_valid_p_typed [48, 58, 48, 58, 48, 58, 48, 58, 48, 58, 102, 102, 102, 102, 58, 49, 57, 50, 46,
        48, 46, 50, 46, 49, 50, 56] 0 26 = true /\
    uri_checked_uri_ipv6_valid_p_typed [49, 58, 58, 50, 58, 58, 51] 0 7 = false /\
    uri_checked_uri_ipv6_valid_p_typed [58, 58, 58] 0 3 = false /\
    uri_checked_uri_ipv6_valid_p_typed [49, 58, 58, 58, 50] 0 5 = false /\
    uri_checked_uri_ipv6_valid_p_typed [58, 49, 58, 50, 58, 51, 58, 52, 58, 53, 58, 54, 58, 55] 0 14 = false /\
    uri_checked_uri_ipv6_valid_p_typed [58, 49, 49, 58, 50, 58, 51, 58, 52, 58, 53, 58, 54, 58, 55] 0 15 = false /\
    uri_checked_uri_ipv6_valid_p_typed [49, 58, 50, 58, 51, 58, 52, 58, 53, 58, 54, 58, 55, 58] 0 14 = false /\
    uri_checked_uri_ipv6_valid_p_typed [49, 58, 50, 58, 51, 58, 52, 58, 53, 58, 54, 58, 55] 0 13 = false /\
    uri_checked_uri_ipv6_valid_p_typed [49, 58, 50, 58, 51, 58, 52, 58, 53, 58, 54, 58, 55, 58, 56, 58,
        57] 0 17 = false /\
    uri_checked_uri_ipv6_valid_p_typed [49, 58, 50, 58, 51, 58, 52, 58, 53, 58, 54, 58, 55, 58, 58, 56] 0 16 = false /\
    uri_checked_uri_ipv6_valid_p_typed [49, 58, 50, 58, 51, 58, 52, 58, 53, 58, 54, 58, 58, 49, 57, 50, 46, 48, 46, 50,
        46, 49, 50, 56] 0 24 = false /\
    uri_checked_uri_ipv6_valid_p_typed [49, 50, 51, 52, 53, 58, 58, 49] 0 8 = false /\
    uri_checked_uri_ipv6_valid_p_typed [102, 101, 56, 48, 58, 58, 49, 37, 101, 116, 104, 48] 0 12 = false /\
    uri_checked_uri_ipv6_valid_p_typed [58, 58, 102, 102, 102, 102, 58, 48, 49, 46, 50, 46, 51, 46, 52] 0 15 = false /\
    uri_checked_uri_ipv6_valid_p_typed [] 0 0 = false := by
  decide +kernel

/-- Strict DNS LDH hostname soundness (`1..253` bytes, labels `1..63`, no leading/trailing `-`, no empty labels,
    non-numeric final label blocking `0x7f.0.0.1` SSRF tricks). -/
theorem uri_hostname_ldh_strict_sound :
    uri_checked_uri_hostname_ldh_valid_p_typed [101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109] 0 11 = true /\
    uri_checked_uri_hostname_ldh_valid_p_typed [97, 45, 49, 46, 98, 50, 46, 101, 120, 97, 109, 112, 108, 101, 46, 111,
        114, 103] 0 18 = true /\
    uri_checked_uri_hostname_ldh_valid_p_typed [108, 111, 99, 97, 108, 104, 111, 115, 116] 0 9 = true /\
    uri_checked_uri_hostname_ldh_valid_p_typed [] 0 0 = false /\
    uri_checked_uri_hostname_ldh_valid_p_typed [45, 98, 97, 100, 46, 99, 111, 109] 0 8 = false /\
    uri_checked_uri_hostname_ldh_valid_p_typed [98, 97, 100, 45, 46, 99, 111, 109] 0 8 = false /\
    uri_checked_uri_hostname_ldh_valid_p_typed [97, 46, 46, 98, 46, 99, 111, 109] 0 8 = false /\
    uri_checked_uri_hostname_ldh_valid_p_typed [46, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109] 0 12 = false /\
    uri_checked_uri_hostname_ldh_valid_p_typed [101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 46] 0 12 = false /\
    uri_checked_uri_hostname_ldh_valid_p_typed [48, 120, 55, 102, 46, 48, 46, 48, 46, 49] 0 10 = false /\
    uri_checked_uri_hostname_ldh_valid_p_typed [102, 111, 111, 46, 49, 50, 51] 0 7 = false /\
    uri_checked_uri_hostname_ldh_valid_p_typed [98, 97, 100, 95, 104, 111, 115, 116, 46, 99, 111,
        109] 0 12 = false := by
  decide +kernel

/-- Strict port validator soundness: exact decimal `1..65535`, rejecting empty, `0`, leading-zero `080`, `65536`,
    non-digits, and `> 5` digits with `-9`. -/
theorem uri_port_strict_sound :
    uri_checked_validate_port_typed [49] 0 1 = 1 /\
    uri_checked_validate_port_typed [56, 48] 0 2 = 80 /\
    uri_checked_validate_port_typed [52, 52, 51] 0 3 = 443 /\
    uri_checked_validate_port_typed [56, 52, 52, 51] 0 4 = 8443 /\
    uri_checked_validate_port_typed [54, 53, 53, 51, 53] 0 5 = 65535 /\
    uri_checked_validate_port_typed [] 0 0 = -9 /\
    uri_checked_validate_port_typed [48] 0 1 = -9 /\
    uri_checked_validate_port_typed [48, 56, 48] 0 3 = -9 /\
    uri_checked_validate_port_typed [54, 53, 53, 51, 54] 0 5 = -9 /\
    uri_checked_validate_port_typed [49, 48, 48, 48, 48, 48] 0 6 = -9 /\
    uri_checked_validate_port_typed [56, 48, 97] 0 3 = -9 := by
  decide +kernel

/-! ## Section 5: Universal Anti-`@`-SSRF, Path-Traversal, Mandatory-`//`, & Ambiguous-Host Theorems -/

private theorem find_byte_finds (buf : List Int) (pos ed ch j : Int) (hpos : 0 <= pos) (hj0 : pos <= j) (hj1 : j < ed)
    (hch : uri_checked_get_u8_typed buf j = ch) :
    pos <= uri_checked_find_byte_typed buf pos ed ch /\ uri_checked_find_byte_typed buf pos ed ch <= j := by
  have key : forall i rem (h : rem >= 0), i <= j -> j < i + rem ->
      i <= uri_checked_find_byte_loop_typed buf i ed ch rem h /\
        uri_checked_find_byte_loop_typed buf i ed ch rem h <= j := by
    intro i rem h hi hr; generalize hk : rem.toNat = k; induction k generalizing i rem with
    | zero => omega
    | succ m ih => rw [uri_checked_find_byte_loop_typed]; repeat' (first | omega | split |
        (have := ih (i + 1) (rem - 1) (by omega)
          (by by_cases e : j = i; (subst e; contradiction); omega) (by omega) (by omega); omega))
  unfold uri_checked_find_byte_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte]
  exact key _ _ _ hj0 (by omega)

/-- Universal `@`-Userinfo SSRF Impossibility: for any metadata vector with `>= 12` slots and `0 <= a_start`, (1) any
    `'@'` in authority with `FLAG-REJECT-USERINFO = 1` sets `uri-meta-rc (validate-authority-into ...)` to `-6`;
    (2) two `'@'` bytes in authority set `uri-meta-rc (validate-authority-into ...)` to `-6` for every `flags : Int`. -/
theorem uri_userinfo_at_ssrf_universal (buf : List Int) (sid colon a_start ed flags : Int)
    (m : List Int) (hm : 12 <= aI64VecLenTyped m) (has0 : 0 <= a_start) :
    (forall at_pos : Int, a_start <= at_pos -> at_pos < uri_checked_find_auth_typed buf a_start ed ->
      uri_checked_get_u8_typed buf at_pos = 64 ->
      uri_checked_flag_set_p_typed flags 1 = true ->
      uri_checked_uri_meta_rc_typed
        (uri_checked_validate_authority_into_typed buf sid colon a_start ed flags m) = -6) /\
    (forall at1 at2 : Int, a_start <= at1 -> at1 < at2 -> at2 < uri_checked_find_auth_typed buf a_start ed ->
      uri_checked_get_u8_typed buf at1 = 64 -> uri_checked_get_u8_typed buf at2 = 64 ->
      uri_checked_uri_meta_rc_typed
        (uri_checked_validate_authority_into_typed buf sid colon a_start ed flags m) = -6) := by
  have := meta_fail_rc m hm
  refine And.intro (fun at_pos h0 h1 h64 hf1 => ?_) (fun at1 at2 h0 h12 h2 h64_1 h64_2 => ?_)
  . have := find_byte_finds buf a_start (uri_checked_find_auth_typed buf a_start ed) 64 at_pos has0 h0 h1 h64
    unfold uri_checked_validate_authority_into_typed; dsimp only
    simp -zeta -zetaDelta only [show uri_checked_find_byte_typed buf a_start (uri_checked_find_auth_typed buf a_start
      ed) 64 >= 0 by omega, hf1, reduceDIte, *]
  . have hfb1 := find_byte_finds buf a_start (uri_checked_find_auth_typed buf a_start ed) 64 at1 has0 h0 (by
      omega) h64_1
    have hap0 : uri_checked_find_byte_typed buf a_start (uri_checked_find_auth_typed buf a_start ed) 64 >= 0 := by omega
    have := find_byte_finds buf (uri_checked_find_byte_typed buf a_start (uri_checked_find_auth_typed buf a_start
      ed) 64 + 1) (uri_checked_find_auth_typed buf a_start ed) 64 at2 (by omega) (by omega) h2 h64_2
    have hap2 : uri_checked_find_byte_typed buf (uri_checked_find_byte_typed buf a_start (uri_checked_find_auth_typed
      buf a_start ed) 64 + 1) (uri_checked_find_auth_typed buf a_start ed) 64 >= 0 := by omega
    unfold uri_checked_validate_authority_into_typed; dsimp only
    by_cases hf1 : uri_checked_flag_set_p_typed flags 1 = true <;>
      simp -zeta -zetaDelta only [hap0, hf1, hap2, lB, reduceDIte, *]

/-- Concrete End-to-End Anti-`@`-Confusion SSRF Witnesses (for ALL `f : Fin 32` with bit 0 set, plus double-`@` and
    allowed userinfo at `flags = 0`, complementing `uri_userinfo_at_ssrf_universal`). -/
theorem uri_userinfo_at_ssrf_impossibility :
    (forall f : Fin 32, f.val % 2 = 1 ->
      uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 103, 111, 111, 100, 46, 99, 111, 109, 64,
          101, 118, 105, 108, 46, 99, 111, 109, 47] 0 26 (Int.ofNat f.val) 63 1024 = -6) /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 97, 64, 98, 64, 101, 118, 105, 108, 46, 99,
        111, 109, 47] 0 21 0 63 1024 = -6 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 117, 115, 101, 114, 58, 112, 97, 115, 115, 64,
        101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47] 0 30 0 63 1024 = 2 := by
  decide +kernel

/-- Universal Path-Traversal Segment Impossibility: for `s < ed`, under `FLAG-NO-DOT-SEGMENTS = 8` and a successful
    segment scan (`res >= 0`), `validate-path-step` (and `validate-path-loop` for any `rem >= 1`) return `-10` on
    dot segments (`path-seg-dot?`) and on empty `//` segments when no percent error is pending (`fmod res 2 != 1`);
    for any `rem >= 1`, any negative `validate-path-step` error propagates immediately out of `validate-path-loop`. -/
theorem uri_path_traversal_universal (buf : List Int) (s ed flags : Int) (hs : s < ed) :
    (uri_checked_flag_set_p_typed flags 8 = true ->
      let res := uri_checked_scan_path_seg_typed buf s ed flags false (ed - s) (by omega)
      0 <= res -> uri_checked_path_seg_dot_p_typed buf s (Int.fdiv res 2) = true ->
      uri_checked_validate_path_step_typed buf s ed flags = -10 /\
      (forall rem : Int, (hrem : rem >= 1) ->
        uri_checked_validate_path_loop_typed buf s ed flags rem (by omega) = -10)) /\
    (uri_checked_flag_set_p_typed flags 8 = true ->
      let res := uri_checked_scan_path_seg_typed buf s ed flags false (ed - s) (by omega)
      let se := Int.fdiv res 2
      0 <= res -> Ne (Int.fmod res 2) 1 -> se + 1 < ed -> uri_checked_get_u8_typed buf (se + 1) = 47 ->
      uri_checked_validate_path_step_typed buf s ed flags = -10 /\
      (forall rem : Int, (hrem : rem >= 1) ->
        uri_checked_validate_path_loop_typed buf s ed flags rem (by omega) = -10)) /\
    (forall rem : Int, (hrem : rem >= 1) ->
      uri_checked_validate_path_step_typed buf s ed flags < 0 ->
      uri_checked_validate_path_loop_typed buf s ed flags rem (by omega) =
        uri_checked_validate_path_step_typed buf s ed flags) := by
  have hprop : forall rem : Int, (hrem : rem >= 1) -> uri_checked_validate_path_step_typed buf s ed flags < 0 ->
      uri_checked_validate_path_loop_typed buf s ed flags rem (by
          omega) = uri_checked_validate_path_step_typed buf s ed flags := by
    intro rem hrem hneg; rw [uri_checked_validate_path_loop_typed]; simp (disch := omega) only [lD, lB, reduceIte,
        reduceDIte]
  refine And.intro (fun hf8 hres hdot => ?_) (And.intro (fun hf8 hres hnot5 hlt h47 => ?_) hprop)
  all_goals
    have hstep : uri_checked_validate_path_step_typed buf s ed flags = -10 := by
      unfold uri_checked_validate_path_step_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
      try (split <;> simp only [*, lB, reduceIte, reduceDIte] at *)
    exact And.intro hstep (fun rem hrem => by rw [hprop rem hrem (by omega), hstep])

/-- Concrete End-to-End Path-Traversal Witnesses (for ALL `f : Fin 32` with `FLAG-NO-DOT-SEGMENTS = 8` set,
    complementing `uri_path_traversal_universal`). -/
theorem uri_path_traversal_impossibility :
    (forall f : Fin 32, (f.val / 8) % 2 = 1 ->
      uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99,
          111, 109, 47, 46, 46, 47, 101, 116, 99, 47, 112, 97, 115, 115, 119, 100] 0 33 (Int.ofNat f.val) 63 1024 =
          -10 /\
      uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99,
          111, 109, 47, 37, 50, 101, 37, 50, 101, 47, 115, 101, 99, 114, 101, 116] 0 33 (Int.ofNat f.val) 63 1024 =
          -10 /\
      uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99,
          111, 109, 47, 46, 37, 50, 101, 47, 115, 101, 99, 114, 101, 116] 0 31 (Int.ofNat f.val) 63 1024 = -10 /\
      uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99,
          111, 109, 47, 37, 50, 69, 37, 50, 69, 47, 115, 101, 99, 114, 101, 116] 0 33 (Int.ofNat f.val) 63 1024 = -10 /\
      uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99,
          111, 109, 47, 97, 47, 46, 47, 98] 0 25 (Int.ofNat f.val) 63 1024 = -10 /\
      uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99,
          111, 109, 47, 97, 47, 37, 50, 101, 47, 98] 0 27 (Int.ofNat f.val) 63 1024 = -10 /\
      uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99,
          111, 109, 47, 97, 47, 47, 98] 0 24 (Int.ofNat f.val) 63 1024 = -10) := by
  decide +kernel

/-- Universal Mandatory-`//` Authority for network schemes (`1 <= sid <= 5`): for any valid non-empty span (`n != 0`,
    `1 <= max-uri-len`, `n <= max-uri-len`), valid `flags`, allowing `mask`, clean illegal-byte scan
    (`scan-illegal >= 0`), and `find-colon = colon >= 0`, missing `//` after `:` makes `uri-validate` return `-8`
    and `uri-validate-into` write status `-8` to any metadata vector with `>= 12` slots. -/
theorem uri_mandatory_authority_universal (buf : List Int) (pos n flags mask max_len colon sid : Int)
    (hspan : uri_checked_check_span_typed (aU8VecLenTyped buf) pos n = true)
    (hflags : uri_checked_uri_flags_valid_p_typed flags = true)
    (hcap1 : 1 <= max_len) (hcap2 : n <= max_len) (hn : Ne n 0)
    (hscan : 0 <= uri_checked_scan_illegal_typed buf pos (pos + n))
    (hcol : uri_checked_find_colon_typed buf pos (pos + n) = colon) (hcol0 : 0 <= colon)
    (hcls : uri_checked_classify_scheme_typed buf pos colon = sid)
    (hsid1 : 1 <= sid) (hsid5 : sid <= 5)
    (hallow : uri_checked_uri_scheme_allowed_p_typed mask sid = true)
    (hno_ss : colon + 3 > pos + n \/
              Ne (uri_checked_get_u8_typed buf (colon + 1)) 47 \/
              Ne (uri_checked_get_u8_typed buf (colon + 2)) 47) :
    uri_checked_uri_validate_typed buf pos n flags mask max_len = -8 /\
    (forall m : List Int, 12 <= aI64VecLenTyped m ->
      uri_checked_uri_meta_rc_typed
        (uri_checked_uri_validate_into_typed buf pos n flags mask max_len m) = -8) := by
  have hinv := cond_valid_false _ _ max_len hspan hflags hcap1
  have hgt : Not (n > max_len) := by omega
  have hss_false : (if _h : (colon + 1) + 2 <= pos + n then if _h : uri_checked_get_u8_typed buf (colon + 1) = 47 then
      decide (uri_checked_get_u8_typed buf ((colon + 1) + 1) = 47) else false else false) = false := by
    rw [show colon + 1 + 1 = colon + 2 by omega]
    repeat' (first | rfl | omega | ((try simp only [lG] at *); first | done | omega) | split)
  have hinto : forall m : List Int, 12 <= aI64VecLenTyped m ->
      uri_checked_uri_meta_rc_typed
        (uri_checked_uri_validate_into_typed buf pos n flags mask max_len m) = -8 := by
    intro m hm; have := meta_fail_rc m hm (-8)
    unfold uri_checked_uri_validate_into_typed
    simp -zeta -zetaDelta only [show Not (aI64VecLenTyped m < 12) by omega, hinv, Bool.false_eq_true, hgt, hn,
        reduceDIte]
    dsimp only
    simp -zeta -zetaDelta only [show Not (uri_checked_scan_illegal_typed buf pos (pos + n) < 0) by omega, hcol,
      show Not (colon < 0) by omega, hcls, show Not (sid < 0) by omega, hallow, Bool.not_true, Bool.false_eq_true,
      hss_false, hsid5, reduceDIte, this]
  refine (And.intro ?_ hinto)
  unfold uri_checked_uri_validate_typed
  simp -zeta -zetaDelta only [hinv, Bool.false_eq_true, hgt, reduceDIte]
  exact hinto uri_checked_uri_meta_new_typed (by rw [meta_new_len]; omega)

/-- Concrete mandatory-`//` and non-empty network-host witnesses (`flags = 0` and `flags = 31`): `https:`,
    `https:/docs`, `http:evil.com`, `ws:evil.com`, `wss:/evil.com`, `ftp:evil.com`, and `ftp:///empty` all return `-8`;
    `urn:isbn:0451450523` at `flags = 0` returns `6`. -/
theorem uri_mandatory_authority_witnesses :
    uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58] 0 6 0 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58] 0 6 31 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 100, 111, 99, 115] 0 11 0 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 100, 111, 99, 115] 0 11 31 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 101, 118, 105, 108, 46, 99, 111, 109] 0 13 0 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 101, 118, 105, 108, 46, 99, 111,
        109] 0 13 31 63 1024 = -8 /\
    uri_checked_uri_validate_typed [119, 115, 58, 101, 118, 105, 108, 46, 99, 111, 109] 0 11 0 63 1024 = -8 /\
    uri_checked_uri_validate_typed [119, 115, 58, 101, 118, 105, 108, 46, 99, 111, 109] 0 11 31 63 1024 = -8 /\
    uri_checked_uri_validate_typed [119, 115, 115, 58, 47, 101, 118, 105, 108, 46, 99, 111, 109] 0 13 0 63 1024 = -8 /\
    uri_checked_uri_validate_typed [119, 115, 115, 58, 47, 101, 118, 105, 108, 46, 99, 111, 109] 0 13 31 63 1024 = -8 /\
    uri_checked_uri_validate_typed [102, 116, 112, 58, 101, 118, 105, 108, 46, 99, 111, 109] 0 12 0 63 1024 = -8 /\
    uri_checked_uri_validate_typed [102, 116, 112, 58, 101, 118, 105, 108, 46, 99, 111, 109] 0 12 31 63 1024 = -8 /\
    uri_checked_uri_validate_typed [102, 116, 112, 58, 47, 47, 47, 101, 109, 112, 116, 121] 0 12 0 63 1024 = -8 /\
    uri_checked_uri_validate_typed [102, 116, 112, 58, 47, 47, 47, 101, 109, 112, 116, 121] 0 12 31 63 1024 = -8 /\
    uri_checked_uri_validate_typed [117, 114, 110, 58, 105, 115, 98, 110, 58, 48, 52, 53, 49, 52, 53, 48, 53, 50,
        51] 0 19 0 63 1024 = 6 := by
  decide +kernel

/-- Universal Ambiguous-Numeric & Percent-Host Rejection (SSRF): `validate-host` returns `-8` for any non-bracketed,
    non-IPv4 `reg-name` with numeric/hex/octal last label or any `%` byte (for all `sid` and `flags`), and for any
    empty host (`hs = he`) under a network scheme (`sid <= 5`). -/
theorem uri_ambiguous_numeric_host_universal (buf : List Int) (hs he sid flags : Int)
    (h0 : 0 <= hs) (h1 : he <= aU8VecLenTyped buf) :
    (forall (hlt : hs < he),
      Ne (uri_checked_get_u8_typed buf hs) 91 ->
      uri_checked_scan_stop_loop_typed buf hs he 4 (he - hs) (by omega) >= he ->
      uri_checked_uri_ipv4_valid_p_typed buf hs he = false ->
      uri_checked_host_last_label_numeric_p_typed buf hs he = true ->
      uri_checked_validate_host_typed buf hs he sid flags = -8) /\
    (forall (hlt : hs < he),
      Ne (uri_checked_get_u8_typed buf hs) 91 ->
      uri_checked_scan_stop_loop_typed buf hs he 4 (he - hs) (by omega) >= he ->
      uri_checked_uri_ipv4_valid_p_typed buf hs he = false ->
      (exists j : Int, hs <= j /\ j < he /\ uri_checked_get_u8_typed buf j = 37) ->
      uri_checked_validate_host_typed buf hs he sid flags = -8) /\
    (hs = he -> sid <= 5 -> uri_checked_validate_host_typed buf hs he sid flags = -8) := by
  refine And.intro (fun hlt h91 hbr hip4 hnum => ?_) (And.intro (fun hlt h91 hbr hip4 hex => ?_) (fun heq hsid5 => ?_))
  . unfold uri_checked_validate_host_typed; simp -zeta (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
  . cases hex; rename_i j hj; have := find_byte_finds buf hs he 37 j h0 hj.1 hj.2.1 hj.2.2
    unfold uri_checked_validate_host_typed; simp -zeta (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]
    repeat' (first | rfl | split)
  . subst heq; have : uri_checked_scan_stop_loop_typed buf hs hs 4 (hs - hs) (by omega) = hs := by
      rw [uri_checked_scan_stop_loop_typed]; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte]
    unfold uri_checked_validate_host_typed; simp -zeta (disch := omega) only [lD, lB, reduceIte, reduceDIte, *]

/-- Exact characterization of `host-last-label-numeric?`: detects numeric/hex/octal last labels (`[0-9]+`,
    `0x`/`0X` hex, with optional trailing `.`) and returns `false` on normal DNS labels. -/
theorem uri_host_last_label_numeric_exact :
    uri_checked_host_last_label_numeric_p_typed [48, 120, 55, 102, 48, 48, 48, 48, 48, 49] 0 10 = true /\
    uri_checked_host_last_label_numeric_p_typed [48, 88, 55, 70, 48, 48, 48, 48, 48, 49] 0 10 = true /\
    uri_checked_host_last_label_numeric_p_typed [48, 120, 55, 102, 48, 48, 48, 48, 48, 49, 46] 0 11 = true /\
    uri_checked_host_last_label_numeric_p_typed [48, 120] 0 2 = true /\
    uri_checked_host_last_label_numeric_p_typed [49, 50, 55, 46, 48, 46, 48, 46, 48, 120, 49] 0 11 = true /\
    uri_checked_host_last_label_numeric_p_typed [48, 120, 55, 102, 46, 48, 46, 48, 46, 49] 0 10 = true /\
    uri_checked_host_last_label_numeric_p_typed [50, 49, 51, 48, 55, 48, 54, 52, 51, 51] 0 10 = true /\
    uri_checked_host_last_label_numeric_p_typed [101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109] 0 11 = false /\
    uri_checked_host_last_label_numeric_p_typed [48, 120, 104, 111, 115, 116, 46, 101, 120, 97, 109, 112, 108, 101, 46,
        99, 111, 109] 0 18 = false /\
    uri_checked_host_last_label_numeric_p_typed [49, 50, 51, 46, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111,
        109] 0 15 = false /\
    uri_checked_host_last_label_numeric_p_typed [108, 111, 99, 97, 108, 104, 111, 115, 116] 0 9 = false := by
  decide +kernel

/-- Concrete ambiguous-numeric/hex/octal/percent-encoded host rejection witnesses (`flags = 0` and `31`),
    `uri-encode-origin-check` rejection, and valid DNS host acceptance. -/
theorem uri_ambiguous_host_witnesses :
    let empty : List Int := []
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 48, 120, 55, 102, 48, 48, 48, 48, 48, 49,
        47] 0 18 0 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 48, 120, 55, 102, 48, 48, 48, 48, 48, 49,
        47] 0 18 31 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 48, 88, 55, 70, 48, 48, 48, 48, 48, 49,
        47] 0 18 0 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 48, 120, 99, 48, 48, 48, 48, 50, 48, 49,
        47] 0 18 0 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 48, 120, 99, 48, 48, 48, 48, 50, 48, 49,
        47] 0 18 31 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 49, 50, 55, 46, 48, 46, 48, 46, 48, 120, 49,
        47] 0 19 0 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 49, 50, 55, 46, 48, 46, 48, 46, 48, 120, 49,
        47] 0 19 31 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 48, 120, 55, 102, 46, 48, 46, 48, 46, 49,
        47] 0 18 0 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 48, 120, 55, 102, 46, 48, 46, 48, 46, 49,
        47] 0 18 31 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 37, 51, 49, 37, 51, 50, 37, 51, 55, 46, 48, 46, 48,
        46, 49, 47] 0 23 0 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 37, 51, 49, 37, 51, 50, 37, 51, 55, 46, 48, 46, 48,
        46, 49, 47] 0 23 31 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 37, 51, 48, 120, 55, 102, 48, 48, 48, 48, 48, 49,
        47] 0 20 0 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 37, 51, 48, 120, 55, 102, 48, 48, 48, 48, 48, 49,
        47] 0 20 31 63 1024 = -8 /\
    uri_checked_uri_validate_typed [102, 116, 112, 58, 47, 47, 37, 51, 48, 120, 49, 47] 0 12 0 63 1024 = -8 /\
    uri_checked_uri_validate_typed [100, 101, 109, 111, 58, 47, 47, 49, 57, 50, 46, 48, 46, 50, 46, 37, 51, 49,
        47] 0 19 0 63 1024 = -8 /\
    uri_checked_uri_encode_origin_check_typed [100, 101, 109, 111] [49, 57, 50, 46, 48, 46, 50, 46, 37, 51,
        49] (-1) [47] false empty false empty 0 63 64 0 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 50, 49, 51, 48, 55, 48, 54, 52, 51, 51,
        47] 0 18 0 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 48, 49, 55, 55, 46, 48, 46, 48, 46, 49,
        47] 0 18 0 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 49, 50, 55, 46, 49, 47] 0 13 0 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 48, 120, 47] 0 10 0 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 48, 120, 55, 102, 48, 48, 48, 48, 48, 49, 46,
        47] 0 19 0 63 1024 = -8 /\
    uri_checked_uri_encode_origin_check_typed [104, 116, 116, 112] [48, 120, 55, 102, 48, 48, 48, 48, 48,
        49] (-1) [47] false empty false empty 0 63 64 0 = -8 /\
    uri_checked_uri_encode_origin_check_typed [102, 116, 112] empty (-1) [47] false empty false empty 0 63 64 0 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 48, 120, 104, 111, 115, 116, 46, 101, 120, 97, 109,
        112, 108, 101, 46, 99, 111, 109, 47] 0 26 31 63 1024 = 1 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 49, 50, 51, 46, 101, 120, 97, 109, 112, 108, 101,
        46, 99, 111, 109, 47] 0 23 31 63 1024 = 1 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 108, 111, 99, 97, 108, 104, 111, 115, 116,
        47] 0 17 31 63 1024 = 1 := by
  decide +kernel

/-! ## Section 6: All 15 Error Codes, Direct `-into` Soundness, Wrappers & Universal Cap Monotonicity -/

/-- Exact negative return-value pinning for EVERY SINGLE error code `-1` .. `-15`. -/
theorem uri_all_15_error_codes_pinned :
    uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111,
        109, 47] 0 20 (-1) 63 1024 = -1 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111,
        109, 47] 0 20 32 63 1024 = -1 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111,
        109, 47] 0 20 31 63 0 = -1 /\
    uri_checked_uri_validate_typed [49, 104, 116, 116, 112, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111,
        109, 47] 0 20 31 63 1024 = -2 /\
    uri_checked_uri_validate_typed [] 0 0 31 63 1024 = -2 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 101, 118, 105, 108, 46, 99, 111, 109, 92, 64,
        103, 111, 111, 100, 46, 99, 111, 109, 47] 0 27 0 (-1) 1024 = -3 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111,
        109, 47, 37, 90, 90] 0 23 31 63 1024 = -4 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111,
        109, 47, 37, 50, 97] 0 23 4 63 1024 = -5 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111,
        109, 47, 37, 50, 70] 0 23 12 63 1024 = -5 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 103, 111, 111, 100, 46, 99, 111, 109, 64, 101,
        118, 105, 108, 46, 99, 111, 109, 47] 0 26 31 63 1024 = -6 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 91, 49, 58, 58, 50, 58, 58, 51, 93,
        47] 0 17 31 63 1024 = -7 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 48, 49, 50, 55, 46, 48, 46, 48, 46, 49,
        47] 0 18 31 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 47, 101, 109, 112, 116,
        121] 0 14 0 63 1024 = -8 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111,
        109, 58, 48, 56, 48, 47] 0 24 31 63 1024 = -9 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111,
        109, 47, 46, 46, 47, 120] 0 24 31 63 1024 = -10 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111,
        109, 47, 63, 97, 61, 60, 120, 62] 0 26 0 63 1024 = -11 /\
    uri_checked_uri_validate_typed [106, 97, 118, 97, 115, 99, 114, 105, 112, 116, 58, 97, 108, 101, 114, 116, 40, 49,
        41] 0 19 0 (-1) 1024 = -12 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109,
        47] 0 19 31 2 1024 = -13 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111,
        109, 47, 35, 116, 111, 112] 0 24 31 63 1024 = -14 /\
    uri_checked_uri_validate_typed [104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111,
        109, 47] 0 20 31 63 10 = -15 := by
  decide +kernel

private theorem validate_tail_into_len (buf : List Int) (sid colon hs he hk pt ps ed flags : Int) (m : List Int) :
    aI64VecLenTyped (uri_checked_validate_tail_into_typed buf sid colon hs he hk pt ps ed flags
        m) = aI64VecLenTyped m := by
  unfold uri_checked_validate_tail_into_typed; simp only [apply_dite aI64VecLenTyped, apply_ite aI64VecLenTyped,
    meta_fail_len, meta_write_len, dite_eq_ite, ite_self]

private theorem validate_authority_into_len (buf : List Int) (sid colon as_ ed flags : Int) (m : List Int) :
    aI64VecLenTyped (uri_checked_validate_authority_into_typed buf sid colon as_ ed flags m) = aI64VecLenTyped m := by
  unfold uri_checked_validate_authority_into_typed; simp only [apply_dite aI64VecLenTyped, apply_ite aI64VecLenTyped,
    meta_fail_len, validate_tail_into_len, dite_eq_ite, ite_self]

/-- Direct `-into` length preservation & undersized-meta safety: `uri-validate-into` preserves `meta` length,
    leaves undersized `meta` (`< 12`) unchanged with `uri-meta-rc = -1`, and matches `uri-validate`. -/
theorem uri_validate_into_sound (buf : List Int) (pos n flags mask cap : Int) (m : List Int) :
    aI64VecLenTyped (uri_checked_uri_validate_into_typed buf pos n flags mask cap m) =
      aI64VecLenTyped m /\
    (aI64VecLenTyped m < 12 ->
      uri_checked_uri_validate_into_typed buf pos n flags mask cap m = m /\
      uri_checked_uri_meta_rc_typed
        (uri_checked_uri_validate_into_typed buf pos n flags mask cap m) = -1) /\
    uri_checked_uri_validate_typed buf pos n flags mask cap =
      uri_checked_uri_meta_rc_typed
        (uri_checked_uri_validate_into_typed buf pos n flags mask cap uri_checked_uri_meta_new_typed) := by
  refine (And.intro ?_ (And.intro ?_ ?_))
  . unfold uri_checked_uri_validate_into_typed; simp only [apply_dite aI64VecLenTyped, apply_ite aI64VecLenTyped,
      meta_fail_len, validate_tail_into_len, validate_authority_into_len, dite_eq_ite, ite_self]
  . intro hlt
    have heq : uri_checked_uri_validate_into_typed buf pos n flags mask cap m = m := by
      unfold uri_checked_uri_validate_into_typed; simp -zeta -zetaDelta only [hlt, reduceDIte]
    refine (And.intro heq ?_)
    rw [heq]; unfold uri_checked_uri_meta_rc_typed; simp -zeta -zetaDelta only [hlt, reduceDIte]
  . have hlt12 : Not (aI64VecLenTyped uri_checked_uri_meta_new_typed < 12) := by rw [meta_new_len]; omega
    by_cases hbad : (if _h : (!uri_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
                     else if _h : (!uri_checked_uri_flags_valid_p_typed flags) = true then true
                     else decide (cap < 1)) = true
    . have hl : uri_checked_uri_validate_typed buf pos n flags mask cap = -1 := by
        unfold uri_checked_uri_validate_typed; simp -zeta -zetaDelta only [hbad, reduceDIte]
      have hr : uri_checked_uri_validate_into_typed buf pos n flags mask cap uri_checked_uri_meta_new_typed =
          uri_checked_meta_fail_typed uri_checked_uri_meta_new_typed (-1) := by
        unfold uri_checked_uri_validate_into_typed; simp -zeta -zetaDelta only [hlt12, hbad, reduceDIte]
      rw [hl, hr]; exact (meta_fail_rc uri_checked_uri_meta_new_typed (by rw [meta_new_len]; omega) (-1)).symm
    . have hbadF : (if _h : (!uri_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
                    else if _h : (!uri_checked_uri_flags_valid_p_typed flags) = true then true
                    else decide (cap < 1)) = false := by
        cases h : (if _h : (!uri_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
                   else if _h : (!uri_checked_uri_flags_valid_p_typed flags) = true then true
                   else decide (cap < 1))
        . rfl
        . exact absurd h hbad
      by_cases hgt : n > cap
      . have hl : uri_checked_uri_validate_typed buf pos n flags mask cap = -15 := by
          unfold uri_checked_uri_validate_typed; simp -zeta -zetaDelta only [hbadF, Bool.false_eq_true, hgt, reduceDIte]
        have hr : uri_checked_uri_validate_into_typed buf pos n flags mask cap uri_checked_uri_meta_new_typed =
            uri_checked_meta_fail_typed uri_checked_uri_meta_new_typed (-15) := by
          unfold uri_checked_uri_validate_into_typed
          simp -zeta -zetaDelta only [hlt12, hbadF, Bool.false_eq_true, hgt, reduceDIte]
        rw [hl, hr]; exact (meta_fail_rc uri_checked_uri_meta_new_typed (by rw [meta_new_len]; omega) (-15)).symm
      . unfold uri_checked_uri_validate_typed; simp -zeta -zetaDelta only [hbadF, Bool.false_eq_true, hgt, reduceDIte]

/-- Wrapper error & success propagation: `uri-validate-strict`, `uri-valid?`, and `uri-validate-checked` reflect
    `uri-validate` identically on all inputs. -/
theorem uri_wrapper_propagation (buf : List Int) (pos n flags mask cap : Int) :
    uri_checked_uri_validate_strict_typed buf pos n mask cap =
      uri_checked_uri_validate_typed buf pos n 31 mask cap /\
    (uri_checked_uri_valid_p_typed buf pos n flags mask cap = true <->
      uri_checked_uri_validate_typed buf pos n flags mask cap > 0) /\
    (uri_checked_uri_validate_typed buf pos n flags mask cap > 0 ->
      uri_checked_uri_validate_checked_typed buf pos n flags mask cap =
        ResultResult.result_ok (uri_checked_uri_validate_typed buf pos n flags mask cap)) /\
    (uri_checked_uri_validate_typed buf pos n flags mask cap <= 0 ->
      uri_checked_uri_validate_checked_typed buf pos n flags mask cap =
        ResultResult.result_err
          (uri_checked_uri_err_msg_typed (uri_checked_uri_validate_typed buf pos n flags mask cap))) := by
  refine (And.intro rfl (And.intro ?_ (And.intro ?_ ?_)))
  . unfold uri_checked_uri_valid_p_typed; simp only [decide_eq_true_eq]
  . intro hpos; unfold uri_checked_uri_validate_checked_typed; simp only [hpos, reduceDIte]
  . intro hle; unfold uri_checked_uri_validate_checked_typed
    simp only [show Not (uri_checked_uri_validate_typed buf pos n flags mask cap > 0) by omega, reduceDIte]

/-- Universal `max-uri-len` cap monotonicity & exact `-15` oversize rejection: for any valid span, valid `flags`,
    and positive cap (`1 <= cap1`), inputs with `n > cap1` return `-15`; any URI accepted (`> 0`) under `cap1` returns
    the exact same scheme ID under `cap2 >= cap1`. -/
theorem uri_cap_monotonicity (buf : List Int) (pos n flags mask cap1 cap2 : Int) :
    ((uri_checked_check_span_typed (aU8VecLenTyped buf) pos n = true /\
      uri_checked_uri_flags_valid_p_typed flags = true /\ 1 <= cap1 /\ n > cap1) ->
      uri_checked_uri_validate_typed buf pos n flags mask cap1 = -15) /\
    ((uri_checked_uri_validate_typed buf pos n flags mask cap1 > 0 /\ cap1 <= cap2) ->
      uri_checked_uri_validate_typed buf pos n flags mask cap2 =
        uri_checked_uri_validate_typed buf pos n flags mask cap1) := by
  constructor
  . intro hh
    have hinv := cond_valid_false _ _ cap1 hh.1 hh.2.1 hh.2.2.1; have hgt := hh.2.2.2
    unfold uri_checked_uri_validate_typed
    simp only [hinv, Bool.false_eq_true, hgt, reduceDIte]
  . intro hh; have hpos := hh.1; have hle := hh.2
    unfold uri_checked_uri_validate_typed at hpos |-
    cases hsp : uri_checked_check_span_typed (aU8VecLenTyped buf) pos n <;>
      cases hfv : uri_checked_uri_flags_valid_p_typed flags <;> simp only [hsp, hfv, lB, reduceDIte] at hpos |- <;>
      try omega
    by_cases h1 : cap1 < 1; (simp only [h1, lB, reduceIte, reduceDIte] at hpos; omega)
    by_cases h2 : n > cap1; (simp only [h1, h2, lB, reduceIte, reduceDIte] at hpos; omega)
    unfold uri_checked_uri_validate_into_typed
    simp -zeta only [meta_new_len, show Not ((12 : Int) < 12) by decide, show Not (cap2 < 1) by omega, h1, h2,
      show Not (n > cap2) by omega, hsp, hfv, lB, reduceIte, reduceDIte]

private theorem meta_write_slots (m : List Int) (hm : 12 <= aI64VecLenTyped m)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 : Int) :
    let out := uri_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11
    aI64VecRefTyped out 0 = s0 /\ aI64VecRefTyped out 1 = s1 /\ aI64VecRefTyped out 2 = s2 /\
    aI64VecRefTyped out 3 = s3 /\ aI64VecRefTyped out 4 = s4 /\ aI64VecRefTyped out 5 = s5 /\
    aI64VecRefTyped out 6 = s6 /\ aI64VecRefTyped out 7 = s7 /\ aI64VecRefTyped out 8 = s8 /\
    aI64VecRefTyped out 9 = s9 /\ aI64VecRefTyped out 10 = s10 /\ aI64VecRefTyped out 11 = s11 := by
  dsimp only; unfold uri_checked_meta_write_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte]
  repeat' apply And.intro
  all_goals simp (disch := first | omega | (simp only [put_i64_len]; omega)) only [put_i64_ref_ne, put_i64_ref_same]

private theorem meta_write_eq_list_of_len12 (m : List Int) (hm : aI64VecLenTyped m = 12)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 : Int) :
    uri_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 =
      [s0, s1, s2, s3, s4, s5, s6, s7, s8, s9, s10, s11] := by
  have hlen := meta_write_len m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11
  rw [hm, i64Len_eq_nat] at hlen
  have hsl := meta_write_slots m (by omega) s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11; dsimp only at hsl
  generalize uri_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 = w at hlen hsl |-
  apply List.ext_getElem (by simp only [List.length_cons, List.length_nil]; omega)
  intro k hk1 _
  rw [show w[k] = aI64VecRefTyped w (k : Int) by simp only [aI64VecRefTyped, show Not (((k : Nat) : Int) < 0) by omega,
    reduceIte, Int.toNat_natCast, List.getElem?_eq_getElem hk1, Option.getD_some]]
  rcases (show k = 0 \/ k = 1 \/ k = 2 \/ k = 3 \/ k = 4 \/ k = 5 \/ k = 6 \/ k = 7 \/ k = 8 \/ k = 9 \/ k = 10 \/ k =
      11 by omega)
    with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> simp only [Int.natCast_zero,
        Int.natCast_one, Int.cast_ofNat_Int, hsl] <;> rfl

private theorem meta_fail_eq_list_of_len12 (m : List Int) (hm : aI64VecLenTyped m = 12) (err : Int) :
    uri_checked_meta_fail_typed m err = [err, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1] :=
  meta_write_eq_list_of_len12 m hm err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)

private theorem validate_tail_into_indep12 (buf : List Int) (sid colon hs he hk pt ps ed flags : Int)
    (m1 m2 : List Int) (h1 : aI64VecLenTyped m1 = 12) (h2 : aI64VecLenTyped m2 = 12) :
    uri_checked_validate_tail_into_typed buf sid colon hs he hk pt ps ed flags m1 =
      uri_checked_validate_tail_into_typed buf sid colon hs he hk pt ps ed flags m2 := by
  unfold uri_checked_validate_tail_into_typed; simp -zeta only [meta_fail_eq_list_of_len12 _ h1,
    meta_fail_eq_list_of_len12 _ h2, meta_write_eq_list_of_len12 _ h1, meta_write_eq_list_of_len12 _ h2]

private theorem validate_authority_into_indep12 (buf : List Int) (sid colon as_ ed flags : Int)
    (m1 m2 : List Int) (h1 : aI64VecLenTyped m1 = 12) (h2 : aI64VecLenTyped m2 = 12) :
    uri_checked_validate_authority_into_typed buf sid colon as_ ed flags m1 =
      uri_checked_validate_authority_into_typed buf sid colon as_ ed flags m2 := by
  unfold uri_checked_validate_authority_into_typed; simp only [meta_fail_eq_list_of_len12 _ h1,
    meta_fail_eq_list_of_len12 _ h2, meta_write_eq_list_of_len12 _ h1, meta_write_eq_list_of_len12 _ h2,
    validate_tail_into_indep12 _ _ _ _ _ _ _ _ _ _ m1 m2 h1 h2]

private theorem scan_stop_loop_bounds (buf : List Int) (i ed cls rem : Int) (hrem : rem >= 0) (h : i <= ed) :
    i <= uri_checked_scan_stop_loop_typed buf i ed cls rem hrem /\
    uri_checked_scan_stop_loop_typed buf i ed cls rem hrem <= ed := by
  generalize hk : rem.toNat = k; induction k generalizing i rem with
  | zero => rw [uri_checked_scan_stop_loop_typed]; repeat' (first | omega | split)
  | succ m ih => rw [uri_checked_scan_stop_loop_typed]; repeat' (first | omega | split |
      (have := ih (i + 1) (rem - 1) (by omega) (by omega) (by omega); omega))

private theorem find_byte_bounds (buf : List Int) (pos ed ch : Int) (h0 : 0 <= pos) (h1 : pos <= ed) :
    uri_checked_find_byte_typed buf pos ed ch = -1 \/
    (pos <= uri_checked_find_byte_typed buf pos ed ch /\ uri_checked_find_byte_typed buf pos ed ch < ed) := by
  have key : forall i rem (h : rem >= 0), i <= ed -> uri_checked_find_byte_loop_typed buf i ed ch rem h = -1 \/
      (i <= uri_checked_find_byte_loop_typed buf i ed ch rem h /\ uri_checked_find_byte_loop_typed buf i ed ch rem h <
          ed) := by
    intro i rem h hi; generalize hk : rem.toNat = k; induction k generalizing i rem with
    | zero => rw [uri_checked_find_byte_loop_typed]; repeat' (first | omega | split)
    | succ m ih => rw [uri_checked_find_byte_loop_typed]; repeat' (first | omega | split |
        (have := ih (i + 1) (rem - 1) (by omega) (by omega) (by omega); omega))
  unfold uri_checked_find_byte_typed; simp (disch := omega) only [lD, lB, reduceIte, reduceDIte]; exact key _ _ _ h1

private theorem validate_port_bounds (buf : List Int) (pos ed : Int) :
    uri_checked_validate_port_typed buf pos ed = -9 \/
    (1 <= uri_checked_validate_port_typed buf pos ed /\ uri_checked_validate_port_typed buf pos ed <= 65535) := by
  have key : forall i acc rem (h : rem >= 0), uri_checked_parse_port_loop_typed buf i ed acc rem h = -9 \/
      (1 <= uri_checked_parse_port_loop_typed buf i ed acc rem h /\ uri_checked_parse_port_loop_typed buf i ed acc rem
          h <= 65535) := by
    intro i acc rem h; generalize hk : rem.toNat = k; induction k generalizing i acc rem with
    | zero => rw [uri_checked_parse_port_loop_typed]; repeat' (first | omega | (simp only [lG] at *; omega) | split)
    | succ m ih => rw [uri_checked_parse_port_loop_typed]; dsimp only
                   repeat' (first | omega | (simp only [lG] at *; omega) | split |
        exact ih _ _ _ _ (by omega))
  unfold uri_checked_validate_port_typed; repeat' (first | (left; rfl) | exact key _ _ _ _ | split)

private theorem dite_prop (P : Int -> Prop) {c : Prop} [Decidable c] {t : c -> Int} {e : Not c -> Int}
    (ht : forall h, P (t h)) (he : forall h, P (e h)) : P (dite c t e) := by
  by_cases h : c
  . simp only [h, reduceDIte]; exact ht h
  . simp only [h, reduceDIte]; exact he h

private theorem validate_host_range (buf : List Int) (hs he sid flags : Int) :
    (fun r => r < 0 \/ (1 <= r /\ r <= 3)) (uri_checked_validate_host_typed buf hs he sid flags) := by
  unfold uri_checked_validate_host_typed
  repeat (first
    | (apply dite_prop (fun r => r < 0 \/ (1 <= r /\ r <= 3)) <;> intro _)
    | (dsimp only; apply dite_prop (fun r => r < 0 \/ (1 <= r /\ r <= 3)) <;> intro _)
    | (left; omega)
    | (right; omega))

private theorem classify_scheme_range (buf : List Int) (pos ed : Int) :
    (fun r => r < 0 \/ (1 <= r /\ r <= 6 /\ pos < ed)) (uri_checked_classify_scheme_typed buf pos ed) := by
  unfold uri_checked_classify_scheme_typed
  apply dite_prop (fun r => r < 0 \/ (1 <= r /\ r <= 6 /\ pos < ed))
  . intro _; left; omega
  . intro hbad
    have hlt : pos < ed := by
      by_cases h0 : pos < 0
      . exfalso; apply hbad; simp only [h0, reduceDIte]
      . by_cases h1 : pos >= ed
        . exfalso; apply hbad; simp only [h0, h1, reduceDIte]
        . omega
    dsimp only
    repeat (first
      | (apply dite_prop (fun r => r < 0 \/ (1 <= r /\ r <= 6 /\ pos < ed)) <;> intro _)
      | (left; omega)
      | (right; omega))

private def uri_spans_ok (out : List Int) (pos ed : Int) : Prop :=
  1 <= aI64VecRefTyped out 0 /\ aI64VecRefTyped out 0 <= 6 /\
  pos < aI64VecRefTyped out 1 /\ aI64VecRefTyped out 1 < ed /\
  ((aI64VecRefTyped out 4 = 0 /\ aI64VecRefTyped out 2 = -1 /\ aI64VecRefTyped out 3 = -1 /\ aI64VecRefTyped out 5 =
      -1) \/
   (1 <= aI64VecRefTyped out 4 /\ aI64VecRefTyped out 4 <= 3 /\
    pos <= aI64VecRefTyped out 2 /\ aI64VecRefTyped out 2 <= aI64VecRefTyped out 3 /\ aI64VecRefTyped out 3 <= ed /\
    (aI64VecRefTyped out 5 = -1 \/ (1 <= aI64VecRefTyped out 5 /\ aI64VecRefTyped out 5 <= 65535)))) /\
  pos <= aI64VecRefTyped out 6 /\ aI64VecRefTyped out 6 <= aI64VecRefTyped out 7 /\ aI64VecRefTyped out 7 <= ed /\
  ((aI64VecRefTyped out 8 = -1 /\ aI64VecRefTyped out 9 = -1) \/
   (pos <= aI64VecRefTyped out 8 /\ aI64VecRefTyped out 8 <= aI64VecRefTyped out 9 /\ aI64VecRefTyped out 9 <= ed)) /\
  ((aI64VecRefTyped out 10 = -1 /\ aI64VecRefTyped out 11 = -1) \/
   (pos <= aI64VecRefTyped out 10 /\ aI64VecRefTyped out 10 <= aI64VecRefTyped out 11 /\ aI64VecRefTyped out 11 <= ed))

private theorem validate_tail_into_spans_ok (buf : List Int) (pos sid colon hs he hk pt ps ed flags : Int)
    (m : List Int) (hm : 12 <= aI64VecLenTyped m)
    (hpos : 0 <= pos) (hsid : 1 <= sid /\ sid <= 6) (hcol : pos < colon /\ colon < ed)
    (hhost : (hk = 0 /\ hs = -1 /\ he = -1 /\ pt = -1) \/
             (1 <= hk /\ hk <= 3 /\ pos <= hs /\ hs <= he /\ he <= ed /\ (pt = -1 \/ (1 <= pt /\ pt <= 65535))))
    (hps : pos <= ps /\ ps <= ed) :
    let out := uri_checked_validate_tail_into_typed buf sid colon hs he hk pt ps ed flags m
    uri_checked_uri_meta_rc_typed out > 0 -> uri_spans_ok out pos ed := by
  dsimp only
  unfold uri_checked_validate_tail_into_typed
  have hpe_b : ps <= uri_checked_find_path_typed buf ps ed /\ uri_checked_find_path_typed buf ps ed <= ed := by
    have hnot : (decide (ps < 0) || decide (ps > ed)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold uri_checked_find_path_typed
    simp only [hnot, Bool.false_eq_true, reduceDIte]
    exact scan_stop_loop_bounds buf ps ed 6 (ed - ps) (by omega) hps.2
  generalize hpe_eq : uri_checked_find_path_typed buf ps ed = pe at hpe_b |-
  dsimp only
  by_cases hprc : uri_checked_validate_path_typed buf ps pe flags < 0
  . simp only [hprc, reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
  . simp only [hprc, reduceDIte]
    generalize hhq_eq : (if _h : pe < ed then decide (uri_checked_get_u8_typed buf pe = 63) else false) = has_q
    generalize hqs_eq : (if _h : has_q = true then pe + 1 else -1) = qs
    generalize hqe_eq : (if _h : has_q = true then
                (let hf := uri_checked_find_byte_typed buf qs ed 35; if _h : hf >= 0 then hf else ed)
              else -1) = qe
    have hq_ok : (qs = -1 /\ qe = -1 /\ (if has_q = true then qe else pe) = pe) \/
                 (pos <= qs /\ qs <= qe /\ qe <= ed /\ (if has_q = true then qe else pe) = qe) := by
      by_cases hq : has_q = true
      . right
        have hpe_lt : pe < ed := by
          by_cases hlt : pe < ed
          . exact hlt
          . exfalso; rw [<- hhq_eq] at hq; simp only [hlt, reduceDIte] at hq; exact Bool.false_ne_true hq
        have hqs : qs = pe + 1 := by rw [<- hqs_eq]; simp only [hq, reduceDIte]
        have hfb := find_byte_bounds buf qs ed 35 (by omega) (by omega)
        have hqe_def : qe = if _h : uri_checked_find_byte_typed buf qs ed 35 >= 0 then
            uri_checked_find_byte_typed buf qs ed 35 else ed := by
          rw [<- hqe_eq]; simp only [hq, reduceDIte]
        rcases hfb with hf1 | hf2
        . rw [hqe_def]; simp only [hf1, show Not ((-1 : Int) >= 0) by omega, reduceDIte, hq, reduceIte]
          exact (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) trivial)))
        . rw [hqe_def]
          simp only [show uri_checked_find_byte_typed buf qs ed 35 >= 0 by omega, reduceDIte, hq, reduceIte]
          exact (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) trivial)))
      . left; rw [<- hqs_eq, <- hqe_eq]; simp only [hq, reduceDIte, reduceIte]
        exact (And.intro rfl (And.intro rfl rfl))
    by_cases hqrc : (if _h : has_q = true then uri_checked_validate_qf_typed buf qs qe flags else 0) < 0
    . simp only [hqrc, reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
    . simp only [hqrc, reduceDIte]
      generalize hnext_eq : (if _h : has_q = true then qe else pe) = next
      have hnext : pos <= next /\ next <= ed := by
        have hne : next = if has_q = true then qe else pe := by rw [<- hnext_eq]; simp only [dite_eq_ite]
        omega
      generalize hhf_eq : (if _h : next < ed then decide (uri_checked_get_u8_typed buf next = 35) else false) = has_f
      by_cases hf16 : (if _h : has_f = true then uri_checked_flag_set_p_typed flags 16 else false) = true
      . simp only [hf16, reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
      . simp only [hf16, Bool.false_eq_true, reduceDIte]
        by_cases hhasf : has_f = true
        . simp only [hhasf, reduceDIte]
          have hnext_lt : next < ed := by
            by_cases hlt : next < ed
            . exact hlt
            . exfalso; rw [<- hhf_eq] at hhasf; simp only [hlt, reduceDIte] at hhasf; exact Bool.false_ne_true hhasf
          by_cases hfrc : uri_checked_validate_qf_typed buf (next + 1) ed flags < 0
          . simp only [hfrc, reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
          . simp only [hfrc, reduceDIte]; intro _
            have hsl := meta_write_slots m hm sid colon hs he hk pt ps pe qs qe (next + 1) ed
            unfold uri_spans_ok; dsimp only at hsl |-; simp only [hsl]; omega
        . simp only [hhasf, Bool.false_eq_true, reduceDIte]; intro _
          have hsl := meta_write_slots m hm sid colon hs he hk pt ps pe qs qe (-1) (-1)
          unfold uri_spans_ok; dsimp only at hsl |-; simp only [hsl]
          exact And.intro hsid.1 (And.intro hsid.2 (And.intro hcol.1 (And.intro hcol.2 (And.intro hhost (And.intro hps.1
            (And.intro hpe_b.1 (And.intro hpe_b.2 (And.intro (by omega) (Or.inl (And.intro trivial trivial))))))))))

private theorem dite_spans {c : Prop} [Decidable c] {t : c -> List Int} {e : Not c -> List Int}
    {pos ed : Int}
    (ht : forall h, uri_checked_uri_meta_rc_typed (t h) > 0 -> uri_spans_ok (t h) pos ed)
    (he : forall h, uri_checked_uri_meta_rc_typed (e h) > 0 -> uri_spans_ok (e h) pos ed) :
    uri_checked_uri_meta_rc_typed (dite c t e) > 0 -> uri_spans_ok (dite c t e) pos ed := by
  by_cases h : c
  . simp only [h, reduceDIte]; exact ht h
  . simp only [h, reduceDIte]; exact he h

private theorem fail_spans_absurd (m : List Int) (hm : 12 <= aI64VecLenTyped m) (err pos ed : Int)
    (herr : err <= 0) :
    uri_checked_uri_meta_rc_typed (uri_checked_meta_fail_typed m err) > 0 ->
      uri_spans_ok (uri_checked_meta_fail_typed m err) pos ed := by
  intro hrc; rw [meta_fail_rc m hm] at hrc; omega

private theorem validate_authority_into_spans_ok (buf : List Int) (pos sid colon as_ ed flags : Int)
    (m : List Int) (hm : 12 <= aI64VecLenTyped m)
    (hpos : 0 <= pos) (hsid : 1 <= sid /\ sid <= 6) (hcol : pos < colon /\ colon < ed)
    (has_ : pos <= as_ /\ as_ <= ed) :
    uri_checked_uri_meta_rc_typed (uri_checked_validate_authority_into_typed buf sid colon as_ ed flags m) > 0 ->
      uri_spans_ok (uri_checked_validate_authority_into_typed buf sid colon as_ ed flags m) pos ed := by
  unfold uri_checked_validate_authority_into_typed
  have hae : as_ <= uri_checked_find_auth_typed buf as_ ed /\ uri_checked_find_auth_typed buf as_ ed <= ed := by
    have hnot : (decide (as_ < 0) || decide (as_ > ed)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold uri_checked_find_auth_typed
    simp only [hnot, Bool.false_eq_true, reduceDIte]
    exact scan_stop_loop_bounds buf as_ ed 5 (ed - as_) (by omega) has_.2
  have hatp := find_byte_bounds buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 (by omega) hae.1
  apply dite_spans
  . intro _; exact fail_spans_absurd m hm (-6) pos ed (by omega)
  . intro _; apply dite_spans
    . intro _; exact fail_spans_absurd m hm (-6) pos ed (by omega)
    . intro _; apply dite_spans
      . intro hneg; exact fail_spans_absurd m hm _ pos ed (by omega)
      . intro _
        have hhps : pos <= (if _h : uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 >= 0
                           then uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_
                               ed) 64 + 1 else as_) /\
                    (if _h : uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 >= 0
                     then uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_
                         ed) 64 + 1 else as_) <=
                      uri_checked_find_auth_typed buf as_ ed := by
          rcases hatp with hneg | hrange
          . simp only [hneg, show Not ((-1 : Int) >= 0) by omega, reduceDIte]; omega
          . simp only [show uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 >= 0 by
              omega, reduceDIte]; omega
        apply dite_spans
        . intro hbr
          have hps_lt : (if _h : uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 >= 0
                         then uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_
                             ed) 64 + 1 else as_) <
                          uri_checked_find_auth_typed buf as_ ed := by
            by_cases hlt : (if _h : uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 >= 0
                            then uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_
                                ed) 64 + 1 else as_) <
                             uri_checked_find_auth_typed buf as_ ed
            . exact hlt
            . exfalso; simp only [hlt, reduceDIte] at hbr; exact Bool.false_ne_true hbr
          have hcb := find_byte_bounds buf
            ((if _h : uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 >= 0
              then uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 + 1 else as_) + 1)
            (uri_checked_find_auth_typed buf as_ ed) 93 (by omega) (by omega)
          apply dite_spans
          . intro _; exact fail_spans_absurd m hm (-7) pos ed (by omega)
          . intro hcb0
            rcases hcb with h | hcb_rng
            . exfalso; omega
            . apply dite_spans
              . intro _; exact fail_spans_absurd m hm (-7) pos ed (by omega)
              . intro _; apply dite_spans
                . intro _
                  exact validate_tail_into_spans_ok buf pos sid colon _ _ 3 (-1) _ ed flags m hm
                    hpos hsid hcol (Or.inr (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro
                        (by omega) (And.intro (by omega) (Or.inl rfl))))))) (And.intro (by omega) hae.2)
                . intro _; apply dite_spans
                  . intro _
                    have hpv_b := validate_port_bounds buf
                      (uri_checked_find_byte_typed buf
                        ((if _h : uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 >= 0
                          then uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_
                              ed) 64 + 1 else as_) + 1)
                        (uri_checked_find_auth_typed buf as_ ed) 93 + 2)
                      (uri_checked_find_auth_typed buf as_ ed)
                    apply dite_spans
                    . intro hneg; exact fail_spans_absurd m hm _ pos ed (by omega)
                    . intro hge
                      rcases hpv_b with h | hpv_rng
                      . exfalso; omega
                      . exact validate_tail_into_spans_ok buf pos sid colon _ _ 3 _ _ ed flags m hm
                          hpos hsid hcol (Or.inr (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
                              (And.intro (by omega) (And.intro (by omega) (Or.inr
                              hpv_rng))))))) (And.intro (by omega) hae.2)
                  . intro _; exact fail_spans_absurd m hm (-7) pos ed (by omega)
        . intro _
          let hps_v := if _h : uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 >= 0
                       then uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 + 1 else as_
          let ae_v := uri_checked_find_auth_typed buf as_ ed
          have hcp := find_byte_bounds buf hps_v ae_v 58 (by omega) hhps.2
          let cp_v := uri_checked_find_byte_typed buf hps_v ae_v 58
          let he_v := if _h : cp_v >= 0 then cp_v else ae_v
          have hhe : hps_v <= he_v /\ he_v <= ae_v := by
            unfold he_v
            rcases hcp with h | h
            . simp only [cp_v, h, show Not ((-1 : Int) >= 0) by omega, reduceDIte]; omega
            . simp only [cp_v, show cp_v >= 0 by omega, reduceDIte]; omega
          have hhk_b := validate_host_range buf hps_v he_v sid flags
          apply dite_spans
          . intro hneg; exact fail_spans_absurd m hm _ pos ed (by omega)
          . intro hhk0
            rcases hhk_b with h | hhk_rng
            . exfalso; dsimp only [hps_v, he_v, cp_v, ae_v] at h; omega
            . apply dite_spans
              . intro _
                have hpv_b := validate_port_bounds buf (cp_v + 1) ae_v
                apply dite_spans
                . intro hneg; exact fail_spans_absurd m hm _ pos ed (by omega)
                . intro hge
                  rcases hpv_b with h | hpv_rng
                  . exfalso; dsimp only [hps_v, he_v, cp_v, ae_v] at h; omega
                  . exact validate_tail_into_spans_ok buf pos sid colon hps_v he_v _ _ ae_v ed flags m hm
                      hpos hsid hcol (Or.inr (And.intro hhk_rng.1 (And.intro hhk_rng.2 (And.intro hhps.1 (And.intro
                          hhe.1 (And.intro (by omega) (Or.inr hpv_rng))))))) (And.intro (by omega) hae.2)
              . intro _
                exact validate_tail_into_spans_ok buf pos sid colon hps_v he_v _ (-1) ae_v ed flags m hm
                  hpos hsid hcol (Or.inr (And.intro hhk_rng.1 (And.intro hhk_rng.2 (And.intro hhps.1 (And.intro hhe.1
                      (And.intro (by omega) (Or.inl rfl))))))) (And.intro (by omega) hae.2)

/-- Universal `-into` reused-metadata overwrite independence and nonzero-offset span bounds: output metadata on
    length-12 vectors is independent of prior slots, and every reported span lies within `[pos, pos+n]`. -/
theorem uri_validate_into_reused_and_spans_universal (buf : List Int) (pos n flags mask cap : Int) :
    (forall m1 m2 : List Int, aI64VecLenTyped m1 = 12 -> aI64VecLenTyped m2 = 12 ->
      uri_checked_uri_validate_into_typed buf pos n flags mask cap m1 =
        uri_checked_uri_validate_into_typed buf pos n flags mask cap m2) /\
    (forall m : List Int, 12 <= aI64VecLenTyped m ->
      let out := uri_checked_uri_validate_into_typed buf pos n flags mask cap m
      uri_checked_uri_meta_rc_typed out > 0 ->
      0 <= pos /\ 0 <= n /\ pos + n <= aU8VecLenTyped buf /\ uri_spans_ok out pos (pos + n)) := by
  constructor
  . intro m1 m2 h1 h2
    unfold uri_checked_uri_validate_into_typed
    simp -zeta only [h1, h2, show Not ((12 : Int) < 12) by omega, reduceDIte, meta_fail_eq_list_of_len12 _ h1,
      meta_fail_eq_list_of_len12 _ h2, validate_authority_into_indep12 _ _ _ _ _ _ m1 m2 h1 h2,
      validate_tail_into_indep12 _ _ _ _ _ _ _ _ _ _ m1 m2 h1 h2]
  . intro m hm
    dsimp only
    unfold uri_checked_uri_validate_into_typed
    simp -zeta -zetaDelta only [show Not (aI64VecLenTyped m < 12) by omega, reduceDIte]
    by_cases hbad : (if _h : (!uri_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
                     else if _h : (!uri_checked_uri_flags_valid_p_typed flags) = true then true
                     else decide (cap < 1)) = true
    . simp -zeta -zetaDelta only [hbad, reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
    . have hbadF : (if _h : (!uri_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
                    else if _h : (!uri_checked_uri_flags_valid_p_typed flags) = true then true
                    else decide (cap < 1)) = false := by
        cases h : (if _h : (!uri_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
                   else if _h : (!uri_checked_uri_flags_valid_p_typed flags) = true then true
                   else decide (cap < 1))
        . rfl
        . exact absurd h hbad
      simp -zeta -zetaDelta only [hbadF, Bool.false_eq_true, reduceDIte]
      have hsp : uri_checked_check_span_typed (aU8VecLenTyped buf) pos n = true := by
        cases h : uri_checked_check_span_typed (aU8VecLenTyped buf) pos n
        . exfalso; apply hbad; simp only [h, Bool.not_false, reduceDIte]
        . rfl
      have hsp_b := (check_span_iff _ _ _).mp hsp
      by_cases hgt : n > cap
      . simp -zeta -zetaDelta only [hgt, reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
      . simp -zeta -zetaDelta only [hgt, reduceDIte]
        by_cases hn0 : n = 0
        . simp -zeta -zetaDelta only [hn0, reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
        . simp -zeta -zetaDelta only [hn0, reduceDIte]
          dsimp only
          by_cases hsc : uri_checked_scan_illegal_typed buf pos (pos + n) < 0
          . simp -zeta -zetaDelta only [hsc, reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
          . simp -zeta -zetaDelta only [hsc, reduceDIte]
            by_cases hcol0 : uri_checked_find_colon_typed buf pos (pos + n) < 0
            . simp -zeta -zetaDelta only [hcol0, reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
            . simp -zeta -zetaDelta only [hcol0, reduceDIte]
              have hcol_lt : pos <= uri_checked_find_colon_typed buf pos (pos +
                  n) /\ uri_checked_find_colon_typed buf pos (pos + n) < pos + n := by
                have hnot : (decide (pos < 0) || decide (pos > pos + n)) = false := by
                  simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
                unfold uri_checked_find_colon_typed at hcol0 |-
                simp only [hnot, Bool.false_eq_true, reduceDIte] at hcol0 |-
                have hjb := scan_stop_loop_bounds buf pos (pos + n) 1 (pos + n - pos) (by omega) (by omega)
                generalize hj_eq : uri_checked_scan_stop_loop_typed buf pos (pos + n) 1 (pos + n - pos) (by
                    omega) = j at hjb hcol0 |-
                by_cases hj : (if _h : j < pos + n then decide (uri_checked_get_u8_typed buf j = 58) else false) = true
                . simp only [hj, reduceDIte]
                  have hjlt : j < pos + n := by
                    by_cases hlt : j < pos + n
                    . exact hlt
                    . exfalso; simp only [hlt, reduceDIte] at hj; exact Bool.false_ne_true hj
                  exact (And.intro hjb.1 hjlt)
                . simp only [hj, Bool.false_eq_true, reduceDIte] at hcol0; omega
              have hsid_r := classify_scheme_range buf pos (uri_checked_find_colon_typed buf pos (pos + n))
              by_cases hsid0 : uri_checked_classify_scheme_typed buf pos (uri_checked_find_colon_typed buf pos (pos +
                  n)) < 0
              . simp -zeta -zetaDelta only [hsid0, reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
              . simp -zeta -zetaDelta only [hsid0, reduceDIte]
                have hsid_ok : 1 <= uri_checked_classify_scheme_typed buf pos (uri_checked_find_colon_typed buf pos
                    (pos + n)) /\
                    uri_checked_classify_scheme_typed buf pos (uri_checked_find_colon_typed buf pos (pos + n)) <= 6 /\
                    pos < uri_checked_find_colon_typed buf pos (pos + n) := by rcases hsid_r with h | h <;> omega
                by_cases hall : (!uri_checked_uri_scheme_allowed_p_typed mask (uri_checked_classify_scheme_typed buf
                    pos (uri_checked_find_colon_typed buf pos (pos + n)))) = true
                . simp -zeta -zetaDelta only [hall, reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
                . simp -zeta -zetaDelta only [hall, Bool.false_eq_true, reduceDIte]
                  by_cases hss : (if _h : (uri_checked_find_colon_typed buf pos (pos + n) + 1) + 2 <= pos + n then
                                    if _h : uri_checked_get_u8_typed buf (uri_checked_find_colon_typed buf pos (pos +
                                        n) + 1) = 47 then
                                      decide (uri_checked_get_u8_typed buf ((uri_checked_find_colon_typed buf pos (pos
                                          + n) + 1) + 1) = 47)
                                    else false
                                  else false) = true
                  . simp -zeta -zetaDelta only [hss, reduceDIte]
                    have hass : (uri_checked_find_colon_typed buf pos (pos + n) + 1) + 2 <= pos + n := by
                      by_cases hle : (uri_checked_find_colon_typed buf pos (pos + n) + 1) + 2 <= pos + n
                      . exact hle
                      . exfalso; simp only [hle, reduceDIte] at hss; exact Bool.false_ne_true hss
                    intro hrc
                    refine (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
                        (validate_authority_into_spans_ok buf pos _ _ _ (pos + n) flags m hm
                        (by omega) (And.intro hsid_ok.1 hsid_ok.2.1) (And.intro hsid_ok.2.2 hcol_lt.2) (And.intro (by
                            omega) hass) hrc))))
                  . simp -zeta -zetaDelta only [hss, Bool.false_eq_true, reduceDIte]
                    by_cases hsid5 : uri_checked_classify_scheme_typed buf pos (uri_checked_find_colon_typed buf pos
                        (pos + n)) <= 5
                    . simp -zeta -zetaDelta only [hsid5, reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
                    . simp -zeta -zetaDelta only [hsid5, reduceDIte]
                      intro hrc
                      refine (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
                          (validate_tail_into_spans_ok buf pos _ _ (-1) (-1) 0 (-1) _ (pos + n) flags m hm
                          (by omega) (And.intro hsid_ok.1 hsid_ok.2.1) (And.intro hsid_ok.2.2 hcol_lt.2)
                          (Or.inl (And.intro rfl (And.intro rfl (And.intro rfl rfl)))) (And.intro (by omega) (by
                              omega)) hrc))))

/-- Concrete Nonzero-Offset (`pos = 3`), Reused Dirty-`meta` Overwrite, and Undersized-`meta` (`< 12`) Witnesses
    (complementing `uri_validate_into_reused_and_spans_universal`). -/
theorem uri_validate_into_nonzero_offset_witnesses :
    let buf : List Int := [88, 88, 88, 104, 116, 116, 112, 115, 58, 47, 47, 97, 46, 99, 111, 109, 58, 52, 52, 51, 47,
        112, 63, 113, 61, 49, 35, 102, 89, 89]
    let dirty : List Int := [99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99]
    let m1 := uri_checked_uri_validate_into_typed buf 3 25 15 63 1024 dirty
    let m2 := uri_checked_uri_validate_into_typed [106, 97, 118, 97, 115, 99, 114, 105, 112, 116, 58,
        49] 0 12 31 (-1) 1024 m1
    let small : List Int := [7, 7, 7]
    m1 = [2, 8, 11, 16, 1, 443, 20, 22, 23, 26, 27, 28] /\
    m2 = [-12, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1] /\
    uri_checked_uri_validate_into_typed buf 3 25 15 63 1024 small = small /\
    uri_checked_uri_meta_rc_typed (uri_checked_uri_validate_into_typed buf 3 25 15 63 1024 small) = -1 := by
  decide +kernel

/-! ## Section 7: Universal 61-Bit Fixnum Range Safety, Overflow Guards & Exact Encoder Roundtrip -/

private theorem pct_len_loop_range (src : List Int) (i ed acc rem : Int) (h : rem >= 0) (h0 : 0 <= acc)
    (h1 : acc <= 1152921504606846975) :
    uri_checked_pct_len_loop_typed src i ed acc rem h = -1 \/ (0 <= uri_checked_pct_len_loop_typed src i ed acc rem h /\
      uri_checked_pct_len_loop_typed src i ed acc rem h <= 1152921504606846975) := by
  generalize hk : rem.toNat = k; induction k generalizing i acc rem with
  | zero => rw [uri_checked_pct_len_loop_typed]; repeat' (first | omega | split)
  | succ m ih => rw [uri_checked_pct_len_loop_typed]; unfold uri_checked_max_fixnum_typed; dsimp only
                 repeat' (first | omega | split | exact ih _ _ _ _ (by omega) (by omega) (by omega))

/-- Universal 61-bit signed fixnum range safety: `add-bounded a b` equals `if 0 <= a /\ 0 <= b /\ a + b <= 2^60 - 1`
    `then a + b else -1`; `uri-encode-origin-size` returns `-1` or `[4, 2^60 - 1]` (with `-1` on `max-fixnum`
    query/frag len); `uri-pct-encoded-len-for` and `uri-pct-encoded-len` return `-1` or `[0, 2^60 - 1]`. -/
theorem uri_61bit_range_safety_universal :
    (forall a b : Int,
      uri_checked_add_bounded_typed a b =
        if 0 <= a /\ 0 <= b /\ a + b <= 1152921504606846975 then a + b else -1) /\
    (forall sl hl port pl ql fl : Int,
      let r := uri_checked_uri_encode_origin_size_typed sl hl port pl ql fl
      r = -1 \/ (4 <= r /\ r <= 1152921504606846975)) /\
    (forall sl hl port pl fl : Int,
      uri_checked_uri_encode_origin_size_typed sl hl port pl 1152921504606846975 fl = -1) /\
    (forall sl hl port pl ql : Int,
      uri_checked_uri_encode_origin_size_typed sl hl port pl ql 1152921504606846975 = -1) /\
    (forall raw nu : Int,
      let r := uri_checked_uri_pct_encoded_len_for_typed raw nu
      r = -1 \/ (0 <= r /\ r <= 1152921504606846975)) /\
    (forall (src : List Int) (pos n : Int),
      let r := uri_checked_uri_pct_encoded_len_typed src pos n
      r = -1 \/ (0 <= r /\ r <= 1152921504606846975)) := by
  have hadd : forall a b : Int, uri_checked_add_bounded_typed a b =
      if 0 <= a /\ 0 <= b /\ a + b <= 1152921504606846975 then a + b else -1 := by
    intro a b; unfold uri_checked_add_bounded_typed uri_checked_max_fixnum_typed
    repeat' (first | rfl | omega | contradiction | (simp only [lG] at *; omega) | split)
  have hstep_rng : forall x y : Int, (x = -1 \/ (4 <= x /\ x <= 1152921504606846975)) ->
      let z := uri_checked_add_bounded_typed x y
      z = -1 \/ (4 <= z /\ z <= 1152921504606846975) := by
    intro x y hx; dsimp only; rw [hadd]
    split
    . rename_i h; rcases hx with h1 | h2
      . omega
      . exact Or.inr (And.intro (by omega) (by omega))
    . exact Or.inl rfl
  refine And.intro hadd (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro (fun raw nu => ?_) (fun src pos n =>
      ?_)))))
  . intro sl hl port pl ql fl
    dsimp only; unfold uri_checked_uri_encode_origin_size_typed
    extract_lets pdig
    split
    . exact Or.inl rfl
    . rename_i s0 s1 s2 s3 s4 hcond
      have hge : 1 <= sl /\ 0 <= hl /\ 0 <= pdig /\ 0 <= pl /\ -1 <= ql /\ -1 <= fl := by
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hcond; omega
      have hs0 : s0 = -1 \/ (4 <= s0 /\ s0 <= 1152921504606846975) := by
        unfold s0; rw [hadd]; split
        . rename_i h; exact Or.inr (And.intro (by omega) (by omega))
        . exact Or.inl rfl
      have hs1 : s1 = -1 \/ (4 <= s1 /\ s1 <= 1152921504606846975) := hstep_rng s0 hl hs0
      have hs2 : s2 = -1 \/ (4 <= s2 /\ s2 <= 1152921504606846975) := by
        unfold s2; split
        . exact hs1
        . exact hstep_rng _ pdig (hstep_rng s1 1 hs1)
      have hs3 : s3 = -1 \/ (4 <= s3 /\ s3 <= 1152921504606846975) := hstep_rng s2 pl hs2
      have hs4 : s4 = -1 \/ (4 <= s4 /\ s4 <= 1152921504606846975) := by
        unfold s4; split
        . exact hs3
        . exact hstep_rng _ ql (hstep_rng s3 1 hs3)
      split
      . exact hs4
      . exact hstep_rng _ fl (hstep_rng s4 1 hs4)
  . intro sl hl port pl fl
    unfold uri_checked_uri_encode_origin_size_typed
    extract_lets pdig
    split
    . rfl
    . rename_i s0 s1 s2 s3 s4 hcond
      have hge : 1 <= sl /\ 0 <= hl /\ 0 <= pdig /\ 0 <= pl /\ -1 <= fl := by
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hcond; omega
      have hs0 : s0 = -1 \/ (4 <= s0 /\ s0 <= 1152921504606846975) := by
        unfold s0; rw [hadd]; split
        . rename_i h; exact Or.inr (And.intro (by omega) (by omega))
        . exact Or.inl rfl
      have hs1 : s1 = -1 \/ (4 <= s1 /\ s1 <= 1152921504606846975) := hstep_rng s0 hl hs0
      have hs2 : s2 = -1 \/ (4 <= s2 /\ s2 <= 1152921504606846975) := by
        unfold s2; split
        . exact hs1
        . exact hstep_rng _ pdig (hstep_rng s1 1 hs1)
      have hs3 : s3 = -1 \/ (4 <= s3 /\ s3 <= 1152921504606846975) := hstep_rng s2 pl hs2
      have hs3_1 := hstep_rng s3 1 hs3
      have hs4_eq : s4 = -1 := by
        unfold s4
        simp only [show Not ((1152921504606846975 : Int) < 0) by omega, reduceDIte]
        rw [hadd]; split
        . rename_i h; exfalso; rcases hs3_1 with h1 | h2 <;> omega
        . rfl
      rw [hs4_eq]
      split
      . rfl
      . rw [show uri_checked_add_bounded_typed (-1) 1 = -1 by decide, hadd]
        split
        . rename_i h; omega
        . rfl
  . intro sl hl port pl ql
    unfold uri_checked_uri_encode_origin_size_typed
    extract_lets pdig
    split
    . rfl
    . rename_i s0 s1 s2 s3 s4 hcond
      have hge : 1 <= sl /\ 0 <= hl /\ 0 <= pdig /\ 0 <= pl /\ -1 <= ql := by
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hcond; omega
      have hs0 : s0 = -1 \/ (4 <= s0 /\ s0 <= 1152921504606846975) := by
        unfold s0; rw [hadd]; split
        . rename_i h; exact Or.inr (And.intro (by omega) (by omega))
        . exact Or.inl rfl
      have hs1 : s1 = -1 \/ (4 <= s1 /\ s1 <= 1152921504606846975) := hstep_rng s0 hl hs0
      have hs2 : s2 = -1 \/ (4 <= s2 /\ s2 <= 1152921504606846975) := by
        unfold s2; split
        . exact hs1
        . exact hstep_rng _ pdig (hstep_rng s1 1 hs1)
      have hs3 : s3 = -1 \/ (4 <= s3 /\ s3 <= 1152921504606846975) := hstep_rng s2 pl hs2
      have hs4 : s4 = -1 \/ (4 <= s4 /\ s4 <= 1152921504606846975) := by
        unfold s4; split
        . exact hs3
        . exact hstep_rng _ ql (hstep_rng s3 1 hs3)
      have hs4_1 := hstep_rng s4 1 hs4
      simp only [show Not ((1152921504606846975 : Int) < 0) by omega, reduceDIte]
      rw [hadd]; split
      . rename_i h; exfalso; rcases hs4_1 with h1 | h2 <;> omega
      . rfl
  . dsimp only; unfold uri_checked_uri_pct_encoded_len_for_typed uri_checked_max_fixnum_typed
    simp only [Int.fdiv_eq_ediv, show (0 : Int) <= 2 by omega, true_or, reduceIte, Int.sub_zero]
    repeat' (first | omega | contradiction | (simp only [lG] at *; omega) | split)
  . dsimp only; unfold uri_checked_uri_pct_encoded_len_typed; split
    . exact Or.inl rfl
    . rename_i h; simp only [lB, check_span_iff] at h; exact pct_len_loop_range _ _ _ _ _ _ (by omega) (by omega)

/-- Concrete 61-bit signed fixnum (`2^60 - 1 = 1152921504606846975`) boundary and overflow witnesses for
    `add-bounded`, `uri-pct-encoded-len-for`, `uri-port-digits`, and `uri-encode-origin-size`. -/
theorem uri_size_helpers_61bit_overflow_exact :
    uri_checked_max_fixnum_typed = 1152921504606846975 /\
    uri_checked_add_bounded_typed 1152921504606846974 1 = 1152921504606846975 /\
    uri_checked_add_bounded_typed 1152921504606846975 1 = -1 /\
    uri_checked_add_bounded_typed (-1) 0 = -1 /\
    uri_checked_uri_pct_encoded_len_for_typed 384307168202282325 384307168202282325 = 1152921504606846975 /\
    uri_checked_uri_pct_encoded_len_for_typed 384307168202282326 384307168202282326 = -1 /\
    uri_checked_uri_pct_encoded_len_for_typed 1152921504606846975 0 = 1152921504606846975 /\
    uri_checked_uri_pct_encoded_len_for_typed 1152921504606846976 0 = -1 /\
    uri_checked_uri_pct_encoded_len_for_typed 5 6 = -1 /\
    uri_checked_uri_port_digits_typed (-1) = 0 /\
    uri_checked_uri_port_digits_typed 1 = 1 /\
    uri_checked_uri_port_digits_typed 80 = 2 /\
    uri_checked_uri_port_digits_typed 443 = 3 /\
    uri_checked_uri_port_digits_typed 8443 = 4 /\
    uri_checked_uri_port_digits_typed 65535 = 5 /\
    uri_checked_uri_port_digits_typed 0 = -9 /\
    uri_checked_uri_port_digits_typed 65536 = -9 /\
    uri_checked_uri_encode_origin_size_typed 5 1152921504606846967 (-1) 0 (-1) (-1) = 1152921504606846975 /\
    uri_checked_uri_encode_origin_size_typed 5 1152921504606846968 (-1) 0 (-1) (-1) = -1 /\
    uri_checked_uri_encode_origin_size_typed 5 5 (-1) 1 1152921504606846975 (-1) = -1 /\
    uri_checked_uri_encode_origin_size_typed 5 5 (-1) 1 (-1) 1152921504606846975 = -1 /\
    uri_checked_uri_encode_origin_size_typed 5 1152921504606846975 (-1) 1 5 (-1) = -1 /\
    uri_checked_uri_encode_origin_size_typed 5 1152921504606846975 (-1) 1 (-1) 5 = -1 /\
    uri_checked_uri_encode_origin_size_typed 5 10 8443 9 3 (-1) = 36 /\
    uri_checked_uri_encode_origin_size_typed 0 10 (-1) 0 (-1) (-1) = -1 /\
    uri_checked_uri_encode_origin_size_typed 5 10 0 0 (-1) (-1) = -1 /\
    uri_checked_uri_encode_origin_size_typed 5 10 65536 0 (-1) (-1) = -1 := by
  decide

/-- Canonical uppercase percent-encoder soundness: exact length, canonical `%XX` output, unreserved preservation,
    undersized-buffer rejection (`-5`), and unchanged `dst` on error. -/
theorem uri_pct_encode_canonical_exact :
    let raw : List Int := [97, 32, 98, 47, 99, 126, 45, 46, 95, 48, 57, 33]
    let enc : List Int := [97, 37, 50, 48, 98, 37, 50, 70, 99, 126, 45, 46, 95, 48, 57, 37, 50, 49]
    uri_checked_uri_pct_encoded_len_typed raw 0 12 = 18 /\
    uri_checked_uri_pct_encoded_len_typed raw (-1) 12 = -1 /\
    uri_checked_uri_pct_encode_check_typed raw 0 12 17 0 = -5 /\
    uri_checked_uri_pct_encode_check_typed raw 0 12 18 0 = 18 /\
    uri_checked_uri_pct_encode_into_typed raw 0 12 (aU8VecMakeTyped 18 0) 0 = enc /\
    uri_checked_uri_pct_encode_into_typed raw 0 12 (aU8VecMakeTyped 4 7) 0 = aU8VecMakeTyped 4 7 /\
    uri_checked_uri_pct_encode_checked_typed raw 0 12 = ResultResult.result_ok enc := by
  decide +kernel

/-- Checked origin URI encoder validation: rejects dangerous schemes (`-12`), disallowed schemes (`-13`), bad scheme
    (`-2`), illegal bytes (`-3`), bad IPv6 (`-7`), smuggled `@`/`:`/`/` in host (`-8`), invalid port (`-9`), bad or
    traversal paths (`-10`), smuggled `#` in query (`-11`), disallowed fragment (`-14`), destination overflow (`-1`),
    and leaves `dst` untouched on error. -/
theorem uri_encode_origin_errors_exact :
    let empty : List Int := []
    uri_checked_uri_encode_origin_check_typed [106, 97, 118, 97, 115, 99, 114, 105, 112, 116] [120, 46, 99, 111,
        109] (-1) [47] false empty false empty 0 (-1) 64 0 = -12 /\
    uri_checked_uri_encode_origin_check_typed [104, 116, 116, 112] [120, 46, 99, 111,
        109] (-1) [47] false empty false empty 31 2 64 0 = -13 /\
    uri_checked_uri_encode_origin_check_typed [49, 98, 97, 100] [120, 46, 99, 111,
        109] (-1) [47] false empty false empty 31 63 64 0 = -2 /\
    uri_checked_uri_encode_origin_check_typed [104, 116, 116, 112, 115] [120, 92, 121, 46, 99, 111,
        109] (-1) [47] false empty false empty 0 (-1) 64 0 = -3 /\
    uri_checked_uri_encode_origin_check_typed [104, 116, 116, 112, 115] [91, 49, 58, 58, 50, 58, 58, 51,
        93] (-1) [47] false empty false empty 31 63 64 0 = -7 /\
    uri_checked_uri_encode_origin_check_typed [104, 116, 116, 112, 115] [97, 64, 101, 118, 105, 108, 46, 99, 111,
        109] (-1) [47] false empty false empty 0 63 64 0 = -8 /\
    uri_checked_uri_encode_origin_check_typed [104, 116, 116, 112, 115] [97, 46, 99, 111, 109, 58, 56,
        48] (-1) [47] false empty false empty 0 63 64 0 = -8 /\
    uri_checked_uri_encode_origin_check_typed [104, 116, 116, 112, 115] [97, 46, 99, 111, 109, 47,
        120] (-1) [47] false empty false empty 0 63 64 0 = -8 /\
    uri_checked_uri_encode_origin_check_typed [104, 116, 116, 112, 115] [97, 46, 99, 111,
        109] 0 [47] false empty false empty 31 63 64 0 = -9 /\
    uri_checked_uri_encode_origin_check_typed [104, 116, 116, 112, 115] [97, 46, 99, 111, 109] (-1) [114, 101,
        108] false empty false empty 0 63 64 0 = -10 /\
    uri_checked_uri_encode_origin_check_typed [104, 116, 116, 112, 115] [97, 46, 99, 111, 109] (-1) [47, 46, 46, 47,
        120] false empty false empty 31 63 64 0 = -10 /\
    uri_checked_uri_encode_origin_check_typed [104, 116, 116, 112, 115] [97, 46, 99, 111, 109] (-1) [47] true [97, 35,
        98] false empty 0 63 64 0 = -11 /\
    uri_checked_uri_encode_origin_check_typed [104, 116, 116, 112, 115] [97, 46, 99, 111,
        109] (-1) [47] false empty true [116, 111, 112] 31 63 64 0 = -14 /\
    uri_checked_uri_encode_origin_check_typed [104, 116, 116, 112, 115] [97, 46, 99, 111,
        109] (-1) [47] false empty false empty 31 63 4 0 = -1 /\
    uri_checked_uri_encode_origin_into_typed [106, 97, 118, 97, 115, 99, 114, 105, 112, 116] [120, 46, 99, 111,
        109] (-1) [47] false empty false empty 0 (-1) (aU8VecMakeTyped 4 9) 0 = aU8VecMakeTyped 4 9 := by
  decide +kernel

/-- End-to-end structural validation proofs across HTTPS/LDH, HTTP/IPv4, HTTP/IPv6+port+query+frag, WS, WSS, FTP,
    and authority-less URN, verifying EVERY metadata slot `[0..11]`. -/
theorem uri_end_to_end_structural_validation :
    let m1 := uri_checked_uri_validate_into_typed [104, 116, 116, 112, 115, 58, 47, 47, 97, 112, 105, 46, 101, 120, 97,
        109, 112, 108, 101, 46, 99, 111, 109, 58, 56, 52, 52, 51, 47, 118, 49, 47, 111, 107, 63, 107, 61, 49] 0 38 31 63
        4096 uri_checked_uri_meta_new_typed
    let m2 := uri_checked_uri_validate_into_typed [104, 116, 116, 112, 58, 47, 47, 49, 50, 55, 46, 48, 46, 48, 46, 49,
        47, 104, 101, 97, 108, 116, 104] 0 23 31 63 4096 uri_checked_uri_meta_new_typed
    let m3 := uri_checked_uri_validate_into_typed [104, 116, 116, 112, 58, 47, 47, 91, 58, 58, 49, 93, 58, 56, 48, 56,
        48, 47, 97, 63, 98, 61, 50, 35, 116, 111, 112] 0 27 15 63 4096 uri_checked_uri_meta_new_typed
    let m4 := uri_checked_uri_validate_into_typed [117, 114, 110, 58, 105, 115, 98, 110, 58, 48, 52, 53, 49, 52, 53,
        48, 53, 50, 51] 0 19 0 63 4096 uri_checked_uri_meta_new_typed
    m1 = [2, 5, 8, 23, 1, 8443, 28, 34, 35, 38, -1, -1] /\
    m2 = [1, 4, 7, 16, 2, -1, 16, 23, -1, -1, -1, -1] /\
    m3 = [1, 4, 7, 12, 3, 8080, 17, 19, 20, 23, 24, 27] /\
    m4 = [6, 3, -1, -1, 0, -1, 4, 19, -1, -1, -1, -1] /\
    uri_checked_uri_validate_strict_typed [119, 115, 58, 47, 47, 115, 46, 101, 120, 97, 109, 112, 108, 101, 46, 99,
        111, 109, 47, 108, 105, 118, 101] 0 23 63 4096 = 3 /\
    uri_checked_uri_validate_strict_typed [119, 115, 115, 58, 47, 47, 115, 46, 101, 120, 97, 109, 112, 108, 101, 46,
        99, 111, 109, 47, 108, 105, 118, 101] 0 24 63 4096 = 4 /\
    uri_checked_uri_validate_strict_typed [102, 116, 112, 58, 47, 47, 102, 46, 101, 120, 97, 109, 112, 108, 101, 46,
        99, 111, 109, 47, 112, 117, 98] 0 23 63 4096 = 5 := by
  decide +kernel

/-- Exact checked origin encoder round-trip & 12-slot recovery: encoding via `uri-encode-origin-into` and validating
    with `uri-validate-into` recovers the exact scheme, host, port, path, query, and fragment metadata slots. -/
theorem uri_encode_origin_roundtrip_recovery :
    let empty : List Int := []
    let u1 := uri_checked_uri_encode_origin_into_typed
                [104, 116, 116, 112, 115] [91, 50, 48, 48, 49, 58, 100, 98, 56, 58, 58, 49, 93] 8443 [47, 118, 49, 47,
                    105, 116, 101, 109, 115]
                true [107, 61, 49] false empty 31 63 (aU8VecMakeTyped 39 0) 0
    let m1 := uri_checked_uri_validate_into_typed u1 0 39 31 63 4096 uri_checked_uri_meta_new_typed
    let u2 := uri_checked_uri_encode_origin_into_typed
                [104, 116, 116, 112] [49, 57, 50, 46, 48, 46, 50, 46, 49, 48] 8080 [47, 97, 112, 105]
                true [97, 61, 49, 38, 98, 61, 50] true [115, 101, 99, 49] 15 63 (aU8VecMakeTyped 39 0) 0
    let m2 := uri_checked_uri_validate_into_typed u2 0 39 15 63 4096 uri_checked_uri_meta_new_typed
    u1 = [104, 116, 116, 112, 115, 58, 47, 47, 91, 50, 48, 48, 49, 58, 100, 98, 56, 58, 58, 49, 93, 58, 56, 52, 52, 51,
        47, 118, 49, 47, 105, 116, 101, 109, 115, 63, 107, 61, 49] /\
    m1 = [2, 5, 8, 21, 3, 8443, 26, 35, 36, 39, -1, -1] /\
    u2 = [104, 116, 116, 112, 58, 47, 47, 49, 57, 50, 46, 48, 46, 50, 46, 49, 48, 58, 56, 48, 56, 48, 47, 97, 112, 105,
        63, 97, 61, 49, 38, 98, 61, 50, 35, 115, 101, 99, 49] /\
    m2 = [1, 4, 7, 17, 2, 8080, 22, 26, 27, 34, 35, 39] := by
  decide +kernel

/-! ## Section 8: Complete Axiom Audit (100% of Public Theorems) -/

#print axioms uri_meta_new_exact
#print axioms uri_meta_fail_clears_all_spans
#print axioms uri_flags_bounds_exact
#print axioms uri_scheme_mask_exact
#print axioms uri_scheme_allowed_exact
#print axioms uri_unreserved_exact
#print axioms uri_illegal_byte_exact
#print axioms uri_backslash_ctl_impossibility
#print axioms uri_validate_pct_exact
#print axioms uri_scheme_classify_exact
#print axioms uri_dangerous_scheme_universal
#print axioms uri_dangerous_scheme_prefix_impossibility
#print axioms uri_dangerous_scheme_impossibility
#print axioms uri_ipv4_strict_sound
#print axioms uri_ipv6_strict_sound
#print axioms uri_hostname_ldh_strict_sound
#print axioms uri_port_strict_sound
#print axioms uri_userinfo_at_ssrf_universal
#print axioms uri_userinfo_at_ssrf_impossibility
#print axioms uri_path_traversal_universal
#print axioms uri_path_traversal_impossibility
#print axioms uri_mandatory_authority_universal
#print axioms uri_mandatory_authority_witnesses
#print axioms uri_ambiguous_numeric_host_universal
#print axioms uri_host_last_label_numeric_exact
#print axioms uri_ambiguous_host_witnesses
#print axioms uri_all_15_error_codes_pinned
#print axioms uri_validate_into_sound
#print axioms uri_wrapper_propagation
#print axioms uri_cap_monotonicity
#print axioms uri_validate_into_reused_and_spans_universal
#print axioms uri_validate_into_nonzero_offset_witnesses
#print axioms uri_61bit_range_safety_universal
#print axioms uri_size_helpers_61bit_overflow_exact
#print axioms uri_pct_encode_canonical_exact
#print axioms uri_encode_origin_errors_exact
#print axioms uri_end_to_end_structural_validation
#print axioms uri_encode_origin_roundtrip_recovery

end UriCheckedProof
