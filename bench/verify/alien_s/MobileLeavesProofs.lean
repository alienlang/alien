-- @alien-proof: proof-of-extracted
-- Init-only Lean 4.36.0 proofs over ExtractedMobileLeaves.lean, which alien-lean --alien-s
-- --slice-roots extracts fresh from two shipped Typed Alien-S leaves:
--   1. adm_s_slot_plan (lib/db_mobile/adm_store_leaf_s.aln), the manifest slot planner that
--      open_select_slots in ext/db_mobile/core/adm_core.c calls in three phases.
--   2. am_ios_s_grow_cap (lib/touch/am_ios_leaf_s.aln), the capacity growth planner that the
--      iOS reconciler calls for its index, node and child arrays.
-- The theorems cover only those two functions. Edition flush order, index probing, child
-- arrays and viewport admission stay unproved, because the Lean model has no semantics yet
-- for constant tables, raw pointers, slice copies or i32 struct fields; the mutant manifest
-- in tests/alien_s/alien_s_lean_mutants_test.aln records that reason for every neighbour.
-- Tests still cover the callers and the concrete records these planners read.
-- Zero sorry, zero sorryAx, zero bv_decide, zero native_decide, zero custom axioms.

import AlienSModel
import ExtractedMobileLeaves

namespace AlienMobile.MobileLeavesProofs

open AlienSModel
open AlienMobile.ExtractedLeaves

-- Signed comparisons in the extracted code, read as integer comparisons.
private theorem slt_toInt (a b : Word) : BitVec.slt a b = true <-> a.toInt < b.toInt := by simp [BitVec.slt]
private theorem sle_toInt (a b : Word) : BitVec.sle a b = true <-> a.toInt <= b.toInt := by simp [BitVec.sle]
private theorem sWord0 : (sWord 0).toInt = 0 := by decide
private theorem not_slt (a b : Word) (h : ¬ BitVec.slt a b = true) : b.toInt <= a.toInt := by
  by_cases hh : a.toInt < b.toInt
  · exact absurd ((slt_toInt a b).mpr hh) h
  · omega
private theorem ne20 : sWord 2 ≠ sWord 0 := by decide
private theorem ne21 : sWord 2 ≠ sWord 1 := by decide
private theorem ne01 : sWord (0 : Int) ≠ sWord 1 := by decide
private theorem ne10 : sWord (1 : Int) ≠ sWord 0 := by decide
private theorem ne02 : sWord (0 : Int) ≠ sWord 2 := by decide
private theorem ne12 : sWord (1 : Int) ≠ sWord 2 := by decide
private theorem nem170 : sWord (-17) ≠ sWord 0 := by decide
private theorem nem171 : sWord (-17) ≠ sWord 1 := by decide
private theorem nem172 : sWord (-17) ≠ sWord 2 := by decide
private theorem slot1both (a b : Word) : adm_s_slot_plan (sWord 1) a b (sWord 2) =
    (if (BitVec.slt a (sWord 0) || BitVec.slt b (sWord 0)) then SRes.ok (sWord (-17)) ()
     else if (a == b) then SRes.ok (sWord 2) ()
     else SRes.ok (if BitVec.slt b a then sWord 0 else sWord 1) ()) := rfl
private theorem slot0 (a b h : Word) : adm_s_slot_plan (sWord 0) a b h =
    (if (h != sWord 0) then SRes.ok (sWord 2) ()
     else if ((a == sWord 65536) && (b == sWord (-1))) then SRes.ok (sWord 0) ()
     else SRes.ok (if ((b == sWord 65536) && (a == sWord (-1))) then sWord 1 else sWord 2) ()) := rfl
private theorem slot1 (a b h : Word) : adm_s_slot_plan (sWord 1) a b h =
    (if (BitVec.slt a (sWord 0) || BitVec.slt b (sWord 0)) then SRes.ok (sWord (-17)) ()
     else if BitVec.ult h (sWord 2) then SRes.ok h ()
     else if (a == b) then SRes.ok (sWord 2) ()
     else SRes.ok (if BitVec.slt b a then sWord 0 else sWord 1) ()) := rfl
