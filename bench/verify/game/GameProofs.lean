import GameExtracted

/-
  Formal safety and correctness proofs directly over shipped AlienGames leaf modules
  mechanically extracted by `alien-lean` from:
    - `lib/game/core_step.aln`
    - `lib/game/agin_frame.aln`
    - `lib/game/agdl_frame.aln`
    - `lib/game/agst_frame.aln`
    - `lib/game/agmp_guard.aln`
  (design `docs/ALIEN-GAMES-DESIGN.md` Section 8, obligations G-P1 through G-P4).

  Init-only, complete proofs, zero custom declarations; every public theorem is audited via #print axioms.
-/

set_option maxRecDepth 4096
set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

namespace GameProofs

open AlienPrelude
open GameExtracted

-- ===========================================================================
-- Private 61-bit fixnum wrap/arithmetic lemmas
-- ===========================================================================

private theorem wrap_id (n : Int) (h1 : -1152921504606846976 ≤ n) (h2 : n < 1152921504606846976) :
    aFxWrap n = n := by
  unfold aFxWrap
  simp only [aFxModVal, aFxHalf]
  have e : Int.emod n 2305843009213693952 = n % 2305843009213693952 := rfl
  rw [e]
  split <;> omega

private theorem add_id (a b : Int) (ha : -1152921504606846976 ≤ a) (ha2 : a < 1152921504606846976)
    (hb : -1152921504606846976 ≤ b) (hb2 : b < 1152921504606846976)
    (hp1 : -1152921504606846976 ≤ a + b) (hp2 : a + b < 1152921504606846976) :
    aFxAddInt a b = a + b := by
  unfold aFxAddInt
  rw [wrap_id a ha ha2, wrap_id b hb hb2, wrap_id (a + b) hp1 hp2]

private theorem sub_id (a b : Int) (ha : -1152921504606846976 ≤ a) (ha2 : a < 1152921504606846976)
    (hb : -1152921504606846976 ≤ b) (hb2 : b < 1152921504606846976)
    (hp1 : -1152921504606846976 ≤ a - b) (hp2 : a - b < 1152921504606846976) :
    aFxSubInt a b = a - b := by
  unfold aFxSubInt
  rw [wrap_id a ha ha2, wrap_id b hb hb2, wrap_id (a - b) hp1 hp2]

private theorem mul_id (a b : Int) (ha : -1152921504606846976 ≤ a) (ha2 : a < 1152921504606846976)
    (hb : -1152921504606846976 ≤ b) (hb2 : b < 1152921504606846976)
    (hp1 : -1152921504606846976 ≤ a * b) (hp2 : a * b < 1152921504606846976) :
    aFxMulInt a b = a * b := by
  unfold aFxMulInt
  rw [wrap_id a ha ha2, wrap_id b hb hb2, wrap_id (a * b) hp1 hp2]

private theorem div_id (a b : Int) (ha0 : 0 ≤ a) (ha2 : a < 1152921504606846976)
    (hb0 : 0 < b) (hb2 : b < 1152921504606846976) :
    aFxDivInt a b = a / b := by
  unfold aFxDivInt
  rw [wrap_id a (by omega) ha2, wrap_id b (by omega) hb2]
  dsimp only
  have hne : (b == 0) = false := by
    simp [beq_eq_false_iff_ne]
    omega
  rw [hne]
  simp only [Bool.false_eq_true, ↓reduceIte]
  rw [Int.fdiv_eq_ediv_of_nonneg a (by omega)]
  have q0 : 0 ≤ a / b := Int.ediv_nonneg ha0 (by omega)
  have q1 : a / b ≤ a := Int.ediv_le_self b ha0
  exact wrap_id _ (by omega) (by omega)

private theorem and3_eq_mod4 (n : Int) (h0 : 0 ≤ n) (h1 : n < 1152921504606846976) :
    aFxAndInt n 3 = n % 4 := by
  unfold aFxAndInt
  simp only [aFxModVal]
  have hm : Int.emod n 2305843009213693952 = n := Int.emod_eq_of_lt h0 (by omega)
  have hm3 : Int.emod 3 2305843009213693952 = 3 := by decide
  rw [hm, hm3]
  have hnat : (n.toNat &&& (3 : Int).toNat) = n.toNat % 4 := by
    have h3 : (3 : Int).toNat = 2 ^ 2 - 1 := by decide
    rw [h3, Nat.and_two_pow_sub_one_eq_mod]
  rw [hnat]
  have heq : Int.ofNat (n.toNat % 4) = n % 4 := by
    change ((n.toNat % 4 : Nat) : Int) = n % 4
    omega
  rw [heq]
  exact wrap_id (n % 4) (by omega) (by omega)

private theorem nat_and_align4_le131 : ∀ m : Nat, m ≤ 131 → (m &&& 1073741820) = (m / 4) * 4 := by
  intro m hm
  have h : ∀ k : Fin 132, (k.val &&& 1073741820) = (k.val / 4) * 4 := by decide
  exact h ⟨m, by omega⟩

-- ===========================================================================
-- G-P1: Fixed-Timestep Simulation Laws (lib/game/core_step.aln)
-- ===========================================================================

theorem gp1_clamp_dt_bounds (dt : Int)
    (hlo : -1152921504606846976 ≤ dt) (hhi : dt < 1152921504606846976) :
    0 ≤ game_core_step_ag_clamp_dt_typed dt ∧
    game_core_step_ag_clamp_dt_typed dt ≤ 100000 := by
  unfold game_core_step_ag_clamp_dt_typed
  rw [wrap_id dt hlo hhi, wrap_id 0 (by decide) (by decide), wrap_id 100000 (by decide) (by decide)]
  split
  · omega
  · split <;> omega

