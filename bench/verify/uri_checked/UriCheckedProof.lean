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
import UriCheckedExtracted

namespace UriCheckedProof
open AlienPrelude UriCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Shared Buffer, Meta, Flags & Scheme Bitmask Lemmas -/

private theorem u8Wrap_of_range {b : Int} (h0 : 0 ≤ b) (h1 : b ≤ 255) : aU8Wrap b = b := by
  unfold aU8Wrap; have : b % 256 = b := Int.emod_eq_of_lt h0 (by omega); omega

private theorem u8Len_nonneg (xs : List Int) : 0 ≤ aU8VecLenTyped xs := by
  unfold aU8VecLenTyped; exact Int.natCast_nonneg _

private theorem i64Len_nonneg (xs : List Int) : 0 ≤ aI64VecLenTyped xs := by
  unfold aI64VecLenTyped; exact Int.natCast_nonneg _

private theorem i64Len_set (xs : List Int) (i v : Int) :
    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by
  unfold aI64VecLenTyped aI64VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem i64Len_make (n v : Int) (hn : 0 ≤ n) :
    aI64VecLenTyped (aI64VecMakeTyped n v) = n := by
  unfold aI64VecLenTyped aI64VecMakeTyped
  simp only [show ¬ (n < 0) by omega, ↓reduceIte, List.length_replicate, Int.ofNat_eq_natCast]; omega

private theorem i64Ref_make (n v i : Int) (hn : 0 ≤ n) (hi0 : 0 ≤ i) (hi1 : i < n) :
    aI64VecRefTyped (aI64VecMakeTyped n v) i = v := by
  unfold aI64VecRefTyped aI64VecMakeTyped
  have hlt : i.toNat < n.toNat := by omega
  simp only [show ¬ (n < 0) by omega, show ¬ (i < 0) by omega, ↓reduceIte,
             List.getElem?_replicate, hlt, ↓reduceIte, Option.getD_some]

private theorem i64Ref_set_same (xs : List Int) (i v : Int) (hi0 : 0 ≤ i)
    (hi1 : i < aI64VecLenTyped xs) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) i = v := by
  rw [show aI64VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aI64VecRefTyped aI64VecSetTyped; have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]

private theorem i64Ref_set_ne (xs : List Int) (i j v : Int) (hi0 : 0 ≤ i) (hj0 : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) j = aI64VecRefTyped xs j := by
  unfold aI64VecRefTyped aI64VecSetTyped
  simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
             List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]

private theorem put_i64_len (m : List Int) (i v : Int) :
    aI64VecLenTyped (uri_checked_put_i64_typed m i v) = aI64VecLenTyped m := by
  unfold uri_checked_put_i64_typed; split
  · exact i64Len_set m i v
  · rfl

private theorem put_i64_eq (m : List Int) (i v : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped m) :
    uri_checked_put_i64_typed m i v = aI64VecSetTyped m i v := by
  unfold uri_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped m))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem put_i64_ref_same (m : List Int) (i v : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped m) :
    aI64VecRefTyped (uri_checked_put_i64_typed m i v) i = v := by
  rw [put_i64_eq m i v h0 h1]; exact i64Ref_set_same m i v h0 h1

private theorem put_i64_ref_ne (m : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (uri_checked_put_i64_typed m i v) j = aI64VecRefTyped m j := by
  unfold uri_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne m i j v (by omega) hj hne
  · rfl

private theorem get_u8_eq (xs : List Int) (i : Int) (h0 : 0 ≤ i) (h1 : i < aU8VecLenTyped xs) :
    uri_checked_get_u8_typed xs i = aU8VecRefTyped xs i := by
  unfold uri_checked_get_u8_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem check_span_iff (n pos k : Int) :
    uri_checked_check_span_typed n pos k = true ↔
      0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ k ∧ k ≤ n - pos := by
  unfold uri_checked_check_span_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  constructor <;> intro h <;> omega

private theorem meta_write_len (m : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 : Int) :
    aI64VecLenTyped (uri_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11) =
      aI64VecLenTyped m := by
  unfold uri_checked_meta_write_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_fail_len (m : List Int) (err : Int) :
    aI64VecLenTyped (uri_checked_meta_fail_typed m err) = aI64VecLenTyped m := by
  unfold uri_checked_meta_fail_typed; exact meta_write_len m err _ _ _ _ _ _ _ _ _ _ _

private theorem meta_write_slot0 (m : List Int) (hm : 12 ≤ aI64VecLenTyped m)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 : Int) :
    uri_checked_uri_meta_rc_typed
      (uri_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11) = s0 := by
  unfold uri_checked_uri_meta_rc_typed uri_checked_get_i64_typed
  rw [meta_write_len]
  simp only [show ¬ (aI64VecLenTyped m < 12) by omega,
             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped m))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  unfold uri_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped m < 12) by omega, ↓reduceDIte]
  rw [put_i64_ref_ne _ 11 0 _ (by omega) (by omega),
      put_i64_ref_ne _ 10 0 _ (by omega) (by omega),
      put_i64_ref_ne _ 9 0 _ (by omega) (by omega),
      put_i64_ref_ne _ 8 0 _ (by omega) (by omega),
      put_i64_ref_ne _ 7 0 _ (by omega) (by omega),
      put_i64_ref_ne _ 6 0 _ (by omega) (by omega),
      put_i64_ref_ne _ 5 0 _ (by omega) (by omega),
      put_i64_ref_ne _ 4 0 _ (by omega) (by omega),
      put_i64_ref_ne _ 3 0 _ (by omega) (by omega),
      put_i64_ref_ne _ 2 0 _ (by omega) (by omega),
      put_i64_ref_ne _ 1 0 _ (by omega) (by omega),
      put_i64_ref_same m 0 s0 (by omega) (by omega)]

private theorem meta_fail_rc (m : List Int) (hm : 12 ≤ aI64VecLenTyped m) (err : Int) :
    uri_checked_uri_meta_rc_typed (uri_checked_meta_fail_typed m err) = err := by
  unfold uri_checked_meta_fail_typed; exact meta_write_slot0 m hm err _ _ _ _ _ _ _ _ _ _ _

private theorem meta_new_len : aI64VecLenTyped uri_checked_uri_meta_new_typed = 12 := by
  unfold uri_checked_uri_meta_new_typed; exact i64Len_make 12 (-1) (by omega)

private theorem i64Len_dite {c : Prop} [Decidable c] {t : c → List Int} {e : ¬c → List Int} {n : Int}
    (ht : ∀ h, aI64VecLenTyped (t h) = n) (he : ∀ h, aI64VecLenTyped (e h) = n) :
    aI64VecLenTyped (dite c t e) = n := by
  by_cases h : c
  · simp only [h, ↓reduceDIte]; exact ht h
  · simp only [h, ↓reduceDIte]; exact he h

private theorem dite_or_true {c : Prop} [Decidable c] : (if _h : c then true else true) = true := by
  by_cases h : c <;> simp [h]

private theorem cond_valid_false (b1 b2 : Bool) (c : Int)
    (h1 : b1 = true) (h2 : b2 = true) (hc : 1 ≤ c) :
    (if _h : (!b1) = true then true else if _h : (!b2) = true then true else decide (c < 1)) = false := by
  rw [h1, h2]; simp only [Bool.not_true, Bool.false_eq_true, ↓reduceDIte, decide_eq_false_iff_not]; omega

private theorem cond_invalid_true (b1 : Bool) (c : Int) :
    (if _h : (!b1) = true then true else if _h : (!false) = true then true else decide (c < 1)) = true := by
  cases b1 <;> rfl

/-! ## Section 1b: Structural-Recursion Kernel Evaluators (100% Proved Equal to Extracted Loops) -/

private def eval_scan_stop_loop (buf : List Int) (i end_ cls : Int) : Nat → Int
  | 0 => i
  | k + 1 =>
    if i ≥ end_ then i
    else if uri_checked_uri_byte_in_class_p_typed cls (uri_checked_get_u8_typed buf i) then i
    else eval_scan_stop_loop buf (i + 1) end_ cls k

private theorem eval_scan_stop_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ cls : Int),
      uri_checked_scan_stop_loop_typed buf i end_ cls (↑k) (by omega) =
        eval_scan_stop_loop buf i end_ cls k := by
  induction k with
  | zero =>
    intro buf i end_ cls; unfold uri_checked_scan_stop_loop_typed eval_scan_stop_loop
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro buf i end_ cls; conv => lhs; unfold uri_checked_scan_stop_loop_typed
    unfold eval_scan_stop_loop
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases h2 : uri_checked_uri_byte_in_class_p_typed cls (uri_checked_get_u8_typed buf i) = true
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
      · simp only [h2, ↓reduceDIte, ↓reduceIte]; exact ih buf (i + 1) end_ cls

private theorem eval_scan_stop_loop_eq (buf : List Int) (i end_ cls rem : Int) (h : rem ≥ 0) :
    uri_checked_scan_stop_loop_typed buf i end_ cls rem h =
      eval_scan_stop_loop buf i end_ cls rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_scan_stop_loop_eq_nat k buf i end_ cls

private def eval_scan_illegal_loop (buf : List Int) (i end_ : Int) : Nat → Int
  | 0 => 0
  | k + 1 =>
    if i ≥ end_ then 0
    else if uri_checked_uri_illegal_byte_p_typed (uri_checked_get_u8_typed buf i) then -3
    else eval_scan_illegal_loop buf (i + 1) end_ k

private theorem eval_scan_illegal_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ : Int),
      uri_checked_scan_illegal_loop_typed buf i end_ (↑k) (by omega) =
        eval_scan_illegal_loop buf i end_ k := by
  induction k with
  | zero =>
    intro buf i end_; unfold uri_checked_scan_illegal_loop_typed eval_scan_illegal_loop
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro buf i end_; conv => lhs; unfold uri_checked_scan_illegal_loop_typed
    unfold eval_scan_illegal_loop
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases h2 : uri_checked_uri_illegal_byte_p_typed (uri_checked_get_u8_typed buf i) = true
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
      · simp only [h2, ↓reduceDIte, ↓reduceIte]; exact ih buf (i + 1) end_

private theorem eval_scan_illegal_loop_eq (buf : List Int) (i end_ rem : Int) (h : rem ≥ 0) :
    uri_checked_scan_illegal_loop_typed buf i end_ rem h =
      eval_scan_illegal_loop buf i end_ rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_scan_illegal_loop_eq_nat k buf i end_

private def eval_scan_illegal (buf : List Int) (pos end_ : Int) : Int :=
  if (decide (pos < 0) || decide (pos > end_)) = true then 0
  else eval_scan_illegal_loop buf pos end_ (end_ - pos).toNat

private theorem eval_scan_illegal_eq (buf : List Int) (pos end_ : Int) :
    uri_checked_scan_illegal_typed buf pos end_ = eval_scan_illegal buf pos end_ := by
  unfold uri_checked_scan_illegal_typed eval_scan_illegal
  by_cases h : (decide (pos < 0) || decide (pos > end_)) = true
  · simp only [h, ↓reduceDIte, ↓reduceIte]
  · simp only [h, ↓reduceDIte, ↓reduceIte]; exact eval_scan_illegal_loop_eq _ _ _ _ _

private def eval_find_colon (buf : List Int) (pos end_ : Int) : Int :=
  if (decide (pos < 0) || decide (pos > end_)) = true then -2
  else
    let j := eval_scan_stop_loop buf pos end_ 1 (end_ - pos).toNat
    if (if j < end_ then decide (uri_checked_get_u8_typed buf j = 58) else false) = true then j else -2

private theorem eval_find_colon_eq (buf : List Int) (pos end_ : Int) :
    uri_checked_find_colon_typed buf pos end_ = eval_find_colon buf pos end_ := by
  unfold uri_checked_find_colon_typed eval_find_colon
  by_cases h : (decide (pos < 0) || decide (pos > end_)) = true
  · simp only [h, ↓reduceDIte, ↓reduceIte]
  · simp only [h, ↓reduceDIte, ↓reduceIte, eval_scan_stop_loop_eq]
    simp only [dite_eq_ite]

private def eval_classify_scheme (buf : List Int) (pos end_ : Int) : Int :=
  if (if pos < 0 then true
      else if pos ≥ end_ then true
      else if end_ > aU8VecLenTyped buf then true
      else if (!uri_checked_ascii_alpha_p_typed (uri_checked_get_u8_typed buf pos)) = true then true
      else decide (eval_scan_stop_loop buf (pos + 1) end_ 1 (end_ - pos - 1).toNat < end_)) = true
  then -2
  else
    let n := end_ - pos
    let c0 := uri_checked_ascii_lower_typed (uri_checked_get_u8_typed buf pos)
    let c1 := uri_checked_ascii_lower_typed (uri_checked_get_u8_typed buf (pos + 1))
    let c2 := uri_checked_ascii_lower_typed (uri_checked_get_u8_typed buf (pos + 2))
    let c3 := uri_checked_ascii_lower_typed (uri_checked_get_u8_typed buf (pos + 3))
    if ((decide (n = 2) && decide (c0 = 119)) && decide (c1 = 115)) = true then 3
    else if (((decide (n = 3) && decide (c0 = 119)) && decide (c1 = 115)) && decide (c2 = 115)) = true then 4
    else if (((decide (n = 3) && decide (c0 = 102)) && decide (c1 = 116)) && decide (c2 = 112)) = true then 5
    else if ((((decide (n = 4) && decide (c0 = 104)) && decide (c1 = 116)) && decide (c2 = 116)) && decide (c3 = 112)) = true then 1
    else if ((((decide (n = 4) && decide (c0 = 100)) && decide (c1 = 97)) && decide (c2 = 116)) && decide (c3 = 97)) = true then -12
    else if ((((decide (n = 4) && decide (c0 = 102)) && decide (c1 = 105)) && decide (c2 = 108)) && decide (c3 = 101)) = true then -12
    else if (if n = 5 then if c0 = 104 then if c1 = 116 then if c2 = 116 then if c3 = 112 then decide (uri_checked_ascii_lower_typed (uri_checked_get_u8_typed buf (pos + 4)) = 115) else false else false else false else false else false) = true then 2
    else if (if n = 6 then if c0 = 103 then if c1 = 111 then if c2 = 112 then if c3 = 104 then if uri_checked_ascii_lower_typed (uri_checked_get_u8_typed buf (pos + 4)) = 101 then decide (uri_checked_ascii_lower_typed (uri_checked_get_u8_typed buf (pos + 5)) = 114) else false else false else false else false else false else false) = true then -12
    else if (if n = 8 then if c0 = 118 then if c1 = 98 then if c2 = 115 then if c3 = 99 then if uri_checked_ascii_lower_typed (uri_checked_get_u8_typed buf (pos + 4)) = 114 then if uri_checked_ascii_lower_typed (uri_checked_get_u8_typed buf (pos + 5)) = 105 then if uri_checked_ascii_lower_typed (uri_checked_get_u8_typed buf (pos + 6)) = 112 then decide (uri_checked_ascii_lower_typed (uri_checked_get_u8_typed buf (pos + 7)) = 116) else false else false else false else false else false else false else false else false) = true then -12
    else if (if n = 10 then if c0 = 106 then if c1 = 97 then if c2 = 118 then if c3 = 97 then if uri_checked_ascii_lower_typed (uri_checked_get_u8_typed buf (pos + 4)) = 115 then if uri_checked_ascii_lower_typed (uri_checked_get_u8_typed buf (pos + 5)) = 99 then if uri_checked_ascii_lower_typed (uri_checked_get_u8_typed buf (pos + 6)) = 114 then if uri_checked_ascii_lower_typed (uri_checked_get_u8_typed buf (pos + 7)) = 105 then if uri_checked_ascii_lower_typed (uri_checked_get_u8_typed buf (pos + 8)) = 112 then decide (uri_checked_ascii_lower_typed (uri_checked_get_u8_typed buf (pos + 9)) = 116) else false else false else false else false else false else false else false else false else false else false) = true then -12
    else 6

private theorem eval_classify_scheme_eq (buf : List Int) (pos end_ : Int) :
    uri_checked_classify_scheme_typed buf pos end_ = eval_classify_scheme buf pos end_ := by
  unfold uri_checked_classify_scheme_typed eval_classify_scheme
  simp only [eval_scan_stop_loop_eq, dite_eq_ite]

private def eval_ipv4_loop (buf : List Int) (i end_ octs dlen val : Int) : Nat → Bool
  | 0 => if i ≥ end_ then (decide (octs = 3) && decide (dlen ≥ 1) && decide (val ≤ 255)) else false
  | k + 1 =>
    if i ≥ end_ then (decide (octs = 3) && decide (dlen ≥ 1) && decide (val ≤ 255))
    else
      let st := uri_checked_ipv4_step_typed (uri_checked_get_u8_typed buf i) octs dlen val
      if st < 0 then false
      else eval_ipv4_loop buf (i + 1) end_ (Int.fdiv st 1024) (Int.fmod (Int.fdiv st 256) 4) (Int.fmod st 256) k

private theorem eval_ipv4_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ octs dlen val : Int),
      uri_checked_ipv4_loop_typed buf i end_ octs dlen val (↑k) (by omega) =
        eval_ipv4_loop buf i end_ octs dlen val k := by
  induction k with
  | zero =>
    intro buf i end_ octs dlen val; unfold uri_checked_ipv4_loop_typed eval_ipv4_loop
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro buf i end_ octs dlen val; conv => lhs; unfold uri_checked_ipv4_loop_typed
    unfold eval_ipv4_loop
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases h2 : uri_checked_ipv4_step_typed (uri_checked_get_u8_typed buf i) octs dlen val < 0
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
      · simp only [h2, ↓reduceDIte, ↓reduceIte]; exact ih buf (i + 1) end_ _ _ _

private theorem eval_ipv4_loop_eq (buf : List Int) (i end_ octs dlen val rem : Int) (h : rem ≥ 0) :
    uri_checked_ipv4_loop_typed buf i end_ octs dlen val rem h =
      eval_ipv4_loop buf i end_ octs dlen val rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_ipv4_loop_eq_nat k buf i end_ octs dlen val

private def eval_ipv4_valid (buf : List Int) (pos end_ : Int) : Bool :=
  if (((((decide (pos < 0) || decide (end_ < 0)) || decide (pos > end_)) ||
        decide (end_ > aU8VecLenTyped buf)) || decide (end_ - pos < 7)) || decide (end_ - pos > 15)) = true
  then false
  else eval_ipv4_loop buf pos end_ 0 0 0 (end_ - pos).toNat

private theorem eval_ipv4_valid_eq (buf : List Int) (pos end_ : Int) :
    uri_checked_uri_ipv4_valid_p_typed buf pos end_ = eval_ipv4_valid buf pos end_ := by
  unfold uri_checked_uri_ipv4_valid_p_typed eval_ipv4_valid
  by_cases h : (((((decide (pos < 0) || decide (end_ < 0)) || decide (pos > end_)) ||
        decide (end_ > aU8VecLenTyped buf)) || decide (end_ - pos < 7)) || decide (end_ - pos > 15)) = true
  · simp only [h, ↓reduceDIte, ↓reduceIte]
  · simp only [h, ↓reduceDIte, ↓reduceIte]; exact eval_ipv4_loop_eq _ _ _ _ _ _ _ _

private def eval_ipv6_step (buf : List Int) (base i end_ groups : Int) (has_dc : Bool) : Int :=
  if (decide (i ≥ end_) || decide (groups ≥ 8)) = true then -1
  else
    let j := eval_scan_stop_loop buf i end_ 2 (end_ - i).toNat
    let hlen := j - i
    if (if j < end_ then decide (uri_checked_get_u8_typed buf j = 46) else false) = true then
      if (eval_ipv4_valid buf i end_ && (if has_dc = true then decide (groups + 2 < 8) else decide (groups + 2 = 8))) = true
      then -2 else -1
    else if (decide (hlen < 1) || decide (hlen > 4)) = true then -1
    else
      let ng := groups + 1
      if j ≥ end_ then (if (if has_dc = true then decide (ng < 8) else decide (ng = 8)) = true then -2 else -1)
      else if (!decide (uri_checked_get_u8_typed buf j = 58)) = true then -1
      else if j + 1 ≥ end_ then -1
      else if uri_checked_get_u8_typed buf (j + 1) = 58 then
        if has_dc = true then -1
        else if j + 2 ≥ end_ then (if ng < 8 then -2 else -1)
        else if uri_checked_get_u8_typed buf (j + 2) = 58 then -1
        else (j + 2 - base) * 32 + (ng * 2 + 1)
      else (j + 1 - base) * 32 + (ng * 2 + (if has_dc = true then 1 else 0))

private theorem eval_ipv6_step_eq (buf : List Int) (base i end_ groups : Int) (has_dc : Bool) :
    uri_checked_ipv6_step_typed buf base i end_ groups has_dc = eval_ipv6_step buf base i end_ groups has_dc := by
  unfold uri_checked_ipv6_step_typed eval_ipv6_step
  by_cases h : (decide (i ≥ end_) || decide (groups ≥ 8)) = true
  · simp only [h, ↓reduceDIte, ↓reduceIte]
  · simp only [h, ↓reduceDIte, ↓reduceIte, eval_scan_stop_loop_eq, eval_ipv4_valid_eq, dite_eq_ite]

private def eval_ipv6_loop (buf : List Int) (base i end_ groups : Int) (has_dc : Bool) : Nat → Bool
  | 0 => if i ≥ end_ then (if has_dc = true then decide (groups < 8) else decide (groups = 8)) else false
  | k + 1 =>
    if i ≥ end_ then (if has_dc = true then decide (groups < 8) else decide (groups = 8))
    else
      let st := eval_ipv6_step buf base i end_ groups has_dc
      if st = -2 then true
      else if st < 0 then false
      else eval_ipv6_loop buf base (base + Int.fdiv st 32) end_ (Int.fmod (Int.fdiv st 2) 16) (decide (Int.fmod st 2 = 1)) k

private theorem eval_ipv6_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (base i end_ groups : Int) (has_dc : Bool),
      uri_checked_ipv6_loop_typed buf base i end_ groups has_dc (↑k) (by omega) =
        eval_ipv6_loop buf base i end_ groups has_dc k := by
  induction k with
  | zero =>
    intro buf base i end_ groups has_dc; unfold uri_checked_ipv6_loop_typed eval_ipv6_loop
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte, dite_eq_ite]
  | succ m ih =>
    intro buf base i end_ groups has_dc; conv => lhs; unfold uri_checked_ipv6_loop_typed
    unfold eval_ipv6_loop
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte, dite_eq_ite]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega, eval_ipv6_step_eq]
      by_cases h2 : eval_ipv6_step buf base i end_ groups has_dc = -2
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
      · by_cases h3 : eval_ipv6_step buf base i end_ groups has_dc < 0
        · simp only [h2, h3, ↓reduceDIte, ↓reduceIte]
        · simp only [h2, h3, ↓reduceDIte, ↓reduceIte]; exact ih buf base _ end_ _ _

private theorem eval_ipv6_loop_eq (buf : List Int) (base i end_ groups : Int) (has_dc : Bool) (rem : Int) (h : rem ≥ 0) :
    uri_checked_ipv6_loop_typed buf base i end_ groups has_dc rem h =
      eval_ipv6_loop buf base i end_ groups has_dc rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_ipv6_loop_eq_nat k buf base i end_ groups has_dc

private def eval_ipv6_valid (buf : List Int) (pos end_ : Int) : Bool :=
  if ((((decide (pos < 0) || decide (end_ < 0)) || decide (pos ≥ end_)) ||
       decide (end_ > aU8VecLenTyped buf)) || decide (end_ - pos > 45)) = true then false
  else if uri_checked_get_u8_typed buf pos = 58 then
    if (if pos + 1 ≥ end_ then true else !decide (uri_checked_get_u8_typed buf (pos + 1) = 58)) = true then false
    else if pos + 2 = end_ then true
    else if uri_checked_get_u8_typed buf (pos + 2) = 58 then false
    else eval_ipv6_loop buf pos (pos + 2) end_ 0 true 9
  else eval_ipv6_loop buf pos pos end_ 0 false 9

private theorem eval_ipv6_valid_eq (buf : List Int) (pos end_ : Int) :
    uri_checked_uri_ipv6_valid_p_typed buf pos end_ = eval_ipv6_valid buf pos end_ := by
  unfold uri_checked_uri_ipv6_valid_p_typed eval_ipv6_valid
  simp only [eval_ipv6_loop_eq, dite_eq_ite]; rfl

private def eval_ldh_loop (buf : List Int) (i end_ llen : Int) (lh ad : Bool) : Nat → Bool
  | 0 => if i ≥ end_ then (((decide (llen ≥ 1) && decide (llen ≤ 63)) && (!lh)) && (!ad)) else false
  | k + 1 =>
    if i ≥ end_ then (((decide (llen ≥ 1) && decide (llen ≤ 63)) && (!lh)) && (!ad))
    else
      let st := uri_checked_ldh_step_typed (uri_checked_get_u8_typed buf i) i end_ llen lh ad
      if st < 0 then false
      else eval_ldh_loop buf (i + 1) end_ (Int.fdiv st 4) (decide (Int.fmod (Int.fdiv st 2) 2 = 1)) (decide (Int.fmod st 2 = 1)) k

private theorem eval_ldh_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ llen : Int) (lh ad : Bool),
      uri_checked_ldh_loop_typed buf i end_ llen lh ad (↑k) (by omega) =
        eval_ldh_loop buf i end_ llen lh ad k := by
  induction k with
  | zero =>
    intro buf i end_ llen lh ad; unfold uri_checked_ldh_loop_typed eval_ldh_loop
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro buf i end_ llen lh ad; conv => lhs; unfold uri_checked_ldh_loop_typed
    unfold eval_ldh_loop
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases h2 : uri_checked_ldh_step_typed (uri_checked_get_u8_typed buf i) i end_ llen lh ad < 0
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
      · simp only [h2, ↓reduceDIte, ↓reduceIte]; exact ih buf (i + 1) end_ _ _ _

private theorem eval_ldh_loop_eq (buf : List Int) (i end_ llen : Int) (lh ad : Bool) (rem : Int) (h : rem ≥ 0) :
    uri_checked_ldh_loop_typed buf i end_ llen lh ad rem h =
      eval_ldh_loop buf i end_ llen lh ad rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_ldh_loop_eq_nat k buf i end_ llen lh ad

private def eval_ldh_valid (buf : List Int) (pos end_ : Int) : Bool :=
  if ((((decide (pos < 0) || decide (end_ < 0)) || decide (pos ≥ end_)) ||
       decide (end_ > aU8VecLenTyped buf)) || decide (end_ - pos > 253)) = true then false
  else eval_ldh_loop buf pos end_ 0 false true (end_ - pos).toNat

private theorem eval_ldh_valid_eq (buf : List Int) (pos end_ : Int) :
    uri_checked_uri_hostname_ldh_valid_p_typed buf pos end_ = eval_ldh_valid buf pos end_ := by
  unfold uri_checked_uri_hostname_ldh_valid_p_typed eval_ldh_valid
  by_cases h : ((((decide (pos < 0) || decide (end_ < 0)) || decide (pos ≥ end_)) ||
       decide (end_ > aU8VecLenTyped buf)) || decide (end_ - pos > 253)) = true
  · simp only [h, ↓reduceDIte, ↓reduceIte]
  · simp only [h, ↓reduceDIte, ↓reduceIte]; exact eval_ldh_loop_eq _ _ _ _ _ _ _ _

private def eval_pct_class_loop (buf : List Int) (i end_ cls flags err : Int) : Nat → Int
  | 0 => 0
  | k + 1 =>
    if i ≥ end_ then 0
    else
      let b := uri_checked_get_u8_typed buf i
      if b = 37 then
        let pr := uri_checked_uri_validate_pct_typed buf i end_ flags
        if pr < 0 then pr else eval_pct_class_loop buf (i + 3) end_ cls flags err k
      else if uri_checked_uri_byte_in_class_p_typed cls b then
        eval_pct_class_loop buf (i + 1) end_ cls flags err k
      else err

private theorem eval_pct_class_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ cls flags err : Int),
      uri_checked_validate_pct_class_loop_typed buf i end_ cls flags err (↑k) (by omega) =
        eval_pct_class_loop buf i end_ cls flags err k := by
  induction k with
  | zero =>
    intro buf i end_ cls flags err; unfold uri_checked_validate_pct_class_loop_typed eval_pct_class_loop
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro buf i end_ cls flags err; conv => lhs; unfold uri_checked_validate_pct_class_loop_typed
    unfold eval_pct_class_loop
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases h2 : uri_checked_get_u8_typed buf i = 37
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
        by_cases h3 : uri_checked_uri_validate_pct_typed buf i end_ flags < 0
        · simp only [h3, ↓reduceDIte, ↓reduceIte]
        · simp only [h3, ↓reduceDIte, ↓reduceIte]; exact ih buf (i + 3) end_ cls flags err
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
        by_cases h4 : uri_checked_uri_byte_in_class_p_typed cls (uri_checked_get_u8_typed buf i) = true
        · simp only [h4, ↓reduceDIte, ↓reduceIte]; exact ih buf (i + 1) end_ cls flags err
        · simp only [h4, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]

private theorem eval_pct_class_loop_eq (buf : List Int) (i end_ cls flags err rem : Int) (h : rem ≥ 0) :
    uri_checked_validate_pct_class_loop_typed buf i end_ cls flags err rem h =
      eval_pct_class_loop buf i end_ cls flags err rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_pct_class_loop_eq_nat k buf i end_ cls flags err

private def eval_find_byte_loop (buf : List Int) (i end_ ch : Int) : Nat → Int
  | 0 => -1
  | k + 1 =>
    if i ≥ end_ then -1
    else if uri_checked_get_u8_typed buf i = ch then i
    else eval_find_byte_loop buf (i + 1) end_ ch k

private theorem eval_find_byte_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ ch : Int),
      uri_checked_find_byte_loop_typed buf i end_ ch (↑k) (by omega) =
        eval_find_byte_loop buf i end_ ch k := by
  induction k with
  | zero =>
    intro buf i end_ ch; unfold uri_checked_find_byte_loop_typed eval_find_byte_loop
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro buf i end_ ch; conv => lhs; unfold uri_checked_find_byte_loop_typed
    unfold eval_find_byte_loop
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases h2 : uri_checked_get_u8_typed buf i = ch
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
      · simp only [h2, ↓reduceDIte, ↓reduceIte]; exact ih buf (i + 1) end_ ch

private theorem eval_find_byte_loop_eq (buf : List Int) (i end_ ch rem : Int) (h : rem ≥ 0) :
    uri_checked_find_byte_loop_typed buf i end_ ch rem h =
      eval_find_byte_loop buf i end_ ch rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_find_byte_loop_eq_nat k buf i end_ ch

private def eval_find_byte (buf : List Int) (pos end_ ch : Int) : Int :=
  if (decide (pos < 0) || decide (pos > end_)) = true then -1
  else eval_find_byte_loop buf pos end_ ch (end_ - pos).toNat

private theorem eval_find_byte_eq (buf : List Int) (pos end_ ch : Int) :
    uri_checked_find_byte_typed buf pos end_ ch = eval_find_byte buf pos end_ ch := by
  unfold uri_checked_find_byte_typed eval_find_byte
  by_cases h : (decide (pos < 0) || decide (pos > end_)) = true
  · simp only [h, ↓reduceDIte, ↓reduceIte]
  · simp only [h, ↓reduceDIte, ↓reduceIte]; exact eval_find_byte_loop_eq _ _ _ _ _ _

private def eval_last_label_start_loop (buf : List Int) (i end_ ls : Int) : Nat → Int
  | 0 => ls
  | k + 1 =>
    if i ≥ end_ then ls
    else if uri_checked_get_u8_typed buf i = 46 then eval_last_label_start_loop buf (i + 1) end_ (i + 1) k
    else eval_last_label_start_loop buf (i + 1) end_ ls k

private theorem eval_last_label_start_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ ls : Int),
      uri_checked_last_label_start_loop_typed buf i end_ ls (↑k) (by omega) =
        eval_last_label_start_loop buf i end_ ls k := by
  induction k with
  | zero =>
    intro buf i end_ ls; unfold uri_checked_last_label_start_loop_typed eval_last_label_start_loop
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro buf i end_ ls; conv => lhs; unfold uri_checked_last_label_start_loop_typed
    unfold eval_last_label_start_loop
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases h2 : uri_checked_get_u8_typed buf i = 46
      · simp only [h2, ↓reduceDIte, ↓reduceIte]; exact ih buf (i + 1) end_ (i + 1)
      · simp only [h2, ↓reduceDIte, ↓reduceIte]; exact ih buf (i + 1) end_ ls