private theorem slot2 (a b h : Word) : adm_s_slot_plan (sWord 2) a b h =
    (if ((h == sWord 0) || (h == sWord (-13))) then SRes.ok h ()
     else SRes.ok (if ((a == sWord 65536) || (b == sWord 65536)) then sWord 2 else h) ()) := rfl

-- A fast single-slot open happens exactly when there is no configuration hint, the chosen slot is
-- full, and the other slot is missing.
theorem adm_slot_fast_single_requires_full_and_missing (a b h : Word) :
    (adm_s_slot_plan (sWord 0) a b h = SRes.ok (sWord 0) () <->
      h = sWord 0 /\ a = sWord 65536 /\ b = sWord (-1)) /\
    (adm_s_slot_plan (sWord 0) a b h = SRes.ok (sWord 1) () <->
      h = sWord 0 /\ b = sWord 65536 /\ a = sWord (-1)) := by
  rw [slot0]
  split
  · rename_i hh
    simp only [bne_iff_ne] at hh
    simp [ne20, ne21, hh]
  · rename_i hh
    simp only [bne_iff_ne, Decidable.not_not] at hh
    split
    · simp_all [ne01, (by decide : sWord (-1) ≠ sWord 65536), (by decide : sWord 65536 ≠ sWord (-1))]
    · split <;> simp_all [ne10, ne20, ne21]

-- A negative verified rank in either slot refuses the pick with -17, whatever the hint says.
theorem adm_slot_negative_rank_refused (a b h : Word) (hn : a.toInt < 0 \/ b.toInt < 0) :
    adm_s_slot_plan (sWord 1) a b h = SRes.ok (sWord (-17)) () := by
  rw [slot1]
  have c : (BitVec.slt a (sWord 0) || BitVec.slt b (sWord 0)) = true := by
    simp only [Bool.or_eq_true]
    rcases hn with hn|hn
    · exact Or.inl ((slt_toInt a (sWord 0)).mpr (by rw [sWord0]; exact hn))
    · exact Or.inr ((slt_toInt b (sWord 0)).mpr (by rw [sWord0]; exact hn))
  simp [c]

-- A cached pick of 0 or 1 comes back as it stands once both ranks are nonnegative, even on a tie or
-- when the other slot is newer, so phase 1 only compares ranks when both slots are in play.
theorem adm_slot_cached_pick_wins (a b h : Word) (ha : 0 <= a.toInt) (hb : 0 <= b.toInt)
    (hh : h = sWord 0 \/ h = sWord 1) :
    adm_s_slot_plan (sWord 1) a b h = SRes.ok h () := by
  rw [slot1]
  have c : ¬ (BitVec.slt a (sWord 0) || BitVec.slt b (sWord 0)) = true := by
    simp only [Bool.or_eq_true, slt_toInt, sWord0]
    omega
  rcases hh with rfl|rfl <;> simp [c, (by decide : BitVec.ult (sWord 0) (sWord 2) = true), (by decide : BitVec.ult (sWord 1) (sWord 2) = true)]

