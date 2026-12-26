-- @alien-proof: design-model-only
-- Only some theorems in this file detect regressions in shipped .aln code.
-- Mixed file, so it takes the weaker class. Theorems that name SwissMapExtracted definitions can catch a change there.
-- simdEq16Mask and simdMsb16Mask are hand-written models of the SIMD mask builtins. Nothing ties them to the shipped
-- lowering, so simd16_eq_mask_exact holds whatever the builtin does.
-- Mechanically checked Lean 4.36.0 (Init-only, 0 sorry) formal proofs for the clean-room
-- 16-byte SIMD SwissTable integer map (`lib/swiss_map.aln` -> `SwissMapExtracted.lean`).
-- Attribution: clean-room design inspired by `anthropics/rattle` and Abseil SwissTable.
import AlienPrelude
import AlienTypedPrelude
import AlienSimp
import SwissMapExtracted

namespace SwissMapProof

open AlienPrelude AlienTypedPrelude AlienSimp SwissMapExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false
private theorem fxW {n : Int} (h1 : -aFxHalf <= n) (h2 : n < aFxHalf) : aFxWrap n = n :=
  alien_fxWrap_of_bounds (And.intro h1 h2)
private theorem fxWn {n : Nat} (hn : n < 1152921504606846976) : aFxWrap (n : Int) = (n : Int) :=
  alien_fxWrap_ofNat hn
private theorem emod_lt {n : Nat} (hn : n < 2305843009213693952) : (Int.emod (n : Int) aFxModVal).toNat = n := by
  have h : Int.emod (n : Int) 2305843009213693952 = (n : Int) := Int.emod_eq_of_lt (by omega) (by omega)
  simp only [aFxModVal, h, Int.toNat_natCast]
private theorem fxAnd_n {a b : Nat} (ha : a < 1152921504606846976) (hb : b < 1152921504606846976) :
    aFxAndInt (a : Int) (b : Int) = ((a &&& b : Nat) : Int) := by
  simp only [aFxAndInt, Int.ofNat_eq_natCast, emod_lt (by omega : a < 2305843009213693952),
    emod_lt (by omega : b < 2305843009213693952)]
  exact fxWn (Nat.lt_of_le_of_lt Nat.and_le_left ha)
private theorem fxOr_n {a b : Nat} (ha : a < 4294967296) (hb : b < 4294967296) :
    aFxOrInt (a : Int) (b : Int) = ((a ||| b : Nat) : Int) := by
  simp only [aFxOrInt, Int.ofNat_eq_natCast, emod_lt (by omega : a < 2305843009213693952),
    emod_lt (by omega : b < 2305843009213693952)]
  exact fxWn (Nat.lt_trans (Nat.or_lt_two_pow (n := 32) ha hb) (by decide))
private theorem fxXor_n {a b : Nat} (ha : a < 4294967296) (hb : b < 4294967296) :
    aFxXorInt (a : Int) (b : Int) = ((a ^^^ b : Nat) : Int) := by
  simp only [aFxXorInt, Int.ofNat_eq_natCast, emod_lt (by omega : a < 2305843009213693952),
    emod_lt (by omega : b < 2305843009213693952)]
  exact fxWn (Nat.lt_trans (Nat.xor_lt_two_pow (n := 32) ha hb) (by decide))
private theorem fxAdd_n {a b : Nat} (hab : a + b < 1152921504606846976) :
    aFxAddInt (a : Int) (b : Int) = ((a + b : Nat) : Int) := by
  simp only [aFxAddInt, fxWn (by omega : a < 1152921504606846976), fxWn (by omega : b < 1152921504606846976),
    <- Int.natCast_add, fxWn hab]
private theorem fxSub_n {a b : Nat} (hle : b <= a) (ha : a < 1152921504606846976) :
    aFxSubInt (a : Int) (b : Int) = ((a - b : Nat) : Int) := by
  simp only [aFxSubInt, fxWn ha, fxWn (by omega : b < 1152921504606846976),
    show (a : Int) - (b : Int) = ((a - b : Nat) : Int) by omega, fxWn (by omega : a - b < 1152921504606846976)]
private theorem emod64_nat {s : Nat} (hs : s < 64) : (Int.emod (s : Int) 64).toNat = s := by
  have h : Int.emod (s : Int) 64 = (s : Int) := Int.emod_eq_of_lt (by omega) (by omega)
  simp only [h, Int.toNat_natCast]
private theorem fxShr_n {a s : Nat} (ha : a < 1152921504606846976) (hs : s < 64) :
    aFxShrInt (a : Int) (s : Int) = ((a >>> s : Nat) : Int) := by
  have hfdiv : Int.fdiv (a : Int) ((2 : Int) ^ s) = ((a / 2 ^ s : Nat) : Int) := by
    rw [show (2 : Int) ^ s = ((2 ^ s : Nat) : Int) from (Int.natCast_pow 2 s).symm,
      alien_fdiv_pos_eq _ _ (Int.natCast_nonneg _), <- Int.natCast_ediv]
  simp only [aFxShrInt, fxWn (by omega : s < 1152921504606846976), fxWn ha, emod64_nat hs, hfdiv,
    <- Nat.shiftRight_eq_div_pow]
  exact fxWn (Nat.lt_of_le_of_lt (by rw [Nat.shiftRight_eq_div_pow]; exact Nat.div_le_self a _) ha)
private theorem fxShl_n {a s : Nat} (ha : a < 1152921504606846976) (hs : s < 64)
    (hlt : a <<< s < 1152921504606846976) : aFxShlInt (a : Int) (s : Int) = ((a <<< s : Nat) : Int) := by
  simp only [aFxShlInt, Int.ofNat_eq_natCast, fxWn (by omega : s < 1152921504606846976),
    emod_lt (by omega : a < 2305843009213693952), emod64_nat hs, fxWn hlt]
private theorem testBit_add_pow2 (a b m k : Nat) (ha : a < 2 ^ m) :
    (a + 2 ^ m * b).testBit k = if k < m then a.testBit k else b.testBit (k - m) := by
  rw [Nat.add_comm, Nat.testBit_two_pow_mul_add b ha]
private def toU61 (x : Int) : Nat := (Int.emod x aFxModVal).toNat
private theorem toU61_lt (x : Int) : toU61 x < 2305843009213693952 := by
  unfold toU61; change (x % 2305843009213693952).toNat < 2305843009213693952; omega
private theorem aFxWrap_toU61 {x : Int} (h1 : -aFxHalf <= x) (h2 : x < aFxHalf) :
    aFxWrap ((toU61 x : Nat) : Int) = x := by
  unfold toU61 aFxWrap; simp only [aFxModVal, aFxHalf] at h1 h2; simp only [aFxModVal, aFxHalf]
  change (if ((x % 2305843009213693952).toNat : Int) % 2305843009213693952 >= 1152921504606846976
          then ((x % 2305843009213693952).toNat : Int) % 2305843009213693952 - 2305843009213693952
          else ((x % 2305843009213693952).toNat : Int) % 2305843009213693952) = x
  split <;> omega
private theorem toU61_aFxWrap (n : Int) : toU61 (aFxWrap n) = toU61 n := by
  unfold toU61 aFxWrap; simp only [aFxModVal, aFxHalf]
  change ((if n % 2305843009213693952 >= 1152921504606846976
           then n % 2305843009213693952 - 2305843009213693952
           else n % 2305843009213693952) % 2305843009213693952).toNat = (n % 2305843009213693952).toNat
  split <;> omega
private theorem toU61_nat_mod (n : Nat) : toU61 (n : Int) = n % 2305843009213693952 := by
  unfold toU61; change ((n : Int) % 2305843009213693952).toNat = n % 2305843009213693952; omega
private theorem toU61_aFxXorInt (a b : Int) : toU61 (aFxXorInt a b) = toU61 a ^^^ toU61 b := by
  unfold aFxXorInt; rw [toU61_aFxWrap, Int.ofNat_eq_natCast, toU61_nat_mod]
  exact Nat.mod_eq_of_lt (Nat.xor_lt_two_pow (n := 61) (toU61_lt a) (toU61_lt b))
private theorem toU61_aFxMulInt (a b : Int) : toU61 (aFxMulInt a b) = (toU61 a * toU61 b) % 2305843009213693952 := by
  have heq : forall z : Int, (aFxWrap z) % 2305843009213693952 = ((toU61 z : Nat) : Int) := fun z => by
    have h := toU61_aFxWrap z; unfold toU61 at h; unfold toU61
    change ((aFxWrap z) % 2305843009213693952).toNat = (z % 2305843009213693952).toNat at h
    change (aFxWrap z) % 2305843009213693952 = ((z % 2305843009213693952).toNat : Int); omega
  unfold aFxMulInt; rw [toU61_aFxWrap]
  have h1 : toU61 (aFxWrap a * aFxWrap b) = ((aFxWrap a * aFxWrap b) % 2305843009213693952).toNat := rfl
  rw [h1, Int.mul_emod, heq a, heq b, <- Int.natCast_mul]
  change (((toU61 a * toU61 b : Nat) : Int) % 2305843009213693952).toNat = _; omega
private theorem toU61_shr31_mask (x : Int) : toU61 (aFxAndInt (aFxShrInt x 31) 1073741823) = toU61 x >>> 31 := by
  unfold aFxAndInt aFxShrInt; rw [show (Int.emod (aFxWrap 31) 64).toNat = 31 by decide]; dsimp only
  rw [show (2 : Int) ^ 31 = 2147483648 by decide, toU61_aFxWrap, Int.ofNat_eq_natCast, toU61_nat_mod]
  change ((toU61 (aFxWrap (Int.fdiv (aFxWrap x) 2147483648)) &&& toU61 1073741823) % 2305843009213693952) = _
  rw [show toU61 1073741823 = 1073741823 by decide, toU61_aFxWrap, Nat.and_two_pow_sub_one_eq_mod (n := 30),
    Nat.shiftRight_eq_div_pow, show 2 ^ 30 = 1073741824 by decide, show 2 ^ 31 = 2147483648 by decide,
    alien_fdiv_pos_eq _ _ (by omega), Nat.mod_eq_of_lt (Nat.lt_of_lt_of_le (Nat.mod_lt _ (by omega)) (by omega))]
  change ((if x % 2305843009213693952 >= 1152921504606846976
           then x % 2305843009213693952 - 2305843009213693952 else x % 2305843009213693952) /
          2147483648 % 2305843009213693952).toNat % 1073741824 = (x % 2305843009213693952).toNat / 2147483648
  split <;> omega
