-- @alien-proof: proof-of-unshipped
-- Only some theorems in this file detect regressions in shipped .aln code.
-- Mixed sources, so it takes the weaker class. proto_ids.aln and aot_arm64_enc.aln ship. lib/touch/layout_v2.aln is a
-- copy of the C layout engine that no other shipped module imports.
import TouchExtracted
import AlienTypedPrelude

/-
  Formal safety and correctness proofs over AlienTouch code mechanically extracted by
  `alien-lean` from three `lib/touch/*.aln` modules, two that ship and one copy
  (zero hand-transcribed models, Init-only Lean 4.36.0):
    1. `lib/touch/proto_ids.aln`      -- Profile admission, scalar/string prop
       partition, default-value validity, permanent event hole 10, singleton
       app-level `AM_EV_LIFECYCLE`, native-view binding isolation, capability
       monotonicity, and LazyList physical surface / row / coverage bounds.
    2. `lib/touch/aot_arm64_enc.aln`  -- ARMv8-A A64 direct-AOT machine-code
       encoders (`cc-invert`, `ADD`/`SUB`/`ADDS`/`SUBS`/`CMP`/`CMN` imm,
       `MOVZ`/`MOVN`/`MOVK`, `B`/`BL`/`B.cond`, `LDR`/`STR` X, `RET`/`NOP`/`CSET`/`CSEL`):
       32-bit word bounds, field recovery, `XZR` destination invariant, and
       pairwise opcode disjointness.
    3. `lib/touch/layout_v2.aln`      -- Variable-height LazyList height clamp,
       TOUCH 4.1 29-bit `lv2-len` envelope clamp, and exact RTL horizontal
       mirror involution.
-/

set_option maxRecDepth 4096
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

namespace TouchExtractedProof

open AlienPrelude
open AlienTypedPrelude
open TouchExtracted

-- ===========================================================================
-- Private 61-bit fixnum and unsigned 32-bit bitwise helpers
-- ===========================================================================

/-- Signed 61-bit Alien fixnum domain: `[-2^60, 2^60 - 1]`. -/
def inFix61 (n : Int) : Prop := -aFxHalf <= n /\ n < aFxHalf

private theorem f61 {n : Int} (h1 : -1152921504606846976 <= n) (h2 : n < 1152921504606846976) : inFix61 n :=
  And.intro h1 h2

private theorem in61 {n : Int} (h : inFix61 n) : aIn61 (AVal.int n) = true := alien_in61_of_bounds h

private theorem ret61 {n : Int} (h : inFix61 n) : aRet61 (AVal.int n) = AVal.int n := alien_ret61_of_bounds h

private theorem fxW {n : Int} (h : inFix61 n) : aFxWrap n = n := alien_fxWrap_of_bounds h

private theorem w61 (n : Int) : inFix61 (aFxWrap n) := alien_fxWrap_bounds n

private theorem tB (b : Bool) : aTruth (aBool b) = b := by cases b <;> rfl

private theorem fxBin {a b : Int} (ha : inFix61 a) (hb : inFix61 b) :
    aFxAnd (AVal.int a) (AVal.int b) = AVal.int (aFxAndInt a b) /\
    aFxOr (AVal.int a) (AVal.int b) = AVal.int (aFxOrInt a b) /\
    aFxXor (AVal.int a) (AVal.int b) = AVal.int (aFxXorInt a b) /\
    aFxShl (AVal.int a) (AVal.int b) = AVal.int (aFxShlInt a b) /\
    aFxSub (AVal.int a) (AVal.int b) = AVal.int (aFxSubInt a b) := by
  simp only [aFxAnd, aFxOr, aFxXor, aFxShl, aFxSub, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb,
    Bool.and_self, reduceIte, and_self]

private theorem emodM {n : Int} (h0 : 0 <= n) (h1 : n < 2305843009213693952) : Int.emod n aFxModVal = n :=
  Int.emod_eq_of_lt h0 h1

private theorem wrapN (n : Nat) (h : n < 1152921504606846976) : aFxWrap (Int.ofNat n) = (n : Int) :=
  alien_fxWrap_ofNat h

/-- Unsigned word arithmetic for the A64 encoders: on non-negative words below `2^32`, `aFxOrInt` of
    disjoint bit ranges is addition, `aFxShlInt` is multiplication by a power of two, and `aFxAndInt`
    with a low mask `2^k - 1` is the identity on values below `2^k`. -/