-- With both slots in play, a single pick happens exactly for the strictly newer nonnegative rank,
-- and 2 happens exactly on a tie.
theorem adm_slot_pick_is_newer_valid_slot (a b : Word) :
    (adm_s_slot_plan (sWord 1) a b (sWord 2) = SRes.ok (sWord 0) () <-> 0 <= b.toInt /\ b.toInt < a.toInt) /\
    (adm_s_slot_plan (sWord 1) a b (sWord 2) = SRes.ok (sWord 1) () <-> 0 <= a.toInt /\ a.toInt < b.toInt) /\
    (adm_s_slot_plan (sWord 1) a b (sWord 2) = SRes.ok (sWord 2) () <-> 0 <= a.toInt /\ a = b) := by
  rw [slot1both]
  by_cases hneg : (BitVec.slt a (sWord 0) || BitVec.slt b (sWord 0)) = true
  · have hn : a.toInt < 0 \/ b.toInt < 0 := by
      simp only [Bool.or_eq_true, slt_toInt, sWord0] at hneg
      exact hneg
    have he : a = b -> a.toInt = b.toInt := fun hh => by rw [hh]
    simp [hneg, nem170, nem171, nem172]
    constructor
    · omega
    · constructor
      · omega
      · intro hh heq; have := he heq; omega
  · have ha : 0 <= a.toInt := by
      have h1 : ¬ BitVec.slt a (sWord 0) = true := fun hh => hneg (by simp [hh])
      have := not_slt a (sWord 0) h1; rwa [sWord0] at this
    have hb : 0 <= b.toInt := by
      have h1 : ¬ BitVec.slt b (sWord 0) = true := fun hh => hneg (by simp [hh])
      have := not_slt b (sWord 0) h1; rwa [sWord0] at this
    simp only [hneg, Bool.false_eq_true, ite_false]
    by_cases he : a = b
    · subst he; simp [ha, ne20, ne21]
    · have hbe : ¬ (a == b) = true := by simp [he]
      simp only [hbe, Bool.false_eq_true, ite_false]
      by_cases hlt : BitVec.slt b a = true
      · have h2 : b.toInt < a.toInt := (slt_toInt b a).mp hlt
        simp [hlt, hb, h2, ne01, ne02, he]
        omega
      · have h2 : a.toInt <= b.toInt := not_slt b a hlt
        have h3 : a.toInt < b.toInt := by
          by_cases hh : a.toInt = b.toInt
          · exact absurd (BitVec.eq_of_toInt_eq hh) he
          · omega
        simp [hlt, ha, h3, ne10, ne12, he]
        omega

-- Retrying as a pair happens exactly after a failed single send that was not a poison, with a full
-- slot to reread; success and poison come back unchanged.
theorem adm_slot_retry_requires_failure_and_full_slot (a b st : Word) (hst : st.toInt <= 0) :
    (adm_s_slot_plan (sWord 2) a b st = SRes.ok (sWord 2) () <->
      st ≠ sWord 0 /\ st ≠ sWord (-13) /\ (a = sWord 65536 \/ b = sWord 65536)) /\
    (st = sWord 0 \/ st = sWord (-13) -> adm_s_slot_plan (sWord 2) a b st = SRes.ok st ()) := by
  rw [slot2]
  by_cases hc : ((st == sWord 0) || (st == sWord (-13))) = true
  · have hne : st ≠ sWord 2 := by
      simp only [Bool.or_eq_true, beq_iff_eq] at hc
      rcases hc with rfl|rfl <;> decide
    have hce : st = sWord 0 \/ st = sWord (-13) := by
      simp only [Bool.or_eq_true, beq_iff_eq] at hc; exact hc
    simp [hc, hne]
    rcases hce with hh|hh <;> simp [hh]
  · have h0 : st ≠ sWord 0 := by
      intro hh; apply hc; simp [hh]
    have h13 : st ≠ sWord (-13) := by
      intro hh; apply hc; simp [hh]
    have hne2 : st ≠ sWord 2 := by
      intro hh; rw [hh] at hst; exact absurd hst (by decide)
    simp only [hc, Bool.false_eq_true, ite_false]
    by_cases hf : ((a == sWord 65536) || (b == sWord 65536)) = true
    · simp only [Bool.or_eq_true, beq_iff_eq] at hf
      have hf2 : ((a == sWord 65536) || (b == sWord 65536)) = true := by simp [hf]
      simp [hf2, h0, h13, hf]
    · have hf2 : ¬ (a = sWord 65536 \/ b = sWord 65536) := by
        simp only [Bool.or_eq_true, beq_iff_eq] at hf; exact hf
      simp [hf, hne2, h0, h13, hf2]

-- Capacity growth: the doubling loop first, then the overflow checks around it.
private theorem toNat_of_nonneg (x : Word) (h : 0 <= x.toInt) : (x.toNat : Int) = x.toInt /\ x.toNat < 2^63 := by
  have hx := x.isLt
  have e := BitVec.toInt_eq_toNat_cond x
  rw [e] at h
  split at h
  · rename_i hh; simp [hh] at e; constructor <;> omega
  · omega
private theorem toInt_of_toNat_lt (x : Word) (h : x.toNat < 2^63) : x.toInt = (x.toNat : Int) := by
  rw [BitVec.toInt_eq_toNat_cond]; simp; omega
private theorem shr1_toNat (a : Word) : (sShr a (sWord 1)).toNat = a.toNat / 2 := by
  simp [sShr, sWord, Nat.shiftRight_eq_div_pow]