private theorem toU61_shr30_mask (x : Int) : toU61 (aFxAndInt (aFxShrInt x 30) 2147483647) = toU61 x >>> 30 := by
  unfold aFxAndInt aFxShrInt; rw [show (Int.emod (aFxWrap 30) 64).toNat = 30 by decide]; dsimp only
  rw [show (2 : Int) ^ 30 = 1073741824 by decide, toU61_aFxWrap, Int.ofNat_eq_natCast, toU61_nat_mod]
  change ((toU61 (aFxWrap (Int.fdiv (aFxWrap x) 1073741824)) &&& toU61 2147483647) % 2305843009213693952) = _
  rw [show toU61 2147483647 = 2147483647 by decide, toU61_aFxWrap, Nat.and_two_pow_sub_one_eq_mod (n := 31),
    Nat.shiftRight_eq_div_pow, show 2 ^ 31 = 2147483648 by decide, show 2 ^ 30 = 1073741824 by decide,
    alien_fdiv_pos_eq _ _ (by omega), Nat.mod_eq_of_lt (Nat.lt_of_lt_of_le (Nat.mod_lt _ (by omega)) (by omega))]
  change ((if x % 2305843009213693952 >= 1152921504606846976
           then x % 2305843009213693952 - 2305843009213693952 else x % 2305843009213693952) /
          1073741824 % 2305843009213693952).toNat % 2147483648 = (x % 2305843009213693952).toNat / 1073741824
  split <;> omega
private theorem tb61_zero {u n : Nat} (hu : u < 2305843009213693952) (hn : 61 <= n) : u.testBit n = false :=
  Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hu (by
    rw [show (2305843009213693952 : Nat) = 2 ^ 61 by decide]; exact Nat.pow_le_pow_right (by omega) hn))
private theorem xor_shr31_invol (u : Nat) (hu : u < 2305843009213693952) :
    (u ^^^ (u >>> 31)) ^^^ ((u ^^^ (u >>> 31)) >>> 31) = u := by
  apply Nat.eq_of_testBit_eq; intro k
  simp only [Nat.testBit_xor, Nat.testBit_shiftRight, tb61_zero hu (by omega : 61 <= 31 + (31 + k)), Bool.xor_false]
  cases u.testBit k <;> cases u.testBit (31 + k) <;> rfl
private theorem xor_shr30_inv (u : Nat) (hu : u < 2305843009213693952) :
    (((u ^^^ (u >>> 30)) ^^^ ((u ^^^ (u >>> 30)) >>> 30)) ^^^
      (((u ^^^ (u >>> 30)) ^^^ ((u ^^^ (u >>> 30)) >>> 30)) >>> 60) = u) /\
    ((((u ^^^ (u >>> 30)) ^^^ ((u ^^^ (u >>> 30)) >>> 60)) ^^^
      (((u ^^^ (u >>> 30)) ^^^ ((u ^^^ (u >>> 30)) >>> 60)) >>> 30)) = u) := by
  constructor <;> (
    apply Nat.eq_of_testBit_eq; intro k; simp only [Nat.testBit_xor, Nat.testBit_shiftRight]
    rw [tb61_zero hu (by omega : 61 <= 30 + (60 + k))]
    try rw [tb61_zero hu (by omega : 61 <= 30 + (30 + (60 + k)))]
    try rw [tb61_zero hu (by omega : 61 <= 60 + (30 + k))]
    try rw [tb61_zero hu (by omega : 61 <= 30 + (60 + (30 + k)))]
    by_cases hk : k = 0
    . subst hk; simp only [Nat.add_zero]; cases u.testBit 0 <;> cases u.testBit 30 <;> cases u.testBit 60 <;> rfl
    . rw [tb61_zero hu (by omega : 61 <= 60 + k), tb61_zero hu (by omega : 61 <= 30 + (30 + k))]
      cases u.testBit k <;> cases u.testBit (30 + k) <;> rfl)
def swissHashInv (y : Int) : Int :=
  let u3 := toU61 y; let z := u3 ^^^ (u3 >>> 30); let u2 := z ^^^ (z >>> 60)
  let u1 := (u2 * 341911336640623059) % 2305843009213693952; aFxWrap ((u1 ^^^ (u1 >>> 31) : Nat) : Int)
private theorem mul61_inv (u a b : Nat) (hu : u < 2305843009213693952)
    (hab : (a * b) % 2305843009213693952 = 1) :
    (((u * a) % 2305843009213693952) * b) % 2305843009213693952 = u := by
  rw [Nat.mod_mul_mod, Nat.mul_assoc, Nat.mul_mod, hab, Nat.mul_one, Nat.mod_mod, Nat.mod_eq_of_lt hu]
private theorem xor_shr_lt {u s : Nat} (hu : u < 2305843009213693952) : u ^^^ (u >>> s) < 2305843009213693952 :=
  Nat.xor_lt_two_pow (n := 61) hu (Nat.lt_of_le_of_lt (by rw [Nat.shiftRight_eq_div_pow]; exact Nat.div_le_self _ _) hu)
theorem swiss_hash_bijective :
    (forall x : Int, -aFxHalf <= swiss_map_swiss_hash_typed x /\ swiss_map_swiss_hash_typed x < aFxHalf) /\
    (forall x : Int, -aFxHalf <= x -> x < aFxHalf -> swissHashInv (swiss_map_swiss_hash_typed x) = x) /\
    (forall y : Int, -aFxHalf <= y -> y < aFxHalf ->
      -aFxHalf <= swissHashInv y /\ swissHashInv y < aFxHalf /\ swiss_map_swiss_hash_typed (swissHashInv y) = y) /\
    (forall x y : Int, -aFxHalf <= x -> x < aFxHalf -> -aFxHalf <= y -> y < aFxHalf ->
      swiss_map_swiss_hash_typed x = swiss_map_swiss_hash_typed y -> x = y) := by
  have hto : forall x : Int,
      let u1 := toU61 x ^^^ (toU61 x >>> 31)
      let u2 := (u1 * 861740826845236827) % 2305843009213693952
      toU61 (swiss_map_swiss_hash_typed x) = u2 ^^^ (u2 >>> 30) := fun x => by
    dsimp only; unfold swiss_map_swiss_hash_typed; dsimp only
    rw [toU61_aFxXorInt, toU61_shr30_mask, toU61_aFxMulInt, toU61_aFxXorInt, toU61_shr31_mask,
      show toU61 861740826845236827 = 861740826845236827 by decide]
  have hr : forall x : Int, -aFxHalf <= swiss_map_swiss_hash_typed x /\ swiss_map_swiss_hash_typed x < aFxHalf :=
    fun _ => alien_fxWrap_bounds _
  have hl : forall x : Int, -aFxHalf <= x -> x < aFxHalf -> swissHashInv (swiss_map_swiss_hash_typed x) = x := by
    intro x hx0 hx1; unfold swissHashInv; dsimp only; rw [hto x, (xor_shr30_inv _ (Nat.mod_lt _ (by omega))).1,
      mul61_inv _ _ _ (xor_shr_lt (toU61_lt x)) (by decide), xor_shr31_invol _ (toU61_lt x)]
    exact aFxWrap_toU61 hx0 hx1
  have hrt : forall y : Int, -aFxHalf <= y -> y < aFxHalf ->
      -aFxHalf <= swissHashInv y /\ swissHashInv y < aFxHalf /\ swiss_map_swiss_hash_typed (swissHashInv y) = y := by
    intro y hy0 hy1; have hb : -aFxHalf <= swissHashInv y /\ swissHashInv y < aFxHalf := alien_fxWrap_bounds _
    refine And.intro hb.1 (And.intro hb.2 ?_)
    have hinv_u : toU61 (swissHashInv y) =
        let z := toU61 y ^^^ (toU61 y >>> 30); let u2 := z ^^^ (z >>> 60)
        let u1 := (u2 * 341911336640623059) % 2305843009213693952; u1 ^^^ (u1 >>> 31) := by
      unfold swissHashInv; dsimp only; rw [toU61_aFxWrap, toU61_nat_mod]
      exact Nat.mod_eq_of_lt (xor_shr_lt (Nat.mod_lt _ (by omega)))
    have hto_y : toU61 (swiss_map_swiss_hash_typed (swissHashInv y)) = toU61 y := by
      rw [hto (swissHashInv y), hinv_u]; dsimp only
      rw [xor_shr31_invol _ (Nat.mod_lt _ (by omega)),
        mul61_inv _ _ _ (xor_shr_lt (xor_shr_lt (toU61_lt y))) (by decide)]
      exact (xor_shr30_inv _ (toU61_lt y)).2
    have hhi := hr (swissHashInv y); rw [<- aFxWrap_toU61 hhi.1 hhi.2, hto_y, aFxWrap_toU61 hy0 hy1]
  exact And.intro hr (And.intro hl (And.intro hrt (fun x y hx0 hx1 hy0 hy1 heq => by
    rw [<- hl x hx0 hx1, heq, hl y hy0 hy1])))
theorem ctrl_sentinels_pinned :
    swiss_map_ctrl_empty_typed = 128 /\ swiss_map_ctrl_deleted_typed = 254 /\
    swiss_map_swiss_ctrl_empty_p_typed swiss_map_ctrl_empty_typed = true /\
    swiss_map_swiss_ctrl_deleted_p_typed swiss_map_ctrl_deleted_typed = true /\
    (forall b : Int, -aFxHalf <= b -> b < aFxHalf -> (swiss_map_swiss_ctrl_empty_p_typed b = true <-> b = 128)) /\
    (forall b : Int, -aFxHalf <= b -> b < aFxHalf -> (swiss_map_swiss_ctrl_deleted_p_typed b = true <-> b = 254)) :=
  And.intro rfl (And.intro rfl (And.intro (by decide) (And.intro (by decide)
    (And.intro (fun b h0 h1 => by
      unfold swiss_map_swiss_ctrl_empty_p_typed
      rw [fxW h0 h1, fxW (n := 128) (by simp [aFxHalf]) (by simp [aFxHalf]), decide_eq_true_eq])
    (fun b h0 h1 => by
      unfold swiss_map_swiss_ctrl_deleted_p_typed
      rw [fxW h0 h1, fxW (n := 254) (by simp [aFxHalf]) (by simp [aFxHalf]), decide_eq_true_eq])))))
theorem h2_disjoint_from_sentinels (h : Int) :
    0 <= swiss_map_swiss_h2_typed h /\ swiss_map_swiss_h2_typed h <= 127 /\
    Ne (swiss_map_swiss_h2_typed h) swiss_map_ctrl_empty_typed /\
    Ne (swiss_map_swiss_h2_typed h) swiss_map_ctrl_deleted_typed := by
  have hb : 0 <= aFxAndInt h 127 /\ aFxAndInt h 127 <= 127 := alien_fxAndInt_mask_bounds h 127 (by omega)
  simp only [swiss_map_swiss_h2_typed, swiss_map_ctrl_empty_typed, swiss_map_ctrl_deleted_typed]; omega