private theorem wOr (k : Nat) {x y : Int} (hx0 : 0 <= x) (hx : x < 4294967296) (hxk : x % 2 ^ k = 0)
    (hy0 : 0 <= y) (hy : y < 2 ^ k) (hy32 : y < 4294967296) : aFxOrInt x y = x + y := by
  cases Int.eq_ofNat_of_zero_le hx0; rename_i a ha; cases Int.eq_ofNat_of_zero_le hy0; rename_i b hb
  subst ha hb
  have hp : ((2 ^ k : Nat) : Int) = 2 ^ k := Int.natCast_pow 2 k
  rw [<- hp] at hy hxk; rw [<- Int.natCast_emod] at hxk
  have ha' : a = 2 ^ k * (a / 2 ^ k) := by have := Nat.div_add_mod a (2 ^ k); omega
  have hor : a ||| b = a + b := by rw [ha']; exact (Nat.two_pow_add_eq_or_of_lt (by omega) _).symm
  simp only [aFxOrInt, emodM (Int.natCast_nonneg a) (show (a : Int) < 2305843009213693952 by omega),
    emodM (Int.natCast_nonneg b) (show (b : Int) < 2305843009213693952 by omega), Int.toNat_natCast, hor,
    wrapN _ (show a + b < 1152921504606846976 by omega)]
  omega

private theorem wShl (s : Nat) {x t : Int} (ht : t = s) (hs : s < 64) (hx0 : 0 <= x)
    (hx : x * 2 ^ s < 1152921504606846976) : aFxShlInt x t = x * 2 ^ s := by
  cases Int.eq_ofNat_of_zero_le hx0; rename_i a ha; subst ha ht
  have hp : ((2 ^ s : Nat) : Int) = 2 ^ s := Int.natCast_pow 2 s
  rw [<- hp, <- Int.natCast_mul] at hx |-
  have hs' : (Int.emod (aFxWrap (s : Int)) 64).toNat = s := by
    rw [fxW (f61 (by omega) (by omega))]; change ((s : Int) % 64).toNat = s
    rw [Int.emod_eq_of_lt (by omega) (by omega), Int.toNat_natCast]
  have := Nat.le_mul_of_pos_right a (Nat.two_pow_pos s)
  simp only [aFxShlInt, hs', emodM (Int.natCast_nonneg a) (show (a : Int) < 2305843009213693952 by omega),
    Int.toNat_natCast, Nat.shiftLeft_eq, wrapN _ (show a * 2 ^ s < 1152921504606846976 by omega)]

private theorem wAnd (k : Nat) {x m : Int} (hm : m = 2 ^ k - 1) (hk : k < 60) (hx0 : 0 <= x) (hx : x < 2 ^ k) :
    aFxAndInt x m = x := by
  cases Int.eq_ofNat_of_zero_le hx0; rename_i a ha; subst ha hm
  have hp : ((2 ^ k : Nat) : Int) = 2 ^ k := Int.natCast_pow 2 k
  have hk' : 2 ^ k < 1152921504606846976 := Nat.lt_of_lt_of_le (Nat.pow_lt_pow_right (by omega) hk) (by decide)
  have h1 := Nat.two_pow_pos k
  rw [<- hp] at hx |-; rw [show ((2 ^ k : Nat) : Int) - 1 = ((2 ^ k - 1 : Nat) : Int) by omega]
  simp only [aFxAndInt, emodM (Int.natCast_nonneg a) (show (a : Int) < 2305843009213693952 by omega),
    emodM (Int.natCast_nonneg (2 ^ k - 1)) (show ((2 ^ k - 1 : Nat) : Int) < 2305843009213693952 by omega),
    Int.toNat_natCast, Nat.and_two_pow_sub_one_eq_mod, Nat.mod_eq_of_lt (show a < 2 ^ k by omega),
    wrapN _ (show a < 1152921504606846976 by omega)]

private theorem shlK (s : Nat) {x p : Int} (hp : (2 : Int) ^ s = p) (hs : s < 64) (hx0 : 0 <= x)
    (hx : x * p < 1152921504606846976) : aFxShlInt x s = x * p := by
  subst hp; exact wShl s rfl hs hx0 hx

private theorem orK (k : Nat) {x y p : Int} (hp : (2 : Int) ^ k = p) (hx0 : 0 <= x) (hx : x < 4294967296)
    (hxk : x % p = 0) (hy0 : 0 <= y) (hy : y < p) (hy32 : y < 4294967296) : aFxOrInt x y = x + y := by
  subst hp; exact wOr k hx0 hx hxk hy0 hy hy32

private theorem shlAll {x : Int} (h0 : 0 <= x) (h : x < 4294967296) : aFxShlInt x 5 = x * 32 /\
    aFxShlInt x 10 = x * 1024 /\ aFxShlInt x 12 = x * 4096 /\ aFxShlInt x 16 = x * 65536 /\
    aFxShlInt x 21 = x * 2097152 := And.intro (shlK 5 (by decide) (by decide) h0 (by omega)) (And.intro
  (shlK 10 (by decide) (by decide) h0 (by omega)) (And.intro (shlK 12 (by decide) (by decide) h0 (by omega))
  (And.intro (shlK 16 (by decide) (by decide) h0 (by omega)) (shlK 21 (by decide) (by decide) h0 (by omega)))))

private theorem or5 {x y : Int} (h0 : 0 <= x) (h1 : x < 4294967296) (h2 : x % 32 = 0) (h3 : 0 <= y) (h4 : y < 32) :
    aFxOrInt x y = x + y := orK 5 (by decide) h0 h1 h2 h3 h4 (by omega)
private theorem or10 {x y : Int} (h0 : 0 <= x) (h1 : x < 4294967296) (h2 : x % 1024 = 0) (h3 : 0 <= y)
    (h4 : y < 1024) : aFxOrInt x y = x + y := orK 10 (by decide) h0 h1 h2 h3 h4 (by omega)
private theorem or12 {x y : Int} (h0 : 0 <= x) (h1 : x < 4294967296) (h2 : x % 4096 = 0) (h3 : 0 <= y)
    (h4 : y < 4096) : aFxOrInt x y = x + y := orK 12 (by decide) h0 h1 h2 h3 h4 (by omega)
private theorem or16 {x y : Int} (h0 : 0 <= x) (h1 : x < 4294967296) (h2 : x % 65536 = 0) (h3 : 0 <= y)
    (h4 : y < 65536) : aFxOrInt x y = x + y := orK 16 (by decide) h0 h1 h2 h3 h4 (by omega)
private theorem or21 {x y : Int} (h0 : 0 <= x) (h1 : x < 4294967296) (h2 : x % 2097152 = 0) (h3 : 0 <= y)
    (h4 : y < 2097152) : aFxOrInt x y = x + y := orK 21 (by decide) h0 h1 h2 h3 h4 (by omega)
private theorem or22 {x y : Int} (h0 : 0 <= x) (h1 : x < 4294967296) (h2 : x % 4194304 = 0) (h3 : 0 <= y)
    (h4 : y < 4194304) : aFxOrInt x y = x + y := orK 22 (by decide) h0 h1 h2 h3 h4 (by omega)
private theorem or23 {x y : Int} (h0 : 0 <= x) (h1 : x < 4294967296) (h2 : x % 8388608 = 0) (h3 : 0 <= y)
    (h4 : y < 8388608) : aFxOrInt x y = x + y := orK 23 (by decide) h0 h1 h2 h3 h4 (by omega)
private theorem or24 {x y : Int} (h0 : 0 <= x) (h1 : x < 4294967296) (h2 : x % 16777216 = 0) (h3 : 0 <= y)
    (h4 : y < 16777216) : aFxOrInt x y = x + y := orK 24 (by decide) h0 h1 h2 h3 h4 (by omega)
private theorem or26 {x y : Int} (h0 : 0 <= x) (h1 : x < 4294967296) (h2 : x % 67108864 = 0) (h3 : 0 <= y)
    (h4 : y < 67108864) : aFxOrInt x y = x + y := orK 26 (by decide) h0 h1 h2 h3 h4 (by omega)

private theorem and15 {x : Int} (h0 : 0 <= x) (h : x < 16) : aFxAndInt x 15 = x := wAnd 4 (by decide) (by decide) h0 h
private theorem and4095 {x : Int} (h0 : 0 <= x) (h : x < 4096) : aFxAndInt x 4095 = x :=
  wAnd 12 (by decide) (by decide) h0 h
private theorem and65535 {x : Int} (h0 : 0 <= x) (h : x < 65536) : aFxAndInt x 65535 = x :=
  wAnd 16 (by decide) (by decide) h0 h

private theorem orHiLo {h l y : Int} (h0 : 0 <= h) (hh : h < 4294967296) (hhk : h % 4194304 = 0) (l0 : 0 <= l)
    (hl : l < 32) (y0 : 0 <= y) (hyk : y % 32 = 0) (hy : y < 4194304) : aFxOrInt (h + l) y = h + l + y := by
  cases Int.eq_ofNat_of_zero_le h0; rename_i a ha; cases Int.eq_ofNat_of_zero_le l0; rename_i b hb
  cases Int.eq_ofNat_of_zero_le y0; rename_i c hc; subst ha hb hc
  have ea : a = 2 ^ 22 * (a / 2 ^ 22) := by have := Nat.div_add_mod a (2 ^ 22); omega
  have ec : c = 2 ^ 5 * (c / 2 ^ 5) := by have := Nat.div_add_mod c (2 ^ 5); omega
  have e1 : a + b = a ||| b := by rw [ea]; exact Nat.two_pow_add_eq_or_of_lt (by omega) _
  have e2 : c + b = c ||| b := by rw [ec]; exact Nat.two_pow_add_eq_or_of_lt (by omega) _
  have e3 : a + (c + b) = a ||| (c + b) := by rw [ea]; exact Nat.two_pow_add_eq_or_of_lt (by omega) _
  have hor : (a + b) ||| c = a + b + c := by
    rw [e1, Nat.or_assoc, Nat.or_comm b c, <- e2, <- e3]; omega
  rw [show (a : Int) + (b : Int) = ((a + b : Nat) : Int) by omega]
  simp only [aFxOrInt, emodM (Int.natCast_nonneg (a + b)) (show ((a + b : Nat) : Int) < 2305843009213693952 by omega),
    emodM (Int.natCast_nonneg c) (show (c : Int) < 2305843009213693952 by omega), Int.toNat_natCast, hor,
    wrapN _ (show a + b + c < 1152921504606846976 by omega)]
  omega

private theorem aval_clamp_int {x lo hi : Int} (hx : inFix61 x) (hlo : inFix61 lo) (hhi : inFix61 hi) :
    touch_proto_ids_am_clamp_i64 (AVal.int x) (AVal.int lo) (AVal.int hi) =
      AVal.int (touch_proto_ids_am_clamp_i64_typed x lo hi) := by
  unfold touch_proto_ids_am_clamp_i64 touch_proto_ids_am_clamp_i64_typed
  simp only [in61 hx, in61 hlo, in61 hhi, alien_aGuard_true, aLt, aGt, tB]
  by_cases h1 : x < lo <;> by_cases h2 : x > hi <;> simp only [h1, h2, decide_true, decide_false, Bool.false_eq_true,
    tB, reduceIte, reduceDIte, ret61 hx, ret61 hlo, ret61 hhi]

-- ===========================================================================
-- Part 1: Protocol Profiles, Prop Partition, Events & LazyList (proto_ids.aln)
-- ===========================================================================

/-- T1: `am-profile-valid-p` accepts exclusively LEGACY_V1 (0), WAVE3_V1 (1), and UI_V1 (2). -/
theorem t1_profile_valid_exact (p : Int) :
    touch_proto_ids_am_profile_valid_p_typed p = true <-> p = 0 \/ p = 1 \/ p = 2 := by
  simp only [touch_proto_ids_am_profile_valid_p_typed, Bool.or_eq_true, decide_eq_true_eq]
  omega

/-- T2: `am-profile-view-count` and `am-profile-view-admitted-p` match exact per-profile bounds. -/
theorem t2_profile_view_count_and_admitted (p k : Int) :
    (touch_proto_ids_am_profile_view_count_typed 0 = 12 /\
     touch_proto_ids_am_profile_view_count_typed 1 = 12 /\
     touch_proto_ids_am_profile_view_count_typed 2 = 13) /\
    (touch_proto_ids_am_profile_view_admitted_p_typed p k = true <->
      ((p = 0 \/ p = 1) /\ 0 <= k /\ k < 12) \/ (p = 2 /\ 0 <= k /\ k < 13)) := by
  refine And.intro (by decide) ?_
  by_cases hk : k >= 0 <;> by_cases hp0 : p = 0 <;> by_cases hp1 : p = 1 <;> by_cases hp2 : p = 2 <;>
    simp [touch_proto_ids_am_profile_view_admitted_p_typed, touch_proto_ids_am_profile_view_count_typed,
      hk, hp0, hp1, hp2] <;> omega

/-- T3: Profile view admission is strictly monotone across Legacy (0) subset of Wave3 (1) subset of UI_V1 (2). -/
theorem t3_profile_view_monotone (k : Int) :
    (touch_proto_ids_am_profile_view_admitted_p_typed 0 k = true ->
      touch_proto_ids_am_profile_view_admitted_p_typed 1 k = true) /\
    (touch_proto_ids_am_profile_view_admitted_p_typed 1 k = true ->
      touch_proto_ids_am_profile_view_admitted_p_typed 2 k = true) := by
  rw [(t2_profile_view_count_and_admitted 0 k).2, (t2_profile_view_count_and_admitted 1 k).2,
    (t2_profile_view_count_and_admitted 2 k).2]; omega

/-- T4: Scalar i32 props and UTF-8 string props are strictly disjoint for every profile and prop ID. -/
theorem t4_profile_prop_i32_str_disjoint (p pid : Int) :
    Not (touch_proto_ids_am_profile_prop_i32_p_typed p pid = true /\
       touch_proto_ids_am_profile_prop_str_p_typed p pid = true) := by
  simp only [touch_proto_ids_am_profile_prop_i32_p_typed, touch_proto_ids_am_profile_prop_str_p_typed]
  intro h; have h1 := h.1; have h2 := h.2; clear h
  repeat' split at h1
  all_goals repeat' split at h2
  all_goals first | contradiction | (simp only [Bool.and_eq_true, decide_eq_true_eq] at h1 h2; omega)

/-- T5: Scalar i32 prop admission is monotone across Legacy (0) subset of Wave3 (1) subset of UI_V1 (2). -/
theorem t5_profile_prop_i32_monotone (pid : Int) :
    (touch_proto_ids_am_profile_prop_i32_p_typed 0 pid = true ->
      touch_proto_ids_am_profile_prop_i32_p_typed 1 pid = true) /\
    (touch_proto_ids_am_profile_prop_i32_p_typed 1 pid = true ->
      touch_proto_ids_am_profile_prop_i32_p_typed 2 pid = true) := by
  simp only [touch_proto_ids_am_profile_prop_i32_p_typed, Int.reduceEq, reduceDIte, Bool.and_eq_true,
    decide_eq_true_eq]
  omega

/-- T6: UTF-8 string prop admission is monotone across Legacy (0) subset of Wave3 (1) subset of UI_V1 (2). -/
theorem t6_profile_prop_str_monotone (pid : Int) :
    (touch_proto_ids_am_profile_prop_str_p_typed 0 pid = true ->
      touch_proto_ids_am_profile_prop_str_p_typed 1 pid = true) /\
    (touch_proto_ids_am_profile_prop_str_p_typed 1 pid = true ->
      touch_proto_ids_am_profile_prop_str_p_typed 2 pid = true) := by
  simp only [touch_proto_ids_am_profile_prop_str_p_typed, Int.reduceEq, reduceDIte, Bool.and_eq_true,
    decide_eq_true_eq]
  omega

/-- T7: Every admitted UI_V1 scalar i32 prop (1..32) has a default value accepted by `am-prop-i32-valid-p`. -/
theorem t7_prop_i32_default_always_valid (pid : Int)
    (h : touch_proto_ids_am_profile_prop_i32_p_typed 2 pid = true) :
    touch_proto_ids_am_prop_i32_valid_p_typed pid (touch_proto_ids_am_prop_i32_default_typed pid) = true := by
  simp only [touch_proto_ids_am_profile_prop_i32_p_typed, Int.reduceEq, reduceDIte, Bool.and_eq_true,
    decide_eq_true_eq] at h
  have hfin : forall i : Fin 32, touch_proto_ids_am_prop_i32_valid_p_typed ((i.val : Int) + 1)
      (touch_proto_ids_am_prop_i32_default_typed ((i.val : Int) + 1)) = true := by decide
  have := hfin (Fin.mk (pid - 1).toNat (by omega))
  rwa [show (((pid - 1).toNat : Nat) : Int) + 1 = pid by omega] at this

/-- T8: `am-prop-i32-valid-p` rejects every prop ID outside `[1, 32]`. -/
theorem t8_prop_i32_out_of_range_rejected (pid val : Int) (h : pid <= 0 \/ pid >= 33) :
    touch_proto_ids_am_prop_i32_valid_p_typed pid val = false := by
  have e : forall k : Int, 1 <= k -> k <= 32 -> (pid = k) = False := fun k h1 h2 => eq_false (by omega)
  unfold touch_proto_ids_am_prop_i32_valid_p_typed
  simp (disch := omega) only [e, decide_false, Bool.or_false, Bool.false_eq_true, reduceDIte, dite_false]

/-- T9: Event kind 10 is permanently rejected across all profiles for both wire admission and view binding. -/
theorem t9_event_hole10_permanently_rejected (p vk : Int) :
    touch_proto_ids_am_profile_event_admitted_p_typed p 10 = false /\
    touch_proto_ids_am_profile_event_bindable_p_typed p vk 10 = false := by
  refine And.intro (by by_cases hp0 : p = 0 <;> by_cases hp1 : p = 1 <;> by_cases hp2 : p = 2 <;>
    simp [touch_proto_ids_am_profile_event_admitted_p_typed, hp0, hp1, hp2]) ?_
  unfold touch_proto_ids_am_profile_event_bindable_p_typed; dsimp only
  repeat' split <;> (try rfl) <;> simp

/-- T10: `AM_EV_LIFECYCLE` (19) is wire-admitted iff `profile = UI_V1 (2)` and is never view-bindable. -/
theorem t10_lifecycle_ui_v1_only_never_bindable (p vk : Int) :
    (touch_proto_ids_am_profile_event_admitted_p_typed p 19 = true <-> p = 2) /\
    touch_proto_ids_am_profile_event_bindable_p_typed p vk 19 = false := by
  refine And.intro (by by_cases hp0 : p = 0 <;> by_cases hp1 : p = 1 <;> by_cases hp2 : p = 2 <;>
    simp [touch_proto_ids_am_profile_event_admitted_p_typed, hp0, hp1, hp2]) ?_
  unfold touch_proto_ids_am_profile_event_bindable_p_typed; dsimp only
  repeat' split <;> (try rfl) <;> simp

/-- T11: Any bindable `(profile, view_kind, ev_kind)` implies both `view_kind` and `ev_kind` are admitted. -/
theorem t11_event_bindable_implies_view_and_event_admitted (p vk ek : Int)
    (h : touch_proto_ids_am_profile_event_bindable_p_typed p vk ek = true) :
    touch_proto_ids_am_profile_view_admitted_p_typed p vk = true /\
    touch_proto_ids_am_profile_event_admitted_p_typed p ek = true := by
  have hvt : touch_proto_ids_am_profile_view_admitted_p_typed p vk = true := by
    cases hc : touch_proto_ids_am_profile_view_admitted_p_typed p vk
    . unfold touch_proto_ids_am_profile_event_bindable_p_typed at h; simp only [hc, Bool.not_false, reduceDIte] at h
      contradiction
    . rfl
  refine And.intro hvt ?_
  unfold touch_proto_ids_am_profile_event_bindable_p_typed at h
  simp only [hvt, Bool.not_true, Bool.false_eq_true, reduceDIte] at h
  simp only [touch_proto_ids_am_profile_event_admitted_p_typed]
  repeat' split at h
  all_goals first | contradiction | (subst_vars; simp only [Int.reduceEq, reduceDIte, Bool.or_eq_true,
    Bool.and_eq_true, decide_eq_true_eq] at h |-; omega)

/-- T12: `AM_EV_NATIVE_EVENT` (18) is bindable exclusively on `AM_VIEW_NATIVE` (12) under `UI_V1` (2). -/
theorem t12_native_event_only_on_native_view (p vk : Int) :
    touch_proto_ids_am_profile_event_bindable_p_typed p vk 18 = true <-> p = 2 /\ vk = 12 := by
  unfold touch_proto_ids_am_profile_event_bindable_p_typed
  refine Iff.intro (fun h => ?_) (fun h => by rw [h.1, h.2]; decide)
  repeat' split at h
  all_goals first | contradiction | (simp at h; done) |
    (simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq] at h; omega)