private theorem shl1_toNat (a : Word) (h : a.toNat < 2^63) : (sShl a (sWord 1)).toNat = 2 * a.toNat := by
  simp [sShl, sWord, Nat.shiftLeft_eq]
  omega

-- loop: half max need c
private theorem grow_loop (fuel : Nat) (half max need : Word)
    (hhalf : half.toNat = max.toNat / 2) (hmax : max.toNat < 2^63)
    (hneed : need.toNat <= max.toNat) :
    forall c : Word, 0 < c.toNat -> c.toNat <= max.toNat -> need.toNat - c.toNat < fuel ->
      exists r : Word, am_ios_s_grow_cap_loop_0 fuel half max need c = SRes.ok (Flow.next r) () /\
        need.toNat <= r.toNat /\ r.toNat <= max.toNat /\ 0 < r.toNat := by
  induction fuel with
  | zero => intro c _ _ h; omega
  | succ fuel ih =>
    intro c hc hcm hfuel
    unfold am_ios_s_grow_cap_loop_0
    by_cases hlt : BitVec.slt c need = true
    · have hclt : c.toNat < need.toNat := by
        have hh := (slt_toInt c need).mp hlt
        have e1 := toInt_of_toNat_lt c (by omega)
        have e2 := toInt_of_toNat_lt need (by omega)
        omega
      simp only [hlt, Bool.not_true, Bool.false_eq_true, ite_false]
      by_cases hhalf2 : BitVec.slt half c = true
      · simp only [hhalf2, ite_true]
        exact ih max (by omega) (Nat.le_refl _) (by omega)
      · have hch : c.toNat <= half.toNat := by
          have hh := not_slt half c hhalf2
          have e1 : half.toNat < 2^63 := by omega
          rw [toInt_of_toNat_lt c (by omega), toInt_of_toNat_lt half e1] at hh
          omega
        simp only [hhalf2, Bool.false_eq_true, ite_false]
        have e := shl1_toNat c (by omega)
        exact ih (sShl c (sWord 1)) (by omega) (by omega) (by omega)
    · have hge : need.toNat <= c.toNat := by
        have hh := not_slt c need hlt
        rw [toInt_of_toNat_lt c (by omega), toInt_of_toNat_lt need (by omega)] at hh
        omega
      simp [hlt, hge, hcm, hc]

private theorem grow_valid (cur need init max elem : Word)
    (hcur : 0 <= cur.toInt) (hneed : 0 < need.toInt) (hinit : 0 < init.toInt)
    (hmax : 0 < max.toInt) (helem : 0 < elem.toInt) (hnm : need.toInt <= max.toInt) :
    exists r : Word, need.toNat <= r.toNat /\ r.toNat <= max.toNat /\ 0 < r.toNat /\
      am_ios_s_grow_cap cur need init max elem =
        (if (sUmulh r elem != sWord 0) then SRes.ok (sWord 0) ()
         else if BitVec.sle (r * elem) (sWord 0) then SRes.ok (sWord 0) () else SRes.ok r ()) := by
  have hg : ¬ ((BitVec.slt cur (sWord 0)) || (BitVec.sle need (sWord 0)) || (BitVec.sle init (sWord 0)) ||
      (BitVec.sle max (sWord 0)) || (BitVec.sle elem (sWord 0)) || (BitVec.slt max need)) = true := by
    simp only [Bool.or_eq_true, slt_toInt, sle_toInt, sWord0]
    omega
  have ncur := toNat_of_nonneg cur hcur
  have nneed := toNat_of_nonneg need (by omega)
  have ninit := toNat_of_nonneg init (by omega)
  have nmax := toNat_of_nonneg max (by omega)
  have hnmn : need.toNat <= max.toNat := by omega
  unfold am_ios_s_grow_cap
  simp only [hg, Bool.false_eq_true, ite_false]
  by_cases hclamp : BitVec.slt max (if BitVec.slt (sWord 0) cur = true then cur else init) = true
  · simp only [hclamp, ite_true]
    obtain ⟨r, hr, h1, h2, h3⟩ := grow_loop defaultFuel (sShr max (sWord 1)) max need (shr1_toNat max)
      nmax.2 hnmn max (by omega) (Nat.le_refl _) (by unfold defaultFuel; omega)
    exact ⟨r, h1, h2, h3, by rw [hr]⟩
  · simp only [hclamp, Bool.false_eq_true, ite_false]
    have hcm : (if BitVec.slt (sWord 0) cur = true then cur else init).toNat <= max.toNat := by
      have hh := not_slt max _ hclamp
      have e : (0:Int) <= (if BitVec.slt (sWord 0) cur = true then cur else init).toInt := by
        split <;> omega
      have nn := toNat_of_nonneg _ e
      omega
    have hpos : 0 < (if BitVec.slt (sWord 0) cur = true then cur else init).toNat := by
      have e : (0:Int) < (if BitVec.slt (sWord 0) cur = true then cur else init).toInt := by
        by_cases hc : BitVec.slt (sWord 0) cur = true
        · simp [hc]; have hh := (slt_toInt (sWord 0) cur).mp hc; rw [sWord0] at hh; exact hh
        · simp [hc, hinit]
      have nn := toNat_of_nonneg (if BitVec.slt (sWord 0) cur = true then cur else init) (by omega)
      have hnn := nn.1; omega
    obtain ⟨r, hr, h1, h2, h3⟩ := grow_loop defaultFuel (sShr max (sWord 1)) max need (shr1_toNat max)
      nmax.2 hnmn _ hpos hcm (by unfold defaultFuel; omega)
    exact ⟨r, h1, h2, h3, by rw [hr]⟩