def IsValidCtrlByte (b : Nat) : Prop := b < 128 \/ b = 128 \/ b = 254
theorem ctrl_states_disjoint_partition (b : Nat) (hv : IsValidCtrlByte b) :
    (swiss_map_swiss_ctrl_full_p_typed (b : Int) = true \/
     swiss_map_swiss_ctrl_empty_p_typed (b : Int) = true \/
     swiss_map_swiss_ctrl_deleted_p_typed (b : Int) = true) /\
    Not (swiss_map_swiss_ctrl_full_p_typed (b : Int) = true /\ swiss_map_swiss_ctrl_empty_p_typed (b : Int) = true) /\
    Not (swiss_map_swiss_ctrl_full_p_typed (b : Int) = true /\ swiss_map_swiss_ctrl_deleted_p_typed (b : Int) = true) /\
    Not (swiss_map_swiss_ctrl_empty_p_typed (b : Int) = true /\
      swiss_map_swiss_ctrl_deleted_p_typed (b : Int) = true) := by
  have hlt : b < 1152921504606846976 := by rcases hv with h | rfl | rfl <;> omega
  simp only [swiss_map_swiss_ctrl_full_p_typed, swiss_map_swiss_ctrl_empty_p_typed,
    swiss_map_swiss_ctrl_deleted_p_typed, Bool.and_eq_true, decide_eq_true_eq, fxWn hlt,
    fxW (n := 0) (by simp [aFxHalf]) (by simp [aFxHalf]), fxW (n := 128) (by simp [aFxHalf]) (by simp [aFxHalf]),
    fxW (n := 254) (by simp [aFxHalf]) (by simp [aFxHalf])]
  rcases hv with h | rfl | rfl <;> omega
theorem ctrl_msb_iff_avail (b : Nat) (hv : IsValidCtrlByte b) :
    (swiss_map_swiss_ctrl_msb_p_typed (b : Int) = true <-> b.testBit 7 = true) /\
    (swiss_map_swiss_ctrl_msb_p_typed (b : Int) = true <->
      swiss_map_swiss_ctrl_empty_p_typed (b : Int) = true \/ swiss_map_swiss_ctrl_deleted_p_typed (b : Int) = true) /\
    (swiss_map_swiss_ctrl_msb_p_typed (b : Int) = false <-> swiss_map_swiss_ctrl_full_p_typed (b : Int) = true) := by
  have hb256 : b < 256 := by rcases hv with h | rfl | rfl <;> omega
  have hand : aFxAndInt (b : Int) 255 = (b : Int) := by
    have h := fxAnd_n (a := b) (b := 255) (by omega) (by omega)
    rw [Nat.and_two_pow_sub_one_eq_mod (n := 8), Nat.mod_eq_of_lt hb256] at h; exact h
  have hbit7 : b.testBit 7 = true <-> 128 <= b := by
    simp only [Nat.testBit, Nat.shiftRight_eq_div_pow, Nat.one_and_eq_mod_two, show 2 ^ 7 = 128 by decide]
    by_cases hge : 128 <= b
    . simp [hge, show b / 128 = 1 by omega]
    . simp [hge, show b / 128 = 0 by omega]
  simp only [swiss_map_swiss_ctrl_msb_p_typed, swiss_map_swiss_ctrl_empty_p_typed,
    swiss_map_swiss_ctrl_deleted_p_typed, swiss_map_swiss_ctrl_full_p_typed,
    Bool.and_eq_true, decide_eq_true_eq, decide_eq_false_iff_not, hand, fxWn (by omega : b < 1152921504606846976),
    fxW (n := 0) (by simp [aFxHalf]) (by simp [aFxHalf]), fxW (n := 128) (by simp [aFxHalf]) (by simp [aFxHalf]),
    fxW (n := 254) (by simp [aFxHalf]) (by simp [aFxHalf])]
  rcases hv with h | rfl | rfl <;>
    exact And.intro (Iff.intro (fun _ => by first | decide | omega) (fun hb => by have := hbit7.mp hb; omega))
      (And.intro (Iff.intro (fun _ => by first | exact Or.inl rfl | exact Or.inr rfl | omega) (fun _ => by omega))
        (Iff.intro (fun _ => by omega) (fun _ => by omega)))
theorem h1_in_group_bounds (h : Int) (m : Nat) (hm : m <= 59) :
    0 <= swiss_map_swiss_h1_typed h ((2 ^ m - 1 : Nat) : Int) /\
    swiss_map_swiss_h1_typed h ((2 ^ m - 1 : Nat) : Int) < ((2 ^ m : Nat) : Int) := by
  have hp1 : 1 <= 2 ^ m := Nat.one_le_two_pow
  have hp2 : 2 ^ m <= 2 ^ 59 := Nat.pow_le_pow_right (by omega) hm
  have hb := alien_fxAndInt_mask_bounds (aFxShrInt h 7) (2 ^ m - 1) (by omega)
  simp only [swiss_map_swiss_h1_typed, Int.ofNat_eq_natCast] at *; omega
def simdEq16MaskGo (ctrl : Nat -> Nat) (base tag : Nat) : Nat -> Nat
  | 0 => 0
  | k + 1 => let rest := simdEq16MaskGo ctrl base tag k
             if ctrl (base + k) % 256 = tag % 256 then rest ||| (1 <<< k) else rest
def simdEq16Mask (ctrl : Nat -> Nat) (base tag : Nat) : Nat := simdEq16MaskGo ctrl base tag 16
def simdMsb16MaskGo (ctrl : Nat -> Nat) (base : Nat) : Nat -> Nat
  | 0 => 0
  | k + 1 => let rest := simdMsb16MaskGo ctrl base k
             if swiss_map_swiss_ctrl_msb_p_typed ((ctrl (base + k) % 256 : Nat) : Int) then rest ||| (1 <<< k) else rest
def simdMsb16Mask (ctrl : Nat -> Nat) (base : Nat) : Nat := simdMsb16MaskGo ctrl base 16
private theorem maskGo_step (rest k j : Nat) (p : Nat -> Bool)
    (hlt : rest < 2 ^ k) (htb : forall t, rest.testBit t = (decide (t < k) && p t)) :
    (if p k = true then rest ||| (1 <<< k) else rest) < 2 ^ (k + 1) /\
    (if p k = true then rest ||| (1 <<< k) else rest).testBit j = (decide (j < k + 1) && p j) := by
  have hlt1 : rest < 2 ^ (k + 1) := Nat.lt_of_lt_of_le hlt (Nat.pow_le_pow_right (by omega) (by omega))
  have hsh : 1 <<< k < 2 ^ (k + 1) := by rw [Nat.shiftLeft_eq, Nat.one_mul, Nat.pow_succ]; omega
  have h1 : (1 <<< k).testBit j = decide (k = j) := by rw [Nat.shiftLeft_eq, Nat.one_mul, Nat.testBit_two_pow]
  cases hpk : p k
  . simp only [Bool.false_eq_true, ite_false]; refine And.intro hlt1 ?_; rw [htb]
    by_cases hjk : j = k
    . subst hjk; simp [hpk]
    . simp [show j < k + 1 <-> j < k by omega]
  . simp only [ite_true]; refine And.intro (Nat.or_lt_two_pow hlt1 hsh) ?_; rw [Nat.testBit_or, htb, h1]
    by_cases hjk : j = k
    . subst hjk; simp [hpk]
    . simp [Ne.symm hjk, show j < k + 1 <-> j < k by omega]
private theorem simdEq16MaskGo_spec (ctrl : Nat -> Nat) (base tag : Nat) (n : Nat) :
    simdEq16MaskGo ctrl base tag n < 2 ^ n /\
    (forall j : Nat, (simdEq16MaskGo ctrl base tag n).testBit j =
      (decide (j < n) && decide (ctrl (base + j) % 256 = tag % 256))) := by
  induction n with
  | zero => exact And.intro (by simp [simdEq16MaskGo]) (fun j => by simp [simdEq16MaskGo])
  | succ k ih =>
    let p : Nat -> Bool := fun t => decide (ctrl (base + t) % 256 = tag % 256)
    have hstep := fun j => maskGo_step (simdEq16MaskGo ctrl base tag k) k j p ih.1 ih.2
    rw [show simdEq16MaskGo ctrl base tag (k + 1) =
      if p k = true then simdEq16MaskGo ctrl base tag k ||| (1 <<< k) else simdEq16MaskGo ctrl base tag k by
      simp only [simdEq16MaskGo, p, decide_eq_true_eq]]
    exact And.intro (hstep 0).1 (fun j => (hstep j).2)
private theorem simdMsb16MaskGo_spec (ctrl : Nat -> Nat) (base : Nat) (n : Nat) :
    simdMsb16MaskGo ctrl base n < 2 ^ n /\
    (forall j : Nat, (simdMsb16MaskGo ctrl base n).testBit j =
      (decide (j < n) && swiss_map_swiss_ctrl_msb_p_typed ((ctrl (base + j) % 256 : Nat) : Int))) := by
  induction n with
  | zero => exact And.intro (by simp [simdMsb16MaskGo]) (fun j => by simp [simdMsb16MaskGo])
  | succ k ih =>
    let p : Nat -> Bool := fun t => swiss_map_swiss_ctrl_msb_p_typed ((ctrl (base + t) % 256 : Nat) : Int)
    have hstep := fun j => maskGo_step (simdMsb16MaskGo ctrl base k) k j p ih.1 ih.2
    exact And.intro (hstep 0).1 (fun j => (hstep j).2)
private theorem exists_testBit_of_pos_pow (n m : Nat) (hm0 : 0 < m) (hlt : m < 2 ^ n) :
    Exists (fun j : Nat => j < n /\ m.testBit j = true) := by
  induction n generalizing m with
  | zero => simp at hlt; omega
  | succ k ih =>
    by_cases hodd : m % 2 = 1
    . exact Exists.intro 0 (And.intro (Nat.zero_lt_succ k)
        (by simp only [Nat.testBit, Nat.shiftRight_zero, Nat.one_and_eq_mod_two, hodd]; decide))
    . rw [Nat.pow_succ] at hlt
      cases ih (m / 2) (by omega) (by omega) with
      | intro j hj =>
        exact Exists.intro (j + 1) (And.intro (Nat.succ_lt_succ hj.1) (by rw [Nat.testBit_succ]; exact hj.2))