theorem gp1_step_count_bounded (accum dt fixedDt maxSub : Int)
    (ha : 0 ≤ accum) (ha2 : accum ≤ 100000)
    (hd : 0 ≤ dt) (hd2 : dt ≤ 100000)
    (hf : 4167 ≤ fixedDt) (hf2 : fixedDt ≤ 33333)
    (hm : 1 ≤ maxSub) (hm2 : maxSub ≤ 4) :
    0 ≤ game_core_step_ag_step_count_typed accum dt fixedDt maxSub ∧
    game_core_step_ag_step_count_typed accum dt fixedDt maxSub ≤ maxSub := by
  unfold game_core_step_ag_step_count_typed
  rw [wrap_id accum (by omega) (by omega), wrap_id dt (by omega) (by omega),
      wrap_id fixedDt (by omega) (by omega), wrap_id maxSub (by omega) (by omega),
      wrap_id 0 (by decide) (by decide)]
  have hcond : (decide (accum < 0) || decide (dt < 0) || decide (fixedDt ≤ 0) || decide (maxSub ≤ 0)) = false := by
    simp [show ¬ (accum < 0) by omega, show ¬ (dt < 0) by omega,
          show ¬ (fixedDt ≤ 0) by omega, show ¬ (maxSub ≤ 0) by omega]
  rw [hcond]
  simp only [Bool.false_eq_true, ↓reduceDIte]
  rw [add_id accum dt (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  rw [div_id (accum + dt) fixedDt (by omega) (by omega) (by omega) (by omega)]
  have q0 : 0 ≤ (accum + dt) / fixedDt := Int.ediv_nonneg (by omega) (by omega)
  have q1 : (accum + dt) / fixedDt ≤ accum + dt := Int.ediv_le_self fixedDt (by omega)
  rw [wrap_id ((accum + dt) / fixedDt) (by omega) (by omega)]
  by_cases hgt : (accum + dt) / fixedDt > maxSub
  · simp only [hgt, ↓reduceDIte]; omega
  · simp only [hgt, ↓reduceDIte]; omega

theorem gp1_next_accum_bounded (accum dt fixedDt maxSub : Int)
    (ha : 0 ≤ accum) (ha2 : accum < fixedDt)
    (hd : 0 ≤ dt) (hd2 : dt ≤ 100000)
    (hf : 4167 ≤ fixedDt) (hf2 : fixedDt ≤ 33333)
    (hm : 1 ≤ maxSub) (hm2 : maxSub ≤ 4) :
    0 ≤ game_core_step_ag_next_accum_typed accum dt fixedDt maxSub ∧
    game_core_step_ag_next_accum_typed accum dt fixedDt maxSub < fixedDt := by
  have hsc := gp1_step_count_bounded accum dt fixedDt maxSub ha (by omega) hd hd2 hf hf2 hm hm2
  have hcond : (decide (accum < 0) || decide (dt < 0) || decide (fixedDt ≤ 0) || decide (maxSub ≤ 0)) = false := by
    simp [show ¬ (accum < 0) by omega, show ¬ (dt < 0) by omega,
          show ¬ (fixedDt ≤ 0) by omega, show ¬ (maxSub ≤ 0) by omega]
  have hs_le_q : game_core_step_ag_step_count_typed accum dt fixedDt maxSub ≤ (accum + dt) / fixedDt := by
    unfold game_core_step_ag_step_count_typed
    rw [wrap_id accum (by omega) (by omega), wrap_id dt (by omega) (by omega),
        wrap_id fixedDt (by omega) (by omega), wrap_id maxSub (by omega) (by omega),
        wrap_id 0 (by decide) (by decide), hcond]
    simp only [Bool.false_eq_true, ↓reduceDIte]
    rw [add_id accum dt (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    rw [div_id (accum + dt) fixedDt (by omega) (by omega) (by omega) (by omega)]
    have q0 : 0 ≤ (accum + dt) / fixedDt := Int.ediv_nonneg (by omega) (by omega)
    have q1 : (accum + dt) / fixedDt ≤ accum + dt := Int.ediv_le_self fixedDt (by omega)
    rw [wrap_id ((accum + dt) / fixedDt) (by omega) (by omega)]
    by_cases hgt : (accum + dt) / fixedDt > maxSub <;> simp only [hgt, ↓reduceDIte] <;> omega
  have hmul_le : game_core_step_ag_step_count_typed accum dt fixedDt maxSub * fixedDt ≤ accum + dt := by
    have h1 : ((accum + dt) / fixedDt) * fixedDt ≤ accum + dt := by
      have hrem : 0 ≤ (accum + dt) % fixedDt := Int.emod_nonneg (accum + dt) (by omega)
      have hdiv := Int.mul_ediv_add_emod (accum + dt) fixedDt
      have hcomm : fixedDt * ((accum + dt) / fixedDt) = ((accum + dt) / fixedDt) * fixedDt := Int.mul_comm _ _
      omega
    have h2 : game_core_step_ag_step_count_typed accum dt fixedDt maxSub * fixedDt ≤ ((accum + dt) / fixedDt) * fixedDt :=
      Int.mul_le_mul_of_nonneg_right hs_le_q (by omega)
    omega
  have hmul_nonneg : 0 ≤ game_core_step_ag_step_count_typed accum dt fixedDt maxSub * fixedDt :=
    Int.mul_nonneg hsc.1 (by omega)
  have hprod_hi : game_core_step_ag_step_count_typed accum dt fixedDt maxSub * fixedDt ≤ 4 * 33333 := by
    have h1 : game_core_step_ag_step_count_typed accum dt fixedDt maxSub * fixedDt ≤ maxSub * fixedDt :=
      Int.mul_le_mul_of_nonneg_right hsc.2 (by omega)
    have h2 : maxSub * fixedDt ≤ 4 * fixedDt := Int.mul_le_mul_of_nonneg_right hm2 (by omega)
    omega
  unfold game_core_step_ag_next_accum_typed
  rw [wrap_id accum (by omega) (by omega), wrap_id dt (by omega) (by omega),
      wrap_id fixedDt (by omega) (by omega), wrap_id maxSub (by omega) (by omega),
      wrap_id 0 (by decide) (by decide), hcond]
  simp only [Bool.false_eq_true, ↓reduceDIte]
  rw [add_id accum dt (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  rw [mul_id (game_core_step_ag_step_count_typed accum dt fixedDt maxSub) fixedDt
        (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  rw [sub_id (accum + dt) (game_core_step_ag_step_count_typed accum dt fixedDt maxSub * fixedDt)
        (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  rw [wrap_id (accum + dt - game_core_step_ag_step_count_typed accum dt fixedDt maxSub * fixedDt) (by omega) (by omega)]
  by_cases hge : accum + dt - game_core_step_ag_step_count_typed accum dt fixedDt maxSub * fixedDt ≥ fixedDt
  · simp only [hge, ↓reduceDIte]
    rw [sub_id fixedDt 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
    omega
  · simp only [hge, ↓reduceDIte]
    omega

theorem gp1_alpha_q16_bounds (accum fixedDt : Int)
    (ha : 0 ≤ accum) (ha2 : accum < fixedDt)
    (hf : 4167 ≤ fixedDt) (hf2 : fixedDt ≤ 33333) :
    0 ≤ game_core_step_ag_alpha_q16_typed accum fixedDt ∧
    game_core_step_ag_alpha_q16_typed accum fixedDt ≤ 65535 := by
  unfold game_core_step_ag_alpha_q16_typed
  rw [wrap_id accum (by omega) (by omega), wrap_id fixedDt (by omega) (by omega),
      wrap_id 0 (by decide) (by decide)]
  have hcond : (decide (accum < 0) || decide (fixedDt ≤ 0)) = false := by
    simp [show ¬ (accum < 0) by omega, show ¬ (fixedDt ≤ 0) by omega]
  rw [hcond]
  simp only [Bool.false_eq_true, ↓reduceDIte]
  rw [mul_id accum 65536 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
  rw [div_id (accum * 65536) fixedDt (by omega) (by omega) (by omega) (by omega)]
  have q0 : 0 ≤ (accum * 65536) / fixedDt := Int.ediv_nonneg (by omega) (by omega)
  have q1 : (accum * 65536) / fixedDt ≤ accum * 65536 := Int.ediv_le_self fixedDt (by omega)
  rw [wrap_id ((accum * 65536) / fixedDt) (by omega) (by omega), wrap_id 65535 (by decide) (by decide)]
  by_cases hgt : (accum * 65536) / fixedDt > 65535
  · simp only [hgt, ↓reduceDIte]; omega
  · simp only [hgt, ↓reduceDIte]; omega

theorem gp1_step_return_mode_switch_rejected (crem dt steps : Int)
    (hc : 1 ≤ crem) (hc2 : crem ≤ 4) :
    game_core_step_ag_step_return_code_typed crem 0 dt steps = -2 := by
  unfold game_core_step_ag_step_return_code_typed
  rw [wrap_id crem (by omega) (by omega), wrap_id 0 (by decide) (by decide)]
  have h1 : ¬ (crem < 0) := by omega
  have h2 : crem > 0 := by omega
  simp [h1, h2]

theorem gp1_u32_wrap_checkpoint :
    game_core_step_ag_u32_delta_typed 44 4294967280 = 60 ∧
    game_core_step_ag_checkpoint_due_p_typed 44 4294967280 60 = true := by
  decide

-- ===========================================================================
-- G-P2: AGIN v1 & AGDL v1 Binary Framing Bounds (agin_frame, agdl_frame)
-- ===========================================================================

theorem gp2_agin_expected_bytes_valid (tc : Int) (h0 : 0 ≤ tc) (h1 : tc ≤ 4) :
    64 ≤ game_agin_frame_agin_expected_bytes_typed tc ∧
    game_agin_frame_agin_expected_bytes_typed tc ≤ 128 ∧
    game_agin_frame_agin_expected_bytes_typed tc % 4 = 0 := by
  have hcases : tc = 0 ∨ tc = 1 ∨ tc = 2 ∨ tc = 3 ∨ tc = 4 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl <;> decide

theorem gp2_agin_continuation_drops_ended_and_cancelled (pf : Int)
    (h0 : 0 ≤ pf) (h1 : pf ≤ 7) (hdrop : pf % 4 = 2 ∨ pf % 4 = 3) :
    game_agin_frame_agin_continuation_phase_typed pf = -1 := by
  have hcases : pf = 2 ∨ pf = 3 ∨ pf = 6 ∨ pf = 7 := by omega
  rcases hcases with rfl | rfl | rfl | rfl <;> decide

theorem gp2_agin_continuation_rewrites_active_to_moved (pf : Int)
    (h0 : 0 ≤ pf) (h1 : pf ≤ 7) (hkeep : pf % 4 = 0 ∨ pf % 4 = 1) :
    game_agin_frame_agin_continuation_phase_typed pf = 1 := by
  have hcases : pf = 0 ∨ pf = 1 ∨ pf = 4 ∨ pf = 5 := by omega
  rcases hcases with rfl | rfl | rfl | rfl <;> decide

theorem gp2_agdl_fixed_op_bounds (op : Int)
    (hvalid : op = 1 ∨ op = 2 ∨ op = 3 ∨ op = 4 ∨ op = 5 ∨
              op = 7 ∨ op = 8 ∨ op = 9 ∨ op = 10 ∨ op = 11 ∨ op = 12) :
    8 ≤ game_agdl_frame_agdl_op_fixed_bytes_typed op ∧
    game_agdl_frame_agdl_op_fixed_bytes_typed op ≤ 36 ∧
    game_agdl_frame_agdl_op_fixed_bytes_typed op % 4 = 0 := by
  rcases hvalid with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide

theorem gp2_agdl_text_record_bounds (tlen : Int) (h0 : 0 ≤ tlen) (h1 : tlen ≤ 128) :
    24 ≤ game_agdl_frame_agdl_text_record_bytes_typed tlen ∧
    game_agdl_frame_agdl_text_record_bytes_typed tlen ≤ 152 ∧
    game_agdl_frame_agdl_text_record_bytes_typed tlen % 4 = 0 := by
  unfold game_agdl_frame_agdl_text_record_bytes_typed game_agdl_frame_agdl_align4_typed
  rw [wrap_id tlen (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 128 (by decide) (by decide)]
  have hcond : (decide (0 ≤ tlen) && decide (tlen ≤ 128)) = true := by
    simp [show 0 ≤ tlen by omega, show tlen ≤ 128 by omega]
  have hnotneg : ¬ (tlen < 0) := by omega
  simp only [hcond, ↓reduceDIte, hnotneg]
  rw [add_id tlen 3 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
  have hand : aFxAndInt (tlen + 3) 1073741820 = ((tlen + 3) / 4) * 4 := by
    unfold aFxAndInt
    simp only [aFxModVal]
    have hm1 : Int.emod (tlen + 3) 2305843009213693952 = tlen + 3 := Int.emod_eq_of_lt (by omega) (by omega)
    have hm2 : Int.emod 1073741820 2305843009213693952 = 1073741820 := by decide
    rw [hm1, hm2]
    have hnat : ((tlen + 3).toNat &&& (1073741820 : Int).toNat) = ((tlen + 3).toNat / 4) * 4 :=
      nat_and_align4_le131 (tlen + 3).toNat (by omega)
    rw [hnat]
    have heq : Int.ofNat (((tlen + 3).toNat / 4) * 4) = ((tlen + 3) / 4) * 4 := by
      change ((((tlen + 3).toNat / 4) * 4 : Nat) : Int) = ((tlen + 3) / 4) * 4
      omega
    rw [heq]
    exact wrap_id (((tlen + 3) / 4) * 4) (by omega) (by omega)
  rw [hand]
  rw [add_id 24 (((tlen + 3) / 4) * 4) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)]
  omega

theorem gp2_agdl_can_append_preserves_cap (cur cmds rec : Int)
    (hcur : 0 ≤ cur) (hcur2 : cur ≤ 131072)
    (hcmd : 0 ≤ cmds) (hcmd2 : cmds ≤ 4096)
    (hrec : 0 ≤ rec) (hrec2 : rec ≤ 1024)
    (hok : game_agdl_frame_agdl_can_append_p_typed cur cmds rec = true) :
    cur + rec ≤ 131072 ∧ cmds + 1 ≤ 4096 ∧ (cur + rec) % 4 = 0 := by
  unfold game_agdl_frame_agdl_can_append_p_typed game_agdl_frame_agdl_aligned4_p_typed at hok
  rw [wrap_id cur (by omega) (by omega), wrap_id cmds (by omega) (by omega),
      wrap_id rec (by omega) (by omega),
      wrap_id 40 (by decide) (by decide), wrap_id 131072 (by decide) (by decide),
      wrap_id 0 (by decide) (by decide), wrap_id 4096 (by decide) (by decide),
      wrap_id 8 (by decide) (by decide), wrap_id 152 (by decide) (by decide),
      and3_eq_mod4 cur hcur (by omega), and3_eq_mod4 rec hrec (by omega),
      add_id cur rec (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      wrap_id (cur % 4) (by omega) (by omega), wrap_id (rec % 4) (by omega) (by omega),
      wrap_id (cur + rec) (by omega) (by omega)] at hok
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
  repeat (split at hok <;> try exact absurd hok Bool.false_ne_true)
  simp only [decide_eq_true_eq] at hok
  omega

-- ===========================================================================
-- G-P3: AGMP v1 Fuel/Depth Termination & IEEE-754 Canonicalizer (agmp_guard)
-- ===========================================================================

theorem gp3_fuel_step_strict_descent (fuel w : Int)
    (hf : 0 ≤ fuel) (hf2 : fuel ≤ 250000) (hw : 1 ≤ w) (hw2 : w ≤ 250000)
    (hpos : 0 ≤ game_agmp_guard_agmp_fuel_step_typed fuel w) :
    0 < game_agmp_guard_agmp_fuel_step_typed fuel w ∧
    game_agmp_guard_agmp_fuel_step_typed fuel w < fuel := by
  unfold game_agmp_guard_agmp_fuel_step_typed at hpos ⊢
  rw [wrap_id fuel (by omega) (by omega), wrap_id w (by omega) (by omega),
      wrap_id 0 (by decide) (by decide), wrap_id 250000 (by decide) (by decide),
      sub_id fuel w (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      wrap_id (fuel - w) (by omega) (by omega)] at hpos ⊢
  have hbad : (decide (w ≤ 0) || decide (fuel < 0) || decide (fuel > 250000)) = false := by
    simp [show ¬ (w ≤ 0) by omega, show ¬ (fuel < 0) by omega, show ¬ (fuel > 250000) by omega]
  rw [hbad] at hpos ⊢
  simp only [Bool.false_eq_true, ↓reduceDIte] at hpos ⊢
  by_cases hle : fuel - w ≤ 0
  · simp only [hle, ↓reduceDIte] at hpos; omega
  · simp only [hle, ↓reduceDIte] at hpos ⊢; omega

theorem gp3_fuel_exhaustion_traps (fuel w : Int)
    (hf : 0 ≤ fuel) (hf2 : fuel ≤ 250000) (hw : 1 ≤ w) (hw2 : w ≤ 250000)
    (hex : fuel ≤ w) :
    game_agmp_guard_agmp_fuel_step_typed fuel w = -10 := by
  unfold game_agmp_guard_agmp_fuel_step_typed
  rw [wrap_id fuel (by omega) (by omega), wrap_id w (by omega) (by omega),
      wrap_id 0 (by decide) (by decide), wrap_id 250000 (by decide) (by decide),
      sub_id fuel w (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      wrap_id (fuel - w) (by omega) (by omega)]
  have hbad : (decide (w ≤ 0) || decide (fuel < 0) || decide (fuel > 250000)) = false := by
    simp [show ¬ (w ≤ 0) by omega, show ¬ (fuel < 0) by omega, show ¬ (fuel > 250000) by omega]
  have hle : fuel - w ≤ 0 := by omega
  simp [hbad, hle]

theorem gp3_depth_enter_fail_closed (depth : Int)
    (hd : 32 ≤ depth) (hd2 : depth ≤ 1000000) :
    game_agmp_guard_agmp_depth_enter_typed depth = -11 := by
  unfold game_agmp_guard_agmp_depth_enter_typed
  rw [wrap_id depth (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 32 (by decide) (by decide)]
  have hge : depth ≥ 32 := hd
  simp [hge]

theorem gp3_total_ops_ceiling (spent : Int) (h0 : 0 ≤ spent) (h1 : spent ≤ 250000) :
    game_agmp_guard_agmp_total_ops_bound_typed spent ≤ 250038 := by
  unfold game_agmp_guard_agmp_total_ops_bound_typed
  rw [wrap_id spent (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 250000 (by decide) (by decide)]
  have hbad : (decide (spent < 0) || decide (spent > 250000)) = false := by
    simp [show ¬ (spent < 0) by omega, show ¬ (spent > 250000) by omega]
  rw [hbad]
  simp only [Bool.false_eq_true, ↓reduceDIte]
  rw [add_id spent 14 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      add_id (spent + 14) 24 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
  omega

theorem gp3_canon_rejects_neg_zero_and_nonfinite :
    game_agmp_guard_agmp_sanitize_f64_unchanged_p_typed 2147483648 0 = false ∧
    game_agmp_guard_agmp_sanitize_f64_unchanged_p_typed 2146435072 0 = false ∧
    game_agmp_guard_agmp_sanitize_f64_unchanged_p_typed 4293918720 0 = false ∧
    game_agmp_guard_agmp_sanitize_f64_unchanged_p_typed 2146959360 0 = false ∧
    game_agmp_guard_agmp_f64_canon_hi_typed 2147483648 0 = 0 ∧
    game_agmp_guard_agmp_f64_canon_lo_typed 2147483648 0 = 0 ∧
    game_agmp_guard_agmp_sanitize_f64_unchanged_p_typed 0 0 = true := by
  decide

theorem gp3_canon_idempotent (hi lo : Int) :
    game_agmp_guard_agmp_sanitize_f64_unchanged_p_typed
      (game_agmp_guard_agmp_f64_canon_hi_typed hi lo)
      (game_agmp_guard_agmp_f64_canon_lo_typed hi lo) = true := by
  unfold game_agmp_guard_agmp_f64_canon_hi_typed game_agmp_guard_agmp_f64_canon_lo_typed
  by_cases h : game_agmp_guard_agmp_sanitize_f64_unchanged_p_typed hi lo = true
  · have h' : (if h1 : game_agmp_guard_agmp_f64_finite_p_typed hi = true then
                 if h2 : game_agmp_guard_agmp_u32_p_typed lo = true then
                   !game_agmp_guard_agmp_f64_neg_zero_p_typed hi lo
                 else false
               else false) = true := h
    simp only [h', ↓reduceDIte]
    exact h
  · have h' : (if h1 : game_agmp_guard_agmp_f64_finite_p_typed hi = true then
                 if h2 : game_agmp_guard_agmp_u32_p_typed lo = true then
                   !game_agmp_guard_agmp_f64_neg_zero_p_typed hi lo
                 else false
               else false) = false := by
      cases hc : game_agmp_guard_agmp_sanitize_f64_unchanged_p_typed hi lo
      · exact hc
      · exact absurd hc h
    simp only [h', Bool.false_eq_true, ↓reduceDIte]
    decide

-- ===========================================================================
-- G-P4: AGST v1 Snapshot Envelope Bounds & Round-Trip Framing (agst_frame)
-- ===========================================================================

theorem gp4_agst_expected_bytes_exact (hasAgov bodyLen : Int)
    (hflag : hasAgov = 0 ∨ hasAgov = 1)
    (hb0 : 0 ≤ bodyLen) (hb4 : bodyLen % 4 = 0)
    (hbcap : bodyLen ≤ 262144 - (game_agst_frame_agst_body_offset_typed hasAgov + 4)) :
    game_agst_frame_agst_expected_bytes_typed hasAgov bodyLen =
      game_agst_frame_agst_body_offset_typed hasAgov + bodyLen + 4 ∧
    game_agst_frame_agst_expected_bytes_typed hasAgov bodyLen ≤ 262144 ∧
    game_agst_frame_agst_expected_bytes_typed hasAgov bodyLen % 4 = 0 := by
  rcases hflag with rfl | rfl
  · have hoff : game_agst_frame_agst_body_offset_typed 0 = 68 := by decide
    rw [hoff] at hbcap ⊢
    unfold game_agst_frame_agst_expected_bytes_typed
    rw [hoff]
    dsimp only
    have h72 : aFxAddInt 68 4 = 72 := by decide
    have hlim : aFxSubInt 262144 72 = 262072 := by decide
    rw [h72, hlim, wrap_id 68 (by decide) (by decide), wrap_id 0 (by decide) (by decide),
        wrap_id bodyLen (by omega) (by omega), and3_eq_mod4 bodyLen hb0 (by omega),
        wrap_id (bodyLen % 4) (by omega) (by omega), wrap_id 262072 (by decide) (by decide)]
    have c1 : ¬ ((68 : Int) < 0) := by omega
    have c2 : (decide (bodyLen < 0) || !decide (bodyLen % 4 = 0)) = false := by
      simp [hb4, show ¬ (bodyLen < 0) by omega]
    have c3 : ¬ (bodyLen > 262072) := by omega
    simp only [c1, c2, c3, Bool.false_eq_true, ↓reduceDIte]
    rw [add_id 68 bodyLen (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        add_id (68 + bodyLen) 4 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
    omega
  · have hoff : game_agst_frame_agst_body_offset_typed 1 = 596 := by decide
    rw [hoff] at hbcap ⊢
    unfold game_agst_frame_agst_expected_bytes_typed
    rw [hoff]
    dsimp only
    have h600 : aFxAddInt 596 4 = 600 := by decide
    have hlim : aFxSubInt 262144 600 = 261544 := by decide
    rw [h600, hlim, wrap_id 596 (by decide) (by decide), wrap_id 0 (by decide) (by decide),
        wrap_id bodyLen (by omega) (by omega), and3_eq_mod4 bodyLen hb0 (by omega),
        wrap_id (bodyLen % 4) (by omega) (by omega), wrap_id 261544 (by decide) (by decide)]
    have c1 : ¬ ((596 : Int) < 0) := by omega
    have c2 : (decide (bodyLen < 0) || !decide (bodyLen % 4 = 0)) = false := by
      simp [hb4, show ¬ (bodyLen < 0) by omega]
    have c3 : ¬ (bodyLen > 261544) := by omega
    simp only [c1, c2, c3, Bool.false_eq_true, ↓reduceDIte]
    rw [add_id 596 bodyLen (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        add_id (596 + bodyLen) 4 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
    omega

theorem gp4_agst_oversize_returns_limit :
    game_agst_frame_agst_expected_bytes_typed 0 262076 = -4 ∧
    game_agst_frame_agst_expected_bytes_typed 1 261548 = -4 := by
  decide

theorem gp4_agst_saucer_breaker_sizes :
    game_agst_frame_agst_expected_bytes_typed 0 1128 = 1200 ∧
    game_agst_frame_agst_expected_bytes_typed 1 1128 = 1728 := by
  decide

theorem gp1_valid_dt_rejects_negative :
    game_core_step_ag_valid_dt_p_typed (-1) = false ∧
    game_core_step_ag_valid_dt_p_typed (-16667) = false ∧
    game_core_step_ag_valid_dt_p_typed 0 = true ∧
    game_core_step_ag_valid_dt_p_typed 16667 = true := by
  decide

theorem gp1_valid_fixed_dt_range :
    game_core_step_ag_valid_fixed_dt_p_typed 0 = false ∧
    game_core_step_ag_valid_fixed_dt_p_typed 4166 = false ∧
    game_core_step_ag_valid_fixed_dt_p_typed 8333 = true ∧
    game_core_step_ag_valid_fixed_dt_p_typed 16667 = true ∧
    game_core_step_ag_valid_fixed_dt_p_typed 33334 = false := by
  decide

theorem gp1_latch_edges_idempotent :
    game_core_step_ag_latch_edges_typed 5 5 = 5 ∧
    game_core_step_ag_latch_edges_typed 0 16 = 16 ∧
    game_core_step_ag_latch_edges_typed 16 1 = 17 := by
  decide

theorem gp2_agin_rejects_out_of_range_touches :
    game_agin_frame_agin_expected_bytes_typed (-1) = -2 ∧
    game_agin_frame_agin_expected_bytes_typed 5 = -2 ∧
    game_agin_frame_agin_expected_bytes_typed 64 = -2 := by
  decide

theorem gp2_agdl_rejects_invalid_opcodes :
    game_agdl_frame_agdl_op_fixed_bytes_typed 0 = -2 ∧
    game_agdl_frame_agdl_op_fixed_bytes_typed 6 = -2 ∧
    game_agdl_frame_agdl_op_fixed_bytes_typed 13 = -2 ∧
    game_agdl_frame_agdl_op_fixed_bytes_typed 99 = -2 := by
  decide

theorem gp3_fuel_zero_immediate_trap :
    game_agmp_guard_agmp_fuel_step_typed 0 1 = -10 ∧
    game_agmp_guard_agmp_fuel_step_typed 0 4 = -10 ∧
    game_agmp_guard_agmp_fuel_step_typed 1 2 = -10 := by
  decide

theorem gp4_agst_rejects_unaligned_body :
    game_agst_frame_agst_expected_bytes_typed 0 1 = -2 ∧
    game_agst_frame_agst_expected_bytes_typed 0 3 = -2 ∧
    game_agst_frame_agst_expected_bytes_typed 1 5 = -2 := by
  decide

theorem gp4_agst_kepler_dash_sizes :
    game_agst_frame_agst_expected_bytes_typed 0 468 = 540 ∧
    game_agst_frame_agst_expected_bytes_typed 1 468 = 1068 := by
  decide

theorem gp4_agst_titan_defense_sizes :
    game_agst_frame_agst_expected_bytes_typed 0 1960 = 2032 ∧
    game_agst_frame_agst_expected_bytes_typed 1 1960 = 2560 := by
  decide

-- ===========================================================================
-- G-P5: Deterministic Rollback Netcode & Ghost Replay Safety (lib/game/rollback.aln)
-- ===========================================================================

theorem gp5_rb_window_positive :
    game_rollback_rb_window_typed = 16 ∧ 0 < game_rollback_rb_window_typed := by
  decide

theorem gp5_rb_slot_negative_safe (tick : Int) (h0 : -1000000 ≤ tick) (h1 : tick < 0) :
    game_rollback_rb_slot_typed tick = 0 := by
  unfold game_rollback_rb_slot_typed
  rw [wrap_id tick (by omega) (by omega), wrap_id 0 (by decide) (by decide)]
  simp [h1]

theorem gp5_rb_slot_window_bijective (t1 t2 : Int)
    (h0 : 0 ≤ t1) (h1 : t1 < 16) (h2 : 0 ≤ t2) (h3 : t2 < 16)
    (heq : game_rollback_rb_slot_typed t1 = game_rollback_rb_slot_typed t2) :
    t1 = t2 := by
  have ht1 : t1 = 0 ∨ t1 = 1 ∨ t1 = 2 ∨ t1 = 3 ∨ t1 = 4 ∨ t1 = 5 ∨ t1 = 6 ∨ t1 = 7 ∨
             t1 = 8 ∨ t1 = 9 ∨ t1 = 10 ∨ t1 = 11 ∨ t1 = 12 ∨ t1 = 13 ∨ t1 = 14 ∨ t1 = 15 := by omega
  have ht2 : t2 = 0 ∨ t2 = 1 ∨ t2 = 2 ∨ t2 = 3 ∨ t2 = 4 ∨ t2 = 5 ∨ t2 = 6 ∨ t2 = 7 ∨
             t2 = 8 ∨ t2 = 9 ∨ t2 = 10 ∨ t2 = 11 ∨ t2 = 12 ∨ t2 = 13 ∨ t2 = 14 ∨ t2 = 15 := by omega
  rcases ht1 with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
                  rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
  rcases ht2 with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
                  rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
  first | rfl | (exfalso; revert heq; decide)

theorem gp5_rb_clamp_target_bounded (cur conf req : Int)
    (hc0 : 0 ≤ cur) (hc1 : cur ≤ 100000000)
    (hf0 : 0 ≤ conf) (hf1 : conf ≤ cur)
    (hr0 : -1000000 ≤ req) (hr1 : req ≤ 100000000) :
    conf ≤ game_rollback_rb_clamp_rollback_target_typed cur conf req ∧
    game_rollback_rb_clamp_rollback_target_typed cur conf req ≤ cur ∧
    cur - game_rollback_rb_clamp_rollback_target_typed cur conf req ≤ 16 := by
  unfold game_rollback_rb_clamp_rollback_target_typed
  dsimp only
  have wc := wrap_id cur (by omega) (by omega)
  have w16 := wrap_id 16 (by decide) (by decide)
  have wf := wrap_id conf (by omega) (by omega)
  have wr := wrap_id req (by omega) (by omega)
  have w0 := wrap_id 0 (by decide) (by decide)
  by_cases h16 : aFxWrap cur > aFxWrap 16
  · simp only [h16, ↓reduceDIte]
    have hgt : cur > 16 := by omega
    rw [sub_id cur 16 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
    have wm := wrap_id (cur - 16) (by omega) (by omega)
    split <;> split <;> split <;> (try split) <;> omega
  · simp only [h16, ↓reduceDIte]
    have hle : cur ≤ 16 := by omega
    split <;> split <;> split <;> (try split) <;> omega

theorem gp5_rb_next_confirmed_monotonic (cur conf ack : Int)
    (hc0 : 0 ≤ cur) (hc1 : cur ≤ 100000000)
    (hf0 : 0 ≤ conf) (hf1 : conf ≤ cur)
    (ha0 : -1000000 ≤ ack) (ha1 : ack ≤ 100000000) :
    conf ≤ game_rollback_rb_next_confirmed_typed cur conf ack ∧
    game_rollback_rb_next_confirmed_typed cur conf ack ≤ cur := by
  unfold game_rollback_rb_next_confirmed_typed
  dsimp only
  have wc := wrap_id cur (by omega) (by omega)
  have wf := wrap_id conf (by omega) (by omega)
  have wa := wrap_id ack (by omega) (by omega)
  by_cases h1 : aFxWrap ack > aFxWrap cur
  · simp only [h1, ↓reduceDIte]
    split <;> omega
  · simp only [h1, ↓reduceDIte]
    split <;> omega

theorem gp5_rb_no_mispredict_zero_resim (cur conf req : Int) :
    game_rollback_rb_resim_steps_typed cur conf req 0 = 0 := by
  unfold game_rollback_rb_resim_steps_typed
  simp

theorem gp5_rb_resim_steps_bounded (cur conf req : Int)
    (hc0 : 0 ≤ cur) (hc1 : cur ≤ 100000000)
    (hf0 : 0 ≤ conf) (hf1 : conf ≤ cur)
    (hr0 : -1000000 ≤ req) (hr1 : req ≤ 100000000) :
    0 ≤ game_rollback_rb_resim_steps_typed cur conf req 1 ∧
    game_rollback_rb_resim_steps_typed cur conf req 1 ≤ 16 := by
  have hb := gp5_rb_clamp_target_bounded cur conf req hc0 hc1 hf0 hf1 hr0 hr1
  unfold game_rollback_rb_resim_steps_typed
  have h10 : ¬ (aFxWrap 1 = aFxWrap 0) := by decide
  simp only [h10, ↓reduceDIte]
  have hlo : 0 ≤ game_rollback_rb_clamp_rollback_target_typed cur conf req := by omega
  have hhi : game_rollback_rb_clamp_rollback_target_typed cur conf req ≤ cur := hb.2.1
  have hdiff : cur - game_rollback_rb_clamp_rollback_target_typed cur conf req ≤ 16 := hb.2.2
  rw [wrap_id cur (by omega) (by omega),
      wrap_id (game_rollback_rb_clamp_rollback_target_typed cur conf req) (by omega) (by omega)]
  by_cases hgt : cur > game_rollback_rb_clamp_rollback_target_typed cur conf req
  · simp only [hgt, ↓reduceDIte]
    rw [sub_id cur (game_rollback_rb_clamp_rollback_target_typed cur conf req)
        (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    omega
  · simp only [hgt, ↓reduceDIte]; omega

theorem gp5_rb_mispredict_reflexive_false (k px : Int) :
    game_rollback_rb_mispredict_p_typed k k px px = false := by
  unfold game_rollback_rb_mispredict_p_typed
  simp

theorem gp5_rb_ghost_next_idx_bounded (idx total : Int)
    (ht0 : 0 ≤ total) (ht1 : total ≤ 100000)
    (hi0 : -1000 ≤ idx) (hi1 : idx ≤ 100000) :
    0 ≤ game_rollback_rb_ghost_next_idx_typed idx total ∧
    game_rollback_rb_ghost_next_idx_typed idx total ≤ total := by
  unfold game_rollback_rb_ghost_next_idx_typed
  rw [wrap_id total (by omega) (by omega), wrap_id idx (by omega) (by omega),
      wrap_id 0 (by decide) (by decide)]
  by_cases hle : total ≤ 0
  · simp only [hle, ↓reduceDIte]; omega
  · simp only [hle, ↓reduceDIte]
    by_cases hneg : idx < 0
    · simp only [hneg, ↓reduceDIte]; omega
    · simp only [hneg, ↓reduceDIte]
      by_cases hlt : idx < total
      · simp only [hlt, ↓reduceDIte]
        rw [add_id idx 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
        omega
      · simp only [hlt, ↓reduceDIte]; omega

theorem gp5_rb_valid_window_rejects_excess_horizon :
    game_rollback_rb_valid_window_p_typed 100 84 = true ∧
    game_rollback_rb_valid_window_p_typed 100 83 = false ∧
    game_rollback_rb_valid_window_p_typed 10 11 = false := by
  decide

-- ===========================================================================
-- G-P6: 3D Perspective Projection, Near-Plane & Budget Safety (lib/game/math3d_guard.aln)
-- ===========================================================================

theorem gp6_m3g_frustum_positive :
    0 < game_math3d_guard_m3g_near_mm_typed ∧
    game_math3d_guard_m3g_near_mm_typed < game_math3d_guard_m3g_far_mm_typed ∧
    game_math3d_guard_m3g_max_tris_typed = 1024 := by
  decide

theorem gp6_m3g_z_visible_positive_denom (z : Int)
    (hz0 : -10000000 ≤ z) (hz1 : z ≤ 10000000)
    (hvis : game_math3d_guard_m3g_z_visible_p_typed z = true) :
    500 ≤ z ∧ z ≤ 120000 := by
  unfold game_math3d_guard_m3g_z_visible_p_typed at hvis
  rw [wrap_id z (by omega) (by omega), wrap_id 500 (by decide) (by decide),
      wrap_id 120000 (by decide) (by decide)] at hvis
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hvis
  omega

theorem gp6_m3g_z_visible_rejects_behind_camera :
    game_math3d_guard_m3g_z_visible_p_typed (-5000) = false ∧
    game_math3d_guard_m3g_z_visible_p_typed 0 = false ∧
    game_math3d_guard_m3g_z_visible_p_typed 499 = false ∧
    game_math3d_guard_m3g_z_visible_p_typed 120001 = false := by
  decide

theorem gp6_m3g_clamp_focal_bounds (f : Int)
    (hf0 : -10000000 ≤ f) (hf1 : f ≤ 10000000) :
    120000 ≤ game_math3d_guard_m3g_clamp_focal_mm_typed f ∧
    game_math3d_guard_m3g_clamp_focal_mm_typed f ≤ 420000 := by
  unfold game_math3d_guard_m3g_clamp_focal_mm_typed
  rw [wrap_id f (by omega) (by omega), wrap_id 120000 (by decide) (by decide),
      wrap_id 420000 (by decide) (by decide)]
  by_cases h1 : f < 120000
  · simp only [h1, ↓reduceDIte]; omega
  · simp only [h1, ↓reduceDIte]
    by_cases h2 : f > 420000
    · simp only [h2, ↓reduceDIte]; omega
    · simp only [h2, ↓reduceDIte]; omega

theorem gp6_m3g_clamp_focal_idempotent (f : Int)
    (hf0 : 120000 ≤ f) (hf1 : f ≤ 420000) :
    game_math3d_guard_m3g_clamp_focal_mm_typed f = f := by
  unfold game_math3d_guard_m3g_clamp_focal_mm_typed
  rw [wrap_id f (by omega) (by omega), wrap_id 120000 (by decide) (by decide),
      wrap_id 420000 (by decide) (by decide)]
  have h1 : ¬ (f < 120000) := by omega
  have h2 : ¬ (f > 420000) := by omega
  simp only [h1, h2, ↓reduceDIte]

theorem gp6_m3g_clamp_screen_px_bounds (px dim : Int)
    (hp0 : -1000000 ≤ px) (hp1 : px ≤ 1000000)
    (hd0 : 1 ≤ dim) (hd1 : dim ≤ 8192) :
    -(2 * dim) ≤ game_math3d_guard_m3g_clamp_screen_px_typed px dim ∧
    game_math3d_guard_m3g_clamp_screen_px_typed px dim ≤ 3 * dim := by
  unfold game_math3d_guard_m3g_clamp_screen_px_typed
  rw [wrap_id dim (by omega) (by omega), wrap_id 0 (by decide) (by decide)]
  have hpos : ¬ (dim ≤ 0) := by omega
  simp only [hpos, ↓reduceDIte]
  rw [mul_id dim 2 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      sub_id 0 (dim * 2) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
      mul_id dim 3 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      wrap_id px (by omega) (by omega),
      wrap_id (0 - dim * 2) (by omega) (by omega),
      wrap_id (dim * 3) (by omega) (by omega)]
  by_cases h1 : px < 0 - dim * 2
  · simp only [h1, ↓reduceDIte]; omega
  · simp only [h1, ↓reduceDIte]
    by_cases h2 : px > dim * 3
    · simp only [h2, ↓reduceDIte]; omega
    · simp only [h2, ↓reduceDIte]; omega

theorem gp6_m3g_depth_ordered_implies_visible (zFar zNear : Int)
    (hf0 : -10000000 ≤ zFar) (hf1 : zFar ≤ 10000000)
    (hn0 : -10000000 ≤ zNear) (hn1 : zNear ≤ 10000000)
    (hord : game_math3d_guard_m3g_depth_ordered_p_typed zFar zNear = true) :
    game_math3d_guard_m3g_z_visible_p_typed zFar = true ∧
    game_math3d_guard_m3g_z_visible_p_typed zNear = true ∧
    zNear ≤ zFar := by
  unfold game_math3d_guard_m3g_depth_ordered_p_typed at hord
  unfold game_math3d_guard_m3g_z_visible_p_typed
  rw [wrap_id zFar (by omega) (by omega), wrap_id zNear (by omega) (by omega),
      wrap_id 500 (by decide) (by decide), wrap_id 120000 (by decide) (by decide)] at hord ⊢
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hord ⊢
  omega

theorem gp6_m3g_can_emit_tri_preserves_cap (cnt blen : Int)
    (hc0 : -10000 ≤ cnt) (hc1 : cnt ≤ 10000)
    (hb0 : -10000 ≤ blen) (hb1 : blen ≤ 200000)
    (hok : game_math3d_guard_m3g_can_emit_tri_p_typed cnt blen = true) :
    cnt + 1 ≤ 1024 ∧ blen + 32 ≤ 131072 := by
  unfold game_math3d_guard_m3g_can_emit_tri_p_typed at hok
  rw [wrap_id cnt (by omega) (by omega), wrap_id 0 (by decide) (by decide),
      wrap_id 1024 (by decide) (by decide), wrap_id blen (by omega) (by omega),
      wrap_id 40 (by decide) (by decide), wrap_id 131072 (by decide) (by decide),
      add_id blen 32 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      wrap_id (blen + 32) (by omega) (by omega)] at hok
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
  omega

theorem gp6_m3g_fog_q8_bounds (z : Int)
    (hz0 : -1000000 ≤ z) (hz1 : z ≤ 1000000) :
    0 ≤ game_math3d_guard_m3g_fog_q8_typed z ∧
    game_math3d_guard_m3g_fog_q8_typed z ≤ 255 := by
  unfold game_math3d_guard_m3g_fog_q8_typed
  rw [wrap_id z (by omega) (by omega), wrap_id 500 (by decide) (by decide),
      wrap_id 120000 (by decide) (by decide)]
  by_cases h1 : z ≤ 500
  · simp only [h1, ↓reduceDIte]; omega
  · simp only [h1, ↓reduceDIte]
    by_cases h2 : z ≥ 120000
    · simp only [h2, ↓reduceDIte]; omega
    · simp only [h2, ↓reduceDIte]
      have hsub := sub_id z 500 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
      have hmul := mul_id (z - 500) 255 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
      have hdiv := div_id ((z - 500) * 255) 119500 (by omega) (by omega) (by decide) (by decide)
      rw [hsub, hmul, hdiv]
      have hq0 : 0 ≤ (z - 500) * 255 / 119500 := by omega
      have hq1 : (z - 500) * 255 / 119500 ≤ 255 := by omega
      rw [wrap_id ((z - 500) * 255 / 119500) (by omega) (by omega),
          wrap_id 0 (by decide) (by decide), wrap_id 255 (by decide) (by decide)]
      have hn1 : ¬ ((z - 500) * 255 / 119500 < 0) := by omega
      have hn2 : ¬ ((z - 500) * 255 / 119500 > 255) := by omega
      simp only [hn1, hn2, ↓reduceDIte]
      omega

theorem gp6_m3g_clamp_shade_q8_bounds (s : Int)
    (hs0 : -100000 ≤ s) (hs1 : s ≤ 100000) :
    32 ≤ game_math3d_guard_m3g_clamp_shade_q8_typed s ∧
    game_math3d_guard_m3g_clamp_shade_q8_typed s ≤ 255 := by
  unfold game_math3d_guard_m3g_clamp_shade_q8_typed
  rw [wrap_id s (by omega) (by omega), wrap_id 32 (by decide) (by decide),
      wrap_id 255 (by decide) (by decide)]
  by_cases h1 : s < 32
  · simp only [h1, ↓reduceDIte]; omega
  · simp only [h1, ↓reduceDIte]
    by_cases h2 : s > 255
    · simp only [h2, ↓reduceDIte]; omega
    · simp only [h2, ↓reduceDIte]; omega

-- ===========================================================================
-- G-P7: Rollback P2P Packet Framing & DoS Horizon Safety (lib/game/net_frame_guard.aln)
-- ===========================================================================

theorem gp7_nf_limits_positive :
    game_net_frame_guard_nf_max_payload_typed = 16384 ∧
    game_net_frame_guard_nf_max_bundle_typed = 32 ∧
    game_net_frame_guard_nf_max_horizon_typed = 16 := by
  decide

theorem gp7_nf_payload_ok_bounds (n : Int) (hn0 : -1000000 ≤ n) (hn1 : n ≤ 1000000) :
    game_net_frame_guard_nf_payload_ok_p_typed n = true ↔ (0 < n ∧ n ≤ 16384) := by
  unfold game_net_frame_guard_nf_payload_ok_p_typed
  rw [wrap_id n (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 16384 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]

theorem gp7_nf_bundle_len_ok_bounds (n : Int) (hn0 : -1000000 ≤ n) (hn1 : n ≤ 1000000) :
    game_net_frame_guard_nf_bundle_len_ok_p_typed n = true ↔ (0 < n ∧ n ≤ 32) := by
  unfold game_net_frame_guard_nf_bundle_len_ok_p_typed
  rw [wrap_id n (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 32 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]

theorem gp7_nf_tick_in_horizon_rejects_future_dos (pt ct : Int)
    (hp0 : 0 ≤ pt) (hp1 : pt < 1152921504606846976)
    (hc0 : 0 ≤ ct) (hc1 : ct < 1152921504606846976) :
    game_net_frame_guard_nf_tick_in_horizon_p_typed pt ct = true ↔ pt ≤ ct + 16 := by
  unfold game_net_frame_guard_nf_tick_in_horizon_p_typed
  rw [wrap_id pt (by omega) hp1, wrap_id ct (by omega) hc1,
      wrap_id 0 (by decide) (by decide), wrap_id 16 (by decide) (by decide)]
  have hneg : (decide (pt < 0) || decide (ct < 0)) = false := by
    simp [show ¬ (pt < 0) by omega, show ¬ (ct < 0) by omega]
  rw [hneg]
  simp only [Bool.false_eq_true, ↓reduceDIte]
  by_cases hle : pt ≤ ct
  · simp only [hle, ↓reduceDIte, true_iff]; omega
  · simp only [hle, ↓reduceDIte]
    rw [sub_id pt ct (by omega) hp1 (by omega) hc1 (by omega) (by omega),
        wrap_id (pt - ct) (by omega) (by omega)]
    simp only [decide_eq_true_eq]
    constructor <;> intro <;> omega

theorem gp7_nf_clamp_latency_and_loss_bounds (t p : Int)
    (ht0 : -100000 ≤ t) (ht1 : t ≤ 100000) (hp0 : -100000 ≤ p) (hp1 : p ≤ 100000) :
    (0 ≤ game_net_frame_guard_nf_clamp_latency_ticks_typed t ∧
     game_net_frame_guard_nf_clamp_latency_ticks_typed t ≤ 16) ∧
    (0 ≤ game_net_frame_guard_nf_clamp_loss_pct_typed p ∧
     game_net_frame_guard_nf_clamp_loss_pct_typed p ≤ 50) := by
  unfold game_net_frame_guard_nf_clamp_latency_ticks_typed game_net_frame_guard_nf_clamp_loss_pct_typed
  rw [wrap_id t (by omega) (by omega), wrap_id p (by omega) (by omega),
      wrap_id 0 (by decide) (by decide), wrap_id 16 (by decide) (by decide), wrap_id 50 (by decide) (by decide)]
  constructor
  · by_cases h1 : t < 0
    · simp only [h1, ↓reduceDIte]; omega
    · simp only [h1, ↓reduceDIte]
      by_cases h2 : t > 16
      · simp only [h2, ↓reduceDIte]; omega
      · simp only [h2, ↓reduceDIte]; omega
  · by_cases h1 : p < 0
    · simp only [h1, ↓reduceDIte]; omega
    · simp only [h1, ↓reduceDIte]
      by_cases h2 : p > 50
      · simp only [h2, ↓reduceDIte]; omega
      · simp only [h2, ↓reduceDIte]; omega

-- ===========================================================================
-- G-P8: AudioWorklet audio_rt Synth64 Safety Guards (lib/game/audio_guard.aln)
-- ===========================================================================

theorem gp8_au_constants_exact :
    game_audio_guard_au_quantum_frames_typed = 128 ∧
    game_audio_guard_au_max_voices_typed = 64 ∧
    game_audio_guard_au_quantum_bytes_typed = 512 := by
  decide

theorem gp8_au_voice_valid_range (v : Int) (hv0 : -10000 ≤ v) (hv1 : v ≤ 10000) :
    game_audio_guard_au_voice_valid_p_typed v = true ↔ (0 ≤ v ∧ v < 64) := by
  unfold game_audio_guard_au_voice_valid_p_typed
  rw [wrap_id v (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 64 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]

theorem gp8_au_clamp_gain_bounds (g : Int) (hg0 : -100000 ≤ g) (hg1 : g ≤ 100000) :
    0 ≤ game_audio_guard_au_clamp_gain_milli_typed g ∧
    game_audio_guard_au_clamp_gain_milli_typed g ≤ 1000 := by
  unfold game_audio_guard_au_clamp_gain_milli_typed
  rw [wrap_id g (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 1000 (by decide) (by decide)]
  by_cases h1 : g < 0
  · simp only [h1, ↓reduceDIte]; omega
  · simp only [h1, ↓reduceDIte]
    by_cases h2 : g > 1000
    · simp only [h2, ↓reduceDIte]; omega
    · simp only [h2, ↓reduceDIte]; omega

theorem gp8_au_wasm_out_rejects_overflow (off mem : Int)
    (ho0 : 0 ≤ off) (ho1 : off < 1152921504606846976)
    (hm0 : 512 ≤ mem) (hm1 : mem < 1152921504606846976)
    (hov : off + 512 > mem) :
    game_audio_guard_au_wasm_out_valid_p_typed off mem = false := by
  unfold game_audio_guard_au_wasm_out_valid_p_typed
  rw [wrap_id off (by omega) ho1, wrap_id mem (by omega) hm1,
      wrap_id 0 (by decide) (by decide), wrap_id 512 (by decide) (by decide),
      sub_id mem 512 (by omega) hm1 (by decide) (by decide) (by omega) (by omega),
      wrap_id (mem - 512) (by omega) (by omega)]
  have hneg : (decide (off < 0) || decide (mem < 512)) = false := by
    simp [show ¬ (off < 0) by omega, show ¬ (mem < 512) by omega]
  rw [hneg]
  simp only [Bool.false_eq_true, ↓reduceDIte, Bool.and_eq_false_iff, decide_eq_false_iff_not]
  right
  omega

theorem gp8_au_clamp_bpm_bounds (bpm : Int) (hb0 : -100000 ≤ bpm) (hb1 : bpm ≤ 100000) :
    60 ≤ game_audio_guard_au_clamp_bpm_typed bpm ∧
    game_audio_guard_au_clamp_bpm_typed bpm ≤ 220 := by
  unfold game_audio_guard_au_clamp_bpm_typed
  rw [wrap_id bpm (by omega) (by omega), wrap_id 60 (by decide) (by decide), wrap_id 220 (by decide) (by decide)]
  by_cases h1 : bpm < 60
  · simp only [h1, ↓reduceDIte]; omega
  · simp only [h1, ↓reduceDIte]
    by_cases h2 : bpm > 220
    · simp only [h2, ↓reduceDIte]; omega
    · simp only [h2, ↓reduceDIte]; omega

-- ===========================================================================
-- G-P9: 6-DOF Camera, Boost Ring Frustum & 3D Particle Budget Guards
-- ===========================================================================

theorem gp9_cam3d_constants_positive :
    game_cam3d_guard_g9_max_bank_mrad_typed = 620 ∧
    game_cam3d_guard_g9_ring_near_mm_typed = 850 ∧
    game_cam3d_guard_g9_max_canyon_slices_typed = 16 := by
  decide

theorem gp9_clamp_bank_mrad_bounds (b : Int) (h0 : -100000 ≤ b) (h1 : b ≤ 100000) :
    -620 ≤ game_cam3d_guard_g9_clamp_bank_mrad_typed b ∧
    game_cam3d_guard_g9_clamp_bank_mrad_typed b ≤ 620 := by
  unfold game_cam3d_guard_g9_clamp_bank_mrad_typed
  rw [wrap_id b (by omega) (by omega), wrap_id (-620) (by decide) (by decide), wrap_id 620 (by decide) (by decide)]
  by_cases c1 : b < -620
  · simp only [c1, ↓reduceDIte]; omega
  · simp only [c1, ↓reduceDIte]
    by_cases c2 : b > 620
    · simp only [c2, ↓reduceDIte]; omega
    · simp only [c2, ↓reduceDIte]; omega

theorem gp9_clamp_boost_permille_bounds (b : Int) (h0 : -100000 ≤ b) (h1 : b ≤ 100000) :
    0 ≤ game_cam3d_guard_g9_clamp_boost_permille_typed b ∧
    game_cam3d_guard_g9_clamp_boost_permille_typed b ≤ 1000 := by
  unfold game_cam3d_guard_g9_clamp_boost_permille_typed
  rw [wrap_id b (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 1000 (by decide) (by decide)]
  by_cases c1 : b < 0
  · simp only [c1, ↓reduceDIte]; omega
  · simp only [c1, ↓reduceDIte]
    by_cases c2 : b > 1000
    · simp only [c2, ↓reduceDIte]; omega
    · simp only [c2, ↓reduceDIte]; omega

theorem gp9_clamp_combo_bounds (c : Int) (h0 : -100000 ≤ c) (h1 : c ≤ 100000) :
    1 ≤ game_cam3d_guard_g9_clamp_combo_typed c ∧
    game_cam3d_guard_g9_clamp_combo_typed c ≤ 12 := by
  unfold game_cam3d_guard_g9_clamp_combo_typed
  rw [wrap_id c (by omega) (by omega), wrap_id 1 (by decide) (by decide), wrap_id 12 (by decide) (by decide)]
  by_cases c1 : c < 1
  · simp only [c1, ↓reduceDIte]; omega
  · simp only [c1, ↓reduceDIte]
    by_cases c2 : c > 12
    · simp only [c2, ↓reduceDIte]; omega
    · simp only [c2, ↓reduceDIte]; omega

theorem gp9_ring_visible_positive_depth (z : Int) (h0 : -100000 ≤ z) (h1 : z ≤ 100000)
    (hv : game_cam3d_guard_g9_ring_visible_p_typed z = true) :
    850 ≤ z ∧ z ≤ 60000 := by
  unfold game_cam3d_guard_g9_ring_visible_p_typed at hv
  rw [wrap_id z (by omega) (by omega), wrap_id 850 (by decide) (by decide), wrap_id 60000 (by decide) (by decide)] at hv
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hv
  omega

theorem gp9_clamp_ring_rad_mm_bounds (r : Int) (h0 : -100000 ≤ r) (h1 : r ≤ 100000) :
    750 ≤ game_cam3d_guard_g9_clamp_ring_rad_mm_typed r ∧
    game_cam3d_guard_g9_clamp_ring_rad_mm_typed r ≤ 1800 := by
  unfold game_cam3d_guard_g9_clamp_ring_rad_mm_typed
  rw [wrap_id r (by omega) (by omega), wrap_id 750 (by decide) (by decide), wrap_id 1800 (by decide) (by decide)]
  by_cases c1 : r < 750
  · simp only [c1, ↓reduceDIte]; omega
  · simp only [c1, ↓reduceDIte]
    by_cases c2 : r > 1800
    · simp only [c2, ↓reduceDIte]; omega
    · simp only [c2, ↓reduceDIte]; omega

theorem gp9_clamp_canyon_slices_bounds (k : Int) (h0 : -100000 ≤ k) (h1 : k ≤ 100000) :
    0 ≤ game_cam3d_guard_g9_clamp_canyon_slices_typed k ∧
    game_cam3d_guard_g9_clamp_canyon_slices_typed k ≤ 16 := by
  unfold game_cam3d_guard_g9_clamp_canyon_slices_typed
  rw [wrap_id k (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 16 (by decide) (by decide)]
  by_cases c1 : k < 0
  · simp only [c1, ↓reduceDIte]; omega
  · simp only [c1, ↓reduceDIte]
    by_cases c2 : k > 16
    · simp only [c2, ↓reduceDIte]; omega
    · simp only [c2, ↓reduceDIte]; omega

theorem gp9_particle_budget_bounded (n : Int) (h0 : -100000 ≤ n) (h1 : n ≤ 100000)
    (hok : game_cam3d_guard_g9_particle_budget_ok_p_typed n = true) :
    0 ≤ n ∧ n ≤ 64 := by
  unfold game_cam3d_guard_g9_particle_budget_ok_p_typed at hok
  rw [wrap_id n (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 64 (by decide) (by decide)] at hok
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
  omega

-- ===========================================================================
-- G-P10: Cross-ISA Deterministic Replay & Rollback Ring Invariants
-- ===========================================================================

theorem gp10_lockstep_constants_exact :
    game_lockstep_guard_g10_ring_cap_typed = 16 ∧
    game_lockstep_guard_g10_max_replay_ticks_typed = 300 ∧
    game_lockstep_guard_g10_replay_wire_bytes_typed 300 = 3008 := by
  decide

theorem gp10_ring_slot_bounded (tk : Int) (h0 : -1000000 ≤ tk) (h1 : tk ≤ 1000000) :
    0 ≤ game_lockstep_guard_g10_ring_slot_typed tk ∧
    game_lockstep_guard_g10_ring_slot_typed tk < 16 := by
  unfold game_lockstep_guard_g10_ring_slot_typed
  rw [wrap_id tk (by omega) (by omega), wrap_id 0 (by decide) (by decide)]
  by_cases c1 : tk < 0
  · simp only [c1, ↓reduceDIte]; decide
  · simp only [c1, ↓reduceDIte]
    have hmod : aFxModInt tk 16 = tk % 16 := by
      unfold aFxModInt
      rw [wrap_id tk (by omega) (by omega), wrap_id 16 (by decide) (by decide)]
      dsimp only
      have hne : ((16 : Int) == 0) = false := by decide
      rw [hne]
      simp only [Bool.false_eq_true, ↓reduceIte]
      have hf : tk.fmod 16 = tk % 16 := by
        cases tk with
        | ofNat m =>
          cases m with
          | zero => decide
          | succ k =>
            change Int.fmod (Int.ofNat (k + 1)) (Int.ofNat 16) = Int.ofNat (k + 1) % Int.ofNat 16
            simp [Int.fmod]
        | negSucc m => omega
      rw [hf]
      exact wrap_id (tk % 16) (by omega) (by omega)
    rw [hmod]
    omega

theorem gp10_replay_len_valid_caps_wire_bytes (n bytes : Int)
    (hn0 : -10000 ≤ n) (hn1 : n ≤ 10000) (hb0 : -100000 ≤ bytes) (hb1 : bytes ≤ 100000)
    (hv : game_lockstep_guard_g10_replay_len_valid_p_typed n bytes = true) :
    0 ≤ n ∧ n ≤ 300 ∧ bytes ≤ 3008 := by
  unfold game_lockstep_guard_g10_replay_len_valid_p_typed game_lockstep_guard_g10_replay_wire_bytes_typed at hv
  rw [wrap_id n (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 300 (by decide) (by decide),
      wrap_id bytes (by omega) (by omega),
      mul_id n 10 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      add_id 8 (n * 10) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
      wrap_id (8 + n * 10) (by omega) (by omega)] at hv
  by_cases c1 : n ≥ 0
  · simp only [c1, ↓reduceDIte] at hv
    by_cases c2 : n ≤ 300
    · simp only [c2, ↓reduceDIte, decide_eq_true_eq] at hv
      omega
    · simp only [c2, ↓reduceDIte, Bool.false_eq_true] at hv
  · simp only [c1, ↓reduceDIte, Bool.false_eq_true] at hv

theorem gp10_clamp_dt_us_bounds (dt : Int) (h0 : -1000000 ≤ dt) (h1 : dt ≤ 1000000) :
    1000 ≤ game_lockstep_guard_g10_clamp_dt_us_typed dt ∧
    game_lockstep_guard_g10_clamp_dt_us_typed dt ≤ 50000 := by
  unfold game_lockstep_guard_g10_clamp_dt_us_typed
  rw [wrap_id dt (by omega) (by omega), wrap_id 1000 (by decide) (by decide), wrap_id 50000 (by decide) (by decide)]
  by_cases c1 : dt < 1000
  · simp only [c1, ↓reduceDIte]; omega
  · simp only [c1, ↓reduceDIte]
    by_cases c2 : dt > 50000
    · simp only [c2, ↓reduceDIte]; omega
    · simp only [c2, ↓reduceDIte]; omega

theorem gp10_norm_seed_nonzero (s : Int) (h0 : -1000000 ≤ s) (h1 : s ≤ 1000000) :
    game_lockstep_guard_g10_norm_seed_typed s ≠ 0 := by
  unfold game_lockstep_guard_g10_norm_seed_typed
  rw [wrap_id s (by omega) (by omega), wrap_id 0 (by decide) (by decide)]
  by_cases c1 : s = 0
  · simp only [c1, ↓reduceDIte]; decide
  · simp only [c1, ↓reduceDIte]; exact c1

theorem gp10_rollback_window_valid_bounds (conf cur : Int)
    (hc0 : -1000000 ≤ conf) (hc1 : conf ≤ 1000000) (hu0 : -1000000 ≤ cur) (hu1 : cur ≤ 1000000)
    (hv : game_lockstep_guard_g10_rollback_window_valid_p_typed conf cur = true) :
    0 ≤ conf ∧ conf ≤ cur ∧ cur - conf ≤ 16 := by
  unfold game_lockstep_guard_g10_rollback_window_valid_p_typed at hv
  rw [wrap_id conf (by omega) (by omega), wrap_id cur (by omega) (by omega),
      wrap_id 0 (by decide) (by decide), wrap_id 16 (by decide) (by decide),
      sub_id cur conf (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      wrap_id (cur - conf) (by omega) (by omega)] at hv
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hv
  omega

theorem gp10_pacer_window_clamp_bounds (w : Int) (h0 : -100000 ≤ w) (h1 : w ≤ 100000) :
    16 ≤ game_lockstep_guard_g10_pacer_window_clamp_typed w ∧
    game_lockstep_guard_g10_pacer_window_clamp_typed w ≤ 240 := by
  unfold game_lockstep_guard_g10_pacer_window_clamp_typed
  rw [wrap_id w (by omega) (by omega), wrap_id 16 (by decide) (by decide), wrap_id 240 (by decide) (by decide)]
  by_cases c1 : w < 16
  · simp only [c1, ↓reduceDIte]; omega
  · simp only [c1, ↓reduceDIte]
    by_cases c2 : w > 240
    · simp only [c2, ↓reduceDIte]; omega
    · simp only [c2, ↓reduceDIte]; omega

-- ===========================================================================
-- G-P11: AGMP v2 Reactive Conditionals, Telemetry Aliases & Desugaring Bounds
-- ===========================================================================

theorem gp11_agmp2_constants_exact :
    game_agmp_v2_guard_g11_max_tel_alias_typed = 6 ∧
    game_agmp_v2_guard_g11_max_cond_depth_typed = 28 ∧
    game_agmp_v2_guard_g11_max_ast_nodes_typed = 512 := by
  decide

theorem gp11_tel_alias_valid_bounds (idx : Int) (h0 : -1000 ≤ idx) (h1 : idx ≤ 1000) :
    game_agmp_v2_guard_g11_tel_alias_valid_p_typed idx = true → 0 ≤ idx ∧ idx ≤ 6 := by
  unfold game_agmp_v2_guard_g11_tel_alias_valid_p_typed
  rw [wrap_id idx (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 6 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  intro h; omega

theorem gp11_cond_depth_ok_bounds (d : Int) (h0 : -1000 ≤ d) (h1 : d ≤ 1000) :
    game_agmp_v2_guard_g11_cond_depth_ok_p_typed d = true → 0 ≤ d ∧ d ≤ 28 := by
  unfold game_agmp_v2_guard_g11_cond_depth_ok_p_typed
  rw [wrap_id d (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 28 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  intro h; omega

theorem gp11_branch_fuel_strict_descent (fuel cost : Int)
    (hf0 : -1000000 ≤ fuel) (hf1 : fuel ≤ 1000000)
    (hc0 : -1000000 ≤ cost) (hc1 : cost ≤ 1000000) :
    game_agmp_v2_guard_g11_branch_fuel_ok_p_typed fuel cost = true →
    0 < cost ∧ cost < fuel ∧ fuel ≤ 250000 := by
  unfold game_agmp_v2_guard_g11_branch_fuel_ok_p_typed
  rw [wrap_id fuel (by omega) (by omega), wrap_id cost (by omega) (by omega),
      wrap_id 0 (by decide) (by decide), wrap_id 250000 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  intro h; omega

theorem gp11_lerp_node_cost_bounded (na nb nt : Int)
    (ha0 : 1 ≤ na) (ha1 : na ≤ 128)
    (hb0 : 1 ≤ nb) (hb1 : nb ≤ 128)
    (ht0 : 1 ≤ nt) (ht1 : nt ≤ 128) :
    14 ≤ game_agmp_v2_guard_g11_lerp_node_cost_typed na nb nt ∧
    game_agmp_v2_guard_g11_lerp_node_cost_typed na nb nt ≤ 395 := by
  unfold game_agmp_v2_guard_g11_lerp_node_cost_typed
  rw [wrap_id na (by omega) (by omega), wrap_id nb (by omega) (by omega), wrap_id nt (by omega) (by omega),
      wrap_id 1 (by decide) (by decide), wrap_id 128 (by decide) (by decide)]
  simp only [Bool.or_eq_true, decide_eq_true_eq]
  have hnot : ¬ (((((na < 1 ∨ nb < 1) ∨ nt < 1) ∨ na > 128) ∨ nb > 128) ∨ nt > 128) := by omega
  simp only [hnot, ↓reduceDIte]
  rw [add_id nb nt (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id na (nb + nt) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id 11 (na + (nb + nt)) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)]
  omega

theorem gp11_pulse_node_cost_bounded (nf nlo nhi : Int)
    (hf0 : 1 ≤ nf) (hf1 : nf ≤ 128)
    (hl0 : 1 ≤ nlo) (hl1 : nlo ≤ 128)
    (hh0 : 1 ≤ nhi) (hh1 : nhi ≤ 128) :
    16 ≤ game_agmp_v2_guard_g11_pulse_node_cost_typed nf nlo nhi ∧
    game_agmp_v2_guard_g11_pulse_node_cost_typed nf nlo nhi ≤ 397 := by
  unfold game_agmp_v2_guard_g11_pulse_node_cost_typed
  rw [wrap_id nf (by omega) (by omega), wrap_id nlo (by omega) (by omega), wrap_id nhi (by omega) (by omega),
      wrap_id 1 (by decide) (by decide), wrap_id 128 (by decide) (by decide)]
  simp only [Bool.or_eq_true, decide_eq_true_eq]
  have hnot : ¬ (((((nf < 1 ∨ nlo < 1) ∨ nhi < 1) ∨ nf > 128) ∨ nlo > 128) ∨ nhi > 128) := by omega
  simp only [hnot, ↓reduceDIte]
  rw [add_id nlo nhi (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id nf (nlo + nhi) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id 13 (nf + (nlo + nhi)) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)]
  omega

theorem gp11_clamp_node_budget_bounds (n : Int) (h0 : -100000 ≤ n) (h1 : n ≤ 100000) :
    1 ≤ game_agmp_v2_guard_g11_clamp_node_budget_typed n ∧
    game_agmp_v2_guard_g11_clamp_node_budget_typed n ≤ 512 := by
  unfold game_agmp_v2_guard_g11_clamp_node_budget_typed
  rw [wrap_id n (by omega) (by omega), wrap_id 1 (by decide) (by decide), wrap_id 512 (by decide) (by decide)]
  by_cases c1 : n < 1
  · simp only [c1, ↓reduceDIte]; omega
  · simp only [c1, ↓reduceDIte]
    by_cases c2 : n > 512
    · simp only [c2, ↓reduceDIte]; omega
    · simp only [c2, ↓reduceDIte]; omega

theorem gp11_reactive_gen_next_positive (gen : Int) (h0 : -1000 ≤ gen) (h1 : gen ≤ 2000000000) :
    1 ≤ game_agmp_v2_guard_g11_reactive_gen_next_typed gen ∧
    game_agmp_v2_guard_g11_reactive_gen_next_typed gen ≤ 1000000000 := by
  unfold game_agmp_v2_guard_g11_reactive_gen_next_typed
  rw [wrap_id gen (by omega) (by omega), wrap_id 0 (by decide) (by decide),
      wrap_id 1000000000 (by decide) (by decide)]
  by_cases c : gen < 0 ∨ gen ≥ 1000000000
  · simp only [Bool.or_eq_true, decide_eq_true_eq, c, ↓reduceDIte]; omega
  · simp only [Bool.or_eq_true, decide_eq_true_eq, c, ↓reduceDIte]
    rw [add_id gen 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
    omega

-- ===========================================================================
-- G-P12: WebGL2 Hardware Z-Buffer, Point-Light & Void Sentinel 3D Guards
-- ===========================================================================

theorem gp12_depth3d_constants_exact :
    game_depth3d_guard_g12_z16_min_typed = 1 ∧
    game_depth3d_guard_g12_z16_max_typed = 65535 ∧
    game_depth3d_guard_g12_max_bolts_typed = 28 ∧
    game_depth3d_guard_g12_shield_count_typed = 4 := by
  decide

theorem gp12_clamp_z16_bounds (z : Int) (h0 : -1000000 ≤ z) (h1 : z ≤ 1000000) :
    1 ≤ game_depth3d_guard_g12_clamp_z16_typed z ∧
    game_depth3d_guard_g12_clamp_z16_typed z ≤ 65535 := by
  unfold game_depth3d_guard_g12_clamp_z16_typed
  rw [wrap_id z (by omega) (by omega), wrap_id 1 (by decide) (by decide), wrap_id 65535 (by decide) (by decide)]
  by_cases c1 : z < 1
  · simp only [c1, ↓reduceDIte]; omega
  · simp only [c1, ↓reduceDIte]
    by_cases c2 : z > 65535
    · simp only [c2, ↓reduceDIte]; omega
    · simp only [c2, ↓reduceDIte]; omega

theorem gp12_depth_ordered_strict (zn zf : Int)
    (h0 : -100000 ≤ zn) (h1 : zn ≤ 100000) (h2 : -100000 ≤ zf) (h3 : zf ≤ 100000) :
    game_depth3d_guard_g12_depth_ordered_p_typed zn zf = true →
    1 ≤ zn ∧ zn < zf ∧ zf ≤ 65535 := by
  unfold game_depth3d_guard_g12_depth_ordered_p_typed
  rw [wrap_id zn (by omega) (by omega), wrap_id zf (by omega) (by omega),
      wrap_id 1 (by decide) (by decide), wrap_id 65535 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  intro h; omega

theorem gp12_light_radius_ok_strict (r vw : Int)
    (h0 : -10000 ≤ r) (h1 : r ≤ 10000) (h2 : -10000 ≤ vw) (h3 : vw ≤ 10000) :
    game_depth3d_guard_g12_light_radius_ok_p_typed r vw = true →
    0 < r ∧ 2 * r < vw ∧ 240 ≤ vw ∧ vw ≤ 4096 := by
  unfold game_depth3d_guard_g12_light_radius_ok_p_typed
  rw [wrap_id r (by omega) (by omega), wrap_id vw (by omega) (by omega),
      wrap_id 0 (by decide) (by decide),
      wrap_id 240 (by decide) (by decide), wrap_id 4096 (by decide) (by decide),
      mul_id r 2 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      wrap_id (r * 2) (by omega) (by omega)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  intro h; omega

theorem gp12_clamp_shield_hp_bounds (hp : Int) (h0 : -10000 ≤ hp) (h1 : hp ≤ 10000) :
    0 ≤ game_depth3d_guard_g12_clamp_shield_hp_typed hp ∧
    game_depth3d_guard_g12_clamp_shield_hp_typed hp ≤ 64 := by
  unfold game_depth3d_guard_g12_clamp_shield_hp_typed
  rw [wrap_id hp (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 64 (by decide) (by decide)]
  by_cases c1 : hp < 0
  · simp only [c1, ↓reduceDIte]; omega
  · simp only [c1, ↓reduceDIte]
    by_cases c2 : hp > 64
    · simp only [c2, ↓reduceDIte]; omega
    · simp only [c2, ↓reduceDIte]; omega

theorem gp12_boss_max_hp_bounds (tier : Int) (h0 : -1000 ≤ tier) (h1 : tier ≤ 1000) :
    56 ≤ game_depth3d_guard_g12_boss_max_hp_typed tier ∧
    game_depth3d_guard_g12_boss_max_hp_typed tier ≤ 1640 := by
  unfold game_depth3d_guard_g12_boss_max_hp_typed
  rw [wrap_id tier (by omega) (by omega), wrap_id 1 (by decide) (by decide),
      wrap_id 100 (by decide) (by decide)]
  by_cases c1 : tier < 1
  · simp only [c1, ↓reduceDIte]
    rw [mul_id 1 16 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide),
        add_id 40 (1 * 16) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)]
    omega
  · simp only [c1, ↓reduceDIte]
    by_cases c2 : tier > 100
    · simp only [c2, ↓reduceDIte]
      rw [mul_id 100 16 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide),
          add_id 40 (100 * 16) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)]
      omega
    · simp only [c2, ↓reduceDIte]
      rw [mul_id tier 16 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
          add_id 40 (tier * 16) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)]
      omega

theorem gp12_clamp_bolt_count_and_pwa_bounds (n : Int) (h0 : -10000 ≤ n) (h1 : n ≤ 10000) :
    0 ≤ game_depth3d_guard_g12_clamp_bolt_count_typed n ∧
    game_depth3d_guard_g12_clamp_bolt_count_typed n ≤ 28 ∧
    (game_depth3d_guard_g12_pwa_cache_entries_ok_p_typed n = true → 1 ≤ n ∧ n ≤ 128) := by
  unfold game_depth3d_guard_g12_clamp_bolt_count_typed game_depth3d_guard_g12_pwa_cache_entries_ok_p_typed
  rw [wrap_id n (by omega) (by omega), wrap_id 0 (by decide) (by decide),
      wrap_id 28 (by decide) (by decide), wrap_id 1 (by decide) (by decide),
      wrap_id 128 (by decide) (by decide)]
  refine ⟨?_, ?_, ?_⟩
  · by_cases c1 : n < 0
    · simp only [c1, ↓reduceDIte]; omega
    · simp only [c1, ↓reduceDIte]
      by_cases c2 : n > 28
      · simp only [c2, ↓reduceDIte]; omega
      · simp only [c2, ↓reduceDIte]; omega
  · by_cases c1 : n < 0
    · simp only [c1, ↓reduceDIte]; omega
    · simp only [c1, ↓reduceDIte]
      by_cases c2 : n > 28
      · simp only [c2, ↓reduceDIte]; omega
      · simp only [c2, ↓reduceDIte]; omega
  · simp only [Bool.and_eq_true, decide_eq_true_eq]
    intro h; omega

-- ===========================================================================
-- G-P13: Native Metal / GLES3 Z-Buffer, Audio & Gamepad Guards (lib/game/metal_depth_guard.aln)
-- ===========================================================================

theorem gp13_depth32_u16_valid_iff (z : Int) (h0 : -100000 ≤ z) (h1 : z ≤ 100000) :
    game_metal_depth_guard_g13_depth32_u16_valid_typed z = 1 ↔ (1 ≤ z ∧ z ≤ 65535) := by
  unfold game_metal_depth_guard_g13_depth32_u16_valid_typed
  rw [wrap_id z (by omega) (by omega), wrap_id 1 (by decide) (by decide), wrap_id 65535 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp13_metal_vert_cap_bounds (t : Int) (h0 : -100000 ≤ t) (h1 : t ≤ 100000) :
    0 ≤ game_metal_depth_guard_g13_metal_vert_cap_typed t ∧
    game_metal_depth_guard_g13_metal_vert_cap_typed t ≤ 49152 := by
  unfold game_metal_depth_guard_g13_metal_vert_cap_typed
  rw [wrap_id t (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 16384 (by decide) (by decide)]
  by_cases c1 : t < 0
  · simp only [c1, ↓reduceDIte]; omega
  · simp only [c1, ↓reduceDIte]
    by_cases c2 : t > 16384
    · simp only [c2, ↓reduceDIte]; omega
    · simp only [c2, ↓reduceDIte]
      rw [mul_id t 3 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
      omega

theorem gp13_audio_pcm_frames_bounds (f : Int) (h0 : -100000 ≤ f) (h1 : f ≤ 100000) :
    64 ≤ game_metal_depth_guard_g13_audio_pcm_frames_typed f ∧
    game_metal_depth_guard_g13_audio_pcm_frames_typed f ≤ 16384 := by
  unfold game_metal_depth_guard_g13_audio_pcm_frames_typed
  rw [wrap_id f (by omega) (by omega), wrap_id 64 (by decide) (by decide), wrap_id 16384 (by decide) (by decide)]
  by_cases c1 : f < 64
  · simp only [c1, ↓reduceDIte]; omega
  · simp only [c1, ↓reduceDIte]
    by_cases c2 : f > 16384
    · simp only [c2, ↓reduceDIte]; omega
    · simp only [c2, ↓reduceDIte]; omega

theorem gp13_audio_sr_clamp_bounds (sr : Int) (h0 : -1000000 ≤ sr) (h1 : sr ≤ 1000000) :
    8000 ≤ game_metal_depth_guard_g13_audio_sr_clamp_typed sr ∧
    game_metal_depth_guard_g13_audio_sr_clamp_typed sr ≤ 96000 := by
  unfold game_metal_depth_guard_g13_audio_sr_clamp_typed
  rw [wrap_id sr (by omega) (by omega), wrap_id 8000 (by decide) (by decide), wrap_id 96000 (by decide) (by decide)]
  by_cases c1 : sr < 8000
  · simp only [c1, ↓reduceDIte]; omega
  · simp only [c1, ↓reduceDIte]
    by_cases c2 : sr > 96000
    · simp only [c2, ↓reduceDIte]; omega
    · simp only [c2, ↓reduceDIte]; omega

theorem gp13_sfx_freq_hz_audible_bounds (id : Int) (h0 : 1 ≤ id) (h1 : id ≤ 32) :
    315 ≤ game_metal_depth_guard_g13_sfx_freq_hz_typed id ∧
    game_metal_depth_guard_g13_sfx_freq_hz_typed id ≤ 3260 := by
  unfold game_metal_depth_guard_g13_sfx_freq_hz_typed
  rw [wrap_id id (by omega) (by omega), wrap_id 1 (by decide) (by decide), wrap_id 32 (by decide) (by decide)]
  simp only [Bool.or_eq_true, decide_eq_true_eq]
  have hnot : ¬ (id < 1 ∨ id > 32) := by omega
  simp only [hnot, ↓reduceDIte]
  rw [mul_id id 95 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      add_id 220 (id * 95) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)]
  omega

theorem gp13_game_slot_mod_bounds (seed : Int) (h0 : -1000000 ≤ seed) (h1 : seed ≤ 2147483647) :
    0 ≤ game_metal_depth_guard_g13_game_slot_mod_typed seed ∧
    game_metal_depth_guard_g13_game_slot_mod_typed seed ≤ 2 := by
  unfold game_metal_depth_guard_g13_game_slot_mod_typed
  rw [wrap_id seed (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 2147483647 (by decide) (by decide)]
  simp only [Bool.or_eq_true, decide_eq_true_eq]
  by_cases c : seed < 0 ∨ seed > 2147483647
  · simp only [c, ↓reduceDIte]; omega
  · simp only [c, ↓reduceDIte]
    unfold aFxModInt
    rw [wrap_id seed (by omega) (by omega), wrap_id 3 (by decide) (by decide)]
    simp only [show ((3 : Int) == 0) = false by decide, Bool.false_eq_true, ↓reduceIte]
    have hge : 0 ≤ seed := by omega
    have hm0 : 0 ≤ seed.fmod 3 := Int.fmod_nonneg_of_pos seed (by decide)
    have hm1 : seed.fmod 3 < 3 := Int.fmod_lt_of_pos seed (by decide)
    rw [wrap_id (seed.fmod 3) (by omega) (by omega)]
    omega

theorem gp13_gles3_dl_bounds_iff (n : Int) (h0 : -1000000 ≤ n) (h1 : n ≤ 1000000) :
    game_metal_depth_guard_g13_gles3_dl_bounds_typed n = 1 ↔ (40 ≤ n ∧ n ≤ 524288) := by
  unfold game_metal_depth_guard_g13_gles3_dl_bounds_typed
  rw [wrap_id n (by omega) (by omega), wrap_id 40 (by decide) (by decide), wrap_id 524288 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp13_gamepad_mask_bounds (m : Int) (h0 : -100000 ≤ m) (h1 : m ≤ 100000) :
    0 ≤ game_metal_depth_guard_g13_gamepad_mask_valid_typed m ∧
    game_metal_depth_guard_g13_gamepad_mask_valid_typed m ≤ 31 := by
  unfold game_metal_depth_guard_g13_gamepad_mask_valid_typed
  rw [wrap_id m (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 31 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

-- ===========================================================================
-- G-P14: Multi-Game Signed AGMP1 Remote & PWA Guards (lib/game/remote_agmp_guard.aln)
-- ===========================================================================

theorem gp14_remote_game_id_valid_iff (idx : Int) (h0 : -1000 ≤ idx) (h1 : idx ≤ 1000) :
    game_remote_agmp_guard_g14_remote_game_id_valid_typed idx = 1 ↔ (0 ≤ idx ∧ idx ≤ 6) := by
  unfold game_remote_agmp_guard_g14_remote_game_id_valid_typed
  rw [wrap_id idx (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 6 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp14_remote_seq_monotonic_rejects_replay (prev next : Int)
    (hp0 : 0 ≤ prev) (hp1 : prev ≤ 1000000000)
    (hn0 : -1000000000 ≤ next) (hn1 : next ≤ 2000000000) :
    game_remote_agmp_guard_g14_remote_seq_monotonic_typed prev next = 1 ↔ (prev < next ∧ next ≤ prev + 1024) := by
  unfold game_remote_agmp_guard_g14_remote_seq_monotonic_typed
  rw [wrap_id prev (by omega) (by omega), wrap_id next (by omega) (by omega),
      wrap_id 0 (by decide) (by decide), wrap_id 1000000000 (by decide) (by decide)]
  simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  have hnot : ¬ (prev < 0 ∨ prev > 1000000000) := by omega
  simp only [hnot, ↓reduceDIte]
  rw [add_id prev 1024 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      wrap_id (prev + 1024) (by omega) (by omega)]
  split <;> omega

theorem gp14_remote_sig_len_exact (n : Int) (h0 : -1000 ≤ n) (h1 : n ≤ 1000) :
    game_remote_agmp_guard_g14_remote_sig_len_typed n = 1 ↔ n = 64 := by
  unfold game_remote_agmp_guard_g14_remote_sig_len_typed
  rw [wrap_id n (by omega) (by omega), wrap_id 64 (by decide) (by decide)]
  split <;> omega

theorem gp14_remote_payload_cap_iff (n : Int) (h0 : -100000 ≤ n) (h1 : n ≤ 100000) :
    game_remote_agmp_guard_g14_remote_payload_cap_typed n = 1 ↔ (1 ≤ n ∧ n ≤ 4096) := by
  unfold game_remote_agmp_guard_g14_remote_payload_cap_typed
  rw [wrap_id n (by omega) (by omega), wrap_id 1 (by decide) (by decide), wrap_id 4096 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp14_remote_session_match_iff (lsid rsid : Int)
    (hl0 : -1000000 ≤ lsid) (hl1 : lsid ≤ 1000000)
    (hr0 : -1000000 ≤ rsid) (hr1 : rsid ≤ 1000000) :
    game_remote_agmp_guard_g14_remote_session_match_typed lsid rsid = 1 ↔ (0 < lsid ∧ lsid = rsid) := by
  unfold game_remote_agmp_guard_g14_remote_session_match_typed
  rw [wrap_id lsid (by omega) (by omega), wrap_id rsid (by omega) (by omega), wrap_id 0 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp14_pwa_icon_size_valid_bounds (px : Int) (h0 : -10000 ≤ px) (h1 : px ≤ 10000) :
    game_remote_agmp_guard_g14_pwa_icon_size_valid_typed px = 1 → (180 ≤ px ∧ px ≤ 512) := by
  unfold game_remote_agmp_guard_g14_pwa_icon_size_valid_typed
  rw [wrap_id px (by omega) (by omega), wrap_id 180 (by decide) (by decide),
      wrap_id 192 (by decide) (by decide), wrap_id 512 (by decide) (by decide)]
  simp only [Bool.or_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp14_bloom_reduced_pct_bounds (r : Int) (h0 : -100 ≤ r) (h1 : r ≤ 100) :
    45 ≤ game_remote_agmp_guard_g14_bloom_reduced_pct_typed r ∧
    game_remote_agmp_guard_g14_bloom_reduced_pct_typed r ≤ 100 := by
  unfold game_remote_agmp_guard_g14_bloom_reduced_pct_typed
  rw [wrap_id r (by omega) (by omega), wrap_id 1 (by decide) (by decide)]
  split <;> omega

-- ===========================================================================
-- G-P15: Studio Timeline Scrubber, Telemetry & GIF Guards (lib/game/studio_replay_guard.aln)
-- ===========================================================================

theorem gp15_snap_ring_cap_ok_iff (n : Int) (h0 : -1000 ≤ n) (h1 : n ≤ 1000) :
    game_studio_replay_guard_g15_snap_ring_cap_ok_typed n = 1 ↔ (1 ≤ n ∧ n ≤ 30) := by
  unfold game_studio_replay_guard_g15_snap_ring_cap_ok_typed
  rw [wrap_id n (by omega) (by omega), wrap_id 1 (by decide) (by decide), wrap_id 30 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp15_scrub_idx_clamp_bounds (idx n : Int)
    (hi0 : -10000 ≤ idx) (hi1 : idx ≤ 10000) (hn0 : 1 ≤ n) (hn1 : n ≤ 1000) :
    0 ≤ game_studio_replay_guard_g15_scrub_idx_clamp_typed idx n ∧
    game_studio_replay_guard_g15_scrub_idx_clamp_typed idx n < n := by
  unfold game_studio_replay_guard_g15_scrub_idx_clamp_typed
  rw [wrap_id idx (by omega) (by omega), wrap_id n (by omega) (by omega), wrap_id 0 (by decide) (by decide)]
  have hpos : ¬ (n ≤ 0) := by omega
  simp only [hpos, ↓reduceDIte]
  by_cases c1 : idx < 0
  · simp only [c1, ↓reduceDIte]; omega
  · simp only [c1, ↓reduceDIte]
    by_cases c2 : idx ≥ n
    · simp only [c2, ↓reduceDIte]
      rw [sub_id n 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
      omega
    · simp only [c2, ↓reduceDIte]; omega

theorem gp15_replay_log_cap_ok_iff (n : Int) (h0 : -10000 ≤ n) (h1 : n ≤ 10000) :
    game_studio_replay_guard_g15_replay_log_cap_ok_typed n = 1 ↔ (0 ≤ n ∧ n ≤ 300) := by
  unfold game_studio_replay_guard_g15_replay_log_cap_ok_typed
  rw [wrap_id n (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 300 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp15_tel_slot_valid_iff (slot : Int) (h0 : -1000 ≤ slot) (h1 : slot ≤ 1000) :
    game_studio_replay_guard_g15_tel_slot_valid_typed slot = 1 ↔ (0 ≤ slot ∧ slot ≤ 7) := by
  unfold game_studio_replay_guard_g15_tel_slot_valid_typed
  rw [wrap_id slot (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 7 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp15_snap_stride_ok_iff (s : Int) (h0 : -1000 ≤ s) (h1 : s ≤ 1000) :
    game_studio_replay_guard_g15_snap_stride_ok_typed s = 1 ↔ (5 ≤ s ∧ s ≤ 60) := by
  unfold game_studio_replay_guard_g15_snap_stride_ok_typed
  rw [wrap_id s (by omega) (by omega), wrap_id 5 (by decide) (by decide), wrap_id 60 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp15_gif_size_ok_iff (b : Int) (h0 : -10000000 ≤ b) (h1 : b ≤ 10000000) :
    game_studio_replay_guard_g15_gif_size_ok_typed b = 1 ↔ (1 ≤ b ∧ b ≤ 1572864) := by
  unfold game_studio_replay_guard_g15_gif_size_ok_typed
  rw [wrap_id b (by omega) (by omega), wrap_id 1 (by decide) (by decide), wrap_id 1572864 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp15_alpha_q16_valid_iff (a : Int) (h0 : -100000 ≤ a) (h1 : a ≤ 100000) :
    game_studio_replay_guard_g15_alpha_q16_valid_typed a = 1 ↔ (0 ≤ a ∧ a ≤ 65535) := by
  unfold game_studio_replay_guard_g15_alpha_q16_valid_typed
  rw [wrap_id a (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 65535 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp15_studio_epoch_inc_positive (e : Int) (h0 : 0 ≤ e) (h1 : e < 1000000000) :
    e < game_studio_replay_guard_g15_studio_epoch_inc_typed e ∧
    game_studio_replay_guard_g15_studio_epoch_inc_typed e ≤ 1000000000 := by
  unfold game_studio_replay_guard_g15_studio_epoch_inc_typed
  rw [wrap_id e (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 1000000000 (by decide) (by decide)]
  simp only [Bool.or_eq_true, decide_eq_true_eq]
  have hnot : ¬ (e < 0 ∨ e ≥ 1000000000) := by omega
  simp only [hnot, ↓reduceDIte]
  rw [add_id e 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
  omega

-- ===========================================================================
-- G-P16: Wasm32 b32/tiv32 Hoist & Differential Oracle Guards (lib/game/wasm_iv32_guard.aln)
-- ===========================================================================

theorem gp16_b32_slot_limit_bounds (k : Int) (h0 : -1000 ≤ k) (h1 : k ≤ 1000) :
    0 ≤ game_wasm_iv32_guard_g16_b32_slot_limit_typed k ∧
    game_wasm_iv32_guard_g16_b32_slot_limit_typed k ≤ 2 := by
  unfold game_wasm_iv32_guard_g16_b32_slot_limit_typed
  rw [wrap_id k (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 2 (by decide) (by decide)]
  by_cases c1 : k < 0
  · simp only [c1, ↓reduceDIte]; omega
  · simp only [c1, ↓reduceDIte]
    by_cases c2 : k > 2
    · simp only [c2, ↓reduceDIte]; omega
    · simp only [c2, ↓reduceDIte]; omega

theorem gp16_iv32_byte_offset_safe_no_i32_overflow (idx : Int) (h0 : 0 ≤ idx) (h1 : idx ≤ 268435455) :
    0 ≤ game_wasm_iv32_guard_g16_iv32_byte_offset_safe_typed idx ∧
    game_wasm_iv32_guard_g16_iv32_byte_offset_safe_typed idx ≤ 2147483640 := by
  unfold game_wasm_iv32_guard_g16_iv32_byte_offset_safe_typed
  rw [wrap_id idx (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 268435455 (by decide) (by decide)]
  simp only [Bool.or_eq_true, decide_eq_true_eq]
  have hnot : ¬ (idx < 0 ∨ idx > 268435455) := by omega
  simp only [hnot, ↓reduceDIte]
  rw [mul_id idx 8 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
  omega

theorem gp16_stride_pow2_ok_bounds (s : Int) (h0 : -100 ≤ s) (h1 : s ≤ 100) :
    game_wasm_iv32_guard_g16_stride_pow2_ok_typed s = 1 → (1 ≤ s ∧ s ≤ 8) := by
  unfold game_wasm_iv32_guard_g16_stride_pow2_ok_typed
  rw [wrap_id s (by omega) (by omega), wrap_id 1 (by decide) (by decide),
      wrap_id 2 (by decide) (by decide), wrap_id 4 (by decide) (by decide), wrap_id 8 (by decide) (by decide)]
  simp only [Bool.or_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp16_moff_inline_ok_iff (k : Int) (h0 : -100000 ≤ k) (h1 : k ≤ 100000) :
    game_wasm_iv32_guard_g16_moff_inline_ok_typed k = 1 ↔ (0 ≤ k ∧ k ≤ 4096) := by
  unfold game_wasm_iv32_guard_g16_moff_inline_ok_typed
  rw [wrap_id k (by omega) (by omega), wrap_id 0 (by decide) (by decide), wrap_id 4096 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp16_tlim8_guard_page_bounds (addr : Int) (h0 : 4096 ≤ addr) (h1 : addr ≤ 1073741824) :
    0 ≤ game_wasm_iv32_guard_g16_tlim8_guard_page_typed addr ∧
    game_wasm_iv32_guard_g16_tlim8_guard_page_typed addr ≤ 1073737728 := by
  unfold game_wasm_iv32_guard_g16_tlim8_guard_page_typed
  rw [wrap_id addr (by omega) (by omega), wrap_id 4096 (by decide) (by decide), wrap_id 1073741824 (by decide) (by decide)]
  simp only [Bool.or_eq_true, decide_eq_true_eq]
  have hnot : ¬ (addr < 4096 ∨ addr > 1073741824) := by omega
  simp only [hnot, ↓reduceDIte]
  rw [sub_id addr 4096 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
  omega

theorem gp16_diff_cases_valid_iff (n : Int) (h0 : -100000 ≤ n) (h1 : n ≤ 100000) :
    game_wasm_iv32_guard_g16_diff_cases_valid_typed n = 1 ↔ (1000 ≤ n ∧ n ≤ 20000) := by
  unfold game_wasm_iv32_guard_g16_diff_cases_valid_typed
  rw [wrap_id n (by omega) (by omega), wrap_id 1000 (by decide) (by decide), wrap_id 20000 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp16_diff_ulp_zero_iff (m : Int) (h0 : -1000 ≤ m) (h1 : m ≤ 1000) :
    game_wasm_iv32_guard_g16_diff_ulp_zero_typed m = 1 ↔ m = 0 := by
  unfold game_wasm_iv32_guard_g16_diff_ulp_zero_typed
  rw [wrap_id m (by omega) (by omega), wrap_id 0 (by decide) (by decide)]
  split <;> omega

-- ===========================================================================
-- G-P17: Wasm32 nogc Frame-Elision & Compact BFS Grid Guards (lib/game/wasm_frame_elision_guard.aln)
-- ===========================================================================

theorem gp17_frame_elide_ok_iff (k s r nat eh nogc : Int)
    (hk0 : -1000 ≤ k) (hk1 : k ≤ 1000) (hs0 : -1000 ≤ s) (hs1 : s ≤ 1000)
    (hr0 : -1000 ≤ r) (hr1 : r ≤ 1000) (hn0 : -1000 ≤ nat) (hn1 : nat ≤ 1000)
    (he0 : -1000 ≤ eh) (he1 : eh ≤ 1000) (hg0 : -1000 ≤ nogc) (hg1 : nogc ≤ 1000) :
    game_wasm_frame_elision_guard_g17_frame_elide_ok_p_typed k s r nat eh nogc = 1 ↔
      (k = 0 ∧ s = 0 ∧ r = 0 ∧ nat = 0 ∧ eh = 0 ∧ nogc = 1) := by
  unfold game_wasm_frame_elision_guard_g17_frame_elide_ok_p_typed
  rw [wrap_id k (by omega) (by omega), wrap_id s (by omega) (by omega),
      wrap_id r (by omega) (by omega), wrap_id nat (by omega) (by omega),
      wrap_id eh (by omega) (by omega), wrap_id nogc (by omega) (by omega),
      wrap_id 0 (by decide) (by decide), wrap_id 1 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp17_bfs_grid_valid_bounds (w h clen : Int)
    (hw0 : 0 ≤ w) (hw1 : w ≤ 1000) (hh0 : 0 ≤ h) (hh1 : h ≤ 1000)
    (hc0 : -100000 ≤ clen) (hc1 : clen ≤ 100000) :
    game_wasm_frame_elision_guard_g17_bfs_grid_valid_p_typed w h clen = 1 →
      (w > 0 ∧ h > 0 ∧ w * h ≤ 4096 ∧ clen ≥ w * h) := by
  unfold game_wasm_frame_elision_guard_g17_bfs_grid_valid_p_typed
  have hwh0 : 0 ≤ w * h := Int.mul_nonneg hw0 hh0
  have hwh1 : w * h ≤ 1000000 := by
    calc w * h ≤ 1000 * h := Int.mul_le_mul_of_nonneg_right hw1 hh0
      _ ≤ 1000 * 1000 := Int.mul_le_mul_of_nonneg_left hh1 (by decide)
      _ = 1000000 := by decide
  have hmul : aFxMulInt w h = w * h := by
    unfold aFxMulInt
    rw [wrap_id w (by omega) (by omega), wrap_id h (by omega) (by omega)]
    exact wrap_id (w * h) (by omega) (by omega)
  rw [hmul, wrap_id w (by omega) (by omega), wrap_id h (by omega) (by omega),
      wrap_id clen (by omega) (by omega), wrap_id (w * h) (by omega) (by omega),
      wrap_id 0 (by decide) (by decide), wrap_id 4096 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp17_bfs_idx_in_range (w h x y : Int)
    (hw0 : -1000 ≤ w) (hw1 : w ≤ 1000) (hh0 : -1000 ≤ h) (hh1 : h ≤ 1000)
    (hx0 : -1000 ≤ x) (hx1 : x ≤ 1000) (hy0 : -1000 ≤ y) (hy1 : y ≤ 1000) :
    game_wasm_frame_elision_guard_g17_bfs_idx_ok_p_typed w h x y = 1 →
      (0 ≤ y * w + x ∧ y * w + x < w * h) := by
  unfold game_wasm_frame_elision_guard_g17_bfs_idx_ok_p_typed
  rw [wrap_id w (by omega) (by omega), wrap_id h (by omega) (by omega),
      wrap_id x (by omega) (by omega), wrap_id y (by omega) (by omega),
      wrap_id 0 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split
  · rename_i hok
    intro _
    rcases hok with ⟨⟨⟨⟨⟨hwpos, _⟩, hxge⟩, hxlt⟩, hyge⟩, hylt⟩
    have hyw : 0 ≤ y * w := Int.mul_nonneg (by omega) (by omega)
    have hstep : (y + 1) * w ≤ h * w := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
    have hdist : (y + 1) * w = y * w + w := by rw [Int.add_mul, Int.one_mul]
    have hcomm : h * w = w * h := Int.mul_comm h w
    omega
  · intro h0; omega

theorem gp17_bfs_step_cardinal_unit (dx dy : Int)
    (hx0 : -100 ≤ dx) (hx1 : dx ≤ 100) (hy0 : -100 ≤ dy) (hy1 : dy ≤ 100) :
    game_wasm_frame_elision_guard_g17_bfs_step_cardinal_p_typed dx dy = 1 →
      ((dx = 0 ∧ (dy = 1 ∨ dy = -1)) ∨ (dy = 0 ∧ (dx = 1 ∨ dx = -1))) := by
  unfold game_wasm_frame_elision_guard_g17_bfs_step_cardinal_p_typed
  dsimp only
  rw [wrap_id dx (by omega) (by omega), wrap_id dy (by omega) (by omega),
      wrap_id 0 (by decide) (by decide), wrap_id 1 (by decide) (by decide)]
  by_cases hdx : dx < 0 <;> by_cases hdy : dy < 0 <;> simp only [hdx, hdy, ↓reduceDIte]
  · rw [sub_id 0 dx (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        sub_id 0 dy (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        add_id (0 - dx) (0 - dy) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        wrap_id (0 - dx + (0 - dy)) (by omega) (by omega)]
    split <;> omega
  · rw [sub_id 0 dx (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        add_id (0 - dx) dy (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        wrap_id (0 - dx + dy) (by omega) (by omega)]
    split <;> omega
  · rw [sub_id 0 dy (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        add_id dx (0 - dy) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        wrap_id (dx + (0 - dy)) (by omega) (by omega)]
    split <;> omega
  · rw [add_id dx dy (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        wrap_id (dx + dy) (by omega) (by omega)]
    split <;> omega

theorem gp17_wasm_size_ok_iff (gz : Int) (h0 : -1000000 ≤ gz) (h1 : gz ≤ 1000000) :
    game_wasm_frame_elision_guard_g17_wasm_size_ok_p_typed gz = 1 ↔ (1024 ≤ gz ∧ gz ≤ 65536) := by
  unfold game_wasm_frame_elision_guard_g17_wasm_size_ok_p_typed
  rw [wrap_id gz (by omega) (by omega), wrap_id 1024 (by decide) (by decide), wrap_id 65536 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

-- ===========================================================================
-- G-P18: Android JNI Bridge Sizing & AudioTrack PCM Guards (lib/game/android_jni_guard.aln)
-- ===========================================================================

theorem gp18_jni_agin_and_agov_bounds (ni no : Int)
    (hi0 : -10000 ≤ ni) (hi1 : ni ≤ 10000) (ho0 : -10000 ≤ no) (ho1 : no ≤ 10000) :
    (game_android_jni_guard_g18_jni_agin_ok_p_typed ni = 1 ↔ (64 ≤ ni ∧ ni ≤ 128)) ∧
    (game_android_jni_guard_g18_jni_agov_ok_p_typed no = 1 ↔ (no = 0 ∨ (16 ≤ no ∧ no ≤ 2320))) := by
  unfold game_android_jni_guard_g18_jni_agin_ok_p_typed game_android_jni_guard_g18_jni_agov_ok_p_typed
  rw [wrap_id ni (by omega) (by omega), wrap_id no (by omega) (by omega),
      wrap_id 0 (by decide) (by decide), wrap_id 16 (by decide) (by decide),
      wrap_id 64 (by decide) (by decide), wrap_id 128 (by decide) (by decide),
      wrap_id 2320 (by decide) (by decide)]
  simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
  constructor <;> split <;> omega

theorem gp18_jni_agdl_retry_ok_iff (need : Int) (h0 : -1000000 ≤ need) (h1 : need ≤ 1000000) :
    game_android_jni_guard_g18_jni_agdl_retry_ok_p_typed need = 1 ↔ (40 ≤ need ∧ need ≤ 524288) := by
  unfold game_android_jni_guard_g18_jni_agdl_retry_ok_p_typed
  rw [wrap_id need (by omega) (by omega), wrap_id 40 (by decide) (by decide), wrap_id 524288 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp18_jni_pcm_len_ok_iff (n : Int) (h0 : -100000 ≤ n) (h1 : n ≤ 100000) :
    game_android_jni_guard_g18_jni_pcm_len_ok_p_typed n = 1 ↔ (64 ≤ n ∧ n ≤ 16384) := by
  unfold game_android_jni_guard_g18_jni_pcm_len_ok_p_typed
  rw [wrap_id n (by omega) (by omega), wrap_id 64 (by decide) (by decide), wrap_id 16384 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp18_jni_sfx_clamp_bounds (id : Int) (h0 : -10000 ≤ id) (h1 : id ≤ 10000) :
    0 ≤ game_android_jni_guard_g18_jni_sfx_clamp_typed id ∧
    game_android_jni_guard_g18_jni_sfx_clamp_typed id ≤ 32 := by
  unfold game_android_jni_guard_g18_jni_sfx_clamp_typed
  rw [wrap_id id (by omega) (by omega), wrap_id 1 (by decide) (by decide), wrap_id 32 (by decide) (by decide)]
  by_cases hlt : id < 1
  · simp only [hlt, ↓reduceDIte]; omega
  · simp only [hlt, ↓reduceDIte]
    by_cases hgt : id > 32
    · simp only [hgt, ↓reduceDIte]; omega
    · simp only [hgt, ↓reduceDIte]; omega

theorem gp18_jni_sr_clamp_bounds (sr : Int) (h0 : -1000000 ≤ sr) (h1 : sr ≤ 1000000) :
    8000 ≤ game_android_jni_guard_g18_jni_sr_clamp_typed sr ∧
    game_android_jni_guard_g18_jni_sr_clamp_typed sr ≤ 96000 := by
  unfold game_android_jni_guard_g18_jni_sr_clamp_typed
  rw [wrap_id sr (by omega) (by omega), wrap_id 8000 (by decide) (by decide), wrap_id 96000 (by decide) (by decide)]
  by_cases hlt : sr < 8000
  · simp only [hlt, ↓reduceDIte]; omega
  · simp only [hlt, ↓reduceDIte]
    by_cases hgt : sr > 96000
    · simp only [hgt, ↓reduceDIte]; omega
    · simp only [hgt, ↓reduceDIte]; omega

-- ===========================================================================
-- G-P19: Standalone Extracted Guard-Kernel Spec for Wasm32 SIMD128 f64x2 Pre-Loop
-- (models u32 no-wrap, tlim, lane-pair, and bitmask-exit invariants; not a direct
-- extraction of the Stage-0 compiler backend pass in src/xa_be_wasm_r5_leaf.aln)
-- ===========================================================================

theorem gp19_u32_no_wrap_bounds (iv endb : Int)
    (hi0 : -1000000 ≤ iv) (hi1 : iv ≤ 3000000000)
    (he0 : -1000000 ≤ endb) (he1 : endb ≤ 3000000000) :
    game_wasm_f64x2_guard_g19_u32_no_wrap_p_typed iv endb = 1 →
      (0 ≤ iv ∧ iv + 16 ≤ 2147483648 ∧ 0 ≤ endb ∧ endb ≤ 2147483632) := by
  unfold game_wasm_f64x2_guard_g19_u32_no_wrap_p_typed
  rw [wrap_id iv (by omega) (by omega), wrap_id endb (by omega) (by omega),
      wrap_id 0 (by decide) (by decide), wrap_id 2147483632 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp19_tlim_safe_no_underflow (tiv endb : Int)
    (hi0 : -1000000 ≤ tiv) (hi1 : tiv ≤ 3000000000)
    (he0 : -1000000 ≤ endb) (he1 : endb ≤ 3000000000) :
    game_wasm_f64x2_guard_g19_tlim_safe_p_typed tiv endb = 1 →
      (0 ≤ tiv ∧ 0 ≤ endb - 16 ∧ tiv ≤ endb - 16) := by
  unfold game_wasm_f64x2_guard_g19_tlim_safe_p_typed
  have hadd : aFxAddInt tiv 16 = tiv + 16 := by
    unfold aFxAddInt
    rw [wrap_id tiv (by omega) (by omega), wrap_id 16 (by decide) (by decide)]
    exact wrap_id (tiv + 16) (by omega) (by omega)
  rw [hadd, wrap_id tiv (by omega) (by omega), wrap_id endb (by omega) (by omega),
      wrap_id (tiv + 16) (by omega) (by omega),
      wrap_id 0 (by decide) (by decide), wrap_id 2147483632 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

private theorem fmod_nonneg_eq_emod (x d : Int) (hx : 0 ≤ x) (hd : 0 < d) :
    x.fmod d = x % d := by
  cases x with
  | ofNat m =>
    cases d with
    | ofNat k =>
      cases m with
      | zero => simp [Int.fmod]
      | succ m' =>
        change Int.fmod (Int.ofNat (m' + 1)) (Int.ofNat k) = Int.ofNat (m' + 1) % Int.ofNat k
        simp [Int.fmod]
    | negSucc _ => omega
  | negSucc _ => omega

theorem gp19_bitmask_hit_offset_exact (tiv m : Int)
    (ht0 : 0 ≤ tiv) (ht1 : tiv ≤ 2147483616) (hm0 : 1 ≤ m) (hm1 : m ≤ 3) :
    let hit := game_wasm_f64x2_guard_g19_bitmask_hit_offset_typed tiv m
    (m = 1 → hit = tiv) ∧ (m = 3 → hit = tiv) ∧ (m = 2 → hit = tiv + 8) ∧
    (tiv ≤ hit ∧ hit < tiv + 16) := by
  dsimp only
  unfold game_wasm_f64x2_guard_g19_bitmask_hit_offset_typed
  have hadd : aFxAddInt tiv 8 = tiv + 8 := by
    unfold aFxAddInt
    rw [wrap_id tiv (by omega) (by omega), wrap_id 8 (by decide) (by decide)]
    exact wrap_id (tiv + 8) (by omega) (by omega)
  have hmod : aFxModInt m 2 = m % 2 := by
    unfold aFxModInt
    rw [wrap_id m (by omega) (by omega), wrap_id 2 (by decide) (by decide)]
    simp only [show ((2 : Int) == 0) = false by decide, Bool.false_eq_true, ↓reduceIte]
    rw [fmod_nonneg_eq_emod m 2 (by omega) (by decide)]
    exact wrap_id (m % 2) (by omega) (by omega)
  rw [hmod, hadd, wrap_id (m % 2) (by omega) (by omega), wrap_id 1 (by decide) (by decide)]
  split <;> omega

theorem gp19_lane_pair_in_bounds_both_lanes (tiv endb vlen : Int)
    (ht0 : -1000 ≤ tiv) (ht1 : tiv ≤ 1000000)
    (he0 : -1000 ≤ endb) (he1 : endb ≤ 1000000)
    (hv0 : 0 ≤ vlen) (hv1 : vlen ≤ 1000000) :
    game_wasm_f64x2_guard_g19_lane_pair_in_bounds_p_typed tiv endb vlen = 1 →
      (0 ≤ tiv / 8 ∧ tiv / 8 < vlen ∧ (tiv + 8) / 8 < vlen) := by
  unfold game_wasm_f64x2_guard_g19_lane_pair_in_bounds_p_typed
  have hadd : aFxAddInt tiv 16 = tiv + 16 := by
    unfold aFxAddInt
    rw [wrap_id tiv (by omega) (by omega), wrap_id 16 (by decide) (by decide)]
    exact wrap_id (tiv + 16) (by omega) (by omega)
  have hmul : aFxMulInt vlen 8 = vlen * 8 := by
    unfold aFxMulInt
    rw [wrap_id vlen (by omega) (by omega), wrap_id 8 (by decide) (by decide)]
    exact wrap_id (vlen * 8) (by omega) (by omega)
  rw [hadd, hmul,
      wrap_id tiv (by omega) (by omega), wrap_id endb (by omega) (by omega),
      wrap_id (tiv + 16) (by omega) (by omega), wrap_id (vlen * 8) (by omega) (by omega),
      wrap_id 0 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split
  · intro _
    rename_i hc
    have htge : 0 ≤ tiv := by omega
    have hele : tiv + 16 ≤ endb := by omega
    have hbl : endb ≤ vlen * 8 := by omega
    omega
  · intro h; omega

theorem gp19_tail_at_most_one_elem (tiv endb : Int)
    (ht0 : -1000 ≤ tiv) (ht1 : tiv ≤ 1000000)
    (he0 : -1000 ≤ endb) (he1 : endb ≤ 1000000) :
    game_wasm_f64x2_guard_g19_tail_at_most_one_p_typed tiv endb = 1 →
      (endb - tiv = 0 ∨ endb - tiv = 8) := by
  unfold game_wasm_f64x2_guard_g19_tail_at_most_one_p_typed
  have hadd : aFxAddInt tiv 16 = tiv + 16 := by
    unfold aFxAddInt
    rw [wrap_id tiv (by omega) (by omega), wrap_id 16 (by decide) (by decide)]
    exact wrap_id (tiv + 16) (by omega) (by omega)
  rw [hadd,
      wrap_id tiv (by omega) (by omega), wrap_id endb (by omega) (by omega),
      wrap_id (tiv + 16) (by omega) (by omega), wrap_id 0 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split
  · rename_i hc
    intro _
    have htge : 0 ≤ tiv := by omega
    have hege : 0 ≤ endb := by omega
    have hmt : aFxModInt tiv 8 = tiv % 8 := by
      unfold aFxModInt
      rw [wrap_id tiv (by omega) (by omega), wrap_id 8 (by decide) (by decide)]
      simp only [show ((8 : Int) == 0) = false by decide, Bool.false_eq_true, ↓reduceIte]
      rw [fmod_nonneg_eq_emod tiv 8 htge (by decide)]
      exact wrap_id (tiv % 8) (by omega) (by omega)
    have hme : aFxModInt endb 8 = endb % 8 := by
      unfold aFxModInt
      rw [wrap_id endb (by omega) (by omega), wrap_id 8 (by decide) (by decide)]
      simp only [show ((8 : Int) == 0) = false by decide, Bool.false_eq_true, ↓reduceIte]
      rw [fmod_nonneg_eq_emod endb 8 hege (by decide)]
      exact wrap_id (endb % 8) (by omega) (by omega)
    rw [hmt, hme, wrap_id (tiv % 8) (by omega) (by omega), wrap_id (endb % 8) (by omega) (by omega)] at hc
    omega
  · intro h; omega

-- ===========================================================================
-- G-P20: Standalone Extracted Guard-Kernel Spec for PTW / RO-PWF / IPA Thresholds
-- (models standalone guard predicates in lib/game/ptw_ipa_guard.aln; not a direct
-- extraction of the Stage-0 AIR-L compiler passes in src/)
-- ===========================================================================

theorem gp20_ro_callee_preserves_pwf_iff (w a c h : Int)
    (hw0 : -1000 ≤ w) (hw1 : w ≤ 1000) (ha0 : -1000 ≤ a) (ha1 : a ≤ 1000)
    (hc0 : -1000 ≤ c) (hc1 : c ≤ 1000) (hh0 : -1000 ≤ h) (hh1 : h ≤ 1000) :
    game_ptw_ipa_guard_g20_ro_callee_preserves_pwf_p_typed w a c h = 1 ↔
      (w = 0 ∧ a = 0 ∧ c = 0 ∧ h = 0) := by
  unfold game_ptw_ipa_guard_g20_ro_callee_preserves_pwf_p_typed
  rw [wrap_id w (by omega) (by omega), wrap_id a (by omega) (by omega),
      wrap_id c (by omega) (by omega), wrap_id h (by omega) (by omega),
      wrap_id 0 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp20_ptw_two_param_ok_iff (sb t0 s0 w0 t1 s1 w1 sub : Int)
    (hsb0 : -1000 ≤ sb) (hsb1 : sb ≤ 1000)
    (ht0a : -1000 ≤ t0) (ht0b : t0 ≤ 1000) (hs0a : -1000 ≤ s0) (hs0b : s0 ≤ 1000)
    (hw0a : -1000 ≤ w0) (hw0b : w0 ≤ 1000) (ht1a : -1000 ≤ t1) (ht1b : t1 ≤ 1000)
    (hs1a : -1000 ≤ s1) (hs1b : s1 ≤ 1000) (hw1a : -1000 ≤ w1) (hw1b : w1 ≤ 1000)
    (hsuba : -1000 ≤ sub) (hsubb : sub ≤ 1000) :
    game_ptw_ipa_guard_g20_ptw_two_param_ok_p_typed sb t0 s0 w0 t1 s1 w1 sub = 1 ↔
      (sb ≠ 2 ∧ t0 = 5 ∧ s0 = sub ∧ w0 ≠ 0 ∧ t1 = 5 ∧ s1 = sub ∧ w1 ≠ 0) := by
  unfold game_ptw_ipa_guard_g20_ptw_two_param_ok_p_typed
  rw [wrap_id sb (by omega) (by omega), wrap_id t0 (by omega) (by omega),
      wrap_id s0 (by omega) (by omega), wrap_id w0 (by omega) (by omega),
      wrap_id t1 (by omega) (by omega), wrap_id s1 (by omega) (by omega),
      wrap_id w1 (by omega) (by omega), wrap_id sub (by omega) (by omega),
      wrap_id 0 (by decide) (by decide), wrap_id 2 (by decide) (by decide), wrap_id 5 (by decide) (by decide)]
  simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]
  split <;> omega

theorem gp20_ptw_ext_tailcall_clears_retk (inCands rk : Int)
    (hc0 : -1000 ≤ inCands) (hc1 : inCands ≤ 1000) :
    (inCands ≠ 1 → game_ptw_ipa_guard_g20_ptw_ext_tailcall_retk_typed inCands rk = 0) ∧
    (inCands = 1 → game_ptw_ipa_guard_g20_ptw_ext_tailcall_retk_typed inCands rk = rk) := by
  unfold game_ptw_ipa_guard_g20_ptw_ext_tailcall_retk_typed
  rw [wrap_id inCands (by omega) (by omega), wrap_id 1 (by decide) (by decide)]
  split <;> constructor <;> intro h <;> omega

theorem gp20_lpres_len_sound (lpres alen rlen : Int)
    (hl0 : -1000 ≤ lpres) (hl1 : lpres ≤ 1000)
    (ha0 : -1000000 ≤ alen) (ha1 : alen ≤ 1000000)
    (hr0 : -1000000 ≤ rlen) (hr1 : rlen ≤ 1000000) :
    game_ptw_ipa_guard_g20_lpres_len_ok_p_typed lpres alen rlen = 1 →
      (lpres = 1 ∧ 0 ≤ alen ∧ rlen = alen) := by
  unfold game_ptw_ipa_guard_g20_lpres_len_ok_p_typed
  rw [wrap_id lpres (by omega) (by omega), wrap_id alen (by omega) (by omega),
      wrap_id rlen (by omega) (by omega),
      wrap_id 0 (by decide) (by decide), wrap_id 1 (by decide) (by decide)]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

theorem gp20_widen_hi_thresh_sound (hi : Int)
    (h0 : -10000000 ≤ hi) (h1 : hi ≤ 10000000) :
    let w := game_ptw_ipa_guard_g20_widen_hi_thresh_typed hi
    (hi ≤ 1048576 → w = 1048576 ∧ hi ≤ w ∧ w * 8 + 8 ≤ 4611686018427387903) ∧
    (hi > 1048576 → w = -1) := by
  dsimp only
  unfold game_ptw_ipa_guard_g20_widen_hi_thresh_typed
  rw [wrap_id hi (by omega) (by omega), wrap_id 1048576 (by decide) (by decide)]
  split <;> constructor <;> intro h <;> omega

end GameProofs

-- ===========================================================================
-- Axiom Audit Manifest (standard Lean axioms only: propext, Classical.choice, Quot.sound)
-- ===========================================================================
#print axioms GameProofs.gp1_clamp_dt_bounds
#print axioms GameProofs.gp1_step_count_bounded
#print axioms GameProofs.gp1_next_accum_bounded
#print axioms GameProofs.gp1_alpha_q16_bounds
#print axioms GameProofs.gp1_step_return_mode_switch_rejected
#print axioms GameProofs.gp1_u32_wrap_checkpoint
#print axioms GameProofs.gp2_agin_expected_bytes_valid
#print axioms GameProofs.gp2_agin_continuation_drops_ended_and_cancelled
#print axioms GameProofs.gp2_agin_continuation_rewrites_active_to_moved
#print axioms GameProofs.gp2_agdl_fixed_op_bounds
#print axioms GameProofs.gp2_agdl_text_record_bounds
#print axioms GameProofs.gp2_agdl_can_append_preserves_cap
#print axioms GameProofs.gp3_fuel_step_strict_descent
#print axioms GameProofs.gp3_fuel_exhaustion_traps
#print axioms GameProofs.gp3_depth_enter_fail_closed
#print axioms GameProofs.gp3_total_ops_ceiling
#print axioms GameProofs.gp3_canon_rejects_neg_zero_and_nonfinite
#print axioms GameProofs.gp3_canon_idempotent
#print axioms GameProofs.gp4_agst_expected_bytes_exact
#print axioms GameProofs.gp4_agst_oversize_returns_limit
#print axioms GameProofs.gp4_agst_saucer_breaker_sizes
#print axioms GameProofs.gp1_valid_dt_rejects_negative
#print axioms GameProofs.gp1_valid_fixed_dt_range
#print axioms GameProofs.gp1_latch_edges_idempotent
#print axioms GameProofs.gp2_agin_rejects_out_of_range_touches
#print axioms GameProofs.gp2_agdl_rejects_invalid_opcodes
#print axioms GameProofs.gp3_fuel_zero_immediate_trap
#print axioms GameProofs.gp4_agst_rejects_unaligned_body
#print axioms GameProofs.gp4_agst_kepler_dash_sizes
#print axioms GameProofs.gp4_agst_titan_defense_sizes
#print axioms GameProofs.gp5_rb_window_positive
#print axioms GameProofs.gp5_rb_slot_negative_safe
#print axioms GameProofs.gp5_rb_slot_window_bijective
#print axioms GameProofs.gp5_rb_clamp_target_bounded
#print axioms GameProofs.gp5_rb_next_confirmed_monotonic
#print axioms GameProofs.gp5_rb_no_mispredict_zero_resim
#print axioms GameProofs.gp5_rb_resim_steps_bounded
#print axioms GameProofs.gp5_rb_mispredict_reflexive_false
#print axioms GameProofs.gp5_rb_ghost_next_idx_bounded
#print axioms GameProofs.gp5_rb_valid_window_rejects_excess_horizon
#print axioms GameProofs.gp6_m3g_frustum_positive
#print axioms GameProofs.gp6_m3g_z_visible_positive_denom
#print axioms GameProofs.gp6_m3g_z_visible_rejects_behind_camera
#print axioms GameProofs.gp6_m3g_clamp_focal_bounds
#print axioms GameProofs.gp6_m3g_clamp_focal_idempotent
#print axioms GameProofs.gp6_m3g_clamp_screen_px_bounds
#print axioms GameProofs.gp6_m3g_depth_ordered_implies_visible
#print axioms GameProofs.gp6_m3g_can_emit_tri_preserves_cap
#print axioms GameProofs.gp6_m3g_fog_q8_bounds
#print axioms GameProofs.gp6_m3g_clamp_shade_q8_bounds
#print axioms GameProofs.gp7_nf_limits_positive
#print axioms GameProofs.gp7_nf_payload_ok_bounds
#print axioms GameProofs.gp7_nf_bundle_len_ok_bounds
#print axioms GameProofs.gp7_nf_tick_in_horizon_rejects_future_dos
#print axioms GameProofs.gp7_nf_clamp_latency_and_loss_bounds
#print axioms GameProofs.gp8_au_constants_exact
#print axioms GameProofs.gp8_au_voice_valid_range
#print axioms GameProofs.gp8_au_clamp_gain_bounds
#print axioms GameProofs.gp8_au_wasm_out_rejects_overflow
#print axioms GameProofs.gp8_au_clamp_bpm_bounds
#print axioms GameProofs.gp9_cam3d_constants_positive
#print axioms GameProofs.gp9_clamp_bank_mrad_bounds
#print axioms GameProofs.gp9_clamp_boost_permille_bounds
#print axioms GameProofs.gp9_clamp_combo_bounds
#print axioms GameProofs.gp9_ring_visible_positive_depth
#print axioms GameProofs.gp9_clamp_ring_rad_mm_bounds
#print axioms GameProofs.gp9_clamp_canyon_slices_bounds
#print axioms GameProofs.gp9_particle_budget_bounded
#print axioms GameProofs.gp10_lockstep_constants_exact
#print axioms GameProofs.gp10_ring_slot_bounded
#print axioms GameProofs.gp10_replay_len_valid_caps_wire_bytes
#print axioms GameProofs.gp10_clamp_dt_us_bounds
#print axioms GameProofs.gp10_norm_seed_nonzero
#print axioms GameProofs.gp10_rollback_window_valid_bounds
#print axioms GameProofs.gp10_pacer_window_clamp_bounds
#print axioms GameProofs.gp11_agmp2_constants_exact
#print axioms GameProofs.gp11_tel_alias_valid_bounds
#print axioms GameProofs.gp11_cond_depth_ok_bounds
#print axioms GameProofs.gp11_branch_fuel_strict_descent
#print axioms GameProofs.gp11_lerp_node_cost_bounded
#print axioms GameProofs.gp11_pulse_node_cost_bounded
#print axioms GameProofs.gp11_clamp_node_budget_bounds
#print axioms GameProofs.gp11_reactive_gen_next_positive
#print axioms GameProofs.gp12_depth3d_constants_exact
#print axioms GameProofs.gp12_clamp_z16_bounds
#print axioms GameProofs.gp12_depth_ordered_strict
#print axioms GameProofs.gp12_light_radius_ok_strict
#print axioms GameProofs.gp12_clamp_shield_hp_bounds
#print axioms GameProofs.gp12_boss_max_hp_bounds
#print axioms GameProofs.gp12_clamp_bolt_count_and_pwa_bounds
#print axioms GameProofs.gp13_depth32_u16_valid_iff
#print axioms GameProofs.gp13_metal_vert_cap_bounds
#print axioms GameProofs.gp13_audio_pcm_frames_bounds
#print axioms GameProofs.gp13_audio_sr_clamp_bounds
#print axioms GameProofs.gp13_sfx_freq_hz_audible_bounds
#print axioms GameProofs.gp13_game_slot_mod_bounds
#print axioms GameProofs.gp13_gles3_dl_bounds_iff
#print axioms GameProofs.gp13_gamepad_mask_bounds
#print axioms GameProofs.gp14_remote_game_id_valid_iff
#print axioms GameProofs.gp14_remote_seq_monotonic_rejects_replay
#print axioms GameProofs.gp14_remote_sig_len_exact
#print axioms GameProofs.gp14_remote_payload_cap_iff
#print axioms GameProofs.gp14_remote_session_match_iff
#print axioms GameProofs.gp14_pwa_icon_size_valid_bounds
#print axioms GameProofs.gp14_bloom_reduced_pct_bounds
#print axioms GameProofs.gp15_snap_ring_cap_ok_iff
#print axioms GameProofs.gp15_scrub_idx_clamp_bounds
#print axioms GameProofs.gp15_replay_log_cap_ok_iff
#print axioms GameProofs.gp15_tel_slot_valid_iff
#print axioms GameProofs.gp15_snap_stride_ok_iff
#print axioms GameProofs.gp15_gif_size_ok_iff
#print axioms GameProofs.gp15_alpha_q16_valid_iff
#print axioms GameProofs.gp15_studio_epoch_inc_positive
#print axioms GameProofs.gp16_b32_slot_limit_bounds
#print axioms GameProofs.gp16_iv32_byte_offset_safe_no_i32_overflow
#print axioms GameProofs.gp16_stride_pow2_ok_bounds
#print axioms GameProofs.gp16_moff_inline_ok_iff
#print axioms GameProofs.gp16_tlim8_guard_page_bounds
#print axioms GameProofs.gp16_diff_cases_valid_iff
#print axioms GameProofs.gp16_diff_ulp_zero_iff
#print axioms GameProofs.gp17_frame_elide_ok_iff
#print axioms GameProofs.gp17_bfs_grid_valid_bounds
#print axioms GameProofs.gp17_bfs_idx_in_range
#print axioms GameProofs.gp17_bfs_step_cardinal_unit
#print axioms GameProofs.gp17_wasm_size_ok_iff
#print axioms GameProofs.gp18_jni_agin_and_agov_bounds
#print axioms GameProofs.gp18_jni_agdl_retry_ok_iff
#print axioms GameProofs.gp18_jni_pcm_len_ok_iff
#print axioms GameProofs.gp18_jni_sfx_clamp_bounds
#print axioms GameProofs.gp18_jni_sr_clamp_bounds
#print axioms GameProofs.gp19_u32_no_wrap_bounds
#print axioms GameProofs.gp19_tlim_safe_no_underflow
#print axioms GameProofs.gp19_bitmask_hit_offset_exact
#print axioms GameProofs.gp19_lane_pair_in_bounds_both_lanes
#print axioms GameProofs.gp19_tail_at_most_one_elem
#print axioms GameProofs.gp20_ro_callee_preserves_pwf_iff
#print axioms GameProofs.gp20_ptw_two_param_ok_iff
#print axioms GameProofs.gp20_ptw_ext_tailcall_clears_retk
#print axioms GameProofs.gp20_lpres_len_sound
#print axioms GameProofs.gp20_widen_hi_thresh_sound