private theorem eval_last_label_start_loop_eq (buf : List Int) (i end_ ls rem : Int) (h : rem ≥ 0) :
    uri_checked_last_label_start_loop_typed buf i end_ ls rem h =
      eval_last_label_start_loop buf i end_ ls rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_last_label_start_loop_eq_nat k buf i end_ ls

private def eval_label_is_numeric (buf : List Int) (ls le : Int) : Bool :=
  if ((decide (ls < 0) || decide (ls ≥ le)) || decide (le > aU8VecLenTyped buf)) = true then false
  else if eval_scan_stop_loop buf ls le 12 (le - ls).toNat = le then true
  else if (if le - ls ≥ 2 then
             if uri_checked_get_u8_typed buf ls = 48 then
               let b1 := uri_checked_get_u8_typed buf (ls + 1)
               if (decide (b1 = 120) || decide (b1 = 88)) = true then
                 decide (eval_scan_stop_loop buf (ls + 2) le 2 (le - ls - 2).toNat = le)
               else false
             else false
           else false) = true then true
  else false

private theorem eval_label_is_numeric_eq (buf : List Int) (ls le : Int) :
    uri_checked_label_is_numeric_p_typed buf ls le = eval_label_is_numeric buf ls le := by
  unfold uri_checked_label_is_numeric_p_typed eval_label_is_numeric
  simp only [eval_scan_stop_loop_eq, dite_eq_ite]

private def eval_host_last_label_numeric (buf : List Int) (hs he : Int) : Bool :=
  if ((decide (hs < 0) || decide (hs ≥ he)) || decide (he > aU8VecLenTyped buf)) = true then false
  else
    let eff := if uri_checked_get_u8_typed buf (he - 1) = 46 then he - 1 else he
    let ls := if hs < eff then eval_last_label_start_loop buf hs eff hs (eff - hs).toNat else eff
    eval_label_is_numeric buf ls eff

private theorem eval_host_last_label_numeric_eq (buf : List Int) (hs he : Int) :
    uri_checked_host_last_label_numeric_p_typed buf hs he = eval_host_last_label_numeric buf hs he := by
  unfold uri_checked_host_last_label_numeric_p_typed eval_host_last_label_numeric
  simp only [eval_last_label_start_loop_eq, eval_label_is_numeric_eq, dite_eq_ite]

private def eval_validate_host (buf : List Int) (hs he sid flags : Int) : Int :=
  if ((decide (hs < 0) || decide (he < hs)) || decide (he > aU8VecLenTyped buf)) = true then -8
  else if (if hs < he then decide (uri_checked_get_u8_typed buf hs = 91) else false) = true then
    if (if he - hs > 2 then if uri_checked_get_u8_typed buf (he - 1) = 93 then eval_ipv6_valid buf (hs + 1) (he - 1) else false else false) = true then 3 else -7
  else if eval_scan_stop_loop buf hs he 4 (he - hs).toNat < he then -7
  else if hs = he then (if (if sid ≤ 5 then true else uri_checked_flag_set_p_typed flags 2) = true then -8 else 1)
  else if eval_ipv4_valid buf hs he = true then 2
  else if eval_scan_stop_loop buf hs he 3 (he - hs).toNat = he then -8
  else if eval_host_last_label_numeric buf hs he = true then -8
  else if eval_find_byte buf hs he 37 ≥ 0 then -8
  else if uri_checked_flag_set_p_typed flags 2 = true then (if eval_ldh_valid buf hs he = true then 1 else -8)
  else
    let rc := eval_pct_class_loop buf hs he 7 flags (-8) (he - hs).toNat
    if rc < 0 then rc else 1

private theorem eval_validate_host_eq (buf : List Int) (hs he sid flags : Int) :
    uri_checked_validate_host_typed buf hs he sid flags = eval_validate_host buf hs he sid flags := by
  unfold uri_checked_validate_host_typed eval_validate_host
  simp only [eval_ipv6_valid_eq, eval_scan_stop_loop_eq, eval_ipv4_valid_eq,
             eval_host_last_label_numeric_eq, eval_find_byte_eq, eval_ldh_valid_eq,
             eval_pct_class_loop_eq, dite_eq_ite]

private def eval_parse_port_loop (buf : List Int) (i end_ acc : Int) : Nat → Int
  | 0 => if (decide (acc ≥ 1) && decide (acc ≤ 65535)) = true then acc else -9
  | k + 1 =>
    if i ≥ end_ then (if (decide (acc ≥ 1) && decide (acc ≤ 65535)) = true then acc else -9)
    else
      let b := uri_checked_get_u8_typed buf i
      if uri_checked_ascii_digit_p_typed b then eval_parse_port_loop buf (i + 1) end_ (acc * 10 + (b - 48)) k
      else -9

private theorem eval_parse_port_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ acc : Int),
      uri_checked_parse_port_loop_typed buf i end_ acc (↑k) (by omega) =
        eval_parse_port_loop buf i end_ acc k := by
  induction k with
  | zero =>
    intro buf i end_ acc; unfold uri_checked_parse_port_loop_typed eval_parse_port_loop
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte, dite_eq_ite]
  | succ m ih =>
    intro buf i end_ acc; conv => lhs; unfold uri_checked_parse_port_loop_typed
    unfold eval_parse_port_loop
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte, dite_eq_ite]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases h2 : uri_checked_ascii_digit_p_typed (uri_checked_get_u8_typed buf i) = true
      · simp only [h2, ↓reduceDIte, ↓reduceIte]; exact ih buf (i + 1) end_ _
      · simp only [h2, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]

private theorem eval_parse_port_loop_eq (buf : List Int) (i end_ acc rem : Int) (h : rem ≥ 0) :
    uri_checked_parse_port_loop_typed buf i end_ acc rem h =
      eval_parse_port_loop buf i end_ acc rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_parse_port_loop_eq_nat k buf i end_ acc

private def eval_validate_port (buf : List Int) (pos end_ : Int) : Int :=
  if (if pos < 0 then true else if pos ≥ end_ then true else if end_ > aU8VecLenTyped buf then true
      else if end_ - pos > 5 then true else decide (uri_checked_get_u8_typed buf pos = 48)) = true
  then -9
  else eval_parse_port_loop buf pos end_ 0 (end_ - pos).toNat

private theorem eval_validate_port_eq (buf : List Int) (pos end_ : Int) :
    uri_checked_validate_port_typed buf pos end_ = eval_validate_port buf pos end_ := by
  unfold uri_checked_validate_port_typed eval_validate_port
  simp only [eval_parse_port_loop_eq, dite_eq_ite]

private def eval_scan_path_seg (buf : List Int) (i end_ flags : Int) (had5 : Bool) : Nat → Int
  | 0 => 2 * i + (if had5 = true then 1 else 0)
  | k + 1 =>
    if i ≥ end_ then 2 * i + (if had5 = true then 1 else 0)
    else
      let b := uri_checked_get_u8_typed buf i
      if b = 47 then 2 * i + (if had5 = true then 1 else 0)
      else if b = 37 then
        let pr := uri_checked_uri_validate_pct_typed buf i end_ flags
        if pr = -4 then -4 else eval_scan_path_seg buf (i + 3) end_ flags (had5 || decide (pr < 0)) k
      else if uri_checked_uri_byte_in_class_p_typed 9 b then eval_scan_path_seg buf (i + 1) end_ flags had5 k
      else -10

private theorem eval_scan_path_seg_eq_nat (k : Nat) :
    ∀ (buf : List Int) (i end_ flags : Int) (had5 : Bool),
      uri_checked_scan_path_seg_typed buf i end_ flags had5 (↑k) (by omega) =
        eval_scan_path_seg buf i end_ flags had5 k := by
  induction k with
  | zero =>
    intro buf i end_ flags had5; unfold uri_checked_scan_path_seg_typed eval_scan_path_seg
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte, dite_eq_ite]
  | succ m ih =>
    intro buf i end_ flags had5; conv => lhs; unfold uri_checked_scan_path_seg_typed
    unfold eval_scan_path_seg
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte, dite_eq_ite]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases h2 : uri_checked_get_u8_typed buf i = 47
      · simp only [h2, ↓reduceDIte, ↓reduceIte, dite_eq_ite]
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
        by_cases h3 : uri_checked_get_u8_typed buf i = 37
        · simp only [h3, ↓reduceDIte, ↓reduceIte]
          by_cases h4 : uri_checked_uri_validate_pct_typed buf i end_ flags = -4
          · simp only [h4, ↓reduceDIte, ↓reduceIte]
          · simp only [h4, ↓reduceDIte, ↓reduceIte]; exact ih buf (i + 3) end_ flags _
        · simp only [h3, ↓reduceDIte, ↓reduceIte]
          by_cases h5 : uri_checked_uri_byte_in_class_p_typed 9 (uri_checked_get_u8_typed buf i) = true
          · simp only [h5, ↓reduceDIte, ↓reduceIte]; exact ih buf (i + 1) end_ flags had5
          · simp only [h5, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]

private theorem eval_scan_path_seg_eq (buf : List Int) (i end_ flags : Int) (had5 : Bool) (rem : Int) (h : rem ≥ 0) :
    uri_checked_scan_path_seg_typed buf i end_ flags had5 rem h =
      eval_scan_path_seg buf i end_ flags had5 rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_scan_path_seg_eq_nat k buf i end_ flags had5

private def eval_validate_path_step (buf : List Int) (s end_ flags : Int) : Int :=
  if s ≥ end_ then 0
  else
    let res := eval_scan_path_seg buf s end_ flags false (end_ - s).toNat
    if res < 0 then res
    else
      let se := Int.fdiv res 2
      let had5 := decide (Int.fmod res 2 = 1)
      if (if uri_checked_flag_set_p_typed flags 8 = true then uri_checked_path_seg_dot_p_typed buf s se else false) = true then -10
      else if had5 = true then -5
      else if se ≥ end_ then 0
      else if (if uri_checked_flag_set_p_typed flags 8 = true then (if se + 1 < end_ then decide (uri_checked_get_u8_typed buf (se + 1) = 47) else false) else false) = true then -10
      else se + 1

private theorem eval_validate_path_step_eq (buf : List Int) (s end_ flags : Int) :
    uri_checked_validate_path_step_typed buf s end_ flags = eval_validate_path_step buf s end_ flags := by
  unfold uri_checked_validate_path_step_typed eval_validate_path_step
  by_cases h : s ≥ end_
  · simp only [h, ↓reduceDIte, ↓reduceIte]
  · simp only [h, ↓reduceDIte, ↓reduceIte, eval_scan_path_seg_eq, dite_eq_ite]

private def eval_validate_path_loop (buf : List Int) (s end_ flags : Int) : Nat → Int
  | 0 => 0
  | k + 1 =>
    if s ≥ end_ then 0
    else
      let st := eval_validate_path_step buf s end_ flags
      if st ≤ 0 then st else eval_validate_path_loop buf st end_ flags k

private theorem eval_validate_path_loop_eq_nat (k : Nat) :
    ∀ (buf : List Int) (s end_ flags : Int),
      uri_checked_validate_path_loop_typed buf s end_ flags (↑k) (by omega) =
        eval_validate_path_loop buf s end_ flags k := by
  induction k with
  | zero =>
    intro buf s end_ flags; unfold uri_checked_validate_path_loop_typed eval_validate_path_loop
    by_cases h : s ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro buf s end_ flags; conv => lhs; unfold uri_checked_validate_path_loop_typed
    unfold eval_validate_path_loop
    by_cases h1 : s ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega, eval_validate_path_step_eq]
      by_cases h2 : eval_validate_path_step buf s end_ flags ≤ 0
      · simp only [h2, ↓reduceDIte, ↓reduceIte]
      · simp only [h2, ↓reduceDIte, ↓reduceIte]; exact ih buf _ end_ flags

private theorem eval_validate_path_loop_eq (buf : List Int) (s end_ flags rem : Int) (h : rem ≥ 0) :
    uri_checked_validate_path_loop_typed buf s end_ flags rem h =
      eval_validate_path_loop buf s end_ flags rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_validate_path_loop_eq_nat k buf s end_ flags

private def eval_validate_path (buf : List Int) (pos end_ flags : Int) : Int :=
  if (decide (pos < 0) || decide (pos > end_)) = true then 0
  else eval_validate_path_loop buf pos end_ flags (end_ - pos + 1).toNat

private theorem eval_validate_path_eq (buf : List Int) (pos end_ flags : Int) :
    uri_checked_validate_path_typed buf pos end_ flags = eval_validate_path buf pos end_ flags := by
  unfold uri_checked_validate_path_typed eval_validate_path
  by_cases h : (decide (pos < 0) || decide (pos > end_)) = true
  · simp only [h, ↓reduceDIte, ↓reduceIte]
  · simp only [h, ↓reduceDIte, ↓reduceIte]; exact eval_validate_path_loop_eq _ _ _ _ _ _

private def eval_validate_qf (buf : List Int) (pos end_ flags : Int) : Int :=
  if (decide (pos < 0) || decide (pos > end_)) = true then 0
  else eval_pct_class_loop buf pos end_ 10 flags (-11) (end_ - pos).toNat

private theorem eval_validate_qf_eq (buf : List Int) (pos end_ flags : Int) :
    uri_checked_validate_qf_typed buf pos end_ flags = eval_validate_qf buf pos end_ flags := by
  unfold uri_checked_validate_qf_typed eval_validate_qf
  by_cases h : (decide (pos < 0) || decide (pos > end_)) = true
  · simp only [h, ↓reduceDIte, ↓reduceIte]
  · simp only [h, ↓reduceDIte, ↓reduceIte]; exact eval_pct_class_loop_eq _ _ _ _ _ _ _ _

private def eval_validate_tail_into (buf : List Int) (sid colon hs he hk pt ps ed flags : Int) (m : List Int) : List Int :=
  let pe := if (decide (ps < 0) || decide (ps > ed)) = true then ed else eval_scan_stop_loop buf ps ed 6 (ed - ps).toNat
  let prc := eval_validate_path buf ps pe flags
  if prc < 0 then uri_checked_meta_fail_typed m prc
  else
    let has_q := if pe < ed then decide (uri_checked_get_u8_typed buf pe = 63) else false
    let qs := if has_q = true then pe + 1 else -1
    let qe := if has_q = true then (let hf := eval_find_byte buf qs ed 35; if hf ≥ 0 then hf else ed) else -1
    let qrc := if has_q = true then eval_validate_qf buf qs qe flags else 0
    if qrc < 0 then uri_checked_meta_fail_typed m qrc
    else
      let next := if has_q = true then qe else pe
      let has_f := if next < ed then decide (uri_checked_get_u8_typed buf next = 35) else false
      if (if has_f = true then uri_checked_flag_set_p_typed flags 16 else false) = true then uri_checked_meta_fail_typed m (-14)
      else if has_f = true then
        let fs := next + 1
        let frc := eval_validate_qf buf fs ed flags
        if frc < 0 then uri_checked_meta_fail_typed m frc
        else uri_checked_meta_write_typed m sid colon hs he hk pt ps pe qs qe fs ed
      else uri_checked_meta_write_typed m sid colon hs he hk pt ps pe qs qe (-1) (-1)

private theorem eval_validate_tail_into_eq (buf : List Int) (sid colon hs he hk pt ps ed flags : Int) (m : List Int) :
    uri_checked_validate_tail_into_typed buf sid colon hs he hk pt ps ed flags m =
      eval_validate_tail_into buf sid colon hs he hk pt ps ed flags m := by
  unfold uri_checked_validate_tail_into_typed eval_validate_tail_into uri_checked_find_path_typed
  simp -zeta -zetaDelta only [eval_scan_stop_loop_eq, eval_validate_path_eq, eval_find_byte_eq, eval_validate_qf_eq, dite_eq_ite]

private def eval_validate_authority_into (buf : List Int) (sid colon as_ ed flags : Int) (m : List Int) : List Int :=
  let ae := if (decide (as_ < 0) || decide (as_ > ed)) = true then ed else eval_scan_stop_loop buf as_ ed 5 (ed - as_).toNat
  let atp := eval_find_byte buf as_ ae 64
  if (if atp ≥ 0 then uri_checked_flag_set_p_typed flags 1 else false) = true then uri_checked_meta_fail_typed m (-6)
  else if (if atp ≥ 0 then decide (eval_find_byte buf (atp + 1) ae 64 ≥ 0) else false) = true then uri_checked_meta_fail_typed m (-6)
  else
    let urc := if atp ≥ 0 then (if (decide (as_ < 0) || decide (as_ > atp)) = true then 0 else eval_pct_class_loop buf as_ atp 8 flags (-6) (atp - as_).toNat) else 0
    if urc < 0 then uri_checked_meta_fail_typed m urc
    else
      let hps := if atp ≥ 0 then atp + 1 else as_
      if (if hps < ae then decide (uri_checked_get_u8_typed buf hps = 91) else false) = true then
        let cb := eval_find_byte buf (hps + 1) ae 93
        if cb < 0 then uri_checked_meta_fail_typed m (-7)
        else if (!eval_ipv6_valid buf (hps + 1) cb) = true then uri_checked_meta_fail_typed m (-7)
        else if cb + 1 = ae then eval_validate_tail_into buf sid colon hps (cb + 1) 3 (-1) ae ed flags m
        else if uri_checked_get_u8_typed buf (cb + 1) = 58 then
          let pv := eval_validate_port buf (cb + 2) ae
          if pv < 0 then uri_checked_meta_fail_typed m pv
          else eval_validate_tail_into buf sid colon hps (cb + 1) 3 pv ae ed flags m
        else uri_checked_meta_fail_typed m (-7)
      else
        let cp := eval_find_byte buf hps ae 58
        let he := if cp ≥ 0 then cp else ae
        let hk := eval_validate_host buf hps he sid flags
        if hk < 0 then uri_checked_meta_fail_typed m hk
        else if cp ≥ 0 then
          let pv := eval_validate_port buf (cp + 1) ae
          if pv < 0 then uri_checked_meta_fail_typed m pv
          else eval_validate_tail_into buf sid colon hps he hk pv ae ed flags m
        else eval_validate_tail_into buf sid colon hps he hk (-1) ae ed flags m

private theorem eval_validate_authority_into_eq (buf : List Int) (sid colon as_ ed flags : Int) (m : List Int) :
    uri_checked_validate_authority_into_typed buf sid colon as_ ed flags m =
      eval_validate_authority_into buf sid colon as_ ed flags m := by
  unfold uri_checked_validate_authority_into_typed eval_validate_authority_into
    uri_checked_find_auth_typed uri_checked_validate_userinfo_typed
  simp -zeta -zetaDelta only [eval_scan_stop_loop_eq, eval_find_byte_eq, eval_pct_class_loop_eq,
             eval_ipv6_valid_eq, eval_validate_port_eq, eval_validate_host_eq,
             eval_validate_tail_into_eq, dite_eq_ite]
  extract_lets ae1 atp1 urc1 hps1 cb1 pv1 cp1 he1 hk1 pv1b pv2
  have hpveq : pv1 = pv2 := eval_validate_port_eq buf (cb1 + 2) ae1
  simp only [hpveq, eval_validate_tail_into_eq, dite_eq_ite]
  by_cases hpv : pv2 < 0 <;> simp only [hpv, ↓reduceDIte, ↓reduceIte]

private def eval_uri_validate_into (buf : List Int) (pos n flags mask cap : Int) (m : List Int) : List Int :=
  if aI64VecLenTyped m < 12 then m
  else if (if (!uri_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
           else if (!uri_checked_uri_flags_valid_p_typed flags) = true then true
           else decide (cap < 1)) = true then uri_checked_meta_fail_typed m (-1)
  else if n > cap then uri_checked_meta_fail_typed m (-15)
  else if n = 0 then uri_checked_meta_fail_typed m (-2)
  else
    let ed := pos + n
    if eval_scan_illegal buf pos ed < 0 then uri_checked_meta_fail_typed m (-3)
    else
      let colon := eval_find_colon buf pos ed
      if colon < 0 then uri_checked_meta_fail_typed m (-2)
      else
        let sid := eval_classify_scheme buf pos colon
        if sid < 0 then uri_checked_meta_fail_typed m sid
        else if (!uri_checked_uri_scheme_allowed_p_typed mask sid) = true then uri_checked_meta_fail_typed m (-13)
        else
          let after := colon + 1
          if (if after + 2 ≤ ed then if uri_checked_get_u8_typed buf after = 47 then decide (uri_checked_get_u8_typed buf (after + 1) = 47) else false else false) = true
          then eval_validate_authority_into buf sid colon (after + 2) ed flags m
          else if sid ≤ 5 then uri_checked_meta_fail_typed m (-8)
          else eval_validate_tail_into buf sid colon (-1) (-1) 0 (-1) after ed flags m

private theorem eval_uri_validate_into_eq (buf : List Int) (pos n flags mask cap : Int) (m : List Int) :
    uri_checked_uri_validate_into_typed buf pos n flags mask cap m =
      eval_uri_validate_into buf pos n flags mask cap m := by
  unfold uri_checked_uri_validate_into_typed eval_uri_validate_into
  simp -zeta -zetaDelta only [eval_scan_illegal_eq, eval_find_colon_eq, eval_classify_scheme_eq,
             eval_validate_authority_into_eq, eval_validate_tail_into_eq, dite_eq_ite]

private def eval_uri_validate (buf : List Int) (pos n flags mask cap : Int) : Int :=
  if (if (!uri_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
      else if (!uri_checked_uri_flags_valid_p_typed flags) = true then true
      else decide (cap < 1)) = true then -1
  else if n > cap then -15
  else uri_checked_uri_meta_rc_typed (eval_uri_validate_into buf pos n flags mask cap uri_checked_uri_meta_new_typed)

private theorem eval_uri_validate_eq (buf : List Int) (pos n flags mask cap : Int) :
    uri_checked_uri_validate_typed buf pos n flags mask cap =
      eval_uri_validate buf pos n flags mask cap := by
  unfold uri_checked_uri_validate_typed eval_uri_validate
  simp only [eval_uri_validate_into_eq, dite_eq_ite]

private def eval_pct_len_loop (src : List Int) (i end_ acc : Int) : Nat → Int
  | 0 => acc
  | k + 1 =>
    if i ≥ end_ then acc
    else
      let step := if uri_checked_uri_byte_in_class_p_typed 11 (uri_checked_get_u8_typed src i) then 1 else 3
      if acc > uri_checked_max_fixnum_typed - step then -1
      else eval_pct_len_loop src (i + 1) end_ (acc + step) k

private theorem eval_pct_len_loop_eq_nat (k : Nat) :
    ∀ (src : List Int) (i end_ acc : Int),
      uri_checked_pct_len_loop_typed src i end_ acc (↑k) (by omega) =
        eval_pct_len_loop src i end_ acc k := by
  induction k with
  | zero =>
    intro src i end_ acc; unfold uri_checked_pct_len_loop_typed eval_pct_len_loop
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro src i end_ acc; conv => lhs; unfold uri_checked_pct_len_loop_typed
    unfold eval_pct_len_loop
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases h2 : acc > uri_checked_max_fixnum_typed - (if uri_checked_uri_byte_in_class_p_typed 11 (uri_checked_get_u8_typed src i) = true then 1 else 3)
      · simp only [dite_eq_ite, h2, ↓reduceIte]
      · simp only [dite_eq_ite, h2, ↓reduceIte]; exact ih src (i + 1) end_ _

private theorem eval_pct_len_loop_eq (src : List Int) (i end_ acc rem : Int) (h : rem ≥ 0) :
    uri_checked_pct_len_loop_typed src i end_ acc rem h =
      eval_pct_len_loop src i end_ acc rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_pct_len_loop_eq_nat k src i end_ acc

private def eval_pct_encoded_len (src : List Int) (pos n : Int) : Int :=
  if (!uri_checked_check_span_typed (aU8VecLenTyped src) pos n) = true then -1
  else eval_pct_len_loop src pos (pos + n) 0 n.toNat

private theorem eval_pct_encoded_len_eq (src : List Int) (pos n : Int) :
    uri_checked_uri_pct_encoded_len_typed src pos n = eval_pct_encoded_len src pos n := by
  unfold uri_checked_uri_pct_encoded_len_typed eval_pct_encoded_len
  by_cases h : (!uri_checked_check_span_typed (aU8VecLenTyped src) pos n) = true
  · simp only [h, ↓reduceDIte, ↓reduceIte]
  · simp only [h, ↓reduceDIte, ↓reduceIte]; exact eval_pct_len_loop_eq _ _ _ _ _ _

private def eval_pct_encode_loop (src : List Int) (i end_ : Int) (dst : List Int) (wp : Int) : Nat → List Int
  | 0 => dst
  | k + 1 =>
    if i ≥ end_ then dst
    else
      let b := uri_checked_get_u8_typed src i
      if uri_checked_uri_byte_in_class_p_typed 11 b then
        eval_pct_encode_loop src (i + 1) end_ (uri_checked_put_u8_typed dst wp b) (wp + 1) k
      else
        let d0 := uri_checked_put_u8_typed dst wp 37
        let d1 := uri_checked_put_u8_typed d0 (wp + 1) (uri_checked_hex_upper_char_typed (Int.fdiv b 16))
        let d2 := uri_checked_put_u8_typed d1 (wp + 2) (uri_checked_hex_upper_char_typed (Int.fmod b 16))
        eval_pct_encode_loop src (i + 1) end_ d2 (wp + 3) k

private theorem eval_pct_encode_loop_eq_nat (k : Nat) :
    ∀ (src : List Int) (i end_ : Int) (dst : List Int) (wp : Int),
      uri_checked_pct_encode_loop_typed src i end_ dst wp (↑k) (by omega) =
        eval_pct_encode_loop src i end_ dst wp k := by
  induction k with
  | zero =>
    intro src i end_ dst wp; unfold uri_checked_pct_encode_loop_typed eval_pct_encode_loop
    by_cases h : i ≥ end_ <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro src i end_ dst wp; conv => lhs; unfold uri_checked_pct_encode_loop_typed
    unfold eval_pct_encode_loop
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      by_cases h2 : uri_checked_uri_byte_in_class_p_typed 11 (uri_checked_get_u8_typed src i) = true
      · simp only [h2, ↓reduceDIte, ↓reduceIte]; exact ih src (i + 1) end_ _ _
      · simp only [h2, ↓reduceDIte, ↓reduceIte]; exact ih src (i + 1) end_ _ _

private theorem eval_pct_encode_loop_eq (src : List Int) (i end_ : Int) (dst : List Int) (wp rem : Int) (h : rem ≥ 0) :
    uri_checked_pct_encode_loop_typed src i end_ dst wp rem h =
      eval_pct_encode_loop src i end_ dst wp rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_pct_encode_loop_eq_nat k src i end_ dst wp

private def eval_pct_encode_check (src : List Int) (pos n dl doff : Int) : Int :=
  let elen := eval_pct_encoded_len src pos n
  if elen < 0 then -1
  else if (((decide (dl < 0) || decide (doff < 0)) || decide (doff > dl)) || decide (elen > dl - doff)) = true then -5
  else elen

private theorem eval_pct_encode_check_eq (src : List Int) (pos n dl doff : Int) :
    uri_checked_uri_pct_encode_check_typed src pos n dl doff = eval_pct_encode_check src pos n dl doff := by
  unfold uri_checked_uri_pct_encode_check_typed eval_pct_encode_check
  simp only [eval_pct_encoded_len_eq, dite_eq_ite]

private def eval_pct_encode_into (src : List Int) (pos n : Int) (dst : List Int) (doff : Int) : List Int :=
  let elen := eval_pct_encode_check src pos n (aU8VecLenTyped dst) doff
  if (decide (elen < 0) || decide (n < 0)) = true then dst
  else eval_pct_encode_loop src pos (pos + n) dst doff n.toNat

private theorem eval_pct_encode_into_eq (src : List Int) (pos n : Int) (dst : List Int) (doff : Int) :
    uri_checked_uri_pct_encode_into_typed src pos n dst doff = eval_pct_encode_into src pos n dst doff := by
  unfold uri_checked_uri_pct_encode_into_typed eval_pct_encode_into
  simp only [eval_pct_encode_check_eq, eval_pct_encode_loop_eq, dite_eq_ite]

private def eval_copy_u8_loop (src : List Int) (i n : Int) (dst : List Int) (wp : Int) : Nat → List Int
  | 0 => dst
  | k + 1 =>
    if i ≥ n then dst
    else eval_copy_u8_loop src (i + 1) n (uri_checked_put_u8_typed dst wp (uri_checked_get_u8_typed src i)) (wp + 1) k

private theorem eval_copy_u8_loop_eq_nat (k : Nat) :
    ∀ (src : List Int) (i n : Int) (dst : List Int) (wp : Int),
      uri_checked_copy_u8_loop_typed src i n dst wp (↑k) (by omega) =
        eval_copy_u8_loop src i n dst wp k := by
  induction k with
  | zero =>
    intro src i n dst wp; unfold uri_checked_copy_u8_loop_typed eval_copy_u8_loop
    by_cases h : i ≥ n <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ m ih =>
    intro src i n dst wp; conv => lhs; unfold uri_checked_copy_u8_loop_typed
    unfold eval_copy_u8_loop
    by_cases h1 : i ≥ n
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · simp only [h1, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte, ↓reduceIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      exact ih src (i + 1) n _ _

private theorem eval_copy_u8_loop_eq (src : List Int) (i n : Int) (dst : List Int) (wp rem : Int) (h : rem ≥ 0) :
    uri_checked_copy_u8_loop_typed src i n dst wp rem h =
      eval_copy_u8_loop src i n dst wp rem.toNat := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le h
  simpa only [Int.toNat_natCast] using eval_copy_u8_loop_eq_nat k src i n dst wp

private def eval_origin_check_tail (sl hl port : Int) (pa : List Int) (hq : Bool) (qu : List Int)
    (hf : Bool) (fr : List Int) (flags dl doff : Int) : Int :=
  let pl := aU8VecLenTyped pa
  let ql := if hq = true then aU8VecLenTyped qu else -1
  let fl := if hf = true then aU8VecLenTyped fr else -1
  let prc := if (if pl > 0 then !decide (uri_checked_get_u8_typed pa 0 = 47) else false) = true then -10
             else eval_validate_path pa 0 pl flags
  if prc < 0 then prc
  else
    let qrc := if hq = true then eval_validate_qf qu 0 (aU8VecLenTyped qu) flags else 0
    if qrc < 0 then qrc
    else if (if hf = true then uri_checked_flag_set_p_typed flags 16 else false) = true then -14
    else
      let frc := if hf = true then eval_validate_qf fr 0 (aU8VecLenTyped fr) flags else 0
      if frc < 0 then frc
      else
        let total := uri_checked_uri_encode_origin_size_typed sl hl port pl ql fl
        if (decide (total < 0) || decide (total > dl - doff)) = true then -1 else total

private theorem eval_origin_check_tail_eq (sl hl port : Int) (pa : List Int) (hq : Bool) (qu : List Int)
    (hf : Bool) (fr : List Int) (flags dl doff : Int) :
    uri_checked_origin_check_tail_typed sl hl port pa hq qu hf fr flags dl doff =
      eval_origin_check_tail sl hl port pa hq qu hf fr flags dl doff := by
  unfold uri_checked_origin_check_tail_typed eval_origin_check_tail
  simp only [eval_validate_path_eq, eval_validate_qf_eq, dite_eq_ite]

private def eval_encode_origin_check (sc ho : List Int) (port : Int) (pa : List Int) (hq : Bool) (qu : List Int)
    (hf : Bool) (fr : List Int) (flags mask dl doff : Int) : Int :=
  let sl := aU8VecLenTyped sc
  let hl := aU8VecLenTyped ho
  let pl := aU8VecLenTyped pa
  if ((((!uri_checked_uri_flags_valid_p_typed flags) || decide (dl < 0)) || decide (doff < 0)) || decide (doff > dl)) = true then -1
  else if (if eval_scan_illegal sc 0 sl < 0 then true
           else if eval_scan_illegal ho 0 hl < 0 then true
           else if eval_scan_illegal pa 0 pl < 0 then true
           else if (if hq = true then decide (eval_scan_illegal qu 0 (aU8VecLenTyped qu) < 0) else false) = true then true
           else if hf = true then decide (eval_scan_illegal fr 0 (aU8VecLenTyped fr) < 0) else false) = true then -3
  else
    let sid := eval_classify_scheme sc 0 sl
    if sid < 0 then sid
    else if (!uri_checked_uri_scheme_allowed_p_typed mask sid) = true then -13
    else
      let hk := eval_validate_host ho 0 hl sid flags
      if hk < 0 then hk
      else if uri_checked_uri_port_digits_typed port < 0 then -9
      else eval_origin_check_tail sl hl port pa hq qu hf fr flags dl doff

private theorem eval_encode_origin_check_eq (sc ho : List Int) (port : Int) (pa : List Int) (hq : Bool) (qu : List Int)
    (hf : Bool) (fr : List Int) (flags mask dl doff : Int) :
    uri_checked_uri_encode_origin_check_typed sc ho port pa hq qu hf fr flags mask dl doff =
      eval_encode_origin_check sc ho port pa hq qu hf fr flags mask dl doff := by
  unfold uri_checked_uri_encode_origin_check_typed eval_encode_origin_check
  simp only [eval_scan_illegal_eq, eval_classify_scheme_eq, eval_validate_host_eq, eval_origin_check_tail_eq, dite_eq_ite]

private def eval_encode_origin_into (sc ho : List Int) (port : Int) (pa : List Int) (hq : Bool) (qu : List Int)
    (hf : Bool) (fr : List Int) (flags mask : Int) (dst : List Int) (doff : Int) : List Int :=
  let total := eval_encode_origin_check sc ho port pa hq qu hf fr flags mask (aU8VecLenTyped dst) doff
  if total < 0 then dst
  else
    let sl := aU8VecLenTyped sc
    let hl := aU8VecLenTyped ho
    let pl := aU8VecLenTyped pa
    let ql := aU8VecLenTyped qu
    let fl := aU8VecLenTyped fr
    let pdig := uri_checked_uri_port_digits_typed port
    let d0 := eval_copy_u8_loop sc 0 sl dst doff sl.toNat
    let p1 := doff + sl
    let d1 := uri_checked_put_u8_typed (uri_checked_put_u8_typed (uri_checked_put_u8_typed d0 p1 58) (p1 + 1) 47) (p1 + 2) 47
    let p2 := p1 + 3
    let d2 := eval_copy_u8_loop ho 0 hl d1 p2 hl.toNat
    let p3 := p2 + hl
    let d3 := if pdig > 0 then uri_checked_write_port_into_typed (uri_checked_put_u8_typed d2 p3 58) (p3 + 1) port pdig else d2
    let p4 := if pdig > 0 then p3 + 1 + pdig else p3
    let d4 := eval_copy_u8_loop pa 0 pl d3 p4 pl.toNat
    let p5 := p4 + pl
    let d5 := if hq = true then eval_copy_u8_loop qu 0 ql (uri_checked_put_u8_typed d4 p5 63) (p5 + 1) ql.toNat else d4
    let p6 := if hq = true then p5 + 1 + ql else p5
    if hf = true then eval_copy_u8_loop fr 0 fl (uri_checked_put_u8_typed d5 p6 35) (p6 + 1) fl.toNat else d5

private theorem eval_encode_origin_into_eq (sc ho : List Int) (port : Int) (pa : List Int) (hq : Bool) (qu : List Int)
    (hf : Bool) (fr : List Int) (flags mask : Int) (dst : List Int) (doff : Int) :
    uri_checked_uri_encode_origin_into_typed sc ho port pa hq qu hf fr flags mask dst doff =
      eval_encode_origin_into sc ho port pa hq qu hf fr flags mask dst doff := by
  unfold uri_checked_uri_encode_origin_into_typed eval_encode_origin_into
  simp -zeta -zetaDelta only [eval_encode_origin_check_eq, dite_eq_ite]
  dsimp only
  simp only [eval_copy_u8_loop_eq]

/-- `uri-meta-new` allocates exactly 12 slots all initialized to `-1`. -/
theorem uri_meta_new_exact :
    aI64VecLenTyped uri_checked_uri_meta_new_typed = 12 ∧
    ∀ i : Int, 0 ≤ i → i < 12 → aI64VecRefTyped uri_checked_uri_meta_new_typed i = -1 := by
  refine ⟨by unfold uri_checked_uri_meta_new_typed; exact i64Len_make 12 (-1) (by omega), fun i h0 h1 => ?_⟩
  unfold uri_checked_uri_meta_new_typed
  exact i64Ref_make 12 (-1) i (by omega) h0 h1

/-- `meta-fail` preserves `meta` length `>= 12`, writes `err` to slot `0`, and clears ALL slots `1..11` to `-1`. -/
theorem uri_meta_fail_clears_all_spans (m : List Int) (hm : 12 ≤ aI64VecLenTyped m) (err : Int) :
    let out := uri_checked_meta_fail_typed m err
    aI64VecLenTyped out = aI64VecLenTyped m ∧
    uri_checked_uri_meta_rc_typed out = err ∧
    (∀ k : Int, 1 ≤ k → k ≤ 11 → aI64VecRefTyped out k = -1) := by
  refine ⟨meta_fail_len m err, meta_fail_rc m hm err, fun k hk0 hk1 => ?_⟩
  unfold uri_checked_meta_fail_typed uri_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped m < 12) by omega, ↓reduceDIte]
  have hcases : k = 1 ∨ k = 2 ∨ k = 3 ∨ k = 4 ∨ k = 5 ∨ k = 6 ∨
                k = 7 ∨ k = 8 ∨ k = 9 ∨ k = 10 ∨ k = 11 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
    (repeat rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)]) <;>
    (apply put_i64_ref_same; omega; (repeat rw [put_i64_len]); omega)