theorem simd16_eq_mask_exact (ctrl : Nat -> Nat) (base tag : Nat) :
    let m := simdEq16Mask ctrl base tag
    m < 65536 /\ (forall j : Nat, j < 16 -> (m.testBit j = true <-> ctrl (base + j) % 256 = tag % 256)) /\
    (forall j : Nat, 16 <= j -> m.testBit j = false) /\
    (Ne m 0 <-> Exists (fun j : Nat => j < 16 /\ ctrl (base + j) % 256 = tag % 256)) := by
  have hsp := simdEq16MaskGo_spec ctrl base tag 16; dsimp only [simdEq16Mask]
  refine And.intro hsp.1 (And.intro (fun j hj => by rw [hsp.2 j]; simp [hj])
    (And.intro (fun j hj => by rw [hsp.2 j, decide_eq_false (by omega)]; rfl)
      (Iff.intro (fun hne => ?_) (fun hex h0 => ?_))))
  . cases exists_testBit_of_pos_pow 16 _ (Nat.pos_of_ne_zero hne) hsp.1 with
    | intro j hj =>
      exact Exists.intro j (And.intro hj.1 (by have h := hj.2; rw [hsp.2 j] at h; simp [hj.1] at h; exact h))
  . cases hex with | intro j hj => have := hsp.2 j; rw [h0, Nat.zero_testBit] at this; simp [hj.1, hj.2] at this
def ValidCtrlGroup16 (ctrl : Nat -> Nat) (base : Nat) : Prop :=
  forall j : Nat, j < 16 -> IsValidCtrlByte (ctrl (base + j))
theorem simd16_msb_mask_exact (ctrl : Nat -> Nat) (base : Nat) (hv : ValidCtrlGroup16 ctrl base) :
    let av := simdMsb16Mask ctrl base
    av < 65536 /\
    (forall j : Nat, j < 16 -> (av.testBit j = true <->
      swiss_map_swiss_ctrl_empty_p_typed (ctrl (base + j) : Int) = true \/
      swiss_map_swiss_ctrl_deleted_p_typed (ctrl (base + j) : Int) = true)) /\
    (forall j : Nat, 16 <= j -> av.testBit j = false) := by
  have hsp := simdMsb16MaskGo_spec ctrl base 16; dsimp only [simdMsb16Mask]
  refine And.intro hsp.1 (And.intro (fun j hj => ?_) (fun j hj => by rw [hsp.2 j, decide_eq_false (by omega)]; rfl))
  have hvj := hv j hj; have hlt : ctrl (base + j) < 256 := by rcases hvj with h | h | h <;> omega
  rw [hsp.2 j, Nat.mod_eq_of_lt hlt, decide_eq_true hj, Bool.true_and]
  -- evaluated on the shipped predicates, not through `ctrl_msb_iff_avail`, so a change to them fails this theorem
  have hbytes : forall b : Fin 256, (b.val < 128 \/ b.val = 128 \/ b.val = 254) ->
      (swiss_map_swiss_ctrl_msb_p_typed (b.val : Int) = true <->
        swiss_map_swiss_ctrl_empty_p_typed (b.val : Int) = true \/
        swiss_map_swiss_ctrl_deleted_p_typed (b.val : Int) = true) := by decide +kernel
  exact hbytes (Fin.mk (ctrl (base + j)) hlt) hvj
theorem simd16_deleted_mask_exact (ctrl : Nat -> Nat) (base : Nat) (hv : ValidCtrlGroup16 ctrl base) :
    let av := simdMsb16Mask ctrl base
    let em := simdEq16Mask ctrl base swiss_map_ctrl_empty_typed.toNat
    let dm := swiss_map_swiss_mask16_deleted_typed (av : Int) (em : Int)
    0 <= dm /\ dm < 65536 /\
    (forall j : Nat, j < 16 ->
      (dm.toNat.testBit j = true <-> swiss_map_swiss_ctrl_deleted_p_typed (ctrl (base + j) : Int) = true)) /\
    (forall j : Nat, 16 <= j -> dm.toNat.testBit j = false) := by
  have hav := simd16_msb_mask_exact ctrl base hv; have hem := simd16_eq_mask_exact ctrl base 128
  dsimp only; rw [show swiss_map_ctrl_empty_typed.toNat = 128 from rfl]
  unfold swiss_map_swiss_mask16_deleted_typed; rw [fxXor_n (by omega) (by omega)]
  have hlt16 : simdMsb16Mask ctrl base ^^^ simdEq16Mask ctrl base 128 < 65536 :=
    Nat.xor_lt_two_pow (n := 16) hav.1 hem.1
  refine And.intro (by omega) (And.intro (by omega) (And.intro (fun j hj => ?_)
    (fun j hj => by rw [Int.toNat_natCast, Nat.testBit_xor, hav.2.2 j hj, hem.2.2.1 j hj]; rfl)))
  rw [Int.toNat_natCast, Nat.testBit_xor]
  have hvj := hv j hj; have hlt : ctrl (base + j) < 256 := by rcases hvj with h | h | h <;> omega
  have hav_j := hav.2.1 j hj; have hpart := ctrl_states_disjoint_partition (ctrl (base + j)) hvj
  have hem_j : (simdEq16Mask ctrl base 128).testBit j = true <->
      swiss_map_swiss_ctrl_empty_p_typed (ctrl (base + j) : Int) = true := by
    rw [hem.2.1 j hj, Nat.mod_eq_of_lt hlt,
      ctrl_sentinels_pinned.2.2.2.2.1 (ctrl (base + j) : Int) (by unfold aFxHalf; omega) (by unfold aFxHalf; omega)]
    omega
  cases hb1 : (simdMsb16Mask ctrl base).testBit j <;>
    cases hb2 : (simdEq16Mask ctrl base 128).testBit j <;> simp_all
theorem simd16_full_mask_exact (ctrl : Nat -> Nat) (base : Nat) (hv : ValidCtrlGroup16 ctrl base) :
    let av := simdMsb16Mask ctrl base
    let fm := swiss_map_swiss_mask16_full_typed (av : Int)
    0 <= fm /\ fm < 65536 /\
    (forall j : Nat, j < 16 ->
      (fm.toNat.testBit j = true <-> swiss_map_swiss_ctrl_full_p_typed (ctrl (base + j) : Int) = true)) /\
    (forall j : Nat, 16 <= j -> fm.toNat.testBit j = false) := by
  have hav := simd16_msb_mask_exact ctrl base hv; dsimp only; unfold swiss_map_swiss_mask16_full_typed
  have hxor : aFxXorInt (simdMsb16Mask ctrl base : Int) 65535 = ((simdMsb16Mask ctrl base ^^^ 65535 : Nat) : Int) :=
    fxXor_n (a := simdMsb16Mask ctrl base) (b := 65535) (by omega) (by omega)
  rw [hxor]
  have hlt16 : simdMsb16Mask ctrl base ^^^ 65535 < 65536 := Nat.xor_lt_two_pow (n := 16) hav.1 (by omega)
  have h65 : forall j : Nat, (65535 : Nat).testBit j = decide (j < 16) := fun j => by
    rw [show (65535 : Nat) = 2 ^ 16 - 1 by decide, Nat.testBit_two_pow_sub_one]
  refine And.intro (by omega) (And.intro (by omega) (And.intro (fun j hj => ?_)
    (fun j hj => by rw [Int.toNat_natCast, Nat.testBit_xor, hav.2.2 j hj, h65 j, decide_eq_false (by omega)]; rfl)))
  rw [Int.toNat_natCast, Nat.testBit_xor, h65 j, decide_eq_true hj]
  have hpart := ctrl_states_disjoint_partition (ctrl (base + j)) (hv j hj); have hav_j := hav.2.1 j hj
  cases hb : (simdMsb16Mask ctrl base).testBit j <;>
    simp only [Bool.false_xor, Bool.true_xor, Bool.not_true, Bool.false_eq_true, true_iff, false_iff]
  . rcases hpart.1 with hf | he | hd
    . exact hf
    . exact absurd (hav_j.mpr (Or.inl he)) (by simp [hb])
    . exact absurd (hav_j.mpr (Or.inr hd)) (by simp [hb])
  . intro hf; rcases hav_j.mp hb with he | hd
    . exact hpart.2.1 (And.intro hf he)
    . exact hpart.2.2.1 (And.intro hf hd)
def ctz16From (m i : Nat) : Nat :=
  if i >= 16 then 16 else if m.testBit i then i else ctz16From m (i + 1)
termination_by 16 - i
def ctz16 (m : Nat) : Nat := ctz16From m 0
private theorem ctz16From_spec (m i : Nat) (hlow : forall j, j < i -> m.testBit j = false)
    (hex : Exists (fun j : Nat => i <= j /\ j < 16 /\ m.testBit j = true)) :
    let k := ctz16From m i
    i <= k /\ k < 16 /\ m.testBit k = true /\ (forall j : Nat, j < k -> m.testBit j = false) := by
  induction hn : (16 - i) generalizing i with
  | zero => cases hex with | intro j hj => omega
  | succ d ih =>
    dsimp only; rw [ctz16From]; simp only [show Not (i >= 16) by omega, ite_false]
    cases hi : m.testBit i
    . simp only [Bool.false_eq_true, ite_false]
      have hlow' : forall t, t < i + 1 -> m.testBit t = false := fun t ht =>
        if hti : t = i then by rw [hti, hi] else hlow t (by omega)
      cases hex with | intro j hj =>
      have hne : Ne j i := fun hji => by subst hji; rw [hi] at hj; exact Bool.false_ne_true hj.2.2
      have hr := ih (i + 1) hlow' (Exists.intro j (And.intro (by omega) hj.2)) (by omega)
      exact And.intro (by omega) (And.intro hr.2.1 (And.intro hr.2.2.1 hr.2.2.2))
    . simp only [ite_true]; exact And.intro (Nat.le_refl i) (And.intro (by omega) (And.intro hi hlow))