private theorem umulh_zero (r e : Word) (hr : r.toNat < 2^63) (he : e.toNat < 2^63)
    (h : sUmulh r e = sWord 0) : r.toNat * e.toNat < 2^64 := by
  have h1 := congrArg BitVec.toNat h
  simp [sUmulh, sWord] at h1
  have hp : r.toNat * e.toNat < 2^126 := by
    have hh := Nat.mul_lt_mul_of_lt_of_le hr (by omega : e.toNat <= 2^63) (by omega)
    omega
  omega

private theorem product_lt (r e : Word) (hr : r.toNat < 2^63) (he : e.toNat < 2^63)
    (h1 : ¬ (sUmulh r e != sWord 0) = true) (h2 : ¬ BitVec.sle (r * e) (sWord 0) = true) :
    r.toNat * e.toNat < 2^63 := by
  have hz : sUmulh r e = sWord 0 := by simp at h1; exact h1
  have hp := umulh_zero r e hr he hz
  have hpos : (0:Int) < (r * e).toInt := by
    have hh : ¬ (r * e).toInt <= (sWord 0).toInt := fun xx => h2 ((sle_toInt _ _).mpr xx)
    rw [sWord0] at hh; omega
  have nn := toNat_of_nonneg (r * e) (by omega)
  have hm : (r * e).toNat = r.toNat * e.toNat := by
    rw [BitVec.toNat_mul]; exact Nat.mod_eq_of_lt hp
  omega

private theorem product_ok (r e : Word) (hr : 0 < r.toNat) (he : 0 < e.toNat)
    (hp : r.toNat * e.toNat < 2^63) :
    ¬ (sUmulh r e != sWord 0) = true /\ ¬ BitVec.sle (r * e) (sWord 0) = true := by
  have hz : sUmulh r e = sWord 0 := by
    apply BitVec.eq_of_toNat_eq
    simp [sUmulh, sWord]
    omega
  have hm : (r * e).toNat = r.toNat * e.toNat := by
    rw [BitVec.toNat_mul]; exact Nat.mod_eq_of_lt (by omega)
  constructor
  · simp [hz]
  · intro hh
    have h2 := (sle_toInt (r * e) (sWord 0)).mp hh
    rw [sWord0, toInt_of_toNat_lt (r * e) (by omega), hm] at h2
    have : 0 < r.toNat * e.toNat := Nat.mul_pos hr he
    omega