/-- T13: Wire event admission is monotone across Legacy (0) subset of Wave3 (1) subset of UI_V1 (2). -/
theorem t13_event_admitted_monotone (ek : Int) :
    (touch_proto_ids_am_profile_event_admitted_p_typed 0 ek = true ->
      touch_proto_ids_am_profile_event_admitted_p_typed 1 ek = true) /\
    (touch_proto_ids_am_profile_event_admitted_p_typed 1 ek = true ->
      touch_proto_ids_am_profile_event_admitted_p_typed 2 ek = true) := by
  simp only [touch_proto_ids_am_profile_event_admitted_p_typed, Int.reduceEq, reduceDIte, Bool.or_eq_true,
    Bool.and_eq_true, decide_eq_true_eq]
  omega

/-- T14: Event bindability is monotone across Legacy (0) subset of Wave3 (1) subset of UI_V1 (2). -/
theorem t14_event_bindable_monotone (vk ek : Int) :
    (touch_proto_ids_am_profile_event_bindable_p_typed 0 vk ek = true ->
      touch_proto_ids_am_profile_event_bindable_p_typed 1 vk ek = true) /\
    (touch_proto_ids_am_profile_event_bindable_p_typed 1 vk ek = true ->
      touch_proto_ids_am_profile_event_bindable_p_typed 2 vk ek = true) := by
  constructor <;> intro h
  all_goals have hv := (t11_event_bindable_implies_view_and_event_admitted _ vk ek h).1
  all_goals have hv1 := (t3_profile_view_monotone vk).1; have hv2 := (t3_profile_view_monotone vk).2
  all_goals unfold touch_proto_ids_am_profile_event_bindable_p_typed at h |-
  all_goals simp only [hv, hv1 hv, hv2 hv, Int.reduceEq, Bool.not_true, Bool.false_eq_true, reduceDIte, Bool.or_eq_true,
    Bool.and_eq_true, decide_eq_true_eq] at h |-
  all_goals omega

/-- T15: Effect admission and capability bitmasks are exact across all profiles:
    Legacy/Wave3 admit effects 1..5 (`cap_mask = 31`), UI_V1 admits effects 1..6 (`cap_mask = 63`),
    and every invalid profile rejects all effects with `cap_mask = 0`. -/
theorem t15_effect_and_cap_mask_monotone (p ef : Int) :
    (touch_proto_ids_am_profile_effect_admitted_p_typed 0 ef = true <-> 1 <= ef /\ ef <= 5) /\
    (touch_proto_ids_am_profile_effect_admitted_p_typed 1 ef = true <-> 1 <= ef /\ ef <= 5) /\
    (touch_proto_ids_am_profile_effect_admitted_p_typed 2 ef = true <-> 1 <= ef /\ ef <= 6) /\
    (touch_proto_ids_am_profile_effect_admitted_p_typed 0 ef = true ->
      touch_proto_ids_am_profile_effect_admitted_p_typed 1 ef = true) /\
    (touch_proto_ids_am_profile_effect_admitted_p_typed 1 ef = true ->
      touch_proto_ids_am_profile_effect_admitted_p_typed 2 ef = true) /\
    touch_proto_ids_am_profile_cap_mask_typed 0 = 31 /\
    touch_proto_ids_am_profile_cap_mask_typed 1 = 31 /\
    touch_proto_ids_am_profile_cap_mask_typed 2 = 63 /\
    (p < 0 \/ p >= 3 ->
      touch_proto_ids_am_profile_cap_mask_typed p = 0 /\
      touch_proto_ids_am_profile_effect_admitted_p_typed p ef = false) := by
  simp only [touch_proto_ids_am_profile_effect_admitted_p_typed, touch_proto_ids_am_profile_cap_mask_typed]
  refine And.intro (by simp) (And.intro (by simp) (And.intro (by simp) (And.intro (by simp) (And.intro
    (by simp; omega) (And.intro (by decide) (And.intro (by decide) (And.intro (by decide) fun hp => ?_)))))))
  simp [show Ne p 0 by omega, show Ne p 1 by omega, show Ne p 2 by omega]

/-- T16: `am-clamp-i64` bounds every result into `[lo, hi]` and is idempotent when `lo <= hi`. -/
theorem t16_clamp_i64_bounds_and_idempotent (x lo hi : Int) (h : lo <= hi) :
    lo <= touch_proto_ids_am_clamp_i64_typed x lo hi /\
    touch_proto_ids_am_clamp_i64_typed x lo hi <= hi /\
    touch_proto_ids_am_clamp_i64_typed (touch_proto_ids_am_clamp_i64_typed x lo hi) lo hi =
      touch_proto_ids_am_clamp_i64_typed x lo hi := by
  simp only [touch_proto_ids_am_clamp_i64_typed]
  split <;> (try split) <;> (try split) <;> (try split) <;> omega

/-- T17: `am-lazy-phys-surface-q4` equals `2 * am-lazy-max-window-span-q4` and stays positive and bounded for `scale in
    [16, 128]`. -/
theorem t17_lazy_phys_surface_double_window_span (scale : Int)
    (hlo : 16 <= scale) (hhi : scale <= 128) :
    let span := Int.fdiv (2097152 * 256) scale
    touch_proto_ids_am_lazy_max_window_span_q4 (AVal.int scale) = AVal.int span /\
    touch_proto_ids_am_lazy_phys_surface_q4 (AVal.int scale) = AVal.int (2 * span) /\
    4194304 <= span /\ span <= 33554432 := by
  have hd := Int.mul_fdiv_add_fmod (2097152 * 256) scale
  have r0 := Int.fmod_nonneg_of_pos (2097152 * 256) (show 0 < scale by omega)
  have r1 := Int.fmod_lt_of_pos (2097152 * 256) (show 0 < scale by omega)
  have B : 4194304 <= Int.fdiv (2097152 * 256) scale /\ Int.fdiv (2097152 * 256) scale <= 33554432 := by
    constructor <;> refine Int.not_lt.mp fun h => ?_
    . have := Int.mul_le_mul_of_nonneg_left (show Int.fdiv (2097152 * 256) scale <= 4194303 by omega)
        (show 0 <= scale by omega); omega
    . have := Int.mul_le_mul_of_nonneg_left (show 33554433 <= Int.fdiv (2097152 * 256) scale by omega)
        (show 0 <= scale by omega); omega
  have hs := f61 (n := scale) (by omega) (by omega)
  have hsp : touch_proto_ids_am_lazy_max_window_span_q4 (AVal.int scale) =
      AVal.int (Int.fdiv (2097152 * 256) scale) := by
    unfold touch_proto_ids_am_lazy_max_window_span_q4
    simp only [in61 hs, alien_aGuard_true, aLe, tB, show Not (scale <= 0) by omega, decide_false, aMul,
      aDiv, show (scale == 0) = false by simp; omega, Bool.false_eq_true, reduceIte]
    exact ret61 (f61 (by omega) (by omega))
  refine And.intro hsp (And.intro ?_ B)
  unfold touch_proto_ids_am_lazy_phys_surface_q4
  simp only [in61 hs, alien_aGuard_true, hsp, aMul]; exact ret61 (f61 (by omega) (by omega))

/-- T18: `am-lazy-max-rows` returns an integer in `[64, 256]` for all valid `scale in [16, 128]` and `item_h in [16,
    65536]`. -/
theorem t18_lazy_max_rows_bounded (scale item_h : Int)
    (hs0 : 16 <= scale) (hs1 : scale <= 128) (hh0 : 16 <= item_h) (hh1 : item_h <= 65536) :
    exists r : Int, touch_proto_ids_am_lazy_max_rows (AVal.int scale) (AVal.int item_h) = AVal.int r /\
      64 <= r /\ r <= 256 := by
  have h17 := t17_lazy_phys_surface_double_window_span scale hs0 hs1; dsimp only at h17
  have hd := Int.mul_fdiv_add_fmod (Int.fdiv (2097152 * 256) scale) item_h
  have r1 := Int.fmod_lt_of_pos (Int.fdiv (2097152 * 256) scale) (show 0 < item_h by omega)
  have q0 := Int.fdiv_nonneg (a := Int.fdiv (2097152 * 256) scale) (b := item_h) (by omega) (by omega)
  unfold touch_proto_ids_am_lazy_max_rows
  simp only [in61 (f61 (n := scale) (by omega) (by omega)), in61 (f61 (n := item_h) (by omega) (by omega)),
    alien_aGuard_true, h17.1, aLe, aGt, aLt, aDiv, tB, show Not (item_h <= 0) by omega, decide_false,
    show (item_h == 0) = false by simp; omega, Bool.false_eq_true, reduceIte]
  have q64 : 64 <= Int.fdiv (Int.fdiv (2097152 * 256) scale) item_h := Int.not_lt.mp fun h => by
    have := Int.mul_le_mul_of_nonneg_left (show Int.fdiv (Int.fdiv (2097152 * 256) scale) item_h <= 63 by omega)
      (show 0 <= item_h by omega); omega
  generalize Int.fdiv (Int.fdiv (2097152 * 256) scale) item_h = F at *
  by_cases hgt : F > 256
  . exact Exists.intro 256 (And.intro (by simp only [hgt, decide_true, reduceIte,
      ret61 (f61 (n := 256) (by omega) (by omega))]) (by omega))
  . exact Exists.intro F (And.intro (by simp only [hgt, show Not (F < 0) by omega, decide_false, Bool.false_eq_true,
      reduceIte, ret61 (f61 (n := F) (by omega) (by omega))]) (by omega))

/-- T19: `am-lazy-worst-vis-rows` returns an integer in `[0, total]` whenever `0 <= total`, `item_h >= 16`, and `vp` is
    bounded. -/