private theorem testBit_sub_one_of_ctz (m k : Nat) (hk_set : m.testBit k = true)
    (hk_low : forall j : Nat, j < k -> m.testBit j = false) (j : Nat) :
    (m - 1).testBit j = if j < k then true else if j = k then false else m.testBit j := by
  have hdvd : m % 2 ^ k = 0 := by
    apply Nat.eq_of_testBit_eq; intro t; rw [Nat.testBit_mod_two_pow, Nat.zero_testBit]
    by_cases ht : t < k <;> simp [ht, hk_low]
  have hodd : (m / 2 ^ k) % 2 = 1 := by
    simp only [Nat.testBit, Nat.shiftRight_eq_div_pow, Nat.one_and_eq_mod_two] at hk_set
    have := Nat.mod_lt (m / 2 ^ k) (by omega : 0 < 2)
    cases hrem : (m / 2 ^ k) % 2 with | zero => simp [hrem] at hk_set | succ _ => omega
  let q := m / 2 ^ k
  have hq1 : 1 <= q := Nat.pos_of_ne_zero (fun h => by dsimp only [q] at h; rw [h] at hodd; omega)
  have hm_eq : m = 2 ^ k * q := by have := Nat.div_add_mod m (2 ^ k); dsimp only [q]; omega
  have hsub : m - 1 = (2 ^ k - 1) + 2 ^ k * (q - 1) := by
    have := Nat.one_le_two_pow (n := k)
    have : 2 ^ k * q = 2 ^ k + 2 ^ k * (q - 1) := by
      conv => lhs; rw [show q = 1 + (q - 1) by omega, Nat.mul_add, Nat.mul_one]
    omega
  rw [hsub, testBit_add_pow2 (2 ^ k - 1) (q - 1) k j (by have := Nat.two_pow_pos k; omega)]
  by_cases hjk : j < k
  . simp [hjk, Nat.testBit_two_pow_sub_one]
  . simp only [hjk, ite_false]; by_cases hjeq : j = k
    . subst hjeq; simp [Nat.testBit, Nat.one_and_eq_mod_two, show (q - 1) % 2 = 0 by dsimp only [q]; omega]
    . simp only [hjeq, ite_false]
      have h2d : 2 ^ (j - k) = 2 * 2 ^ (j - k - 1) := by
        conv => lhs; rw [show j - k = (j - k - 1) + 1 by omega, Nat.pow_succ, Nat.mul_comm]
      have hqmod : 1 <= q % 2 ^ (j - k) := by
        by_cases h0 : q % 2 ^ (j - k) = 0
        . exfalso; have hq0 := Nat.div_add_mod q (2 ^ (j - k))
          rw [h0, Nat.add_zero, h2d, Nat.mul_assoc] at hq0; dsimp only [q] at hq0 hodd; omega
        . omega
      have hdm := Nat.div_add_mod q (2 ^ (j - k))
      have hlt_r : q % 2 ^ (j - k) - 1 < 2 ^ (j - k) := by have := Nat.mod_lt q (Nat.two_pow_pos (j - k)); omega
      have hqdiv : (q - 1) / 2 ^ (j - k) = q / 2 ^ (j - k) := by
        rw [show q - 1 = (q % 2 ^ (j - k) - 1) + 2 ^ (j - k) * (q / 2 ^ (j - k)) by omega,
          Nat.add_mul_div_left _ _ (Nat.two_pow_pos (j - k)), Nat.div_eq_of_lt hlt_r, Nat.zero_add]
      have hmtb : m.testBit j = q.testBit (j - k) := by
        rw [hm_eq, show 2 ^ k * q = 0 + 2 ^ k * q by omega, testBit_add_pow2 0 q k j (Nat.two_pow_pos k)]; simp [hjk]
      rw [hmtb]; simp only [Nat.testBit, Nat.shiftRight_eq_div_pow, hqdiv]
theorem mask16_clear_lsb_exact (m : Nat) (hm0 : 0 < m) (hm16 : m < 65536) :
    let j0 := ctz16 m; let m' := swiss_map_swiss_mask16_clear_lsb_typed (m : Int)
    j0 < 16 /\ m.testBit j0 = true /\ (forall j : Nat, j < j0 -> m.testBit j = false) /\
    0 <= m' /\ m' < (m : Int) /\ m' < 65536 /\
    m'.toNat.testBit j0 = false /\ (forall j : Nat, Ne j j0 -> m'.toNat.testBit j = m.testBit j) := by
  have hex := exists_testBit_of_pos_pow 16 m hm0 (by omega)
  have hctz := ctz16From_spec m 0 (fun _ h => by omega)
    (by cases hex with | intro j hj => exact Exists.intro j (And.intro (by omega) hj))
  dsimp only [ctz16] at hctz; dsimp only [ctz16]; unfold swiss_map_swiss_mask16_clear_lsb_typed; dsimp only
  have hsub1 : aFxSubInt (m : Int) 1 = ((m - 1 : Nat) : Int) := fxSub_n (a := m) (b := 1) (by omega) (by omega)
  rw [hsub1, fxAnd_n (a := m) (b := m - 1) (by omega) (by omega)]
  have hle : m &&& (m - 1) <= m - 1 := Nat.and_le_right
  have hsub := testBit_sub_one_of_ctz m (ctz16From m 0) hctz.2.2.1 hctz.2.2.2
  refine And.intro hctz.2.1 (And.intro hctz.2.2.1 (And.intro hctz.2.2.2
    (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro ?_ (fun j hne => ?_)))))))
  . rw [Int.toNat_natCast, Nat.testBit_and, hsub _]; simp
  . rw [Int.toNat_natCast, Nat.testBit_and, hsub j]; by_cases hlt : j < ctz16From m 0 <;> simp [hlt, hne, hctz.2.2.2]
theorem h2s_pack_roundtrip_and_inc (h2 step : Nat) (hh2 : h2 < 128) (hstep : step <= 524288) :
    let w := swiss_map_swiss_h2s_pack_typed (h2 : Int) (step : Int)
    0 <= w /\ swiss_map_swiss_h2s_h2_typed w = (h2 : Int) /\ swiss_map_swiss_h2s_step_typed w = (step : Int) /\
    swiss_map_swiss_h2s_inc_typed w = swiss_map_swiss_h2s_pack_typed (h2 : Int) ((step + 1 : Nat) : Int) := by
  have hpack : forall s : Nat, s <= 524289 ->
      swiss_map_swiss_h2s_pack_typed (h2 : Int) (s : Int) = ((h2 + 128 * s : Nat) : Int) := fun s hs => by
    unfold swiss_map_swiss_h2s_pack_typed
    have hsh : aFxShlInt (s : Int) 7 = ((s <<< 7 : Nat) : Int) :=
      fxShl_n (a := s) (s := 7) (by omega) (by omega) (by rw [Nat.shiftLeft_eq]; omega)
    rw [hsh, fxOr_n (by omega) (by rw [Nat.shiftLeft_eq]; omega)]; congr 1
    apply Nat.eq_of_testBit_eq; intro k
    rw [Nat.testBit_or, Nat.testBit_shiftLeft, show h2 + 128 * s = 2 ^ 7 * s + h2 by omega,
      Nat.testBit_two_pow_mul_add s (by omega)]
    by_cases hk : k < 7
    . simp [hk, show Not (7 <= k) by omega]
    . have hlt : h2 < 2 ^ k := Nat.lt_of_lt_of_le (by omega : h2 < 2 ^ 7) (Nat.pow_le_pow_right (by omega) (by omega))
      simp [hk, show 7 <= k by omega, Nat.testBit_lt_two_pow hlt]
  dsimp only; rw [hpack step (by omega), hpack (step + 1) (by omega)]
  refine And.intro (by omega) (And.intro ?_ (And.intro ?_ ?_))
  . unfold swiss_map_swiss_h2s_h2_typed
    rw [show aFxAndInt ((h2 + 128 * step : Nat) : Int) 127 = (((h2 + 128 * step) &&& 127 : Nat) : Int) from
      fxAnd_n (a := h2 + 128 * step) (b := 127) (by omega) (by omega), Nat.and_two_pow_sub_one_eq_mod (n := 7)]
    congr 1; omega
  . unfold swiss_map_swiss_h2s_step_typed
    rw [show aFxShrInt ((h2 + 128 * step : Nat) : Int) 7 = (((h2 + 128 * step) >>> 7 : Nat) : Int) from
      fxShr_n (a := h2 + 128 * step) (s := 7) (by omega) (by omega), Nat.shiftRight_eq_div_pow]; congr 1; omega
  . unfold swiss_map_swiss_h2s_inc_typed
    rw [show aFxAddInt ((h2 + 128 * step : Nat) : Int) 128 = (((h2 + 128 * step) + 128 : Nat) : Int) from
      fxAdd_n (a := h2 + 128 * step) (b := 128) (by omega),
      show (h2 + 128 * step) + 128 = h2 + 128 * (step + 1) by omega]
def tri (k : Nat) : Nat := k * (k + 1) / 2
private theorem two_mul_tri (k : Nat) : 2 * tri k = k * (k + 1) := by
  unfold tri; by_cases h : k % 2 = 0
  . rw [show k = 2 * (k / 2) by omega, Nat.mul_assoc, Nat.mul_div_cancel_left _ (by omega)]
  . rw [show k + 1 = 2 * ((k + 1) / 2) by omega, <- Nat.mul_assoc, Nat.mul_comm k 2,
      Nat.mul_assoc, Nat.mul_div_cancel_left _ (by omega)]
private theorem tri_succ (k : Nat) : tri (k + 1) = tri k + (k + 1) := by
  have h1 := two_mul_tri k; have h2 := two_mul_tri (k + 1)
  have : (k + 1) * (k + 1 + 1) = k * (k + 1) + 2 * (k + 1) := by
    rw [Nat.mul_add, Nat.add_mul, Nat.mul_one, Nat.one_mul, Nat.mul_add]; omega
  omega
def probeSeq (g0 gmask : Int) : Nat -> Int
  | 0 => g0
  | k + 1 => swiss_map_swiss_next_group_typed (probeSeq g0 gmask k) ((k + 1 : Nat) : Int) gmask
theorem triangular_probe_step_closed_form (m : Nat) (hm : m <= 58) (g0 : Nat) (hg0 : g0 < 2 ^ m) :
    forall k : Nat, k < 2 ^ m ->
      probeSeq (g0 : Int) ((2 ^ m - 1 : Nat) : Int) k = (((g0 + tri k) % 2 ^ m : Nat) : Int) := by
  have hp1 : 1 <= 2 ^ m := Nat.one_le_two_pow; have hp2 : 2 ^ m <= 2 ^ 58 := Nat.pow_le_pow_right (by omega) hm
  intro k; induction k with
  | zero => intro _; simp only [probeSeq, tri, Nat.zero_mul, Nat.zero_div, Nat.add_zero, Nat.mod_eq_of_lt hg0]
  | succ k ih =>
    intro hk; simp only [probeSeq, ih (by omega), swiss_map_swiss_next_group_typed]
    have hml : (g0 + tri k) % 2 ^ m < 2 ^ m := Nat.mod_lt _ (by omega)
    rw [fxAdd_n (by omega), fxAnd_n (by omega) (by omega), Nat.and_two_pow_sub_one_eq_mod, tri_succ,
      Nat.add_mod, Nat.mod_mod, <- Nat.add_mod, Nat.add_assoc]
private theorem pow2_dvd_mul_of_odd {u v : Nat} (hodd : u % 2 = 1) (n : Nat) (hd : Dvd.dvd (2 ^ n) (u * v)) :
    Dvd.dvd (2 ^ n) v := by
  induction n generalizing v with
  | zero => exact Nat.one_dvd v
  | succ n ih =>
    have h2 : Dvd.dvd 2 (u * v) := Nat.dvd_trans (by rw [Nat.pow_succ]; exact Nat.dvd_mul_left 2 _) hd
    have hv2 : Dvd.dvd 2 v := Nat.dvd_of_mod_eq_zero (by
      by_cases he : v % 2 = 0
      . exact he
      . exfalso; have : (u * v) % 2 = 1 := by rw [Nat.mul_mod, hodd, show v % 2 = 1 by omega]
        cases h2 with | intro q hq => omega)
    cases hv2 with | intro v' hv' =>
    subst hv'; cases hd with | intro q hq =>
    have hd' : Dvd.dvd (2 ^ n) (u * v') := Exists.intro q (by
      have h1 : u * (2 * v') = 2 * (u * v') := by rw [<- Nat.mul_assoc, Nat.mul_comm u 2, Nat.mul_assoc]
      have h2' : 2 ^ (n + 1) * q = 2 * (2 ^ n * q) := by rw [Nat.pow_succ, Nat.mul_comm (2 ^ n) 2, Nat.mul_assoc]
      omega)
    cases ih hd' with | intro r hr =>
    exact Exists.intro r (by rw [Nat.pow_succ, hr, Nat.mul_comm (2 ^ n) 2, Nat.mul_assoc])