/-- `uri-flags-valid?` holds iff `0 <= flags <= 31`, and ANY out-of-range `flags` (`< 0` or `> 31`)
    causes `uri-validate-into`, `uri-validate`, `uri-validate-pct`, and `uri-encode-origin-check` to return `-1`. -/
theorem uri_flags_bounds_exact (flags : Int) :
    (uri_checked_uri_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 31) ∧
    ((flags < 0 ∨ flags > 31) →
      (∀ buf pos n mask cap m, 12 ≤ aI64VecLenTyped m →
        uri_checked_uri_meta_rc_typed
          (uri_checked_uri_validate_into_typed buf pos n flags mask cap m) = -1) ∧
      (∀ buf pos n mask cap,
        uri_checked_uri_validate_typed buf pos n flags mask cap = -1) ∧
      (∀ buf pos ed,
        uri_checked_uri_validate_pct_typed buf pos ed flags = -1) ∧
      (∀ sc ho pt pa hq qu hf fr mask dl doff,
        uri_checked_uri_encode_origin_check_typed sc ho pt pa hq qu hf fr flags mask dl doff = -1)) := by
  have hiff : uri_checked_uri_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 31 := by
    unfold uri_checked_uri_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]
  refine ⟨hiff, fun hout => ?_⟩
  have hfv : uri_checked_uri_flags_valid_p_typed flags = false := by
    cases h : uri_checked_uri_flags_valid_p_typed flags
    · rfl
    · exfalso; have := hiff.mp h; omega
  refine ⟨fun buf pos n mask cap m hm => ?_, fun buf pos n mask cap => ?_,
          fun buf pos ed => ?_, fun sc ho pt pa hq qu hf fr mask dl doff => ?_⟩
  · have hlt12 : ¬ (aI64VecLenTyped m < 12) := by omega
    have hbad : (if _h : (!uri_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
                 else if _h : (!uri_checked_uri_flags_valid_p_typed flags) = true then true
                 else decide (cap < 1)) = true := by
      rw [hfv]; exact cond_invalid_true _ _
    have hv : uri_checked_uri_validate_into_typed buf pos n flags mask cap m = uri_checked_meta_fail_typed m (-1) := by
      unfold uri_checked_uri_validate_into_typed
      simp -zeta -zetaDelta only [hlt12, hbad, ↓reduceDIte]
    rw [hv]; exact meta_fail_rc m hm (-1)
  · unfold uri_checked_uri_validate_typed
    simp -zeta -zetaDelta only [hfv, cond_invalid_true, ↓reduceDIte]
  · unfold uri_checked_uri_validate_pct_typed
    rw [hfv]
    simp -zeta -zetaDelta only [Bool.not_false, dite_or_true, ↓reduceDIte]
  · unfold uri_checked_uri_encode_origin_check_typed
    rw [hfv]
    simp -zeta -zetaDelta only [Bool.not_false, Bool.true_or, ↓reduceDIte]

/-- Exact bitmask for every known scheme ID `1..6` and `0` outside `1..6`. -/
theorem uri_scheme_mask_exact :
    uri_checked_uri_scheme_mask_typed 1 = 1 ∧
    uri_checked_uri_scheme_mask_typed 2 = 2 ∧
    uri_checked_uri_scheme_mask_typed 3 = 4 ∧
    uri_checked_uri_scheme_mask_typed 4 = 8 ∧
    uri_checked_uri_scheme_mask_typed 5 = 16 ∧
    uri_checked_uri_scheme_mask_typed 6 = 32 ∧
    (∀ sid : Int, (sid < 1 ∨ sid > 6) → uri_checked_uri_scheme_mask_typed sid = 0) := by
  refine ⟨by decide, by decide, by decide, by decide, by decide, by decide, fun sid h => ?_⟩
  unfold uri_checked_uri_scheme_mask_typed
  repeat (first | rfl | (split <;> try omega))

/-- Exact allowlist semantics: `mask = -1` permits all `1..6`, `mask = 0` rejects all `1..6`,
    each `uri-scheme-mask sid` permits `sid` and rejects all other `sid'`, and out-of-range IDs are always `false`. -/
theorem uri_scheme_allowed_exact :
    (∀ sid : Int, 1 ≤ sid → sid ≤ 6 →
      uri_checked_uri_scheme_allowed_p_typed (-1) sid = true ∧
      uri_checked_uri_scheme_allowed_p_typed 0 sid = false ∧
      uri_checked_uri_scheme_allowed_p_typed (uri_checked_uri_scheme_mask_typed sid) sid = true) ∧
    (∀ mask sid : Int, (sid < 1 ∨ sid > 6) →
      uri_checked_uri_scheme_allowed_p_typed mask sid = false) := by
  constructor
  · intro sid h1 h6
    have hc : sid = 1 ∨ sid = 2 ∨ sid = 3 ∨ sid = 4 ∨ sid = 5 ∨ sid = 6 := by omega
    rcases hc with rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  · intro mask sid h
    unfold uri_checked_uri_scheme_allowed_p_typed
    repeat (first | rfl | (split <;> try omega))

/-! ## Section 2: RFC 3986 Character Classes, Illegal-Byte Impossibility & Percent-Encoding -/

/-- Exact RFC 3986 Section 2.3 `unreserved` specification (`ALPHA / DIGIT / "-" / "." / "_" / "~"`). -/
theorem uri_unreserved_exact (b : Int) :
    uri_checked_uri_unreserved_p_typed b = true ↔
      (65 ≤ b ∧ b ≤ 90) ∨ (97 ≤ b ∧ b ≤ 122) ∨ (48 ≤ b ∧ b ≤ 57) ∨
      b = 45 ∨ b = 46 ∨ b = 95 ∨ b = 126 := by
  unfold uri_checked_uri_unreserved_p_typed
  simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  constructor <;> intro h <;> omega

/-- Exact global illegal-byte specification: all CTLs (`0x00..0x1f`, `0x7f`), SP (`0x20`),
    non-ASCII (`>= 0x80`), and backslash `\` (`0x5c`). -/
theorem uri_illegal_byte_exact (b : Int) :
    uri_checked_uri_illegal_byte_p_typed b = true ↔ b ≤ 32 ∨ b ≥ 127 ∨ b = 92 := by
  unfold uri_checked_uri_illegal_byte_p_typed
  simp only [Bool.or_eq_true, decide_eq_true_eq]
  constructor <;> intro h <;> omega

private theorem scan_illegal_finds_bad_nat (k : Nat) :
    ∀ (buf : List Int) (i ed j : Int),
      i ≤ j → j < ed → j < i + ↑k →
      uri_checked_uri_illegal_byte_p_typed (uri_checked_get_u8_typed buf j) = true →
      uri_checked_scan_illegal_loop_typed buf i ed (↑k) (by omega) = -3 := by
  induction k with
  | zero => intro _ _ _ _ h1 _ h3 _; omega
  | succ m ih =>
    intro buf i ed j hij hje hjk hbad
    conv => lhs; unfold uri_checked_scan_illegal_loop_typed
    simp only [show ¬ (i ≥ ed) by omega, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte]
    by_cases hji : j = i
    · subst hji; simp only [hbad, ↓reduceDIte]
    · split
      · rfl
      · have hstep : (↑(m + 1) : Int) - 1 = (↑m : Int) := by omega
        simp only [hstep]
        exact ih buf (i + 1) ed j (by omega) hje (by omega) hbad

/-- Universal Backslash / CTL / SP / Non-ASCII Injection Impossibility Theorem:
    For EVERY buffer `buf`, valid span `[pos, pos+n)`, valid `flags`, ANY `allowed-scheme-mask : Int`
    (even `-1`), and ANY `max-uri-len >= n`, if ANY byte in `buf[pos..pos+n)` is `\` (`0x5c`),
    NUL (`0x00`), CR (`0x0d`), LF (`0x0a`), SP (`0x20`), DEL (`0x7f`), or non-ASCII (`>= 0x80`),
    BOTH `uri-validate-into` and `uri-validate` ALWAYS return `-3`! -/
theorem uri_backslash_ctl_impossibility (buf : List Int) (pos n flags mask max_len j : Int)
    (hspan : uri_checked_check_span_typed (aU8VecLenTyped buf) pos n = true)
    (hflags : uri_checked_uri_flags_valid_p_typed flags = true)
    (hcap1 : 1 ≤ max_len) (hcap2 : n ≤ max_len)
    (hj0 : pos ≤ j) (hj1 : j < pos + n)
    (hbad : uri_checked_uri_illegal_byte_p_typed (uri_checked_get_u8_typed buf j) = true) :
    uri_checked_uri_validate_typed buf pos n flags mask max_len = -3 ∧
    (∀ m : List Int, 12 ≤ aI64VecLenTyped m →
      uri_checked_uri_meta_rc_typed
        (uri_checked_uri_validate_into_typed buf pos n flags mask max_len m) = -3) := by
  have hsp := (check_span_iff _ _ _).mp hspan
  have hn_pos : 1 ≤ n := by omega
  obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le (show 0 ≤ n by omega)
  have hscan : uri_checked_scan_illegal_typed buf pos (pos + n) = -3 := by
    unfold uri_checked_scan_illegal_typed
    simp only [show ¬ ((decide (pos < 0)) || (decide (pos > pos + n))) = true by
                 simp only [Bool.or_eq_true, decide_eq_true_eq]; omega,
               show pos + n - pos = (↑k : Int) by omega, ↓reduceDIte]
    exact scan_illegal_finds_bad_nat k buf pos (pos + n) j hj0 hj1 (by omega) hbad
  have hinv := cond_valid_false _ _ max_len hspan hflags hcap1
  have hinto : ∀ m : List Int, 12 ≤ aI64VecLenTyped m →
      uri_checked_uri_meta_rc_typed
        (uri_checked_uri_validate_into_typed buf pos n flags mask max_len m) = -3 := by
    intro m hm
    have hv : uri_checked_uri_validate_into_typed buf pos n flags mask max_len m =
        uri_checked_meta_fail_typed m (-3) := by
      unfold uri_checked_uri_validate_into_typed
      simp -zeta -zetaDelta only [show ¬ (aI64VecLenTyped m < 12) by omega, hinv,
                 Bool.false_eq_true, show ¬ (n > max_len) by omega, show ¬ (n = 0) by omega, ↓reduceDIte]
      dsimp only
      simp -zeta -zetaDelta only [hscan, show (-3 : Int) < 0 by omega, ↓reduceDIte]
    rw [hv]; exact meta_fail_rc m hm (-3)
  refine ⟨?_, hinto⟩
  unfold uri_checked_uri_validate_typed
  simp -zeta -zetaDelta only [hinv, Bool.false_eq_true, show ¬ (n > max_len) by omega, ↓reduceDIte]
  exact hinto uri_checked_uri_meta_new_typed (by rw [meta_new_len]; omega)

/-- Exact characterization of `uri-validate-pct`: bounds/flags (`-1`), malformed `%XX` (`-4`),
    non-canonical lowercase hex / unreserved byte under `FLAG-CANONICAL-PCT = 4` (`-5`),
    forbidden `%00` / `%2F` / `%2f` / `%5C` / `%5c` under `FLAG-NO-DOT-SEGMENTS = 8` (`-5`),
    and acceptance (`0`) of canonical uppercase `%20`, `%21`, `%3A`. -/
theorem uri_validate_pct_exact :
    uri_checked_uri_validate_pct_typed ([37, 50, 48] : List Int) 0 3 31 = 0 ∧
    uri_checked_uri_validate_pct_typed ([37, 50, 49] : List Int) 0 3 31 = 0 ∧
    uri_checked_uri_validate_pct_typed ([37, 51, 65] : List Int) 0 3 31 = 0 ∧
    uri_checked_uri_validate_pct_typed ([37, 50, 102] : List Int) 0 3 0 = 0 ∧
    uri_checked_uri_validate_pct_typed ([37, 50, 70] : List Int) 0 3 4 = 0 ∧
    uri_checked_uri_validate_pct_typed ([37, 50, 48] : List Int) (-1) 3 0 = -1 ∧
    uri_checked_uri_validate_pct_typed ([37, 50, 48] : List Int) 0 4 0 = -1 ∧
    uri_checked_uri_validate_pct_typed ([37, 50, 48] : List Int) 0 3 32 = -1 ∧
    uri_checked_uri_validate_pct_typed ([65, 50, 48] : List Int) 0 3 0 = -4 ∧
    uri_checked_uri_validate_pct_typed ([37, 50] : List Int) 0 2 0 = -4 ∧
    uri_checked_uri_validate_pct_typed ([37, 90, 90] : List Int) 0 3 0 = -4 ∧
    uri_checked_uri_validate_pct_typed ([37, 50, 71] : List Int) 0 3 0 = -4 ∧
    uri_checked_uri_validate_pct_typed ([37, 50, 97] : List Int) 0 3 4 = -5 ∧
    uri_checked_uri_validate_pct_typed ([37, 50, 102] : List Int) 0 3 4 = -5 ∧
    uri_checked_uri_validate_pct_typed ([37, 97, 48] : List Int) 0 3 4 = -5 ∧
    uri_checked_uri_validate_pct_typed ([37, 52, 49] : List Int) 0 3 4 = -5 ∧
    uri_checked_uri_validate_pct_typed ([37, 55, 69] : List Int) 0 3 4 = -5 ∧
    uri_checked_uri_validate_pct_typed ([37, 48, 48] : List Int) 0 3 8 = -5 ∧
    uri_checked_uri_validate_pct_typed ([37, 50, 70] : List Int) 0 3 8 = -5 ∧
    uri_checked_uri_validate_pct_typed ([37, 50, 102] : List Int) 0 3 8 = -5 ∧
    uri_checked_uri_validate_pct_typed ([37, 53, 67] : List Int) 0 3 8 = -5 ∧
    uri_checked_uri_validate_pct_typed ([37, 53, 99] : List Int) 0 3 8 = -5 := by
  decide

/-! ## Section 3: Dangerous-Scheme Impossibility & Scheme Classification Soundness -/

/-- Exact scheme classification for all 6 canonical scheme classes, invalid syntax (`-2`),
    and all 5 hard-rejected dangerous schemes (`javascript`, `data`, `file`, `gopher`, `vbscript`,
    case-insensitively returning `-12`). -/
theorem uri_scheme_classify_exact :
    uri_checked_classify_scheme_typed ([104, 116, 116, 112] : List Int) 0 4 = 1 ∧
    uri_checked_classify_scheme_typed ([72, 84, 84, 80] : List Int) 0 4 = 1 ∧
    uri_checked_classify_scheme_typed ([104, 116, 116, 112, 115] : List Int) 0 5 = 2 ∧
    uri_checked_classify_scheme_typed ([72, 116, 84, 112, 83] : List Int) 0 5 = 2 ∧
    uri_checked_classify_scheme_typed ([119, 115] : List Int) 0 2 = 3 ∧
    uri_checked_classify_scheme_typed ([119, 115, 115] : List Int) 0 3 = 4 ∧
    uri_checked_classify_scheme_typed ([102, 116, 112] : List Int) 0 3 = 5 ∧
    uri_checked_classify_scheme_typed ([117, 114, 110] : List Int) 0 3 = 6 ∧
    uri_checked_classify_scheme_typed ([99, 117, 115, 116, 111, 109, 43, 118, 49, 46, 48, 45, 120] : List Int) 0 13 = 6 ∧
    uri_checked_classify_scheme_typed ([] : List Int) 0 0 = -2 ∧
    uri_checked_classify_scheme_typed ([49, 104, 116, 116, 112] : List Int) 0 5 = -2 ∧
    uri_checked_classify_scheme_typed ([104, 116, 95, 116, 112] : List Int) 0 5 = -2 ∧
    uri_checked_classify_scheme_typed ([106, 97, 118, 97, 115, 99, 114, 105, 112, 116] : List Int) 0 10 = -12 ∧
    uri_checked_classify_scheme_typed ([74, 97, 86, 97, 83, 99, 82, 105, 80, 116] : List Int) 0 10 = -12 ∧
    uri_checked_classify_scheme_typed ([100, 97, 116, 97] : List Int) 0 4 = -12 ∧
    uri_checked_classify_scheme_typed ([68, 65, 84, 65] : List Int) 0 4 = -12 ∧
    uri_checked_classify_scheme_typed ([102, 105, 108, 101] : List Int) 0 4 = -12 ∧
    uri_checked_classify_scheme_typed ([70, 105, 76, 101] : List Int) 0 4 = -12 ∧
    uri_checked_classify_scheme_typed ([103, 111, 112, 104, 101, 114] : List Int) 0 6 = -12 ∧
    uri_checked_classify_scheme_typed ([71, 79, 80, 72, 69, 82] : List Int) 0 6 = -12 ∧
    uri_checked_classify_scheme_typed ([118, 98, 115, 99, 114, 105, 112, 116] : List Int) 0 8 = -12 ∧
    uri_checked_classify_scheme_typed ([86, 98, 83, 99, 82, 105, 80, 116] : List Int) 0 8 = -12 := by
  unfold uri_checked_classify_scheme_typed
  simp -zeta -zetaDelta only [eval_scan_stop_loop_eq]
  decide

private theorem dangerous_uri_returns_neg12 (buf : List Int) (colon : Int)
    (hn : 0 < aU8VecLenTyped buf)
    (hscan : uri_checked_scan_illegal_typed buf 0 (aU8VecLenTyped buf) = 0)
    (hcol : uri_checked_find_colon_typed buf 0 (aU8VecLenTyped buf) = colon)
    (hcol0 : 0 ≤ colon)
    (hcls : uri_checked_classify_scheme_typed buf 0 colon = -12) :
    ∀ (flags mask max_len : Int),
      0 ≤ flags → flags ≤ 31 → aU8VecLenTyped buf ≤ max_len →
      uri_checked_uri_validate_typed buf 0 (aU8VecLenTyped buf) flags mask max_len = -12 := by
  intro flags mask max_len hf0 hf1 hcap
  have hspan : uri_checked_check_span_typed (aU8VecLenTyped buf) 0 (aU8VecLenTyped buf) = true := by
    rw [check_span_iff]; omega
  have hfv : uri_checked_uri_flags_valid_p_typed flags = true := (uri_flags_bounds_exact flags).1.mpr ⟨hf0, hf1⟩
  have hinv := cond_valid_false _ _ max_len hspan hfv (by omega)
  have hgt : ¬ (aU8VecLenTyped buf > max_len) := by omega
  have hne0 : ¬ (aU8VecLenTyped buf = 0) := by omega
  have hlt12 : ¬ (aI64VecLenTyped uri_checked_uri_meta_new_typed < 12) := by rw [meta_new_len]; omega
  unfold uri_checked_uri_validate_typed
  simp only [hinv, Bool.false_eq_true, hgt, ↓reduceDIte]
  unfold uri_checked_uri_validate_into_typed
  simp only [hlt12, hinv, Bool.false_eq_true, hgt, hne0,
             show (0 : Int) + aU8VecLenTyped buf = aU8VecLenTyped buf by omega,
             hscan, show ¬ ((0 : Int) < 0) by omega, hcol, show ¬ (colon < 0) by omega,
             hcls, show (-12 : Int) < 0 by omega, ↓reduceDIte]
  exact meta_fail_rc uri_checked_uri_meta_new_typed (by rw [meta_new_len]; omega) (-12)

/-- TRUE UNIVERSAL Dangerous-Scheme Impossibility Theorem (for ANY buffer, span, flags,
    `allowed-scheme-mask : Int`, `max-uri-len`, and `meta`): whenever `classify-scheme` returns `-12`
    on the scheme prefix `[pos, colon)`, BOTH `uri-validate-into` and `uri-validate` ALWAYS return `-12`. -/
theorem uri_dangerous_scheme_universal (buf : List Int) (pos n flags mask max_len colon : Int)
    (hspan : uri_checked_check_span_typed (aU8VecLenTyped buf) pos n = true)
    (hflags : uri_checked_uri_flags_valid_p_typed flags = true)
    (hcap1 : 1 ≤ max_len) (hcap2 : n ≤ max_len) (hn : n ≠ 0)
    (hscan : 0 ≤ uri_checked_scan_illegal_typed buf pos (pos + n))
    (hcol : uri_checked_find_colon_typed buf pos (pos + n) = colon) (hcol0 : 0 ≤ colon)
    (hcls : uri_checked_classify_scheme_typed buf pos colon = -12) :
    uri_checked_uri_validate_typed buf pos n flags mask max_len = -12 ∧
    (∀ m : List Int, 12 ≤ aI64VecLenTyped m →
      uri_checked_uri_meta_rc_typed
        (uri_checked_uri_validate_into_typed buf pos n flags mask max_len m) = -12) := by
  have hinv := cond_valid_false _ _ max_len hspan hflags hcap1
  have hgt : ¬ (n > max_len) := by omega
  have hinto : ∀ m : List Int, 12 ≤ aI64VecLenTyped m →
      uri_checked_uri_meta_rc_typed
        (uri_checked_uri_validate_into_typed buf pos n flags mask max_len m) = -12 := by
    intro m hm
    have hv : uri_checked_uri_validate_into_typed buf pos n flags mask max_len m =
        uri_checked_meta_fail_typed m (-12) := by
      unfold uri_checked_uri_validate_into_typed
      simp -zeta -zetaDelta only [show ¬ (aI64VecLenTyped m < 12) by omega, hinv,
                 Bool.false_eq_true, hgt, hn, ↓reduceDIte]
      dsimp only
      simp -zeta -zetaDelta only [show ¬ (uri_checked_scan_illegal_typed buf pos (pos + n) < 0) by omega,
                 hcol, show ¬ (colon < 0) by omega, hcls, show (-12 : Int) < 0 by omega, ↓reduceDIte]
    rw [hv]; exact meta_fail_rc m hm (-12)
  refine ⟨?_, hinto⟩
  unfold uri_checked_uri_validate_typed
  simp -zeta -zetaDelta only [hinv, Bool.false_eq_true, hgt, ↓reduceDIte]
  exact hinto uri_checked_uri_meta_new_typed (by rw [meta_new_len]; omega)

private theorem u8Len_eq_nat (xs : List Int) : aU8VecLenTyped xs = (xs.length : Int) := by
  unfold aU8VecLenTyped; exact Int.ofNat_eq_natCast _

private theorem i64Len_eq_nat (xs : List Int) : aI64VecLenTyped xs = (xs.length : Int) := by
  unfold aI64VecLenTyped; exact Int.ofNat_eq_natCast _

private theorem get_u8_append_left (pfx rest : List Int) (i : Int) (h0 : 0 ≤ i)
    (h1 : i < (pfx.length : Int)) :
    uri_checked_get_u8_typed (pfx ++ rest) i = uri_checked_get_u8_typed pfx i := by
  have hlt : i.toNat < pfx.length := by omega
  have hlt2 : i.toNat < (pfx ++ rest).length := by rw [List.length_append]; omega
  rw [get_u8_eq (pfx ++ rest) i h0 (by rw [u8Len_eq_nat, List.length_append]; omega),
      get_u8_eq pfx i h0 (by rw [u8Len_eq_nat]; omega)]
  unfold aU8VecRefTyped
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_append_left hlt]

private theorem scan_stop_append_left (k : Nat) :
    ∀ (pfx rest : List Int) (i ed cls : Int),
      0 ≤ i → ed ≤ (pfx.length : Int) → i + ↑k ≤ ed →
      uri_checked_scan_stop_loop_typed (pfx ++ rest) i ed cls (↑k) (by omega) =
        uri_checked_scan_stop_loop_typed pfx i ed cls (↑k) (by omega) := by
  induction k with
  | zero =>
    intro pfx rest i ed cls _ _ _
    unfold uri_checked_scan_stop_loop_typed
    by_cases h : i ≥ ed <;> simp only [h, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
  | succ m ih =>
    intro pfx rest i ed cls hi hed hle
    conv => lhs; unfold uri_checked_scan_stop_loop_typed
    conv => rhs; unfold uri_checked_scan_stop_loop_typed
    simp only [show ¬ (i ≥ ed) by omega, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               get_u8_append_left pfx rest i hi (by omega),
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    split
    · rfl
    · exact ih pfx rest (i + 1) ed cls (by omega) hed (by omega)

private theorem scan_stop_hits_colon_append (pfx rest : List Int)
    (hstep : ∀ j : Int, 0 ≤ j → j < (pfx.length : Int) →
      uri_checked_uri_byte_in_class_p_typed 1 (uri_checked_get_u8_typed pfx j) = false) :
    ∀ (k : Nat) (i : Int) (hi : 0 ≤ i) (heq : i + ↑k = (pfx.length : Int)),
      uri_checked_scan_stop_loop_typed (pfx ++ 58 :: rest) i ((pfx ++ 58 :: rest).length : Int) 1
        (((pfx ++ 58 :: rest).length : Int) - i) (by rw [List.length_append, List.length_cons]; omega) =
        (pfx.length : Int) := by
  intro k
  induction k with
  | zero =>
    intro i hi heq
    have hieq : i = (pfx.length : Int) := by omega
    subst hieq
    conv => lhs; unfold uri_checked_scan_stop_loop_typed
    have hlen : ((pfx ++ 58 :: rest).length : Int) = (pfx.length : Int) + 1 + (rest.length : Int) := by
      rw [List.length_append, List.length_cons]; omega
    have hge : ¬ ((pfx.length : Int) ≥ ((pfx ++ 58 :: rest).length : Int)) := by omega
    have hrem : ¬ (((pfx ++ 58 :: rest).length : Int) - (pfx.length : Int) ≤ 0) := by omega
    have h58 : uri_checked_get_u8_typed (pfx ++ 58 :: rest) (pfx.length : Int) = 58 := by
      rw [get_u8_eq _ _ (by omega) (by rw [u8Len_eq_nat]; omega)]
      unfold aU8VecRefTyped
      simp only [show ¬ ((pfx.length : Int) < 0) by omega, ↓reduceIte, Int.toNat_natCast,
                 List.getElem?_append_right (Nat.le_refl pfx.length), Nat.sub_self,
                 List.getElem?_cons_zero, Option.getD_some]
      decide
    have hcls : uri_checked_uri_byte_in_class_p_typed 1 58 = true := by decide
    simp only [hge, hrem, h58, hcls, ↓reduceDIte]
  | succ m ih =>
    intro i hi heq
    conv => lhs; unfold uri_checked_scan_stop_loop_typed
    have hlen : ((pfx ++ 58 :: rest).length : Int) = (pfx.length : Int) + 1 + (rest.length : Int) := by
      rw [List.length_append, List.length_cons]; omega
    have hge : ¬ (i ≥ ((pfx ++ 58 :: rest).length : Int)) := by omega
    have hrem : ¬ (((pfx ++ 58 :: rest).length : Int) - i ≤ 0) := by omega
    have hget : uri_checked_get_u8_typed (pfx ++ 58 :: rest) i = uri_checked_get_u8_typed pfx i :=
      get_u8_append_left pfx (58 :: rest) i hi (by omega)
    have hnb : uri_checked_uri_byte_in_class_p_typed 1 (uri_checked_get_u8_typed pfx i) = false :=
      hstep i hi (by omega)
    simp only [hge, hrem, hget, hnb, Bool.false_eq_true, ↓reduceDIte,
               show ((pfx ++ 58 :: rest).length : Int) - i - 1 = ((pfx ++ 58 :: rest).length : Int) - (i + 1) by omega]
    exact ih (i + 1) (by omega) (by omega)

private theorem dangerous_prefix_universal_core (pfx : List Int) (rest : List Int)
    (flags mask max_len : Int)
    (hf0 : 0 ≤ flags) (hf1 : flags ≤ 31)
    (hcap : ((pfx ++ 58 :: rest).length : Int) ≤ max_len)
    (hpfx_ne : 0 < pfx.length)
    (hscheme : ∀ j : Int, 0 ≤ j → j < (pfx.length : Int) →
      uri_checked_uri_byte_in_class_p_typed 1 (uri_checked_get_u8_typed pfx j) = false)
    (hcls_buf : uri_checked_classify_scheme_typed (pfx ++ 58 :: rest) 0 (pfx.length : Int) = -12) :
    let buf := pfx ++ 58 :: rest
    let n : Int := aU8VecLenTyped buf
    (0 ≤ uri_checked_scan_illegal_typed buf 0 n →
      uri_checked_uri_validate_typed buf 0 n flags mask max_len = -12) ∧
    (uri_checked_uri_validate_typed buf 0 n flags mask max_len = -12 ∨
      uri_checked_uri_validate_typed buf 0 n flags mask max_len = -3) := by
  dsimp only
  let buf := pfx ++ 58 :: rest
  let n : Int := aU8VecLenTyped buf
  have hn_eq : n = (buf.length : Int) := u8Len_eq_nat buf
  have hlen_buf : (buf.length : Int) = (pfx.length : Int) + 1 + (rest.length : Int) := by
    simp only [buf, List.length_append, List.length_cons]; omega
  have hcap_n : n ≤ max_len := by rw [hn_eq]; exact hcap
  have hspan : uri_checked_check_span_typed n 0 n = true := by rw [check_span_iff]; omega
  have hfv : uri_checked_uri_flags_valid_p_typed flags = true := (uri_flags_bounds_exact flags).1.mpr ⟨hf0, hf1⟩
  have hinv := cond_valid_false _ _ max_len hspan hfv (by omega)
  have hcol : uri_checked_find_colon_typed buf 0 n = (pfx.length : Int) := by
    have hnot : (decide ((0 : Int) < 0) || decide ((0 : Int) > n)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold uri_checked_find_colon_typed
    simp only [hnot, Bool.false_eq_true, show n - 0 = n by omega, ↓reduceDIte]
    have hsc : uri_checked_scan_stop_loop_typed buf 0 n 1 n (by omega) = (pfx.length : Int) := by
      have h0 := scan_stop_hits_colon_append pfx rest hscheme pfx.length 0 (by omega) (by omega)
      simpa only [buf, hn_eq, Int.sub_zero] using h0
    have h58 : uri_checked_get_u8_typed buf (pfx.length : Int) = 58 := by
      rw [get_u8_eq buf (pfx.length : Int) (by omega) (by omega)]
      unfold aU8VecRefTyped
      simp only [buf, show ¬ ((pfx.length : Int) < 0) by omega, ↓reduceIte, Int.toNat_natCast,
                 List.getElem?_append_right (Nat.le_refl pfx.length), Nat.sub_self,
                 List.getElem?_cons_zero, Option.getD_some]
      decide
    rw [hsc]
    simp only [show (pfx.length : Int) < n by omega, h58, decide_true, ↓reduceDIte]
  have h12 : 0 ≤ uri_checked_scan_illegal_typed buf 0 n →
      uri_checked_uri_validate_typed buf 0 n flags mask max_len = -12 := fun hsc =>
    (uri_dangerous_scheme_universal buf 0 n flags mask max_len (pfx.length : Int)
      hspan hfv (by omega) hcap_n (by omega)
      (by simpa only [Int.zero_add] using hsc)
      (by simpa only [Int.zero_add] using hcol) (by omega) hcls_buf).1
  refine ⟨h12, ?_⟩
  by_cases hsc : uri_checked_scan_illegal_typed buf 0 n < 0
  · right
    have hngt : ¬ (n > max_len) := by omega
    have hval : uri_checked_uri_validate_into_typed buf 0 n flags mask max_len uri_checked_uri_meta_new_typed =
        uri_checked_meta_fail_typed uri_checked_uri_meta_new_typed (-3) := by
      unfold uri_checked_uri_validate_into_typed
      dsimp only [n] at hinv hngt hsc ⊢
      simp only [show ¬ (aI64VecLenTyped uri_checked_uri_meta_new_typed < 12) by rw [meta_new_len]; omega,
                 hinv, Bool.false_eq_true, hngt, show ¬ (aU8VecLenTyped buf = 0) by rw [u8Len_eq_nat]; omega,
                 Int.zero_add, hsc, ↓reduceDIte]
    have hv_eq : uri_checked_uri_validate_typed buf 0 n flags mask max_len =
        uri_checked_uri_meta_rc_typed
          (uri_checked_uri_validate_into_typed buf 0 n flags mask max_len uri_checked_uri_meta_new_typed) := by
      unfold uri_checked_uri_validate_typed
      dsimp only [n] at hinv hngt ⊢
      have hbadF : (if _h : (!uri_checked_check_span_typed (aU8VecLenTyped buf) 0 (aU8VecLenTyped buf)) = true then true
                    else if _h : (!uri_checked_uri_flags_valid_p_typed flags) = true then true else decide (max_len < 1)) = false := hinv
      simp only [hbadF, Bool.false_eq_true, hngt, ↓reduceDIte]
    rw [hv_eq, hval]
    exact meta_fail_rc uri_checked_uri_meta_new_typed (by rw [meta_new_len]; omega) (-3)
  · left; exact h12 (by omega)

/-- TRUE UNIVERSAL Dangerous-Scheme Prefix Impossibility Theorem (quantified over ALL trailing
    bytes `rest : List Int`, ALL valid `flags`, ALL `allowed-scheme-mask : Int`, and ALL
    sufficient `max-uri-len`): ANY buffer starting with `javascript:`, `data:`, `file:`,
    `gopher:`, or `vbscript:` ALWAYS returns `-12` (when `rest` contains no illegal bytes)
    and ALWAYS rejects (`-12` or `-3`, NEVER `> 0`) for EVERY `rest : List Int`! -/
theorem uri_dangerous_scheme_prefix_impossibility (rest : List Int) (flags mask max_len : Int)
    (hf0 : 0 ≤ flags) (hf1 : flags ≤ 31) (hcap : 11 + (rest.length : Int) ≤ max_len) :
    let js := ([106, 97, 118, 97, 115, 99, 114, 105, 112, 116] : List Int) ++ 58 :: rest
    let da := ([100, 97, 116, 97] : List Int) ++ 58 :: rest
    let fi := ([102, 105, 108, 101] : List Int) ++ 58 :: rest
    let go := ([103, 111, 112, 104, 101, 114] : List Int) ++ 58 :: rest
    let vb := ([118, 98, 115, 99, 114, 105, 112, 116] : List Int) ++ 58 :: rest
    (0 ≤ uri_checked_scan_illegal_typed js 0 (aU8VecLenTyped js) →
      uri_checked_uri_validate_typed js 0 (aU8VecLenTyped js) flags mask max_len = -12) ∧
    (0 ≤ uri_checked_scan_illegal_typed da 0 (aU8VecLenTyped da) →
      uri_checked_uri_validate_typed da 0 (aU8VecLenTyped da) flags mask max_len = -12) ∧
    (0 ≤ uri_checked_scan_illegal_typed fi 0 (aU8VecLenTyped fi) →
      uri_checked_uri_validate_typed fi 0 (aU8VecLenTyped fi) flags mask max_len = -12) ∧
    (0 ≤ uri_checked_scan_illegal_typed go 0 (aU8VecLenTyped go) →
      uri_checked_uri_validate_typed go 0 (aU8VecLenTyped go) flags mask max_len = -12) ∧
    (0 ≤ uri_checked_scan_illegal_typed vb 0 (aU8VecLenTyped vb) →
      uri_checked_uri_validate_typed vb 0 (aU8VecLenTyped vb) flags mask max_len = -12) ∧
    (uri_checked_uri_validate_typed js 0 (aU8VecLenTyped js) flags mask max_len < 0) ∧
    (uri_checked_uri_validate_typed da 0 (aU8VecLenTyped da) flags mask max_len < 0) ∧
    (uri_checked_uri_validate_typed fi 0 (aU8VecLenTyped fi) flags mask max_len < 0) ∧
    (uri_checked_uri_validate_typed go 0 (aU8VecLenTyped go) flags mask max_len < 0) ∧
    (uri_checked_uri_validate_typed vb 0 (aU8VecLenTyped vb) flags mask max_len < 0) := by
  dsimp only
  have hjs_cls : uri_checked_classify_scheme_typed ([106, 97, 118, 97, 115, 99, 114, 105, 112, 116] ++ 58 :: rest) 0 10 = -12 := by
    have hsc := scan_stop_append_left 9 [106, 97, 118, 97, 115, 99, 114, 105, 112, 116] (58 :: rest) 1 10 1 (by omega) (by decide) (by omega)
    have hsc10 : uri_checked_scan_stop_loop_typed ([106, 97, 118, 97, 115, 99, 114, 105, 112, 116] ++ 58 :: rest) 1 10 1 9 (by omega) = 10 :=
      hsc.trans (by simp only [eval_scan_stop_loop_eq]; decide)
    unfold uri_checked_classify_scheme_typed
    have hlen : ¬ ((10 : Int) > aU8VecLenTyped ([106, 97, 118, 97, 115, 99, 114, 105, 112, 116] ++ 58 :: rest)) := by
      rw [u8Len_eq_nat, List.length_append, List.length_cons]; simp; omega
    have hg : ∀ k : Int, 0 ≤ k → k < 10 →
        uri_checked_get_u8_typed ([106, 97, 118, 97, 115, 99, 114, 105, 112, 116] ++ 58 :: rest) k =
          uri_checked_get_u8_typed [106, 97, 118, 97, 115, 99, 114, 105, 112, 116] k :=
      fun k hk0 hk1 => get_u8_append_left [106, 97, 118, 97, 115, 99, 114, 105, 112, 116] (58 :: rest) k hk0 hk1
    simp only [show ¬ ((0 : Int) < 0) by omega, show ¬ ((0 : Int) ≥ 10) by omega, hlen,
               show (0 : Int) + 1 = 1 by omega, show (10 : Int) - 0 = 10 by omega,
               show (10 : Int) - 1 = 9 by omega,
               show (0 : Int) + 2 = 2 by omega, show (0 : Int) + 3 = 3 by omega,
               show (0 : Int) + 4 = 4 by omega, show (0 : Int) + 5 = 5 by omega,
               show (0 : Int) + 6 = 6 by omega, show (0 : Int) + 7 = 7 by omega,
               show (0 : Int) + 8 = 8 by omega, show (0 : Int) + 9 = 9 by omega,
               hsc10, hg 0 (by omega) (by omega), hg 1 (by omega) (by omega), hg 2 (by omega) (by omega),
               hg 3 (by omega) (by omega), hg 4 (by omega) (by omega), hg 5 (by omega) (by omega),
               hg 6 (by omega) (by omega), hg 7 (by omega) (by omega), hg 8 (by omega) (by omega),
               hg 9 (by omega) (by omega), ↓reduceDIte]
    decide
  have hda_cls : uri_checked_classify_scheme_typed ([100, 97, 116, 97] ++ 58 :: rest) 0 4 = -12 := by
    have hsc := scan_stop_append_left 3 [100, 97, 116, 97] (58 :: rest) 1 4 1 (by omega) (by decide) (by omega)
    have hsc4 : uri_checked_scan_stop_loop_typed ([100, 97, 116, 97] ++ 58 :: rest) 1 4 1 3 (by omega) = 4 :=
      hsc.trans (by simp only [eval_scan_stop_loop_eq]; decide)
    unfold uri_checked_classify_scheme_typed
    have hlen : ¬ ((4 : Int) > aU8VecLenTyped ([100, 97, 116, 97] ++ 58 :: rest)) := by
      rw [u8Len_eq_nat, List.length_append, List.length_cons]; simp; omega
    have hg : ∀ k : Int, 0 ≤ k → k < 4 →
        uri_checked_get_u8_typed ([100, 97, 116, 97] ++ 58 :: rest) k =
          uri_checked_get_u8_typed [100, 97, 116, 97] k :=
      fun k hk0 hk1 => get_u8_append_left [100, 97, 116, 97] (58 :: rest) k hk0 hk1
    simp only [show ¬ ((0 : Int) < 0) by omega, show ¬ ((0 : Int) ≥ 4) by omega, hlen,
               show (0 : Int) + 1 = 1 by omega, show (4 : Int) - 0 = 4 by omega,
               show (4 : Int) - 1 = 3 by omega,
               show (0 : Int) + 2 = 2 by omega, show (0 : Int) + 3 = 3 by omega,
               hsc4, hg 0 (by omega) (by omega), hg 1 (by omega) (by omega),
               hg 2 (by omega) (by omega), hg 3 (by omega) (by omega),
               show uri_checked_ascii_alpha_p_typed (uri_checked_get_u8_typed [100, 97, 116, 97] 0) = true by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [100, 97, 116, 97] 0) = 100 by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [100, 97, 116, 97] 1) = 97 by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [100, 97, 116, 97] 2) = 116 by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [100, 97, 116, 97] 3) = 97 by decide,
               Bool.not_true, Bool.false_eq_true, show ¬ ((4 : Int) < 4) by omega,
               decide_true, decide_false, Bool.true_and, Bool.false_and, ↓reduceDIte]
    decide
  have hfi_cls : uri_checked_classify_scheme_typed ([102, 105, 108, 101] ++ 58 :: rest) 0 4 = -12 := by
    have hsc := scan_stop_append_left 3 [102, 105, 108, 101] (58 :: rest) 1 4 1 (by omega) (by decide) (by omega)
    have hsc4 : uri_checked_scan_stop_loop_typed ([102, 105, 108, 101] ++ 58 :: rest) 1 4 1 3 (by omega) = 4 :=
      hsc.trans (by simp only [eval_scan_stop_loop_eq]; decide)
    unfold uri_checked_classify_scheme_typed
    have hlen : ¬ ((4 : Int) > aU8VecLenTyped ([102, 105, 108, 101] ++ 58 :: rest)) := by
      rw [u8Len_eq_nat, List.length_append, List.length_cons]; simp; omega
    have hg : ∀ k : Int, 0 ≤ k → k < 4 →
        uri_checked_get_u8_typed ([102, 105, 108, 101] ++ 58 :: rest) k =
          uri_checked_get_u8_typed [102, 105, 108, 101] k :=
      fun k hk0 hk1 => get_u8_append_left [102, 105, 108, 101] (58 :: rest) k hk0 hk1
    simp only [show ¬ ((0 : Int) < 0) by omega, show ¬ ((0 : Int) ≥ 4) by omega, hlen,
               show (0 : Int) + 1 = 1 by omega, show (4 : Int) - 0 = 4 by omega,
               show (4 : Int) - 1 = 3 by omega,
               show (0 : Int) + 2 = 2 by omega, show (0 : Int) + 3 = 3 by omega,
               hsc4, hg 0 (by omega) (by omega), hg 1 (by omega) (by omega),
               hg 2 (by omega) (by omega), hg 3 (by omega) (by omega),
               show uri_checked_ascii_alpha_p_typed (uri_checked_get_u8_typed [102, 105, 108, 101] 0) = true by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [102, 105, 108, 101] 0) = 102 by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [102, 105, 108, 101] 1) = 105 by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [102, 105, 108, 101] 2) = 108 by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [102, 105, 108, 101] 3) = 101 by decide,
               Bool.not_true, Bool.false_eq_true, show ¬ ((4 : Int) < 4) by omega,
               decide_true, decide_false, Bool.true_and, Bool.false_and, ↓reduceDIte]
    decide
  have hgo_cls : uri_checked_classify_scheme_typed ([103, 111, 112, 104, 101, 114] ++ 58 :: rest) 0 6 = -12 := by
    have hsc := scan_stop_append_left 5 [103, 111, 112, 104, 101, 114] (58 :: rest) 1 6 1 (by omega) (by decide) (by omega)
    have hsc6 : uri_checked_scan_stop_loop_typed ([103, 111, 112, 104, 101, 114] ++ 58 :: rest) 1 6 1 5 (by omega) = 6 :=
      hsc.trans (by simp only [eval_scan_stop_loop_eq]; decide)
    unfold uri_checked_classify_scheme_typed
    have hlen : ¬ ((6 : Int) > aU8VecLenTyped ([103, 111, 112, 104, 101, 114] ++ 58 :: rest)) := by
      rw [u8Len_eq_nat, List.length_append, List.length_cons]; simp; omega
    have hg : ∀ k : Int, 0 ≤ k → k < 6 →
        uri_checked_get_u8_typed ([103, 111, 112, 104, 101, 114] ++ 58 :: rest) k =
          uri_checked_get_u8_typed [103, 111, 112, 104, 101, 114] k :=
      fun k hk0 hk1 => get_u8_append_left [103, 111, 112, 104, 101, 114] (58 :: rest) k hk0 hk1
    simp only [show ¬ ((0 : Int) < 0) by omega, show ¬ ((0 : Int) ≥ 6) by omega, hlen,
               show (0 : Int) + 1 = 1 by omega, show (6 : Int) - 0 = 6 by omega,
               show (6 : Int) - 1 = 5 by omega,
               show (0 : Int) + 2 = 2 by omega, show (0 : Int) + 3 = 3 by omega,
               show (0 : Int) + 4 = 4 by omega, show (0 : Int) + 5 = 5 by omega,
               hsc6, hg 0 (by omega) (by omega), hg 1 (by omega) (by omega),
               hg 2 (by omega) (by omega), hg 3 (by omega) (by omega),
               hg 4 (by omega) (by omega), hg 5 (by omega) (by omega),
               show uri_checked_ascii_alpha_p_typed (uri_checked_get_u8_typed [103, 111, 112, 104, 101, 114] 0) = true by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [103, 111, 112, 104, 101, 114] 0) = 103 by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [103, 111, 112, 104, 101, 114] 1) = 111 by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [103, 111, 112, 104, 101, 114] 2) = 112 by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [103, 111, 112, 104, 101, 114] 3) = 104 by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [103, 111, 112, 104, 101, 114] 4) = 101 by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [103, 111, 112, 104, 101, 114] 5) = 114 by decide,
               Bool.not_true, Bool.false_eq_true, show ¬ ((6 : Int) < 6) by omega,
               show ¬ ((6 : Int) = 5) by omega,
               decide_true, decide_false, Bool.true_and, Bool.false_and, ↓reduceDIte]
    decide
  have hvb_cls : uri_checked_classify_scheme_typed ([118, 98, 115, 99, 114, 105, 112, 116] ++ 58 :: rest) 0 8 = -12 := by
    have hsc := scan_stop_append_left 7 [118, 98, 115, 99, 114, 105, 112, 116] (58 :: rest) 1 8 1 (by omega) (by decide) (by omega)
    have hsc8 : uri_checked_scan_stop_loop_typed ([118, 98, 115, 99, 114, 105, 112, 116] ++ 58 :: rest) 1 8 1 7 (by omega) = 8 :=
      hsc.trans (by simp only [eval_scan_stop_loop_eq]; decide)
    unfold uri_checked_classify_scheme_typed
    have hlen : ¬ ((8 : Int) > aU8VecLenTyped ([118, 98, 115, 99, 114, 105, 112, 116] ++ 58 :: rest)) := by
      rw [u8Len_eq_nat, List.length_append, List.length_cons]; simp; omega
    have hg : ∀ k : Int, 0 ≤ k → k < 8 →
        uri_checked_get_u8_typed ([118, 98, 115, 99, 114, 105, 112, 116] ++ 58 :: rest) k =
          uri_checked_get_u8_typed [118, 98, 115, 99, 114, 105, 112, 116] k :=
      fun k hk0 hk1 => get_u8_append_left [118, 98, 115, 99, 114, 105, 112, 116] (58 :: rest) k hk0 hk1
    simp only [show ¬ ((0 : Int) < 0) by omega, show ¬ ((0 : Int) ≥ 8) by omega, hlen,
               show (0 : Int) + 1 = 1 by omega, show (8 : Int) - 0 = 8 by omega,
               show (8 : Int) - 1 = 7 by omega,
               show (0 : Int) + 2 = 2 by omega, show (0 : Int) + 3 = 3 by omega,
               show (0 : Int) + 4 = 4 by omega, show (0 : Int) + 5 = 5 by omega,
               show (0 : Int) + 6 = 6 by omega, show (0 : Int) + 7 = 7 by omega,
               hsc8, hg 0 (by omega) (by omega), hg 1 (by omega) (by omega),
               hg 2 (by omega) (by omega), hg 3 (by omega) (by omega),
               hg 4 (by omega) (by omega), hg 5 (by omega) (by omega),
               hg 6 (by omega) (by omega), hg 7 (by omega) (by omega),
               show uri_checked_ascii_alpha_p_typed (uri_checked_get_u8_typed [118, 98, 115, 99, 114, 105, 112, 116] 0) = true by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [118, 98, 115, 99, 114, 105, 112, 116] 0) = 118 by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [118, 98, 115, 99, 114, 105, 112, 116] 1) = 98 by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [118, 98, 115, 99, 114, 105, 112, 116] 2) = 115 by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [118, 98, 115, 99, 114, 105, 112, 116] 3) = 99 by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [118, 98, 115, 99, 114, 105, 112, 116] 4) = 114 by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [118, 98, 115, 99, 114, 105, 112, 116] 5) = 105 by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [118, 98, 115, 99, 114, 105, 112, 116] 6) = 112 by decide,
               show uri_checked_ascii_lower_typed (uri_checked_get_u8_typed [118, 98, 115, 99, 114, 105, 112, 116] 7) = 116 by decide,
               Bool.not_true, Bool.false_eq_true, show ¬ ((8 : Int) < 8) by omega,
               show ¬ ((8 : Int) = 5) by omega, show ¬ ((8 : Int) = 6) by omega,
               decide_true, decide_false, Bool.true_and, Bool.false_and, ↓reduceDIte]
    decide
  have hjs := dangerous_prefix_universal_core [106, 97, 118, 97, 115, 99, 114, 105, 112, 116] rest flags mask max_len hf0 hf1
    (by simp [List.length_append]; omega) (by decide)
    (fun j hj0 hj1 => by
      have hc : j = 0 ∨ j = 1 ∨ j = 2 ∨ j = 3 ∨ j = 4 ∨ j = 5 ∨ j = 6 ∨ j = 7 ∨ j = 8 ∨ j = 9 := by simp at hj1; omega
      rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide)
    hjs_cls
  have hda := dangerous_prefix_universal_core [100, 97, 116, 97] rest flags mask max_len hf0 hf1
    (by simp [List.length_append]; omega) (by decide)
    (fun j hj0 hj1 => by
      have hc : j = 0 ∨ j = 1 ∨ j = 2 ∨ j = 3 := by simp at hj1; omega
      rcases hc with rfl | rfl | rfl | rfl <;> decide)
    hda_cls
  have hfi := dangerous_prefix_universal_core [102, 105, 108, 101] rest flags mask max_len hf0 hf1
    (by simp [List.length_append]; omega) (by decide)
    (fun j hj0 hj1 => by
      have hc : j = 0 ∨ j = 1 ∨ j = 2 ∨ j = 3 := by simp at hj1; omega
      rcases hc with rfl | rfl | rfl | rfl <;> decide)
    hfi_cls
  have hgo := dangerous_prefix_universal_core [103, 111, 112, 104, 101, 114] rest flags mask max_len hf0 hf1
    (by simp [List.length_append]; omega) (by decide)
    (fun j hj0 hj1 => by
      have hc : j = 0 ∨ j = 1 ∨ j = 2 ∨ j = 3 ∨ j = 4 ∨ j = 5 := by simp at hj1; omega
      rcases hc with rfl | rfl | rfl | rfl | rfl | rfl <;> decide)
    hgo_cls
  have hvb := dangerous_prefix_universal_core [118, 98, 115, 99, 114, 105, 112, 116] rest flags mask max_len hf0 hf1
    (by simp [List.length_append]; omega) (by decide)
    (fun j hj0 hj1 => by
      have hc : j = 0 ∨ j = 1 ∨ j = 2 ∨ j = 3 ∨ j = 4 ∨ j = 5 ∨ j = 6 ∨ j = 7 := by simp at hj1; omega
      rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide)
    hvb_cls
  refine ⟨hjs.1, hda.1, hfi.1, hgo.1, hvb.1,
          by rcases hjs.2 with h | h <;> omega,
          by rcases hda.2 with h | h <;> omega,
          by rcases hfi.2 with h | h <;> omega,
          by rcases hgo.2 with h | h <;> omega,
          by rcases hvb.2 with h | h <;> omega⟩

/-- Concrete Mixed-Case Dangerous-Scheme End-to-End Witnesses (for ALL `mask : Int`,
    ALL valid `flags`, and sufficient `max-uri-len`, complementing the universal theorems
    `uri_dangerous_scheme_universal` and `uri_dangerous_scheme_prefix_impossibility`). -/
theorem uri_dangerous_scheme_impossibility (flags mask max_len : Int)
    (hf0 : 0 ≤ flags) (hf1 : flags ≤ 31) (hcap : 64 ≤ max_len) :
    uri_checked_uri_validate_typed ([106, 97, 118, 97, 115, 99, 114, 105, 112, 116, 58, 97, 108, 101, 114, 116, 40, 49, 41] : List Int) 0 19 flags mask max_len = -12 ∧
    uri_checked_uri_validate_typed ([74, 97, 86, 97, 83, 99, 82, 105, 80, 116, 58, 97, 108, 101, 114, 116, 40, 49, 41] : List Int) 0 19 flags mask max_len = -12 ∧
    uri_checked_uri_validate_typed ([100, 97, 116, 97, 58, 116, 101, 120, 116, 47, 104, 116, 109, 108, 44, 104, 105] : List Int) 0 17 flags mask max_len = -12 ∧
    uri_checked_uri_validate_typed ([68, 65, 84, 65, 58, 116, 101, 120, 116, 47, 112, 108, 97, 105, 110, 44, 120] : List Int) 0 17 flags mask max_len = -12 ∧
    uri_checked_uri_validate_typed ([102, 105, 108, 101, 58, 47, 47, 47, 101, 116, 99, 47, 112, 97, 115, 115, 119, 100] : List Int) 0 18 flags mask max_len = -12 ∧
    uri_checked_uri_validate_typed ([70, 105, 76, 101, 58, 47, 47, 47, 101, 116, 99, 47, 112, 97, 115, 115, 119, 100] : List Int) 0 18 flags mask max_len = -12 ∧
    uri_checked_uri_validate_typed ([103, 111, 112, 104, 101, 114, 58, 47, 47, 49, 50, 55, 46, 48, 46, 48, 46, 49, 58, 55, 48, 47] : List Int) 0 22 flags mask max_len = -12 ∧
    uri_checked_uri_validate_typed ([71, 79, 80, 72, 69, 82, 58, 47, 47, 49, 50, 55, 46, 48, 46, 48, 46, 49, 58, 55, 48, 47] : List Int) 0 22 flags mask max_len = -12 ∧
    uri_checked_uri_validate_typed ([118, 98, 115, 99, 114, 105, 112, 116, 58, 109, 115, 103, 98, 111, 120, 40, 49, 41] : List Int) 0 18 flags mask max_len = -12 ∧
    uri_checked_uri_validate_typed ([86, 98, 83, 99, 82, 105, 80, 116, 58, 109, 115, 103, 98, 111, 120, 40, 49, 41] : List Int) 0 18 flags mask max_len = -12 := by
  refine ⟨dangerous_uri_returns_neg12 ([106, 97, 118, 97, 115, 99, 114, 105, 112, 116, 58, 97, 108, 101, 114, 116, 40, 49, 41] : List Int) 10 (by decide) (by simp only [eval_scan_illegal_eq]; decide) (by simp only [eval_find_colon_eq]; decide) (by omega) (by simp only [eval_classify_scheme_eq]; decide) flags mask max_len hf0 hf1 (by dsimp [aU8VecLenTyped]; omega),
          dangerous_uri_returns_neg12 ([74, 97, 86, 97, 83, 99, 82, 105, 80, 116, 58, 97, 108, 101, 114, 116, 40, 49, 41] : List Int) 10 (by decide) (by simp only [eval_scan_illegal_eq]; decide) (by simp only [eval_find_colon_eq]; decide) (by omega) (by simp only [eval_classify_scheme_eq]; decide) flags mask max_len hf0 hf1 (by dsimp [aU8VecLenTyped]; omega),
          dangerous_uri_returns_neg12 ([100, 97, 116, 97, 58, 116, 101, 120, 116, 47, 104, 116, 109, 108, 44, 104, 105] : List Int) 4 (by decide) (by simp only [eval_scan_illegal_eq]; decide) (by simp only [eval_find_colon_eq]; decide) (by omega) (by simp only [eval_classify_scheme_eq]; decide) flags mask max_len hf0 hf1 (by dsimp [aU8VecLenTyped]; omega),
          dangerous_uri_returns_neg12 ([68, 65, 84, 65, 58, 116, 101, 120, 116, 47, 112, 108, 97, 105, 110, 44, 120] : List Int) 4 (by decide) (by simp only [eval_scan_illegal_eq]; decide) (by simp only [eval_find_colon_eq]; decide) (by omega) (by simp only [eval_classify_scheme_eq]; decide) flags mask max_len hf0 hf1 (by dsimp [aU8VecLenTyped]; omega),
          dangerous_uri_returns_neg12 ([102, 105, 108, 101, 58, 47, 47, 47, 101, 116, 99, 47, 112, 97, 115, 115, 119, 100] : List Int) 4 (by decide) (by simp only [eval_scan_illegal_eq]; decide) (by simp only [eval_find_colon_eq]; decide) (by omega) (by simp only [eval_classify_scheme_eq]; decide) flags mask max_len hf0 hf1 (by dsimp [aU8VecLenTyped]; omega),
          dangerous_uri_returns_neg12 ([70, 105, 76, 101, 58, 47, 47, 47, 101, 116, 99, 47, 112, 97, 115, 115, 119, 100] : List Int) 4 (by decide) (by simp only [eval_scan_illegal_eq]; decide) (by simp only [eval_find_colon_eq]; decide) (by omega) (by simp only [eval_classify_scheme_eq]; decide) flags mask max_len hf0 hf1 (by dsimp [aU8VecLenTyped]; omega),
          dangerous_uri_returns_neg12 ([103, 111, 112, 104, 101, 114, 58, 47, 47, 49, 50, 55, 46, 48, 46, 48, 46, 49, 58, 55, 48, 47] : List Int) 6 (by decide) (by simp only [eval_scan_illegal_eq]; decide) (by simp only [eval_find_colon_eq]; decide) (by omega) (by simp only [eval_classify_scheme_eq]; decide) flags mask max_len hf0 hf1 (by dsimp [aU8VecLenTyped]; omega),
          dangerous_uri_returns_neg12 ([71, 79, 80, 72, 69, 82, 58, 47, 47, 49, 50, 55, 46, 48, 46, 48, 46, 49, 58, 55, 48, 47] : List Int) 6 (by decide) (by simp only [eval_scan_illegal_eq]; decide) (by simp only [eval_find_colon_eq]; decide) (by omega) (by simp only [eval_classify_scheme_eq]; decide) flags mask max_len hf0 hf1 (by dsimp [aU8VecLenTyped]; omega),
          dangerous_uri_returns_neg12 ([118, 98, 115, 99, 114, 105, 112, 116, 58, 109, 115, 103, 98, 111, 120, 40, 49, 41] : List Int) 8 (by decide) (by simp only [eval_scan_illegal_eq]; decide) (by simp only [eval_find_colon_eq]; decide) (by omega) (by simp only [eval_classify_scheme_eq]; decide) flags mask max_len hf0 hf1 (by dsimp [aU8VecLenTyped]; omega),
          dangerous_uri_returns_neg12 ([86, 98, 83, 99, 82, 105, 80, 116, 58, 109, 115, 103, 98, 111, 120, 40, 49, 41] : List Int) 8 (by decide) (by simp only [eval_scan_illegal_eq]; decide) (by simp only [eval_find_colon_eq]; decide) (by omega) (by simp only [eval_classify_scheme_eq]; decide) flags mask max_len hf0 hf1 (by dsimp [aU8VecLenTyped]; omega)⟩

/-! ## Section 4: Strict IPv4, IPv6, DNS LDH Hostname & Port Soundness -/

/-- Strict IPv4 dotted-quad soundness: accepts canonical `0..255` 4-octet addresses and rejects
    octal/leading zeros (`01`, `00`), out-of-range octets (`256`), wrong octet counts, and non-digits. -/
theorem uri_ipv4_strict_sound :
    uri_checked_uri_ipv4_valid_p_typed ([48, 46, 48, 46, 48, 46, 48] : List Int) 0 7 = true ∧
    uri_checked_uri_ipv4_valid_p_typed ([49, 50, 55, 46, 48, 46, 48, 46, 49] : List Int) 0 9 = true ∧
    uri_checked_uri_ipv4_valid_p_typed ([49, 57, 50, 46, 49, 54, 56, 46, 49, 46, 49] : List Int) 0 11 = true ∧
    uri_checked_uri_ipv4_valid_p_typed ([50, 53, 53, 46, 50, 53, 53, 46, 50, 53, 53, 46, 50, 53, 53] : List Int) 0 15 = true ∧
    uri_checked_uri_ipv4_valid_p_typed ([48, 49, 46, 50, 46, 51, 46, 52] : List Int) 0 8 = false ∧
    uri_checked_uri_ipv4_valid_p_typed ([49, 50, 55, 46, 48, 46, 48, 46, 48, 49] : List Int) 0 10 = false ∧
    uri_checked_uri_ipv4_valid_p_typed ([48, 48, 46, 48, 46, 48, 46, 48] : List Int) 0 8 = false ∧
    uri_checked_uri_ipv4_valid_p_typed ([50, 53, 54, 46, 48, 46, 48, 46, 49] : List Int) 0 9 = false ∧
    uri_checked_uri_ipv4_valid_p_typed ([49, 46, 50, 46, 51, 46, 57, 57, 57] : List Int) 0 9 = false ∧
    uri_checked_uri_ipv4_valid_p_typed ([49, 50, 55, 46, 48, 46, 49] : List Int) 0 7 = false ∧
    uri_checked_uri_ipv4_valid_p_typed ([49, 46, 50, 46, 51, 46, 52, 46, 53] : List Int) 0 9 = false ∧
    uri_checked_uri_ipv4_valid_p_typed ([46, 49, 46, 50, 46, 51, 46, 52] : List Int) 0 8 = false ∧
    uri_checked_uri_ipv4_valid_p_typed ([49, 46, 50, 46, 51, 46, 52, 46] : List Int) 0 8 = false ∧
    uri_checked_uri_ipv4_valid_p_typed ([49, 46, 50, 46, 46, 52] : List Int) 0 6 = false ∧
    uri_checked_uri_ipv4_valid_p_typed ([49, 50, 55, 46, 48, 46, 48, 46, 97] : List Int) 0 9 = false ∧
    uri_checked_uri_ipv4_valid_p_typed ([49, 50, 55, 46, 48, 46, 48, 46, 49] : List Int) (-1) 9 = false := by
  unfold uri_checked_uri_ipv4_valid_p_typed
  simp -zeta -zetaDelta only [eval_ipv4_loop_eq]
  decide

/-- Strict RFC 3986 Section 3.2.2 IPv6 soundness: accepts full 8-group, single-`::`, and
    embedded-IPv4 forms; rejects double-`::`, triple-`:::`, wrong group counts, 5-hex groups,
    dangling colons, zone IDs (`%eth0`), and octal embedded IPv4. -/
theorem uri_ipv6_strict_sound :
    uri_checked_uri_ipv6_valid_p_typed ([58, 58] : List Int) 0 2 = true ∧
    uri_checked_uri_ipv6_valid_p_typed ([58, 58, 49] : List Int) 0 3 = true ∧
    uri_checked_uri_ipv6_valid_p_typed ([102, 101, 56, 48, 58, 58] : List Int) 0 6 = true ∧
    uri_checked_uri_ipv6_valid_p_typed ([50, 48, 48, 49, 58, 100, 98, 56, 58, 58, 49] : List Int) 0 11 = true ∧
    uri_checked_uri_ipv6_valid_p_typed ([49, 58, 50, 58, 51, 58, 52, 58, 53, 58, 54, 58, 55, 58, 56] : List Int) 0 15 = true ∧
    uri_checked_uri_ipv6_valid_p_typed ([58, 58, 102, 102, 102, 102, 58, 49, 57, 50, 46, 48, 46, 50, 46, 49, 50, 56] : List Int) 0 18 = true ∧
    uri_checked_uri_ipv6_valid_p_typed ([48, 58, 48, 58, 48, 58, 48, 58, 48, 58, 102, 102, 102, 102, 58, 49, 57, 50, 46, 48, 46, 50, 46, 49, 50, 56] : List Int) 0 26 = true ∧
    uri_checked_uri_ipv6_valid_p_typed ([49, 58, 58, 50, 58, 58, 51] : List Int) 0 7 = false ∧
    uri_checked_uri_ipv6_valid_p_typed ([58, 58, 58] : List Int) 0 3 = false ∧
    uri_checked_uri_ipv6_valid_p_typed ([49, 58, 58, 58, 50] : List Int) 0 5 = false ∧
    uri_checked_uri_ipv6_valid_p_typed ([58, 49, 58, 50, 58, 51, 58, 52, 58, 53, 58, 54, 58, 55] : List Int) 0 14 = false ∧
    uri_checked_uri_ipv6_valid_p_typed ([58, 49, 49, 58, 50, 58, 51, 58, 52, 58, 53, 58, 54, 58, 55] : List Int) 0 15 = false ∧
    uri_checked_uri_ipv6_valid_p_typed ([49, 58, 50, 58, 51, 58, 52, 58, 53, 58, 54, 58, 55, 58] : List Int) 0 14 = false ∧
    uri_checked_uri_ipv6_valid_p_typed ([49, 58, 50, 58, 51, 58, 52, 58, 53, 58, 54, 58, 55] : List Int) 0 13 = false ∧
    uri_checked_uri_ipv6_valid_p_typed ([49, 58, 50, 58, 51, 58, 52, 58, 53, 58, 54, 58, 55, 58, 56, 58, 57] : List Int) 0 17 = false ∧
    uri_checked_uri_ipv6_valid_p_typed ([49, 58, 50, 58, 51, 58, 52, 58, 53, 58, 54, 58, 55, 58, 58, 56] : List Int) 0 16 = false ∧
    uri_checked_uri_ipv6_valid_p_typed ([49, 58, 50, 58, 51, 58, 52, 58, 53, 58, 54, 58, 58, 49, 57, 50, 46, 48, 46, 50, 46, 49, 50, 56] : List Int) 0 24 = false ∧
    uri_checked_uri_ipv6_valid_p_typed ([49, 50, 51, 52, 53, 58, 58, 49] : List Int) 0 8 = false ∧
    uri_checked_uri_ipv6_valid_p_typed ([102, 101, 56, 48, 58, 58, 49, 37, 101, 116, 104, 48] : List Int) 0 12 = false ∧
    uri_checked_uri_ipv6_valid_p_typed ([58, 58, 102, 102, 102, 102, 58, 48, 49, 46, 50, 46, 51, 46, 52] : List Int) 0 15 = false ∧
    uri_checked_uri_ipv6_valid_p_typed ([] : List Int) 0 0 = false := by
  unfold uri_checked_uri_ipv6_valid_p_typed
  simp -zeta -zetaDelta only [eval_ipv6_loop_eq]
  decide

/-- Strict DNS LDH hostname soundness (`1..253` bytes, labels `1..63`, no leading/trailing `-`,
    no empty labels, non-numeric final label blocking `0x7f.0.0.1` SSRF tricks). -/
theorem uri_hostname_ldh_strict_sound :
    uri_checked_uri_hostname_ldh_valid_p_typed ([101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109] : List Int) 0 11 = true ∧
    uri_checked_uri_hostname_ldh_valid_p_typed ([97, 45, 49, 46, 98, 50, 46, 101, 120, 97, 109, 112, 108, 101, 46, 111, 114, 103] : List Int) 0 18 = true ∧
    uri_checked_uri_hostname_ldh_valid_p_typed ([108, 111, 99, 97, 108, 104, 111, 115, 116] : List Int) 0 9 = true ∧
    uri_checked_uri_hostname_ldh_valid_p_typed ([] : List Int) 0 0 = false ∧
    uri_checked_uri_hostname_ldh_valid_p_typed ([45, 98, 97, 100, 46, 99, 111, 109] : List Int) 0 8 = false ∧
    uri_checked_uri_hostname_ldh_valid_p_typed ([98, 97, 100, 45, 46, 99, 111, 109] : List Int) 0 8 = false ∧
    uri_checked_uri_hostname_ldh_valid_p_typed ([97, 46, 46, 98, 46, 99, 111, 109] : List Int) 0 8 = false ∧
    uri_checked_uri_hostname_ldh_valid_p_typed ([46, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109] : List Int) 0 12 = false ∧
    uri_checked_uri_hostname_ldh_valid_p_typed ([101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 46] : List Int) 0 12 = false ∧
    uri_checked_uri_hostname_ldh_valid_p_typed ([48, 120, 55, 102, 46, 48, 46, 48, 46, 49] : List Int) 0 10 = false ∧
    uri_checked_uri_hostname_ldh_valid_p_typed ([102, 111, 111, 46, 49, 50, 51] : List Int) 0 7 = false ∧
    uri_checked_uri_hostname_ldh_valid_p_typed ([98, 97, 100, 95, 104, 111, 115, 116, 46, 99, 111, 109] : List Int) 0 12 = false := by
  unfold uri_checked_uri_hostname_ldh_valid_p_typed
  simp -zeta -zetaDelta only [eval_ldh_loop_eq]
  decide

/-- Strict port validator soundness: exact decimal `1..65535`, rejecting empty, `0`,
    leading-zero `080`, `65536`, non-digits, and `> 5` digits with `-9`. -/
theorem uri_port_strict_sound :
    uri_checked_validate_port_typed ([49] : List Int) 0 1 = 1 ∧
    uri_checked_validate_port_typed ([56, 48] : List Int) 0 2 = 80 ∧
    uri_checked_validate_port_typed ([52, 52, 51] : List Int) 0 3 = 443 ∧
    uri_checked_validate_port_typed ([56, 52, 52, 51] : List Int) 0 4 = 8443 ∧
    uri_checked_validate_port_typed ([54, 53, 53, 51, 53] : List Int) 0 5 = 65535 ∧
    uri_checked_validate_port_typed ([] : List Int) 0 0 = -9 ∧
    uri_checked_validate_port_typed ([48] : List Int) 0 1 = -9 ∧
    uri_checked_validate_port_typed ([48, 56, 48] : List Int) 0 3 = -9 ∧
    uri_checked_validate_port_typed ([54, 53, 53, 51, 54] : List Int) 0 5 = -9 ∧
    uri_checked_validate_port_typed ([49, 48, 48, 48, 48, 48] : List Int) 0 6 = -9 ∧
    uri_checked_validate_port_typed ([56, 48, 97] : List Int) 0 3 = -9 := by
  unfold uri_checked_validate_port_typed
  simp -zeta -zetaDelta only [eval_parse_port_loop_eq]
  decide

/-! ## Section 5: Universal Anti-`@`-SSRF, Path-Traversal, Mandatory-`//`, & Ambiguous-Host Theorems -/

private theorem find_byte_loop_finds_nat (k : Nat) :
    ∀ (buf : List Int) (i ed ch j : Int),
      0 ≤ i → i ≤ j → j < ed → j < i + ↑k →
      uri_checked_get_u8_typed buf j = ch →
      i ≤ uri_checked_find_byte_loop_typed buf i ed ch (↑k) (by omega) ∧
      uri_checked_find_byte_loop_typed buf i ed ch (↑k) (by omega) ≤ j := by
  induction k with
  | zero => intro _ _ _ _ _ _ _ _ h _; omega
  | succ m ih =>
    intro buf i ed ch j hi0 hij hje hjk hch
    rw [uri_checked_find_byte_loop_typed.eq_def]
    simp only [show ¬ (i ≥ ed) by omega, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte]
    by_cases hhit : uri_checked_get_u8_typed buf i = ch
    · simp only [hhit, ↓reduceDIte]; omega
    · simp only [hhit, ↓reduceDIte, show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      have hne : j ≠ i := by intro heq; subst heq; exact hhit hch
      have hrec := ih buf (i + 1) ed ch j (by omega) (by omega) hje (by omega) hch
      omega

private theorem find_byte_finds (buf : List Int) (pos ed ch j : Int)
    (hpos : 0 ≤ pos) (hj0 : pos ≤ j) (hj1 : j < ed)
    (hch : uri_checked_get_u8_typed buf j = ch) :
    pos ≤ uri_checked_find_byte_typed buf pos ed ch ∧
    uri_checked_find_byte_typed buf pos ed ch ≤ j := by
  have hnot : (decide (pos < 0) || decide (pos > ed)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  unfold uri_checked_find_byte_typed
  simp only [hnot, Bool.false_eq_true, ↓reduceDIte]
  obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le (show 0 ≤ ed - pos by omega)
  have h := find_byte_loop_finds_nat k buf pos ed ch j hpos hj0 hj1 (by omega) hch
  simpa only [hk] using h

/-- TRUE UNIVERSAL `@`-Userinfo SSRF Impossibility Theorem:
    1. For ANY buffer `buf`, `0 ≤ a_start ≤ at_pos < find-auth buf a_start ed` with `buf[at_pos] = 64` (`'@'`),
       ANY `flags` with `FLAG-REJECT-USERINFO = 1` set, and ANY `meta` (`len ≥ 12`),
       `validate-authority-into` ALWAYS returns `-6`!
    2. For ANY buffer with TWO `@` bytes inside authority (`a_start ≤ at1 < at2 < a_end`),
       `validate-authority-into` ALWAYS returns `-6` for EVERY `flags : Int` (even `flags = 0`)! -/
theorem uri_userinfo_at_ssrf_universal (buf : List Int) (sid colon a_start ed flags : Int)
    (m : List Int) (hm : 12 ≤ aI64VecLenTyped m) (has0 : 0 ≤ a_start) :
    (∀ at_pos : Int, a_start ≤ at_pos → at_pos < uri_checked_find_auth_typed buf a_start ed →
      uri_checked_get_u8_typed buf at_pos = 64 →
      uri_checked_flag_set_p_typed flags 1 = true →
      uri_checked_uri_meta_rc_typed
        (uri_checked_validate_authority_into_typed buf sid colon a_start ed flags m) = -6) ∧
    (∀ at1 at2 : Int, a_start ≤ at1 → at1 < at2 → at2 < uri_checked_find_auth_typed buf a_start ed →
      uri_checked_get_u8_typed buf at1 = 64 → uri_checked_get_u8_typed buf at2 = 64 →
      uri_checked_uri_meta_rc_typed
        (uri_checked_validate_authority_into_typed buf sid colon a_start ed flags m) = -6) := by
  constructor
  · intro at_pos h0 h1 h64 hf1
    have hfb := find_byte_finds buf a_start (uri_checked_find_auth_typed buf a_start ed) 64 at_pos has0 h0 h1 h64
    have hv : uri_checked_validate_authority_into_typed buf sid colon a_start ed flags m =
        uri_checked_meta_fail_typed m (-6) := by
      unfold uri_checked_validate_authority_into_typed
      dsimp only
      simp -zeta -zetaDelta only [show uri_checked_find_byte_typed buf a_start (uri_checked_find_auth_typed buf a_start ed) 64 ≥ 0 by omega,
                 hf1, ↓reduceDIte]
    rw [hv]; exact meta_fail_rc m hm (-6)
  · intro at1 at2 h0 h12 h2 h64_1 h64_2
    have hfb1 := find_byte_finds buf a_start (uri_checked_find_auth_typed buf a_start ed) 64 at1 has0 h0 (by omega) h64_1
    have hfb2 := find_byte_finds buf (uri_checked_find_byte_typed buf a_start (uri_checked_find_auth_typed buf a_start ed) 64 + 1)
      (uri_checked_find_auth_typed buf a_start ed) 64 at2 (by omega) (by omega) h2 h64_2
    have hap0 : uri_checked_find_byte_typed buf a_start (uri_checked_find_auth_typed buf a_start ed) 64 ≥ 0 := by omega
    have hap2 : uri_checked_find_byte_typed buf (uri_checked_find_byte_typed buf a_start (uri_checked_find_auth_typed buf a_start ed) 64 + 1)
        (uri_checked_find_auth_typed buf a_start ed) 64 ≥ 0 := by omega
    by_cases hf1 : uri_checked_flag_set_p_typed flags 1 = true
    · have hv : uri_checked_validate_authority_into_typed buf sid colon a_start ed flags m =
          uri_checked_meta_fail_typed m (-6) := by
        unfold uri_checked_validate_authority_into_typed
        dsimp only
        simp -zeta -zetaDelta only [hap0, hf1, ↓reduceDIte]
      rw [hv]; exact meta_fail_rc m hm (-6)
    · have hv : uri_checked_validate_authority_into_typed buf sid colon a_start ed flags m =
          uri_checked_meta_fail_typed m (-6) := by
        unfold uri_checked_validate_authority_into_typed
        dsimp only
        simp -zeta -zetaDelta only [hap0, hf1, Bool.false_eq_true, hap2, decide_true, ↓reduceDIte]
      rw [hv]; exact meta_fail_rc m hm (-6)

/-- Concrete End-to-End Anti-`@`-Confusion SSRF Witnesses (for ALL `f : Fin 32` with bit 0 set,
    plus double-`@` and allowed userinfo at `flags = 0`, complementing `uri_userinfo_at_ssrf_universal`). -/
theorem uri_userinfo_at_ssrf_impossibility :
    (∀ f : Fin 32, f.val % 2 = 1 →
      uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 103, 111, 111, 100, 46, 99, 111, 109, 64, 101, 118, 105, 108, 46, 99, 111, 109, 47] : List Int) 0 26 (Int.ofNat f.val) 63 1024 = -6) ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 97, 64, 98, 64, 101, 118, 105, 108, 46, 99, 111, 109, 47] : List Int) 0 21 0 63 1024 = -6 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 117, 115, 101, 114, 58, 112, 97, 115, 115, 64, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47] : List Int) 0 30 0 63 1024 = 2 := by
  simp only [eval_uri_validate_eq]; decide