theorem t19_lazy_worst_vis_rows_bounded (total vp item_h : Int)
    (ht0 : 0 <= total) (ht1 : total <= 1000000) (hv0 : -1000000 <= vp) (hv1 : vp <= 536870911)
    (hh0 : 16 <= item_h) (hh1 : item_h <= 65536) :
    exists w : Int, touch_proto_ids_am_lazy_worst_vis_rows (AVal.int total) (AVal.int vp) (AVal.int item_h) = AVal.int
      w /\
      0 <= w /\ w <= total := by
  unfold touch_proto_ids_am_lazy_worst_vis_rows
  simp only [in61 (f61 (n := total) (by omega) (by omega)), in61 (f61 (n := vp) (by omega) (by omega)),
    in61 (f61 (n := item_h) (by omega) (by omega)), alien_aGuard_true, aLe, aSub, aDiv, aAdd, aGt, tB,
    alien_aBool_or_ite, show (item_h == 0) = false by simp; omega, show Not (item_h <= 0) by omega, decide_false,
    Bool.or_false, Bool.false_eq_true, reduceIte]
  by_cases hz : total <= 0 \/ vp <= 0
  . have hb : (decide (total <= 0) || decide (vp <= 0)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    refine Exists.intro 0 (And.intro ?_ (by omega))
    simp only [hb, reduceIte, ret61 (f61 (n := 0) (by omega) (by omega))]
  have hb : (decide (total <= 0) || decide (vp <= 0)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [hb, Bool.false_eq_true, reduceIte]
  have q0 := Int.fdiv_nonneg (a := vp - 1) (b := item_h) (by omega) (by omega)
  have hd := Int.mul_fdiv_add_fmod (vp - 1) item_h
  have r0 := Int.fmod_nonneg_of_pos (vp - 1) (show 0 < item_h by omega)
  have := Int.mul_le_mul_of_nonneg_left (show 1 <= item_h by omega) q0
  generalize Int.fdiv (vp - 1) item_h = F at *
  by_cases hgt : F + 2 > total
  . exact Exists.intro total (And.intro (by simp only [hgt, decide_true, reduceIte,
      ret61 (f61 (n := total) (by omega) (by omega))]) (by omega))
  . exact Exists.intro (F + 2) (And.intro (by simp only [hgt, decide_false, Bool.false_eq_true, reduceIte,
      ret61 (f61 (n := F + 2) (by omega) (by omega))]) (by omega))

/-- T20: `am-lazy-logical-base-q4` returns `0` whenever content fits in `s_phys`, and otherwise
    guarantees `0 <= b /\ b + s_phys <= content_h` (no physical-surface overshoot). -/
theorem t20_lazy_logical_base_bounded (orig span content_h scale : Int)
    (ho0 : 0 <= orig) (ho1 : orig <= 100000000000)
    (hsp0 : 0 <= span) (hsp1 : span <= 536870911)
    (hc0 : 0 <= content_h) (hc1 : content_h <= 100000000000)
    (hs0 : 16 <= scale) (hs1 : scale <= 128) :
    let s_phys := 2 * Int.fdiv (2097152 * 256) scale
    exists b : Int,
      touch_proto_ids_am_lazy_logical_base_q4 (AVal.int orig) (AVal.int span) (AVal.int content_h) (AVal.int scale) =
        AVal.int b /\
      0 <= b /\ b <= content_h /\
      (content_h <= s_phys -> b = 0) /\
      (content_h > s_phys -> b + s_phys <= content_h) := by
  have h17 := t17_lazy_phys_surface_double_window_span scale hs0 hs1; dsimp only at h17 |-
  unfold touch_proto_ids_am_lazy_logical_base_q4
  simp only [in61 (f61 (n := orig) (by omega) (by omega)), in61 (f61 (n := span) (by omega) (by omega)),
    in61 (f61 (n := content_h) (by omega) (by omega)), in61 (f61 (n := scale) (by omega) (by omega)),
    alien_aGuard_true, h17.2.1, aLe, aSub, aDiv, tB, show ((2 : Int) == 0) = false from rfl,
    Bool.false_eq_true, reduceIte]
  generalize Int.fdiv (2097152 * 256) scale = sp at *
  by_cases hfit : content_h <= 2 * sp
  . refine Exists.intro 0 (And.intro ?_ (by omega))
    simp only [hfit, decide_true, reduceIte, ret61 (f61 (n := 0) (by omega) (by omega))]
  simp only [hfit, decide_false, Bool.false_eq_true, reduceIte]
  have hd := Int.mul_fdiv_add_fmod (2 * sp - span) 2
  have r0 := Int.fmod_nonneg_of_pos (2 * sp - span) (show (0 : Int) < 2 by omega)
  have r1 := Int.fmod_lt_of_pos (2 * sp - span) (show (0 : Int) < 2 by omega)
  have hc := t16_clamp_i64_bounds_and_idempotent (orig - Int.fdiv (2 * sp - span) 2) 0 (content_h - 2 * sp) (by omega)
  rw [aval_clamp_int (f61 (by omega) (by omega)) (f61 (by omega) (by omega)) (f61 (by omega) (by omega))]
  exact Exists.intro (touch_proto_ids_am_clamp_i64_typed (orig - Int.fdiv (2 * sp - span) 2) 0 (content_h - 2 * sp))
    (And.intro (ret61 (f61 (by omega) (by omega))) (by simp only [false_implies, true_and]; omega))

/-- T21: `am-lazy-is-viewport-covered` is exact and two-sided: it rejects any out-of-bounds scroll
    offset, and for every in-bounds non-empty viewport `[y, y + fh] subset of [0, ch]` returns `true` iff
    BOTH the physical surface and materialized window fully cover `[y, y + fh]`. -/
theorem t21_lazy_viewport_covered_rejects_oob (y ch fh lb sp wo ws : Int) :
    ((y < 0 \/ (ch >= fh /\ y > ch - fh) \/ (ch < fh /\ y > 0)) ->
      touch_proto_ids_am_lazy_is_viewport_covered_typed y ch fh lb sp wo ws = false) /\
    (0 <= y /\ 0 < fh /\ y + fh <= ch ->
      (touch_proto_ids_am_lazy_is_viewport_covered_typed y ch fh lb sp wo ws = true <->
        (ch <= sp \/ (lb <= y /\ y + fh <= lb + sp)) /\
        (wo <= y /\ y + fh <= wo + ws))) := by
  unfold touch_proto_ids_am_lazy_is_viewport_covered_typed; dsimp only
  refine And.intro (fun hoob => ?_) (fun h => ?_)
  . split <;> split <;> simp only [Bool.or_eq_true, decide_eq_true_eq] at * <;> (try rfl) <;> omega
  have hns : touch_proto_ids_am_clamp_i64_typed y 0 ch = y := by
    simp only [touch_proto_ids_am_clamp_i64_typed]; split <;> (try split) <;> omega
  have hne : touch_proto_ids_am_clamp_i64_typed (y + fh) 0 ch = y + fh := by
    simp only [touch_proto_ids_am_clamp_i64_typed]; split <;> (try split) <;> omega
  simp only [show Not (ch - fh < 0) by omega, show ((decide (y < 0)) || (decide (y > ch - fh))) = false by simp; omega,
    hns, hne, show Not (y >= y + fh) by omega, Bool.false_eq_true, reduceDIte, Bool.and_eq_true, Bool.or_eq_true,
    decide_eq_true_eq]
-- ===========================================================================
-- Part 2: ARMv8-A A64 Machine-Code Encoders (aot_arm64_enc.aln)
-- ===========================================================================

/-- T22: `cc-invert` is a fixed-point-free involution on all 16 ARM64 condition codes `0..15`,
    and maps the 14 architectural conditional-branch/CSET codes `[0, 14)` into `[0, 14)`. -/
theorem t22_cc_invert_involutive (cc : Int) (h0 : 0 <= cc) (h1 : cc < 16) :
    touch_aot_arm64_enc_cc_invert_typed (touch_aot_arm64_enc_cc_invert_typed cc) = cc /\
    Ne (touch_aot_arm64_enc_cc_invert_typed cc) cc /\
    0 <= touch_aot_arm64_enc_cc_invert_typed cc /\
    touch_aot_arm64_enc_cc_invert_typed cc < 16 /\
    (cc < 14 -> touch_aot_arm64_enc_cc_invert_typed cc < 14) := by
  have hfin : forall i : Fin 16,
      touch_aot_arm64_enc_cc_invert_typed (touch_aot_arm64_enc_cc_invert_typed (i.val : Int)) = (i.val : Int) /\
      Ne (touch_aot_arm64_enc_cc_invert_typed (i.val : Int)) (i.val : Int) /\
      0 <= touch_aot_arm64_enc_cc_invert_typed (i.val : Int) /\
      touch_aot_arm64_enc_cc_invert_typed (i.val : Int) < 16 /\
      ((i.val : Int) < 14 -> touch_aot_arm64_enc_cc_invert_typed (i.val : Int) < 14) := by decide
  have := hfin (Fin.mk cc.toNat (by omega)); rw [show ((cc.toNat : Nat) : Int) = cc by omega] at this; exact this

/-- T23: `ins-add-imm`, `ins-sub-imm`, `ins-adds-imm`, `ins-subs-imm` produce exact 32-bit words with pairwise-distinct
    opcodes and explicit field injectivity on `(rd, rn, imm12)`. -/
theorem t23_ins_add_sub_imm_u32_and_distinct (rd rn imm12 rd' rn' imm12' : Nat)
    (hrd : rd < 32) (hrn : rn < 32) (himm : imm12 < 4096)
    (hrd' : rd' < 32) (hrn' : rn' < 32) (himm' : imm12' < 4096) :
    let w_add  := touch_aot_arm64_enc_ins_add_imm_typed (rd : Int) (rn : Int) (imm12 : Int)
    let w_sub  := touch_aot_arm64_enc_ins_sub_imm_typed (rd : Int) (rn : Int) (imm12 : Int)
    let w_adds := touch_aot_arm64_enc_ins_adds_imm_typed (rd : Int) (rn : Int) (imm12 : Int)
    let w_subs := touch_aot_arm64_enc_ins_subs_imm_typed (rd : Int) (rn : Int) (imm12 : Int)
    w_add  = ((2432696320 + imm12 * 1024 + rn * 32 + rd : Nat) : Int) /\
    w_sub  = ((3506438144 + imm12 * 1024 + rn * 32 + rd : Nat) : Int) /\
    w_adds = ((2969567232 + imm12 * 1024 + rn * 32 + rd : Nat) : Int) /\
    w_subs = ((4043309056 + imm12 * 1024 + rn * 32 + rd : Nat) : Int) /\
    0 <= w_add /\ w_add < 4294967296 /\
    0 <= w_sub /\ w_sub < 4294967296 /\
    0 <= w_adds /\ w_adds < 4294967296 /\
    0 <= w_subs /\ w_subs < 4294967296 /\
    Ne w_add w_sub /\ Ne w_add w_adds /\ Ne w_add w_subs /\
    Ne w_sub w_adds /\ Ne w_sub w_subs /\ Ne w_adds w_subs /\
    (w_add = touch_aot_arm64_enc_ins_add_imm_typed (rd' : Int) (rn' : Int) (imm12' : Int) ->
      rd = rd' /\ rn = rn' /\ imm12 = imm12') /\
    (w_sub = touch_aot_arm64_enc_ins_sub_imm_typed (rd' : Int) (rn' : Int) (imm12' : Int) ->
      rd = rd' /\ rn = rn' /\ imm12 = imm12') /\
    (w_adds = touch_aot_arm64_enc_ins_adds_imm_typed (rd' : Int) (rn' : Int) (imm12' : Int) ->
      rd = rd' /\ rn = rn' /\ imm12 = imm12') /\
    (w_subs = touch_aot_arm64_enc_ins_subs_imm_typed (rd' : Int) (rn' : Int) (imm12' : Int) ->
      rd = rd' /\ rn = rn' /\ imm12 = imm12') := by
  have e : forall a b c : Nat, a < 32 -> b < 32 -> c < 4096 ->
      touch_aot_arm64_enc_ins_add_imm_typed (a : Int) (b : Int) (c : Int) = 2432696320 + c * 1024 + b * 32 + a /\
      touch_aot_arm64_enc_ins_sub_imm_typed (a : Int) (b : Int) (c : Int) = 3506438144 + c * 1024 + b * 32 + a /\
      touch_aot_arm64_enc_ins_adds_imm_typed (a : Int) (b : Int) (c : Int) = 2969567232 + c * 1024 + b * 32 + a /\
      touch_aot_arm64_enc_ins_subs_imm_typed (a : Int) (b : Int) (c : Int) = 4043309056 + c * 1024 + b * 32 + a :=
    fun a b c ha hb hc => by
      simp (disch := omega) only [touch_aot_arm64_enc_ins_add_imm_typed, touch_aot_arm64_enc_ins_sub_imm_typed,
        touch_aot_arm64_enc_ins_adds_imm_typed, touch_aot_arm64_enc_ins_subs_imm_typed, shlAll, and4095, or5,
        or10, or22]; omega
  have h1 := e rd rn imm12 hrd hrn himm; have h2 := e rd' rn' imm12' hrd' hrn' himm'
  dsimp only; omega

/-- T24: `ins-cmp-imm` and `ins-cmn-imm` match `ins-subs-imm`/`ins-adds-imm` with `Rd = XZR (31)` and never collide. -/
theorem t24_ins_cmp_cmn_imm_rd_xzr_and_distinct (rn imm12 : Nat)
    (hrn : rn < 32) (himm : imm12 < 4096) :
    touch_aot_arm64_enc_ins_cmp_imm_typed (rn : Int) (imm12 : Int) =
      touch_aot_arm64_enc_ins_subs_imm_typed 31 (rn : Int) (imm12 : Int) /\
    touch_aot_arm64_enc_ins_cmn_imm_typed (rn : Int) (imm12 : Int) =
      touch_aot_arm64_enc_ins_adds_imm_typed 31 (rn : Int) (imm12 : Int) /\
    Ne (touch_aot_arm64_enc_ins_cmp_imm_typed (rn : Int) (imm12 : Int))
      (touch_aot_arm64_enc_ins_cmn_imm_typed (rn : Int) (imm12 : Int)) := by
  have h23 := t23_ins_add_sub_imm_u32_and_distinct 31 rn imm12 31 rn imm12 (by omega) hrn himm (by omega) hrn himm
  dsimp only at h23
  simp (disch := omega) only [touch_aot_arm64_enc_ins_cmp_imm_typed, touch_aot_arm64_enc_ins_cmn_imm_typed, shlAll,
    and4095, or10, show (4043309087 : Int) = 4043309056 + 31 from rfl,
    show (2969567263 : Int) = 2969567232 + 31 from rfl, orHiLo]
  rw [show (31 : Int) = ((31 : Nat) : Int) from rfl, h23.2.2.1, h23.2.2.2.1]; omega

/-- T25: `ins-movz`, `ins-movn`, `ins-movk` produce exact 32-bit words with pairwise-disjoint opcodes and explicit
    field injectivity on `(rd, imm16, hw)`. -/
theorem t25_ins_movz_movn_movk_u32_and_disjoint (rd imm16 hw rd' imm16' hw' : Nat)
    (hrd : rd < 32) (himm : imm16 < 65536) (hhw : hw < 4)
    (hrd' : rd' < 32) (himm' : imm16' < 65536) (hhw' : hw' < 4) :
    let wz := touch_aot_arm64_enc_ins_movz_typed (rd : Int) (imm16 : Int) (hw : Int)
    let wn := touch_aot_arm64_enc_ins_movn_typed (rd : Int) (imm16 : Int) (hw : Int)
    let wk := touch_aot_arm64_enc_ins_movk_typed (rd : Int) (imm16 : Int) (hw : Int)
    wz = ((3531603968 + hw * 2097152 + imm16 * 32 + rd : Nat) : Int) /\
    wn = ((2457862144 + hw * 2097152 + imm16 * 32 + rd : Nat) : Int) /\
    wk = ((4068474880 + hw * 2097152 + imm16 * 32 + rd : Nat) : Int) /\
    0 <= wz /\ wz < 4294967296 /\
    0 <= wn /\ wn < 4294967296 /\
    0 <= wk /\ wk < 4294967296 /\
    Ne wz wn /\ Ne wz wk /\ Ne wn wk /\
    (wz = touch_aot_arm64_enc_ins_movz_typed (rd' : Int) (imm16' : Int) (hw' : Int) ->
      rd = rd' /\ imm16 = imm16' /\ hw = hw') /\
    (wn = touch_aot_arm64_enc_ins_movn_typed (rd' : Int) (imm16' : Int) (hw' : Int) ->
      rd = rd' /\ imm16 = imm16' /\ hw = hw') /\
    (wk = touch_aot_arm64_enc_ins_movk_typed (rd' : Int) (imm16' : Int) (hw' : Int) ->
      rd = rd' /\ imm16 = imm16' /\ hw = hw') := by
  have e : forall a b c : Nat, a < 32 -> b < 65536 -> c < 4 ->
      touch_aot_arm64_enc_ins_movz_typed (a : Int) (b : Int) (c : Int) = 3531603968 + c * 2097152 + b * 32 + a /\
      touch_aot_arm64_enc_ins_movn_typed (a : Int) (b : Int) (c : Int) = 2457862144 + c * 2097152 + b * 32 + a /\
      touch_aot_arm64_enc_ins_movk_typed (a : Int) (b : Int) (c : Int) = 4068474880 + c * 2097152 + b * 32 + a :=
    fun a b c ha hb hc => by
      simp (disch := omega) only [touch_aot_arm64_enc_ins_movz_typed, touch_aot_arm64_enc_ins_movn_typed,
        touch_aot_arm64_enc_ins_movk_typed, shlAll, and65535, or5, or21, or23]; omega
  have h1 := e rd imm16 hw hrd himm hhw; have h2 := e rd' imm16' hw' hrd' himm' hhw'
  dsimp only; omega

/-- T26: `ins-b`, `ins-bl`, and `ins-bcond` produce exact masked 32-bit branch encodings with pairwise-disjoint opcodes
    and ARMv8-A bit 4 = 0 on `B.cond`. -/
theorem t26_ins_b_bl_bcond_u32_and_disjoint (simm26 simm19 cc : Int) :
    let wb := touch_aot_arm64_enc_ins_b_typed simm26
    let wbl := touch_aot_arm64_enc_ins_bl_typed simm26
    let wbc := touch_aot_arm64_enc_ins_bcond_typed cc simm19
    let m26 := aFxAndInt simm26 67108863
    let m19 := aFxAndInt simm19 524287
    let m4  := aFxAndInt cc 15
    wb  = 335544320 + m26 /\
    wbl = 2483027968 + m26 /\
    wbc = 1409286144 + m19 * 32 + m4 /\
    (wbc / 16) % 2 = 0 /\
    335544320 <= wb /\ wb < 402653184 /\
    2483027968 <= wbl /\ wbl < 2550136832 /\
    1409286144 <= wbc /\ wbc < 1426063360 /\
    Ne wb wbl /\ Ne wb wbc /\ Ne wbl wbc := by
  have m26 : 0 <= aFxAndInt simm26 67108863 /\ aFxAndInt simm26 67108863 <= 67108863 :=
    alien_fxAndInt_mask_bounds simm26 67108863 (by decide)
  have m19 : 0 <= aFxAndInt simm19 524287 /\ aFxAndInt simm19 524287 <= 524287 :=
    alien_fxAndInt_mask_bounds simm19 524287 (by decide)
  have m4 : 0 <= aFxAndInt cc 15 /\ aFxAndInt cc 15 <= 15 := alien_fxAndInt_mask_bounds cc 15 (by decide)
  dsimp only
  simp (disch := omega) only [touch_aot_arm64_enc_ins_b_typed, touch_aot_arm64_enc_ins_bl_typed,
    touch_aot_arm64_enc_ins_bcond_typed, shlAll, or5, or24, or26, true_and]
  omega

/-- T27: `ins-ldr-x` and `ins-str-x` produce exact 32-bit load/store words with disjoint opcodes and explicit field
    injectivity on `(rt, rn, uimm12)`. -/
theorem t27_ins_ldr_str_x_u32_and_disjoint (rt rn uimm12 rt' rn' uimm12' : Nat)
    (hrt : rt < 32) (hrn : rn < 32) (himm : uimm12 < 4096)
    (hrt' : rt' < 32) (hrn' : rn' < 32) (himm' : uimm12' < 4096) :
    let w_ldr := touch_aot_arm64_enc_ins_ldr_x_typed (rt : Int) (rn : Int) (uimm12 : Int)
    let w_str := touch_aot_arm64_enc_ins_str_x_typed (rt : Int) (rn : Int) (uimm12 : Int)
    w_ldr = ((4181721088 + uimm12 * 1024 + rn * 32 + rt : Nat) : Int) /\
    w_str = ((4177526784 + uimm12 * 1024 + rn * 32 + rt : Nat) : Int) /\
    0 <= w_ldr /\ w_ldr < 4294967296 /\
    0 <= w_str /\ w_str < 4294967296 /\
    Ne w_ldr w_str /\
    (w_ldr = touch_aot_arm64_enc_ins_ldr_x_typed (rt' : Int) (rn' : Int) (uimm12' : Int) ->
      rt = rt' /\ rn = rn' /\ uimm12 = uimm12') /\
    (w_str = touch_aot_arm64_enc_ins_str_x_typed (rt' : Int) (rn' : Int) (uimm12' : Int) ->
      rt = rt' /\ rn = rn' /\ uimm12 = uimm12') := by
  have e : forall a b c : Nat, a < 32 -> b < 32 -> c < 4096 ->
      touch_aot_arm64_enc_ins_ldr_x_typed (a : Int) (b : Int) (c : Int) = 4181721088 + c * 1024 + b * 32 + a /\
      touch_aot_arm64_enc_ins_str_x_typed (a : Int) (b : Int) (c : Int) = 4177526784 + c * 1024 + b * 32 + a :=
    fun a b c ha hb hc => by
      simp (disch := omega) only [touch_aot_arm64_enc_ins_ldr_x_typed, touch_aot_arm64_enc_ins_str_x_typed, shlAll,
        and4095, or5, or10, or22]; omega
  have h1 := e rt rn uimm12 hrt hrn himm; have h2 := e rt' rn' uimm12' hrt' hrn' himm'
  dsimp only; omega

private theorem cset_exact : forall a c : Fin 32, c.val < 16 ->
    touch_aot_arm64_enc_ins_cset_typed (a.val : Int) (c.val : Int) =
      ((2594113504 + (c.val ^^^ 1) * 4096 + a.val : Nat) : Int) := by decide +kernel

/-- T28: `ins-nop`, `ins-ret`, `ins-cset` (for architectural `cc < 14`, excluding AL/NV per ARMv8-A),
    and `ins-csel` emit exact 32-bit pairwise-disjoint ARM64 encodings. -/
theorem t28_ins_ret_nop_cset_csel_u32_and_fields (rd rn rm cc : Nat)
    (hrd : rd < 32) (hrn : rn < 32) (hrm : rm < 32) (hcc : cc < 14) :
    let w_nop  := touch_aot_arm64_enc_ins_nop_typed
    let w_ret  := touch_aot_arm64_enc_ins_ret_typed (rn : Int)
    let w_cset := touch_aot_arm64_enc_ins_cset_typed (rd : Int) (cc : Int)
    let w_csel := touch_aot_arm64_enc_ins_csel_typed (rd : Int) (rn : Int) (rm : Int) (cc : Int)
    w_nop  = 3573751839 /\
    w_ret  = ((3596550144 + rn * 32 : Nat) : Int) /\
    w_cset = ((2594113504 + (cc ^^^ 1) * 4096 + rd : Nat) : Int) /\
    w_csel = ((2592079872 + rm * 65536 + cc * 4096 + rn * 32 + rd : Nat) : Int) /\
    0 <= w_ret /\ w_ret < 4294967296 /\
    0 <= w_cset /\ w_cset < 4294967296 /\
    0 <= w_csel /\ w_csel < 4294967296 /\
    Ne w_nop w_ret /\ Ne w_nop w_cset /\ Ne w_nop w_csel /\
    Ne w_ret w_cset /\ Ne w_ret w_csel /\ Ne w_cset w_csel := by
  have hx : (cc ^^^ 1) < 16 := Nat.xor_lt_two_pow (n := 4) (by omega) (by omega)
  have hs := cset_exact (Fin.mk rd hrd) (Fin.mk cc (by omega)) (by simp; omega)
  have hn : touch_aot_arm64_enc_ins_nop_typed = 3573751839 := rfl
  dsimp only at hs |-
  simp (disch := omega) only [touch_aot_arm64_enc_ins_ret_typed, touch_aot_arm64_enc_ins_csel_typed, hn, hs, shlAll,
    and15, or5, or10, or12, or16, or21, true_and]
  omega

private theorem mov_exact : forall a b : Fin 32,
    touch_aot_arm64_enc_ins_mov_typed (a.val : Int) (b.val : Int) =
      ((2852127712 + b.val * 65536 + a.val : Nat) : Int) := by
  decide +kernel

/-- T32: `ins-mov` emits the exact ARMv8-A `ORR Xd, XZR, Xm` (`0xAA0003E0`) 32-bit word,
    is injective on `(rd, rm)`, and never collides with `ins-nop`/`ins-ret`/`ins-cset`/`ins-csel`. -/
theorem t32_ins_mov_u32_injective_and_distinct (rd rm rd' rm' rn cc : Nat)
    (hrd : rd < 32) (hrm : rm < 32) (hrd' : rd' < 32) (hrm' : rm' < 32)
    (hrn : rn < 32) (hcc : cc < 14) :
    let w_mov := touch_aot_arm64_enc_ins_mov_typed (rd : Int) (rm : Int)
    w_mov = ((2852127712 + rm * 65536 + rd : Nat) : Int) /\
    0 <= w_mov /\ w_mov < 4294967296 /\
    (w_mov = touch_aot_arm64_enc_ins_mov_typed (rd' : Int) (rm' : Int) -> rd = rd' /\ rm = rm') /\
    Ne w_mov touch_aot_arm64_enc_ins_nop_typed /\
    Ne w_mov (touch_aot_arm64_enc_ins_ret_typed (rn : Int)) /\
    Ne w_mov (touch_aot_arm64_enc_ins_cset_typed (rd : Int) (cc : Int)) /\
    Ne w_mov (touch_aot_arm64_enc_ins_csel_typed (rd : Int) (rn : Int) (rm : Int) (cc : Int)) := by
  have m1 := mov_exact (Fin.mk rd hrd) (Fin.mk rm hrm); have m2 := mov_exact (Fin.mk rd' hrd') (Fin.mk rm' hrm')
  have h28 := t28_ins_ret_nop_cset_csel_u32_and_fields rd rn rm cc hrd hrn hrm hcc
  have hx : (cc ^^^ 1) < 16 := Nat.xor_lt_two_pow (n := 4) (by omega) (by omega)
  dsimp only at m1 m2 h28 |-; omega

-- ===========================================================================
-- Part 3: Layout v2 VarList Height Clamp, 29-Bit Envelope & RTL Mirror (layout_v2.aln)
-- ===========================================================================

private theorem hiMask (m : Nat) (hm : m < 2 ^ 61) : m &&& (2 ^ 61 - 2 ^ 29) = 2 ^ 29 * (m / 2 ^ 29) := by
  apply Nat.eq_of_testBit_eq; intro i
  rw [Nat.testBit_and, show 2 ^ 61 - 2 ^ 29 = 2 ^ 29 * (2 ^ 32 - 1) by decide, Nat.testBit_two_pow_mul,
    Nat.testBit_two_pow_mul, Nat.testBit_two_pow_sub_one, Nat.testBit_div_two_pow]
  by_cases h1 : 29 <= i
  . by_cases h2 : i < 61
    . simp [h1, show i - 29 < 32 by omega, show i - 29 + 29 = i by omega]
    . simp [h1, show Not (i - 29 < 32) by omega, show i - 29 + 29 = i by omega,
        Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hm (Nat.pow_le_pow_right (by omega) (show 61 <= i by omega)))]
  . simp [h1]

private theorem lv2Mask {v : Int} (hv : inFix61 v) : aFxAndInt v (-536870912) = 0 <-> 0 <= v /\ v <= 536870911 := by
  unfold inFix61 aFxHalf at hv
  have hM : (Int.emod (-536870912) aFxModVal).toNat = 2 ^ 61 - 2 ^ 29 := by decide
  have em : forall x : Int, Int.emod x 2305843009213693952 = x % 2305843009213693952 := fun _ => rfl
  simp only [aFxAndInt, hM]; simp only [aFxModVal, em]
  generalize hm : (v % 2305843009213693952).toNat = m
  have hm' : (m : Int) = v % 2305843009213693952 := by omega
  rw [hiMask _ (by omega)]
  simp only [aFxWrap, aFxModVal, aFxHalf, Int.ofNat_eq_natCast, em]
  split <;> omega

/-- T29: `varlist-clamp-height` acts as the exact `[16, 65536]` clamp and is idempotent; `lv2-len`
    acts as the exact identity on `[0, 536870911]` and clamps out-of-range `inFix61` inputs to `0` / `536870911`. -/
theorem t29_varlist_clamp_height_and_lv2_len_bounds (h v : Int) (hv : inFix61 v) :
    (16 <= touch_layout_v2_varlist_clamp_height_typed h /\
     touch_layout_v2_varlist_clamp_height_typed h <= 65536 /\
     touch_layout_v2_varlist_clamp_height_typed (touch_layout_v2_varlist_clamp_height_typed h) =
       touch_layout_v2_varlist_clamp_height_typed h /\
     (16 <= h /\ h <= 65536 -> touch_layout_v2_varlist_clamp_height_typed h = h) /\
     (h < 16 -> touch_layout_v2_varlist_clamp_height_typed h = 16) /\
     (h > 65536 -> touch_layout_v2_varlist_clamp_height_typed h = 65536)) /\
    (0 <= touch_layout_v2_lv2_len_typed v /\
     touch_layout_v2_lv2_len_typed v <= 536870911 /\
     (0 <= v /\ v <= 536870911 -> touch_layout_v2_lv2_len_typed v = v) /\
     (v < 0 -> touch_layout_v2_lv2_len_typed v = 0) /\
     (v > 536870911 -> touch_layout_v2_lv2_len_typed v = 536870911)) := by
  refine And.intro ?_ ?_
  . have h1 := t16_clamp_i64_bounds_and_idempotent h 16 65536 (by omega)
    simp only [touch_layout_v2_varlist_clamp_height_typed, touch_proto_ids_am_lazy_item_h_min_typed,
      touch_proto_ids_am_lazy_item_h_max_typed]
    refine And.intro h1.1 (And.intro h1.2.1 (And.intro h1.2.2 ?_))
    simp only [touch_proto_ids_am_clamp_i64_typed]
    refine And.intro (fun hr => by split <;> (try split) <;> omega)
      (And.intro (fun hl => by split <;> (try split) <;> omega)
        (fun hg => by split <;> (try split) <;> omega))
  have hm := lv2Mask hv
  have hc := t16_clamp_i64_bounds_and_idempotent v 0 536870911 (by omega)
  simp only [touch_layout_v2_lv2_len_typed, touch_proto_ids_am_q4_coord_max_typed]
  split <;> rename_i hh
  . have := hm.mp hh; omega
  . have : Not (0 <= v /\ v <= 536870911) := fun h => hh (hm.mpr h)
    simp only [touch_proto_ids_am_clamp_i64_typed] at hc |-; split <;> (try split) <;> omega

private theorem subsub {a b c : Int} (ha : inFix61 a) (hb : inFix61 b) (hc : inFix61 c) (hm : inFix61 (a - b - c)) :
    aFxSubInt (aFxSubInt a b) c = a - b - c := by
  simp only [aFxSubInt, fxW ha, fxW hb, fxW hc, alien_fxWrap_idemp]
  have em : forall x : Int, Int.emod x 2305843009213693952 = x % 2305843009213693952 := fun _ => rfl
  unfold inFix61 aFxHalf at ha hb hc hm; simp only [aFxWrap, aFxModVal, aFxHalf, em]
  split <;> split <;> omega

/-- T30: `layout-mirror-rtl-x` computes exact mirrored coordinates `(cw - x) - w`, is an exact involution,
    and preserves `[0, cw - w]` containment on both `_typed` and shipped `AVal` entrypoints under `inFix61`. -/
theorem t30_layout_mirror_rtl_x_involutive (cw x w : Int)
    (hcw : inFix61 cw) (hx : inFix61 x) (hw : inFix61 w)
    (hm : inFix61 ((cw - x) - w)) :
    touch_layout_v2_layout_mirror_rtl_x_typed cw x w = (cw - x) - w /\
    touch_layout_v2_layout_mirror_rtl_x (AVal.int cw) (AVal.int x) (AVal.int w) = AVal.int ((cw - x) - w) /\
    touch_layout_v2_layout_mirror_rtl_x_typed cw
      (touch_layout_v2_layout_mirror_rtl_x_typed cw x w) w = x /\
    (0 <= x /\ x + w <= cw ->
      0 <= touch_layout_v2_layout_mirror_rtl_x_typed cw x w /\
      touch_layout_v2_layout_mirror_rtl_x_typed cw x w + w <= cw) /\
    touch_layout_v2_layout_mirror_rtl_x (AVal.int cw)
      (touch_layout_v2_layout_mirror_rtl_x (AVal.int cw) (AVal.int x) (AVal.int w)) (AVal.int w) =
      AVal.int x := by
  have s1 := subsub hcw hx hw hm
  have s2 := subsub hcw hm hw (by rw [show cw - (cw - x - w) - w = x by omega]; exact hx)
  rw [show cw - (cw - x - w) - w = x by omega] at s2
  have step : forall u : Int, inFix61 u -> inFix61 (cw - u - w) -> touch_layout_v2_layout_mirror_rtl_x (AVal.int cw)
      (AVal.int u) (AVal.int w) = AVal.int (aFxSubInt (aFxSubInt cw u) w) := fun u hu huw => by
    have s3 : inFix61 (aFxSubInt cw u) := w61 _; have s4 : inFix61 (aFxSubInt (aFxSubInt cw u) w) := w61 _
    unfold touch_layout_v2_layout_mirror_rtl_x
    simp only [in61 hcw, in61 hu, in61 hw, alien_aGuard_true, (fxBin hcw hu).2.2.2.2, (fxBin s3 hw).2.2.2.2, ret61 s4]
  refine And.intro (by simp only [touch_layout_v2_layout_mirror_rtl_x_typed, s1])
    (And.intro (by rw [step x hx hm, s1])
      (And.intro (by simp only [touch_layout_v2_layout_mirror_rtl_x_typed, s1, s2])
        (And.intro (by simp only [touch_layout_v2_layout_mirror_rtl_x_typed, s1]; omega) ?_)))
  rw [step x hx hm, s1, step _ hm (by rw [show cw - (cw - x - w) - w = x by omega]; exact hx), s2]

-- ===========================================================================
-- Part 4: Remaining Extracted Roots & Full AVal <-> _typed Semantic Bridges
-- (100% coverage of all 44/44 roots in rv-touch-roots)
-- ===========================================================================

/-- T31: `am-prop-is-i32`, `am-prop-is-str`, and `am-i-mob-in-range` have exact characterizations,
    are pairwise disjoint, match Legacy profile prop admission, and `am-i-mob-in-range` implies `inFix61`. -/
theorem t31_legacy_prop_helpers_and_i_mob_range (pid x : Int) :
    (touch_proto_ids_am_prop_is_i32_typed pid = true <-> 1 <= pid /\ pid <= 17) /\
    (touch_proto_ids_am_prop_is_str_typed pid = true <-> 100 <= pid /\ pid <= 105) /\
    Not (touch_proto_ids_am_prop_is_i32_typed pid = true /\ touch_proto_ids_am_prop_is_str_typed pid = true) /\
    touch_proto_ids_am_prop_is_i32_typed pid = touch_proto_ids_am_profile_prop_i32_p_typed 0 pid /\
    touch_proto_ids_am_prop_is_str_typed pid = touch_proto_ids_am_profile_prop_str_p_typed 0 pid /\
    (touch_proto_ids_am_i_mob_in_range_typed x = true <-> -288230376151711744 <= x /\ x <= 288230376151711743) /\
    (touch_proto_ids_am_i_mob_in_range_typed x = true -> inFix61 x) := by
  simp only [touch_proto_ids_am_prop_is_i32_typed, touch_proto_ids_am_prop_is_str_typed,
    touch_proto_ids_am_profile_prop_i32_p_typed, touch_proto_ids_am_profile_prop_str_p_typed,
    touch_proto_ids_am_i_mob_in_range_typed, inFix61, aFxHalf]
  refine And.intro (by simp) (And.intro (by simp) (And.intro (by simp; omega) (And.intro (by simp) (And.intro (by simp)
    (And.intro (by simp) ?_)))))
  simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
private theorem aBool_or_self (a b : Bool) :
    (if a = true then aBool a else aBool b) = aBool (a || b) := by
  cases a <;> cases b <;> rfl

private theorem aBool_and_self (a b : Bool) :
    (if a = true then aBool b else AVal.nil) = aBool (a && b) := by
  cases a <;> cases b <;> rfl

private theorem aTruth_aBool_eq (b : Bool) :
    (aTruth (aBool b) = true) <-> (b = true) := by
  cases b <;> simp

private theorem aBool_ite_dite {P : Prop} [Decidable P] (t e : Bool) :
    (if decide P = true then aBool t else aBool e) = aBool (if _h : P then t else e) := by
  by_cases h : P <;> simp [h]

private theorem aBool_ite_dite_nil {P : Prop} [Decidable P] (t : Bool) :
    (if decide P = true then aBool t else AVal.nil) = aBool (if _h : P then t else false) := by
  by_cases h : P <;> simp [h]

private theorem aBool_ite_dite_val {P : Prop} [Decidable P] (t e : Int) :
    (if decide P = true then AVal.int t else AVal.int e) = AVal.int (if _h : P then t else e) := by
  by_cases h : P <;> simp [h]

private theorem aBool_ite_bool_val (c : Bool) (t e : Int) :
    (if c = true then AVal.int t else AVal.int e) = AVal.int (if _h : c = true then t else e) := by
  cases c <;> rfl

private theorem aBool_ite_bool_bool (c t e : Bool) :
    (if c = true then aBool t else aBool e) = aBool (if _h : c = true then t else e) := by
  cases c <;> rfl

private theorem bool_and_eq_dite (c t : Bool) :
    (c && t) = (if _h : c = true then t else false) := by
  cases c <;> rfl

private theorem bool_and_decide_eq_dite {P : Prop} [Decidable P] (t : Bool) :
    (decide P && t) = (if _h : P then t else false) := by
  by_cases h : P <;> simp [h]

private theorem aBool_not (b : Bool) :
    aNot (aBool b) = aBool (!b) := by
  cases b <;> rfl

private theorem wAll (a b : Int) : inFix61 (aFxAndInt a b) /\ inFix61 (aFxOrInt a b) /\ inFix61 (aFxXorInt a b) /\
    inFix61 (aFxShlInt a b) /\ inFix61 (aFxSubInt a b) :=
  And.intro (w61 _) (And.intro (w61 _) (And.intro (w61 _) (And.intro (w61 _) (w61 _))))

/-- T33: Public `AVal` <-> `_typed` semantic bridges for all 15 protocol/predicate/clamp roots in
    `lib/touch/proto_ids.aln` under `inFix61` (the 16th `_typed` root, `am-lazy-is-viewport-covered`,
    is bridged in `t35`, while the 5 lazy arithmetic roots are proved directly on `AVal` in `t17..t20`):
    no guard failure and exact agreement with `_typed` semantics. -/
theorem t33_aval_proto_ids_bridge (p k pid val vk ek ef x lo hi : Int)
    (hp : inFix61 p) (hk : inFix61 k) (hpid : inFix61 pid) (hval : inFix61 val)
    (hvk : inFix61 vk) (hek : inFix61 ek) (hef : inFix61 ef)
    (hx : inFix61 x) (hlo : inFix61 lo) (hhi : inFix61 hi) :
    touch_proto_ids_am_profile_valid_p (AVal.int p) = aBool (touch_proto_ids_am_profile_valid_p_typed p) /\
    touch_proto_ids_am_profile_view_count (AVal.int p) = AVal.int (touch_proto_ids_am_profile_view_count_typed p) /\
    touch_proto_ids_am_profile_view_admitted_p (AVal.int p) (AVal.int k) =
      aBool (touch_proto_ids_am_profile_view_admitted_p_typed p k) /\
    touch_proto_ids_am_profile_prop_i32_p (AVal.int p) (AVal.int pid) =
      aBool (touch_proto_ids_am_profile_prop_i32_p_typed p pid) /\
    touch_proto_ids_am_profile_prop_str_p (AVal.int p) (AVal.int pid) =
      aBool (touch_proto_ids_am_profile_prop_str_p_typed p pid) /\
    touch_proto_ids_am_profile_event_admitted_p (AVal.int p) (AVal.int ek) =
      aBool (touch_proto_ids_am_profile_event_admitted_p_typed p ek) /\
    touch_proto_ids_am_profile_event_bindable_p (AVal.int p) (AVal.int vk) (AVal.int ek) =
      aBool (touch_proto_ids_am_profile_event_bindable_p_typed p vk ek) /\
    touch_proto_ids_am_profile_effect_admitted_p (AVal.int p) (AVal.int ef) =
      aBool (touch_proto_ids_am_profile_effect_admitted_p_typed p ef) /\
    touch_proto_ids_am_profile_cap_mask (AVal.int p) = AVal.int (touch_proto_ids_am_profile_cap_mask_typed p) /\
    touch_proto_ids_am_prop_is_i32 (AVal.int pid) = aBool (touch_proto_ids_am_prop_is_i32_typed pid) /\
    touch_proto_ids_am_prop_is_str (AVal.int pid) = aBool (touch_proto_ids_am_prop_is_str_typed pid) /\
    touch_proto_ids_am_prop_i32_default (AVal.int pid) = AVal.int (touch_proto_ids_am_prop_i32_default_typed pid) /\
    touch_proto_ids_am_prop_i32_valid_p (AVal.int pid) (AVal.int val) =
      aBool (touch_proto_ids_am_prop_i32_valid_p_typed pid val) /\
    touch_proto_ids_am_i_mob_in_range (AVal.int x) = aBool (touch_proto_ids_am_i_mob_in_range_typed x) /\
    touch_proto_ids_am_clamp_i64 (AVal.int x) (AVal.int lo) (AVal.int hi) =
      AVal.int (touch_proto_ids_am_clamp_i64_typed x lo hi) := by
  have hvc : touch_proto_ids_am_profile_view_count (AVal.int p) =
      AVal.int (touch_proto_ids_am_profile_view_count_typed p) := by
    unfold touch_proto_ids_am_profile_view_count touch_proto_ids_am_profile_view_count_typed
    simp only [in61 hp, alien_aGuard_true, aNumEq, aTruth_aBool_eq, aBool_or_self, aBool_ite_dite_val,
      aBool_ite_bool_val]
    simp only [decide_eq_true_eq]
    apply ret61; unfold inFix61 aFxHalf; repeat (split <;> try omega)
  have hva_fn : forall q : Int, inFix61 q ->
      touch_proto_ids_am_profile_view_admitted_p (AVal.int p) (AVal.int q) =
        aBool (touch_proto_ids_am_profile_view_admitted_p_typed p q) := by
    intro q hq
    unfold touch_proto_ids_am_profile_view_admitted_p touch_proto_ids_am_profile_view_admitted_p_typed
    simp only [in61 hp, in61 hq, hvc, alien_aGuard_true, aGe, aLt, aTruth_aBool_eq, aBool_ite_dite_nil]
  refine And.intro ?_ (And.intro hvc (And.intro (hva_fn k hk) ?_))
  repeat' apply And.intro
  rotate_right; exact aval_clamp_int hx hlo hhi
  . unfold touch_proto_ids_am_profile_valid_p touch_proto_ids_am_profile_valid_p_typed
    simp only [in61 hp, alien_aGuard_true, aNumEq, aTruth_aBool_eq, aBool_or_self, Bool.or_assoc]
  . unfold touch_proto_ids_am_profile_prop_i32_p touch_proto_ids_am_profile_prop_i32_p_typed
    simp only [in61 hp, in61 hpid, alien_aGuard_true, aNumEq, aGe, aLe, aTruth_aBool_eq, aBool_and_self, aBool_ite_dite,
               aBool_ite_dite_nil, bool_and_decide_eq_dite]
  . unfold touch_proto_ids_am_profile_prop_str_p touch_proto_ids_am_profile_prop_str_p_typed
    simp only [in61 hp, in61 hpid, alien_aGuard_true, aNumEq, aGe, aLe, aTruth_aBool_eq, aBool_and_self, aBool_ite_dite,
               aBool_ite_dite_nil, bool_and_decide_eq_dite]
  . unfold touch_proto_ids_am_profile_event_admitted_p touch_proto_ids_am_profile_event_admitted_p_typed
    simp only [in61 hp, in61 hek, alien_aGuard_true, aNumEq, aGe, aLe, aTruth_aBool_eq, aBool_and_self, aBool_or_self,
               aBool_ite_dite, aBool_ite_dite_nil, bool_and_decide_eq_dite]
  . unfold touch_proto_ids_am_profile_event_bindable_p touch_proto_ids_am_profile_event_bindable_p_typed
    simp only [in61 hp, in61 hvk, in61 hek, hva_fn vk hvk, alien_aGuard_true, aBool_not, aNumEq, aGe, aLe,
      aTruth_aBool_eq, aBool_and_self, aBool_or_self,
               aBool_ite_bool_bool, aBool_ite_dite, aBool_ite_dite_nil, Bool.or_assoc]
    cases touch_proto_ids_am_profile_view_admitted_p_typed p vk
    . rfl
    . simp only [Bool.not_true, Bool.false_eq_true, reduceIte, reduceDIte, decide_eq_true_eq,
                 bool_and_decide_eq_dite, Bool.or_assoc]
  . unfold touch_proto_ids_am_profile_effect_admitted_p touch_proto_ids_am_profile_effect_admitted_p_typed
    simp only [in61 hp, in61 hef, alien_aGuard_true, aNumEq, aGe, aLe, aTruth_aBool_eq, aBool_and_self, aBool_or_self,
               aBool_ite_bool_bool, aBool_ite_dite_nil, bool_and_decide_eq_dite]
  . unfold touch_proto_ids_am_profile_cap_mask touch_proto_ids_am_profile_cap_mask_typed
    simp only [in61 hp, alien_aGuard_true, aNumEq, aTruth_aBool_eq, aBool_or_self, aBool_ite_dite_val,
      aBool_ite_bool_val]
    simp only [decide_eq_true_eq]
    apply ret61; unfold inFix61 aFxHalf; repeat (split <;> try omega)
  . unfold touch_proto_ids_am_prop_is_i32 touch_proto_ids_am_prop_is_i32_typed
    simp only [in61 hpid, alien_aGuard_true, aGe, aLe, aTruth_aBool_eq, aBool_and_self]
  . unfold touch_proto_ids_am_prop_is_str touch_proto_ids_am_prop_is_str_typed
    simp only [in61 hpid, alien_aGuard_true, aGe, aLe, aTruth_aBool_eq, aBool_and_self]
  . unfold touch_proto_ids_am_prop_i32_default touch_proto_ids_am_prop_i32_default_typed
    simp only [in61 hpid, alien_aGuard_true, aNumEq, aTruth_aBool_eq, aBool_ite_dite_val]
    apply ret61; unfold inFix61 aFxHalf; repeat (split <;> try omega)
  . unfold touch_proto_ids_am_prop_i32_valid_p touch_proto_ids_am_prop_i32_valid_p_typed
    simp only [in61 hpid, in61 hval, alien_aGuard_true, aNumEq, aGe, aLe, aTruth_aBool_eq, aBool_and_self,
      aBool_or_self,
               aBool_ite_bool_bool, aBool_ite_dite, aBool_ite_dite_nil, Bool.or_assoc]
    simp only [decide_eq_true_eq, bool_and_eq_dite]
  . unfold touch_proto_ids_am_i_mob_in_range touch_proto_ids_am_i_mob_in_range_typed
    simp only [in61 hx, alien_aGuard_true, aGe, aLe, aTruth_aBool_eq, aBool_and_self]

/-- T34: Public `AVal` <-> `_typed` semantic bridges for all 20 ARMv8-A encoders in
    `lib/touch/aot_arm64_enc.aln` under `inFix61`: no guard failure and exact agreement with `_typed` semantics. -/
theorem t34_aval_arm64_enc_bridge (rd rn rm rt imm12 imm16 hw simm26 simm19 cc : Int)
    (hrd : inFix61 rd) (hrn : inFix61 rn) (hrm : inFix61 rm) (hrt : inFix61 rt)
    (hi12 : inFix61 imm12) (hi16 : inFix61 imm16) (hhw : inFix61 hw)
    (hs26 : inFix61 simm26) (hs19 : inFix61 simm19) (hcc : inFix61 cc) :
    touch_aot_arm64_enc_cc_invert (AVal.int cc) = AVal.int (touch_aot_arm64_enc_cc_invert_typed cc) /\
    touch_aot_arm64_enc_ins_mov (AVal.int rd) (AVal.int rm) = AVal.int (touch_aot_arm64_enc_ins_mov_typed rd rm) /\
    touch_aot_arm64_enc_ins_add_imm (AVal.int rd) (AVal.int rn) (AVal.int imm12) =
      AVal.int (touch_aot_arm64_enc_ins_add_imm_typed rd rn imm12) /\
    touch_aot_arm64_enc_ins_sub_imm (AVal.int rd) (AVal.int rn) (AVal.int imm12) =
      AVal.int (touch_aot_arm64_enc_ins_sub_imm_typed rd rn imm12) /\
    touch_aot_arm64_enc_ins_adds_imm (AVal.int rd) (AVal.int rn) (AVal.int imm12) =
      AVal.int (touch_aot_arm64_enc_ins_adds_imm_typed rd rn imm12) /\
    touch_aot_arm64_enc_ins_subs_imm (AVal.int rd) (AVal.int rn) (AVal.int imm12) =
      AVal.int (touch_aot_arm64_enc_ins_subs_imm_typed rd rn imm12) /\
    touch_aot_arm64_enc_ins_cmp_imm (AVal.int rn) (AVal.int imm12) =
      AVal.int (touch_aot_arm64_enc_ins_cmp_imm_typed rn imm12) /\
    touch_aot_arm64_enc_ins_cmn_imm (AVal.int rn) (AVal.int imm12) =
      AVal.int (touch_aot_arm64_enc_ins_cmn_imm_typed rn imm12) /\
    touch_aot_arm64_enc_ins_movz (AVal.int rd) (AVal.int imm16) (AVal.int hw) =
      AVal.int (touch_aot_arm64_enc_ins_movz_typed rd imm16 hw) /\
    touch_aot_arm64_enc_ins_movn (AVal.int rd) (AVal.int imm16) (AVal.int hw) =
      AVal.int (touch_aot_arm64_enc_ins_movn_typed rd imm16 hw) /\
    touch_aot_arm64_enc_ins_movk (AVal.int rd) (AVal.int imm16) (AVal.int hw) =
      AVal.int (touch_aot_arm64_enc_ins_movk_typed rd imm16 hw) /\
    touch_aot_arm64_enc_ins_b (AVal.int simm26) = AVal.int (touch_aot_arm64_enc_ins_b_typed simm26) /\
    touch_aot_arm64_enc_ins_bl (AVal.int simm26) = AVal.int (touch_aot_arm64_enc_ins_bl_typed simm26) /\
    touch_aot_arm64_enc_ins_bcond (AVal.int cc) (AVal.int simm19) =
      AVal.int (touch_aot_arm64_enc_ins_bcond_typed cc simm19) /\
    touch_aot_arm64_enc_ins_ldr_x (AVal.int rt) (AVal.int rn) (AVal.int imm12) =
      AVal.int (touch_aot_arm64_enc_ins_ldr_x_typed rt rn imm12) /\
    touch_aot_arm64_enc_ins_str_x (AVal.int rt) (AVal.int rn) (AVal.int imm12) =
      AVal.int (touch_aot_arm64_enc_ins_str_x_typed rt rn imm12) /\
    touch_aot_arm64_enc_ins_ret (AVal.int rn) = AVal.int (touch_aot_arm64_enc_ins_ret_typed rn) /\
    touch_aot_arm64_enc_ins_nop = AVal.int touch_aot_arm64_enc_ins_nop_typed /\
    touch_aot_arm64_enc_ins_cset (AVal.int rd) (AVal.int cc) =
      AVal.int (touch_aot_arm64_enc_ins_cset_typed rd cc) /\
    touch_aot_arm64_enc_ins_csel (AVal.int rd) (AVal.int rn) (AVal.int rm) (AVal.int cc) =
      AVal.int (touch_aot_arm64_enc_ins_csel_typed rd rn rm cc) := by
  have wa := fun a b => (wAll a b).1; have wo := fun a b => (wAll a b).2.1; have wx := fun a b => (wAll a b).2.2.1
  have ws := fun a b => (wAll a b).2.2.2.1
  repeat' apply And.intro
  all_goals try simp (disch := first | assumption | apply wa | apply wo | apply wx | apply ws |
    (apply f61 <;> omega)) only [touch_aot_arm64_enc_cc_invert, touch_aot_arm64_enc_ins_mov,
    touch_aot_arm64_enc_ins_add_imm,
    touch_aot_arm64_enc_ins_sub_imm, touch_aot_arm64_enc_ins_adds_imm, touch_aot_arm64_enc_ins_subs_imm,
    touch_aot_arm64_enc_ins_cmp_imm, touch_aot_arm64_enc_ins_cmn_imm, touch_aot_arm64_enc_ins_movz,
    touch_aot_arm64_enc_ins_movn, touch_aot_arm64_enc_ins_movk, touch_aot_arm64_enc_ins_b, touch_aot_arm64_enc_ins_bl,
    touch_aot_arm64_enc_ins_bcond, touch_aot_arm64_enc_ins_ldr_x, touch_aot_arm64_enc_ins_str_x,
    touch_aot_arm64_enc_ins_ret, touch_aot_arm64_enc_ins_cset, touch_aot_arm64_enc_ins_csel, in61, alien_aGuard_true,
    fxBin, ret61]
  all_goals rfl

/-- T35: Public `AVal` <-> `_typed` semantic bridges for all 3 `layout_v2.aln` roots plus
    `am-lazy-is-viewport-covered` under `inFix61`. -/
theorem t35_aval_layout_v2_bridge (h v cw x w y ch fh lb sp wo ws : Int)
    (hh : inFix61 h) (hv : inFix61 v) (hcw : inFix61 cw) (hx : inFix61 x) (hw : inFix61 w)
    (hm : inFix61 ((cw - x) - w))
    (hy : inFix61 y) (hch : inFix61 ch) (hfh : inFix61 fh) (hlb : inFix61 lb) (hsp : inFix61 sp)
    (hwo : inFix61 wo) (hws : inFix61 ws) (hyfh : inFix61 (y + fh)) :
    touch_layout_v2_varlist_clamp_height (AVal.int h) =
      AVal.int (touch_layout_v2_varlist_clamp_height_typed h) /\
    touch_layout_v2_lv2_len (AVal.int v) =
      AVal.int (touch_layout_v2_lv2_len_typed v) /\
    touch_layout_v2_layout_mirror_rtl_x (AVal.int cw) (AVal.int x) (AVal.int w) =
      AVal.int (touch_layout_v2_layout_mirror_rtl_x_typed cw x w) /\
    touch_proto_ids_am_lazy_is_viewport_covered
      (AVal.int y) (AVal.int ch) (AVal.int fh) (AVal.int lb) (AVal.int sp) (AVal.int wo) (AVal.int ws) =
      aBool (touch_proto_ids_am_lazy_is_viewport_covered_typed y ch fh lb sp wo ws) := by
  have h0 := f61 (n := 0) (by omega) (by omega); have hq := f61 (n := 536870911) (by omega) (by omega)
  refine And.intro ?_ (And.intro ?_ (And.intro ?_ ?_))
  . have hc := t16_clamp_i64_bounds_and_idempotent h 16 65536 (by omega)
    unfold touch_layout_v2_varlist_clamp_height touch_layout_v2_varlist_clamp_height_typed
    simp only [in61 hh, alien_aGuard_true, touch_proto_ids_am_lazy_item_h_min, touch_proto_ids_am_lazy_item_h_max,
      touch_proto_ids_am_lazy_item_h_min_typed, touch_proto_ids_am_lazy_item_h_max_typed,
      ret61 (f61 (n := 16) (by omega) (by omega)), ret61 (f61 (n := 65536) (by omega) (by omega)),
      aval_clamp_int hh (f61 (n := 16) (by omega) (by omega)) (f61 (n := 65536) (by omega) (by omega))]
    exact ret61 (f61 (by omega) (by omega))
  . have hc := t16_clamp_i64_bounds_and_idempotent v 0 536870911 (by omega)
    unfold touch_layout_v2_lv2_len touch_layout_v2_lv2_len_typed
    simp only [in61 hv, (fxBin hv (f61 (n := -536870912) (by omega) (by omega))).1, alien_aGuard_true, aNumEq,
      aTruth_aBool_eq, touch_proto_ids_am_q4_coord_max, touch_proto_ids_am_q4_coord_max_typed, ret61 hq,
      aval_clamp_int hv h0 hq, aBool_ite_dite_val]
    by_cases hz : aFxAndInt v (-536870912) = 0 <;> simp only [hz, reduceDIte, ret61 hv]
    exact ret61 (f61 (by omega) (by omega))
  . have s3 : inFix61 (aFxSubInt cw x) := w61 _; have s4 : inFix61 (aFxSubInt (aFxSubInt cw x) w) := w61 _
    unfold touch_layout_v2_layout_mirror_rtl_x touch_layout_v2_layout_mirror_rtl_x_typed
    simp only [in61 hcw, in61 hx, in61 hw, alien_aGuard_true, (fxBin hcw hx).2.2.2.2, (fxBin s3 hw).2.2.2.2, ret61 s4]
  . unfold touch_proto_ids_am_lazy_is_viewport_covered touch_proto_ids_am_lazy_is_viewport_covered_typed
    simp only [in61 hy, in61 hch, in61 hfh, in61 hlb, in61 hsp, in61 hwo, in61 hws, alien_aGuard_true, aSub, aAdd,
      aval_clamp_int hy h0 hch, aval_clamp_int hyfh h0 hch, aLt, aTruth_aBool_eq, aBool_ite_dite_val, aGt, aGe, aLe,
      aBool_or_self, aBool_and_self]
    by_cases hoob : (decide (y < 0) || decide (y > if _h : ch - fh < 0 then 0 else ch - fh)) = true
    . simp only [hoob, reduceIte, reduceDIte]; rfl
    simp only [hoob, reduceIte, reduceDIte]
    by_cases hemp : touch_proto_ids_am_clamp_i64_typed y 0 ch >= touch_proto_ids_am_clamp_i64_typed (y + fh) 0 ch
    . simp only [hemp, decide_true, reduceIte, reduceDIte]; rfl
    . simp only [hemp, decide_false, Bool.false_eq_true, reduceIte, reduceDIte]

-- ===========================================================================
-- Mandatory `#print axioms` audit for every single public theorem (35/35)
-- ===========================================================================

#print axioms t1_profile_valid_exact
#print axioms t2_profile_view_count_and_admitted
#print axioms t3_profile_view_monotone
#print axioms t4_profile_prop_i32_str_disjoint
#print axioms t5_profile_prop_i32_monotone
#print axioms t6_profile_prop_str_monotone
#print axioms t7_prop_i32_default_always_valid
#print axioms t8_prop_i32_out_of_range_rejected
#print axioms t9_event_hole10_permanently_rejected
#print axioms t10_lifecycle_ui_v1_only_never_bindable
#print axioms t11_event_bindable_implies_view_and_event_admitted
#print axioms t12_native_event_only_on_native_view
#print axioms t13_event_admitted_monotone
#print axioms t14_event_bindable_monotone
#print axioms t15_effect_and_cap_mask_monotone
#print axioms t16_clamp_i64_bounds_and_idempotent
#print axioms t17_lazy_phys_surface_double_window_span
#print axioms t18_lazy_max_rows_bounded
#print axioms t19_lazy_worst_vis_rows_bounded
#print axioms t20_lazy_logical_base_bounded
#print axioms t21_lazy_viewport_covered_rejects_oob
#print axioms t22_cc_invert_involutive
#print axioms t23_ins_add_sub_imm_u32_and_distinct
#print axioms t24_ins_cmp_cmn_imm_rd_xzr_and_distinct
#print axioms t25_ins_movz_movn_movk_u32_and_disjoint
#print axioms t26_ins_b_bl_bcond_u32_and_disjoint
#print axioms t27_ins_ldr_str_x_u32_and_disjoint
#print axioms t28_ins_ret_nop_cset_csel_u32_and_fields
#print axioms t29_varlist_clamp_height_and_lv2_len_bounds
#print axioms t30_layout_mirror_rtl_x_involutive
#print axioms t31_legacy_prop_helpers_and_i_mob_range
#print axioms t32_ins_mov_u32_injective_and_distinct
#print axioms t33_aval_proto_ids_bridge
#print axioms t34_aval_arm64_enc_bridge
#print axioms t35_aval_layout_v2_bridge

-- Concrete positive/negative witnesses over the real extracted code.
private theorem touch_extracted_witness_ok :
    touch_proto_ids_am_profile_valid_p_typed 2 = true /\
    touch_proto_ids_am_profile_event_admitted_p_typed 2 19 = true /\
    touch_proto_ids_am_profile_event_bindable_p_typed 2 12 18 = true /\
    touch_proto_ids_am_prop_is_i32_typed 17 = true /\
    touch_proto_ids_am_prop_is_str_typed 105 = true /\
    touch_proto_ids_am_i_mob_in_range_typed 0 = true /\
    touch_proto_ids_am_lazy_is_viewport_covered_typed 100 10000 500 0 2000 0 2000 = true /\
    touch_aot_arm64_enc_ins_nop_typed = 3573751839 /\
    touch_aot_arm64_enc_ins_ret_typed 30 = 3596551104 /\
    touch_aot_arm64_enc_ins_mov_typed 0 1 = 2852193248 /\
    touch_layout_v2_layout_mirror_rtl_x_typed 390 16 100 = 274 := by
  decide

private theorem touch_extracted_witness_rej :
    touch_proto_ids_am_profile_valid_p_typed 3 = false /\
    touch_proto_ids_am_profile_event_admitted_p_typed 2 10 = false /\
    touch_proto_ids_am_profile_event_bindable_p_typed 2 0 18 = false /\
    touch_proto_ids_am_profile_event_bindable_p_typed 2 12 19 = false /\
    touch_proto_ids_am_prop_i32_valid_p_typed 33 0 = false /\
    touch_proto_ids_am_lazy_is_viewport_covered_typed (-1) 10000 500 0 2000 0 2000 = false := by
  decide

end TouchExtractedProof