private theorem tri_diff_double (a b : Nat) (hab : a <= b) : 2 * (tri b - tri a) = (b - a) * (b + a + 1) := by
  have ha := two_mul_tri a; have hb := two_mul_tri b; have := Nat.mul_le_mul hab (by omega : a + 1 <= b + 1)
  rw [Nat.mul_sub_left_distrib, hb, ha]
  let d := b - a
  have hexp : b * (b + 1) = a * (a + 1) + d * (b + a + 1) := by
    rw [show b = d + a by omega]; simp only [Nat.add_mul, Nat.mul_add, Nat.mul_one, Nat.one_mul]
    rw [Nat.mul_comm d a]; omega
  rw [hexp, Nat.add_sub_cancel_left]
private theorem tri_mod_pow2_inj (m g0 : Nat) :
    Function.Injective (fun k : Fin (2 ^ m) =>
      Fin.mk ((g0 + tri k.val) % 2 ^ m) (Nat.mod_lt _ (Nat.two_pow_pos m))) := by
  have hpair : forall x y : Nat, x < y -> y < 2 ^ m -> (g0 + tri x) % 2 ^ m = (g0 + tri y) % 2 ^ m -> False := by
    intro x y hxy hy hm_eq
    have hx2 := two_mul_tri x; have hy2 := two_mul_tri y
    have := Nat.mul_le_mul (by omega : x <= y) (by omega : x + 1 <= y + 1)
    have hmod0 : (tri y - tri x) % 2 ^ m = 0 := by
      have h1 : ((g0 + tri x) % 2 ^ m + (tri y - tri x) % 2 ^ m) % 2 ^ m = (g0 + tri x) % 2 ^ m := by
        rw [<- Nat.add_mod, show g0 + tri x + (tri y - tri x) = g0 + tri y by omega, hm_eq]
      have := Nat.mod_lt (g0 + tri x) (Nat.two_pow_pos m); have := Nat.mod_lt (tri y - tri x) (Nat.two_pow_pos m)
      by_cases hs : (g0 + tri x) % 2 ^ m + (tri y - tri x) % 2 ^ m < 2 ^ m
      . rw [Nat.mod_eq_of_lt hs] at h1; omega
      . rw [Nat.mod_eq_sub_mod (by omega), Nat.mod_eq_of_lt (by omega)] at h1; omega
    have hd1 : Dvd.dvd (2 ^ (m + 1)) ((y - x) * (y + x + 1)) := by
      rw [<- tri_diff_double x y (by omega), Nat.pow_succ]
      cases Nat.dvd_of_mod_eq_zero hmod0 with | intro q hq =>
      exact Exists.intro q (by rw [hq, Nat.mul_comm (2 ^ m) 2, Nat.mul_assoc])
    have hp : 2 ^ (m + 1) = 2 ^ m * 2 := Nat.pow_succ 2 m
    rcases (by omega : (y - x) % 2 = 1 \/ (y + x + 1) % 2 = 1) with ho1 | ho2
    . have := Nat.le_of_dvd (by omega) (pow2_dvd_mul_of_odd ho1 (m + 1) hd1); omega
    . rw [Nat.mul_comm] at hd1; have := Nat.le_of_dvd (by omega) (pow2_dvd_mul_of_odd ho2 (m + 1) hd1); omega
  intro a b heq; have hmod : (g0 + tri a.val) % 2 ^ m = (g0 + tri b.val) % 2 ^ m := congrArg Fin.val heq
  apply Fin.ext; by_cases h : a.val = b.val
  . exact h
  . exfalso; rcases Nat.lt_or_gt_of_ne h with hlt | hgt
    . exact hpair a.val b.val hlt b.isLt hmod
    . exact hpair b.val a.val hgt a.isLt hmod.symm
private def swapFin {n : Nat} (a b x : Fin n) : Fin n := if x = a then b else if x = b then a else x
private theorem swapFin_invol {n : Nat} (a b x : Fin n) : swapFin a b (swapFin a b x) = x := by
  unfold swapFin; by_cases h1 : x = a
  . subst h1; by_cases h2 : b = x <;> simp [h2]
  . by_cases h2 : x = b <;> simp [h1, h2]
private theorem swapFin_inj {n : Nat} (a b : Fin n) : Function.Injective (swapFin a b) := fun x y h => by
  have := congrArg (swapFin a b) h; rwa [swapFin_invol, swapFin_invol] at this