/-- TRUE UNIVERSAL Path-Traversal Segment Impossibility Theorem:
    1. For ANY buffer `buf`, segment start `s < ed`, and `flags` with `FLAG-NO-DOT-SEGMENTS = 8` set,
       whenever `scan-path-seg` returns `res ≥ 0` and `path-seg-dot? buf s (res / 2) = true`,
       BOTH `validate-path-step` AND `validate-path-loop` (for ANY `rem ≥ 1`) ALWAYS return `-10`!
    2. Whenever `validate-path-step` encounters `//` (`buf[se+1] = 47`, `had5 = false`, `FLAG-NO-DOT-SEGMENTS = 8`),
       BOTH `validate-path-step` AND `validate-path-loop` ALWAYS return `-10`!
    3. Universal early-exit propagation: whenever `validate-path-step buf s ed flags < 0`,
       `validate-path-loop` immediately returns that exact negative error code! -/
theorem uri_path_traversal_universal (buf : List Int) (s ed flags : Int) (hs : s < ed) :
    (uri_checked_flag_set_p_typed flags 8 = true →
      let res := uri_checked_scan_path_seg_typed buf s ed flags false (ed - s) (by omega)
      0 ≤ res → uri_checked_path_seg_dot_p_typed buf s (Int.fdiv res 2) = true →
      uri_checked_validate_path_step_typed buf s ed flags = -10 ∧
      (∀ rem : Int, (hrem : rem ≥ 1) →
        uri_checked_validate_path_loop_typed buf s ed flags rem (by omega) = -10)) ∧
    (uri_checked_flag_set_p_typed flags 8 = true →
      let res := uri_checked_scan_path_seg_typed buf s ed flags false (ed - s) (by omega)
      let se := Int.fdiv res 2
      0 ≤ res → Int.fmod res 2 ≠ 1 → se + 1 < ed → uri_checked_get_u8_typed buf (se + 1) = 47 →
      uri_checked_validate_path_step_typed buf s ed flags = -10 ∧
      (∀ rem : Int, (hrem : rem ≥ 1) →
        uri_checked_validate_path_loop_typed buf s ed flags rem (by omega) = -10)) ∧
    (∀ rem : Int, (hrem : rem ≥ 1) →
      uri_checked_validate_path_step_typed buf s ed flags < 0 →
      uri_checked_validate_path_loop_typed buf s ed flags rem (by omega) =
        uri_checked_validate_path_step_typed buf s ed flags) := by
  have hprop : ∀ rem : Int, (hrem : rem ≥ 1) →
      uri_checked_validate_path_step_typed buf s ed flags < 0 →
      uri_checked_validate_path_loop_typed buf s ed flags rem (by omega) =
        uri_checked_validate_path_step_typed buf s ed flags := by
    intro rem hrem hneg
    conv => lhs; unfold uri_checked_validate_path_loop_typed
    simp only [show ¬ (s ≥ ed) by omega, show ¬ (rem ≤ 0) by omega,
               show uri_checked_validate_path_step_typed buf s ed flags ≤ 0 by omega, ↓reduceDIte]
  refine ⟨?_, ?_, hprop⟩
  · intro hf8 res hres hdot
    have hres' : ¬ (uri_checked_scan_path_seg_typed buf s ed flags false (ed - s) (by omega) < 0) := by omega
    have hdot' : uri_checked_path_seg_dot_p_typed buf s
        (Int.fdiv (uri_checked_scan_path_seg_typed buf s ed flags false (ed - s) (by omega)) 2) = true := hdot
    have hstep : uri_checked_validate_path_step_typed buf s ed flags = -10 := by
      unfold uri_checked_validate_path_step_typed
      simp only [show ¬ (s ≥ ed) by omega, hres', hf8, hdot', ↓reduceDIte]
    exact ⟨hstep, fun rem hrem => by rw [hprop rem hrem (by omega), hstep]⟩
  · intro hf8 res se hres hnot5 hlt h47
    have hres' : ¬ (uri_checked_scan_path_seg_typed buf s ed flags false (ed - s) (by omega) < 0) := by omega
    have hnot5' : ¬ (decide (Int.fmod (uri_checked_scan_path_seg_typed buf s ed flags false (ed - s) (by omega)) 2 = 1) = true) := by
      simp only [decide_eq_true_eq]; exact hnot5
    have hlt' : Int.fdiv (uri_checked_scan_path_seg_typed buf s ed flags false (ed - s) (by omega)) 2 + 1 < ed := hlt
    have h47' : uri_checked_get_u8_typed buf (Int.fdiv (uri_checked_scan_path_seg_typed buf s ed flags false (ed - s) (by omega)) 2 + 1) = 47 := h47
    have hstep : uri_checked_validate_path_step_typed buf s ed flags = -10 := by
      unfold uri_checked_validate_path_step_typed
      simp only [show ¬ (s ≥ ed) by omega, hres', hf8, ↓reduceDIte]
      by_cases hdot : uri_checked_path_seg_dot_p_typed buf s
          (Int.fdiv (uri_checked_scan_path_seg_typed buf s ed flags false (ed - s) (by omega)) 2) = true
      · simp only [hdot, ↓reduceDIte]
      · simp only [hdot, hnot5', Bool.false_eq_true, show ¬ (Int.fdiv (uri_checked_scan_path_seg_typed buf s ed flags false (ed - s) (by omega)) 2 ≥ ed) by omega,
                   hlt', h47', decide_true, ↓reduceDIte]
    exact ⟨hstep, fun rem hrem => by rw [hprop rem hrem (by omega), hstep]⟩

/-- Concrete End-to-End Path-Traversal Witnesses (for ALL `f : Fin 32` with `FLAG-NO-DOT-SEGMENTS = 8`
    set, complementing `uri_path_traversal_universal`). -/
theorem uri_path_traversal_impossibility :
    (∀ f : Fin 32, (f.val / 8) % 2 = 1 →
      uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47, 46, 46, 47, 101, 116, 99, 47, 112, 97, 115, 115, 119, 100] : List Int) 0 33 (Int.ofNat f.val) 63 1024 = -10 ∧
      uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47, 37, 50, 101, 37, 50, 101, 47, 115, 101, 99, 114, 101, 116] : List Int) 0 33 (Int.ofNat f.val) 63 1024 = -10 ∧
      uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47, 46, 37, 50, 101, 47, 115, 101, 99, 114, 101, 116] : List Int) 0 31 (Int.ofNat f.val) 63 1024 = -10 ∧
      uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47, 37, 50, 69, 37, 50, 69, 47, 115, 101, 99, 114, 101, 116] : List Int) 0 33 (Int.ofNat f.val) 63 1024 = -10 ∧
      uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47, 97, 47, 46, 47, 98] : List Int) 0 25 (Int.ofNat f.val) 63 1024 = -10 ∧
      uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47, 97, 47, 37, 50, 101, 47, 98] : List Int) 0 27 (Int.ofNat f.val) 63 1024 = -10 ∧
      uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47, 97, 47, 47, 98] : List Int) 0 24 (Int.ofNat f.val) 63 1024 = -10) := by
  simp only [eval_uri_validate_eq]; decide