-- The planner always finishes with an answer, never a trap or an exhausted loop. That answer is either
-- a refusal or a capacity covering the need within the maximum, whose bytes are positive and fit an i64.
theorem am_ios_grow_cap_bounds (cur need init max elem : Word) :
    exists r, am_ios_s_grow_cap cur need init max elem = SRes.ok r () /\
      (r = sWord 0 \/ (need.toNat <= r.toNat /\ r.toNat <= max.toNat /\ 0 < r.toNat /\
        0 < r.toNat * elem.toNat /\ r.toNat * elem.toNat < 2^63)) := by
  by_cases hg : ((BitVec.slt cur (sWord 0)) || (BitVec.sle need (sWord 0)) || (BitVec.sle init (sWord 0)) ||
      (BitVec.sle max (sWord 0)) || (BitVec.sle elem (sWord 0)) || (BitVec.slt max need)) = true
  · exact ⟨sWord 0, by unfold am_ios_s_grow_cap; simp [hg], Or.inl rfl⟩
  · simp only [Bool.or_eq_true, slt_toInt, sle_toInt, sWord0] at hg
    obtain ⟨c, h1, h2, h3, heq⟩ := grow_valid cur need init max elem (by omega) (by omega) (by omega)
      (by omega) (by omega) (by omega)
    by_cases hu : (sUmulh c elem != sWord 0) = true
    · exact ⟨sWord 0, by rw [heq]; simp [hu], Or.inl rfl⟩
    · by_cases hs : BitVec.sle (c * elem) (sWord 0) = true
      · exact ⟨sWord 0, by rw [heq]; simp [hu, hs], Or.inl rfl⟩
      · have nmax := toNat_of_nonneg max (by omega)
        have nelem := toNat_of_nonneg elem (by omega)
        exact ⟨c, by rw [heq]; simp [hu, hs],
          Or.inr ⟨h1, h2, h3, Nat.mul_pos h3 (by omega), product_lt c elem (by omega) nelem.2 hu hs⟩⟩

-- Valid inputs whose maximum allocation fits always finish with such a capacity, so the planner cannot
-- satisfy the bounds by refusing, trapping, or running its loop forever. Success depends on all of the
-- hypotheses here: a nonnegative current capacity, positive need, initial capacity, maximum and element
-- size, a need within the maximum, and maximum times element size below 2^63.
theorem am_ios_grow_cap_succeeds_when_it_fits (cur need init max elem : Word)
    (hcur : 0 <= cur.toInt) (hneed : 0 < need.toInt) (hinit : 0 < init.toInt)
    (hmax : 0 < max.toInt) (helem : 0 < elem.toInt) (hnm : need.toInt <= max.toInt)
    (hfit : max.toNat * elem.toNat < 2^63) :
    exists r, am_ios_s_grow_cap cur need init max elem = SRes.ok r () /\
      need.toNat <= r.toNat /\ r.toNat <= max.toNat /\ 0 < r.toNat /\
      0 < r.toNat * elem.toNat /\ r.toNat * elem.toNat < 2^63 := by
  obtain ⟨c, h1, h2, h3, heq⟩ := grow_valid cur need init max elem hcur hneed hinit hmax helem hnm
  have nelem := toNat_of_nonneg elem (by omega)
  have hp : c.toNat * elem.toNat < 2^63 :=
    Nat.lt_of_le_of_lt (Nat.mul_le_mul h2 (Nat.le_refl _)) hfit
  have hok := product_ok c elem h3 (by omega) hp
  exact ⟨c, by rw [heq]; simp [hok.1, hok.2], h1, h2, h3, Nat.mul_pos h3 (by omega), hp⟩

end AlienMobile.MobileLeavesProofs

#print axioms AlienMobile.MobileLeavesProofs.adm_slot_fast_single_requires_full_and_missing
#print axioms AlienMobile.MobileLeavesProofs.adm_slot_negative_rank_refused
#print axioms AlienMobile.MobileLeavesProofs.adm_slot_cached_pick_wins
#print axioms AlienMobile.MobileLeavesProofs.adm_slot_pick_is_newer_valid_slot
#print axioms AlienMobile.MobileLeavesProofs.adm_slot_retry_requires_failure_and_full_slot
#print axioms AlienMobile.MobileLeavesProofs.am_ios_grow_cap_bounds
#print axioms AlienMobile.MobileLeavesProofs.am_ios_grow_cap_succeeds_when_it_fits