private theorem fin_surj_of_inj (n : Nat) (f : Fin n -> Fin n) (hinj : Function.Injective f) :
    Function.Surjective f := by
  induction n with
  | zero => intro y; exact Fin.elim0 y
  | succ n ih =>
    let last : Fin (n + 1) := Fin.mk n (Nat.lt_succ_self n)
    let g : Fin (n + 1) -> Fin (n + 1) := fun x => swapFin (f last) last (f x)
    have hginj : Function.Injective g := (swapFin_inj (f last) last).comp hinj
    have hglast : g last = last := by simp [g, swapFin]
    let g' : Fin n -> Fin n := fun x =>
      let y := g (Fin.mk x.val (Nat.lt_succ_of_lt x.isLt))
      Fin.mk y.val (by
        have hne : Ne y last := fun heq => by
          have hv : (Fin.mk x.val (Nat.lt_succ_of_lt x.isLt) : Fin (n + 1)).val = last.val :=
            congrArg Fin.val (hginj (heq.trans hglast.symm))
          have := x.isLt; dsimp only [last] at hv; omega
        have : Ne y.val n := fun hv => hne (Fin.ext hv); omega)
    have hg'inj : Function.Injective g' := fun x1 x2 h => by
      have hv : (g' x1).val = (g' x2).val := congrArg Fin.val h
      exact Fin.ext (congrArg (fun a : Fin (n + 1) => a.val) (hginj (Fin.ext hv)))
    intro y; let z := swapFin (f last) last y
    by_cases hz : z = last
    . have hfl : swapFin (f last) last (f last) = last := by simp [swapFin]
      exact Exists.intro last (swapFin_inj (f last) last (hfl.trans hz.symm))
    . cases ih g' hg'inj (Fin.mk z.val (by have : Ne z.val n := fun hv => hz (Fin.ext hv); omega)) with
      | intro x hx =>
        have hv : (g' x).val = z.val := congrArg Fin.val hx
        exact Exists.intro (Fin.mk x.val (Nat.lt_succ_of_lt x.isLt)) (swapFin_inj (f last) last (Fin.ext hv))
theorem triangular_probe_bijection (m g0 : Nat) :
    let f : Fin (2 ^ m) -> Fin (2 ^ m) := fun k => Fin.mk ((g0 + tri k.val) % 2 ^ m) (Nat.mod_lt _ (Nat.two_pow_pos m))
    Function.Injective f /\ Function.Surjective f :=
  And.intro (tri_mod_pow2_inj m g0) (fin_surj_of_inj (2 ^ m) _ (tri_mod_pow2_inj m g0))
theorem load_factor_leaves_empty (cap : Int) (hcap : 16 <= cap) :
    0 < swiss_map_swiss_max_load_typed cap /\ swiss_map_swiss_max_load_typed cap <= cap - 2 /\
    swiss_map_swiss_max_load_typed cap < cap := by
  unfold swiss_map_swiss_max_load_typed; rw [alien_fdiv_pos_eq cap 8 (by omega)]; omega
def IsPow2Cap (cap : Int) : Prop := Exists (fun m : Nat => 4 <= m /\ m <= 23 /\ cap = ((2 ^ m : Nat) : Int))
theorem pow2_cap_valid (need : Int) (hn0 : -aFxHalf <= need) (hn1 : need < aFxHalf) :
    let cap := swiss_map_swiss_pow2_cap_typed need
    (need <= 7340032 -> IsPow2Cap cap /\ cap <= swiss_map_max_cap_typed /\
      need <= swiss_map_swiss_max_load_typed cap /\ swiss_map_swiss_max_load_typed cap < cap) /\
    (7340032 < need -> cap = 0) := by
  have hloop : forall (rem m : Nat) (nd : Int), 4 <= m -> m + rem = 23 ->
      let res := swiss_map_pow2_cap_loop_typed ((2 ^ m : Nat) : Int) nd (rem : Int) (by omega)
      IsPow2Cap res /\ (nd <= 7340032 -> nd <= swiss_map_swiss_max_load_typed res) := by
    intro rem; induction rem with
    | zero =>
      intro m nd hm hsum; have hm23 : m = 23 := by omega
      dsimp only; unfold swiss_map_pow2_cap_loop_typed; simp only [show ((0 : Nat) : Int) <= 0 by omega, dite_true]
      refine And.intro (Exists.intro 23 (And.intro (by omega) (And.intro (by omega) (by rw [hm23])))) (fun hnd => ?_)
      rw [hm23, show swiss_map_swiss_max_load_typed ((2 ^ 23 : Nat) : Int) = 7340032 by decide]; omega
    | succ r ih =>
      intro m nd hm hsum; have hp : 2 ^ m <= 2 ^ 22 := Nat.pow_le_pow_right (by omega) (by omega)
      dsimp only; unfold swiss_map_pow2_cap_loop_typed
      simp only [show Not (((r + 1 : Nat) : Int) <= 0) by omega, dite_false]
      split
      . rename_i hc; simp only [Bool.or_eq_true, decide_eq_true_eq] at hc
        refine And.intro (Exists.intro m (And.intro hm (And.intro (by omega) rfl))) (fun _ => ?_)
        rcases hc with hok | hbad; exact hok; omega
      . have heq : swiss_map_pow2_cap_loop_typed (((2 ^ m : Nat) : Int) + ((2 ^ m : Nat) : Int)) nd
            (((r + 1 : Nat) : Int) - 1) (by omega) =
            swiss_map_pow2_cap_loop_typed ((2 ^ (m + 1) : Nat) : Int) nd (r : Int) (by omega) := by
          congr 1; . rw [Nat.pow_succ]; omega
          . omega
        rw [heq]; exact ih (m + 1) nd (by omega) (by omega)
  dsimp only; unfold swiss_map_swiss_pow2_cap_typed
  rw [fxW hn0 hn1, fxW (n := 7340032) (by simp [aFxHalf]) (by simp [aFxHalf]),
    fxW (n := 14) (by simp [aFxHalf]) (by simp [aFxHalf])]
  refine And.intro (fun hneed => ?_) (fun hgt => by simp only [show need > 7340032 by omega, dite_true])
  simp only [show Not (need > 7340032) by omega, dite_false]; split
  . exact And.intro (Exists.intro 4 (And.intro (by omega) (And.intro (by omega) (by decide))))
      (And.intro (by decide)
        (And.intro (by rw [show swiss_map_swiss_max_load_typed 16 = 14 by decide]; omega) (by decide)))
  . have hinv := hloop 19 4 need (by omega) (by omega); dsimp only at hinv
    have hle : swiss_map_pow2_cap_loop_typed 16 need 19 (by omega) =
        swiss_map_pow2_cap_loop_typed ((2 ^ 4 : Nat) : Int) need ((19 : Nat) : Int) (by omega) := rfl
    rw [<- hle] at hinv; cases hinv.1 with | intro m hm =>
    have := Nat.pow_le_pow_right (by omega : 0 < 2) hm.1; have := Nat.pow_le_pow_right (by omega : 0 < 2) hm.2.1
    have hmc : swiss_map_max_cap_typed = 8388608 := rfl
    exact And.intro hinv.1 (And.intro (by rw [hm.2.2, hmc]; omega)
      (And.intro (hinv.2 hneed) (load_factor_leaves_empty _ (by rw [hm.2.2]; omega)).2.2))
theorem rehash_cap_leaves_growth (nlen : Int) (m : Nat) (hm4 : 4 <= m) (hm23 : m <= 23) (hn0 : 0 <= nlen) :
    let cap := ((2 ^ m : Nat) : Int); let ncap := swiss_map_swiss_rehash_cap_typed nlen cap
    (((m <= 22 /\ nlen <= swiss_map_swiss_max_load_typed cap) \/ (m = 23 /\ nlen < 7340032)) ->
      IsPow2Cap ncap /\ ncap <= swiss_map_max_cap_typed /\
      nlen < swiss_map_swiss_max_load_typed ncap /\ swiss_map_swiss_max_load_typed ncap < ncap) /\
    ((m = 23 /\ nlen = 7340032) -> ncap = 16777216 /\ swiss_map_max_cap_typed < ncap) := by
  have h16 : 2 ^ 4 <= 2 ^ m := Nat.pow_le_pow_right (by omega) hm4
  have h23 : 2 ^ m <= 2 ^ 23 := Nat.pow_le_pow_right (by omega) hm23
  have hml : forall k : Nat, swiss_map_swiss_max_load_typed ((2 ^ k : Nat) : Int) = ((2 ^ k - 2 ^ k / 8 : Nat) : Int) :=
    fun k => by
      unfold swiss_map_swiss_max_load_typed; have := Nat.div_le_self (2 ^ k) 8
      rw [alien_fdiv_pos_eq _ 8 (by omega), show (8 : Int) = ((8 : Nat) : Int) from rfl, <- Int.natCast_ediv]; omega
  dsimp only; refine And.intro (fun hcase => ?_) (fun h => by rw [h.1, h.2]; decide)
  have hlen_lt : nlen < ((2 ^ m : Nat) : Int) := by
    cases hcase with
    | inl h => have hle := h.2; rw [hml] at hle; omega
    | inr h => rw [h.1]; omega
  have hshl_n : aFxShlInt nlen 1 = nlen + nlen := by
    rw [show nlen = (nlen.toNat : Int) by omega]
    have h : aFxShlInt (nlen.toNat : Int) 1 = ((nlen.toNat <<< 1 : Nat) : Int) :=
      fxShl_n (a := nlen.toNat) (s := 1) (by omega) (by omega) (by rw [Nat.shiftLeft_eq]; omega)
    rw [h, Nat.shiftLeft_eq]; omega
  have hshl_c : aFxShlInt ((2 ^ m : Nat) : Int) 1 = ((2 ^ (m + 1) : Nat) : Int) := by
    rw [show aFxShlInt ((2 ^ m : Nat) : Int) 1 = (((2 ^ m) <<< 1 : Nat) : Int) from
      fxShl_n (a := 2 ^ m) (s := 1) (by omega) (by omega) (by rw [Nat.shiftLeft_eq]; omega),
      Nat.shiftLeft_eq, Nat.pow_one, Nat.pow_succ]
  unfold swiss_map_swiss_rehash_cap_typed
  rw [hshl_n, hshl_c, fxW (n := nlen + nlen) (by simp [aFxHalf]; omega) (by simp [aFxHalf]; omega),
    fxWn (n := 2 ^ m) (by omega), fxW (n := 8388608) (by simp [aFxHalf]) (by simp [aFxHalf]),
    fxW (n := nlen) (by simp [aFxHalf]; omega) (by simp [aFxHalf]; omega),
    fxW (n := 7340032) (by simp [aFxHalf]) (by simp [aFxHalf])]
  have hmc : swiss_map_max_cap_typed = 8388608 := rfl
  split
  . exact And.intro (Exists.intro m (And.intro hm4 (And.intro hm23 rfl)))
      (And.intro (by rw [hmc]; omega) (And.intro (by rw [hml]; omega) (load_factor_leaves_empty _ (by omega)).2.2))
  . split
    . rename_i hc; simp only [Bool.and_eq_true, decide_eq_true_eq] at hc
      have hml8 : swiss_map_swiss_max_load_typed 8388608 = 7340032 := by decide
      exact And.intro (Exists.intro 23 (And.intro (by omega) (And.intro (by omega) (by decide))))
        (And.intro (by rw [hmc]; omega) (And.intro (by omega) (by omega)))
    . rename_i _ hnm23; cases hcase with
      | inl h =>
        have hle := h.2; have h2m1 : 2 ^ (m + 1) = 2 * 2 ^ m := by rw [Nat.pow_succ]; omega
        have hle23 : 2 ^ (m + 1) <= 2 ^ 23 := Nat.pow_le_pow_right (by omega) (by omega : m + 1 <= 23)
        exact And.intro (Exists.intro (m + 1) (And.intro (by omega) (And.intro (by omega) rfl)))
          (And.intro (by rw [hmc]; omega)
            (And.intro (by rw [hml] at hle; rw [hml]; omega) (load_factor_leaves_empty _ (by omega)).2.2))
      | inr h =>
        have hm23eq := h.1; have hlt := h.2; subst hm23eq
        have ht : (decide (((2 ^ 23 : Nat) : Int) = 8388608) && decide (nlen < 7340032)) = true := by simp [hlt]
        exact absurd ht hnm23
theorem ctrl_group_in_bounds (m : Nat) (hm4 : 4 <= m) (hm23 : m <= 23) (g : Int)
    (hg0 : 0 <= g) (hg1 : g < ((2 ^ (m - 4) : Nat) : Int)) :
    let cap := ((2 ^ m : Nat) : Int); let base := swiss_map_swiss_group_base_typed g
    let co := swiss_map_swiss_ctrl_off_typed base
    cap <= swiss_map_max_cap_typed /\ 0 <= base /\ base = g * 16 /\ base % 16 = 0 /\
    base + 15 < cap /\ co = 16 + base /\ 16 <= co /\ co + 15 < 16 + cap := by
  have hsp : 2 ^ m = 2 ^ (m - 4) * 16 := by rw [show 16 = 2 ^ 4 by decide, <- Nat.pow_add]; congr 1; omega
  have h23 : 2 ^ m <= 8388608 := Nat.pow_le_pow_right (by omega) hm23
  have hshl : swiss_map_swiss_group_base_typed g = ((g.toNat * 16 : Nat) : Int) := by
    unfold swiss_map_swiss_group_base_typed; conv => lhs; rw [show g = (g.toNat : Int) by omega]
    rw [show aFxShlInt (g.toNat : Int) 4 = ((g.toNat <<< 4 : Nat) : Int) from
      fxShl_n (a := g.toNat) (s := 4) (by omega) (by omega) (by rw [Nat.shiftLeft_eq]; omega), Nat.shiftLeft_eq]
  have hco : swiss_map_swiss_ctrl_off_typed ((g.toNat * 16 : Nat) : Int) = ((16 + g.toNat * 16 : Nat) : Int) :=
    fxAdd_n (a := 16) (b := g.toNat * 16) (by omega)
  have hmc : swiss_map_max_cap_typed = 8388608 := rfl
  dsimp only; rw [hshl, hco, hmc]; omega
theorem kv_off_in_bounds (m : Nat) (hm4 : 4 <= m) (hm23 : m <= 23) (slot : Nat) (hslot : slot < 2 ^ m) :
    let cap := ((2 ^ m : Nat) : Int); let gmask := ((2 ^ (m - 4) - 1 : Nat) : Int)
    let off := swiss_map_swiss_kv_off_typed gmask (slot : Int)
    let voff := swiss_map_swiss_val_off_typed gmask (slot : Int)
    off = 16 + cap + 16 * (slot : Int) /\ off % 16 = 0 /\ 16 + cap <= off /\ off + 15 < 16 + 17 * cap /\
    voff = off + 8 /\ voff + 7 < 16 + 17 * cap /\ swiss_map_swiss_kv_off_typed gmask cap = 16 + 17 * cap := by
  have hsp : 2 ^ m = 2 ^ (m - 4) * 16 := by rw [show 16 = 2 ^ 4 by decide, <- Nat.pow_add]; congr 1; omega
  have hp1 : 1 <= 2 ^ (m - 4) := Nat.one_le_two_pow; have h23 : 2 ^ m <= 8388608 := Nat.pow_le_pow_right (by omega) hm23
  have hkv : forall s : Nat, s <= 2 ^ m ->
      swiss_map_swiss_kv_off_typed ((2 ^ (m - 4) - 1 : Nat) : Int) (s : Int) =
        (((((2 ^ (m - 4) - 1) + 2) + s) * 16 : Nat) : Int) := fun s hs => by
    unfold swiss_map_swiss_kv_off_typed
    have ha1 : aFxAddInt ((2 ^ (m - 4) - 1 : Nat) : Int) 2 = (((2 ^ (m - 4) - 1) + 2 : Nat) : Int) :=
      fxAdd_n (a := 2 ^ (m - 4) - 1) (b := 2) (by omega)
    have ha2 : aFxAddInt (((2 ^ (m - 4) - 1) + 2 : Nat) : Int) (s : Int) =
        ((((2 ^ (m - 4) - 1) + 2) + s : Nat) : Int) := fxAdd_n (a := (2 ^ (m - 4) - 1) + 2) (b := s) (by omega)
    have hs4 : aFxShlInt ((((2 ^ (m - 4) - 1) + 2) + s : Nat) : Int) 4 =
        (((((2 ^ (m - 4) - 1) + 2) + s) <<< 4 : Nat) : Int) :=
      fxShl_n (a := ((2 ^ (m - 4) - 1) + 2) + s) (s := 4) (by omega) (by omega) (by rw [Nat.shiftLeft_eq]; omega)
    rw [ha1, ha2, hs4, Nat.shiftLeft_eq]
  have hv : swiss_map_swiss_val_off_typed ((2 ^ (m - 4) - 1 : Nat) : Int) (slot : Int) =
      ((((((2 ^ (m - 4) - 1) + 2) + slot) * 16 + 8 : Nat) : Int)) := by
    unfold swiss_map_swiss_val_off_typed
    have hk := hkv slot (by omega); unfold swiss_map_swiss_kv_off_typed at hk
    rw [hk]; exact fxAdd_n (b := 8) (by omega)
  dsimp only; rw [hkv slot (by omega), hkv (2 ^ m) (Nat.le_refl _), hv]; omega
theorem i64_u32_roundtrip (x : Int) (hx0 : -aFxHalf <= x) (hx1 : x < aFxHalf) :
    swiss_map_swiss_i64_from_u32s_typed (swiss_map_swiss_i64_lo32_typed x) (swiss_map_swiss_i64_hi32_typed x) = x := by
  unfold swiss_map_swiss_i64_from_u32s_typed swiss_map_swiss_i64_lo32_typed swiss_map_swiss_i64_hi32_typed
  let u : Nat := toU61 x; have hu_lt := toU61_lt x
  have hc32 : (Int.emod (4294967295 : Int) aFxModVal).toNat = 4294967295 := emod_lt (n := 4294967295) (by omega)
  have hlo : aFxAndInt x 4294967295 = ((u % 4294967296 : Nat) : Int) := by
    simp only [aFxAndInt, Int.ofNat_eq_natCast, hc32, Nat.and_two_pow_sub_one_eq_mod (n := 32)]
    exact fxWn (Nat.lt_of_lt_of_le (Nat.mod_lt _ (by omega)) (by omega))
  have hshr : aFxShrInt x 32 = x / 4294967296 := by
    simp only [aFxShrInt, fxW (n := 32) (by simp [aFxHalf]) (by simp [aFxHalf]), fxW hx0 hx1,
      show (Int.emod (32 : Int) 64).toNat = 32 by decide, show (2 : Int) ^ 32 = 4294967296 by decide,
      alien_fdiv_pos_eq x 4294967296 (by omega)]
    exact fxW (by simp [aFxHalf] at hx0 hx1; simp [aFxHalf]; omega)
      (by simp [aFxHalf] at hx0 hx1; simp [aFxHalf]; omega)
  have hhi_mod : toU61 (x / 4294967296) % 4294967296 % 536870912 = u / 4294967296 := by
    dsimp only [u]; unfold toU61; simp only [aFxModVal, aFxHalf] at hx0 hx1; simp only [aFxModVal]
    change (x / 4294967296 % 2305843009213693952).toNat % 4294967296 % 536870912 =
      (x % 2305843009213693952).toNat / 4294967296; omega
  have hhi : aFxAndInt (aFxShrInt x 32) 4294967295 = ((toU61 (x / 4294967296) % 4294967296 : Nat) : Int) := by
    rw [hshr]; simp only [aFxAndInt, Int.ofNat_eq_natCast, hc32, Nat.and_two_pow_sub_one_eq_mod (n := 32)]
    exact fxWn (Nat.lt_of_lt_of_le (Nat.mod_lt _ (by omega)) (by omega))
  rw [hlo, hhi]
  have hshl : (Int.emod (aFxShlInt ((toU61 (x / 4294967296) % 4294967296 : Nat) : Int) 32) aFxModVal).toNat =
      (u / 4294967296) * 4294967296 := by
    change toU61 (aFxShlInt ((toU61 (x / 4294967296) % 4294967296 : Nat) : Int) 32) = _
    unfold aFxShlInt; rw [toU61_aFxWrap, Int.ofNat_eq_natCast, toU61_nat_mod,
      fxW (n := 32) (by simp [aFxHalf]) (by simp [aFxHalf]),
      emod_lt (Nat.lt_of_lt_of_le (Nat.mod_lt _ (by omega)) (by omega)),
      show (Int.emod (32 : Int) 64).toNat = 32 by decide, Nat.shiftLeft_eq,
      show 2 ^ 32 = 4294967296 by decide, show 2305843009213693952 = 536870912 * 4294967296 by decide,
      Nat.mul_mod_mul_right, hhi_mod]
  unfold aFxOrInt; rw [Int.ofNat_eq_natCast, emod_lt (Nat.lt_of_lt_of_le (Nat.mod_lt _ (by omega)) (by omega)), hshl]
  have hor : (u % 4294967296) ||| ((u / 4294967296) * 4294967296) = u := by
    apply Nat.eq_of_testBit_eq; intro k
    conv => rhs; rw [show u = (u % 4294967296) + 2 ^ 32 * (u / 4294967296) by omega]
    rw [testBit_add_pow2 _ _ 32 k (Nat.mod_lt u (by omega)), Nat.testBit_or,
      show (u / 4294967296) * 4294967296 = (u / 4294967296) <<< 32 by rw [Nat.shiftLeft_eq], Nat.testBit_shiftLeft]
    by_cases hk : k < 32
    . simp [hk, show Not (32 <= k) by omega]
    . have hlt : u % 4294967296 < 2 ^ k :=
        Nat.lt_of_lt_of_le (Nat.mod_lt u (by omega)) (Nat.pow_le_pow_right (by omega : 0 < 2) (by omega : 32 <= k))
      simp [hk, show 32 <= k by omega, Nat.testBit_lt_two_pow hlt]
  rw [hor]; exact aFxWrap_toU61 hx0 hx1

private theorem native_layout_add (a b : Int64) (ha : 0 <= a.toInt) (hb : 0 <= b.toInt)
    (hs : a.toInt + b.toInt < aFxHalf) : (aFx61Add a b).toInt = a.toInt + b.toInt := by
  apply aFx61Add_no_wrap <;> simp only [alienInFix61I64, alienInFix61, aFxHalf] at * <;> omega

private theorem native_layout_shl4 (a : Int64) (ha : 0 <= a.toInt) (hs : 16 * a.toInt < aFxHalf) :
    (aFx61ShlLit a 4).toInt = 16 * a.toInt := by
  have hn : a.toInt = (a.toInt.toNat : Int) := (Int.toNat_of_nonneg ha).symm
  have hshift := fxShl_n (a := a.toInt.toNat) (s := 4) (by simp only [aFxHalf] at hs; omega)
    (by decide) (by rw [Nat.shiftLeft_eq]; simp only [aFxHalf] at hs; omega)
  rw [Nat.shiftLeft_eq] at hshift
  change aFxShlInt (a.toInt.toNat : Int) 4 = ((a.toInt.toNat * 16 : Nat) : Int) at hshift
  simp only [Int.natCast_mul, Int.cast_ofNat_Int, <- hn] at hshift
  rw [aFx61ShlLit, aFx61OfInt_toInt, hshift, fxW (by simp [aFxHalf]; omega) (by omega)]
  omega

/-- The native offsets keep a 16-byte control scan and the selected key/value pair in disjoint regions.
    The caller supplies a valid group and slot for a capacity of at most 2^23 slots. -/
theorem native_slot_layout (gmask group slot : Int64)
    (hm0 : 0 <= gmask.toInt) (hm : gmask.toInt < 524288)
    (hg0 : 0 <= group.toInt) (hg : group.toInt <= gmask.toInt)
    (hs0 : 0 <= slot.toInt) (hs : slot.toInt < 16 * (gmask.toInt + 1)) :
    let cap := 16 * (gmask.toInt + 1)
    let base := AlienNative.swiss_map_swiss_group_base group
    let ctrl := (AlienNative.swiss_map_swiss_ctrl_off base).toInt
    let key := (AlienNative.swiss_map_swiss_kv_off gmask slot).toInt
    let value := (AlienNative.swiss_map_swiss_val_off gmask slot).toInt
    ctrl = 16 + 16 * group.toInt /\ 16 <= ctrl /\ ctrl + 15 < 16 + cap /\
    key = 16 + cap + 16 * slot.toInt /\ ctrl + 15 < key /\ key + 7 < value /\
    value = key + 8 /\ value + 7 < 16 + 17 * cap := by
  have half : aFxHalf = 1152921504606846976 := rfl
  have c2 : (Int64.ofInt 2).toInt = 2 := by decide
  have c8 : (Int64.ofInt 8).toInt = 8 := by decide
  have c16 : (Int64.ofInt 16).toInt = 16 := by decide
  have base := native_layout_shl4 group hg0 (by omega)
  have ctrl := native_layout_add (Int64.ofInt 16) (aFx61ShlLit group 4) (by omega) (by omega) (by omega)
  have start := native_layout_add gmask (Int64.ofInt 2) hm0 (by omega) (by omega)
  have pair := native_layout_add (aFx61Add gmask (Int64.ofInt 2)) slot (by omega) hs0 (by omega)
  have key := native_layout_shl4 (aFx61Add (aFx61Add gmask (Int64.ofInt 2)) slot) (by omega) (by omega)
  have value := native_layout_add (aFx61ShlLit (aFx61Add (aFx61Add gmask (Int64.ofInt 2)) slot) 4)
    (Int64.ofInt 8) (by omega) (by omega) (by omega)
  simp only [AlienNative.swiss_map_swiss_group_base, AlienNative.swiss_map_swiss_ctrl_off,
    AlienNative.swiss_map_swiss_kv_off, AlienNative.swiss_map_swiss_val_off]
  rw [ctrl, value, key, pair, base, start, c2, c8, c16]
  omega

#print axioms native_slot_layout

#print axioms swiss_hash_bijective
#print axioms ctrl_sentinels_pinned
#print axioms h2_disjoint_from_sentinels
#print axioms ctrl_states_disjoint_partition
#print axioms ctrl_msb_iff_avail
#print axioms h1_in_group_bounds
#print axioms simd16_eq_mask_exact
#print axioms simd16_msb_mask_exact
#print axioms simd16_deleted_mask_exact
#print axioms simd16_full_mask_exact
#print axioms mask16_clear_lsb_exact
#print axioms h2s_pack_roundtrip_and_inc
#print axioms triangular_probe_step_closed_form
#print axioms triangular_probe_bijection
#print axioms load_factor_leaves_empty
#print axioms pow2_cap_valid
#print axioms rehash_cap_leaves_growth
#print axioms ctrl_group_in_bounds
#print axioms kv_off_in_bounds
#print axioms i64_u32_roundtrip

end SwissMapProof