/-- TRUE UNIVERSAL Mandatory-`//` Authority Theorem for Network Schemes (`http`, `https`, `ws`, `wss`, `ftp`):
    For ANY buffer `buf`, valid span `[pos, pos+n)`, ANY valid `flags` (`0..31`), ANY `mask` allowing `sid`,
    and ANY `max-uri-len >= n`, whenever `classify-scheme` returns `1 ≤ sid ≤ 5` and `"//"` is NOT present
    at `colon + 1`, BOTH `uri-validate-into` and `uri-validate` ALWAYS return `-8`! -/
theorem uri_mandatory_authority_universal (buf : List Int) (pos n flags mask max_len colon sid : Int)
    (hspan : uri_checked_check_span_typed (aU8VecLenTyped buf) pos n = true)
    (hflags : uri_checked_uri_flags_valid_p_typed flags = true)
    (hcap1 : 1 ≤ max_len) (hcap2 : n ≤ max_len) (hn : n ≠ 0)
    (hscan : 0 ≤ uri_checked_scan_illegal_typed buf pos (pos + n))
    (hcol : uri_checked_find_colon_typed buf pos (pos + n) = colon) (hcol0 : 0 ≤ colon)
    (hcls : uri_checked_classify_scheme_typed buf pos colon = sid)
    (hsid1 : 1 ≤ sid) (hsid5 : sid ≤ 5)
    (hallow : uri_checked_uri_scheme_allowed_p_typed mask sid = true)
    (hno_ss : colon + 3 > pos + n ∨
              uri_checked_get_u8_typed buf (colon + 1) ≠ 47 ∨
              uri_checked_get_u8_typed buf (colon + 2) ≠ 47) :
    uri_checked_uri_validate_typed buf pos n flags mask max_len = -8 ∧
    (∀ m : List Int, 12 ≤ aI64VecLenTyped m →
      uri_checked_uri_meta_rc_typed
        (uri_checked_uri_validate_into_typed buf pos n flags mask max_len m) = -8) := by
  have hinv := cond_valid_false _ _ max_len hspan hflags hcap1
  have hgt : ¬ (n > max_len) := by omega
  have hss_false :
      (if _h : (colon + 1) + 2 ≤ pos + n then
         if _h : uri_checked_get_u8_typed buf (colon + 1) = 47 then
           decide (uri_checked_get_u8_typed buf ((colon + 1) + 1) = 47)
         else false
       else false) = false := by
    rcases hno_ss with hlen | h1 | h2
    · simp only [show ¬ ((colon + 1) + 2 ≤ pos + n) by omega, ↓reduceDIte]
    · by_cases hl : (colon + 1) + 2 ≤ pos + n
      · simp only [hl, h1, ↓reduceDIte]
      · simp only [hl, ↓reduceDIte]
    · by_cases hl : (colon + 1) + 2 ≤ pos + n
      · by_cases hb : uri_checked_get_u8_typed buf (colon + 1) = 47
        · simp only [hl, hb, show (colon + 1) + 1 = colon + 2 by omega, ↓reduceDIte,
                     decide_eq_false_iff_not]; exact h2
        · simp only [hl, hb, ↓reduceDIte]
      · simp only [hl, ↓reduceDIte]
  have hinto : ∀ m : List Int, 12 ≤ aI64VecLenTyped m →
      uri_checked_uri_meta_rc_typed
        (uri_checked_uri_validate_into_typed buf pos n flags mask max_len m) = -8 := by
    intro m hm
    have hv : uri_checked_uri_validate_into_typed buf pos n flags mask max_len m =
        uri_checked_meta_fail_typed m (-8) := by
      unfold uri_checked_uri_validate_into_typed
      simp -zeta -zetaDelta only [show ¬ (aI64VecLenTyped m < 12) by omega, hinv,
                 Bool.false_eq_true, hgt, hn, ↓reduceDIte]
      dsimp only
      simp -zeta -zetaDelta only [show ¬ (uri_checked_scan_illegal_typed buf pos (pos + n) < 0) by omega,
                 hcol, show ¬ (colon < 0) by omega, hcls, show ¬ (sid < 0) by omega,
                 hallow, Bool.not_true, Bool.false_eq_true, hss_false, hsid5, ↓reduceDIte]
    rw [hv]; exact meta_fail_rc m hm (-8)
  refine ⟨?_, hinto⟩
  unfold uri_checked_uri_validate_typed
  simp -zeta -zetaDelta only [hinv, Bool.false_eq_true, hgt, ↓reduceDIte]
  exact hinto uri_checked_uri_meta_new_typed (by rw [meta_new_len]; omega)

/-- Concrete End-to-End Mandatory-`//` & Non-Empty Network Host Witnesses (`flags = 0` AND `flags = 31`,
    complementing `uri_mandatory_authority_universal`): `https:`, `https:/docs`, `http:evil.com`,
    `ws:evil.com`, `wss:/evil.com`, `ftp:evil.com`, and `ftp:///empty` all return `-8`; `urn:...` returns `6`. -/
theorem uri_mandatory_authority_witnesses :
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58] : List Int) 0 6 0 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58] : List Int) 0 6 31 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 100, 111, 99, 115] : List Int) 0 11 0 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 100, 111, 99, 115] : List Int) 0 11 31 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 101, 118, 105, 108, 46, 99, 111, 109] : List Int) 0 13 0 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 101, 118, 105, 108, 46, 99, 111, 109] : List Int) 0 13 31 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([119, 115, 58, 101, 118, 105, 108, 46, 99, 111, 109] : List Int) 0 11 0 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([119, 115, 58, 101, 118, 105, 108, 46, 99, 111, 109] : List Int) 0 11 31 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([119, 115, 115, 58, 47, 101, 118, 105, 108, 46, 99, 111, 109] : List Int) 0 13 0 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([119, 115, 115, 58, 47, 101, 118, 105, 108, 46, 99, 111, 109] : List Int) 0 13 31 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([102, 116, 112, 58, 101, 118, 105, 108, 46, 99, 111, 109] : List Int) 0 12 0 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([102, 116, 112, 58, 101, 118, 105, 108, 46, 99, 111, 109] : List Int) 0 12 31 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([102, 116, 112, 58, 47, 47, 47, 101, 109, 112, 116, 121] : List Int) 0 12 0 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([102, 116, 112, 58, 47, 47, 47, 101, 109, 112, 116, 121] : List Int) 0 12 31 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([117, 114, 110, 58, 105, 115, 98, 110, 58, 48, 52, 53, 49, 52, 53, 48, 53, 50, 51] : List Int) 0 19 0 63 1024 = 6 := by
  simp only [eval_uri_validate_eq]; decide

/-- TRUE UNIVERSAL Ambiguous-Numeric & Network-Percent Host Rejection Theorem (SSRF Defense):
    For ANY buffer `buf`, span `[hs, he)`, `sid : Int`, and `flags : Int`:
    1. For ANY non-bracketed, non-IPv4 `reg-name` whose last label satisfies `host-last-label-numeric?`,
       `validate-host` ALWAYS returns `-8` (for EVERY `sid` and EVERY `flags`!).
    2. For ANY non-bracketed, non-IPv4 `reg-name` under ANY scheme (`sid : Int`) containing ANY `%`
       byte (`0x25`), `validate-host` ALWAYS returns `-8` (for EVERY `sid` and EVERY `flags`!).
    3. For ANY empty host (`hs = he`) under a network scheme (`sid ≤ 5`), `validate-host` ALWAYS returns `-8`! -/
theorem uri_ambiguous_numeric_host_universal (buf : List Int) (hs he sid flags : Int)
    (h0 : 0 ≤ hs) (h1 : he ≤ aU8VecLenTyped buf) :
    (∀ (hlt : hs < he),
      uri_checked_get_u8_typed buf hs ≠ 91 →
      uri_checked_scan_stop_loop_typed buf hs he 4 (he - hs) (by omega) ≥ he →
      uri_checked_uri_ipv4_valid_p_typed buf hs he = false →
      uri_checked_host_last_label_numeric_p_typed buf hs he = true →
      uri_checked_validate_host_typed buf hs he sid flags = -8) ∧
    (∀ (hlt : hs < he),
      uri_checked_get_u8_typed buf hs ≠ 91 →
      uri_checked_scan_stop_loop_typed buf hs he 4 (he - hs) (by omega) ≥ he →
      uri_checked_uri_ipv4_valid_p_typed buf hs he = false →
      (∃ j : Int, hs ≤ j ∧ j < he ∧ uri_checked_get_u8_typed buf j = 37) →
      uri_checked_validate_host_typed buf hs he sid flags = -8) ∧
    (hs = he → sid ≤ 5 → uri_checked_validate_host_typed buf hs he sid flags = -8) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hlt h91 hbr hip4 hnum
    have hnbad : ((decide (hs < 0) || decide (he < hs)) || decide (he > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold uri_checked_validate_host_typed
    simp -zeta -zetaDelta only [hnbad, hlt, h91, decide_false, Bool.false_eq_true,
               show ¬ (uri_checked_scan_stop_loop_typed buf hs he 4 (he - hs) (by omega) < he) by omega,
               show ¬ (hs = he) by omega, hip4, hnum, ↓reduceDIte]
    by_cases hc3 : uri_checked_scan_stop_loop_typed buf hs he 3 (he - hs) (by omega) = he <;>
      simp only [hc3, ↓reduceDIte]
  · intro hlt h91 hbr hip4 ⟨j, hj0, hj1, h37⟩
    have hfb := find_byte_finds buf hs he 37 j h0 hj0 hj1 h37
    have hnbad : ((decide (hs < 0) || decide (he < hs)) || decide (he > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold uri_checked_validate_host_typed
    simp -zeta -zetaDelta only [hnbad, hlt, h91, decide_false, Bool.false_eq_true,
               show ¬ (uri_checked_scan_stop_loop_typed buf hs he 4 (he - hs) (by omega) < he) by omega,
               show ¬ (hs = he) by omega, hip4, show uri_checked_find_byte_typed buf hs he 37 ≥ 0 by omega,
               decide_true, ↓reduceDIte]
    by_cases hc3 : uri_checked_scan_stop_loop_typed buf hs he 3 (he - hs) (by omega) = he
    · simp only [hc3, ↓reduceDIte]
    · by_cases hnum : uri_checked_host_last_label_numeric_p_typed buf hs he = true <;>
        simp only [hc3, hnum, Bool.false_eq_true, ↓reduceDIte]
  · intro heq hsid5
    subst heq
    have hnbad : ((decide (hs < 0) || decide (hs < hs)) || decide (hs > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hsc4 : uri_checked_scan_stop_loop_typed buf hs hs 4 (hs - hs) (by omega) = hs := by
      rw [uri_checked_scan_stop_loop_typed.eq_def]
      simp only [show hs ≥ hs by omega, ↓reduceDIte]
    unfold uri_checked_validate_host_typed
    simp -zeta -zetaDelta only [hnbad, show ¬ (hs < hs) by omega, Bool.false_eq_true, hsc4, hsid5, ↓reduceDIte]
    split <;> rfl

/-- Exact characterization of `host-last-label-numeric?` (and `label-is-numeric?`):
    accepts numeric last labels (`[0-9]+`, `0x[0-9a-fA-F]*`, `0X[0-9a-fA-F]*`, with or without
    single trailing `.`) and rejects normal DNS TLD labels (`com`, `org`, `local`, `localhost`). -/
theorem uri_host_last_label_numeric_exact :
    uri_checked_host_last_label_numeric_p_typed ([48, 120, 55, 102, 48, 48, 48, 48, 48, 49] : List Int) 0 10 = true ∧
    uri_checked_host_last_label_numeric_p_typed ([48, 88, 55, 70, 48, 48, 48, 48, 48, 49] : List Int) 0 10 = true ∧
    uri_checked_host_last_label_numeric_p_typed ([48, 120, 55, 102, 48, 48, 48, 48, 48, 49, 46] : List Int) 0 11 = true ∧
    uri_checked_host_last_label_numeric_p_typed ([48, 120] : List Int) 0 2 = true ∧
    uri_checked_host_last_label_numeric_p_typed ([49, 50, 55, 46, 48, 46, 48, 46, 48, 120, 49] : List Int) 0 11 = true ∧
    uri_checked_host_last_label_numeric_p_typed ([48, 120, 55, 102, 46, 48, 46, 48, 46, 49] : List Int) 0 10 = true ∧
    uri_checked_host_last_label_numeric_p_typed ([50, 49, 51, 48, 55, 48, 54, 52, 51, 51] : List Int) 0 10 = true ∧
    uri_checked_host_last_label_numeric_p_typed ([101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109] : List Int) 0 11 = false ∧
    uri_checked_host_last_label_numeric_p_typed ([48, 120, 104, 111, 115, 116, 46, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109] : List Int) 0 18 = false ∧
    uri_checked_host_last_label_numeric_p_typed ([49, 50, 51, 46, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109] : List Int) 0 15 = false ∧
    uri_checked_host_last_label_numeric_p_typed ([108, 111, 99, 97, 108, 104, 111, 115, 116] : List Int) 0 9 = false := by
  simp only [uri_checked_host_last_label_numeric_p_typed, uri_checked_label_is_numeric_p_typed,
             eval_last_label_start_loop_eq, eval_scan_stop_loop_eq]
  decide

/-- Concrete End-to-End Ambiguous-Numeric / Hex / Octal / Percent-Encoded Host Rejection Witnesses
    (BOTH `flags = 0` AND `flags = 31`, plus `uri-encode-origin-check` and valid normal DNS hostnames,
    complementing `uri_ambiguous_numeric_host_universal`). -/
theorem uri_ambiguous_host_witnesses :
    let empty : List Int := []
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 48, 120, 55, 102, 48, 48, 48, 48, 48, 49, 47] : List Int) 0 18 0 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 48, 120, 55, 102, 48, 48, 48, 48, 48, 49, 47] : List Int) 0 18 31 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 48, 88, 55, 70, 48, 48, 48, 48, 48, 49, 47] : List Int) 0 18 0 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 48, 120, 99, 48, 48, 48, 48, 50, 48, 49, 47] : List Int) 0 18 0 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 48, 120, 99, 48, 48, 48, 48, 50, 48, 49, 47] : List Int) 0 18 31 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 49, 50, 55, 46, 48, 46, 48, 46, 48, 120, 49, 47] : List Int) 0 19 0 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 49, 50, 55, 46, 48, 46, 48, 46, 48, 120, 49, 47] : List Int) 0 19 31 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 48, 120, 55, 102, 46, 48, 46, 48, 46, 49, 47] : List Int) 0 18 0 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 48, 120, 55, 102, 46, 48, 46, 48, 46, 49, 47] : List Int) 0 18 31 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 37, 51, 49, 37, 51, 50, 37, 51, 55, 46, 48, 46, 48, 46, 49, 47] : List Int) 0 23 0 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 37, 51, 49, 37, 51, 50, 37, 51, 55, 46, 48, 46, 48, 46, 49, 47] : List Int) 0 23 31 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 37, 51, 48, 120, 55, 102, 48, 48, 48, 48, 48, 49, 47] : List Int) 0 20 0 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 37, 51, 48, 120, 55, 102, 48, 48, 48, 48, 48, 49, 47] : List Int) 0 20 31 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([102, 116, 112, 58, 47, 47, 37, 51, 48, 120, 49, 47] : List Int) 0 12 0 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([100, 101, 109, 111, 58, 47, 47, 49, 57, 50, 46, 48, 46, 50, 46, 37, 51, 49, 47] : List Int) 0 19 0 63 1024 = -8 ∧
    uri_checked_uri_encode_origin_check_typed ([100, 101, 109, 111] : List Int) ([49, 57, 50, 46, 48, 46, 50, 46, 37, 51, 49] : List Int) (-1) ([47] : List Int) false empty false empty 0 63 64 0 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 50, 49, 51, 48, 55, 48, 54, 52, 51, 51, 47] : List Int) 0 18 0 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 48, 49, 55, 55, 46, 48, 46, 48, 46, 49, 47] : List Int) 0 18 0 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 49, 50, 55, 46, 49, 47] : List Int) 0 13 0 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 48, 120, 47] : List Int) 0 10 0 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 48, 120, 55, 102, 48, 48, 48, 48, 48, 49, 46, 47] : List Int) 0 19 0 63 1024 = -8 ∧
    uri_checked_uri_encode_origin_check_typed ([104, 116, 116, 112] : List Int) ([48, 120, 55, 102, 48, 48, 48, 48, 48, 49] : List Int) (-1) ([47] : List Int) false empty false empty 0 63 64 0 = -8 ∧
    uri_checked_uri_encode_origin_check_typed ([102, 116, 112] : List Int) empty (-1) ([47] : List Int) false empty false empty 0 63 64 0 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 48, 120, 104, 111, 115, 116, 46, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47] : List Int) 0 26 31 63 1024 = 1 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 49, 50, 51, 46, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47] : List Int) 0 23 31 63 1024 = 1 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 108, 111, 99, 97, 108, 104, 111, 115, 116, 47] : List Int) 0 17 31 63 1024 = 1 := by
  dsimp only
  simp only [eval_uri_validate_eq, eval_encode_origin_check_eq]
  decide

/-! ## Section 6: All 15 Error Codes, Direct `-into` Soundness, Wrappers & Universal Cap Monotonicity -/

/-- Exact negative return-value pinning for EVERY SINGLE error code `-1` .. `-15`. -/
theorem uri_all_15_error_codes_pinned :
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47] : List Int) 0 20 (-1) 63 1024 = -1 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47] : List Int) 0 20 32 63 1024 = -1 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47] : List Int) 0 20 31 63 0 = -1 ∧
    uri_checked_uri_validate_typed ([49, 104, 116, 116, 112, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47] : List Int) 0 20 31 63 1024 = -2 ∧
    uri_checked_uri_validate_typed ([] : List Int) 0 0 31 63 1024 = -2 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 101, 118, 105, 108, 46, 99, 111, 109, 92, 64, 103, 111, 111, 100, 46, 99, 111, 109, 47] : List Int) 0 27 0 (-1) 1024 = -3 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47, 37, 90, 90] : List Int) 0 23 31 63 1024 = -4 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47, 37, 50, 97] : List Int) 0 23 4 63 1024 = -5 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47, 37, 50, 70] : List Int) 0 23 12 63 1024 = -5 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 103, 111, 111, 100, 46, 99, 111, 109, 64, 101, 118, 105, 108, 46, 99, 111, 109, 47] : List Int) 0 26 31 63 1024 = -6 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 91, 49, 58, 58, 50, 58, 58, 51, 93, 47] : List Int) 0 17 31 63 1024 = -7 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 48, 49, 50, 55, 46, 48, 46, 48, 46, 49, 47] : List Int) 0 18 31 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 47, 101, 109, 112, 116, 121] : List Int) 0 14 0 63 1024 = -8 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 58, 48, 56, 48, 47] : List Int) 0 24 31 63 1024 = -9 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47, 46, 46, 47, 120] : List Int) 0 24 31 63 1024 = -10 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47, 63, 97, 61, 60, 120, 62] : List Int) 0 26 0 63 1024 = -11 ∧
    uri_checked_uri_validate_typed ([106, 97, 118, 97, 115, 99, 114, 105, 112, 116, 58, 97, 108, 101, 114, 116, 40, 49, 41] : List Int) 0 19 0 (-1) 1024 = -12 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47] : List Int) 0 19 31 2 1024 = -13 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47, 35, 116, 111, 112] : List Int) 0 24 31 63 1024 = -14 ∧
    uri_checked_uri_validate_typed ([104, 116, 116, 112, 115, 58, 47, 47, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47] : List Int) 0 20 31 63 10 = -15 := by
  simp only [eval_uri_validate_eq]; decide

private theorem validate_tail_into_len (buf : List Int) (sid colon hs he hk pt ps ed flags : Int)
    (m : List Int) :
    aI64VecLenTyped (uri_checked_validate_tail_into_typed buf sid colon hs he hk pt ps ed flags m) =
      aI64VecLenTyped m := by
  unfold uri_checked_validate_tail_into_typed
  extract_lets
  apply i64Len_dite <;> intro _
  · exact meta_fail_len m _
  · extract_lets
    apply i64Len_dite <;> intro _
    · exact meta_fail_len m _
    · extract_lets
      apply i64Len_dite <;> intro _
      · exact meta_fail_len m _
      · apply i64Len_dite <;> intro _
        · extract_lets
          apply i64Len_dite <;> intro _
          · exact meta_fail_len m _
          · exact meta_write_len m _ _ _ _ _ _ _ _ _ _ _ _
        · exact meta_write_len m _ _ _ _ _ _ _ _ _ _ _ _

private theorem validate_authority_into_len (buf : List Int) (sid colon as_ ed flags : Int)
    (m : List Int) :
    aI64VecLenTyped (uri_checked_validate_authority_into_typed buf sid colon as_ ed flags m) =
      aI64VecLenTyped m := by
  unfold uri_checked_validate_authority_into_typed
  extract_lets
  apply i64Len_dite <;> intro _
  · exact meta_fail_len m _
  · apply i64Len_dite <;> intro _
    · exact meta_fail_len m _
    · extract_lets
      apply i64Len_dite <;> intro _
      · exact meta_fail_len m _
      · extract_lets
        apply i64Len_dite <;> intro _
        · extract_lets
          apply i64Len_dite <;> intro _
          · exact meta_fail_len m _
          · apply i64Len_dite <;> intro _
            · exact meta_fail_len m _
            · apply i64Len_dite <;> intro _
              · exact validate_tail_into_len _ _ _ _ _ _ _ _ _ _ m
              · apply i64Len_dite <;> intro _
                · extract_lets
                  apply i64Len_dite <;> intro _
                  · exact meta_fail_len m _
                  · exact validate_tail_into_len _ _ _ _ _ _ _ _ _ _ m
                · exact meta_fail_len m _
        · extract_lets
          apply i64Len_dite <;> intro _
          · exact meta_fail_len m _
          · apply i64Len_dite <;> intro _
            · extract_lets
              apply i64Len_dite <;> intro _
              · exact meta_fail_len m _
              · exact validate_tail_into_len _ _ _ _ _ _ _ _ _ _ m
            · exact validate_tail_into_len _ _ _ _ _ _ _ _ _ _ m

/-- Direct `-into` length preservation & undersized-meta safety:
    `uri-validate-into` ALWAYS preserves `meta`'s length, leaves undersized `meta` (`< 12`) unchanged
    (with `uri-meta-rc = -1`), and agrees 100% with `uri-validate` when given `uri-meta-new`. -/
theorem uri_validate_into_sound (buf : List Int) (pos n flags mask cap : Int) (m : List Int) :
    aI64VecLenTyped (uri_checked_uri_validate_into_typed buf pos n flags mask cap m) =
      aI64VecLenTyped m ∧
    (aI64VecLenTyped m < 12 →
      uri_checked_uri_validate_into_typed buf pos n flags mask cap m = m ∧
      uri_checked_uri_meta_rc_typed
        (uri_checked_uri_validate_into_typed buf pos n flags mask cap m) = -1) ∧
    uri_checked_uri_validate_typed buf pos n flags mask cap =
      uri_checked_uri_meta_rc_typed
        (uri_checked_uri_validate_into_typed buf pos n flags mask cap uri_checked_uri_meta_new_typed) := by
  refine ⟨?_, ?_, ?_⟩
  · unfold uri_checked_uri_validate_into_typed
    apply i64Len_dite <;> intro _
    · rfl
    · apply i64Len_dite <;> intro _
      · exact meta_fail_len m _
      · apply i64Len_dite <;> intro _
        · exact meta_fail_len m _
        · apply i64Len_dite <;> intro _
          · exact meta_fail_len m _
          · extract_lets
            apply i64Len_dite <;> intro _
            · exact meta_fail_len m _
            · extract_lets
              apply i64Len_dite <;> intro _
              · exact meta_fail_len m _
              · extract_lets
                apply i64Len_dite <;> intro _
                · exact meta_fail_len m _
                · apply i64Len_dite <;> intro _
                  · exact meta_fail_len m _
                  · extract_lets
                    apply i64Len_dite <;> intro _
                    · exact validate_authority_into_len _ _ _ _ _ _ m
                    · apply i64Len_dite <;> intro _
                      · exact meta_fail_len m _
                      · exact validate_tail_into_len _ _ _ _ _ _ _ _ _ _ m
  · intro hlt
    have heq : uri_checked_uri_validate_into_typed buf pos n flags mask cap m = m := by
      unfold uri_checked_uri_validate_into_typed; simp -zeta -zetaDelta only [hlt, ↓reduceDIte]
    refine ⟨heq, ?_⟩
    rw [heq]; unfold uri_checked_uri_meta_rc_typed; simp -zeta -zetaDelta only [hlt, ↓reduceDIte]
  · have hlt12 : ¬ (aI64VecLenTyped uri_checked_uri_meta_new_typed < 12) := by rw [meta_new_len]; omega
    by_cases hbad : (if _h : (!uri_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
                     else if _h : (!uri_checked_uri_flags_valid_p_typed flags) = true then true
                     else decide (cap < 1)) = true
    · have hl : uri_checked_uri_validate_typed buf pos n flags mask cap = -1 := by
        unfold uri_checked_uri_validate_typed; simp -zeta -zetaDelta only [hbad, ↓reduceDIte]
      have hr : uri_checked_uri_validate_into_typed buf pos n flags mask cap uri_checked_uri_meta_new_typed =
          uri_checked_meta_fail_typed uri_checked_uri_meta_new_typed (-1) := by
        unfold uri_checked_uri_validate_into_typed; simp -zeta -zetaDelta only [hlt12, hbad, ↓reduceDIte]
      rw [hl, hr]; exact (meta_fail_rc uri_checked_uri_meta_new_typed (by rw [meta_new_len]; omega) (-1)).symm
    · have hbadF : (if _h : (!uri_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
                    else if _h : (!uri_checked_uri_flags_valid_p_typed flags) = true then true
                    else decide (cap < 1)) = false := by
        cases h : (if _h : (!uri_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
                   else if _h : (!uri_checked_uri_flags_valid_p_typed flags) = true then true
                   else decide (cap < 1))
        · rfl
        · exact absurd h hbad
      by_cases hgt : n > cap
      · have hl : uri_checked_uri_validate_typed buf pos n flags mask cap = -15 := by
          unfold uri_checked_uri_validate_typed; simp -zeta -zetaDelta only [hbadF, Bool.false_eq_true, hgt, ↓reduceDIte]
        have hr : uri_checked_uri_validate_into_typed buf pos n flags mask cap uri_checked_uri_meta_new_typed =
            uri_checked_meta_fail_typed uri_checked_uri_meta_new_typed (-15) := by
          unfold uri_checked_uri_validate_into_typed; simp -zeta -zetaDelta only [hlt12, hbadF, Bool.false_eq_true, hgt, ↓reduceDIte]
        rw [hl, hr]; exact (meta_fail_rc uri_checked_uri_meta_new_typed (by rw [meta_new_len]; omega) (-15)).symm
      · unfold uri_checked_uri_validate_typed; simp -zeta -zetaDelta only [hbadF, Bool.false_eq_true, hgt, ↓reduceDIte]

/-- Wrapper error & success propagation: `uri-validate-strict`, `uri-valid?`, and `uri-validate-checked`
    reflect `uri-validate` identically on all inputs. -/
theorem uri_wrapper_propagation (buf : List Int) (pos n flags mask cap : Int) :
    uri_checked_uri_validate_strict_typed buf pos n mask cap =
      uri_checked_uri_validate_typed buf pos n 31 mask cap ∧
    (uri_checked_uri_valid_p_typed buf pos n flags mask cap = true ↔
      uri_checked_uri_validate_typed buf pos n flags mask cap > 0) ∧
    (uri_checked_uri_validate_typed buf pos n flags mask cap > 0 →
      uri_checked_uri_validate_checked_typed buf pos n flags mask cap =
        ResultResult.result_ok (uri_checked_uri_validate_typed buf pos n flags mask cap)) ∧
    (uri_checked_uri_validate_typed buf pos n flags mask cap ≤ 0 →
      uri_checked_uri_validate_checked_typed buf pos n flags mask cap =
        ResultResult.result_err
          (uri_checked_uri_err_msg_typed (uri_checked_uri_validate_typed buf pos n flags mask cap))) := by
  refine ⟨rfl, ?_, ?_, ?_⟩
  · unfold uri_checked_uri_valid_p_typed; simp only [decide_eq_true_eq]
  · intro hpos; unfold uri_checked_uri_validate_checked_typed; simp only [hpos, ↓reduceDIte]
  · intro hle; unfold uri_checked_uri_validate_checked_typed
    simp only [show ¬ (uri_checked_uri_validate_typed buf pos n flags mask cap > 0) by omega, ↓reduceDIte]

/-- Universal `max-uri-len` Cap Monotonicity & Exact `-15` Oversize Rejection Theorem:
    1. Any URI exceeding `max-uri-len` (under valid bounds/flags and `max-uri-len >= 1`) returns `-15`.
    2. If a URI validates (`> 0`) under `cap1` and `cap1 <= cap2`, it returns the EXACT same scheme ID under `cap2`! -/
theorem uri_cap_monotonicity (buf : List Int) (pos n flags mask cap1 cap2 : Int) :
    ((uri_checked_check_span_typed (aU8VecLenTyped buf) pos n = true ∧
      uri_checked_uri_flags_valid_p_typed flags = true ∧ 1 ≤ cap1 ∧ n > cap1) →
      uri_checked_uri_validate_typed buf pos n flags mask cap1 = -15) ∧
    ((uri_checked_uri_validate_typed buf pos n flags mask cap1 > 0 ∧ cap1 ≤ cap2) →
      uri_checked_uri_validate_typed buf pos n flags mask cap2 =
        uri_checked_uri_validate_typed buf pos n flags mask cap1) := by
  constructor
  · rintro ⟨hsp, hfv, h1, hgt⟩
    have hinv := cond_valid_false _ _ cap1 hsp hfv h1
    unfold uri_checked_uri_validate_typed
    simp only [hinv, Bool.false_eq_true, hgt, ↓reduceDIte]
  · rintro ⟨hpos, hle⟩
    have hsp : uri_checked_check_span_typed (aU8VecLenTyped buf) pos n = true := by
      cases h : uri_checked_check_span_typed (aU8VecLenTyped buf) pos n
      · unfold uri_checked_uri_validate_typed at hpos
        simp only [h, Bool.not_false, ↓reduceDIte] at hpos; omega
      · rfl
    have hfv : uri_checked_uri_flags_valid_p_typed flags = true := by
      cases h : uri_checked_uri_flags_valid_p_typed flags
      · unfold uri_checked_uri_validate_typed at hpos
        simp only [h, cond_invalid_true, ↓reduceDIte] at hpos; omega
      · rfl
    have hc1 : 1 ≤ cap1 := by
      by_cases hlt : cap1 < 1
      · have hbad : (if _h : (!uri_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
                     else if _h : (!uri_checked_uri_flags_valid_p_typed flags) = true then true
                     else decide (cap1 < 1)) = true := by
          rw [hsp, hfv]; simp only [Bool.not_true, Bool.false_eq_true, ↓reduceDIte, decide_eq_true_eq]; omega
        unfold uri_checked_uri_validate_typed at hpos
        simp only [hbad, ↓reduceDIte] at hpos; omega
      · omega
    have hinv1 := cond_valid_false _ _ cap1 hsp hfv hc1
    have hinv2 := cond_valid_false _ _ cap2 hsp hfv (by omega)
    have hnb1 : ¬ ((if _h : (!uri_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
                    else if _h : (!uri_checked_uri_flags_valid_p_typed flags) = true then true
                    else decide (cap1 < 1)) = true) := by rw [hinv1]; decide
    have hnb2 : ¬ ((if _h : (!uri_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
                    else if _h : (!uri_checked_uri_flags_valid_p_typed flags) = true then true
                    else decide (cap2 < 1)) = true) := by rw [hinv2]; decide
    have hngt1 : ¬ (n > cap1) := by
      intro hgt
      unfold uri_checked_uri_validate_typed at hpos
      simp -zeta -zetaDelta only [hinv1, Bool.false_eq_true, hgt, ↓reduceDIte] at hpos; omega
    have hngt2 : ¬ (n > cap2) := by omega
    have hlt12 : ¬ (aI64VecLenTyped uri_checked_uri_meta_new_typed < 12) := by rw [meta_new_len]; omega
    have hv1 : uri_checked_uri_validate_typed buf pos n flags mask cap1 =
        uri_checked_uri_meta_rc_typed
          (uri_checked_uri_validate_into_typed buf pos n flags mask cap1 uri_checked_uri_meta_new_typed) := by
      unfold uri_checked_uri_validate_typed; simp -zeta -zetaDelta only [hinv1, Bool.false_eq_true, hngt1, ↓reduceDIte]
    have hv2 : uri_checked_uri_validate_typed buf pos n flags mask cap2 =
        uri_checked_uri_meta_rc_typed
          (uri_checked_uri_validate_into_typed buf pos n flags mask cap2 uri_checked_uri_meta_new_typed) := by
      unfold uri_checked_uri_validate_typed; simp -zeta -zetaDelta only [hinv2, Bool.false_eq_true, hngt2, ↓reduceDIte]
    rw [hv1, hv2]
    congr 1
    unfold uri_checked_uri_validate_into_typed
    simp -zeta -zetaDelta only [hlt12, hinv1, hinv2, Bool.false_eq_true, hngt1, hngt2, ↓reduceDIte]

private theorem dite_eq_congr {c : Prop} [Decidable c] {t1 t2 : c → List Int} {e1 e2 : ¬c → List Int}
    (ht : ∀ h, t1 h = t2 h) (he : ∀ h, e1 h = e2 h) :
    dite c t1 e1 = dite c t2 e2 := by
  by_cases h : c
  · simp only [h, ↓reduceDIte]; exact ht h
  · simp only [h, ↓reduceDIte]; exact he h

private theorem meta_write_slots (m : List Int) (hm : 12 ≤ aI64VecLenTyped m)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 : Int) :
    let out := uri_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11
    aI64VecRefTyped out 0 = s0 ∧ aI64VecRefTyped out 1 = s1 ∧ aI64VecRefTyped out 2 = s2 ∧
    aI64VecRefTyped out 3 = s3 ∧ aI64VecRefTyped out 4 = s4 ∧ aI64VecRefTyped out 5 = s5 ∧
    aI64VecRefTyped out 6 = s6 ∧ aI64VecRefTyped out 7 = s7 ∧ aI64VecRefTyped out 8 = s8 ∧
    aI64VecRefTyped out 9 = s9 ∧ aI64VecRefTyped out 10 = s10 ∧ aI64VecRefTyped out 11 = s11 := by
  dsimp only
  unfold uri_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped m < 12) by omega, ↓reduceDIte]
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩ <;>
    (repeat rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)]) <;>
    (apply put_i64_ref_same; omega; (repeat rw [put_i64_len]); omega)

private theorem meta_write_eq_list_of_len12 (m : List Int) (hm : aI64VecLenTyped m = 12)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 : Int) :
    uri_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 =
      [s0, s1, s2, s3, s4, s5, s6, s7, s8, s9, s10, s11] := by
  let out := uri_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11
  have hlen : out.length = 12 := by
    have h1 : aI64VecLenTyped out = 12 := by rw [meta_write_len, hm]
    rw [i64Len_eq_nat] at h1; omega
  have hsl := meta_write_slots m (by omega) s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11
  have href : ∀ (k : Nat) (hk : k < out.length), out[k] = aI64VecRefTyped out (↑k) := by
    intro k hk
    unfold aI64VecRefTyped
    simp only [show ¬ ((↑k : Int) < 0) by omega, ↓reduceIte, Int.toNat_natCast,
               List.getElem?_eq_getElem hk, Option.getD_some]
  apply List.ext_getElem (by rw [hlen]; rfl)
  intro k hk1 _
  rw [href k hk1]
  have hk12 : k < 12 := by rw [← hlen]; exact hk1
  have hc : k = 0 ∨ k = 1 ∨ k = 2 ∨ k = 3 ∨ k = 4 ∨ k = 5 ∨
            k = 6 ∨ k = 7 ∨ k = 8 ∨ k = 9 ∨ k = 10 ∨ k = 11 := by omega
  rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  · exact hsl.1
  · exact hsl.2.1
  · exact hsl.2.2.1
  · exact hsl.2.2.2.1
  · exact hsl.2.2.2.2.1
  · exact hsl.2.2.2.2.2.1
  · exact hsl.2.2.2.2.2.2.1
  · exact hsl.2.2.2.2.2.2.2.1
  · exact hsl.2.2.2.2.2.2.2.2.1
  · exact hsl.2.2.2.2.2.2.2.2.2.1
  · exact hsl.2.2.2.2.2.2.2.2.2.2.1
  · exact hsl.2.2.2.2.2.2.2.2.2.2.2

private theorem meta_fail_eq_list_of_len12 (m : List Int) (hm : aI64VecLenTyped m = 12) (err : Int) :
    uri_checked_meta_fail_typed m err = [err, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1] :=
  meta_write_eq_list_of_len12 m hm err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)

private theorem validate_tail_into_indep12 (buf : List Int) (sid colon hs he hk pt ps ed flags : Int)
    (m1 m2 : List Int) (h1 : aI64VecLenTyped m1 = 12) (h2 : aI64VecLenTyped m2 = 12) :
    uri_checked_validate_tail_into_typed buf sid colon hs he hk pt ps ed flags m1 =
      uri_checked_validate_tail_into_typed buf sid colon hs he hk pt ps ed flags m2 := by
  unfold uri_checked_validate_tail_into_typed
  dsimp only
  apply dite_eq_congr <;> intro _
  · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
  · apply dite_eq_congr <;> intro _
    · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
    · apply dite_eq_congr <;> intro _
      · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
      · apply dite_eq_congr <;> intro _
        · apply dite_eq_congr <;> intro _
          · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
          · rw [meta_write_eq_list_of_len12 m1 h1, meta_write_eq_list_of_len12 m2 h2]
        · rw [meta_write_eq_list_of_len12 m1 h1, meta_write_eq_list_of_len12 m2 h2]

private theorem validate_authority_into_indep12 (buf : List Int) (sid colon as_ ed flags : Int)
    (m1 m2 : List Int) (h1 : aI64VecLenTyped m1 = 12) (h2 : aI64VecLenTyped m2 = 12) :
    uri_checked_validate_authority_into_typed buf sid colon as_ ed flags m1 =
      uri_checked_validate_authority_into_typed buf sid colon as_ ed flags m2 := by
  unfold uri_checked_validate_authority_into_typed
  dsimp only
  apply dite_eq_congr <;> intro _
  · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
  · apply dite_eq_congr <;> intro _
    · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
    · apply dite_eq_congr <;> intro _
      · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
      · apply dite_eq_congr <;> intro _
        · apply dite_eq_congr <;> intro _
          · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
          · apply dite_eq_congr <;> intro _
            · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
            · apply dite_eq_congr <;> intro _
              · exact validate_tail_into_indep12 _ _ _ _ _ _ _ _ _ _ m1 m2 h1 h2
              · apply dite_eq_congr <;> intro _
                · apply dite_eq_congr <;> intro _
                  · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
                  · exact validate_tail_into_indep12 _ _ _ _ _ _ _ _ _ _ m1 m2 h1 h2
                · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
        · apply dite_eq_congr <;> intro _
          · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
          · apply dite_eq_congr <;> intro _
            · apply dite_eq_congr <;> intro _
              · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
              · exact validate_tail_into_indep12 _ _ _ _ _ _ _ _ _ _ m1 m2 h1 h2
            · exact validate_tail_into_indep12 _ _ _ _ _ _ _ _ _ _ m1 m2 h1 h2

private theorem scan_stop_loop_bounds_nat (k : Nat) :
    ∀ (buf : List Int) (i ed cls : Int), i ≤ ed →
      i ≤ uri_checked_scan_stop_loop_typed buf i ed cls (↑k) (by omega) ∧
      uri_checked_scan_stop_loop_typed buf i ed cls (↑k) (by omega) ≤ ed := by
  induction k with
  | zero =>
    intro buf i ed cls h
    unfold uri_checked_scan_stop_loop_typed
    by_cases hg : i ≥ ed <;> simp only [hg, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte] <;> omega
  | succ m ih =>
    intro buf i ed cls h
    rw [uri_checked_scan_stop_loop_typed.eq_def]
    by_cases hg : i ≥ ed
    · simp only [hg, ↓reduceDIte]; omega
    · simp only [hg, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte]
      split
      · omega
      · have hrec := ih buf (i + 1) ed cls (by omega)
        simp only [show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]; omega

private theorem scan_stop_loop_bounds (buf : List Int) (i ed cls rem : Int) (hrem : rem ≥ 0) (h : i ≤ ed) :
    i ≤ uri_checked_scan_stop_loop_typed buf i ed cls rem hrem ∧
    uri_checked_scan_stop_loop_typed buf i ed cls rem hrem ≤ ed := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le hrem
  exact scan_stop_loop_bounds_nat k buf i ed cls h

private theorem find_byte_loop_bounds_nat (k : Nat) :
    ∀ (buf : List Int) (i ed ch : Int), i ≤ ed →
      uri_checked_find_byte_loop_typed buf i ed ch (↑k) (by omega) = -1 ∨
      (i ≤ uri_checked_find_byte_loop_typed buf i ed ch (↑k) (by omega) ∧
       uri_checked_find_byte_loop_typed buf i ed ch (↑k) (by omega) < ed) := by
  induction k with
  | zero =>
    intro buf i ed ch _
    unfold uri_checked_find_byte_loop_typed
    by_cases hg : i ≥ ed <;> simp only [hg, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte] <;> exact Or.inl trivial
  | succ m ih =>
    intro buf i ed ch h
    rw [uri_checked_find_byte_loop_typed.eq_def]
    by_cases hg : i ≥ ed
    · simp only [hg, ↓reduceDIte]; exact Or.inl trivial
    · simp only [hg, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte]
      split
      · right; omega
      · have hrec := ih buf (i + 1) ed ch (by omega)
        simp only [show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
        rcases hrec with h1 | h2
        · left; exact h1
        · right; omega

private theorem find_byte_bounds (buf : List Int) (pos ed ch : Int) (h0 : 0 ≤ pos) (h1 : pos ≤ ed) :
    uri_checked_find_byte_typed buf pos ed ch = -1 ∨
    (pos ≤ uri_checked_find_byte_typed buf pos ed ch ∧
     uri_checked_find_byte_typed buf pos ed ch < ed) := by
  have hnot : (decide (pos < 0) || decide (pos > ed)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  unfold uri_checked_find_byte_typed
  simp only [hnot, Bool.false_eq_true, ↓reduceDIte]
  obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le (show 0 ≤ ed - pos by omega)
  have h := find_byte_loop_bounds_nat k buf pos ed ch h1
  simpa only [hk] using h

private theorem parse_port_loop_bounds_nat (k : Nat) :
    ∀ (buf : List Int) (i ed acc : Int),
      uri_checked_parse_port_loop_typed buf i ed acc (↑k) (by omega) = -9 ∨
      (1 ≤ uri_checked_parse_port_loop_typed buf i ed acc (↑k) (by omega) ∧
       uri_checked_parse_port_loop_typed buf i ed acc (↑k) (by omega) ≤ 65535) := by
  induction k with
  | zero =>
    intro buf i ed acc
    unfold uri_checked_parse_port_loop_typed
    by_cases hg : i ≥ ed
    · simp only [hg, ↓reduceDIte]; split
      · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h; right; omega
      · left; rfl
    · simp only [hg, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]; split
      · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h; right; omega
      · left; rfl
  | succ m ih =>
    intro buf i ed acc
    rw [uri_checked_parse_port_loop_typed.eq_def]
    by_cases hg : i ≥ ed
    · simp only [hg, ↓reduceDIte]; split
      · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h; right; omega
      · left; rfl
    · simp only [hg, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte]
      split
      · simp only [show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
        exact ih buf (i + 1) ed _
      · left; rfl

private theorem validate_port_bounds (buf : List Int) (pos ed : Int) :
    uri_checked_validate_port_typed buf pos ed = -9 ∨
    (1 ≤ uri_checked_validate_port_typed buf pos ed ∧
     uri_checked_validate_port_typed buf pos ed ≤ 65535) := by
  unfold uri_checked_validate_port_typed
  by_cases hbad : (if _h : pos < 0 then true else if _h : pos ≥ ed then true else if _h : ed > aU8VecLenTyped buf then true else if _h : ed - pos > 5 then true else decide (uri_checked_get_u8_typed buf pos = 48)) = true
  · simp only [hbad, ↓reduceDIte]; exact Or.inl trivial
  · simp only [hbad, ↓reduceDIte]
    have hle : 0 ≤ ed - pos := by
      by_cases h1 : pos < 0
      · exfalso; apply hbad; simp only [h1, ↓reduceDIte]
      · by_cases h2 : pos ≥ ed
        · exfalso; apply hbad; simp only [h1, h2, ↓reduceDIte]
        · omega
    obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le hle
    have hb := parse_port_loop_bounds_nat k buf pos ed 0
    have hnot : (if _h : pos < 0 then true else if _h : pos ≥ ed then true else if _h : ed > aU8VecLenTyped buf then true else if _h : ed - pos > 5 then true else decide (uri_checked_get_u8_typed buf pos = 48)) = false := by
      cases h : (if _h : pos < 0 then true else if _h : pos ≥ ed then true else if _h : ed > aU8VecLenTyped buf then true else if _h : ed - pos > 5 then true else decide (uri_checked_get_u8_typed buf pos = 48))
      · rfl
      · exact absurd h hbad
    simp only [hnot, Bool.false_eq_true, ↓reduceDIte]
    simpa only [hk] using hb

private theorem dite_prop (P : Int → Prop) {c : Prop} [Decidable c] {t : c → Int} {e : ¬c → Int}
    (ht : ∀ h, P (t h)) (he : ∀ h, P (e h)) : P (dite c t e) := by
  by_cases h : c
  · simp only [h, ↓reduceDIte]; exact ht h
  · simp only [h, ↓reduceDIte]; exact he h

private theorem validate_host_range (buf : List Int) (hs he sid flags : Int) :
    (fun r => r < 0 ∨ (1 ≤ r ∧ r ≤ 3)) (uri_checked_validate_host_typed buf hs he sid flags) := by
  unfold uri_checked_validate_host_typed
  repeat (first
    | (apply dite_prop (fun r => r < 0 ∨ (1 ≤ r ∧ r ≤ 3)) <;> intro _)
    | (dsimp only; apply dite_prop (fun r => r < 0 ∨ (1 ≤ r ∧ r ≤ 3)) <;> intro _)
    | (left; omega)
    | (right; omega))

private theorem classify_scheme_range (buf : List Int) (pos ed : Int) :
    (fun r => r < 0 ∨ (1 ≤ r ∧ r ≤ 6 ∧ pos < ed)) (uri_checked_classify_scheme_typed buf pos ed) := by
  unfold uri_checked_classify_scheme_typed
  apply dite_prop (fun r => r < 0 ∨ (1 ≤ r ∧ r ≤ 6 ∧ pos < ed))
  · intro _; left; omega
  · intro hbad
    have hlt : pos < ed := by
      by_cases h0 : pos < 0
      · exfalso; apply hbad; simp only [h0, ↓reduceDIte]
      · by_cases h1 : pos ≥ ed
        · exfalso; apply hbad; simp only [h0, h1, ↓reduceDIte]
        · omega
    dsimp only
    repeat (first
      | (apply dite_prop (fun r => r < 0 ∨ (1 ≤ r ∧ r ≤ 6 ∧ pos < ed)) <;> intro _)
      | (left; omega)
      | (right; omega))

private def uri_spans_ok (out : List Int) (pos ed : Int) : Prop :=
  1 ≤ aI64VecRefTyped out 0 ∧ aI64VecRefTyped out 0 ≤ 6 ∧
  pos < aI64VecRefTyped out 1 ∧ aI64VecRefTyped out 1 < ed ∧
  ((aI64VecRefTyped out 4 = 0 ∧ aI64VecRefTyped out 2 = -1 ∧ aI64VecRefTyped out 3 = -1 ∧ aI64VecRefTyped out 5 = -1) ∨
   (1 ≤ aI64VecRefTyped out 4 ∧ aI64VecRefTyped out 4 ≤ 3 ∧
    pos ≤ aI64VecRefTyped out 2 ∧ aI64VecRefTyped out 2 ≤ aI64VecRefTyped out 3 ∧ aI64VecRefTyped out 3 ≤ ed ∧
    (aI64VecRefTyped out 5 = -1 ∨ (1 ≤ aI64VecRefTyped out 5 ∧ aI64VecRefTyped out 5 ≤ 65535)))) ∧
  pos ≤ aI64VecRefTyped out 6 ∧ aI64VecRefTyped out 6 ≤ aI64VecRefTyped out 7 ∧ aI64VecRefTyped out 7 ≤ ed ∧
  ((aI64VecRefTyped out 8 = -1 ∧ aI64VecRefTyped out 9 = -1) ∨
   (pos ≤ aI64VecRefTyped out 8 ∧ aI64VecRefTyped out 8 ≤ aI64VecRefTyped out 9 ∧ aI64VecRefTyped out 9 ≤ ed)) ∧
  ((aI64VecRefTyped out 10 = -1 ∧ aI64VecRefTyped out 11 = -1) ∨
   (pos ≤ aI64VecRefTyped out 10 ∧ aI64VecRefTyped out 10 ≤ aI64VecRefTyped out 11 ∧ aI64VecRefTyped out 11 ≤ ed))

private theorem validate_tail_into_spans_ok (buf : List Int) (pos sid colon hs he hk pt ps ed flags : Int)
    (m : List Int) (hm : 12 ≤ aI64VecLenTyped m)
    (hpos : 0 ≤ pos) (hsid : 1 ≤ sid ∧ sid ≤ 6) (hcol : pos < colon ∧ colon < ed)
    (hhost : (hk = 0 ∧ hs = -1 ∧ he = -1 ∧ pt = -1) ∨
             (1 ≤ hk ∧ hk ≤ 3 ∧ pos ≤ hs ∧ hs ≤ he ∧ he ≤ ed ∧ (pt = -1 ∨ (1 ≤ pt ∧ pt ≤ 65535))))
    (hps : pos ≤ ps ∧ ps ≤ ed) :
    let out := uri_checked_validate_tail_into_typed buf sid colon hs he hk pt ps ed flags m
    uri_checked_uri_meta_rc_typed out > 0 → uri_spans_ok out pos ed := by
  dsimp only
  unfold uri_checked_validate_tail_into_typed
  have hpe_b : ps ≤ uri_checked_find_path_typed buf ps ed ∧ uri_checked_find_path_typed buf ps ed ≤ ed := by
    have hnot : (decide (ps < 0) || decide (ps > ed)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold uri_checked_find_path_typed
    simp only [hnot, Bool.false_eq_true, ↓reduceDIte]
    exact scan_stop_loop_bounds buf ps ed 6 (ed - ps) (by omega) hps.2
  generalize hpe_eq : uri_checked_find_path_typed buf ps ed = pe at hpe_b ⊢
  dsimp only
  by_cases hprc : uri_checked_validate_path_typed buf ps pe flags < 0
  · simp only [hprc, ↓reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
  · simp only [hprc, ↓reduceDIte]
    generalize hhq_eq : (if _h : pe < ed then decide (uri_checked_get_u8_typed buf pe = 63) else false) = has_q
    generalize hqs_eq : (if _h : has_q = true then pe + 1 else -1) = qs
    generalize hqe_eq : (if _h : has_q = true then
                (let hf := uri_checked_find_byte_typed buf qs ed 35; if _h : hf ≥ 0 then hf else ed)
              else -1) = qe
    have hq_ok : (qs = -1 ∧ qe = -1 ∧ (if has_q = true then qe else pe) = pe) ∨
                 (pos ≤ qs ∧ qs ≤ qe ∧ qe ≤ ed ∧ (if has_q = true then qe else pe) = qe) := by
      by_cases hq : has_q = true
      · right
        have hpe_lt : pe < ed := by
          by_cases hlt : pe < ed
          · exact hlt
          · exfalso; rw [← hhq_eq] at hq; simp only [hlt, ↓reduceDIte] at hq; exact Bool.false_ne_true hq
        have hqs : qs = pe + 1 := by rw [← hqs_eq]; simp only [hq, ↓reduceDIte]
        have hfb := find_byte_bounds buf qs ed 35 (by omega) (by omega)
        have hqe_def : qe = if _h : uri_checked_find_byte_typed buf qs ed 35 ≥ 0 then uri_checked_find_byte_typed buf qs ed 35 else ed := by
          rw [← hqe_eq]; simp only [hq, ↓reduceDIte]
        rcases hfb with hf1 | hf2
        · rw [hqe_def]; simp only [hf1, show ¬ ((-1 : Int) ≥ 0) by omega, ↓reduceDIte, hq, ↓reduceIte]
          exact ⟨by omega, by omega, by omega, trivial⟩
        · rw [hqe_def]; simp only [show uri_checked_find_byte_typed buf qs ed 35 ≥ 0 by omega, ↓reduceDIte, hq, ↓reduceIte]
          exact ⟨by omega, by omega, by omega, trivial⟩
      · left; rw [← hqs_eq, ← hqe_eq]; simp only [hq, ↓reduceDIte, ↓reduceIte]; exact ⟨rfl, rfl, rfl⟩
    by_cases hqrc : (if _h : has_q = true then uri_checked_validate_qf_typed buf qs qe flags else 0) < 0
    · simp only [hqrc, ↓reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
    · simp only [hqrc, ↓reduceDIte]
      generalize hnext_eq : (if _h : has_q = true then qe else pe) = next
      have hnext : pos ≤ next ∧ next ≤ ed := by
        have hne : next = if has_q = true then qe else pe := by rw [← hnext_eq]; simp only [dite_eq_ite]
        rcases hq_ok with ⟨_, _, h⟩ | ⟨_, _, _, h⟩ <;> omega
      generalize hhf_eq : (if _h : next < ed then decide (uri_checked_get_u8_typed buf next = 35) else false) = has_f
      by_cases hf16 : (if _h : has_f = true then uri_checked_flag_set_p_typed flags 16 else false) = true
      · simp only [hf16, ↓reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
      · simp only [hf16, Bool.false_eq_true, ↓reduceDIte]
        by_cases hhasf : has_f = true
        · simp only [hhasf, ↓reduceDIte]
          have hnext_lt : next < ed := by
            by_cases hlt : next < ed
            · exact hlt
            · exfalso; rw [← hhf_eq] at hhasf; simp only [hlt, ↓reduceDIte] at hhasf; exact Bool.false_ne_true hhasf
          by_cases hfrc : uri_checked_validate_qf_typed buf (next + 1) ed flags < 0
          · simp only [hfrc, ↓reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
          · simp only [hfrc, ↓reduceDIte]; intro _
            have hsl := meta_write_slots m hm sid colon hs he hk pt ps pe qs qe (next + 1) ed
            unfold uri_spans_ok; dsimp only at hsl ⊢
            rw [hsl.1, hsl.2.1, hsl.2.2.1, hsl.2.2.2.1, hsl.2.2.2.2.1, hsl.2.2.2.2.2.1,
                hsl.2.2.2.2.2.2.1, hsl.2.2.2.2.2.2.2.1, hsl.2.2.2.2.2.2.2.2.1,
                hsl.2.2.2.2.2.2.2.2.2.1, hsl.2.2.2.2.2.2.2.2.2.2.1, hsl.2.2.2.2.2.2.2.2.2.2.2]
            refine ⟨hsid.1, hsid.2, hcol.1, hcol.2, hhost, hps.1, hpe_b.1, hpe_b.2, ?_, Or.inr ⟨by omega, by omega, by omega⟩⟩
            rcases hq_ok with ⟨h1, h2, _⟩ | ⟨h1, h2, h3, _⟩
            · exact Or.inl ⟨h1, h2⟩
            · exact Or.inr ⟨h1, h2, h3⟩
        · simp only [hhasf, Bool.false_eq_true, ↓reduceDIte]; intro _
          have hsl := meta_write_slots m hm sid colon hs he hk pt ps pe qs qe (-1) (-1)
          unfold uri_spans_ok; dsimp only at hsl ⊢
          rw [hsl.1, hsl.2.1, hsl.2.2.1, hsl.2.2.2.1, hsl.2.2.2.2.1, hsl.2.2.2.2.2.1,
              hsl.2.2.2.2.2.2.1, hsl.2.2.2.2.2.2.2.1, hsl.2.2.2.2.2.2.2.2.1,
              hsl.2.2.2.2.2.2.2.2.2.1, hsl.2.2.2.2.2.2.2.2.2.2.1, hsl.2.2.2.2.2.2.2.2.2.2.2]
          refine ⟨hsid.1, hsid.2, hcol.1, hcol.2, hhost, hps.1, hpe_b.1, hpe_b.2, ?_, Or.inl ⟨rfl, rfl⟩⟩
          rcases hq_ok with ⟨h1, h2, _⟩ | ⟨h1, h2, h3, _⟩
          · exact Or.inl ⟨h1, h2⟩
          · exact Or.inr ⟨h1, h2, h3⟩

private theorem dite_spans {c : Prop} [Decidable c] {t : c → List Int} {e : ¬c → List Int}
    {pos ed : Int}
    (ht : ∀ h, uri_checked_uri_meta_rc_typed (t h) > 0 → uri_spans_ok (t h) pos ed)
    (he : ∀ h, uri_checked_uri_meta_rc_typed (e h) > 0 → uri_spans_ok (e h) pos ed) :
    uri_checked_uri_meta_rc_typed (dite c t e) > 0 → uri_spans_ok (dite c t e) pos ed := by
  by_cases h : c
  · simp only [h, ↓reduceDIte]; exact ht h
  · simp only [h, ↓reduceDIte]; exact he h

private theorem fail_spans_absurd (m : List Int) (hm : 12 ≤ aI64VecLenTyped m) (err pos ed : Int)
    (herr : err ≤ 0) :
    uri_checked_uri_meta_rc_typed (uri_checked_meta_fail_typed m err) > 0 →
      uri_spans_ok (uri_checked_meta_fail_typed m err) pos ed := by
  intro hrc; rw [meta_fail_rc m hm] at hrc; omega

private theorem validate_authority_into_spans_ok (buf : List Int) (pos sid colon as_ ed flags : Int)
    (m : List Int) (hm : 12 ≤ aI64VecLenTyped m)
    (hpos : 0 ≤ pos) (hsid : 1 ≤ sid ∧ sid ≤ 6) (hcol : pos < colon ∧ colon < ed)
    (has_ : pos ≤ as_ ∧ as_ ≤ ed) :
    uri_checked_uri_meta_rc_typed (uri_checked_validate_authority_into_typed buf sid colon as_ ed flags m) > 0 →
      uri_spans_ok (uri_checked_validate_authority_into_typed buf sid colon as_ ed flags m) pos ed := by
  unfold uri_checked_validate_authority_into_typed
  have hae : as_ ≤ uri_checked_find_auth_typed buf as_ ed ∧ uri_checked_find_auth_typed buf as_ ed ≤ ed := by
    have hnot : (decide (as_ < 0) || decide (as_ > ed)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold uri_checked_find_auth_typed
    simp only [hnot, Bool.false_eq_true, ↓reduceDIte]
    exact scan_stop_loop_bounds buf as_ ed 5 (ed - as_) (by omega) has_.2
  have hatp := find_byte_bounds buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 (by omega) hae.1
  apply dite_spans
  · intro _; exact fail_spans_absurd m hm (-6) pos ed (by omega)
  · intro _; apply dite_spans
    · intro _; exact fail_spans_absurd m hm (-6) pos ed (by omega)
    · intro _; apply dite_spans
      · intro hneg; exact fail_spans_absurd m hm _ pos ed (by omega)
      · intro _
        have hhps : pos ≤ (if _h : uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 ≥ 0
                           then uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 + 1 else as_) ∧
                    (if _h : uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 ≥ 0
                     then uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 + 1 else as_) ≤
                      uri_checked_find_auth_typed buf as_ ed := by
          rcases hatp with hneg | hrange
          · simp only [hneg, show ¬ ((-1 : Int) ≥ 0) by omega, ↓reduceDIte]; omega
          · simp only [show uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 ≥ 0 by omega, ↓reduceDIte]; omega
        apply dite_spans
        · intro hbr
          have hps_lt : (if _h : uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 ≥ 0
                         then uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 + 1 else as_) <
                          uri_checked_find_auth_typed buf as_ ed := by
            by_cases hlt : (if _h : uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 ≥ 0
                            then uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 + 1 else as_) <
                             uri_checked_find_auth_typed buf as_ ed
            · exact hlt
            · exfalso; simp only [hlt, ↓reduceDIte] at hbr; exact Bool.false_ne_true hbr
          have hcb := find_byte_bounds buf
            ((if _h : uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 ≥ 0
              then uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 + 1 else as_) + 1)
            (uri_checked_find_auth_typed buf as_ ed) 93 (by omega) (by omega)
          apply dite_spans
          · intro _; exact fail_spans_absurd m hm (-7) pos ed (by omega)
          · intro hcb0
            rcases hcb with h | hcb_rng
            · exfalso; omega
            · apply dite_spans
              · intro _; exact fail_spans_absurd m hm (-7) pos ed (by omega)
              · intro _; apply dite_spans
                · intro _
                  exact validate_tail_into_spans_ok buf pos sid colon _ _ 3 (-1) _ ed flags m hm
                    hpos hsid hcol (Or.inr ⟨by omega, by omega, by omega, by omega, by omega, Or.inl rfl⟩) ⟨by omega, hae.2⟩
                · intro _; apply dite_spans
                  · intro _
                    have hpv_b := validate_port_bounds buf
                      (uri_checked_find_byte_typed buf
                        ((if _h : uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 ≥ 0
                          then uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 + 1 else as_) + 1)
                        (uri_checked_find_auth_typed buf as_ ed) 93 + 2)
                      (uri_checked_find_auth_typed buf as_ ed)
                    apply dite_spans
                    · intro hneg; exact fail_spans_absurd m hm _ pos ed (by omega)
                    · intro hge
                      rcases hpv_b with h | hpv_rng
                      · exfalso; omega
                      · exact validate_tail_into_spans_ok buf pos sid colon _ _ 3 _ _ ed flags m hm
                          hpos hsid hcol (Or.inr ⟨by omega, by omega, by omega, by omega, by omega, Or.inr hpv_rng⟩) ⟨by omega, hae.2⟩
                  · intro _; exact fail_spans_absurd m hm (-7) pos ed (by omega)
        · intro _
          let hps_v := if _h : uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 ≥ 0
                       then uri_checked_find_byte_typed buf as_ (uri_checked_find_auth_typed buf as_ ed) 64 + 1 else as_
          let ae_v := uri_checked_find_auth_typed buf as_ ed
          have hcp := find_byte_bounds buf hps_v ae_v 58 (by omega) hhps.2
          let cp_v := uri_checked_find_byte_typed buf hps_v ae_v 58
          let he_v := if _h : cp_v ≥ 0 then cp_v else ae_v
          have hhe : hps_v ≤ he_v ∧ he_v ≤ ae_v := by
            unfold he_v
            rcases hcp with h | h
            · simp only [cp_v, h, show ¬ ((-1 : Int) ≥ 0) by omega, ↓reduceDIte]; omega
            · simp only [cp_v, show cp_v ≥ 0 by omega, ↓reduceDIte]; omega
          have hhk_b := validate_host_range buf hps_v he_v sid flags
          apply dite_spans
          · intro hneg; exact fail_spans_absurd m hm _ pos ed (by omega)
          · intro hhk0
            rcases hhk_b with h | hhk_rng
            · exfalso; dsimp only [hps_v, he_v, cp_v, ae_v] at h; omega
            · apply dite_spans
              · intro _
                have hpv_b := validate_port_bounds buf (cp_v + 1) ae_v
                apply dite_spans
                · intro hneg; exact fail_spans_absurd m hm _ pos ed (by omega)
                · intro hge
                  rcases hpv_b with h | hpv_rng
                  · exfalso; dsimp only [hps_v, he_v, cp_v, ae_v] at h; omega
                  · exact validate_tail_into_spans_ok buf pos sid colon hps_v he_v _ _ ae_v ed flags m hm
                      hpos hsid hcol (Or.inr ⟨hhk_rng.1, hhk_rng.2, hhps.1, hhe.1, by omega, Or.inr hpv_rng⟩) ⟨by omega, hae.2⟩
              · intro _
                exact validate_tail_into_spans_ok buf pos sid colon hps_v he_v _ (-1) ae_v ed flags m hm
                  hpos hsid hcol (Or.inr ⟨hhk_rng.1, hhk_rng.2, hhps.1, hhe.1, by omega, Or.inl rfl⟩) ⟨by omega, hae.2⟩

/-- TRUE UNIVERSAL `-into` Reused-Metadata Overwrite & Nonzero-Offset Span-Bounds Validity Theorem:
    1. **Reused-metadata overwrite independence:** for ANY `buf`, ANY `pos n flags mask cap`, and ANY
       two 12-slot metadata buffers `m1 m2` (even when `m1` has arbitrary stale/dirty contents!),
       `uri-validate-into buf pos n flags mask cap m1 = uri-validate-into buf pos n flags mask cap m2`!
    2. **Universal span-bounds validity (including arbitrary nonzero offsets `pos > 0`!):**
       for ANY `buf`, `pos n flags mask cap`, and `m` (`len ≥ 12`), whenever `uri-meta-rc out > 0`,
       ALL 12 returned metadata slots lie strictly within `[pos, pos + n]` with valid `scheme_id ∈ 1..6`,
       `host_kind ∈ 0..3`, and `port = -1 ∨ 1 ≤ port ≤ 65535`! -/
theorem uri_validate_into_reused_and_spans_universal (buf : List Int) (pos n flags mask cap : Int) :
    (∀ m1 m2 : List Int, aI64VecLenTyped m1 = 12 → aI64VecLenTyped m2 = 12 →
      uri_checked_uri_validate_into_typed buf pos n flags mask cap m1 =
        uri_checked_uri_validate_into_typed buf pos n flags mask cap m2) ∧
    (∀ m : List Int, 12 ≤ aI64VecLenTyped m →
      let out := uri_checked_uri_validate_into_typed buf pos n flags mask cap m
      uri_checked_uri_meta_rc_typed out > 0 →
      0 ≤ pos ∧ 0 ≤ n ∧ pos + n ≤ aU8VecLenTyped buf ∧ uri_spans_ok out pos (pos + n)) := by
  constructor
  · intro m1 m2 h1 h2
    unfold uri_checked_uri_validate_into_typed
    simp -zeta -zetaDelta only [h1, h2, show ¬ ((12 : Int) < 12) by omega, ↓reduceDIte]
    apply dite_eq_congr <;> intro _
    · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
    · apply dite_eq_congr <;> intro _
      · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
      · apply dite_eq_congr <;> intro _
        · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
        · dsimp only
          apply dite_eq_congr <;> intro _
          · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
          · apply dite_eq_congr <;> intro _
            · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
            · apply dite_eq_congr <;> intro _
              · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
              · apply dite_eq_congr <;> intro _
                · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
                · apply dite_eq_congr <;> intro _
                  · exact validate_authority_into_indep12 _ _ _ _ _ _ m1 m2 h1 h2
                  · apply dite_eq_congr <;> intro _
                    · rw [meta_fail_eq_list_of_len12 m1 h1, meta_fail_eq_list_of_len12 m2 h2]
                    · exact validate_tail_into_indep12 _ _ _ _ _ _ _ _ _ _ m1 m2 h1 h2
  · intro m hm
    dsimp only
    unfold uri_checked_uri_validate_into_typed
    simp -zeta -zetaDelta only [show ¬ (aI64VecLenTyped m < 12) by omega, ↓reduceDIte]
    by_cases hbad : (if _h : (!uri_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
                     else if _h : (!uri_checked_uri_flags_valid_p_typed flags) = true then true
                     else decide (cap < 1)) = true
    · simp -zeta -zetaDelta only [hbad, ↓reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
    · have hbadF : (if _h : (!uri_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
                    else if _h : (!uri_checked_uri_flags_valid_p_typed flags) = true then true
                    else decide (cap < 1)) = false := by
        cases h : (if _h : (!uri_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true
                   else if _h : (!uri_checked_uri_flags_valid_p_typed flags) = true then true
                   else decide (cap < 1))
        · rfl
        · exact absurd h hbad
      simp -zeta -zetaDelta only [hbadF, Bool.false_eq_true, ↓reduceDIte]
      have hsp : uri_checked_check_span_typed (aU8VecLenTyped buf) pos n = true := by
        cases h : uri_checked_check_span_typed (aU8VecLenTyped buf) pos n
        · exfalso; apply hbad; simp only [h, Bool.not_false, ↓reduceDIte]
        · rfl
      have hsp_b := (check_span_iff _ _ _).mp hsp
      by_cases hgt : n > cap
      · simp -zeta -zetaDelta only [hgt, ↓reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
      · simp -zeta -zetaDelta only [hgt, ↓reduceDIte]
        by_cases hn0 : n = 0
        · simp -zeta -zetaDelta only [hn0, ↓reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
        · simp -zeta -zetaDelta only [hn0, ↓reduceDIte]
          dsimp only
          by_cases hsc : uri_checked_scan_illegal_typed buf pos (pos + n) < 0
          · simp -zeta -zetaDelta only [hsc, ↓reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
          · simp -zeta -zetaDelta only [hsc, ↓reduceDIte]
            by_cases hcol0 : uri_checked_find_colon_typed buf pos (pos + n) < 0
            · simp -zeta -zetaDelta only [hcol0, ↓reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
            · simp -zeta -zetaDelta only [hcol0, ↓reduceDIte]
              have hcol_lt : pos ≤ uri_checked_find_colon_typed buf pos (pos + n) ∧ uri_checked_find_colon_typed buf pos (pos + n) < pos + n := by
                have hnot : (decide (pos < 0) || decide (pos > pos + n)) = false := by
                  simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
                unfold uri_checked_find_colon_typed at hcol0 ⊢
                simp only [hnot, Bool.false_eq_true, ↓reduceDIte] at hcol0 ⊢
                have hjb := scan_stop_loop_bounds buf pos (pos + n) 1 (pos + n - pos) (by omega) (by omega)
                generalize hj_eq : uri_checked_scan_stop_loop_typed buf pos (pos + n) 1 (pos + n - pos) (by omega) = j at hjb hcol0 ⊢
                by_cases hj : (if _h : j < pos + n then decide (uri_checked_get_u8_typed buf j = 58) else false) = true
                · simp only [hj, ↓reduceDIte]
                  have hjlt : j < pos + n := by
                    by_cases hlt : j < pos + n
                    · exact hlt
                    · exfalso; simp only [hlt, ↓reduceDIte] at hj; exact Bool.false_ne_true hj
                  exact ⟨hjb.1, hjlt⟩
                · simp only [hj, Bool.false_eq_true, ↓reduceDIte] at hcol0; omega
              have hsid_r := classify_scheme_range buf pos (uri_checked_find_colon_typed buf pos (pos + n))
              by_cases hsid0 : uri_checked_classify_scheme_typed buf pos (uri_checked_find_colon_typed buf pos (pos + n)) < 0
              · simp -zeta -zetaDelta only [hsid0, ↓reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
              · simp -zeta -zetaDelta only [hsid0, ↓reduceDIte]
                have hsid_ok : 1 ≤ uri_checked_classify_scheme_typed buf pos (uri_checked_find_colon_typed buf pos (pos + n)) ∧
                    uri_checked_classify_scheme_typed buf pos (uri_checked_find_colon_typed buf pos (pos + n)) ≤ 6 ∧
                    pos < uri_checked_find_colon_typed buf pos (pos + n) := by rcases hsid_r with h | h <;> omega
                by_cases hall : (!uri_checked_uri_scheme_allowed_p_typed mask (uri_checked_classify_scheme_typed buf pos (uri_checked_find_colon_typed buf pos (pos + n)))) = true
                · simp -zeta -zetaDelta only [hall, ↓reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
                · simp -zeta -zetaDelta only [hall, Bool.false_eq_true, ↓reduceDIte]
                  by_cases hss : (if _h : (uri_checked_find_colon_typed buf pos (pos + n) + 1) + 2 ≤ pos + n then
                                    if _h : uri_checked_get_u8_typed buf (uri_checked_find_colon_typed buf pos (pos + n) + 1) = 47 then
                                      decide (uri_checked_get_u8_typed buf ((uri_checked_find_colon_typed buf pos (pos + n) + 1) + 1) = 47)
                                    else false
                                  else false) = true
                  · simp -zeta -zetaDelta only [hss, ↓reduceDIte]
                    have hass : (uri_checked_find_colon_typed buf pos (pos + n) + 1) + 2 ≤ pos + n := by
                      by_cases hle : (uri_checked_find_colon_typed buf pos (pos + n) + 1) + 2 ≤ pos + n
                      · exact hle
                      · exfalso; simp only [hle, ↓reduceDIte] at hss; exact Bool.false_ne_true hss
                    intro hrc
                    refine ⟨by omega, by omega, by omega,
                      validate_authority_into_spans_ok buf pos _ _ _ (pos + n) flags m hm
                        (by omega) ⟨hsid_ok.1, hsid_ok.2.1⟩ ⟨hsid_ok.2.2, hcol_lt.2⟩ ⟨by omega, hass⟩ hrc⟩
                  · simp -zeta -zetaDelta only [hss, Bool.false_eq_true, ↓reduceDIte]
                    by_cases hsid5 : uri_checked_classify_scheme_typed buf pos (uri_checked_find_colon_typed buf pos (pos + n)) ≤ 5
                    · simp -zeta -zetaDelta only [hsid5, ↓reduceDIte]; intro hrc; rw [meta_fail_rc m hm] at hrc; omega
                    · simp -zeta -zetaDelta only [hsid5, ↓reduceDIte]
                      intro hrc
                      refine ⟨by omega, by omega, by omega,
                        validate_tail_into_spans_ok buf pos _ _ (-1) (-1) 0 (-1) _ (pos + n) flags m hm
                          (by omega) ⟨hsid_ok.1, hsid_ok.2.1⟩ ⟨hsid_ok.2.2, hcol_lt.2⟩
                          (Or.inl ⟨rfl, rfl, rfl, rfl⟩) ⟨by omega, by omega⟩ hrc⟩

/-- Concrete Nonzero-Offset (`pos = 3`), Reused Dirty-`meta` Overwrite, and Undersized-`meta` (`< 12`)
    Witnesses (complementing `uri_validate_into_reused_and_spans_universal`). -/
theorem uri_validate_into_nonzero_offset_witnesses :
    let buf : List Int := [88, 88, 88, 104, 116, 116, 112, 115, 58, 47, 47, 97, 46, 99, 111, 109, 58, 52, 52, 51, 47, 112, 63, 113, 61, 49, 35, 102, 89, 89]
    let dirty : List Int := [99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99]
    let m1 := uri_checked_uri_validate_into_typed buf 3 25 15 63 1024 dirty
    let m2 := uri_checked_uri_validate_into_typed ([106, 97, 118, 97, 115, 99, 114, 105, 112, 116, 58, 49] : List Int) 0 12 31 (-1) 1024 m1
    let small : List Int := [7, 7, 7]
    m1 = [2, 8, 11, 16, 1, 443, 20, 22, 23, 26, 27, 28] ∧
    m2 = [-12, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1] ∧
    uri_checked_uri_validate_into_typed buf 3 25 15 63 1024 small = small ∧
    uri_checked_uri_meta_rc_typed (uri_checked_uri_validate_into_typed buf 3 25 15 63 1024 small) = -1 := by
  dsimp only
  simp only [eval_uri_validate_into_eq]
  decide

/-! ## Section 7: Universal 61-Bit Fixnum Range Safety, Overflow Guards & Exact Encoder Roundtrip -/

private theorem pct_len_loop_range_nat (k : Nat) :
    ∀ (src : List Int) (i ed acc : Int),
      0 ≤ acc → acc ≤ 1152921504606846975 →
      uri_checked_pct_len_loop_typed src i ed acc (↑k) (by omega) = -1 ∨
      (0 ≤ uri_checked_pct_len_loop_typed src i ed acc (↑k) (by omega) ∧
       uri_checked_pct_len_loop_typed src i ed acc (↑k) (by omega) ≤ 1152921504606846975) := by
  induction k with
  | zero =>
    intro src i ed acc h0 h1
    unfold uri_checked_pct_len_loop_typed
    by_cases hg : i ≥ ed <;> simp only [hg, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte] <;> exact Or.inr ⟨h0, h1⟩
  | succ m ih =>
    intro src i ed acc h0 h1
    rw [uri_checked_pct_len_loop_typed.eq_def]
    by_cases hg : i ≥ ed
    · simp only [hg, ↓reduceDIte]; exact Or.inr ⟨h0, h1⟩
    · simp only [hg, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte]
      by_cases hcls : uri_checked_uri_byte_in_class_p_typed 11 (uri_checked_get_u8_typed src i) = true
      · simp only [hcls, ↓reduceDIte]
        by_cases hov : acc > uri_checked_max_fixnum_typed - 1
        · simp only [hov, ↓reduceDIte]; exact Or.inl trivial
        · simp only [hov, ↓reduceDIte, show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
          unfold uri_checked_max_fixnum_typed at hov
          exact ih src (i + 1) ed (acc + 1) (by omega) (by omega)
      · simp only [hcls, Bool.false_eq_true, ↓reduceDIte]
        by_cases hov : acc > uri_checked_max_fixnum_typed - 3
        · simp only [hov, ↓reduceDIte]; exact Or.inl trivial
        · simp only [hov, ↓reduceDIte, show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
          unfold uri_checked_max_fixnum_typed at hov
          exact ih src (i + 1) ed (acc + 3) (by omega) (by omega)

/-- TRUE UNIVERSAL 61-Bit Signed Fixnum Range Safety Theorem for `add-bounded`, `uri-encode-origin-size`,
    `uri-pct-encoded-len-for`, and `uri-pct-encoded-len`:
    1. `add-bounded a b = a + b` iff `0 ≤ a ∧ 0 ≤ b ∧ a + b ≤ 2^60 - 1`, else `-1`.
    2. For ALL `sl hl port pl ql fl : Int`, `uri-encode-origin-size` ALWAYS returns `-1` or `[4, 2^60 - 1]`.
    3. For ALL `sl hl port pl fl : Int`, `query-len = max-fixnum` ALWAYS returns `-1` (zero intermediate `+ 1` overflow!).
    4. For ALL `sl hl port pl ql : Int`, `frag-len = max-fixnum` ALWAYS returns `-1` (zero intermediate `+ 1` overflow!).
    5. For ALL `raw nu : Int`, `uri-pct-encoded-len-for` ALWAYS returns `-1` or `[0, 2^60 - 1]`.
    6. For ALL `src pos n`, `uri-pct-encoded-len` ALWAYS returns `-1` or `[0, 2^60 - 1]`. -/
theorem uri_61bit_range_safety_universal :
    (∀ a b : Int,
      uri_checked_add_bounded_typed a b =
        if 0 ≤ a ∧ 0 ≤ b ∧ a + b ≤ 1152921504606846975 then a + b else -1) ∧
    (∀ sl hl port pl ql fl : Int,
      let r := uri_checked_uri_encode_origin_size_typed sl hl port pl ql fl
      r = -1 ∨ (4 ≤ r ∧ r ≤ 1152921504606846975)) ∧
    (∀ sl hl port pl fl : Int,
      uri_checked_uri_encode_origin_size_typed sl hl port pl 1152921504606846975 fl = -1) ∧
    (∀ sl hl port pl ql : Int,
      uri_checked_uri_encode_origin_size_typed sl hl port pl ql 1152921504606846975 = -1) ∧
    (∀ raw nu : Int,
      let r := uri_checked_uri_pct_encoded_len_for_typed raw nu
      r = -1 ∨ (0 ≤ r ∧ r ≤ 1152921504606846975)) ∧
    (∀ (src : List Int) (pos n : Int),
      let r := uri_checked_uri_pct_encoded_len_typed src pos n
      r = -1 ∨ (0 ≤ r ∧ r ≤ 1152921504606846975)) := by
  have hadd : ∀ a b : Int,
      uri_checked_add_bounded_typed a b =
        if 0 ≤ a ∧ 0 ≤ b ∧ a + b ≤ 1152921504606846975 then a + b else -1 := by
    intro a b
    unfold uri_checked_add_bounded_typed uri_checked_max_fixnum_typed
    by_cases ha : a < 0
    · simp only [ha, ↓reduceDIte, show ¬ (0 ≤ a ∧ 0 ≤ b ∧ a + b ≤ 1152921504606846975) by omega, ↓reduceIte]
    · by_cases hb : b < 0
      · simp only [ha, hb, ↓reduceDIte, show ¬ (0 ≤ a ∧ 0 ≤ b ∧ a + b ≤ 1152921504606846975) by omega, ↓reduceIte]
      · by_cases hov : a > 1152921504606846975 - b
        · simp only [ha, hb, hov, decide_true, ↓reduceDIte,
                     show ¬ (0 ≤ a ∧ 0 ≤ b ∧ a + b ≤ 1152921504606846975) by omega, ↓reduceIte]
        · simp only [ha, hb, hov, decide_false, Bool.false_eq_true, ↓reduceDIte]
          split
          · rfl
          · exfalso; omega
  have hstep_rng : ∀ x y : Int, (x = -1 ∨ (4 ≤ x ∧ x ≤ 1152921504606846975)) →
      let z := uri_checked_add_bounded_typed x y
      z = -1 ∨ (4 ≤ z ∧ z ≤ 1152921504606846975) := by
    intro x y hx; dsimp only; rw [hadd]
    split
    · rename_i h; rcases hx with h1 | h2
      · omega
      · exact Or.inr ⟨by omega, by omega⟩
    · exact Or.inl rfl
  refine ⟨hadd, ?_, ?_, ?_, ?_, ?_⟩
  · intro sl hl port pl ql fl
    dsimp only; unfold uri_checked_uri_encode_origin_size_typed
    extract_lets pdig
    split
    · exact Or.inl rfl
    · rename_i s0 s1 s2 s3 s4 hcond
      have hge : 1 ≤ sl ∧ 0 ≤ hl ∧ 0 ≤ pdig ∧ 0 ≤ pl ∧ -1 ≤ ql ∧ -1 ≤ fl := by
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hcond; omega
      have hs0 : s0 = -1 ∨ (4 ≤ s0 ∧ s0 ≤ 1152921504606846975) := by
        unfold s0; rw [hadd]; split
        · rename_i h; exact Or.inr ⟨by omega, by omega⟩
        · exact Or.inl rfl
      have hs1 : s1 = -1 ∨ (4 ≤ s1 ∧ s1 ≤ 1152921504606846975) := hstep_rng s0 hl hs0
      have hs2 : s2 = -1 ∨ (4 ≤ s2 ∧ s2 ≤ 1152921504606846975) := by
        unfold s2; split
        · exact hs1
        · exact hstep_rng _ pdig (hstep_rng s1 1 hs1)
      have hs3 : s3 = -1 ∨ (4 ≤ s3 ∧ s3 ≤ 1152921504606846975) := hstep_rng s2 pl hs2
      have hs4 : s4 = -1 ∨ (4 ≤ s4 ∧ s4 ≤ 1152921504606846975) := by
        unfold s4; split
        · exact hs3
        · exact hstep_rng _ ql (hstep_rng s3 1 hs3)
      split
      · exact hs4
      · exact hstep_rng _ fl (hstep_rng s4 1 hs4)
  · intro sl hl port pl fl
    unfold uri_checked_uri_encode_origin_size_typed
    extract_lets pdig
    split
    · rfl
    · rename_i s0 s1 s2 s3 s4 hcond
      have hge : 1 ≤ sl ∧ 0 ≤ hl ∧ 0 ≤ pdig ∧ 0 ≤ pl ∧ -1 ≤ fl := by
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hcond; omega
      have hs0 : s0 = -1 ∨ (4 ≤ s0 ∧ s0 ≤ 1152921504606846975) := by
        unfold s0; rw [hadd]; split
        · rename_i h; exact Or.inr ⟨by omega, by omega⟩
        · exact Or.inl rfl
      have hs1 : s1 = -1 ∨ (4 ≤ s1 ∧ s1 ≤ 1152921504606846975) := hstep_rng s0 hl hs0
      have hs2 : s2 = -1 ∨ (4 ≤ s2 ∧ s2 ≤ 1152921504606846975) := by
        unfold s2; split
        · exact hs1
        · exact hstep_rng _ pdig (hstep_rng s1 1 hs1)
      have hs3 : s3 = -1 ∨ (4 ≤ s3 ∧ s3 ≤ 1152921504606846975) := hstep_rng s2 pl hs2
      have hs3_1 := hstep_rng s3 1 hs3
      have hs4_eq : s4 = -1 := by
        unfold s4
        simp only [show ¬ ((1152921504606846975 : Int) < 0) by omega, ↓reduceDIte]
        rw [hadd]; split
        · rename_i h; exfalso; rcases hs3_1 with h1 | h2 <;> omega
        · rfl
      rw [hs4_eq]
      split
      · rfl
      · rw [show uri_checked_add_bounded_typed (-1) 1 = -1 by decide, hadd]
        split
        · rename_i h; omega
        · rfl
  · intro sl hl port pl ql
    unfold uri_checked_uri_encode_origin_size_typed
    extract_lets pdig
    split
    · rfl
    · rename_i s0 s1 s2 s3 s4 hcond
      have hge : 1 ≤ sl ∧ 0 ≤ hl ∧ 0 ≤ pdig ∧ 0 ≤ pl ∧ -1 ≤ ql := by
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hcond; omega
      have hs0 : s0 = -1 ∨ (4 ≤ s0 ∧ s0 ≤ 1152921504606846975) := by
        unfold s0; rw [hadd]; split
        · rename_i h; exact Or.inr ⟨by omega, by omega⟩
        · exact Or.inl rfl
      have hs1 : s1 = -1 ∨ (4 ≤ s1 ∧ s1 ≤ 1152921504606846975) := hstep_rng s0 hl hs0
      have hs2 : s2 = -1 ∨ (4 ≤ s2 ∧ s2 ≤ 1152921504606846975) := by
        unfold s2; split
        · exact hs1
        · exact hstep_rng _ pdig (hstep_rng s1 1 hs1)
      have hs3 : s3 = -1 ∨ (4 ≤ s3 ∧ s3 ≤ 1152921504606846975) := hstep_rng s2 pl hs2
      have hs4 : s4 = -1 ∨ (4 ≤ s4 ∧ s4 ≤ 1152921504606846975) := by
        unfold s4; split
        · exact hs3
        · exact hstep_rng _ ql (hstep_rng s3 1 hs3)
      have hs4_1 := hstep_rng s4 1 hs4
      simp only [show ¬ ((1152921504606846975 : Int) < 0) by omega, ↓reduceDIte]
      rw [hadd]; split
      · rename_i h; exfalso; rcases hs4_1 with h1 | h2 <;> omega
      · rfl
  · intro raw nu
    dsimp only; unfold uri_checked_uri_pct_encoded_len_for_typed uri_checked_max_fixnum_typed
    by_cases h1 : raw < 0
    · simp only [h1, ↓reduceDIte]; exact Or.inl trivial
    · by_cases h2 : nu < 0
      · simp only [h1, h2, ↓reduceDIte]; exact Or.inl trivial
      · by_cases h3 : nu > raw
        · simp only [h1, h2, h3, ↓reduceDIte]; exact Or.inl trivial
        · by_cases h4 : raw > 1152921504606846975
          · simp only [h1, h2, h3, h4, ↓reduceDIte]; exact Or.inl trivial
          · by_cases h5 : nu > Int.fdiv (1152921504606846975 - raw) 2
            · simp only [h1, h2, h3, h4, h5, decide_true, ↓reduceDIte]; exact Or.inl trivial
            · simp only [h1, h2, h3, h4, h5, decide_false, Bool.false_eq_true, ↓reduceDIte]
              rw [Int.fdiv_eq_ediv] at h5
              simp only [show (0 : Int) ≤ 2 by omega, true_or, ↓reduceIte, Int.sub_zero] at h5
              exact Or.inr ⟨by omega, by omega⟩
  · intro src pos n
    dsimp only; unfold uri_checked_uri_pct_encoded_len_typed
    by_cases hcs : uri_checked_check_span_typed (aU8VecLenTyped src) pos n = true
    · simp only [hcs, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      have hsp_b := (check_span_iff _ _ _).mp hcs
      obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le hsp_b.2.2.2.1
      have hr := pct_len_loop_range_nat k src pos (pos + n) 0 (by omega) (by omega)
      simpa only [hk] using hr
    · have hcsF : uri_checked_check_span_typed (aU8VecLenTyped src) pos n = false := by
        cases h : uri_checked_check_span_typed (aU8VecLenTyped src) pos n
        · rfl
        · exact absurd h hcs
      simp only [hcsF, Bool.not_false, ↓reduceDIte]; exact Or.inl trivial

/-- Concrete 61-bit signed fixnum (`2^60 - 1 = 1152921504606846975`) boundary & overflow witnesses
    for `add-bounded`, `uri-pct-encoded-len-for`, `uri-port-digits`, and `uri-encode-origin-size`
    (complementing `uri_61bit_range_safety_universal`). -/
theorem uri_size_helpers_61bit_overflow_exact :
    uri_checked_max_fixnum_typed = 1152921504606846975 ∧
    uri_checked_add_bounded_typed 1152921504606846974 1 = 1152921504606846975 ∧
    uri_checked_add_bounded_typed 1152921504606846975 1 = -1 ∧
    uri_checked_add_bounded_typed (-1) 0 = -1 ∧
    uri_checked_uri_pct_encoded_len_for_typed 384307168202282325 384307168202282325 = 1152921504606846975 ∧
    uri_checked_uri_pct_encoded_len_for_typed 384307168202282326 384307168202282326 = -1 ∧
    uri_checked_uri_pct_encoded_len_for_typed 1152921504606846975 0 = 1152921504606846975 ∧
    uri_checked_uri_pct_encoded_len_for_typed 1152921504606846976 0 = -1 ∧
    uri_checked_uri_pct_encoded_len_for_typed 5 6 = -1 ∧
    uri_checked_uri_port_digits_typed (-1) = 0 ∧
    uri_checked_uri_port_digits_typed 1 = 1 ∧
    uri_checked_uri_port_digits_typed 80 = 2 ∧
    uri_checked_uri_port_digits_typed 443 = 3 ∧
    uri_checked_uri_port_digits_typed 8443 = 4 ∧
    uri_checked_uri_port_digits_typed 65535 = 5 ∧
    uri_checked_uri_port_digits_typed 0 = -9 ∧
    uri_checked_uri_port_digits_typed 65536 = -9 ∧
    uri_checked_uri_encode_origin_size_typed 5 1152921504606846967 (-1) 0 (-1) (-1) = 1152921504606846975 ∧
    uri_checked_uri_encode_origin_size_typed 5 1152921504606846968 (-1) 0 (-1) (-1) = -1 ∧
    uri_checked_uri_encode_origin_size_typed 5 5 (-1) 1 1152921504606846975 (-1) = -1 ∧
    uri_checked_uri_encode_origin_size_typed 5 5 (-1) 1 (-1) 1152921504606846975 = -1 ∧
    uri_checked_uri_encode_origin_size_typed 5 1152921504606846975 (-1) 1 5 (-1) = -1 ∧
    uri_checked_uri_encode_origin_size_typed 5 1152921504606846975 (-1) 1 (-1) 5 = -1 ∧
    uri_checked_uri_encode_origin_size_typed 5 10 8443 9 3 (-1) = 36 ∧
    uri_checked_uri_encode_origin_size_typed 0 10 (-1) 0 (-1) (-1) = -1 ∧
    uri_checked_uri_encode_origin_size_typed 5 10 0 0 (-1) (-1) = -1 ∧
    uri_checked_uri_encode_origin_size_typed 5 10 65536 0 (-1) (-1) = -1 := by
  decide

set_option maxRecDepth 4096 in
/-- Canonical uppercase percent-encoder soundness: exact length, canonical `%XX` output,
    unreserved preservation, undersized-buffer rejection (`-5`), and unchanged `dst` on error. -/
theorem uri_pct_encode_canonical_exact :
    let raw : List Int := [97, 32, 98, 47, 99, 126, 45, 46, 95, 48, 57, 33]
    let enc : List Int := [97, 37, 50, 48, 98, 37, 50, 70, 99, 126, 45, 46, 95, 48, 57, 37, 50, 49]
    uri_checked_uri_pct_encoded_len_typed raw 0 12 = 18 ∧
    uri_checked_uri_pct_encoded_len_typed raw (-1) 12 = -1 ∧
    uri_checked_uri_pct_encode_check_typed raw 0 12 17 0 = -5 ∧
    uri_checked_uri_pct_encode_check_typed raw 0 12 18 0 = 18 ∧
    uri_checked_uri_pct_encode_into_typed raw 0 12 (aU8VecMakeTyped 18 0) 0 = enc ∧
    uri_checked_uri_pct_encode_into_typed raw 0 12 (aU8VecMakeTyped 4 7) 0 = aU8VecMakeTyped 4 7 ∧
    uri_checked_uri_pct_encode_checked_typed raw 0 12 = ResultResult.result_ok enc := by
  dsimp only
  simp only [uri_checked_uri_pct_encode_checked_typed, eval_pct_encoded_len_eq,
             eval_pct_encode_check_eq, eval_pct_encode_into_eq]
  decide

/-- Checked origin URI encoder validation & security rejection: rejects dangerous schemes (`-12`,
    for ALL masks), disallowed schemes (`-13`), illegal bytes (`-3`), bad scheme (`-2`), bad IPv6 (`-7`),
    smuggled `@` / `:` / `/` in host (`-8`), bad port (`-9`), relative path or traversal (`-10`),
    bad query/fragment (`-11`), rejected fragment (`-14`), undersized `dst` (`-1`), and leaves `dst` unchanged on error. -/
theorem uri_encode_origin_errors_exact :
    let empty : List Int := []
    uri_checked_uri_encode_origin_check_typed ([106, 97, 118, 97, 115, 99, 114, 105, 112, 116] : List Int) ([120, 46, 99, 111, 109] : List Int) (-1) ([47] : List Int) false empty false empty 0 (-1) 64 0 = -12 ∧
    uri_checked_uri_encode_origin_check_typed ([104, 116, 116, 112] : List Int) ([120, 46, 99, 111, 109] : List Int) (-1) ([47] : List Int) false empty false empty 31 2 64 0 = -13 ∧
    uri_checked_uri_encode_origin_check_typed ([49, 98, 97, 100] : List Int) ([120, 46, 99, 111, 109] : List Int) (-1) ([47] : List Int) false empty false empty 31 63 64 0 = -2 ∧
    uri_checked_uri_encode_origin_check_typed ([104, 116, 116, 112, 115] : List Int) ([120, 92, 121, 46, 99, 111, 109] : List Int) (-1) ([47] : List Int) false empty false empty 0 (-1) 64 0 = -3 ∧
    uri_checked_uri_encode_origin_check_typed ([104, 116, 116, 112, 115] : List Int) ([91, 49, 58, 58, 50, 58, 58, 51, 93] : List Int) (-1) ([47] : List Int) false empty false empty 31 63 64 0 = -7 ∧
    uri_checked_uri_encode_origin_check_typed ([104, 116, 116, 112, 115] : List Int) ([97, 64, 101, 118, 105, 108, 46, 99, 111, 109] : List Int) (-1) ([47] : List Int) false empty false empty 0 63 64 0 = -8 ∧
    uri_checked_uri_encode_origin_check_typed ([104, 116, 116, 112, 115] : List Int) ([97, 46, 99, 111, 109, 58, 56, 48] : List Int) (-1) ([47] : List Int) false empty false empty 0 63 64 0 = -8 ∧
    uri_checked_uri_encode_origin_check_typed ([104, 116, 116, 112, 115] : List Int) ([97, 46, 99, 111, 109, 47, 120] : List Int) (-1) ([47] : List Int) false empty false empty 0 63 64 0 = -8 ∧
    uri_checked_uri_encode_origin_check_typed ([104, 116, 116, 112, 115] : List Int) ([97, 46, 99, 111, 109] : List Int) 0 ([47] : List Int) false empty false empty 31 63 64 0 = -9 ∧
    uri_checked_uri_encode_origin_check_typed ([104, 116, 116, 112, 115] : List Int) ([97, 46, 99, 111, 109] : List Int) (-1) ([114, 101, 108] : List Int) false empty false empty 0 63 64 0 = -10 ∧
    uri_checked_uri_encode_origin_check_typed ([104, 116, 116, 112, 115] : List Int) ([97, 46, 99, 111, 109] : List Int) (-1) ([47, 46, 46, 47, 120] : List Int) false empty false empty 31 63 64 0 = -10 ∧
    uri_checked_uri_encode_origin_check_typed ([104, 116, 116, 112, 115] : List Int) ([97, 46, 99, 111, 109] : List Int) (-1) ([47] : List Int) true ([97, 35, 98] : List Int) false empty 0 63 64 0 = -11 ∧
    uri_checked_uri_encode_origin_check_typed ([104, 116, 116, 112, 115] : List Int) ([97, 46, 99, 111, 109] : List Int) (-1) ([47] : List Int) false empty true ([116, 111, 112] : List Int) 31 63 64 0 = -14 ∧
    uri_checked_uri_encode_origin_check_typed ([104, 116, 116, 112, 115] : List Int) ([97, 46, 99, 111, 109] : List Int) (-1) ([47] : List Int) false empty false empty 31 63 4 0 = -1 ∧
    uri_checked_uri_encode_origin_into_typed ([106, 97, 118, 97, 115, 99, 114, 105, 112, 116] : List Int) ([120, 46, 99, 111, 109] : List Int) (-1) ([47] : List Int) false empty false empty 0 (-1) (aU8VecMakeTyped 4 9) 0 = aU8VecMakeTyped 4 9 := by
  dsimp only
  simp only [eval_encode_origin_check_eq, eval_encode_origin_into_eq]
  decide

/-- End-to-end structural validation proofs across HTTPS/LDH, HTTP/IPv4, HTTP/IPv6+port+query+frag,
    WS, WSS, FTP, and authority-less URN, verifying EVERY metadata slot `[0..11]`. -/
theorem uri_end_to_end_structural_validation :
    let m1 := uri_checked_uri_validate_into_typed ([104, 116, 116, 112, 115, 58, 47, 47, 97, 112, 105, 46, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 58, 56, 52, 52, 51, 47, 118, 49, 47, 111, 107, 63, 107, 61, 49] : List Int) 0 38 31 63 4096 uri_checked_uri_meta_new_typed
    let m2 := uri_checked_uri_validate_into_typed ([104, 116, 116, 112, 58, 47, 47, 49, 50, 55, 46, 48, 46, 48, 46, 49, 47, 104, 101, 97, 108, 116, 104] : List Int) 0 23 31 63 4096 uri_checked_uri_meta_new_typed
    let m3 := uri_checked_uri_validate_into_typed ([104, 116, 116, 112, 58, 47, 47, 91, 58, 58, 49, 93, 58, 56, 48, 56, 48, 47, 97, 63, 98, 61, 50, 35, 116, 111, 112] : List Int) 0 27 15 63 4096 uri_checked_uri_meta_new_typed
    let m4 := uri_checked_uri_validate_into_typed ([117, 114, 110, 58, 105, 115, 98, 110, 58, 48, 52, 53, 49, 52, 53, 48, 53, 50, 51] : List Int) 0 19 0 63 4096 uri_checked_uri_meta_new_typed
    m1 = [2, 5, 8, 23, 1, 8443, 28, 34, 35, 38, -1, -1] ∧
    m2 = [1, 4, 7, 16, 2, -1, 16, 23, -1, -1, -1, -1] ∧
    m3 = [1, 4, 7, 12, 3, 8080, 17, 19, 20, 23, 24, 27] ∧
    m4 = [6, 3, -1, -1, 0, -1, 4, 19, -1, -1, -1, -1] ∧
    uri_checked_uri_validate_strict_typed ([119, 115, 58, 47, 47, 115, 46, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47, 108, 105, 118, 101] : List Int) 0 23 63 4096 = 3 ∧
    uri_checked_uri_validate_strict_typed ([119, 115, 115, 58, 47, 47, 115, 46, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47, 108, 105, 118, 101] : List Int) 0 24 63 4096 = 4 ∧
    uri_checked_uri_validate_strict_typed ([102, 116, 112, 58, 47, 47, 102, 46, 101, 120, 97, 109, 112, 108, 101, 46, 99, 111, 109, 47, 112, 117, 98] : List Int) 0 23 63 4096 = 5 := by
  dsimp only
  simp only [uri_checked_uri_validate_strict_typed, eval_uri_validate_eq, eval_uri_validate_into_eq]
  decide

set_option maxRecDepth 4096 in
/-- Exact Checked Origin Encoder Roundtrip & 12-Slot Field Recovery Theorem:
    Encoding components via `uri-encode-origin-into` and validating the resulting bytes via
    `uri-validate-into` recovers the EXACT `scheme_id`, `scheme_end`, `host_start`, `host_end`,
    `host_kind`, `port`, `path_start`, `path_end`, `query_start`, `query_end`, `frag_start`,
    and `frag_end` for BOTH IPv6+port+query (strict) and IPv4+port+query+fragment URIs! -/
theorem uri_encode_origin_roundtrip_recovery :
    let empty : List Int := []
    let u1 := uri_checked_uri_encode_origin_into_typed
                ([104, 116, 116, 112, 115] : List Int) ([91, 50, 48, 48, 49, 58, 100, 98, 56, 58, 58, 49, 93] : List Int) 8443 ([47, 118, 49, 47, 105, 116, 101, 109, 115] : List Int)
                true ([107, 61, 49] : List Int) false empty 31 63 (aU8VecMakeTyped 39 0) 0
    let m1 := uri_checked_uri_validate_into_typed u1 0 39 31 63 4096 uri_checked_uri_meta_new_typed
    let u2 := uri_checked_uri_encode_origin_into_typed
                ([104, 116, 116, 112] : List Int) ([49, 57, 50, 46, 48, 46, 50, 46, 49, 48] : List Int) 8080 ([47, 97, 112, 105] : List Int)
                true ([97, 61, 49, 38, 98, 61, 50] : List Int) true ([115, 101, 99, 49] : List Int) 15 63 (aU8VecMakeTyped 39 0) 0
    let m2 := uri_checked_uri_validate_into_typed u2 0 39 15 63 4096 uri_checked_uri_meta_new_typed
    u1 = ([104, 116, 116, 112, 115, 58, 47, 47, 91, 50, 48, 48, 49, 58, 100, 98, 56, 58, 58, 49, 93, 58, 56, 52, 52, 51, 47, 118, 49, 47, 105, 116, 101, 109, 115, 63, 107, 61, 49] : List Int) ∧
    m1 = [2, 5, 8, 21, 3, 8443, 26, 35, 36, 39, -1, -1] ∧
    u2 = ([104, 116, 116, 112, 58, 47, 47, 49, 57, 50, 46, 48, 46, 50, 46, 49, 48, 58, 56, 48, 56, 48, 47, 97, 112, 105, 63, 97, 61, 49, 38, 98, 61, 50, 35, 115, 101, 99, 49] : List Int) ∧
    m2 = [1, 4, 7, 17, 2, 8080, 22, 26, 27, 34, 35, 39] := by
  dsimp only
  simp only [eval_encode_origin_into_eq, eval_uri_validate_into_eq]
  decide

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
